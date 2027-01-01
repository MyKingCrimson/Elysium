--!strict
-- Purpose: the school strikes drawn as whole combos (client): fire hungers outward from its victim, storm waits and then falls, sea trails the blade and rolls on when it stops, holy draws a sign line by line.
-- Dependencies: StrikeSchools (calls install and lends its beams, bursts, lights and loop), rows in StrikeComboData, WorldTouch (optional: tells the grass what the strike did).
-- Public: install(kit, elements), ready(row). Looks only: when a hit lands and what it does is the server's.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local StrikeFire = require((script.Parent :: Instance):WaitForChild("StrikeFire")) :: any
local StrikeSea = require((script.Parent :: Instance):WaitForChild("StrikeSea")) :: any
local StrikeHoly = require((script.Parent :: Instance):WaitForChild("StrikeHoly")) :: any
local StrikeBlood = require((script.Parent :: Instance):WaitForChild("StrikeBlood")) :: any
local StrikeNature = require((script.Parent :: Instance):WaitForChild("StrikeNature")) :: any
local StrikeDeath = require((script.Parent :: Instance):WaitForChild("StrikeDeath")) :: any
local StrikeForce = require((script.Parent :: Instance):WaitForChild("StrikeForce")) :: any
local StrikeCorruption = require((script.Parent :: Instance):WaitForChild("StrikeCorruption")) :: any
local StrikeAsh = require((script.Parent :: Instance):WaitForChild("StrikeAsh")) :: any
local StrikePlain = require((script.Parent :: Instance):WaitForChild("StrikePlain")) :: any
local StrikeCritical = require((script.Parent :: Instance):WaitForChild("StrikeCritical")) :: any
local StrikeStorm = require((script.Parent :: Instance):WaitForChild("StrikeStorm")) :: any

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local MAX_DT = 1 / 30
local ALONG, ACROSS = 9, 5 -- joints of the sea sheet (models/strikefx/sea_sheet.py)

local StrikeCombos = {}

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3? }

local kit: any
local touchModule: any = nil

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function between(range: { number }): number
	return lerp(range[1], range[2], math.random())
end

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function unit(v: Vector3, other: Vector3): Vector3
	return if v.Magnitude > 1e-3 then v.Unit else other
end

local function isBig(row: any, info: HitInfo): boolean
	return info.finisher or info.strength >= row.BigFrom
end

