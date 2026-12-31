--!strict
-- Purpose: what a lamp thief wants, from the water up the post, to the lamp and back. The server's; it drives the same movement code that the clients show.
-- Dependencies: LampThiefData, LampThiefRoad, StalkMotion, SnufferMotion and their rigs. No instances: it can be tried outside Studio.
-- Public: new(kind, hull, seed) -> mind?; :step(dt, senses) -> events; :struck(dead), :parried(), :hurry(), :strike(foeId); :blowsUntil(frame), :touch(f0, f1, foot, head, r) -> frame?; :bodies() ; .phase, .holds, .sim.
--
-- senses = { ship = Frame, lit = boolean, foe = vector?, foeFar = number, foeId = number?, atLamp = boolean, free = boolean, frames = number? } in the ship's own water (LampThiefRoad.into); free: the combat system lets it
-- begin a blow; frames: how far that blow is, in 1/60 s
-- events: order (name, args) = tell the clients; stole, lost, strike, gone.
local Data = require("./LampThiefData") :: any
local Road = require("./LampThiefRoad")
local Stalk, StalkRig = require("./StalkMotion") :: any, require("./StalkRig") :: any
local Snuffer, SnufferRig = require("./SnufferMotion") :: any, require("./SnufferRig") :: any
local dot, len, clamp = vector.dot, vector.magnitude, math.clamp

local FPS = 60
local SAMPLES = 8 -- looks a frame, also between two steps of the body (HITBOX-RULES)

local Mind = {}
Mind.__index = Mind

local function roll(self: any, span: { number }): number
	return span[1] + (span[2] - span[1]) * self.random()
end

-- the body on its road, the same on server and client
function Mind.body(kind: string, road: any, seed: number): any?
	if kind == "Stalk" then
		return Stalk.new(StalkRig, seed)
	end
	local coil = Road.coil(road, Snuffer.wind)
	return coil and Snuffer.new(SnufferRig, coil, seed) or nil
end
-- how far along it stands, and where that is when it takes the lamp
function Mind.place(kind: string, sim: any, to: number?): number
	local key = kind == "Stalk" and "s" or "q"
	if to then sim[key] = to end
	return sim[key]
end
function Mind.seat(kind: string, road: any, sim: any): number
	return if kind == "Stalk" then road.seat else sim.road.stop
end
function Mind.world(kind: string, road: any, ship: any, into: any): any
	into.ship, into.lamp, into.last = ship, Road.lamp(road, ship), road.last
	into.path = kind == "Stalk" and Road.path(road, ship) or nil
	return into
end

function Mind.new(kind: string, hull: string, seed: number, random: (() -> number)?): any?
	local def, road = Data.Kinds[kind], Road.of(hull)
	local sim = def and road and Mind.body(kind, road, seed)
	if not sim then return nil end
	local self = setmetatable({
		kind = kind, def = def, road = road, hull = hull, seed = seed, sim = sim, world = {}, random = random or math.random,
		phase = "arrive", t = 0, since = 0, wait = 0, most = 0, holds = false, blows = 0, struckAt = -99, angry = false, out = {}, trace = {}, clock = 0,
	}, Mind) :: any
	self.start = if kind == "Stalk" then road.foot - def.below else Mind.seat(kind, road, sim) - def.below
	Mind.place(kind, sim, self.start)
	return self
end

local function order(self: any, name: string, args: any?)
	self.sim:order(name, args)
	table.insert(self.out, { "order", name, args })
end
local function enter(self: any, phase: string)
	self.phase, self.since = phase, self.t
	if phase == "arrive" then
		order(self, "climb", { to = Mind.seat(self.kind, self.road, self.sim) })
	elseif phase == "watch" then
		self.wait, self.most = roll(self, self.def.watch), roll(self, self.def.patience)
	elseif phase == "take" then
		order(self, self.kind == "Stalk" and "steal" or "take")
	elseif phase == "linger" then
		self.wait = roll(self, self.def.linger)
	elseif phase == "leave" then
		order(self, "climb", { to = self.start })
	elseif phase == "fall" then
		order(self, self.kind == "Stalk" and "drop" or "climb", { to = self.start })
	end
