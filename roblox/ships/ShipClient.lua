--!strict
-- Purpose: a player's side of the ships: predicts and draws them, carries the player on deck, the wheel, the camera, aiming and firing.
-- Dependencies: ReplicatedStorage.Ships (all of it), ReplicatedStorage.Sea, ShipRemotes, ElysiumUI, ControlsData for key names.
-- Public: ShipClient.start(), .stop(), .Wakes (array of { x, z, yaw, speed, length, beam, slam } for the sea), .aboard() -> ship id?, .atHelm() -> boolean.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local Ships = script.Parent :: any
local ShipConfig = require(Ships.ShipConfig) :: any
local ShipSim = require(Ships.ShipSim) :: any
local ShipGunnery = require(Ships.ShipGunnery) :: any
local ShipPredict = require(Ships.ShipPredict) :: any
local ShipDeck = require(Ships.ShipDeck) :: any
local ShipView = require(Ships.ShipView) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local player = Players.LocalPlayer
local Net = ShipConfig.Net
local K = Enum.KeyCode

local CFG = {
	Camera = { Up = 26, Back = 30, SideUp = 30, Fov = 70, Ease = 3.5, RollShare = 0.22, AboveSea = 7, AimZoom = 0.8 },
	Mouse = 0.0032, Pad = 2.4, -- radians per pixel, radians per second
	RiderHz = 15,
	Bind = "ElysiumShipHelm",
	FarStep = 900, -- studs beyond which a ship is drawn at a third of the frames
}

local ShipClient = {}
local Wakes: { any } = {}
ShipClient.Wakes = Wakes

local sea = { height = Sea.height, ground = Sea.bed, current = Sea.current }
local windNow = { x = 0, z = -1, strength = 1 }
local ships: { [number]: any } = {}
local riders: { [number]: any } = {} -- user id -> their place on a deck
local remotes: any
local cons: { any } = {}
local mine: number? = nil -- the ship under my feet
local helm = false
local want = { sail = 0, rudder = 0, brace = false }
local look = { yaw = 0, pitch = -0.12 } -- the camera, against the ship's own heading
local aiming = false
local ready: { [string]: number } = {}
local sendAt, riderAt, frameNo = 0, 0, 0
local camYaw, camY = nil :: number?, 0
local points = table.create(64, Vector3.zero)
local hud: any

local function wind(): any
	local a = math.rad(ReplicatedStorage:GetAttribute("W_WindAngle") or 20)
	windNow.x, windNow.z = math.cos(a), math.sin(a)
	return windNow
end

