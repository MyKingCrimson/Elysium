--!strict
-- Purpose: how an NPC ship sails and fights: comes alongside, holds the range, times the volley on the roll, braces, breaks off, keeps clear of burning oil and uses it.
-- Dependencies: ShipConfig, ShipGunnery, ShipWhirl.
-- Public: ShipCaptain.new(world, opts) -> captain(ship, t) for ShipWorld.spawn's `captain`.

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
local ShipGunnery = require(script.Parent:WaitForChild("ShipGunnery")) :: any
local ShipWhirl = require(script.Parent:WaitForChild("ShipWhirl")) :: any

local clamp, abs, pi, sqrt = math.clamp, math.abs, math.pi, math.sqrt

export type Opts = {
	sight: number?, range: number?, -- studs: when she turns on a ship, and how far off she likes to lie
	think: number?, -- seconds between decisions
	brace: number?, -- chance to brace against a volley in time
	casks: number?, -- oil casks she carries
	home: { x: number, z: number, radius: number }?, hostile: ((any) -> boolean)?,
}

local FIRE = 0.06 -- hotter than this and no captain steers there
local STRIDE, SEES, BERTH = 16, 8, 28 -- studs between two looks at the water, seconds of way she looks ahead, studs she keeps between hull and fire
local TURNS = 0.6 -- share of her best turning she counts on
local ROLLS = { 0, 0.8, -0.8 } -- astern, over the starboard rail, over the port rail
local CROWD = 0.55 -- share of her usual distance when there is fire on the prey's other side
local SOON = 7 -- seconds in which the prey must reach the oil
local LEAVES = 20 -- studs a second she must make herself: slower, and the oil spreads under her own keel
local LOOKS = { 0.3, -0.3, 0.6, -0.6, 1, -1, 1.5, -1.5, 2.2, -2.2 } -- radians off the wanted course, the nearest first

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
	local casks, veer = o.casks or 4, 0

	-- How hot the sea is on the way she would really take to a course, turning as slowly as she does: a look every few studs,
	-- by turns ahead of her port side, her keel and her starboard side.
	local function heatOn(s: any, yaw: number, reach: number, half: number, bend: number): number
		local n = math.ceil(reach / STRIDE)
		local x, z, head, worst = s.x, s.z, s.yaw, 0
		for i = 1, n do
			head += clamp(wrap(yaw - head), -bend, bend)
			local fx, fz = -math.sin(head), -math.cos(head)
			x += fx * STRIDE
			z += fz * STRIDE
			local out = (i % 3 - 1) * half
			worst = math.max(worst, world.heat(x - fz * out, z + fx * out) * (1.2 - 0.6 * i / n))
		end
		return worst
	end

	-- The wanted course, or the nearest one that leads clear of burning oil. All of them hot: the coolest.
	-- Once she has chosen a side she keeps to it while the fire lies in her way.
	local function clear(ship: any, want: number): number
		local s, hull = ship.state, ShipConfig.hull(ship.hull)
		local way = math.max(math.abs(s.u), hull.speed * 0.6)
		local reach, half = hull.length * 0.6 + 40 + way * SEES, hull.beam * 0.5 + BERTH
		local bend = STRIDE / way * hull.turn * TURNS
		local best, cool = want, heatOn(s, want, reach, half, bend)
		if cool < FIRE then
			veer = 0
			return want
		end
		for turn = 1, veer == 0 and 1 or 2 do
			local from = veer
			for _, off in LOOKS do
				if from == 0 or off * from * (turn == 1 and 1 or -1) > 0 then
					local hot = heatOn(s, want + off, reach, half, bend)
					if hot < FIRE then
						veer = off < 0 and -1 or 1
						return want + off
					elseif hot < cool then
						best, cool = want + off, hot
					end
				end
			end
		end
		return best
	end

	local function steer(ship: any, want: number)
		local s = ship.state
		if world.heat then
			want = clear(ship, want)
		end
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

	-- A cask over the rail where the prey is about to sail: right behind when it follows her, off the quarter when it cuts past.
	local function roll(ship: any, foe: any, t: number)
		local b = ShipConfig.hull(ship.hull).batteries.aft
		if casks < 1 or not b or ship.state.u < LEAVES or t < (ship.ready.aft or 0) then
			return
		end
		local s, f = ship.state, foe.state
		local fx, fz = -math.sin(f.yaw), -math.cos(f.yaw)
		local w, hull = ShipConfig.weapon(b.weapon), ShipConfig.hull(foe.hull)
		for _, off in ROLLS do
			local yaw = ShipGunnery.Facing.aft + off
			local shot = ShipGunnery.volley(s, "aft", yaw, 0, 0)[1]
			local x, _, z = ShipGunnery.at(shot, t + (w.falls or 1))
			local dx, dz = x - f.x, z - f.z
			local ahead, beside = dx * fx + dz * fz - hull.length * 0.5, abs(dx * fz - dz * fx)
			if ahead > 12 and ahead < math.max(f.u, 0) * SOON and beside < hull.beam * 0.5 + (w.radius or 0) and world:fire(ship.id, nil, "aft", yaw, 0) then
				casks -= 1
				return
			end
		end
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
		if gap < range * 2.2 then
			roll(ship, foe, t)
		end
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
		local lie = range
		if world.heat then
			-- fire beyond the prey: she closes in and leaves it no water but that
			local ux, uz = (f.x - s.x) / gap, (f.z - s.z) / gap
			local far = ShipConfig.hull(foe.hull).beam + 45
			if world.heat(f.x + ux * far, f.z + uz * far) > FIRE then
				lie = range * CROWD
			end
		end
		steer(ship, wrap(along + side * clamp((gap - lie) / range, -0.6, 0.6)))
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
