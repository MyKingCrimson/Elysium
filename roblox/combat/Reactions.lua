-- Elysium: Ringbearers — whole-body reaction clips (shared)
-- ModuleScript in ReplicatedStorage, named "Reactions".
--
-- The small flinches (by body region), the parried recoil and the guard
-- break stay in HitReactions and are laid on top of whatever the body does
-- (ConditionClient). The reactions here take the whole body, so they are
-- keyframed clips like attacks: heavy stagger, knockdown, get-up, downed and
-- death. Nothing is a ragdoll: the body follows the keys, the root stays
-- upright and the pose sinks to the ground through the clip's `drop` track.
--
--   Reactions.clip(name, seconds, stance) -> clip (keys, len, drop track, hold)
--   lengths come from AnimConfig.React; the poses are stretched to fit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("AnimConfig"))
local Clips = require(ReplicatedStorage:WaitForChild("Clips"))

local R = {}

-- shared poses
local REEL = { W = { 25, 0, 0 }, N = { -10, 0, 0 }, R = { 20, 0, 0 }, RS = { 60, 0, 50 }, LS = { 60, 0, -50 }, RE = { 25, 0, 0 }, LE = { 25, 0, 0 },
	RH = { -10, 0, 0 }, LH = { 30, 0, 0 }, RK = { -30, 0, 0 }, LK = { -50, 0, 0 } }
local ON_BACK = { R = { 88, 0, 0 }, W = { 6, 0, 0 }, N = { -12, 0, 0 }, RS = { 20, 0, 70 }, LS = { 20, 0, -70 }, RE = { 20, 0, 0 }, LE = { 30, 0, 0 },
	RH = { -6, 0, 4 }, LH = { 8, 0, -4 }, RK = { -12, 0, 0 }, LK = { -34, 0, 0 }, RA = { 20, 0, 0 }, LA = { 20, 0, 0 } }
local SIT_UP = { R = { 40, 0, -14 }, W = { -30, 0, 0 }, N = { -8, 0, 0 }, RH = { 70, 0, 0 }, RK = { -110, 0, 0 }, LH = { 30, 0, 0 }, LK = { -90, 0, 0 },
	LS = { -30, 0, -30 }, LE = { 10, 0, 0 }, RS = { 40, 0, 10 }, RE = { 40, 0, 0 } }
local CROUCH = { R = { -15, 0, 0 }, W = { -10, 0, 0 }, RH = { 60, 0, 0 }, RK = { -100, 0, 0 }, LH = { 40, 0, 0 }, LK = { -95, 0, 0 },
	RS = { 30, 0, 8 }, LS = { 30, 0, -8 }, RE = { 40, 0, 0 }, LE = { 40, 0, 0 } }
local KNEEL = { R = { -20, 0, 0 }, W = { -25, 0, 0 }, N = { 25, 0, 0 }, RH = { 20, 0, 0 }, RK = { -110, 0, 0 }, LH = { 25, 0, 0 }, LK = { -115, 0, 0 },
	RS = { 35, 0, 10 }, RE = { 20, 0, 0 }, LS = { 35, 0, -10 }, LE = { 20, 0, 0 }, RA = { 40, 0, 0 }, LA = { 40, 0, 0 } }
local BUCKLE = { W = { -20, 0, 0 }, N = { 10, 0, 0 }, RH = { 30, 0, 0 }, RK = { -80, 0, 0 }, LH = { 30, 0, 0 }, LK = { -80, 0, 0 }, RS = { 10, 0, 16 }, LS = { 10, 0, -16 } }
local ON_FACE = { R = { -86, 0, 0 }, W = { -4, 0, 0 }, N = { -20, 30, 0 }, RS = { 150, 0, 30 }, LS = { 120, 0, -40 }, RE = { 40, 0, 0 }, LE = { 60, 0, 0 },
	RH = { 4, 0, 0 }, LH = { -6, 0, 0 }, RK = { -8, 0, 0 }, LK = { -20, 0, 0 }, RA = { -40, 0, 0 }, LA = { -40, 0, 0 } }
local STUMBLE_A = { W = { 18, 0, 0 }, N = { 12, 0, 0 }, R = { 8, 0, 0 }, RS = { 30, 0, 40 }, LS = { 30, 0, -40 }, RE = { 30, 0, 0 }, LE = { 30, 0, 0 },
	RH = { -20, 0, 0 }, RK = { -10, 0, 0 }, LH = { 25, 0, 0 }, LK = { -40, 0, 0 } }
