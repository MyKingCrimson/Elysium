-- Purpose: one round of real pictures in Play: clears the last creature, sets hour and weather, brings the player and the next creature, hides the interface and holds the camera. Saves nothing in the place.
-- Dependencies: MistAweExtra (Lighting CamEye, CamAt, CamFov), ServerStorage.SpawnCreature, SetClock, SetTimeScale, SetWeather, WakeBoulder, AdminDebug. Run sheet: picture-round/README.md.
-- Public: WHICH = a name of SHOTS or "off". Run the same text twice: first on the SERVER, then on the CLIENT. Each answers in one line; "STOP" means no picture yet. AT, FACE: another spot or side for a creature.
local WHICH: string = WHICH or "off"
local AT: Vector3? = AT -- where a creature stands; nil: the flattest open ground near FIELD
local FACE: number = FACE or 0 -- degrees the creature and its camera are turned

local V = Vector3.new
local FIELD, ROAD = V(-2634, 200, 4150), V(-2634, 200, 4150) -- outside Lumengard's gate; the War Road itself
-- Creatures: eye, look and person seen from the ground under it, its front is -Z. Places: in the world.
-- free: studs of open ground it needs. stand: where the player waits; without it behind the camera.
local SHOTS: { [string]: any } = {
	Drake = { kind = "Drake", eye = V(82, 15, -50), look = V(4, 18, 20), fov = 58, person = V(24, 0, -40), free = 110, hour = 16 },
	Werewolf = { kind = "WolfHis", at = ROAD, eye = V(2.5, 2.2, -15.5), look = V(0, 3.7, 0), fov = 50, person = V(7, 0, -30), free = 8, hour = 16 },
	ElderRest = { kind = "ElderRest", eye = V(-22, 8, -92), look = V(0, 25, 0), fov = 50, person = V(-6, 0, -52), free = 70, hour = 17.5 },
	ElderRestEyes = { kind = "ElderRest", eye = V(-13, 5.4, -58), look = V(-13, 9.4, -20), fov = 36, person = V(-60, 0, -60), free = 70, hour = 17.5 },
	Cradle = { kind = "Cradle", eye = V(-22, 9, -72), look = V(0, 18, 0), fov = 50, person = V(-8, 0, -48), free = 45, hour = 17.5 },
	Keeper = { kind = "Keeper", eye = V(6, 3.6, -15), look = V(0, 2.8, 0), fov = 45, person = V(9, 0, 4), free = 15, hour = 17.5 },
	Stooper = { kind = "Stooper", eye = V(15, 6, -36), look = V(0, 7, 0), fov = 45, person = V(12, 0, -8), free = 26, hour = 17.5 },
	Known1 = { kind = "AmariaKnown1", at = ROAD, eye = V(2.6, 3.6, -10), look = V(0, 3, 0), fov = 46, person = V(5.5, 0, 1), free = 8, hour = 16 },
	Known4 = { kind = "AmariaKnown4", eye = V(7, 6, -33), look = V(2, 7, 0), fov = 46, person = V(11, 0, -7), free = 20, hour = 16 },
	Crab = { crab = "Brewham", far = 150, high = 14, look = V(0, 26, 0), fov = 55, person = 95, hour = 15 },
	Hollow = { eye = V(-993, 191, -5540), look = V(-912, 200, -5568), fov = 58, hour = 15.5 },
	Elven = { eye = V(1772, 174, 2243), look = V(1826, 189, 2184), fov = 56, hour = 15.5 },
	Golden = { eye = V(-3136, 254, 3148), look = V(-3096, 252, 3098), fov = 62, hour = 15.5 },
	Working = { eye = V(-2655, 208, -1590), look = V(-2594, 227, -1532), fov = 62, hour = 15.5 },
	Vine = { eye = V(-8172, 150, 3678), look = V(-8141, 162, 3621), fov = 62, hour = 15.5 },
	Arrendell = { eye = V(1580, 300, 6400), look = V(1627, 292, 6434), fov = 60, hour = 15.5 },
	-- World's cameras (picture-round/world-cameras.md)
	AurumvaleMarket = { eye = V(-3911, 192, -1298), look = V(-3600, 215, -1600), fov = 70, hour = 11.1 },
	SirensQuay = { eye = V(4640, 22, -3740), look = V(4640, 8, -3690), fov = 70, hour = 10.2 }, -- the town's own light makes it dusk
	WineTerraces = { eye = V(-5470, 175, 3190), look = V(-5300, 150, 3050), fov = 70, hour = 8.9 },
	WineMouth1 = { eye = V(-9730, 13, 120), look = V(-9640, 2, 290), fov = 70, hour = 8.1, stand = V(-9620, 16, 80) },
	WineMouth2 = { eye = V(-9960, 26, 120), look = V(-9620, 2, 270), fov = 70, hour = 8.1, stand = V(-9620, 16, 80) },
	WineMouth3 = { eye = V(-9640, 16, 130), look = V(-9740, 2, 330), fov = 70, hour = 8.2, stand = V(-9620, 16, 80) },
	WineMouthBank = { eye = V(-9760, 90, -60), look = V(-9300, 10, 440), fov = 60, hour = 8.1, stand = V(-9620, 16, 80) },
	BelowBeach = { eye = V(-6030, -2990, 4180), look = V(-6060, -2900, 4700), fov = 75, hour = 8.6, below = true, stand = V(-6030, -2982, 4060) },
	BelowUp = { eye = V(-6030, -2990, 4180), look = V(-6000, -2700, 4560), fov = 80, hour = 8.6, below = true, stand = V(-6030, -2982, 4060) },
	BelowWater = { eye = V(-6040, -2991, 4620), look = V(-6028, -2900, 4000), fov = 75, hour = 8.6, below = true, stand = V(-6030, -2982, 4060) },
	BelowQuay = { eye = V(-12570, -2984, -2375), look = V(-12300, -2850, -2200), fov = 75, hour = 9.2, below = true },
	BelowStair = { eye = V(-6029, -2974, 3925), look = V(-6030, -2940, 4190), fov = 75, hour = 8.6, below = true, stand = V(-6030, -2982, 4060) },
	Deck = { hull = "Bulwark", eye = V(-6, 43, 40), look = V(3, 32, 0), fov = 70, hour = 12 }, -- on the ship: +X starboard, +Z aft
}

