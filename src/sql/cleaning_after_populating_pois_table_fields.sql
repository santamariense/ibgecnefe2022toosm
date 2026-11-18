
-- Create backup before the following updates
--DROP TABLE IF EXISTS pois.attachable_table_not_cleared;
CREATE TABLE IF NOT EXISTS pois.attachable_table_not_cleared AS
SELECT * FROM pois.attachable_table;



-- Recover table pois.attachable_table to a state before the applied cleaning
--DROP TABLE IF EXISTS pois.attachable_table CASCADE;
--CREATE TABLE IF NOT EXISTS pois.attachable_table AS
--SELECT * FROM pois.attachable_table_not_cleared;




-- Create missing columns if they do not exist yet
ALTER TABLE pois.attachable_table ADD COLUMN IF NOT EXISTS "NOT_A_TAG:_before_priority_selection:_amenity" text;
ALTER TABLE pois.attachable_table ADD COLUMN IF NOT EXISTS "NOT_A_TAG:_before_priority_selection:_club" text;
ALTER TABLE pois.attachable_table ADD COLUMN IF NOT EXISTS "NOT_A_TAG:_before_priority_selection:_craft" text;
ALTER TABLE pois.attachable_table ADD COLUMN IF NOT EXISTS "NOT_A_TAG:_before_priority_selection:_healthcare" text;
ALTER TABLE pois.attachable_table ADD COLUMN IF NOT EXISTS "NOT_A_TAG:_before_priority_selection:_landuse" text;
ALTER TABLE pois.attachable_table ADD COLUMN IF NOT EXISTS "NOT_A_TAG:_before_priority_selection:_leisure" text;
ALTER TABLE pois.attachable_table ADD COLUMN IF NOT EXISTS "NOT_A_TAG:_before_priority_selection:_man_made" text;
ALTER TABLE pois.attachable_table ADD COLUMN IF NOT EXISTS "NOT_A_TAG:_before_priority_selection:_natural" text;
ALTER TABLE pois.attachable_table ADD COLUMN IF NOT EXISTS "NOT_A_TAG:_before_priority_selection:_office" text;
ALTER TABLE pois.attachable_table ADD COLUMN IF NOT EXISTS "NOT_A_TAG:_before_priority_selection:_place" text;
ALTER TABLE pois.attachable_table ADD COLUMN IF NOT EXISTS "NOT_A_TAG:_before_priority_selection:_power" text;
ALTER TABLE pois.attachable_table ADD COLUMN IF NOT EXISTS "NOT_A_TAG:_before_priority_selection:_shop" text;
ALTER TABLE pois.attachable_table ADD COLUMN IF NOT EXISTS "NOT_A_TAG:_before_priority_selection:_tourism" text;







--------------------------------------------------------------------------------------------------------------------
-- Applied manual replacements to multi-valued entries, prioritizing the most frequently occurring values : BEGIN --
--------------------------------------------------------------------------------------------------------------------

-- Resolves multi-valued * fields (semicolon-separated) by selecting a single value based on a predefined priority hierarchy. 
-- For each affected row, the original value is preserved in "NOT_A_TAG:_before_priority_selection:_*", 
-- and the * column is replaced with the highest-priority match found in the list (using deterministic ordering via WITH ORDINALITY).

-- #RULE: [amenity_priority_selection]
UPDATE pois.attachable_table t
SET "NOT_A_TAG:_before_priority_selection:_amenity" = amenity,
    amenity = (
        SELECT p.val
        FROM unnest(ARRAY[
           'bicycle_parking', 'parking', 'research_institute', 'security_booth', 'taxi', 'towing', 'townhall', 'studio', 
           'waste_transfer_station', 'recycling', 'reception', 'prison', 'post_office', 'veterinary', 'veterinary_pharmacy',
           'pharmacy', 'monastery', 'luggage_locker', 'love_hotel', 'dressing_room', 'conference_centre', 'cinema', 
           'theatre', 'casino', 'car_detail', 'car_rental', 'car_wash', 'dormitory', 'canteen', 'kitchen', 'bus_station',
           'stripclub', 'brothel', 'toilets', 'animal_shelter', 'fire_station', 'police', 'weighbridge', 'animal_breeding',
           'concert_hall', 'nightclub', 'library', 'social_facility', 'arts_centre', 'fountain', 'community_centre',
           'nursing_home', 'place_of_mourning', 'funeral_hall', 'mortuary', 'place_of_worship', 'doctors', 'hospital',
           'clinic', 'dentist', 'fuel', 'vehicle_inspection', 'kindergarten', 'dojo', 'animal_training', 'training', 
           'music_school', 'prep_school', 'language_school', 'dancing_school', 'driving_school', 'marketplace', 'school', 
           'bank', 'courthouse', 'events_venue', 'lounge', 'stage', 'food_court', 'restaurant', 'gambling', 'ice_cream', 
           'kiosk', 'fast_food', 'baking_oven', 'vending_machine', 'internet_cafe', 'cafe', 'pub', 'bar', 'bbq', 
           'university', 'college', 'loading_dock', 'telephone', 'shelter'
        ]) WITH ORDINALITY AS p(val, ord)
        WHERE p.val = ANY(string_to_array(t.amenity, ';'))
        ORDER BY p.ord
        LIMIT 1
    ),
    "NOT_A_TAG:_applied_replacements" = CASE
        WHEN "NOT_A_TAG:_applied_replacements" IS NULL 
            THEN '[amenity_priority_selection]'
        WHEN NOT('[amenity_priority_selection]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')))
            THEN "NOT_A_TAG:_applied_replacements" || ';[amenity_priority_selection]'
        ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT DISTINCT amenity AS old_amenity, ( SELECT p.val FROM unnest(ARRAY[ 'bicycle_parking', 'parking', 'research_institute', 'security_booth', 'taxi', 'towing', 'townhall', 'studio', 'waste_transfer_station', 'recycling', 'reception', 'prison', 'post_office', 'veterinary', 'veterinary_pharmacy', 'pharmacy', 'monastery', 'luggage_locker', 'love_hotel', 'dressing_room', 'conference_centre', 'cinema', 'theatre', 'casino', 'car_detail', 'car_rental', 'car_wash', 'dormitory', 'canteen', 'kitchen', 'bus_station', 'stripclub', 'brothel', 'toilets', 'animal_shelter', 'fire_station', 'police', 'weighbridge', 'animal_breeding', 'concert_hall', 'nightclub', 'library', 'social_facility', 'arts_centre', 'fountain', 'community_centre', 'nursing_home', 'place_of_mourning', 'funeral_hall', 'mortuary', 'place_of_worship', 'doctors', 'hospital', 'clinic', 'dentist', 'fuel', 'vehicle_inspection', 'kindergarten', 'dojo', 'animal_training', 'training', 'music_school', 'prep_school', 'language_school', 'dancing_school', 'driving_school', 'marketplace', 'school', 'bank', 'courthouse', 'events_venue', 'lounge', 'stage', 'food_court', 'restaurant', 'gambling', 'ice_cream', 'kiosk', 'fast_food', 'baking_oven', 'vending_machine', 'internet_cafe', 'cafe', 'pub', 'bar', 'bbq', 'university', 'college', 'loading_dock', 'telephone', 'shelter' ]) WITH ORDINALITY AS p(val, ord) WHERE p.val = ANY(string_to_array(t.amenity, ';')) ORDER BY p.ord LIMIT 1 ) AS new_amenity FROM pois.attachable_table t
WHERE amenity LIKE '%;%'
AND EXISTS (
    SELECT 1
    FROM unnest(ARRAY[
       'bicycle_parking', 'parking', 'research_institute', 'security_booth', 'taxi', 'towing', 'townhall', 'studio', 
       'waste_transfer_station', 'recycling', 'reception', 'prison', 'post_office', 'veterinary', 'veterinary_pharmacy',
       'pharmacy', 'monastery', 'luggage_locker', 'love_hotel', 'dressing_room', 'conference_centre', 'cinema', 
       'theatre', 'casino', 'car_detail', 'car_rental', 'car_wash', 'dormitory', 'canteen', 'kitchen', 'bus_station',
       'stripclub', 'brothel', 'toilets', 'animal_shelter', 'fire_station', 'police', 'weighbridge', 'animal_breeding',
       'concert_hall', 'nightclub', 'library', 'social_facility', 'arts_centre', 'fountain', 'community_centre',
       'nursing_home', 'place_of_mourning', 'funeral_hall', 'mortuary', 'place_of_worship', 'doctors', 'hospital',
       'clinic', 'dentist', 'fuel', 'vehicle_inspection', 'kindergarten', 'dojo', 'animal_training', 'training', 
       'music_school', 'prep_school', 'language_school', 'dancing_school', 'driving_school', 'marketplace', 'school', 
       'bank', 'courthouse', 'events_venue', 'lounge', 'stage', 'food_court', 'restaurant', 'gambling', 'ice_cream', 
       'kiosk', 'fast_food', 'baking_oven', 'vending_machine', 'internet_cafe', 'cafe', 'pub', 'bar', 'bbq', 
       'university', 'college', 'loading_dock', 'telephone', 'shelter'
    ]) AS v
    WHERE v = ANY(string_to_array(t.amenity, ';'))
);



-- #RULE: [club_priority_selection]
UPDATE pois.attachable_table t
SET "NOT_A_TAG:_before_priority_selection:_club" = club,
    club = (
        SELECT p.val
        FROM unnest(ARRAY[
           'dance', 'freemasonry', 'social', 'sport', 'yes'
        ]) WITH ORDINALITY AS p(val, ord)
        WHERE p.val = ANY(string_to_array(t.club, ';'))
        ORDER BY p.ord
        LIMIT 1
    ),
    "NOT_A_TAG:_applied_replacements" = CASE
        WHEN "NOT_A_TAG:_applied_replacements" IS NULL 
            THEN '[club_priority_selection]'
        WHEN NOT('[club_priority_selection]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')))
            THEN "NOT_A_TAG:_applied_replacements" || ';[club_priority_selection]'
        ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT DISTINCT club AS old_club, ( SELECT p.val FROM unnest(ARRAY[ 'dance', 'freemasonry', 'social', 'sport', 'yes' ]) WITH ORDINALITY AS p(val, ord) WHERE p.val = ANY(string_to_array(t.club, ';')) ORDER BY p.ord LIMIT 1 ) AS new_club FROM pois.attachable_table t
WHERE club LIKE '%;%'
AND EXISTS (
    SELECT 1
    FROM unnest(ARRAY[
       'dance', 'freemasonry', 'social', 'sport', 'yes'
    ]) AS v
    WHERE v = ANY(string_to_array(t.club, ';'))
);



-- #RULE: [craft_priority_selection]
UPDATE pois.attachable_table t
SET "NOT_A_TAG:_before_priority_selection:_craft" = craft,
    craft = (
        SELECT p.val
        FROM unnest(ARRAY[
           'beekeeper', 'toolmaker', 'stonemason', 'saddler', 'photographer', 'blacksmith', 'industrial_mechanic', 'fence_maker', 'boat_repair', 'brewery', 'winery', 'distillery', 'cheesemaker', 'water_well_drilling', 'jeweller', 'goldsmith', 'dyeing', 'watchmaker', 'knifemaker', 'furniture', 'key_cutter', 'shoemaker', 'leather', 'advertisement', 'printer', 'signmaker', 'dental_technician', 'laboratory', 'plumber', 'plasterer', 'joiner', 'carpenter', 'gardener', 'builder', 'sawmill', 'hvac', 'turner', 'handyman', 'welder', 'metal_construction', 'electronics_repair', 'electrician', 'repair', 'handicraft', 'embroidery', 'dressmaker', 'tailor', 'upholsterer', 'car_painter', 'atelier', 'painter', 'oil_press', 'mechanical', 'yes'
        ]) WITH ORDINALITY AS p(val, ord)
        WHERE p.val = ANY(string_to_array(t.craft, ';'))
        ORDER BY p.ord
        LIMIT 1
    ),
    "NOT_A_TAG:_applied_replacements" = CASE
        WHEN "NOT_A_TAG:_applied_replacements" IS NULL 
            THEN '[craft_priority_selection]'
        WHEN NOT('[craft_priority_selection]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')))
            THEN "NOT_A_TAG:_applied_replacements" || ';[craft_priority_selection]'
        ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT DISTINCT craft AS old_craft, ( SELECT p.val FROM unnest(ARRAY[ 'beekeeper', 'toolmaker', 'stonemason', 'saddler', 'photographer', 'blacksmith', 'industrial_mechanic', 'fence_maker', 'boat_repair', 'brewery', 'winery', 'distillery', 'cheesemaker', 'water_well_drilling', 'jeweller', 'goldsmith', 'dyeing', 'watchmaker', 'knifemaker', 'furniture', 'key_cutter', 'shoemaker', 'leather', 'advertisement', 'printer', 'signmaker', 'dental_technician', 'laboratory', 'plumber', 'plasterer', 'joiner', 'carpenter', 'gardener', 'builder', 'sawmill', 'hvac', 'turner', 'handyman', 'welder', 'metal_construction', 'electronics_repair', 'electrician', 'repair', 'handicraft', 'embroidery', 'dressmaker', 'tailor', 'upholsterer', 'car_painter', 'atelier', 'painter', 'oil_press', 'mechanical', 'yes' ]) WITH ORDINALITY AS p(val, ord) WHERE p.val = ANY(string_to_array(t.craft, ';')) ORDER BY p.ord LIMIT 1 ) AS new_craft FROM pois.attachable_table t
