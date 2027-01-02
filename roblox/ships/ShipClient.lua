--!strict
-- Purpose: a player's side of the ships: predicts and draws them, carries the player on deck, the wheel, the camera, aiming and firing.
-- Dependencies: ReplicatedStorage.Ships (all of it), ReplicatedStorage.Sea, ShipRemotes, ElysiumUI, ControlsData for key names.
-- Public: ShipClient.start(), .stop(), .Wakes (array of { x, z, yaw, speed, length, beam, slam, dig, leanX, leanZ } for the sea), .aboard() -> ship id?, .atHelm() -> boolean; for ShipStation: .ship(), .byId(id), .send(what, ...), .readyAt(battery), .takeHelm(), .lookDelta(), .reading(), .book(), .stage(ship), .hold(x?, y, z, yaw).

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local ShipPredict = require(Ships:WaitForChild("ShipPredict")) :: any
local ShipWhirl = require(Ships:WaitForChild("ShipWhirl")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipView = require(Ships:WaitForChild("ShipView")) :: any
local ShipCamera = require(Ships:WaitForChild("ShipCamera")) :: any
local ShipFire = require(Ships:WaitForChild("ShipFire")) :: any
local ShipSpray = require(Ships:WaitForChild("ShipSpray")) :: any
local ShipLine = require(Ships:WaitForChild("ShipLine")) :: any
local ShipCrew = require(Ships:WaitForChild("ShipCrew")) :: any
local ShipHands = require(Ships:WaitForChild("ShipHands")) :: any
local ShipStation = require(Ships:WaitForChild("ShipStation")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local SeaConfig = require(ReplicatedStorage:WaitForChild("SeaConfig")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local player = Players.LocalPlayer
local Net = ShipConfig.Net
local K = Enum.KeyCode

local CFG = {
	Mouse = 0.0032, Pad = 2.4, -- radians per pixel, radians per second
	RiderHz = 15,
	Rail = 4.5, -- studs above her deck at which feet clear the rail
	Climb = 11, -- studs a second over the rail to the plank and back
	Bind = "ElysiumShipHelm",
	Ahead = 0.5, -- cosine of how far aside one may look and still have the sails see-through
	FarStep = 900, -- studs beyond which a ship is drawn at a third of the frames
	CrewSees = 200, -- studs within which her hands watch for a sea coming aboard
}

local ShipClient = {}
local Wakes: { any } = {}
ShipClient.Wakes = Wakes
ShipClient.company = nil :: any -- CompanyClient, set by ShipBoot
ShipClient.signing = nil :: any -- MusterClient.signing and .changed, set by ShipBoot
ShipClient.changed = nil :: any

local sea = ShipWhirl.over({ height = Sea.height, ground = Sea.bed, current = Sea.current, keep = Sea.keep }, Sea.whirl)
local windNow = { x = 0, z = -1, strength = 1 }
local ships: { [number]: any } = {}
local pin: { x: number, y: number, z: number, yaw: number, over: boolean?, release: boolean? }? = nil -- where my work holds me, in ship space (feet)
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
local cam = ShipCamera.new(0, 0)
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

-- What can be seen of the damage (ShipDamage.flags). The events bring the exact moment; this puts right whoever missed them.
local function setFlags(ship: any, flags: number, at: number, new: boolean?)
	if flags == ship.flags or at < (ship.flagsFrom or 0) then
		return
	end
	local now = workspace:GetServerTimeNow()
	local down, wreck = bit32.btest(flags, 2), bit32.btest(flags, 4)
	if down then
		-- a state may overtake the event that says so
		ship.view:mastDown(bit32.btest(flags, 16) and -1 or 1, (new or not wreck) and now - 60 or at)
		if not wreck then
			-- seen to be cut loose just now, or gone before we came by
			ship.view:cutLoose(bit32.btest(ship.flags, 4) and now or now - 60)
		end
	else
		ship.view:mastUp()
	end
	local creaks = bit32.btest(flags, 32)
	if creaks ~= bit32.btest(ship.flags, 32) then
		ship.view:creak(creaks and now or nil)
		if creaks then
			local mast = ShipConfig.hull(ship.hull).mast
			ShipFire.seat(ship.id, mast.x or 0, mast.foot, mast.z) -- if she burns, it is seen to burn at the mast
			if ship.id == mine then
				UI.toast("Ship", "The main mast is giving way", "Stand clear.", "warn", 2)
			end
		end
	end
	if ship.lit ~= bit32.btest(flags, 64) then
		ship.lit = bit32.btest(flags, 64)
		ship.view:lantern(ship.lit)
	end
	ship.mending = bit32.btest(flags, 128)
	ship.flags = flags
	ship.burning, ship.crippled = bit32.btest(flags, 1), bit32.btest(flags, 8)
end

-- what her sides show: the new planks (from bit 8 of the flags) and a hole for every sixth or so of her hull that is gone
local function sides(ship: any)
	ship.view:planks(bit32.extract(ship.flags, 8, 3), math.max(0, math.ceil((0.9 - ship.health / ship.maxHealth) / 0.15)))
end

local function add(d: any)
	if ships[d.id] then
		return
	end
	local s = ShipSim.new(d.hull, 0, 0, 0, 0)
	ShipSim.unpack(s, d.state)
	local view = ShipView.new(d.id, d.hull)
	ships[d.id] = {
		crew = ShipCrew.new(d.hull, view.model), flags = 0,
		id = d.id, hull = d.hull, owner = d.owner, helm = d.helm, npc = d.npc, health = d.health, maxHealth = d.maxHealth,
		sinkingAt = d.sinkingAt, predict = ShipPredict.new(s, sea, wind), view = view,
		wake = { x = 0, z = 0, yaw = 0, speed = 0, length = ShipConfig.hull(d.hull).length, beam = ShipConfig.hull(d.hull).beam, slam = 0, dig = 0, leanX = 0, leanZ = 0 },
	}
	view:fit(d.fit or {})
	ships[d.id].shed = table.find(d.fit or {}, "WaveBoard") and 0.5 or 1 -- how much of the sea over her bow stays on deck (DeckWash)
	setFlags(ships[d.id], d.flags or 0, d.state[1], true)
	sides(ships[d.id])
end

local function drop(id: number)
	local ship = ships[id]
	if not ship then
		return
	end
	ship.crew:destroy()
	ShipFire.drop(id)
	ShipLine.drop(id)
	ShipSpray.drop(ship)
	ship.view:destroy()
	ships[id] = nil
	if mine == id then
		ShipClient.leaveHelm()
		mine = nil
	end
end

local function onState(id: number, packed: { number }, lag: number, health: number, sails: number, openUntil: number, mSails: number, mSpeed: number, mTurn: number, mDrag: number, mList: number, mAccel: number, mSlope: number, mLoad: number, sail: number, rudder: number, brace: boolean, flags: number)
	local ship = ships[id]
	if not ship then
		return
	end
	local p = ship.predict
	if packed[1] < (ship.last or 0) then
		return -- unreliable messages may overtake each other
	end
	ship.last = packed[1]
	ship.health, ship.openUntil = health, openUntil
	setFlags(ship, flags, packed[1])
	sides(ship)
	if sails ~= ship.sails then
		ship.sails = sails
		ship.view:tear(sails)
	end
	if not (helm and mine == id) then
		-- somebody else steers: the same inputs give the same ship here
		p:steer(sail, rudder, brace)
	end
	p:server(packed, { sails = mSails, speed = mSpeed, turn = mTurn, drag = mDrag, list = mList, accel = mAccel, slope = mSlope, load = mLoad }, helm and mine == id and lag or 0)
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

-- DeckStand comes with the movement installer; without it nobody slides. It is asked for in a thread of its own, so a frame never waits.
local standing: any = nil
local function deckStand(): any
	if standing == nil then
		local m = ReplicatedStorage:FindFirstChild("DeckStand")
		if m then
			standing = false
			task.spawn(function()
				local ok, got = pcall(require :: any, m)
				standing = ok and got.slip and got or false
			end)
		end
	end
	return standing or nil
end

local before = {} -- the pose my ship had in the last frame
local function carry(now: number, dt: number)
	local r = root()
	if not r then
		mine = nil
		return
	end
	local at = r.Position
	local ship = mine and ships[mine]
	local swims = (r.Parent :: Instance):GetAttribute("SeaSwim") == true
	if swims then -- overboard, or still on the way up the side: the deck has let go
		pin = nil
		if mine then
			mine = nil
			ShipClient.leaveHelm()
			remotes.Rider:FireServer(nil)
		end
		return
	end
	if ship then
		local pose = ship.predict.pose
		local _, ry = r.CFrame:ToOrientation()
		local x, y, z, yaw = ShipDeck.carry(before, pose, at.X, at.Y, at.Z, ry)
		r.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
		local px, py, pz = ShipSim.toShip(pose, x, y, z)
		if pin then -- at work over the side: the plank holds me, my feet have no say
			local dx, dy, dz = pin.x - px, pin.y + 3 - py, pin.z - pz
			if pin.over and math.abs(dx) > 1.5 then -- over the rail, not through it
				dy = ShipConfig.hull(ship.hull).deck + CFG.Rail + 3 - py
				if dy > 0.5 and math.abs(px) > ShipConfig.hull(ship.hull).beam / 2 - 1.5 then
					dx, dz = 0, 0
				end
			end
			local far = math.sqrt(dx * dx + dy * dy + dz * dz)
			local step = math.min(1, CFG.Climb * dt / math.max(far, 0.01))
			px, py, pz = px + dx * step, py + dy * step, pz + dz * step
			x, y, z = ShipSim.toWorld(pose, px, py, pz)
			yaw = pose.yaw + pin.yaw
			r.CFrame, r.AssemblyLinearVelocity = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0), Vector3.zero
			if pin.release and math.abs(pin.x - px) + math.abs(pin.y + 3 - py) + math.abs(pin.z - pz) < 0.6 then
				pin = nil
			end
		end
		local stand = not pin and deckStand()
		if stand then -- too steep to stand: I slide to the rail (the movement thread's rule)
			local dx, dz = stand.slip(r.Parent :: Model, not helm and ShipStation.post() == nil, ShipDeck.floors(ship.hull), dt)
			if dx ~= 0 or dz ~= 0 then
				px, pz = px + dx, pz + dz
				r.CFrame = CFrame.new(ShipSim.toWorld(pose, px, py, pz)) * r.CFrame.Rotation
			end
		end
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
	local side = math.abs(y) < math.rad(32) and "fore" or math.abs(y) > math.rad(128) and "aft" or y > 0 and "port" or "starboard"
	local ship = mine and ships[mine]
	local all = ship and ShipConfig.hull(ship.hull).batteries or {}
	if all[side] then
		return side
	end
	-- a small hull has one rail bow forward instead of broadsides
	return all.swivel and not all.port and math.abs(y) <= math.rad(ShipConfig.weapon(all.swivel.weapon).arc) and "swivel" or nil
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
local function reading(): boolean
	return ShipClient.company ~= nil and ShipClient.company.isOpen()
end
ShipClient.reading = reading
function ShipClient.book()
	if not ShipClient.company then
		return
	elseif reading() then
		ShipClient.company.close()
	else
		ShipClient.company.open("ship")
	end
end

-- How far the view was turned since the last frame: the mouse, or a finger on the free part of the screen.
local swipe = Vector2.zero
function ShipClient.lookDelta(): Vector2
	local d = UserInputService:GetMouseDelta() + swipe
	swipe = Vector2.zero
	return d
end
local function action(name: string, state: Enum.UserInputState, input: InputObject?): Enum.ContextActionResult
	if not helm then
		return PASS
	end
	-- with the ship's book open the keys still steer, but the mouse and the gamepad belong to the book
	if reading() and input and input.UserInputType ~= Enum.UserInputType.Keyboard then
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
		want.sail = math.min(ShipConfig.MostSail, want.sail + 1)
	elseif down and name == "ShipSailDown" then
		want.sail = math.max(0, want.sail - 1)
	elseif down and name == "ShipFire" then
		fire(nil)
	elseif down and name == "ShipOil" then
		fire("OilBolt")
	elseif down and name == "ShipLeave" then
		ShipClient.leaveHelm()
	elseif down and name == "ShipMend" then
		ShipClient.company.act("mend")
	elseif down and name == "ShipLamp" then
		ShipClient.company.act("lamp", {})
	elseif down and name == "ShipBook" then
		ShipClient.book()
	elseif down and name == "ShipLash" then
		local id = nearestCrippled()
		if id then
			remotes.Ask:FireServer("lash", id)
		end
	end
	return SINK
end

-- the last three need a company (CompanyClient); the first two of them are in its book too, so touch has only the book
local ACTIONS: { { any } } = {
	{ "ShipSailUp", "Sail +", K.W, K.DPadUp }, { "ShipSailDown", "Sail -", K.S, K.DPadDown },
	{ "ShipLeft", "Port", K.A }, { "ShipRight", "Starb.", K.D },
	{ "ShipBrace", "Brace", K.F, K.ButtonL1 }, { "ShipLeave", "Leave", K.X, K.ButtonB },
	{ "ShipFire", "Fire", Enum.UserInputType.MouseButton1, K.ButtonR2 }, { "ShipAim", "Aim", Enum.UserInputType.MouseButton2, K.ButtonL2 },
	{ "ShipOil", "Oil", K.R, K.ButtonR1 }, { "ShipLash", "Board", K.E, K.ButtonX },
	{ "ShipBook", "Crew", K.C, K.ButtonY }, { "ShipMend", "", K.T, K.DPadLeft }, { "ShipLamp", "", K.L, K.DPadRight },
}
local PRIORITY = 3000 -- over walking and fighting: at the wheel these keys belong to the ship

local PLATE = { Whirl = 2, WhirlTouch = 1.3, Beside = 210, Up = -90, Arrow = 72, Turn = 6 } -- in a whirlpool: how much larger the plate is, points beside the middle of the screen and above its foot, the arrow and how quickly it turns (1/s)

local function buildPlate(name: string, k: number, props: any): any
	local at = UI.isTouch() and UDim2.new(0, 16, 0, 64) or props.Position
	local plate = UI.panel({ Name = name, Size = UDim2.fromOffset(props.Width, 80 * k), Position = props.whirl and at or props.Position, AnchorPoint = props.whirl and UI.isTouch() and Vector2.zero or props.AnchorPoint, Parent = props.Parent }, { plate = true })
	UI.padding(plate, 10 * k, 14 * k)
	local left = props.whirl and (PLATE.Arrow + 14) or 0
	local function line(kind: string, x: number, wide: number, y: number, more: any?): any
		local label = UI.text(kind, "", { Size = UDim2.new(wide, -left * wide, 0, 18 * k), Position = UDim2.new(x, left * (1 - x), 0, y * k), Parent = plate })
		label.TextSize *= k
		for key, value in more or {} do
			label[key] = value
		end
		return label
	end
	return {
		frame = plate, title = line("HudValue", 0, 1, 0),
		bar = UI.bar(UI.Color.Ink, 6 * k, { Size = UDim2.new(1, -left, 0, 6 * k), Position = UDim2.fromOffset(left, 24 * k), Parent = plate }),
		note = line("HudLabel", 0, 0.6, 38), blow = line("HudLabel", 0.6, 0.4, 38, { TextXAlignment = Enum.TextXAlignment.Right }),
	}
end

-- an arrow of three strokes; it turns as one
local function buildArrow(parent: Instance): any
	local arrow = UI.new("Frame", { Name = "WayOut", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(PLATE.Arrow, PLATE.Arrow), Parent = parent })
	for _, stroke in { { 0, 0, 60, 0 }, { -11, -18, 32, 40 }, { 11, -18, 32, -40 } } do
		UI.new("Frame", { BorderSizePixel = 0, BackgroundColor3 = UI.Color.Alarm, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, stroke[1], 0.5, stroke[2]), Size = UDim2.fromOffset(6, stroke[3]), Rotation = stroke[4], Parent = arrow })
	end
	return arrow
end

local function buildHud()
	local screen, gui = UI.screen("ShipHud", 6)
	local k = UI.isTouch() and PLATE.WhirlTouch or PLATE.Whirl
	local calm = buildPlate("Ship", 1, { Width = 348, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -140), Parent = screen })
	local race = buildPlate("Whirlpool", k, { whirl = true, Width = 300 * k, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -PLATE.Beside, 1, PLATE.Up), Parent = screen })
	race.arrow, race.turned, race.frame.Visible = buildArrow(race.frame), 0, false
	hud = { gui = gui, calm = calm, race = race, shown = "" }
	gui.Enabled = false
