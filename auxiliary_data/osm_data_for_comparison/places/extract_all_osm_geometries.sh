#!/bin/bash

INPUT="places_and_admin_levels_and_landuse_brazil.osm"
CONFIG="osmconf.ini"

if [ ! -f "$CONFIG" ]; then
  echo "Missing osmconf.ini file. Please create it to define tags to extract."
  exit 1
fi

echo "Extracting points..."
ogr2ogr --config OSM_CONFIG_FILE "$CONFIG" -f "ESRI Shapefile" points.shp "$INPUT" points

echo "Extracting lines..."
ogr2ogr --config OSM_CONFIG_FILE "$CONFIG" -f "ESRI Shapefile" lines.shp "$INPUT" lines

echo "Extracting multilinestrings..."
ogr2ogr --config OSM_CONFIG_FILE "$CONFIG" -f "ESRI Shapefile" multilinestrings.shp "$INPUT" multilinestrings

echo "Extracting multipolygons..."
ogr2ogr --config OSM_CONFIG_FILE "$CONFIG" -f "ESRI Shapefile" multipolygons.shp "$INPUT" multipolygons

echo "Extraction complete. Files saved as:"
ls -1 *.shp

