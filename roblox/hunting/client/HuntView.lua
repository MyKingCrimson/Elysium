--!strict
-- Purpose: what a hunt looks like in the world: signs, lines of prints, the bow in the hand, arrows, the moods of an animal.
-- Dependencies: HuntConfig, ObjectPool, CharacterLayers (arm poses), ElysiumUI, QualityService, GrassTrail (optional). Client only.
-- Public: signs(list), lines(from, list, print), cold(i), clear(), hush(on), bow(char, id, draw), arrow(from, to), mood(model, hints), step(dt).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Hunting")
local C = require(Shared:WaitForChild("HuntConfig")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local LAYERS = require(ReplicatedStorage:WaitForChild("CharacterLayers")) :: any
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local V = {}
local folder = Instance.new("Folder")
folder.Name = "HuntView"
folder.Parent = workspace

---------------------------------------------------------------------------
-- Prints: pressed flat into the earth. A fresh one is dark, sharp and wet with a pale lip; an old one has crumbled and holds leaves
---------------------------------------------------------------------------
local EARTH = { soil = Color3.fromHex("#2c2017"), pit = Color3.fromHex("#17100b"), lip = Color3.fromHex("#a08a66"), wet = Color3.fromHex("#8f9a94"), leaf = { Color3.fromHex("#6d5230"), Color3.fromHex("#7f6a3a") } }
-- toes of each kind of print: { x, z, width, length, turn }, a share of the middle of a mark; round them the damp soil they were pressed into
local MIDDLE = 0.62
local SHAPE = {
	hoof = { { -0.165, -0.02, 0.3, 0.78, 8 }, { 0.165, -0.02, 0.3, 0.78, -8 } },
	paw = { { 0, 0.2, 0.5, 0.4, 0 }, { -0.28, -0.14, 0.19, 0.27, -14 }, { 0, -0.3, 0.19, 0.28, 0 }, { 0.28, -0.14, 0.19, 0.27, 14 } },
	pad = { { -0.18, -0.2, 0.2, 0.48, 0 }, { 0.18, -0.2, 0.2, 0.48, 0 }, { 0, 0.3, 0.19, 0.26, 0 } },
	bird = { { 0, -0.1, 0.11, 0.78, 0 }, { -0.2, -0.16, 0.1, 0.5, -32 }, { 0.2, -0.16, 0.1, 0.5, 32 } },
}
local SOIL = { { 0, 0, 1.5, 1.55, 0 }, { 0.05, -0.05, 1.25, 1.35, 20 }, { -0.04, 0.04, 1.02, 1.15, -15 } }
local LEAVES = { { -0.12, 0.2, 0.3, 0.15, 35 }, { 0.2, -0.16, 0.26, 0.13, -50 } }
local pool = ObjectPool.new(function()
	local p = Instance.new("Part")
	p.Name = "Print"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	local g = UI.new("SurfaceGui", { Name = "Ground", Face = Enum.NormalId.Top, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, CanvasSize = Vector2.new(96, 96), LightInfluence = 1, MaxDistance = 90, ZIndexBehavior = Enum.ZIndexBehavior.Global, Parent = p })
	local function oval(name: string, z: number)
		local f = UI.new("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, ZIndex = z, Visible = false, Parent = g })
		UI.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f })
	end
	for i in SOIL do oval("Soil" .. i, 1) end
	for i = 1, 4 do
		oval("Lip" .. i, 2)
		oval("Pit" .. i, 3)
		oval("Wet" .. i, 4)
	end
	for i in LEAVES do oval("Leaf" .. i, 5) end
	return p
end, 40)

local function lay(f: any, s: { number }?, color: Color3, clear: number, grow: number, dz: number)
	f.Visible = s ~= nil and clear < 1
	if not s then return end
	f.Position, f.Size = UDim2.fromScale(0.5 + s[1] * MIDDLE, 0.5 + (s[2] + dz) * MIDDLE), UDim2.fromScale(s[3] * grow * MIDDLE, s[4] * grow * MIDDLE)
	f.Rotation, f.BackgroundColor3, f.BackgroundTransparency = s[5], color, clear
