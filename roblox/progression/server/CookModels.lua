--!strict
-- Purpose: what stands over the fire while somebody cooks: a pot on a chain under three poles, or a roast on a spit; what each good turn changes in it; the ladle; the bowls in people's hands. Carved pieces where CampSet has them, else plain stand-ins from a few parts.
-- Dependencies: ElysiumTheme (colours), CookConfig (Scene: sizes, colours, what goes in), CampSet (PotRack, Spit, Ladle, Bowl).
-- Public API: kitchen(camp, at, toward, dish) -> Model (tag "CookPot"; attributes Turn, Goal, Spit: CookScene moves the ladle on each client); season(kitchen, dish, n, of); burnt(kitchen); served(kitchen) (the ladle goes); bowl(char, torso, dish) -> Model.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local K = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("CookConfig")) :: any
local T = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local SET = require(game:GetService("ServerScriptService"):WaitForChild("CampSet")) :: any
local S = K.Scene

local M = {}
local V, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local WOOD, METAL, FOOD = Enum.Material.Wood, Enum.Material.Metal, Enum.Material.SmoothPlastic
local UP = ANG(0, 0, rad(90)) -- a cylinder lies along its X: this stands it up

local function part(m: Instance, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material, shape: string?): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, at, color, material
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape == "Cylinder" then p.Shape = Enum.PartType.Cylinder end
	if shape == "Egg" then -- a ball part is always round: the mesh lets it be longer than it is high
		local s = Instance.new("SpecialMesh")
		s.MeshType, s.Parent = Enum.MeshType.Sphere, p
	end
	p.Parent = m
	return p
end
-- a pole between two points
local function rod(m: Instance, name: string, a: Vector3, b: Vector3, thick: number, color: Color3, material: Enum.Material): Part
	return part(m, name, V((b - a).Magnitude, thick, thick), CFrame.lookAt((a + b) / 2, b) * ANG(0, rad(90), 0), color, material, "Cylinder")
end
local function steam(from: BasePart, rate: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Rate, e.Lifetime, e.Speed = "Steam", rate, NumberRange.new(1.4, 2.4), NumberRange.new(1.2, 2)
	e.Texture, e.Color = "rbxasset://textures/particles/smoke_main.dds", ColorSequence.new(T.Color.Ink)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1.8) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.58), NumberSequenceKeypoint.new(1, 1) })
	e.SpreadAngle, e.EmissionDirection, e.LightInfluence, e.Parent = Vector2.new(14, 14), Enum.NormalId.Top, 0.6, from
	return e
end
local function colour(dish: any, done: number): Color3
	local look = K.look(dish)
	return Color3.fromHex(look.from):Lerp(Color3.fromHex(look.to), look.spit and done or S.Broth + (1 - S.Broth) * done)
end

-- the stew is painted brown already: a thin veil of the dish's colour, or brown on brown turns red
local function veil(c: Color3): Color3 return c:Lerp(Color3.new(1, 1, 1), S.Carved.veil) end
local function paint(m: Model, c: Color3)
	local painted = m:FindFirstChild("Stew") ~= nil
	for _, p in ipairs(m:GetChildren()) do
		if p.Name == "Food" then (p :: BasePart).Color = painted and c:Lerp(Color3.fromHex(S.Carved.broth), 0.75) or c elseif p.Name == "Stew" then SET.tint(p, veil(c)) end
	end
end
-- the broth and where the ladle goes round; down: how far under the rim, wide: of the broth
local function broth(m: Model, f: CFrame, dish: any, down: number, wide: number)
	local food = part(m, "Food", V(0.06, wide, wide), f * CF(0, S.Rim - down - 0.02, 0) * UP, colour(dish, 0), FOOD, "Cylinder")
	food.Reflectance = 0.06
	m:SetAttribute("Goal", f * V(0, S.Rim - down, 0))
	m:SetAttribute("Stir", S.Wide * 0.45)
