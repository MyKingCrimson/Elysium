--!strict
-- Elysium: city gates, the player's side (LocalScript in StarterPlayerScripts).
--
-- Fades the screen on the way through a gate, shows the city's name while you wait in the
-- gatehouse, swings the gatehouse doors open when the server says the city is ready, gives
-- each city its own light (StormWall's storm, Kairos's green twilight...), and names each point of
-- interest the first time you walk up to it.
--
-- The inner doors are this player's own copies: the map holds invisible templates (tag
-- CityGateDoor, attributes City, Gate, Hinge = "L" or "R"), and each player shuts or opens their
-- copies, so someone still waiting never sees the doors open for someone else. Portcullis bars
-- use the same mechanism with Kind = "Lift" (and LiftHeight): they rise instead of swinging.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local event = ReplicatedStorage:WaitForChild("CityGateEvent") :: RemoteEvent

local SUBTITLE = {
	["Auramvale"] = "Where four roads cross and every knife is out",
	["Vessina Sangrata"] = "City of the Ten Houses, on the River of Wine",
	["Lumengard"] = "The bulwark that keeps the Wall standing",
	["Astorre City"] = "Two crowns, two bloods, one mountain",
	["Arrendell"] = "The Verdant Veil",
	["Siren's End"] = "Built on the bones of what it has killed",
	["StormWall"] = "Beneath the permanent sky",
	["The City of Kairos"] = "Every visitor is offered the Contract of Second Life",
}

-- light presets per city: only the values given are changed, and all are put back on leaving
local PRESETS = {
	["StormWall"] = { Ambient = Color3.fromRGB(60, 66, 90), OutdoorAmbient = Color3.fromRGB(70, 78, 104), Brightness = 0.8, ClockTime = 18.2,
		atmo = { Density = 0.48, Color = Color3.fromRGB(96, 104, 130), Decay = Color3.fromRGB(54, 60, 84), Haze = 3 }, tint = Color3.fromRGB(196, 206, 236) },
	-- Kairos: greyed green twilight all day (owner, Dec 17; colours in Theme.Sky.Kairos, light numbers as tuned in the place)
	["The City of Kairos"] = { Ambient = Theme.Sky.Kairos.Ambient, OutdoorAmbient = Theme.Sky.Kairos.OutdoorAmbient, Brightness = 2, ClockTime = 17.9,
		atmo = { Density = 0.34, Color = Theme.Sky.Kairos.Atmosphere, Decay = Theme.Sky.Kairos.Decay, Haze = 1.2 }, tint = Theme.Sky.Kairos.Tint },
	["Vessina Sangrata"] = { ClockTime = 17.6, atmo = { Density = 0.34, Color = Color3.fromRGB(200, 150, 150), Decay = Color3.fromRGB(120, 60, 70), Haze = 1.6 },
		tint = Color3.fromRGB(255, 232, 228) },
	["Siren's End"] = { Brightness = 1.6, atmo = { Density = 0.4, Color = Color3.fromRGB(170, 180, 190), Decay = Color3.fromRGB(90, 100, 110), Haze = 2.2 },
		tint = Color3.fromRGB(226, 234, 240) },
	["Arrendell"] = { atmo = { Density = 0.36, Color = Color3.fromRGB(190, 220, 200), Decay = Color3.fromRGB(110, 150, 130), Haze = 1.8 } },
}

---------------------------------------------------------------- screen
local gui = Instance.new("ScreenGui")
gui.Name = "CityGates"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 40
gui.Parent = player:WaitForChild("PlayerGui")

local fade = Instance.new("Frame")
fade.Size = UDim2.fromScale(1, 1)
fade.BackgroundColor3 = Theme.Color.Abyss
fade.BackgroundTransparency = 1
fade.BorderSizePixel = 0
fade.Parent = gui

-- text drawn straight on the world: the type style's font and size, ink, and the world halo
local function label(y: number, kind: string): TextLabel
	local t = Instance.new("TextLabel")
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, y)
	t.Size = UDim2.new(0.8, 0, 0, Theme.Type[kind].size + 8)
	t.BackgroundTransparency = 1
	Theme.worldLabel(t, kind)
	t.TextTransparency = 1
	t.Text = ""
	t.Parent = gui
	return t
