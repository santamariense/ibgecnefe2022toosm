#!/usr/bin/env python3

import csv
import sys
import html
import os
import ast
import time


# ============================================================
# Global unique ID generation
# ============================================================

RUN_TIMESTAMP = int(time.time())

next_node_seq = 1
next_way_seq = 1


def generate_node_id():

    global next_node_seq

    osm_id = -(
        1_000_000_000_000_000 +
        RUN_TIMESTAMP * 1_000_000 +
        next_node_seq
    )

    next_node_seq += 1

    return osm_id


def generate_way_id():

    global next_way_seq

    osm_id = -(
        2_000_000_000_000_000 +
        RUN_TIMESTAMP * 1_000_000 +
        next_way_seq
    )

    next_way_seq += 1

    return osm_id


# ============================================================
# Helpers
# ============================================================

def escape(value):

    if value is None:
        return None

    value = str(value).strip()

    if value == "":
        return None

    return html.escape(value, quote=True)


# ============================================================
# Converts PostgreSQL array style:
#
# "{{-53.1,-29.1},{-53.2,-29.2}}"
#
# into:
#
# [[-53.1,-29.1],[-53.2,-29.2]]
# ============================================================

def parse_coords_array(value):

    if value is None:
        return None

    value = value.strip()

    if value == "":
        return None

    # PostgreSQL array -> Python list syntax
    value = value.replace('{', '[').replace('}', ']')

    try:
        coords = ast.literal_eval(value)

    except Exception:
        return None

    if not isinstance(coords, list):
        return None

    return coords


def write_tag(osmfile, key, value):

    value = escape(value)

    if value is None:
        return

    key_escaped = escape(key)

    osmfile.write(
        f'    <tag k="{key_escaped}" v="{value}" />\n'
    )


# ============================================================
# Convert one CSV file
# ============================================================

def convert_csv_to_osm(input_csv, locked):

    output_osm = os.path.splitext(input_csv)[0] + ".osm"

    print(f"Converting:")
    print(f"  CSV : {input_csv}")
    print(f"  OSM : {output_osm}")

    with open(input_csv, newline='', encoding='utf-8') as csvfile, \
         open(output_osm, 'w', encoding='utf-8') as osmfile:

        reader = csv.DictReader(csvfile)

        # ====================================================
        # Header
        # ====================================================

        osmfile.write("<?xml version='1.0' encoding='UTF-8'?>\n")

        if locked:

            osmfile.write(
                "<osm "
                "version='0.6' "
                "download='never' "
                "upload='never' "
                "locked='true' "
                "generator='csv2osm'>\n"
            )

            osmfile.write(
                "  <!--\n"
                "  Editing disabled.\n"
                "  Upload disabled.\n"
                "  Intended for visualization only.\n"
                "  -->\n"
            )

        else:

            osmfile.write(
                "<osm version='0.6' generator='csv2osm'>\n"
            )

        for row in reader:

            # ==================================================
            # WAYS (coords_array)
            # ==================================================

            coords_array = parse_coords_array(
                row.get("coords_array")
            )

            if coords_array:

                node_ids = []

                # Create nodes first
                for coord in coords_array:

                    if len(coord) != 2:
                        continue

                    lon, lat = coord

                    node_id = generate_node_id()

                    node_ids.append(node_id)

                    osmfile.write(
                        f'  <node '
                        f'id="{node_id}" '
                        f'action="modify" '
                        f'visible="true" '
                        f'lat="{lat}" '
                        f'lon="{lon}" />\n'
                    )

                # Create way
                way_id = generate_way_id()

                osmfile.write(
                    f'  <way '
                    f'id="{way_id}" '
                    f'action="modify" '
                    f'visible="true">\n'
                )

                # Node references
                for node_id in node_ids:

                    osmfile.write(
                        f'    <nd ref="{node_id}" />\n'
                    )

                # Tags
                for key, value in row.items():

                    if key == "coords_array":
                        continue

                    if key in ("lat", "lon"):
                        continue

                    write_tag(
                        osmfile,
                        key,
                        value
                    )

                osmfile.write("  </way>\n")

                continue

            # ==================================================
            # POINTS (lat/lon)
            # ==================================================

            lat = row.get("lat")
            lon = row.get("lon")

            if not lat or not lon:
                continue

            lat = escape(lat)
            lon = escape(lon)

            node_id = generate_node_id()

            osmfile.write(
                f'  <node '
                f'id="{node_id}" '
                f'action="modify" '
                f'visible="true" '
                f'lat="{lat}" '
                f'lon="{lon}">\n'
            )

            for key, value in row.items():

                if key in (
                    "lat",
                    "lon",
                    "coords_array"
                ):
                    continue

                write_tag(
                    osmfile,
                    key,
                    value
                )

            osmfile.write("  </node>\n")

        osmfile.write("</osm>\n")

    print(f"Created: {output_osm}")
    print("")


# ============================================================
# Main
# ============================================================

def main():

    if len(sys.argv) < 2:

        print("")
        print("Usage:")
        print("")
        print("  Single file:")
        print("    python3 csv2osm.py file.csv cod_setor")
        print("")
        print("  Whole folder:")
        print("    python3 csv2osm.py d=folder_name cod_setor")
        print("")
        print("  Optional:")
        print("    locked=yes")
        print("")

        sys.exit(1)

    target = sys.argv[1]

    locked = False

    city_geocode = None

    for arg in sys.argv[2:]:

        if arg == "locked=yes":
            locked = True
            continue

        city_geocode = arg

    if city_geocode is None:
        print("Missing city_geocode")
        sys.exit(1)

    # ========================================================
    # Resolve project folders
    # ========================================================

    script_dir = os.path.dirname(
        os.path.abspath(__file__)
    )

    project_dir = os.path.dirname(script_dir)

    output_dir = os.path.join(
        project_dir,
        "output",
        city_geocode
    )

    if not os.path.isdir(output_dir):

        print(f"Output folder not found: {output_dir}")
        sys.exit(1)

    # ========================================================
    # Folder mode
    # ========================================================

    if target.startswith("d="):

        folder_name = target[2:]

        folder_path = os.path.join(
            output_dir,
            folder_name
        )

        if not os.path.isdir(folder_path):

            print(f"Folder not found: {folder_path}")
            sys.exit(1)

        csv_files = sorted([
            f for f in os.listdir(folder_path)
            if f.lower().endswith(".csv")
        ])

        if not csv_files:

            print(f"No CSV files found in: {folder_path}. Skipping...")
            return

        for csv_file in csv_files:

            input_csv = os.path.join(
                folder_path,
                csv_file
            )

            convert_csv_to_osm(
                input_csv,
                locked
            )

        return

    # ========================================================
    # Single file mode
    # ========================================================

    input_csv = os.path.join(
        output_dir,
        target
    )

    if not os.path.isfile(input_csv):
        print(f"CSV file not found: {input_csv}. Skipping...")
    else:
        convert_csv_to_osm(
            input_csv,
            locked
        )


if __name__ == "__main__":
    main()
