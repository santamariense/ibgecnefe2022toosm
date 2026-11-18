#!/usr/bin/env python3

import csv
import os
import sys


def main():
    if len(sys.argv) != 2:
        print("Usage: python3 detect_points_at_the_same_position.py cod_setor")
        sys.exit(1)

    cod_setor = sys.argv[1]

    input_file = f"output/{cod_setor}/final_addresses_to_osm.csv"
    output_file = f"output/{cod_setor}/points_at_the_same_coords.csv"

    if not os.path.exists(input_file):
        print(f"ERROR: File not found: {input_file}")
        sys.exit(1)

    print(f"Reading: {input_file}")

    # Track unique coordinate hashes with minimal footprint
    seen_coords = set()
    duplicate_coords = set()

    with open(input_file, "r", encoding="utf-8-sig", newline="") as f:
        reader = csv.DictReader(f)

        required_fields = {"lat", "lon"}
        missing = required_fields - set(reader.fieldnames or [])
        if missing:
            print(f"ERROR: Missing fields: {', '.join(missing)}")
            sys.exit(1)

        for row in reader:
            lat = (row.get("lat") or "").strip()
            lon = (row.get("lon") or "").strip()

            if not lat or not lon:
                continue

            # Creating a tuple of strings uses significantly less memory than full rows
            key = (lat, lon)

            if key in seen_coords:
                # If we've seen it before, it's a duplicate
                duplicate_coords.add(key)
            else:
                seen_coords.add(key)

    # Free up memory from the 'seen' set before writing outputs
    del seen_coords

    print(f"Found {len(duplicate_coords)} duplicated coordinate positions")

    os.makedirs(os.path.dirname(output_file), exist_ok=True)

    # Stream the duplicates directly to the output file
    with open(output_file, "w", encoding="utf-8", newline="") as f:
        writer = csv.DictWriter(
            f,
            fieldnames=["place", "lat", "lon"]
        )
        writer.writeheader()

        for lat, lon in duplicate_coords:
            writer.writerow({
                "place": "city",
                "lat": lat,
                "lon": lon
            })

    print(f"Written: {output_file}")


if __name__ == "__main__":
    main()
