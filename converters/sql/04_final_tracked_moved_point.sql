-- Final where the point was moved from and to
DROP TABLE IF EXISTS final_addresses_files.final_tracked_moved_point_{{COD_SETOR}};
CREATE TABLE IF NOT EXISTS final_addresses_files.final_tracked_moved_point_{{COD_SETOR}} AS
SELECT (ape._distance_moved_meters::TEXT || ' m') AS "name",
       'path' AS highway,
       'yes' AS oneway,
       -- geometry x lat/lon (Choose as needed - one or other)
          --ape._direction_moved AS geom,
          ARRAY(SELECT ARRAY[ROUND(ST_X(dp.geom)::numeric, 7),ROUND(ST_Y(dp.geom)::numeric, 7)] FROM ST_DumpPoints(ape._direction_moved) AS dp) AS coords_array
FROM public.dados_tipos_corrigidos AS dtc
LEFT JOIN final_addresses.final_addresses_plus_extra_fields AS ape ON ape.id = dtc.id
LEFT JOIN pois.attachable_table_unwrapped                   AS atu ON atu.id = dtc.id
WHERE TRUE
  AND ape._distance_moved_meters > 0
  AND ape._direction_moved IS NOT NULL
  AND ( FALSE
        OR ( TRUE
             AND ape."addr:housenumber" <> '0'
             AND ape."addr:housenumber" IS NOT NULL )
        OR ( TRUE
             AND ape."addr:milestone" <> '0'
             AND ape."addr:milestone" IS NOT NULL )
        OR ape."addr:unit" IS NOT NULL
        OR ape._farm_name IS NOT NULL
        OR ( TRUE
             AND atu."NOT_A_TAG:_ignore_me" IS NOT TRUE -- if a POI, include it always
             AND atu."DSC_ESTABELECIMENTO" IS NOT NULL
           )
      )
  AND dtc."NV_GEO_COORD" < 4 -- Coords Quality
  AND dtc."COD_SETOR" LIKE '{{COD_SETOR}}%';
