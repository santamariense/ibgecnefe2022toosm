import psycopg2

# ==============================================
# CONFIGURATION
# ==============================================
db_name = "ibge_censo2022_addr_coord"
hostname_address = "localhost"
db_username = "postgres"
db_password = "postgres"
output_sql_file = "generated_updates_from_top10kplus_table.sql"
table_name = "pois.attachable_table"
placeholder = "*******"

# ==============================================
# CONNECT TO DATABASE
# ==============================================
conn = psycopg2.connect(
    dbname=db_name,
    user=db_username,
    password=db_password,
    host=hostname_address
)
cursor = conn.cursor()

# ==============================================
# FETCH COLUMN NAMES
# ==============================================
cursor.execute(f"""
    SELECT column_name
    FROM information_schema.columns
    WHERE table_schema = '{table_name.split('.')[0]}' 
      AND table_name = '{table_name.split('.')[-1]}';
""")
all_columns = [row[0] for row in cursor.fetchall()]

# ==============================================
# DETERMINE COLUMNS TO GROUP BY
# ==============================================
group_columns = [
    col for col in all_columns
    if col not in ["DSC_ESTABELECIMENTO", "name", "description"]
    and not col.startswith("NOT_A_TAG:_")
]

# ==============================================
# FETCH GROUPED DATA
# ==============================================
group_columns_sql = ", ".join([f'"{col}"' for col in group_columns])

query = f"""
SELECT {group_columns_sql}, array_agg("DSC_ESTABELECIMENTO") AS dsc_array
FROM {table_name}
WHERE "NOT_A_TAG:_applied_replacements" IS NOT NULL
GROUP BY {group_columns_sql}
ORDER BY array_length(array_agg("DSC_ESTABELECIMENTO"), 1) DESC;
"""

cursor.execute(query)
rows = cursor.fetchall()
columns = [desc[0] for desc in cursor.description]

# ==============================================
# WRITE UPDATE STATEMENTS TO FILE
# ==============================================
with open(output_sql_file, "w", encoding="utf-8") as f:
    for row in rows:
        data = dict(zip(columns, row))
        non_null_columns = [col for col in group_columns if data[col] is not None]
        if not non_null_columns:
            continue

        # RULE comment
        dsc_values = data["dsc_array"]
        dsc_values_clean = [str(d).strip().upper().replace("'", "") for d in dsc_values if d]
        rule_comment = "-- #RULE: {} -> {} --".format(
            "|".join(dsc_values_clean),
            " | ".join(f"{col}={data[col]}" for col in non_null_columns)
        )

        set_clauses = []
        for col in non_null_columns:
            value = str(data[col]).replace("'", "''")

            # Replace 'yes' with new value directly
            set_clause = f'''{col} = CASE
    WHEN {col} IS NULL THEN '{value}'
    WHEN {col} = 'yes' THEN '{value}'
    WHEN NOT('{value}' = ANY(string_to_array({col}, ';'))) THEN {col} || ';{value}'
    ELSE {col}
END'''
            set_clauses.append(set_clause)

        # Append NOT_A_TAG:_applied_replacements (always with placeholder)
        set_clauses.append(f'''"NOT_A_TAG:_applied_replacements" = CASE
    WHEN "NOT_A_TAG:_applied_replacements" IS NULL THEN '{placeholder}'
    WHEN NOT('{placeholder}' = ANY(string_to_array("NOT_A_TAG:_applied_replacements", ';'))) THEN "NOT_A_TAG:_applied_replacements" || ';{placeholder}'
    ELSE "NOT_A_TAG:_applied_replacements"
END''')

        set_clause_sql = ",\n    ".join(set_clauses)
        dsc_where = f"('{placeholder}' = ANY(string_to_array(unaccent(upper(\"NOT_A_TAG:_formatted_dsc_estabelecimento\")), ' ')))"

        sql = f"""{rule_comment}
UPDATE {table_name}
SET {set_clause_sql}
-- SELECT DISTINCT "NOT_A_TAG:_formatted_dsc_estabelecimento" FROM pois.attachable_table -- (Keep this line for tests)
WHERE ("NOT_A_TAG:_applied_replacements" IS NULL OR TRIM("NOT_A_TAG:_applied_replacements") NOT ILIKE 'tabela10mil+:comunidade%')
AND ({dsc_where});
"""
        f.write(sql + "\n")

print(f"SQL file generated: {output_sql_file}")
print(f"Total statements: {len(rows)}")

cursor.close()
conn.close()