end
local title = label(0.2, "RegionTitle")
local subtitle = label(0.2 + 0.065, "Lede")
local status = label(0.86, "Small")
local toastTitle = label(0.74, "Heading")
local toastText = label(0.74 + 0.045, "Small")
for _, l in ipairs({ subtitle, status, toastText }) do
	l.TextColor3 = Theme.Color.Ink -- no plate behind them: ink only
end

local function tween(obj: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?)
	local tw = TweenService:Create(obj, TweenInfo.new(t, style or Theme.Motion.Ease, Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local function showText(lbl: TextLabel, text: string, t: number)
	lbl.Text = text
	tween(lbl, t, { TextTransparency = 0 })
end
local function hideText(lbl: TextLabel, t: number)
	tween(lbl, t, { TextTransparency = 1 })
end

---------------------------------------------------------------- the player's own gatehouse doors
type Leaf = { part: BasePart, closed: CFrame, open: CFrame, city: string }
local leaves: { [BasePart]: Leaf } = {}
local localDoors = Instance.new("Folder")
localDoors.Name = "LocalGateDoors"
localDoors.Parent = workspace
local cityOpen: { [string]: boolean } = {}

local function addDoor(template: Instance)
	if not template:IsA("BasePart") or leaves[template] then
		return
	end
	local city = template:GetAttribute("City") :: string?
	if not city then
		return
	end
	local copy = template:Clone()
	copy:RemoveTag("CityGateDoor")
	copy.Transparency = (template:GetAttribute("ShownTransparency") :: number?) or 0
	copy.CanCollide = true
	copy.Anchored = true
	copy.Name = "GateDoorLeaf"
	local openCF: CFrame
	if template:GetAttribute("Kind") == "Lift" then
		-- a portcullis bar: rises straight up into the gate's lintel
		openCF = template.CFrame + Vector3.new(0, (template:GetAttribute("LiftHeight") :: number?) or 12, 0)
	else
		local w = template.Size.X
		local hinge = (template:GetAttribute("Hinge") :: string?) == "R" and 1 or -1
		-- swing inward (toward the city, the leaf's -Z side) about the hinge edge
		openCF = template.CFrame * CFrame.new(hinge * w / 2, 0, 0) * CFrame.Angles(0, math.rad(-hinge * 100), 0) * CFrame.new(-hinge * w / 2, 0, 0)
	end
	local leaf = { part = copy, closed = template.CFrame, open = openCF, city = city }
	copy.CFrame = cityOpen[city] and openCF or template.CFrame
	copy.Parent = localDoors -- made on this client, so only this player has it
	leaves[template] = leaf
	template.AncestryChanged:Connect(function()
		if not template:IsDescendantOf(workspace) and leaves[template] then
			leaves[template].part:Destroy()
			leaves[template] = nil
		end
	end)
end
for _, d in ipairs(CollectionService:GetTagged("CityGateDoor")) do
	addDoor(d)
end
CollectionService:GetInstanceAddedSignal("CityGateDoor"):Connect(addDoor)

local function setDoors(city: string, open: boolean, animate: boolean)
	cityOpen[city] = open
	for _, leaf in pairs(leaves) do
		if leaf.city == city then
			if animate then
				tween(leaf.part, 2.4, { CFrame = open and leaf.open or leaf.closed }, Enum.EasingStyle.Sine)
			else
				leaf.part.CFrame = open and leaf.open or leaf.closed
			end
		end
	end
end

---------------------------------------------------------------- city light
local saved: { [string]: any }? = nil
local function atmosphere(): Atmosphere?
	return Lighting:FindFirstChildOfClass("Atmosphere")
end
local function colorCorrection(): ColorCorrectionEffect?
	return Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
end
local function applyPreset(city: string)
	local p = PRESETS[city]
	if not p then
		return
	end
	-- tell the weather / day-night sky to stop writing the light while the city's preset holds it
	Lighting:SetAttribute("SkyOverride", true)
	local atmo, cc = atmosphere(), colorCorrection()
	saved = {
		Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime,
		atmo = atmo and { Density = atmo.Density, Color = atmo.Color, Decay = atmo.Decay, Haze = atmo.Haze } or nil,
		tint = cc and cc.TintColor or nil,
	}
	local props = {}
	for _, k in ipairs({ "Ambient", "OutdoorAmbient", "Brightness", "ClockTime" }) do
		if p[k] ~= nil then
			props[k] = p[k]
		end
	end
	tween(Lighting, 3, props)
	if atmo and p.atmo then
		tween(atmo, 3, p.atmo)
	end
	if cc and p.tint then
		tween(cc, 3, { TintColor = p.tint })
	end
end
local function restoreLight()
	local s = saved
	if not s then
		return
	end
	saved = nil
	Lighting:SetAttribute("SkyOverride", nil)
	Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.Brightness, Lighting.ClockTime = s.Ambient, s.OutdoorAmbient, s.Brightness, s.ClockTime
	local atmo, cc = atmosphere(), colorCorrection()
	if atmo and s.atmo then
		for k, v in pairs(s.atmo) do
			(atmo :: any)[k] = v
		end
	end
	if cc and s.tint then
		cc.TintColor = s.tint
	end
end

---------------------------------------------------------------- points of interest
type POI = { name: string, pos: Vector3, radius: number, blurb: string }
local pois: { POI } = {}
local seen: { [string]: boolean } = {}
local toastUntil = 0
local function toast(p: POI)
	showText(toastTitle, p.name, 0.6)
	showText(toastText, p.blurb, 0.6)
	toastUntil = os.clock() + 5
end
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.4 then
		return
	end
	acc = 0
	if toastUntil > 0 and os.clock() > toastUntil then
		toastUntil = 0
		hideText(toastTitle, 1)
		hideText(toastText, 1)
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp or #pois == 0 then
		return
	end
	for _, p in ipairs(pois) do
		if not seen[p.name] and (hrp.Position - p.pos).Magnitude < p.radius then
			seen[p.name] = true
			toast(p)
			break
		end
	end
end)

---------------------------------------------------------------- server messages
local current: string? = nil
local dots: thread? = nil

event.OnClientEvent:Connect(function(kind: string, city: string?, gate: string?, list: any)
	if kind == "fadeOut" then
		tween(fade, 0.4, { BackgroundTransparency = 0 })
	elseif kind == "gatehouse" and city then
		setDoors(city, false, false)
		title.Text = string.upper(city)
		subtitle.Text = SUBTITLE[city] or ""
		showText(title, title.Text, 1.2)
		showText(subtitle, subtitle.Text, 1.6)
		showText(status, "The gates are opening", 0.8)
		tween(fade, 1.2, { BackgroundTransparency = 1 })
		if dots then
			task.cancel(dots)
		end
		dots = task.spawn(function()
			local n = 0
			while true do
				task.wait(0.5)
				n = (n + 1) % 4
				status.Text = "The gates are opening" .. string.rep(".", n)
			end
		end)
	elseif kind == "open" and city then
		if dots then
			task.cancel(dots)
			dots = nil
		end
		current = city
		setDoors(city, true, true)
		hideText(status, 0.8)
		task.delay(2.5, function()
			hideText(title, 1.5)
			hideText(subtitle, 1.5)
		end)
		applyPreset(city)
		pois = {}
		seen = {}
		for _, p in ipairs(list or {}) do
			table.insert(pois, { name = p.name, pos = p.pos, radius = p.radius, blurb = p.blurb })
		end
	elseif kind == "left" or kind == "abort" or kind == "reset" then
		if dots then
			task.cancel(dots)
			dots = nil
		end
		if city then
			setDoors(city, false, false)
		end
		if current and kind ~= "abort" then
			setDoors(current, false, false)
			current = nil
		end
		restoreLight()
		pois = {}
		hideText(title, 0.3)
		hideText(subtitle, 0.3)
		hideText(status, 0.3)
		tween(fade, 0.8, { BackgroundTransparency = 1 })
	end
end)
