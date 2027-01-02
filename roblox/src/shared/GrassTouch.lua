--!native
--!optimize 2
-- GrassTouch: what the grass does when a move touches it. Listens to WorldTouch.
-- Put this ModuleScript in ReplicatedStorage, named "GrassTouch". Client only, owner: grass thread. Used by GrassSystem.
--
-- The owner's rule (Dec 24): subtle, unless a power move is unleashed. The move says so itself: below WorldTouch.POWER
-- grass bends and a few blades are nicked or singed, from there up it is cut, scorched or laid flat.
--
-- How it works
--   * A touch gathers the blades (GrassSystem) and still patches (GrassRings) it can reach, each with the moment it is
--     reached (WorldTouch.field against WorldTouch.reach).
--   * When its moment comes a blade starts a script: a few steps of height and colour, then it recovers. Between
--     steps nothing is written, so burnt grass costs nothing while it waits to grow back.
--   * tH (height share), tC (colour) and tW (lowered under a warning) live on the blade or patch itself. GrassSystem
--     and GrassRings read them whenever they dress it, so a burn is still there when you walk away and come back.
-- API: Touch.start(deps), Touch.stop(), Touch.reset(), Touch.step(now), Touch.mow(position, radius), Touch.tread(root, x, y, z),
-- Touch.setLevel(0..3), Touch.stats()

local WorldTouch = require(game:GetService("ReplicatedStorage"):WaitForChild("WorldTouch"))

local Touch = {}

local CHAR, EMBER, BROWN = Color3.fromRGB(30, 26, 23), Color3.fromRGB(255, 122, 36), Color3.fromRGB(128, 88, 48)
local FROST, WITHER = Color3.fromRGB(214, 228, 236), Color3.fromRGB(146, 120, 78)

-- A script is a list of steps { seconds after it starts, height share, colour, how far to that colour }; Back = seconds
-- it then takes to recover, in Steps steps. Rank: a stronger script replaces a weaker one, never the other way round.
local SCRIPTS = {
	Nick = { Rank = 1, { 0, 0.66 }, Hold = 18, Back = 8, Steps = 3 },
	Stand = { Rank = 1, { 0, 1.12 }, Hold = 0.3, Back = 0.1, Steps = 1 },
	Singe = { Rank = 2, { 0, 0.94, EMBER, 0.5 }, { 0.18, 0.86, BROWN, 0.6 }, Hold = 12, Back = 6, Steps = 3 },
	Damp = { Rank = 2, { 0, 1, Color3.new(), 0.14 }, Hold = 2, Back = 1.5, Steps = 2 },
	Chill = { Rank = 2, { 0, 1, FROST, 0.35 }, Hold = 3, Back = 2, Steps = 2 },
	Spot = { Rank = 3, { 0, 0.8, EMBER, 0.7 }, { 0.12, 0.62, CHAR, 0.9 }, Hold = 1.4, Back = 0.8, Steps = 4 },
	Trod = { Rank = 1, { 0, 0.42 }, Hold = 9, Back = 4, Steps = 3 },
	Flat = { Rank = 3, { 0, 0.5 }, Hold = 3, Back = 2.5, Steps = 4 },
	Wet = { Rank = 4, { 0, 0.55, Color3.new(), 0.34 }, Hold = 4, Back = 4, Steps = 5 },
	Frozen = { Rank = 4, { 0, 1, FROST, 0.4 }, { 0.25, 0.96, FROST, 0.78 }, Hold = 7, Back = 4, Steps = 5 },
	Withered = { Rank = 5, { 0, 0.92, WITHER, 0.45 }, { 0.5, 0.7, WITHER, 0.85 }, Hold = 40, Back = 16, Steps = 6 },
	Mown = { Rank = 5, { 0, 0.3 }, Hold = 20, Back = 25, Steps = 6 },
	Star = { Rank = 5, { 0, 0.8, EMBER, 0.85 }, { 0.15, 0.3, CHAR, 1 }, Hold = 6, Back = 3, Steps = 5 },
	Glow = { Rank = 2, { 0, 0.98, EMBER, 0.9 }, { 0.8, 0.96, EMBER, 0.6 }, { 1.8, 0.95, EMBER, 0.35 }, { 3, 0.95, BROWN, 0.35 }, Hold = 3, Back = 2, Steps = 3 },
	Burnt = { Rank = 6, { 0, 0.85, EMBER, 0.85 }, { 0.3, 0.5, EMBER, 0.4 }, { 0.55, 0.32, CHAR, 0.85 }, { 1.1, 0.24, CHAR, 1 }, Hold = 45, Back = 22, Steps = 7 },
}
Touch.SCRIPTS = SCRIPTS

