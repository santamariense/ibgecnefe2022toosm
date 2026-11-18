#!/usr/bin/env python3
"""
Memory-optimized, Spatial-Indexed, fast geospatial geometry processing.
"""

import os
import sys
import glob
import gc
import shutil
import unicodedata
import re

import pandas as pd
import geopandas as gpd

from difflib import SequenceMatcher
from shapely.geometry import Point, box
from shapely.ops import unary_union

# --- Configuration Constants ---
SEARCH_RADIUS_METERS = 1000
CHUNKSIZE = 50000
MAX_POINTS_PER_SUBURB = 5000  # Sample evenly if points threshold exceeded

# --- Spatial Clustering Constants ---
MAX_CLUSTER_DISTANCE = 3000   # i.e. 5000 means >5km means different suburb parts
MIN_NEIGHBOR_COUNT = 2
OUTLIER_DISTANCE = 600
CLUSTER_BUFFER = 20


def normalize_text(text):
    if text is None:
        return ""
    text = str(text).strip().lower()
    text = unicodedata.normalize("NFKD", text)
    text = "".join(
        c for c in text
        if not unicodedata.combining(c)
    )
    return " ".join(text.split())


def similarity(a, b):
    return SequenceMatcher(None, a, b).ratio()


def remove_first_word(text):
    parts = normalize_text(text).split()
    return "" if len(parts) <= 1 else " ".join(parts[1:])


def safe_filename(name):
    """Converts a suburb name into a filesystem-safe filename."""
    return re.sub(r'[\\/*?:"<>|]', '_', str(name)).strip()


def get_project_paths(city_geocode):
    script_dir = os.path.dirname(os.path.abspath(__file__))
    project_dir = os.path.dirname(script_dir)
    output_dir = os.path.join(project_dir, "output", city_geocode)

    return {
        "output_dir": output_dir,
        "final_addresses_dir": os.path.join(output_dir, "final_addresses_to_osm"),
        "places_geojson": os.path.join(output_dir, "all_places_with_names.geojson")
    }


def load_geojson(path):
    print(f"-> Loading reference GeoJSON: {os.path.basename(path)}")
    gdf = gpd.read_file(path)
    if gdf.crs is None:
        gdf = gdf.set_crs(epsg=4326)
    
    gdf = gdf.to_crs(epsg=5880)
    
    print("   Validating geometries...")
    invalid_mask = ~gdf.is_valid
    num_invalid = invalid_mask.sum()
    if num_invalid > 0:
        print(f"   Found {num_invalid} invalid geometries. Repairing via .make_valid()...")
        gdf.geometry = gdf.geometry.make_valid()
    
    if "name" not in gdf.columns:
        gdf["name"] = ""
    
    gdf["name_norm"] = gdf["name"].fillna("").apply(normalize_text)
    print(f"   Loaded {len(gdf)} reference places.")
    return gdf


def build_suburb_buckets(final_addresses_dir, tmp_dir):
    csv_files = glob.glob(os.path.join(final_addresses_dir, "*.csv"))
    print(f"-> Found {len(csv_files)} source CSV file(s) to bucket by suburb.")

    for csv_file in csv_files:
        print(f"   Reading: {os.path.basename(csv_file)}")
        try:
            chunk_idx = 0
            total_rows_processed = 0
            
            for chunk in pd.read_csv(csv_file, dtype=str, chunksize=CHUNKSIZE):
                chunk_idx += 1
                total_rows_processed += len(chunk)
                
                print(f"     [Chunk {chunk_idx}] Processed {total_rows_processed:,} rows...", end="\r")
                
                if "addr:suburb" not in chunk.columns:
                    continue

                chunk["addr:suburb"] = chunk["addr:suburb"].fillna("").astype(str).str.strip()
                chunk = chunk[chunk["addr:suburb"] != ""]
                
                if chunk.empty:
                    continue

                for suburb, group in chunk.groupby("addr:suburb"):
                    bucket = os.path.join(tmp_dir, f"{safe_filename(suburb)}.csv")
                    group.to_csv(
                        bucket,
                        mode="a",
                        index=False,
                        header=not os.path.exists(bucket)
                    )
            
            print(f"     Finished parsing {os.path.basename(csv_file)} ({total_rows_processed:,} total rows).")
            
        except Exception as e:
            print(f"\nWarning: Skipping file {csv_file} due to error: {e}", file=sys.stderr)
            continue


