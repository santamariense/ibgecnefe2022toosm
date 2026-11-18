#!/usr/bin/env python3

import csv
import sys
import re
import shutil
import unicodedata

from pathlib import Path


RELATED_FOLDERS = [
    "final_addresses_to_osm",
    "final_faces_8m",
    "final_original_plus_intermediate_data",
    "final_tracked_moved_point",
]


def normalize_text(text):
    if text is None:
        return ""

    text = str(text)

    text = unicodedata.normalize(
        "NFKD",
        text
    )

    text = "".join(
        c for c in text
        if not unicodedata.combining(c)
    )

    text = text.lower()

    text = re.sub(
        r"\s+",
        " ",
        text
    )

    return text.strip()

def slugify_suburb(text):
    if not text or not text.strip():
        return "sembairro"
    text = unicodedata.normalize("NFD", text)
    text = "".join(c for c in text if unicodedata.category(c) != "Mn")
    text = text.lower()
    text = re.sub(r"\s+", "", text)
    text = re.sub(r"[^a-z0-9]", "", text)
    return text if text else "sembairro"


def load_suburb_mapping(city_geocodigo):
    mapping_file = Path(f"manual_normalizer/normalize_addr_suburb/{city_geocodigo}.csv")
    if not mapping_file.exists():
        return {}
    mapping = {}
    with open(mapping_file, "r", encoding="utf-8-sig", newline="") as f:
        reader = csv.DictReader(f)
        for row in reader:
            orig = (row.get("bairro") or "").strip()
            corr = (row.get("bairro_corrigido") or "").strip()
            if orig:
                mapping[orig] = corr
    return mapping

def load_rules(source_csv):
    rules = []

    with open(
        source_csv,
        "r",
        encoding="utf-8-sig",
        newline=""
    ) as f:
        reader = csv.DictReader(f)

        for row in reader:
            rules.append({
                "name": (
                    row.get("name")
                    or ""
                ).strip(),

                "name_corrected": (
                    row.get("name_corrected")
                    or ""
                ).strip(),

                "name_from_addr": (
                    row.get("name_from_addr")
                    or ""
                ).strip(),

                "name_from_addr_corrected": (
                    row.get("name_from_addr_corrected")
                    or ""
                ).strip(),

                "source_file": (
                    row.get("source_file")
                    or ""
                ).strip(),
            })

    return rules


def slugify_logradouro(text):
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
        r"\s+",
        "",
        text
    )

    text = re.sub(
        r"[^a-z0-9]",
        "",
        text
    )

    return text


def build_new_filename(
    original_filename,
    old_tag,
    new_tag,
    new_name
):
    path = Path(original_filename)

    parts = path.stem.split("_")

    if len(parts) < 4:
        print(
            f"WARNING: Unexpected filename format: "
            f"{path.name}"
        )

        return original_filename

    old_slug_part = parts[2]

    match = re.match(
        r"^(\d{4})(.*)$",
        old_slug_part
    )

    if not match:
        print(
            f"WARNING: Could not parse segment: "
            f"{old_slug_part}"
        )

        return original_filename

    prefix = match.group(1)

    new_slug = slugify_logradouro(
        new_name
    )

    parts[2] = f"{prefix}{new_slug}"

    new_filename = "_".join(parts)

    new_filename = new_filename.replace(
        "unmatch",
        "match"
    )

    if old_tag != new_tag:
        new_filename = new_filename.replace(
            old_tag.replace(":", ""),
            new_tag.replace(":", "")
        )

    return (
        new_filename
        + path.suffix
    )


def rename_related_files(
    city_geocodigo,
    old_filename,
    new_filename
):
    if old_filename == new_filename:
        return Path(
            f"output/{city_geocodigo}/final_addresses_to_osm/{old_filename}"
        )

    final_path = None

    for folder_name in RELATED_FOLDERS:
        folder = Path(
            f"output/{city_geocodigo}/{folder_name}"
        )

        if not folder.exists():
            continue

        old_path = folder / old_filename

        if not old_path.exists():
            continue

        new_path = folder / new_filename

        if new_path.exists():
            new_path.unlink()

        shutil.move(
            str(old_path),
            str(new_path)
        )

        print(
            f"RENAMED:\n"
            f"FROM: {old_path}\n"
            f"TO:   {new_path}\n"
        )

        old_osm = old_path.with_suffix(".osm")

        if old_osm.exists():
            new_osm = new_path.with_suffix(".osm")

            if new_osm.exists():
                new_osm.unlink()

            shutil.move(
                str(old_osm),
                str(new_osm)
            )

            print(
                f"RENAMED OSM:\n"
                f"FROM: {old_osm}\n"
                f"TO:   {new_osm}\n"
            )

        if folder_name == "final_addresses_to_osm":
            final_path = new_path

    return final_path


