-- Former file name: make_data_by_geocode_area.sql


-- Create schema
CREATE SCHEMA IF NOT EXISTS final_addresses;

-- Modify external table
ALTER TABLE ibge.municipios ADD COLUMN IF NOT EXISTS geocodigo_integer INTEGER;
UPDATE ibge.municipios SET geocodigo_integer = geocodigo::INTEGER;

-- Manually insert 5 new municipalities with exact same area as the former area of its original municipalities : BEGIN --

   -- 1. Mojuí dos Campos
   INSERT INTO ibge.municipios (population, nome, geocodigo, geom, geocodigo_integer)
   SELECT 
       population, 
       'Mojuí dos Campos' AS nome, 
       '1504752' AS geocodigo, 
       ST_GeomFromText('POLYGON((-54.86023223877 -3.58195126521, -54.22851837158 -3.41472202292, -54.19281280518 -2.90189301881, -54.71191680908 -2.52877791853, -54.87945831299 -2.67145310853, -54.86023223877 -3.58195126521))', 4326) AS geom, 
       1504752 AS geocodigo_integer
   FROM ibge.municipios 
   WHERE geocodigo = '1506807'
     AND NOT EXISTS (SELECT 1 FROM ibge.municipios WHERE geocodigo = '1504752');
   
   -- 2. Pescaria Brava
   INSERT INTO ibge.municipios (population, nome, geocodigo, geom, geocodigo_integer)
   SELECT 
       population, 
       'Pescaria Brava' AS nome, 
       '4212650' AS geocodigo, 
       ST_GeomFromText('POLYGON((-48.95679508209 -28.34699268135, -48.93138919830 -28.47533054937, -48.87233768463 -28.46838918773, -48.80676303864 -28.42099467248, -48.79989658356 -28.34336676772, -48.95679508209 -28.34699268135))', 4326) AS geom, 
       4212650 AS geocodigo_integer
   FROM ibge.municipios 
   WHERE geocodigo = '4209409'
     AND NOT EXISTS (SELECT 1 FROM ibge.municipios WHERE geocodigo = '4212650');
   
   -- 3. Balneário Rincão
   INSERT INTO ibge.municipios (population, nome, geocodigo, geom, geocodigo_integer)
   SELECT 
       population, 
       'Balneário Rincão' AS nome, 
       '4220000' AS geocodigo, 
       ST_GeomFromText('POLYGON((-49.28913133621 -28.88691708663, -49.17360322952 -28.79744868541, -49.22338502884 -28.76028543607, -49.33324831009 -28.86542162162, -49.28913133621 -28.88691708663))', 4326) AS geom, 
       4220000 AS geocodigo_integer
   FROM ibge.municipios 
   WHERE geocodigo = '4207007'
     AND NOT EXISTS (SELECT 1 FROM ibge.municipios WHERE geocodigo = '4220000');
   
   -- 4. Pinto Bandeira
   INSERT INTO ibge.municipios (population, nome, geocodigo, geom, geocodigo_integer)
   SELECT 
       population, 
       'Pinto Bandeira' AS nome, 
       '4314548' AS geocodigo, 
       ST_GeomFromText('POLYGON((-51.46820137024 -29.17194780511, -51.51077339172 -29.11497457117, -51.52862617493 -29.01954875399, -51.45378181458 -29.00513718688, -51.41052314758 -29.06517211534, -51.40777656555 -29.16535252165, -51.46820137024 -29.17194780511))', 4326) AS geom, 
       4314548 AS geocodigo_integer
   FROM ibge.municipios 
   WHERE geocodigo = '4302105'
     AND NOT EXISTS (SELECT 1 FROM ibge.municipios WHERE geocodigo = '4314548');
   
   -- 5. Paraíso das Águas
   INSERT INTO ibge.municipios (population, nome, geocodigo, geom, geocodigo_integer)
   SELECT 
       population, 
       'Paraíso das Águas' AS nome, 
       '5006275' AS geocodigo, 
       ST_GeomFromText('POLYGON((-53.50204605103 -19.60895493696, -53.66684097290 -19.24892103195, -53.63113540649 -19.16981442641, -53.44986099243 -19.15554525415, -53.38668960571 -18.90368677309, -53.27133316040 -18.85820783152, -53.16833633423 -18.94785448242, -53.05984634399 -18.76461239734, -52.87719863892 -18.76071145817, -52.79342788696 -18.94135996338, -52.83188003540 -19.06471253857, -52.93899673462 -19.12440823059, -52.88681167603 -19.21261452826, -52.67257827759 -19.26707127263, -52.55035537720 -19.40054330331, -52.70691055298 -19.58437376598, -52.89642471313 -19.55331850254, -53.04062026978 -19.44716795167, -53.07907241821 -19.47565420120, -53.34686416626 -19.51190218459, -53.50204605103 -19.60895493696))', 4326) AS geom, 
       5006275 AS geocodigo_integer
   FROM ibge.municipios 
   WHERE geocodigo = '5003256'
     AND NOT EXISTS (SELECT 1 FROM ibge.municipios WHERE geocodigo = '5006275');

-- Manually insert 5 new municipalities with exact same area as the former area of its original municipalities : END   --


-- Create temporary indexes | It runs in 15 minutes
DROP INDEX IF EXISTS idx_faces_lookup;                 CREATE INDEX IF NOT EXISTS idx_faces_lookup ON public.faces_de_logradouros ( cd_setor, (cd_quadra::SMALLINT), (cd_face::SMALLINT) );
DROP INDEX IF EXISTS idx_municipios_geocodigo_int;     CREATE INDEX IF NOT EXISTS idx_municipios_geocodigo_int ON ibge.municipios ((geocodigo::INTEGER));
DROP INDEX IF EXISTS idx_dtc_id;                       CREATE INDEX IF NOT EXISTS idx_dtc_id ON public.dados_tipos_corrigidos ("id");
DROP INDEX IF EXISTS idx_faf_id;                       CREATE INDEX IF NOT EXISTS idx_faf_id ON formatted_text.all_fields ("id");
DROP INDEX IF EXISTS idx_dtc_faces_keys;               CREATE INDEX IF NOT EXISTS idx_dtc_faces_keys ON public.dados_tipos_corrigidos ("COD_SETOR","NUM_QUADRA","NUM_FACE");
DROP INDEX IF EXISTS idx_dtc_cod_municipio;            CREATE INDEX IF NOT EXISTS idx_dtc_cod_municipio ON public.dados_tipos_corrigidos ("COD_MUNICIPIO");
DROP INDEX IF EXISTS idx_municipios_geocodigo_integer; CREATE INDEX IF NOT EXISTS idx_municipios_geocodigo_integer ON ibge.municipios (geocodigo_integer);


-- Precompute tags from domiciles (public.dados_tipos_corrigidos) + ibge.municipios
   -- it runs in 5 minutes
