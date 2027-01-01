--!strict
-- Purpose: one hunt from the hush to the last cut: stages, movement, question, blows, weak zones, tiredness, carcass. The rules, no instances.
-- Dependencies: LeviathanConfig, LeviathanData, LeviathanHitbox; the sea, the ships and an event sink come in as `ctx`.
-- Public: Hunt.new(ctx, kindId, ship, t, seed) with :step(t), :hit(zone, amount, kind), :pull(), :give(), :cut(who), :words(who), :heart(where), :lure(x, z, seconds), :zones(), :along(at, side, up), :force(stage).
--
-- LeviathanService is a thin shell round this file, so the offline tests play whole hunts on the code the server runs.
-- Yaw is the ships': forward is (-sin yaw, -cos yaw).

local Config = require("./LeviathanConfig")
local Data = require("./LeviathanData")
local Hitbox = require("./LeviathanHitbox")
local S: { [string]: number }, H, Shelf = Config.Stage :: any, Config.Hit, Config.Shelf
local Contact = Config.Contact
local sin, cos, sqrt, min, max, clamp = math.sin, math.cos, math.sqrt, math.min, math.max, math.clamp

export type Ship = { id: number, x: number, z: number, yaw: number, speed: number, noise: number }
export type Ctx = {
	realm: ((string, number, number) -> number)?, sovereign: ((number, number) -> number)?, height: (number, number, number) -> number, deepness: (number, number) -> number, tide: (number) -> string,
	ship: (number) -> (Ship?, string?), near: (number, number, number) -> { Ship },
	strike: (number, any) -> (), push: (number, number, number, number) -> (), hold: (number, any, number, number) -> (),
	-- swimmers near a place, a wound for one of them, the still water's height; `shapes` shows the invisible shapes to a tester
	bodies: ((number, number, number) -> { { key: any, x: number, y: number, z: number } })?, wound: ((any, number, number, number, number) -> ())?,
	level: ((number, number, number) -> number)?, shapes: (({ any }, number) -> ())?,
	disturb: (any) -> number?, calm: (number) -> (), emit: (string, any, ...any) -> (),
}
export type ZoneState = { def: any, hp: number, broken: boolean }
export type Hunt = any

local Hunt = {}
Hunt.__index = Hunt

local GAP = 24 -- studs between two points of the trail her body follows
local OLD = 190 -- the room the distances below were first drawn for: each grows with the leviathan's own `room`
local function burrows(self: any): any -- one who waits in holes and has the body for it
	return Hitbox.Live[self.kind.id] and self.kind.holes or nil
end
local function strides(self: any): any -- one who walks on the sea floor and has the body for it
	return Hitbox.Live[self.kind.id] and self.kind.strides or nil
end
local function ring(self: any): boolean -- one who lies still, goes down and comes up somewhere else, and has the body for it
	return Hitbox.Live[self.kind.id] and self.kind.body == "ring"
end
local function coils(self: any): boolean -- the serpent with the living body: every blow is given by it, so she has to be up and free for each
	return Hitbox.Live[self.kind.id] and Config.Living.Free[self.kind.id] ~= nil
end
local FOLLOW = { hush = false, mark = false, shadow = true, measure = true, hunt = true, slack = true }

function Hunt.new(ctx: Ctx, kindId: string, ship: Ship, t: number, seed: number): Hunt
	local kind = Data.Kinds[kindId]
	assert(kind, "no such leviathan: " .. tostring(kindId))
	local fx, fz = -sin(ship.yaw), -cos(ship.yaw)
	local big = kind.room / OLD
	local gap = kind.body == "ring" and 1.6 * kind.room or 3.2 * kind.room
	-- ahead if that is deep water, else the first deep side
	for turn = 0, 7 do
		local a = ship.yaw + turn * math.pi / 4
		if ctx.deepness(ship.x - sin(a) * gap, ship.z - cos(a) * gap) >= Shelf.Deep then
			fx, fz = -sin(a), -cos(a)
			break
		end
	end
	local self = setmetatable({
		ctx = ctx, kind = kind, ship = ship.id, seen = ship, t = t, stage = "", since = t, left = 0, rng = seed % 2147483647 + 1,
		big = big, low = 0, x = ship.x + fx * gap, z = ship.z + fz * gap, yaw = ship.yaw + math.pi, speed = 0, depth = kind.depth, wantDepth = kind.depth,
		trail = {}, zone = {} :: { [string]: ZoneState }, order = {}, broken = {} :: { [string]: number }, tired = 0, line = -10, slacks = 0,
		blow = nil :: any, contact = nil :: any, nextBlow = t, upAt = 0, last = "", asked = 0, given = false, anchor = nil :: any, decoy = nil :: any, shelf = nil :: any, waves = {},
		shares = Config.Carcass.Shares, cuts = 0, spoken = nil :: any, heartGone = nil :: string?, over = nil :: string?,
	}, Hunt)
	-- begun in her own waters: then its border is a way out too
	self.home = ctx.realm ~= nil and ctx.realm(kindId, ship.x, ship.z) > 0
	self.beyond, self.bowed = 0, 0
	for _, z in (burrows(self) or strides(self) or kind).zones do
		self.zone[z.id] = { def = z, hp = z.hp, broken = false }
		table.insert(self.order, z.id)
	end
	local bx, bz = -sin(self.yaw), -cos(self.yaw)
	for i = 0, math.ceil((kind.real or kind.length) / GAP) do
		table.insert(self.trail, { self.x - bx * i * GAP, self.z - bz * i * GAP })
	end
	self:force("hush")
	return self
