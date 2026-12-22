--!strict
-- Purpose: how the bodies move in a healing cast: the caster behind the seal, the healed player as the wounds close. Keys made by roblox/tools/animlab/mend.luau.
-- Dependencies: none. Angles are WeaponAnims degrees; seconds from the start of the cast (release 0.9, thread lands 1.2).
-- Public: MendBody.caster(t, right) -> (cast pose, weight, added pose, drop), MendBody.healed(t) -> (added pose, drop), MendBody.Release, .Hold, .Over.

type Pose = { [string]: { number } }
type Key = { [string]: any }

local KEYS: { [string]: { Key } } = {
	Caster = { -- t, joints added to the stance; LS/LE/LW are absolute, weight Hold; Drop in studs
		{ t = 0.00, R = { 0, 0, 0 }, W = { 0, 0, 0 }, N = { 0, 0, 0 }, RS = { 0, 0, 0 }, RE = { 0, 0, 0 }, LS = { 117.0, 0, -0.0 }, Hold = 0, Drop = 0.00 }, -- arm 27.0 deg up, -0.0 aside
		{ t = 0.14, R = { -2, -4, 0 }, W = { -5, -12, 0 }, N = { 2, 13, 0 }, RS = { -14, 0, 14 }, RE = { 14, 0, 0 }, LS = { 124.0, 0, -15.7 }, Hold = 1, Drop = 0.14 }, -- arm 27.0 deg up, -0.0 aside
		{ t = 0.55, R = { 0, -3, 0 }, W = { 4, -9, 0 }, N = { 6, 10, 0 }, RS = { -24, 0, 20 }, RE = { 26, 0, 0 }, LS = { 113.0, 0, -11.8 }, Hold = 1, Drop = 0.03 }, -- arm 27.0 deg up, 0.0 aside
		{ t = 0.84, R = { 1, -4, 0 }, W = { 6, -11, 0 }, N = { 5, 12, 0 }, RS = { -28, 0, 22 }, RE = { 30, 0, 0 }, LS = { 110.0, 0, -14.8 }, Hold = 1, Drop = 0.00 }, -- arm 27.0 deg up, -0.0 aside
		{ t = 0.94, R = { -4, -7, 0 }, W = { -9, -17, 0 }, N = { 6, 20, 0 }, RS = { -36, 0, 26 }, RE = { 18, 0, 0 }, LS = { 130.1, 0, -23.2 }, Hold = 1, Drop = 0.20 }, -- arm 27.0 deg up, -0.0 aside
		{ t = 1.20, R = { -3, -6, 0 }, W = { -6, -14, 0 }, N = { 5, 17, 0 }, RS = { -30, 0, 22 }, RE = { 20, 0, 0 }, LS = { 126.1, 0, -19.5 }, Hold = 1, Drop = 0.16 }, -- arm 27.0 deg up, -0.0 aside
		{ t = 1.65, R = { -2, -4, 0 }, W = { -4, -8, 0 }, N = { 2, 10, 0 }, RS = { -18, 0, 16 }, RE = { 16, 0, 0 }, LS = { 123.0, 0, -11.8 }, Hold = 1, Drop = 0.12 }, -- arm 27.0 deg up, 0.0 aside
		{ t = 2.00, R = { -2, 0, 0 }, W = { -8, 2, 0 }, N = { -10, -2, 0 }, RS = { -6, 0, 8 }, RE = { 8, 0, 0 }, LS = { 127.0, 0, 1.9 }, Hold = 0, Drop = 0.10 }, -- arm 27.0 deg up, -0.0 aside
		{ t = 2.35, R = { 0, 0, 0 }, W = { 0, 0, 0 }, N = { 0, 0, 0 }, RS = { 0, 0, 0 }, RE = { 0, 0, 0 }, LS = { 117.0, 0, -0.0 }, Hold = 0, Drop = 0.00 }, -- arm 27.0 deg up, -0.0 aside
	},
	Healed = { -- t, everything added to the stance; Drop in studs
		{ t = 1.10, W = { 0, 0, 0 }, N = { 0, 0, 0 }, RS = { 0, 0, 0 }, LS = { 0, 0, 0 }, RE = { 0, 0, 0 }, LE = { 0, 0, 0 }, Drop = 0 },
		{ t = 1.20, W = { -5, 0, 0 }, N = { -8, 0, 0 }, RS = { 8, 0, -4 }, LS = { 8, 0, 4 }, RE = { 14, 0, 0 }, LE = { 14, 0, 0 }, Drop = 0.10 }, -- the strands land
		{ t = 1.42, W = { 8, 0, 0 }, N = { 12, 0, 0 }, RS = { -14, 0, 12 }, LS = { -14, 0, -12 }, RE = { 8, 0, 0 }, LE = { 8, 0, 0 }, Drop = 0 }, -- a breath, chest open
		{ t = 1.75, W = { 4, 0, 0 }, N = { 3, 0, 0 }, RS = { -8, 0, 8 }, LS = { -8, 0, -8 }, RE = { 10, 0, 0 }, LE = { 10, 0, 0 }, Drop = 0.05 }, -- held while the stitches run
		{ t = 2.08, W = { -4, 0, 0 }, N = { -5, 0, 0 }, RS = { 2, 0, 3 }, LS = { 2, 0, -3 }, RE = { 8, 0, 0 }, LE = { 8, 0, 0 }, Drop = 0.11 }, -- breath let go
		{ t = 2.32, W = { 5, 0, 0 }, N = { 6, 0, 0 }, RS = { -9, 0, 7 }, LS = { -9, 0, -7 }, RE = { 0, 0, 0 }, LE = { 0, 0, 0 }, Drop = 0 }, -- the last wound shuts: up to full height
		{ t = 2.75, W = { 0, 0, 0 }, N = { 0, 0, 0 }, RS = { 0, 0, 0 }, LS = { 0, 0, 0 }, RE = { 0, 0, 0 }, LE = { 0, 0, 0 }, Drop = 0 },
	},
}

