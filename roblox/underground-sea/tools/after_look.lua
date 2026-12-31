-- 12_after_the_look.lua: the repairs after the first look at the sea in the game (Dec 31). Built by tools/repairs.py. Edit mode, after 11; safe to run again.
-- 1 the scripts (air near black, haze behind the shapes, lamp light on the water) 2 cliff, hide and tower stone in large quiet pictures 3 the core's hall
-- 4 the Spine's lamps 5 wider pools of lamp light 6 the great fire 7 the pools of the Falls' Isle. Undo: the backup taken before the turn.
--@BASE
local SOURCES = {
	Below = [==[@DATA]==],
	BelowAir = [==[@AIR]==],
	BelowClient = [==[@CLIENT]==],
}
local CS = game:GetService("CollectionService")
local lib, home = ServerStorage.BelowLibrary, workspace.Below
local pieces, plates = lib.Pieces, lib.Surfaces
local MARK = "BelowAfterLook" -- what this script added; taken out first when it runs again
for _, d in CS:GetTagged(MARK) do d.Parent = nil end
local function added(d: Instance) CS:AddTag(d, MARK) end
local function plain(p: BasePart)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
end

-- 1 scripts
RS.Below.Source = SOURCES.Below
local air = RS:FindFirstChild("BelowAir") or Instance.new("ModuleScript")
air.Name, air.Source, air.Parent = "BelowAir", SOURCES.BelowAir, RS
game:GetService("StarterPlayer").StarterPlayerScripts.BelowClient.Source = SOURCES.BelowClient
log("scripts written")

-- 2 pictures laid by the world's own measure, not by the shape's: larger, and turned from tile to tile
local MS = game:GetService("MaterialService")
local LARGE = { cliff_big = { "BelowCliff", 150, Enum.MaterialPattern.Organic }, hide_big = { "BelowHide", 260, Enum.MaterialPattern.Organic }, tower_big = { "BelowTower", 44, Enum.MaterialPattern.Regular } }
for surface, l in LARGE do
	local from = plates[surface]:FindFirstChildOfClass("SurfaceAppearance")
	local v = MS:FindFirstChild(l[1]) or Instance.new("MaterialVariant")
	v.Name, v.BaseMaterial, v.StudsPerTile, v.MaterialPattern = l[1], Enum.Material.Slate, l[2], l[3]
	v.ColorMap, v.NormalMap = from.ColorMap, from.NormalMap
	v.Parent = MS
	log(("%s: %g studs a tile, asked %g"):format(l[1], v.StudsPerTile, l[2]))
end
local function wear(p: MeshPart, variant: string, colour: Color3?)
	local a = p:FindFirstChildOfClass("SurfaceAppearance")
	if a then a.Parent = nil end
	p.TextureID, p.Material, p.MaterialVariant, p.Color = "", Enum.Material.Slate, variant, colour or Color3.new(1, 1, 1)
end
local function tint(p: MeshPart, colour: Color3)
	local a = p:FindFirstChildOfClass("SurfaceAppearance")
	if a then a.Color = colour end
end
local RULES = { -- island, pattern of the part's name, what happens
	{ "RopeHarbour", "^rope%-harbour%.Basalt.*__rock$", function(p) wear(p, "BelowCliff", Color3.fromRGB(225, 232, 238)) end },
	{ "RopeHarbour", "^rope%-harbour%.BasaltBack__palette$", function(p) wear(p, "BelowCliff", Color3.fromRGB(225, 232, 238)) end },
	{ "RopeHarbour", "^rope%-harbour%.SlipRock__rock$", function(p) wear(p, "BelowCliff", Color3.fromRGB(225, 232, 238)) end },
	{ "Spine", "^spine%.Face.*__rock$", function(p) wear(p, "BelowCliff") end },
	{ "Spine", "__run$", function(p) tint(p, Color3.fromRGB(104, 109, 110)) end },
	{ "Spine", "__dung$", function(p) tint(p, Color3.fromRGB(120, 122, 118)) end },
	{ "HalfwayRock", "^Tower__tower$", function(p) wear(p, "BelowTower") end },
	{ "CoreHall", "__holder$", function(p) wear(p, "BelowHide", Color3.fromRGB(@HIDE)) end },
	{ "CoreHall", "__core_fire$", function(p) -- deeper, so that the veins show and nothing burns out to white
		local a = p:FindFirstChildOfClass("SurfaceAppearance")
		if a then a.EmissiveTint, a.EmissiveStrength = Color3.fromRGB(255, 122, 50), 0.95 end
	end },
	{ "CoreHall", "^FarWater$", function(p) p.Color, p.Reflectance = Color3.fromRGB(5, 5, 6), 0.05 end },
	{ "CoreHall", "^SeaFloor$", function(p) p.Color = Color3.fromRGB(4, 4, 5) end },
}
for _, r in RULES do
	local n = 0
	for _, p in home["Below_" .. r[1]]:GetDescendants() do
		if p:IsA("BasePart") and string.find(p.Name, r[2]) then r[3](p) n += 1 end
	end
	log(("%s %s: %d"):format(r[1], r[2], n))
