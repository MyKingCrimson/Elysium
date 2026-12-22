-- Elysium: Ringbearers — pickaxe models, one design per tier (shared, built on clients)
-- Put this ModuleScript in ReplicatedStorage.Craft, named "PickaxeModels".
--
-- P.build(itemId) -> Model built in grip space: the grip (PrimaryPart, invisible)
-- is at the origin, the handle runs along -Z, the head sits at the far end
-- and its points run along +Y / -Y, curving back toward the hand (+Z).
-- Used in the hand while mining (CraftAnim) and slung on the back when carried.
--
-- Tiers (CraftConfig.Mining.Pickaxes): 1 Copper, 2 Iron, 3 Steel, 4 Cold Iron,
-- 5 Mithral, 6 Adamantine, 7 Runed (magic placeholder). Superior grades and
-- better get a collar in the grade's colour.

local Craft = script.Parent
local D = require(Craft:WaitForChild("CraftData"))

local P = {}

local function hex(s) return Color3.fromHex(s) end

---------------------------------------------------------------------------
-- CONFIG: the look of each tier (studs, colours, materials)
--   length   handle length, grip to head
--   handle   { thickness, colour, material }
--   head     { eye size, colour, material, reflectance }
--   up/down  points: { length, thickness, curve (deg per segment), segments, taper }
--            down = false: a blunt hammer face instead
--   wraps    handle bands: { z (0..1 along the handle from the grip), colour, material, width }
--   glow     { colour, range } neon accents and a light
---------------------------------------------------------------------------
P.Looks = {
	[1] = { -- Copper: short, crude, a single point and a blunt back, patina, twine lashing
		length = 2.6,
		handle = { 0.26, hex("#8a6a42"), Enum.Material.WoodPlanks },
		head = { Vector3.new(0.42, 0.46, 0.46), hex("#c2733b"), Enum.Material.Metal, 0 },
		up = { 0.85, 0.26, 10, 2, 0.6 },
		down = false, blunt = Vector3.new(0.4, 0.34, 0.4),
		wraps = { { 0.95, hex("#b59a6a"), Enum.Material.Fabric, 0.28 } },
		patina = hex("#5f9e84"),
	},
	[2] = { -- Iron: the classic double pick, leather grip
		length = 3.0,
		handle = { 0.27, hex("#6b4a2e"), Enum.Material.Wood },
		head = { Vector3.new(0.44, 0.5, 0.5), hex("#6c6560"), Enum.Material.Metal, 0 },
		up = { 1.1, 0.26, 9, 2, 0.55 },
		down = { 1.05, 0.24, 9, 2, 0.55 },
		wraps = { { 0.12, hex("#5a3b24"), Enum.Material.Leather, 0.55 } },
	},
	[3] = { -- Steel: longer, polished, steel bands with rivets and a butt cap
		length = 3.2,
		handle = { 0.27, hex("#5a3e26"), Enum.Material.Wood },
		head = { Vector3.new(0.46, 0.52, 0.52), hex("#a3a9ae"), Enum.Material.Metal, 0.12 },
		up = { 1.25, 0.25, 11, 3, 0.5 },
		down = { 1.2, 0.24, 11, 3, 0.5 },
		wraps = {
			{ 0.1, hex("#2f2a26"), Enum.Material.Leather, 0.6 },
			{ 0.6, hex("#a3a9ae"), Enum.Material.Metal, 0.12 },
			{ 0.9, hex("#a3a9ae"), Enum.Material.Metal, 0.12 },
		},
		cap = hex("#a3a9ae"), rivets = true,
	},
	[4] = { -- Cold Iron: blue-grey, angular, a frost line down the head, dark stained haft
		length = 3.2,
		handle = { 0.28, hex("#3b2a1d"), Enum.Material.Wood },
		head = { Vector3.new(0.5, 0.56, 0.54), hex("#5f7a8a"), Enum.Material.Metal, 0.05 },
		up = { 1.3, 0.28, 6, 3, 0.4 },
		down = { 1.25, 0.27, 6, 3, 0.4 },
		wraps = {
			{ 0.08, hex("#1f2b33"), Enum.Material.Leather, 0.5 },
			{ 0.3, hex("#1f2b33"), Enum.Material.Leather, 0.08 },
			{ 0.45, hex("#1f2b33"), Enum.Material.Leather, 0.08 },
		},
		glow = { hex("#9fd8ff"), 0 }, cap = hex("#5f7a8a"),
	},
	[5] = { -- Mithral: slender, long sweeping points, pale ash haft, a faint shine
		length = 3.3,
		handle = { 0.24, hex("#d8c8a8"), Enum.Material.Wood },
		head = { Vector3.new(0.38, 0.44, 0.44), hex("#9fd3e6"), Enum.Material.Metal, 0.3 },
		up = { 1.5, 0.2, 13, 4, 0.45 },
		down = { 1.45, 0.19, 13, 4, 0.45 },
		wraps = { { 0.1, hex("#c7d8de"), Enum.Material.Fabric, 0.5 }, { 0.93, hex("#9fd3e6"), Enum.Material.Metal, 0.1 } },
		glow = { hex("#cfefff"), 4 }, cap = hex("#9fd3e6"),
	},
	[6] = { -- Adamantine: heavy and broad, dark green steel, gold collar, banded haft and spike pommel
		length = 3.4,
		handle = { 0.3, hex("#2a2420"), Enum.Material.Wood },
		head = { Vector3.new(0.6, 0.66, 0.62), hex("#3c6e52"), Enum.Material.Metal, 0.1 },
		up = { 1.4, 0.36, 8, 3, 0.45 },
		down = { 1.35, 0.34, 8, 3, 0.45 },
		wraps = {
			{ 0.08, hex("#3c6e52"), Enum.Material.Metal, 0.1 },
			{ 0.25, hex("#2a2420"), Enum.Material.Leather, 0.35 },
			{ 0.55, hex("#3c6e52"), Enum.Material.Metal, 0.1 },
			{ 0.92, hex("#c9a14a"), Enum.Material.Metal, 0.14 },
		},
		spike = hex("#3c6e52"), trim = hex("#c9a14a"),
	},
	[7] = { -- Runed: glacial glass head with glowing runes (magic placeholder)
		length = 3.4,
		handle = { 0.28, hex("#2c3e50"), Enum.Material.Wood },
		head = { Vector3.new(0.54, 0.6, 0.58), hex("#b8e6ff"), Enum.Material.Glass, 0.2 },
		up = { 1.45, 0.3, 10, 3, 0.4 },
		down = { 1.4, 0.29, 10, 3, 0.4 },
		wraps = { { 0.1, hex("#1b2633"), Enum.Material.Leather, 0.5 }, { 0.92, hex("#6fe0ff"), Enum.Material.Neon, 0.06 } },
		glow = { hex("#6fe0ff"), 8 }, runes = true, spike = hex("#b8e6ff"),
	},
}