WHERE craft LIKE '%;%'
AND EXISTS (
    SELECT 1
    FROM unnest(ARRAY[
       'beekeeper', 'toolmaker', 'stonemason', 'saddler', 'photographer', 'blacksmith', 'industrial_mechanic', 'fence_maker', 'boat_repair', 'brewery', 'winery', 'distillery', 'cheesemaker', 'water_well_drilling', 'jeweller', 'goldsmith', 'dyeing', 'watchmaker', 'knifemaker', 'furniture', 'key_cutter', 'shoemaker', 'leather', 'advertisement', 'printer', 'signmaker', 'dental_technician', 'laboratory', 'plumber', 'plasterer', 'joiner', 'carpenter', 'gardener', 'builder', 'sawmill', 'hvac', 'turner', 'handyman', 'welder', 'metal_construction', 'electronics_repair', 'electrician', 'repair', 'handicraft', 'embroidery', 'dressmaker', 'tailor', 'upholsterer', 'car_painter', 'atelier', 'painter', 'oil_press', 'mechanical', 'yes'
    ]) AS v
    WHERE v = ANY(string_to_array(t.craft, ';'))
);


-- #RULE: [healthcare_priority_selection]
UPDATE pois.attachable_table t
SET "NOT_A_TAG:_before_priority_selection:_healthcare" = healthcare,
    healthcare = (
        SELECT p.val
        FROM unnest(ARRAY[
           'hospital', 'clinic', 'speech_therapist', 'specialist', 'rehabilitation', 'psychotherapist', 'physiotherapist', 'podiatrist', 'podology', 'optometrist', 'doctor', 'dentist', 'diagnostic', 'counselling', 'community_health_worker', 'laboratory', 'occupational', 'alternative', 'pharmacy', 'yes'
        ]) WITH ORDINALITY AS p(val, ord)
        WHERE p.val = ANY(string_to_array(t.healthcare, ';'))
        ORDER BY p.ord
        LIMIT 1
    ),
    "NOT_A_TAG:_applied_replacements" = CASE
        WHEN "NOT_A_TAG:_applied_replacements" IS NULL 
            THEN '[healthcare_priority_selection]'
        WHEN NOT('[healthcare_priority_selection]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')))
            THEN "NOT_A_TAG:_applied_replacements" || ';[healthcare_priority_selection]'
        ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT DISTINCT healthcare AS old_healthcare, ( SELECT p.val FROM unnest(ARRAY[ 'hospital', 'clinic', 'speech_therapist', 'specialist', 'rehabilitation', 'psychotherapist', 'physiotherapist', 'podiatrist', 'podology', 'optometrist', 'doctor', 'dentist', 'diagnostic', 'counselling', 'community_health_worker', 'laboratory', 'occupational', 'alternative', 'pharmacy', 'yes' ]) WITH ORDINALITY AS p(val, ord) WHERE p.val = ANY(string_to_array(t.healthcare, ';')) ORDER BY p.ord LIMIT 1 ) AS new_healthcare FROM pois.attachable_table t
WHERE healthcare LIKE '%;%'
AND EXISTS (
    SELECT 1
    FROM unnest(ARRAY[
       'hospital', 'clinic', 'speech_therapist', 'specialist', 'rehabilitation', 'psychotherapist', 'physiotherapist', 'podiatrist', 'podology', 'optometrist', 'doctor', 'dentist', 'diagnostic', 'counselling', 'community_health_worker', 'laboratory', 'occupational', 'alternative', 'pharmacy', 'yes'
    ]) AS v
    WHERE v = ANY(string_to_array(t.healthcare, ';'))
);



-- #RULE: [landuse_priority_selection]
UPDATE pois.attachable_table t
SET "NOT_A_TAG:_before_priority_selection:_landuse" = landuse,
    landuse = (
        SELECT p.val
        FROM unnest(ARRAY[
           'construction', 'allotments', 'military', 'quarry', 'cemetery', 'industrial', 'landfill', 'recreation_ground', 'recycling', 'vineyard', 'animal_keeping', 'aquaculture', 'farmland', 'farmyard', 'grass', 'forest', 'meadow', 'depot', 'commercial', 'orchard', 'greenhouse_horticulture', 'plant_nursery', 'greenfield', 'garages'
        ]) WITH ORDINALITY AS p(val, ord)
        WHERE p.val = ANY(string_to_array(t.landuse, ';'))
        ORDER BY p.ord
        LIMIT 1
    ),
    "NOT_A_TAG:_applied_replacements" = CASE
        WHEN "NOT_A_TAG:_applied_replacements" IS NULL 
            THEN '[landuse_priority_selection]'
        WHEN NOT('[landuse_priority_selection]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')))
            THEN "NOT_A_TAG:_applied_replacements" || ';[landuse_priority_selection]'
        ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT DISTINCT landuse AS old_landuse, ( SELECT p.val FROM unnest(ARRAY[ 'construction', 'allotments', 'military', 'quarry', 'cemetery', 'industrial', 'landfill', 'recreation_ground', 'recycling', 'vineyard', 'animal_keeping', 'aquaculture', 'farmland', 'farmyard', 'grass', 'forest', 'meadow', 'depot', 'commercial', 'orchard', 'greenhouse_horticulture', 'plant_nursery', 'greenfield', 'garages' ]) WITH ORDINALITY AS p(val, ord) WHERE p.val = ANY(string_to_array(t.landuse, ';')) ORDER BY p.ord LIMIT 1 ) AS new_landuse FROM pois.attachable_table t
WHERE landuse LIKE '%;%'
AND EXISTS (
    SELECT 1
    FROM unnest(ARRAY[
       'construction', 'allotments', 'military', 'quarry', 'cemetery', 'industrial', 'landfill', 'recreation_ground', 'recycling', 'vineyard', 'animal_keeping', 'aquaculture', 'farmland', 'farmyard', 'grass', 'forest', 'meadow', 'depot', 'commercial', 'orchard', 'greenhouse_horticulture', 'plant_nursery', 'greenfield', 'garages'
    ]) AS v
    WHERE v = ANY(string_to_array(t.landuse, ';'))
);



-- #RULE: [leisure_priority_selection]
UPDATE pois.attachable_table t
SET "NOT_A_TAG:_before_priority_selection:_leisure" = leisure,
    leisure = (
        SELECT p.val
        FROM unnest(ARRAY[
           'nature_reserve', 'marina', 'adult_gaming_centre', 'amusement_arcade', 'bowling_alley', 'park', 'dance', 'fishing', 'resort', 'sports_centre', 'stadium', 'sports_hall', 'fitness_station', 'fitness_centre', 'pitch', 'garden', 'bandstand', 'sauna', 'water_park', 'bathing_place', 'swimming_pool', 'playground'
        ]) WITH ORDINALITY AS p(val, ord)
        WHERE p.val = ANY(string_to_array(t.leisure, ';'))
        ORDER BY p.ord
        LIMIT 1
    ),
    "NOT_A_TAG:_applied_replacements" = CASE
        WHEN "NOT_A_TAG:_applied_replacements" IS NULL 
            THEN '[leisure_priority_selection]'
        WHEN NOT('[leisure_priority_selection]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')))
            THEN "NOT_A_TAG:_applied_replacements" || ';[leisure_priority_selection]'
        ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT DISTINCT leisure AS old_leisure, ( SELECT p.val FROM unnest(ARRAY[ 'nature_reserve', 'marina', 'adult_gaming_centre', 'amusement_arcade', 'bowling_alley', 'park', 'dance', 'fishing', 'resort', 'sports_centre', 'stadium', 'sports_hall', 'fitness_station', 'fitness_centre', 'pitch', 'garden', 'bandstand', 'sauna', 'water_park', 'bathing_place', 'swimming_pool', 'playground' ]) WITH ORDINALITY AS p(val, ord) WHERE p.val = ANY(string_to_array(t.leisure, ';')) ORDER BY p.ord LIMIT 1 ) AS new_leisure FROM pois.attachable_table t
WHERE leisure LIKE '%;%'
AND EXISTS (
    SELECT 1
    FROM unnest(ARRAY[
       'nature_reserve', 'marina', 'adult_gaming_centre', 'amusement_arcade', 'bowling_alley', 'park', 'dance', 'fishing', 'resort', 'sports_centre', 'stadium', 'sports_hall', 'fitness_station', 'fitness_centre', 'pitch', 'garden', 'bandstand', 'sauna', 'water_park', 'bathing_place', 'swimming_pool', 'playground'
    ]) AS v
    WHERE v = ANY(string_to_array(t.leisure, ';'))
);



-- #RULE: [man_made_priority_selection]
UPDATE pois.attachable_table t
SET "NOT_A_TAG:_before_priority_selection:_man_made" = man_made,
    man_made = (
        SELECT p.val
        FROM unnest(ARRAY[
           'livestock_dip', 'beehive', 'cooling', 'desalination_plant', 'mill', 'kiln', 'grain_dryer', 'generator', 'silo', 'storage_tank', 'warehouse', 'quay', 'works', 'water_works', 'wastewater_plant', 'pumping_station', 'pump', 'communications_tower', 'telecommunication', 'tower', 'antenna', 'cistern', 'water_tower', 'water_well'
        ]) WITH ORDINALITY AS p(val, ord)
        WHERE p.val = ANY(string_to_array(t.man_made, ';'))
        ORDER BY p.ord
        LIMIT 1
    ),
    "NOT_A_TAG:_applied_replacements" = CASE
        WHEN "NOT_A_TAG:_applied_replacements" IS NULL 
            THEN '[man_made_priority_selection]'
        WHEN NOT('[man_made_priority_selection]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')))
            THEN "NOT_A_TAG:_applied_replacements" || ';[man_made_priority_selection]'
        ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT DISTINCT man_made AS old_man_made, ( SELECT p.val FROM unnest(ARRAY[ 'livestock_dip', 'beehive', 'cooling', 'desalination_plant', 'mill', 'kiln', 'grain_dryer', 'generator', 'silo', 'storage_tank', 'warehouse', 'quay', 'works', 'water_works', 'wastewater_plant', 'pumping_station', 'pump', 'communications_tower', 'telecommunication', 'tower', 'antenna', 'cistern', 'water_tower', 'water_well' ]) WITH ORDINALITY AS p(val, ord) WHERE p.val = ANY(string_to_array(t.man_made, ';')) ORDER BY p.ord LIMIT 1 ) AS new_man_made FROM pois.attachable_table t
WHERE man_made LIKE '%;%'
AND EXISTS (
    SELECT 1
    FROM unnest(ARRAY[
       'livestock_dip', 'beehive', 'cooling', 'desalination_plant', 'mill', 'kiln', 'grain_dryer', 'generator', 'silo', 'storage_tank', 'warehouse', 'quay', 'works', 'water_works', 'wastewater_plant', 'pumping_station', 'pump', 'communications_tower', 'telecommunication', 'tower', 'antenna', 'cistern', 'water_tower', 'water_well'
    ]) AS v
    WHERE v = ANY(string_to_array(t.man_made, ';'))
);




-- #RULE: [natural_priority_selection]
UPDATE pois.attachable_table t
SET "NOT_A_TAG:_before_priority_selection:_natural" = "natural",
    "natural" = (
        SELECT p.val
        FROM unnest(ARRAY[
           'cave_entrance', 'water', 'wetland', 'wood'
        ]) WITH ORDINALITY AS p(val, ord)
        WHERE p.val = ANY(string_to_array(t."natural", ';'))
        ORDER BY p.ord
        LIMIT 1
    ),
    "NOT_A_TAG:_applied_replacements" = CASE
        WHEN "NOT_A_TAG:_applied_replacements" IS NULL 
            THEN '[natural_priority_selection]'
        WHEN NOT('[natural_priority_selection]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')))
            THEN "NOT_A_TAG:_applied_replacements" || ';[natural_priority_selection]'
        ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT DISTINCT "natural" AS old_natural, ( SELECT p.val FROM unnest(ARRAY[ 'cave_entrance', 'water', 'wetland', 'wood' ]) WITH ORDINALITY AS p(val, ord) WHERE p.val = ANY(string_to_array(t."natural", ';')) ORDER BY p.ord LIMIT 1 ) AS new_natural FROM pois.attachable_table t
WHERE "natural" LIKE '%;%'
AND EXISTS (
    SELECT 1
    FROM unnest(ARRAY[
       'cave_entrance', 'water', 'wetland', 'wood'
    ]) AS v
    WHERE v = ANY(string_to_array(t."natural", ';'))
);





-- #RULE: [office_priority_selection]
UPDATE pois.attachable_table t
SET "NOT_A_TAG:_before_priority_selection:_office" = office,
    "office" = (
        SELECT p.val
        FROM unnest(ARRAY[
           'notary', 'religion', 'representation', 'research', 'sales', 'security', 'therapist', 'tutoring', 'emergency', 'coworking', 'broker', 'financial_advisor', 'financial', 'health_insurance', 'insurance', 'ngo', 'association', 'union', 'computer', 'community', 'archive', 'educational_institution', 'employment_agency', 'government', 'car_registration', 'cooperative', 'film_production', 'event_organizer', 'advertising_agency', 'call_centre', 'newspaper', 'publisher', 'agency', 'internet_provider', 'electrical', 'telecommunication', 'consulting', 'accountant', 'estate_agent', 'lawyer', 'design', 'courier', 'moving_company', 'logistics', 'transport', 'agriculture', 'contractor', 'construction_company', 'architect', 'engineer', 'geodesist', 'politician', 'political_party', 'water_utility', 'energy_supplier', 'it', 'service', 'company', 'private', 'yes'
        ]) WITH ORDINALITY AS p(val, ord)
        WHERE p.val = ANY(string_to_array(t."office", ';'))
        ORDER BY p.ord
        LIMIT 1
    ),
    "NOT_A_TAG:_applied_replacements" = CASE
        WHEN "NOT_A_TAG:_applied_replacements" IS NULL 
            THEN '[office_priority_selection]'
        WHEN NOT('[office_priority_selection]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')))
            THEN "NOT_A_TAG:_applied_replacements" || ';[office_priority_selection]'
        ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT DISTINCT "office" AS old_office, ( SELECT p.val FROM unnest(ARRAY[ 'notary', 'religion', 'representation', 'research', 'sales', 'security', 'therapist', 'tutoring', 'emergency', 'coworking', 'broker', 'financial_advisor', 'financial', 'health_insurance', 'insurance', 'ngo', 'association', 'union', 'computer', 'community', 'archive', 'educational_institution', 'employment_agency', 'government', 'car_registration', 'cooperative', 'film_production', 'event_organizer', 'advertising_agency', 'call_centre', 'newspaper', 'publisher', 'agency', 'internet_provider', 'electrical', 'telecommunication', 'consulting', 'accountant', 'estate_agent', 'lawyer', 'design', 'courier', 'moving_company', 'logistics', 'transport', 'agriculture', 'contractor', 'construction_company', 'architect', 'engineer', 'geodesist', 'politician', 'political_party', 'water_utility', 'energy_supplier', 'it', 'service', 'company', 'private', 'yes' ]) WITH ORDINALITY AS p(val, ord) WHERE p.val = ANY(string_to_array(t."office", ';')) ORDER BY p.ord LIMIT 1 ) AS new_office FROM pois.attachable_table t