local LEVELS = { -- Most = blades and patches under a script at once, Writes = steps written per frame, Fine = patches split, Bits = share of clippings,
	-- Marks = scorched spots of soil kept at once
	[0] = { Most = 90, Marks = 4, Writes = 16, Fine = false, Bits = 0 },
	{ Most = 180, Marks = 8, Writes = 24, Fine = false, Bits = 0.5 },
	{ Most = 360, Marks = 14, Writes = 36, Fine = true, Bits = 1 },
	{ Most = 640, Marks = 20, Writes = 48, Fine = true, Bits = 1 },
}

local D -- what GrassSystem lends: see Touch.start
local level = LEVELS[2]
local jobs = {} -- touches still spreading: { touch, list, at }
local running, cursor = {}, 0 -- things under a script
local lows = {} -- warnings: { touch, list }
local holds = {} -- presses that last: { touch, list, nextAt }
local stopListening = nil

local function show(o)
	if o.pos then D.blade(o) else D.rings.apply(o) end
end

local function begin(o, name, now)
	local script = SCRIPTS[name]
	local old = o.script
	if old and SCRIPTS[old].Rank > script.Rank then return end
	if old == name and now - o.sAt < 1.5 then return end -- a fire that widens does not light the same blade twice
	if not old then
		if #running >= level.Most then
			-- a nick is not worth ending something for, and what only just began is left alone
			if script.Rank <= 2 or now - running[1].sAt < 2 then return end
			local first = table.remove(running, 1)
			first.script, first.tH, first.tC, first.busy = nil, nil, nil, first.tW and true or nil
			show(first)
			if not first.pos and not first.tW then D.rings.settle(first) end
		end
		table.insert(running, o)
	end
	o.script, o.busy, o.sAt, o.sStep = name, true, now, 1
	if script.Rank >= 5 and o.pos then D.dropFlower(o) end
end

