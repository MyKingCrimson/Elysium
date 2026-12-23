--!strict
-- Purpose: the FieldKeeper's three attacks as CombatServer fights them: numbers, frames, and what the long arms touch.
-- Dependencies: KeeperMotion (the same motion the players see), KeeperRig (measured pieces), Kinematics, WeaponData.KeeperTendrils (numbers).
-- Public: KeeperAttacks.start(kind, last?) -> Attack; KeeperAttacks.touch(id, from, to, root, q0, q1, radius, scale?) -> frame?.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KIN = require(ReplicatedStorage:WaitForChild("Kinematics")) :: any
local MOTION = require(ReplicatedStorage:WaitForChild("KeeperMotion")) :: any
local RIG = require(ReplicatedStorage:WaitForChild("KeeperRig")) :: any
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData")) :: any

local CFG = {
	FPS = 60,
	Sample = 0.5, -- frames between two looks at the arms; the tip moves under 1.5 studs in that time
	From = 3, -- the first two pieces of an arm hang beside the body and wound nobody
	Thick = 0.3, -- studs, half an arm
	Aside = { Embrace = math.rad(20) }, -- how far it turns off its target before the attack
	FreeAfter = 14, -- frames after the last hit frame until it may turn and walk again
}

export type Attack = { id: string, kind: string, atk: any, move: any, clip: any, aside: number? }

local KeeperAttacks = {}
local motion = MOTION.new(RIG.Parts)
local made: { [string]: Attack } = {}
local lines: { [string]: { [number]: { { Vector3 } } } } = {}

local function build(id: string): Attack
	local n = WEAPONS.KeeperTendrils.Attacks[id]
	local m = MOTION.Moves[id]
	local from, to = m.hit[1], m.hit[2]
	return {
		id = id, kind = n.kind, aside = CFG.Aside[id],
		-- the fields every attack of the game has (Movesets.attackOf)
		atk = {
			Damage = n.damage, Poise = n.poise, Cost = 0, Stun = n.stun, Knockback = n.knockback, Lift = 0,
			Windup = from / CFG.FPS, Active = (to - from) / CFG.FPS, Recovery = (m.frames - to) / CFG.FPS,
			HyperArmor = n.armor == true, Zone = "mid", Kind = n.kind, Move = id, Anim = { id }, Range = 8, Cone = 0.35,
		},
		move = { id = id, kind = n.kind, type = "blunt", armor = n.armor, zone = "mid" },
		clip = { len = m.frames, startup = from, recovery = m.frames - to,
			marks = { HitStart = from, HitEnd = to, Cancel = math.min(to + CFG.FreeAfter, m.frames) } },
	}
end

-- The attack for an input ("Light" or "Heavy"); two lights never repeat themselves.
function KeeperAttacks.start(kind: string, last: string?): Attack
	local id = if kind == "Heavy" then "Embrace" elseif last == "Lash" then "Sweep" elseif last == "Sweep" then "Lash"
		elseif math.random() < 0.5 then "Lash" else "Sweep"
	local attack = made[id] or build(id)
	made[id] = attack
	return attack
end

-- Where the arms are at a sample; the same for every Keeper, so worked out once.
local function armsAt(id: string, sample: number): { { Vector3 } }
	local of = lines[id] or {}
	lines[id] = of
	local found = of[sample]
	if not found then
		found = MOTION.reach(motion, id, sample * CFG.Sample, CFG.From)
		of[sample] = found
	end
	return found
end

-- The first frame between `from` and `to` at which an arm meets the capsule q0 q1 (world), or nil.
function KeeperAttacks.touch(id: string, from: number, to: number, root: CFrame, q0: Vector3, q1: Vector3, radius: number, scale: number?): number?
	local size = scale or 1
	local a, b = root:PointToObjectSpace(q0) / size, root:PointToObjectSpace(q1) / size
	local near = radius / size + CFG.Thick
	for sample = math.floor(from / CFG.Sample), math.floor(to / CFG.Sample) do
		for _, line in armsAt(id, sample) do
			for i = 1, #line - 1 do
				if KIN.segDist(line[i], line[i + 1], a, b) <= near then return math.clamp(sample * CFG.Sample, from, to) end
			end
		end
	end
	return nil
end

return KeeperAttacks
