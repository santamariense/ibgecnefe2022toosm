
/*
■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■

PROCESSING TABLE FOR LOGRADOUROS
                     '''''''''''
■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■
*/




/* ------------------------------------------
NOTE: This step requires that converter was already executed for the whole country
Instruction on converters/README.md
-------------------------------------------*/

-- Include unformatted logradouro (street or place name) into osm.cnefe_addr_street_or_place_to_be_corrected table
DROP TABLE IF EXISTS osm.cnefe_addr_street_or_place_to_be_corrected_temp;
CREATE TABLE osm.cnefe_addr_street_or_place_to_be_corrected_temp AS        -- It runs in 10 minutes
WITH formatted_data AS (
    -- DISTINCT ON ensures we get exactly ONE row per logradouro + municipality combo
    SELECT DISTINCT ON (
        CONCAT_WS(' ', NULLIF(TRIM(ffa."nom_tipo_seglogr"), ''), NULLIF(TRIM(ffa."nom_titulo_seglogr"), ''), NULLIF(TRIM(ffa."nom_seglogr"), '')),
        dtc."COD_MUNICIPIO"
    )
        CONCAT_WS(' ', 
            NULLIF(TRIM(dtc."NOM_TIPO_SEGLOGR"), ''), 
            NULLIF(TRIM(dtc."NOM_TITULO_SEGLOGR"), ''), 
            NULLIF(TRIM(dtc."NOM_SEGLOGR"), '')
        ) AS unformatted_logradouro,
        CONCAT_WS(' ', 
            NULLIF(TRIM(ffa."nom_tipo_seglogr"), ''), 
            NULLIF(TRIM(ffa."nom_titulo_seglogr"), ''), 
            NULLIF(TRIM(ffa."nom_seglogr"), '')
        ) AS formatted_logradouro,
        dtc."COD_MUNICIPIO"
    FROM public.dados_tipos_corrigidos dtc
    LEFT JOIN formatted_text.all_fields ffa ON ffa.id = dtc.id
    ORDER BY 
        CONCAT_WS(' ', NULLIF(TRIM(ffa."nom_tipo_seglogr"), ''), NULLIF(TRIM(ffa."nom_titulo_seglogr"), ''), NULLIF(TRIM(ffa."nom_seglogr"), '')),
        dtc."COD_MUNICIPIO",
        dtc.id -- Keeps the first occurrence based on ID
)
SELECT 
    orig.*,
    fd.unformatted_logradouro
FROM osm.cnefe_addr_street_or_place_to_be_corrected orig
LEFT JOIN formatted_data fd 
    ON orig.name = fd.formatted_logradouro
   AND orig.cod_setor::INTEGER = fd."COD_MUNICIPIO";
-- Overwrite original table
DROP TABLE IF EXISTS osm.cnefe_addr_street_or_place_to_be_corrected;
CREATE TABLE osm.cnefe_addr_street_or_place_to_be_corrected AS
SELECT * FROM osm.cnefe_addr_street_or_place_to_be_corrected_temp;
-- Drop temporary table
DROP TABLE IF EXISTS osm.cnefe_addr_street_or_place_to_be_corrected_temp;