DROP TABLE IF EXISTS final_addresses.precomputed_fields_from_domiciles_and_ibge;
CREATE TABLE IF NOT EXISTS final_addresses.precomputed_fields_from_domiciles_and_ibge AS
SELECT dtc."id",
       mun.nome AS "addr:city"
FROM public.dados_tipos_corrigidos AS dtc
LEFT JOIN ibge.municipios AS mun ON dtc."COD_MUNICIPIO" = mun.geocodigo_integer;


-- Precompute tags from formatted values (formatted_text.all_fields) + final_addresses.precomputed_fields_from_domiciles_and_ibge
   -- it runs in 9 minutes
DROP TABLE IF EXISTS final_addresses.precomputed_fields_from_domiciles_and_ibge_and_formatted_text;
CREATE TABLE IF NOT EXISTS final_addresses.precomputed_fields_from_domiciles_and_ibge_and_formatted_text AS
SELECT ctn."id",  -- Note: it ignores suburb names that are identical to city name
       CASE
         WHEN ( unaccent(upper(ctn."addr:city")) ) = unaccent(upper(faf.dsc_localidade)) THEN NULL
         ELSE NULLIF(faf.dsc_localidade,'')
       END AS "addr:suburb"
FROM final_addresses.precomputed_fields_from_domiciles_and_ibge AS ctn
LEFT JOIN formatted_text.all_fields AS faf ON ctn.id = faf.id;


-- Extract "complementos" (second line of addresses) into final_addresses.organized_addresses_2nd_line : BEGIN --

   -- It runs in 1 hour

   -- It reorganizes addresses additional data into their correct field name

   -- Second Line Address: Concatenate all additional information address
     -- It runs in 7 minutes
   DROP TABLE IF EXISTS final_addresses.organized_addresses_2nd_line_temp01;
   CREATE TABLE final_addresses.organized_addresses_2nd_line_temp01 AS
   SELECT 
       dtc.id,
       NULLIF(TRIM(CONCAT_WS(' ',
           NULLIF(faf.dsc_estabelecimento, ''), -- Consider incorrect field usage | first to avoid it be considered continuation of val_comp_elem*
           NULLIF(faf.dsc_modificador, ''), -- Consider incorrect field usage
           NULLIF(faf.nom_comp_elem1, ''),
           NULLIF(faf.val_comp_elem1, ''),
           NULLIF(faf.nom_comp_elem2, ''),
           NULLIF(faf.val_comp_elem2, ''),
           NULLIF(faf.nom_comp_elem3, ''),
           NULLIF(faf.val_comp_elem3, ''),
           NULLIF(faf.nom_comp_elem4, ''),
           NULLIF(faf.val_comp_elem4, ''),
           NULLIF(faf.nom_comp_elem5, ''),
           NULLIF(faf.val_comp_elem5, '')
       )), '') AS complemento
   FROM public.dados_tipos_corrigidos dtc
   LEFT JOIN formatted_text.all_fields faf 
     ON dtc.id = faf.id;
   
   -- Second Line Address: Extract parts fof Concatenated addresses parts into their respective field Jsonb
     -- It runs in 43 minutes
   DROP TABLE IF EXISTS final_addresses.organized_addresses_2nd_line_temp02;
   CREATE TABLE final_addresses.organized_addresses_2nd_line_temp02 AS
   SELECT 
       id,
       complemento,
       public.extract_all_comps(complemento) AS comps
   FROM final_addresses.organized_addresses_2nd_line_temp01
   WHERE complemento IS NOT NULL;
   
   -- Second Line Address: Extract jsonb into final correct field
     -- It runs in 3 minutes
   DROP TABLE IF EXISTS final_addresses.organized_addresses_2nd_line;
   CREATE TABLE final_addresses.organized_addresses_2nd_line AS
   SELECT
       id,
       complemento AS complemento_completo,
       comps ->> 'Ala' AS ala,
       comps ->> 'Alameda Interna' AS alameda_interna,
       comps ->> 'Andar' AS andar,
       comps ->> 'Anexo' AS anexo,
       comps ->> 'Apartamento' AS apartamento,
       comps ->> 'Armazém' AS armazem,
       comps ->> 'Avenida Interna' AS avenida_interna,
       comps ->> 'Banca' AS banca,
       comps ->> 'Barraca' AS barraca,
       comps ->> 'Barracão' AS barracao,
       comps ->> 'Bloco' AS bloco,
       comps ->> 'Box' AS "box",
       comps ->> 'Cabine' AS cabine,
       comps ->> 'Cais' AS cais,
       comps ->> 'Casa' AS casa,
       comps ->> 'Chácara' AS chacara,
       comps ->> 'Chalé' AS chale,
       comps ->> 'Cobertura' AS cobertura,
       comps ->> 'Cômodo' AS comodo,
       comps ->> 'Condomínio' AS condominio,
       comps ->> 'Conjunto' AS conjunto,
       comps ->> 'Dependência' AS dependencia,
       comps ->> 'Depósito' AS deposito,
       comps ->> 'Edifício' AS edificio,
       comps ->> 'Entrada' AS entrada,
       comps ->> 'Estância' AS estancia,
       comps ->> 'Fazenda' AS fazenda,
       comps ->> 'Folha' AS folha,
       comps ->> 'Frente' AS frente,
       comps ->> 'Fundos' AS fundos,
       comps ->> 'Galeria' AS galeria,
       comps ->> 'Garagem' AS garagem,
       comps ->> 'Gleba' AS gleba,
       comps ->> 'Granja' AS granja,
       comps ->> 'Grupo' AS grupo,
       comps ->> 'Guichê' AS guiche,
       comps ->> 'Habitação' AS habitacao,
       comps ->> 'Hangar' AS hangar,
       comps ->> 'Lado' AS lado,
       comps ->> 'Laje' AS laje,
       comps ->> 'Loja' AS loja,
       comps ->> 'Lote' AS lote,
       comps ->> 'Mansão' AS mansao,
       comps ->> 'Módulo' AS modulo,
       comps ->> 'Número' AS numero,
       comps ->> 'Outros' AS outros,
       comps ->> 'Palafita' AS palafita,
       comps ->> 'Pavilhão' AS pavilhao,
       comps ->> 'Pavimento' AS pavimento,
       comps ->> 'Peça' AS peca,
       comps ->> 'Porão' AS porao,
       comps ->> 'Porta' AS porta,
       comps ->> 'Portão' AS portao,
       comps ->> 'Portaria' AS portaria,
       comps ->> 'Prédio' AS predio,
       comps ->> 'Quadra' AS quadra,
       comps ->> 'Quarto' AS quarto,
       comps ->> 'Quilômetro' AS quilometro,
       comps ->> 'Quinta' AS quinta,
       comps ->> 'Quitinete' AS quitinete,
       comps ->> 'Residencial' AS residencial,
       comps ->> 'Rua Interna' AS rua_interna,
       comps ->> 'Sala' AS sala,
       comps ->> 'Salão' AS salao,
       comps ->> 'Sede' AS sede,
       comps ->> 'Sítio' AS sitio,
       comps ->> 'Sobrado' AS sobrado,
       comps ->> 'Sobreloja' AS sobreloja,
       comps ->> 'Subsolo' AS subsolo,
       comps ->> 'Suíte' AS suite,
       comps ->> 'Superquadra' AS superquadra,
       comps ->> 'Térreo' AS terreo,
       comps ->> 'Torre' AS torre,
       comps ->> 'Travessa Interna' AS travessa_interna,
       comps ->> 'Unidade' AS unidade,
       comps ->> 'Vila' AS vila
   FROM final_addresses.organized_addresses_2nd_line_temp02;
   
   -- Drop temporary table
   DROP TABLE IF EXISTS final_addresses.organized_addresses_2nd_line_temp01;
   DROP TABLE IF EXISTS final_addresses.organized_addresses_2nd_line_temp02;

   -- Create index
   CREATE INDEX idx_a2l_id ON final_addresses.organized_addresses_2nd_line (id);

