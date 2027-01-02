-- Elysium: Ringbearers — 3D item previews for the recipe book and the minigames (client)
-- Put this ModuleScript in ReplicatedStorage.Craft, named "ItemPreview".
--
-- ItemPreview.model(id)          a Model of the item: the weapon model when one
--                                exists, the tiered pickaxe, else a procedural stand-in
--                                (bars, gems, armour pieces, rings, bags, bandages, scrolls)
-- ItemPreview.viewport(parent)   a rotatable ViewportFrame:
--   :set(id)  :rotate(degrees)  :reveal(fraction)  (parts appear one by one: the
--   item "assembles" as rhythm notes are hit)  :pulse()  :destroy()
-- Every stand-in shape is a placeholder for real art (see the report).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Craft = script.Parent
local D = require(Craft:WaitForChild("CraftData"))

local P = {}

local function hex(s) return Color3.fromHex(s) end

local function itemDef(id)
	local okI, ITEMS = pcall(function() return require(ReplicatedStorage:WaitForChild("ItemData")) end)
	return okI and ITEMS.Items[id] or D.get(id)
end

local function mk(m, class, size, cf, color, material, extra)
	local p = Instance.new(class or "Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in pairs(extra or {}) do p[k] = v end
	p.Parent = m
	return p
end
local function ball(m, d, cf, color, mat) return mk(m, "Part", Vector3.new(d, d, d), cf, color, mat, { Shape = Enum.PartType.Ball }) end
local function cyl(m, len, d, cf, color, mat) return mk(m, "Part", Vector3.new(len, d, d), cf, color, mat, { Shape = Enum.PartType.Cylinder }) end
local function ringOf(m, radius, thick, cf, color, mat, n)
	n = n or 10
	for i = 1, n do
		local a = (i / n) * math.pi * 2
		mk(m, "Part", Vector3.new(thick, thick, radius * 2 * math.sin(math.pi / n) + 0.02),
			cf * CFrame.Angles(0, a, 0) * CFrame.new(radius, 0, 0), color, mat)
	end
end

local BUILD = {}
function BUILD.bar(m, c)
	mk(m, "Part", Vector3.new(2.2, 0.6, 1), CFrame.new(), c, Enum.Material.Metal, { Reflectance = 0.15 })
	mk(m, "Part", Vector3.new(1.8, 0.2, 0.7), CFrame.new(0, 0.4, 0), c:Lerp(Color3.new(1, 1, 1), 0.15), Enum.Material.Metal, { Reflectance = 0.2 })
end
function BUILD.gem(m, c)
	mk(m, "WedgePart", Vector3.new(1, 0.8, 0.6), CFrame.new(0, 0.4, -0.3), c, Enum.Material.Glass, { Transparency = 0.15 })
	mk(m, "WedgePart", Vector3.new(1, 0.8, 0.6), CFrame.new(0, 0.4, 0.3) * CFrame.Angles(0, math.pi, 0), c, Enum.Material.Glass, { Transparency = 0.15 })
	mk(m, "WedgePart", Vector3.new(1, 0.8, 0.6), CFrame.new(0, -0.4, -0.3) * CFrame.Angles(math.pi, math.pi, 0), c, Enum.Material.Glass, { Transparency = 0.15 })
	mk(m, "WedgePart", Vector3.new(1, 0.8, 0.6), CFrame.new(0, -0.4, 0.3) * CFrame.Angles(math.pi, 0, 0), c, Enum.Material.Glass, { Transparency = 0.15 })
end
function BUILD.ore(m, c)
	ball(m, 1.4, CFrame.new(), hex("#5e5750"), Enum.Material.Slate)
	ball(m, 0.6, CFrame.new(0.4, 0.4, -0.3), c, Enum.Material.Neon)
	ball(m, 0.45, CFrame.new(-0.4, 0.2, 0.4), c, Enum.Material.Neon)
end
function BUILD.roll(m, c)
	cyl(m, 1.2, 1, CFrame.new(), c, Enum.Material.Fabric)
	mk(m, "Part", Vector3.new(1.1, 0.05, 1.2), CFrame.new(0, -0.48, 0.7), c, Enum.Material.Fabric)
	cyl(m, 1.25, 0.3, CFrame.new(), c:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.Fabric)
end
function BUILD.scroll(m, c)
	mk(m, "Part", Vector3.new(1.6, 0.04, 1.8), CFrame.new(0, 0, 0.2), c, Enum.Material.Fabric)
	cyl(m, 1.8, 0.35, CFrame.new(0, 0.1, -0.75), c:Lerp(Color3.new(0, 0, 0), 0.15), Enum.Material.Fabric)
	mk(m, "Part", Vector3.new(0.4, 0.06, 0.4), CFrame.new(0, 0.05, 0.6), hex("#8e1f26"), Enum.Material.SmoothPlastic)
end
function BUILD.bag(m, c)
	mk(m, "Part", Vector3.new(1.8, 1.5, 0.9), CFrame.new(), c, Enum.Material.Leather)
	mk(m, "Part", Vector3.new(1.85, 0.7, 0.95), CFrame.new(0, 0.5, 0.05), c:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.Leather)
	mk(m, "Part", Vector3.new(0.3, 0.3, 0.1), CFrame.new(0, 0.25, 0.52), hex("#c9a14a"), Enum.Material.Metal)
	mk(m, "Part", Vector3.new(0.2, 1.6, 0.1), CFrame.new(-0.8, 1.4, 0), c, Enum.Material.Leather, { Orientation = Vector3.new(0, 0, -30) })
	mk(m, "Part", Vector3.new(0.2, 1.6, 0.1), CFrame.new(0.8, 1.4, 0), c, Enum.Material.Leather, { Orientation = Vector3.new(0, 0, 30) })
end
function BUILD.ring(m, c, gem)
	ringOf(m, 0.7, 0.18, CFrame.Angles(math.rad(90), 0, 0), c, Enum.Material.Metal, 12)
	if gem then ball(m, 0.45, CFrame.new(0, 0.8, 0), gem, Enum.Material.Glass) end
end
function BUILD.pendant(m, c, gem)
	for i = -4, 4 do
		ball(m, 0.14, CFrame.new(i * 0.18, 1.1 - (i * i) * 0.05, 0), hex("#c9a14a"), Enum.Material.Metal)
	end
	mk(m, "Part", Vector3.new(0.5, 0.7, 0.15), CFrame.new(0, 0, 0), c, Enum.Material.Metal)
	if gem then ball(m, 0.35, CFrame.new(0, 0, 0.1), gem, Enum.Material.Glass) end
end
function BUILD.cloak(m, c)
	mk(m, "Part", Vector3.new(2.4, 3, 0.15), CFrame.new(0, -0.5, 0) * CFrame.Angles(math.rad(8), 0, 0), c, Enum.Material.Fabric)
	cyl(m, 2.4, 0.3, CFrame.new(0, 1.05, 0.1), c:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.Fabric)
	ball(m, 0.25, CFrame.new(0, 1.05, 0.3), hex("#c9a14a"), Enum.Material.Metal)
end
local SLOT = {}
function SLOT.Helmet(m, c, t)
	mk(m, "Part", Vector3.new(1.7, 1.5, 1.8), CFrame.new(0, 0.2, 0), c, Enum.Material.Metal)
	mk(m, "Part", Vector3.new(1.9, 0.2, 2), CFrame.new(0, -0.5, 0), t, Enum.Material.Metal)
	mk(m, "Part", Vector3.new(0.25, 0.9, 0.2), CFrame.new(0, -0.1, -0.95), t, Enum.Material.Metal)
end
function SLOT.Chest(m, c, t)
	mk(m, "Part", Vector3.new(2, 2.2, 1.1), CFrame.new(), c, Enum.Material.Metal)
	mk(m, "Part", Vector3.new(0.9, 0.5, 1.2), CFrame.new(-1.2, 0.95, 0), t, Enum.Material.Metal)
	mk(m, "Part", Vector3.new(0.9, 0.5, 1.2), CFrame.new(1.2, 0.95, 0), t, Enum.Material.Metal)
	mk(m, "Part", Vector3.new(2.05, 0.25, 1.15), CFrame.new(0, -0.8, 0), t, Enum.Material.Metal)
end
SLOT.Underarmor = function(m, c)
	mk(m, "Part", Vector3.new(2, 2.2, 1), CFrame.new(), c, Enum.Material.Fabric)
	mk(m, "Part", Vector3.new(0.8, 1.2, 0.9), CFrame.new(-1.4, 0.4, 0), c, Enum.Material.Fabric)
	mk(m, "Part", Vector3.new(0.8, 1.2, 0.9), CFrame.new(1.4, 0.4, 0), c, Enum.Material.Fabric)
end
function SLOT.Gloves(m, c, t)
	for _, sx in ipairs({ -1, 1 }) do
		mk(m, "Part", Vector3.new(0.8, 1.1, 0.6), CFrame.new(sx * 0.7, 0, 0), c, Enum.Material.Leather)
		mk(m, "Part", Vector3.new(0.85, 0.3, 0.65), CFrame.new(sx * 0.7, -0.5, 0), t, Enum.Material.Leather)
	end
end
function SLOT.Pants(m, c, t)
	mk(m, "Part", Vector3.new(2, 0.6, 1), CFrame.new(0, 1, 0), t, Enum.Material.Fabric)
	mk(m, "Part", Vector3.new(0.9, 2.2, 0.9), CFrame.new(-0.5, -0.4, 0), c, Enum.Material.Fabric)
	mk(m, "Part", Vector3.new(0.9, 2.2, 0.9), CFrame.new(0.5, -0.4, 0), c, Enum.Material.Fabric)
end
function SLOT.Boots(m, c, t)
	for _, sx in ipairs({ -1, 1 }) do
		mk(m, "Part", Vector3.new(0.8, 1.2, 0.8), CFrame.new(sx * 0.6, 0.3, 0), c, Enum.Material.Leather)
		mk(m, "Part", Vector3.new(0.8, 0.4, 1.4), CFrame.new(sx * 0.6, -0.4, -0.3), t, Enum.Material.Leather)
	end
end
function SLOT.Belt(m, c, t)
	ringOf(m, 1, 0.25, CFrame.new(), c, Enum.Material.Leather, 14)
	mk(m, "Part", Vector3.new(0.4, 0.35, 0.12), CFrame.new(0, 0, -1.02), hex("#c9a14a"), Enum.Material.Metal)
end
local function tool(m, c, headSize, headCF)
	cyl(m, 3, 0.25, CFrame.new(0, -0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), hex("#7a5434"), Enum.Material.Wood)
	mk(m, "Part", headSize, headCF, c, Enum.Material.Metal)
end

function P.model(id)
	local def = itemDef(id)
	local m = Instance.new("Model")
	m.Name = "Preview"
	if not def then
		mk(m, "Part", Vector3.new(1, 1, 1), CFrame.new(), hex("#9b8e76"))
		return m
	end
	local c = def.iconColor or (def.look and def.look.color) or hex("#b9ad95")
	local trim = def.look and def.look.trim or c:Lerp(Color3.new(0, 0, 0), 0.35)
	local weapons = ReplicatedStorage:FindFirstChild("Weapons")
	local wm = def.model and weapons and weapons:FindFirstChild(def.model)
	local craft = def.craft or {}
	-- the sculpted mesh, in the item's own metal (the same one the inventory shows)
	local okMesh, mesh = pcall(function() return require(ReplicatedStorage.ItemModels).build(def) end)
	if okMesh and mesh then
		return mesh
	elseif wm then
		local clone = wm:Clone()
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				if d.Name == "Grip" then d.Transparency = 1 end
			elseif d:IsA("Script") or d:IsA("LocalScript") then d:Destroy() end
		end
		return clone
	elseif craft.tool == "Pickaxe" then
		local okP, PM = pcall(function() return require(Craft:WaitForChild("PickaxeModels")) end)
		if okP then return PM.build(id) end
		tool(m, c, Vector3.new(2.4, 0.4, 0.4), CFrame.new(0, 1, 0))
	elseif craft.tool == "Hammer" then
		tool(m, c, Vector3.new(1.2, 0.6, 0.6), CFrame.new(0, 1, 0))
	elseif craft.tool == "Hatchet" then
		tool(m, c, Vector3.new(1, 0.9, 0.2), CFrame.new(0.4, 0.9, 0))
	elseif def.icon == "mace" then
		cyl(m, 2.6, 0.25, CFrame.new(0, -0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), hex("#7a5434"), Enum.Material.Wood)
		ball(m, 1, CFrame.new(0, 1, 0), c, Enum.Material.Metal)
	elseif def.icon == "arrowheads" then
		for i = 0, 4 do
			mk(m, "WedgePart", Vector3.new(0.12, 0.7, 0.4), CFrame.new(i * 0.35 - 0.7, 0, 0), c, Enum.Material.Metal)
		end
	elseif def.slot == "Ring" or def.kind == "ring" then
		BUILD.ring(m, c, def.look and def.look.gem)
	elseif def.slot == "Accessory" then
		if def.icon == "pendant" or (def.look and def.look.kind == "pendant") then BUILD.pendant(m, trim, def.look and def.look.gem or c)
		elseif (def.name or ""):lower():find("cloak") then BUILD.cloak(m, c)
		else BUILD.pendant(m, c, nil) end
	elseif def.slot and SLOT[def.slot] then
		SLOT[def.slot](m, c, trim)
	elseif def.kind == "bag" then BUILD.bag(m, c)
	elseif def.scroll then BUILD.scroll(m, c)
	elseif def.icon == "roll" then BUILD.roll(m, c)
	elseif def.icon == "bar" then BUILD.bar(m, c)
	elseif def.icon == "gem" then BUILD.gem(m, c)
	elseif def.icon == "ore" then BUILD.ore(m, c)
	elseif def.icon == "strap" then BUILD.roll(m, c)
	else
		mk(m, "Part", Vector3.new(1.2, 1.2, 1.2), CFrame.new(), c)
	end
	return m
end

---------------------------------------------------------------------------
-- Viewport
---------------------------------------------------------------------------
local VP = {}
VP.__index = VP

function P.viewport(parent, opts)
	opts = opts or {}
	local vp = Instance.new("ViewportFrame")
	vp.Name = "ItemPreview"
	vp.BackgroundTransparency = 1
	vp.Size = opts.size or UDim2.fromScale(1, 1)
	vp.Position = opts.position or UDim2.new()
	vp.AnchorPoint = opts.anchor or Vector2.new()
	vp.Ambient = Color3.fromRGB(178, 170, 158)
	vp.LightColor = Color3.fromRGB(255, 246, 232)
	vp.LightDirection = Vector3.new(-0.55, -0.7, -1.2)
	vp.Parent = parent
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.Parent = vp
	vp.CurrentCamera = cam
	local self = setmetatable({ vp = vp, world = world, cam = cam, yaw = 30, pitch = -12, spin = opts.spin ~= false, parts = {}, frac = 1, base = 1 }, VP)
	self.conn = RunService.RenderStepped:Connect(function(dt) self:_step(dt) end)
	-- drag to rotate (mouse or touch)
	local dragging, last
	vp.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, last = true, input.Position
			self.spinPause = os.clock() + 3
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - last
			last = input.Position
			self:rotate(d.X * 0.6, d.Y * 0.3)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
	end)
	return self
