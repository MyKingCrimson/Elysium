--!strict
-- Purpose: what gear does in a fight: the edge of a good blade, armour and ward, wear from blows, and the cards about them.
-- Dependencies: GearConfig, GearService (the pieces), AbilityService and CardDeeds (handed in), CardEffects (who has which card).
-- Public API: require(GearCards)(AbilityService, CardDeeds) -> { over(hooks) -> hooks }. CombatServer already calls every hook used here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local G = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("GearConfig")) :: any
local GEAR = require(ServerScriptService:WaitForChild("GearService")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any

type Fighter = any

return function(A: any, CDEEDS: any): any
	local M = {}
	local has, N = CARDS.has, G.Cards
	local open: { [Fighter]: number } = setmetatable({}, { __mode = "k" }) :: any -- until when somebody's armour counts for less (Hammer and Anvil)
	local function num(f: Fighter, name: string): number return tonumber(f.char:GetAttribute(name)) or 0 end
	local function forged(f: Fighter): any -- the weapon in the hand, if its holder made it
		if not f.player then return nil end
		local s = GEAR.held(f.player)
		return s and s.mk and s.mk.by == GEAR.key(f.player) and s or nil
	end

	CDEEDS.Keyed.Patchwork = function(f: Fighter): boolean
		if f.player and GEAR.patch(f.player) then return true end
		A.FX.say(f, "Nothing to patch up now.")
		return false
	end

	function M.over(hooks: any): any
		local out = setmetatable({}, { __index = hooks })
		-- a: the swing of a weapon; a spell has its own kind
		function out.damage(f: Fighter, amount: number, by: Fighter?, atk: any, a: any, blocking: boolean?): number
			amount = hooks.damage(f, amount, by, atk, a, blocking)
			if not by or by == f or amount <= 0 then return amount end
			local spell = a ~= nil and a.magic or atk ~= nil and (atk.Spell ~= nil or atk.Tag ~= nil and (atk.Tag.MAG or 0) > 0)
			if a and not a.ability then
				local edge = num(by, "GearEdge")
				if edge > 0 then amount *= edge end
				if f.creature and has(by, "FreshFromTheFire") then
					local s = forged(by)
					if s and (s.mk.sharp or 0) > os.time() then amount *= 1 + N.Sharp.more end
				end
			end
			local stops = spell and G.ward(num(f, "GearWard")) or G.guard(num(f, "GearArmor"))
			if (open[f] or 0) > A.now() then stops *= 1 - N.Hammer.less end
			return amount * (1 - stops)
		end
		function out.hit(f: Fighter, by: Fighter, a: any, broke: any)
			hooks.hit(f, by, a, broke)
			if by.player and not a.ability then GEAR.wearHeld(by.player, G.Wear.Blow) end
		end
		function out.damaged(f: Fighter, by: Fighter?, before: number, after: number)
			hooks.damaged(f, by, before, after)
			if f.player and by and by ~= f and after < before then GEAR.wearWorn(f.player, before - math.max(0, after), has(by, "LooseRivet") and N.LooseRivet or 1) end
		end
		function out.parried(f: Fighter, by: Fighter, a: any)
			hooks.parried(f, by, a)
			if by.player and not a.ability and has(f, "RingingSteel") and forged(f) then GEAR.wearHeld(by.player, N.Ringing) end
		end
		function out.guardBroken(f: Fighter, by: Fighter)
			hooks.guardBroken(f, by)
			if has(by, "HammerAndAnvil") then
				open[f] = A.now() + N.Hammer.time
				A.show(f.root.Position, "Spark", { target = f.char, id = "HammerAndAnvil" })
			end
		end
		return out
	end
	return M
end