-- Extract "complementos" (second line of addresses) into final_addresses.organized_addresses_2nd_line : END   --


-- Precompute tags from domiciles (public.dados_tipos_corrigidos)
   -- it runs in 7 minutes
DROP TABLE IF EXISTS final_addresses.precomputed_fields_from_domiciles;
CREATE TABLE IF NOT EXISTS final_addresses.precomputed_fields_from_domiciles AS
SELECT dtc."id",
       left(dtc."CEP", 5) || '-' || right(dtc."CEP", 3) AS "addr:postcode", -- field is built in 4 minutes
       ST_SetSRID(ST_MakePoint(dtc."LONGITUDE", dtc."LATITUDE"), 4326) AS geometry_original -- field is built in 5 minutes
FROM public.dados_tipos_corrigidos AS dtc;


-- Precompute tags from domiciles + formatted text (formatted_text.all_fields)
   -- it runs in 23 minutes
DROP TABLE IF EXISTS final_addresses.precomputed_fields_from_formatted_text;
CREATE TABLE IF NOT EXISTS final_addresses.precomputed_fields_from_formatted_text AS
SELECT dtc."id",
       -- Divide: addr:street=* X addr:place=*
       CASE -- requires not formatted "NOM_TIPO_SEGLOGR
          WHEN public.is_specified_logr_type(dtc."NOM_TIPO_SEGLOGR", 'addr:street') IS True
          THEN NULLIF( TRIM(
                 CONCAT_WS(' ',
                    NULLIF(faf.nom_tipo_seglogr, ''),
                    NULLIF(faf.nom_titulo_seglogr, ''),
                    NULLIF(faf.nom_seglogr, '')
                 )
               ),'')
          ELSE NULL
        END AS "addr:street", -- field is built in 13 minutes
       CASE -- requires not formatted "NOM_TIPO_SEGLOGR
          WHEN public.is_specified_logr_type(dtc."NOM_TIPO_SEGLOGR", 'addr:place') IS True
          THEN NULLIF( TRIM(
                 CONCAT_WS(' ',
                    NULLIF(faf.nom_tipo_seglogr, ''),
                    NULLIF(faf.nom_titulo_seglogr, ''),
                    NULLIF(faf.nom_seglogr, '')
                 )
               ),'')
          ELSE NULL
        END AS "addr:place" -- field is built in 13 minutes
FROM public.dados_tipos_corrigidos AS dtc
LEFT JOIN formatted_text.all_fields AS faf ON dtc.id = faf.id;


-- Precompute tags from domiciles + farm name from addresses second line (final_addresses.organized_addresses_2nd_line) : BEGIN --
   -- It runs in 43 minutes
   --
   -- STEP 1 — Create raw table
   DROP TABLE IF EXISTS final_addresses.precomputed_farm_names;
   CREATE TABLE final_addresses.precomputed_farm_names AS -- it runs in __ minutes
   SELECT 
       dtc.id,
       trim(
         concat_ws(' ',
               a2l.estancia,
               a2l.gleba,
               a2l.fazenda,
               a2l.granja,
               a2l.sitio,
               a2l.chacara,
               a2l.quinta
         )
       ) AS _farm_name
   FROM public.dados_tipos_corrigidos dtc
   LEFT JOIN final_addresses.organized_addresses_2nd_line a2l ON dtc.id = a2l.id;
   -- STEP 2 — Normalize spacing
   UPDATE final_addresses.precomputed_farm_names -- it runs in 6 minutes
   SET _farm_name = trim(regexp_replace(_farm_name, '\s+', ' ', 'g'));
   -- STEP 3 — Remove noise words (SN, SEM NOME, etc.)
   UPDATE final_addresses.precomputed_farm_names -- it runs in 5 minutes
   SET _farm_name = trim(
     regexp_replace(
       _farm_name,
       '\m(SN|S/?N|SEM NOME|SEM DENOMINA[CÇ][AÃ]O|SMS|SUCAM|FNS|FUNASA|KM|0|[UÚ]]NICO|[UÚ]]NICA|DE GADO|DE PECU[AÁ]RIA|SUS|DE CAFE)\M',
       '',
       'gi'
     )
   );
   -- STEP 4 — Normalize spacing again (after removals)
   UPDATE final_addresses.precomputed_farm_names -- it runs in 6 minutes
   SET _farm_name = trim(regexp_replace(_farm_name, '\s+', ' ', 'g'));
   -- STEP 5 — NULL if empty
   UPDATE final_addresses.precomputed_farm_names -- it runs in __ minutes
   SET _farm_name = NULL
   WHERE _farm_name IS NOT NULL
     AND _farm_name = '';
   -- STEP 6 — Remove generic-only values
   UPDATE final_addresses.precomputed_farm_names -- it runs in 0 minutes
   SET _farm_name = NULL
   WHERE upper(unaccent(_farm_name)) IN (
     'ESTANCIA', 'GLEBA', 'FAZENDA', 'GRANJA', 'SITIO', 'CHACARA', 'QUINTA'
   );
   -- STEP 7 — Remove CHACARA with numbers (Chácara 56, Chácara-12, etc.)
   UPDATE final_addresses.precomputed_farm_names -- it runs in 0 minutes
   SET _farm_name = NULL
   WHERE upper(unaccent(_farm_name)) ~ '^CHACARA[\s:-]*\d';
   -- STEP 8 — Final cleanup (double spaces, edge leftovers)
   UPDATE final_addresses.precomputed_farm_names -- it runs in 0 minutes
   SET _farm_name = trim(regexp_replace(_farm_name, '\s+', ' ', 'g'))
   WHERE _farm_name IS NOT NULL;
   --
-- Precompute tags from domiciles + farm name from addresses second line (final_addresses.organized_addresses_2nd_line) : END   --


-- Precompute tags from domiciles + organized addresses second line (final_addresses.organized_addresses_2nd_line)
   -- it runs in 11 minutes
