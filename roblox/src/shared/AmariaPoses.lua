--!strict
-- Purpose: how Amaria's corrupted people look at a moment on this client: they stand, go as fast as they really go, get up from their rest, strike, are struck, and go part by part.
-- Dependencies: AmariaData, AmariaRig, AmariaClips, AmariaMist, AmariaStrands, AmariaRestPoses, CreatureClips. CreaturePoses.Amaria<Wish><Stage> are made here.
-- Public: of(kind) -> { Parts, new, update, show, drop } as CreaturePoses describes them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("AmariaData")) :: any
local RIG = require(ReplicatedStorage:WaitForChild("AmariaRig")) :: any
local BOOKS = require(ReplicatedStorage:WaitForChild("AmariaClips")) :: any
local MIST = require(ReplicatedStorage:WaitForChild("AmariaMist")) :: any
local STRANDS = require(ReplicatedStorage:WaitForChild("AmariaStrands")) :: any
local REST = require(ReplicatedStorage:WaitForChild("AmariaRestPoses")) :: any
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any

local CFG = {
	Ease = { Idle = 0.4, Walk = 0.3, Strike = 0.15, Hit = 0.05, Die = 0.1, Rest = 0.4, Rise = 0.3 }, -- seconds into each clip
	Follow = 8, -- how fast its steps follow how fast it goes
	Away = 1.6, -- studs a second: faster than this, and it forgets the blow
	Go = 0.6, Stop = 0.35, -- studs a second from which on it walks, and under which it stands again
	Turning = 1.1, -- studs a second its feet go for every radian a second it turns on the spot
	Settle = 3, -- seconds one that can rest stands still, hunting nobody, before it lies down again
}
local PLAYS = { strike = "Strike", stunned = "Hit", dying = "Die" } -- the clip that belongs to a mode
local FPS = 60

local function within(now: number, span: { number }): number
	return math.clamp((now - span[1]) / math.max(span[2] - span[1], 0.01), 0, 1)
end

local AmariaPoses = {}

