
-- Create schema if not exists
CREATE SCHEMA IF NOT EXISTS osm;

-- Create spatial indexes
CREATE INDEX IF NOT EXISTS idx_urban_areas_geom ON ibge.urban_areas USING GIST (geom);

-- Address points with geometry in meters + urban/rural classification
   -- Extimated time to run: 50 min
DROP TABLE IF EXISTS osm.cnefe_domiciles;
CREATE TABLE osm.cnefe_domiciles AS
SELECT
    d."COD_UNICO_ENDERECO",
    -- Geometry in EPSG 5880
    ST_Transform(
        ST_SetSRID(
            ST_MakePoint(d."LONGITUDE", d."LATITUDE"),
            4326
        ),
        5880
    ) AS geom_5880,
    -- Geometry in WGS84
    ST_SetSRID(
        ST_MakePoint(d."LONGITUDE", d."LATITUDE"),
        4326
    ) AS geom_4326,
    -- Urban / Rural classification
    CASE 
        WHEN ua.gid IS NOT NULL THEN 'urban'
        ELSE 'rural'
    END AS "zone"
FROM public.dados_tipos_corrigidos d
-- Spatial join with urban areas
LEFT JOIN ibge.urban_areas ua
    ON ST_Intersects(
        ST_SetSRID(
            ST_MakePoint(d."LONGITUDE", d."LATITUDE"),
            4326
        ),
        ua.geom
    )
WHERE d."LATITUDE" IS NOT NULL
  AND d."LONGITUDE" IS NOT NULL
  AND d."NOM_TITULO_SEGLOGR" NOT IN (
        'ACUDE', 'AFLUENTE', 'ARROIO', 'BAIA', 'BALNEARIO', 'BARRAGEM', 'CAIS', 'CANAL', 'CORREGO', 'IGARAPE', 'ILHA',
        'LAGO', 'LAGOA', 'LAGOINHA', 'MANANCIAL', 'MANGUE', 'ORLA', 'PALAFITA', 'PANTANO', 'PRAIA', 
        'REPRESA', 'RIACHAO', 'RIACHO', 'RIBEIRAO', 'RIO', 'SANGA'
  );


-- Import OSM data | all type:way highway=* in Brazil
CREATE EXTENSION IF NOT EXISTS dblink;
DROP TABLE IF EXISTS osm.highways_on_osm_all_geometries;
CREATE TABLE osm.highways_on_osm_all_geometries AS
SELECT *
FROM dblink(
    'dbname=brazil_20260305t212040z', --'dbname=only_highways_from_osm_brazil',
    'SELECT highway, way AS geom FROM public.osm_highways'
) AS t(
    highway TEXT,
    geom GEOMETRY
);


-- Highways projected to metric CRS
DROP TABLE IF EXISTS osm.highways_in_meters;
CREATE TABLE osm.highways_in_meters AS
SELECT
    highway,
    ST_Transform(geom, 5880) AS geom_5880
FROM osm.highways_on_osm_all_geometries;

-- Create spatial indexes
CREATE INDEX IF NOT EXISTS idx_cnefe_domiciles_geom_5880 ON osm.cnefe_domiciles USING GIST (geom_5880);
CREATE INDEX IF NOT EXISTS idx_highways_in_meters_geom_5880 ON osm.highways_in_meters USING GIST (geom_5880);


-- Distance from each domicile to nearest highway
   /* Used approach:
   -- Distance from each domicile to nearest highway using KNN + LATERAL
   -- Why this is optimal:
   -- <-> uses the GiST index -> avoids full table scan
   -- LIMIT 1 -> returns only the nearest highway
   -- LATERAL -> executes efficiently per row
   -- ST_Distance -> computed only once (after nearest is found)
   */
   -- Extimated time to run: 20 min
DROP TABLE IF EXISTS osm.cnefe_domicile_distance_to_osm_highways;
CREATE TABLE osm.cnefe_domicile_distance_to_osm_highways AS
SELECT
    a."COD_UNICO_ENDERECO",
    a."zone",
    ROUND(ST_Distance(a.geom_5880, h.geom_5880))::INTEGER AS distance_meters,
    a.geom_4326 AS geom
    --h.highway,
FROM osm.cnefe_domiciles a
LEFT JOIN LATERAL (
    SELECT
        --highway,
        geom_5880
    FROM osm.highways_in_meters h
    ORDER BY a.geom_5880 <-> h.geom_5880
    LIMIT 1
) h ON TRUE;


--====================================================================
-- Drop temparary indexes and tables : BEGIN
--====================================================================

   -- DROP spatial indexes
   DROP INDEX IF EXISTS osm.idx_cnefe_domiciles_geom;
   DROP INDEX IF EXISTS osm.idx_highways_in_meters_geom;
   DROP INDEX IF EXISTS idx_urban_areas_geom;

   -- DROP temporary/intermediary tables
   DROP TABLE IF EXISTS osm.cnefe_domiciles;
   DROP TABLE IF EXISTS osm.highways_in_meters;

--====================================================================
-- Drop temparary indexes and tables : END
--====================================================================



--====================================================================
-- Create data for final uses
--====================================================================


-- Unmapped areas: domiciles farther than _  km from highways | Clustered into regions using DBSCAN + Convex Hull
   -- Adapt this code to your needs
DROP TABLE IF EXISTS osm.missing_highway_geometries_200mto5km_clusters_urban;
CREATE TABLE osm.missing_highway_geometries_200mto5km_clusters_urban AS
WITH far_points AS (
    SELECT
        "COD_UNICO_ENDERECO",
        distance_meters,
        geom
    FROM osm.cnefe_domicile_distance_to_osm_highways
    WHERE "zone" = 'urban'
      AND distance_meters > 200 AND distance_meters <= 5000
),
clustered AS (
    SELECT
        *,
        ST_ClusterDBSCAN(
            ST_Transform(geom, 5880), -- meters
            eps := 1000,
            minpoints := 1
        ) OVER () AS cluster_id
    FROM far_points
),
aggregated AS (
    SELECT
        cluster_id,
        COUNT(*) AS total_points,
        AVG(distance_meters)::INTEGER AS avg_distance,
        MAX(distance_meters) AS max_distance,
        ST_Collect(geom) AS geom_collection
    FROM clustered
    WHERE cluster_id IS NOT NULL
    GROUP BY cluster_id
),
final_geoms AS (
    SELECT
        cluster_id,
        total_points,
        avg_distance,
        max_distance,

        CASE
            WHEN total_points = 1 THEN
                ST_Transform(
                    ST_Expand(
                        ST_Transform(geom_collection, 5880),
                        200
                    ),
                    4326
                )
            ELSE
                ST_ConvexHull(geom_collection)
        END AS geom
    FROM aggregated
)
SELECT
    cluster_id,
    total_points,
    avg_distance,
    max_distance,
    geom,
    -- OSM link centered on centroid, zoom level 17
    'https://www.openstreetmap.org/#map=17/' ||
    ST_Y(ST_Centroid(geom)) || '/' ||
    ST_X(ST_Centroid(geom)) AS osm_link
FROM final_geoms
WHERE total_points > 5
ORDER BY total_points DESC, avg_distance DESC;





-- Visualize results / TESTS
SELECT * FROM osm.missing_highway_geometries_200mto3km_clusters_urban