DROP TABLE IF EXISTS final_addresses.precomputed_fields_from_2nd_line;
CREATE TABLE IF NOT EXISTS final_addresses.precomputed_fields_from_2nd_line AS
SELECT dtc."id",
       CASE 
         WHEN trim(regexp_replace( COALESCE(a2l.superquadra, '') || ' ' || COALESCE(a2l.folha, '') || ' ' || COALESCE(a2l.quadra, ''), '\s+', ' ', 'g' )) = '' THEN NULL
         ELSE trim(regexp_replace( COALESCE(a2l.superquadra, '') || ' ' || COALESCE(a2l.folha, '') || ' ' || COALESCE(a2l.quadra, ''), '\s+', ' ', 'g' ))
       END AS "addr:block", -- field is built in 6 minutes
       CASE
         WHEN a2l.quadra IS NOT NULL AND a2l.lote IS NOT NULL AND a2l.lote <> 'Lote' AND a2l.lote <> "NUM_ENDERECO"::TEXT THEN a2l.lote
         WHEN a2l.quadra IS NOT NULL AND a2l.casa IS NOT NULL AND a2l.casa <> 'Casa' AND a2l.casa <> "NUM_ENDERECO"::TEXT THEN a2l.casa
         ELSE NULL
       END AS "addr:plot", -- field is built in 7 minutes
       CASE 
         WHEN upper(unaccent(a2l.edificio)) = 'EDIFICIO' THEN NULL
         ELSE NULLIF(trim(regexp_replace(COALESCE(a2l.edificio,''), '\s+', ' ', 'g')),'')
       END AS "addr:housename", -- field is built in 4 minutes
       NULLIF(trim(regexp_replace(CONCAT_WS(' ',
         CASE WHEN NULLIF(upper(unaccent(a2l.bloco)), 'BLOCO') IS NULL THEN NULL ELSE a2l.bloco END,
         CASE WHEN NULLIF(upper(unaccent(a2l.torre)), 'TORRE') IS NULL THEN NULL ELSE a2l.torre END
       ), '\s+', ' ', 'g')), '') AS "addr:unit" -- field is built in 5 minutes
       -- NULLIF(trim(regexp_replace(COALESCE(quadra, ''), '\s+', ' ', 'g')), '') AS "_addr:place_:_from_2nd_line" -- Depreciated because it is used addr:block instead -- field is built in 5 minutes
FROM public.dados_tipos_corrigidos AS dtc
LEFT JOIN final_addresses.organized_addresses_2nd_line AS a2l ON dtc.id = a2l.id;



-- Precompute tags from domiciles + formatted text + organized addresses second line
   -- it runs in 13 minutes
DROP TABLE IF EXISTS final_addresses.precomputed_fields_from_2nd_line_and_formatted_text;
CREATE TABLE IF NOT EXISTS final_addresses.precomputed_fields_from_2nd_line_and_formatted_text AS
SELECT dtc."id",
       CASE
         WHEN "NUM_ENDERECO" = 0 THEN
           CASE
             WHEN a2l.quadra IS NOT NULL 
                  AND a2l.lote IS NOT NULL 
                  AND a2l.lote <> 'Lote'
                  AND length(regexp_replace(a2l.lote, '\D+', '', 'g')) <= 5 -- it ignores numbers bigger than 99999
               THEN NULLIF(substring(upper(a2l.lote) FROM 'LOTE[\s:-]*(\d+[A-Z]?)'), '')
             WHEN a2l.quadra IS NOT NULL 
                  AND a2l.casa IS NOT NULL 
                  AND a2l.casa <> 'Casa'
                  AND length(regexp_replace(a2l.casa, '\D+', '', 'g')) <= 5 -- it ignores numbers bigger than 99999
               THEN NULLIF(substring(upper(a2l.casa) FROM 'CASA[\s:-]*(\d+[A-Z]?)'), '')
             ELSE NULL
           END
         ELSE
           CASE
             WHEN "NUM_ENDERECO" > 99999 THEN NULL
             WHEN upper(faf.dsc_modificador) = 'KM' AND "NUM_ENDERECO" < 1000 THEN NULL
             WHEN faf.dsc_modificador IS NULL 
                  OR upper(faf.dsc_modificador) NOT IN ('A','B','C','D','E','F','G')
               THEN "NUM_ENDERECO"::TEXT
             ELSE "NUM_ENDERECO"::TEXT || faf.dsc_modificador
           END
       END AS "addr:housenumber", -- field is built in 9 minutes
       CASE 
         WHEN substring(
           upper(unaccent(a2l.complemento_completo))
           FROM '\m(?:KM|KILOMETRO|QUILOMETRO)\M[\s:-]*(\d{1,4})'
         ) IS NOT NULL THEN substring(
             upper(unaccent(a2l.complemento_completo))
             FROM '\m(?:KM|KILOMETRO|QUILOMETRO)\M[\s:-]*(\d{1,4})'
           )
         WHEN upper(faf.dsc_modificador) = 'KM' AND "NUM_ENDERECO" > 0 AND "NUM_ENDERECO" < 1000 THEN "NUM_ENDERECO"::TEXT
         ELSE NULL
       END AS "addr:milestone" -- field is built in 10 minutes
FROM public.dados_tipos_corrigidos AS dtc
LEFT JOIN final_addresses.organized_addresses_2nd_line AS a2l ON dtc.id = a2l.id
LEFT JOIN formatted_text.all_fields AS faf ON dtc.id = faf.id;
--
-- Remove addr:milestone = 0
UPDATE final_addresses.precomputed_fields_from_2nd_line_and_formatted_text
   SET "addr:milestone" = NULL
WHERE "addr:milestone"::SMALLINT = 0;


-- Compute if a domicile has an associated face geometry
   -- It runs in 7 minutes
DROP TABLE IF EXISTS  final_addresses.domicile_has_city_block_face;
CREATE TABLE final_addresses.domicile_has_city_block_face AS
SELECT 
    dtc.id,
    (f.cd_face IS NOT NULL) AS "NOT_A_TAG:_has_city_block_face"
FROM public.dados_tipos_corrigidos dtc
LEFT JOIN public.faces_de_logradouros AS f
  ON f.cd_setor = dtc."COD_SETOR"
 AND f.cd_quadra::SMALLINT = dtc."NUM_QUADRA"
 AND f.cd_face::SMALLINT   = dtc."NUM_FACE"
LEFT JOIN (
    SELECT
        id,
        MIN(geom_direcionada_com_offset_8) AS geom_direcionada_com_offset_8
    FROM public.faces_de_logradouros_direcionadas_com_offset_4_e_8
    GROUP BY id
) fld ON fld.id = f.id;