local function root(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

---------------------------------------------------------------------- the ships

local function add(d: any)
	if ships[d.id] then
		return
	end
	local s = ShipSim.new(d.hull, 0, 0, 0, 0)
	ShipSim.unpack(s, d.state)
	ships[d.id] = {
		id = d.id, hull = d.hull, owner = d.owner, helm = d.helm, npc = d.npc, health = d.health, maxHealth = d.maxHealth,
		sinkingAt = d.sinkingAt, predict = ShipPredict.new(s, sea, wind), view = ShipView.new(d.id, d.hull),
		wake = { x = 0, z = 0, yaw = 0, speed = 0, length = ShipConfig.hull(d.hull).length, beam = ShipConfig.hull(d.hull).beam, slam = 0 },
	}
end

local function drop(id: number)
	local ship = ships[id]
	if not ship then
		return
	end
	ship.view:destroy()
	ships[id] = nil
	if mine == id then
		ShipClient.leaveHelm()
		mine = nil
	end
end

local function onState(id: number, packed: { number }, lag: number, health: number, sails: number, openUntil: number, mSails: number, mSpeed: number, mTurn: number, mDrag: number, mList: number, sail: number, rudder: number, brace: boolean)
	local ship = ships[id]
	if not ship then
		return
	end
	local p = ship.predict
	if packed[1] < (ship.last or 0) then
		return -- unreliable messages may overtake each other
	end
	ship.last = packed[1]
	ship.health, ship.sails, ship.openUntil = health, sails, openUntil
	if not (helm and mine == id) then
		-- somebody else steers: the same inputs give the same ship here
		p:steer(sail, rudder, brace)
	end
	p:server(packed, { sails = mSails, speed = mSpeed, turn = mTurn, drag = mDrag, list = mList }, helm and mine == id and lag or 0)
end

local function sinkOffset(ship: any, now: number): number
	if not ship.sinkingAt then
		return 0
	end
	local k = math.clamp((now - ship.sinkingAt) / ShipConfig.Combat.SinkTime, 0, 1)
	local hull = ShipConfig.hull(ship.hull)
	return (hull.deck + hull.length * 0.75) * k * k
end

---------------------------------------------------------------------- the deck under my feet

local before = {} -- the pose my ship had in the last frame
local function carry(now: number)
	local r = root()
	if not r then
		mine = nil
		return
	end
	local at = r.Position
	local ship = mine and ships[mine]
	if ship then
		local pose = ship.predict.pose
		local _, ry = r.CFrame:ToOrientation()
		local x, y, z, yaw = ShipDeck.carry(before, pose, at.X, at.Y, at.Z, ry)
		r.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
		local px, py, pz = ShipSim.toShip(pose, x, y, z)
		if not ShipDeck.aboard(ship.hull, px, py - 3, pz) then
			mine = nil
			ShipClient.leaveHelm()
			remotes.Rider:FireServer(nil)
			return
		end
		for k in before do
			before[k] = pose[k]
		end
		if now > riderAt then
			riderAt = now + 1 / CFG.RiderHz
			remotes.Rider:FireServer(ship.id, px, py, pz, yaw - pose.yaw)
		end
		return
	end
	for id, s in ships do
		local pose = s.predict.pose
		local px, py, pz = ShipSim.toShip(pose, at.X, at.Y, at.Z)
		if ShipDeck.aboard(s.hull, px, py - 3, pz) then
			mine = id
			before = table.clone(pose)
			return
		end
	end
end

-- Others on a deck: drawn on their plank of the ship as I see it, whatever their body's own late position says.
local function placeRiders(now: number)
	for userId, a in riders do
		local other = Players:GetPlayerByUserId(userId)
		local ship = ships[a.ship]
		local char = other and other.Character
		local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not r or not ship or now - a.at > 1 then
			riders[userId] = nil
		else
			local k = 1 - math.exp(-14 * (now - (a.drawn or now)))
			a.drawn = now
			a.sx += (a.x - a.sx) * k
			a.sy += (a.y - a.sy) * k
			a.sz += (a.z - a.sz) * k
			local pose = ship.predict.pose
			local x, y, z = ShipSim.toWorld(pose, a.sx, a.sy, a.sz)
			r.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, pose.yaw + a.yaw, 0)
		end
	end
end

---------------------------------------------------------------------- the wheel

local function battery(): string?
	-- which weapon the camera looks along, in ship yaw
	local y = (look.yaw + math.pi) % (2 * math.pi) - math.pi
	local side = math.abs(y) < math.rad(32) and "fore" or math.abs(y) > math.rad(148) and "aft" or y > 0 and "port" or "starboard"
	local ship = mine and ships[mine]
	return ship and ShipConfig.hull(ship.hull).batteries[side] and side or nil
end

local function aimPitch(): number
	return look.pitch + 0.17 -- the camera looks down on the sea; level sight is a shot at middle range
end

local function fire(weapon: string?)
	local b = battery()
	if helm and b then
		local yaw, pitch = ShipGunnery.aim(ships[mine :: number].hull, b, look.yaw, aimPitch())
		remotes.Ask:FireServer("fire", b, yaw, pitch, weapon)
	end
end

local function nearestCrippled(): number?
	local me = mine and ships[mine]
	if not me then
		return nil
	end
	for id, s in ships do
		if id ~= mine and s.crippled and not s.sinkingAt then
			local a, b = me.predict.pose, s.predict.pose
			if (Vector3.new(a.x, 0, a.z) - Vector3.new(b.x, 0, b.z)).Magnitude < ShipConfig.hull(me.hull).length then
				return id
			end
		end
	end
	return nil
end

local PASS, SINK = Enum.ContextActionResult.Pass, Enum.ContextActionResult.Sink
local held = { left = false, right = false }
local function action(name: string, state: Enum.UserInputState): Enum.ContextActionResult
	if not helm then
		return PASS
	end
	local down = state == Enum.UserInputState.Begin
	if name == "ShipLeft" then
		held.left = down
	elseif name == "ShipRight" then
		held.right = down
	elseif name == "ShipBrace" then
		want.brace = down
	elseif name == "ShipAim" then
		aiming = down
	elseif down and name == "ShipSailUp" then
		want.sail = math.min(3, want.sail + 1)
	elseif down and name == "ShipSailDown" then
		want.sail = math.max(0, want.sail - 1)
	elseif down and name == "ShipFire" then
		fire(nil)
	elseif down and name == "ShipOil" then
		fire("OilBolt")
	elseif down and name == "ShipLeave" then
		ShipClient.leaveHelm()
	elseif down and name == "ShipLash" then
		local id = nearestCrippled()
		if id then
			remotes.Ask:FireServer("lash", id)
		end
	end
	return SINK
