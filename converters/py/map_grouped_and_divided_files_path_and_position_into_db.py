#!/usr/bin/env python3

import os
import sys
import gzip
import psycopg2

import pandas as pd
import geopandas as gpd

from shapely.geometry import (
    MultiPoint,
    box
)


DB_CONFIG = {
    "dbname": "ibge_censo2022_addr_coord",
    "user": "postgres",
    "password": "postgres",
    "host": "localhost",
    "port": 5432
}

SCHEMA_NAME = "webserver"
TABLE_NAME = "cnefe_files_mapped"


INPUT_FOLDERS = [
    {
        "type": "grouped_by_logradouro",
        "folder": (
            "grouped_by_logradouro/"
            "final_addresses_to_osm"
        )
    },
    {
        "type": "grouped_by_suburb",
        "folder": (
            "grouped_by_suburb/"
            "final_addresses_to_osm_matched_and_grouped_by_suburb"
        )
    }
]


def connect_db():
    return psycopg2.connect(
        **DB_CONFIG
    )


def create_table(conn):
    sql = f"""
    CREATE SCHEMA IF NOT EXISTS {SCHEMA_NAME};

    CREATE TABLE IF NOT EXISTS
    {SCHEMA_NAME}.{TABLE_NAME} (
        id BIGSERIAL PRIMARY KEY,
        cod_setor TEXT,
        file_name TEXT,
        grouped_into TEXT,
        source_type TEXT,
        item_count INTEGER,
        geom geometry(Polygon, 4326)
    );
    """

    with conn.cursor() as cur:
        cur.execute(sql)

    conn.commit()


def delete_existing_cod_setor(
    conn,
    cod_setor
):
    sql = f"""
    DELETE FROM
    {SCHEMA_NAME}.{TABLE_NAME}
    WHERE cod_setor = %s;
    """

    with conn.cursor() as cur:
        cur.execute(
            sql,
            (cod_setor,)
        )

    conn.commit()

    print(
        f"Deleted previous rows for "
        f"cod_setor={cod_setor}"
    )


def read_csv(csv_path):
    if csv_path.endswith(".gz"):
        with gzip.open(
            csv_path,
            "rt",
            encoding="utf-8"
        ) as f:
            return pd.read_csv(
                f,
                dtype=str
            )

    return pd.read_csv(
        csv_path,
        dtype=str
    )


def strip_known_extensions(path):
    while True:
        changed = False

        for ext in [
            ".gz",
            ".csv",
            ".osm",
            ".list"
        ]:
            if path.endswith(ext):
                path = path[:-len(ext)]
                changed = True

        if not changed:
            break

    return path


def load_grouped_into_mapping(
    output_dir
):
    mapping = {}

    suburb_folder = os.path.join(
        output_dir,
        "grouped_by_suburb",
        "final_addresses_to_osm_matched_and_grouped_by_suburb"
    )

    if not os.path.exists(suburb_folder):
        return mapping

    for root, dirs, files in os.walk(
        suburb_folder
    ):
        for file in sorted(files):
            if not (
                file.endswith(".list")
                or
                file.endswith(".list.gz")
            ):
                continue

            list_path = os.path.join(
                root,
                file
            )

            suburb_name = strip_known_extensions(
                os.path.relpath(
                    list_path,
                    suburb_folder
                )
            )

            print(
                f"Loading mapping from: "
                f"{list_path}"
            )

            try:
                if list_path.endswith(".gz"):
                    f = gzip.open(
                        list_path,
                        "rt",
                        encoding="utf-8"
                    )

                else:
                    f = open(
                        list_path,
                        "r",
                        encoding="utf-8"
                    )

                with f:
                    for line in f:
                        line = line.strip()

                        if not line:
                            continue

                        core_name = (
                            strip_known_extensions(
                                line
                            )
                        )

                        mapping[
                            core_name
                        ] = suburb_name

            except Exception as e:
                print(
                    f"ERROR reading list file: "
                    f"{list_path}"
                )

                print(e)

    print(
        f"Loaded "
        f"{len(mapping)} "
        f"grouped_into mappings"
    )

    return mapping


