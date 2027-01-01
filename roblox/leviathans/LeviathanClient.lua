--!strict
-- Purpose: what a sailor sees and reads of a hunt: her shape under the water, her question, the warning and its place on the water, and the panel of the sea's favour.
-- Dependencies: ElysiumUI, ElysiumTheme, Sea, SeaRender (optional: paints what is below); LeviathanBelow, GoddessScene, SeaFavour (texts), LeviathanRealms and LeviathanData beside this module; ReplicatedStorage.LeviathanRemotes.
-- Public: start(), toggle() opens or closes the favour panel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local Favour = require((script.Parent :: any):WaitForChild("SeaFavour")) :: any
local Data = require((script.Parent :: any):WaitForChild("LeviathanData")) :: any
local Realms = require((script.Parent :: any):WaitForChild("LeviathanRealms")) :: any
local Below = require((script.Parent :: any):WaitForChild("LeviathanBelow")) :: any
local bodyModule = (script.Parent :: any):FindFirstChild("LeviathanBody") -- comes with the models, may be missing
local Body = bodyModule and require(bodyModule) :: any
local Goddess = require((script.Parent :: any):WaitForChild("GoddessScene")) :: any

local CFG = {
	Key = "U", -- printed letter, like the other menus
	Rings = 6, -- places on the water shown at once
	Strip = { Long = 34, Least = 14, Most = 48, Fill = 0.62, Wide = 0.016, Clear = 0.35, Faint = 0.75 }, -- a place is a broken line of foam that rides the waves: studs per strip, how many, share that is line, width per stud of reach, how clear at the blow and when it appears
	Cold = Color3.fromHex("#A9D6DE"), -- her light is cold and pale, never gold
	Fade = 0.6,
	Shadow = { Seen = 3500, Deep = 150, Size = Vector3.new(260, 60, 1500), Speed = 45, Clear = 0.35 }, -- her shape circling a place she holds
	Paint = 0.1, -- seconds between two pictures of her under the water
	Dark = { Tint = Color3.fromHex("#5E8790"), Brightness = -0.32, In = 2.5, Out = 3 }, -- the sea while she holds you
	Width = 400, Height = 620,
}
local LINES = {
	hush = "The wind dies. Something under the sea knows you are here, and is pleased.",
	mark = "You came further than most. She has marked you.",
	shadow = "The water under the ship goes dark.",
	slack = "She is tired. Now, across.",
	carcass = "It is over. Say the words before the first cut.",
}
local ENDS = {
	letgo = "She lets you go. That is not approval. It is the absence of refusal.",
	escaped = "The sea lets go of you, for now. It remembers that you ran.",
	yielded = "She stops at his border. This water is the Storm Sovereign's, and she knows it.",
	taken = "The sea has your ship.",
	slain = "The water closes over her.",
}

local Client = {}
local ask: RemoteEvent
local line: TextLabel, under: TextLabel, offer: TextButton
local lineTill = 0
type Ring = { parts: { BasePart }, high: { number }, frames: { CFrame }, x: number, z: number, reach: number, till: number, born: number }
local rings: { Ring } = {}
local spare: { BasePart } = {}
local beat: RBXScriptConnection? = nil

---------------------------------------------------------------------- places on the water

