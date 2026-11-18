# POIs Extraction

**Note:** The effectiveness and quality of this step are strongly dependent on the quality of the **normalization and replacement dictionary** used earlier in the process.

## Detection Methodology

Points of Interest (POIs) were detected using the field `DSC_ESTABELECIMENTO`. The process followed the steps described below.

### 1. Extracting distinct POI values

All **distinct values** from the `DSC_ESTABELECIMENTO` field were extracted.

Each unique value represents one or more potential POIs that share the same **name and/or type** in the final dataset.

### 2. Community classification of POI types

A table was generated containing the **10,000 most frequent values** found in `DSC_ESTABELECIMENTO`. This table was then used to identify the corresponding **POI types**.

Members of the **Brazilian OpenStreetMap community** collaborated to classify these entries and determine the appropriate OSM tags.

The resulting table: `tipos_de_pontos_de_interesse_top_10mil_ocorrencias` was imported into the database using the script: `python3 src/py/01_loadcsv2psql.py` (See the usage instructions inside the Python script for details.)

### 3. Processing and organizing POI data

The SQL script: `/src/sql/handling_DSC_ESTABELECIMENTO.sql` is responsible for organizing and processing the POI data extracted from `DSC_ESTABELECIMENTO`.

#### 3.a Populating POI fields

The script: `/src/sql/populate_pois_table_fields.sql` is part of the `handling_DSC_ESTABELECIMENTO` workflow.

It contains the queries responsible for populating the POI table fields and identifying the appropriate **OpenStreetMap tags**.

During this stage, tags such as the following are detected and assigned when applicable:

-   `amenity`
-   `shop`
-   `craft`
-   `office`
-   and other relevant OSM tags
