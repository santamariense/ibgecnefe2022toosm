-------------
--
-- NOTE: This queries are only for testing sql queries in the converter (db -> files)
--
------------------------------------------------------------------------------------------


-- Create schema
CREATE SCHEMA IF NOT EXISTS final_addresses_files_tests;



-------------------------------------------------------------------------------------------------
------------------- FINAL TABLES TO BE CONVERTED INTO OSM/GEOJSON FILES -------------------------
-------------------------------------------------------------------------------------------------

   -----------------------------
   -- INDEXES FOR PERFORMANCE --
   -----------------------------
   -- 1. Filter + join | It runs in 6 minutes
   CREATE INDEX IF NOT EXISTS idx_dtc_cod_setor_id ON public.dados_tipos_corrigidos ("COD_SETOR", id);
   -- Better LIKE performance | It runs in 4 minutes
   CREATE INDEX IF NOT EXISTS idx_dtc_cod_setor_pattern ON public.dados_tipos_corrigidos ("COD_SETOR" bpchar_pattern_ops);
   -- 2. Join indexes (ALL id-based joins)
   CREATE INDEX IF NOT EXISTS idx_a2l_id ON final_addresses.organized_addresses_2nd_line (id); -- It runs instantly
   CREATE INDEX IF NOT EXISTS idx_pef_id ON final_addresses.final_addresses_plus_extra_fields (id); -- It runs in 4 minutes
   CREATE INDEX IF NOT EXISTS idx_atu_id ON pois.attachable_table_unwrapped (id); -- It runs in 2 minutes
   CREATE INDEX IF NOT EXISTS idx_ncu_id ON pois.attachable_table_not_cleared_unwrapped (id); -- It runs in 2 minutes
   CREATE INDEX IF NOT EXISTS idx_faf_id ON formatted_text.all_fields (id); -- It runs in instantly
   -- 3. Window function optimization | It runs in 4 minutes
   CREATE INDEX IF NOT EXISTS idx_pef_grouped_distance ON final_addresses.final_addresses_plus_extra_fields ("_grouped_domiciles_id", _distance_moved_meters);
   -- 4. Faces tables
   -- Base table primary join | It runs in 22 seconds
   CREATE INDEX IF NOT EXISTS idx_faces_id ON public.faces_de_logradouros (id);
   -- Composite join | It runs in 23 seconds
   CREATE INDEX IF NOT EXISTS idx_faces_setor_quadra_face ON public.faces_de_logradouros (cd_setor, cd_quadra, cd_face);
   -- Offset table join | It runs in 25 seconds
   CREATE INDEX IF NOT EXISTS idx_ldo_id ON public.faces_de_logradouros_direcionadas_com_offset_4_e_8 (id);
   -- 5. Fix for casting issues (if types cannot be changed)
   CREATE INDEX IF NOT EXISTS idx_faces_quadra_cast ON public.faces_de_logradouros ((cd_quadra::SMALLINT)); -- It runs instantly
   CREATE INDEX IF NOT EXISTS idx_faces_face_cast ON public.faces_de_logradouros ((cd_face::SMALLINT)); -- It runs in instantly


-- Final addresses | Sample: São Paulo (the largest city in Brazil) takes 12 min to be processed
DROP TABLE IF EXISTS final_addresses_files_tests.final_addresses_to_osm;
CREATE TABLE IF NOT EXISTS final_addresses_files_tests.final_addresses_to_osm AS
WITH -- Ranked the original point that is the closest to the position it was moved to
filtered_ids AS (
    SELECT id,
           "COD_MUNICIPIO"
    FROM public.dados_tipos_corrigidos
    WHERE "NV_GEO_COORD" < 4 -- Coords Quality
      AND "COD_SETOR" LIKE '4316907%'  -- Municipality of São Paulo : 3550308
),
ranked AS (
    SELECT
        ape.*,
        f."COD_MUNICIPIO",
        ROW_NUMBER() OVER (
            PARTITION BY ape."_grouped_domiciles_id"
            ORDER BY ape._distance_moved_meters ASC NULLS LAST
        ) AS rn
    FROM final_addresses.final_addresses_plus_extra_fields ape
    INNER JOIN filtered_ids f
        ON ape.id = f.id
)
SELECT
-- Fields calculated now
   -- name x alt_name
      COALESCE(atu."name", rkd._farm_name) AS "name",
      CASE WHEN rkd._farm_name IS NOT NULL 
            AND atu."name" IS NOT NULL
            AND rkd._farm_name <> atu."name"
           THEN rkd._farm_name
           ELSE NULL
      END AS alt_name,
   -- place=* from _farm_name x atu.place
      CASE 
          WHEN NULLIF(rkd._farm_name, '') IS NOT NULL THEN 'farm'
          ELSE atu."place"
      END AS "place",
