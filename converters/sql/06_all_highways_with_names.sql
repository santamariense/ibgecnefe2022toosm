-- All highway geometries in the area that contain name
DROP TABLE IF EXISTS final_addresses_files.all_highways_with_names_{{geocodigo}};
CREATE TABLE IF NOT EXISTS final_addresses_files.all_highways_with_names_{{geocodigo}} AS
SELECT h."names",
       h.highway,
       -- geometry x lat/lon (Choose as needed - one or other)
          h.geom,
          --ARRAY(SELECT ARRAY[ROUND(ST_X(dp.geom)::numeric, 7),ROUND(ST_Y(dp.geom)::numeric, 7)] FROM ST_DumpPoints(h.geom) AS dp) AS coords_array,
       h."name"
FROM osm.highways_on_osm h
JOIN ibge.municipios m
    ON ST_Intersects(h.geom, m.geom)
WHERE h."name" IS NOT NULL
  AND m.geocodigo = '{{geocodigo}}';

