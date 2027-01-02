--!strict
-- Purpose: one lift ride as a sum: doors, speed, slowing while the world loads, turning round, giving up.
-- Dependencies: none. Pure, tested outside Studio.
-- Public: PassageRide.new(settings) -> ride; ride:start(), ride:turnBack(), ride:step(dt, seen) -> event?

local PassageRide = {}
PassageRide.__index = PassageRide

export type Settings = { length: number, shortest: number, cruise: number, slow: number, closing: number, grace: number, giveUp: number, twin: boolean }
-- what the server sees: is the other copy there for everybody in the cabin, is the place at an end there for all, for anyone
export type Seen = { twin: boolean, all: { [string]: boolean }, any: { [string]: boolean }, riders: number, gone: number? }
export type Ride = typeof(setmetatable({} :: {
	set: Settings, phase: string, side: string, from: string, to: string, gone: number, speed: number, clock: number, late: number,
}, PassageRide))

local function other(side: string): string
	return if side == "A" then "B" else "A"
end

function PassageRide.new(set: Settings): Ride
	return setmetatable({ set = set, phase = "Idle", side = "A", from = "A", to = "A", gone = 0, speed = 0, clock = 0, late = 0 }, PassageRide)
end

function PassageRide.top(self: Ride): number -- never faster than the shortest ride allows
	return math.min(self.set.cruise, self.set.length / self.set.shortest)
end

function PassageRide.start(self: Ride): boolean
	if self.phase ~= "Idle" then
		return false
	end
	self.phase, self.from, self.to, self.gone, self.clock, self.late = "Closing", self.to, other(self.to), 0, 0, 0
	return true
end

-- the lever inside, pulled halfway: back as far as it came
function PassageRide.turnBack(self: Ride): boolean
	if self.phase == "Closing" then
		self.phase, self.to = "Opening", self.from
		self.clock = 0
		return true
	elseif self.phase ~= "Riding" then
		return false
	end
	self.from, self.to = self.to, self.from
	self.gone, self.late, self.speed = self.set.length - self.gone, 0, 0
	return true
end

-- events: "shift" (everybody in the cabin goes to copy ride.side now), "arrived", "fault" (late for too long, goes back)
function PassageRide.step(self: Ride, dt: number, seen: Seen): string?
	local set = self.set
	if self.phase == "Closing" or self.phase == "Opening" then
		self.clock += dt
		if self.clock >= set.closing then
			local opened = self.phase == "Opening"
			self.phase = if opened then "Idle" else "Riding"
			return if opened then "arrived" else nil
		end
		return nil
	elseif self.phase ~= "Riding" then
		return nil
	end
	if set.twin and self.side ~= self.to and self.gone >= set.length / 2 and (seen.twin or seen.riders == 0) then
		self.side = self.to
		return "shift"
	end
	local there = (self.side == self.to or not set.twin) and (seen.all[self.to] or seen.riders == 0)
	if not there and self.late > set.grace and seen.any[self.to] and (self.side == self.to or not set.twin) then
		there = true -- the ones who are ready get out, the slow one's own door opens a little later
	end
	local want = self:top()
	local left = set.length - self.gone
	if not there then
		want = math.clamp(want * left / (set.length / 2), math.min(set.slow, want), want)
	end
	if there then
		want = math.min(want, math.max(math.sqrt(2 * 7 * left), 1.5)) -- brakes before the end, so the shaft never stops dead
	end
	self.speed += math.clamp(want - self.speed, -8 * dt, 8 * dt) -- gently, nobody is thrown about
	self.gone = seen.gone or self.gone + self.speed * dt
	local last = set.length - set.slow -- as long as the end is not there, the shaft simply goes on
	if not there and self.gone >= last then
		self.gone = last
		self.late += dt
		if seen.gone then
			self.speed = 0 -- a floor that really moves has no endless shaft: it waits just before the end
		end
		if self.late >= set.giveUp then
			self:turnBack()
			return "fault"
		end
	elseif self.gone >= set.length - (if seen.gone then 0.3 else 0.05) then
		self.gone, self.speed, self.phase, self.clock = set.length, 0, "Opening", 0
	end
	return nil
end

return PassageRide
