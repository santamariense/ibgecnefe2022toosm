#!/usr/bin/env python3

import csv
import os
import re
import shutil
import sys
import unicodedata

import pandas as pd


UNIQUE_FIELD = "IBGE:COD_UNICO_ENDERECO"
SUBURB_FIELD = "addr:suburb"


def slugify(text):
    if text is None:
        return "null"

    text = str(text).strip()

    if text == "":
        return "empty"

    text = unicodedata.normalize(
        "NFD",
        text
    )

    text = "".join(
        c for c in text
        if unicodedata.category(c) != "Mn"
    )

    text = text.lower()

    text = re.sub(
        r"[^a-z0-9]+",
        "_",
        text
    )

    text = text.strip("_")

    if text == "":
        return "unknown"

    return text


def get_paths(cod_setor):
    script_dir = os.path.dirname(
        os.path.abspath(__file__)
    )

    project_dir = os.path.dirname(
        script_dir
    )

    output_dir = os.path.join(
        project_dir,
        "output",
        cod_setor
    )

    csv_file = os.path.join(
        output_dir,
        "final_addresses_to_osm.csv"
    )

    temp_dir = os.path.join(
        output_dir,
        "_tmp_validation_suburbs"
    )

    return {
        "output_dir": output_dir,
        "csv_file": csv_file,
        "temp_dir": temp_dir
    }


def count_filled_fields(row):
    count = 0

    for value in row:
        if pd.notna(value):
            value_str = str(value).strip()

            if value_str != "":
                count += 1

    return count


def validate_duplicates(df):
    if UNIQUE_FIELD not in df.columns:
        raise Exception(
            f"Missing field: {UNIQUE_FIELD}"
        )

    print(
        "Counting filled fields..."
    )

    df["_filled_fields"] = df.apply(
        count_filled_fields,
        axis=1
    )

    print(
        "Grouping..."
    )

    kept_rows = []

    grouped = df.groupby(
        UNIQUE_FIELD,
        dropna=False
    )

    for index, (unique_id, group) in enumerate(
        grouped,
        start=1
    ):

        if index % 10000 == 0:
            print(
                f"Processed {index} groups..."
            )

        group_sorted = group.sort_values(
            by="_filled_fields",
            ascending=False
        )

        best_filled = (
            group_sorted.iloc[0]
            ["_filled_fields"]
        )

        best_rows = group_sorted[
            group_sorted["_filled_fields"]
            == best_filled
        ]

        kept_rows.append(
            best_rows.iloc[0]
        )

    result_df = pd.DataFrame(
        kept_rows
    )

    result_df = result_df.drop(
        columns=["_filled_fields"]
    )

    return result_df


def split_by_suburb(
    input_file,
    temp_dir
):
    print(
        "Splitting by suburb..."
    )

    os.makedirs(
        temp_dir,
        exist_ok=True
    )

    with open(
        input_file,
        "r",
        encoding="utf-8",
        newline=""
    ) as f:

        reader = csv.DictReader(f)

        fieldnames = reader.fieldnames

        for row_number, row in enumerate(
            reader,
            start=1
        ):

            if row_number % 100000 == 0:
                print(
                    f"Split {row_number} rows..."
                )

            suburb = row.get(
                SUBURB_FIELD
            )

            suburb_slug = slugify(
                suburb
            )

            suburb_file = os.path.join(
                temp_dir,
                f"{suburb_slug}.csv"
            )

            file_exists = os.path.exists(
                suburb_file
            )

            with open(
                suburb_file,
                "a",
                encoding="utf-8",
                newline=""
            ) as suburb_f:

                writer = csv.DictWriter(
                    suburb_f,
                    fieldnames=fieldnames
                )

                if not file_exists:
                    writer.writeheader()

                writer.writerow(row)

    return fieldnames


def main(cod_setor):
    paths = get_paths(
        cod_setor
    )

    csv_file = paths["csv_file"]
    temp_dir = paths["temp_dir"]

    if not os.path.exists(csv_file):
        raise Exception(
            f"File not found: {csv_file}"
        )

    print(
        f"Reading {csv_file}"
    )

    fieldnames = split_by_suburb(
        csv_file,
        temp_dir
    )

    suburb_files = sorted(
        [
            os.path.join(temp_dir, f)
            for f in os.listdir(temp_dir)
            if f.endswith(".csv")
        ]
    )

    temp_output = (
        csv_file + ".validated"
    )

    total_original = 0
    total_final = 0

    first_write = True

    for index, suburb_file in enumerate(
        suburb_files,
        start=1
    ):

        print("")
        print(
            f"Processing suburb "
            f"{index}/{len(suburb_files)}"
        )

        print(
            f"File: {os.path.basename(suburb_file)}"
        )

        df = pd.read_csv(
            suburb_file,
            dtype=str
        )

        original_count = len(df)

        print(
            f"Rows before: {original_count}"
        )

        validated_df = validate_duplicates(
            df
        )

        final_count = len(
            validated_df
        )

        print(
            f"Rows after: {final_count}"
        )

        total_original += original_count
        total_final += final_count

        validated_df.to_csv(
            temp_output,
            mode="w" if first_write else "a",
            index=False,
            header=first_write
        )

        first_write = False

        del df
        del validated_df

        os.remove(
            suburb_file
        )

    shutil.rmtree(
        temp_dir,
        ignore_errors=True
    )

    os.replace(
        temp_output,
        csv_file
    )

    print("")
    print(
        f"Saved {csv_file}"
    )

    print(
        f"Original rows: {total_original}"
    )

    print(
        f"Final rows: {total_final}"
    )

    print(
        f"Removed duplicated rows: "
        f"{total_original - total_final}"
    )


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(
            "Usage: python3 final_validations.py cod_setor"
        )

        sys.exit(1)

    cod_setor = sys.argv[1]

    main(cod_setor)