-- Extract data that are obtained from grouped geometries : BEGIN --

   -- Group units and housenumbers (domiciles) from the same addresses and create an id for each group | EXCEPT POIs
      -- It runs in 26 minutes
      -- NOTE: Run each step a time
   DROP TABLE IF EXISTS final_addresses.grouped_addresses_ids_no_pois;
   CREATE TABLE IF NOT EXISTS final_addresses.grouped_addresses_ids_no_pois AS
   SELECT 
       dtc.id,
       -- canonical address key
       concat_ws('|',
           dtc."COD_SETOR",
           dtc."NUM_QUADRA",
           dtc."NUM_FACE",
           fft."addr:street",
           fft."addr:place",
           lft."addr:housenumber",
           f2l."addr:unit"
       ) AS _grouped_domiciles_name,
       -- deterministic group id
       hashtextextended(
           concat_ws('|',
               dtc."COD_SETOR",
               dtc."NUM_QUADRA",
               dtc."NUM_FACE",
               fft."addr:street",
               fft."addr:place",
               lft."addr:housenumber",
               f2l."addr:unit"
           ),
           0 -- "seed" : Change it in case the result does not produce unique group ids
       ) AS _grouped_domiciles_id
   FROM public.dados_tipos_corrigidos AS dtc
   LEFT JOIN final_addresses.precomputed_fields_from_formatted_text AS fft              ON fft.id = dtc.id
   LEFT JOIN final_addresses.precomputed_fields_from_2nd_line_and_formatted_text AS lft ON lft.id = dtc.id
   LEFT JOIN final_addresses.precomputed_fields_from_2nd_line AS f2l                    ON f2l.id = dtc.id
   LEFT JOIN pois.attachable_table_unwrapped AS atu                                     ON f2l.id = atu.id
   -- Ignore POIs because they will be put in their own geometry:
   WHERE dtc."NV_GEO_COORD" < 4 -- ignore low-quality coords
      AND ( dtc."DSC_ESTABELECIMENTO" IS NULL
            OR (     dtc."DSC_ESTABELECIMENTO" IS NOT NULL
                 AND atu."NOT_A_TAG:_ignore_me" IS True
               )
         );

      -- Test to check the uniqueness of grouped data "id"
         -- ATTENTION: If the select below fetches any data, try another way of obtaining group ids. Changing "seed" value can help
         -- Create temporay index
         CREATE INDEX IF NOT EXISTS tmp_idx_grouped_domiciles_id ON final_addresses.grouped_addresses_ids_no_pois (_grouped_domiciles_id);
         -- Remember: Query returns empty -> All fine!!!
         SELECT * -- it runs in 7 minutes
         FROM final_addresses.grouped_addresses_ids_no_pois t
         WHERE _grouped_domiciles_id IN (
             SELECT _grouped_domiciles_id
             FROM final_addresses.grouped_addresses_ids_no_pois
             GROUP BY _grouped_domiciles_id
             HAVING COUNT(DISTINCT _grouped_domiciles_name) > 1
         )
         ORDER BY _grouped_domiciles_id, _grouped_domiciles_name;


   -- Compute associated face geometry from public.faces_de_logradouros_direcionadas_com_offset_4_e_8
      -- It runs in 25 minutes
   DROP TABLE IF EXISTS  final_addresses.precomputed_fields_from_faces;
   CREATE TABLE final_addresses.precomputed_fields_from_faces AS
   SELECT 
       dtc.id,
       COALESCE(fld.geom_direcionada_com_offset_8::geometry,f.geom::geometry)::geometry AS associated_face_geometry
       -- (f.cd_face IS NOT NULL) AS "NOT_A_TAG:_has_city_block_face" -- Determined in another table
   FROM public.dados_tipos_corrigidos dtc
   LEFT JOIN public.faces_de_logradouros f
     ON f.cd_setor = dtc."COD_SETOR"
    AND f.cd_quadra::SMALLINT = dtc."NUM_QUADRA"
    AND f.cd_face::SMALLINT   = dtc."NUM_FACE"
   LEFT JOIN (
       SELECT
           id,
           MIN(geom_direcionada_com_offset_8) AS geom_direcionada_com_offset_8
       FROM public.faces_de_logradouros_direcionadas_com_offset_4_e_8
       GROUP BY id
   ) fld ON fld.id = f.id;


   -- Extract data from grouped points AND THEN unwrapped it to the final domicile id
      -- It runs in 1.6 hour
   DROP TABLE IF EXISTS       final_addresses.extracted_data_from_grouped_points;
   CREATE TABLE IF NOT EXISTS final_addresses.extracted_data_from_grouped_points AS
   SELECT gid._grouped_domiciles_id,
          --array_agg(gid."id" ORDER BY gid."id") AS domiciles_id_list, -- field is built in 7 minutes | depreciated
          array_agg(dtc."COD_UNICO_ENDERECO"::text ORDER BY dtc."COD_UNICO_ENDERECO") AS "COD_UNICO_ENDERECO_complete_list", -- field is built in 10 minutes
          CASE
            WHEN length(format_into_intervals(array_agg(dtc."COD_UNICO_ENDERECO"::text ORDER BY dtc."COD_UNICO_ENDERECO"))) > 255
            THEN regexp_replace(left(format_into_intervals(array_agg(dtc."COD_UNICO_ENDERECO"::text ORDER BY dtc."COD_UNICO_ENDERECO")), 255), ';[^;]*$', '')
            ELSE format_into_intervals(array_agg(dtc."COD_UNICO_ENDERECO"::text ORDER BY dtc."COD_UNICO_ENDERECO"))
          END AS "IBGE:COD_UNICO_ENDERECO", -- >> compact list << -- field is built in 29 minutes
          format_into_intervals(array_agg(DISTINCT a2l.apartamento)||array_agg(DISTINCT a2l.quitinete)) AS "addr:flats", -- field is built in 12 minutes
          min(gid._grouped_domiciles_name) AS _grouped_domiciles_name, -- field is built in 19 minutes
          CASE
             WHEN count(fff.associated_face_geometry) > 0 THEN
                ST_ClosestPoint(MIN(fff.associated_face_geometry)::geometry, ST_Centroid(ST_Collect(ffd.geometry_original)))
             ELSE ST_Centroid(ST_Collect(ffd.geometry_original))
          END AS geometry_grouped  -- field is built in 37 minutes
   FROM               public.dados_tipos_corrigidos            AS dtc
   LEFT JOIN final_addresses.organized_addresses_2nd_line      AS a2l ON a2l.id = dtc.id
   LEFT JOIN final_addresses.precomputed_fields_from_faces     AS fff ON fff.id = dtc.id
   LEFT JOIN final_addresses.precomputed_fields_from_domiciles AS ffd ON ffd.id = dtc.id
   LEFT JOIN final_addresses.grouped_addresses_ids_no_pois     AS gid ON gid.id = dtc.id
   GROUP BY gid._grouped_domiciles_id;


   -- Unwrap table final_addresses.extracted_data_from_grouped_points to make 1 row for each domicile
      -- It runs in 24 minutes
   DROP TABLE IF EXISTS final_addresses.unwrapped_extracted_data_from_grouped_points;
   CREATE TABLE final_addresses.unwrapped_extracted_data_from_grouped_points AS
   SELECT
       gid._grouped_domiciles_id,
       gid.id,
       d."COD_UNICO_ENDERECO_complete_list",
       d."IBGE:COD_UNICO_ENDERECO",
       d."addr:flats",
       d.geometry_grouped,
       d._grouped_domiciles_name
   FROM final_addresses.grouped_addresses_ids_no_pois gid
   JOIN final_addresses.extracted_data_from_grouped_points d
     ON d._grouped_domiciles_id = gid._grouped_domiciles_id;


   -- Complete data in points that were not covered by grouped geometries | ONLY POIs
      -- It runs in 15 minutes
   DROP TABLE IF EXISTS final_addresses.grouped_addresses_ids_only_pois;
   CREATE TABLE IF NOT EXISTS final_addresses.grouped_addresses_ids_only_pois AS
   SELECT 
       NULL::BIGINT AS _grouped_domiciles_id, -- group id (in this case, NULL)
       dtc.id,
       ARRAY[dtc."COD_UNICO_ENDERECO"::TEXT] AS "COD_UNICO_ENDERECO_complete_list",
       dtc."COD_UNICO_ENDERECO"::TEXT AS "IBGE:COD_UNICO_ENDERECO",
       NULL AS "addr:flats",
       CASE
         WHEN fff.associated_face_geometry IS NOT NULL THEN
           ST_ClosestPoint(
             fff.associated_face_geometry,
             ffd.geometry_original
           )
         ELSE
           ffd.geometry_original
       END AS geometry_grouped, -- (although the name, in this case, it is just 1 geometry)
       NULL AS _grouped_domiciles_name
   FROM public.dados_tipos_corrigidos AS dtc
   --LEFT JOIN final_addresses.precomputed_fields_from_formatted_text AS fft ON fft.id = dtc.id
   LEFT JOIN final_addresses.precomputed_fields_from_faces          AS fff ON fff.id = dtc.id
   LEFT JOIN final_addresses.precomputed_fields_from_domiciles      AS ffd ON ffd.id = dtc.id
   LEFT JOIN            pois.attachable_table_unwrapped             AS atu ON atu.id = dtc.id
   -- Ignore POIs because they will be put in their own geometry:
   WHERE dtc."NV_GEO_COORD" < 4 -- ignore low-quality coords
     AND dtc."DSC_ESTABELECIMENTO" IS NOT NULL
     AND atu."NOT_A_TAG:_ignore_me" IS NOT True;


   -- Complete data in points that were not covered by grouped geometries | ONLY POIs
      -- It runs in 33 minutes
   DROP TABLE IF EXISTS       final_addresses.fields_filled_groupedly;
   CREATE TABLE IF NOT EXISTS final_addresses.fields_filled_groupedly AS
   SELECT * FROM final_addresses.grouped_addresses_ids_only_pois
   UNION ALL
   SELECT * FROM final_addresses.unwrapped_extracted_data_from_grouped_points;

   -- Drop temporay index
   DROP INDEX IF EXISTS tmp_idx_grouped_domiciles_id;

   -- Drop temporary tables
   DROP TABLE IF EXISTS final_addresses.grouped_addresses_ids_no_pois;
   DROP TABLE IF EXISTS final_addresses.precomputed_fields_from_faces;
   DROP TABLE IF EXISTS final_addresses.extracted_data_from_grouped_points;
   DROP TABLE IF EXISTS final_addresses.grouped_addresses_ids_only_pois;
   DROP TABLE IF EXISTS final_addresses.unwrapped_extracted_data_from_grouped_points;


