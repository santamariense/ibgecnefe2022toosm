# OSM Data Extraction and Loading Workflow

This part of the project provides a streamlined workflow to extract geometries from OpenStreetMap data and load them into a PostgreSQL/PostGIS database.

The workflow downloads Brazil OSM data directly from Geofabrik, filters only the required features (`place`, `admin_level`, `landuse`, and `boundary`), extracts geometries into shapefiles, and imports them into PostGIS.

---

# Requirements

Install the required tools:

```bash
sudo apt install osmctools osmium-tool gdal-bin python3-gdal
```

You will also need:
- PostgreSQL
- PostGIS
- Python 3
- `psycopg2`

---

# Workflow Overview

## Step 1 — Download Brazil OSM Data

Download the latest Brazil extract from Geofabrik:

```bash
wget -c https://osm-internal.download.geofabrik.de/south-america/brazil-latest-internal.osm.pbf
```

---

## Step 2 — Convert `.pbf` to `.osm`

Convert the downloaded PBF into XML OSM format:

```bash
osmconvert brazil-latest-internal.osm.pbf -o=brazil-latest-internal.osm
```

---

## Step 3 — Filter Desired Features

Extract only the required OSM objects.

### Extract `place=*`

```bash
osmfilter brazil-latest-internal.osm --keep="place= and name=" > places.osm
```

### Extract `admin_level=*`

```bash
osmfilter brazil-latest-internal.osm --keep="admin_level= and name=" > admin_level.osm
```

### Extract `landuse=*`

```bash
osmfilter brazil-latest-internal.osm --keep="landuse= and name=" > landuse.osm
```

### Extract `boundary=*`

```bash
osmfilter brazil-latest-internal.osm --keep="boundary= and name=" > boundary.osm
```

---

## Step 4 — Merge Filtered Files

Merge all filtered OSM files into a single file:

```bash
osmconvert \
    admin_level.osm \
    boundary.osm \
    landuse.osm \
    places.osm \
    --merge-versions \
    -o=places_and_admin_levels_and_landuse_brazil.osm
```

---

## Step 5 — Extract Geometry Layers

Run the extraction script:

```bash
chmod +x extract_all_osm_geometries.sh
./extract_all_osm_geometries.sh
```

This script extracts the following geometry layers using `ogr2ogr`:

- points
- lines
- multilinestrings
- multipolygons

The output is saved as ESRI Shapefiles.

---

## Step 6 — Load Shapefiles into PostgreSQL/PostGIS

Run:

```bash
python3 load_shps_to_psql.py
```

This script:
- connects to PostgreSQL/PostGIS
- creates geometry tables
- imports shapefiles into PostGIS

---

## Step 7 — Run Final SQL Adjustments

Run the SQL file:

```text
final_adjustments.sql
```

inside the PostgreSQL database.

---

# Files Overview

## `brazil-latest-internal.osm.pbf`

- Source: Geofabrik internal mirror
- Format: PBF
- Contains: Full Brazil OSM extract

---

## `brazil-latest-internal.osm`

- Converted XML version of the Brazil extract
- Generated using `osmconvert`

---

## `places.osm`

Contains OSM features with:
- `place=*`
- `name=*`

---

## `admin_level.osm`

Contains OSM features with:
- `admin_level=*`
- `name=*`

---

## `landuse.osm`

Contains OSM features with:
- `landuse=*`
- `name=*`

---

## `boundary.osm`

Contains OSM features with:
- `boundary=*`
- `name=*`

---

## `places_and_admin_levels_and_landuse_brazil.osm`

Merged OSM file containing:
- places
- administrative boundaries
- landuse
- boundaries

Used as the input source for geometry extraction.

---

## `extract_all_osm_geometries.sh`

Shell script that extracts geometry layers from the merged OSM file into ESRI Shapefiles using GDAL/OGR.

### Extracted layers

- points
- lines
- multilinestrings
- multipolygons

### Uses

- `ogr2ogr`
- `osmconf.ini`

---

## `osmconf.ini`

GDAL OSM configuration file used to define:
- which tags are preserved
- how attributes are extracted

You can customize this file to keep additional OSM tags.

---

## `load_shps_to_psql.py`

Python script that imports shapefiles into PostgreSQL/PostGIS.

### Expected behavior

- connects to PostgreSQL
- creates tables automatically
- imports shapefiles using `ogr2ogr`
- preserves geometry types

---

# Result

At the end of the workflow:

- OSM data is filtered and merged
- geometries are extracted into shapefiles
- shapefiles are imported into PostgreSQL/PostGIS
- data becomes queryable with SQL and spatial operations

---

# Notes

- Processing the full Brazil extract requires significant disk space and RAM.
- The merged `.osm` file can become very large.
- `ogr2ogr` may take considerable time to process large OSM files.
- If memory usage becomes too high, consider splitting the workflow by state or region.

---

# Useful References

- OSMConvert:
  https://wiki.openstreetmap.org/wiki/Osmconvert

- OSMFilter:
  https://wiki.openstreetmap.org/wiki/Osmfilter

- GDAL OSM Driver:
  https://gdal.org/drivers/vector/osm.html

- Geofabrik Downloads:
  https://download.geofabrik.de/

