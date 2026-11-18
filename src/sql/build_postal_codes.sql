------------------------------------------------------------------------
-- Create a table of postal codes that occurs in only one street name --
--        BEGIN                                                       --
------------------------------------------------------------------------

    -- Create schema cep
    CREATE SCHEMA IF NOT EXISTS cep;

    -- Count how many records share the same COD_SETOR, NUM_QUADRA, NUM_FACE, and CEP within the current municipality.
      DROP TABLE IF EXISTS cep.ceps_logradouro_temp01;
      CREATE TABLE cep.ceps_logradouro_temp01 AS
      SELECT 
          "COD_SETOR",
          "NUM_QUADRA"::TEXT AS cd_quadra,
          "NUM_FACE"::TEXT AS cd_face,
          "CEP",
          COUNT(*) AS count
      FROM public.dados_tipos_corrigidos
      GROUP BY "COD_SETOR", "NUM_QUADRA", "NUM_FACE", "CEP";

    -- Sum the count values for each unique combination of COD_SETOR, cd_quadra, and cd_face
    DROP TABLE IF EXISTS cep.ceps_logradouro_temp02;
    CREATE TABLE cep.ceps_logradouro_temp02 AS
    SELECT 
       "COD_SETOR",
       cd_quadra,
       cd_face,
       SUM(count) AS total
    FROM cep.ceps_logradouro_temp01
    GROUP BY "COD_SETOR", cd_quadra, cd_face;  

    -- Select the most common CEP (the one with the highest count) for each unique combination of COD_SETOR, cd_quadra, and cd_face
    DROP TABLE IF EXISTS cep.ceps_logradouro_temp03;
    CREATE TABLE cep.ceps_logradouro_temp03 AS
    SELECT DISTINCT ON ("COD_SETOR", cd_quadra, cd_face)
        "COD_SETOR",
        cd_quadra,
        cd_face,
        "CEP" AS most_common_cep,
        count
    FROM cep.ceps_logradouro_temp01
    ORDER BY "COD_SETOR", cd_quadra, cd_face, count DESC;

    -- Group records by COD_SETOR, cd_quadra, and cd_face, and creates an array of all distinct CEPs
	-- for each group, formatting them with a hyphen (e.g., 12345678 -> 12345-678).
    DROP TABLE IF EXISTS cep.ceps_logradouro_temp04;
    CREATE TABLE cep.ceps_logradouro_temp04 AS
    SELECT 
        "COD_SETOR",
        cd_quadra,
        cd_face,
        ARRAY_AGG(DISTINCT REGEXP_REPLACE("CEP", '(\d{5})(\d{3})', '\1-\2')) AS all_ceps
    FROM cep.ceps_logradouro_temp01
    GROUP BY "COD_SETOR", cd_quadra, cd_face;

    -- It joins the tables with the most common CEP, total counts, and all distinct CEPs per 
	-- COD_SETOR, cd_quadra, and cd_face, then formats the most common CEP with a hyphen and
	-- calculates its percentage usage within the group.
    DROP TABLE IF EXISTS cep.ceps_logradouro_temp05;
    CREATE TABLE cep.ceps_logradouro_temp05 AS
    SELECT 
        m."COD_SETOR",
        m.cd_quadra,
        m.cd_face,
        REGEXP_REPLACE(m.most_common_cep, '(\d{5})(\d{3})', '\1-\2') AS most_common_cep,
        ROUND(100.0 * m.count / NULLIF(t.total, 0), 1) AS usage_percent,
        a.all_ceps
    FROM cep.ceps_logradouro_temp03 m
    JOIN cep.ceps_logradouro_temp02 t ON t."COD_SETOR" = m."COD_SETOR" AND t.cd_quadra = m.cd_quadra AND t.cd_face = m.cd_face
    JOIN cep.ceps_logradouro_temp04 a ON a."COD_SETOR" = m."COD_SETOR" AND a.cd_quadra = m.cd_quadra AND a.cd_face = m.cd_face;

    -- Join formatted street names and geometries from faces_de_logradouros with the most common CEP data 
	-- from ceps_logradouro_temp05, and includes CEP usage percentage 
	-- and all associated CEPs for each street segment.
      DROP TABLE IF EXISTS cep.ceps_logradouro_temp06;
      CREATE TABLE cep.ceps_logradouro_temp06 AS
      SELECT
         INITCAP(
           REGEXP_REPLACE(
             COALESCE(fl.nm_tip_log, '') || ' ' || COALESCE(fl.nm_tit_log, '') || ' ' || COALESCE(fl.nm_log, ''), 
             '\s+', ' ', 'g'
           )
         ) AS street_name,
         ca.most_common_cep AS postal_code, --"name",
         ca.usage_percent AS cep_percentage_usage,
         ca.all_ceps,
         fl.geom AS geometry,
		 fl.id
      FROM public.faces_de_logradouros fl
      JOIN cep.ceps_logradouro_temp05 ca
        ON fl.cd_setor = ca."COD_SETOR"
       AND CAST(fl.cd_quadra AS INTEGER) =  CAST(ca.cd_quadra AS INTEGER)
       AND CAST(fl.cd_face AS INTEGER) =  CAST(ca.cd_face AS INTEGER);

    -- Count how many distinct street names are associated with each postal code
    DROP TABLE IF EXISTS cep.ceps_logradouro_temp07;
    CREATE TABLE cep.ceps_logradouro_temp07 AS
    SELECT 
        postal_code AS cep,
        COUNT(DISTINCT street_name) AS distinct_street_name_count
    FROM cep.ceps_logradouro_temp06
    GROUP BY postal_code;

    -- Filter only those CEPs that appear with ONE distinct street name
    DROP TABLE IF EXISTS cep.ceps_logradouro_temp08;
    CREATE TABLE cep.ceps_logradouro_temp08 AS
    SELECT cep
    FROM cep.ceps_logradouro_temp07
    WHERE distinct_street_name_count = 1;

    -- Get id and cep from temp06 where the CEP is among those with 1 street only
    DROP TABLE IF EXISTS cep.ceps_logradouro_temp09;
    CREATE TABLE cep.ceps_logradouro_temp09 AS
    SELECT 
        cl.id,
        cl.postal_code AS cep
    FROM cep.ceps_logradouro_temp06 cl
    JOIN cep.ceps_logradouro_temp08 b
      ON cl.postal_code = b.cep;

	-- Update final table
    DROP TABLE IF EXISTS cep.faces_de_logradouros_ceps_unicos;
    CREATE TABLE cep.faces_de_logradouros_ceps_unicos AS
	SELECT * FROM cep.ceps_logradouro_temp09;

    -- Indexes to speed up later queries
    DROP INDEX IF EXISTS idx_faces_logradouros_ceps_unicos_id;
    CREATE INDEX IF NOT EXISTS idx_faces_logradouros_ceps_unicos_id
    ON cep.faces_de_logradouros_ceps_unicos (id);
    DROP INDEX IF EXISTS idx_faces_logradouros_ceps_unicos_cep;
    CREATE INDEX IF NOT EXISTS idx_faces_logradouros_ceps_unicos_cep
    ON cep.faces_de_logradouros_ceps_unicos (cep);

	-- Drop temporary tables
    DROP TABLE IF EXISTS cep.ceps_logradouro_temp01;
    DROP TABLE IF EXISTS cep.ceps_logradouro_temp02;
    DROP TABLE IF EXISTS cep.ceps_logradouro_temp03;
    DROP TABLE IF EXISTS cep.ceps_logradouro_temp04;
    DROP TABLE IF EXISTS cep.ceps_logradouro_temp05;
    DROP TABLE IF EXISTS cep.ceps_logradouro_temp06;
    DROP TABLE IF EXISTS cep.ceps_logradouro_temp07;
    DROP TABLE IF EXISTS cep.ceps_logradouro_temp08;
    DROP TABLE IF EXISTS cep.ceps_logradouro_temp09;