end

function VP:set(id)
	if self.model then self.model:Destroy() end
	self.id = id
	local m = P.model(id)
	m.Parent = self.world
	self.model = m
	self.parts = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(self.parts, { part = d, t = d.Transparency, cf = d.CFrame })
		end
	end
	local cf, size = m:GetBoundingBox()
	self.center = cf.Position
	self.radius = math.max(size.Magnitude * 0.5, 0.5)
	self:reveal(self.frac)
end

-- show the first fraction of the parts (the item assembling); 1 = whole
function VP:reveal(frac)
	self.frac = frac
	local n = #self.parts
	local show = math.floor(frac * n + 0.0001)
	if frac > 0 and show == 0 then show = 1 end
	for i, e in ipairs(self.parts) do
		e.part.Transparency = i <= show and e.t or math.max(e.t, 0.88) -- unbuilt parts stay a faint ghost
	end
end

function VP:pulse()
	self.base = 1.12
end

function VP:rotate(dyaw, dpitch)
	self.yaw += dyaw
	self.pitch = math.clamp(self.pitch + (dpitch or 0), -60, 60)
end

function VP:_step(dt)
	if not self.model then return end
	if self.spin and (not self.spinPause or os.clock() > self.spinPause) then self.yaw += dt * 25 end
	self.base = self.base + (1 - self.base) * math.min(1, dt * 8)
	local dist = self.radius / math.tan(math.rad(15)) * 1.05 / self.base
	local rot = CFrame.Angles(0, math.rad(self.yaw), 0) * CFrame.Angles(math.rad(self.pitch), 0, 0)
	self.cam.CFrame = CFrame.new(self.center) * rot * CFrame.new(0, 0, dist)
	self.cam.Focus = CFrame.new(self.center)
end

function VP:destroy()
	if self.conn then self.conn:Disconnect() end
	self.vp:Destroy()
end

return P
