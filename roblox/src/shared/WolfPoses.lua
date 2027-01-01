--!strict
-- Purpose: how the wolf form looks at a moment on this client: stands, prowls, runs on all fours, howls, rakes, bites, is struck, falls; its neck follows whom it hunts.
-- Dependencies: WolfData, WolfRig, WolfClips, CreatureClips. CreaturePoses.WolfHis and .WolfHers are made here.
-- Public: of(kind) -> { Parts, new, update, show, drop } as CreaturePoses describes them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("WolfData")) :: any
local RIG = require(ReplicatedStorage:WaitForChild("WolfRig")) :: any
local BOOKS = require(ReplicatedStorage:WaitForChild("WolfClips")) :: any
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any

local CFG = {
	Ease = { Idle = 0.35, Walk = 0.3, Run = 0.26, Howl = 0.3, Rake = 0.16, Bite = 0.16, Hit = 0.05, Die = 0.08 }, -- seconds into each clip
	Follow = 8, -- how fast its steps follow how fast it goes
	Away = 2.5, -- studs a second: faster than this, and it forgets the blow
	Go = 0.9, Stop = 0.5, -- studs a second from which on it walks, and under which it stands again
	Down = 1.9, Up = 1.5, -- times its walking pace from which on it goes down on all fours, and under which it rises
	Turning = 1.1, -- studs a second its feet go for every radian a second it turns on the spot
	Look = { Most = 1, Speed = 6, Down = 0.4 }, -- radians its neck turns at most, how fast it follows, radians up or down
}
local NECK = { "Neck1", "Neck2", "Head" }
local PLAYS = { stunned = "Hit", dying = "Die", alert = "Howl" } -- the clip that belongs to a mode; a strike plays the one named by Move

local WolfPoses = {}

-- Which way it goes on its feet now, with a gap between two paces so that it never flutters between them.
local function gait(was: string, pace: number, walk: number): string
	if pace < (if was == "Idle" then CFG.Go else CFG.Stop) then return "Idle" end
	return if pace > walk * (if was == "Run" then CFG.Up else CFG.Down) then "Run" else "Walk"
end

function WolfPoses.of(kind: string): any
	local who = DATA.Who[kind]
	local parts = RIG.Bones[who]
	local Looks = { Parts = parts }

	-- the bones that carry its neck, from the ground up
	local spine: { string } = {}
	local link = parts[NECK[1]].parent
	while link do
		table.insert(spine, 1, link)
		link = parts[link].parent
	end

	function Looks.new(seed: number): any
		return { pose = {}, mix = CLIPS.mix(), clips = BOOKS.of(who), clip = "", at = nil, step = seed * 0.37 % 1, idle = seed * 137 % 720, look = 0, nod = 0 }
	end

	function Looks.update(body: any, dt: number, since: number): ({ [string]: CFrame }, CFrame, any, number?, number?)
		local own, state, model = body.own, body.state, body.model
		local clips: any, pose, only = state.clips, state.pose, own.only
		local frames = clips.frames
		local dying = body.hum.Health <= 0
		local place = body.root.CFrame * CFrame.new(0, -body.lift, 0)

		-- how fast it goes, from where it is drawn
		local was = own.place
		if was and dt > 0 then
			local way = was:PointToObjectSpace(place.Position)
			local _, about = was:ToObjectSpace(place):ToEulerAnglesYXZ()
			local pace = math.clamp(-way.Z / dt, -10, 30) + math.abs(math.clamp(about / dt, -5, 5)) * CFG.Turning
			own.pace += (pace - own.pace) * (1 - math.exp(-CFG.Follow * dt))
		else
			own.pace = own.pace or 0
		end
		own.place = place

		local mode = model:GetAttribute("Mode")
		local clip: string? = if dying then PLAYS.dying elseif mode == "strike" then model:GetAttribute("Move") else PLAYS[mode]
		-- struck: it finishes what the blow began, unless it has to go somewhere or strikes
		if mode == "stunned" and not dying then
			own.struck, own.struckAt = since, model:GetAttribute("At")
		elseif own.struck then
			own.struck += dt
			if clip or own.pace > CFG.Away or own.struck * 60 >= frames.Hit then own.struck = nil else clip, since = "Hit", own.struck end
		end
		if clip and not dying and (not frames[clip] or since * 60 >= frames[clip]) then clip = nil end
		local played = clip ~= nil
		local now: string = clip or gait(state.clip, own.pace, clips.walk)
		local key = if now == "Hit" then own.struckAt elseif played then model:GetAttribute("At") else nil
		if now ~= state.clip or key ~= state.at then
			CLIPS.start(state.mix, CFG.Ease[now])
			state.clip, state.at = now, key
		end

		if played then
			clips.book:sample(now, math.min(since * 60, frames[now]), pose, only) -- a dead one keeps the last picture
		elseif now == "Idle" then
			state.idle = (state.idle + dt * 60) % frames.Idle
			clips.book:sample("Idle", state.idle, pose, only)
		else -- its feet hold the ground: the clip goes on by the way it has gone
			state.step = (state.step + own.pace / (if now == "Walk" then clips.walk else clips.run) * dt * 60 / frames[now]) % 1
			clips.book:sample(now, state.step * frames[now], pose, only)
		end

		-- its neck follows whom it hunts, except while a clip has the word; turned about the world's axes, as its back may lie level
		local head = body.prey and body.prey:FindFirstChild("Head")
		local want, bend = 0, 0
		if head and not played then
			local to = place:PointToObjectSpace(head.Position) - parts.Head.pivot
			want = math.clamp(math.atan2(-to.X, -to.Z), -CFG.Look.Most, CFG.Look.Most)
			bend = math.clamp(math.atan2(to.Y, Vector3.new(to.X, 0, to.Z).Magnitude), -CFG.Look.Down, CFG.Look.Down) * 0.6
		end
		local ease = 1 - math.exp(-CFG.Look.Speed * dt)
		state.look += (want - state.look) * ease
		state.nod += (bend - state.nod) * ease
		if math.abs(state.look) > 0.002 or math.abs(state.nod) > 0.002 then
			local above = CFrame.identity
			for _, name in spine do
				if pose[name] then above *= pose[name].Rotation end
			end
			local turn = CFrame.Angles(0, state.look / #NECK, 0) * CFrame.Angles(state.nod / #NECK, 0, 0)
			for _, name in NECK do
				local cf = pose[name]
				if cf then
					pose[name] = above:Inverse() * turn * above * cf.Rotation + cf.Position
					above *= pose[name].Rotation
				end
			end
		end

		CLIPS.apply(state.mix, pose, dt)
		own.since = since
		return pose, place
	end

	function Looks.show(body: any)
		-- the bones of the mesh for this distance, for the next picture
		local shape = body.meshes.shapes[""]
		if shape then body.own.only = if next(shape.sets[shape.detail].bones) then shape.sets[shape.detail].bones else nil end
	end

	function Looks.drop() end

	return Looks
end

return WolfPoses
