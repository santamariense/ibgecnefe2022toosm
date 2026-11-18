import csv

INPUT_FILE = "dsc_estabelecimento_manual_tagging_simplified.csv"
OUTPUT_FILE = "dsc_estabelecimento_manual_tagging_simplified_unwrapped.csv"

# Mandatory columns (always first, fixed order)
BASE_COLUMNS = [
    "DSC_ESTABELECIMENTO","NOT_A_TAG:_ignore_me","description","name","amenity","building","club",
    "craft","healthcare","landuse","leisure","man_made","natural","office",
    "place","power","shop","tourism","aeroway"
]

def normalize_key(key: str) -> str:
    key = key.strip()
    if key == "ignore_me":
        return "NOT_A_TAG:_ignore_me"
    return key

def parse_tags(tags_value: str):
    tags_dict = {}

    if not tags_value:
        return tags_dict

    parts = tags_value.split("|")
    for part in parts:
        part = part.strip()
        if "=" not in part:
            continue

        key, value = part.split("=", 1)
        key = normalize_key(key.strip())
        value = value.strip()

        tags_dict[key] = value

    return tags_dict

def detect_delimiter(filepath):
    with open(filepath, encoding="utf-8") as f:
        first_line = f.readline()
        if "\t" in first_line:
            return "\t"
        return ","

def escape_csv(value: str) -> str:
    """Escape and quote only non-empty values"""
    if value == "":
        return ""

    # Replace single quote with ^
    value = value.replace("'", "^")

    # Escape double quotes for CSV
    value = value.replace('"', '""')

    return f'"{value}"'

def main():
    delimiter = detect_delimiter(INPUT_FILE)

    rows = []
    all_keys = set()

    # Read input
    with open(INPUT_FILE, newline="", encoding="utf-8") as csvfile:
        reader = csv.DictReader(csvfile, delimiter=delimiter)

        for row in reader:
            dsc = row.get("DSC_ESTABELECIMENTO", "").strip()
            tags_raw = row.get("tags", "")

            tags = parse_tags(tags_raw)

            all_keys.update(tags.keys())
            rows.append((dsc, tags))

    # Remove base columns from discovered keys
    extra_keys = sorted(k for k in all_keys if k not in BASE_COLUMNS)

    # Final column order
    final_columns = BASE_COLUMNS + extra_keys

    # Write output manually (to control quoting)
    with open(OUTPUT_FILE, "w", encoding="utf-8") as f:

        # Header (always quoted)
        header = ",".join([f'"{col}"' for col in final_columns])
        f.write(header + "\n")

        # Rows
        for dsc, tags in rows:
            row_values = []

            for col in final_columns:
                if col == "DSC_ESTABELECIMENTO":
                    value = dsc
                else:
                    value = tags.get(col, "")

                row_values.append(escape_csv(value))

            f.write(",".join(row_values) + "\n")

    print(f"Unwrapped CSV generated: {OUTPUT_FILE}")


if __name__ == "__main__":
    main()