local STUMBLE_B = { W = { 10, 6, 0 }, R = { 4, 0, 0 }, RH = { 10, 0, 0 }, RK = { -25, 0, 0 }, LH = { -10, 0, 0 }, LK = { -20, 0, 0 }, RS = { 15, 0, 25 }, LS = { 15, 0, -25 } }

local LIE = 2.35 -- studs the hips sink for a body lying flat

local function fr(seconds) return math.max(2, math.floor(seconds * CFG.FPS + 0.5)) end

local BUILD = {}
-- heavy hit: thrown off balance, a step back, then the stance is found again
BUILD.stagger = function(seconds, stance)
	local n = fr(seconds)
	return Clips.make("React:stagger", {
		{ f = 0, pose = stance },
		{ f = math.max(2, math.floor(n * 0.15)), pose = STUMBLE_A, ease = "out" },
		{ f = math.floor(n * 0.55), pose = STUMBLE_B, ease = "inout" },
		{ f = n, pose = stance, ease = "inout" },
	}, { kind = "react" }), { { 0, 0 }, { math.floor(n * 0.15), 0.12 }, { n, 0 } }
end
-- knockdown: reel, fall on the back, a small bounce, lie
BUILD.knockdown = function(seconds, stance)
	local n = fr(seconds)
	local fall = fr(CFG.React.Knockdown.fall)
	return Clips.make("React:knockdown", {
		{ f = 0, pose = stance },
		{ f = math.floor(fall * 0.3), pose = REEL, ease = "out" },
		{ f = fall, pose = ON_BACK, ease = "in" },
		{ f = n, pose = ON_BACK },
	}, { kind = "react" }), { { 0, 0 }, { math.floor(fall * 0.3), 0.3, "out" }, { fall, LIE, "in" }, { fall + 4, LIE - 0.18, "out" }, { fall + 8, LIE, "in" }, { n, LIE } }, true
end
-- get-up: roll to sitting, gather the legs, rise into the stance
BUILD.getup = function(seconds, stance)
	local n = fr(seconds)
	return Clips.make("React:getup", {
		{ f = 0, pose = ON_BACK },
		{ f = math.floor(n * 0.35), pose = SIT_UP, ease = "inout" },
		{ f = math.floor(n * 0.7), pose = CROUCH, ease = "inout" },
		{ f = n, pose = stance, ease = "out" },
	}, { kind = "react" }), { { 0, LIE }, { math.floor(n * 0.35), 1.5 }, { math.floor(n * 0.7), 0.9 }, { n, 0, "out" } }
end
-- downed (out of health, waiting for the execution or to get back up): on the knees
BUILD.downed = function(_, stance)
	return Clips.make("React:downed", {
		{ f = 0, pose = stance },
		{ f = 10, pose = BUCKLE, ease = "out" },
		{ f = 26, pose = KNEEL, ease = "inout" },
	}, { kind = "react" }), { { 0, 0 }, { 10, 0.9 }, { 26, 1.25 } }, true
end
-- death: the knees give, the body pitches forward and stays down
BUILD.death = function(seconds, stance)
	local n = fr(seconds)
	return Clips.make("React:death", {
		{ f = 0, pose = stance },
		{ f = math.floor(n * 0.3), pose = BUCKLE, ease = "out" },
		{ f = math.floor(n * 0.75), pose = ON_FACE, ease = "in" },
		{ f = n, pose = ON_FACE },
	}, { kind = "react" }), { { 0, 0 }, { math.floor(n * 0.3), 1.0 }, { math.floor(n * 0.75), LIE, "in" }, { n, LIE } }, true
end

R.Names = { "stagger", "knockdown", "getup", "downed", "death" }

-- Returns a clip with clip.drop (track of studs) and clip.hold (stay on the last frame).
function R.clip(name, seconds, stance)
	local build = BUILD[name]
	if not build then return nil end
	local clip, drop, hold = build(seconds or 0.5, stance or {})
	clip.drop = drop
	clip.hold = hold or false
	clip.full = true -- owns the whole body: the movement layer steps aside
	return clip
end

return R
