--!strict
-- Purpose: hair for lore NPCs and townsfolk: rigid catalogue hair accessories by style, and the pools a spawn
--   draws from when it names no style. Players keep their own avatar's hair; NPCs had none before Dec 17.
-- Dependencies: none (pure data). NpcService.buildRig passes the chosen entry to RaceBodies.describe and builds
--   again without hair when an asset will not load (the style is then skipped for the rest of the server).
-- Public API: returns { styles = { [style] = { id, name } }, pools = { [race | "default"] = { style } }, none = { [race] = true } }.
--
-- A spawn picks with look.hair = "<style>" or look.hair = false (bald); otherwise a style is drawn from its
-- people's pool by a hash of the spawn id, so the same NPC always wears the same hair. look.hideHair (a helm or
-- a hood) still hides it through ArmorVisuals. The ids are public Roblox catalogue hair, checked in Studio at the
-- install turn; a dead id only costs that one style. Dec 17 Studio check: "Messy Amber Bun" (25308317) rendered
-- as a smooth cap over the whole skull and was dropped.

export type Style = { id: number, name: string }

local styles: { [string]: Style } = {
	short_brown = { id = 62234425, name = "Brown Hair" },
	swept_brown = { id = 62743701, name = "Stylish Brown Hair" },
	shaggy_brown = { id = 188003563, name = "Brown Hair Dude" },
	tail_black = { id = 376527350, name = "Black Ponytail" },
	tail_black_low = { id = 80274239, name = "Ponytail Black" },
	tail_honey = { id = 62745990, name = "Honey Blonde Ponytail" },
	tail_brunette = { id = 2042026822, name = "Brunette Action Ponytail" },
	bob_blonde = { id = 46302558, name = "Blonde Bob" },
	bob_black = { id = 83013245, name = "Bob Black" },
	flattop_blonde = { id = 23636507, name = "Blonde Flattop" },
	bun_black = { id = 80922251, name = "Messy Bun Black" },
	bun_blonde = { id = 77800073, name = "Messy Bun Blonde" },
}

-- Pools per people. Dwarves and orcs keep it short or tied back (forge and war); elves wear it long and tied.
local pools: { [string]: { string } } = {
	default = {
		"short_brown", "swept_brown", "shaggy_brown", "tail_black", "tail_black_low", "tail_honey",
		"bob_blonde", "bob_black", "bun_black", "bun_blonde", "tail_brunette",
	},
	Dwarf = { "short_brown", "flattop_blonde", "shaggy_brown", "tail_black_low" },
	Orc = { "tail_black", "tail_black_low", "shaggy_brown", "bun_black" },
	HighElf = { "tail_honey", "tail_brunette", "bun_blonde", "bob_blonde" },
	WoodElf = { "tail_brunette", "bob_black", "shaggy_brown", "tail_honey" },
	Aesir = { "tail_honey", "flattop_blonde", "bun_blonde", "swept_brown" },
	Vanir = { "tail_honey", "bun_blonde", "swept_brown" },
}

-- Peoples drawn without hair unless a spawn names a style.
local none: { [string]: boolean } = {}

return { styles = styles, pools = pools, none = none }
