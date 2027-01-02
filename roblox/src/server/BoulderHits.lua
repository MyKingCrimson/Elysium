--!strict
-- Purpose: the unseen hitboxes of a boulder crab: its claws and the bursting rock while it wakes, its feet as they come down. They lie where the claw, stone or foot is drawn, only while it comes fast; the server decides.
-- Dependencies: BoulderReach (where they are), BoulderData.Hits (what they do), BoulderClips.Info, BoulderFeet (the order of the shuffle), Kinematics, CreatureService's World (handed over).
-- Public: beat(world, b, way?, since) (every beat, while it wakes or walks); lines(who, seconds) -> { { by, a, b, radius } }: the boxes of the waking at that second, from the spot under it, for tests and pictures; foot(who, leg, origin, way, gone, ground) -> a, b, radius | nil.
--
-- A blow meets a person once, also when it was dodged. It hunts nobody: whoever stands clear of it is never touched.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("BoulderData")) :: any
local INFO = (require(ReplicatedStorage:WaitForChild("BoulderClips")) :: any).Info
local KIN = require(ReplicatedStorage:WaitForChild("Kinematics")) :: any
local REACH = require(script.Parent:WaitForChild("BoulderReach")) :: any

local CFG = DATA.Hits
local FPS = 60

type Line = { by: string, id: string, a: Vector3, b: Vector3, radius: number }

local BoulderHits = {}
local ground = RaycastParams.new() -- the land alone: no people, no creatures
ground.FilterType = Enum.RaycastFilterType.Exclude

local function ends(row: { number }, next_: { number }, u: number): (Vector3, Vector3)
	local a = Vector3.new(row[1], row[2], row[3]):Lerp(Vector3.new(next_[1], next_[2], next_[3]), u)
	return a, Vector3.new(row[4], row[5], row[6]):Lerp(Vector3.new(next_[4], next_[5], next_[6]), u)
end

function BoulderHits.lines(who: string, seconds: number): { Line }
	local frame, found = seconds * FPS, {}
	for i, blow in REACH[who].Wake do
		if frame < blow.from then break end -- they are in the order in which they begin
		if frame > blow.to then continue end
		local n = #blow
		local at = math.min((frame - blow.from) / blow.step, n - 1)
		local k = math.min(math.floor(at) + 1, n - 1)
		local span = if k == n - 1 then (blow.to - blow.from) / blow.step - (n - 2) else 1 -- the last two rows lie closer
		local a, b = ends(blow[k], blow[k + 1], math.clamp((at - (k - 1)) / span, 0, 1))
		table.insert(found, { by = blow.by, id = blow.by .. i, a = a, b = b, radius = blow.radius })
	end
	return found
end

local function floorAt(at: Vector3): Vector3
	local hit = workspace:Raycast(at + Vector3.new(0, CFG.Ray, 0), Vector3.new(0, -2 * CFG.Ray, 0), ground)
	return if hit then Vector3.new(at.X, hit.Position.Y, at.Z) else at
end

