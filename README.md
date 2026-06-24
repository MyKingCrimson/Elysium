# ⚜ Elysium — World Database

A self-contained database and browser for the homebrew world of **Elysium**,
the fractured continent of **Aster Eve**. Zero dependencies — just Python 3
(standard library only). SQLite under the hood, with a small built-in web
viewer so you can browse and search the whole world in a browser.

> **Status:** fully built and **seeded with the world of Elysium**, drawn from
> *The First Sourcebook* (Veshen Von Honenheim, 103rd year of the Aftermath).
> 250+ entries: 12 regions, 23 cities and sites, 20 peoples and great
> creatures, the full divine hierarchy of 25 gods, 30 factions and houses,
> 18 figures of note, 14 artifacts, 12 traditions of magic, and a 21-event
> timeline from the Creator's departure to the Carriage's arrival at
> Hearthholm — woven together by 65 relationships.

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

## The map

The **🗺️ Map** tab renders the hand-drawn map of Aster Eve
(`static/aster-eve-map.jpg`) with interactive markers: gold dots for cities and
settlements, teal diamonds for regions and seas. Hover a marker to see its name
and hook; click it to jump to that entry. Marker positions live in the
`map_x` / `map_y` columns (percent of width/height) on `locations` and
`regions`, so adding a pin is just setting two numbers on a row.

---

## Extending or editing the world

The database is built from SQL files (the `.db` itself is gitignored and
always rebuildable). The world lives in **`elysium_seed.sql`**.

- **To add or change lore:** edit `elysium_seed.sql` (follow the existing
  `INSERT` style — it's grouped by table with stable numeric ids), then rebuild:
  ```bash
  python3 build_db.py --fresh
  ```
- **To start from an empty world** (schema only, no entries):
  ```bash
  python3 build_db.py --fresh --no-seed
  ```
- **To layer extra lore** on top from another file:
  ```bash
  python3 build_db.py --fresh --seed my_additions.sql
  ```

Or — easiest — **just describe the new lore to Claude** and have it write the
SQL for you. That's the intended workflow: you describe Elysium, the database
gets written for you.

---

## Build script options

```bash
python3 build_db.py            # schema + the Elysium seed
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
schema.sql              table definitions (the shape of the world)
elysium_seed.sql        the world of Elysium — all entries, links, map coords
build_db.py             builds elysium.db from the .sql files
app.py                  zero-dependency web viewer (browse, search, map)
static/aster-eve-map.jpg  the world map, served by the /map view
elysium.db              the built database (gitignored, rebuildable)
```
