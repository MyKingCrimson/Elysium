--!strict
-- Purpose: the attacks of every creature of CreatureData as CombatServer fights them: numbers, frames, and what the striking parts touch.
-- Dependencies: CreatureData, CreatureReach (where the parts are), Kinematics, ClingerMotion (its leap).
-- Public: CreatureStrikes.reaches; CreatureStrikes.of(kind) -> { start(id) -> Attack?, touch(id, from, to, root, q0, q1, radius, scale, char) -> frame? } | nil.
--
-- char's attribute Near: where between the rows of CreatureReach it strikes: studs to whom it strikes, as the parts of some reach out to there, or how far a feeler of the Cradle turns.
-- reaches(kind, id, near, at) -> boolean: whether that attack passes through somebody who stands at `at`, studs from the middle of the root part.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("CreatureData")) :: any
local KIN = require(ReplicatedStorage:WaitForChild("Kinematics")) :: any
local CLINGER = require(ReplicatedStorage:WaitForChild("ClingerMotion")) :: any
local REACH = require(script.Parent:WaitForChild("CreatureReach")).Kinds :: any

local FPS = 60
local THICK = { Clinger = 0.35, Keeper = 0.35, Stooper = 0.5, ElderMind = 0.7, Cradle = 0.6 } -- studs, half of what strikes
local PERSON = { Half = 1.5, Radius = 0.8 } -- somebody who stands there, a little slimmer than CombatServer counts them
local AGAIN = { Volley = 13 } -- frames after which the next lance of a volley can wound the same person

type Frames = { hit: { number }, free: number, frames: number } -- it strikes from..to, may begin another, ends
type Line = { Vector3 } -- a row of points in the axes of the root part
type Way = { frames: { [string]: Frames }, lines: (id: string, frame: number, near: number) -> { Line }? }

local leap = CLINGER.Leap
local WAYS: { [string]: Way } = {
	Clinger = { -- all of it is the blow; the root itself flies
		frames = { Leap = { hit = { leap.Spring * FPS, leap.Land * FPS }, free = leap.Settled * FPS, frames = leap.Settled * FPS } },
		lines = function() return { { Vector3.new(0, 0, -0.9), Vector3.new(0, 0, 0.9) } } end,
	},
}

