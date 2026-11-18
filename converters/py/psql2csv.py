#!/usr/bin/env python3

import os
import psycopg2
import sys


def export_table_to_csv(conn_params, table_name, city_geocode):
    conn = psycopg2.connect(**conn_params)
    cur = conn.cursor()

    # Script directory
    script_dir = os.path.dirname(os.path.abspath(__file__))

    # Project root (father of py/)
    project_dir = os.path.dirname(script_dir)

    # Output folder
    output_dir = os.path.join(project_dir, "output", city_geocode)

    # Create folder if it does not exist
    os.makedirs(output_dir, exist_ok=True)

    # Use last part of schema.table as filename
    filename = table_name.split(".")[-1]

    # Remove trailing _{city_geocode} from filename
    suffix = f"_{city_geocode}"

    if filename.endswith(suffix):
        filename = filename[:-len(suffix)]

    filename += ".csv"

    output_file = os.path.join(output_dir, filename)

    copy_sql = f"""
        COPY {table_name}
        TO STDOUT
        WITH (
            FORMAT CSV,
            HEADER,
            DELIMITER ',',
            QUOTE '"',
            FORCE_QUOTE *
        )
    """

    with open(output_file, "w", encoding="utf-8", newline="") as f:
        cur.copy_expert(copy_sql, f)

    cur.close()
    conn.close()

    print(f"Exported {table_name} -> {output_file}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        print("Usage: python3 psql2csv.py schema.table city_geocode")
        sys.exit(1)

    table_name = sys.argv[1]
    city_geocode = sys.argv[2]

    conn_params = {
        "host": "localhost",
        "dbname": "ibge_censo2022_addr_coord",
        "user": "postgres",
        "password": "postgres"
    }

    export_table_to_csv(conn_params, table_name, city_geocode)
