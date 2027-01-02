--!strict
-- Purpose: a player's side of a post that is not the wheel: the prompt beside it, the keys, the view along the bows, the work the post asks for, marks on the sea.
-- Dependencies: ShipClient (through .init), ReplicatedStorage.Ships (Muster, ShipConfig, ShipControls, ShipCrew, ShipFleet, ShipGunnery, ShipSim, ShipView), Sea, ElysiumUI.
-- Public: ShipStation.init(client), .start(), .frame(now, dt, ship?, helm), .post() -> id?, .muster() -> the roll?, .on (events from MusterService and ShipService), .leave(), .stop().

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Ships = script.Parent :: any
local Muster = require(Ships:WaitForChild("Muster")) :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipView = require(Ships:WaitForChild("ShipView")) :: any
local ShipCrew = require(Ships:WaitForChild("ShipCrew")) :: any
local ShipControls = require(Ships:WaitForChild("ShipControls")) :: any
local ShipFleet = require(Ships:WaitForChild("ShipFleet")) :: any
local ShipWaters = require(Ships:WaitForChild("ShipWaters")) :: any
local Items = (require(ReplicatedStorage:WaitForChild("ItemData")) :: any).Items
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local player = Players.LocalPlayer
local K, C = Enum.KeyCode, UI.Color

local CFG = {
	Holder = "post", -- the name under which ShipControls knows the posts
	Priority = 2900, -- over walking and fighting, under the wheel
	RopesFirst = 1, -- studs by which the shrouds win from a post that is as near
	Low = -0.6, High = 0.35, -- how far a gunner may look down and up
	Level = 0.17, -- level sight is a shot at middle range, as at the wheel
	Behind = 8.5, Above = 8.5, -- where a gunner's eye is, from the post: straight behind, over the head
	Turn = math.rad(58), -- how far a gunner may look to each side of the bows
	TurnCask = math.rad(100), -- and round to either rail with a cask
	Knock = 0.75, -- seconds between two blows of the hammer
	Marks = 8,
	MineHigh = 46, MineLives = 900, -- the mark over my own ship, from where she was put until I am aboard: studs over the water, seconds at most
	Settle = 0.6, -- seconds without a step after which I am back at the work
}

-- What the keys do at each post: { main, second }. Words of the plate; nil: that key does nothing there.
local WORK: { [string]: { main: string, second: string?, quiet: string } } = {
	sails = { main = "Haul", quiet = "The sails stand well" },
	port = { main = "Loose", second = "Oil bolts", quiet = "Ready" },
	starboard = { main = "Loose", second = "Oil bolts", quiet = "Ready" },
	fore = { main = "Throw", second = "Cut the line", quiet = "Ready" },
	oil = { main = "Roll a cask over", quiet = "Ready" },
	mend = { main = "Strike", quiet = "Hammer, nails and planks lie here" },
	watch = { main = "Call it out", quiet = "Look at a thing on the water and call it out" },
}

local ShipStation = {}
local client: any
local post: string? = nil
local roll: any = nil -- the server's last word on the crew of the ship under my feet
local near: any = nil -- the post I could take
local look = { yaw = 0, pitch = -0.1 }
local haulUntil, orderUntil, knockAt = 0, 0, 0
local order = ""
local plate: any
local steppedAt, overside = -10, false
local settle: (ship: any) -> ()
local pressed: RBXScriptConnection? = nil
local under: number? = nil -- the ship of the last frame
local points = table.create(64, Vector3.zero)
local MINE = "yours" -- the key of the mark over my own ship
local marks: { any } = {} -- { gui, label, key, x, z, till, ship?, userId? }

local function me(): number
	return player.UserId
end

local function alive(): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return char ~= nil and not (hum and hum.Health <= 0)
end

local function battery(ship: any): string?
	for _, b in post and Muster.Posts[post].batteries or {} do
		if ShipConfig.hull(ship.hull).batteries[b] then
			return b
		end
	end
	return nil
end

---------------------------------------------------------------------- the plate over the action bar

local function buildPlate()
	local screen, gui = UI.screen("ShipPost", 6)
	local box = UI.panel({ Name = "Post", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -140), Size = UDim2.fromOffset(340, 84), Parent = screen }, { plate = true })
	UI.padding(box, 10, 14)
	local title = UI.text("HudValue", "", { Size = UDim2.new(1, 0, 0, 18), Parent = box })
	local line = UI.text("Small", "", { Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 20), Parent = box })
	local keys = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 44), Parent = box })
	UI.list(keys, 6, Enum.FillDirection.Horizontal, nil, Enum.VerticalAlignment.Center)
	plate = { gui = gui, box = box, title = title, line = line, keys = keys, shown = "", hints = "" }
	gui.Enabled = false
