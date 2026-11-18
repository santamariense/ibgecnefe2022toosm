#!/usr/bin/env python3
"""
Database Loader for missing_addr_suburb.geojson
Maps GeoJSON properties (item_count, name, possible_names) cleanly to PostGIS.
"""

import json
import os
import sys

import psycopg2
from psycopg2 import sql

# ============================================================
# CONFIG
# ============================================================

DB_CONFIG = {
    "dbname": "ibge_censo2022_addr_coord",
    "user": "postgres",
    "password": "postgres",
    "host": "localhost",
    "port": 5432
}

SCHEMA_NAME = "osm"
TABLE_NAME = "cnefe_addr_suburb_to_be_corrected"

INPUT_FILES = [
    "missing_addr_suburb.geojson"
]

# "name" is now an explicit, static column in our table definition.
# We keep it here so the dynamic property collector doesn't try to add it twice.
RESERVED_COLUMNS = {
    "id",
    "geom",
    "cod_setor",
    "name"
}


# ============================================================
# Helpers
# ============================================================

def infer_sql_type(value):
    if isinstance(value, bool):
        return "BOOLEAN"

    if isinstance(value, int):
        return "BIGINT"

    if isinstance(value, float):
        return "DOUBLE PRECISION"

    return "TEXT"


def collect_properties(features):
    properties = {}
    for feature in features:
        props = feature.get("properties", {})
        for key, value in props.items():
            if key in RESERVED_COLUMNS:
                continue

            if key not in properties and value is not None:
                properties[key] = infer_sql_type(value)

    return properties


def create_schema_if_not_exists(conn):
    with conn.cursor() as cur:
        cur.execute(
            sql.SQL("CREATE SCHEMA IF NOT EXISTS {}").format(
                sql.Identifier(SCHEMA_NAME)
            )
        )
    conn.commit()


def create_table_if_not_exists(conn, columns):
    with conn.cursor() as cur:
        column_defs = []
        for col_name, col_type in columns.items():
            if col_name in RESERVED_COLUMNS:
                continue

            column_defs.append(
                sql.SQL("{} {}").format(
                    sql.Identifier(col_name),
                    sql.SQL(col_type)
                )
            )

        query = sql.SQL("""
            CREATE TABLE IF NOT EXISTS {}.{} (
                id BIGSERIAL PRIMARY KEY,
                cod_setor TEXT NOT NULL,
                name TEXT,
                geom geometry(Geometry, 4326)
                {}
            )
        """).format(
            sql.Identifier(SCHEMA_NAME),
            sql.Identifier(TABLE_NAME),
            sql.SQL(
                ", " + ", ".join(
                    [c.as_string(conn) for c in column_defs]
                )
            ) if column_defs else sql.SQL("")
        )

        cur.execute(query)

        # ====================================================
        # Index
        # ====================================================
        cur.execute(
            sql.SQL("""
                CREATE INDEX IF NOT EXISTS {} ON {}.{} (
                    cod_setor
                )
            """).format(
                sql.Identifier(f"{TABLE_NAME}_cod_setor_idx"),
                sql.Identifier(SCHEMA_NAME),
                sql.Identifier(TABLE_NAME)
            )
        )

    conn.commit()


def add_missing_columns(conn, columns):
    with conn.cursor() as cur:
        for col_name, col_type in columns.items():
            if col_name in RESERVED_COLUMNS:
                continue

            query = sql.SQL("""
                ALTER TABLE {}.{}
                ADD COLUMN IF NOT EXISTS {} {}
            """).format(
                sql.Identifier(SCHEMA_NAME),
                sql.Identifier(TABLE_NAME),
                sql.Identifier(col_name),
                sql.SQL(col_type)
            )

            cur.execute(query)
    conn.commit()


