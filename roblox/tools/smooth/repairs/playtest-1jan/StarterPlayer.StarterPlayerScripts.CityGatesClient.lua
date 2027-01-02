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
	["Vessina Sangrata"] = { ClockTime = 17.6, water = { Color = Color3.fromRGB(74, 20, 30), Transparency = 0.35 }, atmo = { Density = 0.22, Color = Color3.fromRGB(196, 170, 160), Decay = Color3.fromRGB(120, 76, 76), Haze = 0.8 },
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
-- Cities follow the real world clock (the owner's choice, 2026-12-16): when the sky system is
-- running, a city only adds its fog and tint on top of the time of day, through the sky's own
-- contribution hook, and never freezes the clock or the sun. Without the sky system (old places)
-- the full preset below is applied instead.
local skySystem: any = nil
local function sky(): any
	if skySystem == nil then
		local m = ReplicatedStorage:FindFirstChild("SkySystem")
		local ok, mod = false, nil
		if m and m:IsA("ModuleScript") then
			ok, mod = pcall(require, m)
		end
		-- an older sky without the contribution hook still owns the clock: the city then only tints
		skySystem = (ok and type(mod) == "table") and mod or false
	end
	return skySystem or nil
end
local cityTint: Color3? = nil
-- a city can colour the water in its canals (terrain water has one colour for the whole place;
-- the city space is far from the sea, so this never shows on the sea)
local waterSaved: { Color: Color3, Transparency: number }? = nil
local function applyPreset(city: string)
	local p = PRESETS[city]
	if not p then
		return
	end
	if p.water then
		local t = workspace.Terrain
		waterSaved = waterSaved or { Color = t.WaterColor, Transparency = t.WaterTransparency }
		t.WaterColor, t.WaterTransparency = p.water.Color, p.water.Transparency
	end
	local S = sky()
	if S then
		if p.atmo and S.setContribution then
			S.setContribution("City", {
				Density = (p.atmo.Density or 0) * 0.6, Haze = (p.atmo.Haze or 0) * 0.5, Offset = 0, Glare = 0,
				Color = p.atmo.Color, Weight = 10,
			})
		end
		local cc = colorCorrection()
		if cc and p.tint then
			cityTint = cityTint or cc.TintColor
			tween(cc, 3, { TintColor = p.tint })
		end
		return
	end
	-- tell the weather / day-night sky to stop writing the light while the city's preset holds it
	Lighting:SetAttribute("SkyOverride", true)
	local atmo, cc = atmosphere(), colorCorrection()
	-- keep the first snapshot: taking a second one while a city's light is up would save the city's
	-- light as the overworld's, and the overworld would never get its own light back
	saved = saved or {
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
	if waterSaved then
		workspace.Terrain.WaterColor, workspace.Terrain.WaterTransparency = waterSaved.Color, waterSaved.Transparency
		waterSaved = nil
	end
	local S = sky()
	if S then
		if S.setContribution then
			S.setContribution("City", nil)
		end
		local cc = colorCorrection()
		if cc and cityTint then
			tween(cc, 3, { TintColor = cityTint })
		end
		cityTint = nil
		return
	end
	local s = saved
	if not s then
		return
	end
	saved = nil
	Lighting:SetAttribute("SkyOverride", nil)
	tween(Lighting, 3, { Ambient = s.Ambient, OutdoorAmbient = s.OutdoorAmbient, Brightness = s.Brightness, ClockTime = s.ClockTime })
	local atmo, cc = atmosphere(), colorCorrection()
	if atmo and s.atmo then
		tween(atmo, 3, s.atmo)
	end
	if cc and s.tint then
		tween(cc, 3, { TintColor = s.tint })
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
local hopParams = RaycastParams.new()
hopParams.FilterType = Enum.RaycastFilterType.Exclude
local current: string? = nil
local opening = 0 -- counts up with every message about a city, so an old wait never opens a gate

-- The server has the city; has this machine? Waits until the street behind the inner gate lies here (at most
-- STREETS seconds), so the gate never opens onto nothing.
local STREETS, BEHIND = 12, { 20, 60, 110 }
local function waitForStreets(city: string, gate: string)
	local character = player.Character
	hopParams.FilterDescendantsInstances = { character :: any }
	local till = os.clock() + STREETS
	while os.clock() < till do
		-- the gatehouse itself may still be on its way, so it is looked up again each time
		local map = workspace:FindFirstChild("ElysiumMap")
		local houses = map and map:FindFirstChild("CityGatehouses")
		local home = houses and houses:FindFirstChild(city)
		local house = home and home:FindFirstChild(gate)
		local inner = house and house:FindFirstChild("Inner") :: BasePart?
		local way = house and house:FindFirstChild("ExitTrigger") or inner :: any
		local there = 0
		for _, far in ipairs(BEHIND) do
			if not inner then break end
			if workspace:Raycast(inner.Position + way.CFrame.LookVector * far + Vector3.new(0, 30, 0), Vector3.new(0, -80, 0), hopParams) then there += 1 end
		end
		if there == #BEHIND then return end
		task.wait(0.2)
	end
end
local dots: thread? = nil

-- [ElysiumBugfix] seamless gate crossing: the server sends how the gate's two courtyards relate
-- (delta); the character, or the horse with its rider, is moved by it in one step, keeping its
-- speed, and the camera moves with it, so nothing on screen jumps. If the far side has not
-- streamed in yet, wait for it (briefly) so nobody drops through an empty courtyard.
local function hop(delta: CFrame)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (char and hum and hrp) then
		return
	end
	local seat = hum.SeatPart
	local mount = seat and seat:FindFirstAncestorWhichIsA("Model")
	if mount == char then
		mount = nil
	end
	local mover: PVInstance = mount or char
	local root: BasePart = (mount and (mount.PrimaryPart or mount:FindFirstChild("HumanoidRootPart") :: BasePart?)) or hrp
	hopParams.FilterDescendantsInstances = { char, mount :: any }
	local waitUntil = os.clock() + 1.2
	while os.clock() < waitUntil do
		local p = delta * root.Position
		if workspace:Raycast(p + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), hopParams) then
			break
		end
		RunService.Heartbeat:Wait()
	end
	-- the ground in the two arches is not always equally high (a hillside on one side, a flat yard on the
	-- other): keep the height above the ground, or you would hang in the air for a moment or sink in
	local under = workspace:Raycast(root.Position, Vector3.new(0, -20, 0), hopParams)
	local there = delta * root.Position
	local floor = under and workspace:Raycast(there + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), hopParams)
	if under and floor then
		delta = CFrame.new(0, floor.Position.Y + under.Distance - there.Y, 0) * delta
	end
	local vel, spin = root.AssemblyLinearVelocity, root.AssemblyAngularVelocity
	local cam = workspace.CurrentCamera
	mover:PivotTo(delta * mover:GetPivot())
	root.AssemblyLinearVelocity = delta.Rotation * vel
	root.AssemblyAngularVelocity = delta.Rotation * spin
	cam.CFrame = delta * cam.CFrame
	cam.Focus = delta * cam.Focus
end

-- the city's name always leaves the screen: after the inner gate opens, and at the latest
-- TITLE_MAX seconds after it was shown, whatever happens in between
local TITLE_MAX = 9
local titleToken = 0
local function hideTitles(t: number)
	titleToken += 1
	hideText(title, t)
	hideText(subtitle, t)
end
local function showTitles(city: string)
	titleToken += 1
	local token = titleToken
	showText(title, string.upper(city), 1.2)
	showText(subtitle, SUBTITLE[city] or "", 1.6)
	task.delay(TITLE_MAX, function()
		if titleToken == token then
			hideTitles(1.5)
		end
	end)
end

event.OnClientEvent:Connect(function(kind: string, city: any, gate: string?, list: any)
	if kind == "hop" then
		if typeof(city) == "CFrame" then
			hop(city)
		end
		return
	end
	if kind == "fadeOut" then
		tween(fade, 0.4, { BackgroundTransparency = 0 })
	elseif kind == "gatehouse" and city then
		-- v2: no fade. The courtyard you arrive in is an exact copy of the one you rode into, so the
		-- hop is invisible; the city's name rises over it, and only if the city is still loading
		-- does a quiet line say the inner gate is opening.
		local ready = list == true
		setDoors(city, false, false)
		showTitles(city)
		fade.BackgroundTransparency = 1
		if dots then
			task.cancel(dots)
			dots = nil
		end
		if not ready then
			showText(status, "The inner gate is opening", 0.8)
			dots = task.spawn(function()
				local n = 0
				while true do
					task.wait(0.5)
					n = (n + 1) % 4
					status.Text = "The inner gate is opening" .. string.rep(".", n)
				end
			end)
		end
	elseif kind == "open" and city then
		opening += 1
		local mine = opening
		waitForStreets(city, gate or "")
		if opening ~= mine then return end -- left again meanwhile
		if dots then
			task.cancel(dots)
			dots = nil
		end
		current = city
		setDoors(city, true, true)
		hideText(status, 0.8)
		local token = titleToken
		task.delay(2.5, function()
			if titleToken == token then
				hideTitles(1.5)
			end
		end)
		applyPreset(city)
		pois = {}
		seen = {}
		for _, p in ipairs(list or {}) do
			table.insert(pois, { name = p.name, pos = p.pos, radius = p.radius, blurb = p.blurb })
		end
	elseif kind == "left" or kind == "abort" or kind == "reset" then
		opening += 1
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
		-- the city light eases back over three seconds instead of snapping, since no fade hides it now
		restoreLight()
		pois = {}
		hideTitles(0.3)
		hideText(status, 0.3)
		toastUntil = 0
		hideText(toastTitle, 0.3)
		hideText(toastText, 0.3)
		tween(fade, 0.8, { BackgroundTransparency = 1 })
	end
end)