def process_file(
    city_geocodigo,
    file_path,
    rule
):
    print("\n===================================================")
    print(f"PROCESSING FILE: {file_path.name}")
    print("RULE:")
    print(rule)
    print("===================================================\n")

    modified = False

    old_tag = rule["name_from_addr"]

    new_tag = (
        rule["name_from_addr_corrected"]
        or old_tag
    )

    print(f"old_tag = {old_tag}")
    print(f"new_tag = {new_tag}")

    temp_file = file_path.with_suffix(".tmp")

    with open(
        file_path,
        "r",
        encoding="utf-8-sig",
        newline=""
    ) as fin, open(
        temp_file,
        "w",
        encoding="utf-8",
        newline=""
    ) as fout:

        reader = csv.DictReader(fin)

        fieldnames = list(
            reader.fieldnames
        )

        writer = csv.DictWriter(
            fout,
            fieldnames=fieldnames
        )

        writer.writeheader()

        row_number = 0

        for row in reader:
            row_number += 1

            original_value = (
                row.get(old_tag)
                or ""
            )

            value = normalize_text(
                original_value
            )

            expected = normalize_text(
                rule["name"]
            )

            print("-----------------------------------")
            print(f"ROW {row_number}")

            print(
                f"RAW VALUE:      {repr(original_value)}"
            )

            print(
                f"NORMALIZED:     {repr(value)}"
            )

            print(
                f"EXPECTED RAW:   {repr(rule['name'])}"
            )

            print(
                f"EXPECTED NORM:  {repr(expected)}"
            )

            if value == expected:
                print(">>> MATCH FOUND <<<")

                modified = True

                corrected_value = (
                    rule["name_corrected"]
                )

                if old_tag == new_tag:
                    print(
                        "Updating same column"
                    )

                    row[old_tag] = (
                        corrected_value
                    )

                else:
                    print(
                        f"Moving value "
                        f"from {old_tag} "
                        f"to {new_tag}"
                    )

                    row[new_tag] = (
                        corrected_value
                    )

                    row[old_tag] = ""

                print("ROW AFTER:")
                print(row)

            else:
                print("No match")

            writer.writerow(row)

    if modified:
        temp_file.replace(file_path)

        print("\nFILE UPDATED")

        new_filename = build_new_filename(
            file_path.name,
            old_tag,
            new_tag,
            rule["name_corrected"]
        )

        print(
            f"\nNEW FILENAME:\n"
            f"{new_filename}\n"
        )

        new_path = rename_related_files(
            city_geocodigo,
            file_path.name,
            new_filename
        )

        return new_path

    else:
        temp_file.unlink(
            missing_ok=True
        )

        print("\nNO MODIFICATIONS\n")

        return file_path


def normalize_logradouro(
    city_geocodigo
):
    source_csv = Path(
        f"manual_normalizer/"
        f"normalize_logradouro/"
        f"{city_geocodigo}.csv"
    )

    target_folder = Path(
        f"output/{city_geocodigo}/"
        f"final_addresses_to_osm"
    )

    if not source_csv.exists():
        print(
            f"WARNING: Source CSV does not exist: "
            f"{source_csv}"
        )

        return

    rules = load_rules(
        source_csv
    )

    # Load suburb mapping for fallback resolution
    suburb_mapping = load_suburb_mapping(city_geocodigo)

    renamed_map = {}

    for rule in rules:
        source_file = (
            renamed_map.get(
                rule["source_file"],
                rule["source_file"]
            )
        )

        print("\n########################################")
        print(f"SEARCHING FILE: {source_file}")
        print("########################################\n")

        matching_files = list(
            target_folder.glob(source_file)
        )

        # ------------------------------------------------------------------
        # FALLBACK: If file not found, check if suburb was renamed/emptied
        # ------------------------------------------------------------------
        if not matching_files and suburb_mapping:
            parts = source_file.split("_")
            if len(parts) >= 2:
                old_suburb_slug = parts[1]
                # Find which original suburb matches this slug
                matched_orig_suburb = None
                for orig, corr in suburb_mapping.items():
                    if slugify_suburb(orig) == old_suburb_slug:
                        matched_orig_suburb = orig
                        break
                
                if matched_orig_suburb is not None:
                    corrected_suburb = suburb_mapping[matched_orig_suburb]
                    # If corrected is empty, use 'sembairro'
                    new_suburb_slug = slugify_suburb(corrected_suburb)
                    
                    parts[1] = new_suburb_slug
                    fallback_source_file = "_".join(parts)
                    
                    print(f" Suburb renamed. Trying fallback filename: {fallback_source_file}")
                    matching_files = list(target_folder.glob(fallback_source_file))

        print(
            f"MATCHING FILES FOUND: "
            f"{len(matching_files)}"
        )

        if not matching_files:
            print(
                f"WARNING: No target file found"
            )

            continue

        for file_path in matching_files:
            old_name = file_path.name

            new_path = process_file(
                city_geocodigo,
                file_path,
                rule
            )

            if (
                new_path
                and
                new_path.name != old_name
            ):
                renamed_map[
                    old_name
                ] = new_path.name


def main():
    if len(sys.argv) != 2:
        print(
            "Usage: python3 "
            "normalize_logradouro.py "
            "city_geocodigo"
        )

        sys.exit(1)

    normalize_logradouro(
        sys.argv[1]
    )


if __name__ == "__main__":
    main()
