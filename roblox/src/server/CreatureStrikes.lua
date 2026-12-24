--!strict
-- Purpose: the attacks of every creature of CreatureData as CombatServer fights them: numbers, frames, and what the striking parts touch.
-- Dependencies: CreatureData, Kinematics, the creatures' motion modules (the frames players see).
-- Public: CreatureStrikes.of(kind) -> { start(id) -> Attack?, touch(id, from, to, root, q0, q1, radius, scale?) -> frame? } | nil.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("CreatureData")) :: any
local KIN = require(ReplicatedStorage:WaitForChild("Kinematics")) :: any
local CLINGER = require(ReplicatedStorage:WaitForChild("ClingerMotion")) :: any

local FPS = 60
local SAMPLE = 0.5 -- frames between two looks at the striking parts

type Frames = { hit: { number }, free: number, frames: number } -- it strikes from..to, may turn and walk again, ends
type Way = {
	frames: { [string]: Frames },
	thick: number, -- studs, half of what strikes
	lines: (id: string, frame: number) -> { { Vector3 } }, -- the striking parts at a frame, each a row of points in the axes of the root
}

local leap = CLINGER.Leap
local WAYS: { [string]: Way } = {
	Clinger = { -- all of it is the blow; the root itself flies
		frames = { Leap = { hit = { leap.Spring * FPS, leap.Land * FPS }, free = leap.Settled * FPS, frames = leap.Settled * FPS } },
		thick = 0.35,
		lines = function() return { { Vector3.new(0, 0, -0.9), Vector3.new(0, 0, 0.9) } } end,
	},
}

local CreatureStrikes = {}
local made: { [string]: any } = {}

local function build(kind: string, id: string): any
	local n, f = DATA.Kinds[kind].attacks[id], WAYS[kind].frames[id]
	return {
		id = id, kind = n.kind,
		-- the fields every attack of the game has (Movesets.attackOf)
		atk = {
			Damage = n.damage, Poise = n.poise, Cost = 0, Stun = n.stun, Knockback = n.knockback, Lift = 0,
			Windup = f.hit[1] / FPS, Active = (f.hit[2] - f.hit[1]) / FPS, Recovery = (f.frames - f.hit[2]) / FPS,
			HyperArmor = false, Zone = "mid", Kind = n.kind, Move = id, Anim = { id }, Range = n.reach[2], Cone = 0.35,
		},
		move = { id = id, kind = n.kind, type = "blunt", zone = "mid" },
		clip = { len = f.frames, startup = f.hit[1], recovery = f.frames - f.hit[2],
			marks = { HitStart = f.hit[1], HitEnd = f.hit[2], Cancel = f.free } },
	}
end

function CreatureStrikes.of(kind: string): any
	local way = WAYS[kind]
	if not (way and DATA.Kinds[kind]) then return nil end
	local found = made[kind]
	if found then return found end
	local attacks: { [string]: any } = {}
	found = {
		start = function(id: string): any
			if not way.frames[id] then return nil end
			attacks[id] = attacks[id] or build(kind, id)
			return attacks[id]
		end,
		-- the first frame between `from` and `to` at which a striking part meets the capsule q0 q1 (world), or nil
		touch = function(id: string, from: number, to: number, root: CFrame, q0: Vector3, q1: Vector3, radius: number): number?
			local a, b = root:PointToObjectSpace(q0), root:PointToObjectSpace(q1)
			for sample = math.floor(from / SAMPLE), math.floor(to / SAMPLE) do
				for _, line in way.lines(id, sample * SAMPLE) do
					for i = 1, #line - 1 do
						if KIN.segDist(line[i], line[i + 1], a, b) <= radius + way.thick then return math.clamp(sample * SAMPLE, from, to) end
					end
				end
			end
			return nil
		end,
	}
	made[kind] = found
	return found
end

return CreatureStrikes