-- Does the step that is due. Returns "wrote" when it did, "done" when the thing has recovered.
local function advance(o, now)
	local s = SCRIPTS[o.script]
	local t = now - o.sAt
	local i = o.sStep
	local step = s[i]
	if step then
		if t < step[1] then return nil end
		o.tH = if step[2] ~= 1 then step[2] else nil
		o.tC = if step[3] then o.color:Lerp(step[3], step[4]) else nil
		o.sStep = i + 1
		show(o)
		return "wrote"
	end
	local last = s[#s]
	local k = i - #s -- 1 .. Steps
	-- neighbours do not all recover in the same frame
	local late = ((o.phase or o.turn or 0) * 7.919 % 1) * math.min(4, s.Back * 0.4)
	if t < last[1] + s.Hold + late + s.Back * (k - 1) / s.Steps then return nil end
	if k >= s.Steps then
		o.script, o.tH, o.tC, o.busy = nil, nil, nil, o.tW and true or nil
		show(o)
		if not o.pos and not o.tW then D.rings.settle(o) end
		return "done"
	end
	local u = k / s.Steps
	o.tH = last[2] + (1 - last[2]) * u
	-- young grass comes up green long before it is tall
	o.tC = if last[3] then o.color:Lerp(last[3], last[4] * (1 - u) ^ 2) else nil
	o.sStep = i + 1
	show(o)
	return "wrote"
end

---------------------------------------------------------------------------
-- What a touch does
---------------------------------------------------------------------------
local function gather(touch, size, fine)
	local list = {}
	local x, z, r = touch.position.X, touch.position.Z, size + 1
	if touch.direction then
		x += touch.direction.X * touch.length / 2
		z += touch.direction.Z * touch.length / 2
		r = touch.length / 2 + math.max(size, touch.spread) + 1
	end
	local function add(o, ox, oz)
		local f = WorldTouch.field(touch, ox, oz)
		if f <= size then table.insert(list, { o = o, f = f }) end
	end
	D.each(Vector3.new(x, touch.position.Y, z), r, function(b) add(b, b.pos.X, b.pos.Z) end)
	for _, p in D.rings.near(x, z, r, fine and level.Fine) do
		if math.abs(p.y - touch.position.Y) < 8 then add(p, p.x, p.z) end
	end
	return list
end
local byField = function(a, b) return a.f < b.f end

-- Runs script `name` through everything within the touch as it spreads. share = how many of them (1 = all).
local function spread(touch, name, size, share, fine)
	local list = gather(touch, size, fine)
	if share < 1 then
		for i = #list, 1, -1 do
			local o = list[i].o
			-- light touches leave the still patches alone: a whole patch is no "few blades"
			if not o.pos or (o.phase * 31.7) % 1 > share then
				list[i] = list[#list]
				list[#list] = nil
			end
		end
	end
	table.sort(list, byField)
	table.insert(jobs, { touch = touch, name = name, list = list, at = 1 })
	return list
end

local function lay(touch, o, amount)
	-- presses a blade over: away from the middle, or along the line
	if not o.pos then return end
	local dx, dz
	if touch.direction then
		dx, dz = touch.direction.X, touch.direction.Z
	else
		dx, dz = o.pos.X - touch.position.X, o.pos.Z - touch.position.Z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < 0.05 then dx, dz = 1, 0 else dx, dz = dx / d, dz / d end
	end
	o.pushX, o.pushZ = dx, dz
	if o.flat < amount then o.flat = amount end
end

-- Bends the grass along a line, or in a ring when the touch has no line.
local function sweepOr(touch, strength, seconds)
	if touch.direction then
		D.sweep(touch.position, touch.direction, touch.length, math.max(touch.size, touch.spread) * 2, strength, seconds)
	else
		D.impulse(touch.position, touch.size + 1, strength, seconds)
	end
end

local function clippings(list, count)
	count = math.floor(count * level.Bits + 0.5)
	for _, e in list do
		if count <= 0 then return end
		if e.o.pos and D.clip(e.o) then count -= 1 end
	end
end

local ON = {}

function ON.Cut(t, power, widened)
	if power then
		sweepOr(t, 0.9, 0.6)
		clippings(spread(t, "Mown", t.size, 1, true), 14)
	else
		sweepOr(t, 0.3 + 0.35 * t.strength, 0.5)
		local list = spread(t, "Nick", t.size, 0.2, false)
		while #list > 4 do table.remove(list) end
		clippings(list, 4)
	end
end

function ON.Burn(t, power, widened)
	if power then
		spread(t, "Burnt", t.size, 1, true)
	else
		spread(t, "Singe", t.size, 0.35, false)
		if not widened then D.impulse(t.position, t.size + 1.5, 0.22, 0.4) end
	end
end

-- The mark of a strong bolt: a black star with uneven rays, a few blades still glowing at its rim.
-- Its rays reach a little less than twice the bolt's size.
local function star(t)
	local reach = math.max(t.size * 2, 4)
	local wide = table.clone(t)
	wide.size, wide.steps = reach, { { from = 0, to = reach, t0 = t.t0, seconds = 0.1 } }
	local turn = (t.position.X * 0.37 + t.position.Z * 0.61) % math.pi -- no two stars lie the same way
	local black, rim = {}, {}
	for _, e in gather(wide, reach, true) do
		local o = e.o
		local dx, dz = (o.pos and o.pos.X or o.x) - t.position.X, (o.pos and o.pos.Z or o.z) - t.position.Z
		local a = math.atan2(dz, dx) + turn
		local ray = math.abs(math.cos(a * 3.5 + 0.35 * math.sin(a * 2))) ^ 5 * (0.8 + 0.2 * math.sin(a * 2 + turn * 5))
		local out = math.sqrt(dx * dx + dz * dz) - reach * (0.27 + 0.6 * ray)
		if out < 0 then
			table.insert(black, e)
		elseif out < 1.3 and o.pos and #rim < 6 and (o.phase * 31.7) % 1 < 0.25 then
			table.insert(rim, e)
		end
	end
	table.sort(black, byField)
	table.insert(jobs, { touch = wide, name = "Star", list = black, at = 1 })
	table.insert(jobs, { touch = wide, name = "Glow", list = rim, at = 1 })
end

function ON.Bolt(t, power)
	if power then
		D.impulse(t.position, t.size * 2, 0.95, 0.55)
		star(t)
	else
		D.impulse(t.position, 4, 0.4, 0.4)
		local spot = table.clone(t)
		spot.size, spot.steps = 1.15, { { from = 0, to = 1.15, t0 = t.t0, seconds = 0.05 } }
		spread(spot, "Spot", 1.15, 1, true)
	end
end

local function pressAll(t, size, name, amount)
	for _, e in spread(t, name, size, 1, false) do e.lay = amount end
end

function ON.Water(t, power)
	sweepOr(t, if power then 1 else 0.3 + 0.3 * t.strength, t.seconds + 0.4)
	if power then
		-- soaked and laid flat in the middle, only here and there at the rim, so the edge fades out unevenly
		local rim = {}
		local list = gather(t, t.size, false)
		for i = #list, 1, -1 do
			local e = list[i]
			local o = e.o
			local dry = math.clamp((e.f / t.size - 0.45) / 0.55, 0, 1)
			if ((o.phase or o.turn or 0) * 31.7) % 1 < dry then
				table.insert(rim, e)
				list[i] = list[#list]
				list[#list] = nil
			else
				e.lay = 0.9 - 0.5 * dry
			end
		end
		table.sort(list, byField)
		table.sort(rim, byField)
		table.insert(jobs, { touch = t, name = "Wet", list = list, at = 1 })
		table.insert(jobs, { touch = t, name = "Damp", list = rim, at = 1 })
	else
		spread(t, "Damp", t.size, 0.4, false)
	end
end

function ON.Blast(t, power)
	D.impulse(t.position, t.size, if power then 1 else 0.25 + 0.35 * t.strength, t.seconds)
	if power then
		local core = table.clone(t)
		core.size = t.size * 0.4
		core.steps = { { from = 0, to = core.size, t0 = t.t0, seconds = t.seconds * 0.4 } }
		pressAll(core, core.size, "Flat", 1)
	end
end

function ON.Wind(t, power)
	sweepOr(t, if power then 1 else 0.25 + 0.4 * t.strength, t.seconds + 0.2)
	if power then
		for _, e in gather(t, t.size, false) do lay(t, e.o, 0.55) end
	end
end

function ON.Press(t, power, widened)
	if not power then
		if not widened then D.impulse(t.position, t.size + 1, 0.4, 0.5) end
		return
	end
	if widened then return end -- it is already held; its time was prolonged
	local list = gather(t, t.size, false)
	for _, e in list do
		local o = e.o
		o.hold = (o.hold or 0) + 1
		lay(t, o, 1)
		if not o.pos then
			o.tW, o.busy = 0.5, true
			show(o)
		end
	end
	table.insert(holds, { touch = t, list = list, nextAt = 0 })
end

function ON.Frost(t, power) spread(t, if power then "Frozen" else "Chill", t.size, if power then 1 else 0.4, power) end
function ON.Wither(t, power) spread(t, if power then "Withered" else "Singe", t.size, if power then 1 else 0.25, power) end
function ON.Charge(t) spread(t, "Stand", t.size, 1, false) end

function ON.Bless(t)
	D.bloom(t.position, t.size, 8)
	-- what was burnt, cut or withered here grows back at once
	local now = os.clock()
	for _, e in gather(t, t.size, false) do
		local o = e.o
		local s = o.script and SCRIPTS[o.script]
		if s and o.sStep > #s then o.sAt = math.min(o.sAt, now - s[#s][1] - s.Hold - s.Back * 0.7) end
	end
end

function ON.Warn(t, _, widened)
	if widened then return end
	local list = gather(t, t.size, false)
	for _, e in list do
		local o = e.o
		o.tW, o.busy = 0.28, true
		show(o)
	end
	table.insert(lows, { touch = t, list = list })
end

---------------------------------------------------------------------------
-- Scorched soil: a few flat dark discs under a strong fire or bolt, so its middle is solid black and not only specks
---------------------------------------------------------------------------
local marks = {} -- oldest first: { parts, sizes, t0, untilT, back, step, x, z }
local SOOT = Color3.fromRGB(24, 21, 19)
local DISCS = { { 0, 0, 1 }, { 0.62, 0.3, 0.7 }, { -0.42, 0.58, 0.62 }, { 0.05, -0.66, 0.66 } } -- offsets and sizes in shares of the radius

local function endMark(i)
	for _, p in marks[i].parts do p:Destroy() end
	table.remove(marks, i)
end

local function scorch(x, y, z, r, t0, hold, back)
	if not D.ground then return end
	local mid, _, color = D.ground(x, z, y + 3, 8)
	if not mid then return end
	local o = r * 0.7
	local a, b, c, d = D.ground(x - o, z, y + 4, 10), D.ground(x + o, z, y + 4, 10), D.ground(x, z - o, y + 4, 10), D.ground(x, z + o, y + 4, 10)
	local gx = if a and b then (b.Y - a.Y) / (2 * o) else 0
	local gz = if c and d then (d.Y - c.Y) / (2 * o) else 0
	local up = Vector3.new(-gx, 1, -gz).Unit
	local plane = CFrame.fromMatrix(mid, up, Vector3.zAxis:Cross(up).Unit) -- a cylinder stands along its X
	local turn = (x * 0.37 + z * 0.61) % 6.283
	-- a fire that widens grows its own mark, it does not lay a second one over it
	local from = {}
	for i = #marks, 1, -1 do
		local m = marks[i]
		if (m.x - x) ^ 2 + (m.z - z) ^ 2 < 1 then
			if m.sizes[1] >= r * 1.5 and m.step <= 5 then
				m.untilT = math.max(m.untilT, t0 + hold)
				return
			end
			if m.step > 0 then
				t0 = os.clock()
				for k, p in m.parts do from[k] = p.Size.Y end
			end
			endMark(i)
		end
	end
	local mark = { from = from, parts = {}, sizes = {}, t0 = t0, untilT = t0 + hold, back = back, step = 0, x = x, z = z, color = color or SOOT }
	for i, disc in DISCS do
		local p = Instance.new("Part")
		p.Name = "Scorch"
		p.Shape = Enum.PartType.Cylinder
		p.Material, p.Color = Enum.Material.Plaster, SOOT
		p.Anchored, p.Massless, p.Locked = true, true, true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Size = Vector3.new(0.12, 0.05, 0.05)
		p.CFrame = plane * CFrame.Angles(turn, 0, 0) * CFrame.new(0.012 * i, disc[1] * r, disc[2] * r)
		mark.parts[i], mark.sizes[i] = p, disc[3] * r * 1.5
	end
	table.insert(marks, mark)
	if #marks > level.Marks then endMark(1) end
end

local function stepMarks(now)
	for i = #marks, 1, -1 do
		local m = marks[i]
		if now < m.t0 then continue end
		if m.step < 5 then -- it spreads with the fire, in five steps
			local want = math.min(5, math.floor((now - m.t0) / 0.09) + 1)
			if want > m.step then
				m.step = want
				for k, p in m.parts do
					local d0 = m.from[k] or 0
					local d = d0 + (m.sizes[k] - d0) * (want / 5) ^ 0.6
					p.Size = Vector3.new(0.12, d, d)
					if not p.Parent then p.Parent = D.folder end
				end
			end
		elseif now > m.untilT then -- the soil takes its own colour back, then the discs go
			local want = 6 + math.floor((now - m.untilT) / m.back * 6)
			if want > 11 then
				endMark(i)
			elseif want > m.step then
				m.step = want
				for _, p in m.parts do p.Color = SOOT:Lerp(m.color, (want - 5) / 6) end
			end
		end
	end
end

local function onTouch(t, widened)
	if not D then return end
	local power = t.strength >= WorldTouch.POWER
	local fn = ON[t.kind]
	if fn then fn(t, power, widened) end
	if power and t.kind == "Burn" then
		local at, r, dir = t.position, t.size * 0.6, t.direction
		local n = if dir and not widened then math.clamp(math.ceil(t.length / math.max(r * 1.6, 1)), 1, 4) else 1
		for i = 1, n do
			local s = if dir then t.length * (i - 0.5) / n else 0
			scorch(at.X + (if dir then dir.X * s else 0), at.Y, at.Z + (if dir then dir.Z * s else 0), r, t.t0 + 0.35 + 0.1 * (i - 1), 45, 22)
		end
	elseif power and t.kind == "Bolt" then
		scorch(t.position.X, t.position.Y, t.position.Z, math.max(t.size * 0.42, 1), t.t0 + 0.05, 7, 4)
	elseif t.kind == "Bless" then
		for _, m in marks do
			if (m.x - t.position.X) ^ 2 + (m.z - t.position.Z) ^ 2 < t.size * t.size then m.untilT = math.min(m.untilT, os.clock()) end
		end
	end
end

---------------------------------------------------------------------------
-- Each frame
---------------------------------------------------------------------------
local function release(o)
	o.tW = nil
	if not o.script then o.busy = nil end
	show(o)
	if not o.pos and not o.script then D.rings.settle(o) end
end

function Touch.step(now)
	if not D then return end
	local busy = #jobs + #running + #lows + #holds > 0
	for i = #jobs, 1, -1 do
		local job = jobs[i]
		local far = WorldTouch.reach(job.touch, now)
		local list = job.list
		while job.at <= #list and list[job.at].f <= far + 1e-3 do
			local e = list[job.at]
			begin(e.o, job.name, now)
			if e.lay then lay(job.touch, e.o, e.lay) end
			job.at += 1
		end
		if job.at > #list or now > job.touch.untilT + 1 then table.remove(jobs, i) end
	end
	local writes = level.Writes
	for _ = 1, #running do
		if writes <= 0 then break end
		cursor = cursor % #running + 1
		local o = running[cursor]
		local did = advance(o, now)
		if did then writes -= 1 end
		if did == "done" then
			table.remove(running, cursor)
			cursor -= 1
			if #running == 0 then break end
		end
	end
	for i = #lows, 1, -1 do
		local low = lows[i]
		if now >= low.touch.untilT then
			for _, e in low.list do release(e.o) end
			table.remove(lows, i)
		end
	end
	for i = #holds, 1, -1 do
		local h = holds[i]
		if now >= h.touch.untilT then
			for _, e in h.list do
				local o = e.o
				o.hold = o.hold - 1
				if o.hold <= 0 then
					o.hold = nil
					if not o.pos then release(o) end
				end
			end
			table.remove(holds, i)
		elseif now >= h.nextAt then
			h.nextAt = now + 0.5
			for _, e in h.list do lay(h.touch, e.o, 1) end
		end
	end
	if busy then D.flush() end
	if #marks > 0 then stepMarks(now) end
end

-- A cut asked for through Grass.cut.
function Touch.mow(position, radius)
	WorldTouch.send("Cut", position, { Size = radius, Strength = 1 })
end

-- A horse passes: the low cover under it goes down for a while, a step every few studs.
local trod = setmetatable({}, { __mode = "k" }) -- [root] = where it last did
function Touch.tread(root, x, y, z)
	if not D then return end
	local last = trod[root]
	if last and (x - last.X) ^ 2 + (z - last.Z) ^ 2 < 6 then return end
	trod[root] = Vector3.new(x, y, z)
	local now = os.clock()
	for _, p in D.rings.near(x, z, 1.4, level.Fine) do
		if not p.plant then begin(p, "Trod", now) end
	end
end

-- deps: each(position, radius, fn(blade)), blade(b) shows a blade as its touch says, dropFlower(b), clip(b) -> bool,
-- impulse, bloom, sweep (GrassSystem's own), rings (GrassRings), flush() moves what was shown
function Touch.start(deps)
	D = deps
	if not stopListening then stopListening = WorldTouch.listen(onTouch) end
end

function Touch.setLevel(n)
	level = LEVELS[n] or LEVELS[2]
	WorldTouch.setQuality(({ [0] = "Lowest", "Low", "Medium", "High" })[n] or "Medium")
end

-- Everything is forgotten (the grass was regrown: other blades stand there now).
function Touch.reset()
	table.clear(jobs)
	table.clear(running)
	table.clear(lows)
	table.clear(holds)
	for i = #marks, 1, -1 do endMark(i) end
	cursor = 0
end

function Touch.stop()
	if stopListening then stopListening() end
	stopListening, D = nil, nil
	Touch.reset()
end

function Touch.stats()
	return { spreading = #jobs, scripts = #running, warnings = #lows, holds = #holds, marks = #marks }
end

return Touch
