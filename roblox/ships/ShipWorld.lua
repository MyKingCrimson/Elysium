--!strict
-- Purpose: every ship on the sea and what they do to each other: helm, volleys, hits, rams, waves, boarding, sinking. The rules, no instances.
-- Dependencies: ShipConfig, ShipSim, ShipGunnery, ShipDamage, ShipWhirl; a sea, a wind and an event sink are passed in.
-- Public: ShipWorld.new(sea, wind, emit) with :spawn, :remove, :setHelm, :input, :fire, :step, :near, :damage, :scorch, :push, :hold, :release, :repair, :patch, :refit, :tether, :untether, :lash, :claim, :unlash, :ownerLeft, :ownerBack.
--
-- ShipService (server) is a thin shell round this file. It has no Roblox calls, so
-- the offline tests play whole fights on the same code the server runs.

local ShipConfig = require("./ShipConfig")
local ShipSim = require("./ShipSim")
local ShipGunnery = require("./ShipGunnery")
local ShipDamage = require("./ShipDamage")
local ShipWhirl = require("./ShipWhirl")

local Combat, Net, Sim, Maelstrom = ShipConfig.Combat, ShipConfig.Net, ShipConfig.Sim, ShipConfig.Whirl
local clamp, abs, sqrt, min, max = math.clamp, math.abs, math.sqrt, math.min, math.max

export type Who = any -- a Player on the server, a plain name offline
export type Ship = {
	id: number, hull: string, state: ShipSim.State, damage: ShipDamage.Damage,
	owner: Who?, helm: Who?, crew: { [Who]: boolean }, captain: ((Ship, number) -> ())?,
	input: ShipSim.Input, ready: { [string]: number }, holds: { [any]: { slow: number, till: number } },
	still: boolean, lashed: number?, base: { [string]: number }, line: { to: any, pull: () -> number, where: () -> (number?, number?), till: number }?, firedAt: number, ramAt: number, waveAt: number, left: number?, stats: { [string]: number },
	boons: { [string]: number }?, lit: number?, -- noise a burning lantern adds
	ring: number?, calledAt: number?, foamy: boolean?, wreckAt: number?, -- in a whirlpool: how far in, the last call of dark water, white water under her, the last wreck she met
	gone: number?, -- over the brim since then
	plunge: any?, -- and how she came to it (ShipWhirl.plunge)
	fit: { string }, -- fitted parts, for those who draw her
	hands: { [string]: number }, -- what the state of the crew does just now (Company.crew)
	held: boolean?, -- at anchor where she was put, until the first sail is set
	sea: any?, water: string?, -- the sea she lies in when it is not the world's own, and its name: ships in two waters, one above the other, never meet
	posts: { [string]: Who }?, -- batteries a player holds: only that player looses them
	keep: number?, -- her captain has lost the connection, but a crew sails her until then
	soakedAt: number?, scorchedAt: number?, burntBy: number?, -- green water last came over her bow; fire on the water last touched her, and whose it was
	spend: ((weapon: string) -> boolean)?, -- takes the oil for a volley out of the hold; nil: a ship without a company never runs dry
}
export type Flying = { shot: ShipGunnery.Shot, from: number }
export type World = any

local ShipWorld = {}
ShipWorld.__index = ShipWorld

local LONGEST = 5 -- seconds a bolt lives if it meets nothing

function ShipWorld.new(sea: ShipSim.Sea, wind: () -> ShipSim.Wind, emit: (name: string, ...any) -> ()): World
	return setmetatable({ sea = sea, wind = wind, emit = emit, ships = {}, shots = {}, nextId = 1, t = nil,
		whirls = nil :: any, -- optional (x, z) -> { x, z }: the middle of the whirlpool a place lies in, for its wrecks
		heat = nil :: any, -- optional (x, z) -> 0..1: how hot the sea burns at a place, for captains
		rain = 0, -- 0..1: how wet the weather keeps every deck
		casks = {}, -- the last ones that burst: { x, z, from, till }, so that a burnt ship is somebody's work
		meets = nil :: any, -- optional (shot, t0, t1, fromId) -> boolean: something that is no ship, such as a leviathan, stopped the bolt
	}, ShipWorld)
end

function ShipWorld.spawn(self: World, hullId: string, x: number, z: number, yaw: number, t: number, opts: any?): Ship
	local o = opts or {}
	local state = ShipSim.new(hullId, x, z, yaw, self.t or t)
	local sea = o.sea or self.sea
	state.y = sea.height(x, z, state.t)
	local ship: Ship = {
		id = self.nextId, hull = hullId, state = state, damage = ShipDamage.new(hullId, o.stats),
		owner = o.owner, helm = nil, crew = {}, captain = o.captain,
		input = { sail = 0, rudder = 0, brace = false }, ready = {}, holds = {},
		base = table.clone(o.stats or {}), still = false, lashed = nil, line = nil, firedAt = -1000, ramAt = -10, waveAt = -10, left = nil, stats = o.stats or {}, boons = nil, hands = {}, fit = o.fit or {}, spend = o.spend, sea = sea, water = o.water, held = o.held == true,
	}
	if o.hp or o.sl then
		ShipDamage.set(ship.damage, o.hp or 1, o.sl or 1)
	end
	self.nextId += 1
	self.ships[ship.id] = ship
	self.emit("spawned", ship)
	return ship
