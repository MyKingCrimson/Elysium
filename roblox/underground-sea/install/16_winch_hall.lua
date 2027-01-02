-- 16_winch_hall.lua: the way from the mines' gallery to the Rope Harbour: two rooms where carts are turned, seven pieces of gallery, the winch hall, the floor that rides. Built by tools/winch.py.
-- Edit mode, after 14; safe to run again. Needs ServerStorage.MineModels.GalleryRun (the mines' own) and the library.
-- Undo: _G.BelowUndo = true, then run again: the hall goes, the old cargo floor and the mines' fence come back.
-- shared head of every script of this turn
local ServerStorage, RS = game:GetService("ServerStorage"), game:GetService("ReplicatedStorage")
local report = {}
local function log(s) table.insert(report, s) print("[Below] " .. s) end
local function done(name)
	local rv = ServerStorage:FindFirstChild("BelowReport_" .. name) or Instance.new("StringValue")
	rv.Name, rv.Value, rv.Parent = "BelowReport_" .. name, os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n"), ServerStorage
	return rv.Value
end

local CS = game:GetService("CollectionService")
local SSS, Starter = game:GetService("ServerScriptService"), game:GetService("StarterPlayer").StarterPlayerScripts
local undo = _G.BelowUndo == true
_G.BelowUndo = nil
local SOURCES = {
	Module = [==[--!strict
-- Purpose: the cargo floor between the winch hall and the Rope Harbour: its numbers, and where it is at a moment (the same sum on server and client).
-- Dependencies: none. Public: .CONFIG, height(model, now) -> studs over the sea, moving(model, now) -> boolean, speed(model, now) -> studs a second, up(model) -> boolean
local W = {}
W.CONFIG = {
	Tag = "BelowWinch", -- the model that moves
	Sea = -3000,
	Top = 360, Bottom = 22.2, -- the planks: level with the hall's floor; on the winch stage
	Time = 20, -- seconds for the whole way
	Wait = 1.2, -- from the pull of the brake to the first inch
	Half = Vector3.new(19, 0, 14), Skin = 1.6, -- half the floor; how near its edge a person may stand while it moves
	Drum = 5.5, -- studs of rope for one radian of the drum
	Weight = 400, -- height of the counterweight's hook plus that of the floor
	See = 1200, -- farther off nothing is moved on this screen
	Reach = 9, -- of the brake
}
local C = W.CONFIG

-- share of the way after share t of the time: a slow start, an even middle, a slow end
local RAMP = 0.2
local function way(t: number): number
	local top = 1 / (1 - RAMP)
	if t < RAMP then return top * t * t / (2 * RAMP) end
	if t > 1 - RAMP then return 1 - top * (1 - t) ^ 2 / (2 * RAMP) end
	return top * (t - RAMP / 2)
end

local function share(m: Instance, now: number): number
	return math.clamp((now - math.abs((m:GetAttribute("Go") :: number?) or 1)) / C.Time, 0, 1)
end

-- one attribute for both, so no screen ever sees the new way with the old time: Go = the moment it starts, below zero on the way down
function W.up(m: Instance): boolean
	return ((m:GetAttribute("Go") :: number?) or 1) > 0
end

function W.height(m: Instance, now: number): number
	local up = W.up(m)
	local from, to = if up then C.Bottom else C.Top, if up then C.Top else C.Bottom
	return from + (to - from) * way(share(m, now))
end

function W.moving(m: Instance, now: number): boolean
	local t = share(m, now)
	return t > 0 and t < 1
end

function W.speed(m: Instance, now: number): number
	return (W.height(m, now + 0.05) - W.height(m, now - 0.05)) * 10
end

return W
]==],
	Server = [==[--!strict
-- Purpose: decides when the cargo floor of the winch hall goes up or down; every screen then moves it by the same clock (BelowWinch).
-- Dependencies: ReplicatedStorage.BelowWinch, workspace.Below.Below_WinchHall (install/16). Public: ServerStorage.BelowWinchHook:Invoke() sends it off (F2).
local RS = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local W = require(RS:WaitForChild("BelowWinch")) :: any
local C = W.CONFIG

local hall = workspace:WaitForChild("Below"):WaitForChild("Below_WinchHall", 30)
if not hall then return end
local moves = hall:WaitForChild("Moves") :: Model
local root = moves.PrimaryPart :: BasePart
local bar = hall:WaitForChild("Bar") :: BasePart -- across the open side of the hole while the floor is away
local home = root.CFrame.Rotation + Vector3.new(root.Position.X, 0, root.Position.Z)
local busy = false

local function rest(up: boolean)
	root.CFrame = home + Vector3.new(0, C.Sea + (if up then C.Top else C.Bottom) - root.Size.Y / 2, 0)
end
local function shut(closed: boolean)
	local at = bar:GetAttribute("Shut") :: CFrame
	bar.CanCollide = closed
	TweenService:Create(bar, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { CFrame = if closed then at else at + Vector3.new(0, 9, 0) }):Play()
end

moves:SetAttribute("Go", 1)
rest(true)
shut(false)

local function go(): boolean
	if busy then return false end
	busy = true
	local up = not W.up(moves)
	if not up then shut(true) end
	local start = workspace:GetServerTimeNow() + C.Wait
	moves:SetAttribute("Go", if up then start else -start)
	task.delay(C.Wait + C.Time, function()
		rest(up)
		if up then shut(false) end
		task.wait(0.5)
		busy = false
	end)
	return true
end

local function brake(holder: Instance, text: (boolean) -> string)
	local p = Instance.new("ProximityPrompt")
	p.ObjectText, p.ActionText = "The winch", text(true)
	p.KeyboardKeyCode, p.GamepadKeyCode = Enum.KeyCode.E, Enum.KeyCode.ButtonX
	p.MaxActivationDistance, p.RequiresLineOfSight, p.HoldDuration = C.Reach, false, 0.4
	p.Parent = holder
	p.Triggered:Connect(function(player)
		local char = player.Character
		local human = char and char:FindFirstChildOfClass("Humanoid")
		if human and human.Health > 0 then go() end
	end)
	moves:GetAttributeChangedSignal("Go"):Connect(function()
		p.ActionText = text(W.up(moves))
		p.Enabled = false
		task.delay(C.Wait + C.Time + 0.6, function() p.Enabled = true end)
	end)
end
brake(hall:WaitForChild("BrakeTop"), function(up) return if up then "Let the floor down" else "Bring the floor up" end)
brake(hall:WaitForChild("BrakeStage"), function(up) return if up then "Call the floor down" else "Send the floor up" end)
brake(moves:WaitForChild("Brake"), function(up) return if up then "Ride down" else "Ride up" end)

local hook = ServerStorage:FindFirstChild("BelowWinchHook") or Instance.new("BindableFunction")
hook.Name, hook.Parent = "BelowWinchHook", ServerStorage
hook.OnInvoke = function()
	local ok = go()
	return { ok = ok, msg = if ok then "The floor sets off" else "It is under way already" }
end
]==],
	Client = [==[--!strict
-- Purpose: draws the winch hall's ride: the floor, the drum, the counterweight. Whoever stands on the floor keeps their place on it, on every screen.
-- Dependencies: ReplicatedStorage.BelowWinch, models tagged CONFIG.Tag. Public: nothing.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local W = require(game:GetService("ReplicatedStorage"):WaitForChild("BelowWinch")) :: any
local C = W.CONFIG
local me = Players.LocalPlayer

local function person(p: Player): (BasePart?, Humanoid?)
	local char = p.Character
	local human = char and char:FindFirstChildOfClass("Humanoid")
	return if human and human.Health > 0 then human.RootPart else nil, human
end

local function watch(moves: Model): () -> ()
	local hall = moves.Parent :: Instance
	local stand: Vector3? = nil -- where this player stands on the floor
	local before: number? = nil
	local turn: RBXScriptConnection
	turn = RunService.PreSimulation:Connect(function(dt)
		local root = moves.PrimaryPart
		local camera = workspace.CurrentCamera
		if not root or not camera then return end
		local now = workspace:GetServerTimeNow()
		local high = W.height(moves, now)
		if high == before then stand = nil return end
		if ((camera.CFrame.Position - root.Position) * Vector3.new(1, 0, 1)).Magnitude > C.See then return end
		before = high
		local moving = W.moving(moves, now)
		local top = C.Sea + high
		local old = root.CFrame
		root.CFrame = old.Rotation + Vector3.new(old.X, top - root.Size.Y / 2, old.Z)
		local drum, weight = hall:FindFirstChild("Drum") :: Model?, hall:FindFirstChild("Weight") :: Model?
		if drum and drum.PrimaryPart then drum:PivotTo((drum:GetAttribute("Home") :: CFrame) * CFrame.Angles(high / C.Drum, 0, 0)) end
		if weight and weight.PrimaryPart then
			local at = weight:GetPivot()
			weight:PivotTo(at.Rotation + Vector3.new(at.X, C.Sea + C.Weight - high, at.Z))
		end
		for _, p in Players:GetPlayers() do
			local body, human = person(p)
			if not body or not human then
				if p == me then stand = nil end
				continue
			end
			local feet = human.HipHeight + body.Size.Y / 2
			local q = old:PointToObjectSpace(body.Position)
			local inside = math.abs(q.X) < C.Half.X and math.abs(q.Z) < C.Half.Z
			if p ~= me then -- their place comes late over the net: only the height is put right, or they would hang over the planks
				if inside and math.abs(q.Y - root.Size.Y / 2 - feet) < 7 then
					body.CFrame = body.CFrame.Rotation + Vector3.new(body.Position.X, top + feet, body.Position.Z)
				end
				continue
			end
			if not moving and not stand then continue end
			if not stand then
				if inside and math.abs(q.Y - root.Size.Y / 2 - feet) < 2.5 then
					stand = q
				elseif inside and q.Y < 0 and q.Y > -14 and W.speed(moves, now) < 0 then -- under a floor that comes down: aside
					local side = if C.Half.Z - math.abs(q.Z) < C.Half.X - math.abs(q.X) then Vector3.new(0, 0, if q.Z < 0 then -1 else 1) else Vector3.new(if q.X < 0 then -1 else 1, 0, 0)
					body.CFrame += old:VectorToWorldSpace(side) * 40 * dt
				end
			end
			local s = stand
			if s then
				local walk = old:VectorToObjectSpace(human.MoveDirection) * human.WalkSpeed * 0.8 * dt
				s = Vector3.new(math.clamp(s.X + walk.X, C.Skin - C.Half.X, C.Half.X - C.Skin), root.Size.Y / 2 + feet, math.clamp(s.Z + walk.Z, C.Skin - C.Half.Z, C.Half.Z - C.Skin))
				stand = s
				body.CFrame = body.CFrame.Rotation + root.CFrame:PointToWorldSpace(s)
				body.AssemblyLinearVelocity = if moving then Vector3.new(0, W.speed(moves, now), 0) else Vector3.zero -- nobody keeps the floor's speed on arrival
				if not moving then stand = nil end
			end
		end
	end)
	return function() turn:Disconnect() end
end

local running: { [Instance]: () -> () } = {}
local function add(m: Instance)
	if m:IsA("Model") and not running[m] and m:IsDescendantOf(workspace) then running[m] = watch(m) end
end
CollectionService:GetInstanceAddedSignal(C.Tag):Connect(add)
CollectionService:GetInstanceRemovedSignal(C.Tag):Connect(function(m)
	local stop = running[m]
	running[m] = nil
	if stop then stop() end
end)
for _, m in CollectionService:GetTagged(C.Tag) do add(m) end
]==],
}
local PATCHES = {
	{ "Below", RS, "		{ name = \"HalfwayRock\"", "		{ name = \"WinchHall\", title = \"Winch hall over the Rope Harbour\", arrive = Vector3.new(-12636.0, -2640.0, -2366.0), look = Vector3.new(-12646.0, -2640.0, -2312.0) }, -- [ElysiumWinch]\n" },
	{ "Below", RS, "		{ op = \"back\", title", "		{ op = \"winch\", title = \"Winch of the Rope Harbour\", text = \"SENDS THE CARGO FLOOR UP OR DOWN, 20 SECONDS\", button = \"Ride\" }, -- [ElysiumWinch]\n" },
	{ "BelowServer", SSS, "	elseif op == \"up\" then\n", "	elseif op == \"winch\" then -- [ElysiumWinch]\n		local winch = ServerStorage:FindFirstChild(\"BelowWinchHook\")\n		return if winch then winch:Invoke() else { ok = false, msg = \"The winch is not in this file yet.\" }\n" },
}
local home = workspace.Below
local harbour = assert(home:FindFirstChild("Below_RopeHarbour"), "no Rope Harbour")
local lib = assert(ServerStorage:FindFirstChild("BelowLibrary"), "no BelowLibrary")
local kept = lib:FindFirstChild("WinchKept") or Instance.new("Folder")
kept.Name, kept.Parent = "WinchKept", lib
local mines = ServerStorage:FindFirstChild("MineModels")

local ORIGIN = Vector3.new(-12400, -3000, -2400)
local shifted = 0
local function aside(back) -- the load that stood on the stage where the floor comes down
	for _, p in harbour:GetDescendants() do
		if not p:IsA("BasePart") then continue end
		local was = p:GetAttribute("BeforeWinch")
		local q = p.Position - ORIGIN
		if back then
			if was then p.CFrame = was p:SetAttribute("BeforeWinch", nil) end
		elseif not was and q.X > -247 and q.X < -226 and -q.Z > -102 and -q.Z < -62 and q.Y > 20 and q.Y < 25 and math.max(p.Size.X, p.Size.Z) < 9 then
			p:SetAttribute("BeforeWinch", p.CFrame)
			p.CFrame += if string.find(p.Name, "RopeCoil") then Vector3.new(26, 0, 22) else Vector3.new(24, 0, 0)
			shifted += 1
		end
	end
end

if undo then
	local old = home:FindFirstChild("Below_WinchHall")
	if old then old.Parent = nil end
	for _, p in kept:GetChildren() do
		local from = p:FindFirstChild("Home")
		if from then
			p.Parent = from.Value or mines.AxholmGallery
			from.Parent = nil
		else
			p.Parent = harbour
		end
	end
	for _, s in { RS:FindFirstChild("BelowWinch") or false, SSS:FindFirstChild("BelowWinchServer") or false, Starter:FindFirstChild("BelowWinchClient") or false } do if s then s.Parent = nil end end
	for _, p in PATCHES do
		local s = p[2][p[1]]
		local a = string.find(s.Source, p[4], 1, true)
		if a then s.Source = s.Source:sub(1, a - 1) .. s.Source:sub(a + #p[4]) end
	end
	aside(true)
	log("winch hall taken out")
	return done("WinchHall")
end

-- 0. everything there? otherwise nothing is touched
local plan = {}
for _, p in PATCHES do
	local s = assert(p[2]:FindFirstChild(p[1]), "missing script " .. p[1])
	local src = plan[s] or s.Source:gsub("\r\n", "\n")
	if not string.find(src, p[4], 1, true) then
		local a = assert(string.find(src, p[3], 1, true), "anchor not found in " .. p[1])
		src = src:sub(1, a - 1) .. p[4] .. src:sub(a)
	end
	plan[s] = src
end
local run = assert(mines and mines:FindFirstChild("GalleryRun"), "no ServerStorage.MineModels.GalleryRun")
local PIECES = { "TurnARock", "TurnA", "TurnBRock", "TurnB", "ThroatRock", "Throat", "WinchHall", "WinchDrum", "WinchWeight", "WinchBrake", "WinchRamp", "WinchBar", "CargoFloor", "HangingLamp", "SeaCrate", "SeaBarrel", "SeaSack", "RopeCoil", "HullBench", "LampPost" }
for _, name in PIECES do assert(lib.Pieces:FindFirstChild(name), "missing piece " .. name) end

local function at(x, y, z, yaw) return CFrame.new(ORIGIN + Vector3.new(x, z, -y)) * CFrame.Angles(0, math.rad(yaw or 0), 0) end -- the harbour's numbers: east, north, up
local old = home:FindFirstChild("Below_WinchHall")
if old then old.Parent = nil end
local hall = Instance.new("Model")
hall.Name = "Below_WinchHall"
hall:SetAttribute("Title", "Winch hall")
local GLOW = Color3.fromRGB(255, 190, 120)
local count = 0
local LOOK = { -- the hall's own looks: a picture the library has already, in another shade
	woodwet = { "wood", 94, 89, 89 },
	wooddamp = { "woodpale", 110, 105, 105 },
	woodworn = { "woodpale", 199, 184, 168 },
	hemp = { "rope", 184, 171, 153 },
	cave = { "rock_beds", 219, 230, 242 },
}
local function lay(piece, here, scale, into, shadow)
	local out = {}
	for _, src in lib.Pieces[piece]:GetChildren() do
		local p = src:Clone()
		local s = p:GetAttribute("Surface")
		local look = LOOK[s]
		local plate = lib.Surfaces:FindFirstChild(if look then look[1] else s)
		if plate then
			for _, c in p:GetChildren() do if c:IsA("SurfaceAppearance") then c.Parent = nil end end
			local a = plate:FindFirstChildOfClass("SurfaceAppearance")
			if a then
				local b = a:Clone()
				if look then b.Color = Color3.fromRGB(look[2], look[3], look[4]) end
				b.Parent = p
			else
				p.TextureID = plate.TextureID
			end
		end
		p:SetAttribute("Surface", nil)
		p.Size = src.Size * (scale or 1)
		p.CFrame = here * (src.CFrame.Rotation + src.CFrame.Position * (scale or 1))
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, shadow == true
		p.Parent = into or hall
		table.insert(out, p)
		count += 1
	end
	return out
end
local function box(name, size, here, into)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Transparency, p.Anchored, p.CanTouch, p.CastShadow, p.Material = name, size, here, 1, true, false, false, Enum.Material.WoodPlanks
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = into or hall
	return p
end
local SHINE = Color3.fromRGB(92, 205, 200) -- what comes in from the sea's roof
local function light(x, y, z, range, strength, into, colour)
	local p = box("HallLight", Vector3.one, at(x, y, z), into)
	p.CanCollide, p.CanQuery = false, false
	local l = Instance.new("PointLight")
	l.Name, l.Color, l.Range, l.Brightness, l.Shadows, l.Parent = "HallLamp", colour or GLOW, range, strength, false, p
	return p
end

local function rope(a, b, wide)
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1, beam.Width0, beam.Width1, beam.FaceCamera, beam.Segments = a, b, wide, wide, true, 1
	beam.Color, beam.LightInfluence, beam.Transparency = ColorSequence.new(Color3.fromRGB(88, 70, 50)), 1, NumberSequence.new(0)
	beam.Parent = a
end
local function knot(p, where) local k = Instance.new("Attachment") k.Parent = p k.WorldPosition = where return k end

-- 1. rooms, throat and hall
for i = 1, 7 do lay(PIECES[i], at(0, 0, 0), 1, hall, i == 7) end
for _, b in { { 148.2, 500, 359, 13, 9, 2, -90, 1 }, { 148.6, 506.6, 367, 2.6, 8, 16, -90, 0 }, { 148.6, 493.4, 367, 2.6, 8, 16, -90, 0 }, { 155.06, 483.28, 359, 13, 9, 2, -45.36, 1 }, { 150.71, 488.26, 367, 2.6, 8, 16, -45.36, 0 }, { 159.99, 478.86, 367, 2.6, 8, 16, -45.36, 0 }, { 172, 500, 359, 44, 44, 2, 0, 1 }, { 193.77, 504.33, 368, 3, 9.35, 20, 11.25, 0 }, { 190.46, 512.33, 368, 3, 9.35, 20, 33.75, 0 }, { 184.33, 518.46, 368, 3, 9.35, 20, 56.25, 0 }, { 176.33, 521.77, 368, 3, 9.35, 20, 78.75, 0 }, { 167.67, 521.77, 368, 3, 9.35, 20, 101.25, 0 }, { 159.67, 518.46, 368, 3, 9.35, 20, 123.75, 0 }, { 153.54, 512.33, 368, 3, 9.35, 20, 146.25, 0 }, { 167.67, 478.23, 368, 3, 9.35, 20, 258.75, 0 }, { 176.33, 478.23, 368, 3, 9.35, 20, 281.25, 0 }, { 184.33, 481.54, 368, 3, 9.35, 20, 303.75, 0 }, { 190.46, 487.67, 368, 3, 9.35, 20, 326.25, 0 }, { 193.77, 495.67, 368, 3, 9.35, 20, 348.75, 0 }, { -219.06, 53.71, 359, 13, 9, 2, 134.64, 1 }, { -214.71, 48.73, 367, 2.6, 8, 16, 134.64, 0 }, { -223.99, 58.12, 367, 2.6, 8, 16, 134.64, 0 }, { -236, 13.19, 359, 13, 9, 2, 0, 1 }, { -242.6, 13.59, 367, 2.6, 8, 16, 0, 0 }, { -229.4, 13.59, 367, 2.6, 8, 16, 0, 0 }, { -236, 36.99, 359, 44, 44, 2, 0, 1 }, { -214.23, 41.32, 368, 3, 9.35, 20, 11.25, 0 }, { -231.67, 58.76, 368, 3, 9.35, 20, 78.75, 0 }, { -240.33, 58.76, 368, 3, 9.35, 20, 101.25, 0 }, { -248.33, 55.44, 368, 3, 9.35, 20, 123.75, 0 }, { -254.46, 49.32, 368, 3, 9.35, 20, 146.25, 0 }, { -257.77, 41.32, 368, 3, 9.35, 20, 168.75, 0 }, { -257.77, 32.65, 368, 3, 9.35, 20, 191.25, 0 }, { -254.46, 24.65, 368, 3, 9.35, 20, 213.75, 0 }, { -248.33, 18.53, 368, 3, 9.35, 20, 236.25, 0 }, { -223.67, 18.53, 368, 3, 9.35, 20, 303.75, 0 }, { -217.54, 24.65, 368, 3, 9.35, 20, 326.25, 0 }, { -214.23, 32.65, 368, 3, 9.35, 20, 348.75, 0 }, { -236, -6.01, 359, 16, 41.99, 2, 0, 1 }, { -244.2, -6.01, 367, 2.4, 39.99, 16, 0, 0 }, { -227.8, -6.01, 367, 2.4, 39.99, 16, 0, 0 }, { -246, -119, 362.6, 68, 1, 5.2, 0, 0 }, { -280, -96.5, 362.6, 45, 1, 5.2, 90, 0 }, { -212, -96.5, 362.6, 45, 1, 5.2, 90, 0 }, { -246, -103.6, 362.6, 43.2, 1, 5.2, 0, 0 }, { -267.6, -87.9, 362.6, 31.4, 1, 5.2, 90, 0 }, { -224.4, -87.9, 362.6, 31.4, 1, 5.2, 90, 0 }, { -254.9, -72.2, 362.6, 25.4, 1, 5.2, 0, 0 }, { -227.1, -72.2, 362.6, 5.4, 1, 5.2, 0, 0 }, { -270.4, -64, 365, 2.4, 18, 10, 0, 0 }, { -221.6, -64, 365, 2.4, 18, 10, 0, 0 }, { -216.5, -60.3, 361.4, 5.6, 7.6, 2.8, 0, 1 }, { -216.5, -55.6, 360.66, 5, 1.6, 1.32, 0, 1 }, { -216.5, -64.6, 364, 7, 0.8, 8, 0, 0 }, { -257.1, -69.6, 361.1, 21.4, 1, 2.2, 0, 0 }, { -221.5, -33, 361.2, 8, 7, 2.4, 0, 0 }, { -246, -111.3, 359, 70, 17.4, 2, 0, 1 }, { -246, -47.7, 359, 70, 53.4, 2, 0, 1 }, { -273.8, -88, 359, 14.4, 29.3, 2, 0, 1 }, { -218.2, -88, 359, 14.4, 29.3, 2, 0, 1 }, { -277.5, -53.5, 368, 9, 13, 18, 0, 0 }, { -280, -50, 372, 1.4, 50, 26, 0, 0 }, { -212, -50, 372, 1.4, 50, 26, 0, 0 }, { -263.1, -21, 370, 39.8, 3, 22, 0, 0 }, { -218.9, -21, 370, 19.8, 3, 22, 0, 0 } } do box(if b[8] == 1 then "Walk" else "Wall", Vector3.new(b[4], b[6], b[5]), at(b[1], b[2], b[3], b[7])) end

-- 2. the gallery between the two rooms: the mines' own piece, seven times, each from the last one's end
local HEAD = Vector3.new(-0.7116, 0, 0.7026)
for i, p in { { 156.3455, 484.5424, 360 }, { 102.5325, 422.814, 360 }, { 48.7195, 361.0856, 360 }, { -5.0935, 299.3571, 360 }, { -58.9065, 237.6287, 360 }, { -112.7195, 175.9002, 360 }, { -166.5325, 114.1718, 360 } } do
	local m = run:Clone()
	m.Name = "Gallery" .. i
	m.WorldPivot = CFrame.identity
	m:PivotTo(CFrame.fromMatrix(ORIGIN + Vector3.new(p[1], p[3], -p[2]), HEAD, Vector3.yAxis, HEAD:Cross(Vector3.yAxis)))
	m.Parent = hall
	local q = m:GetPivot() * Vector3.new(38.995, 6.05, -5.72)
	light(q.X - ORIGIN.X, ORIGIN.Z - q.Z, q.Y - ORIGIN.Y, 26, 1.1)
end

-- 3. lamps and what stands about
for _, l in { { -245.2, -72.2, 367.6, 1.15, 24, 1.7, 2.9 }, { -226.8, -72.2, 367.6, 1.15, 24, 1.7, 2.9 }, { -229, -46, 376.5, 1.3, 32, 1.2, 9 }, { -236, 2, 368.5, 1.1, 20, 0.8, 3.2 }, { 172, 500, 373, 1.5, 40, 1.5, 7 }, { -236, 36.9858, 373, 1.5, 40, 1.5, 7 } } do
	local foot = lay("HangingLamp", at(l[1], l[2], l[3]), l[4])[1]
	rope(knot(foot, at(l[1], l[2], l[3] + 2 * l[4]).Position), knot(foot, at(l[1], l[2], l[3] + l[7]).Position), 0.25)
	light(l[1], l[2], l[3] - 1, l[5], l[6])
end
for _, q in { { "SeaCrate", -273, -34, 10, 1.6 }, { "SeaCrate", -268, -31.5, 40, 1.3 }, { "SeaBarrel", -275, -42, 0, 1.4 }, { "RopeCoil", -214.5, -47, 0, 1.3 }, { "RopeCoil", -272, -112, 0, 1.6 }, { "HullBench", -218, -104, 90, 1.1 }, { "SeaSack", -262, -31, 30, 1.3 }, { "SeaCrate", 172 + 12, 500 + 10, 25, 1.4 }, { "SeaBarrel", -236 - 13, 36.9858 + 9, 0, 1.4 } } do
	lay(q[1], at(q[2], q[3], 360.03, q[4]), q[5])
	box("Stuff", Vector3.new(3, 4, 3) * q[5], at(q[2], q[3], 362, q[4]))
end
-- the sea's roof is felt before it is seen: nothing in the rooms, a breath of it at the passage's end, more at the front and round the shaft
light(-236, -17, 367, 22, 0.5, nil, SHINE)
light(-246, -126, 368, 48, 0.9, nil, SHINE)
light(-246, -88, 338, 44, 1, nil, SHINE)
local shaft = box("ShaftMist", Vector3.new(34, 1, 24), at(-246, -88, 351))
shaft.CanCollide, shaft.CanQuery = false, false
local mist = Instance.new("ParticleEmitter") -- thin, slow, few: about 30 in the air
mist.Name, mist.Texture = "Mist", "rbxasset://textures/particles/smoke_main.dds"
mist.Color, mist.LightEmission, mist.LightInfluence = ColorSequence.new(Color3.fromRGB(150, 178, 182)), 0.1, 0.9
mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 7), NumberSequenceKeypoint.new(1, 15) })
mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.9), NumberSequenceKeypoint.new(1, 1) })
mist.Rate, mist.Lifetime, mist.Speed, mist.Rotation = 4, NumberRange.new(6, 9), NumberRange.new(1, 2), NumberRange.new(0, 360)
mist.RotSpeed, mist.SpreadAngle, mist.EmissionDirection, mist.Parent = NumberRange.new(-8, 8), Vector2.new(25, 25), Enum.NormalId.Top, shaft
lay("WinchBrake", at(-247.4, -69.6, 361.7))
lay("WinchBrake", at(-224, -66, 20), 1)
box("BrakeTop", Vector3.new(2, 6, 2), at(-247.4, -69.6, 361.7 + 3)).CanCollide = false
box("BrakeStage", Vector3.new(2, 6, 2), at(-224, -66, 23)).CanCollide = false
lay("WinchRamp", at(-237.5, -74, 20, 180))
box("Ramp", Vector3.new(17.4, 1, 10), at(-237.5, -69.2, 20.62) * CFrame.Angles(math.rad(13.2), 0, 0))

