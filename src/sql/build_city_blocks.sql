
-- Create schema city_blocks
CREATE SCHEMA IF NOT EXISTS city_blocks;

-- Function that builds city_block geometry
DROP FUNCTION IF EXISTS public.block_polygon_from_faces(TEXT[][]);
CREATE OR REPLACE FUNCTION public.block_polygon_from_faces(faces_geoms TEXT[][])
RETURNS TEXT AS $$
    import re

    def extract_coords(wkt):
        """Extracts coordinate strings from LINESTRING or MULTILINESTRING"""
        if wkt.startswith("LINESTRING"):
            coords_str = re.search(r'LINESTRING\s*\(([^)]+)\)', wkt).group(1)
            return [pt.strip() for pt in coords_str.split(',')]
        elif wkt.startswith("MULTILINESTRING"):
            all_coords = []
            matches = re.findall(r'\(([^()]+)\)', wkt)
            for part in matches:
                pts = [pt.strip() for pt in part.split(',')]
                all_coords.extend(pts)
            return all_coords
        else:
            plpy.error(f"Unsupported geometry type: {wkt}")
            return []

    # Convert to list of (cd_face as int, geom) and sort
    ordered_faces = sorted(
        [(int(face[0]), face[1]) for face in faces_geoms if len(face) == 2],
        key=lambda x: x[0]
    )

    all_points = []

    for _, geom_wkt in ordered_faces:
        coords = extract_coords(geom_wkt)
        if not coords:
            continue

        # Remove duplicate point between segments
        if all_points and coords[0] == all_points[-1]:
            coords = coords[1:]

        all_points.extend(coords)

    # Ensure polygon is closed
    if all_points and all_points[0] != all_points[-1]:
        all_points.append(all_points[0])

    # Remove repeated points except the closing one
    distinct_coords = list(dict.fromkeys(all_points[:-1]))  # preserves order

    if len(distinct_coords) < 3:
        return None  # Not enough unique points

    polygon_wkt = f"POLYGON(({', '.join(all_points)}))"
    return polygon_wkt
$$ LANGUAGE plpython3u;



DROP TABLE IF EXISTS city_blocks.city_blocks_with_postal_code;
CREATE TABLE IF NOT EXISTS city_blocks.city_blocks_with_postal_code AS -- [it takes 4h 42min to run]
SELECT
  ROW_NUMBER() OVER () AS id,
  fl.cd_setor || fl.cd_quadra AS city_block_id, -- id quadra = cd_setor + cd_quadra
  'residential' AS landuse,
  'city_block' AS place,
  --public.formatar_texto_df(public.formatar_texto(
  --  fl.nm_tip_log || COALESCE((' ' || fl.nm_tit_log || ' '), ' ') || fl.nm_log
  --)) AS "name",
  public.format_text(fl.nm_tip_log, 'NOM_SEGLOGR', 'dictionary.replace_from_to', 5300108)
    || COALESCE(
         ' ' || public.format_text(fl.nm_tit_log, 'NOM_SEGLOGR', 'dictionary.replace_from_to', 5300108) || ' ',
         ' '
       )
    || public.format_text(fl.nm_log, 'NOM_SEGLOGR', 'dictionary.replace_from_to', 5300108) AS "name", -- name obtained from the dictionary where field_name is NOM_SEGLOGR and words are restricted to Brasília 
  flc.cep AS postal_code,
  ST_GeomFromText(public.block_polygon_from_faces(array_agg(
    ARRAY[fl.cd_face, COALESCE(ST_AsText(fld.geom_direcionada), ST_AsText(fl.geom))]
  )), 4326) AS geom
FROM public.faces_de_logradouros AS fl
LEFT JOIN public.faces_de_logradouros_direcionadas AS fld ON fl.id = fld.id
LEFT JOIN public.faces_de_logradouros_ceps_unicos AS flc ON fl.id = flc.id
WHERE fl.nm_tip_log IN ('BLOCO', 'EDF', 'FOLHA', 'QUADRA', 'SUPERQUADRA')
  --AND fl.cd_setor LIKE '1504208%' -- 1504208: Marabá
GROUP BY fl.cd_setor, fl.cd_quadra, fl.nm_tip_log, fl.nm_tit_log, fl.nm_log, flc.cep
--ORDER BY random()
--LIMIT 10
;


--/*
-- Extract names patterns from city blocks
DROP TABLE IF EXISTS city_blocks.quadras_name_patterns;
CREATE TABLE IF NOT EXISTS city_blocks.quadras_name_patterns AS
SELECT 
  cleaned_name,
  COUNT(*) AS occurrences
FROM (
  SELECT 
    TRIM(
      REGEXP_REPLACE(   -- normalize spaces
        REGEXP_REPLACE( -- replace single-letter words with '*'
          REGEXP_REPLACE( -- replace numbers with #
            "name",
          '\d+', '#', 'g'),
        '(?<!\S)[A-Za-z](?!\S)', '*', 'g'),
      '\s+', ' ', 'g')
    ) AS cleaned_name
  FROM city_blocks.city_blocks_with_postal_code
) AS sub
GROUP BY cleaned_name
ORDER BY occurrences DESC;
--*/

