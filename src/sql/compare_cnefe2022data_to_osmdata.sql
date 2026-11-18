
-- First you have to run the following scripts:
   -- osm_data_for_comparison/highways/
   -- osm_data_for_comparison/places/

-- Create schema osm | For the whole country Brazil
CREATE SCHEMA IF NOT EXISTS osm;


-------------------------------------------------------------------------------
-- PLACES OSM X CNEFE 2022  :  BEGIN                                         --
-------------------------------------------------------------------------------

-- Import OSM data | places
CREATE EXTENSION IF NOT EXISTS dblink;
DROP TABLE IF EXISTS osm.places_on_osm;
CREATE TABLE osm.places_on_osm AS
SELECT *
FROM dblink(
    'dbname=places_and_admin_levels_and_landuses_brazil',
    'SELECT "names", place, admin_level, landuse, geom_type, geom, "name" FROM public.places_with_names'
) AS t(
    "names" TEXT[],
    place TEXT,
    admin_level TEXT,
    landuse TEXT,
    geom_type TEXT,
    geom GEOMETRY,
    "name" TEXT
); -- Note: You can drop database places_and_admin_levels_and_landuses_brazil

-- Extract places from CNEFE 2022 field DSC_ESTABELECIMENTO
   -- It runs in 10 minutes
DROP TABLE IF EXISTS osm.places_on_cnefe;
CREATE TABLE IF NOT EXISTS osm.places_on_cnefe AS
WITH points AS (
    SELECT 
        --fmt.dsc_localidade AS "name",
        REGEXP_REPLACE(fmt.dsc_localidade, '^(Bairro|Bairro de|Bairro da|Bairro do|Distrito|Distrito de|Distrito da|Distrito do|Povoado|Povoado de|Povoado da|Povoado do)\s+', '', 'i') AS "name", -- Remove these first words
        dtc."COD_SUBDISTRITO",
        ST_SetSRID(ST_MakePoint("LONGITUDE", "LATITUDE"), 4326) AS geom
    FROM public.dados_tipos_corrigidos AS dtc
    LEFT JOIN formatted_text.all_fields fmt ON dtc.id = fmt.id
    WHERE dtc."LATITUDE" IS NOT NULL AND dtc."LONGITUDE" IS NOT NULL
      AND dtc."NV_GEO_COORD" < 4 -- Ignora coordenadas de baixa qualidade
),
suburb_polygons AS (
    SELECT 
        "name",
        ST_ConvexHull(ST_Collect(geom)) AS geom
    FROM points
    GROUP BY "COD_SUBDISTRITO", "name"
)
SELECT "name", 
       'neighbourhood' AS place,
       'wood' AS "natural",
       geom
FROM suburb_polygons
ORDER BY "name" ASC;


-- Compare OSM existing data to CNEFE dataset to build the missing places on OSM table
   -- It runs in 47 minutes
DROP TABLE IF EXISTS osm.missing_places_on_osm;
CREATE TABLE IF NOT EXISTS osm.missing_places_on_osm AS
SELECT ROW_NUMBER() OVER () AS id,
       l.*
FROM osm.places_on_cnefe l
WHERE NOT EXISTS (
    SELECT 1
    FROM osm.places_on_osm p,
         unnest(p.names) AS pname
    WHERE unaccent(upper(l.name)) = unaccent(upper(pname))
      AND ST_Intersects(ST_Transform(ST_Buffer(ST_Transform(l.geom, 3857), 2000), 4326),  -- it considers that the place exist
                        ST_Transform(ST_Buffer(ST_Transform(p.geom, 3857), 2000), 4326))  -- ^ if it is in a radius of 2 km
);


-- Delete specific values from the missing places | Ignoring them...
DELETE
FROM osm.missing_places_on_osm
WHERE unaccent(upper("name")) LIKE '%SEM DENOMINACAO%' OR 
      unaccent(upper("name")) LIKE '%NAO DENOMINADO%' OR
      unaccent(upper("name")) LIKE '%SEM NOME%' OR
      unaccent(upper("name")) LIKE '%SEM DEFINICAO%' OR
      unaccent(upper("name")) LIKE '%COLOCAR NOME%' OR
      unaccent(upper("name")) LIKE '%SEM IDENTIFICACAO%' OR
      unaccent(upper("name")) IN (
                                   'CENTRO',
                                   'SEM DENOMINACAO',
                                   'RURAL',
                                   'ZONA RURAL',
                                   'SITIO',
                                   'CONDOMINIO',
                                   'FAZENDA',
                                   'RODOVIA',
                                   'CHACARA',
                                   'VILA RURAL',
                                   'CIDADE',
                                   'INTERIOR',
                                   'SEDE',
                                   'BAIRRO',
                                   'VILA',
                                   'DISTRITO',
                                   'LOCALIDADE',
                                   '',
                                   'LINHA',
                                   'RUA',
                                   'ESTRADA',
                                   'POVOADO',
                                   'COMUNIDADE',
                                   'BECO',
                                   'AVENIDA',
                                   'BAIRRO RURAL',
                                   'ZONA CENTRAL',
                                   'ZONA NORTE',
                                   'ZONA SUL',
                                   'ZONA LESTE',
                                   'ZONA OESTE',
                                   'RAMAL',
                                   'LOTEAMENTO',
                                   'NAO',
                                   'RURAL'
                                 );


