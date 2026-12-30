--!strict
-- Purpose: what a great whirlpool does to a ship: it drags a broad side harder, turns her head, strains the hull, floats wrecks at her and swallows her. Pure rules, no instances.
-- Dependencies: ShipConfig; the water itself (shape, stream, foam) belongs to the sea and comes in as `whirl`.
-- Public: ShipWhirl.over(sea, whirl) -> sea for ShipSim, .drag, .at(seaConfig, x, z), .ring(r), .strain(ship state, r, f, ...), .course(sx, sz, yaw, foam), .wreck(w, i, t), .fate(share, mast).
--
-- whirl(x, z, t) -> r, foam, sx, sz, ease? (Sea.whirl); r nil outside every whirlpool. r: studs from the
-- middle. foam: 0 on smooth dark water (weak pull) to 1 on white. sx, sz: the way the stream
-- runs, a unit vector; the middle lies on its left hand seen from above with z down the page.
-- ease: the strength of it, 0 at the rim to 1 inside, less while the pull rests; left out, the rim of ShipConfig.Whirl counts.

local ShipConfig = require("./ShipConfig")
local W = ShipConfig.Whirl
local clamp, abs, min, max, exp, log, sqrt, sin, cos, pi = math.clamp, math.abs, math.min, math.max, math.exp, math.log, math.sqrt, math.sin, math.cos, math.pi

export type Whirl = (x: number, z: number, t: number) -> (number?, number, number, number, number?)

local ShipWhirl = {}

-- Studs a second the hull is dragged inward over and above the stream that carries everything,
-- and radians a second her head is turned. fx, fz: her bow. load: 0 to 1, how full the hold is.
function ShipWhirl.drag(r: number, foam: number, sx: number, sz: number, ease: number, fx: number, fz: number, load: number): (number, number, number)
	local ox, oz = sz, -sx -- outward
	-- a hull along the radius lies square across the stream: the whole length of her is caught
	local broad = clamp((abs(fx * ox + fz * oz) - W.Free) / (1 - W.Free), 0, 1)
	local pull = W.Grab * broad * (2 - broad) * (W.GrabCalm + W.GrabFoam * foam) * min(1, W.GrabNear / r) * ease * (1 + W.GrabLoad * load)
	return -ox * pull, -oz * pull, 0
end

-- The sea as a hull feels it. Without a whirlpool in it the sea is handed back as it is.
function ShipWhirl.over(sea: any, whirl: Whirl?): any
	if not whirl then
		return sea
	end
	local current = sea.current
	return {
		height = sea.height, current = current, whirl = whirl,
		-- its slope lies far below the sea bed round it, and there is no floor to strike in there
		ground = function(x: number, z: number): number
			return whirl(x, z, 0) and -1e5 or sea.ground(x, z)
		end,
		drag = function(x: number, z: number, t: number, fx: number, fz: number, load: number, half: number): (number, number, number)
			local r, foam, sx, sz, ease = whirl(x, z, t)
			if not r then
				return 0, 0, 0
			end
			local dx, dz = ShipWhirl.drag(r, foam, sx, sz, ease or clamp((W.Edge - r) / W.Fade, 0, 1), fx, fz, load)
			-- the stream runs faster at the end nearer the middle, and that turns her
			local ax, az = current(x + fx * half, z + fz * half, t)
			local bx, bz = current(x - fx * half, z - fz * half, t)
			return dx, dz, -((ax - bx) * -fz + (az - bz) * fx) / (2 * half) * W.Shear
		end,
	}
end

-- The whirlpool of this sea that a place lies in, or nil. seaConfig: SeaConfig, whose Whirls are { x, z, reach, ... }.
-- `more`: studs beyond the rim that still count.
function ShipWhirl.at(seaConfig: any, x: number, z: number, more: number?): any
	local w = seaConfig.SunlessOurs and seaConfig.Whirls and seaConfig.Whirls.upper
	return w and (x - w.x) ^ 2 + (z - w.z) ^ 2 < (w.reach + (more or 0)) ^ 2 and w or nil
