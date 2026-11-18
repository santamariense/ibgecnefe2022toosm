#!/usr/bin/env python3

import csv
import gc
import hashlib
import math
import os
import re
import shutil
import sys
import time
import unicodedata

from collections import defaultdict, Counter

from pyproj import Transformer
from shapely.geometry import Point, LineString
from shapely.strtree import STRtree


# ============================================================
# CONFIG
# ============================================================

SEARCH_RADIUS_METERS = 100
MAX_GROUP_DISTANCE_METERS = 400

DEBUG_PROGRESS_EVERY = 10000

NUM_BUCKETS = 1000


# ============================================================
# Coordinate transformer
# ============================================================

transformer = Transformer.from_crs(
    "EPSG:4326",
    "EPSG:5880",
    always_xy=True
)


# ============================================================
# Helpers
# ============================================================

def normalize_filename(text):

    if text is None:
        text = ""

    text = str(text).strip().lower()

    if text == "":
        return "unknown"

    text = unicodedata.normalize(
        "NFKD",
        text
    )

    text = text.encode(
        "ascii",
        "ignore"
    ).decode("ascii")

    text = re.sub(
        r"[\\/]+",
        " ",
        text
    )

    text = re.sub(
        r"[^a-z0-9\s]",
        "",
        text
    )

    text = re.sub(
        r"\s+",
        "",
        text
    )

    if text == "":
        return "unknown"

    return text


def normalize_coord(value):

    if value is None or value == "":
        return ""

    return f"{float(value):.7f}"


def extract_coords(coords_array):

    if not coords_array:
        return []

    matches = re.findall(
        r"\{(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)\}",
        coords_array
    )

    result = []

    for lon, lat in matches:

        result.append((
            normalize_coord(lon),
            normalize_coord(lat)
        ))

    return result


def wgs84_to_5880(lon, lat):

    x, y = transformer.transform(
        float(lon),
        float(lat)
    )

    return x, y


def distance_meters(p1, p2):

    dx = p1[0] - p2[0]
    dy = p1[1] - p2[1]

    return math.sqrt(
        dx * dx + dy * dy
    )


def get_primary_street(row):

    street = (
        row.get("addr:street") or ""
    ).strip()

    place = (
        row.get("addr:place") or ""
    ).strip()

    if street:
        return street

    if place:
        return place

    return "sem_logradouro"


def get_group_key(row):

    city = (
        row.get("addr:city") or ""
    ).strip()

    street = get_primary_street(row)

    return (city, street)


def get_bucket_from_key(key):

    text = "|||".join(key)

    digest = hashlib.md5(
        text.encode("utf-8")
    ).hexdigest()

    return int(
        digest,
        16
    ) % NUM_BUCKETS


def build_output_filename(
    city,
    suburb,
    street,
    count
):

    city_norm = normalize_filename(city)

    suburb_norm = normalize_filename(suburb)

    street_norm = normalize_filename(street)

    return (
        f"{city_norm}_"
        f"{suburb_norm}_"
        f"{street_norm}_"
        f"{count:05d}nodes.csv"
    )


def append_row_to_csv(
    output_path,
    row,
    fieldnames
):

    file_exists = os.path.exists(
        output_path
    )

    with open(
        output_path,
        "a",
        newline="",
        encoding="utf-8"
    ) as out:

        writer = csv.DictWriter(
            out,
            fieldnames=fieldnames,
            quoting=csv.QUOTE_ALL
        )

        if not file_exists:
            writer.writeheader()

        writer.writerow(row)


# ============================================================
# Clustering
# ============================================================

def cluster_rows_by_distance(
    rows,
    max_distance
):

    projected_points = []

    for idx, row in enumerate(rows):

        lon = normalize_coord(
            row.get("lon")
        )

        lat = normalize_coord(
            row.get("lat")
        )

        x, y = wgs84_to_5880(
            lon,
            lat
        )

        projected_points.append({
            "idx": idx,
            "row": row,
            "x": x,
            "y": y
        })

    adjacency = defaultdict(set)

    for i in range(len(projected_points)):

        p1 = projected_points[i]

        for j in range(
            i + 1,
            len(projected_points)
        ):

            p2 = projected_points[j]

            dist = distance_meters(
                (p1["x"], p1["y"]),
                (p2["x"], p2["y"])
            )

            if dist <= max_distance:

                adjacency[i].add(j)
                adjacency[j].add(i)

    visited = set()

    clusters = []

    for i in range(len(projected_points)):

        if i in visited:
            continue

        stack = [i]

        component = []

        visited.add(i)

        while stack:

            current = stack.pop()

            component.append(
                projected_points[current]["row"]
            )

            for neighbor in adjacency[current]:

                if neighbor not in visited:

                    visited.add(neighbor)
                    stack.append(neighbor)

        clusters.append(component)

    return clusters


