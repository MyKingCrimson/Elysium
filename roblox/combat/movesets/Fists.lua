-- Elysium: Ringbearers — bare-hand movesets
-- Child of ReplicatedStorage.Movesets. Bare hands have no item, so these are
-- the one place a character picks a style (learned, see FightingStyles).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ANIM = require(ReplicatedStorage:WaitForChild("WeaponAnims"))
local T = require(ReplicatedStorage:WaitForChild("Tech"))

local function L(name, src, f, extra)
	local m = T.legacy(ANIM.Swings[name], name, "strike", f, extra)
	m.src = src
	return m
end
local LAND = { RH = { 38, 0, 0 }, RK = { -58, 0, 0 }, LH = { 26, 0, 0 }, LK = { -52, 0, 0 } }

-- a strike authored directly: wind / hit poses, follow = hit pushed a little further
local function strike(id, src, f, wind, hit, extra)
	local follow = {}
	for k, v in pairs(hit) do
		local w = wind[k] or { 0, 0, 0 }
		follow[k] = { v[1] + (v[1] - w[1]) * 0.08, v[2] + (v[2] - w[2]) * 0.12, v[3] + (v[3] - w[3]) * 0.08 }
	end
	local m = { id = id, type = "strike", src = src, f = f, wind = wind, hit = hit, follow = follow }
	for k, v in pairs(extra or {}) do m[k] = v end
	return m
end

local sets = {}

table.insert(sets, {
	id = "Pugilism", name = "Pugilism", origin = "Bare-knuckle prize fighting", fists = true, base = true, rarity = "common",
	desc = "A high guard with the fists by the chin: jab, cross, lead hook, a two-hand shove and a crouching uppercut.",
	Guard = ANIM.Guard.Fists, Idle = ANIM.Idle.Fists,
	-- the shell: forearms together in front of the face
	Block = { RS = { 72, 0, -18 }, RE = { 136, 0, 0 }, LS = { 72, 0, 18 }, LE = { 136, 0, 0 }, W = { -10, 8, 0 }, R = { 0, -14, 0 },
		LH = { 15, 0, 0 }, RH = { -8, 0, 0 }, LK = { -18, 0, 0 }, RK = { -14, 0, 0 }, N = { 8, 0, 0 } },
	-- the lead hand slaps the blow down and aside
	Parry = T.parry(
		{ RS = { 50, 0, -12 }, RE = { 118, 0, 0 }, LS = { 62, 0, 34 }, LE = { 70, 0, 0 }, W = { -6, -18, 0 }, R = { 0, -18, 0 }, LH = { 15, 0, 0 }, RH = { -8, 0, 0 }, LK = { -16, 0, 0 }, RK = { -12, 0, 0 } },
		{ RS = { 45, 0, -12 }, RE = { 115, 0, 0 }, LS = { 50, 0, 18 }, LE = { 100, 0, 0 }, W = { -6, 4, 0 }, R = { 0, -20, 0 }, LH = { 15, 0, 0 }, RH = { -8, 0, 0 }, LK = { -15, 0, 0 }, RK = { -12, 0, 0 } }),
	ParryBonus = 2,
	Light = {
		L("Fist1", "LFist", { 10, 3, 12 }, { zone = "head" }),
		L("Fist2", "RFist", { 10, 3, 12 }, { zone = "head" }),
		L("Fist3", "LFist", { 11, 3, 13 }, { zone = "head" }),
		L("FistShove", "RFist", { 15, 4, 30 }, { zone = "mid", knockback = { 36, 14 } }),
	},
	Heavy = L("FistHeavy", "RFist", { 22, 4, 24 }, { zone = "head", armor = true }),
	-- the superman punch: the rear leg kicks back as the cross flies
	Sprint = strike("FistSprint", "RFist", { 12, 4, 19 },
		{ RS = { 30, 0, -10 }, RE = { 130, 0, 0 }, LS = { 60, 0, 12 }, LE = { 100, 0, 0 }, W = { 4, 30, 0 }, RH = { 60, 0, 0 }, RK = { -90, 0, 0 }, LK = { -25, 0, 0 } },
		{ RS = { 96, 0, -6 }, RE = { 4, 0, 0 }, LS = { 45, 0, 16 }, LE = { 120, 0, 0 }, W = { -16, -34, 0 }, R = { -10, 0, 0 }, RH = { -35, 0, 0 }, RK = { -30, 0, 0 }, LH = { 30, 0, 0 }, LK = { -30, 0, 0 } },
		{ lunge = 5, zone = "head" }),
	-- a falling hammer fist
	Air = strike("FistAir", "RFist", { 10, 6, 18 },
		T.Tuck and { RS = { 165, 0, 10 }, RE = { 70, 0, 0 }, LS = { 60, 0, 12 }, LE = { 90, 0, 0 }, W = { 12, -16, 0 }, RH = { 42, 0, 0 }, RK = { -72, 0, 0 }, LH = { 14, 0, 0 }, LK = { -46, 0, 0 } },
		{ RS = { 62, 0, -6 }, RE = { 24, 0, 0 }, LS = { 30, 0, -14 }, LE = { 80, 0, 0 }, W = { -26, 12, 0 }, RH = LAND.RH, RK = LAND.RK, LH = LAND.LH, LK = LAND.LK },
		{ zone = "head" }),
})