WHERE "office" LIKE '%;%'
AND EXISTS (
    SELECT 1
    FROM unnest(ARRAY[
       'notary', 'religion', 'representation', 'research', 'sales', 'security', 'therapist', 'tutoring', 'emergency', 'coworking', 'broker', 'financial_advisor', 'financial', 'health_insurance', 'insurance', 'ngo', 'association', 'union', 'computer', 'community', 'archive', 'educational_institution', 'employment_agency', 'government', 'car_registration', 'cooperative', 'film_production', 'event_organizer', 'advertising_agency', 'call_centre', 'newspaper', 'publisher', 'agency', 'internet_provider', 'electrical', 'telecommunication', 'consulting', 'accountant', 'estate_agent', 'lawyer', 'design', 'courier', 'moving_company', 'logistics', 'transport', 'agriculture', 'contractor', 'construction_company', 'architect', 'engineer', 'geodesist', 'politician', 'political_party', 'water_utility', 'energy_supplier', 'it', 'service', 'company', 'private', 'yes'
    ]) AS v
    WHERE v = ANY(string_to_array(t."office", ';'))
);




-- #RULE: [place_priority_selection]
UPDATE pois.attachable_table t
SET "NOT_A_TAG:_before_priority_selection:_place" = place,
    "place" = (
        SELECT p.val
        FROM unnest(ARRAY[
           'plot', 'square', 'farm', 'hamlet', 'neighbourhood', 'islet'
        ]) WITH ORDINALITY AS p(val, ord)
        WHERE p.val = ANY(string_to_array(t."place", ';'))
        ORDER BY p.ord
        LIMIT 1
    ),
    "NOT_A_TAG:_applied_replacements" = CASE
        WHEN "NOT_A_TAG:_applied_replacements" IS NULL 
            THEN '[place_priority_selection]'
        WHEN NOT('[place_priority_selection]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')))
            THEN "NOT_A_TAG:_applied_replacements" || ';[place_priority_selection]'
        ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT DISTINCT "place" AS old_place, ( SELECT p.val FROM unnest(ARRAY[ 'plot', 'square', 'farm', 'hamlet', 'neighbourhood', 'islet' ]) WITH ORDINALITY AS p(val, ord) WHERE p.val = ANY(string_to_array(t."place", ';')) ORDER BY p.ord LIMIT 1 ) AS new_place FROM pois.attachable_table t
WHERE "place" LIKE '%;%'
AND EXISTS (
    SELECT 1
    FROM unnest(ARRAY[
       'plot', 'square', 'farm', 'hamlet', 'neighbourhood', 'islet'
    ]) AS v
    WHERE v = ANY(string_to_array(t."place", ';'))
);




-- #RULE: [power_priority_selection]
UPDATE pois.attachable_table t
SET "NOT_A_TAG:_before_priority_selection:_power" = "power",
    "power" = (
        SELECT p.val
        FROM unnest(ARRAY[
           'plant', 'substation', 'generator', 'tower'
        ]) WITH ORDINALITY AS p(val, ord)
        WHERE p.val = ANY(string_to_array(t."power", ';'))
        ORDER BY p.ord
        LIMIT 1
    ),
    "NOT_A_TAG:_applied_replacements" = CASE
        WHEN "NOT_A_TAG:_applied_replacements" IS NULL 
            THEN '[power_priority_selection]'
        WHEN NOT('[power_priority_selection]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')))
            THEN "NOT_A_TAG:_applied_replacements" || ';[power_priority_selection]'
        ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT DISTINCT "power" AS old_power, ( SELECT p.val FROM unnest(ARRAY[ 'plant', 'substation', 'generator', 'tower' ]) WITH ORDINALITY AS p(val, ord) WHERE p.val = ANY(string_to_array(t."power", ';')) ORDER BY p.ord LIMIT 1 ) AS new_power FROM pois.attachable_table t
WHERE "power" LIKE '%;%'
AND EXISTS (
    SELECT 1
    FROM unnest(ARRAY[
       'plant', 'substation', 'generator', 'tower'
    ]) AS v
    WHERE v = ANY(string_to_array(t."power", ';'))
);


-- #RULE: [shop_priority_selection]
UPDATE pois.attachable_table t
SET "NOT_A_TAG:_before_priority_selection:_shop" = shop,
    "shop" = (
        SELECT p.val
        FROM unnest(ARRAY[
           'trade', 'wholesale', 'mall', 'party', 'safety_equipment', 'metal', 'scrap', 'tiles', 'tool_hire', 'hardware', 
           'doityourself', 'paint', 'rental', 'ticket', 'travel_agency', 'glaziery', 'truck_repair', 'truck', 
           'motorcycle_repair', 'motorcycle_parts', 'motorcycle', 'bicycle', 'tractor', 'variety_store', 
           'department_store', 'mobile_phone', 'video_games', 'video', 'games', 'computer', 'medical_supply', 
           'supermarket', 'electronics_repair', 'photo', 'copyshop', 'repair', 'musical_instrument', 'electronics', 
           'electrical', 'convenience', 'grocery', 'books', 'newsagent', 'kiosk', 'stationery', 'factory', 'fabric', 
           'sewing', 'tailor', 'houseware', 'appliance', 'nutrition_supplements', 'health_food', 'herbalist', 'spices', 
           'pet_grooming', 'pet', 'deli', 'honey', 'dairy', 'eggs', 'cheese', 'butcher', 'greengrocer', 'coffee', 'bakery', 
           'food', 'confectionery', 'pastry', 'chemist', 'lottery', 'pest_control', 'bookmaker', 'cleaning_supplies', 
           'fortune_teller', 'cosmetics', 'perfumery', 'massage', 'chocolate', 'beauty', 'tattoo', 'laundry', 'hairdresser', 
           'leather', 'car_repair', 'car_parts', 'car', 'optician', 'tyres', 'clothes', 'jewelry', 'fashion_accessories', 
           'watches', 'bag', 'packaging', 'baby_goods', 'toys', 'sports', 'shoes', 'country_store', 'agrarian', 'religion', 
           'farm', 'beverages', 'alcohol', 'tobacco', 'wine', 'fishing', 'fish', 'seafood', 'erotic', 'funeral_directors', 
           'money_lender', 'gold_buyer', 'gas', 'water_filter', 'water', 'swimming_pool', 'telecommunication', 'energy', 
           'handicraft', 'craft', 'art', 'garden_centre', 'carpet', 'florist', 'gift', 'antiques', 'interior_decoration', 
           'charity', 'second_hand', 'bed', 'furniture', 'curtain', 'doors', 'general', 'livestock', 'animal', 'vacant', 'yes'
        ]) WITH ORDINALITY AS p(val, ord)
        WHERE p.val = ANY(string_to_array(t."shop", ';'))
        ORDER BY p.ord
        LIMIT 1
    ),
    "NOT_A_TAG:_applied_replacements" = CASE
        WHEN "NOT_A_TAG:_applied_replacements" IS NULL 
            THEN '[shop_priority_selection]'
        WHEN NOT('[shop_priority_selection]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')))
            THEN "NOT_A_TAG:_applied_replacements" || ';[shop_priority_selection]'
        ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT DISTINCT "shop" AS old_shop, ( SELECT p.val FROM unnest(ARRAY[ 'trade', 'wholesale', 'mall', 'party', 'safety_equipment', 'metal', 'scrap', 'tiles', 'tool_hire', 'hardware', 'doityourself', 'paint', 'rental', 'ticket', 'travel_agency', 'glaziery', 'truck_repair', 'truck', 'motorcycle_repair', 'motorcycle_parts', 'motorcycle', 'bicycle', 'tractor', 'variety_store', 'department_store', 'mobile_phone', 'video_games', 'video', 'games', 'computer', 'medical_supply', 'supermarket', 'electronics_repair', 'photo', 'copyshop', 'repair', 'musical_instrument', 'electronics', 'electrical', 'convenience', 'grocery', 'books', 'newsagent', 'kiosk', 'stationery', 'factory', 'fabric', 'sewing', 'tailor', 'houseware', 'appliance', 'nutrition_supplements', 'health_food', 'herbalist', 'spices', 'pet_grooming', 'pet', 'deli', 'honey', 'dairy', 'eggs', 'cheese', 'butcher', 'greengrocer', 'coffee', 'bakery', 'food', 'confectionery', 'pastry', 'chemist', 'lottery', 'pest_control', 'bookmaker', 'cleaning_supplies', 'fortune_teller', 'cosmetics', 'perfumery', 'massage', 'chocolate', 'beauty', 'tattoo', 'laundry', 'hairdresser', 'leather', 'car_repair', 'car_parts', 'car', 'optician', 'tyres', 'clothes', 'jewelry', 'fashion_accessories', 'watches', 'bag', 'packaging', 'baby_goods', 'toys', 'sports', 'shoes', 'country_store', 'agrarian', 'religion', 'farm', 'beverages', 'alcohol', 'tobacco', 'wine', 'fishing', 'fish', 'seafood', 'erotic', 'funeral_directors', 'money_lender', 'gold_buyer', 'gas', 'water_filter', 'water', 'swimming_pool', 'telecommunication', 'energy', 'handicraft', 'craft', 'art', 'garden_centre', 'carpet', 'florist', 'gift', 'antiques', 'interior_decoration', 'charity', 'second_hand', 'bed', 'furniture', 'curtain', 'doors', 'general', 'livestock', 'animal', 'vacant', 'yes' ]) WITH ORDINALITY AS p(val, ord) WHERE p.val = ANY(string_to_array(t."shop", ';')) ORDER BY p.ord LIMIT 1 ) AS new_shop FROM pois.attachable_table t
WHERE "shop" LIKE '%;%'
AND EXISTS (
    SELECT 1
    FROM unnest(ARRAY[
       'trade', 'wholesale', 'mall', 'party', 'safety_equipment', 'metal', 'scrap', 'tiles', 'tool_hire', 'hardware', 
       'doityourself', 'paint', 'rental', 'ticket', 'travel_agency', 'glaziery', 'truck_repair', 'truck', 
       'motorcycle_repair', 'motorcycle_parts', 'motorcycle', 'bicycle', 'tractor', 'variety_store', 
       'department_store', 'mobile_phone', 'video_games', 'video', 'games', 'computer', 'medical_supply', 
       'supermarket', 'electronics_repair', 'photo', 'copyshop', 'repair', 'musical_instrument', 'electronics', 
       'electrical', 'convenience', 'grocery', 'books', 'newsagent', 'kiosk', 'stationery', 'factory', 'fabric', 
       'sewing', 'tailor', 'houseware', 'appliance', 'nutrition_supplements', 'health_food', 'herbalist', 'spices', 
       'pet_grooming', 'pet', 'deli', 'honey', 'dairy', 'eggs', 'cheese', 'butcher', 'greengrocer', 'coffee', 'bakery', 
       'food', 'confectionery', 'pastry', 'chemist', 'lottery', 'pest_control', 'bookmaker', 'cleaning_supplies', 
       'fortune_teller', 'cosmetics', 'perfumery', 'massage', 'chocolate', 'beauty', 'tattoo', 'laundry', 'hairdresser', 
       'leather', 'car_repair', 'car_parts', 'car', 'optician', 'tyres', 'clothes', 'jewelry', 'fashion_accessories', 
       'watches', 'bag', 'packaging', 'baby_goods', 'toys', 'sports', 'shoes', 'country_store', 'agrarian', 'religion', 
       'farm', 'beverages', 'alcohol', 'tobacco', 'wine', 'fishing', 'fish', 'seafood', 'erotic', 'funeral_directors', 
       'money_lender', 'gold_buyer', 'gas', 'water_filter', 'water', 'swimming_pool', 'telecommunication', 'energy', 
       'handicraft', 'craft', 'art', 'garden_centre', 'carpet', 'florist', 'gift', 'antiques', 'interior_decoration', 
       'charity', 'second_hand', 'bed', 'furniture', 'curtain', 'doors', 'general', 'livestock', 'animal', 'vacant', 'yes'
    ]) AS v
    WHERE v = ANY(string_to_array(t."shop", ';'))
);