end

-- 0 outside, then one more for each ring further in. The last is the throat.
function ShipWhirl.ring(r: number?): number
	if not r then
		return 0
	end
	local n = 0
	for _, ring in W.Rings do
		if r < ring.within then
			n += 1
		end
	end
	return n
end

-- Shares of the hull and of the sails lost in one second. sail: the stage set, brace: 0 to 1.
function ShipWhirl.strain(r: number, foam: number, broad: number, sail: number, brace: number): (number, number)
	local deep = clamp((W.StrainFrom - r) / (W.StrainFrom - W.Throat), 0, 1)
	local hull = W.Strain * deep * (0.4 + 0.8 * foam) * (0.5 + broad) * (1 - W.BraceCut * brace)
	local sails = r < W.SailsFrom and max(0, sail - 3) * W.SailStrain or 0
	return hull, sails
end

-- The course that gains most: out, but slanting with the stream; more so on white water.
function ShipWhirl.course(sx: number, sz: number, foam: number): number
	local out = foam > 0.5 and W.SlantFoam or W.SlantDark
	local with = sqrt(1 - out * out)
	return math.atan2(-(sz * out + sx * with), -(-sx * out + sz * with))
end

-- Where wreck i drifts at time t: in from the race to the throat along the stream. One formula, so nobody has to send it.
-- Returns x, z, how old it is (0 to 1), and its number, which changes when a new one comes.
function ShipWhirl.wreck(w: { x: number, z: number }, i: number, t: number): (number, number, number, number)
	local d = W.Wrecks
	local at = t / d.Life + (i - 1) / d.Count
	local no = math.floor(at)
	local k = at - no
	local shrink = log(d.From / d.To) / d.Life
	local r = d.From * exp(-shrink * k * d.Life)
	local start = (no * d.Count + i) * 2.399 -- the golden angle: never two on one line
	local a = start + d.Turn / (2 * shrink) * (1 / (r * r) - 1 / (d.From * d.From))
	return w.x + r * cos(a), w.z + r * sin(a), k, no * d.Count + i
end

-- Over the edge: does ship and crew arrive together, and how does she look?
function ShipWhirl.fate(share: number): (boolean, number)
	return share > W.Holds, share * W.FallKeeps
end

-- Over the brim: her bow is drawn in and tips first, the stern rises, then all of her goes. The server and every client
-- work it out from the same moment: plunge() keeps how she came to the edge, falling() says where she is k seconds later.
function ShipWhirl.plunge(sea: any, s: any): any
	local fx, fz = -sin(s.yaw), -cos(s.yaw)
	local cx, cz = sea.current(s.x, s.z, s.t)
	local r, _, sx, sz = sea.whirl(s.x, s.z, s.t)
	local d = W.Fall
	local ix, iz = r and -sz or 0, r and sx or 0 -- towards the middle
	return {
		x = s.x, y = s.y, z = s.z, yaw = s.yaw, pitch = s.pitch, vx = fx * s.u + cx + ix * d.In, vz = fz * s.u + cz + iz * d.In,
		turn = r and clamp(ShipWhirl.near(math.atan2(-ix, -iz), s.yaw), -d.Turn, d.Turn) or 0,
	}
end
function ShipWhirl.falling(p: any, k: number): (number, number, number, number, number)
	local d = W.Fall
	local way = (1 - exp(-k * d.Slows)) / d.Slows
	local tip = clamp(k / d.Tips, 0, 1)
	tip = tip * tip * (3 - 2 * tip)
	local drop = k < d.Rush and d.Drop * k * k or d.Drop * d.Rush * (2 * k - d.Rush)
	return p.x + p.vx * way, p.y - drop, p.z + p.vz * way, p.yaw + p.turn * tip, p.pitch + (-d.Steep - p.pitch) * tip
end

function ShipWhirl.near(a: number, b: number): number
	return (a - b + pi) % (2 * pi) - pi
end

return ShipWhirl
