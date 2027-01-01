-- Elysium: Amaria installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[AmariaInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.CreatureClips', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: plays baked movements on creatures with a body of their own: reads the packed clips, gives every bone's Transform at a moment, eases from one movement into the next.
-- Dependencies: none (maths only).
-- Public: open(names, packed) -> Book; book:frames(clip) -> number; book:sample(clip, frame, into, only?) (into[bone] = CFrame);
--   path(points, frame) -> forward, left, yaw; place(points, frame, fit?) -> CFrame; fit(...), fitted(...) -> Fit (a clip's way bent to somewhere else); mix(): Mix, Mix.start(mix, pose, seconds), Mix.apply(mix, pose, dt).
--
-- A packed clip is base64 text of: u16 pictures, u16 bones; for each bone u16 number (into `names`, from 0), u16 turns, u16 shifts; then the kept pictures:
-- a turn = u16 picture (top bit: w is below 0) and x, y, z of its quaternion as i16 / 32767; a shift = u16 picture and x, y, z in i16 / 256 studs.
-- Between two kept pictures a bone moves in a straight line; tools/drake/key.py kept as many as that needs. 60 pictures a second.
local CreatureClips = {}

type Track = { name: string, turnAt: { number }, turns: { CFrame }, shiftAt: { number }, shifts: { Vector3 }, i: number, j: number }
type Clip = { frames: number, tracks: { Track } }
export type Book = {
	names: { string }, packed: { [string]: { string } }, open: { [string]: Clip },
	frames: (self: Book, id: string) -> number,
	sample: (self: Book, id: string, frame: number, into: { [string]: CFrame }, only: { [string]: any }?) -> (),
}

local VALUE = table.create(256, 0)
for i = 1, 64 do
	VALUE[string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i)] = i - 1
end

local function unbase(list: { string }): buffer
	local text = table.concat(list)
	local size = #text
	local out = buffer.create(size // 4 * 3)
	local at = 0
	for i = 1, size, 4 do
		local a, b, c, d = string.byte(text, i, i + 3)
		local v = VALUE[a] * 262144 + VALUE[b] * 4096 + (VALUE[c] or 0) * 64 + (VALUE[d] or 0) -- "=" counts as 0: the reader stops before it
		buffer.writeu8(out, at, v // 65536)
		buffer.writeu8(out, at + 1, v // 256 % 256)
		buffer.writeu8(out, at + 2, v % 256)
		at += 3
	end
	return out
end

local function read(names: { string }, list: { string }): Clip
	local b = unbase(list)
	local at = 4
	local clip: Clip = { frames = buffer.readu16(b, 0) - 1, tracks = {} }
	for _ = 1, buffer.readu16(b, 2) do
		local turns, shifts = buffer.readu16(b, at + 2), buffer.readu16(b, at + 4)
		local track: Track = {
			name = names[buffer.readu16(b, at) + 1], i = 1, j = 1,
			turnAt = table.create(turns), turns = table.create(turns), shiftAt = table.create(shifts), shifts = table.create(shifts),
		}
		at += 6
		for k = 1, turns do
			local f = buffer.readu16(b, at)
			local x, y, z = buffer.readi16(b, at + 2) / 32767, buffer.readi16(b, at + 4) / 32767, buffer.readi16(b, at + 6) / 32767
			local w = math.sqrt(math.max(0, 1 - x * x - y * y - z * z))
			track.turnAt[k] = f % 32768
			track.turns[k] = CFrame.new(0, 0, 0, x, y, z, if f >= 32768 then -w else w)
			at += 8
		end
		for k = 1, shifts do
			track.shiftAt[k] = buffer.readu16(b, at)
			track.shifts[k] = Vector3.new(buffer.readi16(b, at + 2), buffer.readi16(b, at + 4), buffer.readi16(b, at + 6)) / 256
			at += 8
		end
		table.insert(clip.tracks, track)
	end
	return clip
end

-- The kept picture at or before `frame`, looked for from where the last one was found.
local function find(list: { number }, frame: number, i: number): number
	local n = #list
	if list[i] > frame then i = 1 end
	while i < n and list[i + 1] <= frame do i += 1 end
	return i
end

local Book = {}
Book.__index = Book

local function clipOf(self: any, id: string): Clip
	local clip = self.open[id]
	if not clip then
		clip = read(self.names, assert(self.packed[id], "no clip " .. id))
		self.open[id] = clip
	end
	return clip
end

function Book.frames(self: any, id: string): number
	return clipOf(self, id).frames
end

-- `only`: bones that are not in it are left out (a lighter mesh has fewer).
function Book.sample(self: any, id: string, frame: number, into: { [string]: CFrame }, only: { [string]: any }?)
	local clip = clipOf(self, id)
	frame = math.clamp(frame, 0, clip.frames)
	for _, track in clip.tracks do
		local name = track.name
		if only and not only[name] then continue end
		local at, turns = track.turnAt, track.turns
		local i = find(at, frame, track.i)
		track.i = i
		local cf = turns[i]
		local after = at[i + 1]
		if after then cf = cf:Lerp(turns[i + 1], (frame - at[i]) / (after - at[i])) end
		local shifts = track.shifts
		if #shifts > 0 then
			local when = track.shiftAt
			local j = find(when, frame, track.j)
			track.j = j
			local shift = shifts[j]
			after = when[j + 1]
			if after then shift = shift:Lerp(shifts[j + 1], (frame - when[j]) / (after - when[j])) end
			cf += shift
		end
		into[name] = cf
	end
end

function CreatureClips.open(names: { string }, packed: { [string]: { string } }): Book
	return setmetatable({ names = names, packed = packed, open = {} }, Book) :: any
end

-- Where the spot under a creature goes during a clip. points: rows of forward, left (studs), yaw (radians), one every `Every` pictures.
CreatureClips.Every = 3
function CreatureClips.path(points: { { number } }, frame: number): (number, number, number)
	local at = math.clamp(frame / CreatureClips.Every, 0, #points - 1)
	local i = math.min(math.floor(at), #points - 2)
	local a, b, u = points[i + 1], points[i + 2], at - i
	return a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u
end

-- The same as a place, seen from where he stood. fit bends the clip's way: he turns by `turn` radians in the first `by` pictures,
-- and is carried `scale` times as far as in the film, `lean` radians further to his left than he looks.
export type Fit = { scale: number, lean: number, turn: number, by: number }
function CreatureClips.place(points: { { number } }, frame: number, fit: Fit?): CFrame
	local ahead, left, yaw = CreatureClips.path(points, frame)
	if not fit then return CFrame.new(-left, 0, -ahead) * CFrame.Angles(0, yaw, 0) end
	local u = math.clamp(frame / fit.by, 0, 1)
	local c, s = math.cos(fit.lean) * fit.scale, math.sin(fit.lean) * fit.scale
	return CFrame.Angles(0, fit.turn * u * u * (3 - 2 * u), 0) * CFrame.new(-(left * c + ahead * s), 0, -(ahead * c - left * s)) * CFrame.Angles(0, yaw, 0)
end

-- The fit that carries him by (ahead, left) up to that picture, once he has turned.
function CreatureClips.fit(points: { { number } }, frame: number, ahead: number, left: number, turn: number, by: number): Fit
	local a, l = CreatureClips.path(points, frame)
	local lean = math.atan2(left, ahead) - math.atan2(l, a)
	return { scale = math.sqrt(ahead * ahead + left * left) / math.max(math.sqrt(a * a + l * l), 0.1), lean = math.atan2(math.sin(lean), math.cos(lean)), turn = turn, by = by }
end

-- The fit of a clip that ends there: what the server chose, read back from where he stood and where he will stand (both flat).
function CreatureClips.fitted(points: { { number } }, by: number, from: CFrame, to: CFrame): Fit
	local last = points[#points]
	local go = from:ToObjectSpace(to)
	local _, yaw = go:ToEulerAnglesYXZ()
	local turn = yaw - last[3]
	local x, z = -go.X, -go.Z -- left, ahead
	return CreatureClips.fit(points, math.huge, z * math.cos(turn) + x * math.sin(turn), x * math.cos(turn) - z * math.sin(turn), turn, by)
end

-- Easing from what was drawn last into what comes next.
export type Mix = { from: { [string]: CFrame }, t: number, span: number, last: { [string]: CFrame } }

function CreatureClips.mix(): Mix
	return { from = {}, t = 1, span = 1, last = {} }
end

function CreatureClips.start(mix: Mix, seconds: number)
	mix.from, mix.last = mix.last, mix.from -- the old one is written over by the next picture
	for name, cf in mix.from do mix.last[name] = cf end
	mix.t, mix.span = 0, seconds
end

-- Call it once a picture, after everything else has written into `pose`.
function CreatureClips.apply(mix: Mix, pose: { [string]: CFrame }, dt: number)
	mix.t += dt
	local u = math.clamp(mix.t / mix.span, 0, 1)
	u = u * u * (3 - 2 * u)
	local from, last = mix.from, mix.last
	for name, cf in pose do
		if u < 1 then
			local was = from[name]
			if was then
				cf = was:Lerp(cf, u)
				pose[name] = cf
			end
		end
		last[name] = cf
	end
end

return CreatureClips
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaRestMotion', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how "to rest" moves: a flat soft shadow on its feet, the one who lies asleep in the shadow's place, and the dark strip that warns. Worked out, not baked, so that what is seen and what strikes are the same.
-- Dependencies: none (maths only). AmariaRestPoses (what clients draw), AmariaReach (what strikes) and tools/amaria/rest_pack.py (the models) read the same numbers.
-- Public: Stages[1..4], rig(stage) -> bones, shadow(stage, clip, seconds, pace?) -> Shape, points(stage, shape) -> places and ways, put(pose, prefix, places, ways, across?, each?), person(pose, stage, clip, seconds, step), strip(stage, seconds) -> studs, how dark; reach(stage), fades(stage).
local RestMotion = {}

local V = Vector3.new
RestMotion.Links = 11 -- each of the three flat ones hangs on this many stretches, one bone at every end
local N, FINE = RestMotion.Links, 3

-- Studs: length and width of the shadow, of the sleeper. Seconds of a blow: the strip has reached its end, it lets itself fall, it is down, it lifts itself off again, it stands, all is over.
RestMotion.Stages = {
	{ long = 8.4, wide = 6.2, flat = 2.2, base = V(1, 0, 0.3), bow = 4, at = { 0.6, 0.75, 0.97, 2.0, 2.8, 3.0 }, idle = 6, die = 4.2 },
	{ long = 8.2, wide = 6.6, flat = 0, base = V(0, 0, 1.5), bow = 6, at = { 0.65, 0.82, 1.06, 2.3, 3.2, 3.4 }, idle = 6, die = 4.4 },
	{ long = 10, wide = 7.2, flat = 0, base = V(0, 0, 0), bow = 8, at = { 0.72, 0.92, 1.18, 2.6, 3.6, 3.8 }, idle = 7, die = 4.8, sleeper = { long = 10.5, wide = 5.2 } },
	{ long = 15.5, wide = 9.4, flat = 0, base = V(0, 0, 0), bow = 15, at = { 0.85, 1.08, 1.38, 3.0, 4.2, 4.4 }, idle = 8, die = 5.2, sleeper = { long = 16.5, wide = 6.2 } },
} :: { any }
RestMotion.HitSeconds = 1

local STAGES = RestMotion.Stages
local ASIDE = V(0.62, 0, 0.78).Unit -- where the first one's shadow lies before it sits up: behind and beside them
RestMotion.Body = { -- of somebody who still stands on their own legs: parent, pivot
	Chest = { pivot = V(0, 2.7, 0) }, Head = { parent = "Chest", pivot = V(0, 4.7, 0) }, ArmR = { parent = "Chest", pivot = V(-1.5, 4.45, 0) }, ArmL = { parent = "Chest", pivot = V(1.5, 4.45, 0) },
	LegR = { pivot = V(-0.5, 2.7, 0) }, LegL = { pivot = V(0.5, 2.7, 0) },
} :: { [string]: { parent: string?, pivot: Vector3 } }

export type Shape = { base: Vector3, long: number, flat: number, lean: number, bow: number, from: number, sway: number, toe: number, wave: number, phase: number }

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function part(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

-- At rest: upright, its head bowed a little. lean and bow in degrees, forward above 0; bow is what its upper part (from `from` on) leans further.
local function standing(stage: number): Shape
	local s = STAGES[stage]
	return { base = s.base, long = s.long, flat = s.flat, lean = 0, bow = s.bow, from = 0.45, sway = 0, toe = 0, wave = 0, phase = 0 }
end

function RestMotion.length(stage: number, clip: string): number
	local s = STAGES[stage]
	return if clip == "Strike" then s.at[6] elseif clip == "Die" then s.die elseif clip == "Hit" then RestMotion.HitSeconds else s.idle
end

function RestMotion.shadow(stage: number, clip: string, t: number, pace: number?): Shape
	local s, k = STAGES[stage], standing(stage)
	local turn = 2 * math.pi * t / s.idle
	k.sway, k.bow = 0.022 * s.long * math.sin(turn), k.bow + 2.5 * math.sin(turn - 1)
	local go = math.clamp((pace or 0) / 6, -0.5, 1.2) -- it leans into its way, and a slow wave runs up it
	k.lean, k.wave, k.phase = 7 * go, 0.05 + 0.16 * math.abs(go), 2 * math.pi * t / 1.9
	if clip == "Strike" then
		local a = s.at
		local back, fall, up = ease(part(t, 0.15, a[1])), part(t, a[2], a[3]), ease(part(t, a[4], a[5]))
		local calm = 1 - ease(part(t, 0, 0.3)) + up
		k.sway, k.wave = k.sway * calm, k.wave * calm
		k.flat = s.flat * (1 - back + up * up)
		k.base = s.base:Lerp(V(s.base.X, 0, 0), back * (1 - up))
		-- onto its toes and back; then the whole length at once, the head a little later than the rest; then it peels itself off the ground from the feet on
		local drop = fall ^ 2.3
		k.toe = 0.22 * back * (1 - drop)
		k.lean = (-9 * back * (1 - drop) + 90 * drop) * (1 - up)
		k.bow = k.bow * (1 - back) - 5 * back * (1 - drop) - 24 * math.sin(math.pi * drop) + (k.bow + 26 * math.sin(math.pi * up)) * up
		if up > 0 then k.from = 0.45 - 0.35 * math.sin(math.pi * up) end
	elseif clip == "Hit" then -- it gives like cloth, from the middle on
		local jolt = math.exp(-4.2 * t) * math.sin(math.min(t * 11, math.pi * 3)) * (1 - ease(part(t, 0.7, 1)))
		k.lean, k.bow, k.wave = k.lean - 10 * jolt, k.bow - 30 * jolt, k.wave + 0.5 * math.abs(jolt)
	elseif clip == "Die" then -- it lies down behind the feet it belongs to, no longer than a shadow has to be
		local u = ease(part(t, 0.35, 1.7))
		k.lean, k.bow = -90 * u, k.bow * (1 - u) + 18 * math.sin(math.pi * u)
		k.long = s.long + (5.6 - s.long) * ease(part(t, 0.9, 2.2))
		k.flat, k.base = s.flat * (1 - u), s.base:Lerp(V(0, 0, 0.1), u)
		k.sway, k.wave = k.sway * (1 - u), k.wave * (1 - u)
	end
	return k
end

-- The places of its bones from the feet up, and the way it goes at each.
function RestMotion.points(k: Shape): ({ Vector3 }, { Vector3 })
	local places, ways = table.create(N + 1), table.create(N + 1)
	local at, step = k.base + V(0, 0.06 + k.toe, 0), k.long / (N * FINE)
	local raw = table.create(N * FINE + 1)
	raw[1] = at
	for i = 1, N * FINE do
		local u = (i - 0.5) / (N * FINE)
		local angle = math.rad(k.lean + k.bow * math.max(0, (u - k.from) / (1 - k.from)) ^ 1.3)
		local way = V(0, math.cos(angle), -math.sin(angle))
		if k.flat > 0 then way = (ASIDE:Lerp(way, ease((u * k.long - k.flat) / 0.6 + 0.5))).Unit end
		at += way * step
		raw[i + 1] = at
	end
	for i, p in raw do
		local u = (i - 1) / (N * FINE)
		raw[i] = V(p.X + k.sway * u * u, math.max(p.Y, 0.07), p.Z + k.wave * u * math.sin(k.phase - u * 7))
	end
	for i = 0, N do
		local here = i * FINE + 1
		places[i + 1] = raw[here]
		ways[i + 1] = (raw[math.min(here + 1, #raw)] - raw[math.max(here - 1, 1)]).Unit
	end
	return places, ways
end

local function frame(way: Vector3, across: Vector3): CFrame
	local x = (across - way * across:Dot(way)).Unit
	return CFrame.fromMatrix(Vector3.zero, x, way, x:Cross(way))
end
-- How each of the three lies in its model: the shadow upright, the sleeper (Z) on the ground behind, the strip (T) on the ground ahead.
local LIES: { [string]: { way: Vector3, across: Vector3 } } = {
	S = { way = V(0, 1, 0), across = V(1, 0, 0) }, Z = { way = V(0, 0, 1), across = V(-1, 0, 0) }, T = { way = V(0, 0, -1), across = V(1, 0, 0) },
}
local REST = {}
for prefix, lies in LIES do REST[prefix] = frame(lies.way, lies.across):Inverse() end

function RestMotion.pivot(stage: number, prefix: string, i: number): Vector3
	local s = STAGES[stage]
	return V(0, 0.06, 0) + LIES[prefix].way * ((if prefix == "Z" then s.sleeper.long else s.long) * i / N)
end

local PIVOTS: { [number]: { [string]: { Vector3 } } } = {}
for stage in STAGES do
	PIVOTS[stage] = {}
	for prefix in LIES do
		if prefix == "Z" and not STAGES[stage].sleeper then continue end
		PIVOTS[stage][prefix] = {}
		for i = 0, N do PIVOTS[stage][prefix][i + 1] = RestMotion.pivot(stage, prefix, i) end
	end
end

local NAMES: { [string]: { string } } = {}
for prefix in LIES do
	NAMES[prefix] = {}
	for i = 0, N do NAMES[prefix][i + 1] = prefix .. i end
end

-- Its bones, all on the Root but for the person's own.
function RestMotion.rig(stage: number): { [string]: { parent: string?, pivot: Vector3 } }
	local bones = table.clone(RestMotion.Body)
	for prefix, pivots in PIVOTS[stage] do
		for i, pivot in pivots do bones[NAMES[prefix][i]] = { pivot = pivot } end
	end
	return bones
end

-- turned: degrees its width turns about the upright, so that whoever looks sees all of it.
function RestMotion.put(pose: { [string]: CFrame }, stage: number, prefix: string, places: { Vector3 }, ways: { Vector3 }, across: Vector3?, each: { Vector3 }?)
	local names, pivots, rest = NAMES[prefix], PIVOTS[stage][prefix], REST[prefix]
	local one = across or LIES[prefix].across
	for i, at in places do
		local side = if each then each[i] else one
		pose[names[i]] = CFrame.new(at - pivots[i]) * frame(ways[i], side) * rest
	end
end

local function turned(pose: { [string]: CFrame }, name: string, x: number, y: number, z: number)
	pose[name] = CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- Somebody who is very tired: small steps, arms hanging, the head a little to one side. step: 0 to 1, one pair of steps. Clip Die: one deep breath, upright, awake.
function RestMotion.person(pose: { [string]: CFrame }, stage: number, clip: string, t: number, pace: number, step: number)
	local breath, sits = math.sin(2 * math.pi * t / 4), stage == 2 and clip ~= "Die"
	local go = math.clamp(pace / 3, 0, 1)
	local swing = math.sin(2 * math.pi * step) * 15 * go
	local nod, turn, lean = -9 - 2 * breath, 3 * math.sin(2 * math.pi * t / 6), -4 + 1.2 * breath
	if clip == "Strike" then -- as it falls past them they only bow their head
		local a = STAGES[stage].at
		nod -= 12 * ease(part(t, a[2], a[3])) * (1 - ease(part(t, a[4], a[5])))
	elseif clip == "Die" then
		local s = STAGES[stage]
		local wake = ease(part(t, 1.6, 2.4))
		local deep = math.sin(math.pi * part(t, 2.1, 3.5))
		nod, lean = nod + (11 + 6 * deep) * wake, lean + (3 + 5 * deep) * wake
		turn = turn * (1 - wake) + 16 * ease(part(t, 3.1, s.die - 0.6))
	end
	turned(pose, "Chest", lean, 0, 0)
	turned(pose, "Head", nod, turn, 3)
	turned(pose, "ArmR", -swing * 0.6 - lean, 0, -3)
	turned(pose, "ArmL", swing * 0.6 - lean, 0, 3)
	turned(pose, "LegR", if sits then 0 else swing, 0, 0)
	turned(pose, "LegL", if sits then 0 else -swing, 0, 0)
end

-- The strip on the ground: studs it has grown, and how dark it is (0 to 1).
function RestMotion.strip(stage: number, t: number): (number, number)
	local a = STAGES[stage].at
	return STAGES[stage].long * (1 - (1 - part(t, 0.06, a[1])) ^ 1.5), math.min(part(t, 0, 0.1), 1 - part(t, a[3] - 0.05, a[3] + 0.1))
end

-- Seconds into the clip Die in which each part goes; Person comes first (from Wakes), then goes.
function RestMotion.fades(stage: number): { [string]: { number } }
	local most = STAGES[stage].die
	return { Body = { most - 1.3, most - 0.3 }, Sleep = { 1.3, 1.9 }, Sits = { 1.5, 2.0 }, Person = { most - 1.1, most }, Awake = { most - 1.1, most } }
end
RestMotion.Wakes = { 1.4, 2.0 }

-- What strikes: two lines along its length, wherever it is in that picture, from its last quarter of the fall until it lies. As AmariaReach has them for the others.
function RestMotion.reach(stage: number): any
	local s = STAGES[stage]
	local lo, hi, frames = math.floor((s.at[3] - 0.1) * 60), math.ceil(s.at[3] * 60) + 1, math.floor(s.at[6] * 60 + 0.5)
	local half, rows = s.wide * 0.13, {}
	for picture = lo, hi do
		local places = RestMotion.points(RestMotion.shadow(stage, "Strike", picture / 60))
		local left, right = {}, {}
		for i = 1, N, 2 do -- its crown is only a soft edge
			for _, side in { { left, -half }, { right, half } } do
				local p, line = places[i], side[1] :: { number }
				table.insert(line, p.X + side[2] :: number)
				table.insert(line, math.max(p.Y, 0.6))
				table.insert(line, p.Z)
			end
		end
		table.insert(rows, { left, right })
	end
	return { thick = half, Strike = { hit = { lo, hi }, free = frames - 12, frames = frames, near = { [0] = rows } } }
end

return RestMotion
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaRestPoses', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how "to rest" looks at a moment on this client: the shadow that always shows its full width, the sleeper it drags over every step and sill and who finds the pillow of a bed near by, the strip that grows over the ground before it falls, and the flames that go out along it.
-- Dependencies: AmariaRestMotion, AmariaData, the tag AmariaPillow (a part: here a head may lie). AmariaPoses hands the kinds AmariaRest1 to 4 on to it.
-- Public: of(kind) -> { Parts, new, update, show, drop } as CreaturePoses describes them.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("AmariaData")) :: any
local MOTION = require(ReplicatedStorage:WaitForChild("AmariaRestMotion")) :: any

local CFG = {
	Follow = 8, Walks = 3.2, -- how fast its steps follow how fast it goes; studs of one pair of steps
	Ease = 0.18, -- seconds from one movement into the next
	GroundHz = 8, Up = 3.5, Down = 5, -- looks at the ground under the sleeper; studs over and under its feet that still count as the ground it lies on
	Aside = 32, Settle = 0.5, -- degrees the sleeper lies to one side of straight behind, in one calm line, so that whoever stands before the shadow sees them too; how fast they slide there
	Steep = 0.7, Edge = 0.1, -- studs from one look to the next that are a step or the side of a bed: there the sleeper folds, this far before it
	Bed = { Most = 1.12, Least = 0.4, Past = 0.7, Settle = 1.6, Roll = 20, From = 7, Lift = 0.12, Every = 0.5 }, -- a pillow this near (in lengths of the sleeper) draws the head to it, the crown studs past its middle; there the face turns these degrees to whoever looks, from this link on, lifted by this much of its width; seconds between two looks for one
	Turn = 5, -- how fast its width turns to whoever looks
	Strip = 0.08, -- how clear the strip is at its darkest: nearly as dark as the shadow, on every quality level
	Dark = 6, -- seconds the flames along the strip stay out
	Flames = 12, -- at most so many at once
}
local PLAYS = { strike = "Strike", stunned = "Hit", dying = "Die" }
local N = MOTION.Links
local BEHIND = CFrame.Angles(0, math.rad(CFG.Aside), 0) * Vector3.zAxis
local BED, LEVEL = CFG.Bed, Vector3.new(1, 0, 1)

local RestPoses = {}

-- The flames in the strip's way, nearest first.
local function flames(place: CFrame, long: number, wide: number): { { light: any, at: number } }
	local found = {}
	local params = OverlapParams.new()
	params.MaxParts = 400
	for _, piece in workspace:GetPartBoundsInBox(place * CFrame.new(0, 2, -long / 2), Vector3.new(wide, 6, long), params) do
		for _, light in piece:GetDescendants() do
			if #found >= CFG.Flames then break end
			if (light:IsA("Light") or light:IsA("Fire") or light:IsA("ParticleEmitter")) and light.Enabled then
				table.insert(found, { light = light, at = -place:PointToObjectSpace(piece.Position).Z })
			end
		end
	end
	return found
end

function RestPoses.of(kind: string): any
	local stage = DATA.Rest[kind]
	local s = MOTION.Stages[stage]
	local fades = MOTION.fades(stage)
	local Looks = { Parts = MOTION.rig(stage) }

	function Looks.new(seed: number): any
		return { pose = {}, last = {}, was = {}, idle = seed * 1.7 % s.idle, step = 0, clip = "Idle", eased = 1 }
	end

	local plain = if s.sleeper then s.sleeper.long / N else 0 -- studs of a link on level ground

	-- The pillow the head lies on, if a bed is near: the one it has, until the shadow has drawn it off.
	local function pillow(own: any, feet: Vector3, dt: number): Vector3?
		own.sought = (own.sought or BED.Every) + dt
		if own.sought < BED.Every then return own.pillow end
		own.sought = 0
		local best, found = s.sleeper.long * BED.Most, nil
		for _, part in CollectionService:GetTagged("AmariaPillow") do
			local far = ((part.Position - feet) * LEVEL).Magnitude
			if part.Position == own.pillow then far *= 0.9 end
			if far < best and far > s.sleeper.long * BED.Least and math.abs(part.Position.Y - feet.Y) < CFG.Down then best, found = far, part.Position end
		end
		own.pillow = found
		return found
	end

	-- The ground under it as a line of corners { links from the feet, height }: a step or the side of a bed gives two at one place.
	local function profile(body: any, trail: { Vector3 }, feet: Vector3): { { number } }
		local corners: { { number } } = { { 0, feet.Y } }
		local function height(u: number, before: number): number
			local i = math.min(math.floor(u), N - 1)
			local at = trail[i + 1]:Lerp(trail[i + 2], u - i)
			local hit = body.ground(Vector3.new(at.X, before, at.Z), CFG.Up)
			return if hit and hit.Position.Y > before - CFG.Down then hit.Position.Y else before
		end
		local before = feet.Y
		for i = 1, N do
			local y = height(i, before)
			if math.abs(y - before) > CFG.Steep then
				local low, high = i - 1, i
				for _ = 1, 4 do
					local middle = (low + high) / 2
					if math.abs(height(middle, before) - before) > math.abs(y - before) / 2 then high = middle else low = middle end
				end
				local u = math.clamp(if y > before then low - CFG.Edge / plain else high + CFG.Edge / plain, i - 1, i)
				table.insert(corners, { u, before, 1 })
				table.insert(corners, { u, y, 1 })
			end
			table.insert(corners, { i, y })
			before = y
		end
		return corners
	end

	-- The sleeper is dragged by the feet: every part follows the one before it, over whatever lies there.
	local function dragged(body: any, place: CFrame, dt: number)
		local own = body.own
		local feet = place.Position
		local trail: { Vector3 } = own.trail
		if not trail or (trail[1] - feet).Magnitude > 12 then
			trail = table.create(N + 1)
			for i = 0, N do trail[i + 1] = place * (BEHIND * plain * i) end
			own.trail, own.looked, own.gap, own.off, own.roll = trail, 1, plain, table.create(N + 1, Vector3.zero), 0
		end
		local bed = pillow(own, feet, dt)
		local want = plain
		if bed then want = math.min((((bed - feet) * LEVEL).Magnitude + BED.Past) / N, plain * BED.Most) end
		own.gap += (want - own.gap) * (1 - math.exp(-BED.Settle * dt))
		trail[1] = feet
		local settle = 1 - math.exp(-(if bed then BED.Settle else CFG.Settle) * dt)
		for i = 2, N + 1 do
			local way = (trail[i] - trail[i - 1]) * LEVEL
			way = if way.Magnitude > 0.01 then way.Unit else -place.LookVector
			local goal = if bed then (bed - feet) * LEVEL elseif i == 2 then place:VectorToWorldSpace(BEHIND) else (trail[i - 1] - trail[i - 2]) * LEVEL
			local turn = math.atan2(way.Z * goal.X - way.X * goal.Z, way:Dot(goal)) * settle -- by its angle, so that one lying the other way round comes round too
			local cos, sin = math.cos(turn), math.sin(turn)
			way = Vector3.new(way.X * cos + way.Z * sin, 0, way.Z * cos - way.X * sin)
			trail[i] = Vector3.new(trail[i - 1].X, feet.Y, trail[i - 1].Z) + way * own.gap
		end
		own.looked += dt * CFG.GroundHz
		if own.looked >= 1 then own.looked, own.corners = 0, profile(body, trail, feet) end

		-- laid along that line, its links as long as each other, with one at every fold
		local line, along, total = table.create(N + 6), table.create(N + 6), 0
		for k, corner in own.corners do
			local i = math.min(math.floor(corner[1]), N - 1)
			local at = trail[i + 1]:Lerp(trail[i + 2], corner[1] - i)
			line[k] = Vector3.new(at.X, corner[2], at.Z)
			if k > 1 then total += (line[k] - line[k - 1]).Magnitude end
			along[k] = total
		end
		local stops, fixed = table.create(N + 1), {}
		for i = 0, N do stops[i + 1] = total * i / N end
		for k, corner in own.corners do
			local i = math.clamp(math.round(along[k] / total * N), 1, N - 1) + 1
			if corner[3] and not fixed[i] then stops[i], fixed[i] = along[k], true end
		end
		local places, ways, sides = own.places or table.create(N + 1), own.ways or table.create(N + 1), own.sides or table.create(N + 1)
		own.places, own.ways, own.sides = places, ways, sides
		local calm, k = 1 - math.exp(-10 * dt), 1
		for i = 1, N + 1 do
			while k < #line - 1 and along[k + 1] < stops[i] do k += 1 end
			local at = line[k]:Lerp(line[k + 1], math.clamp((stops[i] - along[k]) / math.max(along[k + 1] - along[k], 1e-3), 0, 1))
			own.off[i] += (at - trail[i] - own.off[i]) * calm
			places[i] = place:PointToObjectSpace(trail[i] + own.off[i] + Vector3.new(0, 0.08, 0))
		end
		local level = (places[2] - places[1]) * LEVEL
		level = if level.Magnitude > 0.01 then level.Unit else Vector3.zAxis
		local side = Vector3.new(-level.Z, 0, level.X)
		-- on its pillow the face turns a little to whoever looks
		local camera = workspace.CurrentCamera
		local eye = if camera then place:PointToObjectSpace(camera.CFrame.Position) - places[N] else Vector3.zero
		own.roll += ((if bed then -math.sign(eye:Dot(side)) else 0) - own.roll) * (1 - math.exp(-2 * dt))
		for i = 1, N + 1 do
			local u = math.clamp((i - BED.From) / 3, 0, 1) * own.roll
			local turn = math.rad(BED.Roll) * u
			sides[i] = side * math.cos(turn) + Vector3.yAxis * math.sin(turn)
			places[i] += Vector3.new(0, math.abs(u) * BED.Lift * s.sleeper.wide, 0)
		end
		for i = 1, N + 1 do
			local way = places[math.min(i + 1, N + 1)] - places[math.max(i - 1, 1)]
			ways[i] = if way.Magnitude > 0.01 then way.Unit else level
		end
		MOTION.put(body.state.pose, stage, "Z", places, ways, nil, sides)
	end

	local function strip(body: any, place: CFrame, t: number)
		local own = body.own
		local long, dark = MOTION.strip(stage, t)
		own.strip = dark
		if dark <= 0 then return end
		local places, ways = table.create(N + 1), table.create(N + 1)
		local aim = s.base.X
		for i = 0, N do
			local at = Vector3.new(aim, 0, -long * i / N)
			local hit = body.ground(place * at, 2)
			local y = if hit then place:PointToObjectSpace(hit.Position).Y else 0
			places[i + 1] = Vector3.new(aim, math.clamp(y, -3, 2) + 0.05, at.Z)
		end
		for i = 1, N + 1 do ways[i] = (places[math.min(i + 1, N + 1)] - places[math.max(i - 1, 1)]) + Vector3.new(0, 0, -0.01) ways[i] = ways[i].Unit end
		MOTION.put(body.state.pose, stage, "T", places, ways)
		-- the flames it reaches go out, one by one
		if own.flamesAt ~= body.model:GetAttribute("At") then
			own.flamesAt = body.model:GetAttribute("At")
			own.flames = flames(place, s.long, s.wide * 0.8)
		end
		for i = #own.flames, 1, -1 do
			local flame = own.flames[i]
			if flame.at > long then continue end
			table.remove(own.flames, i)
			flame.light.Enabled = false
			task.delay(CFG.Dark, function()
				if flame.light.Parent then flame.light.Enabled = true end
			end)
		end
	end

	function Looks.update(body: any, dt: number, since: number): ({ [string]: CFrame }, CFrame)
		local own, state, model = body.own, body.state, body.model
		local place = body.root.CFrame * CFrame.new(0, -body.lift, 0)
		own.pace = own.pace or 0
		if own.place and dt > 0 then
			own.pace += (math.clamp(-own.place:PointToObjectSpace(place.Position).Z / dt, -6, 14) - own.pace) * (1 - math.exp(-CFG.Follow * dt))
		end
		own.place = place
		state.idle = (state.idle + dt) % (s.idle * 19) -- 19: the wave that runs up it joins too
		state.step = (state.step + own.pace * dt / CFG.Walks) % 1

		local clip = if body.hum.Health <= 0 then "Die" else PLAYS[model:GetAttribute("Mode")] or "Idle"
		local t = since
		if clip ~= "Idle" and clip ~= "Die" and t >= MOTION.length(stage, clip) then clip = "Idle" end
		if clip == "Idle" then t = state.idle else t = math.min(t, MOTION.length(stage, clip)) end
		if clip ~= state.clip then
			state.clip, state.eased = clip, 0
			for name, cf in state.pose do state.was[name] = cf end
		end
		local pose = state.pose
		MOTION.person(pose, stage, clip, t, if stage == 2 then 0 else own.pace, state.step)
		local shape = MOTION.shadow(stage, clip, t, own.pace)
		local places, ways = MOTION.points(shape)
		-- upright it turns its width to the camera, as a shadow shows the same to everybody; to strike it turns to where it falls
		local camera = workspace.CurrentCamera
		local eye = if camera then place:PointToObjectSpace(camera.CFrame.Position) else Vector3.new(0, 0, -1)
		local want = math.atan2(-eye.X, -eye.Z)
		if clip == "Strike" or clip == "Die" then want = 0 end
		own.turn = own.turn or want
		local about = want - own.turn
		about -= math.round(about / math.pi) * math.pi -- its back is as good as its front
		own.turn += about * (1 - math.exp(-CFG.Turn * (if clip == "Strike" then 2.4 else 1) * dt))
		own.turn -= math.round(own.turn / (2 * math.pi)) * 2 * math.pi
		MOTION.put(pose, stage, "S", places, ways, Vector3.new(math.cos(own.turn), 0, -math.sin(own.turn)))
		if s.sleeper then dragged(body, place, dt) end
		own.strip = 0
		if clip == "Strike" then strip(body, place, t) end
		-- from one movement into the next: only the shadow and the person, the ground stays where it is
		if state.eased < 1 then
			state.eased = math.min(1, state.eased + dt / CFG.Ease)
			for name, cf in state.was do
				local first = string.sub(name, 1, 1)
				if first ~= "Z" and first ~= "T" then pose[name] = cf:Lerp(pose[name], state.eased) end
			end
		end
		own.seconds = t
		return pose, place
	end

	local function gone(state: any, name: string, t: number, strip_: number): number
		if name == "Strip" then return 1 - strip_ * (1 - CFG.Strip) end
		local dying = state.clip == "Die"
		if name == "Person" and not dying then return 1 end
		if not dying then return 0 end
		local span = fades[if name == "" then "Body" else name]
		local away = math.clamp((t - span[1]) / (span[2] - span[1]), 0, 1)
		if name == "Person" then away = math.max(away, 1 - math.clamp((t - MOTION.Wakes[1]) / (MOTION.Wakes[2] - MOTION.Wakes[1]), 0, 1)) end
		return away
	end

	function Looks.show(body: any, _dt: number, _now: number, _dist: number, _dark: number, faded: number)
		for name, shape in body.meshes.shapes do
			local wanted = math.floor(math.max(faded, gone(body.state, name, body.own.seconds or 0, body.own.strip or 0)) * 40 + 0.5) / 40
			for _, piece in shape.sets[shape.detail].pieces do
				if piece.Transparency ~= wanted then piece.Transparency = wanted end
			end
		end
	end

	return Looks
end

return RestPoses
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaData', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the rows of Amaria's corrupted people for CreatureData.Kinds: five wishes, each in four stages, from somebody still human to what she made of them.
-- Dependencies: AmariaRestMotion (when the shadow of "to rest" stands and when it lies).
-- Public: Kinds[kind], Order, Who[kind] = the name in AmariaRig, AmariaClips and AmariaReach, Hidden, Strands, Ring, Near, Mist, Two, Rest[kind] = its stage.
--
-- To be known (coats within coats), to be seen (pulled at by every look), to have her back (carries whom they lost), to be held (does not let go), to rest (the shadow is the monster, the person lies in the shadow's place).
-- Every one strikes one blow with a long warning, and stays in it for a moment: that is the players' chance.
local MOTION = require(game:GetService("ReplicatedStorage"):WaitForChild("AmariaRestMotion")) :: any
local AmariaData = {}

type Stage = {
	health: number, speed: number, walk: number, damage: number, poise: number, reach: { number }, rest: { number }, root: Vector3, turn: number,
	radius: number, above: number, wide: number, remains: number, people: { string }, kind: string?, back: number?, alert: number?,
}

local FOUR, SIX = { "f1", "m1", "f2", "m2" }, { "f1", "m1", "f2", "m2", "f3", "m3" }
local PAIR = { "f2", "m3" }
local NUMBER = { "I", "II", "III", "IV" }
local V = Vector3.new

local WISHES: { { id: string, name: string, desc: { string }, stages: { Stage } } } = {
	{
		id = "Known", name = "To be known",
		desc = {
			"Somebody who wishes to be understood to the bottom. Still buttoned up.",
			"The coat stands open a little, and there is only dark behind it.",
			"A coat inside the coat. It closes before it falls on you.",
			"Coat within coat within coat. It closes itself, leans back and comes down with all of its weight; while it lies there it cannot get up at once.",
		},
		stages = {
			{ health = 90, speed = 8.5, walk = 3.4, damage = 10, poise = 20, reach = { 0, 4.2 }, rest = { 1, 2 }, root = V(2, 2, 1.6), turn = 6, radius = 1.4, above = 2.6, wide = 6, remains = -3, people = FOUR },
			{ health = 140, speed = 8, walk = 3.8, damage = 14, poise = 26, reach = { 0, 5.2 }, rest = { 1, 2.2 }, root = V(2.4, 2.4, 2), turn = 5, radius = 1.8, above = 4.4, wide = 7, remains = -3, people = FOUR },
			{ health = 240, speed = 7.2, walk = 2.8, damage = 20, poise = 34, reach = { 0, 7.2 }, rest = { 1.2, 2.6 }, root = V(3, 3, 2.6), turn = 4, radius = 2.4, above = 7, wide = 10, remains = -2, people = FOUR },
			{ health = 480, speed = 6.6, walk = 3, damage = 28, poise = 46, reach = { 1, 9.4 }, rest = { 1.4, 3 }, root = V(4, 3.6, 3.4), turn = 3, radius = 3.3, above = 11, wide = 14, remains = 2, people = SIX },
		},
	},
	{
		id = "Seen", name = "To be seen",
		desc = {
			"Somebody who was never looked at. It takes hold of you with both hands.",
			"Its skin has gone clear, and a first look pulls at it like a strand.",
			"Three looks hold it now. It is drawn wherever they go.",
			"Every strand is somebody's look. They are drawn back, its head comes up, and all of them land where you stand.",
		},
		stages = {
			{ health = 80, speed = 8.5, walk = 3.4, damage = 9, poise = 16, reach = { 1, 4.8 }, rest = { 0.9, 1.8 }, root = V(2, 2, 1.6), turn = 6, radius = 1.3, above = 2.6, wide = 6, remains = 0, people = FOUR, kind = "light" },
			{ health = 130, speed = 8, walk = 3.4, damage = 13, poise = 22, reach = { 2, 6 }, rest = { 1, 2 }, root = V(2.4, 2.4, 2), turn = 5, radius = 1.6, above = 4.4, wide = 7, remains = 0, people = FOUR },
			{ health = 220, speed = 7, walk = 2.6, damage = 19, poise = 30, reach = { 4.4, 8.6 }, rest = { 1.2, 2.4 }, root = V(3, 3, 2.6), turn = 4, radius = 2, above = 7.4, wide = 12, remains = 1, people = FOUR },
			{ health = 430, speed = 6.2, walk = 2.4, damage = 26, poise = 40, reach = { 4.6, 12.6 }, rest = { 1.4, 2.8 }, root = V(3.4, 3.6, 3), turn = 3, radius = 2.6, above = 11.4, wide = 18, remains = 1.5, people = SIX },
		},
	},
	{
		id = "Back", name = "To have her back",
		desc = {
			"Somebody who misses somebody. There is something under the cloth on their back.",
			"Whom they lost has come back far enough to lay two hands on you.",
			"The one they carry bends over them now, and reaches further than they do.",
			"At rest the two stand face to face. When it notices you, the lost one rises over the one who carries her and walks for both.",
		},
		stages = {
			{ health = 90, speed = 8.8, walk = 3.6, damage = 10, poise = 20, reach = { 1, 4.4 }, rest = { 0.9, 1.8 }, root = V(2, 2, 1.6), turn = 6, radius = 1.3, above = 2.6, wide = 6, remains = -1, people = FOUR },
			{ health = 140, speed = 8.2, walk = 3.4, damage = 14, poise = 26, reach = { 1.6, 5 }, rest = { 1, 2 }, root = V(2, 2, 1.8), turn = 5, radius = 1.4, above = 4.2, wide = 7, remains = -1, people = FOUR },
			{ health = 230, speed = 7.8, walk = 3, damage = 20, poise = 34, reach = { 2.4, 6 }, rest = { 1.1, 2.2 }, root = V(2.2, 2, 2), turn = 4, radius = 1.7, above = 6.6, wide = 10, remains = -1, people = FOUR },
			{ health = 460, speed = 8, walk = 4, damage = 28, poise = 46, reach = { 7.6, 13 }, rest = { 1.4, 2.8 }, root = V(2.6, 2.4, 2.6), turn = 2.6, radius = 1.8, above = 6, wide = 18, remains = 0.5, people = SIX, back = 1, alert = 3 },
		},
	},
	{
		id = "Held", name = "To be held",
		desc = {
			"Two who found each other and do not let go.",
			"A few more have joined. None of them is heard to complain.",
			"They carry each other. Whoever comes near is taken in.",
			"More than forty people, one embrace. One arm sweeps in low from the side, the other closes the ring.",
		},
		stages = {
			{ health = 130, speed = 8, walk = 3.4, damage = 11, poise = 22, reach = { 0, 4.2 }, rest = { 1, 2 }, root = V(2.6, 2, 1.8), turn = 5, radius = 1.9, above = 2.6, wide = 7, remains = 0, people = { "a", "b", "c" } },
			{ health = 190, speed = 7.2, walk = 2.6, damage = 15, poise = 30, reach = { 0, 6 }, rest = { 1.1, 2.2 }, root = V(3, 2, 3), turn = 4, radius = 2.3, above = 2.8, wide = 7, remains = 0, people = { "a", "b", "c" } },
			{ health = 320, speed = 6.6, walk = 2.2, damage = 20, poise = 38, reach = { 1, 6.6 }, rest = { 1.3, 2.6 }, root = V(3.4, 3, 3), turn = 3.4, radius = 2.9, above = 4.8, wide = 10, remains = 1, people = { "a", "b" } },
			{ health = 620, speed = 6.4, walk = 2.5, damage = 26, poise = 50, reach = { 5, 11.4 }, rest = { 1.5, 3 }, root = V(5, 4, 4), turn = 2.6, radius = 4.4, above = 10.4, wide = 20, remains = 1.5, people = { "a", "b" } },
		},
	},
	{
		id = "Rest", name = "To rest",
		desc = {
			"Somebody who has not slept for a long time. Their shadow has sat up beside them.",
			"They have sat down. It is the shadow that stands now.",
			"The two have changed places. Whoever lies there is asleep, flat as paint on the floor, and cannot be hurt.",
			"The shadow is the monster. A dark strip grows over the floor towards you, the candles in it go out, and it falls its whole length. While it lies there, it can be struck anywhere.",
		},
		stages = {
			{ health = 90, speed = 7.6, walk = 2.6, damage = 10, poise = 20, reach = { 0, 6.4 }, rest = { 1, 2 }, root = V(2, 2, 1.6), turn = 5, radius = 1.3, above = 2.6, wide = 10, remains = 0, people = PAIR },
			{ health = 140, speed = 7.4, walk = 2.6, damage = 14, poise = 26, reach = { 0, 6.4 }, rest = { 1, 2.2 }, root = V(2.4, 2.4, 2), turn = 4.5, radius = 1.5, above = 4.4, wide = 10, remains = 0, people = PAIR },
			{ health = 230, speed = 7.2, walk = 2.6, damage = 20, poise = 34, reach = { 0, 8 }, rest = { 1.2, 2.4 }, root = V(2.4, 2.4, 2), turn = 3.6, radius = 1.6, above = 7, wide = 12, remains = 0, people = PAIR },
			{ health = 460, speed = 6.8, walk = 2.6, damage = 28, poise = 46, reach = { 0, 12.4 }, rest = { 1.4, 2.8 }, root = V(3, 3, 2.4), turn = 2.6, radius = 2, above = 11, wide = 18, remains = 0.6, people = PAIR },
		},
	},
}

AmariaData.Kinds = {} :: { [string]: any }
AmariaData.Order = {} :: { string }
AmariaData.Who = {} :: { [string]: string }

-- Her last stage is two people: the one who carries and, over them, the long arch of the one who is carried. Heights from the ground.
local ARCH = {
	{ from = V(0, 1.4, 0), to = V(0, 5, 0), radius = 1.4 },
	{ from = V(0, 4, 0.8), to = V(0, 6.2, 3), radius = 1.1 },
	{ from = V(0, 6.6, 3), to = V(0, 9, 0.6), radius = 1.1 },
	{ from = V(0, 9.1, -0.6), to = V(0, 9.4, -4.6), radius = 1.4 },
}
-- The shadow for blades: upright while it stands; its whole length on the ground while it lies there after its fall (`strike`, `upright`: seconds of the blow in which a body counts, or does not).
local function shadowBodies(stage: number, radius: number): { any }
	local s = MOTION.Stages[stage]
	local down, up = s.at[3] - 0.05, s.at[4] + 0.5
	local x, half = s.base.X, s.wide * 0.16
	return {
		{ from = V(x, 1, s.base.Z * 0.5), to = V(x, s.long * 0.82, s.base.Z), radius = radius, upright = { down, up } },
		{ from = V(x, 0.7, -0.5), to = V(x, 0.7, -s.long * 0.86), radius = half, strike = { down, up } },
	}
end
AmariaData.Rest = {} :: { [string]: number }
local FLOAT = 0.6 -- studs its root part hangs over the ground: it climbs steps and never drags

for _, wish in WISHES do
	for stage, n in wish.stages do
		local kind, who = `Amaria{wish.id}{stage}`, wish.id .. stage
		AmariaData.Kinds[kind] = {
			name = `{wish.name} {NUMBER[stage]}`, desc = wish.desc[stage], mind = "Hunter", body = kind, people = n.people,
			health = n.health, speed = n.speed, stroll = n.walk, notice = 26 + 6 * stage, giveUp = 70 + 10 * stage,
			root = n.root, float = FLOAT, turn = n.turn, wide = n.wide, remains = n.remains, fades = 0.3, steady = wish.id == "Back" or wish.id == "Rest" or nil,
			hit = { radius = n.radius, below = FLOAT + n.root.Y / 2 - 0.2, above = n.above, back = n.back or 0 },
			bodies = if who == "Back4" then ARCH elseif wish.id == "Rest" then shadowBodies(stage, n.radius) else nil,
			attacks = { Strike = { kind = n.kind or "heavy", damage = n.damage, poise = n.poise, knockback = 4 + 3 * stage, reach = n.reach, rest = n.rest } },
			own = {
				Alert = n.alert or (0.8 + 0.2 * stage), Engage = n.reach[2] * 1.5, Rouse = 0.4, Dash = if n.alert then { 0, 0 } else { 4, if stage > 2 then 9 else 13 },
				Pause = if n.alert then { 1e6, 1e6 } else { 3, 9 }, -- one that has to get up first does not stroll about
				Roam = 24,
			},
		}
		table.insert(AmariaData.Order, kind)
		AmariaData.Who[kind] = who
		if wish.id == "Rest" then AmariaData.Rest[kind] = stage end
	end
end

-- Parts no one can see because what is over them is closed: they lie under the ground then, and would show from a room below. Seconds into the clip.
AmariaData.Hidden = {
	Known3 = { B = { Strike = { 0.95, 2.86 } } },
	Known4 = { B = { Strike = { 1.02, 3.12 } }, C = { Strike = { 1.02, 3.12 } }, Child = { Strike = { 0.64, 3.24 } } },
} :: { [string]: { [string]: { [string]: { number } } } }

-- "To be seen": its blow never goes into anybody. Every strand stops a little before whoever it strikes, on its own side; whoever stands close has them come round from left and right (AmariaStrands).
-- The server's hitbox (AmariaReach) fills the place they stand round. At: seconds into the clip between which they turn to that place, and let go of it; far: studs to the farthest they follow.
AmariaData.Strands = {
	Seen2 = { at = { 0.97, 1.09, 2.16, 2.7 }, far = 7.5 }, Seen3 = { at = { 0.96, 1.06, 2.12, 2.65 }, far = 10 }, Seen4 = { at = { 1.04, 1.15, 2.3, 2.9 }, far = 14 },
} :: { [string]: { at: { number }, far: number } }
-- Degrees round whoever it is, from the side it stands on (above 0: its left), and studs over the ground. Near: when they stand close, Ring: from a distance on.
AmariaData.Ring = { { 38, 2.9 }, { -38, 3.4 }, { 68, 2.5 }, { -68, 3.1 }, { 14, 1.9 }, { -12, 4.3 } }
AmariaData.Near = { { 74, 3.6 }, { -74, 3.9 }, { 96, 2.2 }, { -96, 2.7 }, { 84, 1.2 }, { -84, 4.9 } }

-- The pale mist those who hold each other go into: seconds into the clip Die, studs wide and high. Two: when the first two stand there again, and for how long they come.
AmariaData.Mist = {
	Held1 = { from = 2.6, to = 4.1, wide = 5, high = 5 }, Held2 = { from = 2.6, to = 4.1, wide = 6, high = 5 },
	Held3 = { from = 2.6, to = 4.2, wide = 8, high = 8 }, Held4 = { from = 2.8, to = 4.5, wide = 13, high = 14 },
} :: { [string]: { from: number, to: number, wide: number, high: number } }
AmariaData.Two = { from = 3.6, to = 4.4 }

return AmariaData
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaRig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the skeletons of Amaria's corrupted people, by kind and stage: parent and pivot of every bone (tip: where a strand ends), studs from the spot on the ground under them, forward -Z.
-- Dependencies: none. Made by tools/amaria/mkclips.py; do not edit.
-- Public: AmariaRig[kind and stage][bone] = { parent, pivot, tip? }.
local V = Vector3.new
local AmariaRig: { [string]: { [string]: { parent: string?, pivot: Vector3, tip: Vector3? } } } = {
	Known1 = {
		Hips = { pivot = V(0, 2.7, 0) },
		Chest = { parent = "Hips", pivot = V(0, 3.1, 0) },
		FlapR = { parent = "Chest", pivot = V(-1, 4.2, -0.45) },
		HemR = { parent = "FlapR", pivot = V(-1, 2.6, -0.55) },
		HeadR = { parent = "Chest", pivot = V(-0.25, 4.75, 0.1) },
		FlapL = { parent = "Chest", pivot = V(1, 4.2, -0.45) },
		HemL = { parent = "FlapL", pivot = V(1, 2.6, -0.55) },
		HeadL = { parent = "Chest", pivot = V(0.25, 4.75, 0.1) },
		ArmR = { parent = "Chest", pivot = V(-1.56, 4.45, 0) },
		ForeR = { parent = "ArmR", pivot = V(-1.56, 3.5, 0) },
		HandR = { parent = "ForeR", pivot = V(-1.56, 2.42, 0) },
		ArmL = { parent = "Chest", pivot = V(1.56, 4.45, 0) },
		ForeL = { parent = "ArmL", pivot = V(1.56, 3.5, 0) },
		HandL = { parent = "ForeL", pivot = V(1.56, 2.42, 0) },
		Tail = { parent = "Hips", pivot = V(0, 2.6, 0.5) },
		LegR = { parent = "Hips", pivot = V(-0.5, 2.7, 0) },
		ShinR = { parent = "LegR", pivot = V(-0.5, 1.4, 0) },
		FootR = { parent = "ShinR", pivot = V(-0.5, 0.25, 0) },
		LegL = { parent = "Hips", pivot = V(0.5, 2.7, 0) },
		ShinL = { parent = "LegL", pivot = V(0.5, 1.4, 0) },
		FootL = { parent = "ShinL", pivot = V(0.5, 0.25, 0) },
	},
	Known2 = {
		Hips = { pivot = V(0, 3.564, 0) },
		Chest = { parent = "Hips", pivot = V(0, 4.092, 0) },
		FlapR = { parent = "Chest", pivot = V(-1.32, 5.544, -0.594) },
		HemR = { parent = "FlapR", pivot = V(-1.32, 3.432, -0.726) },
		HeadR = { parent = "Chest", pivot = V(-0.33, 6.27, 0.132) },
		FlapL = { parent = "Chest", pivot = V(1.32, 5.544, -0.594) },
		HemL = { parent = "FlapL", pivot = V(1.32, 3.432, -0.726) },
		HeadL = { parent = "Chest", pivot = V(0.33, 6.27, 0.132) },
		ArmR = { parent = "Chest", pivot = V(-2.059, 5.874, 0) },
		ForeR = { parent = "ArmR", pivot = V(-2.059, 4.62, 0) },
		HandR = { parent = "ForeR", pivot = V(-2.059, 3.194, 0) },
		ArmL = { parent = "Chest", pivot = V(2.059, 5.874, 0) },
		ForeL = { parent = "ArmL", pivot = V(2.059, 4.62, 0) },
		HandL = { parent = "ForeL", pivot = V(2.059, 3.194, 0) },
		Tail = { parent = "Hips", pivot = V(0, 3.432, 0.66) },
		LegR = { parent = "Hips", pivot = V(-0.66, 3.564, 0) },
		ShinR = { parent = "LegR", pivot = V(-0.66, 1.848, 0) },
		FootR = { parent = "ShinR", pivot = V(-0.66, 0.33, 0) },
		LegL = { parent = "Hips", pivot = V(0.66, 3.564, 0) },
		ShinL = { parent = "LegL", pivot = V(0.66, 1.848, 0) },
		FootL = { parent = "ShinL", pivot = V(0.66, 0.33, 0) },
	},
	Known3 = {
		Hips = { pivot = V(0, 4.995, 0) },
		Chest = { parent = "Hips", pivot = V(0, 5.735, 0) },
		FlapR = { parent = "Chest", pivot = V(-1.85, 7.77, -0.833) },
		HemR = { parent = "FlapR", pivot = V(-1.85, 4.81, -1.018) },
		HeadR = { parent = "Chest", pivot = V(-0.463, 8.787, 0.185) },
		FlapL = { parent = "Chest", pivot = V(1.85, 7.77, -0.833) },
		HemL = { parent = "FlapL", pivot = V(1.85, 4.81, -1.018) },
		HeadL = { parent = "Chest", pivot = V(0.463, 8.787, 0.185) },
		ArmR = { parent = "Chest", pivot = V(-2.886, 8.232, 0) },
		ForeR = { parent = "ArmR", pivot = V(-2.886, 6.475, 0) },
		HandR = { parent = "ForeR", pivot = V(-2.886, 4.477, 0) },
		ArmL = { parent = "Chest", pivot = V(2.886, 8.232, 0) },
		ForeL = { parent = "ArmL", pivot = V(2.886, 6.475, 0) },
		HandL = { parent = "ForeL", pivot = V(2.886, 4.477, 0) },
		Tail = { parent = "Hips", pivot = V(0, 4.81, 0.925) },
		BHips = { parent = "Hips", pivot = V(0, 3.796, 0.425) },
		BChest = { parent = "BHips", pivot = V(0, 4.359, 0.425) },
		BFlapR = { parent = "BChest", pivot = V(-1.406, 5.905, -0.207) },
		BHemR = { parent = "BFlapR", pivot = V(-1.406, 3.656, -0.348) },
		BHeadR = { parent = "BChest", pivot = V(-0.351, 6.678, 0.566) },
		BFlapL = { parent = "BChest", pivot = V(1.406, 5.905, -0.207) },
		BHemL = { parent = "BFlapL", pivot = V(1.406, 3.656, -0.348) },
		BHeadL = { parent = "BChest", pivot = V(0.351, 6.678, 0.566) },
		BTail = { parent = "BHips", pivot = V(0, 3.656, 1.129) },
	},
	Known4 = {
		Hips = { pivot = V(0, 7.074, 0) },
		Chest = { parent = "Hips", pivot = V(0, 8.122, 0) },
		FlapR = { parent = "Chest", pivot = V(-2.62, 11.004, -1.179) },
		HemR = { parent = "FlapR", pivot = V(-2.62, 6.812, -1.441) },
		HeadR = { parent = "Chest", pivot = V(-0.655, 12.445, 0.262) },
		FlapL = { parent = "Chest", pivot = V(2.62, 11.004, -1.179) },
		HemL = { parent = "FlapL", pivot = V(2.62, 6.812, -1.441) },
		HeadL = { parent = "Chest", pivot = V(0.655, 12.445, 0.262) },
		ArmR = { parent = "Chest", pivot = V(-4.349, 11.659, 0) },
		ForeR = { parent = "ArmR", pivot = V(-4.349, 9.17, 0) },
		HandR = { parent = "ForeR", pivot = V(-4.349, 6.34, 0) },
		ArmL = { parent = "Chest", pivot = V(4.349, 11.659, 0) },
		ForeL = { parent = "ArmL", pivot = V(4.349, 9.17, 0) },
		HandL = { parent = "ForeL", pivot = V(4.349, 6.34, 0) },
		Tail = { parent = "Hips", pivot = V(0, 6.812, 1.31) },
		BHips = { parent = "Hips", pivot = V(0, 5.518, 0.603) },
		BChest = { parent = "BHips", pivot = V(0, 6.335, 0.603) },
		BFlapR = { parent = "BChest", pivot = V(-2.044, 8.583, -0.317) },
		BHemR = { parent = "BFlapR", pivot = V(-2.044, 5.313, -0.521) },
		BHeadR = { parent = "BChest", pivot = V(-0.511, 9.707, 0.807) },
		BFlapL = { parent = "BChest", pivot = V(2.044, 8.583, -0.317) },
		BHemL = { parent = "BFlapL", pivot = V(2.044, 5.313, -0.521) },
		BHeadL = { parent = "BChest", pivot = V(0.511, 9.707, 0.807) },
		BTail = { parent = "BHips", pivot = V(0, 5.313, 1.624) },
		CHips = { parent = "BHips", pivot = V(0, 4.244, 1.048) },
		CChest = { parent = "CHips", pivot = V(0, 4.873, 1.048) },
		CFlapR = { parent = "CChest", pivot = V(-1.572, 6.602, 0.341) },
		CHemR = { parent = "CFlapR", pivot = V(-1.572, 4.087, 0.183) },
		CHeadR = { parent = "CChest", pivot = V(-0.393, 7.467, 1.205) },
		CFlapL = { parent = "CChest", pivot = V(1.572, 6.602, 0.341) },
		CHemL = { parent = "CFlapL", pivot = V(1.572, 4.087, 0.183) },
		CHeadL = { parent = "CChest", pivot = V(0.393, 7.467, 1.205) },
		CTail = { parent = "CHips", pivot = V(0, 4.087, 1.834) },
		SeedChest = { parent = "CHips", pivot = V(0, 4.402, 1.231) },
		SeedHead = { parent = "SeedChest", pivot = V(0, 6.03, 1.231) },
		SeedArmR = { parent = "SeedChest", pivot = V(-1.287, 5.832, 1.231) },
		SeedLegR = { parent = "SeedChest", pivot = V(-0.44, 4.402, 1.231) },
		SeedArmL = { parent = "SeedChest", pivot = V(1.287, 5.832, 1.231) },
		SeedLegL = { parent = "SeedChest", pivot = V(0.44, 4.402, 1.231) },
		CShutR = { parent = "CHips", pivot = V(-1.048, 4.248, 0.505) },
		CShutL = { parent = "CHips", pivot = V(1.048, 4.248, 0.505) },
	},
	Seen1 = {
		Hips = { pivot = V(0, 2.7, 0) },
		Chest = { parent = "Hips", pivot = V(0, 3.1, 0) },
		Neck = { parent = "Chest", pivot = V(0, 4.7, 0) },
		Head = { parent = "Neck", pivot = V(0, 4.75, 0) },
		DarkChest = { parent = "Chest", pivot = V(0, 3, 0.02) },
		DarkHead = { parent = "DarkChest", pivot = V(0, 4.75, 0.02) },
		ArmR = { parent = "Chest", pivot = V(-1.36, 4.45, 0) },
		ForeR = { parent = "ArmR", pivot = V(-1.36, 3.55, 0) },
		HandR = { parent = "ForeR", pivot = V(-1.36, 2.45, 0) },
		DarkForeR = { parent = "ForeR", pivot = V(-1.36, 3.55, 0) },
		DarkArmR = { parent = "ArmR", pivot = V(-1.36, 4.3, 0) },
		ArmL = { parent = "Chest", pivot = V(1.36, 4.45, 0) },
		ForeL = { parent = "ArmL", pivot = V(1.36, 3.55, 0) },
		HandL = { parent = "ForeL", pivot = V(1.36, 2.45, 0) },
		DarkForeL = { parent = "ForeL", pivot = V(1.36, 3.55, 0) },
		DarkArmL = { parent = "ArmL", pivot = V(1.36, 4.3, 0) },
		SkirtF = { parent = "Hips", pivot = V(0, 2.6, -0.5) },
		SkirtB = { parent = "Hips", pivot = V(0, 2.6, 0.5) },
		SkirtR = { parent = "Hips", pivot = V(-0.9, 2.6, 0) },
		SkirtL = { parent = "Hips", pivot = V(0.9, 2.6, 0) },
		LegR = { parent = "Hips", pivot = V(-0.5, 2.7, 0) },
		LegL = { parent = "Hips", pivot = V(0.5, 2.7, 0) },
	},
	Seen2 = {
		Hips = { pivot = V(0, 3.645, 0) },
		Chest = { parent = "Hips", pivot = V(0, 4.185, 0) },
		Neck = { parent = "Chest", pivot = V(0, 6.345, 0) },
		Head = { parent = "Neck", pivot = V(0, 6.574, 0) },
		DarkChest = { parent = "Chest", pivot = V(0, 4.05, 0.027) },
		DarkHead = { parent = "DarkChest", pivot = V(0, 6.558, 0.027) },
		ArmR = { parent = "Chest", pivot = V(-1.836, 6.008, 0) },
		ForeR = { parent = "ArmR", pivot = V(-1.836, 4.793, 0) },
		HandR = { parent = "ForeR", pivot = V(-1.836, 3.172, 0) },
		DarkForeR = { parent = "ForeR", pivot = V(-1.836, 4.793, 0) },
		DarkArmR = { parent = "ArmR", pivot = V(-1.836, 5.805, 0) },
		ArmL = { parent = "Chest", pivot = V(1.836, 6.008, 0) },
		ForeL = { parent = "ArmL", pivot = V(1.836, 4.793, 0) },
		HandL = { parent = "ForeL", pivot = V(1.836, 3.172, 0) },
		DarkForeL = { parent = "ForeL", pivot = V(1.836, 4.793, 0) },
		DarkArmL = { parent = "ArmL", pivot = V(1.836, 5.805, 0) },
		Pull2_1 = { parent = "Chest", pivot = V(1.485, 5.258, -0.255) },
		Pull2_2 = { parent = "Pull2_1", pivot = V(2.374, 4.649, -0.699) },
		Pull2_3 = { parent = "Pull2_2", pivot = V(3.209, 4.214, -1.117), tip = V(4.1, 3.898, -1.562) },
		SkirtF = { parent = "Hips", pivot = V(0, 3.51, -0.675) },
		SkirtB = { parent = "Hips", pivot = V(0, 3.51, 0.675) },
		SkirtR = { parent = "Hips", pivot = V(-1.215, 3.51, 0) },
		SkirtL = { parent = "Hips", pivot = V(1.215, 3.51, 0) },
		LegR = { parent = "Hips", pivot = V(-0.675, 3.645, 0) },
		LegL = { parent = "Hips", pivot = V(0.675, 3.645, 0) },
	},
	Seen3 = {
		Hips = { pivot = V(0, 4.995, 0) },
		Chest = { parent = "Hips", pivot = V(0, 5.735, 0) },
		Neck = { parent = "Chest", pivot = V(0, 8.695, 0) },
		Head = { parent = "Neck", pivot = V(0, 9.342, 0) },
		DarkChest = { parent = "Chest", pivot = V(0, 5.55, 0.037) },
		DarkHead = { parent = "DarkChest", pivot = V(0, 9.287, 0.037) },
		ArmR = { parent = "Chest", pivot = V(-2.257, 8.232, 0) },
		ForeR = { parent = "ArmR", pivot = V(-2.257, 6.567, 0) },
		HandR = { parent = "ForeR", pivot = V(-2.257, 3.737, 0) },
		DarkForeR = { parent = "ForeR", pivot = V(-2.257, 6.567, 0) },
		DarkArmR = { parent = "ArmR", pivot = V(-2.257, 7.955, 0) },
		ArmL = { parent = "Chest", pivot = V(2.257, 8.232, 0) },
		ForeL = { parent = "ArmL", pivot = V(2.257, 6.567, 0) },
		HandL = { parent = "ForeL", pivot = V(2.257, 3.737, 0) },
		DarkForeL = { parent = "ForeL", pivot = V(2.257, 6.567, 0) },
		DarkArmL = { parent = "ArmL", pivot = V(2.257, 7.955, 0) },
		Pull1_1 = { parent = "Chest", pivot = V(-2.285, 7.4, -0.491) },
		Pull1_2 = { parent = "Pull1_1", pivot = V(-3.743, 6.221, -1.395) },
		Pull1_3 = { parent = "Pull1_2", pivot = V(-5.172, 5.334, -2.281), tip = V(-6.712, 4.655, -3.236) },
		Pull2_1 = { parent = "Chest", pivot = V(2.238, 7.107, -0.445) },
		Pull2_2 = { parent = "Pull2_1", pivot = V(3.771, 6.041, -1.212) },
		Pull2_3 = { parent = "Pull2_2", pivot = V(5.273, 5.26, -1.963), tip = V(6.894, 4.686, -2.773) },
		Pull6_1 = { parent = "Chest", pivot = V(1.569, 8.142, 0.46) },
		Pull6_2 = { parent = "Pull6_1", pivot = V(3.123, 8.177, -0.658) },
		Pull6_3 = { parent = "Pull6_2", pivot = V(4.646, 8.482, -1.755), tip = V(6.286, 9.086, -2.936) },
		SkirtF = { parent = "Hips", pivot = V(0, 4.81, -0.925) },
		SkirtB = { parent = "Hips", pivot = V(0, 4.81, 0.925) },
		SkirtR = { parent = "Hips", pivot = V(-1.665, 4.81, 0) },
		SkirtL = { parent = "Hips", pivot = V(1.665, 4.81, 0) },
	},
	Seen4 = {
		Hips = { pivot = V(0, 6.885, 0) },
		Chest = { parent = "Hips", pivot = V(0, 7.905, 0) },
		Neck = { parent = "Chest", pivot = V(0, 11.985, 0) },
		Head = { parent = "Neck", pivot = V(0, 13.387, 0) },
		DarkChest = { parent = "Chest", pivot = V(0, 7.65, 0.051) },
		DarkHead = { parent = "DarkChest", pivot = V(0, 13.26, 0.051) },
		ArmR = { parent = "Chest", pivot = V(-3.111, 11.348, 0) },
		ForeR = { parent = "ArmR", pivot = V(-3.111, 9.053, 0) },
		HandR = { parent = "ForeR", pivot = V(-3.111, 4.335, 0) },
		DarkForeR = { parent = "ForeR", pivot = V(-3.111, 9.053, 0) },
		DarkArmR = { parent = "ArmR", pivot = V(-3.111, 10.965, 0) },
		ArmL = { parent = "Chest", pivot = V(3.111, 11.348, 0) },
		ForeL = { parent = "ArmL", pivot = V(3.111, 9.053, 0) },
		HandL = { parent = "ForeL", pivot = V(3.111, 4.335, 0) },
		DarkForeL = { parent = "ForeL", pivot = V(3.111, 9.053, 0) },
		DarkArmL = { parent = "ArmL", pivot = V(3.111, 10.965, 0) },
		Pull1_1 = { parent = "Chest", pivot = V(-3.31, 10.101, -0.776) },
		Pull1_2 = { parent = "Pull1_1", pivot = V(-5.78, 8.094, -2.308) },
		Pull1_3 = { parent = "Pull1_2", pivot = V(-8.247, 6.565, -3.837), tip = V(-10.901, 5.394, -5.482) },
		Pull2_1 = { parent = "Chest", pivot = V(3.259, 9.706, -0.701) },
		Pull2_2 = { parent = "Pull2_1", pivot = V(5.854, 7.892, -1.998) },
		Pull2_3 = { parent = "Pull2_2", pivot = V(8.445, 6.545, -3.294), tip = V(11.239, 5.556, -4.691) },
		Pull3_1 = { parent = "Chest", pivot = V(-2.783, 9.477, 1.263) },
		Pull3_2 = { parent = "Pull3_1", pivot = V(-5.22, 7.806, 2.774) },
		Pull3_3 = { parent = "Pull3_2", pivot = V(-7.653, 6.59, 4.282), tip = V(-10.281, 5.729, 5.912) },
		Pull4_1 = { parent = "Chest", pivot = V(2.605, 8.77, 1.244) },
		Pull4_2 = { parent = "Pull4_1", pivot = V(4.952, 7.342, 2.887) },
		Pull4_3 = { parent = "Pull4_2", pivot = V(7.296, 6.358, 4.528), tip = V(9.833, 5.734, 6.304) },
		Pull5_1 = { parent = "Chest", pivot = V(-2.859, 6.199, 0.917) },
		Pull5_2 = { parent = "Pull5_1", pivot = V(-5.414, 5.638, 1.99) },
		Pull5_3 = { parent = "Pull5_2", pivot = V(-7.964, 5.485, 3.061), tip = V(-10.745, 5.726, 4.229) },
		Pull6_1 = { parent = "Chest", pivot = V(2.334, 11.257, 0.511) },
		Pull6_2 = { parent = "Pull6_1", pivot = V(4.966, 11.309, -1.384) },
		Pull6_3 = { parent = "Pull6_2", pivot = V(7.594, 11.834, -3.276), tip = V(10.421, 12.875, -5.312) },
		SkirtF = { parent = "Hips", pivot = V(0, 6.63, -1.275) },
		SkirtB = { parent = "Hips", pivot = V(0, 6.63, 1.275) },
		SkirtR = { parent = "Hips", pivot = V(-2.295, 6.63, 0) },
		SkirtL = { parent = "Hips", pivot = V(2.295, 6.63, 0) },
	},
	Held1 = {
		BodyA = { pivot = V(0.86, 2.7, 0) },
		HeadA = { parent = "BodyA", pivot = V(0.86, 4.7, 0) },
		ArmA = { parent = "BodyA", pivot = V(2.322, 4.45, 0) },
		LegRA = { pivot = V(0.36, 2.7, 0) },
		LegLA = { pivot = V(1.36, 2.7, 0) },
		BodyB = { pivot = V(-0.86, 2.7, 0) },
		HeadB = { parent = "BodyB", pivot = V(-0.86, 4.7, 0) },
		ArmB = { parent = "BodyB", pivot = V(-2.322, 4.45, 0) },
		LegRB = { pivot = V(-1.36, 2.7, 0) },
		LegLB = { pivot = V(-0.36, 2.7, 0) },
	},
	Held2 = {
		P1 = { pivot = V(0, 2.7, 0) },
		P2 = { pivot = V(0, 2.7, 0) },
		P3 = { pivot = V(0, 2.7, 0) },
		P4 = { pivot = V(0, 2.7, 0) },
		P5 = { pivot = V(0, 2.7, 0) },
	},
	Held3 = {
		Hips = { pivot = V(0, 3.7, 0.5) },
		Chest = { parent = "Hips", pivot = V(0, 6.2, 0.1) },
		Top = { parent = "Chest", pivot = V(0, 6.8, -0.2) },
		ArmR = { parent = "Chest", pivot = V(-1.9, 6.7, -0.1) },
		ForeR = { parent = "ArmR", pivot = V(-3.3, 4, -0.8) },
		ArmL = { parent = "Chest", pivot = V(1.9, 6.7, -0.1) },
		ForeL = { parent = "ArmL", pivot = V(3.3, 4, -0.8) },
		LegR = { parent = "Hips", pivot = V(-0.95, 3.6, 0.5) },
		ShinR = { parent = "LegR", pivot = V(-1.25, 1.9, 0) },
		LegL = { parent = "Hips", pivot = V(0.95, 3.6, 0.5) },
		ShinL = { parent = "LegL", pivot = V(1.25, 1.9, 0) },
	},
	Held4 = {
		Hips = { pivot = V(0, 6.8, 1.2) },
		Chest = { parent = "Hips", pivot = V(0, 10.8, 0.5) },
		Top = { parent = "Chest", pivot = V(0, 13.2, -1.4) },
		ArmR = { parent = "Chest", pivot = V(-3.5, 12, 0.2) },
		ForeR = { parent = "ArmR", pivot = V(-5.9, 7, -1.2) },
		ArmL = { parent = "Chest", pivot = V(3.5, 12, 0.2) },
		ForeL = { parent = "ArmL", pivot = V(5.9, 7, -1.2) },
		LegR = { parent = "Hips", pivot = V(-1.9, 6.6, 1.2) },
		ShinR = { parent = "LegR", pivot = V(-2.3, 3.4, 0.3) },
		LegL = { parent = "Hips", pivot = V(1.9, 6.6, 1.2) },
		ShinL = { parent = "LegL", pivot = V(2.3, 3.4, 0.3) },
	},
	Back1 = {
		Hips = { pivot = V(0, 2.7, 0) },
		Chest = { parent = "Hips", pivot = V(0, 3.1, 0) },
		Head = { parent = "Chest", pivot = V(0, 4.7, 0) },
		ArmR = { parent = "Chest", pivot = V(-1.5, 4.45, 0) },
		ForeR = { parent = "ArmR", pivot = V(-1.5, 3.6, 0) },
		HandR = { parent = "ForeR", pivot = V(-1.5, 2.45, 0) },
		ArmL = { parent = "Chest", pivot = V(1.5, 4.45, 0) },
		ForeL = { parent = "ArmL", pivot = V(1.5, 3.6, 0) },
		HandL = { parent = "ForeL", pivot = V(1.5, 2.45, 0) },
		HerHead = { parent = "Chest", pivot = V(0, 4.1, 0.45) },
		LegR = { parent = "Hips", pivot = V(-0.5, 2.7, 0) },
		ShinR = { parent = "LegR", pivot = V(-0.5, 1.45, 0) },
		FootR = { parent = "ShinR", pivot = V(-0.5, 0.3, 0) },
		LegL = { parent = "Hips", pivot = V(0.5, 2.7, 0) },
		ShinL = { parent = "LegL", pivot = V(0.5, 1.45, 0) },
		FootL = { parent = "ShinL", pivot = V(0.5, 0.3, 0) },
	},
	Back2 = {
		Hips = { pivot = V(0, 2.7, 0) },
		Chest = { parent = "Hips", pivot = V(0, 3.1, 0) },
		Head = { parent = "Chest", pivot = V(0, 4.7, 0) },
		ArmR = { parent = "Chest", pivot = V(-1.5, 4.45, 0) },
		ForeR = { parent = "ArmR", pivot = V(-1.5, 3.6, 0) },
		HandR = { parent = "ForeR", pivot = V(-1.5, 2.45, 0) },
		ArmL = { parent = "Chest", pivot = V(1.5, 4.45, 0) },
		ForeL = { parent = "ArmL", pivot = V(1.5, 3.6, 0) },
		HandL = { parent = "ForeL", pivot = V(1.5, 2.45, 0) },
		Her1 = { parent = "Chest", pivot = V(0, 3.35, 0.42) },
		Her2 = { parent = "Her1", pivot = V(0, 4.1, 0.42) },
		HerChest = { parent = "Her2", pivot = V(0, 4.85, 0.42) },
		HerNeck = { parent = "HerChest", pivot = V(0, 6.37, 0.42) },
		HerHead = { parent = "HerNeck", pivot = V(0, 6.65, 0.42) },
		HerArmR = { parent = "HerChest", pivot = V(-1.088, 6.21, 0.42) },
		HerForeR = { parent = "HerArmR", pivot = V(-1.088, 5.629, 0.42) },
		HerLowR = { parent = "HerForeR", pivot = V(-1.088, 4.995, 0.42) },
		HerHandR = { parent = "HerLowR", pivot = V(-1.088, 4.402, 0.42) },
		HerArmL = { parent = "HerChest", pivot = V(1.088, 6.21, 0.42) },
		HerForeL = { parent = "HerArmL", pivot = V(1.088, 5.629, 0.42) },
		HerLowL = { parent = "HerForeL", pivot = V(1.088, 4.995, 0.42) },
		HerHandL = { parent = "HerLowL", pivot = V(1.088, 4.402, 0.42) },
		LegR = { parent = "Hips", pivot = V(-0.5, 2.7, 0) },
		ShinR = { parent = "LegR", pivot = V(-0.5, 1.45, 0) },
		FootR = { parent = "ShinR", pivot = V(-0.5, 0.3, 0) },
		LegL = { parent = "Hips", pivot = V(0.5, 2.7, 0) },
		ShinL = { parent = "LegL", pivot = V(0.5, 1.45, 0) },
		FootL = { parent = "ShinL", pivot = V(0.5, 0.3, 0) },
	},
	Back3 = {
		Hips = { pivot = V(0, 2.7, 0) },
		Chest = { parent = "Hips", pivot = V(0, 3.1, 0) },
		Head = { parent = "Chest", pivot = V(0, 4.7, 0) },
		ArmR = { parent = "Chest", pivot = V(-1.5, 4.45, 0) },
		ForeR = { parent = "ArmR", pivot = V(-1.5, 3.6, 0) },
		HandR = { parent = "ForeR", pivot = V(-1.5, 2.45, 0) },
		ArmL = { parent = "Chest", pivot = V(1.5, 4.45, 0) },
		ForeL = { parent = "ArmL", pivot = V(1.5, 3.6, 0) },
		HandL = { parent = "ForeL", pivot = V(1.5, 2.45, 0) },
		Her1 = { parent = "Chest", pivot = V(0, 3.35, 0.42) },
		Her2 = { parent = "Her1", pivot = V(0, 4.03, 0.42) },
		Her3 = { parent = "Her2", pivot = V(0, 4.71, 0.42) },
		Her4 = { parent = "Her3", pivot = V(0, 5.39, 0.42) },
		Her5 = { parent = "Her4", pivot = V(0, 6.07, 0.42) },
		HerChest = { parent = "Her5", pivot = V(0, 6.75, 0.42) },
		HerNeck = { parent = "HerChest", pivot = V(0, 8.878, 0.42) },
		HerHead = { parent = "HerNeck", pivot = V(0, 9.27, 0.42) },
		HerArmR = { parent = "HerChest", pivot = V(-1.523, 8.654, 0.42) },
		HerForeR = { parent = "HerArmR", pivot = V(-1.523, 7.075, 0.42) },
		HerLowR = { parent = "HerForeR", pivot = V(-1.523, 5.529, 0.42) },
		HerHandR = { parent = "HerLowR", pivot = V(-1.523, 4.087, 0.42) },
		HerArmL = { parent = "HerChest", pivot = V(1.523, 8.654, 0.42) },
		HerForeL = { parent = "HerArmL", pivot = V(1.523, 7.075, 0.42) },
		HerLowL = { parent = "HerForeL", pivot = V(1.523, 5.529, 0.42) },
		HerHandL = { parent = "HerLowL", pivot = V(1.523, 4.087, 0.42) },
		LegR = { parent = "Hips", pivot = V(-0.5, 2.7, 0) },
		ShinR = { parent = "LegR", pivot = V(-0.5, 1.45, 0) },
		FootR = { parent = "ShinR", pivot = V(-0.5, 0.3, 0) },
		LegL = { parent = "Hips", pivot = V(0.5, 2.7, 0) },
		ShinL = { parent = "LegL", pivot = V(0.5, 1.45, 0) },
		FootL = { parent = "ShinL", pivot = V(0.5, 0.3, 0) },
	},
	Back4 = {
		Hips = { pivot = V(0, 2.7, 0) },
		Chest = { parent = "Hips", pivot = V(0, 3.1, 0) },
		Head = { parent = "Chest", pivot = V(0, 4.7, 0) },
		ArmR = { parent = "Chest", pivot = V(-1.5, 4.45, 0) },
		ForeR = { parent = "ArmR", pivot = V(-1.5, 3.6, 0) },
		HandR = { parent = "ForeR", pivot = V(-1.5, 2.45, 0) },
		ArmL = { parent = "Chest", pivot = V(1.5, 4.45, 0) },
		ForeL = { parent = "ArmL", pivot = V(1.5, 3.6, 0) },
		HandL = { parent = "ForeL", pivot = V(1.5, 2.45, 0) },
		Her1 = { parent = "Chest", pivot = V(0, 3.5, 0.42) },
		Her2 = { parent = "Her1", pivot = V(0, 4.75, 0.42) },
		Her3 = { parent = "Her2", pivot = V(0, 6, 0.42) },
		Her4 = { parent = "Her3", pivot = V(0, 7.25, 0.42) },
		Her5 = { parent = "Her4", pivot = V(0, 8.5, 0.42) },
		Her6 = { parent = "Her5", pivot = V(0, 9.75, 0.42) },
		Her7 = { parent = "Her6", pivot = V(0, 11, 0.42) },
		Her8 = { parent = "Her7", pivot = V(0, 12.25, 0.42) },
		HerChest = { parent = "Her8", pivot = V(0, 13.5, 0.42) },
		HerNeck = { parent = "HerChest", pivot = V(0, 16.35, 0.42) },
		HerHead = { parent = "HerNeck", pivot = V(0, 16.875, 0.42) },
		HerArmR = { parent = "HerChest", pivot = V(-2.04, 16.05, 0.42) },
		HerForeR = { parent = "HerArmR", pivot = V(-2.04, 12.727, 0.42) },
		HerLowR = { parent = "HerForeR", pivot = V(-2.04, 9.623, 0.42) },
		HerHandR = { parent = "HerLowR", pivot = V(-2.04, 6.724, 0.42) },
		HerArmL = { parent = "HerChest", pivot = V(2.04, 16.05, 0.42) },
		HerForeL = { parent = "HerArmL", pivot = V(2.04, 12.727, 0.42) },
		HerLowL = { parent = "HerForeL", pivot = V(2.04, 9.623, 0.42) },
		HerHandL = { parent = "HerLowL", pivot = V(2.04, 6.724, 0.42) },
		LegR = { parent = "Hips", pivot = V(-0.5, 2.7, 0) },
		ShinR = { parent = "LegR", pivot = V(-0.5, 1.45, 0) },
		FootR = { parent = "ShinR", pivot = V(-0.5, 0.3, 0) },
		LegL = { parent = "Hips", pivot = V(0.5, 2.7, 0) },
		ShinL = { parent = "LegL", pivot = V(0.5, 1.45, 0) },
		FootL = { parent = "ShinL", pivot = V(0.5, 0.3, 0) },
	},
}

return AmariaRig
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaClips', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the movements of Amaria's corrupted people. The text of one of them is only read once the first of its kind and stage is seen.
-- Dependencies: CreatureClips, AmariaText<Kind><Stage>. Made by tools/amaria/mkclips.py; do not edit.
-- Public: of(who) -> { book, frames[clip], walk, fades }: walk = studs a second at which the clip Walk was made; fades[part] = seconds into the clip Die from and to which that part goes (Body: what has no name of its own). 60 pictures a second.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any

type Info = { names: { string }, frames: { [string]: number }, walk: number, fades: { [string]: { number } } }
local INFO: { [string]: Info } = {
	Known1 = {
		names = { "Hips", "Chest", "FlapR", "HemR", "HeadR", "FlapL", "HemL", "HeadL", "ArmR", "ForeR", "HandR", "ArmL", "ForeL", "HandL", "Tail", "LegR", "ShinR", "FootR", "LegL", "ShinL", "FootL" },
		frames = { Idle = 324, Strike = 191, Hit = 44, Die = 129, Walk = 66 }, walk = 4,
		fades = { Body = { 1.25, 2.15 } },
	},
	Known2 = {
		names = { "Hips", "Chest", "FlapR", "HemR", "HeadR", "FlapL", "HemL", "HeadL", "ArmR", "ForeR", "HandR", "ArmL", "ForeL", "HandL", "Tail", "LegR", "ShinR", "FootR", "LegL", "ShinL", "FootL" },
		frames = { Idle = 324, Strike = 212, Hit = 49, Die = 143, Walk = 79 }, walk = 4.4,
		fades = { Body = { 1.48, 2.38 } },
	},
	Known3 = {
		names = { "Hips", "Chest", "FlapR", "HemR", "HeadR", "FlapL", "HemL", "HeadL", "ArmR", "ForeR", "HandR", "ArmL", "ForeL", "HandL", "Tail", "BHips", "BChest", "BFlapR", "BHemR", "BHeadR", "BFlapL", "BHemL", "BHeadL", "BTail" },
		frames = { Idle = 324, Strike = 238, Hit = 55, Die = 226, Walk = 106 }, walk = 3.2,
		fades = { Body = { 1.98, 2.53 }, B = { 2.97, 3.77 } },
	},
	Known4 = {
		names = { "Hips", "Chest", "FlapR", "HemR", "HeadR", "FlapL", "HemL", "HeadL", "ArmR", "ForeR", "HandR", "ArmL", "ForeL", "HandL", "Tail", "BHips", "BChest", "BFlapR", "BHemR", "BHeadR", "BFlapL", "BHemL", "BHeadL", "BTail", "CHips", "CChest", "CFlapR", "CHemR", "CHeadR", "CFlapL", "CHemL", "CHeadL", "CTail", "SeedChest", "SeedHead", "SeedArmR", "SeedLegR", "SeedArmL", "SeedLegL", "CShutR", "CShutL" },
		frames = { Idle = 360, Walk = 132, Strike = 258, Hit = 60, Die = 444 }, walk = 3.2,
		fades = { Body = { 2.15, 2.75 }, B = { 3.35, 3.9 }, C = { 6.7, 7.35 }, Child = { 0.9, 0.92 } },
	},
	Seen1 = {
		names = { "Hips", "Chest", "Neck", "Head", "DarkChest", "DarkHead", "ArmR", "ForeR", "HandR", "DarkForeR", "DarkArmR", "ArmL", "ForeL", "HandL", "DarkForeL", "DarkArmL", "SkirtF", "SkirtB", "SkirtR", "SkirtL", "LegR", "LegL" },
		frames = { Idle = 378, Strike = 150, Hit = 44, Die = 311, Walk = 69 }, walk = 4,
		fades = { Body = { 3.48, 4.96 }, Strands = { 2.44, 3.4 } },
	},
	Seen2 = {
		names = { "Hips", "Chest", "Neck", "Head", "DarkChest", "DarkHead", "ArmR", "ForeR", "HandR", "DarkForeR", "DarkArmR", "ArmL", "ForeL", "HandL", "DarkForeL", "DarkArmL", "Pull2_1", "Pull2_2", "Pull2_3", "SkirtF", "SkirtB", "SkirtR", "SkirtL", "LegR", "LegL" },
		frames = { Idle = 378, Strike = 168, Hit = 49, Die = 344, Walk = 83 }, walk = 4,
		fades = { Body = { 3.85, 5.49 }, Strands = { 2.71, 3.77 } },
	},
	Seen3 = {
		names = { "Hips", "Chest", "Neck", "Head", "DarkChest", "DarkHead", "ArmR", "ForeR", "HandR", "DarkForeR", "DarkArmR", "ArmL", "ForeL", "HandL", "DarkForeL", "DarkArmL", "Pull1_1", "Pull1_2", "Pull1_3", "Pull2_1", "Pull2_2", "Pull2_3", "Pull6_1", "Pull6_2", "Pull6_3", "SkirtF", "SkirtB", "SkirtR", "SkirtL" },
		frames = { Idle = 378, Strike = 221, Hit = 55, Die = 386, Walk = 110 }, walk = 3,
		fades = { Body = { 4.32, 6.16 }, Strands = { 3.04, 4.23 } },
	},
	Seen4 = {
		names = { "Hips", "Chest", "Neck", "Head", "DarkChest", "DarkHead", "ArmR", "ForeR", "HandR", "DarkForeR", "DarkArmR", "ArmL", "ForeL", "HandL", "DarkForeL", "DarkArmL", "Pull1_1", "Pull1_2", "Pull1_3", "Pull2_1", "Pull2_2", "Pull2_3", "Pull3_1", "Pull3_2", "Pull3_3", "Pull4_1", "Pull4_2", "Pull4_3", "Pull5_1", "Pull5_2", "Pull5_3", "Pull6_1", "Pull6_2", "Pull6_3", "SkirtF", "SkirtB", "SkirtR", "SkirtL" },
		frames = { Idle = 420, Walk = 138, Strike = 240, Hit = 60, Die = 420 }, walk = 2.61,
		fades = { Body = { 4.7, 6.7 }, Strands = { 3.3, 4.6 } },
	},
	Held1 = {
		names = { "BodyA", "HeadA", "ArmA", "LegRA", "LegLA", "BodyB", "HeadB", "ArmB", "LegRB", "LegLB" },
		frames = { Idle = 360, Walk = 69, Strike = 156, Hit = 48, Die = 264 }, walk = 4,
		fades = { Body = { 2.8, 4.4 } },
	},
	Held2 = {
		names = { "P1", "P2", "P3", "P4", "P5" },
		frames = { Idle = 360, Walk = 78, Strike = 174, Hit = 48, Die = 276 }, walk = 3.2,
		fades = { Body = { 2.8, 4.4 } },
	},
	Held3 = {
		names = { "Hips", "Chest", "Top", "ArmR", "ForeR", "ArmL", "ForeL", "LegR", "ShinR", "LegL", "ShinL" },
		frames = { Idle = 378, Strike = 215, Hit = 55, Die = 353, Walk = 96 }, walk = 2.44,
		fades = { Edge = { 2.76, 3.59 }, Body = { 3.22, 4.14 } },
	},
	Held4 = {
		names = { "Hips", "Chest", "Top", "ArmR", "ForeR", "ArmL", "ForeL", "LegR", "ShinR", "LegL", "ShinL" },
		frames = { Idle = 420, Walk = 156, Strike = 234, Hit = 60, Die = 384 }, walk = 2.73,
		fades = { Edge = { 3, 3.9 }, Body = { 3.5, 4.5 }, Two = { 5.4, 6.2 } },
	},
	Back1 = {
		names = { "Hips", "Chest", "Head", "ArmR", "ForeR", "HandR", "ArmL", "ForeL", "HandL", "HerHead", "LegR", "ShinR", "FootR", "LegL", "ShinL", "FootL" },
		frames = { Idle = 360, Walk = 60, Strike = 150, Hit = 48, Die = 252 }, walk = 4.4,
		fades = { Body = { 3.4, 4.2 }, Lost = { 0.9, 1.5 }, Coat = { 1.2, 2.2 } },
	},
	Back2 = {
		names = { "Hips", "Chest", "Head", "ArmR", "ForeR", "HandR", "ArmL", "ForeL", "HandL", "Her1", "Her2", "HerChest", "HerNeck", "HerHead", "HerArmR", "HerForeR", "HerLowR", "HerHandR", "HerArmL", "HerForeL", "HerLowL", "HerHandL", "LegR", "ShinR", "FootR", "LegL", "ShinL", "FootL" },
		frames = { Idle = 360, Walk = 66, Strike = 168, Hit = 48, Die = 252 }, walk = 4,
		fades = { Body = { 3.4, 4.2 }, Lost = { 0.9, 1.5 }, Coat = { 1.2, 2.2 } },
	},
	Back3 = {
		names = { "Hips", "Chest", "Head", "ArmR", "ForeR", "HandR", "ArmL", "ForeL", "HandL", "Her1", "Her2", "Her3", "Her4", "Her5", "HerChest", "HerNeck", "HerHead", "HerArmR", "HerForeR", "HerLowR", "HerHandR", "HerArmL", "HerForeL", "HerLowL", "HerHandL", "LegR", "ShinR", "FootR", "LegL", "ShinL", "FootL" },
		frames = { Idle = 360, Walk = 78, Strike = 186, Hit = 48, Die = 252 }, walk = 3.6,
		fades = { Body = { 3.4, 4.2 }, Lost = { 0.9, 1.5 }, Coat = { 1.2, 2.2 } },
	},
	Back4 = {
		names = { "Hips", "Chest", "Head", "ArmR", "ForeR", "HandR", "ArmL", "ForeL", "HandL", "Her1", "Her2", "Her3", "Her4", "Her5", "Her6", "Her7", "Her8", "HerChest", "HerNeck", "HerHead", "HerArmR", "HerForeR", "HerLowR", "HerHandR", "HerArmL", "HerForeL", "HerLowL", "HerHandL", "LegR", "ShinR", "FootR", "LegL", "ShinL", "FootL" },
		frames = { Idle = 360, Rest = 480, Rise = 168, Walk = 144, Strike = 216, Hit = 60, Die = 336 }, walk = 4.17,
		fades = { Body = { 5, 5.6 }, Lost = { 1.05, 1.65 }, Coat = { 4.6, 5.6 } },
	},
}

local AmariaClips = {}
local open: { [string]: any } = {}

function AmariaClips.of(who: string): any
	local found = open[who]
	if not found then
		local info = INFO[who]
		found = { book = CLIPS.open(info.names, require(ReplicatedStorage:WaitForChild("AmariaText" .. who)) :: any), frames = info.frames, walk = info.walk, fades = info.fades }
		open[who] = found
	end
	return found
end

return AmariaClips
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaTextKnown1', class = 'ModuleScript', source = [=[
-- The movements of Known1, packed for CreatureClips. Made by tools/amaria/mkclips.py; do not edit. AmariaClips opens it.
return {
	Idle = { "RQEVAAAABAAEAAAAAAAAAAAAaQAAAAAA5gDhAAAAAAAO/0QBAAAAAAAAAAAAAAAAAABuAPf/AgAAAOYACwAEAAAARAEAAAAAAAABAAQAAAAAANkAAAAAAGkAhAAAAAAA4QBo/wAAAABEAdkAAAAAAAIABAAAAAAAAADF/wAAeAAAAPL/AADwAAAAjv8AAEQBAADF/wAAAwAEAAAAAAAH/wAAAAB4AOsAAAAAAPAA2f4AAAAARAEH/wAAAAAEAAYAAAAAADj+Q/4GAEgA8v/AAwAAfgAb/voD8f/bAG76G/0gABEBmPuc+ycARAE4/kP+BgAFAAQAAAAAAAAAOwAAAHgAAAAOAAAA8AAAAHIAAABEAQAAOwAAAAYABAAAAAAA+f8AAAAAeAAOAAAAAADwABb/AAAAAEQB+f8AAAAABwAGAAAAAAA4/kP+BgBIAPL/wAMAAH4AG/76A/H/2wBu+hv9IAARAZj7nPsnAEQBOP5D/gYACAAGAAAAAABU+wAA5/BEAAD3AADt738AdvgAADvw5QBDAAAAQ/IYAR//AADt8UQBVPsAAOfwCQAGAAAAAABxHAAAeRBIAGAfAAALEo4Arx0AACMR6wBaGAAASQ4hAQEaAAAsD0QBcRwAAHkQCgABAAAAAAAAAAAAAAALAAYAAAAAAGT4AADJDzsABvcAABIQgACG+wAADQ/EAFcAAAC2DfcA5/4AACMORAFk+AAAyQ8MAAYAAAAAAHgeAABy7kUAJB8AABXumwBmGgAAnvDTAE8YAAC98RYBwRsAAOXvRAF4HgAAcu4NAAEAAAAAAAAAAAAAAA4AAQAAAAAAAAAAAAAADwAEAAAAAADPAwAAWf94AM8DAABs//AAzwMAAEP/RAHPAwAAWf8QAAUAAAAAAOX3AAD//0YAifcAAP//vgDl9wAA//82AeX3AAD//0QB5fcAAP//EQAEAAAAAABOBPX/pwB4AE4E/f/Z//AATgTr/74BRAFOBPX/pwASAAEAAAAAAM8DAACnABMAAQAAAAAA5fcAAAEAFAAEAAAAAABOBAsAWf94AE4EEgCN/vAATgQAAHMARAFOBAsAWf8=" },
	Strike = { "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" },
	Hit = { "LQAVAAAACAAIAAAAAAAAAAAAAQCtAYMAowADADMIrQJBAwQA/Qj0ApYDBwBjCL4CVQMNAPEEjwHrASQAfAAlAC4ALAAAAAAAAAAAAAAAAAAAAAEA+f8GABUAAwDf/xkAZgAFANv/GwBxAAoA5v8UAFAADwDu/w8ANwAlAP7/AQAFACwAAAAAAAAAAQAJAAAAAAAeAQAAAAABAKIBwQACAAMA1gS4AyQABgBbCv0DUwAIAEoLiANQAAwA6AllAjAAEwAABqABFAAmAIcBIAAAACwAHgEAAAAAAgADAAAAAAAAAAAAAAASAAAAj/4AACwAAAAAAAAAAwAHAAAAAAC3/gAAAAACAK/4AAAAAAYAJ+gAAAAACQAr5wAAAAAUAODzAAAAACgAR/4AAAAALAC3/gAAAAAEAAoAAAAAAAAAAAAAAAEAlf12AP7/AgDH+KcB6P8DAEX1TAO5/wUAyffaBo//BwBA++kIq/8LABX/Ugjx/xQArf4ZBPX/KgD+/wsAAAAsAAAAAAAAAAUAAwAAAAAAAAAAAAAAEgAAAHEBAAAsAAAAAAAAAAYABwAAAAAAt/4AAAAAAgBN+QAAAAAGADDrAAAAAAoAQesAAAAAFABn9QAAAAAqAJ7+AAAAACwAt/4AAAAABwAKAAAAAAAAAAAAAAABAJX9dgD+/wIAx/inAej/AwBF9UwDuf8FAMn32gaP/wcAQPvpCKv/CwAV/1II8f8UAK3+GQT1/yoA/v8LAAAALAAAAAAAAAAIAAwAAAAAAFT7AADn8AEAo/wAAKPwAgBPAAAAdfADACUGAABs8QQAsQ4AAPf0BgBUEgAAGPUJADgTAADG9Q8A1A8AAM/2EgCkCQAATvQcABUBAADm8ScA9fsAAP7wLABU+wAA5/AJAAwAAAAAAHEcAAB5EAEAQhsAAMsPAgC2FwAA0Q0DAHsRAABjCgQACAcAAFwEDwAFBwAAYQQQALUIAABjBREAQgwAAHwHEwC5DwAAegkbAOMWAAB1DSUAfhsAAPUPLABxHAAAeRAKAAEAAAAAAAAAAAAAAAsACQAAAAAAVPsAABkPAQA8/AAAeA8DAE4CAADvDwYAzw4AAPYKCgA4DwAAAgoQAJ8FAABzDRYAqgEAAFoOJgDp+wAADQ8sAFT7AAAZDwwACgAAAAAAcRwAAIfvAQCSGwAAC/ACABcZAAB18QQAKBEAAM71BgAIBwAApPsKAAYHAACi+w8AWhEAAJ/1EwBSFQAAbfMiADQbAAA18CwAcRwAAIfvDQABAAAAAAAAAAAAAAAOAAQAAAAAAAAAAAAAAAYA0PUAAAAAJwC1/wAAAAAsAAAAAAAAAA8ABwAAAAAAzwMAAFn/AQDoAgAAb/8DALP9AACH/wQA1PwAAIb/EACuAAAAh/8pAD0EAABZ/ywAAwQAAFj/EAAIAAAAAADl9wAA//8DAOb3AACu/wUApe8AAEr/CQC77AAAVv8NAKDtAACQ/xEAJ/EAALb/JQDC8QAA+P8sAIb0AAD//xEABwAAAAAATgT1/6cAAwA3Aob9VP0FAOQJeP0i/QwA2A2K/qH+EwAKCvT+QP8qAF4I7f+lACwAegfx/6gAEgADAAAAAADPAwAApwAHANkEAAD1ACwAzwMAAKcAEwACAAAAAADl9wAAAQAsAOX3AAABABQABQAAAAAATgQLAFn/AwAN+4D9CPwIAHf7of0w/BUAogAf/xT+LABOBAsAWf8=" },
	Die = { "ggAVAAAADwAOAAAAAAAAAAAADAAAAAAA1P8SAAAAAABJABYAAAAAAMH/GQAAAAAAfQAdAAAAAACL/yEAAAAAAGQAJAAAAAAAd/8oAAAAAAB5ACwAAAAAAJ//MADc/wAARgA0AGv/AADW/08AUPoAAAAAcQCW+gAAAACBAG36AAAAAAAAAAAAAAAADAACAAAAAAASAP3/AAAAABYAAwAAAAAAGQD7/wAAAAAdAAUAAAAAACEA/P8AAAAAJQADAAAAAAAoAPv/AAAAACwABAAAAAAAMAD9/wAAAAA1AAAA/v8AAFgAAADx/wAAgQAAAO//AAABABAAAAAAAAAAAAAAAAwALAAAAAAAEgC3/wAAAAAWAD8AAAAAABkAg/8AAAAAHQB1AAAAAAAhAJz/AAAAACQAiQAAAAAAKACH/wAAAAAsAGEAAAAAADEAgP8AAAAANQBY/gAAAABDAPr3AAAAAE4AqfMAAAAAVgBR9AAAAACBAMHzAAAAAAIABAAAAAAAAAAAAAAAGQAAACn/AAAlAAAAjvsAAIEAAACI+wAAAwAGAAAAAAAAAAAAAAAwAOsAAAAAADwA2ggAAAAATgDnFwAAAABqAKsWAAAAAIEAuRcAAAAABAAHAAAAAAAAAAAAAAAxAFL/AAAAAD4Ac/gAAAAATQCM7wAAAABUAJXvAAAAAGMATfAAAAAAgQBT7wAAAAAFAAQAAAAAAAAAAAAAABkAAADXAAAAJQAAAHIEAACBAAAAeAQAAAYABgAAAAAAAAAAAAAAMADrAAAAAAA8ANoIAAAAAE4A5xcAAAAAagCrFgAAAACBALkXAAAAAAcABwAAAAAAAAAAAAAAMQBS/wAAAAA+AHP4AAAAAE0AjO8AAAAAVACV7wAAAABjAE3wAAAAAIEAU+8AAAAACAAMAAAAAAAJBQAAjugMANoGWACP6BMAdwoOAb3nGACPDg8CqOEcAHkUTAP53CAApRzbAyncJABlJC4EyN8oAMwqGwM26CwAxi4cAqDxLwASME8B9vU1AGMwOQE394EAYzA8ATb3CQALAAAAAAC5DAAATh4SAAYNAADgHhUAaw8AACUjGQC0FgAAYC0eAG8iAADZNyIAjykAAGw+JQDTKwAAtUMoAN4qAAAjSCwAOycAAPFKMQDOJAAAbUuBALgkAABvSwoAAQAAAAAAAAAAAAAACwAKAAAAAAAJBQAAchcMANsGq/9xFxMAnwr4/ucXGADxDwX+YRscAFAXZP2PHSEAiyGk/H8cJQCfJtv8+xgsACwqHP47DjAAoypn/t0KgQCwKoj+dAoMAAkAAAAAALkMAACy4RIA6QwAAF3hFQB0DgAA0d4dALoYAABe0yIAmB4AAMTMJwCxIQAA5sMrAMcgAACovzIAKR8AAEO+gQAoHwAAQr4NAAEAAAAAAAAAAAAAAA4ABAAAAAAAAAAAAAAAOwCsAQAAAABXALkEAAAAAIEABAUAAAAADwAHAAAAAADPAwAAWf80AIYEAABU/zgA6AcAAFr/SgAiEgAAV/9SAHYTAABW/2IAjhIAAFf/gQBQEwAAVv8QAAcAAAAAAOX3AAD//zQAnPcAAP//NgBw8wAA//9GAFfmAAD8/1AAdOIAAPv/XwDA4wAA+/+BAM3iAAD7/xEABAAAAAAATgT1/6cANAB1BPT/1gBIAFAO4v+rAIEAnA/g/6wAEgAHAAAAAADPAwAApwAyAGkEAAChADgAoAcAAKoASQC8EQAAqQBRAJITAACqAGEAihIAAKkAgQBQEwAAqgATAAkAAAAAAOX3AAABADIAUPcAAAEANACo9QAAAQA3AA30AAABADsA2O4AAAIASAAx5QAABQBQAHTiAAAFAF8AwOMAAAUAgQDN4gAABQAUAAQAAAAAAE4ECwBZ/zYAuAUQACL/TABPDyAAVP+BAJwPIABU/w==" },
	Walk = { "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" },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaTextKnown2', class = 'ModuleScript', source = [=[
-- The movements of Known2, packed for CreatureClips. Made by tools/amaria/mkclips.py; do not edit. AmariaClips opens it.
return {
	Idle = { "RQEVAAAABAAFAAAAAAAAAAAAaQAAAAAA5gDhAAAAAAAO/0QBAAAAAAAAAAAAAAEAAABiAPL/AgAAANoADQAGAAAAOAEDAAEAAABEAQAAAQAAAAEABAAAAAAA2QAAAAAAaQCEAAAAAADhAGj/AAAAAEQB2QAAAAAAAgAEAAAAAAAAAMX/AAB4AAAA8v8AAPAAAACO/wAARAEAAMX/AAADAAQAAAAAAAf/AAAAAHgA6wAAAAAA8ADZ/gAAAABEAQf/AAAAAAQABgAAAAAAOP5D/gYASADy/8ADAAB+ABv++gPx/9sAbvob/SAAEQGY+5z7JwBEATj+Q/4GAAUABAAAAAAAAAA7AAAAeAAAAA4AAADwAAAAcgAAAEQBAAA7AAAABgAEAAAAAAD5/wAAAAB4AA4AAAAAAPAAFv8AAAAARAH5/wAAAAAHAAYAAAAAADj+Q/4GAEgA8v/AAwAAfgAb/voD8f/bAG76G/0gABEBmPuc+ycARAE4/kP+BgAIAAYAAAAAAFT7AADn8EQAAPcAAO3vfwB2+AAAO/DlAEMAAABD8hgBH/8AAO3xRAFU+wAA5/AJAAYAAAAAAHEcAAB5EEgAYB8AAAsSjgCvHQAAIxHrAFoYAABJDiEBARoAACwPRAFxHAAAeRAKAAEAAAAAAAAAAAAAAAsABgAAAAAAZPgAAMkPOwAG9wAAEhCAAIb7AAAND8QAVwAAALYN9wDn/gAAIw5EAWT4AADJDwwABgAAAAAAeB4AAHLuRQAkHwAAFe6bAGYaAACe8NMATxgAAL3xFgHBGwAA5e9EAXgeAABy7g0AAQAAAAAAAAAAAAAADgABAAAAAAAAAAAAAAAPAAQAAAAAAM8DAABZ/3gAzwMAAGz/8ADPAwAAQ/9EAc8DAABZ/xAABQAAAAAA5fcAAP//RgCJ9wAA//++AOX3AAD//zYB5fcAAP//RAHl9wAA//8RAAQAAAAAAE4E9f+nAHgATgT9/9n/8ABOBOv/vgFEAU4E9f+nABIAAQAAAAAAzwMAAKcAEwABAAAAAADl9wAAAQAUAAQAAAAAAE4ECwBZ/3gATgQSAI3+8ABOBAAAcwBEAU4ECwBZ/w==" },
	Strike = { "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" },
	Hit = { "MgAVAAAACAAIAAAAAAAAAAAAAQBiAWwAhgADAHQHagLxAgQA4QjqAooDBwC2CNsCeAMPANUEhgHgASkAZQAeACYAMQAAAAAAAAAAAAAAAAAAAAEA+f8GABYAAwDY/x4AegAEAND/JACSAAcA0f8jAI8ADgDl/xUAUwAmAPz/AwAMADEAAAAAAAAAAQAKAAAAAAAeAQAAAAABAIoBnwACAAMAOwRhAx0ABQDgBxoEQQAHAKsK8QNUAAoANQs9A0kAEABWCBcCIwAWAMsFjAESACsAcwEaAAAAMQAeAQAAAAACAAMAAwAAAAAAAAAAABQAAACO/gAAMQAAAAAAAAAAAAAAAAAAABwABQAAAP//MQAAAAAAAAADAAcAAAAAALf+AAAAAAIArPkAAAAABgDR6QAAAAAJALrmAAAAABcATvQAAAAALQBc/gAAAAAxALf+AAAAAAQACgADAAAAAAAAAAAAAQAA/mAA/v8DAPz1wwLJ/wQARvVfBKL/BwA0+n0Inf8LAE3+wQji/w8AWP/3Bvf/FgCm/igE9f8vAP7/CQAAADEAAAAAAAAAAAAAAAAAAAAVAAoAAAAAADEAAAAAAAAABQADAAMAAAAAAAAAAAAUAAAAcgEAADEAAAAAAAAAAAAAAAAAAAAcAPv/AAD//zEAAAAAAAAABgAHAAAAAAC3/gAAAAACAC/6AAAAAAYAlOwAAAAACQAR6gAAAAAYAEj2AAAAAC8Ao/4AAAAAMQC3/gAAAAAHAAoAAwAAAAAAAAAAAAEAAP5gAP7/AwD89cMCyf8EAEb1XwSi/wcANPp9CJ3/CwBN/sEI4v8PAFj/9wb3/xYApv4oBPX/LwD+/wkAAAAxAAAAAAAAAAAAAAAAAAAAFQD2/wAAAAAxAAAAAAAAAAgADQAAAAAAVPsAAOfwAQBk/AAArfACAGH/AABw8AMAIgQAAO/wBACwCgAAFfMFAL0PAAD19AgAMBMAAFL1DgCLEQAAl/YRAKUPAADU9hQAswkAAFT0HwAxAQAA7PErAA/8AAAB8TEAVPsAAOfwCQALAAAAAABxHAAAeRABAHwbAADsDwIApBgAAFQOAwC1EwAAngsEACgMAABhBwUABQcAAGAEEQAFBwAAYAQUAFgOAACxCBwAjhUAALoMJwDlGgAAog8xAHEcAAB5EAoAAQAAAAAAAAAAAAAACwALAAAAAABU+wAAGQ8CABf+AADuDwQAogQAAFwPBgCKDAAAFQwHAAYPAADrCgsAQA8AAAoKDQCDDAAA9AoSAG4FAACCDRsAmAAAAIQOLACp+wAAEg8xAFT7AAAZDwwADAAAAAAAcRwAAIfvAQC8GwAA8u8DAJEWAADa8gUA1Q4AABr3BgDPCQAA/fkHAAcHAACj+wsABgcAAKH7DAALCAAABfsPAKwOAAAj9xMA9xMAACz0IgA/GgAAu/AxAHEcAACH7w0AAQAAAAAAAAAAAAAADgAEAAAAAAAAAAAAAAAHAJv1AAAAACkAa/8AAAAAMQAAAAAAAAAPAAgAAAAAAM8DAABZ/wEA0wIAAGv/BADG+gAAaf8GAGD5AABc/w0AlPsAAG7/FABT/gAAdf8uAOMCAABZ/zEAHQMAAFn/EAAEAAAAAADl9wAA//8iAC33AADy/y0AQ/cAAP7/MQDl9wAA//8RAAQAAAAAAE4E9f+nAAQAdgRh/Rv9DgDcBof+pP4xAP8E9f+nABIAAwAAAAAAzwMAAKcACQDNBAAA8gAxAM8DAACnABMAAgAAAAAA5fcAAAEAMQDl9wAAAQAUAAQAAAAAAE4ECwBZ/wQAVPpF/cD7HgAPAn7/lP4xAE4ECwBZ/w==" },
	Die = { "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" },
	Walk = { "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" },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaTextKnown3', class = 'ModuleScript', source = [=[
-- The movements of Known3, packed for CreatureClips. Made by tools/amaria/mkclips.py; do not edit. AmariaClips opens it.
return {
	Idle = { "RQEYAAAABQAFAAAAAAAAAAAAWgAAAAAA/QDSAAAAAAAy/yEBAAAAAF7/RAEAAAAAAAAAAAAAAQAAAGQA7f8DAAAA3AASAAgAAABAAQIAAQAAAEQBAAABAAAAAQAFAAAAAADZAAAAAABTANcAAAAAAMsAVP8AAAAAQwHVAAAAAABEAdkAAAAAAAIABAAEAAAAAADF/wAAeAAAAPL/AADwAAAAjv8AAEQBAADF/wAAAAASAAAA/v9tAAIAAAAAAOUAIgAAAPz/RAESAAAA/v8DAAQAAAAAAAf/AAAAAHgA6wAAAAAA8ADZ/gAAAABEAQf/AAAAAAQACAAEAAAAOP5D/gYAPgAAADYDAABqAAr/cwT3/5wAgfw0AvH/3QBs+vr8IgAJAUP7ivsqADoBs/2A/QwARAE4/kP+BgAAAAQAAAAAAHgAAQAAAAAA8AAIAAAAAABEAQQAAAAAAAUABAAEAAAAAAA7AAAAeAAAAA4AAADwAAAAcgAAAEQBAAA7AAAAAADu/wAA/v9tAP7/AAAAAOUA3v8AAPz/RAHu/wAA/v8GAAQAAAAAAPn/AAAAAHgADgAAAAAA8AAW/wAAAABEAfn/AAAAAAcACAAEAAAAOP5D/gYAPgAAADYDAABqAAr/cwT3/5wAgfw0AvH/3QBs+vr8IgAJAUP7ivsqADoBs/2A/QwARAE4/kP+BgAAAPz/AAAAAHgA//8AAAAA8AD4/wAAAABEAfz/AAAAAAgABwAAAAAAVPsAAOfwOgBI9wAA++9pAFH3AAD976QAg/sAAPPw4AAYAAAANvIIAQMAAAAw8kQBVPsAAOfwCQAHAAAAAABxHAAAeRA8ADQfAAD0EXQA1h4AAMERvQCLGgAAdg/uAFEYAABEDhkBghkAAOkORAFxHAAAeRAKAAEAAAAAAAAAAAAAAAsABwAAAAAAZPgAAMkPMADg9gAAGhBhAOP4AACtD7kA+f8AANMN4QAhAAAAxw0cAbH7AAACD0QBZPgAAMkPDAAGAAAAAAB4HgAAcu44AFsfAAD37XIANh0AAB7vvwCGGAAAn/HoANoYAABy8UQBeB4AAHLuDQABAAAAAAAAAAAAAAAOAAEAAAAAAAAAAAAAAA8AAQAAAAAAAAAAAAAAEAAEAAQAAADZAAAAAABuAG8AAAAAAOYAc/8AAAAARAHZAAAAAAAAAAAA///8/3gAAAAAAP//8AAAAAEAAgBEAQAA///8/xEABAAEAAAAAADk/wAAeAAAAMD/AADwAAAAef8AAEQBAADk/wAAAAAGAAAA//9nAAkAAAD//98AIAAAAPz/RAEGAAAA//8SAAQAAAAAAAf/AAAAAHgATwAAAAAA8ACv/wAAAABEAQf/AAAAABMACAAEAAAAOP5D/gYAPgAAADYDAABqAAr/cwT3/5wAgfw0AvH/3QBs+vr8IgAJAUP7ivsqADoBs/2A/QwARAE4/kP+BgAAAAIAAAAAAHgAAwAAAAAA8AAHAAAAAABEAQIAAAAAABQABAAEAAAAAAAcAAAAeAAAAEAAAADwAAAAhwAAAEQBAAAcAAAAAAD6/wAA//9nAPf/AAD//98A4P8AAPz/RAH6/wAA//8VAAQAAAAAAID/AAAAAHgA4P8AAAAA8ADO/wAAAABEAYD/AAAAABYACAAEAAAAOP5D/gYAPgAAADYDAABqAAr/cwT3/5wAgfw0AvH/3QBs+vr8IgAJAUP7ivsqADoBs/2A/QwARAE4/kP+BgAAAP7/AAAAAHgA/f8AAAAA8AD5/wAAAABEAf7/AAAAABcAAQAAAAAAAAAAAAAA" },
	Strike = { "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" },
	Hit = { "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" },
	Die = { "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" },
	Walk = { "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" },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaTextKnown4', class = 'ModuleScript', source = [=[
-- The movements of Known4, packed for CreatureClips. Made by tools/amaria/mkclips.py; do not edit. AmariaClips opens it.
return {
	Idle = { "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" },
	Walk = { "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" },
	Strike = { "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" },
	Hit = { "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" },
	Die = { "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" },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaTextSeen1', class = 'ModuleScript', source = [=[
-- The movements of Seen1, packed for CreatureClips. Made by tools/amaria/mkclips.py; do not edit. AmariaClips opens it.
return {
	Idle = { "ewEWAAAABQAGAAAAAAAAAML7ZAAAAAAAbf3cAAAAAADu+jUBAAAAADv6egEAAAAAwvsAAPX/+/8AAEMA2v/3/wAAhADp/wAAAADzACQA9v8AADEBHgD+/wAAegH1//v/AAABAAgAAAAAAB//kAqQCjsArv/2BeMGZQDC/w0FKgaQAJn/zAaPB/QAWP7pDgYOHgEa/gkQ7A5JAWv+jg6+DXoBH/+QCpAKAgAGAAAAAAB09Q0BVfNMAGv1nQCe+IgAbfWyAJz3AAGB9XcBX+47AYD1cwGM7noBdPUNAVXzAwAIAAAAAAAV8irw8vVDANHyd/ZG+XQA1/K/9mz5sQBG8ozxrfb8ABHxKurN8i0B8fCI6XnyZwHB8QDuz/R6ARXyKvDy9QQAAQAAAAAAAAAAAAAABQALAAUAAAB05Y7t6+s5ALzooP8l8F0A2unuCErwfABn6lgMiu6aAHHqqQqY670AXeknA5jn9gAL5UTxb+MaAaHiaOjG4zkBH+IT5a3lVwEo43rmY+h6AXTlju3r6wAAFgD//+3/eAANAAAA7f/wAB4A/v/s/2gBGQD//+3/egEWAP//7f8GAAYAAAAAALr1nAKa4EwAofUuAsXliACl9UMCyOQAAdb1AgPJ2zsB1fX/AvTbegG69ZwCmuAHAAEAAAAAAJojAAAAAAgAAQAAAAAAAAAAAAAACQABAAAAAAAAAAAAAAAKAAEAAAAAAAAAAAAAAAsAFwAAAAAAWd9MB5MRDAAs4EYH2xEbAEjnaATwDCQAeOztA1INLgCf9LEDUBA2AJn3SwQ/FUEA4/euBGoXfADj964EbBeIAHH20wTGFpAAi/DDBQkWmgBw6PQG7xSqAC7g1gc1E8kAft79BoQQ2ADT104H8Q4VAU3X+wUhDB4Bidm+BTYMKQGk3kMFhgwzAR/fgATXCj4BB9+VAjcGWwEM3yUDkwdkASHfpAQuC24BSt+1BiYQegFZ30wHkxEMAAEAAAAAAGAbAAAAAA0AAQAAAAAAAAAAAAAADgABAAAAAAAAAAAAAAAPAAEAAAAAAAAAAAAAABAABQAAAAAAHgEJAD4EeAAeAQYAuALwAB4BDACABWgBHgELAL0EegEeAQkAPgQRAAUAAAAAAOL+9/8+BHgA4v76/7gC8ADi/vT/gAVoAeL+9f+9BHoB4v73/z4EEgAFAAAAAAAAAAAAIQN4AAAAAAATAPAAAAAAAKMFYAEAAAAAiAR6AQAAAAAhAxMABQAAAAAAAAAAAFwFeAAAAAAATwLwAAAAAADeB2ABAAAAAMMGegEAAAAAXAUUAAUAAAAAAAAAAABiBVsAAAAAAGwG0wAAAAAAWgItAQAAAACKAnoBAAAAAGIFFQAFAAAAAAAAAAAAegVaAAAAAACHBtIAAAAAAGECKQEAAAAAaAJ6AQAAAAB6BQ==" },
	Strike = { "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" },
	Hit = { "LQAWAAAABwAIAAAAAAAAAML7AQDXAPr/LfwDACIE7v/T/QYAcgTu//v9DwBCAvL/4/wqAAQAAADE+ywAAAAAAML7AAAAAPv/AAABAAAA+v8PAAMAAAD0/0oABQAAAOv/UgAKAAAA5/87ABIAAADx/yMAKQAAAPv/AQAsAAAA+/8AAAEACwAAAAAAH/+QCpAKAQDs/wsLeQkCAAACBgxFBwMA1QTdDHwFBQCmCj0NIgUGANQMQw1IBQcA7w03DX8FCgCCDdsMXwYSALcG/gvgByQAJgDECi8KLAAf/5AKkAoCAAcAAAAAAHT1DQFV8wEAfPbbAJP0AwCR+kcAevkGAPT6PQDy+Q8APPiRAK32KgB59QwBW/MsAHT1DQFV8wMACQAAAAAAFfIq8PL1AQAh8fvxhPYDAKzulfjK+QUAE/Ms+Y/6BwDU9mL4Y/oLAJr4w/Uo+RQA0vR586j3KQAn8jzw+/UsABXyKvDy9QQAAQAAAAAAAAAAAAAABQAKAAMAAABQ51P4rOkBABHnxPbQ6wMAE+jo74T1BAB06sfut/YGABXvgO5E9gkA4/AJ8ODzDQBW723y4PATALXrN/Te7iYAr+cB+BXqLABQ51P4rOkAABYA///t/wQACgACAPn/LAAWAP//7f8GAAwAAAAAALr1nAKa4AEAdfVnAqfjAgBH9AsCHOoDAJzx2QHR7wQAIO0yAmDxBgC85D4DO/EHAKLirwOA8AoAHuKdBAftDQAu5cUEGuoSAJzr+QPX5yMA//PwArvhLAC69ZwCmuAHAAgAAAAAAJojAAAAAAEAKiAAAAAAAwByEgAAAAAEAMAQAAAAAAcACxIAAAAADQBdGQAAAAAjAF8iAAAAACwAmiMAAAAACAABAAAAAAAAAAAAAAAJAAEAAAAAAAAAAAAAAAoAAQAAAAAAAAAAAAAACwAKAAAAAABjCEMB/RIBAI0G4wAjEQMA7PzE/8kJBQCD9DX/zAgGAJrx+v4HCQcAQ/DS/oEJCgCx8a7+rAsSAD78kP++DiMAXgbsAFYSLABjCEMB/RIMAAgAAAAAAGAbAAAAAAEAtRgAAAAAAwAgDgAAAAAFAL8MAAAAAAoA8RAAAAAADwArFAAAAAAmAO8aAAAAACwAYBsAAAAADQABAAAAAAAAAAAAAAAOAAEAAAAAAAAAAAAAAA8AAQAAAAAAAAAAAAAAEAAEAAAAAAAAAAAAPgQEAFH/IQD5AQoASAMzAJsCLAAAAAAAPgQRAAQAAAAAAAAAAAA+BAQAZP0aAPkBDwACABwAHQMsAAAAAAA+BBIAAwAAAAAAAAAAACEDBAB3+wgA3AAsAAAAAAAhAxMAAwAAAAAAAAAAAFwFBAB3+xwAFwMsAAAAAABcBRQABwAAAAAAAAAAADcEAgBj/Q8A7gIEAI33AgD4AQYA4PX7/wMCDAAa9+v/5QITAGn68/9SAywAmf70/zcEFQAFAAAAAAAAAAAARgQDAM0DNQAtAggAywM1AEYCFwBIAR0AlQMsAAAAAABGBA==" },
	Die = { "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" },
	Walk = { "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" },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaTextSeen2', class = 'ModuleScript', source = [=[
-- The movements of Seen2, packed for CreatureClips. Made by tools/amaria/mkclips.py; do not edit. AmariaClips opens it.
return {
	Idle = { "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" },
	Strike = { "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" },
	Hit = { "MgAZAAAABwAIAAAAAAAAAML7AQCxAPv/GvwDAMED7v+i/QUAkQTu/wr+EgAgAvL/0vwwAAEAAADC+zEAAAAAAML7AAAAAPn/AAABAAAA+P8RAAMAAADx/1sABAAAAOz/bAAHAAAA4P9qAA8AAADk/zsAKQAAAPj/BQAxAAAA+f8AAAEACgAAAAAAH/+QCpAKAQDG//UKqQkDAOsDqAzoBQUARAkzDRkFBwBFDUENVwUJAB4OHA3IBQ0ASQydDN0GFAC8Bv4L3wcoACsAxQotCjEAH/+QCpAKAgAHAAAAAAB09Q0BVfMBAE724wBb9AMAGPpUAOn4BQAb+zoAIPoSABP4mAB89i8AePUNAVrzMQB09Q0BVfMDAAoAAAAAABXyKvDy9QEASvGq8Wj2AwCq7uH3VPkEAI3vLvlF+gcA2/W9+IT6CwCC+H72g/kPAJ73yfSX+BYA2/SG86/3LgAk8jjw+vUxABXyKvDy9QQAAQAAAAAAAAAAAAAABQAKAAQAAABQ51P4rOkBABrnC/dt6wMAmufH8FP0BABj6QLvlfYHAInvke4Z9gsA1PCk8BLzEABC7t3yavAXAE3rofRa7isAnecQ+ALqMQBQ51P4rOkAAB4A///m/wQADgACAPb/JQAcAP//5/8xAB4A///m/wYADAAAAAAAuvWcAprgAQCE9XACHuMDAJ/y3gFn7gQAF+//ASPxBgDi5u0Ce/EHAO/jYgMP8QkA7eEPBGDvDACi4sIEGOwQADfnhgR46RUAG+zwA3rnKABP9OEChuExALr1nAKa4AcACAAAAAAAmiMAAAAAAQDFIAAAAAADAAkUAAAAAAQA/BAAAAAABwBZEQAAAAAOABQZAAAAACcAYCIAAAAAMQCaIwAAAAAIAAEAAAAAAAAAAAAAAAkAAQAAAAAAAAAAAAAACgABAAAAAAAAAAAAAAALAAsAAAAAAGMIQwH9EgEA4gbzAHYRAwCC/uD/owoEACf6lv8ACQYAPPMc/9sIBwAI8ez+JAkJAEjwvP41Cg0A1PPE/tYMFAA1/I//uw4nAGAG7QBXEjEAYwhDAf0SDAAIAAAAAABgGwAAAAABAC0ZAAAAAAMAWQ8AAAAABAABDQAAAAAIAPoNAAAAAA8AnxMAAAAAKgDkGgAAAAAxAGAbAAAAAA0AAQAAAAAAAAAAAAAADgABAAAAAAAAAAAAAAAPAAEAAAAAAAAAAAAAABAACgAAAAAAuO4/BJ7XAQA27j4D+9cDAGfr5P2z2QUAauZw+DTXBwBG4n/0U9QJACnhy/MQ0w0AYeIT9l7SFACC5+/7mNQpAOTtWAMy1zEAuO4/BJ7XEQAHAAAAAABGDd7/rxoCAGIPEgKdHAQArBHkBEEeBwAkExAG+R8PAG0RpQMPHykAnQ0kABUbMQBGDd7/rxoSAAcAAAAAAOwM3v/wGQIAwQ4YAgUcBQBGEYcFoB4IAA4SAQbaHxgAHQ8NAsUcLwDxDOL/9xkxAOwM3v/wGRMABAAAAAAAAAAAAD4EBADP/h8AAAILAEUDMwCWAjEAAAAAAD4EFAAEAAAAAAAAAAAAPgQEACr9GQAAAhEA+/8cACEDMQAAAAAAPgQVAAMAAAAAAAAAAAAhAwUAb/sIANgAMQAAAAAAIQMWAAMAAAAAAAAAAABcBQUAb/scABMDMQAAAAAAXAUXAAcAAAAAAAAAAAA3BAIADf0JAB4DBACG9wIA/wEGAPj1/P/5AQwAYPfy/7oCEwCR+vf/NwMxAEz/+v83BBgABAAAAAAAAAAAAEYEBAARBDQAAAIlAGIACgAPBDEAAAAAAEYE" },
	Die = { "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" },
	Walk = { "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" },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaTextSeen3', class = 'ModuleScript', source = [=[
-- The movements of Seen3, packed for CreatureClips. Made by tools/amaria/mkclips.py; do not edit. AmariaClips opens it.
return {
	Idle = { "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" },
	Strike = { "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" },
	Hit = { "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" },
	Die = { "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" },
	Walk = { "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" },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaTextSeen4', class = 'ModuleScript', source = [=[
-- The movements of Seen4, packed for CreatureClips. Made by tools/amaria/mkclips.py; do not edit. AmariaClips opens it.
return {
	Idle = { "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" },
	Walk = { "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" },
	Strike = { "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" },
	Hit = { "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" },
	Die = { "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" },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaTextBack1', class = 'ModuleScript', source = [=[
-- The movements of Back1, packed for CreatureClips. Made by tools/amaria/mkclips.py; do not edit. AmariaClips opens it.
return {
	Idle = { "aQEQAAAAAQAGAAAAAAAAAAAAAAAAAOb/AABGAPL/6/8AAJQA+P/f/wAA8gAOAO3/AABFAQkA3/8AAGgBAADm/wAAAQAHAAAAAABN+QAAAAA0AAH46/9RAYQAovrz/z4BvwDN+AUArv/uABn4FgCV/jgBovoNAML+aAFN+QAAAAACAAkAAAAAAPv2AAAAADAAmPU2+of/YABQ8Er4DP+EAFbuP/oz/6oAT/Gn/tj/4wB6+LUFVgAKAez4yAdvADsB5vaDBWUAaAH79gAAAAADAAUAAAAAAAAAAAAAAHMAe/4AAAAA6wBfAQAAAABYAXYAAAAAAGgBAAAAAAAABAABAAAAAAAAAAAAAAAFAAEAAAAAAAAAAAAAAAYABQAAAAAA8gAAAAAAagASAQAAAADiAFn+AAAAAFoBlQAAAAAAaAHyAAAAAAAHAAEAAAAAAAAAAAAAAAgAAQAAAAAAAAAAAAAACQAJAAAAAACuB6D2kQArALoEPv0aAG0AP/zBCEIAkwDY+CMLoAC3AGb4DAmKAOQA1fvOAQ8AIgHgAyD3RQBIATUH3fShAGgBrgeg9pEACgAHAAAAAACsEQAA6/4vANMOAAAbAIQAKhQAACAAtACsEQAA6/7jAKoOAAC+/TkBDhQAALn9aAGsEQAA6/4LAAoAAAAAAHjbAADp/yUACeEAAP7/PwAV4AAABgB5APfWAAAIAJcAIdcAAPj/2gBe4QAA4v/0AFbgAADZ/y0BQNcAAL7/SwFL1wAAz/9oAXjbAADp/wwABgAAAAAAPhOu/yABOwCFEBQAr/+OAOkV+f8WAOwAKxBn/3wCQwHFFU3/LAJoAT4Trv8gAQ0ABwAAAAAArBEAABUBLwCqDgAAQgKFAA4UAABHArYAfhEAAAYB5ADVDgAA4P84ASoUAADg/2gBrBEAABUBDgAKAAAAAAB42wAAFwAlAE7hAAAeAD8Ad+AAACcAeQBA1wAAQgCXAEvXAAAxANkACeEAAAIA8wAV4AAA+v8tAffWAAD4/0sBIdcAAAgAaAF42wAAFwAPAAYAAAAAAD4TUgDg/jsAUBCdAHj9jwDFFbMA1P3sAF8Q7/9FAEIB6RUHAOr/aAE+E1IA4P4=" },
	Walk = { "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" },
	Strike = { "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" },
	Hit = { "MQAQAAAABgAHAAAAAAAAAAAAAgAFAgAAAAAEABMFAAAAAAgAlgUAAAAAFADeAgAAAAAwAFwAAAAAAAAAAADh/wAAAQAAAOH/CgAEAAAA2P9RAAYAAADQ/1wACwAAAMf/TwATAAAAzv8wADAAAADf/wYAAQALAAAAAABN+QAAAAABALf59QAMAAMAfPzqBSoABAB8/h4IGQAGANACHgnN/wgAaAbrCI3/CgDlB0IIff8OAE8HVQaj/xQAcAOWBOD/GgBUAJkD/v8wAIP6lAAGAAIACQAAAAAA2PQAAAAAAgCr8QAAAAAEAEnuAAAAAAYAbPEAAAAACQAo9wAAAAAOAGv6AAAAABMAaPkAAAAAGwDx9gAAAAAwAEj1AAAAAAMABwAAAAAAAAAAAAAAAgCk/QAAAAAIAOTrAAAAAAoAoOkAAAAADgCH6gAAAAAZAMD0AAAAADAAIv4AAAAABAAHAAAAAAAAAAAAAAACAFwCAAAAAAgAHBQAAAAACgBgFgAAAAAOAHkVAAAAABkAQAsAAAAAMADeAQAAAAAFAAEAAAAAAAAAAAAAAAYABwAAAAAAAAAAAAAAAgBZ/gAAAAAIAOXxAAAAAAsAL/AAAAAAEQDK8gAAAAAaAG/4AAAAADAAsf4AAAAABwAHAAAAAAAAAAAAAAACAOMBAAAAAAgAHBAAAAAACgDvEQAAAAAPAJsQAAAAABkAAQkAAAAAMAB+AQAAAAAIAAEAAAAAAAAAAAAAAAkACQAAAAAAAAAAAAAAAQCZAQAAAAADAGAJAAAAAAQAPQwAAAAABQBMDAAAAAALAFcEAAAAABAA+gAAAAAAHQB9AQAAAAAwADkAAAAAAAoABQAAAAAAXRMAAOv+BQBmEwAA4/4LAKkWAADh/hQAgxYAAOX+MADjEwAA6v4LAAgAAAAAAA7YAADl/wEAQNYAAOH/BAC3yQAAxv8GAIrFAAC6/wkAscIAALP/DgDIxAAAuv8aANHMAADP/zAA7NUAAOH/DAAGAAAAAAAXFaX/IwEDALccgf8vAQYAWyJk/zwBDAD7ImD/QAElADQZkv8qATAAbhaf/yUBDQAFAAAAAABdEwAAFQEIAFccAAAIAQ4AWxwAAA0BHwBnFwAAEgEwAEoUAAAVAQ4ABgAAAAAADtgAABsABAD21QAANAAJAOLNAABKAA4Ai8wAAEYAHAD20QAALwAwAL3WAAAfAA8ABAAAAAAAFxVbAN3+BABODW0A1f4RADQVgADM/jAALRVfANz+" },
	Die = { "/QAQAAAACgAHAAAAAAAAAAAADAAAAAAAAAATAPT9AAAAAB4Aa/8AAAAAKgC7AAAAAABFANr/AAAAAJ4AAABvAAAAugAAAMoFAADOAAAA0QgAAPwAAADuCAAAAAAAAOb/AAATAAAA4f/4/zIAAAC+/8H/WAAAAMP/wP+AAAAA///A//gAAAAAAMD//AAAAAAAwP8BAA8AAAAAAE35AAAAAAwAMPkAAAAAFADg9QAAAAApAO3yAAAAADcAVvAAAAAAUwDe8AAAAABgAG70AAAAAHYAHf4AAAAAgQBoAgAAAACWAG4EAAAAAKAASgSnAfL/rQAXA1MH0//CAAAAXBIAAM0AAADLFQAA/AAAADoWAAACAAwAAAAAANj0AAAAABIAsPMAAAAAMQAn6gAAAABTAE7qAAAAAGEADfAAAAAAfwBBAgAAAACTAGwFAAAAAJ0AAgVDAfP/qACzATwH5//CADj1URtdAs0AUPNSIFQD/AAU8/IgdgMDAAEAAAAAAAAAAAAAAAQAAQAAAAAAAAAAAAAABQABAAAAAAAAAAAAAAAGAAEAAAAAAAAAAAAAAAcAAQAAAAAAAAAAAAAACAABAAAAAAAAAAAAAAAJAAcACwAAAAAAAAAAACQAwAAAAAAAMgDyBgAAAABNAHIXAAAAAFkAlxoAAAAA0QCdGgAAAAD8AJ0aAAAAAAAAAAAAAAAANgAAAPr/AABDAAAA2P8AAFMAAACC/wMAZgAAAAj/HgBzAAAAzv5BAIAAAAC6/mQAngD+/7r+cAC+AOD/tP5WANsA1v+z/k8A/ADW/7P+TwAKAAwAAAAAAKwRAADr/gwAixIAAOv+GQA3IQAA5v4gAMAkAADn/ioAwCMAAOz+NgDCIQAA7/5VAPkgAADv/mQAwRsAAPD+dQChEAAA8P59ADYJAADw/rcATwoAALr//AAWCwAAXQALABAAAAAAAHjbAADp/wsAutoAAOj/DwCt1QAA4v8aAMvBAACz/x8AAL0AAJ7/JACDvAAAl/8sANPBAACm/zMAd8YAALT/UwC3xwAAt/9dAJ/MAADE/2gAt9YAANr/dAAD5wAA8f97AAL0AAD8/30A5/cAAP3/9QD89wAA3P78APz3AADc/gwACwAAAAAAPhOu/yABDQCgFKj/IgEdAA8hWP9KASgAzx5V/00BNgC4GHP/PQFZAAUXfP83AXAA1gq7/x0BfgDh/u//EgGpAHL+0P0MAdQA/fwA9/wA/AD9/AD3/AANAAoAAAAAAKwRAAAVAQ0AThIAABUBFgDiFAAAGAEwAPUTAAAlAVIAEBQAACYBYgCnDwAAIAFyAC0GAAAYAXwAMP0AABMBuwDs+wAAvwD8AEv7AACLAA4ADgAAAAAAeNsAABcADQDW2gAAFwAaAH/TAAAdACoANsoAACoANQCgxwAALABTAEnIAAAqAF0AQM0AACEAaACA1wAAEgBzAKnmAAAFAHkA8fEAAAAAewAT9wAA//+AAOf3AAD///gA+/cAAN7+/AD79wAA3v4PAAkAAAAAAD4TUgDg/hIAfxVVAN/+MQDcJIgAzf5XACQkggDQ/m0A2xhMAOT+fQDiChEA7/6pAE0L9f0f/9QAuQwx97P//AC5DDH3s/8=" },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaTextBack2', class = 'ModuleScript', source = [=[
-- The movements of Back2, packed for CreatureClips. Made by tools/amaria/mkclips.py; do not edit. AmariaClips opens it.
return {
	Idle = { "aQEcAAAAAQAGAAAAAAAAAAAAAAAAAOb/AABGAPL/6/8AAJQA+P/f/wAA8gAOAO3/AABFAQkA3/8AAGgBAADm/wAAAQAHAAAAAABr+gAAAAA0AB757v9RAYQAwPv1/z8BvwDq+QQArv/uADf5EwCV/jgBwPsLAMH+aAFr+gAAAAACAAkAAAAAAE/wAAAAADAA8O4++jr/YACy6Vn4pf6EALznTPrm/qoAreqp/sb/4wDP8a4FogAKAUHywAfXADsBPfB8Ba4AaAFP8AAAAAADAAUAAAAAAAAAAAAAAHMAe/4AAAAA6wBfAQAAAABYAXYAAAAAAGgBAAAAAAAABAABAAAAAAAAAAAAAAAFAAEAAAAAAAAAAAAAAAYABQAAAAAA8gAAAAAAagASAQAAAADiAFn+AAAAAFoBlQAAAAAAaAHyAAAAAAAHAAEAAAAAAAAAAAAAAAgAAQAAAAAAAAAAAAAACQAEAAAAAAA6FgAAAAB4AI8VAAAAAPAA5RYAAAAAaAE6FgAAAAAKAAQAAAAAAIj5AAAAAHgAivgAAAAA8ADV+QAAAABoAYj5AAAAAAsABQAAAAAArPgAAAAAeADu9AAAAADBAN31AAAAADABQfkAAAAAaAGs+AAAAAAMAAEAAAAAAAAAAAAAAA0ACQAAAAAAr/On9hj/LwA58QT+xf9vAGnr4QhzAZYAGun2CgACvAD96FMIhgHzAI3s5/7V/ygBd/GH9ur+TgGP8/n06/5oAa/zp/YY/w4ABwAAAAAAixMAAAAASwCuDgAAAACHAGALAAAAALkA1QsAAAAAMQGBEwAAAABjAbQTAAAAAGgBixMAAAAADwAGAAAAAABZAwAAAAA+AKkBAAAAAJ8A6fwAAAAA2QBE/QAAAABRAQsDAAAAAGgBWQMAAAAAEAABAAAAAAAAAAAAAAARAAEAAAAAAAAAAAAAABIABwAAAAAAPhsAAAAAZQCVFAAAAACXAFAUAAAAANcACBgAAAAAHQFiHAAAAABPAWMcAAAAAGgBPhsAAAAAEwAGAAAAAAAfAwAAAABXAPP+AAAAAJgArPwAAAAA1AD//QAAAAA8ARcDAAAAAGgBHwMAAAAAFAABAAAAAAAAAAAAAAAVAAEAAAAAAAAAAAAAABYABwAAAAAArBEAAOv+LwDTDgAAGwCEACoUAAAgALQArBEAAOv+4wCqDgAAvv05AQ4UAAC5/WgBrBEAAOv+FwAKAAAAAAB42wAA6f8lAAnhAAD+/z8AFeAAAAYAeQD31gAACACXACHXAAD4/9oAXuEAAOL/9ABW4AAA2f8tAUDXAAC+/0sBS9cAAM//aAF42wAA6f8YAAYAAAAAAD4Trv8gATsAhRAUAK//jgDpFfn/FgDsACsQZ/98AkMBxRVN/ywCaAE+E67/IAEZAAcAAAAAAKwRAAAVAS8Aqg4AAEIChQAOFAAARwK2AH4RAAAGAeQA1Q4AAOD/OAEqFAAA4P9oAawRAAAVARoACgAAAAAAeNsAABcAJQBO4QAAHgA/AHfgAAAnAHkAQNcAAEIAlwBL1wAAMQDZAAnhAAACAPMAFeAAAPr/LQH31gAA+P9LASHXAAAIAGgBeNsAABcAGwAGAAAAAAA+E1IA4P47AFAQnQB4/Y8AxRWzANT97ABfEO//RQBCAekVBwDq/2gBPhNSAOD+" },
	Walk = { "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" },
	Strike = { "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" },
	Hit = { "MQAcAAAABgAHAAAAAAAAAAAAAgAFAgAAAAAEABMFAAAAAAgAlgUAAAAAFADeAgAAAAAwAFwAAAAAAAAAAADh/wAAAQAAAOH/CgAEAAAA2P9RAAYAAADQ/1wACwAAAMf/TwATAAAAzv8wADAAAADf/wYAAQALAAAAAABr+gAAAAABANT69QAKAAMAmv3qBRwABACZ/x4IBwAGAO0DHgm4/wgAhAfqCHn/CgACCUAIa/8OAGwIVAaV/xQAjQSWBNb/GgByAZkD9v8wAKH7lAAFAAIACQAAAAAAMO4AAAAAAgAI6wAAAAAEAK3nAAAAAAYAyeoAAAAACQB88AAAAAAOALzzAAAAABMAuvIAAAAAGwBG8AAAAAAwAJ/uAAAAAAMABwAAAAAAAAAAAAAAAgCk/QAAAAAIAOTrAAAAAAoAoOkAAAAADgCH6gAAAAAZAMD0AAAAADAAIv4AAAAABAAHAAAAAAAAAAAAAAACAFwCAAAAAAgAHBQAAAAACgBgFgAAAAAOAHkVAAAAABkAQAsAAAAAMADeAQAAAAAFAAEAAAAAAAAAAAAAAAYABwAAAAAAAAAAAAAAAgBZ/gAAAAAIAOXxAAAAAAsAL/AAAAAAEQDK8gAAAAAaAG/4AAAAADAAsf4AAAAABwAHAAAAAAAAAAAAAAACAOMBAAAAAAgAHBAAAAAACgDvEQAAAAAPAJsQAAAAABkAAQkAAAAAMAB+AQAAAAAIAAEAAAAAAAAAAAAAAAkABgAAAAAAOhYAAAAAAwDHFAAAAAAIAD0QAAAAAAwAiw8AAAAAHABLEwAAAAAwAK0VAAAAAAoAAQAAAAAATfkAAAAACwAHAAAAAAAS9wAAAAACAOX1AAAAAAgACu0AAAAACgDn6wAAAAAPALvsAAAAABkAd/EAAAAAMAAk9gAAAAAMAAEAAAAAAAAAAAAAAA0ACQAAAAAAMO4AAAAAAQDF7wAAAAADAIX3AAAAAAQAY/oAAAAABQBy+gAAAAALAH/yAAAAABAAJ+8AAAAAHQCp7wAAAAAwAGjuAAAAAA4ADQAAAAAAmQ8AAAAAAQBbEAAAAAACAGcSAAAAAAQACxkAAAAABwBeJAAAAAAIADonAAAAAAkAHykAAAAACwAGKgAAAAAOAM4oAAAAABQA8yEAAAAAGACWHQAAAAAtAO8SAAAAADAA0hEAAAAADwABAAAAAAAAAAAAAAAQAAEAAAAAAAAAAAAAABEAAQAAAAAAAAAAAAAAEgAKAAAAAABsGAAAAAABAPwYAAAAAAMAvBwAAAAABwDUJwAAAAAJAF4rAAAAAAwA8CsAAAAAEAC4KQAAAAAYAMsiAAAAAC4AmxoAAAAAMAASGgAAAAATAAEAAAAAAAAAAAAAABQAAQAAAAAAAAAAAAAAFQABAAAAAAAAAAAAAAAWAAUAAAAAAF0TAADr/gUAZhMAAOP+CwCpFgAA4f4UAIMWAADl/jAA4xMAAOr+FwAIAAAAAAAO2AAA5f8BAEDWAADh/wQAt8kAAMb/BgCKxQAAuv8JALHCAACz/w4AyMQAALr/GgDRzAAAz/8wAOzVAADh/xgABgAAAAAAFxWl/yMBAwC3HIH/LwEGAFsiZP88AQwA+yJg/0ABJQA0GZL/KgEwAG4Wn/8lARkABQAAAAAAXRMAABUBCABXHAAACAEOAFscAAANAR8AZxcAABIBMABKFAAAFQEaAAYAAAAAAA7YAAAbAAQA9tUAADQACQDizQAASgAOAIvMAABGABwA9tEAAC8AMAC91gAAHwAbAAQAAAAAABcVWwDd/gQATg1tANX+EQA0FYAAzP4wAC0VXwDc/g==" },
	Die = { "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" },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaTextBack3', class = 'ModuleScript', source = [=[
-- The movements of Back3, packed for CreatureClips. Made by tools/amaria/mkclips.py; do not edit. AmariaClips opens it.
return {
	Idle = { "aQEfAAAAAQAGAAAAAAAAAAAAAAAAAOb/AABWAPH/5/8AAKsA/v/k/wAABAEPAOn/AABbAQMA4/8AAGgBAADm/wAAAQAKAAAAAAAS9wAAAAAsALz16P8pAVUA1/bh/6oBgwBl+O3/QwGrAHz3/P9DAN0AwPUXAOj+BAGd9h8AW/41AWH4FACz/lwBnvcGAKf/aAES9wAAAAACAAsAAAAAAH3nAAAAACkApOb5+vz+TgAF4474RP5wAJ3f/vgq/owAOt8l+7b+rQBS4hP/x//dAIPoCwXxAPwAuulRB0wBIAFy6E4HXwFIAUDnEATNAGgBfecAAAAAAwAFAAAAAADuCAAAAABiAEYHAAAAANoA9QkAAAAAMAFQCgAAAABoAe4IAAAAAAQAAQAAAAAAAAAAAAAABQABAAAAAAAAAAAAAAAGAAUAAAAAAN8JAAAAAFYAXwoAAAAAzgB6BwAAAAAkAQEIAAAAAGgB3wkAAAAABwABAAAAAAAAAAAAAAAIAAEAAAAAAAAAAAAAAAkABQAAAAAAjicAAAAAbgDbJgAAAADmAB8oAAAAAEoB7ScAAAAAaAGOJwAAAAAKAAUAAAAAAIj5AAAAAHgAivgAAAAA8ADV+QAAAABUAcb5AAAAAGgBiPkAAAAACwAFAAAAAAAP8wAAAAB4ANjxAAAAAPAA9fIAAAAAVQE/8wAAAABoAQ/zAAAAAAwABQAAAAAAAvEAAAAAeACu7wAAAADlAF7wAAAAAFQBI/EAAAAAaAEC8QAAAAANAAUAAAAAACDxAAAAAHgAzO8AAAAA3QAK8AAAAABVAS3xAAAAAGgBIPEAAAAADgAGAAAAAAD+8QAAAAByAFjuAAAAAKwAne4AAAAAJAFu8gAAAABeAT3yAAAAAGgB/vEAAAAADwABAAAAAAAoCwAAAAAQAAsAAAAAAOf1pPZC/yUANfQl/KX/ZQB47qQHDwGGAAPsuQq0AaQA++qKCsMBxQCA6yAHKQH3ACPvIv7A/yMBRvMN9xr/QwFi9er0E/9iAfr1EPY4/2gB5/Wk9kL/EQAIAAAAAACsNwAAAAA0ANc0AAAAAHUAvTAAAAAAngD3LwAAAADJAFAxAAAAACkBVzcAAAAAUgEYOAAAAABoAaw3AAAAABIABwAAAAAA6xIAAAAAMQDaEQAAAACXALwMAAAAAMYAZwwAAAAA/QCJDgAAAABKAW0SAAAAAGgB6xIAAAAAEwABAAAAAAAAAAAAAAAUAAEAAAAAAAAAAAAAABUACAAAAAAAeC4AAAAAXgBeKAAAAACHAJInAAAAALIA8ygAAAAAEgEnLwAAAAA7Ae8vAAAAAGYBlS4AAAAAaAF4LgAAAAAWAAgAAAAAAEwZAAAAADsAyRYAAAAAgQBbEwAAAACwABETAAAAAOgARhUAAAAANAEOGQAAAABjAWMZAAAAAGgBTBkAAAAAFwABAAAAAAAAAAAAAAAYAAEAAAAAAAAAAAAAABkACgAAAAAArBEAAOv+KQDZDgAA/P9KADsQAAB6AHwAAhQAAEQAnwBkEwAAgP/cALoOAADj/fwA4A8AAGL9MAHgEwAAkf1TAVUTAABV/mgBrBEAAOv+GgAOAAAAAAB42wAA6f8hALzgAAD9/zYA+eAAAAMAUQAg3QAACgB1AFHXAAAKAI0Ag9YAAP7/pwAn2QAA7//UAN/gAADj/+kAZeEAAN7/AwHk3QAA0P8oAbnXAAC+/0ABstYAAMb/WgEV2QAA3f9oAXjbAADp/xsABwAAAAAAPhOu/yABMwAzEAsA0f+HAPwVBgDu/8YAaRGU/6EB8ABeEGH/jAI6AdgVPP9fAmgBPhOu/yABHAAKAAAAAACsEQAAFQEpALUOAAAjAkkA9Q8AAKACfADgEwAAbwKfAFUTAACrAdwA3Q4AAAoA/AAQEAAAiv8wAQIUAAC8/1MBZBMAAIAAaAGsEQAAFQEdAA4AAAAAAHjbAAAXACEA+eAAAB0ANgBV4QAAIwBQALTdAAAxAHUAn9cAAEIAjQC41gAAOQCnADzZAAAiANQApOAAAAMA6QAK4QAA/f8DAX/dAAD3/ygBa9cAAPb/QAF71gAAAQBaAf/YAAARAGgBeNsAABcAHgAHAAAAAAA+E1IA4P4zAAIQkgCb/YcA2RXDAKb9yABPESQAdf/yALQQ6f9cADoB/BX4/xcAaAE+E1IA4P4=" },
	Walk = { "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" },
	Strike = { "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" },
	Hit = { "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" },
	Die = { "/QAfAAAADAAHAAAAAAAAAAAADAAAAAAAAAARADn+AAAAABcAE/4AAAAAJgChAAAAAAA1AA8AAAAAAEkA9f8AAAAAnAAAAEAAAACsAAAAuQIAAMYAAAAACAAA0wAAAO4IAAD8AAAA7ggAAAAAAADm/wAAFgAAAN7/8/80AAAAvv/A/1wAAADJ/8D/gwAAAAAAwP/7AAAAAADA//wAAAAAAMD/AQAUAAAAAAAS9wAAAAAMAPX2AAAAABMA6PMAAAAAHQCQ8gAAAAAoAPHwAAAAADUAQu4AAAAASQAl7gAAAABTALTuAAAAAF0AjvEAAAAAcwD6+wAAAAB8ALQAAAAAAIMA0QIAAAAAlQBoBAAAAACdAGkE1wD5/6YA3gPrA+L/tQDoAbYL0//BAAAA6xEAAMsAAABmFQAA0wAAADoWAAD8AAAAOhYAAAIAEQAAAAAAY+UAAAAAEACt5AAAAAAlAAPeAAAAADIA0doAAAAAUQDn2gAAAABYAN7dAAAAAGIA+uUAAAAAegBY/gAAAACBANUCAAAAAJEATAUAAAAAmgBoBW0A+/+iANMDfAPl/60Aef/8CgwAwAC59QAaJALKAKnzZR8jA9IAFPPyIHYD/AAU8/IgdgMDAAEAAAAAAO4IAAAAAAQAAQAAAAAAAAAAAAAABQABAAAAAAAAAAAAAAAGAAEAAAAAAO4IAAAAAAcAAQAAAAAAAAAAAAAACAABAAAAAAAAAAAAAAAJAAEACgAAAI4nAAAAAAAAAAAAAAAANgAAAPj///9EAAAAwv/6/1UAAAA5//D/ZgAAAJr+BwBzAAAAQ/41AIAAAAAh/mkAnwD9/yH+egDKANj/Gv5QAPwA1v8a/k8ACgAFAAAAAABN+QAAAAAyAN74AAAAAF4AofcAAAAA1gCh9wAAAAD8AKH3AAAAAAsABQAAAAAAn/IAAAAAMgAw8gAAAABeAPXwAAAAANYA9fAAAAAA/AD18AAAAAAMAAUAAAAAAGfwAAAAADIA+O8AAAAAXgC97gAAAADWAL3uAAAAAPwAve4AAAAADQAFAAAAAABn8AAAAAAyAPjvAAAAAF4Ave4AAAAA1gC97gAAAAD8AL3uAAAAAA4ABQAAAAAAZ/AAAAAAJwAR8AAAAABTABXrAAAAAMsA4OoAAAAA/ADg6gAAAAAPAAYAAAAAACgLAAAAACYA1QoAAAAAPgB7BwAAAABTALgEAAAAAMsAeAQAAAAA/AB4BAAAAAAQAAcAAAAAAGfwAAAAACQA9+8AAAAAMwAK7AAAAABOAJ7iAAAAAFsACeEAAAAA0wAJ4QAAAAD8AAnhAAAAABEADQAAAAAAEDQAAAAADAAQNAAAAAAQALExAAAAABQA2zAAAAAAGgDdMQAAAAAjAFU0AAAAACkAMDQAAAAAMgCPMQAAAABAAN0sAAAAAFEAdCkAAAAAXgCjKAAAAADWAJ0oAAAAAPwAnSgAAAAAEgAHAAAAAACZDwAAAAAjAEsPAAAAAC4A3wwAAAAATAAoAgAAAABWADMAAAAAAM4AAAAAAAAA/AAAAAAAAAATAAEAAAAAAAAAAAAAABQAAQAAAAAAAAAAAAAAFQALAAAAAADHKwAAAAAMAMcrAAAAABAAWCkAAAAAFAB8KAAAAAAaAIUpAAAAACQAYywAAAAAKwCCLAAAAAA/AI8pAAAAAGsAkSgAAAAA4wCdKAAAAAD8AJ0oAAAAABYACQAAAAAAOhYAAAAAIgDyFQAAAAArAJITAAAAADgAXg0AAAAASgDrAwAAAABTANcAAAAAAFsAAAAAAAAA0wAAAAAAAAD8AAAAAAAAABcAAQAAAAAAAAAAAAAAGAABAAAAAAAAAAAAAAAZAA8AAAAAAKwRAADr/gsAEhIAAOv+DQClEwAA6/4XAHAfAADm/h0AwiMAAOb+IwAHJQAA6f40ALwhAADv/lMATSEAAO/+XwACHgAA7/5sACwXAADw/ngADQ4AAPD+fQA2CQAA8P6tANYJAABh/9kAFgsAAF0A/AAWCwAAXQAaABUAAAAAAHjbAADp/woAR9sAAOn/DQCv2AAA5v8RAA7SAADd/xkAPcMAALj/HQBmvgAApf8hAE+8AACZ/yUA37wAAJj/LADTwQAApv8yAArGAACy/zcACscAALb/UgB6xwAAt/9aALLKAAC//2MAjtEAAND/bACF2wAA4v91AKboAADz/3sAAvQAAPz/fABr9gAA/f99AOf3AAD9//UA/PcAANz+/AD89wAA3P4bAAwAAAAAAD4Trv8gAQwADBSq/yEBHACyIFz/SAEkAMIgTv9RATQA5Rhy/z0BVwCPF3n/OQFpAKEPpP8mAXoABQLh/xQBfgDh/u//EgGkAKP+s/4OAc8AAP0Q9/0A/AD9/AD3/AAcAA4AAAAAAKwRAAAVAQwAxBEAABUBFACvFAAAFwEhAAgUAAAdATIAGhQAACYBTgBPFAAAJgFaAIISAAAkAWcAOg0AAB4BdACbBAAAFwF6AOP+AAAUAXsAk/0AABMBtwAc/AAAzADpAEv7AACLAPwAS/sAAIsAHQAQAAAAAAB42wAAFwAMABvbAAAXABQAdtcAABgAJwCPywAAKQAxABjIAAAsAEwAm8cAACwAVACUyAAAKgBcAI/MAAAiAGUAO9QAABYAbgAc3wAACgB2AN/rAAACAHoAUvQAAAAAewAT9wAA//99AOf3AAD///UA+/cAAN7+/AD79wAA3v4eAAsAAAAAAD4TUgDg/hAAqxRTAOD+LgAWJIYAzv5DAGUliADN/lcAJCSCAND+aQCmG1kA4P55AAcOHgDt/nwA5AoRAO/+pAAdC9f+C//PALYMQfey//wAuQwx97P/" },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaTextBack4', class = 'ModuleScript', source = [=[
-- The movements of Back4, packed for CreatureClips. Made by tools/amaria/mkclips.py; do not edit. AmariaClips opens it.
return {
	Idle = { "aQEiAAAAAQAEAAAAVP8AAAAAAAD2/w4A7P94APb/GgDs//AA9v8DAOz/aAH2/w4A7P8BAAEAAAAAALv9AAAAAAIABwAAAAAAkAsAAAAAeADZAwAAAACrALoDAAAAAPMAQQgAAAAANAEEDAAAAABnAZoLAAAAAGgBkAsAAAAAAwABAAAAAAAHCgAAAAAEAAEAAAAAAAAAAAAAAAUAAQAAAAAAAAAAAAAABgABAAAAAAAfDAAAAAAHAAEAAAAAAAAAAAAAAAgAAQAAAAAAAAAAAAAACQAEAAAAAAASPUj/UgF4AKU8Sv9TAfAAfz1H/1IBaAESPUj/UgEKAAQAAAAAAB4G8/8VAXgAogX0/xUB8ACaBvL/FQFoAR4G8/8VAQsABAAAAAAAIOQdAIQAeACn4x4AhADwAJnkHQCEAGgBIOQdAIQADAAEAAAAAABi1/n/6v94AO3W+f/q//AA2Nf5/+r/aAFi1/n/6v8NAAQAAAAAAHvazP9W/3gABdrL/1b/8ADy2sz/Vf9oAXvazP9W/w4ABAAAAAAAC+bB/8/+eACS5cD/z/7wAITmwv/O/mgBC+bB/8/+DwAEAAAAAACP8M//a/54ABTwzf9r/vAACvHQ/2v+aAGP8M//a/4QAAQAAAAAACT77/86/ngAqfrt/zr+8ACg+/D/Ov5oAST77/86/hEAAQAAAAAATfkAAAAAEgAGAAAAAAC0IwAAAABgAK8gAAAAAJoA6iAAAAAAEgGgJAAAAABLAXwkAAAAAGgBtCMAAAAAEwAIAAAAAABtJmv9S/9DAPkiZQFYAHMAHyFdATsApwBfIWv+c//wAN8kufkl/iEB8SZl+QX+UwEPJ+T70f5oAW0ma/1L/xQACAAAAAAA2GUAAIT0PADAZwAASfNmAP9nAAAe85QABGcAAMjz6AATZAAAhPUUAZtjAADD9UIBdmQAAE/1aAHYZQAAhPQVAAEABAAAAAAAAAAAAAAAAAAdAAAAeAAAAB0AAADwAAAAHQAAAGgBAAAdAAAAFgABAAgAAAAAAAAAAAAAAAAAVv8AAD0AAACv/wAAagAAALf/AACdAAAAff8AAMkAAAA5/wAAQQEAADn/AABdAQAAQv8AAGgBAABW/wAAFwABAAAAAAAAAAAAAAAYAAcAAAAAAKFTAAAZAEMAq1UAAMv/dACfVQAAzf/AACtTAAAqAP0AhFEAAGQAMAHMUQAAWgBoAaFTAAAZABkAAQAGAAAAAAAAAAAAAAAAACYAAABWAAAAUAAAAKQAAAAyAAAA0gAAAB0AAABKAQAAHQAAAGgBAAAmAAAAGgABAAYAAAAAAAAAAAAAAAAALQAAAFgAAABTAAAArAAAADIAAAACAQAA6f8AADYBAAD6/wAAaAEAAC0AAAAbAAEAAAAAAAAAAAAAABwAAQAAAAAAHvoAAAAAHQABAAAAAABh9gAAAAAeAAEAAAAAAJTaAAAAAB8AAQAAAAAAi/QAAAAAIAABAAAAAAAm8QAAAAAhAAEAAAAAAFTWAAAAAA==" },
	Rest = { "4QEiAAAAAQAAAAAAAAAAAAAAAQAGAAAAAAAAAAAAAABFACL/AAAAALkA4wAAAAAAMQEd/wAAAACpAeMAAAAAAOABAAAAAAAAAgAJAAAAAAChAAAAAABcAOr+AAAAAJQAjf8AAAAAwACI+QAAAAA4AR73AAAAAFMBQfgAAAAAhgHT/wAAAAC+AR0BAAAAAOABoQAAAAAAAwAFAAAAAACtAQAAAAB4AFYAAAAAAPAArQEAAAAAaAEEAwAAAADgAa0BAAAAAAQAAQAAAAAAAAAAAAAABQABAAAAAAAAAAAAAAAGAAUAAAAAADD/AAAAAHgAWv8AAAAA8AB2/QAAAABoAU39AAAAAOABMP8AAAAABwABAAAAAAAAAAAAAAAIAAEAAAAAAAAAAAAAAAkABgAAAAAAqmewCU0gRQAdaHgJXiC5ADJn6Qk8IDEBIGh3CV4gqQEyZ+kJPCDgAapnsAlNIAoAAQAFAAAAKQqBEc8jAAAAAJAAAAB4AAAAkAAAAPAAAACQAAAAaAEAAJAAAADgAQAAkAAAAAsAAQAFAAAAf+7nD888AAAAAKIAAAB4AAAAogAAAPAAAACiAAAAaAEAAKIAAADgAQAAogAAAAwAAQAFAAAA6vJiEbIlAAAAAIUAAAB4AAAAhQAAAPAAAACFAAAAaAEAAIUAAADgAQAAhQAAAA0AAQAFAAAAlvisEUcgAAAAAJ8AAAB4AAAAnwAAAPAAAACfAAAAaAEAAJ8AAADgAQAAnwAAAA4AAQAFAAAA6/gGEt4UAAAAAKMAAAB4AAAAowAAAPAAAACjAAAAaAEAAKMAAADgAQAAowAAAA8AAQAFAAAAnOjOEf4RAAAAAKIAAAB4AAAAogAAAPAAAACiAAAAaAEAAKIAAADgAQAAogAAABAAAQAFAAAAbMqeEA4BAAAAAJgAAAB4AAAAmAAAAPAAAACYAAAAaAEAAJgAAADgAQAAmAAAABEAAQAGAAAAPvWfEJfLAAAAAKMAAABMAAsArgD3/70A9f+YAAoANQELAK8A9v+tAfX/mAAKAOABAACjAAAAEgAMAAAAAADh2QAAAAB4AOHZAAAAAJAAEtokAKz/nQAe2+MA2/23AIDeCgMM+MQASN99A7X2PAFY34UDmvZOAePeQwNi92IBON1FAj76fQGg2ooAtv6OAe7ZCgDp/+AB4dkAAAAAEwAIAAAAAAAaHAAAAAB4ABocAAAAAJcAGhxM/6H/vwARHFT6Bv03ARAcEfrj/FYBExwj+3P9hgEaHLb/2f/gARocAAAAABQAAQAAAAAAmQsXADX+FQABAAYAAAAAAAAAAAAAAAAA+QIAAGgAAAD1AgIA1wAAAP4C/f9NAQAA8wIDAMQBAAD/Av3/4AEAAPkCAAAWAAEABgAAAAAAAAAAAAAAAADLAgAAaAAAAMgCAgDXAAAA0QL9/00BAADGAgMAxAEAANEC/f/gAQAAywIAABcAAQAAAAAAAAAAAAAAGAABAAAAAACZC+n/ywEZAAEABgAAAAAAAAAAAAAAAAD5AgAAaAAAAPUCAgDXAAAA/gL9/00BAADzAgMAxAEAAP8C/f/gAQAA+QIAABoAAQAGAAAAAAAAAAAAAAAAAMsCAABoAAAAyAICANcAAADRAv3/TQEAAMYCAwDEAQAA0QL9/+ABAADLAgAAGwABAAAAAAAAAAAAAAAcAAEAAAAAAAAAAAAAAB0AAQAAAAAAAAAAAAAAHgABAAAAAAAAAAAAAAAfAAEAAAAAAAAAAAAAACAAAQAAAAAAAAAAAAAAIQABAAAAAAAAAAAAAAA=" },
	Rise = { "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" },
	Walk = { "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" },
	Strike = { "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" },
	Hit = { "PQAiAAAABwAHAAAAVP8AAAAABgDa+wAAAAALAKT6AAAAABIAPPsAAAAAIQDe/gAAAAAuAG//AAAAADwAVP8AAAAAAAD2/w4A7P8DAPb/BgAMAAgA9v/x/2IADAD2/+7/cAAdAPb/AgAhADYA9v8OAO7/PAD2/w4A7P8BAAEAAAAAALv9AAAAAAIAAQAAAAAA0AcAAAAAAwABAAAAAAAHCgAAAAAEAAEAAAAAAAAAAAAAAAUAAQAAAAAAAAAAAAAABgABAAAAAAAfDAAAAAAHAAEAAAAAAAAAAAAAAAgAAQAAAAAAAAAAAAAACQAHAAAAAAASPUj/UgECAN89Cv++AQUAvz2g/n8CCgAgPbD+aQIVAHM99v7nASMAETwk/54BPAASPUj/UgEKAAgAAAAAAB4G8/8VAQMAJAXs//gBBwCUAvP/cgIKAJ8B+P9TAhEAVwL3/9oBHAAjBPP/kgE4ABIG8/8XATwAHgbz/xUBCwAGAAAAAAAg5B0AhAAEAPbiZQCzAQkA8OBxAMYBEQBd4VAAQwEeAM/iOQDyADwAIOQdAIQADAAFAAAAAABi1/n/6v8FAFDWaQAxAQoAQtVjABYBJgDd1g4AKgA8AGLX+f/q/w0ABAAAAAAAe9rM/1b/BQB72jEAoAA5AHvazP9X/zwAe9rM/1b/DgAGAAAAAAAL5sH/z/4EADfnAAAAAAkAQ+kEABQAEQDT6Ov/j/8eAF7n2v89/zwAC+bB/8/+DwAIAAAAAACP8M//a/4DAIjx7P9N/wcAFPT7/8b/CgAI9fj/pv8RAFH07f8u/xwAh/Li/+f+OACb8M//bv48AI/wz/9r/hAABgAAAAAAJPvv/zr+BABW/Pz/cv8JAGv+/v+G/xEA+v38///+HgB+/Pf/q/48ACT77/86/hEAAQAAAAAATfkAAAAAEgAMAAAAAACsIgAAAAABALwgAAAAAAMAIRcAAAAABACDEwAAAAAFAFwTAAAAAAkAZhoAAAAADQD9HgAAAAAQAAQhAAAAABMA4yAAAAAAGAAOIAAAAAAxAGkiAAAAADwArCIAAAAAEwAMAAAAAAAgJG79P/8BAMAi3v1W/wMAjRvWAM7/BABRGP4CEAAFAAoXUAVnAAgAERdpC4gBCgACGPUM9gEOANUaPQw7AhMAMh3dCMYBGQCsHh8FBgEvACsj5f6k/zwAICRu/T//FAAIAAAAAADYZQAAhPQBANxlAAAP9AQAPWYAAM7wCADXZgAAUvAQAJ5mAABP8SMACWYAACbzOwDYZQAAg/Q8ANhlAACE9BUAAQAEAAAAAAAAAAAAAAAAAB0AAAAIAAAAIQAAAA0AAAAjAAAAPAAAAB0AAAAWAAEACAAAAAAAAAAAAAAAAABW/wAAAQAAAF//AAAGAAAA//8AAAgAAAApAAAADQAAACoAAAAZAAAAwf8AADIAAABi/wAAPAAAAFb/AAAXAAEAAAAAAAAAAAAAABgABwAAAAAAoVMAABkAAQCTUwAApv8EACNTAABk/AcA31IAAP37FgArUwAA9P04AJ9TAAAQADwAoVMAABkAGQABAAUAAAAAAAAAAAAAAAAAJgAAAAQAAAAhAAAACgAAAEwAAAAVAAAAPgAAADwAAAAmAAAAGgABAAUAAAAAAAAAAAAAAAAALQAAAAUAAAAvAAAACwAAAFEAAAAtAAAAMAAAADwAAAAtAAAAGwABAAAAAAAAAAAAAAAcAAEAAAAAAB76AAAAAB0AAQAAAAAAYfYAAAAAHgABAAAAAACU2gAAAAAfAAEAAAAAAIv0AAAAACAAAQAAAAAAJvEAAAAAIQABAAAAAABU1gAAAAA=" },
	Die = { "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" },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaTextHeld1', class = 'ModuleScript', source = [=[
-- The movements of Held1, packed for CreatureClips. Made by tools/amaria/mkclips.py; do not edit. AmariaClips opens it.
return {
	Idle = { "aQEKAAAABgAGAAAAAAAAAAAAPgDk/vv/KwKLAFQBBACdAe0Ax/4FAPD9PQFWAfz/U/5oAQAAAAAAAAAAAAD4/wAAWADm//j/AACsAPz/+P8AAAkBGgD4/wAAWwEGAPj/AABoAQAA+P8AAAEACgAAAAAAAAAAABz+LACn/Pz/jwBVAGv//f+XAoMAUQMWAFQDqgAlAQUAWALcALP8AgCs/wMBv/4GAKX9NQFHA+r/qfxbAXgB+f+J/WgBAAAAABz+AgAGAAAAAAAAAAAAAABYAKf8AAAAAKwAif8AAAAACQFWAwAAAABbAcEAAAAAAGgBAAAAAAAAAwAFAAYAAAAAAAAAAABhAAAAAACSAtkAAAAAAHH+LgEAAAAAzv1oAQAAAAAAAAAAAAD4/wAAWADm//j/AACsAPz/+P8AAAkBGgD4/wAAWwEGAPj/AABoAQAA+P8AAAQABQAGAAAAAAAAAAAAYQAAAAAAkgLZAAAAAABx/i4BAAAAAM79aAEAAAAAAAAAAAAA+P8AAFgA5v/4/wAArAD8//j/AAAJARoA+P8AAFsBBgD4/wAAaAEAAPj/AAAFAAYABgAAAAAAAAAAAEIA1AAEAD8CjgDr/v3/gwHwAPgA/P/f/UAB5v4DAGz+aAEAAAAAAAAAAAAA+P8AAFgA5v/4/wAArAD8//j/AAAJARoA+P8AAFsBBgD4/wAAaAEAAPj/AAAGAAgAAAAAAAAAAAAc/jMALwIEAPUAggDN/fH/VQOzAOz/AADxAecALwL8/wv/NgHN/Q8Aq/xnAez/AAAP/mgBAAAAABz+BwAGAAAAAAAAAAAAAABYAFkDAAAAAKwAdwAAAAAACQGq/AAAAABbAT//AAAAAGgBAAAAAAAACAAFAAYAAAAAAAAAAABhAAAAAACSAtkAAAAAAHH+LgEAAAAAzv1oAQAAAAAAAAAAAAD4/wAAWADm//j/AACsAPz/+P8AAAkBGgD4/wAAWwEGAPj/AABoAQAA+P8AAAkABQAGAAAAAAAAAAAAYQAAAAAAkgLZAAAAAABx/i4BAAAAAM79aAEAAAAAAAAAAAAA+P8AAFgA5v/4/wAArAD8//j/AAAJARoA+P8AAFsBBgD4/wAAaAEAAPj/AAA=" },
	Walk = { "RgAKAAAACAAIAAAA9vVDAFcDCgC9+B4ADQITAE76+v94/yEAC/a+/7H8KgC899X/aP00AGr6AQAUAEQA//VDAFQDRQD29UMAVwMAANz/5v8AAAoA6v/T/wAAEwAGAMj/AAAgACMA5f8AACgAHwDf/wAANAD//8j/AABBAN//4/8AAEUA3P/m/wAAAQAJAAAAAADGAwAAAAAHAFwCAAAAABYA5ggAAAAAHQD7BgAAAAAnAEoCAAAAAC4ADAQAAAAAOADYCAAAAAA/AEAHAAAAAEUAxgMAAAAAAgAHAAAAAAB4BAAAAAANAEP+AAAAABYAYv4AAAAAJABhBQAAAAAwAMUKAAAAADkAaAoAAAAARQB4BAAAAAADAA4ACAAAAAAAAAC6Aw4AZOcAABQBFQCe3QAA1f4ZADHdAACR/RwAcOEAAJ/8HgCu5wAAB/wgAAfxAACM+yUA+Q4AAIz7JwBSGAAAB/wpAJAeAACf/CwAzyIAAJH9MABiIgAA1f44APYWAABmAUUAAAAAALoDAADc/+b/AAAKAOr/0/8AABMABgDI/wAAIAAjAOX/AAAoAB8A3/8AADQA///I/wAAQQDf/+P/AABFANz/5v8AAAQADwAIAAAAAAAAALUEAwCXEQAAWgQFACwaAADVAwcAqh8AADkDCgAKIwAARwIOAAQiAAAEARgArhIAANj9JQCP+wAAXfwzAHvjAADB/zgAY90AAFMBOwD23AAARwI+AFbgAAA5A0AA1OUAANUDQgBp7gAAWgRFAAAAAAC1BAAA3P/m/wAACgDq/9P/AAATAAYAyP8AACAAIwDl/wAAKAAfAN//AAA0AP//yP8AAEEA3//j/wAARQDc/+b/AAAFAAgACAAAAHz2QABXAwgAkfYvAH4CFQBr+vP/4f4gAEr3x/++/CgAEPbG/xL9OABp+g4AQwFEAMb2PgBUA0UAfPZAAFcDAADc/+b/AAAKAOr/0/8AABMABgDI/wAAIAAjAOX/AAAoAB8A3/8AADQA///I/wAAQQDf/+P/AABFANz/5v8AAAYACgAAAAAABAYAAAAACABVAgAAAAAPAN0DAAAAABkAyggAAAAAIABuBwAAAAAqAGsCAAAAADEAnAMAAAAAPADdCAAAAABDACsHAAAAAEUABAYAAAAABwAHAAAAAAB4BAAAAAANAKkKAAAAABYAigoAAAAAJACOAwAAAAAwACf+AAAAADkAhP4AAAAARQB4BAAAAAAIAA8ACAAAAAAAAAC1BAMAlxEAAFoEBQAsGgAA1QMHAKofAAA5AwoACiMAAEcCDgAEIgAABAEYAK4SAADY/SUAj/sAAF38MwB74wAAwf84AGPdAABTATsA9twAAEcCPgBW4AAAOQNAANTlAADVA0IAae4AAFoERQAAAAAAtQQAANz/5v8AAAoA6v/T/wAAEwAGAMj/AAAgACMA5f8AACgAHwDf/wAANAD//8j/AABBAN//4/8AAEUA3P/m/wAACQAOAAgAAAAAAAAAugMOAGTnAAAUARUAnt0AANX+GQAx3QAAkf0cAHDhAACf/B4ArucAAAf8IAAH8QAAjPslAPkOAACM+ycAUhgAAAf8KQCQHgAAn/wsAM8iAACR/TAAYiIAANX+OAD2FgAAZgFFAAAAAAC6AwAA3P/m/wAACgDq/9P/AAATAAYAyP8AACAAIwDl/wAAKAAfAN//AAA0AP//yP8AAEEA3//j/wAARQDc/+b/AAA=" },
	Strike = { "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" },
	Hit = { "MQAKAAAACAAHAAAAAAAAAAAAAgAuAWwCBgAEAPsDFgYxAAgAEgquBocADAA9C30FfAAVAEEHUAMwAC4APQGUAAEAMADvAG8AAQAAAAAAAAAAAAEAAAD//woABAAAAPn/UQAGAAAA8/9cAAsAAADr/08AEwAAAPH/MAAwAAAA/v8GAAEACAAAAAAAAAAAAAAAAgAl/QAAAAAEANb5AAAAAAcAeP0AAAAACwCIAQAAAAARAAgDAAAAABwA3gAAAAAAMAA2AAAAAAACAAcAAAAAAAAAAAAAAAIApwEAAAAACAAbDgAAAAALANEPAAAAABEANg0AAAAAGgCRBwAAAAAwAE8BAAAAAAMABgAHAAAAAAAAAAAAAgA/AwAAAAAEADAIAAAAAAgAKAkAAAAAFACyBAAAAAAwAJUAAAAAAAAAAAAAAAAAAQAAAP//CgAEAAAA+f9RAAYAAADz/1wACwAAAOv/TwATAAAA8f8wADAAAAD+/wYABAAGAAcAAAAAAAAAAAACAD8DAAAAAAQAMAgAAAAACAAoCQAAAAAUALIEAAAAADAAlQAAAAAAAAAAAAAAAAABAAAA//8KAAQAAAD5/1EABgAAAPP/XAALAAAA6/9PABMAAADx/zAAMAAAAP7/BgAFAAcABwAAAAAAAAAAAAEArQG4AAIABAArDg0GrQAFAKoPsAbTAAkAFw9xBsQAEgCXCK0DPwAwAAMBbwABAAAAAAAAAAAAAQAAAP//CgAEAAAA+f9RAAYAAADz/1wACwAAAOv/TwATAAAA8f8wADAAAAD+/wYABgAJAAAAAAAAAAAAAAABALX+AAAAAAMAlvgAAAAABACU9gAAAAAGANH4AAAAAAoAAv8AAAAAEABiAgAAAAAbADUAAAAAADAAHAAAAAAABwAHAAAAAAAAAAAAAAACAFwCAAAAAAgAHBQAAAAACgBgFgAAAAAOAHkVAAAAABkAQAsAAAAAMADeAQAAAAAIAAYABwAAAAAAAAAAAAIAPwMAAAAABAAwCAAAAAAIACgJAAAAABQAsgQAAAAAMACVAAAAAAAAAAAAAAAAAAEAAAD//woABAAAAPn/UQAGAAAA8/9cAAsAAADr/08AEwAAAPH/MAAwAAAA/v8GAAkAAwAHAAAAAAAAAAAACQCu/gAAAAAwAOv/AAAAAAAAAAAAAAAAAQAAAP//CgAEAAAA+f9RAAYAAADz/1wACwAAAOv/TwATAAAA8f8wADAAAAD+/wYA" },
	Die = { "CQEKAAAACAAIAAAAAAAAAAAAIgDX/v7/3gBQAIn72/8uBGkAivvF/5oGrwCI+wAABQDSAIn76v9qAv0AivvE/6oGCAGK+8b/igYAAAAAAAAAAE4A+v/z/wAAaADi//P/AACNAAMA8/8AAK8AHwDz/wAAzgANAPP/AAD6AOL/8/8AAAgB4//z/wAAAQAIAAAAAAAAAAAAAAAXAAL/AQB/AEUAUPOjAGMGaQCp8goB5QmvAKDyWgBaA9IAovKaALsF/QCp8gwB9QkIAanyCQHVCQIABgAAAAAAAAAAAAAAFgAbAQAAAAAwACQKAAAAAEYAGREAAAAAsQDQEQAAAAAIAdARAAAAAAMABwAIAAAAAAAAAAAAUAAAAAAAyABqAAAAAAAEA7AAAAAAAOD81QAAAAAAfv/+AAAAAAAeAwgBAAAAAP0CAAAAAAAAAABOAPr/8/8AAGgA4v/z/wAAjQADAPP/AACvAB8A8/8AAM4ADQDz/wAA+gDi//P/AAAIAeP/8/8AAAQABwAIAAAAAAAAAAAAUAAAAAAAyABqAAAAAAAEA7AAAAAAAOD81QAAAAAAfv/+AAAAAAAeAwgBAAAAAP0CAAAAAAAAAABOAPr/8/8AAGgA4v/z/wAAjQADAPP/AACvAB8A8/8AAM4ADQDz/wAA+gDi//P/AAAIAeP/8/8AAAUACAAIAAAAAAAAAAAAIgDX/gIAIv9KAJX7GwD1/GoAiPsBAOH/rwCK+zwAVPnSAIn7JgC3+/0AiPsAAPj/CAGI+wEA2P8AAAAAAAAAAE4A+v/z/wAAaADi//P/AACNAAMA8/8AAK8AHwDz/wAAzgANAPP/AAD6AOL/8/8AAAgB4//z/wAABgAJAAAAAAAAAAAAAAAXAAL///+B/0UAUPNg/7v5WACh8oH/TPttAKDyoP9r/K4AqfL0/g320ACl8i3/KPj8AKDypf+e/AgBoPKi/4P8BwAGAAAAAAAAAAAAAAAWABsBAAAAADAAJAoAAAAARgAZEQAAAACxANARAAAAAAgB0BEAAAAACAAHAAgAAAAAAAAAAABQAAAAAADIAGoAAAAAAAQDsAAAAAAA4PzVAAAAAAB+//4AAAAAAB4DCAEAAAAA/QIAAAAAAAAAAE4A+v/z/wAAaADi//P/AACNAAMA8/8AAK8AHwDz/wAAzgANAPP/AAD6AOL/8/8AAAgB4//z/wAACQAHAAgAAAAAAAAAAABQAAAAAADIAGoAAAAAAAQDsAAAAAAA4PzVAAAAAAB+//4AAAAAAB4DCAEAAAAA/QIAAAAAAAAAAE4A+v/z/wAAaADi//P/AACNAAMA8/8AAK8AHwDz/wAAzgANAPP/AAD6AOL/8/8AAAgB4//z/wAA" },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaTextHeld2', class = 'ModuleScript', source = [=[
-- The movements of Held2, packed for CreatureClips. Made by tools/amaria/mkclips.py; do not edit. AmariaClips opens it.
return {
	Idle = { "aQEFAAAABgAIAAAAqP8AABABQAAJAAAAfwGFAC3//v/aA+kAHgAAADX+UQFP/wEAbwFoAaj/AAAQAQAA9f/7//z/MAD2/wQAAQB9ANb/5v/3/6IA5f/w//n/3AARAA4AAQACAQ4ACAD+/z8B8f/x//f/aAH1//v//P8BAAEAAAAAAAAAAAAAAAIABgAIAAAA4v4AANf9SwA0AAEAHwK2AOr+AADV/Q4BFwAAAGT+WAHF/gEAIP1oAeL+AADX/QAAFwDv//T/RQDq/wsAAgBrAPL/DAD+/6sAFgDw//P/3QARAPX//v8PARIAAQABAFEBIQDv//P/aAEXAO//9P8DAAEAAAAAAAAAAAAAAAQABgAIAAAAigIAAPb/PQDqAAMAjQF1AMH///+ZAcgAoAL9/1n/HwGT/wEATP5oAYoCAAD2/wAAAAD4/xsALQDz//H/EwBmAO3////7/5cA9/8AAA4AyQAHAPP/HAAIARMA+v///zMBDwACAAEAaAEAAPj/GwA=" },
	Walk = { "TwAFAAAACAALAAAAE/fA/5EDCwDA+eT/QgIVAHj7BACS/yYAG/c/AHL8MAAJ+SUAVP07AIf7//8lAE0AG/fB/44DTgAT98D/kQMAANv/3f+h/wgA4v8HAJn/EgD7/y4Ap/8aABMALgCh/yMAJAAOAJj/KAAmAPv/pP82AA4A/P/w/zwA+//2//j/RADm/+j/1/9NANv/3f+k/04A2//d/6H/AQABAAAAAAAAAAAAAAACAAgACwAAAID7/f9QABEAIvfB/4sDGwDj+Nn/wAImAIj7AAD6/zUAnfc4AKj8PgCo9zgArfxMAIL7AgC9/04AgPv9/1AAAAD9//f/+f8HAOn/+f/f/xIA2v/1/6L/GgDh/xgAmf8jAPf/LwCm/ysADwAiAKP/NQAjAPH/mP86ACUA2/+j/0QAGQDo/9r/SwAGAPT/9/9OAP3/9//5/wMAAQAAAAAAAAAAAAAABAAIAAoAAAA29z4AffwRAIj7AQDo/x0An/jV/+ICJgAd98H/jQM4AIj7//8YAEQAn/grAB79TQAd9z8Ac/xOADb3PgB9/AAAKAAmAKX/DQAOABgA8P8TAPv/FgD3/xoA5v8dANr/JADX/ycAoP8rANz/PgCV/zcA/P9OAKb/QwAfAEQAl/9KACgALgCY/04AKAAmAKX/" },
	Strike = { "rwAFAAAAEwAhAAAAAAAAAAAACgDXAQUANP4kAK4M2ACc8zEA8A4tAWXxNgAADggBUPI3AOwM5gDP8jgAYwqeALzzOgAYAeT/fPc+AGfoRQB6AUAAVd8rAaUEQgBa24gBZQVFAInZsQGmBVQA9tt7AVAFYQA+3WABIQVuAIHeRwH0BHwAcOXMAPUDmwAy+wcAuQCnAKn/AAANAK4AAAAAAAAAAAAAAAAAAAAGAA4ABAAOAA0AOwAPADsAIADnACgA5wAoABcBKwAYAS8AMAErADEBNAAqASsAKgE2AB4BKwAeATcAEwExAAQBOAAAAUAAxgA5AN8AUgBjADoAswBgAOb/OwCCAGAAWP88AE0ATQDE/j0AGgAkADT+PgDs/+z/sf0/AMf/rv9B/UAArf93/+z8QQCi/1T/tfxCAJ7/Sf+T/EQAmv88/2/8RwCZ/zv/bPxPAJz/Q/+D/FkAo/9W/7n8aQCk/1n/wvxwAKj/Zv/q/HcAsf98/zX9gADB/6H/u/2UAOj/5/8e/50A9v/3/6L/pAD9//7/5/+qAAAAAAD//64AAAAAAAAAAQABAAAAAAAAAAAAAAACABQAHwAAAAAAAAAAAAoAJgL8/7IBJACoDjX/lQsyAH0R3/7UDTgAWRAE/+wMOQB6Dxz/hAw6AHQMaf+yCzsAtwbf/84JPQAV9lsA0QM/AEjljv/S/UAARt/9/uT7QQD+26/+J/tEAI3Yav63+lMA2NqZ/gH7XwBu3Lf+NfttAG3dyv5W+3sAKOQ4/zj8mwAV+/r/U/+nAKb/AAD0/64AAAAAAAAAAAAAAAAAAAAGAPP/BAAQAA0Ayf8PAEUAHwAv/yYAAwEmAAb/KAA3AS8A4/4oAGIBNADi/igAZAE4APP+KABOATkA+/4rADoBOgAM/z8A7wA7ADP/VwBlADwAa/9hAK3/PQCr/0sA4v4+AOv/EAAc/j8AIgC9/3D9QABJAG7/8fxBAFgAQP+q/EIAXAAy/4P8QwBfACj/avxFAGEAIf9Z/E8AXQAu/3n8WQBXAEL/r/xpAFYARf+4/G8AUwBQ/9j8dgBLAGj/H/1/AD0AkP+j/ZMAGADg/wr/nAALAPT/lP+jAAMA/f/f/6kAAAAAAP7/rgAAAAAAAAADAAEAAAAAAAAAAAAAAAQADQAdAAAAAAAAAAAAMgDT+vv/PQA4ANn6/P83ADsAhfQBACIAQADa5fv/7f9DANfh+f/p/0wAvuH5/+n/XwBM5Pr/6/9vAJHl+//s/4AADe39//H/nACd/AAA/f+qAPz/AAAAAK4AAAAAAAAAAAAAAAAAAAANAP//BQDp/yUA/P8VAJz/MwD7/xkAjP83APv/FwCT/zgA+/8dAIr/OQD8/zQAYv86APz/VQAk/zsA/f93ANb+PAD+/5AAfv49AP//mAAi/j4AAACNAMf9PwABAHYAcv1AAAEAXAAq/UEAAgBMAPP8QgACAEwAzvxDAAIATAC2/EUAAgBLAKP8TwACAEwAwfxaAAIATAD7/GkAAQBMAAH9cAABAEsAKf14AAEASQCB/YMAAQBAACf+lAAAACEAPP+dAAAADwCw/6QAAAAEAOr/qgAAAAAAAACuAAAAAAAAAA==" },
	Hit = { "MQAFAAAACAALAAAAAAAAAAAAAQBdAQAA2f8EAMQLKgAc/gYApg1XAIn8CgAVDXoArPoTANAHNAAI/C8AFwEBAHz/MADwAAEAjv8AAAAAAAAAAAEAAgACABoAAgAGAAcAVwADAA0ACgChAAQAFQAMAN4ABQAdAA4A+QAIADUAFAABAQsAOwAYAOUAEQAxABYAmQAdABgADgBbADAABQADABEAAQABAAAAAAAAAAAAAAACAAkACwAAAAAAAAAAAAMAiAAAAA0ABQAZB/X/2AAGAN4K4v97AQcARg3K/zQCCwB6Do7/tgQVAJUIzv/PAy8AmgH+/6cAMABqAf//lAAAAAAAAAAAAAIAAAAAAAAAAwD//wEACgAEAPz/BgA9AAYA8P8QAMwABwDo/xEA+AAJANj/FQAJAQwAyv8ZAP8AEwDR/xgApQAeAOj/EABlADAA+v8FABkAAwABAAAAAAAAAAAAAAAEAAYACQAAAAAAAAAAAAUADQAAAAAABwB4BAAAAwAJAGwJ//8IABUAfQL//xMAMACfAAAAAwAAAAAAAAAAAAUAAAAAAAEABgAAAPf/IQAIAAAA1f+YAAkAAADI/8IACgD//8j/yQAPAP//4P+ZABUA///z/1gAMAAAAP3/EwA=" },
	Die = { "FQEFAAAACAAKAAAAAAAAAAAAJQCG/wAAegFkAE/+9f9yCHoA3v32/+YIpQCv/gcAeQHAAAT+DQD7AukAjP79/6MFFAH4/fT/UQkAAAAAAAAAABoA9//+//3/TgCq/+T/5v9uAIL/z//i/38AjP/U/+D/oQDP//b/6f+zANH/9//m/9cArv/m/+L/+QCa/93/6P8UAYL/z//h/wEAAQAAAAAAAAAAAAAAAgAJAAwAAAAAAAAAAAAlAEr/AACf/ksApv3+/8f7ZAB8/fD/Wv6KAEH9/f8x+64A1P0OAKT4yQDW/BAATPf4AAj+9f/b/hQB+vzu/zH9AAAAAAAAAAAaAAgA/v/8/0cARwDq/9v/VgA4APH/2v9kAC0A9f/X/4UATADn/9P/pwBhAOD/3f/DAHgA0v/S/9UAZwDb/9L/8wAsAPb/3f8FASkA9v/Z/xQBOQDv/9L/AwABAAAAAAAAAAAAAAAEAAkACwAAAAAAAAAAACUAjQEAAPr/TQAfBQUAaQBmAK8FJQA0A4AAwgYXAJoBpwBTBOj/Mf3IAOAG2/89/foAXQQZAMACFAGXBigA8gIAAAAAAAAAABoAAAD9/wkASQD//+P/UwBjAOH/4f9YAHkA6f/Y/2cApAAbAOj/TAC9ACMA2/9gANEAFADY/2YA9QDo/+j/TAANAd//3f9eABQB4v/a/2QA" },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaTextHeld3', class = 'ModuleScript', source = [=[
-- The movements of Held3, packed for CreatureClips. Made by tools/amaria/mkclips.py; do not edit. AmariaClips opens it.
return {
	Idle = { "ewELAAAABgAGAAAAAAAAAAAAVgAAAAAAqQGgAAAAAADHAAwBAAAAAGH+VAEAAAAAA/96AQAAAAAAAAAAAADh/wAARgDG/9v/AACBAMv/6f8AAPkANQDZ/wAANAE6AOf/AAB6AQAA4f8AAAEACgAAAAAAAAAAAGQBLwCp/gIAMv9aAM3/AQCQ/YYATAH5/yL9rAC4AP3/9P3nAK7+/v+SABABgP/+/z0CQAFBAQcA4wJlAd0ABAAuAnoBAAAAAGQBAgAKAAAAAAA2//r/wgM9AJT6AQDw/18APfsXAI/9lgCg/wMAjPu3AI//BAAF/PoAlPr//xAAHAE9++n/cQJTAaD//f90BHQBj//8//sDegE2//r/wgMDAAUAAAAAAKH5VAXl93gA1/YfB0T2xwAz9+UGdvY/Aez5IwUU+HoBoflUBeX3BAAFAAAAAAA1ESj88BJ4AB4RUvuAFsoAKBFw+wAWQgEwEUL8gBJ6ATURKPzwEgUABQAAAAAA9vg8+oQIbACv9sf40gnAALz3cvk8CSsB/Pno+uIHegH2+Dz6hAgGAAUAAAAAADkRDgQo7GoAGhG4BFTpvwAxEW8EjeosATARuwOQ7XoBOREOBCjsBwAIAAAAAAATB1X91AQuAOwJX/xjBlsACwlJ/DMHlgC3BvP8WQbrAPAG3f0ZAzMBMgOh/r0CVwEIBDn+ogN6ARMHVf3UBAgACwAAAAAAffBx/cj1IwCy64P9uvZBAPvqkf0S93EA4O6R/ZX2mAAt8YT9DvbhAFLwXv1z9QgBnfNY/e70MgED+GT9mvRMAZX3af2/9G4BqPJt/XH1egF98HH9yPUJAAgAAAAAABMHqwIs+zUArgYJAhb9eAAnA18BOv2cACsE0gFO/OIAqAmBA+P5DAGRCcYD6fhOAcYGHAN/+XoBEwerAiz7CgALAAAAAAB98I8COAopAIjwpAKdClMAnfSnAisLdwAZ+JwCZguRAGj3lwI6C7YAwPGSAmwK3AAN7H8CXAn6AOLqcALxCCIBr+1tAjsJTgEI8XkC3wl6AX3wjwI4Cg==" },
	Strike = { "2AALAAAAGgAOAAAAAAAAAAAABgDZ/wP/FQANAFb/3PtTACIAtPwl7gsBKQDk+yvrFgEwAG/7heoLATYAX/uh6gcBOABJ+2nqBgE5ADn74Or+ADoAKPsX7OwAOwAT+z7uzgA9AL36JfSAAEIAYfn1BdD/RADz+KwLrP9GALX4og+W/0kAdPiiE4P/TABR+NIVe/9QAEL42BZ3/1YATfgdFnr/XwBc+B0UhP+EABv5FRRm/48A5/kqE07/nQBP+8sPQv/AAP7+zgO3/84A1P+qAPL/1wAAAAAAAAAAAAAA8v8AAA0A5f/h//b/KAB3/4//yP81AHL/f//A/zkAc/97/73/PACc/3D/t/9EAE0AO/+Z/0oAiQAv/5P/UwCXAC3/kv9oAIYAL/+T/4cAhQBH/6D/oQBgAIb/w//GAA8A4//4/9cAAADy/wAAAQAfAAAAAACI+wAAAAAGAAb7wP/+/wwAp/md/eL/EwBN9xH5h/8lAEPwG+o//SwAK+625Tj8MgCf7dPipvs2AH7tMeKE+zkA9exE44/7OwAv7BHlrvs9ALHqs+j/+0AArOfI8Aj9QwAC5bz5pv5HAJDjpwQQAUwAHONUE4kETwAE41QaRQZRAObiXB0RB1QAjeJOH6oHVwAM4oof3QdcABnhoh2bB2MAX+AjGtQGaQBu4MAZtgZ8AJHh0Bl4BogA2+PIGfIFkgDj5jEY8ASfANPr5BM3A7UAsfTSCeAAwgC3+E0EPwDNANb6FQELANYAh/sDAAAA1wCI+wAAAAACABIAAAAAAKb8AAAAAAsAVPwN//n/GwAo+yv5vv8sAOz5qvJd/zYAxPnX8EH/OwCD+U3yTf8/ANX4xPZ7/00AGvdHC8oAUQAK9SYPUAFWAFPxUBDmAV4AvOujDl0CYwB+6mMNTAKBAE3rMw0tApAAru6KDLkBqwCk91QHewC8AJT7WgMeANEAmfw0AAEA1wCm/AAAAAADADkAAAAAAOv53wQI+QQAL/mdBaP3CADl9r8H8fMOAAXxdAw07RMAhOqZEI/pGAAM400UIOkdALjatBdD6yEAoNP7GUjvJQBEzTsbufUoAMLJJRsK/CsAKsjDGbUDLQDvyIAXegozAKDECRlfDDYA2cNTGa4MOADcxCUZlAs5AFTG+RiuCToA3ciuGGIGOwCVyZQcOPc8ANHQ4B0y5j0AQN41G7HYPgBQ71gVX9A/ACsBow1NzUAAuhGlBXXNQQAxIoz8t9FCAFsxN/Kh3EMA5Ttp5rf0RAAxQpTgwv5FAPdEStxRCUYA1UTz2HgVRwD4QdTW9SFIACw9/9UmLUkA9zce1qY1SgCiM6DWQDtLAF4vbNe6P00Acyd02QpGTwAyIXvbhElRAC8d/twAS1MAehu03WNLVwC3G5jdX0tiACchu9uySGsAoCGc21NIgwBTIFzc30eIAFogktwVR40AWCJl3ElEkwAoJjHcej6aAGEqz9wJNaEAOCzl3m4qpwAWK7/hMCKtAI0nKOURHLEAgiRb6UoStQCHH9jtywq7AFIWhfS9AsEA1gyC+pz9xwCFBE7/u/rNAEb+qgJz+dMAp/qCBBP51wDr+d8ECPkEACEAAAAAAK0QpPzJEAYA3BA4/JsSDQBkEF37NhYSABoPQ/t2FhoABA74+0gTHwDkDqn8cBAjAPMP3/1nCyYARxBR/0EFKQAxD08Bj/wrAMAMEQOu9C0ANgdsBcvpOgAVB2cF3uk7AEkPJwE//TwA9xHc/AUQPQA4EXH6SRo+AGgP5flcHEAABAog+1MWQQDbBif8eRFCAMcClv50BkMAFwH5BNnqSgCP/F8Ff+hRAHT7pwUg54wAFvx5BfznpAAYAP8EmuqtAM8B+QT06q4A4AFsBFHtsAB2AtkCJ/SzAD8EKAGn+7gAAwgr/7gEvQCNC979zArDAJgO+vwMD8oASxCZ/OkQ1wCtEKT8yRAFACoAAAAAANwA3/0WCQYASgJj/q8JDAC+BlEAbwoTAMcOQQQlChsA1hlnCiQHJQDHJo8SMwArAFQsOhae/C8Abi6QF2/7NQBDL+MXtfs4ADAwDhiz/DkAiDDaFwL+OgC+MEoXYgA7ALEwOBYeBDwAUzCaFEUJPQBwL3QSaw8/AIMrygzpHEEA4CQbBmkpQgAIIdACky5DAEEd0f/QMkQA4BlH/RM2RwDhEbj3OTxJAM4NEfW4PkoARAwW9JU/SwB4C4rzKkBNADkMxfOjQE8AQQ9b9StAVABGGTr7YTxXALsfS//sOFkAiyIXAVM3YgBsKM8EIDRnADQpXQV6M3oATynhBdQxhwDhKKAGaS6MADomewX2LZQAyh7kAQYuoACwEQ/8ZyynAPEL+PkBKq0AZAmt+a4muwCJBQP7TRvKACsC//x0DtIAEwG3/QAK1wDcAN/9FgkGACUAAAAAAH8DMwSA7QgA8gOrBG/rFAAEBq0F0eYcAM0GvgVq5iwAogT0BBzqOACuBBMFmOk5ABwFOwXd6DoA8wWYBS3nOwBfBzUGV+Q9AEgM5gdk3EAAfRZFCsbQQQCZGdYK5c1CABwcSAujy0MA2x2bCwHKRADOHs4LAclGAOse/As4yEsA2xpcDDLHTQC2HDkMg8dPAC0ghwsCylEAnSKAChDOVAD7I4UJD9JYALoj8AiW1GQAOSI4COPXdwCvIAwI19iDAJ4drgfc2ocAVRykBzfbiwC9GzAI8diSAIwa/wle0ZgAsxecC9zKnQACFI8MUMeiAO4P+QwixqgA0QvCDKTHsACNCKML6My8AHcFIAkb2MsAywOcBWnn0gCLA3sESuzXAH8DMwSA7QcAEQAAAAAAkQPl/QYFCgBlBZz95AQgALQLA/0lAzEAXA7Q/DcCOQD2Dr78GgI8AM4RRPwEAkAAGBnC+sUCQwBMHmX5RgRHAMchQvgOBk0AnSOR908HWgBJI7f3/wZ+ANQhB/jQBo8AoB6i+KsGowAvFz76qgXEANcHMv3VBNEAEATR/f0E1wCRA+X9BgUIABsAAAAAADz3ev0c9QUAxvWP/a/1DABh8Pn9VfgWAE7nMf9A/yEAC+DtAGQIKQCv3OkBew0vAN3aMAIHDzgAEdpEAoEPOgBt2PsBXA48AMDUCgFZCj8AH87d/tYAQQANyyf9FvlDAOXJjPuf8UUAYspc+ujrSADvyzP5NeZLAEXNjfj14k8ALc42+DnhVQD0zU34reFfAFfMz/hN5HcAgM3b+GLkhgDJ0Pv4kOSUAK3VmPnd5qcAst4T+8bsvADT66b8mPLKAO/zR/2U9NQACvd3/RX11wA893r9HPUJAA8AAAAAAJEDGwL6+ggAVQVjAhX7FQDFDLwD9vomAOkW8gWJ+S8A0BmXBhb5OgC/GrMGRfk/AE0awQU5/EQAPBeBBKD+SwC1FPUD+f5ZALwU9gP6/nsAhhTyA+X+nADHEJUD4v23AK4KFgPs+88ARwQ5AgT71wCRAxsC+voKABsAAAAAADz3hgLkCgcAcfW1AosLEQAt74kDrw4fAJHmVwUwFikAI+JtBsoaLwDJ360GsBs4ALTewQbpGzkA0N20Bo8bOgAj3IYGgxo7AKHZKwaBGD0AjdMIBVUSPwA9zmoDAApBABnLlwHxAEMAOMrr/+L4RQDPyrX+NPNIADPMif3R7UwAic29/DPqUQAQzn78GelgAIzMI/3563kAo804/X3siQCh0Hz9IO6WAF/USP5j8qYALtvJ/1/6twDU5VsBKQPGAJHwOwKrCNAA6PV6AoIK1wA894YC5Ao=" },
	Hit = { "OAALAAAABwAJAAAAAAAAAAAAAQCQAAAAuP8EAFAE7f/Y/QgAXwTt/9H9EQBqAvr/y/4xABcAAAD0/zcAAAAAAAAAAAAAANn/AAABAPf/1v8QAAMAzP/H/10ABAC8/7z/egAHALn/nP+AAAwAy/+T/2AAEgDb/6b/QgAtAPz/1P8HADcAAADZ/wAAAQAKAAAAAAAAAAAAAAABAFcAAAAdAAMAkAIEANsABwC1CDMA5gIIAKoJPgA3AwsAIApEAF4DEABJCC4AwgIWAFQFEwDHASwA1wAAAEgANwAAAAAAAAACAAoAAAAAADX9AAAAAAEAZfwBACYAAwAz+Q8AIwEEAAL5GgDVAQgARgD+/00EDADUAuf/bAQQAJ0C7f+vAxcAuf8BAD4CNQA6/QAABAA3ADX9AAAAAAMACQAAAAAATvgwBhj3AQAm+HQGavYFAEX11AlL7wcAhvNaC9jsCQCw8gMM7esOAPjyfAtT7RcAUfU6CV7xLwAE+HoGjfY3AE74MAYY9wQACgAAAAAANxG/+7MUAwBcEX/7xxUEAIIRKvs5FwcA6xGL+T0eCQDtEf74mSANAPwR3fgnIRIACRJ++XceFwDuESj6mxswAEsRnvtCFTcANxG/+7MUBQAIAAAAAABO+ND56AgBADH4mfl6CQUA//XL9rwPCAA79CP1nxIMAAL0GvVdEhgAJPZr978NMAAj+KH5Rwk3AE740PnoCAYACQAAAAAANxFBBE3rAwCEEZYE1ukFAAsSdQUJ5gcAcBJqBt/hCQCREugGwd8NAJMS+QZ53xcAIxK8BdXkMABNEV8Ey+o3ADcRQQRN6wcACQAAAAAAqAgV/bsEAQCBCbP8hQUEAIIPOPpZCgcAzRRe+RIKCQAwFkr5gAkOANgU/fnuBxcA3g8m+/kGLgCKCdv8+QQ3AKgIFf27BAgACwAAAAAAdu1v/R/2AgDZ65r9HvcEACnp7P39+AcAVuAc/vv6CABa3iH+UfsKALfcFf5O+w0AfNzx/af6EQAH38j9lfkXAKbjp/1m+C8AaOxx/U32NwB27W/9H/YJAAkAAAAAAKgI6wJF+wEAognZAhr8BABwEIQCTgEHAJoVTwO1AQkA4xaiA2EBDgBTFdMDy/8XADsQYQM//i4Algn8Apr7NwCoCOsCRfsKAAsAAAAAAHbtkQLhCQIAK+vFAo8KBACv5yYD7AsHAPDeTgOSCwgAAt1NA08LCgCE2zoDxAoNAIfbEAP8CREAR97qAqMJFwAK49ACvgkvAFnslgLSCTcAdu2RAuEJ" },
	Die = { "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a/3cBAYAVQZ//bYECQADBqD9eAQNAFQHE/2MBRIALwbD/egDFACHB3f9GwQXAOUKhPxPBRkACgxy/N4EHACfDO384gIeAGYOq/yvAiIAgRNp++YDJwAPFsP7LAEsAEIbqvrIATIAlx6o+s//OQBuIin6M/8+ABEjF/oN/0cAyCET+uL/XgBLJAv54wFuAI4lMPmiAH0AgiMQ+uP+kQD3HmT7Fv2eAAYfjvuC/LYAQCOB+or9yABmI8L5/P/bAO0iSPnlAfIAaSUJ+TwBAAHdJJb5sP8cAdgeb/sE/SkBKx+I+3z8QAFDI3/6jf1SAWQjwfkAAGEByCJf+aoBCAAoAAAAAACL8XL9q/UFAHDxcv2x9QkAivJu/Xj1DQD973r9BvYQAGzxcP2m9RIAUfJn/V71EwCK8WX9cfUXAJXpe/3V9hkAmOd2/f72HADW5lX9efYdALLlUf2J9iEAYdx7/Xv4IwBy2X796fgnAJzWSv1L+CwA1s1+/Vr6MgCcyFT9PPo2AJHEY/0E+zsAisFc/UT7PwDawV/9RvtFAJjDbf1S+1MA6MG7/f38ZQAXvub9P/5wAHy9tf1r/XoApr9v/dj7jwAzyP38rfiYAGXJ6fwl+KIAlMfi/D34tQBvwRb9+vnBAGnAX/13+9gACsLP/Vj95wC5v+39L/71AGi90P3u/f8AQr6S/a78DAH5wjj9afoZATvI/fyq+CIBZMnp/CT4LAGMx+L8Pvg/AWnBFv3++UsBasBg/Xr7YQERws39Sf0JACAAAAAAAIYGlQIk+wYAtQaoAv76CQD/BscCwPoNAJgFNwLT+xAA5gasAg77EwCoCCgDdfoXAMoIkQKM/BkAggrfAor8HAB+DvEDTPseAAcQGgSr+yIApRGrAx/+JwCJFwEFG/0tAP8a3wSj/zIAHR+iBYP/OwAUI+cF/ABBAD0iyQXfAE0ARCAuBb8BWwB8H44EZwNxAD8jfwV3AoMAZyM+BgYAlgDsIrgGHP6tAGgl9wbC/rsA3yRrBk4A1wDZHpEE+wLkACkfdwSDA/sAQiOABXQCDQFlIz4GAgAgAe0iuQYb/jcBaiX3BsX+RQHaJGkGUQBgAfIemgTtAmEB1h6QBP0CCgApAAAAAACL8Y4CVQoFAKbxjwJaCgkAoPCKAiEKDQBZ85UCrwoPAEPykgJ+ChIAQe6EAr0JFABl7YoCvgkXAKXtowI5ChgAjuylAiMKHABF44UCYggeAJ/ghwITCCEAMd+vAqYIIwBa3LMCXAgnAOnTfgJSBioAMNGbAoUGLQBtzrMCngYxAKzIjQI1BToA9cGjAscEPQBtwaUCvQRHANrEuAKEBVcA+ccOA4QHXwDoxh0DpQdxAD3B5QLoBX0Ac8CbAm4EkwALwjECqQKiALy/EwLRAbAAab0wAhECugA/vm4CUAPHAPPCyAKUBdQAN8gDA1UH3QBlyRcD2wfnAJDHHgPCB/oAbMHqAgQGBgFqwKECiAQdAQnCMAKnAiwBtr8TAtABOgFovTECEwJEAUa+bgJVA1EB/8LJApkFXgE/yAMDVwdhAfDIDAOVBw==" },
	Walk = { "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" },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaTextHeld4', class = 'ModuleScript', source = [=[
-- The movements of Held4, packed for CreatureClips. Made by tools/amaria/mkclips.py; do not edit. AmariaClips opens it.
return {
	Idle = { "pQELAAAABgAIAAAAAAAAAAAAYAAAAAAAqQGzAAAAAADAACkBAAAAAGP+eQEAAAAA//6kAQAAAAAAAAAAAADI/wAAPgCk/7n/AABvAI3/yv8AAKAAsv/X/wAADQFZALn/AAA+AXMAyf8AAG8BUgDX/wAApAEAAMj/AAABAAoAAAAAAAAAAABkATQAqf4CADT/ZADN/wEAkP2VAEwB+f8i/b8AuQD9//P9AAGv/v//iwAtAXT//v80AmMBPwEHAOQCjAHiAAQAMwKkAQAAAABkAQIACgAAAAAANv/6/8IDRACT+gEA7P9qAET7FwCI/acAo/8DAIv7ywCS/wMAAvwWAZP6//8UADwBRPvp/3gCeQGj//3/dQSdAZL//f/+A6QBNv/6/8IDAwAGAAAAAACh+VQF5fd4AAT3Awdd9tAA+/YIB1j2SAGY+VoF3/ecAcD5QAX496QBoflUBeX3BAAGAAAAAAA1ESj88BJ4ACMRX/tLFtIAIxFe+0wWSgE1ESf88hKbATMRMvzCEqQBNREo/PASBQAFAAAAAAD2+Dz6hAh4AK/2x/jSCdYAwPd1+ToJTQH9+en64QekAfb4PPqECAYABQAAAAAAOREOBCjsdgAaEbgEVOnVADERbQST6k0BMBG7A4/tpAE5EQ4EKOwHAAgAAAAAALAHdf+C/jIAdQra/nD/ZgByCa/+fQCiADAHCP8/AAQBxAfs/9T8SQE+BE0ADf1xAQEEHQDQ/aQBsAd1/4L+CAAMAAAAAAAe8WgAxAImAHXspABaBEYAwOu0AMcEdAAI75QA7wOhAAfybgDrAtYA+fBoAMQCAAHY8FwAbwIrAY30MgBXAVUBp/gPAGQAcQFG+BcAmQCVAZLzTAACAqQBHvFoAMQCCQAIAAAAAACwB4sAfgE4AJYHBwBHA4gAugO7/5wCsADuBBIA8QH6ADEKDgHIACoBCApUAb7/bwFCBwIBpP+kAbAHiwB+AQoADAAAAAAAHvGY/zz9LADE8KP/if1WADP0yv+S/oMAp/jx/5z/nwBG+On/Z//DAJLztP/+/fAAIu1m/+j7EAGh603/Pfs2AZHtXP+l+24B4vGP/wP9mwF18Zj/Pv2kAR7xmP88/Q==" },
	Walk = { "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" },
	Strike = { "6wALAAAAGQATAAAAAAAAAAAABwDT/9/+GAAPAEP/aftbACUAtPwl7gsBLADy+1HrFgEzAHb7g+oMATsAXfuV6gcBPQBI+2zqBgE+ADr72er+AD8AKvvn6+4AQQD6+i3wtABEAGD6VvlDAEgAV/l0Bsz/SgD0+KcLrP9NAKL41BCQ/1AAbPgcFIL/VABJ+E0Wef9ZAEP41xZ3/2gAXPgXFIT/kAAf+RUUZf+dAAT68xJM/60AhvswD0L/0QD+/ssDt//gANL/sQDy/+oAAAAAAAAAAAAAAOb/AAAKAOX/1v/3/xkAf/+T/9H/KgAN/zn/n/8zAPv+Gf+N/z4AAP8N/4b/QAAj/wT/gf9DAIj/5/5x/0kAcACg/kn/TQDMAIz+Pv9SAAQBgv44/1kAFQF//jf/awDzAIL+OP+JAPMAl/5E/5sA6QDJ/mD/swChADP/nP/SACsAuv/n/+MABADi//7/6gAAAOb/AAABAB8AAAAAAIj7AAAAAAcA8/qq//3/DQCr+aX94v8VADH32PiB/ykACPCd6ST9MQDz7TPlGPw4AJztY+KT+zwAXO1o4oT7PwCs7OzjmftBALvrKObD+0MAK+oG6iL8RwBz5oL0pv1KAHTkcvw3/04AcOOhBoUBUwAa4wYUtARWAATjXBpHBlgA6eIyHQUHWwCb4iofnAdeACrimx/ZB2MASeEtHrQHawBh4F4a5AZwAGTgwBm4BoYAduHPGX4GlADa48kZ8wWfAOrmKxjtBK0Az+voEzkDxQCx9NIJ4ADTAK/4WQRAAN8A0/oaAQsA6QCH+wMAAADqAIj7AAAAAAIAEgAAAAAApvwAAAAADABU/Av/+f8dADD7U/nA/zAA6vmj8lz/OwDD+drwQf9AAIj5LfJM/0QA8PgH9nL/VAAJ94EL0ABYACL1EA9LAV4ACPFOEPABZgDg67gOXAJsAH7qWw1KAowAQOszDS4CnQDB7oIMtgG7AOT3IQd0AM4AvPsVAxoA5ACb/CwAAQDqAKb8AAAAAAMAOgAAAAAA6/nfBAj5BABM+YAF2fcJALD27gek8xAAL/AMDYbsFQAZ6tQQcukaADjjOhQb6SAAAdr2F4/rJQDt0WkaqfApAFzMTBsI9ywAZMkLGwf9LwApyJwZQwQxAOrIghd8CjcA4cTyGEQMOwDfw1EZqgw9AOnEJBmECz4ARMb7GMQJPwCByLkY2AZAAB/Jxxvf+kEAFc7wHajqQgDe2JUcAt1DAIjnQBhY00QA8ffGEVXORQDWB4EKD81GAPcW6QI+zkcA8iU5+pTTSABsM4bwIN9JAHs87+Vs9UoAJ0Ke4Kz+SwDWRKPcSwhMAA9FcdlTE00A60I9194eTgDnPiTWqSlPAA06/dWFMlAAvzVW1qs4UgDvLb3XC0FUAM8mpdl0RlYAJyF/24lJWABkHenc8UpaAJ8bpd1bS14Ahhuq3XFLawA+IbTbpEh5AIwhqNtLSJEAFSCD3MBHlgDiIIncS0acALojSNxUQqMA/CdI3AU7qwCWK4zdUzCyAA0sAuC9JrgAICrf4tIfvQAcJ6flDhvAABolteiXE8UAhh/Z7ckKywAYFwD0RQPSAOoMdvqk/dkADgSQ/5z64ACe/QADXfnmAIr6kAQR+eoA6/nfBAj5BAAkAAAAAACtEKT8yRAGANgQSPxYEg4AahBg+ysWFAD/Dkj7XxYcAP4N8vtiEyIA9A63/DkQJgDuD9b9iwspAEoQIv8LBiwAkw/iAHP+LgDmDV0C3fcvAGYMQgPQ8zEANwdsBcrpPwAbB2gF2+lAANANNwJ8+EEAwxHg/aQLQgCoERX7mhdDAFAQ7vlZHEQANw4i+i0bRgAbCVv7NxVHAPkFj/yaD0gAIgIs/9kDSQAJAfkE1upQALb8VwWl6FgAdfunBSHnmAAP/HsF9OeyAAEAAAWS6rwAwwH5BPLqvQDhAcoEwOu/AD8CMgOh8sIAvQOJAfX5xwAfB4//6gLNACILAP4oCtMAIw4Z/XcO2gAKEKT8sBDoAK0Qo/zOEOoArRCk/MkQBQAoAAAAAADcAN/9FgkGAA4CS/6dCQwA1wXo/1kKEwDQDD8DYAobALwWmghDCCYAXyT4EMABLQAFK2IVYv0yABMuVBes+zgAEi/nF1T7PQA1MA0Yvvw+AIUw3Rfz/T8AuzBhFwsAQAC5MHkWQgNBAHkwGxW4B0MApC4JESATRQBgKoELjx9HAPsjUQW0KkkA/hyd/xYzSgDnGUz9DTZNAHoSHvjTO1AA/AyL9C4/UQDQC8rz3T9TAKELgfORQFUArA2A9IBAWwBrGLP6yjxfAEAgoP+fOGEApCInAUY3agAnKKAETzRvADMpWwWAM4UAUCnjBcsxkwDcKJ8GZi6ZAMwlRgX2LaMA3Rz8APUtrwDrEL/7MSy2AM4L7/noKb0AMAm0+T0mzQAxBTH7ExrcACUCA/1bDuUACwG9/d0J6gDcAN/9FgkGACUAAAAAAH8DMwSA7QgA3wOcBLPrFgAOBrAFxeYfAMwGuwV65jAAnwT0BB3qPQCxBBMFk+k+ABcFOAXn6D8A0wWKBW3nQAAJBxIG/ORCADkLlAfr3UUAbhTeCcvSRwBAGvQKT81IAG4cVwtZy0kA8x2fC+nJSwAUH+ULlchOAM0dHgzPx1EA/RpUDE3HUwCuG1UMM8dVAJwe6QuVyFgAfyKSCsbNWwDhI5wJsdFfAN0jAglF1G0ANSI3COfXggCcIAoI49iPAHodqQf12pMAUhylBzLbmACsG1MIXdihANsZiwoez6cAuxbvC53JrQBoEsoMkMazABIO+AxoxroAbgpuDD/JxQAKB68KN9HXAC8E1AYk4uEAogPtBGDq6ACBAz0EVO3qAH8DMwSA7QcAEgAAAAAA8wOl/4D/CwDeBaD/uP4fAF4K//9p+zYAtwxPAD/5PgBJDU4ABPlBAHAQDgCC+EQAfRZf/zz4SACdH9f9oflLACIkxfxu+1AAnSe3+6H9VwDjKEP7rf5tAMIntfuX/YoAWibQ+9b9mwD/Ii78Bv6vAEgbRv2R/dEAlgop/0f+4AA4BZH/Of/qAPMDpf+A/wgAGwAAAAAAUPgjAOsABQD89jwAmwEMABbyrACSBBcAHunWAXkMIgDN4i4DnhUsAFffJAQnHDMAdd1uBCEePQCk3IQEsh4/APjaZQTkHUEAINfzA9saRACIz9cCTRNHAHrJWAEgCUkAhsdYAFcCSwA2x47/9/xOANzHuf5T91IA7cga/hXzVwCRydn9XPFfAATJC/6w8mgAFchb/tD0ggBayVz+2vSSAMDMYP729KEAF9Kx/hz3tQAP3HP/PvzKAKbpCgBGANoAoPMoABMB5QDL9yQA8wDqAFD4IwDrAAkAEQAAAAAA8wNbAIAACACqBXoA0gAUAH8MHwGRAScABBndAvEAMQA+HX4DkwA/AI0eggMcAUMAmB1xAnoERwADGvoAFwhLAOQVGgBgCVEAwxK0/2QJWwADEqP/SwluACsTvf90CZEA3xG8/+UIswC2DhQAQgbOAFAJbQChAuQAVQReAJ8A6gDzA1sAgAAKABsAAAAAAFD43f8V/wcAhPbl/0j/EQD47x0AxgAeAI7m0gCTBSwAGN+qAU8LMwA13MoBLAw9APzazwFPDD8Az9iaAeEKQQBt1PAAXgZDAKLP7/+N/0UAJ8y7/lv3RwCpyoL9C+9JAO3KdPzg50sAK8y2+9PiTgApzv367t1SAALQevpw2lcA4tBH+hTZYAD8z3f6WdppAPfOq/q724QAFtDB+lHclQD/0gP7Fd6kAKPWt/vb4rUAr9zv/CfrxwBw5lj+vfTYAJPxZ//x++IAvfbE/2r+6gBQ+N3/Ff8=" },
	Hit = { "PQALAAAACAAKAAAAAAAAAAAAAQB6AAAAw/8EAA8E8P/4/QYAkATr/7j9DACsA/P/Kv4TAGAC+v/Q/jUAGgAAAPP/PAAAAAAAAAAAAAAAuP8AAAEA8v+1/xkABACM/4v/0QAFAH//d//oAAgAgP9F/+YADACX/zf/vQARALb/TP+EABsAz/99/1kAMQD5/6//DQA8AAAAuP8AAAEACAAAAAAAAAAAAAAAAgAQAQEAWwAIABQJNwAFAwoAGwpEAF0DDgCyCT8AOgMZABEFEQCwATEAtwAAAD0APAAAAAAAAAACAAoAAAAAADX9AAAAAAIA/voFAHkABADc+BcAmAEGALr7GQDtAgkAlgD7/18EDQDOAuf/bgQRAMUC6//IAxkAu/8BAEECOQA+/QAABwA8ADX9AAAAAAMACQAAAAAATvgwBhj3AQAs+GoGhPYFALD1dAns7wgATvOJC5HsCwCY8goM/usRAFvzFAsc7hkATvU9CVnxMwAA+H8GhfY8AE74MAYY9wQACgAAAAAANxG/+7MUAwBWEYz7jhUEAHIRTvufFggA7RFo+dMeCgDtEfn4riAOAPwR2/gvIRQACBKM+TkeGgDrETX6Yxs1AEgRo/ssFTwANxG/+7MUBQAIAAAAAABO+ND56AgCAPD3KvmYCgYAofVv9mEQCQAo9BP1uBIOABf0OPUVEhoAIPZn98gNNAAf+Jz5Twk8AE740PnoCAYACQAAAAAANxFBBE3rAwB4EYcEGuoFAOwROwUF5wgAeRKKBlbhCgCSEuwGsN8PAJAS6way3xkAJBK9BdDkNQBKEVsE3+o8ADcRQQRN6wcACgAAAAAAWAlg/xD+AQDiCSD/uP4EAO8NU/1RAwcAERPo/IgCCQAtFer8kAENAGkVSP0nABMAyBLY/VL/GgDHDz3+Qv80AOkJSf8j/jwAWAlg/xD+CAAKAAAAAAD07YcAlQMEADjt5AALBgYA8uc2ATsICADB4ngB+gkKAAvgjwGcCg4AqN59AR4KEgBb4FAB7ggYALvkEAE5BzMA7OyUAOwDPAD07YcAlQMJAAkAAAAAAFgJoADwAQEAJQqBALcCBAA0ELf/NwgHAHsV5f/rCQkAbRcUACMKDQAmF04AMwkZAPoQaQAWBjIAUAqaAHACPABYCaAA8AEKAAoAAAAAAPTtef9r/AIAHeyB/538BABR6Zr/Sf0IALreWP+L+woAWdw9/9X6DgDd2xz/8/kSADPeG//p+RgA+eI3/6n6MwDD7HD/Lfw8APTtef9r/A==" },
	Die = { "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" },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaMist', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the thin, pale mist in which those who hold each other go: it drifts off sideways, lies over the edges of what fades and breaks its outline open.
-- Dependencies: ObjectPool, QualityService, StrikeData (the dust picture), ElysiumTheme.
-- Public: start(at, wide, high) -> mist?; stop(mist): what is in the air thins out, then the emitter goes back to the pool.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local STRIKE = require(ReplicatedStorage:WaitForChild("StrikeData")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

local CFG = {
	Rate = { [0] = 5, 9, 15, 22 }, -- wisps a second, per quality level
	Seconds = { 1.6, 2.8 }, Speed = { 0.4, 1.4 }, Size = { 0.22, 0.5 }, -- of how wide the body is
	Alpha = 0.72, Drift = 2.2, Pale = 0.75, -- never a dark smoke
	Most = 6, Spare = 2, -- bodies that go at once; emitters kept
}

local pool = POOL.new(function(): Instance
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Transparency = "AmariaMist", true, 1
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	local mist = Instance.new("ParticleEmitter")
	mist.Name, mist.Enabled, mist.Texture = "Mist", false, "rbxassetid://" .. STRIKE.Assets.Dust
	mist.Shape, mist.ShapeStyle, mist.ShapeInOut = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume, Enum.ParticleEmitterShapeInOut.Outward
	mist.Speed, mist.Lifetime, mist.Drag = NumberRange.new(CFG.Speed[1], CFG.Speed[2]), NumberRange.new(CFG.Seconds[1], CFG.Seconds[2]), 0.6
	mist.SpreadAngle, mist.Rotation, mist.RotSpeed = Vector2.new(180, 20), NumberRange.new(0, 360), NumberRange.new(-12, 12)
	mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, CFG.Alpha), NumberSequenceKeypoint.new(1, 1) })
	mist.Color = ColorSequence.new(Theme.Color.Fog:Lerp(Theme.Color.Ink, CFG.Pale))
	mist.LightInfluence = 1
	mist.Parent = part
	return part
end, CFG.Spare)

local AmariaMist = {}
local flying = 0

function AmariaMist.start(at: CFrame, wide: number, high: number): Instance?
	if flying >= CFG.Most then return nil end
	flying += 1
	local part = pool:take() :: Part
	part.Size, part.CFrame = Vector3.new(wide, high, wide * 0.7), at * CFrame.new(0, high / 2, 0)
	local mist = part:FindFirstChild("Mist") :: ParticleEmitter
	mist.Size = NumberSequence.new(CFG.Size[1] * wide, CFG.Size[2] * wide)
	mist.Acceleration = at.RightVector * CFG.Drift
	mist.Rate = CFG.Rate[QualityService.GetLevel()] or CFG.Rate[1]
	part.Parent = workspace
	mist.Enabled = true
	return part
end

function AmariaMist.stop(part: Instance)
	local mist = part:FindFirstChild("Mist") :: ParticleEmitter
	mist.Enabled = false
	task.delay(CFG.Seconds[2], function()
		flying -= 1
		pool:give(part)
	end)
end

return AmariaMist
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaStrands', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the strands of "to be seen" on this client: when they land, each stops a little before whoever it strikes, wherever they stand, and points at them; never into them, never round them.
-- Dependencies: AmariaData (Strands, Ring, Near), AmariaRig. Looks only: what wounds is AmariaReach, on the server.
-- Public: new(who) -> strands; strands:aim(own, pose, place, prey, seconds?, dt) bends `pose` (seconds: into its blow, nil when it does not strike; own: a free table of this creature).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("AmariaData")) :: any
local RIG = require(ReplicatedStorage:WaitForChild("AmariaRig")) :: any

local CFG = {
	Room = 1.6, Side = 0.9, -- studs from the middle of whoever it is to a tip: in front of them, and how much more beside their shoulders
	Close = 5.5, Away = 10, -- studs: nearer than Close they come round from the sides, from Away on they stand in a half ring
	Least = 1.5, Wide = 65, -- it follows nobody nearer than this (studs) or farther to its side (degrees)
	Follow = 16, Let = 9, -- how fast the ring goes with whoever it is, and how fast it lets go
	Feet = 3, High = 3, -- studs from a player's root part to the ground; how much higher or lower than itself they may stand
	Press = 1.5, -- studs to that side from which on they do
	Up = 0.35, -- how much the strands bend upwards while they bend outwards
}

type Strand = { names: { string }, rests: { Vector3 }, steps: { Vector3 }, long: number, side: number, ring: { number }, near: { number } }

local AmariaStrands = {}
AmariaStrands.__index = AmariaStrands

-- The shortest turn from one way to another (both of length 1).
local function turn(from: Vector3, to: Vector3): CFrame
	local axis = from:Cross(to)
	local w = 1 + from:Dot(to)
	if w < 1e-4 then return CFrame.fromAxisAngle(if math.abs(from.Y) < 0.9 then from:Cross(Vector3.yAxis).Unit else Vector3.xAxis, math.pi) end
	return CFrame.new(0, 0, 0, axis.X, axis.Y, axis.Z, w)
end

function AmariaStrands.new(who: string): any
	local rig, list = RIG[who], {} :: { Strand }
	for i, ring in DATA.Ring do
		local names = { `Pull{i}_1`, `Pull{i}_2`, `Pull{i}_3` }
		if not rig[names[1]] then continue end
		local steps, rests, long = {}, {}, 0
		for k, name in names do
			steps[k] = (if k < 3 then rig[names[k + 1]].pivot else rig[name].tip) - rig[name].pivot
			rests[k] = steps[k].Unit
			long += steps[k].Magnitude
		end
		table.insert(list, { names = names, rests = rests, steps = steps, long = long, side = if i % 2 == 1 then -1 else 1, ring = ring, near = DATA.Near[i] })
	end
	return setmetatable({ rig = rig, strands = list, info = DATA.Strands[who] }, AmariaStrands)
end

-- Where a bone is, seen from the ground under the creature.
local function where(rig: any, pose: { [string]: CFrame }, name: string): CFrame
	local bone = rig[name]
	local own = pose[name] or CFrame.identity
	if not bone.parent then return CFrame.new(bone.pivot) * own end
	return where(rig, pose, bone.parent) * CFrame.new(bone.pivot - rig[bone.parent].pivot) * own
end

-- Where the tip belongs: `at` is the ground under whoever it is, seen from the creature.
local function goal(strand: Strand, at: Vector3, flip: number): Vector3
	local flat = Vector3.new(at.X, 0, at.Z)
	local far = math.clamp((flat.Magnitude - CFG.Close) / (CFG.Away - CFG.Close), 0, 1)
	local ring, near = strand.ring, strand.near
	local angle = flip * math.rad(near[1] + (ring[1] - near[1]) * far)
	local back = -flat.Unit
	local side = Vector3.new(-back.Z, 0, back.X)
	return at + (back * math.cos(angle) + side * math.sin(angle)) * (CFG.Room + CFG.Side * math.abs(math.sin(angle))) + Vector3.yAxis * (near[2] + (ring[2] - near[2]) * far)
end

-- Three stretches from the root of the strand to the goal, bent evenly outwards, as the movement itself was made.
local function reach(strand: Strand, pose: { [string]: CFrame }, chest: CFrame, root: Vector3, to: Vector3, flip: number, weight: number)
	local way = to - root
	local long = math.max(way.Magnitude, 0.01)
	local ahead = way / long
	local bend = math.acos(math.clamp((3 * math.min(long, strand.long * 0.998) / strand.long - 1) / 2, -0.3, 1))
	local out = Vector3.new(strand.side * flip, CFG.Up, 0)
	out = (out - ahead * out:Dot(ahead)).Unit
	local before = chest.Rotation
	for k, name in strand.names do
		local angle = (2 - k) * bend
		local now = turn(before:VectorToWorldSpace(strand.rests[k]), ahead * math.cos(angle) + out * math.sin(angle)) * before
		local was = pose[name] or CFrame.identity
		pose[name] = was:Lerp(before:Inverse() * now + was.Position, weight)
		before = now
	end
end

function AmariaStrands.aim(self: any, own: any, pose: { [string]: CFrame }, place: CFrame, prey: Model?, seconds: number?, dt: number)
	local at = self.info.at
	if not seconds or seconds < at[1] or seconds > at[4] then
		own.ring, own.held = nil, 0
		return
	end
	local root = prey and prey:FindFirstChild("HumanoidRootPart") :: BasePart?
	local found = false
	if root then
		local spot = place:PointToObjectSpace(root.Position) - Vector3.yAxis * CFG.Feet
		spot = Vector3.new(spot.X, math.clamp(spot.Y, -CFG.High, CFG.High), spot.Z)
		local flat = Vector3.new(spot.X, 0, spot.Z).Magnitude
		if flat > CFG.Least and flat < self.info.far and math.deg(math.abs(math.atan2(spot.X, -spot.Z))) < CFG.Wide then
			found = true
			-- one strand alone goes past them on the side they do not stand on, also when they press against the shoulder it grows from
			if not own.ring then own.flip = if #self.strands == 1 and spot.X * self.strands[1].side > CFG.Press then -1 else 1 end
			own.ring = if own.ring then own.ring:Lerp(spot, 1 - math.exp(-CFG.Follow * dt)) else spot
		end
	end
	-- whoever gets away from it is let go: the strands come down on the empty place, as the movement has them
	own.held = if found and seconds < at[2] then 1 else math.clamp((own.held or 0) + (if found then CFG.Let else -CFG.Let) * dt, 0, 1)
	if not own.ring or own.held <= 0 then return end
	local u = math.clamp((seconds - at[1]) / (at[2] - at[1]), 0, 1) * math.clamp((at[4] - seconds) / (at[4] - at[3]), 0, 1) * own.held
	u = u * u * (3 - 2 * u)
	if u <= 0 then return end
	local chest = where(self.rig, pose, "Chest")
	local middle = self.rig.Chest.pivot
	for _, strand in self.strands do
		local first = strand.names[1]
		local from = (chest * CFrame.new(self.rig[first].pivot - middle) * (pose[first] or CFrame.identity)).Position
		reach(strand, pose, chest, from, goal(strand, own.ring, own.flip), own.flip, u)
	end
end

return AmariaStrands
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.AmariaPoses', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how Amaria's corrupted people look at a moment on this client: they stand, go as fast as they really go, get up from their rest, strike, are struck, and go part by part.
-- Dependencies: AmariaData, AmariaRig, AmariaClips, AmariaMist, AmariaStrands, AmariaRestPoses, CreatureClips. CreaturePoses.Amaria<Wish><Stage> are made here.
-- Public: of(kind) -> { Parts, new, update, show, drop } as CreaturePoses describes them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("AmariaData")) :: any
local RIG = require(ReplicatedStorage:WaitForChild("AmariaRig")) :: any
local BOOKS = require(ReplicatedStorage:WaitForChild("AmariaClips")) :: any
local MIST = require(ReplicatedStorage:WaitForChild("AmariaMist")) :: any
local STRANDS = require(ReplicatedStorage:WaitForChild("AmariaStrands")) :: any
local REST = require(ReplicatedStorage:WaitForChild("AmariaRestPoses")) :: any
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any

local CFG = {
	Ease = { Idle = 0.4, Walk = 0.3, Strike = 0.15, Hit = 0.05, Die = 0.1, Rest = 0.4, Rise = 0.3 }, -- seconds into each clip
	Follow = 8, -- how fast its steps follow how fast it goes
	Away = 1.6, -- studs a second: faster than this, and it forgets the blow
	Go = 0.6, Stop = 0.35, -- studs a second from which on it walks, and under which it stands again
	Turning = 1.1, -- studs a second its feet go for every radian a second it turns on the spot
	Settle = 3, -- seconds one that can rest stands still, hunting nobody, before it lies down again
}
local PLAYS = { strike = "Strike", stunned = "Hit", dying = "Die" } -- the clip that belongs to a mode
local FPS = 60

local function within(now: number, span: { number }): number
	return math.clamp((now - span[1]) / math.max(span[2] - span[1], 0.01), 0, 1)
end

local AmariaPoses = {}

function AmariaPoses.of(kind: string): any
	if DATA.Rest[kind] then return REST.of(kind) end -- a shadow has no bones to bake
	local who = DATA.Who[kind]
	local hidden, mist = DATA.Hidden[who], DATA.Mist[who]
	local strands = DATA.Strands[who] and STRANDS.new(who)
	local Looks = { Parts = RIG[who] }

	function Looks.new(seed: number): any
		local clips = BOOKS.of(who)
		return { pose = {}, mix = CLIPS.mix(), clips = clips, clip = "", at = nil, step = seed * 0.37 % 1, idle = seed * 137 % clips.frames.Idle, up = 0, still = 0 }
	end

	-- One that rests lies as long as nobody is there; it gets up once, and lies down again the same way. Returns the clip and its picture, or nil once it stands.
	local function rising(state: any, roams: boolean, pace: number, dt: number): (string?, number)
		local most = state.clips.frames.Rise
		if not most then return nil, 0 end
		state.still = if roams and pace < CFG.Stop then state.still + dt else 0
		local down = roams and (state.up == 0 or state.up < most or state.still > CFG.Settle)
		state.up = math.clamp(state.up + (if down then -dt else dt) * FPS, 0, most)
		if state.up >= most then return nil, 0 end
		if state.up > 0 then return "Rise", state.up end
		state.rest = ((state.rest or 0) + dt * FPS) % state.clips.frames.Rest
		return "Rest", state.rest
	end

	function Looks.update(body: any, dt: number, since: number): ({ [string]: CFrame }, CFrame)
		local own, state, model = body.own, body.state, body.model
		local clips: any, pose = state.clips, state.pose
		local frames = clips.frames
		local dying = body.hum.Health <= 0
		local place = body.root.CFrame * CFrame.new(0, -body.lift, 0)

		-- how fast it goes, from where it is drawn
		local was = own.place
		own.pace = own.pace or 0
		if was and dt > 0 then
			local way = was:PointToObjectSpace(place.Position)
			local _, about = was:ToObjectSpace(place):ToEulerAnglesYXZ()
			local pace = math.clamp(-way.Z / dt, -12, 16) + math.abs(math.clamp(about / dt, -4, 4)) * CFG.Turning
			own.pace += (pace - own.pace) * (1 - math.exp(-CFG.Follow * dt))
		end
		own.place = place

		local mode = model:GetAttribute("Mode")
		local clip: string? = if dying then PLAYS.dying else PLAYS[mode]
		-- struck: it finishes what the blow began, unless it has to go somewhere or strikes
		if mode == "stunned" and not dying then
			own.struck, own.struckAt = since, model:GetAttribute("At")
		elseif own.struck then
			own.struck += dt
			if clip or own.pace > CFG.Away or own.struck * FPS >= frames.Hit then own.struck = nil else clip, since = "Hit", own.struck end
		end
		if clip and not dying and since * FPS >= frames[clip] then clip = nil end
		local key = if clip == "Hit" then own.struckAt elseif clip then model:GetAttribute("At") else nil
		local at = 0
		if clip then
			at = math.min(since * FPS, frames[clip]) -- a dead one keeps the last picture
			state.up = frames.Rise or 0
		else
			clip, at = rising(state, mode == "roam", own.pace, dt)
			if not clip then
				if own.pace < (if state.clip == "Walk" then CFG.Stop else CFG.Go) then
					state.idle = (state.idle + dt * FPS) % frames.Idle
					clip, at = "Idle", state.idle
				else -- its feet hold the ground: the clip goes on by the way it has gone
					state.step = (state.step + own.pace / clips.walk * dt * FPS / frames.Walk) % 1
					clip, at = "Walk", state.step * frames.Walk
				end
			end
		end
		if clip ~= state.clip or key ~= state.at then
			CLIPS.start(state.mix, CFG.Ease[clip :: string])
			state.clip, state.at = clip, key
		end
		clips.book:sample(clip, at, pose)
		if strands then strands:aim(own, pose, place, body.prey, if clip == "Strike" then at / FPS else nil, dt) end
		CLIPS.apply(state.mix, pose, dt)
		own.seconds = at / FPS
		return pose, place
	end

	-- How far a part has gone: 0 there, 1 gone.
	local function gone(state: any, name: string, seconds: number): number
		if name == "Two" then
			return if state.clip == "Die" then math.max(1 - within(seconds, { DATA.Two.from, DATA.Two.to }), within(seconds, state.clips.fades.Two)) else 1
		end
		if state.clip == "Die" then
			local span = state.clips.fades[name] or state.clips.fades.Body
			return within(seconds, span)
		end
		local span = hidden and hidden[name] and hidden[name][state.clip]
		return if span and seconds >= span[1] and seconds <= span[2] then 1 else 0
	end

	function Looks.show(body: any, _dt: number, _now: number, _dist: number, _dark: number, faded: number)
		local own, state, view = body.own, body.state, body.meshes
		local seconds = own.seconds or 0
		for name, shape in view.shapes do
			local away = math.max(faded, gone(state, name, seconds))
			for _, piece in shape.sets[shape.detail].pieces do
				local clear = piece:GetAttribute("Clear") or 0 -- a skin one sees through
				local wanted = 1 - math.floor((1 - clear) * (1 - away) * 40 + 0.5) / 40
				if piece.Transparency ~= wanted then piece.Transparency = wanted end
			end
		end
		if not mist then return end
		local airs = state.clip == "Die" and seconds >= mist.from and seconds < mist.to
		if airs and not own.mist and not own.misted then
			own.mist, own.misted = MIST.start(own.place, mist.wide, mist.high), true
		elseif own.mist and not airs then
			MIST.stop(own.mist)
			own.mist = nil
		end
	end

	function Looks.drop(body: any)
		if body.own.mist then MIST.stop(body.own.mist) end
		body.own.mist = nil
	end

	return Looks
end

return AmariaPoses
]=] })
table.insert(NEW, { path = 'ServerScriptService.AmariaReach', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: where what Amaria's corrupted people strike with is, picture by picture, as CreatureReach has it for the others: the same arms, strands and bodies that are seen, and only while they come down.
-- Dependencies: AmariaRestMotion. Made by tools/amaria/mkclips.py from the clips; do not edit.
-- Public: AmariaReach[who] = { thick, Strike = { hit = { from, to }, free, frames, near = { [0] = { [picture - hit[1] + 1] = lines } } } }; a line is a row of x, y, z: studs from the spot on the ground under it, forward -Z; thick: studs round a line.
local AmariaReach: { [string]: any } = {
	Known1 = { thick = 0.47, Strike = { hit = { 49, 55 }, free = 179, frames = 191, near = { [0] = {
		{ { -2.1, 3.6, -2, -1.2, 2.7, -2.8 }, { 1.8, 3.1, -1.9, 1.2, 2, -2.5 }, { 0.3, 2.7, -0.6, 0.3, 3.9, -1.3 }, { -0.3, 2.7, -0.6, -0.3, 3.9, -1.3 } },
		{ { -1.8, 3, -2.2, -1.1, 1.9, -2.8 }, { 1.5, 2.9, -1.9, 1.2, 1.5, -2.4 }, { 0.3, 2.7, -0.8, 0.3, 3.8, -1.6 }, { -0.3, 2.7, -0.8, -0.3, 3.8, -1.6 } },
		{ { -1.4, 2.6, -2.3, -1.1, 1.3, -2.7 }, { 1.5, 2.6, -2.1, 1.1, 1.2, -2.4 }, { 0.3, 2.5, -1, 0.3, 3.5, -1.9 }, { -0.3, 2.5, -1, -0.3, 3.5, -1.9 } },
		{ { -1.4, 2.2, -2.6, -1, 0.8, -2.8 }, { 1.4, 2.2, -2.5, 1, 0.8, -2.8 }, { 0.3, 2.4, -1.2, 0.3, 3.1, -2.4 }, { -0.3, 2.4, -1.2, -0.3, 3.1, -2.4 } },
		{ { -1.3, 1.8, -2.9, -0.8, 0.5, -3.2 }, { 1.3, 1.8, -2.9, 0.8, 0.5, -3.2 }, { 0.3, 2.2, -1.5, 0.3, 2.7, -2.7 }, { -0.3, 2.2, -1.5, -0.3, 2.7, -2.7 } },
		{ { -1.3, 1.7, -3, -0.7, 0.4, -3.3 }, { 1.3, 1.7, -3, 0.7, 0.4, -3.3 }, { 0.3, 2.1, -1.5, 0.3, 2.6, -2.8 }, { -0.3, 2.1, -1.5, -0.3, 2.6, -2.8 } },
		{ { -1.3, 1.6, -3.1, -0.6, 0.3, -3.3 }, { 1.3, 1.6, -3.1, 0.6, 0.3, -3.3 }, { 0.3, 2.1, -1.6, 0.3, 2.4, -2.9 }, { -0.3, 2.1, -1.6, -0.3, 2.4, -2.9 } },
	} } } },
	Known2 = { thick = 0.63, Strike = { hit = { 55, 61 }, free = 200, frames = 212, near = { [0] = {
		{ { -2.7, 4.5, -2.8, -1.6, 3.2, -3.7 }, { 2, 3.9, -2.4, 1.6, 2.3, -3.3 }, { 0.4, 3.5, -0.9, 0.4, 5.1, -1.9 }, { -0.4, 3.5, -0.9, -0.4, 5.1, -1.9 } },
		{ { -1.9, 3.7, -2.8, -1.5, 2, -3.7 }, { 1.9, 3.6, -2.6, 1.5, 1.8, -3.1 }, { 0.4, 3.5, -1.1, 0.4, 4.8, -2.3 }, { -0.4, 3.5, -1.1, -0.4, 4.8, -2.3 } },
		{ { -1.9, 3.2, -3.1, -1.4, 1.4, -3.6 }, { 1.9, 3.2, -3, 1.4, 1.4, -3.3 }, { 0.4, 3.3, -1.4, 0.4, 4.4, -2.8 }, { -0.4, 3.3, -1.4, -0.4, 4.4, -2.8 } },
		{ { -1.8, 2.7, -3.5, -1.2, 0.9, -3.8 }, { 1.8, 2.7, -3.5, 1.2, 0.9, -3.8 }, { 0.4, 3, -1.7, 0.4, 3.9, -3.3 }, { -0.4, 3, -1.7, -0.4, 3.9, -3.3 } },
		{ { -1.7, 2.4, -3.9, -1, 0.7, -4.3 }, { 1.7, 2.4, -3.9, 1, 0.7, -4.3 }, { 0.4, 2.9, -1.9, 0.4, 3.6, -3.6 }, { -0.4, 2.9, -1.9, -0.4, 3.6, -3.6 } },
		{ { -1.7, 2.2, -4, -0.9, 0.5, -4.4 }, { 1.7, 2.2, -4, 0.9, 0.5, -4.4 }, { 0.4, 2.8, -2, 0.4, 3.4, -3.7 }, { -0.4, 2.8, -2, -0.4, 3.4, -3.7 } },
		{ { -1.7, 2.1, -4.1, -0.9, 0.4, -4.4 }, { 1.7, 2.1, -4.1, 0.9, 0.4, -4.4 }, { 0.4, 2.8, -2.1, 0.4, 3.2, -3.8 }, { -0.4, 2.8, -2.1, -0.4, 3.2, -3.8 } },
	} } } },
	Known3 = { thick = 0.87, Strike = { hit = { 61, 68 }, free = 226, frames = 238, near = { [0] = {
		{ { -4, 6.7, -3.7, -2.3, 5.2, -5.2 }, { 3.5, 5.9, -3.4, 2.3, 3.8, -4.6 }, { 0.6, 5, -1.1, 0.6, 7.2, -2.4 }, { -0.6, 5, -1.1, -0.6, 7.2, -2.4 } },
		{ { -3.6, 6, -4, -2.2, 4.1, -5.2 }, { 2.8, 5.4, -3.5, 2.2, 3, -4.5 }, { 0.6, 4.9, -1.3, 0.6, 7, -2.7 }, { -0.6, 4.9, -1.3, -0.6, 7, -2.7 } },
		{ { -2.7, 5.1, -4, -2, 2.8, -5.1 }, { 2.7, 5, -3.7, 2.1, 2.5, -4.4 }, { 0.6, 4.8, -1.6, 0.6, 6.7, -3.2 }, { -0.6, 4.8, -1.6, -0.6, 6.7, -3.2 } },
		{ { -2.6, 4.5, -4.4, -1.9, 2, -5 }, { 2.7, 4.5, -4.2, 2, 1.9, -4.7 }, { 0.6, 4.6, -2, 0.6, 6.2, -3.9 }, { -0.6, 4.6, -2, -0.6, 6.2, -3.9 } },
		{ { -2.6, 3.9, -4.9, -1.7, 1.4, -5.3 }, { 2.6, 3.9, -4.8, 1.7, 1.4, -5.2 }, { 0.6, 4.3, -2.4, 0.6, 5.6, -4.5 }, { -0.6, 4.3, -2.4, -0.6, 5.6, -4.5 } },
		{ { -2.4, 3.4, -5.3, -1.4, 1, -5.8 }, { 2.4, 3.4, -5.3, 1.4, 1, -5.8 }, { 0.6, 4.1, -2.7, 0.6, 5.1, -5 }, { -0.6, 4.1, -2.7, -0.6, 5.1, -5 } },
		{ { -2.4, 3.2, -5.6, -1.3, 0.8, -6.1 }, { 2.4, 3.2, -5.6, 1.3, 0.8, -6.1 }, { 0.6, 4, -2.8, 0.6, 4.8, -5.2 }, { -0.6, 4, -2.8, -0.6, 4.8, -5.2 } },
		{ { -2.4, 3, -5.7, -1.2, 0.6, -6.2 }, { 2.4, 3, -5.7, 1.2, 0.6, -6.2 }, { 0.6, 3.9, -2.9, 0.6, 4.6, -5.3 }, { -0.6, 3.9, -2.9, -0.6, 4.6, -5.3 } },
	} } } },
	Known4 = { thick = 1.25, Strike = { hit = { 67, 74 }, free = 246, frames = 258, near = { [0] = {
		{ { -5.5, 8.7, -5.5, -3.4, 6.2, -7.4 }, { 4.2, 7.8, -4.9, 3.4, 4.4, -6.5 }, { 0.9, 7, -1.8, 0.9, 10, -3.8 }, { -0.9, 7, -1.8, -0.9, 10, -3.8 } },
		{ { -4.1, 7.5, -5.6, -3.2, 4.2, -7.3 }, { 4.1, 7.3, -5.1, 3.3, 3.7, -6.2 }, { 0.9, 6.9, -2.1, 0.9, 9.7, -4.4 }, { -0.9, 6.9, -2.1, -0.9, 9.7, -4.4 } },
		{ { -4, 6.7, -6, -3.1, 3.2, -7.1 }, { 4.1, 6.6, -5.7, 3.1, 3, -6.5 }, { 0.9, 6.6, -2.6, 0.9, 9.1, -5.2 }, { -0.9, 6.6, -2.6, -0.9, 9.1, -5.2 } },
		{ { -3.9, 5.9, -6.6, -2.8, 2.3, -7.3 }, { 4, 5.8, -6.5, 2.9, 2.2, -7 }, { 0.9, 6.3, -3.1, 0.9, 8.3, -6.1 }, { -0.9, 6.3, -3.1, -0.9, 8.3, -6.1 } },
		{ { -3.8, 5.1, -7.2, -2.5, 1.6, -7.8 }, { 3.8, 5.1, -7.2, 2.5, 1.6, -7.8 }, { 0.9, 5.9, -3.6, 0.9, 7.5, -6.8 }, { -0.9, 5.9, -3.6, -0.9, 7.5, -6.8 } },
		{ { -3.7, 4.7, -7.8, -2.2, 1.3, -8.6 }, { 3.7, 4.7, -7.8, 2.2, 1.3, -8.6 }, { 0.9, 5.7, -3.9, 0.9, 7, -7.2 }, { -0.9, 5.7, -3.9, -0.9, 7, -7.2 } },
		{ { -3.6, 4.3, -8, -2.1, 1, -8.7 }, { 3.6, 4.3, -8, 2.1, 1, -8.7 }, { 0.9, 5.6, -4, 0.9, 6.7, -7.4 }, { -0.9, 5.6, -4, -0.9, 6.7, -7.4 } },
		{ { -3.6, 4.1, -8.1, -2, 0.7, -8.8 }, { 3.6, 4.1, -8.1, 2, 0.7, -8.8 }, { 0.9, 5.5, -4.1, 0.9, 6.4, -7.6 }, { -0.9, 5.5, -4.1, -0.9, 6.4, -7.6 } },
	} } } },
	Seen1 = { thick = 0.5, Strike = { hit = { 56, 64 }, free = 138, frames = 150, near = { [0] = {
		{ { -1.4, 4.3, -1.2, -1.2, 2.8, -3.1 }, { 1.4, 4.3, -1.2, 1.2, 2.8, -3.1 } },
		{ { -1.4, 4.3, -1.4, -1.1, 2.9, -3.3 }, { 1.4, 4.3, -1.4, 1.1, 2.9, -3.3 } },
		{ { -1.4, 4.2, -1.6, -1, 3.1, -3.7 }, { 1.4, 4.2, -1.6, 1, 3.1, -3.7 } },
		{ { -1.4, 4.2, -1.8, -1, 3.2, -4 }, { 1.4, 4.2, -1.8, 1, 3.2, -4 } },
		{ { -1.4, 4.1, -1.9, -1, 3.3, -4.2 }, { 1.4, 4.1, -1.9, 1, 3.3, -4.2 } },
		{ { -1.4, 4.1, -2, -1, 3.4, -4.3 }, { 1.4, 4.1, -2, 1, 3.4, -4.3 } },
		{ { -1.4, 4.1, -2.1, -1, 3.4, -4.4 }, { 1.4, 4.1, -2.1, 1, 3.4, -4.4 } },
		{ { -1.4, 4.1, -2.1, -1, 3.4, -4.4 }, { 1.4, 4.1, -2.1, 1, 3.4, -4.4 } },
		{ { -1.4, 4.1, -2.1, -1, 3.4, -4.4 }, { 1.4, 4.1, -2.1, 1, 3.4, -4.4 } },
	} } } },
	Seen2 = { thick = 0.5, Strike = { hit = { 64, 71 }, free = 156, frames = 168, near = { [0] = {
		{ { -1.8, 5.7, -1.9, -1.5, 3.9, -4.7 }, { 1.8, 5.7, -1.9, 1.5, 3.9, -4.7 }, { 1.5, 4.9, -1.9, 1.8, 3.9, -1.6 }, { 1.8, 3.9, -1.6, 2.3, 3.3, -2.3 }, { 2.3, 3.3, -2.3, 2.4, 3.7, -3.3 } },
		{ { -1.8, 5.7, -2.2, -1.4, 4.1, -5.1 }, { 1.8, 5.7, -2.2, 1.4, 4.1, -5.1 }, { 1.5, 4.9, -2.1, 1.7, 3.8, -2.4 }, { 1.7, 3.8, -2.4, 1.7, 3.2, -3.2 }, { 1.7, 3.2, -3.2, 1.5, 3.4, -4.2 } },
		{ { -1.8, 5.6, -2.4, -1.3, 4.3, -5.4 }, { 1.8, 5.6, -2.4, 1.3, 4.3, -5.4 }, { 1.5, 4.8, -2.3, 1.2, 4.2, -3.2 }, { 1.2, 4.2, -3.2, 0.9, 3.7, -4.1 }, { 0.9, 3.7, -4.1, 0.6, 3.2, -5 } },
		{ { -1.8, 5.6, -2.6, -1.3, 4.5, -5.7 }, { 1.8, 5.6, -2.6, 1.3, 4.5, -5.7 }, { 1.5, 4.8, -2.5, 1.1, 4.2, -3.4 }, { 1.1, 4.2, -3.4, 0.7, 3.7, -4.2 }, { 0.7, 3.7, -4.2, 0.3, 3.3, -5.1 } },
		{ { -1.8, 5.5, -2.7, -1.3, 4.5, -5.9 }, { 1.8, 5.5, -2.7, 1.3, 4.5, -5.9 }, { 1.5, 4.8, -2.6, 1.1, 4.2, -3.5 }, { 1.1, 4.2, -3.5, 0.7, 3.7, -4.3 }, { 0.7, 3.7, -4.3, 0.2, 3.3, -5.2 } },
		{ { -1.8, 5.5, -2.8, -1.3, 4.6, -6 }, { 1.8, 5.5, -2.8, 1.3, 4.6, -6 }, { 1.5, 4.7, -2.6, 1.1, 4.1, -3.6 }, { 1.1, 4.1, -3.6, 0.7, 3.7, -4.4 }, { 0.7, 3.7, -4.4, 0.2, 3.3, -5.3 } },
		{ { -1.8, 5.5, -2.9, -1.3, 4.6, -6.1 }, { 1.8, 5.5, -2.9, 1.3, 4.6, -6.1 }, { 1.5, 4.7, -2.7, 1.1, 4.1, -3.6 }, { 1.1, 4.1, -3.6, 0.7, 3.7, -4.4 }, { 0.7, 3.7, -4.4, 0.2, 3.3, -5.3 } },
		{ { -1.8, 5.5, -2.9, -1.3, 4.6, -6.1 }, { 1.8, 5.5, -2.9, 1.3, 4.6, -6.1 }, { 1.5, 4.7, -2.7, 1.1, 4.1, -3.6 }, { 1.1, 4.1, -3.6, 0.7, 3.7, -4.5 }, { 0.7, 3.7, -4.5, 0.2, 3.3, -5.3 } },
	} } } },
	Seen3 = { thick = 0.55, Strike = { hit = { 60, 68 }, free = 209, frames = 221, near = { [0] = {
		{ { -2.4, 7.1, -0.6, -3.2, 5.2, 0 }, { -3.2, 5.2, 0, -4.9, 4.9, -0.6 }, { -4.9, 4.9, -0.6, -5.7, 6.3, -1.7 }, { 2.1, 7, -0.9, 2.7, 5.2, -0.2 }, { 2.7, 5.2, -0.2, 4.4, 4.6, -0.3 }, { 4.4, 4.6, -0.3, 5.9, 5.5, -1.1 }, { 1.5, 8, 0, 2.7, 6.5, 0.2 }, { 2.7, 6.5, 0.2, 4.3, 6.2, -0.8 }, { 4.3, 6.2, -0.8, 5.3, 7.5, -2.1 } },
		{ { -2.4, 6.9, -1.1, -3.1, 5, -0.6 }, { -3.1, 5, -0.6, -4.4, 4.4, -1.7 }, { -4.4, 4.4, -1.7, -5, 5.6, -3.1 }, { 2.1, 6.9, -1.5, 2.6, 5, -0.8 }, { 2.6, 5, -0.8, 4.1, 4.2, -1.4 }, { 4.1, 4.2, -1.4, 5.2, 5, -2.8 }, { 1.5, 8, -0.6, 2.5, 6.3, -0.7 }, { 2.5, 6.3, -0.7, 3.8, 5.7, -1.9 }, { 3.8, 5.7, -1.9, 4.6, 6.7, -3.6 } },
		{ { -2.4, 6.8, -1.7, -3, 4.8, -1.5 }, { -3, 4.8, -1.5, -3.6, 3.9, -3 }, { -3.6, 3.9, -3, -3.6, 4.8, -4.7 }, { 2.1, 6.7, -1.9, 2.7, 4.8, -1.4 }, { 2.7, 4.8, -1.4, 3.6, 3.8, -2.6 }, { 3.6, 3.8, -2.6, 3.9, 4.5, -4.3 }, { 1.5, 7.9, -1.2, 2.2, 6.2, -1.7 }, { 2.2, 6.2, -1.7, 3, 5.3, -3.2 }, { 3, 5.3, -3.2, 3.3, 5.8, -5.3 } },
		{ { -2.4, 6.7, -2.2, -2.7, 4.7, -2.9 }, { -2.7, 4.7, -2.9, -2.6, 3.7, -4.5 }, { -2.6, 3.7, -4.5, -2, 4, -6.4 }, { 2.2, 6.5, -2.3, 2.6, 4.6, -2.7 }, { 2.6, 4.6, -2.7, 2.7, 3.5, -4.2 }, { 2.7, 3.5, -4.2, 2.2, 3.9, -6 }, { 1.5, 7.8, -1.8, 1.8, 6.4, -3.1 }, { 1.8, 6.4, -3.1, 1.9, 5.5, -4.7 }, { 1.9, 5.5, -4.7, 1.9, 4.9, -6.8 } },
		{ { -2.3, 6.5, -2.6, -1.8, 5.3, -4.2 }, { -1.8, 5.3, -4.2, -1.3, 4.4, -5.7 }, { -1.3, 4.4, -5.7, -0.7, 3.5, -7.4 }, { 2.2, 6.3, -2.6, 1.7, 5.2, -4.2 }, { 1.7, 5.2, -4.2, 1.2, 4.3, -5.7 }, { 1.2, 4.3, -5.7, 0.6, 3.5, -7.4 }, { 1.5, 7.6, -2.2, 1.3, 6.5, -3.8 }, { 1.3, 6.5, -3.8, 1.1, 5.6, -5.4 }, { 1.1, 5.6, -5.4, 0.8, 4.6, -7.2 } },
		{ { -2.3, 6.4, -2.8, -1.7, 5.2, -4.4 }, { -1.7, 5.2, -4.4, -1, 4.3, -6 }, { -1, 4.3, -6, -0.2, 3.5, -7.5 }, { 2.2, 6.2, -2.8, 1.5, 5.1, -4.4 }, { 1.5, 5.1, -4.4, 0.8, 4.3, -5.9 }, { 0.8, 4.3, -5.9, 0.1, 3.6, -7.5 }, { 1.5, 7.5, -2.5, 1.2, 6.4, -4 }, { 1.2, 6.4, -4, 0.8, 5.4, -5.6 }, { 0.8, 5.4, -5.6, 0.3, 4.5, -7.4 } },
		{ { -2.3, 6.3, -3.1, -1.6, 5.1, -4.7 }, { -1.6, 5.1, -4.7, -0.9, 4.2, -6.2 }, { -0.9, 4.2, -6.2, -0.2, 3.4, -7.7 }, { 2.2, 6.1, -2.9, 1.5, 5, -4.5 }, { 1.5, 5, -4.5, 0.8, 4.2, -6 }, { 0.8, 4.2, -6, 0, 3.5, -7.6 }, { 1.5, 7.4, -2.8, 1.2, 6.3, -4.3 }, { 1.2, 6.3, -4.3, 0.8, 5.3, -5.9 }, { 0.8, 5.3, -5.9, 0.3, 4.4, -7.7 } },
		{ { -2.3, 6.2, -3.2, -1.6, 5, -4.8 }, { -1.6, 5, -4.8, -0.9, 4.1, -6.3 }, { -0.9, 4.1, -6.3, -0.1, 3.3, -7.9 }, { 2.2, 6, -3.1, 1.5, 4.9, -4.7 }, { 1.5, 4.9, -4.7, 0.8, 4.1, -6.2 }, { 0.8, 4.1, -6.2, 0, 3.4, -7.7 }, { 1.6, 7.3, -3, 1.2, 6.2, -4.5 }, { 1.2, 6.2, -4.5, 0.8, 5.2, -6.1 }, { 0.8, 5.2, -6.1, 0.2, 4.3, -7.9 } },
		{ { -2.3, 6.1, -3.4, -1.6, 4.9, -5 }, { -1.6, 4.9, -5, -0.9, 4, -6.5 }, { -0.9, 4, -6.5, -0.1, 3.2, -8 }, { 2.2, 5.9, -3.2, 1.5, 4.9, -4.8 }, { 1.5, 4.9, -4.8, 0.8, 4.1, -6.3 }, { 0.8, 4.1, -6.3, -0.1, 3.4, -7.8 }, { 1.6, 7.3, -3.1, 1.2, 6.1, -4.7 }, { 1.2, 6.1, -4.7, 0.8, 5.2, -6.2 }, { 0.8, 5.2, -6.2, 0.2, 4.2, -8 } },
	} } } },
	Seen4 = { thick = 0.55, Strike = { hit = { 65, 74 }, free = 228, frames = 240, near = { [0] = {
		{ { -4.8, 6.6, 0.3, -7.9, 6.1, -0.6 }, { -7.9, 6.1, -0.6, -9.2, 8.6, -2.4 }, { 4.1, 6.6, -0.1, 7.1, 5.5, -0.1 }, { 7.1, 5.5, -0.1, 9.6, 7.2, -1.3 }, { -4.5, 6.2, 1.1, -6.8, 5.1, -0.7 }, { -6.8, 5.1, -0.7, -8.4, 6.1, -3.3 }, { 4.1, 5.7, 1.1, 6.4, 4.1, 0 }, { 6.4, 4.1, 0, 8.5, 4.4, -2.3 }, { -3.3, 4, 0, -5.9, 3.2, -0.5 }, { -5.9, 3.2, -0.5, -8.8, 3.2, -1.5 }, { 4.3, 8.5, 0.3, 7.2, 8.1, -1.2 }, { 7.2, 8.1, -1.2, 8.8, 10.4, -3.4 } },
		{ { -4.6, 6.3, -0.5, -7.2, 5.3, -2.3 }, { -7.2, 5.3, -2.3, -8.3, 7.5, -4.6 }, { 3.9, 6.3, -0.8, 6.7, 4.9, -1.8 }, { 6.7, 4.9, -1.8, 8.7, 6.4, -3.9 }, { -4.3, 6.3, -0.2, -6.1, 4.9, -2.4 }, { -6.1, 4.9, -2.4, -7.5, 5.5, -5.2 }, { 4.3, 5.8, -0.3, 6.2, 4.2, -2 }, { 6.2, 4.2, -2, 7.9, 4.1, -4.6 }, { -3.3, 4.5, -1.3, -5.6, 3.7, -2.5 }, { -5.6, 3.7, -2.5, -8.2, 3, -4 }, { 3.9, 8.3, -0.9, 6.4, 7.4, -2.9 }, { 6.4, 7.4, -2.9, 7.9, 9.3, -5.6 } },
		{ { -4.5, 6, -1.5, -6.1, 4.5, -4 }, { -6.1, 4.5, -4, -6.4, 6.3, -6.8 }, { 4, 6.1, -1.4, 5.9, 4.3, -3.3 }, { 5.9, 4.3, -3.3, 6.9, 5.7, -6.1 }, { -3.9, 6.2, -1.1, -4.9, 4.6, -3.6 }, { -4.9, 4.6, -3.6, -5.4, 4.7, -6.8 }, { 3.9, 5.7, -1, 5.2, 4, -3.2 }, { 5.2, 4, -3.2, 6.1, 3.9, -6.2 }, { -2.9, 3.7, -1.3, -4.9, 2.8, -3 }, { -4.9, 2.8, -3, -6.8, 3, -5.3 }, { 3.6, 8, -2.1, 5.2, 6.7, -4.6 }, { 5.2, 6.7, -4.6, 6, 7.9, -8 } },
		{ { -4.3, 5.7, -3.3, -4.5, 4, -6.1 }, { -4.5, 4, -6.1, -3.9, 5, -9.3 }, { 4.2, 5.7, -2.9, 4.7, 3.8, -5.5 }, { 4.7, 3.8, -5.5, 4.4, 4.8, -8.6 }, { -3.2, 6.3, -2.4, -3.2, 4.5, -4.9 }, { -3.2, 4.5, -4.9, -2.9, 3.9, -8 }, { 3.4, 5.7, -1.9, 3.7, 3.8, -4.3 }, { 3.7, 3.8, -4.3, 3.4, 3.6, -7.5 }, { -2.3, 3.1, -1.1, -3.6, 2, -3.3 }, { -3.6, 2, -3.3, -4.4, 2.9, -6.1 }, { 3.1, 8.1, -3.9, 3.7, 6.4, -6.7 }, { 3.7, 6.4, -6.7, 3.8, 6.4, -10.3 } },
		{ { -3.2, 6.3, -5.7, -2.5, 4.6, -8.4 }, { -2.5, 4.6, -8.4, -1.4, 3.8, -11.5 }, { 3.4, 5.7, -5.2, 2.8, 4.1, -7.9 }, { 2.8, 4.1, -7.9, 1.7, 4, -10.9 }, { -2.1, 7, -3.7, -1.4, 5.1, -6.1 }, { -1.4, 5.1, -6.1, -0.5, 3.4, -8.7 }, { 2.5, 6, -3.1, 1.8, 4.2, -5.5 }, { 1.8, 4.2, -5.5, 0.7, 3.4, -8.4 }, { -1.9, 3, -1.2, -2.3, 1.7, -3.7 }, { -2.3, 1.7, -3.7, -1.8, 2.8, -6.4 }, { 2.2, 8.7, -5.6, 2, 7, -8.4 }, { 2, 7, -8.4, 1.7, 5.4, -11.6 } },
		{ { -2.4, 6.8, -6.5, -1.3, 5.1, -9.2 }, { -1.3, 5.1, -9.2, -0.1, 3.7, -11.9 }, { 2.2, 6.7, -6.5, 1.1, 5.2, -9.1 }, { 1.1, 5.2, -9.1, -0.1, 3.9, -11.8 }, { -1.7, 7, -4, -0.5, 5.2, -6.2 }, { -0.5, 5.2, -6.2, 0.9, 3.5, -8.6 }, { 1.5, 6.6, -3.9, 0.3, 5, -6.1 }, { 0.3, 5, -6.1, -1.1, 3.5, -8.5 }, { -1.7, 3, -1.6, -1.2, 1.7, -4 }, { -1.2, 1.7, -4, 0.2, 2.7, -6.5 }, { 1.8, 8.6, -6, 1.2, 6.9, -8.8 }, { 1.2, 6.9, -8.8, 0.5, 5.2, -11.9 } },
		{ { -2.2, 6.6, -6.8, -1, 5, -9.4 }, { -1, 5, -9.4, 0.3, 3.6, -12.1 }, { 2.1, 6.6, -6.7, 0.9, 5.1, -9.3 }, { 0.9, 5.1, -9.3, -0.5, 3.9, -12 }, { -1.5, 7, -4.2, -0.2, 5.1, -6.4 }, { -0.2, 5.1, -6.4, 1.3, 3.4, -8.6 }, { 1.3, 6.7, -4.1, 0, 5, -6.2 }, { 0, 5, -6.2, -1.6, 3.5, -8.5 }, { -1.7, 3.1, -1.8, -0.9, 1.8, -4.2 }, { -0.9, 1.8, -4.2, 0.8, 2.6, -6.5 }, { 1.7, 8.4, -6.4, 1.1, 6.7, -9.1 }, { 1.1, 6.7, -9.1, 0.1, 5.1, -12.2 } },
		{ { -2.2, 6.5, -7, -1, 4.9, -9.6 }, { -1, 4.9, -9.6, 0.4, 3.5, -12.3 }, { 2.1, 6.4, -6.9, 0.8, 5, -9.4 }, { 0.8, 5, -9.4, -0.6, 3.8, -12.1 }, { -1.5, 6.9, -4.5, -0.2, 5.1, -6.6 }, { -0.2, 5.1, -6.6, 1.4, 3.3, -8.8 }, { 1.3, 6.6, -4.2, -0.1, 5, -6.4 }, { -0.1, 5, -6.4, -1.7, 3.5, -8.6 }, { -1.7, 3.2, -1.9, -1, 1.8, -4.2 }, { -1, 1.8, -4.2, 0.8, 2.6, -6.5 }, { 1.7, 8.3, -6.6, 1, 6.6, -9.4 }, { 1, 6.6, -9.4, 0.1, 4.9, -12.4 } },
		{ { -2.2, 6.4, -7.3, -0.9, 4.8, -9.8 }, { -0.9, 4.8, -9.8, 0.5, 3.3, -12.5 }, { 2, 6.3, -7, 0.8, 4.9, -9.6 }, { 0.8, 4.9, -9.6, -0.6, 3.7, -12.3 }, { -1.5, 6.9, -4.7, -0.1, 5, -6.7 }, { -0.1, 5, -6.7, 1.4, 3.2, -8.9 }, { 1.3, 6.6, -4.4, -0.1, 4.9, -6.5 }, { -0.1, 4.9, -6.5, -1.7, 3.4, -8.7 }, { -1.8, 3.2, -1.9, -1, 1.8, -4.2 }, { -1, 1.8, -4.2, 0.8, 2.6, -6.5 }, { 1.7, 8.1, -6.9, 1, 6.4, -9.6 }, { 1, 6.4, -9.6, 0, 4.8, -12.7 } },
		{ { -2.1, 6.3, -7.4, -0.9, 4.7, -10 }, { -0.9, 4.7, -10, 0.5, 3.2, -12.7 }, { 2, 6.2, -7.1, 0.8, 4.9, -9.7 }, { 0.8, 4.9, -9.7, -0.7, 3.6, -12.4 }, { -1.5, 6.8, -4.9, -0.1, 4.9, -6.9 }, { -0.1, 4.9, -6.9, 1.5, 3.1, -9 }, { 1.3, 6.6, -4.5, -0.1, 4.9, -6.6 }, { -0.1, 4.9, -6.6, -1.8, 3.3, -8.8 }, { -1.8, 3.2, -2, -1.1, 1.9, -4.3 }, { -1.1, 1.9, -4.3, 0.8, 2.6, -6.5 }, { 1.7, 8, -7.1, 1, 6.3, -9.8 }, { 1, 6.3, -9.8, 0, 4.7, -12.9 } },
	} } } },
	Held1 = { thick = 0.55, Strike = { hit = { 56, 64 }, free = 144, frames = 156, near = { [0] = {
		{ { 2.3, 4.2, -0.9, 2.4, 2.7, -2.5 }, { -2.3, 4.2, -0.9, -2.4, 2.7, -2.5 }, { 1.2, 2.5, -0.7, 1.2, 4.5, -1 }, { 0.5, 2.5, -0.7, 0.5, 4.5, -1 }, { -0.5, 2.5, -0.7, -0.5, 4.5, -1 }, { -1.2, 2.5, -0.7, -1.2, 4.5, -1 } },
		{ { 2.4, 4.2, -1.1, 2, 2.6, -2.7 }, { -2.4, 4.2, -1.1, -2, 2.6, -2.7 }, { 1.2, 2.5, -0.8, 1.3, 4.5, -1.1 }, { 0.5, 2.5, -0.8, 0.6, 4.5, -1.1 }, { -0.5, 2.5, -0.8, -0.6, 4.5, -1.1 }, { -1.2, 2.5, -0.8, -1.3, 4.5, -1.1 } },
		{ { 2.4, 4.1, -1.3, 1.4, 2.7, -2.8 }, { -2.4, 4.1, -1.3, -1.4, 2.7, -2.8 }, { 1.2, 2.5, -0.9, 1.3, 4.4, -1.4 }, { 0.5, 2.5, -0.9, 0.6, 4.4, -1.4 }, { -0.5, 2.5, -0.9, -0.6, 4.4, -1.4 }, { -1.2, 2.5, -0.9, -1.3, 4.4, -1.4 } },
		{ { 2.4, 4, -1.5, 1.1, 2.9, -2.8 }, { -2.4, 4, -1.5, -1.1, 2.9, -2.8 }, { 1.2, 2.5, -1, 1.4, 4.4, -1.5 }, { 0.5, 2.5, -1, 0.7, 4.4, -1.5 }, { -0.5, 2.5, -1, -0.7, 4.4, -1.5 }, { -1.2, 2.5, -1, -1.4, 4.4, -1.5 } },
		{ { 2.5, 4, -1.6, 0.9, 3, -2.9 }, { -2.5, 4, -1.6, -0.9, 3, -2.9 }, { 1.2, 2.5, -1.1, 1.4, 4.4, -1.7 }, { 0.5, 2.5, -1.1, 0.7, 4.4, -1.7 }, { -0.5, 2.5, -1.1, -0.7, 4.4, -1.7 }, { -1.2, 2.5, -1.1, -1.4, 4.4, -1.7 } },
		{ { 2.5, 4, -1.7, 0.8, 3.1, -3 }, { -2.5, 4, -1.7, -0.8, 3.1, -3 }, { 1.2, 2.4, -1.2, 1.4, 4.3, -1.8 }, { 0.5, 2.4, -1.2, 0.7, 4.3, -1.8 }, { -0.5, 2.4, -1.2, -0.7, 4.3, -1.8 }, { -1.2, 2.4, -1.2, -1.4, 4.3, -1.8 } },
		{ { 2.5, 3.9, -1.7, 0.8, 3.2, -3 }, { -2.5, 3.9, -1.7, -0.8, 3.2, -3 }, { 1.2, 2.4, -1.2, 1.4, 4.3, -1.8 }, { 0.5, 2.4, -1.2, 0.7, 4.3, -1.8 }, { -0.5, 2.4, -1.2, -0.7, 4.3, -1.8 }, { -1.2, 2.4, -1.2, -1.4, 4.3, -1.8 } },
		{ { 2.5, 3.9, -1.8, 0.7, 3.2, -3 }, { -2.5, 3.9, -1.8, -0.7, 3.2, -3 }, { 1.2, 2.4, -1.2, 1.4, 4.3, -1.9 }, { 0.5, 2.4, -1.2, 0.7, 4.3, -1.9 }, { -0.5, 2.4, -1.2, -0.7, 4.3, -1.9 }, { -1.2, 2.4, -1.2, -1.4, 4.3, -1.9 } },
		{ { 2.5, 3.9, -1.8, 0.7, 3.2, -3 }, { -2.5, 3.9, -1.8, -0.7, 3.2, -3 }, { 1.2, 2.4, -1.2, 1.4, 4.3, -1.9 }, { 0.5, 2.4, -1.2, 0.7, 4.3, -1.9 }, { -0.5, 2.4, -1.2, -0.7, 4.3, -1.9 }, { -1.2, 2.4, -1.2, -1.4, 4.3, -1.9 } },
	} } } },
	Held2 = { thick = 1, Strike = { hit = { 61, 68 }, free = 162, frames = 174, near = { [0] = {
		{ { 1.1, 2.9, -1.6, 1.1, 5.7, -2.4 }, { -1.2, 3, -0.8, -1.3, 5.8, -1.3 }, { 0, 2.9, -3.2, 0, 5.7, -4 } },
		{ { 1, 2.8, -2, 0.9, 5.5, -3.1 }, { -1, 2.9, -1.4, -1, 5.7, -2.3 }, { 0, 2.8, -3.5, 0, 5.6, -4.4 } },
		{ { 0.8, 2.6, -2.5, 0.7, 5.2, -3.7 }, { -0.8, 2.7, -2.1, -0.7, 5.3, -3.3 }, { 0, 2.7, -3.8, 0, 5.4, -4.8 } },
		{ { 0.7, 2.4, -2.8, 0.5, 4.9, -4.2 }, { -0.6, 2.4, -2.7, -0.4, 4.9, -4.1 }, { 0, 2.5, -4, 0, 5.2, -5.2 } },
		{ { 0.7, 2.3, -3, 0.4, 4.7, -4.6 }, { -0.6, 2.3, -3, -0.3, 4.7, -4.5 }, { 0, 2.4, -4.2, 0, 5.1, -5.5 } },
		{ { 0.7, 2.2, -3.2, 0.4, 4.7, -4.8 }, { -0.5, 2.2, -3.1, -0.3, 4.6, -4.8 }, { 0, 2.4, -4.4, 0, 5, -5.7 } },
		{ { 0.7, 2.2, -3.3, 0.4, 4.6, -4.9 }, { -0.5, 2.2, -3.2, -0.3, 4.5, -4.9 }, { 0, 2.4, -4.4, 0, 5, -5.8 } },
		{ { 0.6, 2.2, -3.3, 0.4, 4.6, -5 }, { -0.5, 2.2, -3.3, -0.3, 4.5, -5 }, { 0, 2.4, -4.5, 0, 5, -5.8 } },
	} } } },
	Held3 = { thick = 0.66, Strike = { hit = { 62, 88 }, free = 203, frames = 215, near = { [0] = {
		{ { -3.2, 5.5, -1.8, -4.7, 5.1, -2.1 }, { -4.7, 5.1, -2.1, -6, 2.2, -2 } },
		{ { -3.2, 5.4, -2, -4.6, 4.9, -2.4 }, { -4.6, 4.9, -2.4, -5.7, 2, -3 } },
		{ { -3.1, 5.3, -2, -4.4, 4.8, -2.7 }, { -4.4, 4.8, -2.7, -5.3, 1.8, -3.7 } },
		{ { -2.9, 5.2, -2.1, -4.1, 4.6, -2.9 }, { -4.1, 4.6, -2.9, -4.7, 1.8, -4.4 } },
		{ { -2.7, 5, -2.1, -3.6, 4.3, -3.1 }, { -3.6, 4.3, -3.1, -4.1, 1.7, -5 } },
		{ { -2.2, 4.8, -2, -2.7, 3.8, -3.2 }, { -2.7, 3.8, -3.2, -3.3, 1.7, -5.5 } },
		{ { -2, 4.8, -2, -2.3, 3.9, -3.2 }, { -2.3, 3.9, -3.2, -2.6, 1.9, -5.7 } },
		{ { -1.8, 4.8, -1.9, -2, 3.9, -3.1 }, { -2, 3.9, -3.1, -2, 2, -5.7 } },
		{ { -1.7, 4.8, -1.8, -1.7, 3.9, -3 }, { -1.7, 3.9, -3, -1.3, 2, -5.6 } },
		{ { -1.4, 4.8, -1.6, -1.3, 3.9, -2.9 }, { -1.3, 3.9, -2.9, -0.6, 2, -5.4 } },
		{ { -1.3, 4.8, -1.5, -1, 3.9, -2.7 }, { -1, 3.9, -2.7, 0, 2, -5.1 } },
		{ { -1.1, 4.8, -1.3, -0.7, 3.9, -2.5 }, { -0.7, 3.9, -2.5, 0.4, 2.1, -4.9 } },
		{ },
		{ { 2.9, 5.3, -3.1, 4, 5.1, -4.1 }, { 4, 5.1, -4.1, 3.5, 2, -4.6 } },
		{ { 2.8, 5.3, -3.2, 3.8, 5.1, -4.3 }, { 3.8, 5.1, -4.3, 3.3, 2, -4.7 } },
		{ { 2.6, 5.3, -3.3, 3.6, 5.1, -4.5 }, { 3.6, 5.1, -4.5, 3, 2, -4.9 } },
		{ { 2.5, 5.3, -3.4, 3.4, 5.1, -4.7 }, { 3.4, 5.1, -4.7, 2.6, 2, -5.1 } },
		{ { 2.3, 5.2, -3.5, 3.2, 5, -4.8 }, { 3.2, 5, -4.8, 2.3, 2, -5.3 } },
		{ { 2.2, 5.2, -3.6, 3, 4.9, -4.9 }, { 3, 4.9, -4.9, 2, 2, -5.5 } },
		{ { 2.1, 5.2, -3.7, 2.8, 4.9, -5 }, { 2.8, 4.9, -5, 1.7, 2, -5.6 } },
		{ { 2, 5.1, -3.7, 2.7, 4.8, -5.1 }, { 2.7, 4.8, -5.1, 1.4, 2, -5.7 } },
		{ { 2, 5.1, -3.7, 2.6, 4.8, -5.1 }, { 2.6, 4.8, -5.1, 1.2, 2, -5.8 } },
		{ { 1.9, 5.1, -3.7, 2.5, 4.7, -5.2 }, { 2.5, 4.7, -5.2, 1, 1.9, -5.8 } },
		{ { 1.8, 5.1, -3.8, 2.3, 4.6, -5.2 }, { 2.3, 4.6, -5.2, 0.8, 1.9, -5.8 } },
		{ { 1.8, 5, -3.8, 2.3, 4.6, -5.2 }, { 2.3, 4.6, -5.2, 0.6, 1.9, -5.8 } },
		{ { 1.8, 5, -3.8, 2.2, 4.5, -5.2 }, { 2.2, 4.5, -5.2, 0.4, 1.9, -5.8 } },
		{ { 1.7, 5, -3.8, 2.1, 4.5, -5.2 }, { 2.1, 4.5, -5.2, 0.3, 1.9, -5.7 } },
	} } } },
	Held4 = { thick = 1.2, Strike = { hit = { 67, 96 }, free = 222, frames = 234, near = { [0] = {
		{ { -5.9, 9.7, -3, -8.6, 9, -3.3 }, { -8.6, 9, -3.3, -10.9, 3.4, -2.7 } },
		{ { -5.8, 9.6, -3.2, -8.5, 8.8, -3.9 }, { -8.5, 8.8, -3.9, -10.7, 3, -4.1 } },
		{ { -5.7, 9.4, -3.4, -8.2, 8.4, -4.4 }, { -8.2, 8.4, -4.4, -10.1, 2.7, -5.6 } },
		{ { -5.5, 9.2, -3.5, -7.8, 8.2, -4.9 }, { -7.8, 8.2, -4.9, -9.3, 2.5, -6.8 } },
		{ { -5.2, 9.1, -3.6, -7.2, 7.9, -5.3 }, { -7.2, 7.9, -5.3, -8.2, 2.5, -8 } },
		{ { -4.8, 8.8, -3.6, -6.3, 7.4, -5.5 }, { -6.3, 7.4, -5.5, -7, 2.5, -9.1 } },
		{ { -4, 8.5, -3.5, -4.7, 6.7, -5.6 }, { -4.7, 6.7, -5.6, -5.8, 2.5, -10 } },
		{ { -3.6, 8.5, -3.4, -4.1, 6.8, -5.6 }, { -4.1, 6.8, -5.6, -4.5, 2.8, -10.3 } },
		{ { -3.3, 8.6, -3.2, -3.6, 6.9, -5.5 }, { -3.6, 6.9, -5.5, -3.4, 3.1, -10.3 } },
		{ { -3, 8.6, -3, -3, 6.9, -5.3 }, { -3, 6.9, -5.3, -2.2, 3.2, -10.2 } },
		{ { -2.7, 8.6, -2.8, -2.4, 7, -5.1 }, { -2.4, 7, -5.1, -1, 3.3, -9.9 } },
		{ { -2.4, 8.6, -2.5, -1.8, 7, -4.8 }, { -1.8, 7, -4.8, 0, 3.4, -9.5 } },
		{ { -2.1, 8.6, -2.3, -1.4, 7, -4.5 }, { -1.4, 7, -4.5, 0.9, 3.5, -9 } },
		{ },
		{ },
		{ { 5.1, 9.4, -5.4, 7.2, 8.9, -7.4 }, { 7.2, 8.9, -7.4, 6.2, 2.9, -8 } },
		{ { 4.9, 9.4, -5.7, 6.9, 8.9, -7.7 }, { 6.9, 8.9, -7.7, 5.8, 2.9, -8.3 } },
		{ { 4.7, 9.3, -5.9, 6.5, 8.9, -8 }, { 6.5, 8.9, -8, 5.2, 2.9, -8.7 } },
		{ { 4.5, 9.3, -6, 6.1, 8.8, -8.3 }, { 6.1, 8.8, -8.3, 4.6, 2.9, -9 } },
		{ { 4.2, 9.2, -6.2, 5.8, 8.7, -8.5 }, { 5.8, 8.7, -8.5, 4, 2.8, -9.3 } },
		{ { 4, 9.2, -6.3, 5.4, 8.6, -8.7 }, { 5.4, 8.6, -8.7, 3.5, 2.8, -9.6 } },
		{ { 3.8, 9.1, -6.4, 5.1, 8.5, -8.9 }, { 5.1, 8.5, -8.9, 2.9, 2.8, -9.9 } },
		{ { 3.7, 9.1, -6.5, 4.9, 8.4, -9 }, { 4.9, 8.4, -9, 2.5, 2.8, -10 } },
		{ { 3.5, 9, -6.5, 4.6, 8.3, -9.1 }, { 4.6, 8.3, -9.1, 2.1, 2.8, -10.1 } },
		{ { 3.4, 9, -6.6, 4.4, 8.2, -9.1 }, { 4.4, 8.2, -9.1, 1.7, 2.8, -10.2 } },
		{ { 3.3, 8.9, -6.6, 4.2, 8.1, -9.2 }, { 4.2, 8.1, -9.2, 1.4, 2.8, -10.2 } },
		{ { 3.2, 8.9, -6.6, 4.1, 8, -9.2 }, { 4.1, 8, -9.2, 1, 2.7, -10.1 } },
		{ { 3.2, 8.8, -6.6, 3.9, 7.9, -9.2 }, { 3.9, 7.9, -9.2, 0.7, 2.7, -10.1 } },
		{ { 3.1, 8.8, -6.6, 3.8, 7.8, -9.2 }, { 3.8, 7.8, -9.2, 0.4, 2.7, -10.1 } },
		{ { 3.1, 8.7, -6.6, 3.7, 7.8, -9.2 }, { 3.7, 7.8, -9.2, 0.3, 2.7, -10 } },
	} } } },
	Back1 = { thick = 0.5, Strike = { hit = { 55, 62 }, free = 138, frames = 150, near = { [0] = {
		{ { -1.5, 4.1, -1.2, -1, 2.6, -2.9 } },
		{ { -1.5, 4, -1.4, -0.9, 2.3, -2.9 } },
		{ { -1.4, 3.9, -1.7, -0.7, 2.2, -3.1 } },
		{ { -1.4, 3.8, -1.9, -0.5, 2.2, -3.4 } },
		{ { -1.4, 3.7, -2.1, -0.3, 2.2, -3.6 } },
		{ { -1.3, 3.7, -2.2, -0.2, 2.2, -3.7 } },
		{ { -1.3, 3.6, -2.3, -0.1, 2.2, -3.8 } },
		{ { -1.3, 3.6, -2.4, -0.1, 2.1, -3.8 } },
	} } } },
	Back2 = { thick = 0.45, Strike = { hit = { 60, 67 }, free = 156, frames = 168, near = { [0] = {
		{ { -1.1, 5.9, -0.7, -0.8, 5, -2.5 }, { 1.1, 5.9, -0.7, 0.8, 5.2, -2.5 } },
		{ { -1.1, 5.8, -1.2, -0.8, 4.7, -2.7 }, { 1.1, 5.8, -1.2, 0.8, 4.8, -2.8 } },
		{ { -1.1, 5.7, -1.5, -0.7, 4.6, -3.1 }, { 1.1, 5.7, -1.5, 0.7, 4.7, -3.2 } },
		{ { -1.1, 5.6, -1.8, -0.7, 4.5, -3.4 }, { 1.1, 5.6, -1.8, 0.7, 4.7, -3.5 } },
		{ { -1.1, 5.5, -2, -0.7, 4.5, -3.6 }, { 1.1, 5.5, -2, 0.7, 4.6, -3.7 } },
		{ { -1.1, 5.4, -2.2, -0.7, 4.3, -3.8 }, { 1.1, 5.4, -2.2, 0.7, 4.4, -3.9 } },
		{ { -1.1, 5.4, -2.4, -0.7, 4.2, -3.9 }, { 1.1, 5.4, -2.4, 0.7, 4.3, -4 } },
		{ { -1.1, 5.3, -2.5, -0.7, 4.1, -4 }, { 1.1, 5.3, -2.5, 0.7, 4.2, -4 } },
	} } } },
	Back3 = { thick = 0.6, Strike = { hit = { 64, 71 }, free = 174, frames = 186, near = { [0] = {
		{ { -1.5, 7.3, -2.5, -0.4, 3.2, -4.9 }, { 1.5, 7.3, -2.5, 0.4, 3.5, -5.2 } },
		{ { -1.5, 7, -3, -0.2, 2.5, -4.5 }, { 1.5, 7, -3, 0.2, 2.7, -4.9 } },
		{ { -1.5, 6.6, -3.4, -0.1, 2.1, -4.5 }, { 1.5, 6.6, -3.4, 0.1, 2.3, -5.1 } },
		{ { -1.5, 6.3, -3.7, 0, 1.8, -4.5 }, { 1.5, 6.3, -3.7, 0, 2, -5.1 } },
		{ { -1.5, 6, -3.9, 0.1, 1.4, -4.4 }, { 1.5, 6, -3.9, -0.1, 1.6, -5.1 } },
		{ { -1.5, 5.7, -4.1, 0.2, 1.2, -4.2 }, { 1.5, 5.7, -4.1, -0.1, 1.3, -4.9 } },
		{ { -1.5, 5.5, -4.2, 0.2, 1, -4 }, { 1.5, 5.5, -4.2, -0.2, 1, -4.8 } },
		{ { -1.5, 5.4, -4.3, 0.2, 0.9, -3.8 }, { 1.5, 5.4, -4.3, -0.2, 0.9, -4.6 } },
	} } } },
	Back4 = { thick = 0.54, Strike = { hit = { 67, 75 }, free = 204, frames = 216, near = { [0] = {
		{ { -2.5, 6.8, -9.3, -2.5, 8, -10.4 }, { -2.5, 8, -10.4, -2.4, 9, -11.4 }, { -2.4, 9, -11.4, -2.4, 10, -12.3 }, { -2.4, 10, -12.3, -2.4, 11, -13.2 } },
		{ { -1.9, 5.9, -9.3, -1.6, 6.8, -10.7 }, { -1.6, 6.8, -10.7, -1.5, 7.5, -11.8 }, { -1.5, 7.5, -11.8, -1.3, 8.3, -12.9 }, { -1.3, 8.3, -12.9, -1.1, 9, -14.1 } },
		{ { -1.2, 4.9, -9, -0.7, 5.2, -10.6 }, { -0.7, 5.2, -10.6, -0.3, 5.5, -11.8 }, { -0.3, 5.5, -11.8, 0.1, 5.8, -13.1 }, { 0.1, 5.8, -13.1, 0.5, 6, -14.3 } },
		{ { -1, 4.1, -8.7, -0.3, 4, -10.2 }, { -0.3, 4, -10.2, 0.3, 3.9, -11.4 }, { 0.3, 3.9, -11.4, 0.8, 3.7, -12.6 }, { 0.8, 3.7, -12.6, 1.3, 3.6, -13.7 } },
		{ { -1, 3.5, -8.4, -0.3, 3, -9.8 }, { -0.3, 3, -9.8, 0.2, 2.6, -10.9 }, { 0.2, 2.6, -10.9, 0.8, 2.2, -12 }, { 0.8, 2.2, -12, 1.3, 1.8, -13.2 } },
		{ { -1.2, 3, -7.8, -0.5, 2.1, -9.2 }, { -0.5, 2.1, -9.2, 0, 1.4, -10.3 }, { 0, 1.4, -10.3, 0.5, 0.7, -11.3 }, { 0.5, 0.7, -11.3, 1, 0, -12.4 } },
		{ { -1.2, 2.8, -7.8, -0.6, 2, -9.1 }, { -0.6, 2, -9.1, 0, 1.3, -10.2 }, { 0, 1.3, -10.2, 0.5, 0.7, -11.3 }, { 0.5, 0.7, -11.3, 1, 0, -12.4 } },
		{ { -1.2, 2.7, -7.7, -0.6, 1.9, -9.1 }, { -0.6, 1.9, -9.1, 0, 1.3, -10.2 }, { 0, 1.3, -10.2, 0.5, 0.6, -11.3 }, { 0.5, 0.6, -11.3, 1, 0, -12.4 } },
		{ { -1.2, 2.8, -7.8, -0.6, 2, -9.1 }, { -0.6, 2, -9.1, 0, 1.3, -10.2 }, { 0, 1.3, -10.2, 0.5, 0.7, -11.3 }, { 0.5, 0.7, -11.3, 1, 0, -12.4 } },
	} } } },
}

local REST = require(game:GetService("ReplicatedStorage"):WaitForChild("AmariaRestMotion")) :: any -- "to rest" is worked out, not baked
for stage in REST.Stages do AmariaReach["Rest" .. stage] = REST.reach(stage) end

return AmariaReach
]=] })
table.insert(PATCHES, { path = 'ReplicatedStorage.CreatureData', hunks = { { [=[

return CreatureData
]=], [=[

local AMARIA = require(game:GetService("ReplicatedStorage"):WaitForChild("AmariaData")) :: any -- [ElysiumAmaria]
for _, kind in AMARIA.Order do
	CreatureData.Kinds[kind] = AMARIA.Kinds[kind]
	table.insert(CreatureData.Order, kind)
end

return CreatureData
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.CreaturePoses', hunks = { { [=[

return CreaturePoses
]=], [=[

local AMARIA = require(ReplicatedStorage:WaitForChild("AmariaPoses")) :: any -- [ElysiumAmaria]
for _, kind in (require(ReplicatedStorage:WaitForChild("AmariaData")) :: any).Order do CreaturePoses[kind] = AMARIA.of(kind) end

return CreaturePoses
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.CreatureStrikes', hunks = { { [=[
local PERSON = {]=], [=[
for kind, who in (require(ReplicatedStorage:WaitForChild("AmariaData")) :: any).Who do -- [ElysiumAmaria]
	local reach = (require(script.Parent:WaitForChild("AmariaReach")) :: any)[who]
	REACH[kind], THICK[kind] = { Strike = reach.Strike }, reach.thick
end
local PERSON = {]=] }, { [=[
function CreatureStrikes.reaches(]=], [=[
-- [ElysiumKobolds] the first frame of an attack that wounds
function CreatureStrikes.hitAt(kind: string, id: string): number
	return REACH[kind][id].hit[1]
end

function CreatureStrikes.reaches(]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.CreatureMinds', hunks = { { [=[
	table.sort(ids)
	return ids[math.random(#ids)]
]=], [=[
	if #ids == 0 then return b.own.last end -- [ElysiumKobolds] it only knows one
	table.sort(ids)
	return ids[math.random(#ids)]
]=] }, { [=[
	b.own.locksAt = now + (REACH.Kinds[b.kind][id].hit[1] - LOCKS) / 60
]=], [=[
	b.own.locksAt = now + (STRIKES.hitAt(b.kind, id) - LOCKS) / 60 -- [ElysiumKobolds]
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.CreatureService', hunks = { { [=[
		table.insert(list, { from = body.from - down, to = body.to - down, radius = body.radius })
]=], [=[
		table.insert(list, { from = body.from - down, to = body.to - down, radius = body.radius, strike = body.strike, upright = body.upright })
]=] }, { [=[
	local ok, err = pcall(VISUALS.attach, model, def.body)
]=], [=[
	local ok, err = pcall(function() -- [ElysiumAmaria] one kind may be several people; clients find the body under the name of the kind
		local people = def.people
		local worn = VISUALS.attach(model, if people then def.body .. "_" .. people[(seeds - 1) % #people + 1] else def.body)
		worn.Name = def.body
	end)
	if def.steady then model:SetAttribute("Steady", true) end
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.CombatServer', hunks = { { [=[
	local cf, least = target.root.CFrame.Rotation + pos, math.huge
	for _, body in ipairs(bodies) do
]=], [=[
	local cf, least = target.root.CFrame.Rotation + pos, math.huge
	local struck = if target.char:GetAttribute("Mode") == "strike" then workspace:GetServerTimeNow() - (target.char:GetAttribute("At") or 0) else -1 -- [ElysiumAmaria]
	for _, body in ipairs(bodies) do
		local only, never = body.strike, body.upright
		if only and (struck < only[1] or struck > only[2]) or never and struck >= never[1] and struck <= never[2] then continue end
]=] }, { [=[
			if damagePoise(attacker, P.PoiseDamage) then
]=], [=[
			if attacker.char:GetAttribute("Steady") then
				-- [ElysiumAmaria] nothing more: her arm lies where it struck, and that is its own pause
			elseif damagePoise(attacker, P.PoiseDamage) then
]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			if not at and h[3] then continue end -- a line only some files have
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("AmariaInstallBackup") or Instance.new("Folder")
backup.Name = "AmariaInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("AmariaInstallReport") or Instance.new("StringValue")
rv.Name = "AmariaInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[AmariaInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