-- Fields from final_addresses_files_tests.final_addresses_plus_extra_fields
   --rkd.id,
   rkd."addr:city",
   rkd."addr:suburb",
   rkd."addr:postcode",
   rkd."addr:street",
   rkd."addr:place",
   rkd."addr:block",
   rkd."addr:plot",
   rkd."addr:housename",
   rkd."addr:unit",
   rkd."addr:housenumber",
   rkd."addr:milestone",                                  
   --rkd."_grouped_domiciles_id",
   --rkd."COD_UNICO_ENDERECO_complete_list",
   rkd."IBGE:COD_UNICO_ENDERECO",
   rkd."addr:flats",
   -- geometry x lat/lon (Choose as needed - one or other)
      rkd."geometry_grouped" AS geom,
      --ROUND(ST_X(rkd."geometry_grouped"::geometry)::numeric, 7) AS lon,
      --ROUND(ST_Y(rkd."geometry_grouped"::geometry)::numeric, 7) AS lat,
   --rkd."_grouped_domiciles_name",
   --rkd."NOT_A_TAG:_has_city_block_face",
-- Fields from pois.attachable_table_unwrapped
   -- atu.*,
   -- atu."DSC_ESTABELECIMENTO",
   --atu.name,
   atu."description",
   atu."amenity",
   atu."club",
   atu."craft",
   atu."healthcare",
   atu."landuse",
   atu."leisure",
   atu."man_made",
   atu."natural",
   atu."office",
   --atu."place",
   atu."power",
   atu."shop",
   atu."tourism",
   atu."aeroway",
   atu."animal",
   atu."animal_keeping",
   atu."animal_shelter",
   atu."aquaculture",
   atu."association",
   atu."barrier",
   atu."beauty",
   atu."brand",
   atu."brand:wikidata",
   atu."brand:wikipedia",
   atu."bus",
   atu."car_repair",
   atu."clothes",
   atu."commercial",
   atu."communication:mobile_phone",
   atu."content",
   atu."crop",
   atu."community_centre",
   atu."courthouse",
   atu."cuisine",
   atu."dance:teaching",
   atu."delivery",
   atu."denomination",
   atu."depot",
   atu."dispensing",
   atu."distributor",
   atu."emergency",
   atu."fee",
   atu."female",
   atu."fixme",
   atu."genus",
   atu."government",
   atu."grades",
   atu."hairdresser",
   atu."healthcare:counselling",
   atu."healthcare:speciality",
   atu."industrial",
   atu."isced:level",
   atu."laundry_service",
   atu."male",
   atu."military",
   atu."mobile_phone:repair",
   atu."official_name",
   atu."old_name",
   atu."opening_hours",
   atu."operator",
   atu."payment:bank",
   atu."plant:source",
   atu."police",
   atu."produce",
   atu."product",
   atu."public_transport",
   atu."railway",
   atu."recycling_type",
   atu."religion",
   atu."rental",
   atu."repair",
   atu."research",
   atu."room",
   atu."second_hand",
   atu."service:vehicle:electrical",
   atu."service:vehicle:motor",
   atu."service:vehicle:truck_repair",
   atu."service:vehicle:tyres_repair",
   atu."short_name",
   atu."social_facility",
   atu."social_facility:for",
   atu."species",
   atu."sport",
   atu."stone",
   atu."storage",
   atu."studio",
   atu."takeaway",
   atu."taxi_vehicle",
   atu."townhall:type",
   atu."trade",
   atu."train",
   atu."trees",
   atu."training",
   atu."water",
   atu."website",
   atu."wheelchair",
   atu."wholesale",
   atu."vending",
   atu."charity",
   atu."video:rental",
   atu."self_service",
   atu."computer:repair",
   atu."car_parts",
   atu."surface",
   atu."resource",
   atu."consulting",
   atu."service:bicycle:parts",
   atu."service:bicycle:repair",
   atu."tractor:repair",
   atu."tractor:sales",
   atu."wetland",
   atu."historic",
   atu."school",
   atu."noname",
   atu."access",
   atu."advertising",
   atu."construction",
   atu."education:speciality",
   atu."education:type",
   atu."fitness",
   atu."health_specialty:cardiology",
   atu."health_specialty:nephrology",
   atu."healthcare:specialty",
   atu."internet_access",
   atu."level",
   atu."network",
   atu."note",
   atu."operator:short",
   atu."operator:wikidata",
   atu."service",
   atu."service:eyelashes",
   atu."service:ironing",
   atu."service:vehicle:air_conditioning",
   atu."service:vehicle:alignment",
   atu."service:vehicle:car_audio",
   atu."service:vehicle:glass",
   atu."service:vehicle:oil_change",
   atu."service:vehicle:painting",
   atu."service:vehicle:truck",
   atu."specialty",
   atu."street_cabinet",
   atu."substance",
   atu."telecom",
   atu."theatre:type",
   atu."utility",
   atu."vacant",
   atu."contact:phone",
   atu."garden:type",
   atu."diet:vegan",
   atu."diet:vegetarian",
   atu."safety_equipment",
   atu."check_date"
