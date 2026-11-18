
-- Note: First, follow the instructions on osm_data_for_comparison/postal_codes/README.md

-- Unite all geometries into just 1 table | It runs instantly
DROP TABLE IF EXISTS public.postal_codes_all_geometries;
CREATE TABLE public.postal_codes_all_geometries AS
SELECT *, 'line' AS geom_type FROM public.lines
UNION ALL
SELECT *, 'multilinestring' AS geom_type FROM public.multilinestrings
UNION ALL
SELECT *, 'multipolygon' AS geom_type FROM public.multipolygons
UNION ALL
SELECT *, 'point' AS geom_type FROM public.points;

-- Adjust postal_code key names by renaming them
ALTER TABLE public.postal_codes_all_geometries RENAME COLUMN "postal_cod" TO "postal_code";
ALTER TABLE public.postal_codes_all_geometries RENAME COLUMN "postal_c_1" TO "postal_code:side:odd";
ALTER TABLE public.postal_codes_all_geometries RENAME COLUMN "postal_c_2" TO "postal_code:side:even";
ALTER TABLE public.postal_codes_all_geometries RENAME COLUMN "postal_c_3" TO "postal_code:left";
ALTER TABLE public.postal_codes_all_geometries RENAME COLUMN "postal_c_4" TO "postal_code:right";
ALTER TABLE public.postal_codes_all_geometries RENAME COLUMN "postal_c_5" TO "postal_code:forward";
ALTER TABLE public.postal_codes_all_geometries RENAME COLUMN "postal_c_6" TO "postal_code:backward";

-- Drop tables that were joint together
DROP TABLE IF EXISTS public.lines;
DROP TABLE IF EXISTS public.multilinestrings;
DROP TABLE IF EXISTS public.multipolygons;
DROP TABLE IF EXISTS public.points;


-- highways with names | It runs in __ seconds
DROP TABLE IF EXISTS public.highways_and_places_postal_codes;
CREATE TABLE public.highways_and_places_postal_codes AS
SELECT *
FROM (
   SELECT
     (
       SELECT ARRAY_AGG(cleaned)
       FROM (
         SELECT REGEXP_REPLACE(val, '[^0-9]', '', 'g') AS cleaned
         FROM UNNEST(ARRAY[
           "postal_code",
           "postal_code:side:odd",
           "postal_code:side:even",
           "postal_code:left",
           "postal_code:right",
           "postal_code:forward",
           "postal_code:backward"
         ]) AS raw_val
         CROSS JOIN LATERAL UNNEST(STRING_TO_ARRAY(raw_val, ';')) AS val
         WHERE val IS NOT NULL AND val <> ''
       ) sub
       WHERE cleaned <> ''
     ) AS "postal_codes",
     highway,
     place,
     geom_type,
     geom
   FROM public.postal_codes_all_geometries
   WHERE (highway IS NOT NULL) OR (place IS NOT NULL)
)
WHERE "postal_codes" IS NOT NULL
AND array_length("postal_codes", 1) > 0;

