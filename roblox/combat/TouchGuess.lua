--!strict
-- Purpose: where your own weapon meets a body on your own screen, before the server's word arrives: the clip can then stop in the target at any
--   ping. It is only for the eye. Who is hit, and what it does, stays with CombatServer, whose sweep this repeats.
-- Dependencies: Kinematics, Clips, HitboxData.
-- Public: TouchGuess.body(char, root, player) -> Body?; sweep(play, frame, aim, bodies) -> body?, touched; ahead(play, frame, aim, body) -> boolean.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KIN = require(ReplicatedStorage:WaitForChild("Kinematics")) :: any
local CLIPS = require(ReplicatedStorage:WaitForChild("Clips")) :: any
local BOXES = require(ReplicatedStorage:WaitForChild("HitboxData"))

export type Body = { char: Model, at: CFrame, scale: number, stance: string }
export type Aim = { root: CFrame, rig: any, wdef: any, weapon: string? } -- who strikes: the root part's CFrame, the rig (Kinematics) and the weapon with its name

local TouchGuess = {}

local LYING_IN = { knockdown = true, downed = true }
local UNTOUCHED = { dead = true, dash = true } -- a dash may slip the blow: that is for the server to say
local SAMPLES, LOOK = 8, 0.25 -- samples a frame, as the server; frames between two samples of a whole swing
local CLOSE = 1.3 -- studs: a swing that passes this near a body it wounds has met it, to the eye

local function sheltered(at: Vector3): boolean
	for _, zone in CollectionService:GetTagged("NoPvP") do
		if zone:IsA("BasePart") then
			local p, h = zone.CFrame:PointToObjectSpace(at), zone.Size / 2
			if math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z then return true end
		end
	end
	return false
end

-- The body of someone a blow can meet, as HitboxData.Body has it, or nil. `player`: you strike at another player's body.
function TouchGuess.body(char: Model, root: BasePart, player: boolean?): Body?
	local phase = char:GetAttribute("CombatPhase")
	if type(phase) ~= "string" or UNTOUCHED[phase] or (player and sheltered(root.Position)) then return nil end
	local lying = LYING_IN[phase]
	return { char = char, at = if lying then CFrame.new(root.Position) else root.CFrame, scale = char:GetScale(), stance = if lying then "lying" else "stand" }
end

local function gapTo(at: CFrame, body: Body, p0: Vector3, p1: Vector3): number
	return BOXES.bodyGap(KIN.segDist, at, body.scale, body.stance, p0, p1)
end

local scratch = {}
-- The weapon at frame `at` of `clip`, seen from the root part, as the server holds it for the test.
local function weapon(clip: any, at: number, move: any, aim: Aim): (Vector3?, Vector3)
	local pose, roll, yaw, _, sink = CLIPS.sample(clip, at, scratch)
	pose.yaw, pose.drop = yaw, clip.settle and sink * (aim.rig.scale or 1) or nil
	local base, tip, blade = KIN.striker(aim.rig, pose, aim.wdef, move.src, roll)
	pose.yaw, pose.drop = nil, nil
	if not base then return nil, Vector3.zero end
	if clip.type == "thrust" and blade and blade.grip and move.src ~= "Butt" then
		base = blade.grip.Position + blade.axis * math.min(0.5, (tip - blade.grip.Position).Magnitude)
	end
	return base, tip
end

-- A clip's whole swing, sampled once: it is the same at every blow.
type Swing = { scale: number, at: { number }, base: { Vector3 }, tip: { Vector3 } }
local swings: { [any]: Swing } = setmetatable({}, { __mode = "k" }) :: any
local function swingOf(clip: any, play: any, aim: Aim): Swing
	local swing = swings[clip]
	if swing and swing.scale == aim.rig.scale then return swing end
	swing = { scale = aim.rig.scale, at = {}, base = {}, tip = {} }
	for at = play.clip.marks.HitStart, play.clip.marks.HitEnd, LOOK do
		local base, tip = nil, Vector3.zero
		if CLIPS.wounds(play.clip, at) then base, tip = weapon(clip, at, play.move, aim) end
		if base then
			table.insert(swing.at, at)
			table.insert(swing.base, base)
			table.insert(swing.tip, tip)
		end
	end
	swings[clip] = swing
	return swing
end

-- The first frame from `from` on in which `clip` meets the body, if any.
local function meets(clip: any, from: number, play: any, aim: Aim, body: Body): number?
	local swing = swingOf(clip, play, aim)
	local there, wide = aim.root:ToObjectSpace(body.at), BOXES.radius(aim.weapon, play.move.src)
	for i, at in swing.at do
		if at >= from then
			local tip = swing.tip[i]
			if gapTo(there, body, swing.base[i], tip) <= wide then return at end
			if i > 1 and at - swing.at[i - 1] <= LOOK and gapTo(there, body, swing.tip[i - 1], tip) <= wide then return at end
		end
	end
	return nil
end

-- Will the swing you see still meet this body?
function TouchGuess.ahead(play: any, frame: number, aim: Aim, body: Body): boolean
	return meets(play.clip, frame, play, aim, body) ~= nil
end

-- Follows the weapon you see from where the last call ended up to `frame`: the first body it meets, and the frame of the clip in which it does.
-- The swing that wounds (clip.hit) may differ from the one you see. It has to meet the body too, at any time; and where the one you see
-- only passes close by, it stops at its nearest. `play.met[char]`: what was met already.
function TouchGuess.sweep(play: any, frame: number, aim: Aim, bodies: { Body }): (Body?, number)
	local clip, move, marks = play.clip, play.move, play.clip.marks
	local from, to = math.max(play.swept or 0, marks.HitStart), math.min(frame, marks.HitEnd)
	if to <= from then return nil, 0 end
	local steps = math.clamp(math.ceil((to - from) * SAMPLES), 1, 32)
	local wide = BOXES.radius(aim.weapon, move.src)
	local last: Vector3?, refused: { [Model]: boolean } = play.sweptTip, {}
	for i = if last then 1 else 0, steps do
		local at = from + (to - from) * i / steps
		if not CLIPS.wounds(clip, at) then last = nil continue end -- between the two blows of a critical
		local base, tip = weapon(clip, at, move, aim)
		if not base then return nil, 0 end
		local a, b = aim.root * base, aim.root * tip
		for _, body in bodies do
			local met = play.met[body.char]
			if not met then
				met = { near = math.huge }
				play.met[body.char] = met
			end
			if not refused[body.char] and (not met.shown or (move.rehit and at - met.shown >= move.rehit)) then
				local gap = gapTo(body.at, body, a, b)
				if gap > wide and last then gap = math.min(gap, gapTo(body.at, body, last, b)) end
				gap -= wide
				local passed = gap > met.near + 0.02 and met.near <= CLOSE and not meets(clip, at, play, aim, body)
				if gap <= 0 or passed then
					local wound = meets(clip.hit or clip, if met.wound then met.wound + move.rehit else 0, play, aim, body)
					if wound then
						met.shown, met.wound, met.near = at, wound, math.huge
						play.swept, play.sweptTip = at, b
						return body, at
					end
					refused[body.char] = true -- (not asked again before the next frame)
				end
				met.near = math.min(met.near, gap)
			end
		end
		last = b
	end
	play.swept, play.sweptTip = to, last
	return nil, 0
end

return TouchGuess