---------------------------------------------------------------------------
local function part(model, size, cf, color, mat, name, refl)
	local p = Instance.new("Part")
	p.Name = name or "Part"
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.Metal
	p.Reflectance = refl or 0
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Anchored = false
	p.CastShadow = true
	p.Parent = model
	return p
end

local function cylZ(model, length, thick, cf, color, mat, name, refl)
	local p = part(model, Vector3.new(length, thick, thick), cf * CFrame.Angles(0, math.rad(90), 0), color, mat, name, refl)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- one point of the pick: segments that curve back toward the hand, tapering
local function point(model, head, sign, eyeHalf, spec, color, mat, refl, glow)
	local len, thick, curve, segs, taper = spec[1], spec[2], spec[3], spec[4], spec[5]
	local pos = Vector3.new(0, sign * eyeHalf, 0)
	local angle = 0
	local segLen = len / segs
	for i = 1, segs do
		angle += math.rad(curve)
		local dir = Vector3.new(0, sign * math.cos(angle), math.sin(angle))
		local k = 1 - (1 - taper) * (i - 1) / math.max(segs - 1, 1)
		local t = thick * k
		local cf = head * CFrame.new(pos + dir * segLen / 2) * CFrame.Angles(sign * angle, 0, 0)
		part(model, Vector3.new(t * 0.9, segLen + 0.04, t), cf, color, mat, "Point", refl)
		if glow and i == 1 then
			local g = part(model, Vector3.new(t * 0.95, segLen * 0.8, 0.04), cf * CFrame.new(0, 0, -t / 2 - 0.01), glow, Enum.Material.Neon, "Frost")
			g.Transparency = 0.35
		end
		pos += dir * segLen
	end
	-- the tip: a small sharp wedge
	local dir = Vector3.new(0, sign * math.cos(angle), math.sin(angle))
	local tipT = thick * taper * 0.7
	local tip = Instance.new("WedgePart")
	tip.Size = Vector3.new(tipT * 0.9, 0.28, tipT)
	tip.CFrame = head * CFrame.new(pos + dir * 0.13) * CFrame.Angles(sign * angle, 0, 0) * (sign < 0 and CFrame.Angles(math.pi, 0, 0) or CFrame.new())
	tip.Color = color:Lerp(Color3.new(1, 1, 1), 0.2)
	tip.Material = mat
	tip.Reflectance = refl or 0
	tip.CanCollide, tip.CanQuery, tip.CanTouch, tip.Massless = false, false, false, true
	tip.Name = "Tip"
	tip.Parent = model
