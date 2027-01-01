--!strict
-- Purpose: the rows of the werewolves' wolf form, his and hers, for CreatureData.Kinds.
-- Dependencies: none.
-- Public: Kinds[kind], Order, Who[kind] = "His" | "Hers" in WolfClips, WolfReach.
--
-- This is how the form is seen and fought in the F2 menu. Nobody meets it in the wild, and no player turns into it: that comes with its own perk.
-- Both attacks warn for about a second. It howls when it sees you, and only then comes, on all fours.
local WolfData = {}

local DESC = "A werewolf in the wolf form. Every other day it is a broad, hairy human. It howls first; the hand drawn back behind the ear, or the sinking away, tells you which blow comes."

local function row(body: string, name: string, health: number, speed: number): any
	return {
		name = name, desc = DESC, mind = "Hunter", body = body,
		health = health, speed = speed, stroll = 3.84, notice = 46, giveUp = 110,
		root = Vector3.new(2.6, 2.6, 2.6), float = 1.6, turn = 4.5, wide = 8, remains = 6, hit = { radius = 1.8, below = 2.2, above = 3.4, back = 0 },
		attacks = {
			Rake = { kind = "heavy", damage = 20, poise = 40, knockback = 14, reach = { 0, 6.2 }, rest = { 0.8, 1.8 } },
			Bite = { kind = "heavy", damage = 16, poise = 30, knockback = 6, reach = { 0, 5.6 }, rest = { 0.9, 2 } },
		},
		own = { Alert = 3.1, Engage = 10, Rouse = 0.5, Dash = { 6, 16 }, Pause = { 4, 11 }, Roam = 40 }, -- Alert: as long as the howl
	}
end

WolfData.Kinds = { WolfHis = row("WolfHis", "Werewolf, wolf form (him)", 260, 17), WolfHers = row("WolfHers", "Werewolf, wolf form (her)", 230, 18) } :: { [string]: any }
WolfData.Order = { "WolfHis", "WolfHers" }
WolfData.Who = { WolfHis = "His", WolfHers = "Hers" }

return WolfData