def build_polygon(gdf_points):
    """
    Vectorized, high-speed replacement for old slow Python cluster loops.
    Uses R-Tree spatial index operations for instant processing.
    """
    if len(gdf_points) == 0:
        return None

    # 1. VECTORIZED OUTLIER REMOVAL
    # Generate buffers around points to find spatial overlaps instantly
    buffers = gdf_points.geometry.buffer(OUTLIER_DISTANCE)
    sindex = gdf_points.sindex
    
    valid_indices = []
    for idx, buf in enumerate(buffers):
        # Query spatial index to get possible matches instantly
        possible_matches = sindex.query(buf)
        if len(possible_matches) >= (MIN_NEIGHBOR_COUNT + 1): # +1 counts itself
            valid_indices.append(idx)
            
    filtered_gdf = gdf_points.iloc[valid_indices].copy()
    if len(filtered_gdf) == 0:
        filtered_gdf = gdf_points.copy() # Fallback if all are isolated

    # 2. VECTORIZED CLUSTERING
    # Expand points into matching overlap zones (half of max distance)
    cluster_buffers = filtered_gdf.geometry.buffer(MAX_CLUSTER_DISTANCE / 2.0)
    
    # Dissolve overlapping buffers together into single unified geometry structures
    merged_buffers = unary_union(cluster_buffers)
    
    if merged_buffers.is_empty:
        return None

    # Handle both single geometry structures and composite geometries smoothly
    if hasattr(merged_buffers, "geoms"):
        cluster_shapes = list(merged_buffers.geoms)
    else:
        cluster_shapes = [merged_buffers]

    # 3. BUILD POLYS FROM SPATIAL SHAPES
    polygons = []
    for cluster_shape in cluster_shapes:
        # Pull out points that fall inside this specific cluster component
        points_in_cluster = filtered_gdf[filtered_gdf.geometry.within(cluster_shape)]
        if len(points_in_cluster) == 0:
            continue
            
        if len(points_in_cluster) == 1:
            point = points_in_cluster.geometry.iloc[0]
            size = 90
            polygons.append(box(point.x - size, point.y - size, point.x + size, point.y + size))
        else:
            # Build clean envelopes per cluster chunk
            poly = points_in_cluster.geometry.union_all().convex_hull
            if poly.geom_type in ["LineString", "Point"]:
                poly = poly.buffer(20)
                
            poly = poly.buffer(CLUSTER_BUFFER).buffer(-CLUSTER_BUFFER)
            polygons.append(poly.simplify(tolerance=20, preserve_topology=True))

    if not polygons:
        return None
    if len(polygons) == 1:
        return polygons[0]

    return unary_union(polygons)


def get_possible_names(nearby, target_name):
    if nearby.empty:
        return ""

    target = remove_first_word(target_name)
    scored = []

    for name in nearby["name"].dropna().astype(str).unique():
        scored.append((
            similarity(target, remove_first_word(name)),
            name
        ))

    scored.sort(reverse=True, key=lambda x: x[0])
    return ", ".join(name for _, name in scored[:5])