local function follow()
	local t = workspace:GetServerTimeNow()
	for i = #rings, 1, -1 do
		local r = rings[i]
		if t >= r.till then
			for _, p in r.parts do
				p.Parent = nil
				table.insert(spare, p)
			end
			table.remove(rings, i)
		else
			local S, n = CFG.Strip, #r.parts
			local shown = math.clamp((t - r.born) / CFG.Fade, 0, 1)
			local near = math.clamp((t - r.born) / math.max(r.till - r.born, 0.1), 0, 1) -- it hardens until the blow falls
			local clear = 1 - (1 - (S.Faint + (S.Clear - S.Faint) * near)) * shown
			local step = 2 * math.pi / n
			for k = 1, n do
				r.high[k] = Sea.height(r.x + math.cos(k * step) * r.reach, r.z + math.sin(k * step) * r.reach, t)
			end
			local arc = step * r.reach
			for k = 1, n do
				local rise = math.atan((r.high[k % n + 1] - r.high[(k - 2) % n + 1]) / (2 * arc))
				r.frames[k] = CFrame.new(r.x + math.cos(k * step) * r.reach, r.high[k] + 0.5, r.z + math.sin(k * step) * r.reach) * CFrame.Angles(0, -k * step, 0) * CFrame.Angles(-rise, 0, 0)
				r.parts[k].Transparency = clear
			end
			workspace:BulkMoveTo(r.parts, r.frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	if line.Visible and os.clock() > lineTill then
		line.Visible, under.Visible = false, false
	end
	if #rings == 0 and not line.Visible and beat then
		beat:Disconnect()
		beat = nil
	end
end
local function wake()
	beat = beat or RunService.Heartbeat:Connect(follow)
end

local function ring(x: number, z: number, radius: number, seconds: number)
	if #rings >= CFG.Rings then
		rings[1].till = 0
		follow()
	end
	local S = CFG.Strip
	local n = math.clamp(math.ceil(2 * math.pi * radius / S.Long), S.Least, S.Most)
	local long, wide = 2 * math.pi * radius / n * S.Fill, math.clamp(radius * S.Wide, 0.6, 5)
	local parts = table.create(n)
	for k = 1, n do
		local p = table.remove(spare) or Instance.new("Part")
		p.Name, p.Material, p.Color = "SeaMark", Enum.Material.SmoothPlastic, CFG.Cold
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Size, p.Transparency = Vector3.new(wide, 0.4, long * (0.7 + 0.3 * math.abs(math.sin(k * 2.4)))), 1 -- foam is never even
		p.Parent = workspace
		parts[k] = p
	end
	local t = workspace:GetServerTimeNow()
	table.insert(rings, { parts = parts, high = {}, frames = {}, x = x, z = z, reach = radius, born = t, till = t + seconds })
	wake()
end

---------------------------------------------------------------------- the shadow over a place she holds

local shadows: { [string]: BasePart } = {}
local circling: RBXScriptConnection? = nil

local function circle(world: Folder)
	local cam = workspace.CurrentCamera
	local t, any = workspace:GetServerTimeNow(), false
	for _, id in Data.Order do
		local at = world:GetAttribute("Guard" .. id) :: Vector3?
		any = any or at ~= nil
		local p = shadows[id]
		local seen = at and cam and (Vector3.new(at.X, 0, at.Z) - cam.CFrame.Position).Magnitude < CFG.Shadow.Seen + at.Y
		if not seen then
			if p then
				p:Destroy()
				shadows[id] = nil
			end
		else
			local place = at :: Vector3
			if not p then
				p = Instance.new("Part")
				p.Name, p.Material, p.Color = "SeaShadow", Enum.Material.SmoothPlastic, Color3.new(0, 0, 0)
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
				p.Transparency = CFG.Shadow.Clear
				local mesh = Instance.new("SpecialMesh") -- a stretched sphere: long, soft, no edges
				mesh.MeshType, mesh.Parent = Enum.MeshType.Sphere, p
				p.Size, p.Parent = CFG.Shadow.Size, workspace
				shadows[id] = p
			end
			-- the server's clock places her, so every diver sees her in the same spot
			local a = t * CFG.Shadow.Speed / place.Y
			local x, z = place.X + math.cos(a) * place.Y, place.Z + math.sin(a) * place.Y;
			(p :: BasePart).CFrame = CFrame.new(x, Sea.height(x, z, t) - CFG.Shadow.Deep, z) * CFrame.Angles(0, -a, 0)
		end
	end
	if not any and circling then
		circling:Disconnect()
		circling = nil
	end
end

local function watchPlaces()
	local world = workspace:WaitForChild("Leviathans") :: Folder
	local function wakeShadows()
		circling = circling or RunService.Heartbeat:Connect(function()
			circle(world)
		end)
	end
	world.AttributeChanged:Connect(wakeShadows)
	wakeShadows()
end

---------------------------------------------------------------------- what the captain sees under the water

type Coming = { from: number, till: number }
local coming: { [number]: Coming } = {} -- leviathan id -> her next blow
local painted: { [string]: boolean } = {}

-- what shines gets a small Neon body just under the surface; the painter's light spot is only the glow round it
local LAMP_DEPTH, LAMP_SIZE = 20, 0.3 -- studs under the surface; share of the glow's radius
local lamps: { [string]: { BasePart } } = {}

local function shine(name: string, spots: { any }, t: number)
	local list, n = lamps[name] or {}, 0
	lamps[name] = list
	for _, s in spots do
		if s.light then
			n += 1
			local p = list[n]
			if not p then
				p = Instance.new("Part")
				p.Name, p.Shape, p.Material = "SeaLight", Enum.PartType.Ball, Enum.Material.Neon
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
				p.Parent = workspace
				list[n] = p
			end
			local size = math.max(s.radius * LAMP_SIZE * math.min(s.strength / 0.5, 1), 0.05)
			p.Size, p.Color = Vector3.new(size, size, size), Color3.fromHex(s.colour)
			p.CFrame = CFrame.new(s.x, math.max(s.y, Sea.level(s.x, s.z, t) - LAMP_DEPTH), s.z)
		end
	end
	for i = #list, n + 1, -1 do
		list[i]:Destroy()
		list[i] = nil
	end
	if n == 0 then
		lamps[name] = nil
	end
end

local function paint(world: Folder, render: any)
	local t = workspace:GetServerTimeNow()
	local seen: { [string]: boolean } = {}
	for _, model in world:GetChildren() do
		local back: { any }, zones: { [string]: any }, id = {}, {}, nil
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") then
				local n = string.match(p.Name, "^Back(%d+)$")
				if n then
					table.insert(back, { n = tonumber(n), at = p.Position })
				else
					zones[p.Name] = p.Position
				end
				id = p:GetAttribute("LeviathanId")
			end
		end
		table.sort(back, function(a, b)
			return a.n < b.n
		end)
		for i, b in back do
			back[i] = b.at
		end
		local blow = id and coming[id]
		local warn = blow and t < blow.till and math.clamp((t - blow.from) / math.max(blow.till - blow.from, 0.1), 0, 1) or 0
		local spots = Below.spots(string.match(model.Name, "^%a+") or "", back, zones, t, warn)
		if #spots > 0 then
			seen[model.Name], painted[model.Name] = true, true
			local water = {}
			for _, s in spots do
				if not s.lamp then
					table.insert(water, s)
				end
			end
			render.below(model.Name, water)
			shine(model.Name, spots, t)
		end
	end
	for name in painted do
		if not seen[name] then
			painted[name] = nil
			render.below(name, {})
			shine(name, {}, t)
		end
	end
end

local function watchBelow()
	local world = workspace:WaitForChild("Leviathans") :: Folder
	local module_ = Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("SeaRender", 30)
	local render = module_ and require(module_) :: any
	if not render or not render.below then
		return -- the clear water is not installed: only her real body shows
	end
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since >= CFG.Paint then
			since = 0
			if next(painted) or #world:GetChildren() > 0 then
				paint(world, render)
			end
		end
	end)