end

local PAD = { E = "X", LMB = "RT", R = "RB", X = "B" }
local function hints(list: { { string } })
	local gamepad = UI.isGamepad()
	local key = (gamepad and "pad" or "kb")
	for _, h in list do
		key ..= h[1] .. h[2]
	end
	if key == plate.hints then
		return
	end
	plate.hints = key
	for _, child in plate.keys:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for i, h in list do
		if not UI.isTouch() then -- on a phone the buttons carry their names themselves
			UI.keycap(gamepad and PAD[h[1]] or h[1], { LayoutOrder = i * 2, Parent = plate.keys })
		end
		UI.text("HudLabel", h[2], { LayoutOrder = i * 2 + 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), Parent = plate.keys })
	end
end

-- texts change when what they say changes, not every frame
local function show(title: string?, line: string, keys: { { string } }, warn: boolean?)
	plate.gui.Enabled = title ~= nil
	if not title then
		return
	end
	local key = title .. line .. tostring(warn)
	if key ~= plate.shown then
		plate.shown = key
		plate.title.Text, plate.line.Text = title, line
		plate.line.TextColor3 = warn and C.Ink or C.InkSoft
	end
	hints(keys)
end

local function nameOf(userId: number): string
	for _, s in roll and roll.roll or {} do
		if s.id == userId then
			return s.name
		end
	end
	return "Somebody"
end

local function rankOf(): string?
	for _, s in roll and roll.roll or {} do
		if s.id == me() then
			return s.rank
		end
	end
	return nil
end
ShipStation.rank = rankOf

---------------------------------------------------------------------- the work

local function fire(weapon: string?)
	local ship = client.ship()
	local b = ship and battery(ship)
	if b then
		local yaw, pitch = ShipGunnery.aim(ship.hull, b, look.yaw, look.pitch + CFG.Level)
		client.send("fire", b, yaw, pitch, weapon)
	end
end

local function main()
	local now = os.clock()
	if post == "sails" then
		if haulUntil > 0 then
			client.send("haul")
		end
	elseif post == "mend" then
		if now >= knockAt then
			knockAt = now + CFG.Knock
			client.send("stroke")
		end
	elseif post == "watch" then
		local lens = workspace.CurrentCamera
		if lens then
			local v = lens.CFrame.LookVector
			client.send("sight", math.atan2(-v.X, -v.Z))
		end
	else
		fire(nil)
	end
end

local PRESSED: { [string]: () -> () } = {
	PostMain = main,
	PostSecond = function()
		if post == "fore" then
			client.send("cut")
		elseif post == "port" or post == "starboard" then
			fire("OilBolt")
		end
	end,
	PostLeave = function()
		client.send("unpost")
	end,
	PostBook = function()
		client.book()
	end,
}
local function act(name: string, down: boolean)
	if down and post then
		PRESSED[name]()
	end
end
-- with the book open mouse and gamepad belong to it; the key that opened it shuts it, as at the wheel
local KEEPS = { PostBook = true }

local ACTIONS: { { any } } = {
	{ "PostMain", "Work", Enum.UserInputType.MouseButton1, K.ButtonR2 }, { "PostSecond", "Second", K.R, K.ButtonR1 },
	{ "PostLeave", "Leave", K.X, K.ButtonB }, { "PostBook", "Crew", K.C, K.ButtonY },
}

local function lost()
	if not post then
		return
	end
	post, haulUntil, orderUntil, overside = nil, 0, 0, false
	client.hold(nil)
	ShipView.hideAim()
end

local function letGo()
	ShipControls.release(CFG.Holder)
end

local function take(id: string, ship: any)
	letGo()
	local work, actions = WORK[id], {}
	for _, a in ACTIONS do
		if a[1] ~= "PostSecond" or work.second then
			local says = a[1] == "PostMain" and work.main or a[1] == "PostSecond" and work.second or a[2]
			table.insert(actions, { a[1], says, a[3], a[4] })
		end
	end
	local was = post
	post = id
	local b = battery(ship)
	post = was
	ShipControls.claim(CFG.Holder, { actions = actions, keeps = KEEPS, priority = CFG.Priority, view = b ~= nil, act = act, lost = lost })
	post, steppedAt = id, -10
	if b then
		look.yaw, look.pitch = ShipGunnery.Facing[b], -0.1
	end
end

