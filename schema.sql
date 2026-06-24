-- ============================================================================
--  ELYSIUM — World Database Schema
--  A homebrew fantasy world database (SQLite)
--
--  Design notes:
--    * Every "thing" in the world is an entity in its own typed table.
--    * Tables share a common spine (id, name, summary, description, created_at)
--      so the web viewer can render any of them with one generic template.
--    * Cross-cutting links (who serves whom, what happened where) live in the
--      `relationships` table so the world can be a graph, not just a hierarchy.
--    * `tags` + `entity_tags` let you slap freeform labels on anything.
-- ============================================================================

PRAGMA foreign_keys = ON;

-- ----------------------------------------------------------------------------
--  REGIONS — continents, realms, planes; the broad strokes of the map
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS regions (
    id          INTEGER PRIMARY KEY,
    name        TEXT    NOT NULL UNIQUE,
    kind        TEXT,                     -- continent / realm / plane / ocean...
    climate     TEXT,
    summary     TEXT,                     -- one-line hook
    description TEXT,                     -- full lore
    parent_id   INTEGER REFERENCES regions(id) ON DELETE SET NULL,  -- sub-regions
    map_x       REAL,                     -- marker position on the world map, % of width
    map_y       REAL,                     -- marker position on the world map, % of height
    created_at  TEXT    DEFAULT (datetime('now'))
);

-- ----------------------------------------------------------------------------
--  LOCATIONS — cities, dungeons, landmarks, ruins; things you can stand in
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS locations (
    id          INTEGER PRIMARY KEY,
    name        TEXT    NOT NULL,
    kind        TEXT,                     -- city / town / dungeon / landmark / ruin
    region_id   INTEGER REFERENCES regions(id) ON DELETE SET NULL,
    population  INTEGER,
    ruler       TEXT,                     -- quick free-text; link via relationships for detail
    summary     TEXT,
    description TEXT,
    map_x       REAL,                     -- marker position on the world map, % of width
    map_y       REAL,                     -- marker position on the world map, % of height
    created_at  TEXT    DEFAULT (datetime('now'))
);

-- ----------------------------------------------------------------------------
--  SPECIES — playable / notable ancestries and creatures
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS species (
    id          INTEGER PRIMARY KEY,
    name        TEXT    NOT NULL UNIQUE,
    lifespan    TEXT,
    homeland_id INTEGER REFERENCES regions(id) ON DELETE SET NULL,
    summary     TEXT,
    description TEXT,
    created_at  TEXT    DEFAULT (datetime('now'))
);

-- ----------------------------------------------------------------------------
--  FACTIONS — kingdoms, guilds, cults, orders, armies
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS factions (
    id           INTEGER PRIMARY KEY,
    name         TEXT    NOT NULL UNIQUE,
    kind         TEXT,                    -- kingdom / guild / cult / order / clan
    alignment    TEXT,                    -- freeform: "lawful", "zealous", etc.
    headquarters INTEGER REFERENCES locations(id) ON DELETE SET NULL,
    parent_id    INTEGER REFERENCES factions(id) ON DELETE SET NULL,  -- sub-houses, sub-cults
    summary      TEXT,
    description  TEXT,
    created_at   TEXT    DEFAULT (datetime('now'))
);

-- ----------------------------------------------------------------------------
--  CHARACTERS — NPCs, heroes, villains, historical figures
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS characters (
    id          INTEGER PRIMARY KEY,
    name        TEXT    NOT NULL,
    title       TEXT,                     -- "the Ashen Queen", "First Knight"
    species_id  INTEGER REFERENCES species(id)   ON DELETE SET NULL,
    faction_id  INTEGER REFERENCES factions(id)  ON DELETE SET NULL,
    location_id INTEGER REFERENCES locations(id) ON DELETE SET NULL,  -- current whereabouts
    status      TEXT,                     -- alive / dead / missing / ascended
    summary     TEXT,
    description TEXT,
    created_at  TEXT    DEFAULT (datetime('now'))
);