end
local function shape(p: any, kind: string, fresh: number)
	local toes, g = SHAPE[kind] or SHAPE.paw, p.Ground
	local sharp = fresh > 0.5
	for i, s in SOIL do lay(g["Soil" .. i], s, EARTH.soil, sharp and 0.5 or 0.75, 1, 0) end
	for i = 1, 4 do
		local s = toes[i]
		lay(g["Lip" .. i], s, EARTH.lip, sharp and 0.8 or 0.9, 1.08, 0.05)
		lay(g["Pit" .. i], s, EARTH.pit, sharp and 0.06 or 0.5, sharp and 1 or 1.08, 0)
		lay(g["Wet" .. i], s, EARTH.wet, sharp and 0.84 or 1, 0.3, if s then -0.2 * s[4] else 0) -- a hoof has two toes, a pad three
	end
	for i, s in LEAVES do lay(g["Leaf" .. i], s, EARTH.leaf[i], sharp and 1 or 0.1, 1, 0) end
end

-- the grass thread's module, once it is installed: blades bend round a print, and it knows where none can be left
local trailModule = ReplicatedStorage:FindFirstChild("GrassTrail")
local GRASS: any = trailModule and require(trailModule) or nil
local GRASS_ID = "hunt"

local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Exclude
local function put(at: Vector3, yaw: number, kind: string, fresh: number, size: number, bend: boolean?): any
	local ahead = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	local cf: CFrame?
	if bend and GRASS and GRASS.print then
		cf = GRASS.print(GRASS_ID, at, ahead, { Width = size * MIDDLE, Seconds = 90, Fresh = fresh })
		if not cf then return nil end -- stone keeps no print
	else
		ground.FilterDescendantsInstances = { folder, workspace:FindFirstChild("Creatures") :: any, game:GetService("Players").LocalPlayer.Character :: any }
		local hit = workspace:Raycast(at + Vector3.new(0, C.View.Ray, 0), Vector3.new(0, -C.View.Ray * 2, 0), ground)
		local pos, up = hit and hit.Position or at, hit and hit.Normal or Vector3.yAxis
		cf = CFrame.lookAt(pos, pos + (ahead - up * ahead:Dot(up)).Unit, up)
	end
	local p = pool:take() :: Part
	p.Size = Vector3.new(size, 0.05, size)
	p.CFrame = (cf :: CFrame) + (cf :: CFrame).UpVector * (C.View.Lift - 0.025) -- clear of the other flat layers on the ground
	shape(p, kind, fresh)
	p.Parent = folder
	return p
end

local shown: { { any } } = {} -- one list per line; before the first line, the sign itself
local beacons: { any } = {} -- the words over the signs you can walk to
local function drop(list: { any }?) for _, p in list or {} do pool:give(p) end end

function V.clear()
	for _, l in shown do drop(l) end
	table.clear(shown)
	if GRASS then GRASS.clear(GRASS_ID) end
	for _, b in beacons do b:Destroy() end
	table.clear(beacons)
end

