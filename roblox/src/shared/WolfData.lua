--!strict
-- Purpose: the rows of the werewolves' wolf form, his and hers, for CreatureData.Kinds.
-- Dependencies: none.
-- Public: Kinds[kind], Order, Who[kind] = "His" | "Hers" in WolfClips, WolfReach.
--
-- This is how the form is seen and fought in the F2 menu. Nobody meets it in the wild, and no player turns into it: that comes with its own perk.
-- He is heavy: slow steps, a long pause after each blow. She is a hunter: longer, quieter steps and soon ready again.
-- Both attacks warn for about a second. It howls when it sees you, and only then comes, on all fours.
local WolfData = {}

local DESC = "A werewolf in the wolf form. Every other day it is a broad, hairy human. It howls first; the hand drawn back behind the ear, or the sinking away, tells you which blow comes."

local function row(body: string, name: string, health: number, speed: number, stroll: number, blows: { any }): any
	return {
		name = name, desc = DESC, mind = "Hunter", body = body,
		health = health, speed = speed, stroll = stroll, notice = 46, giveUp = 110,
		root = Vector3.new(2.6, 2.6, 2.6), float = 1.6, turn = 4.5, wide = 8, remains = 6, hit = { radius = 1.8, below = 2.2, above = 3.4, back = 0 },
		attacks = {
			Rake = { kind = "heavy", damage = blows[1].damage, poise = blows[1].poise, knockback = blows[1].knockback, reach = { 0, 6.2 }, rest = blows[1].rest },
			Bite = { kind = "heavy", damage = blows[2].damage, poise = blows[2].poise, knockback = blows[2].knockback, reach = { 0, 5.8 }, rest = blows[2].rest },
		},
		own = { Alert = 3.1, Engage = 10, Rouse = 0.5, Dash = { 6, 16 }, Pause = { 4, 11 }, Roam = 40 }, -- Alert: as long as the howl
	}
end

-- He lands about 13 blows a minute on somebody who stands still, she 19: hers are lighter, so both hurt as much over time.
local HIS = { { damage = 24, poise = 48, knockback = 16, rest = { 1.1, 2.2 } }, { damage = 20, poise = 36, knockback = 8, rest = { 1.2, 2.4 } } }
local HERS = { { damage = 16, poise = 32, knockback = 10, rest = { 0.5, 1.4 } }, { damage = 13, poise = 24, knockback = 4, rest = { 0.6, 1.6 } } }
WolfData.Kinds = { WolfHis = row("WolfHis", "Werewolf, wolf form (him)", 260, 17, 3.3, HIS), WolfHers = row("WolfHers", "Werewolf, wolf form (her)", 230, 18, 5, HERS) } :: { [string]: any }
WolfData.Order = { "WolfHis", "WolfHers" }
WolfData.Who = { WolfHis = "His", WolfHers = "Hers" }

return WolfData
