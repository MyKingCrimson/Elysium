--!strict
-- Purpose: the server's list of burning patches: takes a spill, feeds, merges, keeps every limit, forgets what has burnt out. No engine calls, so it is tested offline.
-- Dependencies: OilConfig, OilField.
-- Public: new(whirlAt, changed) -> store; store:spill(x, z, casks, owner, hx, hz, t, water?) -> id?, why; store:heat(x, z, t, water?), store:hull(points, t, water?) -> share, x, z; store:sweep(t), store.list, store.count.

local Config = require(script and script.Parent:WaitForChild("OilConfig") or "./OilConfig") :: any
local OilField = require(script and script.Parent:WaitForChild("OilField") or "./OilField") :: any
local LIMITS, PATCH = Config.Limits, Config.Patch

type Patch = any
type WhirlAt = (x: number, z: number, water: number) -> any

local OilStore = {}
OilStore.__index = OilStore

-- changed(id, patch?) is called for every patch that is new, fed, or gone (nil).
function OilStore.new(whirlAt: WhirlAt, changed: (number, Patch?) -> ()): any
	return setmetatable({ list = {} :: { [number]: Patch }, count = 0, nextId = 0, last = {} :: { [number]: number }, whirlAt = whirlAt, changed = changed, cache = {} :: { [number]: any } }, OilStore)
end

local function finite(n: any): boolean
	return type(n) == "number" and n == n and math.abs(n) <= LIMITS.Half
end

function OilStore.whirl(self: any, p: Patch): any
	return self.whirlAt(p.x, p.z, p.water)
end

-- The pools as they lie at t; worked out once per moment, however many ask.
function OilStore.pools(self: any, p: Patch, t: number): any
	local c = self.cache[p.id]
	if not c then
		c = { at = -1, n = 0, pools = {}, x = p.x, z = p.z, far = 0 }
		self.cache[p.id] = c
	end
	if c.at ~= t then
		c.at, c.n = t, OilField.pools(p, t, self:whirl(p), c.pools)
		local x, z = 0, 0
		for i = 0, c.n - 1 do
			x, z = x + c.pools[i * 4 + 1], z + c.pools[i * 4 + 2]
		end
		if c.n > 0 then
			x, z = x / c.n, z / c.n
		end
		local far = 0
		for i = 0, c.n - 1 do
			local dx, dz = c.pools[i * 4 + 1] - x, c.pools[i * 4 + 2] - z
			far = math.max(far, math.sqrt(dx * dx + dz * dz) + c.pools[i * 4 + 3])
		end
		c.x, c.z, c.far = x, z, far * Config.Sheet.Reach
	end
	return c
end

local function drop(self: any, id: number)
	if self.list[id] then
		self.list[id], self.cache[id] = nil, nil
		self.count -= 1
		self.changed(id, nil)
	end
end

local function feed(self: any, p: Patch, casks: number, t: number)
	OilField.feed(p, casks, t)
	local c = self.cache[p.id]
	if c then
		c.at = -1
	end
	self.changed(p.id, p)
end

-- Two patches become one: the one with more oil keeps its place and gets the other's oil. Nothing is put out early.
local function join(self: any, a: Patch, b: Patch, t: number)
	if OilField.left(b, t) > OilField.left(a, t) then
		a, b = b, a
	end
	feed(self, a, math.max(OilField.left(b, t), 0) / PATCH.Burn, t)
	drop(self, b.id)
end

-- Makes room among the patches that pass the test: the two that lie nearest to each other become one.
local function closeUp(self: any, t: number, test: (Patch) -> boolean)
	local some = {}
	for _, p in self.list do
		if test(p) then
			table.insert(some, p)
		end
	end
	local best, a, b = math.huge, nil, nil
	for i, p in some do
		local cp = self:pools(p, t)
		for j = i + 1, #some do
			local cq = self:pools(some[j], t)
			if p.water ~= some[j].water then
				continue
			end
			local d = (cp.x - cq.x) ^ 2 + (cp.z - cq.z) ^ 2
			if OilField.left(p, t) + OilField.left(some[j], t) > PATCH.MostBurn then
				d += LIMITS.Half ^ 2 -- together they would hold more than one patch may: only when no other pair is left
			end
			if d < best then
				best, a, b = d, p, some[j]
			end
		end
	end
	if a and b then
		join(self, a, b, t)
	end
