/*
   -- Count of distinct values from each original field

      "DSC_ESTABELECIMENTO"  | 5245192
      "DSC_LOCALIDADE"       |  235698
      "DSC_MODIFICADOR"      |  156943
      "NOM_COMP_ELEM1"       |      71
      "NOM_COMP_ELEM2"       |      70
      "NOM_COMP_ELEM3"       |      69
      "NOM_COMP_ELEM4"       |      67
      "NOM_COMP_ELEM5"       |      61
      "NOM_SEGLOGR"          | 1264818
      "NOM_TIPO_SEGLOGR"     |     390
      "NOM_TITULO_SEGLOGR"   |     630
      "VAL_COMP_ELEM1"       |  494632
      "VAL_COMP_ELEM2"       |   70148
      "VAL_COMP_ELEM3"       |   21464
      "VAL_COMP_ELEM4"       |    6082
      "VAL_COMP_ELEM5"       |    1484

*/

-- formatted_text Schema --
CREATE SCHEMA IF NOT EXISTS formatted_text;


---------------------------------------------------------------------
-- Transfer formated fields to its final destination
   -- If the from table does not exist, it was already transferred
   -- It is important to update the formatted fields often
      -- Remember to update always the dictionary for that
---------------------------------------------------------------------

  -- Transfer dsc_localidade.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py DSC_LOCALIDADE reset
  DROP TABLE IF EXISTS formatted_text.dsc_localidade;
  CREATE TABLE formatted_text.dsc_localidade AS
  SELECT *
  FROM dsc_localidade.final;
  DROP SCHEMA IF EXISTS dsc_localidade CASCADE;
  
  -- Transfer nom_tipo_seglogr.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py NOM_TIPO_SEGLOGR reset
  DROP TABLE IF EXISTS formatted_text.nom_tipo_seglogr;
  CREATE TABLE formatted_text.nom_tipo_seglogr AS
  SELECT *
  FROM nom_tipo_seglogr.final;
  DROP SCHEMA IF EXISTS nom_tipo_seglogr CASCADE;
  
  -- Transfer nom_titulo_seglogr.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py NOM_TITULO_SEGLOGR reset
  DROP TABLE IF EXISTS formatted_text.nom_titulo_seglogr;
  CREATE TABLE formatted_text.nom_titulo_seglogr AS
  SELECT *
  FROM nom_titulo_seglogr.final;
  DROP SCHEMA IF EXISTS nom_titulo_seglogr CASCADE;
  
  -- Transfer nom_seglogr.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py NOM_SEGLOGR reset
  DROP TABLE IF EXISTS formatted_text.nom_seglogr;
  CREATE TABLE formatted_text.nom_seglogr AS
  SELECT *
  FROM nom_seglogr.final;
  DROP SCHEMA IF EXISTS nom_seglogr CASCADE;
  
  -- Transfer dsc_modificador.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py DSC_MODIFICADOR reset
  DROP TABLE IF EXISTS formatted_text.dsc_modificador;
  CREATE TABLE formatted_text.dsc_modificador AS
  SELECT *
  FROM dsc_modificador.final;
  DROP SCHEMA IF EXISTS dsc_modificador CASCADE;
  
  -- Transfer nom_comp_elem1.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py nom_comp_elem1 reset
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem1;
  CREATE TABLE formatted_text.nom_comp_elem1 AS
  SELECT *
  FROM nom_comp_elem1.final;
  DROP SCHEMA IF EXISTS nom_comp_elem1 CASCADE;
  
  -- Transfer val_comp_elem1.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py VAL_COMP_ELEM1 reset
  DROP TABLE IF EXISTS formatted_text.val_comp_elem1;
  CREATE TABLE formatted_text.val_comp_elem1 AS
  SELECT *
  FROM val_comp_elem1.final;
  DROP SCHEMA IF EXISTS val_comp_elem1 CASCADE;
  
  -- Transfer nom_comp_elem2.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py nom_comp_elem2 reset
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem2;
  CREATE TABLE formatted_text.nom_comp_elem2 AS
  SELECT *
  FROM nom_comp_elem2.final;
  DROP SCHEMA IF EXISTS nom_comp_elem2 CASCADE;
  
  -- Transfer val_comp_elem2.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py VAL_COMP_ELEM2 reset
  DROP TABLE IF EXISTS formatted_text.val_comp_elem2;
  CREATE TABLE formatted_text.val_comp_elem2 AS
  SELECT *
  FROM val_comp_elem2.final;
  DROP SCHEMA IF EXISTS val_comp_elem2 CASCADE;
  
  -- Transfer nom_comp_elem3.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py nom_comp_elem3 reset
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem3;
  CREATE TABLE formatted_text.nom_comp_elem3 AS
  SELECT *
  FROM nom_comp_elem3.final;
  DROP SCHEMA IF EXISTS nom_comp_elem3 CASCADE;
  
  -- Transfer val_comp_elem3.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py VAL_COMP_ELEM3 reset
  DROP TABLE IF EXISTS formatted_text.val_comp_elem3;
  CREATE TABLE formatted_text.val_comp_elem3 AS
  SELECT *
  FROM val_comp_elem3.final;
  DROP SCHEMA IF EXISTS val_comp_elem3 CASCADE;
  
  -- Transfer nom_comp_elem4.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py nom_comp_elem4 reset
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem4;
  CREATE TABLE formatted_text.nom_comp_elem4 AS
  SELECT *
  FROM nom_comp_elem4.final;
  DROP SCHEMA IF EXISTS nom_comp_elem4 CASCADE;
  
  -- Transfer val_comp_elem4.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py VAL_COMP_ELEM4 reset
  DROP TABLE IF EXISTS formatted_text.val_comp_elem4;
  CREATE TABLE formatted_text.val_comp_elem4 AS
  SELECT *
  FROM val_comp_elem4.final;
  DROP SCHEMA IF EXISTS val_comp_elem4 CASCADE;
  
  -- Transfer nom_comp_elem5.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py nom_comp_elem5 reset
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem5;
  CREATE TABLE formatted_text.nom_comp_elem5 AS
  SELECT *
  FROM nom_comp_elem5.final;
  DROP SCHEMA IF EXISTS nom_comp_elem5 CASCADE;
  
  -- Transfer val_comp_elem5.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py VAL_COMP_ELEM5 reset
  DROP TABLE IF EXISTS formatted_text.val_comp_elem5;
  CREATE TABLE formatted_text.val_comp_elem5 AS
  SELECT *
  FROM val_comp_elem5.final;
  DROP SCHEMA IF EXISTS val_comp_elem5 CASCADE;
  
  -- Transfer dsc_estabelecimento.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update.py DSC_ESTABELECIMENTO reset
  DROP TABLE IF EXISTS formatted_text.dsc_estabelecimento;
  CREATE TABLE formatted_text.dsc_estabelecimento AS
  SELECT *
  FROM dsc_estabelecimento.final;
  DROP SCHEMA IF EXISTS dsc_estabelecimento CASCADE;

