--!strict
-- Purpose: what a hunt looks like in the world: signs, lines of prints, the bow in the hand, arrows, the moods of an animal.
-- Dependencies: HuntConfig, ObjectPool, CharacterLayers (arm poses), ElysiumUI, QualityService. Client only.
-- Public: sign(at, print, fresh), lines(from, list, print), cold(i), clear(), bow(char, id, draw), arrow(from, to), mood(model, hints), step(dt).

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
-- Prints: a dark mark on the ground and a small mark above the grass, so you follow them with your head up
---------------------------------------------------------------------------
local EARTH = Color3.fromHex("#2a201a")
-- toes of each kind of print: { x, z, width, length } on a mark one stud wide
local SHAPE = {
	hoof = { { -0.17, 0, 0.26, 0.8 }, { 0.17, 0, 0.26, 0.8 } },
	paw = { { 0, 0.2, 0.56, 0.44 }, { -0.28, -0.2, 0.2, 0.28 }, { 0, -0.34, 0.2, 0.28 }, { 0.28, -0.2, 0.2, 0.28 } },
	pad = { { -0.18, -0.2, 0.22, 0.5 }, { 0.18, -0.2, 0.22, 0.5 }, { 0, 0.3, 0.2, 0.26 } },
	bird = { { 0, -0.1, 0.12, 0.8 }, { -0.22, -0.2, 0.12, 0.5 }, { 0.22, -0.2, 0.12, 0.5 } },
}
local pool = ObjectPool.new(function()
	local p = Instance.new("Part")
	p.Name = "Print"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(1, 0.05, 1)
	local g = UI.new("SurfaceGui", { Name = "Ground", Face = Enum.NormalId.Top, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, CanvasSize = Vector2.new(64, 64), LightInfluence = 1, MaxDistance = 90, Parent = p })
	local b = UI.new("BillboardGui", { Name = "Mark", Size = UDim2.fromScale(0.75, 0.75), StudsOffsetWorldSpace = Vector3.new(0, 0.5, 0), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 75, Parent = p })
	for i = 1, 4 do
		for _, gui in { g, b } do
			local f = UI.new("Frame", { Name = "Toe" .. i, AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, Parent = gui })
			UI.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f })
		end
	end
	return p
end, 40)

local function shape(p: any, kind: string, strength: number)
	local toes = SHAPE[kind] or SHAPE.paw
	for _, gui in { p.Ground, p.Mark } do
		local mark = gui == p.Mark
		for i = 1, 4 do
			local f, s = gui["Toe" .. i], toes[i]
			f.Visible = s ~= nil
			if s then
				f.Position, f.Size = UDim2.fromScale(0.5 + s[1], 0.5 + s[2]), UDim2.fromScale(s[3], s[4])
				f.BackgroundColor3 = mark and UI.Color.Ink or EARTH
				f.BackgroundTransparency = mark and (1 - strength * 0.75) or (1 - strength * 0.85)
			end
		end
	end
end

local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Exclude
local function put(at: Vector3, yaw: number, kind: string, strength: number, size: number): any
	ground.FilterDescendantsInstances = { folder, workspace:FindFirstChild("Creatures") :: any, game:GetService("Players").LocalPlayer.Character :: any }
	local hit = workspace:Raycast(at + Vector3.new(0, C.View.Ray, 0), Vector3.new(0, -C.View.Ray * 2, 0), ground)
	local p = pool:take() :: Part
	local pos, up = hit and hit.Position or at, hit and hit.Normal or Vector3.yAxis
	local ahead = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	p.Size = Vector3.new(size, 0.05, size)
	p.CFrame = CFrame.lookAt(pos, pos + (ahead - up * ahead:Dot(up)).Unit, up) + up * 0.04
	shape(p, kind, strength)
	p.Parent = folder
	return p
end

local shown: { { any } } = {} -- one list per line; list 0 = the sign itself
local beacon: any = nil
local function drop(list: { any }?) for _, p in list or {} do pool:give(p) end end

function V.clear()
	for _, l in shown do drop(l) end
	table.clear(shown)
	if beacon then beacon:Destroy() beacon = nil end
end

-- a sign to walk to: a cluster of prints, and one word above it with how far it is
function V.sign(at: Vector3, kind: string, fresh: boolean?)
	V.clear()
	local list = {}
	for i = 1, 4 do table.insert(list, put(at + Vector3.new(math.cos(i * 1.9) * 1.6, 0, math.sin(i * 1.9) * 1.6), i * 1.3, kind, 1, 1)) end
	shown[#shown + 1] = list
	local p = list[1]
	beacon = UI.new("BillboardGui", { Size = UDim2.fromOffset(200, 34), StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 150, Adornee = p, Parent = folder })
	UI.halo(UI.text("HudValue", fresh and "Fresh sign" or "Prints", { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = fresh and UI.Color.Verdigris or UI.Color.Ink, Parent = beacon }))
end

-- the lines leading off a sign. The true one is crisp and even, the others blur and wander
function V.lines(from: Vector3, list: { any }, kind: string)
	V.clear()
	local per = Quality.GetLevel() == 0 and math.ceil(C.View.Prints * 0.6) or C.View.Prints
	for i, l in list do
		local to, crisp = l[1] :: Vector3, l[2] == 1
		local way = (to - from) * Vector3.new(1, 0, 1)
		local dir = way.Unit
		local side, yaw = Vector3.new(-dir.Z, 0, dir.X), math.atan2(-dir.X, -dir.Z)
		local gap, prints = way.Magnitude / (per + 1), {}
		for k = 1, per do
			local off = (k % 2 == 0 and 0.45 or -0.45) + (crisp and 0 or math.noise(k * 1.7, i) * 2.2)
			table.insert(prints, put(from + dir * (gap * k + 1) + side * off, yaw + (crisp and 0 or math.noise(i, k * 2.3) * 1.2), kind, crisp and 1 or 0.55, crisp and 1 or 0.85))
		end
		shown[i] = prints
	end
end
function V.cold(i: number)
	drop(shown[i])
	shown[i] = {}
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
	arrow.Transparency = b.draw and 0 or 1;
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