end

-- The part-built pickaxe: the look of tiers without a mesh.
local function drawn(m, L, length)
	local hThick, hColor, hMat = L.handle[1], L.handle[2], L.handle[3]
	-- haft: a little behind the hand, up to the head
	cylZ(m, length + 0.5, hThick, CFrame.new(0, 0, -(length - 0.5) / 2), hColor, hMat, "Handle")
	for _, w in ipairs(L.wraps or {}) do
		local z = 0.3 - w[1] * (length - 0.1)
		local wrap = cylZ(m, w[4], hThick + 0.05, CFrame.new(0, 0, z), w[2], w[3], "Wrap")
		if w[3] == Enum.Material.Neon then wrap.Transparency = 0.2 end
	end
	if L.cap then cylZ(m, 0.14, hThick + 0.06, CFrame.new(0, 0, 0.5), L.cap, Enum.Material.Metal, "Cap") end
	if L.spike then
		local s = Instance.new("WedgePart")
		s.Size = Vector3.new(hThick * 0.8, hThick * 0.9, 0.35)
		s.CFrame = CFrame.new(0, 0, 0.72) * CFrame.Angles(0, math.pi, 0)
		s.Color, s.Material, s.Name = L.spike, Enum.Material.Metal, "Pommel"
		s.CanCollide, s.CanQuery, s.CanTouch, s.Massless = false, false, false, true
		s.Parent = m
	end
	-- head
	local head = CFrame.new(0, 0, -length)
	local eye, color, mat, refl = L.head[1], L.head[2], L.head[3], L.head[4]
	part(m, eye, head, color, mat, "Eye", refl)
	if L.trim then
		part(m, Vector3.new(eye.X + 0.06, 0.1, eye.Z + 0.06), head * CFrame.new(0, eye.Y / 2 - 0.06, 0), L.trim, Enum.Material.Metal, "Trim")
		part(m, Vector3.new(eye.X + 0.06, 0.1, eye.Z + 0.06), head * CFrame.new(0, -eye.Y / 2 + 0.06, 0), L.trim, Enum.Material.Metal, "Trim")
	end
	local glowColor = L.glow and L.glow[1]
	point(m, head, 1, eye.Y / 2, L.up, color, mat, refl, L.glow and glowColor)
	if L.down then
		point(m, head, -1, eye.Y / 2, L.down, color, mat, refl, L.glow and glowColor)
	else
		part(m, L.blunt, head * CFrame.new(0, -eye.Y / 2 - L.blunt.Y / 2 + 0.02, 0), color:Lerp(Color3.new(0, 0, 0), 0.15), mat, "Blunt", refl)
	end
	if L.patina then
		for i, off in ipairs({ Vector3.new(0.22, 0.1, 0.05), Vector3.new(-0.22, -0.08, -0.1), Vector3.new(0.2, 0.55, 0.12) }) do
			local f = part(m, Vector3.new(0.04, 0.12 + i * 0.03, 0.14), head * CFrame.new(off), L.patina, Enum.Material.SmoothPlastic, "Patina")
			f.Transparency = 0.2
		end
	end
	if L.rivets then
		for _, z in ipairs({ 0.6, 0.9 }) do
			local zz = 0.3 - z * (length - 0.1)
			for _, s in ipairs({ -1, 1 }) do
				local r = part(m, Vector3.new(0.07, 0.07, 0.07), CFrame.new(s * (hThick / 2 + 0.06), 0, zz), hex("#e1e4e6"), Enum.Material.Metal, "Rivet")
				r.Shape = Enum.PartType.Ball
			end
		end
	end
end

