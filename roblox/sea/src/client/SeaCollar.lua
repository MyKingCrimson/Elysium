--!strict
--!native
-- Purpose: white water lying close round stones, wrecks and hulls: a small ring that rides the surface and climbs a little.
-- Dependencies: Sea, SeaFixed, SeaConfig.Stones / Collar / Wake, the lace picture SeaRender paints. Client only.
-- Public: new(folder, lace, level) -> collars; collars:step(now, dt, eye, wakes, water, drawn) with drawn(x, z) -> height of the drawn sea near by, or nil (cheaper than asking the water), collars:destroy()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage :: any
local Sea = require(shared:WaitForChild("Sea"))
local Config = require(shared:WaitForChild("SeaConfig"))
local SeaFixed = require((script.Parent :: any):WaitForChild("SeaFixed"))
local COLLAR, WAKE = Config.Collar, Config.Wake
local AROUND, RINGS = COLLAR.Around, 5
local POWER = { 0.95, 0.95, 0.7, 0.35, 0 } -- white water from the stone outward

type Collar = { mesh: EditableMesh, part: MeshPart, verts: { number }, colors: { number }, spots: { Vector3 }, alphas: { number } }

local AGAIN = 30 -- seconds until a collar there was no room for is tried again

local SeaCollar = {}
SeaCollar.__index = SeaCollar