end

local function roll(self: Hunt): number
	self.rng = self.rng * 16807 % 2147483647
	return self.rng / 2147483647
end

local function wave(self: Hunt, record: any, seconds: number, later: number?)
	record.t0 = self.t + (later or 0)
	record.t1 = record.t0 + seconds
	local id = self.ctx.disturb(record)
	if id then
		table.insert(self.waves, { id = id, till = record.t1 })
	end
end

-- the water bulges over his head, he breaks through it, and the wave of that runs out to the ship (the sea needs 2.5 s to lift a bulge)
local function bulge(self: Hunt, later: number)
	local L = Config.Living
	wave(self, { kind = "swell", x = self.x, z = self.z, radius = L.Bulge.radius, height = L.Bulge.height, dirX = 1, dirZ = 0, speed = 0 }, 6, max(0, later - 2.3))
	wave(self, { kind = "ring", x = self.x, z = self.z, radius = L.Wave.radius, height = L.Wave.height, speed = L.Wave.speed }, 7, later)
end

local function away(ax: number, az: number, bx: number, bz: number): number
	return sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

---------------------------------------------------------------------- stages

function Hunt.finish(self: Hunt, how: string)
	if self.over then
		return
	end
	self.over = how
	for _, w in self.waves do
		self.ctx.calm(w.id)
	end
	table.clear(self.waves)
	self.ctx.emit("ended", self, how)
end

-- Also the F2 menu's way to jump to a stage.
function Hunt.force(self: Hunt, stage: string)
	local kind, ship, big = self.kind, self.seen, self.big
	local under = self.stage ~= "measure" and self.stage ~= "hunt" and self.stage ~= "slack"
	local was = self.stage
	self.stage, self.since, self.left, self.blow, self.asked = stage, self.t, S[stage] or math.huge, nil, 0
	if stage == "measure" and Hitbox.Live[kind.id] then
		self.upAt = self.t + Config.Living.Up
	end
	local lights = strides(self) and kind.ask.kind == "away" -- of her only the lanterns stand over the water until the hunt begins, far ahead where the ship follows them
	if lights and was == "measure" and stage == "hunt" then
		self.upAt = self.t + Config.Living.Up
		bulge(self, 3.4)
	elseif under and FOLLOW[stage] and stage ~= "shadow" and strides(self) and not (lights and stage == "measure") then
		self:arrive()
		bulge(self, 3.4) -- the sea lifts over her face, and runs out as a ring when it breaks
	end
	self.contact = nil
	self.wantDepth, self.low = kind.depth, 0
	local fx, fz = -sin(ship.yaw), -cos(ship.yaw)
	if stage == "hush" then
		wave(self, { kind = "hush", x = ship.x, z = ship.z, radius = 1100 * max(1, big / 2), strength = 1 }, S.hush + S.mark + 8)
	elseif stage == "shadow" and kind.body == "ring" then
		self:place(ship.x + fx * 1.4 * kind.room, ship.z + fz * 1.4 * kind.room)
	elseif stage == "measure" then
		self.wantDepth, self.left = -kind.ride, kind.ask.time or S.measure
		if burrows(self) then
			self:burrow()
			self.upAt = self.t + Config.Living.Up
			self.ctx.emit("stage", self, stage, self.left)
			return
		end
		-- she rises where the captain has to do something about her: abeam, dead ahead for the lantern, ahead for the ring
		if kind.ask.kind == "away" then
			self.anchor = { ship.x + fx * 2.1 * kind.room, ship.z + fz * 2.1 * kind.room, fx, fz }
			self:place(self.anchor[1], self.anchor[2]) -- she is still far under; only her lights are at the surface
		elseif kind.body == "ring" then
			self:place(ship.x + fx * 0.9 * kind.room, ship.z + fz * 0.9 * kind.room)
		elseif kind.ask.kind == "headon" then
			self.anchor = { ship.x - fz * 420 * big + fx * 120 * big, ship.z + fx * 420 * big + fz * 120 * big }
		else
			self.anchor = nil
		end
	elseif stage == "hunt" then
		self.wantDepth, self.nextBlow = -kind.ride, self.t + 3
	elseif stage == "slack" then
		self.slacks += 1
		self.wantDepth = -kind.ride
		self.left = self.slacks > 1 and S.slackAgain or S.slack
	elseif stage == "carcass" then
		self.wantDepth = -kind.ride
	end
	if ring(self) and under and (stage == "measure" or stage == "hunt") then
		if stage == "hunt" then
			self:place(ship.x + fx * 0.9 * kind.room, ship.z + fz * 0.9 * kind.room)
			self.upAt = self.t + Config.Living.Up
		end
		bulge(self, 2.2) -- where her rocks break the sea
	end
	self.ctx.emit("stage", self, stage, self.left)