-- The server's roll says where I stand; my keys and my view follow it. Also when its word came before the ship did, or before I was seen aboard.
local function follow()
	local ship = client.ship()
	local mine: string? = nil
	for id, userId in ship and roll and roll.at or {} do
		if userId == me() and id ~= "helm" then
			mine = id
		end
	end
	if mine == post then
		return
	elseif mine and WORK[mine] and roll.at.helm ~= me() and alive() then
		take(mine, ship)
	else
		letGo()
	end
end

function ShipStation.leave()
	if post then
		client.send("unpost")
		letGo()
	end
end

function ShipStation.post(): string?
	return post
end

function ShipStation.muster(): any
	return roll
end

-- E beside a post. Whoever is not on the roll asks to be.
local function use(input: InputObject, taken: boolean)
	if taken or post or not near or not alive() or input.KeyCode ~= K.E and input.KeyCode ~= K.ButtonX then
		return
	end
	if roll and not rankOf() then
		client.send("sign")
	elseif near.id == "helm" then
		client.takeHelm()
	elseif not near.holder then
		client.send("post", near.id)
	end
end

---------------------------------------------------------------------- marks on the sea

local function mark(key: string, text: string, x: number, z: number, seconds: number, shipId: number?, userId: number?)
	local m = nil
	for _, other in marks do
		if other.key == key then
			m = other
		end
	end
	if not m then
		if #marks >= CFG.Marks then
			m = table.remove(marks, 1) -- the oldest makes room
		else
			local anchor = Instance.new("Attachment")
			local gui = Instance.new("BillboardGui")
			gui.Name, gui.Size, gui.AlwaysOnTop, gui.LightInfluence = "ShipMark", UDim2.fromOffset(260, 40), true, 0
			gui.Adornee, gui.ResetOnSpawn = anchor, false
			local label = UI.text("HudValue", "", { Size = UDim2.new(1, 0, 0, 20), TextXAlignment = Enum.TextXAlignment.Center, Parent = gui })
			local far = UI.text("HudLabel", "", {
				Size = UDim2.fromOffset(74, 16), Position = UDim2.new(0.5, -37, 0, 20), TextXAlignment = Enum.TextXAlignment.Center,
				BackgroundColor3 = UI.Color.HudPlate, BackgroundTransparency = 0.35, Parent = gui, -- readable on bright foam
			})
			UI.halo(label)
			anchor.Parent = workspace.Terrain
			gui.Parent = player:WaitForChild("PlayerGui")
			m = { anchor = anchor, gui = gui, label = label, far = far }
		end
		table.insert(marks, m)
	end
	m.key, m.x, m.z, m.ship, m.userId = key, x, z, shipId, userId
	m.till = workspace:GetServerTimeNow() + seconds
	m.label.Text, m.gui.Enabled, m.told = text, true, nil
end

local function drop(m: any)
	m.gui:Destroy()
	m.anchor:Destroy()
end

local function drawMarks(now: number)
	local lens = workspace.CurrentCamera
	for i = #marks, 1, -1 do
		local m = marks[i]
		local ship = m.ship and client.byId(m.ship)
		local other = m.userId and Players:GetPlayerByUserId(m.userId)
		local root = other and other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if now > m.till or m.userId and not root or m.key == MINE and (not ship or client.ship() == ship) then
			drop(m)
			table.remove(marks, i)
		else
			if ship then
				m.x, m.z = ship.predict.pose.x, ship.predict.pose.z
			elseif root then
				m.x, m.z = root.Position.X, root.Position.Z
			end
			-- over somebody in the water it follows the body, also when they dive
			local at = root and root.Position + Vector3.new(0, 5, 0) or Vector3.new(m.x, (if ship then ship.water else ShipWaters.of(lens and lens.CFrame.Position.Y or 0)).height(m.x, m.z, now) + (ship and ship.keys and m.key == MINE and CFG.MineHigh or 34), m.z)
			m.anchor.WorldPosition = at
			local far = lens and math.round((at - lens.CFrame.Position).Magnitude / 10) * 10 or 0
			if far ~= m.told then
				m.told = far
				m.far.Text = far .. " studs"
			end
		end
	end
end

---------------------------------------------------------------------- what the server says

local on: { [string]: (...any) -> () } = {}
ShipStation.on = on

function on.muster(now: any)
	roll = now
	local ship = client.ship()
	if ship and now then
		ShipFleet.held(ship.id, now.at) -- also for somebody who came aboard after the posts were dealt out
	end
	follow()
	if client.changed then
		client.changed()
	end
end

function on.posts(shipId: number, at: { [string]: number })
	ShipFleet.held(shipId, at)
end

function on.word(title: string, text: string, warn: boolean)
	UI.toast("On deck", title, text, warn and "warn" or nil, 5)
end