# ============================================================
# Split into buckets
# ============================================================

def split_csv_into_buckets(
    input_csv,
    bucket_dir
):

    print("")
    print(
        f"Splitting "
        f"{os.path.basename(input_csv)} "
        f"into buckets..."
    )

    os.makedirs(
        bucket_dir,
        exist_ok=True
    )

    with open(
        input_csv,
        newline="",
        encoding="utf-8"
    ) as f:

        reader = csv.DictReader(f)

        fieldnames = reader.fieldnames

        for row_number, row in enumerate(
            reader,
            start=1
        ):

            if row_number % DEBUG_PROGRESS_EVERY == 0:

                print(
                    f"[split] "
                    f"processed={row_number:,}"
                )

            key = get_group_key(row)

            bucket = get_bucket_from_key(
                key
            )

            bucket_path = os.path.join(
                bucket_dir,
                f"bucket_{bucket:04d}.csv"
            )

            append_row_to_csv(
                bucket_path,
                row,
                fieldnames
            )


# ============================================================
# Export grouped rows streaming
# ============================================================

def export_grouped_rows_streaming(
    input_csv,
    output_dir,
    coord_index,
    coord_position
):

    print("")
    print(
        f"Exporting "
        f"{os.path.basename(input_csv)}"
    )

    with open(
        input_csv,
        newline="",
        encoding="utf-8"
    ) as f:

        reader = csv.DictReader(f)

        fieldnames = reader.fieldnames

        for row_number, row in enumerate(
            reader,
            start=1
        ):

            if row_number % DEBUG_PROGRESS_EVERY == 0:

                print(
                    f"[stream_export] "
                    f"processed={row_number:,}"
                )

            coords = extract_coords(
                row.get("coords_array")
            )

            if len(coords) <= coord_position:
                continue

            coord = coords[coord_position]

            filename = coord_index.get(
                coord
            )

            if not filename:
                continue

            output_path = os.path.join(
                output_dir,
                filename
            )

            append_row_to_csv(
                output_path,
                row,
                fieldnames
            )


# ============================================================
# Main
# ============================================================

