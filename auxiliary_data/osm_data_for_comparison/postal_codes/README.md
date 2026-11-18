# OSM Data Extraction and Loading Workflow (Brazil)

This guide outlines the steps to download, convert, filter, extract, and load OpenStreetMap (OSM) data for Brazil using common open-source tools like `osmconvert`, `osmfilter`, `ogr2ogr`, and `PostgreSQL/PostGIS`.

---

## Step 1: Download OSM Data for Brazil

Use Geofabrik's internal mirror to get the latest `.pbf` file for Brazil:

```bash
wget -c https://osm-internal.download.geofabrik.de/south-america/brazil-latest-internal.osm.pbf
```

---

## Step 2: Convert `.pbf` to `.osm` (XML format)

Convert the downloaded `.pbf` file to the `.osm` format using `osmconvert`:

```bash
osmconvert brazil-latest-internal.osm.pbf -o=brazil-latest-internal.osm
```

---

## Step 3: Filter Only Highways and Places (`highway=*` and `place=*`)

Use `osmfilter` to extract only highway and place with postal_codes and its variations:

```bash
osmfilter brazil-latest-internal.osm --keep="( highway= or place= ) and ( postal_code= or postal_code:side:odd= or postal_code:side:even= or postal_code:left= or postal_code:right= or postal_code:forward= or postal_code:backward= )" > only_postal_codes_from_osm_brazil.osm
```

---

## Step 4: Configuration — `osmconf.ini`

### `osmconf.ini`

- **Purpose**: Config file used by `ogr2ogr` to define which tags/attributes to include when converting OSM data.
- **Editable**: Yes. You can modify this file to customize which tags are preserved during shapefile export.

---

## Step 5: Extract All Geometries to Shapefiles

### `extract_all_osm_geometries.sh`

- **Purpose**: Shell script to extract all geometry layers from the `.osm` file into ESRI Shapefiles using `ogr2ogr`.
- **Outputs**:
  - `points.shp`
  - `lines.shp`
  - `multilinestrings.shp`
  - `multipolygons.shp`
- **Depends on**: GDAL toolkit (with OSM driver)

#### How to Run:

```bash
chmod +x extract_all_osm_geometries.sh
./extract_all_osm_geometries.sh
```

---

## Step 6: Load Shapefiles into PostgreSQL/PostGIS

### `load_shps_to_psql.py`

- **Purpose**: Python script that loads the extracted `.shp` files into a PostgreSQL/PostGIS database.
- **Functionality**:
  - Connects to your PostGIS DB
  - Creates corresponding tables (`points`, `lines`, etc.)
  - Uses `ogr2ogr` internally to import shapefiles
- **Settings**: Make sure to configure database connection settings inside the script.

```bash
python3 load_shps_to_psql.py
```

---

## Step 7: Final SQL Adjustments

Run the final SQL query file in the database `only_postal_codes_from_osm_brazil`:

```sql
-- File: final_adjustments.sql
```