end

---------------------------------------------------------------------- words on the screen

local function say(text: string, small: string?, seconds: number)
	line.Text, under.Text = UI.styleText("Judgement", text), small or ""
	line.Visible, under.Visible = true, small ~= nil
	lineTill = os.clock() + seconds
	wake()
end

local on: { [string]: (...any) -> () } = {}
function on.stage(id, stage, kind, _ship, left, text)
	if Body then
		Body.stage(id, stage, kind)
	end
	local name = Data.Kinds[kind] and Data.Kinds[kind].name or ""
	offer.Visible = stage == "hush" or stage == "mark" or stage == "shadow" or stage == "measure"
	if stage == "measure" then
		say(text, name .. " is waiting for an answer.", math.min(left, 14))
	elseif stage == "hunt" then
		say(name, text, 5)
	else
		say(LINES[stage] or "", nil, 7)
	end
end
-- A border was crossed: the sign first, the name under it.
function on.realm(_id, kindId)
	local realm = kindId and Realms.List[kindId]
	if kindId == "Sovereign" then
		say(Realms.Sovereign.sign, Realms.Sovereign.name .. ". No leviathan hunts here.", 9)
	elseif realm then
		say(realm.sign, realm.name .. ". " .. Data.Kinds[kindId].name .. " holds these waters.", 9)
	end
