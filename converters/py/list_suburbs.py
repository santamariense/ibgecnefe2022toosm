#!/usr/bin/env python3

import csv
import os
import sys
import unicodedata


def normalize_text(text):

    if text is None:
        return ""

    text = str(text).strip().lower()

    text = unicodedata.normalize(
        "NFKD",
        text
    )

    text = "".join(
        c for c in text
        if not unicodedata.combining(c)
    )

    return " ".join(text.split())


def main():

    if len(sys.argv) != 2:

        print(
            "Usage: python3 list_suburbs.py city_geocode"
        )

        sys.exit(1)

    city_geocode = sys.argv[1]

    # ============================================================
    # Resolve paths
    # ============================================================

    script_dir = os.path.dirname(
        os.path.abspath(__file__)
    )

    project_dir = os.path.dirname(
        script_dir
    )

    output_dir = os.path.join(
        project_dir,
        "output",
        city_geocode
    )

    input_csv = os.path.join(
        output_dir,
        "final_addresses_to_osm.csv"
    )

    output_csv = os.path.join(
        output_dir,
        "list_of_addr_suburb.csv"
    )

    # ============================================================
    # Validate input
    # ============================================================

    if not os.path.isfile(input_csv):

        print(
            f"Input CSV not found: {input_csv}"
        )

        sys.exit(1)

    # ============================================================
    # Stream CSV
    # ============================================================

    suburbs_set = set()

    print(
        f"Reading {input_csv}"
    )

    with open(
        input_csv,
        "r",
        encoding="utf-8",
        newline=""
    ) as f:

        reader = csv.DictReader(f)

        if "addr:suburb" not in reader.fieldnames:

            print(
                "Column addr:suburb not found."
            )

            sys.exit(1)

        for row_number, row in enumerate(
            reader,
            start=1
        ):

            if row_number % 100000 == 0:

                print(
                    f"Processed {row_number} rows..."
                )

            suburb = row.get(
                "addr:suburb"
            )

            if suburb is None:
                continue

            suburb = str(
                suburb
            ).strip()

            if suburb == "":
                continue

            suburbs_set.add(
                suburb
            )

    # ============================================================
    # Sort
    # ============================================================

    unique_suburbs = sorted(
        suburbs_set,
        key=normalize_text
    )

    # ============================================================
    # Save CSV
    # ============================================================

    with open(
        output_csv,
        "w",
        newline="",
        encoding="utf-8"
    ) as f:

        writer = csv.DictWriter(
            f,
            fieldnames=[
                "bairro",
                "bairro_corrigido"
            ],
            quoting=csv.QUOTE_ALL
        )

        writer.writeheader()

        for suburb in unique_suburbs:

            writer.writerow({
                "bairro": suburb,
                "bairro_corrigido": ""
            })

    print(
        f"Saved: {output_csv}"
    )

    print(
        f"Unique suburbs: {len(unique_suburbs)}"
    )


if __name__ == "__main__":
    main()