end

-- A ring has no way to swim after a ship: she goes down and comes up somewhere else.
function Hunt.place(self: Hunt, x: number, z: number)
	if self.ctx.deepness(x, z) >= Shelf.Deep then
		self.x, self.z = x, z
		self.depth = self.kind.depth
	end
end

-- she comes up the slope at the distance she keeps, on the first side of the ship that is deep and nobody else's
function Hunt.arrive(self: Hunt)
	local ship, walk = self.seen, strides(self)
	local from = math.atan2(self.z - ship.z, self.x - ship.x)
	for turn = 0, 7 do
		local a = from + turn * math.pi / 4
		local x, z = ship.x + cos(a) * walk.room, ship.z + sin(a) * walk.room
		if self.ctx.deepness(x, z) >= Shelf.Deep and not (self.ctx.sovereign and self.ctx.sovereign(x, z) > 0) then
			self:place(x, z)
			break
		end
	end
	self.yaw, self.speed, self.upAt = math.atan2(-(ship.x - self.x), -(ship.z - self.z)), 0, self.t + Config.Living.Up
	self.ctx.emit("moved", self)
end

local ANSWER = {}
-- Kishar: something of yours over the rail, before you touch anything of hers
function ANSWER.give(self: Hunt, _ask: any, _ship: Ship, _dt: number): boolean
	return self.given
end
-- Lotan: put the bow on her and do not flinch
function ANSWER.headon(self: Hunt, ask: any, ship: Ship, dt: number): boolean
	local dx, dz = self.x - ship.x, self.z - ship.z
	local d = max(1, sqrt(dx * dx + dz * dz))
	local facing = (dx * -sin(ship.yaw) + dz * -cos(ship.yaw)) / d
	self.asked = (facing > cos(math.rad(ask.angle)) and ship.speed > 8) and self.asked + dt or max(0, self.asked - dt * 2)
	return self.asked >= ask.need
end
-- Shaqum: nothing she can hear
function ANSWER.quiet(self: Hunt, ask: any, ship: Ship, dt: number): boolean
	self.asked = ship.noise <= ask.noise and self.asked + dt or 0
	return self.asked >= ask.need
end
-- Nuru: turn your back on the harbour lights
function ANSWER.away(self: Hunt, ask: any, ship: Ship, dt: number): boolean
	local dx, dz = self.anchor[1] - ship.x, self.anchor[2] - ship.z
	local d = max(1, sqrt(dx * dx + dz * dz))
	local facing = (dx * -sin(ship.yaw) + dz * -cos(ship.yaw)) / d
	self.asked = (facing < cos(math.rad(ask.angle)) and ship.speed > 8) and self.asked + dt or max(0, self.asked - dt)
	return self.asked >= ask.need
end
-- Labbu: be gone when she begins to drink
function ANSWER.leave(self: Hunt, ask: any, ship: Ship, _dt: number): boolean
	return self.left <= 0.2 and away(self.x, self.z, ship.x, ship.z) > ask.radius
end

-- Burning oil or a false harbour: for a while she takes it for the ship.
function Hunt.lure(self: Hunt, x: number, z: number, seconds: number)
	self.decoy = { id = 0, x = x, z = z, yaw = 0, speed = 0, noise = 1, till = self.t + seconds }
end

function Hunt.give(self: Hunt): boolean
	if self.over or self.stage == "carcass" or self.stage == "hunt" or self.stage == "slack" then
		return false
	end
	self.given = true
	return true
end

---------------------------------------------------------------------- body

-- the next hole: off to one side of where the ship will be, and he faces it
function Hunt.burrow(self: Hunt, x: number?, z: number?)
	local ship, holes = self.seen, burrows(self)
	local ahead = ship.speed * 5
	local sx, sz = ship.x - sin(ship.yaw) * ahead, ship.z - cos(ship.yaw) * ahead
	if x and z then
		self:place(x, z)
	else
		local a = roll(self) * 2 * math.pi
		for turn = 0, 7 do -- the first deep place round the ship that is not the Storm Sovereign's
			local b = a + turn * math.pi / 4
			local hx, hz = sx + cos(b) * holes.off, sz + sin(b) * holes.off
			if self.ctx.deepness(hx, hz) >= Shelf.Deep and not (self.ctx.sovereign and self.ctx.sovereign(hx, hz) > 0) then
				self:place(hx, hz)
				break
			end
		end
		self.upAt = self.t + Config.Living.Hole
		bulge(self, Config.Living.Burst)
	end
	self.yaw, self.speed, self.moveAt = math.atan2(-(sx - self.x), -(sz - self.z)), 0, nil
	for i, p in self.trail do
		p[1], p[2] = self.x + sin(self.yaw) * (i - 1) * GAP, self.z + cos(self.yaw) * (i - 1) * GAP
	end
	self.ctx.emit("moved", self)
end