end

-- The captain's boons on top of the ship's own fittings: { [stat] = multiplier }, or nil for none.
function ShipWorld.setBoons(self: World, id: number, boons: { [string]: number }?)
	local ship = self.ships[id]
	if not ship then
		return
	end
	ship.boons = boons
	local stats: { [string]: number } = table.clone(ship.base)
	for stat, by in boons or {} do
		stats[stat] = (stats[stat] or 1) * by
	end
	local d, hull = ship.damage, ShipConfig.hull(ship.hull)
	local health, sails = hull.hullHealth * (stats.hullHealth or 1), hull.sailHealth * (stats.sailHealth or 1)
	-- the share of damage stays, so a boon neither heals nor hurts
	d.health, d.maxHealth = d.health / d.maxHealth * health, health
	d.sails, d.maxSails = d.sails / d.maxSails * sails, sails
	ship.stats, d.stats = stats, stats
end

-- New parts or another officer while she is afloat: a new base under the same boons.
function ShipWorld.refit(self: World, id: number, stats: { [string]: number }, fit: { string }?)
	local ship = self.ships[id]
	if ship then
		ship.base, ship.fit = table.clone(stats), fit or ship.fit
		self:setBoons(id, ship.boons)
		self.emit("refit", ship)
	end
end

-- Skills of the sea goddess that work on a ship. "gust": full sails at once. "mend": the leaks close.
function ShipWorld.skill(self: World, id: number, key: string): boolean
	local ship = self.ships[id]
	if not ship or ship.damage.sinkingAt or ship.damage.crippled then
		return false
	end
	if key == "gust" then
		ship.input.sail, ship.state.sail, ship.held = 3, 3, false
		return true
	elseif key == "mend" then
		ShipDamage.mend(ship.damage)
		return true
	end
	return false
end

function ShipWorld.remove(self: World, id: number, why: string)
	local ship = self.ships[id]
	if not ship then
		return
	end
	self:unlash(id)
	self.ships[id] = nil
	self.emit("removed", ship, why)
end

---------------------------------------------------------------------- the helm

-- who = nil frees the wheel. Only the owner's crew takes it, and a captured or sinking ship has no helm.
function ShipWorld.setHelm(self: World, id: number, who: Who?): (boolean, string?)
	local ship = self.ships[id]
	if not ship then
		return false, "gone"
	end
	if who == nil then
		ship.helm = nil
		ship.input.rudder, ship.input.brace = 0, false -- the sails stay as they are; the wheel comes back to the middle
		return true, nil
	end
	if ship.damage.sinkingAt or ship.gone then
		return false, "sinking"
	end
	if ship.helm and ship.helm ~= who then
		return false, "taken"
	end
	if ship.owner ~= who and not ship.crew[who] then
		return false, "not crew"
	end
	ship.helm = who
	return true, nil
end

local function number(v: any): boolean
	return type(v) == "number" and v == v and abs(v) < 1e6
end

-- Every sail: only under way, out of a fight, with enough hands to work it.
local function mayRun(ship: Ship): boolean
	local s, every = ship.state, ShipConfig.EverySail
	return s.sail >= every.Set and s.t - ship.damage.lastHit > every.Quiet and s.t - ship.firedAt > every.Quiet and ship.damage.mast and (ship.hands.accel or 1) >= 1
end

-- Everything a client may say about how the ship moves. Anything odd is dropped.
function ShipWorld.input(self: World, id: number, who: Who, sail: any, rudder: any, brace: any): boolean
	local ship = self.ships[id]
	if not ship or ship.helm ~= who or not number(sail) or not number(rudder) then
		return false
	end
	local set = clamp(math.round(sail), 0, ShipConfig.MostSail)
	if set > 3 and not mayRun(ship) then
		set = 3
	end
	ship.input.sail = set
	if set > 0 then
		ship.held = false -- the first sail weighs the anchor
	end
	ship.input.rudder = clamp(rudder, -1, 1)
	ship.input.brace = brace == true
	return true
end

---------------------------------------------------------------------- weapons