---------------------------------------------------------------------------------------------------------------------
--   Update osm.unmatching_ibge_highways_names_on_osm with osm.cnefe_addr_street_or_place_to_be_corrected -- BEGIN --
---------------------------------------------------------------------------------------------------------------------

      -- NOTE: It is highly recomended to run this thread just once for perfomance, step by step to avoid overloading RAM.
      --       In case of you need to run it again, restore osm.unmatching_ibge_highways_names_on_osm from backup.
   
   /*
   -----------------------------------
   -- PIPELINE DOCUMENTATION: BEGIN --
   -----------------------------------
   
      DESCRIPTION:
        It synchronizes incoming clean IBGE CNEFE address points with the master 
        highway discrepancy table (`osm.unmatching_ibge_highways_names_on_osm`).
      
      DATASET BASELINE (As of June 13, 2026):
        - Master target size: ~2,462,397 rows.
        - Projection System: SIRGAS 2000 / Brazil Polyconic (SRID 5880).
        - Spatial Matching Tolerance: 200 meters.
      
      PIPELINE ARCHITECTURE (SET THEORY DISJOINT APPROACH):
        The script establishes three completely mutually exclusive subsets of data 
        before performing a final destructive swap and union reconstruction:
        
        [Set A: Intersection] ∩ [Set B: CNEFE Only] ∩ [Set C: Master Only]
      
      STAGED EXECUTION BREAKDOWN:
      
        1. PREPARATION PHASE
           - Provides a clear workflow mechanism to safely backup and roll back the 
             ~2.4M row master dataset using temporary suffix naming conventions.
           - Dynamically injects missing metadata and correction schema columns 
             onto the master table safely via `IF NOT EXISTS` syntax.
      
        2. STEP 1: SPATIAL INTERSECTION (Set A - Updates)
           - Globally pairs incoming CNEFE rows with master records sharing an exact 
             name match within a 200-meter radius boundary.
           - Uses `DISTINCT ON` and an ascending `ST_Distance` order fallback to 
             guarantee a single point only maps to its absolute closest master target.
      
        3. STEP 2: UNIQUE SOURCE ELEMENTS (Set B - Inserts)
           - Isolates incoming CNEFE entries that yielded zero spatial intersection match.
           - Calculates a global ID baseline via `MAX(id)` and uses `ROW_NUMBER()` 
             to generate unique, non-colliding serial primary keys sequentially.
      
        4. STEP 3: PRESERVED MASTER RECORD BASELINE (Set C - Untouched)
           - Pulls out every pre-existing master record that did not cross paths with 
             the incoming updates staging table.
           - Performance Note: Uses a highly optimized `LEFT JOIN ... WHERE NULL` 
             anti-join pattern instead of `NOT IN`. Hardcodes structural type-casting 
             (`NULL::BIGINT`, `NULL::TEXT`) to completely bypass slow catalog scans.
           - Temporarily generates a Primary Key Index to optimize sorting overhead.
      
        5. STEP 4: CONSOLIDATION & SWAP
           - Drops the legacy production master reference table entirely.
           - Rebuilds it cleanly using a fast `UNION ALL` execution across all three 
             uncompromised physical staging partitions (Parts A, B, and C).
      
        6. STEP 5 & 6: BALANCE MATRIX VALIDATION & CLEANUP
           - Evaluates a perfect mathematical proof equation matrix: 
             Total Incoming = Updated Staging + Inserted Staging.
           - Drops workspace staging structures instantly upon structural confirmation.
   
   -----------------------------------
   -- PIPELINE DOCUMENTATION: END --
   -----------------------------------
   */


   -- Prepare data for processing : BEGIN --
   
      -- backup osm.unmatching_ibge_highways_names_on_osm
      /* -- Run them carefully
         --DROP TABLE IF EXISTS osm.unmatching_ibge_highways_names_on_osm_bckp20260517;
         CREATE TABLE osm.unmatching_ibge_highways_names_on_osm_bckp20260517 AS 
         SELECT *
         FROM osm.unmatching_ibge_highways_names_on_osm; -- 2462397 rows in Jun 13, 2026
         
            -- recover osm.unmatching_ibge_highways_names_on_osm
            DROP TABLE IF EXISTS osm.unmatching_ibge_highways_names_on_osm;
            CREATE TABLE osm.unmatching_ibge_highways_names_on_osm AS 
            SELECT *
            FROM osm.unmatching_ibge_highways_names_on_osm_bckp20260517;
      */
      
      -- Create fields if they don't exist yet
      ALTER TABLE osm.unmatching_ibge_highways_names_on_osm
          ADD COLUMN IF NOT EXISTS edited BOOLEAN DEFAULT FALSE,
          ADD COLUMN IF NOT EXISTS cod_setor TEXT,
          ADD COLUMN IF NOT EXISTS name_from_addr TEXT,
          ADD COLUMN IF NOT EXISTS source_file TEXT,
          ADD COLUMN IF NOT EXISTS possible_names TEXT,
          ADD COLUMN IF NOT EXISTS same_logname_in_suburb TEXT,
          ADD COLUMN IF NOT EXISTS name_from_addr_corrected TEXT,
          ADD COLUMN IF NOT EXISTS name_corrected TEXT;
   
   -- Prepare data for processing : END