-------------------------------------------------------------------------------
-- PLACES OSM X CNEFE 2022  :  END                                           --
-------------------------------------------------------------------------------




-------------------------------------------------------------------------------




-------------------------------------------------------------------------------
-- HIGHWAYS OSM X CNEFE 2022  :  BEGIN                                       --
-------------------------------------------------------------------------------
-- NOTE: It constains street's name + places' name both from "LOGRADOURO"

-- Import OSM data | highways with names
CREATE EXTENSION IF NOT EXISTS dblink;
DROP TABLE IF EXISTS osm.highways_on_osm;
CREATE TABLE osm.highways_on_osm AS
SELECT *
FROM dblink(
    'dbname=only_highways_from_osm_brazil',
    'SELECT "names", highway, geom, name FROM public.highways_with_names'
) AS t(
    "names" TEXT[],
    highway TEXT,
    geom GEOMETRY,
    "name" TEXT
); -- Note: You can drop database highways_with_names


-- Import OSM data | highways without names
CREATE EXTENSION IF NOT EXISTS dblink;
DROP TABLE IF EXISTS osm.highways_noname_on_osm;
CREATE TABLE osm.highways_noname_on_osm AS
SELECT *
FROM dblink(
    'dbname=only_highways_from_osm_brazil',
    'SELECT highway, geom FROM public.highways_without_names'
) AS t(
    highway TEXT,
    geom GEOMETRY
); -- Note: You can drop database highways_with_names


-- Filter: highways without names in urban area
   -- It runs in 3 minutes
DROP TABLE IF EXISTS osm.highways_noname_urbanarea_on_osm;
CREATE TABLE osm.highways_noname_urbanarea_on_osm AS
SELECT hnn.*
FROM osm.highways_noname_on_osm AS hnn
LEFT JOIN ibge.urban_areas AS iua
  ON ST_Intersects(
       hnn.geom,
       iua.geom
     );

-- Extract highways from CNEFE 2022 field | [it takes ~ 16 min to run]
DROP TABLE IF EXISTS osm.highways_on_cnefe;
CREATE TABLE IF NOT EXISTS osm.highways_on_cnefe AS
WITH lines AS (
    SELECT 
        REGEXP_REPLACE(CONCAT_WS(' ', fmt.nom_tipo_seglogr, fmt.nom_titulo_seglogr, fmt.nom_seglogr), '\s+', ' ', 'g') AS "name",
        dtc."COD_SUBDISTRITO",
        ST_SetSRID(ST_MakePoint("LONGITUDE", "LATITUDE"), 4326) AS geom
    FROM public.dados_tipos_corrigidos AS dtc
    LEFT JOIN formatted_text.all_fields fmt ON dtc.id = fmt.id
    WHERE dtc."LATITUDE" IS NOT NULL AND dtc."LONGITUDE" IS NOT NULL
      AND fmt.nom_seglogr IS NOT NULL -- Ignore empty names
      AND dtc."NV_GEO_COORD" < 4 -- Ignora coordenadas de baixa qualidade
      -- AND dtc."COD_MUNICIPIO" = 2616407 --2109502 -- For tests in small areas
),
/* -- DEPRECIATED
highway_polygons AS (
    SELECT 
        "name",
        ST_ConvexHull(ST_Collect(geom)) AS geom
    FROM lines
    GROUP BY "COD_SUBDISTRITO", "name"
)
*/
highway_polygons AS (
    SELECT
        "name",
        "COD_SUBDISTRITO",
        cluster_id,
        ST_ConvexHull(ST_Collect(geom)) AS geom
    FROM (
        SELECT
            "name",
            "COD_SUBDISTRITO",
            geom,
            ST_ClusterDBSCAN(
                ST_Transform(geom, 3857),   -- meters
                eps := 1000,                -- 1 km
                minpoints := 1
            ) OVER (
                PARTITION BY "COD_SUBDISTRITO", "name"
            ) AS cluster_id
        FROM lines
    ) clustered
    GROUP BY "COD_SUBDISTRITO", "name", cluster_id
)
SELECT "name", 
       'neighbourhood' AS place,
       'wood' AS "natural",
       geom
FROM highway_polygons
ORDER BY "name" ASC;