-- #RULE: [tourism_priority_selection]
UPDATE pois.attachable_table t
SET "NOT_A_TAG:_before_priority_selection:_tourism" = tourism,
    "tourism" = (
        SELECT p.val
        FROM unnest(ARRAY[
           'museum', 'information', 'attraction', 'camp_site', 'hotel', 'guest_house', 'chalet', 'apartment', 'hostel', 'yes'
        ]) WITH ORDINALITY AS p(val, ord)
        WHERE p.val = ANY(string_to_array(t."tourism", ';'))
        ORDER BY p.ord
        LIMIT 1
    ),
    "NOT_A_TAG:_applied_replacements" = CASE
        WHEN "NOT_A_TAG:_applied_replacements" IS NULL 
            THEN '[tourism_priority_selection]'
        WHEN NOT('[tourism_priority_selection]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')))
            THEN "NOT_A_TAG:_applied_replacements" || ';[tourism_priority_selection]'
        ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT DISTINCT "tourism" AS old_tourism, ( SELECT p.val FROM unnest(ARRAY[ 'museum', 'information', 'attraction', 'camp_site', 'hotel', 'guest_house', 'chalet', 'apartment', 'hostel', 'yes' ]) WITH ORDINALITY AS p(val, ord) WHERE p.val = ANY(string_to_array(t."tourism", ';')) ORDER BY p.ord LIMIT 1 ) AS new_tourism FROM pois.attachable_table t
