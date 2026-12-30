--!strict
-- Purpose: a player who holds a post works there with their own body, moved exactly like the hired hand who stood there before: wheel, halyard, bows, planks, lookout.
-- Dependencies: Muster, ShipDeck, ShipSim, ShipCrew, SailorPose; ReplicatedStorage.CharacterLayers (the line [ElysiumShips] in it lays the work over walking and fighting). Client only; looks, never rules.
-- Public: ShipHands.frame(now, dt, ships), .fired(ship, battery), .JOBS, .clear().
--
-- Every client does this for every player it sees at a post, so nothing about it crosses the network: who holds which post is known to all (ShipCrew.held).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local Muster = require(Ships:WaitForChild("Muster")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipCrew = require(Ships:WaitForChild("ShipCrew")) :: any
local SailorPose = require(Ships:WaitForChild("SailorPose")) :: any
local Layers = require(ReplicatedStorage:WaitForChild("CharacterLayers")) :: any

local CFG = {
	Near = 1.6, -- studs from the place at which the work begins; further off they simply walk about
	Still = 3, -- studs a second along the deck above which it stops
	In = 0.35, Out = 0.22, -- seconds to settle into the work, and out of it
	Range = 220, -- studs from the camera
	Kick = 0.45, -- seconds a bow's stock throws its gunner back
	Tall = 3, -- studs from the soles to the middle of a figure of ordinary height
}

local ShipHands = {}
-- what each post looks like. sails, mend and watch are the hired hands' own movements
ShipHands.JOBS = { helm = "helm", sails = "haul", port = "aim", starboard = "aim", fore = "aim", oil = "cask", mend = "mend", watch = "look" } :: { [string]: string }

type Hand = { char: Model, weight: number, down: number, x: number, z: number, work: any, seen: number }
local hands: { [number]: Hand } = {}
local kicks: { [string]: number } = {}
local frameNo = 0

local function place(ship: any, post: string): (any, any)
	if post == "mend" and ship.mending then
		local stage = ShipDeck.stage(ship.hull)
		if stage then
			return { x = stage.x, y = stage.y, z = stage.z + ShipCrew.Apart, yaw = stage.side * math.pi / 2 }, stage
		end
	end
	return Muster.post(ship.hull, post), nil
end

local function let(userId: number, hand: Hand)
	hands[userId] = nil
	local state = Layers.peek(hand.char)
	if state and state.work == hand.work then
		state.work = nil
	end
end

-- The joints of a pose as turns against the part they hang on, which is what CharacterLayers lays over a character.
local function turn(work: any, joints: any, deck: CFrame, tall: number)
	local function at(name: string): CFrame
		return (deck * joints[name]).Rotation
	end
	local hip, back = at("hip"), at("back")
	local t = work.turn
	t.R, t.W, t.N = hip, hip:Inverse() * back, back:Inverse() * at("head")
	work.shift = (deck * joints.hip).Position - Vector3.new(0, 3 * tall, 0)
	for _, s in { "R", "L" } do
		local upper, lower, thigh, shin = at("UpperArm" .. s), at("LowerArm" .. s), at("UpperLeg" .. s), at("LowerLeg" .. s)
		t[s .. "S"], t[s .. "E"], t[s .. "W"] = back:Inverse() * upper, upper:Inverse() * lower, CFrame.identity
		t[s .. "H"], t[s .. "K"], t[s .. "A"] = hip:Inverse() * thigh, thigh:Inverse() * shin, shin:Inverse() * at("Foot" .. s)
	end
end

local function one(ship: any, id: number, post: string, userId: number, now: number, dt: number, eye: Vector3): boolean
	local other = Players:GetPlayerByUserId(userId)
	local char = other and other.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local p, stage = place(ship, post)
	if not char or not root or not p or (root.Position - eye).Magnitude > CFG.Range or char:GetAttribute("SeaSwim") then
		return false
	end
	local hand = hands[userId]
	if hand and hand.char ~= char then
		let(userId, hand)
		hand = nil :: any
	end
	local pose = ship.predict.pose
	local at = root.Position
	local x, _, z = ShipSim.toShip(pose, at.X, at.Y, at.Z)
	if not hand then
		hand = { char = char, weight = 0, down = 0, x = x, z = z, work = { turn = {}, shift = Vector3.zero, weight = 0 }, seen = 0 }
		hands[userId] = hand
	end
	local speed = math.sqrt((x - hand.x) ^ 2 + (z - hand.z) ^ 2) / math.max(dt, 1 / 240)
	hand.x, hand.z, hand.seen = x, z, frameNo
	local on = (x - p.x) ^ 2 + (z - p.z) ^ 2 < CFG.Near ^ 2 and speed < CFG.Still and not ship.sinkingAt
	hand.weight = math.clamp(hand.weight + (on and dt / CFG.In or -dt / CFG.Out), 0, 1)
	local state = Layers.get(char)
	if hand.weight <= 0 then
		if state.work == hand.work then
			state.work = nil
		end
		return true
	end
	local job = ShipHands.JOBS[post]
	local hum = char:FindFirstChildOfClass("Humanoid")
	if post == "mend" and not ship.mending then
		job = "stand"
	end
	local phase = ShipCrew.phase(ship.hull, post)
	local grip = nil
	if post == "helm" then
		job = ShipCrew.steering(ship.hull)
		local tall = (hum and hum.HipHeight > 0 and root.Size.Y / 2 + hum.HipHeight or CFG.Tall) / 3
		grip = ShipDeck.grip(ship.hull, p, tall, tall, now, ship.predict.sim.sail, ship.predict.sim.rudder)
	end
	local what = SailorPose.at(job, now, phase, grip)
	if job == "aim" then
		local since = now - (kicks[id .. post] or -10)
		if since < CFG.Kick then
			local k = since < 0.06 and since / 0.06 or 1 - (since - 0.06) / (CFG.Kick - 0.06)
			what = SailorPose.mix(what, SailorPose.at("kick", now, phase), k)
		end
	end
	local afraid = ShipCrew.fear(ship.crew.peril, phase, job)
	if afraid > 0 then
		what = SailorPose.mix(what, SailorPose.at("cling", now, phase, { { ship.crew.hole - p.yaw } }), afraid)
	end
	if ship.predict.input.brace and post ~= "helm" and not stage then
		hand.down = math.min(hand.down + dt / 0.16, 1)
	else
		hand.down = math.max(hand.down - dt / 0.5, 0)
	end
	if hand.down > 0 then
		local k = hand.down
		what = SailorPose.mix(what, SailorPose.at("brace", now, phase), k * k * (3 - 2 * k))
	end
	-- the body stands upright on its own two feet; the work is where the leaning deck is
	local tall = CFG.Tall
	if hum and hum.HipHeight > 0 then
		tall = root.Size.Y / 2 + hum.HipHeight
	end
	tall /= 3
	local wx, wy, wz = ShipSim.toWorld(pose, p.x, p.y, p.z)
	local ship0 = CFrame.new(wx, wy, wz) * CFrame.Angles(0, pose.yaw, 0) * CFrame.Angles(pose.pitch, 0, 0) * CFrame.Angles(0, 0, pose.roll)
	local spot = ship0 * CFrame.Angles(0, p.yaw, 0)
	local up = spot:VectorToObjectSpace(Vector3.yAxis)
	local deck = (root.CFrame * CFrame.new(0, -3 * tall, 0)):Inverse() * spot
	turn(hand.work, SailorPose.joints(what, tall, tall, up.X, up.Z), deck, tall)
	hand.work.weight = hand.weight * hand.weight * (3 - 2 * hand.weight)
	state.work = hand.work
	return true
end

-- ships: every ship this client draws, by id. After the riders are on their planks and before the bodies are drawn.
function ShipHands.frame(now: number, dt: number, ships: { [number]: any })
	frameNo += 1
	local lens = workspace.CurrentCamera
	local eye = lens and lens.CFrame.Position or Vector3.zero
	for id, ship in ships do
		for post, userId in ship.crew.holds do
			if post ~= "helm" then
				one(ship, id, post, userId, now, dt, eye)
			end
		end
		local steering = ship.helm and hands[ship.helm]
		if ship.helm and ship.helm ~= 0 and not (steering and steering.seen == frameNo) then -- the wheel's news may lag behind the posts': one body, one post
			one(ship, id, "helm", ship.helm, now, dt, eye)
		end
	end
	for userId, hand in hands do
		if hand.seen ~= frameNo then -- gave up the post, went over the side or left
			hand.weight -= dt / CFG.Out
			hand.work.weight = math.max(hand.weight, 0)
			if hand.weight <= 0 or not hand.char.Parent then
				let(userId, hand)
			end
		end
	end
end

function ShipHands.fired(id: number, battery: string, now: number)
	kicks[id .. (battery == "swivel" and "fore" or battery)] = now
end

function ShipHands.clear()
	for userId, hand in hands do
		let(userId, hand)
	end
	table.clear(kicks)
end

return ShipHands
