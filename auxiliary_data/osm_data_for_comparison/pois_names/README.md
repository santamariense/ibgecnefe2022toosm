# OSM Tag Extractor

This script processes a large OpenStreetMap (`.osm`) file and extracts
object information into a CSV file.\
It scans through **nodes, ways, and relations** in the OSM file, and
identifies objects that contain at least one tag with `"name"` in its
key (like `name`, `loc_name`, `short_name`, etc).

When such an object is found, **all its tags** are exported to the CSV
file.

The output CSV contains four columns:

    type,id,key,value

-   **type** → `n` (node), `w` (way), or `r` (relation)\
-   **id** → the OSM object ID\
-   **key** → the tag key\
-   **value** → the tag value (with placeholders applied)

### Placeholders

Some characters are replaced during export to avoid breaking the CSV
format:

-   `,`  → `§§CM§§`
-   `"`  → `§§DQ§§`
-   `'`  → `§§SQ§§`
-   `\n` → `§§NL§§`

These should be **restored in the database** after importing.

### Example

For this input:

```xml
<node id='5448'>
  <tag k='name' v='Bla, la "a"'/>
  <tag k='amenity' v="children's school"/>
</node>
```

The output will be:

```
n,5448,name,Bla§§CM§§ la §§DQ§§a§§DQ§§. §§NL§§ Text at second line
n,5448,amenity,children§§SQ§§s school
```

### Restoring Placeholders in SQL

After importing the CSV into PostgreSQL, you can restore the original
characters with `UPDATE` statements:

```sql
UPDATE your_table
SET value = replace(value, '§§CM§§', ',');
```

```sql
UPDATE your_table
SET value = replace(value, '§§DQ§§', '"');
```

```sql
UPDATE your_table
SET value = replace(value, '§§SQ§§', '''');
```

```sql
UPDATE your_table
SET value = replace(value, '§§NL§§', '\n'); -- Or maybe just a space
```
Apply them in sequence to revert all placeholders back to their original
form.

### Purpose

The resulting CSV file will be used to try to **fill tags of POIs joined
by their names**, supporting data enrichment and quality improvement
tasks for the CNEFE 2022 /IBGE dataset.