function on.order(kind: string, what: any)
	local now = workspace:GetServerTimeNow()
	if kind == "haul" then
		haulUntil = now + what
	elseif kind == "hauled" then
		haulUntil = 0
		if what == "late" then
			order, orderUntil = "The hands hauled for you", now + 3
		end
	elseif kind == "loose" then
		order, orderUntil = "The captain calls for a volley", now + 3
	elseif kind == "sail" then
		order, orderUntil = "The captain calls: " .. string.lower(what), now + 4
	elseif kind == "mend" then
		order, orderUntil = "The captain wants her mended", now + 6
	elseif kind == "post" then
		UI.toast("Orders", "The captain sends you", Muster.Posts[what].name .. ". " .. Muster.Posts[what].does, nil, 6)
	end
end

function on.sighted(key: string, name: string, x: number, z: number, where: string, by: string?, warn: boolean, shipId: number?)
	mark(key, name, x, z, Muster.Rules.MarkLives, shipId, nil)
	UI.toast("Lookout", name .. ", " .. where, (by or "The lookout") .. " calls it out.", warn and "warn" or nil, 5)
end

-- My ship lies here: until I am aboard.
function on.yours(shipId: number, name: string)
	local ship = client.byId(shipId)
	if ship then
		mark(MINE, name, ship.predict.pose.x, ship.predict.pose.z, CFG.MineLives, shipId, nil)
	end
end

-- dive: they went on purpose (the attribute SeaDive of the diving code)
function on.overboard(userId: number, name: string, where: string, dive: boolean?)
	mark("p" .. userId, name, 0, 0, 180, nil, userId)
	if dive then
		UI.toast("Overboard", name .. " goes down", "The mark shows where. Lie still for them.", nil, 5)
		return
	end
	UI.toast("Overboard", name .. " is overboard", "They are " .. where .. ". Take the way off her and let them climb.", "warn", 7)
end

function on.share(items: { [string]: number })
	local out = {}
	for id, n in items do
		table.insert(out, n .. " " .. (Items[id] and Items[id].name or id))
	end
	table.sort(out)
	UI.toast("Prize", "Your share", table.concat(out, ", "), nil, 7)
end

function on.signing(userId: number, name: string)
	if client.signing then
		client.signing(userId, name)
	end
end

---------------------------------------------------------------------- one frame

local function aimCamera(ship: any, dt: number)
	local b = battery(ship)
	if not b then
		return
	end
	local yaw, pitch = ShipControls.turn(dt)
	local w = ShipConfig.weapon(ShipConfig.hull(ship.hull).batteries[b].weapon)
	local face, turn = ShipGunnery.Facing[b], w.kind == "drop" and CFG.TurnCask or CFG.Turn
	look.yaw = math.clamp(look.yaw + yaw, face - turn, face + turn)
	look.pitch = math.clamp(look.pitch + pitch, CFG.Low, CFG.High)
	local place, pose = Muster.post(ship.hull, post), ship.predict.pose
	-- the eye goes with the deck, the sight stays level: the ship rolls under the gunner
	local sin, cos = math.sin(look.yaw), math.cos(look.yaw)
	local x, y, z = ShipSim.toWorld(pose, place.x + sin * CFG.Behind, place.y + CFG.Above, place.z + cos * CFG.Behind)
	ShipControls.show(CFrame.new(x, y, z) * CFrame.Angles(0, pose.yaw + look.yaw, 0) * CFrame.Angles(look.pitch, 0, pose.roll * 0.15))
	local n = ShipGunnery.preview(ship.predict.sim, b, look.yaw, look.pitch + CFG.Level, ship.water.height, points, Vector3.new)
	ShipView.aim(points, n, workspace:GetServerTimeNow() >= client.readyAt(b))
end

local function plateOf(ship: any, now: number)
	local work = WORK[post :: string]
	local line, warn = work.quiet, false
	local b = battery(ship)
	if post == "sails" and haulUntil > 0 then
		line, warn = "The wind shifts. Haul", true
	elseif post == "mend" and ship.health >= ship.maxHealth * 0.7 then
		line = "Sound enough. The rest needs a yard"
	elseif b then
		local left = client.readyAt(b) - now
		if left > 0 then
			line = ("Loading %d"):format(math.ceil(left))
		end
	end
	if now < orderUntil then
		line, warn = order, true
	end
	local keys = { { "LMB", work.main } }
	if work.second then
		table.insert(keys, { "R", work.second })
	end
	table.insert(keys, { "X", "Leave" })
	show(Muster.Posts[post :: string].name, line, keys, warn)
end