-- 4. the gate of the boarding place: one solid leaf, the piece hangs on it; the server lifts it between its posts
local bar = box("Bar", Vector3.new(12.2, 5, 0.8), at(-236, -72.2, 362.7))
bar:SetAttribute("Shut", bar.CFrame)
for _, p in lay("WinchBar", at(-236, -72.2, 360)) do
	local w = Instance.new("WeldConstraint")
	p.Anchored, p.Massless = false, true
	w.Part0, w.Part1, w.Parent = bar, p, p
end

-- 5. what moves: one anchored root, everything else hangs on it
local moves = Instance.new("Model")
moves.Name, moves.ModelStreamingMode = "Moves", Enum.ModelStreamingMode.Atomic
local root = box("Floor", Vector3.new(38, 1, 28), at(-246, -88, 359.5, 180), moves)
moves.PrimaryPart = root
local function hang(p)
	local w = Instance.new("WeldConstraint")
	p.Anchored, p.Massless = false, true
	w.Part0, w.Part1, w.Parent = root, p, p
end
for _, p in lay("CargoFloor", at(-246, -88, 360, 180), 1, moves, true) do hang(p) end
for _, b in { { 19, 0, 1, 28 }, { -19, 0, 1, 28 }, { 0, -14, 38, 1 } } do hang(box("Rail", Vector3.new(b[3], 6, b[4]), at(-246 + b[1], -88 + b[2], 363), moves)) end
for _, q in { { "SeaCrate", -260, -96, 10, 1.5 }, { "SeaBarrel", -232, -97, 0, 1.4 }, { "SeaSack", -235.5, -98, 20, 1.2 } } do
	for _, p in lay(q[1], at(q[2], q[3], 360.03, q[4]), q[5], moves) do hang(p) end
	hang(box("Stuff", Vector3.new(3, 4, 3) * q[5], at(q[2], q[3], 362, q[4]), moves))
