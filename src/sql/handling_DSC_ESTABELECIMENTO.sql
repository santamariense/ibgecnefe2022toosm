-- pois Schema --
CREATE SCHEMA IF NOT EXISTS pois;

-- Generate table for crowd correction to check if value is a name or just a description
   --DROP TABLE IF EXISTS pois.set_of_values_to_define_as_name_or_description;
   --CREATE TABLE pois.set_of_values_to_define_as_name_or_description AS
   SELECT replace_from AS replace_from_var,
          ARRAY['é um NOME de estabelecimento','apenas descreve TIPO de estabelecimento ou atividade praticada','parece não ser um nome próprio; nem descreve atividade praticada;vago / alugado / abandonado / etc'] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
          NULL AS score,
          occurrences_on_cnefe AS occurrences_on_cnefe_var,
          sample AS sample_var, 
          CAST(NULL AS text) AS user_name,
          CAST(NULL AS text) AS user_selection,
          CAST(NULL AS text) AS user_public_domain_license,
          CAST(0 AS integer) AS attempt_counter,
          CAST(NULL AS text[]) AS skipped_by_user,
          CAST(FALSE AS boolean) AS locked_by_user
   FROM (
          SELECT DISTINCT dtc."DSC_ESTABELECIMENTO" AS replace_from, fde.dsc_estabelecimento_formatted AS sample, COUNT(dtc."DSC_ESTABELECIMENTO") AS occurrences_on_cnefe
          FROM public.dados_tipos_corrigidos AS dtc
          LEFT JOIN formatted_text.dsc_estabelecimento AS fde ON dtc."DSC_ESTABELECIMENTO" = fde."DSC_ESTABELECIMENTO"
          GROUP BY dtc."DSC_ESTABELECIMENTO", fde.dsc_estabelecimento_formatted
          ORDER BY occurrences_on_cnefe DESC
        ); -- pg_dump -h localhost -U postgres -d ibge_censo2022_addr_coord -t pois.set_of_values_to_define_as_name_or_description --inserts --column-inserts > pois.set_of_values_to_define_as_name_or_description.sql


-- Import csv with POIs that were detected manually (Use 01_loadcsv2psql.py for that)
   -- It will be applied to the dataset on running the query to populate fields later
DROP TABLE IF EXISTS pois.dsc_estabelecimento_manual_tagging;
CREATE TABLE pois.dsc_estabelecimento_manual_tagging AS
SELECT * FROM public.dsc_estabelecimento_manual_tagging;
DROP TABLE IF EXISTS public.dsc_estabelecimento_manual_tagging;

-- Import csv with POIs that were detected manually (simplified version) (Use 01_loadcsv2psql.py for that)
   -- First, run /pois_table/dsc_estabelecimento_manual_tagging_simplified_unwrapper.py 
   -- to convert dsc_estabelecimento_manual_tagging_simplified.csv 
   -- into dsc_estabelecimento_manual_tagging_simplified_unwrapped.csv
DROP TABLE IF EXISTS pois.dsc_estabelecimento_manual_tagging_simplified_unwrapped;
CREATE TABLE pois.dsc_estabelecimento_manual_tagging_simplified_unwrapped AS
SELECT * FROM public.dsc_estabelecimento_manual_tagging_simplified_unwrapped;
DROP TABLE IF EXISTS public.dsc_estabelecimento_manual_tagging_simplified_unwrapped;


-- Import tipos_de_pontos_de_interesse_comunidade_* (Use 01_loadcsv2psql.py for that)
   -- Note: Before importing, replace all ' (apostrophes) with §§SQ§§

---------------------------------------------------
-- PART A: Unique information by INDIVIDUAL POIs --
---------------------------------------------------

-- Filter all DSC_ESTABELECIMENTO that are unique in the same address + housenumber
   -- It runs in about 6 minutes