-- How each sculpted tool sits in the grip space above. Sculpted, the haft runs along +Y with the working ends along X;
-- hold = the height on that haft where the hand closes; side = the X direction that strikes.
local FITS = {
	Pickaxe = { side = -1 }, -- its hold follows from the length, see P.build
	Hammer = { hold = -0.5, side = 1 }, -- the flat face
	Hatchet = { hold = -0.55, side = -1 }, -- the bit
}

-- Puts the sculpted tool of an item into `model`, or returns false when its mesh is not in the place.
function P.sculpted(def, model, scale, hold)
	local module = game:GetService("ReplicatedStorage"):FindFirstChild("ItemModels")
	local fit
	local ok, mesh = pcall(function()
		local ItemModels = require(module)
		local name = ItemModels.nameFor(def)
		for kind, f in pairs(FITS) do
			if name and string.sub(name, 1, #kind) == kind then fit = f end
		end
		return fit and ItemModels.build(def) or nil
	end)
	if not (ok and mesh) then return false end
	local at = hold or fit.hold or 0
	local turn = CFrame.fromMatrix(Vector3.new(0, 0, at * scale), Vector3.yAxis * -fit.side, -Vector3.zAxis)
	for _, d in ipairs(mesh:GetChildren()) do
		if d:IsA("MeshPart") then
			d.CFrame = turn * (d.CFrame.Rotation + d.CFrame.Position * scale)
			d.Size *= scale
			d.Anchored, d.CastShadow = false, true
			d.Name = "Eye" -- what a tier's light and sparkle hang on
			d.Parent = model
		end
	end
	mesh:Destroy()
	return true
end

local HAFT, HAFT_BACK, BUTT = 2.83, 1.7, 0.5 -- pickaxe: butt to head; butt to its origin; how far the butt sticks out behind the hand
function P.build(itemId)
	local def = D.get(itemId)
	local pick = def and D.pickaxeOf(def)
	local tier = pick and pick.tier or 1
	local L = P.Looks[tier] or P.Looks[1]
	local m = Instance.new("Model")
	m.Name = "CraftTool"
	m:SetAttribute("Tier", tier)
	local grip = part(m, Vector3.new(0.3, 0.3, 0.3), CFrame.new(), Color3.new(), Enum.Material.Wood, "Grip")
	grip.Transparency = 1
	local length = L.length
	local hThick = L.handle[1]
	local head, eye = CFrame.new(0, 0, -length), L.head[1]
	local scale = (length + BUTT) / HAFT
	if not P.sculpted(def, m, scale, BUTT / scale - HAFT_BACK) then drawn(m, L, length) end
	if L.runes then
		for i, y in ipairs({ -0.16, 0, 0.16 }) do
			local r = part(m, Vector3.new(eye.X + 0.02, 0.05, i == 2 and 0.3 or 0.18), head * CFrame.new(0, y, 0), L.glow[1], Enum.Material.Neon, "Rune")
			r.Transparency = 0.1
		end
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkle.Rate = 6
		sparkle.Lifetime = NumberRange.new(0.4, 0.8)
		sparkle.Speed = NumberRange.new(0.2, 0.6)
		sparkle.Size = NumberSequence.new(0.12, 0)
		sparkle.Color = ColorSequence.new(L.glow[1])
		sparkle.LightEmission = 1
		sparkle.Parent = m:FindFirstChild("Eye")
	end
	if L.glow and L.glow[2] > 0 then
		local light = Instance.new("PointLight")
		light.Color = L.glow[1]
		light.Range = L.glow[2]
		light.Brightness = 0.8
		light.Parent = m:FindFirstChild("Eye")
	end
	-- grade collar (Superior and better)
	local grade = def and def.grade
	if grade == "Superior" or grade == "Masterwork" or grade == "Mythic" then
		local collar = cylZ(m, 0.12, hThick + 0.09, CFrame.new(0, 0, -length + eye.Z / 2 + 0.12), def.gradeColor, Enum.Material.Metal, "GradeCollar", 0.2)
		if grade == "Mythic" then
			collar.Material = Enum.Material.Neon
			collar.Transparency = 0.15
		end
	end
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and p ~= grip then
			local w = Instance.new("WeldConstraint")
			w.Part0 = grip
			w.Part1 = p
			w.Parent = p
		end
	end
	m.PrimaryPart = grip
	return m
end

return P
