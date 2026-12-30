--!strict
-- Purpose: reads the baked movements (Clip<Who>) and decides which moment of them a leviathan shows now and where she stands. No instances.
-- Dependencies: none; the clip modules come in as tables.
-- Public: read(books) -> clip; pose(track, at, out); mix(into, from, k); new(kindId, clip) -> director with :stage(name, t), :windup(id, x, z, seconds, t), :step(t, x, z, yaw, speed) -> show.
--
-- A pose is one flat list, seven numbers a bone: turn against rest (x, y, z, w) and travel (x, y, z), in the frame of its parent.
-- show = { x, z, yaw, lower, at, from, k, hidden }: her frame, how deep she is let down, the moment of the clip, the moment she comes from and how far that has faded (1 = gone).

export type Track = { names: { string }, parent: { number }, rest: { { number } }, turns: buffer, places: buffer, slot: { number }, many: number, travels: number }
export type Clip = { fps: number, frames: number, spot: { number }, stand: number, walk: number?, clips: { [string]: any }, tracks: { Track } }

local Motion = {}

---------------------------------------------------------------------- reading

local DIGITS = table.create(128, 0)
for i = 1, 64 do
	DIGITS[string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i)] = i - 1
end

function Motion.bytes(text: string): buffer
	local n = #text
	local tail = string.sub(text, -2) == "==" and 2 or string.sub(text, -1) == "=" and 1 or 0
	local size = n // 4 * 3
	local out = buffer.create(size)
	local at = 0
	for i = 1, n, 4 do
		local a, b, c, d = string.byte(text, i, i + 3)
		local v = DIGITS[a] * 262144 + DIGITS[b] * 4096 + (DIGITS[c] or 0) * 64 + (DIGITS[d] or 0)
		buffer.writeu8(out, at, v // 65536)
		buffer.writeu8(out, at + 1, v // 256 % 256)
		buffer.writeu8(out, at + 2, v % 256)
		at += 3
	end
	local exact = buffer.create(size - tail)
	buffer.copy(exact, 0, out, 0, size - tail)
	return exact
end

function Motion.read(books: { any }): Clip
	local first = books[1]
	local clip = { fps = first.fps, frames = first.frames, spot = first.spot, stand = first.stand, walk = first.walk, clips = first.clips, tracks = {} }
	local apart = {} -- places of a track too long for one module
	for _, book in books do
		for index, places in book.places or {} do
			apart[index] = places
		end
	end
	for _, book in books do
		for _, t in book.tracks do
			local slot = table.create(#t.names, 0)
			for i, bone in t.travel do
				slot[bone] = i
			end
			local track = { names = t.names, parent = t.parent, rest = t.rest, turns = Motion.bytes(t.turns), places = Motion.bytes(apart[#clip.tracks + 1] or t.places), slot = slot, many = #t.names, travels = #t.travel }
			assert(buffer.len(track.turns) == clip.frames * track.many * 6 and buffer.len(track.places) == clip.frames * track.travels * 6, "a clip is not whole")
			table.insert(clip.tracks, track)
		end
	end
	return clip
end

local sqrt, floor, clamp, sin, cos, min, max = math.sqrt, math.floor, math.clamp, math.sin, math.cos, math.min, math.max

-- The pose at second `at` of the clip, straight between two pictures.
function Motion.pose(clip: Clip, track: Track, at: number, out: { number })
	local f = clamp(at * clip.fps, 0, clip.frames - 1.001)
	local i = floor(f)
	local k = f - i
	local turns, places, many, travels = track.turns, track.places, track.many, track.travels
	local a, b = i * many * 6, (i + 1) * many * 6
	local pa, pb = i * travels * 6, (i + 1) * travels * 6
	for n = 1, many do
		local o, q = (n - 1) * 6, (n - 1) * 7
		local ax, ay, az = buffer.readi16(turns, a + o) / 32767, buffer.readi16(turns, a + o + 2) / 32767, buffer.readi16(turns, a + o + 4) / 32767
		local bx, by, bz = buffer.readi16(turns, b + o) / 32767, buffer.readi16(turns, b + o + 2) / 32767, buffer.readi16(turns, b + o + 4) / 32767
		local aw, bw = sqrt(max(0, 1 - ax * ax - ay * ay - az * az)), sqrt(max(0, 1 - bx * bx - by * by - bz * bz))
		if ax * bx + ay * by + az * bz + aw * bw < 0 then
			bx, by, bz, bw = -bx, -by, -bz, -bw
		end
		local x, y, z, w = ax + (bx - ax) * k, ay + (by - ay) * k, az + (bz - az) * k, aw + (bw - aw) * k
		local l = 1 / sqrt(x * x + y * y + z * z + w * w)
		out[q + 1], out[q + 2], out[q + 3], out[q + 4] = x * l, y * l, z * l, w * l
		local s = track.slot[n]
		if s > 0 then
			local p = (s - 1) * 6
			for c = 0, 2 do
				local u = buffer.readi16(places, pa + p + c * 2)
				out[q + 5 + c] = (u + (buffer.readi16(places, pb + p + c * 2) - u) * k) / 10
			end
		else
			out[q + 5], out[q + 6], out[q + 7] = 0, 0, 0
		end
	end
end

-- `into` becomes a share k of itself and 1 - k of `from`.
function Motion.mix(into: { number }, from: { number }, k: number)
	for q = 0, #into - 7, 7 do
		local x, y, z, w = from[q + 1], from[q + 2], from[q + 3], from[q + 4]
		local tx, ty, tz, tw = into[q + 1], into[q + 2], into[q + 3], into[q + 4]
		if x * tx + y * ty + z * tz + w * tw < 0 then
			x, y, z, w = -x, -y, -z, -w
		end
		x, y, z, w = x + (tx - x) * k, y + (ty - y) * k, z + (tz - z) * k, w + (tw - w) * k
		local l = 1 / max(1e-6, sqrt(x * x + y * y + z * z + w * w))
		into[q + 1], into[q + 2], into[q + 3], into[q + 4] = x * l, y * l, z * l, w * l
		for c = 5, 7 do
			into[q + c] = from[q + c] + (into[q + c] - from[q + c]) * k
		end
	end
end

---------------------------------------------------------------------- which moment

-- the blows she gives with her own body; the others are sea, lightning or a tail behind the ship, and she keeps standing
local OWN: { [string]: { [string]: boolean } } = {
	Kishar = { claw = true }, Lotan = { ram = true }, Shaqum = { sickles = true }, Nuru = { arms = true, lure = true }, Labbu = { stones = true },
}
local UP = { measure = true, hunt = true, slack = true, carcass = true }
local SINK = 1500 -- studs she is let down when she leaves
local SINK_TIME, FADE, UNDER = 9, 1.6, 1.5 -- seconds: to go down, from one stretch into the next, below before she rises again

local Director = {}
Director.__index = Director

local function soft(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

function Motion.new(kindId: string, clip: Clip): any
	return setmetatable({
		kind = kindId, clip = clip, up = false, name = "", since = 0, old = 0, fadeFrom = -10, fade = FADE,
		x = nil :: number?, z = 0, yaw = 0, blow = nil :: any, down = -math.huge, gone = false, last = nil :: number?, step_ = 0,
	}, Director)
end

-- the moment of the clip a stretch shows after `e` seconds. A loop runs to and fro through its middle, so it never jumps.
local function moment(self: any, name: string, e: number): number
	local s = self.clip.clips[name]
	local long = s.b - s.a
	if s.cycle then
		return s.a + self.step_ % long
	elseif s.loop then
		local u = e % (2 * long)
		u = u > long and 2 * long - u or u
		-- slow down towards both ends instead of bouncing
		return s.a + long * (0.5 - 0.5 * cos(math.pi * u / long))
	end
	return min(s.a + e, s.b)
end

local function go(self: any, name: string, t: number, fade: number?)
	if self.name ~= "" then
		self.old, self.fadeFrom, self.fade = moment(self, self.name, t - self.since), t, fade or FADE
	end
	self.name, self.since = name, t
end

function Director.stage(self: any, stage: string, t: number)
	local up = UP[stage] == true
	if up and not self.up then
		self.down, self.gone = math.huge, false
		self.name = ""
		go(self, self.clip.clips.rise and "rise" or "stand", t)
		self.fadeFrom = -10
		self.rose = t
	elseif not up and self.up then
		self.down = t -- lets herself down
	end
	self.up = up
end

function Director.windup(self: any, id: string, x: number, z: number, seconds: number, t: number)
	local own = OWN[self.kind]
	if self.up and own and own[id] then
		self.blow = { x = x, z = z, at = t + seconds, from = t }
	end
end

function Director.step(self: any, t: number, x: number, z: number, yaw: number, speed: number?): any
	local dt = clamp(t - (self.last or t), 0, 0.25)
	self.last = t
	local clip = self.clip
	local strike, blow = clip.clips.strike, self.blow
	if clip.walk then
		self.step_ += dt * (speed or 0) / clip.walk
	end
	-- which stretch
	if self.name == "rise" and t - self.since >= clip.clips.rise.b - clip.clips.rise.a then
		go(self, "stand", t)
	end
	if blow and self.name ~= "strike" and self.name ~= "rise" and t >= blow.at - (strike.hit - strike.a) then
		go(self, "strike", blow.at - (strike.hit - strike.a), min(FADE, (strike.hit - strike.a) * 0.6))
	elseif blow and self.name == "rise" and t > blow.at then
		self.blow = nil -- it came while she was still on her way up
	end
	if self.name == "strike" and t - self.since >= strike.b - strike.a then
		self.blow = nil
		if strike.under then
			if t - self.since >= strike.b - strike.a + UNDER then
				self.name = ""
				go(self, "rise", t)
				self.x = nil
			end
		else
			go(self, "stand", t, 2.4)
		end
	end
	if clip.clips.walk and (self.name == "stand" or self.name == "walk") then
		local want = (speed or 0) > 12 and "walk" or "stand"
		if want ~= self.name and t - self.since > 1.2 then
			go(self, want, t)
		end
	end
	-- where: with the server, and for a blow so that it lands where it was told
	local tx, tz, tyaw, pull = x, z, yaw, 3.
	blow = self.blow
	if blow then
		if not blow.dx then -- the side she strikes from is settled with the warning, as in LeviathanHunt: her invisible shapes lie there
			local dx, dz = blow.x - x, blow.z - z
			local far = sqrt(dx * dx + dz * dz)
			if far > 1 then
				blow.dx, blow.dz = dx / far, dz / far
			else
				blow.dx, blow.dz = -math.sin(yaw), -math.cos(yaw)
			end
		end
		local dx, dz, reach = blow.dx, blow.dz, -clip.spot[3]
		if reach > 1 then
			tyaw = math.atan2(-dx, -dz)
			local px, pz = blow.x - dx * reach, blow.z - dz * reach
			local k = soft((t - blow.from) / max(blow.at - blow.from, 0.1))
			tx, tz = x + (px - x) * k, z + (pz - z) * k
		else
			tyaw = yaw
		end
		pull = 5.
	end
	if not self.x then
		self.x, self.z, self.yaw = tx, tz, tyaw
	else
		local k = 1 - math.exp(-pull * dt)
		self.x += (tx - self.x) * k
		self.z += (tz - self.z) * k
		self.yaw += ((tyaw - self.yaw + math.pi) % (2 * math.pi) - math.pi) * min(1, k * 0.7)
	end
	local lower = SINK * soft((t - self.down) / SINK_TIME) ^ 1.3
	return {
		x = self.x, z = self.z, yaw = self.yaw, lower = lower, hidden = self.name == "" or t - self.down > SINK_TIME,
		at = self.name ~= "" and moment(self, self.name, t - self.since) or clip.stand, from = self.old, k = soft((t - self.fadeFrom) / self.fade),
	}
end

return Motion