-- Create indexes to speed up processing : BEGIN --

   -- Spatial indexes using the transformed geometry expression
   CREATE INDEX IF NOT EXISTS idx_cnefe_geom_5880 
   ON osm.cnefe_addr_street_or_place_to_be_corrected USING gist (ST_Transform(geom, 5880));
   
   CREATE INDEX IF NOT EXISTS idx_ibge_geom_5880 
   ON osm.unmatching_ibge_highways_names_on_osm USING gist (ST_Transform(geom, 5880));
   
   -- Text indexes for the string matching
   CREATE INDEX IF NOT EXISTS idx_cnefe_name 
   ON osm.cnefe_addr_street_or_place_to_be_corrected (name);
   
   CREATE INDEX IF NOT EXISTS idx_ibge_name 
   ON osm.unmatching_ibge_highways_names_on_osm (name);

-- Create indexes to speed up processing : END   --


-- Step 1: Find matching rows across the entire dataset (Intersection)
DROP TABLE IF EXISTS osm.tmp_step1_matched_updates;
CREATE TABLE osm.tmp_step1_matched_updates AS -- It runs in 1 minute
SELECT DISTINCT ON (n.id)
    c.id AS "id",
    split_part(n.name, ' ', 1) AS first_word,
    n.name,
    'neighbourhood'::TEXT AS place,
    'wood'::TEXT AS "natural",
    n.geom,
    FALSE AS edited,
    n.cod_setor,
    n.name_from_addr,
    n.source_file,
    n.possible_names,
    n.same_logname_in_suburb,
    n.item_count,
    n.unformatted_logradouro,
    n.id AS cnefe_id -- Keep this helper column to vastly accelerate Step 2
FROM osm.cnefe_addr_street_or_place_to_be_corrected n
JOIN osm.unmatching_ibge_highways_names_on_osm c
    ON n.name = c.name
   AND ST_DWithin(ST_Transform(n.geom, 5880), ST_Transform(c.geom, 5880), 200)   -- PostGIS will now use the functional GiST indexes
ORDER BY
    n.id,
    ST_Distance(ST_Transform(n.geom, 5880), ST_Transform(c.geom, 5880));

-- Create a quick index on our helper column to make Step 2 instantaneous
CREATE INDEX idx_tmp_step1_cnefe_id ON osm.tmp_step1_matched_updates(cnefe_id);


-- Step 2: Extract rows unique to CNEFE (Inserts) | Optimized: just look at what Step 1 DIDN'T catch.
DROP TABLE IF EXISTS osm.tmp_step2_new_inserts;
CREATE TABLE osm.tmp_step2_new_inserts AS
WITH max_id AS (
    SELECT COALESCE(MAX(id), 0) AS val FROM osm.unmatching_ibge_highways_names_on_osm
),
unmatched_cnefe AS (
    SELECT n.*
    FROM osm.cnefe_addr_street_or_place_to_be_corrected n
    LEFT JOIN osm.tmp_step1_matched_updates m ON n.id = m.cnefe_id
    WHERE m.cnefe_id IS NULL -- Pretty fast!
)
SELECT 
    (SELECT val FROM max_id) + ROW_NUMBER() OVER () AS id,
    split_part(u.name, ' ', 1) AS first_word,
    u.name,
    'neighbourhood'::TEXT AS place,
    'wood'::TEXT AS "natural",
    u.geom,
    FALSE AS edited,
    u.cod_setor,
    u.name_from_addr,
    u.source_file,
    u.possible_names,
    u.same_logname_in_suburb,
    u.item_count,
    u.unformatted_logradouro
FROM unmatched_cnefe u;


-- Step 3: Extract rows unique to the master table that were untouched
DROP TABLE IF EXISTS osm.tmp_step3_untouched_current;
CREATE TABLE osm.tmp_step3_untouched_current AS 
SELECT 
    c.id, 
    c.first_word, 
    c.name, 
    c.place, 
    c."natural", 
    c.geom, 
    FALSE AS edited,
    c.cod_setor, 
    c.name_from_addr, 
    c.source_file, 
    c.possible_names, 
    c.same_logname_in_suburb,
    NULL::BIGINT AS item_count,
    NULL::TEXT AS unformatted_logradouro
