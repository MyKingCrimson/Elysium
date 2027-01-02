--!strict
-- Purpose: how a boulder crab looks at a moment on this client: a boulder, the crab breaking out of it, standing, on its way to the sea with every foot on the ground that is there.
-- Dependencies: BoulderData, BoulderRig, BoulderClips, BoulderFeet, BoulderLiving, BoulderWay, BoulderDust, CreatureClips, CreatureData, QualityService. CreaturePoses.Boulder<Name> are made here.
-- Public: of(kind) -> { Parts, new, wait, update } as CreaturePoses describes them; wait(body, dist, ahead) -> seconds between two pictures now, or nil: none (CreatureClient asks, boulder/patches.py).
--
-- The model carries Mode (roam or asleep, waking, idle, walking), At, and Site, if it lies at one of BoulderSites. All else follows from the time.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("BoulderData")) :: any
local RIG = require(ReplicatedStorage:WaitForChild("BoulderRig")) :: any
local BOOKS = require(ReplicatedStorage:WaitForChild("BoulderClips")) :: any
local FEET = require(ReplicatedStorage:WaitForChild("BoulderFeet")) :: any
local LIVING = require(ReplicatedStorage:WaitForChild("BoulderLiving")) :: any
local WAY = require(ReplicatedStorage:WaitForChild("BoulderWay")) :: any
local DUST = require(ReplicatedStorage:WaitForChild("BoulderDust")) :: any
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any
local VIEW = (require(ReplicatedStorage:WaitForChild("CreatureData")) :: any).View
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local LOOK, LIFE = DATA.Look, DATA.Life
-- what shows close by, asleep and awake, and far off, where all of it is one mesh
local ASLEEP = { Main = true, Top = true, Trees = true, Glow = true }
local AWAKE = { Main = true, Top = true, Trees = true, Glow = true, Limbs = true }
local WHOLE = { Main = true }

local BoulderPoses = {}

local function ground(at: Vector3): number?
	return (DUST.ground(at))
end

