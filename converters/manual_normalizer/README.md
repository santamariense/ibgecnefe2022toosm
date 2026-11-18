# README

Create CSV files containing **ONLY** the rows that need to be corrected.

Each CSV file name must contain the corresponding `city_geocode`.

If a row is missing from the file, it means that row does **not** need correction.

## Folder Structure

### `normalize_logradouro`
Contains all `addr:place=*` and `addr:place=*` values that need to be corrected for the given `city_geocode`.

Example:

```text
normalize_logradouro/1234567.csv
```

---

### `normalize_addr_suburb`
Contains all `addr:suburb=*` values that need to be corrected for the given `city_geocode`. The CSV file has to contain 2 columns. The first column ("bairro") with the current name and the second column ("bairro_corrigido") with the corrected name.

Example:

```text
normalize_addr_suburb/1234567.csv
```
