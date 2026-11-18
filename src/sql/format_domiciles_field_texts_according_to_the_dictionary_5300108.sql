/*
   -- This query complements format_field_texts_according_to_the_dictionary.sql

   Applies ONLY to 5300108% (Município de Brasília)

*/

-- formatted_text Schema --
CREATE SCHEMA IF NOT EXISTS formatted_text;


---------------------------------------------------------------------
-- Transfer formated fields to its final destination
   -- If the from table does not exist, it was already transferred
   -- It is important to update the formatted fields often
      -- Remember to update always the dictionary for that
-- After running these queries, you must also run update statement on
-- ... format_field_texts_according_to_the_dictionary.sql
---------------------------------------------------------------------

  -- Transfer dsc_localidade.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py DSC_LOCALIDADE 5300108 reset
  DROP TABLE IF EXISTS formatted_text.dsc_localidade_5300108;
  CREATE TABLE formatted_text.dsc_localidade_5300108 AS
  SELECT *
  FROM dsc_localidade_5300108.final;
  DROP SCHEMA IF EXISTS dsc_localidade_5300108 CASCADE;
  
  -- Transfer nom_tipo_seglogr.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py NOM_TIPO_SEGLOGR 5300108 reset
  DROP TABLE IF EXISTS formatted_text.nom_tipo_seglogr_5300108;
  CREATE TABLE formatted_text.nom_tipo_seglogr_5300108 AS
  SELECT *
  FROM nom_tipo_seglogr_5300108.final;
  DROP SCHEMA IF EXISTS nom_tipo_seglogr_5300108 CASCADE;
  
  -- Transfer nom_titulo_seglogr.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py NOM_TITULO_SEGLOGR 5300108 reset
  DROP TABLE IF EXISTS formatted_text.nom_titulo_seglogr_5300108;
  CREATE TABLE formatted_text.nom_titulo_seglogr_5300108 AS
  SELECT *
  FROM nom_titulo_seglogr_5300108.final;
  DROP SCHEMA IF EXISTS nom_titulo_seglogr_5300108 CASCADE;
  
  -- Transfer nom_seglogr.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py NOM_SEGLOGR 5300108 reset
  DROP TABLE IF EXISTS formatted_text.nom_seglogr_5300108;
  CREATE TABLE formatted_text.nom_seglogr_5300108 AS
  SELECT *
  FROM nom_seglogr_5300108.final;
  DROP SCHEMA IF EXISTS nom_seglogr_5300108 CASCADE;
  
  -- Transfer dsc_modificador.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py DSC_MODIFICADOR 5300108 reset
  DROP TABLE IF EXISTS formatted_text.dsc_modificador_5300108;
  CREATE TABLE formatted_text.dsc_modificador_5300108 AS
  SELECT *
  FROM dsc_modificador_5300108.final;
  DROP SCHEMA IF EXISTS dsc_modificador_5300108 CASCADE;
  
  -- Transfer nom_comp_elem1.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py nom_comp_elem1 5300108 reset
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem1_5300108;
  CREATE TABLE formatted_text.nom_comp_elem1_5300108 AS
  SELECT *
  FROM nom_comp_elem1_5300108.final;
  DROP SCHEMA IF EXISTS nom_comp_elem1_5300108 CASCADE;
  
  -- Transfer val_comp_elem1.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py VAL_COMP_ELEM1 5300108 reset
  DROP TABLE IF EXISTS formatted_text.val_comp_elem1_5300108;
  CREATE TABLE formatted_text.val_comp_elem1_5300108 AS
  SELECT *
  FROM val_comp_elem1_5300108.final;
  DROP SCHEMA IF EXISTS val_comp_elem1_5300108 CASCADE;
  
  -- Transfer nom_comp_elem2.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py nom_comp_elem2 5300108 reset
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem2_5300108;
  CREATE TABLE formatted_text.nom_comp_elem2_5300108 AS
  SELECT *
  FROM nom_comp_elem2_5300108.final;
  DROP SCHEMA IF EXISTS nom_comp_elem2_5300108 CASCADE;
  
  -- Transfer val_comp_elem2.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py VAL_COMP_ELEM2 5300108 reset
  DROP TABLE IF EXISTS formatted_text.val_comp_elem2_5300108;
  CREATE TABLE formatted_text.val_comp_elem2_5300108 AS
  SELECT *
  FROM val_comp_elem2_5300108.final;
  DROP SCHEMA IF EXISTS val_comp_elem2_5300108 CASCADE;
  
  -- Transfer nom_comp_elem3.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py nom_comp_elem3 5300108 reset
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem3_5300108;
  CREATE TABLE formatted_text.nom_comp_elem3_5300108 AS
  SELECT *
  FROM nom_comp_elem3_5300108.final;
  DROP SCHEMA IF EXISTS nom_comp_elem3_5300108 CASCADE;
  
  -- Transfer val_comp_elem3.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py VAL_COMP_ELEM3 5300108 reset
  DROP TABLE IF EXISTS formatted_text.val_comp_elem3_5300108;
  CREATE TABLE formatted_text.val_comp_elem3_5300108 AS
  SELECT *
  FROM val_comp_elem3_5300108.final;
  DROP SCHEMA IF EXISTS val_comp_elem3_5300108 CASCADE;
  
  -- Transfer nom_comp_elem4.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py nom_comp_elem4 5300108 reset
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem4_5300108;
  CREATE TABLE formatted_text.nom_comp_elem4_5300108 AS
  SELECT *
  FROM nom_comp_elem4_5300108.final;
  DROP SCHEMA IF EXISTS nom_comp_elem4_5300108 CASCADE;
  
  -- Transfer val_comp_elem4.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py VAL_COMP_ELEM4 5300108 reset
  DROP TABLE IF EXISTS formatted_text.val_comp_elem4_5300108;
  CREATE TABLE formatted_text.val_comp_elem4_5300108 AS
  SELECT *
  FROM val_comp_elem4_5300108.final;
  DROP SCHEMA IF EXISTS val_comp_elem4_5300108 CASCADE;
  
  -- Transfer nom_comp_elem5.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py nom_comp_elem5 5300108 reset
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem5_5300108;
  CREATE TABLE formatted_text.nom_comp_elem5_5300108 AS
  SELECT *
  FROM nom_comp_elem5_5300108.final;
  DROP SCHEMA IF EXISTS nom_comp_elem5_5300108 CASCADE;
  
  -- Transfer val_comp_elem5.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py VAL_COMP_ELEM5 5300108 reset
  DROP TABLE IF EXISTS formatted_text.val_comp_elem5_5300108;
  CREATE TABLE formatted_text.val_comp_elem5_5300108 AS
  SELECT *
  FROM val_comp_elem5_5300108.final;
  DROP SCHEMA IF EXISTS val_comp_elem5_5300108 CASCADE;
  
  -- Transfer dsc_estabelecimento.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py DSC_ESTABELECIMENTO 5300108 reset
  DROP TABLE IF EXISTS formatted_text.dsc_estabelecimento_5300108;
  CREATE TABLE formatted_text.dsc_estabelecimento_5300108 AS
  SELECT *
  FROM dsc_estabelecimento_5300108.final;
  DROP SCHEMA IF EXISTS dsc_estabelecimento_5300108 CASCADE;