-- up in his hole he only turns to the ship; too far from it, or after a blow, he changes holes
local function wait(self: Hunt, ship: Ship, dt: number)
	local turn = (math.atan2(-(ship.x - self.x), -(ship.z - self.z)) - self.yaw + math.pi) % (2 * math.pi) - math.pi
	self.yaw += clamp(turn, -0.75 * dt, 0.75 * dt)
	if not self.blow and not self.contact and (self.moveAt and self.t >= self.moveAt or self.t > self.upAt and away(self.x, self.z, ship.x, ship.z) > burrows(self).far) then
		self:burrow()
	end
end

-- one step over the sea floor towards a place, in any direction, while she turns to `yaw`; false where the water is not hers
local function stride(self: Hunt, x: number, z: number, yaw: number, speed: number, spin: number, dt: number): boolean
	local turn = (yaw - self.yaw + math.pi) % (2 * math.pi) - math.pi
	self.yaw += clamp(turn, -spin * dt, spin * dt)
	local gap = away(x, z, self.x, self.z)
	self.speed = min(speed, gap / max(dt, 1e-3))
	if gap < 1 then
		return true
	end
	local k = self.speed * dt / gap
	local nx, nz = self.x + (x - self.x) * k, self.z + (z - self.z) * k
	local his = self.ctx.sovereign
	if self.ctx.deepness(nx, nz) < Shelf.Deep and self.ctx.deepness(nx, nz) < self.ctx.deepness(self.x, self.z) or his and his(nx, nz) > 0 and his(nx, nz) > his(self.x, self.z) then
		self.speed = 0
		return false
	end
	self.x, self.z = nx, nz
	return true
end

-- she goes round the ship at her distance with her face to it
local function pace(self: Hunt, ship: Ship, dt: number)
	local walk = strides(self)
	self.way = self.way or 1
	local a = math.atan2(self.z - ship.z, self.x - ship.x) + self.way * walk.drift
	if not stride(self, ship.x + cos(a) * walk.room, ship.z + sin(a) * walk.room, math.atan2(-(ship.x - self.x), -(ship.z - self.z)), walk.speed, walk.spin, dt) then
		self.way = -self.way
	end
end

-- where she has to stand for a blow to come down on that place, and how she faces then (the same arithmetic as in LeviathanLivingKishar)
local function stand(self: Hunt, id: string, x: number, z: number): (number, number, number)
	local land = strides(self).land[id]
	if not land then
		return self.x, self.z, self.yaw
	end
	local yaw = math.atan2(-(x - self.x), -(z - self.z)) - math.atan2(land[2], land[1])
	return x + sin(yaw) * land[1] + cos(yaw) * land[2], z + cos(yaw) * land[1] - sin(yaw) * land[2], yaw
end

local function swim(self: Hunt, tx: number, tz: number, speed: number, dt: number)
	local kind = self.kind
	if kind.body == "ring" then
		return
	end
	local want = math.atan2(-(tx - self.x), -(tz - self.z))
	local turn = (want - self.yaw + math.pi) % (2 * math.pi) - math.pi
	local gap = away(tx, tz, self.x, self.z)
	self.speed += clamp(min(speed, gap * 0.8) - self.speed, -30 * self.big * dt, 22 * self.big * dt)
	self.yaw += clamp(turn, -kind.turn * dt, kind.turn * dt)
	local nx, nz = self.x - sin(self.yaw) * self.speed * dt, self.z - cos(self.yaw) * self.speed * dt
	if self.ctx.deepness(nx, nz) < Shelf.Deep and self.ctx.deepness(nx, nz) < self.ctx.deepness(self.x, self.z) then
		self.speed = 0 -- the shelf is not hers
		return
	end
	local his = self.ctx.sovereign
	if his and his(nx, nz) > 0 and his(nx, nz) > his(self.x, self.z) then
		self.speed = 0 -- nor is his water
		return
	end
	self.x, self.z = nx, nz
	local first = self.trail[1]
	if away(first[1], first[2], nx, nz) >= GAP then
		local last = table.remove(self.trail)
		last[1], last[2] = nx, nz
		table.insert(self.trail, 1, last)
	end
end

