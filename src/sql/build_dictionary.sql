-- Dictionary Source --

  CREATE SCHEMA IF NOT EXISTS "dictionary";

-- Backup dictionary.replace_from_to -- also run it before reconstructing dictionary
--DROP TABLE IF EXISTS dictionary.replace_from_to_bckp20260329;
CREATE TABLE dictionary.replace_from_to_bckp20260329 AS
SELECT * FROM "dictionary".replace_from_to;



------------------------------------------------------------------------
-- Import tables from schema "public" to schema "dictionary" : BEGIN  --
------------------------------------------------------------------------

  -- Move imported OSM dictionary into schema "dictionary"
     -- Depends on the table generated at /src/py/extract_words_from_portuguese_countries_on_osm.py : public.source_dict_import_portuguese_words_occurrences_on_osm
  DROP TABLE IF EXISTS dictionary.source_osm_portuguese;
  CREATE TABLE dictionary.source_osm_portuguese AS
  SELECT *
  FROM public.source_dict_import_portuguese_words_occurrences_on_osm;
  DROP TABLE IF EXISTS public.source_dict_import_portuguese_words_occurrences_on_osm;


  -- Move imported basic replacement dictionary into schema "dictionary"
     -- Depends on the table /dicionarios/dict_replacement_basic.csv : public.dict_replacement_basic
  DROP TABLE IF EXISTS dictionary.source_basic_replacement;
  CREATE TABLE dictionary.source_basic_replacement AS
  SELECT upper(replace_from) AS replace_from,
         replace(replace_to, '^', '''') AS replace_to,
         replace(replace_to_alt, '^', '''') AS replace_to_alt,
		 NULLIF(occurrences_on_osm, '') AS occurrences_on_osm,
		 NULLIF(occurrences_on_cnefe, '') AS occurrences_on_cnefe,
		 NULL AS restrict_to_area,
		 NULLIF(rule, '') AS rule,
    	 NULLIF(word_or_expression, '') AS word_or_expression,
		 NULLIF(source, '') AS source
  FROM public.dict_replacement_basic;
  DROP TABLE IF EXISTS public.dict_replacement_basic;

  
  -- Move wikidata table from public to dictionary schema
     -- Depends on the table /dicionarios/cnefe_wikidata_ptbr_join_corrected_only.csv : public.cnefe_wikidata_ptbr_join_corrected_only
  DROP TABLE IF EXISTS dictionary.cnefe_wikidata_ptbr_join_corrected_only;
  CREATE TABLE IF NOT EXISTS dictionary.cnefe_wikidata_ptbr_join_corrected_only AS
  SELECT * FROM public.cnefe_wikidata_ptbr_join_corrected_only;
  DROP TABLE IF EXISTS public.cnefe_wikidata_ptbr_join_corrected_only;


  -- Move imported acronyms dictionary into schema "dictionary"
     -- Depends on the table /dicionarios/dict_acronyms_df.csv : public.dict_acronyms_df
  DROP TABLE IF EXISTS dictionary.source_acronyms_df;
  CREATE TABLE dictionary.source_acronyms_df AS
  SELECT *
  FROM public.dict_acronyms_df;
  DROP TABLE IF EXISTS public.dict_acronyms_df;


  -- Move imported patterns dictionary into schema "dictionary"
     -- Depends on the table /dicionarios/dict_final_patterns_corrected.csv : public.dict_final_patterns_corrected
  DROP TABLE IF EXISTS dictionary.source_final_patterns_corrected;
  CREATE TABLE dictionary.source_final_patterns_corrected AS
  SELECT *
  FROM public.dict_final_patterns_corrected;
  DROP TABLE IF EXISTS public.dict_final_patterns_corrected;


  -- Move imported NOM_TIPO and NOM_TITULO dictionary into schema "dictionary"
     -- Depends on the table /dicionarios/dict_final_patterns_corrected.csv : public.dict_final_patterns_corrected
  DROP TABLE IF EXISTS dictionary.source_replacement_specific_fields;
  CREATE TABLE dictionary.source_replacement_specific_fields AS
  SELECT *
  FROM public.dict_replacement_specific_fields;
  DROP TABLE IF EXISTS public.dict_replacement_specific_fields;


  -- Move imported united words (expressions) dictionary into schema "dictionary"
     -- Depends on the table /dicionarios/dict_united_words.csv : public.dict_united_words
  DROP TABLE IF EXISTS dictionary.source_united_words;
  CREATE TABLE dictionary.source_united_words AS
  SELECT upper(replace_from) AS replace_from,
         replace(replace_to, '^', '''') AS replace_to,
         replace(replace_to_alt, '^', '''') AS replace_to_alt,
		 NULLIF(occurrences_on_osm, '') AS occurrences_on_osm,
		 NULLIF(occurrences_on_cnefe, '') AS occurrences_on_cnefe,
		 NULL::integer[] AS restrict_to_area,
		 NULLIF(rule, '') AS rule,
    	 NULLIF(word_or_expression, '') AS word_or_expression,
		 NULLIF(source, '') AS source
  FROM public.dict_united_words;
  DROP TABLE IF EXISTS public.dict_united_words;


---------------------------------------------------------------------
-- Import tables from schema "public" to schema "dictionary" : END --
---------------------------------------------------------------------







  -- Clear source_osm_portuguese keeping the most used version of the words, 
  --   comparing by common word_ascii
  CREATE EXTENSION IF NOT EXISTS unaccent;
  DROP TABLE IF EXISTS dictionary.source_osm_portuguese_cleared;
  CREATE TABLE dictionary.source_osm_portuguese_cleared AS
    SELECT 
      upper(cleaned.replace_from) AS replace_from,
      cleaned.replace_to AS replace_to,
      cleaned.occurrences_on_source::INTEGER AS occurrences_on_source,
      NULL AS replace_to_alt,
      NULL AS occurrences_on_cnefe,
      NULL AS restrict_to_area,
      NULL AS rule,
      CASE 
         WHEN cleaned.replace_from LIKE '% %' THEN 'expression'
         ELSE 'word'
      END AS word_or_expression,
      'OSM Data' AS source
    FROM (
        SELECT DISTINCT ON (replace_from)
            replace_from,
            word AS replace_to,
            occurrences AS occurrences_on_source
        FROM (
            SELECT
                regexp_replace(lower(unaccent(word)), '[-'']', '', 'g') AS replace_from,
                word,
                occurrences::INTEGER
            FROM dictionary.source_osm_portuguese
        ) AS normalized
        ORDER BY replace_from, occurrences DESC
    ) AS cleaned;
    
  

-- Dictionary of words that were replaced manually --

  DROP TABLE IF EXISTS dictionary.source_manually_replaced;
  CREATE TABLE dictionary.source_manually_replaced AS
    SELECT NULLIF(upper(trim(regexp_replace(replace_from, '\s+', ' ', 'g'))), '') AS replace_from,
           NULLIF(trim(regexp_replace(replace_to, '\s+', ' ', 'g')), '') AS replace_to,
    	   NULLIF(NULLIF(trim(regexp_replace(replace_to_alt, '\s+', ' ', 'g')), ''), '') AS replace_to_alt,
    	   --NULLIF(occurrences_on_osm, '') AS occurrences_on_source,
    	   NULLIF(occurrences_on_cnefe, '') AS occurrences_on_cnefe,
           NULLIF(translate(restrict_to_area, '[]', '{}'), '')::int[] AS restrict_to_area,
    	   'acronyms_df' AS rule,
    	   CASE 
              WHEN replace_from LIKE '% %' THEN 'expression'
              ELSE 'word'
           END AS word_or_expression,
    	   NULLIF(source, '') AS source
    FROM dictionary.source_acronyms_df
    
    UNION ALL
    
    SELECT NULLIF(upper(trim(regexp_replace(replace_from, '\s+', ' ', 'g'))), '') AS replace_from,
           NULLIF(trim(regexp_replace(replace_to, '\s+', ' ', 'g')), '') AS replace_to,
    	   NULL AS replace_to_alt,
    	   --NULL AS occurrences_on_source,
    	   NULL AS occurrences_on_cnefe,
           NULL AS restrict_to_area,
    	   'geral' AS rule,
    	   CASE 
              WHEN replace_from LIKE '% %' THEN 'expression'
              ELSE 'word'
           END AS word_or_expression,
    	   NULLIF(source, '') AS source
    FROM dictionary.source_final_patterns_corrected
    
    UNION ALL
    
    SELECT NULLIF(upper(trim(regexp_replace(replace_from, '\s+', ' ', 'g'))), '') AS replace_from,
           NULLIF(trim(regexp_replace(replace_to, '\s+', ' ', 'g')), '') AS replace_to,
    	   NULLIF(NULLIF(trim(regexp_replace(replace_to_alt, '\s+', ' ', 'g')), ''), '') AS replace_to_alt,
    	   --NULLIF(occurrences_on_osm, '') AS occurrences_on_source,
    	   NULLIF(occurrences_on_cnefe, '') AS occurrences_on_cnefe,
           NULL AS restrict_to_area,
    	   NULLIF(rule, '') AS rule,
    	   CASE 
              WHEN replace_from LIKE '% %' THEN 'expression'
              ELSE 'word'
           END AS word_or_expression,
    	   NULLIF(source, '') AS source
    FROM dictionary.source_replacement_specific_fields
    
    UNION ALL
    
    SELECT NULLIF(upper(trim(regexp_replace(replace_from, '\s+', ' ', 'g'))), '') AS replace_from,
           NULLIF(trim(regexp_replace(replace_to, '\s+', ' ', 'g')), '') AS replace_to,
    	   NULLIF(NULLIF(trim(regexp_replace(replace_to_alt, '\s+', ' ', 'g')), ''), '') AS replace_to_alt,
    	   --NULLIF(occurrences_on_osm, '') AS occurrences_on_source,
    	   NULLIF(occurrences_on_cnefe, '') AS occurrences_on_cnefe,
           NULL AS restrict_to_area,
    	   NULLIF(rule, '') AS rule,
    	   CASE 
              WHEN replace_from LIKE '% %' THEN 'expression'
              ELSE 'word'
           END AS word_or_expression,
    	   NULLIF(source, '') AS source
    FROM dictionary.source_united_words;


    -- Delete repeated rows where rule='geral'
    DELETE FROM dictionary.source_manually_replaced
    WHERE ctid NOT IN (
        SELECT min_ctid
        FROM (
            SELECT MIN(ctid) AS min_ctid
            FROM dictionary.source_manually_replaced
	    	WHERE "rule" = 'geral'
            GROUP BY replace_from
        ) AS sub
    ) AND "rule" = 'geral';







---------------------------------------------------------
-- Extract Dictionary of words from CNEFE 2022 : BEGIN --
---------------------------------------------------------

  -- NOTES:
  --   * NOM_TIPO_SEGLOGR, NOM_TITULO_SEGLOGR, NOM_COMPL_ELEM1, NOM_COMPL_ELEM2, NOM_COMPL_ELEM3, NOM_COMPL_ELEM4, NOM_COMPL_ELEM5 were corrected manually

  -- Extract the list of words from CNEFE 2022
  DROP PROCEDURE IF EXISTS public.populate_dict_cnefe2022(fields text[]);
  CREATE OR REPLACE PROCEDURE public.populate_dict_cnefe2022(fields text[])
  LANGUAGE plpgsql
  AS $$
  DECLARE
      field text;
      sql text;
  BEGIN
      -- Create an empty table with sample column
      DROP TABLE IF EXISTS dictionary.cnefe2022;
      CREATE TABLE dictionary.cnefe2022 (
          word text,
          occurrences integer,
          field_name text,
          sample text
      );
  
      -- Loop through each field in the input array
      FOREACH field IN ARRAY fields
      LOOP
          sql := format(
              $sql$
              INSERT INTO dictionary.cnefe2022 (word, occurrences, field_name, sample)
              SELECT 
                  word,
                  COUNT(*) AS occurrences,
                  %L AS field_name,
                  LEFT(string_agg(DISTINCT %I, ' , '), 255) AS sample
              FROM (
                  SELECT 
                      unnest(string_to_array(%I, ' ')) AS word,
                      %I
                  FROM public.dados_tipos_corrigidos
                  WHERE %I IS NOT NULL
              ) AS subquery
              GROUP BY word;
              $sql$,
              field, field, field, field, field
          );
  
          -- Execute the SQL
          EXECUTE sql;
      END LOOP;
  END;
  $$;

  -- CALL PROCEDURE : It runs in about 50 minutes
  CALL public.populate_dict_cnefe2022(ARRAY[
    'DSC_LOCALIDADE', 'NOM_SEGLOGR', 'DSC_MODIFICADOR', 'DSC_ESTABELECIMENTO',
    'VAL_COMP_ELEM1', 'VAL_COMP_ELEM2', 'VAL_COMP_ELEM3', 'VAL_COMP_ELEM4', 'VAL_COMP_ELEM5'
  ]);

---------------------------------------------------------
-- Extract Dictionary of words from CNEFE 2022 : END --
---------------------------------------------------------





----------------------------------------------------
-- Build table dictionary.replace_from_to : BEGIN --
----------------------------------------------------


-- Build final replace_from_to dictionary of replacement
   -- It runs in about 2 hours
  
  DROP TABLE IF EXISTS dictionary.replace_from_to_part_a;
  CREATE TABLE dictionary.replace_from_to_part_a AS -- Estimated time to run: 2 hours
  
    --------------------------------------- 'geral' WORDS from "dictionary".source_manually_replaced ----------------------------------
        SELECT c22.word AS replace_from,
               sma.replace_to AS replace_to,
               sma.replace_to_alt AS replace_to_alt,
               c22.occurrences AS occurrences_on_cnefe,
               sma.restrict_to_area AS restrict_to_area,
               sma.rule AS "rule",
               sma.word_or_expression AS word_or_expression,
               c22.field_name AS field_name,
               c22.sample AS sample,
               sma.source AS "source"
        FROM "dictionary".cnefe2022 AS c22
        LEFT JOIN "dictionary".source_manually_replaced AS sma
          ON c22.word = sma.replace_from
        WHERE sma."rule" = 'geral'
          AND sma.word_or_expression = 'word'
   
   UNION ALL  -- >>> EXPRESSIONS <<< from "dictionary".source_manually_replaced + dictionary.source_united_words

        SELECT * FROM (
        WITH all_expressions(expression, occurrences, field_name, sample) AS (
        
            SELECT "DSC_LOCALIDADE", COUNT(*), 'DSC_LOCALIDADE', NULL::text
            FROM public.dados_tipos_corrigidos
            WHERE "DSC_LOCALIDADE" IS NOT NULL
            GROUP BY "DSC_LOCALIDADE"
            
            UNION ALL
        
            SELECT "NOM_SEGLOGR", COUNT(*), 'NOM_SEGLOGR', NULL
            FROM public.dados_tipos_corrigidos
            WHERE "NOM_SEGLOGR" IS NOT NULL
            GROUP BY "NOM_SEGLOGR"
        
            UNION ALL
        
            SELECT "DSC_MODIFICADOR", COUNT(*), 'DSC_MODIFICADOR', NULL
            FROM public.dados_tipos_corrigidos
            WHERE "DSC_MODIFICADOR" IS NOT NULL
            GROUP BY "DSC_MODIFICADOR"
        
            UNION ALL
        
            SELECT "DSC_ESTABELECIMENTO", COUNT(*), 'DSC_ESTABELECIMENTO', NULL
            FROM public.dados_tipos_corrigidos
            WHERE "DSC_ESTABELECIMENTO" IS NOT NULL
            GROUP BY "DSC_ESTABELECIMENTO"
        
            UNION ALL
        
            SELECT "VAL_COMP_ELEM1", COUNT(*), 'VAL_COMP_ELEM1', NULL
            FROM public.dados_tipos_corrigidos
            WHERE "VAL_COMP_ELEM1" IS NOT NULL
            GROUP BY "VAL_COMP_ELEM1"
        
            UNION ALL
        
            SELECT "VAL_COMP_ELEM2", COUNT(*), 'VAL_COMP_ELEM2', NULL
            FROM public.dados_tipos_corrigidos
            WHERE "VAL_COMP_ELEM2" IS NOT NULL
            GROUP BY "VAL_COMP_ELEM2"
        
            UNION ALL
        
            SELECT "VAL_COMP_ELEM3", COUNT(*), 'VAL_COMP_ELEM3', NULL
            FROM public.dados_tipos_corrigidos
            WHERE "VAL_COMP_ELEM3" IS NOT NULL
            GROUP BY "VAL_COMP_ELEM3"
        
            UNION ALL
        
            SELECT "VAL_COMP_ELEM4", COUNT(*), 'VAL_COMP_ELEM4', NULL
            FROM public.dados_tipos_corrigidos
            WHERE "VAL_COMP_ELEM4" IS NOT NULL
            GROUP BY "VAL_COMP_ELEM4"
        
            UNION ALL
        
            SELECT "VAL_COMP_ELEM5", COUNT(*), 'VAL_COMP_ELEM5', NULL
            FROM public.dados_tipos_corrigidos
            WHERE "VAL_COMP_ELEM5" IS NOT NULL
            GROUP BY "VAL_COMP_ELEM5"
        
        ),
        
        all_dictionary AS (
            SELECT replace_from, replace_to, replace_to_alt, restrict_to_area, "rule", word_or_expression, "source"
            FROM dictionary.source_manually_replaced
            WHERE rule = 'geral' AND word_or_expression = 'expression'
        
            UNION ALL
        
            SELECT replace_from, replace_to, replace_to_alt, restrict_to_area, "rule", word_or_expression, "source"
            FROM dictionary.source_united_words
        )
        
        SELECT
            d.replace_from,
            d.replace_to,
            d.replace_to_alt,
            SUM(e.occurrences) AS occurrences_on_cnefe,
            d.restrict_to_area,
            d.rule,
            d.word_or_expression,
            e.field_name,
            e.sample,
            d.source
        FROM all_expressions e
        LEFT JOIN all_dictionary d
            ON e.expression LIKE '% ' || d.replace_from || ' %'
            OR e.expression LIKE '% ' || d.replace_from
            OR e.expression LIKE d.replace_from || '%'
            OR e.expression LIKE d.replace_from
        WHERE d.replace_from IS NOT NULL
        GROUP BY
            d.replace_from,
            d.replace_to,
            d.replace_to_alt,
            d.restrict_to_area,
            d.rule,
            d.word_or_expression,
            e.field_name,
            e.sample,
            d.source
        )
   
    UNION ALL ---------------------------------------- Word Occurrence Mapping -------------------------------------------------

        -- "NOM_TIPO_SEGLOGR" 
        SELECT dtc.replace_from AS replace_from,
               sma.replace_to AS replace_to,
               sma.replace_to_alt AS replace_to_alt,
               dtc.occurrences AS occurrences_on_cnefe,
               sma.restrict_to_area AS restrict_to_area,
               sma.rule AS "rule",
               sma.word_or_expression AS word_or_expression,
               dtc.field_name AS field_name,
               dtc.sample AS sample,
               sma.source AS "source"
       FROM (
           SELECT DISTINCT "NOM_TIPO_SEGLOGR" AS replace_from, 
                           count(*) AS occurrences, 
                           'NOM_TIPO_SEGLOGR' AS field_name, 
                           "NOM_TIPO_SEGLOGR" AS sample
          FROM public.dados_tipos_corrigidos
          GROUP BY "NOM_TIPO_SEGLOGR"
       ) AS dtc
       LEFT JOIN "dictionary".source_manually_replaced AS sma
          ON dtc.replace_from = sma.replace_from
        WHERE sma."rule" = 'NOM_TIPO_SEGLOGR'
       
       UNION ALL
    
        -- "NOM_TITULO_SEGLOGR" 
        SELECT dtc.replace_from AS replace_from,
               sma.replace_to AS replace_to,
               sma.replace_to_alt AS replace_to_alt,
               dtc.occurrences AS occurrences_on_cnefe,
               sma.restrict_to_area AS restrict_to_area,
               sma.rule AS "rule",
               sma.word_or_expression AS word_or_expression,
               dtc.field_name AS field_name,
               dtc.sample AS sample,
               sma.source AS "source"
       FROM (
           SELECT DISTINCT "NOM_TITULO_SEGLOGR" AS replace_from, 
                          count(*) AS occurrences, 
                      'NOM_TITULO_SEGLOGR' AS field_name, 
                      "NOM_TITULO_SEGLOGR" AS sample
          FROM public.dados_tipos_corrigidos
          GROUP BY "NOM_TITULO_SEGLOGR"
       ) AS dtc
       LEFT JOIN "dictionary".source_manually_replaced AS sma
          ON dtc.replace_from = sma.replace_from
        WHERE sma."rule" = 'NOM_TITULO_SEGLOGR'
    
        UNION ALL
       
        -- "NOM_COMP_ELEM1" 
        SELECT c22."expression" AS replace_from,
               sma.replace_to AS replace_to,
               sma.replace_to_alt AS replace_to_alt,
               c22.occurrences AS occurrences_on_cnefe,
               sma.restrict_to_area AS restrict_to_area,
               sma.rule AS "rule",
               sma.word_or_expression AS word_or_expression,
               c22.field_name AS field_name,
               c22.sample AS sample,
               sma.source AS "source"
       FROM (
               SELECT DISTINCT "NOM_COMP_ELEM1" AS "expression",
                    count("NOM_COMP_ELEM1") AS occurrences,
                  'NOM_COMP_ELEM1' AS field_name,
                  NULL AS sample
               FROM public.dados_tipos_corrigidos
               GROUP BY "NOM_COMP_ELEM1"
       ) AS c22
       LEFT JOIN "dictionary".source_manually_replaced AS sma
          ON c22."expression" = sma.replace_from
        WHERE sma."rule" = 'NOM_COMP_ELEM1'
    
        UNION ALL
    
        -- "NOM_COMP_ELEM2" 
        SELECT c22."expression" AS replace_from,
               sma.replace_to AS replace_to,
               sma.replace_to_alt AS replace_to_alt,
               c22.occurrences AS occurrences_on_cnefe,
               sma.restrict_to_area AS restrict_to_area,
               sma.rule AS "rule",
               sma.word_or_expression AS word_or_expression,
               c22.field_name AS field_name,
               c22.sample AS sample,
               sma.source AS "source"
       FROM (
               SELECT DISTINCT "NOM_COMP_ELEM2" AS "expression",
                    count("NOM_COMP_ELEM2") AS occurrences,
                  'NOM_COMP_ELEM2' AS field_name,
                  NULL AS sample
               FROM public.dados_tipos_corrigidos
               GROUP BY "NOM_COMP_ELEM2"
       ) AS c22
       LEFT JOIN "dictionary".source_manually_replaced AS sma
          ON c22."expression" = sma.replace_from
        WHERE sma."rule" = 'NOM_COMP_ELEM2'
    
        UNION ALL
    
        -- "NOM_COMP_ELEM3" 
        SELECT c22."expression" AS replace_from,
               sma.replace_to AS replace_to,
               sma.replace_to_alt AS replace_to_alt,
               c22.occurrences AS occurrences_on_cnefe,
               sma.restrict_to_area AS restrict_to_area,
               sma.rule AS "rule",
               sma.word_or_expression AS word_or_expression,
               c22.field_name AS field_name,
               c22.sample AS sample,
               sma.source AS "source"
       FROM (
               SELECT DISTINCT "NOM_COMP_ELEM3" AS "expression",
                    count("NOM_COMP_ELEM3") AS occurrences,
                  'NOM_COMP_ELEM3' AS field_name,
                  NULL AS sample
               FROM public.dados_tipos_corrigidos
               GROUP BY "NOM_COMP_ELEM3"
       ) AS c22
       LEFT JOIN "dictionary".source_manually_replaced AS sma
          ON c22."expression" = sma.replace_from
        WHERE sma."rule" = 'NOM_COMP_ELEM3'
    
        UNION ALL
    
        -- "NOM_COMP_ELEM4" 
        SELECT c22."expression" AS replace_from,
               sma.replace_to AS replace_to,
               sma.replace_to_alt AS replace_to_alt,
               c22.occurrences AS occurrences_on_cnefe,
               sma.restrict_to_area AS restrict_to_area,
               sma.rule AS "rule",
               sma.word_or_expression AS word_or_expression,
               c22.field_name AS field_name,
               c22.sample AS sample,
               sma.source AS "source"
       FROM (
               SELECT DISTINCT "NOM_COMP_ELEM4" AS "expression",
                      count("NOM_COMP_ELEM4") AS occurrences,
                      'NOM_COMP_ELEM4' AS field_name,
                      NULL AS sample
               FROM public.dados_tipos_corrigidos
               GROUP BY "NOM_COMP_ELEM4"
       ) AS c22
       LEFT JOIN "dictionary".source_manually_replaced AS sma
          ON c22."expression" = sma.replace_from
        WHERE sma."rule" = 'NOM_COMP_ELEM4'
    
        UNION ALL
    
        -- "NOM_COMP_ELEM5" 
        SELECT c22."expression" AS replace_from,
               sma.replace_to AS replace_to,
               sma.replace_to_alt AS replace_to_alt,
               c22.occurrences AS occurrences_on_cnefe,
               sma.restrict_to_area AS restrict_to_area,
               sma.rule AS "rule",
               sma.word_or_expression AS word_or_expression,
               c22.field_name AS field_name,
               c22.sample AS sample,
               sma.source AS "source"
       FROM (
               SELECT DISTINCT "NOM_COMP_ELEM5" AS "expression",
                      count("NOM_COMP_ELEM5") AS occurrences,
                      'NOM_COMP_ELEM5' AS field_name,
                      NULL AS sample
               FROM public.dados_tipos_corrigidos
               GROUP BY "NOM_COMP_ELEM5"
       ) AS c22
       LEFT JOIN "dictionary".source_manually_replaced AS sma
          ON c22."expression" = sma.replace_from
        WHERE sma."rule" = 'NOM_COMP_ELEM5'

    UNION ALL ---------- 'acronyms_df' EXPRESSIONS and WORDS from "dictionary".source_manually_replaced in "COD_SETOR" = 5300108 ---------------
    
        SELECT * FROM (
        WITH all_expressions_and_words AS (
            SELECT "DSC_LOCALIDADE" AS expression, COUNT(*) AS occurrences, 'DSC_LOCALIDADE' AS field_name, NULL::text AS sample
            FROM public.dados_tipos_corrigidos
            WHERE "DSC_LOCALIDADE" IS NOT NULL AND "COD_SETOR" LIKE '5300108%'
            GROUP BY "DSC_LOCALIDADE"
            
            UNION ALL
        
            SELECT "NOM_SEGLOGR", COUNT(*), 'NOM_SEGLOGR', NULL
            FROM public.dados_tipos_corrigidos
            WHERE "NOM_SEGLOGR" IS NOT NULL AND "COD_SETOR" LIKE '5300108%'
            GROUP BY "NOM_SEGLOGR"
        
            UNION ALL
        
            SELECT "DSC_MODIFICADOR", COUNT(*), 'DSC_MODIFICADOR', NULL
            FROM public.dados_tipos_corrigidos
            WHERE "DSC_MODIFICADOR" IS NOT NULL AND "COD_SETOR" LIKE '5300108%'
            GROUP BY "DSC_MODIFICADOR"
        
            UNION ALL
        
            SELECT "DSC_ESTABELECIMENTO", COUNT(*), 'DSC_ESTABELECIMENTO', NULL
            FROM public.dados_tipos_corrigidos
            WHERE "DSC_ESTABELECIMENTO" IS NOT NULL AND "COD_SETOR" LIKE '5300108%'
            GROUP BY "DSC_ESTABELECIMENTO"
        
            UNION ALL
        
            SELECT "VAL_COMP_ELEM1", COUNT(*), 'VAL_COMP_ELEM1', NULL
            FROM public.dados_tipos_corrigidos
            WHERE "VAL_COMP_ELEM1" IS NOT NULL AND "COD_SETOR" LIKE '5300108%'
            GROUP BY "VAL_COMP_ELEM1"
        
            UNION ALL
        
            SELECT "VAL_COMP_ELEM2", COUNT(*), 'VAL_COMP_ELEM2', NULL
            FROM public.dados_tipos_corrigidos
            WHERE "VAL_COMP_ELEM2" IS NOT NULL AND "COD_SETOR" LIKE '5300108%'
            GROUP BY "VAL_COMP_ELEM2"
        
            UNION ALL
        
            SELECT "VAL_COMP_ELEM3", COUNT(*), 'VAL_COMP_ELEM3', NULL
            FROM public.dados_tipos_corrigidos
            WHERE "VAL_COMP_ELEM3" IS NOT NULL AND "COD_SETOR" LIKE '5300108%'
            GROUP BY "VAL_COMP_ELEM3"
        
            UNION ALL
        
            SELECT "VAL_COMP_ELEM4", COUNT(*), 'VAL_COMP_ELEM4', NULL
            FROM public.dados_tipos_corrigidos
            WHERE "VAL_COMP_ELEM4" IS NOT NULL AND "COD_SETOR" LIKE '5300108%'
            GROUP BY "VAL_COMP_ELEM4"
        
            UNION ALL
        
            SELECT "VAL_COMP_ELEM5", COUNT(*), 'VAL_COMP_ELEM5', NULL
            FROM public.dados_tipos_corrigidos
            WHERE "VAL_COMP_ELEM5" IS NOT NULL AND "COD_SETOR" LIKE '5300108%'
            GROUP BY "VAL_COMP_ELEM5"
        )
        
        SELECT
            sma.replace_from,
            sma.replace_to,
            sma.replace_to_alt,
            SUM(e.occurrences) AS occurrences_on_cnefe,
            sma.restrict_to_area,
            sma.rule,
            sma.word_or_expression,
            e.field_name,
            e.sample,
            sma.source
        FROM all_expressions_and_words e
        LEFT JOIN dictionary.source_manually_replaced sma
            ON e.expression LIKE '% ' || sma.replace_from || ' %'
            OR e.expression LIKE '% ' || sma.replace_from
            OR e.expression LIKE sma.replace_from || '%'
            OR e.expression = sma.replace_from
        WHERE sma.rule = 'acronyms_df'
        GROUP BY
            sma.replace_from,
            sma.replace_to,
            sma.replace_to_alt,
            sma.restrict_to_area,
            sma.rule,
            sma.word_or_expression,
            e.field_name,
            e.sample,
            sma.source
        )
    
    UNION ALL  ------------------------ Words from OSM in Portuguese from Brazil and Portugal ----------------------------------

         SELECT c22.word AS replace_from,
                osm.replace_to AS replace_to,
                osm.replace_to_alt AS replace_to_alt,
                c22.occurrences AS occurrences_on_cnefe,
                NULL AS restrict_to_area,
                osm.rule AS "rule",
                osm.word_or_expression AS word_or_expression,
                c22.field_name AS field_name,
                c22.sample AS sample,
                osm.source AS "source"
         FROM "dictionary".cnefe2022 AS c22
         LEFT JOIN "dictionary".source_osm_portuguese_cleared AS osm
           ON c22.word = osm.replace_from
         WHERE c22.word ~ '[^0-9]'
           AND osm.occurrences_on_source >= 2 -- The higher the number,
                                              -- the higher is the chance of
                                              -- the word being correct

    UNION ALL ---------------------------------------------- Highways' ref codes  --------------------------------------------------------------------

        SELECT c22.replace_from AS replace_from,
               c22.replace_to AS replace_to,
               NULL AS replace_to_alt,
               c22.occurrences AS occurrences_on_cnefe,
               NULL AS restrict_to_area,
               'geral' AS "rule",
               'expression' AS word_or_expression,
               c22.field_name AS field_name,
               c22.sample AS sample,
               'santamariense' AS "source"
        FROM (

            -------------------- ref codes from DSC_LOCALIDADE --
            SELECT
              match[1] || ' ' || match[2] AS replace_from,
              match[1] || '-' || match[2] AS replace_to,
              COUNT(*) AS occurrences,
              'DSC_LOCALIDADE' AS field_name,
              LEFT(MIN("DSC_LOCALIDADE"), 256) AS sample
            FROM public.dados_tipos_corrigidos,
            LATERAL regexp_matches(
              "DSC_LOCALIDADE",
              '\m(AAG|ABN|ABR|AC|ACD|ACP|ADD|ADF|ADM|AG|AGP|AHB|AHM|AIG|AIP|AL|ALD|ALE|ALG|ALT|AM|AMB|AMG|AMJ|AMN|AMP|ANG|AP|API|APS|AR|ARA|ARF|ARG|ARH|ARI|ARM|ARR|ARS|ART|ARV|ASO|ASS|ATB|ATI|ATN|ATR|AUR|AVA|AVF|AVM|AVR|AXA|AZM|BA|BAC|BAI|BAS|BB|BBD|BBR|BBS|BC|BCO|BFT|BGI|BGP|BIL|BJ|BLC|BOC|BOM|BR|BRA|BRB|BRC|BRE|BRI|BRN|BRO|BS|BSM|BTA|BTC|BTM|BTT|BTV|BTZ|BUR|BV|CA|CAC|CAI|CAM|CBA|CBR|CBT|CBU|CC|CCO|CCQ|CD|CDL|CDM|CDR|CDS|CE|CEL|CFD|CG|CGS|CHI|CHL|CHQ|CJ|CJB|CLB|CLM|CLN|CM|CMD|CMG|CMP|CMR|CMS|CNL|CNS|COR|CRD|CRI|CRZ|CS|CSL|CT|CTA|CTH|CTN|CTV|CZL|DCR|DCV|DF|DGU|DIU|DPN|DRA|DRD|DRT|DSV|DT|DVL|ECH|EF|EM|EMAR|EMC|EMCA|EMG|EMS|ERM|ERS|ES|ESD|ESF|ESM|ESN|ESO|ESP|ET|EW|EX|EZ|FAG|FL|FLP|FM|FND|FNP|FR|FRI|FRL|GAL|GAR|GC|GCI|GCR|GES|GET|GI|GLI|GMB|GO|GOM|GP|GPI|GRA|GRB|GRD|GRI|GRM|GRO|GRP|GS|GSV|GUA|HBR|HC|HER|HK|IAC|IAN|IAT|IB|IBG|IBM|IBN|IBR|ICM|ICR|IDT|IEP|IGP|IMA|IMB|INP|IPC|IPS|IPU|IRA|IRP|IT|ITA|ITG|ITN|ITQ|ITR|ITU|IVA|JAL|JAM|JAR|JAU|JBF|JC|JCR|JFA|JGS|JM|JQL|JRC|JRH|JTI|KD|KS|LEP|LGM|LI|LIM|LIN|LM|LME|LMG|LO|LOT|LTC|LVN|MA|MAM|MAP|MAR|MAS|MAT|MAZ|MBA|MBC|MBP|MC|MCL|MD|MDN|MDP|ME|MEL|MEN|MG|MGC|MGD|MGG|MGP|MGS|MMR|MNA|MNO|MNT|MO|MOC|MOF|MOR|MP|MPR|MQ|MR|MRC|MRE|MRP|MRQ|MS|MSL|MSS|MT|MTO|MUC|NE|NEP|NER|NH|NHD|NIP|NOV|NS|NUP|NV|NVA|NVG|NVH|OCA|OCB|OLE|OLP|ORL|OS|OUR|OVC|PA|PAC|PAL|PAT|PB|PBA|PCT|PDB|PDD|PDM|PDN|PE|PER|PFZ|PGP|PGR|PGT|PI|PIR|PIZ|PL|PLC|PLF|PLN|PLO|PLS|PMG|PMT|PNG|PNL|PNP|POL|POM|PON|PPM|PPT|PQA|PR|PRA|PRC|PRG|PRI|PRJ|PRM|PRP|PRR|PRS|PRT|PSA|PSB|PSE|PSP|PTG|PTL|PTP|PTR|QP|QSM|QTN|RAMO|RAS|RBB|RBC|RBN|RBS|RC|RDP|RFR|RG|RGF|RGP|RGT|RHR|RIN|RIP|RJ|RM|RN|RNP|RO|ROD|ROS|RP|RPD|RPR|RR|RS|RSC|RST|SAB|SAD|SAG|SAL|SAR|SAS|SAT|SB|SBS|SC|SCA|SCD|SCT|SDV|SE|SEG|SFS|SG|SID|SIEG|SIS|SJ|SJA|SJB|SJC|SJM|SJP|SJQ|SJR|SJS|SLA|SLD|SLM|SLR|SLT|SM|SMA|SMD|SMN|SMO|SMR|SMS|SO|SOE|SP|SPA|SPD|SPI|SPM|SPP|SPR|SPS|SPT|SPV|SRI|SRO|SRP|SRQ|SRV|SSG|STB|STH|SVR|SWO|TA|TAB|TAM|TAR|TAU|TAV|TBG|TBO|TBS|TDS|TER|TF|TFR|TGI|TH|TIT|TMO|TNB|TO|TOT|TP|TPA|TPR|TQ|TR|TRB|TUB|TUP|TUR|TVO|UBA|UC|UCH|UNI|UR|URA|URB|URN|URP|URU|VC|VCR|VDR|VGA|VGS|VLG|VM|VP|VPE|VPS|VRD|VRG|VRS|VS|VSP|VTG|XRE|ZCR)\s+([0-9]+)',
              --'\m(AAG|ABN)\s+([0-9]+)',
              'gi'
            ) AS match
            GROUP BY match[1], match[2]
    
            UNION ALL ------- ref codes from NOM_SEGLOGR --
    
            SELECT
              match[1] || ' ' || match[2] AS replace_from,
              match[1] || '-' || match[2] AS replace_to,
              COUNT(*) AS occurrences,
              'NOM_SEGLOGR' AS field_name,
              LEFT(MIN("NOM_SEGLOGR"), 256) AS sample
            FROM public.dados_tipos_corrigidos,
            LATERAL regexp_matches(
              "NOM_SEGLOGR",
              '\m(AAG|ABN|ABR|AC|ACD|ACP|ADD|ADF|ADM|AG|AGP|AHB|AHM|AIG|AIP|AL|ALD|ALE|ALG|ALT|AM|AMB|AMG|AMJ|AMN|AMP|ANG|AP|API|APS|AR|ARA|ARF|ARG|ARH|ARI|ARM|ARR|ARS|ART|ARV|ASO|ASS|ATB|ATI|ATN|ATR|AUR|AVA|AVF|AVM|AVR|AXA|AZM|BA|BAC|BAI|BAS|BB|BBD|BBR|BBS|BC|BCO|BFT|BGI|BGP|BIL|BJ|BLC|BOC|BOM|BR|BRA|BRB|BRC|BRE|BRI|BRN|BRO|BS|BSM|BTA|BTC|BTM|BTT|BTV|BTZ|BUR|BV|CA|CAC|CAI|CAM|CBA|CBR|CBT|CBU|CC|CCO|CCQ|CD|CDL|CDM|CDR|CDS|CE|CEL|CFD|CG|CGS|CHI|CHL|CHQ|CJ|CJB|CLB|CLM|CLN|CM|CMD|CMG|CMP|CMR|CMS|CNL|CNS|COR|CRD|CRI|CRZ|CS|CSL|CT|CTA|CTH|CTN|CTV|CZL|DCR|DCV|DF|DGU|DIU|DPN|DRA|DRD|DRT|DSV|DT|DVL|ECH|EF|EM|EMAR|EMC|EMCA|EMG|EMS|ERM|ERS|ES|ESD|ESF|ESM|ESN|ESO|ESP|ET|EW|EX|EZ|FAG|FL|FLP|FM|FND|FNP|FR|FRI|FRL|GAL|GAR|GC|GCI|GCR|GES|GET|GI|GLI|GMB|GO|GOM|GP|GPI|GRA|GRB|GRD|GRI|GRM|GRO|GRP|GS|GSV|GUA|HBR|HC|HER|HK|IAC|IAN|IAT|IB|IBG|IBM|IBN|IBR|ICM|ICR|IDT|IEP|IGP|IMA|IMB|INP|IPC|IPS|IPU|IRA|IRP|IT|ITA|ITG|ITN|ITQ|ITR|ITU|IVA|JAL|JAM|JAR|JAU|JBF|JC|JCR|JFA|JGS|JM|JQL|JRC|JRH|JTI|KD|KS|LEP|LGM|LI|LIM|LIN|LM|LME|LMG|LO|LOT|LTC|LVN|MA|MAM|MAP|MAR|MAS|MAT|MAZ|MBA|MBC|MBP|MC|MCL|MD|MDN|MDP|ME|MEL|MEN|MG|MGC|MGD|MGG|MGP|MGS|MMR|MNA|MNO|MNT|MO|MOC|MOF|MOR|MP|MPR|MQ|MR|MRC|MRE|MRP|MRQ|MS|MSL|MSS|MT|MTO|MUC|NE|NEP|NER|NH|NHD|NIP|NOV|NS|NUP|NV|NVA|NVG|NVH|OCA|OCB|OLE|OLP|ORL|OS|OUR|OVC|PA|PAC|PAL|PAT|PB|PBA|PCT|PDB|PDD|PDM|PDN|PE|PER|PFZ|PGP|PGR|PGT|PI|PIR|PIZ|PL|PLC|PLF|PLN|PLO|PLS|PMG|PMT|PNG|PNL|PNP|POL|POM|PON|PPM|PPT|PQA|PR|PRA|PRC|PRG|PRI|PRJ|PRM|PRP|PRR|PRS|PRT|PSA|PSB|PSE|PSP|PTG|PTL|PTP|PTR|QP|QSM|QTN|RAMO|RAS|RBB|RBC|RBN|RBS|RC|RDP|RFR|RG|RGF|RGP|RGT|RHR|RIN|RIP|RJ|RM|RN|RNP|RO|ROD|ROS|RP|RPD|RPR|RR|RS|RSC|RST|SAB|SAD|SAG|SAL|SAR|SAS|SAT|SB|SBS|SC|SCA|SCD|SCT|SDV|SE|SEG|SFS|SG|SID|SIEG|SIS|SJ|SJA|SJB|SJC|SJM|SJP|SJQ|SJR|SJS|SLA|SLD|SLM|SLR|SLT|SM|SMA|SMD|SMN|SMO|SMR|SMS|SO|SOE|SP|SPA|SPD|SPI|SPM|SPP|SPR|SPS|SPT|SPV|SRI|SRO|SRP|SRQ|SRV|SSG|STB|STH|SVR|SWO|TA|TAB|TAM|TAR|TAU|TAV|TBG|TBO|TBS|TDS|TER|TF|TFR|TGI|TH|TIT|TMO|TNB|TO|TOT|TP|TPA|TPR|TQ|TR|TRB|TUB|TUP|TUR|TVO|UBA|UC|UCH|UNI|UR|URA|URB|URN|URP|URU|VC|VCR|VDR|VGA|VGS|VLG|VM|VP|VPE|VPS|VRD|VRG|VRS|VS|VSP|VTG|XRE|ZCR)\s+([0-9]+)',
              --'\m(AAG|ABN)\s+([0-9]+)',
              'gi'
            ) AS match
            GROUP BY match[1], match[2]
    
            UNION ALL ------- ref codes from DSC_MODIFICADOR --
    
            SELECT
              match[1] || ' ' || match[2] AS replace_from,
              match[1] || '-' || match[2] AS replace_to,
              COUNT(*) AS occurrences,
              'DSC_MODIFICADOR' AS field_name,
              LEFT(MIN("DSC_MODIFICADOR"), 256) AS sample
            FROM public.dados_tipos_corrigidos,
            LATERAL regexp_matches(
              "DSC_MODIFICADOR",
              -- NOTE: Do not include the following suffixes because they have other meanings
                 -- 'AP' -> 'Apartamento'
                 -- 'BC' -> 'Bloco'
                 -- 'BLC' -> 'Bloco'
                 -- 'CS' -> 'Casa'
                 -- 'CA' -> 'Casa'
                 -- 'CJ' -> 'Conjunto'
                 -- 'MD' -> 'Módulo'
                 -- 'MR' -> 'Módulo Rural'
                 -- 'NOV' -> 'Novembro'
                 -- 'OCA' -> 'Oca'
                 -- 'LO' -> 'Lote'
                 -- 'LOT' -> 'Lote'
                 -- 'ROD' -> 'Rodovia'
                 -- 'SAL' -> 'SALA'
                 -- 'SLA' -> 'SALA'
                 -- 'SMS' -> 'SMS'
                 -- 'UC' -> 'Unidade Consumidora'
              '\m(AAG|ABN|ABR|AC|ACD|ACP|ADD|ADF|ADM|AG|AGP|AHB|AHM|AIG|AIP|AL|ALD|ALE|ALG|ALT|AM|AMB|AMG|AMJ|AMN|AMP|ANG|API|APS|AR|ARA|ARF|ARG|ARH|ARI|ARM|ARR|ARS|ART|ARV|ASO|ASS|ATB|ATI|ATN|ATR|AUR|AVA|AVF|AVM|AVR|AXA|AZM|BA|BAC|BAI|BAS|BB|BBD|BBR|BBS|BCO|BFT|BGI|BGP|BIL|BJ|BOC|BOM|BR|BRA|BRB|BRC|BRE|BRI|BRN|BRO|BS|BSM|BTA|BTC|BTM|BTT|BTV|BTZ|BUR|BV|CAC|CAI|CAM|CBA|CBR|CBT|CBU|CC|CCO|CCQ|CD|CDL|CDM|CDR|CDS|CE|CEL|CFD|CG|CGS|CHI|CHL|CHQ|CJB|CLB|CLM|CLN|CM|CMD|CMG|CMP|CMR|CMS|CNL|CNS|COR|CRD|CRI|CRZ|CSL|CT|CTA|CTH|CTN|CTV|CZL|DCR|DCV|DF|DGU|DIU|DPN|DRA|DRD|DRT|DSV|DT|DVL|ECH|EF|EM|EMAR|EMC|EMCA|EMG|EMS|ERM|ERS|ES|ESD|ESF|ESM|ESN|ESO|ESP|ET|EW|EX|EZ|FAG|FL|FLP|FM|FND|FNP|FR|FRI|FRL|GAL|GAR|GC|GCI|GCR|GES|GET|GI|GLI|GMB|GO|GOM|GP|GPI|GRA|GRB|GRD|GRI|GRM|GRO|GRP|GS|GSV|GUA|HBR|HC|HER|HK|IAC|IAN|IAT|IB|IBG|IBM|IBN|IBR|ICM|ICR|IDT|IEP|IGP|IMA|IMB|INP|IPC|IPS|IPU|IRA|IRP|IT|ITA|ITG|ITN|ITQ|ITR|ITU|IVA|JAL|JAM|JAR|JAU|JBF|JC|JCR|JFA|JGS|JM|JQL|JRC|JRH|JTI|KD|KS|LEP|LGM|LI|LIM|LIN|LM|LME|LMG|LTC|LVN|MA|MAM|MAP|MAR|MAS|MAT|MAZ|MBA|MBC|MBP|MC|MCL|MDN|MDP|ME|MEL|MEN|MG|MGC|MGD|MGG|MGP|MGS|MMR|MNA|MNO|MNT|MO|MOC|MOF|MOR|MP|MPR|MQ|MRC|MRE|MRP|MRQ|MS|MSL|MSS|MT|MTO|MUC|NE|NEP|NER|NH|NHD|NIP|NS|NUP|NV|NVA|NVG|NVH|OCB|OLE|OLP|ORL|OS|OUR|OVC|PA|PAC|PAL|PAT|PB|PBA|PCT|PDB|PDD|PDM|PDN|PE|PER|PFZ|PGP|PGR|PGT|PI|PIR|PIZ|PL|PLC|PLF|PLN|PLO|PLS|PMG|PMT|PNG|PNL|PNP|POL|POM|PON|PPM|PPT|PQA|PR|PRA|PRC|PRG|PRI|PRJ|PRM|PRP|PRR|PRS|PRT|PSA|PSB|PSE|PSP|PTG|PTL|PTP|PTR|QP|QSM|QTN|RAMO|RAS|RBB|RBC|RBN|RBS|RC|RDP|RFR|RG|RGF|RGP|RGT|RHR|RIN|RIP|RJ|RM|RN|RNP|RO|ROS|RP|RPD|RPR|RR|RS|RSC|RST|SAB|SAD|SAG|SAR|SAS|SAT|SB|SBS|SC|SCA|SCD|SCT|SDV|SE|SEG|SFS|SG|SID|SIEG|SIS|SJ|SJA|SJB|SJC|SJM|SJP|SJQ|SJR|SJS|SLD|SLM|SLR|SLT|SM|SMA|SMD|SMN|SMO|SMR|SO|SOE|SP|SPA|SPD|SPI|SPM|SPP|SPR|SPS|SPT|SPV|SRI|SRO|SRP|SRQ|SRV|SSG|STB|STH|SVR|SWO|TA|TAB|TAM|TAR|TAU|TAV|TBG|TBO|TBS|TDS|TER|TF|TFR|TGI|TH|TIT|TMO|TNB|TO|TOT|TP|TPA|TPR|TQ|TR|TRB|TUB|TUP|TUR|TVO|UBA|UCH|UNI|UR|URA|URB|URN|URP|URU|VC|VCR|VDR|VGA|VGS|VLG|VM|VP|VPE|VPS|VRD|VRG|VRS|VS|VSP|VTG|XRE|ZCR)\s+([0-9]+)',
              --'\m(AAG|ABN)\s+([0-9]+)',
              'gi'
            ) AS match
            GROUP BY match[1], match[2]
    
            UNION ALL ------- ref codes from DSC_ESTABELECIMENTO --
    
            SELECT
              match[1] || ' ' || match[2] AS replace_from,
              match[1] || '-' || match[2] AS replace_to,
              COUNT(*) AS occurrences,
              'DSC_ESTABELECIMENTO' AS field_name,
              LEFT(MIN("DSC_ESTABELECIMENTO"), 256) AS sample
            FROM public.dados_tipos_corrigidos,
            LATERAL regexp_matches(
              "DSC_ESTABELECIMENTO",
              '\m(BR|DF|GO|MA|MG|MS|MT|PA|PB|PE|PI|PR|RJ|RN|RO|RR|RS|RST|SC|SP)\s+([0-9]+)',
              --'\m(AAG|ABN)\s+([0-9]+)',
              'gi'
            ) AS match
            GROUP BY match[1], match[2]
    
            UNION ALL ------- ref codes from VAL_COMP_ELEM1 --
    
            SELECT
              match[1] || ' ' || match[2] AS replace_from,
              match[1] || '-' || match[2] AS replace_to,
              COUNT(*) AS occurrences,
              'VAL_COMP_ELEM1' AS field_name,
              LEFT(MIN("VAL_COMP_ELEM1"), 256) AS sample
            FROM public.dados_tipos_corrigidos,
            LATERAL regexp_matches(
              "VAL_COMP_ELEM1",
              -- NOTE: Do not include the following suffixes because they have other meanings
                 -- 'AP' -> 'Apartamento'
                 -- 'BC' -> 'Bloco'
                 -- 'BLC' -> 'Bloco'
                 -- 'CS' -> 'Casa'
                 -- 'CA' -> 'Casa'
                 -- 'CJ' -> 'Conjunto'
                 -- 'MD' -> 'Módulo'
                 -- 'MR' -> 'Módulo Rural'
                 -- 'NOV' -> 'Novembro'
                 -- 'OCA' -> 'Oca'
                 -- 'LO' -> 'Lote'
                 -- 'LOT' -> 'Lote'
                 -- 'ROD' -> 'Rodovia'
                 -- 'SLA' -> 'SALA'
                 -- 'SMS' -> 'SMS'
                 -- 'UC' -> 'Unidade Consumidora'
              '\m(AAG|ABN|ABR|AC|ACD|ACP|ADD|ADF|ADM|AG|AGP|AHB|AHM|AIG|AIP|AL|ALD|ALE|ALG|ALT|AM|AMB|AMG|AMJ|AMN|AMP|ANG|API|APS|AR|ARA|ARF|ARG|ARH|ARI|ARM|ARR|ARS|ART|ARV|ASO|ASS|ATB|ATI|ATN|ATR|AUR|AVA|AVF|AVM|AVR|AXA|AZM|BA|BAC|BAI|BAS|BB|BBD|BBR|BBS|BCO|BFT|BGI|BGP|BIL|BJ|BOC|BOM|BR|BRA|BRB|BRC|BRE|BRI|BRN|BRO|BS|BSM|BTA|BTC|BTM|BTT|BTV|BTZ|BUR|BV|CAC|CAI|CAM|CBA|CBR|CBT|CBU|CC|CCO|CCQ|CD|CDL|CDM|CDR|CDS|CE|CEL|CFD|CG|CGS|CHI|CHL|CHQ|CJB|CLB|CLM|CLN|CM|CMD|CMG|CMP|CMR|CMS|CNL|CNS|COR|CRD|CRI|CRZ|CSL|CT|CTA|CTH|CTN|CTV|CZL|DCR|DCV|DF|DGU|DIU|DPN|DRA|DRD|DRT|DSV|DT|DVL|ECH|EF|EM|EMAR|EMC|EMCA|EMG|EMS|ERM|ERS|ES|ESD|ESF|ESM|ESN|ESO|ESP|ET|EW|EX|EZ|FAG|FL|FLP|FM|FND|FNP|FR|FRI|FRL|GAL|GAR|GC|GCI|GCR|GES|GET|GI|GLI|GMB|GO|GOM|GP|GPI|GRA|GRB|GRD|GRI|GRM|GRO|GRP|GS|GSV|GUA|HBR|HC|HER|HK|IAC|IAN|IAT|IB|IBG|IBM|IBN|IBR|ICM|ICR|IDT|IEP|IGP|IMA|IMB|INP|IPC|IPS|IPU|IRA|IRP|IT|ITA|ITG|ITN|ITQ|ITR|ITU|IVA|JAL|JAM|JAR|JAU|JBF|JC|JCR|JFA|JGS|JM|JQL|JRC|JRH|JTI|KD|KS|LEP|LGM|LI|LIM|LIN|LM|LME|LMG|LTC|LVN|MA|MAM|MAP|MAR|MAS|MAT|MAZ|MBA|MBC|MBP|MC|MCL|MDN|MDP|ME|MEL|MEN|MG|MGC|MGD|MGG|MGP|MGS|MMR|MNA|MNO|MNT|MO|MOC|MOF|MOR|MP|MPR|MQ|MRC|MRE|MRP|MRQ|MS|MSL|MSS|MT|MTO|MUC|NE|NEP|NER|NH|NHD|NIP|NS|NUP|NV|NVA|NVG|NVH|OCB|OLE|OLP|ORL|OS|OUR|OVC|PA|PAC|PAL|PAT|PB|PBA|PCT|PDB|PDD|PDM|PDN|PE|PER|PFZ|PGP|PGR|PGT|PI|PIR|PIZ|PL|PLC|PLF|PLN|PLO|PLS|PMG|PMT|PNG|PNL|PNP|POL|POM|PON|PPM|PPT|PQA|PR|PRA|PRC|PRG|PRI|PRJ|PRM|PRP|PRR|PRS|PRT|PSA|PSB|PSE|PSP|PTG|PTL|PTP|PTR|QP|QSM|QTN|RAMO|RAS|RBB|RBC|RBN|RBS|RC|RDP|RFR|RG|RGF|RGP|RGT|RHR|RIN|RIP|RJ|RM|RN|RNP|RO|ROS|RP|RPD|RPR|RR|RS|RSC|RST|SAB|SAD|SAG|SAL|SAR|SAS|SAT|SB|SBS|SC|SCA|SCD|SCT|SDV|SE|SEG|SFS|SG|SID|SIEG|SIS|SJ|SJA|SJB|SJC|SJM|SJP|SJQ|SJR|SJS|SLD|SLM|SLR|SLT|SM|SMA|SMD|SMN|SMO|SMR|SO|SOE|SP|SPA|SPD|SPI|SPM|SPP|SPR|SPS|SPT|SPV|SRI|SRO|SRP|SRQ|SRV|SSG|STB|STH|SVR|SWO|TA|TAB|TAM|TAR|TAU|TAV|TBG|TBO|TBS|TDS|TER|TF|TFR|TGI|TH|TIT|TMO|TNB|TO|TOT|TP|TPA|TPR|TQ|TR|TRB|TUB|TUP|TUR|TVO|UBA|UCH|UNI|UR|URA|URB|URN|URP|URU|VC|VCR|VDR|VGA|VGS|VLG|VM|VP|VPE|VPS|VRD|VRG|VRS|VS|VSP|VTG|XRE|ZCR)\s+([0-9]+)',
              --'\m(AAG|ABN)\s+([0-9]+)',
              'gi'
            ) AS match
            GROUP BY match[1], match[2]
    
            UNION ALL ------- ref codes from VAL_COMP_ELEM2 --
    
            SELECT
              match[1] || ' ' || match[2] AS replace_from,
              match[1] || '-' || match[2] AS replace_to,
              COUNT(*) AS occurrences,
              'VAL_COMP_ELEM2' AS field_name,
              LEFT(MIN("VAL_COMP_ELEM2"), 256) AS sample
            FROM public.dados_tipos_corrigidos,
            LATERAL regexp_matches(
              "VAL_COMP_ELEM2",
              -- NOTE: Do not include the following suffixes because they have other meanings
                 -- 'AP' -> 'Apartamento'
                 -- 'CS' -> 'Casa'
                 -- 'CA' -> 'Casa'
                 -- 'CJ' -> 'Conjunto'
                 -- 'MD' -> 'Módulo'
                 -- 'MR' -> 'Módulo Rural'
                 -- 'NOV' -> 'Novembro'
                 -- 'LOT' -> 'Lote'
                 -- 'SMS' -> 'SMS'
              '\m(AAG|ABN|ABR|AC|ACD|ACP|ADD|ADF|ADM|AG|AGP|AHB|AHM|AIG|AIP|AL|ALD|ALE|ALG|ALT|AM|AMB|AMG|AMJ|AMN|AMP|ANG|API|APS|AR|ARA|ARF|ARG|ARH|ARI|ARM|ARR|ARS|ART|ARV|ASO|ASS|ATB|ATI|ATN|ATR|AUR|AVA|AVF|AVM|AVR|AXA|AZM|BA|BAC|BAI|BAS|BB|BBD|BBR|BBS|BC|BCO|BFT|BGI|BGP|BIL|BJ|BLC|BOC|BOM|BR|BRA|BRB|BRC|BRE|BRI|BRN|BRO|BS|BSM|BTA|BTC|BTM|BTT|BTV|BTZ|BUR|BV|CAC|CAI|CAM|CBA|CBR|CBT|CBU|CC|CCO|CCQ|CD|CDL|CDM|CDR|CDS|CE|CEL|CFD|CG|CGS|CHI|CHL|CHQ|CJB|CLB|CLM|CLN|CM|CMD|CMG|CMP|CMR|CMS|CNL|CNS|COR|CRD|CRI|CRZ|CSL|CT|CTA|CTH|CTN|CTV|CZL|DCR|DCV|DF|DGU|DIU|DPN|DRA|DRD|DRT|DSV|DT|DVL|ECH|EF|EM|EMAR|EMC|EMCA|EMG|EMS|ERM|ERS|ES|ESD|ESF|ESM|ESN|ESO|ESP|ET|EW|EX|EZ|FAG|FL|FLP|FM|FND|FNP|FR|FRI|FRL|GAL|GAR|GC|GCI|GCR|GES|GET|GI|GLI|GMB|GO|GOM|GP|GPI|GRA|GRB|GRD|GRI|GRM|GRO|GRP|GS|GSV|GUA|HBR|HC|HER|HK|IAC|IAN|IAT|IB|IBG|IBM|IBN|IBR|ICM|ICR|IDT|IEP|IGP|IMA|IMB|INP|IPC|IPS|IPU|IRA|IRP|IT|ITA|ITG|ITN|ITQ|ITR|ITU|IVA|JAL|JAM|JAR|JAU|JBF|JC|JCR|JFA|JGS|JM|JQL|JRC|JRH|JTI|KD|KS|LEP|LGM|LI|LIM|LIN|LM|LME|LMG|LO|LTC|LVN|MA|MAM|MAP|MAR|MAS|MAT|MAZ|MBA|MBC|MBP|MC|MCL|MDN|MDP|ME|MEL|MEN|MG|MGC|MGD|MGG|MGP|MGS|MMR|MNA|MNO|MNT|MO|MOC|MOF|MOR|MP|MPR|MQ|MRC|MRE|MRP|MRQ|MS|MSL|MSS|MT|MTO|MUC|NE|NEP|NER|NH|NHD|NIP|NS|NUP|NV|NVA|NVG|NVH|OCA|OCB|OLE|OLP|ORL|OS|OUR|OVC|PA|PAC|PAL|PAT|PB|PBA|PCT|PDB|PDD|PDM|PDN|PE|PER|PFZ|PGP|PGR|PGT|PI|PIR|PIZ|PL|PLC|PLF|PLN|PLO|PLS|PMG|PMT|PNG|PNL|PNP|POL|POM|PON|PPM|PPT|PQA|PR|PRA|PRC|PRG|PRI|PRJ|PRM|PRP|PRR|PRS|PRT|PSA|PSB|PSE|PSP|PTG|PTL|PTP|PTR|QP|QSM|QTN|RAMO|RAS|RBB|RBC|RBN|RBS|RC|RDP|RFR|RG|RGF|RGP|RGT|RHR|RIN|RIP|RJ|RM|RN|RNP|RO|ROD|ROS|RP|RPD|RPR|RR|RS|RSC|RST|SAB|SAD|SAG|SAL|SAR|SAS|SAT|SB|SBS|SC|SCA|SCD|SCT|SDV|SE|SEG|SFS|SG|SID|SIEG|SIS|SJ|SJA|SJB|SJC|SJM|SJP|SJQ|SJR|SJS|SLA|SLD|SLM|SLR|SLT|SM|SMA|SMD|SMN|SMO|SMR|SO|SOE|SP|SPA|SPD|SPI|SPM|SPP|SPR|SPS|SPT|SPV|SRI|SRO|SRP|SRQ|SRV|SSG|STB|STH|SVR|SWO|TA|TAB|TAM|TAR|TAU|TAV|TBG|TBO|TBS|TDS|TER|TF|TFR|TGI|TH|TIT|TMO|TNB|TO|TOT|TP|TPA|TPR|TQ|TR|TRB|TUB|TUP|TUR|TVO|UBA|UC|UCH|UNI|UR|URA|URB|URN|URP|URU|VC|VCR|VDR|VGA|VGS|VLG|VM|VP|VPE|VPS|VRD|VRG|VRS|VS|VSP|VTG|XRE|ZCR)\s+([0-9]+)',
              --'\m(AAG|ABN)\s+([0-9]+)',
              'gi'
            ) AS match
            GROUP BY match[1], match[2]
    
            UNION ALL ------- ref codes from VAL_COMP_ELEM3 --
    
            SELECT
              match[1] || ' ' || match[2] AS replace_from,
              match[1] || '-' || match[2] AS replace_to,
              COUNT(*) AS occurrences,
              'VAL_COMP_ELEM3' AS field_name,
              LEFT(MIN("VAL_COMP_ELEM3"), 256) AS sample
            FROM public.dados_tipos_corrigidos,
            LATERAL regexp_matches(
              "VAL_COMP_ELEM3",
              -- NOTE: Do not include the following suffixes because they have other meanings
                 -- 'AP' -> 'Apartamento'
                 -- 'CS' -> 'Casa'
                 -- 'CA' -> 'Casa'
                 -- 'LOT' -> 'Lote'
                 -- 'SMS' -> 'SMS'
              '\m(AAG|ABN|ABR|AC|ACD|ACP|ADD|ADF|ADM|AG|AGP|AHB|AHM|AIG|AIP|AL|ALD|ALE|ALG|ALT|AM|AMB|AMG|AMJ|AMN|AMP|ANG|API|APS|AR|ARA|ARF|ARG|ARH|ARI|ARM|ARR|ARS|ART|ARV|ASO|ASS|ATB|ATI|ATN|ATR|AUR|AVA|AVF|AVM|AVR|AXA|AZM|BA|BAC|BAI|BAS|BB|BBD|BBR|BBS|BC|BCO|BFT|BGI|BGP|BIL|BJ|BLC|BOC|BOM|BR|BRA|BRB|BRC|BRE|BRI|BRN|BRO|BS|BSM|BTA|BTC|BTM|BTT|BTV|BTZ|BUR|BV|CAC|CAI|CAM|CBA|CBR|CBT|CBU|CC|CCO|CCQ|CD|CDL|CDM|CDR|CDS|CE|CEL|CFD|CG|CGS|CHI|CHL|CHQ|CJ|CJB|CLB|CLM|CLN|CM|CMD|CMG|CMP|CMR|CMS|CNL|CNS|COR|CRD|CRI|CRZ|CSL|CT|CTA|CTH|CTN|CTV|CZL|DCR|DCV|DF|DGU|DIU|DPN|DRA|DRD|DRT|DSV|DT|DVL|ECH|EF|EM|EMAR|EMC|EMCA|EMG|EMS|ERM|ERS|ES|ESD|ESF|ESM|ESN|ESO|ESP|ET|EW|EX|EZ|FAG|FL|FLP|FM|FND|FNP|FR|FRI|FRL|GAL|GAR|GC|GCI|GCR|GES|GET|GI|GLI|GMB|GO|GOM|GP|GPI|GRA|GRB|GRD|GRI|GRM|GRO|GRP|GS|GSV|GUA|HBR|HC|HER|HK|IAC|IAN|IAT|IB|IBG|IBM|IBN|IBR|ICM|ICR|IDT|IEP|IGP|IMA|IMB|INP|IPC|IPS|IPU|IRA|IRP|IT|ITA|ITG|ITN|ITQ|ITR|ITU|IVA|JAL|JAM|JAR|JAU|JBF|JC|JCR|JFA|JGS|JM|JQL|JRC|JRH|JTI|KD|KS|LEP|LGM|LI|LIM|LIN|LM|LME|LMG|LO|LTC|LVN|MA|MAM|MAP|MAR|MAS|MAT|MAZ|MBA|MBC|MBP|MC|MCL|MD|MDN|MDP|ME|MEL|MEN|MG|MGC|MGD|MGG|MGP|MGS|MMR|MNA|MNO|MNT|MO|MOC|MOF|MOR|MP|MPR|MQ|MR|MRC|MRE|MRP|MRQ|MS|MSL|MSS|MT|MTO|MUC|NE|NEP|NER|NH|NHD|NIP|NOV|NS|NUP|NV|NVA|NVG|NVH|OCA|OCB|OLE|OLP|ORL|OS|OUR|OVC|PA|PAC|PAL|PAT|PB|PBA|PCT|PDB|PDD|PDM|PDN|PE|PER|PFZ|PGP|PGR|PGT|PI|PIR|PIZ|PL|PLC|PLF|PLN|PLO|PLS|PMG|PMT|PNG|PNL|PNP|POL|POM|PON|PPM|PPT|PQA|PR|PRA|PRC|PRG|PRI|PRJ|PRM|PRP|PRR|PRS|PRT|PSA|PSB|PSE|PSP|PTG|PTL|PTP|PTR|QP|QSM|QTN|RAMO|RAS|RBB|RBC|RBN|RBS|RC|RDP|RFR|RG|RGF|RGP|RGT|RHR|RIN|RIP|RJ|RM|RN|RNP|RO|ROD|ROS|RP|RPD|RPR|RR|RS|RSC|RST|SAB|SAD|SAG|SAL|SAR|SAS|SAT|SB|SBS|SC|SCA|SCD|SCT|SDV|SE|SEG|SFS|SG|SID|SIEG|SIS|SJ|SJA|SJB|SJC|SJM|SJP|SJQ|SJR|SJS|SLA|SLD|SLM|SLR|SLT|SM|SMA|SMD|SMN|SMO|SMR|SO|SOE|SP|SPA|SPD|SPI|SPM|SPP|SPR|SPS|SPT|SPV|SRI|SRO|SRP|SRQ|SRV|SSG|STB|STH|SVR|SWO|TA|TAB|TAM|TAR|TAU|TAV|TBG|TBO|TBS|TDS|TER|TF|TFR|TGI|TH|TIT|TMO|TNB|TO|TOT|TP|TPA|TPR|TQ|TR|TRB|TUB|TUP|TUR|TVO|UBA|UC|UCH|UNI|UR|URA|URB|URN|URP|URU|VC|VCR|VDR|VGA|VGS|VLG|VM|VP|VPE|VPS|VRD|VRG|VRS|VS|VSP|VTG|XRE|ZCR)\s+([0-9]+)',
              --'\m(AAG|ABN)\s+([0-9]+)',
              'gi'
            ) AS match
            GROUP BY match[1], match[2]
    
            UNION ALL ------- ref codes from VAL_COMP_ELEM4 --
    
            SELECT
              match[1] || ' ' || match[2] AS replace_from,
              match[1] || '-' || match[2] AS replace_to,
              COUNT(*) AS occurrences,
              'VAL_COMP_ELEM4' AS field_name,
              LEFT(MIN("VAL_COMP_ELEM4"), 256) AS sample
            FROM public.dados_tipos_corrigidos,
            LATERAL regexp_matches(
              "VAL_COMP_ELEM4",
              -- NOTE: Do not include the following suffixes because they have other meanings
                 -- 'AP' -> 'Apartamento'
                 -- 'CS' -> 'Casa'
                 -- 'CA' -> 'Casa'
                 -- 'LOT' -> 'Lote'
                 -- 'SMS' -> 'SMS'
              '\m(AAG|ABN|ABR|AC|ACD|ACP|ADD|ADF|ADM|AG|AGP|AHB|AHM|AIG|AIP|AL|ALD|ALE|ALG|ALT|AM|AMB|AMG|AMJ|AMN|AMP|ANG|API|APS|AR|ARA|ARF|ARG|ARH|ARI|ARM|ARR|ARS|ART|ARV|ASO|ASS|ATB|ATI|ATN|ATR|AUR|AVA|AVF|AVM|AVR|AXA|AZM|BA|BAC|BAI|BAS|BB|BBD|BBR|BBS|BC|BCO|BFT|BGI|BGP|BIL|BJ|BLC|BOC|BOM|BR|BRA|BRB|BRC|BRE|BRI|BRN|BRO|BS|BSM|BTA|BTC|BTM|BTT|BTV|BTZ|BUR|BV|CAC|CAI|CAM|CBA|CBR|CBT|CBU|CC|CCO|CCQ|CD|CDL|CDM|CDR|CDS|CE|CEL|CFD|CG|CGS|CHI|CHL|CHQ|CJ|CJB|CLB|CLM|CLN|CM|CMD|CMG|CMP|CMR|CMS|CNL|CNS|COR|CRD|CRI|CRZ|CSL|CT|CTA|CTH|CTN|CTV|CZL|DCR|DCV|DF|DGU|DIU|DPN|DRA|DRD|DRT|DSV|DT|DVL|ECH|EF|EM|EMAR|EMC|EMCA|EMG|EMS|ERM|ERS|ES|ESD|ESF|ESM|ESN|ESO|ESP|ET|EW|EX|EZ|FAG|FL|FLP|FM|FND|FNP|FR|FRI|FRL|GAL|GAR|GC|GCI|GCR|GES|GET|GI|GLI|GMB|GO|GOM|GP|GPI|GRA|GRB|GRD|GRI|GRM|GRO|GRP|GS|GSV|GUA|HBR|HC|HER|HK|IAC|IAN|IAT|IB|IBG|IBM|IBN|IBR|ICM|ICR|IDT|IEP|IGP|IMA|IMB|INP|IPC|IPS|IPU|IRA|IRP|IT|ITA|ITG|ITN|ITQ|ITR|ITU|IVA|JAL|JAM|JAR|JAU|JBF|JC|JCR|JFA|JGS|JM|JQL|JRC|JRH|JTI|KD|KS|LEP|LGM|LI|LIM|LIN|LM|LME|LMG|LO|LTC|LVN|MA|MAM|MAP|MAR|MAS|MAT|MAZ|MBA|MBC|MBP|MC|MCL|MD|MDN|MDP|ME|MEL|MEN|MG|MGC|MGD|MGG|MGP|MGS|MMR|MNA|MNO|MNT|MO|MOC|MOF|MOR|MP|MPR|MQ|MR|MRC|MRE|MRP|MRQ|MS|MSL|MSS|MT|MTO|MUC|NE|NEP|NER|NH|NHD|NIP|NOV|NS|NUP|NV|NVA|NVG|NVH|OCA|OCB|OLE|OLP|ORL|OS|OUR|OVC|PA|PAC|PAL|PAT|PB|PBA|PCT|PDB|PDD|PDM|PDN|PE|PER|PFZ|PGP|PGR|PGT|PI|PIR|PIZ|PL|PLC|PLF|PLN|PLO|PLS|PMG|PMT|PNG|PNL|PNP|POL|POM|PON|PPM|PPT|PQA|PR|PRA|PRC|PRG|PRI|PRJ|PRM|PRP|PRR|PRS|PRT|PSA|PSB|PSE|PSP|PTG|PTL|PTP|PTR|QP|QSM|QTN|RAMO|RAS|RBB|RBC|RBN|RBS|RC|RDP|RFR|RG|RGF|RGP|RGT|RHR|RIN|RIP|RJ|RM|RN|RNP|RO|ROD|ROS|RP|RPD|RPR|RR|RS|RSC|RST|SAB|SAD|SAG|SAL|SAR|SAS|SAT|SB|SBS|SC|SCA|SCD|SCT|SDV|SE|SEG|SFS|SG|SID|SIEG|SIS|SJ|SJA|SJB|SJC|SJM|SJP|SJQ|SJR|SJS|SLA|SLD|SLM|SLR|SLT|SM|SMA|SMD|SMN|SMO|SMR|SO|SOE|SP|SPA|SPD|SPI|SPM|SPP|SPR|SPS|SPT|SPV|SRI|SRO|SRP|SRQ|SRV|SSG|STB|STH|SVR|SWO|TA|TAB|TAM|TAR|TAU|TAV|TBG|TBO|TBS|TDS|TER|TF|TFR|TGI|TH|TIT|TMO|TNB|TO|TOT|TP|TPA|TPR|TQ|TR|TRB|TUB|TUP|TUR|TVO|UBA|UC|UCH|UNI|UR|URA|URB|URN|URP|URU|VC|VCR|VDR|VGA|VGS|VLG|VM|VP|VPE|VPS|VRD|VRG|VRS|VS|VSP|VTG|XRE|ZCR)\s+([0-9]+)',
              --'\m(AAG|ABN)\s+([0-9]+)',
              'gi'
            ) AS match
            GROUP BY match[1], match[2]
    
            UNION ALL ------- ref codes from VAL_COMP_ELEM5 --
    
            SELECT
              match[1] || ' ' || match[2] AS replace_from,
              match[1] || '-' || match[2] AS replace_to,
              COUNT(*) AS occurrences,
              'VAL_COMP_ELEM5' AS field_name,
              LEFT(MIN("VAL_COMP_ELEM5"), 256) AS sample
            FROM public.dados_tipos_corrigidos,
            LATERAL regexp_matches(
              "VAL_COMP_ELEM5",
              -- NOTE: Do not include the following suffixes because they have other meanings
                 -- 'AP' -> 'Apartamento'
                 -- 'CS' -> 'Casa'
                 -- 'CA' -> 'Casa'
                 -- 'LOT' -> 'Lote'
                 -- 'SMS' -> 'SMS'
              '\m(AAG|ABN|ABR|AC|ACD|ACP|ADD|ADF|ADM|AG|AGP|AHB|AHM|AIG|AIP|AL|ALD|ALE|ALG|ALT|AM|AMB|AMG|AMJ|AMN|AMP|ANG|API|APS|AR|ARA|ARF|ARG|ARH|ARI|ARM|ARR|ARS|ART|ARV|ASO|ASS|ATB|ATI|ATN|ATR|AUR|AVA|AVF|AVM|AVR|AXA|AZM|BA|BAC|BAI|BAS|BB|BBD|BBR|BBS|BC|BCO|BFT|BGI|BGP|BIL|BJ|BLC|BOC|BOM|BR|BRA|BRB|BRC|BRE|BRI|BRN|BRO|BS|BSM|BTA|BTC|BTM|BTT|BTV|BTZ|BUR|BV|CAC|CAI|CAM|CBA|CBR|CBT|CBU|CC|CCO|CCQ|CD|CDL|CDM|CDR|CDS|CE|CEL|CFD|CG|CGS|CHI|CHL|CHQ|CJ|CJB|CLB|CLM|CLN|CM|CMD|CMG|CMP|CMR|CMS|CNL|CNS|COR|CRD|CRI|CRZ|CSL|CT|CTA|CTH|CTN|CTV|CZL|DCR|DCV|DF|DGU|DIU|DPN|DRA|DRD|DRT|DSV|DT|DVL|ECH|EF|EM|EMAR|EMC|EMCA|EMG|EMS|ERM|ERS|ES|ESD|ESF|ESM|ESN|ESO|ESP|ET|EW|EX|EZ|FAG|FL|FLP|FM|FND|FNP|FR|FRI|FRL|GAL|GAR|GC|GCI|GCR|GES|GET|GI|GLI|GMB|GO|GOM|GP|GPI|GRA|GRB|GRD|GRI|GRM|GRO|GRP|GS|GSV|GUA|HBR|HC|HER|HK|IAC|IAN|IAT|IB|IBG|IBM|IBN|IBR|ICM|ICR|IDT|IEP|IGP|IMA|IMB|INP|IPC|IPS|IPU|IRA|IRP|IT|ITA|ITG|ITN|ITQ|ITR|ITU|IVA|JAL|JAM|JAR|JAU|JBF|JC|JCR|JFA|JGS|JM|JQL|JRC|JRH|JTI|KD|KS|LEP|LGM|LI|LIM|LIN|LM|LME|LMG|LO|LTC|LVN|MA|MAM|MAP|MAR|MAS|MAT|MAZ|MBA|MBC|MBP|MC|MCL|MD|MDN|MDP|ME|MEL|MEN|MG|MGC|MGD|MGG|MGP|MGS|MMR|MNA|MNO|MNT|MO|MOC|MOF|MOR|MP|MPR|MQ|MR|MRC|MRE|MRP|MRQ|MS|MSL|MSS|MT|MTO|MUC|NE|NEP|NER|NH|NHD|NIP|NOV|NS|NUP|NV|NVA|NVG|NVH|OCA|OCB|OLE|OLP|ORL|OS|OUR|OVC|PA|PAC|PAL|PAT|PB|PBA|PCT|PDB|PDD|PDM|PDN|PE|PER|PFZ|PGP|PGR|PGT|PI|PIR|PIZ|PL|PLC|PLF|PLN|PLO|PLS|PMG|PMT|PNG|PNL|PNP|POL|POM|PON|PPM|PPT|PQA|PR|PRA|PRC|PRG|PRI|PRJ|PRM|PRP|PRR|PRS|PRT|PSA|PSB|PSE|PSP|PTG|PTL|PTP|PTR|QP|QSM|QTN|RAMO|RAS|RBB|RBC|RBN|RBS|RC|RDP|RFR|RG|RGF|RGP|RGT|RHR|RIN|RIP|RJ|RM|RN|RNP|RO|ROD|ROS|RP|RPD|RPR|RR|RS|RSC|RST|SAB|SAD|SAG|SAL|SAR|SAS|SAT|SB|SBS|SC|SCA|SCD|SCT|SDV|SE|SEG|SFS|SG|SID|SIEG|SIS|SJ|SJA|SJB|SJC|SJM|SJP|SJQ|SJR|SJS|SLA|SLD|SLM|SLR|SLT|SM|SMA|SMD|SMN|SMO|SMR|SO|SOE|SP|SPA|SPD|SPI|SPM|SPP|SPR|SPS|SPT|SPV|SRI|SRO|SRP|SRQ|SRV|SSG|STB|STH|SVR|SWO|TA|TAB|TAM|TAR|TAU|TAV|TBG|TBO|TBS|TDS|TER|TF|TFR|TGI|TH|TIT|TMO|TNB|TO|TOT|TP|TPA|TPR|TQ|TR|TRB|TUB|TUP|TUR|TVO|UBA|UC|UCH|UNI|UR|URA|URB|URN|URP|URU|VC|VCR|VDR|VGA|VGS|VLG|VM|VP|VPE|VPS|VRD|VRG|VRS|VS|VSP|VTG|XRE|ZCR)\s+([0-9]+)',
              --'\m(AAG|ABN)\s+([0-9]+)',
              'gi'
            ) AS match
            GROUP BY match[1], match[2]
        ) AS c22
        
  ; -- END OF : CREATE TABLE dictionary.replace_from_to_part_a


  -- Create table with >MISSING< replace_to
  DROP TABLE IF EXISTS dictionary.replace_from_to_part_b;
  CREATE TABLE dictionary.replace_from_to_part_b AS
  SELECT c22_orig.word AS replace_from,
         rft.replace_to,
         rft.replace_to_alt,
         c22_orig.occurrences AS occurrences_on_cnefe,
         rft.restrict_to_area,
         rft."rule",
         'word' AS word_or_expression,
         c22_orig.field_name,
         c22_orig.sample,
         rft."source"
  FROM "dictionary".cnefe2022 AS c22_orig
  LEFT JOIN "dictionary".replace_from_to_part_a AS rft ON c22_orig.word = rft.replace_from
  WHERE c22_orig.word !~ '^-?\d+$'
    AND ( rft.replace_to IS NULL AND "source" IS NULL)
  ORDER BY c22_orig.occurrences DESC;

  -- Unite replace_from_to parts A + B
  DROP TABLE IF EXISTS dictionary.replace_from_to;
  CREATE TABLE dictionary.replace_from_to AS
  SELECT * FROM "dictionary".replace_from_to_part_a
  UNION ALL
  SELECT * FROM "dictionary".replace_from_to_part_b;

  -- Drop temporary tables
  DROP TABLE IF EXISTS dictionary.replace_from_to_part_a;
  DROP TABLE IF EXISTS dictionary.replace_from_to_part_b;


--------------------------------------------------
-- Build table dictionary.replace_from_to : END --
--------------------------------------------------


-----------------------------------------------------
-- Update table dictionary.replace_from_to : BEGIN --
-----------------------------------------------------


   -- Adjust dictionary.replace_from_to to prefer dictionary.source_basic_replacement values (de, da, etc) --
    
      -- Step 1: UPDATE existing rows
      UPDATE dictionary.replace_from_to AS rft
      SET replace_to = sbr.replace_to,
          "source" = 'santamariense'
      FROM dictionary.source_basic_replacement AS sbr
      WHERE rft.replace_from = sbr.replace_from;
      -- Step 2: INSERT new rows
      INSERT INTO dictionary.replace_from_to (replace_from, replace_to, replace_to_alt, occurrences_on_cnefe, restrict_to_area, "rule", word_or_expression, "source")
      SELECT sbr.replace_from,
             sbr.replace_to,
             sbr.replace_to_alt,
             sbr.occurrences_on_cnefe::INTEGER AS occurrences_on_cnefe,
             NULLIF(sbr.restrict_to_area,'')::INTEGER[] AS restrict_to_area,
             sbr."rule",
             sbr.word_or_expression,
             sbr."source"
      FROM dictionary.source_basic_replacement AS sbr
      LEFT JOIN dictionary.replace_from_to AS rft
        ON sbr.replace_from = rft.replace_from
      WHERE rft.replace_from IS NULL;


   -- In case of rebuilding of the dictionary, update missing ones from the last dictionary build
   -- Do not touch specified values to restrict_to_area
   UPDATE dictionary.replace_from_to rft
   SET
       replace_to = bckp.replace_to,
       replace_to_alt = bckp.replace_to_alt,
       occurrences_on_cnefe = bckp.occurrences_on_cnefe,
       "rule" = bckp.rule,
       word_or_expression = bckp.word_or_expression,
       sample = bckp.sample,
       "source" = bckp.source
   FROM dictionary.replace_from_to_bckp20260329 bckp ### Modify here the source table. Generally it is always the last backup
   WHERE rft.replace_from = bckp.replace_from
     AND rft.field_name = bckp.field_name
     AND rft.restrict_to_area IS NOT DISTINCT FROM bckp.restrict_to_area
     AND rft.restrict_to_area IS NULL
     AND ( FALSE
           OR rft.replace_to IS DISTINCT FROM bckp.replace_to
           OR rft.replace_to_alt IS DISTINCT FROM bckp.replace_to_alt
           OR rft.occurrences_on_cnefe IS DISTINCT FROM bckp.occurrences_on_cnefe
           OR rft.rule IS DISTINCT FROM bckp.rule
           OR rft.word_or_expression IS DISTINCT FROM bckp.word_or_expression
           OR rft.sample IS DISTINCT FROM bckp.sample
           OR rft.source IS DISTINCT FROM bckp.source
         )
   ;

   -- Replace ^ with apostrophe '
   UPDATE "dictionary".replace_from_to
      SET replace_to = replace(replace_to, '^', '''')
   WHERE replace_to LIKE '%^%';


-----------------------------------------------------
-- Update table dictionary.replace_from_to : END   --
-----------------------------------------------------




--------------------------------------------------------
-- Create and fill field contains_housenumber : BEGIN --
--------------------------------------------------------

-- It defines if the word is used in a row that contains housenumbers
-- Note: If contains_housenumber = NULL, the result can be False or True. There are fields that contains so restricted number of rows that are not worth to consider.
-- Estimated time to run: 25 minutes

-- Insert a new field to the dictionary of replacement
      ALTER TABLE dictionary.replace_from_to ADD COLUMN contains_housenumber BOOLEAN;


-- Build tokens for rows that contain housenumbers
   -- All the block runs in about 23 minutes. Every "create table" takes about 2.5 minutes to run.

      DROP TABLE IF EXISTS dictionary.tmp_tokens_dsc_estabelecimento;
      CREATE TABLE dictionary.tmp_tokens_dsc_estabelecimento AS
      SELECT DISTINCT
          'DSC_ESTABELECIMENTO' AS field_name,
          unnest(string_to_array("DSC_ESTABELECIMENTO",' ')) AS word
      FROM public.dados_tipos_corrigidos
      WHERE "NUM_ENDERECO" <> 0
      AND "DSC_ESTABELECIMENTO" IS NOT NULL;
      
      DROP TABLE IF EXISTS dictionary.tmp_tokens_nom_seglogr;
      CREATE TABLE dictionary.tmp_tokens_nom_seglogr AS
      SELECT DISTINCT
          'NOM_SEGLOGR' AS field_name,
          unnest(string_to_array("NOM_SEGLOGR",' ')) AS word
      FROM public.dados_tipos_corrigidos
      WHERE "NUM_ENDERECO" <> 0
      AND "NOM_SEGLOGR" IS NOT NULL;
      
      DROP TABLE IF EXISTS dictionary.tmp_tokens_dsc_localidade;
      CREATE TABLE dictionary.tmp_tokens_dsc_localidade AS
      SELECT DISTINCT
          'DSC_LOCALIDADE' AS field_name,
          unnest(string_to_array("DSC_LOCALIDADE",' ')) AS word
      FROM public.dados_tipos_corrigidos
      WHERE "NUM_ENDERECO" <> 0
      AND "DSC_LOCALIDADE" IS NOT NULL;
      
      DROP TABLE IF EXISTS dictionary.tmp_tokens_dsc_modificador;
      CREATE TABLE dictionary.tmp_tokens_dsc_modificador AS
      SELECT DISTINCT
          'DSC_MODIFICADOR' AS field_name,
          unnest(string_to_array("DSC_MODIFICADOR",' ')) AS word
      FROM public.dados_tipos_corrigidos
      WHERE "NUM_ENDERECO" <> 0
      AND "DSC_MODIFICADOR" IS NOT NULL;
      
      DROP TABLE IF EXISTS dictionary.tmp_tokens_val_comp_elem1;
      CREATE TABLE dictionary.tmp_tokens_val_comp_elem1 AS
      SELECT DISTINCT
          'VAL_COMP_ELEM1' AS field_name,
          unnest(string_to_array("VAL_COMP_ELEM1",' ')) AS word
      FROM public.dados_tipos_corrigidos
      WHERE "NUM_ENDERECO" <> 0
      AND "VAL_COMP_ELEM1" IS NOT NULL;
      
      DROP TABLE IF EXISTS dictionary.tmp_tokens_val_comp_elem2;
      CREATE TABLE dictionary.tmp_tokens_val_comp_elem2 AS
      SELECT DISTINCT
          'VAL_COMP_ELEM2' AS field_name,
          unnest(string_to_array("VAL_COMP_ELEM2",' ')) AS word
      FROM public.dados_tipos_corrigidos
      WHERE "NUM_ENDERECO" <> 0
      AND "VAL_COMP_ELEM2" IS NOT NULL;
      
      DROP TABLE IF EXISTS dictionary.tmp_tokens_val_comp_elem3;
      CREATE TABLE dictionary.tmp_tokens_val_comp_elem3 AS
      SELECT DISTINCT
          'VAL_COMP_ELEM3' AS field_name,
          unnest(string_to_array("VAL_COMP_ELEM3",' ')) AS word
      FROM public.dados_tipos_corrigidos
      WHERE "NUM_ENDERECO" <> 0
      AND "VAL_COMP_ELEM3" IS NOT NULL;
      
      DROP TABLE IF EXISTS dictionary.tmp_tokens_val_comp_elem4;
      CREATE TABLE dictionary.tmp_tokens_val_comp_elem4 AS
      SELECT DISTINCT
          'VAL_COMP_ELEM4' AS field_name,
          unnest(string_to_array("VAL_COMP_ELEM4",' ')) AS word
      FROM public.dados_tipos_corrigidos
      WHERE "NUM_ENDERECO" <> 0
      AND "VAL_COMP_ELEM4" IS NOT NULL;
      
      DROP TABLE IF EXISTS dictionary.tmp_tokens_val_comp_elem5;
      CREATE TABLE dictionary.tmp_tokens_val_comp_elem5 AS
      SELECT DISTINCT
          'VAL_COMP_ELEM5' AS field_name,
          unnest(string_to_array("VAL_COMP_ELEM5",' ')) AS word
      FROM public.dados_tipos_corrigidos
      WHERE "NUM_ENDERECO" <> 0
      AND "VAL_COMP_ELEM5" IS NOT NULL;


-- Merge all tokens

      DROP TABLE IF EXISTS dictionary.tmp_tokens_all;
      CREATE TABLE dictionary.tmp_tokens_all AS
      
      SELECT * FROM dictionary.tmp_tokens_dsc_estabelecimento
      UNION
      SELECT * FROM dictionary.tmp_tokens_nom_seglogr
      UNION
      SELECT * FROM dictionary.tmp_tokens_dsc_localidade
      UNION
      SELECT * FROM dictionary.tmp_tokens_dsc_modificador
      UNION
      SELECT * FROM dictionary.tmp_tokens_val_comp_elem1
      UNION
      SELECT * FROM dictionary.tmp_tokens_val_comp_elem2
      UNION
      SELECT * FROM dictionary.tmp_tokens_val_comp_elem3
      UNION
      SELECT * FROM dictionary.tmp_tokens_val_comp_elem4
      UNION
      SELECT * FROM dictionary.tmp_tokens_val_comp_elem5;
      

      CREATE INDEX idx_tmp_tokens_all ON dictionary.tmp_tokens_all (field_name,word);

-- Update dictionary where token appears with housenumber

      UPDATE dictionary.replace_from_to d
      SET contains_housenumber = TRUE
      FROM dictionary.tmp_tokens_all t
      WHERE d.field_name = t.field_name
      AND d.replace_from = t.word;

-- Clear 'EDF' manually (if not done before)
      UPDATE dictionary.replace_from_to
      SET replace_to = '' -- Make it blank
      -- SELECT * FROM dictionary.replace_from_to -- Keep this line for tests
      WHERE replace_from = 'EDF'
      AND field_name IN ('NOM_TIPO_SEGLOGR', 'NOM_SEGLOGR', 'DSC_LOCALIDADE');

-- Cleanup

      DROP TABLE dictionary.tmp_tokens_dsc_estabelecimento;
      DROP TABLE dictionary.tmp_tokens_nom_seglogr;
      DROP TABLE dictionary.tmp_tokens_dsc_localidade;
      DROP TABLE dictionary.tmp_tokens_dsc_modificador;
      DROP TABLE dictionary.tmp_tokens_val_comp_elem1;
      DROP TABLE dictionary.tmp_tokens_val_comp_elem2;
      DROP TABLE dictionary.tmp_tokens_val_comp_elem3;
      DROP TABLE dictionary.tmp_tokens_val_comp_elem4;
      DROP TABLE dictionary.tmp_tokens_val_comp_elem5;
      DROP TABLE dictionary.tmp_tokens_all;
      
      DROP INDEX IF EXISTS idx_tmp_tokens_all;


-- Sanity check

      SELECT
          contains_housenumber,
          COUNT(*)
      FROM dictionary.replace_from_to
      GROUP BY contains_housenumber;

          ---------------------
          --  Result:        --
          --  true = 992821  --
          --  NULL = 273881  --
          ---------------------


--------------------------------------------------------
-- Create and fill field contains_housenumber : END   --
--------------------------------------------------------

--------------------
-- Create indexes --
--------------------

DROP INDEX IF EXISTS dictionary_rft_rf; CREATE INDEX dictionary_rft_rf ON dictionary.replace_from_to(replace_from);
DROP INDEX IF EXISTS dictionary_rft_rt; CREATE INDEX dictionary_rft_rt ON dictionary.replace_from_to(replace_to);



-- Next steps --
  DO $$
  BEGIN
      RAISE EXCEPTION '
           ===================================================================================
           =====                                                                         =====
           =====    MANUAL STEP REQUIRED to apply the dictionary into the data           =====
           =====                                                                         =====
           =====    Run src/py/parallel_text_update.py                                   =====
           =====                                                                         =====
           ===================================================================================
      ';
  END $$;


-------------------------------------------------------------------------------
-- Auxiliary Code to fetch words to be corrected, updated and others : BEGIN --
-------------------------------------------------------------------------------

  -- NOTE:  >>>>>>>>>>>>>>>>>> JUST IGNORE IT <<<<<<<<<<<<<<<<<<<<<<<

  -- Fetch words to be corrected manually : BEGIN --

  -- Fetch all "words" that contain letters and numbers, obtain their patterns to try to unwrap them
  -- Patterns are checked manually, and after that, to compose a dictionary of replacement
    -- Examples
    SELECT *
    FROM public.palavras_com_uso
    WHERE (
        SELECT COUNT(*)
        FROM regexp_matches(palavra, '\d+', 'g')
    ) > 2;
    -- Patterns
    SELECT DISTINCT 
           regexp_replace(palavra, '\d+', '%', 'g') AS pattern
    FROM public.palavras_com_uso
    WHERE (
        SELECT COUNT(*)
        FROM regexp_matches(palavra, '\d+', 'g')
    ) > 2;

  -- Fetch words from CNEFE2022 that are not in the source dictionaries.
  SELECT cnefe2022.*
  FROM public.dict_cnefe2022 AS cnefe2022
  LEFT JOIN dictionary.source_osm_portuguese_cleared AS cleared
    ON upper(cleared.replace_from) = cnefe2022.word
    AND cleared.occurrences_on_cnefe::INT > 2
  WHERE cleared.replace_from IS NULL
    AND cnefe2022.word !~ '[0-9]'
    AND cnefe2022.field_name != 'DSC_ESTABELECIMENTO'
    AND cnefe2022.occurrences > 50
  ORDER BY cnefe2022.occurrences DESC;
  

  -- Fetch words to be corrected manually : END --
	




=== TESTS ===



SELECT * FROM public.palavras_com_uso
WHERE palavra LIKE '%A%G'

SELECT DISTINCT "NOM_COMP_ELEM5" FROM public.dados_tipos_corrigidos ORDER BY "NOM_COMP_ELEM5" ASC
LIMIT 1


--DROP TABLE IF EXISTS public._palavras_a_corrigir;
--CREATE TABLE public._palavras_a_corrigir AS
SELECT pcu.* -- count(pcu.*) -- pcu.* 
FROM public.palavras_com_uso AS pcu
LEFT JOIN (
    SELECT word, wordascii
    FROM dblink('dbname=dictionary', 'SELECT word, wordascii FROM public.pt_words;')
    AS wdic(word text, wordascii text)
) AS wdic
ON pcu.palavra = UPPER(wdic.wordascii)
WHERE pcu.palavra !~ '\d'
  --AND pcu.palavra LIKE 'Z%' -- Change here, letter by letter
  AND wdic.word IS NULL
--ORDER BY pcu.palavra ASC -- random()
--LIMIT 1000;


SELECT pcu.* -- count(pcu.*) -- pcu.* 
FROM public.palavras_com_uso AS pcu
WHERE pcu.palavra = '%C%SMS'


SELECT pcu.* -- count(pcu.*) -- pcu.* 
FROM public.dict_cnefe2022 AS pcu
WHERE pcu.word = '%A%G'


SELECT *
FROM public.dados_tipos_corrigidos
--WHERE "COD_DISTRITO" = 431690710 AND "NOM_SEGLOGR" LIKE '%COIT%'
WHERE "VAL_COMP_ELEM1" LIKE '%0MS%'


SELECT *
FROM public.dict_cnefe2022
WHERE word LIKE '%SUCAM37A1%' 
  AND length(regexp_replace(word, '[^A-Za-z]', '', 'g')) = 8
ORDER BY word;



== Correct most used words

     SELECT replace_from, sample, field_name, occurrences_on_cnefe,
     FROM "dictionary".replace_from_to
     WHERE replace_to IS NULL
       AND field_name = 'DSC_ESTABELECIMENTO';


SELECT * --COUNT (DISTINCT replace_from)
FROM "dictionary".replace_from_to
WHERE field_name = 'DSC_ESTABELECIMENTO'
  replace_from = 'USARIA'
  AND replace_to IS NULL
  AND occurrences_on_cnefe = 1;


SELECT *
FROM "dictionary".replace_from_to
--WHERE word_or_expression = 'expression'
ORDER BY occurrences_on_cnefe DESC
LIMIT 1000


-- Ensure pg_trgm is enabled
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- For manually correcting the words with more occurrences


SELECT *
       /*
       replace_from,
       initcap(REPLACE(REPLACE(replace_from, 'RR', 'R'), 'SS', 'S')) AS replace_to,
       replace_to_alt,
       samples,
       field_names,
       total_occurrences
       */
FROM (
       SELECT
         --ROW_NUMBER() OVER (ORDER BY replace_from) AS id_row, -- row id
         replace_from,
         --initcap(replace_from) AS just_initcap,
         --initcap(replace_from) AS replace_to,--
         '' AS replace_to,
         '' AS replace_to_alt,
         string_agg(DISTINCT sample, ' | ') AS samples,
         string_agg(DISTINCT field_name, ' | ') AS field_names,
         SUM(occurrences_on_cnefe) AS total_occurrences
       FROM "dictionary".replace_from_to
       WHERE TRUE
         --AND replace_from !~ '\d'
         --AND (replace_from LIKE 'BOMBON%' OR replace_from LIKE 'BONBON%' OR replace_from LIKE 'BOLBON%' OR replace_from LIKE 'BOMBOM%')
         AND replace_to = 'Apartamento'
         --AND replace_from LIKE '%TUR'
         --AND ( replace_from ~ 'N[PB]' OR replace_from ~ 'M[CDFGHJKLMNQRSTVXZ]' )
         --AND ( replace_from NOT LIKE '%POLI' OR replace_from NOT LIKE '%POLIS' )
         --AND field_name = 'DSC_ESTABELECIMENTO'
         --AND field_name LIKE '%VAL%'
         --AND replace_from !~ '[0-9]' AND replace_from ~ '[A-Za-z]' -- NOT contais numbers and DO contains letters
         --AND replace_from ~ '[0-9]' AND replace_from ~ '[A-Za-z]' -- contais numbers and letters
         --AND REGEXP_REPLACE(TRIM(replace_from), '[[:space:]]', '', 'g') ~ '^[0-9]+$'-- contais numbers only
         --AND field_name LIKE 'VAL_COMP%'
         --AND field_name = 'DSC_LOCALIDADE'
         AND field_name = 'NOM_SEGLOGR'
         --AND (replace_from LIKE '%COM' OR replace_from LIKE '%COMBR')
         --AND ( replace_from LIKE '%RRR%' OR replace_from LIKE '%SSS%')
         --AND similarity(replace_from, 'BODEGA') >= 0.5 -- It finds typos easily -- EXTRACTED UNTIL 450th
         --AND replace_from ~* '^[bcdfghjklmnpqrstvwxyz]+$'
         --AND length(replace_from) < 4
       GROUP BY replace_from
       ORDER BY total_occurrences DESC, replace_from ASC
     )
--WHERE total_occurrences <= 4
LIMIT 10000;



-- Correct miscorrected words
WITH vals AS (
    SELECT unnest(ARRAY[
'Contrução', 'Lachonete', 'Metalúgica', 'Spaço', 'Vovo', 'Audio', 'e-Agro', 'Estâcia' -- Complete list here
    ]) AS v
)
SELECT 
         --ROW_NUMBER() OVER (ORDER BY replace_from) AS id_row, -- row id
         replace_from,
         --initcap(replace_from) AS just_initcap,
         --initcap(replace_from) AS replace_to,--
         '' AS replace_to,
         '' AS replace_to_alt,
         string_agg(DISTINCT sample, ' | ') AS samples,
         string_agg(DISTINCT field_name, ' | ') AS field_names,
         SUM(occurrences_on_cnefe) AS total_occurrences
FROM "dictionary".replace_from_to t
WHERE EXISTS (
    SELECT 1
    FROM unnest(string_to_array(t.replace_to, ' ')) AS word
    WHERE word IN (SELECT v FROM vals)
)
OR t.replace_from IN (
    SELECT unaccent(UPPER(v)) FROM vals
)
GROUP BY t.replace_from
ORDER BY replace_from;




    -- Words from OSM in Portuguese from Brazil and Portugal
    SELECT c22.word AS replace_from,
	       osm.replace_to AS replace_to,
		   osm.replace_to_alt AS replace_to_alt,
		   c22.occurrences AS occurrences_on_cnefe,
		   osm.restrict_to_area AS restrict_to_area,
		   osm.rule AS "rule",
		   osm.word_or_expression AS word_or_expression,
		   c22.field_name AS field_name,
		   c22.sample AS sample,
		   osm.source AS "source"
	FROM "dictionary".cnefe2022 AS c22
	LEFT JOIN "dictionary".source_osm_portuguese_cleared AS osm
	   ON c22.word = osm.replace_from
    WHERE c22.word !~ '\d'
	  AND osm.occurrences_on_source IS NULL -- The higher the number, the higher is the chance of the word being correct
	ORDER BY c22.occurrences DESC
	LIMIT 1000;


WITH all_fields AS (
    SELECT replace_to AS field
    FROM dictionary.replace_from_to
    UNION
    SELECT replace_to_alt AS field
    FROM dictionary.replace_from_to
),
split_words AS (
    -- split by space into individual words
    SELECT unnest(string_to_array(field, ' ')) AS word
    FROM all_fields
),
normalized AS (
    -- remove accents to produce a comparable base form
    SELECT 
        word,
        unaccent(word) AS base
    FROM split_words
),
grouped AS (
    -- group all variants of the same unaccented base
    SELECT 
        base,
        array_agg(DISTINCT word ORDER BY word) AS variants
    FROM normalized
    GROUP BY base
)
SELECT upper(base), array_to_string(variants, ',') AS variant_group
FROM grouped
WHERE array_length(variants, 1) > 1
ORDER BY variants;


-- Captures possible corrections from wikidata
SELECT wkd.replace_from, wkd.replace_to, '' AS replace_to_alt, rft.sample, rft.field_name, rft.occurrences_on_cnefe AS total_occurrences
FROM "dictionary".cnefe_wikidata_ptbr_join_corrected_only AS wkd
LEFT JOIN "dictionary".replace_from_to AS rft ON rft.replace_from = wkd.replace_from
WHERE rft.field_name = 'DSC_ESTABELECIMENTO'
  AND rft.replace_to IS NULL
  AND rft.occurrences_on_cnefe < 1000 AND rft.occurrences_on_cnefe > 1
ORDER BY rft.occurrences_on_cnefe DESC;


== Crosses data with wikidata and extracts possible correction for checking

SELECT 
    wkd.replace_from,
    wkd.replace_to,
    wkd.occurrences_on_wikidata,
    string_agg(DISTINCT rft.sample, ' | ') AS samples,
    string_agg(DISTINCT rft.field_name, ' | ') AS field_names,
    SUM(rft.occurrences_on_cnefe) AS total_occurrences
FROM dictionary.replace_from_to AS rft
INNER JOIN dictionary.cnefe_wikidata_ptbr_join_corrected_only AS wkd 
       ON rft.replace_from = wkd.replace_from
WHERE rft.replace_to IS NULL
GROUP BY 
    wkd.replace_from,
    wkd.replace_to,
    wkd.occurrences_on_wikidata
ORDER BY total_occurrences DESC
LIMIT 10000;


-- Create backups --
--CREATE TABLE "dictionary".replace_from_to_bckp20260119 AS SELECT * FROM "dictionary".replace_from_to;


== Preview and update statement


SELECT DISTINCT replace_from
FROM "dictionary".replace_from_to
WHERE "source" = 'santamariense'
ORDER BY replace_from

SELECT *
FROM "dictionary".replace_from_to
WHERE replace_from = 'VINTE E';


SELECT *
FROM "dictionary".replace_from_to
WHERE replace_from LIKE '%ULTRASON%'
  AND field_name = 'DSC_ESTABELECIMENTO'
ORDER BY occurrences_on_cnefe DESC;


UPDATE "dictionary".replace_from_to
SET replace_to = 'Pedras',
    --replace_to_alt = 'Unidade Básica de Saúde da Família',
    source = 'santamariense'
-- SELECT * FROM  "dictionary".replace_from_to -- Keep this line for tests
WHERE replace_from = 'PREDAS'
  AND restrict_to_area IS NULL -- Do not apply to specific places
  AND field_name IN ( 
                      --'DSC_MODIFICADOR',
                      --'DSC_LOCALIDADE'--,
                      --'DSC_ESTABELECIMENTO'--,
                      --'VAL_COMP_ELEM1',
                      --'VAL_COMP_ELEM3',
                      'NOM_SEGLOGR'--,
                    )
;



-----------------------------------------------------------------------------
-- Auxiliary Code to fetch words to be corrected, updated and others : END --
-----------------------------------------------------------------------------
