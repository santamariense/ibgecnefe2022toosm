#!/usr/bin/env python3

import csv
import sys
from pathlib import Path


def load_replacements(mapping_file):
    replacements = {}

    with open(mapping_file, "r", encoding="utf-8-sig", newline="") as f:
        reader = csv.DictReader(f)

        required_fields = ["bairro", "bairro_corrigido"]

        for field in required_fields:
            if field not in reader.fieldnames:
                raise ValueError(
                    f"Missing required column '{field}' in {mapping_file}"
                )

        for row in reader:
            original = (row["bairro"] or "").strip()
            corrected = (row["bairro_corrigido"] or "").strip()

            if original:
                replacements[original] = corrected

    return replacements


def normalize_addr_suburb(city_geocode):
    input_file = Path(
        f"output/{city_geocode}/final_addresses_to_osm.csv"
    )

    mapping_file = Path(
        f"manual_normalizer/normalize_addr_suburb/{city_geocode}.csv"
    )

    if not input_file.exists():
        print(f"ERROR: Input file not found: {input_file}")
        sys.exit(1)

    if not mapping_file.exists():
        print(f"WARNING: Mapping file not found: {mapping_file}")
        return

    replacements = load_replacements(mapping_file)

    temp_file = input_file.with_suffix(".tmp")

    with open(input_file, "r", encoding="utf-8-sig", newline="") as fin, \
         open(temp_file, "w", encoding="utf-8", newline="") as fout:

        reader = csv.DictReader(fin)

        if "addr:suburb" not in reader.fieldnames:
            print("ERROR: Column 'addr:suburb' not found in input CSV")
            sys.exit(1)

        writer = csv.DictWriter(
            fout,
            fieldnames=reader.fieldnames
        )

        writer.writeheader()

        updated_count = 0

        for row in reader:
            suburb = (row.get("addr:suburb") or "").strip()

            if suburb in replacements:
                row["addr:suburb"] = replacements[suburb]
                updated_count += 1

            writer.writerow(row)

    temp_file.replace(input_file)

    print(f"Normalization completed.")
    print(f"Updated rows: {updated_count}")
    print(f"File updated: {input_file}")


def main():
    if len(sys.argv) != 2:
        print(
            "Usage: python3 normalize_addr_suburb.py city_geocode"
        )
        sys.exit(1)

    city_geocode = sys.argv[1]

    normalize_addr_suburb(city_geocode)


if __name__ == "__main__":
    main()
