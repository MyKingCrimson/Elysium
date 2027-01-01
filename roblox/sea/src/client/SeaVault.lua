--!strict
--!native
-- Purpose: draws the lights of the cave's roof in the sea below: pointed strokes on the water, one mesh, a few pieces of two triangles for each light.
-- Dependencies: SeaConfig.Mirror, SeaMirror, SeaFixed, ReplicatedStorage.BelowRoof (the underground sea's: lights() and glow(i, now); without them nothing is drawn). Client only.
-- Public: new(folder, level) -> vault or nil; vault:step(dt, eye, look, still, now), vault.glows (the roof's soft glows, for SeaSurface), vault:rest(), vault:destroy().

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage :: any
local Config = require(shared:WaitForChild("SeaConfig"))
local SeaMirror = require(shared:WaitForChild("SeaMirror"))
local SeaFixed = require((script.Parent :: any):WaitForChild("SeaFixed"))
local M = Config.Mirror
local AWAY = Vector3.new(0, -200, 0) -- where a stroke without a light waits, under the sea floor
local BOX = 1020 -- half the mesh's box: the engine's parts end at 2048 studs

local SeaVault = {}
SeaVault.__index = SeaVault

type Slot = { light: number?, want: number?, full: number }

-- The roof belongs to the underground sea; an older one has no list of its lights.
local function roof(): any
	local module = shared:FindFirstChild("BelowRoof")
	local ok, found = pcall(function()
		return module and require(module)
	end)
	return if ok and found and found.lights and found.glow then found else nil
end

function SeaVault.new(folder: Instance, level: number): any
	local source = roof()
	local mesh = source and AssetService:CreateEditableMesh()
	if not mesh then
		return nil
	end
	local count = M.Count[level + 1]
	local verts, colors, slots: { Slot } = {}, {}, {}
	local normal = mesh:AddNormal(Vector3.yAxis)
	for i = 1, count do
		local v = {}
		local color = mesh:AddColor(Color3.new(1, 1, 1), 1)
		colors[i], slots[i] = color, { light = nil, want = nil, full = 0 }
		for _ = 1, M.Pieces do
			for k = 1, 4 do
				v[k] = mesh:AddVertex(AWAY)
				table.insert(verts, v[k])
			end
			for _, t in { { v[1], v[2], v[3] }, { v[1], v[4], v[2] } } do
				local id = mesh:AddTriangle(t[1], t[2], t[3])
				mesh:SetFaceNormals(id, { normal, normal, normal })
				mesh:SetFaceColors(id, { color, color, color })
			end
		end
	end
	-- two specks far apart hold the mesh's box, so that its middle stays the part's middle
	for _, side in { -1, 1 } do
		local v = {}
		for k = 0, 2 do
			v[k + 1] = mesh:AddVertex(Vector3.new(side * BOX, side * BOX / 4, side * BOX) + Vector3.new(k % 2, 0, k // 2) * 0.01)
		end
		mesh:AddTriangle(v[1], v[2], v[3])
	end
	local fixed, part = SeaFixed.finish(mesh, { verts = verts, colors = colors })
	if not fixed or not part then
		return nil
	end
	part.Name = "RoofMirror"
	part.Material = Enum.Material.Neon -- light, not something that is lit
	part.Parent = folder
	return setmetatable({
		mesh = fixed, part = part, verts = verts, colors = colors, slots = slots, roof = source, lights = nil :: any, due = 0, glows = {} :: { any }, most = Config.Sheen.Count[level + 1], dueGlows = 0, shown = true,
		spots = table.create(#verts, AWAY), tints = table.create(count, Color3.new(1, 1, 1)),
	}, SeaVault)
end

-- Keeps every light that is still worth drawing in its place, so that only the others fade over.
local function choose(self: any, eye: Vector3, look: Vector3, still: number)
	local wanted: { [number]: boolean } = {}
	for _, i in SeaMirror.choose(self.lights, eye.X, eye.Y, eye.Z, look.X, look.Z, still, #self.slots) do
		wanted[i] = true
	end
	for _, slot in self.slots do
		if slot.want and wanted[slot.want] then
			wanted[slot.want] = nil
		else
			slot.want = nil
		end
	end
	local new = next(wanted)
	for _, slot in self.slots do
		if new and not slot.want then
			slot.want = new
			new = next(wanted, new)
		end
	end
end

function SeaVault.step(self: any, dt: number, eye: Vector3, look: Vector3, still: number, now: number)
	local lights = self.roof.lights()
	if not self.shown then
		self.part.Transparency, self.shown = 0, true
	end
	if lights ~= self.lights then -- the roof went on to another square: the numbers of its lights are new
		self.lights, self.due = lights, 0
		for _, slot in self.slots do
			slot.light, slot.want, slot.full = nil, nil, 0
		end
	end
	self.due -= dt
	if self.due <= 0 then
		self.due = M.Every
		local flat = Vector3.new(look.X, 0, look.Z)
		choose(self, eye, if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis, still)
	end
	self.dueGlows -= dt
	if self.dueGlows <= 0 then
		self.dueGlows = Config.Sheen.Every
		SeaMirror.glows(lights, self.roof.glow, eye.X, eye.Y, eye.Z, self.most, now, self.glows)
	end
	local home = Vector3.new(eye.X, still + M.Lift, eye.Z)
	local spots, tinted = self.spots, false
	for n, slot in self.slots do
		if slot.light ~= slot.want then
			slot.full = math.max(slot.full - dt * M.Ease, 0)
			if slot.full == 0 then
				slot.light = slot.want
				if slot.light then
					local c = lights[slot.light].colour
					self.tints[n], tinted = Color3.new(c.R * M.Tone, c.G * M.Tone, c.B * M.Tone), true
				end
			end
		elseif slot.light then
			slot.full = math.min(slot.full + dt * M.Ease, 1)
		end
		local i = slot.light
		local full = if i and lights[i].size > 0 then slot.full * self.roof.glow(i, now) else 0
		for piece = 1, M.Pieces do
			local k = ((n - 1) * M.Pieces + piece) * 4 - 3
			if i and full > 0 then
				local x, z, long, wide, toX, toZ, share = SeaMirror.stroke(lights[i], eye.X, eye.Y, eye.Z, still, i, piece, now)
				local size = math.sqrt(full * share) -- it grows and shrinks instead of turning dark: a dark stroke would show on the water
				local middle = Vector3.new(x - eye.X, 0, z - eye.Z)
				local along, across = Vector3.new(toX, 0, toZ) * (long * size), Vector3.new(-toZ, 0, toX) * (wide * size)
				spots[k], spots[k + 1], spots[k + 2], spots[k + 3] = middle + along, middle - along, middle + across, middle - across
			else
				spots[k], spots[k + 1], spots[k + 2], spots[k + 3] = AWAY, AWAY, AWAY, AWAY
			end
		end
	end
	if tinted then
		self.mesh:BatchSetValues(self.colors, self.tints)
	end
	self.part.CFrame = CFrame.new(home)
	self.mesh:BatchSetValues(self.verts, spots)
end

function SeaVault.rest(self: any)
	if self.shown then
		table.clear(self.glows)
		self.part.Transparency, self.shown = 1, false
	end
end

function SeaVault.destroy(self: any)
	self.part:Destroy()
	self.mesh:Destroy()
	table.clear(self.slots)
end

return SeaVault
