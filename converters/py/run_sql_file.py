#!/usr/bin/env python3

import os
import re
import sys
import psycopg2

# Configuration
DB_PARAMS = {
    "dbname": "ibge_censo2022_addr_coord",
    "user": "postgres",
    "password": "postgres",
    "host": "localhost",
    "port": 5432
}

#SQL_FOLDER = "sql"
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SQL_FOLDER = os.path.join(os.path.dirname(SCRIPT_DIR), "sql")


def load_sql_file(filepath):
    with open(filepath, "r", encoding="utf-8") as f:
        return f.read()


def apply_replacements(sql_text, replacements):
    for key, value in replacements.items():
        placeholder = "{{" + key + "}}"

        if placeholder not in sql_text:
            print(f"Warning: placeholder '{placeholder}' not found in SQL file.")
        else:
            print(f"Replacing {placeholder} -> {value}")

        sql_text = sql_text.replace(placeholder, value)

    return sql_text


def find_remaining_placeholders(sql_text):
    return sorted(set(re.findall(r"\{\{([^{}]+)\}\}", sql_text)))


def run_sql(sql_text):
    conn = psycopg2.connect(**DB_PARAMS)

    try:
        cur = conn.cursor()
        cur.execute(sql_text)
        conn.commit()
        cur.close()

        print("SQL executed successfully.")

    except Exception as e:
        conn.rollback()
        print("SQL execution failed:")
        print(e)

    finally:
        conn.close()


def main():
    if len(sys.argv) < 2:
        print("Usage:")
        print("   python3 run_sql_file.py sql_file.sql [key=value]")
        sys.exit(1)

    sql_filename = sys.argv[1]
    sql_filepath = os.path.join(SQL_FOLDER, sql_filename)

    if not os.path.isfile(sql_filepath):
        print(f"SQL file not found: {sql_filepath}")
        sys.exit(1)

    replacements = {}

    for arg in sys.argv[2:]:
        if "=" not in arg:
            print(f"Ignoring invalid argument: {arg}")
            continue

        key, value = arg.split("=", 1)
        replacements[key] = value

    print(f"Loading SQL file: {sql_filepath}")

    sql_text = load_sql_file(sql_filepath)

    if replacements:
        sql_text = apply_replacements(sql_text, replacements)

    remaining = find_remaining_placeholders(sql_text)

    if remaining:
        print("Warning: unresolved placeholders found:")
        for key in remaining:
            print(f"   - {{{{{key}}}}}")

    print("Executing SQL...")
    run_sql(sql_text)


if __name__ == "__main__":
    main()