end

-- texts change on events, not every frame: only when what they say changes
local function drawHud(now: number, dt: number)
	local ship = mine and ships[mine]
	hud.gui.Enabled = helm
	if not helm or not ship then
		return
	end
	local b = battery()
	local left = b and math.max(0, (ready[b] or 0) - now) or 0
	local set = ShipConfig.stageName(ship.hull, want.sail)
	local every = want.sail == ShipConfig.MostSail
	if every and ship.predict.sim.sail < ShipConfig.MostSail - 1 + 0.05 then
		set = ShipConfig.stageName(ship.hull, ShipConfig.MostSail - 1) -- she only carries it out of a fight, with enough hands
	end
	local state = not next(ShipConfig.hull(ship.hull).batteries) and "No bows aboard" or not b and (ShipConfig.hull(ship.hull).batteries.port and "Look to a side or astern to aim" or "Look ahead or astern to aim") or left > 0 and string.format("Loading %.0f", math.ceil(left)) or "Ready"
	local p, w = ship.predict.pose, wind()
	local along = -(w.x * math.sin(p.yaw) + w.z * math.cos(p.yaw)) -- 1: it blows where she goes
	local blow = ShipConfig.hull(ship.hull).rowed and "Two oars" or along > 0.6 and "Wind behind" or along > -0.35 and "Wind on the beam" or "Into the wind"
	local r, foam, sx, sz = nil, 0, 0, 0
	if sea.whirl then
		r, foam, sx, sz = sea.whirl(p.x, p.z, now)
	end
	local plate, tone, lost = hud.calm, UI.Color.InkSoft, false
	if r then
		-- in a whirlpool the captain needs three things: is she winning, what lies under her, and which way is out
		plate = hud.race
		local w0 = hud.whirl
		if not w0 or now - w0.at > 3 then
			w0 = { at = now, r = r, gain = 0 }
			hud.whirl = w0
		elseif now - w0.at > 0.5 then
			w0.gain += ((r - w0.r) / (now - w0.at) - w0.gain) * 0.4
			w0.at, w0.r = now, r
		end
		if left <= 0 and not aiming then
			state = w0.gain > 1.5 and "Winning clear" or w0.gain > -1.5 and "Holding her own" or "Losing ground"
		end
		lost = w0.gain <= -1.5
		blow = foam > 0.5 and "White water" or "Dark water"
		if lost then
			local turn = -math.deg(ShipWhirl.near(ShipWhirl.course(sx, sz, foam), cam.yaw + look.yaw)) -- up: straight ahead in the picture
			hud.race.turned += ((turn - hud.race.turned + 180) % 360 - 180) * (1 - math.exp(-PLATE.Turn * dt))
			hud.race.arrow.Rotation = math.round(hud.race.turned)
		end
	end
	if state == "Losing ground" then
		tone = UI.Color.Alarm
	end
	local key = set .. state .. blow .. math.round(ship.health) .. (r and "w" or "") .. (lost and "l" or "")
	if key == hud.shown then
		return
	end
	hud.shown = key
	hud.calm.frame.Visible, hud.race.frame.Visible, hud.race.arrow.Visible = not r, r ~= nil, lost
	plate.title.Text = ShipConfig.hull(ship.hull).name .. "  ·  " .. set
	plate.note.Text, plate.note.TextColor3 = state, tone
	plate.blow.Text = blow
	plate.bar.set(ship.health / ship.maxHealth)