-- the signs you can walk to (one, or two to choose from): a few prints crossing each other, a word above them, and what makes them different
-- each = { at, yaw, print, name?, fresh?, lasts?, deep?, strange? }
function V.signs(all: { any })
	V.clear()
	for n, s in all do
		local list = {}
		local size = C.View.PrintWide * (s.deep and 1.25 or 1)
		for i = 1, 4 do
			local p = put(s.at + Vector3.new(math.cos(i * 1.9) * 1.3, 0, math.sin(i * 1.9) * 1.3), s.yaw + math.sin(i * 2.4) * 0.5, s.print, 1, size, true)
			if p then table.insert(list, p) end
		end
		if #list == 0 then table.insert(list, put(s.at, s.yaw, s.print, 1, size)) end
		shown[n] = list
		local word = s.fresh and "Fresh prints" or s.strange and "Strange prints" or s.name and s.name .. " prints" or "Prints"
		local why = s.strange and "Nothing you know" or s.deep and "Deeper and older" or nil
		local b = UI.new("BillboardGui", { Size = UDim2.fromOffset(220, 46), StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 150, Adornee = list[1], Parent = folder })
		table.insert(beacons, b)
		UI.halo(UI.text("HudValue", word, { Size = UDim2.new(1, 0, 0, 26), TextXAlignment = Enum.TextXAlignment.Center, Parent = b }))
		if why then UI.halo(UI.text("Small", why, { Position = UDim2.fromOffset(0, 25), Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = UI.Color.InkSoft, Parent = b })) end
		if s.lasts then -- so long the animal is still out of breath
			local bar = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 30), Size = UDim2.fromOffset(110, 3), BackgroundColor3 = UI.Color.Ink, BorderSizePixel = 0, Parent = b })
			game:GetService("TweenService"):Create(bar, TweenInfo.new(s.lasts, Enum.EasingStyle.Linear), { Size = UDim2.fromOffset(0, 3) }):Play()
		end
	end
end

-- the lines leading off a sign. The true one is sharp, even and the grass lies bent along it; the others are old and wander
function V.lines(from: Vector3, list: { any }, kind: string)
	V.clear()
	local per = Quality.GetLevel() == 0 and math.ceil(C.View.Prints * 0.6) or C.View.Prints
	for i, l in list do
		local to, crisp = l[1] :: Vector3, l[2] == 1
		local way = (to - from) * Vector3.new(1, 0, 1)
		local dir = way.Unit
		local side, yaw = Vector3.new(-dir.Z, 0, dir.X), math.atan2(-dir.X, -dir.Z)
		local gap, prints = way.Magnitude / (per + 1), {}
		if crisp and GRASS then GRASS.set(GRASS_ID, { from, to }, { Width = 1.2, Seconds = 90 }) end
		for k = 1, per do
			local off = (k % 2 == 0 and 0.45 or -0.45) + (crisp and 0 or math.noise(k * 1.7, i) * 2.2)
			local p = put(from + dir * (gap * k + 1) + side * off, yaw + (crisp and 0 or math.noise(i, k * 2.3) * 1.2), kind, crisp and 1 or 0.3, C.View.PrintWide * (crisp and 1 or 0.85), crisp)
			if p then table.insert(prints, p) end
		end
		shown[i] = prints
	end
end
function V.cold(i: number)
	drop(shown[i])
	shown[i] = {}
end
-- the moment it looks for you: the grass about you stands still, until it feeds again
function V.hush(on: boolean)
	if GRASS and GRASS.hush then GRASS.hush(on and C.View.Hush[1] or 0, C.View.Hush[2]) end
end

---------------------------------------------------------------------------
-- The bow: built from parts, held in the left hand; the arms through CharacterLayers
---------------------------------------------------------------------------
local LOOK = {
	HuntingBow = { limb = "#6e4e33", grip = "#3d2b20", wood = Enum.Material.Wood, long = 1.05 },
	HornBow = { limb = "#cbb08a", grip = "#5b3d2a", wood = Enum.Material.SmoothPlastic, long = 1 },
	TuskBow = { limb = "#e2d6ba", grip = "#33251d", wood = Enum.Material.SmoothPlastic, long = 1.15 },
}
local RAISED = { LS = { 82, 0, -18 }, LE = { 6, 0, 0 }, LW = { -4, 0, 0 }, RS = { 62, 0, -32 }, RE = { 70, 0, 0 }, W = { 0, -24, 0 }, N = { 0, 20, 0 } }
local DRAWN = { LS = { 90, 0, -14 }, LE = { 2, 0, 0 }, LW = { -4, 0, 0 }, RS = { 88, 0, 34 }, RE = { 128, 0, 0 }, W = { 0, -42, 0 }, N = { 0, 38, 0 } }
local KEYS = { "LS", "LE", "LW", "RS", "RE", "W", "N" }

