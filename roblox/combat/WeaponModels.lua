-- Elysium: Ringbearers — part-built weapon models (shared)
-- ModuleScript in ReplicatedStorage, named "WeaponModels".
--
-- Stand-in models for the weapons that have no mesh yet, built from parts.
-- WeaponModels.ensure() adds every missing one to ReplicatedStorage.Weapons
-- (CombatServer calls it when it starts; a mesh with the same name wins).
--
-- Convention (the same for every model, checked by OrientationAudit):
--   "Grip" is the PrimaryPart, at the hand.
--   The blade, shaft or head runs along the Grip's +Y.
--   In Specs the flat of a blade faces +-X and the TRUE EDGE -Z. The sculpted weapons
--   carry it on +X (WeaponData.Edge = X): build() turns a stand-in for one of those
--   a quarter turn, so the edge leads its cuts too.
--   Axe and hammer heads sit on the -Z side, so they face the way of the cut.
--   Shields: the face looks along -Z, the Grip is at the centre of the back.

local WM = {}

local STEEL = Color3.fromRGB(196, 200, 208)
local DARK = Color3.fromRGB(70, 72, 80)
local IRON = Color3.fromRGB(110, 112, 118)
local WOOD = Color3.fromRGB(112, 78, 48)
local PALE = Color3.fromRGB(176, 140, 96)
local HIDE = Color3.fromRGB(64, 44, 34)
local BRASS = Color3.fromRGB(190, 150, 70)
local RED = Color3.fromRGB(150, 36, 32)
local BLUE = Color3.fromRGB(44, 70, 120)
local SUN = Color3.fromRGB(255, 186, 84)
local MOON = Color3.fromRGB(170, 200, 255)
local NIGHT = Color3.fromRGB(34, 38, 60)
local M, W, L, N = Enum.Material.Metal, Enum.Material.Wood, Enum.Material.Leather, Enum.Material.Neon

-- part: { name, size = {x, y, z}, at = {x, y, z}, color, material, rot = {x, y, z} degrees, shape }
local function blade(len, width, from, color)
	return { "Blade", { 0.07, len, width }, { 0, from + len / 2, 0 }, color or STEEL, M }
end
local function tip(at, width, color)
	return { "Tip", { 0.07, width * 0.7, width * 0.7 }, { 0, at, 0 }, color or STEEL, M, { 45, 0, 0 } }
end
local function handle(len, down, color, thick)
	return { "Handle", { thick or 0.16, len, thick or 0.16 }, { 0, len / 2 - down, 0 }, color or HIDE, L }
end
local function guard(width, at, color)
	return { "Guard", { 0.16, 0.12, width }, { 0, at, 0 }, color or IRON, M }
end
local function pommel(at, color)
	return { "Pommel", { 0.22, 0.22, 0.22 }, { 0, at, 0 }, color or IRON, M, nil, Enum.PartType.Ball }
end
local function shaft(len, down, color, thick)
	return { "Shaft", { thick or 0.15, len, thick or 0.15 }, { 0, len / 2 - down, 0 }, color or WOOD, W }
end