end

local cameraWas: Enum.CameraType? = nil
local seen: any = { look = look, sea = nil }
local foeAt = { x = 0, z = 0 }
local sightFrom: Vector3? = nil -- the captain's eye in ship space while looking ahead
local function camera(now: number, dt: number)
	sightFrom = nil
	local ship = mine and ships[mine]
	local lens = workspace.CurrentCamera
	if not helm or not ship or not lens then
		return
	end
	local foeId = ShipCamera.foe(cam, now)
	local foe = foeId and ships[foeId]
	if foe then
		foeAt.x, foeAt.z = foe.predict.pose.x, foe.predict.pose.z
	end
	seen.pose, seen.hull, seen.sail, seen.aiming = ship.predict.pose, ship.hull, ship.predict.sim.sail, aiming
	seen.foe = foe and foeAt or nil
	seen.aspect = lens.ViewportSize.X / math.max(lens.ViewportSize.Y, 1)
	seen.whirl = Sea.whirl and Sea.whirl(seen.pose.x, seen.pose.z, now) or nil
	seen.sea = seen.sea or function(x: number, z: number): number
		return Sea.height(x, z, workspace:GetServerTimeNow())
	end
	local x, y, z, yaw, pitch, roll, fov = ShipCamera.frame(cam, now, dt, seen)
	lens.CameraType = Enum.CameraType.Scriptable
	lens.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, roll)
	lens.FieldOfView = fov
	if not aiming and math.cos(look.yaw) > CFG.Ahead then
		sightFrom = Vector3.new(ShipSim.toShip(seen.pose, x, y, z))
	end