local RunService, Players, Tags = game:GetService("RunService"), game:GetService("Players"), game:GetService("CollectionService")
local RS, Lighting = game:GetService("ReplicatedStorage"), game:GetService("Lighting")
if EYE and LOOK then SHOTS.Free = { eye = EYE, look = LOOK, fov = FOV or 60, hour = HOUR or 15 } end -- any other place: WHICH = "Free" with EYE, LOOK, FOV, HOUR
local NAME, NOTE = "PictureRound", "PictureShot" -- the server's word to the client stands in these attributes of workspace
local shot = SHOTS[WHICH]
if not shot and WHICH ~= "off" then return "STOP: no shot called " .. WHICH end
if not RunService:IsRunning() then return "STOP: this is for Play" end
local function ours(model: Instance): boolean -- a sleeping crab is a part of the world
	local kind = model:GetAttribute("Kind")
	return not (type(kind) == "string" and string.sub(kind, 1, 7) == "Boulder" and model:GetAttribute("Mode") == "asleep")
end

if RunService:IsServer() then
	local SS = game:GetService("ServerStorage")
	local function hook(name: string, ...): any
		local f = SS:FindFirstChild(name)
		if not f then return nil end
		local ok, answer = pcall(f.Invoke, f, ...)
		return if ok then answer else nil
	end
	local player = Players:GetPlayers()[1]
	local body: any = player and player.Character
	local root = body and body:FindFirstChild("HumanoidRootPart")
	if not root or body.Humanoid.Health <= 0 then return "STOP: no living player, wake and press Play in the menu first" end
	-- 1. the last one goes, before anything else comes
	workspace:SetAttribute(NOTE, nil)
	local gone = 0
	for _, model in Tags:GetTagged("Creature") do if ours(model) then model:Destroy() gone += 1 end end
	for _ = 1, 20 do
		local left = 0
		for _, model in Tags:GetTagged("Creature") do if ours(model) and model:IsDescendantOf(workspace) then left += 1 end end
		if left == 0 then break end
		task.wait(0.1)
	end
	root.Anchored = false
	if workspace:GetAttribute("PictureShip") then
		hook("ShipAdmin", "clear", player, {})
		workspace:SetAttribute("PictureShip", nil)
	end
	if body:GetAttribute("Below") and not (shot and shot.below) then -- first up, then the mark goes: without it nobody lives down there
		body:PivotTo(CFrame.new(FIELD + V(0, 60, 0)))
		task.wait(1)
		body:SetAttribute("Below", nil)
	end
	if not shot then
		hook("SetTimeScale", 1)
		return ("%d creatures gone, the clock runs again; now the Client part with off"):format(gone)
	end
	-- 2. hour and weather
	if shot.hour then
		hook("SetWeather", "Clear", true)
		hook("SetClock", shot.hour)
		hook("SetTimeScale", 0.001)
	end
	-- 3. the ground
	local model: any = nil
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local function without() params.FilterDescendantsInstances = { body, model } end
	without()
	local function ground(x: number, z: number, from: number?): Vector3?
		local hit = workspace:Raycast(V(x, from or 1500, z), V(0, -3000, 0), params)
		return hit and hit.Position
	end
	local function rough(x: number, z: number, free: number): number -- studs between the lowest and the highest of 17 points
		local low, high = math.huge, -math.huge
		for ring = 0, 2 do
			for k = 1, if ring == 0 then 1 else 8 do
				local g = ground(x + math.cos(k * math.pi / 4) * free * ring / 2, z + math.sin(k * math.pi / 4) * free * ring / 2)
				if not g then return math.huge end
				low, high = math.min(low, g.Y), math.max(high, g.Y)
			end
		end
		return high - low
	end
	local function stand(at: Vector3, towards: Vector3)
		body:PivotTo(CFrame.lookAt(at, V(towards.X, at.Y, towards.Z)))
		root.AssemblyLinearVelocity = Vector3.zero
	end
	local function say(eye: Vector3, look: Vector3, kind: string?)
		workspace:SetAttribute("PictureEye", eye)
		workspace:SetAttribute("PictureLook", look)
		workspace:SetAttribute("PictureKind", kind)
		workspace:SetAttribute(NOTE, WHICH)
	end
	local function clear(eye: Vector3): Vector3 -- never in the ground
		local g = ground(eye.X, eye.Z, eye.Y + 60)
		return if g and eye.Y < g.Y + 1.6 then V(eye.X, g.Y + 1.6, eye.Z) else eye
	end

	if shot.hull then
		workspace:SetAttribute("PictureShip", true)
		local a = hook("AdminDebug", "Ship", "sail", { id = shot.hull })
		task.wait(3)
		local b = hook("AdminDebug", "Company", "ship", { id = shot.hull })
		task.wait(0.3)
		local c = hook("AdminDebug", "Company", "fill", {})
		say(shot.eye, shot.look)
		return ("ship: %s | %s | %s; wait 15 seconds, then the Client part"):format(tostring(a and a.msg), tostring(b and b.msg), tostring(c and c.msg))
	elseif shot.crab then
		local first = require(RS:WaitForChild("BoulderSites")).Places[shot.crab].way
		local at = V(first[1][1], first[1][2], first[1][3])
		local way = V(first[2][1] - first[1][1], 0, first[2][3] - first[1][3]).Unit
		local side = CFrame.Angles(0, math.rad(35 + FACE), 0) * way
		local eye = at + side * shot.far
		local g = ground(eye.X, eye.Z) or eye
		local p = at + side * shot.person + side:Cross(Vector3.yAxis) * 14
		local pg = ground(p.X, p.Z) or p
		stand(pg + V(0, 3.2, 0), at)
		say(clear(V(eye.X, math.max(g.Y, at.Y) + shot.high, eye.Z)), at + shot.look, "crab")
		task.wait(2)
		local who = hook("WakeBoulder", shot.crab)
		if not who then return "STOP: the crab of " .. shot.crab .. " does not sleep there any more; start Play again" end
		return "the crab wakes, about 15 seconds: run the Client part AT ONCE, it waits for it"
	elseif shot.kind then
		local at: Vector3? = AT or shot.at
		if not at then
			local best = math.huge
			for dx = -400, 400, 50 do
				for dz = -400, 400, 50 do
					local r = rough(FIELD.X + dx, FIELD.Z + dz, shot.free) + math.sqrt(dx * dx + dz * dz) / 400
					if r < best then best, at = r, V(FIELD.X + dx, 0, FIELD.Z + dz) end
				end
			end
		end
		local spot = at and ground(at.X, at.Z)
		if not spot then return "STOP: no ground there" end
		local turn = CFrame.Angles(0, math.rad(FACE), 0)
		local here = CFrame.new(spot) * turn
		local p = here * shot.person
		local pg = ground(p.X, p.Z) or p
		stand(pg + V(0, 3.2, 0), spot)
		task.wait(1)
		model = hook("SpawnCreature", shot.kind, spot, { calm = true, facing = turn.LookVector })
		if not model then return "STOP: " .. shot.kind .. " did not come" end
		without()
		model.PrimaryPart.Anchored = true -- it stays in front of the camera, its own idle goes on
		say(clear(here * shot.eye), here * shot.look, shot.kind)
		return ("%d gone; %s stands at %.0f, %.0f, %.0f, ground uneven by %.1f studs; wait 20 seconds, then the Client part"):format(gone, shot.kind, spot.X, spot.Y, spot.Z, rough(spot.X, spot.Z, shot.free))
	end

	-- a place: the player waits behind the camera, so that the land is there and nobody is in the picture
	local eye, look = shot.eye, shot.look
	if shot.below then body:SetAttribute("Below", "Way") task.wait(0.5) end
	root.Anchored = true
	local at = shot.stand or eye - V(look.X - eye.X, 0, look.Z - eye.Z).Unit * 25 + V(0, 3, 0)
	body:PivotTo(CFrame.lookAt(at, V(look.X, at.Y, look.Z)))
	say(eye, look)
	return ("%s: camera at %.0f, %.0f, %.0f; wait 30 seconds, then the Client part"):format(WHICH, eye.X, eye.Y, eye.Z)