-- A foot that is coming down on the road: the last piece of that leg, moved to where BoulderFeet sets it.
function BoulderHits.foot(who: string, leg: string, origin: CFrame, way: any, gone: number, settle: (at: Vector3) -> Vector3): (Vector3?, Vector3?, number, number)
	local info, reach = INFO[who], REACH[who]
	local turns = info.feet[leg] + gone / info.stride
	local turn = math.floor(turns)
	local phase = turns - turn
	if phase < reach.First or phase > reach.Last then return nil, nil, 0, turn end
	local rows = reach.Walk[leg]
	local at = (phase - reach.First) / (reach.Last - reach.First) * (#rows - 1)
	local k = math.min(math.floor(at) + 1, #rows - 1)
	local a, b = ends(rows[k], rows[k + 1], at - (k - 1))
	local mid = info.mid[leg]
	local down = way:at(gone + math.max(info.swing - phase, 0) * info.stride) * (Vector3.new(mid.X, 0, mid.Z) + info.way * (info.stride * (1 - info.swing) / 2))
	local by = settle(way:foot(info, leg, turn)) - down
	return origin * a + by, origin * b + by, rows.radius, turn
end

-- Before it sets out every foot is lifted once, one after another, and set down where its first step wants it.
local function shuffled(who: string, way: any, since: number): (string?, Vector3?)
	local info = INFO[who]
	local legs: { string } = {}
	for leg in info.feet do table.insert(legs, leg :: string) end
	table.sort(legs, function(x, y)
		local p, q = info.feet[x], info.feet[y]
		return if p == q then x < y else p > q
	end)
	local u, each = since / DATA.Life.Set, CFG.Each
	for i, leg in legs do
		local v = (u - (i - 1) / (#legs - 1) * (1 - each)) / each
		if v > CFG.Down and v <= 1 and info.feet[leg] >= info.swing then return leg, way:foot(info, leg, 0) end
	end
	return nil, nil
end

local function strike(world: any, b: any, char: Model, blow: { by: string, id: string }, now: number)
	local own = b.own
	local met = own.met[char]
	if not met then
		met = { n = {}, at = {}, blows = {} }
		own.met[char] = met
	end
	local group = if string.sub(blow.by, 1, 3) == "Leg" then "Foot" elseif string.match(blow.by, "^Claw") or string.match(blow.by, "^Nip") then "Claw" else blow.by -- jaw and finger are one claw
	local def = CFG[group]
	if met.blows[blow.id] or (met.n[group] or 0) >= def.most or now - (met.at[group] or -math.huge) < def.rest then return end
	met.blows[blow.id], met.at[group], met.n[group] = true, now, (met.n[group] or 0) + 1
	world.combat("damage", b.model, char, def.damage * (CFG.Scale[DATA.Who[b.kind]] or 1), { Poise = def.poise })
end

-- the thick line a b, and the way its end came since the last beat, against somebody
local function meets(char: Model, a: Vector3, b: Vector3, was: Vector3?, radius: number): boolean
	local root = char:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then return false end
	local at = root.Position
	local low, high, thick = at - Vector3.new(0, CFG.Low, 0), at + Vector3.new(0, CFG.High, 0), radius + CFG.Body
	return KIN.segDist(a, b, low, high) <= thick or (was ~= nil and KIN.segDist(was, b, low, high) <= thick)
end

local function look(world: any, b: any, way: any?, gone: number?, since: number)
	local own, who = b.own, DATA.Who[b.kind]
	local near = world.around(b.root.Position, DATA.Kinds[b.kind].wide * CFG.Near)
	if #near == 0 then
		own.tips = nil
		return
	end
	own.met = own.met or {}
	ground.FilterDescendantsInstances = { b.model.Parent, table.unpack(near) }
	local now, tips, before = os.clock(), {}, own.tips or {}
	local function try(by: string, id: string, p: Vector3, q: Vector3, radius: number)
		tips[id] = q
		for _, char in near do
			if meets(char, p, q, before[id], radius) then strike(world, b, char, { by = by, id = id }, now) end
		end
	end
	if not way then
		for _, line in BoulderHits.lines(who, since) do try(line.by, line.id, own.at * line.a, own.at * line.b, line.radius) end
	elseif since < 0 then
		local leg, at = shuffled(who, way, since + DATA.Life.Set)
		if leg and at then
			local radius = REACH[who].Walk[leg].radius
			try(leg, leg .. "Set", floorAt(at) + Vector3.new(0, radius, 0), floorAt(at), radius)
		end
	else
		local origin = way:at(gone)
		for leg in INFO[who].feet do
			local p, q, radius, turn = BoulderHits.foot(who, leg, origin, way, gone :: number, floorAt)
			if p and q then try(leg, leg .. turn, p, q, radius) end
		end
	end
	own.tips = tips
end

-- When the server was held up it looks at the moments it missed as well: a claw is past in a tenth of a second.
function BoulderHits.beat(world: any, b: any, way: any?, since: number)
	local own = b.own
	local last = if own.walks == (way ~= nil) and own.looked then own.looked else since
	own.walks, own.looked = way ~= nil, since
	local missed = math.clamp(since - last, 0, CFG.Missed)
	for n = math.max(math.ceil(missed / CFG.Step), 1) - 1, 0, -1 do
		local moment = since - n * CFG.Step
		look(world, b, way, if way then way:gone(moment) else nil, moment)
	end
end

return BoulderHits
