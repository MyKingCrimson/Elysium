--!strict
-- Purpose: faction PvP missions ("feuds"): a faction a character is sworn to asks for marks taken from players sworn
--   to one of its rivals or enemies. Owner's rules (Dec 15): only between sworn rivals, never against an unsworn
--   player, never on the Gilded Path (CombatServer's NoPvP parts already stop player hits there).
-- Dependencies: none (pure data). Read by LoreRegistry (checks every faction and that each pair is rival or enemy in
--   Factions.relations), LoreFeuds (rules) and FeudService (credit). Rewards are keys in LoreConfig.Rewards.
-- Public API: returns { feuds = { Feud } }.
--
-- A mark is a player of an `against` faction downed by the feud's holder (CombatServer's CombatDefeat event).
-- Briefs follow the design-system Dialogue panel: one paragraph, at most three lines. canon: derived = from the
-- book's values and scorns of the two factions; the quarrels themselves are in the book.

export type Feud = {
	id: string,
	faction: string, -- the faction that gives it; the holder must be sworn to it
	against: { string }, -- factions whose sworn players count; each is a rival or enemy of `faction`
	title: string,
	brief: string,
	marks: number,
	reward: string,
	canon: string,
	src: string,
}

local V = "IX Vessina Sangrata (the ten houses, three customs)"