DROP TABLE IF EXISTS pois.unique_in_address;
CREATE TABLE pois.unique_in_address AS
WITH base AS (
  SELECT 
    regexp_replace(trim(
      concat_ws('',
        "COD_SETOR",
        "NUM_QUADRA",
        "NUM_FACE",
        "NOM_TIPO_SEGLOGR",
        "NOM_TITULO_SEGLOGR",
        "NOM_SEGLOGR",
        "NUM_ENDERECO"
      )
    ), '\s+', '', 'g') AS composite_key,
    "DSC_ESTABELECIMENTO",
    id
  FROM public.dados_tipos_corrigidos
  WHERE "NUM_ENDERECO" <> 0
    --AND "DSC_ESTABELECIMENTO" IS NOT NULL -- -> Do not use this statement
  --LIMIT 1000
)
SELECT composite_key, "DSC_ESTABELECIMENTO", id
FROM (
  SELECT *, COUNT(*) OVER (PARTITION BY composite_key) AS cnt
  FROM base
) t
WHERE cnt = 1
  AND "DSC_ESTABELECIMENTO" IS NOT NULL
--LIMIT 1000
;

--------------------------------------------------
-- PART B: Information grouped by types of POIs --
--------------------------------------------------

-- Group by types of DSC_ESTABELECIMENTO
   -- It runs in about 5 minutes
DROP TABLE IF EXISTS pois.types_of_pois;
CREATE TABLE pois.types_of_pois AS
   SELECT DISTINCT dtc."DSC_ESTABELECIMENTO", 
          ftaf.dsc_estabelecimento AS "NOT_A_TAG:_formatted_dsc_estabelecimento", 
          count(dtc."DSC_ESTABELECIMENTO") as "NOT_A_TAG:_occurrences"
   FROM public.dados_tipos_corrigidos AS dtc
   LEFT JOIN formatted_text.all_fields AS ftaf ON dtc.id = ftaf.id            -- Note: Consider to use formatted_text instead
   GROUP by dtc."DSC_ESTABELECIMENTO", ftaf.dsc_estabelecimento
   ORDER by "NOT_A_TAG:_occurrences" DESC;


