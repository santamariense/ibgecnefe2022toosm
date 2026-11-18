import psycopg2
import math
from xml.sax.saxutils import escape

# ===== DB CONFIG =====
DB_CONFIG = {
    "host": "localhost",
    "dbname": "ibge_censo2022_addr_coord",
    "user": "postgres",
    "password": "postgres",
}

TABLE = "pois.attachable_table"
FIELD = '"NOT_A_TAG:_all_osm_tags"'
IGNORE_FIELD = '"NOT_A_TAG:_ignore_me"'

OUTPUT_OSM = "output.osm"

# ===== GRID CONFIG =====
START_LAT = -29.7
START_LON = -53.7
STEP = 0.001  # ~100m


def xml_escape(value: str) -> str:
    return escape(value, {"'": "&apos;", '"': "&quot;"})


# ===== CONNECT =====
conn = psycopg2.connect(**DB_CONFIG)

# Use server-side cursor (true streaming)
cur = conn.cursor(name="stream_cursor")

# ===== COUNT DISTINCT =====
count_cur = conn.cursor()
count_cur.execute(f"""
    SELECT COUNT(*) FROM (
        SELECT DISTINCT {FIELD}
        FROM {TABLE}
        WHERE {FIELD} IS NOT NULL
          AND {FIELD} <> ''
          AND {IGNORE_FIELD} IS NOT TRUE
    ) sub
""")
total = count_cur.fetchone()[0]
count_cur.close()

print(f"Total DISTINCT rows: {total}")

grid_size = math.ceil(math.sqrt(total))
print(f"Grid: {grid_size} x {grid_size}")

# ===== MAIN QUERY =====
cur.execute(f"""
    SELECT DISTINCT {FIELD}
    FROM {TABLE}
    WHERE {FIELD} IS NOT NULL
      AND {FIELD} <> ''
      AND {IGNORE_FIELD} IS NOT TRUE
""")

# ===== WRITE OSM FILE =====
with open(OUTPUT_OSM, "w", encoding="utf-8") as f:
    f.write("<?xml version='1.0' encoding='UTF-8'?>\n")
    f.write("<osm version='0.6' generator='postgres-to-osm'>\n")

    node_id = -1
    i = 0

    for (tags_raw,) in cur:
        y = i // grid_size
        x = i % grid_size

        lat = START_LAT + (y * STEP)
        lon = START_LON + (x * STEP)

        f.write(
            f"  <node id='{node_id}' visible='true' lat='{lat}' lon='{lon}'>\n"
        )

        parts = tags_raw.split(" | ")

        for part in parts:
            if "=" not in part:
                continue

            k, v = part.split("=", 1)

            k = xml_escape(k.strip())
            v = xml_escape(v.strip())

            if k and v:
                f.write(f"    <tag k='{k}' v='{v}' />\n")

        f.write("  </node>\n")

        node_id -= 1
        i += 1

        if i % 10000 == 0:
            print(f"{i} processed...")

    f.write("</osm>\n")

cur.close()
conn.close()

print(f"Done. Wrote {i} nodes to {OUTPUT_OSM}")
