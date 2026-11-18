
-- Note: First, follow the instructions on osm_data_for_comparison/highways/README.md

-- highways with names | It runs in 30 seconds
DROP TABLE IF EXISTS public.highways_with_names;
CREATE TABLE public.highways_with_names AS
SELECT *
FROM (
  SELECT
    ARRAY_REMOVE(ARRAY[
      NULLIF("name", ''),
      NULLIF(alt_name, ''),
      NULLIF(old_name, ''),
      NULLIF(official_n, ''),
      NULLIF(loc_name, ''),
      NULLIF(short_name, ''),
      NULLIF("ref", ''),
      NULLIF(old_ref, '')
    ], NULL) AS "names",
    highway,
    'line' AS geom_type,
    geom,
    "name" -- main name. tag name=* itself
  FROM public.lines
  WHERE (highway IS NOT NULL)
    --AND lower(GeometryType(geom)) IN ('multilinestring')
)
WHERE "names" IS NOT NULL
  AND array_length("names", 1) > 0;


-- highways without names | It runs instantly
DROP TABLE IF EXISTS public.highways_without_names;
CREATE TABLE public.highways_without_names AS
SELECT
  highway,
  geom
FROM public.lines
WHERE "name" IS NULL
  AND highway IS NOT NULL;