-- ----------------------------------------------------------------------------
--  DEITIES — gods, primordials, powers of the pantheon
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS deities (
    id          INTEGER PRIMARY KEY,
    name        TEXT    NOT NULL UNIQUE,
    title       TEXT,
    category    TEXT,                     -- Primordial / Nature God / Contemporary God /
                                          -- Aspect / Calamity / Eldritch Entity / Outer God
    domain      TEXT,                     -- "war, fire", "the harvest"
    alignment   TEXT,
    status      TEXT,                     -- active / fallen / hidden / departed / dead
    symbol      TEXT,
    summary     TEXT,
    description TEXT,
    created_at  TEXT    DEFAULT (datetime('now'))
);

-- ----------------------------------------------------------------------------
--  MAGIC — magic systems, schools, traditions
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS magic_systems (
    id          INTEGER PRIMARY KEY,
    name        TEXT    NOT NULL UNIQUE,
    source      TEXT,                     -- divine / arcane / blood / runic...
    summary     TEXT,
    description TEXT,
    created_at  TEXT    DEFAULT (datetime('now'))
);

-- ----------------------------------------------------------------------------
--  ITEMS — artifacts, relics, notable weapons & objects
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS items (
    id           INTEGER PRIMARY KEY,
    name         TEXT    NOT NULL,
    kind         TEXT,                    -- weapon / artifact / relic / tome
    rarity       TEXT,
    owner_id     INTEGER REFERENCES characters(id) ON DELETE SET NULL,
    location_id  INTEGER REFERENCES locations(id)  ON DELETE SET NULL,
    summary      TEXT,
    description  TEXT,
    created_at   TEXT    DEFAULT (datetime('now'))
);

-- ----------------------------------------------------------------------------
--  EVENTS — the timeline / history of the world
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS events (
    id           INTEGER PRIMARY KEY,
    name         TEXT    NOT NULL,
    era          TEXT,                    -- "Age of Ash", "Second Dawn"
    year_label   TEXT,                    -- freeform in-world date, e.g. "112 AR"
    sort_year    INTEGER,                 -- numeric for ordering the timeline
    location_id  INTEGER REFERENCES locations(id) ON DELETE SET NULL,
    summary      TEXT,
    description  TEXT,
    created_at   TEXT    DEFAULT (datetime('now'))
);

-- ----------------------------------------------------------------------------
--  RELATIONSHIPS — the graph: any entity to any entity, with a labelled edge
--    e.g. (character #3) --"serves"--> (faction #1)
--         (faction #1)   --"at war with"--> (faction #2)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS relationships (
    id          INTEGER PRIMARY KEY,
    from_type   TEXT    NOT NULL,         -- table name: 'characters', 'factions'...
    from_id     INTEGER NOT NULL,
    relation    TEXT    NOT NULL,         -- "serves", "rules", "at war with", "child of"
    to_type     TEXT    NOT NULL,
    to_id       INTEGER NOT NULL,
    notes       TEXT
);

-- ----------------------------------------------------------------------------
--  TAGS — freeform labels attachable to any entity
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS tags (
    id    INTEGER PRIMARY KEY,
    name  TEXT NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS entity_tags (
    tag_id      INTEGER NOT NULL REFERENCES tags(id) ON DELETE CASCADE,
    entity_type TEXT    NOT NULL,
    entity_id   INTEGER NOT NULL,
    PRIMARY KEY (tag_id, entity_type, entity_id)
);

-- ----------------------------------------------------------------------------
--  Helpful indexes
-- ----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_locations_region  ON locations(region_id);
CREATE INDEX IF NOT EXISTS idx_characters_faction ON characters(faction_id);
CREATE INDEX IF NOT EXISTS idx_characters_location ON characters(location_id);
CREATE INDEX IF NOT EXISTS idx_events_sort        ON events(sort_year);
CREATE INDEX IF NOT EXISTS idx_rel_from           ON relationships(from_type, from_id);
CREATE INDEX IF NOT EXISTS idx_rel_to             ON relationships(to_type, to_id);
