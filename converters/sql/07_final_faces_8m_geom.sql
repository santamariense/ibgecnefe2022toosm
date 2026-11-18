-- Final faces
DROP TABLE IF EXISTS final_addresses_files.final_faces_8m_geom_{{cd_setor}};
CREATE TABLE IF NOT EXISTS final_addresses_files.final_faces_8m_geom_{{cd_setor}} AS
SELECT 
       fl.cd_setor,
       fl.cd_quadra,
       fl.cd_face,

       TRIM(REGEXP_REPLACE(
           CONCAT_WS(' ', fl.nm_tip_log, fl.nm_tit_log, fl.nm_log),
           '\s+',' ','g'
       )) AS nome_original_logradouro,

       fl.tot_res,
       fl.tot_geral,

       -- geometry x lat/lon (Choose as needed - one or other)  
          CASE -- Geometry selection
              WHEN ldo.geom_direcionada_com_offset_8 IS NOT NULL THEN ldo.geom_direcionada_com_offset_8
              ELSE fl.geom
          END AS geom,
          /*
          ARRAY(
              SELECT ARRAY[
                  ROUND(ST_X(dp.geom)::numeric, 7),
                  ROUND(ST_Y(dp.geom)::numeric, 7)
              ]
              FROM ST_DumpPoints(
                  CASE
                      WHEN ldo.geom_direcionada_com_offset_8 IS NOT NULL THEN ldo.geom_direcionada_com_offset_8
                      ELSE fl.geom
                  END
              ) AS dp
          ) AS coords_array,
          */

       TRIM(REGEXP_REPLACE(
           CONCAT_WS(' ', aff.nm_tip_log, aff.nm_tit_log, aff.nm_log),
           '\s+',' ','g'
       )) AS "name",

       -- Static
       'service' AS highway,

       -- oneway logic
       CASE 
           WHEN ldo.geom_direcionada_com_offset_8 IS NULL 
                AND fl.geom IS NOT NULL THEN 'no'
           ELSE 'yes'
       END AS oneway

FROM public.faces_de_logradouros AS fl
LEFT JOIN public.faces_de_logradouros_direcionadas_com_offset_4_e_8 AS ldo 
       ON ldo.id = fl.id
LEFT JOIN formatted_text.all_faces_fields AS aff 
       ON aff.id = fl.id
WHERE fl.cd_setor::TEXT LIKE '{{cd_setor}}%';