end

-- CLIENT
local camera, me = workspace.CurrentCamera, Players.LocalPlayer
local gui = me.PlayerGui
pcall(function() RunService:UnbindFromRenderStep(NAME) end)
if not shot then
	for _, name in { "CamEye", "CamAt", "CamFov" } do Lighting:SetAttribute(name, nil) end
	for _, one in gui:GetChildren() do if one:GetAttribute("StillOff") then one.Enabled = true one:SetAttribute("StillOff", nil) end end
	pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.All, true) end)
	camera.CameraType, camera.FieldOfView = Enum.CameraType.Custom, 70
	return "camera and interface given back"
end
if workspace:GetAttribute(NOTE) ~= WHICH then return "STOP: run the Server part with " .. WHICH .. " first" end
local eye: Vector3, look: Vector3 = workspace:GetAttribute("PictureEye"), workspace:GetAttribute("PictureLook")

for _, one in gui:GetChildren() do -- what was on is remembered for off; the camera's own script keeps it hidden
	if one:IsA("ScreenGui") and one.Enabled and one.Name ~= "SkyBodies" and one.Name ~= "LensFX" then one:SetAttribute("StillOff", true) one.Enabled = false end
end
pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.All, false) end)
for _, hum in workspace:GetDescendants() do
	if hum:IsA("Humanoid") then hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