end

local bookOpen = false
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
	local busy = reading()
	bookOpen = busy
	-- a menu lets go of the mouse; afterwards it looks round again
	local free = busy or Players.LocalPlayer:GetAttribute("MenuOpen") == true
	local mouse = if free then Enum.MouseBehavior.Default else Enum.MouseBehavior.LockCenter
	if UserInputService.MouseBehavior ~= mouse then
		UserInputService.MouseBehavior = mouse
	end
	local delta = busy and Vector2.zero or ShipClient.lookDelta()
	if busy then
		x, lx, ly = 0, 0, 0
	end
	if delta.Magnitude > 0.5 or lx ~= 0 or ly ~= 0 then
		ShipCamera.touched(cam, now)
	end
	look.yaw -= delta.X * CFG.Mouse + lx * CFG.Pad * dt
	look.pitch = math.clamp(look.pitch - delta.Y * CFG.Mouse + ly * CFG.Pad * 0.6 * dt, -1.1, 1.2)
	want.rudder = math.clamp(x + (held.right and 1 or 0) - (held.left and 1 or 0), -1, 1)
	ship.predict:steer(want.sail, want.rudder, want.brace)
	if now > sendAt then
		sendAt = now + 1 / Net.InputHz
		remotes.Input:FireServer(want.sail, want.rudder, want.brace, now)
	end
	local b = battery()
	local w = b and ShipConfig.weapon(ShipConfig.hull(ship.hull).batteries[b].weapon)
	if b and w and not want.brace then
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
	helm, bookOpen = true, false
	local wheel = ShipDeck.wheel(ships[id].hull)
	ShipClient.hold(wheel.x, wheel.y, wheel.z, wheel.yaw or 0)
	local s = ships[id].predict
	want.sail, want.rudder, want.brace = math.round(s.sim.sail), 0, false
	look.yaw, look.pitch = 0, -0.2
	cam = ShipCamera.new(s.pose.yaw, s.pose.y)
	local eye = workspace.CurrentCamera
	cameraWas = eye and eye.CameraType or nil
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	for _, a in ACTIONS do
		local button = UI.isTouch() and a[2] ~= ""
		ContextActionService:BindActionAtPriority(a[1], action, button, PRIORITY, table.unpack(a, 3))
		if button then
			ContextActionService:SetTitle(a[1], a[2])
		end
	end
