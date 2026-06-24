#!/usr/bin/env python3
"""
build_db.py — (re)build the Elysium SQLite database from schema + seed files.

Usage:
    python3 build_db.py                # builds elysium.db from schema.sql (+ seed_example.sql if present)
    python3 build_db.py --fresh        # delete existing elysium.db first
    python3 build_db.py --no-seed      # schema only, no example/seed data
    python3 build_db.py --seed FILE    # also apply an extra seed SQL file (repeatable)

The database file is gitignored — it is always rebuildable from the .sql files,
which ARE tracked. Edit the .sql files (or load_lore.py) to change the world.
"""
import argparse
import os
import sqlite3
import sys

ROOT = os.path.dirname(os.path.abspath(__file__))
DB_PATH = os.path.join(ROOT, "elysium.db")
SCHEMA = os.path.join(ROOT, "schema.sql")
DEFAULT_SEEDS = ["seed_example.sql"]  # applied unless --no-seed


def apply_sql_file(conn, path):
    with open(path, "r", encoding="utf-8") as fh:
        conn.executescript(fh.read())
    print(f"  applied {os.path.relpath(path, ROOT)}")


def main():
    ap = argparse.ArgumentParser(description="Build the Elysium world database.")
    ap.add_argument("--fresh", action="store_true", help="delete existing DB first")
    ap.add_argument("--no-seed", action="store_true", help="schema only, skip seed data")
    ap.add_argument("--seed", action="append", default=[], help="extra seed SQL file (repeatable)")
    args = ap.parse_args()

    if args.fresh and os.path.exists(DB_PATH):
        os.remove(DB_PATH)
        print(f"removed {os.path.relpath(DB_PATH, ROOT)}")

    conn = sqlite3.connect(DB_PATH)
    conn.execute("PRAGMA foreign_keys = ON;")

    if not os.path.exists(SCHEMA):
        sys.exit(f"error: {SCHEMA} not found")
    print("building schema...")
    apply_sql_file(conn, SCHEMA)

    seeds = [] if args.no_seed else list(DEFAULT_SEEDS)
    seeds += args.seed
    for seed in seeds:
        path = seed if os.path.isabs(seed) else os.path.join(ROOT, seed)
        if os.path.exists(path):
            print("seeding...")
            apply_sql_file(conn, path)
        elif seed not in DEFAULT_SEEDS:
            sys.exit(f"error: seed file not found: {seed}")

    conn.commit()
    conn.close()
    print(f"done -> {os.path.relpath(DB_PATH, ROOT)}")


if __name__ == "__main__":
    main()
