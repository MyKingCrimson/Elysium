-- Elysium: Ringbearers — sitting, lying, crawling and the crouch (shared)
-- ModuleScript in ReplicatedStorage, named "LowStances".
--
-- The server publishes the character attribute Stance = "crouch" | "sit" | "crawl" (or nothing). This module only
-- holds what the body looks like in each; it decides nothing.
--
--   LowStances.clip(name, stance) -> clip      whole-body clips, baked like the reactions (Reactions.bake):
--       "sitdown"  from the stance onto the ground        (hold: stays seated, breathing)
--       "situp"    from sitting back into the stance
--       "liedown"  from the stance onto the front, slowly (hold)
--       "crawl"    one cycle of crawling on the front; clip.loop = true, clip.stride = studs it covers
--       "lie"      lying on the front, still (hold, breathing) — the pose a crawl stops in
--   LowStances.Crouch        the crouch is not a clip: the legs stay with Locomotion, which walks them in every
--       direction. It is a pose for hips, chest, head and arms plus how far the hips drop:
--       { sink = studs, pace = share of the walking speed, free = pose (empty hands), armed = pose (weapon held: the
--         weapon arm is left to the carry), guard = { sink, lean } (laid over the weapon's own Guard) }
--   LowStances.crouch(pose, w, how, have) -> sink     lays the crouch over a stance pose with weight w (0..1);
--       how = "free" | "armed" | "guard"; have = the drop the stance has already; class = the weapon's Carry class ("shieldspear" for a spear beside a shield, like opts.long). Returns the studs to add to it
--       (Crouch.sink is the depth of the hips in all, not on top of a low guard).
--
-- Dependencies: Reactions (baker and lying poses), Clips, AnimConfig.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("AnimConfig"))
local Clips = require(ReplicatedStorage:WaitForChild("Clips"))
local Reactions = require(ReplicatedStorage:WaitForChild("Reactions"))

local L = {}
local bake, standing, P = Reactions.bake, Reactions.standing, Reactions.Poses
local function fr(seconds) return math.max(2, math.floor(seconds * CFG.FPS + 0.5)) end

L.Seconds = { sitdown = 1.0, situp = 0.85, liedown = 1.1, crawl = 1.3 }

---------------------------------------------------------------------------
-- Key poses (degrees, WeaponAnims convention: hip +x = thigh forward, knee -x = bent, R +x = leaning back)
---------------------------------------------------------------------------
-- seated on the ground: knees up and a little apart, feet flat, back rounded, forearms on the knees
local SEAT = { R = { 14, 0, 0 }, W = { -26, 0, 0 }, N = { 8, 0, 0 },
	RS = { 40, 0, 5 }, RE = { 46, 0, 0 }, RW = { -10, 0, 0 }, LS = { 38, 0, -5 }, LE = { 50, 0, 0 }, LW = { -10, 0, 0 },
	RH = { 106, 0, 14 }, RK = { -104, 0, 0 }, RA = { 12, 0, 0 }, LH = { 100, 0, -18 }, LK = { -92, 0, 0 }, LA = { 6, 0, 0 } }
-- on the way down: a deep squat, one hand reaching back for the ground
local SQUAT = { R = { -16, 0, 0 }, W = { -22, 0, 0 }, N = { 14, 0, 0 },
	RS = { -30, 0, 16 }, RE = { 16, 0, 0 }, LS = { 44, 0, -12 }, LE = { 40, 0, 0 },
	RH = { 112, 0, 12 }, RK = { -128, 0, 0 }, RA = { 20, 0, 0 }, LH = { 112, 0, -12 }, LK = { -128, 0, 0 }, LA = { 20, 0, 0 } }
-- the seat touches: the hand behind takes the weight, the feet still close
local TOUCH = { R = { 22, 0, 0 }, W = { -18, 0, 0 }, N = { 12, 0, 0 },
	RS = { -44, 0, 18 }, RE = { 8, 0, 0 }, RW = { -60, 0, 0 }, LS = { 40, 0, -14 }, LE = { 36, 0, 0 },
	RH = { 118, 0, 12 }, RK = { -120, 0, 0 }, RA = { 14, 0, 0 }, LH = { 112, 0, -14 }, LK = { -112, 0, 0 }, LA = { 10, 0, 0 } }
-- on hands and knees, on the way down to the front
local ALLFOURS = { R = { -72, 0, 0 }, W = { -6, 0, 0 }, N = { 30, 0, 0 },
	RS = { 84, 0, 8 }, RE = { 10, 0, 0 }, RW = { -80, 0, 0 }, LS = { 84, 0, -8 }, LE = { 10, 0, 0 }, LW = { -80, 0, 0 },
	RH = { 84, 0, 6 }, RK = { -96, 0, 0 }, RA = { -40, 0, 0 }, LH = { 84, 0, -6 }, LK = { -96, 0, 0 }, LA = { -40, 0, 0 } }
-- lying on the front, ready to crawl: on the forearms, head up enough to see ahead
local PRONE = { R = { -90, 0, 0 }, W = { 10, 0, 0 }, N = { 34, 0, 0 },
	RS = { 150, 0, 34 }, RE = { 70, 0, 0 }, RW = { -70, 0, 0 }, LS = { 150, 0, -34 }, LE = { 70, 0, 0 }, LW = { -70, 0, 0 },
	RH = { 2, 0, 10 }, RK = { -6, 0, 0 }, RA = { -56, 0, 0 }, LH = { 2, 0, -10 }, LK = { -6, 0, 0 }, LA = { -56, 0, 0 } }
-- the crawl: one arm reaches while the knee of the other side is drawn up, then the body is pulled past them
local function crawlKey(side)
	-- side 1: right arm reaches, left knee up; -1 the mirror
	local reach, pull = { 172, 0, 26 }, { 118, 0, 44 }
	local p = { R = { -90, 0, 7 * side }, W = { 8, -9 * side, 0 }, N = { 32, 6 * side, 0 },
		RW = { -70, 0, 0 }, LW = { -70, 0, 0 }, RA = { -56, 0, 0 }, LA = { -56, 0, 0 } }
	local a, b = side > 0 and "R" or "L", side > 0 and "L" or "R"
	local sa, sb = side > 0 and 1 or -1, side > 0 and -1 or 1
	p[a .. "S"], p[a .. "E"] = { reach[1], 0, reach[3] * sa }, { 24, 0, 0 }
	p[b .. "S"], p[b .. "E"] = { pull[1], 0, pull[3] * sb }, { 104, 0, 0 }
	p[a .. "H"], p[a .. "K"] = { -4, 0, 8 * sa }, { -4, 0, 0 } -- this side's leg trails long
	p[b .. "H"], p[b .. "K"] = { 60, 0, 60 * sb }, { -80, 0, 0 } -- the other knee comes up beside the hip
	return p
end

---------------------------------------------------------------------------
local BUILD = {}
BUILD.sitdown = function(stance)
	local n = fr(L.Seconds.sitdown)
	local home = standing(0, stance)
	local function at(u) return math.floor(n * u) end
	return bake("sitdown", n, {
		home,
		{ f = at(0.34), pose = SQUAT, sink = 1.35, feet = home.feet },
		{ f = at(0.58), pose = TOUCH, down = 1 },
		{ f = at(0.82), pose = Clips.lerpPose(TOUCH, SEAT, 0.8), down = 1 },
		{ f = n, pose = SEAT, down = 1 },
	}, { hold = true, alive = 2.4 })
end
BUILD.situp = function(stance)
	local n = fr(L.Seconds.situp)
	local home = standing(n, stance)
	local function at(u) return math.floor(n * u) end
	return bake("situp", n, {
		{ f = 0, pose = SEAT, down = 1 },
		{ f = at(0.22), pose = TOUCH, down = 1 }, -- the hand goes back and pushes
		{ f = at(0.5), pose = SQUAT, down = 0, sink = 1.35, feet = home.feet },
		{ f = at(0.86), pose = Clips.lerpPose(SQUAT, stance, 0.82), sink = home.sink + 0.12, feet = home.feet },
		home,
	})
end
BUILD.liedown = function(stance)
	local n = fr(L.Seconds.liedown)
	local home = standing(0, stance)
	local function at(u) return math.floor(n * u) end
	return bake("liedown", n, {
		home,
		{ f = at(0.28), pose = SQUAT, sink = 1.3, feet = home.feet },
		{ f = at(0.55), pose = ALLFOURS, down = 1 },
		{ f = at(0.85), pose = Clips.lerpPose(ALLFOURS, PRONE, 0.85), down = 1 },
		{ f = n, pose = PRONE, down = 1 },
	}, { hold = true, alive = 1.6 })
end
BUILD.lie = function()
	return bake("lie", 8, { { f = 0, pose = PRONE, down = 1 }, { f = 8, pose = PRONE, down = 1 } }, { hold = true, alive = 1.6 })
end
BUILD.crawl = function()
	local n = fr(L.Seconds.crawl)
	local h = math.floor(n / 2)
	local a, b = crawlKey(1), crawlKey(-1)
	-- the pulled pose is held a moment: the body moves in two hauls, not in one even glide
	local clip = bake("crawl", n, {
		{ f = 0, pose = a, down = 1 },
		{ f = math.floor(h * 0.3), pose = a, down = 1, lift = 0.05 },
		{ f = h, pose = b, down = 1, lift = 0 },
		{ f = h + math.floor(h * 0.3), pose = b, down = 1, lift = 0.05 },
		{ f = n, pose = a, down = 1, lift = 0 },
	})
	clip.loop, clip.stride = true, 2.2 -- two hauls of 1.1 studs: play it at speed / stride cycles a second
	return clip
end
L.Names = { "sitdown", "situp", "liedown", "lie", "crawl" }

local cache = setmetatable({}, { __mode = "k" })
local NONE = {}
function L.clip(name, stance)
	local build = BUILD[name]
	if not build then return nil end
	stance = stance and next(stance) and stance or NONE
	local mine = cache[stance]
	if not mine then mine = {} cache[stance] = mine end
	if not mine[name] then mine[name] = build(stance) end
	return mine[name]
end

---------------------------------------------------------------------------
-- Crouch
---------------------------------------------------------------------------
L.Crouch = {
	sink = 0.8, pace = 0.5,
	-- low and folded forward over the knees, head up, hands loose and ready in front
	free = { R = { -22, 0, 0 }, W = { -16, 0, 0 }, N = { 26, 0, 0 }, RS = { 26, 0, 10 }, RE = { 58, 0, 0 }, LS = { 30, 0, -10 }, LE = { 52, 0, 0 } },
	-- a weapon in the hand: the same body, the free hand out for balance; the weapon arm keeps its carry or stance
	armed = { R = { -22, 0, 0 }, W = { -16, 0, 0 }, N = { 26, 0, 0 }, LS = { 24, 0, -18 }, LE = { 44, 0, 0 } },
	-- a long weapon would stand in the ground at this height: it lies over the right shoulder, point back (the carry
	-- of a run is switched off while crouched, so this arm is what shows, still and walking)
	long = { greatsword = { { 40, 0, 28 }, { 128, 0, 0 }, { 68, 0, 0 } }, spear = { { 40, 0, 28 }, { 128, 0, 0 }, { 68, 0, 0 } },
		staff = { { 40, 0, 28 }, { 128, 0, 0 }, { 68, 0, 0 } }, shieldspear = { { 40, 0, 28 }, { 128, 0, 0 }, { 68, 0, 0 } } },
	-- guard up: the weapon's own Guard, only lower and a little more forward
	guard = { sink = 0.7, R = { -10, 0, 0 }, W = { -6, 0, 0 }, N = { 12, 0, 0 } },
}
function L.crouch(pose, w, how, have, class)
	local c = L.Crouch
	if how == "guard" then
		for _, key in ipairs({ "R", "W", "N" }) do
			local v, d = pose[key], c.guard[key]
			if not v then v = { 0, 0, 0 } pose[key] = v end
			v[1] += d[1] * w
		end
		return math.max(0, c.guard.sink - (have or 0)) * w -- a guard that is low already only goes down to the same depth
	end
	for key, d in pairs(how == "armed" and c.armed or c.free) do
		local v = pose[key]
		if not v then v = { 0, 0, 0 } pose[key] = v end
		v[1] += (d[1] - v[1]) * w v[2] += (d[2] - v[2]) * w v[3] += (d[3] - v[3]) * w
	end
	local arm = how == "armed" and c.long[class or ""]
	if arm then
		for i, key in ipairs({ "RS", "RE", "RW" }) do
			local v, d = pose[key], arm[i]
			if not v then v = { 0, 0, 0 } pose[key] = v end
			v[1] += (d[1] - v[1]) * w v[2] += (d[2] - v[2]) * w v[3] += (d[3] - v[3]) * w
		end
	end
	return math.max(0, c.sink - (have or 0)) * w
end

return L