FROM ranked AS rkd
LEFT JOIN pois.attachable_table_unwrapped AS atu ON atu.id = rkd.id
WHERE ( FALSE
        OR rkd."_grouped_domiciles_id" IS NULL
        OR rkd.rn = 1 )
  AND ( FALSE
        OR ( TRUE
             AND rkd."addr:housenumber" <> '0'
             AND rkd."addr:housenumber" IS NOT NULL )
        OR ( TRUE
             AND rkd."addr:milestone" <> '0'
             AND rkd."addr:milestone" IS NOT NULL )
        OR rkd."addr:unit" IS NOT NULL
        OR rkd._farm_name IS NOT NULL
        OR ( TRUE
             AND atu."NOT_A_TAG:_ignore_me" IS NOT TRUE -- if a POI, include it always
             AND atu."DSC_ESTABELECIMENTO" IS NOT NULL
           )
      )
ORDER BY rkd."COD_MUNICIPIO", COALESCE(NULLIF(rkd."addr:street", ''), NULLIF(rkd."addr:place", '')),
         rkd."addr:block", rkd."addr:milestone", rkd."addr:housenumber", rkd."addr:unit";



110639834
110639834

SELECT count(DISTINCT(id))
SELECT * 
FROM public.dados_tipos_corrigidos
WHERE "COD_UNICO_ENDERECO" = 74245981--;74245988;74245990
WHERE "NOM_SEGLOGR" LIKE 'LUIZ%ANTONIO%MAF%IN%I'
  AND "COD_SETOR" LIKE '4316907%'