def process_suburb_file(suburb_csv, places_gdf, records):
    coords = []
    item_count = 0
    suburb_name = None

    for chunk in pd.read_csv(suburb_csv, dtype=str, chunksize=CHUNKSIZE):
        if chunk.empty:
            continue
            
        if suburb_name is None:
            suburb_name = chunk["addr:suburb"].dropna().iloc[0]

        chunk["lon"] = pd.to_numeric(chunk["lon"], errors="coerce")
        chunk["lat"] = pd.to_numeric(chunk["lat"], errors="coerce")
        chunk = chunk.dropna(subset=["lon", "lat"])

        item_count += len(chunk)
        coords.extend(zip(chunk["lon"], chunk["lat"]))

    if not coords:
        return

    # Sample early inside the raw list coordinates to speed up GeoDataFrame building
    if len(coords) > MAX_POINTS_PER_SUBURB:
        step = len(coords) // MAX_POINTS_PER_SUBURB
        coords = coords[::step][:MAX_POINTS_PER_SUBURB]

    geometry = [Point(xy) for xy in coords]
    gdf = gpd.GeoDataFrame(geometry=geometry, crs="EPSG:4326").to_crs(epsg=5880)

    minx, miny, maxx, maxy = gdf.total_bounds
    search_area = box(minx, miny, maxx, maxy).buffer(SEARCH_RADIUS_METERS)

    suburb_norm = normalize_text(suburb_name)
    nearby = places_gdf[places_gdf.intersects(search_area)]
    exact = nearby[nearby["name_norm"] == suburb_norm]

    if not exact.empty:
        print(f"   -> [Skipped] Suburb '{suburb_name}' already exists in reference data.")
        return

    polygon = build_polygon(gdf)
    if polygon is None:
        return
        
    possible = get_possible_names(nearby, suburb_name)
    
    print(f"   -> [MATCH MISSING] '{suburb_name}' ({item_count:,} points) -> Polygons created. Similar names: [{possible}]")

    records.append({
        "item_count": item_count,
        "name": suburb_name,
        "possible_names": possible,
        "geometry": polygon
    })


def save_geojson(records, output_file):
    if not records:
        print("-> No missing suburbs found. Output file will not be written.")
        return

    print(f"-> Exporting {len(records)} unmatching suburbs to {os.path.basename(output_file)}...")
    gdf = gpd.GeoDataFrame(records, geometry="geometry", crs="EPSG:5880")
    gdf = gdf.to_crs(epsg=4326)
    gdf = gdf[["item_count", "name", "possible_names", "geometry"]]
    gdf.to_file(output_file, driver="GeoJSON")


def main(city_geocode):
    paths = get_project_paths(city_geocode)
    
    print("==================================================")
    print(f" Starting Geospatial Processing for: {city_geocode}")
    print("==================================================")
    
    places_gdf = load_geojson(paths["places_geojson"])
    tmp_dir = os.path.join(paths["output_dir"], "_tmp_suburbs")

    shutil.rmtree(tmp_dir, ignore_errors=True)
    os.makedirs(tmp_dir, exist_ok=True)

    print("\n--- STEP 1: Building Suburb Buckets ---")
    build_suburb_buckets(paths["final_addresses_dir"], tmp_dir)

    records = []
    suburb_files = sorted(glob.glob(os.path.join(tmp_dir, "*.csv")))
    total_suburbs = len(suburb_files)

    print(f"\n--- STEP 2: Processing {total_suburbs} Unique Suburbs ---")
    for idx, suburb_csv in enumerate(suburb_files, start=1):
        print(f"[{idx}/{total_suburbs}] Processing bucket file: {os.path.basename(suburb_csv)}")
        process_suburb_file(suburb_csv, places_gdf, records)
        gc.collect()

    print("\n--- STEP 3: Finalizing Dataset ---")
    output_geojson = os.path.join(paths["output_dir"], "missing_addr_suburb.geojson")
    save_geojson(records, output_geojson)

    shutil.rmtree(tmp_dir, ignore_errors=True)
    print("\nDone! Unmatching suburbs workflow completed successfully.\n")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("Usage: python3 detect_unmatching_suburbs.py city_geocode")
        sys.exit(1)

    main(sys.argv[1])
