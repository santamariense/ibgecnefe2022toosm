#!/usr/bin/env python3

import os
import sys
import glob
import re
import shutil
import unicodedata

import pandas as pd
import geopandas as gpd

from shapely.geometry import (
    Point,
    MultiPoint,
    box
)

from shapely.ops import unary_union


SEARCH_RADIUS_METERS = 1000
MAX_CLUSTER_DISTANCE = 3000
FINAL_FACES_MATCH_DISTANCE = 100

MIN_NEIGHBOR_COUNT = 2
OUTLIER_DISTANCE = 600
CLUSTER_BUFFER = 10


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

UNITS = {
    0: "Zero",
    1: "Um",
    2: "Dois",
    3: "Tres",
    4: "Quatro",
    5: "Cinco",
    6: "Seis",
    7: "Sete",
    8: "Oito",
    9: "Nove"
}

TEENS = {
    10: "Dez",
    11: "Onze",
    12: "Doze",
    13: "Treze",
    14: "Quatorze",
    15: "Quinze",
    16: "Dezesseis",
    17: "Dezessete",
    18: "Dezoito",
    19: "Dezenove"
}

TENS = {
    20: "Vinte",
    30: "Trinta",
    40: "Quarenta",
    50: "Cinquenta",
    60: "Sessenta",
    70: "Setenta",
    80: "Oitenta",
    90: "Noventa"
}

HUNDREDS = {
    100: "Cem",
    200: "Duzentos",
    300: "Trezentos",
    400: "Quatrocentos",
    500: "Quinhentos",
    600: "Seiscentos",
    700: "Setecentos",
    800: "Oitocentos",
    900: "Novecentos"
}