WHERE "tourism" LIKE '%;%'
AND EXISTS (
    SELECT 1
    FROM unnest(ARRAY[
       'museum', 'information', 'attraction', 'camp_site', 'hotel', 'guest_house', 'chalet', 'apartment', 'hostel', 'yes'
    ]) AS v
    WHERE v = ANY(string_to_array(t."tourism", ';'))
);


   -- Adjust multivalued field that should only contain 1 value, and adjust multivalued field that contains duplicated values : BEGIN --

      -- # [fixed multivalued isced:level]
      UPDATE pois.attachable_table t
      SET
          "isced:level" = format_into_intervals(norm.normalized_array),
          "NOT_A_TAG:_applied_replacements" = CASE
              WHEN t."NOT_A_TAG:_applied_replacements" IS NULL 
                  THEN '[fixed multivalued isced:level]'
              WHEN NOT('[fixed multivalued isced:level]' = ANY(string_to_array(t."NOT_A_TAG:_applied_replacements", ';')))
                  THEN t."NOT_A_TAG:_applied_replacements" || ';[fixed multivalued isced:level]'
              ELSE t."NOT_A_TAG:_applied_replacements"
          END
      FROM pois.attachable_table t2,
           LATERAL (
              SELECT ARRAY(
                  SELECT x_txt
                  FROM (
                      SELECT DISTINCT x::text AS x_txt, x AS x_int
                      FROM (
                          SELECT unnest(
                              CASE
                                  WHEN part ~ '^\d+-\d+$' THEN
                                      ARRAY(
                                          SELECT generate_series(
                                              split_part(part, '-', 1)::int,
                                              split_part(part, '-', 2)::int
                                          )
                                      )
                                  WHEN part ~ '^\d+$' THEN ARRAY[part::int]
                                  ELSE ARRAY[]::int[]
                              END
                          ) AS x
                          FROM unnest(string_to_array(t2."isced:level", ';')) AS part
                      ) s
                  ) q
                  ORDER BY x_int
              ) AS normalized_array
           ) norm
      -- SELECT DISTINCT "isced:level" FROM pois.attachable_table -- (Keep this line for tests)
      WHERE t.ctid = t2.ctid
        AND t."isced:level" IS NOT NULL
        AND (
              FALSE
              OR t."isced:level" LIKE '%;%'
              OR t."isced:level" LIKE '%-%'
            );

      -- # [keep only barrier=toll_booth in barrier field]
      UPDATE pois.attachable_table
      SET barrier = NULL,
          "NOT_A_TAG:_applied_replacements" = CASE
           WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[keep only barrier=toll_booth in barrier field]'
           WHEN NOT ( '[keep only barrier=toll_booth in barrier field]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[keep only barrier=toll_booth in barrier field]'
          ELSE "NOT_A_TAG:_applied_replacements"
          END
      -- SELECT DISTINCT barrier FROM pois.attachable_table -- (Keep this line for tests)
      WHERE barrier <> 'toll_booth';

      -- # [clear multivalued denomination=*]
      UPDATE pois.attachable_table
      SET denomination = NULL,
          "NOT_A_TAG:_applied_replacements" = CASE
           WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[clear multivalued denomination=*]'
           WHEN NOT ( '[clear multivalued denomination=*]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[clear multivalued denomination=*]'
          ELSE "NOT_A_TAG:_applied_replacements"
          END
      -- SELECT DISTINCT denomination FROM pois.attachable_table -- (Keep this line for tests)
      WHERE denomination LIKE '%;%';

      -- # [remove military=training_area from military=*] :: training_area is just for areas
      UPDATE pois.attachable_table
      SET military = NULL,
          "NOT_A_TAG:_applied_replacements" = CASE
           WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[remove military=training_area from military=*]'
           WHEN NOT ( '[remove military=training_area from military=*]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[remove military=training_area from military=*]'
          ELSE "NOT_A_TAG:_applied_replacements"
          END
      -- SELECT DISTINCT military FROM pois.attachable_table -- (Keep this line for tests)
      WHERE military = 'training_area';

      -- # [clear multivalued religion=*]
      UPDATE pois.attachable_table
      SET religion = NULL,
          "NOT_A_TAG:_applied_replacements" = CASE
           WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[clear multivalued religion=*]'
           WHEN NOT ( '[clear multivalued religion=*]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[clear multivalued religion=*]'
          ELSE "NOT_A_TAG:_applied_replacements"
          END
      -- SELECT DISTINCT religion FROM pois.attachable_table -- (Keep this line for tests)
      WHERE religion LIKE '%;%';

      -- # [clear multivalued tractor:sales=*]
      UPDATE pois.attachable_table
      SET "tractor:sales" = NULL,
          "NOT_A_TAG:_applied_replacements" = CASE
           WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[clear multivalued tractor:sales=*]'
           WHEN NOT ( '[clear multivalued tractor:sales=*]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[clear multivalued tractor:sales=*]'
          ELSE "NOT_A_TAG:_applied_replacements"
          END
      -- SELECT DISTINCT "tractor:sales" FROM pois.attachable_table -- (Keep this line for tests)
      WHERE "tractor:sales" LIKE '%;%';

      -- DROP whole auxilary columns
      ALTER TABLE pois.attachable_table DROP COLUMN IF EXISTS "disused:building";
      ALTER TABLE pois.attachable_table DROP COLUMN IF EXISTS "disused:shop";
      ALTER TABLE pois.attachable_table DROP COLUMN IF EXISTS "farmyard";
      ALTER TABLE pois.attachable_table DROP COLUMN IF EXISTS "highway";
      ALTER TABLE pois.attachable_table DROP COLUMN IF EXISTS "livestock";
      ALTER TABLE pois.attachable_table DROP COLUMN IF EXISTS "waterway";

      -- repair valid values are just yes|only|only_sold|assisted_self_service|no , however shop=repair says the opposite: "Use repair=* to note what items can be repaired".

   -- Adjust multivalued field that should only contain 1 value, and adjust multivalued field that contains duplicated values : END   --

--------------------------------------------------------------------------------------------------------------------
-- Applied manual replacements to multi-valued entries, prioritizing the most frequently occurring values : END   --
--------------------------------------------------------------------------------------------------------------------


------------------------------
-- Create functions : BEGIN --
------------------------------

  -- Build main OSM tags
     DROP FUNCTION IF EXISTS pois.build_all_osm_tags;
     CREATE OR REPLACE FUNCTION pois.build_all_osm_tags(t pois.attachable_table)
     RETURNS TEXT
     LANGUAGE plpgsql AS
     $$
     DECLARE
         sql TEXT;
         result TEXT;
     BEGIN
         SELECT
             'SELECT string_agg(tag, ''    |    '') FROM (' ||
     
             string_agg(
                 format(
                     'SELECT CASE WHEN ($1).%I IS NOT NULL THEN %L || ''='' || ($1).%I END AS tag',
                     column_name,
                     column_name,
                     column_name
                 ),
                 ' UNION ALL '
             )
     
             || ') s WHERE tag IS NOT NULL'
     
         INTO sql
         FROM information_schema.columns
         WHERE table_schema = 'pois'
           AND table_name = 'attachable_table'
           AND column_name NOT LIKE 'NOT_A_TAG:%'
           AND column_name NOT IN ('DSC_ESTABELECIMENTO', 'name', 'description');
     
         EXECUTE sql INTO result USING t;
     
         RETURN result;
     END;
     $$;
  -- Test: 
  SELECT t.name, t.description, pois.build_all_osm_tags(t) FROM pois.attachable_table t LIMIT 10000;


  -- Count main OSM tags
     DROP FUNCTION IF EXISTS pois.count_main_osm_tags;
     CREATE OR REPLACE FUNCTION pois.count_main_osm_tags(t pois.attachable_table)
     RETURNS INTEGER
     LANGUAGE sql AS
     $$
     SELECT
         (CASE WHEN t.amenity    IS NOT NULL THEN 1 ELSE 0 END) +
         (CASE WHEN t.club       IS NOT NULL THEN 1 ELSE 0 END) +
         (CASE WHEN t.craft      IS NOT NULL THEN 1 ELSE 0 END) +
         (CASE WHEN t.healthcare IS NOT NULL THEN 1 ELSE 0 END) +
         (CASE WHEN t.landuse    IS NOT NULL THEN 1 ELSE 0 END) +
         (CASE WHEN t.leisure    IS NOT NULL THEN 1 ELSE 0 END) +
         (CASE WHEN t.man_made   IS NOT NULL THEN 1 ELSE 0 END) +
         (CASE WHEN t."natural"  IS NOT NULL THEN 1 ELSE 0 END) +
         (CASE WHEN t.office     IS NOT NULL THEN 1 ELSE 0 END) +
         (CASE WHEN t.place      IS NOT NULL THEN 1 ELSE 0 END) +
         (CASE WHEN t.power      IS NOT NULL THEN 1 ELSE 0 END) +
         (CASE WHEN t.shop       IS NOT NULL THEN 1 ELSE 0 END) +
         (CASE WHEN t.tourism    IS NOT NULL THEN 1 ELSE 0 END) +
         (CASE WHEN t.aeroway    IS NOT NULL THEN 1 ELSE 0 END);
     $$;
  -- Test: 
  SELECT t.name, t.description, pois.count_main_osm_tags(t) FROM pois.attachable_table t LIMIT 10000;


  -- Count main OSM tags (pois.build_all_osm_tags + )
     DROP PROCEDURE IF EXISTS pois.refresh_attachable_table_with_all_tags_and_occurrences;
     CREATE OR REPLACE PROCEDURE pois.refresh_attachable_table_with_all_tags_and_occurrences()
     LANGUAGE plpgsql
     AS $$
     DECLARE
         tags_expr TEXT;
         sql TEXT;
     BEGIN
     
         -- Ensure columns
         ALTER TABLE pois.attachable_table
         ADD COLUMN IF NOT EXISTS "NOT_A_TAG:_all_osm_tags" TEXT;
     
         ALTER TABLE pois.attachable_table
         ADD COLUMN IF NOT EXISTS "NOT_A_TAG:_count_not_null_main_tags" INTEGER;
     
         -- Build dynamic UNION ALL expression
         SELECT
             '(' ||
             'SELECT string_agg(tag, '' | '') FROM (' ||
     
             string_agg(
                 format(
                     'SELECT CASE WHEN t.%I IS NOT NULL THEN %L || ''='' || t.%I END AS tag',
                     column_name, column_name, column_name
                 ),
                 ' UNION ALL '
             )
     
             || ') s WHERE tag IS NOT NULL' ||
             ')'
         INTO tags_expr
         FROM information_schema.columns
         WHERE table_schema = 'pois'
           AND table_name = 'attachable_table'
           AND column_name NOT LIKE 'NOT_A_TAG:%'
           AND column_name NOT IN ('DSC_ESTABELECIMENTO','name','description');
     
         -- Build full UPDATE
         sql :=
         'UPDATE pois.attachable_table t SET ' ||
     
         '"NOT_A_TAG:_all_osm_tags" = ' || tags_expr || ', ' ||
     
         '"NOT_A_TAG:_count_not_null_main_tags" = (              ' ||
         ' (CASE WHEN amenity    IS NOT NULL THEN 1 ELSE 0 END) +' ||
         ' (CASE WHEN club       IS NOT NULL THEN 1 ELSE 0 END) +' ||
         ' (CASE WHEN craft      IS NOT NULL THEN 1 ELSE 0 END) +' ||
         ' (CASE WHEN healthcare IS NOT NULL THEN 1 ELSE 0 END) +' ||
         ' (CASE WHEN landuse    IS NOT NULL THEN 1 ELSE 0 END) +' ||
         ' (CASE WHEN leisure    IS NOT NULL THEN 1 ELSE 0 END) +' ||
         ' (CASE WHEN man_made   IS NOT NULL THEN 1 ELSE 0 END) +' ||
         ' (CASE WHEN "natural"  IS NOT NULL THEN 1 ELSE 0 END) +' ||
         ' (CASE WHEN office     IS NOT NULL THEN 1 ELSE 0 END) +' ||
         ' (CASE WHEN place      IS NOT NULL THEN 1 ELSE 0 END) +' ||
         ' (CASE WHEN power      IS NOT NULL THEN 1 ELSE 0 END) +' ||
         ' (CASE WHEN shop       IS NOT NULL THEN 1 ELSE 0 END) +' ||
         ' (CASE WHEN tourism    IS NOT NULL THEN 1 ELSE 0 END) +' ||
         ' (CASE WHEN aeroway    IS NOT NULL THEN 1 ELSE 0 END)  ' ||
         ')';
     
         -- Execute
         EXECUTE sql;
     
     END;
     $$;
  -- First refresh -- run it every time you need refreshed values in the fields "NOT_A_TAG:_all_osm_tags" OR "NOT_A_TAG:_count_not_null_main_tags": 
  CALL pois.refresh_attachable_table_with_all_tags_and_occurrences(); -- It runs in 6 minutes

------------------------------
-- Create functions : END   --
------------------------------

-- Ignore building=* by just renaming the whole column AND drop related tags building:*=*
ALTER TABLE pois.attachable_table RENAME COLUMN building TO "NOT_A_TAG:_before_priority_selection:_building";
ALTER TABLE pois.attachable_table DROP COLUMN IF EXISTS "building:levels";

-- If description=name, make description NULL
UPDATE pois.attachable_table
SET description = NULL,
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[description,name][1]'
     WHEN NOT ( '[description,name][1]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[description,name][1]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE description = "name";

-- name = NULL and description = NULL : BEGIN --

   -- NOTE: They need to be executed in order
   
   -- tabela10mil+ missing name=* and description=* -> description = "NOT_A_TAG:_formatted_dsc_estabelecimento"
   UPDATE pois.attachable_table
   SET "description" = "NOT_A_TAG:_formatted_dsc_estabelecimento",
       "NOT_A_TAG:_applied_replacements" = CASE
        WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '(tabela10mil+)[description,name](NULL)->description'
        WHEN NOT ( '(tabela10mil+)[description,name](NULL)->description' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';(tabela10mil+)[description,name](NULL)->description'
       ELSE "NOT_A_TAG:_applied_replacements"
       END
   -- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
   WHERE "NOT_A_TAG:_applied_replacements" LIKE '%tabela10mil+%'
     AND "description" IS NULL
     AND "name" IS NULL;

   -- noname=yes + name=NULL and description=NULL -> description = "NOT_A_TAG:_formatted_dsc_estabelecimento"
   UPDATE pois.attachable_table
   SET "description" = "NOT_A_TAG:_formatted_dsc_estabelecimento",
       "NOT_A_TAG:_applied_replacements" = CASE
        WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '(noname=yes)[description,name](NULL)->description+ignore_me'
        WHEN NOT ( '(noname=yes)[description,name](NULL)->description+ignore_me' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';(noname=yes)[description,name](NULL)->description+ignore_me'
       ELSE "NOT_A_TAG:_applied_replacements"
       END,
       "NOT_A_TAG:_ignore_me" = CASE
       WHEN "NOT_A_TAG:_ignore_me" IS NULL THEN TRUE
       ELSE "NOT_A_TAG:_ignore_me"
       END
   -- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
   WHERE noname = 'yes'
     AND "description" IS NULL
     AND "name" IS NULL;

   -- If description and name are NULL, name = "NOT_A_TAG:_formatted_dsc_estabelecimento"
   UPDATE pois.attachable_table
   SET "name" = "NOT_A_TAG:_formatted_dsc_estabelecimento",
       "NOT_A_TAG:_applied_replacements" = CASE
        WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[description,name](NULL)->name'
        WHEN NOT ( '[description,name](NULL)->name' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[description,name](NULL)->name'
       ELSE "NOT_A_TAG:_applied_replacements"
       END
   -- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
   WHERE description IS NULL
     AND "name" IS NULL
     AND noname IS NULL;
   
-- name = NULL and description = NULL : END   --

-- Accent name like "Pães" where shop=bakery
UPDATE pois.attachable_table
SET "name" = regexp_replace("name",'\mPAES\M','Pães','gi'),
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[Paes -> Pães where shop=bakery]'
     WHEN NOT ( '[Paes -> Pães where shop=bakery]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[Paes -> Pães where shop=bakery]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT "name", regexp_replace("name",'\mPAES\M','Pães','gi') FROM pois.attachable_table -- (Keep this line for tests)
WHERE shop = 'bakery'
  AND unaccent(upper("name")) ~ '\mPAES\M';

-- Correct "Fazendo" to "Fazenda" where place=farm
UPDATE pois.attachable_table
SET "name" = regexp_replace("name", '\mFAZENDO\M', 'Fazenda', 'gi'),
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[Fazendo -> Fazenda where place=farm]'
     WHEN NOT ( '[Fazendo -> Fazenda where place=farm]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[Fazendo -> Fazenda where place=farm]'
     ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT "name", regexp_replace("name", '\mFAZENDO\M', 'Fazenda', 'gi') FROM pois.attachable_table -- (Keep this line for tests)
WHERE place = 'farm'
  AND unaccent(upper("name")) ~ '\mFAZENDO\M';

-- Move landuse=industrial -> man_made=works (to make it fit in nodes/points))
UPDATE pois.attachable_table
SET man_made = 'works',
    landuse = NULL,
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN 'landuse=industrial -> man_made=works'
     WHEN NOT ( 'landuse=industrial -> man_made=works' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';landuse=industrial -> man_made=works'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE landuse = 'industrial'
  AND man_made IS NULL;

-- Ignore POI if it should be drawn as an area or way, and it is the only main tag ("NOT_A_TAG:_count_not_null_main_tags" = 1)
CALL pois.refresh_attachable_table_with_all_tags_and_occurrences(); -- Refresh table
UPDATE pois.attachable_table
SET "NOT_A_TAG:_ignore_me" = CASE
       WHEN "NOT_A_TAG:_ignore_me" IS NULL THEN TRUE
       ELSE "NOT_A_TAG:_ignore_me"
    END,
    "NOT_A_TAG:_applied_replacements" = CASE
       WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[should be drawn as an area or way]'
       WHEN NOT ( '[should be drawn as an area or way]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[should be drawn as an area or way]'
      ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE TRUE
  AND ( 
        FALSE
        OR "NOT_A_TAG:_count_not_null_main_tags" = 1
        OR ( -- Do not ignore if another main tag exists
             TRUE
             AND "NOT_A_TAG:_all_osm_tags" NOT LIKE '%amenity=%'
             AND "NOT_A_TAG:_all_osm_tags" NOT LIKE '%club=%'
             AND "NOT_A_TAG:_all_osm_tags" NOT LIKE '%craft=%'
             AND "NOT_A_TAG:_all_osm_tags" NOT LIKE '%healthcare=%'
             AND "NOT_A_TAG:_all_osm_tags" NOT LIKE '%office=%'
             AND "NOT_A_TAG:_all_osm_tags" NOT LIKE '%place=%'
             AND "NOT_A_TAG:_all_osm_tags" NOT LIKE '%shop=%'
             AND "NOT_A_TAG:_all_osm_tags" NOT LIKE '%tourism=%'
           )
      )
  AND ( 
        FALSE
        OR landuse    IN ('allotments', 'animal_keeping', 'aquaculture', 'brownfield', 'cemetery', 'commercial',
                          'construction', 'depot', 'farmland', 'farm', 'farmyard', 'forest', 'garages', 'grass',
                          'greenfield', 'greenhouse_horticulture', 'industrial', 'landfill', 'meadow', 'military',
                          'orchard', 'plant_nursery', 'quarry', 'recreation_ground',
                          'recycling', 'residential', 'salt_pond', 'sand', 'vineyard')
        OR "natural"  IN ('scrub', 'water', 'wetland', 'wood', 'tree_row')
        OR leisure    IN ('nature_reserve', 'park')
        OR man_made   IN ('bridge')
        OR "power"    IN ('plant', 'line')
      )
;

  -- Clear ignored main tags : BEGIN --

     -- Make landuse not point NULL
     UPDATE pois.attachable_table
     SET landuse = NULL,
         "NOT_A_TAG:_applied_replacements" = CASE
            WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[landuse not point -> NULL]'
            WHEN NOT ( '[landuse not point -> NULL]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[landuse not point -> NULL]'
           ELSE "NOT_A_TAG:_applied_replacements"
         END
     WHERE FALSE
     -- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
           OR landuse    IN ('allotments', 'animal_keeping', 'aquaculture', 'brownfield', 'cemetery', 'commercial',
                             'construction', 'depot', 'farmland', 'farm', 'farmyard', 'forest', 'garages', 'grass',
                             'greenfield', 'greenhouse_horticulture', 'industrial', 'landfill', 'meadow', 'military',
                             'orchard', 'plant_nursery', 'quarry', 'recreation_ground',
                             'recycling', 'residential', 'salt_pond', 'sand', 'vineyard');
     
     -- Make natural not point NULL
     UPDATE pois.attachable_table
     SET "natural" = NULL,
         "NOT_A_TAG:_applied_replacements" = CASE
            WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[natural not point -> NULL]'
            WHEN NOT ( '[natural not point -> NULL]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[natural not point -> NULL]'
           ELSE "NOT_A_TAG:_applied_replacements"
         END
     -- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
     WHERE FALSE
           OR "natural"  IN ('scrub', 'water', 'wetland', 'wood', 'tree_row');
     
     -- Make leisure not point NULL
     UPDATE pois.attachable_table
     SET "leisure" = NULL,
         "NOT_A_TAG:_applied_replacements" = CASE
            WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[leisure not point -> NULL]'
            WHEN NOT ( '[leisure not point -> NULL]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[leisure not point -> NULL]'
           ELSE "NOT_A_TAG:_applied_replacements"
         END
     -- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
     WHERE FALSE
           OR leisure    IN ('nature_reserve', 'park');
     
     -- Make man_made not point NULL
     UPDATE pois.attachable_table
     SET "man_made" = NULL,
         "NOT_A_TAG:_applied_replacements" = CASE
            WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[man_made not point -> NULL]'
            WHEN NOT ( '[man_made not point -> NULL]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[man_made not point -> NULL]'
           ELSE "NOT_A_TAG:_applied_replacements"
         END
     -- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
     WHERE FALSE
           OR man_made   IN ('bridge');
     
     -- Make power not point NULL
     UPDATE pois.attachable_table
     SET "power" = NULL,
         "NOT_A_TAG:_applied_replacements" = CASE
            WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[power not point -> NULL]'
            WHEN NOT ( '[power not point -> NULL]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[power not point -> NULL]'
           ELSE "NOT_A_TAG:_applied_replacements"
         END
     -- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
     WHERE FALSE
           OR "power"    IN ('plant', 'line');

  -- Clear ignored main tags : END   --

  ---------------------------------------------------------------------------

  -- Clear ignored main tags' auxiliary tags : BEGIN --

     -- Make aquaculture not point NULL
     UPDATE pois.attachable_table
     SET "aquaculture" = NULL,
         "NOT_A_TAG:_applied_replacements" = CASE
            WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[aquaculture not point -> NULL]'
            WHEN NOT ( '[aquaculture not point -> NULL]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[aquaculture not point -> NULL]'
           ELSE "NOT_A_TAG:_applied_replacements"
         END
     -- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
     WHERE aquaculture IS NOT NULL;

     -- Make animal_keeping not point NULL
     UPDATE pois.attachable_table
     SET "animal_keeping" = NULL,
         "NOT_A_TAG:_applied_replacements" = CASE
            WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[animal_keeping not point -> NULL]'
            WHEN NOT ( '[animal_keeping not point -> NULL]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[animal_keeping not point -> NULL]'
           ELSE "NOT_A_TAG:_applied_replacements"
         END
     -- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
     WHERE animal_keeping IS NOT NULL;

     -- Make water not point NULL
     UPDATE pois.attachable_table
     SET "water" = NULL,
         "NOT_A_TAG:_applied_replacements" = CASE
            WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[water not point -> NULL]'
            WHEN NOT ( '[water not point -> NULL]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[water not point -> NULL]'
           ELSE "NOT_A_TAG:_applied_replacements"
         END
     -- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
     WHERE water IS NOT NULL;

     /*
     -- Make waterway not point NULL
     UPDATE pois.attachable_table
     SET "waterway" = NULL,
         "NOT_A_TAG:_applied_replacements" = CASE
            WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[waterway not point -> NULL]'
            WHEN NOT ( '[waterway not point -> NULL]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[waterway not point -> NULL]'
           ELSE "NOT_A_TAG:_applied_replacements"
         END
     -- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
     WHERE waterway IS NOT NULL;
     */

     -- Make wetland not point NULL
     UPDATE pois.attachable_table
     SET "wetland" = NULL,
         "NOT_A_TAG:_applied_replacements" = CASE
            WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[wetland not point -> NULL]'
            WHEN NOT ( '[wetland not point -> NULL]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[wetland not point -> NULL]'
           ELSE "NOT_A_TAG:_applied_replacements"
         END
     -- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
     WHERE wetland IS NOT NULL;

  -- Clear ignored main tags' auxiliary tags : END   --

-- Clear place=* with no name
UPDATE pois.attachable_table
SET place = NULL,
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[place no name -> place = NULL]'
     WHEN NOT ( '[place no name -> place = NULL]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[place no name -> place = NULL]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
WHERE place  IS NOT NULL
  AND "name" IS NULL;

-- Clear craft=yes with no name
UPDATE pois.attachable_table
SET craft = NULL,
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[craft=yes no name -> craft = NULL]'
     WHEN NOT ( '[craft=yes no name -> craft = NULL]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[craft=yes no name -> craft = NULL]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
WHERE craft = 'yes'
  AND "name" IS NULL;

-- Clear office=yes with no name
UPDATE pois.attachable_table
SET office = NULL,
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[office=yes no name -> office = NULL]'
     WHEN NOT ( '[office=yes no name -> office = NULL]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[office=yes no name -> office = NULL]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
WHERE office = 'yes'
  AND "name" IS NULL;

-- Clear shop=yes with no name
UPDATE pois.attachable_table
SET shop = NULL,
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[shop=yes no name -> shop = NULL]'
     WHEN NOT ( '[shop=yes no name -> shop = NULL]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[shop=yes no name -> shop = NULL]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
WHERE shop = 'yes'
  AND "name" IS NULL;

-- Clear shop=yes if there is another main tag in "NOT_A_TAG:_all_osm_tags"
CALL pois.refresh_attachable_table_with_all_tags_and_occurrences(); -- Refresh table
UPDATE pois.attachable_table
SET shop = NULL,
    "NOT_A_TAG:_applied_replacements" = CASE
       WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[shop=yes -> shop=NULL when exists another main tag]'
       WHEN NOT ( '[shop=yes -> shop=NULL when exists another main tag]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[shop=yes -> shop=NULL when exists another main tag]'
      ELSE "NOT_A_TAG:_applied_replacements"
    END
WHERE TRUE
  AND ( FALSE
        OR "NOT_A_TAG:_all_osm_tags" LIKE '%amenity=%'
        OR "NOT_A_TAG:_all_osm_tags" LIKE '%club=%'
        OR ( TRUE
             AND "NOT_A_TAG:_all_osm_tags" LIKE '%craft=%'
             AND "NOT_A_TAG:_all_osm_tags" NOT LIKE '%craft=yes%'
           )
        OR "NOT_A_TAG:_all_osm_tags" LIKE '%healthcare=%'
        OR ( TRUE
             AND "NOT_A_TAG:_all_osm_tags" LIKE '%office=%'
             AND "NOT_A_TAG:_all_osm_tags" NOT LIKE '%office=yes%'
           )
        OR "NOT_A_TAG:_all_osm_tags" LIKE '%place=%'
        OR "NOT_A_TAG:_all_osm_tags" LIKE '%tourism=%'
      )
  AND shop = 'yes'
;

-- Clear craft=yes if there is another main tag in "NOT_A_TAG:_all_osm_tags"
CALL pois.refresh_attachable_table_with_all_tags_and_occurrences(); -- Refresh table
UPDATE pois.attachable_table
SET craft = NULL,
    "NOT_A_TAG:_applied_replacements" = CASE
       WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[craft=yes -> craft=NULL when exists another main tag]'
       WHEN NOT ( '[craft=yes -> craft=NULL when exists another main tag]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[craft=yes -> craft=NULL when exists another main tag]'
      ELSE "NOT_A_TAG:_applied_replacements"
    END
WHERE TRUE
  AND ( FALSE
        OR "NOT_A_TAG:_all_osm_tags" LIKE '%amenity=%'
        OR "NOT_A_TAG:_all_osm_tags" LIKE '%club=%'
        OR "NOT_A_TAG:_all_osm_tags" LIKE '%healthcare=%'
        OR ( TRUE
             AND "NOT_A_TAG:_all_osm_tags" LIKE '%office=%'
             AND "NOT_A_TAG:_all_osm_tags" NOT LIKE '%office=yes%'
           )
        OR "NOT_A_TAG:_all_osm_tags" LIKE '%place=%'
        OR ( TRUE
             AND "NOT_A_TAG:_all_osm_tags" LIKE '%shop=%'
             AND "NOT_A_TAG:_all_osm_tags" NOT LIKE '%shop=yes%'
           )
        OR "NOT_A_TAG:_all_osm_tags" LIKE '%tourism=%'
      )
  AND craft = 'yes'
;

-- Clear office=yes if there is another main tag in "NOT_A_TAG:_all_osm_tags"
CALL pois.refresh_attachable_table_with_all_tags_and_occurrences(); -- Refresh table
UPDATE pois.attachable_table
SET office = NULL,
    "NOT_A_TAG:_applied_replacements" = CASE
       WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[office=yes -> office=NULL when exists another main tag]'
       WHEN NOT ( '[office=yes -> office=NULL when exists another main tag]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[office=yes -> office=NULL when exists another main tag]'
      ELSE "NOT_A_TAG:_applied_replacements"
    END
WHERE TRUE
  AND ( FALSE
        OR "NOT_A_TAG:_all_osm_tags" LIKE '%amenity=%'
        OR "NOT_A_TAG:_all_osm_tags" LIKE '%club=%'
        OR ( TRUE
             AND "NOT_A_TAG:_all_osm_tags" LIKE '%craft=%'
             AND "NOT_A_TAG:_all_osm_tags" NOT LIKE '%craft=yes%'
           )
        OR "NOT_A_TAG:_all_osm_tags" LIKE '%healthcare=%'
        OR "NOT_A_TAG:_all_osm_tags" LIKE '%place=%'
        OR ( TRUE
             AND "NOT_A_TAG:_all_osm_tags" LIKE '%shop=%'
             AND "NOT_A_TAG:_all_osm_tags" NOT LIKE '%shop=yes%'
           )
        OR "NOT_A_TAG:_all_osm_tags" LIKE '%tourism=%'
      )
  AND office = 'yes'
;

-- Ignore lonely description=* (There is a description but there isn't a main tag that defines it)
CALL pois.refresh_attachable_table_with_all_tags_and_occurrences(); -- Refresh table
UPDATE pois.attachable_table
SET "NOT_A_TAG:_ignore_me" = CASE
       WHEN "NOT_A_TAG:_ignore_me" IS NULL THEN TRUE
       ELSE "NOT_A_TAG:_ignore_me"
    END,
    "NOT_A_TAG:_applied_replacements" = CASE
       WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[ignore lonely description=*]'
       WHEN NOT ( '[ignore lonely description=*]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[ignore lonely description=*]'
      ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "NOT_A_TAG:_count_not_null_main_tags" = 0
  AND description IS NOT NULL;

-- Ignore lonely note=* (There is a note but there isn't a main tag that defines it)
CALL pois.refresh_attachable_table_with_all_tags_and_occurrences(); -- Refresh table
UPDATE pois.attachable_table
SET "NOT_A_TAG:_ignore_me" = CASE
       WHEN "NOT_A_TAG:_ignore_me" IS NULL THEN TRUE
       ELSE "NOT_A_TAG:_ignore_me"
    END,
    "NOT_A_TAG:_applied_replacements" = CASE
       WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[ignore lonely note=*]'
       WHEN NOT ( '[ignore lonely note=*]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[ignore lonely note=*]'
      ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "NOT_A_TAG:_count_not_null_main_tags" = 0
  AND note IS NOT NULL;

-- Ignore lonely fixme=* (There is a fixme but there isn't a main tag that defines it)
CALL pois.refresh_attachable_table_with_all_tags_and_occurrences(); -- Refresh table
UPDATE pois.attachable_table
SET "NOT_A_TAG:_ignore_me" = CASE
       WHEN "NOT_A_TAG:_ignore_me" IS NULL THEN TRUE
       ELSE "NOT_A_TAG:_ignore_me"
    END,
    "NOT_A_TAG:_applied_replacements" = CASE
       WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[ignore lonely fixme=*]'
       WHEN NOT ( '[ignore lonely fixme=*]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[ignore lonely fixme=*]'
      ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "NOT_A_TAG:_count_not_null_main_tags" = 0
  AND fixme IS NOT NULL;

-- Ignore lonely surface=* (There is a surface=* tag but there isn't a main tag that defines it)
CALL pois.refresh_attachable_table_with_all_tags_and_occurrences(); -- Refresh table
UPDATE pois.attachable_table
SET surface = NULL,
    "NOT_A_TAG:_ignore_me" = CASE
       WHEN "NOT_A_TAG:_ignore_me" IS NULL THEN TRUE
       ELSE "NOT_A_TAG:_ignore_me"
    END,
    "NOT_A_TAG:_applied_replacements" = CASE
       WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[ignore lonely surface=*]'
       WHEN NOT ( '[ignore lonely surface=*]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[ignore lonely surface=*]'
      ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "NOT_A_TAG:_count_not_null_main_tags" = 0
  AND surface IS NOT NULL;

-- # [ignore rows where vacant=yes]
CALL pois.refresh_attachable_table_with_all_tags_and_occurrences(); -- Refresh table
UPDATE pois.attachable_table
SET vacant = NULL,
    "NOT_A_TAG:_ignore_me" = CASE
       WHEN "NOT_A_TAG:_ignore_me" IS NULL THEN TRUE
       ELSE "NOT_A_TAG:_ignore_me"
    END,
    "NOT_A_TAG:_applied_replacements" = CASE
       WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[ignore rows where vacant=yes]'
       WHEN NOT ( '[ignore rows where vacant=yes]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[ignore rows where vacant=yes]'
      ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE vacant IS NOT NULL;



------------------------------------------------------------
-- Recover main tag based on orphan secondary tag : BEGIN --
------------------------------------------------------------
  -- NOTE about how PostgreSQL works: "IS DISTINCT FROM" also captures NULL while "<>" ignores it

-- #RECOVER RULE : [association=* requires office=association]
UPDATE pois.attachable_table
SET office = 'association',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[association=* requires office=association]'
     WHEN NOT ( '[association=* requires office=association]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[association=* requires office=association]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE association IS NOT NULL
  AND office IS DISTINCT FROM 'association';

-- #RECOVER RULE : [beauty=* requires shop=beauty|hairdresser]
UPDATE pois.attachable_table
SET shop = 'beauty',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[beauty=* requires shop=beauty|hairdresser]'
     WHEN NOT ( '[beauty=* requires shop=beauty|hairdresser]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[beauty=* requires shop=beauty|hairdresser]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE beauty IS NOT NULL
  AND ( FALSE
       OR NOT ("shop" IN ('beauty', 'hairdresser'))
       OR "shop" IS NULL
      );

-- #RECOVER RULE : [car_parts=* requires shop=car_parts]
UPDATE pois.attachable_table
SET shop = 'car_parts',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[car_parts=* requires shop=car_parts]'
     WHEN NOT ( '[car_parts=* requires shop=car_parts]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[car_parts=* requires shop=car_parts]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE car_parts IS NOT NULL
  AND ( FALSE
       OR NOT ("shop" IN ('car_parts', 'car_repair'))
       OR "shop" IS NULL
      );

-- #RECOVER RULE : [car_repair=* requires shop=car_repair]
UPDATE pois.attachable_table
SET shop = 'car_repair',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[car_repair=* requires shop=car_repair]'
     WHEN NOT ( '[car_repair=* requires shop=car_repair]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[car_repair=* requires shop=car_repair]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE car_repair IS NOT NULL
  AND ( FALSE
       OR NOT ("shop" IN ('car_parts', 'car_repair'))
       OR "shop" IS NULL
      );

-- #RECOVER RULE : [communication:mobile_phone=* requires man_made=mast]
UPDATE pois.attachable_table
SET man_made = 'mast',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[communication:mobile_phone=* requires man_made=mast]'
     WHEN NOT ( '[communication:mobile_phone=* requires man_made=mast]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[communication:mobile_phone=* requires man_made=mast]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "communication:mobile_phone" IS NOT NULL
  AND man_made IS DISTINCT FROM 'mast';

-- #RECOVER RULE : [community_centre=* requires amenity=community_centre]
UPDATE pois.attachable_table
SET amenity = 'community_centre',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[community_centre=* requires amenity=community_centre]'
     WHEN NOT ( '[community_centre=* requires amenity=community_centre]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[community_centre=* requires amenity=community_centre]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE community_centre IS NOT NULL
  AND amenity IS DISTINCT FROM 'community_centre';

-- #RECOVER RULE : [computer:repair=* requires shop=computer]
UPDATE pois.attachable_table
SET shop = 'computer',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[computer:repair=* requires shop=computer]'
     WHEN NOT ( '[computer:repair=* requires shop=computer]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[computer:repair=* requires shop=computer]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "computer:repair" IS NOT NULL
  AND shop IS DISTINCT FROM 'computer';

-- #RECOVER RULE : [consulting=* requires office=consulting]
UPDATE pois.attachable_table
SET office = 'consulting',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[consulting=* requires office=consulting]'
     WHEN NOT ( '[consulting=* requires office=consulting]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[consulting=* requires office=consulting]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE consulting IS NOT NULL
  AND office IS DISTINCT FROM 'consulting';

-- #RECOVER RULE : [content=* requires man_made=bunker_silo;man_made=silo;man_made=storage_tank]
UPDATE pois.attachable_table
SET man_made = 'works',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[content=* requires man_made=bunker_silo;man_made=silo;man_made=storage_tank]'
     WHEN NOT ( '[content=* requires man_made=bunker_silo;man_made=silo;man_made=storage_tank]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[content=* requires man_made=bunker_silo;man_made=silo;man_made=storage_tank]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "content" IS NOT NULL
  AND man_made IS NULL;

-- #RECOVER RULE : [courthouse=* requires amenity=courthouse]
UPDATE pois.attachable_table
SET amenity = 'courthouse',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[courthouse=* requires amenity=courthouse]'
     WHEN NOT ( '[courthouse=* requires amenity=courthouse]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[courthouse=* requires amenity=courthouse]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE courthouse IS NOT NULL
  AND amenity IS DISTINCT FROM 'courthouse';

-- #RECOVER RULE : [cuisine=* requires amenity=restaurant amenity=fast_food amenity=cafe]
UPDATE pois.attachable_table
SET amenity = 'restaurant',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[cuisine=* requires amenity=restaurant amenity=fast_food amenity=cafe]'
     WHEN NOT ( '[cuisine=* requires amenity=restaurant amenity=fast_food amenity=cafe]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[cuisine=* requires amenity=restaurant amenity=fast_food amenity=cafe]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE cuisine IS NOT NULL
  AND amenity IS NULL
  AND shop IS NULL;

-- #RECOVER RULE : [dance:teaching=* requires leisure=dance]
UPDATE pois.attachable_table
SET leisure = 'dance',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[dance:teaching=* requires leisure=dance]'
     WHEN NOT ( '[dance:teaching=* requires leisure=dance]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[dance:teaching=* requires leisure=dance]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "dance:teaching" IS NOT NULL
  AND leisure IS DISTINCT FROM 'dance';

-- #RECOVER RULE : [dispensing=* requires amenity=pharmacy]
UPDATE pois.attachable_table
SET amenity = 'pharmacy',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[dispensing=* requires amenity=pharmacy]'
     WHEN NOT ( '[dispensing=* requires amenity=pharmacy]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[dispensing=* requires amenity=pharmacy]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE dispensing IS NOT NULL
  AND amenity IS DISTINCT FROM 'pharmacy';

-- #RECOVER RULE : [government=* requires office=government]
UPDATE pois.attachable_table
SET office = 'government',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[government=* requires office=government]'
     WHEN NOT ( '[government=* requires office=government]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[government=* requires office=government]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE government IS NOT NULL
  AND office IS DISTINCT FROM 'government';

-- #RECOVER RULE : [hairdresser=* requires shop=hairdresser]
UPDATE pois.attachable_table
SET shop = 'hairdresser',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[hairdresser=* requires shop=hairdresser]'
     WHEN NOT ( '[hairdresser=* requires shop=hairdresser]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[hairdresser=* requires shop=hairdresser]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE hairdresser IS NOT NULL
  AND shop IS DISTINCT FROM 'hairdresser';

-- #RECOVER RULE : [healthcare:counselling=* requires healthcare=counselling]
UPDATE pois.attachable_table
SET healthcare = 'counselling',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[healthcare:counselling=* requires healthcare=counselling]'
     WHEN NOT ( '[healthcare:counselling=* requires healthcare=counselling]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[healthcare:counselling=* requires healthcare=counselling]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "healthcare:counselling" IS NOT NULL
  AND healthcare IS DISTINCT FROM 'counselling';

-- #RECOVER RULE : [industrial=* requires man_made=*]
UPDATE pois.attachable_table
SET industrial = NULL,
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[industrial=* requires man_made=works]'
     WHEN NOT ( '[industrial=* requires man_made=works]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[industrial=* requires man_made=works]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE industrial IS NOT NULL
  AND man_made IS DISTINCT FROM 'works'; -- Do not use "IS DISTINCT FROM" in this case

-- #RECOVER RULE : [isced:level=* requires amenity=*]
UPDATE pois.attachable_table
SET amenity = 'school',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[isced:level=* requires amenity=*]'
     WHEN NOT ( '[isced:level=* requires amenity=*]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[isced:level=* requires amenity=*]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "isced:level" IS NOT NULL
  AND amenity IS NULL;

-- #RECOVER RULE : [laundry_service=* requires shop=laundry]
UPDATE pois.attachable_table
SET shop = 'laundry',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[laundry_service=* requires shop=laundry]'
     WHEN NOT ( '[laundry_service=* requires shop=laundry]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[laundry_service=* requires shop=laundry]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE laundry_service IS NOT NULL
  AND shop IS DISTINCT FROM 'laundry';

-- #RECOVER RULE : [plant:source=* requires power=plant] :: however power=plant is restrict to areas therefore NULL
UPDATE pois.attachable_table
SET "power" = NULL,
    "plant:source" = NULL,
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[plant:source=* requires power=plant]'
     WHEN NOT ( '[plant:source=* requires power=plant]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[plant:source=* requires power=plant]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "plant:source" IS NOT NULL
  AND "power" IS DISTINCT FROM 'plant';

-- #RECOVER RULE : [product=* with no main tag]
CALL pois.refresh_attachable_table_with_all_tags_and_occurrences(); -- Refresh table
UPDATE pois.attachable_table
SET product = NULL,
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[product=* with no main tag]'
     WHEN NOT ( '[product=* with no main tag]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[product=* with no main tag]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE product IS NOT NULL
  AND "NOT_A_TAG:_count_not_null_main_tags" = 0;

-- #RECOVER RULE : [recycling_type=* requires amenity=recycling]
UPDATE pois.attachable_table
SET amenity = 'recycling',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[recycling_type=* requires amenity=recycling]'
     WHEN NOT ( '[recycling_type=* requires amenity=recycling]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[recycling_type=* requires amenity=recycling]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE recycling_type IS NOT NULL
  AND amenity IS DISTINCT FROM 'recycling';

-- #RECOVER RULE : [rental=* requires shop=*]
UPDATE pois.attachable_table
SET shop = 'rental',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[rental=* requires shop=*]'
     WHEN NOT ( '[rental=* requires shop=*]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[rental=* requires shop=*]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE rental IS NOT NULL
  AND shop IS NULL;

-- #RECOVER RULE : [repair=* requires shop=*]
UPDATE pois.attachable_table
SET shop = 'repair',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[repair=* requires shop=*]'
     WHEN NOT ( '[repair=* requires shop=*]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[repair=* requires shop=*]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE repair IS NOT NULL
  AND shop IS NULL;

-- #RECOVER RULE : [resource=* with no main tag]
CALL pois.refresh_attachable_table_with_all_tags_and_occurrences(); -- Refresh table
UPDATE pois.attachable_table
SET resource = NULL,
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[resource=* with no main tag]'
     WHEN NOT ( '[resource=* with no main tag]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[resource=* with no main tag]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE resource IS NOT NULL
  AND "NOT_A_TAG:_count_not_null_main_tags" = 0;

-- #RECOVER RULE : [school=* requires amenity=school]
UPDATE pois.attachable_table
SET school = NULL, -- Decision taken based on results
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[school=* requires amenity=school]'
     WHEN NOT ( '[school=* requires amenity=school]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[school=* requires amenity=school]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE school IS NOT NULL
  AND amenity IS DISTINCT FROM 'school';

-- #RECOVER RULE : [second_hand=* requires shop=*]
UPDATE pois.attachable_table
SET second_hand = NULL,
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[second_hand=* requires shop=*]'
     WHEN NOT ( '[second_hand=* requires shop=*]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[second_hand=* requires shop=*]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE second_hand IS NOT NULL
  AND shop IS NULL;

-- #RECOVER RULE : [service:bicycle:parts=* requires shop=bicycle]
UPDATE pois.attachable_table
SET shop = 'bicycle',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[service:bicycle:parts=* requires shop=bicycle]'
     WHEN NOT ( '[service:bicycle:parts=* requires shop=bicycle]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[service:bicycle:parts=* requires shop=bicycle]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "service:bicycle:parts" IS NOT NULL
  AND shop IS DISTINCT FROM 'bicycle';

-- #RECOVER RULE : [service:bicycle:repair=* requires shop=bicycle]
UPDATE pois.attachable_table
SET shop = 'bicycle',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[service:bicycle:repair=* requires shop=bicycle]'
     WHEN NOT ( '[service:bicycle:repair=* requires shop=bicycle]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[service:bicycle:repair=* requires shop=bicycle]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "service:bicycle:repair" IS NOT NULL
  AND shop IS DISTINCT FROM 'bicycle';

-- #RECOVER RULE : [service:vehicle:electrical=* requires shop=*_repair]
UPDATE pois.attachable_table
SET shop = 'car_repair',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[service:vehicle:electrical=* requires shop=*_repair]'
     WHEN NOT ( '[service:vehicle:electrical=* requires shop=*_repair]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[service:vehicle:electrical=* requires shop=*_repair]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "service:vehicle:electrical" IS NOT NULL
  AND shop IS NULL;

-- #RECOVER RULE : [service:vehicle:motor=* requires shop=*_repair]
UPDATE pois.attachable_table
SET shop = 'car_repair',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[service:vehicle:motor=* requires shop=*_repair]'
     WHEN NOT ( '[service:vehicle:motor=* requires shop=*_repair]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[service:vehicle:motor=* requires shop=*_repair]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "service:vehicle:motor" IS NOT NULL
  AND shop IS NULL;

-- #RECOVER RULE : [service:vehicle:truck_repair=* requires shop=*_repair]
UPDATE pois.attachable_table
SET shop = 'truck_repair',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[service:vehicle:truck_repair=* requires shop=*_repair]'
     WHEN NOT ( '[service:vehicle:truck_repair=* requires shop=*_repair]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[service:vehicle:truck_repair=* requires shop=*_repair]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "service:vehicle:truck_repair" IS NOT NULL
  AND shop IS NULL;

-- #RECOVER RULE : [service:vehicle:tyres_repair=* requires shop=*_repair]
UPDATE pois.attachable_table
SET shop = 'car_repair',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[service:vehicle:tyres_repair=* requires shop=*_repair]'
     WHEN NOT ( '[service:vehicle:tyres_repair=* requires shop=*_repair]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[service:vehicle:tyres_repair=* requires shop=*_repair]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "service:vehicle:tyres_repair" IS NOT NULL
  AND shop IS NULL;

-- #RECOVER RULE : [social_facility:for=* requires amenity=social_facility]
UPDATE pois.attachable_table
SET amenity = 'social_facility',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[social_facility:for=* requires amenity=social_facility]'
     WHEN NOT ( '[social_facility:for=* requires amenity=social_facility]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[social_facility:for=* requires amenity=social_facility]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "social_facility:for" IS NOT NULL
  AND amenity IS DISTINCT FROM 'social_facility';

-- #RECOVER RULE : [social_facility=* requires amenity=social_facility]
UPDATE pois.attachable_table
SET amenity = 'social_facility',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[social_facility=* requires amenity=social_facility]'
     WHEN NOT ( '[social_facility=* requires amenity=social_facility]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[social_facility=* requires amenity=social_facility]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE social_facility IS NOT NULL
  AND amenity IS DISTINCT FROM 'social_facility';

-- #RECOVER RULE : [studio=* requires amenity=studio]
UPDATE pois.attachable_table
SET amenity = 'studio',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[studio=* requires amenity=studio]'
     WHEN NOT ( '[studio=* requires amenity=studio]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[studio=* requires amenity=studio]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE studio IS NOT NULL
  AND amenity IS DISTINCT FROM 'studio';

-- #RECOVER RULE : [taxi_vehicle=* requires amenity=taxi]
UPDATE pois.attachable_table
SET amenity = 'taxi',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[taxi_vehicle=* requires amenity=taxi]'
     WHEN NOT ( '[taxi_vehicle=* requires amenity=taxi]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[taxi_vehicle=* requires amenity=taxi]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE taxi_vehicle IS NOT NULL
  AND amenity IS DISTINCT FROM 'taxi';

-- #RECOVER RULE : [townhall:type=* requires amenity=townhall]
UPDATE pois.attachable_table
SET amenity = 'townhall',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[townhall:type=* requires amenity=townhall]'
     WHEN NOT ( '[townhall:type=* requires amenity=townhall]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[townhall:type=* requires amenity=townhall]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "townhall:type" IS NOT NULL
  AND amenity IS DISTINCT FROM 'townhall';

-- #RECOVER RULE : [tractor:repair=* requires shop=tractor]
UPDATE pois.attachable_table
SET shop = 'tractor',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[tractor:repair=* requires shop=tractor]'
     WHEN NOT ( '[tractor:repair=* requires shop=tractor]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[tractor:repair=* requires shop=tractor]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "tractor:repair" IS NOT NULL
  AND shop IS DISTINCT FROM 'tractor';

-- #RECOVER RULE : [tractor:sales=* requires shop=tractor]
UPDATE pois.attachable_table
SET shop = 'tractor',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[tractor:sales=* requires shop=tractor]'
     WHEN NOT ( '[tractor:sales=* requires shop=tractor]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[tractor:sales=* requires shop=tractor]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "tractor:sales" IS NOT NULL
  AND shop IS DISTINCT FROM 'tractor';

-- #RECOVER RULE : [trade=* requires shop=trade]
UPDATE pois.attachable_table
SET shop = 'trade',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[trade=* requires shop=trade]'
     WHEN NOT ( '[trade=* requires shop=trade]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[trade=* requires shop=trade]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE trade IS NOT NULL
  AND shop IS DISTINCT FROM 'trade';

-- #RECOVER RULE : [vending=* requires amenity=vending_machine]
UPDATE pois.attachable_table
SET amenity = 'vending_machine',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[vending=* requires amenity=vending_machine]'
     WHEN NOT ( '[vending=* requires amenity=vending_machine]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[vending=* requires amenity=vending_machine]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE vending IS NOT NULL
  AND amenity IS DISTINCT FROM 'vending_machine';

-- #RECOVER RULE : [video:rental=* requires shop=video]
UPDATE pois.attachable_table
SET shop = 'video',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[video:rental=* requires shop=video]'
     WHEN NOT ( '[video:rental=* requires shop=video]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[video:rental=* requires shop=video]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "video:rental" IS NOT NULL
  AND shop IS DISTINCT FROM 'video';

-- #RECOVER RULE : [wholesale=* requires shop=wholesale]
UPDATE pois.attachable_table
SET shop = 'wholesale',
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[wholesale=* requires shop=wholesale]'
     WHEN NOT ( '[wholesale=* requires shop=wholesale]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[wholesale=* requires shop=wholesale]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE wholesale IS NOT NULL
  AND shop IS DISTINCT FROM 'wholesale';

-- #RECOVER RULE : [noname=* requires name to be NULL] :: Moves value from name to description
UPDATE pois.attachable_table
SET "name" = NULL,
    description = "NOT_A_TAG:_formatted_dsc_estabelecimento",
    "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[noname=* requires name to be NULL]'
     WHEN NOT ( '[noname=* requires name to be NULL]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[noname=* requires name to be NULL]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "name" IS NOT NULL
  AND noname='yes';



------------------------------------------------------------
-- Recover main tag based on orphan secondary tag : END   --
------------------------------------------------------------


------------------------------------------------------------
-- Clear auxiliary tags that do not fit in points : BEGIN --
------------------------------------------------------------

-- #RECOVER RULE : [Clear secondary tags if main tags are missing] :: NOTE: It keeps if at least name=*  exists
CALL pois.refresh_attachable_table_with_all_tags_and_occurrences(); -- Refresh table
UPDATE pois.attachable_table -- It takes around 11 minutes to run
SET "NOT_A_TAG:_applied_replacements" = CASE
     WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[Clear secondary tags if main tags are missing]'
     WHEN NOT ( '[Clear secondary tags if main tags are missing]' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';')) ) THEN "NOT_A_TAG:_applied_replacements" || ';[Clear secondary tags if main tags are missing]'
    ELSE "NOT_A_TAG:_applied_replacements"
    END,
    "description" = NULL,
    -- "name" = NULL,                -- uncomment to clear "name" where the main tags are missing
    "animal" = NULL,
    "animal_keeping" = NULL,
    "animal_shelter" = NULL,
    "aquaculture" = NULL,
    "association" = NULL,
    "barrier" = NULL,
    "beauty" = NULL,
    "brand" = NULL,
    "brand:wikidata" = NULL,
    "brand:wikipedia" = NULL,
    --"building:levels" = NULL, -- Dropped column
    "bus" = NULL,
    "car_repair" = NULL,
    "clothes" = NULL,
    "commercial" = NULL,
    "communication:mobile_phone" = NULL,
    "content" = NULL,
    "crop" = NULL,
    "community_centre" = NULL,
    "courthouse" = NULL,
    "cuisine" = NULL,
    "dance:teaching" = NULL,
    "delivery" = NULL,
    "denomination" = NULL,
    "depot" = NULL,
    "dispensing" = NULL,
    "distributor" = NULL,
    --"disused:building" = NULL, -- Dropped column
    --"disused:shop" = NULL, -- Dropped column
    "emergency" = NULL,
    --"farmyard" = NULL, -- Dropped column
    "fee" = NULL,
    "female" = NULL,
    "fixme" = NULL,
    "genus" = NULL,
    "government" = NULL,
    "grades" = NULL,
    "hairdresser" = NULL,
    "healthcare:counselling" = NULL,
    "healthcare:speciality" = NULL,
    "industrial" = NULL,
    "isced:level" = NULL,
    "laundry_service" = NULL,
    "male" = NULL,
    "military" = NULL,
    "mobile_phone:repair" = NULL,
    "official_name" = NULL,
    "old_name" = NULL,
    "opening_hours" = NULL,
    "operator" = NULL,
    "payment:bank" = NULL,
    "plant:source" = NULL,
    "police" = NULL,
    "produce" = NULL,
    "product" = NULL,
    "public_transport" = NULL,
    "railway" = NULL,
    "recycling_type" = NULL,
    "religion" = NULL,
    "rental" = NULL,
    "repair" = NULL,
    "research" = NULL,
    "room" = NULL,
    "second_hand" = NULL,
    "service:vehicle:electrical" = NULL,
    "service:vehicle:motor" = NULL,
    "service:vehicle:truck_repair" = NULL,
    "service:vehicle:tyres_repair" = NULL,
    "short_name" = NULL,
    "social_facility" = NULL,
    "social_facility:for" = NULL,
    "species" = NULL,
    "sport" = NULL,
    "stone" = NULL,
    "storage" = NULL,
    "studio" = NULL,
    "takeaway" = NULL,
    "taxi_vehicle" = NULL,
    "townhall:type" = NULL,
    "trade" = NULL,
    "train" = NULL,
    "trees" = NULL,
    "training" = NULL,
    "water" = NULL,
    "website" = NULL,
    "wheelchair" = NULL,
    "wholesale" = NULL,
    "vending" = NULL,
    "charity" = NULL,
    "video:rental" = NULL,
    "self_service" = NULL,
    "computer:repair" = NULL,
    "car_parts" = NULL,
    "surface" = NULL,
    "resource" = NULL,
    "consulting" = NULL,
    "service:bicycle:parts" = NULL,
    "service:bicycle:repair" = NULL,
    "tractor:repair" = NULL,
    "tractor:sales" = NULL,
    "wetland" = NULL,
    "historic" = NULL,
    "school" = NULL,
    "noname" = NULL,
    "access" = NULL,
    "advertising" = NULL,
    "construction" = NULL,
    "education:speciality" = NULL,
    "education:type" = NULL,
    "fitness" = NULL,
    "health_specialty:cardiology" = NULL,
    "health_specialty:nephrology" = NULL,
    "healthcare:specialty" = NULL,
    --"highway" = NULL, -- Dropped column
    "internet_access" = NULL,
    "level" = NULL,
    --"livestock" = NULL, -- Dropped column
    "network" = NULL,
    "note" = NULL,
    "operator:short" = NULL,
    "operator:wikidata" = NULL,
    "service" = NULL,
    "service:eyelashes" = NULL,
    "service:ironing" = NULL,
    "service:vehicle:air_conditioning" = NULL,
    "service:vehicle:alignment" = NULL,
    "service:vehicle:car_audio" = NULL,
    "service:vehicle:glass" = NULL,
    "service:vehicle:oil_change" = NULL,
    "service:vehicle:painting" = NULL,
    "service:vehicle:truck" = NULL,
    "specialty" = NULL,
    "street_cabinet" = NULL,
    "substance" = NULL,
    "theatre:type" = NULL,
    "utility" = NULL,
    "vacant" = NULL,
    --"waterway" = NULL, -- Dropped column
    "contact:phone" = NULL,
    "garden:type" = NULL,
    "diet:vegan" = NULL,
    "diet:vegetarian" = NULL,
    "safety_equipment" = NULL
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "NOT_A_TAG:_count_not_null_main_tags" = 0
  AND "name" IS NULL;                              -- Keep POIS with just a name although they have no main tag

------------------------------------------------------------
-- Clear auxiliary tags that do not fit in points : END   --
------------------------------------------------------------

-- Ignore when (almost) all tags are NULL | Ignores alone fixme=*, description=*, note=* etc
UPDATE pois.attachable_table
SET "NOT_A_TAG:_ignore_me" = CASE
       WHEN "NOT_A_TAG:_ignore_me" IS NULL THEN TRUE
       ELSE "NOT_A_TAG:_ignore_me"
    END,
    "NOT_A_TAG:_applied_replacements" = CASE
       WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '[ignore when almost all tags are NULL]'
       WHEN NOT (
           '[ignore when almost all tags are NULL]' = ANY(
               string_to_array("NOT_A_TAG:_applied_replacements", ';')
           )
       ) THEN "NOT_A_TAG:_applied_replacements" || ';[ignore when almost all tags are NULL]'
       ELSE "NOT_A_TAG:_applied_replacements"
    END
-- SELECT * FROM pois.attachable_table -- (Keep this line for tests)
WHERE "NOT_A_TAG:_ignore_me" IS NOT TRUE
  AND "name" IS NULL             -- IMPORTANT!!!! Comment this line if ignoring POIs that has just names
  AND "amenity" IS NULL
  AND "club" IS NULL
  AND "craft" IS NULL
  AND "healthcare" IS NULL
  AND "landuse" IS NULL
  AND "leisure" IS NULL
  AND "man_made" IS NULL
  AND "natural" IS NULL
  AND "office" IS NULL
  AND "place" IS NULL
  AND "power" IS NULL
  AND "shop" IS NULL
  AND "tourism" IS NULL
  AND "aeroway" IS NULL
  AND "animal" IS NULL
  AND "animal_keeping" IS NULL
  AND "animal_shelter" IS NULL
  AND "aquaculture" IS NULL
  AND "association" IS NULL
  AND "barrier" IS NULL
  AND "beauty" IS NULL
  AND "brand" IS NULL
  AND "brand:wikidata" IS NULL
  AND "brand:wikipedia" IS NULL
  AND "bus" IS NULL
  AND "car_repair" IS NULL
  AND "clothes" IS NULL
  AND "commercial" IS NULL
  AND "communication:mobile_phone" IS NULL
  AND "content" IS NULL
  AND "crop" IS NULL
  AND "community_centre" IS NULL
  AND "courthouse" IS NULL
  AND "cuisine" IS NULL
  AND "dance:teaching" IS NULL
  AND "delivery" IS NULL
  AND "denomination" IS NULL
  AND "depot" IS NULL
  AND "dispensing" IS NULL
  AND "distributor" IS NULL
  AND "emergency" IS NULL
  AND "fee" IS NULL
  AND "female" IS NULL
  AND "genus" IS NULL
  AND "government" IS NULL
  AND "grades" IS NULL
  AND "hairdresser" IS NULL
  AND "healthcare:counselling" IS NULL
  AND "healthcare:speciality" IS NULL
  AND "industrial" IS NULL
  AND "isced:level" IS NULL
  AND "laundry_service" IS NULL
  AND "male" IS NULL
  AND "military" IS NULL
  AND "mobile_phone:repair" IS NULL
  AND "official_name" IS NULL
  AND "old_name" IS NULL
  AND "opening_hours" IS NULL
  AND "operator" IS NULL
  AND "payment:bank" IS NULL
  AND "plant:source" IS NULL
  AND "police" IS NULL
  AND "produce" IS NULL
  AND "product" IS NULL
  AND "public_transport" IS NULL
  AND "railway" IS NULL
  AND "recycling_type" IS NULL
  AND "religion" IS NULL
  AND "rental" IS NULL
  AND "repair" IS NULL
  AND "research" IS NULL
  AND "room" IS NULL
  AND "second_hand" IS NULL
  AND "service:vehicle:electrical" IS NULL
  AND "service:vehicle:motor" IS NULL
  AND "service:vehicle:truck_repair" IS NULL
  AND "service:vehicle:tyres_repair" IS NULL
  AND "short_name" IS NULL
  AND "social_facility" IS NULL
  AND "social_facility:for" IS NULL
  AND "species" IS NULL
  AND "sport" IS NULL
  AND "stone" IS NULL
  AND "storage" IS NULL
  AND "studio" IS NULL
  AND "takeaway" IS NULL
  AND "taxi_vehicle" IS NULL
  AND "townhall:type" IS NULL
  AND "trade" IS NULL
  AND "train" IS NULL
  AND "trees" IS NULL
  AND "training" IS NULL
  AND "water" IS NULL
  AND "website" IS NULL
  AND "wheelchair" IS NULL
  AND "wholesale" IS NULL
  AND "vending" IS NULL
  AND "charity" IS NULL
  AND "video:rental" IS NULL
  AND "self_service" IS NULL
  AND "computer:repair" IS NULL
  AND "car_parts" IS NULL
  AND "surface" IS NULL
  AND "resource" IS NULL
  AND "consulting" IS NULL
  AND "service:bicycle:parts" IS NULL
  AND "service:bicycle:repair" IS NULL
  AND "tractor:repair" IS NULL
  AND "tractor:sales" IS NULL
  AND "wetland" IS NULL
  AND "historic" IS NULL
  AND "school" IS NULL
  AND "noname" IS NULL
  AND "access" IS NULL
  AND "advertising" IS NULL
  AND "construction" IS NULL
  AND "education:speciality" IS NULL
  AND "education:type" IS NULL
  AND "fitness" IS NULL
  AND "health_specialty:cardiology" IS NULL
  AND "health_specialty:nephrology" IS NULL
  AND "healthcare:specialty" IS NULL
  AND "internet_access" IS NULL
  AND "level" IS NULL
  AND "network" IS NULL
  AND "operator:short" IS NULL
  AND "operator:wikidata" IS NULL
  AND "service" IS NULL
  AND "service:eyelashes" IS NULL
  AND "service:ironing" IS NULL
  AND "service:vehicle:air_conditioning" IS NULL
  AND "service:vehicle:alignment" IS NULL
  AND "service:vehicle:car_audio" IS NULL
  AND "service:vehicle:glass" IS NULL
  AND "service:vehicle:oil_change" IS NULL
  AND "service:vehicle:painting" IS NULL
  AND "service:vehicle:truck" IS NULL
  AND "specialty" IS NULL
  AND "street_cabinet" IS NULL
  AND "substance" IS NULL
  AND "telecom" IS NULL
  AND "theatre:type" IS NULL
  AND "utility" IS NULL
  AND "vacant" IS NULL
  AND "contact:phone" IS NULL
  AND "garden:type" IS NULL
  AND "diet:vegan" IS NULL
  AND "diet:vegetarian" IS NULL
  AND "safety_equipment" IS NULL;


-- #########      FINAL pois.attachable_table REFRESH       #########
CALL pois.refresh_attachable_table_with_all_tags_and_occurrences(); -- Refresh table


-- Create an OSM File to validate POIs before importing : BEGIN
  -- Correct any issue always it is possible. Learn with validating it to improve this cleaning file
  -- File location: /src/py/create_osm_file_from_distinct_pois_types_to_be_validated.py
  -- On terminal run: python3 create_osm_file_from_distinct_pois_types_to_be_validated.py
  DO $$
  BEGIN
      RAISE EXCEPTION '
           ===================================================================================
           =====                                                                         =====
           =====    MANUAL STEP REQUIRED                                                 =====
           =====                                                                         =====
           =====    Create OSM File by running the script:                               =====
           =====                                                                         =====
           =====    python3 create_osm_file_from_distinct_pois_types_to_be_validated.py  =====
           =====                                                                         =====
           =====    Then... Open it on JOSM and validate it to detect issues to fix      =====
           =====                                                                         =====
           =====    Once all fixed, return to the missing queries in                     =====
           =====            src/sql/handling_DSC_ESTABELECIMENTO.sql                     =====
           =====                                                                         =====
           ===================================================================================
      ';
  END $$;
-- Create an OSM File to validate POIs before importing : END


/*

             #############################
             ###                       ###
             ###         TESTS         ###
             ###                       ###
             #############################

SELECT
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_schema = 'pois'
  AND table_name = 'attachable_table'
ORDER BY ordinal_position;

===============

SELECT *
-- SELECT DISTINCT power
FROM pois.attachable_table
WHERE "NOT_A_TAG:_applied_replacements" LIKE '%[should be drawn as an area or way]%';
--WHERE "NOT_A_TAG:_count_not_null_main_tags" = 0 AND description IS NOT NULL;
WHERE "name" IS NOT NULL
  AND noname='yes'


*/