---------------------------------------------------------------------
-- Update the final and complete table formatted
   -- All tables above have to exist
---------------------------------------------------------------------

DROP TABLE IF EXISTS formatted_text.all_fields_5300108;
CREATE TABLE formatted_text.all_fields_5300108 AS
SELECT dtc.id,
       loc.dsc_localidade_formatted      AS dsc_localidade     ,     
       tpl.nom_tipo_seglogr_formatted    AS nom_tipo_seglogr   ,
       ttl.nom_titulo_seglogr_formatted  AS nom_titulo_seglogr ,
       nml.nom_seglogr_formatted         AS nom_seglogr        ,
       mdf.dsc_modificador_formatted     AS dsc_modificador    ,
       nc1.nom_comp_elem1_formatted      AS nom_comp_elem1     ,
       vc1.val_comp_elem1_formatted      AS val_comp_elem1     ,
       nc2.nom_comp_elem2_formatted      AS nom_comp_elem2     ,
       vc2.val_comp_elem2_formatted      AS val_comp_elem2     ,
       nc3.nom_comp_elem3_formatted      AS nom_comp_elem3     ,
       vc3.val_comp_elem3_formatted      AS val_comp_elem3     ,
       nc4.nom_comp_elem4_formatted      AS nom_comp_elem4     ,
       vc4.val_comp_elem4_formatted      AS val_comp_elem4     ,
       nc5.nom_comp_elem5_formatted      AS nom_comp_elem5     ,
       vc5.val_comp_elem5_formatted      AS val_comp_elem5     ,
       est.dsc_estabelecimento_formatted AS dsc_estabelecimento
