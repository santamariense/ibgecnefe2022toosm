#!/usr/bin/env python3

import os
import sys
import glob
import shutil

import pandas as pd


MATCH_SUFFIXES = [
    "_matchaddrstreet",
    "_matchaddrplace"
]

UNMATCH_SUFFIXES = [
    "_unmatchaddrstreet",
    "_unmatchaddrplace"
]


TARGET_FOLDERS = [
    "final_addresses_to_osm",
    "final_faces_8m",
    "final_original_plus_intermediate_data",
    "final_tracked_moved_point",
]


def get_project_dir():
    script_dir = os.path.dirname(
        os.path.abspath(__file__)
    )

    return os.path.dirname(
        script_dir
    )


def is_match_file(filename):
    return any(
        suffix in filename
        for suffix in MATCH_SUFFIXES
    )


def is_unmatch_file(filename):
    return any(
        suffix in filename
        for suffix in UNMATCH_SUFFIXES
    )


def extract_suburb(filename):
    """
    Example:
    faxinaldosoturno_centro_0001ruax_00010nodes_matchaddrstreet.csv

    suburb = centro
    """

    name = filename.replace(
        ".csv",
        ""
    )

    parts = name.split("_")

    if len(parts) < 2:
        return None

    return parts[1]


def ensure_dirs(grouped_dir, unmatched_dir):
    # Drop existing grouped folder
    if os.path.exists(grouped_dir):
        shutil.rmtree(grouped_dir)

    os.makedirs(
        grouped_dir,
        exist_ok=True
    )

    os.makedirs(
        unmatched_dir,
        exist_ok=True
    )


def write_joined_files_list(
    output_list_file,
    files
):
    """
    Creates a .list file side-by-side with
    the grouped CSV containing all joined
    file names.
    """

    with open(
        output_list_file,
        "w",
        encoding="utf-8"
    ) as f:
        for csv_file in sorted(files):
            f.write(
                os.path.basename(csv_file)
            )

            f.write("\n")

    print(
        f"Saved {output_list_file}"
    )


def group_matched_files(
    csv_files,
    grouped_dir,
    source_folder_name
):
    suburb_groups = {}

    for csv_file in csv_files:
        filename = os.path.basename(
            csv_file
        )

        if not is_match_file(filename):
            continue

        suburb = extract_suburb(
            filename
        )

        if suburb is None:
            continue

        if suburb not in suburb_groups:
            suburb_groups[suburb] = []

        suburb_groups[suburb].append(
            csv_file
        )

    for suburb, files in sorted(
        suburb_groups.items()
    ):
        print(
            f"[{source_folder_name}] "
            f"Grouping suburb: {suburb}"
        )

        dfs = []

        for csv_file in files:
            try:
                df = pd.read_csv(
                    csv_file,
                    dtype=str
                )

                dfs.append(df)

            except Exception as e:
                print(
                    f"ERROR reading {csv_file}"
                )

                print(e)

        if len(dfs) == 0:
            continue

        merged_df = pd.concat(
            dfs,
            ignore_index=True
        )

        # Remove duplicated rows only for:
        # - final_tracked_moved_point
        # - final_faces_8m
        if source_folder_name in [
            "final_tracked_moved_point",
            "final_faces_8m"
        ]:
            before = len(merged_df)

            merged_df = merged_df.drop_duplicates()

            after = len(merged_df)

            removed = before - after

            print(
                f"[{source_folder_name}] "
                f"Removed {removed} duplicated rows"
            )

        output_csv = os.path.join(
            grouped_dir,
            f"{suburb}.csv"
        )

        merged_df.to_csv(
            output_csv,
            index=False
        )

        print(
            f"Saved {output_csv}"
        )

        # ---------------------------------------
        # NEW FEATURE:
        # Create a .list file side-by-side
        # with the grouped CSV file containing
        # all source filenames joined.
        # ---------------------------------------

        output_list_file = os.path.join(
            grouped_dir,
            f"{suburb}.list"
        )

        write_joined_files_list(
            output_list_file,
            files
        )


def copy_unmatched_files(
    csv_files,
    unmatched_dir
):
    for csv_file in csv_files:
        filename = os.path.basename(
            csv_file
        )

        if not is_unmatch_file(
            filename
        ):
            continue

        target_csv = os.path.join(
            unmatched_dir,
            filename
        )

        shutil.copy2(
            csv_file,
            target_csv
        )

        print(
            f"Copied {target_csv}"
        )

        osm_file = csv_file.replace(
            ".csv",
            ".osm"
        )

        if os.path.exists(osm_file):
            target_osm = os.path.join(
                unmatched_dir,
                os.path.basename(
                    osm_file
                )
            )

            shutil.copy2(
                osm_file,
                target_osm
            )

            print(
                f"Copied {target_osm}"
            )


def process_folder(
    project_dir,
    cod_setor,
    folder_name
):
    print(
        "\n=================================================="
    )

    print(
        f"PROCESSING FOLDER: {folder_name}"
    )

    print(
        "==================================================\n"
    )

    output_dir = os.path.join(
        project_dir,
        "output",
        cod_setor
    )

    input_dir = os.path.join(
        output_dir,
        folder_name
    )

    grouped_dir = os.path.join(
        output_dir,
        f"{folder_name}_matched_and_grouped_by_suburb"
    )

    unmatched_dir = os.path.join(
        grouped_dir,
        "_unmatched"
    )

    if not os.path.exists(input_dir):
        print(
            f"WARNING: Input folder does not exist:"
        )

        print(input_dir)

        return

    ensure_dirs(
        grouped_dir,
        unmatched_dir
    )

    csv_files = glob.glob(
        os.path.join(
            input_dir,
            "*.csv"
        )
    )

    group_matched_files(
        csv_files,
        grouped_dir,
        folder_name
    )

    copy_unmatched_files(
        csv_files,
        unmatched_dir
    )


def main(cod_setor):
    project_dir = get_project_dir()

    for folder_name in TARGET_FOLDERS:
        process_folder(
            project_dir,
            cod_setor,
            folder_name
        )


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(
            "Usage: python3 group_by_suburb.py cod_setor"
        )

        sys.exit(1)

    cod_setor = sys.argv[1]

    main(cod_setor)