def build_geom(df):
    if (
        "lon" not in df.columns
        or
        "lat" not in df.columns
    ):
        return None

    df["lon"] = pd.to_numeric(
        df["lon"],
        errors="coerce"
    )

    df["lat"] = pd.to_numeric(
        df["lat"],
        errors="coerce"
    )

    df = df.dropna(
        subset=["lon", "lat"]
    )

    if len(df) == 0:
        return None

    points = gpd.points_from_xy(
        df["lon"],
        df["lat"]
    )

    multipoint = MultiPoint(
        list(points)
    )

    bounds = multipoint.bounds

    geom = box(*bounds)

    gdf = gpd.GeoSeries(
        [geom],
        crs="EPSG:4326"
    )

    gdf = gdf.to_crs(
        epsg=5880
    )

    geom = gdf.iloc[0]

    geom = geom.simplify(
        tolerance=50,
        preserve_topology=True
    )

    gdf = gpd.GeoSeries(
        [geom],
        crs="EPSG:5880"
    )

    gdf = gdf.to_crs(
        epsg=4326
    )

    return gdf.iloc[0].wkt


def insert_record(
    conn,
    cod_setor,
    file_name,
    grouped_into,
    source_type,
    item_count,
    geom_wkt
):
    sql = f"""
    INSERT INTO
    {SCHEMA_NAME}.{TABLE_NAME} (
        cod_setor,
        file_name,
        grouped_into,
        source_type,
        item_count,
        geom
    )
    VALUES (
        %s,
        %s,
        %s,
        %s,
        %s,
        ST_GeomFromText(%s, 4326)
    );
    """

    with conn.cursor() as cur:
        cur.execute(
            sql,
            (
                cod_setor,
                file_name,
                grouped_into,
                source_type,
                item_count,
                geom_wkt
            )
        )

    conn.commit()


def process_folder(
    conn,
    cod_setor,
    output_dir,
    source_type,
    relative_folder,
    grouped_into_mapping
):
    folder = os.path.join(
        output_dir,
        relative_folder
    )

    if not os.path.exists(folder):
        print(
            f"WARNING: Folder not found: "
            f"{folder}"
        )

        return

    for root, dirs, files in os.walk(
        folder
    ):
        for file in sorted(files):
            if not (
                file.endswith(".csv")
                or
                file.endswith(".csv.gz")
            ):
                continue

            csv_path = os.path.join(
                root,
                file
            )

            relative_path = os.path.relpath(
                csv_path,
                folder
            )

            file_name = (
                strip_known_extensions(
                    relative_path
                )
            )

            grouped_into = None

            if source_type == "grouped_by_logradouro":
                grouped_into = (
                    grouped_into_mapping.get(
                        file_name
                    )
                )

            print(
                f"Processing: "
                f"{csv_path}"
            )

            try:
                df = read_csv(csv_path)

                item_count = len(df)

                geom_wkt = build_geom(df)

                if geom_wkt is None:
                    print(
                        f"Skipping geometryless file: "
                        f"{csv_path}"
                    )

                    continue

                insert_record(
                    conn,
                    cod_setor,
                    file_name,
                    grouped_into,
                    source_type,
                    item_count,
                    geom_wkt
                )

                print(
                    f"Inserted: "
                    f"{file_name}"
                )

            except Exception as e:
                print(
                    f"ERROR processing "
                    f"{csv_path}"
                )

                print(e)


def main():
    if len(sys.argv) != 2:
        print(
            "Usage: python3 "
            "map_grouped_and_divided_files_path_and_position_into_db.py "
            "cod_setor"
        )

        sys.exit(1)

    cod_setor = sys.argv[1]

    output_dir = os.path.join(
        "output",
        cod_setor
    )

    if not os.path.exists(output_dir):
        print(
            f"ERROR: Output folder not found: "
            f"{output_dir}"
        )

        sys.exit(1)

    conn = connect_db()

    create_table(conn)

    delete_existing_cod_setor(
        conn,
        cod_setor
    )

    grouped_into_mapping = (
        load_grouped_into_mapping(
            output_dir
        )
    )

    for item in INPUT_FOLDERS:
        process_folder(
            conn,
            cod_setor,
            output_dir,
            item["type"],
            item["folder"],
            grouped_into_mapping
        )

    conn.close()

    print(
        "\nCompleted."
    )


if __name__ == "__main__":
    main()
