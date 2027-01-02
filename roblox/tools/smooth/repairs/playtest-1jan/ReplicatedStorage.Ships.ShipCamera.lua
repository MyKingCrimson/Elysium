--!strict
-- Purpose: where the camera at the wheel stands: calm behind a heaving hull, one short kick when struck, and the foe never lost from the picture after a hit. Pure maths, no instances.
-- Dependencies: ShipConfig, ShipSim.
-- Public: ShipCamera.new(yaw, y) -> cam, .struck(cam, now, side, weight), .fight(cam, now, foeId), .foe(cam, now) -> id?, .touched(cam, now), .frame(cam, now, dt, view) -> x, y, z, yaw, pitch, roll, fov.

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
local ShipSim = require(script.Parent:WaitForChild("ShipSim")) :: any

local exp, clamp, abs, sin, cos, rad, pi = math.exp, math.clamp, math.abs, math.sin, math.cos, math.rad, math.pi

local CFG = {
	SmallShip = 65, -- studs: behind anything shorter the camera comes nearer, or a skiff is a speck
	Up = 36, Back = 30, SideUp = 32, Fov = 70, Ease = 3.5, RollShare = 0.22, AboveSea = 7, AimZoom = 0.8,
	FightSeconds = 9, -- how long a foe counts as "the foe" after the last hit given or taken
	HoldSeconds = 3, -- and how long after a hit taken the camera keeps it in the picture
	Rest = 0.35, -- seconds the hand must be still before the camera helps
	Margin = rad(13), -- how far inside the edge of the picture the foe is kept
	Reach = rad(115), -- a foe further round than this is left alone: no half turns nobody asked for
	Follow = 5, -- how quickly it is brought back (1/s)
	Wider = 0.14, -- how much further back she stands meanwhile
	Ahead = 1.4, WaveFrom = 5, WaveFull = 18, -- a wave that stands this much higher, this many ship lengths ahead, is one the captain must see past the sails
	PeekUp = 0.2, PeekMax = 26, PeekOut = 1.3, PeekBack = 0.45, -- ship lengths up, studs at most, and how quickly there and back (1/s). Never to the side: the captain stays in the middle
	SteepFrom = 1500, SteepFull = 1000, SteepEase = 1.6, SteepLift = 0.1, SteepMost = 0.35, -- on a whirlpool's slope (studs from its middle) the camera leans with the ship and a little higher, so deck, crew and the course over the stern stay in the picture (1/s, then parts of its distance, radians)
	Kick = 1.3, KickRoll = 0.022, KickEase = 11, -- studs, radians, 1/s: one push, no shaking
}

export type Look = { yaw: number, pitch: number }
export type View = {
	pose: { x: number, y: number, z: number, yaw: number, roll: number, pitch: number? }, hull: string, sail: number, look: Look, aiming: boolean,
	foe: { x: number, z: number }?, aspect: number, sea: (number, number) -> number,
	whirl: number?, -- studs from the middle of a whirlpool she is in
}
export type Cam = {
	yaw: number, y: number, hold: number, wide: number, kick: number, side: number, peek: number, steep: number, tilt: number,
	foeId: number?, foeTill: number, touchedAt: number,
}

local ShipCamera = { CFG = CFG }

local function wrap(a: number): number
	return (a + pi) % (2 * pi) - pi
end

function ShipCamera.new(yaw: number, y: number): Cam
	return { yaw = yaw, y = y, hold = -1, wide = 0, kick = 0, side = 1, peek = 0, steep = 0, tilt = 0, foeId = nil, foeTill = -1, touchedAt = -1 }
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

	-- a sea is coming up over the bow and the sails hide it: rise above it, then come down slowly
	local ahead = hull.length * CFG.Ahead
	local wave = v.sea(pose.x - sin(pose.yaw) * ahead, pose.z - cos(pose.yaw) * ahead) - v.sea(pose.x, pose.z)
	local peek = cos(look.yaw) > 0.7 and not v.aiming and clamp((wave - CFG.WaveFrom) / (CFG.WaveFull - CFG.WaveFrom), 0, 1) or 0
	c.peek += (peek - c.peek) * (1 - exp(-dt * (peek > c.peek and CFG.PeekOut or CFG.PeekBack)))

	local r = v.whirl
	local steep = r and not v.aiming and clamp((CFG.SteepFrom - r) / (CFG.SteepFrom - CFG.SteepFull), 0, 1) or 0
	local slow = 1 - exp(-dt * CFG.SteepEase)
	c.steep += (steep - c.steep) * slow
	c.tilt += (clamp(pose.pitch or 0, -CFG.SteepMost, CFG.SteepMost) - c.tilt) * slow
	local lean = (c.tilt - CFG.SteepLift) * c.steep * math.max(cos(look.yaw), 0)

	local function stand(): (number, number, number)
		local yaw = c.yaw + look.yaw
		local broad = abs(sin(look.yaw))
		local eye = hull.eye
		if eye then -- what stands behind her wheel is too high to look over: from just in front of it, and out past her side when one looks round
			local k = clamp((broad - 0.35) / 0.65, 0, 1)
			k = k * k * (3 - 2 * k)
			local away = (eye.back + (eye.side - eye.back) * k) * (1 + CFG.Wider * c.wide * k)
			local over = eye.up + (hull.length * CFG.SideUp / 100 - eye.up) * k
			-- it goes with her as she pitches, or what stands behind it would tip through it; only the horizon stays level
			local tip = clamp(pose.pitch or 0, -0.5, 0.5) * (1 - k)
			away = away * cos(tip) + eye.up * sin(tip)
			return pose.x + sin(yaw) * away, c.y + over - eye.back * sin(tip) * 0.6 + math.min(hull.length * CFG.PeekUp, CFG.PeekMax) * c.peek - away * math.tan(lean), pose.z + cos(yaw) * away
		end
		local back = (hull.length * 0.62 + CFG.Back * clamp(hull.length / CFG.SmallShip, 0.4, 1) + ShipSim.stage(v.sail, "cameraBack")) * (1 - 0.35 * broad) * (v.aiming and CFG.AimZoom or 1) * (1 + CFG.Wider * c.wide)
		local up = (CFG.Up + (CFG.SideUp - CFG.Up) * broad) * math.max(hull.length / 100, 0.3)
		return pose.x + sin(yaw) * back, c.y + up + math.min(hull.length * CFG.PeekUp, CFG.PeekMax) * c.peek - back * math.tan(lean), pose.z + cos(yaw) * back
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
	return x, y, z, yaw, look.pitch + lean, pose.roll * CFG.RollShare * cos(look.yaw) + c.side * c.kick * CFG.KickRoll, fov
end

return ShipCamera