------------------------------------------------------------------------
-- Create a table of postal codes that occurs in only one street name --
--        END                                                       --
------------------------------------------------------------------------

-- Create relation between block faces and localidade/suburb name
DROP TABLE IF EXISTS cep.faces_localidade;
CREATE TABLE cep.faces_localidade AS

   WITH cep_base AS (
   SELECT
   id,
   regexp_replace(cep, '\D', '', 'g')::INTEGER AS cep_num
   FROM public.faces_de_logradouros_ceps_unicos
   ),
   
   localidade_most_common AS (
   SELECT
   cb.id,
   dtc."DSC_LOCALIDADE",
   COUNT(*) AS freq
   FROM cep_base cb
   LEFT JOIN public.dados_tipos_corrigidos dtc
   ON cb.cep_num = dtc."CEP"::INTEGER
   GROUP BY cb.id, dtc."DSC_LOCALIDADE"
   )
   
   SELECT DISTINCT ON (id)
   id,
   "DSC_LOCALIDADE"
   FROM localidade_most_common
   ORDER BY id, freq DESC;

   -- Indexes for faster joins later
   CREATE INDEX idx_faces_localidade_id ON cep.faces_localidade (id);
   CREATE INDEX idx_faces_localidade_dsc ON cep.faces_localidade ("DSC_LOCALIDADE");