-- battery: a key of the hull's batteries. yaw and pitch: the aim in the ship's own space. Returns the volley or nil and why not.
function ShipWorld.fire(self: World, id: number, who: Who?, battery: any, yaw: any, pitch: any, weapon: string?): (any, string?)
	local ship = self.ships[id]
	if not ship or type(battery) ~= "string" or not number(yaw) or not number(pitch) then
		return nil, "bad request"
	end
	local b = ShipConfig.hull(ship.hull).batteries[battery]
	if not b then
		return nil, "no such battery"
	end
	local gunner = ship.posts and ship.posts[battery]
	if who and gunner and gunner ~= who then
		return nil, ship.helm == who and "held" or "not your post"
	elseif who and not gunner and ship.helm ~= who then
		return nil, "not at the wheel"
	end
	if ship.damage.sinkingAt or ship.gone or ship.lashed or ship.damage.crippled and not ship.owner then
		return nil, "out of the fight"
	end
	if ship.input.brace then
		return nil, "bracing"
	end
	local t = ship.state.t
	if t < (ship.ready[battery] or 0) - Net.FireTolerance then
		return nil, "loading"
	end
	if not ShipGunnery.allowed(ship.hull, battery, yaw, pitch) then
		return nil, "outside the arc"
	end
	local kind = weapon == "OilBolt" and (battery == "port" or battery == "starboard") and "OilBolt" or b.weapon
	local w = ShipConfig.weapon(kind)
	local spend = ship.spend
	if spend and not spend(kind) then
		return nil, "no oil"
	end
	ship.firedAt = t
	ship.input.sail = min(ship.input.sail, 3)
	ship.ready[battery] = t + w.reload * (ship.stats.reload or 1) * (ship.hands["reload_" .. battery] or ship.hands.reload or 1)
	local seed = math.floor(t * 30) % 100000 + ship.id
	local shots = ShipGunnery.volley(ship.state, battery, yaw, pitch, seed, kind)
	for _, shot in shots do
		(shot :: any).by = who
		table.insert(self.shots, { shot = shot, from = ship.id, sea = ship.sea, water = ship.water })
	end
	self.emit("fired", ship, battery, yaw, pitch, seed, kind, shots, ship.ready[battery] - t)
	return shots
end

-- Tells everyone when a ship loses her mast, is crippled or starts to sink, whatever did it: a bolt, a leak, the fire or a wave.
local function tellFate(self: World, ship: Ship, wasMast: boolean, wasCrippled: boolean, wasSinking: number?, by: number?)
	local d = ship.damage
	if wasMast and not d.mast then
		self.emit("mast", ship, d.mastSide, ship.state.t)
	end
	if d.crippled and not wasCrippled then
		self.emit("crippled", ship, by)
	end
	if d.sinkingAt and not wasSinking then
		self:setHelm(ship.id, nil)
		self:unlash(ship.id)
		self.emit("sinking", ship, by)
	end
end

local function hurt(self: World, ship: Ship, hit: ShipDamage.Hit, by: number?): number
	local d = ship.damage
	local wasMast, wasCrippled, wasSinking = d.mast, d.crippled, d.sinkingAt
	hit.brace = ship.state.brace * (ship.hands.brace or 1)
	local taken = ShipDamage.hit(d, hit, ship.state.t)
	ship.input.sail = min(ship.input.sail, 3)
	if taken > 0 then
		self.emit("struck", ship, taken / d.maxHealth)
	end
	tellFate(self, ship, wasMast, wasCrippled, wasSinking, by)
	return taken
end