-- Final: original + intermediate data
DROP TABLE IF EXISTS final_addresses_files_tests.final_original_plus_intermediate_data;
CREATE TABLE IF NOT EXISTS final_addresses_files_tests.final_original_plus_intermediate_data AS
WITH filtered_dtc AS (
    SELECT *
    FROM public.dados_tipos_corrigidos
    WHERE "COD_SETOR" LIKE '4316907%'
)
SELECT
       -- Fields from public.dados_tipos_corrigidos
          dtc.id,
          dtc."COD_UNICO_ENDERECO",
          dtc."COD_UF",
          dtc."COD_MUNICIPIO",
          dtc."COD_DISTRITO",
          dtc."COD_SUBDISTRITO",
          dtc."COD_SETOR",
          dtc."NUM_QUADRA",
          dtc."NUM_FACE",
          dtc."CEP",                                -- Replaced with: fdo."addr:postcode"
          dtc."DSC_LOCALIDADE",
          dtc."NOM_TIPO_SEGLOGR",
          dtc."NOM_TITULO_SEGLOGR",
          dtc."NOM_SEGLOGR",
          dtc."NUM_ENDERECO",
          dtc."DSC_MODIFICADOR",
          dtc."NOM_COMP_ELEM1",
          dtc."VAL_COMP_ELEM1",
          dtc."NOM_COMP_ELEM2",
          dtc."VAL_COMP_ELEM2",
          dtc."NOM_COMP_ELEM3",
          dtc."VAL_COMP_ELEM3",
          dtc."NOM_COMP_ELEM4",
          dtc."VAL_COMP_ELEM4",
          dtc."NOM_COMP_ELEM5",
          dtc."VAL_COMP_ELEM5",
          dtc."LATITUDE",
          dtc."LONGITUDE",
          dtc."NV_GEO_COORD",
          dtc."COD_ESPECIE",
          dtc."DSC_ESTABELECIMENTO",
          dtc."COD_INDICADOR_ESTAB_ENDERECO",
          dtc."COD_INDICADOR_CONST_ENDERECO",
          dtc."COD_INDICADOR_FINALIDADE_CONST",
          dtc."COD_TIPO_ESPECI",
       -- Fields from final_addresses.organized_addresses_2nd_line | Organized addresses second line
          a2l.complemento_completo,
          a2l.ala,
          a2l.alameda_interna,
          a2l.andar,
          a2l.anexo,
          a2l.apartamento,
          a2l.armazem,
          a2l.avenida_interna,
          a2l.banca,
          a2l.barraca,
          a2l.barracao,
          a2l.bloco,
          a2l."box",
          a2l.cabine,
          a2l.cais,
          a2l.casa,
          a2l.chacara,
          a2l.chale,
          a2l.cobertura,
          a2l.comodo,
          a2l.condominio,
          a2l.conjunto,
          a2l.dependencia,
          a2l.deposito,
          a2l.edificio,
          a2l.entrada,
          a2l.estancia,
          a2l.fazenda,
          a2l.folha,
          a2l.frente,
          a2l.fundos,
          a2l.galeria,
          a2l.garagem,
          a2l.gleba,
          a2l.granja,
          a2l.grupo,
          a2l.guiche,
          a2l.habitacao,
          a2l.hangar,
          a2l.lado,
          a2l.laje,
          a2l.loja,
          a2l.lote,
          a2l.mansao,
          a2l.modulo,
          a2l.numero,
          a2l.outros,
          a2l.palafita,
          a2l.pavilhao,
          a2l.pavimento,
          a2l.peca,
          a2l.porao,
          a2l.porta,
          a2l.portao,
          a2l.portaria,
          a2l.predio,
          a2l.quadra,
          a2l.quarto,
          a2l.quilometro,
          a2l.quinta,
          a2l.quitinete,
          a2l.residencial,
          a2l.rua_interna,
          a2l.sala,
          a2l.salao,
          a2l.sede,
          a2l.sitio,
          a2l.sobrado,
          a2l.sobreloja,
          a2l.subsolo,
          a2l.suite,
          a2l.superquadra,
          a2l.terreo,
          a2l.torre,
          a2l.travessa_interna,
          a2l.unidade,
          a2l.vila,
       -- Fields from final_addresses.final_addresses_plus_extra_fields
          -- geometry x lat/lon (Choose as needed - one or other)
             pef.geometry_original AS geom,
             --ROUND(ST_X(pef.geometry_original::geometry)::numeric, 7) AS lon,
             --ROUND(ST_Y(pef.geometry_original::geometry)::numeric, 7) AS lat,
          pef."_grouped_domiciles_id",
          pef."COD_UNICO_ENDERECO_complete_list",
          pef."IBGE:COD_UNICO_ENDERECO",
          pef."_grouped_domiciles_name",
       -- Fields from formatted_text.all_fields
          faf."dsc_localidade",
          faf."nom_tipo_seglogr",
          faf."nom_titulo_seglogr",
          faf."nom_seglogr",
          faf."dsc_modificador",
          faf."nom_comp_elem1",
          faf."val_comp_elem1",
          faf."nom_comp_elem2",
          faf."val_comp_elem2",
          faf."nom_comp_elem3",
          faf."val_comp_elem3",
          faf."nom_comp_elem4",
          faf."val_comp_elem4",
          faf."nom_comp_elem5",
          faf."val_comp_elem5",
          faf."dsc_estabelecimento",
       -- Fields from pois.attachable_table_unwrapped
          -- atu."DSC_ESTABELECIMENTO",                                    : See dtc."DSC_ESTABELECIMENTO"
          atu."NOT_A_TAG:_ignore_me",
          atu."NOT_A_TAG:_all_osm_tags",
          atu."NOT_A_TAG:_count_not_null_main_tags",
       -- Fields from pois.attachable_table_not_cleared_unwrapped
          --ncu."NOT_A_TAG:_formatted_dsc_estabelecimento",
          ncu."NOT_A_TAG:_occurrences",
          ncu."NOT_A_TAG:_name_or_description",
          ncu."NOT_A_TAG:_is_complete",
          ncu."NOT_A_TAG:_applied_replacements",
          ncu."description",
          ncu."name",
          ncu."amenity",
          ncu."building",
          ncu."club",
          ncu."craft",
          ncu."healthcare",
          ncu."landuse",
          ncu."leisure",
          ncu."man_made",
          ncu."natural",
          ncu."office",
          ncu."place",
          ncu."power",
          ncu."shop",
          ncu."tourism",
          ncu."aeroway",
          ncu."animal",
          ncu."animal_keeping",
          ncu."animal_shelter",
          ncu."aquaculture",
          ncu."association",
          ncu."barrier",
          ncu."beauty",
          ncu."brand",
          ncu."brand:wikidata",
          ncu."brand:wikipedia",
          ncu."building:levels",
          ncu."bus",
          ncu."car_repair",
          ncu."clothes",
          ncu."commercial",
          ncu."communication:mobile_phone",
          ncu."content",
          ncu."crop",
          ncu."community_centre",
          ncu."courthouse",
          ncu."cuisine",
          ncu."dance:teaching",
          ncu."delivery",
          ncu."denomination",
          ncu."depot",
          ncu."dispensing",
          ncu."distributor",
          ncu."disused:building",
          ncu."disused:shop",
          ncu."emergency",
          ncu."farmyard",
          ncu."fee",
          ncu."female",
          ncu."fixme",
          ncu."genus",
          ncu."government",
          ncu."grades",
          ncu."hairdresser",
          ncu."healthcare:counselling",
          ncu."healthcare:speciality",
          ncu."industrial",
          ncu."isced:level",
          ncu."laundry_service",
          ncu."male",
          ncu."military",
          ncu."mobile_phone:repair",
          ncu."official_name",
          ncu."old_name",
          ncu."opening_hours",
          ncu."operator",
          ncu."payment:bank",
          ncu."plant:source",
          ncu."police",
          ncu."produce",
          ncu."product",
          ncu."public_transport",
          ncu."railway",
          ncu."recycling_type",
          ncu."religion",
          ncu."rental",
          ncu."repair",
          ncu."research",
          ncu."room",
          ncu."second_hand",
          ncu."service:vehicle:electrical",
          ncu."service:vehicle:motor",
          ncu."service:vehicle:truck_repair",
          ncu."service:vehicle:tyres_repair",
          ncu."short_name",
          ncu."social_facility",
          ncu."social_facility:for",
          ncu."species",
          ncu."sport",
          ncu."stone",
          ncu."storage",
          ncu."studio",
          ncu."takeaway",
          ncu."taxi_vehicle",
          ncu."townhall:type",
          ncu."trade",
          ncu."train",
          ncu."trees",
          ncu."training",
          ncu."water",
          ncu."website",
          ncu."wheelchair",
          ncu."wholesale",
          ncu."vending",
          ncu."charity",
          ncu."video:rental",
          ncu."self_service",
          ncu."computer:repair",
          ncu."car_parts",
          ncu."surface",
          ncu."resource",
          ncu."consulting",
          ncu."service:bicycle:parts",
          ncu."service:bicycle:repair",
          ncu."tractor:repair",
          ncu."tractor:sales",
          ncu."wetland",
          ncu."historic",
          ncu."school",
          ncu."noname",
          ncu."access",
          ncu."advertising",
          ncu."construction",
          ncu."education:speciality",
          ncu."education:type",
          ncu."fitness",
          ncu."health_specialty:cardiology",
          ncu."health_specialty:nephrology",
          ncu."healthcare:specialty",
          ncu."highway",
          ncu."internet_access",
          ncu."level",
          ncu."livestock",
          ncu."network",
          ncu."note",
          ncu."operator:short",
          ncu."operator:wikidata",
          ncu."service",
          ncu."service:eyelashes",
          ncu."service:ironing",
          ncu."service:vehicle:air_conditioning",
          ncu."service:vehicle:alignment",
          ncu."service:vehicle:car_audio",
          ncu."service:vehicle:glass",
          ncu."service:vehicle:oil_change",
          ncu."service:vehicle:painting",
          ncu."service:vehicle:truck",
          ncu."specialty",
          ncu."street_cabinet",
          ncu."substance",
          ncu."telecom",
          ncu."theatre:type",
          ncu."utility",
          ncu."vacant",
          ncu."waterway",
          ncu."contact:phone",
          ncu."garden:type",
          ncu."diet:vegan",
          ncu."diet:vegetarian",
          ncu."safety_equipment",
          ncu."check_date"
