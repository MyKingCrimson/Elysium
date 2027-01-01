-- PROTOTYPE, test copies only: the parts of the look tuned on Dec 24 that MistAwe does not do itself.
-- Reads client attributes on Lighting: MistAwe (switch), HazeF / OffF / DensF (final fog), AmbK, SunK, CamEye / CamAt / CamFov (photo camera).
-- Leaves its helpers in _G for photo sessions: mset, bank, glow, place, fair, fps.
local L = game:GetService("Lighting")
local RS = game:GetService("RunService")
local AS = game:GetService("AssetService")
local plr = game:GetService("Players").LocalPlayer
local MistAwe: any = require(game:GetService("ReplicatedStorage"):WaitForChild("MistAwe"))
local cam0 = Enum.RenderPriority.Camera.Value
local function on() return (L:GetAttribute("MistAwe") or 0) > 0.5 end

local function picture(n, f)
	local img = AS:CreateEditableImage({ Size = Vector2.new(n, n) })
	local b = buffer.create(n * n * 4)
	for y = 0, n - 1 do for x = 0, n - 1 do
		local c = (n - 1) / 2
		local r, g, bl, a = f(math.sqrt((x - c) ^ 2 + (y - c) ^ 2) / (n / 2), x / (n - 1), y / (n - 1))
		local i = (y * n + x) * 4
		buffer.writeu8(b, i, r) buffer.writeu8(b, i + 1, g) buffer.writeu8(b, i + 2, bl) buffer.writeu8(b, i + 3, math.clamp(a, 0, 1) * 255)
	end end
	img:WritePixelsBuffer(Vector2.zero, Vector2.new(n, n), b)
	return img
end
local function sm(a, b, x) local t = math.clamp((x - a) / (b - a), 0, 1) return t * t * (3 - 2 * t) end
-- bright heart, orange-red rim, soft red halo: the sun stays red and is still the brightest spot
local sunImg = picture(128, function(d)
	local e = d / 0.55
	local a = if e < 0.78 then 1 - 0.25 * (e / 0.78) ^ 2 elseif e < 1 then 0.75 else 0.55 * math.max(0, 1 - (d - 0.55) / 0.45) ^ 1.8
	local t = sm(0.35, 0.95, e)
	return 255 - 10 * t, 250 - 140 * t, 225 - 165 * t, a
end)
local glowImg = picture(128, function(d) return 255, 226, 172, math.max(0, 1 - d) ^ 1.7 end)
local bankImg = picture(128, function(_, u, v)
	local n = 0.5 + 0.55 * math.noise(u * 5, v * 1.6, 3.1) + 0.3 * math.noise(u * 13, v * 4, 7.7)
	-- fades upwards over its whole height, so it never ends in a band
	return 255, 255, 255, sm(0, 0.85, v) * (1 - sm(0.86, 1, v)) * sm(0, 0.25, u) * (1 - sm(0.75, 1, u)) * math.clamp(0.55 + 0.6 * n, 0, 1)
end)

local hearts = {}
task.spawn(function()
	local sky = plr:WaitForChild("PlayerGui"):WaitForChild("SkyBodies", 60)
	local giant = sky and sky:WaitForChild("RedGiant", 60)
	local line = giant and giant:WaitForChild("Skyline", 60)
	if not line then return end
	task.wait(6)
	for _, f in line:GetDescendants() do
		if f:IsA("Frame") and f:FindFirstChildOfClass("ImageLabel") then
			local l = Instance.new("ImageLabel")
			l.Name, l.BackgroundTransparency, l.AnchorPoint, l.Position = "SunHeart", 1, Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
			local s = (213 / 732) / 0.55
			l.Size, l.ImageContent, l.ZIndex, l.Visible = UDim2.fromScale(s, s), Content.fromObject(sunImg), 50, false
			l.Parent = f
			table.insert(hearts, l)
		end
	end
end)

local banks = {}
local function card(x, y, z, w, h, a, col, img, px)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Transparency = "MistBank", true, false, false, false, false, 1
	p.Size = Vector3.new(w, h, 0.05)
	local e = L:GetAttribute("CamEye") or workspace.CurrentCamera.CFrame.Position
	p.CFrame = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(e.X, y, e.Z))
	local g = Instance.new("SurfaceGui")
	g.Face, g.SizingMode, g.CanvasSize, g.LightInfluence, g.MaxDistance, g.Enabled = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.FixedSize, px, 0, 4000, false
	local l = Instance.new("ImageLabel")
	l.BackgroundTransparency, l.Size, l.ImageContent, l.ImageColor3, l.ImageTransparency = 1, UDim2.fromScale(1, 1), Content.fromObject(img), col, 1 - a
	l.Parent = g g.Parent = p p.Parent = workspace
	table.insert(banks, p)
	return p