end
local function hung(m: Model, f: CFrame, dish: any)
	if SET.place(m, "PotRack", f) then
		broth(m, f, dish, S.Carved.down, S.Carved.wide)
		SET.place(m, "Stew", f * CF(0, S.Rim - S.Carved.down - S.Carved.sunk, 0), S.Carved.stew, veil(colour(dish, 0))) -- under the broth; each good turn brings it up
		paint(m, colour(dish, 0))
		return
	end
	local iron, dark = T.Sea.Finds.Metal, T.Sea.Finds.Metal:Lerp(T.Color.Bg, 0.6)
	local top = f * V(0, S.Apex, 0)
	for _, turn in ipairs(S.Turned) do
		local foot = f * (ANG(0, rad(turn), 0) * V(0, 0, -S.Poles))
		rod(m, "Pole", foot, top + (top - foot).Unit * 0.5, 0.22, T.Sea.Finds.Wood, WOOD)
	end
	part(m, "Knot", V(0.3, 0.42, 0.42), CF(top - V(0, 0.12, 0)) * UP, T.Sea.Finds.Wood:Lerp(T.Color.Ink, 0.3), Enum.Material.Fabric, "Cylinder")
	rod(m, "Chain", top, f * V(0, S.Rim + 0.95, 0), 0.09, iron, METAL)
	for _, side in ipairs({ -1, 1 }) do rod(m, "Handle", f * V(0, S.Rim + 0.95, 0), f * V(side * S.Wide, S.Rim, 0), 0.08, iron, METAL) end
	-- the belly, narrower towards the fire
	for _, c in ipairs({ { 0.98, 0.2, 0.62 }, { 0.8, 0.22, 0.84 }, { 0.5, 0.42, 1 }, { 0.16, 0.3, 0.95 } }) do
		part(m, "Belly", V(c[2], S.Wide * 2 * c[3], S.Wide * 2 * c[3]), f * CF(0, S.Rim - c[1], 0) * UP, dark, METAL, "Cylinder")
	end
	for i = 1, 14 do
		part(m, "Lip", V(0.14, 0.16, S.Wide * 2 * math.sin(math.pi / 14) + 0.04), f * CF(0, S.Rim, 0) * ANG(0, i / 14 * 2 * math.pi, 0) * CF(S.Wide, 0, 0), iron, METAL)
	end
	broth(m, f, dish, 0, S.Wide * 1.9)
end
local function spit(m: Model, f: CFrame, dish: any)
	local big = dish.way == "feast" and 1.35 or 1
	local carved = SET.place(m, "Spit", f) ~= nil
	for _, side in ipairs(carved and {} or { -1, 1 }) do
		local foot = f * V(side * S.Forks, 0, 0)
		rod(m, "Fork", foot, f * V(side * S.Forks, S.Rim + 0.1, 0), 0.2, T.Sea.Finds.Wood, WOOD)
		for _, lean in ipairs({ -1, 1 }) do rod(m, "Prong", f * V(side * S.Forks, S.Rim, 0), f * V(side * S.Forks, S.Rim + 0.45, lean * 0.26), 0.13, T.Sea.Finds.Wood, WOOD) end
	end
	local bar = rod(m, "Bar", f * V(-S.Forks - 0.5, S.Rim + 0.2, 0), f * V(S.Forks + 0.5, S.Rim + 0.2, 0), 0.1, T.Sea.Finds.Metal, METAL)
	if carved then bar.Transparency = 1 end -- still the axis the roast turns round
	-- a joint tied on the bar: broad at the shoulder, two legs pressed along it
	local at, c = f * CF(0, S.Rim + 0.2, 0), colour(dish, 0)
	part(m, "Food", V(1.5, 0.95, 0.9) * big, at, c, FOOD, "Egg")
	part(m, "Food", V(0.95, 1.05, 1) * big, at * CF(-0.4 * big, 0.02, 0), c, FOOD, "Egg")
	for _, z in ipairs({ -1, 1 }) do
		part(m, "Food", V(0.95, 0.42, 0.4) * big, at * CF(0.62 * big, 0.06, z * 0.26 * big) * ANG(0, rad(z * 10), rad(-8)), c, FOOD, "Egg")
		part(m, "Bone", V(0.42, 0.13, 0.13) * big, at * CF(1.16 * big, -0.02, z * 0.33 * big) * ANG(0, rad(z * 10), rad(-8)), Color3.fromHex(S.Bone), FOOD, "Cylinder")
	end
	for _, x in ipairs({ { -0.66, 0.99 }, { -0.16, 1.03 }, { 0.4, 0.86 } }) do part(m, "String", V(0.07, x[2], x[2]) * big, at * CF(x[1] * big, 0.01, 0), Color3.fromHex(S.Bone), Enum.Material.Fabric, "Egg") end
	m:SetAttribute("Goal", at * V(0, 0.55 * big, 0))
	m:SetAttribute("Stir", 0.2)
	m:SetAttribute("Spit", true)
end

-- toward: where the cook sits. The camp takes it along when the fire goes out
function M.kitchen(camp: Instance, at: Vector3, toward: Vector3, dish: any, cook: Player?): Model
	local m = Instance.new("Model")
	m.Name = "Kitchen"
	local flat = (toward - at) * V(1, 0, 1)
	local f = CFrame.lookAt(at, at + (flat.Magnitude > 0.05 and flat or V(0, 0, -1)))
	if K.look(dish).spit then spit(m, f, dish) else hung(m, f, dish) end
	local goal = m:GetAttribute("Goal") :: Vector3
	local rest = goal + f.LookVector * 1.3 + V(0, 0.6, 0)
	if not SET.place(m, "Ladle", CF(goal), S.Carved.ladle) then
		rod(m, "Ladle", goal, rest, 0.11, T.Sea.Finds.Wood, WOOD)
		part(m, "Scoop", V(0.4, 0.26, 0.4), CF(goal), T.Sea.Finds.Metal, METAL, "Egg")
	end
	steam(m:FindFirstChild("Food") :: BasePart, S.Steam[1])
	m:SetAttribute("Turn", 0)
	m:SetAttribute("Cook", cook and cook.UserId or nil)
	CollectionService:AddTag(m, "CookPot")
	m.Parent = camp
	return m