end
for _, x in { -264, -228 } do
	for _, p in lay("HangingLamp", at(x, -101, 367), 1.6, moves) do hang(p) end
	hang(light(x, -101, 362, 30, 1.5, moves))
end
local brake = lay("WinchBrake", at(-229.5, -84, 360), 0.8, moves)
for _, p in brake do hang(p) end
local hold = box("Brake", Vector3.new(2, 5, 2), at(-229.5, -84, 362.5), moves)
hold.CanCollide = false
hang(hold)
local sheaves = box("Sheaves", Vector3.one, at(-246, -88, 386))
sheaves.CanCollide, sheaves.CanQuery = false, false
for _, x in { -18, 18 } do for _, y in { -13, 13 } do
	rope(knot(sheaves, at(-246 + x, -88.25 + y, 383.2).Position), knot(root, at(-246 + x, -88 + y, 366.4).Position), 0.7)
end end
CS:AddTag(moves, "BelowWinch")
moves.Parent = hall

local function turning(name, piece, here)
	local m = Instance.new("Model")
	m.Name, m.ModelStreamingMode = name, Enum.ModelStreamingMode.Atomic
	local r = box("Root", Vector3.one, here, m)
	r.CanCollide, r.CanQuery = false, false
	m.PrimaryPart = r
	for _, p in lay(piece, here, 1, m, true) do
		local w = Instance.new("WeldConstraint")
		p.Anchored, p.Massless = false, true
		w.Part0, w.Part1, w.Parent = r, p, p
	end
	m:SetAttribute("Home", here)
	m.Parent = hall
	return r