FROM osm.unmatching_ibge_highways_names_on_osm c
LEFT JOIN osm.tmp_step1_matched_updates m 
    ON c.id = m.id
WHERE m.id IS NULL;

-- Create primary key index
ALTER TABLE osm.tmp_step3_untouched_current ADD PRIMARY KEY (id);


-- Step 4: Rebuild master table from consolidated sets
DROP TABLE IF EXISTS osm.unmatching_ibge_highways_names_on_osm;
CREATE TABLE osm.unmatching_ibge_highways_names_on_osm AS
  SELECT id, first_word, name, place, "natural", geom, edited, cod_setor, name_from_addr, source_file, possible_names, same_logname_in_suburb, item_count, unformatted_logradouro
  FROM osm.tmp_step1_matched_updates
  UNION ALL
  SELECT id, first_word, name, place, "natural", geom, edited, cod_setor, name_from_addr, source_file, possible_names, same_logname_in_suburb, item_count, unformatted_logradouro
  FROM osm.tmp_step2_new_inserts
  UNION ALL
  SELECT id, first_word, name, place, "natural", geom, edited, cod_setor, name_from_addr, source_file, possible_names, same_logname_in_suburb, item_count, unformatted_logradouro
  FROM osm.tmp_step3_untouched_current;

-- Re-index the master table after rebuilding it so the next scripts don't lag
CREATE INDEX IF NOT EXISTS idx_final_ibge_geom_5880 
ON osm.unmatching_ibge_highways_names_on_osm USING gist (ST_Transform(geom, 5880));


-- Step 5: Metrics (Unchanged, but will run much faster)
SELECT 
    (SELECT COUNT(*) FROM osm.cnefe_addr_street_or_place_to_be_corrected) AS total_incoming_cnefe,
    (SELECT COUNT(*) FROM osm.tmp_step1_matched_updates) AS updated_count,
    (SELECT COUNT(*) FROM osm.tmp_step2_new_inserts) AS inserted_count,
    ((SELECT COUNT(*) FROM osm.tmp_step1_matched_updates) + (SELECT COUNT(*) FROM osm.tmp_step2_new_inserts) = (SELECT COUNT(*) FROM osm.cnefe_addr_street_or_place_to_be_corrected)) AS math_is_perfect,
    (SELECT COUNT(*) FROM osm.unmatching_ibge_highways_names_on_osm) AS new_total_master_rows;

-- Step 6: Cleanup -- Tables
DROP TABLE IF EXISTS osm.tmp_step1_matched_updates;
DROP TABLE IF EXISTS osm.tmp_step2_new_inserts;
DROP TABLE IF EXISTS osm.tmp_step3_untouched_current;

-- Step 7: Cleanup -- Indexes
DROP INDEX IF EXISTS osm.idx_cnefe_geom_5880;
DROP INDEX IF EXISTS osm.idx_ibge_geom_5880;
DROP INDEX IF EXISTS osm.idx_cnefe_name;
DROP INDEX IF EXISTS osm.idx_ibge_name;
-- DROP INDEX IF EXISTS osm.idx_final_ibge_geom_5880;


---------------------------------------------------------------------------------------------------------------------
--   Update osm.unmatching_ibge_highways_names_on_osm with osm.cnefe_addr_street_or_place_to_be_corrected -- END   --
---------------------------------------------------------------------------------------------------------------------

--               --               --               --          --             --             --

-----------------------------------------------------------------------------------------------------
--   Update osm.unmatching_ibge_highways_names_on_osm with its version in THE WEBSERVER -- BEGIN   --
-----------------------------------------------------------------------------------------------------

ALTER TABLE webserver.unmatching_ibge_highways_names_on_osm 
  ADD COLUMN IF NOT EXISTS cod_setor text,
  ADD COLUMN IF NOT EXISTS name_from_addr text,
  ADD COLUMN IF NOT EXISTS source_file text,
  ADD COLUMN IF NOT EXISTS possible_names text,
  ADD COLUMN IF NOT EXISTS same_logname_in_suburb text,
  ADD COLUMN IF NOT EXISTS item_count bigint,
  ADD COLUMN IF NOT EXISTS unformatted_logradouro text;