FROM public.dados_tipos_corrigidos AS dtc
LEFT JOIN formatted_text.dsc_localidade_5300108      AS loc ON dtc."DSC_LOCALIDADE"      = loc."DSC_LOCALIDADE"
LEFT JOIN formatted_text.nom_tipo_seglogr_5300108    AS tpl ON dtc."NOM_TIPO_SEGLOGR"    = tpl."NOM_TIPO_SEGLOGR"
LEFT JOIN formatted_text.nom_titulo_seglogr_5300108  AS ttl ON dtc."NOM_TITULO_SEGLOGR"  = ttl."NOM_TITULO_SEGLOGR"
LEFT JOIN formatted_text.nom_seglogr_5300108         AS nml ON dtc."NOM_SEGLOGR"         = nml."NOM_SEGLOGR"
LEFT JOIN formatted_text.dsc_modificador_5300108     AS mdf ON dtc."DSC_MODIFICADOR"     = mdf."DSC_MODIFICADOR"
LEFT JOIN formatted_text.nom_comp_elem1_5300108      AS nc1 ON dtc."NOM_COMP_ELEM1"      = nc1."NOM_COMP_ELEM1"
LEFT JOIN formatted_text.val_comp_elem1_5300108      AS vc1 ON dtc."VAL_COMP_ELEM1"      = vc1."VAL_COMP_ELEM1"
LEFT JOIN formatted_text.nom_comp_elem2_5300108      AS nc2 ON dtc."NOM_COMP_ELEM2"      = nc2."NOM_COMP_ELEM2"
LEFT JOIN formatted_text.val_comp_elem2_5300108      AS vc2 ON dtc."VAL_COMP_ELEM2"      = vc2."VAL_COMP_ELEM2"
LEFT JOIN formatted_text.nom_comp_elem3_5300108      AS nc3 ON dtc."NOM_COMP_ELEM3"      = nc3."NOM_COMP_ELEM3"
LEFT JOIN formatted_text.val_comp_elem3_5300108      AS vc3 ON dtc."VAL_COMP_ELEM3"      = vc3."VAL_COMP_ELEM3"
LEFT JOIN formatted_text.nom_comp_elem4_5300108      AS nc4 ON dtc."NOM_COMP_ELEM4"      = nc4."NOM_COMP_ELEM4"
LEFT JOIN formatted_text.val_comp_elem4_5300108      AS vc4 ON dtc."VAL_COMP_ELEM4"      = vc4."VAL_COMP_ELEM4"
LEFT JOIN formatted_text.nom_comp_elem5_5300108      AS nc5 ON dtc."NOM_COMP_ELEM5"      = nc5."NOM_COMP_ELEM5"
LEFT JOIN formatted_text.val_comp_elem5_5300108      AS vc5 ON dtc."VAL_COMP_ELEM5"      = vc5."VAL_COMP_ELEM5"
LEFT JOIN formatted_text.dsc_estabelecimento_5300108 AS est ON dtc."DSC_ESTABELECIMENTO" = est."DSC_ESTABELECIMENTO"
WHERE dtc."COD_SETOR" LIKE '5300108%';


-- NOTE: Now go to the main query and update it with this one: /src/sql/format_domiciles_field_texts_according_to_the_dictionary_5300108.sql



---------------------------------------------------------------------
-- Drop temporay/intermediary tables that are not used anymore
---------------------------------------------------------------------


  -- NOTE: After droping temporary tables in the main query, it is time to drop the following tables too.
  -- NEVER EVER remove the following tables before using them to update the main query

  -- DROP TABLE IF EXISTS formatted_text.dsc_localidade_5300108; -- Used in other tables (consider replace by all_fieds)
  DROP TABLE IF EXISTS formatted_text.nom_tipo_seglogr_5300108;
  DROP TABLE IF EXISTS formatted_text.nom_titulo_seglogr_5300108;
  DROP TABLE IF EXISTS formatted_text.nom_seglogr_5300108;
  DROP TABLE IF EXISTS formatted_text.dsc_modificador_5300108;
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem1_5300108;
  DROP TABLE IF EXISTS formatted_text.val_comp_elem1_5300108;
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem2_5300108;
  DROP TABLE IF EXISTS formatted_text.val_comp_elem2_5300108;
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem3_5300108;
  DROP TABLE IF EXISTS formatted_text.val_comp_elem3_5300108;
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem4_5300108;
  DROP TABLE IF EXISTS formatted_text.val_comp_elem4_5300108;
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem5_5300108;
  DROP TABLE IF EXISTS formatted_text.val_comp_elem5_5300108;
  -- DROP TABLE IF EXISTS formatted_text.dsc_estabelecimento; -- Used in other tables (consider replace by all_fieds)



