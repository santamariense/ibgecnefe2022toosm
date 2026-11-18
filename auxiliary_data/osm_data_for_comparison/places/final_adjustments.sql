
-- Note: First, follow the instructions on osm_data_for_comparison/places/README.md

DROP TABLE IF EXISTS public.places_with_names;
CREATE TABLE public.ccc AS
SELECT * --count(*)
FROM (
  /* NOT WORKING and probably it is not necessary
  SELECT
    ARRAY_REMOVE(ARRAY[
      NULLIF("name", ''),
      NULLIF(alt_name, ''),
      NULLIF(old_name, ''),
      NULLIF(official_n, ''),
      NULLIF(loc_name, ''),
      NULLIF(short_name, '')
    ], NULL) AS names,
    'multipolygon' AS geom_type,
    ST_Multi(ST_CollectionExtract(ST_Polygonize(ST_Collect(geom)), 3)) AS geom
  FROM public.lines
  WHERE ( place IS NOT NULL OR admin_leve IS NOT NULL OR landuse IS NOT NULL )
    --AND ST_IsValid(geom)
    --AND ST_NPoints(geom) >= 4
     AND GeometryType(geom) IN ('LINESTRING', 'MULTILINESTRING')
  GROUP BY "name", alt_name, old_name, official_n, loc_name, short_name
  LIMIT 100;
  
  UNION ALL
  
  */ 
  
  SELECT
    ARRAY_REMOVE(ARRAY[
      NULLIF("name", ''),
      NULLIF(alt_name, ''),
      NULLIF(old_name, ''),
      NULLIF(official_n, ''),
      NULLIF(loc_name, ''),
      NULLIF(short_name, '')
    ], NULL) AS "names",
    place,
    admin_leve AS admin_level,
    landuse,
    'multipolygon' AS geom_type,
    geom,
    "name"
  FROM public.multipolygons
  WHERE (place IS NOT NULL OR admin_leve IS NOT NULL OR landuse IS NOT NULL)
    AND lower(GeometryType(geom)) IN ('polygon', 'multipolygon')
  
  UNION ALL
  
  SELECT
    ARRAY_REMOVE(ARRAY[
      NULLIF("name", ''),
      NULLIF(alt_name, ''),
      NULLIF(old_name, ''),
      NULLIF(official_n, ''),
      NULLIF(loc_name, ''),
      NULLIF(short_name, '')
    ], NULL) AS "names",
    place,
    admin_leve AS admin_level,
    landuse,
    'point' AS geom_type,
    geom,
    "name"
  FROM public.points
  WHERE (place IS NOT NULL OR admin_leve IS NOT NULL OR landuse IS NOT NULL)
    AND lower(GeometryType(geom)) IN ('point')
)
WHERE "names" IS NOT NULL
  AND array_length("names", 1) > 0;
  