-- Extract data that are obtained from grouped geometries : END   --


-- Obtain the distance the point was moved and in which direction
      -- It runs in 20 minutes
DROP TABLE IF EXISTS final_addresses.moving_distances_and_direction;
CREATE TABLE IF NOT EXISTS final_addresses.moving_distances_and_direction AS
SELECT ffg.id,
       -- Distance in meters (EPSG:5880)
       CASE
           WHEN ffg.geometry_grouped IS NOT NULL
            AND fdo.geometry_original IS NOT NULL
           THEN ROUND(
               ST_Distance(
                   ST_Transform(ffg.geometry_grouped, 5880),
                   ST_Transform(fdo.geometry_original, 5880)
               )::numeric,
               2
           )
           ELSE NULL
       END AS _distance_moved_meters,
       -- Direction/movement geometry
       CASE
           WHEN ffg.geometry_grouped IS NOT NULL
            AND fdo.geometry_original IS NOT NULL
           THEN ST_MakeLine(
               fdo.geometry_original,
               ffg.geometry_grouped
           )
           ELSE NULL
       END AS _direction_moved
FROM final_addresses.fields_filled_groupedly AS ffg
LEFT JOIN final_addresses.precomputed_fields_from_domiciles AS fdo ON fdo.id = ffg.id;