-- World place of a point on her: along the trail for a serpent, stiff for an island, round the middle for a ring.
function Hunt.along(self: Hunt, at: number, side: number, up: number): (number, number, number, number)
	local x, z, yaw = self.x, self.z, self.yaw
	if self.kind.body == "ring" then
		x, z = x + at, z + side
		return x, self.ctx.height(x, z, self.t) + up - self.depth, z, math.atan2(at, side)
	elseif self.kind.body == "serpent" and at > 0 then
		local n = at / GAP
		local i = min(#self.trail - 1, math.floor(n) + 1)
		local a, b = self.trail[i], self.trail[i + 1]
		local f = min(1, n - math.floor(n))
		x, z = a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f
		yaw = math.atan2(-(a[1] - b[1]), -(a[2] - b[2]))
	else
		x, z = x + sin(yaw) * at, z + cos(yaw) * at
	end
	x, z = x + cos(yaw) * side, z - sin(yaw) * side
	return x, self.ctx.height(x, z, self.t) + up - self.depth, z, yaw
end

function Hunt.where(self: Hunt, id: string): (number, number, number, number)
	local z = self.zone[id].def
	return self:along(z.at, z.side, self:height(z))
end

function Hunt.open(self: Hunt, id: string): boolean
	local s = self.zone[id]
	local z = s.def
	if s.broken or (z.after and (self.broken[z.after] or 0) < (z.needs or 1)) then
		return false
	end
	return z.open == "always" or (z.open == "slack" and self.stage == "slack") or (z.open == "strike" and (self.blow ~= nil or self.low > self.t or self.stage == "slack"))
end

-- Height of a zone now: up on her raised front, or down at the water for a while after a blow and while she is tired.
function Hunt.height(self: Hunt, z: any): number
	return z.down and (self.stage == "slack" or self.stage == "carcass" or self.low > self.t) and z.down or z.up
end

-- For the shell: every zone with its place and whether a blow counts there now.
function Hunt.zones(self: Hunt): { any }
	local out = {}
	for _, id in self.order do
		local x, y, z, yaw = self:where(id)
		table.insert(out, { id = id, x = x, y = y, z = z, yaw = yaw, open = self:open(id), broken = self.zone[id].broken, size = self.zone[id].def.size })
	end
	return out
end

---------------------------------------------------------------------- hurting her

function Hunt.hit(self: Hunt, zoneId: string, amount: number, kind: string): (number, string)
	local s = self.zone[zoneId]
	if self.over or not s or self.stage == "carcass" or amount ~= amount or amount <= 0 then
		return 0, "none"
	end
	if self.stage ~= "hunt" and self.stage ~= "slack" then
		self:force("hunt") -- fired first
	end
	amount = min(amount, H.Longest) * (s.def.weak and s.def.weak[kind] or 1)
	local result = "hit"
	if s.broken then
		amount, result = 0, "broken"
	elseif not self:open(zoneId) then
		amount, result = amount * H.Closed, "shut"
	end
	-- a shut heart can be worn down but never stopped from outside
	s.hp = max(result == "shut" and 1 or 0, s.hp - amount)
	if s.hp <= 0 and not s.broken then
		s.broken, result = true, "broke"
		self.broken[s.def.group] = (self.broken[s.def.group] or 0) + 1
		self.ctx.emit("broke", self, zoneId)
		if s.def.heart then
			self:force("carcass")
			self.ctx.emit("slain", self)
			return amount, "slain"
		end
		self.tired += H.TireBreak
		if self.blow and self.blow.def.group == s.def.group then
			self.blow, self.contact, self.nextBlow = nil, nil, self.t + 4 -- the limb she was lifting is gone
		end
	end
	return amount, result
end

function Hunt.pull(self: Hunt): number
	self.line = self.t
	return self.stage == "slack" and Config.Pull.slack or self.stage == "hunt" and Config.Pull.hunt or Config.Pull.other
end

---------------------------------------------------------------------- her blows

local function strength(self: Hunt, group: string?): number
	if not group then
		return 1
	end
	local n = 0
	for _, id in self.order do
		if self.zone[id].def.group == group then
			n += 1
		end
	end
	return n > 0 and 1 - (self.broken[group] or 0) / n or 1
end

local function choose(self: Hunt, ship: Ship): any
	local d = away(self.x, self.z, ship.x, ship.z)
	local fit, only = {}, nil
	for _, a in self.kind.attacks do
		local under = self.t < self.upAt and (burrows(self) or strides(self) or ring(self) or coils(self) or (Hitbox.Own :: any)[self.kind.id] and (Hitbox.Own :: any)[self.kind.id][a.id]) -- her own body can't strike before she is up again
		if d >= a.near and d <= (strides(self) and strides(self).far or a.far) and strength(self, a.group) > 0 and not under then
			if a.id == self.last then
				only = a
			else
				table.insert(fit, a)
			end
		end
	end
	return fit[1 + math.floor(roll(self) * #fit)] or only
end

local function rage(self: Hunt): number
	for _, id in self.order do
		local s = self.zone[id]
		if s.def.heart then
			for _, r in Config.Rage do
				if s.hp / s.def.hp <= r.left then
					return r.rest
				end
			end
		end
	end
	return 1
end

---------------------------------------------------------------------- what a blow touches

-- struck far from the middle of the blow is a glancing blow
local function glance(c: any, v: any): number
	return 1 - H.Edge * min(1, away(c.b.x, c.b.z, v.x, v.z) / c.def.reach)
end

-- splash: only the water a limb threw up. It shoves and wounds nobody (HITBOX-RULES.md); a blow that is a wave does wound.
local function hitShip(self: Hunt, c: any, ship: any, share: number, splash: boolean)
	local a, b = c.def, c.b
	if not splash then
		self.ctx.strike(ship.id, { amount = a.amount * c.k * share, kind = a.kind, x = b.x, z = b.z })
	end
	if a.push then
		local dx, dz = ship.x - b.x, ship.z - b.z
		local d = sqrt(dx * dx + dz * dz)
		if d < 1 then
			dx, dz, d = b.ax, b.az, 1
		end
		self.ctx.push(ship.id, dx / d * a.push * share, a.push * 0.2 * share, dz / d * a.push * share)
	end
	if a.hold and not splash then
		self.ctx.hold(ship.id, self, a.hold * c.k, 4)
	end
end

local function hitBody(self: Hunt, c: any, who: any, share: number, splash: boolean)
	local dx, dz = who.x - c.b.x, who.z - c.b.z
	local d = max(1, sqrt(dx * dx + dz * dz))
	local push = (c.def.push or 14) * Contact.Throw * share
	self.ctx.wound(who.key, splash and 0 or min(Contact.BodyMost, c.def.amount * Contact.Body * c.k * share), dx / d * push, push * 0.4, dz / d * push)
end

-- The invisible shapes of the blow, looked at in small steps since the last beat: once per blow for each ship and swimmer.
-- What no solid part touched gets the thrown water at the end.
local function touch(self: Hunt)
	local c = self.contact
	if not c then
		return
	end
	local ctx, b = self.ctx, c.b
	local e = self.t - c.at
	b.hx, b.hz, b.turn = self.x, self.z, self.yaw
	local r = c.def.reach + Contact.Wide
	local ships = ctx.near(b.x, b.z, r)
	local bodies = ctx.bodies and ctx.bodies(b.x, b.z, r) or {}
	local still = ctx.level and ctx.level(b.x, b.z, self.t) or 0
	local to = min(e, c.till)
	while c.from <= to do
		local caps = Hitbox.solids(self.kind.id, b, c.from)
		if #caps > 0 then
			for _, ship in ships do
				if not c.hit[ship.id] and Hitbox.ship(caps, ship, ctx.height(ship.x, ship.z, self.t) - still) then
					c.hit[ship.id] = true
					hitShip(self, c, ship, glance(c, ship), false)
				end
			end
			for _, who in bodies do
				if not c.hit[who.key] and Hitbox.body(caps, who.x, who.y - still, who.z) then
					c.hit[who.key] = true
					hitBody(self, c, who, glance(c, who), false)
				end
			end
		end
		c.from += Contact.Step
	end
	if ctx.shapes then
		ctx.shapes(Hitbox.solids(self.kind.id, b, to), still)
	end
	if e < c.till then
		return
	end
	local splash = Hitbox.solid(self.kind.id, c.def.id)
	for _, ship in ships do
		local share = not c.hit[ship.id] and Hitbox.water(self.kind.id, c.def, b, ship.x, 0, ship.z)
		if share then
			hitShip(self, c, ship, share, splash)
		end
	end
	for _, who in bodies do
		local share = not c.hit[who.key] and Hitbox.water(self.kind.id, c.def, b, who.x, who.y - still, who.z)
		if share then
			hitBody(self, c, who, share, splash)
		end
	end
	if c.def.id == "coil" and coils(self) then -- held: she squeezes again
		self.grip = { at = c.at, hit = c.hit, b = b, n = 1 }
	end
	self.contact = nil
	if ctx.shapes then
		ctx.shapes({}, still)
	end
end

-- each squeeze heels the ship over to the other side; she drops when the swell under her goes
local function squeeze(self: Hunt)
	local g = self.grip
	local beat = g and Config.Living.Squeeze[g.n]
	if not beat or self.t < g.at + beat[1] then
		return
	end
	g.n += 1
	for id in g.hit do
		if type(id) == "number" then
			self.ctx.push(id, cos(g.b.yaw) * beat[2], math.abs(beat[2]) * 0.3, -sin(g.b.yaw) * beat[2])
		end
	end
	if not Config.Living.Squeeze[g.n] then
		self.grip = nil
	end
end

local function land(self: Hunt)
	local a, x, z = self.blow.def, self.blow.x, self.blow.z
	self.blow, self.last, self.nextBlow = nil, a.id, self.t + a.rest * rage(self)
	self.low = self.t + Config.Low
	if burrows(self) then
		if a.id == "breach" then -- he stays where he came up
			self.upAt = self.t + Config.Low
		else
			self.moveAt = self.t + Config.Low
			self.upAt = self.moveAt + Config.Living.Hole
		end
	elseif coils(self) or not strides(self) and not ring(self) and Hitbox.Live[self.kind.id] and (Hitbox.Own :: any)[self.kind.id][a.id] then
		self.upAt = self.t + (coils(self) and Config.Living.Free[self.kind.id][a.id] or Config.Living.Back)
	end
	self.ctx.emit("blow", self, a.id, x, z)
	if ring(self) and Config.Living.Ring[a.id] then -- what the closing stones squeeze out, and the slow swell when the sea comes back
		local w = Config.Living.Ring[a.id]
		wave(self, { kind = "ring", x = x, z = z, radius = w.radius, height = w.height, speed = w.speed }, w.long, w.late)
	end
	if a.wave and a.id ~= "drink" then -- her whirlpool began with the warning
		wave(self, { kind = a.wave.kind, x = x, z = z, radius = a.wave.radius, height = a.wave.height, speed = a.wave.speed, spin = a.wave.spin }, 7)
	end
end

local function fight(self: Hunt, ship: Ship, dt: number)
	if self.blow then
		local holes = burrows(self)
		if holes then
			local b = self.blow
			if b.def.id ~= "sickles" and self.t > b.at - b.def.windup + Config.Living.Gone and not b.moved then
				self.depth = self.kind.depth -- he has let himself down; then he is under the told place
				if self.t > b.at - 0.5 then
					b.moved = true
					local back = b.def.id == "feelers" and holes.feelers or 0
					self:burrow(b.x - b.shape.ax * back, b.z - b.shape.az * back)
					self.depth = 0
				end
			end
		elseif strides(self) then
			local walk, b = strides(self), self.blow
			if self.t < b.at - walk.set * 0.5 then
				stride(self, b.sx, b.sz, b.syaw, walk.haste, 0.7, dt)
			end
		elseif self.blow.def.kind == "ram" then
			swim(self, self.blow.x, self.blow.z, self.kind.speed * 1.7, dt)
		end
		local early, late = Hitbox.window(self.kind.id, self.blow.def.id)
		if not self.contact and self.t >= self.blow.at + early then
			local b, a = self.blow, self.blow.def
			self.contact = { def = a, at = b.at, from = early, till = late, hit = {}, k = max(0.35, strength(self, a.group)), b = b.shape }
		end
		if self.t >= self.blow.at then
			land(self)
		end
		return
	end
	if burrows(self) then
		wait(self, ship, dt)
		if self.t < self.nextBlow or self.t < self.upAt then
			return
		end
	elseif strides(self) then
		if self.t > self.low and self.t > self.upAt then -- while the blow lies in the water she does not move
			pace(self, ship, dt)
		end
	else -- circles the ship, always a little ahead of where it goes
		local a, room, lead = self.t * 0.16 / self.big * 1.4, self.kind.room, 60 * self.big
		swim(self, ship.x + cos(a) * room - sin(ship.yaw) * lead, ship.z + sin(a) * room - cos(ship.yaw) * lead, self.kind.speed, dt)
	end
	if self.kind.body == "ring" and away(self.x, self.z, ship.x, ship.z) > (ring(self) and 1.25 or 1.8) * self.kind.room and self.t >= self.nextBlow then
		local was, wasZ = self.x, self.z
		self:place(ship.x - sin(ship.yaw) * self.kind.room, ship.z - cos(ship.yaw) * self.kind.room)
		self.nextBlow = self.t + 7
		if ring(self) and away(was, wasZ, self.x, self.z) < 1 then -- too shallow there: she stays, and waits for the ship to come back
			self.nextBlow = self.t + 1.5
			return
		elseif ring(self) then -- down here, and up again there
			self.upAt = self.t + Config.Living.Leap
			self.nextBlow = self.upAt
			bulge(self, 6.4)
		end
		self.ctx.emit("moved", self)
		return
	end
	if self.t < self.nextBlow then
		return
	end
	local def = choose(self, ship)
	if not def then
		self.nextBlow = self.t + 1
		return
	end
	-- the place is chosen now and does not move: a ship that turns or stops is not there any more
	local lead = def.id == "drink" and 0 or def.windup * 0.8 * ship.speed
	local x, z = ship.x - sin(ship.yaw) * lead, ship.z - cos(ship.yaw) * lead
	if def.id == "drink" or def.id == "stones" then
		x, z = self.x, self.z
	end
	local dx, dz, d = x - self.x, z - self.z, away(self.x, self.z, x, z)
	if d <= 1 then
		dx, dz, d = -sin(self.yaw), -cos(self.yaw), 1
	end
	if def.arm and ring(self) and (d < def.arm[1] or d > def.arm[2]) then
		self.nextBlow = self.t + 0.5 -- her legs don't come down there
		return
	end
	local sx, sz, syaw = 0, 0, 0
	if strides(self) then
		sx, sz, syaw = stand(self, def.id, x, z)
		if away(sx, sz, self.x, self.z) > strides(self).reach or self.ctx.deepness(sx, sz) < Shelf.Deep then
			self.nextBlow = self.t + 0.5 -- she could not be there in time
			return
		end
	end
	local shape = { id = def.id, x = x, z = z, ax = dx / d, az = dz / d, yaw = ship.yaw, hx = self.x, hz = self.z, turn = self.yaw }
	self.blow = { def = def, x = x, z = z, at = self.t + def.windup, shape = shape, sx = sx, sz = sz, syaw = syaw }
	if def.id == "drink" then
		wave(self, { kind = "hollow", x = x, z = z, radius = def.wave.radius, height = def.wave.height, spin = def.wave.spin }, def.windup + 5)
	end
	if coils(self) and Config.Living.Lift[def.id] then -- the sea lifts where her back or her tail comes up
		local w = Config.Living.Lift[def.id]
		wave(self, { kind = "swell", x = x, z = z, radius = w.radius, height = w.height, dirX = 1, dirZ = 0, speed = 0 }, w.long, w.late)
	end
	if burrows(self) and def.id == "feelers" then -- they draw her down a little while they hold her
		wave(self, { kind = "hollow", x = x, z = z, radius = Config.Living.Drag.radius, height = Config.Living.Drag.height }, 7, def.windup - 1.2)
	elseif burrows(self) and def.id == "breach" then
		wave(self, { kind = "swell", x = x, z = z, radius = Config.Living.Bulge.radius, height = Config.Living.Bulge.height, dirX = 1, dirZ = 0, speed = 0 }, 6, def.windup - 2.6)
	end
	self.ctx.emit("windup", self, def.id, x, z, def.windup, def.tell, def.reach, ship.yaw, (ship :: any).beam)
end

---------------------------------------------------------------------- the clock

function Hunt.step(self: Hunt, t: number)
	local dt = min(0.5, t - self.t)
	if dt <= 0 or self.over then
		return
	end
	self.t = t
	self.left -= dt
	for i = #self.waves, 1, -1 do
		if self.waves[i].till <= t then
			table.remove(self.waves, i)
		end
	end
	self.depth += clamp(self.wantDepth - self.depth, -26 * self.big * dt, 26 * self.big * dt)
	if self.stage == "carcass" then
		if self.left <= 0 or self.shares <= 0 and self.heartGone then
			self:finish("slain")
		end
		return
	end
	local ship, why = self.ctx.ship(self.ship)
	if not ship then
		self:finish(why == "sunk" and "taken" or "lost")
		return
	end
	self.seen = ship
	local prey = self.decoy and self.decoy.till > t and self.decoy or ship

	if FOLLOW[self.stage] then
		if self.ctx.deepness(ship.x, ship.z) < Shelf.Deep then
			local tide = self.ctx.tide(t)
			self.shelf = self.shelf or { at = t, tide = tide }
			if tide ~= self.shelf.tide or t - self.shelf.at > Shelf.Longest then
				self:finish("escaped")
				return
			end
		else
			self.shelf = nil
		end
		if self.ctx.sovereign then -- he stands above her: she lets go of a ship that reaches his water
			self.bowed = self.ctx.sovereign(ship.x, ship.z) > 0 and self.bowed + dt or 0
			if self.bowed > Config.Realm.Yield then
				self:finish("yielded")
				return
			end
		end
		if self.home then
			self.beyond = self.ctx.realm(self.kind.id, ship.x, ship.z) < -Config.Realm.Chase and self.beyond + dt or 0
			if self.beyond > Config.Realm.Turn then
				self:finish("escaped")
				return
			end
		end
	end

	if self.stage == "hush" then
		if self.left <= 0 then
			self:force("mark")
		end
	elseif self.stage == "mark" then
		if self.left <= 0 then
			self:force("shadow")
		end
	elseif self.stage == "shadow" then
		if ship.noise > Config.Notice.Loud then
			self.left -= dt * (Config.Notice.Quicken - 1)
		end
		local a, near = t * 0.12 / self.big, 110 * self.big
		swim(self, prey.x + cos(a) * near, prey.z + sin(a) * near, max(self.kind.speed * 0.7, prey.speed * 1.15), dt)
		if self.left <= 0 then
			self:force("measure")
		end
	elseif self.stage == "measure" then
		local abeam, ahead = 150 * self.big, 40 * self.big
		local ax, az = ship.x + cos(ship.yaw) * abeam - sin(ship.yaw) * ahead, ship.z - sin(ship.yaw) * abeam - cos(ship.yaw) * ahead
		if self.anchor then
			local a = self.anchor
			if a[3] then -- harbour lights keep their distance from whoever follows them
				a[1], a[2] = a[1] + a[3] * ship.speed * dt, a[2] + a[4] * ship.speed * dt
			end
			ax, az = a[1], a[2]
		end
		if burrows(self) then
			wait(self, ship, dt)
		elseif strides(self) and self.kind.ask.kind ~= "away" then
			if t > self.upAt then
				pace(self, ship, dt)
			end
		else
			swim(self, ax, az, max(self.kind.speed * 0.6, ship.speed * 1.1), dt)
		end
		if ANSWER[self.kind.ask.kind](self, self.kind.ask, ship, dt) then
			self:finish("letgo")
		elseif self.left <= 0 then
			self:force("hunt")
		end
	else
		local held = t - self.line < 1
		if self.stage == "slack" then
			self.speed = max(0, self.speed - 20 * dt)
			if self.left <= 0 then
				self.tired = 0
				self:force("hunt")
			end
		else
			self.tired = clamp(self.tired + (held and H.Tire or -H.Rest) * dt, 0, 2)
			if self.tired >= 1 and not self.blow and not self.contact then
				self:force("slack")
			else
				fight(self, prey, dt)
				touch(self)
				squeeze(self)
			end
		end
	end
end

---------------------------------------------------------------------- the rite

-- The words count only before the first cut.
function Hunt.words(self: Hunt, who: any): boolean
	if self.stage ~= "carcass" or self.over or self.cuts > 0 or self.spoken then
		return false
	end
	self.spoken = who
	return true
end

-- One of eight shares. Returns the number of the cut; from Free + 1 on it is waste.
function Hunt.cut(self: Hunt, _who: any): (number?, boolean?)
	if self.stage ~= "carcass" or self.over or self.shares <= 0 then
		return nil, nil
	end
	self.shares -= 1
	self.cuts += 1
	return self.cuts, self.cuts > Config.Carcass.Free
end

function Hunt.heart(self: Hunt, where: string): boolean
	if self.stage ~= "carcass" or self.over or self.heartGone or (where ~= "house" and where ~= "sea") then
		return false
	end
	self.heartGone = where
	return true
end

return Hunt