WM.Specs = {
	Karambit = {
		handle(0.55, 0.3),
		{ "Ring", { 0.06, 0.24, 0.24 }, { 0, -0.4, 0 }, IRON, M, nil, Enum.PartType.Cylinder },
		{ "Blade", { 0.06, 0.45, 0.2 }, { 0, 0.45, -0.03 }, STEEL, M, { -14, 0, 0 } },
		{ "Claw", { 0.06, 0.4, 0.16 }, { 0, 0.8, -0.16 }, STEEL, M, { -38, 0, 0 } },
	},
	Rapier = {
		handle(0.5, 0.3), pommel(-0.38, BRASS),
		{ "Cup", { 0.42, 0.14, 0.42 }, { 0, 0.26, 0 }, BRASS, M, nil, Enum.PartType.Ball },
		guard(0.9, 0.2, BRASS),
		{ "Knuckle", { 0.05, 0.5, 0.05 }, { 0, -0.05, -0.3 }, BRASS, M },
		{ "Blade", { 0.05, 3.6, 0.09 }, { 0, 2.1, 0 }, STEEL, M },
		tip(3.95, 0.09),
	},
	Longsword = {
		handle(1.1, 0.85), pommel(-0.95), guard(1.1, 0.32),
		blade(3.6, 0.26, 0.38), tip(4.05, 0.26),
		{ "Fuller", { 0.08, 2.2, 0.06 }, { 0, 1.6, 0 }, DARK, M },
	},
	Katana = {
		handle(1.0, 0.72, NIGHT), { "Tsuba", { 0.05, 0.36, 0.36 }, { 0, 0.3, 0 }, BRASS, M, { 0, 0, 90 }, Enum.PartType.Cylinder },
		{ "Blade", { 0.06, 1.7, 0.17 }, { 0, 1.18, 0 }, STEEL, M },
		{ "Blade2", { 0.06, 1.2, 0.16 }, { 0, 2.58, 0.035 }, STEEL, M, { 3.5, 0, 0 } },
		{ "Kissaki", { 0.06, 0.5, 0.13 }, { 0, 3.38, 0.1 }, STEEL, M, { 8, 0, 0 } },
	},
	Saya = { -- the katana's scabbard, worn at the left hip
		{ "Scabbard", { 0.12, 1.8, 0.22 }, { 0, 0.9, 0 }, NIGHT, Enum.Material.SmoothPlastic },
		{ "Scabbard2", { 0.12, 1.5, 0.2 }, { 0, 2.5, 0.05 }, NIGHT, Enum.Material.SmoothPlastic, { 4, 0, 0 } },
		{ "Koiguchi", { 0.14, 0.12, 0.24 }, { 0, 0.05, 0 }, BRASS, M },
	},
	Sabre = {
		handle(0.55, 0.32), pommel(-0.4, BRASS),
		{ "Knuckle", { 0.05, 0.6, 0.05 }, { 0, -0.02, -0.26 }, BRASS, M },
		{ "Guard", { 0.14, 0.08, 0.6 }, { 0, 0.26, -0.05 }, BRASS, M },
		{ "Blade", { 0.06, 1.5, 0.2 }, { 0, 1.05, 0 }, STEEL, M },
		{ "Blade2", { 0.06, 1.2, 0.19 }, { 0, 2.35, 0.06 }, STEEL, M, { 6, 0, 0 } },
		{ "Point", { 0.06, 0.6, 0.15 }, { 0, 3.12, 0.19 }, STEEL, M, { 13, 0, 0 } },
	},
	Gladius = {
		handle(0.5, 0.3, PALE), pommel(-0.4, WOOD), { "Guard", { 0.22, 0.16, 0.42 }, { 0, 0.26, 0 }, WOOD, W },
		blade(1.75, 0.3, 0.34), tip(2.14, 0.3),
	},
	Scutum = { -- tall curved legionary shield
		{ "Board", { 1.5, 3.3, 0.14 }, { 0, 0, -0.12 }, RED, W },
		{ "WingL", { 0.6, 3.3, 0.14 }, { -0.98, 0, 0.0 }, RED, W, { 0, -24, 0 } },
		{ "WingR", { 0.6, 3.3, 0.14 }, { 0.98, 0, 0.0 }, RED, W, { 0, 24, 0 } },
		{ "Boss", { 0.5, 0.5, 0.5 }, { 0, 0, -0.22 }, BRASS, M, nil, Enum.PartType.Ball },
		{ "Spine", { 0.12, 3.0, 0.06 }, { 0, 0, -0.2 }, BRASS, M },
	},
	Greatsword = {
		handle(1.5, 1.2), pommel(-1.3), guard(1.5, 0.36),
		{ "Ricasso", { 0.1, 0.7, 0.22 }, { 0, 0.75, 0 }, DARK, M },
		{ "Lugs", { 0.1, 0.1, 0.7 }, { 0, 1.1, 0 }, IRON, M },
		blade(3.7, 0.36, 1.1), tip(4.95, 0.36),
	},
	Qiang = {
		shaft(8.0, 3.0, PALE, 0.13),
		{ "Tassel", { 0.34, 0.36, 0.34 }, { 0, 4.85, 0 }, RED, Enum.Material.Fabric },
		{ "Head", { 0.06, 0.7, 0.2 }, { 0, 5.35, 0 }, STEEL, M },
		tip(5.72, 0.2),
	},
	Dory = {
		shaft(6.6, 2.7, WOOD, 0.14),
		{ "Head", { 0.07, 0.6, 0.24 }, { 0, 4.05, 0 }, IRON, M }, tip(4.36, 0.24, IRON),
		{ "Sauroter", { 0.12, 0.4, 0.12 }, { 0, -2.8, 0 }, BRASS, M },
	},
	Aspis = { -- round, bowl-shaped hoplite shield
		{ "Face", { 0.2, 2.9, 2.9 }, { 0, 0, -0.14 }, BRASS, M, { 0, 90, 0 }, Enum.PartType.Cylinder },
		{ "Rim", { 0.12, 3.1, 3.1 }, { 0, 0, -0.06 }, Color3.fromRGB(150, 110, 50), M, { 0, 90, 0 }, Enum.PartType.Cylinder },
		{ "Dome", { 1.5, 1.5, 0.5 }, { 0, 0, -0.2 }, BRASS, M, nil, Enum.PartType.Ball },
	},
	Bo = { shaft(6.4, 3.2, PALE, 0.14) },
	BeardedAxe = {
		shaft(2.5, 0.55, WOOD, 0.15),
		{ "Head", { 0.1, 0.5, 0.5 }, { 0, 1.75, -0.28 }, IRON, M },
		{ "Beard", { 0.08, 0.75, 0.22 }, { 0, 1.55, -0.6 }, STEEL, M },
	},
	RoundShield = {
		{ "Board", { 0.16, 2.6, 2.6 }, { 0, 0, -0.12 }, WOOD, W, { 0, 90, 0 }, Enum.PartType.Cylinder },
		{ "Rim", { 0.1, 2.75, 2.75 }, { 0, 0, -0.08 }, HIDE, L, { 0, 90, 0 }, Enum.PartType.Cylinder },
		{ "Boss", { 0.6, 0.6, 0.6 }, { 0, 0, -0.2 }, IRON, M, nil, Enum.PartType.Ball },
		{ "Paint", { 0.17, 2.4, 0.5 }, { 0, 0, -0.125 }, BLUE, W, { 0, 90, 0 } },
	},
	Mace = {
		shaft(2.2, 0.5, IRON, 0.14),
		{ "Head", { 0.5, 0.5, 0.5 }, { 0, 2.05, 0 }, DARK, M, nil, Enum.PartType.Ball },
		{ "FlangeA", { 0.08, 0.6, 0.78 }, { 0, 2.05, 0 }, IRON, M },
		{ "FlangeB", { 0.78, 0.6, 0.08 }, { 0, 2.05, 0 }, IRON, M },
		{ "Spike", { 0.1, 0.3, 0.1 }, { 0, 2.4, 0 }, IRON, M },
	},
	KaliStick = {
		{ "Stick", { 0.13, 2.4, 0.13 }, { 0, 0.8, 0 }, PALE, W },
		{ "Wrap", { 0.15, 0.5, 0.15 }, { 0, -0.05, 0 }, HIDE, L },
	},
	WillowBlade = {
		handle(0.5, 0.32, RED), pommel(-0.4, BRASS), guard(0.5, 0.24, BRASS),
		{ "Tassel", { 0.1, 0.5, 0.1 }, { 0, -0.7, 0 }, RED, Enum.Material.Fabric },
		{ "Blade", { 0.05, 2.25, 0.17 }, { 0, 1.42, 0 }, STEEL, M }, tip(2.58, 0.17),
	},
	Twinsun = { -- placeholder for an iconic weapon: a broad single-edged cleaver with two sun discs
		handle(1.5, 1.2, NIGHT), pommel(-1.3, BRASS), guard(1.2, 0.36, BRASS),
		{ "Blade", { 0.1, 4.4, 0.62 }, { 0, 2.6, -0.06 }, Color3.fromRGB(226, 208, 170), M },
		{ "Edge", { 0.05, 4.4, 0.08 }, { 0, 2.6, -0.4 }, SUN, N },
		{ "Point", { 0.1, 0.7, 0.44 }, { 0, 5.05, 0.02 }, Color3.fromRGB(226, 208, 170), M, { 22, 0, 0 } },
		{ "SunA", { 0.14, 0.5, 0.5 }, { 0, 1.2, 0 }, SUN, N, nil, Enum.PartType.Cylinder },
		{ "SunB", { 0.14, 0.36, 0.36 }, { 0, 2.1, 0 }, Color3.fromRGB(255, 120, 70), N, nil, Enum.PartType.Cylinder },
	},
	Moonglaive = { -- placeholder for an iconic weapon: a crescent blade on a long haft
		shaft(7.0, 2.6, NIGHT, 0.14),
		{ "Socket", { 0.2, 0.4, 0.2 }, { 0, 4.3, 0 }, BRASS, M },
		{ "Blade", { 0.07, 0.9, 0.42 }, { 0, 4.8, -0.14 }, Color3.fromRGB(214, 224, 240), M, { -6, 0, 0 } },
		{ "Blade2", { 0.07, 0.6, 0.34 }, { 0, 5.35, -0.02 }, Color3.fromRGB(214, 224, 240), M, { 16, 0, 0 } },
		{ "Edge", { 0.04, 1.3, 0.06 }, { 0, 5.0, -0.36 }, MOON, N, { 4, 0, 0 } },
		{ "Hook", { 0.07, 0.3, 0.3 }, { 0, 4.6, 0.26 }, Color3.fromRGB(214, 224, 240), M, { 40, 0, 0 } },
		{ "Butt", { 0.2, 0.3, 0.2 }, { 0, -2.6, 0 }, BRASS, M },
	},
}

