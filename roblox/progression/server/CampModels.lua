--!strict
-- Purpose: what a camp is made of: the fire in its ring of stones, a trophy on a post, a flower in a pot, a banner. Plain stand-ins from a few parts.
-- Dependencies: ElysiumTheme (colours), CampConfig, AlchemyData (the pieces of a flower).
-- Public API: fire(at, truce) -> Model; post(model, at), pot(model, at, id, parts) -> added to a fire; banner(at) -> Model; meadow(at, studs, count) -> Model? (Where They Fell); lamp(char, root, numbers) -> Model, PointLight.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local N = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("CampConfig")) :: any
local T = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local CollectionService = game:GetService("CollectionService")
local SET = require(game:GetService("ServerScriptService"):WaitForChild("CampSet")) :: any -- the carved pieces, when they are there

local M = {}
local STONES, LOGS = 7, 3
local FIRE = N.Fire

local function folder(): Instance
	local f = workspace:FindFirstChild("Camps")
	if f then return f end
	local new = Instance.new("Folder")
	new.Name, new.Parent = "Camps", workspace
	return new
end
local function part(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, at, color, material
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function curve(list: { { number } }): NumberSequence
	local keys = {}
	for i, k in ipairs(list) do keys[i] = NumberSequenceKeypoint.new(k[1], k[2]) end
	return NumberSequence.new(keys)
end
local function burns(core: BasePart, name: string, color: ColorSequence)
	local n = FIRE[name]
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Texture, e.Color, e.Rate = name, n.texture, color, n.rate
	e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(n.life[1], n.life[2]), NumberRange.new(n.speed[1], n.speed[2]), Vector2.new(n.spread, n.spread)
	e.Rotation, e.RotSpeed = NumberRange.new(-n.turn, n.turn), NumberRange.new(-n.turn, n.turn)
	e.Size, e.Transparency = curve(n.size), curve(n.clear)
	e.LightEmission, e.LightInfluence, e.EmissionDirection = n.glow, n.lit, Enum.NormalId.Top
	e.Parent = core
end

function M.fire(at: Vector3, truce: boolean): Model
	local m = Instance.new("Model")
	m.Name = truce and "TruceFire" or "Campfire"
	local carved = SET.place(m, "Campfire", CFrame.new(at)) ~= nil
	for i = 1, carved and 0 or STONES do
		local turn = i / STONES * 2 * math.pi
		local size = Vector3.new(0.9, 0.55 + 0.1 * (i % 3), 0.7)
		part(m, "Stone", size, CFrame.new(at) * CFrame.Angles(0, turn, 0) * CFrame.new(0, size.Y * 0.35, 1.35) * CFrame.Angles(0.1 * (i % 2), 0.3 * (i % 3), 0), T.Sea.Finds.Metal, Enum.Material.Slate)
	end
	for i = 1, carved and 0 or LOGS do
		part(m, "Log", Vector3.new(0.35, 0.35, 1.9), CFrame.new(at) * CFrame.Angles(0, i / LOGS * math.pi, 0) * CFrame.new(0, 0.35, 0) * CFrame.Angles(0.25, 0, 0), T.Sea.Finds.Wood, Enum.Material.Wood)
	end
	-- other scripts look for this name: a blade is held in any fire (Red Iron)
	local core = part(m, "Flames", Vector3.new(FIRE.wide, 0.3, FIRE.wide), CFrame.new(at + Vector3.new(0, FIRE.up, 0)), T.Strike.Fire, Enum.Material.Neon)
	core.Transparency, core.CanQuery = 1, true
	local hot, cool = truce and T.Color.Ink or T.Strike.FireHot, truce and T.Color.Tide or T.Strike.Fire
	burns(core, "Flame", ColorSequence.new(hot, cool))
	burns(core, "Sparks", ColorSequence.new(hot, cool))
	burns(core, "Smoke", ColorSequence.new(T.Color.Fog))
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows, light.Parent = cool:Lerp(hot, FIRE.warm), N.Light, FIRE.power, false, core
	CollectionService:AddTag(core, "CampFlames") -- each client lets it flicker (CookScene)
	m.PrimaryPart = core
	m.Parent = folder()
	return m
end

local function wood(m: Instance, name: string, size: Vector3, at: CFrame): Part return part(m, name, size, at, T.Sea.Finds.Wood, Enum.Material.Wood) end
-- at: on the ground; the trophy looks at the fire. what: "Pelt" or "Heart"
function M.post(m: Model, at: Vector3, fire: Vector3, what: string?)
	local p = CFrame.lookAt(at, at + (at - fire) * Vector3.new(1, 0, 1)) -- its front is +Z
	local hung = what or "Pelt"
	if SET.has("TrophyPost") and SET.has(hung) then
		SET.place(m, "TrophyPost", p)
		SET.place(m, hung, p)
		return
	end
	wood(m, "Post", Vector3.new(0.3, 4.6, 0.3), p * CFrame.new(0, 2.3, 0))
	wood(m, "Arm", Vector3.new(1.7, 0.22, 0.22), p * CFrame.new(0, 4.1, 0))
	part(m, "Trophy", Vector3.new(1.4, 1.9, 0.14), p * CFrame.new(0, 3, 0.16), T.Sea.Finds.Metal, Enum.Material.Fabric)
end
-- the flower itself, from the same pieces as those in the grass
function M.pot(m: Model, at: Vector3, id: string, parts: { [string]: any })
	local p = CFrame.new(at + Vector3.new(-2.5, 0, 0))
	part(m, "Pot", Vector3.new(0.9, 0.5, 0.9), p * CFrame.new(0, 0.25, 0), T.Sea.Finds.Metal, Enum.Material.Slate)
	local flowers = require(ReplicatedStorage:WaitForChild("Alchemy"):WaitForChild("AlchemyData")) :: any
	for name, spec in pairs(parts) do
		local b = flowers.newPart(id, name, 1) :: BasePart
		b.Anchored, b.CanCollide, b.CanTouch, b.CanQuery = true, false, false, false
		b.CFrame = p * CFrame.new(spec.offset + Vector3.new(0, 0.45, 0))
		b.Parent = m
	end
end
-- the small lamp at somebody's belt; its light is named for LampService and BodyClient
function M.lamp(char: Model, root: BasePart, n: any): (Model, PointLight)
	local m = Instance.new("Model")
	m.Name = "BeltLamp"
	local at = root.CFrame * CFrame.new(1.05, -0.95, -0.35)
	local glass = part(m, "Glass", Vector3.new(0.26, 0.34, 0.26), at, Color3.fromRGB(n.colour[1], n.colour[2], n.colour[3]), Enum.Material.Neon)
	for _, up in ipairs({ 0.21, -0.21 }) do part(m, "Cap", Vector3.new(0.34, 0.09, 0.34), at * CFrame.new(0, up, 0), T.Sea.Finds.Metal, Enum.Material.Metal) end
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") then
			p.Massless, p.CastShadow = true, false
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = root, p, p
			p.Anchored = false
		end
	end
	local light = Instance.new("PointLight")
	light.Name, light.Color, light.Range, light.Brightness, light.Shadows, light.Parent = "BeltLight", glass.Color, n.range, n.power, false, glass
	m.Parent = char
	return m, light
end
-- a ring of the flowers of the fields around somebody who fell
function M.meadow(at: Vector3, studs: number, count: number): Model?
	local alchemy = ReplicatedStorage:FindFirstChild("Alchemy")
	local list = alchemy and alchemy:FindFirstChild("AlchemyFlowers")
	if not (alchemy and list) then return nil end
	local kinds = require(list) :: any
	local flowers = require(alchemy:WaitForChild("AlchemyData") :: any) :: any
	local m = Instance.new("Model")
	m.Name = "WhereTheyFell"
	for i = 1, count do
		local id = kinds.Order[(i - 1) % #kinds.Order + 1]
		local turn = i * 2.4 -- the golden angle: evenly spread without rows
		local p = CFrame.new(at) * CFrame.Angles(0, turn, 0) * CFrame.new(0, 0, studs * math.sqrt(i / count) * 0.95)
		for name, spec in pairs(kinds[id].parts) do
			local b = flowers.newPart(id, name, 1) :: BasePart
			b.Anchored, b.CanCollide, b.CanTouch, b.CanQuery, b.CastShadow = true, false, false, false, false
			b.CFrame = p * CFrame.new(spec.offset)
			b.Parent = m
		end
	end
	m.Parent = folder()
	return m
end
-- toward: the cloth shows its front there
function M.banner(at: Vector3, toward: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "Banner"
	local away = (at - toward) * Vector3.new(1, 0, 1)
	local p = CFrame.lookAt(at, at + (if away.Magnitude > 0.05 then away else Vector3.zAxis))
	if SET.has("Banner") and SET.has("BannerCloth") then
		m.PrimaryPart = SET.place(m, "Banner", p)
		SET.place(m, "BannerCloth", p, 1, T.Color.Blood)
		m.Parent = folder()
		return m
	end
	m.PrimaryPart = wood(m, "Pole", Vector3.new(0.25, 9, 0.25), p * CFrame.new(0, 4.5, 0))
	wood(m, "Yard", Vector3.new(2.6, 0.18, 0.18), p * CFrame.new(0, 8.3, 0))
	part(m, "Cloth", Vector3.new(2.3, 4.2, 0.1), p * CFrame.new(0, 6.1, 0.1), T.Color.Blood, Enum.Material.Fabric)
	m.Parent = folder()
	return m
end

return M