end
local function hold(from: Vector3, to: Vector3)
	Lighting:SetAttribute("CamFov", shot.fov)
	Lighting:SetAttribute("CamAt", to)
	Lighting:SetAttribute("CamEye", from)
end

if shot.hull then
	local source = RS.ShipMeshes[shot.hull]
	local part: any, rest, best = nil, nil, math.huge
	for _, ship in workspace:WaitForChild("ClientShips"):GetChildren() do -- the nearest ship of this kind
		for _, p in source:GetDescendants() do
			local d = p:IsA("MeshPart") and not p.Name:find("^Sail") and not p.Name:find("^Oar") and not p.Name:find("^Mast") and ship:FindFirstChild(p.Name, true)
			if d and d:IsA("MeshPart") and d.MeshId == p.MeshId then
				local far = (d.Position - me.Character:GetPivot().Position).Magnitude
				if far < best then part, rest, best = d, p.CFrame, far end
				break
			end
		end
	end
	if not part then return "STOP: no " .. shot.hull .. " in sight" end
	RunService:BindToRenderStep(NAME, Enum.RenderPriority.Last.Value + 4, function() -- before the camera's own script, so it rides with her
		local deck = part.CFrame * rest:Inverse()
		hold(deck * shot.eye, deck * shot.look)
	end)