end

function ShipClient.leaveHelm()
	if not helm then
		return
	end
	helm, aiming = false, false
	ShipClient.hold(nil)
	if reading() then
		ShipClient.company.close()
	end
	held.left, held.right = false, false
	for _, a in ACTIONS do
		ContextActionService:UnbindAction(a[1])
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	local eye = workspace.CurrentCamera
	if eye then
		eye.CameraType = cameraWas or Enum.CameraType.Custom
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
function on.fired(id: number, b: string, yaw: number, pitch: number, seed: number, weapon: string, packed: { number }, reload: number?)
	local ship = ships[id]
	if not ship then
		return
	end
	local s = ShipSim.new(ship.hull, 0, 0, 0, 0)
	ShipSim.unpack(s, packed)
	ShipView.volley(ShipGunnery.volley(s, b, yaw, pitch, seed, weapon))
	ShipHands.fired(id, b, workspace:GetServerTimeNow())
	ship.crew:fired(b, workspace:GetServerTimeNow())
	if id == mine then
		ready[b] = s.t + (reload or ShipConfig.weapon(weapon).reload) -- her crew and her parts set the pace
	end
end
function on.hit(id: number, _section: string, x: number, y: number, z: number, taken: number, weapon: string, born: number, from: number?)
	local ship = ships[id]
	if ship then
		ShipView.stopBolt(born)
		local wx, wy, wz = ShipSim.toWorld(ship.predict.pose, x, y, z)
		local oil = ShipConfig.weapon(weapon).burn ~= nil
		ShipView.burst(oil and "oil" or "wood", Vector3.new(wx, wy, wz))
		if oil then
			ShipFire.seat(id, x, y, z)
		end
		local now = workspace:GetServerTimeNow()
		ship.crew:alarm(now)
		if id == mine and from then
			ShipCamera.fight(cam, now, from)
			ShipCamera.struck(cam, now, x, taken / 60)
		elseif from == mine then
			ShipCamera.fight(cam, now, id)
		end
	end
