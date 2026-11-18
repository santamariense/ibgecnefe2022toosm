# Geocoding Processing Pipeline

This part of the project build addresses files for importing plus files that support it.

The pipeline orchestrates multiple SQL and Python processing steps, generating CSVs, GeoJSONs, OSM files, grouped outputs, validations, and compressed deliverables.

---

# Requirements

- Linux
- Python 3
- PostgreSQL/PostGIS
- Required Python dependencies installed
- Database properly configured

---

# Usage

## Initialize Processing Environment

Runs initial database preparation steps.

```bash
python3 main.py start
```

---

## Process a Sector

Runs the full geocoding and export pipeline for a single `COD_SETOR`.

```bash
python3 main.py geocode 4306924
```

Example:

```bash
python3 main.py geocode 3166600
```

---

## Finish Processing Environment

Runs cleanup/finalization SQL steps.

```bash
python3 main.py finish
```

---

# Batch Processing

You can process thousands of sectors automatically using a shell script.

Example:

```bash
./run_all.sh
```

This script can:
- process all sectors sequentially ordered by population ASC
- generate one log file per sector
- monitor execution time
- continue even if one sector fails

Generated logs:

```text
logs/3166600.log
logs/3507209.log
logs/5101209.log
...
```

---

# Monitoring Logs Live

Open another terminal tab/window and monitor logs in real time.

Recommended:

```bash
multitail -Q 1 'logs/*.log'
```

This automatically follows all log files in real time.

---

# Pipeline Overview

The pipeline includes steps such as:

- database preparation
- address extraction
- geometry processing
- highway/place matching
- validation
- normalization
- grouping by suburb/street
- OSM generation
- compression and cleanup

All steps are automatically orchestrated by `main.py`.

---

# Important Notes

- Some processing steps can be memory-intensive.
- Large sectors may take a long time to finish.
- Although the name of the geocode is cod_setor, the expected value is for the municipality (7-digit geocode)
- From ~1 minutes to ~8 hours to run each municipality depending on how large it is.

---

# Touched tables out of final_addresses_files schema

Every time the pipeline is run for a specific city, the following tables are automatically updated or created:

* **`osm.cnefe_addr_street_or_place_to_be_corrected`**: Lists all street and place names (addr:street=* and addr:place=*) from the selected city that require manual correction or normalization.
* **`osm.cnefe_addr_suburb_to_be_corrected`**: Lists all suburb (neighborhood, hamlet, and others) names from the selected city that require manual correction or normalization.
* **`webserver.cnefe_files_mapped`**: Logs the specific CNEFE source files that have been processed for that city.