-- The large ones: from the table, seen from the middle of the root part.
local function baked(kind: string): Way
	local def, table_ = DATA.Kinds[kind], REACH[kind] or {} -- some never strike
	local down = Vector3.new(0, def.float + def.root.Y / 2, 0)
	local rows: { [string]: { { near: number, at: { { Line } } } } } = {}
	for id, attack in table_ do
		rows[id] = {}
		for near, frames in attack.near do
			local at = {}
			for i, lines in frames do
				at[i] = {}
				for n, flatRow in lines do
					local line: Line = {}
					for k = 1, #flatRow, 3 do table.insert(line, Vector3.new(flatRow[k], flatRow[k + 1], flatRow[k + 2]) - down) end
					at[i][n] = line
				end
			end
			table.insert(rows[id], { near = near, at = at })
		end
		table.sort(rows[id], function(a, b) return a.near < b.near end)
	end
	return {
		frames = table_,
		lines = function(id: string, frame: number, near: number): { Line }?
			local list, i = rows[id], frame - table_[id].hit[1] + 1
			local over = 1
			while over < #list and list[over].near < near do over += 1 end
			local high, low = list[over], list[math.max(over - 1, 1)]
			local a, b = low.at[i], high.at[i]
			if not (a and b) or high == low then return b end
			local share = math.clamp((near - low.near) / (high.near - low.near), 0, 1)
			if share == 0 then return a elseif share == 1 then return b end
			local lines: { Line } = table.create(#b)
			for n, line in b do -- between two rows its parts are between them too
				lines[n] = table.create(#line)
				for k, point in line do lines[n][k] = a[n][k]:Lerp(point, share) end
			end
			return lines
		end,
	}
end

local CreatureStrikes = {}
local made: { [string]: any } = {}

local function build(kind: string, id: string, f: Frames): any
	local n = DATA.Kinds[kind].attacks[id]
	local to = if id == "Stamp" then f.hit[1] + DATA.Ring.Seconds * FPS else f.hit[2] -- a stamp wounds as long as its ring runs
	local ends = math.max(f.free, to + 1)
	return {
		id = id, kind = n.kind,
		-- the fields every attack of the game has (Movesets.attackOf)
		atk = {
			Damage = n.damage, Poise = n.poise, Cost = 0, Stun = n.stun, Knockback = n.knockback, Lift = 0,
			Windup = f.hit[1] / FPS, Active = (to - f.hit[1]) / FPS, Recovery = (ends - to) / FPS,
			HyperArmor = n.armor == true, Zone = "mid", Kind = n.kind, Move = id, Anim = { id }, Range = n.reach[2], Cone = 0.35,
		},
		move = { id = id, kind = n.kind, type = "blunt", armor = n.armor, zone = "mid", rehit = AGAIN[id] },
		clip = { len = ends, startup = f.hit[1], recovery = ends - to, marks = { HitStart = f.hit[1], HitEnd = to, Cancel = f.free } },
	}
end

-- The ring of a stamp: whoever stands where it passes, and is neither over it nor already behind it.
local function ring(kind: string, from: number, to: number, hit: number, a: Vector3, b: Vector3): number?
	local R, def = DATA.Ring, DATA.Kinds[kind]
	local feet = math.min(a.Y, b.Y) + def.float + def.root.Y / 2
	if feet > R.High + 0.4 then return nil end -- 0.4: where the capsule of someone standing begins
	local far = Vector3.new(a.X, 0, a.Z + R.Ahead).Magnitude
	local inner, outer = DATA.ringAt((from - hit) / FPS), DATA.ringAt((to - hit) / FPS)
	if from <= hit then inner = 0 end -- where the claws come down
	return if far >= inner - R.Thick and far <= outer + R.Thick then to else nil
end

function CreatureStrikes.reaches(kind: string, id: string, near: number, at: Vector3): boolean
	local f = CreatureStrikes.of(kind)
	local hit = REACH[kind][id].hit
	return f.reaches(id, hit[1], hit[2], at, near)
end

function CreatureStrikes.of(kind: string): any
	local found = made[kind]
	if found then return found end
	if not DATA.Kinds[kind] then return nil end
	local way = WAYS[kind] or baked(kind)
	local thick = THICK[kind]
	local attacks: { [string]: any } = {}
	-- the first frame between `from` and `to` at which a striking part meets the capsule a b (seen from the root), or nil
	local function sweep(id: string, from: number, to: number, a: Vector3, b: Vector3, radius: number, near: number): number?
		local before: { Line }? = nil
		for frame = math.floor(from), math.floor(to) do
			local lines = way.lines(id, frame, near)
			for n, line in lines or {} do
				local tip, was = line[#line], before and before[n]
				local touched = was ~= nil and KIN.segDist(was[#was], tip, a, b) <= radius + thick -- the way its end came
				for i = 1, #line - 1 do
					if touched then break end
					touched = KIN.segDist(line[i], line[i + 1], a, b) <= radius + thick
				end
				if touched then return math.clamp(frame, from, to) end
			end
			before = lines
		end
		return nil
	end
	found = {
		start = function(id: string): any
			if not way.frames[id] then return nil end
			attacks[id] = attacks[id] or build(kind, id, way.frames[id])
			return attacks[id]
		end,
		-- the first frame between `from` and `to` at which a striking part meets the capsule q0 q1 (world), or nil
		touch = function(id: string, from: number, to: number, root: CFrame, q0: Vector3, q1: Vector3, radius: number, _scale: number?, char: Model): number?
			local a, b = root:PointToObjectSpace(q0), root:PointToObjectSpace(q1)
			if id == "Stamp" then return ring(kind, from, to, way.frames[id].hit[1], a, b) end
			return sweep(id, from, to, a, b, radius, (char:GetAttribute("Near") or 0) :: number)
		end,
		reaches = function(id: string, from: number, to: number, at: Vector3, near: number): boolean
			return sweep(id, from, to, at - Vector3.new(0, PERSON.Half, 0), at + Vector3.new(0, PERSON.Half, 0), PERSON.Radius, near) ~= nil
		end,
	}
	made[kind] = found
	return found
end

return CreatureStrikes