-- Compare OSM existing data to CNEFE dataset to build unmatched highways' names on OSM table | [it takes ~ 5h to run]
DROP TABLE IF EXISTS osm.unmatching_ibge_highways_names_on_osm;
CREATE TABLE IF NOT EXISTS osm.unmatching_ibge_highways_names_on_osm AS
SELECT
  ROW_NUMBER() OVER () AS id,
  split_part(l.name, ' ', 1) AS first_word, -- Generally define type of "logradouro"
  l.*,
  FALSE AS edited,
  NULL::TEXT AS cod_setor,
  NULL::TEXT AS name_from_addr,
  NULL::TEXT AS source_file,
  NULL::TEXT AS possible_names,
  NULL::TEXT AS same_logname_in_suburb,
  NULL::TEXT AS name_from_addr_corrected,
  NULL::TEXT AS name_corrected
FROM osm.highways_on_cnefe l
WHERE NOT EXISTS (
    SELECT 1
    FROM osm.highways_on_osm p,
         unnest(p.names) AS pname
    WHERE ( -- Compare only the important words
            REGEXP_REPLACE(
              REGEXP_REPLACE(
                REGEXP_REPLACE(
                  UNACCENT(UPPER(l.name)),
                  '\m(DE|DA|DO|DAS|DOS|PARA|PRA|PRAS|PRO|PROS|MUNICIPAL|FEDERAL|ESTADUAL|FAIXA|RODOVIA|ESTRADA|RUA|AVENIDA|TRAVESSA|BECO)\M',
                  '', 'g'
                ),
                '[^A-Z0-9 ]',
                '',
                'g'
              ),
              ' ',
              '',
              'g'
            )

            =
            
            REGEXP_REPLACE(
              REGEXP_REPLACE(
                REGEXP_REPLACE(
                  UNACCENT(UPPER(pname)),
                  '\m(DE|DA|DO|DAS|DOS|PARA|PRA|PRAS|PRO|PROS|MUNICIPAL|FEDERAL|ESTADUAL|FAIXA|RODOVIA|ESTRADA|RUA|AVENIDA|TRAVESSA|BECO)\M',
                  '', 'g'
                ),
                '[^A-Z0-9 ]',
                '',
                'g'
              ),
              ' ',
              '',
              'g'
            )
          )
      AND ST_Intersects(ST_Transform(ST_Buffer(ST_Transform(l.geom, 3857), 500), 4326),  -- it considers that the place exist
                        ST_Transform(ST_Buffer(ST_Transform(p.geom, 3857), 500), 4326))  -- ^ if it is in a radius of 1 km
);


-- Delete specific values from the missing highways | Ignoring them...
DELETE
FROM osm.unmatching_ibge_highways_names_on_osm
WHERE unaccent(upper("name")) LIKE '%SEM DENOMINACAO%' OR 
      unaccent(upper("name")) LIKE '%NAO DENOMINADO%' OR
      unaccent(upper("name")) LIKE '%SEM NOME%' OR
      unaccent(upper("name")) LIKE '%SEM DEFINICAO%' OR
      unaccent(upper("name")) LIKE '%COLOCAR NOME%' OR
      unaccent(upper("name")) LIKE '%SEM IDENTIFICACAO%' OR
      unaccent(upper("name")) IN (
                                   'SEM DENOMINACAO',
                                   'RODOVIA',
                                   '',
                                   'ESTRADA MUNICIPAL',
                                   'ESTRADA VICINAL'
                                 );



/* -- DEPRECIATED : [More than 63 hours and it did not finish to run yet]
-- Compare OSM existing data to CNEFE dataset to build the missing highways' names on OSM table
   -- It runs in __ hours
DROP TABLE IF EXISTS osm.missing_highways_names_on_osm_with_potential_ibge_found;
CREATE TABLE IF NOT EXISTS osm.missing_highways_names_on_osm_with_potential_ibge_found AS
SELECT * FROM(
SELECT 
  uih.name, uih.place, uih.natural, uih.geom AS geom_ibge, uih.area_m2,
  hnu.highway, hnu.geom AS geom_osm
FROM osm.highways_noname_urbanarea_on_osm AS hnu
LEFT JOIN (
   SELECT *
   FROM (
       SELECT *,
              ST_Area(ST_Transform(geom, 3857)) AS area_m2
       FROM osm.unmatching_ibge_highways_names_on_osm
       WHERE "name" LIKE 'Rua %'
          OR "name" LIKE 'Avenida %'
          OR "name" LIKE 'Travessa %'
          OR "name" LIKE 'Beco %'
          OR "name" LIKE 'Estrada %'
       --LIMIT 10 -- for test
   ) AS filtered
   WHERE area_m2 > 0 AND area_m2 < 200000
) AS uih 
ON ST_Intersects(
   ST_Transform(ST_Buffer(ST_Transform(uih.geom, 3857), 30), 4326),
   hnu.geom
)
WHERE hnu.highway IN ('residential','unclassified','tertiary','secondary','primary','trunk')
)
WHERE "name" IS NOT NULL
--LIMIT 10 -- for tests;
;
*/

