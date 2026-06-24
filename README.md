# ⚜ Elysium — World Database

A self-contained database and browser for the homebrew world of **Elysium**.
Zero dependencies — just Python 3 (standard library only). SQLite under the
hood, with a small built-in web viewer so you can browse and search the whole
world in a browser.

> **Status:** the structure is built and working, seeded with a few clearly
> marked *placeholder* entries so the viewer renders. The real Elysium lore
> still needs to go in — see [Adding your lore](#adding-your-lore).

---

## Quick start

```bash
python3 build_db.py        # builds elysium.db from schema.sql + seed
python3 app.py             # serve the codex
# open http://localhost:8000
```

That's it. No `pip install`, no Node, no external services.

---

## What's in the world

The schema models a fantasy world as a set of typed entities plus a
relationship graph that links any of them to any other.

| Table            | What it holds                                       |
|------------------|-----------------------------------------------------|
| `regions`        | Continents, realms, planes (can nest via `parent_id`)|
| `locations`      | Cities, dungeons, landmarks, ruins                  |
| `species`        | Ancestries and notable peoples                      |
| `factions`       | Kingdoms, guilds, cults, orders                     |
| `characters`     | NPCs, heroes, villains, historical figures          |
| `deities`        | Gods and powers of the pantheon                     |
| `magic_systems`  | Schools and traditions of magic                     |
| `items`          | Artifacts, relics, notable objects                  |
| `events`         | The timeline / history                              |
| `relationships`  | Labelled links: *X "serves" Y*, *A "at war with" B* |
| `tags` + `entity_tags` | Freeform labels on anything                   |

The `relationships` table is what makes this a *world* and not just lists:
the viewer shows every connection on each entity's page, in both directions.

---

## Adding your lore

The database is built from SQL files (the `.db` itself is gitignored and
always rebuildable). To put your own world in:

1. **Wipe the placeholder data** and start clean:
   ```bash
   python3 build_db.py --fresh --no-seed
   ```
2. **Write your lore** as a SQL file (e.g. `my_lore.sql`) following the same
   `INSERT` style as `seed_example.sql`, then load it:
   ```bash
   python3 build_db.py --fresh --seed my_lore.sql
   ```

Or — easiest — **just paste your notes to Claude** and have it generate the
seed file for you from your descriptions. That's the intended workflow: you
describe Elysium, the database gets written for you.

---

## Build script options

```bash
python3 build_db.py            # schema + example seed
python3 build_db.py --fresh    # delete and rebuild from scratch
python3 build_db.py --no-seed  # schema only, empty world
python3 build_db.py --seed FILE  # apply an extra seed file (repeatable)
```

## Viewer options

```bash
python3 app.py --port 9000     # different port
python3 app.py --db other.db   # point at a different database
```

---

## Files

```
schema.sql         table definitions (the shape of the world)
seed_example.sql   placeholder demo data — REPLACE with your lore
build_db.py        builds elysium.db from the .sql files
app.py             zero-dependency web viewer
elysium.db         the built database (gitignored, rebuildable)
```
