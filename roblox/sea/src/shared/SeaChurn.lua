--!strict
--!native
-- Purpose: the broken white water where a wave that a hull threw up has fallen back: it lies on the sea, drifts with it and dies.
-- Dependencies: Sea (its stream), SeaConfig.Churn
-- Public: SeaChurn.new() -> churn; churn:step(now, ships) with each ship's port and star (0..1, how much falls back on that side now; nil = 0); churn:land(x, z, radius, strength, now): water that comes down anywhere;
-- churn:at(x, z) -> white 0..1

local here = script.Parent :: any
local Sea = require(here:WaitForChild("Sea"))
local LOOK = require(here:WaitForChild("SeaConfig")).Churn

local SeaChurn = {}
SeaChurn.__index = SeaChurn

type Patch = { x: number, z: number, ax: number, az: number, side: number, born: number, power: number, low: number, long: number, beam: number, reach: number, white: number, wide: number }
type Held = { port: Patch?, star: Patch? }

local function smooth(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

function SeaChurn.new()
	return setmetatable({
		patches = {} :: { Patch },
		held = setmetatable({}, { __mode = "k" }) :: { [any]: Held }, -- the patch still being fed, per ship and side
		now = 0, water = Sea :: any, -- whose stream carries the patches (set by the client)
	}, SeaChurn)
end

-- A patch grows while the water still comes down harder; once that has eased (low = the least since), the next fall starts a patch of its own.
local function feed(self: any, ship: any, was: Patch?, side: number, power: number, now: number): Patch?
	if was and (was.low < 1 or power < was.power * LOOK.Ease) then
		was.low = math.min(was.low, power)
		if power < was.low + LOOK.Least then
			return was
		end
		was = nil
	elseif was and power <= was.power then
		return was
	elseif power < LOOK.Least then
		return nil
	end
	local ax, az = -math.sin(ship.yaw), -math.cos(ship.yaw) -- the bow looks along -Z
	local out = ship.beam * LOOK.Out * side
	local new: Patch = was or { low = 1, reach = 0, white = 0, wide = 0 } :: any
	new.x, new.z = ship.x - az * out + ax * ship.length * LOOK.Ahead, ship.z + ax * out + az * ship.length * LOOK.Ahead
	new.ax, new.az, new.side = ax, az, side
	new.born, new.power, new.long, new.beam = now, math.min(power, 1), ship.length * LOOK.Long, ship.beam
	if not was then
		if #self.patches >= LOOK.Most then
			table.remove(self.patches, 1)
		end
		table.insert(self.patches, new)
	end
	return new
end

function SeaChurn.step(self: any, now: number, ships: { any }?)
	local dt = math.clamp(now - self.now, 0, 0.25)
	self.now = now
	for _, ship in ships or {} do
		local held = self.held[ship] or {}
		self.held[ship] = held
		held.port = feed(self, ship, held.port, -1, ship.port or 0, now)
		held.star = feed(self, ship, held.star, 1, ship.star or 0, now)
	end
	for i = #self.patches, 1, -1 do
		local p = self.patches[i]
		local age = (now - p.born) / LOOK.Seconds
		if age >= 1 or age < 0 then
			table.remove(self.patches, i)
		else
			local cx, cz = self.water.current(p.x, p.z, now)
			p.x += cx * dt
			p.z += cz * dt
			p.wide = p.beam * (LOOK.Wide[1] + (LOOK.Wide[2] - LOOK.Wide[1]) * p.power) * (1 + LOOK.Spread * age)
			p.reach = math.max(p.long, p.wide) ^ 2
			p.white = LOOK.White * (0.45 + 0.55 * p.power) * (1 - smooth(age))
		end
	end
end

-- Thrown or falling water comes down here: a round patch of its own, wherever it came from.
function SeaChurn.land(self: any, x: number, z: number, radius: number, strength: number, now: number)
	if #self.patches >= LOOK.Most then
		table.remove(self.patches, 1)
	end
	table.insert(self.patches, { x = x, z = z, ax = 1, az = 0, side = 1, born = now, power = math.clamp(strength, 0, 1), low = 1, long = radius, beam = radius / LOOK.Out, reach = 0, white = 0, wide = 0 })
end

-- It breaks open from the edge inwards as it ages.
function SeaChurn.at(self: any, x: number, z: number): number
	local white = 0
	for _, p in self.patches do
		local dx, dz = x - p.x, z - p.z
		if dx * dx + dz * dz < p.reach and p.white > white then
			local along, across = (dx * p.ax + dz * p.az) / p.long, (dz * p.ax - dx * p.az) * p.side
			across /= if across < 0 then math.min(p.wide, p.beam * LOOK.Out) else p.wide -- it never reaches under the keel to her other side
			local d = along * along + across * across
			if d < 1 then
				local hole = math.noise(x / LOOK.Hole, z / LOOK.Hole, p.born % 64)
				white = math.max(white, p.white * smooth((1 - d + hole * 1.1 - 0.55 * (1 - p.white / LOOK.White)) * 1.6))
			end
		end
	end
	return white
end

return SeaChurn