end
-- The sea has begun to carry this one back from the end of the world.
function on.passage()
	say(Realms.Passage.sign, Realms.Passage.name .. ". " .. Realms.Passage.line, 9)
end
function on.windup(id, what, x, z, seconds, text, reach, ship, beam)
	if Body then
		Body.windup(id, what, x, z, seconds, ship, beam)
	end
	local t = workspace:GetServerTimeNow()
	coming[id] = { from = t, till = t + seconds }
	ring(x, z, reach, seconds)
	say(text, nil, seconds)
end
-- struck while swimming: the server took the blood, the body is ours to throw
function on.thrown(_id, x, y, z)
	local body = Players.LocalPlayer.Character
	local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.AssemblyLinearVelocity += Vector3.new(x, y, z)
	end
end
function on.broke(_id, zone)
	if zone ~= "heart" and zone ~= "throat" then
		UI.toast("leviathan", "Broken", "She is weaker there.", nil, 2)
	end
end
function on.words(_id, who)
	say("The words are spoken", who, 5)
end
function on.slain(_id, witnesses)
	if witnesses then
		say("Written in the Rolls of the Cradle", "Witnessed by " .. table.concat(witnesses, ", "), 8)
	end
end
function on.thunder(_id, x, _y, z)
	ring(x, z, 14, 0.8)
end
function on.reef(_id, x, z, seconds)
	ring(x, z, 45, seconds)
end
function on.ended(id, how)
	if Body then
		Body.ended(id)
	end
	coming[id] = nil
	offer.Visible = false
	if ENDS[how] then
		say(ENDS[how], nil, 7)
	end