local Body = {
	Release = 0.9,
	Hold = 0.86, -- a longer cast waits here
	Over = 2.35, -- the caster is back at rest
	HealedFrom = 1.1,
	HealedOver = 2.75,
}

local CAST = { "R", "W", "N", "LS" } -- replace what the body did
local ADDED = { "RS", "RE" } -- on top of it
local HEALED = { "W", "N", "RS", "LS", "RE", "LE" }
local STILL = { 0, 0, 0 }
local OTHER = { RS = "LS", RE = "LE", RW = "LW", LS = "RS", LE = "RE", LW = "RW" }

local function between(list: { Key }, t: number): (Key, Key, number)
	if t <= list[1].t then return list[1], list[1], 0 end
	for index = 2, #list do
		if t <= list[index].t then
			local a, b = list[index - 1], list[index]
			local q = (t - a.t) / (b.t - a.t)
			return a, b, q * q * (3 - 2 * q)
		end
	end
	return list[#list], list[#list], 0
end

local function blend(a: { number }, b: { number }, q: number): { number }
	return { a[1] + (b[1] - a[1]) * q, a[2] + (b[2] - a[2]) * q, a[3] + (b[3] - a[3]) * q }
end

-- The same movement with the arms swapped.
local function mirrored(pose: Pose): Pose
	local out: Pose = {}
	for key, v in pose do
		out[OTHER[key] or key] = { v[1], -v[2], -v[3] }
	end
	return out
end

-- right = the right arm casts (the left is broken).
function Body.caster(t: number, right: boolean): (Pose, number, Pose, number)
	local a, b, q = between(KEYS.Caster, t)
	local cast: Pose = { LE = STILL, LW = STILL }
	local added: Pose = {}
	for _, key in CAST do
		cast[key] = blend(a[key], b[key], q)
	end
	for _, key in ADDED do
		added[key] = blend(a[key], b[key], q)
	end
	if right then cast, added = mirrored(cast), mirrored(added) end
	return cast, a.Hold + (b.Hold - a.Hold) * q, added, a.Drop + (b.Drop - a.Drop) * q
end

function Body.healed(t: number): (Pose, number)
	local a, b, q = between(KEYS.Healed, t)
	local added: Pose = {}
	for _, key in HEALED do
		added[key] = blend(a[key], b[key], q)
	end
	return added, a.Drop + (b.Drop - a.Drop) * q
end

return Body
