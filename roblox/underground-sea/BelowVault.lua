--!strict
--!native
-- Purpose: the living roof in numbers: where its great fields of rock hang, how the lights on them breathe, and what swims past under them. The same for everybody, by the server's clock.
-- Dependencies: none (config and data come in: Below.Roof, BelowVaultData). Draws nothing, so the picture tools run it too.
-- Public: new(cfg, data); fields(x, z) -> { id, kind, x, z, yaw, d }; spot(f, p) -> x, up, z; breath(x, z, seed, now), flare(seed, now), dim(x, z, now); body(x, z, now) -> pieces; draw(d) -> how far off it is drawn.
local floor, sin, cos, sqrt, max, min, exp = math.floor, math.sin, math.cos, math.sqrt, math.max, math.min, math.exp
local TAU = 2 * math.pi

local Vault = {}
Vault.__index = Vault
export type Field = { id: number, kind: number, x: number, z: number, yaw: number, d: number }
export type Piece = { name: string, x: number, y: number, z: number, yaw: number, roll: number, long: number, wide: number, tall: number }

local function hash(a: number, b: number, salt: number): number
	local v = sin(a * 127.1 + b * 311.7 + salt * 74.7) * 43758.5453
	return v - floor(v)
end
local function soft(a: number, b: number, v: number): number
	local t = min(max((v - a) / (b - a), 0), 1)
	return t * t * (3 - 2 * t)
end

function Vault.new(cfg: any, data: any)
	return setmetatable({ cfg = cfg, data = data }, Vault)
end