-- Create table with faces, street name, suburb name, municipality name and state name
DROP TABLE IF EXISTS cep.cep_com_rua_bairro_municipio_estado;
CREATE TABLE IF NOT EXISTS cep.cep_com_rua_bairro_municipio_estado AS
   
   WITH cep_base AS (
   -- Base table
   SELECT
   id,
   cep
   FROM public.faces_de_logradouros_ceps_unicos
   )
   
   SELECT
   cb.id,
   cb.cep,
   
   -- Build street name
   TRIM(
       REGEXP_REPLACE(
           CONCAT_WS(' ',
               ftt.nm_tip_log,
               ftt.nm_tit_log,
               ftt.nm_log
           ),
           '\s+',
           ' ',
           'g'
       )
   ) AS logradouro,
   
   -- Get normalized localidade
   dl.dsc_localidade_formatted AS localidade,
   
   mun.nome AS municipio,
   
   CASE LEFT(fl.cd_setor, 2)
       WHEN '11' THEN 'RO'
       WHEN '12' THEN 'AC'
       WHEN '13' THEN 'AM'
       WHEN '14' THEN 'RR'
       WHEN '15' THEN 'PA'
       WHEN '16' THEN 'AP'
       WHEN '17' THEN 'TO'
       WHEN '21' THEN 'MA'
       WHEN '22' THEN 'PI'
       WHEN '23' THEN 'CE'
       WHEN '24' THEN 'RN'
       WHEN '25' THEN 'PB'
       WHEN '26' THEN 'PE'
       WHEN '27' THEN 'AL'
       WHEN '28' THEN 'SE'
       WHEN '29' THEN 'BA'
       WHEN '31' THEN 'MG'
       WHEN '32' THEN 'ES'
       WHEN '33' THEN 'RJ'
       WHEN '35' THEN 'SP'
       WHEN '41' THEN 'PR'
       WHEN '42' THEN 'SC'
       WHEN '43' THEN 'RS'
       WHEN '50' THEN 'MS'
       WHEN '51' THEN 'MT'
       WHEN '52' THEN 'GO'
       WHEN '53' THEN 'DF'
       ELSE LEFT(fl.cd_setor, 2)
   END AS uf,
   
   LEFT(fl.cd_setor, 7) AS cod_municipio,
   LEFT(fl.cd_setor, 2) AS cod_estado,
   fl.geom
   
   FROM cep_base cb
   
   LEFT JOIN public.faces_de_logradouros fl
   ON cb.id = fl.id
   
   LEFT JOIN formatted_text.all_faces_fields ftt
   ON ftt.id = fl.id
   
   LEFT JOIN ibge.municipios mun
   ON mun.geocodigo::TEXT = LEFT(fl.cd_setor, 7)
   
   -- Use the precomputed table
   LEFT JOIN cep.faces_localidade cl
   ON cl.id = cb.id
   
   -- Get formatted value
   LEFT JOIN formatted_text.dsc_localidade dl
   ON dl."DSC_LOCALIDADE" = cl."DSC_LOCALIDADE"
   
   --WHERE fl.cd_setor LIKE '4303004%'
   --LIMIT 50
   ;


-- Merge geometries with same postal code (CEP))
DROP TABLE IF EXISTS cep.cep_com_rua_bairro_municipio_estado_buffer15_grouped_by_cep;
CREATE TABLE IF NOT EXISTS cep.cep_com_rua_bairro_municipio_estado_buffer15_grouped_by_cep AS
   SELECT
   cep,
   logradouro,
   localidade,
   municipio,
   uf,
   cod_municipio,
   cod_estado,
   ST_Transform(ST_Union(ST_Buffer(ST_Transform(geom, 3857),15)),4326) AS geom -- Merge geometries using a 15m buffer in metric CRS, then convert back to WGS84
   FROM cep.cep_com_rua_bairro_municipio_estado
   -- WHERE cep LIKE '513%' -- for tests
   GROUP BY cod_estado, uf, cod_municipio, municipio, localidade, cep, logradouro
   ;









--/* -- JOIN TEST

--*/

/* -- OTHERS TESTS

-- Wrapped geometries option
DROP TABLE IF EXISTS public.ceps_logradouro_2616407_temp08;
CREATE TABLE public.ceps_logradouro_2616407_temp08 AS
SELECT 
    postal_code,
    all_street_names[1] AS street_name, -- Consider only CEP - Street Name relations 1:1
	--'residential' AS highway,
    merged_geometry
FROM public.ceps_logradouro_2616407_temp07
WHERE distinct_street_name_count = 1;

-- Unwrapped geometries option
DROP TABLE IF EXISTS public.ceps_logradouro_2616407_temp09;
CREATE TABLE public.ceps_logradouro_2616407_temp09 AS
SELECT 
    postal_code,
    street_name,
    (ST_Dump(merged_geometry)).geom AS geometry
FROM public.ceps_logradouro_2616407_temp08;

-- Version containing text rendered as geometry
    -- render_text_as_geometry is available at https://github.com/santamariense/postgis_render_text_as_geometry
DROP TABLE IF EXISTS public.ceps_logradouro_2616407_temp10;
CREATE TABLE public.ceps_logradouro_2616407_temp10 AS
SELECT (ST_Dump(geometry)).geom AS geometry FROM (
    SELECT 
        postal_code,
    	render_text_as_geometry(postal_code,0.5,'LINES',ST_LineMerge(geometry),-10,5) AS geometry
    FROM public.ceps_logradouro_2616407_temp09 UNION ALL
    SELECT 
        street_name,
    	render_text_as_geometry(street_name,0.4,'LINES',ST_LineMerge(geometry),0,2) AS geometry
    FROM public.ceps_logradouro_2616407_temp09
);

*/