-- One key does one thing: where shrouds (Rigging's prompt) and a post are both in reach, the nearer one answers. How far the offered ropes are, or nil.
local function ropes(at: Vector3): (number?, ProximityPrompt?)
	local foot = workspace:FindFirstChild("ShroudFoot")
	local climb = foot and foot:IsA("BasePart") and foot:FindFirstChildOfClass("ProximityPrompt")
	return if climb then (((foot :: BasePart).Position - at) * Vector3.new(1, 0, 1)).Magnitude - CFG.RopesFirst else nil, climb or nil
end

local function promptOf(ship: any)
	near = nil
	local char = player.Character
	local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not r then
		return show(nil, "", {})
	end
	local x, _, z = ShipSim.toShip(ship.predict.pose, r.Position.X, r.Position.Y, r.Position.Z)
	local place = Muster.nearest(ship.hull, x, z, Muster.Rules.Reach)
	local far, climb = ropes(r.Position)
	if (char :: Model):GetAttribute("Traverse") or far and place and far < math.sqrt((place.x - x) ^ 2 + (place.z - z) ^ 2) then
		place = nil
	end
	if climb then
		climb.Enabled = place == nil
	end
	if not place then
		return show(nil, "", {})
	end
	local title = Muster.name(ship.hull, place.id)
	local def, holder = Muster.Posts[place.id], roll and roll.at[place.id]
	near = { id = place.id, holder = holder } :: any
	if not roll then
		near.id = "helm" -- a ship without a roll has only her wheel
		if place.id ~= "helm" then
			near = nil
			return show(nil, "", {})
		end
		return show(title, "", { { "E", "Take it" } })
	elseif not rankOf() then
		return show(title, "You are not one of this crew.", { { "E", "Ask to sign on" } })
	elseif holder and not (place.id == "helm" and roll.captain == me()) then
		return show(title, nameOf(holder) .. " stands here.", {})
	elseif def.mate and rankOf() == "hand" then
		near = nil
		return show(title, "For the captain and the mate.", {})
	end
	return show(title, def.does, { { "E", holder and "Take it back" or "Take the post" } })
end

-- To work is to stand at the post: whoever takes one walks the last steps by themselves, and any step of their own lets them go again.
-- A gunner sees along the bow and has no steps to take.
function settle(ship: any)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local place = Muster.post(ship.hull, post :: string)
	if not r or not place then
		return
	end
	if not battery(ship) and hum and hum.MoveDirection.Magnitude > 0.2 then
		client.hold(nil)
		steppedAt = workspace:GetServerTimeNow()
	elseif workspace:GetServerTimeNow() - steppedAt > CFG.Settle then
		local x, _, z = ShipSim.toShip(ship.predict.pose, r.Position.X, r.Position.Y, r.Position.Z)
		if (x - place.x) ^ 2 + (z - place.z) ^ 2 < Muster.Rules.Reach ^ 2 then
			client.hold(place.x, place.y, place.z, place.yaw)
		end
	end
end

-- ship: the one under my feet, or nil. helm: I am at the wheel, which has its own plate.
function ShipStation.frame(now: number, dt: number, ship: any, helm: boolean)
	drawMarks(now)
	local id = ship and ship.id or nil
	if id ~= under then
		under = id
		follow()
	end
	if ship and post == "mend" then
		local stage = client.stage(ship)
		if stage then -- over the side, beside the hired hand
			client.hold(stage.x, stage.y, stage.z + ShipCrew.Apart, stage.side * math.pi / 2, true)
			overside = true
		else
			if overside then
				client.hold(nil)
			end
			overside = false
			settle(ship)
		end
	elseif ship and post then
		settle(ship)
	end
	if not ship then
		if post then
			letGo()
		end
		near = nil
		show(nil, "", {})
	elseif helm or client.reading() then
		near = nil
		show(nil, "", {})
		if post then
			aimCamera(ship, dt)
		end
	elseif post then
		if haulUntil > 0 and now > haulUntil + 12 then
			haulUntil = 0
		end
		plateOf(ship, now)
		aimCamera(ship, dt)
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local _, climb = ropes(if r then r.Position else Vector3.zero)
		if climb then
			climb.Enabled = false -- who holds a post leaves it first
		end
	else
		promptOf(ship)
	end
end

function ShipStation.init(api: any)
	client = api
end

function ShipStation.start()
	if not plate then
		buildPlate()
	end
	pressed = UserInputService.InputBegan:Connect(use)
end

function ShipStation.stop()
	letGo()
	if pressed then
		pressed:Disconnect()
		pressed = nil
	end
	for _, m in marks do
		drop(m)
	end
	table.clear(marks)
	roll, near, under = nil, nil, nil
	show(nil, "", {})
end

return ShipStation