end

-- a new part of a piece, laid on a part of the same piece that stands in the world already
local function lay(placed: BasePart, was: BasePart, new: BasePart): BasePart
	local scale = placed.Size.X / was.Size.X
	local function grown(c: CFrame) return c - c.Position + c.Position * scale end
	local q = new:Clone()
	q.Size = new.Size * scale
	q.CFrame = placed.CFrame * grown(was.CFrame):ToObjectSpace(grown(new.CFrame))
	plain(q)
	q.Parent = placed.Parent
	added(q)
	return q
end

-- 3 the hall: lids for the eyes, a second crust before the fire
local lids, crusts = 0, 0
for _, p in home.Below_CoreHall:GetDescendants() do
	if p:IsA("MeshPart") then
		local k = string.match(p.Name, "^Eye(%d)__oldeye$")
		local i = string.match(p.Name, "^core%-hall%.Heat(%d)__core_fire$")
		if k then
			wear(lay(p, pieces["Eye" .. k][p.Name], pieces["Lid" .. k]["Lid" .. k .. "__hide_big"]) :: MeshPart, "BelowHide", Color3.fromRGB(@HIDE))
			lids += 1
		elseif i and pieces:FindFirstChild("Inner" .. i) then
			local q = lay(p, pieces["core-hall.Heat" .. i][p.Name], pieces["Inner" .. i]["Inner" .. i .. "__flow"]) :: MeshPart
			q.TextureID, q.Material, q.Color = "", Enum.Material.Slate, Color3.fromRGB(20, 12, 9)
			crusts += 1
		end
	end
end
log(("%d lids (5 wanted), %d pieces of the second crust (10 wanted)"):format(lids, crusts))

-- 4 the Spine: a lamp at the mooring and one where each part of the climb ends, so that the way up can be read from the water
local post, lamp = {}, {}
for _, p in home.Below_LampField:GetDescendants() do
	if p:IsA("BasePart") then
		if string.find(p.Name, "^LampPost__") then post[#post + 1] = p elseif string.find(p.Name, "^HangingLamp__") then lamp[#lamp + 1] = p end
	end
end
local foot = CFrame.new(3600 + 24.8, -3000 + 2, -3000 + 49.6) -- where that post stands
for _, at in { @SPINELAMPS } do
	local v = Vector3.new(at[1], at[2], at[3])
	local down = RaycastParams.new()
	down.FilterType, down.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { home.Below_Spine }
	local hit = workspace:Raycast(v + Vector3.new(0, 5, 0), Vector3.new(0, -14, 0), down)
	local to = CFrame.new(hit and hit.Position or v) * CFrame.Angles(0, at[4], 0)
	for _, list in { post, lamp } do
		for _, p in list do
			local q = p:Clone()
			q.CFrame = to * foot:ToObjectSpace(p.CFrame)
			plain(q)
			local l = q:FindFirstChildOfClass("PointLight")
			if l then l.Range, l.Brightness, l.Shadows = 52, 2.2, false end
			q.Parent = home.Below_Spine
			added(q)
		end
	end
end
log(("the Spine: %d posts, %d lamp parts each"):format(#post, #lamp))

-- 5 the lamps that are there light a wider pool; none is new and none throws more shadow than before
local WIDER = { "Tether", "LampField", "BellColumn", "Upright", "GiantsTools", "PaleBanks", "DriftLine", "FallsIsle", "HearthSpur" }
local n = 0
for _, name in WIDER do
	for _, l in home["Below_" .. name]:GetDescendants() do
		if l:IsA("PointLight") and l.Name == "Lamp" then
			local before = l:GetAttribute("RangeBefore") or l.Range
			l:SetAttribute("RangeBefore", before)
			l.Range, l.Brightness = math.min(before * 1.7, 60), 2
			n += 1
		end
	end
end
log(n .. " lamps light wider")

-- 6 fire: flames out of the engine's own pictures
local function flames(p: BasePart, size: number, rate: number, sparks: boolean)
	local f = Instance.new("ParticleEmitter")
	f.Name, f.Texture = "Flames", "rbxasset://textures/particles/fire_main.dds"
	f.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 176, 92)), ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 112, 36)), ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 30, 8)) })
	f.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.6), NumberSequenceKeypoint.new(0.3, size), NumberSequenceKeypoint.new(1, size * 0.15) })
	f.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.35), NumberSequenceKeypoint.new(0.7, 0.6), NumberSequenceKeypoint.new(1, 1) })
	f.Lifetime, f.Rate, f.Speed = NumberRange.new(0.6, 1.2), rate, NumberRange.new(size * 0.9, size * 1.6)
	f.SpreadAngle, f.RotSpeed, f.Rotation = Vector2.new(9, 9), NumberRange.new(-60, 60), NumberRange.new(0, 360)
	f.LightEmission, f.LightInfluence, f.EmissionDirection = 0.8, 0, Enum.NormalId.Top
	f.Parent = p
	added(f)
	if sparks then
		local s = Instance.new("ParticleEmitter")
		s.Name, s.Texture = "Sparks", "rbxasset://textures/particles/sparkles_main.dds"
		s.Color, s.Size = ColorSequence.new(Color3.fromRGB(255, 140, 56)), NumberSequence.new(0.35, 0.1)
		s.Lifetime, s.Rate, s.Speed, s.SpreadAngle = NumberRange.new(1.6, 3.2), 9, NumberRange.new(9, 17), Vector2.new(16, 16)
		s.Acceleration, s.Drag, s.LightEmission, s.LightInfluence, s.EmissionDirection = Vector3.new(1.5, 2, 0), 0.6, 1, 0, Enum.NormalId.Top
		s.Parent = p
		added(s)
	end