local QUARTER = CFrame.Angles(0, -math.pi / 2, 0) -- -Z to +X

-- whether the weapon this stand-in serves has its true edge on +X
function WM.turned(name)
	local data = require(game:GetService("ReplicatedStorage"):WaitForChild("WeaponData"))
	for id, def in pairs(data) do
		if type(def) == "table" and (def.Model or id) == name then return def.Edge ~= nil and def.Edge.X > 0.5 end
	end
	return false
end

function WM.build(name)
	local spec = WM.Specs[name]
	if not spec then return nil end
	local model = Instance.new("Model")
	model.Name = name
	local grip = Instance.new("Part")
	grip.Name = "Grip"
	grip.Size = Vector3.new(0.2, 0.2, 0.2)
	grip.Transparency = 1
	grip.CanCollide, grip.CanQuery, grip.CanTouch = false, false, false
	grip.Massless = true
	grip.Parent = model
	model.PrimaryPart = grip
	local turned = WM.turned(name)
	for _, s in ipairs(spec) do
		local p = Instance.new("Part")
		p.Name = s[1]
		p.Size = Vector3.new(s[2][1], s[2][2], s[2][3])
		local shape, rot = s[7], s[6]
		local extra = s[8]
		if shape then p.Shape = shape end
		local cf = CFrame.new(s[3][1], s[3][2], s[3][3])
		if rot then cf = cf * CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3])) end
		if extra then cf = cf * CFrame.Angles(math.rad(extra[1]), math.rad(extra[2]), math.rad(extra[3])) end
		p.CFrame = turned and QUARTER * cf or cf
		p.Color = s[4]
		p.Material = s[5] or Enum.Material.Metal
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.Massless = true
		p.CastShadow = true
		p.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = grip, p
		weld.Parent = p
	end
	model:SetAttribute("PartBuilt", true)
	return model
end

-- Adds every missing model to ReplicatedStorage.Weapons. Returns the names added.
function WM.ensure()
	local RS = game:GetService("ReplicatedStorage")
	local folder = RS:FindFirstChild("Weapons")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Weapons"
		folder.Parent = RS
	end
	local added = {}
	for name in pairs(WM.Specs) do
		if not folder:FindFirstChild(name) then
			local m = WM.build(name)
			m.Parent = folder
			table.insert(added, name)
		end
	end
	table.sort(added)
	return added
end

return WM