-- Join all tables processed in this file : BEGIN --

   -- Step 01
   DROP TABLE IF EXISTS final_addresses.final_addresses_plus_extra_fields_step_01;
   CREATE TABLE IF NOT EXISTS final_addresses.final_addresses_plus_extra_fields_step_01 AS -- It runs in 7 minutes
   SELECT 
          -- Fields from final_addresses.precomputed_fields_from_domiciles_and_ibge
             fdi.id,
             fdi."addr:city",
          -- Fields from final_addresses.precomputed_fields_from_domiciles_and_ibge_and_formatted_text
             ift."addr:suburb"
   FROM      final_addresses.precomputed_fields_from_domiciles_and_ibge                    AS fdi
   LEFT JOIN final_addresses.precomputed_fields_from_domiciles_and_ibge_and_formatted_text AS ift ON ift.id = fdi.id;
   
      -- Drop processed tables to release hard disk
      DROP TABLE IF EXISTS final_addresses.precomputed_fields_from_domiciles_and_ibge;
      DROP TABLE IF EXISTS final_addresses.precomputed_fields_from_domiciles_and_ibge_and_formatted_text;
   
   -- Step 02
   DROP TABLE IF EXISTS final_addresses.final_addresses_plus_extra_fields_step_02;
   CREATE TABLE IF NOT EXISTS final_addresses.final_addresses_plus_extra_fields_step_02 AS -- It runs in 12 minutes
   SELECT 
          -- Fields from final_addresses.precomputed_fields_from_domiciles_and_ibge
             stp.id,
             stp."addr:city",
          -- Fields from final_addresses.precomputed_fields_from_domiciles_and_ibge_and_formatted_text
             stp."addr:suburb",
          -- Fields from final_addresses.precomputed_fields_from_domiciles
             fdo."addr:postcode",
             fdo.geometry_original
   FROM      final_addresses.final_addresses_plus_extra_fields_step_01                     AS stp
   LEFT JOIN final_addresses.precomputed_fields_from_domiciles                             AS fdo ON fdo.id = stp.id;
   
      -- Drop processed tables to release hard disk
      DROP TABLE IF EXISTS final_addresses.final_addresses_plus_extra_fields_step_01;
      DROP TABLE IF EXISTS final_addresses.precomputed_fields_from_domiciles;
   
   
   -- Step 03
   DROP TABLE IF EXISTS final_addresses.final_addresses_plus_extra_fields_step_03;
   CREATE TABLE IF NOT EXISTS final_addresses.final_addresses_plus_extra_fields_step_03 AS -- It runs in 20 minutes
   SELECT 
          -- Fields from final_addresses.precomputed_fields_from_domiciles_and_ibge
             stp.id,
             stp."addr:city",
          -- Fields from final_addresses.precomputed_fields_from_domiciles_and_ibge_and_formatted_text
             stp."addr:suburb",
          -- Fields from final_addresses.precomputed_fields_from_domiciles
             stp."addr:postcode",
             stp.geometry_original,
          -- Fields from final_addresses.precomputed_fields_from_formatted_text
             fft."addr:street",
             fft."addr:place"
   FROM      final_addresses.final_addresses_plus_extra_fields_step_02                     AS stp
   LEFT JOIN final_addresses.precomputed_fields_from_formatted_text                        AS fft ON fft.id = stp.id;
   
      -- Drop processed tables to release hard disk
      DROP TABLE IF EXISTS final_addresses.final_addresses_plus_extra_fields_step_02;
      DROP TABLE IF EXISTS final_addresses.precomputed_fields_from_formatted_text;
   
   -- Step 04
   DROP TABLE IF EXISTS final_addresses.final_addresses_plus_extra_fields_step_04;
   CREATE TABLE IF NOT EXISTS final_addresses.final_addresses_plus_extra_fields_step_04 AS -- It runs in 11 minutes
   SELECT 
          -- Fields from final_addresses.precomputed_fields_from_domiciles_and_ibge
             stp.id,
             stp."addr:city",
          -- Fields from final_addresses.precomputed_fields_from_domiciles_and_ibge_and_formatted_text
             stp."addr:suburb",
          -- Fields from final_addresses.precomputed_fields_from_domiciles
             stp."addr:postcode",
             stp.geometry_original,
          -- Fields from final_addresses.precomputed_fields_from_formatted_text
             stp."addr:street",
             stp."addr:place",
          -- Fields from final_addresses.precomputed_fields_from_2nd_line
             p2l."addr:block",
             p2l."addr:plot",
             p2l."addr:housename",
             p2l."addr:unit"
   FROM      final_addresses.final_addresses_plus_extra_fields_step_03                     AS stp
   LEFT JOIN final_addresses.precomputed_fields_from_2nd_line                              AS p2l ON p2l.id = stp.id;
   
      -- Drop processed tables to release hard disk
      DROP TABLE IF EXISTS final_addresses.final_addresses_plus_extra_fields_step_03;
      DROP TABLE IF EXISTS final_addresses.precomputed_fields_from_2nd_line;
   
   -- Step 05
   DROP TABLE IF EXISTS final_addresses.final_addresses_plus_extra_fields_step_05;
   CREATE TABLE IF NOT EXISTS final_addresses.final_addresses_plus_extra_fields_step_05 AS -- It runs in 12 minutes
   SELECT 
          -- Fields from final_addresses.precomputed_fields_from_domiciles_and_ibge
             stp.id,
             stp."addr:city",
          -- Fields from final_addresses.precomputed_fields_from_domiciles_and_ibge_and_formatted_text
             stp."addr:suburb",
          -- Fields from final_addresses.precomputed_fields_from_domiciles
             stp."addr:postcode",
             stp.geometry_original,
          -- Fields from final_addresses.precomputed_fields_from_formatted_text
             stp."addr:street",
             stp."addr:place",
          -- Fields from final_addresses.precomputed_fields_from_2nd_line
             stp."addr:block",
             stp."addr:plot",
             stp."addr:housename",
             stp."addr:unit",
          -- Fields from final_addresses.precomputed_fields_from_2nd_line_and_formatted_text
             f2f."addr:housenumber",
             f2f."addr:milestone"                                  -- !!! ATTENTION
   FROM      final_addresses.final_addresses_plus_extra_fields_step_04                     AS stp
   LEFT JOIN final_addresses.precomputed_fields_from_2nd_line_and_formatted_text           AS f2f ON f2f.id = stp.id;
   
      -- Drop processed tables to release hard disk
      DROP TABLE IF EXISTS final_addresses.final_addresses_plus_extra_fields_step_04;
      DROP TABLE IF EXISTS final_addresses.precomputed_fields_from_2nd_line_and_formatted_text;
   
   
   -- Step 06
   DROP TABLE IF EXISTS final_addresses.final_addresses_plus_extra_fields_step_06;
   CREATE TABLE IF NOT EXISTS final_addresses.final_addresses_plus_extra_fields_step_06 AS -- It runs in 17 minutes
   SELECT 
          -- Fields from final_addresses.precomputed_fields_from_domiciles_and_ibge
             stp.id,
             stp."addr:city",
          -- Fields from final_addresses.precomputed_fields_from_domiciles_and_ibge_and_formatted_text
             stp."addr:suburb",
          -- Fields from final_addresses.precomputed_fields_from_domiciles
             stp."addr:postcode",
             stp.geometry_original,
          -- Fields from final_addresses.precomputed_fields_from_formatted_text
             stp."addr:street",
             stp."addr:place",
          -- Fields from final_addresses.precomputed_fields_from_2nd_line
             stp."addr:block",
             stp."addr:plot",
             stp."addr:housename",
             stp."addr:unit",
          -- Fields from final_addresses.precomputed_fields_from_2nd_line_and_formatted_text
             stp."addr:housenumber",
             stp."addr:milestone",                                  -- !!! ATTENTION
          -- Fields from final_addresses.precomputed_farm_names
             far._farm_name                                                      -- !!! ATTENTION
   FROM      final_addresses.final_addresses_plus_extra_fields_step_05                     AS stp
   LEFT JOIN final_addresses.precomputed_farm_names                                        AS far ON far.id = stp.id;
   
      -- Drop processed tables to release hard disk
      DROP TABLE IF EXISTS final_addresses.final_addresses_plus_extra_fields_step_05;
      DROP TABLE IF EXISTS final_addresses.precomputed_farm_names;
   
   
   -- Step 07
   DROP TABLE IF EXISTS final_addresses.final_addresses_plus_extra_fields_step_07;
   CREATE TABLE IF NOT EXISTS final_addresses.final_addresses_plus_extra_fields_step_07 AS -- It runs in 50 minutes
   SELECT 
          -- Fields from final_addresses.precomputed_fields_from_domiciles_and_ibge
             stp.id,
             stp."addr:city",
          -- Fields from final_addresses.precomputed_fields_from_domiciles_and_ibge_and_formatted_text
             stp."addr:suburb",
          -- Fields from final_addresses.precomputed_fields_from_domiciles
             stp."addr:postcode",
             stp.geometry_original,
          -- Fields from final_addresses.precomputed_fields_from_formatted_text
             stp."addr:street",
             stp."addr:place",
          -- Fields from final_addresses.precomputed_fields_from_2nd_line
             stp."addr:block",
             stp."addr:plot",
             stp."addr:housename",
             stp."addr:unit",
          -- Fields from final_addresses.precomputed_fields_from_2nd_line_and_formatted_text
             stp."addr:housenumber",
             stp."addr:milestone",                                  -- !!! ATTENTION
          -- Fields from final_addresses.precomputed_farm_names
             stp._farm_name,                                                      -- !!! ATTENTION
          -- Fields from final_addresses.fields_filled_groupedly
             ffg."_grouped_domiciles_id",
             ffg."COD_UNICO_ENDERECO_complete_list",
             ffg."IBGE:COD_UNICO_ENDERECO",
             ffg."addr:flats",
             ffg."geometry_grouped",
             ffg."_grouped_domiciles_name"
   FROM      final_addresses.final_addresses_plus_extra_fields_step_06                     AS stp
   LEFT JOIN final_addresses.fields_filled_groupedly                                       AS ffg ON ffg.id = STP.id;
   
      -- Drop processed tables to release hard disk
      DROP TABLE IF EXISTS final_addresses.final_addresses_plus_extra_fields_step_06;
      DROP TABLE IF EXISTS final_addresses.fields_filled_groupedly;


   -- Step 08
   DROP TABLE IF EXISTS final_addresses.final_addresses_plus_extra_fields_step_08;
   CREATE TABLE IF NOT EXISTS final_addresses.final_addresses_plus_extra_fields_step_08 AS -- It runs in 1 hour
   SELECT 
          -- Fields from final_addresses.precomputed_fields_from_domiciles_and_ibge
             stp.id,
             stp."addr:city",
          -- Fields from final_addresses.precomputed_fields_from_domiciles_and_ibge_and_formatted_text
             stp."addr:suburb",
          -- Fields from final_addresses.precomputed_fields_from_domiciles
             stp."addr:postcode",
             stp.geometry_original,
          -- Fields from final_addresses.precomputed_fields_from_formatted_text
             stp."addr:street",
             stp."addr:place",
          -- Fields from final_addresses.precomputed_fields_from_2nd_line
             stp."addr:block",
             stp."addr:plot",
             stp."addr:housename",
             stp."addr:unit",
          -- Fields from final_addresses.precomputed_fields_from_2nd_line_and_formatted_text
             stp."addr:housenumber",
             stp."addr:milestone",                                  -- !!! ATTENTION
          -- Fields from final_addresses.precomputed_farm_names
             stp._farm_name,                                                      -- !!! ATTENTION
          -- Fields from final_addresses.fields_filled_groupedly
             stp."_grouped_domiciles_id",
             stp."COD_UNICO_ENDERECO_complete_list",
             stp."IBGE:COD_UNICO_ENDERECO",
             stp."addr:flats",
             stp."geometry_grouped",
             stp."_grouped_domiciles_name",
          -- Fields from final_addresses.moving_distances_and_direction
             mmd._distance_moved_meters,
             mmd._direction_moved
   FROM      final_addresses.final_addresses_plus_extra_fields_step_07                     AS stp
   LEFT JOIN final_addresses.moving_distances_and_direction                                AS mmd ON mmd.id = stp.id;
   
      -- Drop processed tables to release hard disk
      DROP TABLE IF EXISTS final_addresses.final_addresses_plus_extra_fields_step_07;
      DROP TABLE IF EXISTS final_addresses.moving_distances_and_direction;

   
   -- Step 09 - Final
   DROP TABLE IF EXISTS final_addresses.final_addresses_plus_extra_fields;
   CREATE TABLE IF NOT EXISTS final_addresses.final_addresses_plus_extra_fields AS -- It runs in 1 hour
   SELECT 
          -- Fields from final_addresses.precomputed_fields_from_domiciles_and_ibge
             stp.id,
             stp."addr:city",
          -- Fields from final_addresses.precomputed_fields_from_domiciles_and_ibge_and_formatted_text
             stp."addr:suburb",
          -- Fields from final_addresses.precomputed_fields_from_domiciles
             stp."addr:postcode",
             stp.geometry_original,
          -- Fields from final_addresses.precomputed_fields_from_formatted_text
             stp."addr:street",
             stp."addr:place",
          -- Fields from final_addresses.precomputed_fields_from_2nd_line
             stp."addr:block",
             stp."addr:plot",
             stp."addr:housename",
             stp."addr:unit",
          -- Fields from final_addresses.precomputed_fields_from_2nd_line_and_formatted_text
             stp."addr:housenumber",
             stp."addr:milestone",                                  -- !!! ATTENTION
          -- Fields from final_addresses.precomputed_farm_names
             stp._farm_name,                                                      -- !!! ATTENTION
          -- Fields from final_addresses.fields_filled_groupedly
             stp."_grouped_domiciles_id",
             stp."COD_UNICO_ENDERECO_complete_list",
             stp."IBGE:COD_UNICO_ENDERECO",
             stp."addr:flats",
             stp."geometry_grouped",
             stp."_grouped_domiciles_name",
          -- Fields from final_addresses.moving_distances_and_direction
             stp._distance_moved_meters,
             stp._direction_moved,
          -- Fields from final_addresses.domicile_has_city_block_face
             hcb."NOT_A_TAG:_has_city_block_face"
   FROM      final_addresses.final_addresses_plus_extra_fields_step_08                     AS stp
   LEFT JOIN final_addresses.domicile_has_city_block_face                                  AS hcb ON hcb.id = stp.id;
   
      -- Drop processed tables to release hard disk
      DROP TABLE IF EXISTS final_addresses.final_addresses_plus_extra_fields_step_08;
      DROP TABLE IF EXISTS final_addresses.domicile_has_city_block_face;

-- Join all tables processed in this file : END   --

-- Drop temporary indexes
DROP INDEX IF EXISTS idx_faces_lookup;                
DROP INDEX IF EXISTS idx_municipios_geocodigo_int;    
DROP INDEX IF EXISTS idx_dtc_id;                      
DROP INDEX IF EXISTS idx_faf_id;                      
DROP INDEX IF EXISTS idx_dtc_faces_keys;              
DROP INDEX IF EXISTS idx_dtc_cod_municipio;           
DROP INDEX IF EXISTS idx_municipios_geocodigo_integer;
--DROP INDEX IF EXISTS idx_a2l_id;
--DROP INDEX IF EXISTS tmp_idx_grouped_domiciles_id;



-- What is next?
   -- Run the converters on converters/README.md to convert the dataset into OSM files, geojsons, CVSs, etc.
   -- In case of reviewing the queries in the converters, use src/sql/test_final_addresses_tables.sql for tests



