# CSV to PostgreSQL Loading Workflow

This document describes the steps to process a CSV file, sanitize it, and load it into a PostgreSQL database using Linux bash and a custom script.

---

## 1. Save page as CSV

Save table as a CSV file.
Assume the file is named:

```
tipos_de_pontos_de_interesse_comunidade202510071829.csv
```

---

## 2. Open CSV and clean rows

Open the CSV in a text editor and remove all rows before the header:

---

## 3. Replace single quotes with a placeholder

To avoid issues with single quotes when loading into PostgreSQL, replace `'` with `§§SQ§§`:

```bash
sed -i "s/'/§§SQ§§/g" tipos_de_pontos_de_interesse_comunidade202510071829.csv
```

---

## 4. Set and run the load script

Copy `01_loadcsv2psql.py` into the folder, set it, then run it to load the CSV into PostgreSQL.

```bash
python3 01_loadcsv2psql.py
```

---

## 5. Restore single quotes in the database

After loading the table, replace the placeholder `§§SQ§§` back to `'` in the table and remove double blank spaces and spaces from the beginning and the end of the word.