table.insert(sets, {
	id = "Brawler", name = "Tavern Brawler", origin = "Harbour taverns and back-alley scraps", fists = true, rarity = "uncommon",
	desc = "Hands low and loose. Wild haymakers, a hook to the gut, a headbutt, an overhand to finish and a bull-rush tackle.",
	Guard = { RS = { 30, 0, 10 }, RE = { 80, 0, 0 }, RW = { 0, 0, 0 }, LS = { 35, 0, -8 }, LE = { 75, 0, 0 },
		W = { -10, 10, 0 }, R = { 0, -10, 0 }, RH = { 10, 0, 0 }, LH = { 15, 0, 0 }, RK = { -18, 0, 0 }, LK = { -18, 0, 0 }, N = { 8, 0, 0 } },
	Idle = ANIM.Idle.Fists,
	-- arms wrapped over the head, elbows out, ducking behind them
	Block = { RS = { 120, 0, -30 }, RE = { 140, 0, 0 }, LS = { 120, 0, 30 }, LE = { 140, 0, 0 }, W = { -18, 0, 0 },
		RH = { 16, 0, 0 }, LH = { 18, 0, 0 }, RK = { -28, 0, 0 }, LK = { -28, 0, 0 }, N = { 14, 0, 0 } },
	-- a swat with the forearm
	Parry = T.parry(
		{ RS = { 85, 0, 40 }, RE = { 95, 0, 0 }, LS = { 40, 0, -8 }, LE = { 80, 0, 0 }, W = { -8, -28, 0 }, RH = { 10, 0, 0 }, LH = { 15, 0, 0 }, RK = { -20, 0, 0 }, LK = { -20, 0, 0 } },
		{ RS = { 45, 0, 20 }, RE = { 85, 0, 0 }, LS = { 35, 0, -8 }, LE = { 75, 0, 0 }, W = { -10, -6, 0 }, RH = { 10, 0, 0 }, LH = { 15, 0, 0 }, RK = { -18, 0, 0 }, LK = { -18, 0, 0 } }),
	Light = {
		L("Brawl1", "RFist", { 11, 4, 14 }),
		L("Brawl2", "LFist", { 11, 3, 13 }),
		L("Brawl3", "Head", { 12, 3, 15 }),
		L("BrawlOverhand", "RFist", { 16, 5, 33 }, { knockback = { 42, 18 }, knockdown = true }),
	},
	Heavy = L("BrawlTackle", "Body", { 24, 6, 28 }, { armor = true, knockdown = true }),
	-- a running clothesline with the whole arm
	Sprint = strike("BrawlSprint", "RElbow", { 13, 5, 22 },
		{ RS = { 80, 0, 95 }, RE = { 30, 0, 0 }, LS = { 30, 0, -12 }, LE = { 70, 0, 0 }, W = { -8, -34, 0 }, RK = { -22, 0, 0 }, LK = { -22, 0, 0 } },
		{ RS = { 88, 0, -10 }, RE = { 20, 0, 0 }, LS = { 10, 0, -24 }, LE = { 40, 0, 0 }, W = { -14, 30, 0 }, RH = { 40, 0, 0 }, RK = { -40, 0, 0 }, LH = { -26, 0, 0 } },
		{ lunge = 5.5, zone = "head", knockdown = true }),
	-- both fists clubbed together and brought down
	Air = strike("BrawlAir", "RFist", { 11, 6, 20 },
		{ RS = { 170, 0, -14 }, RE = { 50, 0, 0 }, LS = { 170, 0, 14 }, LE = { 50, 0, 0 }, W = { 16, 0, 0 }, RH = { 42, 0, 0 }, RK = { -72, 0, 0 }, LH = { 14, 0, 0 }, LK = { -46, 0, 0 } },
		{ RS = { 58, 0, -12 }, RE = { 10, 0, 0 }, LS = { 58, 0, 12 }, LE = { 10, 0, 0 }, W = { -30, 0, 0 }, RH = LAND.RH, RK = LAND.RK, LH = LAND.LH, LK = LAND.LK },
		{ zone = "head" }),
})