end
_G.bank = function(x, y, z, w, h, a, col) return card(x, y, z, w, h, a, col, bankImg, Vector2.new(512, 128)) end
_G.glow = function(x, y, z, w, h, a, br) local p = card(x, y, z, w, h, a, Color3.new(1, 1, 1), glowImg, Vector2.new(256, 256)) p.SurfaceGui.Brightness = br or 3 return p end
_G.clearbanks = function() for _, p in banks do p:Destroy() end table.clear(banks) end

local glared, glare0, diffuse0 = false, 0, 0.6
RS:BindToRenderStep("MistAweExtra", cam0 + 6, function()
	local o = on() and L:GetAttribute("SkyOverride") ~= true
	local a = L:FindFirstChildOfClass("Atmosphere")
	if o then
		if a then
			local f = MistAwe.final()
			if not glared then glare0, diffuse0, glared = a.Glare, L.EnvironmentDiffuseScale, true end
			L.EnvironmentDiffuseScale = L:GetAttribute("EnvK") or f.FinalDiffuse -- the pink sky lit every shaded wall in the morning
			-- SkySystem changes its painted sky behind a short veil (haze up to 10): let that through, or the sky jumps
			local h = L:GetAttribute("HazeF") or f.FinalHaze
			a.Haze = h + (math.max(h, a.Haze) - h) * math.clamp((a.Haze - 2.6) / 2, 0, 1)
			a.Offset = L:GetAttribute("OffF") or f.FinalOffset
			a.Density = L:GetAttribute("DensF") or f.FinalDensity
			a.Glare = L:GetAttribute("GlareF") or f.FinalGlare
		end
		local k, c = L:GetAttribute("AmbK") or MistAwe.final().Ambient, L.Ambient
		L.Ambient = Color3.new(math.min(1, c.R * k), math.min(1, c.G * k), math.min(1, c.B * k))
	end
	if not o and glared and a then a.Glare, L.EnvironmentDiffuseScale, glared = glare0, diffuse0, false end
	local rays = L:FindFirstChild("SunRaysEffect") if rays then rays.Enabled = not o end
	local s = L:FindFirstChildOfClass("Sky") if s and o and s.SunAngularSize > 1 then s.SunAngularSize = 1 end -- never raised: SkySystem sets it anew every frame, 0 at a low red sun
	for _, l in hearts do l.Visible = o l.ImageTransparency = 1 - (L:GetAttribute("SunK") or 0.72) end
	for _, p in banks do if p.SurfaceGui.Enabled ~= o then p.SurfaceGui.Enabled = o end end
end)
RS:BindToRenderStep("MistAweCam", Enum.RenderPriority.Last.Value + 5, function()
	local e, t = L:GetAttribute("CamEye"), L:GetAttribute("CamAt")
	if e and t then
		local c = workspace.CurrentCamera
		c.CameraType, c.CFrame, c.FieldOfView = Enum.CameraType.Scriptable, CFrame.lookAt(e, t), L:GetAttribute("CamFov") or 60
		for _, g in plr.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and g.Name ~= "SkyBodies" then g.Enabled = g.Name == "LensFX" and not on() end
		end
	end
end)

-- meadow: greener, calmer, matt (SmoothPlastic mirrored the low sun and turned the grass white)
local before, after = {}, {}
local GROWN = 0.75 -- ground under grass is as dark as the grass, so gaps and the far end of the blades do not shine (told to the grass thread)
local function grows(p) -- the map's attribute "Ground" sits on the facet or on a folder above it
	local i = p
	while i and i ~= workspace do
		local kind = i:GetAttribute("Ground")
		if kind then return kind == "Grass" or kind == "Earth" end
		i = i.Parent
	end
	return false
end
local function want(c, groundPart)
	local h, s, v = c:ToHSV()
	if h <= 0.06 or h >= 0.45 or s <= 0.12 then return nil end
	local mix = if groundPart and h < 0.15 then 0.2 else 0.6 -- bare tan land keeps its own colour
	return c:Lerp(Color3.fromHSV(0.2, math.clamp(s + 0.06, 0, 0.48), v * 0.82), mix) -- olive, no lawn green; the grass uses the same rule
end
local function apply(p)
	if not on() or not p.Parent or p:GetAttribute("MeadowSkin") then return end -- painted by MeadowGround
	local c, o = p.Color, after[p]
	if o and math.abs(o.R - c.R) + math.abs(o.G - c.G) + math.abs(o.B - c.B) < 0.015 then return end
	local w = want(c, p:IsA("WedgePart"))
	if grows(p) then
		local h, sat, val = (w or c):ToHSV()
		w = Color3.fromHSV(h, sat, val * (L:GetAttribute("GroundK") or GROWN))
	end
	if w then before[p] = c after[p] = w p.Color = w p.Material = Enum.Material.Plaster after[p] = p.Color end