function BoulderPoses.of(kind: string): any
	local who = DATA.Who[kind]
	local rig, info = RIG[who], BOOKS.Info[who]
	local frames = info.frames
	local Looks = { Parts = rig.Body }

	function Looks.new(seed: number): any
		return { pose = {}, mix = CLIPS.mix(), feet = FEET.new(rig.Body, rig.Feet, info, LOOK.Claws[who]), raised = {}, hands = { L = {}, R = {} }, living = LIVING.new(rig.Body, info, #kind * 7 + string.byte(kind, 8), LOOK.Free[who]), mode = "", idle = 0, seed = seed }
	end

	function Looks.wait(body: any, dist: number, ahead: number): number?
		local own, mode = body.own, body.model:GetAttribute("Mode")
		own.dist = dist
		if dist > LOOK.Far then return nil end
		if mode == "roam" or mode == "asleep" then return 1 / LOOK.SleepHz end
		if ahead < -body.wide then return 1 / LOOK.SleepHz end -- behind the camera
		return 1 / (if dist < LOOK.Close then VIEW.NearHz[QualityService.GetLevel()] or 240 elseif dist < LOOK.Way then LOOK.WayHz else LOOK.FarHz)
	end

	local function raise(body: any, at: Vector3, strength: number)
		if (body.own.dist or 0) > LOOK.Dust then return end
		local y, colour = DUST.ground(at)
		DUST.puff(Vector3.new(at.X, y or at.Y, at.Z), strength, colour)
	end

	-- Standing, its foot and its claws at a moment; w: how much of it.
	local function hands(state: any, t: number, w: number)
		local feet, living = state.feet, state.living
		LIVING.foot(living, t, state.raised)
		state.raised.high *= w
		state.raised.by *= w
		for side, hand in state.hands do
			LIVING.claw(living, t, side, hand)
			hand.by *= w
			hand.press *= w
		end
		feet.raised, feet.claws = state.raised, state.hands
	end

	-- The weight comes down: what lies loose on the shell falls off it on that side, and the ground gives dust.
	local function falls(body: any, pose: { [string]: CFrame }, origin: CFrame, before: number, t: number)
		if (body.own.dist or 0) > LOOK.Dust then return end
		local state = body.state
		for _, event in LIVING.landed(state.living, before, t) do
			local legs = if event.kind == "weight" then info.feet else { [event.leg or ""] = true }
			if event.kind == "claw" then
				for _, arm in state.feet.arms do if arm.side == event.arm and arm.lies then raise(body, arm.lies, 0.8 * state.living.size) end end
			else
				for _, leg in state.feet.legs do
					if legs[leg.name] and leg.lies and leg.rest.X * event.side > 0 then raise(body, leg.lies, 0.7 * event.strength * state.living.size) end
				end
			end
			local shell = origin * CFrame.new(rig.Body.Body.pivot) * (pose.Body or CFrame.identity)
			for i, at in LOOK.Loose do
				if event.kind == "weight" or i == 1 then DUST.shed(shell * (Vector3.new(at.X * event.side, at.Y, at.Z) * state.living.size), event.strength, state.living.size) end
			end
		end
	end

	function Looks.update(body: any, dt: number, since: number): ({ [string]: CFrame }, CFrame, any, number?, number?)
		local own, state, model = body.own, body.state, body.model
		local pose, feet = state.pose, state.feet
		local mode = model:GetAttribute("Mode")
		local site = model:GetAttribute("Site")
		if not own.lay or mode == "roam" or mode == "asleep" then own.lay = body.root.CFrame * CFrame.new(0, -body.lift, 0) end
		if not own.way or own.site ~= site then own.site, own.way = site, (site and WAY.of(site)) or WAY.ahead(who, own.lay) end
		local way, origin, fade = own.way, own.lay, nil
		if site and mode ~= "roam" then origin = way:lies() end -- not where the network last moved it
		if mode == "roam" then mode = "asleep" end

		if mode ~= state.mode then
			if mode == "asleep" or mode == "waking" then FEET.drop(feet) state.stood = nil end
			CLIPS.start(state.mix, math.max(LOOK.Mix[mode] or 0, 0.001))
			-- whoever comes late does not see what has long passed
			state.dust, state.mode = since, mode
		end

		local near = (own.dist or 0) < LOOK.Way -- farther off nobody sees it breathe
		feet.live, feet.raised, feet.claws = nil, nil, nil
		if mode == "asleep" then
			if not own.still then
				own.still = {}
				BOOKS.of(who).body:sample("Asleep", 0, own.still)
			end
			for name, cf in own.still do pose[name] = cf end
			CLIPS.apply(state.mix, pose, 1)
		elseif mode == "waking" then
			BOOKS.of(who).body:sample("Wake", math.min(since * 60, frames.Wake), pose)
			CLIPS.apply(state.mix, pose, 1)
			for _, event in info.dust do
				if event[1] > state.dust and event[1] <= since then raise(body, origin * event[2], event[3]) end
			end
			state.dust = since
		elseif mode == "idle" then
			BOOKS.of(who).body:sample("Idle", (since * 60) % frames.Idle, pose)
			CLIPS.apply(state.mix, pose, dt)
			local u = math.clamp(since / LOOK.Upright, 0, 1)
			u = u * u * (3 - 2 * u)
			origin = origin:Lerp(way:at(0), u)
			if near then
				feet.live = LIVING.body(state.living, since, nil, u)
				hands(state, since, u)
				LIVING.dress(state.living, pose, since, nil, u)
				if state.stood then falls(body, pose, origin, math.max(state.stood, since - 0.2), since) end
				state.stood = since
			end
			FEET.stand(feet, pose, origin, u, ground)
		else
			local gone = way:gone(since - LIFE.Set)
			origin = way:at(gone) * CFrame.new(0, -(LOOK.Low[who] or 0) * math.clamp(since / LIFE.Set, 0, 1), 0)
			BOOKS.of(who).body:sample("Walk", gone / (info.stride * info.turns) % 1 * frames.Walk, pose)
			CLIPS.apply(state.mix, pose, dt)
			local on = since - LIFE.Set
			if near then -- it comes out of its standing, into its stride
				local w = math.clamp(since / LIFE.Set, 0, 1)
				w = w * w * (3 - 2 * w)
				feet.live = LIVING.body(state.living, since, math.max(gone, 0), w)
				if state.stood and w < 1 then
					hands(state, state.stood + since, 1 - w)
					feet.live = LIVING.body(state.living, state.stood + since, nil, 1 - w) * feet.live
					LIVING.dress(state.living, pose, state.stood + since, nil, 1 - w)
				end
				LIVING.dress(state.living, pose, since, math.max(gone, 0), w)
			end
			if on < 0 then
				FEET.shuffle(feet, pose, origin, way, since / LIFE.Set, ground)
			else
				for _, at in FEET.walk(feet, pose, origin, way, gone, ground) do
					if gone < way.sea then raise(body, at, if who == "Young" then 0.5 else 1.1) end
				end
			end
			local left = way:seconds() + LIFE.Set - since
			fade = math.clamp(1 - left / LOOK.Under, 0, 1)
		end
		own.origin, own.mode, own.since = origin, mode, since

		local main = body.meshes.shapes.Main
		local shapes = if main and main.detail ~= "Near" then WHOLE elseif mode == "asleep" then ASLEEP else AWAKE
		return pose, origin, shapes, nil, if body.hum.Health > 0 then fade else nil
	end

	return Looks
end

return BoulderPoses