end
local function lose(self: any)
	if self.holds then
		self.holds = false
		table.insert(self.out, { "lost" })
	end
end

-- A blow landed on it: it flinches and lets the lamp go. Dead: it falls.
function Mind.struck(self: any, dead: boolean)
	if self.phase == "fall" then return end
	lose(self)
	self.angry = true
	if dead then
		enter(self, "fall")
	elseif self.sim.mode ~= "strike" and self.sim.mode ~= "hurt" and self.sim.mode ~= "climb" then
		order(self, "hurt")
		if self.phase == "take" or self.phase == "linger" then enter(self, "linger") end
	end
end
-- Its blow was turned away: it reels, and lets the lamp go as well.
function Mind.parried(self: any)
	if self.phase == "fall" then return end
	lose(self)
	self.angry = true
	self.trace = {}
	order(self, "hurt")
end
-- For the admin menu: on to the next thing it would do.
function Mind.hurry(self: any): string
	if self.phase == "watch" or self.phase == "linger" then self.wait, self.most = 0, 0 end
	return self.phase
end
-- The combat system has begun its blow: the body follows that clock (blowsUntil).
function Mind.strike(self: any, foeId: number?)
	self.blows += 1
	self.struckAt, self.clock, self.trace = self.t, 0, {}
	order(self, "strike", { foe = foeId })
end

local function move(self: any, dt: number, senses: any)
	local w = Mind.world(self.kind, self.road, senses.ship, self.world)
	w.foe = senses.foe or w.foe or w.lamp
	self.sim:step(dt, w)
	self.t += dt
end

-- Runs the body on until frame `to` of the blow, and keeps where the striking parts were. CombatServer asks for its frames in order, more than once.
function Mind.blowsUntil(self: any, to: number)
	local senses = self.senses
	if not senses then return end
	while self.sim.mode == "strike" and self.clock < to - 1e-4 do
		local step = math.min(1, to - self.clock)
		move(self, step / FPS, senses)
		self.clock += step
		local shapes = self.sim:blow()
		if shapes and shapes.a then shapes = { { a = shapes.b, b = shapes.b, r = shapes.r } } end -- the snuffer: a ball
		table.insert(self.trace, { frame = self.clock, shapes = shapes })
	end
end

local function between(p1: vector, q1: vector, p2: vector, q2: vector): number -- the least distance of two lines
	local d1, d2, r = q1 - p1, q2 - p2, p1 - p2
	local a, e, f = dot(d1, d1), dot(d2, d2), dot(d2, r)
	local s, t = 0, 0
	if a > 1e-8 then
		local c = dot(d1, r)
		if e > 1e-8 then
			local b = dot(d1, d2)
			local n = a * e - b * b
			s = n > 1e-8 and clamp((b * f - c * e) / n, 0, 1) or 0
			t = (b * s + f) / e
			if t < 0 then t, s = 0, clamp(-c / a, 0, 1) elseif t > 1 then t, s = 1, clamp((b - c) / a, 0, 1) end
		else
			s = clamp(-c / a, 0, 1)
		end
	elseif e > 1e-8 then
		t = clamp(f / e, 0, 1)
	end
	return len(p1 + d1 * s - p2 - d2 * t)
end

-- The first frame between f0 and f1 at which a claw or the mouth meets somebody who stands from `foot` to `head`, `r` thick; also on the way between two steps.
function Mind.touch(self: any, f0: number, f1: number, foot: vector, head: vector, r: number): number?
	local before: any = nil
	for _, now in self.trace do
		if now.frame > f1 + 1e-3 then break end
		if now.shapes and now.frame >= f0 - 1e-3 then
			for i = 1, SAMPLES do
				local k = i / SAMPLES
				for n, rod in now.shapes do
					local was = before and before.shapes and before.shapes[n] or rod
					local a, b = was.a + (rod.a - was.a) * k, was.b + (rod.b - was.b) * k
					if between(a, b, foot, head) <= rod.r + r then return clamp(now.frame, f0, f1) end
				end
			end
		end
		before = now
	end
	return nil