end
function on.fitted(id: number, ids: { string })
	local ship = ships[id]
	if ship then
		ship.view:fit(ids)
		ship.shed = table.find(ids, "WaveBoard") and 0.5 or 1
	end
end
-- the server has let me climb aboard (ShipService.board)
function on.board(id: number, x: number, y: number, z: number)
	local ship, r = ships[id], root()
	if ship and r then
		local pose = ship.predict.pose
		local wx, wy, wz = ShipSim.toWorld(pose, x, y + 3, z)
		r.CFrame = CFrame.new(wx, wy, wz) * CFrame.Angles(0, pose.yaw, 0)
		r.AssemblyLinearVelocity = Vector3.zero
	end
end
function on.boons(id: number, maxHealth: number)
	local ship = ships[id]
	if ship then
		ship.maxHealth = maxHealth
	end
end
-- the sea and the great beasts strike without a bolt: the same short kick, and the picture stays put
function on.wave(id: number, taken: number)
	local ship = ships[id]
	if ship and id == mine then
		ShipCamera.struck(cam, workspace:GetServerTimeNow(), -ship.predict.pose.roll, taken / 90)
	end
end
-- the burning sea has reached her: the flames sit where it is hottest
function on.scorched(id: number, x: number, z: number)
	local ship = ships[id]
	if not ship then
		return
	end
	local px, _, pz = ShipSim.toShip(ship.predict.pose, x, ship.predict.pose.y, z)
	local hull = ShipConfig.hull(ship.hull)
	ShipFire.seat(id, math.clamp(px, -hull.beam / 2, hull.beam / 2), hull.deck, math.clamp(pz, -hull.length * 0.45, hull.length * 0.45))
	if id == mine then
		UI.toast("Ship", "The sea burns under her", "Steer out of the oil. Brace, and the hands put her out sooner.", "warn", 5)
	end
end
function on.rammed(a: number, b: number, closing: number)
	local other = a == mine and ships[b] or b == mine and ships[a]
	if other and mine then
		local now = workspace:GetServerTimeNow()
		local p = other.predict.pose
		ShipCamera.fight(cam, now, other.id)
		ShipCamera.struck(cam, now, (ShipSim.toShip(ships[mine].predict.pose, p.x, p.y, p.z)), closing / 40)
	end
end
function on.mast(id: number, side: number, at: number)
	local ship = ships[id]
	if ship then
		ship.view:mastDown(side, at)
		ship.flags, ship.flagsFrom = bit32.bor(ship.flags, 2 + 4 + (side < 0 and 16 or 0)), at
		if id == mine then
			UI.toast("Ship", "The main mast is gone", "It drags alongside until the crew has cut it loose.", "warn", 5)
		end
	end
end
function on.mended(id: number, flags: number, at: number)
	local ship = ships[id]
	if ship then
		ship.flagsFrom = at
		setFlags(ship, flags, at)
	end