end

function OilStore.sweep(self: any, t: number)
	for id, p in self.list do
		-- callers round their time down: a patch born after t has no pools yet, but it is not gone
		if OilField.left(p, t) <= 0 or (t >= p.born and self:pools(p, t).n == 0) then
			drop(self, id)
		end
	end
	for owner, at in self.last do
		if t - at > LIMITS.Every then
			self.last[owner] = nil
		end
	end
end

function OilStore.spill(self: any, x: number, z: number, casks: number, owner: number, hx: number, hz: number, t: number, water: number?): (number?, string?)
	local on = water or 1
	if not (finite(x) and finite(z) and finite(casks) and finite(hx) and finite(hz)) or casks <= 0 then
		return nil, "bad place or amount"
	end
	casks = math.min(casks, LIMITS.Amount)
	if owner ~= 0 then
		if self.last[owner] and t - self.last[owner] < LIMITS.Every then
			return nil, "too soon"
		end
		self.last[owner] = t
	end
	self:sweep(t)
	for _, p in self.list do
		local c = self:pools(p, t)
		if p.water == on and (c.x - x) ^ 2 + (c.z - z) ^ 2 < LIMITS.Merge ^ 2 then
			feed(self, p, casks, t)
			return p.id
		end
	end
	local mine, near = 0, 0
	for _, p in self.list do
		local c = self:pools(p, t)
		if owner ~= 0 and p.owner == owner then
			mine += 1
		end
		if p.water == on and (c.x - x) ^ 2 + (c.z - z) ^ 2 < LIMITS.NearReach ^ 2 then
			near += 1
		end
	end
	if mine >= LIMITS.Ship then
		closeUp(self, t, function(p)
			return p.owner == owner
		end)
	elseif near >= LIMITS.Near then
		closeUp(self, t, function(p)
			local c = self:pools(p, t)
			return p.water == on and (c.x - x) ^ 2 + (c.z - z) ^ 2 < LIMITS.NearReach ^ 2
		end)
	elseif self.count >= LIMITS.World then
		closeUp(self, t, function()
			return true
		end)
	end
	local m = math.sqrt(hx * hx + hz * hz)
	if m > 0.01 then
		hx, hz = hx / m, hz / m
	else
		hx, hz = 0, 0
	end
	self.nextId += 1
	local p = OilField.new(self.nextId, owner, x, z, hx, hz, casks, t, on)
	self.list[p.id] = p
	self.count += 1
	self.changed(p.id, p)
	return p.id
end

-- 0 to 1: how hard it burns at a place.
function OilStore.heat(self: any, x: number, z: number, t: number, water: number?): number
	local most, on = 0, water or 1
	for _, p in self.list do
		if p.water ~= on then
			continue
		end
		local c = self:pools(p, t)
		if (c.x - x) ^ 2 + (c.z - z) ^ 2 < c.far * c.far then
			most = math.max(most, OilField.heat(p, x, z, t, self:whirl(p)))
		end
	end
	return most
end

-- How much of a hull stands in fire: points = x1, z1, x2, z2, ... Returns the mean heat and the place where it burns most.
function OilStore.hull(self: any, points: { number }, t: number, water: number?): (number, number, number)
	local sum, most, mx, mz = 0, 0, points[1], points[2]
	for i = 1, #points, 2 do
		local h = self:heat(points[i], points[i + 1], t, water)
		sum += h
		if h > most then
			most, mx, mz = h, points[i], points[i + 1]
		end
	end
	return sum / (#points / 2), mx, mz
end

return OilStore