end
local function roots() local m = workspace:FindFirstChild("ElysiumMap") return { m and m:FindFirstChild("Ground") } end -- never the blades (ClientGrass): the grass colours itself
local hooks: { [Instance]: RBXScriptConnection } = {}
local function hook(p) if p:IsA("BasePart") and not hooks[p] and p.Name ~= "Flower" and p.Name ~= "GrassMotes" then hooks[p] = p:GetPropertyChangedSignal("Color"):Connect(function() apply(p) end) apply(p) end end
local function unhook(p) -- land that leaves takes everything along: else every facet ever met stays in memory
	local c = hooks[p]
	if c then c:Disconnect() end
	hooks[p], before[p], after[p] = nil, nil, nil
end
local hooked = false
_G.mset = function(want1)
	L:SetAttribute("MistAwe", if want1 then 1 else 0)
	local i = 0
	if not hooked then
		hooked = true
		for _, f in roots() do
			require(game:GetService("ReplicatedStorage"):WaitForChild("Arrivals")).parts(10, f, hook) -- before PaintedSurfaces, which keeps the colour it finds
			f.DescendantRemoving:Connect(unhook)
			for _, p in f:GetDescendants() do if p.Parent then hook(p) end i += 1 if i % 2500 == 0 then task.wait() end end
		end
	elseif want1 then
		for _, f in roots() do for _, p in f:GetDescendants() do if p:IsA("BasePart") and p.Name ~= "Flower" and p.Name ~= "GrassMotes" then apply(p) i += 1 if i % 2500 == 0 then task.wait() end end end end
	else
		for p, c in before do after[p] = nil if p.Parent then p.Color = c p.Material = Enum.Material.SmoothPlastic end i += 1 if i % 2500 == 0 then task.wait() end end
		table.clear(before)
	end
end
_G.fps = function(s) local n, w, t = 0, 0, os.clock() while os.clock() - t < s do local d = RS.RenderStepped:Wait() n += 1 w = math.max(w, d) end return string.format("%.1f/%.0fms", n / (os.clock() - t), w * 1000) end
_G.place = function(ex, ez, eh, px, pz, at, fov, top)
	local rp = RaycastParams.new() rp.FilterDescendantsInstances = { plr.Character }
	local function g(x, z) local h = workspace:Raycast(Vector3.new(x, top or 300, z), Vector3.new(0, -900, 0), rp) return h and h.Position.Y or 40 end
	local r = plr.Character.HumanoidRootPart r.Anchored = true
	local p = Vector3.new(px, g(px, pz) + 3.1, pz) r.CFrame = CFrame.lookAt(p, Vector3.new(at.X, p.Y, at.Z))
	L:SetAttribute("CamEye", Vector3.new(ex, g(ex, ez) + eh, ez)) L:SetAttribute("CamAt", at) L:SetAttribute("CamFov", fov)
end

-- the switch alone now moves the meadow too
L:GetAttributeChangedSignal("MistAwe"):Connect(function() _G.mset(on()) end)

-- Vessina's lit windows: half the glow while the look is on (critic), the old colour comes back with it off.
-- The walkable city streams into workspace.LiveCities, so windows are met as they arrive.
task.spawn(function()
	local live = workspace:WaitForChild("LiveCities")
	local LIT = { Color3.fromRGB(255, 196, 120), Color3.fromRGB(255, 176, 96) }
	local lit: { [BasePart]: Color3 } = {}
	local function show(p, c) p.Color = if on() then c:Lerp(Color3.fromRGB(74, 40, 30), 0.5) else c end
	local function add(p)
		if not p:IsA("BasePart") or p.Material ~= Enum.Material.Neon or lit[p] then return end
		if not p:FindFirstAncestor("Vessina Sangrata") then return end
		for _, c in LIT do if p.Color == c then lit[p] = c show(p, c) return end end
	end
	live.DescendantAdded:Connect(add)
	live.DescendantRemoving:Connect(function(p) lit[p] = nil end)
	for _, p in live:GetDescendants() do add(p) end
	L:GetAttributeChangedSignal("MistAwe"):Connect(function() for p, c in lit do show(p, c) end end)
end)

require(game:GetService("ReplicatedStorage"):WaitForChild("PlaceLook")).start() -- the towns with an hour of their own (was PlaceLight)

-- fairness: the low ground mist was thick on High and missing on Lowest, so Lowest saw more. Equal on every level, no tall puffs.
do
	local GM: any = require(game:GetService("ReplicatedStorage"):WaitForChild("GroundMist"))
	local QS: any = require(game:GetService("ReplicatedStorage"):WaitForChild("QualityService"))
	local own = {}
	for i = 0, 3 do own[i] = table.clone(GM.Quality[i]) end
	local function equal()
		for i = 0, 3 do
			local q = if on() then { Boxes = 7, MaxParticles = 110, Puffs = false } else own[i]
			for k, v in q do GM.Quality[i][k] = v end
		end
		local lv = QS.GetLevel()
		GM.setQuality((lv + 1) % 4) -- it only rebuilds when the level changes
		GM.setQuality(lv)
	end
	L:GetAttributeChangedSignal("MistAwe"):Connect(equal)
	equal()
end