UPDATE osm.unmatching_ibge_highways_names_on_osm AS local_table
SET edited = remote_table.edited
FROM webserver.unmatching_ibge_highways_names_on_osm AS remote_table
WHERE remote_table.edited = TRUE
  AND local_table.name = remote_table.name
  AND ST_Intersects(local_table.geom, remote_table.geom);



-----------------------------------------------------------------------------------------------------
--   Update osm.unmatching_ibge_highways_names_on_osm with its version in THE WEBSERVER -- END     --
-----------------------------------------------------------------------------------------------------




/*
■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■

PROCESSING TABLE FOR SUBURBS
                     '''''''
■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■
*/


-- Include unformatted suburb into osm.cnefe_addr_suburb_to_be_corrected_temp table
DROP TABLE IF EXISTS osm.cnefe_addr_suburb_to_be_corrected_temp;
CREATE TABLE osm.cnefe_addr_suburb_to_be_corrected_temp AS         -- It runs in 10 minutes
WITH formatted_data AS (
    -- DISTINCT ON ensures we get exactly ONE row per suburb + municipality combo
    SELECT DISTINCT ON (
        ffa.dsc_localidade,
        dtc."COD_MUNICIPIO"
    )
        ffa.dsc_localidade AS formatted_suburb,
        dtc."DSC_LOCALIDADE" AS unformatted_suburb, 
        dtc."COD_MUNICIPIO"
    FROM public.dados_tipos_corrigidos dtc
    LEFT JOIN formatted_text.all_fields ffa ON ffa.id = dtc.id
    WHERE ffa.dsc_localidade IS NOT NULL  -- Filter out nulls early
    ORDER BY 
        ffa.dsc_localidade,
        dtc."COD_MUNICIPIO",
        dtc.id -- Keeps the first occurrence based on ID
)
SELECT 
    orig.*,
    fd.unformatted_suburb
FROM osm.cnefe_addr_suburb_to_be_corrected orig
LEFT JOIN formatted_data fd 
    ON orig.name = fd.formatted_suburb
   AND orig.cod_setor::INTEGER = fd."COD_MUNICIPIO";
-- Overwrite original table
DROP TABLE IF EXISTS osm.cnefe_addr_suburb_to_be_corrected;
CREATE TABLE osm.cnefe_addr_suburb_to_be_corrected AS
SELECT * FROM osm.cnefe_addr_suburb_to_be_corrected_temp;
-- Drop temporary table
DROP TABLE IF EXISTS osm.cnefe_addr_suburb_to_be_corrected_temp;