end
-- The harpoon holds: from the bow to the nearest rail of the other ship, or to the part of the beast it struck.
function on.tethered(id: number, target: any, isShip: boolean?)
	local ship = ships[id]
	local fore = ship and ShipConfig.hull(ship.hull).batteries.fore
	if not fore then
		return
	end
	local function world(s: any, x: number, y: number, z: number): Vector3
		return Vector3.new(ShipSim.toWorld(s.predict.pose, x, y, z))
	end
	local function own(): Vector3
		return world(ship, 0, fore.y, fore.from)
	end
	local prey = isShip and ships[target]
	if prey then
		local h = ShipConfig.hull(prey.hull)
		local at = own()
		local x, _, z = ShipSim.toShip(prey.predict.pose, at.X, at.Y, at.Z)
		x, z = math.clamp(x, -h.beam * 0.4, h.beam * 0.4), math.clamp(z, -h.length * 0.42, h.length * 0.42)
		ShipLine.tie(id, own, function(): Vector3?
			return ships[target] and world(prey, x, h.deck + 0.6, z) or nil
		end)
		return
	end
	local best, far = nil :: BasePart?, math.huge
	for _, p in CollectionService:GetTagged("LeviathanZone") do
		local d = p:GetAttribute("LeviathanId") == target and (p.Position - own()).Magnitude or math.huge
		if d < far then
			best, far = p, d
		end
	end
	if best then
		ShipLine.tie(id, own, function(): Vector3?
			return best.Parent and best.Position or nil
		end)
	end
end
function on.untethered(id: number)
	ShipLine.drop(id)
end
-- over the brim of the great whirlpool
function on.taken(id: number, at: number)
	local ship = ships[id]
	if ship then
		ship.predict:fall(at)
		if id == mine then
			ShipClient.leaveHelm()
			UI.toast("Ship", "The brim takes her", "Hold on to anything.", "warn", 6)
		end
	end
end
function on.wreck(id: number, x: number, z: number)
	if id == mine then
		ShipCamera.struck(cam, workspace:GetServerTimeNow(), (ShipSim.toShip(ships[id].predict.pose, x, 0, z)), 0.5)
	end
end
function on.crippled(id: number)
	local ship = ships[id]
	if ship then
		ship.crippled = true
		if id ~= mine then
			UI.toast("Ship", "She is crippled", "Come alongside at the same speed and throw the lines.", nil, 5)
		end
	end
end
function on.sinking(id: number, at: number)
	local ship = ships[id]
	if ship then
		ship.sinkingAt = at
		if id == mine then
			ShipClient.leaveHelm()
			UI.toast("Ship", "She is going down", "Get clear before the masts go under.", "warn", 6)
		end
	end
end
function on.lashed(a: number, b: number)
	if a == mine or b == mine then
		UI.toast("Ship", "The lines hold", "Her crew still stands. Take the deck.", nil, 5)
	end
end
function on.refused(what: string, why: string)
	if what == "helm" and why == "taken" then
		UI.toast("Ship", (mine and ShipConfig.helmName(ships[mine].hull) or "The wheel") .. (mine and ShipConfig.hull(ships[mine].hull).rowed and " are taken" or " is taken"), "One captain at a time.", "warn", 3)
	elseif what == "fire" and why == "no oil" then
		UI.toast("Ship", "No oil in the hold", "Bone and iron still fly.", "warn", 3)
	elseif what == "lash" and why ~= "gone" then
		UI.toast("Ship", "The lines fall short", why == "too fast" and "Match her speed." or "Come closer, side to side.", "warn", 3)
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
	local lens = workspace.CurrentCamera
	local eye = lens and lens.CFrame.Position or Vector3.zero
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
			local cf = ship.view:pose(pose, s, now, far)
			ship.pose, ship.view.sheets = pose, ShipSpray.has(ship)
			ship.view:clear(id == mine and sightFrom or nil, dt)
			ShipFire.show(id, ship.hull, cf, ship.burning, ship.crippled, wind(), far)
			local brace = ship.predict.input.brace
			local r, _, sx, sz = nil, 0, 0, 0
			if sea.whirl then
				r, _, sx, sz = sea.whirl(pose.x, pose.z, now)
			end
			ship.crew.peril = ship.predict.gone and 1 or ShipWhirl.peril(r)
			ship.crew.hole = r and math.atan2(sz, -sx) - pose.yaw or 0 -- the way to the middle, as somebody aboard turns to it
			ship.crew.sail, ship.crew.rudder = s.sail, s.rudder -- a rower pulls as hard as she is told to go
			if far < CFG.CrewSees and now >= (ship.looked or 0) then
				ship.looked = now + 0.1
				ship.crew.looms = ShipSim.looms(s, sea) -- the hands see the wave before it is aboard
			elseif far >= CFG.CrewSees then
				ship.crew.looms = 0
			end
			ship.crew.wet = math.clamp(math.max(s.dig, s.slam * 0.8), 0, 1)
			ship.crew:pose(cf, brace and not ship.sinkingAt, now, ship.sinkingAt and math.huge or far, ship.mending, ShipClient.stage(ship))
			if brace and not ship.called and id == mine then
				ship.crew:shout()
			end
			ship.called = brace
			local w = ship.wake
			w.x, w.z, w.yaw, w.speed, w.slam, w.dig = pose.x, pose.z, pose.yaw, s.u, s.slam, s.dig
			local top = cf.UpVector -- how the deck slopes, so that the sea stays under its low side
			w.leanX, w.leanZ = -top.X / math.max(top.Y, 0.2), -top.Z / math.max(top.Y, 0.2)
		end
		if far < Net.Interest and not ship.sinkingAt then
			table.insert(Wakes, ship.wake)
		end
	end
	carry(now, dt)
	placeRiders(now)
	camera(now, dt)
	ShipStation.frame(now, dt, mine and ships[mine], helm)
	ShipHands.frame(now, dt, ships)
	ShipView.frame(now)
	ShipView.wrecks(ShipWhirl.at(SeaConfig, eye.X, eye.Z), now)
	ShipFire.frame(now)
	ShipSpray.frame(now, dt, eye, ships)
	ShipLine.frame(now, function(x: number, z: number): number
		return Sea.height(x, z, now)
	end)
	drawHud(now, dt)
