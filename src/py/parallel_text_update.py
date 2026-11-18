import os
import sys
import psycopg2
from multiprocessing import Pool, cpu_count
from tqdm import tqdm

# Configuration
DB_PARAMS = {
    "dbname": "ibge_censo2022_addr_coord",
    "user": "postgres",
    "password": "postgres",
    "host": "localhost",
    "port": 5432
}
CHUNK_SIZE = 1_000
CPU_USAGE_FRACTION = 0.75  # Use 75% of CPU cores

# Get CLI arguments
if len(sys.argv) < 2:
    print("Usage: python3 parallel_text_update.py <field_name> [geocode] [reset]")
    sys.exit(1)

FIELD = sys.argv[1]
GEOCODE = None
RESET = False

for arg in sys.argv[2:]:
    if arg.lower() == 'reset':
        RESET = True
    elif arg.isdigit():
        GEOCODE = arg

SCHEMA = f"{FIELD.lower()}" + (f"_{GEOCODE}" if GEOCODE else "")

def run_sql(sql, params=None):
    conn = psycopg2.connect(**DB_PARAMS)
    cur = conn.cursor()
    if params:
        cur.execute(sql, params)
    else:
        cur.execute(sql)
    conn.commit()
    cur.close()
    conn.close()


def fetch_one(sql, params=None):
    conn = psycopg2.connect(**DB_PARAMS)
    cur = conn.cursor()
    cur.execute(sql, params or ())
    result = cur.fetchone()[0]
    cur.close()
    conn.close()
    return result

def field_exists():
    return fetch_one("""
        SELECT EXISTS (
            SELECT 1
            FROM information_schema.columns
            WHERE table_schema = 'public'
              AND table_name = 'dados_tipos_corrigidos'
              AND column_name = %s
        );
    """, (FIELD,))

def table_exists(tablename):
    return fetch_one("""
        SELECT EXISTS (
            SELECT FROM information_schema.tables 
            WHERE table_schema = %s AND table_name = %s
        );
    """, (SCHEMA, tablename))

def initialize():
    print("[1/5] Initializing schema and base tables...")
    
    if RESET:
        print("  -> Reset requested. Dropping schema...")
        run_sql(f"DROP SCHEMA IF EXISTS {SCHEMA} CASCADE;")
    
    where_clause = f"WHERE \"{FIELD}\" IS NOT NULL"
    if GEOCODE:
        where_clause += f" AND \"COD_SETOR\" LIKE '{GEOCODE}%'"

    run_sql(f"CREATE SCHEMA IF NOT EXISTS {SCHEMA};")

    if not table_exists("list"):
        print("  -> Creating list table...")
        run_sql(f"""
            CREATE TABLE {SCHEMA}.list AS
            SELECT row_number() OVER (ORDER BY "{FIELD}" ASC) AS id,
                   "{FIELD}"
                    FROM (
                           SELECT DISTINCT "{FIELD}"
                           FROM public.dados_tipos_corrigidos
                           {where_clause}
                         ) sub;
        """,None)
    else:
        print("  -> List table already exists, skipping.")

    if not table_exists("dictionary"):
        print("  -> Creating dictionary table...")
        run_sql(f"""
            CREATE TABLE {SCHEMA}.dictionary AS
            SELECT *
            FROM dictionary.replace_from_to
            WHERE field_name = %s
              AND replace_to IS NOT NULL
              AND replace_to <> initcap(replace_from); -- Avoid slow database replacements
        """, (FIELD,))
    else:
        print("  -> Dictionary table already exists, skipping.")

def get_total_chunks():
    total = fetch_one(f"SELECT COUNT(*) FROM {SCHEMA}.list")
    return (total + CHUNK_SIZE - 1) // CHUNK_SIZE

def count_completed_parts(total_chunks):
    return fetch_one("""
        SELECT COUNT(*) FROM information_schema.tables
        WHERE table_schema = %s AND table_name ~ '^part[0-9]{4}$'
    """, (SCHEMA,))

def process_chunk(chunk_index):
    offset = chunk_index * CHUNK_SIZE
    part_name = f"part{chunk_index:04}"
    table_name = f"{SCHEMA}.{part_name}"

    if table_exists(part_name):
        return

    geocode_value = "NULL" if GEOCODE is None else str(GEOCODE)
    
    sql = f"""
        CREATE TABLE {table_name} AS
        SELECT "{FIELD}",
               public.format_text("{FIELD}", '{FIELD}', '{SCHEMA}.dictionary', {geocode_value}) AS {FIELD.lower()}_formatted
        FROM {SCHEMA}.list
        WHERE id > %s AND id <= %s;
    """

    run_sql(sql, (offset, offset + CHUNK_SIZE))


def merge_parts_and_cleanup(total_chunks):
    print("[5/5] Merging parts and cleaning up...")
    run_sql(f"DROP TABLE IF EXISTS {SCHEMA}.final;")

    union_sql = " UNION ALL ".join([
        f"SELECT * FROM {SCHEMA}.part{chunk_index:04}"
        for chunk_index in range(total_chunks)
    ])
    run_sql(f"CREATE TABLE {SCHEMA}.final AS {union_sql};")

    for chunk_index in range(total_chunks):
        run_sql(f"DROP TABLE IF EXISTS {SCHEMA}.part{chunk_index:04};")

if __name__ == "__main__":
    if not field_exists():
        print(f"Field '{FIELD}' not found in public.dados_tipos_corrigidos.")
        sys.exit(1)

    if table_exists("final") and not RESET:
        print("Final table already exists. Skipping all processing.")
        sys.exit(0)

    initialize()
    total_chunks = get_total_chunks()

    completed_parts = count_completed_parts(total_chunks)
    if completed_parts == total_chunks:
        print("All chunks already processed. Proceeding to merge and cleanup...")
    else:
        print(f"{completed_parts}/{total_chunks} chunks complete. Resuming...")
        with Pool(round(cpu_count() * CPU_USAGE_FRACTION)) as pool:
            for _ in tqdm(pool.imap_unordered(process_chunk, range(total_chunks)), total=total_chunks):
                pass

    merge_parts_and_cleanup(total_chunks)
    print("Done!")