local function flyShots(self: World, t0: number, t1: number)
	local shots = self.shots
	for i = #shots, 1, -1 do
		local f = shots[i]
		local p = f.shot
		local over = t1 - p.born > LONGEST
		if not over and t1 > p.born then
			local x, y, z = ShipGunnery.at(p, t1)
			for id, ship in self.ships do
				local reach = ShipConfig.hull(ship.hull).length * 0.5 + 14
				if id ~= f.from and ship.water == f.water and abs(ship.state.x - x) < reach and abs(ship.state.z - z) < reach then
					local section, sx, sy, sz, k = ShipGunnery.hitShip(p, max(t0, p.born), t1, ship.state)
					if section then
						local w = ShipConfig.weapon(p.weapon)
						local from = self.ships[f.from]
						local taken = hurt(self, ship, {
							amount = w.damage * (from and from.stats.damage or 1), side = math.sign(sx), kind = w.kind == "tether" and "harpoon" or w.burn and "fire" or "bolt",
							section = section, sail = w.sailDamage, burn = w.burn,
						}, f.from)
						self.emit("hit", ship, section, sx, sy, sz, taken, p, t0 + (t1 - t0) * k, f.from)
						if w.hold and from and not ship.damage.sinkingAt then
							self:tether(f.from, id, function()
								return 0.5
							end, function()
								local prey = self.ships[id]
								if not prey then
									return nil, nil
								end
								return prey.state.x, prey.state.z
							end, true)
						end
						over = true
						break
					end
				end
			end
			if not over and self.meets and self.meets(p, max(t0, p.born), t1, f.from) then
				over = true
			end
			if not over and y < (f.sea or self.sea).height(x, z, t1) then
				local lasts = ShipConfig.weapon(p.weapon).lasts
				if lasts and not f.water then
					if #self.casks >= Combat.Oil.Keeps then
						table.remove(self.casks, 1)
					end
					table.insert(self.casks, { x = x, z = z, from = f.from, till = t1 + lasts })
				end
				self.emit("splash", x, z, p, t1, f.from, f.water)
				over = true
			end
		end
		if over then
			shots[i] = shots[#shots]
			shots[#shots] = nil
		end
	end
end

---------------------------------------------------------------------- hull against hull

-- Ships are three circles along the keel: cheap, and right enough for a shove or a ram.
local function circles(s: ShipSim.State, hull: ShipConfig.Hull, i: number): (number, number, number)
	local fx, fz = ShipSim.forward(s.yaw)
	local along = (i - 2) * hull.length * 0.33
	return s.x + fx * along, s.z + fz * along, hull.beam * 0.52
end

local function touch(self: World, a: Ship, b: Ship)
	local ha, hb = ShipConfig.hull(a.hull), ShipConfig.hull(b.hull)
	local dx, dz = b.state.x - a.state.x, b.state.z - a.state.z
	local far = (ha.length + hb.length) * 0.5
	if dx * dx + dz * dz > far * far then
		return
	end
	local deepest, nx, nz, at = 0, 0, 0, 0
	for i = 1, 3 do
		local ax, az, ar = circles(a.state, ha, i)
		for k = 1, 3 do
			local bx, bz, br = circles(b.state, hb, k)
			local ox, oz = bx - ax, bz - az
			local d = sqrt(ox * ox + oz * oz)
			local over = ar + br - d
			if over > deepest and d > 0.01 then
				deepest, nx, nz, at = over, ox / d, oz / d, k
			end
		end
	end
	if deepest <= 0 then
		return
	end
	local ma, mb = ha.mass, hb.mass
	local share = mb / (ma + mb)
	a.state.x -= nx * deepest * share
	a.state.z -= nz * deepest * share
	b.state.x += nx * deepest * (1 - share)
	b.state.z += nz * deepest * (1 - share)
	local fax, faz = ShipSim.forward(a.state.yaw)
	local fbx, fbz = ShipSim.forward(b.state.yaw)
	local va, vb = (fax * nx + faz * nz) * a.state.u, (fbx * nx + fbz * nz) * b.state.u
	local closing = va - vb
	if closing <= 0 then
		return
	end
	-- the one that points at the other and brings the speed is the rammer
	local rammer, target, sign = a, b, 1
	if -(fbx * nx + fbz * nz) * b.state.u > va then
		rammer, target, sign = b, a, -1
	end
	local t = a.state.t
	if t - rammer.ramAt > 1.5 and closing > Combat.RamFrom and not a.lashed and not b.lashed then
		rammer.ramAt = t
		local dealt, back = ShipDamage.ram(closing, (rammer.stats.ram or 1) * (ShipConfig.hull(rammer.hull).ram or 1))
		local section = at == 1 and "stern" or at == 3 and "bow" or "waist"
		hurt(self, target, { amount = dealt, kind = "ram", section = section }, rammer.id)
		hurt(self, rammer, { amount = back, kind = "ram", section = "bow" }, target.id)
		self.emit("rammed", rammer, target, closing)
		target.state.vr += sign * clamp(closing * 0.012, 0, 0.5)
	end
	a.state.u -= (fax * nx + faz * nz) * closing * share * 0.9
	b.state.u += (fbx * nx + fbz * nz) * closing * (1 - share) * 0.9
end

---------------------------------------------------------------------- one step of the whole sea

local mods: { [string]: number } = {}

-- The harpoon's line. Slack does nothing; taut, it draws the lighter end to the heavier and drags the bow round.
local function tow(self: World, ship: Ship, dt: number)
	local line, s = ship.line :: any, ship.state
	local x, z = line.where()
	if not x or s.t > line.till or ship.damage.sinkingAt then
		self:untether(ship.id, false)
		return
	end
	local dx, dz = x - s.x, z - s.z
	local gap = sqrt(dx * dx + dz * dz)
	local over = gap - Combat.LineLength
	local apart = line.was and (gap - line.was) / dt or 0 -- studs/s they part with
	line.was = gap
	if over <= 0 then
		line.taut = false
		return
	end
	if over > Combat.LineBreak then
		self:untether(ship.id, false)
		return
	end
	local force = clamp(over / Combat.LineBreak, 0, 1) * line.pull() * Combat.LinePull * dt
	if not line.taut then -- the slack is out: it fetches up with a jerk that both of them feel
		line.taut = true
		force += clamp(apart, 0, Combat.JerkMost) * Combat.LineJerk
	end
	local prey = line.ship and self.ships[line.to] or nil
	local own = ShipConfig.hull(ship.hull).mass
	local share = prey and ShipConfig.hull(prey.hull).mass / (own + ShipConfig.hull(prey.hull).mass) or 1
	local nx, nz = dx / gap, dz / gap
	local fx, fz = ShipSim.forward(s.yaw)
	s.u += (nx * fx + nz * fz) * force * share
	s.w += (nx * -fz + nz * fx) * force * share
	s.r += (nx * -fz + nz * fx) * -0.012 * force * share
	s.vp -= force * share * Combat.LineDip -- the line runs over her bow and pulls it down
	if prey then
		local p = prey.state
		local gx, gz = ShipSim.forward(p.yaw)
		p.u -= (nx * gx + nz * gz) * force * (1 - share)
		p.w -= (nx * -gz + nz * gx) * force * (1 - share)
		p.vr += (nx * -gz + nz * gx) * force * (1 - share) * Combat.LineDip -- and heels the other towards it
	end
end

-- A great whirlpool: rings and dark water to call out, a hull that works itself loose, wrecks in the stream, and the brim.
local function inWhirl(self: World, ship: Ship, dt: number)
	local s = ship.state
	local r, foam, sx, sz = ship.sea.whirl(s.x, s.z, s.t)
	local ring, was = ShipWhirl.ring(r), ship.ring or 0
	if ring ~= was then
		ship.ring = ring
		self.emit("ring", ship, ring, was)
	end
	if ring == 0 then
		return
	end
	if ring == #Maelstrom.Rings then
		ship.gone, ship.plunge = s.t, ShipWhirl.plunge(ship.sea, s)
		self:setHelm(ship.id, nil)
		self:unlash(ship.id)
		self:untether(ship.id, false)
		self.emit("taken", ship, ShipWhirl.fate(ship.damage.health / ship.damage.maxHealth))
		return
	end
	local white = foam > 0.5
	if ship.foamy and not white and ring > 1 and s.t - (ship.calledAt or -100) > Maelstrom.CallEvery then
		ship.calledAt = s.t
		self.emit("lull", ship)
	end
	ship.foamy = white
	local fx, fz = ShipSim.forward(s.yaw)
	local hull, sails = ShipWhirl.strain(r :: number, foam, abs(fx * sz - fz * sx), s.sail, s.brace * (ship.hands.brace or 1))
	if hull > 0 or sails > 0 then
		ShipDamage.strain(ship.damage, hull * dt, sails * dt, s.t)
	end
	local w = self.whirls and self.whirls(s.x, s.z)
	local d = Maelstrom.Wrecks
	if w and s.t - (ship.wreckAt or -100) > d.Every then
		local body = ShipConfig.hull(ship.hull)
		for i = 1, d.Count do
			local x, z = ShipWhirl.wreck(w, i, s.t)
			for c = 1, 3 do
				local along = (c - 2) * body.length * 0.33
				local ox, oz = x - s.x - fx * along, z - s.z - fz * along
				local reach = d.Radius + body.beam * 0.52
				if ox * ox + oz * oz < reach * reach then
					ship.wreckAt = s.t
					local way = sqrt(s.u * s.u + s.w * s.w)
					local taken = hurt(self, ship, { amount = max(4, way - d.From0) * d.Damage, kind = "ram", side = math.sign(ox * -fz + oz * fx), section = c == 1 and "stern" or c == 3 and "bow" or nil }, nil)
					s.u *= 0.55
					self.emit("wreck", ship, taken, x, z)
					return
				end
			end
		end
	end
end

local function stepShip(self: World, ship: Ship, wind: ShipSim.Wind, dt: number)
	local s, d, sea = ship.state, ship.damage, ship.sea
	if ship.gone then
		s.t += dt -- down the wall of water: nobody steers and nothing floats
		s.u *= 1 - dt
		s.x, s.y, s.z, s.yaw, s.pitch, s.roll = ShipWhirl.falling(ship.plunge, s.t - ship.gone)
		return
	end
	if ship.captain and not d.sinkingAt and not d.crippled then
		ship.captain(ship, s.t)
	end
	ShipDamage.mods(d, mods)
	local slow = 0
	for holder, h in ship.holds do
		if h.till < s.t then
			ship.holds[holder] = nil
		else
			slow = max(slow, h.slow)
		end
	end
	local m = s.mods
	m.sails, m.drag, m.list = mods.sails, mods.drag, mods.list
	local hands = ship.hands
	m.speed, m.turn = mods.speed * (1 - slow) * (hands.speed or 1), mods.turn * (1 - slow) * (hands.turn or 1)
	m.accel, m.slope, m.load = (ship.stats.accel or 1) * (hands.accel or 1), ship.stats.slopePull or 1, hands.load or 0
	m.held = ship.held and not ship.line and not ship.lashed and not ship.damage.sinkingAt
	if ship.line then
		tow(self, ship, dt)
	end
	if d.sinkingAt then
		-- she settles by the stern, no longer steered and no longer lifted
		local k = clamp((s.t - d.sinkingAt) / Combat.SinkTime, 0, 1)
		ship.input.sail, ship.input.rudder, ship.input.brace = 0, 0, false
		ShipSim.step(s, ship.input, sea, wind, dt)
		local down = ShipWorld.sunk(ship.hull, k)
		s.y = sea.height(s.x, s.z, s.t) - down
		s.pitch += (0.32 * k - s.pitch) * dt * 0.6
		s.vy = 0
		return
	end
	if ship.lashed then
		ship.input.sail, ship.input.rudder, ship.input.brace = 0, 0, false
	end
	if ship.still then
		s.t += dt
		return
	end
	ShipSim.step(s, ship.input, sea, wind, dt)
	local wasMast, wasCrippled, wasSinking = d.mast, d.crippled, d.sinkingAt
	ShipDamage.tick(d, dt, s.t)
	if s.dig > Combat.Oil.Soaks then
		ship.soakedAt = s.t
	end
	if sea.whirl then
		inWhirl(self, ship, dt)
		if ship.gone then
			return
		end
	end

	-- a breaking wave square on the side; in the race it is the strain that counts, or the wall of water itself would pass for a wave
	if s.t - ship.waveAt > 3 and (ship.ring or 0) < 2 then
		local hull = ShipConfig.hull(ship.hull)
		local fx, fz = ShipSim.forward(s.yaw)
		local r = hull.beam
		local gx = (sea.height(s.x + r, s.z, s.t) - sea.height(s.x - r, s.z, s.t)) / (2 * r)
		local gz = (sea.height(s.x, s.z + r, s.t) - sea.height(s.x, s.z - r, s.t)) / (2 * r)
		local slope = sqrt(gx * gx + gz * gz)
		if slope > Combat.WaveFrom then
			ship.waveAt = s.t
			local bearing = abs(gx * -fz + gz * fx) / slope
			local taken = ShipDamage.wave(d, slope, bearing, s.brace * (hands.brace or 1), s.t)
			if taken > 0 then
				self.emit("wave", ship, taken, bearing)
				self.emit("struck", ship, taken / d.maxHealth)
			end
		end
	end
	tellFate(self, ship, wasMast, wasCrippled, wasSinking, d.burning > 0 and ship.burntBy or nil)
end

-- studs a sinking hull has gone down, by the share of the sinking that is over: slow, then quick
function ShipWorld.sunk(hullId: string, k: number): number
	local hull = ShipConfig.hull(hullId)
	return (hull.deck + hull.length * 0.75) * k * k
end

-- Brings the world up to `now` in fixed steps. Returns the number of steps done.
function ShipWorld.step(self: World, now: number): number
	local dt = Sim.Step
	if not self.t then
		self.t = math.floor(now / dt) * dt
		for _, ship in self.ships do
			ship.state.t = self.t
		end
	end
	local steps = min(math.floor((now - self.t) / dt), Sim.MaxSteps * 5)
	for _ = 1, steps do
		local wind = self.wind()
		for id, ship in self.ships do
			if self.guard then -- a fault in one ship holds up that one only
				self.guard:run("ship " .. id, stepShip, self, ship, wind, dt)
			else
				stepShip(self, ship, wind, dt)
			end
		end
		if self.guard then
			self.guard:run("bolts", flyShots, self, self.t, self.t + dt)
		else
			flyShots(self, self.t, self.t + dt)
		end
		for id, a in self.ships do
			for id2, b in self.ships do
				if id2 > id and a.water == b.water and not a.damage.sinkingAt and not b.damage.sinkingAt and not a.gone and not b.gone then
					touch(self, a, b)
				end
			end
		end
		self.t += dt
		for id, ship in self.ships do
			local d = ship.damage
			if ship.gone and self.t - ship.gone > Maelstrom.Swallow then
				self:remove(id, "swallowed")
			elseif d.sinkingAt and self.t - d.sinkingAt > Combat.SinkTime then
				self:remove(id, "sunk")
			elseif ship.left and self.t - max(ship.left, d.lastHit) > Combat.CombatHold and (if ship.keep then self.t > ship.keep else not ship.helm) then
				self:remove(id, "harbour")
			end
		end
	end
	if now - self.t > 1 then -- the server stood still: do not try to catch up
		self.t = math.floor(now / dt) * dt
		for _, ship in self.ships do
			ship.state.t = self.t
		end
	end
	return steps
end

---------------------------------------------------------------------- for the sea and the leviathans

-- water: the name of a sea below; nil: the sea under the sky
function ShipWorld.near(self: World, x: number, z: number, radius: number, water: string?): { any }
	local list = {}
	for id, ship in self.ships do
		local s = ship.state
		local dx, dz = s.x - x, s.z - z
		if ship.water == water and dx * dx + dz * dz <= radius * radius then
			local hull = ShipConfig.hull(ship.hull)
			table.insert(list, {
				id = id, hull = ship.hull, x = s.x, z = s.z, yaw = s.yaw, speed = s.u, length = hull.length, beam = hull.beam,
				crew = ship.crew, owner = ship.owner, helm = ship.helm,
				lit = ship.lit,
				noise = clamp(((ship.lit or 0) + 0.15 + 0.25 * s.sail + (s.t - ship.damage.lastHit < 10 and 0.3 or 0)) * (ship.stats.noise or 1), 0, 1),
			})
		end
	end
	return list
end

-- A beast, a wave or a rock strikes a ship at a world place.
function ShipWorld.strike(self: World, id: number, hit: { amount: number, kind: string, sail: number?, x: number?, y: number?, z: number? }): any
	local ship = self.ships[id]
	if not ship then
		return nil
	end
	local section, side = "waist", nil :: number?
	if hit.x and hit.z then
		local px, _, pz = ShipSim.toShip(ship.state, hit.x, hit.y or ship.state.y, hit.z)
		side = math.sign(px)
		for _, box in ShipConfig.hull(ship.hull).sections do
			if pz >= box.min.z and pz <= box.max.z then
				section = box.id
			end
		end
	end
	local taken = hurt(self, ship, { amount = hit.amount, kind = hit.kind, sail = hit.sail, section = section, side = side }, nil)
	return { section = section, taken = taken, crippled = ship.damage.crippled, sunk = ship.damage.sinkingAt ~= nil }
end

-- The sea burns round her. share: how much of her lies in the fire; x, z: where it is hottest on her. Call it every Combat.Oil.Every seconds.
function ShipWorld.scorch(self: World, id: number, share: number, x: number, z: number): number
	local ship = self.ships[id]
	if not ship or ship.gone or ship.damage.sinkingAt or not (share > 0) then
		return 0
	end
	local O, d, t = Combat.Oil, ship.damage, ship.state.t
	share = min(share, 1)
	local wet = clamp(max(self.rain, 1 - (t - (ship.soakedAt or -1000)) / O.Dries), 0, 1)
	local dry = 1 - O.Wet * wet
	local owner, near = nil :: number?, O.Blame * O.Blame
	for _, c in self.casks do
		local gap = (c.x - x) ^ 2 + (c.z - z) ^ 2
		if c.till > t and gap < near then
			owner, near = c.from, gap
		end
	end
	if owner == id then
		owner = nil
	end
	local px = ShipSim.toShip(ship.state, x, ship.state.y, z)
	local burns = min(O.Burns[1] + (O.Burns[2] - O.Burns[1]) * share, d.maxHealth * O.Most) * dry * (1 - O.Brace * ship.state.brace)
	if t - (ship.scorchedAt or -1000) > O.Quiet then
		self.emit("scorched", ship, x, z)
	end
	ship.scorchedAt, ship.burntBy = t, owner
	return hurt(self, ship, {
		amount = d.maxHealth * O.Hull * O.Every * share * dry, sail = d.maxSails * O.Sails * O.Every * share * dry,
		kind = "fire", burn = burns, side = math.sign(px),
	}, owner)
end

-- A knock in studs/s for a ship of mass 10; lighter ships fly further.
function ShipWorld.push(self: World, id: number, ix: number, iy: number, iz: number, x: number?, z: number?)
	local ship = self.ships[id]
	if not ship then
		return
	end
	local s = ship.state
	local k = min(10 / ShipConfig.hull(ship.hull).mass, 4)
	local fx, fz = ShipSim.forward(s.yaw)
	s.u += (ix * fx + iz * fz) * k
	s.w += (ix * -fz + iz * fx) * k
	s.vy += iy * k
	if x and z then
		local ox, oz = x - s.x, z - s.z
		s.r += clamp((oz * ix - ox * iz) * k * 0.0004, -0.6, 0.6)
	end
	local lean = max(k, math.sqrt(k)) -- a leviathan strikes a great hull high on her side: she leans more than she is shoved
	s.vr += clamp((ix * -fz + iz * fx) * lean * -Combat.PushRoll, -Combat.PushRollMost, Combat.PushRollMost)
	s.vp += clamp((ix * fx + iz * fz) * k * Combat.PushRoll * 0.25, -0.35, 0.35) -- struck on the bow or the stern she nods instead
end

function ShipWorld.hold(self: World, id: number, holder: any, slow: number, seconds: number)
	local ship = self.ships[id]
	if ship then
		ship.holds[holder] = { slow = clamp(slow, 0, 1), till = ship.state.t + seconds }
	end
end

function ShipWorld.release(self: World, id: number, holder: any)
	local ship = self.ships[id]
	if ship then
		ship.holds[holder] = nil
	end
end

-- A line from the keel harpoon. pull() says how hard the other end fights, 0..1; where() gives its place, or nil when it is gone.
function ShipWorld.tether(self: World, id: number, target: any, pull: () -> number, where: () -> (number?, number?), isShip: boolean?)
	local ship = self.ships[id]
	if ship then
		ship.line = { to = target, pull = pull, where = where, ship = isShip == true, taut = false, was = nil, till = ship.state.t + (ShipConfig.weapon("KeelHarpoon").hold or 0) }
		self.emit("tethered", ship, target)
	end
end

-- cut: the crew took an axe to it; otherwise it ran out or broke
function ShipWorld.untether(self: World, id: number, cut: boolean)
	local ship = self.ships[id]
	if ship and ship.line then
		local target = ship.line.to
		ship.line = nil
		self.emit("untethered", ship, target, cut)
	end
end

---------------------------------------------------------------------- boarding

-- Lines over the rail. The target must be crippled, close, and at nearly the same speed.
function ShipWorld.lash(self: World, id: number, targetId: number, who: Who): (boolean, string?)
	local a, b = self.ships[id], self.ships[targetId]
	if not a or not b or a == b or a.water ~= b.water then
		return false, "gone"
	end
	if a.helm ~= who then
		return false, "not at the wheel"
	end
	if a.lashed or b.lashed or a.damage.sinkingAt or b.damage.sinkingAt then
		return false, "busy"
	end
	if not b.damage.crippled then
		return false, "still fighting"
	end
	local sa, sb = a.state, b.state
	-- from hull to hull: the target's middle in our space, less both half beams; alongside, not bow to bow
	local px, _, pz = ShipSim.toShip(sa, sb.x, sa.y, sb.z)
	local ha, hb = ShipConfig.hull(a.hull), ShipConfig.hull(b.hull)
	if abs(px) - (ha.beam + hb.beam) * 0.5 > Combat.BoardRange * (a.stats.board or 1) * (b.stats.boarded or 1) or abs(pz) > (ha.length + hb.length) * 0.35 then
		return false, "too far"
	end
	if abs(sa.u - sb.u) > Combat.BoardSpeed then
		return false, "too fast"
	end
	a.lashed, b.lashed = targetId, id
	self.emit("lashed", a, b)
	return true, nil
end

function ShipWorld.unlash(self: World, id: number)
	local a = self.ships[id]
	local other = a and a.lashed and self.ships[a.lashed]
	if a and a.lashed then
		a.lashed, a.still = nil, false
		if other then
			other.lashed, other.still = nil, false
		end
		self.emit("unlashed", a, other)
	end
end

-- Gives back a share of the hull and the sails; with enough of both the mast is stepped again.
function ShipWorld.repair(self: World, id: number, share: number)
	local ship = self.ships[id]
	if ship then
		ShipDamage.repair(ship.damage, share)
		self.emit("mended", ship)
	end
end

-- One step of repairs at sea (Company.mendCost says what it takes).
function ShipWorld.patch(self: World, id: number, hull: number, sails: number, mast: boolean)
	local ship = self.ships[id]
	if ship then
		ShipDamage.patch(ship.damage, hull, sails, mast)
		if hull > 0 then
			ship.planks = math.min(7, (ship.planks or 0) + 1) -- seen on her side until a yard takes her
		end
		self.emit("mended", ship, hull > 0 or sails > 0)
	end
end

-- After the fight on deck is won. choice: "salvage" (her hold, and she sinks), "mend" (her timbers for ours, and she sinks), "spare" (lose nothing, gain a name).
function ShipWorld.claim(self: World, id: number, who: Who, choice: string): (boolean, string?)
	local a = self.ships[id]
	local b = a and a.lashed and self.ships[a.lashed]
	if not a or not b or a.helm ~= who and a.owner ~= who then
		return false, "nothing to claim"
	end
	if choice ~= "salvage" and choice ~= "mend" and choice ~= "spare" then
		return false, "bad request"
	end
	self:unlash(id)
	if choice == "mend" then
		self:repair(id, 0.4)
	elseif choice == "spare" then
		self:repair(b.id, 0.15)
	end
	self.emit("claimed", a, b, choice)
	if choice ~= "spare" then
		b.damage.health = 0
		b.damage.sinkingAt = b.state.t
		self.emit("sinking", b, id)
	end
	return true, nil
end

---------------------------------------------------------------------- people coming and going

-- The owner's machine is gone. The ship stays CombatHold seconds after its last blow, so nobody saves a ship by pulling the plug.
function ShipWorld.ownerLeft(self: World, who: Who)
	for _, ship in self.ships do
		ship.crew[who] = nil
		if ship.helm == who then
			self:setHelm(ship.id, nil)
		end
		if ship.owner == who then
			ship.left = ship.state.t - Combat.CombatHold -- out of a fight she goes home at once
		end
	end
end

function ShipWorld.ownerBack(self: World, who: Who, same: (Who?) -> boolean): Ship?
	for _, ship in self.ships do
		if ship.left and same(ship.owner) then
			ship.left, ship.owner = nil, who
			return ship
		end
	end
	return nil
end

return ShipWorld
