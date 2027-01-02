--!strict
-- Purpose: the ropes of a ship her hands work with: the halyards they haul, the deck rope a whole line of them pulls on, the coils behind them, and the plank hung over the side while they mend her.
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, SailorData, SailorPose), ElysiumTheme. Client only; part of ShipCrew, every function takes the crew; all of it hangs on crew.body (ShipBody). fine: the smallest change worth a write, in studs.
-- Public: ShipRopes.halyards(crew, now, fine), .beat(crew, now, dt), .fall(crew, fine), .rig(crew, stage), .strike(crew), .destroy(crew), .setQuality(level), .Fall, .Phase.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local SailorData = require(Ships:WaitForChild("SailorData")) :: any
local SailorPose = require(Ships:WaitForChild("SailorPose")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

local CFG = {
	Rope = Vector3.new(0.13, 0.13, 1), -- the ropes of the plank over the side
	RopeUp = 8.2, -- studs from the plank to the rail
	Halyard = { Thick = 0.16, Aloft = 0.62, Grip = 4.2, Low = 2.6 }, -- the rope a hauler pulls on, how far up the mast it leads, at what height the fists hold it, and below what height it hangs loose
	Slack = { Sag = 0.17, Pieces = { [0] = 8, 12, 18, 20 }, Tail = 9, Hum = 0.07 }, -- a rope nobody pulls on: how deep it hangs (share of the way between two fists), pieces along the deck by quality, pieces from the last fist to the planks, how far it quivers when it snaps tight
	Coil = { Rings = { [0] = 1, 2, 4, 5 }, Sides = 8, Wide = 0.95, Turn = 1.7, Stow = 14 }, -- where the rope goes: rings by quality, pieces of each, studs, rope to a ring, seconds after which somebody clears it away
	Order = 4, Trim = 2, Every = 47, -- rounds they haul when the captain wants another sail, rounds now and then to keep her trimmed, seconds between those
	Sail = 0.12, -- so much more or less sail is an order
	Seen = { [0] = 70, 110, 140, 170 }, -- studs from the nearest hand within which coils, whippings and loose ends are there at all: thinner than a dot of the picture beyond that
	Marks = 4, Mark = Vector3.new(0.24, 0.24, 0.5), -- dark whippings on it: they are what shows that it runs
}

local ShipRopes = {}
-- the deck rope a line of hands hauls on: studs above the planks, how far it comes each time, how far up the mast it leads, where it lies down behind the last, how far it gives when one hangs from it
ShipRopes.Fall = { High = 2.95, Travel = 1.1, Up = 0.75, Coil = 3.2, Dip = 0.4 }
ShipRopes.Phase = 0.37 -- no two hands move alike
local PHASE = ShipRopes.Phase
local quality = 2

local function still(p: BasePart)
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
end

-- The plank they stand on to nail boards over a hole, two ropes at each end and a lantern on one of them.
function ShipRopes.rig(self: any, stage: any)
	if not self.rigged then
		self.rigged = true
		local function add(size: Vector3, color: Color3, material: Enum.Material)
			local p = Instance.new("Part")
			p.Name, p.Size, p.Color, p.Material = "Stage", size, color, material
			still(p)
			self.body:add(p, CFrame.new(stage.x, stage.y, stage.z), true)
			p.Parent = self.folder
			table.insert(self.rig, p)
		end
		add(Vector3.new(2.7, 0.35, stage.length), Color3.fromHex(ShipConfig.NewWood), Enum.Material.Wood)
		for _ = 1, 4 do
			add(CFG.Rope, Theme.Color.InkFaint, Enum.Material.Fabric)
		end
		add(Vector3.new(0.7, 1, 0.7), Theme.Color.Alarm, Enum.Material.Neon)
		if quality >= 2 then
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromHex(ShipConfig.LampCast), 22, 1.2, false
			light.Parent = self.rig[6]
		end
	end
	local at = CFrame.new(stage.x, stage.y, stage.z)
	self.body:put(self.rig[1], at * CFrame.new(0, -0.18, 0))
	for i = 0, 3 do
		local out, z = (i % 2 == 0 and 0.8 or -0.8) * stage.side, (i < 2 and -1 or 1) * (stage.length / 2 - 0.7)
		local a, b = at * Vector3.new(out, 0, z), at * Vector3.new(-stage.side * 1.7, CFG.RopeUp, z)
		local p = self.rig[2 + i]
		if self.body:put(p, CFrame.lookAt((a + b) / 2, b)) then
			p.Size = Vector3.new(CFG.Rope.X, CFG.Rope.Y, (b - a).Magnitude)
		end
	end
	self.body:put(self.rig[6], at * CFrame.new(stage.side * 0.4, 3.6, 0.7 - stage.length / 2))
end

-- A piece of rope from a on towards b. Its length is made once, so it may reach a little past b.
local function strand(a: Vector3, b: Vector3, long: number): CFrame
	local way = (b - a).Unit
	return CFrame.lookAt(a + way * (long / 2), a + way * long)
end

-- u from 0 to 1 along a loose end that leaves the fist at a, hangs, and lies down at b.
local function loose(a: Vector3, b: Vector3, u: number): Vector3
	local mid = Vector3.new(a.X + (b.X - a.X) * 0.35, b.Y, a.Z + (b.Z - a.Z) * 0.35)
	return a:Lerp(mid, u):Lerp(mid:Lerp(b, u), u)
end

-- Ring `n` of a coil round `middle`: no ring lies quite on the one below.
local function ring(middle: Vector3, n: number, side: number): Vector3
	local C = CFG.Coil
	local a, wide = side / C.Sides * 2 * math.pi + n * 0.4, C.Wide * (1 - 0.07 * (n * 1.7 % 3))
	return middle + Vector3.new(wide * math.cos(a) + 0.09 * math.sin(n * 2.3), (n - 0.5) * CFG.Halyard.Thick * 0.85, wide * math.sin(a) + 0.09 * math.cos(n * 3.1))
end

-- Are the thin things on these ropes to be seen from here? With some room at the edge, so that nothing flickers.
function ShipRopes.fine(self: any): boolean
	self.thin = self.nearest < CFG.Seen[quality] * (self.thin and 1.12 or 1)
	return self.thin
end

-- big: how many at the front of the list stay when the thin ones are put away
local function show(self: any, parts: { BasePart }, big: number, thin: boolean)
	for n, p in parts do
		local home = if thin or n <= big then self.folder else nil
		if p.Parent ~= home then
			p.Parent = home
		end
	end
end

local function cord(name: string, long: number, color: Color3, parent: { BasePart }): BasePart
	local p = Instance.new("Part")
	p.Name, p.Color, p.Material, p.Size = name, color, Enum.Material.Fabric, Vector3.new(CFG.Halyard.Thick, CFG.Halyard.Thick, long)
	still(p)
	table.insert(parent, p)
	return p
end

local function coil(name: string, rings: number, parent: { BasePart })
	for _ = 1, rings * CFG.Coil.Sides do
		cord(name, 2 * CFG.Coil.Wide * math.sin(math.pi / CFG.Coil.Sides) * 1.12, Theme.Color.InkFaint, parent)
	end
end

-- One rope for everybody who hauls, from the mast to their fists, and loose from there to a coil on the planks. It is part of the ship: only what runs or swings is moved.
local LOOSE = 4 -- pieces of the loose end
function ShipRopes.halyards(self: any, now: number, fine: number)
	local thin = ShipRopes.fine(self)
	local mast = ShipConfig.hull(self.hull).mast
	local body = self.body
	for i, at in self.places do
		local line = self.lines[i]
		if at.job ~= "haul" then
			continue
		elseif i > self.hands or self.away[i] and not self.holds[at.post] or self.brace then
			if line then
				for _, p in line.all do
					p.Parent = nil
				end
			end
			continue
		elseif not line then
			local x, z = SailorPose.rope(at.who)
			local grip = CFrame.new(at.x, at.y, at.z) * CFrame.Angles(0, at.yaw, 0) * Vector3.new(x, CFG.Halyard.Grip * SailorData[at.who].h, z)
			local top = Vector3.new(mast.x and mast.x * 0.98 or at.x, mast.foot + (mast.top - mast.foot) * CFG.Halyard.Aloft, mast.z)
			local way = (top - grip).Unit
			local foot = grip - way * ((grip.Y - at.y - CFG.Halyard.Low * SailorData[at.who].h) / way.Y) -- straight through the fists to just below the lower one
			local all, aside = {}, CFrame.Angles(0, at.yaw, 0) * Vector3.new(1.5, 0, -0.5)
			local part = cord("Halyard", (top - foot).Magnitude, Theme.Color.InkFaint, all)
			line = { part = part, at = CFrame.lookAt((foot + top) / 2, top), foot = CFrame.lookAt(foot, top), marks = {}, all = all, who = at.who, tail = {}, ring = {}, from = foot, middle = Vector3.new(foot.X, at.y, foot.Z) + aside }
			for _ = 1, CFG.Marks do
				local m = cord("Whipping", CFG.Mark.Z, Theme.Color.Ink, all)
				m.Size = CFG.Mark
				table.insert(line.marks, m)
			end
			line.lies = ring(line.middle, 1, CFG.Coil.Sides / 2)
			for n = 1, LOOSE do
				table.insert(line.tail, cord("Halyard", (loose(foot, line.lies, n / LOOSE) - loose(foot, line.lies, (n - 1) / LOOSE)).Magnitude * 1.06, Theme.Color.InkFaint, all))
			end
			coil("Halyard", 1, line.ring)
			for n, p in line.ring do
				table.insert(all, p)
				body:add(p, strand(ring(line.middle, 1, n), ring(line.middle, 1, n + 1), p.Size.Z))
			end
			body:add(part, line.at)
			for _, list in { line.marks, line.tail } do
				for _, p in list do
					body:add(p, line.foot, true)
				end
			end
			self.lines[i] = line
		end
		if line.part.Parent ~= self.folder or line.thin ~= thin then
			line.thin = thin
			show(self, line.all, 1, thin)
		end
		if not thin then
			continue
		end
		-- every pull brings rope down: the whippings come from aloft and vanish in the coil
		local apart = 3.2
		local ran = SailorPose.run(now, i * PHASE) * SailorData[line.who].h
		for n, m in line.marks do
			body:put(m, line.foot * CFrame.new(0, 0, -(((n * apart - ran) % (CFG.Marks * apart)))), fine)
		end
		local swing = Vector3.new(0.16 * math.sin(now * 2.7), 0, 0.16 * math.cos(now * 2.1))
		for n, p in line.tail do
			local a, b = (n - 1) / LOOSE, n / LOOSE
			body:put(p, strand(loose(line.from, line.lies, a) + swing * (4 * a * (1 - a)), loose(line.from, line.lies, b) + swing * (4 * b * (1 - b)), p.Size.Z), fine)
		end
	end
end

-- When the line of hands pulls: at once when the captain wants another sail, and now and then to trim. A wave over the bow stops them.
function ShipRopes.beat(self: any, now: number, dt: number)
	if not self.set then
		self.set = self.sail
	elseif math.abs(self.sail - self.set) > CFG.Sail then
		self.set = self.sail
		if self.order and now < self.order + self.rounds * SailorPose.Round then
			self.rounds = math.max(self.rounds, math.ceil((now - self.order) / SailorPose.Round) + 1) -- still coming: one more
		else
			self.order, self.rounds = now + 0.25, CFG.Order
		end
	end
	local turn = now % CFG.Every
	if not self.order and self.sail > 0 and turn < 0.5 then
		self.order, self.rounds = now - turn + 0.5, CFG.Trim
	end
	if self.order and (now > self.order + self.rounds * SailorPose.Round or self.looms > 0.55 or self.brace or self.peril > 0) then
		self.order = nil
	end
	local since = self.order and now - self.order or -1
	local to = since >= -0.25 and self.order and 1 or 0
	self.pull += math.clamp(to - self.pull, -dt / 0.35, dt / 0.25)
	self.beatAt = self.order and math.max(since, 0) or 0
	local come = self.order and since > 0 and math.floor(since / SailorPose.Round) + SailorPose.come(since) or 0
	if come > 0 then
		local more = math.max(come - (self.come or 0), 0) * ShipRopes.Fall.Travel
		self.ran += more
		self.coil = math.min(self.coil + more / CFG.Coil.Turn, CFG.Coil.Rings[quality] + 0.99)
		self.hauled = now
	elseif now - self.hauled > CFG.Coil.Stow then
		self.coil = math.max(self.coil - dt * 0.8, 0)
	end
	self.come = come
end

-- How far the rope hangs below the fists at z: tight between them while they pull, in a bow when nobody does. held = every place where a fist has it, { z, how far it is pulled down there }.
local function sag(held: { { number } }, z: number, tight: number, hum: number): number
	for i = 2, #held do
		local a, b = held[i - 1], held[i]
		if (z - a[1]) * (z - b[1]) <= 0 then
			local gap = math.max(math.abs(b[1] - a[1]), 0.01)
			local u = math.abs(z - a[1]) / gap
			return a[2] + (b[2] - a[2]) * u + 4 * u * (1 - u) * (CFG.Slack.Sag * gap * (1 - tight) + hum * math.min(gap / 3, 1))
		end
	end
	return held[#held][2]
end

-- The rope they pull: down the mast, round a block, along the deck through every fist, and in a loose bow to the coil behind the last.
function ShipRopes.fall(self: any, fine: number)
	local first, last = self.places[self.gang[1] or 0], nil :: any
	for _, i in self.gang do
		if i <= self.hands then
			last = self.places[i]
		end
	end
	local rope = self.fall
	if not last then
		if rope then
			for _, p in rope.parts do
				p.Parent = nil
			end
		end
		return
	end
	local F, S, C, mast = ShipRopes.Fall, CFG.Slack, CFG.Coil, ShipConfig.hull(self.hull).mast
	local aft = first.z > mast.z and 1 or -1
	local block = Vector3.new(first.rope, first.y + F.High, mast.z + aft * 1.2)
	if rope and rope.rings ~= C.Rings[quality] then
		for _, p in rope.parts do
			self.body:drop(p)
			p:Destroy()
		end
		rope = nil
	end
	if not rope then
		local top = Vector3.new(mast.x or 0, mast.foot + (mast.top - mast.foot) * F.Up, mast.z)
		rope = { parts = {}, aloft = CFrame.lookAt((top + block) / 2, block), along = S.Pieces[quality], rings = C.Rings[quality], middle = Vector3.new(last.rope + 0.5, last.y, last.z + aft * F.Coil) }
		local ink = Theme.Color.InkFaint
		cord("Fall", (block - top).Magnitude + 0.1, ink, rope.parts)
		for _ = 1, rope.along do
			cord("Fall", (math.abs(last.z - block.Z) + 0.2) / rope.along * 1.08, ink, rope.parts)
		end
		for _ = 1, S.Tail do
			cord("Fall", 3.6 / S.Tail, ink, rope.parts)
		end
		coil("Fall", rope.rings, rope.parts)
		for _ = 1, CFG.Marks do
			cord("Whipping", CFG.Mark.Z, Theme.Color.Ink, rope.parts).Size = CFG.Mark
		end
		for k, p in rope.parts do
			self.body:add(p, rope.aloft, k > 1)
		end
		self.fall = rope
	end
	-- where the fists are
	local held, tight, watch = { { block.Z, 0 } }, 0, self.watch
	for n, i in self.gang do
		if i > self.hands then
			break
		end
		local at, hand = self.places[i], watch.hands[i]
		local w = SailorData[at.who].w
		local far, near, pulls = SailorPose.hauling(self.beatAt, F.Travel / w, self.pull)
		far, near, tight = far + (SailorPose.Wait - far) * hand.duck, near + (SailorPose.Wait - near) * hand.duck, math.max(pulls, n == 2 and watch.slip * 0.8 or 0)
		local down = n == 2 and F.Dip * watch.slip or 0
		table.insert(held, { at.z - aft * far * w, down })
		table.insert(held, { at.z - aft * near * w, down })
	end
	local since = self.beatAt % SailorPose.Round - 0.42
	local hum = since > 0 and self.pull > 0 and S.Hum * self.pull * math.sin(since * 70) * math.exp(-since * 7) or 0
	local finish = held[#held][1]
	local function on(u: number): Vector3
		local z = block.Z + (finish - block.Z) * u
		return Vector3.new(block.X, block.Y - sag(held, z, tight, hum), z)
	end
	local parts, body = rope.parts, self.body
	local n, a = 1, on(0)
	for k = 1, rope.along do
		n += 1
		local b = on(k / rope.along)
		body:put(parts[n], strand(a, b, parts[n].Size.Z), fine)
		a = b
	end
	local thin = self.thin == true
	if not thin and rope.thin == false and parts[1].Parent == self.folder then
		return
	end
	local lies = ring(rope.middle, math.floor(self.coil) + 1, C.Sides * 0.6)
	local from = a
	for k = 1, S.Tail do
		n += 1
		local b = loose(from, lies, k / S.Tail)
		body:put(parts[n], strand(a, b, parts[n].Size.Z), fine)
		a = b
	end
	for k = 1, rope.rings do
		for side = 1, C.Sides do
			n += 1
			local there = k == 1 or k + (side - 1) / C.Sides <= self.coil + 1
			parts[n].Transparency = there and 0 or 1
			if there then
				body:put(parts[n], strand(ring(rope.middle, k, side), ring(rope.middle, k, side + 1), parts[n].Size.Z))
			end
		end
	end
	for k = 1, CFG.Marks do -- the whippings come out of the block and vanish in the coil
		n += 1
		local u = (k / CFG.Marks + self.ran / math.abs(finish - block.Z)) % 1
		body:put(parts[n], strand(on(u), on(u + 0.01), CFG.Mark.Z), fine)
	end
	if parts[1].Parent ~= self.folder or rope.thin ~= thin then
		rope.thin = thin
		show(self, parts, 1 + rope.along, thin)
	end
end

function ShipRopes.strike(self: any)
	if self.rigged then
		for _, p in self.rig do
			self.body:drop(p)
			p:Destroy()
		end
		table.clear(self.rig)
		self.rigged = false
	end
end

function ShipRopes.setQuality(level: number)
	quality = math.clamp(level, 0, 3)
end

function ShipRopes.destroy(self: any)
	ShipRopes.strike(self)
	for _, line in self.lines do
		for _, p in line.all do
			p:Destroy() -- one put aside has no parent
		end
	end
	table.clear(self.lines)
	for _, p in self.fall and self.fall.parts or {} do
		p:Destroy()
	end
	self.fall = nil
end

return ShipRopes