FROM      filtered_dtc                                      AS dtc
LEFT JOIN final_addresses.organized_addresses_2nd_line      AS a2l ON a2l.id = dtc.id
LEFT JOIN final_addresses.final_addresses_plus_extra_fields AS pef ON pef.id = dtc.id
LEFT JOIN pois.attachable_table_unwrapped                   AS atu ON atu.id = dtc.id
LEFT JOIN pois.attachable_table_not_cleared_unwrapped       AS ncu ON ncu.id = dtc.id
LEFT JOIN formatted_text.all_fields                         AS faf ON faf.id = dtc.id;


-- Final where the point was moved from and to
DROP TABLE IF EXISTS final_addresses_files_tests.final_tracked_moved_point;
CREATE TABLE IF NOT EXISTS final_addresses_files_tests.final_tracked_moved_point AS
SELECT (ape._distance_moved_meters::TEXT || ' m') AS "name",
       'path' AS highway,
       'yes' AS oneway,
       -- geometry x lat/lon (Choose as needed - one or other)
          ape._direction_moved AS geom,
          --ARRAY(SELECT ARRAY[ROUND(ST_X(dp.geom)::numeric, 7),ROUND(ST_Y(dp.geom)::numeric, 7)] FROM ST_DumpPoints(ape._direction_moved) AS dp) AS coords_array