---------------------------------------------------------------------
-- Create the final and complete table formatted
   -- All tables above have to exist
   -- It runs in about 13 minutes
---------------------------------------------------------------------

  DROP TABLE IF EXISTS formatted_text.all_fields;
  CREATE TABLE formatted_text.all_fields AS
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
  LEFT JOIN formatted_text.dsc_localidade      AS loc ON dtc."DSC_LOCALIDADE"      = loc."DSC_LOCALIDADE"
  LEFT JOIN formatted_text.nom_tipo_seglogr    AS tpl ON dtc."NOM_TIPO_SEGLOGR"    = tpl."NOM_TIPO_SEGLOGR"
  LEFT JOIN formatted_text.nom_titulo_seglogr  AS ttl ON dtc."NOM_TITULO_SEGLOGR"  = ttl."NOM_TITULO_SEGLOGR"
  LEFT JOIN formatted_text.nom_seglogr         AS nml ON dtc."NOM_SEGLOGR"         = nml."NOM_SEGLOGR"
  LEFT JOIN formatted_text.dsc_modificador     AS mdf ON dtc."DSC_MODIFICADOR"     = mdf."DSC_MODIFICADOR"
  LEFT JOIN formatted_text.nom_comp_elem1      AS nc1 ON dtc."NOM_COMP_ELEM1"      = nc1."NOM_COMP_ELEM1"
  LEFT JOIN formatted_text.val_comp_elem1      AS vc1 ON dtc."VAL_COMP_ELEM1"      = vc1."VAL_COMP_ELEM1"
  LEFT JOIN formatted_text.nom_comp_elem2      AS nc2 ON dtc."NOM_COMP_ELEM2"      = nc2."NOM_COMP_ELEM2"
  LEFT JOIN formatted_text.val_comp_elem2      AS vc2 ON dtc."VAL_COMP_ELEM2"      = vc2."VAL_COMP_ELEM2"
  LEFT JOIN formatted_text.nom_comp_elem3      AS nc3 ON dtc."NOM_COMP_ELEM3"      = nc3."NOM_COMP_ELEM3"
  LEFT JOIN formatted_text.val_comp_elem3      AS vc3 ON dtc."VAL_COMP_ELEM3"      = vc3."VAL_COMP_ELEM3"
  LEFT JOIN formatted_text.nom_comp_elem4      AS nc4 ON dtc."NOM_COMP_ELEM4"      = nc4."NOM_COMP_ELEM4"
  LEFT JOIN formatted_text.val_comp_elem4      AS vc4 ON dtc."VAL_COMP_ELEM4"      = vc4."VAL_COMP_ELEM4"
  LEFT JOIN formatted_text.nom_comp_elem5      AS nc5 ON dtc."NOM_COMP_ELEM5"      = nc5."NOM_COMP_ELEM5"
  LEFT JOIN formatted_text.val_comp_elem5      AS vc5 ON dtc."VAL_COMP_ELEM5"      = vc5."VAL_COMP_ELEM5"
  LEFT JOIN formatted_text.dsc_estabelecimento AS est ON dtc."DSC_ESTABELECIMENTO" = est."DSC_ESTABELECIMENTO";