-- Move top10+ table to pois schema pois : BEGIN --

   -- Procedure to normalize data from imported table into a new table : BEGIN --
          DROP PROCEDURE IF EXISTS pois.create_normalized_table;
          CREATE OR REPLACE PROCEDURE pois.create_normalized_table(
              p_source_table TEXT,
              p_target_table TEXT,
              p_applied_replacements TEXT
          )
          LANGUAGE plpgsql
          AS $$
          DECLARE
              v_schema TEXT;
              v_table TEXT;
              v_sql TEXT;
              v_columns TEXT := '';
              v_col RECORD;
              has_ocorrencias BOOLEAN := FALSE;
          BEGIN
              v_schema := split_part(p_source_table, '.', 1);
              v_table  := split_part(p_source_table, '.', 2);
              -- Detect if ocorrencias column exists
              SELECT EXISTS (
                  SELECT 1
                  FROM information_schema.columns
                  WHERE table_schema = v_schema
                    AND table_name = v_table
                    AND column_name = 'ocorrencias'
              ) INTO has_ocorrencias;
              FOR v_col IN
                  SELECT column_name
                  FROM information_schema.columns
                  WHERE table_schema = v_schema
                    AND table_name = v_table
                  ORDER BY ordinal_position
              LOOP
                  IF v_col.column_name = 'DSC_ESTABELECIMENTO' THEN
                      v_columns := v_columns || format(
                          'NULLIF(REGEXP_REPLACE(TRIM(REPLACE(%I,%L,%L)),E''\\s{2,}'','' '',''g''),'''') AS %I,',
                          v_col.column_name,
                          '§§SQ§§',
                          '''',
                          'DSC_ESTABELECIMENTO'
                      );
                  ELSIF v_col.column_name = 'ocorrencias' THEN
                      v_columns := v_columns || format(
                          'NULLIF(REGEXP_REPLACE(TRIM(REPLACE(%I,%L,%L)),E''\\s{2,}'','' '',''g''),'''')::INTEGER AS %I,',
                          v_col.column_name,
                          '§§SQ§§',
                          '''',
                          'NOT_A_TAG:_ocorrencias'
                      );
                  ELSIF v_col.column_name = 'status' THEN
                      v_columns := v_columns || format(
                          'NULLIF(REGEXP_REPLACE(TRIM(REPLACE(%I,%L,%L)),E''\\s{2,}'','' '',''g''),'''') AS %I,',
                          v_col.column_name,
                          '§§SQ§§',
                          '''',
                          'NOT_A_TAG:_status'
                      );
                  ELSIF v_col.column_name = 'coluna_filtro' THEN
                      v_columns := v_columns || format(
                          'NULLIF(REGEXP_REPLACE(TRIM(REPLACE(%I,%L,%L)),E''\\s{2,}'','' '',''g''),'''') AS %I,',
                          v_col.column_name,
                          '§§SQ§§',
                          '''',
                          'NOT_A_TAG:_coluna_filtro'
                      );
                      ELSIF v_col.column_name = 'NOT_A_TAG:_ignore_me' THEN
                          v_columns := v_columns || format(
                              'CASE 
                                  WHEN UPPER(NULLIF(REGEXP_REPLACE(TRIM(REPLACE(%I,%L,%L)),E''\\s{2,}'','' '',''g''),'''')) = ''YES'' THEN TRUE
                                  WHEN UPPER(NULLIF(REGEXP_REPLACE(TRIM(REPLACE(%I,%L,%L)),E''\\s{2,}'','' '',''g''),'''')) = ''NO'' THEN FALSE
                                  ELSE NULL
                               END AS %I,',
                              v_col.column_name,
                              '§§SQ§§',
                              '''',
                              v_col.column_name,
                              '§§SQ§§',
                              '''',
                              'NOT_A_TAG:_ignore_me'
                          );
                  ELSE
                      v_columns := v_columns || format(
                          'NULLIF(REGEXP_REPLACE(TRIM(REPLACE(%I,%L,%L)),E''\\s{2,}'','' '',''g''),'''') AS %I,',
                          v_col.column_name,
                          '§§SQ§§',
                          '''',
                          v_col.column_name
                      );
                  END IF;
              END LOOP;
              -- Remove trailing comma
              v_columns := left(v_columns, length(v_columns) - 1);
              -- Build SQL with conditional WHERE and ORDER BY
              v_sql := format($f$
                  DROP TABLE IF EXISTS %s;
                  CREATE TABLE %s AS
                  SELECT
                      %s,
                      %L AS "NOT_A_TAG:_applied_replacements"
                  FROM %s
                  %s
                  %s;
              $f$,
                  p_target_table,
                  p_target_table,
                  v_columns,
                  p_applied_replacements,
                  p_source_table,
                  -- WHERE clause only if ocorrencias exists
                  CASE 
                      WHEN has_ocorrencias THEN
                          'WHERE ocorrencias IS NOT NULL AND ocorrencias <> '''''
                      ELSE
                          ''
                  END,
                  -- ORDER BY only if ocorrencias exists
                  CASE 
                      WHEN has_ocorrencias THEN
                          'ORDER BY ocorrencias::INTEGER DESC'
                      ELSE
                          ''
                  END
              );
              EXECUTE v_sql;
          END;
          $$;
   -- Procedure to normalize data from imported table into a new table : END --

   -- Move top10+ table to pois schema pois + normalization
   CALL pois.create_normalized_table(
       'public.tipos_de_pontos_de_interesse_comunidade_202604221200', -- Table from
       'pois.top10plus_community',                                    -- New Table to 
       'tabela10mil+:comunidade>original_pois_names'                  -- Rule applied in the row
   );

   -- Normalize pois.dsc_estabelecimento_manual_tagging_simplified_unwrapped
   CALL pois.create_normalized_table(
       'pois.dsc_estabelecimento_manual_tagging_simplified_unwrapped',             -- Table from
       'pois.dsc_estabelecimento_manual_tagging_simplified_unwrapped_normali',     -- New Table to 
       'dsc_estabelecimento_manual_tagging_simplified_unwrapped'                   -- Rule applied in the row
   );
-- Move top10+ table to pois schema pois : END --



-- Builds the table pois.attachable_table by combining pois.types_of_pois with pois.top10plus_community : BEGIN --

   -- =========================================================
   -- Procedure: pois.build_attachable_table
   --
   -- Description:
   -- Builds the table pois.attachable_table by combining
   -- pois.types_of_pois with pois.top10plus_community.
   --
   -- Matching logic:
   -- 1) Exact match using DSC_ESTABELECIMENTO
   --    → labeled as 'tabela10mil+:comunidade>original_pois_names'
   --
   -- 2) Match using formatted name
   --    (NOT_A_TAG:_formatted_dsc_estabelecimento normalized with upper + unaccent)
   --    → labeled as 'tabela10mil+:comunidade>formatted_pois_names'
   --
   -- Priority:
   -- - Exact match is applied first
   -- - Formatted match only applies when no previous match exists
   --
   -- Notes:
   -- - Columns from top10plus_community are dynamically included
   -- - NOT_A_TAG fields are preserved and enriched during processing
   -- - Table is fully rebuilt on each execution
   -- =========================================================

   -- Create procedure
   DROP PROCEDURE IF EXISTS pois.build_attachable_table;
   CREATE OR REPLACE PROCEDURE pois.build_attachable_table()
   LANGUAGE plpgsql
   AS $$
   DECLARE
       v_cols TEXT := '';
       v_cols_coalesce TEXT := '';
       v_cols_t10 TEXT := '';
       v_sql TEXT;
   BEGIN
      /* STEP 0 — DYNAMIC COLUMNS */
      SELECT string_agg(format('t10.%I', column_name), ', ')
      INTO v_cols_t10
      FROM information_schema.columns
      WHERE table_schema = 'pois'
        AND table_name = 'top10plus_community'
        AND column_name <> 'DSC_ESTABELECIMENTO'
        AND column_name NOT LIKE 'NOT_A_TAG:%';
      SELECT string_agg(
          format('COALESCE(cor.%1$I, ori.%1$I) AS %1$I', column_name),
          E',\n'
      )
      INTO v_cols_coalesce
      FROM information_schema.columns
      WHERE table_schema = 'pois'
        AND table_name = 'top10plus_community'
        AND column_name <> 'DSC_ESTABELECIMENTO'
        AND column_name NOT LIKE 'NOT_A_TAG:%';
      SELECT string_agg(format('t10.%I', column_name), ', ')
      INTO v_cols
      FROM information_schema.columns
      WHERE table_schema = 'pois'
        AND table_name = 'top10plus_community'
        AND column_name <> 'DSC_ESTABELECIMENTO'
        AND column_name NOT LIKE 'NOT_A_TAG:%';
      /* STEP 1 — INITIAL BUILD */
      v_sql := format($f$
      DROP TABLE IF EXISTS pois.attachable_table;
      CREATE TABLE pois.attachable_table AS
      SELECT 
         top."DSC_ESTABELECIMENTO",
         top."NOT_A_TAG:_formatted_dsc_estabelecimento",
         top."NOT_A_TAG:_occurrences",
         NULL::BOOLEAN AS "NOT_A_TAG:_ignore_me",
         NULL::TEXT AS "NOT_A_TAG:_name_or_description",
         NULL::BOOLEAN AS "NOT_A_TAG:_is_complete",
         NULL::TEXT AS "NOT_A_TAG:_applied_replacements",
         %s
      FROM pois.types_of_pois top
      LEFT JOIN pois.top10plus_community t10
      ON top."DSC_ESTABELECIMENTO" = t10."DSC_ESTABELECIMENTO"
      ORDER BY top."NOT_A_TAG:_occurrences" DESC;
      $f$, v_cols);
      EXECUTE v_sql;
      /* STEP 1B — ORIGINAL MATCH */
      v_sql := format($f$
      DROP TABLE IF EXISTS pois.attachable_table_temp;
      CREATE TABLE pois.attachable_table_temp AS SELECT * FROM pois.attachable_table;
      DROP TABLE IF EXISTS pois.attachable_table;
      CREATE TABLE pois.attachable_table AS
      SELECT
          ori."DSC_ESTABELECIMENTO",
          ori."NOT_A_TAG:_formatted_dsc_estabelecimento",
          ori."NOT_A_TAG:_occurrences",
          ori."NOT_A_TAG:_ignore_me",
          ori."NOT_A_TAG:_name_or_description",
          ori."NOT_A_TAG:_is_complete",
          CASE 
              WHEN t10."DSC_ESTABELECIMENTO" IS NOT NULL
              THEN 'tabela10mil+:comunidade>original_pois_names'
              ELSE ori."NOT_A_TAG:_applied_replacements"
          END AS "NOT_A_TAG:_applied_replacements",
          %s
      FROM pois.attachable_table_temp ori
      LEFT JOIN pois.top10plus_community t10
      ON ori."DSC_ESTABELECIMENTO" = t10."DSC_ESTABELECIMENTO";
      $f$, v_cols);
      EXECUTE v_sql;
      /* STEP 2 — FORMATTED MATCH */
      v_sql := format($f$
      DROP TABLE IF EXISTS pois.attachable_table_temp;
      CREATE TABLE pois.attachable_table_temp AS SELECT * FROM pois.attachable_table;
      DROP TABLE IF EXISTS pois.attachable_table CASCADE;
      CREATE TABLE pois.attachable_table AS
      SELECT
          COALESCE(cor."DSC_ESTABELECIMENTO", ori."DSC_ESTABELECIMENTO") AS "DSC_ESTABELECIMENTO",
          COALESCE(cor."NOT_A_TAG:_formatted_dsc_estabelecimento", ori."NOT_A_TAG:_formatted_dsc_estabelecimento") AS "NOT_A_TAG:_formatted_dsc_estabelecimento",
          COALESCE(cor."NOT_A_TAG:_occurrences", ori."NOT_A_TAG:_occurrences") AS "NOT_A_TAG:_occurrences",
          COALESCE(cor."NOT_A_TAG:_ignore_me", ori."NOT_A_TAG:_ignore_me") AS "NOT_A_TAG:_ignore_me",
          COALESCE(cor."NOT_A_TAG:_name_or_description", ori."NOT_A_TAG:_name_or_description") AS "NOT_A_TAG:_name_or_description",
          COALESCE(cor."NOT_A_TAG:_is_complete", ori."NOT_A_TAG:_is_complete") AS "NOT_A_TAG:_is_complete",
          COALESCE(ori."NOT_A_TAG:_applied_replacements", cor."NOT_A_TAG:_applied_replacements") AS "NOT_A_TAG:_applied_replacements",
          %s
      FROM pois.attachable_table_temp ori
      LEFT JOIN (
          SELECT 
              att."DSC_ESTABELECIMENTO",
              att."NOT_A_TAG:_formatted_dsc_estabelecimento",
              att."NOT_A_TAG:_occurrences",
              att."NOT_A_TAG:_ignore_me",
              att."NOT_A_TAG:_name_or_description",
              att."NOT_A_TAG:_is_complete",
              'tabela10mil+:comunidade>formatted_pois_names' AS "NOT_A_TAG:_applied_replacements",
              %s
          FROM pois.attachable_table_temp att
          JOIN pois.top10plus_community t10
            ON unaccent(upper(att."NOT_A_TAG:_formatted_dsc_estabelecimento")) = t10."DSC_ESTABELECIMENTO"
          WHERE att."NOT_A_TAG:_applied_replacements" IS NULL
      ) cor
      ON ori."DSC_ESTABELECIMENTO" = cor."DSC_ESTABELECIMENTO";
      $f$, v_cols_coalesce, v_cols_t10);
      EXECUTE v_sql;
      END;
      -- Drop temporary table
      DROP TABLE IF EXISTS pois.attachable_table_temp;
   $$;

   -- Execute procedure
   CALL pois.build_attachable_table(); -- It runs in about 2 minutes

-- Builds the table pois.attachable_table by combining pois.types_of_pois with pois.top10plus_community : END --



-- Import tags from table pois.dsc_estabelecimento_manual_tagging_simplified_unwrapped_normali : BEGIN --

   -- Step 1. Analize data before running it
   ANALYZE pois.attachable_table;
   ANALYZE pois.dsc_estabelecimento_manual_tagging_simplified_unwrapped_normali;
   
   -- Step 2. Add missing columns
   DO $$
   DECLARE
       col RECORD;
   BEGIN
       FOR col IN
           SELECT column_name, data_type
           FROM information_schema.columns
           WHERE table_schema = 'pois'
             AND table_name = 'dsc_estabelecimento_manual_tagging_simplified_unwrapped_normali'
       LOOP
           -- Skip join/control columns if needed
           IF col.column_name NOT IN ('DSC_ESTABELECIMENTO') THEN
               IF NOT EXISTS (
                   SELECT 1
                   FROM information_schema.columns
                   WHERE table_schema = 'pois'
                     AND table_name = 'attachable_table'
                     AND column_name = col.column_name
               ) THEN
                   EXECUTE format(
                       'ALTER TABLE pois.attachable_table ADD COLUMN %I %s',
                       col.column_name,
                       col.data_type
                   );
               END IF;
           END IF;
       END LOOP;
   END $$;
   
   -- Step 3. Create temporary indexes (very important for performance)
   CREATE INDEX IF NOT EXISTS idx_attachable_dsc ON pois.attachable_table ("NOT_A_TAG:_formatted_dsc_estabelecimento");
   CREATE INDEX IF NOT EXISTS idx_attachable_null_filter ON pois.attachable_table ("NOT_A_TAG:_applied_replacements") WHERE "NOT_A_TAG:_applied_replacements" IS NULL;
   CREATE INDEX IF NOT EXISTS idx_source_dsc ON pois.dsc_estabelecimento_manual_tagging_simplified_unwrapped_normali ("DSC_ESTABELECIMENTO");
   
   -- Step 4. Build dynamic update statement
   DO $$
   DECLARE
       set_clause TEXT;
   BEGIN
       SELECT string_agg(
           format('%I = src.%I', column_name, column_name),
           ', '
       )
       INTO set_clause
       FROM information_schema.columns
       WHERE table_schema = 'pois'
         AND table_name = 'dsc_estabelecimento_manual_tagging_simplified_unwrapped_normali'
         AND column_name NOT IN ('DSC_ESTABELECIMENTO');
       EXECUTE format($sql$
           UPDATE pois.attachable_table tgt
           SET %s
           FROM pois.dsc_estabelecimento_manual_tagging_simplified_unwrapped_normali src
           WHERE
               tgt."NOT_A_TAG:_applied_replacements" IS NULL
               AND (
                   tgt."DSC_ESTABELECIMENTO" = src."DSC_ESTABELECIMENTO"
                   OR upper(unaccent(tgt."NOT_A_TAG:_formatted_dsc_estabelecimento")) = src."DSC_ESTABELECIMENTO"
               );
       $sql$, set_clause);
   END $$;
   
   -- Step 5. Drop temporary indexes
   DROP INDEX IF EXISTS pois.idx_attachable_dsc;
   DROP INDEX IF EXISTS pois.idx_attachable_null_filter;
   DROP INDEX IF EXISTS pois.idx_source_dsc;

-- Import tags from table pois.dsc_estabelecimento_manual_tagging_simplified_unwrapped_normali : END --



-- Prepare pois.attachable_table to be processed faster, process it by terminal, and remove temporary data : BEGIN --
   
   -- Create extensions
   CREATE EXTENSION IF NOT EXISTS pg_trgm;
   CREATE EXTENSION IF NOT EXISTS unaccent;
   
   -- Create temporary columns
   ALTER TABLE pois.attachable_table
   ADD COLUMN IF NOT EXISTS "NOT_A_TAG:_TMP_unaccent_upper_formatted_dsc_estabelecimento" TEXT,
   ADD COLUMN IF NOT EXISTS "NOT_A_TAG:_TMP_lst_unaccent_upper_formatted_dsc_estabelecimento" TEXT[];
   
   -- Create temporary index for the formatted field dsc_estabelecimento
   CREATE INDEX IF NOT EXISTS idx_formatted_dsc_estabelecimento_trgm ON pois.attachable_table USING GIN ("NOT_A_TAG:_formatted_dsc_estabelecimento" gin_trgm_ops);
   
   -- Update table to avoid recomputing functions - It runs in about 3 minutes
   UPDATE pois.attachable_table
   SET 
     "NOT_A_TAG:_TMP_unaccent_upper_formatted_dsc_estabelecimento" = unaccent(upper("NOT_A_TAG:_formatted_dsc_estabelecimento")),
     "NOT_A_TAG:_TMP_lst_unaccent_upper_formatted_dsc_estabelecimento" = string_to_array(unaccent(upper("NOT_A_TAG:_formatted_dsc_estabelecimento")), ' ');
   
   -- Create temporary indexes
   CREATE INDEX IF NOT EXISTS idx_tmp_lst_tokens_gin ON pois.attachable_table USING GIN ("NOT_A_TAG:_TMP_lst_unaccent_upper_formatted_dsc_estabelecimento");
   CREATE INDEX idx_tmp_text_trgm ON pois.attachable_table USING GIN ("NOT_A_TAG:_TMP_unaccent_upper_formatted_dsc_estabelecimento" gin_trgm_ops);
   
   -- Analyze table
   ANALYZE pois.attachable_table;
   
   -- CALL A PROCEDURE THAT RUNS ALL UPDATES INSIDE ANOTHER file : BEGIN
     -- The script extract_updates_statement_from_top10ktable.py built the draft version of populate_pois_table_fields.sql.
     -- Then the generated files was minutiously tested, corrected and adapted to extract and populate POIs with the best possible tags.
     -- File location: /src/sql/populate_pois_table_fields.sql
     -- On terminal run: psql -U postgres -d ibge_censo2022_addr_coord -1 -f populate_pois_table_fields.sql
     DO $$
     BEGIN
         RAISE EXCEPTION '
              ==================================================================================================
              =====                                                                                        =====
              =====    MANUAL STEP REQUIRED                                                                =====
              =====                                                                                        =====
              =====    Run this BEFORE continuing:                                                         =====
              =====                                                                                        =====
              =====    psql -U postgres -d ibge_censo2022_addr_coord -1 -f populate_pois_table_fields.sql  =====
              =====                                                                                        =====
              =====    Note: It takes about 26 hours to run                                                =====
              =====                                                                                        =====
              ==================================================================================================
         ';
     END $$;
   -- CALL A PROCEDURE THAT RUNS ALL UPDATES INSIDE ANOTHER file : END
   
   -- Drop temporary columns
   ALTER TABLE pois.attachable_table
   DROP COLUMN IF EXISTS "NOT_A_TAG:_TMP_unaccent_upper_formatted_dsc_estabelecimento",
   DROP COLUMN IF EXISTS "NOT_A_TAG:_TMP_lst_unaccent_upper_formatted_dsc_estabelecimento";
   
   -- Drop temporary indexes
   DROP INDEX IF EXISTS idx_formatted_dsc_estabelecimento_trgm;
   DROP INDEX IF EXISTS idx_tmp_lst_tokens_gin;
   DROP INDEX IF EXISTS idx_tmp_text_trgm;
   
   -- Analyze generated table after massive updates that populated it
   ANALYZE pois.attachable_table;

-- Prepare pois.attachable_table to be processed faster, process it by terminal, and remove temporary data : END --


-- It is time to polish POIs tags cleaning up their tags.
     DO $$
     BEGIN
         RAISE EXCEPTION '
              ==================================================================================================
              =====                                                                                        =====
              =====    GO TO THE NEXT SQL FILE AND RUN IT STEP BY STEP                                     =====
              =====                                                                                        =====
              =====    Run this BEFORE continuing:                                                         =====
              =====                                                                                        =====
              =====    /src/py/cleaning_after_populating_pois_table_fields.sql                             =====
              =====                                                                                        =====
              ==================================================================================================
         ';
     END $$;

-- Unwrap POIs Attachable Table into their respective individual POIs
  -- NOTE: renamed dsc_estabelecimento_equivalence > attachable_table_unwrapped
  -- It runs in 12 minutes
DROP TABLE IF EXISTS pois.attachable_table_unwrapped;
CREATE TABLE pois.attachable_table_unwrapped AS
SELECT dtc."id",
       pat.*
FROM public.dados_tipos_corrigidos AS dtc
LEFT JOIN pois.attachable_table AS pat
  ON dtc."DSC_ESTABELECIMENTO" = pat."DSC_ESTABELECIMENTO";

-- Unwrap POIs Attachable Table not cleared into their respective individual POIs
  -- It runs in 12 minutes
DROP TABLE IF EXISTS pois.attachable_table_not_cleared_unwrapped;
CREATE TABLE pois.attachable_table_not_cleared_unwrapped AS
SELECT dtc."id",
       tnc.*
FROM public.dados_tipos_corrigidos AS dtc
LEFT JOIN pois.attachable_table_not_cleared AS tnc
  ON dtc."DSC_ESTABELECIMENTO" = tnc."DSC_ESTABELECIMENTO";


-- Next step: /src/sql/?.sql