end

local ACTIONS: { { any } } = {
	{ "ShipSailUp", "Sail +", K.W, K.DPadUp }, { "ShipSailDown", "Sail -", K.S, K.DPadDown },
	{ "ShipLeft", "Port", K.A }, { "ShipRight", "Starb.", K.D },
	{ "ShipBrace", "Brace", K.F, K.ButtonL1 }, { "ShipLeave", "Leave", K.X, K.ButtonB },
	{ "ShipFire", "Fire", Enum.UserInputType.MouseButton1, K.ButtonR2 }, { "ShipAim", "Aim", Enum.UserInputType.MouseButton2, K.ButtonL2 },
	{ "ShipOil", "Oil", K.R, K.ButtonR1 }, { "ShipLash", "Board", K.E, K.ButtonX },
}
local PRIORITY = 3000 -- over walking and fighting: at the wheel these keys belong to the ship

local function buildHud()
	local C = UI.Color
	local gui = UI.screen("ShipHud", 6)
	local plate = UI.new("Frame", { Name = "Ship", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -140), Size = UDim2.fromOffset(320, 64), Parent = gui })
	local title = UI.text("HudValue", "", { Size = UDim2.new(1, 0, 0, 18), Parent = plate })
	local back = UI.bar(C.Ink, 6, { Position = UDim2.fromOffset(0, 24), Parent = plate })
	local note = UI.text("HudLabel", "", { Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 36), Parent = plate })
	hud = { gui = gui, title = title, bar = back, note = note, shown = "" }
	gui.Enabled = false
end

-- texts change on events, not every frame: only when what they say changes
local function drawHud(now: number)
	local ship = mine and ships[mine]
	hud.gui.Enabled = helm
	if not helm or not ship then
		return
	end
	local b = battery()
	local left = b and math.max(0, (ready[b] or 0) - now) or 0
	local set = ShipConfig.Sails[want.sail].name
	local state = not b and "Look to port or starboard to aim" or left > 0 and string.format("Loading %.0f", math.ceil(left)) or "Ready"
	local key = set .. state .. math.round(ship.health)
	if key == hud.shown then
		return
	end
	hud.shown = key
	hud.title.Text = ShipConfig.hull(ship.hull).name .. "  ·  " .. set
	hud.note.Text = state
	local fill = hud.bar:FindFirstChildWhichIsA("Frame")
	if fill then
		UI.tweenLinear(fill, 0.2, { Size = UDim2.fromScale(math.clamp(ship.health / ship.maxHealth, 0, 1), 1) })
	end
end

local cameraWas: Enum.CameraType? = nil
local function camera(dt: number)
	local ship = mine and ships[mine]
	local cam = workspace.CurrentCamera
	if not helm or not ship or not cam then
		return
	end
	local C = CFG.Camera
	local pose, hull, sim = ship.predict.pose, ShipConfig.hull(ship.hull), ship.predict.sim
	local size = hull.length / 100
	-- the camera follows the ship's course and height softly, so the hull heaves and leans inside a calm frame
	local turn = camYaw and (pose.yaw - camYaw + math.pi) % (2 * math.pi) - math.pi or 0
	local yaw = camYaw and camYaw + turn * (1 - math.exp(-dt * C.Ease * 0.5)) or pose.yaw
	camYaw = yaw
	camY += (pose.y - camY) * (1 - math.exp(-dt * C.Ease))
	local broad = math.abs(math.sin(look.yaw))
	local back = (hull.length * 0.62 + C.Back + ShipSim.stage(sim.sail, "cameraBack")) * (1 - 0.35 * broad) * (aiming and C.AimZoom or 1)
	local up = (C.Up + (C.SideUp - C.Up) * broad) * math.max(size, 0.4)
	local rot = CFrame.Angles(0, yaw + look.yaw, 0)
	local at = Vector3.new(pose.x, camY + up, pose.z) + rot:VectorToWorldSpace(Vector3.new(0, 0, back))
	local now = workspace:GetServerTimeNow()
	local low = Sea.height(at.X, at.Z, now) + C.AboveSea
	if at.Y < low then
		at = Vector3.new(at.X, low, at.Z)
	end
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = CFrame.new(at) * rot * CFrame.Angles(look.pitch, 0, pose.roll * C.RollShare * math.cos(look.yaw))
	cam.FieldOfView = C.Fov + (sim.sail > 2 and 4 * (sim.sail - 2) or 0) - (aiming and 8 or 0)
end

