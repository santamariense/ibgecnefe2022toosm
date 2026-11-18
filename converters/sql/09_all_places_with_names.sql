-- All osm places geometries in the area that contain name
DROP TABLE IF EXISTS final_addresses_files.all_places_with_names_{{geocodigo}};
CREATE TABLE IF NOT EXISTS final_addresses_files.all_places_with_names_{{geocodigo}} AS
SELECT
    p.names,
    COALESCE(
        'place=' || p.place,
        'admin_level=' || p.admin_level::text,
        'landuse=' || p.landuse
    ) AS place,
    p.geom,
    p.name
FROM osm.places_on_osm p
JOIN ibge.municipios m
    ON ST_Intersects(ST_MakeValid(p.geom), ST_MakeValid(m.geom))
WHERE p.name IS NOT NULL
  AND (
        p.admin_level IS NULL
        OR p.admin_level NOT IN ('1', '2', '3', '4', '5', '6', '7', '8')
      )
  AND m.geocodigo = '{{geocodigo}}';