local feuds: { Feud } = {
	-- Vessina Sangrata ---------------------------------------------------------------------------------------------
	{ id = "feud_first_glass", faction = "h_sangiovessa", against = { "h_aglionero", "new_wave" },
		title = "The first glass refused",
		brief = "Aglionero pours for itself and the stills outside the walls pour for anyone. The house keeps its word over years; remind them what a broken welcome costs. Three of theirs, brought low where the road allows it.",
		marks = 3, reward = "feud_house", canon = "derived", src = V },
	{ id = "feud_open_hand", faction = "h_aglionero", against = { "h_sangiovessa" },
		title = "Strength shown openly",
		brief = "Sangiovessa calls its patience a virtue. Aglionero calls it hiding. Show the city whose hand is stronger: three of the patient house, put on the ground in the open.",
		marks = 3, reward = "feud_house", canon = "derived", src = V },
	{ id = "feud_still_runners", faction = "new_wave", against = { "h_sangiovessa", "h_brunelcia" },
		title = "Break the monopoly",
		brief = "The old houses send their sworn to watch our stills. Every one of them we send home bruised is a night the copper runs. Three marks, and the next barrel has your name chalked on it.",
		marks = 3, reward = "feud_common", canon = "derived", src = V },
	{ id = "feud_barred_pages", faction = "h_nebbiarno", against = { "inquisition" },
		title = "What blood remembers",
		brief = "The Inquisition wants the barred research and sends its sworn to sniff at our doors. Blood remembers who came knocking. Turn two of them back, and make sure they remember it too.",
		marks = 2, reward = "feud_house", canon = "derived", src = V .. "; X The Inquisition" },

	-- Lumengard and the cults -----------------------------------------------------------------------------------------
	{ id = "feud_hidden_corruption", faction = "inquisition", against = { "amaria_cults", "thirteenth", "h_nebbiarno" },
		title = "Corruption found early",
		brief = "Some who swear to cults walk the roads wearing ordinary faces. Find those sworn to Amaria's love, to the Thirteenth or to Nebbiarno's barred work, and bring three of them down. The burn is confirmed later.",
		marks = 3, reward = "feud_inquisition", canon = "derived", src = "X The Inquisition; VI The Cults of Amaria" },
	{ id = "feud_informers", faction = "thirteenth", against = { "inquisition", "amaria_cults" },
		title = "By our own means",
		brief = "The Wall stands because someone fights what crawls toward it, and the Inquisition burns us for the trouble. Its informers and Amaria's carriers both walk the roads. Three of either, put down.",
		marks = 3, reward = "feud_cult", canon = "derived", src = "VI The Cults of Amaria; DM notes" },
	{ id = "feud_carry_her_love", faction = "amaria_cults", against = { "inquisition", "thirteenth" },
		title = "Those who burn the loved",
		brief = "They burn what she touched and call it mercy. Her love goes outward through us, and those sworn to the pyre stand in its way. Lay three of them in the dirt.",
		marks = 3, reward = "feud_cult", canon = "derived", src = "VI The Cults of Amaria" },
	{ id = "feud_the_hunt", faction = "echos_wail", against = { "shuddering" },
		title = "The frightened run",
		brief = "The Shuddering Order walks into its trial unarmed and calls that courage. Teach them what the Wail hunts. Two of the Order, caught and brought down.",
		marks = 2, reward = "feud_cult", canon = "derived", src = "X The Three Cults of Deimos" },
	{ id = "feud_the_trial", faction = "shuddering", against = { "echos_wail" },
		title = "Fear, faced",
		brief = "The Wail feeds on those who run. Do not run. Find two who are sworn to it and stand your ground until they are the ones on the floor.",
		marks = 2, reward = "feud_cult", canon = "derived", src = "X The Three Cults of Deimos" },

	-- Kairos -------------------------------------------------------------------------------------------------------------
	{ id = "feud_torn_contracts", faction = "rebellion", against = { "spire" },
		title = "Contracts torn",
		brief = "Those sworn to the Court keep the manners and report what they see. Every one we lay down is a night the watch looks the other way. Three of the Court's sworn.",
		marks = 3, reward = "feud_cult", canon = "derived", src = "IX The City of Kairos (the rebellion)" },
	{ id = "feud_bad_debts", faction = "spire", against = { "rebellion" },
		title = "A debt of manners",
		brief = "His Lordship speaks warmly of everyone, even those who help the Heartless Commander. The Court does not need to. Three of the brothers' sworn, brought down, and nothing said of it at dinner.",
		marks = 3, reward = "feud_spire", canon = "derived", src = "IX The City of Kairos (the manners)" },

	-- Auramvale ----------------------------------------------------------------------------------------------------------
	{ id = "feud_broken_contracts", faction = "guild", against = { "mafia" },
		title = "Contracts kept",
		brief = "The Guild settles its quarrels in the Arena, as agreed. The Mafia's sworn settle theirs in alleys. Meet three of them anywhere off the Gilded Path and settle it the Guild's way: openly.",
		marks = 3, reward = "feud_auramvale", canon = "derived", src = "IX Auramvale" },
	{ id = "feud_dues", faction = "mafia", against = { "guild" },
		title = "Favours repaid",
		brief = "The Guild's sworn talk too much and pay too little. Three of them, quietly put on the ground. Nobody saw anything. Nobody ever does.",
		marks = 3, reward = "feud_auramvale", canon = "derived", src = "IX Auramvale" },
	{ id = "feud_lost_records", faction = "university", against = { "inquisition" },
		title = "Records unburned",
		brief = "The Naturalist Society's complaints went unanswered and its specimens went to the pyre. Two of the Inquisition's sworn, stopped before they reach the archive. Bring back nothing burned.",
		marks = 2, reward = "feud_common", canon = "derived", src = "IX Auramvale" },

	-- Arrendell ----------------------------------------------------------------------------------------------------------
	{ id = "feud_the_haze", faction = "high_seers", against = { "swampborn" },
		title = "The haze undisturbed",
		brief = "Unrest spreads through the fields and the harvest comes in late. Those sworn to the Swampborn stir it. Three of them, put down before the haze is broken.",
		marks = 3, reward = "feud_common", canon = "derived", src = "IX Arrendell" },
	{ id = "feud_shelter", faction = "swampborn", against = { "high_seers" },
		title = "Shelter from the masters",
		brief = "The Seers send their sworn to count our backs in the fields. Three of them, laid low, and the overseers will think twice before the next count.",
		marks = 3, reward = "feud_common", canon = "derived", src = "IX Arrendell; VIII The Elves" },
}

return { feuds = feuds }
