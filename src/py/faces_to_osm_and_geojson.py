import gzip
import json
import os
import re
import unicodedata
import xml.etree.ElementTree as ET
import psycopg2
from psycopg2.extras import RealDictCursor

# --- DATABASE CONFIGURATION ---
DB_CONFIG = {
    "dbname": "ibge_censo2022_addr_coord",
    "user": "postgres",
    "password": "postgres",
    "host": "localhost",
    "port": 5432,
}

# --- DIRECTORY SETUP ---
GEOJSON_DIR = "./output_files/geojson"
OSM_DIR = "./output_files/osm"
os.makedirs(GEOJSON_DIR, exist_ok=True)
os.makedirs(OSM_DIR, exist_ok=True)

# Grid configuration for large municipalities
GRID_ROWS = 3
GRID_COLS = 3
FEATURE_SPLIT_THRESHOLD = 99999999 # large number to avoid cutting municipalities


def get_db_connection():
  return psycopg2.connect(**DB_CONFIG)


def slugify_city(name):
  """Removes accents, special characters, spaces, and lowers the string."""
  if not name:
    return "unknown"
  nfkd_form = unicodedata.normalize("NFKD", name)
  only_ascii = "".join([c for c in nfkd_form if not unicodedata.combining(c)])
  slug = re.sub(r"[^\w\s]", "", only_ascii)
  slug = re.sub(r"\s+", "", slug)
  return slug.lower()


def generate_custom_osm_gz(features, osm_gz_filepath):
  """Generates a gzip-compressed OSM XML file with the specified custom header & tags."""
  osm = ET.Element(
      "osm",
      version="0.6",
      download="never",
      upload="never",
      locked="true",
      generator="cnefe_tool",
  )

  node_id_counter = -1
  way_id_counter = -1

  for feat in features:
    name_val = feat.get("name")
    if not name_val or not str(name_val).strip():
      continue

    coords = feat.get("coords_array")
    if not coords or len(coords) < 2:
      continue

    way_nodes = []
    for pt in coords:
      lon, lat = float(pt[0]), float(pt[1])
      node = ET.Element(
          "node",
          id=str(node_id_counter),
          lat=str(lat),
          lon=str(lon),
          version="1",
      )
      osm.append(node)
      way_nodes.append(str(node_id_counter))
      node_id_counter -= 1

    way = ET.Element("way", id=str(way_id_counter), version="1")
    for nd_id in way_nodes:
      ET.SubElement(way, "nd", ref=nd_id)

    # Exact tags matching requirements
    tags = {
        "name": str(name_val).strip(),
        "original_name": feat.get("original_name") or "",
        "highway": feat.get("highway", "residential"),
    }

    for k, v in tags.items():
      if v is not None:
        ET.SubElement(way, "tag", k=k, v=str(v))

    osm.append(way)
    way_id_counter -= 1

  rough_string = ET.tostring(osm, encoding="utf-8")
  with gzip.open(osm_gz_filepath, "wb") as f:
    f.write(b"<?xml version='1.0' encoding='UTF-8'?>\n")
    f.write(rough_string)


def generate_geojson(features, geojson_filepath):
  """Generates a standard GeoJSON FeatureCollection with exact properties matching OSM tags."""
  geojson_features = []
  for feat in features:
    name_val = feat.get("name")
    if not name_val or not str(name_val).strip():
      continue

    coords = feat.get("coords_array")
    if not coords or len(coords) < 2:
      continue

    line_coords = [[float(pt[0]), float(pt[1])] for pt in coords]

    # Properties match exactly the key/values written in OSM tags
    properties_dict = {
        "name": str(name_val).strip(),
        "original_name": feat.get("original_name") or "",
        "highway": feat.get("highway", "residential"),
    }

    feature_item = {
        "type": "Feature",
        "geometry": {"type": "LineString", "coordinates": line_coords},
        "properties": properties_dict,
    }
    geojson_features.append(feature_item)

  feature_collection = {"type": "FeatureCollection", "features": geojson_features}

  with open(geojson_filepath, "w", encoding="utf-8") as f:
    json.dump(feature_collection, f, ensure_ascii=False, indent=2)