end

-- one more good turn: deeper colour, more steam, and the next thing goes in
function M.season(m: Model, dish: any, n: number, of: number)
	local look = K.look(dish)
	local goal = m:GetAttribute("Goal") :: Vector3
	local c = colour(dish, n / of)
	paint(m, c)
	local stew = m:FindFirstChild("Stew") :: BasePart?
	if stew then -- up through the broth, most of it with the first turns
		local left = 1 - n / of
		stew.CFrame = CF(0, goal.Y + 0.02 * (1 - left) - S.Carved.sunk * left * left - stew:GetPivot().Position.Y, 0) * stew.CFrame
	end
	local e = m:FindFirstChild("Steam", true) :: ParticleEmitter?
	if e then
		e.Rate = S.Steam[1] + (S.Steam[2] - S.Steam[1]) * n / of
		e:Emit(6)
	end
	local put = look.puts[math.min(n, #look.puts)]
	if stew and S.Carved.has[put] then return end
	local what = S.In[put]
	for i = 1, look.spit and 5 or what.n do
		local a = (n * 1.7 + i) * 2.4 -- the golden angle: spread without rows
		local r = (look.spit and 0.3 or S.Wide * 0.72) * math.sqrt((i - 0.4) / what.n)
		local at = CF(goal) * ANG(0, a, 0) * CF(r, look.spit and 0.02 or 0.03, 0) * ANG(rad(12 * (i % 3 - 1)), a, rad(8))
		part(m, "Piece", V(what.size[1], what.size[2], what.size[3]) * (stew and S.Carved.piece or 1), at, Color3.fromHex(what.color or look.to):Lerp(T.Color.Ink, 0.08 * (i % 3)), FOOD, what.round and "Egg" or nil)
	end
end
-- the ladle is out of the cook's hand
function M.served(m: Model)
	for _, id in ipairs({ "Ladle", "Scoop" }) do
		local p = m:FindFirstChild(id)
		if p then p:Destroy() end
	end
end
function M.burnt(m: Model)
	paint(m, T.Color.Surface2)
	local e = m:FindFirstChild("Steam", true) :: ParticleEmitter?
	if e then e.Color, e.Rate = ColorSequence.new(T.Color.Fog), S.Steam[2] end
end

-- between both hands of somebody who sits; it goes with the body
function M.bowl(char: Instance, torso: BasePart, dish: any): Model
	local m = Instance.new("Model")
	m.Name = "MealBowl"
	local at = torso.CFrame * CF(S.Held[1], S.Held[2], S.Held[3]) * ANG(rad(S.Lean), 0, 0)
	local clay, food = Color3.fromHex(S.Clay), colour(dish, 1)
	local deep = S.Carved.meal
	if not SET.place(m, "Bowl", at) then
		deep = 0
		part(m, "Foot", V(0.16, 0.5, 0.5), at * CF(0, -0.2, 0) * UP, clay:Lerp(T.Color.Bg, 0.3), Enum.Material.Slate, "Cylinder")
		part(m, "Bowl", V(0.3, 0.84, 0.84), at * UP, clay, Enum.Material.Slate, "Cylinder")
	end
	local stew = SET.has("Bowl") and SET.place(m, "Stew", at * CF(0, 0.15 - deep + 0.03, 0), S.Carved.helping, veil(food))
	part(m, "Meal", V(0.05, 0.72, 0.72), at * CF(0, 0.15 - deep, 0) * UP, food, FOOD, "Cylinder")
	for i = 1, stew and 0 or 4 do part(m, "Piece", V(0.2, 0.13, 0.16), at * CF(0.2 * math.cos(i * 2.4), 0.19 - deep, 0.2 * math.sin(i * 2.4)) * ANG(0, i, 0.2), i == 4 and Color3.fromHex(S.In.herb.color) or food:Lerp(T.Color.Ink, 0.18), FOOD) end
	for _, p in ipairs(m:GetChildren()) do
		local b = p :: BasePart
		b.Massless, b.CastShadow = true, false
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = torso, b, b
		b.Anchored = false
	end
	steam(m:FindFirstChild("Meal") :: BasePart, S.Steam[1]).Size = NumberSequence.new(0.3, 0.8)
	m.Parent = char
	return m
end

return M