end

-- Its body for blades: { a, b, r } in the world
function Mind.bodies(self: any): { { a: vector, b: vector, r: number } }
	local F = self.sim.frames
	local out = {}
	if self.kind == "Stalk" then
		if not F.Head then return out end
		table.insert(out, { a = F.P7.p, b = F.P5.p, r = 1.1 })
		table.insert(out, { a = F.P5.p, b = F.P3.p, r = 1.3 })
		table.insert(out, { a = F.P3.p, b = F.Head.p + F.Head.x * 2.4, r = 1.3 })
		for _, s in { "L", "R" } do
			local f = F["Palm" .. s]
			table.insert(out, { a = F[`Arm{s}2`].p, b = f.p + Road.at({ p = vector.zero, x = f.x, y = f.y, z = f.z }, StalkRig.palm[s].along * 4), r = 0.8 })
		end
	else
		if not F.S41 then return out end
		for _, i in { 12, 17, 22, 27, 32, 36 } do
			table.insert(out, { a = F["S" .. i].p, b = F["S" .. math.min(41, i + 5)].p, r = 1.5 })
		end
		table.insert(out, { a = F.S41.p, b = F.S41.p + F.S41.x * 6, r = 2.6 })
	end
	return out
end
function Mind.middle(self: any): vector -- where its head grows from: distances are measured from here
	local F = self.sim.frames
	local f = self.kind == "Stalk" and F.P3 or F.S26
	return f and f.p or self.world.lamp
end

function Mind.step(self: any, dt: number, senses: any): { any }
	local sim, def = self.sim, self.def
	if self.t == 0 and self.phase == "arrive" then enter(self, "arrive") end
	self.senses = senses
	if sim.mode ~= "strike" then move(self, dt, senses) else self:blowsUntil(senses.frames or self.clock + dt * FPS) end
	local since = self.t - self.since
	local E = sim.events
	local phase = self.phase
	if E.off and self.kind == "Stalk" or E.dark then
		self.holds = true
		table.insert(self.out, { "stole" })
	end
	if E.lost then lose(self) end
	local resting = sim.mode == "still"
	-- strikes: whoever hurt it, or stands in its way
	local wants = senses.foe and senses.foeFar <= def.reach and self.blows < def.blows and self.t - self.struckAt > def.pause + 1.2
	if wants and resting and senses.free and (phase == "watch" or phase == "linger") then
		if not self.angry and senses.atLamp and since > 5 and (self.dared or 0) < self.t then
			self.dared = self.t + 4
			if self.random() < def.temper then self.angry = true end
		end
		if self.angry then
			table.insert(self.out, { "strike" }) -- the service asks the combat system, then calls :strike()
			local out = self.out
			self.out = {}
			return out
		end
	end
	if phase == "arrive" and resting then
		enter(self, "watch")
	elseif phase == "watch" and resting then
		if not senses.lit then
			if since > 6 then enter(self, "leave") end -- a dark ship has nothing for it
		elseif self.blows >= def.blows or self.angry and not senses.foe and since > 12 then
			enter(self, "leave")
		elseif not self.angry and (since > self.wait and not senses.atLamp or since > self.most) then
			enter(self, "take")
		end
	elseif phase == "take" and resting then
		enter(self, self.holds and "linger" or "watch")
	elseif phase == "linger" and resting then
		if since > self.wait or self.blows >= def.blows or not self.holds and not senses.foe then enter(self, "leave") end
	elseif phase == "leave" and resting or phase == "fall" and since > 4 or since > 240 then
		if self.phase ~= "gone" then
			self.phase = "gone"
			table.insert(self.out, { "gone", self.holds })
		end
	end
	local out = self.out
	self.out = {}
	return out
end

return Mind