-- Tells the ground what happened there (grass thread's service); nil without it, or when it is too far to be seen.
local function touch(kind: string, position: Vector3, options: any): any
	if not touchModule then
		local found = ReplicatedStorage:FindFirstChild("WorldTouch")
		if not found then return nil end
		touchModule = require(found) :: any
	end
	return touchModule.send(kind, position, options)
end

-- How much bigger than a person the one who was hit is.
local function bulk(root: BasePart): number
	return math.clamp(root.Size.Y / 2, 1, 2.5)
end

-- The ground under a point: a place on it, its slope, and whether things grow there.
local function groundUnder(at: Vector3, ignore: { Instance }): (Vector3, Vector3, boolean)
	local list = table.clone(ignore)
	table.insert(list, kit.host.folder() :: Instance)
	local hit = kit.host.ray(at, -UP * 12, list)
	if not hit then return at - UP * 3, UP, false end
	local m = hit.Material
	local soft = m == Enum.Material.Grass or m == Enum.Material.LeafyGrass or m == Enum.Material.Ground or m == Enum.Material.Mud
	if not soft then
		-- the map's own ground is painted plastic: its facets say what they are, the older ones only show it by their colour
		local kind, c = hit.Instance:GetAttribute("Ground"), hit.Instance.Color
		if kind then soft = kind == "Grass" or kind == "Earth"
		elseif m == Enum.Material.SmoothPlastic then soft = c.G > c.R * 0.85 and c.G > c.B * 1.25 end
	end
	return hit.Position, if hit.Normal.Y > 0.4 then hit.Normal else UP, soft
end

-- The point of a sloped ground right above or below (x, z).
local function onSlope(foot: Vector3, normal: Vector3, x: number, z: number): Vector3
	return Vector3.new(x, foot.Y - (normal.X * (x - foot.X) + normal.Z * (z - foot.Z)) / normal.Y, z)
end

local function attackLine(target: BasePart, attacker: Model?, blow: Vector3): Vector3
	local from = kit.rootOf(attacker)
	return unit((if from then target.Position - from.Position else blow) * FLAT, Vector3.xAxis)
end

---------------------------------------------------------------------------
-- Fire: a hunger. The cut burns away, the flames jump to the victim and eat outward along the ground, then starve.
---------------------------------------------------------------------------
type Spot = { at: Vector3, field: number, big: boolean, lit: number?, next: number, lasts: number, ash: boolean }
type Fire = { target: Model, centre: Vector3, hits: number, size: number, steps: { { from: number, to: number, t0: number, seconds: number } }, touch: any, spots: { Spot }, heat: number, last: number, untilT: number, owed: number, tall: number, from: Model? }
local fires: { [Model]: Fire } = setmetatable({}, { __mode = "k" }) :: any
local fireCount = 0

local CUT_FLAME = { "LickS" }
local LICK = { { "LickA" }, { "LickB" } }
local FLOOR_FLAME = { { "GroundS" }, { "GroundL" } }
local FLOOR_FOOT = { "GroundFoot" } -- small flames and a low glow in front: no flame shows where it stands

-- A flame that is dragged along behind the blade: its foot on the cut, its tip back where the blade came from.
local function dragged(row: any, at: Vector3, way: Vector3, size: number)
	local lean = row.CutLean
	local up = unit(UP * lerp(lean[1], lean[2], math.random()) - way, UP)
	kit.burst(row, CUT_FLAME, at + up * (row.Puffs[CUT_FLAME[1]].Size[1] * size * 0.34), up, Vector3.zero, 1, size)
end

-- Many small ones, few large: a row of equal flames reads as candles.
local function cutSize(row: any): number
	return lerp(row.CutSize[1], row.CutSize[2], math.random() ^ 1.5)
end

local function flame(row: any, names: { string }, at: Vector3, size: number?, foot: number?)
	-- a flame stands on the lower third of its picture
	kit.burst(row, names, at + UP * (row.Puffs[names[1]].Size[1] * (size or 1) * (foot or 0.36)), UP, Vector3.zero, 1, size or 1)
end

-- WorldTouch owns the burn edge, so that flames stand on the scorch line; without it a plain ragged circle.
local function fieldOf(f: Fire, x: number, z: number): number
	if f.touch then return touchModule.field(f.touch, x, z) end
	return Vector3.new(x - f.centre.X, 0, z - f.centre.Z).Magnitude * (1 + 0.15 * math.sin(x * 1.7 + z * 0.9) + 0.07 * math.sin(z * 2.3 - x * 1.1))
end

local function reachOf(f: Fire, now: number): number
	if f.touch then return touchModule.reach(f.touch, now) end
	local far = 0
	for _, step in f.steps do
		local left = 1 - math.clamp((now - step.t0) / step.seconds, 0, 1)
		far += (step.to - step.from) * (1 - left * left)
	end
	return far
end

local function scatter(row: any, f: Fire, foot: Vector3, normal: Vector3, far: number)
	local want = row.Spots[kit.host.level()]
	local ring, turn = math.floor(want * row.Ring), math.random() * 2 * math.pi
	for try = 1, want * 8 do
		if #f.spots >= want then break end
		local a, d = math.random() * 2 * math.pi, far * 1.1 * math.random() ^ 0.6
		-- first a closed ring along the edge, then the inside
		if try <= ring then a, d = turn + try / ring * 2 * math.pi, far * lerp(0.72, 0.86, math.random()) end
		local at = onSlope(foot, normal, foot.X + math.cos(a) * d, foot.Z + math.sin(a) * d)
		local field = fieldOf(f, at.X, at.Z)
		local free = field < far - 0.05 and field > 0.35
		for _, other in f.spots do
			if not free or (other.at - at).Magnitude < row.Apart then
				free = false
				break
			end
		end
		if free then table.insert(f.spots, { at = at, field = field, big = math.random() < 0.42, lit = nil, next = 0, lasts = lerp(row.Burn[1], row.Burn[2], math.random()), ash = false }) end
	end
end

-- Does a flame here stand between the camera and a fighter?
local function hides(at: Vector3, eye: Vector3, root: BasePart?): boolean
	if not root then return false end
	local to, on = (root.Position - eye) * FLAT, (at - eye) * FLAT
	local far = to.Magnitude
	if far < 1e-3 then return false end
	local along = on:Dot(to) / far
	return along < far + 0.3 and (on - to * (along / far)).Magnitude < 1.7
end

local function burn(row: any, f: Fire)
	kit.shine(row, function(): Vector3?
		local root = kit.rootOf(f.target)
		return if f.heat > 0.05 then (if root then root.Position else f.centre + UP * 2) else nil
	end, true)
	kit.host.run({
		step = function(now: number, dt: number): boolean
			dt = math.min(dt, MAX_DT)
			local since = now - f.last
			f.heat = math.max(0, f.heat - dt * (if since > row.Starve then row.Cool else 0.28))
			-- on the one who was hit
			local root = kit.rootOf(f.target)
			if root then
				f.owed += dt * row.Body[kit.host.level()] * math.min(f.heat, 1.6) * (if kit.isMe(f.target) then row.Own else 1)
				while f.owed >= 1 do
					f.owed -= 1
					local limb = f.target:FindFirstChild(row.Limbs[math.random(#row.Limbs)])
					local host = if limb and limb:IsA("BasePart") then limb else root
					-- their back and sides burn: face and chest stay clear to read the fighter
					local size = host.Size
					local at = host.CFrame * Vector3.new((math.random() - 0.5) * size.X, (math.random() - 0.3) * size.Y, size.Z * (0.2 + 0.4 * math.random()))
					flame(row, LICK[if math.random() < 0.4 and f.heat > 0.6 then 2 else 1], at - UP * 0.4)
				end
			end
			-- on the ground: a spot catches when the front reaches it, burns a while and is ash
			local reach = reachOf(f, now)
			local striker = if f.from then kit.rootOf(f.from) else nil
			local camera = workspace.CurrentCamera
			local eye = if camera then camera.CFrame.Position else f.centre + UP * 1000
			for _, spot in f.spots do
				if spot.field > reach then continue end
				local lit = spot.lit
				if not lit then
					lit = now
					spot.lit = now
					spot.next = now
				end
				if now - (lit :: number) < spot.lasts then
					if now >= spot.next then
						spot.next = now + between(row.Again)
						if striker and ((striker.Position - spot.at) * FLAT).Magnitude < row.Clear then continue end -- it eats the victim, not the one who struck
						-- a power move stands tall for a moment, then it is down at the knee
						local tall = spot.big and now < f.tall and not hides(spot.at, eye, root) and not hides(spot.at, eye, striker)
						local size = lerp(row.Low[1], row.Low[2], math.random()) * (if now - (lit :: number) > spot.lasts * 0.55 then 0.75 else 1)
						flame(row, FLOOR_FLAME[if tall then 2 else 1], spot.at, if tall then 1 else size, row.Foot)
						if spot.big then
							local near = unit((eye - spot.at) * FLAT, Vector3.xAxis)
							flame(row, FLOOR_FOOT, spot.at + near * 0.4 + near:Cross(UP) * (math.random() - 0.5), 1, row.Foot)
							kit.burst(row, { "Bed" }, spot.at + UP * 0.35, UP, Vector3.zero, 1, 1)
						end
						if math.random() < 0.3 then kit.burst(row, { "Fly" }, spot.at + UP * 0.5, UP, Vector3.zero, 1, 1) end
					end
				elseif not spot.ash then
					spot.ash = true
					kit.burst(row, { "Ash" }, spot.at + UP * 0.2, UP, Vector3.zero, 1, 1)
				end
			end
			return now < f.untilT
		end,
		done = function()
			f.heat = 0 -- its light goes out
			if fires[f.target] == f then fires[f.target] = nil end
			kit.release(row)
		end,
	})
end

local fire = {
	-- the first flames catch right behind the blade, so that they sit on the cut and not where it has been
	feed = function(s: any, at: Vector3)
		local row = s.row
		local before = s.points[#s.points - 1]
		if not before then return end
		local step, most = (at - before).Magnitude, row.CutFlames[kit.host.level()] * row.CutEarly * math.clamp(s.travelled / row.CutLong, 1, 2) -- a whirl has a second round
		if step < 1e-3 then return end
		local fed, due, way = s.flames or 0, s.flameAt or 0.3, (at - before) / step
		-- a fast blade is studs further each time: the flames are laid out along the way in between, each over a third of the last
		while fed < most and s.travelled >= due do
			fed += 1
			local size = cutSize(row)
			dragged(row, at:Lerp(before, math.clamp((s.travelled - due) / step, 0, 1)), way, size)
			due += row.Puffs[CUT_FLAME[1]].Size[1] * size * row.CutLap
			if fed > 2 and math.random() < row.CutGap[1] then due += row.CutGap[2] * (0.6 + 0.8 * math.random()) end
		end
		s.flameAt = due
		s.flames = fed
	end,
	-- the cut that was left in the air feeds the rest while it burns away (StrikeFX draws the burning, row.Cut.Burn)
	stop = function(s: any)
		local row = s.row
		local n = #s.points
		local flames, embers = row.CutFlames[kit.host.level()], row.CutEmbers[kit.host.level()]
		if n < 3 then return end
		local t0, fed, thrown = os.clock(), s.flames or 0, 0
		kit.host.run({
			step = function(now: number): boolean
				local u = (now - t0) / row.CutFeed
				while fed < flames * math.min(u, 1) do
					fed += 1
					-- the start of the cut goes out first: what is still fed is fed near its end
					local x = lerp(1, n - 0.01, 0.35 + 0.6 * math.random() ^ 0.7)
					local k = math.floor(x)
					local a, b = s.points[k], s.points[k + 1]
					dragged(row, a:Lerp(b, x - k), unit(b - a, UP), row.CutSize[1])
				end
				while thrown < embers * math.min(u, 1) do
					thrown += 1
					kit.burst(row, { "Fly" }, s.points[math.random(n)], UP, Vector3.zero, 1, 1)
				end
				return u < 1
			end,
			done = function() end,
		})
	end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local ignore: { Instance } = { info.target }
		if info.attacker then table.insert(ignore, info.attacker) end
		local foot, normal, soft = groundUnder(root.Position, ignore)
		local big = isBig(row, info)
		-- the flames jump over: a few licks from the blade into the body
		for k = 1, if big then 4 else 2 do
			flame(row, LICK[if big or k == 1 then 2 else 1], info.position + info.blow * (0.35 * k) + UP * (math.random() * 1.2 - 1))
		end
		kit.burst(row, { "Ember" }, info.position, unit(info.blow + UP, UP), Vector3.zero, if big then 2 else 1, 1)

		local f = fires[info.target]
		if f and (f.centre - foot).Magnitude > row.Rejoin * bulk(root) then f = nil :: any end
		if not f then
			if not kit.claim(row) then return end
			fireCount += 1
			f = { target = info.target, centre = foot, hits = 0, size = 0, steps = {}, touch = nil, spots = {}, heat = 0.1, last = now, untilT = now, owed = 0, tall = 0, from = info.attacker }
			fires[info.target] = f
			burn(row, f)
		end
		f.hits += 1
		f.last = now
		f.from = info.attacker
		if big then f.tall = now + row.Tall end
		f.heat += row.Heat[if big then 3 else math.min(f.hits, 2)]
		local stage = if big then 3 else math.min(f.hits, 2)
		local scale = (if soft then 1 else row.Stone) * bulk(root)
		local size, seconds = row.Reach[stage] * scale, row.Spread[stage]
		if size > f.size then
			table.insert(f.steps, { from = f.size, to = size, t0 = now, seconds = seconds })
			f.size = size
		end
		f.touch = touch("Burn", f.centre, { Size = f.size, Strength = row.Send[stage], Seconds = seconds, Id = f }) or f.touch
		if #f.spots == 0 then scatter(row, f, foot, normal, row.Reach[3] * scale) end
		f.untilT = math.max(f.untilT, now + seconds + row.Burn[2] + 0.3)
	end,
}

---------------------------------------------------------------------------
-- Storm: a delay. A near-silent cut; everything light lifts off the ground; then the bolt.
---------------------------------------------------------------------------
type Stone = { part: Part, home: Vector3, near: number, up: number, turn: CFrame, spin: Vector3, high: number, v: Vector3, at: Vector3 }
type Charge = { target: Model, t0: number, delay: number, big: boolean, struck: boolean, bright: boolean, stones: { Stone }, foot: Vector3, struckAt: number, info: HitInfo, mote: number }
local charges: { [Model]: Charge } = setmetatable({}, { __mode = "k" }) :: any
local stonePool: any = nil

local function newStone(): Instance
	local part = Instance.new("Part")
	part.Name = "StormStone"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- One jagged line that lives for a moment: a wide glow with a hard core.
type Line = { glow: { any }, core: { any }, points: { Vector3 }, width: { number }, swell: { number }?, beads: number? } -- hidden = pieces left out
local function line(row: any, points: { Vector3 }, w0: number, w1: number, coreOnly: boolean?): Line
	local core, glow = {}, {}
	local texture = kit.image("StormStrikeBolt")
	for _ = 1, #points - 1 do
		table.insert(core, (kit.takeLink(texture, row.Core, 1, 0.3, 1)))
		if not coreOnly then table.insert(glow, (kit.takeLink(texture, row.Glow, if kit.isNight() then row.GlowNight else row.GlowDay, 0.2, 1))) end
	end
	return { glow = glow, core = core, points = points, width = { w0, w1 } }
end

local function drawLine(row: any, l: Line, left: number)
	left = math.clamp(left, 0, 1)
	local last = #l.points - 1
	local function wide(s: number): number
		local w = lerp(l.width[1], l.width[2], s) * (0.5 + 0.5 * left)
		local i = math.floor(s * last + 0.5)
		if l.swell then w *= l.swell[i + 1] or 1 end
		-- cooling: it is drawn in to nothing between the beads, so no piece has a cut-off end
		if l.beads then w *= lerp(1, math.max(0, math.cos(2 * math.pi * i / row.Bolt.Beads)), l.beads) end
		return w
	end
	if #l.glow > 0 then
		kit.lay(l.glow, l.points, false, wide, function(): number return 1 - left ^ 0.6 end)
		kit.lay(l.core, l.points, false, function(s: number): number return wide(s) * row.CoreShare end, function(): number return 1 - left ^ 0.8 end)
	else
		kit.lay(l.core, l.points, false, wide, function(s: number): number return 1 - left * (1 - 0.5 * s) end)
	end
end

local function dropLine(l: Line)
	kit.giveAll(l.glow)
	kit.giveAll(l.core)
end

-- Runs a set of lines for `life` seconds and gives them back. shape(u) may rebuild them.
local function lines(row: any, life: number, made: { Line }, each: ((k: number, l: Line, t: number) -> number)?)
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= life then return false end
			for k, l in made do drawLine(row, l, if each then (each :: any)(k, l, t) else (1 - t / life) ^ 1.3) end
			return true
		end,
		done = function()
			for _, l in made do dropLine(l) end
		end,
	})
end

local function quickArc(row: any, c: Charge, root: BasePart)
	local arc = row.Arc
	-- it comes in along the line of the cut
	local from = root.Position - unit(c.info.blow, UP) * 4 + UP * 1.6
	local body = root.Position + UP * 0.4
	local side = (root.CFrame.RightVector * FLAT).Unit
	local way = if math.random() < 0.5 then 1 else -1
	local ends = { { from, body, 3 }, { body, root.Position + UP * 1.9 + side * (0.6 * way), 2 }, { body, c.foot + side * (-0.9 * way) + UP * 0.05, 2 } }
	local made = {}
	for k, e in ends do made[k] = line(row, kit.broken({ e[1], e[2] }, arc.Rough, e[3] :: any), arc.Width[1] / (if k == 1 then 1 else 1.8), arc.Width[2] / (if k == 1 then 1 else 2.5), k > 1) end
	local turned = false
	lines(row, arc.Life, made, function(k: number, l: Line, t: number): number
		if t > arc.Reshape and not turned then
			if k == #ends then turned = true end
			l.points = kit.broken({ ends[k][1], ends[k][2] }, arc.Rough, ends[k][3])
		end
		return (1 - t / arc.Life) ^ 1.2
	end)
end

local function bigBolt(row: any, c: Charge, root: BasePart)
	local B = row.Bolt
	local q = kit.host.level()
	local head = root.Position + UP * (2.2 * bulk(root))
	local side = attackLine(root, c.info.attacker, c.info.blow):Cross(UP)
	local slant = side * (row.Slant[1] * (if math.random() < 0.5 then 1 else -1)) + side:Cross(UP) * -row.Slant[2]
	local top = head + UP * row.Sky + slant
	local main = kit.broken({ top, head }, B.Rough, B.Splits[q])
	local made = { line(row, main, B.Width[1], B.Width[2]) }
	local swell = {}
	for k = 1, #main do swell[k] = lerp(B.Uneven, 1, math.random()) end
	made[1].swell = swell -- no two pieces equally thick: an even band reads as a tube
	for i = 1, B.Forks[q] do
		-- branches leave the bolt outward and down, shorter toward the ground, and end in a point
		local k = math.clamp(math.floor(#main * (0.4 + 0.55 * (i - math.random() * 0.6) / B.Forks[q])), 2, #main - 1)
		local out = side * (if i % 2 == 0 then 1 else -1) * (0.6 + 0.4 * math.random()) - UP * (0.6 + 0.4 * math.random()) - side:Cross(UP) * (0.7 * math.random()) -- and never back onto the attacker
		table.insert(made, line(row, kit.broken({ main[k], main[k] + out.Unit * between(B.ForkLong) }, B.Rough, 2), B.ForkWidth, 0, true))
	end
	lines(row, B.Life, made, function(k: number, l: Line, t: number): number
		if k > 1 then return 1 - t / B.ForkLife end
		-- the channel cools into a string of beads
		l.beads = smooth(B.Bead, B.Bead + 0.14, t)
		return (1 - t / B.Life) ^ 1.4
	end)
	-- down over the body into the ground, beside the face; the first on the side the camera sees
	local camera = workspace.CurrentCamera
	if camera and side:Dot(camera.CFrame.Position - root.Position) < 0 then side = -side end
	local downs = {}
	for i = 1, row.Down[q] do
		local way = if i % 2 == 0 then -1 else 1
		local middle = root.Position + side * (way * (1.5 + 0.5 * math.random())) + UP * (math.random() * 0.8)
		local foot = c.foot + side * (way * (0.5 + math.random())) + UP * 0.05
		table.insert(downs, line(row, kit.broken({ head, middle, foot }, B.Rough, 1), if i == 1 then 0.8 else 0.5, 0.35, i > 1))
	end
	lines(row, B.Life * 0.8, downs)
end

-- Light runs through the cracks of the ground, away from where the bolt went in.
local function roots(row: any, foot: Vector3, normal: Vector3)
	local R = row.Roots
	local made: { { links: { any }, points: { Vector3 } } } = {}
	local count = R.Count[kit.host.level()]
	for i = 1, count do
		local a = 2 * math.pi * (i + math.random() * 0.5) / count
		local points, at = { foot + normal * 0.08 }, foot
		local long = R.Long * (0.6 + 0.5 * math.random())
		for _ = 1, 4 do
			a += (math.random() - 0.5) * 1.3
			at += Vector3.new(math.cos(a), 0, math.sin(a)) * (long / 4)
			at = onSlope(foot, normal, at.X, at.Z)
			table.insert(points, at + normal * 0.08)
		end
		local links = {}
		for k = 1, 4 do links[k] = kit.takeLink(kit.image("StormStrikeBolt"), row.Core:Lerp(row.Glow, 0.35), 1, 0.1, 1) end
		table.insert(made, { links = links, points = points })
	end
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= R.Life then return false end
			local left = (1 - t / R.Life) ^ 1.8
			for _, r in made do
				for k, link in r.links do
					local a, b = r.points[k], r.points[k + 1]
					local x = (b - a).Unit
					local frame = CFrame.fromMatrix(a, x, normal:Cross(x))
					link.a0.WorldCFrame, link.a1.WorldCFrame = frame, frame + (b - a)
					link.beam.FaceCamera = false
					link.beam.Width0, link.beam.Width1 = lerp(R.Width[1], R.Width[2], (k - 1) / 4), lerp(R.Width[1], R.Width[2], k / 4)
					link.beam.Transparency = NumberSequence.new(1 - left :: number)
					link.beam.Enabled = t * 1.5 >= 0.05 * (k - 1)
				end
			end
			return true
		end,
		done = function()
			for _, r in made do kit.giveAll(r.links) end
		end,
	})
end

local function strike(row: any, c: Charge, now: number)
	c.struck, c.struckAt = true, now
	local root = kit.rootOf(c.target)
	if not root then return end
	local foot, normal = groundUnder(root.Position, if c.info.attacker then { c.target, c.info.attacker } else { c.target })
	c.foot = foot
	touch("Bolt", foot, { Size = row.BoltSize[if c.big then 2 else 1], Strength = row.Send[if c.big then 2 else 1] })
	kit.burst(row, { "Spark" }, root.Position + UP * (if c.big then -1.5 else 0.4), UP, Vector3.zero, if c.big then 1 else 0.4, 1)
	if not c.big then
		quickArc(row, c, root)
	else
		local at = root.Position + UP * 2
		kit.shine(row, function(): Vector3? return at end, c.bright)
		bigBolt(row, c, root)
		roots(row, foot, normal)
		local ring = row.Ring[kit.host.level()]
		for i = 1, ring do
			local a = 2 * math.pi * i / ring
			local out = Vector3.new(math.cos(a), 0.08, math.sin(a)).Unit
			kit.burst(row, { "Dust" }, foot + UP * 0.35 + out * 0.6, out, Vector3.zero, 1, 1)
		end
	end
	for _, s in c.stones do
		local out = unit((s.at - foot) * FLAT, Vector3.xAxis)
		local k = if c.big then 1 else 0.16
		s.v = out * (row.Kick * (0.7 + 0.6 * math.random()) * k) + UP * (6 * math.random() * k)
	end
end

local function leaders(row: any, c: Charge, root: BasePart)
	local count = row.Leaders[kit.host.level()]
	if count == 0 then return end
	local made = {}
	for i = 1, count do
		local a = i * 2 * math.pi / count + math.random() * 0.4
		local out = Vector3.new(math.cos(a), 0, math.sin(a)) * (1 + 1.6 * math.random())
		local from = c.foot + out + UP * 0.05
		made[i] = line(row, kit.broken({ from, c.foot + out * 0.6 + UP * between(row.LeaderHigh) }, row.Arc.Rough, 2), row.LeaderWidth, 0.03, true)
	end
	lines(row, c.delay, made, function(k: number, l: Line, t: number): number
		-- each feels its way up, one link after another
		local shown = t / c.delay * 1.4 - 0.06 * k
		l.hidden = function(i: number): boolean return i / #l.core > shown end
		return row.LeaderAlpha
	end)
end

local function charge(row: any, c: Charge)
	kit.host.run({
		step = function(now: number, dt: number): boolean
			dt = math.min(dt, MAX_DT)
			local t = now - c.t0
			if not c.struck and t >= c.delay then strike(row, c, now) end
			local parts: { BasePart }, frames: { CFrame } = {}, {}
			for i, s in c.stones do
				if not c.struck then
					local u = 1 - (1 - math.min(t / c.delay, 1)) ^ 2.4
					local goal = s.home.Y + row.Lift[if c.big then 2 else 1] * s.up * s.near * u
					s.at += UP * ((goal - s.at.Y) * math.min(1, dt * 30))
					s.high += dt * 0.5
				else
					s.v -= UP * (row.Fall * dt)
					s.at += s.v * dt
					s.high += dt * math.min(3, s.v.Magnitude * 0.5)
					if s.at.Y <= s.home.Y then
						s.at = Vector3.new(s.at.X, s.home.Y, s.at.Z)
						s.v = if s.v.Y < -5 then s.v * Vector3.new(0.45, -0.25, 0.45) else Vector3.zero
					end
				end
				parts[i] = s.part
				frames[i] = CFrame.new(s.at) * s.turn * CFrame.Angles(s.spin.X * s.high, s.spin.Y * s.high, s.spin.Z * s.high)
			end
			if #parts > 0 then workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
			if not c.struck and c.big and now >= c.mote then
				c.mote = now + 0.02
				kit.burst(row, { "Mote" }, c.foot + Vector3.new((math.random() - 0.5) * 5.5, 0.1, (math.random() - 0.5) * 5.5), UP, Vector3.zero, 1, 1)
			end
			if not c.struck then return true end
			local after = now - c.struckAt - row.Rest
			if after > 0 then
				for _, s in c.stones do s.part.Transparency = math.min(1, after / 0.25) end
			end
			return after < 0.25
		end,
		done = function()
			for _, s in c.stones do stonePool:give(s.part) end
			table.clear(c.stones)
			if charges[c.target] == c then charges[c.target] = nil end
			kit.release(row)
		end,
	})
end

local storm = {
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local big = isBig(row, info)
		local foot, normal = groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		local delay = row.Delay[if big then 2 else 1]
		local c = charges[info.target]
		if c and not c.struck then
			-- a second blow before the first bolt fell: one bolt for both
			c.big = c.big or big
			c.info = info
			c.bright = c.bright or info.bright
			c.delay = math.max(c.delay, now - c.t0 + (if big then delay * 0.6 else 0))
			return
		end
		if c and (c.foot - foot).Magnitude < 2.5 then
			for _, s in c.stones do s.part.Transparency, s.v = 0, Vector3.zero end
			c.t0, c.delay, c.big, c.struck, c.bright, c.foot, c.info = now, delay, big, false, info.bright, foot, info
		else
			if not kit.claim(row) then return end
			if not stonePool then stonePool = kit.pool(newStone, 30) end
			local stones: { Stone } = {}
			for i = 1, row.Stones[kit.host.level()] do
				local a, d = math.random() * 2 * math.pi, lerp(row.Around[1], row.Around[2], math.random() ^ 0.6)
				local size = lerp(row.Stone[1], row.Stone[2], math.random() ^ 1.8)
				local home = onSlope(foot, normal, foot.X + math.cos(a) * d, foot.Z + math.sin(a) * d) + UP * (size * 0.3)
				local part = stonePool:take() :: Part
				-- flat, broken shards, no two alike: wedges and corners, never cubes
				part.Shape = if math.random() < 0.6 then Enum.PartType.CornerWedge else Enum.PartType.Wedge
				part.Size = Vector3.new(size, size * lerp(0.3, 0.55, math.random()), size * lerp(0.6, 1.3, math.random()))
				part.Color = row.StoneColor
				part.Material = row.Material
				part.Transparency = 0
				part.CFrame = CFrame.new(home)
				part.Parent = kit.host.folder()
				stones[i] = { part = part, home = home, near = 1.15 - 0.18 * d, up = 0.35 + 0.65 * math.random(), turn = CFrame.Angles(math.random() * 6, math.random() * 6, 0), spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 6, high = 0, v = Vector3.zero, at = home }
			end
			c = { target = info.target, t0 = now, delay = delay, big = big, struck = false, bright = info.bright, stones = stones, foot = foot, struckAt = now, info = info, mote = now }
			charges[info.target] = c
			charge(row, c)
		end
		touch("Charge", foot, { Size = row.ChargeSize, Strength = row.Send[if big then 2 else 1], Seconds = delay })
		if big then leaders(row, c, root) end
	end,
}

---------------------------------------------------------------------------
-- Sea: a weight. One sheet of water hangs on the path the blade has travelled, always late; when the blade stops it cannot.
---------------------------------------------------------------------------
type Water = {
	body: Model, skin: any, template: MeshPart, lip: { any }, veins: { { any } },
	p: { Vector3 }, v: { Vector3 }, path: { Vector3 }, back: number, length: number, fresh: boolean,
	swings: number, last: number, seen: number, phase: string, since: number,
	turn: number, own: boolean, from: Vector3, way: Vector3, foot: Vector3, normal: Vector3, size: number, crowns: number, cards: number, landed: number?, landedAt: { [number]: boolean }, sent: boolean,
	tip: Attachment?, swing: any,
}
local waters: { [Model]: Water } = setmetatable({}, { __mode = "k" }) :: any

local function sheetBones(part: Instance): { Bone }
	local found: { Bone } = {}
	for _, child in part:GetDescendants() do
		if child:IsA("Bone") then
			local i, j = string.match(child.Name, "^S(%d+)_(%d+)$")
			if i and j then found[(tonumber(i) :: number - 1) * ACROSS + (tonumber(j) :: number)] = child end
		end
	end
	return found
end

local function sheetTemplate(row: any): MeshPart?
	local found = kit.assets():FindFirstChild(row.Mesh)
	return if found and found:IsA("MeshPart") then found else nil
end

-- A point on the blade's past path, `back` studs behind its end.
local function onPath(w: Water, back: number): Vector3
	local path = w.path
	local at = path[#path]
	for k = #path - 1, 1, -1 do
		local step = (path[k] - at).Magnitude
		if step >= back then return at:Lerp(path[k], back / math.max(step, 1e-4)) end
		back -= step
		at = path[k]
	end
	return at
end

local function extend(w: Water, at: Vector3)
	local last = w.path[#w.path]
	if last then
		local step = (at - last).Magnitude
		if step < 0.12 then return end
		w.back += step
		w.length += step
	end
	table.insert(w.path, at)
	if #w.path > 90 then w.length -= (w.path[2] - (table.remove(w.path, 1) :: Vector3)).Magnitude end
end

-- The next cut starts somewhere else: the water swings over there around the fighter, past the front, not straight through anyone.
local function swingOver(w: Water, root: BasePart, to: Vector3)
	local from = w.path[#w.path]
	if not from or (to - from).Magnitude < 2 then return end
	local a, b = root.CFrame:PointToObjectSpace(from), root.CFrame:PointToObjectSpace(to)
	-- angle from straight ahead: 0 is the front, so going from one to the other passes it
	local a0, b0 = math.atan2(a.X, -a.Z), math.atan2(b.X, -b.Z)
	local ra, rb = Vector3.new(a.X, 0, a.Z).Magnitude, Vector3.new(b.X, 0, b.Z).Magnitude
	local bow = 2.6 * (1 - math.clamp(math.abs(b0 - a0) / math.pi, 0, 1))
	for k = 1, 9 do
		local u = k / 10
		-- bowed outward, more so for a short way over: water that turns back on the spot would fold up into a lump
		local angle, r = lerp(a0, b0, u), lerp(ra, rb, u) + math.sin(math.pi * u) * bow
		extend(w, root.CFrame * Vector3.new(math.sin(angle) * r, lerp(a.Y, b.Y, u), -math.cos(angle) * r))
	end
end

local function profileAt(row: any, s: number): (number, number)
	local P = row.Profile
	local u = math.clamp(s, 0, 1) * (#P - 1)
	local k = math.min(math.floor(u), #P - 2)
	local a, b = P[k + 1], P[k + 2]
	return lerp(a[1], b[1], u - k), lerp(a[2], b[2], u - k)
end

local function letFall(w: Water, now: number)
	w.phase, w.since = "free", now
	if waters[w.body] == w then waters[w.body] = nil end
	w.foot, w.normal = groundUnder(w.p[math.ceil(#w.p / 2)] + UP * 2, { w.body })
end

local function leash(row: any, w: Water, now: number, h: number)
	local root = kit.rootOf(w.body)
	local tip = w.tip
	-- only the cut itself leads it: between two cuts it hangs where the last one ended, and the next pulls it over
	if root and tip and not w.swing.done and tip:IsDescendantOf(workspace) then
		-- outside the swing, so that the fighters stay in sight
		local at = tip.WorldPosition
		local out = unit((at - root.Position) * FLAT, root.CFrame.LookVector)
		at += out * row.Outside
		local floor = root.Position.Y - 3
		at = Vector3.new(at.X, math.clamp(at.Y, floor + row.Low, floor + row.High), at.Z)
		if w.fresh then
			w.fresh = false
			swingOver(w, root, at)
		end
		extend(w, at)
	end
	-- heavy: it hangs on a moment longer before it follows a new cut, and no longer follows once the wave is coming
	if w.phase == "leash" and (w.swings == 1 or now - w.last > row.Late) then
		w.back = math.max(0, w.back - (row.Chase[1] + row.Chase[2] * w.back) * h)
	end
	if #w.path == 0 then return end
	local full = math.clamp((w.swings - 1) / 2, 0, 1)
	local long, wide = lerp(row.Long[1], row.Long[2], full), lerp(row.Wide[1], row.Wide[2], full) / 2
	-- there is only as much water as there is path yet
	local grown = math.clamp((w.length - w.back) / long, 0.05, 1)
	long *= grown
	wide *= 0.3 + 0.7 * grown
	local centres: { Vector3 } = {}
	for i = 1, ALONG do centres[i] = onPath(w, w.back + (1 - (i - 1) / (ALONG - 1)) * long) end
	local middle = if root then root.Position else centres[1]
	local idle = if w.swing.done then smooth(0.1, 0.45, now - w.last) else 0
	for i = 1, ALONG do
		local s = (i - 1) / (ALONG - 1)
		local along = unit(centres[math.min(i + 1, ALONG)] - centres[math.max(i - 1, 1)], UP)
		local out = unit((centres[i] - middle) * FLAT, Vector3.xAxis)
		local across = along:Cross(out)
		if across.Y > 0 then across = -across end -- the torn edge hangs down
		across = unit(across, -UP)
		-- hanging still it is still water: a slow swell runs through it and its tail sinks
		local wave = out * (math.sin(s * 8 - now * 10) * row.Ripple) + UP * (math.sin(s * 5 - now * 6) * row.Ripple * 0.7)
			+ (UP * math.sin(s * 5.5 - now * 7.5) + out * math.cos(s * 5.5 - now * 7.5)) * (row.Swell * idle) - UP * (row.Sag * idle * (1 - s) ^ 1.5)
		for j = 1, ACROSS do
			local k = (i - 1) * ACROSS + j
			local side = (j - 1) / (ACROSS - 1) * 2 - 1
			local goal = centres[i] + across * (side * wide) + wave - out * (0.22 * side * side)
			local v = w.v[k] + ((goal - w.p[k]) * row.Spring - w.v[k] * row.Damp) * h
			if v.Magnitude > 60 then v = v.Unit * 60 end
			w.v[k] = v
			w.p[k] += v * h
		end
	end
end

local function roll(row: any, w: Water, now: number, h: number)
	local t = now - w.since
	local run = row.Start + row.Speed * t - 1.4 * math.exp(-6 * t)
	local rise, curl = smooth(0, 0.26, t), smooth(0.16, 0.44, t)
	local side = w.way:Cross(UP) * w.turn
	local pull = lerp(90, 300, smooth(0, 0.16, t)) -- gathers first, then snaps up
	for i = 1, ALONG do
		local s = (i - 1) / (ALONG - 1)
		local ahead, high = profileAt(row, s)
		if s > 0.6 then -- the lip stands up first and curls over later
			ahead -= (s - 0.6) * (1 - curl) * 3
			high += (s - 0.6) * (1 - curl) * 4
		end
		for j = 1, ACROSS do
			local k = (i - 1) * ACROSS + j
			local a = (j - 1) / (ACROSS - 1) * 2 - 1
			local edge = 1 - 0.42 * a * a
			local spot = w.from + w.way * (run + (ahead * (0.75 + 0.25 * edge) - 1.4 * a * a) * w.size) + side * (a * row.Half * w.size * (0.6 + 0.4 * rise))
			local goal = onSlope(w.foot, w.normal, spot.X, spot.Z) + UP * (0.2 + high * row.Tall * edge * w.size * (0.35 + 0.65 * rise))
			w.v[k] += ((goal - w.p[k]) * pull - (w.v[k] - w.way * row.Speed) * 26) * h
			w.p[k] += w.v[k] * h
		end
	end
	if t >= row.Free then
		for i = 1, ALONG do
			local s = (i - 1) / (ALONG - 1)
			for j = 1, ACROSS do
				local k = (i - 1) * ACROSS + j
				local a = (j - 1) / (ACROSS - 1) * 2 - 1
				w.v[k] = w.way * (6.5 + 7 * s) + side * (a * 1.6) + UP * (w.v[k].Y * 0.4 - 6 * smooth(0.7, 1, s))
			end
		end
		w.phase, w.since = "free", now
	end
end

-- Loose water: it falls, runs on along the ground, lies there and sinks in.
local function pour(row: any, w: Water, now: number, h: number): number
	local rolled = w.way.Magnitude > 0.5
	for k = 1, #w.p do
		local floor = onSlope(w.foot, w.normal, w.p[k].X, w.p[k].Z).Y + 0.1
		local v = w.v[k] - UP * (row.Gravity * h)
		local p = w.p[k] + v * h
		if p.Y <= floor then
			p = Vector3.new(p.X, floor, p.Z)
			v = Vector3.new(v.X, 0, v.Z) * math.max(0, 1 - row.Rub * h)
			if not w.landedAt[k] then
				w.landedAt[k] = true
				w.landed = w.landed or now
				-- crowns where it comes down first, foam that runs on
				if w.crowns > 0 and k % 3 == 0 then
					w.crowns -= 1
					kit.burst(row, { "Crown", "Mist" }, p + UP * 0.1, unit(UP + v * 0.05, UP), Vector3.zero, if rolled then 1 else 0.6, 1)
				end
				if rolled and w.cards > 0 and now - w.landed > 0.1 then
					-- one torn line of unequal patches comes out from under the front of the wave
					local front = w.p[(ALONG - 1) * ACROSS + 3]
					local side = w.way:Cross(UP)
					for i = 1, w.cards do
						local patch = row.Patches[i]
						local spot = front + (w.way * (patch.Ahead - row.CardBack) + side * patch.Side) * w.size
						kit.groundCard(row, onSlope(w.foot, w.normal, spot.X, spot.Z), w.way + side * patch.Turn, row.Foam, patch)
					end
					w.cards = 0
				end
			end
		end
		w.v[k], w.p[k] = v, p
	end
	local landed = w.landed
	return if landed then smooth(row.Lie, row.Lie + row.Sink, now - landed) else 0
end

local function drawWater(row: any, w: Water, sunk: number, now: number)
	local p = w.p
	local n = #p
	w.skin.part.CFrame = CFrame.new(p[math.ceil(n / 2)]) -- the engine culls a mesh by its part's box
	for i = 1, ALONG do
		for j = 1, ACROSS do
			local k = (i - 1) * ACROSS + j
			local x = p[k + (if i < ALONG then ACROSS else 0)] - p[k - (if i > 1 then ACROSS else 0)]
			local z = p[k + (if j < ACROSS then 1 else 0)] - p[k - (if j > 1 then 1 else 0)]
			x = unit(x, Vector3.xAxis)
			local y = z:Cross(x)
			y = if y.Magnitude > 1e-3 then y.Unit else unit(UP - x * x.Y, Vector3.zAxis)
			-- lying on the ground it goes down into it
			local bone = w.skin.bones[k]
			-- Studio's importer leaves out bones that hold no part of the mesh (two corners of the pointed tail)
			if bone then bone.WorldCFrame = CFrame.fromMatrix(p[k] - UP * (0.6 * sunk), x, y) * w.skin.turn[k] end
		end
	end
	-- the first drops are not a sheet yet: it shows once there is enough of it to be drawn out
	w.seen = math.max(w.seen, if w.phase == "leash" then smooth(3, 6.5, w.length - w.back) else smooth(0, 0.12, now - w.since))
	local born = w.seen
	local clear = if w.phase == "leash" then row.Clear else row.WaveClear
	if w.own then clear = math.max(clear, row.OwnClear) end
	local shown = born * (1 - sunk)
	w.skin.part.Transparency = 1 - (1 - clear) * shown
	-- the pale rim: along the sheet's upper edge; as a wave it runs out before the tip, where the torn foam takes over
	local L = row.Lip
	if #w.lip > 0 then
		local night = kit.isNight()
		local alpha = if night then L.Alpha.Night else L.Alpha.Day
		-- a line along the sheet, between its middle and a side; the sheet narrows toward its ends (sea_sheet.py, outline)
		local function along(side: number, out: number): { Vector3 }
			local made = {}
			for i = 1, ALONG do
				local full = math.max(0, math.sin(math.pi * math.clamp((i - 1) / (ALONG - 1) * 0.8 + 0.02, 0, 1))) ^ 0.62
				table.insert(made, p[(i - 1) * ACROSS + 3]:Lerp(p[(i - 1) * ACROSS + side], full * out))
			end
			return made
		end
		local leashed = w.phase == "leash"
		local dry = if w.landed and not leashed then 1 - smooth(0.1, 0.5, now - w.landed) else 1 -- the lines go before the water has sunk in
		if leashed or night then
			local edge = along(1, 0.95)
			kit.lay(w.lip, edge, true, function(s: number): number return lerp(L.Width[1], L.Width[2], s) * math.sin(math.pi * (0.08 + 0.88 * s)) end, function(s: number): number
				if leashed then return 1 - (1 - alpha) * shown * s end
				-- on the wave it is broken and half as strong: the torn crest is the brightest part
				local torn = smooth(0.35, 0.75, 0.5 + 0.5 * math.sin(s * L.Breaks * 6.28 - now * L.Veins.Slide))
				return 1 - (1 - alpha) * L.Wave * shown * dry * torn * math.sin(math.pi * math.clamp(s * 1.15, 0, 1))
			end)
		else
			for _, link in w.lip do link.beam.Enabled = false end
		end
		for k, links in w.veins do
			local V = L.Veins
			-- as a wave the lower one moves out to the far edge, which the crest does not reach
			kit.lay(links, along(V.Side[k], if leashed or k == 1 then V.Out[k] else 0.95), true, function(s: number): number return V.Width[k] * math.sin(math.pi * (0.06 + 0.88 * s)) end, function(s: number): number
				-- broken and slowly sliding, as light on water is; a whole line would read as a wire
				local glint = math.clamp(0.35 + 0.75 * math.sin(s * V.Breaks[k] * 6.28 + k * 2 - now * V.Slide), 0, 1)
				return 1 - (1 - V.Alpha) * shown * dry * glint * math.sin(math.pi * math.clamp((s - (1 - V.Long[k]) / 2) / V.Long[k], 0, 1))
			end)
		end
	end
end

local function flow(row: any, w: Water)
	local spray = 0
	kit.host.run({
		step = function(now: number, dt: number): boolean
			local left = math.min(dt, 1 / 15)
			local sunk = 0
			if w.phase == "leash" and (now - w.last > row.Drop or not w.body:IsDescendantOf(workspace)) then letFall(w, now) end
			-- stiff springs: small even steps, or a slow frame throws the water about
			while left > 1e-5 do
				local h = math.min(left, 1 / 120)
				left -= h
				if w.phase == "leash" then leash(row, w, now, h) elseif w.phase == "wave" then
					if now >= w.since then roll(row, w, now, h) else leash(row, w, now, h) end
				else sunk = pour(row, w, now, h) end
			end
			if w.phase == "free" and w.way.Magnitude > 0.5 and not w.sent then
				w.sent = true
				local S = row.Send
				touch("Water", onSlope(w.foot, w.normal, w.foot.X, w.foot.Z), { Size = S.Half * w.size, Strength = S.Strength, Direction = w.way, Length = S.Length * w.size, Seconds = S.Seconds })
			end
			-- drops torn off while it is whipped round
			spray += dt
			if spray > 0.035 and w.phase ~= "free" then
				spray = 0
				local k = math.random(#w.p)
				if w.v[k].Magnitude > 12 then kit.burst(row, { "Spray" }, w.p[k], w.v[k].Unit, Vector3.zero, 1, 1) end
				if w.phase == "wave" and now >= w.since then
					-- the crest tears off into foam while it runs
					for n = 1, row.Torn[kit.host.level()] do
						kit.burst(row, if n == 1 then { "Foam", "Mist" } else { "Foam" }, w.p[(ALONG - math.random(1, 3)) * ACROSS + math.random(ACROSS)] + UP * 0.1, unit(w.way + UP * (0.3 + 0.7 * math.random()), UP), Vector3.zero, 1, 1)
					end
				end
			end
			drawWater(row, w, sunk, now)
			return sunk < 1 and now - w.since < 6 or w.phase == "leash"
		end,
		done = function()
			kit.giveSkin(w.template, w.skin)
			kit.giveAll(w.lip)
			for _, links in w.veins do kit.giveAll(links) end
			if waters[w.body] == w then waters[w.body] = nil end
			kit.release(row)
		end,
	})
end

local sea = {
	start = function(s: any)
		local row = s.row
		local now = os.clock()
		local w = waters[s.body]
		if w then
			w.swings += 1
			w.swing = s
			w.fresh = true
			w.last = now
			return
		end
		local template = sheetTemplate(row)
		if not template or not kit.claim(row) then return end
		local skin = kit.takeSkin(template, if kit.isNight() then row.Water:Lerp(Color3.new(), 0.25) else row.Water, Enum.Material.SmoothPlastic, 0.12, sheetBones)
		-- a see-through part shows only the painted streaks of a plain texture: the sheet in the place carries them as an overlay on its own colour
		if not skin.part:FindFirstChildOfClass("SurfaceAppearance") then skin.part.TextureID = kit.image("SeaStrikeSkin") or "" end
		skin.part.Transparency = 1
		local lip, veins = {}, {}
		if kit.host.level() >= row.Lip.From then
			local pale = row.Lip.Color:Lerp(Color3.new(), 1 - (if kit.isNight() then row.Lip.Dim.Night else row.Lip.Dim.Day))
			for k = 1, ALONG - 1 do lip[k] = kit.takeLink(kit.image("StrikeGlow"), pale, 0.1, 0.1, 3) end
			if kit.isNight() then
				-- by night the streaks of the water carry a little light too: the edge alone does not show its body
				for k in row.Lip.Veins.Side do
					veins[k] = {}
					for i = 1, ALONG - 1 do veins[k][i] = kit.takeLink(nil, row.Lip.Veins.Color, 0.3, row.Lip.Over, 4) end
				end
			end
			for _, link in lip do link.beam.Texture = "" end -- a plain soft line; its width does the drawing
		end
		local at = s.points[1] or s.body:GetPivot().Position
		local tip = s.body:FindFirstChild("TrailTip", true)
		local made: Water = {
			body = s.body, skin = skin, template = template, lip = lip, veins = veins, p = table.create(ALONG * ACROSS, at), v = table.create(ALONG * ACROSS, Vector3.zero), path = {}, back = 0, length = 0, fresh = false,
			swings = 1, last = now, seen = 0, phase = "leash", since = now, turn = 1, own = kit.isMe(s.body), from = at, way = Vector3.zero, foot = at, normal = UP, size = 1,
			crowns = row.Puffs.Crown.Count[kit.host.level()], cards = row.Cards[kit.host.level()], landed = nil, landedAt = {}, sent = false,
			tip = if tip and tip:IsA("Attachment") then tip else nil, swing = s,
		}
		waters[s.body] = made
		flow(row, made)
	end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		kit.burst(row, { "Crown" }, info.position, unit(info.blow + UP * 0.6, UP), Vector3.zero, 0.5, 1)
		local w = info.attacker and waters[info.attacker]
		if not w or w.phase ~= "leash" then return end
		if kit.isMe(info.target) then w.own = true end
		if not isBig(row, info) then return end
		-- the blade stops, the water does not
		local mine = kit.rootOf(info.attacker) or root
		w.phase, w.since = "wave", os.clock() + row.Gather
		waters[w.body] = nil
		w.way = attackLine(root, info.attacker, info.blow)
		w.foot, w.normal = groundUnder(root.Position, { info.target, w.body })
		-- it breaks loose where it hangs, beside the victim, not back at the striker's feet
		local reach = math.max(0, ((root.Position - mine.Position) * FLAT).Magnitude - row.Short)
		w.from = Vector3.new(mine.Position.X, w.foot.Y, mine.Position.Z) + w.way * reach
		-- the sheet hangs on edge: it opens out to the side its lower edge already leans to
		local lean = Vector3.zero
		for k = 1, #w.p, ACROSS do lean += w.p[k + ACROSS - 1] - w.p[k] end
		w.turn = if lean:Dot(w.way:Cross(UP)) < 0 then -1 else 1
		w.size = lerp(row.Wave[1], row.Wave[2], math.clamp((w.swings - 1) / 2, 0, 1)) * bulk(root)
	end,
}

---------------------------------------------------------------------------
-- Holy: a drawing. Nothing moves. Each hit presses straight lines of light into the air; the last completes the sign, and light comes down.
---------------------------------------------------------------------------
type Stroke = { shade: any, lit: any, print: any, at: number, star: boolean, out: number? }
type Sign = { target: Model, centre: Vector3, face: Vector3, side: Vector3, foot: Vector3, fall: Vector3, strokes: { [number]: Stroke }, last: number, whole: number?, shafts: { any }, gone: boolean, scale: number, moted: number }
local signs: { [Model]: Sign } = setmetatable({}, { __mode = "k" }) :: any

-- Places one flat picture from `tail` to `head` (its width lies along `across`).
local function press(link: any, tail: Vector3, head: Vector3, across: Vector3, width: number)
	local x = (head - tail).Unit
	local frame = CFrame.fromMatrix(tail, x, (across - x * across:Dot(x)).Unit)
	link.a0.WorldCFrame, link.a1.WorldCFrame = frame, frame + (head - tail)
	link.beam.FaceCamera = false
	link.beam.Width0, link.beam.Width1 = width, width
end

local function stroke(row: any, sign: Sign, index: number, at: number)
	if sign.strokes[index] then return end
	local star = index == #row.Wedges + 1
	local night = kit.isNight()
	local texture = kit.image(if star then "HolyStrikeStar" else "HolyStrikeWedge")
	local s: Stroke = {
		shade = kit.takeLink(texture, row.Shade, 0, 0, 1),
		lit = kit.takeLink(texture, row.Line, if night then row.Glow.Night else row.Glow.Day, 0.1, 1),
		print = kit.takeLink(texture, row.Line, 0.8, 0.05, 1),
		at = at, star = star, out = nil,
	}
	local w = if star then { 0, row.StarWide / 2, 0, -row.StarWide / 2 } else row.Wedges[index]
	local size, print = row.Size * sign.scale, row.Print * sign.scale
	local function air(x: number, y: number): Vector3 return sign.centre + sign.side * (x * size) + UP * (y * size) end
	local function floor(x: number, y: number): Vector3 return sign.foot + sign.side * (x * print) - sign.face * (y * print) end
	local wide = (if star then row.StarWide else row.WedgeWide)
	local lineAir = (air(w[1], w[2]) - air(w[3], w[4])).Unit
	press(s.lit, air(w[3], w[4]), air(w[1], w[2]), lineAir:Cross(sign.face), wide * size)
	press(s.shade, air(w[3] * 1.06, w[4] * 1.06), air(w[1] * 1.02, w[2] * 1.02), lineAir:Cross(sign.face), wide * size * 1.12)
	local lineFloor = (floor(w[1], w[2]) - floor(w[3], w[4])).Unit
	press(s.print, floor(w[3], w[4]), floor(w[1], w[2]), lineFloor:Cross(UP), wide * print)
	sign.strokes[index] = s
end

-- Transparency of a line that is drawn from its head: a0 is the tail.
local function drawn(alpha: number, u: number): NumberSequence
	alpha = math.clamp(alpha, 0, 1)
	if u >= 1 then return NumberSequence.new(alpha) end
	if u <= 0.02 then return NumberSequence.new(1) end
	local edge = math.clamp(1 - u, 0.01, 0.97)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(edge, 1), NumberSequenceKeypoint.new(edge + 0.02, alpha), NumberSequenceKeypoint.new(1, alpha) })
end

local function lightFalls(row: any, sign: Sign)
	local camera = workspace.CurrentCamera
	if not camera then return end
	-- the light finds the victim, who may have been driven a step or two away from the sign
	local root = kit.rootOf(sign.target)
	if root and (root.Position - sign.foot).Magnitude <= row.Moved * sign.scale then sign.fall = groundUnder(root.Position, { sign.target }) + UP * 0.12 end
	local look = unit((sign.fall - camera.CFrame.Position) * FLAT, Vector3.zAxis)
	local side = look:Cross(UP)
	for i = 1, row.Count[kit.host.level()] do
		local spec = row.Shafts[i]
		local link = kit.takeLink(kit.image("HolyStrikeShaft"), row.Shaft, if kit.isNight() then 1 else row.Added, 0, 1)
		local base = sign.fall + side * (spec.Side * sign.scale) + look * 0.9
		link.a0.WorldPosition, link.a1.WorldPosition = base, base + UP * row.High
		link.beam.Width0, link.beam.Width1 = spec.Width * sign.scale, spec.Width * sign.scale
		table.insert(sign.shafts, { link = link, spec = spec })
	end
	kit.shine(row, function(): Vector3? return sign.fall + UP * 6.5 end, true)
	touch("Bless", sign.fall, { Size = row.Send.Size * sign.scale, Strength = row.Send.Strength, Seconds = row.Send.Seconds })
end

local function stand(row: any, sign: Sign)
	kit.host.run({
		step = function(now: number): boolean
			local night = kit.isNight()
			local whole = sign.whole
			local light = if whole then now - (whole + row.Hold) else -1
			if light >= 0 and #sign.shafts == 0 then lightFalls(row, sign) end
			-- when each line goes out
			local leaving = if whole then whole + row.Hold + row.After elseif now - sign.last > row.Broken then sign.last + row.Broken else nil
			if leaving and now >= leaving and signs[sign.target] == sign then signs[sign.target] = nil end
			local alive = false
			local quiet = if whole and light < 0 then smooth(0.06, 0.3, now - whole) * row.Quiet else 0
			local pulse = if light >= 0 then math.exp(-light * 3) else 0
			for index, s in sign.strokes do
				local age = now - s.at
				if age < 0 then
					alive = true
					continue
				end
				local gone = 0
				if leaving then
					local place = table.find(row.Order, index) or #row.Order + 1
					local each, fade = row.Each, row.Fade
					if not whole then each, fade = row.Out / 8, row.Out / 2 end
					gone = smooth(0, fade, now - leaving - each * (place - 1))
				end
				local on = s.lit.beam
				local u = if s.star then (if age > 0.02 then 1 else 0) else age / row.Press
				if gone < 1 then alive = true end
				local white = math.clamp(1 - age / row.White, 0, 1) + pulse * 0.6
				local lit = if night then row.Lit.Night else row.Lit.Day
				on.Color = ColorSequence.new(row.Line:Lerp(row.Bright, math.min(1, if night then 0.25 + white else white * 0.45)) :: Color3)
				on.Brightness = 1 + (if night then 1.2 else 0.3) * white
				on.Transparency = drawn(1 - (1 - lit) * (1 - quiet) * (1 - gone), u)
				s.shade.beam.Transparency = drawn(1 - (1 - (if night then row.ShadeAlpha.Night else row.ShadeAlpha.Day)) * (1 - gone), u)
				s.print.beam.Transparency = drawn(1 - (1 - lerp(row.PrintAlpha, row.PrintLit, pulse)) * (1 - gone), u)
				on.Enabled, s.shade.beam.Enabled, s.print.beam.Enabled = gone < 1, gone < 1, gone < 1
			end
			-- five straight shafts, a fixed order, the middle one first
			if light >= 0 then
				local power = if night then row.Power.Night else row.Power.Day
				for i, shaft in sign.shafts do
					local t = light - 0.045 * (i - 1)
					local strength = shaft.spec.Strength * power * smooth(0, 0.06, t) * (1 - smooth(row.Stay - 0.06 * (i - 1), row.Stay + row.Leave - 0.1 * (i - 1), t))
					if strength > 0.004 then alive = true end
					local fallen = 1 - math.clamp(t / row.Fall, 0, 1)
					local keys: { NumberSequenceKeypoint } = {}
					for k = 0, 8 do
						local y = k / 8
						local there = if y >= fallen - 1e-6 then 1 else 0
						keys[k + 1] = NumberSequenceKeypoint.new(y, 1 - math.clamp(strength * there * (1 - 0.8 * y), 0, 1))
					end
					shaft.link.beam.Transparency = NumberSequence.new(keys)
					shaft.link.beam.Enabled = t >= 0
				end
				if light < row.After and now >= sign.moted then
					sign.moted = now + 0.12
					for _ = 1, 2 do kit.burst(row, { "Mote" }, sign.fall + sign.side * ((math.random() - 0.5) * 5) + sign.face * ((math.random() - 0.5) * 5) + UP * (math.random() * 4), UP, Vector3.zero, 1, 1) end
				end
			end
			return alive
		end,
		done = function()
			for _, s in sign.strokes do kit.giveAll({ s.shade, s.lit, s.print }) end
			for _, shaft in sign.shafts do kit.giveAll({ shaft.link }) end
			if signs[sign.target] == sign then signs[sign.target] = nil end
			kit.release(row)
		end,
	})
end

local holy = {
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local sign = signs[info.target]
		if sign and (sign.whole or (sign.foot - root.Position).Magnitude > row.Moved * sign.scale) then sign = nil :: any end
		if not sign then
			if not kit.claim(row) then return end
			local way = attackLine(root, info.attacker, info.blow)
			local turn = math.rad(row.Turn)
			local face = -way * math.cos(turn) + way:Cross(UP) * math.sin(turn)
			local scale = bulk(root)
			local foot = groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
			local made: Sign = {
				target = info.target, centre = root.Position + UP * (row.Up * scale) + way * row.Behind, face = face, side = UP:Cross(face).Unit, foot = foot + UP * 0.12, fall = foot + UP * 0.12,
				strokes = {}, last = now, whole = nil, shafts = {}, gone = false, scale = scale, moted = 0,
			}
			signs[info.target] = made
			stand(row, made)
			sign = made
		end
		if not sign then return end
		sign.last = now
		local n, late = #row.Wedges, 0
		local wanted = if isBig(row, info) then n else 2
		for index = 1, n do
			if wanted > 0 and not sign.strokes[index] then
				stroke(row, sign, index, now + late)
				late += row.Late
				wanted -= 1
			end
		end
		if isBig(row, info) then
			stroke(row, sign, n + 1, now + late)
			sign.whole = now + late
		end
	end,
}

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
-- True when everything a row needs is in the place; until then its school keeps the older look.
function StrikeCombos.ready(row: any): boolean
	for _, name in row.Needs or {} do
		if not kit.uploaded(name) then return false end
	end
	return not row.Mesh or sheetTemplate(row) ~= nil
end

function StrikeCombos.install(lent: any, elements: { [string]: any })
	kit = lent
	StrikeHeavy.install(lent)
	local helpers = { groundUnder = groundUnder, onSlope = onSlope, touch = touch, isBig = isBig }
	StrikeStorm.install(lent, helpers)
	StrikeFire.install(lent, helpers)
	StrikeSea.install(lent, helpers)
	StrikeHoly.install(lent, helpers)
	StrikeBlood.install(lent, helpers, elements)
	StrikeNature.install(lent, helpers)
	StrikeDeath.install(lent, helpers)
	StrikeForce.install(lent, helpers)
	StrikeAsh.install(lent, helpers)
	StrikeCorruption.install(lent, helpers)
	StrikePlain.install(lent, helpers)
	StrikeCritical.install(lent)
	elements.PlainHeavy = StrikePlain.element
	elements.CorruptHeavy = StrikeCorruption.element
	elements.ForceHeavy, elements.AshHeavy = StrikeForce.element, StrikeAsh.element
	elements.BloodHeavy, elements.NatureHeavy, elements.DeathHeavy = StrikeBlood.element, StrikeNature.element, StrikeDeath.element
	elements.StormHeavy, elements.FireHeavy, elements.SeaHeavy, elements.HolyHeavy = StrikeStorm.element, StrikeFire.element, StrikeSea.element, StrikeHoly.element
	elements.FireHunger, elements.StormDelay, elements.SeaWeight, elements.HolyDrawing = fire, storm, sea, holy
end

-- The meshes that must be drawn once before their first strike.
function StrikeCombos.warm(rows: any): { MeshPart }
	local sheet = sheetTemplate(rows.sea)
	return if sheet then { sheet } else {}
end

function StrikeCombos.stats(): { fires: number, charges: number, waters: number, signs: number }
	local function count(t: any): number
		local n = 0
		for _ in t do n += 1 end
		return n
	end
	return { fires = count(fires), charges = count(charges), waters = count(waters), signs = count(signs) }
end

function StrikeCombos.stop()
	StrikeStorm.stop()
	StrikeFire.stop()
	StrikeSea.stop()
	StrikeHoly.stop()
	StrikeBlood.stop()
	StrikeNature.stop()
	StrikeDeath.stop()
	StrikeForce.stop()
	StrikeAsh.stop()
	StrikeCorruption.stop()
	StrikePlain.stop()
	StrikeCritical.stop()
	StrikeHeavy.stop()
	if stonePool then stonePool:destroy() end
	stonePool = nil
	for _, t in { fires, charges, waters, signs } :: { any } do table.clear(t) end
end

return StrikeCombos
