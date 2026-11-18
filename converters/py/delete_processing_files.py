#!/usr/bin/env python3

import os
import sys


KEEP_CSV_FILES = [
    "final_addresses_to_osm.csv"
]

KEEP_ALL_SECTOR_FILES = [
    "final_addresses_to_osm.csv",
    "final_faces_8m.osm",
    "points_at_the_same_coords.osm",
]


def delete_csv_files(
    output_dir
):
    print(
        "\n=== DELETING CSV FILES ===\n"
    )

    for root, dirs, files in os.walk(
        output_dir
    ):
        for file in files:
            if not file.endswith(".csv"):
                continue

            if file in KEEP_CSV_FILES:
                print(
                    f"KEEP CSV: "
                    f"{os.path.join(root, file)}"
                )

                continue

            path = os.path.join(
                root,
                file
            )

            try:
                os.remove(path)

                print(
                    f"DELETED CSV: "
                    f"{path}"
                )

            except Exception as e:
                print(
                    f"ERROR deleting {path}"
                )

                print(e)


def delete_list_files(
    output_dir
):
    print(
        "\n=== DELETING LIST FILES ===\n"
    )

    for root, dirs, files in os.walk(
        output_dir
    ):
        for file in files:
            if not file.endswith(".list"):
                continue

            path = os.path.join(
                root,
                file
            )

            try:
                os.remove(path)

                print(
                    f"DELETED LIST: "
                    f"{path}"
                )

            except Exception as e:
                print(
                    f"ERROR deleting {path}"
                )

                print(e)


def clean_all_sector(
    output_dir
):
    all_sector_dir = os.path.join(
        output_dir,
        "all_sector"
    )

    if not os.path.exists(
        all_sector_dir
    ):
        print(
            f"\nWARNING: "
            f"all_sector not found: "
            f"{all_sector_dir}"
        )

        return

    print(
        "\n=== CLEANING ALL_SECTOR ===\n"
    )

    for file in os.listdir(
        all_sector_dir
    ):
        path = os.path.join(
            all_sector_dir,
            file
        )

        if file in KEEP_ALL_SECTOR_FILES:
            print(
                f"KEEP: {path}"
            )

            continue

        try:
            if os.path.isdir(path):
                continue

            os.remove(path)

            print(
                f"DELETED: {path}"
            )

        except Exception as e:
            print(
                f"ERROR deleting {path}"
            )

            print(e)


def main():
    if len(sys.argv) != 2:
        print(
            "Usage: python3 "
            "delete_processing_files.py "
            "cod_setor"
        )

        sys.exit(1)

    cod_setor = sys.argv[1]

    output_dir = os.path.join(
        "output",
        cod_setor
    )

    if not os.path.exists(
        output_dir
    ):
        print(
            f"ERROR: Output folder not found: "
            f"{output_dir}"
        )

        sys.exit(1)

    delete_csv_files(
        output_dir
    )

    delete_list_files(
        output_dir
    )

    clean_all_sector(
        output_dir
    )

    print(
        "\nCleanup completed."
    )


if __name__ == "__main__":
    main()