---------------------------------------------------------------------
-- Update the final and complete table formatted
-- ... with tables from specific geocodes {restrict_to_area}
---------------------------------------------------------------------

-- Updates from geocode 5300108% (Município de Brasília)
   -- NOTE: You need to run the following code before advancing to the next step: /src/sql/format_domiciles_field_texts_according_to_the_dictionary_5300108.sql

  UPDATE formatted_text.all_fields AS a
  SET
      dsc_localidade     = b.dsc_localidade,
      nom_tipo_seglogr   = b.nom_tipo_seglogr,
      nom_titulo_seglogr = b.nom_titulo_seglogr,
      nom_seglogr        = b.nom_seglogr,
      dsc_modificador    = b.dsc_modificador,
      nom_comp_elem1     = b.nom_comp_elem1,
      val_comp_elem1     = b.val_comp_elem1,
      nom_comp_elem2     = b.nom_comp_elem2,
      val_comp_elem2     = b.val_comp_elem2,
      nom_comp_elem3     = b.nom_comp_elem3,
      val_comp_elem3     = b.val_comp_elem3,
      nom_comp_elem4     = b.nom_comp_elem4,
      val_comp_elem4     = b.val_comp_elem4,
      nom_comp_elem5     = b.nom_comp_elem5,
      val_comp_elem5     = b.val_comp_elem5,
      dsc_estabelecimento = b.dsc_estabelecimento
  FROM formatted_text.all_fields_5300108 AS b
  WHERE a.id = b.id;



---------------------------------------------------------------------
-- Drop temporay/intermediary tables that are not used anymore
---------------------------------------------------------------------

  -- DROP TABLE IF EXISTS formatted_text.dsc_localidade; -- Used in other tables (consider replace by all_fieds)
  DROP TABLE IF EXISTS formatted_text.nom_tipo_seglogr;
  DROP TABLE IF EXISTS formatted_text.nom_titulo_seglogr;
  DROP TABLE IF EXISTS formatted_text.nom_seglogr;
  DROP TABLE IF EXISTS formatted_text.dsc_modificador;
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem1;
  DROP TABLE IF EXISTS formatted_text.val_comp_elem1;
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem2;
  DROP TABLE IF EXISTS formatted_text.val_comp_elem2;
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem3;
  DROP TABLE IF EXISTS formatted_text.val_comp_elem3;
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem4;
  DROP TABLE IF EXISTS formatted_text.val_comp_elem4;
  DROP TABLE IF EXISTS formatted_text.nom_comp_elem5;
  DROP TABLE IF EXISTS formatted_text.val_comp_elem5;
  -- DROP TABLE IF EXISTS formatted_text.dsc_estabelecimento; -- Used in other tables (consider replace by all_fieds)

  DROP TABLE IF EXISTS formatted_text.all_fields_5300108;

  -- NOTE: Now it is time to drop temporary tables at the equivalent section in /src/sql/format_domiciles_field_texts_according_to_the_dictionary_5300108.sql