FROM public.dados_tipos_corrigidos AS dtc
LEFT JOIN final_addresses.final_addresses_plus_extra_fields AS ape ON ape.id = dtc.id
LEFT JOIN pois.attachable_table_unwrapped                   AS atu ON atu.id = dtc.id
WHERE ape._direction_moved IS NOT NULL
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
  AND dtc."COD_SETOR" LIKE '4308003%';


-- Final faces
DROP TABLE IF EXISTS final_addresses_files_tests.final_faces_8m;
CREATE TABLE IF NOT EXISTS final_addresses_files_tests.final_faces_8m AS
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
WHERE fl.cd_setor::TEXT LIKE '4308003%';


-- Final faces original
DROP TABLE IF EXISTS final_addresses_files_tests.final_faces_original;
CREATE TABLE IF NOT EXISTS final_addresses_files_tests.final_faces_original AS
SELECT fl.*,
       TRIM(REGEXP_REPLACE(
           CONCAT_WS(' ', ff.nm_tip_log, ff.nm_tit_log, ff.nm_log),
           '\s+',' ','g'
       )) AS "name"
FROM public.faces_de_logradouros AS fl
LEFT JOIN formatted_text.all_faces_fields AS ff ON ff.id = fl.id
WHERE cd_setor::TEXT LIKE '4308003%';


-- All osm highway geometries in the area that contain name
DROP TABLE IF EXISTS final_addresses_files_tests.all_highways_with_names;
CREATE TABLE IF NOT EXISTS final_addresses_files_tests.all_highways_with_names AS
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
  AND m.geocodigo = '4308003';