local function steer(now: number, dt: number)
	local ship = mine and ships[mine]
	if not helm or not ship then
		return
	end
	local x, lx, ly = 0, 0, 0
	for _, pad in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if pad.KeyCode == K.Thumbstick1 then
			x = math.abs(pad.Position.X) > 0.15 and pad.Position.X or 0
		elseif pad.KeyCode == K.Thumbstick2 and pad.Position.Magnitude > 0.15 then
			lx, ly = pad.Position.X, pad.Position.Y
		end
	end
	local delta = UserInputService:GetMouseDelta()
	look.yaw -= delta.X * CFG.Mouse + lx * CFG.Pad * dt
	look.pitch = math.clamp(look.pitch - delta.Y * CFG.Mouse + ly * CFG.Pad * 0.6 * dt, -0.7, 0.35)
	want.rudder = math.clamp(x + (held.right and 1 or 0) - (held.left and 1 or 0), -1, 1)
	ship.predict:steer(want.sail, want.rudder, want.brace)
	if now > sendAt then
		sendAt = now + 1 / Net.InputHz
		remotes.Input:FireServer(want.sail, want.rudder, want.brace, now)
	end
	local b = battery()
	local w = b and ShipConfig.weapon(ShipConfig.hull(ship.hull).batteries[b].weapon)
	if b and w and w.kind ~= "drop" and not want.brace then
		local n = ShipGunnery.preview(ship.predict.sim, b, look.yaw, aimPitch(), Sea.height, points, Vector3.new)
		ShipView.aim(points, n, now >= (ready[b] or 0))
	else
		ShipView.hideAim()
	end
end

function ShipClient.takeHelm()
	if mine then
		remotes.Ask:FireServer("helm", mine)
	end
end

local function helmTaken(id: number)
	if helm or mine ~= id then
		return
	end
	helm = true
	local s = ships[id].predict
	want.sail, want.rudder, want.brace = math.round(s.sim.sail), 0, false
	look.yaw, look.pitch, camYaw, camY = 0, -0.12, nil, s.pose.y
	local cam = workspace.CurrentCamera
	cameraWas = cam and cam.CameraType or nil
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	for _, a in ACTIONS do
		ContextActionService:BindActionAtPriority(a[1], action, UI.isTouch(), PRIORITY, table.unpack(a, 3))
		if UI.isTouch() then
			ContextActionService:SetTitle(a[1], a[2])
		end
	end
end

function ShipClient.leaveHelm()
	if not helm then
		return
	end
	helm, aiming = false, false
	held.left, held.right = false, false
	for _, a in ACTIONS do
		ContextActionService:UnbindAction(a[1])
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	local cam = workspace.CurrentCamera
	if cam then
		cam.CameraType = cameraWas or Enum.CameraType.Custom
	end
	ShipView.hideAim()
	remotes.Ask:FireServer("leave")
end

---------------------------------------------------------------------- what the server tells

local on: { [string]: any } = {
	spawned = add,
	removed = drop,
}
function on.helm(id: number, userId: number)
	local ship = ships[id]
	if ship then
		ship.helm = userId
		if userId == player.UserId then
			helmTaken(id)
		elseif mine == id then
			ShipClient.leaveHelm()
		end
	end
end
function on.fired(id: number, b: string, yaw: number, pitch: number, seed: number, weapon: string, packed: { number })
	local ship = ships[id]
	if not ship then
		return
	end
	local s = ShipSim.new(ship.hull, 0, 0, 0, 0)
	ShipSim.unpack(s, packed)
	ShipView.volley(ShipGunnery.volley(s, b, yaw, pitch, seed, weapon))
	if id == mine then
		ready[b] = s.t + ShipConfig.weapon(weapon).reload
	end
end
function on.hit(id: number, _section: string, x: number, y: number, z: number, _taken: number, weapon: string, born: number)
	local ship = ships[id]
	if ship then
		ShipView.stopBolt(born)
		local wx, wy, wz = ShipSim.toWorld(ship.predict.pose, x, y, z)
		ShipView.burst(ShipConfig.weapon(weapon).burn and "oil" or "wood", Vector3.new(wx, wy, wz))
	end
end
function on.boons(id: number, maxHealth: number)
	local ship = ships[id]
	if ship then
		ship.maxHealth = maxHealth
	end
end
function on.crippled(id: number)
	local ship = ships[id]
	if ship then
		ship.crippled = true
		if id ~= mine then
			UI.toast("ship" .. id, "She is crippled", "Come alongside at the same speed and throw the lines.", nil, 5)
		end
	end
