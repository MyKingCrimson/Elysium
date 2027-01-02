--!strict
-- Purpose: a player's side of the ships: starts its parts, runs them in order every frame with a guard round each, and is the door through which everybody else speaks to them.
-- Dependencies: ReplicatedStorage.Ships (ShipGuard, ShipControls, ShipFleet, ShipFooting, ShipHelm, ShipHud, ShipEvents, ShipStation, ShipHands, ShipView, ShipFire, ShipSpray, ShipLine, ShipCrew, ShipWhirl), Sea, SeaConfig, ShipRemotes.
-- Public: ShipClient.start(), .stop(), .Wakes (array of { x, z, yaw, speed, length, beam, slam, dig, leanX, leanZ } for the sea), .aboard() -> ship id?, .atHelm() -> boolean, .ship(), .byId(id), .under(char) -> id?, .deck(char), .send(what, ...), .readyAt(battery), .takeHelm(), .leaveHelm(), .letGo() (wheel and post), .lookDelta(), .reading(), .book(), .stage(ship), .hold(x?, y, z, yaw, over); .company, .signing, .changed: set by ShipBoot.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ships = script.Parent :: any
local ShipGuard = require(Ships:WaitForChild("ShipGuard")) :: any
local ShipControls = require(Ships:WaitForChild("ShipControls")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipWhirl = require(Ships:WaitForChild("ShipWhirl")) :: any
local ShipView = require(Ships:WaitForChild("ShipView")) :: any
local ShipFire = require(Ships:WaitForChild("ShipFire")) :: any
local ShipSpray = require(Ships:WaitForChild("ShipSpray")) :: any
local ShipLine = require(Ships:WaitForChild("ShipLine")) :: any
local ShipCrew = require(Ships:WaitForChild("ShipCrew")) :: any
local ShipHands = require(Ships:WaitForChild("ShipHands")) :: any
local ShipFleet = require(Ships:WaitForChild("ShipFleet")) :: any
local ShipStation = require(Ships:WaitForChild("ShipStation")) :: any
local ShipFooting = require(Ships:WaitForChild("ShipFooting")) :: any
local ShipHelm = require(Ships:WaitForChild("ShipHelm")) :: any
local ShipHud = require(Ships:WaitForChild("ShipHud")) :: any
local ShipEvents = require(Ships:WaitForChild("ShipEvents")) :: any
local ShipWaters = require(Ships:WaitForChild("ShipWaters")) :: any
local SeaConfig = require(ReplicatedStorage:WaitForChild("SeaConfig")) :: any

local player = Players.LocalPlayer
local BIND = "ElysiumShipHelm"
local ships = ShipFleet.ships :: { [number]: any }

local ShipClient = {}
ShipClient.Wakes = ShipFleet.Wakes
ShipClient.company = nil :: any -- CompanyClient, set by ShipBoot
ShipClient.signing = nil :: any -- MusterClient.signing and .changed, set by ShipBoot
ShipClient.changed = nil :: any

local guard = ShipGuard.new("Ships")
ShipClient.guard = guard
local remotes: any
local cons: { RBXScriptConnection } = {}

---------------------------------------------------------------------- for everybody else

ShipClient.aboard = ShipFooting.aboard
ShipClient.under = ShipFooting.under
ShipClient.hold = ShipFooting.hold
ShipClient.atHelm = ShipHelm.on
ShipClient.takeHelm = ShipHelm.take
ShipClient.leaveHelm = ShipHelm.leave
ShipClient.readyAt = ShipHelm.readyAt
ShipClient.lookDelta = ShipControls.lookDelta

function ShipClient.ship(): any
	local id = ShipFooting.aboard()
	return id and ships[id] or nil
end

function ShipClient.byId(id: number): any
	return ships[id]
end

function ShipClient.send(what: string, ...)
	remotes.Ask:FireServer(what, ...)
end

function ShipClient.reading(): boolean
	return ShipClient.company ~= nil and ShipClient.company.isOpen()
end

function ShipClient.book()
	if not ShipClient.company then
		return
	elseif ShipClient.reading() then
		ShipClient.company.close()
	else
		ShipClient.company.open("ship")
	end
end

-- Away from the wheel and from any post: dead, overboard, or the ship is gone.
function ShipClient.letGo()
	ShipHelm.leave()
	ShipStation.leave()
end

-- ShipFleet: this ship is no more.
function ShipClient.gone(id: number)
	ShipFooting.forget(id)
end

-- For whoever moves a body on a deck: the ship it stands on. slope is the lean the feet feel, in radians, starboard down = positive (ShipDeck.felt).
function ShipClient.deck(char: Model): { hull: string, pose: any, brace: boolean, wet: number, slope: number }?
	local id = ShipFooting.under(char)
	local ship = id and ships[id]
	if not ship then
		return nil
	end
	local pose = ship.predict.pose
	return { hull = ship.hull, pose = pose, brace = ship.predict.input.brace, wet = pose.wet or 1, slope = ShipDeck.felt(ship.hull, pose, ship.water.hull) }
end

-- The plank over the side, while they mend her to nail boards on.
function ShipClient.stage(ship: any): any
	return ship.mending and ShipDeck.stage(ship.hull) or nil
end

---------------------------------------------------------------------- one frame

local waterAt = 0
local seaHere: any = ShipWaters.upper -- the sea the eye is in, or over
local function water(x: number, z: number): number
	return seaHere.height(x, z, waterAt)
end

-- In this order: the wheel moves the ships, the ships carry the feet, the feet carry the eye. A fault in one of them costs that one only.
local function work(dt: number)
	local now = workspace:GetServerTimeNow()
	local lens = workspace.CurrentCamera
	local eye = lens and lens.CFrame.Position or Vector3.zero
	waterAt, seaHere = now, ShipWaters.of(eye.Y)
	guard:run("steering", ShipHelm.steer, now, dt)
	ShipFleet.frame(now, dt, eye, ShipFooting.aboard(), ShipHelm.sight() or ShipFooting.sight())
	guard:run("deck", ShipFooting.carry, now, dt)
	guard:run("others aboard", ShipFooting.riders, now)
	guard:run("camera", ShipHelm.camera, now, dt)
	guard:run("posts", ShipStation.frame, now, dt, ShipClient.ship(), ShipHelm.on())
	guard:run("players at work", ShipHands.frame, now, dt, ships)
	guard:run("bolts", ShipView.frame, now)
	guard:run("wrecks", ShipView.wrecks, seaHere == ShipWaters.upper and ShipWhirl.at(SeaConfig, eye.X, eye.Z) or nil, now)
	guard:run("fire", ShipFire.frame, now)
	guard:run("spray", ShipSpray.frame, now, dt, eye, ships)
	guard:run("lines", ShipLine.frame, now, water)
	local ship, plate = ShipHelm.plate()
	guard:run("plate", ShipHud.draw, ship, plate, now, dt)
	ShipControls.frame()
end

local frames = 0
local function frame(dt: number)
	local began = os.clock()
	work(dt)
	guard:mark("ALL IN A FRAME", began)
	frames += 1
end

-- For whoever looks for lost time: set the attribute Measure (seconds) on ReplicatedStorage.Ships on this client, and the cost of every part is printed and left in the attribute Measured.
local function measure()
	local seconds = Ships:GetAttribute("Measure")
	if type(seconds) ~= "number" or seconds <= 0 then
		return
	end
	local from = frames
	guard:measure(seconds, function(list, took)
		local n = math.max(frames - from, 1)
		local lines = { ("%d frames in %.1f s, %d ships; milliseconds a frame:"):format(n, took, #ShipFleet.Wakes) }
		for _, m in list do
			table.insert(lines, ("%-24s %6.3f ms  %5.1f calls a frame, longest %6.2f ms"):format(m[1], m[2] / n * 1000, m[3] / n, m[4] * 1000))
		end
		local text = table.concat(lines, "\n")
		print("[ShipCost] " .. text)
		Ships:SetAttribute("Measured", text)
		Ships:SetAttribute("Measure", nil)
	end)
end

function ShipClient.start()
	if remotes then
		return
	end
	remotes = ReplicatedStorage:WaitForChild("ShipRemotes")
	ShipFleet.init(ShipClient, guard)
	ShipFooting.init(ShipClient, guard, remotes.Rider)
	ShipHelm.init(ShipClient, remotes.Input)
	ShipStation.init(ShipClient)
	ShipControls.start(ShipClient.reading)
	ShipHud.build()
	local function quality()
		local level = player:GetAttribute("Quality") or 2
		for _, part in { ShipView, ShipFire, ShipLine, ShipSpray, ShipCrew } do
			part.setQuality(level)
		end
	end
	quality()
	table.insert(cons, player:GetAttributeChangedSignal("Quality"):Connect(quality))
	table.insert(cons, remotes.State.OnClientEvent:Connect(function(...)
		if not guard:run("the server's word", ShipFleet.state, ...) then
			guard:forget("the server's word") -- no rest here: the next word is about another moment, perhaps another ship
		end
	end))
	table.insert(cons, remotes.Rider.OnClientEvent:Connect(ShipFooting.onRider))
	table.insert(cons, remotes.Event.OnClientEvent:Connect(function(name, ...)
		local fn = ShipEvents.on[name] or ShipStation.on[name]
		if fn then
			fn(...)
		end
	end))
	ShipStation.start()
	-- before the camera scripts and the body's own step, so the deck and the feet move in the same frame
	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 1, frame)
	table.insert(cons, Ships:GetAttributeChangedSignal("Measure"):Connect(measure))
	remotes.Ask:FireServer("list")
end

function ShipClient.stop()
	RunService:UnbindFromRenderStep(BIND)
	for _, c in cons do
		c:Disconnect()
	end
	table.clear(cons)
	ShipClient.letGo()
	ShipFooting.stop()
	ShipStation.stop()
	ShipControls.stop()
	ShipHands.clear()
	ShipFleet.stop()
	remotes = nil
end

return ShipClient