function AmariaPoses.of(kind: string): any
	if DATA.Rest[kind] then return REST.of(kind) end -- a shadow has no bones to bake
	local who = DATA.Who[kind]
	local hidden, mist = DATA.Hidden[who], DATA.Mist[who]
	local strands = DATA.Strands[who] and STRANDS.new(who)
	local Looks = { Parts = RIG[who] }

	function Looks.new(seed: number): any
		local clips = BOOKS.of(who)
		return { pose = {}, mix = CLIPS.mix(), clips = clips, clip = "", at = nil, step = seed * 0.37 % 1, idle = seed * 137 % clips.frames.Idle, up = 0, still = 0 }
	end

	-- One that rests lies as long as nobody is there; it gets up once, and lies down again the same way. Returns the clip and its picture, or nil once it stands.
	local function rising(state: any, roams: boolean, pace: number, dt: number): (string?, number)
		local most = state.clips.frames.Rise
		if not most then return nil, 0 end
		state.still = if roams and pace < CFG.Stop then state.still + dt else 0
		local down = roams and (state.up == 0 or state.up < most or state.still > CFG.Settle)
		state.up = math.clamp(state.up + (if down then -dt else dt) * FPS, 0, most)
		if state.up >= most then return nil, 0 end
		if state.up > 0 then return "Rise", state.up end
		state.rest = ((state.rest or 0) + dt * FPS) % state.clips.frames.Rest
		return "Rest", state.rest
	end

	function Looks.update(body: any, dt: number, since: number): ({ [string]: CFrame }, CFrame)
		local own, state, model = body.own, body.state, body.model
		local clips: any, pose = state.clips, state.pose
		local frames = clips.frames
		local dying = body.hum.Health <= 0
		local place = body.root.CFrame * CFrame.new(0, -body.lift, 0)

		-- how fast it goes, from where it is drawn
		local was = own.place
		own.pace = own.pace or 0
		if was and dt > 0 then
			local way = was:PointToObjectSpace(place.Position)
			local _, about = was:ToObjectSpace(place):ToEulerAnglesYXZ()
			local pace = math.clamp(-way.Z / dt, -12, 16) + math.abs(math.clamp(about / dt, -4, 4)) * CFG.Turning
			own.pace += (pace - own.pace) * (1 - math.exp(-CFG.Follow * dt))
		end
		own.place = place

		local mode = model:GetAttribute("Mode")
		local clip: string? = if dying then PLAYS.dying else PLAYS[mode]
		-- struck: it finishes what the blow began, unless it has to go somewhere or strikes
		if mode == "stunned" and not dying then
			own.struck, own.struckAt = since, model:GetAttribute("At")
		elseif own.struck then
			own.struck += dt
			if clip or own.pace > CFG.Away or own.struck * FPS >= frames.Hit then own.struck = nil else clip, since = "Hit", own.struck end
		end
		if clip and not dying and since * FPS >= frames[clip] then clip = nil end
		local key = if clip == "Hit" then own.struckAt elseif clip then model:GetAttribute("At") else nil
		local at = 0
		if clip then
			at = math.min(since * FPS, frames[clip]) -- a dead one keeps the last picture
			state.up = frames.Rise or 0
		else
			clip, at = rising(state, mode == "roam", own.pace, dt)
			if not clip then
				if own.pace < (if state.clip == "Walk" then CFG.Stop else CFG.Go) then
					state.idle = (state.idle + dt * FPS) % frames.Idle
					clip, at = "Idle", state.idle
				else -- its feet hold the ground: the clip goes on by the way it has gone
					state.step = (state.step + own.pace / clips.walk * dt * FPS / frames.Walk) % 1
					clip, at = "Walk", state.step * frames.Walk
				end
			end
		end
		if clip ~= state.clip or key ~= state.at then
			CLIPS.start(state.mix, CFG.Ease[clip :: string])
			state.clip, state.at = clip, key
		end
		clips.book:sample(clip, at, pose)
		if strands then strands:aim(own, pose, place, body.prey, if clip == "Strike" then at / FPS else nil, dt) end
		CLIPS.apply(state.mix, pose, dt)
		own.seconds = at / FPS
		return pose, place
	end

	-- How far a part has gone: 0 there, 1 gone.
	local function gone(state: any, name: string, seconds: number): number
		if name == "Two" then
			return if state.clip == "Die" then math.max(1 - within(seconds, { DATA.Two.from, DATA.Two.to }), within(seconds, state.clips.fades.Two)) else 1
		end
		if state.clip == "Die" then
			local span = state.clips.fades[name] or state.clips.fades.Body
			return within(seconds, span)
		end
		local span = hidden and hidden[name] and hidden[name][state.clip]
		return if span and seconds >= span[1] and seconds <= span[2] then 1 else 0
	end

	function Looks.show(body: any, _dt: number, _now: number, _dist: number, _dark: number, faded: number)
		local own, state, view = body.own, body.state, body.meshes
		local seconds = own.seconds or 0
		for name, shape in view.shapes do
			local away = math.max(faded, gone(state, name, seconds))
			for _, piece in shape.sets[shape.detail].pieces do
				local clear = piece:GetAttribute("Clear") or 0 -- a skin one sees through
				local wanted = 1 - math.floor((1 - clear) * (1 - away) * 40 + 0.5) / 40
				if piece.Transparency ~= wanted then piece.Transparency = wanted end
			end
		end
		if not mist then return end
		local airs = state.clip == "Die" and seconds >= mist.from and seconds < mist.to
		if airs and not own.mist and not own.misted then
			own.mist, own.misted = MIST.start(own.place, mist.wide, mist.high), true
		elseif own.mist and not airs then
			MIST.stop(own.mist)
			own.mist = nil
		end
	end

	function Looks.drop(body: any)
		if body.own.mist then MIST.stop(body.own.mist) end
		body.own.mist = nil
	end

	return Looks
end

return AmariaPoses