-- the fields round a place, nearest first: a crooked net over the whole sea, so a few are always low over the horizon, with black between them
function Vault.fields(self: any, x: number, z: number): { Field }
	local S = self.cfg.Fields
	local out: { Field } = {}
	local First = self.cfg.First -- one field has its own place, so a great colony hangs in the opening for whoever comes down the stair
	if First then
		local d = sqrt((First.X - x) ^ 2 + (First.Z - z) ^ 2)
		if d < S.Reach then table.insert(out, { id = 7, kind = First.Kind, x = First.X, z = First.Z, yaw = First.Yaw, d = d }) end
	end
	local n = math.ceil(S.Reach / S.Cell) + 1
	local cj = floor(z / (S.Cell * 0.87))
	for j = cj - n, cj + n do
		local ci = floor(x / S.Cell)
		for i = ci - n, ci + n do
			local fx = (i + (if j % 2 == 0 then 0.25 else 0.75) + (hash(i, j, 1) - 0.5) * S.Stray) * S.Cell
			local fz = (j + 0.5 + (hash(i, j, 2) - 0.5) * S.Stray) * S.Cell * 0.87
			local d = sqrt((fx - x) ^ 2 + (fz - z) ^ 2)
			if d < S.Reach and not (First and (fx - First.X) ^ 2 + (fz - First.Z) ^ 2 < First.Room * First.Room) then
				table.insert(out, { id = i * 4096 + j, kind = 1 + floor(hash(i, j, 3) * #self.data) % #self.data, x = fx, z = fz, yaw = hash(i, j, 4) * TAU, d = d })
			end
		end
	end
	table.sort(out, function(a, b) return a.d < b.d end)
	return out
end

-- a place of the field's own (x, up, z from its middle) in the world
function Vault.spot(self: any, f: Field, p: { number }): (number, number, number)
	local c, s = cos(f.yaw), sin(f.yaw)
	return f.x + p[1] * c + p[3] * s, self.cfg.Height + p[2], f.z - p[1] * s + p[3] * c
end

-- true places hang in the mist; what is far is drawn nearer, in its true direction and as big as it looks
function Vault.draw(self: any, d: number): number
	local N = self.cfg.Near
	return if d < N then d else N + (d - N) * self.cfg.Press
end

-- every colony breathes, slowly; two broad currents of light go over the whole roof
function Vault.breath(self: any, x: number, z: number, seed: number, now: number): number
	local W = self.cfg.Waves
	local t = now % 86400
	local long = 4 + 4 * hash(seed, 7, 11)
	local own = 0.5 + 0.5 * sin(TAU * (t / long + hash(seed, 3, 12)))
	local one = sin(TAU * ((x * 0.83 + z * 0.56) / W.Long - t * W.Speed / W.Long) + 1.4 * sin(z / 2300 + x / 4100))
	local two = sin(TAU * ((x * -0.41 + z * 0.91) / (W.Long * 1.7) - t * W.Speed * 0.7 / (W.Long * 1.7)) + 1.1 * sin(x / 1900))
	return W.Rest + W.Own * own + W.Strong * min(max(0, one) ^ 2 + 0.7 * max(0, two) ^ 2, 1)
end

-- the small hearts of light: most of the time low, each group rises and sinks in its own four to eight seconds, and a wave that comes by lifts them all
function Vault.heart(self: any, x: number, z: number, seed: number, now: number): number
	local H = self.cfg.Hearts
	local t = now % 86400
	local long = 4 + 4 * hash(seed, 7, 11)
	local own = 0.5 + 0.5 * sin(TAU * (t / long + hash(seed, 3, 12)))
	local W = self.cfg.Waves
	local wave = max(0, sin(TAU * ((x * 0.83 + z * 0.56) / W.Long - t * W.Speed / W.Long) + 1.4 * sin(z / 2300 + x / 4100))) ^ 3
	return min(H.Rest + H.Own * own * own + H.Wave * wave + 0.35 * Vault.flare(self, seed + 22, now), 1)
end

-- how much of a colony is seen from a place: the share of its marks that no other field's rock stands before. Rock is asked from a coarse relief (data.relief: how deep it hangs, a letter a cell)
function Vault.seen(self: any, f: Field, marks: { number }, others: { any }, ex: number, ey: number, ez: number): number
	local whole, many = 0, 0
	local roof = self.cfg.Height
	for m = 1, #marks, 3 do
		local px, py, pz = self:spot(f, { marks[m], marks[m + 1], marks[m + 2] })
		local dx, dy, dz = px - ex, py - ey, pz - ez
		many += 1
		if dy < 30 then continue end
		local flat = sqrt(dx * dx + dz * dz)
		local from, step = max((roof - self.cfg.Deep * 1.05 - ey) / dy, 0), max(110 / max(flat, 1), 0.02)
		local free = true
		for _, h in others do
			local o: Field = h.field or h
			if o.id == f.id then continue end
			local R = self.data[o.kind].relief
			-- does the way to it pass under this field at all
			local ox, oz = o.x - ex, o.z - ez
			local near = min(max((ox * dx + oz * dz) / max(flat * flat, 1), from), 1)
			if (ox - dx * near) ^ 2 + (oz - dz * near) ^ 2 > self.cfg.Mass * self.cfg.Mass * 1.4 then continue end
			local c, s = cos(o.yaw), sin(o.yaw)
			local u = from
			while u < 0.97 do
				local wx, wz = dx * u - ox, dz * u - oz
				local lx, lz = wx * c - wz * s, wx * s + wz * c
				local i, j = floor(lx / R.cell + R.wide / 2), floor(lz / R.cell + R.deep / 2)
				if i >= 0 and j >= 0 and i < R.wide and j < R.deep then
					local b = string.byte(R.rows, j * R.wide + i + 1) - 48
					if b > 0 and ey + dy * u > roof - b * 25 + 15 then free = false break end
				end
				u += step
			end
			if not free then break end
		end
		if free then whole += 1 end
	end
	return if many > 0 then whole / many else 1
end

-- once in a long while a handful of lights rises, holds and sinks again, all in one breath: few at a time
function Vault.flare(self: any, seed: number, now: number): number
	local F = self.cfg.Flare
	local age = (now % 86400 + hash(seed, 5, 13) * F.Every) % F.Every
	return if age < F.Lasts then sin(math.pi * age / F.Lasts) ^ 2 else 0
end

-- something huge swims past under the fields, every few minutes in each region; everybody sees the same one. Its head, its way, how far it has come out of the dark
local function swim(self: any, x: number, z: number, t: number): (number?, number, number, number, number)
	local P = self.cfg.Body
	local ri, rj = floor(x / P.Region), floor(z / P.Region)
	local call = self.call -- { t, x, z }: the F2 menu calls it past this place
	if call and t >= call.t and (t - call.t) * P.Speed < P.Region * 0.56 then
		local s = (t - call.t) * P.Speed - P.Region * 0.28
		local out = soft(-0.28, -0.2, s / P.Region) * (1 - soft(0.2, 0.28, s / P.Region))
		return call.x + s, call.z - 1500, 1, 0, out
	end
	local clock = t + hash(ri, rj, 41) * P.Every
	local turn = floor(clock / P.Every)
	local age = clock - turn * P.Every
	local way = P.Region * 0.8
	if age * P.Speed > way then return nil, 0, 0, 0, 0 end
	local a = hash(ri * 7 + turn % 9973, rj, 42) * TAU
	local dx, dz = cos(a), sin(a)
	local s = age * P.Speed - way / 2
	local side = (hash(ri * 7 + turn % 9973, rj, 43) - 0.5) * P.Region * 0.2
	local out = soft(-0.5, -0.36, s / way) * (1 - soft(0.4, 0.5, s / way))
	return (ri + 0.5) * P.Region + dx * s - dz * side, (rj + 0.5) * P.Region + dz * s + dx * side, dx, dz, out
end
Vault.swim = swim

local function girth(s: number): number
	return min(1, 0.45 + s * 4) * max(1 - s, 0.02) ^ 0.62
end
local function bend(P: any, s: number, t: number): number
	return P.Long * 0.085 * sin(s * 6.2 - t * 0.42) * (0.25 + s)
end

function Vault.body(self: any, x: number, z: number, now: number): { Piece }?
	local P = self.cfg.Body
	local t = now % 86400
	local hx, hz, dx, dz, whole = swim(self, x, z, t)
	if not hx then return nil end
	local out: { Piece } = {}
	local y = self.cfg.Height - P.Below + (1 - whole) * 900 -- it comes down out of the roof and goes back up into the dark
	local function at(s: number): (number, number)
		local b = bend(P, s, t)
		return hx - dx * s * P.Long - dz * b, hz - dz * s * P.Long + dx * b
	end
	local n = P.Pieces
	for i = 1, n do
		local a, b = (i - 1) / n, i / n
		local ax, az = at(a)
		local bx, bz = at(b)
		local w = P.Wide * girth((a + b) / 2)
		local long = sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
		table.insert(out, {
			name = if i == 1 then "BHead" elseif i == n then "BTail" elseif i % 2 == 0 then "BMidA" else "BMidB",
			x = (ax + bx) / 2, y = y + P.Long * 0.034 * sin(a * 6.5 - t * 0.42 + 1) * (0.35 + a), z = (az + bz) / 2, yaw = math.atan2(-(az - bz), ax - bx), roll = 0.06 * sin(t * 0.4 - a * 4),
			long = long * 1.5, wide = w * (if i == n then 1.15 else 1), tall = w,
		})
		if i == 4 or i == 12 then
			for _, side in { -1, 1 } do
				local beat = 0.28 * sin(t * 0.5 - a * 3)
				local yaw = math.atan2(-(az - bz), ax - bx) + side * 1.95
				local long2 = w * (if i == 4 then 2.6 else 1.3)
				table.insert(out, { name = "BFin", x = (ax + bx) / 2 + cos(yaw) * long2 * 0.42, y = y + long2 * 0.3 * sin(beat), z = (az + bz) / 2 - sin(yaw) * long2 * 0.42, yaw = yaw + math.pi, roll = beat, long = long2, wide = long2 * 0.8, tall = long2 })
			end
		end
	end
	return out
end

-- colonies brighten as its head comes near and sink behind it, then find their breath again
function Vault.dim(self: any, x: number, z: number, now: number): number
	local P = self.cfg.Body
	local hx, hz, dx, dz, whole = swim(self, x, z, now % 86400)
	if not hx or whole < 0.01 then return 1 end
	local along, aside = (x - hx) * dx + (z - hz) * dz, math.abs(-(x - hx) * dz + (z - hz) * dx)
	local near = exp(-(aside / (P.Wide * 3.2)) ^ 2) * whole
	local before = exp(-((along - 300) / 800) ^ 2)
	local behind = soft(200, -900, along) * (1 - soft(-P.Long * 1.1, -P.Long * 1.1 - 3200, along))
	return 1 + near * (0.5 * before - 0.42 * behind)
end

return Vault