end

function ShipClient.aboard(): number?
	return mine
end

function ShipClient.atHelm(): boolean
	return helm
end

-- For whoever moves a body on a deck: the ship it stands on. slope is the lean the feet feel, in radians, starboard down = positive (ShipDeck.felt).
function ShipClient.deck(char: Model): { hull: string, pose: ShipSim.State, brace: boolean, wet: number, slope: number }?
	local id = mine
	if char ~= player.Character then
		local who = Players:GetPlayerFromCharacter(char)
		local a = who and riders[who.UserId]
		id = a and a.ship
	end
	local ship = id and ships[id]
	if not ship then
		return nil
	end
	local pose = ship.predict.pose
	return { hull = ship.hull, pose = pose, brace = ship.predict.input.brace, wet = pose.wet or 1, slope = ShipDeck.felt(ship.hull, pose, sea) }
end

-- For the posts (ShipStation): the ship under my feet, any ship, a word to the server, when a battery is loaded.
function ShipClient.ship(): any
	return mine and ships[mine] or nil
end
function ShipClient.byId(id: number): any
	return ships[id]
end
function ShipClient.send(what: string, ...)
	remotes.Ask:FireServer(what, ...)
end
function ShipClient.readyAt(b: string): number
	return ready[b] or 0
end

-- The plank over the side, while they mend her to nail boards on.
function ShipClient.stage(ship: any): any
	return ship.mending and ShipDeck.stage(ship.hull) or nil
end

-- Holds my character at a place on the ship (feet, ship space); nil lets go: back over the rail if I hang outside it.
function ShipClient.hold(x: number?, y: number?, z: number?, yaw: number?, over: boolean?)
	local ship = mine and ships[mine]
	if x then
		pin = { x = x, y = y :: number, z = z :: number, yaw = yaw or 0, over = over }
	elseif pin and not pin.over then
		pin = nil
	elseif pin and not pin.release and ship then
		local bx, by, bz = ShipDeck.side(ship.hull, pin.x, pin.z)
		pin = { x = bx, y = by, z = bz, yaw = pin.yaw, over = true, release = true }
	elseif not ship then
		pin = nil
	end
end

function ShipClient.start()
	if remotes then
		return
	end
	remotes = ReplicatedStorage:WaitForChild("ShipRemotes")
	ShipStation.init(ShipClient)
	buildHud()
	local function quality()
		local level = player:GetAttribute("Quality") or 2
		ShipView.setQuality(level)
		ShipFire.setQuality(level)
		ShipLine.setQuality(level)
		ShipSpray.setQuality(level)
		ShipCrew.setQuality(level)
	end
	quality()
	table.insert(cons, player:GetAttributeChangedSignal("Quality"):Connect(quality))
	table.insert(cons, remotes.State.OnClientEvent:Connect(onState))
	table.insert(cons, remotes.Rider.OnClientEvent:Connect(onRider))
	table.insert(cons, remotes.Event.OnClientEvent:Connect(function(name, ...)
		local fn = on[name] or ShipStation.on[name]
		if fn then
			fn(...)
		end
	end))
	ShipStation.start()
	table.insert(cons, UserInputService.InputChanged:Connect(function(input, taken)
		if not taken and input.UserInputType == Enum.UserInputType.Touch then
			swipe += Vector2.new(input.Delta.X, input.Delta.Y)
		end
	end))
	-- before the camera scripts and the body's own step, so the deck and the feet move in the same frame
	RunService:BindToRenderStep(CFG.Bind, Enum.RenderPriority.Camera.Value + 1, frame)
	remotes.Ask:FireServer("list")
end

function ShipClient.stop()
	ShipClient.leaveHelm()
	ShipHands.clear()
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