-- Count missing highway names by municipality
   -- It runs in 1.5 hours
DROP TABLE IF EXISTS osm.stats_missing_highways_by_municipality;
CREATE TABLE IF NOT EXISTS osm.stats_missing_highways_by_municipality AS
SELECT 
  m.gid,
  m.geocodigo,
  m.nome,
  m.population,
  COUNT(h.*) AS missing_highways_count,
  m.population::FLOAT / NULLIF(COUNT(h.*), 0) AS population_by_missing_highways_count -- The lower, the worse for the city
FROM 
  ibge.municipios AS m
LEFT JOIN LATERAL (
  SELECT 1
  FROM osm.unmatching_ibge_highways_names_on_osm h
  WHERE ST_Contains(m.geom, ST_Centroid(h.geom))
) h ON TRUE
GROUP BY m.gid, m.nome, m.geocodigo, m.population;


-------------------------------------------------------------------------------
-- HIGHWAYS OSM X CNEFE 2022  :  END                                         --
-------------------------------------------------------------------------------




-------------------------------------------------------------------------------





-------------------------------------------------------------------------------
-- POSTAL CODES OSM X CNEFE 2022  :  BEGIN                                   --
-------------------------------------------------------------------------------

-- Import OSM data | places
CREATE EXTENSION IF NOT EXISTS dblink;
DROP TABLE IF EXISTS osm.postal_codes_on_osm;
CREATE TABLE osm.postal_codes_on_osm AS
SELECT *
FROM dblink(
    'dbname=only_postal_codes_from_osm_brazil',
    'SELECT postal_codes, highway, place, geom_type, geom FROM public.highways_and_places_postal_codes'
) AS t(
    postal_codes TEXT[],
    highway TEXT,
    place TEXT,
    geom_type TEXT,
    geom GEOMETRY
); -- Note: You can drop database only_postal_codes_from_osm_brazil

-- Extract postal_codes from CNEFE 2022 field CEP
   -- It was built in the query build_postal_codes.sql, generating the table
   -- cep.cep_com_rua_bairro_municipio_estado_buffer15_grouped_by_cep
DROP TABLE IF EXISTS osm.postal_codes_on_cnefe;
CREATE TABLE IF NOT EXISTS osm.postal_codes_on_cnefe AS
SELECT 
    cep,
    logradouro,
    localidade,
    municipio,
    uf,
    cod_municipio,
    cod_estado,
    ST_Transform(
        ST_SimplifyPreserveTopology(
            ST_Transform(geom, 3857), 
            5.0
        ), 
        4326
    ) AS geom
FROM cep.cep_com_rua_bairro_municipio_estado_buffer15_grouped_by_cep

-- Create temporary indexes to speed comparison up
CREATE INDEX IF NOT EXISTS idx_postal_codes_on_cnefe_geom ON osm.postal_codes_on_cnefe USING GIST (geom);
CREATE INDEX IF NOT EXISTS idx_postal_codes_on_osm_geom ON osm.postal_codes_on_osm USING GIST (geom);

-- Compare OSM existing data to CNEFE dataset to build the missing postal_codes on OSM table
   -- It runs in 1 minute
DROP TABLE IF EXISTS osm.missing_postal_codes_on_osm;
CREATE TABLE IF NOT EXISTS osm.missing_postal_codes_on_osm AS
SELECT ROW_NUMBER() OVER () AS id,
       l.*
FROM osm.postal_codes_on_cnefe l
WHERE NOT EXISTS (
    SELECT 1
    FROM osm.postal_codes_on_osm p,
         unnest(p.postal_codes) AS pcodes
    WHERE REPLACE(l.cep, '-', '') = pcodes
      AND (
            FALSE
            OR ST_Intersects(ST_Transform(ST_Buffer(ST_Transform(l.geom, 3857), 2000), 4326),  -- it considers that the place exist
                        ST_Transform(ST_Buffer(ST_Transform(p.geom, 3857), 2000), 4326))  -- ^ if it is in a radius of 2 km
            OR ST_Contains(p.geom, l.geom) -- l.geom is inside p.geom
          )
)
ORDER BY cep ASC;

-- Drop temporary indexes after comparison
DROP INDEX IF EXISTS idx_postal_codes_on_cnefe_geom;
DROP INDEX IF EXISTS idx_postal_codes_on_osm_geom;

-- Drop cloned table to release disk space
DROP TABLE IF EXISTS osm.postal_codes_on_cnefe;

-------------------------------------------------------------------------------
-- POSTAL CODES OSM X CNEFE 2022  :  END                                     --
-------------------------------------------------------------------------------