---------------------------------------------------------------------------------------------------------------------
--   Update osm.missing_places_on_osm with osm.cnefe_addr_suburb_to_be_corrected -- BEGIN --
---------------------------------------------------------------------------------------------------------------------

     -- NOTE: It is highly recommended to run this thread just once for performance, step by step to avoid overloading RAM.
     --       In case you need to run it again, restore osm.missing_places_on_osm from backup.
     --       The whole segment takes 1 minute to run
   
   /*
   -----------------------------------
   -- PIPELINE DOCUMENTATION: BEGIN --
   -----------------------------------
   
      DESCRIPTION:
        It synchronizes incoming clean IBGE CNEFE suburb address points with the master 
        missing places table (`osm.missing_places_on_osm`).
      
      DATASET BASELINE (As of June 14, 2026):
        - Projection System: SIRGAS 2000 / Brazil Polyconic (SRID 5880).
        - Spatial Matching Tolerance: 200 meters.
      
      PIPELINE ARCHITECTURE (SET THEORY DISJOINT APPROACH):
        The script establishes three completely mutually exclusive subsets of data 
        before performing a final destructive swap and union reconstruction:
        
        [Set A: Intersection] ∩ [Set B: CNEFE Only] ∩ [Set C: Master Only]
   
   -----------------------------------
   -- PIPELINE DOCUMENTATION: END --
   -----------------------------------
   */


   -- Prepare data for processing : BEGIN --
   
      -- backup osm.missing_places_on_osm
      /* -- Run them carefully
         DROP TABLE IF EXISTS osm.missing_places_on_osm_bckp20260614;
         CREATE TABLE osm.missing_places_on_osm_bckp20260614 AS  -- As in Jun 14, 2026: There are 438064 rows
         SELECT *
         FROM osm.missing_places_on_osm;
         
            -- recover osm.missing_places_on_osm
            DROP TABLE IF EXISTS osm.missing_places_on_osm;
            CREATE TABLE osm.missing_places_on_osm AS 
            SELECT *
            FROM osm.missing_places_on_osm_bckp20260614;
      */
      
      -- Create fields if they don't exist yet on master table
      ALTER TABLE osm.missing_places_on_osm
          ADD COLUMN IF NOT EXISTS edited BOOLEAN DEFAULT FALSE,
          ADD COLUMN IF NOT EXISTS cod_setor TEXT,
          ADD COLUMN IF NOT EXISTS possible_names TEXT,
          ADD COLUMN IF NOT EXISTS item_count BIGINT,
          ADD COLUMN IF NOT EXISTS unformatted_suburb CHARACTER VARYING(60);
   
   -- Prepare data for processing : END

   -- Step 1: Find matching rows across the entire dataset (Intersection)
   DROP TABLE IF EXISTS osm.tmp_step1_matched_updates;
   CREATE TABLE osm.tmp_step1_matched_updates AS
   SELECT DISTINCT ON (n.id)
       c.id AS "id",
       n.name,
       --'suburb'::TEXT AS place,
       'wood'::TEXT AS "natural",
       n.geom,
       FALSE AS edited,
       n.cod_setor,
       n.possible_names,
       n.item_count,
       n.unformatted_suburb
   FROM osm.cnefe_addr_suburb_to_be_corrected n
   JOIN osm.missing_places_on_osm c
       ON n.name = c.name
      AND ST_DWithin(ST_Transform(n.geom, 5880), ST_Transform(c.geom, 5880), 200)
   ORDER BY
       n.id,
       ST_Distance(ST_Transform(n.geom, 5880), ST_Transform(c.geom, 5880));
   
   -- Step 2: Extract rows unique to CNEFE that require new entries (Inserts)
   DROP TABLE IF EXISTS osm.tmp_step2_new_inserts;
   CREATE TABLE osm.tmp_step2_new_inserts AS
   WITH max_id AS (
       SELECT COALESCE(MAX(id), 0) AS val FROM osm.missing_places_on_osm
   ),
   unmatched_cnefe AS (
       SELECT n.*
       FROM osm.cnefe_addr_suburb_to_be_corrected n
       WHERE n.id NOT IN (
           SELECT n2.id 
           FROM osm.cnefe_addr_suburb_to_be_corrected n2
           JOIN osm.missing_places_on_osm c2
               ON n2.name = c2.name
              AND ST_DWithin(ST_Transform(n2.geom, 5880), ST_Transform(c2.geom, 5880), 200)
       )
   )
   SELECT 
       (SELECT val FROM max_id) + ROW_NUMBER() OVER () AS id,
       u.name,
       --'suburb'::TEXT AS place,
       'wood'::TEXT AS "natural",
       u.geom,
       FALSE AS edited,
       u.cod_setor,
       u.possible_names,
       u.item_count,
       u.unformatted_suburb
   FROM unmatched_cnefe u;
   
   -- Step 3: Extract rows unique to the master table that were untouched (Preserved Baseline)
   DROP TABLE IF EXISTS osm.tmp_step3_untouched_current;
   CREATE TABLE osm.tmp_step3_untouched_current AS 
   SELECT 
       c.id, 
       c.name, 
       --c.place, 
       c."natural", 
       c.geom, 
       FALSE AS edited,
       c.cod_setor, 
       c.possible_names,
       -- Hardcode these as NULL with explicit types to avoid system catalog scans
       NULL::BIGINT AS item_count,
       NULL::CHARACTER VARYING(60) AS unformatted_suburb
   FROM osm.missing_places_on_osm c
   LEFT JOIN osm.tmp_step1_matched_updates m 
       ON c.id = m.id
   WHERE m.id IS NULL;
   
   -- Create a primary key index on the temporary table to speed up Step 4
   ALTER TABLE osm.tmp_step3_untouched_current ADD PRIMARY KEY (id);
   
   -- Step 4: Rebuild master table from consolidated sets
   DROP TABLE IF EXISTS osm.missing_places_on_osm;
   CREATE TABLE osm.missing_places_on_osm AS
      -- Part A: Updated matching rows
      SELECT id, "name", "natural", geom, edited, cod_setor, possible_names, item_count, unformatted_suburb
      FROM osm.tmp_step1_matched_updates
      UNION ALL
      -- Part B: Brand new insertions
      SELECT id, "name", "natural", geom, edited, cod_setor, possible_names, item_count, unformatted_suburb
      FROM osm.tmp_step2_new_inserts
      UNION ALL
      -- Part C: Existing records that remained untouched
      SELECT id, "name", "natural", geom, edited, cod_setor, possible_names, item_count, unformatted_suburb
      FROM osm.tmp_step3_untouched_current;
   
   
   -- Step 5: Analyze final table metrics to ensure zero structural loss or inflation
   SELECT 
       (SELECT COUNT(*) FROM osm.cnefe_addr_suburb_to_be_corrected) AS total_incoming_cnefe,
       (SELECT COUNT(*) FROM osm.tmp_step1_matched_updates) AS updated_count,
       (SELECT COUNT(*) FROM osm.tmp_step2_new_inserts) AS inserted_count,
       ((SELECT COUNT(*) FROM osm.tmp_step1_matched_updates) + (SELECT COUNT(*) FROM osm.tmp_step2_new_inserts) = (SELECT COUNT(*) FROM osm.cnefe_addr_suburb_to_be_corrected)) AS math_is_perfect,
       (SELECT COUNT(*) FROM osm.missing_places_on_osm) AS new_total_master_rows;
   
   -- Step 6: Clear workspace artifacts if math looks consistent
   DROP TABLE IF EXISTS osm.tmp_step1_matched_updates;
   DROP TABLE IF EXISTS osm.tmp_step2_new_inserts;
   DROP TABLE IF EXISTS osm.tmp_step3_untouched_current;

   -- Determine whether they are neighbourhood (in urban areas) or hamlet (outta them)

      -- Add the "place" column to the table as text
      ALTER TABLE osm.missing_places_on_osm ADD COLUMN "place" text;
      
      -- Update the column based on the spatial relationship
      UPDATE osm.missing_places_on_osm AS m -- It runs in 1 minute
      SET "place" = CASE 
          WHEN EXISTS (
              SELECT 1 
              FROM ibge.urban_areas AS u 
              WHERE ST_Intersects(m.geom, u.geom)
          ) THEN 'neighbourhood'
          ELSE 'hamlet'
      END
      WHERE item_count IS NOT NULL; -- Where there are addresses attached to them