end
local hearth = Instance.new("Part") -- the bed of embers in the ring of stones
hearth.Name, hearth.Shape, hearth.Material, hearth.Color = "GreatFire", Enum.PartType.Cylinder, Enum.Material.Neon, Color3.fromRGB(150, 52, 20)
plain(hearth)
hearth.Size, hearth.CFrame = Vector3.new(0.5, 9.5, 9.5), CFrame.new(-5990, -3000 + 14.75, 4046) * CFrame.Angles(0, 0, math.rad(90))
hearth.Parent = home.Below_HearthSpur
added(hearth)
local seat = Instance.new("Part") -- upright, so that the flames rise
seat.Name, seat.Transparency, seat.Size, seat.CFrame = "GreatFireSeat", 1, Vector3.new(6, 0.5, 6), CFrame.new(-5990, -3000 + 15.6, 4046)
plain(seat)
seat.Parent = home.Below_HearthSpur
added(seat)
flames(seat, 9, 30, true)
local high = Instance.new("Attachment")
high.Position = Vector3.new(0, 26, 0)
high.Parent = seat
local glow = Instance.new("PointLight") -- the cave over the fire
glow.Name, glow.Color, glow.Range, glow.Brightness, glow.Shadows = "FireGlow", Color3.fromRGB(255, 150, 80), 60, 3, false
glow.Parent = high
for _, l in home.Below_HearthSpur:GetDescendants() do
	if l:IsA("PointLight") and l.Name == "Fire" then l.Range, l.Brightness, l.Color = 60, 4, Color3.fromRGB(255, 140, 64) end
end
local small = 0
for _, p in home:GetDescendants() do
	if p:IsA("BasePart") and p.Name == "ShoreFire__Glow" then flames(p, 2.2, 12, false) small += 1 end
end
log(("the great fire burns, %d shore fires have flames"):format(small))

-- 7 the pools: a film of water over lip and front, threads that run over, steam on every third
local wet, steam = 0, 0
for _, p in home.Below_FallsIsle:GetDescendants() do
	local k = p:IsA("MeshPart") and string.match(p.Name, "^Basin(%d)__sinter$")
	if k then
		local was, own = pieces["Basin" .. k][p.Name], pieces["Basin" .. k]
		local film, run = lay(p, was, own["Basin" .. k .. "__wet"]), lay(p, was, own["Basin" .. k .. "__run"])
		film.Material, film.Color, film.Transparency, film.Reflectance = Enum.Material.SmoothPlastic, Color3.fromRGB(26, 32, 31), 0.42, 0.1
		run.Material, run.Color, run.Transparency, run.Reflectance = Enum.Material.SmoothPlastic, Color3.fromRGB(116, 146, 148), 0.5, 0.05
		wet += 1
		if wet % 3 == 0 then
			local s = Instance.new("ParticleEmitter")
			s.Name, s.Texture, s.Color = "Steam", "rbxasset://textures/particles/smoke_main.dds", ColorSequence.new(Color3.fromRGB(70, 88, 94))
			s.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 7), NumberSequenceKeypoint.new(1, 19) })
			s.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.9), NumberSequenceKeypoint.new(1, 1) })
			s.Lifetime, s.Rate, s.Speed, s.SpreadAngle = NumberRange.new(5, 8), 1.4, NumberRange.new(1, 2.4), Vector2.new(20, 20)
			s.RotSpeed, s.Rotation, s.LightInfluence, s.EmissionDirection = NumberRange.new(-8, 8), NumberRange.new(0, 360), 0, Enum.NormalId.Top
			s.Parent = film
			added(s)
			steam += 1
		end
	end
end
log(("%d pools wet, %d steam"):format(wet, steam))
return done("AfterLook")
