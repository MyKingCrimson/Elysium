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
--       "crawl"    one cycle of crawling on the front; clip.loop = true, clip.stride = studs it covers,
--                  clip.travel = the share of the stride done at each tenth of the clip (it moves in two hauls)
--       "lie"      lying on the front, still (hold, breathing) — the pose a crawl stops in
--       "flinch"   frightened: jerks back, hands up, head away, a step back, and into the stance again
--       "lift"     rescue: down on one knee, the friend pulled over the shoulders, a pause, up from the legs
--       "carried"  rescue: hanging limp over the carrier's shoulders (hold); add carriedSway each frame
--       "flat"     rescue: lying flat on the front, out cold (hold)
--   LowStances.fright(pose, w, side, phase, t) -> sink   frightened run: laid over Locomotion's pose (head turned back)
--   LowStances.carrying(pose, w, phase) -> sink   rescue: carrying somebody over the shoulders, over Locomotion's pose
--   LowStances.carriedSway(pose, phase, w)     the carried body swings with the carrier's step
--   LowStances.HandsOver     joints StancePoses.apply must keep setting OVER the sitting clips while the character
--                            has the attribute Hands (ladle, bowl: the cook's arm stays at the pot)
--   LowStances.Carried.at    where RescueService's weld should put the carried root for these two poses
--   LowStances.Crouch        the crouch is not a clip: the legs stay with Locomotion, which walks them in every
--       direction. It is a pose for hips, chest, head and arms plus how far the hips drop:
--       { sink = studs, pace = share of the walking speed, free = pose (empty hands), armed = pose (weapon held: the
--         weapon arm is left to the carry), guard = { sink, lean } (laid over the weapon's own Guard) }
--   LowStances.follow(st, want, dt) -> w         the crouch's weight as a spring (same-frame answer, settles)
--   LowStances.crouch(pose, w, how, have, class, moving) -> sink     lays the crouch over a stance pose with weight w (0..1);
--       how = "free" | "armed" | "guard"; have = the drop the stance has already; moving = 0..1 (Locomotion's weights.move: on the move the hips ride higher); class = the weapon's Carry class ("shieldspear" for a spear beside a shield, like opts.long). Returns the studs to add to it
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

L.Seconds = { sitdown = 1.0, situp = 0.85, liedown = 1.1, crawl = 1.3, flinch = 0.55, lift = 1.9 }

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
-- the crawl, in two poses a side. Reach: one arm goes out long, its shoulder forward and low, the knee of the other
-- side drawn up beside the hip. Pull: that arm folds under the shoulder and the chest drags up to the hand while the
-- drawn-up knee pushes the leg long again; the other arm is already on its way forward.
local function crawlKey(side, pull)
	local a, b = side > 0 and "R" or "L", side > 0 and "L" or "R"
	local sa, sb = side > 0 and 1 or -1, side > 0 and -1 or 1
	local p = { RW = { -70, 0, 0 }, LW = { -70, 0, 0 }, RA = { -56, 0, 0 }, LA = { -56, 0, 0 } }
	if not pull then
		p.R, p.W, p.N = { -90, 0, 8 * side }, { 2, -20 * side, -6 * side }, { 30, 14 * side, 0 }
		p[a .. "S"], p[a .. "E"] = { 176, 0, 14 * sa }, { 4, 0, 0 } -- long
		p[b .. "S"], p[b .. "E"] = { 96, 0, 46 * sb }, { 126, 0, 0 } -- folded by the ribs, elbow out
		p[a .. "H"], p[a .. "K"] = { -4, 0, 6 * sa }, { -4, 0, 0 }
		p[b .. "H"], p[b .. "K"] = { 60, 0, 60 * sb }, { -80, 0, 0 }
	else
		p.R, p.W, p.N = { -90, 0, -3 * side }, { 16, -4 * side, 0 }, { 24, 0, 0 } -- the chest is up on the pulling arm
		p[a .. "S"], p[a .. "E"] = { 112, 0, 30 * sa }, { 108, 0, 0 }
		p[b .. "S"], p[b .. "E"] = { 138, 0, 30 * sb }, { 66, 0, 0 }
		p[a .. "H"], p[a .. "K"] = { 14, 0, 18 * sa }, { -22, 0, 0 } -- this knee starts to come up
		p[b .. "H"], p[b .. "K"] = { 14, 0, 26 * sb }, { -16, 0, 0 } -- the push is spent: the leg is nearly long
	end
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
		-- (down = 1 already here: with a sink of its own the baker's floor check moved the hips in one frame after this key)
		{ f = at(0.34), pose = SQUAT, down = 1, feet = home.feet },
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
		{ f = at(0.5), pose = SQUAT, down = 1, feet = home.feet },
		{ f = at(0.86), pose = Clips.lerpPose(SQUAT, stance, 0.82), down = 0, sink = home.sink + 0.12, feet = home.feet },
		home,
	})
end
BUILD.liedown = function(stance)
	local n = fr(L.Seconds.liedown)
	local home = standing(0, stance)
	local function at(u) return math.floor(n * u) end
	return bake("liedown", n, {
		home,
		{ f = at(0.28), pose = SQUAT, down = 1, feet = home.feet },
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
	local reachR, pullR, reachL, pullL = crawlKey(1), crawlKey(1, true), crawlKey(-1), crawlKey(-1, true)
	-- the reach is held a moment and the pull is quick: the body moves in two hauls, not in one even glide
	local clip = bake("crawl", n, {
		{ f = 0, pose = reachR, down = 1 },
		{ f = math.floor(h * 0.22), pose = reachR, down = 1 },
		{ f = math.floor(h * 0.62), pose = pullR, down = 1 },
		{ f = h, pose = reachL, down = 1 },
		{ f = h + math.floor(h * 0.22), pose = reachL, down = 1 },
		{ f = h + math.floor(h * 0.62), pose = pullL, down = 1 },
		{ f = n, pose = reachR, down = 1 },
	})
	clip.loop, clip.stride = true, 2.2 -- two hauls of 1.1 studs: play it at speed / stride cycles a second
	-- the share of the stride covered at each tenth of the clip: the body moves during the pulls, not during the reaches
	clip.travel = { 0, 0, 0.02, 0.2, 0.42, 0.5, 0.5, 0.52, 0.7, 0.92, 1 }
	return clip
end
-- frightened: the body jerks back from what it saw, hands up, head turned away, one foot steps back; then the stance again
BUILD.flinch = function(stance)
	local n = fr(L.Seconds.flinch)
	local home = standing(0, stance)
	local function at(u) return math.max(1, math.floor(n * u)) end
	local away = { R = { 12, -14, 0 }, W = { 18, -16, 0 }, N = { -6, -38, 8 },
		RS = { 64, 0, 36 }, RE = { 112, 0, 0 }, RW = { -30, 0, 0 }, LS = { 84, 0, -22 }, LE = { 96, 0, 0 }, LW = { -40, 0, 0 } }
	local back = { home.feet.R[1] + 0.1, home.feet.R[2] + 0.7 }
	return bake("flinch", n, {
		home,
		{ f = at(0.16), pose = away, sink = home.sink + 0.18, feet = { R = { back[1], back[2], 0.25, 20 }, L = home.feet.L } },
		{ f = at(0.34), pose = away, sink = home.sink + 0.3, feet = { R = back, L = home.feet.L } },
		{ f = at(0.6), pose = Clips.lerpPose(away, stance, 0.35), sink = home.sink + 0.22, feet = { R = back, L = home.feet.L } },
		{ f = at(0.8), pose = Clips.lerpPose(away, stance, 0.8), sink = home.sink + 0.08, feet = { R = { home.feet.R[1], home.feet.R[2] + 0.3, 0.2, 10 }, L = home.feet.L } },
		standing(n, stance),
	})
end
-- rescue: the one who is carried lies lengthwise across both shoulders, stomach against the carrier's neck: head and
-- arms hang down on one side, the legs on the other, limp. Its right side is the carrier's front: the right wrist and
-- knee are the ones the carrier holds before the chest. The hips are NOT tipped here: the weld of
-- RescueService.pickUp lays the root face down and a quarter round over the carrier (BodyConfig.Stance.Carry.at);
-- this is only the shape of the body. tools/animlab/pair_check.luau runs both bodies through that weld.
-- at: where the weld should put the carried root over the carrier's root for this pair of poses (measured with
-- pair_check.luau: nothing more than a quarter stud inside the other body); the weld's own default is 0.2, 1.75, 0.25
L.HandsOver = { "W", "N", "RS", "RE", "LS", "LE" }
L.Carried = { lag = 0.55, at = { -0.4, 1.15, 0.56 } } -- lag: how far (radians of the carrier's step) the limp limbs swing behind it, about 3 frames
-- (the trunk lies level over both shoulders; the body folds at the hips past one shoulder, where the legs hang,
-- and past the other the head and the arms hang)
local DRAPED = { R = { 0, 0, 0 }, W = { -12, 0, 0 }, N = { -34, 14, 0 },
	RS = { 140, 0, 20 }, RE = { 46, 0, 0 }, RW = { -10, 0, 0 }, LS = { 104, 0, -10 }, LE = { 16, 0, 0 }, LW = { -24, 0, 0 },
	RH = { 30, 0, 4 }, RK = { -6, 0, 0 }, RA = { -30, 0, 0 }, LH = { 38, 0, -6 }, LK = { -14, 0, 0 }, LA = { -40, 0, 0 } }
BUILD.carried = function()
	local clip = bake("carried", 8, { { f = 0, pose = DRAPED }, { f = 8, pose = DRAPED } }, { hold = true, alive = 1.2 })
	clip.full = true
	return clip
end
-- rescue: lifting the friend. Down on one knee beside them, the arms pull them over the shoulders, a pause under the
-- weight, then up from the legs. Ends in the stance; L.carrying is laid on from the pause onward by the caller.
BUILD.lift = function(stance)
	local n = fr(L.Seconds.lift)
	local home = standing(0, stance)
	local function at(u) return math.floor(n * u) end
	local LEGS = { RH = { 98, 0, 6 }, RK = { -112, 0, 0 }, RA = { 14, 0, 0 }, LH = { 20, 0, -4 }, LK = { -112, 0, 0 }, LA = { 44, 0, 0 } }
	local function with(t) for k, v in pairs(LEGS) do t[k] = v end return t end
	local reach = with({ R = { -16, 10, 0 }, W = { -22, 8, 0 }, N = { 6, 0, 0 }, RS = { 62, 0, 10 }, RE = { 14, 0, 0 }, LS = { 56, 0, -12 }, LE = { 20, 0, 0 } })
	local loaded = with({ R = { -10, 2, 0 }, W = { -24, 2, 0 }, N = { 30, 0, 0 }, RS = { 66, 0, -6 }, RE = { 112, 0, 0 }, RW = { -20, 0, 0 }, LS = { 58, 0, 6 }, LE = { 120, 0, 0 }, LW = { -20, 0, 0 } })
	local up = { R = { -12, 0, 0 }, W = { -26, 0, 0 }, N = { 32, 0, 0 }, RS = loaded.RS, RE = loaded.RE, RW = loaded.RW, LS = loaded.LS, LE = loaded.LE, LW = loaded.LW }
	return bake("lift", n, {
		home,
		{ f = at(0.2), pose = reach, down = 1 },
		{ f = at(0.42), pose = loaded, down = 1 }, -- pulled over
		{ f = at(0.58), pose = loaded, down = 1 }, -- the pause under the weight
		{ f = at(0.8), pose = up, down = 0, sink = 0.9, feet = home.feet },
		{ f = n, pose = up, sink = home.sink + L.Carrying.sink, feet = home.feet },
	}, { hold = true, alive = 2.5 })
end
-- rescue: lying flat on the front, out cold (the pose a fallen body ends in: arms where they fell, head to the side)
BUILD.flat = function()
	return bake("flat", 8, { { f = 0, pose = P.OnFace, down = 1 }, { f = 8, pose = P.OnFace, down = 1 } }, { hold = true, alive = 0.8 })
end
L.Names = { "sitdown", "situp", "liedown", "lie", "crawl", "flinch", "lift", "carried", "flat" }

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
	sink = 1.15, walk = 1.02, pace = 0.5, -- walk: the depth on the move, set by the movement thread's crouch walk (PR 75)
	-- how the weight w follows the key (L.follow): the hips are down within about 0.12 s and settle after it
	spring = { stiff = 20, damp = 0.75, kick = 0.3 },
	-- low and folded forward over the knees, head up, hands loose and ready in front
	-- (hips at knee height, chest forward over the balls of the feet, one hand ready near the ground)
	free = { R = { -30, 0, 0 }, W = { -22, 0, 0 }, N = { 40, 0, 0 }, RS = { 34, 0, 10 }, RE = { 74, 0, 0 }, LS = { 34, 0, -12 }, LE = { 14, 0, 0 }, LW = { -30, 0, 0 } },
	-- a weapon in the hand: the same body, the free hand out for balance; the weapon arm keeps its carry or stance
	armed = { R = { -30, 0, 0 }, W = { -22, 0, 0 }, N = { 40, 0, 0 }, LS = { 34, 0, -12 }, LE = { 14, 0, 0 }, LW = { -30, 0, 0 } },
	-- the weapon is carried low beside the hip, almost level, point forward and a little down, clear of head,
	-- shoulder and ground (set with tools/animlab/crouch_probe.luau; the carry of a run is switched off while
	-- crouched, so this arm is what shows, still and walking)
	long = {
		greatsword = { { -30, 0, 12 }, { 120, 0, 0 }, { -38, 0, 0 } },
		spear = { { -30, 0, 12 }, { 120, 0, 0 }, { -45, 0, 0 } }, staff = { { -30, 0, 12 }, { 120, 0, 0 }, { -45, 0, 0 } },
		shieldspear = { { -30, 0, 12 }, { 120, 0, 0 }, { -45, 0, 0 } }, sword = { { -30, 0, 12 }, { 120, 0, 0 }, { -45, 0, 0 } },
	},
	-- guard up: the weapon's own Guard, only lower and a little more forward
	guard = { sink = 0.95, walk = 0.95, R = { -14, 0, 0 }, W = { -8, 0, 0 }, N = { 18, 0, 0 } },
}
-- The weight w of the crouch, followed as a spring: it starts to move in the frame of the key, gathers speed over
-- a few frames instead of jumping, is down in about 0.12 s and settles a little past its place. st = any table kept
-- per character; want = 1 crouched, 0 standing. Returns w (it may pass 1 or 0 by a few hundredths).
function L.follow(st, want, dt)
	local F = L.Crouch.spring
	st.w, st.v = st.w or 0, st.v or 0
	if st.want ~= want then st.want = want st.v += (want - st.w) * F.kick end -- the answer in the same frame
	local n = math.max(1, math.ceil(dt / (1 / 120)))
	local h = dt / n
	for _ = 1, n do
		st.v += ((want - st.w) * F.stiff * F.stiff - 2 * F.damp * F.stiff * st.v) * h
		st.w += st.v * h
	end
	return st.w
end
-- the parts of the body do not go together: the hips lead, the chest follows, the head and the arms come last
local LATE = { R = 1, W = 1.5, N = 2.1, RS = 1.9, RE = 2.3, RW = 2.6, LS = 1.7, LE = 2.1, LW = 2.5 }
local function late(key, w)
	if w <= 0 then return w end
	if w >= 1 then return 1 + (w - 1) * (LATE[key] or 1) end -- past its place: the loose ends swing further
	return w ^ (LATE[key] or 1)
end
function L.crouch(pose, w0, how, have, class, moving)
	local c = L.Crouch
	local w = w0
	if how == "guard" then
		for _, key in ipairs({ "R", "W", "N" }) do
			local v, d = pose[key], c.guard[key]
			if not v then v = { 0, 0, 0 } pose[key] = v end
			v[1] += d[1] * late(key, w0)
		end
		return math.max(0, c.guard.sink + (c.guard.walk - c.guard.sink) * (moving or 0) - (have or 0)) * w -- a guard that is low already only goes down to the same depth
	end
	for key, d in pairs(how == "armed" and c.armed or c.free) do
		local v = pose[key]
		if not v then v = { 0, 0, 0 } pose[key] = v end
		w = late(key, w0)
		v[1] += (d[1] - v[1]) * w v[2] += (d[2] - v[2]) * w v[3] += (d[3] - v[3]) * w
	end
	w = w0
	local arm = how == "armed" and c.long[class or ""]
	if arm then
		for i, key in ipairs({ "RS", "RE", "RW" }) do
			local v, d = pose[key], arm[i]
			if not v then v = { 0, 0, 0 } pose[key] = v end
			w = late(key, w0)
			v[1] += (d[1] - v[1]) * w v[2] += (d[2] - v[2]) * w v[3] += (d[3] - v[3]) * w
		end
		w = w0
	end
	return math.max(0, c.sink + (c.walk - c.sink) * (moving or 0) - (have or 0)) * w
end

---------------------------------------------------------------------------
-- Laid over a finished movement pose (Locomotion's, before the joints are set): w = 0..1
---------------------------------------------------------------------------
local function lay(pose, key, x, y, z, w)
	local v = pose[key]
	if not v then v = { 0, 0, 0 } pose[key] = v end
	v[1] += x * w v[2] += y * w v[3] += z * w
end
local function set(pose, key, x, y, z, w)
	local v = pose[key]
	if not v then v = { 0, 0, 0 } pose[key] = v end
	v[1] += (x - v[1]) * w v[2] += (y - v[2]) * w v[3] += (z - v[3]) * w
end
-- Frightened, running: the head is turned back over the shoulder at what it flees (side 1 = over the right, -1 the
-- left), the chest follows a little, the shoulders are up round the neck, the arm of that side is half before the
-- body as if to ward something off and the other pumps short and high. Now and then a foot catches: a stumble.
-- t = seconds since the fright began. Returns the drop of the hips (the stumble). pace: short, quick steps.
L.Fright = { head = 58, chest = 16, pace = 1.12, stumbleEvery = 1.7, stumble = 0.22 }
function L.fright(pose, w, side, phase, t)
	side = side or 1
	local F = L.Fright
	lay(pose, "N", -10, -F.head * side, 6 * side, w) -- chin down between the shoulders
	lay(pose, "W", -10, -F.chest * side, 0, w)
	lay(pose, "R", -4, 0, 0, w)
	local pump = math.sin(phase or 0)
	local ward, free = side > 0 and "R" or "L", side > 0 and "L" or "R"
	set(pose, ward .. "S", 46, 0, -14 * side, w) set(pose, ward .. "E", 86, 0, 0, w) -- half before the body
	lay(pose, free .. "S", 14, 0, 16 * -side, w) lay(pose, free .. "E", 38 + 10 * pump, 0, 0, w)
	-- the stumble: a quick drop, the chest pitches, the arms fly out, caught within a third of a second
	local u = ((t or 0) % F.stumbleEvery) / 0.34
	if t and t > 0.6 and u < 1 then
		local k = math.sin(math.pi * u) ^ 2 * w
		lay(pose, "W", -16, 0, 0, k) lay(pose, "N", 14, F.head * 0.6 * side, 0, k)
		lay(pose, "RS", 20, 0, 30, k) lay(pose, "LS", 20, 0, -30, k)
		return F.stumble * k
	end
	return 0
end
-- Carrying somebody over the shoulders: the hips are low, the back bent forward and the head pushed out under the
-- load; the hands hold a wrist and a knee before the chest; every step gives a little. Returns the extra drop of the
-- hips; pace is the share of the walking speed whoever moves the body should allow (short, heavy steps).
L.Carrying = { sink = 0.38, pace = 0.55, step = 0.08 }
function L.carrying(pose, w, phase)
	local C = L.Carrying
	set(pose, "RS", 66, 0, -6, w) set(pose, "RE", 112, 0, 0, w) set(pose, "RW", -20, 0, 0, w)
	set(pose, "LS", 58, 0, 6, w) set(pose, "LE", 120, 0, 0, w) set(pose, "LW", -20, 0, 0, w)
	lay(pose, "R", -10, 0, 0, w) lay(pose, "W", -20, 0, 0, w) lay(pose, "N", 30, 0, 0, w)
	local give = math.abs(math.sin(phase or 0))
	lay(pose, "W", -3 * give, 0, 0, w)
	return (C.sink + C.step * give) * w
end
-- Being carried: the limp body swings with the carrier's step (phase = the carrier's weights.phase)
function L.carriedSway(pose, phase, w)
	phase = (phase or 0) - L.Carried.lag
	local s, c = math.sin(phase), math.cos(phase)
	lay(pose, "RS", 7 * s, 0, 0, w) lay(pose, "LS", 7 * c, 0, 0, w)
	lay(pose, "RE", 5 + 5 * c, 0, 0, w) lay(pose, "LE", 5 + 5 * s, 0, 0, w)
	lay(pose, "RK", -6 - 6 * s, 0, 0, w) lay(pose, "LK", -6 - 6 * c, 0, 0, w)
	lay(pose, "N", 5 * s, 0, 3 * c, w)
end

return L