end
turning("Drum", "WinchDrum", at(-246, -64, 378))
local weight = turning("Weight", "WinchWeight", at(-284.5, -76, 40))
rope(knot(sheaves, at(-284.5, -76, 383.5).Position), knot(weight, weight.Position), 0.8)

-- 6. the old cargo floor that hung there for show, with its load
local gone = 0
for _, p in harbour:GetDescendants() do
	if p:IsA("BasePart") and not p:IsA("Terrain") then
		local q = p.Position - ORIGIN
		if math.abs(q.X + 246) < 21 and math.abs(-q.Z + 88) < 16 and q.Y > 58 and q.Y < 72 then p.Parent = kept gone += 1 end
	end
end
aside(false)
hall.Parent = home

-- 7. scripts, then the mines' fence
local function script(class, name, parent, source)
	local s = parent:FindFirstChild(name) or Instance.new(class)
	s.Name, s.Source, s.Parent = name, source, parent
end
script("ModuleScript", "BelowWinch", RS, SOURCES.Module)
script("Script", "BelowWinchServer", SSS, SOURCES.Server)
script("LocalScript", "BelowWinchClient", Starter, SOURCES.Client)
for s, src in plan do s.Source = src end
local fences = 0
for _, place in { ServerStorage, workspace } do -- the mines keep two copies of their gallery
	for _, f in place:GetDescendants() do
		if f.Name ~= "MouthFence" or f:IsDescendantOf(kept) then continue end
		local home_ = Instance.new("ObjectValue")
		home_.Name, home_.Value, home_.Parent = "Home", f.Parent, f
		f.Parent = kept
		fences += 1
	end
end
log(("winch hall: %d shapes, %d old parts of the cargo floor put away, %d things on the stage moved aside, %d fences put away"):format(count, gone, shifted, fences))
return done("WinchHall")