CREATE TABLE osm.tempplaces AS SELECT id, place FROM osm.missing_places_on_osm;

---------------------------------------------------------------------------------------------------------------------
--   Update osm.missing_places_on_osm with osm.cnefe_addr_suburb_to_be_corrected -- END   --
---------------------------------------------------------------------------------------------------------------------


-----------------------------------------------------------
--   webserver.cnefe_files_mapped Documentation -- BEGIN --
-----------------------------------------------------------

-- Keep original table before applying logradouros and suburbs normalizers
   --DROP TABLE IF EXISTS webserver.cnefe_files_mapped_not_normalized;
   CREATE TABLE webserver.cnefe_files_mapped_not_normalized AS 
   SELECT * FROM webserver.cnefe_files_mapped;


/*

-- NOTE: This table was created by converters

Table structure:

"id"	"bigint"		"NO"	"nextval('webserver.cnefe_files_mapped_id_seq'::regclass)"
"cod_setor"	"text"		"YES"	
"file_name"	"text"		"YES"	
"grouped_into"	"text"		"YES"	
"source_type"	"text"		"YES"	
"item_count"	"integer"		"YES"	
"geom"	"USER-DEFINED"		"YES"	

WHERE

id - unique identifier of a set of addresses
cod_setor - municipality
file_name - the file nome in the folder, whose name follows 2 possible patterns:
   - <municipality>_<suburb>_<set_id><street_name>_<number_of_nodes>_<matchaddrstreet_OR_unmatchaddrstreet>, i.e., saopaulo_aclimacao_0001ruatopazio_00135nodes_matchaddrstreet
     - *addrstreet or addrplace
   - <suburb>, that contains the set of _matchaddrstreet in the same suburb
grouped_into - grouped into bairro/localidade
source_type - Choose import mode:
   - "grouped_by_logradouro" : Addresses grouped by logradouro*
   - "grouped_by_suburb" : Addresses grouped by suburb (with addr:street=* or addr:place=* that matches with OSM data) + logradouros that does not match
- item_count - the number of addresses/POIs in that logradouro or in that suburb | It can be used as a threshold to prioritize most populated suburbs
    ... to be imported first. It is very impressive the number of suburbs with 1 address/POI only (40% - 1M)
geom - it is the are covered by the cloud that set of addresses

* - Logradouro is a feature that is used in addresses as a reference for a set o house numbers, i.e., streets, highways, hamlets, etc.

==== Sample Statistics before manual correction of logradouros and suburbs: ===

6,215,434 - Total number of rows
3,573,825   - grouped_by_logradouro
1,020,259     - '%\_matchaddrstreet' ESCAPE '\';
1,908,145     - '%\_unmatchaddrstreet' ESCAPE '\';
    7,407     - '%\_matchaddrplace' ESCAPE '\';
  637,678     - '%\_unmatchaddrplace' ESCAPE '\';
3,573,825   - grouped_by_suburb
1,908,145     -- '%\_unmatchaddrstreet' ESCAPE '\'; -- NOTE:: _ is considered a wildcard and it needs to be escaped
  637,678     -- '%\_unmatchaddrplace' ESCAPE '\';
   95,786     -- NOT LIKE '%matchaddr%' (addresses that match by suburb)
        0     -- '%\_matchaddr%' ESCAPE '\'; -- NOTE: The ones that matches were grouped into suburbs

1,083,286   -- item_count =  1
  313,435   -- item_count =  2
  164,570   -- item_count =  3
  110,631   -- item_count =  4
   83,500   -- item_count =  5
   68,006   -- item_count =  6
   56,799   -- item_count =  7
   49,641   -- item_count =  8
   43,402   -- item_count =  9
   39,299   -- item_count = 10
   34,706    -- item_count = 11
   31,820    -- item_count = 12
   28,548    -- item_count = 13
   26,373    -- item_count = 14
   24,317    -- item_count = 15
         (...)
      152    -- item_count > 10000 ( the user will have to upload imported addresses in more than 1 changeset )

-- HOW TO UPDATE IT: 
   -- It is updated automatically. When a municipality is processed in converters, the codes drop all rows of that municipality and create new rows.

*/


