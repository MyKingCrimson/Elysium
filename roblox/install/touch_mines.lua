-- Purpose: second round of touches on the seven mines (Dec 31, evening), after finish_mines.lua: calmer Ruby entrance, dry floors,
--   no dark lumps in the Lead Cave, light on Emerald's trunk, sapphires clear of benches, soft seams of the turf, and no open sea inside mines.
-- Needs: ServerStorage.MineModels, ServerStorage.MineGroundBackup, workspace.ElysiumMap, the diving scripts. Run once in Edit (a second run changes nothing).
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ScriptEditorService = game:GetService("ScriptEditorService")
local models, kept = ServerStorage.MineModels, ServerStorage.MineGroundBackup
local map = workspace.ElysiumMap
local said = {}

-- 1. scripts: every change says how often its old text must stand there
local function patch(s: LuaSourceContainer, old: string, new: string)
	local source = s.Source
	if source:find(new, 1, true) then table.insert(said, s.Name .. ": already") return end
	local a, b = source:find(old, 1, true)
	if not a or source:find(old, b + 1, true) then error(s.Name .. ": the old text does not stand there once") end
	ScriptEditorService:UpdateSourceAsync(s, function(now) return now:sub(1, a - 1) .. new .. now:sub(b + 1) end)
	table.insert(said, s.Name .. ": changed")
end
-- the sea of the coast has no floor of its own: whoever walks below it in a mine was put to swimming, and drowned in the dry
patch(game.ServerScriptService.DiveService, "if not d.human.Sit and p.Y > -1500", 'if not player:GetAttribute("InCave") and not d.human.Sit and p.Y > -1500')
patch(ReplicatedStorage.Diving.DiveClient, "	if Sea.covers(p.X, p.Z) then\n		depth", '	if not player:GetAttribute("InCave") and Sea.covers(p.X, p.Z) then -- [ElysiumMines]\n		depth')
patch(ReplicatedStorage.Diving.DiveClient, "	if not Sea.covers(p.X, p.Z) then\n		leave()", '	if player:GetAttribute("InCave") or not Sea.covers(p.X, p.Z) then -- [ElysiumMines]\n		leave()')
local view = game.StarterPlayer.StarterPlayerScripts:FindFirstChild("MineView", true)
patch(view, "s.Color, s.Shadows = Color3.fromRGB(214, 226, 240), quality() >= 2",
	"local c = d.colour or { 214, 226, 240 }\n		s.Color, s.Shadows = Color3.fromRGB(c[1], c[2], c[3]), not d.soft and quality() >= 2")
