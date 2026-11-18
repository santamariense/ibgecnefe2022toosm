#!/bin/bash

# Make it executable: chmod +x extract_localidades_by_municipalities_as_geojson.sh
# Execute it by running .\extract_localidades_by_municipalities_as_geojson.sh


# 1. Create the target directory
mkdir -p localidades

# 2. Fetch the sectors list
SECTORS=$(psql -h localhost -U postgres -d ibge_censo2022_addr_coord -t -A -c \
  "SELECT DISTINCT cod_setor FROM osm.missing_places_on_osm WHERE place IS NOT NULL AND cod_setor IS NOT NULL;")

# 3. Loop and export
for sector in $SECTORS; do
  echo "Exporting municipality: $sector"
  
  # Using double quotes for the -sql argument so Bash can read $sector,
  # but wrapping the sector value in single quotes for PostgreSQL.
  ogr2ogr -f "GeoJSON" "localidades/${sector}.geojson" \
    "PG:host=localhost dbname=ibge_censo2022_addr_coord user=postgres password=postgres" \
    -sql "SELECT name, place, 'CNEFE 2022 / IBGE'::text AS source, ST_SetSRID(ST_Centroid(geom), 4326)::geometry AS geom FROM osm.missing_places_on_osm WHERE place IS NOT NULL AND cod_setor = '$sector'"

  # 4. Compress if successful
  if [ -s "localidades/${sector}.geojson" ]; then
    gzip -f "localidades/${sector}.geojson"
  else
    echo " Error: Failed to generate data for municipality ${sector}"
  fi
done