end
-- Her blessing. Without her models in the place the sea goes dark and cold round the swimmer and the words carry it.
function on.blessing(_id, seconds, names)
	if Goddess.play(seconds) then
		task.delay(seconds * 0.62, function() -- when the light has reached you
			say("She gives you her leave.", #names > 0 and table.concat(names, ", ") or nil, seconds * 0.3)
		end)
		return
	end
	local dark = Instance.new("ColorCorrectionEffect")
	dark.Name, dark.TintColor, dark.Brightness = "SeaBlessing", Color3.new(1, 1, 1), 0
	dark.Parent = Lighting
	TweenService:Create(dark, TweenInfo.new(CFG.Dark.In), { TintColor = CFG.Dark.Tint, Brightness = CFG.Dark.Brightness }):Play()
	say("She has come to see who you are.", nil, seconds / 2)
	task.delay(seconds / 2, function()
		say("She gives you her leave.", #names > 0 and table.concat(names, ", ") or nil, seconds / 2)
	end)
	task.delay(seconds - CFG.Dark.Out, function()
		TweenService:Create(dark, TweenInfo.new(CFG.Dark.Out), { TintColor = Color3.new(1, 1, 1), Brightness = 0 }):Play()
	end)
	task.delay(seconds, function()
		dark:Destroy()
	end)
end
-- Blue fire: open places glow for a while. Parts carry `Open` from the server.
function on.reveal(_id, seconds)
	local marks = {}
	for _, p in game:GetService("CollectionService"):GetTagged("LeviathanZone") do
		if p:GetAttribute("Open") and #marks < 12 then
			local h = Instance.new("Highlight")
			h.FillColor, h.OutlineColor, h.FillTransparency, h.Adornee = CFG.Cold, CFG.Cold, 0.55, p
			h.Parent = p
			table.insert(marks, h)
		end
	end
	task.delay(seconds, function()
		for _, h in marks do
			h:Destroy()
		end
	end)
end

---------------------------------------------------------------------- the panel

local panel: Frame, step: TextLabel, points: TextLabel, dock: any
local rows: { [string]: { mark: TextLabel, button: any, use: any, on: boolean } } = {}
local open = false

function on.favour(_id, info, show)
	if not info then
		UI.setOverlay("Favour", open)
		return
	end
	step.Text = UI.styleText("Judgement", info.step)
	points.Text = info.owed and "She is waiting for you in deep water." or info.after and ("%d, the next step at %d"):format(info.points, info.after) or tostring(info.points)
	for _, b in info.list do
		local r = rows[b.id]
		r.on = b.on
		r.mark.Text = b.on and "Carried" or b.can and "Offered" or "Not yet"
		r.button.Visible = b.can
		if r.use then
			r.use.Visible = b.on
		end
	end
	if show and not open then
		open = true
		dock.show()
	end
end

local function build()
	local root = UI.screen("LeviathanUI", 12)
	line = UI.text("Judgement", "", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.14, 0), Size = UDim2.new(0.7, 0, 0, 40), TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, Visible = false, Parent = root })
	under = UI.text("Lede", "", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.14, 48), Size = UDim2.new(0.6, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Center, Visible = false, Parent = root })
	UI.halo(line)
	UI.halo(under)
	offer = UI.button("Give something to the sea", function()
		ask:FireServer("offer")
	end, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.8, 0), Size = UDim2.fromOffset(260, 38), Visible = false, Parent = root })

	panel = UI.panel({ Name = "Favour", Visible = false, Parent = root }, { frieze = true })
	UI.padding(panel, 20)
	dock = UI.dock(panel, "right", CFG.Width, CFG.Height)
	UI.text("Eyebrow", "The sea's favour", { Position = UDim2.fromOffset(0, 8), Parent = panel })
	step = UI.text("Judgement", "Unmet", { Position = UDim2.fromOffset(0, 26), Parent = panel })
	points = UI.text("Small", "", { Position = UDim2.fromOffset(0, 64), Parent = panel })
	UI.button("Give to the sea", function()
		ask:FireServer("offer")
	end, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 26), Size = UDim2.fromOffset(150, 34), Parent = panel })
	local list = UI.new("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 96), Size = UDim2.new(1, 0, 1, -96), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4,
		AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = panel,
	})
	UI.list(list, 6)
	local whose: string? = nil
	for i, b in Favour.List do
		if b.whose and b.whose ~= whose then -- a heading over each leviathan's three
			whose = b.whose
			local head = UI.new("Frame", { Size = UDim2.new(1, -8, 0, 60), BackgroundTransparency = 1, LayoutOrder = i * 2 - 1, Parent = list })
			UI.text("Eyebrow", Realms.List[b.whose].name, { Position = UDim2.fromOffset(0, 14), Parent = head })
			UI.text("CardTitle", b.whose, { Position = UDim2.fromOffset(0, 30), Parent = head })
		end
		local row = UI.new("Frame", { Size = UDim2.new(1, -8, 0, 78), BackgroundTransparency = 1, LayoutOrder = i * 2, Parent = list })
		UI.text("CardTitle", b.name, { Size = UDim2.new(1, -170, 0, 22), Parent = row })
		UI.text("Small", b.text, { Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, -170, 0, 38), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Parent = row })
		local mark = UI.text("Eyebrow", "Not yet", { Position = UDim2.fromOffset(0, 60), Size = UDim2.new(1, -170, 0, 14), Parent = row })
		local r: any = { mark = mark, on = false }
		r.button = UI.button("Carry", function()
			ask:FireServer("carry", b.id, not r.on)
		end, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(78, 32), Visible = false, Parent = row })
		if b.skill then
			r.use = UI.button("Use", function()
				ask:FireServer("use", b.id)
			end, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -84, 0, 0), Size = UDim2.fromOffset(78, 32), Visible = false, Parent = row })
		end
		rows[b.id] = r
	end
end

function Client.toggle()
	if open then
		open = false
		UI.setOverlay("Favour", false)
		dock.hide()
	elseif not UI.anyOverlay("Favour") then
		UI.setOverlay("Favour", true)
		ask:FireServer("panel") -- the panel opens with the answer
	end
end

function Client.start()
	local remotes = ReplicatedStorage:WaitForChild("LeviathanRemotes")
	ask = remotes:WaitForChild("Ask") :: RemoteEvent
	build()
	task.spawn(watchPlaces)
	task.spawn(watchBelow);
	(remotes:WaitForChild("Event") :: RemoteEvent).OnClientEvent:Connect(function(name: string, ...)
		local fn = on[name]
		if fn then
			fn(...)
		end
	end)
	UserInputService.InputBegan:Connect(function(input, taken)
		if taken then
			return
		end
		if UI.keyIs(input, CFG.Key) or (open and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB)) then
			Client.toggle()
		end
	end)
	-- F2 has a button for it too
	local g = _G :: any
	g.SeaFavourUI = Client
end

return Client