def process_data():
  conn = get_db_connection()
  cursor = conn.cursor(cursor_factory=RealDictCursor)

  municipios_query = """
        SELECT DISTINCT 
            SUBSTRING(fl.cd_setor::TEXT, 1, 6) AS chunk_code,
            m.geocodigo,
            m.nome AS cidade_nome,
            m.geom AS mun_geom
        FROM public.faces_de_logradouros AS fl
        JOIN ibge.municipios m ON fl.cd_setor::TEXT LIKE m.geocodigo || '%'
        --LIMIT 50
        ;
    """
  cursor.execute(municipios_query)
  chunks = cursor.fetchall()

  print(f"Starting execution for {len(chunks)} municipality test chunk(s)...")

  for chunk in chunks:
    chunk_code = chunk["chunk_code"]
    geocodigo = chunk["geocodigo"] or chunk_code
    raw_cidade = chunk["cidade_nome"] or "unknown"

    uf_map = {
        "11": "ro",
        "12": "ac",
        "13": "am",
        "14": "rr",
        "15": "pa",
        "16": "ap",
        "17": "to",
        "21": "ma",
        "22": "pi",
        "23": "ce",
        "24": "rn",
        "25": "pb",
        "26": "pe",
        "27": "al",
        "28": "se",
        "29": "ba",
        "31": "mg",
        "32": "es",
        "33": "rj",
        "35": "sp",
        "41": "pr",
        "42": "sc",
        "43": "rs",
        "50": "ms",
        "51": "mt",
        "52": "go",
        "53": "df",
    }
    uf = uf_map.get(geocodigo[:2], "xx")
    cidade_slug = slugify_city(raw_cidade)

    base_filename = f"{geocodigo}_{uf}_{cidade_slug}"
    print(
        f"\nProcessing Municipality: {raw_cidade} ({geocodigo}) -> Filename"
        f" base: {base_filename}"
    )

    box_query = f"""
        SELECT 
            MIN(ST_XMin(fl.geom)) AS xmin,
            MIN(ST_YMin(fl.geom)) AS ymin,
            MAX(ST_XMax(fl.geom)) AS xmax,
            MAX(ST_YMax(fl.geom)) AS ymax,
            COUNT(*) as total_features
        FROM public.faces_de_logradouros AS fl
        LEFT JOIN formatted_text.all_faces_fields AS aff ON aff.id = fl.id
        WHERE fl.cd_setor::TEXT LIKE '{chunk_code}%'
          AND TRIM(REGEXP_REPLACE(CONCAT_WS(' ', aff.nm_tip_log, aff.nm_tit_log, aff.nm_log), '\\s+',' ','g')) <> '';
    """
    sub_cursor = conn.cursor(cursor_factory=RealDictCursor)
    sub_cursor.execute(box_query)
    extent = sub_cursor.fetchone()
    sub_cursor.close()

    if not extent or not extent["total_features"] or extent["total_features"] == 0:
      print(f"   -> No valid named features found for chunk {chunk_code}, skipping.")
      continue

    total_features = extent["total_features"]
    xmin, ymin, xmax, ymax = (
        extent["xmin"],
        extent["ymin"],
        extent["xmax"],
        extent["ymax"],
    )

    if total_features <= FEATURE_SPLIT_THRESHOLD or None in (
        xmin,
        ymin,
        xmax,
        ymax,
    ):
      print(f"   -> Size is manageable ({total_features} features). Single file.")
      grid_boxes = [(xmin, ymin, xmax, ymax, "full")]
    else:
      print(
          f"   -> Large municipality ({total_features} features). Splitting into"
          f" {GRID_ROWS}x{GRID_COLS} rectangular grid cells..."
      )
      grid_boxes = []
      x_step = (xmax - xmin) / GRID_COLS
      y_step = (ymax - ymin) / GRID_ROWS

      for r in range(GRID_ROWS):
        for c in range(GRID_COLS):
          r_xmin = xmin + (c * x_step)
          r_xmax = xmin + ((c + 1) * x_step)
          r_ymin = ymin + (r * y_step)
          r_ymax = ymin + ((r + 1) * y_step)
          grid_label = f"grid_r{r+1}_c{c+1}"
          grid_boxes.append((r_xmin, r_ymin, r_xmax, r_ymax, grid_label))

    for r_xmin, r_ymin, r_xmax, r_ymax, label in grid_boxes:
      if label == "full":
        spatial_filter = f"fl.cd_setor::TEXT LIKE '{chunk_code}%'"
        file_suffix = base_filename
      else:
        spatial_filter = f"""
                fl.cd_setor::TEXT LIKE '{chunk_code}%' AND
                ST_Intersects(
                    fl.geom,
                    ST_MakeEnvelope({r_xmin}, {r_ymin}, {r_xmax}, {r_ymax}, 4326)
                )
            """
        file_suffix = f"{base_filename}_{label}"

      query = f"""
            SELECT 
                TRIM(REGEXP_REPLACE(CONCAT_WS(' ', fl.nm_tip_log, fl.nm_tit_log, fl.nm_log), '\\s+',' ','g')) AS original_name,
                ARRAY(
                    SELECT ARRAY[ROUND(ST_X(dp.geom)::numeric, 7), ROUND(ST_Y(dp.geom)::numeric, 7)]
                    FROM ST_DumpPoints(fl.geom) AS dp
                ) AS coords_array,
                TRIM(REGEXP_REPLACE(CONCAT_WS(' ', aff.nm_tip_log, aff.nm_tit_log, aff.nm_log), '\\s+',' ','g')) AS "name",
                'residential' AS highway
            FROM public.faces_de_logradouros AS fl
            LEFT JOIN formatted_text.all_faces_fields AS aff ON aff.id = fl.id
            WHERE {spatial_filter}
              AND TRIM(REGEXP_REPLACE(CONCAT_WS(' ', aff.nm_tip_log, aff.nm_tit_log, aff.nm_log), '\\s+',' ','g')) IS NOT NULL
              AND TRIM(REGEXP_REPLACE(CONCAT_WS(' ', aff.nm_tip_log, aff.nm_tit_log, aff.nm_log), '\\s+',' ','g')) <> '';
            """

      sub_cursor = conn.cursor(cursor_factory=RealDictCursor)
      sub_cursor.execute(query)
      rows = sub_cursor.fetchall()
      sub_cursor.close()

      if not rows:
        continue

      osm_gz_path = os.path.join(OSM_DIR, f"{file_suffix}.osm.gz")
      geojson_path = os.path.join(GEOJSON_DIR, f"{file_suffix}.geojson")

      generate_custom_osm_gz(rows, osm_gz_path)
      generate_geojson(rows, geojson_path)
      print(f"      -> Saved: {file_suffix} ({len(rows)} features)")

  cursor.close()
  conn.close()
  print("\nProcessing complete!")


if __name__ == "__main__":
  process_data()