patch(view, [==[
	if ok and B then return { ambient = B.Ambient, exposure = B.Exposure, shine = B.Shine, density = B.Density, haze = B.Haze, mist = B.Mist, far = B.MistFar } end
	local l = G.Join.Look
	return { ambient = rgb(l.ambient), exposure = l.exposure, shine = l.shine, density = l.density, haze = l.haze, mist = rgb(l.mist), far = rgb(l.far) }
end
]==], [==[
	local l = G.Join.Look
	local look = { ambient = rgb(l.ambient), exposure = l.exposure, shine = l.shine, density = l.density, haze = l.haze, mist = rgb(l.mist), far = rgb(l.far) }
	if ok and B then -- what the sea does not name keeps our own value: one missing name stopped all light in the mines
		for key, name in pairs({ ambient = "Ambient", exposure = "Exposure", shine = "Shine", density = "Density", haze = "Haze", mist = "Mist", far = "Far" }) do
			if B[name] ~= nil then look[key] = B[name] end
		end
	end
	return look
end
]==]) -- the sea's table has no density, haze or MistFar: the light loop stopped on the way down
local place = game.ServerScriptService:FindFirstChild("MinePlace", true)
patch(place, 'if root.Position.Y < -300 and not char:GetAttribute("Below") then', 'if (G.Joins[id] or root.Position.Y < -300) and not char:GetAttribute("Below") then')
patch(place, 'if root.Position.Y > -200 and char:GetAttribute("Below") then', 'if root.Position.Y > -200 and not G.Joins[id] and char:GetAttribute("Below") then')
local Data = ReplicatedStorage.Mines.Data
patch(Data.EmeraldCave, "angle = 24, e = 1.2 } }", "angle = 24, e = 1.2 }, { at = { 44, -13, 5 }, to = { 60, -25, 0 }, angle = 52, e = 1.9, colour = { 255, 232, 178 }, soft = true } }")
for _, v in ipairs({
	{ "103.462, -50, 25.225", "103.5, -50, 20.5" }, { "135.376, -50, -13.066", "132.4, -50, -8.6" }, { "106.791, -50, -25.652", "103.8, -50, -19.7" },
	{ "85.696, -50, -26.739", "88.7, -50, -20.7" }, { "87.848, -50, 25.907", "87.8, -50, 20.8" }, { "75.984, -50, 27.453", "73, -50, 20.8" },
	{ "131.091, -50.038, 28.945", "135.6, -50, 20.6" }, { "151.038, -30.194, -10.82", "148.4, -30.1, -11.4" },
}) do patch(Data.SapphireCave, "at = { " .. v[1] .. " }", "at = { " .. v[2] .. " }") end

-- 2. dry floors: the pictures had no roughness, so every lamp shone in them as in water
for _, v in ipairs(game:GetService("MaterialService"):GetDescendants()) do
	if v:IsA("MaterialVariant") and (v.Name == "MineFloor" or v.Name == "MineRock" or v.Name == "MineRockWarm") then v.RoughnessMap = "rbxassetid://85037591122543" end
end

-- 3. the lead that is mined has its own shape now; the dark lumps on the walls go
local lumps = kept:FindFirstChild("LeadLumps") or Instance.new("Folder")
lumps.Name, lumps.Parent = "LeadLumps", kept
for _, p in ipairs(models.LeadCave:GetDescendants()) do if p:IsA("BasePart") and p.Name:match("^LeadOre_vein") then p.Parent = lumps end end

-- 4. Ruby's standing entrance: crystals instead of neon, a warm light on the rock (undo: Was...)
local ruby = map.CaveEntrances.RubyCave
local gems = ruby:FindFirstChild("CV_ruby_C0", true)
if gems and gems.Material == Enum.Material.Neon then
	gems:SetAttribute("WasMaterial", "Neon")
	gems.Material, gems.Color, gems.Reflectance = Enum.Material.Glass, Color3.fromRGB(196, 136, 136), 0.04
	for _, l in ipairs(ruby:GetDescendants()) do
		if l:IsA("PointLight") and l.Color.G < 0.6 then
			l:SetAttribute("WasColor", l.Color)
			l.Color, l.Range, l.Brightness = Color3.fromRGB(255, 196, 140), 34, 1.5
		end
	end
end

-- 5. seams of the turf: its sheet drew a hard shadow, and lies a little lower than the ground round it. A narrow slope closes the step
for _, m in ipairs(models:GetChildren()) do
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("MeshPart") and (p.Name:match("^Turf") or m.Name == "EmeraldCave" and p.Name:match("^Land_")) then p.CastShadow = false end
	end
