/*
   -- Count of distinct values from each original field

      nm_tipo_log  |     360
      nm_tit_log   |     608
      nm_log       |  889341

   --NOTE: THERE IS A LIMITATION - words are not the same as in the domiciles table

*/

-- formatted_text Schema --
CREATE SCHEMA IF NOT EXISTS formatted_text;

/*
-- Obtain distinct values
--DROP TABLE IF EXISTS formatted_text.faces_nm_tipo_log;
--CREATE TABLE formatted_text.faces_nm_tipo_log AS
SELECT nm_tip_log,
       public.format_text(nm_tip_log, 'NOM_TIPO_SEGLOGR', 'dictionary.replace_from_to', NULL) AS nm_tip_log_formatted
FROM (
       SELECT DISTINCT nm_tip_log
       FROM public.faces_de_logradouros
       WHERE nm_tip_log IS NOT NULL
     );
*/




---------------------------------------------------------------------
-- Transfer formated fields to its final destination
   -- If the from table does not exist, it was already transferred
   -- It is important to update the formatted fields often
      -- Remember to update always the dictionary for that
---------------------------------------------------------------------

  -- Transfer nm_tip_log.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update_faces.py nm_tip_log reset
  DROP TABLE IF EXISTS formatted_text.nm_tip_log;
  CREATE TABLE formatted_text.nm_tip_log AS
  SELECT *
  FROM nm_tip_log.final;
  DROP SCHEMA IF EXISTS nm_tip_log CASCADE;
  
  -- Transfer nm_tit_log.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update_faces.py nm_tit_log reset
  DROP TABLE IF EXISTS formatted_text.nm_tit_log;
  CREATE TABLE formatted_text.nm_tit_log AS
  SELECT *
  FROM nm_tit_log.final;
  DROP SCHEMA IF EXISTS nm_tit_log CASCADE;
  
  -- Transfer nm_log.final to new schema and drop that schema
  -- First, run:       python3 parallel_text_update_faces.py nm_log reset
  DROP TABLE IF EXISTS formatted_text.nm_log;
  CREATE TABLE formatted_text.nm_log AS
  SELECT *
  FROM nm_log.final;
  DROP SCHEMA IF EXISTS nm_log CASCADE;


  -- IBGE GEOCODE : 5300108 -

     -- Transfer nm_tip_log_5300108.final to new schema and drop that schema
     -- First, run:       python3 parallel_text_update_faces.py nm_tip_log 5300108 reset
     DROP TABLE IF EXISTS formatted_text.nm_tip_log_5300108;
     CREATE TABLE formatted_text.nm_tip_log_5300108 AS
     SELECT *
     FROM nm_tip_log_5300108.final;
     DROP SCHEMA IF EXISTS nm_tip_log_5300108 CASCADE;
     
     -- Transfer nm_tit_log_5300108.final to new schema and drop that schema
     -- First, run:       python3 parallel_text_update_faces.py nm_tit_log 5300108 reset
     DROP TABLE IF EXISTS formatted_text.nm_tit_log_5300108;
     CREATE TABLE formatted_text.nm_tit_log_5300108 AS
     SELECT *
     FROM nm_tit_log_5300108.final;
     DROP SCHEMA IF EXISTS nm_tit_log_5300108 CASCADE;
     
     -- Transfer nm_log_5300108.final to new schema and drop that schema
     -- First, run:       python3 parallel_text_update_faces.py nm_log 5300108 reset
     DROP TABLE IF EXISTS formatted_text.nm_log_5300108;
     CREATE TABLE formatted_text.nm_log_5300108 AS
     SELECT *
     FROM nm_log_5300108.final;
     DROP SCHEMA IF EXISTS nm_log_5300108 CASCADE;




---------------------------------------------------------------------
-- Create the final and complete table formatted
   -- All tables above have to exist
---------------------------------------------------------------------

  DROP TABLE IF EXISTS formatted_text.all_faces_fields;
  CREATE TABLE formatted_text.all_faces_fields AS
  SELECT fac.id,
         tpl.nm_tip_log_formatted    AS nm_tip_log ,
         ttl.nm_tit_log_formatted    AS nm_tit_log ,
         nml.nm_log_formatted        AS nm_log
  FROM public.faces_de_logradouros AS fac
  LEFT JOIN formatted_text.nm_tip_log AS tpl ON fac.nm_tip_log  = tpl.nm_tip_log
  LEFT JOIN formatted_text.nm_tit_log AS ttl ON fac.nm_tit_log  = ttl.nm_tit_log
  LEFT JOIN formatted_text.nm_log     AS nml ON fac.nm_log      = nml.nm_log;


  -- IBGE GEOCODE : 5300108 -


     DROP TABLE IF EXISTS formatted_text.all_faces_fields_5300108;
     CREATE TABLE formatted_text.all_faces_fields_5300108 AS
     SELECT fac.id,
            tpl.nm_tip_log_formatted    AS nm_tip_log ,
            ttl.nm_tit_log_formatted    AS nm_tit_log ,
            nml.nm_log_formatted        AS nm_log
     FROM public.faces_de_logradouros AS fac
     LEFT JOIN formatted_text.nm_tip_log_5300108 AS tpl ON fac.nm_tip_log  = tpl.nm_tip_log
     LEFT JOIN formatted_text.nm_tit_log_5300108 AS ttl ON fac.nm_tit_log  = ttl.nm_tit_log
     LEFT JOIN formatted_text.nm_log_5300108     AS nml ON fac.nm_log      = nml.nm_log
     WHERE fac.cd_setor LIKE '5300108%';





---------------------------------------------------------------------
-- Update the final and complete table formatted
-- ... with tables from specific geocodes {restrict_to_area}
---------------------------------------------------------------------

-- Updates from geocode 5300108% (Município de Brasília)

  UPDATE formatted_text.all_faces_fields AS a
  SET
      nm_tip_log   = b.nm_tip_log,
      nm_tit_log   = b.nm_tit_log,
      nm_log       = b.nm_log
  FROM formatted_text.all_faces_fields_5300108 AS b
  WHERE a.id = b.id;



---------------------------------------------------------------------
-- Drop temporay/intermediary tables that are not used anymore
---------------------------------------------------------------------

  DROP TABLE IF EXISTS formatted_text.nm_tip_log;
  DROP TABLE IF EXISTS formatted_text.nm_tit_log;
  DROP TABLE IF EXISTS formatted_text.nm_log;

  DROP TABLE IF EXISTS formatted_text.nm_tip_log_5300108;
  DROP TABLE IF EXISTS formatted_text.nm_tit_log_5300108;
  DROP TABLE IF EXISTS formatted_text.nm_log_5300108;

  DROP TABLE IF EXISTS formatted_text.all_faces_fields_5300108;
