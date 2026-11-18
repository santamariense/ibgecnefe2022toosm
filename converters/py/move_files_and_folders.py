#!/usr/bin/env python3

import os
import sys
import shutil


ALL_SECTOR_ITEMS = [
    "all_highways_with_names.geojson",
    "all_places_with_names.geojson",
    "final_addresses_to_osm.csv",
    "final_faces_8m.csv",
    "final_faces_8m_geom.geojson",
    "final_faces_8m.osm",
    "final_original_plus_intermediate_data.csv",
    "final_tracked_moved_point.csv",
    "list_of_addr_suburb.csv",
    "missing_addr_place.geojson",
    "missing_addr_street.geojson",
    "missing_addr_suburb.geojson",
    "points_at_the_same_coords.csv",
    "points_at_the_same_coords.osm"
]

GROUPED_BY_SUBURB_ITEMS = [
    "final_addresses_to_osm_matched_and_grouped_by_suburb",
    "final_faces_8m_matched_and_grouped_by_suburb",
    "final_original_plus_intermediate_data_matched_and_grouped_by_suburb",
    "final_tracked_moved_point_matched_and_grouped_by_suburb",
]

GROUPED_BY_LOGRADOURO_ITEMS = [
    "final_addresses_to_osm",
    "final_faces_8m",
    "final_original_plus_intermediate_data",
    "final_tracked_moved_point",
]


def move_item(
    source_path,
    target_dir
):
    if not os.path.exists(source_path):
        print(
            f"WARNING: Not found: "
            f"{source_path}"
        )

        return

    os.makedirs(
        target_dir,
        exist_ok=True
    )

    target_path = os.path.join(
        target_dir,
        os.path.basename(source_path)
    )

    # remove old target if exists
    if os.path.exists(target_path):
        if os.path.isdir(target_path):
            shutil.rmtree(target_path)

        else:
            os.remove(target_path)

    shutil.move(
        source_path,
        target_path
    )

    print(
        f"Moved: {source_path}"
    )

    print(
        f"   -> {target_path}"
    )


def organize_output(
    cod_setor
):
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

    all_sector_dir = os.path.join(
        output_dir,
        "all_sector"
    )

    grouped_by_suburb_dir = os.path.join(
        output_dir,
        "grouped_by_suburb"
    )

    grouped_by_logradouro_dir = os.path.join(
        output_dir,
        "grouped_by_logradouro"
    )

    os.makedirs(
        all_sector_dir,
        exist_ok=True
    )

    os.makedirs(
        grouped_by_suburb_dir,
        exist_ok=True
    )

    os.makedirs(
        grouped_by_logradouro_dir,
        exist_ok=True
    )

    print("\n=== MOVING ALL_SECTOR ITEMS ===\n")

    for item in ALL_SECTOR_ITEMS:
        source_path = os.path.join(
            output_dir,
            item
        )

        move_item(
            source_path,
            all_sector_dir
        )

    print(
        "\n=== MOVING GROUPED_BY_SUBURB ITEMS ===\n"
    )

    for item in GROUPED_BY_SUBURB_ITEMS:
        source_path = os.path.join(
            output_dir,
            item
        )

        move_item(
            source_path,
            grouped_by_suburb_dir
        )

    print(
        "\n=== MOVING GROUPED_BY_LOGRADOURO ITEMS ===\n"
    )

    for item in GROUPED_BY_LOGRADOURO_ITEMS:
        source_path = os.path.join(
            output_dir,
            item
        )

        move_item(
            source_path,
            grouped_by_logradouro_dir
        )

    print("\nOrganization completed.")


def main():
    if len(sys.argv) != 2:
        print(
            "Usage: python3 "
            "move_files_and_folders.py "
            "cod_setor"
        )

        sys.exit(1)

    cod_setor = sys.argv[1]

    organize_output(
        cod_setor
    )


if __name__ == "__main__":
    main()
