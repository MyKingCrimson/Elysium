--!strict
-- Purpose: how an NPC ship sails and fights: comes alongside, holds the range, times the volley on the roll, braces, breaks off.
-- Dependencies: ShipConfig, ShipGunnery, ShipWhirl.
-- Public: ShipCaptain.new(world, opts) -> captain(ship, t) for ShipWorld.spawn's `captain`.

local ShipConfig = require("./ShipConfig")
local ShipGunnery = require("./ShipGunnery")
local ShipWhirl = require("./ShipWhirl")

local clamp, abs, pi, sqrt = math.clamp, math.abs, math.pi, math.sqrt

export type Opts = {
	sight: number?, range: number?, -- studs: when she turns on a ship, and how far off she likes to lie
	think: number?, -- seconds between decisions
	brace: number?, -- chance to brace against a volley in time
	home: { x: number, z: number, radius: number }?, hostile: ((any) -> boolean)?,
}

local ShipCaptain = {}

local function wrap(a: number): number
	return (a + pi) % (2 * pi) - pi
end

function ShipCaptain.new(world: any, opts: Opts?): (any, number) -> ()
	local o: Opts = opts or {}
	local sight, range = o.sight or 900, o.range or 130
	local think = o.think or 0.2
	local hostile = o.hostile or function(_: any): boolean
		return true
	end
	local nextThink, braceTill, side = 0, 0, 1
	local prey: number? = nil

	local function steer(ship: any, want: number)
		local s = ship.state
		ship.input.rudder = clamp(-(wrap(want - s.yaw) * 2.4 - s.r * 2.2), -1, 1)
	end

	local function pick(ship: any): any
		local best, bestGap = nil, sight
		for id, other in world.ships do
			if id ~= ship.id and not other.captain and not other.damage.sinkingAt and not other.lashed and hostile(other) then
				local dx, dz = other.state.x - ship.state.x, other.state.z - ship.state.z
				local gap = sqrt(dx * dx + dz * dz)
				if gap < bestGap then
					best, bestGap = other, gap
				end
			end
		end
		return best
	end

	return function(ship: any, t: number)
		ship.input.brace = t < braceTill
		if t < nextThink then
			return
		end
		nextThink = t + think
		local s = ship.state
		if world.sea.whirl then
			local r, foam, sx, sz = world.sea.whirl(s.x, s.z, s.t)
			if r and r < ShipConfig.Whirl.Shun then
				-- no prize is worth that: she turns and runs for it
				ship.input.sail, ship.input.brace = 3, false
				steer(ship, ShipWhirl.course(sx, sz, foam))
				return
			end
		end
		local foe = prey and world.ships[prey] or nil
		if not foe or foe.damage.sinkingAt or foe.lashed then
			foe = pick(ship)
			prey = foe and foe.id or nil
		end
		if not foe then
			-- a slow round of her home water
			local h = o.home
			ship.input.sail = 1
			if h then
				local dx, dz = s.x - h.x, s.z - h.z
				local out = sqrt(dx * dx + dz * dz)
				local round = math.atan2(dx, dz) + pi / 2
				steer(ship, round + pi + clamp((h.radius - out) / h.radius, -1, 1) * 0.9)
			else
				ship.input.rudder = 0
			end
			return
		end
		local f = foe.state
		local yaw, _, gap = ShipGunnery.lay(s, f, "RibBow", 4)
		if gap > range * 2.2 then
			ship.input.sail = 3
			steer(ship, wrap(s.yaw + yaw))
			return
		end
		-- right behind her or bow to bow: a wise captain falls off and slackens sail, or the two lie locked for good
		if math.cos(yaw) > 0.75 and gap < (ShipConfig.hull(ship.hull).length + ShipConfig.hull(foe.hull).length) * 0.62 then
			ship.input.sail = 1
			steer(ship, wrap(s.yaw + yaw - (yaw > 0 and 1 or -1) * 1.1))
			return
		end
		-- alongside: the same course as the prey, edged in or out to keep the range
		side = yaw > 0 and 1 or -1
		local along = abs(wrap(f.yaw - s.yaw)) < pi / 2 and f.yaw or f.yaw + pi
		steer(ship, wrap(along + side * clamp((gap - range) / range, -0.6, 0.6)))
		-- more sail when the prey draws ahead, less when it falls behind
		local ahead = math.cos(yaw) * gap
		ship.input.sail = ahead > 90 and 3 or ahead > 25 and 2 or ahead < -60 and 0 or 1
		local battery = side > 0 and "port" or "starboard"
		local b = ShipConfig.hull(ship.hull).batteries[battery]
		if b and t >= (ship.ready[battery] or 0) and gap < range * 1.8 and t > braceTill then
			local ay, ap = ShipGunnery.lay(s, f, b.weapon, 4)
			-- wait for the deck to come level: a volley on the wrong roll goes into the sky or the sea
			if abs(s.roll) < 0.1 and ShipGunnery.allowed(ship.hull, battery, ay, ap) then
				world:fire(ship.id, nil, battery, ay, ap)
			end
		end
		-- sees the prey's bows drawn (loaded, broadside on): half the time she takes cover
		local seen = math.max(foe.ready.port or 0, foe.ready.starboard or 0) - t
		if seen > 5.2 and math.random() < (o.brace or 0.5) then
			braceTill = t + 1.6
		end
	end
end

return ShipCaptain
