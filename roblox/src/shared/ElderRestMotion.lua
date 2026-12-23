--!strict
-- Purpose: the resting Elder Mind: it breathes through all its bodies, light climbs its feelers in double beats; frightened, it shells up, swells from within, and breaks open.
-- Dependencies: MotionMath, BoneRig, ElderShelling (the model's closing steps).
-- Public: new(parts) -> state; update(state, dt, input) -> pose (bone -> Transform); state.shine, state.beads, state.puffs, state.empty; ShellSeconds, BurstSeconds, HatchSeconds.
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any
local RIG = require(script.Parent:WaitForChild("BoneRig")) :: any
local STEPS = require(script.Parent:WaitForChild("ElderShelling")) :: { [string]: { { number } } }

export type Input = {
	shelling: number?, -- seconds since it began to shell up; it stays shut
	hatch: number?, -- seconds since it began to break out
}

local ElderRestMotion = {}

local CFG = {
	Floor = -14,
	Breath = 9, Later = 0.045, -- seconds; the wave of a breath, in turns a stud
	Heave = 1.8, Lift = 3.2, Swing = 1.1, Tilt = 9, Plates = 0.4, -- studs the whole hill, and each body in it, rises; studs outward; degrees; how far the plates at the rim lift, of their first step
	Turn = { Every = 5, Tilt = 22, Lift = 2.6 }, -- now and then one of them turns over in its sleep
	Sway = 3.6, SwayTime = 6.5, -- studs a feeler sways in the middle, seconds
	Beat = 5.2, Second = 0.55, Climb = 1.7, -- seconds between two double beats; the second one after the first; seconds up a feeler
	-- shelling up. { seconds, how far along the model's steps }: a jerk as the feelers let go of the rock, they are pulled in, the plates grind up in three heaves, and it falls shut
	Shell = { { 0, 0 }, { 1.5, 0 }, { 2.0, 0.1 }, { 4.6, 0.5 }, { 5.3, 0.52 }, { 6.1, 0.62 }, { 6.6, 0.63 }, { 7.4, 0.72 }, { 7.9, 0.73 }, { 8.6, 0.8 }, { 9.1, 0.81 }, { 9.45, 1 } },
	Strain = 1.5, Shut = 9.42, Dust = 1.6,
	-- breaking out: three blows from within, each stronger, then it bursts
	Seam = 0.92, Blows = { { 1.2, 0.04 }, { 2.7, 0.08 }, { 4.0, 0.14 } }, Blow = { 0.1, 0.75 },
	Burst = 5.2, Open = 0.6, Bursts = 0.7, Past = 0.05, -- seconds; the step at which the shell stays behind; seconds it takes; how far it swings past. Seam: the step at which the edges just touch
}
ElderRestMotion.ShellSeconds = 10
ElderRestMotion.BurstSeconds = CFG.Burst
ElderRestMotion.HatchSeconds = CFG.Burst + 1.5

local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local LETTERS = { "A", "B", "C", "D", "E" }

-- Where a bone is at u = 0 to 1 of the closing, one flow through all steps.
local function step(name: string, u: number): CFrame
	local list = STEPS[name]
	local x = math.clamp(u, 0, 1) * 10
	local n = math.floor(x)
	if n + 1 >= #list then
		local e = list[#list]
		return CFrame.new(e[1] / 1000, e[2] / 1000, e[3] / 1000, e[4], e[5], e[6], e[7])
	end
	local a, b, c, d = list[math.max(n, 1)], list[n + 1], list[n + 2], list[math.min(n + 3, #list)]
	local w = x - n
	local function at(k: number): number
		local p, q = (c[k] - a[k]) / 2, (d[k] - b[k]) / 2
		return b[k] + w * (p + w * (3 * (c[k] - b[k]) - 2 * p - q + w * (2 * (b[k] - c[k]) + p + q)))
	end
	return CFrame.new(at(1) / 1000, at(2) / 1000, at(3) / 1000, at(4), at(5), at(6), at(7))
end

-- How far the edge of the right half, `z` from the middle, has gone from where it was shut.
local function held(z: number, u: number): CFrame
	local ring = math.clamp((z + 22) / 9.14 + 1, 1, 6)
	local n = math.min(math.floor(ring), 5)
	local function gone(k: number): CFrame local name = "PlateRight" .. k .. "C" return step(name, u) * step(name, 1):Inverse() end
	return gone(n):Lerp(gone(n + 1), ring - n)
end

local function put(state: any, name: string, at: CFrame) -- from the root, not from its parent
	local up = state.world[state.parts[name].parent]
	state.world[name] = at
	state.pose[name] = (up * state.seated[name]):ToObjectSpace(at)
end

function ElderRestMotion.new(parts: any): any
	local state: any = RIG.new(parts)
	state.t, state.shine, state.empty = 0, 0, false
	state.beads, state.puffs = {}, {}
	state.bodies, state.rims, state.plates, state.ridge, state.feelers = {}, {}, {}, {}, {}
	for name, part in parts do
		local n = tonumber(string.match(name, "%d+")) or 0
		local one = { name = name, n = n, at = part.pivot, late = CFG.Later * (part.pivot.X * 0.8 + part.pivot.Z) }
		if string.match(name, "^Body") then table.insert(state.bodies, one)
		elseif string.match(name, "^Rim") then table.insert(state.rims, one)
		elseif string.match(name, "^Plate") then table.insert(state.plates, one)
		elseif string.match(name, "^Ridge") then table.insert(state.ridge, one)
		elseif string.match(name, "^Foot") then
			-- the body it grows from
			local near, on = math.huge, ""
			for other, p in parts do
				local far = (p.pivot - part.pivot).Magnitude
				if string.match(other, "^Body") and far < near then near, on = far, other end
			end
			local line, ways = {}, {}
			for i, letter in LETTERS do line[i] = parts["Feeler" .. n .. letter].pivot end
			line[6] = parts["Pad" .. n].pivot
			for i = 1, 6 do ways[i] = (line[math.min(i + 1, 6)] - line[math.max(i - 1, 1)]).Unit end
			state.feelers[n] = { foot = name, on = on, line = line, ways = ways, points = table.clone(line), n = n }
		end
	end
	for _, list in { state.bodies, state.rims, state.plates, state.ridge } do table.sort(list, function(a, b) return a.name < b.name end) end
	return state
end

local function along(keys: { { number } }, t: number): number -- eased between two keys
	for i = #keys - 1, 1, -1 do
		if t >= keys[i][1] then return keys[i][2] + (keys[i + 1][2] - keys[i][2]) * MM.between(t, keys[i][1], keys[i + 1][1]) end
	end
	return keys[1][2]
end

function ElderRestMotion.update(state: any, dt: number, input: Input): { [string]: CFrame }
	state.t += dt
	local t, parts = state.t, state.parts
	local shelling, hatch = input.shelling or (if input.hatch then 60 else 0), input.hatch or 0
	local strain = MM.swell(shelling, 0, CFG.Strain * 0.8, CFG.Strain, CFG.Strain + 0.4)
	local life = 1 - MM.between(shelling, 0.1, CFG.Strain * 0.8)
	local u = along(CFG.Shell, math.min(shelling, 9.45))
	local open = 0
	local beads, puffs = state.beads, state.puffs
	table.clear(beads)
	table.clear(puffs)

	-- breaking out
	local inside = 0 -- the light within, seen through the cracks
	if hatch > 0 then
		local blow = 0
		for _, one in CFG.Blows do
			local ago = hatch - one[1]
			blow += one[2] * MM.pulse(ago, CFG.Blow[1], CFG.Blow[2])
			inside += MM.pulse(ago, 0.12, 1)
		end
		open = MM.between(hatch, CFG.Burst - 0.12, CFG.Burst + CFG.Bursts)
		local past = CFG.Past * MM.pulse(hatch - CFG.Burst - CFG.Bursts * 0.55, 0.25, 0.8)
		u = 1 - (1 - CFG.Seam) * MM.between(hatch, 0, 0.6) - blow * (1 - open) - (CFG.Seam - CFG.Open) * open - past
		inside += 1.4 * MM.swell(hatch, CFG.Burst - 0.5, CFG.Burst, CFG.Burst + 0.2, CFG.Burst + 1.4)
	end
	state.empty = shelling > CFG.Shut + 0.2 -- what was soft is gone from under the shell

	-- the hill, and every body in it, a wave across all of them
	local breath = 2 * pi * t / CFG.Breath
	local shiver = 0.25 * strain * sin(t * 2 * pi * 9)
	RIG.place(state, "Root", CFrame.new())
	local hill = step("Hill", u) * CFrame.new(shiver, CFG.Heave * life * sin(breath) - 0.8 * strain, 0)
	if state.empty then hill = CFrame.new(0, -80, 0) end
	put(state, "Hill", hill)
	for _, b in state.bodies do
		local wave = sin(breath - 2 * pi * b.late)
		local turn = t / CFG.Turn.Every + MM.chance(b.n) * 7
		local go = if MM.chance(math.floor(turn) * 3 + b.n * 5) < 0.2 then MM.swell(turn % 1, 0.1, 0.42, 0.5, 0.95) else 0
		local out = Vector3.new(b.at.X, 0, b.at.Z).Unit
		local about = out:Cross(Vector3.yAxis)
		local at = step(b.name, u) * CFrame.new(out * (CFG.Swing * life * wave - 1.2 * strain) + Vector3.new(shiver, life * (CFG.Lift * wave + CFG.Turn.Lift * go) - 0.6 * strain, 0))
			* CFrame.fromAxisAngle(about, rad(life * (CFG.Tilt * cos(breath - 2 * pi * b.late) + CFG.Turn.Tilt * go * (if b.n % 2 == 0 then 1 else -1))))
		put(state, b.name, if state.empty then CFrame.new(b.at.X, -90, b.at.Z) else at)
	end
	for _, r in state.rims do
		local out = Vector3.new(r.at.X, 0, r.at.Z).Unit
		local at = step(r.name, u) * CFrame.new(out * (0.7 * life * sin(breath - 2 * pi * r.late - 0.6) - 1.2 * strain))
		put(state, r.name, if state.empty then CFrame.new(r.at.X, -90, r.at.Z) else at)
	end

	-- the shell: folded round the rim it lifts a little with each breath; every plate turns about its own joint
	for _, side in { "ShellLeft", "ShellRight" } do put(state, side, step(side, u)) end
	for _, p in state.plates do
		local at = step(p.name, u)
		if life > 0 then
			local lift = CFG.Plates * life * (0.5 + 0.5 * sin(breath - 2 * pi * p.late - 1))
			at = CFrame.new(at.Position) * at.Rotation:Lerp(step(p.name, 0.6).Rotation, lift)
		end
		put(state, p.name, at)
	end
	-- the ridge; as the shell breaks open it stays on the right half
	local flown = hatch - CFG.Burst
	for _, r in state.ridge do
		local at = step(r.name, if hatch > 0 then 1 else u)
		if life > 0 then at *= CFrame.new(0, life * CFG.Heave * sin(breath - 2 * pi * r.late), 0) end
		if hatch > 0 then at = held(at.Position.Z, u) * at end
		put(state, r.name, at)
	end

	-- the feelers: the pads hold on to the rock, the feet go with the bodies under them, and what is between sways
	local beat = t % CFG.Beat
	local bright = 0.25 + 0.75 * (MM.pulse(beat, 0.25, 0.9) + MM.pulse(beat - CFG.Second, 0.25, 1.4))
	state.shine = life * bright + 1.6 * MM.swell(shelling, 0.05, 0.5, 0.8, CFG.Strain)
	for _, f in state.feelers do
		local on = RIG.carry(state, f.on)
		put(state, f.foot, if life > 0 then step(f.foot, u):Lerp(on * CFrame.new(f.line[1]), life) else (if state.empty then CFrame.new(0, -85, 0) else step(f.foot, u)))
		if state.empty then
			for _, letter in LETTERS do RIG.place(state, "Feeler" .. f.n .. letter, RIG.Stay) end
			put(state, "Pad" .. f.n, CFrame.new(0, -85, 0))
		elseif u > 0 then
			for _, letter in LETTERS do local name = "Feeler" .. f.n .. letter put(state, name, step(name, u)) end
			put(state, "Pad" .. f.n, step("Pad" .. f.n, u))
		else
			local moved = on * f.line[1] - f.line[1]
			local phase = 2 * pi * t / (CFG.SwayTime + 0.7 * MM.chance(f.n)) + f.n * 1.9
			for i = 1, 6 do
				local s = (f.line[i].Y - f.line[1].Y) / (f.line[6].Y - f.line[1].Y)
				local bow = CFG.Sway * life * sin(pi * s)
				f.points[i] = f.line[i] + moved * (1 - s) + Vector3.new(bow * sin(phase - s), 0, bow * cos(0.8 * phase - s)) - (f.line[i] - f.line[1]:Lerp(f.line[6], s)) * 0.8 * strain
			end
			for i, letter in LETTERS do
				local way = (f.points[i + 1] - f.points[math.max(i - 1, 1)]).Unit
				put(state, "Feeler" .. f.n .. letter, MM.align(f.ways[i], way) + f.points[i])
			end
			put(state, "Pad" .. f.n, CFrame.new(f.line[6]))
			for k = 0, 1 do -- light climbs them: twice, close together
				local up = (beat - k * CFG.Second - 0.25 * MM.chance(f.n + 3)) / CFG.Climb
				if up > 0 and up < 1 and life > 0 then
					local x = 1 + up * 5
					local i = math.min(math.floor(x), 5)
					table.insert(beads, { f.points[i]:Lerp(f.points[i + 1], x - i), 1.5, 0.8 * life * MM.swell(up, 0, 0.15, 0.75, 1) })
				end
			end
		end
	end

	if inside > 0 then
		for k = -1, 1 do table.insert(beads, { Vector3.new(0, 0, 13 * k), 9, 0.8 * math.min(inside, 1.5) }) end
	end
	-- dust: as it falls shut, at every blow, and as it bursts
	local function dust(ago: number, much: number)
		if ago <= 0 or ago >= CFG.Dust then return end
		local s = ago / CFG.Dust
		for k = 1, 16 do
			local a = k * pi / 8 + 0.2
			table.insert(puffs, { Vector3.new((31 + 6 * math.sqrt(s)) * cos(a), CFG.Floor + 0.8 + 2.5 * s, (29 + 6 * math.sqrt(s)) * sin(a)), much * (1.5 + 3.5 * math.sqrt(s)), 0.45 * (1 - s) * math.min(1, ago * 15) })
		end
	end
	if hatch > 0 then
		for _, one in CFG.Blows do dust(hatch - one[1], one[2] * 6) end
		dust(flown, 1.6)
	else
		dust(shelling - CFG.Shut, 1.1)
	end
	return state.pose
end

return ElderRestMotion
