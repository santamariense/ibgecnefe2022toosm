

-- Import data from OSM to try to join table by the name of the POI --

-- Move table to pois schema
DROP TABLE IF EXISTS pois.extracted_names_pois_from_osm_file_brazil;
CREATE TABLE pois.extracted_names_pois_from_osm_file_brazil AS
SELECT * FROM public.extracted_names_pois_from_osm_file_brazil;
DROP TABLE IF EXISTS public.extracted_names_pois_from_osm_file_brazil;


-- Select only the objects and tags of our interest

DROP TABLE IF EXISTS pois.extracted_names_pois_from_osm_file_brazil_cleared;
CREATE TABLE pois.extracted_names_pois_from_osm_file_brazil_cleared AS
SELECT
  e.object_id || COALESCE(NULLIF(key, ''), 'name') AS object_id,
  ARRAY_REMOVE(
    ARRAY(
      SELECT
        CASE
          WHEN t LIKE ANY (ARRAY[
            'alt_name=%',
            'old_name=%',
            'official_name=%',
            'short_name=%',
            'loc_name=%',
            'name:pt=%',
            'name=%'
          ]) THEN NULL
          ELSE t
        END
      FROM unnest(e.tags) AS u(t)
      WHERE t IS NOT NULL
    )
    || ARRAY['name=' || regexp_replace(name_val, '^[^=]+=', '')],
    NULL
  ) AS tags,
  unaccent(upper(regexp_replace(x.name_val, '^[^=]+=', ''))) AS "name"
FROM 
(
  SELECT *
  FROM (
     SELECT "type"||"id"::TEXT AS object_id, 
            ARRAY_AGG(REPLACE( REPLACE( REPLACE( REPLACE("key", '§§CM§§', ','), '§§DQ§§', '"'), '§§SQ§§', ''''), '§§NL§§', ' ') || '=' || REPLACE( REPLACE( REPLACE( REPLACE("value", '§§CM§§', ','), '§§DQ§§', '"'), '§§SQ§§', ''''), '§§NL§§', ' ')) AS tags--, #HERE
     FROM pois.extracted_names_pois_from_osm_file_brazil
     WHERE "key" IN ( 'name', 'alt_name', 'old_name', 'official_name', 'short_name', 'loc_name', 'name:pt', 'amenity', 'building', 'club', 'craft', 'healthcare', 'landuse', 'leisure', 'man_made', 'natural', 'office', 'place', 'power', 'shop', 'tourism', 'aeroway', 'animal', 'animal_keeping', 'aquaculture', 'association', 'barrier', 'beauty', 'brand', 'brand:wikidata', 'brand:wikipedia', 'building:levels', 'bus', 'car_repair', 'clothes', 'commercial', 'communication:mobile_phone', 'content', 'crop', 'community_centre', 'courthouse', 'cuisine', 'dance:teaching', 'delivery', 'denomination', 'depot', 'dispensing', 'distributor', 'disused:building', 'disused:shop', 'emergency', 'farmyard', 'fee', 'female', 'fixme', 'genus', 'government', 'grades', 'hairdresser', 'healthcare:counselling', 'healthcare:speciality', 'industrial', 'isced:level', 'laundry_service', 'male', 'military', 'mobile_phone:repair', 'official_name', 'old_name', 'opening_hours', 'operator', 'payment:bank', 'plant:source', 'police', 'produce', 'product', 'public_transport', 'railway', 'recycling_type', 'religion', 'rental', 'repair', 'room', 'second_hand', 'service:vehicle:electrical', 'service:vehicle:motor', 'service:vehicle:truck_repair', 'service:vehicle:tyres_repair', 'short_name', 'social_facility', 'social_facility:for', 'species', 'sport', 'stone', 'storage', 'studio', 'takeaway', 'taxi_vehicle', 'townhall:type', 'trade', 'train', 'trees', 'training', 'water', 'website', 'wheelchair', 'wholesale', 'vending_machine', 'charity', 'video:rental', 'self_service', 'computer:repair', 'car_parts', 'surface', 'resource', 'consulting', 'service:bicycle:parts', 'service:bicycle:repair', 'tractor:repair', 'tractor:sales', 'wetland', 'historic', 'school')
     GROUP BY "type", "id"
     --LIMIT 10000
  ) sub
  WHERE EXISTS (
                 SELECT 1
                 FROM unnest(tags) t
                 WHERE FALSE OR
                       t LIKE 'amenity=%' OR
                       --t LIKE 'building=%' OR
                       t LIKE 'club=%' OR
                       t LIKE 'craft=%' OR
                       t LIKE 'healthcare=%' OR
                       --t LIKE 'landuse=%' OR
                       t LIKE 'leisure=%' OR
                       t LIKE 'man_made=%' OR
                       --t LIKE 'natural=%' OR
                       t LIKE 'office=%' OR
                       t LIKE 'place=farm%' OR
                       --t LIKE 'place=plot%' OR
                       --t LIKE 'place=locality%' OR
                       --t LIKE 'place=hamlet%' OR
                       --t LIKE 'place=square%' OR
                       --t LIKE 'power=%' OR
                       t LIKE 'shop=%' OR
                       t LIKE 'tourism=%'
               )
) AS e
CROSS JOIN LATERAL (
  SELECT
    CASE
      WHEN t LIKE 'name=%' THEN 'name'
      WHEN t LIKE 'alt_name=%' THEN 'alt_name'
      WHEN t LIKE 'old_name=%' THEN 'old_name'
      WHEN t LIKE 'official_name=%' THEN 'official_name'
      WHEN t LIKE 'short_name=%' THEN 'short_name'
      WHEN t LIKE 'loc_name=%' THEN 'loc_name'
      WHEN t LIKE 'name:pt=%' THEN 'namept'
    END AS key,
    t AS name_val
  FROM unnest(e.tags) AS u(t)
) AS x
WHERE key IS NOT NULL;


-- Extract only unique names to be used as join table
DROP TABLE IF EXISTS pois.extracted_names_pois_from_osm_file_brazil_cleared_unique;
CREATE TABLE pois.extracted_names_pois_from_osm_file_brazil_cleared_unique AS
SELECT DISTINCT opc.name, opc.tags, opc.object_id
FROM pois.extracted_names_pois_from_osm_file_brazil_cleared opc
JOIN (
  SELECT "DSC_ESTABELECIMENTO"
  FROM public.dados_tipos_corrigidos
  GROUP BY "DSC_ESTABELECIMENTO"
) AS dtc
  ON dtc."DSC_ESTABELECIMENTO" = opc."name"
WHERE opc.name IN (
  SELECT name
  FROM pois.extracted_names_pois_from_osm_file_brazil_cleared
  GROUP BY name
  HAVING COUNT(*) = 1
);



SELECT *
FROM pois.extracted_names_pois_from_osm_file_brazil
WHERE "key" LIKE '%==%' OR "value" LIKE '%===%';