end
function on.sinking(id: number, at: number)
	local ship = ships[id]
	if ship then
		ship.sinkingAt = at
		if id == mine then
			ShipClient.leaveHelm()
			UI.toast("shipSinks", "She is going down", "Get clear before the masts go under.", "warn", 6)
		end
	end
end
function on.lashed(a: number, b: number)
	if a == mine or b == mine then
		UI.toast("shipLashed", "The lines hold", "Her crew still stands. Take the deck.", nil, 5)
	end
end
function on.refused(what: string, why: string)
	if what == "helm" and why == "taken" then
		UI.toast("shipHelm", "The wheel is taken", "One captain at a time.", "warn", 3)
	elseif what == "lash" and why ~= "gone" then
		UI.toast("shipLash", "The lines fall short", why == "too fast" and "Match her speed." or "Come closer, side to side.", "warn", 3)
	end
end

local function onRider(userId: number, id: number, x: number, y: number, z: number, yaw: number)
	local a = riders[userId]
	local now = workspace:GetServerTimeNow()
	if not a or a.ship ~= id then
		riders[userId] = { ship = id, x = x, y = y, z = z, yaw = yaw, sx = x, sy = y, sz = z, at = now }
		return
	end
	a.x, a.y, a.z, a.yaw, a.at = x, y, z, yaw, now
end

---------------------------------------------------------------------- one frame

local function frame(dt: number)
	local now = workspace:GetServerTimeNow()
	frameNo += 1
	local cam = workspace.CurrentCamera
	local eye = cam and cam.CFrame.Position or Vector3.zero
	steer(now, dt)
	table.clear(Wakes)
	for id, ship in ships do
		local s = ship.predict.sim
		local far = (Vector3.new(s.x, 0, s.z) - eye * Vector3.new(1, 0, 1)).Magnitude
		if far < Net.Interest and (far < CFG.FarStep or (frameNo + id) % 3 == 0) then
			local pose = ship.predict:frame(now, dt)
			if ship.sinkingAt then
				pose.y = Sea.height(pose.x, pose.z, now) - sinkOffset(ship, now)
			end
			ship.view:pose(pose, s, now)
			local w = ship.wake
			w.x, w.z, w.yaw, w.speed, w.slam = pose.x, pose.z, pose.yaw, s.u, s.slam
		end
		if far < Net.Interest and not ship.sinkingAt then
			table.insert(Wakes, ship.wake)
		end
	end
	carry(now)
	placeRiders(now)
	camera(dt)
	ShipView.frame(now)
	drawHud(now)
end

function ShipClient.aboard(): number?
	return mine
end

function ShipClient.atHelm(): boolean
	return helm
end

-- E at the wheel; the combat and riding scripts keep their own E, so this one only answers beside a free wheel
local function wheelKey(input: InputObject, taken: boolean)
	local ship = mine and ships[mine]
	local r = root()
	if taken or helm or not ship or not r or (input.KeyCode ~= K.E and input.KeyCode ~= K.ButtonX) then
		return
	end
	local w = ShipDeck.wheel(ship.hull)
	local x, _, z = ShipSim.toShip(ship.predict.pose, r.Position.X, r.Position.Y, r.Position.Z)
	if (Vector2.new(x, z) - Vector2.new(w.x, w.z)).Magnitude < 7 then
		ShipClient.takeHelm()
	end
end

function ShipClient.start()
	if remotes then
		return
	end
	remotes = ReplicatedStorage:WaitForChild("ShipRemotes")
	buildHud()
	ShipView.setQuality(player:GetAttribute("Quality") or 2)
	table.insert(cons, player:GetAttributeChangedSignal("Quality"):Connect(function()
		ShipView.setQuality(player:GetAttribute("Quality") or 2)
	end))
	table.insert(cons, remotes.State.OnClientEvent:Connect(onState))
	table.insert(cons, remotes.Rider.OnClientEvent:Connect(onRider))
	table.insert(cons, remotes.Event.OnClientEvent:Connect(function(name, ...)
		local fn = on[name]
		if fn then
			fn(...)
		end
	end))
	table.insert(cons, UserInputService.InputBegan:Connect(wheelKey))
	-- before the camera scripts and the body's own step, so the deck and the feet move in the same frame
	RunService:BindToRenderStep(CFG.Bind, Enum.RenderPriority.Camera.Value + 1, frame)
	remotes.Ask:FireServer("list")
end

function ShipClient.stop()
	ShipClient.leaveHelm()
	RunService:UnbindFromRenderStep(CFG.Bind)
	for _, c in cons do
		c:Disconnect()
	end
	table.clear(cons)
	for id in table.clone(ships) do
		drop(id)
	end
	remotes = nil
end

return ShipClient
