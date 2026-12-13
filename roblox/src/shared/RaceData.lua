-- Elysium: Ringbearers — playable peoples (shared)
-- Put this ModuleScript in ReplicatedStorage, named "RaceData".
-- The MVP four from the design doc. Each has one passive and one drawback;
-- the effects are not wired into combat yet, only shown and saved
-- (the character's Race attribute carries the choice for other systems).

return {
	Order = { "Human", "Dwarf", "Vampire", "Werewolf" },

	Human = {
		name = "Human",
		blurb = "The most numerous of the Orchard's peoples, and the quickest to adapt to a second life.",
		passive = "+5 bonus attribute points",
		drawback = "None",
		tint = Color3.fromHex("#c9a14a"),
	},
	Dwarf = {
		name = "Dwarf",
		blurb = "Stone-patient and hard to move. Their mines run under half the continent.",
		passive = "Poise regenerates 20% faster",
		drawback = "Dodge distance -10%",
		tint = Color3.fromHex("#b98a52"),
	},
	Vampire = {
		name = "Vampire",
		blurb = "One of the ten Houses of Vessina Sangrata, or a stray from none of them.",
		passive = "Heal a little from bleed you inflict",
		drawback = "Burn in sunlight off the Gilded Path",
		tint = Color3.fromHex("#a8322d"),
	},
	Werewolf = {
		name = "Werewolf",
		blurb = "Of the northern tribes. The moon remembers what the ring forgot.",
		passive = "Beast form under the full moon (every 4th night)",
		drawback = "Silver weapons deal bonus damage to you",
		tint = Color3.fromHex("#7c9c84"),
	},
}