end
local spots = require(ReplicatedStorage.Mines.MineConfig:Clone()).Spots
local down = RaycastParams.new()
down.FilterType, down.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { map.Ground }
for site, step in pairs({ CoalCave = 10, EmeraldCave = 5 }) do
	local model, spot = models[site], spots[site]
	if model:FindFirstChild("Rim") then continue end
	local at = CFrame.new(spot[1], spot[2], spot[3]) * CFrame.Angles(0, spot[4] * math.pi / 2, 0)
	local ridge = model.Ridge:Clone()
	local holder = Instance.new("Model")
	ridge.Parent, holder.Parent = holder, workspace
	for _, p in ipairs(ridge:GetDescendants()) do if p:IsA("BasePart") then p.CFrame = at * p.CFrame end end
	local sheet = model.Turf_93
	local under = RaycastParams.new()
	under.FilterType, under.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { ridge }
	local function height(par: RaycastParams, p: Vector3, lift: number): Vector3?
		local w = at * p
		local h = workspace:Raycast(Vector3.new(w.X, w.Y + 150, w.Z), Vector3.new(0, -400, 0), par)
		return h and at:PointToObjectSpace(h.Position + Vector3.new(0, lift / math.max(h.Normal.Y, 0.3), 0))
	end
	local rim = Instance.new("Folder")
	rim.Name = "Rim"
	local c, hx, hz = sheet.Position, sheet.Size.X / 2, sheet.Size.Z / 2
	if math.abs(sheet.CFrame.RightVector.X) < 0.5 then hx, hz = hz, hx end
	for side = 0, 3 do
		local out = ({ Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis })[side + 1]
		local along = Vector3.new(math.abs(out.Z), 0, math.abs(out.X))
		local far, half = side < 2 and hx or hz, side < 2 and hz or hx
		local n = math.ceil(half * 2 / step)
		local nodes = {}
		for i = 0, n do
			local e = c + out * far + along * math.clamp(-half + i * half * 2 / n, -half + 0.3, half - 0.3)
			local o, s = height(down, e + out * 0.15, -0.04), height(under, e - out * 3.2, -0.2)
			nodes[i] = o and s and math.abs(o.Y - s.Y) < 5 and { o, s } or nil
		end
		for i = 0, n - 1 do
			local a, b = nodes[i], nodes[i + 1]
			if a and b then
				local o, s = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
				local t, w = ((b[1] - a[1]) + (b[2] - a[2])) / 2, s - o
				local up = t:Cross(w).Unit
				if up.Y < 0 then up = -up end
				local p = Instance.new("Part")
				p.Name, p.Size = "Rim", Vector3.new(t.Magnitude + 0.5, 0.3, w.Magnitude)
				p.CFrame = CFrame.fromMatrix((o + s) / 2 - up * 0.15, t.Unit, up)
				p.Color, p.Material, p.MaterialVariant = sheet.Color, sheet.Material, sheet.MaterialVariant
				p.Anchored, p.CanTouch, p.CastShadow = true, false, false
				p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
				p.Parent = rim
			end
		end
	end
	holder:Destroy()
	rim.Parent = model
	table.insert(said, site .. ": rim of " .. #rim:GetChildren())
end
-- 6. the gallery's end hangs open above the sea until the map's winch hall closes it: a fence of old timber
local way = models.AxholmGallery
if not way:FindFirstChild("MouthFence") then
	local fence = Instance.new("Folder")
	fence.Name = "MouthFence"
	fence:SetAttribute("Note", "Goes away when the winch hall closes the gallery's end")
	local function beam(size: Vector3, cf: CFrame)
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame = "Beam", size, CFrame.new(157, 0, 7.2) * cf
		p.Anchored, p.CanTouch = true, false
		p.Color, p.Material = Color3.fromRGB(92, 70, 50), Enum.Material.Wood
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = fence
	end
	for i, z in ipairs({ -4.4, 0.3, 4.3 }) do beam(Vector3.new(0.7, 9.4, 0.8), CFrame.new(-0.3, 4.5, z) * CFrame.Angles(math.rad(i * 3 - 5), 0, 0)) end
	for i, y in ipairs({ 1.8, 4.4, 7 }) do beam(Vector3.new(0.4, 1, 11), CFrame.new(-0.9, y, 0) * CFrame.Angles(math.rad(({ 4, -5, 3 })[i]), 0, 0)) end
	fence.Parent = way
end
return table.concat(said, "\n")