local bows: { [Model]: any } = {}
local function bit(m: Model, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, mat
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
	p.Parent = m
	return p
end
function V.build(id: string): (Model, { Part })
	local look = LOOK[id] or LOOK.HuntingBow
	local m = Instance.new("Model")
	m.Name = "HuntBow"
	local limb, grip = Color3.fromHex(look.limb), Color3.fromHex(look.grip)
	local hold = bit(m, Vector3.new(0.2, 0.7, 0.26), CFrame.new(), grip, Enum.Material.Leather)
	m.PrimaryPart = hold
	for _, s in { 1, -1 } do -- two limbs of three pieces, bending back to the string (+Z = towards the archer)
		local at = CFrame.new(0, 0.3 * s, 0)
		for k = 1, 3 do
			local len = 0.62 * look.long
			at *= CFrame.Angles(math.rad((k == 1 and 14 or k == 2 and 16 or -24) * s), 0, 0)
			bit(m, Vector3.new(0.18 - k * 0.025, len + 0.06, 0.16 - k * 0.025), at * CFrame.new(0, len / 2 * s, 0), limb, look.wood)
			at *= CFrame.new(0, len * s, 0)
		end
		m:SetAttribute(s == 1 and "Top" or "Low", at.Position)
	end
	local cords = {}
	for i = 1, 2 do cords[i] = bit(m, Vector3.new(0.03, 1, 0.03), CFrame.new(), Color3.fromHex("#d9ccb0"), Enum.Material.Fabric) end
	cords[3] = bit(m, Vector3.new(0.06, 0.06, 2.3), CFrame.new(), Color3.fromHex("#8a6a48"), Enum.Material.Wood) -- the arrow
	return m, cords
end
local function weld(hand: BasePart, m: Model): { Weld }
	local root, welds = m.PrimaryPart :: BasePart, {}
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			local w = Instance.new("Weld")
			w.Part0, w.Part1 = p == root and hand or root, p
			w.C0 = p == root and CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(-90), 0, 0) or root.CFrame:ToObjectSpace(p.CFrame)
			w.Parent = p
			table.insert(welds, w)
		end
	end
	return welds
end

-- id = nil puts it away; draw = nil, or the server time the draw began
function V.bow(char: Model, id: string?, draw: number?)
	local b = bows[char]
	if b and not b.gone and b.id ~= id then
		b.model:Destroy()
		for _, p in b.hidden do p.LocalTransparencyModifier = 0 end
		b.gone, b.model = true, nil
	end
	if not id then return end
	if not b or b.gone then
		local hand = char:FindFirstChild("LeftHand") :: BasePart?
		if not hand then return end
		local m, cords = V.build(id)
		weld(hand, m)
		m.Parent = char
		b = { id = id, model = m, cords = cords, w = b and b.w or 0, pull = 0, hidden = {} }
		for _, name in { "EquippedWeapon", "OffHandWeapon" } do -- what was in the hands waits out of sight
			local held = char:FindFirstChild(name)
			if held and held:GetAttribute("OffHand") ~= "sheath" then
				for _, d in held:GetDescendants() do if d:IsA("BasePart") then table.insert(b.hidden, d) end end
			end
		end
		bows[char] = b
	end
	if b.draw and not draw then b.empty = os.clock() + C.Bow.Cooldown * 0.6 end
	b.draw = draw
end

