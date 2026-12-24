--!strict
-- Elysium: Ringbearers. The playable peoples (shared, ReplicatedStorage.RaceData).
-- Depends on: nothing. Read by MenuClient (creation cards), GameServer (isRace), RaceBodies.
-- API: the table itself: Order (display order), and one entry per id with name, blurb,
-- passive, drawback, tint. Bodies and looks live in RaceBodies.
--
-- Ten peoples, chosen by the owner on Dec 14 2026 from the Elysium species list:
-- the four from the MVP plus six from the lore. Passives and drawbacks are shown and
-- saved only; nothing in combat reads them yet (balance comes later, owner's rule).

export type Race = {
	name: string,
	blurb: string,
	passive: string,
	drawback: string,
	tint: Color3,
}

local RaceData = {
	Order = { "Human", "Dwarf", "Vampire", "Werewolf", "HighElf", "WoodElf", "Tiefling", "Orc", "Aesir", "Vanir" },

	Human = {
		name = "Human",
		blurb = "The most numerous of the Orchard's peoples, and the quickest to adapt to a second life.",
		passive = "+5 bonus attribute points",
		drawback = "None",
		tint = Color3.fromHex("#c9a14a"),
	},
	Dwarf = {
		name = "Dwarf",
		blurb = "Descended from the exiles thrown out before the seal. Stone-patient and hard to move.",
		passive = "Poise regenerates 20% faster",
		drawback = "Dodge distance -10%",
		tint = Color3.fromHex("#b98a52"),
	},
	Vampire = {
		name = "Vampire",
		blurb = "One of the ten Houses of Vessina Sangrata, or a stray from none of them. Beauty is armour.",
		passive = "Heal a little from bleed you inflict",
		drawback = "Burn in sunlight off the Gilded Path",
		tint = Color3.fromHex("#a8322d"),
	},
	Werewolf = {
		name = "Werewolf",
		blurb = "Of Beleth's absolved tribes. The moon remembers what the ring forgot.",
		passive = "Beast form under the full moon",
		drawback = "Silver weapons deal bonus damage to you",
		tint = Color3.fromHex("#7c9c84"),
	},
	HighElf = {
		name = "High Elf",
		blurb = "A High Seer of Arrendell, refined across centuries by narcotics they call medicine.",
		passive = "Resolve regenerates 15% faster",
		drawback = "Take 10% more poise damage",
		tint = Color3.fromHex("#8a6bb8"),
	},
	WoodElf = {
		name = "Swampborn Elf",
		blurb = "Changed by centuries in wet darkness: skin in every green of the marsh, silver hair, eyes that keep the night.",
		passive = "See further in darkness and fog",
		drawback = "Bright sunlight dims your sight",
		tint = Color3.fromHex("#6f8f80"),
	},
	Tiefling = {
		name = "Tiefling",
		blurb = "The scar of a parasite that once fed on a parent. Grief, longing, rage or pride: the horns show which.",
		passive = "Resist fire and burning",
		drawback = "Holy damage hurts you more",
		tint = Color3.fromHex("#9a3a3a"),
	},
	Orc = {
		name = "Orc",
		blurb = "A people taught magic by those who arrived without it, and who never forgot the debt.",
		passive = "Heavy attacks break guard faster",
		drawback = "Resolve regenerates 10% slower",
		tint = Color3.fromHex("#6f7f4e"),
	},
	Aesir = {
		name = "Aesir",
		blurb = "Made people of the Fringe, most of them Odin-Units, grafted with pieces of worthy foes.",
		passive = "Wear a trophy graft from a defeated boss",
		drawback = "Healing items are 10% weaker on you",
		tint = Color3.fromHex("#5a7aa0"),
	},
	Vanir = {
		name = "Vanir",
		blurb = "Freya's adaptive children, at home wherever change beats permanence.",
		passive = "Your skin and growths take on the land you stand in",
		drawback = "Carry limit -10%",
		tint = Color3.fromHex("#7f9a4e"),
	},
}

return RaceData