else
	hold(eye, look)
end
task.wait(1)
if shot.crab then
	local crab
	for _ = 1, 120 do
		for _, one in Tags:GetTagged("Creature") do if one:GetAttribute("Site") == shot.crab and one:GetAttribute("Mode") == "idle" then crab = one end end
		if crab then break end
		task.wait(0.25)
	end
	if not crab then return "STOP: the crab did not get up within 30 seconds" end
	task.wait(1)
else
	local content = game:GetService("ContentProvider")
	for _ = 1, 40 do
		if content.RequestQueueSize == 0 then break end
		task.wait(0.5)
	end
	task.wait(2)
end

local words = {}
local view = camera.ViewportSize
local from, to = Lighting:GetAttribute("CamEye") :: Vector3, Lighting:GetAttribute("CamAt") :: Vector3
local off = math.deg(math.acos(math.clamp(camera.CFrame.LookVector:Dot((to - from).Unit), -1, 1)))
if (camera.CFrame.Position - from).Magnitude > 1.5 or off > 2 then table.insert(words, "STOP: the camera is not held") end
if view.X > view.Y * 2.4 then table.insert(words, "STOP: window too flat, close the panels below it") end
local others = 0
for _, one in Tags:GetTagged("Creature") do
	local kind = one:GetAttribute("Kind")
	local root = one.PrimaryPart
	if root and ours(one) and kind ~= workspace:GetAttribute("PictureKind") and not (shot.crab and one:GetAttribute("Site") == shot.crab) and (root.Position - from).Magnitude < 700 then others += 1 end
end
if others > 0 then table.insert(words, ("STOP: %d other creatures near"):format(others)) end
if shot.kind then
	local there
	for _, one in Tags:GetTagged("Creature") do if one:GetAttribute("Kind") == shot.kind and one.PrimaryPart then there = one end end
	if not there then table.insert(words, "STOP: " .. shot.kind .. " is not here")
	else
		local _, seen = camera:WorldToViewportPoint(there.PrimaryPart.Position)
		if not seen then table.insert(words, "STOP: " .. shot.kind .. " is outside the picture") end
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { me.Character, there }
	local hit = workspace:Raycast(from, (to - from) * 0.8, params)
	if hit then table.insert(words, "look well: " .. hit.Instance:GetFullName() .. " stands before it") end
end
table.insert(words, ("%s: %s, window %d x %d, hour %.1f"):format(WHICH, if shot.crab then "take it NOW, it stands for about 8 seconds" else "take it", view.X, view.Y, Lighting.ClockTime))
return table.concat(words, " | ")