table.insert(sets, {
	id = "EightLimbs", name = "Eight Limbs", origin = "Muay Thai: fists, elbows, knees and shins", fists = true, rarity = "rare",
	desc = "A tall stance with long open hands. Elbows, a clinch knee, a low kick, a spinning back elbow and a teep; the heavy is a flying knee.",
	Guard = { RS = { 60, 0, -5 }, RE = { 100, 0, 0 }, RW = { 10, 0, 0 }, LS = { 70, 0, 5 }, LE = { 80, 0, 0 },
		W = { 4, 10, 0 }, R = { 0, -15, 0 }, LH = { 8, 0, 0 }, RH = { -5, 0, 0 }, LK = { -6, 0, 0 }, RK = { -10, 0, 0 }, N = { -4, 0, 0 } },
	Idle = ANIM.Idle.Fists,
	-- the long guard with a raised shin: checks kicks and covers the head
	Block = { RS = { 78, 0, -14 }, RE = { 128, 0, 0 }, LS = { 92, 0, 6 }, LE = { 40, 0, 0 }, W = { 6, 8, 0 }, R = { 0, -12, 0 },
		LH = { 70, 0, -10 }, LK = { -95, 0, 0 }, RH = { -4, 0, 0 }, RK = { -10, 0, 0 } },
	-- the rear glove parries across
	Parry = T.parry(
		{ RS = { 72, 0, -38 }, RE = { 80, 0, 0 }, LS = { 70, 0, 5 }, LE = { 90, 0, 0 }, W = { 2, 22, 0 }, R = { 0, -15, 0 }, LH = { 8, 0, 0 }, RH = { -5, 0, 0 }, LK = { -8, 0, 0 }, RK = { -12, 0, 0 } },
		{ RS = { 62, 0, -12 }, RE = { 100, 0, 0 }, LS = { 70, 0, 5 }, LE = { 82, 0, 0 }, W = { 4, 14, 0 }, R = { 0, -15, 0 }, LH = { 8, 0, 0 }, RH = { -5, 0, 0 }, LK = { -6, 0, 0 }, RK = { -10, 0, 0 } }),
	ParryBonus = 1,
	Light = {
		L("Muay1", "LElbow", { 10, 3, 12 }),
		L("Muay2", "RKnee", { 11, 3, 13 }),
		L("Muay3", "RFoot", { 11, 4, 14 }, { plant = { at = 0.6 }, post = { { at = 0.3, pose = ANIM.Swings.Muay3.back } } }),
		L("Muay4", "RElbow", { 12, 4, 15 }),
		L("MuayTeep", "RFoot", { 15, 4, 31 }, { knockback = { 44, 12 } }),
	},
	Heavy = L("MuayFlyingKnee", "RKnee", { 23, 5, 26 }, { armor = true, knockdown = true }),
	-- a running switch kick to the belly: off the back foot, down onto the kicking foot
	Sprint = strike("MuaySprint", "LFoot", { 12, 5, 20 },
		{ RS = { 70, 0, -20 }, RE = { 110, 0, 0 }, LS = { 20, 0, -30 }, LE = { 30, 0, 0 }, W = { 0, -28, 0 }, R = { 0, 25, 0 }, LH = { -22, 0, -8 }, LK = { -62, 0, 0 }, RK = { -14, 0, 0 } },
		{ RS = { 54, 0, -66 }, RE = { 84, 0, 0 }, LS = { -30, 0, -40 }, LE = { 20, 0, 0 }, W = { 4, 18, -12 }, R = { 4, -70, -8 }, LH = { 84, 0, -66 }, LK = { -6, 0, 0 }, RK = { -12, 0, 0 } },
		{ lunge = 4.5, zone = "mid", hop = 0.35, plant = { at = 0.46, ahead = 0.8 }, post = {
			{ at = 0.24, pose = { RS = { 60, 0, -36 }, RE = { 96, 0, 0 }, LS = { 30, 0, -20 }, LE = { 50, 0, 0 }, W = { -4, 10, -4 }, R = { 0, -36, -2 }, LH = { 74, 0, -30 }, LK = { -74, 0, 0 }, RK = { -20, 0, 0 } } },
		} }),
	-- a dropping elbow, the point of it coming down like an axe
	Air = strike("MuayAir", "RElbow", { 10, 6, 19 },
		{ RS = { 175, 0, 10 }, RE = { 140, 0, 0 }, LS = { 70, 0, 5 }, LE = { 80, 0, 0 }, W = { 12, -12, 0 }, RH = { 42, 0, 0 }, RK = { -72, 0, 0 }, LH = { 14, 0, 0 }, LK = { -46, 0, 0 } },
		{ RS = { 84, 0, -10 }, RE = { 150, 0, 0 }, LS = { 50, 0, 10 }, LE = { 90, 0, 0 }, W = { -24, 14, 0 }, RH = LAND.RH, RK = LAND.RK, LH = LAND.LH, LK = LAND.LK },
		{ zone = "head" }),
})

return sets