local function build(folder: Instance, lace: Content, reach: number): Collar?
	local mesh = SeaFixed.new()
	if not mesh then
		return nil
	end
	local verts, colors, normals, uvs = {}, {}, {}, {}
	for j = 0, RINGS - 1 do
		for i = 0, AROUND do
			local n = #verts + 1
			local a = i / AROUND * math.pi * 2
			local r = reach * (0.6 + 0.4 * j / (RINGS - 1))
			local p = Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			verts[n], colors[n], normals[n] = mesh:AddVertex(p), mesh:AddColor(Color3.new(1, 1, 1), 0), mesh:AddNormal(Vector3.yAxis)
			uvs[n] = mesh:AddUV(Vector2.new(p.X, p.Z) * 2.2 / Config.Look.LaceTile)
		end
	end
	local function face(a: number, b: number, c: number)
		local id = mesh:AddTriangle(verts[a], verts[b], verts[c])
		mesh:SetFaceNormals(id, { normals[a], normals[b], normals[c] })
		mesh:SetFaceColors(id, { colors[a], colors[b], colors[c] })
		mesh:SetFaceUVs(id, { uvs[a], uvs[b], uvs[c] })
	end
	for j = 0, RINGS - 2 do
		for i = 1, AROUND do
			local a = j * (AROUND + 1) + i
			local b = a + AROUND + 1
			face(a, a + 1, b)
			face(a + 1, b + 1, b)
		end
	end
	for _, y in { -reach, reach } do -- specks that keep the box centred while the ring rides the waves
		mesh:AddTriangle(mesh:AddVertex(Vector3.new(0, y, 0)), mesh:AddVertex(Vector3.new(0.01, y, 0)), mesh:AddVertex(Vector3.new(0, y, 0.01)))
	end
	local fixed, part = SeaFixed.finish(mesh, { verts = verts, colors = colors })
	if not fixed or not part then
		return nil
	end
	part.Name = "Collar"
	part.DoubleSided = true
	part.TextureContent = lace
	part.Transparency = Config.Look.FoamClear
	part.Parent = folder
	return { mesh = fixed, part = part, verts = verts, colors = colors, spots = table.create(#verts, Vector3.zero), alphas = table.create(#verts, 0) }
end

function SeaCollar.new(folder: Instance, lace: Content, level: number)
	return setmetatable({
		folder = folder, lace = lace, made = {} :: { [any]: Collar }, building = {} :: { [any]: number }, wait = 0, dead = false,
		count = COLLAR.Count[level + 1], every = 1 / COLLAR.Rate[level + 1],
	}, SeaCollar)
end

-- half: half the length and half the width of what stands in the water. The ring lies on a circle or along a hull.
local function lay(water: any, c: Collar, x: number, z: number, yaw: number, long: number, wide: number, now: number, power: number, lift: number, eye: Vector3?, leanX: number, leanZ: number, drawn: (number, number) -> number?)
	local s, k = math.sin(yaw), math.cos(yaw)
	local hull = long > wide * 1.5
	local middle = drawn(x, z) or water.height(x, z, now)
	if eye then -- far off, a crest in front of the stone hides its foot: the foam rides that crest
		local dx, dz = eye.X - x, eye.Z - z
		local far = math.sqrt(dx * dx + dz * dz)
		for _, step in COLLAR.Before do
			middle = math.max(middle, water.height(x + dx / far * step, z + dz / far * step, now))
		end
	end
	local climb = math.clamp(1.5 + wide * 0.16, 1.5, 4.5)
	for i = 0, AROUND do
		local a = i / AROUND * math.pi * 2
		local ca, sa = math.cos(a), math.sin(a)
		-- both ends of a hull are finer than its middle
		local slim = if hull then 1 - math.abs(ca) ^ 3.2 * 0.55 else 1
		local wob = 1 + 0.12 * math.sin(a * 5 + now * 0.7) + 0.08 * math.sin(a * 9 - now * 1.1)
		for j = 0, RINGS - 1 do
			local out = j / (RINGS - 1) * COLLAR.Width * wob
			local along = ca * long * (1 + out * (if hull then 0.35 else 1))
			local side = sa * wide * (1 + out) * slim
			local px, pz = -s * along + k * side, -k * along - s * side
			local y = if hull then (drawn(x + px, z + pz) or water.height(x + px, z + pz, now)) - middle else 0
			if hull and j < 2 then
				y = math.min(y, wide * Config.Look.DeckShare * 1.75 + px * leanX + pz * leanZ) -- a wave beside the hull must not throw its foam through the deck
			end
			local n = j * (AROUND + 1) + i + 1
			c.spots[n] = Vector3.new(px, y + lift + (if j == 0 and not hull then climb * (0.7 + 0.3 * math.sin(a * 7 + now * 1.3)) else 0), pz)
			c.alphas[n] = POWER[j + 1] * power
		end
	end
	c.part.Position = Vector3.new(x, middle, z)
	c.mesh:BatchSetValues(c.verts, c.spots)
	c.mesh:BatchSetValues(c.colors, c.alphas)
end

function SeaCollar.step(self: any, now: number, dt: number, eye: Vector3, wakes: { any }?, water: any, drawn: (number, number) -> number?)
	self.wait += dt
	if self.wait < self.every then
		return
	end
	self.wait = 0
	local near: { any } = {}
	local function offer(key: any, x: number, z: number, yaw: number, long: number, wide: number, power: number)
		local d = math.sqrt((x - eye.X) ^ 2 + (z - eye.Z) ^ 2)
		if d < COLLAR.Range then
			table.insert(near, { key = key, x = x, z = z, yaw = yaw, long = long, wide = wide, power = power, d = d - long })
		end
	end
	for _, ship in wakes or {} do
		offer(ship, ship.x, ship.z, ship.yaw, ship.length * 0.49, ship.beam * 0.57, 0.6 + 0.35 * math.min(ship.speed / WAKE.Full, 1))
	end
	for _, stone in if water == Sea then Config.Stones else {} do
		if Sea.level(stone.x, stone.z, now) > Sea.bed(stone.x, stone.z) + 1 then
			offer(stone, stone.x, stone.z, 0, stone.r, stone.r, 0.9)
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	local kept = {}
	for i = 1, math.min(#near, self.count) do
		local n = near[i]
		kept[n.key] = true
		local c = self.made[n.key]
		if c then
			lay(water, c, n.x, n.z, n.yaw, n.long, n.wide, now, n.power, COLLAR.Lift + math.max(n.d, 0) * COLLAR.LiftFar, if n.long == n.wide and n.d > COLLAR.FarFrom then eye else nil, n.key.leanX or 0, n.key.leanZ or 0, drawn)
		elseif os.clock() > (self.building[n.key] or 0) then
			self.building[n.key] = math.huge
			task.spawn(function()
				local made = build(self.folder, self.lace, math.max(n.long, n.wide) * (1.3 + COLLAR.Width))
				if made and self.dead then
					made.part:Destroy()
					made.mesh:Destroy()
				elseif made then
					self.made[n.key], self.building[n.key] = made, nil
				else
					self.building[n.key] = os.clock() + AGAIN -- no memory for it now
				end
			end)
		end
	end
	for key, c in self.made do
		if not kept[key] then
			c.part:Destroy()
			c.mesh:Destroy()
			self.made[key] = nil
		end
	end
end

function SeaCollar.destroy(self: any)
	self.dead = true
	for _, c in self.made do
		c.part:Destroy()
		c.mesh:Destroy()
	end
	table.clear(self.made)
end

return SeaCollar
