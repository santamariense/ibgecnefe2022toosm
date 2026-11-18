#!/usr/bin/env python3

import os
import subprocess
import sys


def export_table_to_geojson(conn_params, table_name, city_geocode):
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

    filename += ".geojson"

    output_file = os.path.join(output_dir, filename)

    # Remove existing file
    if os.path.exists(output_file):
        os.remove(output_file)

    pg_connection = (
        f'PG:host={conn_params["host"]} '
        f'dbname={conn_params["dbname"]} '
        f'user={conn_params["user"]} '
        f'password={conn_params["password"]}'
    )

    cmd = [
        "ogr2ogr",
        "-overwrite",
        "-f",
        "GeoJSON",
        output_file,
        pg_connection,
        table_name
    ]

    try:
        subprocess.run(cmd, check=True)

        print(f"Exported {table_name} -> {output_file}")

    except subprocess.CalledProcessError as e:
        print("Error running ogr2ogr")
        print(e)
        sys.exit(1)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        print("Usage: python3 psql2geojson.py schema.table city_geocode")
        sys.exit(1)

    table_name = sys.argv[1]
    city_geocode = sys.argv[2]

    conn_params = {
        "host": "localhost",
        "dbname": "ibge_censo2022_addr_coord",
        "user": "postgres",
        "password": "postgres"
    }

    export_table_to_geojson(conn_params, table_name, city_geocode)