def number_to_ptbr(n):
    n = int(n)

    if n < 10:
        return UNITS[n]

    if n < 20:
        return TEENS[n]

    if n < 100:
        tens = (n // 10) * 10

        rest = n % 10

        if rest == 0:
            return TENS[tens]

        return (
            f"{TENS[tens]} e "
            f"{number_to_ptbr(rest)}"
        )

    if n < 1000:
        if n == 100:
            return "Cem"

        hundreds = (n // 100) * 100

        rest = n % 100

        if hundreds == 100:
            hundred_name = "Cento"
        else:
            hundred_name = HUNDREDS[hundreds]

        if rest == 0:
            return hundred_name

        return (
            f"{hundred_name} e "
            f"{number_to_ptbr(rest)}"
        )

    if n < 10000:
        thousands = n // 1000

        rest = n % 1000

        if thousands == 1:
            thousand_name = "Mil"

        else:
            thousand_name = (
                f"{number_to_ptbr(thousands)} Mil"
            )

        if rest == 0:
            return thousand_name

        return (
            f"{thousand_name} "
            f"{number_to_ptbr(rest)}"
        )

    return str(n)


def replace_numbers_with_words(text):
    def repl(match):
        number = int(match.group(0))

        if number > 9999:
            return match.group(0)

        return number_to_ptbr(number)

    return re.sub(
        r"\b\d+\b",
        repl,
        text
    )


def replace_words_with_numbers(text):
    results = [text]

    # Pre-compile the regex flag out of the loop or use inline (?i)
    text_lower = text.lower()
    
    for n in range(0, 10000):
        words = number_to_ptbr(n).lower()
        
        # If the phrase isn't even in the text, skip the expensive regex
        if words not in text_lower:
            continue

        pattern = r"\b" + re.escape(words) + r"\b"
        
        # Pass flags using re.compile or explicit flags keyword parameter
        replaced = re.sub(pattern, str(n), text, flags=re.IGNORECASE)

        if replaced != text:
            results.append(replaced)

    return list(dict.fromkeys(results))


def build_artificial_variants(name):
    variants = []

    with_words = replace_numbers_with_words(
        name
    )

    if with_words != name:
        variants.append(with_words)

    variants.extend(
        replace_words_with_numbers(name)
    )

    variants = [
        v.strip()
        for v in variants
        if v.strip() != name.strip()
    ]

    return list(dict.fromkeys(variants))

def get_project_paths(city_geocode):
    script_dir = os.path.dirname(
        os.path.abspath(__file__)
    )

    project_dir = os.path.dirname(script_dir)

    output_dir = os.path.join(
        project_dir,
        "output",
        city_geocode
    )

    final_addresses_dir = os.path.join(
        output_dir,
        "final_addresses_to_osm"
    )

    highways_geojson = os.path.join(
        output_dir,
        "all_highways_with_names.geojson"
    )

    places_geojson = os.path.join(
        output_dir,
        "all_places_with_names.geojson"
    )

    final_faces_geojson = os.path.join(
        output_dir,
        "final_faces_8m_geom.geojson"
    )

    final_faces_dir = os.path.join(
        output_dir,
        "final_faces_8m"
    )

    final_original_plus_intermediate_data_dir = os.path.join(
        output_dir,
        "final_original_plus_intermediate_data"
    )

    final_tracked_moved_point_dir = os.path.join(
        output_dir,
        "final_tracked_moved_point"
    )

    return {
        "project_dir": project_dir,
        "output_dir": output_dir,
        "final_addresses_dir": final_addresses_dir,
        "highways_geojson": highways_geojson,
        "places_geojson": places_geojson,
        "final_faces_geojson": final_faces_geojson,
        "final_faces_dir": final_faces_dir,
        "final_original_plus_intermediate_data_dir":
            final_original_plus_intermediate_data_dir,
        "final_tracked_moved_point_dir":
            final_tracked_moved_point_dir
    }


def load_geojson(path):
    gdf = gpd.read_file(path)

    if gdf.crs is None:
        gdf = gdf.set_crs(epsg=4326)

    gdf = gdf.to_crs(epsg=5880)

    if "name" not in gdf.columns:
        gdf["name"] = ""

    gdf["name_norm"] = (
        gdf["name"]
        .fillna("")
        .apply(normalize_text)
    )

    return gdf


def build_points_gdf(csv_file):
    df = pd.read_csv(
        csv_file,
        dtype=str
    )

    if (
        "lon" not in df.columns
        or
        "lat" not in df.columns
    ):
        raise Exception(
            f"Missing lon/lat fields in {csv_file}"
        )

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

    geometry = [
        Point(xy)
        for xy in zip(
            df["lon"],
            df["lat"]
        )
    ]

    gdf = gpd.GeoDataFrame(
        df,
        geometry=geometry,
        crs="EPSG:4326"
    )

    gdf = gdf.to_crs(epsg=5880)

    return gdf


def detect_tag_type(df):
    if "addr:street" in df.columns:
        values = (
            df["addr:street"]
            .dropna()
            .astype(str)
            .str.strip()
            .unique()
        )

        if (
            len(values) > 0
            and
            values[0] != ""
        ):
            return (
                "addr:street",
                values[0]
            )

    if "addr:place" in df.columns:
        values = (
            df["addr:place"]
            .dropna()
            .astype(str)
            .str.strip()
            .unique()
        )

        if (
            len(values) > 0
            and
            values[0] != ""
        ):
            return (
                "addr:place",
                values[0]
            )

    return None, None


def rename_file(csv_file, suffix, extra_dirs=None):
    if extra_dirs is None:
        extra_dirs = []

    dirname = os.path.dirname(csv_file)

    basename = os.path.basename(csv_file)

    if basename.endswith(".csv"):
        basename_no_ext = basename[:-4]
    else:
        basename_no_ext = basename

    known_suffixes = [
        "_matchaddrplace",
        "_unmatchaddrplace",
        "_matchaddrstreet",
        "_unmatchaddrstreet",
        "_match_addr_place",
        "_unmatch_addr_place",
        "_match_addr_street",
        "_unmatch_addr_street"
    ]

    clean_basename = basename_no_ext

    changed = True

    while changed:
        changed = False

        for s in known_suffixes:
            if clean_basename.endswith(s):
                clean_basename = clean_basename[:-len(s)]
                changed = True

    new_name = f"{clean_basename}_{suffix}.csv"

    new_path = os.path.join(
        dirname,
        new_name
    )

    if csv_file != new_path:
        if os.path.exists(new_path):
            os.remove(new_path)

        shutil.move(
            csv_file,
            new_path
        )

    old_base = basename_no_ext
    new_base = f"{clean_basename}_{suffix}"

    for extra_dir in extra_dirs:
        if not os.path.exists(extra_dir):
            continue

        for ext in [
            ".csv",
            ".geojson",
            ".osm",
            ".gpkg",
            ".parquet",
            ".shp",
            ".dbf",
            ".shx",
            ".prj",
            ".cpg"
        ]:
            old_file = os.path.join(
                extra_dir,
                old_base + ext
            )

            new_file = os.path.join(
                extra_dir,
                new_base + ext
            )

            if (
                os.path.exists(old_file)
                and
                old_file != new_file
            ):
                if os.path.exists(new_file):
                    os.remove(new_file)

                shutil.move(
                    old_file,
                    new_file
                )

    return new_path


from difflib import SequenceMatcher


def remove_first_word(text):
    parts = normalize_text(text).split()

    if len(parts) <= 1:
        return ""

    return " ".join(parts[1:])


def similarity(a, b):
    return SequenceMatcher(
        None,
        a,
        b
    ).ratio()


from difflib import SequenceMatcher


def remove_first_word(text):
    parts = normalize_text(text).split()

    if len(parts) <= 1:
        return ""

    return " ".join(parts[1:])


def similarity(a, b):
    return SequenceMatcher(
        None,
        a,
        b
    ).ratio()


def get_possible_names(
    nearby_gdf,
    target_name
):
    if len(nearby_gdf) == 0:
        names = []

    else:
        names = (
            nearby_gdf["name"]
            .dropna()
            .astype(str)
            .str.strip()
            .unique()
            .tolist()
        )

    artificial = build_artificial_variants(
        target_name
    )

    final_names = []

    for a in artificial:
        if a not in final_names:
            final_names.append(a)

    target_compare = remove_first_word(
        target_name
    )

    scored = []

    for name in names:
        compare_name = remove_first_word(
            name
        )

        score = similarity(
            target_compare,
            compare_name
        )

        scored.append(
            (score, name)
        )

    scored.sort(
        reverse=True,
        key=lambda x: x[0]
    )

    for score, name in scored:
        if name not in final_names:
            final_names.append(name)

    return final_names[:5]


def remove_outliers(points):
    if len(points) <= 2:
        return points

    filtered = []

    for point in points:
        nearby_count = 0

        for other in points:
            if point == other:
                continue

            if (
                point.distance(other)
                <= OUTLIER_DISTANCE
            ):
                nearby_count += 1

        if nearby_count >= MIN_NEIGHBOR_COUNT:
            filtered.append(point)

    if len(filtered) == 0:
        return points

    return filtered


def split_points_into_clusters(points):
    clusters = []

    for point in points:
        added = False

        for cluster in clusters:
            for existing_point in cluster:
                if (
                    point.distance(existing_point)
                    <= MAX_CLUSTER_DISTANCE
                ):
                    cluster.append(point)
                    added = True
                    break

            if added:
                break

        if not added:
            clusters.append([point])

    return clusters


def build_cluster_polygon(cluster_points):
    cluster_points = remove_outliers(
        cluster_points
    )

    if len(cluster_points) == 1:
        point = cluster_points[0]

        size = 90

        return box(
            point.x - size,
            point.y - size,
            point.x + size,
            point.y + size
        )

    multipoint = MultiPoint(
        cluster_points
    )

    polygon = multipoint.convex_hull

    polygon = polygon.buffer(
        CLUSTER_BUFFER
    )

    polygon = polygon.simplify(
        tolerance=40,
        preserve_topology=True
    )

    return polygon


def create_missing_polygon(points_gdf):
    points = list(
        points_gdf.geometry
    )

    if len(points) == 0:
        return None

    points = remove_outliers(points)

    clusters = split_points_into_clusters(
        points
    )

    polygons = []

    for cluster in clusters:
        polygon = build_cluster_polygon(
            cluster
        )

        if polygon is not None:
            polygons.append(polygon)

    if len(polygons) == 0:
        return None

    if len(polygons) == 1:
        return polygons[0]

    return unary_union(polygons)


def get_final_faces_geometry(
    tag_name_norm,
    points_gdf,
    final_faces_gdf
):
    matching_faces = final_faces_gdf[
        final_faces_gdf["name_norm"]
        == tag_name_norm
    ]

    if len(matching_faces) == 0:
        return None

    points_union = unary_union(
        points_gdf.geometry.tolist()
    )

    nearby_faces = matching_faces[
        matching_faces.distance(
            points_union
        )
        <= FINAL_FACES_MATCH_DISTANCE
    ]

    if len(nearby_faces) == 0:
        return None

    geometries = (
        nearby_faces.geometry.tolist()
    )

    polygons = []

    for geom in geometries:
        if geom is None:
            continue

        if hasattr(geom, "geoms"):
            parts = list(geom.geoms)
        else:
            parts = [geom]

        for part in parts:
            if part.is_empty:
                continue

            poly = part.buffer(1)

            poly = poly.simplify(
                tolerance=10,
                preserve_topology=True
            )

            polygons.append(poly)

    if len(polygons) == 0:
        return None

    merged = unary_union(polygons)

    merged = merged.buffer(40)

    merged = merged.buffer(-40)

    merged = merged.simplify(
        tolerance=20,
        preserve_topology=True
    )

    return merged


def process_csv(
    csv_file,
    highways_gdf,
    places_gdf,
    final_faces_gdf,
    missing_street_records,
    missing_place_records
):
    print(f"Processing {csv_file}")

    df = pd.read_csv(
        csv_file,
        dtype=str
    )

    tag_type, tag_name = detect_tag_type(df)

    if tag_type is None:
        print(
            "  No addr:street or addr:place found"
        )
        return

    tag_name_norm = normalize_text(
        tag_name
    )

    points_gdf = build_points_gdf(
        csv_file
    )

    if len(points_gdf) == 0:
        print("  No valid points")
        return

    # --- PROACTIVE MEMORY PROTECTION FOR SEARCH AREA ---
    # If the file has more than 2000 nodes, skip the complex union to prevent an OS crash
    if len(points_gdf) > 2000:
        print(f"  [Memory Protection] {len(points_gdf)} nodes detected. Skipping complex buffer.")
        print("  [Fallback] Utilizing fast spatial bounding box envelope approach...")
        try:
            minx, miny, maxx, maxy = points_gdf.geometry.total_bounds
            search_area = box(
                minx - SEARCH_RADIUS_METERS,
                miny - SEARCH_RADIUS_METERS,
                maxx + SEARCH_RADIUS_METERS,
                maxy + SEARCH_RADIUS_METERS
            )
        except Exception as fallback_err:
            print(f"  [CRITICAL ERROR] Spatial bounding box generation failed: {fallback_err}")
            return
    else:
        # Standard files (under 500 nodes) run your original exact geometry logic safely
        try:
            search_area = unary_union(
                points_gdf.geometry.tolist()
            ).buffer(SEARCH_RADIUS_METERS)
        except Exception as err:
            print(f"  [Error] Original search buffer failed: {err}")
            return
    # ----------------------------------------------------

    if tag_type == "addr:street":
        compare_gdf = highways_gdf

        match_suffix = "matchaddrstreet"
        unmatch_suffix = "unmatchaddrstreet"

    else:
        compare_gdf = places_gdf

        match_suffix = "matchaddrplace"
        unmatch_suffix = "unmatchaddrplace"

    nearby = compare_gdf[
        compare_gdf.intersects(search_area)
    ]

    exact_match = nearby[
        nearby["name_norm"]
        == tag_name_norm
    ]

    if len(exact_match) > 0:
        rename_file(
            csv_file,
            match_suffix,
            extra_dirs=[
                os.path.join(
                    os.path.dirname(
                        os.path.dirname(csv_file)
                    ),
                    "final_faces_8m"
                ),
                os.path.join(
                    os.path.dirname(
                        os.path.dirname(csv_file)
                    ),
                    "final_original_plus_intermediate_data"
                ),
                os.path.join(
                    os.path.dirname(
                        os.path.dirname(csv_file)
                    ),
                    "final_tracked_moved_point"
                )
            ]
        )

        print(
            f"  MATCH: {tag_name}"
        )

    else:
        new_csv_file = rename_file(
            csv_file,
            unmatch_suffix,
            extra_dirs=[
                os.path.join(
                    os.path.dirname(
                        os.path.dirname(csv_file)
                    ),
                    "final_faces_8m"
                ),
                os.path.join(
                    os.path.dirname(
                        os.path.dirname(csv_file)
                    ),
                    "final_original_plus_intermediate_data"
                ),
                os.path.join(
                    os.path.dirname(
                        os.path.dirname(csv_file)
                    ),
                    "final_tracked_moved_point"
                )
            ]
        )

        print(
            f"  UNMATCH: {tag_name}"
        )

        polygon = None

        if tag_type == "addr:street":
            polygon = get_final_faces_geometry(
                tag_name_norm,
                points_gdf,
                final_faces_gdf
            )

        if polygon is None:
            polygon = create_missing_polygon(
                points_gdf
            )

        if polygon is None:
            return

        record = {
            "name": tag_name,
            "source_file": os.path.basename(
                new_csv_file
            ),
            "possible_names": ", ".join(
                get_possible_names(
                    nearby,
                    tag_name
                )
            ),

            # NEW FIELD
            "item_count": len(points_gdf),

            "geometry": polygon
        }

        if tag_type == "addr:street":
            missing_street_records.append(
                record
            )

        else:
            missing_place_records.append(
                record
            )


def save_missing_geojson(
    records,
    output_file
):
    if len(records) == 0:
        print(
            f"No records for {output_file}"
        )
        return

    gdf = gpd.GeoDataFrame(
        records,
        geometry="geometry",
        crs="EPSG:5880"
    )

    merged_records = []

    for source_file, group in gdf.groupby(
        "source_file"
    ):
        geometries = (
            group.geometry.tolist()
        )

        merged = unary_union(
            geometries
        )

        if hasattr(merged, "geoms"):
            parts = list(merged.geoms)
        else:
            parts = [merged]

        merged = unary_union(
            parts
        ).convex_hull

        merged = merged.buffer(20)

        merged = merged.buffer(-20)

        merged = merged.simplify(
            tolerance=20,
            preserve_topology=True
        )

        filename_no_ext = (
            source_file
            .replace(".csv", "")
        )

        parts = filename_no_ext.split("_")

        same_logname_in_suburb = None

        if len(parts) >= 3:
            city = parts[0]

            suburb = parts[1]

            raw_logname = parts[2]

            logname = raw_logname.lstrip(
                "0123456789"
            )

            same_logname_in_suburb = (
                f"{city}_{suburb}_{logname}"
            )

        merged_records.append({
            "source_file": source_file,
            "name": (
                group["name"]
                .iloc[0]
            ),
            "possible_names": (
                group["possible_names"]
                .iloc[0]
            ),

            # NEW FIELD
            "item_count": int(
                group["item_count"].sum()
            ),

            "same_logname_in_suburb": (
                same_logname_in_suburb
            ),
            "geometry": merged
        })

    dissolved = gpd.GeoDataFrame(
        merged_records,
        geometry="geometry",
        crs="EPSG:5880"
    )

    counts = (
        dissolved[
            "same_logname_in_suburb"
        ]
        .value_counts()
    )

    dissolved[
        "same_logname_in_suburb"
    ] = dissolved[
        "same_logname_in_suburb"
    ].apply(
        lambda x:
            x
            if (
                x is not None
                and
                counts.get(x, 0) > 1
            )
            else None
    )

    dissolved = dissolved.to_crs(
        epsg=4326
    )

    dissolved.to_file(
        output_file,
        driver="GeoJSON"
    )

    print(
        f"Saved {output_file}"
    )


def main(city_geocode):
    paths = get_project_paths(
        city_geocode
    )

    highways_gdf = load_geojson(
        paths["highways_geojson"]
    )

    places_gdf = load_geojson(
        paths["places_geojson"]
    )

    final_faces_gdf = load_geojson(
        paths["final_faces_geojson"]
    )

    csv_files = glob.glob(
        os.path.join(
            paths["final_addresses_dir"],
            "*.csv"
        )
    )

    missing_street_records = []
    missing_place_records = []

    for csv_file in sorted(csv_files):
        try:
            process_csv(
                csv_file,
                highways_gdf,
                places_gdf,
                final_faces_gdf,
                missing_street_records,
                missing_place_records
            )

        except Exception as e:
            print(
                f"ERROR processing {csv_file}"
            )

            print(e)

    save_missing_geojson(
        missing_street_records,
        os.path.join(
            paths["output_dir"],
            "missing_addr_street.geojson"
        )
    )

    save_missing_geojson(
        missing_place_records,
        os.path.join(
            paths["output_dir"],
            "missing_addr_place.geojson"
        )
    )


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(
            "Usage: python3 detect_unmatching_highways_and_places.py city_geocode"
        )

        sys.exit(1)

    city_geocode = sys.argv[1]

    main(city_geocode)