def insert_features(conn, features, cod_setor, fallback_name):
    inserted = 0

    with conn.cursor() as cur:
        for feature in features:
            geometry = feature.get("geometry")
            if geometry is None:
                continue

            props = feature.get("properties", {})
            
            # Map the GeoJSON 'name' property value directly to our 'name' column
            suburb_name_value = props.get("name", fallback_name)

            properties = {}
            for key, value in props.items():
                if key in RESERVED_COLUMNS:
                    continue
                properties[key] = value

            # Will dynamically handle only 'item_count' and 'possible_names'
            columns = list(properties.keys())
            values = list(properties.values())
            geom_json = json.dumps(geometry)

            insert_columns = [
                sql.Identifier("cod_setor"),
                sql.Identifier("name"),
                sql.Identifier("geom")
            ]

            insert_placeholders = [
                sql.Placeholder(),
                sql.Placeholder(),
                sql.SQL("""
                    ST_SetSRID(
                        ST_GeomFromGeoJSON(%s),
                        4326
                    )
                """)
            ]

            for col in columns:
                insert_columns.append(sql.Identifier(col))
                insert_placeholders.append(sql.Placeholder())

            insert_query = sql.SQL("""
                INSERT INTO {}.{} (
                    {}
                )
                VALUES (
                    {}
                )
            """).format(
                sql.Identifier(SCHEMA_NAME),
                sql.Identifier(TABLE_NAME),
                sql.SQL(", ").join(insert_columns),
                sql.SQL(", ").join(insert_placeholders)
            )

            cur.execute(
                insert_query,
                [cod_setor, suburb_name_value, geom_json] + values
            )
            inserted += 1

    conn.commit()
    return inserted


def load_geojson(path):
    with open(path, "r", encoding="utf-8") as f:
        data = json.load(f)
    return data.get("features", [])


# ============================================================
# Main
# ============================================================

def main():
    if len(sys.argv) != 2:
        print("Usage: python3 load_unmatching_suburbs_to_database.py cod_setor")
        sys.exit(1)

    cod_setor = sys.argv[1]

    # ============================================================
    # Resolve paths
    # ============================================================
    script_dir = os.path.dirname(os.path.abspath(__file__))
    project_dir = os.path.dirname(script_dir)
    output_dir = os.path.join(project_dir, "output", cod_setor)

    # ============================================================
    # Validate files
    # ============================================================
    geojson_paths = []
    for filename in INPUT_FILES:
        path = os.path.join(output_dir, filename)
        if not os.path.isfile(path):
            print(f"File not found: {path}")
            continue
        geojson_paths.append(path)

    if not geojson_paths:
        print("Notice: No GeoJSON files found. Skipping database load.")
        return

    # ============================================================
    # Connect database
    # ============================================================
    conn = psycopg2.connect(**DB_CONFIG)

    # ============================================================
    # Ensure PostGIS
    # ============================================================
    with conn.cursor() as cur:
        cur.execute("CREATE EXTENSION IF NOT EXISTS postgis")
    conn.commit()

    # ============================================================
    # Create schema
    # ============================================================
    create_schema_if_not_exists(conn)

    total_inserted = 0

    # ============================================================
    # Process files
    # ============================================================
    for geojson_path in geojson_paths:
        print(f"Loading: {geojson_path}")

        features = load_geojson(geojson_path)
        if not features:
            print("No features found.")
            continue

        columns = collect_properties(features)

        create_table_if_not_exists(conn, columns)

        # ====================================================
        # Delete previous rows once
        # ====================================================
        if total_inserted == 0:
            with conn.cursor() as cur:
                cur.execute(
                    sql.SQL("""
                        DELETE FROM {}.{}
                        WHERE cod_setor = %s
                    """).format(
                        sql.Identifier(SCHEMA_NAME),
                        sql.Identifier(TABLE_NAME)
                    ),
                    [cod_setor]
                )
            conn.commit()

        add_missing_columns(conn, columns)

        fallback_name = "addr:suburb"

        inserted = insert_features(
            conn,
            features,
            cod_setor,
            fallback_name
        )

        total_inserted += inserted
        print(f"Inserted {inserted} features.")

    conn.close()

    print("\nFinished successfully.")
    print(f"Inserted {total_inserted} total features into {SCHEMA_NAME}.{TABLE_NAME}.")


if __name__ == "__main__":
    main()