def main():

    if len(sys.argv) != 2:

        print(
            "Usage: python3 "
            "cut_nodes_by_suburb_and_street.py "
            "city_geocode"
        )

        sys.exit(1)

    city_geocode = sys.argv[1]

    # ============================================================
    # Resolve folders
    # ============================================================

    script_dir = os.path.dirname(
        os.path.abspath(__file__)
    )

    project_dir = os.path.dirname(
        script_dir
    )

    city_output_dir = os.path.join(
        project_dir,
        "output",
        city_geocode
    )

    # ============================================================
    # Input files
    # ============================================================

    final_addresses_csv = os.path.join(
        city_output_dir,
        "final_addresses_to_osm.csv"
    )

    final_tracked_csv = os.path.join(
        city_output_dir,
        "final_tracked_moved_point.csv"
    )

    final_original_csv = os.path.join(
        city_output_dir,
        "final_original_plus_intermediate_data.csv"
    )

    final_faces_csv = os.path.join(
        city_output_dir,
        "final_faces_8m.csv"
    )

    # ============================================================
    # Output folders
    # ============================================================

    osm_output_dir = os.path.join(
        city_output_dir,
        "final_addresses_to_osm"
    )

    tracked_output_dir = os.path.join(
        city_output_dir,
        "final_tracked_moved_point"
    )

    original_output_dir = os.path.join(
        city_output_dir,
        "final_original_plus_intermediate_data"
    )

    faces_output_dir = os.path.join(
        city_output_dir,
        "final_faces_8m"
    )

    bucket_dir = os.path.join(
        city_output_dir,
        "_tmp_buckets"
    )

    # ============================================================
    # Validate
    # ============================================================

    for path in [
        final_addresses_csv,
        final_tracked_csv,
        final_original_csv,
        final_faces_csv
    ]:

        if not os.path.isfile(path):

            print(
                f"Input CSV not found: {path}"
            )

            sys.exit(1)

    # ============================================================
    # Reset folders
    # ============================================================

    for folder in [
        osm_output_dir,
        tracked_output_dir,
        original_output_dir,
        faces_output_dir,
        bucket_dir
    ]:

        if os.path.exists(folder):

            print(
                f"Removing existing folder: "
                f"{folder}"
            )

            shutil.rmtree(folder)

        os.makedirs(
            folder,
            exist_ok=True
        )

    # ============================================================
    # Split into buckets
    # ============================================================

    split_csv_into_buckets(
        final_addresses_csv,
        bucket_dir
    )

    bucket_files = sorted([
        os.path.join(bucket_dir, f)
        for f in os.listdir(bucket_dir)
        if f.endswith(".csv")
    ])

    # ============================================================
    # GLOBAL INDEXES
    # ============================================================

    coord_index = {}

    first_coord_index = {}

    filename_projected_points = defaultdict(
        list
    )

    # ============================================================
    # Process buckets
    # ============================================================

    for bucket_number, bucket_csv in enumerate(
        bucket_files,
        start=1
    ):

        print("")
        print(
            f"Processing bucket "
            f"{bucket_number}/"
            f"{len(bucket_files)}"
        )

        street_grouped_rows = defaultdict(
            list
        )

        suburb_counts = defaultdict(
            Counter
        )

        with open(
            bucket_csv,
            newline="",
            encoding="utf-8"
        ) as f:

            reader = csv.DictReader(f)

            for row_number, row in enumerate(
                reader,
                start=1
            ):

                if row_number % DEBUG_PROGRESS_EVERY == 0:

                    print(
                        f"[bucket_read] "
                        f"processed={row_number:,}"
                    )

                key = get_group_key(row)

                suburb = (
                    row.get("addr:suburb")
                    or ""
                ).strip()

                if suburb == "":
                    suburb = "sem_bairro"

                suburb_counts[key][suburb] += 1

                street_grouped_rows[key].append(
                    row
                )

            osm_fieldnames = reader.fieldnames

        dominant_suburb = {}

        for key, counter in suburb_counts.items():

            dominant_suburb[key] = (
                counter.most_common(1)[0][0]
            )

        for group_number, (
            key,
            rows
        ) in enumerate(
            street_grouped_rows.items(),
            start=1
        ):

            if group_number % 100 == 0:

                print(
                    f"[groups] "
                    f"processed={group_number:,}"
                )

            city, street = key

            suburb = dominant_suburb[key]

            clusters = cluster_rows_by_distance(
                rows,
                MAX_GROUP_DISTANCE_METERS
            )

            for cluster_index, cluster_rows in enumerate(
                clusters,
                start=1
            ):

                count = len(cluster_rows)

                filename = build_output_filename(
                    city,
                    suburb,
                    f"{cluster_index:04d}{street}",
                    count
                )

                output_path = os.path.join(
                    osm_output_dir,
                    filename
                )

                with open(
                    output_path,
                    "w",
                    newline="",
                    encoding="utf-8"
                ) as out:

                    writer = csv.DictWriter(
                        out,
                        fieldnames=osm_fieldnames,
                        quoting=csv.QUOTE_ALL
                    )

                    writer.writeheader()

                    writer.writerows(
                        cluster_rows
                    )

                for row in cluster_rows:

                    lon = normalize_coord(
                        row.get("lon")
                    )

                    lat = normalize_coord(
                        row.get("lat")
                    )

                    coord_index[
                        (lon, lat)
                    ] = filename

                    x, y = wgs84_to_5880(
                        lon,
                        lat
                    )

                    filename_projected_points[
                        filename
                    ].append(
                        Point(x, y)
                    )

        del street_grouped_rows
        del suburb_counts
        del dominant_suburb

        gc.collect()

        os.remove(bucket_csv)

    # ============================================================
    # Build first_coord_index
    # ============================================================

    print("")
    print(
        "Building first_coord_index..."
    )

    with open(
        final_tracked_csv,
        newline="",
        encoding="utf-8"
    ) as f:

        reader = csv.DictReader(f)

        for row_number, row in enumerate(
            reader,
            start=1
        ):

            if row_number % DEBUG_PROGRESS_EVERY == 0:

                print(
                    f"[first_coord_index] "
                    f"processed={row_number:,}"
                )

            coords = extract_coords(
                row.get("coords_array")
            )

            if len(coords) < 2:
                continue

            first_coord = coords[0]

            second_coord = coords[1]

            filename = coord_index.get(
                second_coord
            )

            if filename:

                first_coord_index[
                    first_coord
                ] = filename

    # ============================================================
    # Export tracked moved point
    # ============================================================

    export_grouped_rows_streaming(
        input_csv=final_tracked_csv,
        output_dir=tracked_output_dir,
        coord_index=coord_index,
        coord_position=1
    )

    # ============================================================
    # Export original data streaming
    # ============================================================

    print("")
    print(
        "Processing "
        "final_original_plus_intermediate_data.csv"
    )

    with open(
        final_original_csv,
        newline="",
        encoding="utf-8"
    ) as f:

        reader = csv.DictReader(f)

        fieldnames = reader.fieldnames

        for row_number, row in enumerate(
            reader,
            start=1
        ):

            if row_number % DEBUG_PROGRESS_EVERY == 0:

                print(
                    f"[original_csv] "
                    f"processed={row_number:,}"
                )

            try:

                lon = normalize_coord(
                    row.get("lon")
                )

                lat = normalize_coord(
                    row.get("lat")
                )

                filename = first_coord_index.get(
                    (lon, lat)
                )

                if not filename:
                    continue

                output_path = os.path.join(
                    original_output_dir,
                    filename
                )

                append_row_to_csv(
                    output_path,
                    row,
                    fieldnames
                )

            except Exception as e:

                print("")
                print(
                    "ERROR PROCESSING ROW"
                )

                print(
                    f"row_number={row_number}"
                )

                print(f"error={e}")

    # ============================================================
    # Build STRtree
    # ============================================================

    print("")
    print("Building spatial index...")

    all_points = []

    point_to_filename = {}

    for filename, points in (
        filename_projected_points.items()
    ):

        for point in points:

            all_points.append(point)

            point_to_filename[
                point.wkb
            ] = filename

    print(
        f"Indexed points: "
        f"{len(all_points):,}"
    )

    tree = STRtree(all_points)

    # ============================================================
    # Process faces
    # ============================================================

    print("")
    print(
        "Processing final_faces_8m.csv"
    )

    start_time = time.time()

    matched_lines = 0

    unmatched_lines = 0

    with open(
        final_faces_csv,
        newline="",
        encoding="utf-8"
    ) as f:

        reader = csv.DictReader(f)

        fieldnames = reader.fieldnames

        for row_number, row in enumerate(
            reader,
            start=1
        ):

            if row_number % 1000 == 0:

                elapsed = (
                    time.time()
                    - start_time
                )

                print(
                    f"[faces_csv] "
                    f"processed={row_number:,} "
                    f"matched={matched_lines:,} "
                    f"unmatched={unmatched_lines:,} "
                    f"elapsed={elapsed:.1f}s"
                )

            coords = extract_coords(
                row.get("coords_array")
            )

            if len(coords) < 2:
                continue

            projected_coords = []

            try:

                for lon, lat in coords:

                    x, y = wgs84_to_5880(
                        lon,
                        lat
                    )

                    projected_coords.append(
                        (x, y)
                    )

                line = LineString(
                    projected_coords
                )

            except Exception as e:

                print("")
                print(
                    "ERROR BUILDING LINESTRING"
                )

                print(
                    f"row_number={row_number}"
                )

                print(f"error={e}")

                continue

            buffered_line = line.buffer(
                SEARCH_RADIUS_METERS
            )

            nearby_points = tree.query(
                buffered_line
            )

            matched_filenames = set()

            for point_index in nearby_points:

                try:

                    point = all_points[
                        point_index
                    ]

                    dist = line.distance(
                        point
                    )

                    if dist <= SEARCH_RADIUS_METERS:

                        filename = (
                            point_to_filename.get(
                                point.wkb
                            )
                        )

                        if filename:

                            matched_filenames.add(
                                filename
                            )

                except Exception as e:

                    print("")
                    print(
                        "ERROR CALCULATING DISTANCE"
                    )

                    print(
                        f"row_number={row_number}"
                    )

                    print(f"error={e}")

            if matched_filenames:

                matched_lines += 1

                for filename in matched_filenames:

                    output_path = os.path.join(
                        faces_output_dir,
                        filename
                    )

                    append_row_to_csv(
                        output_path,
                        row,
                        fieldnames
                    )

            else:

                unmatched_lines += 1

    # ============================================================
    # Cleanup
    # ============================================================

    shutil.rmtree(
        bucket_dir,
        ignore_errors=True
    )

    print("")
    print(
        "Finished successfully."
    )


if __name__ == "__main__":
    main()
