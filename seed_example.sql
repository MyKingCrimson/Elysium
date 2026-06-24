-- ============================================================================
--  seed_example.sql — PLACEHOLDER demo data.
--
--  This is NOT your Elysium. It exists only so the web viewer has something to
--  render before you add your real lore. A handful of generic fantasy entries
--  show how the tables and the relationship-graph fit together.
--
--  >>> Replace all of this with your actual world. <<<
--  Rebuild clean any time with:   python3 build_db.py --fresh --no-seed
--  ...then load your own seed:    python3 build_db.py --fresh --seed my_lore.sql
-- ============================================================================

-- Regions ---------------------------------------------------------------------
INSERT INTO regions (id, name, kind, climate, summary, description) VALUES
  (1, 'The Heartlands', 'continent', 'temperate',
   'The central, much-contested continent of the known world.',
   'Rolling farmland and old stone roads connect the great cities. Whoever holds the Heartlands is said to hold the future.'),
  (2, 'The Ashreach', 'region', 'volcanic',
   'A scarred waste of black glass and ember winds.',
   'Once a kingdom, now a ruin of cinders. Few go there; fewer return.');

-- Locations -------------------------------------------------------------------
INSERT INTO locations (id, name, kind, region_id, population, ruler, summary, description) VALUES
  (1, 'Caldun', 'city', 1, 84000, 'The Iron Council',
   'The walled capital of the Heartlands.',
   'A city of grey towers and a thousand bells, seat of trade and law.'),
  (2, 'Emberhold', 'ruin', 2, 0, NULL,
   'A fortress drowned in ash at the edge of the Ashreach.',
   'Its black gates still stand, though nothing living guards them.');

-- Species ---------------------------------------------------------------------
INSERT INTO species (id, name, lifespan, homeland_id, summary, description) VALUES
  (1, 'Humankind', '~80 years', 1, 'Adaptable and ambitious.',
   'The most numerous people of the Heartlands.'),
  (2, 'The Cinderborn', 'unknown', 2, 'Ash-skinned folk said to be born of the Ashreach itself.',
   'Rare, secretive, and warm to the touch even in winter.');

-- Factions --------------------------------------------------------------------
INSERT INTO factions (id, name, kind, alignment, headquarters, summary, description) VALUES
  (1, 'The Iron Council', 'government', 'lawful', 1,
   'The ruling oligarchy of Caldun.',
   'Twelve seats, twelve votes, and a great deal of quiet bribery.'),
  (2, 'The Ashen Hand', 'cult', 'zealous', 2,
   'Worshippers of the fire that ended the old kingdom.',
   'They believe the Ashreach is not a grave but a promise.');

-- Deities ---------------------------------------------------------------------
INSERT INTO deities (id, name, title, domain, alignment, symbol, summary, description) VALUES
  (1, 'Veyra', 'The Kindled', 'fire, rebirth', 'neutral', 'an open flame',
   'Goddess of fire and what rises from ashes.',
   'Both the cult of the Ashen Hand and ordinary hearth-keepers pray to her — for different reasons.');

-- Magic systems ---------------------------------------------------------------
INSERT INTO magic_systems (id, name, source, summary, description) VALUES
  (1, 'Emberweaving', 'elemental', 'Drawing and shaping living flame.',
   'A dangerous art most common among the Cinderborn; it burns the careless from the inside out.');

-- Items -----------------------------------------------------------------------
INSERT INTO items (id, name, kind, rarity, owner_id, location_id, summary, description) VALUES
  (1, 'The Cinder Crown', 'artifact', 'legendary', NULL, 2,
   'The molten crown of the fallen Ash King.',
   'Said to still smoulder in the deepest vault of Emberhold.');

-- Characters ------------------------------------------------------------------
INSERT INTO characters (id, name, title, species_id, faction_id, location_id, status, summary, description) VALUES
  (1, 'Maren Holt', 'First Voice', 1, 1, 1, 'alive',
   'The sharp-tongued leader of the Iron Council.',
   'Came up from the dockside wards; trusts no one and is rarely wrong to.'),
  (2, 'Sera of the Ash', 'High Ember', 2, 2, 2, 'alive',
   'Prophet of the Ashen Hand.',
   'Claims to hear Veyra in the crackle of every fire.');

-- Events (timeline) -----------------------------------------------------------
INSERT INTO events (id, name, era, year_label, sort_year, location_id, summary, description) VALUES
  (1, 'The Burning of Emberhold', 'Old Kingdom', '0 (Year of Ash)', 0, 2,
   'The cataclysm that created the Ashreach.',
   'The old kingdom fell in a single night of fire. No one agrees on why.'),
  (2, 'Founding of the Iron Council', 'Age of Bells', '212 AA', 212, 1,
   'Caldun replaces its kings with a council of twelve.',
   'After the last monarch died heirless, the merchant houses seized the moment.');

-- Relationships (the graph) ---------------------------------------------------
INSERT INTO relationships (from_type, from_id, relation, to_type, to_id, notes) VALUES
  ('characters', 1, 'leads',        'factions',  1, 'as First Voice'),
  ('characters', 2, 'leads',        'factions',  2, 'as High Ember'),
  ('factions',   1, 'opposes',      'factions',  2, 'open hostility'),
  ('characters', 2, 'venerates',    'deities',   1, NULL),
  ('factions',   2, 'venerates',    'deities',   1, NULL),
  ('items',      1, 'hidden in',    'locations', 2, NULL),
  ('species',    2, 'native to',    'regions',   2, NULL);