-- All osm places geometries in the area that contain name
DROP TABLE IF EXISTS final_addresses_files_tests.all_places_with_names;
CREATE TABLE IF NOT EXISTS final_addresses_files_tests.all_places_with_names AS
SELECT p."names",
       COALESCE(
           'place=' || p.place,
           'admin_level=' || p.admin_level::text,
           'landuse=' || p.landuse
       ) AS place,
       -- geometry x lat/lon (Choose as needed - one or other)
          p.geom,
          --ARRAY(SELECT ARRAY[ROUND(ST_X(dp.geom)::numeric, 7),ROUND(ST_Y(dp.geom)::numeric, 7)] FROM ST_DumpPoints(h.geom) AS dp) AS coords_array,
       p."name"
FROM osm.places_on_osm p
JOIN ibge.municipios m
    ON ST_Intersects(p.geom, m.geom)
WHERE p."name" IS NOT NULL
  AND m.geocodigo = '4308003';


-- List all logradouros (addr:street and addr:place) in the area
DROP TABLE IF EXISTS final_addresses_files_tests.list_of_logradouros;
CREATE TABLE IF NOT EXISTS final_addresses_files_tests.list_of_logradouros AS
SELECT *
FROM (
   SELECT DISTINCT 'addr:street' AS logradouro_tipo, -- type of "logradouro"
                   "addr:street" AS logradouro,
                   NULL::TEXT AS logradouro_corrigido -- corrected version of "logradouro"
   FROM final_addresses_files.final_addresses_to_osm
   WHERE "addr:street" IS NOT NULL
   UNION ALL
   SELECT DISTINCT 'addr:place' AS logradouro_tipo, -- type of "logradouro"
                   "addr:place" AS logradouro,
                   NULL::TEXT AS logradouro_corrigido -- corrected version of "logradouro"
   FROM final_addresses_files.final_addresses_to_osm
   )
WHERE logradouro IS NOT NULL
ORDER BY logradouro_tipo ASC, logradouro ASC;


-- List all suburbs (pt_br: Bairro) (addr:suburb) in the area
DROP TABLE IF EXISTS final_addresses_files_tests.list_of_suburbs;
CREATE TABLE IF NOT EXISTS final_addresses_files_tests.list_of_suburbs AS
SELECT DISTINCT "addr:suburb" AS bairro,
                NULL::TEXT AS bairro_corrigido -- corrected version of "bairro"
   FROM final_addresses_files.final_addresses_to_osm
WHERE "addr:suburb" IS NOT NULL
ORDER BY "addr:suburb" ASC;





-- Create table with the relation "COD_UNICO_ENDERECO_complete_list" x "IBGE:COD_UNICO_ENDERECO"
DROP TABLE IF EXISTS final_addresses.cod_unico_endereco_complete_list;
CREATE TABLE IF NOT EXISTS final_addresses.cod_unico_endereco_complete_list AS
SELECT "COD_UNICO_ENDERECO_complete_list", "IBGE:COD_UNICO_ENDERECO"
FROM final_addresses.final_addresses_plus_extra_fields;




   --------------------------------------
   -- DROP INDEXES USED FOR PERFOMANCE --
   --------------------------------------
   -- 1. Filter + join
   DROP INDEX IF EXISTS public.idx_dtc_cod_setor_id;
   DROP INDEX IF EXISTS public.idx_dtc_cod_setor_pattern;
   -- 2. Join indexes
   DROP INDEX IF EXISTS final_addresses.idx_a2l_id;
   DROP INDEX IF EXISTS final_addresses.idx_pef_id;
   DROP INDEX IF EXISTS pois.idx_atu_id;
   DROP INDEX IF EXISTS pois.idx_ncu_id;
   DROP INDEX IF EXISTS formatted_text.idx_faf_id;
   -- 3. Window function optimization
   DROP INDEX IF EXISTS final_addresses.idx_pef_grouped_distance;
   -- 4. Faces tables
   DROP INDEX IF EXISTS public.idx_faces_id;
   DROP INDEX IF EXISTS public.idx_faces_setor_quadra_face;
   -- 5. Offset table
   DROP INDEX IF EXISTS public.idx_ldo_id;
   -- 6. Expression (cast) indexes
   DROP INDEX IF EXISTS public.idx_faces_quadra_cast;
   DROP INDEX IF EXISTS public.idx_faces_face_cast;


