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
