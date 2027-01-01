--!strict
-- Purpose: what a great whirlpool does to a ship: it drags a broad side harder, turns her head, strains the hull, floats wrecks at her and swallows her. Pure rules, no instances.
-- Dependencies: ShipConfig; the water itself (shape, stream, foam) belongs to the sea and comes in as `whirl`.
-- Public: ShipWhirl.over(sea, whirl) -> sea for ShipSim, .drag, .toss, .shudder, .peril, .plunge, .falling, .at(seaConfig, x, z), .ring(r), .strain(ship state, r, f, ...), .course(sx, sz, yaw, foam), .wreck(w, i, t), .fate(share, mast).
--
-- whirl(x, z, t) -> r, foam, sx, sz, ease? (Sea.whirl); r nil outside every whirlpool. r: studs from the
-- middle. foam: 0 on smooth dark water (weak pull) to 1 on white. sx, sz: the way the stream
-- runs, a unit vector; the middle lies on its left hand seen from above with z down the page.
-- ease: the strength of it, 0 at the rim to 1 inside, less while the pull rests; left out, the rim of ShipConfig.Whirl counts.

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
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

-- What the race does to the hull itself: pushes on heave (studs/s2), pitch and roll (radians/s2), for ShipSim to work into her weight.
-- The stream leans her over when it takes her from the side, a white arm lifts her bow as it comes, and the water in there boils without a beat.
local function beat(a: number): number
	return 0.5 * sin(a) + 0.35 * sin(a * 1.63 + 1.1) + 0.4 * sin(a * 0.43 + 2.7)
end
function ShipWhirl.toss(r: number, foam: number, atBow: number, sx: number, sz: number, ease: number, fx: number, fz: number, t: number, half: number): (number, number, number)
	local d = W.Toss
	local deep = clamp((d.From - r) / (d.From - W.Throat), 0, 1) * ease
	if deep <= 0 then
		return 0, 0, 0
	end
	local k = deep * (d.Calm + (1 - d.Calm) * foam)
	local quick = d.Beat * sqrt(45 / half) -- a long hull answers slowly
	local across = sx * -fz + sz * fx -- the stream against her side, from port when positive
	return d.Heave * k * beat(t * quick), d.Pitch * k * beat(t * quick * 0.8 + 5) + d.Arm * deep * (atBow - foam), d.Roll * k * beat(t * quick * 0.7 + 9) + d.Heel * k * across - d.Bank * deep * (fx * sx + fz * sz) -- her masts lean in over the hole
end

-- How hard her timbers shake, 0 to 1: a broad side, white water and the deep each add to it.
function ShipWhirl.shudder(r: number, foam: number, sx: number, sz: number, fx: number, fz: number): number
	local deep = clamp((W.Toss.From - r) / (W.Toss.From - W.Throat), 0, 1)
	return deep * deep * (0.35 + 0.65 * foam) * (0.45 + 0.55 * abs(sz * fx - sx * fz))
end

-- How frightened a crew has reason to be, 0 to 1.
function ShipWhirl.peril(r: number?): number
	return r and clamp((W.PerilFrom - r) / (W.PerilFrom - W.PerilFull), 0, 1) or 0
end

-- The sea as a hull feels it. Without a whirlpool in it the sea is handed back as it is.
function ShipWhirl.over(sea: any, whirl: Whirl?): any
	if not whirl then
		return sea
	end
	local current = sea.current
	return {
		height = sea.height, current = current, whirl = whirl, keep = sea.keep,
		-- its slope lies far below the sea bed round it, and there is no floor to strike in there
		ground = function(x: number, z: number): number
			return whirl(x, z, 0) and -1e5 or sea.ground(x, z)
		end,
		drag = function(x: number, z: number, t: number, fx: number, fz: number, load: number, half: number, u: number): (number, number, number, number, number, number, number, number, number)
			local r, foam, sx, sz, ease = whirl(x, z, t)
			if not r then
				return 0, 0, 0, 0, 0, 0, 0, 0, 0
			end
			ease = ease or clamp((W.Edge - r) / W.Fade, 0, 1)
			local dx, dz = ShipWhirl.drag(r, foam, sx, sz, ease, fx, fz, load)
			local _, atBow = whirl(x + fx * half, z + fz * half, t)
			local lift, pitch, roll = ShipWhirl.toss(r, foam, atBow, sx, sz, ease, fx, fz, t, half)
			local hold = clamp((W.Toss.From - r) / (W.Toss.From - W.WallFull), 0, 1) * ease
			-- the wall takes her head round with it, so a still wheel keeps her at one height and the helm steers her up or down
			local mx, mz = current(x, z, t)
			local with = fx * sx + fz * sz
			local along = with * with -- all this helps a hull that lies along the wall; pointed up it she has the whole hill before her
			local round = (mx * sx + mz * sz + u * with) / max(r, W.Throat)
			-- lying along the wall with way on, her keel bites and most of the pull runs away under her; too near the hole nothing holds
			local bite = W.Bite * (with > 0 and along or 0) * clamp(u / W.BiteWay, 0, 1) * clamp((r - W.BiteFrom) / (W.BiteFull - W.BiteFrom), 0, 1) * hold * max(mz * sx - mx * sz, 0)
			dx, dz = dx + sz * bite, dz - sx * bite
			-- the stream runs faster at the end nearer the middle, and that turns her
			local ax, az = current(x + fx * half, z + fz * half, t)
			local bx, bz = current(x - fx * half, z - fz * half, t)
			return dx, dz, -((ax - bx) * -fz + (az - bz) * fx) / (2 * half) * W.Shear - round * W.Round * hold, lift, pitch, roll, W.Carried * hold * along, W.Heavy * hold, hold * along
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
		x = s.x, y = s.y, z = s.z, yaw = s.yaw, pitch = s.pitch, roll = s.roll or 0, over = r and clamp((sx * -fz + sz * fx) * 1.4, -1, 1) or 0, vx = fx * s.u + cx + ix * d.In, vz = fz * s.u + cz + iz * d.In,
		turn = r and clamp(ShipWhirl.near(math.atan2(-ix, -iz), s.yaw), -d.Turn, d.Turn) or 0,
	}
end
-- She hangs on the edge first, her stern coming up and all her weight on the brim, and only then goes, faster than she tipped.
function ShipWhirl.falling(p: any, k: number): (number, number, number, number, number, number)
	local d = W.Fall
	local way = (1 - exp(-k * d.Slows)) / d.Slows
	local tip = clamp(k / d.Tips, 0, 1)
	tip = tip * tip * tip * (4 - 3 * tip) -- slow to start, then it runs away with her
	local hang = min(k, d.Hangs)
	local free = max(k - d.Hangs, 0)
	local drop = d.Sag * (1 - cos(pi * hang / d.Hangs)) / 2 + (free < d.Rush and d.Drop * free * free or d.Drop * d.Rush * (2 * free - d.Rush))
	local shake = exp(-((k - d.Hangs) / 0.5) ^ 2) -- the keel grinds over
	local heel = p.over * d.Heel * tip
	return p.x + p.vx * way, p.y - drop + 0.35 * shake * sin(k * 47), p.z + p.vz * way, p.yaw + p.turn * tip, p.pitch + (-d.Steep - p.pitch) * tip + 0.012 * shake * sin(k * 39), p.roll + (heel - p.roll) * tip + 0.015 * shake * sin(k * 53)
end

function ShipWhirl.near(a: number, b: number): number
	return (a - b + pi) % (2 * pi) - pi
end

return ShipWhirl