local function string_(b: any)
	local m = b.model
	local top, low = m:GetAttribute("Top") :: Vector3, m:GetAttribute("Low") :: Vector3
	local nock = Vector3.new(0, 0, top.Z + b.pull * 1.25)
	for i, tip in { top, low } do
		local cord = b.cords[i] :: BasePart
		local mid, len = (tip + nock) / 2, (tip - nock).Magnitude
		cord.Size = Vector3.new(0.03, len, 0.03)
		local w = cord:FindFirstChildOfClass("Weld") :: Weld
		w.C0 = CFrame.lookAt(mid, tip) * CFrame.Angles(math.rad(90), 0, 0)
	end
	local arrow = b.cords[3]
	arrow.Transparency = (b.empty or 0) > os.clock() and 1 or 0; -- an arrow always lies ready, but for the breath after a shot
	(arrow:FindFirstChildOfClass("Weld") :: Weld).C0 = CFrame.new(0.12, 0, nock.Z - 1.15)
end

local flying: { any } = {}
local arrows = ObjectPool.new(function() return bit(Instance.new("Model"), Vector3.new(0.08, 0.08, 2.4), CFrame.new(), Color3.fromHex("#8a6a48"), Enum.Material.Wood) end, 8)
function V.arrow(from: Vector3, to: Vector3)
	if #flying >= 8 or (to - from).Magnitude < 1 then return end
	local p = arrows:take()
	p.Anchored = true
	p.Parent = folder
	table.insert(flying, { part = p, from = from, to = to, at = 0, lasts = (to - from).Magnitude / C.Bow.Arrow })
end

---------------------------------------------------------------------------
-- Moods: one word over an animal that is being stalked
---------------------------------------------------------------------------
local moods: { [Model]: any } = {}
local WORDS = { feed = { "Walk", "InkSoft" }, rise = { "Stand still", "Alarm" }, listen = { "Stand still", "Alarm" } }
function V.mood(model: Model, show: boolean)
	local mood = show and model:GetAttribute("Mood") or nil
	local word = mood and WORDS[mood]
	local g = moods[model]
	if not word then
		if g then g.gui:Destroy() moods[model] = nil end
		return
	end
	if not g then
		local gui = UI.new("BillboardGui", { Size = UDim2.fromOffset(160, 26), StudsOffsetWorldSpace = Vector3.new(0, 4.2, 0), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 110, Adornee = model.PrimaryPart, Parent = folder })
		local t = UI.text("HudValue", "", { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = gui })
		UI.halo(t)
		g = { gui = gui, text = t }
		moods[model] = g
	end
	g.text.Text, g.text.TextColor3 = word[1], UI.Color[word[2]]
end

---------------------------------------------------------------------------
-- Each frame: only what is in a hand or in the air
---------------------------------------------------------------------------
function V.step(dt: number)
	local ease = 1 - math.exp(-14 * dt)
	for char, b in bows do
		b.w += ((b.gone and 0 or 1) - b.w) * ease
		b.pull += ((b.draw and not b.gone and 1 or 0) - b.pull) * (b.draw and 1 - math.exp(-6 * dt) or ease)
		local s = LAYERS.get(char)
		if not char.Parent or (b.gone and b.w < 0.02) then
			for _, k in KEYS do s.overW[k], s.over[k] = nil, nil end
			bows[char] = nil
			continue
		end
		for _, k in KEYS do
			local a, z = (RAISED :: any)[k], (DRAWN :: any)[k]
			local o = s.over[k] or { 0, 0, 0 }
			for i = 1, 3 do o[i] = a[i] + (z[i] - a[i]) * b.pull end
			s.over[k], s.overW[k] = o, b.w
		end
		if b.model then
			string_(b)
			for _, p in b.hidden do p.LocalTransparencyModifier = 1 end
		end
	end
	for i = #flying, 1, -1 do
		local f = flying[i]
		f.at += dt / f.lasts
		if f.at >= 1 then
			arrows:give(f.part)
			table.remove(flying, i)
		else
			f.part.CFrame = CFrame.lookAt(f.from:Lerp(f.to, f.at), f.to)
		end
	end
	for model in moods do if not model.Parent then V.mood(model, false) end end
end

return V
