--!strict
-- Purpose: shared types for lore data (questlines, NPCs, dialogue, in-world documents).
-- Dependencies: none. Pure type definitions; no logic.
-- Public API: exported types QuestLine, Stage, Npc, DialogueNode, Reply, Condition, Effect, Document.

-- How faithful a piece of text is to the sourcebook:
--   "book"    = taken from the book (quoted or closely paraphrased); src names the entry.
--   "derived" = new wording, but every fact in it is in the book.
--   "new"     = invented for the game; needs the owner's OK before it ships.
export type Canon = "book" | "derived" | "new"

-- The ten playable peoples, spelled as the game shows them.
export type People = "Human" | "Dwarf" | "Vampire" | "Werewolf" | "HighElf"
	| "SwampbornElf" | "Tiefling" | "Orc" | "Aesir" | "Vanir"

-- Conditions are checked on the server. All listed conditions must hold.
export type Condition = {
	stageAtLeast: { quest: string, stage: string }?,
	stageIs: { quest: string, stage: string }?,
	flag: string?,        -- per-player flag is set
	notFlag: string?,     -- per-player flag is not set
	marked: string?,      -- place id: the map has a marker of that name
	notMarked: string?,   -- place id: it has none yet
	people: { People }?,  -- speaker's people is one of these
}

-- Effects are applied by the server only, never by the client.
-- Amounts (xp, coin) live in game config under the named key, never here.
export type Effect = {
	setFlag: string?,
	startQuest: string?,
	setStage: { quest: string, stage: string }?,
	giveItem: string?,       -- item id from ItemData
	openDocument: string?,   -- document id in this file's documents table
	reward: string?,         -- reward key in the reward config
	marked: string?,         -- place id: applied only once the map marks it
	notMarked: string?,      -- place id: applied only until then
}

export type Variant = { when: Condition, text: string }

export type Reply = {
	text: string,            -- first person, sentence case, one line
	tag: string?,            -- shown after " · ": "starts a quest", "costs coin", ...
	when: Condition?,        -- hidden unless this holds
	go: string?,             -- next node id; nil ends the talk
	effects: { Effect }?,
}

export type DialogueNode = {
	speaker: string,         -- npc id, or "self" for the player's own thought
	text: string,            -- one paragraph, three lines at most
	variants: { Variant }?,  -- first match replaces text
	replies: { Reply }?,     -- at most four; nil = "Continue" then go/next
	next: string?,
	effects: { Effect }?,    -- applied when the node is shown
	canon: Canon,
	src: string?,            -- sourcebook entry the facts come from
}

export type Npc = {
	id: string,
	name: string,            -- canon spelling; a title when the book gives no name
	role: string,            -- the line under the name in the Dialogue panel
	people: string,
	place: string,           -- place id in the world map
	greeting: string,        -- dialogue node id when talked to
	canon: Canon,
	src: string,
	notes: string?,          -- for writers only, never shown in game
}

export type Stage = {
	id: string,
	title: string,           -- journal heading, sentence case
	objective: string,       -- the interface's voice: plain, present tense
	variants: { { when: Condition, title: string?, objective: string? } }?, -- first match replaces title and objective
	canon: Canon,
	src: string?,
}

export type Document = {
	id: string,
	head: string,            -- what the document is, sentence case
	body: { string },        -- paragraphs, in the world's hand
	foot: string?,
	canon: Canon,
	src: string?,
}

export type QuestLine = {
	id: string,
	title: string,
	region: string,
	levels: { number },      -- { min, max }
	summary: string,         -- for writers and the journal's first page
	next: { string }?,       -- questline ids this one leads into
	stages: { Stage },
	npcs: { Npc },
	dialogue: { [string]: DialogueNode },
	documents: { [string]: Document },
}

return nil
