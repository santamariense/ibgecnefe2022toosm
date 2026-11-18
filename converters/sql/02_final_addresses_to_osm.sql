-- Final addresses | Sample: São Paulo (the largest city in Brazil) takes 12 min to be processed
DROP TABLE IF EXISTS final_addresses_files.final_addresses_to_osm_{{COD_SETOR}};
CREATE TABLE IF NOT EXISTS final_addresses_files.final_addresses_to_osm_{{COD_SETOR}} AS
WITH -- Ranked the original point that is the closest to the position it was moved to
filtered_ids AS (
    SELECT id,
           "COD_MUNICIPIO"
    FROM public.dados_tipos_corrigidos
    WHERE "NV_GEO_COORD" < 4 -- Coords Quality
      AND "COD_SETOR" LIKE '{{COD_SETOR}}%'  -- Municipality of São Paulo : 3550308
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
-- Fields from final_addresses.final_addresses_plus_extra_fields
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
      -- rkd."geometry_grouped" AS geom,
      ROUND(ST_X("geometry_grouped"::geometry)::numeric, 7) AS lon,
      ROUND(ST_Y("geometry_grouped"::geometry)::numeric, 7) AS lat,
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



-- Procedure to spray points in the same position randomly until 3 meters around it : BEGIN --

   -- Step 1: Wrap the update in a transaction block for safety
   BEGIN;
   
   -- Step 2: Use a CTE-based UPDATE to apply random jitter directly to numeric lon/lat columns
   WITH base_data AS (
       -- Capture the physical row identifier (ctid) and construct the temporary geometry from numeric lon and lat
       SELECT 
           ctid AS row_id,
           ST_SetSRID(ST_MakePoint("lon"::double precision, "lat"::double precision), 4326) AS geom
       FROM final_addresses_files.final_addresses_to_osm_{{COD_SETOR}}
   ),
   geometry_counts AS (
       -- Count how many rows share the exact same geographic position based on the original coordinates
       SELECT 
           row_id,
           geom,
           COUNT(*) OVER (PARTITION BY ST_AsText(geom)) AS exact_match_count
       FROM base_data
   ),
   jittered_geometries AS (
       -- Apply random jitter within a 3-meter radius using EPSG:5880 if duplicates exist
       SELECT 
           gc.row_id,
           CASE 
               WHEN gc.geom IS NOT NULL AND gc.exact_match_count > 1 THEN
                   ST_Transform(
                       ST_Translate(
                           ST_Transform(gc.geom, 5880), -- Project to metric system (Brazil Polyconic)
                           (3 * SQRT(RANDOM())) * COS(RANDOM() * 2 * PI()), -- X offset in meters
                           (3 * SQRT(RANDOM())) * SIN(RANDOM() * 2 * PI())  -- Y offset in meters
                       ),
                       4326 -- Reproject back to WGS 84
                   )
               ELSE 
                   gc.geom -- Keep original geometry if the point is unique
           END AS geom_final
       FROM geometry_counts gc
   )
   -- Step 3: Update the numeric lat and lon columns directly, casting coordinates back to numeric type
   UPDATE final_addresses_files.final_addresses_to_osm_{{COD_SETOR}} t
   SET 
       "lat" = ST_Y(jg.geom_final)::numeric,
       "lon" = ST_X(jg.geom_final)::numeric
   FROM base_data bd
   JOIN jittered_geometries jg ON jg.row_id = bd.row_id
   WHERE t.ctid = bd.row_id
     AND jg.geom_final IS NOT NULL;
   
   -- Step 4: Commit the transaction if everything looks good
   -- (Run ROLLBACK; instead if you want to abort)
   COMMIT;

-- Procedure to spray points in the same position randomly until 3 meters around it : END    --
