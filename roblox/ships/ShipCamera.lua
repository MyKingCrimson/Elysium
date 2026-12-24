--!strict
-- Purpose: where the camera at the wheel stands: calm behind a heaving hull, one short kick when struck, and the foe never lost from the picture after a hit. Pure maths, no instances.
-- Dependencies: ShipConfig, ShipSim.
-- Public: ShipCamera.new(yaw, y) -> cam, .struck(cam, now, side, weight), .fight(cam, now, foeId), .foe(cam, now) -> id?, .touched(cam, now), .frame(cam, now, dt, view) -> x, y, z, yaw, pitch, roll, fov.

local ShipConfig = require("./ShipConfig")
local ShipSim = require("./ShipSim")

local exp, clamp, abs, sin, cos, rad, pi = math.exp, math.clamp, math.abs, math.sin, math.cos, math.rad, math.pi

local CFG = {
	Up = 26, Back = 30, SideUp = 30, Fov = 70, Ease = 3.5, RollShare = 0.22, AboveSea = 7, AimZoom = 0.8,
	FightSeconds = 9, -- how long a foe counts as "the foe" after the last hit given or taken
	HoldSeconds = 3, -- and how long after a hit taken the camera keeps it in the picture
	Rest = 0.35, -- seconds the hand must be still before the camera helps
	Margin = rad(13), -- how far inside the edge of the picture the foe is kept
	Reach = rad(115), -- a foe further round than this is left alone: no half turns nobody asked for
	Follow = 5, -- how quickly it is brought back (1/s)
	Wider = 0.14, -- how much further back she stands meanwhile
	Ahead = 1.4, WaveFrom = 5, WaveFull = 18, -- a wave that stands this much higher, this many ship lengths ahead, is one the captain must see past the sails
	PeekSide = 0.3, PeekUp = 7, PeekOut = 1.3, PeekBack = 0.45, -- ship lengths to the side, studs up, and how quickly there and back (1/s)
	Kick = 1.3, KickRoll = 0.022, KickEase = 11, -- studs, radians, 1/s: one push, no shaking
}

export type Look = { yaw: number, pitch: number }
export type View = {
	pose: { x: number, y: number, z: number, yaw: number, roll: number }, hull: string, sail: number, look: Look, aiming: boolean,
	foe: { x: number, z: number }?, aspect: number, sea: (number, number) -> number,
}
export type Cam = {
	yaw: number, y: number, hold: number, wide: number, kick: number, side: number, peek: number, peekSide: number,
	foeId: number?, foeTill: number, touchedAt: number,
}

local ShipCamera = { CFG = CFG }

local function wrap(a: number): number
	return (a + pi) % (2 * pi) - pi
end

function ShipCamera.new(yaw: number, y: number): Cam
	return { yaw = yaw, y = y, hold = -1, wide = 0, kick = 0, side = 1, peek = 0, peekSide = 1, foeId = nil, foeTill = -1, touchedAt = -1 }
end

-- weight 0 to 1. Blows that arrive together make one kick, not a rattle.
function ShipCamera.struck(c: Cam, now: number, side: number, weight: number)
	c.hold = now + CFG.HoldSeconds
	if c.kick < 0.15 then
		c.kick, c.side = clamp(weight, 0.3, 1), side < 0 and -1 or 1
	end
end

function ShipCamera.fight(c: Cam, now: number, foeId: number)
	c.foeId, c.foeTill = foeId, now + CFG.FightSeconds
end

function ShipCamera.foe(c: Cam, now: number): number?
	return now < c.foeTill and c.foeId or nil
end

-- The player moved the camera: for a moment it is theirs alone.
function ShipCamera.touched(c: Cam, now: number)
	c.touchedAt = now
end

function ShipCamera.frame(c: Cam, now: number, dt: number, v: View): (number, number, number, number, number, number, number)
	local pose, look, hull = v.pose, v.look, ShipConfig.hull(v.hull)
	-- it follows the ship's course and height softly, so the hull heaves and leans inside a calm picture
	c.yaw += wrap(pose.yaw - c.yaw) * (1 - exp(-dt * CFG.Ease * 0.5))
	c.y += (pose.y - c.y) * (1 - exp(-dt * CFG.Ease))
	local fov = CFG.Fov + (v.sail > 2 and 4 * (v.sail - 2) or 0) - (v.aiming and 8 or 0)
	local holding = v.foe ~= nil and now < c.hold
	c.wide += ((holding and 1 or 0) - c.wide) * (1 - exp(-dt * 2.5))
	c.kick *= exp(-dt * CFG.KickEase)

	-- a sea is coming up over the bow and the sails hide it: step out to the side and a little higher, then come back slowly
	local ahead = hull.length * CFG.Ahead
	local wave = v.sea(pose.x - sin(pose.yaw) * ahead, pose.z - cos(pose.yaw) * ahead) - v.sea(pose.x, pose.z)
	local peek = cos(look.yaw) > 0.7 and not v.aiming and clamp((wave - CFG.WaveFrom) / (CFG.WaveFull - CFG.WaveFrom), 0, 1) or 0
	if c.peek < 0.05 and abs(look.yaw) > 0.05 then
		c.peekSide = look.yaw > 0 and 1 or -1 -- on the side she already looks past
	end
	c.peek += (peek - c.peek) * (1 - exp(-dt * (peek > c.peek and CFG.PeekOut or CFG.PeekBack)))

	local function stand(): (number, number, number)
		local yaw = c.yaw + look.yaw
		local broad = abs(sin(look.yaw))
		local back = (hull.length * 0.62 + CFG.Back + ShipSim.stage(v.sail, "cameraBack")) * (1 - 0.35 * broad) * (v.aiming and CFG.AimZoom or 1) * (1 + CFG.Wider * c.wide)
		local up = (CFG.Up + (CFG.SideUp - CFG.Up) * broad) * math.max(hull.length / 100, 0.4)
		local out = hull.length * CFG.PeekSide * c.peek * c.peekSide
		return pose.x + sin(yaw) * back + cos(yaw) * out, c.y + up + CFG.PeekUp * c.peek, pose.z + cos(yaw) * back - sin(yaw) * out
	end

	local x, y, z = stand()
	if holding and v.foe and now - c.touchedAt > CFG.Rest then
		-- the foe slides towards the edge as we roll and turn: bring it back inside, never past the edge it came from
		local half = math.atan(math.tan(rad(fov) / 2) * v.aspect)
		local foe = v.foe :: { x: number, z: number }
		local off = wrap(math.atan2(-(foe.x - x), -(foe.z - z)) - (c.yaw + look.yaw))
		local over = abs(off) - (half - CFG.Margin)
		if over > 0 and abs(off) < CFG.Reach then
			look.yaw += (off > 0 and 1 or -1) * over * (1 - exp(-dt * CFG.Follow))
			x, y, z = stand()
		end
	end
	local yaw = c.yaw + look.yaw
	-- pushed away from the side the blow came from
	local shove = -c.side * c.kick * CFG.Kick
	x += cos(pose.yaw) * shove
	z -= sin(pose.yaw) * shove
	y = math.max(y, v.sea(x, z) + CFG.AboveSea)
	return x, y, z, yaw, look.pitch, pose.roll * CFG.RollShare * cos(look.yaw) + c.side * c.kick * CFG.KickRoll, fov
end

return ShipCamera