-----------------------------------------------------------
--   webserver.cnefe_files_mapped Documentation -- END   --
-----------------------------------------------------------





/*
■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■

PROCESSING TABLE FOR FACES JUST FOR VIEWING
                     ''''''''''''''''''''''
■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■■
*/

DROP TABLE IF EXISTS public.faces_log_names;
CREATE TABLE public.faces_log_names AS -- It  runs in 3 minutes
SELECT cd_setor,
       CONCAT_WS(' ', NULLIF(flo.nm_tip_log, ''), NULLIF(flo.nm_tit_log, ''), NULLIF(flo.nm_log, '')) AS original_name,
       CONCAT_WS(' ', NULLIF(ftf.nm_tip_log, ''), NULLIF(ftf.nm_tit_log, ''), NULLIF(ftf.nm_log, '')) AS normalized_name,
       ST_QuantizeCoordinates(ST_ReducePrecision(flo.geom, 0.0000001),7) AS geom -- limit decimal to 7 digits (OSM limit)
FROM public.faces_de_logradouros flo
LEFT JOIN formatted_text.all_faces_fields ftf ON ftf.id = flo.id
WHERE flo.nm_log IS NOT NULL
ORDER BY cd_setor ASC;

-- After uploading to the server, drop it to release disk space
DROP TABLE IF EXISTS public.faces_log_names;

