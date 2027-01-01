-- Elysium: installer of the weapons' own fighting styles (eleven weapons), hitboxes that follow the blade, strings with a parry pause, limb wounds by an earned roll.
-- Built by roblox/combat/build_weapon_styles.py: do not edit. Runs in Edit mode, uploads nothing, can be run again.
--   MODE "check"    changes nothing: says for every place whether it fits, is already there, or doesn't fit
--   MODE "install"  only if every place fits; keeps a copy of each script first (ServerStorage.WeaponStylesInstallBackup)
--   MODE "undo"     takes exactly these changes out again and leaves what others changed since
local MODE = "check"

local PATCHES, NEW, report = {}, {}, {}
table.insert(PATCHES, { path = "ReplicatedStorage.AnimConfig", hunks = {
{ [=[
C.Bank = { Enabled = true }

-- How a weapon's level changes the look of its attacks (never frames or hits).
]=], [=[
C.Bank = { Enabled = true }

-- Every weapon's own fighting style from the approved films (ReplicatedStorage.WeaponStyles, tools/animlab/styles_bake.py).
-- false: the weapon fights with its old light chain and heavy again. Read when the game starts, on the server and on every client.
C.OwnStyles = { Enabled = true }

-- How a weapon's level changes the look of its attacks (never frames or hits).
]=] },
{ [=[
		Shoulder = 1.8, Body = 1.8, Head = 1.9, LKnee = 1.8, RKnee = 1.8, LElbow = 2.2, RElbow = 2,
		Dagger3 = 2.5, DaggerKick = 2.8, Silat3 = 2.4, SilatKick = 3.2, SilatSprint = 2.7, Kali3 = 2.8, KaliRedonda = 2.6, Spear2 = 1.8,
		Brawl2 = 2.8, Muay3 = 3.2, Fist1 = 3.2, Fist2 = 2.9, Fist3 = 2.5, FistHeavy = 2.8,
]=], [=[
		Shoulder = 1.8, Body = 1.8, Head = 1.9, LKnee = 1.8, RKnee = 1.8, LElbow = 2.2, RElbow = 2,
		Dagger3 = 2.5, DaggerKick = 2.8, Silat3 = 2.4, SilatKick = 3.2, SilatSprint = 2.7, Kali3 = 2.8, KaliRedonda = 1.9, Spear2 = 1.4, MoonGibbous = 3.4,
		Brawl2 = 2.8, Muay3 = 3.2, Fist1 = 3.2, Fist2 = 2.9, Fist3 = 2.5, FistHeavy = 2.8,
]=] },
{ [=[
function C.stepGap(move, body)
	local gap = move and (C.Step.GapOf[move.id] or C.Step.GapOf[move.src])
]=], [=[
function C.stepGap(move, body)
	if move and move.gap then return C.Step.Chest + (move.gap - C.Step.Chest) * (body or 1) end -- a weapon's own style knows its distance
	local gap = move and (C.Step.GapOf[move.id] or C.Step.GapOf[move.src])
]=] },
{ [=[
C.Parry = {
	ClipFrames = 34, -- (proposed; 30 in the brief) long enough that the slowest light still punishes a whiff at 150 ms
	Window = 8, -- (proposed) active frames, from the first; weapons add ParryBonus (-2..+2)
	HeavyWindowMul = 0.7, -- (proposed) heavies, finishers and skills are parried in a tighter window
]=], [=[
C.Parry = {
	ClipFrames = 36, -- (proposed; 30 in the brief) long enough that the slowest light still punishes a whiff at 150 ms
	Window = 10, -- (proposed Dec 31, was 8) active frames, from the first; weapons add ParryBonus (-2..+2). 0.17 s: Sekiro gives 0.20, and takes it back from who hammers the key, as the cooldown below does
	StringWindow = 8, StringFrames = 12, -- (proposed Dec 31) the window of a press within so many frames after a hit has let go: a parry between two quick blows is on the beat, not a key held down
	HeavyWindowMul = 0.7, -- (proposed) heavies, finishers and skills are parried in a tighter window
]=] },
{ [=[
	CooldownFrames = 30, -- (proposed) 0.5 s after the clip before the next parry; a press in between only blocks
	Stagger = 0.6, -- seconds the parried attacker cannot act: the riposte window
	PoiseDamage = 40, PoiseRefund = 20,
]=], [=[
	CooldownFrames = 30, -- (proposed) 0.5 s after the clip before the next parry; a press in between only blocks
	Stagger = 0.6, -- seconds the parried attacker cannot act, at least: the riposte window
	RiposteSpare = 10, -- (proposed Dec 31) frames left over after the parrier's own first light blow: with every weapon one parry earns one sure blow
	PoiseDamage = 40, PoiseRefund = 20,
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.Clips", hunks = {
{ [=[
--   clip.move   = { { f, studs } }     distance travelled forward so far (lunge; negative = retreat)
--   clip.marks  = { HitStart, HitEnd, Cancel, ChargeAt, Glint }
]=], [=[
--   clip.move   = { { f, studs } }     distance travelled forward so far (lunge; negative = retreat)
--   clip.side   = { { f, studs } }     the same to the right: a blow with its own way of the body (ReplicatedStorage.WeaponStyles)
--   clip.slip, clip.sheath   how the weapon leaves its place in the fist, and the scabbard its place at the belt (Clips.carried)
--   clip.settle = frames in which the body finds its guard again when nothing follows the blow
--   clip.marks  = { HitStart, HitEnd, Cancel, ChargeAt, Glint }
]=] },
{ [=[
	for i = 1, 3 do eat(move.f[i]) end
	eatPose(guard) eatPose(move.wind) eatPose(move.hit) eatPose(move.follow)
]=], [=[
	for i = 1, 3 do eat(move.f[i]) end
	if move.pause then eat(move.pause) eat(move.rest) end
	eatPose(guard) eatPose(move.wind) eatPose(move.hit) eatPose(move.follow)
]=] },
{ [=[
Clips.JointOrder = { "R", "W", "N", "RS", "RE", "RW", "LS", "LE", "LW", "RH", "RK", "RA", "LH", "LK", "LA" }

]=], [=[
Clips.JointOrder = { "R", "W", "N", "RS", "RE", "RW", "LS", "LE", "LW", "RH", "RK", "RA", "LH", "LK", "LA" }
local SHOWN = table.clone(Clips.JointOrder) -- what is blended on screen: also the twist of the upper arms (Kinematics.Twist)
table.insert(SHOWN, "RT")
table.insert(SHOWN, "LT")

]=] },
{ [=[
	clip.first = firstKnots(knots, clip.len)
	-- the path the server sweeps for hits: eighths of a frame through the active window
]=], [=[
	clip.first = firstKnots(knots, clip.len)
	if entry.settle then -- a blow of WeaponStyles carries its own way of the body
		clip.settle, clip.cut = entry.settle, entry.cut and table.find(knots, entry.cut)
		clip.move, clip.side = listTrack(knots, unpackChannel(entry.ahead, 0.005)), listTrack(knots, unpackChannel(entry.side, 0.005))
	end
	for _, name in ipairs({ "slip", "sheath" }) do
		if entry[name] then
			local tracks = table.create(6)
			for c, text in ipairs(entry[name]) do tracks[c] = listTrack(knots, unpackChannel(text, c < 4 and 0.01 or 0.1)) end
			clip[name] = tracks
		end
	end
	-- the path the server sweeps for hits: eighths of a frame through the active window
]=] },
{ [=[
	local i0, i3 = math.max(i - 1, 1), math.min(i + 2, n)
	local s0 = i > 1 and h / (b - knots[i0]) or 0 -- ends start and stop at rest
]=], [=[
	local i0, i3 = math.max(i - 1, 1), math.min(i + 2, n)
	if clip.cut then -- an arm's angles change their way of telling here while the arm stands still: nothing is joined across it
		if i == clip.cut then u2, u3, h00, h10, h01, h11 = 0, 0, 1, 0, 0, 0 end
		if i == clip.cut + 1 then i0 = i elseif i + 1 == clip.cut then i3 = i + 1 end
	end
	local s0 = i > 1 and h / (b - knots[i0]) or 0 -- ends start and stop at rest
]=] },
{ [=[
	end
	local windAt = round(clip.startup * CFG.Keying.WindAt)
	local roll = { { 0, 0 }, { math.max(1, windAt - 2), 0 }, { math.max(windAt, s - 1), keys[1][2], "inout" } }
]=], [=[
	end
	local windAt = clip.windAt
	local roll = { { 0, 0 }, { math.max(1, windAt - 2), 0 }, { math.max(windAt, s - 1), keys[1][2], "inout" } }
]=] },
{ [=[
	end
	local windAt = round(clip.startup * CFG.Keying.WindAt)
	local carry -- the bend found on the previous key: neighbours stay on the same side
]=], [=[
	end
	local windAt = clip.windAt
	local carry -- the bend found on the previous key: neighbours stay on the same side
]=] },
{ [=[
-- The part of a clip that is pure frame data: length, marks and the lunge in studs.
function Clips.frameData(move)
]=], [=[
-- The part of a clip that is pure frame data: length, marks and the lunge in studs.
-- The frame in which the wind-up pose is reached; it is then held until the blow. move.pause
-- names that hold in frames, a move without it keeps the share every move had before.
function Clips.windAt(move)
	local su = move.f[1]
	return math.max(2, move.pause and su - move.pause or round(su * CFG.Keying.WindAt))
end

-- How far a carried thing ("slip": the weapon, "sheath": the scabbard) is from where the server hung it; nil when the clip leaves it there.
function Clips.carried(clip, f, name)
	local tracks = clip[name]
	if not tracks then return nil end
	local v = table.create(6)
	for c = 1, 6 do v[c] = track(tracks[c], f) end
	return CFrame.new(v[1], v[2], v[3]) * CFrame.Angles(math.rad(v[4]), math.rad(v[5]), math.rad(v[6]))
end

-- Does the clip wound at this frame? slack: frames more on both sides.
function Clips.wounds(clip, f, slack)
	local near = slack or 0
	for _, w in ipairs(clip.windows or {}) do
		if f >= w[1] - near and f <= w[2] + near then return true end
	end
	return clip.windows == nil and f >= clip.marks.HitStart - near and f <= clip.marks.HitEnd + near
end

function Clips.frameData(move)
]=] },
{ [=[
		id = move.id, kind = move.kind, type = move.type or "slash", src = move.src,
		len = len, startup = su, active = ac, recovery = re,
		marks = {
]=], [=[
		id = move.id, kind = move.kind, type = move.type or "slash", src = move.src,
		len = len, startup = su, active = ac, recovery = re, windAt = Clips.windAt(move),
		marks = {
]=] },
{ [=[
	}
	-- root motion: the lunge comes from the clip, in studs
]=], [=[
	}
	if move.windows then -- several blows in one: the frames in which each of them wounds
		clip.windows = {}
		for i, w in ipairs(move.windows) do clip.windows[i] = { su + w[1], su + w[2] } end
	end
	-- root motion: the lunge comes from the clip, in studs
]=] },
{ [=[
	if lunge ~= 0 or retreat ~= 0 then
		local from = round(su * (move.lungeFrom or 0.6))
		clip.move = { { 0, 0 }, { from, 0 }, { su + ac, lunge, "inout" } }
]=], [=[
	if lunge ~= 0 or retreat ~= 0 then
		local from = move.pause and su - 2 or round(su * (move.lungeFrom or 0.6))
		clip.move = { { 0, 0 }, { from, 0 }, { su + ac, lunge, "inout" } }
]=] },
{ [=[
	local follow = scaleFrom(move.hit, move.follow or move.hit, exag[2])
	local windAt = math.max(2, round(su * K.WindAt))
	local hitAt = su + math.max(1, round(ac * K.HitAt))
]=], [=[
	local follow = scaleFrom(move.hit, move.follow or move.hit, exag[2])
	local windAt = Clips.windAt(move)
	local hitAt = su + math.max(1, round(ac * K.HitAt))
]=] },
{ [=[
		local span = b.dur / math.max(b.gap or 1 / 60, 1 / 240)
		for _, key in ipairs(Clips.JointOrder) do
			local o, l, n = out[key] or NOTHING, last[key] or NOTHING, src[key] or NOTHING
]=], [=[
		local span = b.dur / math.max(b.gap or 1 / 60, 1 / 240)
		for _, key in ipairs(SHOWN) do
			local o, l, n = out[key] or NOTHING, last[key] or NOTHING, src[key] or NOTHING
]=] },
{ [=[
				off[c] = o[c] - n[c]
				vel[c] = math.clamp((o[c] - l[c]) * span, -100, 100)
]=], [=[
				off[c] = o[c] - n[c]
				if math.abs(off[c]) > 270 and not (c == 3 and (key == "RS" or key == "LS")) then off[c] = wrap180(off[c]) end -- a full turn is no way to go
				vel[c] = math.clamp((o[c] - l[c]) * span, -100, 100)
]=] },
{ [=[
	b.gap, b.t = t - b.t, t
	for _, key in ipairs(Clips.JointOrder) do
		local n = src[key]
]=], [=[
	b.gap, b.t = t - b.t, t
	for _, key in ipairs(SHOWN) do
		local n = src[key]
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.Kinematics", hunks = {
{ [=[
end

local function jointFrames(joint)
	if joint:IsA("Motor6D") then return joint.C0, joint.C1 end
]=], [=[
end

-- The turn of a raised upper arm about its own length, as a joint of its own in a pose ({ degrees, 0, 0 }): three angles alone cannot hold every arm
-- that points ahead. A pose without it has none.
K.Twist = { RS = "RT", LS = "LT" }

local function jointFrames(joint)
	if joint:IsA("Motor6D") then return joint.C0, joint.C1 end
]=] },
{ [=[
	local r = K.rotation(key, pose[key] or ZERO)
	if key == "R" and pose.yaw then r = CFrame.Angles(0, math.rad(pose.yaw), 0) * r end
]=], [=[
	local r = K.rotation(key, pose[key] or ZERO)
	local twist = K.Twist[key] and pose[K.Twist[key]]
	if twist then r = r * CFrame.Angles(0, math.rad(twist[1]), 0) end
	if key == "R" and pose.yaw then r = CFrame.Angles(0, math.rad(pose.yaw), 0) * r end
]=] },
{ [=[
-- The striking segment of a move at a pose: { base, tip } in root space.
-- src: "R" / "L" (weapon in that hand), "Butt" (other end of a shaft), or a limb name.
function K.striker(rig, pose, wdef, src, roll)
]=], [=[
-- The striking segment of a move at a pose: { base, tip } in root space.
-- src: "R" / "L" (weapon in that hand), "Butt" (other end of a shaft), "Both" (a staff that strikes with one end, then the other), or a limb name.
function K.striker(rig, pose, wdef, src, roll)
]=] },
{ [=[
		return b.grip.Position, b.butt, b
	elseif src == "Shield" then
]=], [=[
		return b.grip.Position, b.butt, b
	elseif src == "Both" then
		local b = K.blade(rig, pose, wdef, "R", roll)
		return b.butt, b.tip, b
	elseif src == "Shield" then
]=] },
{ [=[
		local c0, c1
		if j then c0, c1 = jointFrames(j) end
		if not c0 then return nil end
		cf = cf * c0 * j.Transform * c1:Inverse()
	end
	return cf
end

return K
]=], [=[
		local c0, c1
		if j then c0, c1 = jointFrames(j) end
		if not c0 then return nil end
		cf = cf * c0 * j.Transform * c1:Inverse()
	end
	return cf
end

-- The right hand as the chest holds it in this very frame (the parts themselves still stand where the last one left them). joints: the rig's own, by key.
function K.handOnChest(joints)
	local cf = CFrame.identity
	for _, key in ipairs({ "RS", "RE", "RW" }) do
		local j, c0, c1 = joints[key], nil, nil
		if j then c0, c1 = jointFrames(j) end
		if not c0 then return nil end
		cf = cf * c0 * j.Transform * c1:Inverse()
	end
	return cf
end

return K
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.LimbData", hunks = {
{ [=[
-- Body / X-ray menu in BodyData: Head, Eyes, Torso, Core, both arms, both legs).
-- Hits land on a region picked from the swing's height and the side the
-- attacker stands on. A hurt region slows what it does:
--   arms   weapon swings (wind-up and recovery). The weapon arm counts fully;
--          the off arm counts fully for two-handed weapons, partly otherwise
--   legs   walking and running speed and jump height; a broken leg stops sprinting
--   head   hearing (sounds muffle, you hear enemies behind you later) and,
--          when broken, a concussion (the view sways)
--   eyes   vision (the edges darken and blur)
--   torso  resolve regeneration (breathing)
--   core   poise regeneration and how long a hit staggers you (balance)
-- A region at 0 is broken. It heals slowly out of combat, and bandages treat
-- the worst-hurt regions first.
--
]=], [=[
-- Body / X-ray menu in BodyData: Head, Eyes, Torso, Core, both arms, both legs).
-- Nobody aims at a region: chance picks it, from the swing's height and the side
-- the attacker stands on. (The user, 31 December 2026: "chance based", "Earned roll".)
--   bruise  any clean blow marks the skin. It does nothing else
--   wound   only the end of a string, a heavy or a critical may wound, by chance.
--           At most CFG.Wound.Most in one fight, never the same region twice,
--           never through a block or a parry; every miss raises the next chance
--   broken  only the DamageLimb hook does this (traps, falls, the F2 menu)
-- What a wounded region costs:
--   right arm  less damage             left arm    a dearer guard
--   legs       sprint and dash         torso, core  posture comes back slower
--   head, eyes muffled and dim for a few seconds, then it has passed
-- A wound never changes how fast a swing, a flinch or a parry is.
-- It closes once the fight has been over for a while; bandages close it at once.
--
]=] },
{ [=[
--   Limb_<Region>  0..100       LimbBroken_<Region>  true/nil
--   SwingMul  MoveMul  JumpMul  Hearing  Vision  ResolveRegenMul
--   PoiseRegenMul  StunMul  NoSprint  Concussed
-- Everything here is shared so the client can show the same numbers the
]=], [=[
--   Limb_<Region>  0..100       LimbBroken_<Region>  true/nil
--   HurtDamageMul  GuardCostMul  SprintMul  DashMul  PoiseRegenMul  Hearing
--   Vision  MoveMul  JumpMul  NoSprint  Concussed (the last four: broken only)
-- Everything here is shared so the client can show the same numbers the
]=] },
{ [=[
	MaxHP = 100, -- per region
	DamageScale = 2.5, -- region damage per point of weapon damage
	HeavyScale = 1.4, -- heavies and finishers hit regions harder
	FinisherScale = 1.25,
	BlockScale = 0.35, -- a blocked hit still jars the guarding arm(s)
	SideBias = 1.7, -- regions on the side facing the attacker are this much likelier
	RegenDelay = 10, -- seconds without being hit before regions heal
	RegenRate = 2.5, -- HP per second out of combat
]=], [=[
	MaxHP = 100, -- per region
	DamageScale = 2.5, -- how far a blow bruises, per point of weapon damage
	SideBias = 1.7, -- regions on the side facing the attacker are this much likelier
	RegenDelay = 10, -- seconds without a blow, given or taken, until the fight is over and wounds close
	RegenRate = 2.5, -- HP per second out of combat
]=] },
{ [=[
	TreatRatio = 1.2, -- bandage: region HP restored per point of health healed
	OffArmWeight = 0.35, -- how much the off arm matters for one-handed weapons
	Thresholds = { -- condition words, from best to worst (HP at or above)
]=], [=[
	TreatRatio = 1.2, -- bandage: region HP restored per point of health healed
	Wound = {
		Chance = { Ending = 0.15, Heavy = 0.25, Critical = 0.40 }, -- the end of a string, a heavy, a critical. Anything else never wounds
		MissBonus = 0.5, -- every roll that fails adds this share of the chance to the next one
		Most = 2, -- wounds in one fight
		At = 30, -- a wounded region stands here
		Closed = 45, -- and here when the wound has closed. Bruises go no lower than this either
		HeadTime = 8, -- seconds until a blow on the head or eyes has passed
	},
	Thresholds = { -- condition words, from best to worst (HP at or above)
]=] },
{ [=[
	},
	-- Per region effects: at 0 HP the effect is `full`; broken adds `broken`.
	Effects = {
		RightArm = { swing = 0.28, swingBroken = 0.17 },
		LeftArm = { swing = 0.28, swingBroken = 0.17 },
		LeftLeg = { move = 0.14, moveBroken = 0.14, jump = 0.3, jumpBroken = 0.3 },
		RightLeg = { move = 0.14, moveBroken = 0.14, jump = 0.3, jumpBroken = 0.3 },
		Head = { hearing = 0.55, hearingBroken = 0.25 },
		Eyes = { vision = 0.55, visionBroken = 0.3 },
		Torso = { resolve = 0.4, resolveBroken = 0.2 },
		Core = { poise = 0.4, poiseBroken = 0.2, stun = 0.3, stunBroken = 0.2 },
	},
	MinMove = 0.5, -- floors, so a battered body can still limp away
	MinJump = 0.35,
	MinSense = 0.15,
	WoundKinds = { dagger = "pierce", spear = "pierce", mace = "blunt", staff = "blunt", fists = "blunt" }, -- [ElysiumMagic] by weapon class; anything else cuts
]=], [=[
	},
	-- what a region costs while it is wounded, and what comes on top when it is broken
	Effects = {
		RightArm = { damage = 0.10 },
		LeftArm = { guard = 0.25 },
		LeftLeg = { sprint = 0.12, dash = 0.15, moveBroken = 0.14, jumpBroken = 0.3 },
		RightLeg = { sprint = 0.12, dash = 0.15, moveBroken = 0.14, jumpBroken = 0.3 },
		Head = { hearing = 0.55, vision = 0.25 },
		Eyes = { hearing = 0.25, vision = 0.55 },
		Torso = { poise = 0.25 },
		Core = { poise = 0.25 },
	},
	WoundKinds = { dagger = "pierce", spear = "pierce", mace = "blunt", staff = "blunt", fists = "blunt" }, -- [ElysiumMagic] by weapon class; anything else cuts
]=] },
{ [=[
--   rand       optional function() -> 0..1
function L.pickRegion(zone, sideSign, rand)
	rand = rand or math.random
]=], [=[
--   rand       optional function() -> 0..1
--   taken      optional set of regions to leave out
function L.pickRegion(zone, sideSign, rand, taken)
	rand = rand or math.random
]=] },
{ [=[
		local w = weights[id]
		if w then
			local side = L.Side[id] or 0
]=], [=[
		local w = weights[id]
		if w and not (taken and taken[id]) then
			local side = L.Side[id] or 0
]=] },
{ [=[
	end
	local r = rand() * total
]=], [=[
	end
	if #list == 0 then return nil end
	local r = rand() * total
]=] },
{ [=[

-- How much region HP a hit takes. atk: a WeaponData attack table.
function L.hitDamage(atk, kind, blocked)
	local d = (atk.Damage or 0) * L.CFG.DamageScale
	if atk.Finisher then d *= L.CFG.FinisherScale elseif kind == "Heavy" then d *= L.CFG.HeavyScale end
	if blocked then d *= L.CFG.BlockScale end
	return d
end
]=], [=[

-- How far a clean blow bruises a region. atk: a WeaponData attack table.
function L.bruise(atk)
	return (atk.Damage or 0) * L.CFG.DamageScale
end
]=] },
{ [=[

local function sev(limbs, id)
	local l = limbs[id]
	if not l then return 0, false end
	return 1 - math.clamp(l.hp / L.CFG.MaxHP, 0, 1), l.broken
end
]=], [=[

-- The chance that a blow wounds. blow: "Ending" | "Heavy" | "Critical" | nil;
-- wounds, misses: what this fight has already brought.
function L.woundChance(blow, wounds, misses)
	local W = L.CFG.Wound
	if not W.Chance[blow] or wounds >= W.Most then return 0 end
	return math.min(1, W.Chance[blow] * (1 + W.MissBonus * misses))
end
]=] },
{ [=[

-- All effects of a limbs table. twoHanded: the held weapon uses both hands.
-- Returns a table of multipliers (1 = unhurt) and flags.
function L.effects(limbs, twoHanded)
	local E = L.CFG.Effects
	local out = {}
	local function part(id, key)
		local s, b = sev(limbs, id)
		local e = E[id]
		return (e[key] or 0) * s + (b and (e[key .. "Broken"] or 0) or 0), b
	end
	local r = part("RightArm", "swing")
	local l = part("LeftArm", "swing")
	out.SwingMul = 1 + r + l * (twoHanded and 1 or L.CFG.OffArmWeight)
	local ml, bl = part("LeftLeg", "move")
	local mr, br = part("RightLeg", "move")
	out.MoveMul = math.max(L.CFG.MinMove, 1 - ml - mr)
	out.NoSprint = (bl or br) or nil
	out.JumpMul = math.max(L.CFG.MinJump, 1 - math.max(part("LeftLeg", "jump"), (part("RightLeg", "jump"))))
	local h, hb = part("Head", "hearing")
	out.Hearing = math.max(L.CFG.MinSense, 1 - h)
	out.Concussed = hb or nil
	out.Vision = math.max(L.CFG.MinSense, 1 - (part("Eyes", "vision")))
	out.ResolveRegenMul = math.max(0.2, 1 - (part("Torso", "resolve")))
	out.PoiseRegenMul = math.max(0.2, 1 - (part("Core", "poise")))
	out.StunMul = 1 + (part("Core", "stun"))
	return out
end
]=], [=[

function L.wounded(limb)
	return limb.broken or L.condition(limb.hp, false).id == "wounded"
end

-- All effects of a limbs table: multipliers (1 = unhurt) and flags.
function L.effects(limbs)
	local sum = {}
	local broken = {}
	for id, costs in pairs(L.CFG.Effects) do
		local limb = limbs[id]
		if limb and L.wounded(limb) then
			broken[id] = limb.broken or nil
			for key, v in pairs(costs) do
				if limb.broken or not key:find("Broken") then sum[key] = (sum[key] or 0) + v end
			end
		end
	end
	local function left(key) return math.max(0.2, 1 - (sum[key] or 0)) end
	return {
		HurtDamageMul = left("damage"), GuardCostMul = 1 + (sum.guard or 0),
		SprintMul = left("sprint"), DashMul = left("dash"), PoiseRegenMul = left("poise"),
		Hearing = left("hearing"), Vision = left("vision"),
		MoveMul = left("moveBroken"), JumpMul = left("jumpBroken"),
		NoSprint = (broken.LeftLeg or broken.RightLeg) and true or nil,
		Concussed = broken.Head and true or nil,
	}
end
]=] },
{ [=[
-- Effects as short lines for the X-ray menu, for one region.
function L.effectLines(regionId, hp, broken, twoHanded)
	local limbs = L.newLimbs()
]=], [=[
-- Effects as short lines for the X-ray menu, for one region.
function L.effectLines(regionId, hp, broken)
	local limbs = L.newLimbs()
]=] },
{ [=[
	limbs[regionId] = { hp = hp, broken = broken }
	local e = L.effects(limbs, twoHanded)
	local lines = {}
	local function pct(x) return math.floor(x * 100 + 0.5) end
	if e.SwingMul > 1.005 then table.insert(lines, ("Weapon swings %d%% slower"):format(pct(e.SwingMul - 1))) end
	if e.MoveMul < 0.995 then table.insert(lines, ("Moves %d%% slower"):format(pct(1 - e.MoveMul))) end
	if e.JumpMul < 0.995 then table.insert(lines, ("Jumps %d%% lower"):format(pct(1 - e.JumpMul))) end
	if e.NoSprint then table.insert(lines, "Cannot sprint") end
	if e.Hearing < 0.995 then table.insert(lines, ("Hearing at %d%%"):format(pct(e.Hearing))) end
	if e.Concussed then table.insert(lines, "Concussed: the world sways") end
	if e.Vision < 0.995 then table.insert(lines, ("Vision at %d%%"):format(pct(e.Vision))) end
	if e.ResolveRegenMul < 0.995 then table.insert(lines, ("Resolve recovers %d%% slower"):format(pct(1 - e.ResolveRegenMul))) end
	if e.PoiseRegenMul < 0.995 then table.insert(lines, ("Poise recovers %d%% slower"):format(pct(1 - e.PoiseRegenMul))) end
	if e.StunMul > 1.005 then table.insert(lines, ("Staggered %d%% longer"):format(pct(e.StunMul - 1))) end
	return lines
]=], [=[
	limbs[regionId] = { hp = hp, broken = broken }
	local e = L.effects(limbs)
	local lines = {}
	local function line(text, share)
		if share > 0.005 then table.insert(lines, text:format(math.floor(share * 100 + 0.5))) end
	end
	line("Blows do %d%% less damage", 1 - e.HurtDamageMul)
	line("Holding a block costs %d%% more posture", e.GuardCostMul - 1)
	line("Sprints %d%% slower", 1 - e.SprintMul)
	line("Dashes %d%% shorter", 1 - e.DashMul)
	line("Posture recovers %d%% slower", 1 - e.PoiseRegenMul)
	line("Hears %d%% less for a moment", 1 - e.Hearing)
	line("Sees %d%% less for a moment", 1 - e.Vision)
	line("Moves %d%% slower", 1 - e.MoveMul)
	line("Jumps %d%% lower", 1 - e.JumpMul)
	if e.NoSprint then table.insert(lines, "Cannot sprint") end
	if e.Concussed then table.insert(lines, "Concussed: the world sways") end
	return lines
]=] },
{ [=[
-- Returns { hp, broken, cond, lines } or nil when the character has no limb data.
function L.describe(char, regionId, twoHanded)
	if not char then return nil end
]=], [=[
-- Returns { hp, broken, cond, lines } or nil when the character has no limb data.
function L.describe(char, regionId)
	if not char then return nil end
]=] },
{ [=[
		hp = hp, broken = broken, cond = L.condition(hp, broken),
		lines = L.effectLines(regionId, hp, broken, twoHanded),
	}
]=], [=[
		hp = hp, broken = broken, cond = L.condition(hp, broken),
		lines = L.effectLines(regionId, hp, broken),
	}
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.Movesets", hunks = {
{ [=[
--   zone ("head" | "high" | "mid" | "low"), dmg / poise multipliers,
--   knockback = { back, lift }, knockdown, armor (super armour in startup).

]=], [=[
--   zone ("head" | "high" | "mid" | "low"), dmg / poise multipliers,
--   pause = frames the wind-up pose is held before the blow, rest = frames the finished
--   pose stays before the way back to guard (both inside f),
--   knockback = { back, lift }, knockdown, armor (super armour in startup).
-- A blow of a weapon's own style (ReplicatedStorage.WeaponStyles, made from the approved films) has its finished motion with it instead of poses:
--   motion, gap (how near its step ends), fastest (the most it may be sped up, so that the raised blade stays long enough to be seen),
--   windows = { { from, to }, ... } the frames after the startup in which it wounds, when there are several.
--   For the picture of a kick only: plant = { at, ahead } (share of the recovery at which
--   the kicking foot stands again, studs in front of the guard), hop (studs off the ground).

]=] },
{ [=[

local function register(set)
	if type(set) ~= "table" or not set.id then return end
	if M.Sets[set.id] then warn("[Movesets] duplicate moveset id " .. set.id) end
]=], [=[

-- Each weapon's own way to fight replaces the light chain, the heavy and the critical its moveset came with. What a blow does (knockback,
-- charge, armour, cost) is taken over from the one in its place; when and how it moves comes from the film.
local KEPT = { "poise", "dmg", "knockback", "knockdown", "armor", "charge", "cost" }
local function ownStyle(set)
	local folder = ReplicatedStorage:FindFirstChild("WeaponStyles")
	local module = CFG.OwnStyles.Enabled and folder and folder:FindFirstChild(set.id)
	if not module then return end
	local ok, style = pcall(require, module)
	if not ok then warn("[Movesets] WeaponStyles." .. set.id .. ": " .. tostring(style)) return end
	local function heir(move, old)
		for _, key in ipairs(KEPT) do
			if old and move[key] == nil then move[key] = old[key] end
		end
		if move.windows then move.dmg, move.poise = (move.dmg or 1) / #move.windows, (move.poise or 1) / #move.windows end -- several strikes share what one did
		return move
	end
	local was = set.Light
	set.Light, set.ownGuard = {}, style.guard
	for i, move in ipairs(style.light) do
		set.Light[i] = heir(move, i == #style.light and was[#was] or was[math.min(i, #was - 1)])
	end
	set.Heavy, set.Skill = heir(style.heavy, set.Heavy), heir(style.skill, set.Skill)
end

local function register(set)
	if type(set) ~= "table" or not set.id then return end
	ownStyle(set)
	if M.Sets[set.id] then warn("[Movesets] duplicate moveset id " .. set.id) end
]=] },
{ [=[
				local line = id .. "." .. tostring(move.id) .. ": "
				if move.pre or move.post or move.spin or (move.src ~= nil and move.src ~= "L") or move.type == "strike" then
					table.insert(M.SheetReport, line .. "kept (own keys or a body strike)")
]=], [=[
				local line = id .. "." .. tostring(move.id) .. ": "
				if move.motion or move.pre or move.post or move.spin or (move.src ~= nil and move.src ~= "L") or move.type == "strike" then
					table.insert(M.SheetReport, line .. "kept (own keys or a body strike)")
]=] },
{ [=[
			if set[name] then set[name], set.Sink[name], set.Feet[name] = ground(set[name]) end
		end
	end
end
]=], [=[
			if set[name] then set[name], set.Sink[name], set.Feet[name] = ground(set[name]) end
		end
		if set.ownGuard then -- the blows out of a run and a jump were made from the old guard: they keep it for their signature
			set.BankGuard = set.Guard
			set.Guard, set.Sink.Guard, set.Feet.Guard = ground(set.ownGuard)
		end
	end
end
]=] },
{ [=[
function M.banked(wdef, set, move, suffix)
	local name = set.id .. (suffix or "")
]=], [=[
function M.banked(wdef, set, move, suffix)
	if move.motion then return not suffix and Clips.fromBank(move.motion, move) or nil end
	local name = set.id .. (suffix or "")
]=] },
{ [=[
	if not entry then return nil end
	if entry.sig ~= Clips.signature(move, set.Guard, wdef) then
		M.Stale[name .. "." .. move.id] = true
]=], [=[
	if not entry then return nil end
	if entry.sig ~= Clips.signature(move, set.BankGuard or set.Guard, wdef) then
		M.Stale[name .. "." .. move.id] = true
]=] },
{ [=[
	if not clip then
		clip = M.banked(wdef, set, move) or Clips.bake(move, set.Guard, wdef)
		clip.zone = move.zone
]=], [=[
	if not clip then
		clip = M.banked(wdef, set, move) or Clips.bake(move, set.BankGuard or set.Guard, wdef)
		clip.zone = move.zone
]=] },
{ [=[
				table.insert(problems, ("%s/%s: no frame data"):format(id, move.id))
			elseif range then
]=], [=[
				table.insert(problems, ("%s/%s: no frame data"):format(id, move.id))
			elseif move.motion then -- timed by HitboxData: what counts is that the raised blade is seen and that it begins to wound where the film says
				if Clips.windAt(move) + 4 > f[1] then table.insert(problems, ("%s/%s: no pause before the blow"):format(id, move.id)) end
			elseif range then
]=] },
{ [=[
			end
			if not (move.wind and move.hit) then table.insert(problems, ("%s/%s: no wind-up or strike pose"):format(id, move.id)) end
			-- clips are per moveset; an iconic weapon may share nothing at all
]=], [=[
			end
			if not (move.motion or move.wind and move.hit) then table.insert(problems, ("%s/%s: no wind-up or strike pose"):format(id, move.id)) end
			-- clips are per moveset; an iconic weapon may share nothing at all
]=] },
{ [=[
			seenMove[move.id] = id
			for _, pose in ipairs({ move.wind, move.hit }) do
				local o = seenPose[pose]
]=], [=[
			seenMove[move.id] = id
			for _, pose in ipairs(move.motion and {} or { move.wind, move.hit }) do
				local o = seenPose[pose]
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.SwingWay", hunks = {
{ [=[
	if not spot then
		local pose, roll, yaw, lunge = Clips.sample(s.clip, index / GRID, scratch)
		pose.yaw = yaw
]=], [=[
	if not spot then
		local pose, roll, yaw, lunge, drop = Clips.sample(s.clip, index / GRID, scratch)
		pose.yaw = yaw
]=] },
{ [=[
		if not base then return nil end
		local forward = Vector3.new(0, 0, -(lunge or 0))
		local width = (CFG.Trail[s.move.kind] or CFG.Trail.light).width -- the trail covers this much of the blade, from the tip
]=], [=[
		if not base then return nil end
		-- a weapon's own blow also steps aside and sinks (WeaponStyles)
		local forward = if s.clip.settle then Vector3.new(Clips.track(s.clip.side, index / GRID), -drop, -lunge) else Vector3.new(0, 0, -(lunge or 0))
		local width = (CFG.Trail[s.move.kind] or CFG.Trail.light).width -- the trail covers this much of the blade, from the tip
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.TouchGuess", hunks = {
{ [=[
--   ping. It is only for the eye. Who is hit, and what it does, stays with CombatServer, whose sweep this repeats.
-- Dependencies: Kinematics, Clips.
-- Public: TouchGuess.body(char, root, player) -> Body?; sweep(play, frame, aim, bodies) -> body?, touched; ahead(play, frame, aim, body) -> boolean.
]=], [=[
--   ping. It is only for the eye. Who is hit, and what it does, stays with CombatServer, whose sweep this repeats.
-- Dependencies: Kinematics, Clips, HitboxData.
-- Public: TouchGuess.body(char, root, player) -> Body?; sweep(play, frame, aim, bodies) -> body?, touched; ahead(play, frame, aim, body) -> boolean.
]=] },
{ [=[
local CLIPS = require(ReplicatedStorage:WaitForChild("Clips")) :: any

export type Body = { char: Model, from: Vector3, to: Vector3, radius: number }
export type Aim = { root: CFrame, rig: any, wdef: any } -- who strikes: the root part's CFrame, the rig (Kinematics) and the weapon

]=], [=[
local CLIPS = require(ReplicatedStorage:WaitForChild("Clips")) :: any
local BOXES = require(ReplicatedStorage:WaitForChild("HitboxData"))

export type Body = { char: Model, at: CFrame, scale: number, stance: string }
export type Aim = { root: CFrame, rig: any, wdef: any, weapon: string? } -- who strikes: the root part's CFrame, the rig (Kinematics) and the weapon with its name

]=] },
{ [=[

-- As CombatServer.capsuleOf: studs under and over the root at scale 1, and the radius.
local STAND, LYING = { -2.7, 2.2, 1, 0.35 }, { -2.7, -1.4, 2.1, 0 }
local LYING_IN = { knockdown = true, downed = true }
]=], [=[

local LYING_IN = { knockdown = true, downed = true }
]=] },
{ [=[
local UNTOUCHED = { dead = true, dash = true } -- a dash may slip the blow: that is for the server to say
local SAMPLES, LOOK = 8, 0.5 -- samples a frame, as the server; frames between two samples of a whole swing
local CLOSE = 1.3 -- studs: a swing that passes this near a body it wounds has met it, to the eye
]=], [=[
local UNTOUCHED = { dead = true, dash = true } -- a dash may slip the blow: that is for the server to say
local SAMPLES, LOOK = 8, 0.25 -- samples a frame, as the server; frames between two samples of a whole swing
local CLOSE = 1.3 -- studs: a swing that passes this near a body it wounds has met it, to the eye
]=] },
{ [=[

-- The capsule of someone a blow can meet, or nil. `player`: you strike at another player's body.
function TouchGuess.body(char: Model, root: BasePart, player: boolean?): Body?
]=], [=[

-- The body of someone a blow can meet, as HitboxData.Body has it, or nil. `player`: you strike at another player's body.
function TouchGuess.body(char: Model, root: BasePart, player: boolean?): Body?
]=] },
{ [=[
	if type(phase) ~= "string" or UNTOUCHED[phase] or (player and sheltered(root.Position)) then return nil end
	local size, scale = if LYING_IN[phase] then LYING else STAND, char:GetScale()
	local at = root.Position
	return { char = char, from = at + Vector3.yAxis * size[1] * scale, to = at + Vector3.yAxis * size[2] * scale, radius = size[3] * scale + size[4] }
end
]=], [=[
	if type(phase) ~= "string" or UNTOUCHED[phase] or (player and sheltered(root.Position)) then return nil end
	local lying = LYING_IN[phase]
	return { char = char, at = if lying then CFrame.new(root.Position) else root.CFrame, scale = char:GetScale(), stance = if lying then "lying" else "stand" }
end

local function gapTo(at: CFrame, body: Body, p0: Vector3, p1: Vector3): number
	return BOXES.bodyGap(KIN.segDist, at, body.scale, body.stance, p0, p1)
end
]=] },
{ [=[
local function weapon(clip: any, at: number, move: any, aim: Aim): (Vector3?, Vector3)
	local pose, roll, yaw = CLIPS.sample(clip, at, scratch)
	pose.yaw = yaw
	local base, tip, blade = KIN.striker(aim.rig, pose, aim.wdef, move.src, roll)
	pose.yaw = nil
	if not base then return nil, Vector3.zero end
]=], [=[
local function weapon(clip: any, at: number, move: any, aim: Aim): (Vector3?, Vector3)
	local pose, roll, yaw, _, sink = CLIPS.sample(clip, at, scratch)
	pose.yaw, pose.drop = yaw, clip.settle and sink * (aim.rig.scale or 1) or nil
	local base, tip, blade = KIN.striker(aim.rig, pose, aim.wdef, move.src, roll)
	pose.yaw, pose.drop = nil, nil
	if not base then return nil, Vector3.zero end
]=] },
{ [=[
	for at = play.clip.marks.HitStart, play.clip.marks.HitEnd, LOOK do
		local base, tip = weapon(clip, at, play.move, aim)
		if base then
]=], [=[
	for at = play.clip.marks.HitStart, play.clip.marks.HitEnd, LOOK do
		local base, tip = nil, Vector3.zero
		if CLIPS.wounds(play.clip, at) then base, tip = weapon(clip, at, play.move, aim) end
		if base then
]=] },
{ [=[
	local swing = swingOf(clip, play, aim)
	local low, high = aim.root:PointToObjectSpace(body.from), aim.root:PointToObjectSpace(body.to)
	for i, at in swing.at do
]=], [=[
	local swing = swingOf(clip, play, aim)
	local there, wide = aim.root:ToObjectSpace(body.at), BOXES.radius(aim.weapon, play.move.src)
	for i, at in swing.at do
]=] },
{ [=[
			local tip = swing.tip[i]
			if KIN.segDist(swing.base[i], tip, low, high) <= body.radius then return at end
			if i > 1 and KIN.segDist(swing.tip[i - 1], tip, low, high) <= body.radius then return at end
		end
]=], [=[
			local tip = swing.tip[i]
			if gapTo(there, body, swing.base[i], tip) <= wide then return at end
			if i > 1 and at - swing.at[i - 1] <= LOOK and gapTo(there, body, swing.tip[i - 1], tip) <= wide then return at end
		end
]=] },
{ [=[
	local steps = math.clamp(math.ceil((to - from) * SAMPLES), 1, 32)
	local last: Vector3?, refused: { [Model]: boolean } = play.sweptTip, {}
]=], [=[
	local steps = math.clamp(math.ceil((to - from) * SAMPLES), 1, 32)
	local wide = BOXES.radius(aim.weapon, move.src)
	local last: Vector3?, refused: { [Model]: boolean } = play.sweptTip, {}
]=] },
{ [=[
		local at = from + (to - from) * i / steps
		local base, tip = weapon(clip, at, move, aim)
]=], [=[
		local at = from + (to - from) * i / steps
		if not CLIPS.wounds(clip, at) then last = nil continue end -- between the two blows of a critical
		local base, tip = weapon(clip, at, move, aim)
]=] },
{ [=[
			if not refused[body.char] and (not met.shown or (move.rehit and at - met.shown >= move.rehit)) then
				local gap = KIN.segDist(a, b, body.from, body.to)
				if gap > body.radius and last then gap = math.min(gap, (KIN.segDist(last, b, body.from, body.to))) end
				gap -= body.radius
				local passed = gap > met.near + 0.02 and met.near <= CLOSE and not meets(clip, at, play, aim, body)
]=], [=[
			if not refused[body.char] and (not met.shown or (move.rehit and at - met.shown >= move.rehit)) then
				local gap = gapTo(body.at, body, a, b)
				if gap > wide and last then gap = math.min(gap, gapTo(body.at, body, last, b)) end
				gap -= wide
				local passed = gap > met.near + 0.02 and met.near <= CLOSE and not meets(clip, at, play, aim, body)
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.WeaponData", hunks = {
{ [=[
		TwoHanded = true, LeftHand = { -1.5, -0.6 },
		Reach = 3.45, Butt = 2, StrikeFrom = 0.6, EdgeMode = "double", Edge = X, GripRoll = 90, WalkSpeed = 13, ParryBonus = -2,
		Damage = 13, Poise = 25, HeavyDamage = 28, HeavyPoise = 65, HeavyCost = 20, FinisherPoise = 35, Stun = 0.75, Tag = { STR = 100 } },
	Battleaxe = { Name = "Battleaxe", Class = "greataxe", Carry = "greatsword", Moveset = "Berserker", Model = "Greataxe",
]=], [=[
		TwoHanded = true, LeftHand = { -1.5, -0.6 },
		-- (the haft below the head strikes too: nobody is safe by standing nose to nose with the axe)
		Reach = 3.45, Butt = 2, StrikeFrom = 0.25, EdgeMode = "double", Edge = X, GripRoll = 90, WalkSpeed = 13, ParryBonus = -2,
		Damage = 13, Poise = 25, HeavyDamage = 28, HeavyPoise = 65, HeavyCost = 20, FinisherPoise = 35, Stun = 0.75, Tag = { STR = 100 } },
	Battleaxe = { Name = "Battleaxe", Class = "greataxe", Carry = "greatsword", Moveset = "Berserker", Model = "Greataxe",
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.WeaponDebug", hunks = {
{ [=[
-- and prints the worst error of each attack once it ends.

]=], [=[
-- and prints the worst error of each attack once it ends.
-- D.box(from, to, radius): the box the SERVER swept in this frame, red, for a third of a second. The server sends it only to
-- players with the attribute HitboxView (F2, Tools), whether F6 is on or not.

]=] },
{ [=[
	local tip = cf.Position + cf.UpVector * (butt and -(wdef.Butt or 1) or reach)
	local base = cf.Position + cf.UpVector * (butt and 0 or reach * (wdef.StrikeFrom or 0.2))
	local edge = cf:VectorToWorldSpace(wdef.Edge or Vector3.new(0, 0, -1))
]=], [=[
	local tip = cf.Position + cf.UpVector * (butt and -(wdef.Butt or 1) or reach)
	local base = cf.Position + cf.UpVector * (butt and 0 or move and move.src == "Both" and -(wdef.Butt or 1) or reach * (wdef.StrikeFrom or 0.2))
	local edge = cf:VectorToWorldSpace(wdef.Edge or Vector3.new(0, 0, -1))
]=] },
{ [=[
	s.lastRoot = root and root.Position
end

function D.clear()
	if folder then folder:Destroy() end
	folder = nil
]=], [=[
	s.lastRoot = root and root.Position
end

local RED_BOX = Color3.fromRGB(230, 45, 40)
function D.box(from, to, radius)
	local wide = math.max(radius, 0.05) * 2
	local rod = part(RED_BOX, Enum.PartType.Cylinder)
	rod.Size = Vector3.new(math.max((to - from).Magnitude, 0.05), wide, wide)
	rod.CFrame = CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.pi / 2, 0)
	rod.Transparency = 0.45
	Debris:AddItem(rod, 0.33)
end

function D.clear()
	if folder then folder:Destroy() end
	folder = nil
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.WeaponModels", hunks = {
{ [=[
--   The blade, shaft or head runs along the Grip's +Y.
--   The flat of a blade faces +-X; the TRUE EDGE faces -Z (WeaponData.Edge).
--   Axe and hammer heads sit on the -Z side, so they face the way of the cut.
]=], [=[
--   The blade, shaft or head runs along the Grip's +Y.
--   In Specs the flat of a blade faces +-X and the TRUE EDGE -Z. The sculpted weapons
--   carry it on +X (WeaponData.Edge = X): build() turns a stand-in for one of those
--   a quarter turn, so the edge leads its cuts too.
--   Axe and hammer heads sit on the -Z side, so they face the way of the cut.
]=] },
{ [=[
}

function WM.build(name)
	local spec = WM.Specs[name]
]=], [=[
}

local QUARTER = CFrame.Angles(0, -math.pi / 2, 0) -- -Z to +X

-- whether the weapon this stand-in serves has its true edge on +X
function WM.turned(name)
	local data = require(game:GetService("ReplicatedStorage"):WaitForChild("WeaponData"))
	for id, def in pairs(data) do
		if type(def) == "table" and (def.Model or id) == name then return def.Edge ~= nil and def.Edge.X > 0.5 end
	end
	return false
end

function WM.build(name)
	local spec = WM.Specs[name]
]=] },
{ [=[
	model.PrimaryPart = grip
	for _, s in ipairs(spec) do
]=], [=[
	model.PrimaryPart = grip
	local turned = WM.turned(name)
	for _, s in ipairs(spec) do
]=] },
{ [=[
		if extra then cf = cf * CFrame.Angles(math.rad(extra[1]), math.rad(extra[2]), math.rad(extra[3])) end
		p.CFrame = cf
		p.Color = s[4]
]=], [=[
		if extra then cf = cf * CFrame.Angles(math.rad(extra[1]), math.rad(extra[2]), math.rad(extra[3])) end
		p.CFrame = turned and QUARTER * cf or cf
		p.Color = s[4]
]=] }
} })
table.insert(PATCHES, { path = "ServerScriptService.AdminServer", hunks = {
{ [=[
	return { ok = true, msg = ("Spawned %d %s."):format(made, made == 1 and "NPC" or "NPCs") }
end

-- [ElysiumCreatures] a creature on a sleeping host (passive) or a fighting one; and the mood of those you spawned
handlers.SpawnCreature = function(player, id, fights)
	local listed = nil
]=], [=[
	return { ok = true, msg = ("Spawned %d %s."):format(made, made == 1 and "NPC" or "NPCs") }
end

-- [ElysiumCombat] draws the hitboxes the server sweeps, for this admin only (CombatServer, WeaponDebug)
handlers.Hitboxes = function(player)
	local on = not player:GetAttribute("HitboxView")
	player:SetAttribute("HitboxView", on or nil)
	return { ok = true, msg = if on then "Hitboxes of weapons are shown to you. F6 adds edge and tip path." else "Hitboxes are hidden." }
end

-- [ElysiumCreatures] a creature on a sleeping host (passive) or a fighting one; and the mood of those you spawned
handlers.SpawnCreature = function(player, id, fights)
	local listed = nil
]=] }
} })
table.insert(PATCHES, { path = "ServerScriptService.CombatServer", hunks = {
{ [=[
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local TENDRILS = require(ReplicatedStorage:WaitForChild("KeeperAttacks")) -- [ElysiumKeeper]
]=], [=[
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local BOXES = require(ReplicatedStorage:WaitForChild("HitboxData")) -- how wide a blow is, how soon the next light one may land
local TENDRILS = require(ReplicatedStorage:WaitForChild("KeeperAttacks")) -- [ElysiumKeeper]
]=] },
{ [=[
	f.state = state
	local legacy = LEGACY_STATE[state] or state
]=], [=[
	f.state = state
	if state ~= "idle" then f.lightDue = nil end -- a light blow that was waiting for its time is off
	local legacy = LEGACY_STATE[state] or state
]=] },
{ [=[
	char:GetAttributeChangedSignal("MoveMul"):Connect(function() updateSpeed(f) end) -- [ElysiumFight]
	char:GetAttributeChangedSignal("NoSprint"):Connect(function() updateSpeed(f) end)
]=], [=[
	char:GetAttributeChangedSignal("MoveMul"):Connect(function() updateSpeed(f) end) -- [ElysiumFight]
	char:GetAttributeChangedSignal("SprintMul"):Connect(function() updateSpeed(f) end)
	char:GetAttributeChangedSignal("NoSprint"):Connect(function() updateSpeed(f) end)
]=] },
{ [=[
			- (f.char:GetAttribute("CarrySlow") or 0)) -- set by GameServer when over the carry limit
		if f.atk and not f.atk.freed then speed *= ACFG.Input.AttackMove end
]=], [=[
			- (f.char:GetAttribute("CarrySlow") or 0)) -- set by GameServer when over the carry limit
		if f.sprinting and s == "idle" then speed *= f.char:GetAttribute("SprintMul") or 1 end -- a wounded leg
		if f.atk and not f.atk.freed then speed *= ACFG.Input.AttackMove end
]=] },
{ [=[
	if f.state == "dead" or f.state == "downed" then return end
	setState(f, "idle")
]=], [=[
	if f.state == "dead" or f.state == "downed" then return end
	if f.state == "stunned" then f.freedAt = now() end
	setState(f, "idle")
]=] },
{ [=[
local HEAVY_KIND = { heavy = true, finisher = true, skill = true, air = true }
local function legacyKind(kind) return (kind == "heavy" or kind == "skill") and "Heavy" or "Light" end
]=], [=[
local HEAVY_KIND = { heavy = true, finisher = true, skill = true, air = true }
local WOUNDS = { heavy = "Heavy", air = "Heavy", skill = "Critical", finisher = "Ending" } -- the blows that may wound a limb (LimbData.CFG.Wound); the end of a light string too
local function legacyKind(kind) return (kind == "heavy" or kind == "skill") and "Heavy" or "Light" end
]=] },
{ [=[
		local tset = movesetOf(target)
		local window = card("parryFrames", P.Window, target, (a.frames or P.Window) + (tdef.ParryBonus or (tset and tset.ParryBonus) or 0), attacker, a) * (HEAVY_KIND[kind] and P.HeavyWindowMul or 1) / FPS
		if th >= target.parryAt and th <= target.parryAt + window and facing(target, attacker, P.Arc) then
]=], [=[
		local tset = movesetOf(target)
		local window = card("parryFrames", target.parryFrames or P.Window, target, (a.frames or target.parryFrames or P.Window) + (tdef.ParryBonus or (tset and tset.ParryBonus) or 0), attacker, a) * (HEAVY_KIND[kind] and P.HeavyWindowMul or 1) / FPS
		if th >= target.parryAt and th <= target.parryAt + window and facing(target, attacker, P.Arc) then
]=] },
{ [=[
			flash(target, "Parry")
			card("parried", nil, target, attacker, a) -- [ElysiumCards]
]=], [=[
			flash(target, "Parry")
			LIMBS.fought(target.char) LIMBS.fought(attacker.char)
			card("parried", nil, target, attacker, a) -- [ElysiumCards]
]=] },
{ [=[
			else
				stun(attacker, P.Stagger + (a.longer or 0), "Stunned", "parried", -dir) -- [ElysiumAbilities]
			end
]=], [=[
			else
				-- long enough for the parrier's own weapon: a slow one must not lose the blow it has earned
				local first = tset and MOVESETS.move(tset, "Light", 1)
				local own = first and (MOVESETS.clip(target.weapon, tdef, tset, first).marks.HitStart + P.RiposteSpare) / FPS or 0
				stun(attacker, math.max(P.Stagger, own) + (a.longer or 0), "Stunned", "parried", -dir) -- [ElysiumAbilities]
			end
]=] },
{ [=[
	end
	-- BLOCK: the guard was already up and faces the blow
	if target.blocking and th >= target.blockFrom and not a.unblockable and (facing(target, attacker, B.Arc) or card("wideGuard", false, target)) then -- [ElysiumAbilities]
		local heavy = HEAVY_KIND[kind] == true
]=], [=[
	end
	-- BLOCK: the guard was already up and faces the blow. A press too early for the tighter window of a heavy blow is a block, never a hole
	if target.blocking and th >= (target.parryAt or target.blockFrom) and not a.unblockable and (facing(target, attacker, B.Arc) or card("wideGuard", false, target)) then -- [ElysiumAbilities]
		local heavy = HEAVY_KIND[kind] == true
]=] },
{ [=[
		if a.done then a.done(target, "blocked") end -- [ElysiumAbilities]
		if not target.unhurt then LIMBS.hit(target.char, attacker.char, atk, lk, 1, true) end -- [ElysiumFight]
		send("Blocked", target.char, attacker.char, heavy, ACFG.Feel.HitStop.block, a.hits[target])
]=], [=[
		if a.done then a.done(target, "blocked") end -- [ElysiumAbilities]
		LIMBS.fought(target.char) LIMBS.fought(attacker.char) -- a blocked blow never wounds, it only keeps the fight going
		send("Blocked", target.char, attacker.char, heavy, ACFG.Feel.HitStop.block, a.hits[target])
]=] },
{ [=[
		if SKILLS.use then skillsCall(SKILLS.use, nil, target, "block", attacker, atk.Poise * B.StaminaPerPoise) end -- [ElysiumProgression]
		local broke = damagePoise(target, card("poise", atk.Poise, target, atk.Poise, attacker, a, true)) -- [ElysiumCards]
		if (broke or target.resolve <= 0) and target.state ~= "downed" then
]=], [=[
		if SKILLS.use then skillsCall(SKILLS.use, nil, target, "block", attacker, atk.Poise * B.StaminaPerPoise) end -- [ElysiumProgression]
		local weight = atk.Poise * (target.char:GetAttribute("GuardCostMul") or 1) -- a hurt left arm holds the guard badly
		local broke = damagePoise(target, card("poise", weight, target, weight, attacker, a, true)) -- [ElysiumCards]
		if (broke or target.resolve <= 0) and target.state ~= "downed" then
]=] },
{ [=[
	local grounded = target.state == "knockdown"
	local dmg = atk.Damage * a.dmgMul
	if t < target.guardBrokenUntil then dmg *= B.GuardBreakBonus end
]=], [=[
	local grounded = target.state == "knockdown"
	local parts = a.clip and a.clip.windows
	local more = parts ~= nil and a.hits[target] < parts[#parts][1] -- a critical of two strikes: the first one only holds him, throwing down and wounding is for the last
	local dmg = atk.Damage * a.dmgMul * (attacker.char:GetAttribute("HurtDamageMul") or 1) -- a hurt right arm strikes weaker
	if t < target.guardBrokenUntil then dmg *= B.GuardBreakBonus end
]=] },
{ [=[
	applyDamage(target, dmg, attacker, atk, a) -- [ElysiumCards]
	local region, broke = target.unhurt and "Torso" or LIMBS.hit(target.char, attacker.char, atk, lk, 1, false) -- [ElysiumFight]
	card("hit", nil, target, attacker, a, broke) -- [ElysiumCards]
	local reaction = "flinch"
]=], [=[
	applyDamage(target, dmg, attacker, atk, a) -- [ElysiumCards]
	local region, wounded = "Torso", false -- [ElysiumFight]
	if not target.unhurt then region, wounded = LIMBS.hit(target.char, attacker.char, atk, not more and (a.ends and "Ending" or WOUNDS[kind]) or nil) end
	card("hit", nil, target, attacker, a, wounded) -- [ElysiumCards]
	local reaction = "flinch"
]=] },
{ [=[
			reaction = "armor"
		elseif move and move.knockdown and not target.noKnockdown then
]=], [=[
			reaction = "armor"
		elseif more then
			reaction = "stagger"
			stun(target, ACFG.React.Stagger, "Stunned", "stagger", dir)
		elseif move and move.knockdown and not target.noKnockdown then
]=] },
{ [=[
			reaction = "stagger"
			stun(target, ACFG.React.Stagger * (target.char:GetAttribute("StunMul") or 1), "Stunned", "stagger", dir)
			push(target, dir, ACFG.React.StaggerPush.dist, ACFG.React.StaggerPush.frames)
]=], [=[
			reaction = "stagger"
			stun(target, ACFG.React.Stagger, "Stunned", "stagger", dir)
			push(target, dir, ACFG.React.StaggerPush.dist, ACFG.React.StaggerPush.frames)
]=] },
{ [=[
		else
			stun(target, ACFG.React.Flinch * (target.char:GetAttribute("StunMul") or 1), "Stunned", "flinch", dir) -- [ElysiumFight]
		end
]=], [=[
		else
			stun(target, ACFG.React.Flinch, "Stunned", "flinch", dir) -- [ElysiumFight]
		end
]=] },
{ [=[
	end
	local top = 2.2
	if target.char:GetAttribute("Swim") then -- [ElysiumDiving] a swimmer is met where the body lies
]=], [=[
	end
	local top = 1.2 -- for the arms of creatures: one shape round all of a person; blades ask gapTo
	if target.char:GetAttribute("Swim") then -- [ElysiumDiving] a swimmer is met where the body lies
]=] },
{ [=[
		local up = target.root.CFrame.UpVector
		return pos - up * 2.7 * s, pos + up * top * s, 1.0 * s + 0.35
	end -- [ElysiumDiving] end
	if target.dash and target.dash.def.low then top = 0.2 end
	return pos - Vector3.new(0, 2.7 * s, 0), pos + Vector3.new(0, top * s, 0), 1.0 * s + 0.35
end
]=], [=[
		local up = target.root.CFrame.UpVector
		return pos - up * 1.9 * s, pos + up * top * s, 0.9 * s + BOXES.Margin
	end -- [ElysiumDiving] end
	if target.dash and target.dash.def.low then top = -0.5 end
	return pos - Vector3.new(0, 1.9 * s, 0), pos + Vector3.new(0, top * s, 0), 0.9 * s + BOXES.Margin
end

local function stanceOf(target)
	if target.state == "knockdown" or target.state == "downed" then return "lying" end
	return if target.dash and target.dash.def.low then "low" else "stand"
end
]=] },
{ [=[
	if not bodies then
		local q0, q1, radius = capsuleOf(target, pos)
]=], [=[
	if not bodies then
		if not (target.hitBody or target.hitHalf) then
			local stance = stanceOf(target)
			local at = if stance == "lying" then CFrame.new(pos) else target.root.CFrame.Rotation + pos
			return BOXES.bodyGap(KIN.segDist, at, target.scale or 1, stance, p0, p1)
		end
		local q0, q1, radius = capsuleOf(target, pos)
]=] },
{ [=[
	local track = (a.clip.hit or a.clip).move or a.clip.move
	if not (f.player and a.move.kind == "sprint" and track) then return 0 end
	if f.root.AssemblyLinearVelocity:Dot(look) < ACFG.Net.LeadSpeed then return 0 end -- it stands: nothing is on the way
	leadParams.FilterDescendantsInstances = fighterChars()
]=], [=[
	local track = (a.clip.hit or a.clip).move or a.clip.move
	local own = a.clip.settle ~= nil -- a blow with its own way of the body (WeaponStyles): its steps are as late as those of a run
	if not (f.player and (a.move.kind == "sprint" or own) and track) then return 0 end
	if not own and f.root.AssemblyLinearVelocity:Dot(look) < ACFG.Net.LeadSpeed then return 0 end -- it stands: nothing is on the way
	leadParams.FilterDescendantsInstances = fighterChars()
]=] },
{ [=[
	return math.min(fall, ACFG.Net.DropMax, ground and math.max(0, ground.Distance - stand) or math.huge)
end

local function sweep(f, a, f0, f1, t)
	local clip, move, look = a.clip, a.move, f.root.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z).Unit
]=], [=[
	return math.min(fall, ACFG.Net.DropMax, ground and math.max(0, ground.Distance - stand) or math.huge)
end

-- Who has the hitboxes shown (F2, Tools: only an admin can set it) and stands near. Nil: nobody, the usual case.
local BOX_RANGE = 120
local function boxViewers(at)
	local near
	for _, f in pairs(fighters) do
		if f.player and f.player:GetAttribute("HitboxView") and (f.root.Position - at).Magnitude < BOX_RANGE then
			near = near or {}
			table.insert(near, f.player)
		end
	end
	return near
end

local function sweep(f, a, f0, f1, t)
	local clip, move, look = a.clip, a.move, f.root.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z).Unit
]=] },
{ [=[
	end
	if not cands then return end
	local rewind = math.min(pingOf(f) + (f.player and ACFG.Net.InterpDelay or 0), ACFG.Net.MaxRewind)
]=], [=[
	end
	local seen = boxViewers(rootCF.Position)
	if not (cands or seen) then return end
	cands = cands or {}
	local rewind = math.min(pingOf(f) + (f.player and ACFG.Net.InterpDelay or 0), ACFG.Net.MaxRewind)
]=] },
{ [=[
	local prevTip
	local room, track = leadRoom(f, a, look)
	rootCF -= Vector3.yAxis * dropRoom(f, a)
]=], [=[
	local prevTip
	local wide = BOXES.radius(f.weapon, move.src)
	local room, track = leadRoom(f, a, look)
	local aside = track and room > 0 and a.clip.side
	local right = Vector3.new(-look.Z, 0, look.X)
	rootCF -= Vector3.yAxis * dropRoom(f, a)
]=] },
{ [=[
		local fr = f0 + (f1 - f0) * i / steps
		local pose, roll, yaw = CLIPS.sample(path, fr, scratch)
		pose.yaw = yaw
		local base, tip, blade = KIN.striker(rig, pose, a.wdef, move.src, roll)
		pose.yaw = nil
		if not base then return end
]=], [=[
		local fr = f0 + (f1 - f0) * i / steps
		local pose, roll, yaw, _, sink = CLIPS.sample(path, fr, scratch)
		pose.yaw, pose.drop = yaw, clip.settle and sink * (rig.scale or 1) or nil -- (the old blows were made without their sinking)
		local base, tip, blade = KIN.striker(rig, pose, a.wdef, move.src, roll)
		pose.yaw, pose.drop = nil, nil
		if not base then return end
]=] },
{ [=[
		local wb, wt = rootCF * base, rootCF * tip
		local lead = room > 0 and math.clamp(CLIPS.track(track, fr) - CLIPS.track(track, fr - ACFG.Net.BodyDelay * FPS * a.rate), 0, room) or 0
		for idx = #cands, 1, -1 do
]=], [=[
		local wb, wt = rootCF * base, rootCF * tip
		local late = fr - ACFG.Net.BodyDelay * FPS * a.rate
		local lead = room > 0 and math.clamp(CLIPS.track(track, fr) - CLIPS.track(track, late), 0, room) or 0
		local beside = aside and right * (CLIPS.track(aside, fr) - CLIPS.track(aside, late)) or Vector3.zero
		for idx = #cands, 1, -1 do
]=] },
{ [=[
			local pos = rewind > 0.001 and posAt(target, t - rewind) or target.root.Position
			if lead > 0 then pos -= look * leadTo(a, rootCF.Position, look, lead, pos) end -- (the target nearer is the attacker further)
			local gap = gapTo(target, pos, wb, wt)
			if gap > 0 and prevTip then gap = gapTo(target, pos, prevTip, wt) end -- the path of the point between samples
			if gap <= 0 then
]=], [=[
			local pos = rewind > 0.001 and posAt(target, t - rewind) or target.root.Position
			pos -= beside
			if lead > 0 then pos -= look * leadTo(a, rootCF.Position, look, lead, pos) end -- (the target nearer is the attacker further)
			local gap = gapTo(target, pos, wb, wt) - wide
			if gap > 0 and prevTip then gap = gapTo(target, pos, prevTip, wt) - wide end -- the path of the point between samples
			if gap <= 0 then
]=] },
{ [=[
		prevTip = wt
		if #cands == 0 then return end
	end
]=], [=[
		prevTip = wt
		if seen and i == steps then for _, viewer in ipairs(seen) do sendTo(viewer, "Box", f.char, wb, wt, wide) end end
		if #cands == 0 and not seen then return end
	end
end

-- a critical of two blows wounds only in the frames of each of them
local function sweepWindows(f, a, f0, f1, t)
	for _, w in ipairs(a.clip.windows or { { f0, f1 } }) do
		local from, to = math.max(f0, w[1]), math.min(f1, w[2])
		if to > from then sweep(f, a, from, to, t) end
		if f.atk ~= a then return end -- parried
	end
]=] },
{ [=[
	if not move then return false end
	-- numbers of the move on this weapon, then slowed by hurt arms and sped by Dexterity
	local base = MOVESETS.attackOf(wdef, move)
	local atk = LIMBS.scaleAttack(f.char, base)
	atk = skillsCall(SKILLS.scaleAttack, nil, f, atk) or atk -- [ElysiumSkills] DEX attack speed
	if f.resolve < atk.Cost then return false end
]=], [=[
	if not move then return false end
	-- numbers of the move on this weapon, sped by Dexterity. A wound never changes them
	local base = MOVESETS.attackOf(wdef, move)
	local atk = skillsCall(SKILLS.scaleAttack, nil, f, base) or base -- [ElysiumSkills] DEX attack speed
	if f.resolve < atk.Cost then return false end
]=] },
{ [=[
	local rate = base.Windup / math.max(atk.Windup, 1e-3)
	rate = math.clamp(rate, 0.6, range and move.f[1] / range.startup[1] or 1.25)
	if swim then rate *= 0.72 end -- [ElysiumDiving] DiveConfig.Fight.Rate
]=], [=[
	local rate = base.Windup / math.max(atk.Windup, 1e-3)
	rate = math.clamp(rate, 0.6, move.fastest or range and move.f[1] / range.startup[1] or 1.25)
	if swim then rate *= 0.72 end -- [ElysiumDiving] DiveConfig.Fight.Rate
]=] },
{ [=[
	local clip = MOVESETS.clip(f.weapon, wdef, set, move)
	if slot == "Light" then f.chain = index else f.chain = 0 end
]=], [=[
	local clip = MOVESETS.clip(f.weapon, wdef, set, move)
	if kind == "Light" then -- quick strings, and between them a pause that nothing shortens (HitboxData.Strings)
		local wait = BOXES.wait(f.lightLast, t, clip.marks.HitStart / FPS / rate, f.weapon, slot == "Light" and index or nil, set.Chain)
		if wait > 0.001 then
			f.lightDue = t + wait
			return false
		end
		f.lightDue = nil
	end
	if slot == "Light" then f.chain = index else f.chain = 0 end
]=] },
{ [=[
		t0 = t, rate = rate, hits = {}, lastFrame = 0, dmgMul = 1, charge = 0,
		canCharge = move.charge ~= nil and clip.marks.ChargeAt ~= nil,
]=], [=[
		t0 = t, rate = rate, hits = {}, lastFrame = 0, dmgMul = 1, charge = 0,
		ends = slot == "Light" and (index >= set.Chain or BOXES.opens(f.weapon, index + 1, set.Chain)) or nil, -- the last blow of a string
		canCharge = move.charge ~= nil and clip.marks.ChargeAt ~= nil,
]=] },
{ [=[
		a.lastFrame = marks.HitStart
	end
]=], [=[
		a.lastFrame = marks.HitStart
		if a.slot == "Light" or a.kind == "sprint" or a.kind == "air" then
			f.lightLast = BOXES.last(t, f.weapon, a.slot == "Light" and f.chain or nil, a.set.Chain)
		end
	end
]=] },
{ [=[
		elseif not a.unseen then
			sweep(f, a, a.lastFrame, math.min(frame, marks.HitEnd), t)
		end
]=], [=[
		elseif not a.unseen then
			sweepWindows(f, a, a.lastFrame, math.min(frame, marks.HitEnd), t)
		end
]=] },
{ [=[
			local look = f.root.CFrame.LookVector * Vector3.new(1, 0, 1)
			if look.Magnitude > 0.1 then nudge(f, look.Unit * math.sign(d), math.abs(d)) end
		end
]=], [=[
			local look = f.root.CFrame.LookVector * Vector3.new(1, 0, 1)
			if look.Magnitude > 0.1 then
				if clip.settle and d > 0 then -- like a player: its step ends at the blow's own distance from whoever stands in the way
					for _, target in pairs(fighters) do
						if canHit(f, target) then d = leadTo(a, f.root.Position, look.Unit, d, target.root.Position) end
					end
				end
				nudge(f, look.Unit * math.sign(d), math.abs(d))
			end
		end
		local s = clip.side and CLIPS.track(clip.side, frame) - CLIPS.track(clip.side, a.lastFrame) or 0
		if math.abs(s) > 1e-3 then
			local right = f.root.CFrame.RightVector * Vector3.new(1, 0, 1)
			if right.Magnitude > 0.1 then nudge(f, right.Unit * math.sign(s), math.abs(s)) end
		end
]=] },
{ [=[
		local tdef = WEAPONS[f.weapon] or {}
		local window = card("parryFrames", P.Window, f, P.Window + (tdef.ParryBonus or 0)) / FPS -- [ElysiumCards]
		f.parryAt = pressed
]=], [=[
		local tdef = WEAPONS[f.weapon] or {}
		f.parryFrames = if t - (f.freedAt or -math.huge) < P.StringFrames / FPS then P.StringWindow else P.Window
		local window = card("parryFrames", f.parryFrames, f, f.parryFrames + (tdef.ParryBonus or 0)) / FPS -- [ElysiumCards]
		f.parryAt = pressed
]=] },
{ [=[
		local u0, u1 = math.clamp((frame - dt * FPS) / def.frames, 0, 1), math.clamp(frame / def.frames, 0, 1)
		local step = (CLIPS.track(ACFG.Dash.Curve, u1) - CLIPS.track(ACFG.Dash.Curve, u0)) * def.dist * (f.char:GetAttribute("Heavier") and 0.75 or 1) -- [ElysiumAbilities]
		nudge(f, d.dir, step)
]=], [=[
		local u0, u1 = math.clamp((frame - dt * FPS) / def.frames, 0, 1), math.clamp(frame / def.frames, 0, 1)
		local step = (CLIPS.track(ACFG.Dash.Curve, u1) - CLIPS.track(ACFG.Dash.Curve, u0)) * def.dist * (f.char:GetAttribute("DashMul") or 1) * (f.char:GetAttribute("Heavier") and 0.75 or 1) -- [ElysiumAbilities]
		nudge(f, d.dir, step)
]=] },
{ [=[
			if f.atk and attacking(f) then stepAttack(f, t, dt) end
			if f.dash then stepDash(f, t, dt) end
]=], [=[
			if f.atk and attacking(f) then stepAttack(f, t, dt) end
			if f.lightDue and t >= f.lightDue then
				f.lightDue = nil
				if f.state == "idle" and not f.blocking then attack(f, "Light") end
			end
			if f.dash then stepDash(f, t, dt) end
]=] },
{ [=[
			if f.state ~= "downed" and f.state ~= "dead" then
				f.resolve = math.min(char:GetAttribute("MaxResolve") or CFG.MaxResolve, f.resolve + CFG.ResolveRegen * (char:GetAttribute("ResolveRegenMul") or 1) * (char:GetAttribute("SkillResolveMul") or 1) * card("regen", 1, f) * dt) -- [ElysiumFight] [ElysiumSkills]
				if not f.blocking and t >= f.poiseRegenAt then
]=], [=[
			if f.state ~= "downed" and f.state ~= "dead" then
				f.resolve = math.min(char:GetAttribute("MaxResolve") or CFG.MaxResolve, f.resolve + CFG.ResolveRegen * (char:GetAttribute("SkillResolveMul") or 1) * card("regen", 1, f) * dt) -- [ElysiumFight] [ElysiumSkills]
				if not f.blocking and t >= f.poiseRegenAt then
]=] }
} })
table.insert(PATCHES, { path = "ServerScriptService.CombatTests", hunks = {
{ [=[
			local riposte = fastest[id] + fr(ping) -- the parrier learns of the parry one trip late, the swing travels back
			if riposte > fr(CFG.Parry.Stagger) then
				table.insert(riposteFail, ("%s (%.0ff > %.0ff)"):format(id, riposte, fr(CFG.Parry.Stagger)))
			end
]=], [=[
			local riposte = fastest[id] + fr(ping) -- the parrier learns of the parry one trip late, the swing travels back
			local held = math.max(fr(CFG.Parry.Stagger), fastest[id] + CFG.Parry.RiposteSpare)
			if riposte > held then
				table.insert(riposteFail, ("%s (%.0ff > %.0ff)"):format(id, riposte, held))
			end
]=] }
} })
table.insert(PATCHES, { path = "ServerScriptService.LimbService", hunks = {
{ [=[
-- Put this ModuleScript in ServerScriptService, named "LimbService".
-- CombatServer requires it: every clean or blocked hit calls LimbService.hit,
-- swings are slowed through LimbService.scaleAttack, and walk speed reads the
-- MoveMul attribute. GameServer calls LimbService.treat when a bandage heals.
-- The rules and numbers live in ReplicatedStorage.LimbData.
]=], [=[
-- Put this ModuleScript in ServerScriptService, named "LimbService".
-- CombatServer requires it: every clean hit calls LimbService.hit, a blocked or
-- parried one LimbService.fought, and it reads what a wound costs from the
-- character's attributes. GameServer calls LimbService.treat when a bandage heals.
-- The rules and numbers live in ReplicatedStorage.LimbData.
]=] },
{ [=[
local S = {}
local tracked = {} -- [character] = { limbs, lastHit, baseJump, hum }

local function twoHanded(char)
	local w = WEAPONS[char:GetAttribute("Weapon") or ""]
	return w and w.TwoHanded == true
end

]=], [=[
local S = {}
local tracked = {} -- [character] = { limbs, lastHit, baseJump, hum, wounds, misses, had }: the last three belong to the fight that is going on

]=] },
{ [=[
	end
	local works = st.limbs -- [ElysiumCards] a limb that broke a moment ago can still work
	for _, id in ipairs(LIMB.Regions) do
]=], [=[
	end
	local works = st.limbs -- [ElysiumCards] a limb that was wounded a moment ago can still work
	for _, id in ipairs(LIMB.Regions) do
]=] },
{ [=[
		local l = st.limbs[id]
		if l.broken and (l.worksUntil or 0) > os.clock() then
			if works == st.limbs then works = table.clone(st.limbs) end
]=], [=[
		local l = st.limbs[id]
		local hurt = LIMB.wounded(l)
		if hurt and (l.worksUntil or 0) > os.clock() then
			if works == st.limbs then works = table.clone(st.limbs) end
]=] },
{ [=[
		end
		if l.wasBroken and not l.broken then CARDS.healed(char, id) end
		l.wasBroken = l.broken
	end
	local e = LIMB.effects(works, twoHanded(char))
	for k, v in pairs(e) do
]=], [=[
		end
		if l.wasHurt and not hurt then CARDS.healed(char, id) end
		l.wasHurt = hurt
	end
	local e = LIMB.effects(works)
	for k, v in pairs(e) do
]=] },
{ [=[
	local hum = char:FindFirstChildOfClass("Humanoid")
	local st = { limbs = LIMB.newLimbs(), lastHit = -math.huge, hum = hum }
	if hum then st.baseJump = CFG.BaseJumpHeight or (hum.UseJumpPower and hum.JumpPower or hum.JumpHeight) end
]=], [=[
	local hum = char:FindFirstChildOfClass("Humanoid")
	local st = { limbs = LIMB.newLimbs(), lastHit = -math.huge, hum = hum, wounds = 0, misses = 0, had = {} }
	if hum then st.baseJump = CFG.BaseJumpHeight or (hum.UseJumpPower and hum.JumpPower or hum.JumpHeight) end
]=] },
{ [=[
	publish(char, st)
	char:GetAttributeChangedSignal("Weapon"):Connect(function()
		if tracked[char] then publish(char, st) end
	end)
	char.AncestryChanged:Connect(function(_, parent)
]=], [=[
	publish(char, st)
	char.AncestryChanged:Connect(function(_, parent)
]=] },
{ [=[
	local st = tracked[char]
	return st and st.limbs
end

-- Damage one region directly. Returns true if it broke on this hit.
]=], [=[
	local st = tracked[char]
	return st and st.limbs
end

-- [ElysiumCards] a card may let a region that was just hurt work on for a while
local function keepsWorking(char, st, regionId)
	local works = CARDS.stubborn(char, regionId)
	if works <= 0 then return end
	st.limbs[regionId].worksUntil = os.clock() + works
	task.delay(works + 0.05, function() if tracked[char] == st then publish(char, st) end end)
end

-- Damage one region directly. Returns true if it broke on this hit.
]=] },
{ [=[
		broke = true
		local works = CARDS.stubborn(char, regionId)
		if works > 0 then
			l.worksUntil = os.clock() + works
			task.delay(works + 0.05, function() if tracked[char] == st then publish(char, st) end end)
		end
	end
]=], [=[
		broke = true
		keepsWorking(char, st, regionId)
	end
]=] },
{ [=[

-- A hit from attackerChar on targetChar. kind: "Light" | "Heavy".
-- Returns the region hit and whether it broke.
function S.hit(targetChar, attackerChar, atk, kind, chain, blocked)
	if not (targetChar and atk) then return nil end
]=], [=[

-- The fight goes on for this character: a blow was given, taken, blocked or parried.
function S.fought(char)
	local st = tracked[char]
	if st then st.lastHit = os.clock() end
end

-- A clean hit from attackerChar on targetChar. blow: what may wound ("Ending" |
-- "Heavy" | "Critical", nil for any other). Returns the region hit and whether
-- the blow wounded it. rand: for the tests.
function S.hit(targetChar, attackerChar, atk, blow, rand)
	if not (targetChar and atk) then return nil end
]=] },
{ [=[
	local st = tracked[targetChar] or S.track(targetChar)
	local region
	if blocked then
		-- the guard takes it on the arms: both for two-handers, else the weapon arm
		region = (twoHanded(targetChar) and math.random() < 0.5) and "LeftArm" or "RightArm"
	else
		local side = 0
		local tr = targetChar:FindFirstChild("HumanoidRootPart")
		local ar = attackerChar and attackerChar:FindFirstChild("HumanoidRootPart")
		if tr and ar then
			local x = tr.CFrame:PointToObjectSpace(ar.Position).X
			side = x > 0.75 and 1 or (x < -0.75 and -1 or 0)
		end
		region = LIMB.pickRegion(zoneOf(swingName(atk, chain)), side)
	end
	local broke = S.damage(targetChar, region, LIMB.hitDamage(atk, kind, blocked))
	-- [ElysiumMagic] what made the injury (cut, pierce, blunt), so clients can draw the right one (InjuryFX)
]=], [=[
	local st = tracked[targetChar] or S.track(targetChar)
	local side = 0
	local tr = targetChar:FindFirstChild("HumanoidRootPart")
	local ar = attackerChar and attackerChar:FindFirstChild("HumanoidRootPart")
	if tr and ar then
		local x = tr.CFrame:PointToObjectSpace(ar.Position).X
		side = x > 0.75 and 1 or (x < -0.75 and -1 or 0)
	end
	local W = LIMB.CFG.Wound
	local zone = zoneOf(swingName(atk, 1))
	local chance = LIMB.woundChance(blow, st.wounds, st.misses)
	if chance > 0 and CARDS.woundChance then chance = CARDS.woundChance(attackerChar, targetChar, blow, chance) end -- [ElysiumCards]
	local wounds = chance > 0 and (rand or math.random)() < chance
	local region = LIMB.pickRegion(zone, side, rand, wounds and st.had or nil)
	if not region then wounds, region = false, LIMB.pickRegion(zone, side, rand) end
	wounds = wounds and CARDS.breaks(targetChar, region) -- [ElysiumCards] an old scar may hold
	local l = st.limbs[region]
	st.lastHit = os.clock()
	if attackerChar then S.fought(attackerChar) end
	if wounds then
		st.wounds, st.misses, st.had[region] = st.wounds + 1, 0, true
		if not l.broken then l.hp = math.min(l.hp, W.At) end
		if region == "Head" or region == "Eyes" then l.passes = st.lastHit + W.HeadTime end
		keepsWorking(targetChar, st, region)
	else
		if chance > 0 then st.misses += 1 end
		if l.hp > W.Closed then l.hp = math.max(W.Closed, l.hp - LIMB.bruise(atk)) end
	end
	-- [ElysiumMagic] what made the injury (cut, pierce, blunt), so clients can draw the right one (InjuryFX)
]=] },
{ [=[
	local held = attackerChar and WEAPONS[attackerChar:GetAttribute("Weapon") or ""]
	local hurtBy = blocked and "blunt" or (LIMB.CFG.WoundKinds and LIMB.CFG.WoundKinds[held and held.Class or "fists"]) or "cut"
	targetChar:SetAttribute("LimbHurt_" .. region, hurtBy)
	if not blocked then st.lastHit = os.clock() end
	return region, broke
end

-- A copy of an attack with its timing slowed by hurt arms.
function S.scaleAttack(char, atk)
	local mul = char:GetAttribute("SwingMul") or 1
	if mul <= 1.001 then return atk end
	local out = table.clone(atk)
	out.Windup = atk.Windup * mul
	out.Recovery = atk.Recovery * mul
	return out
end
]=], [=[
	local held = attackerChar and WEAPONS[attackerChar:GetAttribute("Weapon") or ""]
	targetChar:SetAttribute("LimbHurt_" .. region, (LIMB.CFG.WoundKinds and LIMB.CFG.WoundKinds[held and held.Class or "fists"]) or "cut")
	publish(targetChar, st)
	return region, wounds
end
]=] },
{ [=[
		local hum = st.hum
		if hum and hum.Health > 0 and t - st.lastHit >= LIMB.CFG.RegenDelay * (char:GetAttribute("WoundCloseMul") or 1) -- [ElysiumAbilities]
]=], [=[
		local hum = st.hum
		local eased = false
		for _, id in ipairs({ "Head", "Eyes" }) do -- a dazed head clears while the fight goes on
			local l = st.limbs[id]
			if l.passes and t >= l.passes then
				l.passes = nil
				if not l.broken and l.hp < LIMB.CFG.Wound.Closed then l.hp, eased = LIMB.CFG.Wound.Closed, true end
			end
		end
		if eased then publish(char, st) end
		if hum and hum.Health > 0 and t - st.lastHit >= LIMB.CFG.RegenDelay * (char:GetAttribute("WoundCloseMul") or 1) -- [ElysiumAbilities]
]=] },
{ [=[
			local changed = false
			for _, l in pairs(st.limbs) do
]=], [=[
			local changed = false
			if st.wounds > 0 or st.misses > 0 then st.wounds, st.misses, st.had = 0, 0, {} end -- the fight is over
			for _, l in pairs(st.limbs) do
]=] },
{ [=[
				if l.hp < LIMB.CFG.MaxHP then
					l.hp = math.min(LIMB.CFG.MaxHP, l.hp + (l.broken and LIMB.CFG.BrokenRegenRate or LIMB.CFG.RegenRate) * step)
]=], [=[
				if l.hp < LIMB.CFG.MaxHP then
					if not l.broken and LIMB.wounded(l) then l.hp = LIMB.CFG.Wound.Closed end
					l.hp = math.min(LIMB.CFG.MaxHP, l.hp + (l.broken and LIMB.CFG.BrokenRegenRate or LIMB.CFG.RegenRate) * step)
]=] }
} })
table.insert(PATCHES, { path = "StarterPlayer.StarterPlayerScripts.AdminClient", hunks = {
{ [=[
	-- [ElysiumTraverse] test course for pole swing and the grappling hook
	row(tl, "Swing and hook course", nil, "THREE SWING BARS AND TWO HOOK RINGS AHEAD OF YOU", { { text = "Build", onClick = function() call("TraverseCourse") end } }, 32)
]=], [=[
	-- [ElysiumTraverse] test course for pole swing and the grappling hook
	row(tl, "Hitboxes", nil, "DRAW WHERE EVERY WEAPON WOUNDS, FOR YOU ONLY", { { text = "On / off", width = 84, onClick = function() call("Hitboxes") end } }, 5)
	row(tl, "Swing and hook course", nil, "THREE SWING BARS AND TWO HOOK RINGS AHEAD OF YOU", { { text = "Build", onClick = function() call("TraverseCourse") end } }, 32)
]=] }
} })
table.insert(PATCHES, { path = "StarterPlayer.StarterPlayerScripts.CombatClient", hunks = {
{ [=[
--   double-tap W or Left Ctrl   sprint         1-4   starter weapons
--   F6          weapon debug: edge direction and tip path

]=], [=[
--   double-tap W or Left Ctrl   sprint         1-4   starter weapons
--   F6          weapon debug: edge direction, tip path and hitboxes (only after an admin has switched it on in F2, Tools)

]=] },
{ [=[
local DEBUG = require(ReplicatedStorage:WaitForChild("WeaponDebug"))
local WAY = ReplicatedStorage:FindFirstChild("SwingWay") and require(ReplicatedStorage.SwingWay) -- [ElysiumStrikes] optional: the strikes read the blade's exact way from it
]=], [=[
local DEBUG = require(ReplicatedStorage:WaitForChild("WeaponDebug"))
local BOXES = require(ReplicatedStorage:WaitForChild("HitboxData"))
local WAY = ReplicatedStorage:FindFirstChild("SwingWay") and require(ReplicatedStorage.SwingWay) -- [ElysiumStrikes] optional: the strikes read the blade's exact way from it
]=] },
{ [=[
local function strikerPart(char, wdef, src)
	if src == nil or src == "R" or src == "Butt" then
		local grip = gripOf(char, "EquippedWeapon")
]=], [=[
local function strikerPart(char, wdef, src)
	if src == nil or src == "R" or src == "Butt" or src == "Both" then
		local grip = gripOf(char, "EquippedWeapon")
]=] },
{ [=[
			if src == "Butt" then return grip, 0, -(wdef and wdef.Butt or 1) end
			return grip, reach * (wdef and wdef.StrikeFrom or 0.2), reach
]=], [=[
			if src == "Butt" then return grip, 0, -(wdef and wdef.Butt or 1) end
			if src == "Both" then return grip, -(wdef and wdef.Butt or 1), reach end
			return grip, reach * (wdef and wdef.StrikeFrom or 0.2), reach
]=] },
{ [=[
	rig.scale = r.char:GetScale()
	return { root = root.CFrame, rig = rig, wdef = r.wdef }
end
]=], [=[
	rig.scale = r.char:GetScale()
	return { root = root.CFrame, rig = rig, wdef = r.wdef, weapon = r.weapon }
end
]=] },
{ [=[
	p.predicted = predicted and clock() or nil
	r.guardMode = "off"
]=], [=[
	p.predicted = predicted and clock() or nil
	if move.kind ~= "heavy" and move.kind ~= "skill" then
		r.lightLast = BOXES.last(p.t0 + clip.marks.HitStart / FPS / p.rate, r.weapon, move.slot == "Light" and move.index or nil, r.set.Chain)
	end
	r.guardMode = "off"
]=] },
{ [=[
end
local LEG_BLOWS = { LFoot = true, RFoot = true, LKnee = true, RKnee = true }
]=], [=[
end
local TWIST = KIN.Twist -- the joints whose turn about their own length is told apart
local LEG_BLOWS = { LFoot = true, RFoot = true, LKnee = true, RKnee = true }
]=] },
{ [=[
			end
			stopPlay(r, K.BlendOut)
			return stancePose(r), 0, 0, stanceSink(r), false
]=], [=[
			end
			stopPlay(r, clip.settle or K.BlendOut)
			return stancePose(r), 0, 0, stanceSink(r), false
]=] },
{ [=[
			end
			local on = frame >= marks.HitStart - 2 and frame <= marks.HitEnd + K.FollowFrames
			if WAY then WAY.note(r.char, clip, move, r.wdef, frame) end
			if on and not p.fired.swing then
]=], [=[
			end
			local on = if clip.windows then CLIPS.wounds(clip, frame, 2) else frame >= marks.HitStart - 2 and frame <= marks.HitEnd + K.FollowFrames
			if WAY then WAY.note(r.char, clip, move, r.wdef, frame) end
			if not on and clip.windows then p.fired.swing = nil end -- the second blow is heard as well
			if on and not p.fired.swing then
]=] },
{ [=[
		local sprinting = char:GetAttribute("Sprinting") == true
		local carryClass = w and w.Carry ~= "none" and w.Carry or nil
]=], [=[
		local sprinting = char:GetAttribute("Sprinting") == true
		r.upperMove = (r.upperMove or 1) + ((attackingNow and 0.35 or 1) - (r.upperMove or 1)) * (1 - math.exp(-22 * dt)) -- eased: a blow out of a vault or a slide must not jump
		local carryClass = w and w.Carry ~= "none" and w.Carry or nil
]=] },
{ [=[
			opts.hold = carryClass
			opts.build = char:GetAttribute("Build")
]=], [=[
			opts.hold = carryClass
			opts.long = carryClass == "shield" and (w.Reach or 0) > 4 and "shieldspear" or nil -- a spear beside a shield is still a long shaft in a vault
			opts.build = char:GetAttribute("Build")
]=], [=[
			opts.long = carryClass == "shield" and (w.Reach or 0) > 4 and "shieldspear" or nil -- [WallScale] a spear beside a shield is still a long shaft in a vault
			opts.build = char:GetAttribute("Build")
]=], [=[
			opts.long = carryClass == "shield" and (w.Reach or 0) > 4 and "shieldspear" or nil -- [WallScale] a spear beside a shield is still a long shaft in a vault
			opts.build = char:GetAttribute("Build")
]=] },
{ [=[
			opts.feet = set and set.Feet and (set.Feet[r.stance] or set.Feet.Guard) or nil
			opts.guard, opts.quiet, opts.upper = set ~= nil and not relaxed, math.max(r.legW, r.fullW), attackingNow and 0.35 or 1
			opts.scale, opts.skirt = r.scale, char:GetAttribute("LongSkirt") ~= nil
]=], [=[
			opts.feet = set and set.Feet and (set.Feet[r.stance] or set.Feet.Guard) or nil
			opts.guard, opts.quiet, opts.upper = set ~= nil and not relaxed, math.max(r.legW, r.fullW), r.upperMove
			opts.scale, opts.skirt = r.scale, char:GetAttribute("LongSkirt") ~= nil
]=] },
{ [=[
		local carryTarget = wantCarry and weights.travel or 0 -- all of it, also in the slow sprint of short or loaded legs: half a carry has the blade in the arm
		r.carryW += (carryTarget - r.carryW) * (1 - math.exp(-9 * dt))
		local carry = r.carryW > 0.01 and LOCO.carryPose(carryClass, weights.run, r.carryPose) or nil
]=], [=[
		local carryTarget = wantCarry and weights.travel or 0 -- all of it, also in the slow sprint of short or loaded legs: half a carry has the blade in the arm
		r.carryW += (carryTarget - r.carryW) * (1 - math.exp(-(ACFG.Loco.CarryRate or 9) * dt))
		local carry = r.carryW > 0.01 and LOCO.carryPose(carryClass, weights.run, r.carryPose) or nil
]=], [=[
		local carryTarget = wantCarry and weights.travel or 0 -- all of it, also in the slow sprint of short or loaded legs: half a carry has the blade in the arm
		r.carryW += (carryTarget - r.carryW) * (1 - math.exp(-(not weights.dashing and (weights.full or 0) < 0.05 and ACFG.Loco.CarryRate or 9) * dt)) -- [WallScale] the rate
		local carry = r.carryW > 0.01 and LOCO.carryPose(carryClass, weights.run, r.carryPose) or nil
]=], [=[
		local carryTarget = wantCarry and weights.travel or 0 -- all of it, also in the slow sprint of short or loaded legs: half a carry has the blade in the arm
		r.carryW += (carryTarget - r.carryW) * (1 - math.exp(-(not weights.dashing and (weights.full or 0) < 0.05 and ACFG.Loco.CarryRate or 9) * dt)) -- [WallScale] the rate
		local carry = r.carryW > 0.01 and LOCO.carryPose(carryClass, weights.run, r.carryPose) or nil
]=] },
{ [=[
		-- the upper body of the stride gives way to an attack so the blade goes where the clip says
		local upperMove = attackingNow and 0.35 or 1

]=], [=[
		-- the upper body of the stride gives way to an attack so the blade goes where the clip says
		local upperMove = r.upperMove

]=] },
{ [=[
					combat = ANIM.toJoint(joint, scratchAngles)
				end
]=], [=[
					combat = ANIM.toJoint(joint, scratchAngles)
					local twist = TWIST[key] and shown[TWIST[key]]
					if twist and twist[1] ~= 0 then
						scratchAngles[1], scratchAngles[2], scratchAngles[3] = 0, twist[1] * cw, 0
						combat *= ANIM.toJoint(joint, scratchAngles)
					end
				end
]=] },
{ [=[
				local ang = mine and roll or 0
				if weld:GetAttribute("Roll") ~= ang then
					weld:SetAttribute("Roll", ang)
					weld.C0 = base * CFrame.Angles(0, math.rad(ang), 0)
				end
]=], [=[
				local ang = mine and roll or 0
				-- a draw from the scabbard: the blade lies in it, and the left hand turns it out of the belt
				local carried = p and p.kind == "attack" and CLIPS.carried(p.clip, math.min(frameOf(p, t), p.clip.len), mine and "slip" or "sheath")
				if not carried and not mine and r.belt then
					carried = r.belt:Lerp(CFrame.identity, 1 - math.exp(-12 * dt)) -- cut off in the middle of it: back into the belt
					if carried.Position.Magnitude < 0.01 then carried = nil end
				end
				if not mine then r.belt = carried or nil end
				local stow = name == "EquippedWeapon" and not left and LOCO.stowed and weights.stowClass and weights.stow or 0
				local hand = stow > 0 and KIN.handOnChest(r.joints)
				if hand then -- both hands climb: the long weapon hangs on the back
					weld:SetAttribute("Roll", nil)
					weld.C0 = hand:Inverse() * LOCO.stowed(weights.stowClass, CFrame.identity, hand * base, stow)
				elseif carried or weld:GetAttribute("Roll") ~= ang then
					weld:SetAttribute("Roll", not carried and ang or nil)
					weld.C0 = base * CFrame.Angles(0, math.rad(ang), 0) * (carried or CFrame.identity)
				end
]=] },
{ [=[
			add += Vector3.new(look.X, 0, look.Z).Unit * d
		end
		-- an attack out of a run does not stop dead: what is left of the speed runs out after the blow
		if p.move and p.move.kind == "sprint" then
]=], [=[
			add += Vector3.new(look.X, 0, look.Z).Unit * d
		end
		if p.clip.side then
			local right, was = root.CFrame.RightVector, p.lastSide or 0
			p.lastSide = CLIPS.track(p.clip.side, frame)
			add += Vector3.new(right.X, 0, right.Z).Unit * (p.lastSide - was)
		end
		-- an attack out of a run does not stop dead: what is left of the speed runs out after the blow
		if p.move and p.move.kind == "sprint" then
]=] },
{ [=[
		local def = d.def
		local reach = def.dist * (char:GetAttribute("Heavier") and 0.75 or 1) -- [ElysiumAbilities]
		local frame = (t - d.t0) * FPS
]=], [=[
		local def = d.def
		local reach = d.reach or def.dist * (char:GetAttribute("DashMul") or 1) * (char:GetAttribute("Heavier") and 0.75 or 1) -- shorter on a wounded leg [ElysiumAbilities]; the same to the end of this dash
		d.reach = reach
		local frame = (t - d.t0) * FPS
]=] },
{ [=[
				rayParams.FilterDescendantsInstances = { char }
				local hit = workspace:Raycast(root.Position, d.dir * (def.dist + 1.5), rayParams)
				local dist = hit and math.max(0, hit.Distance - 1.5) or def.dist
				local from = root.Position
]=], [=[
				rayParams.FilterDescendantsInstances = { char }
				local hit = workspace:Raycast(root.Position, d.dir * (reach + 1.5), rayParams)
				local dist = hit and math.max(0, hit.Distance - 1.5) or reach
				local from = root.Position
]=] },
{ [=[
	end
end

handlers.Equip = function(char)
	local r = char and rigs[char]
	if r then refreshWeapon(r) end
]=], [=[
	end
end

handlers.Box = function(_, from, to, radius) DEBUG.box(from, to, radius) end

handlers.Equip = function(char)
	local r = char and rigs[char]
	if r then refreshWeapon(r) end
]=] },
{ [=[
	end
	return r, MOVESETS.move(set, slot, index), slot, index
end
]=], [=[
	end
	local move = MOVESETS.move(set, slot, index)
	if kind == "Light" and move then -- the server lets the next light blow wait (HitboxData.wait): then it starts when the server says so
		local marks = MOVESETS.clip(r.weapon, r.wdef, set, move, MOVESETS.grade(char:GetAttribute("WeaponLevel"))).marks
		if BOXES.wait(r.lightLast, t, marks.HitStart / FPS, r.weapon, slot == "Light" and index or nil, set.Chain) > 0 then return nil end
	end
	return r, move, slot, index
end
]=] },
{ [=[
	elseif input.KeyCode == Enum.KeyCode.F6 then
		DEBUG.enabled = not DEBUG.enabled
		if not DEBUG.enabled then DEBUG.clear() end
]=], [=[
	elseif input.KeyCode == Enum.KeyCode.F6 then
		DEBUG.enabled = player:GetAttribute("HitboxView") == true and not DEBUG.enabled
		if not DEBUG.enabled then DEBUG.clear() end
]=] }
} })
table.insert(PATCHES, { path = "StarterPlayer.StarterPlayerScripts.EquipmentClient", hunks = {
{ [=[
local LIMB = require(ReplicatedStorage:WaitForChild("LimbData")) -- [ElysiumFight] limb condition in the Body tab
local LIMB_WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local RACES = require(ReplicatedStorage:WaitForChild("RaceData"))
]=], [=[
local LIMB = require(ReplicatedStorage:WaitForChild("LimbData")) -- [ElysiumFight] limb condition in the Body tab
local RACES = require(ReplicatedStorage:WaitForChild("RaceData"))
]=] },
{ [=[
		local ch = player.Character
		local held = ch and LIMB_WEAPONS[ch:GetAttribute("Weapon") or ""]
		local cond = LIMB.describe(ch, r.id, held and held.TwoHanded == true)
		if cond then
]=], [=[
		local ch = player.Character
		local cond = LIMB.describe(ch, r.id)
		if cond then
]=] }
} })
table.insert(NEW, { path = "ReplicatedStorage.HitboxData", source = [=[
--!strict
-- Purpose: what every attack hits and when: shape, size, contact frames, and the pauses that leave time for a parry. One table for all threads.
-- Dependencies: none (numbers only). Rules in words: HITBOX-RULES.md.
-- Public: Time, Weapons[weapon], Strings[weapon], Body, Margin, bodyGap(segDist, cf, scale, stance, p0, p1), radius(weapon, src), opens(weapon, step, count),
--   last(now, weapon, step, count), wait(last, now, startup, weapon, step, count), startup(row), sight(row), gap(row, next).

-- A weapon's blow. Frames at 60 a second: travel (into the raised pose), pause (held), active (contact, the only frames that wound), recovery.
-- src: what wounds (Kinematics.striker): the blade when nil, else a limb or the shaft's other end ("Butt"); at: how far into the contact frames it lands (nil: the middle).
export type Row = { id: string, travel: number, pause: number, active: number, recovery: number, src: string?, at: number? }
export type Weapon = { radius: number, light: { Row }, heavy: Row, crit: { Row } }

local HitboxData = {}
local LIMBS = { RFist = true, LFist = true, RFoot = true, LFoot = true, RKnee = true, LKnee = true, RElbow = true, LElbow = true, Head = true, Shoulder = true }

-- Every number a person's eyes and hands ask for.
HitboxData.Time = {
	Sight = 18, -- frames the raised pose of a blow that opens a string is seen before it lands, at least: 0.25 s to react and 3 frames to spare
	Quick = 22, -- frames between the contacts of two blows inside a string, at least: 18 of flinch, then the guard can still come up
	Pause = 48, -- frames between the contacts of the last blow of a string and the first of the next, at least: 18 of flinch, 0.25 s to react, and time to choose
	Ending = 66, -- the same after the last blow of the chain, at least
	Limb = 0.4, -- half the width of a fist, foot, knee, elbow or shoulder that strikes
}

HitboxData.Weapons = {
	Dagger = {
		radius = 0.12,
		light = {
			{ id = "1 Stab", travel = 8, pause = 17, active = 3, recovery = 7 },
			{ id = "2 Backhand", travel = 7, pause = 5, active = 3, recovery = 7 },
			{ id = "3 Rising stab", travel = 7, pause = 5, active = 3, recovery = 15 },
			{ id = "4 Long stab", travel = 10, pause = 24, active = 3, recovery = 7 },
			{ id = "5 Push kick", travel = 9, pause = 5, active = 4, recovery = 40, src = "RFoot" },
		},
		heavy = { id = "Heavy Thrust", travel = 14, pause = 16, active = 4, recovery = 26 },
		crit = { { id = "Critical Slip", travel = 18, pause = 18, active = 4, recovery = 6 }, { id = "Critical Stick", travel = 0.5, pause = 0.5, active = 4, recovery = 36 } },
	},
	Katana = {
		radius = 0.1,
		light = {
			{ id = "1 Kesa", travel = 11, pause = 26, active = 3, recovery = 7 },
			{ id = "2 Return", travel = 7, pause = 5, active = 3, recovery = 19 },
			{ id = "3 Flat", travel = 10, pause = 26, active = 4, recovery = 6 },
			{ id = "4 Thrust", travel = 8, pause = 5, active = 3, recovery = 42, at = 0.7 },
		},
		heavy = { id = "Heavy Jodan", travel = 15, pause = 18, active = 5, recovery = 30 },
		crit = { { id = "Critical The draw", travel = 22, pause = 22, active = 5, recovery = 40 } },
	},
	Greatsword = {
		radius = 0.18,
		light = {
			{ id = "1 Sweep", travel = 18, pause = 20, active = 5, recovery = 18 },
			{ id = "2 Return", travel = 11, pause = 30, active = 6, recovery = 12 },
			{ id = "3 Fall", travel = 13, pause = 7, active = 7, recovery = 50 },
		},
		heavy = { id = "Heavy Pendulum", travel = 18, pause = 20, active = 8, recovery = 38, at = 0.55 },
		crit = { { id = "Critical Mowing circle", travel = 20, pause = 20, active = 14, recovery = 7, at = 0.16 }, { id = "Critical Fall", travel = 6, pause = 16, active = 6, recovery = 46 } },
	},
	Sword = {
		radius = 0.17,
		light = {
			{ id = "1 Shoulder cut", travel = 10, pause = 18, active = 3, recovery = 8 },
			{ id = "2 Rising cut", travel = 8, pause = 6, active = 3, recovery = 16 },
			{ id = "3 Falling cut", travel = 11, pause = 24, active = 4, recovery = 8 },
			{ id = "4 Thrust", travel = 8, pause = 5, active = 3, recovery = 42, at = 0.7 },
		},
		heavy = { id = "Heavy From the tail", travel = 16, pause = 18, active = 5, recovery = 32 },
		crit = { { id = "Critical Wrath cut", travel = 20, pause = 20, active = 5, recovery = 38 } },
	},
	Spear = {
		radius = 0.17,
		light = {
			{ id = "1 Long thrust", travel = 13, pause = 20, active = 3, recovery = 11, at = 0.7 },
			{ id = "2 High thrust", travel = 11, pause = 9, active = 3, recovery = 20, at = 0.7 },
			{ id = "3 Shove", travel = 13, pause = 26, active = 5, recovery = 41, src = "Butt" },
		},
		heavy = { id = "Heavy Over the rim", travel = 17, pause = 20, active = 4, recovery = 34, at = 0.7 },
		crit = { { id = "Critical Pin", travel = 20, pause = 22, active = 5, recovery = 46, at = 0.7 } },
	},
	Rapier = {
		radius = 0.1,
		light = {
			{ id = "1 Thrust", travel = 9, pause = 17, active = 3, recovery = 7, at = 0.7 },
			{ id = "2 Under the guard", travel = 7, pause = 6, active = 3, recovery = 7, at = 0.7 },
			{ id = "3 Whip cut", travel = 7, pause = 7, active = 3, recovery = 15 },
			{ id = "4 Long lunge", travel = 13, pause = 26, active = 4, recovery = 44, at = 0.7 },
		},
		heavy = { id = "Heavy From above", travel = 15, pause = 18, active = 4, recovery = 34, at = 0.7 },
		crit = { { id = "Critical The salute", travel = 20, pause = 22, active = 4, recovery = 44, at = 0.7 } },
	},
	Longsword = {
		radius = 0.15,
		light = {
			{ id = "1 Wrath cut", travel = 12, pause = 18, active = 4, recovery = 9 },
			{ id = "2 Thwart cut", travel = 9, pause = 7, active = 4, recovery = 15 },
			{ id = "3 Ox thrust", travel = 12, pause = 26, active = 3, recovery = 8, at = 0.7 },
			{ id = "4 Rising cut", travel = 9, pause = 8, active = 4, recovery = 16 },
			{ id = "5 Parting blow", travel = 12, pause = 26, active = 4, recovery = 46 },
		},
		heavy = { id = "Heavy From the left tail", travel = 17, pause = 19, active = 6, recovery = 36 },
		crit = { { id = "Critical Winding thrust", travel = 20, pause = 20, active = 4, recovery = 8, at = 0.7 }, { id = "Critical Crown cut", travel = 13, pause = 13, active = 6, recovery = 44 } },
	},
	Mace = {
		radius = 0.35,
		light = {
			{ id = "1 Shoulder blow", travel = 12, pause = 20, active = 4, recovery = 22 },
			{ id = "2 Backswing", travel = 12, pause = 22, active = 4, recovery = 10 },
			{ id = "3 Rising blow", travel = 10, pause = 8, active = 4, recovery = 18 },
			{ id = "4 Crown blow", travel = 14, pause = 25, active = 5, recovery = 50 },
		},
		heavy = { id = "Heavy Bell swing", travel = 18, pause = 20, active = 6, recovery = 38 },
		crit = { { id = "Critical Knee", travel = 18, pause = 20, active = 4, recovery = 8 }, { id = "Critical Crown", travel = 13, pause = 13, active = 5, recovery = 46 } },
	},
	Sabre = {
		radius = 0.13,
		light = {
			{ id = "1 Riding cut", travel = 10, pause = 18, active = 3, recovery = 20 },
			{ id = "2 Backhand", travel = 11, pause = 23, active = 3, recovery = 9 },
			{ id = "3 Level cut", travel = 8, pause = 6, active = 3, recovery = 8 },
			{ id = "4 Wheel", travel = 8, pause = 7, active = 4, recovery = 44 },
		},
		heavy = { id = "Heavy At the gallop", travel = 16, pause = 18, active = 5, recovery = 36 },
		crit = { { id = "Critical Charge", travel = 20, pause = 20, active = 4, recovery = 8 }, { id = "Critical Second wheel", travel = 8, pause = 8, active = 4, recovery = 42 } },
	},
	Greataxe = {
		radius = 0.4,
		light = {
			{ id = "1 Shoulder chop", travel = 14, pause = 22, active = 5, recovery = 22 },
			{ id = "2 Reaping hook", travel = 13, pause = 26, active = 5, recovery = 22 },
			{ id = "3 Waist chop", travel = 13, pause = 27, active = 5, recovery = 14 },
			{ id = "4 Splitting blow", travel = 14, pause = 8, active = 6, recovery = 54 },
		},
		heavy = { id = "Heavy Felling cut", travel = 18, pause = 21, active = 6, recovery = 40 },
		crit = { { id = "Critical Up from the mud", travel = 21, pause = 22, active = 7, recovery = 48 } },
	},
	Bo = {
		radius = 0.17,
		light = {
			{ id = "1 Long end", travel = 10, pause = 18, active = 3, recovery = 8 },
			{ id = "2 Short end", travel = 8, pause = 7, active = 3, recovery = 8, src = "Butt" },
			{ id = "3 Over the top", travel = 8, pause = 7, active = 4, recovery = 18 },
			{ id = "4 Shin sweep", travel = 11, pause = 23, active = 3, recovery = 9 },
			{ id = "5 Thrust", travel = 8, pause = 6, active = 3, recovery = 45, at = 0.7 },
		},
		heavy = { id = "Heavy Roof beam", travel = 16, pause = 18, active = 5, recovery = 36 },
		crit = { { id = "Critical From the ground", travel = 18, pause = 20, active = 4, recovery = 8, src = "Butt" }, { id = "Critical Falling beam", travel = 12, pause = 12, active = 5, recovery = 46 } },
	},
} :: { [string]: Weapon }

-- The light chain of every weapon: how many blows each quick string has. Between two strings lies the pause in which the defender parries, after the last one the
-- chain is over. quick, pause, ending: frames between two contacts, at least. The type sets the measure, the weapon its own turn of it. (Proposed, but for the rule itself.)
export type Chain = { strings: { number }, quick: number, pause: number, ending: number }
local function chain(strings: { number }, quick: number, pause: number, ending: number): Chain
	return { strings = strings, quick = quick, pause = pause, ending = ending }
end
HitboxData.Strings = {
	Dagger = chain({ 3, 2 }, 22, 52, 66), Karambit = chain({ 2, 3 }, 22, 50, 66),
	Sword = chain({ 2, 2 }, 25, 54, 72), Rapier = chain({ 3, 1 }, 23, 54, 70), Katana = chain({ 2, 2 }, 22, 58, 74), Sabre = chain({ 1, 3 }, 24, 52, 72), Gladius = chain({ 2, 2 }, 22, 48, 66),
	Longsword = chain({ 2, 2, 1 }, 27, 56, 78), Greatsword = chain({ 1, 2 }, 37, 64, 92), Twinsun = chain({ 2, 2 }, 34, 64, 90),
	Spear = chain({ 2, 1 }, 34, 62, 78), Qiang = chain({ 2, 2 }, 25, 54, 74), Hoplite = chain({ 1, 3 }, 26, 54, 74), Moonglaive = chain({ 3, 1 }, 30, 60, 82), Bo = chain({ 3, 2 }, 24, 54, 74),
	Greataxe = chain({ 1, 1, 2 }, 38, 64, 94), Battleaxe = chain({ 1, 3 }, 33, 62, 88), VikingAxe = chain({ 2, 2 }, 28, 56, 78), Mace = chain({ 1, 2, 1 }, 32, 60, 84),
	Kali = chain({ 4, 1 }, 22, 54, 70), TwinBlades = chain({ 2, 4 }, 22, 56, 76), Fists = chain({ 3, 1 }, 22, 50, 66),
} :: { [string]: Chain }

-- What a blow has to reach: somebody of ordinary size, seen from the HumanoidRootPart (feet at -3, crown at 2.1). Arms and weapon do not count.
export type Part = { from: Vector3, to: Vector3, radius: number }
local V3 = Vector3.new
HitboxData.Body = {
	stand = {
		{ from = V3(0, 1.4, 0), to = V3(0, 1.5, 0), radius = 0.6 }, -- head
		{ from = V3(-0.3, 0.2, 0), to = V3(0.3, 0.2, 0), radius = 0.75 }, -- chest and hips
		{ from = V3(0, -0.8, 0), to = V3(0, -2.2, 0), radius = 0.8 }, -- legs
	},
	low = { { from = V3(0, -0.5, 0), to = V3(0, -2.2, 0), radius = 0.8 } }, -- a slide under the blow
	lying = { { from = V3(0, -1.4, 0), to = V3(0, -2.7, 0), radius = 2.1 } }, -- which way somebody fell is not known to the server
} :: { [string]: { Part } }
HitboxData.Margin = 0.2 -- studs added all round: between two reports of a moving body its true place is uncertain by about this much

-- How near the line p0 p1 comes to a body at `cf`; 0 or less: it touches. segDist: Kinematics.segDist.
function HitboxData.bodyGap(segDist: any, cf: CFrame, scale: number, stance: string, p0: Vector3, p1: Vector3): number
	local least = math.huge
	for _, part in HitboxData.Body[stance] do
		local d = segDist(p0, p1, cf * (part.from * scale), cf * (part.to * scale))
		least = math.min(least, d - part.radius * scale)
	end
	return least - HitboxData.Margin
end

-- Half the width of what strikes, for the weapons without a style of their own yet: a blade or stick, and the thick heads.
local PLAIN = 0.15
local HEADS: { [string]: number } = { Mace = 0.35, Fists = 0 }

-- half the width of what strikes
function HitboxData.radius(weapon: string?, src: string?): number
	if src and LIMBS[src] then return HitboxData.Time.Limb end
	local w = weapon and HitboxData.Weapons[weapon]
	return if w then w.radius else HEADS[weapon or ""] or PLAIN
end

local function contact(row: Row): number return row.active * (row.at or 0.5) end
-- frames from the button to the first frame that wounds
function HitboxData.startup(row: Row): number return row.travel + row.pause end
-- frames the raised pose is seen before the blow lands
function HitboxData.sight(row: Row): number return row.pause + contact(row) end
-- frames between the contacts of one blow and the next in the string
function HitboxData.gap(row: Row, next: Row): number return row.active - contact(row) + row.recovery + next.travel + next.pause + contact(next) end

-- For a moveset with another number of blows than the table expects (today's katana has five, its new style four): the same rule, a pause in the middle.
local PLAIN_CHAINS: { { number } } = { { 1 }, { 1, 1 }, { 1, 2 }, { 2, 2 }, { 2, 3 }, { 3, 3 } }
local OTHER = chain({ 2, 2 }, 26, 56, 76)

-- Does this blow begin a string? Then the pause lies before it. count: how many light blows the moveset has.
function HitboxData.opens(weapon: string, step: number, count: number): boolean
	local strings = (HitboxData.Strings[weapon] or OTHER).strings
	local sum = 0
	for _, n in strings do sum += n end
	if sum ~= count then strings = PLAIN_CHAINS[count] or OTHER.strings end
	local first = 1
	for _, n in strings do
		if step == first then return true end
		first += n
	end
	return step >= first
end

-- What a light contact leaves behind. step: its place in the chain, nil for a blow out of a run or a jump.
export type Last = { at: number, weapon: string, step: number?, ended: boolean }
function HitboxData.last(now: number, weapon: string, step: number?, count: number): Last
	return { at = now, weapon = weapon, step = step, ended = step ~= nil and step >= count }
end

-- Seconds a light blow has to wait before it may start (0: now). startup: seconds until it wounds.
-- Only the next blow of the same string may follow quickly. Whatever else is done (cancel, dash, jump, feint, another weapon, starting again), the pause is owed.
function HitboxData.wait(last: Last?, now: number, startup: number, weapon: string, step: number?, count: number): number
	if not last then return 0 end
	local rhythm = HitboxData.Strings[last.weapon] or OTHER
	local owed = rhythm.pause
	if last.ended then
		owed = rhythm.ending
	elseif weapon == last.weapon and step and last.step and step == last.step + 1 and not HitboxData.opens(weapon, step, count) then
		owed = rhythm.quick
	end
	return math.max(0, last.at + owed / 60 - (now + startup))
end

return HitboxData
]=] })
table.insert(NEW, { path = "ReplicatedStorage.WeaponStyles", source = [=[
-- Elysium: every weapon's own way to fight, from the approved films (shared)
-- ModuleScript in ReplicatedStorage, named "WeaponStyles"; one child module per moveset id
-- (combat/weaponstyles/*.lua, made by tools/animlab/styles_bake.py). Movesets reads the children.
return script
]=] })
table.insert(NEW, { path = "ReplicatedStorage.WeaponStyles.DaneAxe", source = [==[
-- Elysium: the Greataxe's own way to fight (light chain, heavy, critical), cut out of the approved films.
-- Made by tools/animlab/styles_bake.py: do not edit. Movesets lays it over the moveset of the same name.
return {
	guard = { R = { 0, -10, 0 }, W = { -4.6, -34.5, 0 }, N = { 3.5, 40.9, 0 }, RS = { 94.6, 41.2, -12.4 }, RT = { 0.6, 0, 0 }, RE = { 11.6, 0, -0 }, RW = { 7.7, -6.9, 3.5 }, LS = { 46.5, -2.8, -17.5 }, LT = { -68.7, -0, -0 }, LE = { 61.7, 0, -0 }, LW = { -1.6, 22, -6.8 }, RH = { 15.4, 0, 11.7 }, RK = { -54, 0, -0 }, RA = { 38.3, 0, -11.2 }, LH = { 43.1, 0, -9.4 }, LK = { -56.6, -0, 0 }, LA = { 13.1, 0, 6.9 } },
	light = {
		{ id = "GreataxeShoulderChop", type = "slash", f = { 36, 5, 22 }, pause = 22, zone = "head", lunge = 1.8, gap = 3, fastest = 1.361,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,20,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63},
			pose = { R = { "O_O`ObOfOjOoOtOyO}P#P&P&P&P&P&P&P&P&P&P&P&P&P&P&P&P&P&P&P&P#OxOkOZOJO;O/O(O#NzNvNsNrNsNsNsNsNtNuNxN}O%O,O3O;OBOJOPOVOZO^O_O_", "NVNSNMNBN6N(MxMlMcM]MZM_MgMmMoMoMoMoMoMoMoMoMoMoMoMnMlMhMbMfM|NCNqOEOxPHPoQ<QiR3RMRURQRMRIRERBR:R)QoQRQ1PkPFP!O[O<N~NiN[NVNV", "O_O_O_O_O^O^O]O[OYOXOWOUOUOUOUOUOUOUOUOUOUOUOUOUOUOUOUOUOUOWOYO]O`ObOdOeOeOfOfOfOfOeOeOdOdOcOcObObOaOaO`O`O_O_O_O_O_O_O_O_O_" }, W = { "O0O6O>OIOVOeOsP#P,P0P2P6P7P6P5P5P9P=P?P8P&OxOlO_OQODO6O#NeNSNrOAO~P,O/NbMkLkM%LgL)KqKoKeKMKMKFKAK=KJK^KoL(LALVM/MDMWMgMqMwN#", "KvKzKtKhKWKFK2JwJ_JJJ=J9J;J<J;J;J=J@J@J5I}IpIdIWIKI?I4I$HiHNHCHXI8IcJPKiMYO1P=PGPJPOPUPUP:P=P=PFPJPIP>P)OxO_O=N}NcNONDNAN@NU", "O_OaOgOoOyP(P4P?PJPSPYP]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P[PWPQPIP=P-OuO`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "P%O}OtOiO[OMO>O1O&N~NzNvNuNvNwNwNtNqNoNtO%O-O6O@OJOTO_OnP%P4P&OlOJONP@PiQOR;R.RERvS)S*S2SCSCSHSKSLS?S-RxRbRIR3QdQNQ<Q-Q#P{Pt", "T+T,T=TYT~UHUtVEVqW9WRW[WYWXWYWYWXWUWUW`WsX!X-X9XBXBXBXBXBXBXBX>W2V4TvS9Q.O7MdM3LqLbL[L[LuLrLrLnLwM-MOM~NMO&OfPBPvQBQ_QnQsQ`", "O_O^OYOUONOGO@O9O3O-O*O(O(O(O(O(O(O(O(O(O(O)O(O(O(O(O(O(O(O(O(O+O/O4O:ODOQO^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "YyYlY2XxXtXiXxYnYuYvYzZ1ZFZSZZZ[ZZZYZXZUZUZSZQZNZJZEZDZEZHZJZNZAZ7YwZUV3W1]EZ(Z<Y]Z;[E]n^}_H_?_3_3^d^7]:[j[,ZdZNZ.YoY_YPYHYq", "T.T0T,T'T&T%T+T6T6T5T4T4T6T8T;T?TCTBTBTFTNTUT]TbTgTnTvU#U-U8ULUGUFU?U3SSSITwTTTURoS!SKT0TfTxTvTzU,U*U*T{TtTjTeTdTdTcTbTZTQTM", "N>NGNVNeNpNzN~N|O)O3O>OFONOVO]OcOiOsO~P3PBPGPMPUP_PfPlPrPwP}P{Q5QIQeR(SzSxR;RBR(SRS+RHQNPcP@P6P,O|OtOkOpOnOoOlOeO^OWOPOPOROO" }, RE = { "PwQ*QjQ~Q}R*QtPxPwPwPwPwPwPwPwPwPwPxPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwV[W<PwR]R.UzULT6RZQKP~PwPwPwPwPwPwQ,Q]QjQ9PwPwPwPwPwPw", 0, 0 }, RW = { "POPNPVPqQ6QUQZQ'PROnO%NBN!MpMhMdM`MRMGM:M8M<M@MBMAM?M8M+LpLdM<M@O'PfR$TxJuI5I<IKE1EwF|GrH!GhGNG9G,GTH!HzIVJRL%N1P-PrPePvQVQT", "NvNpMjLlKzK1J_JxJ=IuIlI|J=JVJiJjJUJ.InIMIBI@I<I5I(HsH`HIH-H'HTH=I(IEJ;I)HPLXKMJoIMImJQKwMGN6NSNpO;OWP#PhQ<QmRMS9S@ROQ6OxNVNL", "P%P(P[Q7QtRPRjR4Q}QOPrP>P%OxOuOtOpOeOYOIOEOIOLOMOMOJODO8N}NrOGOJP|RGS=VcM4M>LeLSGFH7IdKXM#MdM~NBO#OSP+P^PnPgP;O9N2N+NlOOPLPR" }, LS = { "TdTwU4USU}VUW6WnX<XBX<XVXdXbX^XZX^XnXrXnXmXsY,YQZ*Zi[H[v].[w[1Z1YWY!X@U_UqXRX|XbX}X|Y+Y1X|XrY%Y7XwY/YTX{XzXZXxWTWBW'VfVGUsU_", "OBODOSO_OgOvP.PCPUPZPYPXPTPPPQPZPhPkPlPgPTPOPMPGP@P;P4P*OyOcOZO:OIOgOoO_MIKeK6K#J[JWJXJSJMJSJXJZJrJiJiK#K)KEKnL4LILbLoM)M`NX", "MhMnMcM`MbMXMHM9M,M+M.M1M7M<M:M/L}LwLrLkLnLjLcL]LWLOLFLAL?LDL:LHL%KNK/K&MRO<OpP*PRP[P_PjPtPtPuPyPhPwP~PoPoP[P:O|OoO_OZOHNqMr" }, LE = { "VCV(V/VGVcV{WMX;Y,YOY[YdY_YUYKYJYXY]Y^Y]YZYYYXYUYRYQYUYZY]YOYbY-YSYUY%XHTeQ#PwPwPwP|Q*Q)Q&Q)Q(Q6QuQOPwPwPwPwPwPwPwPwPwQ9R^T_", 0, 0 }, LW = { "ONOmObN|MrLqKNI]GkFVElE-DpDjDjDeDQD3D%D'D4D;DADFDIDGD@D6D,D-D1DhEKG9IYL8LOLhL(LLLdL}M(MZNdO;O=O<OSO}PGQVR.RwRWS;S{SQRRQNP.Ny", "R&RFRnS-SFSrTBTSTNT4SzSqSkSfSeSfSdSaS^S[SXSVSRSMSGS>S1R~RmR`RvS2SzTmS-R,RcS;QoR3R,RBRMS!T)TKT/T&U#SuR_R{RPQvPUObNzNWNlO)OYPP", "NwN`NXNvONP+Q+RZT@UTVGW@WgWoWmWvX7XiY#X|XfXXXNXDX>X>XHXVXgXcX`W_VtU'Q|P1P/P+P2P+O}OuOsOVNpNKNONQN.N)N9MFM<M7NeOYPmQ/PVP.OmOY" }, RH = { "Q@QpR4RQRiRyS#S!RtReR_RRRER=R:R<R=R>R?RARCRDRFRGRHRFQ~S%U+VtWMVkUpUmUtVXV{WAWfX)XDXUXZXWXSXOXKX@X)WeW;VgV*U8U>UDUJUOUSUVUWUW", 0, "PxQ.QJQlR.RCRJRAR%QTQ'PWP1OuOlOlOlOlOlOlOlOlOlOlOlOnP(QBR0QLP1OGO(NvODOsPBPyQYR=RwS>SOS[ShSsS|S}SmSRS1RkRFR%QlQWQDQ5Q(P}PzPz" }, RK = { "IkHnH>H'H#H,H<HKHUHLH0H#G}G|G{GxGvGsGqGmGiGfGdGaG^G[GjFBEGE]GFJTMAMAL]K:JUIlI&HGG{GgGhGpGzH'H2HDHfI8IvJhKqMAMAMAMAMAMAMAMAMA", 0, 0 }, RA = { "SnT$S|ShSJS+RrRlRzSASgT%T7T@TCTETFTGTHTJTMTNTOTPTRTVTnTdS:QCO3L~J{K)LoM[N#NHNlO*O8O:O4O-O%NzNqNfNVNBN(McM6LPKoK/JPIxILI0I&I&", 0, "NJN;N%MjMUMJMIMTMmN7N`O)OIO`OhOhOhOhOhOhOhOhOhOhOhOfOONNNGO6O^OmO|P&OkOTODO5O*O$O#O$O#N{NvNqNlNeNZNNNCN:N3N-N<NJNXNeNnNtNvNv" }, LH = { "TAT>T5T$SfS=S&S+S3S@SNS]SgSgS`SNSPSQSRSUSWSYSZS]S_S^SCReQbPCNlLfL5KuKkKtK}L)L0L5L5L0L0MhORQ:RvT2TjT]T2SbS2R`R1QbQ:PtPVPDP=P=", 0, "N]NTN>M{MTM-L[L7L(L+L>LaM0MaN0NGNGNFNFNENDNDNDNCNBNDNXO(OfPCPcPjPhPVP@P*OxOeOROBO;OAOGOAO+N`N+MZMJM[MxN8NUNqO-OCOVOgOrOyO{O{" }, LK = { "IPIQIUI`IwJCJNJ+I_I0HaH=H'H#H.HKHHHFHDH?H;H8H6H3H0H+GyGsH2I'J]MAMAMAMAMAMAMAMAMAMAMAMAJuH]F|EwEPEXExF3FQFwGEGuHIH{IMIuJ3J>J>", 0, 0 }, LA = { "Q)Q*Q+Q)Q!PsPePdPqQ-QMQoR0RGRURVRWRXRYR[R^R_R`RaRbRhS6S}TfU4U<TcT2SlS^SmT%TATcU%U>ULUuVqW=W4VTU[TyToU&U4U;U;U4U'TuTdTSTHTDTD", 0, "PGPMP_PzQ?QiR8RUR`RZRHR+QeQAQ!PpPqPqPqPqPqPqPqPrPrPqPdPDOlO0NgNcNeNtO+O?ONOcOxP,P6P3P.P7POPwQDQXQUQGQ4P{PcPIP1OxOfOVOKODOBOB" }, RT = { "OeOdPRQ$Q8Q;PtOXOEO.NsN_NLN?N8N<NMNkN~O/O1O3O6O;OFOTOdOvP4P8OmP0O_P#P*TESwQ.QXRQUKU@U%TVT/SkSHRrQyQYQ9PiPpPqP?O:NkNoNtO/OVO<", 0, 0 }, LT = { "H3GaG$F`FHEpE9DxDiDmDuDyE#E'E&E#E!D}D~E%E)E-E<EUEwFAFcFuFsF^F;EoD}D2E<E|JLMKO%NJN5N*N6N+MIM<McMmL`M`NrNPN`NdO$NdNJN*MiM.KhIZ", 0, 0 } },
			roll = "RaRlRvS#S,S4S<SCSISOSSSWSZS[S]S]S]S]S]S]S]S]S]S]S]S]S]S]S]S]S]S]S]S]S]QfO~OsPRPnPnPnPmPkPhPdP_PWPPPIP@P7P-P#OvOkO`OTOIO>O3O(", drop = "RNRORRRVR]RdRkRrRyS#S)S-S1S4S7S9S<S>S@SCSGSISLSNSQSTSXS]SaSgSoSyT(T5TCTSTdT~UAUeV'V=VFVFVFVFVFVAV2UyU[U9TqTJT$S[S9RyRcRSRNRN", ahead = "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_OaOrP5PbQ7QnRDRtS;SQSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSV", side = "O_ObOlO{P2PHPaP{Q8QPQgQ{R-R6R:R:R:R:R:R:R:R:R:R:R:R:R6R.R#QsQeQVQHQ;Q0Q(P}PvPnPgP`PWPPPIPBP;P5P/P)P#O{OvOqOmOjOgOdObO`O_O_O_", yaw = 0, } },
		{ id = "GreataxeReapingHook", type = "thrust", f = { 39, 5, 22 }, pause = 26, zone = "low", lunge = 0.4, gap = 3, fastest = 1.583,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,57,58,59,60,61,62,63,64,65,66},
			pose = { R = { "O_O^OZOVOQOKOFOAO=O:O9O9O9O9O9O9O9O9O9O9O9O9O9O9O9O9O9O9O9O9O9O9O9O9O8O6O4O2O/O-O,O,O/O4O9O>O@O@O@O@O@O@O@OBODOFOLOOOROUOXOZO]O_O_O_", "NVNbN~OLP$P^Q;QqRBRcRrRpRoRoRoRoRoRoRoRoRoRoRoRoRoRoRoRoRoRoRoRpRrRuRlRNQ~QGPhP,ORO$NLMsMBL}LsLvLyL|L~M#M'M-M7MBM^MmM|N-N:NENNNTNVNV", "O_O_O_O_O_O^O^O]O[OZOYOYOYOYOYOYOYOYOYOYOYOYOYOYOYOYOYOYOYOYOYOYOYOYOYOZOZOZOZO[O[O[O]O]O]O^O^O^O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "N#N+N2N;NNN@N1NMN5N6NRNnN~NlNhNsNwN{N}N~N}NzNxNvNvNxN{N|O#N{NqN`NIN/MiMMM5L{N3P$PUPIP/OsO_O3O!NoNaNQNDN6N(MwMhMZMDM>M;M:M<M?MBMCMBMC", "NUN`O4OuPlQpS1T!TaU5UCULUIW?WZWYWgWlWoWqWpWoWmWlWlWmWoWrWqWtWvW{X&X-X4X0X.WoXFVbU2SWR2PwOqO/N.MDLxLoLpLmLiLgLgLhLlLoLsLxL}M$M(M*M,M*", "O_O]OVONODO8O-O!NvNoNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNlNkNlNoNuN|O)O7OKO^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "PtPoPlPhP^PmP|PlQ#Q&PoPZPNP]P_PVPTPPPOPNPOPPPRPSPSPRPPPOPMPPPXPePvQ,QGQ^QqR'Q/OkOEONO`OoOzP:PEPQP]PhPrP|Q*Q4Q=QEQQQSQSQQQNQJQGQEQEQD", "Q`QKP[OQN*LNJYI5H'G1F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{HDJ@L<N.OsQCRESKT0TUT_T^TaTcT_TVTKT.SzSiSVSFS8S,S%R~S#", "O_O`OdOiOoOvO}P&P+P0P2P2P2P2P2P2P3P2P2P2P2P2P2P2P2P1P2P2P3P2P2P2P2P2P2P2P0P,P(P!OvOkO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "YqZG[#[_]9]b]v]t]e]>[g[G[G[l]-]3]5]6]7]4](]%]*]:]8]3]0]([h[I[M[P[1ZqZR[:[e]1[hZUZ1YkZeZk[)[3[^]9^+]x]s]k]f]c]c]e]h]f[t[?ZuZUZ?Z&YZZZ", "TMT-SPRmR>R2RMS'SdT0T8T4T1T&S}S|SzSySxSxSzS{SzSyS{S}T$T%S{SwStSxT*T6T1T<T=T?T9T>T@T@T4T@TJTRTfTiTcT_TcTiTjTiTgTdTeTjTdT_T[T[TZTST@TN", "OOOiP?PyQEQKQ+PLOhO<O3O7O9O@OGOMOROTOVOUOSOROROSOPOLOFOEONOVO[OYOJO>OCO9O8O6OBO@OBOFOUOLOFO@O1O2O=ODOCO@OBOFOJOOOROQOSOVOXOWOWO^OpOb" }, RE = { "PwPwPwPwPwPwPwPwPwPwPwQ!Q+Q!PwPwPwPwPwP}Q/Q3Q.PwPwPwPwPwPwPwPwQ(QnRXSIR^QkPwP{QTQ7PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQjR=R[RlRpRzSKRe", 0, 0 }, RW = { "QTP_O;MHK>HLAw</::9=9#9P9G8m8+7(6$5;4P434j5+5;5+6,6}7c7~8<959`8L80737W7/8B9C9<;|;];B6j7m9b8^7I5u3p2[1T0z0Y0@0'/f.y.Q.s.m.U.7-x-U,r+=", "NLN,MQLEJXHUGIH5IDInIqI-I8J$IPH7GVG;G+G%G*G0G4G5GGG`H)H,G?FSF?F=FvGJHzH;HNHiHNJKJpK7HoH@H/HaHeHfHhI.I`J'J3J;JEJPJqK+J|K-KHKpLBLiLjMl", "PRP<OxODN0K?D3=j;S:p:|;Z;Z;2:O9B877K6_6@6y7:7J7:8=939x:5:J;>;i:U:;9C9y9I:V;R;K=W=9<}92:';m:s9i8?6:5&3x382m2L2+1_0Q/p0E08/i/(.:-C,R*=" }, LS = { "U_UtV7V[W&WQX$XUY)YWZ'ZGZOZUZBZUZKZDZ?Z>Z?ZAZDZFZFZDZDZQY@Y(Y-Y>YfZ2ZVZMZuZl[0ZeX=YXXPW}WnX%X`YcZd[&Z~ZoZPZ@Z:Z:ZEZNZHZJZa[Z[z[f[J[>", "NXO!O5ONOjO|O|OhOIO,N|O2OVO[OlOlOmOpOsOwOzO}P#P$P&P'P#P4P{Q*Q2Q5Q5Q-P;P3P)P3P:NROhP+Q%Q&Q'P-OkO/NCMuMlMxN4NANDNAN/N%M|MtMgMQMUM`MeMg", "MrMOMJM@M3M/M=M]N*NRNjNbNGNKNCNLNSNWN[N`NbNeNiNlNpNtN|NpN-N$M|M|M~N*NzO&O1O(N~PcOMO,N1N/N,O&ODO~PhQ6Q>Q2PwPkPiPnQ'Q5Q?QKQ]QwQyQzR#R." }, LE = { "T_V+W*WiX<XUXUX?WwWHVrVCW*W5WCVzV{V|V{VyVxVuVqVmVmVnViVwXkY&Y(Y'XzXSW0W>VnW&V7T2Z.XAY?Y.Y$Y5XsWHU>SwSGSMT'TFTRTPT0SrShSLRrQMPwPwPwPw", 0, 0 }, LW = { "NyNvO>P[YN`faubRc-cue7gyisjwlJldlGl4l+l.l7l@lFlGl@l2kolTk~kdkul*lSm1lbl&l'kKk^c_`6eElrkwjyh#gEg6gXhCi;jGkJl%lClVlym3mWm~n5l|lHm`o}qq", "PPRAT]V}XIVLS{QIN{LWJEHoHVHXIII]IeIlIqIuIyI{I|I}J!J#IvJ8K~K}L4L;L4L4K+K4JbJcI%L'L'HhK?L(L>JyJdJVJVJPJ5IlIcIhIpIwJ'J(J*I~IaI,H^H3H2H`", "OYO2NZM9DG><=E=3=@=l>wAWC^DlFPFpFNF7F-F1F<FGFOFPFHF6EjFdF$EREqF8G'H4G&F*F)E8EW<y;$?'GAEuD$@o@>@5@WAIBVD$E=F$FJFcG3GOG~HLH[G*FIGhJ1L-" }, RH = { "UWU[UfUwV1VOVrVJUJT}W3X@Y#Y?Y<Y>Y?Y@YBYCYDYEYFYGYGYHYHYIYIYJYIY?XZWcWSXQY:YMYYYpYoYiYQY0XgXBX%WqWeWTWCW2V}VhVSV=UeUGU*TjTOT7T%SuSqSq", 0, "PzQ.Q]RHSGTUUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUITESOR]QpPvO|O1NUN0MnMJM)LgLML?L=LHLYM!M3MCMQM]MgMnMrMsMs" }, RK = { "MAMAMAMAMAMAMAMAMALHH,EGCLBMBDBAB?B=B;B9B7B5B4B3B1B0B/B/B.B.B,AzA_BhDfG)I=JYI{H{HKH#GjGdGbGZGEG!F^FFF8F0F0F:FJFaG>G`H&HIHlI.IHIYI`I`", 0, 0 }, RA = { "I&I(I'HnH7G7FTGIIGL0NpPtRPSIS`SaScSdSfSgShSiSjSkSlSlSmSmSnSnSpT(THSbQgNpL=K(KtLeM7MdN/NSNwO@OoPCPoQ5QOQcQpQwQzQyQtQoQhQ`QWQNQGQAQ?Q?", 0, "NvNmNTN2MlMQMMM0LJL/MhN^O4OIOGOHOJOKOLOLOMONOOOOOPOQOQOQOROROQOINsN0N$NhO>OHOQO^OYOUOPOQOZOiOxP(P6PGPXPiPwQ$Q)Q+Q-Q-Q,Q+Q)Q(Q&Q&Q%Q%" }, LH = { "P=PsQDQzRhStU=VYW.W=WEWIWNWPWQWSWTWVWWWXWYWZW[W[W]W^W^W_W_W_W]WHW&V^V8UfTHRVPQNYLnK4JiJCJ!IbItJOKNMiR-UAVxW5V~VhV4UtUUU7TvTZTBT1T+T+", 0, "O{OmO;NDM1KoJZI}J~MFP/Q{R_R_R^R^R^R]R]R]R]R]R[R[R[R[R[R[R[R[RTQiP@NEKtItItJ_KeLZM;MbN&NKNnNYN-MJLeKuJOItJFKVKgL!LULnM&M9MIMVMaMfMhMh" }, LK = { "J>H~GxG#F9EYD|D9CIBTB0B/B0B,B)B'B$B!A|AzAxAwAuAtArAqApAoAoAnAmAjAiArB7ByC~ECG!HvK.MAMAMAMAMAMAMAMAL#HeGGG&F{G4GQHAHoIBIuJJJ{KGKeKpKp", 0, 0 }, LA = { "TDTsUAU]UNTbSTS'SzU9UkUbUUUWUXUZU[U]U^U_U`UaUbUcUdUdUeUeUfUfUiV)VQVdV3U+U8VPWqX3WjVfUrTrSmS$S*SqTtU`SFQ&PKPaP]PUP>P.OxOdONO:O(NxNtNt", 0, "OBOPP#PrQsR`RiR2QUPfOfO'NpNpNqNrNsNsNtNtNuNuNvNvNwNwNwNwNwNxNyO-O[PQQnS!SxTAScR`QcP}P[P;P!P*PEPxQcS$T=R{Q[Q(Q-Q/Q1Q1Q0Q.Q-Q+Q*Q)Q)Q)" }, RT = { "O<O1O+O*O-O1O4O5O4N~NIMPMsO.NwMbM&LhLTLPLaLlLqLmM.MOM}N%M>LXLJLSMHN3OwOFOZOnNUN:NwOVNFNWNqOgOrOlOROLOBO7O1O4O=OGOUOXPRP{Q1Q4Q,Q*QFP'", 0, 0 }, LT = { "IZHIH+H(H.H?HUHkHxH~H{HPGpH-GYGKGXG`GcGcG`G]GYGXGWGZGjG5E|F0E|E{F'F-G6GDGbGhHNJ~J~I1FOFRG*J(JSJzK8KNKYKGK$JtJvK$KOKoL+LRM6NnOkO~P)O{", 0, 0 } },
			roll = "O(N{NqNgN^NTNMNFN?N:N6N3N1N0N0N0N0N0N0N0N0N0N0N0N0N0N0N0N0N0N0N0N0N0N0N0N0N0N0N0M=LsKlKdLOLOLOLQLUL]LfLqL~M0M@MRM{N4NJNbNyO3OKOdO{P5", drop = "RNR`S3S{TvUzW#X$XuYUYxZ#Z'Z,Z0Z4Z7Z:Z=Z@ZCZEZGZIZKZMZNZOZPZQZQZRZRZRZNZCZ2YzYbYFY+XlXCWmW6VcV?V2V2V2V2V2V-U|UgUKTeT@SySUS5RwRbRSRNRN", ahead = "O_O[OTOHO:O)NuNdNRNDN8N1N.N.N.N.N.N.N.N.N.N.N.N.N.N.N.N.N.N.N/N6NDNWNoO,OGObOzP2PCPRPcPsQ'Q6QFQTQbQnQyR$R+R/R0R0R0R0R0R0R0R0R0R0R0R0", side = "O_OWOEO)NcN:MmMBLwLSL7L%K{K{K{K{K{K{K{K{K{K{K{K{K{K{K{K{K{K{K{L$L.L<LMLaLuM,M?MPM`MpN#N4NENWNiNyO+O9OFOPOWO]O_O_O_O_O_O_O_O_O_O_O_O_", yaw = 0, } },
		{ id = "GreataxeWaistChop", type = "slash", f = { 40, 5, 14 }, pause = 27, zone = "mid", lunge = 0.55, gap = 3, fastest = 1.639,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,15,19,21,23,24,25,26,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,56,58,59},
			pose = { R = { "O_O^O]OZOWOUOROOOMOLOKOKOKOKOKOKOKOKOKOKOKOKOKOKOKOKOKOKOJOHODO@O<O8O6O6O7O:O<O?O@O@O@O@O@O@O@O@O@O@O@", "NVNPN?N&MdMBL}L^LBL0L'L)L*L*L*L*L*L*L*L*L*L*L*L*L*L)L(L%L0LRM(MgNMO5OsPLQ-QoRLRvS'S$S!R}R{RyRxRwRwRwRw", "O_O_O_O_O_O_O`O`O`OaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaO`O`O`O`O`O_O_O_O_O_O_O_O_O_" }, W = { "MCM=M*LvLbLNL>LLLXLbL|M3MFMVMkM{N!N'N)N+N.N4N6N8N6N<NGN^NsO*N{NlN]NwO<N|MdMAMAM*L{LuLqLnLmLoLpLqLrLsLv", "M*L}LgLCKtK@JdJ*IUI6HvHqHoHoHrHvHpHoHuI!I0IJIRIUIIIUIUIWIZI=IEIaI|JXL8MuP&P[QDR.RpS;SOSLSCS>S<S;S<S=S@", "O_O]OWOPOGO=O3O*N~NyNuNuNuNuNuNuNuNuNuNuNuNuNuNuNuNuNuNuNuNvNyN~O'O0O<OMO^O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "QDQJQXQhQyR,R:R2R*R%QoQ`QPQEQ6Q*Q'Q#Q!P}P{PwPuPtPuPqPiPWPHP;PFPTPdPQP:POQIQbQ`QoQwQ|R!R%R%R$R!R!R!Q~Q|", "S#S3SYT8U&U{VxWsXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBX3W;V>U%RsPlN2L|KaJSIeI@I-I0I8I=I?I?I?I>I;", "O_O`OcOgOmOsOyO~P'P*P,P,P,P,P,P,P,P,P,P,P,P,P,P,P,P,P,P,P,P,P*P'P#O{OsOiO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "ZZZ]YfZM[F[z[y[o[_[:[!Z}Z~[![$[!Z{Z{Z}[%[*[0[.[)[.ZuZiZ_Zh[![dZ6ZZYdYLY'YZY]YfZ&Z~].]d]h]l]o]q]q]n]m]o", "TNTJT*TLTqU(U)U#TvTfTlThTfTdTaT[TZTYTZT[T]T_T`TaTdT^TZTYTTTRT:SrSqSRSJS@SKS^SHS4SESuT>TSTdTkToTqTrTrTq", "ObOeP(ObO=O)O'O-O6OEO>OAOBOCOEOGOHOGOGOFOFODOCOBO@OGOJOLOROUOpP6P4PPPWP`PTPBPWPlP[P/OgOPO@O9O6O6O7O8O9" }, RE = { "ReRhS`RlR&QnQmQNQ'PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwSKT$RMQ~QQR-R-RORrRQQMPwPwPwPwPwPwPwPwPw", 0, 0 }, RW = { "RIR&ReT0UGVWXt]ia:cAc[cYcYc`cvdEdNdDd8d)ctcTcKcMc%c|d<dJc}cAcTbpa$b-fAp%rPrrrTr5qtr.r2r.r0r7rArJrWrVrM", "MlMsLPL]LJKBIqI.IPJVJlJ_JMJAJ8JFJPJMJDJ3IzI@I(HnHIH?H)GfGZGRG:INI(HqF~G`K=JbJYJRKOL~N$NVO)OGOWOcOrOtOp", "*=*%+U,w.e0x4$8);?<}=0=1=3=:=M=m=r=k=d=Z=P===9==<x=l>,>9=j=.=C<I:{;{@NJLMaMcMDM!M-N%N_N|O<OPOZOaOiOjOi" }, LS = { "[>[9['ZXYwYLYWZ;[A]/]>])[t[h[`[a[a[_[Z[Q[?ZSZ(YSY-X>WPVMU|UgUFU5UwW'UlTVW-VfVcY'YCYXYTYOYNYPYRYRYOYMYM", "MgMpN(NNO5P1Q+QkR7Q}R>R=R=R=R=R6R:RJRYRnS&SGSXSgS>SwT/TFTDTjThTgT{VMVNVDUNTkR4PfP&OcOHO3N{NiNWNHN(McMO", "R.R2R,QrQ?PTOmO?O'OPOAOOO^OlP,PoQ/QAQCQBQ@QFQJQRR5QqQuQxR:R/RYS$S8QrR,RNRTRWTiU`UlU[UGU0TwTbTKT7SoSRSH" }, LE = { "PwPyQERMTDVWX<Y(Y1WpX7W~WjWUW,V9U}U~V1VMVtWuXQX~XpX}Y2YbYZYSYGYGY2YuYSY3VsW)PwPwPwPwPwPwPwPwPwPwPwPwPw", 0, 0 }, LW = { "IeJ<J0ISH=FdE6D2CSDADpDVD9C|COBjB]BeBfBZB=A8@m@R>{@i@z@y@uADA1A(AcF8FtE:AtGrN/LVM)McNUO?OnP(P0P6PCPPPR", "H`HxI.IFIcI{J#IeI,HOH=HIHWHbHnHtHsHsHuHzI'I^J'JXJ}KuLZMUN-N9N?N3MMLhO=QDXJWVR^PsQQQOQTQJQ7Q#PpPfP^P`Pe", "L-LdL^L,J|IAG^FEEXFNG$FgFFF*EUDgDXDbDcDUD3BrB8Ac?uA6@q?j>w?5>s>~@{IZO8Tt[CU6OEOqOlOZOBO/O(O)O.O1O2O/O," }, RH = { "SqTVU&UBU]V#VNVxW5WSW^W[W]W`WdWlWnWqWrWsWtWuWvWvWuWkYRZgZhYxX;WRW.W'WWWdWYW4VPU]TtTASnS=RnRER'QoQhQhQh", 0, "MsMtNGOPQ'RYS`T&SQRJQ<PHP+P+P,P.P.P/P/P/P/P0P0P0P4PfS?RePtOgO7O&O(OtPgQWRRSKT+TETJTJTITGTBT>T:T7T6T6T6" }, RK = { "I`H@G-F4EeE`EmEkEDDVD-C{CvCrCmCcC_C[CYCXCWCUCUCTCSCQC6D#EkHDKvMAMALUJlIiH}HOH<H@HQHeHyI4IMIgI}J.J4J4J4", 0, 0 }, RA = { "Q?QdRFS%S3RbQ{Q[R'RkS;SQSXSXSZS]S^S_S_S_S`S`S`S`SaSkQyOrMzL<JXILJ,KiL}MpNZO<OuPNPzQ;QXQuR2RIRZRfRjRjRj", 0, "Q%PuPLOfNnN)MmMvN5N`O$O<OEOEOEOEOEOEOEOEOEOEOEOEODO5OOP(OgOROZOgOmOPO:O&NgN=McM(L[L@L(KqKcKXKRKOKNKNKN" }, LH = { "T+T0T9T:S|SSSWS@TAU$UZV2VYVnVnVqVsVtVtVuVuVvVvVvVvVkVUUfTyTCSrS@RhR5QkQ@PsPFOtPaR8T0U|W*WHW3VjV_VbVbVb", 0, "MhMZM5LZKwK0J<ItItItItItItItItItItItItItItItItItItItItK5L{NZOsP[PxPzPpPfPRP:O~O!N*M@M(MQN:N}O[P9P;P;P;" }, LK = { "KpKlKjKzLYMAMAM<K6IAGbF@E8D_D]DSDODLDKDJDIDGDFDFDDD5CzCdC]ClD4DkELF,F_G1GaH6HnG{FuF-F$FiH.IjK(K*J}J}J}", 0, 0 }, LA = { "NtNqNdNGMtM(LFLbMbN{P2Q2R'RZRhRoRrRtRuRvRvRxRxRyR{S4SZU!V?V}W0W-W'W!VxVtVnVeVXVOUqTORdQ!OJN/MBMPMWMWMW", 0, "Q)Q2QKQrRLS3SkT4SVS*RaR9QyQjQjQgQfQeQeQeQdQdQdQdQdQlQ|Q~Q@P=OBNdNHNFNQN]NsO1OLPLQ;QYQ8PaP?P)OoOSOROROR" }, RT = { "P'P3QmQ?PiPCP%OXO:OCO<O8O3O/O-O1O2O3O2O2O1O/O3O9O2O7O/N{N}NtN5OXN}O3OEP(PHQhR[S.RsR3QxQ|QyQrQlQfQcQmQt", 0, 0 }, LT = { "O{OkO+MzLBJdIDHJGiF~FvFxF}G$G&FsFjFkFxG3GRH5HIHRI[HSHHH#GyGWH+HJHhF3FvGVCkEIL,NfN?NWN_NfNlNqNtNuNsNoNo", 0, 0 } },
			roll = "P5PKPaPvQ,Q>QOQ_QlQwR#R)R.R/R/R/R/R/R/R/R/R/R/R/R/R/R/R/R/R/R/R/R/R/T#UhToTFUFUFUFUCU<U/T{TgTNT3SSRlRH", drop = "RNRZR}SRT3TxUaVFW#WOWiWpWtWxX#X/X4X8X:X;X=X?X@XAXAXBXBXBX;X(WiWHW%V`VBV,UtU_UJU9U.U*U*U*U*U*U*U*U*U*U*", ahead = "O_O[OTOHO:O)NuNdNRNDN8N1N.N.N.N.N.N.N.N.N.N.N.N.N/N7NHN`N{O<O[OzP9PPPbPqQ$Q4QCQRQaQnQ{R(R2R9R?RCRDRDRD", side = "O_OdOrP+PEPeQ(QHQhR%R;RIRNRNRNRNRNRNRNRNRNRNRNRNRNRJRBR7R*QyQjQYQJQ=Q2Q&PwPjP[PNPAP4P)O{OrOjOdO`O_O_O_", yaw = 0, } },
		{ id = "GreataxeSplittingBlow", type = "slash", f = { 22, 6, 54 }, pause = 8, zone = "mid", lunge = 1, gap = 2.87, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82},
			pose = { R = { "O@OBOFOMOVOaOlOxP'P2P<PEPLPPPRPRPRPOPBP+OlONO2NxNkNcN[NUNPNMNLNLNLNLNLNLNLNLNLNLNLNLNLNLNMNPNSNXN^NdNiNrNtNuNuNuNuNuNuNuNuNuNuNuNuNuNuNuNvNyN~O(O/O7O?OGONOUOZO^O_O_", "RwRrReRPR6QuQSQ1PlPIP+OnOXOKOFOEOEODOGOMOSOZOaOfOhOgOgOgOfOfOfOfOeOeOeOeOdOdOdOdOcOcOcOcObO_OZOUOPOJOEO<O9O8O8O8O8O7O7O7O7O7O7O7O7O7O6O6O5O2O.O)O!NyNrNkNeN_NZNWNVNV", "O_O_O_O_O_O_O_O_O^O^O^O]O]O]O]O]O]O]O^O^O_O_O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "LvM#M:MYM~NGNlO5O]P%P7PDPLPSPVPWPYP[P]PNP4PaORN_MpL1KdL6LeM+M[MgM|N-N(N7N9N7N3N.N)N!MvMhMVMCM.LvLbLQLFL9L6L2L.L)L$K|KxKuKuKwKzK|K~L!L!L!L$L)L2L<LHLVLiL{M.M=MHMPMTMT", "S@S=S1R{RdRKR4QsQFPwP;OgO@O+O%O&O!NrN[NAN%NVM)M'MgN5NJN:M_M7L{LwLnLjLsLmLkLiLiLjLmLrLxL~M&M&M!LwLnL^L]LQLOLQLTLVLXLYLXLXLaLiLoLuLzL}M#M%M&M%L~L{LvLhLWLIL;L/L$KyKsKq", "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O^O[OYOUOQOMOIOCOAO@O@O@O@O@O@O@O@O@O@O@O@O@O@O@O@OBODOFOIOLOOOROUOXOZO]O_O_" }, N = { "Q|QrQ^QAP|PVP3OkODN}NhNVNKNBN?N>N=N=NGNcO/O#P,PzQaR~SES'ReRLR)Q}QnQcQgQ[QYQZQ_QbQgQkQrQ}R,R8RERQR]ReRiRmRmRoRsRvRzR~S$S&S&S$S!R~R|R{R{R|RyRsRhR[RMR<R)QsQaQPQDQ;Q8Q8", "I;IBIZJ#JQK)K_L?M-MvNmOWP1PQP[PZP_PjP{Q0QCPkR+R(QHP}PjPxQOQuR.R2R:R>R6R;R=R>R?R>R;R7R1R+R'R*R1R<RJR_ReRvRzRzRwRuRtRrRsRsRlRdR_RYRTRQRNRLRLRPRWRaRkR~S6SIS[SmSzT(T.T0", "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_OaObOdOgOiOlOoOqOqOqOqOqOqOqOqOqOqOqOqOqOqOqOqOqOpOoOmOlOjOhOfOdOcOaO`O_O_" }, RS = { "]o]m[d[/ZzZyZrZHYy[=[B[c]']f]O]N]K]J]X^%^R^A^<^'[~[(ZEZ>Y{ZQ[0[F[][c]3[Z[N[I[J[M[S[P[/Z|ZwZ{[/[N[|^)]_].]([q[`[^[d[n]*]B].[l[O[6[#ZsZkZiZnZ}[9[U[s[c[B[3[D[P[J[B[O[^", "TqTqTHT2T1T9T;T:T?T@TFT@T9SvT*T'T&T'T*T2T6T:TOTQT#SMSHSDSMSdSnSfS_S`SgSbSaS_S]S]S_S^SDS3S5SISjT1TUTlTyTsTpTiT`TYTUTRTMTITFTDT>T9T3T.T)T#S|SzS|T#T'T&T%T(T-T0T3T6T8T:", "O9O:O[OnOkOaOZOYOQOMODOEOHObOTOWOXOWOSOIOBOKO4O3O_P2P6P9P0OvOmOtO{OzOrO{P!P(P.P3P7P=P[PrPxPkPSP7OyOqO[OTOQOROTOSOQOOONONOJOFOEOEODODODODOCO?O8O/O%N}NxNoNeN[NQNGN<N3" }, RE = { "PwPwR8RtRrRPR:RKRFPwQ1PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQGPwPwPwPwPwPwPwPwPwPwPwQ,R%RnS:S;R~ROQpPwQ*QcQsR;RaRpRsRpRbRURlS!S7SNSfSzT-T<T>T*SaS&RLRJROR3QRQ%PwPwPwPw", 0, 0 }, RW = { "JAJDJTJ{KWL-LKLZLyLnM/N;N9M0M$LeLPL@L0KyKrKxL@LZIZFPGhH2HkHoISJ9J}KRKULHLbLmLsL|M'M&LbL;KxKcKSKJK@K!JpJIJ6J#IlI]IRIMIIIFIJIXIbI_ITIEI3H}HpHoHzIAIvJuLFN@P5QJQ^Q:P&O&", "OpOrNfN3N#N%N)N/N-O_QKR=QGOeP)P%P!OwOjOVOFOwOfOfNxN^MjMsMNMhN6M~MjMPLMLOL6KzKcKPKFK3JCI}J0JmKhLzN?PJP<P5P7P#OiOaO_O`OmOyO`OHO9O.O%N}NzNuNtNtNyO%O7O4OLPSQrR=Q|QRQ]Q`", "OiOjO2O#O-O;ODOIOPO_OjOCOLO_ObOdOeOdObO]OWOeO`O`NiMWM<M`MaMwNYNdNpNyN^O*O4O7O9O<OAO?O!N^NEN@NKNfO0P!OzO{O~OtOfOaO_O`OjOtO`ONODO;O4O-O'N}NxNxO!O0OCOKOQO:NLMoM|NINpO2" }, LS = { "YMYMYIYBY7Y#X^WpW'V|WTX@Y/Z$YhYeYbYeYzZJZxZNZ8Z,XRXhX~XDYNY>YeYQYPYMZ'Y`Y^Y`YdYiYmYpYrYsYrYoYlYhYaY^YFY6Y5Y6Y9Y<YAYHYVYeYcYVYIY<Y.XuXpXtXsXsXvXyY(Y-Y8YSYrZ!Z/Y}YjY]", "MOM>M3M/M2M6M9M=MEMEM<M3LvLDLYLSLMLFL=L/KzL-KsKrKdK]KUKZKiKcK^KWKVKTKQKVKVKUKTKSKSKSKQKOKMKLKKKKKLKHKOKNKLKHKEKCKDKFKJKOKRKTKUKUKSKRKPKNKNKRKXKmL%L0LKL}M:MHM^McMaM_", "SHS=S.RuRZR>R%QhQJQ8Q3Q/Q<QbQ@Q;Q6Q2Q2Q7Q@Q'Q6Q0Q6Q6Q7Q,PwPxPyP{PxPwPwPoPmPlPlPjPiPhPiPkPmPnPoPpPpPuPoPtPyQ!Q(Q-Q0Q2Q2Q3Q5Q8Q=QDQMQVQaQlQuQ{R#QxQoQpQcQ?Q4Q5Q/Q:QMQa" }, LE = { "PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPxQ'Q$PwPwPwPwP{PwPwPwPwPwPwPwPwPwPw", 0, 0 }, LW = { "PRPWP]PTP6OlONONOdP3PfPqOkMuN*N(N(N$MrMTM<M~NCO!P%O)M[N>MNNGNBNdNmNsNANcNeNcN^NUNNNINHNJNONZNkO!O;ONOmP!O}OyOuOrOnOgOWOHOEOIOOOWOaOiOpOtOsOmOdORO>O.O#OeQpR.PyPfPfPh", "PeP]P=OtO[O^O{PQQPQfP,N<M@M'M9MKMUMSMJMCM9MRMlMvRkTDUtV4ShSZRoQlQ-PROdO]ONOFO=O2O&NzNuNwO$O3OEOXOnO~P?P]PbPgPlPpPrPrPoPjPaPPPBP>PDP`PjPnP~Q/Q9QDQ2PTO#LgKNJsJ)JBJ{KP", "O,O/O>OSO`O_OUODN~NmOPPHPMOkOqOoOoOmOiO_OTOlOuP'NHNfOYO!OcO/O:O:OCOMO^O_ObOcOeOfOgOhOiOiOhOfOdO`OZOTOGO9O7O6O5O4O4O6O:O>OBOFOJOJOFO<O7O4O/O+O*O+O6OIOmP`RXS/RFR.QxQg" }, RH = { "QhR@RPRAQyQEPiP.OSO/O3P<PSP>P5OIPcRJSkT&UAV(V4VGWOX:X}Y]Z2ZZZtZ|Z|Z{Z{Z{Z{ZzZzZzZyZyZyZyZqZ^Z?YwYKXyXIWKW+VzVyVxX)XxYIYKXsWfV:TrSpSDSDSDSBS;S1S!RnRZRDR.QuQaQPQDQ@Q@", 0, "T6TRTGSxS2RCQ_Q/PqPfPcPiPjPhPkQ(QnR:R'QGPkP0OrO{P$P(P-P3P8P>PBPFPIPKPNPQPSPVPXP[P^P`PcPePePbP]PUPNPGP@P7P5P5P6P7P?PMPeQ+QTQsQsQ`QJQ>Q?Q@QAQ?Q<Q8Q4Q0Q,Q)Q&Q$Q!P~P~P~" }, RK = { "J4I9HZH7H3HSI8J:KRLfM)K@K(KZKWLUK1JHK!MAMAMAMAMAKzJ~J2IPH{HUH?H7H8H9H:H;H<H=H>H?H@HAHAHBHJH]HzIBIqJHK&L@LoM'M)M+K*I*G8EcD^D4DBDwEXF*F*F*F/F=FQFmG0GTG|HFHnI4IRIgInIn", 0, 0 }, RA = { "RjR_RzSTT/TMTJT)SIRVQvQFPyPcP`QAQIP.NCL&I}I<JZKnLFL_LoLxL|L}L|L{LzLzLyLxLxLwLwLvLuLuLtLsLrLqLmLhL`LSLDK|KkKcKcKbL@MANZP*QbS8TWUTV'V1V1V0V,V!UqU^UHU0TuT[TDT/SzSoSkSk", 0, "KNKDKQKrLGM'M_N,NFNRNWNVNYN^NZN>M_MTN!NJN~OEOSONOOOQOTOWOZO_ObOcOcOcOcOcOcOcOcOcOdOdOdOdObO_OYOTOOOKOGOBOAO@O?O>OEOJOMOIO5NiN>N+N)N/N-N,N,N-N/N1N4N7N:N<N?NANBNCNDND" }, LH = { "VbVVV8U]U<U9U7U)TjTDSxSjSoT=T@S6R2Q)PyO6O;O8O>O]P*PCPXPiPtPyP{PzPzPzPzQ-QZRBS8T3U%U[UjUiUcUUUCU.TtT]TDS{SoSkSkSkSkSkSkSkSkSkSkSkT/TbUFV2VrW?WMWBV}VIV$UZU6TsTYTGTATA", 0, "P;P5P'OoOVO9NvNWN=N)MyMsMqMmMrN,N<NLNPNfNhNjNjNfNaN]NXNUNQNONONSNXN]NbNZNFN$MOLrL=L!L-L5LELbM%MEMcM{N2NNNWN[N_NaNdNfNhNjNlNnNpNrNiNYNFN2N$M~N&N/N9NDNINNNSNWNZN]N^N^" }, LK = { "J}K1KeLjMAMAMAMAMAMAMALeKlJFI_JQK0KjJjL}KyK7JVIdHkH-GNFvFIF&EmEeEeEdEdE;DcD'CMC#BgB`BgBfBkBzC5CSCvD>DcEDEWE_E_E^E^E^E^E]E]E]E]E[E%DUD3C|D#DADvE]FIG4GZH&HMHrI3IHIOIO", 0, 0 }, LA = { "MWMOM7LfL&K<J^JIJJJYJnK=KcKgL%M6NPOfPzR?SZT`UWVBV|WJWxXFXmY0YFYNYOYPYPY]Y]YNY+XNWiW8W,W1W6W8W7W0W%VsVcVEV<V9V9V:V:V;V;V;V<V<V<V=VAV.UeU,TDSYRvR@QwQdQZQQQFQ<Q2Q,Q*Q*", 0, "OROSOVO]OhOuP(P9PKP^PoPwPxPsPoPsPtPoPlPZPUPRPRPVP]P`PdPhPlPnPnPjPePaP[PcPvQ8Q_R%R7R5R(R#QxQhQUQAQ/P{PmPXPRPNPLPJPHPFPDPBP@P?P=P<PAPHPNPOPIP@P9P7P8P;P>P@PBPDPEPEPFPF" }, RT = { "QtQwS&S>R{R9QOP]OeNFNININhOYO*O+O-O5OMOzPMP%PVQ(QyRsS.RnS8RkR8RERRR_SfSLSaSvT,T8T;TFU%U@U6TjT/S@R<P<POPOPHP[PsP{P~P~PsPhP}Q.Q4Q8Q;Q;Q;Q<Q:Q3Q'PtPZP_PaP=OXO1O4OFOYOj", 0, 0 }, LT = { "NoNuO#O+O%NpNPM~M%LmN)O;OpP5PCPMP]PpP{PnPPPEO`ONO/NqNUM|P-OIOOOGO?O<OCO=O>O>O>O=O;O7O2O(N}N|N~O$O&N~O$O!O#N~NzNxNvNuNsNqNtO$O2O8O8O%O!O%NxNoNhNYN[NgO)OFO[O|P6P[PyQ*", 0, 0 } },
			roll = "RHR%Q^Q:PtPRP3OsOWO?O+NwNkNcN`N`N`N`N`N`N`N`N`O$N/NmP$PqOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOoOo", drop = "U*U!TjTIS|SJRrR:Q`Q*PUP+OhOROJOJOJORO~PlQnRzT+U1V%VgWOX7XwYMYpY}Y}Y}Y}Y}Y}Y}Y}Y}Y}Y}Y}Y}YuY^Y<XpXAWnW?VPV:V2V2V2V2V2V2V2V2V2V2V2V2V2V2V2V,UyUaUAT{TTT,ScS?R}ReRTRNRN", ahead = "O_O]OXOPOGO=O2O&NxNnNeN]NXNVN^NsO6O_P-PZQ'QJQcQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQoQo", side = "O_O`OdOjOqOyP%P/P8P@PGPMPQPRPQPOPLPGPCP>P9P4P1P.P-P+P*P)P'P&P$P#P!O~O|O{OzOyOxOwOvOtOsOrOqOpOpOoOnOmOlOjOjOiOhOgOgOfOfOeOdOdOcOcOcObObOaOaOaO`O`O`O`O_O_O_O_O_O_O_O_", yaw = 0, } },
	},
	heavy = { id = "GreataxeHeavyFellingCut", type = "slash", f = { 39, 6, 40 }, pause = 21, zone = "mid", lunge = 1.19, gap = 3, fastest = 1.333,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,25,26,27,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,60,62,63,64,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83,84,85},
			pose = { R = { "O_O_OaObOeOgOjOmOpOsOuOwOxOyOyOyOyOyOyOyOyOyOyOyOyOyOyOyOyOyOyOyOyOyOtOiOXOGO7O,O$NyNrNlNiNiNiNjNjNkNkNkNkNkNkNkNlNoNtNxN{N~O%O)O-O2O6O:O>OCOGOKONOROUOWOZO[O^O_O_O_", "NVN]NnO*OKOrP?PlQ;QfR0RRRmS!S*S'S&S&S&S&S&S&S&S&S&S&S&S&S&S'S)S-S2S7R~RGQYPcOmO'NAMTLjL/KiKeKjKoKsKvKyKzK{K{K{K|K~L+L:LCLNLXLeLqL~M-M:MGMTMaMmMyN&N1N:NBNINNNRNUNVNV", "O_O_O_O_O_O_O`O`OaOaObOcOdOeOeOeOfOfOfOfOfOfOfOfOfOfOfOfOfOeOeOeOeOeOcOaO^O[OZOYOYOYOYOYOYOZO[O]O^O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "N:N%MvM{N/NrNrO[Q$R<QUQGQPQWQXQTQOQIQ@Q4Q$P~Q'Q%P{PzP~Q3Q=QGQPQYQdQoQyR!Q~QwQsP;NOO!MNLbLHKtKUK@K6K,J{JmJ`JUJMJIJKJZJzK3KLKjL/LTL|MFMbMiMdM^MZMWMUMUMYM]McMkMrMyM}N#", "M!M&M;MZN+NQNmPcSRV-WXXcYmZV[%[;[K[X[b[j[q[|[|]!]']*].]4]6]8]9];]=]?]A]7]![VYzWsSxR`PsO1N#LVKaK1K3K-K!JqJcJTJGJ?J;JBJRJZJcJhJkJnJpJpJpJrJvJyJ~K(K3KAKRKkKzL,L9LDLKLO", "O_O^OYOSOKOBO8O.O$NwNmNfN^NYNVNVNVNVNVNVNVNVNVNVNVNVNVNVNVNVNVNVNVNVNVNXN]NcNsO1OYOnP#P3P@PJPPPRPRPRPRPRPRPRPRPRPQPNPIPFPCP@P<P8P4P0P,P(P$O}OyOuOqOnOkOhOeOcOaO`O_O_" }, N = { "PcPrPzPvPgP3P1OVNOMQN%N-N&M|M{M~N%N*N0N:NENGNCNDNJNKNHN9N2N+N$MzMrMkMhMmMzN0N?OYP~P`QrRPRfS.SESUS]SdSoSyT&T.T3T6T4T&ShSUS@S'RhRHR(QdQLQCQDQEQEQDQCQ@Q;Q7Q0Q)Q!PzPvPt", "S*R}RVQ{Q+P:ONM4J'G0F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{H+LJNEPlS!TMUuVdW3W1W6WAWMWZWhWtW{W|WmWOW?W/V}VoVbVSVHV<V.U|UmU^ULU8T~TgTHT4S~SnSbSZSV", "O_O`ObOfOjOpOvO|P%P+P1P6P9P<P>P>P>P>P>P?P>P>P>P>P>P>P>P=P>P=P>P>P>P>P>P=P;P7P-OzObOUOJO@O9O3O/O.O.O.O.O.O.O.O.O.O/O0O3O5O7O9O;O=O@OCOEOGOJOLOOOQOSOUOWOYOZO]O^O^O_O_" }, RS = { "Z_Y8WkV7TaSAR-Q=PjPMPAP>PBPKPFPBPAP@P@PBPCP>PBPCPDPDPGPOPSPWP[PbPkPuQ!Q/Q-Q=Q#P[OyOmOdNqO6ONO_ObO_O]OUO[OZOZO[OTOOOROZO^O_O`O`OaO`O_O]O^OZO_O`OcOfOkOpOxP$P-P7PCPOP]", "ScS^SJS!R7Q+OUMMKBIBGUE}DYCAC'BiBRBBB<B?BJBJBQBYBuC*CBD$DHDpE>EpFIG*GdH1HlIZI)@)EUG6I0J,JNJvJlJ<JJJPJXJbJjJuK%K/K2K-K%J}JzJwJvJwJ|K*K2K4K5K.K;KJK]KrL4LKLaM#MQN2NyOi", "NJO>P?QVS3U2W1Y)[$]v_]a2bUcycqd#d5dCdFd<d'cyd2d:dFdNd]e'e9eKe_evf6fZgBhsi$j*m1wkr=pmo4ncn<mxmxn/mzmkmbmlmsmlm[mLmEmRmqn%n/n-n;nNn@mvmrmemVmfmun(n>n]nto<o~p[q1q_r0rf" }, RE = { "PwQiR`S`TfUnVnW]X2XFX>W{WJVnV`VpW$W4W0VhV/UkV/V1UzUwV$VSVkV|W'W*W$VyW9X:XBXo_~`5UmSCPwPwPwPwPwPwPwPwPwQ/Q@QAQ8Q.Q(Q/Q?QIQHQ>QGQTQAPwPwPwPwPwQCQFQBQ?Q5PwQVR(RHRVRXRU", 0, 0 }, RW = { "Q,P|PxQ%QER%S*TRV-WXXhY^Z?ZnZgZeZfZjZ{[C[w]S]9]C]l]x]r]<]![l[^[S[I[<[#ZV[1[+XXgheTeNene4dwdWd@c7d]dLd1c}cnc_cPcFcBcGcWc`cfciclcxd*d;dQdcdveEePelf.fJfTfkfGf&eSe%d^dB", "ObNtN'M4LAKRJsJMJGJ]K!KIKwLML-L-L6LCLLLOLSL]LWL[LfLiLcLGL>L9L3L*KwK`KXKkL8LDMPP(I/GWF@CpD0D1D(CEB~B;AfAYAQA>A&@n@f@}APAmB#B(B<BUBGArAaA;@j@K@E@(?l?W?&>X>{>y>k>R>8=~", "O]P,P[Q7R%S-TXVJXLZB[{^>_J`H_}_s_t_|`6`_a2afaNaXa}b)a~aFa*`r`b`P`;_|_]_:`:`9]Sb}ftg0gng?g#f]fBe7fOf4eqeaeSeDe5e+e'e.eAeLeSeVe]ekeve|f-f2f3fJfPfXfcfmfTfEfFf0ekeGe-dw" }, LS = { "X!WYXFYEZL[^^,`!b)d*eSfQg6ghh,h*h(h)h&h#gEf;ese}e{exezf%f&f$e~ewele_ecf+eLe>f*g&_>VQUqUkUqWVWmWTWwWxWfWZWWWWWZWYWRW;W*W%W#V|VpVgVgVkVmViVcW-VVVLVGV=V-VFW4WvXRX}Y@YU", "LuM6MXN0NdO,O8O&NXMiMFM9M8M>MJMUMVMVMUMPN%NzOFOOO[OcOmP,P8PAPHPJPHP@P1OsP0P(OUO1O:OfPSQ*QRPpQ@Q:Q@Q@QEQHQIQIQKQQQ]QrQmQ^QIQ6Q.Q.Q/Q6Q;Q5Q+Q,P|PsPaP@OVNOM_M3LtLbLWLQ", "PNPQPOP<P+P'P<PwQpRNSaTfU?ULUEU@U;U;U9U9TGRjQ~Q|Q{QyQqQSQGQ>Q8Q5Q5Q;QVR5Q=PCOiOMO7NmN-MSM*MqMHMSMRMWMVMWMYMZMZMVMKM4M6MAMQMaMdM_MWMIM<M;M>M/M4M.M/M@N#O*OvPAPYPiPoPr" }, LE = { "RARuRKR(QfQLQ;Q0Q*Q(Q'Q&Q$P}PwPwPwPwPwPwR:TnUrUgUpUzV*VMVdVxW+W9WGWQW:VHW3WAX9Y1Y>YKYlZU[?Y@YlY*Y1Y3Y7Y=YCYKYUY_YdYgYgYgYWY=Y=YNYOYFY=Y.XxXJXKX(WKVUToR^Q:PwPwPwPwPw", 0, 0 }, LW = { "N7N0NgOBP1QQTBYR^@`3aGbYd;g!j_j}jxjZj.iTi*i4iZi_i;i3iCj6jQjajjjkjejRiyhQgce__~[*dCkqkukskrl/lpn,nho'oHo_ojojo`oToLoCo=o:o=oIoLoFoUp'p_q,qYs-r~sltcu]vUw-w-vav&uPu)tl", "K[L9M]OCQ;SDU;UZSjQ1NTL8JGI1HxI!I%I'I-I<III@I5I6IDIKIPIYIdIpIzJ%J)J'IlICIIIQICK*N&OhOiOwP)PJQxSUT.TaU-UCUKUKUHUCU<U,T{TuTpTjT`TWTUT[T`TQT:U4SsS^SUS<R?PZNwMVLJKlKHK6", "x3x+wjw4vAttqvl]hng/fNfPgCiLlXl{ltlRk|k<jgjtkDkHj{jpk$k~l>lNlWlXlPl:kZj.i:g:bJ_G`B]jZCZ8Z.WVVyUxUKUCU1T~TuTvU!U,U2U5U6U6U1T~TvTxTgT9SaS2R]QcQGPmP8OfOHOQOmOxOoOTO;O(" }, RH = { "Q@QFQUQbQ[P}PCPEP:OiOJNhMzM@M0M+N4NQNANBNCNDNENFNGNHNINKNLN6M<L-KSJuJOJLJBJ8J/J(I{IpIdIXIMICI@I3I+I'I'I*IuLEQ(T2U1TbT+SkSLS.RlRMR/QnQOQ0PoPoPvQ(Q:QMQ]QgQgQ^QIQBQ@Q@", 0, "PxQ%QBQpRIR~SeTUU?UIUIUIUIUITCR~QUP3O]O]O]O]O]O^O^O^O^O^O^ONN~N?MRLgLELQLxMNN(NTO!ORP'POPcPXPGP;P5P6P=PPPpQER}TdU0TkT=T%SjSQS:S#RkRVRCR1Q~Q|QuQlQaQTQGQ:Q.Q$PzPxPxPx" }, RK = { "IkIjIlJ!J]L.MAMAMAMAMAMAMAMAMAMAK5JMJtJqJnJlJjJhJdJbJ`JYJVJnL$MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAKaFWD}DmE+EPEgF!F<FWFvG8GXG|HDHlHWHIH=H5H4H<HNHjI1I^IhIkIk", 0, 0 }, RA = { "SnShSSS,RKQSP)N<LQKfL9M4NEObQ^SWU0U[UPURUTUUUVUWUZU[U]UaUcUaUHTYSYRBQZQgQyR.R>RJRWRiRzS-S;SDSESGSGSHSHSHTqW`WkU#SzTBTpU)U=UMUZUdUiUjUhUbUYUZUTUIU9U%TkTRT;T&SsSoSnSn", 0, "NJN@N&MYM&LGKZJjI~IlIhIjIxJ.K,LBMWNwOLOKOKOLOKOKOKOKOKOKOKOZP'PXQ0QXQgQbQIQ&P[P:OxOSO1NsNfNjNrNxNzN{NxNpNWMlKsK;K]KWK]KdKnK{L-L=LNLaLrM&M7M;MDMPM^MmM|N,N8NANHNINJNJ" }, LH = { "TATJT_TpUWUzV!UTTXTxU0U3TyTFU0UPU[U_UbUdUfUhUiUkUmUoUpUtUvUxVRWHWLVdWBW|X$WcW6VlXHY@YmX!UWSTQlP)MgKuKRK<K2K/K,K+K-K8KMKWL%N9Q9SDU5VMVaVZV<V'UoUZUFU3T~TmT_TRTITCTATA", 0, "N]NjO4OrOTNjMmL|LEKsK]KbL*L{MMMkMvMuMuMuMtMtMtMtMsMsMsMrMrM`LtM(N]PNQtRWRWQtPjOhNNLJItItItItItItJQJuJzK!K&K)K-K/K0K/K)J~J{J[ItItItJ1KiL|MWMiMxN)N4N>NFNMNRNVNYN[N]N]" }, LK = { "IPIRI_J+I]IOIvK7MAMAMAMAMAMAK}K:K$J|JxJuJsJpJnJlJiJgJeJ_J[JNIuIlJqMAMAMAMAMAMAMAITG2EgE3EIF=G^IAKQMAMAMAMAMAMAMAMAMAMAMAMAK:HWFhEXE)E/EXF6FYF|GAGdH'HEHbH{I3IBIMIPIP", 0, 0 }, LA = { "Q)P|P]O~ONO'NGM?KdJ9IBIAJGL]MLMtN#N%N&N'N'N(N)N)N*N+N,N-N.N8MuLmKXH|F#CZC[E^HcK1MYO-P6Q~SWTcUVVIW4VpVPV<V4V3V3V1V,UvUVUiV*V?TdS_R}R[RxRpR_RNR>R.Q{QkQ]QNQBQ8Q0Q+Q)Q)", 0, "PGP<O|OQOeP+PVQ+QiQuQsQlQ`Q>PhPMPEPEPDPDPDPCPCPCPBPBPBPAPAPIPVP1OeO-NqN}O$O%O9OZOtOtOhQ-RqT'ThTySkR_RHR:R2R.R+R)R*R5RIRVRrT(U&T8S,R+Q?PnP]PYPVPTPRPOPMPKPJPIPHPGPGPG" }, RT = { "NqOnPzR@SsU>V2W#W]X'X?XMXQXEXMXCX5X)W~W|X(XJX7XAXiY$Y5YKYaY}Z=ZWZiZpZbYoZMY|Z#^s^f]i]2ZiZTZ:Z%YUY[Y=Y1Y6Y?Y4X{XoXkXyY=YRYaYbYtZ1Z,YhYrYkYcYfZ)Z/Z6Z@Z&YYZ&Z#YlYLY*Xh", 0, 0 }, LT = { "OaO,NdN:N*N#MeM%LEL8L,L$KwKdKOKWKcKnKxL(KoK;K&K/KHKRKTKEK>K;K:K<KCKQKeL!KdKZKtL+KSJ3JNI;HBH1F=DpDAD*CyCxD#D1D=DFDLDPDSDWD[DeDoDuDwDqDnE'EDDAE_EiEnF/GUJ$L8MhN{OdP3PL", 0, 0 } },
			roll = "VmW,WGWbW|X7XNXeXzY0YAYQY`YlYwZ!Z(Z+Z-Z-Z-Z-Z-Z-Z-Z-Z-Z-Z-Z-Z-Z,Z-Z-Z-Z-Z-Z-_8b&d&epgWgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgHgH", drop = "RNRPRTR]RfRqR~S.S<SISVScSnSwS}T$T(T+T-T/T1T3T4T6T9T:T<T?TBTETHTLTPTUTcTxU6UVUzV?VhWAX!X]Y.YGYJYJYJYJYJYJYJYJYJYHYAY'XZXBX'WgWGW'VcV@U{UXU6TrTQT2SrSVS>S(RrRcRWRPRNRN", ahead = "O_OZOPO@O,NqNUN8MwMXM;L}LeLPL@L6L2L2L2L2L2L2L2L2L2L2L2L2L2L;LWM'M_NAO(OlPNQ)QSQuR8RXRyS:SWSsT/TFTZTlTyU%U*U-U/U1U3U7U:U;U<U=U>U>U>U>U>U>U>U>U>U>U>U>U>U>U>U>U>U>U>U>", side = "O_OXOGO,NgN=MlM:LeL2K^K/JcJ@J%IqIkIkIkIkIkIkIkIkIkIkIkIkIkIoIzJ/JGJdK%KEKfL(LDL`L~MCMgN.NSNwO<O[OwP1PCPNPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPR", yaw = 0, } },
	skill = { id = "GreataxeCriticalUpFromTheMud", type = "slash", f = { 43, 7, 48 }, pause = 22, zone = "mid", lunge = 1.66, gap = 3, fastest = 1.417,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83,84,85,86,87,88,89,90,91,92,93,94,95,96,97,98},
			pose = { R = { "O_O^OXOROJO@O6O*N|NqNgN]NUNNNJNGNENENFNFNFNFNFNFNFNFNFNFNFNFNFNFNFNFNFNFNFNENCNCNFNMNWNcNmNtNtNoNgN^NTNNNLNLNLNLNLNLNLNLNLNLNLNLNLNLNLNMNONQNSNVNZN^NbNfNkNpNuNzO!O'O,O1O6O;O@OEOIOMOQOTOWOYO[O^O_O_O_", "NVNRNIN;N+MvMdMPM=M+LvLfLWLKLCL>L=LALELGLGLGLGLGLGLGLGLGLGLGLGLGLGLGLGLFLBL;L1L5L`MGN<O0OsP<P=P8P3P.P*P&P!O{OyOvOtOsOsOsOsOsOsOsOsOsOsOrOpOnOkOhOdO`O[OVOQOLOGOAO<O6O0O+O%N}NxNsNnNjNfNbN_N[NYNWNVNVNV", "O_O_O_O_O_O`OaObOdOgOjOnOsOxO|P$P'P(P)P*P*P*P*P*P*P*P*P*P*P*P*P*P*P*P*P*P)P'P%O~OwOqOlOhOfOeOdOdOcOcOcObOaOaO`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "OAO;O/N{NhNRN?N+MpMDL^L#KGJuJNJ6J4JIJfJ}K/K;KBKHKIKLKIKMKOKKKLKEKBKRKuLXM]N{PQV)WARYQ:P`P6OTNaLvLOL:KwKpK`KdKcKVKHK5JuJuJ{K%K'K'K%J}J{JtJ|JrJtK'K8K<K=K<K:K:K@KCKWKdKuL)L;LLL]LmM!M4MIM`MvN.NANQN`NkNu", "M2M2M)LwLbLFL'KiKKK'J_JAJ+IwIlIfImJ'JAJXJjJxJ|J|JwJoJtJhJRJ]J^JbJXJKJBJ9J*JDJQJtKuKjJ~JTJ*IqIeN7N|NRN#MBLUM$MCMYMjMiMgMZMXMhMvM|M{MpMmMZMQN!N)M~MoMrN(N*N(M~MrMjM]MPMFM=M4M,M%L|LvLqLlLgLcL_L]LYLXLWLX", "O_O^O[OWOSOMOGO@O9O2O+O$N{NuNqNmNlNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNmNrN{O(O5OBOOO^OjOuO~P'P*P'OfO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "OtOzP*P;POPgP~Q8QTR!R^S6ShT6T6T5T6T6T6T6T1T)T$S|S|SyS|SxSwSzSyS~T$SuSZS+R>Q?P0K{K>NFO<O[OsP?P|R@RdR{S=SGSTSPSQS[SfStT-T-T)T#T!T!T#T'T(T-T&T,T)SwShSbS^S[SYSUSMSGS5S'RtRcRQRAR1Q~QnQ]QJQ7Q$PoP`PQPFP>P7", "RxR|S0SLSsTDT{UQV+VjWJX!XBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBX=VnV-UvUGU)TrTwPiP)POP{QWR>QsQVQAQ3Q4Q5QAQCQ4Q(Q!Q#Q-Q0QBQKQ$P}Q*Q<Q=Q0Q1Q8QDQTQaQrR%R3RARNRZRfRqRzS&S.S6S=SCSGSKSNSNSM", "O_O_OaOcOfOiOmOqOuOzO~P$P)P+P.P1P1P2P2P2P2P2P1P2P2P2P2P2P2P2P2P2P2P1P.P(P!OwOpOhO`OWOQOKOHOFOHOZO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "ZuZfZRYdY8YhY`YcY]Y6Y8Y,Y/Y.Y8YJYMYCYDYEY1XuXhXlX~XoXhX]XUX0XTXTXVXVXKX>XcY*Y.XFWTW0WlXcWLW>XC]!]#]1]O^2^?]r]7[v[t]R^8_#^n^j^s^y^z^p_#_+^q]z[o[.[&[*[-[0[7[?[A[0Z|[!Z+YhYeYqZ'ZEZ_ZSZ3YxYtZ%Z0Z+Z*Z.Ye", "SDSHSOSUS[SoSvS|SySsScSmSiShSiSlSoSnSjShSkSnSnSuSvScS]SdSiS`SqSrSrSlSrSmSdSNS=S4S,S$R{R@R0R9RrR>R]RMR#QlRYRrRkRbR[R]RZR9RNRUR_RbR]RKRIR@R:RFRURgS%S'S)S/S6S=SASAS@SOSVSZS`SdShSkSjSkSkSiSgSdS`S]SYSVSR", "NTNWNUNTNSNENBN@NFNPNdN]NcNgNhNhNgNiNoNrNpNnNoNiNiN}O%N|NwO#NnNlNlNqNiNmNtO+O9O@OFOKOLP&P2P$O<OeO.O+OBOLNXN7N-N#MrM[MFMJMHMQMXM_MeMmMuM}N*N+N'M~MoMuM}N!N#N%N(N0N7N.N,N,N,N+N+N+N.N/N1N3N6N9N<N?NANCNE" }, RE = { "PwPwPwQOQZP~PwPwPwQ3Q.Q&PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQNR-QYPwPwPwPwPwPwPwPwPwPwQ0Q0PwPwPwPwPwPwPwPwPwPwPwP}Q&P}PwPwPwPwPwPwPwPwPwPwQwR?RAR1QpQCPyP{Q7QGQDQ-PwPwPwPwQN", 0, 0 }, RW = { "O,O9OJOYP!PDPxQ<QWQwQfQVPpOzO9N}N{O(O%O/OvQ-R:SOS*R)RzRiPTXUT.TTUGVzXu[Zc~bBa~b0d)fmfBc:fJlkg'[g[+Z~[*[%]n_/_V_N^x^)]QZaZmZsZfZaZgZwZlZl[K^2_x`ja!a'a5aFaLaHaHabazb9bac:cudIe&e_f$f'ereZeFe:e3e.e)d~dn", "PQPCP(NxN6OHN:MQL`KGJ.IMHeH?H=HPHYHRHLH=GuGOG6G#G.FVFIFYGUFGFTFOFMF=FMF?DwC[C7D-DZD%C;CkE0DgBF;X<=<[=!=7>:>A>4>0>9>D>]>>=V=3<^<.;|<P=4>9?E@)?}?-=p>A?'?,>h>6=M<m</;^<(;f;1:^:L:@:3:N;&;R;k;n;r<+<8<<<u", "OJOLOROvP8OjPNQ(QgRcS)S/R_QtQ7P{PxQ%Q#Q-QtS-T<USU-T1U$TpRTZ_V6V^WPY&Z~^df)dKd+d9f.hih2e=hRnuhadbcXbqb6aob%bec.c9c%bVb&`va|bKboc#bybYbbbWbacYdMdXdBcxclcscyc}d'd0d6d5d6d0czc`cGc.buc(cQcsd&d(d+d7d=d?dX" }, LS = { "WmWUW9VoV>U[UIUvVKVvWrWvX-X&WxWxWnWQW=W8WJWeXKX)WzXZXcXTXpXcY%Y5Y8YSX`WiWpX%X#VjU7VfVoXkXfXVXNXEXgXZYKYGWkWJWuXDXXXbY|Z'YuYRY8Y/Y6Y4YcZ*YiYCXWW)UlUQU`UpUaUIU@UoVVV{W,WDWfX-XPXpY$Y'X{XYX&WaWLW?W?WJWY", "L@LFLVLtMDN3O6OzP7PFPKPSPaPfPiPjPnPkP`PYPjQ)QDQ|R0P~PdP]PwP`P&OsOjOSORO>O8O=O0NkMqKcK7JPJKJUJHJ:J/J-J3J)JgJzJiJPJGJ:IqIMIPI[I_I_I]IcILIGIVJ6JmKPLHM%M3M5M5M)LSKhK8K-K2K<KGKOKZKhKsKzL!L%L)L/L7L?LGLMLR", "P_P[POP6OhNwMjM$LnLgLiLgL`L_L_LaL_LbLlLqL]L;KxK9J|L$L2L-KaKiL4L1L(L(KqKmKYK9K)K-KmN2N_ODOGO<OGOSO]O[OSOZNwNaNoO&O*O3OTOsOkOYOQOKOGO:OIOGO0NIMfLyKuK1K(K.K9KSLCMMN9NYNiNrNzO(O.O3O:ODOPO_OlOvP!P*P4P?PK" }, LE = { "PwPwPwPwQ6RQTaVSWSX4XSXpYSYlYfYHYLYWYBY+Y7YKYJZo[8Y9Y3Y@YQY?Y?Y6Y4Y%Y4Y7Y4Y+XgX;VYPwPwPwPwPwPwPwPwP|PwPwR`RaQcP|PwR4R6S&RhR7R?RIRHR>RIRmS!R!Q^RiTzVXW/W:W9VxUZSJQaQ#PwPwPwPwPwPwPwPwPwQ+QLQ]Q`QaQWQFQ6", 0, 0 }, LW = { "O?OfP2P`Q%PwP)NaM,KVIoHIFtF*E|F6F?FDFVFeFbFYFJF!ErE*E%E=F>FMDwDjDmD]DtDdDdE$EGF%G|JnJoHsHjI6KoN5NaNwN1N0M>M;M^MvN!M.LMLGM;N3NKNMN@NDM]M%L~MKM}N5MeLaKnKDKiLKM[NzO{PXQ&Q@QPQXQCP|P`PGP.OoOVOGO>O6O0O*N~", "MgN7NqOWP@Q?RRSNS|T3ToT_TbTiTfTUTSTVT<SxSvSxT2SHRpRjRdRmT0SsR]RFR8R5Q|QYQYR&RLR`R=OWNlNWMzMCP=SQT2U&STS,RcR,QjQwRuRbPxQ4Q^RoShT/T*T:RtQyQVQgR)S&TGU9UIU?U-TjT!RoQcPjOwNpMjLmKjJmJ0IsIxJMKAL!LLLmL|L|Ly", "P4P1P#O`O7NjNZO)O|Q!RVSjUHVFVRV0V#U{UXU4U7UBUcUnUXVoVsVNUpUNW&W2V}WCVWVYV[VCV$U5R}O[O9N`N'MpO2O;NvNZO=OAOrOtObOSOJOqOsOyOgOBO+O'O0O+O[OpOoObOOOCO[PEQ'QGQ'PPOeO+NxO+OOP6P~Q_R(R2R/Q~QgQDP|PcPSPGP@P>P;" }, RH = { "Q@QJQiRZS6SlTMTcTcTpU6UtVgWSX'XDX+WiWWWRWPWOWMWLWKWJWIWHWGWFWEWEWDWDWCW;VNX(`Vb%`#[UYqXrWgW)WaXGY3Z!Zm[R]![g[<ZoZHZ-Z!Z!Z!Z!Z!Z!Z!Z!Y}YxYoYbYQZ/ZXZ[Z,Y0W{VlU&S|SLS@S3S&RuRgRWRHR9R+QzQmQaQUQLQEQAQ@Q@", 0, "PxPzQ$QPRDSYT}UIUIUIUIUIUIUIUIUIR~Q(OgO:O;O<O=O>O?O@OAOAOBOCOCODODODOEOUQ6UIUIPqMhMgMqN%NxO[P%PRQ4R)S/T;U:UIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIS<Q~QOQHQBQ<Q7Q2Q.Q+Q'Q%Q!P}P{PzPyPxPxPxPx" }, RK = { "IkI[I1GdFrFJFDFZF}G7G*FCD~C<Av@r@E@E@E@E@E@E@E@E@E@E@E@E@E@E@E@E@E@E@E@E@E@E@EAYENK$MAMAMAMAKdJ9I#H&GFG,G4G^H6HoICIhIvIvIvIvIvIvIvIvIxI}J(J4JCIJH%FPE-D+CXC_D/DoEPElF+FHFfG'GEGcH#H?HZHtI.IBISI`IhIkIk", 0, 0 }, RA = { "SnStT&TGTGSrRYQxQ^QCQ8QOR;SDTBU1VgW^X*X6X8X9X:X;X<X=X>X?X@XAXAXBXBXCXCXIXtU7O}LHK&I%G%GhJ'K@LBM,M^MvMxMjMPM9LzL[L@L,L%L%L%L%L%L%L%L%L$L!K{KuKnL,M*NPP-QcR|ShUgVSVSV?V,UuUaUMU:U'TrTaTPTAT4T(S|StSpSnSn", 0, "NJNHNAM|M<LIKeKOKCK>KIKjL>LnM0MAMRN$NVNkNkNjNjNjNiNiNhNhNhNhNgNgNgNgNgN_MbM'RcObMYNiONOsOuObOSOIOGOQOoP=PhPVP4OoOPO:O2O2O2O2O2O2O2O2O1O-O'N{NpOCOgOlOINbMkLxM$MaN#N(N,N0N4N7N:N=N?NANCNENFNGNHNININJNJ" }, LH = { "TATJTeU.U`V<W'W{WtWOWCW5VeU=SCRQRwS}ThU7U2U-U)U$T}TyTvTrToTlTjTgTeTcTbTWSmRkQ>P0NKKQJIJ)IxJ2J9J5J*IwIfIVIKIKI@I9I4IhJwO3QpSpTgTgTgTgTfTcT]TUTMTCT8T+S{SmS]SLS;SJSsTRU8UvVDVWVSV;UpUVU>U)TsTbTTTITCTATA", 0, "N]NYNQN8M`LeKFItItItItItItItItItItItItItItItItItItItItItItItItItItItItItItKgP/S3RhQyQWQ/PfPTPgQ#Q>QYQuR0RERWReRiRdROQ{QYP-MOL.L.L.L.L0L7LALML]LmL}M1MBMRMbMqM~MxMrMkMgMkMvN'N5NANJNNNQNTNVNXNZN[N[N]N]" }, LK = { "IPI@HsH;G`G0FoFnG4H*HFH%G%EbD4BiAQ@X@E@E@E@E@E@E@E@E@E@E@E@E@E@E@E@E@E@E@E@EALCiFxL#MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAG7D9C)BwBwBwBwByB}C'C0C;CICYClD#D9DPDjE(DjDPD=D7DFDmEIF3F}GcH#H>HXHpI'I8IEIMIPIP", 0, 0 }, LA = { "Q)Q1QEQZQdQVQ$P-OwOKO0O]Q%S_W6YkZ`ZNZ$YbYgYkYoYsYwY{Y~Z%Z(Z*Z-Z/Z1Z3Z4Z>[+]f^=]B[4XzVJTDRsRSRMRXRoS.SJSbSqStSuSvSwU%W@Y^YyY#W|W|W|W|W|W}W}W|W{WyWuWpWiW`WUWJW>W2VnV9UPT^SkR}R?QpQYQRQKQCQ=Q6Q1Q-Q*Q)Q)", 0, "PGPGPJPTPjQ(Q:Q,Q4QRQZQdR%RzSwT1T!STS/RrRuRxR{R~S#S%S'S)S+S-S.S/S0S1S2S8S[R>N,K/K{MVN;NgO)O4O*N{NqNkNhNfNcN]N^N`NdNTNEMoO7QZRORORORORNRIRCR:R0R$QuQiQ[QOQBQ7Q,Q.Q-Q'PwPePSPGP@P>P?PAPBPDPEPEPFPFPGPGPG" }, RT = { "MwN7N_OvPaO@P/P?P:PHPLPAPRPaP]PIPCPNPOPQPdPuPvQ!P`PrPuP_OXQ,PUP[PlQ*Q8QCP,NnNTO`PVP}P?PeR+RPO>N+P2Q'R4QXP9OKOMOrPdQSR`TDSTR|R@R$R0RiRWRdRWQpQ7PKO+OXP-P,OtOZO6O$NnNrOrP&OtOZO8NdN7N@NiO)O.NzNjNpNpNgO;", 0, 0 }, LT = { "O>NoN3MHLCJVH1F@EJDoD,D)D!D#D0DGDMDNDhD~DdD?CdD%D>DbD^DOC'C>DQD`DkDeE+EbE]E,DrE7GYLRMGMcNSNGN;N/NTN#OIOFNpN`NhNXM[MqOPOvOuNqN(MfMmMVNrO[OKNTMaL:J7HXG{GkH#HWIsKQLgMJMvNIO!O]P9PlQ6QOQXQ=P`P3OrOWOLOOOT", 0, 0 } },
			roll = "RxS)S6SCSOS]SiStT!T,T6T?THTPTWT^TcThTkTnTpTpTpTpTpTpTpTpTpTpTpTpTpTpTpTpTpTpTpTpTpTpTpTpU2VwU(S9Q5O4MLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLMLML", drop = "RNRYRySLT/TzUrVqWtXxY{Zy[q]`^B^s_5_A_E_J_N_R_U_Y_]_`_c_e_h_j_l_m_o_p_q_r_r_s_s_Y^^]5ZTXuWPVYVHVjWMX@Y5Y{ZJZRZRZRZRZRZRZRZRZRZRZRZRZRZPZJZ@Z2Y~YkYSY:X|X_X@W}W[W9VtVPV-UhUEU$TaTBT%SgSMS6S#RoRaRVRPRNRN", ahead = "O_O_O_O]OVONOBO4O%NqN`NMN<N+MyMkM_MVMPMNMNMNMNMNMNMNMNMNMNMNMNMNMNMNMNMPMgN3NmORP=Q(QkRFRpS)S9SISXSfSsS~T,T5T<TBTFTITJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJ", side = "O_O_O_OcOoP%P=PZP{QAQfR.RSRwS:SWSpT&T2T6T6T6T6T6T6T6T6T6T6T6T6T6T6T6T6T5T/T$SpS[SDS+RpRVR?R+QrQYQ?Q$PfPJP1OvOaOOOBO9O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6", yaw = 0, } },
}
]==] })
table.insert(NEW, { path = "ReplicatedStorage.WeaponStyles.Liechtenauer", source = [=[
-- Elysium: the Sword's own way to fight (light chain, heavy, critical), cut out of the approved films.
-- Made by tools/animlab/styles_bake.py: do not edit. Movesets lays it over the moveset of the same name.
return {
	guard = { R = { 0, -10, 0 }, W = { -2.1, -19.8, -0 }, N = { 1.5, 27.4, 0 }, RS = { 63.7, 19.7, -5.9 }, RT = { 1.3, 0, 0 }, RE = { 32, 0, 0 }, RW = { 13.8, -14.4, 9.2 }, LS = { 32.3, 17.4, -2.4 }, LT = { 6.8, 0, 0 }, LE = { 49.1, 0, 0 }, LW = { 11.1, 0, 1.3 }, RH = { 1.2, 0, 7 }, RK = { -33.9, -0, 0 }, RA = { 32.7, 0, -7 }, LH = { 35.9, 0, -3 }, LK = { -40.4, -0, -0 }, LA = { 4.5, -0, 2.4 } },
	light = {
		{ id = "SwordShoulderCut", type = "slash", f = { 28, 3, 8 }, pause = 18, zone = "high", lunge = 1.9, gap = 3, fastest = 1.083,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,14,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39},
			pose = { R = { "O_O`OdOhOnOsOwOzOzOzOzOzOzOzOzOzOzOzO{OwOnOaOQOCO8O4O0O-O,O+O,O,O,O,O,O,", "NVNQNCN1MzMgMXMQMVMaMdMdMdMdMdMbM_MYMSM_N(N`OBP$PVPwQ6QOQ`Q`QXQQQLQHQGQG", "O_O_O_O_O^O]OZOYOXOXOWOWOWOWOWOWOXOXOXOYO[O_OaObOcOcOcOcObOaOaO`O_O_O_O_" }, W = { "OIOJOPOZOeOpOxO|OyOrOlOfOXOXO[ObOjOuP&P6PDP=P(OkOVOGOEODNsNaNQNFNAN=N:N9", "MPMKM2LiL<KlKDK*K!K&K)K-K3K0K-K)K#JyJpJfJjKWLtNBO]P@PpQ?QwRERhR}S&S(S+S-", "O_OcOmO{P/P@PNPXP]P]P]P]P]P]P]P]P]P]P]P]PYPJP4OyOgO_O_O_O_O_O_O_O_O_O_O_" }, N = { "OnOmOfOZONOBO9O3O4O9O>OCOLOLOJOFO?O7O-O$N~O1OLOjP$P2P7P9P^PlPwQ!Q'Q)Q+Q-", "R]RjS9SzTiUWV<VjVyVuVrVoViVlVnVrVxV~W)W#VRU1S9Q7ONNLM[LqL'KSK4J~JwJvJtJr", "O_O]OUOMOCO9O0O*O(O(O(O(O(O(O(O(O(O(O(O(O*O3O@ONOYO_O_O_O_O_O_O_O_O_O_O_" }, RS = { "VWVPVtX=YxZMZt[2[E[V[f[s]4]@]A]?]<]8]2].]4]U[p[,]1[r[9ZJX~X.XGY?Y0Y*Y'Y%", "QlQkQhQrQyQtQrQqQpQoQmQkQkQvQ}R*R5RCRSR[RMQrQwQ|R;RSRQR]S%S0S0RtR~S)S.S5", "O#O.O:O7O6OAOJOQOYObOkOtP.P:P;P:P7P2P,P.PHQ/Q2Q6Q'PwQ&Q#PcPaPkQ0Q0Q4Q9Q?" }, RE = { "S.S9S0R'PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQmRcQEPwPwPwR@S%REPwPwPwPwPw", 0, 0 }, RW = { "Q0Q.PhObMxK7HPF}F^FmFyG$G4GAGGGOG[GkG}H0H8H;GvGSGjG>G>G[G.FZFcG$F[F6E~E~", "N*MNL7KEJ|IrIiJ0JJJXJgJsK3KBKEKFKIKLKRK[KeKmKeK_MIMkN#MzM&LxM=M~N'N,N/N/", "P_Q#QJQ%OvMiK9ImITIlJ#J3JTJlJtJ~K/K@KVKlKzL$KdKFLxLzM7MEKyK5KgL|LbL?L)L)" }, LS = { "S1S#RmR]RVR_RoS%S4S@SPSdTGU%U!TiTHT-T%T2TITPT:SdRjR.R*QsQzQBO~OWO.NqNcN[", "QTQWQeQzR6RLRZR]RSRAR+QtQBQ$PxPmPbPVPJP8OwOINnN;N$MyMwMyMsN+N]NaNiNpNuNx", "OFO1NrNQN2MuMcMZM^MgMuN$N7N0N+N&M~MxMtMqMwN(N9N@N&MvMZMGMJM=MCMMMGMEMGML" }, LE = { "T~U2UGUZUaU]URUHUBU?U9U.TVSxSyT3TSTpTyTkTRTGTgUWV}WzWvWuW=WKX@X#WgW>ViV7", 0, 0 }, LW = { "PrPtPvPvPvPuPrPnPhPbP[PVPOPOPNPMPLPMPOPRPWP`PgPfPYPIP/OCNlN?N!MuMsMzN,NA", "O_O_O_O_O_O_O_O_O_O_O^O]O]O^O^O^O^O^O^O^O^O_O_O_O`OaOfOpOxP!P&P)P*P*P'P!", "OlO^OMO@O;OBOWOwP;PWPjPnPUP4P0P1P3P5P;P@P@P2OtOKO$NXN,N%MwMtMtMnMkMiMjMs" }, RH = { "OkPcQ9QaQ{R)Q}QxQjQYQUQWQ]QaQ^Q1R+T,V+VyVIU@U>U:UpV(V:VHVQVSVMVCV9V2V/V/", 0, "PHP_Q)QTQrQtQRPyPBOwOhOhOhOhOjP!Q'Q_P|OVNmNSNINzOLOzPMQ$QRQvR0RBRORWRZRZ" }, RK = { "K|J4IFI'I#I+I1HjHXHXHWHRHGH?H?HYG2EzEjG:J8MAMALcKJJvJGI|IdI_ImJ%J9JHJMJM", 0, 0 }, RA = { "S5SiSoS]SBS8SKS{T?TNTTTWT^TbTeTwT}SwR.OwM^K^KdM<N*NKNjO%O2O1O%NsNfN]NYNY", 0, "NuNaN=MvMbMeN(N]O1OVOeOeOeOeOdOONTNEO4OnP+PAPGP+OkOSO<O%NnN^NONBN8N1N.N." }, LH = { "SUSVSVSKS.SXSkSxT%T'SzScSjSoSnSSRtQmP?NILcL/KnKeKpKwK{K{KxKsL9MhPAR+S!S)", 0, "O@O3NnN:M]LvLWLXLwMKN%NENCNANCNUO!O]P=PePqPhPMP/OwOsOtOyP(P;PAP5OuOCNxNr" }, LK = { "K:K/JwJjJuIiI)HTH6H-H9H`HTHLHGH7H-HHIIKJMAMAMAMAMAMAMAMAMAMAMAK|HxG_GHGR", 0, 0 }, LA = { "P/P7PGPVP[PnQ%QBQbQ}R4R7R;R>RDRqS_TLTyTsT>T)SsSjSmSqSwT!T)T:TdUTV#UXT~Tr", 0, "OwP%PAPmQFQsR)R%QkQGQ!PlPlPmPlPaPDOpO2NfN_NfN|O9OMOROUOTOMO@O9O=OVP*PLPQ" }, RT = { "OlP9PtPZP)PfQ,Q5Q#PaPEP,OPO/O(N}NsNfNUN>N$McMpN!KtIzI9IVK|LJKoJ3J7JCJPJ]", 0, 0 }, LT = { "PFP@PDPRPiQ%Q:QJQQQSQWQ]QsR3R7R5R5R8R=R=R0QcP~P/OANxN^NIN:N6N=N=N?NDNKNQ", 0, 0 } },
			roll = "MNMGMAM<M7M3M/M,M*M)M(M(M(M(M(M(M(M(M(M(M(M(M(M(M(KOK5KeKeKeKWK3JWImHvGw", drop = "QFQKQZQoR+RCRZRmRwR|S$S(S1S8S:S<S?SASDSFSISKSMSPSSSXScSrT%T1T6T6T6T6T6T6", ahead = "O_O_O_O_O_O_O_O_O_O_O_O_O_O_OaOsP8PgQ@QyRRS'SMSfSkSkSkSkSkSkSkSkSkSkSkSk", side = "O_OeOvP2POPqQ5QRQlQ}R&R&R&R&R&R#QzQqQgQZQMQ@Q3Q'PyPlP^PMP>P/O}OqOhOaO_O_", yaw = 0, } },
		{ id = "SwordRisingCut", type = "slash", f = { 14, 3, 16 }, pause = 6, zone = "high", lunge = 0, gap = 3, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33},
			pose = { R = { "O,O-O/O3O7O;O?OAOBOBOBOBOAOAO@OAOGOQOZO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", "QGQJQRQ_QlQyR'R/R2R2R1QhPzP#O9NtNVN;N&M~N&N+N/N3N8N>NDNJNONSNUNVNVNV", "O_O_O^O]O[OZOYOYOYOYOYOYOYOYOZOZO]O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "N9N;NCNPN`NrO%O3O<OCOGOHOGO1O&NvNoNoNsO+O>OLOROTOTOROMOFO?O8O2O-O(O$", "S-S5SHScT&TGThU'U;UKUYU_TnSEQlPaO|O<N[N!MSM9M4M6M?MQMjN(NDN[NmNtNtNu", "O_O[OROEO6O'NxNoNkNkNkNlN{O9OSO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "Q-Q*Q#PtPePTPFP9P2P-P*P)P*P:PCPKPLPEP;P(OwOlOhOfOfOhOlOqOvO|P#P'P*P.", "JrJdJAInI5HXH#GUG<G-G!G@HpK#M7NeOkPkQ_R@RiS#S(S&RzRhRNR1QsQZQJQDQCQC", "O_OaOfOnOwP#P+P0P2P2P2P1P(OuOfO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "Y%Y#Y!X}XxXcX5W>VJV%U~V)W8X/Y.Z2ZAZLZo[0[S[s],[]Z%X3VZU1SoR_QhQ;Q0Q3", "S5S<SGSRSaSmSpSYS$RDR&R5TOT]TbT7T5T8T=S}SYS7RxRcREQoQ3POOqO9NdN<MxMW", "Q?QDQHQKQMQQQ`R*RtSfT4T-QLQ$PcPtP]PAP$P)P5P@PFPCPFPaQ&QLQkQ}Q}QsQkQf" }, RE = { "PwPwPwPwPwPwQ,QzSETkUOU=PwPwPwPwPwPwPwPwPwPwPwQQS9UFW>Y%ZA[7[`[b[W[L", 0, 0 }, RW = { "E~E}EsEeE[EnF+F6E|EVECEMGIG+FiG7GHGBGlGWGUGpHBHjH[H:HdJ3L^NWOhPLPpQ(", "N/N0N8NINaNoNoNRN%M^MFM;NfNSNDMJM%LoL{M&M)M#LwLFK4J#I4HcHwIgJkKfLIL|", "L)L*L,L9LcMAM[M+KqJTImIsN<MmM?LLL5KzLNLDLELWLvLsL%K.K;LVNqPOQ7QLQGQ:" }, LS = { "N[NRNBN/M{MrMuN*NJNfNcN6MeMOM^MoMpMgMWMBM0M#LyLzM$M-M;MKM_MqN,N%OMOU", "NxNuNiNUN;M{M_MGM:M4M3MLNDOaP}QyR^S7SeT*TATOTSTQTJT=T,SvScSSSGSDS2S1", "MLMMMFM:M+LyLnLlLuL~LyLmLzM<MYMdMiMpMwMxMwMuMrMqMpMpMnMmMlMkMkMiMtN$" }, LE = { "V7UkULU7U'TsT[T;SrSMS;SJSjSwSnS`SdSyT7TSToU,UEUZUpV%V6VEVRV_VfW9UtUj", 0, 0 }, LW = { "NAN[NtO.ODOYOpP*PBPWPcPfPcPiP~Q=QRQ^QiQnQoQmQgQ`QXQQQIQAQ9Q2Q+Q'Q%Q,", "P!OxOrOmOiOfOdOcOaO`O_O_O_O_O_O^O^O_O`O`O`OaOaOaOaObObOaOaOaO`O`O`O`", "MsN(N>NRNbNlNpNpNpNvO+OAONOLOFOIOUOaOjOnOpOtOxO|P&P,P0P3P3P1P.P,P.P/" }, RH = { "V/V-V#UeVVWSWwX*WSV~V~V}VrW>WNVNU-U%T{TwTtTpTnTkTiThThTiTmTrTtTsTsTs", 0, "RZRkS7SmTlUIUIUIT+R~R}RXQsQHPyPDOmO?O$NoNcNWNLNBN9N1N+N%M~MzMvMtMtMt" }, RK = { "JMJOJZJ~I|H@FfEVE)E=E>E_FHFaG}JhMAMAMAMAMAMAMAMAMAMAMAMAM;M2M/M/M0M0", 0, 0 }, RA = { "NYNUNFN+MiN@O^PiR'RbRaRHQsPzO@MfL9KwKVKEKCKGKJKKKIKAK5K'JzJtJpJoJnJn", 0, "N.N&MjMBMJM}N>NLNENKNLNWNlO'O6O=OSOrP(P4P=PDPLPSPYP`PdPhPjPlPnPoPoPo" }, LH = { "S)SdT6TWTcTQTKTDTATAT@S~SBR]R!QTPzP:O^O5P!PEPWPZPMP,ONO@O1O$NzNxNwNw", 0, "NrNLMmM:M5MqN]O:ORORORO^OtP0P)O[O1N{NvNkNTNNNVNhNyO'O'NzNrNlNgNeNdNd" }, LK = { "GRFDEsElEwE|EPE9E2E2E3ERF8G2H)HfIMJ@K/KoJ*I<H{I$IOJFKkL.LNLkLyL}L~L~", 0, 0 }, LA = { "TrU!TiTET9T`U:UZUeUeUfUfU`ULU4U#TkTPT5SxTPTgToTkTYT9ScSQS?S1S*S(S(S(", 0, "PQPmQ;QYQYQ2PYP-OxOxOxOmOVO;O;ObP-P@PFPRPiPnPfPTPCP9P9PCPKPQPUPXPYPY" }, RT = { "J]JpK7KvL}NRP<RKT`VCWAW`S#QkP_M{MnN'M.M>MMMXMaN@OpQ>R>S2SnT9TWTvU6UR", 0, 0 }, LT = { "NQNRNHN6M|MeMPMEMDMHMEMHM|NzP'PuQKQqR/R?RGRGR?R3R#QlQSQ;Q%PnP_PPPYPO", 0, 0 } },
			roll = "GwFtErDsC|C4BXB4B'B'B'B'B'B'B'@5>I<b<b<b<`<]<V<O<F<<<0<#;r;d;T;D;5;&", drop = "T6T?TUTvU>UdV'V=VFVFVEV'UGT]SxSKS'RaRBR.R&R&R&R&R#QwQkQ_QRQIQFQFQFQF", ahead = 0, side = "O_OWOEO+NkNMN3M~MwMwMwMwMwMwN#N9NQNcNmNvO!O+O3O:OAOGOMOROVOZO]O^O_O_", yaw = 0, } },
		{ id = "SwordFallingCut", type = "slash", f = { 35, 4, 8 }, pause = 24, zone = "high", lunge = 0.05, gap = 3, fastest = 1.444,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,16,18,22,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47},
			pose = { R = { "O_OaOgOoOyP&P/P7P<P=P=P=P=P=P=P=P=P=P=P=P=P=P;P1P#OnOZOFO6O)O!N|NyNwNvNuNuNuNuNuNuNu", "NVNVNVNVNVNWNXNYN[N_NaNaNaNaNaNaNaNaNaNaN`N^N]NeNrO'O;OOOcOsO}P%P+P/P2P3P2P1P1P0P0P0", "O_O_O_O_O^O]O[OZOYOYOYOYOYOYOYOYOYOYOYOYOYOYOZO[O]O^O_O`O`O`O`O`O`O`O_O_O_O_O_O_O_O_" }, W = { "O$O%O/O>OQOfOxP*P1P0P*P%O}OxOtOnOjOjOpOtOzP%P-P8P=P:P1P%P/P/OjOGO^OlOTO6NxNcNPNDN9N/", "NuNsNkN`NQNCN5N*M~M{MyMxMvMuMtMqMoMhMcM`M^MYMVMSMVMhN!N?NjODP2PwPkPcPtQ!Q,Q3Q8Q<Q@QD", 0 }, N = { "P.P+O|OkOUO>O)NuNkNlNpNtNwN{N~O&O)O)O$N~NyNtNoNoNvO)O>OVOZOeP'PCP4P+P=PUPiPzQ*Q3Q;QB", "QCQFQPQaQsR*R<RLRWRZR]R^R`RaRbRdRgRmRqRtRvRyRyRrR]R8QhQ5PVOoN}N6N;N=N)MzMrMkMfMcM_M[", 0 }, RS = { "Q3QYS0TrVYXKZ5[Y]L]y^(^3^=^F^N^[^c^`^R^H^<^.^$^%^;^j_9]t]$ZDY}Z}ZWYzYZYGXiWJVAUtUbU[", "MWMDMZM~NXOEP5PvQDQ]QdQiQnQrQvQ}R&R0R6R9R<R@RCRBR<R1R,OvO_P_QlRoR~S*R{R{S*S>SESDSBS?", "QfQ}RVRJQwQ2PHOkOFO2O2O2O3O4O6O:OAOQO[OaOfOjOqO{P.PCPQRlS6RHQPPbPfPqQ3QHQRQUQeQzR4RL" }, RE = { "[L[M[EZ]Y7W'TZR[QLPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwU^WDWST6PwPwPwPwPwQNRqS{TFTTTW", 0, 0 }, RW = { "Q(Q'PGOeO*N`NPNONQNONINCN?N;N8N5N5N?NINONVN^NdNcNXNAN(L[K;GLG8F}GdGVGKGLG2FJEjEPEAE:", "L|M9LoLEL2LNM@NAO,OVO^OcOhOkOmOnOjOVOJODO?O9O5O0O-O,O6K`LEMRM9L~MKM2MDMKM;LrL_L^LcLi", "Q:Q+PzPfPKP2O}OoOfO`O_O^O^O^O]O]O^O`ObOcOdOeOgOgOgOeObO*NMLeL7KeLvLOLXLbL5JtIhI=I(H|" }, LS = { "OUP)P[Q3QbR$R'QfQ3PYP.OrOjOpP#PXQBRtSQSdSgS]SLS?S<SFS[SrSzSdS.RMQzQDPoP>OmOKO:O;OSP1", "S1S*S'S)S/S6S:S6S/S(R}RtRiR^RRR=R.Q|Q|Q|Q}Q~Q}QyQqQeQTQAQ.P~P}Q-QHQpRBRySUT,TXU!UFUZ", "N$N%N$N!N#N%N)N/N8NDNONYNaNgNkNoNsO(O4O7O7O3O-O(O&O+O8OLO[O]OEN}NcN>MwMZMBM%LfLSLML;" }, LE = { "UjU6T[S}SGS#R|SBT'TwUgVGVsW3WBWBW#UsU;U(U'U6URUsV4VGVPVPVWW#WlXQXcXkXlXjXcXMX$WBVIU.", 0, 0 }, LW = { "Q,Q7QBQKQQQTQXQ_QgQoQwQ}R#R#Q|QnQ]Q>Q3Q.Q+Q+Q0Q6Q:Q9Q1Q!PlPWP;O[O-NWM|MPM3M!L{M&M8M^", "O`OaObObOcOdOdOeOeOeOfOfOfOeOeOcOaO`O_O_O_O_O`O`O`O_O_O_O_O_OaOfOlOtO}P&P(P)P(P&P%P$", "P/P2P7P=PEPMPQPPPLPLPLPJPFPAP:P-O~OoOjOjOjOlOnOpOpOmOfO[OLO<O-NmNWNDN7N4N8N=NBNDNCN3" }, RH = { "TsTvTVT!SeSCRKSCT;ThTrToTjTdT]TLT;StSaSWSDRhT0TvU9U2U9USUUVWW.WLWiX#X6XBXHXHXGXFXEXE", 0, "MtMmMxN=NnOAOaOYO9O!NvNwNwNxNyN{N|O!O$O%O(OKP)PLPNP8OrOIO;OPOcOuP+P?PQPbPnPxQ!Q'Q)Q)" }, RK = { "M0M6MAM=LLKvLdK%IvILIGIKISI]IhJ$J?JyK;KJKaLSJhJZK=LWMAMAMAK`JuJIJ%IcIKI=I8I:I>I@IAIA", 0, 0 }, RA = { "JnJQK>LYN*O#O1NpN/M]MMMNMQMTMWM`MhMyN$N(N7NmNwN7MBLKKmKjLHM<MXMhMtM}N%N'N&N#M~M|M|M|", 0, "PoPsPsPcPBO}OhOoP(P5P9P9P9P9P9P:P:P;P;P;P:O}OQO<O8O?OROkOuOgO_OXORONOKOHOFOCO@O?O>O>" }, LH = { "NwNwNvO=OTOWO.N:NTN}O6O6O6O7O7O9O;OBO*N}NnNQN!M=LNL@L;L6L3L3L5L4L2L/L,L(M:ONQERySnSu", 0, "NdN^NLN/M~N0NWO+OUOxP+P+P+P+P+P+P,P,P*P*P,P7PCPJPMPNPMPKPJPIPMPSP[PePnPuPfP=OAN)M7M0" }, LK = { "L~M)M=LrLNL(L<M<K}JIIXIWIWIUITIOIJI:IvJ1JEJVK$K|M0MAMAMAMAMAMAMAMAMAMAMAKZHVFcErElEw", 0, 0 }, LA = { "S(R{R_RBRHRVR`RMR^R]RKRKRLRLRMRPRSR^ReRhRkRlRoRtRuS7S[T!TCTbTzU-U<UIUSUiVaWKWJVdUnU`", 0, "PYP`PrQ4QEQ8PpPAOvOTOCOCOCOCOCOCOCOBODOEOBO8O+O#N}N{N{N}O#O&O%N~NyNtNnNjNjO)P$Q1QjQn" }, RT = { "URU|VdVrV@UKT_T2SzSsSsSoSmSkSjSkSoS|T'T+T/T2T5T8T=TFTXUoUXT}P_LHJ+JVJ^JlKPLrMnN2NHN`", 0, 0 }, LT = { "POPLPKPPPYPdPePYPIP8P*OzOnOdOZOMOFOPOcOjOhO_ONO9N~NgNTNIN4MiM/LXLCL7L1L3L7L:L;L>LGLR", 0, 0 } },
			roll = "c2c#brbdbVbJb@b7b/b*b&b%b%b%b%b%b%b%b%b%b%b%b%b%b%b%b%b%b%b%_G][ZtYJYJYJYJYJYJYJYJYJ", drop = "QFQAQ4P}PfPNP7P%OvOsOsOtOtOuOwOzP!P/P8P<PAPGPTPuQGR$RdSGT'TZU$U?UZUsV+V;VDVFVFVFVFVF", ahead = "O_OZOOO@O-NuN`NLN=N2N.N.N.N.N.N.N.N.N.N.N1N<NLNaNwO0ODOVOcOiOiOiOiOiOiOiOiOiOiOiOiOi", side = "O_ObOkOyP,P>PPPaPoPxP{P{P{P{P{P{P{P{P{P{PzPwPqPkPcPZPQPIPAP:P4P.P'O}OwOpOkOfObO`O_O_", yaw = 0, } },
		{ id = "SwordThrust", type = "thrust", f = { 13, 3, 42 }, pause = 5, zone = "mid", lunge = 0.3, gap = 3, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58},
			pose = { R = { "NuNyO&O4OEOVOeOoOrOrOsOoOQO-NuNvNzN}O!O!O!O!O!O!O!O!O#O$O'O*O.O1O3O5O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O7O;O@OGOMOTOYO^O_O_", "P0P+O|OjOTO>O(NrNeNYNINBNqO]P1P>PGPLPNPNPMPMPLPLPLPKPGP:P)OqO[OFO5O)O$O$O#O#O#O#O#O#O#O#O!O!O!O!O!N~NzNuNnNhNaN[NWNVNV", "O_O_OaOaOaO`O^O]O[O]O]O^O_O`O`O`O`O`O`O`O`O`O`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "N/N2NINmO;OhP2POP^PePpP}PjPDP%O7O:O9O5O1O.O+O'O#N{NuNqNpNqNsNuNuNsNqNjNaNYNRNKNFNAN>N;N9N7N7N7N7N9N<NDNON[NiNwO&O2O:O@", "QDQ)P8O$MXL0JtI|IXIQIJIEJjNAQbR_RYRaRpRzR~R|RzRyRyRzRkR@QaPuP(O=NbN4N&N(N*N+N,N,N-N,N+N)N'N%M~M{MwMrMlMfM_MVMOMIMCM>M;", "O_ObOhOrO}P+P5P;P>P>P>P>P4OyOdO_O_O_O_O_O_O_O_O_O_O_O^OZOVOROMOHODOAO@O@O@O@O@O@O@O@O@O@O@O@O@O@O@OAOCOGOJOOOSOWO[O^O_" }, N = { "QBQ=Q%P[P/O_O6NuNhNbNYNSNwOQOyPSPNPLPNPQPSPVPXP[P`PdPgPfPcP`P[PXPXPXP^PdPjPoPtPxP|P~Q$Q%Q&Q'Q'Q&Q%P~PvPjP[PLP=P/P$OzOv", "M[M|N}PIR-SoU?VFVpVvV}VzU'P~MGLELAL5L%KyKuKwKyKzKzKyL.L`MJNCO@P9P}QUQgQeQcQbQaQ`Q`QaQbQcQeQhQkQnQqQwR#R.R:RGRSR_RhRnRp", "O_O]OXOSOLOEO@O<O:O:O:O:O@ONO[O_O_O_O_O_O_O_O_O_O_O_O`OaOdOfOjOlOoOpOqOqOqOqOqOqOqOqOqOqOqOqOqOqOqOqOoOmOkOhOeOcOaO`O_" }, RS = { "U[UFUVUvVMW7X.Y'Y{ZhZ~[?]=UnV+Z<ZVZFYoYIY/X|XkXVXBX/WIV)TjSuT&U)UiUfUQUKUGUDUCUBUBUCUDUGUKUOUTUYU`UnV&UiT_ScSBSISnT=Td", "S?SESRSgT(TPTzUEUiV*VHVbV%T,TzUHU3TvTZT?T%SiSOS5RwRXR@R1R+R'Q~QnQ[QVQVQQQMQIQEQAQ>Q;Q9Q8Q7Q7Q7Q7Q9Q<QAQJQJQ>Q3Q0Q-Q%Pt", "RLRiR|S+S)R{RnReRbRdRiRsSzV+TfSmSWSJS?S5S,S#RyRtRrRsRqReRMR5R'R%R&QyQnQiQeQaQ^QZQWQVQTQSQRQRQRQRQSQSQPQQQeR#Q}Q]Q.PaP<" }, RE = { "TWTtTvTiTDSfRzR2QMPwPwPwPwZ:Y2TESsStTIThTvTxT|U)U6UFV!VyW=V{UER~QAPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPxQ]SNUKVeW5W*VjVO", 0, 0 }, RW = { "E:E4ERErF4FEF<EtE0D3C&Ai@G@2?hE+F(F4EeEGE3E(DwDfDRD>D!ClCyD>E)F!FPF]FcFlFtFzG!G%G'G'G&G#F|FvFoFgF_FUFRFDEuEeH&MSOgP>PR", "LiM=M}NnOsQ-RISYTTU6U%TZSeQJLyKDK|L6L,L(L)L.L3L9LBLLLSLULbLxM?M{NSNcNdNeNgNiNkNmNnNoNoNnNnNlNkNhNfNYNCMaLCJUHaHcJ$JzKO", "H|IQJ~LeNjP{S,U,W)XvZF]1_<aagGp%qir.qDpqpQp@p,onoLo(nNn%nCo:q9squPuwu|v(v0v7v<vAvDvEvEvCv@v:v3v+u~ubu7t#qzp`rRwayOyeyd" }, LS = { "P1Q_SxTVU9UlV1V:UuS}T(SvRbQwOrP=P(OjOHO0NzNlN`NSNDN+MtN!MnOBO8O<OHO_O`NkN]NaNhNkNhNcN^N[N^NeNfNiNkNiNbNWNKN@N6N/N+N(N(", "UZUaV5VwWQWxX-W|X*XGXKXPX`W,W0UiV#VNVoW+WBWUW_W`WYWPWOWWX8X8Y&YiZ;ZSZNZhZaZOZ<Z*YwYhYWYEY/XsXZX@X$WdWFW)VhVHV(UdU@TyTS", "L;L&KqK!J@IsI^IjINH|I/IFIrIFH~IHI>HzH?GcG5FtFbFZFXFUFkGZGqISINIGIFIUISIHINI_IoI~J/J=JKJZJkJ{K-K=KNK^KmK{L,L;LKL]LoM%M9" }, LE = { "U.S&PwPwPwPwPwPwQuTtTrT~T`T&UtUEVFW0W_WtWrW[W6VdV,UJTYSHS1PwPwPwPwPwQ!R'RURoS$S9SSSrT4TQThTuU)U7UBUMU[UjUzV,V<VMVaVxW2", 0, 0 }, LW = { "M^NHO[P)PPPiPuPvQ!QNP}PaP}QLQBPqP@OlO<NvN_NTNVN`NoN|O*O8OJOyP?PdQ(QBQUQgQsQ{Q~R!Q}Q{QxQuQlQcQ[QUQQQOQNQOQQQSQUQXQZQ]QZ", "P$P$OtOjObO_O^O_O`OeOaO^OaOcO_O_OaOeOhOkOkOkOiOgOeObOaOaOaObO`O_O^O^O_O_O_O`OaObOcOdOdOeOeOeOeOeOeOfOgOgOhOiOiOjOjOjOi", "N3MdM/MCMgN>N|OcP=PiPhPdP]P?OYO=O%NrNlNmNrNzO&O0O:OHOROLOIO.O4O:ODOSObO_OcOlOuO~P)P1P;PEPHPNPUP]PhPuQ$Q.Q6Q<Q?Q@Q>Q;Q9" }, RH = { "XEYAY0WEU#S|T)T)V]XEV>W(W!W'W'V}VsVjVeVeVfVgViVjVkVlVmVpVsVwV{W!W&W)W*W%VbV)U}VvVXUST3RwQzQJQJQJQJQFQ;Q*PrPYP?P'OrOkOk", 0, "Q)QURWS:RLPvOKNyRxSfR<Q^QuS&S]SlSwS~T$T&T)T,T.T0T3T5T2T'StSaSMS:S+R~R{R}R{RtRpS*S&RRQfQ#PVPFPGPHPIPIPJPJPKPKPLPLPLPLPL" }, RK = { "IAG;E;DVE*EZEQEVDUG7MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAL0I#GFFeFmGHH6HwHwHwHwI!I7IVJ!JOK!KNKpK}K}", 0, 0 }, RA = { "M|NfP]ReTXUGU>U-RnNHJ%H#HYH~I:I:I8I2I+I$H|HwHrHmHiHeH[HLH8G|G`GDG+FuFlG>HFJ#L;NNPJR?SqTgU)U%U%U%U%T|ToTZTAT&ShSNS;S4S4", 0, "O>OKO:N=MgN`OnP7NJO3NTO$NhN2MtMlMdM^MZMYMXMXMXMXMWMWMYM`MhMrM|N)N1N6N8N5N'MoMmN+M|MmM}NFNgNtNsNsNrNqNqNpNpNpNpNpNqNqNq" }, LH = { "SuSzS}SRS4S;T)TaTOSsS;R[R%Q`QlQcQSQAQ2Q)Q$QXR@RvS;SRSXSDS*RjRKR-QrQaQYQZQZQZQ[Q[Q[Q[Q]Q]R*R_SAT*TmUDU_U^UETuT9SvS_SUSU", 0, "M0L_KVJbIuItItJWLrOEQKS'SdSlSiSgSbSZSVSVSXSdSGRQQ$OINAN,N<NMN^NlNxO$O)O+O-O/O1O3O5O6O8O9O7O5O3O1O1O3O7O:O<O>O@O@O@O@O@" }, LK = { "EwF*FkH>IDI2GyFLEUEaF)G3HEI&HvH}I2IIIaIqIzH~GcFUEuEjF*FXFsG6GZH!HAHXHaH`H`H_H_H_H^H^H^H^GlG.FWF3F!F-FWG?H8I<JAJlK.K:K:", 0, 0 }, LA = { "U`U;T+RRPyPaPuR1T3U4U=TVT0THTbTdTbT^TWTQTNTXU!UaV3V0UiUSURUNUHU?U6U/U,U,U,U-U-U-U-U-U-U-U>U;U'TaT.SLRfR$QEPqPNP?P4P/P/", 0, "QnR3R|SfTET:SbRtQYOwN:LhKtK]KeKfKkKpKrKrKoKkL4M.NQOxPqQ'PwPiPYPKP?P6P1P/P-P+P)P'P&P$P#P!P#P$P#P!O|OwOtOrOqOsOtOvOwOwOw" }, RT = { "N`OoPpQ_R+R0QvQRQ-PgP?ObNsRhOVLEKQKLL,LYM!MAMbN(NLNsO=OOO=O!NcN:MoMYM[McMgMiMkMmMnMqMtMwM|N$N*N1N9N?NEO'PZQ}R`R~S(S(S*", 0, 0 }, LT = { "LRL{N&M|N.NNNyOSN]M@M7M5M:L9J[JzJhJ[JaJkJxK)K5K>KBK:K5KKKYM!MQN+N]O-OZOBONOeOzP0P?PMP[PiPxQ*Q7QBQLQTQXQ[Q^Q_Q`QbQcQdQe", 0, 0 } },
			roll = 900, drop = "VFVCV;V0V#UsUhU`U]U]U]U_UnV$V1V/V#UpUcU]U]U]U]U]U]U]UVUDU+TjTIT+SoS]SVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSOS=S!R`R=Q{Q`QMQFQF", ahead = "O_O[OROFO:O.O%O!O)O=OXOvP0P=P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>", side = "O_OnP8PmQJR!RIRXRLR'QRP{PMP4P0P-P+P(P&P$P!O|OzOyOwOuOsOrOpOoOnOlOkOjOiOhOgOfOeOeOdOcOcObObOaOaO`O`O`O`O_O_O_O_O_O_O_O_", yaw = 0, } },
	},
	heavy = { id = "SwordHeavyFromTheTail", type = "slash", f = { 34, 5, 32 }, pause = 18, zone = "mid", lunge = 1.9, gap = 3, fastest = 1.139,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,16,19,22,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71},
			pose = { R = { "O_O^O[OWOROMOHOBO=O9O5O2O1O0O0O0O0O0O0O0O0O0O0O/O/O.O.O0O2O4O9OEOUOfOqOsOsOsOsOsOsOsOsOsOsOsOsOrOqOpOoOmOlOjOiOgOfOeOcObOaO`O`O_O_O_", "NVNRNKNAN7N,M}MrMiM`MYMUMUMXMZMZMZMZMZMYMUMMMBM5M'M$MPN=O5P!PNPvQ<QWQhQjQiQiQhQgQfQfQeQeQdQaQZQPQDQ4Q#PmPXPCP-OuO`OKO8O'NuNhN_NXNVNV", "O_O_O_O_O_O`OaObOcOdOfOgOhOiOiOiOiOiOiOiOiOhOgOfOeOdObOaOaO`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "OgOiOhOeO_OYOLOBO8O0O*O+O&O(O,O4O<OAODOGOLOVOgP$PFRsP^OgOfObO`OWOPO]OsP1PBPDPBPAP@P@P@P@PAPAPAPFPAP@P?P>P<P;P9P6P4P2P,P$OxOpOiOdO_O[", "M9M5M!LbL<KlK?JoJBIxIWIJI5I9IAIQIgIsIvIvIxI|J)J;JVJ/JNJ.JmL/N&PMQAR)RtSJSgSlSlSlSlSkSjSiShSbSSSBS&ReRBQzQQQ(PYP.OaO7NiN@MzMZMAM-L}Lx", "O_O^OYOSOLOCO:O0O'N|NuNoNlNkNkNkNkNkNkNkNkNkNkNkNkNkNmNsN|O.OBO^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "OXOWOZO`OhOpO~P-P8PBPJPLPRPPPMPGPAP=P;P9P5P.O~OkOPM^O>O|O{O|OzOwOpOZOBO,N|N{N|N}N~N~N~N~N}N}N}NzN~O#O$O&O(O+O.O1O3O6O;OBOJOPOVOZO_Oa", "RrRzS6S`T6TtUTV8VvWPX!X:XBXBXBX>X+W|WzWyWxWtWkWYWAWZViV8TeRgPSMvLgKkJsJAJ'J!J!J!J#J#J$J%J&J.J?JXJ~KJKzLPM+MfNCO!O]P8PrQIQxRCRdR{S,S1", "O_O`ObOfOjOoOuOzP#P(P,P0P1P2P2P2P2P2P2P2P2P2P2P2P2P2P1P-P(O|OpO`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "WJW*ViVSVtWEW9WMWyWyWlWSWYWWWWWVWTWSWSWRWPWKWCW6W$W$W$W<U{T!R!YcYkZ%YXYgZLZ@YMY2Y#XvXmXhXhXhXfX[XQX?X'WiWKW.VpVZVDVHW/X=XoXtXvXuXtXt", "QkQmQpQsR$R3R6R=RERGRHR?RJRIRHRHRIRPRYR_RdRiRmRoRmRjRgRQQTQ[R&R@R;R,QaQPQRQKQ%PgPPP;P&OoO`OYO[OcOkOqOtOvOxO|P(P7PEPiQJQxR*R0R3R2R/R)", "O!O-O7OAO:O3O9O9O7O=ODOSOPOXOaOpP)P<PFPKPPPUP^PhPuQ)Q9Q^RoRWQLQ!PvPvQ4Q7Q(Q#Q>QMQYQfQsR!R*R*R!QtQhQ`QZQWQUQPQHQ9Q,PeO{OEO.N}NrNkNfNc" }, RE = { "RfS%S8SARhR&R+QfQ(PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwS5V4Y2PwPwPwQ:QdQIQvS/SaT$TCTdU#U3U:U>UIUTUpV3VSVkVvVnVOU~TvS(QLPwPwPwPwPwPw", 0, 0 }, RW = { "P6P;PIPZPUP)O,M%JvHoGLG#FEF>F>F;F6F5F5F6F6F6F7F9F=FDFKEsBdCLDGH!H#GJG(FxGHGgGqGkG_GPG@G0G$G#G+G>GQGkH/H^I=J-K)L.M=NNOCOpP,P<PLPYPcPi", "NGMpL{KyKGJqIMHsI9I[J/JhJyK%K$J~JzJxJwJvJtJoJhJZJKJAJ7J4I}ITI4MFM-LYLrM7MqM}MRM6L}LiLULFL<L8L9L9L;L7L/L&KzKtKsKwKvL5MANlONOUOVOSONOK", "P6PNPxQLQ]QGPuO5MAKQJ?J+ILIHIGIAI9I7I7I7I7I5I2I/I.I2I7HSDSEMFYM)LnKoKaKvM-MQM*LgLEL%KaKAK,K&K1KFK[KsL/LQL}MUN3NpOPP-P;O{OfOcOcOeOhOj" }, LS = { "Q:Q(PvPmPmPtQ&Q9QMQ`QlQlQlQcQXQMQQQoR1R8R4R'QpQYQSQIS*T|VmX=W{V'SyS<RqRBQvQNQ<P$O.N;MELPK_JsJ6IfIVI`J,K&L_LMLGLLL[KrK=K'K%KQL.LVLrM+", "R!R/RDRcS(SLSpT2TMTbTqTyT|TxTpT]TDT1T#SxSoSfS]SQS?RoR2QEPIO?N7M]M[MIMHMCMHM[MdNKNgNyO2OLOjP-PPPpQ2QLQgR'RLRtS<S_S{T5TJT]TiTmTjTbTUTE", "NcN[NUNONFN:N,MyMiM]MXM]MnN#N7NVN`N@MyMiM`M[M_MeM^LkLiLcLuM8MUMDL_LIKwKkKiKpL+L6L,KlKLK+JgJKJ;J9JMJoK?KpL-L0L5L;LAL_LwM/MCMSM`MjMrMv" }, LE = { "VVVnW(W;WDWFWAW5W(VyVqVrVxW%W1WCWKW?W0W3WBWWWkWpW[W6VSUDSoRRS$U6X'XPXHX9WxWUVpWVWeWqW|X#W{WjWJVvV1U8T*RaPwPwPwPwPwQuRvSkTUTlTtU2U^V1", 0, 0 }, LW = { "PtPyP}Q$Q&Q(Q(Q&Q!PxPpPhP`PZPZPcPuQ+Q9QBQKQQQVQWQSQ=QGQAQ7Q/Q,P|PjP'OENyNPN/MvMaMRMIMDMAM@MAMIMOMaMyN:NbO?OfP2P_Q,QTR$RORxS&S*S)S#Ru", "O_O_O^O^O^O]O]O^O^O_O_O_O_O^O^O_O_O_O_O_O_O`OaOaOaO`OaO`O`O`O_O^O_OfOmOqOsOtOvOtOrOoOlOhOdO`O^O[O[O^ObOfOiOeObO_O^O_O_OaOcOeOiOlOnOn", "O^OROBO1O!NwNxO$O4OJOeOxP.PAPJP?OxO]OTOXOaOlOxP%P(OxO{O|P#P'OlO6N^NCN<NBNMNWNXNiNtO#O1O>OKOYOdOlOkOcOPO3NgNuO%O6OKOWO`OjOwP%P6PEPQPX" }, RH = { "OkP!Q%QdR;RqSPS{T9T_TzT~TMT.T%T%T$T#T#SzSESrW`_%_g]b[&Z7Z+YIXVW;UKS|T$TKTLTKTJTHTGTFTDTCTATATBTDTHStSOS|T?SyS)Q|PoOnO.O?ONOYOcOiOkOk", 0, "PHPKPkQQRTSgTvUIUIUIUIUISUQuQAQAQBQCQCQQS5UIUIUITBP(O%NuP8Q<QfQyQyQzR.R>RFRLRSRYR_ReRjRoRtRwRxRwRtR[R@R,QvQRQ&PYP>P3P3P:PAPFPIPLPLPL" }, RK = { "K|KWIRH?GVG2F{F_F#DuCNBQA|AkAgAbA[AVATAWB-A|ATA}C{FtIEIFG|H%H`IlKdMALxL6L6L8L;L=L@LCLFLJLMLQLXLbLmMAMAKUIdHlH^I/J.KGL[LIL;L/L'L!K}K}", 0, 0 }, RA = { "S5SFT0TSTQT#S)RcS4T*U8V1X6Y9YPYVY]YbYeYeYBWATEOhLgK:JeKoMCMzN)N%McLtL'KUKMKFK?K8K1K*K#JyJsJkJ`JQJBKCLfNNP!QFRUS?S]SSS1S3S4S4S4S4S4S4", 0, "NuNrNTMtL|L'KEK9KDKXKfKfLQMZN%N$N$N#N#MsLCJzMdR`RTOVO@OOO[OTO;NqN>MvMjMjMfMaM[MWMRMNMKMGMCMAMAMCMFMFMPMlN%N7NNNjO#O.O.O&N}NwNtNqNpNp" }, LH = { "SUShT7TqUQV6W#X,XUY!YFYeYzZ#YwY{Z!Z&Z(Y~Y,VxTXRxPmM_JVJ*IvJ%J5J?JKJpK2KGKIKIK7K,KiM'NFOtP.P+P'O~OxOpOgO^OSOIO@O6P'PoQ^RLS2SdT#T)SvSU", 0, "O@O>O.N^MlLUJzItItItItItItItItItItItItItItM3Q?UIUITNSjS?R_R#Q^Q>Q!PePUPTPXP^P`PWP:OkO>NwNnNsNyO#O+O3O=OFOOOYOdOmOxP#P'P#OvOfOUOIOBO@" }, LK = { "K:JxJ,I.H5GQG3F?EDD9C*B%A;@yA!@z@s@o@l@h@F@E@zBqEbIYMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAM+M#KiKyKxKyK{K~L%L*L0L7L?LHLQJwIsI)HVHEHRH|I_JMK:", 0, 0 }, LA = { "P/P=P_Q$Q7Q)PEP(PaQSRQSLT5T[TfTiTmTpTqTzUpX$YfX%XIY/WfVlU{UBTlT(S9RbR6Q|Q{Q{R$R'RWS2S4S$RbReRiRnRrRwR|S#S'S*S,S.ScSqShSJRyR?Q^Q!PMP/", 0, "OwOxP%P@PfQ1QEPsPSP4OuO^OLOHONOKOHOEODOIP.PQN.JHI`K&M$MUN%NCNSNaNlNrNvNsNpNlNlNtO)OLOyP?PHPCP=P7P0P(O}OuOlObOXOOOEO>O<O@OKOXOfOoOuOw" }, RT = { "O8OiPFQ#PiPAPqPiP7P=PSPYPrPvPxP~Q*Q,Q*Q(Q'Q&Q&Q&Q%P~P{QPSkR,OPK>KxMQOMPXPpQnS0SiT4TXT|U?UUU_U[URUHUDUFUKUPURULU:U(TCRUPWOTO/NoNYNJN>", 0, 0 }, LT = { "P.P-P7PJPdQ!Q?QXQnR!R/R6R>R?R<R4R(QyQlQfQcQbQdQeQ_Q$P}PfPsQQPdN[MGM'LcLVLYLiLzM0M@MIMTMcMtN*N?NQNbNpO*O[PnQ2QUQ{RCR-R!Q~R#R-R6R7R0R&", 0, 0 } },
			roll = "S!S/S;SFSQS]SfSpSxT#T)T/T4T8T;T=T=T=T=T=T=T=T=T=T=T=T=T=T=RUQ*RdTaVHVHVHVHVHVHVHVHVHVHVHVHVHVHVHVHVHVHVHVHVHVHVHVHVHVHVHVHVHVHVHVHVH", drop = "QFQWR*RrSpT|V3WJX_YjZg[P[~]1]6]>]H]P]T]V]W]X]Y]Y]Z]O[qZmYUX<W/UhT3RbQSP}P{P{P{P{P{P{P{P{P{P{P|P}Q!Q$Q'Q)Q,Q/Q2Q5Q8Q;Q=Q@QBQDQEQFQFQF", ahead = "O_O_O^OZOVOPOJOCO=O6O0O*O&O#O!O!O!O!O!O$O9ObP:PyQ^R@RySISeSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSk", side = "O_O_OeOuP0POPsQ<QeR.RQRqS,S<SBSBSBSBSBSAS7S#RfRFR%QaQCQ*PuPmPhPcP_PYPTPPPLPHPDPAP=P:P7P4P1P.P,P)P'P%P#O~O|O{OyOxOwOvOuOuOtOtOsOsOsOs", yaw = 0, } },
	skill = { id = "SwordCriticalWrathCut", type = "slash", f = { 40, 5, 38 }, pause = 20, zone = "high", lunge = 1.9, gap = 3, fastest = 1.25,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,20,22,25,28,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,59,60,61,62,63,64,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83},
			pose = { R = { "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O[OTOIO=O2O(O#O#O-O<OLOYO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", "NVNTNNNGNAN<N7N3N1N/N.N.N0N2N6N;NANFNHNHNHNHNHNHNGN@N2M|MtN$NANjO;OjP7PSPmQ(Q;QHQMQMQLQLQKQKQKQJQJQJQJQHQDQ>Q5Q+P|PoPaPQPBP1O~OnO^OMO>O0O#NtNjNbN[NWNVNV", "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O`OaOaOaOaO`O`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "OTOUOVOYO^ObOgOkOmOpOsOwOzO~P$P&P'P(P)P,P.P4P:PBPGPNPVPaPmPyQ!Q!Q:QIQ;P}P@ODO*NrNfN]NUNPNLNINENAN=N9N4N-N,N,N-N0N4N:N@NGNONXNaNeNhNmNqNvN{O!O%O(O+O-O-O+", "M4M0M!LiLKL(K_K5JgJ<IqIKI+HnH[HRHSHZHcHqH~I0I6I4I2I/I+I&H}H}I?IxJOKNLtNiPdQYRVSIT,T]T|U.U6U?UGUOUVU_UeUmUiU^UMU8T{T^T<StSLS#RVR-QaQ8PoPIP%OaOCO)NqNaNTNN", "O_O`ObOfOlOrOxP!P*P1P9P?PEPJPOPQPRPRPRPRPRPRPRPRPRPRPRPRPRPQPNPHPAP7P)OrO`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "OfOfOeOcO`O[OXOUOSOROOOLOJOGODOCOBOBOAO?O=O9O3O.O*O%N|NuNnNjNnNvNmNiNxO.OTP/P7P=PBPIPNPRPTPWPZP^PaPdPgPlPnPnPlPjPgPcP_PXPRPLPFPCP@P=P9P6P2P/P-P*P(P'P'P(", "RwR|S1SNStTDTvUNV)V`W7WhX5XBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBX+W:V,T|SOQiOhMcL]KTJ[IzIMI0I#HxHpHhHaHYHRHLHFHNH^HtI4IVI~JMJ}KRL*LaM8MnNCNvOHOuPAPfQ(QAQSQaQf", "O_O^O]OZOVOSOOOKOFOAO=O9O5O2O0O.O.O.O.O.O.O.O.O.O.O.O.O.O.O/O1O4O8O>OGORO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "W9W)W$W0WcXdYfZ%Z1ZDZWZfZrZ{[%[+[0[3[7[>[D[K[L[H[E[@[:[2[+[)[0[<[NY~VUV}ZNZKXDVfV|WdXMXbX_XaXeXiXmXoXqXtXsXrXpXnXlXlXoXoXbW~VHTyT<T'SuSzT0TMTqU3UBURUuV.", "R,R2R9R@RJRSRVR`RgRkRmRnRoRpRqRrRrRrRrRrRtRyS)S6S>SHSSS`SgS_S?RyRlRVRPS9S>S7S_S]STS<RrR^RYRSRNRHRCR>R9R4R7R>RIRVRfRxS0SJScSsSgS@R{RfRVRLRDR=R6R,QxQhQ^QP", "NuNyN|N~N}N|O#O!O!O&O+O1O8O>ODOJOQOYOaOqP!P7PGPOPRPTPUPUP[PqQBQuR5RZRqR,R$R'QZQZQWQeR%R0R,R*R*R*R+R-R/R3R1R,R%QyQnQcQSQAQ1Q*Q@QpR.R-QzQ_QAQ!PaPGP7P&OjOT" }, RE = { "S'S:SDS>RsR#Q.PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwS+WSVXPwPwS3T_T'RqQMPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQISDUhVmV{V~ViVHV$UXU;U9U3ToT^", 0, 0 }, RW = { "PBP?P7P)OkO@NoNAMZLOK*I[HDGNFwF_F]FfFoF{G%G*G,G-G/G1G4G8G<G=G;GHH2G(E(ESG{H3G2F2FBF`FmFTF/EtEzF&F,F1F4F3F-F#ErEbENE>E5ELF!G$H1I<JyLiN?OKP7PbPwP{PqPdP_PX", "NkNWN6MkMVMkM{L~KmJ|JLJ9J@JTJkJ}K*K/K4K<KCKJKNKMKLKJKGKCK>K:K7K&K=J{J#KnMEMkL{L)L]MBN+NFNGNEN@N<N9N6N3N-N-N0N5N@NQNkO,OQP'PQPQP@P4P%OtOeOIO*NmNVN=N-N3N;", "P(P1P=PJPHP3P!O}ObNxMkLOKAJQJ#IlIoI}J-J@JMJVJZJ]J^J_J`JcJdJcJ^JdK[J;GPHiM%MXKuIrJXKkLzM0LiLFLELHLJLKLIL>L6L-L%K~L*LOMKO*PWQ-PcP6OwOdO[O]OiO{P0P>PJPOPKPD" }, LS = { "QSQEQ6Q,Q*Q0Q=QQQkR)RBRVRbRcRYRHR2QwQaQEQ=QNR'RXRhRhR[RMRGRUS(S~U=WCX~Y3VlTTT=S}SmSXS@S/RpRcRFQ}QGPZOaMgLeKcJfIsI4HjHXH^HrI3ITIlImIYIBI8IBJ!J_K,KPKwL>L_", "R)R7RKRfS'SHSjT,TITcTyU/U?UKUSUVUTUNUFU6U*TwTbTLTCT=T9T4T#SYRrQuPjOYNcMlM2MDM5M0M/M)L}M,M'LzL~M+MBMlNFNoO1OWP#PJPkQ'Q<QPQgR#R>RYRwS5SOShSzT&T*T-T+T%SySm", "NfN`NWNKN;N(MoMWM?M(LsLgLdLlL}M9MTMqN,NINLN.MKLoLSL>L.L&K|KqKZKQKpLJLgM&M'L<L2K|KjKcKeKHKPK^K[K]KbKoL#K9JsJQJ7J&J#J/JHJkK3KVKuL/LALPL_LnL~M2M@MMMYMdMmMt" }, LE = { "VHV]VrW$W*W'VyVjVVVAV/V!UyU~V/VEVaV~W=WfWwWsWNW,W'W0WDW]WnWnWJVPTyRSPwPwSsWHX*XZX_X`X^XGX=WtW^WNWLW]WuX?XJXJX;WzWKVmV)U<TPSkS5RvR~SKT+ThU;U5U/U@UYUrV1VR", 0, 0 }, LW = { "PpPtPwPyPzPzPyPxPwPuPsPpPmPiPePaP_P`PcPlPwQ(Q5Q>QEQKQQQUQTQQQIQ>Q2Q(P{Q)Q-PmP2O[O3NwNiNYNONGN<N1N%MwMmM[MVMSMUM^MnN(NENgO.OSO{PGPsQBQpR=RfRrRyR}R}R{RvRn", "O_O_O_O^O^O^O^O^O^O^O_O_O_O_O_O_O_O^O_O_O_O_O^O^O^O^O_O`OaObObOaOaO`O`O`O^O^OdOjOnOpOpOqOqOsOsOtOsOrOoOfOaOZOUOROQOROTOWOZO^O_O_O_O_O_O_O`OaOcOeOgOhOiOj", "O_O[OROCO3O'N|NyN|O(O4ODOUOiO}P4PDPOPQP<O{OUOCOAOHOPOYOhOzP/P6P3P.P3P3OxO4N[NDN>NANHNMNVNUNSNTNWN^NiNwOAOWOmP#P1P9P;P7P-O{OlO_OWOVOWOYO_OgOkOvP#P,P5P=PC" }, RH = { "OkOtP/PQQLR*R]S0SbT&SzS{T2T[U+UCU+TtToTsTvTzT}U!T{TJT_WZ[V[uZ?X<W&WrW|W~W{WoW^WOWHWHWGWFWFWEWEWDWCWCWBW?W9W/W!VnVYVAV$VqWCWOW,V3TsSFR!PsP/P'O|OvOpOlOkOk", 0, "PHPJPNPIPVQ,R+SBTZUIUIUIUIUIUIUITHSLS.S6S=SFSMSQS]TYUIUIUIS?P/O-NlOMP!P@P[PtQ)Q6Q=QAQDQHQKQNQQQTQWQYQ]Q`Q]QWQOQEQ:Q.P~P}PzPuPmPaPRPGPBP@P?PCPEPGPHPIPJPJ" }, RK = { "K|KkK?JZHaGRFnFTF`G&GLGZG9F?E#D0C`CJCAC;C5C.C)C'C*CZC^C:C>DqGpKhMAJsJ=J(InIZINIGIEIFIFIGIHIIIJIKILIMINISI_IoJ)JEJjK7KmJHHyGUFSF'F6F~H2ITJnK,KEK[KmKxK|K|", 0, 0 }, RA = { "S5S=SQSpTSTpTiT-RyQlQVQSQnRPSGT'U8V%V<V=V=V=V=V=V:UoT[RUP!MoLDJxJwLmMAMRMdMsM~N(N+N*N*N)N)N(N'N'N&N%N%N#M{MuMlM`MQM?M)MDN3OAPcR,S@T/TNTFT!SlSYSJS?S8S5S5", 0, "NuNsNpNuNkN>MPLXKtKWKQKQK`K{L=LOLlM5MEMBM?M;M8M7M/L=K~N5Q?PuO]OdO~OeOXOQOJOBO:O2O.O-O,O+O)O(O'O&O%O$O#N~N}N|N{N{NzNzN{O-O7O;O7O/O(O%O#O!N~N{NxNvNuNtNsNs" }, LH = { "SUS]SrT1TPTnU*U9U5TaS:SYSuUoW'WlX2X;X5X1X4X8X;X<X7WYUWSAQ@NMK?J_J2JBJJJFJ8J&IpIbI]ILI{JrMiPSR?RwRuRtRsRnRhR_RRRDR5R#QnQYQDQ/PuP^PFP.PQQ*QmRVS9SjT&T)SuSU", 0, "O@O?O=O/NhN-M<LAKKJkJBItItItItItItItItItItItItItItItLXPvS,S2S#S)RtRPR/QwQdQPQ@Q6Q3Q2P|PXP'O0N0MlMqMvMzN'N/N8NCNON[NiNuO$O0O;OEOOOWO`OhOmOnOkOcOWOLOEOAO@" }, LK = { "K:K,JcJ/IXI/HyI)IdK'MAMAM#J@H#F+DdCuC[C^CXCQCLCJCDB}BdCEELI3MAMAMAMAMAMAMAMAMAMAMAMAMAMAIrG!E}ExEwEwEvExE~F,F:FLFbFzG9GWGxH>HeI/IXJ'IBHiH:G{GyH7HnIYJMK:", 0, 0 }, LA = { "P/P6PGP^PpPvPeP3O?N4L{KxL&M$NMO{Q7R,RVR_RbRgRjRlRtS`V>X3WyW_V2U/T;T*S}S{S{S|S~T!T!T%TbUZW/W;VQV!V%V'V*V.V.V.V-V*V&U|UtUkU_UQUBU2T}TjTtTiTMS}S?RVQjQ'PNP/", 0, "OwOxOyP%P=PbQ0Q_R1RoSuT#SpRNQSP{P`PWP]P`P^PZPXPWP[Q,QEN[L?L1M/MIMmN$N:NINVNaNhNkNlNpNqN}O;P0Q$Q9Q5Q1Q.Q&P}PvPnPdPYPOPDP9P.P$OwOnOeO^OVOQOPOSO[OeOlOrOvOw" }, RT = { "NuO&O7OCO.NFMdN/NpO=O`O}P5P@PBP=P1O~OnORO=O(N}N}O!O%O)O-O1O2O/O)N?O,PEN1IxIRK7LpKtJPHwH,GzGsGpGpGqGuG|H;HRHpI8IhJDK,K|LtMlO1P~R@RpRvRfRJR+QhQDQ&PsPbP>P!", 0, 0 }, LT = { "P-P&P$P)P2P?PMPZPgPqPzQ%Q/Q:QFQOQTQUQSQKQCQ8Q%PmPdPaPdPiPfPPO}OGOIPhRJR=O<M`M7LtLcL]L[L_LgLqL}M0MDMZMqN8NNNiO(OAOUO`OcOeOnP%PCPeQ#Q3QAQMQXQeQmQlQfQ[QMQ<", 0, 0 } },
			roll = "OLOKOJOJOIOHOHOGOFOFOEODODODOCOCOCOBOBOBOBOBOBOBOBOBOBOBOBOBOBOBOBOBMZLSLULJMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMSMS", drop = "QFQMQdR'RRS(SbTBU$UeVEW#WXX*XNXiXuXzY!Y+Y3Y=YDYGYHYIYJYJY<XuXAWdW+VWV9V2V2V2V2V2V2V2V2V2V2V2V2V2V2V2V2V0V)U|UnU^UIU4TyT`TDT)SkSOS3RvR]RDR/QxQhQYQOQHQFQF", ahead = "O_O_O_O^OZOUONOGO>O5O,O#NwNnNgN`NZNWNVNVNVNVNVNVNXNpO>OzPaQKR4RrSFSdSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSk", side = "O_O_O_OdOsP,PJPnQ8QbR0R[S(SOSsT4TJTYT_T_T_T_T_T_T^TNT2SjS=RlR>QrQQQ<Q5Q3Q0Q.Q,Q*Q(Q&Q$Q!P}P|PzPyPwPvPuPrPqPpPoPnPnPmPlPkPkPjPjPiPiPhPhPhPhPgPgPgPgPgPgPg", yaw = 0, } },
}
]=] })
table.insert(NEW, { path = "ReplicatedStorage.WeaponStyles.KnifeFighting", source = [==[
-- Elysium: the Dagger's own way to fight (light chain, heavy, critical), cut out of the approved films.
-- Made by tools/animlab/styles_bake.py: do not edit. Movesets lays it over the moveset of the same name.
return {
	guard = { R = { -2, -14, -0 }, W = { -11.2, 2.4, -0 }, N = { 9.9, 10.6, -0 }, RS = { 6, 26.4, 24 }, RT = { 4.5, 0, 0 }, RE = { 101.2, -0, 0 }, RW = { -76.6, -16.9, -24.4 }, LS = { 60.2, 9, -2.5 }, LT = { 4, 0, 0 }, LE = { 42.7, 0, -0 }, LW = { 13, -0, -0.6 }, RH = { 22.1, 0, 7.5 }, RK = { -67, 0, 0 }, RA = { 46.7, -0, -7.6 }, LH = { 53.1, 0, -5.4 }, LK = { -71.2, -0, -0 }, LA = { 20, 0, 2.9 } },
	light = {
		{ id = "DaggerStab", type = "thrust", f = { 25, 3, 7 }, pause = 17, zone = "mid", lunge = 1.4, gap = 2.91, fastest = 1.028,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,10,11,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35},
			pose = { R = { "OJOJOJOKOKOLOLOLOLOLOLOLOLOLOLOLOLOKOKOKOCO6O'NxNsNpNmNlNkNkNkNkNkNk", "N.N$MfMCL}LaLSLVLVLVLVLVLVLVLRLJL@L4L'KyLJMPNbOUOiOpOtOwOwOwOvOvOvOv", "O_O_O`O`OaObOcOcOcOcOcOcOcOcOcObObObOaO`O`O`O`O`O`O`O_O_O_O_O_O_O_O_" }, W = { "NJNMNWNgNuO$O+O*O*O+O,O1O6O<OCOMOZOlP%PBPaQ!PNP8P'P*P]PhPTPEP8P/P&Ow", "OwOTNNM'KUJ=IXIUIYIaIdIkIoIqItIvIwIyIyIvItKzN9Q#RNRcRJR1RFRVRbRhRmRs", "O_OcOmOzP+P7P=P>P>P>P>P>P>P>P>P>P>P>P>P>P=P2O{OhO_O_O_O_O_O_O_O_O_O_" }, N = { "PfPdP[PPPEP<P7P8P8P8P6P2P0P+P%O{OqOeOSO=O,N|OOOiOyOyOUONO]OiOrOyP#P,", "PmQ?RbTSVMX*XBXBXBXBXBXBXBXBXBXBXBXBXBXBX2U4QxNUM#LfLwM.LvLgL]LVLRLM", "O_O]OVONOEO>O;O:O:O:O:O:O9O:O:O:O:O:O:O:O:OAOMOYO_O_O_O_O_O_O_O_O_O_" }, RS = { "P>OyOoOqOzOtOiOTOLOIOHOHOHOJOLOOOROVO[O`OoPGPUPgTAWiYOYMYeYdXQX/WvWK", "RRSnU@W*Y,Z^[E[U[^[U[Q[I[F[B[?[=[:[4[,[+ZkTFObPCS[THT+T+SnS_SgS`SXSV", "R:RtShTuVNX'Y/Y]YwZ(Z+Z(Y~YrYcYMY3XnXFW}WtX+Z>XDTiS[SZS>S>S4RrRcRSRB" }, RE = { "Z_Z[YoX:UxSSQtQ.PwPwPwPwPwPwPwPwPwPwPwPwPwU4]a[]UdRGPwPwPwQ7RwS[T7U*", 0, 0 }, RW = { "G@G0GNH4I2J&JYJmJjJHJ=J7J<JIJZJqK.KNKoL%K~KIFVB?D)FZG4G7G@G6F>F$EoEQ", "MnM}NKO?PfRCS^TDTjU+U4U:U7U/U!TkTPT.SbS6RnNFL!J4K7L+M!LuM&M'LYLWLZLI", "M!M(MfNjO{PqQ@QWQiR0R;RCR=R0Q{QcQFQ'PePOPIO5J@C~FAJLK{KtL.L%JOJ'IkI/" }, LS = { "V4UrUSUQU~VrWjXIXqYOYlYoYlYIXDWHV^V,UlUOT|T7S{SjS)R^R=R4Q0PYOxO<NdN8", "P]Q%QbRMS6SkT.T?TCT?T?T5T/T$SsSoSnSlSbSCRbQhPUOUO,O$O!O$OBOMOcOqO{P$", "OENxN8MILcL0KnK^KXKTKPKKKHKIKJKAK3K&J~K1KbL:M9MnMoMcM]MtMIMSMUMNMBM<" }, LE = { "T=TkU=UITzT$S(RDQyQ=P{PwPwQ:R?S;T#TJTWTbU(UYV$VNW_X,X&WDX)X'X2X8X9X/", 0, 0 }, LW = { "Q(Q.Q1Q0Q+Q'P|PqPjPfPgPlPnPmPmPoPpPoPlPhPdPgPeP`PTPJOtO;NbN@N+M~MzN%", "O_O^O^O]O]O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O`OcOiOoOtOwOwOvOs", "OXOIO7O(O)O:OROlOvOuOqOhOeOgOlOsOzP!P#P,P2P(OsO]OEO2N~NdNWNONMNPNUNb" }, RH = { "R'RlSdTnV#W,W[WAWEWLWPWUWWWYWRVvU~TiR~OuNLLUK+JXJWJXJWJWJOKJN7QySXSk", 0, "PMPfQ9R-S<TITnT8T?TLTQT[T`TnUIUIUIUIUIUIUIUITYSiSZSYSZS]S^S@R}RlQeQK" }, RK = { "HDF}E_DMCWC'B}C>C:C3C0C,C*C*C@C{E*FrILMAMAMAMAMAMAMAMAMAMAMAJ_F;DqDl", 0, 0 }, RA = { "TfU)U;U/TYSyS_SqSpSnSmSkSjSeSDS/R_QtQ)Q^RvTJTQTDTCTETGTIT]UXW&W<W4W/", 0, "NoN^N<MrM_MqN+N&N'N)N*N+N,N+MwMJLgKqJfIgIzJuLJM=MJMLMNMOMSM9LZL]MsN/" }, LH = { "UIUTUfUgTZR+O)N@N?N=N<N:N9N7NbMjNAPAS6VLY^Z'YaYIYDYGYLYQYTYUYUYUYUYU", 0, "O(NTM%JtItItItItItItItItItItItItItItItItItKyN;OROwP0PBPRP^PfPlPpPqPq" }, LK = { "GwGUF}FxGsIpLeMAMAMAMAMAMAMALPL]KuJ8HNG#F8F@FeGKGaGeGfGfGdGdGeGfGfGf", 0, 0 }, LA = { "QoR$R6Q^Q6R$SlT(T,T1T4T8T:T@T[URU<SdQQP9O8O*O2NnNcN^NZNWNVNUNTNTNSNS", 0, "O|P;Q*R3SGTlU8U(U(U'U'U&U&U%U1TtU(U:T7R&OYOGO]O_O[OZOXOWOVOUOUOTOTOT" }, RT = { "P/O'MxL[K-IcHdH$G_G;G1G-G4GBGWGuH=HoIMJ0JoQiTCU(R8NEKQKEK1K?LiLyLxM,", 0, 0 }, LT = { "P*OhOTOZO{PSQ7QhR/RrS;S<S:RkQYPlP@P+P%P)P.O=NiMwM;M-M.MKMTMaMqM~N*N1", 0, 0 } },
			roll = "KbKNK:K&JoJYJEJ1IzIQI=HsH_HKH8H&GqG_GMG<G+FxFiFYFKF=F0F$EuEjE`EVENEF", drop = "SVSvTjUyW0X3XmXxX}Y)Y-Y3Y6Y8Y:Y;Y<Y=Y=Y=Y$XRW}WWWNWQWVW]WaWcWcWcWcWc", ahead = "O_O_O_O_O_O_O_O_O_O_O_O_O_O`OnP*PLPtQAQjR1RMR_RcRcRcRcRcRcRcRcRcRcRc", side = "O_OoP;PuQVR3R]RmRmRmRmRmRmRlRbRNR3QrQPQ/PnPSPAP8P2P,P'P!O{OxOuOtOsOs", yaw = 0, } },
		{ id = "DaggerBackhand", type = "slash", f = { 12, 3, 7 }, pause = 5, zone = "mid", lunge = 0.05, gap = 2.85, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22},
			pose = { R = { "NkNqO!O5OKO_OmOsOsOpO]OBO/O,O.O2O5O6O6O6O6O6O6", "OvP%PDPnQ?QjR,R7R5R+QQP`OpO9NaN.MgMYM[M^M_M_M_", "O_O_O_O_O_O_O_O_O_O_O_O^O^O^O^O^O_O_O_O_O_O_O_" }, W = { "OwOyP3PXQ$QHQ`QbQTQEQ#PHOZO+NuNgNXN^NdNkNtN~O.", "RsS#S:SYS}TDTfU%U>USU4S`QbO{O(N6MLLsLJL3L.L0L1", "O_OZONO>O.N{NpNkNkNkNrO1OPO_O_O_O_O_O_O_O_O_O_" }, N = { "P,P&OgO<NkN@N$M|N(N6N_O?P(PMPZPcPkPgPbP]PUPNPD", "LML6KaJyJ.IBHcH>H'GwHgJwMOO]P~R<SCT'TLTbTfTeTd", "O_ObOiOrO|P)P/P2P2P2P.OzOhO_O_O_O_O_O_O_O_O_O_" }, RS = { "WKVeV/VKWZXyY|ZXZy[5[CZpZEZ1Z_ZLZ>Z3Z'YuYfYZYP", "SVSOS*R^RWRvS7SBS?S?S{S{T8TXT_TlTkTWT=T&StSuS{", "RBR8RQRtRpRFQ|QiQdQ]PxPsPVP4P,OzOxP-PFP]PmPlPg" }, RE = { "U*V*V[VAU!S3QkQ,PwPwPwR4QyQ`PwPwPwPwPwPwPwPwPw", 0, 0 }, RW = { "EQD~D=D+DkEoFKFZFUF@F5EQEmF#F:F1F*F?FTFkG(GKGe", "LIL!KcKhL2M!MuNKNbNeN]N[MrM(LuLtLoLwLoLUL+KPK(", "I/H(FnFQGvJ=L<M@MdMXM>L7KEJSJeJVJGJmK#K'K#K#K&" }, LS = { "N8MpMKM*LkLWLOLPLML,KfKcL&LRLtMJN*NWO%OFOTOWOZ", "P$O|OiOIO$NZN:N&M|N+NtPDR!SAT=U)UaV$V4V8V8V4V,", "M<M0LtLPL*KbKCK3K$JgJkKMLBLxM*M/M&LfL@K~KkKcK^" }, LE = { "X/WxW_WCW(ViVNV7V(V)V=VTVYVOV@V3V(U~UyU}V,V:V@", 0, 0 }, LW = { "N%N9NWNvO.O;ODOKOUO_OgOrP/PQPoQ,Q;QDQGQFQCQ?Q<", "OsOnOjOiOhOhOhOgOeOdObOaOaO`O_O^O^O_O_O`OaOaOa", "NbNpNzNzNsNlNkNoNvO*O;O>O9O8O7O;OHOXOiOzP*P3P3" }, RH = { "SkS]S1RLR8RBR`R|RqRrSUTSUFUeUpUrU{UQTnT1SiShSh", 0, "QKQ_R%RERRR3QRPoP?P!OoO_OCN|NTN0N'NmOqPZPjPfPf" }, RK = { "DlE%EgFWFfFsG(GEGwGiF|F$EBE7EAEOE(DxE.EZF*F)F)", 0, 0 }, RA = { "W/V|VSV'UZU,TYT0S}T0TLTdTeTST:T!T.TcU6UJULUNUN", 0, "N/M|MZM6M'MCM{NWO!O<OROdOsP(P:PKPLP'ODNiNXN[N[" }, LH = { "YUZ:Y1VRTFSnSSUPV<U[U)VmWpX+X)W{WlW`WZWWWUWTWT", 0, "PqPxP.NNN0NhNzLvM]OJQ$P_OzO:NSMoM;L|LoLdL]LYLY" }, LK = { "GfEhD)DEF!FtGFGTIEL#MAJWH~HEH'GqGjGpGyH!H&H(H(", 0, 0 }, LA = { "NSOHQ{T-TXT7SsQ.NZLvLJMqN]O#O@OWOfOgOaO[OXOVOV", 0, "OTOdO_P@PoPCP0Q*PNOcNkO9OWOgOwP+P=PIPPPTPWPYPY" }, RT = { "M,MoOmR,S^S{SeSPSHSTScS2PsNTMxNYO4NaN8MzMlMfMf", 0, 0 }, LT = { "N1N2N'MrM[MHM;M9M<M?MfN_OlPsQeRQS6SbT!T2T4T-T$", 0, 0 } },
			roll = "EFE@E:E5E1E/E-E-E,E,E-E,E-C,A;?S?S?S?S?S?S?S?S", drop = "WcWLVrV$U-T=ScSLSLSUT3U'UjU{UwUoUgU`U]U]U]U]U]", ahead = "O_O]OVOOOHOBO@OCOKOUO`OgOiOiOiOiOiOiOiOiOiOiOi", side = "O_OVOCO)NlNXNPNRNYNdNnNyO$O,O4O=OEOMOTOYO^O_O_", yaw = 0, } },
		{ id = "DaggerRisingStab", type = "thrust", f = { 12, 3, 15 }, pause = 5, zone = "head", lunge = 0.65, gap = 2.21, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30},
			pose = { R = { "O6O6O4O3O1O0O/O.O.O-O-O,O,O-O4O=OFOJOJOJOJOJOJOJOJOJOJOJOJOJOJ", "M_M`MaMcMcMaMZMRMEM6M6N:OLOiOpOuOxOxOxOxOsOfOSO<O$NiNQN?N3N.N.", "O_O_O`ObOcOeOeOeOdObOaO`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "O.O<OLO`OsP+PAPYPvQ8QYPWPMP+OuOoOlO{P,P7P=P@P@P>P;P7P3P/P-P,P/", "L1L3L7L<LALDLDL@L5L%KuM(OqQiQzR@RTRhRvR}S!RyRmRZRCR(QhQGQ(PePF", "O_O]OXOROLOFOBO@O@O@O@OGOVO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "PDP:P/P!OrOdOTOBO-NsNYODOLOeOnOkOgOXOMOEOAO>O>O@OBOFOIOKOMOMOL", "TdTfTlTuU!U-U7U?UIUXUUSGOdM`MHM#LjLVLJLCLFLWLtM<MhN:NjO;OdP)PD", "O_O`OcOfOjOnOpOqOqOqOqOmOdO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "YPY5XXWRVxV'UGU,U(U&U#SbT3U}WiYRZDZZZ^ZPZ?Z9YUXNWFVBUDTNS`RuR2", "S{SxSeSJS,RpR]RXR`RkRlRJRRRfRvS#RuRcRTRHRBRHRKRGRCR?R=R=R>R<R;", "PgPlQ$QBQcR$R<RDR=R4R8RmRcRGR,QvQxR%R-R3R4R*R%R'R*R.R/R.R*R%Qz" }, RE = { "PwPwPwQ5PwPwPwPwPwPwPwT,V@UoU@SxS;RqRcRgRpRlSKTTUZVPW3W]WvX*X5", 0, 0 }, RW = { "GeGeG[GOH$HWI&I/HwH]HDH<GdGLG5G6G0G;G?G@GDGRGLG;G&FrFfFbFdFlFy", "K(K0KpLcMtNgO<OJOCO>O8M>L)LFLeMGMXMeMgMbMZM]MGM*LrLiLmL{M4MKMa", "K&K*KHK{MXNfO@OMOEO>O4M>KiKeKcLHLVLoLvLqLlLzL^L-K_KAK7KAK]L$LM" }, LS = { "OZOgObP5P@PAP8P+P,O-NhN4LHLSM.M8M'L`L7KnKNK7K)K!J~K$K*K3K?KSKu", "V,UvUrT{TMT=TKTtTiUBU-THR|Q`Q.PkPbPbPkP{Q3QOQoR5RXR}SBSaSzT/T:", "K^KOKRJiJPJMJ`J|JyK~LMMMLpLZM*M1M(LkLLL/KvKiKdKfKlKuL#L.L9LBLJ" }, LE = { "V@V9VWUTU0U#U)U:U#UqVEVzX1X8X%WqWjWiWfW]WMW;W)VxVoVoVwW*W>WQWX", 0, 0 }, LW = { "Q<Q:Q7Q6Q1Q+Q#PxPgPePZPrQ#PhPNP-OpORO9O)O!O'O8OROtP=PdQ.QRQrR1", "OaOaOaOaOaOaOaOaO_O_O^O`OaO_O^O_OaOcOeOfOfOfOeOdObO`O_O^O^O_O`", "P3P1P.P6PDPVPfPpPvQ%Q.Q.PlPDO}O`OJO:O0O*O*O+O-O/O3O7O>OGOSOaOe" }, RH = { "ShTJU-UeUvUnUwUqU_TRS0OWLoLnLhL]LQL]M'M_O!P'PJPfQ'QCQ^QsR$R)R)", 0, "PfQIR[S`SSR9QPR[UIUIUIS[R,QtQrQrQtQjQJPxPIP$OwP$P0P;PFPOPUPWPW" }, RK = { "F)DrD5CrCTBnB9B6BtD/F!I_MAMAMAMAMAMAMAMAK{JsJ[J1IdI<HwH]HKHEHE", 0, 0 }, RA = { "UNUWU6TjU3VLW*VyU<U#T_VHU!T.S[S2RmRyS9SXT'T1T-T;THTRTYT_TbTcTc", 0, "N[N2MPM.M:MuN@M`L3KFJUKXMTMhMkMkMjMoN'NMNvO<OFO;O/O#NvNnNhNfNf" }, LH = { "WTWdX.Y,Y|ZmZaZx[+[Z[wYbW]VDUNTfTaTdThThTeT^TSUEV+V<V,UhUGUIUI", 0, "LYL7K>ItItItItItItItJ6MyOXOsO{P%P+P/P3P6P6P1P)OzOhOQO<O.O*O(O(" }, LK = { "H(H#H!G|G-EwE.E(E}F#E1F1I$JzL9MAM=M0M*M+M-M3M;KSIgHWGzGjG}GwGw", 0, 0 }, LA = { "OVOJN|N'N1NoP-OdN^NIO5O_NrN2MbM,LfLRLKLJLPLbL{N%O$O~PsQQQkQoQo", 0, "PYP]P^P1ONNnNwNdNVN1N!OZO_OTOMOFOBO?O<O:O:O<OAOKOWOcOnOwO{O|O|" }, RT = { "MfMqN+NsO!ORO{P3P<PDPPQ<QUQKQ(OsOUODOGOYOlOmP<PyQHQfQtQsQiQVQA", 0, 0 }, LT = { "T$SySnT&T6T5S~SRSLS!RRQHO_NTN%MfM[M[MdMrN'N;NRNjO#O7OHOUO_OcOe", 0, 0 } },
			roll = -1483, drop = "U]UvVYWUXYYUZ9ZRZRZRZ6X$UBS~S<RbR7QyQoQoQsR#R5RJRcR{S3SESQSVSV", ahead = "O_O^OYOTOOOKOJOTOsP=PdQ!Q(Q(Q(Q(Q(Q(Q(Q(Q(Q(Q(Q(Q(Q(Q(Q(Q(Q(Q(", side = "O_OjP)PMPrQ1Q<Q4PzPZP<P%OzOwOtOqOnOlOjOhOfOdOcObOaO`O`O_O_O_O_", yaw = 0, } },
		{ id = "DaggerLongStab", type = "thrust", f = { 34, 3, 7 }, pause = 24, zone = "mid", lunge = 0.65, gap = 1.59, fastest = 1.417,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,13,15,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44},
			pose = { R = { "OJOHODO>O6O/O(O!N{NxNwNwNwNwNwNwNwNwNwNwNwNwNvNuNtNrNpNnNlNkNkNkNhNeNbNaNaNaNaNaNa", "N.N-N,N)N&N!MzMtMnMhMdMdMdMdMdMdMdMdMdMdMcMYMIM4LxL^LELiMeNqOeOzP%P+P/P0P0P0P0P0P0", "O_O_O`OaOdOhOlOqOuOxOyOyOyOyOyOyOyOyOyOyOyOxOvOsOpOlOhOdOaO`O_O_O_O_O_O_O_O_O_O_O_" }, W = { "P/P3P7P;P@PFPLPPQ*PKPCP:P'OvOmOmOnOqOwP#P2PJPpQFR-S!S~T'S4RZQuQPQ6QOQfQPQ=Q.Q$PxPn", "PFP#OQNyN@MdM-LYL4KxKpKqKrKsKrKqKoKnKkKiKeKaK]KVKPKHK?K3L;NOP]QpR'R,R+R8R?R?R:R2R*", "O_O^OZOUOPOJODO?O:O7O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O>OLOXO_O_O_O_O_O_O_O_O_O_" }, N = { "OLOJOJOLONOPOSOVO2OcOjOqP!P-P4P4P3P0P,P%OwOeOHO!NLMlM'M#M^N*N[NxO0N}NnO!O0O<OCOJOQ", "PDPkQHR3S'SzTnUXV4V[VjViVgVfVgVhVjVkVmVpVsVwV{W#W)W0W7VjTdQQNdMFM,L~L{LnLhLgLlLsL{", "O_O`OaOdOgOkOnOrOuOvOwOwOwOwOwOwOwOwOwOwOwOwOwOwOwOwOwOwOrOjObO_O_O_O_O_O_O_O_O_O_" }, RS = { "R2QhQKQ(PnPsQIS*T5T@TATDTLTQTTTSTRTPTLTET;T+SoSIRwRAQiPbLlJCO=XHY/XwXcXkXrXvXuXIWS", "R;RHRcR~S>SgTBTxU0U>UMU]U|VCW$W;WTWoX.XKXlY0YQYpZ%Z+Z0YLVQTCSRRZRfRYRPRMRNRSR]RiRp", "QzQwR$R7RQRpS-R~RmS,S>SOSrT;TzU3UIUaUxV1VEVUV^VTV6UdU9TzR(P#PlQiQfQzR-R:RDRLRPRRRZ" }, RE = { "X5X-X!WqWIVUU*RRPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwU[[fY|PwPwPwPwPwPwPwPwQGRA", 0, 0 }, RW = { "FyG/GSH2H{IoJdK`KXL(L,L/L8L=L?L>L<L9L5L.L$KqKWK3J_I~I1I:IDGwDgF2E]EpF!F&F+F/F4F*Er", "MaMsN!MzMbMAM5N5O>O(O#O,O=ONOeOkOpOtOwOyOzO{O|P!P)P5PIPbM'JNK,MOM;MSMnMuM|N#N'M{Mg", "LMLwMEMgMyN/NOO5OTOQOPOROWO[O`OaOcOcOdOeOfOgOiOlOrP#P>PPMdJzG>K>J1JrKTKfKwL(L4KsK4" }, LS = { "KuLQM6M~NGPSQHQ5Q7QXQiQ~R[SLT{UCUPU:TdT!S7RYRLRNReS7T4SdS5S.S@S;ReQsQ8PqPiPdPePkPt", "T:TCTSThU(TjTgU%U&U3U1U+T}TwTwTyT}U'U5UKUmV;VgW2WMWKW(W#VaUOT2SESDS_TWUPUoV)V.V)U}", "LJLYLoM(M8M/L|M=M3MVMdMpN*N=N[NdNiNgNZNEN&MZM'L:K5ItI<HvInIsIhIGHsGcFhEfE.DaDGD7D)" }, LE = { "WXWKW@W3WKUfU8UdUjUwV$V)UzURTMT3T1TUU:V+VyWKW9VsVCUkTJU5UKUQUFUhVdWqXXY3XmX9WOVZUe", 0, 0 }, LW = { "R1R@RJRLRGR<R,Q{QeQ]QOQGQAQBQFQFQEQEQFQDQAP~PbPLPAP?P?P'OiOJO+NZN<MwMDLvLgLsM5M^N4", "O`O`O`OaOaOeOgOgOfOfOeOdOcObOaOaOaOaO`O^O]O]O`ObOdOdOeOiOlOpOuO|O}OyOrOhOaOZOVOVOW", "OeOcOeOkOqP3PIPWPVPaPePbPOP>P/P.P,P#OnORO4NcN@N,N!MyMhMjMrMxMuMqN'NHNwOCOXOlOyO~P$" }, RH = { "R)RFSASzTUU/U.U^ViWSWkWqW~X+X6X9X;X=X>X?X9WOV.TEQwNCM0K'JaJLJ4J1J.J,J,IrJ#MCS4TnTn", 0, "PWP7P-Q9STUIUIUIUIUIUIUIUIUIUIUIUHUGUGUGUIUIUIUIUIUIUIUIUIU0T3SzSsSnSlSlSdS:S^RARA" }, RK = { "HEGyF3E)DWD_DgD.BPAGA-A(@|@u@m@j@h@g@e@d@hA@BhE2I'MAMAMAMAMAMAMAMAMAMAMAMAK?DfCTCT", 0, 0 }, RA = { "TcTrUHUfU'SVSZSzTkU@UKUKULUMUNUOUOUPUQURUQUIT}T+SLTYT@U)U=U7T|TvTxTzT{U#U;WSWDW>W>", 0, "NfO(O1N9LaKnKdK}LgM=MMMRM]MeMnMpMrMsMtMuMpM8L3JzI_InJJKyLBLjMIMWM_MeMhMvMrL_L,M_M_" }, LH = { "UIU`V:W!W8V7W%Z)[Q[6YyY>YLYWYeYiYkYmYnYoYfX[VpW*Z)^9_*^v]Q[5ZCZ.Z/Z2Z5Z7Z8Z8Z8Z8Z8", 0, "O(N^MLKrJ[IzItItItItItItItItItItItItItItItJIItItItItItItKcNXOuP3PAPLPTPXP[P]P^P_P_" }, LK = { "GwGkG`H3J%MAMAIREyBl@]@E@E@E@E@E@E@E@E@E@E@E@E@EA)BtDREfF=FbGhH-H4H8H:H9H9H9H9H9H9", 0, 0 }, LA = { "QoQeQ0OfMNJWI|KvNfR4U;V'U|UuUmUkUiUhUgUgUmVUW@V{T>PUNKMSMSM{MeMXMSMOMMMLMLMLMLMLML", 0, "O|P4PdQ,QFRCQlOHN:NOOQP#OuOlOaO_O]OZOYOYOaPJQwQeOGLtL8LMN+OEO`OaObOcOcOdOdOdOdOdOd" }, RT = { "QAQ9QCQQQ`QmQuQNPYPqPrPfPOP9OxOoOeOZOOOBO1NuNNMrM&L0K7J?L4MzN'M=M2LYL(LJLkM,MGN/O1", 0, 0 }, LT = { "OeOkOyP.P?PZPbPpPePuPmP`PKP?PLPTPOP6OlODO!NfNKN!M<L6KCK.K^J{J1IcI`I^I4H~I0I,I$HuHf", 0, 0 } },
			roll = -1483, drop = "SVSnTPUPVeX'YFZ^[a]F]c]h]r]z^'^*^-^/^1^3^4^5^6^7^8^8^6]X[GZ+Y.XuXwXyX|X~Y!Y!Y!Y!Y!", ahead = "O_OVOAO!NXN0MeMAM%LrLnLmLkLiLgLfLfLeLeLeLgLzMAMrNNO-OgP>PgQ!Q(Q(Q(Q(Q(Q(Q(Q(Q(Q(Q(", side = "O_OlP1PdQCR'RgSBSnT)T,T,T,T,T,T,T,T,T,T,T*SvSSS&RNQtQ=PiPAP)O~O|OzOxOwOuOtOtOsOsOs", yaw = 0, } },
		{ id = "DaggerPushKick", type = "strike", src = "RFoot", f = { 14, 4, 40 }, pause = 5, zone = "mid", lunge = -0.08, gap = 1.6, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,49,50,51,52,53,54,55,56,57,58},
			pose = { R = { "NaNfNtO+OCO[OtP+P9P>P>P>PBP]Q!Q2Q2Q2Q2Q2Q2Q2Q2Q2Q2Q2Q2Q2Q2Q2P{PKOpO@O,O,O,O,O,O,O,O,O,O,O,O,O,O-O1O5O;O@OEOIOJOJ", "P0P3P<PHPWPhPwQ&Q/Q2Q2Q2Q0Q#PoPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPSP'OMN~NkNkNkNkNkNkNkNkNkNkNkNkNkNhNbNWNLNAN7N1N.N.", 0 }, W = { "PnPmP}Q<QaR+RQRrS*S0S*S#R{S.SJSkRIQfQHQ@QXQqR,RCRYRrS%S!RuRlRFQXP^OpOJOAO8O0O)O!NxNsNnNiNeNaNTNRNRNSNTNUNWNXNXNW", "R*QnQ5PDOENAM?LIKgKCK1K!JtK4KbLdMWNGNMNNNDN;N2N(M|MpMhMlMtMyMxMnMaMVMTMXM]M`McMeMgMhMiMjMjMjMhMnN$N@NbO(OHOdOwO|", "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_OZOPODO:O6O6O6O6O6O6O6O6O6O6O6O6O6O7O;O@OGOMOTOYO^O_" }, N = { "OQONO8NqNCMpMALwL]LTLXL^L_L>KmKHLJL{M3M9M'LrLaLNL>L,K}L!L*L0L[MZNjOiP6P=PDPJPPPUPYP_PcPfPiPlPuPuPsPoPjPeP`P]P[P[", "L{M2M^N<O&OrP^QBQtR5RERSR`RPR6QCPVOmOgOgOoOxP$P,P5P?PGPCP<P7PJP}Q]R3RFRBR?R<R9R7R6R4R3R3R2R2R5R1R&QrQ^QGQ2P|PnPi", "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_ObOgOoOuOwOwOwOwOwOwOwOwOwOwOwOwOwOvOtOqOmOiOeObO`O_" }, RS = { "WSV(T<RSQ+P-OPOCOAO@O@O@O@O@O@O?P!P:P8P;P.O}OlO[OJO<O7O?OFO5O+O:OoPdQgRmSWSbSkStS}T(T/T6T;T@TOTXT-RbQ>PYP4P+P(P+", "RpRiRGQeP[OGN>NmOePIPnQ+QNR&R>PCK}I+HiHWH^HbH_HeI!ICIYIEIBIuJXKLLOM^NGNtO1O>OKOWOeOsP#P1P?PMQ/Q?QSQhQeQVQRQ`QtR2", "RZRsSKT6T|UvW4XEY.YHYLYOYRYVYNZ7[x]e]e][]D])[d[L[N[Q[Q[J[-YrX6V*StR1PgOhO?OJOVOdOqO~P/P=PLP]QBQPQhR0R8R(QqQhQlQ{" }, RE = { "RASwV!X6Z5[l^)]R[QZpZWZEZ+YPXkYb^6_b___e_h_i_h_f_e_a_`_l_X^9[UYDVzTbRxQ]PwPwPwPwPwPwPwPwPwPwPwPwQbSiU~W]X{YrZNZl", 0, 0 }, RW = { "ErEOE&D`DKDIDODWDhDrDtDxDyDbDND,D{F~GMGnGVG?G&FhFLF*EpE}F=FmGCGzHJHiHvHzHwHvHtHrHpHmHkHhHfHdH`HbHWH*GPG1F{FqFnFt", "MgMFL|LRL1K|KxLgMFMZMVMPMOMmN,N&KtKHK/K4K*J~JxJvJwJ|K'K.K)K'K1KNL!L`M=MpN7N?NGNONVN]NbNgNlNoNyO%NiMzMIMFMRMdMmMq", "K4J*HmGhG2G%G.G[HNH}I!I#I$HlHVG3GvJJJnK5JuJVJ7ItITI+HnI%IGJ!JdKRLBM)M_N)NDNKNQNWN]NbNgNkNnNqNyO&NfM`LbLBL>LILRL^" }, LS = { "PtQ$Q8Q}QTQWQ6PhPiPhPrPlPlPlPqPpQ4Q9QFQKQEQ?Q9Q2Q,Q%P|PxPwPwQ/QiRZSESmSxSqScSRSAS3S'R{RvRtRvS9SIS]SrT)T:TDTFT=T/", "U}UtUhTCUmV4WVZZZr[2[|[K[I[?YzWeU'TJSvSDS*RzRxR~S.S>SMSWSQSES6S!RmRjRiRiReR_RVRORFR<R2R'QyQoQJQ@Q5Q)PzPoPfP_PZPY", "D)CqCUCvBQAo@6<G<D<0:o<3<J<T>+@HC)D&D|EmFIFzGFGjH*HCHWHgHnHfH`HjI(ITIoI~J>JcK*KMKpL3LPLlM'M>N-N?NRNgNzO/O>OHOLOL" }, LE = { "UeTqSxQ1RcRGT%XJX!WVW|WLW$X=XLX,VQWDX!X,X2X6X7X9X<XBXMXZX`XcXhXjXdXWXNXKXMXOXRXRXPXJXAX3X!WjVaV?UwUNU'TcTJT>TATL", 0, 0 }, LW = { "N4NmOFOwPIPsQ9QQQZQJQ@QUQcR7RoS#S1S$RgROR1QsQ]QLQ?Q5Q/Q,Q&PzPqPoPpPlPbPXPNPDP;P2P)P!OyOuOrOqOxO{P!P&P,P3P:PAPFPJ", "OWOYO[O_O_O_O`O`O_O]O[OYOVOQOMOTOaOeOiOlOlOiOgOeOcObOaOaO`O`O_O_O_O_O_O^O]O[OZOYOXOWOWOVOWOWOZOZO[O[O]O^O^O^O_O_", "P$P!OwOZOpOrOoOiOdO;N{NiNXNPNUO(OiP!PBPaPqPvPsPlPbPWPLPCP:P-OzOkOiO{P;PRPcPnPuPzP{PzPwPrPlPePEP?P:P4P,P#OwOmOcOX" }, RH = { "TnT^T6T!TZVYZN_saGaMaWa`acaFa/^EYyYyYyYyYzYzY{Y{[$]6]p]k])Z~YjXTWiWDW#VhVfVfVfWBW8V>TbRsQCPWPWPWPUPSPPPMPKPIPHPH", 0, "RAQtPsP!O^PERbUIUIUIUIUIUIUIUIOqO!O!O!O!N~N~N}N}N~O%O2OMOsP,OsO_O]OWOYOdOgOgOgOmO}P7PIPMPIPDPDPEPIPMPSPXP^PbPcPc" }, RK = { "CTCeD2DRC}BC@iA1B`BxBqBgB^B_C,GcNmNmNmNmNmNmNmNmLYI]G6EIDFD/D=E+FNGhHJHgHjHjHjGFF3EREgFjH1I8I8I:I>IDILISIYI_I`I`", 0, 0 }, RA = { "W>WBW<W*W*W)UVRuP,OwOyO~P'P1P%OOMKMKMKMKMKMJMJMIN:O5OsPMQ)QWR(R,QCPOP-P!O~O~O~PMQ_S4T]URUlUaUaU^UWUOUEU:U2U+U)U)", 0, "M_M|NgOJOdOAP5S{TlToTsTvTxTsTtOTO3O3O3O3O3O3O2O2O)O!O'O:OSOZOROYO`O^OYOUOSOSOSOQOJO:O!NpNnNrNrNqNmNiNdN_NZNWNVNV" }, LH = { "Z8ZzZ_Y'VpU%T$S'R:QxQxQxQsQPQ)P|Q,Q1Q1Q1Q1Q1Q1Q1Q1Q1Q1Q1Q1Q1Q[R[ScTUTvUHUqV7VRVaVcVXVCVCVCVCVCV?V6V(UuUeUUUKUGUG", 0, "P_P`P;O-N*MrMqMzN&N*N*N*N)N!N#N0N>NENENENENENENENENENENENENENFNCN3MwMhMXM^MtN9N^N|O3O<O<O<O<O<O;O8O6O3O1O/O.O.O." }, LK = { "H9FfE'DGE;G0HbJ/K?KpKpKpKpKrKsKpKhKfKfKfKfKfKfKfKfKfKfKfKfKfK-IqHRGPG*FBEyEhEkF$FHFsG@G@G@G@G@GBGGGOGXGcGkGrGtGt", 0, 0 }, LA = { "MLMxO^QdRrR`QvQ8PfPPPPPPPPPVP]PZPVPSPSPSPSPSPSPSPSPSPSPSPSPSPtQ^RMS,SDSCS7S$RhRKR/QwQnQnQnQnQnQnQoQpQqQrQsQsQsQs", 0, "OdOoOjOlPFPnPyPzPvPuPuPuPvPxPtPgPXPRPRPRPRPRPRPRPRPRPRPRPRPRPVP`PlPvP{PzPmPVP?P*OxOnOkOkOkOkOkOlOmOoOrOtOvOxOxOx" }, RT = { "O1POQpRfS+S,RtQ>P:O|P!P'P,PAP~R(SJSzT2TCTLTQTPTLTAT3T,T4TSTiTqThTGSfReQXPgPRP@P0P!OrOhO_OWOQOFO;OZPHPYPIP7P,P$O|", 0, 0 }, LT = { "HfH[HeJXI?I@HWHnHsHyI{I#HyI;IrJwLOLqM*M>MEMDM<M0M!LpLcLYL^LoM0MXN&NMN`N]NfNsO#O/O;ODOLOTOZObP$P-P5P=PGPOPTPTPLPE", 0, 0 } },
			roll = -1483, drop = "Y!XfW~VwU^T?S&Q|Q7P{P{P{PzPtPlPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgQ+Q|R~SrT6T6T6T6T6T6T6T6T6T6T6T6T6T3T-T#SuSjS`SYSVSV", ahead = "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O[OTOMOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJ", side = "O_OcOoO~P3PBPNPRPRPRPRPRPRPRPOPHPAP>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>", yaw = 0, } },
	},
	heavy = { id = "DaggerHeavyThrust", type = "thrust", f = { 30, 4, 26 }, pause = 16, zone = "mid", lunge = 1.4, gap = 2.93, fastest = 1,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,18,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60},
			pose = { R = { "OJOLOROZOeOqO|P*P4P=PBPEPEPDPDPDPDPDPDPDPEPEPEPEPFP@O~OOO%NkNdN^NYNVNVNVNVNVNVNVNVNVNVNVNWNZN`NgNnNwO!O+O3O:OAOFOIOJOJ", "N.N.N0N2N5N8N<NANGNMNTN]NdNiNkNkNkNkNkNiNcNXNLN>N1N-NRO1OkP-P4P:P>P@P?P>P<P;P:P9P8P7P6P5P2P*OzOkOXOEO0NyNfNSNDN8N1N.N.", "O_O_O_O_O_O^O[OZOWOUOSOQOPOOOOOOOOOOOOOOOPOQOSOTOVOXO]O`OaObObObObObObOaOaOaOaOaO`O`O`O`O`O`O`O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "NEN>NANKN[NoO'O;OMOZObO`O`O]OYOXOXO]OhOrP#P4PJPfQ(QIQbQtQwQLPUQAQQQkQZQRQPQOQMQIQBQ:Q/P~PqPfP^PVPQPMPIPFPDPAP>P9P3P)Oz", "PPPKP6OoO@NhN0MUM!LSL3L$KvKuKsKrKqKnKkKiKgKeKcKaK_K]KpLRM]OTR@R}SWT'TCTUT]TbTfThTiThTeTaTWTET-SkSGS!RWR0QfQAP}PaPJP:P2", "O_OaOfOmOvP$P.P9PBPJPOPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPOPGP:P$OaO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "PjPmPgPXPEP-OrOYODO3O)O)O)O+O-O.O.O+O!NxNnNaNON<N$MmMtN+NINzObO/O&NsO!O(O)O*O,O/O4O:OBOLOVO[O_O_O]OYOVOQOMOJOGOGOIOOOY", "P;PAPXQ!QRR.RiSFS}TLToT~U+U-U.U/U0U3U6U7U9U;U=U?UAU:TXS<Q^OULvL7K[K0JrJbJZJUJRJPJPJQJSJVJbJzK>KiL<LqMJN$NYO.OZP#P>PPPW", "O_O^OZOVOPOJOCO=O7O3O/O.O.O.O.O.O.O.O.O.O.O.O.O.O.O.O/O5O=OJO^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "NZN(MpMoMnMlMjMsN,NJNkO)O:O9O5O3O<O0O#NxNpNfN[NRNINENSNkN6M(N1NCMvMrM3LkLTL>L*KvKgKYKLK?K>KUL%LbMMN@O3P#PiQJR#RLRbRZR@", "Q5Q/Q5Q?QHQPQUQaQ{RES1TFV#W4WqXIYDYHYTY`YnZ#Z:ZTZs[(ZGYdV2R)SdS<RLQcQIQ9Q0Q*Q&Q#P~P~P~Q!Q#Q$Q&Q)Q.Q6Q@QNQ^QjQqQvQzQ}Q~", "QTQbRJSJTRUbVnWoXeYWZ2Za[:[j]*]F]v]i]W]K]:]%[h[H[&ZfZ|[FXyX$U%Q;PBOcOJO@O@OBODOHONOWOcOqP$P5PDPQP[PaPaPaPcP_PYPTPWPgP}" }, RE = { "[a]=]p^(^-]|]Y[xZwYaX>VeTsSPRcQ{PwPwPwPwPwPwPwPwPwPwPwPwV?[eZHY<YfYYYnYjYYYSYQYQYUY]YjY}Z-Z)YsYSY+XYX'WQVyVBUkUCU3UIU}", 0, 0 }, RW = { "HEH8G@FIEeE?E6EKF%G+H;HAEjAq@F?Q>8?#?U?f?q?v?u?o?d?O>w>.>M>j>H@dALB4BrCECiD&D?DTDdDjDiD_DUDWDdDwE3EPEsF=FkG>GoH<H]HrHx", "NpNiNONeO0OkPYQdS.TcU~W3X2X>X)WfVnV~W!VxVmV]VGV-UkUJU2T<T$ShO>L?L4LSLKLILGLBL7L+K|KqKgK^K[KfK{L<L`M)MPMwN@NiO3OTOhOeOQ", "NiN^MjMdNRPHReTRU>U.TETYWC[F]t^n`9_K^v^f^^^[^b^p_(_G`*a2a$`udRh{j%jyl3m6m}nRo%oHo^oeo_oJo<oCo^p0ptqpr}t6uFvGw1w_wtwqw_" }, LS = { "TNTMTGT<T-S{SlSaSWSPSISCS=S8S5S8S?SXSmSdSLS-RoRdRuSIT<UDVLVsUjUXSFS%R^R<QvQQP|OwO>NJMYLkL#K@JjJFJ3J,J*J%IvIhIbI~JSK'KW", "POPUPcPvQ1QMQjR'R>RORYR]R[RVRORIRAR3R&R!Q~Q~Q~QyQfQ<P[OgNcMeM6LcM-M-M4M=MHMXMqNONYNmO$O;OUOuP9P[Q!QFQjR0RPRoS*S6S9S6S.", "O7O.NzNaNBM~M_MBM+LyLpLkLkLkLkLiLeLWLGL>L4L,L%KwKeKTKUKvLNLyLtLuKqKdKoKzL)L6LDLMLWLAL.KxKjKdKfKpL$L7LJLXLdLnLxM(M5MAMK" }, LE = { "V&V-V0V1V0V+V$UxUqUoUvV%V6VHVXVcVgV^VOVYVqW-W<W7VwVBUOTHSMSFU-UBX>XAX8X$WeWEW3WYWNWbWpWxWvWiWLW%VRV%UbUYUlV6ViV}W$W0WC", 0, 0 }, LW = { "PvPuPtPrPpPmPjPjPkPoPwP}Q&Q+Q.Q0Q2Q2Q2Q5Q9Q<Q<Q:Q9Q=Q;Q2Q!PrPvPiP[OrO6NjNIN/MxMfMZMQMLMHMHMNMZMpN3N]O2OkPKQ.QlR-RERVRa", "O_O_O_O_O_O_O_O_O_O_O_O_O_O`O`O`O`O`O_O_O`O`O`O`O`O`O`O`O`O_O_O_O`OcOgOiOkOmOoOnOnOlOjOgOdOaO_O_O`OaOaOaO_O^O^O]O]O^O_", "OUOPOKOEO@O<O9O9O=OEORO`OmOwO}O|OxOmOgOjOpOuOyOzOzO{O{OzOvOmOdOAO#N}N~N~N|NyNxO!O$O,O5OAOMOWO^O^OYOROLOIOKOOOUOOOQOWOa" }, RH = { "R'Q~R6R/QuQOPyP:OMNYMbMGM?M;M9M9M9M8M7M.LgL:KhK8J~K&JxJbJJJ6J)I|IrIkIhIhIiIiIjIjIkIkIlIlIoIYIQIcJ=K!KlN#O{Q4QvR3R*R'R'", 0, "PMPFPIP^P|Q@Q]QoQuQoQ_QGQ,PwPqPqPqPqPqPyQ7Q`R0R_S%S2RwRLQ~QhQfQeQeQgQkQnQrQvQyQ|R!R$R'R)R.R8RCRMRQRORBR<R.QaQ,P_PMPMPM" }, RK = { "HDHGG]GEGKGlHHI;J@KVLzM7M9M:M;M;M<M=M?M;MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAJqHkGoGVGkH<HDHD", 0, 0 }, RA = { "TfTgT}U'U$TvTdTOT7SySUSGSQSWSYSYSZS]S_S`SSS>RzRQR6R;RdSBSzTBTTTeTqTzT~T~T~T~T~T~T~T~T~T~T{TwTnTrU4URUiVAV9UvUPU+TlTfTf", 0, "NoNwNvNfNKN-MpM_MYMcMzN6NQNcNiNiNiNiNjNbNJN*MgMLM6M*M>MiN<NXNaNhNmNoNoNmNlNjNiNgNfNeNcNbN^N_NYNJN-MnMZM-M,MXN5N_NpNoNo" }, LH = { "UIUCU2TtTOS~SCRWQMQIQLQFQKQQQTQTQSQSQSQCPuPxQLR8S#SiTeV!WtXpY<Y`Y|Z3Z;Z<Z<Z<Z<Z<Z<Z<Z<Z<Z6Z'YlYxYsYcYDXuX=WZVwV:UhUIUI", 0, "O(N~NkNON/MlMNM6M#LXL3KqKZKMKHKHKIKIKJKPKSK;K7KOL)LvN#O%O^P%P5PDPQP[PbPgPkPpPtPwP{P~Q%Q'Q'P|PpPePRP;O}ObOIO7O,O'O&O(O(" }, LK = { "GwG|H-HGHoIIJ9KDM'M(M&M<MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAL>J:ISI0HoHVHEH=H<H<H<H<H<H<H<H<H=H@HHHVH0GfG<FvF^FTF[FqG2GUGwGw", 0, 0 }, LA = { "QoQnQiQ`QNQ5PoPAO`NwN,MALmLMLBLCLDLGLLLqMrMmM3LNKyKYKiLmMJMKMMMNMNMNMNMOMOMOMOMOMOMOMOMNMPMSMXM[MvNDNzOXP6PlQ:QXQkQoQo", 0, "O|P$P3PIPfQ*QMQsR<RbS'SESVSaSeSeSdSdSdScSlT$SvSGR`QnPlO|O^OYOYO]O`ObOcOcOcOcOcObObObObObO`O]OWOXOXOVOVOWO^OfOoOvO{O|O|" }, RT = { "OpOlO[O@O$NcNAMyMJLrL8KZJ~J_JSJGI}J<JLJOJPJMJGJ=J/IzIgIIJ]L?MHMzM_M>MAMHMRM_MkMwN&N0N8N?NCNFNHNKNPNXNcNrO&O2O:O@OLOdP$", 0, 0 }, LT = { "O3O1O,O'O#O#O(O2O>OJOTOYO[OZOXOTOOOEO=O<O?OGOROXORO=O!O#OLOKNCM~LuLaLiLtM%M6MGM`MjMqMzN(N6NGN[NrO.OJOiP*PEPZPjPqPqPiPZ", 0, 0 } },
			roll = 0, drop = "SVSRSIS:S'RpRYRER2R!QtQoQoQoQpQqQrQtQyQ{Q~R%R(R-R1RGSDThV/W/W_X,XOXiXuXuXuXuXuXuXuXuXuXuXnXYX:WpWAVlV7U`U-T[T4SrS^SVSV", ahead = "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_OeOyP:P`Q,QUQ|R@RWRcRcRcRcRcRcRcRcRcRcRcRcRcRcRcRcRcRcRcRcRcRcRcRcRcRcRcRcRcRcRc", side = "O_ObOkOyP.PBPYPqQ+QBQVQiQwR#R&R&R&R&R&R!QtQbQKQ2PvP^PHP8P/P+P(P%P#O}OzOxOvOsOqOoOnOlOjOiOgOfOeOdOcObOaOaO`O`O_O_O_O_O_", yaw = 0, } },
	skill = { id = "DaggerCriticalSlip", type = "thrust", f = { 36, 15, 36 }, pause = 18, zone = "mid", lunge = 4.12, gap = 2.95, fastest = 1.111, windows = { { 0, 4 }, { 11, 15 } }, rehit = 7,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,22,25,27,29,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,56,59,62,64,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83,84,85,87},
			pose = { R = { "OKOJOJOHOGOEOCOAO?O<O:O8O6O4O2O1O0O/O/O/O/O/O/O/O/O/O-O)O&O#O!O!O!O!O!O!O$O(O,O-O(NuNrNoNmNlNlNlNlNlNlNlNmNoNqNsNvNyN}O$O(O,O0O4O8O<O@OCOEOHOIOJOK", 0, "OdOdOdOeOeOfOfOgOhOiOjOkOlOmOnOoOpOpOpOpOpOpOpOpOpOpOnOkOfOaO_O_O_O_O_O_OaOfOiOiOfOWOUOTOSOSOSOSOSOSOSOSOTOUOVOXOYO[O]O_O`ObOcOcOdOdOdOdOdOdOdOdOd" }, W = { "NmNlNlNlNkNiNhNfNdNaN[NYNVNSNPNKNGNBN=N:N7N>NHNUNeNlNsNqNiNqNgNgNVNLN8N4N0N)M}N(N<N8N2N>NCN:N7N/N)N'N(N)N*N,N.N0N2N5N8N;N>NANDNFNINLNNNONQNRNSNTNS", "O{P$P&P&P!OzOrOhO^OQOGO5O,O.O5O7O6O6O:O>OJOSOVOUOPOKOIP4QKR.RnRXR_RWRTRMRDR:R&OZNKQIR_RbReRbRaRYRSRPRPRPRMRHRAR8R.R#QsQfQWQIQ:Q,PzPmP`PSPHP?P7P2P.", 0 }, N = { "PLPLPMPNPPPRPUPXP]PaPfPiPnPqPuPzP~Q&Q)Q,Q.Q(P~PtPiPdP_PcPkPgPoPoP{Q&Q5Q7Q9Q<Q?Q9Q.Q<QDQ=Q:QBQDQKQOQPQPQOQMQJQGQCQ?Q;Q6Q1Q,Q&P~PyPtPpPkPhPePbP`P_P_", "PjPePdPgPmPvQ$Q1Q?QOQ]QrR!R#Q~R!R%R&R#Q|QqQiQfQgQlQpQYPEN`MVLgL{LuL|L~M(MFM}NXPuQPMIL5L-L'L(L(L/L5L8L7L9L?LILWLiL|M5MMMhN%N@N[NwO4OMOeO{P1PAPMPVP[", 0 }, RS = { "SoSzT)T5TCTQTcTvU0U.U3V-WCWsWyWtWrWsWwW}X%WzWmW]WGW<W/StRFR;R`SYSrT-S$S0SiTsV)TeT/S[T9TUTGT]TST1SjSMS>S6S*RwRdRNR9R%QnQ]QMQAQ8Q1Q,Q*Q)Q)Q)Q)Q(Q&Py", "OXOjP!P;PXPzQAQjR:RYS#SpTRTvU5UPUkV$V5VDVrWEWlX=XuY7YMWqTZTRSlT[TFT7SSS.RzRzS#S6RpRIQ[R$QuQbQTQ5PwP_POPHPAP;P5P/P*P%O}OyOuOrOoOkOiOfObO_OYOTOMOEO/", "Q3QGQYQjQyR)R3R9R9RMRVR!QWQOQNQOQSQ[QjQ|RZSBSrTETsU-UOWpXFWkV9SrSkS(S!RmRcRLR(QVQoR0SIRSRIR`RbRdRbR]RXRURNRER9R+QyQjQ[QOQDQ=Q7Q4Q3Q3Q5Q7Q:Q>QCQIQW" }, RE = { "X)W}WoW]WEW(VaV5U]UVU@SWQkQ*PwPwPwPwPwPwPwPwPwPwPwPwPwU|Y*XfYRXqXdXoZ6Z7YcX[WHV|WgXRZSZPZWZIZPZbZs[#[+[/[3[8[=[A[E[F[E[A[;[3[(ZyZkZ[ZLZ>Z1Z'Y}Y}Z0", 0, 0 }, RW = { "FmFhFdFcFdFgFmFuG#G#G(GXH&H7H=H?H?H>H=H;H8H5H4H4H5H7H?E<CYCQCUE+E>EOE)D{DzD~E&FgFtFwCWDCD`D]DhE6EdF(F2F6F<FEFNFXFcFmFvG#G+G3G;GDGMGWGbGlGvH!H*H0H3", "O.O7O7O0O#NnNYNDN2MoMYN#NWN_NEN)MqMcM_MaMjMnMiM]MLMCM5K#JiK6KHJtJ^J}K5KoLNM3MvM{M#L(J{JjJaJFJ@J/I~IwIuIvI{J%J/J<JLJ_JtK.KFK_KwL2LILaLvM,M=MLMXMaMh", "NaNpNoNaNGN(MfMHM7LgLOMGNCNQN9MzMeMWMRMSMZM]MVMKM<M5M/H&E[EMERGhG{H@GoGtH3HnIqL7KTJnEWFcG+G#G0GdH;HaHmHqHzI)I7IHIZIoJ'J=JUJnK+KGKdL$L@L]LuM.M@MLMU" }, LS = { "SSS=RxRMQ}Q]QKQ?Q4P~P`P@P!OgOZO^OrP3PRPkQ1QMQjR5RuSESzTST|U*U.UDV*V8VIVuW4W^X;Y$Y-X;WYWQWHWBWIW`WoWiWWWEWUV[V,U|U^UDU0T~TuTpTmTlTkTjTiTgTcT[TRTFT0", "P^PcPkPxQ,QCQ]QzR=RdS3SdT6T]TxU+U,T|ThTQSpS0RdR=QuQ[Q7PhP;OyOjOaO^OaOaOWO`OrP.P@P9OzO]OSOSOOOOOMOJOHOJOMOPOcOlOfOlOsOyP#P*P1P9PAPIPQPYPaPhPmPqPsPr", "N~NyNoNbNSNHN<N/M~MpMfM`MYMRMHMAM8M/M)M*MEMcMqMzN)N>NaO+OPOeOjOnOpOjOgOoOdOPO5N~O'OAO]OdOcOfOeOcObO`O[OWOSO?O5O=O7O2O,O(O%O!N|NyNwNtNqNoNmNkNjNjNm" }, LE = { "V=VZW)W_X7XWX`XaX[XZXaX^XSX?X$WbWCW(VvVwWIWsWwWdW.VaV.UQU*U+U=U>TeTtU$TfTUT3SSRfR_S^TTTVT`TqTmTYTHTOTdTyT`UqVRV`W%W>WNWSWNWBW0VwV_VGV0UyUjU_UZU[Uc", 0, 0 }, LW = { "PmPoPrPvPzPnPgPcP`P_PYPXP`PlPyQ)Q4Q<QEQMQUQNQEQ<Q4Q-Q%Q$Q*Q.Q:Q?QHQLQPQPQRQSQTQFQ0Q6Q8Q0Q(P{PqP^PVPTPUPUPVPWPXPYPYPYPVPRPLPFP@P:P5P2P0P/P0P2P5P8P@", "O_O_O_O_O`O_O_O_O_O_O_O_O_O_O_O`O`O`OaOcOfOfOeOdOcObOaOaObOaOaOaO`O_O_O^O^O^O^O`O`O`O`O`O_O_O_O_O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O^O^O^O^", "OQOYOfOuP&P%O}OsOdO]O]OeOpOvOxOxOyO}P1PBPiPvPtPnPfPgPhPfPaPIP7P$OwOfO]OVONOLOPOqP(P!OvOmO_OQOGO8O<OEOLOOOQOUOWOZO]O_OaOdOeOfOfOfOfOeOfOgOiOkOnOqOv" }, RH = { "R'R)R'QrR<T_VRWFWHWQWlW;VnXZY?W~Z8TwQ0Q1Q3Q5Q6Q6Q7Q6PyPLO}LQJAIkIkIkIkIkIjIfIfIgIhJ7J?JDJGJJJKJKJKJKJKJKJKJLJLJMJOJ8J-JMK@LCORQAR2RbS1SWSxT4TFTQTU", 0, "PMPNPsQsS6S]QIN:MPO5QJRvSSSmSNS.UITHQ_Q`QdQgQiQjQjQiQIPpP9OoOlOtOtOtOtOtP-P]Q(Q/P_O=O5O0O-O,O+O+O+O+O+O,O/O5O<ODONOYOhOxP*P7PIPRPRPSPPPKPDP=P6P2P0" }, RK = { "HDH@HCHrHlF^E1EbFlFfG6J-MAMAMAMAExDEFJFFF<F4F0F-F,F-FDFtGPL1MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAIIH'GpG]GPGKGKGOGTGYG[", 0, 0 }, RA = { "TfThTeTASMRfRyQlPrQ)P7MYI0E$D0H(NtToWnWqWyW~X$X&X'X(X/X3X+VyU%THTHTHTHTHTGTJTVTYTIT)T%T#T!S~S}S}S}S}S}S}S{SySvSrSmSlSiT.TpUJV<UuUAT}TYT5SoSPS7S'R~", 0, "NoNoNLMPL>LmNdP)PAOdN|N<MlNgO2NOOkL8MPMNMKMHMFMEMDMEMfNBN~ONOWOTOTOTOTOTOFO*NpNkO)OyO~P%P(P)P*P*P*P*P*P)P&P#OzOtOmOeO[OOO@O0NqNhNkNmNrNyO$O,O2O6O8" }, LH = { "UIV.VbW&W/V~VhV_VkVxVqW{Y9Z0Z2YGYNYbYkYpZ!Z-Z3Z7Z9Z9Z$Y_Y;Y0VsTATATATATAT%SMS$RzSFT7SoSMS@SASBSASASASAS?S9S/S!RnR[RFR0Q}Q{R&R5RJS.SiTATlU+U8U6U&U(", 0, "O(NMMFLLKjK?K!JkJdK&LxN{N*KEItItJLJeJ^JZJPJHJDJAJ?JAJwKsLmLKK9KqKqKqKqKqL!L=LULYLBL=LHLPLSLTLULULULULULVLYL_LeLmLvM#M.M8M?MDMFMFM3M3MBM^M~N>NSN]N[" }, LK = { "GwG2G3G[H?I'IQIGHXG:EOCrCgD`F=GRG6F{FuFqFgF_FZFXFVFWFoGBH%F=DrEGEGEGEGEGELELEGEFEPF?F]FvG%G'G)G)G)G)G)G*G.G5G>GIGVGeGvH&H+H*H%G}G.FWF9F2FBFdG3GeGh", 0, 0 }, LA = { "QoQVPhOhNoN0MuN/N~PLRnS3QvP;NsNANhNsNtNtNtNuNuNuNuNuNjNSN6P&S4U:U:U:U:U:UVV6VjVrV;TcTsU%U)U'U&U%U%U%U%U&U)U-U2U8U>UDUIUJUDU9U)TrTbTIT,ShSCR{RZRER?", 0, "O|P7P[PrQ'Q>QVQeQaQMPiOfO`ODOBO|OsOdO^OYOOOGOBO?O=O>OPOhOxP*QbRZRZRZRZRZRWRLR>R;RJRIRNRRRTRSRSRSRSRSRSRRRPRMRHRBR;R3R)Q|QtQmQhQdQiQ[QBQ#PdPMP@P<P=" }, RT = { "RcRTRORQRZRgRvS%S(SJSQR:PrP5P+P2P7P:P7P3P+P7PKPbPuP{P|T5SnQpPXOiP=OrO^OHOPO_OIO_P4PjQtQ2Q/QjQwR;RQR^RcRdRbR_RYRURPRLRJRHRHRJRNRRRWR_RfRmRuR}S)S1SB", 0, 0 }, LT = { "O4O'NvNkNfNjNtO%O5OJOdP#P?PVPiPuP{PyPrPgPAOwO`OLOBOCOEO<O*NkNSN[O)O&O)O=OOOsPKQ*P~OwOAO;O3O-O1O@OMOIO<O0O>N_N@N9N)M{MuMuMyN%N0N>NMN]NmN{O+O5O=OAOE", 0, 0 } },
			roll = 0, drop = "SVSYSdStT+TDTaU#UCUeV*VKVlW-WHWaWtX&X.X3XAXLXRXVXWXWXHX,WgWIW;W:W:W:W:W:W:WHW_WcWFV9V,V'V#U}U{U{U{U{U{UzUvUpUhU^URUEU8U*TxTiTYTJT<T/T!StSjSbS[SWSV", ahead = "O_O_OeOwP6PYQ%QQR!RNS*SuTnUjVaWIWyX.X.X.X.X.X.X.X.X.X.X.X.X8XLXVXVXVXVXVXVXVXVXVXVXWXYX[X]X]X]X]X]X]X]X]X]X]X]X]X]X]X]X[XZXYXWXUXSXPXNXLXJXHXGXFXE", side = "O_O_OQO.NVMsM+L>KTJsJ3IGHWGiG$FIF$EsEsEsEsEsEsEsEsEsEsEsEsFYG|HcHcHcHcHcHcHcHcHcHdHmHzI)I.I.I.I.I.I.I.I.I.I.I.I.I.I.I.I+I%HxHkH[HKH:H*GvGhGZGPGIGG", yaw = "NuNuNqNhNYNGN2MyMaMIM+L_L0K]K.JeJJJ@J@J@J@J@J@J@J@J@JMJgK'K9K9K4K4K4K4K4K(JlJWJTJlKRKVKYK[K]K]K]K]K]K]K]KZKWKSKNKHKBK;K4K,K%JzJsJlJeJ_JXJTJPJMJKJJ", } },
}
]==] })
table.insert(NEW, { path = "ReplicatedStorage.WeaponStyles.Bo", source = [==[
-- Elysium: the Bo's own way to fight (light chain, heavy, critical), cut out of the approved films.
-- Made by tools/animlab/styles_bake.py: do not edit. Movesets lays it over the moveset of the same name.
return {
	guard = { R = { 0, -20, 0 }, W = { -13.5, -33.3, -0 }, N = { 10.1, 49, 0 }, RS = { 77.8, 33.8, -10.1 }, RT = { 10, 0, 0 }, RE = { 11.6, -0, -0 }, RW = { -28.3, 26.5, 4.6 }, LS = { 68.1, 2.6, -2.1 }, LT = { -42.7, -0, -0 }, LE = { 73.4, -0, 0 }, LW = { 17, 71.6, -34.9 }, RH = { 12.1, -0, 14.6 }, RK = { -52.1, 0, 0 }, RA = { 39.6, 0, -14.3 }, LH = { 45.4, -0, -7 }, LK = { -59.8, 0, -0 }, LA = { 14.2, -0, 4.9 } },
	light = {
		{ id = "BoLongEnd", type = "blunt", f = { 28, 3, 8 }, pause = 18, zone = "mid", lunge = 1.8, gap = 3, fastest = 1.083,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,15,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39},
			pose = { R = { "O_O`OdOhOnOsOwOzO{O{O{O{O{O{O{O{O{O{OwOlO^OMO@O7O6O6O5O6O6O6O6O6O6O6O6", "MNMNMNMOMQMTMYMaMkMtMxMxMxMxMvMsMnMhMoN/NZO0OcP0PMPjQ%Q5Q6Q/Q(Q#P|P{P{", "O_O_O_O_O^O]OZOYOXOXOWOWOWOWOXOXOXOXOYO]O_OaOcOcOcOcObOaOaO`O`O_O_O_O_" }, W = { "N3NKNXNtO3OPOlP$P-P0P2P5P<P2P-P,P,P/P8PBPFPCO|OoOKN*MhMLMCM<M7M7M;MEMS", "L%KjKLJzJCIhI1HcHHH9H-H$GxGsGpGlGhGcG[GXGlH0I!J-KTMXN+NJO(OUOuP%P.P;PJ", "O_OcOmO{P/P@PNPXP]P]P]P]P]P]P]P]P]P]P]P[PVPNPDP3OyO`O_O_O_O_O_O_O_O_O_" }, N = { "PhPTPHP0OtOYOAO/O'O%O#N~NyO$O'O)O(O%O#O#O,O:O`OpP.Q0QGQ]QcQiQlQlQiQbQW", "T}U9U]V8VxW]X=XBXBXBXBXBXBXBXBXBXBXBXBXBXBWkVJTxS:Q%P6OaO!NTN8N+N#MuMf", "O_O]OVOMOCO9O0O*O(O(O(O(O(O(O(O(O(O)O(O(O,O1O7OAONO^O_O_O_O_O_O_O_O_O_" }, RS = { "X,W-VqV{VeXDY%YTYnYzZ%Z*Z*Z/Z1Z0Z.Z*Z)Z+XwVpTkTKT<VTVyW>VyVaVOVCV=V>VF", "S@S#RoRqRsS9SISZSnS~T.T8TXTsT}U*U4U?UFUBTySYQ^PrP|QdQ{QlQ{R8RPRiRxR}Rs", "NUO+OOO^OmOWOUOSONOLONOROpP)P/P6P=PCPOPfQCRwU)UrULTsThU/U2U,U*U*U5UNU{" }, RE = { "PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwRTVWZs[*[XZ$YTYbYnYgY]YPYQY[Yq", 0, 0 }, RW = { "LWNDOAOQObM3K^JQIxIbIOICI:I:I9I5I.H~HfH?GIEUDgE=ElD6C|D<DSDoE(E9E@E=E3", "RSQhQ#PDO0NrNuO4OHOWOcOfOXOWOXOYO^OcOcOYNfMzMOL>M2OGO+LiLlL|M4MIMWMWMH", "P0OMO:OIOoOZOHOHOOOYObOeOYOXOYOZO^OcOcOXN<K#HVHcJ>LKH#G!GUH;H~I^I~IxIO" }, LS = { "W'W#WcX~Z5Zq[([&Z}ZwZtZqZjZlZnZoZpZqZqZlZcZUZIZNZ]ZIZ5ZWZLZEZ@Z<Z9Z5Z0", "OyOWNfMnM9M(M)M2M9M>MAM@M0M)M'M&M$M!L{LpLYL;KtKcKjKvL$L1L*L)L(L*L)L(L-", "OIO[P@Q+QSQYQMQ:Q)PyPnPfPWPJPEP@P<P8P6P;PLPeQ(Q4Q(PuPfPUPYPWPUPQPPPNPH" }, LE = { "W]W?UiS_Q~Q2PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPw", 0, 0 }, LW = { "QPQIP*NgMaLdKaK)JjJYJLJ@J7J1J/J1J9JHJUJYJJJ<J+J(LLLrMILcLxM6MSMnN#M{M_", "WJViU_T,RyRdS3StTLThTyU%TyT~U%U*U.U4U:U?UDUNUlT^U(UlVQUGUAU?UDUNU]UmU~", "KrL&MJNfOSP*PdQ:Q`QuR'R4R9R@RCRCR=R2R(R'R5RDR[R=PPP6OjPAP0OxOaOJO<O?OV" }, RH = { "P|QZQ~R2R0QvQOQ9Q$PqPkPlPrPsPFQFSXUnVoVDUQUUU>V#V6V@VBV>V4V%UrUbUUUPUP", 0, "Q8QVQ|R?RKR=QnQ1PWP0P!P!P!P$P4Q6QzQPP,O4NmN[O,OYP(PXQ-QWQvR,R;RFRMRORO" }, RK = { "I~HlHEHHHfI0ISICI;I@IBI@I4I)IIGtFGF$GIJQMAMAM2KhK7JqJZJUJeK%KEKeK|L(L(", 0, 0 }, RA = { "S{T1S}S^SBS=SUT&TCTOTSTTT[TeTqT}SxR+OrMMK1K*LlM[MyN3NCNHN?N,MvMdMWMRMR", 0, "N+MqMRM;M3M?MgNCNwO?OMOMOMOKO;N@N%NsOZOxP0P8O|OaOJO3NyNdNQNBN4N)M}MzMz" }, LH = { "TXTRTBT&SUSqS~T+T0T-S|SaShSnSZS)R0PqO:M=LWL7L,L2L5L5L4L0L*L6LlOWQMRbS%", 0, "NuNhNFMvMCLfLPLXLyMLN$NBNAN@NNNqOFP%PQPaPdPWPEP9P9P<PCPPPgPvPkPUO~O=N~" }, LK = { "I0I2I;ITJ+IPI/HoH[HWHiI7I+HxH`HGHNI1JVM%MAMAMAMAMAMAMAMAMAMAMAI[GuG>GH", 0, 0 }, LA = { "Q4Q5Q6Q/PxPiPfPuQ1QKQ_QaQfQpR@S0T%T`TtTQT%SdSWSbSjSnSoSkS`T1U&U|UqU=Tw", 0, "P3P=PWQ!QRQyR(Q|QeQDQ!PmPmPmPdPNP&OJNxNhNfNpO$O0O2O2O/O&NsNfNiNqOIP)PA" }, RT = { "PgQsR:QmQ^PfP9OqOUO=O+N~NxNzN}O#O(O0OAO_QTSpU1UpV)VgVjY2Y&XlXQX8X*X+XB", 0, 0 }, LT = { "K#K.L4M[N_O(O#NsNRN<N0N*N8N,N(N)N2NCN_O#O;OFNqOGOoP7P]Q=Q@QAQ>Q5Q'PrP_", 0, 0 } },
			roll = "U)U9UHUVUcUmUvU}V&V)V*V*V*V*V*V*V*V*V*V*V*V*V*V*TRV:U.U.U.U-U*U%T{TrTh", drop = "RcRcRcRcRcRcRcRcRcRcRdReRoRzR~S&S+S0S7SCSQSaSoSzT$T)T.T2T5T6T6T6T6T6T6", ahead = "O_O_O_O_O_O_O_O_O_O_O_O_O_OaOrP5PbQ7QnRDRtS;SQSVSVSVSVSVSVSVSVSVSVSVSV", side = "O_OeOvP2POPqQ5QRQlQ}R&R&R&R&R#QzQqQgQZQMQ@Q3Q'PyPlP^PMP>P/O}OqOhOaO_O_", yaw = 0, } },
		{ id = "BoShortEnd", type = "strike", src = "Butt", f = { 15, 3, 8 }, pause = 7, zone = "high", lunge = 0.7, gap = 3, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26},
			pose = { R = { "O6O7O;O?OEOKOOOSOTOTOTOSONOIODO@O@O@O@O@O@O@O@O@O@O@O@", "P{PoPPP$OONyNLN+MzMxMuN1N~P)Q,QjQrQmQfQ_Q[Q[QZQZQZQZQZ", "O_O_O_O_O`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "MSMhN#N>NMNoNzO$O*O4O@OKOWOcO}P3P8POP`PePiPlPnPoPnPmPj", "PJPFP)OONdN#MSLkLSLIL7KzKfKtLMMdO?QJR)RIR]RiRqRsRuRyS!", "O_O]OXOQOJOCO<O8O6O6O6O6O7O:O>OFOPO^O_O_O_O_O_O_O_O_O_" }, N = { "QWQFQ2PwPhPIP>P6P1P)O}OvOpOlO[OOOLO:O/O+O(O&O$O$O$O%O'", "MfMvNSOUPoR#RyS|T?TITZTXS}RnQ>OSM|L(KTK;K,J~JwJuJsJpJj", "O_O`OcOgOkOoOsOvOwOwOwOwOvOuOrOmOgO_O_O_O_O_O_O_O_O_O_" }, RS = { "VFVUVZVLV0V.VeW]XVY*Y'Y'Y5YKWbU-UYVSWHX-W~WwWyX)XFXZXT", "RsR|S*SDT'U-V=WCX:XxY>YWYjYiYUWlW<W#VeW/V}VlVYVHV3UxU`", "U{V:VVVbVEU^ToT3SeSRS[SpT1TeUPWvWxWTW5V3UlUKU.TpTYTIT;" }, RE = { "YqYNXaWDUSSYR,Q=PxPwPwPwPwPwPwV=VjUdT^TZTGT4SzS[S/RmRm", 0, 0 }, RW = { "E3F'G^IbKhM7N%N5MvM0M)LiKXJ%KMJQJuLlO7N'NONoO3O_PJQDR'", "MHM'LnM0NGP=R4SbTmUBUOUdUhUTTBOYPZRMT+V!V-V8VGVZVyW0W,", "IOJDKcM8NSO.O7O7OIO|P&P>Q>RZQ,O[P*OdNTO7NqNSN5MiL}L%KD" }, LS = { "Z0YdXaWFUvT[T+TOUCV>VhVjV_VnTGVjX]Z_[!ZtZpZ}[7[N[a[NZo", "L-LMLxMKN*N{O}P|QqRKRkR|S#R0P7MxM<LdLGLML%K_KDK2K%J~K&", "PHP'OVO%NCMIL9K#I}IGI+HwHnI_K]M~NZO/OHO?OdP%P:PHPQPRPK" }, LE = { "PwQAR[TGViYD[d^M_g`4`5`5`5^MZfUsUYU@SsTQTET%S_SDS3SQTP", 0, 0 }, LW = { "M_NMOqQMRlSWT*TaUNV{XAY'Y:ZLXCVlR0P|QVQrQ/PWP1OuOgO^OQ", "U~VIVhVmVSV+UgUYUZUfU[UVU1U'V!WRUuSUS}TzT5SCROQdQ(PwQ1", "OVNnMPK}JkJ.IcI(H-F?D`CkCKA~DaFJKaMQLrL4M,MrNKNrO/O6O1" }, RH = { "UPUYUATpT:StT5TVV%W@WjWBVSVAVVVFV8V-U~UtUlUhUfUeUdUdUd", 0, "ROSZTJTjTMSERBR8SNS8QtPcP<PCQ=QtR!R!Q~Q}Q~R$R'R)R*R+R+" }, RK = { "L(KgK$J%HsGbFvF`FEFhG}I}KoKSItIRI`IsJ+J>JLJRJUJWJXJYJY", 0, 0 }, RA = { "MRM0M_NuPmRxScSVQpP:NmMGLWM=NeO5O4O,O!NvNpNmNlNjNjNiNi", 0, "MzM@LfL9L-LeMYMlMaNJO#O:OAO>NxN]NSNNNKNINFNBN@N?N>N=N=" }, LH = { "S%S+S6S=SdSsT.T`TwTOS`RlR)QPQ8QAQ=Q2Q&PyPrQ<QtRRS&S?S<", 0, "N~NoNGMlKkJgJQJ~LLMoNdOVO|OxOaOOOUOaOkOtO{OsOONwN?MwMo" }, LK = { "GHGDG<G;G8GhGnG3FMF7F9FYG0GgH0H;HGHWHiHxI&H@GfGGGGGbH'", 0, 0 }, LA = { "TwTtTjTYSDR+Q[R'S2T6U-UbUuUzUpU_UVUQULUGUDUQUJU,TWT'Sk", 0, "PAPLPlQ:RhSESCRhQfPyPFOcO@OGOcOwOrOgO]OROKOTOwPJPxQ8Q@" }, RT = { "XBXqY*XhWKUFSHQ{PwPGPBP5O}OhPCU2T~SRQsP2OeO;NoNEMtMTMW", 0, 0 }, LT = { "P_P0OMNZMPL-JXI#GmGTGVGXFlG(I(KxL~MdM_LwMBMwNQO&OOOQO2", 0, 0 } },
			roll = "ThT[TNT?T0S|SjSVSCS/RwRbRLR6Q~QhQQQ<Q'PoPZPGP4P!OoO_OO", drop = "T6T9TCTOT_TnT{U'U*U*U*U&TvTdTPT?T3T)S|SsSmSkSkSkSkSkSk", ahead = "O_O[OROFO:O.O%O!O*OAOdP.PTPuQ-Q2Q2Q2Q2Q2Q2Q2Q2Q2Q2Q2Q2", side = "O_OfOwP1PKPcPtP{PxPmP_PLP:P*O|OvOrOnOkOhOeOcOaO`O_O_O_", yaw = 0, } },
		{ id = "BoOverTheTop", type = "blunt", f = { 15, 4, 18 }, pause = 7, zone = "high", lunge = 0.1, gap = 3, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37},
			pose = { R = { "O@OCOLOYOiOxP(P1P4P4P4P.OxO^OBO-O!N|NyNwNvNuNuNuNuNwN|O'O1O;OEOOOWO]O_O_O_O_", "QZQVQKQ<Q*PuPePWPRPQPPPGP0OnONO6O,O,O+O*O)O)O(O'O&O!NtNcNON:N%MnM^MRMNMNMNMN", "O_O_O_O_O_O^O^O]O]O]O]O^O^O_O`O`O`O`O`O`O`O`O`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "PjPlPqPzQ*Q9QIQVQ^QdQkQrQoQWQ8O{O/M~M_M0M)M%M%M(M1MBMaMrN-NCN[NiO$O/O5O/O.O,", "S!RwRUR$QFPjP7OtOkOyP2PLP`PfP]PlOGM}M]MLMJMDMDMDMBM:M%M#LrLdLWLIL:L0L(L(L$K{", "O_O^OYOUOOOJOEOAO@O@O@O@OAODOIONOUO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "O'O#NvNeNON9N$MpMhMdM_M^MnN6NbOoPRQIQcR)R0R3R4R1R*QyQ_QKQ2PvP]PKP3P&O~P%P&P(", "JjJvKDL'LqM^N@NlNxNlNVNFNHN^O%O,PNQlR,R;R=RCRCRCRDRORmR~S?S`S~T?T[TpTzT{U!U'", "O_O`ObOeOhOkOnOpOqOqOqOqOpOnOlOhOdO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "XTXcXqX|ZgZz[/[:[?[?[<[=[PZ^Y~ZN[DX_W{W~WUW)V_VFV3V,VVW8WtXZX}YHY-Y0Y8YNYUXT", "U`UZUVUdUqV'V2V1V!UeUGU+TyTnShR1PqQ4Q4PoPfQ/Q)PmPmQCR3RpS?SfSxT$T(T)SwSWS$R8", "T;SxSYS+R[R)Q^QBQ6Q6Q:Q=Q4Q%QoS/T5SaSQSfScS1S.SAS8RPQJP[O}OHO'NmNYNJNINYN}OY" }, RE = { "RmRgRaRaPwPwPwPwPwPwPwPwPwR5RnWBYXXzY+YCYPWwW>W%V;TZReQZQ3PwPwPwPwPwPwPwPwQf", 0, 0 }, RW = { "R'Q?PVN2KPJ?IHHlHMH?H5H/H'IVLVICElD!CtD)D9EEFCG?HLI]J7J0IbI*H~I&IuJSK1K^L4LN", "W,W.W.VDVjUOTeTJTZTzU4UHU[U!RXMnL3N4NeN&MZMFMBM;MRN]P1Q+QRQuQoQdQFQ8Q'PpPEO{", "KDL*LnO+QTRBRsS>SdT#T6TDTSRqP,N7IGFrFUG&G@IfK@L=MFNhOtPSP~QQQQQFPkPNP5P$OnOe" }, LS = { "Zo[f[3]K^[^B^6^1^0^,]|]t^)^T_8_f^R[N[%Z}ZsZSZ;Z(YwYfYaYeZ$Z8Z>YlXhX=XPY0Z:Zm", "K&J|K-K0KEKeL%L:LDLGLJLOLWL`LbLRLRL.L;LELTLkLeL^LULSL_LcLrM!M,M@MhN*N0MtM;Lu", "PKPOPCP?P'P'P#P#P+P8PEPRP_PmQ$QSQ<QXQCQ1PyP[P[P]P_P[PJPAP-OyOjOPO$N]NQNeO9OV" }, LE = { "TPSJTDR[PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQ&QIRWTJU`U}UHSyS)", 0, 0 }, LW = { "OQO]O0O5O8O+N~N}O(O4OBOQO[OgOqNjMoLCLPLVLbLnMaNMO6P!PJP6OeO8NeN(M)KwK?KLL'LR", "Q1P>P{PGOxQLRbS?S<R~RrRpRrRqRrS]T`U~V>UyUiUTUUU^UpV$V?V'UvUfUsVSWJWdWSV|UfTt", "O1OIO?OKOWO5N|NqNnNmNhNaNZNTNNNxOLPaPWPPPEP9OUNvN9MTM*MAMnN9NbO6P-Q7QlQYPvPJ" }, RH = { "UdVTUgSVQ8OuOlOOPnR*S(SRSzTsU6UxVeW+WIWcWuX#X&X%X$X@X(W8UwTES)R@R.Q|QwQwQwQw", 0, "R+RGR8QEPVP-OvOoPdQOQlQSPzP0OZOQOPOVO]OdOkOrOyP#P)QZS&T+TTTASVRDRAR@R@RARARA" }, RK = { "JYHNG1GOI@KGKzLZJQIoJ=KmMAMAMAL]K_K0JhJJJ5J(J&J*J.ImIhIuJ#IzIfIHIvJ:JHJIJJJJ", 0, 0 }, RA = { "NiO_QWSNT(SGRnRBRbQpP<NQLZKZL2LyM8MEMOMVMZM]MZMXMUM5M/MBN-OcQ`S.RkRSRJRHRHRH", 0, "N=NIN6N:NhO/OBOHNXM}MuN2NbO?O`ObO`O[OXOUOROPONOLOIO#NSMlLrL0L7M-M0M1M1M0M0M0" }, LH = { "S<S;S2RuS0S9S*RfR8QRQBQCQdR.RUR}S@SQSaSmSwS}T!T#T$S{SjSOS.RfR?RNRpS;ScS}S~Sj", 0, "MoMgMTM?L|M$MHM}NPNiNoNwO$O3OCOSO`OlOyP+P:PJPXPfPsP}Q)Q/Q4Q7Q9Q:PrP.O;NQN(M|" }, LK = { "H'H7HfIYIQIZI}JUK<L=L*KSJKI=H9GDFiFIF.EtEbEVESEUEWEbE{FDFtGMH,GkGPGAGIGoHNI*", 0, 0 }, LA = { "SkSXS(R?Q_Q2PtPgP`PXP|QWRSSSTKU/URUdUsV!V*V/V.V+V'U}UnUYUAU%TeTUTAT%SSRtR<Q}", 0, "Q@QEQQQbQrQfQHP~PZPHPDP>P6P*OvOeOWOLO@O4O'NxNlNaNVNLNCN;N4N/N+N0NWO8O{PRPsP}" }, RT = { "MWMaMkNSMaNKNpNxNgNNN?N8N@O|S6W$XiW?W2X$XCWzWqX%WeV,T$ReQsP|PcPVPYPSPcP}QXR6", 0, 0 }, LT = { "O2P*OGP.Q0P2OSO=OJOfO|P)OzOZOBNlOpP,PPPlP|Q,Q$PpPSP<P(PGPRPJOvNiM>LBKwL$LiM7", 0, 0 } },
			roll = "OOOBO6O,O#NzNtNqNpNpNpNpNpNpNpNpLrK/L}NdNdNdNdNaN^NXNSNLNEN<N4N*M}MsMiM_MTMJ", drop = "SkS^S;RhR0QUQ%P`PRPRPRPgQFR=S;T1TlU/ULUgU|V-V2V2V2V)UnUITzTJSxSKS'RlRcRcRcRc", ahead = "O_OZOPOBO4O&NyNuNxO%O2OBOSOcOnOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOs", side = "O_OeOsP)P?PRPaPgPfPbP[PTPMPFP?P:P6P2P.P+P'P#O}OyOvOsOoOmOjOhOeOdObOaO`O_O_O_", yaw = 0, } },
		{ id = "BoShinSweep", type = "blunt", f = { 34, 3, 9 }, pause = 23, zone = "mid", lunge = 0.2, gap = 3, fastest = 1.361,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,21,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46},
			pose = { R = { "O_O^OYOSOMOFO@O<O9O8O8O8O8O8O8O8O8O8O8O8O8O8O8O8O8O8O8O6O3O.O)O%O!O#O'O-O3O6O6O6O6O6O6O6O6", "MNM_N-NlOWPGQ1QkR1R8R6R6R6R6R6R6R6R6R6R6R6R6R6R7R9R;R?R4QqQAPfP+OSO(NTN%M_MSMWM[M_MaMbMcMc", "O_O_O_O_O^O^O]O[OZOYOYOYOYOYOYOYOYOYOYOYOYOYOYOYOYOZOZOZOZOZOZOZOZO[O[O]O^O^O^O^O_O_O_O_O_" }, W = { "O,O,O,O)O&O1O.N{N|O&O.O6O<O@OBOBOBOBOBOBOCOAO?O?OBOMOdP*P]Q;Q|QkQ7OyNgN=NANSNfNvO!O)O/O4O7", "K{L0LmMlO!PAQJRLS/SISVScSlSpSoSjSdS^SZS[SjT%T2T=TDTITITET8SlS.R4Q9OlN7M;LVKjK/JgJXJTJSJRJU", "O_O[OTOHO;O.N~NtNmNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNlNqNxO$O3OGO^O_O_O_O_O_O_O_O_O_O_" }, N = { "P(P(P,P2P9P6P=PMPOPJPDP>P9P7P5P5P5P5P5P5P4P6P7P8P5P-OyO`O<NpNBNRN{OxPkQ(P}PnPaPTPMPHPCP@P=", "U'TcS[R$P+N#L5J[IVI3I'HyHpHmHnHrHxH}I#I!HrH[HOHFH>H;H;HJHxIrK'LSM{OiQeS+T/U$UYU}V,V0V1V1V/", "O_OaOeOlOtO|P&P-P1P2P2P2P2P2P2P2P2P2P2P2P2P2P2P2P2P2P2P2P1P/P*P%OyOmO`O_O_O_O_O_O_O_O_O_O_" }, RS = { "XTW?UwTpTjUWVFV|VMV&UlUWUEU7U-U(U$T}TwToTXTAT9T:THTgUJV>W4WmX-UrSfW$XQX?XhX}Y7YMY_YaYYYSY_", "R8QKPTOGN/M*L<KYK?KIKTKRKLKFKBK@K@KAKCKEKLKSKVKZK^K`KeKqL'L@LfNaPPSSSVSvT3T;T9T3T)S~SwSmSa", "OYP6P|R&SGTOU1UcUlUQU:U7U9U=UAUDUGUIUKUMUPUQUSUYUfUxV0V=VHVNVJTsS)OgOXO/NfNSNINCNAN=N8N5N3" }, RE = { "QfRnT>V3X:Z?]4^v_{`2`5`5`5`5`5`5`5`5`5`5`5`5`5`5`5`5`5`5`3_[^'ZHXMPwPwPwPwPwPwPwPwPwPwPwPw", 0, 0 }, RW = { "LNLcLhLTK{JtIFGhEvDqD<D+C}CwCsCrCrCsCuCvCyCyCxCxCwCwCzD&DNEkH(GwG@G'G%GrGyH.H;HEHQHeHtH}I)", "O{OHNfM{M;LrLrM8N4N]NrNzO&O.O3O5O3O0O-O*O(O)O)O)O&O%O$N}NlNXNwOZR#R#O,NxOAOKOPOPOJO=O3O)Nu", "OeO^OSOBN~NCMRL`KnJ^IHHXGzGMG2G$G#G*G4G@GPGTGOGIGCG=GQH6IpL9NiOYRwS3NeNeO9OGONOOOHO>O6O.N~" }, LS = { "ZmZfZtZcYpXiX.XoXzY*Y4Y=YDYHYKYKYJYIYGYEYEYGYHYHYGYEYDY@Y:Y/Y%W[W!W'Y%Y5YEYEYVZbZ{[)[-[,[#", "LuLbLBL%KuKuKiK6K(K&K(K*K+K,K+K*K(K&K%K$K#K#K!J~J{JvJqJkJkJuK,KgKsL-KlL-LKL]LcLSLLLILHLHLG", "OVOcO{P5P<P6P<PiPsPpPiPcP]PXPUPSPQPOPNPLPGPBP@P?P@PBPEPIPGP;P%OEO7NyOAO)NnNbNaNuO#O*O/O2O6" }, LE = { "S)RdQfQ/Q1Q&PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQLQhPwPwPwPwPwPw", 0, 0 }, LW = { "LRM;NEOSQ&StX+VEVrURQhMFJEH[GVFuFKF8F7FHG/G}H7H;H&GGF7D%>96w4G718U;[4?6I6(5f5d7@7;75777F7P", "TtTBSQSjUNWAX,X*XZXwY%Y$XxXnXgXcXbXbXbXaX[XSXOXMXNXQXXXiX{X]W~WIUrUc[d]2[d[`[n]{^>^^^v_0_J", "PJOtO5NDLfIUE-FqFBGbKMOnRnTWU[V>VhV{V{VjV&U4TzTuU.UjV{Y2_|g;iefweIbribgQgzh<h;fQfNfKfCf1f!" }, RH = { "QwR%R:RAQmPuP-P0PwR@SsT|UCUCUBUBUBUBUBUBUBUBU@U1T/STSUTkWDYOZcZiZCZ$YTX|XEWzWkWgWbW[WWWUWU", 0, "RARRS%SmTXUDUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUITgSBR/PvOnN~NKN'MaMCM-L|LwLw" }, RK = { "JJJ<J$J!J[K6JgIDGWEgD,C/C$B~B|ByBwBuBtBrBpBnBmBiC#CwE4FTGYG}GGG%G.G>GfHAH}IGIRIQIVI_IfIhIh", 0, 0 }, RA = { "RHRHRBR/Q|RBS~U<UuUiUcUhUaUdUfUiUkUmUoUpUsUuUwV+VOV%TaR2O<MhMlN'N3N:N:N1N&N#N&N'N%M}MyMwMw", 0, "M0M!LVKuK%J)I}J&J1JZKFL+LDLDLCLCLCLCLCLCLCLCLBL7KUK5K6K|MmOGP=P7OoOZONOQObOtP%P2P=PFPLPOPO" }, LH = { "SjTMTtU3UXV8W#WJWcWoWtWwWyW{W}X!X#X%X&X'X)X+X)WqWJVzVZV2U'SnR3PdO`NgMKKpK[KRKWK|N#P'Q>QdQd", 0, "M|M]M+L>K=J<ItKENIPiQ^Q]Q]Q]Q]Q[Q[Q[Q[Q[QZQZQTPtO[MrKPItItItJeKXL0LOLvM7M;M-LxLxLuLtM*M=M=" }, LK = { "I*GhFaEoE7DcD$C*B=B+B)B%B!A|AyAvAtAqAoAmAjAhAgAdAdApB/BfCYDdExG.H1I:J}MAMAMAMAMAJoHJG:G'G'", 0, 0 }, LA = { "Q}R@RmS2S3RvS!T3U:UIUBUDUEUFUGUHUIUJUKULUMUMUPUlV4VFUrT~U'U7VZW[WvWmWCV<UJTeToUOVOVdVZVQVQ", 0, "P}Q*QAQgR0R8QtQ9P:ORO:O;O<O=O=O>O>O?O?O@O@OAOBOOOtP_QhR_SOT@THSkS0RbR&QEQ=QEQTQ_R-R<R$QlQl" }, RT = { "R6S+TRVbYG[j^%^X]w])[U[J[A[;[9[8[:[<[>[?[<[3[0[1[:[J[`[q]0]W]o[dW0QMQGQ=P`PSPFP;P4P/P1PLQ$", 0, 0 }, LT = { "M7MjNrO4NVMxMpNkNoNuO%O.O4O6O5O2O.O*O(O'O.O:O@ODODOBO=O8O2O2O5NiM]LPO&OINVN2N!O*O.O6OEOfP.", 0, 0 } },
			roll = "MJM@M7M.M%L{LtLoLjLfLdLdLdLdLdLdLdLdLdLdLdLdLdLdLdLdLdLdLdLdLdLdLdJ'H+FCFCFDFCFDFCFDFDFCFD", drop = "RcRzS]T[UkW!X0Y-YjY~Z'Z,Z0Z5Z9Z<Z@ZCZFZHZLZOZPZQZRZRZRZMZ?Z*YlYMY.XjX7WUVtVEV2V2V2V2V2V2V2", ahead = "O_O[ORODO4O!NmN]NNNENBNBNBNBNBNBNBNBNBNBNBNBNCNJNYNmO'O>OUOkO{P(P*P*P*P*P*P*P*P*P*P*P*P*P*", side = "O_OUO=NvNIMwMGLxLSL;L2L2L2L2L2L2L2L2L2L2L2L2L2L7L@LML]LnM$M7MJM[MlM}N3NGN]NqO'O9OHOTO[O_O_", yaw = 0, } },
		{ id = "BoThrust", type = "thrust", f = { 14, 3, 45 }, pause = 6, zone = "head", lunge = 0.3, gap = 3, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62},
			pose = { R = { "O6O8O>OFOOOXOaOfOhOhOiOiO`OJO2O#N{NxNvNuNuNuNuNuNuNuNuNuNvNxN{N~O%O)O-O1O3O5O6O6O6O6O6O6O6O6O6O6O6O6O6O6O7O:O?ODOJOPOUOZO^O_O_", "McM_MSMDM2L{LiLYLPLKLDL;LUMFN?NtN}O&O*O*O)O)O)O(O(O'O'O'O%N|NtNjN`NTNIN?N7N2N0N0N/N/N/N/N/N/N/N/N/N.N.N.N,N(M~MvMmMdM[MTMPMNMN", "O_O_O`O`O`O_O_O^O^O^O^O^O_O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "O7O=OHOVOpOrOyO}O~O}O{O{OyO}O{OONhMYM=M*LvLbL`LWLPLKLFL@L;L?L1L,L(L$K}K{KwKvKoKjKfKcK`K`KaKcKfKiKkKlKjKgKdKeKkKwL.LJLnM8MKM^Mk", "JUJUJMJ?J1IrI]IMIHIGIDI6I+HlH'HSIqMDMhMsMwMxMtMsMrMrMrMqMlM_MKM3LuLXL<L!KjK_KSKPKNKMKLKLKLKNKPKSKWK[KbKiKrK{L&L0L:LDLLLSLaLmLx", "O_O`OdOhOnOtOxO|O}O}O}O}O}O}O|OzOsO`O_O_O_O_O_O_O_O_O_O_O_O]OZOXOUOSOPONOLOKOJOJOJOJOJOJOJOJOJOJOJOJOJOJOKOLONOPOSOUOXOZO]O^O_" }, N = { "P=P7P+OwO]OTOIOBO@O@OAOAOIOWOkP:PqQgQ~R0R<RKRLRSRXR]RaReRhRdRlRmRmRmRmRlRmRmRqRuRxRzR|R|R|RzRxRuRtRsRuRwRxRuRnR`RLR2QrQPQ?Q1Q'", "V/V5VMVsW=WsXAXBXBXBXBXBXBX3W}W#UdRGR#QuQrQqQtQuQvQvQvQwQ}R1RIRiS/SSSwT:TUTeTqTsTuTvTwTwTwTuTsTpTmTiTdT]TUTRTPTNTMTMTLTLTET;T0", "O_O^O[OXOUOROOOMOLOLOLOLOLOLOLONORO^O_O_O_O_O_O_O_O_O_O_O_O`OaOcOdOfOgOiOjOkOkOkOkOkOkOkOkOkOkOkOkOkOkOkOkOjOiOgOfOdOcOaO`O_O_" }, RS = { "Y_Z0Z&YiY[Y3Y(YAY,XNX6X9WuWUW`Y$Z-[J[L['ZkZTYlY1XxXnXoXwX~XDXxXqXhXYXGX3W~WpWsWzW~X!X#X!X!X!X#X!W}WyWrWgWXWGW0VoVDUvUWUvVZW/WU", "SaSQS!R,QPPbPIPRPMP2OhO{OEN:N,L'M!MxN&MvMJL|M2MMMPMTMRMHM=M`M;MBMLMYMhMsM{MdMuMlMgMeMfMhMlMpMvM{N$N)N.N3N:NFNSN_NpO5O~P~QjR<R`", "N3N4NUO=OgPFPQP:P1P?PYP9PbQbQcS^RYQYQGQMQrR:R!Q`QXQQQPQYQdQ@QeQ_QUQKQ?Q7Q3QNQAQPQZQcQjQoQtQxQ}R%R*R1R9RCRJRMRQRWRWRCQ]P[OuONO6" }, RE = { "PwPwR)SyTcUhU!SPS@TBU4U&VHXxXtZHZGZEZ*Z#Z0Z9YqYNYKYNY[YtZ+Y#Z%YmYPY-XeXEX2Y#XAX]XlXvX|Y!Y#Y%Y%Y&Y%Y$X|XtXhXUX=WxW?V=TMRHQ4PwPw", 0, 0 }, RW = { "I)I!HLGjGgHIIlJ}KAK7KHK8JvJ-J4KoGqD0D,DYENFfGKGkH6HPH]HcHgICHuHzH|H|H{H|H~HeI/I9IDILISIVITINIDI:I1I,I+I/I=IZJ(J]KCL4M0MsN$MdM7", "NuO'N~O7PHQ0RFSiT.SPR|RwR1Q+PzMgLuNBNYMrLQK;KNKvKsKsKpKlKhKtKXKOKEK;K4K/K*K6JuJhJ]JSJLJHJHJJJOJUJZJ^J^J]J^JeJuK7KlLXMzOeQ1R(Rd", "N~O-NzO*PaQ7QIQ=Q0Q&PjPrPhPSPHO-K7G]GnHRI2J+K%K[L$L;LDLGLHL~LLLKLGLBL>L<L<L+L?LBLGLKLNLOLMLILBL;L5L2L1L5LAL^M+M`N?NxOFOTOSO[Om" }, LS = { "[#ZuZy[+[$ZVZJZ_ZiZWZ]Y>XlXfY=ZK]a]^]r]j]X[s]#[p[j[i[k[r[R[HZQZ?ZK[4Z}ZlZ^ZOZTZXZYZZZYZXZWZUZRZNZKZFZBZ=Z<ZAZKZXZgZw[%[%ZaZ)Z-", "LGLGLEL?L7L8LBLNL_LwM-MmMnMLM<L1J{K3K.K7K@K:KSKYK[K]KZKWKZKiKpKvKxL#L-L5L;L8L@L?LALCLFLILMLRLVLZL^LaLcLeLhLnLxM&M3M@MPM^MfMnMy", "O6O8O=OFOPOROJOBO3NzNiN)N)NINYOcPtPSPYPSPLPTP=P;P;P=PAPGPIP=P<P;P>P;P7P6P6PAP@PHPNPTPXP^PbPfPkPpPvP}Q(Q1Q9Q>QAQBQBQBQAQBQJQSQY" }, LE = { "PwPwPwPwQFRNS@SmT?TrU!VbVqVGU+S'PwPwPwPwPwPwPwPwPwPwPwPwQ?PwR=R@QzPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQgRhR}", 0, 0 }, LW = { "_]_k`Oaac,dlfRgUh9hShAi+i&i-kJiAfBc,bvb}c6d;c}d:dJdUd`dhdye!e9e,djdFd8d+d!d5c~d%d'd)d)d)d)d*d,d/d0d1d.d(d!c~d!d'd-d3d7d@c~c`cF", "_J_K_2_,^m^$]^]`]`]]]k][]_]Z]B]L^>]q^,^C^[_9^~_+_0_4_5_5^g_']y^'^X_{`*`3`7_g`7`6`6`5`5`3`1`+`$_y_q_j_g_i_r`(`E`ja5abb1b]b)aLaT", "=s=h=;<H;>9j8+7*6D6(6?5L5R5I2o518M;8;J;F;7:R:b:O:D:<:5:.9r9u9E9S9z:Z:h:s:y:b:{:w:v:u:u:t:s:q:n:k:g:f:g:k:r:w:};';.;9;E;P;J;H;U" }, RH = { "WUXaXlX(V)T2S~TLVGVvVGVyVwVPVWW4W@WIWNWNWJWFWAW=W9W5W0W,V~VfVNVKVGVDVAV?V=V<V<V=V=V=VwWtX+WXVKTySORFQqQqQoQjQcQXQLQ@Q4Q*Q#P}P}", 0, "LwNZQaTEU<U5TZTMUIT)R4PNO<OIPUQ-Q:QEQMQQQTQWQZQ^Q`QcQeQgQfQbQZQSQKQCQ<Q6Q1Q.Q.Q/Q0Q5QBQ`R(RFRIR,QaQBQ2Q3Q4Q5Q6Q7Q8Q9Q:Q;Q;Q;Q;" }, RK = { "IhGjFxGoIXJ;HPGuH~JrMAMAMAMALuKnK`KVKSKVK`KiKqKzL&L/L8L@LSL{MAMAMAMAMAMAMAMAMAMAMAMAKdI%G2F#EWEnFSGHH,H-H1H=HOHfI!I<ITIjIyJ!J!", 0, 0 }, RA = { "MwN[O(NFMsNzQBQTN(L*J(H`HRJMKwLOLULWLWLTLOLILDL?L:L5L1L,L#KoKYKFK0JwJ`JJJ8J+J$J!I}J_L4MkOCP{RSSyTuUAUCUCU?U5U'TrT_TKT9T*S}SySy", 0, "POOeO7NNLwKeL(LMMDN.NWOGOmOaO*NwNtNqNnNlNjNhNeNcNaN_N[NYNVNRNONSNWN[N`NdNfNhNiNhNgNeNlNyNvNZN/MoMoM|N*N)N)N(N(N'N'N'N'N(N(N(N(" }, LH = { "QdQiQhQ'NSMdM)NFOeOXNOLIL*KgKWK[K_KaKaKaKaKbKbKhL,MyP%QORFRZRNR@R0Q|QlQ]QOQGQEQEQFQFQGQGQGQHQHQHQHQqRQSBT8U#UUUmUjUOU&TmT^TXTX", 0, "M=LpKpK'JJJ-JuL9NNP>QORGS(S%R[R;R8R7R8R<R?RCRFRAR(QfQ:PIOVO;OEOOOZOdOmOuO|P$P'P)P+P.P0P1P3P5P6P7P9P<P8P+OsOWO<O&NvNpNqNsNtNuNu" }, LK = { "G'G8H!IxMAMAMAJpH@HTJ,MAMAMAMAMAMAMAMAMAMAMAMAMAMAJ{H2FaF+F4FDFXFqG-GFG^GqH!H&H&H&H&H&H&H&H&H&H&H&G;FUExEQEKEfF?G)GwH`HwI*I0I0", 0, 0 }, LA = { "VQV3U3SqRxRkSrUXVfVgV>U(T*ScSfT!T)T.T0T0T.T,T*TVUIVfW?WFW/VtVmVcVWVJV=V2V'U}UzUzUyUyUyUxUxUxUwUwUwV'V!UfU6TPS`RoR,QWQ?Q9Q5Q4Q4", 0, "QlR7S2T'T`TjSzS%PtO(MvM@LpL{MEMaMdMfMeMcMaM^M[M^MgM`M|NnO_OxOoOdOYOOOFO?O8O4O0O.O,O*O(O&O$O#N~N}N|NzO#O1OEOZOlOyP%P+P0P2P3P3P3" }, RT = { "Q$QQS%TGTITdT(R~RtSoT^TyUyW5W/YDXOX!WhX0Y)Z'Z%YiYrYvYzYzZ!Z0ZDZ]Zu[.[>[I[P[U[b[l[t[z]!]%]']&]#[}[y[v[s[q[k[`[J[*ZMYGWDTmRsQhPz", 0, 0 }, LT = { "P.P=PCPZP@O+M~MLM1M5MEM7MJMJL]M'MrOgOtOuOwP+OzOxOsOmOdOVO#O_NMNqObQHQoR/R>QmR6R&QxQoQiQfQeQcQaQ^QYQUQSQSQWQ^QiQxR,R?RURnQ|Q0Q1", 0, 0 } },
			roll = "FDFCFDFCFCFCFDFDFCFDFDFDFDFCFDFCFDFCFCFCFDFCFCFCFDFCFCFCFDFDFDFCFDFDFCFCFCFDFDFCFCFCFCFCFCFCFCFDFCFDFCFDFDFCFCFCFDFDFCFCFCFCFD", drop = "V2V0V*V!UvUmUeU_U]U]U]U]UbUoV!V0V7V>VCVFVFVFVFVFVFVFVFVFVBV7V'UpUYUAU+TtTdTXTTTTTTTTTTTTTTTTTTTTTTTTTTTTTOTBT/SuS[SBS+RuRhRcRc", ahead = "O_OTO:NtNMN*MmMcMmN/N[O1OaP)P=P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>", side = "O_OmP6PiQDQwR@RNRER+QcQ8PlPJP8P4P1P/P,P*P(P%P#O~O|OzOyOwOuOtOrOqOoOnOmOlOkOiOhOhOgOfOeOdOdOcOcObObOaOaO`O`O`O`O_O_O_O_O_O_O_O_", yaw = 0, } },
	},
	heavy = { id = "BoHeavyRoofBeam", type = "blunt", f = { 34, 5, 36 }, pause = 18, zone = "high", lunge = 1.6, gap = 3, fastest = 1.139,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,18,22,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,53,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71,72,73,75},
			pose = { R = { "O_O`ObOfOkOpOvO|P$P)P.P1P3P4P4P4P4P4P4P4P4P4P4P4P4P)OqOXO@O0O*O'O%O#O!O!O!O!O!O!O!O!O!O!O!O!O$O+O.O2O5O9O<O@ODOGOKONOROUOWOZO[O^O_O_", "MNMTMeM}N>NcO+OROxP=P[PrQ#Q&Q&Q&Q&Q&Q&Q&Q&Q'Q'Q(Q(P}PiPLP-OiOENqN8MaM=M5M5M6M6M6M6M7M7M7M7M8M9M<M=M>M?MAMBMCMEMFMGMHMJMKMLMLMMMNMNMN", "O_O_O_O_O_O_O_O_O_O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O_O_O_O^O^O^O^O^O^O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "NiN~OAOcP0P_Q/QYQ{R5RCRHRCR5R$QnQ^QFQ>QEQGQJQNQTQ]QfQnR#RMRvR[O~NsM}MyMvMvMyM{M}M}M}M|M{MzMzN!N@NWNtNwN^NDN4N)N#M~N#N&N*N/N3N7N:N=N?", "KwL.L:LQLwMDMuNKO$OZP1PYPvQ&Q/Q7Q?QLQ^QgQhQhQhQgQfQeQ`QWQ/PkPfNIM!KpKEJdJ:J,J+J)J&J!I|IyIwIwI~JFJbK*K=K7K.K-K.K3K:KCKMKWKaKiKnKsKvKy", "O_O^O]OZOWOTOPOMOJOFODOBO@O@O@O@O@O@O@O@O@O@O@O@O@O@O@OAOBOGOOO^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "P?P/OrOVO3NjNBM{M^MHM;M4M6M@MMM[MhMyN!M{MyMwMsMoMiMjMtMyMkMYMqOqPdQEQIQLQLQJQHQGQGQGQGQHQIQHQCQ'PqPYPTPePuP~Q&Q(Q'Q#P{PvPpPkPgPdPaP_", "U*ToTUT)SFRYQfPoOvO#N5MVM/L|LtLmLeLYLHLAL@L?L@LALBLLLdM(MkNLNqQMSATxUcVGVnVzV|V~W$W'W*W,W.W.W'V`VEV!UlUqUxUxUuUpUhU_UTUJUAU9U3U.U+U(", "O_O_O`OaOcOeOgOiOkOmOoOpOqOqOqOqOqOqOqOqOqOqOqOqOqOqOqOpOpOmOhO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "YtYeYpYtZ#YmY3Y/Y<YaZ2Zi[0[+[)[2[<[P[Z[S[R[O[L[F[?[A[O[FZ3XcW'X~Y6YqYuYXYEY;Y;Y<Y<Y<Y<Y=Y>Y?Y<Y-Y#XsXwY2YMYeYpY7XyXlXgXkXxY1YKYeYvY}", "T%S}SvSxSjSSS#RHQuQSQ8Q+P~PcPMPBP<P8P>PIPMPQPUPXP^PiP}P}P/P2PBT%TRT}TsTnT`TPTFTCTCTCTCTCTBTATAT9T1T%S~T,T7T>TAT6T(SvSgSYSNSGSCS@S>S<", "NANDNHNCNNNbO1OeP4PQPjPtP|Q9QLQWQ_QgQsR!R'R-R4R=RERHRDRSSUSdSfP!OMN}O&O(O1O=OCOCO?O;O8O5O2O/O)O&O*O2O2O$NrNgN`NgNpN{O(O0O5O8O7O5O2O*" }, RE = { "PwPwPwPwPwQ6R!R>R_RkRiRRRVSRTLU+UTV!V<VFVFVDV@V:V1V)V#V;Y(XnY3PwQ3QSPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQ!QpR=RVRfRlRfRSR=R'QxQ{", 0, 0 }, RW = { "HSHKGwGGFmFXGEHcJ&K$KjL2L6KrK<JhJ>IfI=I.I/I5I=IHITI[I^IbHmIMH6FSFtF;F]FiFgF[FKFFFJFNFOFPFOFMFHF@FAFDFJFSF]FiFxG9G`H.HYI&IKImJ)J7J=JA", "Q)Q7QbQzRFRzSWT<TWTWTGTMTKSwS^SZSbSwT6T?T>T;T5T-T$SvSjS)P5N+NANdO2OHO=OOOYOWOLOLOVO[O`OaOaO`O[OVOROMONOYOmP,PPPcQ*QXR0RfS<SkT5TTTgTm", "Q+Q=R)RiSsT`T6S@R<QPPvP]PYPgQ'QFQgR;RiRzRyRsRiR[RMRBR;QtP3NNN2MgNlO*NxOAOTOPO8O6OLOXOaOdOcO`OXOKOCO7O;OSO{PRQ0Q;QUQoR#R.R1R0R-R-R.R-" }, LS = { "[)[H[n[T[<[/[0[>[[[y]2]G]]]p^&^7^F^Y^c^b^a^_^Y^R^H^M^e^a^b]5Z@Z+ZW[C[(ZlZUZGZ@Z>Z=Z=Z>ZAZDZGZEZ3Z2Z5Z<ZKZcZ~[=[Z[EZvZ_ZRZPZTZ]ZfZnZz", "McMbMbM]MWMKM?M8M6M1M'LyLpLlLhLcL_LXLTLTLULWLYLZL]LbLjLtL^LcLpL{M?MaM]M]MTMGM@M>M?M@MAMCMDMEMHMGMDM@M?MFMOMUMYMWMNMJMJMJMKMLMLMLMLML", "P7P2P,P.P0P:PDPIPIPLPUP_PePgPhPkPmPrPwPyPzP{P|P}P~P~P{P}Q#PxPjP]P:OuOyOxP!P.P4P5P4P2P1P/P.P-P*P,P/P4P5P/P'P!O|P!P-P4P8P:P<P>PAPEPHPO" }, LE = { "R3QWPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwP{PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQNR>RsS?S^StT%T-T3T7", 0, 0 }, LW = { "LkM+M^N+N^OhQGS%S{TWU@UdUbUUUIUCU@UDUGU>U<U;U:U:U8U1T~UFQXQ$Q>JJKJK4K/KXKqKqKbK`KmKvK{K}K}K|KyKzK|K}L!L$L,L@LaM5M]N+N`O0OPObOhOfO_OM", "TPSnS7SrTNU;UuV/V-V,V0V/V.V2V8V@VGVSV]V]V]V[V[V[V[VYVTVcTwT/U9U2TLTHTwTYT=T)T!S~T$T%T$S}SwSrSqT.S}SfSrT/T9T8T/S|TIU&U:U?U:U0U%TvTkTZ", "P4OyOZO=NuMvL=J]IaI#H2GhGjGwH&H,H-H'H#H-H/H0H0H1H3H;HMH!LKM7LWR0Q1Q@QPQ*PoPkPtPtPlPgPcPaP`P`PaPfPbP[P^PaP^POP8OtOYO8NkNEN,M}M{N!N*N:" }, RH = { "P|PzPsQ.PwPDOUNNM;L{LuM1M<MDMGMFMFMDM>M2LTL*LpN[PpS3TmUGUOV^W,W>WDWAW>WFWIWJWLWMWNWPWQWRWSWQW@VcWtXbY)XvX-VpU=SmRXQqQaQQQCQ7Q-Q%P}P{", 0, "Q8Q7Q3Q=Q@Q<Q0P|PlPbPZPXPXP]P_P_P_P_P^P[PPQ4R5S2S^SJR]QRQ4Q!PdP8OcO5NrNiNgNeNcNaN_N]NZNYNWNVNUNWNTNXNiO4O{PoQIQ[QWQJQEQAQ=Q:Q8Q6Q5Q5" }, RK = { "I~J$J-I?I6IWJDKcMAM8LpL#KlKdKcKdKfKjKxL.LTMAMAM3MAMAMAMAMAK{K[KfL'LMLiLaLZLVLSLPLMLJLGLDLBLCLVMAK6I2G@EtE#DrEFFEGTHUHoI)I?ISIdIqIyI|", 0, 0 }, RA = { "S{SzSvT/T<TCT@T(SGRiR2QcQ[QZQ[Q]Q]Q`QhQoQRR9RdQtN~KfI}JRL8LmLhLPL.KiKQKQKTKVKWKYK[K^K_KaKbKcK^KGL(M,NJO|QXS!S}TTTgT]TQTFT<T3T,T&T!S~", 0, "N+N-N1N)N&N(N2NBNUN]NbN`N]NXNUNUNVNVNWNYNhN1M0L#KdLXMeNRNdN~O1OAOPO_OhOjOkOlOlOmOmOnOnOoOpOpOtO~OoObOYOWOKO#NHM~MqMvM{N!N&N)N+N-N.N/" }, LH = { "TXTXTVTPTCT)SRSlT8T!SkSKSUS5ReS,S+S)R}RnR0R%Q9ORNaM(L:K`K<K,JxJaJKJ:J/J*J*J)J-JJJzLBNePEQOQsQkQWQOQFQ<Q0Q$PtPgPXP{Q[RNSDT0TbTwTrTZTX", 0, "NuNxO$O3OEO[OsP0PMPXPHP!OLNtNKN6N6N6N7N8N0MuMXMCL{LoL}M6MQMlN*NSO&OSOqOwOuOtOsOtOvO|P*P7P@P?P8P,P)P%P#O}O{OyOwOvOsOjOYOEO0N}NuNrNtNu" }, LK = { "I0I9IQI{JYKSLyLzLaM5M<M@L[LdM3LDLFLJLYLnM@LBL-M<L[MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAKrH_FyF)EzF+FTFgF{G4GLGgH$H@H^H#GFFsFXF_G(GfHNI.I0", 0, 0 }, LA = { "Q4Q+PpPIOsO2N9M0K~K}LQM;MwN7N4MyMyM|N'N7NuO|P{QYQfQZQkR%RFRvS7SGSQSWS[S`S`S_T(ToUmW/X#X,WvWfW^WAW5W'VuVeVSVBV0U{U}UkUCTcSqRzR-QPQ5Q4", 0, "P3P1P,P!OsOdOPO;O(NyO#O;OaP.PSPaPaPaPaPcPqQ*QMQmR6R4QyQWQ7PyP`P<OtOSO>O:O;O<O=O;O8O0N~NpNhNiNrO!O'O+O/O3O7O:O=O@OCONO_OqP#P+P0P2P3P3" }, RT = { "P[PFOzOXOPP'QQRUSCSxTGTTTgU9UQUWUUUKU9U2U2U4U7U;UAUIURUvW9Y-YhQtPiP*PmP]PNPDP=P9P5P3P1P1P1P1P6PVPrQ<QHQ&P[P?P0P|Q@QNQNQBQ/PuP[PCP4P,", 0, 0 }, LT = { "PYQRRMR1QsQ@PdP4OzOdOAO2O7O?OFOIOKOLOROXOZOZO[O]O_O]OSO'PUQ+QQQeR.R#QXR0RbS,S>SAS=S;S;S@SGSNSTSMSgT-SvS>RrRXRER7QAP=O]O.NhNLN:N/N*N&", 0, 0 } },
			roll = "QOQVQ^QdQjQpQuQzR!R&R*R-R0R2R3R4R5R5R5R5R5R5R5R5R5R5R5R5R5OkM6KII]GuGuGuGuGuGuGuGuGuGuGuGuGuGuGuGuGuGuGuGuGuGuGuGuGuGuGuGuGuGuGuGuGu", drop = "RcR`RVRIR8R%QmQWQCQ0P}PqPiPgPgPhPhPjPrP{Q!Q&Q*Q/Q6Q]RISGTGU8UhV1VUVtW-W9W:W:W:W:W:W:W:W:W:W8W(VTV@V)UnUTU:T}TcTHT/StS]SHS5S%RuRkReRc", ahead = "O_O^OXOROJOAO7O,N~NtNkNcN]NWNVNVNVNVNVNXNmO6OjPHQ*QgR@RkS(S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.", side = "O_O^O[OWOROMOFO@O:O4O.O)O%O#O!O!O!O!O!O!O#O%O(O+O/O3O6O9O<O=O?O@OBOCODOFOGOHOIOKOLOMONOOOPOQOSOVOWOXOXOYOZOZO[O[O]O]O^O^O^O_O_O_O_O_", yaw = 0, } },
	skill = { id = "BoCriticalFromTheGround", type = "blunt", src = "Both", f = { 38, 41, 46 }, pause = 20, zone = "high", lunge = 1.8, gap = 3, fastest = 1.222, windows = { { 0, 4 }, { 36, 41 } }, rehit = 32,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,19,22,26,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83,84,85,86,87,88,89,90,91,92,93,95,96,97,98,99,100,101,102,103,104,105,106,107,108,109,110,111,112,113,114,115,116,117,118,119,120,121,122,124,125},
			pose = { R = { "O_O^O]OZOVOSOOOKOGODO@O=O;O:O9O9O9O9O9O9O9O9O9O9O8O9O;O?ODOJOOOTOYO_OdOhOiOiOiOiOiOiOiOkOqOyP&P1P<PEPMPQPRPRPRPRPRPRPRPKP8O{O]O>O$NpNhNcN^NYNWNVNVNVNVNVNVNVNVNVNVNVNVNVNXNZN^N`NcNgNjNnNrNwN{O#O'O,O1O5O:O>OCOGOKONOROUOXOZO]O^O_O_", "MNMLMGM?M8M1M)M!LyLsLoLkLiLiLkLnLoLoLoLoLoLnLjLcL[LrM]NfOzQ(QuR4R,QwQdQRQJQIQHQGQFQFQFQ@Q.PrPSP2OoORO<O/O.O.O.O.O.O-O-O+O(O$N|NwNtNrNqNqNqNpNpNpNpNpNoNoNoNoNoNnNnNnNnNmNjNhNeNbN^NYNTNPNKNEN@N:N5N/N)N#M{MuMpMkMfMbM^MYMVMSMQMOMNMN", "O_O_O_O_O_O_O_O`O`OaObOcOdOdOeOeOeOeOeOeOeOeOeOdOdOcObOaO`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O^O^O^O^O]O]O]O]O]O]O]O^O^O_O_O_O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "OQO[OdOfOcOOOROrP0PGP^PsQ+QBQXQdQkR!R,R,QwQjQXQEQ0PyPaP=P?PKPjQ#QFQXQXQIQJQHQEQ@Q;Q7Q4Q6Q5Q3Q4Q6Q5Q2Q/Q0Q'P~P{Q#Q(Q1Q>QPQgQ~R6R'R6Q]P7McM]McN:NMNcNwO,O8O@ODOFOFOCO=O3O&NbNRNEN=N9N9N7N5N5N2N+M~MuMmMiMhMmMuN$N1N@NNNZNgNpNxN}O#O!N{", "M7M;M7M0M&LwLlLaLULMLGLCLBLFLMLULZLWLFL7L+K~KpK^KCJ}JJJ$I8I-IhM?S;TAT!SaSDS)RrRgR_RTRIR/Q]PtP%O1NCMaM6LsLqLwM#M:M?MAM@M:M/L{LhLrLuL`LeMXMnN#N-N#MyMuMpMlMhMfMdMcMbMaM_M]MXMVMSMPMNMEMBM?M9M1M(LyLnLcLYLSLOLLLHLEL@L;L7L5L3L4L5L6L5L4", 0 }, N = { "OiObO]O]ObOrOsO_OMO?O1O#NsNcNSNJNEN6N.N/N<NFNRNbNqO!O2OIODO7NyNeNFN5N1N9N8N9N;N?NCNFNHNENAN=N4N+N#M{MxMtMzN!N$M~MyMsMiMaM^MaMgN,N4NkOvQqQxQwQPQCQ3Q$PtPjPePaP`P`PbPgPnPxQ2Q<QDQHQHQFQEQCQ@Q?QAQEQIQKQKQHQAQ7Q+P{PmP`PSPHP?P8P2P/P/P2", "StSrS{T,T?TUTnU(U?UTUfUtU~V$U}UvUqUtV'V4V@VIVVVgW!W%VgV%UUTWS4OZJ3IBIpJ=J]JvK+K5K=KFKPKoLNMJNSO`PgQbRARlRpRjRbRLRGRERFRLRYRlS%R}R}S4S0RBR/Q{QrQ|R%R)R-R1R5R7R8R9R:R;R=R?RERIRNRTRYRfRmRtR~S-S;SJSZSjSwT%T.T6T>TFTNTWT_TeTiTkTlTmTnTp", 0 }, RS = { "YRY|YCYFYRZ#YmYSYLYWYZYOYHYAY=Y>Y?Y@YAYIYTY]YiYwZ!Z;YcYKXlX7W'W5W*VtVbX>Z.[v]/]=]%Zx[=[hZEY[YJYpY[YdY]YFYJYRYZYfYbYYYLYAY=Y?Y@YNY[ZaZFYvYRYNXfXpXSX!W^WRWNWKWHWDWAW?W>W<W/W#VgVNV.V+ViWFX-Y-YNY`YiYmYpYrYjYdY^YZYZY`YgYvYqYkYhYhYrYw", "T(SwT#SySrSnStSzT,T:TATDTFTCT?TATBTDTGTLTQTTTWTYTaTUTkTcTYT8T,SlQEQ9Q,QaR4RPReRqRuRmRoRhS$S9SRSmT%S{T(T5T0T*T&SySvSsSpSmSjSgSbS[SVScS$PpONO,O+NsNjNhNfNcNbNbNdNfNgNfNcNaNmN{O9O]P<QCR7RcS*SKSaSoSxS~T&T)T,T-T/T0T1T1T1T/T,T)T'T&T'T)", "N@NTNRN_NlNuNuNtNjNaN^N`NbNiNqNtNuN~O(O0O1O2O2O3O0O>O,O7OCOhOxP3R]RkRzRCQoQRQ:Q*Q#Q%P}Q%PaPEP&ObOGOHO9O%O%O%O$NyNvNrNoNkNgNdNaN_N]NIN~Q)R@RZRTRdRgRfReReRfRfRfRfRhRnRwS!S&R~RlRRQyPoOxOOO/NoN^NQNKNHNFNDNDNDNCNCNBNBNCNDNGNINININCN?" }, RE = { "Q{QRR<RCR<QgQhQjQUQ/PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQkT&ThULT9RLPwPwPwQ3R=Q^PwR'RTR6Q7PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwR[WNXzX`XyY!X|XuXgXQX9W{W_WHW=WCWXWrX4X1WcW&U]S>QoQ[QHPwPwPwPwPwPwPwQ$Q-Q6Q<Q>Q9Q/PwPwPwPwPwPwP}", 0, 0 }, RW = { "HIH[HbI9J(K;L'LqMUN:NqO>OYOdO]OOOFO0N}NoNmNmNlNjNpNbOOP(PRPjQhP>PsP(O7O8O;F!E>EDG]KGIdGgKuLlMJMvN3N#MrM{N,N4N4N$M~M|MyMvMrMmMlM|N/N&L5DTDoE>EiFaGSH6HoIII~JRJ|K?KPKRKEK0J]JIJHJNJwKKK*J$HyGwGOG@G=GAGGGNGVG[G[GYGVGSGSGSG]GhGsG{G~G{", "PXQ'P<P(OlOcO,NQNMNuN~NkN[NJN9N-M{MJM7M6M:M@MJMZMjN/MuM|MeNgM{PcU$U-U1V8W]Y7XvXaXPW[X>XlW;UvTdT!RpR2PzOpO{P+P/P%O{OsOgOXOFO2N{O+O7P>MUN@LjL%LAKpKtL?LbLuL}L}LxLpLeLULFL;L6LAL^L}MgOGQ%QbQuQ~Q[QDQ;Q9Q:Q;Q7Q2Q.Q*Q*Q0Q;QOQYQcQgQgQ]QQ", "P_Q&P<O~OgOaOUORO_OgOlOvP!P*P.P/P1P6P4P/P.P,P*P'P&OxP5PCP]P2P|O1M%MaNAN2N!W5WvWoUTQeSKULQ7P=OgOJOBONOXO^O]OZOYO[O]O^O_O_O`OaOaObOcOYO5I2H0HSIMJAKCLAM+M^N$N=NPN^NcN_NSNCN%M{N*N;NiOSP:PyQ[RER@R0R&Q~QzQwQmQdQ^QZQ]QfQtR/R4R4R1R+Q|Qs" }, LS = { "]C]F]L]X]e]o]c]x^(^3^9^?^@^<^4^&]w]c]T]T]]]c]k]v^%^!^;^H^!]']%]J[h['[)Zu[c]&[y]-]/[n]6]I]F[c[x]u^6^F^c^F^M^Q^S^I^B^9^/^%]}]{]w^M^+^g^w^5],[<ZpZRZ<Z,Z#Y~Z#Z%Z&Z#Y|YvYqYnYpYrYsYpYmYcYeYuZ3ZUZx[6[J[Y[f[U[4Z~ZqZkZjZmZuZx[,[5[5[3[.['", "MMM7M<M.LwLXLCL;L3L*K|KqKjKgKfKdKaKYKTKKKEKCK@K>K>K6K4K%JuJnJfK/JrJZJhK%K'K+K2K/K,K,K$JwK&K&JwJnK&JqJpK/K,K+K-K=KCKJKRKYK_KaKbK^KjKiKZL'KxKqK{L%L,L2L8L=LALCLDLELDLAL?L<L:L<L@LELMLRLYLbLmLzM*M5M=MCMGMEMAM@MAMCMDMFMGMHMJMLMLMMMPMS", "P6PDP7P@POPmP|P|P}Q!Q%Q%Q#PxPoPjPgPYPMPAP=P<P:P9P7P;P;PIPHPEPDOmP&P9P(OhObOYOPOOOMOJOKOROCOFOSOYO<ORO[OZOgOrOyP*P.P1P3P7P@PLPZPkPnQ%QKPiPrPxPlPdP[PTPMPHPDPAP@P@PAPCPGPJPMPMPJPFP@P<P8P1P(OzOoOgOaO]OZOaOiOmOpOrOtOvOxOzO|O~P$P'P-P." }, LE = { "PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQnRdRuS=RtS!S[SdSnT;SaS[SjT]SnQpPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQ9QfR#R1R6R5R1R*R*QzQxR#R+R8RC", 0, 0 }, LW = { "LDLZL@L;L.K{KhK#JdJZJJJ9J.J(J%J(J%IcIUIJI<I4I*H{HqH{I'I;IwKAKvLVNrQYQkRSQrQFQ%PgPVPGP>P&ONNrNDM}M0KyK%K-J{JlJ[J@J?J?JAJCJDJDJGJ#JFIoJ4KzLtMDN+O)OuPOP{Q?QVQfQpQyR#R'R&Q{Q[QMQDQ@QCQCPsP/OCNVMyMTMAM8M2M%LsLhL`LYLVLXL_LeLpLwLwLuLhLZ", "S%RvR|RrR`RJQ|QJP|PUP(OTO1NyNqNzO%O*O2O6O/O+O(O&O,O%O*NxN_N]NdM{PLRYRlSpSDS6SES5S(S)RGQsQ`QaPjO:N,MiN%O;N|NbNPNFNINMNUNbNwO5OPN@N{NQOOSzTFU'UEUVUVUJUAU<U6U0U.U0U7U@UHUMUHUEUFUNUgUiU[UFU/TkT<SmSHS+RqS,SVSpT$T-T-T#SkSUS/RsRlRoS6SW", "P;P.P<P=P@PCP@PHP=P,OtOXOBO5O/O5O:O9O=O?O7O3O/O+O/O*O1O'O!O;OGOEN}MWMAL,LyMDMTMnM~N*NHNgO$O7OQObOUO0N|OPOBO4O)NzN{N~O%O,O8OGOVNnO:NtOUPcP-OlO6NGMfM8LrLULCL8L/L&KzKsKpKwL8LFLNLOLELELqMUN9NwOFO`OjOnOqOxP'P0P7P<P>P<P6P0P%O|O{O}P*P5" }, RH = { "P|Q+QIR@S.T*TRT]TpU5U`UzU{UcU!TbTWTMTET=T;T'T2X9`-`U_&[uZ)XQVqURTdSlS5S?SGSHSESDSDSDSDSOSkT6TgU.U#TNS/QPOmP+OKOMO?N'P5R`TBTBUYV-VAV|WqXTY2YdZ-ZEZMZMZMZLZLZLZLZKZKZKZJZHZ;Z0Z!YnYZYDY,XoYAYmZ!YbXfW7UQSyRgR,Q~QrQfQZQNQDQ:Q1Q*Q%P}P}", 0, "Q8Q;QER%S7TsUIUIUIUIUIUIUITjR6PNOrOtOuOvOvPxUIUIUIUIT<RAQQQrR[R^RURKRIRSR`RmRvR}S$S&S&S!RtRaRGQ~QVQ6PwPfPZPgPdPePjQ5QtR8QkPsP+ODO?O>O=O>O>O?O@OBOEOGOIOKOMOOOQOTOVOWOYO[O[O[OYOXOUOSOPOMOLOPO_P!PXQ6QTQXQPQGQEQCQBQAQ@Q?Q>Q=Q=Q<Q<Q<" }, RK = { "I~IiI3GZFeF@F?FMFGEkDFB[A:@E@E@E@E@E@E@E@E@E@EA.BKCvE@F^GSGWHJIjJuL>MAM>M8M:M@MAMAMAMAMAMAMAMAMAMALfLCLELiIlJ'I{ImLxJuIgJAMAMAMAMALlK[JjJ(IPI*HoHgHgHhHiHjHkHkHlHmHnHnHqI!I.I<INIcI{J9JXIVH%FIE)D9D/DdEcFlG`GyH6HOHhI!I8IKI]IkIvJ!J!", 0, 0 }, RA = { "S{T'T>T]T<RyR6R&R&RPS_U6VVW}YXZ5ZCZMZUZ]Z`ZlXkT^NNL[L5LTMPO%OWOJO)NTMfLvL?L!KmKaKYKWKWK;JII.GNF&F`I=M&OoQ9Q=Q&Q*Q&R2R0PaNgL>J<J+KBL#LELXLfLmLoLpLpLoLoLnLnLmLlLlLkLkLjLjLgLdLbL^LYLSLLLDLZMPNkPDR)SZTfUDUVUIU8U&TsTcTTTFT:T0T'S~SxSx", 0, "N+N)M~MNL[KoKgKjKsL*LELTLRLXM`NmO9O8O7O6O6NGK8N;SQSmR<PLOiO=NMMzMcMOMAM<M5M+M#L{LwLvLvL}M2MOMuN>NVNdNhNiNmNbNcNbN]N5MWM^N?NpOFOiOiOeO`O[OXOTOROQOPOPOPOPOPOPOPOPOPOPOPOPOPOPOPOPOQOQOROTOROQOPOOO@NsN?M|MsMwMyM{M|M~N!N#N%N&N&N'N'N'" }, LH = { "TXTdU&UQV(VeWXWtWMW?W1W#VjVTVSViVwVtVrVpVoVEU9T-RcQbQ.N~LRK4K7K=K7K.K'K7KDKJKLKNKOKOKOKRK<L'MBOmQCQ:RZRpS-S9S:S<R{R:Q1P0PRQ!QBQ_Q}RFRaRvS*S7S?SCSESESFSFSGSNSXShSyT-T9T:T4T/T)S~SvSlSaSUSIS;S-R{RlR[RKR:RLRtSMT-TeU1UFUGU6TuTiT`TXTX", 0, "NuNrNlNOMiLOJ[ItItItItItItItItItItItItItItItItItMRS1U!S4QtQ.P`PVPjQ'QBQTQ`QgQmQrQtQuQuQzR4R5QxQ>PJO]O3O%NyNuNuNuNzO&O2OFOEOMOVOaOiOoOtO{P'P1P<PGPPPVP]PcPiPkPMOuO4NUN0N+N=NGNRN^NiNsN~O*O4O<ODOKOROXO_OdOgOdOYOJO7O'NwNqNoNrNsNtNuNu" }, LK = { "I0H{HGG`FwF<EzF'FeFxFkF5ECDICZC+B~BzBvBsBrBQAR@O@EAcD'G)K(MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAKZK!LlK/K%JnJeJdJ]JpKFLPMJL*JXIEHEGNF]F!EJDvDJD(CoCgCgCgCgChCGC1C!ByB|C)C:CCCKCVCcCrD%D8DLDbDyE4ENEiF(FDFbF@F#EhE_EiF-FbGFH.HkHyI'I0I0", 0, 0 }, LA = { "Q4Q<QPQjQyQjQ$PYP9OyP)PgQlR}SwTFTTTZT`TeTfUGW;Y@]/[YYQYGWqUVT$S#R>QWPxPgPZPUPTPSPRPRPRPNPMQFR?R_QbP%NOMvMOM@MAMHMtN`ONPGQhS(T8U;V-VgW1WVW{X@X[XoXuXsXrXqXpX{Y%Y&XzXiXVXKXGXCX=X6X-X$WvWjW]WNW?W0V}VmV[VJVDV+U_U&T=SOReR&QUQ>Q:Q7Q4Q4", 0, "P3P4P5P@PZPzQ%P}Q?QKQWQcQsR'R'QtQjQlQnQoQpR1R~SfQBL(J;L*MiN[N{O#NoNZNEN3N'M~MyMuMrMrMrMlM]MHMKM}NwOdP+P7P=P?P?P?P=P:P3P!O}OsOfOXOMOEO?O8O/O&NxNnNgNaNZNUNONNNjO=OvPKPjPmP_PUPMPDP:P2P)O~OvOoOiOcO]OWORONOLOQOZOhOuO~P(P-P0P2P2P3P3P3" }, RT = { "P%OfP^Q*QHQ@QGQEQ*PUP=PFPOPUPXPWPWPQPFP<P2P+O}OmOaOCP&PGPyP7QgOhPmQ3QWPdOPN%N8NJNqO}O5NFOWP*P%O;O)NiOFP1O|OgOUO>O;O;O<OAOKOZOkOjOiNuR$V4XVYkYvZj[+[([&[)[-[1[5[:[A[J[S[W[H[3ZcZ,XjV%SNR-Q,P*O|OxOvOtOrOoOxO}O~O{OrOcOQO5O7O>OEOLOQOV", 0, 0 }, LT = { "QGQ>Q3PhP1O5NjNlNaNSNWNmO&O>OUOXOYOrOyOzOzOvOnOaODO8N{NgOEOTOkQ0PtP`P;O%OZOlOZOkO}P&PwQ(PyOmOVPEQWQxQyP_PlP|Q,QEQKQRQ[Q]QNQ2PoPvPhP;OXQ%Q%PiPwPtQ#Q5Q@QAQ=Q5Q*PzPjPYPKPCPDPHPJPGP3P8PPPtQ7Q_R/RYRyS2SARyR@Q|QfQZQYQdQyR0RTRjRlRbR0Qf", 0, 0 } },
			roll = "OAO?O>O<O:O8O7O5O3O1O/O-O+O*O(O&O$N{NvNnNkNiNgNeNdNbNaN_N]N[NYNXNWNUNTNSNQNPNONNNMNLNKNJNJNINHNHNGNGNGNFNFNFNFNFNFNFNFNFNFNFNFNFNFNWP?OHOzQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQbQb", drop = "RcRqS=S|TpUrV}X1YCZR[Y]V^C^z_;_C_I_W_c_m_p_r_r_s_s_D^'[5Y,W&U=T.SSS!RSR0QwQoQoQoQoQoQoQhQUQ;PxPUP4OsOZOLOJOJOKOQOTOWO[OuPTQORYSjTuUrVXW<W}X[Y0YRY_Y_Y_Y_Y_Y_Y_Y_Y_Y_Y_Y]YNYCY4Y#XmXVX?X&WhWKW/VoVPV2UqURU5TuTYT>T%SkSTSAS0R~RsRjRcRc", ahead = "O_O_O_O]OWOPOFO;O/O!NrNfNZNPNINDNBNBNBNBNBNKNiO8OoPNQ.QhR:R]RmRmRmRmRmRmRmRmRmRmRmRmRmRjRaRRRBR0QyQgQVQHQ?Q<Q<Q=QGQZQtR5RTRsS1SFSSSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSVSV", side = "O_O_O_OeOuP1PQPxQCQoR=RfS/SOSiSyT!T!T!T!T!SySeSER|RPR#QTQ-PkPUPHP=P2P(O|OtOmOgOcO`O_O_O`OdOjOqOyP$P,P3P9P=P>P>P>P=P;P8P4P1P-P*P&P$P#O~O}O|O{OzOyOxOvOuOtOsOrOqOpOoOoOnOmOkOjOjOiOhOgOgOfOfOeOdOdOcOcObObObOaOaOaO`O`O`O`O_O_O_O_O_O_", yaw = 0, } },
}
]==] })
table.insert(NEW, { path = "ReplicatedStorage.WeaponStyles.Mace", source = [=[
-- Elysium: the Mace's own way to fight (light chain, heavy, critical), cut out of the approved films.
-- Made by tools/animlab/styles_bake.py: do not edit. Movesets lays it over the moveset of the same name.
return {
	guard = { R = { 0, -10, 0 }, W = { -1.4, -21.5, -0 }, N = { 1, 29, 0 }, RS = { 69.7, 17.6, -5.6 }, RT = { -12, -0, -0 }, RE = { 30.3, 0, 0 }, RW = { 8, -10.9, 5.6 }, LS = { 32.3, 17.8, -0.8 }, LT = { 9.1, 0, 0 }, LE = { 46.8, 0, -0 }, LW = { 12.3, 0, 2.3 }, RH = { 9.4, 0, 8 }, RK = { -51.1, 0, -0 }, RA = { 41.6, -0, -7.9 }, LH = { 44.8, 0, -5.5 }, LK = { -55.8, 0, -0 }, LA = { 10.8, -0, 3.9 } },
	light = {
		{ id = "MaceShoulderBlow", type = "blunt", f = { 32, 4, 22 }, pause = 20, zone = "high", lunge = 1.5, gap = 3, fastest = 1.222,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,16,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58},
			pose = { R = { "O_O`OcOhOnOtOyO~P%P&P'P&P&P&P&P&P&P&P&P&P&P&P'P'P#OvOhOUODO5O+O%N|NwNtNsNsNsNsNtNuNwN|O$O*O0O7O>OEOLOROWO[O^O_O_", "NVNRNHN;N*MvMgMYMRMRMZMaMdMdMdMdMdMdMdMdMcM`MZMTM^N#NWO8OwPSP~QCQfR&R9R>R:R7R3R0R)QxQdQKQ/PmPMP-OjOLO1NxNfNZNVNV", "O_O_O_O_O^O]O[OYOXOWOVOUOUOUOUOUOUOUOUOUOUOUOVOVOWOZO^O`ObOdOeOeOeOeOeOeOdOdOcOcObObOaOaO`O`O`O_O_O_O_O_O_O_O_O_" }, W = { "OPONOPOSOVOXOYOXOVOPOFO>O9O5O0O/O.O/O/O0O3O7O?OKO[OoOzP#P7P3P#O=O%O(O)O&O&O'O(O&O!N|NyNuNqNpNqNuNyO,O%O+O0O6O;O>", "M?M@M3LwLVL3KmKOK9K/K2K6K9K:K7K4K2K1K/K-K+K(K#JyJpJiK$KOKqLtN=P=PzQMQyR@R]RnRvR|R{RpRYR8QkQ<PjP:OiO>NqNJN*MmMYMQ", "O_ObOkOyP+P<PMP]PiPpPqPqPqPqPqPqPqPqPqPqPqPqPqPqPqPpPiP`PRP>P!O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "OiOjOfO`OYOSOMOJOIOKOROXO]O`OdOdOeOeOdOcObO^OWOOOFO@OCOLOJOXOlPDPZP[P^PaPaPaP`PaPdPdPcPcPbP]PVPNPFP5P6P.P'O~OyOw", "RmRqS/S]T9TwUUV-VUVkVjVfVdVcVfViVjVkVmVnVpVsVxV~VyVWUiT_S]R(P>N*M-L>K^K3JwJgJ`JZJ_JsK9KlLMM5M|NgOOP4PsQLQzR?RTR[", "O_O]OWOOOEO;O1O(N~NzNyNyNyNyNyNyNyNyNyNyNyNyNyNyNyNzN~O&O.O:OKO^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "W7VsVuW2WqYFZk[5[W[r]*];]H]P][]]]]]]][]Z]X]T]N]E]9].]-]9]FZHZi[A[0YwY/X`XrXeX(W3V=UIT]S~SSS@SBSWSxTATvU^V]X0X=WZ", "QVQPQKQGQGQUQZQVQQQLQEQ?Q:Q8Q8Q=Q?QCQFQKQQQXQdQrQxQlQDP{P|QXR7RoRmRvRuRxRlRmR|S/S9S=S<S5S+R|RqRhRbR^R_RfRrRpRXR?", "O&O2O>OIOPOHOHOQO]OhOuP%P0P8PIPPPTPWP[P^P`P`P]PWPZPqQEQxR%QQP|PNPZPZPgPoQ)Q3Q1Q.Q2Q=QNQgR&RCRZRgRgR^RDQxQFQ!PqPf" }, RE = { "RzSDSPSPS3QwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwSpRwR!QjRLRIRYQuQpRQSRTSUSVNW@X#XKXYXKX&WNVTU4SLQXQWRX", 0, 0 }, RW = { "PRPKP1O]NXLzK@I1GaG%G(G2G6G7G4G1G0G0G0G0G1G4G8G?GBG?G1G4GWFQFWFRFeFYFcFKFRF,E>D3C#B%ADA/AIBJDQGeJpLvNIOkP~Q7PxPL", "NMMnLlKJJ-IyJ2IzJ2JOJfJxK*K5KFKJKLKMKNKOKNKMKJKFKDKGKMKFK:K=L2M&M9M@MNMGMXMPM3L~M8M{O(POR)S_TuU>TZS.QMP'OHP*P6Ow", "P:PUPsP}PLO2MvK{JVJ!J0JDJQJXJ_J`J`J`J`JaJbJdJhJlJnJlJaJ_K#IiJRK7KcK_KzKUKwK)I-FQCqA<>v<`:K7}4r0y-C*})V(t(b(8(1(?" }, LS = { "S1S,R}RpRiRlRyS1SJSeS~T<TXTtU`UzUrUNTkSpRfQmQCQ!Q0PCP#OcOIO#NTN)M_M$LLL'KmK]KNK9JvJaJ2I&HAHpIeJ#J!J,JJJZJjJzK/KC", "QXQ[QfQwR0RGR[RiRlRgRYRIR9R,QoQfQbQ^Q[Q[Q`QlR!R7RBRIR<R&QeQAQ!PlPpQ%Q7Q<Q5Q'PuPjPhPgPwQHQtR/R?R[R{S5SISTSYSVSIS2", "OVOIO4NvNXN=N&MuMqMwN%N6NGNVNsN|N}N}NzNuNvN}NyNrNJNRN9M|MeMEM$LXL8KcK0JfJNJBJCJJJ[JtK7KUKtL0L=LKL[LgLoLyM&M0M9ME" }, LE = { "TgTuU-UEUWUcUeUaUYUNU@U.TuT]SsSYSdT0T{V'W?X6XFXIWlX?X7X-X,X6XKXVXUX=W^VhUmT~TDS~SuSgS}T|UZU,T:T.TATCTETNTZTkT~UB", 0, 0 }, LW = { "P~Q#Q%Q&Q&Q&Q$P~PyPrPjPbPYPTPPPUPYPaPjPtQ#PePOPCP@PCPCP<P5OtO;N[N:MvMTM<M,MYN?N{OMOvP:PXPtQ0QGQ^QqQ{R(R/R2R3R0R.", "O_O_O_O_O^O^O_O_O`O`O_O_O^O]O^O^O_O_O_O_O_O_OaOcOeOdOeOgOjOtP,P9P=P?P=P8P3O~OoOeOaO_O_O_O_O_O`OaObObOdOfOgOhOhOi", "OvOjO[OPOIOJOSOfP!P>PUPePlPhPKP7P.P$OsOcOONzNJN)MqMfMUM:LvLFKrL9LQLqM8MZMtNANjO1OKO^OhOlOjOjOnOtO{P#P1P<PFPNPTP]" }, RH = { "PaQ9Q_R#R=RNRRRIR<R1Q}QrQnQpQtQvQwQxQyQ{QlQyScV!WIWUVVUgUVVUVxW8W]X%XFX]XeXcXaX_XVXEX+WgX&X*WqW@VVUdTwT@T4T,T)T)", 0, "PRPfQ,QUQzR3R2QsQAPlP=OzOnOnOnOnOnOnOnOnOyPaQtR!PVOENyNlN~OSP$PNQ!QUR'RGRXRfRsS!S'R|RjRRRIR1QiQ;PjPEP0P)P)P)P)P)" }, RK = { "J+H{HAH%G{H%H1H9H(GpGlGlGkGgG^GXGVGTGQGOGTFxEQDpE]GvK7MAM5K/JJIoI-HLGzG_GYG_GdGkGxH5HZI/H^G~GBFxFqG-GbHJHfHxH~H~", 0, 0 }, RA = { "T2TMTNT=S~SdSYSiT3TVTmTxT}U!U'U*U+U,U.U/U8UNT`RyPrN_L_KMLKMdN.NNNoO,O=OCO@O<O7O1O)NzNiNRNMNxOcPYQKR)RCR:R'QxQtQt", 0, "NlNZN=MxM^MQMWMsNCNqO=OYOeOeOeOeOeOeOeOeOZNyN4NjOYOpO~P-P%OfOSOFO=O8O7O9O8O4O0O-O'N}NtNlNyO#O&O'O-O6O=O@O@O@O@O@" }, LH = { "TRTQTJT=T%SnT!T+T3T;TBT@T6T#T)T,T-T/T0T2T*SfS*R1Q-P%NzM{M9M6McN(NLNlN~O#OOPPQmS/T8TlTbT@SxSPS)R_R8QqQOQ3PyPiPdPd", 0, "O'NzN^N4M`M(LOL7L8LOLyMON%N@N>N=N=N<N<N;NCNbO7OxPSPnPmPZPAP,O}OwOqOmOpOzP%OyO^O/N[N@NJNdN}O7OMObOtP&P3P>PEPJPLPL" }, LK = { "IXIUIOINIZI]I&HUH,GhGSGOG]G|GrGnGkGiGfGcGXGGG@GVH3I-J=KYLcLuL:KdK$JFIwIdHiGTFDERE2E<E^EtF3FUF|GJGxHHHvIBIdI|J'J'", 0, 0 }, LA = { "PoPrPyP~P~PxPwQ&Q>Q_Q}R:RLRPRSRURVRWRXRYRmSFT0TrU>UUU]URU>U>UUUlV-VLVhV{W<WHW<VkV%UEU4U?UEUEU@U6U(TtTcTPTBT7T3T3", 0, "P)P0PEPfQ2QaR&R5R3R!QbQAQ!PoPoPoPpPpPpPpPkPYP6O[N~NYNSNeO!O:OHOQO[OdOeO]OSO]OxPEPgPsPjPVP@P+OrO^OKO;O.O#NyNtNrNr" }, RT = { "NBNtOQP9PhP5OQOgObOIN~NXN<N'MjMfMeMeMeMfMhMkMpMvMzMvMnMhMmNQM3KwK/K.JwJzJ8J:JxKjLZMLN=O,OrPTQ+QOQcQfQGP]OIMkMMMk", 0, 0 }, LT = { "P^PSPJPHPLPUPaPjPrPvPwP{Q'Q2Q]QpQlQYQ>Q)Q+Q@Q]Q{R/R>R=R5R(QpQ^QXQiR$R?RVRgRpRtRsRlRiRaRVR_S)SgT<TeU.U]UyV0V<V?V4", 0, 0 } },
			roll = "NiNfNdNaN_N]NZNXNWNVNUNTNTNTNTNTNTNTNTNTNTNTNTNTNTNTNTNTNTNTLmKYJ[JKJKJKJIJCJ9J+IxIdIMI4HvHYH:GxGVG4FoFLF*EeEBD~", drop = "RNRQRXRcRpR~S/S=SISRSXS]SaSeSmSqStSvSxS{S~T$T(T,T1T6T;TATITRT]TnU0UVU|V;VFVFVFVFVAV5U~UdUEU#T]T8SrSOS1RtR`RSRNRN", ahead = "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_OfO{P>PgQ5QcR/RQRkRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRw", side = "O_OcOoP$P;PUPqQ/QIQaQsR!R&R&R&R&R&R&R&R&R$Q|QsQhQ[QNQAQ4Q)P}PwPpPiPbPZPSPLPFP?P9P3P-P'P!OzOuOqOmOiOfOdObO`O_O_O_", yaw = 0, } },
		{ id = "MaceBackswing", type = "blunt", f = { 34, 4, 10 }, pause = 22, zone = "high", lunge = 0.2, gap = 3, fastest = 1.333,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,15,17,19,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48},
			pose = { R = { "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O]OVOOOFO>O8O6O7O9O<O?O@O@O@O@O@O@O@O@O@", "NVNcO(OYP8PxQXR3R^RvRxRwRwRwRwRwRwRwRwRwRwRxRzR{RlRAQbP{P;OeOJO?O6O0O,O,O/O1O2O4O5O6O6O6", "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O^O^O^O]O^O^O^O^O^O_O_O_O_O_O_O_O_O_" }, W = { "O>OBOFOKOROXO`OzOmOtOzO~P%P(P*P)P%OyOvOtO~OsOuOzP+P5O{OrO`ODNqNGN.MlMPMfMyN-N:NFNPNXN_Nb", "MQMfNDO@PNQfRyT%TrUFUSUXU`UfUpUwU{U}U~V#V8V)V2V@VaVaV8UeU3S|RTPQO*M`L;KOJvJWJVJ^JcJfJgJf", "O_O[OSOGO8O)NwNiN^NWNVNVNVNVNVNVNVNVNVNVNVNVNVNVNVNWN^NgNrO(OAO^O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "OwOtOqOmOhOcO^OJOSONOJOGODOBO@OAODOJOMOOOGOOOMOJOAO>OUOcOvP2PWPwQ*Q@QRQBQ3Q&PyPqPiPcP^P[", "R[R<QAOyN8LHJ[I#GkG$F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{GJHZIiKGM!N~PHQmS/SuTITeTgT`TZTXTWTX", "O_OaOfOmOvP!P+P3P:P=P>P>P>P>P>P>P?P>P>P?P>P>P>P>P>P>P:P5P.P#OqO`O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "WZVPT}SVRySHTTV.W$W<W@W1W,W,W0W5W>WUWaWnW}X:XTXnY'XvXyY,X|Y7Z2[*[o[o[TZ{ZHY|Y`Y0XjY/YZYd", "R?Q}QNPfOrO3NkNsNtNuO*ODOWOdOlOmOrP$P1P1P=PtQ7Q=QMQjRGS*SRT)T$SnSNSVS`SQSCS6S(S,S2S0S+S,", "PfPbPoQBR=SIT5T#SsSgSJS%RgRTRBR:R2R&QyQ|QtQBQ'Q'P{PeP1OWO6NhNtO2OYOROKO]OnP!P2P2P1P7PAPE" }, RE = { "RXT0VFXqZx]3]k[RY_X5VxV:UmUPU7U-T{T`TJTRT@S&R5Q~Q@PwPwPwPwPwPwPwPwPwPwPwPwPwPwQCQiQEPwPw", 0, 0 }, RW = { "PLOsO%MrL>JJHDF6EFE>EHEQESEOEFE@E;E+E(DqDhE1EHE@E^F,F&E{F8F=FQFsG5F~FrF~G1GGGeGVG8GsHSHN", "OwOKNsN@MvM[MYMWMFM8M<MIMVM`MjMnMpMtMzN)N7N:N?NFNJNGNONaNoNgMoM<LfL^LPLGL-K`K+J9I_IjJ%J&", "OKOYObOSO%N/L|K-IoISIkJ0JCJKJIJAJ:I|I~IZIRJeKNKOL+LbLoM/MhM[L6KzKcKFK,K2K.K(K'JOIwJZKEK@" }, LS = { "KCKIK<K1KiKhLBLkM)LyLbL<KmK?JLInIII8I9I>I<IcIzJ)IxI{J)I~IaITIvK$LcNkPaQIQkRERmS1SJS[ShSv", "S2RgR(Q/OsNnM[LUKpKMKKKVKfKuL1LBLMLZL_LdL^LlLmLnLpM9N)O#P,QFRgSoTMTdTGT1T%SdSIS2R|RnRdR^", "MEMWMfMcMAM&L_L:L$KkKcKXKJK;J}JlJdJcJaJ^JSJ_J_JZJQJ`J|K6K>KIKfL8LcLsL=K}KzKhKiKtL'L7LDLL" }, LE = { "UBUvVWW0VyWGW-VkVYVaVpVwVxVuVdVGV$ULU=U.TvTYT9SxScSQSOS[T0TzUuVSVYV#UIU[UuUoUeUWUIU@U:U2", 0, 0 }, LW = { "R.R.R3R1Q|Q[Q9PkPIP$OaOGO6O-O,O;OQOuP#P0P1P5P:PAPCPAPEPRPwQ[R^S`T@TKT)SQRwRAQzQ^QHQ:Q0Q)", "OiOjOjOiOfObO`O_O_O^O]O]OZOYOVOVOWOYOZO]O]O^O_O_O_O^O^O_O_OYONOFOOOlP%P(P!OxOqOkOgOdOcOa", "P]PcPdPYPHP/OuOiOfOnOqOtO|P)P=PIPMPDP>P.P)OuOgO^OgOsOuOiOINzNTNUO-P+Q%QLQYQcQ]QLQ7Q#PnPV" }, RH = { "T)T1TBTVTcToU3U<U3T|TfTKT2S}T$T'T)T,T-T-T%SnS}U'UmW/WcW;W*W(W!W#W(W/W6W;W<W8W4W0W-W*W)W)", 0, "P)P5PWQ3Q}R{T$TdTwTPSQR.PwPKPLPMPNPOPOPOPBP^RmUIUIUITYRdQDPeP<O}OaODO+NpN[NIN9N,N!MxMvMv" }, RK = { "H~HwHgHVHQHIGkG.FKEnEEE1E9EUEMEGEBE<E;E9E:DrDQDnEaF{HLIkJ2JCJ[JZJRJFJ:J2J1J8J@JHJPJUJWJW", 0, 0 }, RA = { "QtQsQpQgQSQ3PyQ,QgRiSsTqU@UGUJUNUPUSUTUUU^V%UUS!QXORN+MkM|MwMiMhMiMlMnMoMmMiMdM^MYMUMTMT", 0, "O@O8N}NWN(MNM&LhLYL`M+MuNdO&O&O%O%O$O$O$O-NsM<L:LmMmNCNYN~O6ODOPO]OhOqOzP%P,P3P9P>PAPBPB" }, LH = { "PdQ8QXQzRIS)SlTHTvU6U>UBUEUGUKUOURUVUVUWUQU;TwTMSlRdQ@OsNPMJLrLdLYLPLHLDLHN3OrQCRSS;SNSN", 0, "PLPEO{O9NHMbM@MWNIO=OxP1P2P2P3P3P4P5P5P5P(OZNvN(MDM,M;M_N'N@NEN;N/M}MmMYMMM@M>MOMxNINaNa" }, LK = { "J'HnG~GEF|FbFMF9EqETELEHEDE@E9E2E-E'E&E%E#E!E'E9EdFSGdI1JkL;M3MAMAMAMAMAMAJiHdG5F>EzF!F!", 0, 0 }, LA = { "T3T]U!U5U-TgT;T'T/T4T3T3T4T6T9T<T>T@TATATJTbT{U/U;UUU{V3V(UdUGU@U@UAUBU@USV9VPVIV5UyUiUi", 0, "NrN{ODP%PiQ?QMQ/PMOtONOAOAOAOAOAOAO@O@O@OHObP0PkQLQyR$QeQ9PtPiPoPxQ&Q2QAQLQqQ}QgQ5PcPLPL" }, RT = { "MkNHOQQ*S!U3W8WwX8XTXMX$WaWIW3W-W)W)VwVmVFUETqTVT/SxS?RfR*QLOeN+LBLfM7LuLdL]LXM+MQM*LQLO", 0, 0 }, LT = { "V4UkU&T3SERVQwQ@PxP[POPHPAP;P*OpORN~NpNdNJNONBN/MjMdN%NCNtOdPbQTR5RkRuRSR,QZQ2PrP`PVPPPL", 0, 0 } },
			roll = "D~D_D?D#CeCKC5B~BnB`BUBOBMBMBMBMBMBMBMBMBMBMBMBMBMBMBMBMBMBM@]>u=D>.>.>.=}=S<o;w:m9V856k", drop = "RNRVRnS2SZT)TUT}U@UVU_UdUiUnUvU}V&V-V.V0V1V1V2V2V-U|UiUTU@U1U*U-U5UBUNUXU]U]U]U]U]U]U]U]", ahead = "O_O[ORODO4O!NkNXNHN:N1N.N.N.N.N.N.N.N.N.N2N?NRNkO(OCO[OqP#P*P*P*P*P*P*P*P*P*P*P*P*P*P*P*", side = "O_OYOMO9O!NeNHN.MtM`MSMNMNMNMNMNMNMNMNMNMOMTM[MeMoM{N*N5N@NJNSN_NiNuO#O.O9OCOLOSOYO^O_O_", yaw = 0, } },
		{ id = "MaceRisingBlow", type = "blunt", f = { 18, 4, 18 }, pause = 8, zone = "mid", lunge = 0.55, gap = 3, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40},
			pose = { R = { "O@O@O?O>O=O;O:O9O8O7O7O7O7O7O7O6O6O6O6O6O=ONOdOvO}O}O}O}O|OzOwOrOnOjOfObO`O_O_O_O_", "O6O4O-O$NvNiN[NNNCN:N5N4N2N3NDNdO.OXP#PCP`Q!Q=QPQVQTQSQQQHQ3PrPLP$OYO4NtN_NVNVNVNV", "O_O_O_O`O`OaOaObObObObObObObObObOaOaOaOaO`O`O_O^O^O^O^O^O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "NbN`NXNLN;N)MsMbMSMIMBM@MDMJMPMUM[N)NQNYO6OFOMObP!P=PMPNPDP5P#OkOTO>O)NsNbNSNINAN:", "JfJhJqK#K6KLKeK|L4LCLJLGL>L2L)L3LMM.N3O8P[Q.QHQfR&R:RGRLRAR'Q^Q/PZP(OUO*NfNONJNNNQ", "O_O^OZOUOPOJODO?O:O7O6O6O6O6O6O8O<O@OGOQO^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "P[P^PdPnP{Q-Q<QJQUQ_QdQeQbQ^QYQUQPQ1PpPjP9O}OhOKO/NxNlNlNtO#O4OFOZOoP%P6PDPOPWP^Pc", "TXTZT[T]T]TZTXTTTOTKTHTJTSTZTPT(SER@PzO]N(M;LeL6KrK_KRKNK_L-LkMYNMOCP3PvQJQeQjQgQd", "O_O`OaOdOgOkOoOrOtOvOwOwOwOwOwOvOtOqOmOgO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "YdYkYhYaYXXmXFX<XFX[XvY:Y<Y9Y,XrX7SgQ7QBX0YSZ<ZLZdZ~[>[_[WZwZ0Y=X6ViU&S@R)Q=P`P3Oo", "S,S.S0S2S3SBSKSPSNSGS:S&S1S@SHS?S=S_SVS~SNS@S%RaRMRDR>R?R2QbQ2PxPnPgPaPePpQ(QHQyRY", "PEPIPLPQPWPOPMPQP[PlQ%QDQCQ@QEQ[QlQYP^QDQ_QYQbQqQsQmQcQTQSQuR:RFRGRERCR,Q]QHQ@Q6Q)" }, RE = { "PwPwPwPwPwQfR0R;R0QtQTPwPwPwPwPwQJUKWkX2S.R%Q5PwPwPwPwPwQ_SdV1XBZH]5^Q_%^m^A^)^3^K", 0, 0 }, RW = { "HNHCH.GuGcFNF&F/FPFwG=GnGiGWG1FPE'Ac@ZBpF{G:G9F{F|G1GTG|H,G`G+FzG'G`HpJGK{M4N&NMNf", "J&J&J&J+J8J2JEJdK+KQKuL=L1KqKOK4JqJaIlIWMwMCLqLZLjL{M0MEM?LkLMLTLhM&MCMZMNL~LNL6L7", "K@K5J~JiJ[I8HmI'IaJIK,KzKkKEJcIgGbC(B-DgLmLGKrK>KNKsLJM$M(L3KAK8KVLLMZNUO+OPOuP.P;" }, LS = { "SvT0TPTsU4UIUPUHU5TuTNS~SIRmR1QbQ:P`OrNuM?KmJ;HmG]F_FTFNFbG+G_H<H|IaJFK.KpLGLmM0MT", "R^RWRRRLRDR9R*QuQ`QHQ2PzPePNP5OtOSO1NoNYNINVNoO$O/O:O;OBOROoP7PcQ3Q`R)RGRXR^RYRRRI", "LLLQLWL^LhLsM%M6MHM]MoN$N8NRNmNzO#NzNkNVN!MdMKM2L|LtLbLXLYLfLyM2MIM^MnMyM~N#N#N!M|" }, LE = { "U2U!ThTPT?T;TET_U&UPV#VTW,WfXAX[XeXhXjXpXzY'Y$XbX0WoW#VPV.UtUeUZUXU^UjUwV)V>V^V~W;", 0, 0 }, LW = { "Q)Q$P}PyPtPnPfP^PUPOPHPBP?PCPMPIPFP@P!OJNeN2MbM;L}LlM^NOO9OsPIPyQIQuR=R[RqR}R}RqRc", "OaO`O`O_O_O_O_O_O^O]O[OZOZO[O]O^O`ObOlP!P8P>P>P8P.O~OkOaO]O]O^O_O`O`OaOdOhOmOoOoOn", "PVP=P'OvOrOwP(P>PXPoP}Q%P|PpPYP*OHNNMALFL2LXM)MZN.N^O/OUOmOvOvOpOjOjOqP$P9POP[PaPe" }, RH = { "W)X1XYX&VgUDTYTeTqTxU<V]X1Y%Y'XQWmWVWSWCVwUvTGSST,TWTWTXTTTMTHTFT$T*U'U2TlT4SgSgSg", 0, "MvMqN7OLQ-QqQ=O~O$N`O@PnQAPaOtODO)O5OlP;P`P{Q*Q8QQQiQyR+R4R5R/R%QgQDQ-PkPKP4P,P-P-" }, RK = { "JWHQF>DoDQE#ENE?E9E7DcD&D1E/FfHQInIWI,I-IIJCL(L{KmK*K*K+K:K^L.L^MALiJ@I!HIHKHqHqHq", 0, 0 }, RA = { "MTN;O{R$S^TSU,U?U:U3U7T7RKP_O0N(M^N9NiNvNzNlNBMYM!LWLKL?L2L$KnKUL3MWO+PHQOR3RDRCRC", 0, "PBP*OtO`NwN1NBO>O}P7OfNzO)OFOQO[OkOkOZOKO9N{NZNAN8N2N(M|MuMsMvM}N+NENfNzO-O8O=O<O<" }, LH = { "SNSRSZScS_T8TgU<UyUwU`U,TPSjS$R:QSPzP^PVP=O_NZM{N=NPNHN2NDO*P=P}Q9Q6Q;Q>QAQCQCQCQC", 0, "NaNDMWLRKQJ;ItItIxKLM@NUO=P-PmQ7QGQIQEQDQ@Q3Q#P}Q/QEQUQJQ+PaP4O`O;O8OIOYOfOmOpOqOq" }, LK = { "F!F$F0FQG8G.FkF.EEDmDbE#E-EIEyFZGBH$HMHfI8J@L,M#L(KNKQL=LiLCJxJ?J2J6IwIbISININININ", 0, 0 }, LA = { "UiUbUDTeSfRIQ|R.RJSgTcU6UhV1VCVJVKVFV:V)UjU0T5S8RiRPRGRSReS!S;S=S<SGSdSyT)T-T-T,T,", 0, "PLPdQBR2R|SUSMS)RXQuPzP;OlO/NQN*MuMtMyM|N$N0N>N>N*MqMbMmN/NVO(O[P#P'OtOdOXOPOMOLOL" }, RT = { "LOLLLEL3KpL;L$KBJMIUHfGjGxHII5J3KoNCN.NaLiMEO$PqQQR-R[S$S^TYU'ToTJT*S[RXQ?P9O?NPMl", 0, 0 }, LT = { "PLPKPNPVPdPqP|Q&Q*Q.Q3Q<QMQdQwQ}Q~QxQuQxQ|R9R_S#S5S'S5S)R}R{S$S4SJSdSzT-T3T*SrSYSC", 0, 0 } },
			roll = "^w]KZ}YUX4V{UqTyT7SkS[S[S[S[S[S[S[S[S[UJW2XiZPZPZPZKZ>Z*YjYFXzXJWsW;V[UzU7TQSiS$R;", drop = "U]U^UbUhUoUvU}V'V-V1V2V2V2V1V+U~UoU]UGU/TbSmReQ_PqPRPRPRPWPfPzQ5QPQlR'R;RIRNRNRNRN", ahead = "O_O]OVONOEO;O2O*O$O!O'O5OKOfP%P@PWPiPqPqPqPqPqPqPqPqPqPqPqPqPqPqPqPqPqPqPqPqPqPqPq", side = "O_OgO}P@PgQ2QXQyR2R:R8R1R&QuQeQTQEQ7Q,Q#PwPnPfP]PSPJPBP:P2P+P$OzOtOoOjOfOcOaO`O_O_", yaw = 0, } },
		{ id = "MaceCrownBlow", type = "blunt", f = { 39, 5, 50 }, pause = 25, zone = "high", lunge = 0.5, gap = 3, fastest = 1.528,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,17,20,21,24,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83,84,85,86,87,88,89,90,91,92,93,94},
			pose = { R = { "O_OaOfOmOvP#P.P9PBPJPOPQPQPQPQPQPQPQPQPQPQPQPQPQPQPQPQPQPKP;P#OeOHO0N{NqNiNbN[NWNVNVNVNVNVNVNVNVNVNWNXN[N_NcNgNkNoNsNwNzN}N~O!O!O!O!O!O!O!O!O!O!O!O!O!O!O#O&O+O2O9O@OGONOUOZO^O_O_", "NVNUNTNQNNNKNHNENBN@N?N?N?N@N@N@N@N@N@N@N@N@N@N@N@N?N?N>NDNVNpO0OMOgOxP!P'P,P/P1P2P1P1P1P0P0P0P0P/P.P)P#OxOnOdOXOMOBO9O1O*O&O$O$O$O$O$O#O#O#O#O#O#O#O#O#O!N|NyNuNpNkNfNaN]NYNWNVNV", "O_O_O_O_O_O_O^O^O^O]O]O]O[O[O[O[O[O[O[O[O[O[O[O[O[O[O]O]O]O^O^O_O_O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "N:N7N?NONfO%OBOaO}P7PHPPPRPTPUPUPTPQPPPOPNPOPOPPPQPSPWP]PdPiPbPQPGP2OjOFO2NrNaO=O8O7O8O;O=O=O;O5O5O&NtNbNRNDN8N.N'N#M~M}M}M|MyMvMsMqMpMnMmMlMlMkMkMkMkMkMmMtM~N-N<NLN^NoO#O3OAOLOR", "NQNRNONHNAN8N0N)N$M~M}N#N&N)N,N-N-N(N&M|MxMwMuMrMoMkMfM^MSMJMNM[MpN1NoOOP(OVN{NSNKNBN;N5N2N2N4N9N6NGNTNaNkNsNxNxNsNjN]NNNAN7N3N3N3N2N2N2N2N1N1N0N/N/N.N.N-N*N&M}MvMmMdMYMOMEM<M5M1", "O_O`ObOfOkOpOuOzP!P&P)P*P*P*P*P*P*P*P*P*P*P*P*P*P*P*P*P*P*P*P(P%P!OyOrOiO_O_O_O_O_O_O_O_O_O_O_O_O_O^O[OXOTOOOJOEO@O;O6O2O/O-O,O,O,O,O,O,O,O,O,O,O,O,O,O,O-O/O3O7O=OBOHOMOSOWO[O^O_" }, N = { "PcPdPYPHP0OqOQO3NtN]NLNCNBNAN@N@N@NBNCNENENENDNDNBNAN?N;N:NCNZN|O;O^P*PLPaP|Q1PfPjPkPjPhPfPgPiPmPlPxQ%Q0Q9QAQGQKQMQMQLQJQHQHQIQLQNQOQPQQQRQSQSQTQTQTQTQTQQQJQ?Q1P~PlPYPGP5P%OvOmOh", "QdQdQiQrQ}R-R:RERNRTRWRVRSRPRNRMRMRQRSRYR^R_RaRcRfRjRoRvRxRpRSR+QYQ'P:OWN~OGOxP<PDPLPRPXPZP[PYPTPVPHP@P;P9P:P?PIPWPjQ!Q6QHQTQYQYQZQZQZQZQ[Q[Q[Q]Q^Q^Q_Q_QaQeQlQuR#R0R=RJRXReRoRvRz", "O_O^O]OZOWOTOQONOKOHOGOFOFOFOFOFOFOFOFOFOFOFOFOFOFOFOFOFOFOFOGOIOKONOROXO_O_O_O_O_O_O_O_O_O_O_O_O_O_OaOcOeOhOkOnOqOtOwOyO{O}O}O}O}O}O}O}O}O}O}O}O}O}O}O}O|O{OyOvOsOpOlOiOfOcOaO`O_" }, RS = { "OoOVOFO:O*O*O.O1O3O5O8O;O>O>O?O?O?O@O@O@O@O@O@O:O<O:O:O<OBOLOVOSO=O$O'O9OnOnOoOqOvOyOyOwOuOtOuOuOwP%P.P0P1P0P%OuOjOhOqP,PMPdP]PHP@P@PFPOPYPdPoPzQ)Q7QIQcQ}R4R@R9R0R2RLS(T$U6VRWlXd", "RYSBT0T{UiVUWEXSY{[7]$]E]I]I]I]J]M]T]V]Y]Y]W]U]O]O]N]R]^]j]r]u]|]XZ+Zy[r^U_)^o^h^S^D^>^:^0^'^(]w]_];[][;ZcYwY-XIWoWBV}VcVSVMV4UpUTU>U+TvTdTRT@T/S|SlS^SPS@S,RpRVRFR>R?RDRDR>R1QwQV", "Q)Q0QeRlT>U~W^Y7Zi](]q^0^1^7^@^K^b^|_$_,_+_(_$^{^s^k^c^Y^]^z_``J`d^)]u]k]@]'[dZ=XjX<X7XXY.YIY2Y,XYV|UdU&T6S<RGQjQLQKQbR-R^S$RyRbRYRXR[R`RcRgRiRkRkRkRkRkRhRcRXRDR+QnQQQ-P]P,O^O;O!" }, RE = { "^K^b^r^e^&[MYZW?TjR[QFPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwP|UJTjT,QBQMPwPwR:RVRKQ~QMQ:Q_QiRAT:UfV9VoW>WXWUW7V_UwU.TIT#T.TNTbTkToTqTqTqTpToTlTeTYTGT7T5TCTrU_VJV~W#VIUFT/RrQx", 0, 0 }, RW = { "NfNrNeNKN2MuMHL|L}M4MAMGMFMBM;M2L{LhLdL^L]L]L]L^L_LbLeLkLlL_LAL,KoI<G0EUF[G.FkF4ECE7E;EIEWE]ELEPEFD[D/D7D>DMDaDwE-E<EEEJELEIE=E.E$D|DyDxDwDwDxDyD{E!E)E2E4E(DlDGD1D?FIKrNVO?OZOhOs", "L7L3KlK!IwHyH9H4HsItJ_K$K1KEKZKoL6L[LcLhL^LSLEL4L!KqKiKlK|L:L`M1M3JVK@LJLDLnLsLcLaLnL{M'M(M!LwL}M*M%M!LzLzM#M-M8MAMIMSM_MiMpMmMgMdMdMeMfMhMjMmMoMqMsMuMyM}M{MqMEL2J[HuHlJULDMxO2P7", "P;PBPAP:P0OyOQO+O.OBOOOTOTORONOJOAO;O:O8O6O5O3O2O0O0O1O5O7O3O)O)N|L>JNI6JcKdKCJII)H|I1IUIoIrILIZIMGnFiFyG.GQH)HcI;IdJ&J?JTJXJ9IlIRIDI>I=I>IBIGINIWIdIwJ6JAJ#I/G_FeFOHJMeP.PJP6OoOI" }, LS = { "MTMWNWO3OjP=PfQ'Q5Q2Q#PjPWPJPFPKPjQUQpR^R}R|RhR@QbQCQ$PcPGP3P)P+P-P*OxONN>NZN_O7P,P)P*P+P,P-P.P/P0P2P5P7P8P0OSNkNfN^NXNYNYNZN[NbNkNvO*O@P=QzROR&QlQ`QTQLQHQHQKQPQUQ[QaQeQgQeQ`QWQO", "RIRGR-QzQjQTQCQ7Q3Q5Q;QBQFQHQFQBQ4PwPoP]PXP[PePwQ:QUQwR@RfS%S2S0S0S7SLSeT3T9TCTAS:RiRqRsRuRtRnRdRTRBR+R*R.RmTNTiTrT~U1UTUvV7VPVfVyW&W&W$VjV1UrUgUWUFU3T}TiTUTBT2T$SuSkSbSXSPSFS:S-", "M|N&MlM_MNM1LuLdL^LdLqM$M1M;M@MAM;M)M#LuLpLjLaLVLQLBL2L#KqKaKRKFK<K>KKKZKQKPKBJkI:HXHWHXH]HbHfHkHrHyI#IFIlJ[KvL8LDLNLVLZL^LaLeLiLnLtL~M+M,LoLsM.MCMVMiMzN*N3N9N<N<N:N6N1N+N%M~M|M|" }, LE = { "W;WuW7VqVCUqUDU$TrTyU8UdV8VgW0WKWiWeW[W3V~W)WDWtXRXaXhXjXiXfX`XRXBX3W}WeWrV]UVS{QsPwPwPwPwPwPwPwPwPwPwQ6QSRET(TyT}U'U+U7UIU`UyV3VHVYV_VbU|TQT%TPTkT{U/U=UDUDU<U.TzTfTQT?T1T)T(T-T5", 0, 0 }, LW = { "RcRSR@R/Q}QqQiQeQcQeQjQpQuQwQwQuQiQPQHQ3Q(Q%Q#Q!PjPQP9P%OtOhOWOAO$NZM}MLM;MFMWN;OBO|P2PCPOPWP^PbPcPbP`PaPcPhPrPyP|Q#Q(Q.Q5Q<QBQFQHQIQGQEQ<Q.Q(Q*Q)Q(Q&Q$P~PzPwPtPrPqPqPsPuPyP}Q#Q&", "OnOmOlOjOiOhOgOgOfOfOfOfOfOfOeOeOcOaOaO`O_O_O_O_O_OaOdOgOkOnOqOtOzP$P1P<P8P:P:P.OvOhOcO`O_O_O_O_O_O_O_O_O_O_O`O`O`O`O`O`OaOaObObObOcOcOcOcObObObObObObOaOaOaO`O`O`O`O`O`O`O`O`O`O`", "PePdPiPiPhPgPePcP`PZPTPOPLPIPEP@P5P$O|OpOhOaOVOHO'NaNAN'MoMbMZM[MXMRMIMCM[MLMBM>MMN%NcO6OVOmO|P(P.P1P2P3P3P1P.P+P*P)P)P+P.P1P5P;PBPHPOPUP^PhPmPmPmPmPlPkPlPkPiPeP`PZPTPNPHPCP>P9P5" }, RH = { "SgT,T$S[S!R7QFPRO_PFOiN~O(O+O+O+O+O+O.OGOWO`OgOoOuOfQeS=TST|TeUUUsUyViW`XKY3YpZCZcZnZmZmZmZmZmZmZmZhZXZAZ$Y^Y7XiX;WjW9VeVGVCVBW3X,XWXPWnVZU0SlRkR>R?R?R?R=R6R,Q{QkQXQEQ3P~PpPfPbPb", 0, "P-P6PEPVPePnPoPjP]PQP<P+P$O}O}O}O}O}O}O}O~O~O~O~P!P)PuQOQHPpP8OjODOUOgOqO{P(P2P;PBPGPKPNPRPUPYP]P`PaP^PVPMPCP8P-P$OxOqOlOhOfOgOjOpO|P0PGPYPaP^PWPSPTPVPWPXPYPYPZPZPZPZPZPZPZPZP[P[" }, RK = { "HqH$GhGqH<I$J%K<LoK[M)NmNmNmNmNmNmNmNhN8MwMhMYMJM<M7IrHpI/JlMAMAMAMAL;K'J+I:HVH'GfG[G]G]G^G^G_G_G`GfGuH0HOHwIHI}JZK>L'LrMAMAMAKnIYGbF3E7DxE7EyFgG?G?G?G?GDGPGcG{H:HXHyI<IZIsJ'J-J-", 0, 0 }, RA = { "RCRVRgRuR|RyRgRBQdQOP|P<P8P5P5P5P5P5P7PNP]PdPjPqPzQ1Q~Q(OQMeKWJLJ]KpL]M%M>MNMXM[M]M[M[MZMZMZMYMYMXMWMUMQMKMBM7M)LtL_LEL)KoKgKdLFMUNxPMR+S^TrU[UzU|U{U{UzUwUnUaUPU>U)TrT^TKT<T2T/T/", 0, "O<O7O-N{NmNcN_NcNpO!O7OHOPOSOSOSOSOSOSOSOSOSOSOSOROKNiNONiO*O@OXOmOdO]OZOZO]O`OdOhOiOiOiOjOjOjOjOjOiOfObO]OXOTOROQOPOQOROSOTOSOSOROQOLO?O*NrNhNfNhNgNeNdNcNbNbNbNbNbNbNbNcNcNdNdNd" }, LH = { "QCQCQAQ<Q3Q!Q'Q9Q9Q.PxPdPJPlO{O9O9O9O9O9O:OHOTO`OgO]OiO~OuN^MtMIM=MfNLNxO<OVOiOtOwOwP5PzQ|S-T6U$U<U7U.T}TlTWTBT,SrS[SFS4S%RyRvRvRvRvRvRvRvRvRwS:SiTGU-UpVJVlVuViVIUyUYU;T~ThTXTSTS", 0, "OqOnOdOTOBO0NyNiNcNdNkNuO%O0OPOQOQOQOQOQOPOPOPOPOPOTOWOjO}P(P)P%OzOrOmOnOoOrOuOyO~P&P'OwOYO)NJMzMvN%N6NIN^NpO#O2O>OHOQOXO_OcOfOiOlOnOqOsOuOwOyO|OxOoOaOMO;O,O!NzNyN|N~O$O&O'O(O(O(" }, LK = { "INISIdI~JIK%K3K$K0KMKuLALpL(MPNmNmNmNmNmNkNPN9N$MrMkLeK9JBL$LsM?MALEK&J*I;HQGtGFG*F~FEENDRCeC5C#C)C-C9CLCeD&DFDkE2EVEyF:FSFdFjFjFjFjFjFjFjFjFjF1E_E6DwDjDtE:EpFUG>H%HEHfI'I@IQIXIX", 0, 0 }, LA = { "T,T&SqSSS+RUR.QnQMQ0PsPaPRPZP=OsOsOsOsOsOtP#P.P8PAPTQ7QsRIRqS@SsTPUBV1VhW>WqXBXiY%Y/Y?YHY@X~XGWmWTWVWTWOWGW;W,VyVhVUVDV4V(U|UyUyUyUyUyUxUxUxUxV#UwU]U4TZSwS3RQQzQSQ>Q5Q+Q!PwPrPpPp", 0, "OLOPO[OkO~P5PKP[PdPePaPXPMPAP#P!P#P#P#P#P#P#P#P#P#O|OyOhOQOCO=O>ODOLOROSOROQONOKOFOAO@OMOjP:PiQ%Q$PxPlP^PNP@P2P&OxOnOfO_OYOTOQOOOLOJOHOFODOBO@O>OBOKOVOcOlOrOvOyO|P!P$P%P&P'P(P(P(" }, RT = { "MlM.LMKiJ|JOJ1IaI!HBG{GkGcGNG:G(FcF>F7F0F:FDFQFZFnFyG#G!FwFmFfFXFQGrG/FYC_B/BpD>EVESE-DEC[C:C^C]ClE=FYFmG1G_H(HKHqI9IZJ!JFJcK)KNKoL/LJLeL}M7MMMdMyN0NCNSN`NiNmNoNxO*O=OHO=NrN:MILW", 0, 0 }, LT = { "SCS)RtR`RLR6Q}QiQVQEQ3P~PlPXPFP5OqOEO8NwNlNhNgNmN~O5ONOkP+PFPaPxQ'Q1Q:QYQoR_SET3UcVwVuVrVlVhVgVjVnVtW$VcVDUKSRR}RzRxRtRZR?R!Q`Q?P|PcPQP@P5P,P)P,P/P2P4P5P6P7P9P<PBPIPQP[PfPoPxQ#Q+", 0, 0 } },
			roll = "R;QSPmP+OHNjN1MYM+L^L:K{KfKXKTKSKSKSKSKSKSKSKSKSKSKSKSKSKSKSKSKSKSKSIlI8G^EvD5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5D5", drop = "RNRHR6QzQXQ4PlPGP&OgOSOJOJOJOKOKOMOQOSOYO`OcOgOkOoOsOxO}P5PfQNRCS?T:U-UpVXWFX1XnY:YJYJYJYJYJYJYJYJYDY4XxXWX1WfW:VlVCUzUYU@U0U*U*U*U*U*U*U*U*U*U*U*U*U*U*U%TuTbTHT,SkSLS0RtRaRSRNRN", ahead = "O_O]OUOKO>O0N}NmN]NNNAN7N0N.N.N.N.N.N.N.N.N.N.N.N/N;NPNnO3OVOzP<PTPdPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPgPg", side = "O_OaOeOkOsO}P*P4P>PHPPPVPZP]P]P]P]P]P]P]P]P]P]P]P]PZPWPSPNPHPBP=P9P5P3P1P0P.P,P+P)P'P&P$P#O~O}O|OzOyOxOvOuOtOsOrOpOoOnOmOlOkOkOjOiOhOgOfOfOeOdOdOcOcObObOaOaOaO`O`O`O_O_O_O_O_O_O_", yaw = 0, } },
	},
	heavy = { id = "MaceHeavyBellSwing", type = "blunt", f = { 38, 6, 38 }, pause = 20, zone = "mid", lunge = 1.81, gap = 3, fastest = 1.278,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,23,25,26,27,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82},
			pose = { R = { "O_O_O^O]OZOXOWOUOSOQOOONOMOLOLOLOLOLOLOLOLOLOLOLOLOLOLOLOLOLOLOKOJOHOEOBO>O:O6O,NyNlNiNjNjNjNkNkNkNkNkNkNlNnNpNrNuNxN|O#O'O+O/O4O8O=OAOEOIOMOQOTOWOYO[O^O_O_O_", "NVNRNGN7N!MfMJM.LoLSL:L$KpKeK`KbKcKcKcKcKcKcKcKcKcKcKbKaK^KZKVKdL)L]M@N.N}OpP_QdR}S{T2T.T+T(T%T$T!T!T!S}SwSnSaSQS?S+RqRXR?R%QfQJQ.PoPSP9O}OeOMO9O'NuNhN_NXNVNV", "O_O_O_O_O_O_O_O`O`O`OaOaObObObObObObObObObObObObObObObObObObObObObOaOaOaOaOaOaObObObObOaOaO`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "OHO=O.NzNgNPN8M|MdMMM:M)LwLhLZLLL=L1L'K|KvKtKyK~L)LHLdM*MSMyN1N0N$MxN2NrONOuPJP<OPO#NMN%MrMnMlMjMiMhMhMhMjMlMoMrMuMxM{M~N$N&N'N(N)N+N,N/N2N5N8N;N@NENLNSNYN^N_", "M7M4L{LUL%KGJdJ#I@H`H(GVG4F}F{G+G8GCGKGQGUGRGNGLGLGQGUGYG_GbG]GOGYH!H;HqJ)KcN&PiR<S^TsUbUwUtUsUsUuUwUzU{UxUqUeUUUCU-TrTVT9SwSVS5RqROR/QmQOQ3PwP`PJP8P(OwOjO`OX", "O_O^OZOUOOOHO@O8O0O'N}NvNpNmNlNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNmNrNxN~O,O:OMO^OVO=N{NaNVNVNVNVNVNVNVNVNWNYN[N_NcNgNkNoNtNyN~O'O,O1O7O<OAOFOJONOROUOXO[O^O_O_" }, N = { "OoOxP&P5PDPUPjP~Q5QGQWQeQrQ~R+R6R@RJRRRXR[R_RYRVROR8R$QfQGQ,PzPzQ'Q/P|PNP&OiOFOWP<PiQ4QRQ_QbQdQeQeQfQgQfQdQbQ^QXQTQOQJQEQ@Q<Q7Q3Q/Q+Q&P~PyPsPoPjPdP^PWPPPKPHPG", "RtR{S>StT[UQVNWNXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBWgUkSNPSM$JHH7F{F{F{F{F{F{F{F{F{F{F{F{F{F{G%GLGwHIH|ITJ/JgKCK{LUM-MaN3N`O*ONOnP+PAPRP^Pd", "O_O`ObOdOhOlOqOvO{P#P(P+P.P0P2P2P2P2P2P2P2P2P2P2P2P2P2P2P2P2P2P2P0P.P+P&O}OuOiO_OdOsP)P8P>P>P>P>P>P>P>P>P=P<P;P9P7P5P2P/P,P*P&P#O}OzOwOsOpOnOkOhOfOdObOaO`O_O_" }, RS = { "W}W?VeV1UxUuUgU^UpV^WoXCXBX@XCXLXWX1X8XlX{X~X~X~X|XuXqXoX#W`XHX*WdWBVVV0V*QgS'QEO[N.L{M>MFM?M8M4M0M+M,M/M4M:MCMPMdM}N?NfO5OcP1PYQ!QBQ`QvR.RFRrSHT#TYU+UIUSUFU&", "QVQ[QYQKQ?Q=Q?QFQaR7RgRzS$S+S-S+S+S+S0S9S=SJSQSTSWS[S[SYSRSNS[SiSgSXSUSPS@SBR{QmP3NcN,NRO3OBO=O5O+N}NqNgNbNbNeNlNuO!O,O7OCOOOtP1PCPLPOPLPGPCPBPAP@P@P?P;P1O~Og", "O(O=OXP#PFPWPfPuPlP=OoO`O]OYO]OeOiOnOoOjOkOoOtOxO|P*P1P:PIPVPQPKPVPnP|Q*Q:QLQoRgS4RjRqSZSjS_SYSSSTS]SgSsS|T&T)T*T(T$S|SwSqSiSwS~T!S|SrSaSNS?S0R{RcRER(QmQZQRQR" }, RE = { "R>RlS2S^SsSwT8TLT4S#QSPwPwPwPwPwPwQQQUQ&PwPwPwPwPwPwPwPwQiR$PwPwPwPwPwPwPwVLUqX'Z:^:`5`5`5`5`3`/`/`4`5`5`5`5`5`5`5`5`5`5`5`5`5`5`5`5`5`5`5`5`!_f_E^{^O^%]`]I]>", 0, 0 }, RW = { "PNPjQ6QlR/Q2M|H4EjF1FgF]FBF2F/F.F*EwEpEuEuErEoElEiE]EPE>DvDbDyE3EUEyF/F8FxC]DlDYDEDnF'E~F+F3FAFWFcFhFgFcFbFbFaF`F[FUFOFJFJFTFlG5GfHAH{IUJ*JOJkJxJzJxJzK*KGKsLO", "NhM_LGK!IhHhGtGoI0JqLYMmNMNyO/O3O2N~NyN~O!N}O$O&O'O(O)O,O,O0O.NwNWN/M7LCKiJ5JWJGJ6J6JFJkK5KzLALFLFLBL?L;L;L?LGLTLjM)MLMtNANnO=OgP)P;P>P8P$O_O0NZN*M[M8LzLeLQLA", "P,PiQ_RkSZR|P&JHH3I<K1LDM/MzNGNPNJMpM^MqMqMjMrMvMvMmMdMWLvLRM%LdLDL!JwJ3JYEaG=F~F`G6HoHuI8IlJ=J_JnJpJkJdJbJeJlJvK(K>KaL5L|MzN|OkP7PAP8P*OtO_OHO3N|NiN[NVN^NnO," }, LS = { "R4R3R6R>RPRpSBS~TeUKV&VCV@V%UaUEU7U6U=UGUTV+VKVIV2U6T`T3T%T(T:TKTZTyUKV!V;V+UITjTsUSVVWPX!X-X-X7XMXfXpXsXzY.YHYnZ=Zo[@[c[|]%[i[7ZaY{Y/X>WLViU.T|T6RwQSP4O&N9Mn", "RLRbS%SOT%T[U9UsVNW'WUWxX.X4X/X$WvWnWjWjWnX,XBXJXQXcXqY&Y?YYYqZ!Z'Y}YkYNY#XVXBXUY1YaYxYuYfY[YYY]YRY2XjXIX2X!WwWwX$X8XVXtY@YuZS['[F[X[`[_[V[IZjZIYtYPYeY?WpUvSl", "NsNjNbNTNDN-MmMKM+LkLTLGLHLULmM,MIMcMvN(N2N>NBNFNJNONMNDN1MvMeM`MgMzN=NhODOwP/OnO$NBM|MuMzMzMqMcMbMwN4NHNSNWNTNGN1MmMBLtL;KRJaIxICHwHUH:H%GnH5GVGQH6ImK3K|LXMB" }, LE = { "U8UEUQUXUTUBU#TSS|SGR}RpS+S_T@TyUGUcUrUxUvUXUCUMUlVdW)W;W#V^V<V+V$U_TrSqS3S+SeTkUUU}UmU$SpR[QVPwPwQJR*RdS<SoTBToU;UbV)VKVlW.WJWcWuWsW`WEW$VjUbVAVQVfVyW+W6W:W5", 0, 0 }, LW = { "PrPqPqPrPuPzQ$Q+Q.Q,Q#PuPmPjPkPoPrPtPuPwPyQ+Q;Q?QAQ>Q:Q*Q!Q#Q*Q0Q+PtPgPiPlPPOaNRMfM5M1McNaOnPxQkQiQVQ=Q#PhPTPGP@P@PJPZPnQ,QMQtR7RORXR_ReRhRlRiReR`RZRSRJR?R4R'", "O_O_O_O^O^O^O]O]O^O_O_O`O_O_O_O`O`O`O`O`O`O_O_O`O`O_O^O^O]O]O[OZOZO]O_O_O^OfO~P8P2OwOUO;O8OJOcOpOjOeObO`O_O_O_O`O`O`O`O^O[OWOTOROROSOUOXO[O^OfOgOjOkOlOmOlOkOj", "OSODO3O#NsNlNpO!O9OTOrP/PFPYPjPsPrPhPWPEP4OmOkOoOpOWOEO*NoNTN@N:N9N+MjM:LQKtKoLKMVNhO}Q2R,RPRGQjQ.PZP;P*O{OoOaONO9O#NkNYNKNENJNXNiNtO'O9OLOXP-P6PGPTP`PgPkPlPl" }, RH = { "PaPgPwQ-Q=QEQ>Q$PJOEQ8R~TJUUVBVTV(U8TkTkTmTrTuTwTyT}TnU-W,XRXPV~WYWkW<VsVRWhXEXoWvU;SFQzPQNuLiL2KyKnKiKgKkKuL'L;LSLfM&OAPuQYQiQ_QIQ0PzPxPvPtPqPnPkPhPePcPbPaPa", 0, "PRPKP6OpO@NcN#MBLlLGL,L?MLO]QnS-SYSaSYSOSPSRSTSUSUSXSbTBTURxO~N#LvLUM*N*O/PCQwT8UIUIUIUIUIU=TkTbT^TZTVTUTVT[TcTlTvT}TnTxTqT3R|QWPMOrOhOuP#P-P6P>PDPIPMPPPQPRPR" }, RK = { "J+J!IiIMI9I3ICIqJgL9IYGFEqE>EpG3H{JOJdJ4J1J+J'J%J#I{J.J9I.H.I=MAMAMAMAMAMAJEHSG5FEFDF}H&ICJzM%MAMAMAMAMAMAMAMAMAMAMAMAJ`H^G@F]FTFwGQH.HDHZHqI*I?IRIdIsI~J(J+J+", 0, 0 }, RA = { "T2T5T=TETKTJT?T*SnSQSlS}T7SmR<PSO/NLNnOJOJOJOJOKOKOKOFNKMJMILNIYGDFTH$IlK;M4NGO9PfRsT2TwU_VGV_VVVRVPVPVNVHV=V/UyUaU_UcUTU=UiVOVsVoVUV4UxU`UGU1TxTeTSTFT;T4T2T2", 0, "NlNsO+OMO{PUQ6QrRIRnR~RHQ-ORNKM{MQM&LsLyLyLzL{L{L{L|LoL[MmN}OKP1PDPHPNP8OqOHO2O#N0L@K:JbJJJhL!LCLQLYL_LaL[LRLCL/KtKbK[JgJhKML]MxN{OROYOKO>O3O*O#NzNuNqNnNmNlNl" }, LH = { "TRTSTSTNT?SHQ&P/O5NMN&M}N;PVR'QkQcQeQgQiQjQmQoQpQrQtQnQQP{P/O)MbL4KfK=J{JgJRJ?J4J4J/IjIOIJI`J*JcKTNkQ1S'T4T>SzSUS-RbR7QjQ?PsPIO~OTOcPAQ>RKSWTPU(U:U.TkT^TUTRTR", 0, "O'NyNZN,MOKtK+JLJ9JDJcK0KbKpL,KyKsKrKpKoKnKlKkKjKiKgKsLBM5NDOYPRQ)QEQGQ3PpPMP-ORNbN'N(N:NENJNINAN/MILIKLJxK!K7KPKlL,LILgM'MCM_MyN4NCNUNiN|O-O4O4O1O-O+O)O(O'O'" }, LK = { "IXIVIUIZInJnMAMAMAMAMAMAM8J@HoI6IAI=I:I7I5I0I,I+I)I$HtHXHGH]ITKBMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAM/HoFjEhEIETEfEzF4FOFmG1GUG}HIHxIMH|H3G?F[F<FFFwGfH[IBINIUIXIX", 0, 0 }, LA = { "PoPpPpPmP`P#OgP#PuQpRYS4SdS{SuSjSgShSiSiSjSkSkSlSlSmT'TkUaVAVPV-UCU)TuToTqTrToTrT~U$TtTmTsU4UbV:VwW}WDUpT^TPTqU6UWUvV2VEVQVWVVVOVCVMVKV7UdTuSsRlQqQ0PqPpPpPoPo", 0, "P)P0PFPhQ6RbT'TlT|TdT;SmSBS=RlS#S*S+S,S-S-S/S0S0S1S2S)RaQvPkOUNbN@N1N9NONmO-OHOtPRQ$P}PoPjPkPrQ#Q=RCSGSwSnSbSaSYSMS;S%RiRLR.QnQPQ4Q#PkPTP=P*O}OzO{O~P%P'P(P)P)" }, RT = { "N(O.P9QNR6R3R2RgRwQrP=OaOeOhOgO_OXP<P?OaOQOOOKOIOHODO=O0P'PEO=OROdOOPQP5N{PKPLP:O[O0O8O:OpP2P@PJPRPWPWPXP`PlPzQ-Q<QJQUQ_QfQmQxR(R5RDRRRbRpS!S/S7S7S-R|RoRiRmR~", 0, 0 }, LT = { "P:P0P5PEP`P~Q?QZQvR8RVRjRhRYRLRCR>R9R5R0R+QzQoQdQTQ4Q&PqPZP@P.P%OyOrOnOkOaNvL}J9GHDXAy?K=(:s8r7-5z4g3k393.3>3d4=5'6!7'7z9):M<(=H>9>s?B?h@8@PC&C/DDFUH^JcLfNWPG", 0, 0 } },
			roll = "SHSWSfStT$T1T=TITTT_ThTpTxT~U&U+U.U0U0U0U0U0U0U0U0U0U0U0U0U0U0U0U0U0U1TnTYScR;SKRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRP", drop = "RNRPRWRbRoS!S3SESXSkS}T0T>TJTRTWTZT_TaTdTfTkTnTpTqTvTxT{U!U&U+U3U?UOUcUxV3VMViW3WnXLXqXuXuXuXuXuXuXuXuXsXlXaXQX?X*WoWSW7VvVVV6UrUQU0TmTMT/SpSTS<S'RrRcRWRPRNRN", ahead = "O_O^O[OWOQOKOEO=O6O/O'N~NwNrNnNlNkNkNkNkNkNkNkNkNkNkNrO,OPO~PUQ/QeR:RfS)SASWSoT'T<TOTcTsU%U3U>UGUNURUUUWUZU]U_UaUbUdUeUfUfUgUgUgUgUgUgUgUgUgUgUgUgUgUgUgUgUgUg", side = "O_OcOoP%P=PZP{QAQeR+RNRoS/SGSZSgSkSkSkSkSkSkSkSkSkSkSiSaSSSCS0RxRbRJR4Q|QgQNQ3PsPTP6OuOWO<O$NlN]NQNLNKNINHNGNFNENDNDNCNCNBNBNBNBNBNBNBNBNBNBNBNBNBNBNBNBNBNBNB", yaw = 0, } },
	skill = { id = "MaceCriticalKnee", type = "blunt", f = { 38, 43, 46 }, pause = 20, zone = "head", lunge = 1.75, gap = 3, fastest = 1.222, windows = { { 0, 4 }, { 38, 43 } }, rehit = 34,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,19,21,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83,84,85,86,87,88,89,90,91,93,94,95,96,97,98,100,102,103,104,105,106,107,108,109,110,111,112,113,114,115,116,117,118,119,120,121,122,123,124,127},
			pose = { R = { "O_O]OXOQOGO=O1O%NvNkNaNWNPNKNININININININININININININHNHNHNKNONTNZNbNhNmNsNxN}O!O!O!O!O!O!O!O$O+O5OBOPOaOqP$P2P?PIPPPRPRPRPRPRPRPRPLP=P(OkOPO7O$NtNlNdN]NXNVNVNVNVNVNVNVNVNVNVNVNVNWNXNZN`NgNjNnNrNwN{O#O'O,O1O5O:O>OCOGOKONOROUOWOZO]O^O_", "NVNTNONHNAN;N5N0N+N(N%N#N#N$N'N*N,N,N,N,N,N,N,N,N*N&M|MsMqM}N8NYO%ORP!PMQ,QlRARTRRRPRORNRNRNRGR4QuQPQ&PUP'OVO,NeNGN5N.N.N.N.N.N.N.N4NEN^NzO:OTOiOtOzP!P&P)P*P*P*P*P*P*P*P*P*P*P*P*P(P'P$OzOqOlOgOaOZOSOMOGO@O9O3O-O&N}NwNrNmNhNdN`N]NZNXNV", "O_O_O_O_O_O`OaObOdOfOiOlOoOqOsOtOtOtOtOtOtOtOtOtOtOsOrOpOmOjOhOeOdOcObOaOaO`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "NpNqNqNtN|O-ODO_OwNGM8L;K^K/JqJhJeJfJdJ_J^J`JiJ~KLL6MDNqPTR[U(TzTtTPSmSFS!RbR,QxQfQPQ7P{PcPKP=P9P<P?P@P;P5P6P<PEPOPUPVPSPTPVPYP`PhPsP~P~PvPkPbP?OeNYNYNeNzO1OAOIOXOcOiOlOmOmOiOeO_OXOQOJO9O-O*O)O*O,O-O-O,O*O(O(O*O0O7O@OHOPOVOZO]O]O[OZOX", "L<L:L1K~KfKBJpJ9IYHgHJGpH@HEHOHYH`HhHnHuHwHxHvHpHcHMH-G`H'H?JtJSJyKKLjNIP4QHS0SuTNTpTyTxTvTtTeTBSpS;RdR4Q^PyP0OGNhN=N-N,N*N'N!MzMsMjMbMgMvMtN&NNOAOpOSO'NgNPN?N9N/N(N$M~M~M~N$N(N,N1N6N<NHNQNSNTNUNWN]NcNjNpNsNsNoNhN^NPN@N.MyMgMWMIM>M6M)", "O_O^O[OWOSOMOGOAO;O5O0O*O&O$O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O%O*O/O6OAOPO^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_OaOgOoOwP!P(P*P*P*P*P*P*P*P*P*P(P%P!OyOrOiO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "P:P;P>PAPBP@P8P-P$Q:R6S$SUS~T6T5T6T6T6T6T6T6T6T-SkS5RBQ7OzNCLOLRLQLhM6MNMfMxN?NJNXNhN{O1OCOTO^O[OQOEO:O2O*N{NkNZNKNAN?NANAN?N<N8N2N.N1NAN[NwO4O]P3Q*Q0Q-P~PpPdP]PRPJPEPCPBPBPEPIPLPPPUPYPcPgPgPdP`P[PVPSPPPOPLPIPDP=P4P*O~OuOnOiOfOdOcOcOc", "SiSlSyT2TRU!UZV=W%W|XBXBXBXBXBXBXBXBXBX;X9X8X:X?XBXBXBXBXBXBUlUaTpSsR2P3MzL1J&I0H[H<H4H4H6H8HLH~IgJ]KVLNMLNUObPhQ]R7RLRNRPRSRVR[RcReR]RAQwQ^Q8P]OgO6OKOpP+P>PNPTP^PePiPkPkPkPhPePaP^PZPWPRPRPUPYP^PbPcPdPcPdPgPmPvQ%Q4QFQZQoR'R<RNR^RjRtS$", "O_O`OaOcOfOiOmOpOtOxO{O~P$P%P&P'P&P&P&P&P&P&P&P&P%P&P&P&P&P&P$O~O|OwOpOhO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O^OYOTOOOKOGOFOFOFOFOFOFOFOFOFOGOIOKONOROXO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "Y*X~XCWjWBW5WcWUW)WMWgWuWjWkWpWwW|X%WxWaW[WXWUWOWAW'VaVWV,V&T/SkS>S?PaPvStSGS=SlT,T3TQTJT<T4S`SrUhWcYS[.]:]j]t]u]y^$^0^F^K^J^D^9^']x]}^A^c^n_:[|[y]y[^[$YgYMXzWGWVX$XOXpY$Y'XlX]XUX]XiXwY4YMYOYIY=XcWxW*V9UMTjT5SnS_SgT'TVU:V)W!X$Y9Y<Y=Y>", "QiQqQ}R'R*R1RARERDRORXRYRcRhRkRlRmRvR}S+S0S5S;SASHSNSPSBSBSIRgRvRvS%RIR:R!QoQ$PbPXPWPSPMPBP2OzOWOHOdPBQ.QhR-R@RNRYRaRhRsRwR{R~S&S,S1S3S/S/SHSmSCT/T5T<T-T!ShSXSZSSSNSJSISHSGSESCS@S=S:S8S9S>SDSJSOSVSTSIS6R}RiRWRMRIRJRORWR`RfRgR_RDR9R.Qc", "O$O(O(O-O5O9O3O9OEOBO@OFOEOHOMOTO[OlOwP*P/P4P9P=PBPHPSPrPzP{QoQ2P|Q-ROQzQIPoPpPYP@P.OvOiOaOVO{P}QJQ=PkP1OcOMODOAO@OCOHOROWO^OcOgOkOoOxP)P3P!OmPHOsP*O~P,P5PIPVPRPVPXPYPYPXPXPZP]P`PePjPnPtPxPxPwPyPzQ&Q:QVQuR4RGRORIR8QzQWQ0PhPGP0P*OsO_O*" }, RE = { "PwPwQKQtR-R$Q3PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwU>TNPwPwPwPwQ:QtR4RlSHS{UVWQWiW,UCS7QaQ%PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwTZT(P~QaQ,QsQTQeRzRSQ|QLQ,PyPyQ@QXQiQjQeQZQCP~PwPwP~QWRESBTHUPVOW;WfWpWZW+VCULTKSDR9PwPwPwPw", 0, 0 }, RW = { "Q)Q.Q5Q>Q@Q%OwN1KnI{IhI&IOIJIKILIMIRITIOIMILIIIEI:H}HAGDGaG@GRIYJrJPBkBVDQE3FGFvF~FvFxFrFbFFEcE%E<E}G8HaIzK)L.M&MSMbMZMBM9M2M0M2M:MAM@M2M4MML{J<G3G#FdFeF0F%EcE;E8E7E<EEEKELECE>E>ECEIEPEeF#F-F2F6F(ExEtF$FJG<HbJPL5MKN5NbO%O?OVOmP$P-P5PG", "O9NwMeLOK<J9IsI+HpI#IkJTJDJIJIJHJKJQJCI{IrImInIvJ&J6JJK3K?KOI]IPI1HWHlJwMFL`LLLoM0MIMnN.N@NEN8N2N#MsN%NaO=O:N[MZLZKxKhKyKyKsKhKZKNKFKBKCKMK_LRKfLBLRLWLiM%MJMbMKMSMRMJMBM=M=MLMYMiMyN'N.N+MwMmMdM^MQMBM)L_L#K8JTJ4J;J[K,KbLBM,N#O,PaP_PXPI", "OwP.PvQ_R;RIQVP3N+LILJL)LGLELFLGLILOLLL:L5L2L0L/L*KtKBJfK.JrJ5L5M=LpDiD/GuHiJOKLKvL,L^M%M2L~KoJBJTKGLzNNOBOSOLOOO^OeObOSONOJOHOIOMOQOPOHOIOYODMZKBK>J}K1JeK#JqIcIiIeIdInIsIsItI}J7JZJ}K;KWKfKcK]KXK3JgJBJ-J2JaKgM7N[OVP*P@PHPDP4OrO7O6O7O;" }, LS = { "RQRUR]RkS%SBSfT7TuV$WGXhY{Zo[=[F[8ZUZ<Z3Z+YmY6X=W)UgT[S`S!R:Q%PDPCPKPHP2OhOENyN]N>M{MbMKM4LzLjLeLgM(M?MVMfN@NkO:OcOmOmOcO^OWOAO%NaN@N%MpMiMtN!N8NJO)O.O_O_OXO[ObOhOmOrOwO|P%P*P*P)P+O,NYNeNaNWNKN=N-M{MnMeM^MXMUMSMQMRMUM]MfMsN&N<N:OQOFP(", "S!S8SSSrT8T^U(URU|V0V@VMVPVRVQVLVHV@V?V=V;V:V;VAVNVcV}W2W8W)W%W-VsVJUbTsT:SpS@S;SOSmT0TGTUT^TpTyV/VkWMX$XgXrY+Y5Y1XqXRW[W,VbV>V&UrUaUJU'TUSwS6RMQlQCQ;QLR0R_R~S.S0S/S-S,S)S$RqRfRWS'T!T1T2T7T<TBTGTLTOTQTPTNTLTJTHTGTFTETDTCTBTAT=TAS}SySV", "MxMoMdMTM@M'LeL;KiKjKiKkKuL!L/L=LLLmLzM+M0M3M3M.M!LiLML9L+KiKeL%L6L6KtK6JCIBGhFdEcDkD6CxCkCfClDPCoDGDtELEqFxG`H;HaHsI+I`IxJ)J2J5J4J3J4J<JGJZJiJtJvJmJFI(HxHtHnHfH^HVHSHQHQHRHYHaHgIDJdK*K=KRK]KfKoKwK~L)L1L9LBLKLTL]LeLmLvM!M,M6M?MDMSMiN7" }, LE = { "V{W/W>WCW:W#V^V:U}UcU4TYT$SUS@SBSWTGTsU:UHUdV4VqWQWsWVVoUkTqTaToTyU.U^VEW9X)XNX[XaX`XZXRXFX8X(WIX-WuWeWLWIVgV@U~UnUuV-V`VsW&W5WAWJWOWNWDW-VdV/UITXSfRjQ(PwPwPwPwPwPwPwPwPwPwPwPwPwQgS>T!T,TGT^TuU2UNUkV)VBVYVnW#W1W=WEWJWLWMWNWPWQWqVjW$Ve", 0, 0 }, LW = { "QAQHQOQPQNQHQ@Q8Q8Q=Q7Q/PxPePPPEPDP^PpP~P|PwPnPaPPP,OmOjOtP(P2P9P=P<O~OAN;M=LjL[L]LiM=N,NnOGOuP>P`Q%QFQeQ~R:RMRZRbRhRoReRRR6QqQMQ.PsP_PMP4OwOWO4NgN^NvOyP/P9PBPKPSPWP[P^P`PaPcPcPbPhPtPyP{P~Q$Q'Q+Q0Q4Q9Q<Q?QBQFQIQKQMQNQNQMQKQIQGQFQ@Q@Q6", "O^O]O[OZOYOYOZO[O[O[O]O^O_O_O_O^O^O_O_O`O`O_O_O_O_O`OcOdOdOdOdOdOeOfOlO{P2P9O~OhORO@O=OFOQOXO]O_O_O^O[OYOXOXOYO]OaOdOgOlOlOiOeObO`O_O_O`OaOcOfOkOvP!P'OrOkOfOcOaO`O_O_O_O_O_O_O_O_O_O`O`O`O`O`OaOaOaObObObOcOcOcOdOdOeOeOeOeOeOeOeOdOdOdOb", "OAO:O.NzNlNcNbNfNjN}O3OMO[OhOrO|P'P&O~O|P!P$O~OtObOBO*NyNkN_NQN>M~M^M;M#M-MWN_ODP%P]PxPqPWP=P$OhOPO;O,O#NzO+O;OQOiO~P4PVP_PWPEP-OpOVOAO3O&N{NmNYN/MYL|LWL|M]N;NoO8OTOjOyP'P.P5P7P8P7P6P5P6P8P;P=PAPDPHPKPNPQPTPXP]P`PcPfPgPhPiPiPjPjPmPhPZ" }, RH = { "PaPoQ6R+RjSHT2TRTWTcTvTnT>SgSISFSDS7S/S&S$S!R}R|RbQrRM]`cHao_w^i^K^,]f]U]]]7[AZdZJZ8Z*Y}YzYzY{YwZ5Z(XvWMV!T^SFRDS'SrSfShSjSjSRR^SSSXT<U#URUfUmV3WBX2X}YdZ=ZaZnZnZnZnZnZnZnZnZnZnZlZgZ_ZSZ6YlYTY<YaY{Y{YMXCVjU(STRIQoQcQVQJQ?Q3Q(P{PsPkPfPa", 0, "PRPTP[Q%QrS/TmUIUIUIUIU(QhODM;KoK<K8K7K5K4K4K3K3L'OoUIUIUIRSONNFN=OhQ2R]TVUIUIUIUIUIUIUIUIUIUIUIUIUIT.R[QDPYP7P)P%P%P$P$P$P%P+PbQ+Q&PiPAOrOHOVOfOpOwO~P(P-P0P1P1P1P1P1P1P1P1P1P1P0P/P,P)O}OrOlOfObO`OcOmP&P>PNPSPSPPPPPQPQPQPQPQPQPRPRPRPR" }, RK = { "J+IpI1GGF7EGDrDLD$CDBGA7@I@E@E@E@E@E@E@E@E@E@E@E@E@E@E@E@EBlE1FDEMDkDjDkDhDkD|E:ETEiEyF&F*F*F@G$F~FTF/F4FvH9J?LJKDJ(J;J9J5J2J>L(KaM%MAMAMAMAMAM+KNJIINHcH,GgGZGZGZGZGZGZGZGZGZGZG[GaGhGrH2HYHrI/HAG,EkDaD(D+DgEhFpGcG~H;HTHnI(I>IRIeItJ!J+", 0, 0 }, RA = { "T2T>T]U<U]UST_TNU&UiVeX<[*]$]:]'[z]*]2]<]>]@]B]D]s^f[WRvM_L7KcKuM1N%NINgO/O]P!P)O{OrOkOfOdOdOJNcN5NOORPdQOQSPeOPNjN6N*N+N,N1NONvN+L`K>JGJ&JMK]L>LvM6MKMWM]M^M]M]M]M]M]M]M]M]M]M]M]M[M[MYMUMNMJMDMQN<OOQ!RaT5U=UqU{UhUUUCU1T~ToT`TSTHT?T8T2", 0, "NlNjNdNAM]L^K_KCK;K7K8K=MJOGQ>R[S,S3S6S;S<S=S>S>RVN{I_PyTUQ[O3NkNtO]P8PiQMQMPpPDP0P!OsOlOiOiOkOiP$O}O7NjNlO&O9OFOPOWOYOYOYOYOSO$NnNpO&O>OTOkOcO[OYOZO]O`OdOgOhOhOhOhOhOhOhOhOhOhOhOgOfOeObO`O_O_O_O^O^O[ORO>O&NsNmNmNmNlNlNlNlNlNlNlNlNlNl" }, LH = { "TRTcU.UjVUWPXhYoZ;[O^5`4ambeb{bdbBbObWb`bcbebfbhbnbvajZ/S^RhQpP[O6NWNRNIN>N3N$MjMLM2LyLjLeLeLmM%MCMbMuP>PxPGNmMeN?NdNUNVNWNWNGN#M3L.K8K9KHKTK`KmKrKpKkKbKWKMKIL0MyOlQdSPTnU<U<U<U;U8U3U,TwT`TRTDT4T$SpS_SLS9S&RpS$SGSxTNT}U@UNUIU4TpTdTZTR", 0, "O'O%N{NcN'LvK&ItItItItItItItItItItItItItItItItItItItItItOIS<UITwS^S(RnR^R@Q|QcQbQoQ{R%R*R+R+R3RHReS!S5RXP_NjN#MrN-O5O;O;O;O;OAOLO]OgOfO]ONO<O*NwNoNiNcN^NZNXNWNSNFN3MyMhMjMvMvMvMwMzM~N'N5NENMNUN^NfNmNtN{O$O*O0O/O/O,O)O&O#O!O#O$O&O'O'O'" }, LK = { "IXIAHaGkFqE}E@E!E*DtD]D6CdC5BnBYBWBTBSBRBQBQBQBQB-@z@E@E@E@EBHDTF@GDGbG{H/H>HVI$IWJ$JFJ_JhJhJhJkJyK<KzHZG`HgKRLmJtIxJ2J/J,J(J#J#JoL0MAMAMAMAMAMAMAMAMAMAMAMAMAL!I6FpD|CeC-C)C)C)C+C/C5C>CVCwD,D@DVDnE)ECE^EzF9FVF6E{ElEjE}FGG#GiHRI5ICIOIX", 0, 0 }, LA = { "PoPyQ5QQQfQ`Q/PlPUOuO%N!M&LYLnMPN.M}MuMkMhMfMdMbM}O%Q#Ur]/]T['Z|ZoZ@YxY^YKY:Y(XpX]XNXCX;X8X8X0WrWCVYUXUhUrU,SoR_RAR2R%R'R)R+R.R/R$QnQaR,ReS?SvTOT~UKUyVGVlW'W0WnXgY5Y-XTWsWTWTWTWTWRWPWMWDW7W/W'VzVoVdVWVJV=V/U~UwU]U2TTSnS&R>QaQ4PzPvPrPo", 0, "P)P)P*P2PCPSPAOdOHNPM4KfJ`J/J#J/JAJ:J6J1J0J/J.J-J*J&JbOeOCKjI^J/K^LFLbLyM>MdN#N(M}MwMuMtMtMtMiMMM'L]L?LfNaPRQAQQQAP=P8P9P9P8P2P'OtOiOeOfOmOyP)P6P=PBPEPHPJPJPJPUPrQ2QIQJQ5Q$Q$Q$Q$Q!P|PxPnPbP[PUPNPHPBP=P7P2P.P)P(P'P'P'P&P%P%P%P&P'P(P(P)" }, RT = { "M4MONTORPEPwPcQ5QmQiPtP`PDPAP=P6P0P%P4PbPlPqPtPwQ$QCR/S8RfR3RLQ7PQPPQ'PxOwO?N=MiMmN:NQN|OBOVPwS+TOTiT2S6RAQpQ_QSQJQBQ9Q.Q.Q4Q=QHQPQVQ]QhQwR+QhQtOxL`LfLsMBM+M7NHN5MwM]MHM<M7M/M#LhLAK{K[K<K>KWK~LNMPNVOUPGQ+QZQwR%Q}QlQMP~PCOYNdM_L.L1L8LJ", 0, 0 }, LT = { "OfOTOIOAO=O:O4O$NfOTP5PqQYR-RFRER5QYQ@Q*Q!PsPcPNP=P4P1P,O|O?NdNFN7N#MZM,L]L;KmKWKAK'JrJeJZJQJMJ^JMJ|KCKjL'LjMDMzNGNyO=OrP-PAPbQ&QHQmR4RWR|SISqTATuUzVrXCX-WoWWWGW8W+V|VqVfV[VUV[VeUcTZT)SjSLS<S,RyRhRVRER5R$QrQdQVQJQ@Q6Q.Q(Q!PzPuPqPpP`P:", 0, 0 } },
			roll = "R.R7RARJRRR[RdRkRsRyS!S(S-S1S4S7S9S;S;S;S;S;S;S;S;S;S;S;S;S;S;S;S;S;QSQ]SHU0U0U0U*TvTZT6SiS7R_R%QGPiP.OQNyNHMzMUM:M)M#M#M#M#M#M#M#M#M#M#M#M#M#K!I/GEE^DKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDK", drop = "RNR`S2S{T|V0WLXoZ6[V]n^y_r`S`v`~a'a5a<aFaHaJaLaMaOaOaPaPa@`r`2_D^R]d]#[R[+ZbZ@Z)Y}Y}Y}Y}Y}Y}YmY>XUWYVPU?T+RwQnPrP,OZOJOLONOQOUOZO`OtPFQ,Q|RwSsTjUVV?W1X!XfY8YJYJYJYJYJYJYJYJYJYJYHYCY:Y/XlXBX+WoWSW7VxVZV<U{U]U>T~TaTET*SnSVS@S-RyRjR_RURN", ahead = "O_O_O_O^OZOUONOGO?O6O-O%N{NtNoNlNkNkNkNkNkNkNkNkNtO3O_P7PrQPR+RYR{S.S.S.S.S.S.S.S.S.S.S.S.S.S*R}RnRZRER/QwQdQTQJQFQFQFQFQFQGQPQbQyR7RSRoS+S>SISLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSL", side = "O_O_O_OdOqP(PAP`Q$QFQiR-RKReRyS)S.S.S.S.S.S.S.S.S+R}RmRWR?R&QjQQQ<Q+PzPlP^PPPBP6P,P#OyOuOsOsOsOuOwOyO|O~P$P&P(P*P*P*P*P*P*P*P)P'P%P!O|OyOwOuOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOs", yaw = 0, } },
}
]=] })
table.insert(NEW, { path = "ReplicatedStorage.WeaponStyles.Rapier", source = [=[
-- Elysium: the Rapier's own way to fight (light chain, heavy, critical), cut out of the approved films.
-- Made by tools/animlab/styles_bake.py: do not edit. Movesets lays it over the moveset of the same name.
return {
	guard = { R = { 0, 24, 0 }, W = { 8.2, 15.2, -0 }, N = { -6.2, -36.1, -0 }, RS = { 59.5, -13.9, 2.7 }, RT = { -18.9, -0, -0 }, RE = { 28.8, -0, 0 }, RW = { -75.9, -4.9, -7.4 }, LS = { -8.8, 15.8, -51.2 }, LT = { 7.1, 0, 0 }, LE = { 83.1, 0, 0 }, LW = { 17.1, 0.4, 7.2 }, RH = { 49.6, -0, 4.5 }, RK = { -57.3, 0, 0 }, RA = { 7.6, -0, -2.9 }, LH = { 9.9, 0, -7.3 }, LK = { -55.3, -0, -0 }, LA = { 45.3, 0, 7.2 } },
	light = {
		{ id = "RapierThrust", type = "thrust", f = { 26, 3, 7 }, pause = 17, zone = "mid", lunge = 1.5, gap = 3, fastest = 1.061,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36},
			pose = { R = { "O_O`OcOgOkOoOqOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOkOZOGO7O,O(O%O#O!O!O!O!O!O!", "R:R-QgQ7P`P.OgOUOVOVOVOVOVOVOVOVOVOVOTOROOOLOIOhPIQ7QxR>RFRLRORPRORNRNRNRN", "O_O_O_O_O_O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O_O_O_O`O`O`O_O_O_O_O_O_O_O_" }, W = { "PTPOPKPGPCP?P;P7P2P/P.P.P/P1P3P5P7P8P8P7P4P0P*P!O_OUOYOjOEOgOSOUOWOXOYOXOU", "Q>P}P4O2N'M&L=K{L!L&L)L*L*L*L)L(L&L$K~KzKuKnKeK^L[N0P(QGRXRqR_RdRhRiRiRhRg", "O_ObOhOrO|P)P0P4P4P4P4P4P4P4P4P4P4P4P4P4P4P4P4P4P,O{OlOaO_O_O_O_O_O_O_O_O_" }, N = { "N}O#O$O$O$O%O%O'O+O-O.O.O-O,O*O)O'O&O&O'O)O-O1O=ObOwP#O|P=P'P7P6P5P3P3P4P6", "KfL3M;NhPBQoRySKSHSDSBSAS@SASBSCSDSFSHSLSQSXS`SFQqOaM9K`JNJ1J>J8J5J3J4J5J5", "O_O]OXOSOMOGOBO@O@O@O@O@O@O@O@O@O@O@O@O@O@O@O@O@OEOMOVO^O_O_O_O_O_O_O_O_O_" }, RS = { "V-U>TJTgU]VxXIYGY:X]XMXIXIXJXJXKXLXNXMXHX>X1X!WmW]V$UzX3[E[;[H[?[([#[(Z|Z_", "N/NENRNNN[O,OfO}OmO@O'NwNsNtNxO!O*O3O9O<O;O6O.NDKuL-M|O;NiNPNeNlNzO#O%O-O<", "OzO~P;PiPuPNOxOfO{PPPpQ%Q0Q6Q9Q:Q:Q;Q>QEQQQcQwRoUMUFSAR#RORcRIR>R,R#Q}QtQe" }, RE = { "RkSrUAU}UsTWRXQGQgR|SXSvT%T(T%S|SsSlSkSvT2TWU+VoZqZuW<SbPwPwPwPwQ,Q(PwQ'QS", 0, 0 }, RW = { "GGG&F<EdEXF+FjG(G2G5G.G)G(G(G)G+G,G,G,G,G)G$FyFOEcDODeDrE[EUEmF'F5FJFaFdFO", "O-N[N'N'NEO#O~PbP^P/OxOpOmOnOrOwO}P%P$OxOdOGO!N@MTM.MXN)MjMtM_MVMLMHMIMDM6", "NqMxL>KNKzMuP0QBQ7PKP,O{OwOyP!P+P5P<P;P,OhO6NOM!J]GQH[IbJqJxJ|K9K>KUKsKoKF" }, LS = { "NcNrO$O8OVP*PPPhPsQ1QRQvR:RVRkRpR`R6QgQMQ6Q%Q!Q(Q*Q#PnPTP0OrOANON.N1M}MuMK", "QDQmRRSGT7T[TiTrTqTISySPS2R|RsRtS$S?SdT*TST|U7U2TdS~SAS@T9T}U^V)V#UnU}V/VP", "J*J/J=JMJ`JRJIJPJ`JjJvK(K>KYKvL1LALILIL>L-KxKiK]K<JiJ!I5H8GCFSECEEF#EvETD'" }, LE = { "XbXhXlXgXSX>X7XFX`XbXXXFX-WoWWWNW^X,XVXcXhXfXaX]XXXSXCX4W{W*UsTlS%QEPwQ$RQ", 0, 0 }, LW = { "QQQLQBQ8Q3Q4Q:QDQEQ=Q1Q%PwPoPiPePfPjPTP=P$OlOfOfOGNqMuMMM$LeLeM&MaNTOLO{PC", "OcOcObOaOaObOdOgOhOgOeOcOaO`O_O_O_O_O_OaOeOjOlOnOtP&P?P<P,OtOWO:O5ODOQOXO]", "PJPEP?P<PAPUPtQ9QNQZQ^Q[QSQEQ1PtPUP5O`O-NYN/MsMfMRM1LqMAN1N{OsPyQIQ9Q!P]PG" }, RH = { "U&U/UsV5V=V5V%UoUuUwUyU{U|U}U~V!V#U|V#VaWCWRVnV'V?V,WUX#X1X;XCXFXFXFXFXFXF", 0, "P/O{OdOZOcOtO}OjOWOWOWOWOWOWOWOWOWO]P6QIQbQ)P6OgO^OwPcQ8QMQbQrQ}R'R,R0R1R1" }, RK = { "IIIRH[G{GPGAGKGnGnGkGhGeGcGbG`G_G]GNFcF8FiH8JyMAMAMAJFI^IJI<I2I-I,I,I,I,I,", 0, 0 }, RA = { "PNP<P5PGPeQ!Q/Q+Q%Q&Q'Q(Q)Q)Q*Q*Q*Q=QuQCP%NILTJjJQKeMGMlMuM{N!N$N%N%N$N$N$", 0, "OAOLOZO_O[OTOPOZOdOdOdOdOdOdOdOdOdOaOFN}O)O=OLOZO`OVOIOFODOCOBO@O?O=O<O<O<" }, LH = { "PfPoQ&Q:QQQ-PKOhO+N[N^N_N`NaNaNbNcNHM7KuK1JJI{IzIyI~J*J1J3J4J4J4I}JZM,QRR~", 0, "NrNkNUN3MlMzNQO1ObOyOyOyOyOyOyOyOyO}P,P>PTPkP{PiP9OYO%NiNhNhNjNnNlNhNeNGNB" }, LK = { "I^IQI9I!H,GsH(H]IOJ?J;J8J6J4J2J0J/JKK{MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAKkF{F2", 0, 0 }, LA = { "TWTXTZTWTvUIUwV,V$UmUoUqUsUtUuUvUwUtUVTxTKSrSJSRS`SkStSyS{S|S}S~T%TiVQVwV>", 0, "PJPPPdQ&QFQ=PlP1O]OFOFOFOFOFOFOFOFOBO8O-N}NuNpN{O=OgP0PEPHPIPIPHPGPOPiQ1Q," }, RT = { "MYNjPhRcS|SwRtR:RvTJU.UOU`UfUeU^USUKUHUQUhV,VUWTXtWXR^NzK#ImJ7J;JVJPJ9JFJz", 0, 0 }, LT = { "PIP=PCPTPmPtPpPXP2OkOFO#NdNONDN?N=NANJNVNgNyO)O(NoNKN*MbM(LRKcJQIqIXI*H`Gn", 0, 0 } },
			roll = "M}MtMkMbMXMNMDM;M1M'LzLpLeLZLPLFL;L1L'KyKoKeKYKOKEK;K1K'JzJpJfJ[JRJHJ?J6J-", drop = "RwR}S/SDS[SsT)T5T:T=T@TBTDTFTGTITJTLTNTPTSTXT^TpU2UUUwV/V7V=VBVEVFVFVFVFVF", ahead = "O_O[OSOHO;O.O#NxNuNuNuNuNuNuNuNuNuN|O7O_P2PhQBQvRERfRvRwRwRwRwRwRwRwRwRwRw", side = "O_OfOxP5PRPpQ-Q?QFQFQFQFQFQFQFQFQFQDQ=Q1Q!PnP]PJP;P-P$O{OvOpOlOgOdOaO`O_O_", yaw = 0, } },
		{ id = "RapierUnderTheGuard", type = "thrust", f = { 13, 3, 7 }, pause = 6, zone = "mid", lunge = 0.1, gap = 3, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23},
			pose = { R = { "O!O%O.O:OGORO[O_O_O_O_OXOIO8O-O)O%O#O!O!O!O!O!O!", "RNRORPRSRVRZR_RbRdRgRjReRSR@R6R:RARIRMRMRNRNRNRN", "O_O_O_O^O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "OUOWObOqP'P9PGPNPPPPPNPHP=P-OUOQOKO?O?O?O=O:O5O.", "RgRmR|S5SOSiS~T.T6T;T<T6SjRwR<R9RARIRWRfRqRyS!S'", "O_O[OROFO9O.O%O!O!O!O!O#O1OHOZO_O_O_O_O_O_O_O_O_" }, N = { "P6P2P$OmOTO>O-O%O$O$O%O.OBO[P.P4P;PEPFPGPHPJPNPS", "J5J.IxI[I<H{HbHSHLHGHFHSI/J0JoJpJbJTJCJ6J,J%I}Ix", "O_OaOfOmOuO|P$P&P&P&P&P&OzOlOaO_O_O_O_O_O_O_O_O_" }, RS = { "Z_YTXGWoX0XxXHX5X;XBXLX`X=XaZ!ZPZ_Z~ZYZWZaZvZvZR", "O<O]O~PCPSPBPZPaPZPXPXPfP{P[OmO7O.O%O0O2O2O0O2O=", "QeQDQ#P`POPbPKPGPNPSPUPJP9P]QOR,R:RIRERKRTR`RiRi" }, RE = { "QSRoSpS{RlPwPwPwPwPwPwPwPwPwPwPwPwP}QKQMQFQ6QGR&", 0, 0 }, RW = { "FOE|ENE8EOF.EXEDEIELEMEQE-E3EfF;F>F0F/F;FEFMF=Er", "M6LjLILALTLpLgLiLkLjLeLTLvMLMyN8N9N:N&MyMtMvMtMg", "KFJ1I)H[I3JNISI2I<I@I=I6HoIRK>L[LaLRL,L*L/L<L%K1" }, LS = { "MKM4L~LwL~M6MPM}NUNuNrNcNpO$NlNVNJN@N4NDNyN}NHMY", "VPVWVLV8U|UdUKU,TeTJTDTJTcU>V;VcVXVIV8UiU*TtU-UY", "D'BhAV@[?{?n?~@zBGCKCwD:E0E}E`E7E7E7E8E{G0GBFeEa" }, LE = { "RQSsU)V'VeVxVuVGUfUDU7U'TOT:U-UVUCU/TqSkR1QfR7Rz", 0, 0 }, LW = { "PCPXPhPpPtPyQ%Q7QOQ[QVQGQ3Q$P|PvPgPVPHP>P9P8P;PB", "O]O^O_O_O_O^O]O[OYOYOZO]O_O_O_O_O_O_O_O_O_O_O_O_", "PGP2O~OhOKO,NpNfNjNuO(O;OWOlOlOfOcObOcOaOZOYO_Og" }, RH = { "XFX5X2WcW/VbVRVuW/W'VsV}WKX!X?XKXUX^XbXcXbXbXbXb", 0, "R1R?T'U.UBTIRKT9U+TtT)R{QwQ[QOQLQNQQQOQJQGQDQCQC" }, RK = { "I,IMI@I%H.F{FFFJGCHSINIwIWI%HtHkH`HVHRHRHSHSHSHS", 0, 0 }, RA = { "N$MlMNMgNqPZQnPhO<N9MiMdN'N;N9N;N?NCNDNCNBNBNBNB", 0, "O<O1NeN2MiMhNJM|MwMvN#NJN~O:OGOKOOOROTOUOVOVOVOV" }, LH = { "R~S$S+S1S3S/S'RzRhRNR2QwQgQcQnQzR+R8RRRcRlRnRgRg", 0, "NBNaORP_QdRGRXRFQtQ-P8OOO&NsNpNdNUNGN0N&N%N+N4N4" }, LK = { "F2F*EyEzF2FRFeFaFUFMFOF]FlFrFjFbFYFSE|EhEhExF6F6", 0, 0 }, LA = { "V>VCVFV3UbU/TvU'UNUzV<VMV[ViVqVoVjVeVkViVbVXVPVP", 0, "Q,PmP!N|N#MEM2M?MdNAO-OpPAPXP_PmP|Q-QAQIQHQCQ<Q<" }, RT = { "JzL2LaLIKMIpJXJtJXJDJ8J6KRL>L+KDKDK1KtK}KxKaKoLP", 0, 0 }, LT = { "GnG9FnFZF[FwG@H.I.ImJ#J$J=JSJAJ0J+J'I|J6JoK$JgJ7", 0, 0 } },
			roll = "J-J$IyIpIhI`IWIOIHIAI:I3I-I&H~HxHsHnHiHeH`H]HYHV", drop = "VFVBV8V*UyUkUaU]U]U]U]UeUxV2VCVKVQVVVYVZVZVZVZVZ", ahead = "O_OXOIO6O#NqNkNoN|O2OFOZOjOsOsOsOsOsOsOsOsOsOsOs", side = "O_OVOAO'NjNTNLNONZNiNzO.O=OFOKOOOSOVOYO[O^O_O_O_", yaw = 0, } },
		{ id = "RapierWhipCut", type = "slash", f = { 14, 3, 15 }, pause = 7, zone = "high", lunge = 0, gap = 3, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32},
			pose = { R = { "O!O'O4OEOYOkOxO}O}O}OxOkOXOFO9O4O1O.O,O,O,O,O-O1O7O=OEOLOSOYO^O_O_", "RNRBR%QXQ*P]P;P.P-P+P3POPxQEQmR,RHRdRxS!R~R}RzRuRmRdRZRPRHRAR<R:R:", "O_O_O_O`O_O^O^O^O^O^O^O_O_O`O`O`O`O`O`O`O`O`O`O_O_O_O_O_O_O_O_O_O_" }, W = { "O.O/OAO]O~P?PWPcPgPoPxPxP]P7OrOsOwP*P0P!OrOfO]OWOWO]OeOsOzP(P2P:P?", "S'RnR*Q(OwNpN!MZMOMDM;MPNUOsQ,QtR=RXRwS>SYSmSvSwSrShSWS@S&RdR@QxQR", "O_OcOoP!P2PBPNPRPRPRPRPMP9O~OhO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "PSPOP8OsOKO'NhN[NXNSNONYN|OIOlOoOoOeObOmOvP!P(P)P%OyOmO]OROEO;O4O0", "IxJ;K<LcN:OfPpQAQKQUQTQ%O_N!LMKMJkJ8IfI=I$HpHiHlHwI*IAI_J!JEJjK0KS", "O_O[OTOKOAO7O1O.O.O.O.O1O=OLOYO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "ZRYLX/WVX5Yu[g]S]`]l^(^h]IXaWr[8[5Z9YWX(V~VXVYW'W'VkV|W)UyTtT]TMTL", "O=OUOhOoP*PhQCQ^QkQzR(QuQ2PlQKPlP9P;P9PeP}Q0Q;Q7Q5Q5Q'PsP{PwPaPHP/", "RiR^RYRaRWR)Q^QSQTQVQ_R&RZRsR,R_S(RvRlR6QpQUQ?Q6Q/Q&Q*Q1Q$Q#Q'Q.Q8" }, RE = { "R&SHU*V2UnSnQaPwPwPwPwPwS[X`XTQ}PwPwPwR?S*S2RsR>R<RWRHR;SJTLTaTqTz", 0, 0 }, RW = { "ErE,D2C;BxDbG]H^HpI/IPIQG:E#DTF&E}E|ExE`EXEdEwE{ElEYESEWEaEqF/FHFW", "MgM?LVKKJ4I9IFIkI~J>JmKEJ>I=K!MDMsN&N3M~MxM}N.NLN`NlO$O5NyNYNLN@N9", "K1I7FqE/DgFsJ5KGK_L(LXLrJ3G?F~J|KXKsL(K<K$KAKzL_LxL~MYN5MPLpLtLxL{" }, LS = { "MYM%MGMtNXOJOxP&P(P(P&OqO?O9OeObO=NzNSN4MuMYMCM3M'L}M!LrM'M2M9M8M0", "UYVWWsX}YUY`YLY`YuYZY?Y!X@VeTiSwStSxT/T>TGTJTOTYTmU.U5VQW&WbX6X^Xx", "EaDLDADaEXFYFgFaF`FvG8GfH/HfI>I;HqH5G@FWF$EZEBE0D{DaDvC0C$BgBcBlC2" }, LE = { "RzSvT6T4S[RwRoS@SrT5TpUcVTVTUnV!VcW,W8W)VeV<UsUSU>U:TgV9VOVrW'W*Vn", 0, 0 }, LW = { "PBPOPiQ+QMQkQ~R-R6R4R2R:RDR>QvQ5P@ODNON(N+NFNnO8O[OxP2PFPVPfPtQ#Q)", "O_O_O_O_O_ObOdOeOeOfOfOfOgOgOfOaO^O]OXORONONOQOUOYO[O^O_O_O_O_O^O]", "OgOlOaO[OfO}P1P5P7P?PAP?P<PAPLP?P%OrO~P9PLPVPUPJP;P+OtOiOSOBO3O&Nr" }, RH = { "XbX@X-WQVQU;T(TTT_T,TZU!U8USV^W)WCWVWeWlWmWkWaWHW%W-V~VdV>UpUFU&U&", 0, "QCP|PIO}OeO]OXP?PgPaPDO{OWO{PJPoQ9QaR&R;RFRPRURQRGRAR'Q[Q,P]P<P/P/" }, RK = { "HSI3I>I0I9I{KFJtKOMAMAMAMALpK!J6I_I4HsHeHbHcHmI*IQI4HvH`HYHfI%IIII", 0, 0 }, RA = { "NBN#MiN=O%OMO7NxN(LgKpKQKhLpMcN)NDNZNkNrNrNrNoNhN]N^NyOFOrP7PKPNPN", 0, "OVOUOZO[O]O_ObO4NyNvO1OKOdOROGO>O6O0O*O'O$N}NwNnNbNfNkNrN}O.O;OAOA" }, LH = { "RgRkRlRUQwPuOlO2N}N_NcOCP4Q&QmR:R]R{S1S6SFSISBS.RnRHQ{QZQ<Q!PnPgPg", 0, "N4N&McMAM.M.M<MJMSMbMkMfMWMEM3M*M$L~M!M(M$M-MAM^M{N9NMNYNcNjNnNoNo" }, LK = { "F6FCFpGfI%J^L3LyM$M5LtKfJQIKH[H/GmGQG<G.FZFAF;FKFnGCH%HMHuI;ISI^I^", 0, 0 }, LA = { "VPV9UZThSuS2RbRSR`RmS0ShT<T]TiTjTeT`TaTkT}U0U?UIUIUAU1U$TsTeTZTVTV", 0, "Q<QDQXQoR$R+R!QrQiQYQPQVQfQ{R/R6R9R:R7R2R2R*QvQ_QEQ,PuPhP]PTPOPMPM" }, RT = { "LPM|OoQSRDQ`PJOkOKN{N:M[O=PYNmJsI9IkJ8KjLULdLWL2L-L<KkK<LGMQMlN,NJ", 0, 0 }, LT = { "J7IxJTKCLRMnNeN|N{O2O3NnNRN>NHN6MhMCL|L[L;KxK[KCK-JuJpJ:JbJ{K<K[L$", 0, 0 } },
			roll = "HVHSHQHOHMHLHLHKHKHKHKHKHKHKHKJ3JHKrKrKrKrKrKrKrKrKrKrKrKrKrKrKrKr", drop = "VZVBU`TfSdRjR*QoQoQoR#RTS:T#T[TyU0UAUOUYU]U]UUUBU&TaT;SsSPS4R~RwRw", ahead = "O_OZONO@O2O&O!O$O+O6OAOMOVO^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", side = "O_OhO~P>P[PrP{PyPtPmPdPYPPPHPBP=P8P3P-P(P#O{OvOrOnOjOgOdObO`O_O_O_", yaw = 0, } },
		{ id = "RapierLongLunge", type = "thrust", f = { 39, 4, 44 }, pause = 26, zone = "mid", lunge = 0.35, gap = 3, fastest = 1.6,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,15,17,19,20,21,22,23,24,26,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,55,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71,72,73,74,75,76,77,78,80,81,82,83,84,85,86,87},
			pose = { R = { "O_O_OaOcOfOiOkOnOpOrOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOhOSO9N|NhN`N[NXNVNVNVNVNVNVNVNVNVNVNVNVNVNWN[NbNiNqNyO$O+O1O5O6O6O6O6O6O6O6O6O6O7O@OGOMOTOYO^O_O_", "R:R6R*QuQ`QGQ0PvPcPUPNPNPNPNPNPNPNPNPNPNPNPNPNPNPNPNPMPKPHPDPAPQPxQKQ|RERVR^RdRgRgRgRfRfReReReRdRdRcRcRcR`RVRHR8R&QpQ]QLQ>Q5Q2Q2Q2Q2Q2Q2Q2Q2Q2Q5QLQ]QmQ}R-R7R:R:", "O_O_O_O_O_O_O_O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O_O_O`O`O`O`O`O`O`O`O`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "P?PCPGPNPXPhP}Q8QRQpR/RHR[RhRuRzS!S$S'S(S)S*S+S-S.S.S+S&SFRtR$Q2P6P)P#O|P,P+PPPgPhPjPnPrPtPuPvPwPvPsPiPbP[PYPXPXPWPSPKP@P4P&OuOhO_OWOQOMOJOHOFOIO]OlO|P/P>PJPRPU", "QRPzP)N~MjLQK=J5I@HeHMHVHbHlHzI$I&I&I&I%I$I$I$I#I!H|HvHlHbHQH<H&HBHzJ!L@P*TQU6U(U5U=U@UBUBUBUBU@U=U8U3U/U!TdT;SiS5RbR7QrQXQJQFQHQGQDQ?Q9Q3Q.Q(Q%Q+Q1Q8Q?QEQJQMQM", "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O^O[OYOUOQOMOIOEOCOAO@O@O@O@O@O@O@O@O@OAOFOJOOOSOXO[O^O_" }, N = { "O0O-O)O!NuNhNVNAN,MrM[MHM:M1M(M$L}L{LyLxLwLwLvLuLtLtLvLzLbM(MeNJO@O^OuP)P'P*OnO^O_O[OXOVOTOSOSOROSOUO]OcOfOeOaO[OVOSOSOVO[OcOmOvO}P%P)P,P/P1P2P/OvOgOTODO5O)O!N}", "KSL,M'N;O_Q*ROSiTmUSUqUjU`UVUIUBU@U@UAUAUBUBUCUCUDUGULUUU`UoV%V%UBT<RmP;L]HOGkGtGhG`G]G[GZGZG[G]G`GeGiGmG{H@HrIPJ3JrKMK|LBLXL_L]L^LaLfLkLpLuL{LzL`LKL6K}KkK^KWKW", "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O`O`ObOdOgOiOlOnOoOpOqOqOqOqOqOqOqOqOqOpOmOkOhOeOcOaO`O_" }, RS = { "TLU:V4U_TaT$SyTGU+UiV;VTVgVsW#W*W0W3W6W9W:W;W:W9W:W;W=W>WnW7VGU^TjT_TyUtU^W8YDYAXZX<X5X?XIXFXHXNXVXmY)Y-X8VxUbTZSoSMSaTuU!ToTmTsT<STS1RzRqRpRwRrRDR;REReS8SvTZU1", "P/P#P-P@P=OxOANdN4MlMHL}L_LFL&KkKTKIK>K3K(JzJeJNJCJ8J,I~IpIiIsIvI)GjF;E(G`H`I:IOIGIPIbItJ&J1J<JGJQJfJwK$K3KAKWKwL>LaLxLiLbLeLdLcLxM0M9M?MEMIMLMRMhMpMwM}N%N(N,N1", "Q8Q,PbP;P3PUQ6QqR4R?RGRRRURPR;Q|QaQSQGQ;Q/Q$PjPTPIP?P4P*P!OqONO2OnQZS`UJR>QIP}PuQ-Q2Q.Q*Q*Q.Q2Q7Q=QJQ]QfQjQoQlQYQ<P{PdP]PcPgPoPxPtPqPmPhPbP[PUPPPEP?P:P6P1P+P#Oy" }, RE = { "TzT-S.StU8VRWXXBXdXhXzY[Z,ZHZ[Z]Z[Z[Z[Z[Z[Z[Z]Z^Z^Z]ZYZTZQZEX~WjWVYw^(`.X^TkPwPwQTQ^QKQ/PwPwPwPwPwPwPwQ%Q}S2T+T^TeT=S@QHPwPwPwPwQXRGRnS&S1S3S-S9T4T^TvTyTgTBSrSO", 0, 0 }, RW = { "FWFxG2FnF4E]E?E<EVF#F3EmELE6DzDmDgDdDcDbDaD`D^D]D_DcDmD}E-EJFqH9IdI.GvG,EpESE7E7EIEjF2FUFpF{G$G%G#FwFnFeFFF$ElEjEyF<FnG]GjGiGgGfG[GKGEGCGEGHGKGIG/G$F{F}G'G3G@GI", "N9NHNaNBN!MwN(NCN`NwO(O,O2O7O>OAOCODOEOEOFOGOHOIOIOHOFOCO<O;OGOiO{NtN9L|N4NMNfNeNON=N2N1N2N.N,N-N0N:NCNDN)MdMFM0M&M,MHN?NbNlNyO)NnNONCN<N8N6N5N.MnMgMiMrN%N:NPNc", "L{MRN*MAL+K,JiK?LXMhN8N+M|MwMtMrMqMrMtMuMwMzN#N)N+N-N.N1N#N=O2OjOsN~MxKoL=L8L5L2KxL&LFLlM)M-M/M1M4M;MCM<LMKEJYJ:JFJ|L#MpNENQNbNtNOM|MhM]MXMWMXMMLqL^LYLhM'MNMwN8" }, LS = { "M0M.M=MpNWO2OlOtOqOqOnOjOeOcO^OMO5O'NzO#O.O3OOOROWO]OaOnP(PCP]PuQ6QNP{PBOKNBM,KuJnIxI6HdHUHGH:H,GzGQFvFXF=E}E]E6ETF:G&GmHQI/I^J&JEJbJ|K5KIKZKhKmK^KSKFKuM2MoMeM`", "XxY-X~XKWvWIVIToSpS?S#RfRmRUQvP}OsO<NUMAKrJkINI8I7I_JAK5L<MWNsP'Q$QqR:RtSgSwT<ThU:UlVFW,WPWeWqWwWyWvWrWwX(X@XcY0YGY[YoZ!Z*Z(YxY`Y>XvXPX,WgWIW2W#VcVNV:U8SbRzRxRt", "C2CpE$FNGRH!GrG0FmFrFpFgFVFDF!EYE;E3DzD'BMA,?O?R?W@/@zAxBoCLCtD;DkELF=G)G[FvE{E!D=C{CrCmCaCYCTCPCKCDC<C4C0C3C;CCCPCXCXCTCSCXCfD$DTE0EjFBFsG?G`GoG`GQGAGxHoHvH^HO" }, LE = { "VnVIUjU$TdTpTiT8TJU3UpV<VeW&WYWxWyWtWRV6T2RVPwPwPwQHR=ShUZWFXiYjZHYvXiWcVjU~U:TPS`RhQoPwPwPwPwPwPwPwPwPwPwPwPwPwQ>QvRVS>T'TjUGUtV4VEVKVKVFVBVFVWW2WKWbW$ULTkU(U8", 0, 0 }, LW = { "Q)Q5QPQyR>RGR/QaQ5P{PuQ*Q<QEQAQ,PnPdPXPKP<P3P/PDPUPmP~Q&PzPbP:O`NiMUMHMIMeNDOAPNQZRWS=SoS/RIQkQ8PmP:P'P)P1P>PLPYP^PaPdPlPxQ,Q=QPQbQnQsQsQoQiQjQoQvQsQkQaQUQEQ3Q$", "O]O[OXOVOXO^OdOfOcO`O`OaOcOcOcObO`O_O^O]O[O[O]O^O_O_O^O]O]O_OdOhOkOcOYONOCO?OFOYOoO|O}OvOhObO_O_O_OaOcOdOcObOaO`O`O`O_O^O]OYOVOTOROQOROSOUOVOWOXOYOYOZO[O]O^O^O^", "NrNcN[NhO,OXP+PYPaPSPNPPPUPXP_PePeP`PYPRPJP@P(OtOcONO7NyN^NJNFNQNrONOqP=PoQGQuR0R*QhQ7P^P/OtOdOTOEO'NjNcN`N^N[NVNNNCN7N*M|MsMnMoMwN&N4NCNQN_NkNwO'O*O-O4O?OCOBOB" }, RH = { "U&U:UhV8V?VEW,WlY]Zh[6ZxZ=Z@ZFZKZPZRZTZUZWZXZ[Z]Z^Z_ZKZ{]D^G[yYmXtY%XoY'YEYZYsZ+Z6Z8Z8Z8Z8Z8Z8Z8Z8Z8Z7Z7Z%YLYjZ1Z=Z%YHXVWdW&VbVhVhVcVZVPVHVDVDV?U{UcUFU*ToT[TTTT", 0, "P/P,O~OjONO/O<OSOvPSQLR3Q&Q(Q*Q,Q.Q/Q0Q0Q1Q2Q3Q3Q3Q3QHT(UIUIRXQ3PnPkQ5QjR(R8RGRSRZR_RcRgRjRmRpRsRuRxR{R|RuRcRVRGR0QgQ2PVP*OpOnOwO~P'P+P.P0P1P1P3P?PGPNPUPYP]P^P^" }, RK = { "IIIHITJ-KbMAMALOI%FHDIC2BoBmBhBdB`B_B]B[BZBYBWBUBUBTB8AFAqCYFUJsMAMAMALxLPL7KyKcKWKVKVKWKWKWKXKXKYKZK[K[KnLIK_J6HjG]FzFhF}GPH7HdI7IkJ?JkK.K9K9K<KSKeK{L4LJL[LcLc", 0, 0 }, RA = { "PNP;O^NULtJ`IaJ1KeM9NvP]Q]Q]Q[QZQZQYQYQYQYQXQXQXQXQXR+RNQ)NIKnI]GkGkI(IqJ'J1J9J?J@J@J@J@J@J@J@J?J?J>J>J>J:J,J@K6LEM_NsOtPSPgPMOxOGNvNLN+MqMhMhMhMjMjMiMgMeMbMaMa", 0, "OAODOLOWOeOrOhO_O^OqP4P>OtOtOvOxOyOzOzO{O{O|O}O}O}O}O}PiR-RtPpOiOTO[OWOZOcOjOtO}P$P%P$P$P$P$P$P$P#P#P#P#OvO^OkOzO}OrOcOZO]ObOaO]OYOVOSOQOOOOOOOMODO<O4O,O$N}N{N{" }, LH = { "PgQ,QoQ`PyO}O5O%OmQ&Q|RDRDRERERFRFRFRGRGRGRGRGRGRGRGQfP<NFL)I;HeHGHCHfI&I3I6I4I1I-I,I,I+I+I*I*I*I)I)I)I)I,I4I@IPIcIwJ/JBJSJ`JPJTK+KkLSNrP6PyQ*Q)Q!PzPtPoPkPhPfPf", 0, "NoNlN[NQNTNfNzO%NlN(M6LlLiLgLbL^LZLXLWLULTLSLQLOLOLOM'N(NyOOOlOoOVO/NdNCN8N4N2N2N4N8N;N>N@NCNENGNINLNNNNNRN]NlO!O8ONOeOyP-P:PBPCP>P4P&OtO`OOOHOFO;O3O*O!NyNtNrNr" }, LK = { "I^I4G_FtF`FpG'FoEkDCCUC?C<C:C5C1C.C,C+C*C(C'C&C$C$C$CEDFF6I4MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAJ=H~HSH^HaHuI&I5IDIPIYI^I^", 0, 0 }, LA = { "TVT^U4U}VsWaX=XmY3Y=Y%XjXlXnXpXsXuXvXwXxXyXyXzX{X{X|YJZ&Z/YMWaVtV/UXUQUJUFUGULUQUUUUUUUUUUUUUUUUUUUUUUUUUQUDU1TvTZT>T!SeSOS@S>SPT+TaU/U}V!UnU_UZUEU5U%TsTeT[TWTW", 0, "PMPOP[PePdPTPAP9POQ1QrR1R3R6R9R=R?RARBRCRDRERGRHRIRIR&Q5PAOjOUOVOdOxP6POPZP_PaPbP`P_P^P]P[PZPYPXPXPWPVPVPTPOPGP=P0O~OnO^OOODO@O?O>OAOIOTOgOxO~P#P-P4P;PAPEPHPJPJ" }, RT = { "NJNIN0O0PoRmTpV^WzXjYBYmZ)Z6Z=Z=Z?Z@ZBZCZDZDZDZEZGZIZLZNZtZQY_XKWkYb[d^oVwTMROQtR7QxQ?PZP(OrO`OLO6NfN;N7O-O|P<P/OfO2NKL}LVLYLZLYM-M]MoMwMzMzMwMyN/N3N4N2N-N#MqMe", 0, 0 }, LT = { "L$LUMLNnPDQoS1U,UuUwUsUoUkUqV)VNVxW0WNX)XmY@Z*Z'Z$YaY<X[W^VaV%U^UFT|T+RyQQOiMvL'JCHxGiFbF7F0F<FVF|H*IMJ&J^KJLEMKMJLzLML.K~L#L-LAL`M!M=MUMkM}N2N@NNNQNONbO@O|PAPe", 0, 0 } },
			roll = -349, drop = "RwS,S]THUEVJWQXSYIZ+ZMZUZYZ^ZeZlZrZtZwZyZ{Z|[![%[&[&['['[([([([#ZwZkZ_ZUZRZYZiZy['[([([([([([([([([([([(ZvZMYnY#X,W2V;UMTnTET6T6T6T6T6T6T6T6T6T2StSaSLS9S)R{RwRw", ahead = "O_OVO@N}NTN'MUM(L]L<L&K{K{K{K{K{K{K{K{K{K{K{K{K{K{K{L,LLL{MVN6NsOMO{P=PHPHPHPHPHPHPHPHPHPHPHPHPHPHPHPHPHPHPHPFP@P6P*OyOiOWOEO3O!NoNaNTNJNDNBNBNBNBNBNBNBNBNBNBNB", side = "O_OcOoP#P8PPPiQ$Q9QJQVQZQZQZQZQZQZQZQZQZQZQZQZQZQZQZQVQKQ<Q*PrP^PJP9P-P&P#O|OyOvOtOqOoOlOjOhOgOeOdOaO`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", yaw = 0, } },
	},
	heavy = { id = "RapierHeavyFromAbove", type = "thrust", f = { 33, 4, 34 }, pause = 18, zone = "mid", lunge = 1.05, gap = 3, fastest = 1.156,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,15,17,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71},
			pose = { R = { "O_O`OcOhOoOvO}P(P/P5P:P=P>P>P>P>P>P>P>P>P>P>P>P>P>P=P-OiOCO%NsNmNhNdNaNaNaNaNaNaNaNaNaNaNaNcNeNhNlNpNuNzO#O(O.O4O:O?OEOJOOOSOWOZO]O_O_O_", "R:R5R)QrQYQ=P}P`PDP,OvOjOfOgOgOgOgOgOgOgOgOfOdObO_O]OzPWQ>QuR-R3R8R<R>R>R>R=R=R=R=R<R<R<R<R<R;R;R;R;R;R;R;R;R;R:R:R:R:R:R:R:R:R:R:R:R:R:", "O_O_O_O_O_O_O^O^O^O]O]O[O[O[O[O[O[O[O[O[O[O[O[O]O]O]O^O_O_O`O`O`O`O`O`O`O`O`O`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "PTPSPUP[PdPnPwQ#Q(Q*Q(P}PpPaPEP5P.P.P/P1P4P:PDPRPfP|Q8QQQAQ*PrOXOjO|P5P7P=PCPHPJPJPFP<P,OtO_OBNsN>MpMQM>M2M,M)M)M+M-M2M7M>MFMNMVM^McMgMg", "QFQ=Q(PfPAOwOMO%N]N=N&MvMvM}N,N5N8N8N7N5N3N0N-N*MuMNM#L[L&LPN`RmSISFSXSgSqSzT#T&T&S|SnSUS5RgR3QdQJQ>Q5Q.Q+Q,Q1Q9QCQMQTQZQ^Q_Q_Q^Q]Q]Q^Q_", "O_O`ObOeOiOnOsOxO}P$P'P)P*P*P*P*P*P*P*P*P*P*P*P*P)P(P&P#O}OyOqOaO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "N~N~NyNqNgNYNLN@N7N1N/N2N;NFNZNhNmNmNlNkNhNdN[NQNCN3N-N2NZO%O@PAP8P.O|O{OvOrOnOlOmOpOwP&P5PDPWPwQ?Q[QoQzR!R!Q|QxQsQlQeQ]QSQJQAQ9Q2Q-Q*Q*", "K_KlL0L`M=N!NfOKP,PcQ/QHQMQFQ;Q3Q0Q0Q1Q3Q5Q7Q:Q=QNQqQ{QcQTPUNBJMIqIpI^IPIFI>I8I5I6I<III_I~JHJxKDKZKfKoKuKxKwKrKkKbKXKQKLKIKHKHKIKJKJKIKH", "O_O_O]OZOXOUOROOOLOJOHOFOFOFOFOFOFOFOFOFOFOFOFOFOFOGOIOJOLONOSO^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "UfUWUHUGUfVEVyW!WVY!YkZL['[Z]P^!^6^7^6^4^/^&]v]b]W]^^4]~_X^G[FYrZ&Z%YqYgY]YSYJYBY;Y8Y:YCYMYRYXYcYfY_YJY-XgXAW{WXW8VtVQV-UfU@TsT:S+Q{PmOa", "N6N:NFNTNfO%OFOIOLP*P+P'P#OzOnOdOZOXOVOTOSOSOTOWO[O^OMN7MNK9J?I;IZIQI#HgHXHOHHHAH;H6H1H-H,H2H=HAH;H5H6H<HDHMHZHiH{I2IHIcJ#JBJeK+K0JVJ;JC", "OtOmOdO]ORO;N{N~N~NCNBNENHNLNTNXNVNTNRNONLNGNBN;N4N/N<ODP(RFS5T0SfSgT3TGTRTZTbTjTtT~U,U8UDUJUMUXUrV.VBVUVhV{W1WDWVWjW|X2XCXSX`XaWvVOU:T:" }, RE = { "S%S/SASIS8RjRMRvRiQ(PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwR{SwWcWkWrV*V2VBVKVEV;V6V=VQVqW=WoXMY5YxZMZgZqZ}[0[A[O[X[][_[b[i[r[|]$]#[{[s[m[k[l", 0, 0 }, RW = { "GbGaGCFpF9EkEQEbFOFmGRH>HbHjI3I]IvIyI{I}IzIqIYI,GJC_?v@<=[6!1!/c0/0>181e202N2a2g2b2U2H2A2>202!212c353J3N3I3@373/3'2{2r2h2b2b2j2y3/3B3R3]", "NpNbNFN4N?NnOOP4Q<S+T8U%UVU}VYVvW$W%W%W$W$W$W'W.WEWGVhWaXh[Q^Ia1aCa;a5a8a5a+`u`Y`8_o_I_(^q^p^|_#^w^t_$_>_``'`K`pa7a]b)bSc!cKcrd7dUdpe(e6", "NTNAMkM,LfM;O*Q?RmTRTMT'SuSyScS@S*S'S%S$S&S/SFSuUZYU^X^&`Zh%mEo)n0mkkqjxj7ioieirj2jWj{k4k?kPk_kIjnj8iwigi[iOiBi0hwhZh5g_fwf!e&d4cUc,bnb[" }, LS = { "N{O4OIOXOgOsP#P2PCPUPiP}Q9QUR8RrSRSbSnSuSnSSS&RGQfQKQ@QCQ_QpQuQgQGPXOAN=MJL_K|K]K[K'J0IMI#HsI&I-HDG[G*FbFFF7F3F8FEFVFjF~GYICK[M-MhN$N[O2", "Q}QzR#R3RFRZRpS&S3S;S;S1RmRCQHPdP&OtOgO]OVOUOYOgOzP$P!OlOHNjMxM7M[O2Q4R`ScT2T+SJRlRkS(S8S>S<S9S3S+R|RxR}S)S3S<SBSFSHSGSES;RxRNRJRrSNSjT&", "I^IlIyJ(J+J(J%I~IzIzI|J%J)J,J<J^KFK]KpL$L0L6L9L?LNLYLWLHLFL/KRJcJ^JhJAI!G]F[F>FwGhH#H'H;HaI6IoJBJQJSJRJTJYJ_JcJdJaJ[JTJKJCJAJ6IwIbISIQIT" }, LE = { "X^X`X`XaX`X]XVXPXKXLXSX`XcXeXXX7WMW5V|VkVkW$WMX$XSX^XbXdXjXvX}X{Y%Y5Y7XtWxVRTqRyQHPwPwPwPwPwPwQ+Q|RzStTdUIV#VMVnW'W4W9W4VrUjTLT$TWUPUvV7", 0, 0 }, LW = { "QLQPQRQQQNQIQCQ?Q<Q<Q@QAQCQAQ4P~PhPcP`P^PbPjPtP}PrPsPxPrPbPBOYM|MsM_M4LmL]L]LhMHN:NuOKOqP,P8P>PGPSPZPcPoP~Q0Q<QFQMQOQPQNQNQSQZQ]QWQOQGQ?", "ObOcOdOdOeOdOdOdOdOdOdOdOdOdOcOaO_O_O^O^O_O_O`O`O_O_O_O_O_OdOuP?P?P>P6P#OiOROAOAOJONOROVOYO[O]O^O_O_O_O_O^O[OZOYOYOYOYOYOZOZO[O]O^O^O_O_", "P9PCPNPXPaPgPjPmPnPpPsPtPtPuPwPtPcP[PSPLPFPBP?P:P$OkORO+N[MzM+LkLtM,MgNUOAP%P[PkPePmPuPpPaPMP5OwOaOLO9O(NxNmNgNeNeNfNiNmNtO&O:OIONOQOWO]" }, RH = { "U&U#TtTKT1TiUCUMU/TPSyS&RPS0S1S3S8S:S/RyRhQsRDSUT>T,UIVLW%W*X%XUX}Y=YPYYYZYZYZYZYZYZYZYZYWYOY@Y-XrXTX3XQXkXxXqXTX&WKVoV;U~UfUPU?U1U)U&U&", 0, "P/P+O}OlOVO;NyN^NMNKNYNtO.O4O4O4O4O3O4O5O6O>OrPZPqPWPEPHPWP|Q@QPQ_QjQsQxQzQ}R!R$R&R(R*R,R.R-R,R*R'R#Q{R!Q~QyQkQRQ1PlPPPAP=P:P7P4P2P1P1P1" }, RK = { "III_JCKlM6MAMAMAMAMALULHL/JTJSJPJHJDJWJwK8L;JZIQJKMAMAMAMAMAKuK;JlJLJ8J/J.J.J.J.J.J-J-J-J0J8JDJVJmK,KNJlIqHrH!GFG(G(GAGtH6HSHoI(I9IDIHIH", 0, 0 }, RA = { "PNP;OaN[L{J|HzHNH|J3L;M{N|O6O7O8O;O=O@OCOGOkP~PVNfKTI5H8HjJ]KhKyL(L/L3L4L5L5L5L5L5L5L5L5L5L4L2L0L,L'K}L-L_MGN:O/OyPVPyQ!PuPlPcPZPTPPPOPO", 0, "OAOCOIORO`OpP!P/P=PHPGP<P-P%P%P%P%P%P%P%P%O~OPN|NuO&O9O=OAO:OEOOOXOaOgOiOiOiOiOhOhOhOhOgOfOcO]OUOMOCO9OBOKOPOPOKOFOEOFOFODOBOAOAO@O@O@O@" }, LH = { "PfPnQ'P]OlNbMKMXN>N~OgP4P:P>P?P@PDPFPHPDP2OtO;N%K>K5J~J`JFJ6J+J&I~IzIwItIeIxJoM&PKRVS?S>S;S7S1S*R~RtRhR[RMR>R.Q{QjQWQFQ4Q$PqPcPVPMPGPDPD", 0, "NrNsNpNwO)O;OKOUOUOKO=O/O%N~N~N}N}N}N}N}O!O(O7OPOmP$OxOQNzNLN:N5N2N/N/N0N.N.N5N6M|MuN#N'N,N1N7N=NCNHNNNSNWN[N`NcNeNhNjNkNlNmNnNoNoNoNpNp" }, LK = { "I^IZH|I1I}KGM=LjKgK2JAJ$JBJJJIJFJ?J;J7J@JdJ`J=JEM6MAMAMAMAMAMAMAMAMAMAMAMAMAMAK0F}E6DoDpDrDwE$E0E?EREgE~F:FTFrG2GPGpH2HPHnI-IEIZIkIvIzIz", 0, 0 }, LA = { "TWTQTaTiTdTBSWS:S$RmRUR<R+R%R&R'R+R-R/R1R3RERbReQdQcR+RjSKS~T=TITST[TbTeThU*V(WWX<WtWVWYWYWWWSWLWCW8W+VzVjVYVHV6V$UoU]UJU:U*TzTnTeT_T]T]", 0, "PJPIPIPBP3O|OkObOdOpP#P2P<P@P@P@PAPAPAPAP?P9P+OoOTODOJOgP1PSPaPePhPiPiPhPfPjPwQ9QgQeQRQNQJQEQ@Q:Q3Q-Q'P~PxPrPmPhPdP`P[PXPUPSPQPOPNPMPMPM" }, RT = { "MlN3O(P9QOROSNU/UyTRTkU!U%T~T{TyTxTxTyTyTxTvTpTaTDSzSIT9T#T'U7W'WFW_WqWxWyWrW_WBV|VTV.UgUIU<U2TgS~SDS,S-S?S[SzT9TSTmU)UAUTUaU]U8SsR`QEP!", 0, 0 }, LT = { "PDP3P&OxOmOdOZOPOFO;O-NxNiNWN3MuMrMxN#N,N5N<NIN`O&OIOgO|P/P%OYO2O*O-O6O/N~NeNHNCNWN]NVNSNSNXNkN{NoNqO8OsPUQ5QiR4RQRdRnRjRbR`R}S0RvROR/Qg", 0, 0 } },
			roll = 0, drop = "RwRqRbRJR-QjQFQ#P`PBP+OyOsOsOtOvO{O}P#P&P)P-P1P6P;PCQ6RoTbVAW:W_W~X:XLXUXVXVXVXVXVXVXVXVXSXKX>X,WtWZW?V~V^V=UxUUU3TpTOT1SsSYSDS2S%RzRwRw", ahead = "O_OZOMO;O#NeNGN)MiMMM5M#LsLoLoLoLoLoLoLoLoM!MFM}N`OHP1PqQHQlQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQyQy", side = "O_OaOhOrP!P0P@PPPaPoP|Q)Q0Q2Q2Q2Q2Q2Q2Q2Q2Q.Q&PwPhPWPGP8P,P!O{OyOxOvOuOsOrOpOoOnOmOlOjOiOiOhOgOfOeOdOdOcOcObObOaOaO`O`O`O`O_O_O_O_O_O_O_", yaw = 0, } },
	skill = { id = "RapierCriticalTheSalute", type = "thrust", f = { 42, 4, 44 }, pause = 22, zone = "head", lunge = 0.1, gap = 3, fastest = 1.378,
		motion = { free = true, settle = 24, cut = 76, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,22,25,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,56,59,62,64,66,67,68,69,70,71,72,73,74,75,76,77,79,81,83,85,87,88,90},
			pose = { R = { "O_O_O`OaObOdOfOhOjOlOnOqOsOuOwOyO{O|O}O~O~O~O~O~O~O~O~O~O~O~O~O~O~O}O}OqOZO=O!NiN`N[NXNVNVNVNVNVNVNVNVNVNVNVNVNVNXNZN^NbNgNlNqNwN}O&O,O8ODONOWO]O_O_", "R:R9R7R5R3R1R.R+R(R%R!Q{QwQsQoQkQgQbQ^Q[QZQZQZQZQZQZQZQZQZQZQXQSQLQDQ<QBQWQwR:RUReRlRrRvRwRwRwRwRwRwRwRwRwRwRwRwRvRtRsRpRnRkRgRdR`R]RXRQRJRCR>R;R:R:", "O_O_O_O_O_O_O_O_O_O^O^O^O]O]O]O[O[O[O[O[O[O[O[O[O[O[O[O[O[O[O[O[O[O]O]O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "PXPWPUPTPRPOPLPHPDPAP=P:P8P7P7P7P8P:P<P?PAPHPQPUPUPTPRPOPKPGPAP;P6P*O|OrOfONOmPRPsPKQ+Q=Q;Q=Q@QCQDQEQFQFQFQDQCQIQRQbQwR2RHR~R<QwQQQ2PuPYPXPbPmPuPwPv", "QQQRQRQQQQQPQNQLQJQHQFQDQBQAQ?Q=Q<Q:Q9Q7Q6Q1Q(P|PxPsPnPiPdP]PEOqO+N;MGLYKzKWKaL[N|T>U(UDUHUGUDUBU@U>U>U=U;U9U<UAUBU?U;U4U-T~TwTlT_TPT?SwSQS0RpRXRPRF", 0 }, N = { "NzN{N|N|N}N~O!O#O$O&O'O'O'O&O%O#N~N|NyNwNuNpNiNgNfNgNhNkNnNqNuNzN~O*O2OBO]P&P%O`ONOoODO8O9O7O5O3O3O1O1O1O1O2O3O.O&NvNeNNN;MmN<NQNiN}O.O9O1O!NqNgNeNe", "KTKTKVKZKaKgKoKxL%L/L9LCLMLVL`LhLoLuLzL~M$M(M0M8M<M@MEMJMOMUMkN;N{OePRQ-QHQFPyOjMMHNGeGGGCGCGFGHGJGKGLGLGNGPGMGIGIGMGSG[GeGsG|H,H;HLH`I,ITIzJ<JTJ]Jg", 0 }, RS = { "U2T|TcTET&SdSGS/R}RuRxS%S7SLSdSzT2TDTRT]T`T]TZT^TbThTrU&UAUkVGWHX+X[Y.Yz[G^C^w_wbJd$fZfIeheJe>e3e#djdNdUdUdUdUdVdVdVdVdVdVdVdVdVdVdVW1W(VdV:UoUDU-TY", "N*N*N+N.N0N0N0N.N*N&M~MzMvMsMqMnMkMhMfMcMbMhM{M~MyMpMaMIM,LcL1KHJVIsI3H3FsFTG/FUJ-LNQfQDQ-Q5QIQ^QlQxR$Q}R%R-R+R$R&R.R:RJRURsRfRkRpRxK{L-LCL[LtM+M2M<", "OsOsOtOvO{P'P4PFP]PvQ2QJQ`QpQ|R(R.R1R1R.R&QbPyP]PXP_PpQ/QVR.RqSlTpUiVcW{YWZ5Z=[p]r]jYxZ-Zi[%[*[%Z~ZzZ{ZxZiZ`Zj[/[D[Y[g[P[g]T[m[R[j[jR1QrQQQ0PoPYPRPM" }, RE = { "SlT)TMT{URV/VlWLX+XaY2YTYmY{Z%Z'Z&Z$Y~Y{YwYbY.XxXvX{Y*Y<YSY|Zq]/^N_R`'`4`5_I^w`5`5X(PwP~QQQUQCQ-P}PxP|Q+Q)Q'Q8Q_QkQoQ`Q%PwPwPwPwQPQiQrR$R4RFRZRyS1Sk", 0, 0 }, RW = { "G6G1G.G,G+G-G1G<GNGjH3HcI;IsJKJ|KIKlL'L4L5L%KnKhKhKkKtL(LGLxMCL~HRG'GiJ-M/P<PlOqH4F[E/E>EUExF@F`FsF|F}FtFqFvFqFdFcFfFrG0G:GLG:G4G!FxFyG#G0G<GGGMGNGG", "N_NUNGN3MxMZM;LvLQL.KjKLK5K#JrJfJZJQJIJDJCJQJxK%J|JmJQJ+IUHuH+G2GSHyJPK|N7OAN|O^MTN)NhN^NPNFNBNCNDNDNBNCNLNRNONAN;N5N5NGNGN2NQNaN[NeNrO*O6O:O9O2O,Nv", "N(MvM^M?LzLVL6KyKkKkKxL5LWL~MFMiN*NANRN[N]NRNJNHNGNFNHNONcO+ONO*JkI[JjM6OUOmP&O_MCL^L*L,L2LMLsM5MGMNMLMGMRMaMWM6M*M%M0M`MgMUMuN+MvN#N9NaNyO%O%NzNqNS" }, LS = { "E_EpF(FAF]FzG9GUGoH(H;HJHUH[H_H_H^H[H[H]H_HfHyI,I6I@IKIWIaIdIgIoI|J3JGJPJOJJJ$I5H#FkEpE4DeDpEmF5F#EnEcE^EgEyF(F)F$EPDvDHCuCbCVC_CpC}D%CvCZCBC2C(C&C)", "MVMTMQMOMMMKMJMIMJMKMNMQMUM[MaMhMnMsMxM|N!N&N+N/N0N2N4N7N:N?NLNhO0OZP(PHP]PTP,OGNHMCLPK|K_KbKpK~L*L/L1L2L.L*L%K}K}KxKsKqKnKoKoKqKuKzL#L3LGL`LyM5MAMV", "O1O*O!NxNpNjNdN_NZNWNUNUNUNWNYN[N^N`NaNbNbNaNaNaNbNbNcNdNfNkNvO,OBOUOeOpOwOjOMO!N@MWM$LjLfLnM&M<MKMVM_MiMrMvMsMoMnMiMcMaM^McMWMSMRMUM]MsN4NSNoO&O,O/" }, LE = { "YPYJYBY:Y2Y*X~XuXkX`XTXHX<X/W~WnW]WIW8W(VxVcVJV=V7V0V*V#UyUpUbUPU8TwTbTcTzU>UhV6VRVQV2UZTyS`QwQ$PwPwPwPwPwPwPwPwPwQBQpR5RbS(SMSvT;T_U(UzVgWEWuXBXUXu", 0, 0 }, LW = { "PuPyQ%Q/Q6Q9Q:Q7Q1Q)P}PsPhP[PPPCP7P0P3P;PDPWPlPtPvPwPxPxPxPmP]PJP8P/P1P;PHPRPMP2OUNdMzMQMFN:N|OOP'PIP^PpPuPvPvPwPxPyPzP~P~Q+Q*Q-Q.Q/Q0Q4Q9Q:Q8Q5Q4Q1", "O_O`O`O`OaOaOaOaOaO`O`O`O_O_O^O^O^O^O^O^O^O_O_O_O_O_O_O_O_O_O_O_O_O`OaOaOaOaObOfOkOjOZOAO&O,O=OJOTOZO^O_O_O_O_O_O_O_O_O_O_O^O^O^O]O]O]O]O[OZO[O[O[O[", "P(P*P+P-P/P1P3P5P5P4P3P0P-P*P&P!O{OxOvOtOsOsOqOoOnOmOlOkOjOgOdO^OSOCO0NyNcNEN/N)N?NzOpPpQrR=R,QnQTQ4PrP=OlOTOLOKOLOKOJOGOEO>O8O3O.O)O$NvNmNgNdNdNeNk" }, RH = { "U&U$T~TwTbT$TaTxT`TGTQSwR~R(Q=RUR|S$RwRpRnRnRqRuRwRzR}S#S'S+RUR=SNT.T>UhVuW^X!XUYmZ0ZIZYZ`ZaZaZaZaZaZaZaZaZaZaZ]ZOZ9Zo[O]#]7]#[BZHYLX`WoW$V<U`U7U+U(", 0, "P/P/P.P,P+P(P*P'O|OrOfOXOMOGOGOEODOCOBOBOBOBOBOAOAOAOAOAOAOAOAOlPfQDQPQOQIQDQ_R+RHRURaRhRjRjRjRjRjRjRjRjRjRjRjRiRfRbRiRwS,S<S<RyR=Q]Q6PyPdPRPEP>P<P;" }, RK = { "IIILIbJ9K>M@MAMAMALXJpJ7JPKJM(KMK5K;KLKXK]K[KVKOKKKGKAK;K5K.KZK2IoJuMAMAMAMAMAM>KsKRK:K+K%K%K%K%K%K%K%K%K%K%K%K(K3KHJTI-GXF4E*DFD1DDD{EzF{GwHgIAIQIW", 0, 0 }, RA = { "PNPMP;OjNxMRKsKDKzMKO)P?Q%Q,PBOwOHO/O%N{NyNyN{N~O#O%O'O*O,O0OUPmPXN^K/HWGHGeI;IwJ>JFJLJOJPJPJPJPJPJPJPJPJPJPJPJPJNJJJVK:L:MKNdOwPyQ]QpQTQ7PvPZPFP@P>", 0, "OAOAOAOAOAO?O@OCOFOLOUO_OhOnOoOoOoOoOpOqOqOqOqOqOqOqOqOqOqOqOrOLNgNCN>N^N{O5O;OFOrP#P/P7P:P;P;P;P;P;P;P;P;P;P;P9P2P(PAP`P{Q,P~PXP+OhOXOJOAO<O:O9O9O9" }, LH = { "PfPdPsPJO`NkMzMYN.OSPWQ?QhRTRYR2Q@P%PTP;P9P9P<P?P@PCPEPHPKPOPLP)O#LLK_K?JiJ1I^I:I)I'I%I#I'IgJtO4QzS+S+S+S+S+S+S*S'S!RyRqRiR_RSRGR:R+R+R+R$QgQ2PrPiPf", 0, "NrNsNlNjNlNpNtNwNzNzN{N~O$O$O)O1O<OEOIOKOKOKOKOKOKOKOKOKOKOKOJOKOOOYObOaOSO;NzN^NMNEN>N:N6N1N)M9L-K^K^K^K^K^K^KaKjKxL-LBLXLoM)M>MQMdMfM~NBN^NnNqNrNr" }, LK = { "I^IaHzI*ImJ|LFM@M=KzK@K8K[JqJ_JlKHLnK%KIKMKLKGKAK=K9K4K.K'J}JJI_IDL2MAMAMAMAMAMAMAMAMAMAMAMAM(G'DZC{C{C{C{C{C{C~D'D/D;DJD[DqE+EEEcF%ExF*F^GXHsIIIWI^", 0, 0 }, LA = { "TWTVTtU'U(TnT>ShSFSBRvR6QEQ.Q/QFQ_Q[QtQfQdQeQgQjQlQnQqQtQwQ{R2RMRVQyQWR%RpSfTTU1ULUSUXU]UzVnWzY^XxX+X+X+X+X+X+X,X,X,X+X(X!WwWkW]WKW9W.VgV4UXT}TbTZTW", 0, "PJPIPOPQPPPKPDP?P>P?P<P8P3P/P*P$OzOqOmOlOkOlOlOlOlOlOlOlOlOlOlOlOhO]OUOXOhP!P:PLPTPYP]P_PbPqQ.RSS]SnSnSnSnSnSnSkScSVSES1RyRbRKR5Q~QkQeQGQ#PbPPPKPJPJ" }, RT = { "N+N<NUNxODOsPIQ%Q`R>RzSWT3TgU8UaV'VCVXVeVfVGU]UIUPUgV2VlWYXYYm[+[k]'];]{_(aeblcae[a{^r^$]f]7[^[*Z]Z:Y{Z&Y_Y0Y,YEYKYIY8XPXKXcXXXWY:YMO7O'NlNPN=N9N?NX", 0, 0 }, LT = { "SNSMSLSKSJSISFSCS?S;S6S1S+S&R~RyRuRqRmRhRdRYRLRFRDRCRBRARAR?RDRWRwSGS}TLTlT{TlTGSmS5RfRCQ}PsP@P%OJNzNYN8N2NFNVNdNqN[NJNHNCNWNDNFNPN`NvOTP>Q'QgR@RVRz", 0, 0 } },
			roll = 0, drop = "RwRuRnRdRURDR1QyQbQJQ2PwP`PHP3O}OlO^OSOLOJOJOMOPOROUOXO[O_OcOhOmOrOxP$Q%S#UMWuYnZgZ}[2[?[E[F[F[F[F[F[F[F[F[F[F[B[7[%ZiZKZ(Y_Y4XdX5WbW0V+U,T8STS)R{Rw", ahead = "O_O_OYOMO9N}N^N;MtMNM)LbL?K}KdKOKBK>K>K>K>K>K>K>K>K>K>K>K>K>KLKnL@LzM[N=NvOGOgOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOrOrOpOoOnOlOkOiOgOfOcO`O_O_O_O_O_", side = "O_O_OaOeOlOuP!P.P;PHPUPcPoPyQ%Q,Q0Q2Q2Q2Q2Q2Q2Q2Q2Q2Q2Q2Q2Q2Q.Q#PrP`PLP9P(OvOmOiOiOiOiOiOiOiOiOiOiOiOiOiOiOiOiOiOiOiOhOhOgOfOfOeOdOcObOaO`O_O_O_O_O_", yaw = 0, } },
}
]=] })
table.insert(NEW, { path = "ReplicatedStorage.WeaponStyles.Greatsword", source = [=[
-- Elysium: the Greatsword's own way to fight (light chain, heavy, critical), cut out of the approved films.
-- Made by tools/animlab/styles_bake.py: do not edit. Movesets lays it over the moveset of the same name.
return {
	guard = { R = { 0, -6, 0 }, W = { -13, -39.4, -0 }, N = { 9.7, 41.8, 0 }, RS = { 94.9, 39.8, -11.9 }, RT = { 6.2, 0, 0 }, RE = { 21.7, -0, -0 }, RW = { 8.5, -18.2, 9.4 }, LS = { -0, -59.8, -69.9 }, LT = { -5.7, -0, -0 }, LE = { 80.2, -0, -0 }, LW = { -17.2, 40.3, -1.4 }, RH = { 7.9, -0, 11.9 }, RK = { -31.5, 0, -0 }, RA = { 23.5, 0, -11.8 }, LH = { 27.5, -0, -10.2 }, LK = { -33.5, 0, 0 }, LA = { 5.6, 0, 9 } },
	light = {
		{ id = "GreatswordSweep", type = "slash", f = { 38, 5, 18 }, pause = 20, zone = "mid", lunge = 2.3, gap = 3, fastest = 1.25,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,22,26,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,52,53,54,55,56,57,58,60,61},
			pose = { R = { "O_O_O`OaOcOdOfOhOjOlOmOoOoOpOpOpOpOpOpOpOpOpOpOpOpOpOoOkOdO]OUONOJOJOIOIOIOIOIOJOJOJOJOJOLONOQOTOWOZO]O_O_", "O!N|NtNgNWNDN0MyMeMRMBM5M,M(M+M3M9M=M?M?M?M?M?M<M7M0M7MXN/NmOPP/P^PyQ5QKQ]QgQgQaQ[QUQPQKQCQ?Q<Q9Q6Q4Q3Q2Q2", "O_O_O_O_O_O_O^O^O]O]O[OZOZOYOYOXOXOXOXOXOXOXOXOXOXOXOYO[O^O_OaObObObObObOaOaOaOaOaO`O`O`O`O_O_O_O_O_O_O_O_" }, W = { "N8N5N3N2N2N/N*M~MqMaMPM?M#L|LtM#M-M6M=MSMbMhMkMnMoMrMuN$N-N4N0MuMYM&LULYLRLWLNLWLgLsLzM$M1M6M=MDMKMTM^MpMx", "KDK=K*JlJHI|IMHyHKH$G^G<FzFnFfFjFoFsFwG(G8GBGHGNGUG]GdGiH/HfIUJWL1MnObP1PVPtQ!QDQYQbQgQlQpQpQoQnQlQjQgQcQa", "O_O`OdOiOpOxP$P-P7P?PHPPPUPZP]P]P]P]P]P]P]P]P]P]P]P]P]P[PWPQPIP=P-OuO`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "PdPgPhPgPfPgPiPoPwQ$Q/Q:QNQQQWQMQEQ?Q:Q*P|PwPuPsPrPpPoPjPiPiPrQ+QCQjR/R,R1R-R4R.R!QvQqQkQ`QYQSQKQCQ;Q3Q#Pz", "T4T?T[U)UaVDW/W|XBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBWxVJToRqQ!N|N9M_M4M%LcLNLGLBL>L:L:L:L;L=L>L@LDLF", "O_O^O[OXOTOOOJODO?O9O4O0O,O*O(O(O(O(O(O(O(O(O(O(O(O(O(O(O+O/O4O:ODOQO^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "Y|Z4ZEZCZ5Z2Z5Z%YgYfZ8[!ZeZpZjZhZgZeZdZ[ZTZNZLZIZKZLZZZ(YcYBTqT5SVU6V:UqVDVtX<Y)Yp[0[S[][l[r[x[t[g[^[X[F[6", "S}T'T*T)T$S~T!S~SvSmSgS]SWSLSLSJSISGSFSBS@S?S@S@SBSHSESFS+RpQJPqPAOkOrP9P/P%PoQ@R%RuS<SKSYS`SeSjSkSnSrSzS}", "NCN?N?NDNKNPNQNTN_NjNqN|O%O0O0O1O3O4O5O8O9O9O8O7O5O.O1O/OIObQ)PKOkQ<Q4PtQ/QFPaP9O^NrNUNMNLNLNLNMNPNRNSNTNT" }, RE = { "R#R!R!R6RHR=R:RORcRWQuPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwVKVXVgVIVWV=VRVhTiT(S2QFPwPwPwPwPwQ#Q4Q@QGQ[Qm", 0, 0 }, RW = { "PWP?P(OmO_O[O?NlN6MFL_LDL#KZKSKMKJKHKFKAK>K<K;K<KAKNK]L=M+NQFRD&C<GhFCK7ILH/IpIzJ?JrK,K2KKKZKmK~L3LCLRLfLj", "MaN'N/MnM3LSL0K]JiJ0JCK4JnK5K0K2K2K1K0K(JwJjJbJYJTJPJlJ3I~IyDnCfBSB|FbF~G/GDI7JYK~MeNKNmOAO]OzP.P5PAPQPbP_", "PaPGP<PAPOPaPZPGP-ORN|NsNUNCN<N8N7N5N3N.N(N#M}M|N!N+N<NaO=PHH_F-E=J3HNMCK[J@LHLwMfNiO0O?OTO^OgOjOjOkOlOlOk" }, LS = { "O_OIO/NxNoNkNiN]NJN=N0M~MqMhMYMPMIMAM9LoL9KwKgKUKFK<J~JuJLIaJ4J@NMOcObOeOgOjOaOSOgOdOYOOOAOAOAOAOAOAOAO@O@", "I0IEITIRIEI=I;III]IeIeIbI]I?ITIKI>I3I(H`H?H/H'H!G~H$GxGqGNGHF+EEC2BfAbAGAB@w@I@3?~@J@M@K@Q@V@_@g@p@yA&A:AD", "H'GuGQG-FxFsFkF_FEF!EeEZEtElE_EsF,F>FNG%GGGWG`GeGfGoGHH[I*IWIZIwI6GrGcGSGGG'FIFhF6FLFPFJF>F9F4F/F*F%E}EuEs" }, LE = { "XDXhY(Y0Y/Y+Y)Y3YEYXYbYeYhY^YZY]Y[YYYWYQYPYSYVY]YcYqYJYzYSY=WCW0PwPwPwQ*Q:PwPwPwQHPwPwPwPwPwPwPwPwPwPwPwPw", 0, 0 }, LW = { "MkMeMMLxKvJcIFH3FrECD2CHC:BkBpBuC!C-C6CTCdCgChCgCgCkCcDDE1FQGuHlL^KFKlKpKuLMLQM`MRNoOCOaO~P+P2P7P;P=P?P>P=", "T%T3T^U0UGUFU8U-U&TlTNT<T7T*S}S|SyStSoSWSJSGSFSCS7S$RvR~S;ScS:RuN#M;P$P0P<PTQZR3QFQ[QFQ,PYPAP*OpOXOBO.NnNe", "OPOTOeP/P}Q~S+T6UXW?XrY|Z4ZyZsZmZ^ZNZ@YnYUYOYNYPYQYHYYX<W!U?SNRIOHNnOiOlOoOmO}OZO`O9O/O/O;OCOLOVObOlOvP&P*" }, RH = { "PQP_Q!R&ReS;SnTDT{UQUhUqUwUwUyUhUNU>U;UFUNUQUMTqSIQ$LgK)IyIqI{J)J0J0J/J-J-J,J-J-J.J/J#IyIzJ4K2L+LpMEM.M-M-", 0, "PzPwPoPyQ;QqR^SUTLU8UIUIUIUIUIU;TuT]TVThTtTxT}U7U8ThSnSZS0RFQ`Q)PaPOP@P4P-P,P4PAPMPYPfPoP|Q#PzPqPhPhPlPoPo" }, RK = { "L7K|K@IAH0G@FlFPFIFOFYF_FUF9E^E;E#DrDkD_DVDSDVD}F&H+L`MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAM?LsMAMAMA", 0, 0 }, RA = { "R5R?RYS8SSSXSARjQ}Q2PuPuQ)QRR-RbS?SeSqSmSiShSgSdS|U(U}U:T=T#SrSfS^S]S]S^S^S^S^S^S^S^S`SaSZScTCTiTqTlTQTCTC", 0, "NDNGNQNMN8MrMFL~LkLnLyM%M+M+M.M&M#M$M%M$M$M$L|LJKQJtL'LpMYN'NKNkO%O1O:OCOHOIOEO=O5O.O)O$NyNrNgNbNbN^NZNWNW" }, LH = { "R^RcRqS$S0S6S2R}RWQvPrOMO-NrNbNZNUNRNQNNNKNKNFMwLkLkNEQ|U-V&V%UmUqUuUxUzUyUwUsUnUjUfUbU_UTUMUEU>U7U1U-U)U)", 0, "NTNNN<M}MUM'LOKxKIK$JjJZJ=J#ItItItItItItItItItItItItItItItKTM7M|NSNyO@ObP#P<PMPZPhPuQ$Q0QDQMQTQZQ`QcQfQhQh" }, LK = { "L#KsKRK)J_J?J.J0JIK!K~MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMA", 0, 0 }, LA = { "P:PAPQPfPzQ+Q2Q1Q.Q1QIQyR)R.R(QqQ`QUQSQ_QfQhQqRiSwSpQtLiI~J5K&KnKmKfKcK`K_KbKiKsKzL$L(L+L)L#KwKmKaKUKJK@K@", 0, "P]PbPpQ*QHQnR<RmSDSzTMTlU-UEUOUNUMULULUKUKUKUJU=ToToUHTvR|Q`PvPYP=P(OrO`OOOBO8O0O(N}NuNnN`NXNRNLNHNDNAN?N?" }, RT = { "P@O{O`OYOaOcOGO6OGOKNtMmN.MhMfMdMcMcMbMdMnMzN&N-N1N3MiN5N,MuRtRnRvVeUMU:UXUvT4SGRSQMQ8Q=Q3Q'PsPmPnPiP^PRPU", 0, 0 }, LT = { "O%O-O.O/O9OHOZOfOlOuO~P)P4PBPLP]PoQ%Q7R%RoS6SIS_SyT;TSTZTTTGTITPW%X<W}X0XAXZX4X%XoX[XrY(Y=Y>Y?Y@YCYHYMYXY_", 0, 0 } },
			roll = "QiQrQzR$R,R3R:R@RFRLRQRVRZR_RbRdRfRgRgRgRgRgRgRgRgRgRgRgRgRgRgRgReS+R2SwUZUZUZUYUVUPUHU>U&TuTfTUTET4T!S]SK", drop = "P{Q&Q;Q]R+R^S8SsTQU/UfV9VcW$W7W=WBWGWLW[WgWjWkWlWmWmWaWBVuVDUrUIU0U*U*U*U*U*U*U*U*U*U*U*TvTdTNT6S{SfSSSBSB", ahead = "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_OaOwPDP|QaRHS.SjT;TXT_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_", side = "O_ObOiOuP(P;PPPhQ#Q<QUQnR(R=RPRaRmRtRwRwRwRwRwRrRhRZRJR9R'QrQbQSQHQ>Q3Q(P{PpPfPZPPPFP=P4P#OyOsOmOhOdOaO_O_", yaw = 0, } },
		{ id = "GreatswordReturn", type = "slash", f = { 41, 6, 12 }, pause = 30, zone = "high", lunge = 0, gap = 3, fastest = 1.833,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,17,18,19,20,22,26,30,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59},
			pose = { R = { "O_O`ObOdOhOkOnOqOrOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOqOmOfO_OWOPOLOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJOJ", "Q2Q5Q<QGQSQaQmQwQ~R!R!R!R!R!R!R!R!R!R!R!R!R!R!R!Q}Q{QrQ_QBP~PXP1OiOFN|NKMwMJM,L~M$M&M(M*M,M.M/M0M0M0", "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O^O^O^O^O^O^O^O^O_O_O_O_O_O_O_O_O_O_O_" }, W = { "MxN%N1N=NIN^O:N`NZNvO)O4O@OIONOIONOSOXOdOkOjOhOgOdO_OQOUO[O^O^OBNbO<M|M^M?M.M*M+M+M+M,M+M$L|LyLxLzL}", "QaQnR7RnSRT9TrUGUfV!V+VAVTVfVsW2W:WAWGWPWVWTWTWTWUWWWWW^WMW+VGU<SbR&OiNqM}M6LCKYJ}JMJ2J?J=J:J8J5J3J0", "O_OZOPO@O.NyNgNXNONLNLNLNLNLNLNLNLNLNLNLNLNLNLNLNLNLNLNMNRNZNdNsO)ODO^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "PzPrPhP]PQP>OoP9P;P'OxOoOgO`O[O`O]OWOSOKOFOGOHOIOKOOOZO[O[O`OfP!PSP*Q)Q@QWQdQgQgQfQfQfQfQkQoQrQrQqQn", "LFL7KkK-JBITHqH9GtG[GRG>G,F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{GEHDIjKZMLOzQ<RXSgTrUbV9VfV~VrVuVwVyV{V}W#", "O_OaOhOqO|P*P4P=PBPDPDPDPDPDPDPDPDPCPDPCPDPDPDPDPDPDPDPDPAP<P6P-P!OoO`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "[6ZOYlYWYPYxZ`ZlZPZ9Y|Y|YzYxYuYkYwYyY|Z$Z%YzYwYuYsY1Y?X~Y_Y@Y.X}Y:W8YTY4YVYVY6Y@YEYDZ4Z!Y|Z&Z(Z)Z'Z.", "S}SoSYSVSWSaSiSqSsSnSjShSeSbS_SYSMSMSKSGSESJSMSNSPSGSRSIS^ShSMSvT%SNS{T/TCTLTJTMTHTFTAT+T.T-T,T+T*T$", "NTNfN}O&O(N~NxNqNqNwN|O!O&O+O.O5OBOCOFOLOQOROROSOSO_OUObONOGOdO>O5OkO?O0NzNrNuNsNyN|O$O;O8O:O;O=O>OD" }, RE = { "QmR^SMSOS3RBQAPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQdQRQtPwPwPwPwPwQhPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPw", 0, 0 }, RW = { "LjL`LEK|KTK.JoJiJtK2KRKWKYKYKYKQJtJxJwJpJkJoJpJpJoIeJ*IUK!K&IgJxJoKaM1MkMiMxN*N,N>NtM{MxN,M`M<M!LiLG", "P_OuO1NjN@NFNUMbLoLTL>K~KbKFK.JIJ1J5J9J@J@J.I~IvIkHwHzHfIiIfIqJQJoJ=JvJMJxJ*I3I#HpHAIAI7I&I0I<IHIUIm", "OkObOUOHO5O1O1NhNINMNXNRNMNFN@N+MTMWMXMTMPMOMLMJMFL2LSK|MTMVLKM`MbN5OEOoOlOyP,P.P?PtO~O|P.OhOIO3N~Ne" }, LS = { "O@OAOAOAOBOCO5N4MdM^MJM.M$L~L{LmN!MvMyN5NTNoN}O(O.O1NoO1OSOeO1NWO+O[PFPJPMOpQ+P|Q%Q3Q)PUP*OfO_OLO:OJ", "ADADA<AJAwB]CeDUE)E4ECEJETEdEzG/FKFpG$G,GVGqGxGuGqGpHDH&GmGqHUI8I1I2HeJ9KlN-O-P!P6NvL.J9IRI1HjHKH9GZ", "EsE{F4FUG%GfHrJ#J[K+KnKIK1J~JpJUIdIQIBI+HpHjHkHkHiHkHuI%I9IJImIrIUI;HZG~F^D@FRG=H#HVH;H$H3HLH]HlI#Hy" }, LE = { "PwPwPwPwPwQ=RpU3VuW{Y@Y>Y?YBYDYBWCWAW=W6W.W$V{VxVsVvWiWGVxVfWuY'Y1Y;Y>YL[#^&_S_z_u^n[{ZIYkYZY^Y`YeY&", 0, 0 }, LW = { "P=PCPUPbP?O]N7KnIRHOG{GLG&FdFJE{E|EmE`ELE@ELEWE^EgEnE[E}FQG'G:GJFzFYFyI%J/O[I`HRG>F3EOE9E3E)DxDlDaDa", "NeNjO(OgPtR3SkU)UBU.U!U2U4U0U+U#T9T3T(SnSZSbSiSoSyT-TYT]T]TaV:WrWNW)U8VDV{X6T<S`RzR2QcQbQtQ~R'R,R-Qq", "P*P)O{OZO.NyONQ5S)SwTFT~UKUmV+V^V?VQV^VmVwVhVZVUVNVLVwVMUnU5UKUbV'V;UXSlRpM[RNS0SpTMT{UFUmV1VWVwW3Vz" }, RH = { "M-M.M/M0M0M.LrMOMzN1N-MtMYM[M]M`MaMaMbMcMeMgMgM_MJN6PNSOV9V~UxUeUeUkUuV!V*V.V.V+V'V#U}UzUxUvUtUsUsUs", 0, "PoPzQ9QeR=RxSJSZSGRiQhPnPJPJPJPKPKPKPKPLPLPLPLPGPZQvT5UIUIT]RsQsQEPyPKOsO=NiNBN+M{MoMcMXMOMHMBM?M=M=" }, RK = { "MAMAMAMAMAMAM>KkJPI[I=IYJ=J9J5J+J)J&J$I}IvIsIrIzIkHWG?F{GzJ)L[M*M7MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMA", 0, 0 }, RA = { "TCTFTNTRTPTCTlUIV&V[W%W+VtVwVyW#W%W&W(W+W/W2W3W2WAWQUyR&NyLmK{L-L*KuKcKJK1JyJlJkJpJtJwJyJzJzJ{JzJ{J{", 0, "NWNMN2MfM3LZL4KqKzLTMRNKNoNoNnNnNmNmNmNmNlNlNlNrN`MCK+K;M4MwM|NGN`NwO4OPOlP'P:PFPNPVP^PdPjPnPrPtPuPu" }, LH = { "U)U2VwWWWbWRW;W(W@WJWNWPWSWUWWW^W`WbWcWfWjWlWmWkWeWYWEV~VGUYT^S`RpR4QMPTORNLMCM9M`N5NfO2OQOfOoOkOiOi", 0, "QhQYQ:PANtMSL{MNNGO*OAOAOAOAO@O@O@O@O@O@O?O?O?O5NrN<MRLdL$KZKPKVKcKlKvL,LDLZLkLgLdLhLtM)MAMXMkMsMqMq" }, LK = { "MAM.I^G_FaFPFbFmFJFBF@F=F:F7F4F,F*F(F'F#E{ExExErEdESEKESEpFBG!GeHCHsIFJ(JvKzM;M-LDKPJbJ$IUI=I8IHIJIJ", 0, 0 }, LA = { "K@L/MiO(O|P@POPnP}P}P{P|P|P}P}Q!Q!Q#Q#Q$Q$Q%Q%Q,Q@QYQsR)R6RDR^S#SES^S~TJTlTyTjTxU1UHU]UmUyV#V$U|U{U{", 0, "N?NJO$OKOoP5PJP@OzOfO`O`O_O_O_O_O_O_O_O_O_O_O^OaOiOxP4P^Q6QsRNRvS-S5S9S/RtRTR5R6R@RDR=R-QtQ]QJQBQDQD" }, RT = { "PUQ8QuR$QxPhO6O3OFO,N|O%O*O1O9OaOyOiOYOBO2OCOUOaOuQ,Q4QbPVPrQpQNQdPbO&OhOHP<Q(PpPYPcO<O:OCO:O1O&NxN^", 0, 0 }, LT = { "Y_YaYZYMY(XIWEVrV6UaU&TUT6S{SjSTSqS_SMS.RXR(QqQfQXQLQ7Q4Q9Q=PCOFNuNJN#L6K(JCIBIVJ+KaN-OmPGPgPuQ3QUR%", 0, 0 } },
			roll = "SKS:S*RxRjR^RQRHR@R:R6R5R5R5R5R5R5R5R5R5R5R5R5R5R5R5R5R5R5R5R5R5SzUISlRpRWRxRxRxRvRoReRWRFR3QzQcQIQ0", drop = "SBSKSdT)TRT~UJUnV)V3V7V;V>VBVEVNVPVSVUVYV`VcVdVeVeVeV_VOV:U~UdUJU7U+U&U!T{TxTuTtTsTsTsTsTsTsTsTsTsTs", ahead = "O_OZOOO@O-NuN`NLN=N2N.N.N.N.N.N.N.N.N.N.N.N.N.N1N;NJN]NrO*O=OMOYO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", side = "O_OXOGO.NnNLN+MkMQM@M:M:M:M:M:M:M:M:M:M:M:M:M:M<MAMIMSM`MlMzN)N5N?NHNRN]NgNqN{O(O2O;OCOKOQOWO[O^O_O_", yaw = 0, } },
		{ id = "GreatswordFall", type = "slash", f = { 20, 7, 50 }, pause = 7, zone = "mid", lunge = -0, gap = 3, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,32,33,34,38,42,46,50,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71,72,74,76,77},
			pose = { R = { "OJOLOPOWObOlOwP&P1P;PEPLPPPRPRPRPLP:O~OaOCO+NxNtNqNoNmNlNkNkNkNkNkNkNkNkNkNkNkNkNmNnNqNtNwN{O#O'O,O1O6O;O@OEOIONOQOUOXO]O_O_", "M0M4M?MOMeM}N:NTNoO*O?OOOZO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O^O[OZOWOUORONOKOGODO@O<O9O5O2O.O+O)O&O#O!O!", 0 }, W = { "L}M)M:MTMvN?NkO4O]O{P5PIPXPcPjPsP{P~PuPiPbPKO[N.LML2L%KgKPKLKIKIKKKMKQKRKPKOKPKRKUKYK_KfKmKuK~L*L4L>LGLTL^LhLrL}M*M4M<MIMPMR", "J0J9JMJoK>KsLSMMN6NnOCOmP-P=PGPRP[PaPdPnPAOoOtO<NhN^NUN]NQNUNWNWNUNTNONKNHNGNGNFNDN@N<N6N0N)M~MvMnMfM[MXMOMNMFM>M7M0M+L~L{L|", 0 }, N = { "QnQfQUQ<PzPUP,OdO<N{NcNNN?N6N1N*N(N3NMNmO+OMP6QDR^RtS!S7SHSLSNSMSLSKSHSGSISISHSGSDS?S9S2S*R~RtRjR_RSRHR:R0R&QwQlQaQVQNQAQ:Q9", "W#VtVWV*UJTaSmRaQgPzP8O_O:O(N|NrNjNdNbNXO$OOOJO~PNPXP`PYPcP`P^P^P`PaPfPiPlPmPmPnPqPuP{Q%Q.Q7QAQKQVQbQoQuR#R(R2R=RFRNRVRbRfRf", 0 }, RS = { "Z.Y|YxYxY}YvYrYJZP[7[H[X[b[a[Y[T[V[l]/[fZ~Zv[?ZL[!ZtZHYNYvYqYmYfYdYcYaYdYkYzZ)Z/Z5Z;ZAZGZMZRZXZ]Z`Z`Z_Z<Z?Z$Y|Z#Z)Z1Z9ZJZ^Zf", "T$T%T3T;TCTGTKT=T4T1T+T&T!S~S|SxSuSxT&T0T$T)T0T+TLTLTNTSTHTFTDTCTDTDTBT?T;T6T2T0T.T-T+T*T)T(T'T&T'T'T7SrT!SySwSwSvSvSuSsSoSm", "ODODO7O/O(O%N~O0O9O=OCOHOLOMOOOTOWOSOHOAOMOHOAOFO&O&O$N{O(O*O+O+O)O(O'O%O$O$O$O$O$O#O#O!N~N}N{NyNvNsNaO#NoNrNqNmNjNfNcN[NUNS" }, RE = { "PwPwPwPwPwP}Q'R+Q?PwPwPwPwPwPwPwPwPwPwRiS>SWRVQrPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPw", 0, 0 }, RW = { "LGLIM-N&O%ONOrNuMoM=M>L}L^LRLTLSLPLFL<JzKAK(JaJ`J-JHK2L7K|L/LDL|M8MIMNMLM>LxLYLIL9L+KzKpKjKjKuL0LYM;N=O2P(PyQCQSQ^QdQhQkQgQd", "ImIlIiIrJFKAL<M2NsO~PJPhPpPrPqPmPcPSPFQBP^Q<PHNDMJL~LbJcK,JhJFIlIYIQIXI_IgIsI|J$J*J0J7J>JFJPJ^JoK)KHL/L7MRN5NpO:ONOXO_OdOfOh", "NeNgO=P&PjPsPtP2ObO`ObOhOoOqOqOpOoOnOmPFP$P@P%O#NAN9NQNcNWN^NiO2OFOTOXOWOLO/NuNiN]NQNHNAN>N@NJN`O#OMP&PQPSPQP6OzOlOcO_OZOXOW" }, LS = { "OJO0N;M_M,LxMWN~P%O}OzOyOvOpOjOfObOROBO<O3O9OBNbK2K-KdK*JnJyK(K>KFKPKzL<LULlLvL{M!M&M)M-M1M6M;MBMNMZM{NUOFP&OzOwOvOuOtOsOrOq", "GZGLGuGwGpGNFWE5C5B$A[ANAHAMAQAMAGAAA=@s@|A!AMA6CnD/DADLDuE+E<E[ElEwF7FMF_FhFiFiFkFmFoFqFsFtFsFoFgFdFEE_DyCCBKB8B0B*B$AvAjAd", "HyISI+HiHqI7InIvHbGjG@G1G0G6G:G7G(F^F$E8E^E]F:G[KaKeK{L!K?K)JoJEJ7J.J(IzIjITIGIAI=I;I:I;I<I>IAIEIKIWIpJ0J!HRG>FgFPF8E~ESE/D}" }, LE = { "Y&YYY}YyYcY,WcUHS)QWQ$PwPwPwPwPwPwPwPwPwPwPwPwPwX|YTY*Y4Y#Y%Y$X}Y#Y&Y0Y4Y4Y1Y/Y/Y2Y7Y>YFYNYUYYYZYTYYY.WfUlS6QAPwPwPwPwPwPwPw", 0, 0 }, LW = { "DaDTDaE3FVH[K-M2NRODOpP,P*O{OlOUO9NsNSN,O!ODO`O;HQGWHoI.G6FkFQF9F3F3F>FBF:E|EeEWEJE=E2E)E%E'E3ENF+FnH4JHLRN<OGOjOrOjO[O4NcNL", "QqR$R7RQS=SgS?R%PjP1P/PBP]P]PJP3OuOVO8N(N[N*OvRhWtWUV`W/VPUwU>T;SySiSnSqSqSoSlSkSiShSfSdSaS]SWSPSDS*RfR&PhNvM1L4KcK7JlJ(IVIE", "VzWHW:VLU0SEQFP,O_OTOMOBO8O9OCONOXOaOeOlOuP-OVNnTYUPT(SsU`U|V*U|UsUkU_U[UgV,VKV]VoW$W4W@WFWAW,V]U`TQRwQ)O|OtPIPrQ'Q.Q.PzPYPH" }, RH = { "UsUpUgUZUJU:U+T}TxU7UfU=T~TsTJTITaU)UOUtV4VNVcVkVqVuVzV}W#W%W%W%W%W%W%W%W%W%W%W&VtWgX6XCX5WiW&V0U0T2S=RWR*QtQaQMQ:Q)PvP[PQPQ", 0, "M=MAMJMYMkM}N3NDNRN^NgNtN{N~OaPFPyQ7Q5PwPFP@PAPAPAPBPBPBPBPCPCPCPCPCPCPCPCPCPCPDPGPOP]PmQ#Q6QEQLQLQGQ?Q7Q/Q+Q(Q&Q#P~P}P{PzPz" }, RK = { "MAMAMAMAMAMAMAMAMALjKjL5LSL`MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAK:I^HDGGFiFMFPFoGFH*HpITIuJ8JXJyK:KVL%L7L7", 0, 0 }, RA = { "J{JzJxJsJjJZJBIzIEHtH]HUHOHLIAIjIII(HzI(IAIpJ/J=JEJLJRJWJZJ]J^J^J^J^J^J^J^J^J^JmK=LMMRNWO^PaQ]RLS,STSiSjSYSGS6S%RrRbRSR=R5R5", 0, "PuPtPrPnPiPcPYPPPFP:P,P(P%P$O^O4NuNjNmN}O:O=O=O=O=O=O=O=O>O>O>O>O>O>O>O>O>O>O>O=O:O?OAO?O7O(NpNXNEN8N3N4N7N9N;N=N?NANBNDNDND" }, LH = { "OiOgOaOUOCO(N[NDNhO@P1PRPGPBPBPBPSP_OhOGPhQaR:RRRbRpR|S)S0S5S6S6S6S6S6S6S6S6S6S4S/S&RxRiRXRER0RCR^R}SBSbS{T-T2T+StSUS+RjR^R^", 0, "MqMqMpMoMoMnMoMjM[MGM%LmLpLqLqLqLlLoM8MDM/LvLbLVLMLEL>L7L2L.L-L-L-L-L-L-L-L-L-L.L1L6L<LDLLLUL`LVLUL[LhL{M6MQMmN(N;NHNPNSNTNT" }, LK = { "IJIRIjJ3JhKRLVM2LTKWJ*IUIrI}I}I}IiIvL*M>KGJ2IGI$HiHSHAH2H'G}G{G{G{G{G{G{G{G{G{G}H&H/H<HLH`HwI3HiHKH1G{GtG{H4HZI0InJVKCKoL#L#", 0, 0 }, LA = { "U{UtU_U=ToT:SURrREQwQ@PnPZPSPSPSP[Q$QeR5S%SRSmSyT#T)T.T2T5T7T7T7T7T7T7T7T7T7T7T7T7T6T5T3T0T,T&T!SrS`SGS,RiREQ|QUQ0PlPQPAP:P:", 0, "QDQEQHQKQOQQQRQXQhQ{R9RGRDRCRCRCRGRDR'QyR/R@RMRURZR`ReRiRlRnRoRoRoRoRoRoRoRoRoRnRmRjRfRaR[RURORSRMR@R-QqQVQ=Q'PsPfP_P]P]P]P]" }, RT = { "N^N]N^NhNpO-OKOzO2NSNPNINDN;N0N)N-NCNlN:OKO2OlP=OEOEO>PtP%P#P!O}O~P!P$P&P$OyOrOnOjOfOaO]OWOROMOHODODO2OiODOPOMOIOIOJOKONOOOO", 0, 0 }, LT = { "R%RBRWRmR~S9SmTnV3WMWfWZWYWmX,XMXpY7YTZ^Z*Z_YiXzV4UwUjT~U?U@UBUBU>U7ThTDT,S}S{S{S|S}T!T%T)T-T2T8T>TGTLTITcV(W}XrY9YZYyZLZnZx", 0, 0 } },
			roll = "Q0PsPWP=P#OhOPO:O'NsNfNZNTNRNRNRNRNRNRNRNRMKKdJKH[FsE.EaEbEaEbEbEaEaEbEbEbEaEaEaEbEaEaEbEaEaEaEaEbEbEbEaEaEaEaEbEbEbEaEbEaEb", drop = "TsTkTRT.S^S)RMQpQ7P`P2OkOROJOJOJOYP+PoQbRVSCS|T=TRTfTxU)U4U;U>U>U>U>U>U>U>U>U>U<U6U-T}TnT]THT2SxSaSGS.RrRXRAR*QqQ]QKQ<Q&P{P{", ahead = 0, side = 0, yaw = 0, } },
	},
	heavy = { id = "GreatswordHeavyPendulum", type = "slash", f = { 38, 8, 38 }, pause = 20, zone = "mid", lunge = 2.41, gap = 3, fastest = 1.356,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,21,25,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,82,84},
			pose = { R = { "O_O_O`OaOcOeOgOiOkOnOpOsOuOwOyOzO{O|O|O|O|O|O|O|O|O{OwOrOkOcOZOROKOEOAO>O<O9O8O6O6O6O6O6O6O6O6O6O6O6O7O:O?ODOJOPOUOZO^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", "O!N~N|NyNvNsNpNlNhNcN^NXNRNLNEN?N:N7N6N6N6N6N6N6N5N8NBNQNfN}O9OROmP'P;PLP`PsQ&Q1Q4Q2Q1Q0Q0Q0Q0Q0Q0Q0Q.Q(P}PrPfPXPKP>P3P*P!OwOnOfO^OTOLODO=O7O1O,O(O#O!", "O_O_O`ObOdOfOiOlOoOrOuOxO{O}P#P%P&P'P'P'P'P'P'P'P'P'P$O}OyOtOnOiOeObO`O`O`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "OIONOTO]OfOoOzP)P6PDPRPbPqQ#Q4QFQWQcQhQtR,R<R?RBRFRJRNRMRFQZQLPUOtO_OMO/NyNqNlNgNcNaN`NaNbNbN_NYNTNNNINFNFNFNFNONCN@N<N6N/N+N(N&N%N%N%N'N)N+N.N/N2N5N7", "M$M$M#L|LxLqLjLbLXLNLEL;L1L(K|KsKlKhKgKfK`KWKUKTKSKRKWKtLJL~MQN1O.O_POQBQqQ~R8RLR]RjRpRqRnRjRdR^RVRPRGR:R&QnQZQOQ+PqPVP@P*OoOVO=O$NiNQN;N&MpM^MLM>M)L|", "O_O`OdOiOqOyP&P1P<PHPTP`PkPuP}Q(Q-Q1Q2Q2Q2Q2Q2Q2Q2Q2Q0Q'PuPaPJP4O}OlObO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "OoOkOeO_OVOMODO9O.O!NrNeNWNJN<N-M}MtMpMgMVMJMHMEMBMAM@MFMPN/N@O)O]OrP%P=PMPUPZP_PcPePePdPcPdPfPiPmPrPuPuPqPmPiP^PbPbPcPfPkPnPpPrPsPsPsPqPpPnPlPkPiPfPe", "RaRaRfRmRwS'S6SFSWSjS|T1TBTSTcTpT{U%U'U'U-U5U6U8U9U5U&TXSqS*RAQKP;OTNTMULrLQL*KgKSKGKAKAKCKGKLKRKXK_KiK{L7LULsM,MYM{N?N]NyO9OWOwP9PVPtQ2QLQeQ{R2RBR[Rf", "O_O^OZOVOPOJOBO:O1O(N|NsNkNcN]NVNRNONNNNNNNNNNNNNNNONQNYNgNvO*O:OIOUO]O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "ZsZkZeZ_ZXZQZLZ:ZDZg[([@[O[V[W[S[N[L[L[I[A[9[5[/ZyZMYJWhV:U9TITEV8TdS&W}YUZ)Z.Y3YWZ&Y}YvYrYpYrYvY{Z%Y|YlZMZYZ}[c[J[2Z{ZfZTZQZ[ZkZy['[0ZHYsY]YVY[Y`YoYx", "SSSTSVSVSWSYS]SdSkSqSsSoShSbS^S_SaScScSeSmSsStSlSUS7RlR0QEPQPeN=M<N`QQSAS3RrRdRnRiRWRXRWRTRPRLRGRDRDRNR^RXReRlRqS&S5SDSOSTSWSXSZS]S^S^SYSOSFSAS=S:S9S6", "NPNTNXN]NaNdNeNbN_N[N]NeNoNxN~O$O%O&O)O.O/O2O3O<OTOuPAQ#QmRgR=VZWfUvR]PaPePzQ!PlPjPsPmPgPdPcPcPcPcP_PRP@PCP6P-P(OoO]OIO<O4O.O*O%N}NyNvNuN{O!O#O!N}NtNl" }, RE = { "PwPwPwPwPwPwPwQ+Q(PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwP~QBRHTTVeXuY0`5`5[eXiR?PwPwPwR.Q]PwPwPwPwPwPwPwPwPwQ0QYPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQlRORnR{R{R{RnRm", 0, 0 }, RW = { "Q#Q#Q)Q6QKQnRCS3T9UMVkX&Y.Y{ZOZhZsZyZ{ZnZdZmZu['[J[r];]^^,^f^I[i]>^g[e]8]k]E]Z[g]D]}]v]e]M]?]A]C]A]>]-[v]k^8^q_(_a`:`ga.aGaRaQaMaPa]apb+bRc(cSctd7e$eU", "PePdPWP>OwODNbMfM&LWL2KzKrKqKrKpKlKgKaKMK@K?K@KCKQKqLWMkN,NJMlNXO>KmJWAt@S?a?^@K@2?_?f?n?v?|@#@'@,@2@C@X@,?y?'=|=G=6=6=?=A=5<|<f<N<6;{<j=@=T=Y=[=^=R=L", "O!O!O(O6OMOuPXQzS`UoXGZb]H^U_6_R_Z___[_A_._7_A_S`#`_aRbVbebsaR`acE`Z^c_^a&a8aJ`3`yada[aIa2a#a!`}`y`t`Y`;a?aibYc8cacsc|d$d)d,d.d0d2d5d7d6d=dJdVd`didye&" }, LS = { "Z%Z#Y}YxYrYkYgYgYqZ$Z6ZFZRZZZ^Z]ZZZYZXZSZKZFZDZBZ>Z;Z7Z-Y^YwYKYvYxYzWYX:XrY+Y0Y5Y<Y@Y>Y6Y0Y0Y7Y>YFYOY]YrZ'Z,YAY^YnY.XfX?W{WfW_WFW#WDX1XDXYXrY,YgYVY}Z<", "L^L]L[LYLVLTLTLTLVLWLULRLNLJLGLFLELDLCLAL@L?L>L=L;L8L3L&KaK6KBKJKLKNKyKhKLKBK?K<KAKGKMKPKNKLKLKMKNKOKRKTKUKRKXKaKIKQK^KjKsKxKyK}L)L%K~L$L(L-L1L$L6L>LF", "PUPQPNPLPJPHPEP@P;P7P5P5P6P7P7P5P2P0P.P(O{OrOoOnOlOlOnOxP9PbPQPFPBP=OmO~P<PFPIPMPIPCP>P<P?PBPCPCPDPCPCPBPCPHPDP>PWPRPHP?P9P7P9P8P2P;PFPJPMPOPRPgP]PdPm" }, LE = { "PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQmQtPwPwPwPwPwPwPwQ8QoQWPwPwPwPwPwPwPwPwPw", 0, 0 }, LW = { "K}KfKEK%JhJSJ;ImI+H4G,EsDOC(Af@Z?u?Z?]?~@8@9@5@.@!?n?Z?:?2?SA>@lA`BOHwG.FZF,EcE8DvDUD<D(CwCoCpCrCtCuC}D6DbETFCG'I8JiKdLMM+M]N!N:NJNbNxO(O+O&NvN%NCMhM/", "H.GyGsGyH/HMHoI,I5I(HgHBH%GqGnGxH)H1H4H;HAHAHAHCHGHMHSH[IMJGI^HlHpHzJ!P?Q.Q@Q)PrPcPXPTP[PlPxPxPyP|Q#Q%Q'Q*Q4QOQ1P_PGP=PEPRPYPRPeQ(PDO*NSMsM3LVL0KXJ[It", "N2MxMXM9M#LrLaL>K_JeIQH.F]E.CfBVAmAOAQArB,B-B)A~AqA^AHA&@e@fByBXCRDHKgPhRJSASOSrT8U%V7WXX`Y0Y/Y%XyXsXPWRUrT!S;R*PNP#OqOkOeO^OXOSOLOROkOxP+P8P>OvP/OlO?" }, RH = { "PQPSP^QJQdQfQXQ>PwPKOuO<NYN,N.N0N2N3N4N5NFNUNZNLMcL{L#KDK6K)JzJpJgJ_JXJQJIJ@J7J0J-J,J-J-J-J-J,J+J)J(J)J+J/IvIlIhIkIsJ$J8KXM!OxQ;QIQ?Q3Q'PvPhPXPJP<P)P&", 0, "PzPzPmPbP]P`PkPzQ/Q?QMQXQ_QeQkQlQmQmQmQnQpQsQtQwR1RXR}S(RuReRTRFR9R0R*R&Q{QtQmQkQoQvQzQ|Q{QxQsQnQhQdQaQcQhQuR&R4RCRRRbRrReRHR;Q}QfQcQ_Q[QXQUQSQQQOQMQL" }, RK = { "L7L4K{J:ILI$HsH{I:IkJPKHLSMAM=M?MAMAMAM?L|L^LTLeMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAJDIPItJ6JVJxK=KaL&LGLfM3M9", 0, 0 }, RA = { "R5R5RAR|S@SZSnS{T$T#SvSdSHS*RyR}S$S(S,S6SDSQSUSUSAS+RhRVRfRuS&S3S>SHSQSXSbSkStS{T!T#T#T#T#T#T$T$T$T$T#S{StSqSjSaSVSLS@S4StT7TFSzSUSAS.RwRcRNR<R*QwQbQ_", 0, "NDNDNPN]NaN[NON<N'MoM]MOMHMCM;M8M6M5M4M4M0M-M+M)LvL[LTLfL|M4MJM_MqN!N,N3N<NENMNRNQNNNKNJNKNMNONSNVNYNZNVNONKNDN:N/M~MoM^M9M0M%MHM`MbMdMgMiMkMlMnMoMqMq" }, LH = { "R^R_R[RFQoR3R#QoQoQRQ8P}PhPSPAP2P%OyOvOsOpOnOmOeO2NEOOS*V3W9W<VwV[V^VdViVnVtVyV|V}V{VyVvVoVsWYX?XXXWX>WoW6V~VeVHV*UiULU2TvTWTGTAT<T7T3T2T5T;TBTJTRT_Ta", 0, "NTNSNEM}MGLPKQJ]ItItItItItItItItItItItItItItItItItItItItItJBL$MIN#NSO!OJOuPAPgQ'Q;QHQQQVQYQTQ@PyPAO_O%NYNINBN:N2N+N%M}MzMxMvMsMoMkMgMbM]MXMSMOMKMGMBMA" }, LK = { "L#K|L!LCM;LbM&MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAKyJLI]I@ILIwJWJfJyK1KJKgL(LELfM2MAMAMAMAMAM?M2M!LnL]LLL6L3", 0, 0 }, LA = { "P:P<P;P,O^NyMWL2JfJmK3KRKpL.LGL^LpL|M%M)M-M1M2M>N0NsL|H)EwEsF^H&I=I_IlIuIzI{I{I{I}J#J&J+J<JYKFL0LdM+M?MHMKMLMLMKMJMGMBM<M5M*M!LxLoLeLXLKLCL;L4L-L(K}K|", 0, "P]P^PjQ.QdRKSAT.ThTpTwT{T~U$U%U'U'U(U(U(U(U)U)U)U*U!U,S|QyQ+PcPKPCP1O}OkOXOHO9O-O%N|NxNuNrNuO1OKO[OhOvP(P5P:P?PFPNPVP^PePlPsPyP}Q$Q(Q,Q0Q2Q4Q6Q6Q7Q7Q7" }, RT = { "MRMNMMMPMWMcMtNCNVN[NpN}O&O$NwNfNTNJNFN9N-N,N0N9NYO2P3QsS+ThU$ZG]5WzT<NpM?K{KDL8K>J*IsIiIhInIwJ&J3JAJrK^KGL%KuK?L#LiMDMqN1N>NCNHNPNYNcOpPWPtP}PyPuPYPD", 0, 0 }, LT = { "S3SMSSSFR~RAQMPLOENAMHLdL5KvKmKuL&L,L*L,L3L5L6L:L@LLL`M&N2O)ONP+PTQ!NqN^O+O5NuNZNQNLNKNMNSN[NcNkNsN{O#O'NzNtN'N9OWOQO@O'NoNeNiNOMzNOOTOdOqO{P'P(P9PEPP", 0, 0 } },
			roll = "UJUbUwV0VDVXVkV}W1W@WOW[WhWqWzX#X(X+X,X,X,X,X,X,X,X,X,X,X,X,X,UuSIQbPPQ#O&M,KDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKDKD", drop = "P{P|Q#Q)Q1Q;QFQRQ`QmQ{R,R:RGRSR_RiRqRwS&S2S>SBSGSLSSS^SkSyT+T<TMT_ToU!U2UEUYUnV!V.V2V2V2V2V2V2V2V2V2V.V#UpUZUAU'TjTOT7T!SkSUS?S(RnRUR?R(QqQ]QKQ<Q/P}P{", ahead = "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_ObO{PKQ)QnRWS@S}TPTmTtTuTvTwTxTxTyTyTzT{T}U%U0U?UPUcUtV%V.V2V2V2V2V2V2V2V2V2V2V2V2V2V2V2V2V2V2V2V2V2V2V2", side = "O_O_OfO{P=PfQ7QjR?RrSCSlT.TCTJTJTJTJTJTJTJTJTJTIT=T)SjSIS&R_R;QyQ_QKQ:Q)PuPePUPHP=P4P.P*P(P&P%P#P!O~O~O}O}O}O}O}O}O}O}O}O}O}O}O}O}O}O}O}O}O}O}O}O}O}O}", yaw = 0, } },
	skill = { id = "GreatswordCriticalMowingCircle", type = "slash", f = { 40, 49, 46 }, pause = 20, zone = "high", lunge = 2.3, gap = 3, fastest = 1.236, windows = { { 0, 14 }, { 43, 49 } }, rehit = 29,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,22,26,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,68,70,73,75,76,77,78,79,80,81,82,83,84,85,86,87,88,89,90,91,93,95,97,99,102,105,108,110,112,113,114,115,116,117,118,119,120,121,122,123,124,125,126,127,128,129,132,135},
			pose = { R = { "O_O_O^O]OZOXOVOTOROPOOONONOOOPOQOROSOUOUOVOVOVOVOVOVOVOVOVOTONOIOFOFOGOJOKOMONOOOPOQOROSOTOUOVOXOZO]O_OeOoOyO}O}P&P3PBPNPRPRPRPRPRPRPRPLP<P%OgOKO3N~NuNrNpNnNlNkNkNkNkNkNkNkNmNrNwN~O$O'O+O/O2O6O:O=OAOEOHOKOOOROTOWOYO^O_", 0, "O_O_O_O_O`OaObOdOfOiOlOpOtOwO{O~P$P&P(P)P)P)P)P)P)P)P)P)P)P(P$OzOqOjOdOaOaO`O`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O`O`OaOaOaOaOaOaOaOaOaOaOaOaOaO`O`O`O`O_O_O_" }, W = { "L1L$KtKdKHK;K9K;KAK1K5K&JvJgJXJJJ;J1J+J&J$J'J.J8J<JAJEJGJLJZK3KbLUMNM[MaN&N>NBNBNHNONHNBN5N.N)M~MvMgMYMMMAM:MdN;NlO:OcP%P8PPPePyQ$Q(Q*Q,Q+PjP5O=NCMKM&L_LBL>L:L2L3L5L8L<LALILQLYL]L_L_L`L`LaLbLcLeLhLlLuM!M+M4M=MFMOMYM|NG", "KfK]KKK-JcJ6J'IlILI/HsHYH>H%GmG[GRGHGCGDGHGTGeGmGoGpGoGjGeGcGiH}I~KELfMlM}M}N$N,N4N;NDNKNCNSNXNWNUNbNlNvN{N}NrNTNiN}O8OKOQOQOQOSOTOUOVOXOWOOO@O%N]N4N&N1N=N+MwMxMyMyMvMtMuMxMzMsMiMXMOMDM9M.M!LtLkL`LhLeL`LZLVLRLNLKLILGLP", "O_O_O^O]OZOXOUOSOPOMOJOGODOAO?O<O:O9O7O6O6O6O6O6O6O6O6O6O6O6O7O<OEONOWO^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "R;RDROR]RsR~S$S%S#S1S/S=SISWSdSqS}T)T.T3T5T2T-T%T!S|SxSwSsSiS>RvR7QPQDQ>Q#PmPiPhPcP]PaPePnPrPuP{Q!Q,Q4Q8Q:Q8PsPKP!OTO+NgNVNCN4N&M|MzMxM{N+NSO2P)P}QmR3RORhRlRpRwRvRuRsRpRlRfR^RSRMRGRDRBR?R;R8R4R0R*R%QyQnQeQ[QRQJQAQ8PxPX", "SrT!T@TrUUVDV{W`XBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBUwSWR!QfQ^QTQFQ9Q.Q!PtPyPgP`P`PaPTPKPBP=P;PEPaPMP;P%OqOkOkOkOiOhOgOfOeOeOmOzP6PYP~Q.Q$PvQ*Q:Q8Q8Q7Q:Q<Q;Q8Q8QBQOQbQmQyR)R6RCRPR[RhRdRiRpRwR}S&S+S/S3S7S0", "O_O_O`O`OaOcOdOfOgOiOkOmOoOpOrOsOtOvOvOwOwOwOwOxOwOwOwOwOwOwOvOsOnOiOcO`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "WGW=W/W!W/WPWlXDY9Y~Z#YTY,XyXwXyY'Y*Y,Y0Y1Y/Y+Y'Y&Y&Y&Y&XxXfXjY%Y*WuSqSjWzX%XfX|Y8Y0Y,Y6YMY6Z'YrYoY{YTYKYkZ!Z-ZKZRZBZOZaZiZx[![([*[,[:[P[e]<Z}Y5Y4Y2Z:ZmZtZcZQZQZ@Z#YoYeYaYfYrY}Z(Z2Z7Z=ZCZHZMZOZLZSZ:Z/Y~YwYwYzY}Y~Y}YxYs", "MhMzN3NLN]NlOXP`QwRtSLSnT)T=TPTcTmU$U<UMU_V+W$WjX$X<XUXsY?Y_YfYbYiYuYBYaZFZJZPZ9Y}YfYPY<Y!XkX]XGX3WbW+W$VrVeVjV|V~VrVaVMV<V!UjURUEU?U;U7U0U4UBTbTaTaUAU<U=U8U3U,U%TvTlTdTYTHT6T!SrSfS`SYSTSPSLSHSCSDS2S(R|RsRlRdR[RRRGR$QU", "PCPVPePqQ*QAP{P<OKNuNeNiNvO*O<ONOkO|P,PBPWP~QsRZRsS0SJScSpT-TbUEU~VWWtX3VkV,UKU.TqTWT>T'StS`SGS8S)S6SLS5S'RwRXR.QrQiQeQdQbQYQOQ@Q7Q3Q.Q*Q*P|P`Q1Q$PuP*P#OsOlOfOaO]OSOGO<O1O#NtNgN^NSNMNFN>N6N,N!MvMgMiMdM[MSMIM>M3M(L{LYL7" }, RE = { "XwY!Y*Y0X~XnWjUhSAQaQ(P}PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQfV9V5PwPwPwPwPwQ8Q@Q>PwQcQ4Q<Q1PwPwPwPwPwPwQ/QiQxQ>PwPwPwPwPwPwPwPwPwPwPwRcS6R(PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPw", 0, 0 }, RW = { "UIU;U'TuU|V}V.U)SURBQeQLQ=PgP)OENNN%McMAM/LzLQL;L4L,L(L5LzMBM,M*MMNIGdIqMsM}N5N4N5N0N>NQN?N-N'MyMwMQM8M^M4LtLHKeKSLVMiN,MoMKM2LyLqLmL^LIL?L.LWM3M#LkJyJXKAKKKWK{L4LeM8MhN)N.MnMAM#LfL^L[LbLsM6MiNOO0P*PaQPQzQqQXQHQFQOQqR'", "IOIKIGI=ICISIJIlJRK9KDJsJ2IkIRIEIOILIFIEIFIPIYIZIYIXITIJIDI@IiJNJGI2E/DyI>HmHFH}ICIAI/I+HxHxIwIjIwJaKOLzLILkLuLgMhOFP>PCP1PBPNP[PgPrQ'QBQdR1QANfMkLpN+MNL9L9L:KmKUK,JkJ^JXJSJNJPJZJnJ}K2KGKdL+L^MCN8O6O~PCPQPMP@P3P)P$OtO]", "W2W#VjVZWsY'X&VeTjS4RSRSRaR>QlQ5PIP'OjOMO=O0NkNXNRNLNGNQO.ONO=O>OXPGIoK}OxP$P9P5P5P1P>PNP@P/P&O|OyO[OLObONOBO0NpO!OQOZOXO]O`OdOhOjOlOrO{P(P6OwOhOUO?N|NVNMNRNZNeNnO+OJOlP%P)OqOPO:O)O%O%O+O9OMOhO~P$OpOMO.NxN}O/O;OBOEOMOa" }, LS = { "Y2Y.Y+Y)Y)Y)XNW`VdV'V3VnWDWfWZW>VXVIV,U}V*V1V:VJVSWFXLYo[J]{^G]#YGYYXwY<W[U-UeUVV&VLViW%VxW,WHVsVBV,V+VUV|W6VUV'V,VeWFWkX%X?XKXPXKXCX8X,W}X'WrW?VkWGSXT}U~UYU3TsTyU/UGUXUbUmUtUtUpUiUeUaU[UTULU9T|TrUTVcWWX(X;XDXNXXXcXyY%", "KEKCKDKIKRK^K|LEM$M|N}OdP+P=P>P=OsOoOzOkOcO[OCO0O2OCOFO5NcMVKpJ6I<I+HPHCH<IwJ{K1K@KMKPKSKWKNK8K=KAJYIeI*HnHhI(I@I4H_H'GYG?G#FhFCF(EuEgEVECE6E6E4E6DvFQF_G(G>GUGlG|HAHgI)IAI[IlIxJ%J5JCJSJaJiJlJgJUJ*IKH{HfH[HYH^HjHwI'IOIs", "PyPzPyPtPkP`PBOyO=N>M6LML+KvKtKuL>L=L*L3L/KzKRK'JkJ9IqI]IeJIKmLxM>LxLzLPK{IaHRHFH>H7H:H<H;HDHZHRHII+J*JeJyJyJPJ,J-JYK,KLKZKYKMK.JoJ_JLJ8J&IhI=HoH<H1E}EaETE_EkF,F'E}EuE{F,FIFhF{F}FsFeFSFDF;F7FFFqGsI(J%JeK7K_K}L6LILYM(MM" }, LE = { "PwPwPwPwPwPwPyQ.QnS9U5W&XCY;YVYdY2Y,Y]YNYHYGYDYBYAY.XpXGWiVtUkTPS-PwQ>PwPwVTXuYGY<Y3Y/Y-Y#Y+Y-XnXGVJS{R7QNQCS!T>T;RxQWQ#PwPwPwPwPwPwPwPwPwPwPwPwPwPwVeW3W*WWW{XWXZXcXsXyX{Y#Y+Y<YKY_YjYsYzY{YoY4X6VMT/R2Q4PwPwPwPwPwPwPwPw", 0, 0 }, LW = { "M8M8M/LxLWL7LgMBMtN,M~M[M1LUL8K}K9K*K?K-K!JsJ?J'I}M9L@LZM<NJPNT6XsZz[V[a^O[>YZYOYOYSYIYBYQY7XRY*Yh[)^._E_t_|_;_,`Gbad>dod`d$c]cBcBcJcWckd,dQeRe|fYdQbr^I[S[z]U]-[{[h[`[n[u[XZ~ZLZ=ZHZ^[&[c]b_(`ubHc_d_eHesf(e|e_eBe.d}d_d9", "LnLqLrLxL|M$MKN<OjQiSjUFVSWFWgWoWYWUWCWCWTWiX/XRXdY~[K^=`Xc9e}gjg+g#fWf^deb!ana9a9a6a<a@aHaLb<b)a{a-afbKbsc&b>a]aKb/c,c^cvdPdue2e4e0dtdWd`dhdvc`bPbJ[5[^^=]}]g^h^i^m^p^x_'_@_]_c_Q_+^n^Q^8^&^'^P_E`pbid[f!fygMgeg}h:hVi;iZ", "OQOQOMOEO8O,O?OPOUOOOOOaP%PYPwQ3QsR$QkQ|R+R9RoS-S5P6QVQ{RKS>U#XE][`VaTaUcuf|i'iririoiyj!i`j(jOiYhah#f8e5dldbe?eneLdSd&c~d)d>dEdGdHdHdDd?dDdJd]cibicQcQggi2hrh@hHhVhhhoh^hPhai0idi~j'iwiYi%h,fpe;d1cccwd^eKf)fAf9f1f.f.f,es" }, RH = { "PQP]P{R%R8Q~QDPOOMO%OdQ0QyRIRkS1SLSlT2TITRTRTTTTTTTTTTTTTTS{R^P$N'L/K[KJKTM&P6R^TPU2ToRNS6SfT&T1T,SuSQSCRjQiQ-Q-PpP(Q3PgPUPWPZPdPlOeQFRcSrT[TuTmU9V0VQVRVLV@V2V#UtUoUoUoUoUoUdUGUBU=U:U7U5U-UcV-V>V9V!UUTzT8SLRaQyQ;PgPUPQ", 0, "PzP|Q$QJR(RiSASdStS}SzT0TCTXTsU;UIUIUIUIUIUIUIUIUIUIUIUIUIUIUIS!Q+OiN_MMMRMuN^PYRhSVSMS;SiSwSfS9R^R+QhQdQOQ5Q*Q*Q'P}Q2Q,Q*Q*Q+Q,Q.Q:R3RnRxRQQkQ!PXP^P`P`P_P^P]PZPYPYPYPYPYPYPWPSPQPMPLPJPIPHPLPSP]PhPtP~Q)Q-Q.Q,Q(Q#P{PzPz" }, RK = { "L7L'K]IWHtH{IcJ}LUMALPJ>H~H)GIFzFUF6EzEiEaEYENEGEFEEEDECECEYF@G^I]LdMAMAMAKeGZEtF'GDHVHuGdFzFMF<FHFoGPG_HQJ3K>K>KdLtJNK)K@K>K8K'JtLyJkJ;JGK'L.MAM&KwKPKSKaKuL1LIL^LfLfLfLfLfLvMAMAMAMAMAMAMAL#JjIkI#HOH5H1HDHmIHJ1J~KsL1L7", 0, 0 }, RA = { "R5R9RCR{S4S6S)RwRmRgRzS4SHSWSXS?S5S0S$RzRzS#S.S4S5S6S7S8S8SYTLWOWYVEUATLTwV!VkV+SlQfQ)S:S/S.S=SUSiSpSjSeSDR_R1R1Q~QLQ7PuPkPlPoPvP}Q+P{OpN_MiM-LfM+MSM`M`MZMSMKMBM;M8M8M8M8M8M1LzLnL_LVLLLBLaMAN!NcOHP/PoQLQ~RER]RdR[RFR8R5", 0, "NDNCN?M~MKLgL)KWKBK9K5K+K(K!JuJjJpK%K<KLKRKSKSKTKTKTKTKTKTK.JAL$N)OKPDQ;Q:Q6P^NlMJM5M,LGL8LAL[M!MIMiM{M}N)N5N;N;N=NBN7N:N<N;N;N:N9N(MBM,MDMoN;NdO$O(O*O*O*O)O'O&O%O%O%O%O%O%O%O$O&O(O)O*O+O+O.O.O,O&NzNmN`NRNHNBN?N@NCNDND" }, LH = { "R^RdRtS'S/S%R_QoP>O_OCOSP#P]Q=QsR2R%QgQTQNQNQNQNQNQNQNQNQNR%S]U0VfW5W1W+W&WUWeWYW7V]UrT}T.SUU`VrW'VhV'U/SoR=QaQaQGPbQ;PjPWPXP]PhPqPtPwQ#P=Q<R2R}S]T,TATCTAT<T6T0T+T)T)T)T)T)T#SnS]SHS=S1S%RuRhRYRLR>R0R!QrQdQVQJQ>Q3Q*PrPn", 0, "NTNRNMN<MuMALdL/KmKAK5K3K2K2K4K<KRK~L8LGLKLFL=L8L7L6L5L5L4KPItItItK&LjNIOyOsOLN`M[LYKvK]K_KrLyN6O$NuNBM}N#N=NGNGNINPNGNLNNNMNMNLNJNJNINGNQNHN=N0N!MtMnMnMpMtMwMzM|M}M}M}M}M}M~N%N(N,N/N1N3N6N8N:N=N?NBNDNFNHNJNLNNNPNQNTNT" }, LK = { "L#KrKJJxJMJ3J3JZKeK7JII7GvF^EWDlDDDCD:D3D/D(CzCtCrCqCpCpCpClCmD'DcE`F_GHGgFtF1E^EIE[F4G%GxH_GwFrF8ErErF<G[IwJ}J}KCLHK$KcK~K{KtKaKNKCK7K)L[K1IxHuH*GTG=G?GGGSGbGoGyG}G}G}G}G}H'H9HKHbHnH{I,I:IIIYIjIzJ.J?JPJbJrK%K4KCKPKmKs", 0, 0 }, LA = { "P:PCPZPyQ<QZQxR>RzS{T~UtVWW*WHW`WzXDXpY/Y:Y@YJYOYPYQYRYRYRXoVHTgRrQoQ1P]PEPKPoQCQoR'R+R,R2R:Q3P{Q;QwRVS'S'RGQzQzQjQ=P~P[POPPPTP]PfPmPuQ-QFR,ReS6SYSqS{SzSvSqSlSfSbS`S`S`S`S`S^SXSRSKSHSCS?S:S4S/S)S#RzRsRmRgR`RYRSRMRHR<R:", 0, "P]P^PaPnQ.Q[R7RvSHSqSySySvSnS`SHS)R`RNRAR>RCRKRPRQRRRSRSRSS*SmRxQsQ6PdP,OROVOcO{PEP~Q_R8RZRcQ4P8OuO|P?PcPvPsPnPnPmPjPnPlPkPkPkPlPmPmPnPoPjPoPuP|Q&Q+Q.Q.Q-Q+Q*Q)Q(Q'Q'Q'Q'Q'Q&Q%Q#P~P}P{PzPyPwPvPuPsPrPqPoPnPmPlPkPjPiPgPg" }, RT = { "V~VrV`VHVcVsUoTTRvQSPwPxQ6QKQiR%R+RARWRdRfRXRJRERERFRIRNRGR8QEOzO/OmQMQSO2ODO[O/NaNVN`NdO(O1NANfNoNNN4M.M|M{MxN?NWNzO6OAOBNpNKN*MvMjMWMBM.M+NkQ.QnRPO`O?OYOdOoOvOtOsOuOwOvOmObOWOSOROTOWO[ObOhOmOqOqOrOqOmOjOjOkOlOlOkOfOa", 0, 0 }, LT = { "utumukudubuauGtas*p^n$l,k+jXj`jxknl5lBlal]lOl;kxkhj;hkg*dla5[cWcT@R1PjPINEIlH*GOF|FTFEF9FPFOGPGjH7H^K'L]MPN&MdM<M6M[N&N?NXOEOxPCPIPHP/OlOiOKN{N;MZO]K`IrI)HsHkINI)H8GJF|FkFpG*G7G/FuFfFSFBF4F/FXG[ILKCL}N,NoO<OcP&P?PQPtQ#", 0, 0 } },
			roll = "QjQrQ{R&R.R5R=RDRKRQRWR^RcRgRkRoRrRtRvRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRQSGSDRSR8QwQSQFQDQhQFQ1QTR0R0R0R$Q_Q+PIO`NtN-MJLuLRLFLFLFLFLFLFLFLFLFLFLFLFLAIrGrF*CwBZBZBZBZBZBZBZBZBZBZBZBZBZBZBZBZBZBZBZBZBZBZBZBZBZBZBZBZBZBZBZ", drop = "P{Q$Q5QPQtRBRuSNT-TkULV/VnWMX*X_Y1YXYyZ2Z>ZJZ_ZjZlZnZpZqZqZWYtXuWkVcUkU4U#TvTnTgTbT_T[TXTUTRTNTITBT:T/T!S7QzQ<Q<Q)PXP$OWOJOKOOOXObOgOlP%PSQ6Q~RjSLS|T5T4T,S}SpScSZSVSVSVSVSVSPS@S1R{RqRgR[RPRER:R/R$QvQkQaQVQLQCQ;Q4Q.P~P{", ahead = "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_OdOrP+PGPiQ1QYR&RORxS@SbS~T7TETJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTJTLTNTQTTTVTYT]T^T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_", side = "O_O_O_OdOqP*PEPfQ,QQQxR@RdS'SBSXSfSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSgS[SIS2RsRTR4QoQLQ,PkPNP7P%OwOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOsOs", yaw = "O@O=O6O*NxNeNNN7MzM`MDM)LlLQL:L$KnK_KRKJKHKHKHKHKHKHKHKHKHKZL-LpM]NEO4P/Q1RLS}UaWMY@[2]{_]a.bFcDc~d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d6d5d3d1d/d.d,d+d*d(d'd&d$d#c~c}c|c{czcycxcwcucu", } },
}
]=] })
table.insert(NEW, { path = "ReplicatedStorage.WeaponStyles.InfantrySpear", source = [==[
-- Elysium: the Spear's own way to fight (light chain, heavy, critical), cut out of the approved films.
-- Made by tools/animlab/styles_bake.py: do not edit. Movesets lays it over the moveset of the same name.
return {
	guard = { R = { 0, -28, 0 }, W = { -19.7, -43.1, 0 }, N = { 14.8, 65.4, -0 }, RS = { 53.6, 17, 1.4 }, RT = { 47.2, 0, 0 }, RE = { 24.1, 0, -0 }, RW = { -21.2, -0.3, -0 }, LS = { 92.9, -26.8, 8 }, LT = { 7.4, 0, 0 }, LE = { 11.6, -0, -0 }, LW = { 12.2, 41.5, -22.1 }, RH = { 0.4, 0, 19.3 }, RK = { -35.7, -0, -0 }, RA = { 35.3, 0, -19.3 }, LH = { 43.8, -0, -5.9 }, LK = { -57.6, 0, -0 }, LA = { 13.6, -0, 4.2 } },
	light = {
		{ id = "SpearLongThrust", type = "thrust", f = { 33, 3, 11 }, pause = 20, zone = "mid", lunge = 1.6, gap = 3, fastest = 1.228,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,16,19,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,40,41,42,43,44,45,47},
			pose = { R = { "O_O_OaOcOeOhOkOmOoOpOqOqOqOqOqOqOqOqOqOqOqOqOrOiOVOAO.O#N{NxNvNuNuNuNuNuNuNuNu", "LZL[L]L`LcLhLmLsLyM#M*M1M4M4M4M4M4M2M)LyLhLULCLOLzMTN+NFNGNHNININHNHNGNGNGNGNG", "O_O_O_O_O_O^O]O]O[OZOYOYOYOYOYOYOYOYOYOZOZO[O]O^O_O`O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "MQMVM^MhMvN&N6NGNWNiNvN}O%O=OKOVOXO[O_ObOdOfOdOyOPO$N0N.MNL{LML;K~KwKrKoKmKmKn", "J|JsJaJHJ/IiIGI)HmH]HVHYH]HlHtHyHzHzH|H}I!I$I*I&IyK_MqOAOWOTOOOSORONOHOCO=O7O+", 0 }, N = { "Q:Q6Q/Q&PwPkP[PMP?P1P'O~OzOiO^OUOSOQOOOMOKOJOLOCOoPDQ2Q;QmR6RZRiR}S%S(S+S,S,S+", "ViVsW,WJWkX9XBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBW]UERlQ0PvPwP{PwPwP|Q$Q)Q.Q4Q?", 0 }, RS = { "UNUFUFUHV6V/V5VBVRVaVlVqVqVjV`VWVUVSVQVOVLVHVCVUUpQ^SzU5W?WtXEX:X!WtWhW^WSWGW,", "QPQ]QjQvRDRHRJRNRTR]ReRnRxS=SVSsS|T*T4T?TJTVT_TsT:QRRZR|QyQjQ]QCPyPjPYPJP<P/Ox", "OmP&P6PEOuO}P-P9P@PGPMPQPVPwQ8QZQhQuR&R5RERURmRqSjW<VdT]U>U%ThT[T?T0T!SrSfSYS@" }, RE = { "R;R3R%Q~PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwY{YZY9Y3YAYJYTYSYKYFYCYAY?Y=", 0, 0 }, RW = { "MBMUMhMsMkN,NDNXNcNdNYNFN6MhM`MgMkMrMzN'N2N>NJMzO.KbHADXDKDODXD{EpF<FcG%G?GSGk", "O[OLO_P(R5RlR~S3SXS}T?TRT`U*U3U0U-U(T~TrTbTSS|TjTJO4M_N'JtJfJYJNJ@J<J8J5J4J5JD", "O_O_O_O]OVOEO8O+N}NwNyO(O2OPOWOQONOIOCO<O5O-O*ODNTOQLFHqFpFsF}GMHSI'IQItJ3JJJj" }, LS = { "YhY[YQY0X(VSUETcT.SgSYSQSBR~RjRXRSRNRKRJRKRES$RuU`XUYaZ9Z)ZY[+[-[+[)[&[#Z~Z{Zw", "LgL`LcLmM+M[N-NBNFN0M}MxMsM^MKM9M3M-M'L~LxLrLoLZKfJgIXJ>JBJ>J9J8J;J>JAJCJEJHJJ", "PRPDP,OiO8NNMgMHMFMuN5N5N3N$M|MyMxMxMyM{N#N1MYLRM@NHO`O&O*O6OCOKOVOZO^ObOeOiOq" }, LE = { "PwPwPwQ7RYTzW,XNYKYeYeYbYhYWYMYLYNYPYRYRYPYWXrY)U3QTPwPwPwPwPwPwPwPwPwPwPwPwPw", 0, 0 }, LW = { "P}Q9Q`R<SNU9VAV<UnU+TpT}U,U}VHVWVWVUVPVGV9U|VEX<WCR-PxK3K`L:LkL}MDMTMbMmMuM{N!", "T1TWT|UKV*VRVOV6UqUNUCUIUJU]UcUdUdUdUeUgUiUgV>UkVxV`VrU?T}TST%T%S|SuSlSbSXSOSB", "M9LsLCKYJ3H3F~G*G`HYHxHgHXGRF~FkFkFnFtF~G2GPF{DgEqKGLRQUQ+PWP0P$OjO`OVOPOLOIOG" }, RH = { "OcOoPdQJR3RwSSSvSfS7R`R=R2R4R6R7R7R.QjQ.OcL;KuK'K5KHKTK_KeKgKhKhKHKULaOFQRR+R+", 0, "QhQ^QtRPSGTBU*UIT~SxRSQHQ#Q&Q)Q*Q+QPRlT-TeTfUIUIUITsT9SxSxSzS|S~T$SnS)RHQeQ7Q8" }, RK = { "KjKCIRHKGmGOG:FnF!E%DYDRDQDDD=D8D7DADxF8HbMAMAMAMAMAMAMAMAMAMAMAMAMAMAJ?GfG8G8", 0, 0 }, RA = { "SOShTGTOT'S6RMRNSpUnW9WtX'X1X6X:X;X7WoVzV>U~U/TAT!SgSRSFSESGSISKSWSmTjU|V>V=V=", 0, "MUM`MNL{L=KkKYK^KnLAM=N5NUNRNPNNNNN+LrKOJeKOK2KcK]KvL>LQLPLOLNLLL[LaLfLjMMM}M}" }, LH = { "THTNTYTdTdTQUBU{VrWiXHX#WcWoWvW{W|WnWQWrXLXkY&YGXoXCX+WqWtW{X&X+X,X,X,X,X,X+X+", 0, "O#NpN>MLLDK:ItItItItItK|M*L|LuLpLoM?N5KQItItItItKKMPNRNvN~O(O.O2O;O>OAOCODOEOF" }, LK = { "IFI6HnHKHDHmH9G.EcDGCZCJC]COCGCBCAC6BZB)BRCnEMG.HBH]I#I_IbI_IXITISITIUIUIVIVIV", 0, 0 }, LA = { "Q.Q8QLQVQBPbOWP+PqQXR(RxS<S=S=S>S>SZTKT&RnQ>OXM|MXN6NAN*N(N(N(N)N(N'N&N&N&N%N%", 0, "P,P8PYQ0QrR^RlRAQ^PxPGPLPFPCPBPAP@P=P2PZPDP,OvO^P&P#OqOkOgOdObO_O]OZOZOYOYOXOX" }, RT = { "TkT~TyTgRKR=RTRhR`RQRAR3R*QpQrQ~R(R0R;RKR_RpSDRPRHV&V|USZAZAZ2Y~YjYjYlYnYoYmYZ", 0, 0 }, LT = { "PLP&OaO2N8LsKmKPKZL6L_LnLxM<MWMtM~N,N8NENUNlN_MNMgORNdPePHPXPhPTP=P:P;P=PAPDPM", 0, 0 } },
			roll = 0, drop = "RNR[S$S[TCU1V!VkWMW~X>XEXKX]XgXnXpXrXsXtXuXuXtXOWgVsV*U`U^UcUiUoUqUqUqUqUqUqUq", ahead = "O_O^O[OXOTOOOJOEO@O<O9O7O6O6O6O6O6O<OTO{PMQ%QZR0RZR{S-S.S.S.S.S.S.S.S.S.S.S.S.", side = "O_OgO|P?PhQ9QjR=RlS7SWSmSuSuSuSuSuSoSYS7RiR9QeQ6PjPKP:P5P2P/P,P*P%P$P!O~O~O}O}", yaw = 0, } },
		{ id = "SpearHighThrust", type = "thrust", f = { 20, 3, 20 }, pause = 9, zone = "mid", lunge = 0.05, gap = 3, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43},
			pose = { R = { "NuNxO!O,O9OHOWOfOrO|P&P(P(P)P)P)P)O|OhOOO9O-O)O%O#O!O!O!O!O!O#O'O-O4O<ODOLOSOYO^O_O_O_O_", "NGNCN9N*MtM_MHM3L|LlL`LYLWLTLPLLLHL^M-MbN2NINKNLNLNLNKNKNJNJNFN;N+MtM^MFM0LzLjL_LZLZLZLZ", "O_O_O_O`O`O`O_O_O^O]O[O[O[O[O]O]O]O^O_O_O`O`O`O`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "KnL#L,LFLfM)MIMjN,NDNfN}O)O2O9OBOFOJO1NQMlM-LiL;L;L?LELMLUL]LlLjLlLzLsL|M'M.M4M:M<M;M:M9", "O+O?NEN$MHLhL(KPJiJ?J+IwIvIuItJ*ItIwJ`KYL`M3M6M'M#MGMjN)N>NLNbNGMpM9M&L[L0KbK9JqJeJcJhJj", "O_O`OdOjOqOyP$P,P3P9P=P>P>P>P>P>P>P>P4P$OnObO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "S+RyRmRPR0QjQFQ#P_PDP%OoOiOcO]OUOROWOzP]QBQ{R:R_RaR^RYRSRMRHR;R:R4R$R$QtQhQ]QSQLQJQJQKQL", "Q?Q1R0RaSNTCU:V'V}WXWwX.X/X0X1W}X1WsVdU=SqS.S)S5S8RsRSR9R%QvQgR+RkSQSwTSU3UlVCVpV~W#V|Vz", "O_O^O[OWOSOOOJOEOAO=O;O:O:O:O:O:O:O:O@OJOUO]O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "W,W8WDW$WeXLXLX-X)XlYsZi[:[S[g[n]*[uY.X,XwY[[4[-[([.[8[@[?[0ZuZXZ4YeY0XRWqW,V=UvU{V$V!Ux", "OxOkO_OGN{NUNEN[ODP:Q#QQQgQlQmQbQmQJNnM8MKMcNON*MtM{N*N5N8N;N9N7N3N/N.N2N8NDO.P&PbPzQ%Q*", "S@S9S2S7SRSkSoSMR[Q^PmP6OxOlOdOhOTOoR=SfSGS%R/RNRZRNR?R1R,R(R)R,R1R7R;R;R:R4QLPQOuOeOjOy" }, RE = { "Y=YDYKYaZ-ZSZSYmX!UIR~QPP~PwPwPwPwQCW;[_[w]3YYZ+ZDZ.YgYBY-Y/YAYVYmYzYsYOXrWzULS&QSQ!PwPw", 0, 0 }, RW = { "GkGlGlG|H5HcIEI~JbK`LQL^L.KKJoJAIMJKKMHIE6CCCZC[CZCICBCBCLCZCxDBD|EkFfGmI!JNLGMmN`O1OROq", "JDJ9J-JsJqK>LYNCP>R+SjU5V.V]V|W6WQWJT/S.RfPTP)P,P,P0P:P?P9P5P9P:P1OsOAN_MuM9N(ODPKP|Q,PR", "JjJeJaK4KIL/MJNkOpP8P6PDPvQVR4RdSYR]Q'RuX&]/[b[H[Y^:^7]~]E[QYsWxUXS.P{OFNHN4O*OKOIO=O3O?" }, LS = { "ZwZmZTZEZ?ZUY}Z*ZOZnZHYNY!XqY,Y@XbXmZC]%[z]g^-^%]|^*^4^;^>^8^4^R^2[X[T[,ZhZQZ@Z.YQYIY^ZU", "JJJtJWJVJYJ_JxK6KXKtL<LkM$M(LvLjL}LkKoJ|JIJAJLJEJBJKJQJWJ[JSJiJVJ;JeJ`JxK5KMKgL!L%L!KzKr", "OqOMOpOuOwOwOdOMO/NvNTN*MtMsN&N4M~N3O.O}PWP_PXPcPkPbP_P[PZPhPLPlQ/PePmPTP;P%OiOQOPOSOXOb" }, LE = { "PwPwPwPwPwPwR'RWRvS-SuU2UrV)UZU6V,UjS=PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQtR:R=Qd", 0, 0 }, LW = { "N!M3NbO8P.Q!RrTzU-TtV6X[YOYUXsX2YDZ&Y+W6Z(TUWP]&ZsZgZfZfZx](^$^Yc/eEeheqeperepesemeWe=di", "SBS+T+T8T]TqV6V[VXVRV^VOV=V9VJVRV4V)V^W0WnXxY^YkYeZ1ZNZeZuZu[W[7[_[t],]x^g_D_n`#_[_g`)aF", "OGOqNwNPMhL}JkHPH?HXG+DJCJCCD.DvCSBjCxF!C(H`EdA0BABKBJBIB5A'@!?O;.9&8f8o9*9>9P9V9K9a:$:s" }, RH = { "R+R,R+R$QnQJPnOwNxO1OAOGODO;O-NxNfO3OlP:PZPqPzQ#Q(Q+Q-Q?QIQMQLQGQ>Q0Q-Q)Q%P}PyPuPtPuPuPu", 0, "Q8Q)P]P!O>NaN4MvMdMKMBMIMaN)NUO(OWOuP(P.P,P*P1P8P?PFPMPZPgPrP|Q)Q1Q7QAQKQSQZQaQdQfQfQfQf" }, RK = { "G8G9G@GVH&HoI}KUM0LJKyKgKnK~L?LiM7LDK1J+I;HiH_HYHTHRHQH%GnGiGtH1HXI,ICI^IxJ4JIJXJ_J_J_J_", 0, 0 }, RA = { "V=V:V/UvUOTwT6SHRSR-QuQtR)R>RPRYRXS-SxThULUsUxU{U|U|U{V*V.V,V!UkUMU*TjTKT-SoSWSHSBSBSASA", 0, "M}N/NVO3OsPQQ'QJQcR%R2R,QrQLP}PMO{OVO<O-O+O,O$NzNsNkNeNWNLNAN7N.N%M|MsMlMfMbM_M]M[MZMZMZ" }, LH = { "X+W|WVWbWIVhUgTPS#R:RlR|R%QDPvQ$QPRUShTWU|V`VoVxW!W%W&W%W%W$V|VmVVV:UvUPU)T_T;T3T1T1T1T1", 0, "OFO6NmNDN1N4NCNONHN3M~N$MuLVKOJ{JzKTLyNHNlN~O(O.O4O9O>OCOGOKOLOHOAO8O.O%NzNtNpNmNlNlNmNm" }, LK = { "IVIeJ6IaI/HtI0J)KzLvKgK@LVLvMAMAMAMAMAMAKmK/K!JxJsJqJqJrJtJvJzK'K7KLKgL*LNLwMAMAM@M@M@M@", 0, 0 }, LA = { "N%M~MnMtNIO3OpP-OhO3O!N~O=NuMcL[KrKmLRM(MUMaMdMeMeMeMeMdMbMaMaMaMbMaM`M]MVMOMEMAM@M@M@M@", 0, "OXO_OpO|P*P6PCPPPlQ.Q:Q7QMRkStTBT6S?QlPOP'OsOoOkOgOdObO`O^O[OZO]ObOhOpOyP&P/P7P<P=P=P=P=" }, RT = { "YZY~ZCZ8[%[2ZMY6WPUsTRSQRtRPR7QqQsR,ThUgVOW9X*WgWZWRWHWBWAW>W>WDWRWlX4XaY3Y`X[ViU3TGT+TU", 0, 0 }, LT = { "PMQ%P%P7P.P)NSM`MiN/MxM0LrL|MWN,MTMDN3NwMiN:N0N8N)NBNSNbNkNlOfN}NtN}NZOCP/PdQ*Q3PLP7P7Q6", 0, 0 } },
			roll = 0, drop = "UqUfUETtT9STRoR-QOP~P^PRPRPSPTPUPXQ&QyR}SxTOTYT`TeThTiTiTiTiTdTVTBT)SjSMS1RuRaRSRNRNRNRN", ahead = "O_O]OWOOOEO;O1O'N|NwNuNvN|O'O1O=OIOTO^OeOiOiOiOiOiOiOiOiOiOiOiOiOiOiOiOiOiOiOiOiOiOiOiOi", side = "O_OeOtP-PHPgQ(QCQYQiQoQlQcQRQ>Q(PoPXPDP5P+P'P$O~O{OxOuOrOpOmOkOiOhOfOeOcObOaO`O`O_O_O_O_", yaw = 0, } },
		{ id = "SpearShove", type = "strike", src = "Butt", f = { 39, 5, 41 }, pause = 26, zone = "mid", lunge = 1.5, gap = 3, fastest = 1.583,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,16,20,24,28,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83,84,85},
			pose = { R = { "O_O`ObOeOiOmOqOuOxOzO{O|O|O|O|O|O|O|O|O|O|O|O|OtOdOOO<O/O*O(O%O#O!O!O!O!O!O!O!O!O!O!O!O1O@O@O@O@O@O@O@O@O@O@O@O@O@O@O@O@O@O@O@O@O@O@O@O@O@OHOVO_O_", "LZL]LbLjLsL~M,M7MBMJMQMUMVMVMVMVMVMVMSMMMFM=M5MON/N}OmPIPaPpP}Q*Q1Q3Q2Q2Q2Q1Q1Q1Q1Q0Q0PGO_O_O_O_O_O_O_O_O_O_O_O_O_O^OZOTOMOCO8O+NyNiNVNCN.M]L{LZLZ", "O_O_O_O_O_O^O^O]O]O[OZOZOZOZOZOZOZOZOZO[O[O]O]O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "M9M<MIMUM_M]M^MxN=NSNbNiNnN|O)O3OBOOOWOaOmP#P<P[PePNOONqNAMuMxM]M'LKL>L/K|KkK~KtKuKxL=LxM5LnLdLeLRLML|MEMWMdMmMqMrMpMkMbMRM>M(LnLVL@L*KsK`KZKfKzKw", "JjJkJlJhJ_JWJXJ]J`JdJlJxK%KAKNKNKPKRKSKVK[KfKtL%LuN[P2Q$Q|R(R*R&QvQXQSQJQ=Q1Q[QbQkQdQOOvMbM,LmLOL?L4KXKeKeK_K[KcKlKsKyL#L-L<LJLUL[L`LaLZL]LOL7L%Kz", "O_OaOeOkOsO{P'P/P6P;P>P>P>P>P>P>P>P>P>P>P>P>P>P>P6P'OsOeO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O^O[OYOWOTOROOOMOLOJOJOMOTO[O_" }, N = { "QLQIQ>Q2Q)Q'Q#PiPMP:P/P)P%OxOpOiO]OSOMOFO=O/NyNhNmO0P'P]Q(QHQHQ^R*RTR_RjRvS&RuR|R|RyR`R(QgR$R+R+R9R<QwQYQLQCQ<Q9Q8Q:Q>QEQOQ_QpR$R5RFRVRfRuRsR`RJRL", "VzVxVvVxV~W%V~VxVsVmVeVZVPV6V+V*V)V'V&V#U{UrUdU7SiQ@O+MgL^LEL7L1L7LOLTL]LiLtLLLGL?LELXNfQLQ~R;RVRfRpSFS;S;S@SDS=S4S/S-S,S)S$R~S#S+S7SFS_SoTIU<UkUr", "O_O^OZOWOROMOHOCO?O<O:O:O:O:O:O:O:O:O:O:O:O:O:O:O?OHORO[O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O`OaObOdOeOgOhOiOjOkOkOiOeOaO_" }, RS = { "UxUzV/VLWiXQY3YOYXYaYdYbYaYZYfY`Y[YXYVYVYVYWY]YxYcW3W#W(VpVyVMXYZC[j[v[y[t].^5_a`3_C^,[lZwZdZw[4[H[]YOXiX>W~WoWnWtWsW]W4VnVfVfVUV9UzUcU_UZV%V^VsV~", "Q*Q8QTQoR?RMRZRrS-S=SHSMSPSVSUSOSBS:S6S2S/S+S)RzRIP.O@NZLHLEKkK@JeJ1IvI^IEI@IlJuL8MEN-N@N-MjMNM=M5M5MYMNMCM;M7M8M9M7M5M4M4M4M=MUMyNBNdNqO!O1OKO4O=", "OyO|OfOSO(NzNqN]NGN9N0N-N+N%M|MsMiMcM_MYMRMLMCMCMhOwPLPyRvR_S#S1SOSjSfScSaSMRcQ0OXNPMwMvN<NmO:O[OsP&OpP.PJPdPyQ-Q>QSQiQ~R6RKRXRURGR6R*R9RHR]RhSFSe" }, RE = { "PwPwQ:Q]PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwR,XB]&`5`5`5`5^_^.[U[A[4[,ZDXhW!U9TNT>TtUoVaW7WVWkWyV9V^W'WDWXWcWnX&XDXfY%Y<YDY4XnXGX&X&X&X4X>Y/Xd", 0, 0 }, RW = { "OqP$OJNvNTNTNbNhNdNcNgNlNoO%O$O+O%N{NvNpNhN[NFN!M6K@K-J[MvN;O<O:NIN3N?NONdO6OVOJOZOeOmP%P|TPZW^)^V^hWmTvRMPXOVOXP/PKOlN]M@KUIMH&GCG+G0GKGgH:I9JgM;", "PRO{P>OxP?NuMLLxLnLcL]LZLRL6K|KpKyL%L)L.L3L6LCM!LwIIKGN>O$OpOjMoLAKDK<K3K$K6L5MRNKNBMIKNI*GBG2GUGkGzFuFfFdFmFxFrFfFcFtG<G_GnH-HgILJ)JPJWJ_JOJEJhJL", "O?OROKOYOTOjP&P1P1P2P5P8P;PJPNPUPOPJPFPBP=P6P)OpOQMhN(N}ObO]O[P0P+P'P/P;PJPgPfP>P&P*PEQ(ROVF]a`<`la!YvV}TTR_Q^Q_R5RRQsPcOJMgKiJOI|IwJ/JPJqK=L4MXOK" }, LS = { "ZUZ_Y}[9[3[G[g[o[p[w[}]%]&]#]&[|]&].]5]=]G]S]i^5^{_Y_U_DbOewf-eYf6gli3j,j`iIgMf%drcYa}`O_S_&^o^R^S^a]F[z[a[I[8[/[)[#ZvZeZRZAZ0YuY[YDY3Y,Y%Y1YUZ(YR", "KrKlKfKUKEK;K6K8K=K?KAKAKBKGKLKSK]KcKfKjKoKvL#L'KwKnN,N^P4QRQqQFQVQ:P}PpPpPxPeOzNzN#MXM:M!LhLSLILBL9L(L*L&K~KyKtKnKiKhKiKlKoKsKzL#L'L(L$K}L&L6L5L=", "ObOiOoP#P6PCPJPKPIPHPHPHPIPLPQPVP]P_PaPaPbP`PZPYPgQ-O_OCMiOYO>OjNlOeP?PfQ*PhP,PNQ0QyRVR]RURVR]RVRIRGRMR=R5R0R+R'R%R!QyQrQiQaQWQMQDQ=Q9Q;Q=Q7Q&Q'P|" }, LE = { "QdQcREPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwR4WK[QZ4WvX/X9WXT~S$QvQCS#U*UJU*T5S*Q|Q7PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQ|", 0, 0 }, LW = { "<]<O<:;m:~9W807F6t6I6-5~5t5V555,5.5253515-5(4~4j4M3P2)2K22:^4&.x3>1C.V,>*{,w-h)G'P&`%|$t#T!M!H!b!g!i#]$$$9$O$e$n$r$x%&%7%E%G%B%@%A%I%`&0&c'e(l)F)V", "aFaPa,c-cMckd%csc^c_cdcncpc}d*d.d.d,d)d$cwckc[cYd.d[bp`[[9Y6X1X.WDW}X:X;X4X>X6WAUNS%PUNaMsMtN/N5N$N8N}OJOuP<PYPuQ1QHQaR#RLR{SPT(TYU)UHUZUlUaU(T:Tb", "c!c,c*cud+d9d;dDdSdXdWdRdQdIdBd>d>d@dBdHdRd_dpdvd@cSh)j9k{cVj,o?jhlko^qys>q>pLtrvlwQw_wCvqvSvavnvdvrwLwcwsw~x&x,x1x5x7x7x8x>xHxQxVxUxFx!wUveuyucuI" }, RH = { "PuPyQFQKQ:PuPLP-P'P?PMPUPYP_PbPdPgPdP0Q)SbVEWRW3U[USVKVuW&W0W8W@WEWHWIWHWHWGWGWFWFWFWFViV!V!V!V!U}UvVzWUWZVwUMSVQ^O|NiNJO$OTP#PIPlQ+QCQTQdQlQgQaQa", 0, "QfQ_QkR&RARTRXRJR%QVQ/PpPfPgPhPiPiPmQ+RPSeS=PpO:NoNpOSP*PBPTPfPtQ!Q)Q-Q0Q3Q6Q9Q;Q=Q?QAP_P)P)P*P*P*P)P/P9PJP^PhPaPQPDP?P?PFPMPUP^PfPnPvP~Q*Q7QDQJQJ" }, RK = { "J_JQILI/I9I^J,JGJ;IVI0HzHqHfH^HXHQHQI&GrF5EAFCI1M2MAK%J'IiITICI5I+I&I&I&I'I(I)I)I*I*I+J4KUKUKUKUK]KrJ%H7F[EUE>EyG=I$JbKNJkJ6IhIEI)HqHbHXHRHmIMIsIs", 0, 0 }, RA = { "SASKSkStSsSqSuT%T@ThU$U0U5U;U@UCUGUIUKU0SOQuP,MtKmKzMpNQNdNoNyO$O)O+O+O+O*O*O)O)O(O(O(NLMfMfMfMfMaMRN#O'PPR5SvU7UxV!UbUEUOUSURUMUFU>U5U+U!TRShSASA", 0, "MZMcM[MGM-LwLqM!MHMvN@N]NgNfNfNeNdNaNCM(LiN<OOOsP/P.OeOPOIOCO?O;O8O6O5O3O2O1O/O.O-O-O,O7OHOHOGOGOGOGOJOKOEO6N{NlNoNyO!O!NwNoNfN^NTNLNEN<N4N)M~M|M|" }, LH = { "T1T1T3T7T>T;TuUIUQU7TfT4SqSxS|T!T&T&SgS&QzPEMyLQKrKGK5K:K>K@KBKCKCKCKBKLKwL[OGQ4R?R^R^QvQ0Q0Q0Q0Q4Q>QNQdQ|R;RYRxS:SYSvTYU8UnV<VXVeVbVSV;V9UlTwTHTH", 0, "NmNfNSN7MrMXMGM<M>MNMjN(N7N5N3N2N1N3NXOGPMQLR)RMRKR)QXQ2Q$PyPsPoPmPnPqPnP`PGP+O_O6O(O*OEOcOdOeOeOeOeOeOeOeOeOeOfOfOfOfOiOmOqOsOqOlOdOYOOOEO3O&O#O#" }, LK = { "M@M@MAMAMAMAKnJ,HpH$G`GbGyGnGgGbGZGUGDG>GiI.L1MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAIXGwG:G:G;GtHXHXHYHYHVHNHBH2H!GnG]GMG@G5G.FFF!EqEzF8FaG3GaH'G|H8HzIFIF", 0, 0 }, LA = { "M@M<M1LxLTLbMVN^OlPyQwRURjRnRqRsRuR|SPT>TzU-T`T)SrSfScSkSrSwS|T#T&T(T'TDTqUFVFV@UxU`UaU`UTUTUTUTUSUQUMUGU?U4U'TuTcTNT:T*SfS7R`R+QYQ4P|PyQ'Q0Q1Q.Q.", 0, "P=PBPPPeP~Q5Q2Q*Q'Q&Q!PxPrPsPsPsPtPrPZP#O&N#MJM9MFMmN<N^NjNrNxN|O!N~N|N}O%O3OCOnP6PBP@O}OZOYOXOXOXOXOXOXOXOXOXOXOXOXOXOVOTOROQOROTOWO[OaOeOqP$P,P," }, RT = { "TUToSkS2Q>Q<QNQ?P|PePWPQPQPNPIPDPDPEPGPHPIPGP9OZOxTAT2TmTfSqShR6PuO;O6O2O,O?PDRASgTeUQV1VzWgX6XHXMXTX!X4XEXTXdX{Y6YOYjZ%Z>ZXZhZ`ZEZ!YaYhYpZK[-[P],", 0, 0 }, LT = { "Q6PuP&QFPuP1OGNiNLNINMNZN^NiNqN{O'O+O,O)O!O!O3OUP:OhLgL0L/KFK&KdKBL7LtM1M5L>K[L,LuMYN#NMNuO!NfN`NhNFN8NQNSNSNRNHN9N3N:NHN[NrO0OKOaOlOpOhO_O`OzO|NN", 0, 0 } },
			roll = 0, drop = "RNRPRVRaRlRzS*S7SCSMSTSXS[SgSmSrSxS|S~T$T&T)T-T2T9T@THTPTVT]TcTiTnTrTsTsTsTsTsTsTsTsTsTJT!T!T!T!T!T!T!T!T!T!T!T!T!T!T!T!T!T!T!T!T!T!T!T!T!SZRsRNRN", ahead = "O_O]OWONODO8O,N}NqNgN^NXNVNVNVNVNVNXNlO3OdP@P|QXR0RXRrRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRvRsRmRfR^RSRIR>R2R&QwQkQ`QUQKQCQ<Q6Q3Q2Q2Q2Q2Q2Q2", side = "O_OcOoP#P8PQPlQ)QBQWQiQuQyQyQyQyQyQxQpQ`QJQ2PtPZPBP/P!OzOwOuOrOpOnOlOjOiOgOfOdOcObOaOaO`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", yaw = 0, } },
	},
	heavy = { id = "SpearHeavyOverTheRim", type = "thrust", f = { 37, 4, 34 }, pause = 20, zone = "low", lunge = 1.6, gap = 3, fastest = 1.267,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,25,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,72,73,74,75},
			pose = { R = { "O_O`OcOfOkOqOwO~P'P,P1P6P9P:P;P;P;P;P;P;P;P;P;P;P;P;P;P;P;P<P<P8P$OaO=O!NtNpNmNkNkNkNkNkNkNkNkNkNkNlNmNoNrNvNzN~O&O+O1O6O;OAOFOKOOOSOWO]O_O_O_", "LZLZL]LbLiLrL|M*M5M?MJMSM[MbMeMgMgMgMgMgMgMgMgMgMgMgMdM^MTMJM>M8MIMiN1NON[N_NaNbNbNbNbNaNaNaNaNaN`N_N[NUNONFN<N2N&MwMjM]MOMCM7M+L}LtLkL_L[LZLZ", "O_O_O_O_O_O^O^O]O[OZOYOWOVOUOUOUOUOUOUOUOUOUOUOUOUOUOUOVOWOXOYO[O^O_O_O`O`O`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "M&M*M3M@MPMcMxN/NEN[NsO,O>OLOUO]OdOjOoOtOxO{O~P#P(P2P6P<PBPIPQPZP[PYP`PTOwOOOVOlOQOCO@O=O;O7O3O0O)N}NtNlNcNZNQNHN>N4N+N!MzN&MmMjMhMgMgMiMjMkMj", "JxJzJ{J|J}K!K*K%K%K(K.K7KAKKKUK^KfKlKrKwK{K~L#L%L(L)L(L'L$K~KzKuKxL'L(LIM*M~NBN@NNNUNVNTNRNPNMNKNINFNAN9N0N&MwMkM_MQMCM5M6M-LgLXLLLAL8L-L*L)L*", 0 }, N = { "QZQVQNQAQ1P|PhPRP=P(OpO[OKO?O8O2O-O)O%N~N{NyNwNuNqNjNgNcN^NXNRNNN_NyO1OMP%PFPCP4PHPSPUPWPYP[P_PbPgPmPsPxP{Q!Q&Q*Q-Q0Q4Q6Q6Q+Q8Q6Q4Q2Q/Q*Q(Q'Q(", "VlVkViVgVdVaVWVYVWVRVKVAV7V-V$UyUsUmUhUcU_U[UYUWUUUTUUUVUXU[U`U`UCTpTGSgS!R/QkQlQ_QXQWQXQZQ]Q`QbQdQgQoQ{R,R>RQRgR}S7SOSiStT+TVTnU'U:UIU`UeUgUf", 0 }, RS = { "O#NcNAN&MuN,MYNSNSN[O.O8O=O>O>O>O>O>O>O>O>O>O>O>O>O>O>O>O9O=OLOZOcOdOUO?O[N+N@N_NmNwN|O(O,O/O1O6OCOUOdOiOlOnOoOnOkOgObOYOoODOTOMOJOKOPO[O_O^OY", "U4U;U5U*U%U>TjVmWaXiZ<[V]1]G]]]u^2^K^`^q^~_+_2_7_<_<_;_9_5_7_?_A_)^H]2YtZ.X/W*X+W0VVV;UtUiUcUaU[UBTsTKT/SwSeSVSKSFSHSPS_ReS)TITgU'UBUWUrUwUxUr", "UMUGUQUdU{V.W)W<X=YFZf],]d]j]p]w]~^(^,^/^2^4^5^6^5^.^)^%]|]v]o]n^>^z]`[EYoZS[2Z}[/[9[:[@[C[H[L[O[V[Z[^[X[I[5Z|ZfZPZ<Z'YnZnZ9XiX<WlW?VuV:V)U}U{" }, RE = { "X]XkY6YjZ6ZFZ<Y1W`UnSQQXPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwREU#WAW&X0W7X6XjX~Y4Y7Y5Y.Y)Y4YTZ!ZHZm[4[V[t](],[~[j[m[<ZsZNZ&YWY0XOX<X2X5", 0, 0 }, RW = { "LPLFL'KXK*JUK'JLK.KrLHLNL6KnK!I[GtF,DZCMB^B(A`AEA,A.A6A@ALA[AlA}B%CdI)J/CNC}CsC3CZC}DBD~E7EJEZElF)FHFaFkFgF]FPFEF>F@FLFcGfGuGlH<HlI?IlJUJoK#K*", "LnM(MEMnNEO=O6P{QKR>SuU`VTVrW6WRWbWdW[WOWAW5W+W#VxVzV~W&W-W4W=WGWRW{WRUfUYSVT6U@U3U'TzToTkTgTdTdTdT^TKT,SaS/RUQzQBPmP?OpO+N+NRN4M{MoMiMeM`MVMJ", "O3O2O,O(O-OMOMPCPCP@PAPSPqQ:R(SKU5W$XVYhZ][9[b]!]>];]3]'[v[f[S[@[9YPS}RWYmY)Y=Z2Y^Y1XaWnWNW4V|VfVEUyUSU8U#TjTISuS.R0Q'P$NvMgN3N'N*N6NFN`NgNjNh" }, LS = { "[?[O[gZxZKZDZzZ[Zj[([5Z|ZIYvYGY%XfXMX5WzWeWRWDW9W+V|VyVtVmVdVXV]WoX9XaXM^:]=]6]0]8];]8]8]:]>]C]G]K]L]L]K]K]K]J]I]G]D]>]7]K[|[n[$Z@Y}YnYtY}Z)Z4", "K{K{KyKjKpL$L*LiM9MaN-N_O0OBO>O<O;OAODOEOCOAOBOBO?O4O/O)O!NxNoNiNnNfN_M@K:JmJgJqJiJfJgJlJoJrJuJwJtJoJjJiJkJnJrJvJ|K%K,K4K2KEKQK]KjKtK{L)L-L/L0", "PePbPbPuPrPdPbP'OZO8NoNAMrMaMgMiMjMcM^MZMXMVMPMKMAM2M-M'M!LyLtLjLTLKL@MJO<OgOuOmO|P(P+P1P3P5P7P;PDPPP[PcPhPkPmPnPoPoPnPmP{PgP]PVPOPJPHPIPKPOPT" }, LE = { "PwPwPwR2S,S`SVT`U8UUU|VxX<Y1Y^Z$ZCZd[$[<[P[b[q[|]-]3]5]7];]@]G]E[U[&ZSY;PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQXR4RKRRR<R-QzQj", 0, 0 }, LW = { "OZOSOVObO|PXQ3S.TlVDWvXxY&XYWwWNW3W+V~VpVcVXVWVVVVVQVLVEV;V,UxU{W>XSYmY9VdZO_{_1^r^W^@]m]U]B]0[}[m[Y[6Z`YvX{WvVmUhTkSzS7S[R8Q`Q]QSQ:P~PUPJPCP?", "PePJPJR2SNTTTzV:V]VcVSV,U[UBU8U0U&TyTmTbTVTMTFTAT8T,T(T#SzSrSiSgT6THTCUAV}X]WlWoWlWhWdW]W[W[W]W[WTWHW@W<W<W;W6W+VxVaVDV#V;UJTcT~U0U!TgT*SlSTS@", "O=OGOFNkN5MILkJOH`FyE8D%CnD=E/EbF)F3FBFUFjFzF|F~G$G-G5GAGSGlH,H)EwD5BMCOFUBd>3>|?9?R?j@;@R@f@xA+A9ALAnBEC1D0E;FJGXH`I[JNI~K_LMLELHLdM%MYMlMyN&" }, RH = { "OcO^OQO|OzO^NzN<N+N*NGO-OEO7O2O0O0O1O1O1O2O2O3O4O'NoNPMaL$L3LALJLAL*KjKMK9K-K!JwJtJtJtJ[JUKDLPP6R)R`R`R_R^R[RXRURQRLRFR?R8R0R(Q|QtQlQdQWQTQSQS", 0, "QhQgQ_QhQyR1RBRVRoR~S%S!R_R0QpQfQfQfQgQgQgQgQhQhQbQYQoRARcR~S8SHSISAS3S%S!S$S&S)S+S,S-S0S,RmR<R,Q]Q>QAQDQGQIQLQNQPQRQTQUQVQWQXQXQYQYQYQZQZQZQZ" }, RK = { "KjKqK}JuJiK7LDMAMAM#L)J?IDIGIFIFIEIEIDICIAI@I>I;I[J2JHK%MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAHQFZF8F=FDFOF]FlF}G3GHG_GvH1HIHcH{I5IKI_I}J(J+J+", 0, 0 }, RA = { "SOSLSKSjSfSLR~RGQwQUQFQAQZQwR)R/R/R/R0R0R1R2R3R4R;RDR;QwQ4Q*P}P{QBQ}RaS9SWShSvT#T(T(T(T.T/TwUqV}V|VoViV_VQVBV1U{UgUQU;U%TlTVTAT-SwSfSVS@S:S8S8", 0, "MUMVMaMYMJM8M*LyLeLXLTLVLyMJMhMrMrMrMrMrMqMqMqMpMvM~MjM?M;L|LeLSLOL[LtM3M@MEMJMLMMMLMKMUMZMJMJM(MYM{MyMvMsMpMnMlMjMiMhMgMgMgMgMhMhMiMjMkMkMkMk" }, LH = { "THTDT6SzSSRxQxRKS*SoS<R%QuQmQkQjQjQjQjQkQkQkQlQlQnQpQcQNQNR!RkSaTbUHUdVBW>WiX-XEXOXOXOXOXNXNXNXNXNXLXEX<X.W{WhWQW8W[WoWtWiWNW&VPUwUBTqTSTKTHTH", 0, "O#O$N|NiNNN/MmM3LHKOK.K7K?KCKDKCKCKCKCKBKBKAK@K?K=K8K3JVJRJ`K$K`L[MnN`O#O,O/O2O5O7O9O<O@OAOCOEOFOHOHOGODO?O9O3O,O%NwNmNdN^N[N_NfNpNyN~O#O$O$O$" }, LK = { "IFILI_J#JWKOM,L4K>JYK`MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMALzKlK8JmJQJDJDJEJFJFJGJGJHJHJJJNJUJ`JlJ{K/KDJUIjI&HJH!GjGjG}HDHxI:ICIFIF", 0, 0 }, LA = { "Q.Q,Q%PvP`P;OWNpMYKhJHJ-J;JDJFJGJGJGJFJFJEJDJCJBJ@J;JIJ(JNJ6IcI;IEJ,KUL=L[LjLsLyL{L{L{LzLzLyLyLyLxLxLyLyLzL{L{LzLyM.MSN)NeOFP%PXQ!Q7Q8Q1Q/Q.Q.", 0, "P,P,P2PDP_Q%QMQ{RJRmS>SjShSgSgShShShShSiSiSiSjSkSlSoSxTSTVT8SYRhQePhP1OuOiOeOaO_O]O]O[OZOYOYOXOXOXOXOXOYOZO^OaOeOjOjOkOmOqOvO|P#P&P'P(P+P,P,P," }, RT = { "PBOsO@NbM{M+LDK?JeJ&IAH8GmGcGNG7G!FmF[FMF@F6F.F(E~E|E|E|ExE~F4FFFSG,HIJ#J;LMLhL=LOL[LdLjLjLhLdL^LULNLGLGLSLiM'MCM^MqN#N0N&NzO+OCOYOjOvP'P,P2P8", 0, 0 }, LT = { "RpS2S6QAP!NpN8LkL3KlKKK0J{JxK$K,K0K.K,K)K'K%K!J|JvJlJiJfJbJ_J[JVJWJhJyLAOwQ7PPQ1PwPiPeP_P[PWPRPJP8O~OjO^OXOWOXO[O`OgOqP!O-PHPnP?P#P)P9PkQ!Q4Q@", 0, 0 } },
			roll = 0, drop = "RNRJR?R.QuQZQ?Q!PcPGP/OxOiOaO_O_O`O`OaObOcOdOfOhOmOwO{P!P'P,P2PEQ3RFSeTuU]V'VIVcVoVoVoVoVoVoVoVoVoVmVfVZVKV9V%UkURU8TzT_TCT(SkSRS;S'RrRWRPRNRN", ahead = "O_O_O^O[OWOROMOFO@O:O4O.O)O%O#O!O!O!O!O!O!O!O!O!O!O!O/OLOxPOQ+QcR9RdS$S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.S.", side = "O_O_OcOoP#P:PTPqQ2QPQmR*RARRR_RcRcRcRcRcRcRcRcRcRcRcRZRHR.QkQHQ&PcPHP6P.P,P+P*P(P'P&P$P!O~O}O|O|O{OzOyOyOxOwOwOvOvOuOuOuOtOtOtOtOsOsOsOsOsOsOs", yaw = 0, } },
	skill = { id = "SpearCriticalPin", type = "thrust", f = { 42, 5, 46 }, pause = 22, zone = "mid", lunge = 0.61, gap = 3, fastest = 1.417,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,21,23,25,27,28,29,30,31,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,58,61,64,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83,84,85,86,87,88,89,90,91,92,93},
			pose = { R = { "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_OZOROGO<O2O-O,O,O,O,O,O,O,O,O,O,O,O,O,O,O,O,O,O,O,O,O,O6OUOiOiOiOhOhOgOfOeOdOdOcObOaO`O`O_O_O_O_", "LZLYLWLVLVLWLYL]LbLgLlLrLxL~M&M,M1M5M6M6M6M6M6M6M6M6M6M6M6M5M0M&LuLeLgL~MDMmN6NQNYN^NaNbNbNbNbNaNaNaNaNaNaNaNaNaNaNaNaNaNaNDMHLoLlLjLgLeLcLbL`L_L^L]L]L[L[LZLZLZLZLZ", "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "MPMUM[MbMiMqM{N)N5NDNKNSNZN`NdNjNoNtNxN|O'O0O;OHOOOVO_OfOvO~P'P-P3P=PDPAPMO}OlOUN_MqM@L}LwLtLmLiLdL`L[LQLKLGLBLCL9L3L+K~KuL#LwM7M2M.M+M*M*M+M-M.M/M!L{LwLsLqLoLmLmLz", "LRLPLFL6K}KcKEK%J`JAIqI?HoHBG|GqGqGpGqGqGrGsGuGvGvGuGsGqGiGdG]GVGMGBG>GaI=JhLGMNMxN(O[OfOlOvOuOzO~P$P'P-P.P+P'P+P#O}OzOwOfO8LpK?K:K9K;K?KEKKKUKaKjKxK}L&L*L-L.L.L,L,", 0 }, N = { "Q:Q7Q3Q.Q)Q#PxPpPgP[PVPOPJPGPCP?P;P8P5P2P+P$OyOpOjOeO_OXOLOGOBO>O9O2O0O8O7OcOvP-PnQHQmR(R,R.R4R7R;R>RARHRMRPRTRSRZR`RfRmRtRdQkQFQJQMQOQQQQQQQPQPQOQZQ_QcQfQhQjQlQlQb", "UAUCUNU`UxV7VWVzWAWcX5XBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBWoU{T!RdR7R&PYPNPIP?P@P<P9P5P3P-P,P/P3P/P7P9P<P>POQ5T>V8V@VCVCVAV>V9V1V(V!UrUoUiUfUcUbUbUeUe", 0 }, RS = { "OROBO.NvNPN*MwN8O)P/P6P8P8P5P2P0P.P,P+P*P'P&P%P%P%P$P$P$P$P$P$P$P$P&P)O}L,JgKnLqMtN6O%OlP8P0P)O|OqOiObOUOWOjO~P/P>PRPlQ/QWR1RvSeTBTmU.U2U;UEUTU^ToR~QoQYQNQFQ@Q5Q1R,", "U9U9U9U9UFU_V1VlWrYQZr[F[b[z]/].],]/]0]0],]%[x[o[k[g[d[b[`[a[`[j[r[[[;ZIWSUkV=VrW9VsVFV9VTV?U}UyUzUzUsUaUTUIU=U5U.U/U5UZV$VVW0WMWZW_W^WRWCW1VvVXV2U_U2U6U:UEUKUPU[Vc", "UqUrUoUgUXUAU)ToTcUOV.V?V9V@VFVCVBVGVMVRV^ViVsVzV~W#W%W&W&W%W!W'W(VjVGV1TWTgV:WpXCX6WcW(ViVDVTVNVIVGVIVcVxW3WQWcWwX*X7X-WzW`W>VgV*USU)ThTPT?T5T3T@TTTNTRTGTAT8T2T,T`" }, RE = { "YhYuYvYlYWY1X8VoTaRKQ4PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwSMYeYDY%XkY>XnY$Y7XvYKYNYOYNYKYBY<YMYuZ4ZPZk[&ZKYQX'V3T<RdQ]PwPwPwPwPwPwR*TGUXUaUgUeUeUbURT<", 0, 0 }, RW = { "IaIXIiJ1JfKLLFMFNHO9OiO|P+P/P0P0P(OvOhO[OFO6O*N~N{NyNxNyO#O*O1O!NuODOkOtPtKrH.DWCzD<DIDgD{E]E)E-E5EEEZF,F<F,EjEXEGE?E=FEGkIKJ{L-M!M_N2N)MvMeMRMGM(LYLOLPLHLDL=L=LALV", "LrLoLmLoLyM0MHMvN~PLQUR$R2R@RHRFRHRRR_RjS&S?SWSmSvS|T#T$SzSqSeS[SKRzR{QJMaLzL1M<N!MZMLM7M!L3L,KlKNK2JuJ2IfI]IdIlItJ'J<JhKMLfNUPTR2S8SvSrSpSnS|T#S=QoPlPQPLPFPGP?PCQ1", "MjMcMlN%NFNmO6OTO[O@NyNeNYNRNNNONRNVNYN]NaNeNgNiNiNiNiNhNeNbN`NkNtNeNON|PkNxKCG|F>FgFSFoG/H3GNGiH$H9HKHnHsH_H<H)GuGnGqI*J^LEMqNjO6O?O:O@OJOUOaOhOtOzOqOmOmOlOmOlOlOr" }, LS = { "Z)Y~YlYTY>Y1Y5YQYzYzY*WiV^UuUGU0U4UEUZUwVeWaX]YDYWY[YRY:XDWlW2V]UpTLSxVUYGYCYSYeZNZWZoZpZmZEZiZgZeZcZaZZZUZTZZZVZfZlZrZnZ7XxViTPS'RgS,SsU%VHW|Y:YtY~YsYzZ$Z,Z5Z=ZKZI", "KuKkKcK^K[K[K[K^KfKuL:LpMAMUMZM=L{LeLKL3KgKCK(JsJlJdJYJOJ=J6J0J<JGJUJuJ(IBI#HsHhHdHnH}I(I*I:I:ICIKISI[IqJ&J5J=JDJCJGJNJaK'KOKrL*L3L.K~KqKcKYK_KvL+L+L!L,L9LFLSLcM'MU", "PkPbPVPIP9P(OsO^OCN~NHM]LwLPL:LULtM&M9MJMaMoMpMeM[MSMKMCM,LzLhLCK|KRJIKRLPM)MLMmN(N0N3N=NLNLN[NbNhNnNsO&O4OBOLOMOVO[O[OQO4NpNTNCN6M|McMPMlN-NANBNGN_N~O-O6O>OFOLO?O%" }, LE = { "Q@QCQPQcQtR#Q}QiQLQbS#U1W.XEY5Y2XpXLX%WXV_U^TaSySfSbSmT*U#UWV2VWWBXXXuTvPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQ8R7T.VGX!XNX5WBV%TYS-Q|Q[Q~RURZRVRRRRROR'Q<", 0, 0 }, LW = { "PTP]PlQ$Q<QSQbQcQ]QmRMS^TFTHT7SDRTQzQ<P`ObO,NrNnNnNoNpNrN~O3ORO|PXR+T_T5SkRvPxLjLDLvJRJ:IpJ<J9JVJqK,KAKqL)L'KsKeKXKJK;K7KcLaN<P7QsRjS0S3QvP^OjO@O%NgNRNFN>N6N+M}MpMq", "SzT/TJTfT}U-U+TtTVTfUMV1V?V/UuUmUmUoUfUQTzT'S$R-QqQiQsR2S2SeT7TsU6UDUkUbUVV/W6WpW2V~U]U4TfTRTLTGTAT<T7T+T(T+T+T$T'T$S|T%T<TiULV*VMV]VcVfV<U;SNQHO|OSOiOOO7NxNUN/M6L1", "M`MSM=M!LbLIL<LDLULAKIJ!I1I3IKJFK6KlLLM(N$N]N|O1O6O7O4O.NsN_N>MnM5KgH}IRJ%JiLPPHPiP:R5R>RQR)R)QmQVQCQ2PlP[P^PjPrP{Q'Q0Q5PvP5NxM5K_JiJDJ@KcM/N@O.OVOaO]OaOdOfOhOhOhOl" }, RH = { "OcOmP)PTQNR+R^S4RzR[RCR@RbSKT6TnU:UTU^U^U]U[UZUYUYUYUXUXUXUQThSDQMN>K6IuI|JKJYJaJaJZJTJQJ=J.J!K3MVP-PlPdP_P[PZPZPZPkQ9QsRUS@SmSiSZSLS@S4S(R{RqRhR`R~R}RhRBQpQ:PaP.Oc", 0, "QhQjQrQuR=S'T0UIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUGTrTNTDT@T>T=T=T5T#SCReR:QoQoQoQpQrQsQtQyR)R:RNRpRqR`RTRKRCR<R6R0R+R'R$R5R>RAR=R5R*Q{QqQh" }, RK = { "KjKVK&J1HBGCFqFhF~GFGeGaG$EdD+ByB3AjA[AYATAQAMAKAIAHAGAGAEAJB.CaF;JeMAMAMAMAMAMAMAMAMAMAMAMAMAMAJxGPFjFqFwFzF|F}F}FoFJE{EOE7F&FrG3GOGkH(H@HWHnI$I6HYHDHDHXI!IWJ;K$Kj", 0, 0 }, RA = { "SOSXSmT3TdThT4RyR~S%S-S?S_T8U)UeV+V=VDVGVLVPVTVWVYVZV[V]V_V_VWVBV0VlVYUkU8T{T]TJTFTJTNTPTUTYT[UiW3WmWuWvWvWuWuWtWtWpWeWPW4VITjStShS[SOSCS8S.S$RxRpRuS#S3SFSWScSfS`SO", 0, "MUMSMLMJM.LSKhK'JvJfJYJWJiK4KbL+LHL[LcLbLbLaL`L`L`L_L_L_L_LYL'K0J6J(KZLVLWL?LRLdLkLpLuLwM&M3MBM*LlL{MGMGMGMFMDMCMBM=M3M(L{LpM.MFMIMMMOMRMTMUMWMXMYMPMHM@M;M:M>MEMMMU" }, LH = { "THTPTfU(UPV!VUW.WWWUV@V<VrXRZ4[5[`[g[Z[Q[V[Z[_[c[d[e[g[h[i[j[`[q]9]f]`[xZ)Y(Y%XbXYXaXkXqXtXwXyX{X}Y!Y$Y(Y*Y,Y-Y-Y-Y%XjX=WRWNV_V)V$U}UyUsUSUVV/V'U[U)TZTTTPTMTKTJTITI", 0, "O#O!N|NkN?MSLRKHJMIzIwItItItItItItItItItItItItItItItItItItItItItItItItItKMMAN=NgNqNuNxNyNzNzNzN{N{N{N{N|N}N~O!O#O$O&O(O+O.NsN,MfMfMfMfMhMpM|N)N>NZNtO#O$O%O&O&O&O&O&" }, LK = { "IFI9HsHDGsGOGBGWH>IaL8MAMAKaIJGPEzDpD7D3D0D-D*D(D'D&D%D%D$CxC#B8B}DOFJHRJ=JhJ(JJJUJHJ9J-J$IzIsIlIfIaI[IOIGIBIAI@I@IXJ@KTMAMAMAMAMAMAMAMAMAL@J0I!HSHXI&I0I8I?ICIFIGIG", 0, 0 }, LA = { "Q.Q3QBQPQRQ>PgOiNOM#K;IlI>I{K2LSMtO'OtP(P(P(P(P(P(P(P(P(P(P0Q/QAP)N/LCK%J`KLL@LCLBLGLMLSLXL^LcLgLkLoLrLzM!M&M'M'M'LtLGK_JYJ2J*I}IuIlIcJ%J{LON.OLPOQ,Q:Q6Q2Q0Q.Q-Q-Q-", 0, "P,P,P-P5PKPhQ!Q*Q$Q/R*R.QbPEO&N8MtMoMxN#M|MxMuMrMqMpMoMnMmMmMtMgMJM(M-MfO?OmOfOgOgOeOdOcOcObObObOaOaOaO`O`O`O_O_O_O`ObOeOjOrP>P_P`PaPbPcPfP^PLPCP;P1P,P,P+P+P*P*P*P*" }, RT = { "PQPEP<P4OtOKN{NRMRL3JOIxIlIXIJIMILIBI6I+HrH_HNHCH@H@HBHGH[HkH}I#I1IxJ+KPMLM@L}LgLZM'M%M/LxMTMdN!N;NSNlONP#PGPaPnP{Q'Q1Q:QEQOQVQ]QNQ<Q-Q(Q%Q!PqPlQ5QUQSQBQ.PyPePRP@O|", 0, 0 }, LT = { "P]PLP.OiOFO,N|O#O1NlMbL9K3JbJHK,KyLWM;M|O5PMQbRfS(S6S1RxR%QPPxP:OkO:MeN;O1O/O5O:OWOFP'O|OyOsOwOwOwOwOwOwOuOuOvP$OzO{O|P'PRQ&QCQCQ'PPOuONP(Q7S%U$VGVeVCVVVkW(WJWrXtZ0", 0, 0 } },
			roll = 0, drop = "RNRXRtSBS{TaUMV@W6X,X}YlZR[1[`]!]0]4]9]=]D]K]Q]V]X]Z]]]^]a]a]b]c]c]b]?[TZVYSX^X'WwW~X*X.X.X.X.X.X.X.X.X.X.X.X.X.X.X.X.X.X.WqV7U*TiTMT3SySdSPS?S/S!RsRiRaRYRTRQRORNRN", ahead = "O_O_O_O[OQOBO/NuN[N@N$MeMIM0LvLcLSLILFLFLFLFLFLFLFLFLFLFLFLHL]M%MWN6NtOSP-PXPtP|P}Q!Q$Q%Q&Q(Q)Q*Q+Q,Q-Q/Q1Q2Q2Q2Q2Q.Q!PpP^PNPBP>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>", side = "O_O_O_OcOoP$P<PXPxQ<Q`R%RGRgS&S>SPS]SaSaSaSaSaSaSaSaSaSaSaS`SOS2RhR:QgQ7PkPIP5P0P/P/P.P.P.P.P-P-P-P-P-P-P,P+P+P*P*P)P(P&P$P#O~O}O|O{OzOzOyOxOwOvOvOuOuOtOtOsOsOsOsOs", yaw = 0, } },
}
]==] })
table.insert(NEW, { path = "ReplicatedStorage.WeaponStyles.Longsword", source = [=[
-- Elysium: the Longsword's own way to fight (light chain, heavy, critical), cut out of the approved films.
-- Made by tools/animlab/styles_bake.py: do not edit. Movesets lays it over the moveset of the same name.
return {
	guard = { R = { 0, -12, 0 }, W = { -20.1, -12.5, -0 }, N = { 15, 22.5, 0 }, RS = { 106.3, 35.3, -10.5 }, RT = { -9.4, -0, -0 }, RE = { 31.3, 0, 0 }, RW = { -51.1, 4.4, 2.7 }, LS = { 89.6, -39.4, 11.8 }, LT = { 3.5, 0, 0 }, LE = { 11.6, 0, 0 }, LW = { -15.2, 0.6, -0 }, RH = { 9.4, -0, 8.5 }, RK = { -49, -0, 0 }, RA = { 39.5, -0, -8.4 }, LH = { 43.4, -0, -6.3 }, LK = { -51.7, 0, 0 }, LA = { 8.1, 0, 4.5 } },
	light = {
		{ id = "LongswordWrathCut", type = "slash", f = { 30, 4, 9 }, pause = 18, zone = "head", lunge = 1.45, gap = 3, fastest = 1.111,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,18,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43},
			pose = { R = { "O_O`ObOfOjOoOsOvOyO{O{O{O{O{O{O{O{O{O{O{O{O{OxOoOdOUOGO<O5O2O/O-O+O+O+O,O,O,O,O,O,", "NBN@N<N6N0N)N$M~N!N'N0N7N:N:N:N:N:N:N9N6N2N,N1NKNtOGOzPJPnQ.QLQfQvQwQpQiQcQ_Q[QZQZ", "O_O_O_O_O^O^O]OZOYOXOWOWOWOWOWOWOWOWOWOWOWOXOYO[O^O`ObOcOdOdOcOcObObOaO`O`O_O_O_O_" }, W = { "MMMXMjN$N?NZNuO7ODOWOeOoOxO~P%P'P!OzOzO~P)P5PDPiPxQ!QQQ.Q/POPKO(N5N2N3N6N<NDNKNRNY", "N=N6N!MXM.L]L,KaK3JwJwJ}K#K%K%K%K$J~J|JwJrJhJdJiK!KXL2MVNDQBR#QpQ}RTS!S@SQS]SgSoSw", "O_ObOkOxP+P<PMP]PiPpPqPqPqPqPqPqPqPqPqPqPqPqPqPpPiP`PRP>P!O`O_O_O_O_O_O_O_O_O_O_O_" }, N = { "Q<Q4Q&PnPVP>P'OjO]OMOCO<O5O0O-O,O0O3O3O0O*N~NvNbN`NeNKNoNsOEOJPOQ/Q1Q1Q.Q*Q$P{PvPr", "R+R6RSS*ScTEU(U`V:VXVZVUVRVPVPVPVQVSVVVZV`ViVaV=UYTPSFQXPJMALBL2KmK3JjJNJ>J4J+J#Iy", "O_O]OWOOOEO;O1O(N~NzNyNyNyNyNyNyNyNyNyNyNyNyNyNzN~O&O.O:OKO^O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "[5[$[M[;ZFZMZx[{[t[d[a[e[h[h[h[k[}]*]*]%[w[[[a[J[0ZpVpX2YyZ7Z8Z5[%YxYyZ8ZfZqZhZ[ZR", "SOSRSTSDR~RgR_RLRYRWR]RbReRgRhRjRnRtRyS%S0S:S<SNS-ReQ{RtSaSJS3S<S8S<S=S7S!RrRtRvRt", "NQNYNcN}OLOnP#P@P5P9P8P8P;P?PCPHPYPdPgPgPdPcPkPcQ3QeRYQXPdPsQ'PvPtPkPePfPxQ$P|PvPw" }, RE = { "S'S:RjS4T)S`R_PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQ#U5S|RgQbPwPwPwR9RFR2QVQHQaQ{R2", 0, 0 }, RW = { "J+IoIlI_IcItJ'JWIHG^F~FyFuF{G'G0G<G3G.G,G0G0G0GwHWIDCVEXF^G[FCF9F`EPE^F%FgF}FyG!G.", "P.OzOkN|MbLSKKL'J7IhIeIdIgIlIqIuJ!J#J#J!I}IzJ'IhJ%J-GUH3H|JfJQJtK6K*K3K@KWK`K^KhL%", "OzOqOgO1N=MdM?MyL<JCI`IXIUI_IjIvJ)I}IwIuIxIxI{J_KIL5E`GqI)JhI8I:IyHDHYI5J9JXJRJaK$" }, LS = { "YFYFYMY8Y?YTZ4[r]8]9]([r[c[Q[C[M[O[V[][AZ9ZCZX[4[yZnYKYyZ<YVYNYQZ;Z,Y{YpYPYNYSY2Y0", "KDK<KBK8K2K:KCK1K:KEKGKDK@K=K:K6K.K*K(K*K=K?KEKIK;KOKjL6L]KUJiJdJUJKJFJBJAJ=J9J=J>", "PyPyPlPnPlP]PLPWPOP?P7P6P5P3P1P0P+P'P$O|OfOaOVOOOZOEO*N^N4O9P$P&P1P8P:P;P:P<P<P5P2" }, LE = { "PwP~Q'QgR-RKRIPwPwPwPwPwPwP}Q(PwPwPwPwQ<RSRMRMR6QGRxTKTGTDQ|Q#PwPwPwPwPwQ3Q5Q+QCQ4", 0, 0 }, LW = { "N!MqMSLkKfJ(G{FME#DAD8D:D=D?D?DBD>D;D<D7D'D3D;DWERF*F_E/CnD4DGDlDsDCCjC/B8AWA8@{A$", "OeOtPQQ9PTPXPJOeOzP$P,P5P@PFPHPLPGPFPHPEP<PDPDP>P6PDPQPQOlPvR&RKRjR}S2SBSDSKSOS1S)", "O_O^O_OqOxP7P]OlQ*S;TOT{U?UOUXUTUZUiUjUyVkV6UYT/QuQ^QDTPWSWHWmW1W6X=YJZV]'^!^I_%_#" }, RH = { "PaQ9Q[QtR#R$QvQ`QMQAQ2Q'Q$Q%Q&Q'Q,Q/P~Q/RjTwVHV_UJUWUDUTV*VHVaVrV|V}VwVlVaVVVOVLVL", 0, "PWPkQ.QQQoQ{QsQPPxPCOtOTOJOJOJOIOIOIOPP'PwQ)P4O=NsN]NiO;OgP8PmQEQuR9RORaRnRxR~S#S#" }, RK = { "J@I2H_HNHWHqI2ILIGI:I<IBICI@I>I;I2I*I/HJFpF#F_HtLmMAMALcK`J{JAItIZIWIgI}J6JIJWJ]J]", 0, 0 }, RA = { "SzT8T6T#SdSKSASKSkT'T5T:T<T=T?T@TETITRTtTQS&P}NcL<JnKkM)M^N&NGN_NkNhN[NLN>N2N*N'N'", 0, "NgNUN:MyMcMYMcN%NXO-OWOuP#P#P#P#P#P#OzOHNeNvOTOsP.P8P4OuO]OGO2N|NkN^NQNEN:N2N,N)N)" }, LH = { "TDTAT6T#S_SASSScSqS~T)T&SuS]S_SaSgSkSgSNR{R/Q3P4O2N7MOMDMeMtM~M}MoMKN9OcQ4RLS<SOSO", 0, "N|NsNWN0MaM.L^LJLMLeM/M^N/NGNGNGNENDNIN]O!OQP$PBPNPKPCP;P=PEPOP[PlQ$Q6Q-P^OoO$NfNf" }, LK = { "J%J&J+J;J`J~JPJ(IZI5H{HvI(IMIJIHI>I6I(HjHUH[I&IjJiKwLyM0L[L@L+L$L3LeK9I?GfFpF]FpFp", 0, 0 }, LA = { "PSPTPUPQPCP.P'P,PAP_P}Q;QLQNQOQPQTQWQkRCS/SvTMTnT|TyTkToU(U6UDUMUOUCUsV:V?V!UKU,U,", 0, "P/P7PLPmQ8QgR)R4R-QvQYQ9PwPhPiPiPiPiPfPYPAOxOIO$NqNrN}O*O*O%N|NtNhNWN@NCNpO`PDP[P[" }, RT = { "N]NdNaO>P&P*OYM?NENtO$N}NwNhNVNFN)N,N5NCNTNvNtNyNiNnRiQ.OzM$MLN!LnM.L%JaHuGlGAFwF8", 0, 0 }, LT = { "P%P.OVNhO3NcN-OkN[NgO.OGObOmOpP.P7P>PEP%O!OOO]OQOIN9L|LUL#MUOoOLP;P#OpOaO4O'O.NkNr", 0, 0 } },
			roll = "N`N]NYNVNSNQNONMNKNJNININHNHNHNHNHNHNHNHNHNHNHNHNININHNHM0KTImI<I<I;I2HtHHGnG,F@EN", drop = "R:R:R;R=R?RBRDRGRJRMRORQRSRURXRZRbRhRlRoRtRyS#S.S<SKS]SmS|T.T@TRTcToTsTsTsTsTsTsTs", ahead = "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_OfOzP<PcQ1Q[R'RIRbRmRmRmRmRmRmRmRmRmRmRmRmRmRm", side = "O_OdOqP(P@P]P{Q<QXQrR(R5R:R:R:R:R:R:R8R3R+Q}QqQcQTQFQ8Q,P~PqPbPSPDP5P(OxOnOfOaO_O_", yaw = 0, } },
		{ id = "LongswordThwartCut", type = "slash", f = { 16, 4, 15 }, pause = 7, zone = "high", lunge = 0, gap = 3, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35},
			pose = { R = { "O,O.O5O?OJOUOaOjOoOrOrOrOpOiO_OUOMOJOLOQOWO]O_O_O_O_O_O_O_O_O_O_O_O_O_O_", "QZQZQ]Q^Q`QbQdQfQgQgQhQmQfQDPqP7O]O1NiNAM{MdM]M`MdMgMlMuN!N-N7N>NANBNBNB", "O_O_O^O^O^O^O_OaObObObObOaO`O_O^O^O]O^O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "NYNeNxO5OXOoP,PFP]PiPnPiP^PTP@P0OuOWOZOTODO6O)N}NsNeNRN/MuM^MJM2LzLvLnLo", "SwT&T;TTTxU<UfV.VVVlW*W=WGWPVQUIS^Q|Q6P<O|N~N(M6LhLHLDLXM(MIMdMrM{N'N%N)", "O_O[OSOGO9O*NxNlNdNaNaNaNaNeNuO/OFOXOcOkOsOzP!P'P)P*P(P#OyOrOkOeOaO_O_O_" }, N = { "PrPhPSP9OsOYO=O#NkN_N[N`NiNwO/OCOZOsOoOpOxO~P*P0P8PBPPPkP|Q1Q?QQQaQeQjQj", "IyIkINI+HWH*GRG#F{F{F{F{F{F{G]I:KQMRN[OwPXQhReSOSwT7T9T!SNS(ReRRRHR@RAR>", "O_OaOfOmOuP!P*P1P6P8P7P8P8P6P,O|OnOcO[OWORONOKOHOFOFOGOJONOROWOZO^O_O_O_" }, RS = { "ZRZMZQZkZs[)[5[.ZoZ&XmWaWAWlYrYtYVZVZnZy[S['ZjZ@ZbZz[A]C[YZfZ~ZzYoYyYoY}", "RtRsRbRmR^RMRKRFRHRQRQR>R2RCS,SISXSdSXSHSJT!TMTpTlTrTtTqT+T0THT_U$U,U/U,", "PwPuQ(PzQ,Q<Q>QEQDQ=QAQWQhQYPsPXPLPDPTPgPjP6OiOHOOOKOKOQP=P9P$OmOLOGOGOM" }, RE = { "R2RGR6R=QdPwPwPzQ3QuS&T3TOShPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwR>R<RARvR4QwQX", 0, 0 }, RW = { "G.G.G4G.FjFDEhESEDE0DeD+CpDBF:FJFEH?H9F.GNGoI$JDKZL`MDM4M@M'LuLoMFMwN?NR", "L%L:L_LQL>L<LNLkLyLkL>KfK?K.K}L0K)J|JlJ.J?IqI9HLHwI9J,K2KlLGNQOFPYQdQ_R=", "K$K5K[KIJoJ>ITIMIBHsGmFSF$FkIwJ;IRKXKJHnJHJYKYLcMxNuOQOHOROGOSO[OaOSOHO9" }, LS = { "Y0Y<Y:Y.Z0Z+ZEZ2YyY_YqYtYxZEYHY/Y9YBYMZ#YqVoV#UlV8VtWcXQY.YKYPY8XKWvWYWU", "J>J=J<JDJ9J;JAJNJ^J`J]JSJLJWJ4J8JQJsK'JzK.L5L}M=MJMQMGM$LEKbK'JaJdJoJ{Js", "P2P1P/P%P-P)O}OnOZOVOVO]O`OPOqOiOJO%NlNqNYMLLdLGL=L8LELkMIN-NhO,O'NwNhNm" }, LE = { "Q4PzPwQOPwPwPwPwPwQ3PwPwPwPwPwPwQCQlQ8PwQPUPW5XBXbXUWcV3THRqQ]PwPwPwPwPw", 0, 0 }, LW = { "A$A+A!@UAVA{CCCcDFDoEPEjF+F/H6G=EPDCC}CcClC,CICXCkD*DhE{G_I]KeMqOcPqQOQX", "S)S/S:S<TgTnT|TESHRxRHR.R&QZSjTrSEQ_Q9R%QZQ3P[PEP<P9P@P=O~OPO!NkNlNvOQO*", "_#^s^v_J]C[pY~YTXBWFUlU$THShSOU$VaW^X[Y_YC]%[SZjYAWQU9RxQ&O}OUO`O~P)OhP)" }, RH = { "VLV9U]TAT+SxT_TrSlT1T,SlSkT<TkU#U/U)TtTwTvTsToTlTjU#U|U}U9T*RwR2R-R,R,R,", 0, "S#S(S5SCSgSoShS>R2R_S;SZSPR|QyPwPEOzOVO3NqNXNINAN9N8NBNiOIP'PFPHPCP@P?P?" }, RK = { "J]JsK]M<MAM%K,IeJ:I&I:J6J}KCK`L(LFLpMAMAMAMAMAMAMALUIuH9GSGdHNI@IEIDIDID", 0, 0 }, RA = { "N'M{MaM.LUM#N%O<PLPqPDOWNzNLN3MwMXM9LuLQL1KvKlKlKoM(NaP?QoRuSGSKSKSLSMSM", 0, "N)M|M]M!L_LSLxM<M_MHL}L[LcM;N-NpO4OLOcOzP2PCPNPTPZPVPAP-OlOBO#NzO!O$O%O%" }, LH = { "SOS|T4T5SySGRpROR8R/R1R:R@R>R2QyQ]Q?PxPJOwOLO2O%NxNmNaNRN@O9PQQmRtS[S{Sw", 0, "NfNCMpMLMJMkNHNwO9OEO?O,NsNaNQNGNDNENFNLNRNUNONCN8N.N#MvMmM]MXMdN#NGNhNu" }, LK = { "FpE{ElF-FjGUH'H6HFHMHLHJHKHQH[HjHzI/IHIoJ@JoK6KMK`KsL.LPL|K^J>I<HfHaH}IE", 0, 0 }, LA = { "U,U/TnT@S{SpS~T-T0T1T/T(S~T#T.T?TSTcTkToTlTcTWTMTFT>T3S~SfSzStSTS%RKQwQ^", 0, "P[PsQ6QLQNQ8PfP9OxOmOrP%P;POPcPpPuPuPtPoPiPgPmPyQ'Q1Q;QDQLQ`QcQOQ)P_PBP8" }, RT = { "F8EcDiDrEEF>GOHVI~K{N3P5QMQmPdP<P#LFKOLXKxMINHOTOLO[OJO-O.OPNfO8O5NYNuN>", 0, 0 }, LT = { "NrO&N}NiPVP,PsP9P6P+POPFP<PTP?NjNoNuNPP.OvM%LIK~KcK^KxLPM7M}N`O-O0O)NKNv", 0, 0 } },
			roll = "ENDZCgBuB,AG@m@B@&?z?z?z?z?z?z?z?z>/<7:@8X8X8X8X8W8W8V8U8S8R8P8N8L8J8H8E", drop = "TsTmT[TCT'SfSIS1R}RwRwRwRyS#S,S6S>SBS@S9S/S%RzRwRwRwRtRkR_RRRFR=R:R:R:R:", ahead = 0, side = "O_OYOJO5NxN^NCN.M|MwMyN$N/N=NJNWNbNiNpNwN~O(O.O5O;OAOFOLOPOTOXOZO]O_O_O_", yaw = 0, } },
		{ id = "LongswordOxThrust", type = "thrust", f = { 38, 3, 8 }, pause = 26, zone = "high", lunge = -0, gap = 3, fastest = 1.561,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,15,18,20,22,24,26,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49},
			pose = { R = { "O_O`ObOfOjOoOsOwOzO{O|O|O|O|O|O|O|O|O|O|O|O|O|O|O|O|O|OqOYO>O&NuNqNnNlNkNkNkNkNkNkNk", "NBN>N2M~MjMSM>M,L|LuLvLwLwLwLwLwLwLwLwLwLwLvLtLpLjLeL`M&MrNoOaP.P6P;P?P@P?P?P>P>P>P>", "O_O_O_O_O_O^O^O]O]O[O[O[O[O[O[O[O[O[O[O[O[O[O[O]O]O]O^O^O_O`O`O`O`O_O_O_O_O_O_O_O_O_" }, W = { "LoLpLwM!M,M=MEMLMPMVMaMlMvN!N/N<NBNGNJNJNGNFNENFNINRNkO/O9O1NyNLNENHNVNKNAN7N-N!MsMg", "N)M|M_M/L]L.K`K5JoJ_JaJeJfJhJmJuJ}K(K-K,K$J{JuJoJiJqJhJ^KfMfOzQWR&R2RaS!S=SRScSmSrSq", "O_OaOhOrO}P,P9PDPLPQPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPRPEP/OtObO_O_O_O_O_O_O_O_O_O_" }, N = { "QjQhQbQXQMQ=Q3Q+Q%P|PuPmPeP_PTPJPEPBP?P@PAPBPCPCP@P9P(OuP!P;P^Q,Q5Q5Q,Q5Q=QDQLQTQ^Qg", "R>RLRuSWT>U&UhVIV{W8W7W4W3W1W,W%V{VtVnVoVwV|W%W+W0W)W0VpU&R;OIMPL}LlL<K|KdKOK@K7K3K4", "O_O^OYOSOLODO=O7O2O.O.O.O.O.O.O.O.O.O.O.O.O.O.O.O.O.O.O.O6OCORO]O_O_O_O_O_O_O_O_O_O_" }, RS = { "Y}YeY:YZZ-Y4YAZ9ZIZm[C[f[r[~]2]C]E[l[I[9[8[B[e[[[T[*[9ZjY:W[W.V`[m[g[iZ>YzYzZ2ZPZ}Zw", "U,U+U(U+U$TrTkT|U%U#TzTzT{T~U'U2U9U6U5U<UNU]UmUxV&V4VLVSUXT0T<TLUCT~T^TJT?T=TATGTNTD", "OMOQOVOWObOtP!OsOqOxP%P+P.P2P8PDPOPcPvQ(Q0Q1Q0Q4Q9Q<Q4Q>RKT)T-T/S0S6S=S6S)RrRXR>R$Qx" }, RE = { "QXQcR(QbPwR7QqPwPwPwPwPwPwPwPwPwPwQOQlQpQ^QFPwPwPwPwPwPwRoVAVOV_PwPwPwR^S1S5RyRRR!R)", 0, 0 }, RW = { "NRNfNeNXN[MrMgMFL|L<KEJ`J8IvIOI9I8I4I3I<IOIZIdIdIZIiI,I$GNC}CoCWIMHtH+FnG)H;IzKAL7L=", "R=QzPxPWOeNBMNNLO2O[O`OYOUOVOXOYOPNtNNNANQNjO?ONOhOHOWNrLoK+J6I>M3L5K7I`HiH?HBHgIIIR", "O9O7OHOPO^OeOeO[OZO^O`O[OYOYOYOZOSO#NaNYNlO#OHOSOfOOOXN{L#F1E|E`M6L?K8IEIMJZL;M^NSNX" }, LS = { "WUWXWdWlWkWiWUW5W8W[XKY*YDYVYoZ&Z,Z-Z*Y}YlY`YRY<X`W-USUkXCY6YhZ;ZKZZZ_Z^ZZZUZPZNZNZQ", "JsJsJrJsJoJ`JWJ^J^JQJ6J!IuImI`IMI@I2I#HrHeH_HbHzIAIrJFJ4HTH=H+G~GzGyGdG]GWGTGRGPGMGI", "NmNjNhNbNaNkNmN`NZN`NsO!O$O#N{NmNbNVNHN7M~MrM[M.LPKgJwJzL^LvM+M4M5M3MDMFMDM?M8M0M'L{" }, LE = { "PwPwPwPwPwPwQ&QJQHQ+PwPwPwPwPwPwPwPwPwPwPwPwPwPwQAS!U)T_PyPwQDQoQDPwPwPwPwPwPwPwPwPw", 0, 0 }, LW = { "QXQNQ2PkPMP5P+O|OsOnO6N_NLNAN1M|MoMeM_McMsN!N0NDNYNgN]MqLpIzH/FMFWFbFWFuG:G_H$HCH_Ht", "O*O#NpO6OvOyP=Q-Q#QIQ[QNQFQGQEQ=Q=QAQJQRQYQ]QfR$RSShUMV/U$SEQ{PWPRPMP6OgO>NxN^NKN@N<", "P)P-P3OwOQOQODO'O.O!O.OAOGOJOOOTOXOZO]OZOUOQOLOBO4N~NrOEP4QrQxQXQGQ6PlOnO+N_NINBNBNG" }, RH = { "R,R^RxS-S;SKS]SpT1TMTZTaTbTdTgTiTjTlTmTnTpTnU8VsWQVZV9VNVCV$VxW@WFWJWKWIWDW>W:W7W6W6", 0, "P?POPlQ1QQQfQeQGPmP9OqOcOcOcOcOcOcOcOcOcOcOlPsS0SERSQiQ7PwQ#Q|RTReRsR~S'S+S.S/S1S1S1" }, RK = { "IDH<GcGDG7G4G5G5F}FhFcF`F]FYFTFPFNFLFJFHFEFBEzF=H9KVMAMAMAMAKZJ~J{J{K!K*K4K?KGKLKNKN", 0, 0 }, RA = { "SMShSsSuSmSaSVSRSQSLSESBSCSDSFSHSISISJSKSMSRS>PpN2KhIVI!IvKhLqM0M.M+M'L~LwLqLmLjLiLi", 0, "O%NwNbNGN1N'N/NLN|OGObOkOkOkOkOlOlOlOlOlOlOfO+NYNsNbNsO(O%NpNUNLNGNCN?N;N7N4N1N/N.N." }, LH = { "SwS{T(T3T9THTyU:UHUEU/TiTAT%T'T*T+T,T-T/T1T.S}SeSER|RTR?R>RIRaRxR~S%S'S'S@SQSXS[SXST", 0, "NuNlNQN*MXL~LDK~KsL*L_MLN5NSNRNQNQNQNPNPNONWNwOLP1PyQ`R+R9R:R8R>RJRURaRjRpR3Q&OqO-O%" }, LK = { "IEIDICIII_IkI3HTGrG9FpF[FcG$F}FxFvFtFrFpFlFhF`FYF^FpG3GHGHG;G(FtFsFtFvFzF?EiEKENEgEu", 0, 0 }, LA = { "Q^QXQJQ1PhP6OvOzPCQ(QxRmSFSUSVSXSYSZS[S]S^SfT!TBT_ToTpTsU)UEU]UcU`U]UXUSUbV.VQVWVJVD", 0, "P8P?PRPnQ3QUQjQpQoQhQUQ6PnP]P]P^P^P^P^P^P_PXPCO|OGNgN(MUM;M5M:M<M2M)L~LuLvMPNROVP6P=" }, RT = { "N>NWOFOKO}Q'QhPbOyOMOMOZOfOjOpOoOuP_Q+Q7P~P_OzOeO@OXO-OiRKTiT.SKL=MWNtPpQKQ^QVQ?PuPr", 0, 0 }, LT = { "NvN}O9O!NRNoNmN;NaNXNiO:O^OpP)P7P6P3P-P&P!P!O|OnORNZM@L|NCO#OEOhOkOnOLO>O3O*O$N}N|N~", 0, 0 } },
			roll = "`Q`N`K`H`E`B`>`;`7`3`/`+`'`#_x_k_b_X_O_F_=_9_4_0_,_(_$^}^y^u^q^n^j^g^d^a^^^Z^W^U^S^Q", drop = "R:R?RMRbR{S8SSSmT$T2T8T;T?TATFTJTMTNTPTSTVTXT[T^TbTfTjTxU3UMUgUxV#V)V.V1V2V2V2V2V2V2", ahead = "O_OZOPOAO.NvN`NJN7N(M{MwMwMwMwMwMwMwMwMwMwMzN'N8NMNeN}O6OIOWO_O_O_O_O_O_O_O_O_O_O_O_", side = "O_ObOkOyP,P>PRPePuQ&Q/Q2Q2Q2Q2Q2Q2Q2Q2Q2Q2Q0Q*P}PoPaPPPAP3P(O}OxOsOoOkOhOeObOaO_O_O_", yaw = 0, } },
		{ id = "LongswordRisingCut", type = "slash", f = { 17, 4, 16 }, pause = 8, zone = "high", lunge = 0, gap = 3, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37},
			pose = { R = { "NkNmNrNyO$O-O6O=OAOCOCOCOCOBOBOAO@O@O@OCOJOSO[O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", "P>PAPHPRP_PkPwQ$Q+Q-Q/Q5Q9Q(PaP2O^O-NfNGN(MkMYMVM^MdMjMpMxN#N+N2N9N>N@NBNBNB", "O_O^O[OYOWOUOUOUOUOUOUOVOVOWOWOXOYOYOZOZO[O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "MgM^MZM^MiMjMtM}N'N7NENTNWNnO*NbN5MeMDM+M=MIM`MpN'N=N6N5N0N)M~MsMhM[MSMMMGMB", "SqSrS{T+T+TATPT^TcTnTvU#TuU7U*U5TASJR<QDPHOSNcNBN0N,N&N3NEN^NyO7ONO`OmOoOhO_", "O_O]OXOQOIOAO9O2O.O,O,O,O,O,O1O:OEOPOZObOjOqOxO~P&P)P*P(P$O|OvOoOiOdO`O_O_O_" }, N = { "QgQmQkQdQUQNQAQ4Q,P|PqPfPdPRP@P[P}QBQZQkQWQHQ1Q#PqPaPfPgPjPoPvP~Q)Q2Q8Q=QAQE", "K4K,JkJAI|IBHnHCH+GvGoGfGuGsHMHyJBKgM7NJOcPoQqR9RJRNRSRFR4QxQZQ>Q&PqPePcPiPr", "O_O`OcOgOlOpOuOyO|O}O}O}O}O}OzOuOnOgOaO]OXOSOOOKOHOGOFOGOIOMOQOTOXO[O^O_O_O_" }, RS = { "ZwZqYWXuXRW@V=UyUeU]UCU*U`U$TmTsT|V>Z0[>ZzZjZ]ZSZ.[9[.]B]U]Z[eZNYxYoYxZPZ?Z<", "TDT<SnSFS,RjRRRRRXRSR:QpQ4Q@R@R|S&S7SwS|TlT~U,U,T_TUTiTfTfThTlThTnTvTuToToTo", "QxQpR-RERPRdRoRcRPRKRgS8TET8RoQmQwQmQ+Q#P1O{OoOnP:PCP1P6P2P.P!O{OoO`OYOYOROL" }, RE = { "R)R0STS{SnTyUcUOUHU,UMV!VrV}UaU^UYURQrPwPwPwPwPwPwPwQqPwPwPwQeRoS+RdR!PwPwPw", 0, 0 }, RW = { "L=LCK,G}D7A/@;@D@H@a@H@5?}?l?y?u@YC#IDJNKXKyL[M[NLMwMmMtMsMoMhMVMSMdN!N4N5N6", "IRI[HCGmH<I[KCLYMDM^MwN>O=O%N^MILQJeLBMSM?M!LOL}NENNN>O`OuP8OeO.ORP:PfQ_QHQJ", "NXN_MCJ5F>B`@x@0?K?E>j>*<Y<x=O>v@RDmM;NTNwN|O4OaOpOeOdO_O^O]O_O_O_O^OWOKOMOM" }, LS = { "ZQZIZDZ>Z6Z-Z!YtYjYcY`YZYoYYY`YHY-Y=XsXWUUUJU-UhVpX!Y)YJYbYqYlYRY*XTX$WXW@W2", "GIGCG8G-G#FxFoFfFZFNFBF4F1EuEgE*E!E4EPEGGqH5H+GKFuFUFBFBFLFZFlF}G6GLG]GiGvH&", "L{LsLoLjLaLULIL;L.K}KnK_KBK:K%K<JzJ>ITI.F0F(FgH#I'IqJNJsK/KAKNKYK_KaKiKrKyK~" }, LE = { "PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwW-WFWAU0S9QsPwPwPwPwPwPwPwPwPwPwPwPw", 0, 0 }, LW = { "HtI#H=GPFXETDGC@BGAWA9A3@~@g?z@!AtE3I#JtHEI)IfKYLOLtM!L}M$M.MON*NrOXP1PZQ%QP", "N<N>O&OnP^QFQ|R@RTRaRjRZRORBROS:S?R/QBR$UbUwTlRpQ$OeNnNIN(MhMOMEMTM}NSO$OVP$", "NGNNOGPeRZU#W[Z![x^P^}_6_Y`'`h`']]V-Q-PdT7SZR]PvP.OjOWOTORORO]OqP*P5P/O~OdOE" }, RH = { "W6V{V$V(V:UjTeUOV%UhUFU7UjW(X)W[W'VNUoU2U+U!TwTrToTkTKToU6TfSjRhR+R+R)R(R(R(", 0, "S1SAShTSUIUIUIUIUIUIUIUIUIUIU0S&QHPYP%OXO0NjNLN7N(MvMyN/NSO7OzPEPHP=P5P0P/P/" }, RK = { "KNKuMAMAMAMAMAJeH0G:GDH6H`HlHtI=J*K,L9MAMAMAMAMAMAMAMAKTI?H=H8HmIMIFICICIBIB", 0, 0 }, RA = { "LiLRKdJNH{I>J~MHOZPrPpP$O.N.MUN$N'MaM4L^L'KKJuJSJHJIKzN/O~QVRaS8SDSLSQSSSSSS", 0, "N.MzM?M!LnLTKsLLLsLaLHL>LbM^NLN^N}O5OIObO{P6PJPYPePpPtP`PBOzOHO#N{O'O/O3O5O5" }, LH = { "STS}TKTxU5U+TgTRTFTBTETLTWTRT:SiS*R?Q[PvO}NpN,N!MxMoMmMmMnMrN.NgPnRQSPSySwSw", 0, "O%NNM?L5KnLNN>P1QNQ{QkQ7PCOFNVN!MfMaMcMdMhMnMhMTM=M(LqL^LKL:L9LRLkM9M}N]NuNu" }, LK = { "EuE!D^DaDsDyDaDMDRDWDSDIDBDWE+EqFjGhH`IYJmLHM;M4M7MAMAMAMAMAMAMAK+IMHvI$IEIE", 0, 0 }, LA = { "VDVLV!U+TPTpUsV?V8V.V3V<V>V/UqUSU<U,TxTdTESrS2R_R;R!QiQSQBQ4Q_R:RbRWR<QtQ^Q^", 0, "P=PhQ]R=RHR#PoOKNKN*N6N^O=O~PZQ*QFQQQSQVQRQKQNQbQwR-R@RRRdRuRyRhRMQlQ#PKP8P8" }, RT = { "PrPoQ^QtQXQiR)R/R5R6S(T1W(VFT!QWQ?PKMwMxN/NsOXOHN>NOO(N$N,N*N|OrOjO9NqM}NFNa", 0, 0 }, LT = { "N~N|NtNoNoNtO!O/O>OLOXO[OnOROCO4OROIO.N.H~HvJ8L&M8M}NCNENVNuOCOjOzOqO^OLO*N]", 0, 0 } },
			roll = "^Q^O^M^L^J^I^H^H^H^G^G^G^G^G^G^G^G^G`/a9a'bQbQbQbTb^bmc$c=cYczd@dge2e[f)fTg#", drop = "V2V6VAVQVeVyW/W?WJWNWNWNWIW-VZU|U=T^T*S]S.R^R7QyQoQoQoQqQuQ|R&R-R4R8R:R:R:R:", ahead = 0, side = "O_OTO8NmN=MhM8LmLPLFLJLULgL{M4MKM`MoM|N+N7NCNPN]NhNtN~O,O5O>OFOMOSOXO[O^O_O_", yaw = 0, } },
		{ id = "LongswordPartingBlow", type = "slash", f = { 38, 4, 46 }, pause = 26, zone = "head", lunge = 0.65, gap = 3, fastest = 1.556,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,16,19,22,26,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,69,71,73,75,76,77,78,79,80,81,82,83,84,85,86,87,88},
			pose = { R = { "O_OaOeOkOrOyP$P*P/P1P2P2P2P2P2P2P2P2P2P2P2P2P2P-O~OmOYOHO;O6O7O9O<O?O@O@O@O@O@O@O?O>O<O:O8O6O4O2O0O.O-O,O,O,O,O,O,O,O,O,O,O,O,O-O0O5O;OBOHOOOUOZO^O_O_", "NBNIN_N|OBOhP.PMPePpPnPkPkPkPkPkPkPkPkPlPoPsPyPuP`P@OwONO+NnNXNDN2N'N&N*N-N.N.N/N1N5N:N?NFNLNRNYN_NdNhNjNkNkNkNkNkNkNkNkNkNkNkNjNhNdN_NYNSNNNINENCNBNB", "O_O_O_O_O`OaObOdOeOgOgOgOgOgOgOgOgOgOgOgOgOgOfOeOcOaO_O]O[O[O]O]O^O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "MBMOMpN6NTNjO3OUOjOtO}P&P,P3PHPXPePsPuPuPvPwPzP}Q(Q5Q9PrP+OBNPN!MUMCM5M*M!L{LyLzL}M'M0M:MCMLMXMmMYMGM4M-M%LyLgLULJLBL8L3L.L*L(L'L*L/L7L?LMLPLXLbLoLlLl", "O_OcP!PSQ2QyRvSmTGT`TnTpTsTuT|U$U*U3U8U=UCUMU[UlU~V!UpU,SnR<PGOCNIMELQKmK<J}JiJZJSJQJTJ[JeJnJqJjJuJtKEKkK|L*L8LELNLVLhL}M9MSM`MkMvN&N2N;NENHNONZNjNkNm", "O_O]OUOKO@O4O'NyNqNlNkNkNkNkNkNkNkNkNkNkNkNkNkNkNlNpNxO$O3OFO^O_O_O_O_O_O_O_O_O_O]OZOXOUOROOOLOIOFODOBO@O@O@O@O@O@O@O@O@O@O@O@OAOBOEOHOKOOOSOVOYO]O^O_" }, N = { "QEQ:P|P]PAP+OfOFO3O*O!NzNvNpNaNTNKN@N?N?N?N>N;N=NANDNONxOZP5PpQ3QPQ]QfQoQtQwQyQxQwQsQmQgQbQ[QTQFQVQfQuQ{R$R+R8RERMRSR[R`RcRgRhRhRcR[RQRER6R/R$QwQkQlQl", "PrPeP2O>N9M'KaJHIRI)HvHtHrHoHjHeH_HVHQHMHGH>H1H,H4HVI2J>KvM]O[PqQ{S)SyTXU)UBUUUbUfUdU]UQUCU4U,U-TzTwTHT$SpSfSXSMSDS=S-RwR`RGR<R3R+R!QyQuQqQsQqQjQ_Q_Q]", "O_O`OdOjOqOyP#P)P.P2P2P2P2P2P2P2P2P2P2P2P2P2P2P2P2P/P*P%OyOmO`O_O_O_O_O_O_O_O_O_O`OaOcOdOfOhOjOlOmOoOpOqOqOqOqOqOqOqOqOqOqOqOqOqOpOnOlOjOhOfOdObO`O_O_" }, RS = { "Z<ZHZ2Z+Z:Z?ZT[%[>[Q[4[(ZvZeZ.Y]YFYBYMYUY`YkY_YVY}YxY_ZJZo[<Z=Z6YcYiY]YPYCY6Y,Y%X~X}Y$Y)Y*Y)Y*Y4Y%Y!XeXhXdXbXdXhXlXqX{Y'Y0Y8Y9Y5Y9XzY!Y;YsYyZ5Z,YiYqYp", "ToTlThT^TKT3T$SySlS{SgSfSaSZSES5S)S!S!S#S#S#RvRvS$S&S-S_T.T'T$T0T2T<T=T8T3T.T/T0T0T,T&S|SwSsSlSbSaSbSfSdSaS^SbSgSkSoSvSySxSsSoSjShSbScShSvSmSiSZSGSJSK", "OLOHOFOJOVOiOrOuO}OlOyOuOuOwO~P'P+P,P*P)P(P)P3P4P*P)P$OQO'O1O3O'O$NwNuNyN}O$O!N|N|N~O&O+O.O1O6O?O>O<O6O6O8O9O4O-O'N~NtNlNhNgNhNjNhNjNeN]NINNNMNVNeNZNT" }, RE = { "PwPwQIQmQzR9R-Q@PwPwPwPwPwPwPwPwPwPwPwPwPwPwQ;QRP|PwPwPwPwPwPwPwQNPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQOQaQSPwQ6Q'Q$PwPwPw", 0, 0 }, RW = { "N6N%MWM'LJK]JwJUJ+InISI@I)HpHAH/H/H4H-H)H!GwGNF~GMGxHDGdGjHKK4KFJBK:JvJ<IKHQG]F}FlFaFLF6F)E|E}EuE~FPDUF:FoG'G4G>GGGWH)HTHfHSG}FgG7F|IvL-MgMFMUMjN<NKN[", "QJR!QoQGPCN[MQM4LyMoM.M/M$LrLAKpKSK@KCKJKUK`KWKDKkL@LcLTM/MNK#JMIBI(HlHNH0GnGRGDGDGKGXGgGqG}H9H_HeHrH6H7H>HCH6H$GtGhGVGKGDG9G.G!F|FqG(GoIUJ)K;L3LZMNMe", "OMONO^OkOfO9NdNHN'NJMqMgMPM7LKKyKgK`KZKZK[KYK+JHK6L)LhL&L^MLN#N$LsM]M9L[KhJiIoI0H|HqH^HIH<H3H7H4H?HuFdHSI.IDIOIWI_InJ<JgJxJdJ/HtIDI+L'N<OmORO_OjO~O{O}" }, LS = { "W2W/WHW`WgY-XmX}Y6YLYAY<Y7Y2Y%XsXfXmXxY!Y)Y0Y:Y>Y^Y5XSXDUBUZUvULU@T}TtT|U%U2U7U5U7UBU[UzV+V)U~V6V8V>U]UgU4TwU!U1U6U:UBUNUbV$V3V4V:VPVTV?UqU[UOUaV?VzW4", "H&H0H6H:HAGyGpGpGgGsGiGkGkGkGoGoGjGXGLGEG=G5G,G)G#FuFtGGILIgI{JLJfK5KXKnK|L(L:LNL[L^LRLELGLSL]LTM>McN9N=NANINSN[NcNhNpNtNrNjNeNfNfNbNbNgNfNVN0MKLgLCL9", "K~L'L3L=LBLtM+M5MEMAMQMTMXMZMYMQMFM1M!LwLoLeLZLIL8L,KqK%H_HzI;I6IHI8I:IJIbI~J1J=JOJnK?KoL-L=LNLrL4K~KbKoL&L.L/L0L3L8LCLOL_LrL{L}L}M%M$LzLzM*MTNHO>OoP&" }, LE = { "PwP|PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQ+PwPwQ,PwWSWNWHX^Y/YcZ!YxYfYFY<Y>Y:X{X>WWW6W/W!V:W%W6Y7XkXzY)Y+Y-Y1Y4Y9Y9Y.XpX`XgXmXfXpY-Y3XpWdUWS4QYQ#", 0, 0 }, LW = { "QPQcQTQ7Q$OJOGNoN=MhMeMWMGM4LOL*KvKYKKKBK7K)JuJjJeK[LmL[C`F:F-E2D<DGD*CoC_CYCVCUCTCTCXC]C_C^C[C[CSCTC%CDCLCRCZCdCjCpCzC}CyCqCoClCnCtD)DMEAFKH0JJLJMaN>", "P$P&OjOwP`PBQQRmRyRXR{S,SBSXT/TFTET&SsSmShSbS[S;SUT6TuU9XqV%S2ROQmR'QqQUQ9PwP_PVP^P`PYPQPOPTP^PbQ6Q[QEQCQAQDQ>Q7Q6Q6Q4Q+PoPEP.P&P'P.PJP}QYR;RdRJQPP`P;", "OEOBOVONO$OJO*O%O<OVOVO^OgOsPCPaPmPzQ#Q'Q-Q5Q>Q:QFP|P6PFYTV3UNVKWzWmXSY9YwZ@ZbZyZuZmZ`ZKZ?Z@ZHZ@ZGZ0[~ZwZ[ZDZ&YeYJY1XeXSXYXhXmY&XrX%W-VFU5TCS-QQP<OhOY" }, RH = { "R(R*R)QqP}PkPFP5P)P5PDQ&Q%P[P_PdPlPyQ$P|P[OyNgN<MRLtLVLAL7L3L*KxKeKQKBKIKPKSK7KVL&LXNCO>P<Q<R5S(SnTMT~UZUZU/T;S;RIQ}Q}Q}Q}Q}Q}Q{QtQjQ]QMQ=Q,PzPmPdPaPa", 0, "P/P?PkQJR)S#SXS_SDRhQyQ+P=O}O}O}O}O~O~OxOcOBNxNLN+MuMlMgM`MOM6LxL[L?K~KiK]KXKbLFMNNoP-P}Q'Q!PxPpPfP[PRPUPXP^P`P^PXPSPSPSPSPSPSPSPSPSPTPTPUPUPVPWPWPWPW" }, RK = { "IBIIIfJRLCLqMAMAM>M%LsK_K[LFL@L6L(KlK[KSKTKvM%LbL~MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAM>J{J@INHYGxGKG0G!F|F@F!EyF5FmGTH-H-H-H-H-H-H2H=HNHeI!I=IXIsJ,J;J@J@", 0, 0 }, RA = { "SSSIS'REQ=OWNWNLNwOoPiQKQ_QIQLQQQXQeQlQzR<R[RaRjRnRxS1SFSXS[S@RzRPR$QUQIQEQDQORcT,U7UsUbUYUNU7TsTJS{SOS?SST&T`U1UEUDUDUDUDUDUDUAU9U-T|TkTXTGT7T*S}SzSz", 0, "O5O&N[N#M>LCKfKYKoLIM7N*NrO0O0O0O0O/O/O5OIOjP4PaQ&Q6Q<Q;Q:QCQSQeQtR&R5RFRQRURBR#Q?P<O-N:N2N9NDNRNaNoN{O!N}NuNkNdNdNgNgNgNgNgNgNgNgNgNgNgNgNgNgNgNgNgNg" }, LH = { "SwTBT/SSRdQpQ/PkPwP{PrPlPlPmPpPuP|Q,Q3Q/QdS+THU4U&U'UYUTUhVKVXVSV<UpU1ThTiTjTpU%UAUfV2V^VZV,W?WZW*VKV3VJVXV`VbVbVbVbVbVbVbVbVbV^VPV=V&UhUJU.TqTZTKTFTF", 0, "NuNeNIN,MrMkMyNGO6OyPIPZPZPZPZP[P[P^P_PXP2OWOSP#PTP{Q6Q%PJOpO-N@MTLwLNL1KwKoKoKpKrKvK|L%L6LTL_LyM[N@N[NYNXNWNWNWNWNWNWNWNWNWNWNWNXNXNZN[N^N`NaNcNdNdNd" }, LK = { "IEHDH$H4HoIiJdKEKMK^K}L1L0L/L*K}KpKWKIK>ItHAH)I,KXMAMAMALnKRK'JtK'K]L_MAMAMAMAMAMAMAMAMAMAMAJ%GiFjFcG7GTGqH'H.H.H.H.H.H.H.H.H.H2H>HPHhI&ICIaI~J9JJJPJP", 0, 0 }, LA = { "Q^QyR=RWRdR_RNR;R+QqQXQMQMQNQPQTQZQfQmQ|R^RRQ@OTMHK#J%K7LhMHMgMuMoMUM)LOL(KwKiK?J[IeH^GqH[J`MDOPQ3R-R&QNQ%PhP^P^P^P^P^P^P^P^P^P^PZPVPQPKPCP;P3P,P'P%P%", 0, "P8PAPWPuQ4QBQ7PhOxO4NeNTNTNTNTNTNSNSNRNWN~OROTO<O$NmNhNoO2OROsP9PbQ1Q`R$R2R7R5R-Q|QiQRQ;Q5Q=PgPSPLP<P1P/P.P-P-P-P-P-P-P-P-P-P-P-P/P1P3P6P8P;P=P?P@PAPA" }, RT = { "NaN@NTNyOrQJRERVRmQHR<R-R0R:RjSCSZSWSLSAS2S!S8SZRzRDR6R4Q&NkO;O(OWOXO[OaOmO|P-P9P@PCPDPDPCP?P/OqOrOVPgO|OdOYObOqO~P-P?PIPKPIPOPiPlQ%PpPNOFOgOJOAO[O8O@", 0, 0 }, LT = { "N]N^O/O7NhONNqN&N>N|NzO,O4O8O6O*O!O)O4O:OAOFOFO[O=NuNTMuIDIyJOJCJJIiI]ISIQITIPIKIGIQIqJ6JAJ?J@JRHKGKGhGXH)H8H5H3H6H=HLH^HtI3I@IDIBI=I3I'I,I5IlK/LcMcN(", 0, 0 } },
			roll = ">t?A?k@6@]A#ACAaAyB0B?BHBLBLBLBLBLBLBKBLBLBLBLBLBLBLBLBLBL@eA|B6@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{@{", drop = "R:R5R(QrQZQAQ)PpP_PTPRPRPRPSPUPZPaPlPsPwP|Q#Q(Q=QkRJS.SlT=TSTTTTTTTTTTTTTTTTTTTTTRTPTNTKTHTETBT?T<T:T8T6T6T6T6T6T6T6T6T6T6T6T6T2T&SrS]SDS,RqR[RJR>R:R:", ahead = "O_O[ORODO4O!NkNXNHN:N1N.N.N.N.N.N.N.N.N4NGNeO,OSO|PDPdPzQ(Q(Q(Q(Q(Q(Q(Q(Q(Q(Q%PxPjPVP?P&OgOJO,NmNPN7M}MjM[MQMNMNMNMNMNMNMNMNMNMNMNMNMNMNMNMNMNMNMNMNMN", side = "O_OUO=NvNHMsM>LiL;KtK[KRKRKRKRKRKRKRKRKTK]KiKyL/LDL[LrM,MAMWMsN5NUNtO3OIOYO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", yaw = 0, } },
	},
	heavy = { id = "LongswordHeavyFromTheLeftTail", type = "slash", f = { 36, 6, 36 }, pause = 19, zone = "mid", lunge = 1.45, gap = 3, fastest = 1.222,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,53,54,55,56,57,58,60,61,62,63,64,65,66,67,68,69,70,72,74,76,78},
			pose = { R = { "O_O^O[OXOTOOOJODO?O;O7O4O2O1O1O1O1O1O1O1O1O1O1O1O1O1O1O1O1O0O0O0O0O0O0O0O1O3O6O=OJOYOhOrOtOtOtOsOsOsOsOsOsOsOrOrOqOpOnOmOlOkOjOhOgOfOeOdOcOaO`O_O_", "NBNIN^N|OEOrPFPxQLQ|RHRkS&S3S3S2S2S2S2S2S2S2S2S2S2S2S2S2S3S5S8S<S@S;RiQwPwO{O6N[N#MKM#LhLeLfLhLiLkLmLnLoLsLuLyL~M&M,M:MAMIMQMYMbMjMrMyN#N)N5N=NANB", "O_O_O_O_O_O^O^O]O]O[OZOXOWOWOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOWOWOXOXOYOZOZO[O[O]O^O_O`O`O`O`O`O`O`O`O`O`O`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "L~M%M+M4MEMlMrM{MsMtN5NaOZP3Q8Q=QQQvQmQvQ{Q~Q~Q~QzQvQqQmQlQ{R8RxRiR:QLPoP)OcN;M>MtM|N2N6N8N8N4N-N+N)N%M~MxMtMqMnMlMkMlMnMpMqMpMmMiMcM[MUMQMJMGMDMB", "NpNvO:OmPHQ-QqRNSDTJU@UxVDVhV}W:WSWjW~X/X6X7X5X/X&WyWmW`WRWJWDWLWXX$X`YCY9X<UEPqOVN=M+LIKkKVKWK]K]KXKSKMKCK?K=K<K;K;K<K=K?K@KBKDKFKJKNKUK_KtL/LDLO", "O_O^OYOSOKOBO9O/O%NyNpNjNdNaNaNaNaNaNaNaNaNaNaNaNaNaNaNaNaNaNaNaNaNaNaNfNjNxO3OZOlOzP)P3P:P=P>P>P>P>P>P>P>P=P<P:P8P6P0P-P*P'P#O}OyOvOsOpOlOgOcO`O_" }, N = { "Q_Q[QYQTQJQ2Q1Q/Q9Q<Q)PhP)O`NsNoN`NENKNDN@N>N>N?NANDNHNKNKN@N-MZMfN+NdO0OdO|Q$QbQ0P{PbPWPTPTPXP^P_PaPdPgPlPnPqPtPvPwPxPwPwPwPxP{Q#Q(Q.Q3Q7Q=QAQCQE", "QYQLPvP(O(MwLbKSJ0H]G@F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{G#JEO-PtRWT+T|UZUnUmUhUhUlUqUvV!V$V#U~U{UwUkUdU[USUKUCU:U1U&TwTiTKT.StSi", "O_O`ObOfOjOoOuO{P$P*P/P2P6P7P8P8P8P8P8P8P8P8P8P8P8P8P8P8P8P8P8P8P8P8P8P6P3P+OyObOVONOFOAO=O:O:O:O:O:O:O:O:O;O;O<O=O?OBODOFOHOJOLONOPOROTOVOYO]O^O_" }, RS = { "YnY|Z(Z#YbXyXVX]XXXUXDX:WRX>X>X9XPXaXwY&Y.Y6Y;Y?YGYUYdYiY^Y8XZWqW~WrWiWoWpXUY4Z?ZAZ5ZRZHZ=ZpZ`[;[E[I[I[H[G[G[H[J[O[V[j[v]&]#[l[c[`[`[a[`[Y[;ZqZYZ_", "STS^SfSeS]SES5S<S,S)S&S(RhRiRkRgRaRMRKR>R4R.R+R'R'R.R=RSRnS(S7S@SHS:S,S-S-S?SVSqSsT#T$S|SaS`S`S5S0S.S.S.S1S3S5S6S8S;SASDSHSKSLSNSQSSSVSWSWSRSJSDSE", "NONHNCNHNRNkN}NxO,O1O6O5OTOROPOSOYOlOoO{P(P/P3P7P9P3P&OoOVOBO4O.O&O5OCOCOCO2NyN`N_NRNQNVNrNrNrO?ODOEOEODO@O>O<O:O8O5O/O+O(O$N~NzNvNqNmNiNgNfNhNgN^" }, RE = { "PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQ1QGQDQAQ.PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQ,QSQqR-RCRVRjR}SBSXSUS9", 0, 0 }, RW = { "N!MaMKM@M;M2L+KWJuIIHYH{C_DjD[DOF-D~HfIAIaIrIzI{IvIgIGHhGODZAl?p?~@E@uA{CEDCEWJSJ-K8K%KdLYM-N7MLMAM;M<M?MDMEMEMCM>M7L}LoL_LJL2KyKcKNK<K,J|JoJwK.KE", "KzKrKcKAJWINH6H.GQFyFjG!H&GuH&H4H>HXI)IVI~J=JLJMJAJ(IbI5HdHRI2JsJ&IWI/HcHEH,GvH{HsJ0JoJeJaJqKrKnL)L4L6L4L,L-L2L=LMLeMFMmN8NKNHNQN^NiNsNxNxNlN[NUN`", "OvOeOXOQOKOAN=MlM)KUJfK,EgFxFjF^HEG5K9K~LKLdLpLrLiLRL*K?IvFlCZ@nACAxBZCqEJFJG`LzLTMoMpN?N|OBP%OXOSOPOQOROUOUOVOUOSOPOKOJOKOJOEOBOAOBOBOBOAO9O3O5O=" }, LS = { "TpTtT|U%U*U>UUU5U'UEU4TuT_TaTtU,U8U8U$TiTSTKTITGTDT?T:T3T-T/T2T?SvSMTcTjUMV=W0VvV}VCUfV0VBVMViWiXtYEYPYRYSY6Y+Y+Y4YGYLYKYKYLYOYWYcYrYzYpYlYfYiYSYC", "P'PMPgPcP_PlPwQ$PbP6OzObONOFOJOSO]OWOfOpOmOgO_OXOSONOGO>O4O0O6NfO3O&NTO;OrOKO%OMOHO9O4O5O(NeN!L~L;KuKaK[KaKgKlKnKoKoKtKvKxKzK|K~L$L'L+L1L8LGLXLoM+", "MmM4LmLtL{LdLNLMM#MVMtN4NGNCN+MmMSMOM1LsLmLkLiLgLeLeLgLlLqLkLPM[LnM$N1M'L)LVM&LfLmL|M%LsM$MDN/O5O~PIPbPlPsPrPtPxP~Q(Q4Q:Q@QHQPQXQbQjQrQyR$R2RBRPRa" }, LE = { "V}XUYrZ-Z1ZAZQZAYIXYX.WaWDWCWXWqX%XFXHXHXUX_XeXhXjXiXhXgXiXiXwX4XvX.V+VeW@VBUCXpY5Y5Y5XsW[VVTzRqQGP{PwPwPwQ9QDQBQ7P~PwPwPwPwPwPwPwPwP~Q9QDQBP~PwPw", 0, 0 }, LW = { "JgIHH9GWFlEgD_D&CwCdC_CTC>B~BlBaBSApAyB&AgAPA=A)@q@[@G@4@!?p?a>^?5@eARBQCWCaCqCHC=D$E:FoHXIyK(KgKzK{KzKyK{L!L(L0L;LGLcLrM$M2M?MIMNMQMSMVM_N%NUN}O5", "SvT;T@T5T/T<T8RsQTP]P:P'O~OuOhObO[OFODOBO>O;O6O0O(N~NyNwNvNrNiNoNZO*NuOGOaOSOWQ{R5SRT^UyUETJS!Q@P)OLO0O'O)ONO]O]ORO<O<O@OCOCO=O1N~NkNdNwO&O:O8OSOm", "*L+Y,_-;.,/T1#1k1p3.3_4B6,8a:T;C;w<|=&=.=+=*=,=1=7=:=9=6=0=1=7<q=7=.>$<_;6C*JzZHZ[Y8WFUySyRDQ(P4OjOYOROOOPOZO^O_O[OXOYO[O]O]O^O^O^O^O_O_O`ObOeObOZ" }, RH = { "PaPiQ!Q:QLQNQ4PKO'LcKJJPJ(KDMDNgOXP3POPNPNPMPMPLPLPLPKPKP9O_N_M#J:IiI>H}I,IGIcI|J9JUJrK,K)J}J{KsM7NnP9PPPGPBP=P8P3P/P%O~OzOvOsOpOmOkOiOgOeOdObObOb", 0, "PWP`PxQDQ~RgSPT)T?T8TBT?S~SiSgS*QKO[NsNrNrNqNqNpNpNpNoNoNMMZLqLOLAKrKyLJM4M}NVO#OMOtP3P?P?PDPQPaPpPwQ!PxPaPTPIP=P1P&OlOaOUOJO@O6O,O#NxNpNiN]NTNONO" }, RK = { "J@J1IgI7HlHXHeI>JOLiMAMAMAK5H0ExDWD'D'D&D$D#C~C}C|C{CzCzD2E!FUI/MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAM4L]KQKWKOKLKJKGKEKDKAK@K@K?K?K?K?K?K?K?K@K@K@K?K?", 0, 0 }, RA = { "SzT$T7TNTcTqT~U@V&V^VsW@WnX{YyZUZ~[!ZnZqZsZuZwZxZzZ{Z|Z}ZzZhZCYbX-WGVVUbU/TdT?SzSQS&RZR;R0R2R3RiS4S3RwR`RrRzS%S-S5S<SISOSUSZS`SdShSkSnSqSsSwSyS{S{", 0, "NgN_NGM~MGLcKyK@K2K|LTM.MXM)L@L_N6P%PkPlPlPmPmPnPnPnPoPoQ3R&ReRhQtQrQTQ.PnPOP6O}OfONO>O6O8O5O+NtN^NNNGNONfNrN}O+O6OAOVObOlOwP#P-P6P?PGPNPUPaPjPnPn" }, LH = { "TDTTT~UWVtWzXvYlZLZ_ZIZ.Z4ZaZ}[+[.[2[5[7[:[<[>[@[B[C[E[F[K]!]H]Q]A[iZIXjXuXmX6WNVBTbT3T2TFTCT?T<T8T4T/T*S}SvSnSjSlSoSwSqSgSUS@S[T/T>T>T6T*T4T<T@TA", 0, "N|O*OKP'P0O]NKLzKnKGKMKbKuL.L8L;L9L8L7L6L5L4L3L2L1L1L0L0KsJuK.LXNvQ.R6RDQnPeOpO0NWN4MsMXMFM9M-L~LrLfLZLOL;L2L*L#KzKuKmKvL.LMLvMAMfN0NUNoNxNrNoNmNm" }, LK = { "J%IsINI&GVFJEgEbF=GGH^ISIOH?GaGKGIGGGEGCGAG@G>G=G<G;G:G9G4GGGqGfGqH{JwL_JwImJ#JNKKM:MALxLLLMLOLSLWL[LbLhLxM'M6MAMAMAMAMAMAMAMALGK.JKJ.J+J;J2J,J)J)", 0, 0 }, LA = { "PSPSPQPFPEPCP%O6N)LuKvK@KIL@LcLoLnLnLmLmLmLlLlLlLkLkLkLkLnL&JoJJJ@J*IiImKZLmM2MBMBL}LUL+KmKfK`KWKOKEK:K/JsJfJVJJJCJ=J/J`KBL7M9NCO6OqP;PQPTPSPSPRPR", 0, "P/P'OkOGOKOaOpObOBO9OLOdOeOPODO?O=O;O9O7O6O4O3O2O1O0O/O.O%NJN9NgOdPIP/OEOJOROZOmP0P^P~Q6Q>QHQQQZQeQnQwR#R5R>RFRMRPRRRTRPRER4QxQQQ+PhPMP;P5P8P:P;P;" }, RT = { "OSO?O.O)O@O`P4O+O(O$NfN/NxM{MiMTL^LZJZIdI!HMH,GwGvH,HTI5J-KNM$O)N<N8N7MlMAN=O;OIOyOTOePkQ;Q:PTPXPPPQPTPZPfPjPkPiPbPWP4O{ObO`OuP!P)P1P:PFPVP|Q@QOQJ", 0, 0 }, LT = { "H^GWFoF]FOEfD~EiFzG[H%HLHeHWH/GiGWGkGXGGGKGOGUGaGoH#H6HIH[HbHZJ?I]IPJ=GiE0EKEfH%G|GuGrFiGVHTJ9L>MhNMNqN{NzNPNBNDNTNrN~O$O)O0O<OJO[OkOnOWOJO:OEO1Nu", 0, 0 } },
			roll = "OrOsOtOuOvOvOwOwOxOyOyOyOzOzOzO{O{O{O{O{O{O{O{O{O{O{O{O{O{O{O{O{O{O{O{O{O{O5MMLiM#MEM7M8M7M7M7M7M7M7M7M8M7M7M7M7M7M8M7M7M7M7M8M8M7M7M7M7M7M7M7M7M7", drop = "R:RGRlSFT1U(V%W&X'Y#YtZ[[3[R[][b[f[j[n[r[u[x[{[~]#]%]'](])]*]+],],]![IZMY?X,W$V!TlSTRIQXQ3Q2Q2Q2Q2Q2Q2Q2Q2Q4Q6Q9Q<QAQJQPQUQ[QbQhQnQtQyR!R'R0R6R9R:", ahead = "O_O^OZOVOPOIOBO:O2O*O#NyNsNoNlNkNkNkNkNkNkNkNkNkNkNkNkNkNsO0OXP-PdQ=QqR?R_RmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRmRm", side = "O_OYOLO6NxNWN4MlMEL}LYL9K{KeKWKRKRKRKRKRKRKRKRKRKRKRKRKRKUK`KpL'L=LTLlM$M6MCMLMUM_MgMpMxN#N+N3N;NBNINQNXNfNlNsNyN~O'O1O6O;O?OCOGOKONOQOTOVOZO]O_O_", yaw = 0, } },
	skill = { id = "LongswordCriticalWindingThrust", type = "thrust", f = { 40, 44, 44 }, pause = 20, zone = "head", lunge = 1.15, gap = 3, fastest = 1.267, windows = { { 0, 4 }, { 38, 44 } }, rehit = 34,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,24,25,26,27,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,67,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83,84,85,86,87,88,89,90,91,92,93,94,95,96,97,98,99,100,101,102,103,104,105,106,107,108,109,110,111,112,113,114,115,116,117,118,119,120,121,122,123,125,126,128},
			pose = { R = { "O_O_O`OaObOdOeOgOiOkOmOnOoOqOqOrOrOrOrOrOrOrOrOrOrOrOrOrOrOrOrOrOrOrOlOVO;O#NuNrNoNmNlNkNkNkNkNkNkNkNkNnNuO$O2OCOUOhOzP.P<PHPOPRPRPRPRPRPRPLP=P&OiONO6O#NuNpNkNgNdNbNaNaNaNaNaNaNaNaNaNaNaNaNbNcNeNgNjNmNpNsNwN{O!O&O*O/O3O8O<O@ODOHOLOOOROUOXOZO^O_O_", "NBNGNTNiO%OAObP&PHPjQ-QKQfQ{R.R7R9R7R6R6R6R6R6R6R6R6R6R6R6R6R8R<RCRJR<QUP[OpOWOYOZO[O]O]O^O^O_O_O_O_O_O^O[OYOUOQOLOHOCO?O;O9O7O6O6O6O6O6O6O8O<OCOJOQOXO]O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O^O[OXOVORONOJOFOAO;O6O0O+O%N|NvNqNkNfN`NZNVNRNNNJNGNCNBNB", "O_O_O_O_O_O_O_O_O_O`O`O`O`OaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaOaO`O_O^O^O^O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "LkLmLpL{M-MEMbN+NHNaN|O6OGP)PKP_PkPuP|Q!Q#Q!P}PuPqPnPlPlPmPnPqPuP|Q)Q4QOP}PVOlN[NaN@N(M}N%N)N.N8N5N6N3N6NCNWNqO6OYO{PEPfP}Q6QFQLQNQNQPQVQbQtR+R7R<QhQZPYOhNfO#OKOgP)P-P3P:PAPFPIPJPIPEP=P3P+OPN~NRN(MhMTMLMJMNMNMCM1L~LpLeL_L]L^LaLeLjLpLwL~M'M.M7M:M<", "NpNrO$O8OPOpP4P[Q&QLQqR0RMS.SYSqSwSzT$T+T3T<TFTXTaThTmTrTsTsTrTqToTlToU!TnT0RdOnP'P7PMP`PVPLPFP6POPCP;P5P1P*O|OXOYOcOhOhOoOrOvO{P&P(P%O|OsOgOZOPOJOTPhQ!QEQYQhQjQcQZQ[Q[QZQYQWQSQKQ>Q*PmPNP+OfO;O!NhNRN@N1N$MtMiM_MUMJM@M8M0M*M$L|LyLvLtLrLpLmLjLbL^LW", "O_O^O[OWOQOKOEO=O6O/O'N~NxNrNnNlNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNlNpNyO2O]O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "QmQlQhQ`QSQ?Q)PhPPP=P'OrOdO3NvNgN^NVNPNNNMNNNONVNXN[N]N]N]N[NYNVNPNINENAN{OKP-Q$Q#Q;QOQUQRQOQKQDQFQEQGQCQ3PyPZP4OjOBNtNON3MvMeM^M]M]MZMVMNMEMAMIMYN5NROIP0P{PkPOP=P(P%O~OyOsOoOmOlOnOpOvO~P'POPrQ4QRQgQsQwQvQpQmQrQ|R(R0R5R6R4R0R+R%Q{QtQmQeQ_QWQNQKQJ", "QYQSQ9PpPAOdO$N:MMLdK|K@JeIpI5HpHfHcH^HVHNHFH=H,H%G|GwGrGqGqGrGsGuGxH-HeIoK7LqOPO<O-NvNeNnNwN}O/NtO!O*O/O5O>OKOqOtOpOpOsOpOpOnOjObOaOdOiOrO{P%P(P'OtNdNIN(MsMeMdMjMqMqMqMqMrMtMxN!N.NANXNuO9OYP%P>PVPnQ$Q6QGQWQgQuR&R5RCRQR^RiRsR|S(S/S5S:S@SFSKSVS[Sb", "O_O`OaOcOfOjOnOsOwO{P#P'P+P-P0P2P2P2P2P2P2P2P2P2P2P2P2P2P2P2P2P2P2P2P2P1P/P)OyO`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "YYYPY<YOYXYzYCYjY[Y8Y)YGZ'Z/ZQZj[&[C[d]%]>]R]d]z^$^(^*^*^&]|]p]]]A]/[y[B[[[H[K[DZKZeZ|[A[0ZoZZZmZ9[3[&[$Zv[#[6ZbZUZRZIYiZWZdZoZz[([$Z{ZuZoZoZ{[:[M[~];[fZSXkX?W{X/XBX<X5X+X#WyWtWsWwX%X4XGXiY&Y:Y^Z)Z9Z+ZZZmZtZ{[2[J[b[U[K[F[C[A[A[C[I[S[c[u])]8]E]@[~", "SASGSDSFS@SISISLSDS.RvRqRdR0QuQuR%R/R3R7R:R=R?RDRGRIRKRORPRORNRKRHRJRGRSSaT8TJSHSRSrS~SsShScS]S_S;S5S=SCSNSVScT'T$T&SxT(S|SySvStSsSsStSsSqSoSnSmSmSxSwSvScRzS,S6S6S5S5S5S5S5S5S6S8S;S>SASASDSLSSS[S`SaS_S`S^SYSTSUSYS[SZSXSXSXSYSYSZSZS[S^S_S`S`S]SXSN", "NTNSNZN]NhNbNeNfNqO-ODOLO]P6PQPTPKPFPGPHPJPJPKPJPIPIPIPMPPPUPZPaPhPjPqPdOXO%NsO}OrOROFORO^OcOhOgP,P3P*P$OuOkO_O;O=O9ODO6O=O@OAOBOBO?O?O>O?OAOAOAOAO4O4O3ODP+OvOiOgOfOdOcOaO_O^O[OXOTOPOLOKOGO>O6O-O(O&O'O$O%O(O+O(O$N}N|N{NyNvNsNpNmNjNfNaN[NWNTNNNKNG" }, RE = { "PwPwPwPwPwPwQuQuQqR#R(Q~QrQ;PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQoQ&QSQ[Q^Q>PwPwPwPwQ,QFPwPwPwPwPwPwPwPwPwPwPwPwPwQ3PwQ/Q:PwPwPwPwPwPwPwPxPwPwPwPwPwPwPwPwPwPwPwPwPwPzQ=P{PwPwPwPwPwPwQ@QcQ}R4RCRMRTRVRRRHR;R,Q{QoQuR=", 0, 0 }, RW = { "OLOTOcO>NsNAMVLlL=JNF3D>D^DLEWE_EcFxHAI?IwJ8JHJOJMJIJFJ?J7J*IsIRI#HXH4CqILI}J=HbH{HzH|J(I{IWI,IMGeI;HwH|I$I@J(J/J~L#L9M*M+MBMNMNMLMVMZM[MWMKM7LzLkL1L-L[LZK?N@TJSERQSWTVUQV9VmW#VbUlTGRnQ<OYOHO'NlNQNEN4M{M]M<LxLWL:K|K]KBK/K!JvJqJmJhJcJ^JZJZJ_JpJzK-", "M-LmL<LxLcLyKDK?IlH,GHGfHKI/IBI2HrHoI*IIIfIzJ)J.J+J&J!I}I{IyIrIcIQIAI(H1G,FJGQL'JtI}IRI~IeI3HuI3IIJKJRJTJ;J)J>IsK%LLN%O!OAO_OnOvP#P$P!O|O|P!P)P5PKPJP)P=MMHJGfGMGdH$G~H#H%H(H)H+H.H3HAH_I,JoJjKlLvM+MSMBM`MKM,LyM4M]N%N&N.N?NPNbNqN}O-O=OPOhP!P7POPMP-", "PIPUPkPHP:O~O_O1N[LhHBFJFoF`G|H$H#IAJsKxLWLyM-M4M2M-M)M!LxLlLWL5K_K3JiE{KiL5LnMcLiL#KaLkLZL,KWL!JAL8KzL!KzL/LuLoMsNtO?OYO]O_O_O_O`O_O_O_O_O`OaOdOhOoOhOhO@MXPFVKUATHUPVQWPX;XsY*XfWkV=TXR}Q,P~PSP3P%OxOtOkOaOTOEO;O7O8O/O+O,O0O6O<O@OFONOWOdOoOzP&P#Oq" }, LS = { "VxVyV_VGV&UtVKW2W]WiWvX8XuYfZGZeZlZOZCZEZLZVZaZuZ|[%[([%ZrZm[%[2ZZZ!X~WRUyTES:R|T6USU}VOVrWTXHYDZ4Z]ZaZUZQZQYSXNWJVZV;VOV~WTWfWpWmW^WXWUWVW`WwXCXdY:YjYHX:WUWSW>WFWOWdWtW|W|WwWlW]WMW@W6W2V~W!W,W<W&WgWuX9X^XuY&Y-Y2XzXvY+Y5Y4Y4Y5Y7Y0Y/Y3Y<YIYPYNYLYH", "LqM!MAMhNEOCP8P^PbPLP'OHNNMQLiLAL1L9L=L?L@LBLDLJLNLRLWLeLmLvL|M2MfNJO7P4QNQpR+R,R4Q}QOQ-Q#PrPHOYNZMqMLMCMVMyN[O3OCN~N8MPM&LmLdL_LZLXLWLSLLLCL:L1L'K{KkKtL3L0L:LYLPLFL=L5L0L,L+L+L-L0L3L5L4L1L3L$L$L3L(L&KzKmKdK^KWKPKNKJKDK@K@KAKBKDKFKIKKKMKOKTKaKhKt", "PIPDP/OoO8N4M9LsLrM-MUN6O2P1PyQFQXQTQTQWQ[QaQeQnQsQxQ}R*R.R2R;R7QqQAPgO|NsNvO*O,NXNONoO%N{NyO6OtPcQ>QTQPQ0P_OrO1NrO-OlPKPnP{P{PwPlP^PXPUPUPXP[P`PdPhPsPePDPCP5OoOwO~P(P.P1P2P2P/P+P&O~OzOyOzOvP(P'OrP#P%P0P?PIPPPYPbPgPmPwP}Q$Q'Q*Q-Q/Q2Q6Q:Q>QAQCQEQL" }, LE = { "Q/P|Q7QYRVTOVmXRY<Y2XYWVV!T5R^QXPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQ=ReT9U{WpYnZS[9[:ZQYiYXYHY:XoWmV)T/ReR'QuR%RISnTvU6TSS6Q~Q9PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQ/PwPwQ[PwPwPxPwPwPwPwPwQ5Q;Q&PwPwPwPwPwQ&Q-Q/Q*P~PwPwPwPw", 0, 0 }, LW = { "N?NKNDN-MYLPJ2G3EJDoD]DWDUDNDCD6D'CwCrCpCoCnCoCrCsCsCtCuCvCvC{C|CvChCNC.BiBFB2B8B9B;BTBmBzC/CFC]CkCsCuCsCuC{D>E'FhI]LQN8N}O4O,O!N{O-O1O.O#NkNNN,MtMdMAN9MGK+JSJTI}IHI#HbHQHRHaH}IFIqJ?JkK2KaL6L~MJMaN'N2MyM[MGM>MBMMM[MpN+N>NNNYNaNdNcNaN]NXNVNVNZN_Nd", "P.PRP|QPR_TTV+VEUpTwSmR^QTPcP1OtOfOaObOcOcOcOcObOaOaO`O`O`O^OcOkP'P?PQPYPRQbRsSVS+R]Q~QCQ/PvPZP@P6P<PFPMPCPDQ.R2SBSvS@R9Q=PNP+OsOqOyOzOuOlO_OPODO5NwNCNlP-PNOGMrMMM.LjLQLBL=LBLOLfM(MSN+NhOUP*P#P.P|P+P*P%O}P(P5PAPKPxQ(PnP`P_P]PXPRP[P]PVPIP5P)P'P(P+", "OUOPONOQOgPVRiUfWPX$WnW,UwTNS)QoPcP5QTSZTbTVSuQvQ5PgPKP+P$O,Q8RDTYVyYI])_o_$^7]B]I]P]W]b]_]9[IZ7Y/XTXLX`XEWnWTV~U^S4PpO^OAOJOTOYOZOWOWOXO[O_OaOaOaOaOZOhO`P!ORNfN=MkM<LrLZLWLgM)MQM~NNNxO=O[OhObO`O]O[OZO]O_O`OaOaO`O^OXOUOSOPOOONOOOMONOOOROVOXOXOWOV" }, RH = { "PaP`P^PeP{Q@QiR7RbS+SvTMTrU+U2U/U&TvTbTeTgTjTlTpTrTtTvTxTyTzTOS@Q]OVM!K1JhJMJ5J7J9J:J:J9J9J9J9J9J9J9J9J:J>JOJhK%K>KjLCL~M^NOOROIOJOMOGN(O;R#TFUEU9V-V>VQW&WeX>XnY8YUYiYoYoYoYoYoYoYoYoYoYoYmYhY_YSYDY2X{XcY3Y^YuYiY,WxVFToSLRKQuQiQ[QOQBQ6Q*P}PtPfPbPa", 0, "PWPVPRPPPVPdP|QBQrRMSHT.T[TpTjTMT%SZS<S?SASDSFSKSMSOSQSTSUSVS2R*POO'NGNONuOAOIO@O:O5O0O+O'O$N~N|N{N{N{N{N{N{N|N|O$O3OIOcO{P3PDPDPDPEPFPWQ:R!R(QAPVOyOYO^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O^O[OXOVOSOOOKOGODODOJO]O|P>PSP[P]PYPYPXPXPXPXPWPWPWPWPWPW" }, RK = { "J@J<J2IyISI(HXH2GtGiF|FOF,EnEYEPESEcE|EyEuErEoEiEfEdEbE^E]E[EQEPF*GhK!MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAM@M(KqI^IlIjIcIXL,K-H~HaJJMAMAMAMALoKwK3JXJ-IjIUININININININININININIPIUI`IlI|J3JKJgImHJFyEYD]D4DCE%F!G#GoH-HHHcH}I8IOIeIxJ6J>J@", 0, 0 }, RA = { "SzS~T-T<THTOTOTET,S`S)RVR;R8RIRhS*SASQSQSQSQSQSQSQSQSQSQSQSRT4UbW$WKVsUgU/TVT,T,T-T/T0T2T3T3T3T3T3T3T3T/T$S}SwSlS|T$SxSWS*ReRER>R?RCRGR^R~R)P/MtK<J3JrKSKqL/LALMLULYL[L]L]L]L]L]L]L]L]L]L]L]L[LYLVLRLNLHLALSM=NHOmQER|T?U7U`UgUSUAU/T{TjTZTKT>T3T#S|Sz", 0, "NgNhNlNnNjN^NHN+MeM<LoL]LXL[LdLnL|M-M5M5M4M4M4M3M3M2M2M2M2M2M3MWNhP/PfPTP7OsOjOoOrOuOxOzO|O~P!P#P$P$P$P%P&P(P*P.P-P&OsO]OFO2N~O!O!N~N}NlN,M`N/NhO,OPOaO`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O`OaO`O^O[O[OZOPO9N|NjNcNdNdNdNeNeNfNfNfNfNgNgNg" }, LH = { "TDTHTSU8UIU.TKSRR]R$QyRQSOT8TnU9USUdUkUnUpUrUtUxUzU{U}V!V#V$U^V!X3Y^YPXDW=W@W=WmWrWwW{W~X#X!W~W}W}W|W|W`X2XNX<WQVAU*SsRhSWToThT[T]TbTWT.SBQxQWR$R>RPRdS#SDSYSmS}T.T7T<T>T>T>T>T>T>T>T>T>T>T=T:T6T1T*T!SuSkS_SQSCS5S%RrRaROR_S!SQT*T^U)UBUIU?U'TcTLTFTD", 0, "N|N~O$N~NsNZN6MlMKM7M2MGMsNYOKP;PxQBQPQRQSQUQVQYQZQ[Q]Q_Q_Q`Q6NmL/M#NeOAOJOROOODO>O7O1O,O'O#N}NzNyNxNxNzNwNtNtN|O.O<OCODOAO;O;O;O;O;O<O?OCOJOMOLOKOHODO?O;O8O5O1O,O)O&O%O%O%O%O%O%O%O%O%O%O%O'O)O+O/O2O6O:O?OCOGOKOOOROVOYO[OYOSOIO=O1O'N}NzNyN{N|N|N|" }, LK = { "J%I~ItHQGIF]F<FGFoG9GCFyF'ENE0E$E$E(E'E#D}DzDwDqDnDlDjDfDeDdDXC[CADNG!JNMAMALWKDKCK@K=K;K:K<K?K@KBKBKBKxJ{IOH8G]GnHkJaLzKfIcIbIqInIgIgItJ?KrKbJ0H}H&G;FUExEME#DYD7CzCiCcCcCcCcCcCcCcCcCcCcCdChCoCxD&D4DCDUDiD~E8EPEjF(FDFaFDF,EvEnEvF5FeGFH1HzI[IxJ!J%", 0, 0 }, LA = { "PSPSPQPxQbR`S]TFTtU.U6U3U.U%TmTNT.SsSjSlSlSmSnSpSpSqSrSrSsStTIToRUP$M_K]J!J:KqLVLVLVLULULTLSLQLPLOLOLOL4L@M:NQOhP]PpP,NjMxM.LuLqLqLtM-MnNiOoQ'RFSVTXUIV%VIVdW!W<WTWgWtWyWyWyWyWyWyWyWyWyWyWxWuWrWlWfW^WTWJW?W3W'VvVhVXVIV:V3UxUQT{T:SPRfR!QEPwP`PVPTPS", 0, "P/P.P+P(P-P>P`Q.QVQqQuQWQ!P@ObO2NpN^NWNWNWNWNWNWNVNVNVNVNVNVNcO|P-OFOUOgOnOgOfOiOkOmOoOqOsOtOvOwOwOwOwOyOtOpOqOtOvOuOuOwOxOxOyOyOyOyOyOyOxOvOrOqOqOsOvOzO~P#P&P)P,P/P1P2P2P2P2P2P2P2P2P2P2P1P0P.P,P)P%P!O{OwOsOpOlOhOeObO_O]O_OdOlOtOzP!P&P)P,P.P/P/P/" }, RT = { "O]OwP@OJOHNnOwOEPFQlRcRPQTQ#O^O(NdMoLoL)KYKCK;KIKUKcKlKuKxK}L*L@L^LvM0OSO)O^NnJTLvN&NYM^MgN8NMMwMrKtKkKgL5LbLtNONeNnNgNXN[NUNKN>N+N(N)N&M{MnMcM]MPMvNKNkOcR>Q^Q5PGOZOdOpP#P3PGPVP_P^PRPDP6NuOqOYO/OYOVP$OuP7P]PvPlPTPBPXPePePaPZPSPMPDP6P#OiOQO;O%O*OR", 0, 0 }, LT = { "MPM.LaL0JoH@E{DtDhEEFdHIJ<KqM'N(N}OQOsP,P?PPPaP{Q(Q.Q2Q<QLQLQ&P+NoMpM!KyJ5J<JNI|H}H6H?HNHIHhIOJVKiL~N#N]NEMoLaK_K+KELAM=M{NLNYNaNWNGNGNONdN~O:OHOVOjPGOgO'N=N+MPMkN)NFN^NjNlNdNVNEN4N!MoMbMRMDN!M~M&N#N'N:NSNeNpNtNuNQNINdNqNnNlNkNlN`N]NbNnN~O(NtNgNO", 0, 0 } },
			roll = "NZNTNNNINBN=N7N0N*N$M{MtMnMhMaMZMSMMMGM@M:M3M-L}LwLqLjL^LWLQLKLFL@L:L5L/L*L%K}KxKsKnKjKfKaK]KXKUKQKNKKKHKEKBK@K>K<K:K9K8K7K6K6K6K6K6K6K6K6K6K6K6K6K6K6INH$G*E)C?AWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAWAW", drop = "R:R>RHRYRpS,SISiT,TMTnU/UKUdUxV*V2V7V;V?VDVGVKVRVUVXVZV_VaVbVcVdVeVeVcV[VRVJVFVGVJVNVSVWVZVZVZVZVZVZVZVOV1U`U&T?SSRfQzQ7PYP+OjO_OaOfOjOoOtP.PcQPRLSNTMUCV(VYW0WbX0XTXlXuXuXuXuXuXuXuXuXuXuXsXnXeXXXIX8X%WlWTW:V}VbVDV'UgUHU+TkTMT2StSZSCS-RwReRVRAR<R:", ahead = "O_O_O_O[ORODO2NzNbNHN.MqMWM?M*LuLgL^LZLZLZLZLZLZLZLZLZLZLZLZLlM6MoNVODP1PuQOQuR&R&R&R&R&R&R&R&R&R&R&R&Q~QpQZQ@Q#PbPDP*OrOdO_O_O_O_O_OdOtP0PNPqQ6QUQqR'R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0R0", side = "O_O_O_O]OUOLO?O0N|NjNVNCN1M}MnMaMWMPMNMNMNMNMNMNMNMNMNMNMNMNMQMZMfMuN(N8NHNUNaNgNkNoNrNuNxNzN|N~O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!O!", yaw = 0, } },
}
]=] })
table.insert(NEW, { path = "ReplicatedStorage.WeaponStyles.Sabre", source = [=[
-- Elysium: the Sabre's own way to fight (light chain, heavy, critical), cut out of the approved films.
-- Made by tools/animlab/styles_bake.py: do not edit. Movesets lays it over the moveset of the same name.
return {
	guard = { R = { 0, -2, 0 }, W = { -12.3, -10.3, -0 }, N = { 9.2, 11.3, 0 }, RS = { 89.6, -11.7, 3.6 }, RT = { 68.3, 0, 0 }, RE = { 54.7, -0, -0 }, RW = { -78.1, 9.4, 15 }, LS = { -7, 13.7, -7 }, LT = { 4.9, 0, 0 }, LE = { 78.7, 0, 0 }, LW = { 18.4, 0.1, 1.5 }, RH = { -3.3, 0, 4.2 }, RK = { -27.9, 0, -0 }, RA = { 31.2, -0, -4.1 }, LH = { 33.8, 0, -2.4 }, LK = { -35.3, 0, -0 }, LA = { 1.5, 0, 2 } },
	light = {
		{ id = "SabreRidingCut", type = "slash", f = { 28, 3, 20 }, pause = 18, zone = "high", lunge = 1.85, gap = 3, fastest = 1.083,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,13,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51},
			pose = { R = { "O_OaOeOlOsOzP!P&P'P'P'P'P'P'P'P'P'P'P'P'P'P#OuOfOTODO9O3O0O-O+O*O*O+O+O+O,O/O2O7O<OBOHOMOSOWO[O^O_O_", "OJOCO2NxN]NDN1N(N,N6N:N:N:N:N:N:N9N7N3N-N&N-NJNwOOP*P[Q&QPQzR:RCR>R:R6R1R*QxQeQMQ3PtPWP<P#OkOYONOJOJ", "O_O_O_O^O]O[OYOWOVOUOUOUOUOUOUOUOUOUOUOUOVOWOZO^O`ObOdOdOdOdOdOdOcOcObObObOaOaO`O`O_O_O_O_O_O_O_O_O_" }, W = { "N?NHNXO!N{O*O5O>OBOCOEOGOLOOOQOTOWO]OdOmOxP*P8P=P;POPEP.O>NxO'O&O*O0O:ODOPO_OoP!P4PDPTPdPpPzQ#Q&Q%P|", "NSNMN0McM,LUL)KiKcKiKoKsKwKxKwKuKsKpKkKeK^KTKQKhL3LPMLNgP@Q'QlRPS'SHSVS^S]SOS8RvRPR&QVQ*P[P2OkOLO7O+", "O_OcOmO{P/P@PNPXP]P]P]P]P]P]P]P]P]P]P]P]P]P]P[PVPNPDP3OyO`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "P_PVPGP&P#OqOeOYOUOTOSOQOMOKOIOHOEOBO<O6O-O&O$O-O;O8OHO]P<PXPPPQPOPJPBP;P1P%OtOdOROAO1O!NrNgN_N[N[Na", "PtQ&QZRHSFTAU1UfUuUoUjUgUbUbUcUdUfUjUnUsUzUuUUTnSnRwQOOtMzLoKnK%JRJ3J'I~J%J:J_K1KiLIM-MmNMO)OXO~P9PC", "O_O]OUOMOCO9O1O*O(O(O(O(O(O(O(O(O(O(O(O(O(O(O)O,O1O7OAONO^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "YFYEYQY|ZSZs[&[;[V[s],]<]Q][]_]a]`]_]Z]T]K]C]@]L]c]s]'[@[C[IZEX}XNX3WhV~UVT/SCS/STT:T|UKUeUuVNVzVzVj", "NENaO5OlP-P4P3P2P1P+P&P!O}P#P&P*P0P7P@PKPXP]PLP#OWOYP5PoQ'Q=Q:Q9Q/Q-Q6QFQRQEQ#PZP;P'O|P(PAP|Q[QjQNPu", "P&OrOLN~NjNnNyO&O1O@ONOZOmOxO|O~P!O~O|OwOqOsP-P_Q1Q5PfP8P/P&P4PAPWPgPkPiPnQ4QmRWSIT*TBT5SjRoQnQGQOQt" }, RE = { "UYU-T!RRQJQ!PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQ_RGQ_PwPwQ[QDP}PwQBRZT)U5V*VcW(W+VRUMSXQ_PwQ;RC", 0, 0 }, RW = { "G1G)G+G<GIG<G$FwFtFqFmFiFeFgFjFmFrFxG#G+G4G8G0FvFtG0FrFWF]F^FdF)EyEqEbEREGE=E5E/E0E<E]F:G$G_GoGpGtGs", "PaPHP%O0MYKwJmJJJNJdJrJ|K*K/K2K3K4K4K3K1K.K.K2K:K5K*KYL,L_M3MJMgN<NqO<OTOTOFO9O/O+O.O8OOO{PwR$RQR8QM", "Q<PxP?O)M:KKJ;IsIoIuIwIxIyI~J&J+J1J8J@JIJRJUJNJ9J4JJJOJVK(KTKwKSL@MNNRO<O9N]M|MKM?M[NAO6P+Q9RKRwRTQK" }, LS = { "NuNyO$O,OJOuPHPwQ@QbR%RFS*ScStSsSPRiQnQ<P{PcPNP:P%OoOTO9NwNJMaM)L`LJLULqL6K=I=HqGKFVF6F0F:FQFvGGGsH?", "Q/Q=QYQ~RMRqS*S0S)RvRdRSR<R/R,R*R*R.R8RJR`RqRyRvRnReRXRKRLRcS*SISOS:RoRLRiSIU]T{UFURUTUTUQUJU=U)TmTN", "NuNoNkNaNbNYNNNGNCNFNPN^NwO/O5O8O4O*O#NzNrNdNON4MwMcMALqL?K`JWIVHqHSHcH}HjHAF@GVGcH6HrIPJ,J`K1KYK|L<" }, LE = { "X5X;X9X5X'WmWSW=W,V{VlVYV-UaUUU_V0W&X.XUXaXcXbXaXaXbXbXbXdXcXNWfVNT|S@QuQ`QxS[RaR{S6SOSlT,TGT]TkT~U<", 0, 0 }, LW = { "Q_Q^Q]QXQYQXQXQVQRQLQEQ?Q6Q1Q/Q.Q0Q4Q<PyPcPWPQPIP9P!OIN`N*MdM?L}LkLaLgMhNQO5OxPEPqQ;Q`R$RBRZRnRzS#Rv", "O`O_O^O^O]O^O`ObOdOeOeOdOcObOaOaOaO`O`O_O_O`OaOcOfOmO~P9P>P>P9P.O~OsOmOdOZOWOYO]O`OaOaOaOaOaObObOcOc", "OnO`OQOHOHOQOjP+PLPiPyPzPkPSPGP<P2P'OtOANtNTN<N!M_M3LWL5LaM'MUN-NZO#O5OIOwP<PRPFP:P,O|OsOnOlOnOrOuOw" }, RH = { "O=P;PjQ*Q:Q=Q/Q.Q#PrPmPoPrPuPwPxPvPKQNSJUAV.UIU?UFU%URU}VAV[VlVuVvVrVmVhV]VFV'UYT~TOTXTcTmTxU$U,U1U1", 0, "P,P>PfQ4QQQSQ3PWP!OWOIOHOHOHOHOHOIOZPRQ/PpOrO3NnN^O,OXP%PSQ(QTQqR#R0R=RIRORLRAR1Q|QmQdQZQQQJQDQ@Q>Q>" }, RK = { "L[JaIwIcIpJ-JEJ(IyI~J!I{IuIoIlIiIhJ#H9FxFlHEKnMAMAMAL;KAJRIoIBI-I,I3I<IEIXI|JTK@LFMAMAMAMAMAMAM>M9M9", 0, 0 }, RA = { "S&ScSkSVS7R}S#SES[SeShSjSmSpSrStSwT,TLSWQiOOM#JdJ^LQMVN)NUN|O9OBO@O;O6O0O%NqNWN6MfM%L<KPJfJ#IHI#HtHt", 0, "O5O!NYN3MxM{N@NzOQOwP(P)P)P)P)P)P'OtO%NaO2OeP#P2P9P!OdONO:O)NwNnNgN`NWNPNHNAN:N4N.N,N4N=NENMNSNXNZNZ" }, LH = { "S@S>S5RuR7R^RkRzS,S3S(RjRnRqRsRtRuR_R(Q&OQMLL[L*KkKbKlKuK}L'L*L&K}KwL#LONhPdR*RiRZR2QeQ:PoPHP(OnOeOe", 0, "OFO8NpN;M_M#LlLuM:MnNHNfNfNeNeNeNfNuO7OfP:P^PqPmPWP;P#OoO]OKOCOHOWOgOnOkO`OJO/NzO$O8OJOZOiOsO{P#P%P%" }, LK = { "KnKiKfKxL_KOJiJ-I_IMIZJ.J'I~I{IxIrI_ISIqK!M=MAMAMAMAMAMAMAMAMAMAMAMAMAMAJIHNGbGcH8HeI:IrJMK(KZL#L1L1", 0, 0 }, LA = { "OnOrOyOxOfP#P@PhQ/QLQ_Q]Q_QbQcQdQjR7R|SaT'SbS2RhRMRIR`RxS5SNScSmSlSeT5U#V'V&UMTmTKTCT6T$SlSTS?S/S)S)", 0, "OsO~PAPrQPR#R3R*QiQ?PrP[P[P[P[P[P[PPP6OjO7NsN`NdNuO0OFOVOiOzP(P$OvOjOdOfOnP%P;PGP>P*OuOdOUOJOBO=O;O;" }, RT = { "W)V`UdTCS/R:QWP{P?OdO4NkN6MtMiMaM[MVMUMUMXMYMVMQMLMXM$LHKsKAKDLYLfL_LxMfO@Q5RyTeV[XCYSYqYQWlUcTzU<V/", 0, 0 }, LT = { "P3P2P?PUPwQ4QCQDQ7P~PkP]POPNPMPHP:P)P%P.P;PDPBP6P%OpOYOCO7O8O:O@O?O5O4OAO.NvN|OiPrQ^R$R6R@RCRAR;R0Q}", 0, 0 } },
			roll = "MdM^MXMSMNMKMGMEMCMBMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAKYK6L!L!L!K|KrKcKMK3JrJOJ)I^I1HaH1G^G,FWF&ERE#", drop = "Q2Q4Q:QBQLQVQaQiQoQsQwQyQ~R%R'R)R,R/R2R7R<RERSRgR|S4SIS[SqT+T?TNTTTTTTTTTOT@T*SkSJS'R`R<QyQ]QFQ7Q2Q2", ahead = "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_OaOrP7PeQ;QsRKR|SDS[SaSaSaSaSaSaSaSaSaSaSaSaSaSaSaSaSaSaSaSaSaSaSaSa", side = "O_OfOxP6PVP{QBQcQ~R3R:R:R:R:R:R:R:R6R.R$QtQfQWQHQ;Q0Q(P}PtPlPdP[PSPKPCP;P4P-P&O}OwOrOmOiOfOcOaO_O_O_", yaw = 0, } },
		{ id = "SabreBackhand", type = "slash", f = { 34, 3, 9 }, pause = 23, zone = "high", lunge = 0.1, gap = 3, fastest = 1.361,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,14,17,21,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46},
			pose = { R = { "O_O^O[OYOUOROOOMOLOLOLOLOLOLOLOLOLOLOLOLOLOLOKOIOFODOBO@OAOHOQOZO_O_O_O_O_O_O_O_", "OJOTOqP;PjQ=QiR/RCRERBRBRBRBRBRBRBRBRCRFRJRNRCQ{QCP`O|ODNyNNN'MiMbMgMlMqMtMvMwMw", "O_O_O_O_O_O^O]O]O[O[O[O[O[O[O[O[O[O[O[O[O[O[O[O[O[O[O[O[O]O]O^O_O_O_O_O_O_O_O_O_" }, W = { "P|PqPdPUPFP7P'OvOlOfOcOaO`O_O`OcOeOgOiOjOlOlOlOjOfOaOTO;NxNUNCNTNtO6OOO^OfOkOoOp", "O+O<OsPhQmRyT!TuUPUdUjUoUuU~V,V5V9V;V?VCVIVOVWVZVJUrU1S|R=PZOWNiN'MSM:M=MHMQMWM[", "O_O[OTOHO;O.N~NtNmNkNkNkNkNkNkNkNkNkNkNkNkNkNkNlNpNxO$O3OGO^O_O_O_O_O_O_O_O_O_O_" }, N = { "NaNiNtO$O1O@ONOZOdOiOkOmOnOnOmOkOjOhOfOfOeOdOdOgOmOqO|P2PJP_PfPRP7O}OjO`OYOUOROQ", "PCP(O3MsL?JaI-GnF{F{F{F{F{F{F{F{F{F{F{F{F{F{F{F{G5HIIhKKMKOMPrQyReS5SLSIS?S6S1S.", "O_OaOeOlOtO|P&P-P1P2P2P2P2P2P2P2P2P2P2P2P2P2P2P1P/P*P%OyOmO`O_O_O_O_O_O_O_O_O_O_" }, RS = { "VjVbVhV{W/W-VxVLV?VMV`VpV}W.W9WJWVW]WdWjWoWfWVWQWwY'Y3Y{ZtZ|[(ZyZ~[.[>[>Z?Z2ZFZ^", "PuP6OKNgN7M|MuN/NWNqO%O3O<OBO:O4O4O2O-O#NrO%ONP?QKRXS#S@SOS*S:S;S&RhRMR:R<R?RBRE", "QtRFS!SVSyT'T!SZS$R^RER0Q~QpQrQzR#R(R3RBRXROR.QEP@O<NzNdN]O,N~O&OAOcP%P>PAPCPFPI" }, RE = { "RCSdUBW%XGY7Y[Y7WiV~VUV2UtUZUYUTURUWUgV&VOVDUiTQRlPwPwPwPwPwPwPwPwPwPwQ/R<RKR7R!", 0, 0 }, RW = { "GsGcG;FQEWDhD+D(D|E(DqDaDTDBD3D)C~CwCmC_CNCVCsDME5EoF!E}EzG=G:G>G5G=G]H$GuHOHtI4", "QMPPOAN4M?LfL=KpL,L?LNL`LpM)M6M7M6M6M5M3M0M2M5MBMgNHNeNfNgM!LdLVLVLGL-K`J`JEJUJl", "QKP&N3K|IgGwFUFEH$H>H#GkGYG=FyF_FJF7EzEUE,EBF1GjI~LEM=M<M<L(KhK`KUKQK]KdK#KNKxL?" }, LS = { "H?HHH;H9HTI/IqJNJzKAKZKgKkKbKEK,K(K*K/K5K:K5K(JvJhJjJzKBL0M@NOOAOzP<PcQ/QVQwR2RI", "TNT#S;R<Q.OzNqM|MKMAMIMYMoNJOUQ)Q^QhQ_QGQ,PxQ#QRRLS]T~V3V}WCWOWMW9VmV8U^U.TgTLT;", "L<LLLHL1KlKHK*JmJWJRJLJ<J$IAH,FNEqEdEiE{F2F7F1F'EvF)FGG/HMI~K0KrL0L=LLL]LtM3MNMb" }, LE = { "U<UsV[W=WgWxWuWgWVWGW6W*W&W0WTX#X,X#WiWEV{VUV<V6V?VKVaVtVvV_VGVEVWVxW'V}VlVZVKV9", 0, 0 }, LW = { "RvRkRcRWR>QvQKQ!P[P@P-O}OuOkOiOuP!P#P$P&P+P1P6P;P?PKP|QbRSS>SiSnSYS%RLR&QfQOQ?Q4", "OcObOaO^O]O[O]O^O_O`ObOcOcOcObO_O_O_O`O`O`O`O_O^O^O^O_O^O[OaOrP&P1P+O}OuOnOiOfOd", "OwOsOiOZOKO?O:O9O;O2O$N{N|O(O>OVO]OWOOOGOBOHOXOoP$P$OhOMOGOkPOQ5QoQ~Q~QuQfQSQ@Q#" }, RH = { "U1U.U4UCU]UfU/T!S+TUVxW)VaVgVnVuVwVwVjW9VOU>T.RrT7TgTyU.U4U2U'TuTgT[TTTOTLTKTJTJ", 0, "Q>QXRASHTcUIUIUIUIUIUIT3RxR}S&S,S.S,RgU-UIUIUIUIU6SzR|R/QFPYOnO.NWN-McMAM'LtLnLn" }, RK = { "M9MAMAMAMAMAMAMAMAK*G(ELEBE;E2E*E(E%DtDBE1G-IuMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMA", 0, 0 }, RA = { "HtHmHOGVEtDqESGxK&MbO|QzRoRoRpRqRqRuS8RNQwPlO+M(K7KcL+L&L+L.L-L+L.L0L'KrK^KMKGKG", 0, "NZNIM~MJLzLcL;KQJ~KtMYN*NANANBNCNCNDNKMyM;LFKYJpKfLjMKN#NOO!OQO~PFPeQ$Q<QNQZQ_Q_" }, LH = { "OeP`Q=QwRaSUTDTjTzTxTwTzT}U$U*U/U0U/T~TeTET&SVR`Q=OVMHM'LhL@KrKLKEK=KcL>L}MTMmMm", 0, "P%OnO-N,M-LRLbN4P@QtRIRKRNRRRWR]R_R[R6QFP6NqM]L}LsM)M@MAM8M0M(LxLbLHLMLiM6MbMvMv" }, LK = { "L1J6I#H:GmGCFbEnE;EDENEJEFE>E6E.E+E)D~DtDrE#EUF]H5JAMAMAMAMAMAMAMAMAMAMAMAMAM@M@", 0, 0 }, LA = { "S)SoT<TBS}SNSSTJTwTaTMTNTOTQTSTUTUTYTxUJUuV&UqU[USUETZSvS>RaQ~Q=PvPvQURKS<SpSuSu", 0, "O;OOP2Q,QwR7QtPiO>N;MvMvMuMtMrMqMpMrN(NTOBPGQJR1RLR>QnQeQfQdQcQfQvR*R2R,QrQQQ@Q@" }, RT = { "V/W4XGYRZ=Z^ZbZ3Y,X^XKX8X(WtW|X?XRXaXqY&Y7XtX,V_TaR`R%OcMFM.M?MCM7M.M)M=NLNNN.Mg", 0, 0 }, LT = { "Q}QVPtP*O>NYN$MZMDMAMEMIMMMTMZM[M[M^MbMiMmMhM]MPMFMKM^N!NUO2ObOyOwO`OCO&NkN]NWNW", 0, 0 } },
			roll = "E#DQD&CYC4BnBOB5A~AnAeAaAaAaAaAaAaAaAaAaAaAaAaAaAaAaAaAa?y>U=4=4=4=F=z>l?uA2BYD+", drop = "Q2QBQmRNS;T,TvUVV$V3V8V=VBVJVUV_VbVcVdVeVeVeVVV3U_U'TNT!SeSNS:S)R{RwRwRwRwRwRwRw", ahead = "O_OZOOO@O-NuN`NLN=N2N.N.N.N.N.N.N.N/N6NENXNpO*OAOVOgOqOsOsOsOsOsOsOsOsOsOsOsOsOs", side = "O_OQO.NWMuM0LHKfK2JlJ_J_J_J_J_J_J_J`JfJsK(K?KXKsL2LLLfL}M8MSMqN2NPNmO)O>OOOZO_O_", yaw = 0, } },
		{ id = "SabreLevelCut", type = "slash", f = { 14, 3, 8 }, pause = 6, zone = "high", lunge = 0.15, gap = 3, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25},
			pose = { R = { "O_O_O_O_O_O_O_O_O_O_O_OYOQOGOAOAOHOQOZO_O_O_O_O_O_O_", "MwMsMhMXMFM3M!LqLjLiLgM2N&O)O|PSQ%QNQlQvQtQrQpQoQoQo", "O_O_O_O_O_O_O_O_O_O_O_O_O`O`O`O`O`O_O_O_O_O_O_O_O_O_" }, W = { "OpOoOlOhObO]OWOSOQOUO]OcO`OiOBNvOGO<OMOWObOjOmOnOpOr", "M[MUMEM,LkLIL'KeKJK3K&JmKAL3MRO4PuQRR?S%SWSzT*T1T7T<", "O_O]OXOQOJOCO<O8O6O6O6O6O:OAOHORO^O_O_O_O_O_O_O_O_O_" }, N = { "OQOROTOWO[O`OdOgOhOfOaO`OhOhP,PLP$P%OoOdO]OVOTOSOROP", "S.S8SVT%TYU3UgV5VSViVtVaUBSXQQOJMELCK?JTJ&IdIVIPIKIF", "O_O`OcOgOkOoOsOvOwOwOwOwOuOqOlOfO_O_O_O_O_O_O_O_O_O_" }, RS = { "Z^ZDY[Y$XvYbZfZYZWZYZ[ZbZgV=RGR*X8[M[G[<[;[B[L[O[R[Y", "RERIRIRBR=RCRDRLRZRlRxRqR/RMR?RaRzRARIR?R@RFRQRWRURS", "PIPKPSPaPmPpPwPwPsPlPiP{QlQXQoQtQUR-QzQ}QuQiQXQPQPQP" }, RE = { "R!R>S&SUSJR:PwPwPwPwPwPwQ3X5]Y]|TKPwPwPwPwPwPwPwPwPw", 0, 0 }, RW = { "I4HsGfFBEKF)GAF}G%G@G[GjGFD>@XA%E)F8F6EsE^ESEUE`EcEY", "JlJTIwIRIRIqJ@JCJIJQJZJgJmI:GMHKLXM.L}MHMwNKNzOHOaOn", "L?KwJRHuGqHaJ;ItI}JBJcJxJUFOBYBwHQJzJhJhK.L$MCNuOdP3" }, LS = { "RIRcR~S9SGSES1RnRDQvQLQ*PoPrQ(Q5Q)PlP?OuO]OPOMOQOWO[", "T;T4T7TATNT]TgTmTmTgTWT8S`R{R9QbQ;QNQ~RoSMS^SZSNSASG", "MbMqM}N'N)N(N+N3NANUNpO/O)NiNCMiLNKfJ]IZHcGsGOGJGOGG" }, LE = { "V9U}UbUHU;UAU]V)V]W4WmXGXnXwXtXkXiXmXpXeX2W9V/U#T%SM", 0, 0 }, LW = { "Q4Q,Q&Q!P}P{PyPwPtPsPsPvPqPgP?OZNhNBMrMFM'LpLfL{MqNW", "OdObO`O`O`O`O`O`OaO`O`O`O_O_OeOxP7P=P?P;P1P&OzOrOiOa", "Q#P`PAP-P)P7POPkQ(Q,PzPcP&O!MkLbL0LKLuMJM|NKNiN~O5OQ" }, RH = { "TJTPUYV}W'VWV,V'W^X@X/W(UkVIVOV@U~UOT{TQT7T%SqSdS_S_", 0, "LnLZMeOaR(SPSaS*SjR5OuNNN+NyOlPIQ!QNQoR%R3R?RHRNRPRP" }, RK = { "MAMAKZHhH5HEGeFpFbG-HTK%M$K<JbJWJZJnK2K^L'LCL^LqLyLy", 0, 0 }, RA = { "KGK,M=NnO/O9PLQ^OxN}MsL]L3MON+NBNTN`NbNWNGN<N1N)N&N&", 0, "Q_QjPiO^NjN&MdMzNVO6OYP)POO}OXO<NzNXN8M}MmM^MRMJMGMG" }, LH = { "MmMjMcMVM1M:N@R'SmSqSKS<S>SIS[S_STS?S&RkR}S+S.S(RvRd", 0, "MvMeM9L_KYK0K2J|L0MON>O#OMOgOyP5PNPePxQ0Q8PmP#O.NNN:" }, LK = { "M@MAMAMAMAMAL^HIFGF$E|F'F;FVFqG,GHGhH*HHGyGSGEGVH!HM", 0, 0 }, LA = { "SuSsSgSOS9SJT#SJT/TuUNU`URU5TlTOT6S}SmSaSmT'T6T0SvSe", 0, "Q@QOQxRNSBSiT#SxRBQ@PiP1OiOUOIO7O#NlNWNBN=NaOBP+P`Pt" }, RT = { "MgN%NtOVOnO*MfMhMTM7LvLZLYN'NJN_M/JfK3KvLbMKN*NNNSNV", 0, 0 }, LT = { "NWNcNzO:OWOqP(P:PIPTPXPKOzO;NYN#MAM+L{LrLjL]LQLHL>K|", 0, 0 } },
			roll = "D+E]G/HVIqJzKlLALSLSLSLSLSLSLTLqNXP(P(P(P$OuObOHO,Nj", drop = "RwS%SASjT;TjU5UQU]U]U[UMU1TkTIT/StSZSDS4S.S.S.S.S.S.", ahead = "O_OZOPOBO4O&NyNuNzO,OAOWOmOzO}O}O}O}O}O}O}O}O}O}O}O}", side = "O_OiP&PIPpQ6QPQZQWQNQAQ1P~PoPcPVPIP<P0P$OvOmOeOaO_O_", yaw = 0, } },
		{ id = "SabreWheel", type = "slash", f = { 15, 4, 44 }, pause = 7, zone = "high", lunge = 0.45, gap = 2.97, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,35,37,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63},
			pose = { R = { "O_OaOgOoOxP$P,P1P4P4P3P)OuO`OIO7O,O&N}NyNvNuNuNuNuNuNuNuNvNxNyN{N~O#O'O+O,O,O,O,O,O,O,O,O,O,O,O,O,O,O-O1O7O>OEOLOSOYO^O_O_", "QoQkQaQRQAQ2Q%PzPwPxPyPpP^PEP*OkOQO7NvNXNBN8N8N9N9N:N:N;N=NANENINNNSN^NeNhNhNhNiNiNiNiNiNjNjNjNjNjNjNlNqNxO#O,O5O=ODOHOJOJ", "O_O_O_O_O`O`OaOaOaOaOaO`O`O_O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "OrO{P1PKPkQ,QGQ_QnQyR'R/R(QoQUPqOXN@MkMCM%LpLbLVLOLJLFLDLELILOLXLcLnM(M:MCMDMDMDMEMDMDMCMCMBMBMBMCMDMJMUMfMyN2NHN`NtO)O6O=", "T<T:T-SwS_SFS1S!RyR}S(S*RuRQR$QAPmPQOXNfMvMLM,LtLoLrLqLpLpLqLtLxL}M&M5MCMIMJMLMNMPMQMPMMMIMCM<M6M/M)M&M(M.M6MAMMMYMfMqMzN!", "O_O]OVONOEO<O4O.O,O,O,O,O/O4O;ODOPO^O_O_O_O_O_O_O_O_O_O_O]OZOWOTOQOMOGOBO@O@O@O@O@O@O@O@O@O@O@O@O@O@OAOCOEOIOMOQOUOYO[O^O_" }, N = { "OPOHO5NxNYN<M~MiM[MSMLMMM`N$NGO)P,Q,QUQwR2RARKRSRYR^RaRbR`R[RURMRDR:R&QrQkQjQjQjQjQjQjQkQkQkQlQlQkQjQeQXQHQ5P|PfPOP;P+O}Ow", "IFIJI]IxJ;J[JxK0K8K4K-K5KXL3LyMqNXO.P=QDRCRsS4SGSLSISISJSHSDS?S8S/S%RlRXRPRORNRLRJRIRJRLRPRVR]RcRiRnRpRjR^RNR<R)QsQbQRQIQD", "O_O`OdOhOnOsOxO|O}O}O}O}O{OxOtOnOgO_O_O_O_O_O_O_O_O_O_O_O`OaOcOeOgOiOmOpOqOqOqOqOqOqOqOqOqOqOqOqOqOqOqOoOnOlOiOgOdObOaO_O_" }, RS = { "[Y[?ZNZ(ZV[U]o^#^&^%^#^'^=^D[2ZxZxZ9[H[6ZbZ*YvZ(Y}Z#Z-Z3Z2Z+Y{YaY;XzXNX6X:XCXAX?X=X<X<X;X;X:X8X4X.X$WwWsWkWMVqV7V+VPW1WmX<", "RSRTRKR3R(R1RURJRIRKRIRTRvSARIRySMSGT=TFTMT9S{S_SDS4S.S&RxRiRWRFR6R#QWQ0PoPcP[PTPNPHPCP?P<P:P9P9P9P:P9P4P.P'OoOBNcN,MbM^Ma", "QPQMQTQkQuQlQIQTQYQ_QfQaQCQ!QiQ0PSPPOSO=O(O0O>OMOZO^OWOROQOTOYO_ObOiOzP-P5P6P3P0P,P)P$O|OvOoOgO^OTOKOCO?O=O<OIOqPIPsQ.P}Pg" }, RE = { "PwQHRcS`SMRIPwPwPwPwPwPwPwPwSuSqSmPwPwPwPwQ;Q9PwPwPwPwPwPwPwPwQ$Q:QEQJQAQ)PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQ+Q^RiT=UhVgW>VyVK", 0, 0 }, RW = { "EYEEE4EKFDGfH[IPI_IGI7I'HnHkIfGwF'G,GTF~FTF?FCFYFPFLFSFdFuG&G/G,F{FuFoFmFxG#G$G%G&G&G'G'G(G)G,G1G9GBG?FzFAEaE%DZDWD|EXFBFy", "OnOqOtP.PfQTRZReRxS5SFSQSTSaQ3P>OYK~KsKZKAKHK_KxKyKgKNKIKRKcKwL-L=LRM!MHMgMsMyM~N&N*N.N0N3N3N3N2N/N*N#N$N:N[O'OIOcO~PEPnQ6", "P3PFP[Q9QsR'RCQmQoR0RGRYRnRxPeP7OQJ|KCJWIsI[IoJ?J4J!IyJ-JGJbJ{K(K&K0KTL!LSLlLuL}M(M.M4M8M;M>M@MAMCMCM8LzLfLfM6NBOmQ)Q|R0R<" }, LS = { "O[OWOFO0NnNmN~O3O>O=O0O#O#O&O=OxPEPiQ&QhRtS/RzRxRsRnRjRcRYRQRJRERBRBRIRWRhRyS=RXPcOTO7N}NnNaNUNLN>N7N-N!MXMHMRM!LgLPL<L+K~", "SGStT;TtUxVkW<WbWnWmWfW_WbWkWmWHW6WVX/X9X0X3X5X1X*W~WvWoWhWaWYWSWMWGW?W<WDWKWUWdX(XAX2W{WfWPW=W+V~VdVKV,UpUNU'TWT.SdS?R}Rb", "GGFvFOEhD+BgB1AkAhAjAoB1C)D1EiGJH_IiJzKoLHLmM)M@MSMdMsN!N+N0N3N3N3N0N)MzMiM]MPM:M/M2M2M9MCMMMVM_M]MlMsMwMrMpMmM~N+N7NCNQN`" }, LE = { "SMS_SgT=U~WLX4XmY-Y<Y;Y!XFWbVWUATzU5U`UXTvTwUAUXUmUzV&V-V/V,V$UuUdUNT|TKT!SeS:SuURV8V5V6V5V7V8V;VPVEVBV9VPV5U[UqUkUjUmUrUv", 0, 0 }, LW = { "NWO0O`P/P[Q!Q;QKQSQUQLQ<Q.Q&Q'Q6QSQwR4R8R+Q{QkQVQCQ2Q!PqPdPYPQPKPGPDPAP@P@P@P?P?P?P?P?P?P@PAPBPCPEPHPLPPPVP[P_PdPePdP`P[PX", "OaO]O[O]O_O_O^O[OYOXOXOZO]O^O^O_OaOcOgOkOnOmOkOhOeOcOaO`O_O^O^O^O^O^O^O_O_O_O_O_O_O^O^O^O^O^O^O^O^O^O^O^O^O^O_O_O_O_O_O_O_", "OQOpP(P/P*OrOOO*NlN[NXNeN{O4OKOdOyP0PEPfQ-Q:Q6Q1Q'PsPcPVPMPEP?P9P3P-O|OlO]OZOYO^OgOmOqOtOwOyO|P!P%P-P8PCPIPKPGP>P3P'OxOnOh" }, RH = { "S_SNSbT#T6T+SkUXSMS5SRT0TjU3U@UuVaVxW)W2W8W?WDWEWEWDWDWAW8W*VtV]VAV/V!UwUsUsUsUsVSWYX+X%WFV=U!SjRnR>R8R'QlQKQ&PZP1OhOIO=O=", 0, "RPRXRsS9SGS0R]R<QnR/RPRIQyQ-PGP.OvO[O>O!NhN[NVNSNONKNGNENCNDNENGNINKNNNONMNKNHNGNBN<N=NMNtONP&PFPSPQPNPJPDP>P8P2P-P)P'P&P&" }, RK = { "LyMAMAMAMAMAMAI`L*LtMAMAMAMAMALiKvKmKqKzL$K}KtKsKrKrKqKuL!L2LILfM,MAMAMAMAMAMAMAL1IlGvFLEVE?E^FDG6GvH!H9H_I1IjJKK1KpLELZLZ", 0, 0 }, RA = { "N&MQL%IsHmHsI[IQL@KzJ;IMINJ7KbLeLxLqLcLTLILGLJLKLKLLLLLKLILEL@L8L-L#KrKeK_K_K^K^LNM]NxPFQzSDTJU&U=U:U7U,TxTbTGT*ShSIS1S'S'", 0, "MGM<M.L~L~M-MDN6MtMWMFM_N/NfO4OEOSO^OhOqOwO{O|O}P!P$P%P'P*P-P0P3P7P9P:P<P>P?P@PBP:P*O}OyOuOaO=N{NjNiNlNqNwN}O'O-O2O6O9O:O:" }, LH = { "RdS2R|R?QEP<OgPOPCPHP@OGN.M6LxLeL[LQLFL<L4L/L-L,L,L+L+L.MYO)PGQOR1R>R.Q~QxQxQwQvQvQvQuQuQtQtQsQsR=RuSYT<ToU.U/TtTFSgSKS@S@", 0, "N:M{MgMkN*NYO!O,O'NqNSNCN?N?NDNMNWNeNuO'O2O5O0O,O(O%N~N|N|O!O,O:OGOIO>O5O-O)O&O#N}NzNwNtNrNpNnNlNcNZNTNUN_NoO#O2O=OCOEOFOF" }, LK = { "HMGOG`HXJ*L'M(KSKQJlJ#JpLGMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAK(I2GrG+FsG,GRGpG}G~H!H!H#H$H%H%H&H'H(H(G@FcF7F)F:FmG_HfIzK1K]KnKn", 0, 0 }, LA = { "SeSqScSHR}R9QeQHQ>QBQ=QoRQS-SuTWU)U;UHURUZU`UcUbU`U_U^V!VoW5W4VvVPV2UuUaUXUXUWUWUWUVUVUUUUUUUTUTUaUXU9T_SsS#R/Q@P]P,OvOnOn", 0, "PtQ)Q9Q;Q'PYP2P'P,P>P]PqPwPuPnPbPUPFP5P$OtOqOtOwOzO}P#P$P-P/P'OvOjOiOuP!P*P.P1P4P7P:P<P?PAPDPFPGPNPRPRPLP@P3P'O|OwOtOsOsOs" }, RT = { "NVOFQAS4T*TDSpS}SeS?S$RrRwRkTiSDQ|QWNMNzOiOeO3N=MuMTM6LtLSL3KpK^KZKKK%J]J.IqIlIiIgIgIhIkIpIxJ&J5JIJcK.KrL~NUPfS>UcWBX@X5Wy", 0, 0 }, LT = { "K|K5JjJ<I`IGIPI_IwJ-J;JGJZJmK7L$M$MfN>O!O`P,P@PMPQPPPPPNPJPCP:P1P(O{OlOdOfOlOxOpOtP+P9PDPPP_PnQ#Q<QEQRQXQ`QeQkQTQKQDQAQCQJ", 0, 0 } },
			roll = "NjNIN(MfMIM1LzLnLjLjLjLjLjLjLjLjJTHEF9DQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQDQ", drop = "S.R}RXR%QFPhP4OmO_O_OcP5Q-R8SFTEU$U?UWUnU~V-V2V2V2V2V2V/V'UwUfUSU>U*T`TBT6T6T6T6T6T6T6T6T6T6T6T6T6T6T.SvSVS/RcR9QoQOQ:Q2Q2", ahead = "O_OZONO?O-N{NoNkNqO&O@O_O~P=PRP]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]P]", side = "O_OWOFO/NrNZNINBNDNINPNYNcNlNsNxN{N~O#O&O)O+O-O0O2O4O6O9O;O=O?OAOBODOHOKONOOOPOROSOTOUOVOWOXOYOYOZO[O[O]O]O^O^O^O_O_O_O_O_", yaw = 0, } },
	},
	heavy = { id = "SabreHeavyAtTheGallop", type = "slash", f = { 34, 5, 36 }, pause = 18, zone = "mid", lunge = 1.75, gap = 3, fastest = 1.139,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,17,18,19,21,23,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71,72,73,75},
			pose = { R = { "O_O^OZOVOPOJOCO=O6O1O,O)O'O'O'O'O'O'O'O'O'O'O'O'O'O&O&O&O&O(O+O.O3O:OKOaOpOsOsOsOsOsOsOsOsOsOsOsOsOrOrOpOoOnOmOkOjOiOhOgOeOdOcObOaO`O`O_O_O_", "OJOEO8O$NhNJN+MiMJM/LuLdLYLXLZLZLZLZLZLZLZLYLXLULRLMLHLLLxMdN`O]PKQ#QVR'RCRGRERCRBR@R>R=R;R:R8R6R1R*Q~QhQZQLQ>Q.P|PlP[PLP=P.O~OrOgO]OUOOOKOJ", "O_O_O_O_O_O`OaObOcOdOeOgOhOhOhOhOhOhOhOhOhOhOhOhOhOgOgOfOeOdOcOcObObO`O_O^O^O^O^O^O^O^O^O^O^O^O^O^O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "OmOhOXOAO#N^N9MtMTM:M(M!M'M6MHMYMsMyM}M}MyMyN&N8NVO!ORP;N|NKNoNxO*O6O7OEP*PGPXPVPPPLPIPGPFPEPEPFPFPFPGPHPHPHPGPFPDPBP@P-P:P6P2P/P,P)P&P#O~Oz", "P,O~O_O0NRMkM!L2KDJ[J#IXIEIIIUIcIwI}J$J%J!J!J$J(J-J4J<JxIhI^I)HuISK}PGQQR?R|S>SBS@S?S?S?S?S>S>S;S3S'RuRLR5QyQ_QDQ*PmPUP?P*OtOcOTOIO?O6O.O'N~", "O_O^OYOSOKOCO:O0O'N|NuNoNlNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNkNlNlNoNyO4O]O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "OSOXOfO{P9PWPxQ:QVQpR$R,R)Q|QoQaQOQIQGQFQJQIQBQ4P{P]P8OaP^Q#PcPXPIP:P-OpO4NxNkNmNqNuNwNxNyNyNyNyNyNyNyNzN{N{N}O!O$O&O)O8O/O3O7O:O=O@OBOEOGOJ", "OJOZP)PkQbReSoU!V-W1X$XBXBXBXBXBXBXBXBXBXBXBXBXBXAX;X4WQX-WKW(V@T|R2MWL+K'JGJ+J'J(J)J*J*J*J*J+J/J9JIJ_K9KYK}LDLkM3MXM}NANcO$O?OWOlO~P0P=PFPL", "O_O`ObOfOjOoOuOzP#P(P,P/P2P2P1P2P2P2P2P3P2P2P2P3P2P2P2P2P2P2P1P0P*OxO`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "OANoN;MgMCMAN!NyOKONOOOPOSOWO_OhOxO}P%P)P*P,P.P2P8P@PKPWPRP_PhPzQ3PdPEP)P,OyOgONOIOHOCOFOMOQOTOPOLOHOGOUO[O`ObOdOfOfOeO`O`OUONOKOIOIOKOMOPOU", "TMTCTATVUGVeXOZ)[%[V[|]4]7]&[l[d[][Z[Y[Y[Z[^[`[d[j[q[z[j[|[_[Y[7Zp[Q[>[6ZeZHZ@ZQZ_ZeZZZ_ZlZpZpZoZqZvZyZSZCZ7Z1Z-Z'YrYHXYX'WMW#V]V=V#UkUYUKU/", "XZXWXJX/W_W'V]VmW3WCWQWgX!X>XWXyYNYaYmYxYzYzY{Z!Z+Z:ZOZ^ZPZ:Z0Z;ZV[*ZrZRZV[.[R[m[t[z[v[|]*],]+])]']$[y[E[1Z~ZrZiZ^ZOZ8[LY]YIY<Y6Y4Y4Y3Y2Y0Y." }, RE = { "V#VPW=X)X#W(TwRSQ5PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQ*Q)PzPwPwPwPwPwQ!QqR4RQRhRyS-SGSrR~U*UUUqV%V0V9VBVIVQVe", 0, 0 }, RW = { "GDG9FwFLEyENE?EJE]EuFAF^F`FLF8F.F/F3F7F:F8F6F7F>FKFcG)G^FjFOFWFPFjFYFdFnFPFPFuGUH9HAH2H,H,H+H,H.H-H+H$GYGGG6G'FuFfFTFEGGFAFLF_FsG,G?GMGXG`Gb", "PtP[P;OvOSO3NdMxLzL2KhL!LCL`LoLuLxLzL|M$M(M*M(M!LvLlLfLELoLuLYLOLDMlM`MSM7MBM^M|N9N<N.N-N4N4N3N1N2N4N3MxMwM~N1NINiO.OOPQP.PMPoQ3QRQnR)R;RIRW", "QMQ2PhP4O3MvLJK$IzIUIrJIJfJgJZJRJWJ`JhJqJsJrJrJtJ}K3KUKpK>K#JoJ^JtLZLEL1KHKVLDMCN+N1MyMuM|M|M{MzMzM{MwMAM3M.M8MQM|NWO=PyPhQDQtR;RSRdRpRyS#S-" }, LS = { "JvK0K^LVMlOLQ=RZS3SISAS5S!RgRNR<R%Q}Q~R2RDRIR;Q{QPP{PGOzPMPZPNPNPFP-OTNTM6L#KFK<K=K8JoJ]J]J:IyIjIeIeIgImIoIoImIhIaIWILIGI9I;ICINI]IjIvJ#J,J?", "PBPmQGR0RwSaT%T=TUTmTyT{TtTeTPT:SoS^SLS,RhRPRNRUReRwS(RyR[R'QXPTOONnO#O]Q#RYSRSBS=SESsT0T=TrUPV&VNVsW7WuX3XKX_XnXuXsX_X@W}WKVrV6UUTvT8SWRuQN", "NhNPNBN8N-M{M7L_LOLMLZLkM%M>MWMmN&N%MxMLLsL@L0L,L2L<L@KlKRJ_IyI:H~I>J%J$I8GpFoFsG6GOGDG>G=FhF%EID}D`DMD@DEDQDdD~EAEkFEG-GeHQI@J.JuK[L>L{MWNe" }, LE = { "X4X%WlWAV[UOT8SOSESWT$TKTqU7UWUuVMVeVyW8WXWgWhWeW^WOW:VBV[U~U,TFT%T,TcU`VEV3TuRkQXPwPwPwPwQHR!RQR|SDSfTETaT{U6ULUbUuV#V1V<V?V?V<V8V6V7V;VCVQ", 0, 0 }, LW = { "Q'Q$Q#Q)Q4QDQVQdQiQiQ^QOQBQ6Q2Q5QCQKQRQeQoQVQGQ7Q*P|PtPkPgPUPWP[PQOxNzN%M=LmL^LaLqMzN}ObP2PXPrQ#Q,Q3Q:QHQPQYQcQmQxR$R&R4R5R7R8R7R4R0R)R!QxQf", "O_O_O^O^O]O]O]O^O`ObOdOdOdOcOcOcOcOcObOaOaO^O[O[O[O]O]O_O_ObObOaOeOuP1P=P4OxO]OJO:O@OJOTOZO^O_O_O_O^O^O[O[OZOZOYOYOZO[O]O^O_O`ObOcOdOdOdOdOc", "O[ONO?O4O/O3OBOUOmP(P@PUPhPvPzPsPRPAP1OyOrOLO/NnNUN?N5MxMlMVM5LqLJL-L6LmMgNpOgP<PsQ)Q0PzP^PBP'OlOYOJO>O.O*O'O'O*O.O5O=OIOSO`OlOwP$P-P3P8P:P:" }, RH = { "O=O[PBQRR:RpSJT8TzU6U]V/VSV^V_V_V`VaVaVaVbVZUgV6Yz^M]o[<XkX4Y@Y1X_WuV<T?T(TjTiTdT_TXTQTITAT6T*S|T!T&T,T6T$SYRyS6SARbQaPROHNeNdNnNzO'O.O4O8O9", 0, "P,P$OgOWOxPvRLT@UIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIUIQ6NLMiM_N^OoPnQLQoQ~R>R]RkRyS)S6SBSNSYSeSoSxT#T)T,T)StSVS*R_R2QLPdP0OtOrO|P'P.P4P9P=P?P@" }, RK = { "L[L*JzHjGAF=EcERE_ElE[DwCuCEC6C3C.C,C*C&C$C&C`C}CPCREBHsMAMAJ%I?IEIrK@MAM3L$L%L-L6L@LKLXLhLxM/MAMAMAMAMAMAMAMAKWInI9IVJUK~M2M>M5M(LzLrLlLhLg", 0, 0 }, RA = { "S&S:SdTRU/UTU@T(RfRJRDRmSPSyT+T.T2T4T6T9T;T>TAS2P|NYLRJoI%IoL1L~MDMRMFLPJoIZIEI4H}HiHSH<H%GjGPG8G'FqFdF]H3J1L]O*PrR<S3SPSARtRsRvRxRzR{R|R|R|", 0, "O5O=OVOeODNOM6L'KjKuL-LKLeLlLmLmLnLnLnLoLoLiL-LMOHR/O|O%OdO~O]OXOKO1NYM{M_M`MVMLMBM8M-M!LtLiL[LQLMLLLLLTLVLYLfM2MWN(N_O/OHOJOBO9O2O,O'O#N~N}" }, LH = { "S@SQSzTMT{U?UATSSFRxSQU=VVWcXIXYX[X]X^X`XaXZWuUxSjQwOKKKJOIuIYI`IoI{J1J[K*KHKJKJK7K.KQL|NCOtP/P*P#OyOpOZOOODO7O+N{NtNxN{OcPbQbRYS?ShSsScS@S@", 0, "OFO:NqN1M6L+J}J.ItItItItItItItItItItItItItItItM&Q0S^SgS:S?RxR:QRPvPQP,OhOVO[OeOnOsOmOXO9N{NfNfNrN~O.O;OUOcOpO}P-P9PEPRP^PkPpPkPXP;OyO^OLOGOG" }, LK = { "KnKUJ|JBIzIzJUL,MAMAKfH0E@C:B+AxAsApAnAkAhAcALAKB?D=GHL|MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAM!M1L+L9L6L7L9L=LKLULbLpM#M5M<M/M$KlJRI[I+I$IEJ)J|KoKn", 0, 0 }, LA = { "OnOvP(P/O|OHNNMCLaM,NTPIR@SdTRTgTjTlTnTpTsT{U_W}Y:XkXrWmV=U'T0SdS>RiQ{Q<P_P=P<P<PBPEP{RDRvRcRCRKRRRXR^ReRgRhRgReRbR_R_R^S4SBS4RmR6QQPlP2OmOn", 0, "OsO}P;PeQ9QnRISET6TJT,R}R(Q5P^PQPOPNPMPLPKPPQ'PpN$KMK6LjM7MjN<NbO#O7OIOWO_OYOROJOGOLO[OyP:PPPOPCP7P+O|OcOUOIO<O0O%NvNjN_NRNNNXNoO.OJO`OmOrOs" }, RT = { "NcN=MxMXM7LaKZJ1HoG^F_EgDwD.CFBbAJ@}@_@A@>@F@G@A@.?i?:?M?gA(AdBKBqAJCMEUGEH0HsI>ISIfJ#J/J1J8J@J=J9J3J5K#K<KNKYKcKnL%LFM#M9MRMfMvN&N1N:NBNINW", 0, 0 }, LT = { "PfPjP}QIQ{RZRzS*SCSfT#T5T?T@T<T6T(T!SwSdSQSPS`SyT<T_U#UBV(V_W&WRW^VxUFSnRUQ`Q!PPP*OaO,NbNDMzMYMFM?MAMIMhM|N5NNNjO(ODO`O~P7PJPZPiPyQ,Q?QRQhR6", 0, 0 } },
			roll = "Q/Q4Q:Q?QDQHQMQQQTQXQ[Q^QaQbQdQdQeQeQeQeQeQeQeQeQeQeQeQeQeQeQeQeP8RIThVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVOVO", drop = "Q2QAQjRKS=T;UAVHWMXKY<YzZEZSZXZ]ZeZhZkZqZuZyZzZ{Z|Z|Z}ZwZWZ#Y9XFWMVQU!S3QYPiPgPgPgPgPgPgPgPgPgPgPhPiPjPmPoPqPtPvPxP{P}Q#Q%Q(Q*Q,Q-Q/Q0Q1Q2Q2", ahead = "O_O]OVOMOBO5O'NuNfNWNJN?N6N0N.N.N.N.N.N.N.N0NHNuOSP<Q(QpRRS'SESLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSLSL", side = "O_OeOuP1PQPxQCQoR=RfS/SOSiSyT!T!T!T!T!T!T!S~SwSiSVS@S'RlRSR?R.R#QwQmQdQZQQQIQ@Q8Q/Q'P|PuPmPfP_PWPPPJPCP8P2P-P(P#O|OxOtOpOmOjOhOeOcObOaO`O_O_", yaw = 0, } },
	skill = { id = "SabreCriticalCharge", type = "slash", f = { 40, 32, 42 }, pause = 20, zone = "high", lunge = 2.3, gap = 3, fastest = 1.222, windows = { { 0, 4 }, { 28, 32 } }, rehit = 24,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,20,23,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83,84,86,89,91,92,93,94,95,96,97,98,99,100,101,102,103,104,105,106,107,108,109,110,111,112,114},
			pose = { R = { "O_O_O`ObOdOfOiOkOnOqOsOvOxOzO{O|O|O|O|O|O|O|O|O|O|O|O|O}OxOlO[OIO7O)O!N|NyNwNvNuNuNuNuNuNuNuNvNzO!O'O+O.O.O.O.O.O.O0O3O8O=ODOJOSOaOoOyO}O}O}O}O}O}O}O}O}O}O}O}O{OyOwOvOuOsOrOpOoOmOlOjOiOgOfOeOcObOaOaO`O_O_O_", "OJOHOCO<O3O)N|NqNfNZNPNFN>N7N2N0N/N0N0N0N0N0N0N0N/N,N'M~N!N3NNNqO:OaP&PGPnQ4QNQXQYQYQZQZQZQZQdQyR8RVRoR{R{R|R}S!R{R^R,QJPdP#OKNwNBMoMLM?M?M@MAMBMBMCMDMDMEMEMIMVMdMlMtM}N)N2N;NENNNXNbNlNtN}O(O/O6O<OAOEOHOIOJ", "O_O_O_O_O_O_O_O_O_O^O^O^O^O]O]O]O]O]O]O]O]O]O]O]O]O]O]O^O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O^O]O]O[O[OZOZO[O[O[O[O]O]O^O^O^O_O_O_O`O`O`O`O`O`O`O`O`O`O`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "OCODOFOGOHOGOEOAO=O8O2O-O)O&O$O#O!O#O&O(O(O'O'O'O&O%O#O!N}NzNwNtO+OBOTNjO*OTOhOlOrOwO|O}OyOqOzO[OPODO8O+NyNoNiNiNmNrNyN~NsN`NNNYNUNSNnO+O@OMOROTOTOTOTOSOQOOOIO>O:O9O9O9O:O;O<O>OAOEOKOQOXO_OdOhOjOkOlOlOlOlOm", "NsNzN}NzNrNeNSN?N+MsM`MOMAM8M2M2M6M>MTM_MZMXMVMTMQMMMHMAM8M-L~LqLkM.N7PmQMQyRRS1ScT,TGT]TpU#UGUqVOW0WcX%X-X1X4X7X9X;X0WkWFV:T;Q7P'O,NVMyMOM7M1M1M2M3M3M4M5M5M8M@MFMIMMMPMTMXM]MaMeMiMoMuM|N(N1N<NGNQN[NeNmNsNy", "O_O_O`ObOdOfOiOkOnOqOtOvOxOzO|O}O}O}O}O}O}O}O}O}O}O}O}O}O}O}O}O}O|OyOqO`O_O_O_O_O_O_O_O_O_O_OZOPOCO5O)O#O!O!O!N~N~O!O#O%O)O2OBO[OgOqOxP!P'P)P*P*P*P*P*P*P*P*P*P'P%P#O~O}O{OyOwOuOsOqOoOmOkOiOhOfOdOcObOaO`O_O_" }, N = { "OsOrOpOnOlOkOkOkOmOnOpOrOtOuOuOuOuOuOrOqOqOqOrOrOsOsOtOvO{P(P7PGPFP?P6PoPZP<P/P,P(P$O~O}P#P)P!P5P:P@PEPNPYPcPgPgPdP]PTPMPPPZPcPSPLPDP)OoO_OTOPOOOOOOOOOPOQOROXObOgOhOiOjOkOkOlOkOjOhOeOaO]OYOVOTOSOSOSOTOTOTOS", "PVPQPTP_PpQ*QFQfR*RJRjS)S@SSS`SeScS[SFS=SASCSESFSISLSQSWSXSMS:R~R]QvPVMrLtL+K?J[J.IiINI;I)HxHLGkF{F{F{F{F{F{F{F{F{F{F{F{GCI%KGNcP>Q`RQS7S^SuSzSySySxSxSwSvSvSqS^SMSDS9S.S#RtRhR[RORBR5R'QuQfQUQEQ5Q&PuPiP_PWPQ", "O_O_O^O]O[OZOXOWOUOSOROPOOONOMOLOLOLOLOLOLOLOLOLOLOLOLOLOLOLOLOLOMONOSO_O_O_O_O_O_O_O_O_O_O_OaOgOoOxO~P%P&P&P&P&P&P&P%P$P!OyOpOaOYOSOOOKOHOFOFOFOFOFOFOFOFOFOFOHOIOJOKOLOMOOOPOQOROSOTOVOWOXOYOZO[O[O]O^O^O_O_" }, RS = { "OAO)NsNeN[NWN_NiNxO,O8O>OAOAOBOEOJOOOSOQONOMOKOIOFOBO<O6O+NyNgNSNGN?O#OxPmPTP>OlOJO*NcN6MgM>LiL^L?KdJcIXHuHFH+H%H4HXI8J6K-LAO3O@O=O3NdNsO'O8OGO8O8OJO_OdOiOkOmOmOmOmOmOmOmOmOmOnOnOnOnOoOcOUOHO?O:O7O5O3O3O4O9", "SwSeSlT.TgUYVrX6Yf[=][^P_'_L_j`#`4`C`ra2a9a7a4a0a+a&`}`x`m`X`>_z_e_5]4[QZ;YJXUWdW0VjVTVHV=V3V7V(V1VJVmW.W<WIWTW_WmX8XyYoZ2[T]t]@]v^U^D^0]k]K]4[[[K[`[|]A]X]`]`]M]>]7])[w[o[w[o[k[j[m[m[PYvXsX*WGVmV=UrUPU6U$Tx", "Y9Y3Y5Y>YNYgZ4Zt[r^-_A`1`[`xa/a@aOa^b$b7b?bAbBbCbDbDbCb@bFb]c!cHcKc6^XYXUPSqQjP2O?NdN9MuMZMHL~LuLnLxM+M3M5M;MEMRMkNJOKP`Q*S<XVYeZI[5[;[[[~]<]O[s[X[d[x]<]V]`]n^$^)^(]z]l]f]o]f]Y]K]9[}[MZ?YtYdYZYSYMYGYBY>Y;Y7" }, RE = { "X=XNXNX>W|WLVYUTT6RiQXQ%PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwUvVpWiWEX(XHX;X.X,X:XMX^Y7YuZk[b]K^%^K^f^o^h^H]QZ}Y0XdVNPwPwPwPwPwPwPwPwPwQcR#QjQKQ-PwPwPwPwPwPwQ%Q1Q1PwPwPwPwPwPwQ5RXSGT&TZU0U_V,VNVjV|W(", 0, 0 }, RW = { "GKGHGGGCG;G+FtFeFeFxG=G`G|H/H4H1H&GsGGG1G*G)G)G)G)G*G-G2G2G(FtF_FYFME@E)DXDQDHD`E(EKEhEyF+F7F*F$EuEuF%F&EfEFE)DnDYD?D1D<D@D&D7GlGMG#F|G4GRGwHBGxGkH/HZI+IEICI:HzHbHTH:G|GmGmGTG;F~FgFVFTFmG(G>GNGXGZGYGVGSGRGT", "RFR>R4R%QmQNQ!PQP'ObOFO)NeNKN?N<NBNLNcNmNpNpNpNpNpNoNnNlNfNZNMN>N5N&MFLLKWK.K%KTL.L^M#M9M8L~LcM$MCMMM0L_LAL-L!K~L*LALpMYN;OLOIL)LPLSL<L5KwKKJvIkI1I2I@IRI`I`IfJ)JLJdJyK6K_L>LxM^NJO8P$PaPwQ;QZQvR-R<RFRMRQRTRX", "S2S.S%RvRfROQ{Q9PIOgO;NtNQN:N/N*N+N/N8N;N<N=N=N=N=N<N;N:N1MxMVM-LvLQIgHTG3F}FnG>H5I5J(J]JtJjJ;JQJcJsJaJ0IIHfH/GeGDFxFiGIH<KtLnKiKjK>K&K8KDKLKXJaJ@JcK5KhL(L%K|KlKcKaKQKDKNKzL7LgMYNrPIQdQvR7RMR_RlRxS%S.S5S9S;" }, LS = { "M@MYMrN0NONtO@OmP@PsQIQ}RRS$SNSrT/TBTvULV.V/UlTySeRHQaQ@Q-Q&Q+Q9Q?Q<Q3Q1PjP<OsO_NxMTL+K!J:IzI4HAGPFYE`DbDGD6D-D.D5D9E/F,G=HZIuK5LRMjNwP$P=PRPiP}Q0Q8Q9Q4Q*PzPZP)OjO_OTOHO<O.N|NlNZNGN3M{MeMMM6L|LgLRL@L/K|KoK[", "P?P7P2P2P5P<PFPRP_PkPvQ#Q*Q0Q2Q3Q1Q-P}PtPpPoPpPvQ)QDQgR-RNRjR{S#R~RqRVR=RYS.SFRnRkS4SkT8TOTDTQT`T`TVT_T{U&U0U:UDUPUnUkV?VzW`X:X]XoXyX{XeX-WIV^UvU>TsTYTKTFTFTLTRTMTGT>T4T*S|SrSgS[SOSCS6S)RxRiRYRIR:R*QxQjQ]QD", "O>O>O?OAOCOEOFOEO@O:O1O(N{NtNpNnNmNmNqNoNdN_NVNDN*MtMgMPM3LkL@KpKDJ}JUJ3IiI3HaHFH&GbG3FfFKFNEnDeCSBeB3AkAOA9A&@u@p@rA0AlBMC>DTF,GbH~I}JJJOJWJ]J`JfJoJ|K0KCKWL!LTLmLuLyL}M$M(M-M3M8M>MDMJMQMXMaMiMrM{N(N2N=NHN`" }, LE = { "XhXdXaXZXOX@X-WtWXW:VwVSV0UkULU3T~TrTLS}SDSFSlTnV<WoXSXeXjXgX]XHX1WwWWW8VxV4ThRJQ=PwPwPwPwPwQAQsR7R.QYPwPwPwPwPwPwPwQoR^SFT$TLTfTsT|U*U7UpV<VSV`VhVpV{W+W9WIWiX3X<X8X4X/X*X%W}WxWrWmWhWcW_W]WZWXWVWTWRWNWIWCW3", 0, 0 }, LW = { "QXQXQXQZQ[Q[QZQXQVQTQQQOQLQIQEQBQ?Q;Q/Q%PxPvPtPwQ!Q/PdPIP=P8P0P$OqOTN|N=N%MZM2L}L`LhN*OCP2PRPzQ9QDQ@Q5Q%PqPcPVPPPRP]PgP~Q?QkRDS#SVSzT-T/SZR~RNR'QeQLQ:Q,P~PuPhPVPIPBP=P8P3P/P+P(P%P!O}O|OzOyOwOvOuOuOuOvOxOzP%", "OaOaOaOaOaOaO`O`O`O`O`O`O`O`O`O`O`O`O_O_O_O_O_O_O_O^O_OcOfOhOjOnOsO}P3P=P?P=P5P.OrOAO3OEOUO[OaOcOcOaO`O`O_O_O_O`O`O_O_O^O]OYOUOUO[OiOzP0P.P&OzOqOkOgOdObOaO`O_O_O_O_O_O_O_O_O_O_O^O^O^O^O^O]O]O]O]O]O]O]O]O]O^", "OzOyOyOyOxOwOuOrOpOnOmOlOlOmOnOnOnOlOcO]OZOZOZOXONO9NYN$MWM:M)LyLeLFL$LOLeM1MjN,O&PXQkR)QtQRQ2PkPJP5P'OxOgOUODO9O9OCOQO?O-N}NzO-OOP&PcQGQaQgQbQSQ>Q)PqP_PNP@P+OvOlOiOfOdOdOdOdOfOiOkOnOqOtOvOxOzO{O|O|O}O|O{Ox" }, RH = { "O=O:O2OqOlODN_NJNyP9P3P@P>P.PLPPPPPSPWP`PhPjPlPnP_QnPfRMSfU/V-VQV2V6WFWyXGXkY(Y7Y<Y<Y<Y<Y<Y<Y:Y,XNXNYQZ(Z2YJXwX]X`XxXaWKVtV+U]U[UWUWU`UbUXUWUVUUUUUTUSURURUQUPUSUXUZU^U_U5TdS~T>T3SLRFQ5P+O=O=O=O=O=O=O=O=O=O=", 0, "P,P,P-P5P>PGPPP^PqQ9Q3Q/Q)Q#PQP-P-P,P-P2PVP_PhPpQ$QgQwQ}QOPlP1OfO`O|P:PVPzQ?QZQcQ_QZQVQTQSQSQvRhS[TWUIUIUIUIUIUIUIUIU6SAQ|Q2P]P1OdO>O!NpNmNgNbN^NXNSNNNJNFNAN;N5N5N5N6N8NENWNqO+OIOkP(P7P<P9P4P1P-P+P(P&P%P$P#" }, RK = { "L[LcLuKFK2KZLdLrKlI;JEK/L,M4MAMPMYMUMNMAMAMAMAMAM=J@M8LUM7MAMAMAMAM!K-J4IGHiH>H(H#H#H!H!H!H!H6H~JYKEJ#GmE_DED,E9FlHPJ.K<KOLQMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAM@MAMAM8K2IfI:IUJHK[LnLjLfLcL`L^L[LZLYLY", 0, 0 }, RA = { "S&S!RtSISTSKS(RTQ~PwPVP@O|OMO5O(N|N|O!O'N{NyNvNtO%O^OzN]L,I>GQGTJ1L>M*MOMqN.N@NHNININININJNJN5MSLBK0KXMJO[QLQgP^O)M:KzL3LlLUK]JhIXH5FgEtE~E~E~E~F!F!F!F!F#F#F#E~E|E{EyF'H+J+LXNpPKQcRVS!S&RjRoRtRxR|S!S$S&S'S(", 0, "O5O4O3O+O#NwNoNcNON+N2N9N@NFNvO=O=O>O>O8NsNkNbNYNHMpMUMeNAN~OEOXO[ONOKOIOJOMOROWOYOZOZO[O[O[OVOHN|NnOQO}P(OMO'NpNrO'NqNLNcNqO(OAO[OuP*P3P6P9P<P?PAPDPGPIPLPNPRPSPRPPPOPMPMPHP=P)OqOWO=O,O%O(O,O0O3O6O8O:O;O<O=" }, LH = { "S@S<S0RzRYSFTGUrV,V?VdUvUSU^TPS-QZP(P(P9PWP`PiPrP%OhO^O0LvKqKNK-JmJVJHJDJBJCJEJFK6MNQRSyTfTfU5U]V)V=V9VJVOV>UfTtSbQ`NyL/KLK&JrJ`JkK$K=KQKZKZKZKFK<K9KjMXNaO?O<O7O4O4O4O4O5O7O9O<O>OBOEOIO+OsQ)R)RsSJShSmS^S?S@", 0, "OFOFOEODODOBO?O7O4O0O(O$NyNmNpNvN}OROROROQOQOQOQOOOHOPOlP-P2P'OnOOO-NhNDMzMSM6M'M1M=M(MJMuMuL}KbJoK+LlN_OMO,N&LgKrK~L`M<MfN8NaO)OTOyP4P9P4P0P,P'OwOcOGO*NpN^NQN=N/N(M}MvMoMhMbMZMTMNMIMDMMMPMSMcM~NENjO+O?OFOF" }, LK = { "KnKsL&LIM8L4J|I=IUI|IkJ]JLIAJ%KDMANmNmNLMpMaMPMANmNmMAJ}L6MAMAMAMAMAMAMAMAMAMAMAMAKLFmE'DmDmC|CiCrC}CvCPCJCMC_D2E5G(I|MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAKoK4JGJJJ`JtK!K,K7KBKLKVKaKjKsK{L&M$L6JpI|IRINIjJBK)KnKn", 0, 0 }, LA = { "OnOlOhOTO(NLMGKXJAHzHIIHJIK.LTMVMoN:N:NINeNlNsNzN`OeP.PTOsOxPMQ$QSQxR3R>RHRORUS%TaViW'VCU|U|UlU!T-T%TrUGUNUZUrUuUmV@V_UKT5S0REQVQ,PfPCP+P!P!P!P)P-P-PdQiQxQ`QZQYQZQ[Q]Q]Q^Q^Q^Q^Q^Q]Q[QYR+RMRSRCR&Q[Q,PXP-OnOn", 0, "OsOsOtOvOvOvOvOuOvOwOyP%P-P3P>PCPEOtOtOtOuOuOuOuOwP!OvO[O>O:OAOPOfO~P7PMPhQ$Q7Q@QSQ}RIQfQ6Q6QiRERTR:QNPNP'P9PzR!S&SJRkQbQ0PaP@P%OgONO?O;O?OBOEOKOUOfO}P>PWPjPvQ,Q9Q?QFQLQRQYQ`QfQkQqQvQ{QpQnQeQLQ*PcPBP*OxOsOs" }, RT = { "N+MpMSM2LiL;K]JzJ0I>HZH7H+H(H)H,H1H4H5H3H-H*H%G|GtGjG_GPGFGDGHGOG?G@GhG2GfGTGIGBGUGtH?HhI3IUJ,JKJxK?KZKqL#L+L)KyK_K-JKIkI4H?EXDfE,EpFTF}GGGkH.HsI=IEIFI2I%I)I)I$H}H}I+I9I<I-I7IFIXInJ%JSKrLMLmM)M=MNM^MlMwN%N5", 0, 0 }, LT = { "O~OsOkOhOhOmOuP!P-P8PAPHPNPRPUPWPVPSPTPbQ!P}PdP1OcO_OrP.PGP]PnP{Q!PzPkP^PHP1P$P;OdNaM_LvLKL?KqK:JfJlKNLpMQN#NBNJN:N6LqLPL;LJM%MqN_OEP$PPPXPZP]P^P`PaPcPfPjPnPyQ+Q4Q9Q<Q?QAQDQFQHQIQJQJQIQGQEQBQ?Q<Q9Q7Q5Q5Q5Q<", 0, 0 } },
			roll = "R_RlRwS&S1S<SGSQS[SeSmSuS|T&T,T1T5T8T=T=T=T=T=T=T=T=T=SZQuO`MKKgK'K'I?HCGjHtHtHtHjHMH!GGFcEyE/DBCXBuB=AoAQAGAGAGAGAGAGAGAGAG??=G;`:':':&:':':&:':&:':&:':':&:':&:&:&:&:&:&:':&:&:':':&:&:':':&:':&:&:':&:&:&:&", drop = "Q2Q/Q'PwPfPRP<P$OiOPO8O!NlNZNMNENBNBNDNHNSNVNZN`NdNiNoNuO9P*Q8RTSnTvU_V'VJViW$W4W:W:W:W:W:W:WAWQWhX!X6XAXBXBXBXBX<W{WFVaUtU)TBS]RjQtQ*PRP>P>P>P>P>P>P>P>P>P>P?PDPJPMPPPTPXP]PaPePiPmPqPuPyP}Q#Q&Q)Q,Q.Q0Q1Q2Q2", ahead = "O_O_O_O[OROEO4N}NgNNN6M{MeMPM?M2M)M&M&M&M&M&M&M&M3MZN:O(O{PqQbRFRuS-S.S.S.S.S.S.S.S.S.S.S.S.S&RoRSR5QwQcQZQcQ{RARmS>SkT5TQT_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_T_", side = "O_O_O_O^O]OZOWOTOPOLOHODO@O=O:O8O7O6O6O6O6O6O6O6O6O7O8O:O<O?OAOCOFOHOJOLOOOQOTOWOYO[O^O_O_O_OTO:NtNMN*MmMcMeMkMtN!N.N;NFNONVNZN_NcNgNkNnNrNvNyN}O#O&O)O,O/O2O8O@ODOFOIOKOMONOPOROSOUOVOWOXOZOZO[O]O^O^O_O_O_O_", yaw = 0, } },
}
]=] })
table.insert(NEW, { path = "ReplicatedStorage.WeaponStyles.Katana", source = [==[
-- Elysium: the Katana's own way to fight (light chain, heavy, critical), cut out of the approved films.
-- Made by tools/animlab/styles_bake.py: do not edit. Movesets lays it over the moveset of the same name.
return {
	guard = { W = { -16.6, -1.3, 0 }, N = { 12.4, 1.2, -0 }, RS = { 111.3, 30, -8.4 }, RT = { -25.1, -0, -0 }, RE = { 11.6, 0, 0 }, RW = { -41.1, -2.5, -1 }, LS = { 91.4, -37.6, 11.3 }, LT = { 11.4, 0, 0 }, LE = { 11.6, -0, -0 }, LW = { -37.4, -1, -0.3 }, RH = { 22, 0, 0 }, RK = { -22.5, 0, 0 }, RA = { 0.5, 0, 0 }, LH = { 1.6, 0, 0 }, LK = { -39.7, 0, 0 }, LA = { 27.7, 0, 0 } },
	light = {
		{ id = "KatanaKesa", type = "slash", f = { 37, 3, 7 }, pause = 26, zone = "head", lunge = 1.9, gap = 3, fastest = 1.528,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,14,17,21,25,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47},
			pose = { R = { "O_O`OcOgOlOqOuOyO{O|O|O|O|O|O|O|O|O|O|O|O|O|OyOpOeOWOKOBO>O:O8O6O6O6O6O6O6O6", "O_O[OTOJO>O4O-O)O,O6O@ODODODODODODODOAO=O8O0O3OFOeP,POPnQ$Q6QEQMQJQ@Q7Q2Q0Q0", "O_O_O_O_O^O]OZOYOXOWOVOVOVOVOVOVOVOVOVOVOWOWOXOZO^O`ObOcOcOcObObOaO`O`O_O_O_" }, W = { "MqM~N7NSNtO3ONOfOxP'P1P;PDPQP_PgPoPvP{Q$Q,Q5Q@QLQOQKQ@Q%PmO>NoNFN5N)N!N#N&N,", "OQOGO*NYN$MDLhL7KsKfKaK[KVKNKDK:K1K.K,K)K&J~JvJqK$KCKgLRNFP>Q.QpRERlS'S0S4S8", "O_OeOtP-PGPcP}Q5QBQFQFQFQFQFQFQFQFQFQFQFQFQFQFQDQ;Q-PwPYP1OaO_O_O_O_O_O_O_O_" }, N = { "Q!PuPbPIP-OrOYODO5O,O$NyNsNiN`NXNRNMNINEN?N8N2N0N7NCNTNpO'P4PWPwQ'Q1Q6Q6Q3Q.", "OkOzPHQ,QyRpScTHTuU(U,U1U5U=UFUPUWU[U]U`UcUgUeUOTyT2SER<P<N7M4LAKiKFK/K'K#J|", "O_O[OQODO4O$NrNfN]NZNZNZNZNZNZNZNZNZNZNZNZNZNZN[NbNjNuO*OBO^O_O_O_O_O_O_O_O_" }, RS = { "[h[c[`ZUZDY[Z;[_[_[Z[Y[Z[][^[a[c[b[`[_[][Y[T[O[P[X[QZnZjZi[;[Q[nZ:YUY*Y4YIY`", "RwR|S&S(RuRORQRjRdRbR_RZRWRRRNRORURZR_RdRkRuR}R}RtRyRuR|S&RyRqRrS/S4S8S5S+Rw", "NgNlNmNoO&ONOQO=ODOGOKOQOVO^OhOqOwOyOyOxOuOpOlOpO~P!P*P)P'P8PDPGP+P&P!P%P0PA" }, RE = { "PwPwPwR.RLSHRXPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQgQ@PwPwPwPwRIRrS*RaR3Qa", 0, 0 }, RW = { "K3K5KIKIKSK-K&L;KSK#JJIjI7HKGgG=G-G)G&G#F|FxFvFwG)H6G/JPKKI=ICIdHbHDH0H>H?H=", "OEO:NjLbK7HkG|HeH;H7H=HDHMH_HuI*I2I3I2I0I+I%HzHpH`H7GaIFKMMCLxLBK&JbJVJtK>Ku", "OTOPOAN_N>MLM;NPMjM:LfL,KYJsJ5IlI^IXIUIQIKIFIBI@ILJTICM$N?MsM[MPK}KPK7KRKjL," }, LS = { "YXYTY]YEZ+Y^[%[8[?[F[M[R[X[a[h[i[h[g[g[h[i[i[![4[p[q[W[9Z;XwZ)ZSZ7Y{YaYGY3Y!", "KVKQKOKLKFKFK3K(J|JwJsJoJlJfJ^JPJ@J8J4J0J-J+J-I~IfISIWImI[IaINIHI5I(H{HrHeHQ", "PtPmPdP]PWPLPUPVPVPQPKPFP@P3O}OeOMOAO:O3O*N|NpNrN}O'NwNUNWNDNGN>N?N;N4N)N#M~" }, LE = { "PwPwPwQFPwR!PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQkQXPwPwPwPwPwQoPwPwPwPwPwPwPwPw", 0, 0 }, LW = { "KXKUKAJtJ:I!GmFxFEF)EtEcETE>E)DxDpDlDhDeDaD_DJDMDZDcECF-FeFGEyE$D|DtDkD`DTDQ", "OTOVOSOqO:OXNfNsO(O0O9OFOPOaOoOzP%P(P*P,P.P1P2P/O{O]O4NSO)QXQ>PqPwP}Q(Q:Q[R.", "O[O[OZOhOIOYNKN:NBNDNRNpO0OfPNQ3QgR'R7RJR`RwSiSJQpOMMyM$NSSDSUTCT^U$UQV7W'WV" }, RH = { "R&S2SIS7RgR.QXQAQFQ>Q4Q1Q3Q7Q;Q?QDQDPyQzS_U?UuTlUUU^U<U1U+UAU^UgU_UFU$TyTzTz", 0, "O_OkP.PXP}Q/P~PHOgO0NhNZNZNYNYNXNWNXNdOHP!P!ORO-NmNXN}OJOuPGP{QMQrR,R<RHRMRM" }, RK = { "M5J}J#I`IkJ4J[JgJIJMJ[J`J[JSJLJDJ;J5JBHCG/G:I4MAMAMAMAMAMALiL,KqL!LOM/MAMAMA", 0, 0 }, RA = { "OdPRQ)QRQrR,RBRXRpRsRmRkRnRqRuRxR}S&SAS|S;QHN~L$J7J0KYLALhM6MVMaMVM<L{LgLaLa", 0, "O_OTO:NtNRNANLO#OaP7PZPhPhPhPiPiPjPjPaO}OOOUOmP&P0P;P*OmORO6NwN^NFN1MyMoMlMl" }, LH = { "OoOhOWOGO7N]NKOBPNQGQ~R2Q~R%R)R-R2R2QlPyONMVLFK`K/J{J}J}J|JyJvJtJgK5LNPBRpSW", 0, "O_OSO5NfN.MZMIMCMLMkN>NtO2O1O1O1O0O1O;OOOlP.PIPSPOPAP2P+P2P=PLPaP{Q(PqPHOUO*" }, LK = { "KAKLKbKpKtLjM:L+JiIzI_ImJAJ:J3J+J!IxIzJ<KEM.MAMAMAMAMAMAMAMAMAMAMAMAMAI&GCGE", 0, 0 }, LA = { "R`RaRcRaRURNRTRoRxRoRaRPR>RARERHRLRSRuSISkSWS<S!RfRbRkRsRyR~S'S,S2ShTeUlU)TG", 0, "O_OjP+PXQ4QdQwR$QvQRP}PKP4P4P4P4P4P4P,OvOZO=O'N}O%O0O<OBO@O:O3O(NvNiNiO!OqP8" }, RT = { "LxL~MJOUP]R?R;PoPqPgP^PWPQPEP7P*O~OzOzOzO}P%P,P2P:PDQ?O8M2J=J:JBL3LILCKeJ~J0", 0, 0 }, LT = { "PuPuPeOsOuNYOFNyNeN|O6O@OJOaOvP#O{OuOsOqOqOsNpO'OsO|O,O^QMOSOtO6O=O?O<O>OGOX", 0, 0 } },
			roll = "NINENBN>N;N9N6N4N3N2N1N1N1N1N1N1N1N1N1N1N1N1N1N1N1N1N1N1MDK`J]J]J]JGIhHjGSF/", drop = "P>PAPJPVPfPvQ)Q6QAQGQKQNQQQUQZQ`QfQkQnQqQuQyR%R4RHR_RuS,S=SNS`SpS{T!T!T!T!T!", ahead = "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_OaOsP8PgQ@QyRRS'SMSfSkSkSkSkSkSkSkSkSkSkSk", side = "O_OfOwP5PVP|QEQkR/RJR[RcRcRcRcRcRcRcR_RVRLR?R0Q}QlQZQJQ<Q*PsP]PFP1O{OlOcO_O_", yaw = 0, } },
		{ id = "KatanaReturn", type = "slash", f = { 12, 3, 19 }, pause = 5, zone = "high", lunge = -0, gap = 3, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34},
			pose = { R = { "O6O8O>OFOOOWO]O_O_O^OUOJOAOAOGOQOZO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", "Q0Q3Q<QHQUQbQkQnQsQtQ7P5O:NlNLN3N#M}N$N(N,N0N4N7N:NEN^N{O<OSO^O^O_O_O_", "O_O_O^O]O]O^O_O_O_O_O]O[O[O[O]O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "N,N=N[N|O:ONO^OfOkOgOyO_O!NNNEN7N-N5N<N=N?NBNGNJNNNRNSNWNWNVNMNHNDN@N>", "S8SOT!TfUHV+VaW%W:WFW%TaQkO_NdMeLnL=KfKOKtL.L<LFLQLhM/M^N9NtO7ODO?O:O5", "O_OWODO+NlNRN?N8N8N8NDNrOFO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, N = { "Q.P}PcPCP)OpObOYOUOYOQOnPDPjPkPoPoPgPaPaP_P]PXPVPSPPPOPLPLPMPTPXPZP^P`", "J|J^IvHuGsF{F{F{F{F{F{IkMGOqQ*R=SASuTHT]T;T%SvSlScSFRnR)Q8PKP&OwO{P#P(", "O_OcOnO~P1P@PLPPPPPPPHP.OmO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RS = { "Y`YFYLYhZ+Z5Z2Y:WWWRYpY>YXYoYqYaYRYYYcYdYIYmYqZ,YSZ6Z+Y}YLYWYcZiZLZ4Y~", "RwR}S$S$S$R|RnRSR%R+S2SiT>T<T9TJTVTSTqT]T)T'T3T7T.T2T8T?T9T;T<T>TDTHTJ", "PAP=P:P<P?PFPWPuQJQHPCOnO>OBOHO:O1O7N{O5OlOqOiOhOuOuOsOqO|P!P&P*P)P*P." }, RE = { "QaQzQyQ_Q4PzPwR8TpTjPwPwQ,PwPwPwPwPwPwPwPwPwPwPwQuQeQ}R7S!RgROPwPwPwPw", 0, 0 }, RW = { "H=GzGvGhG!EFC}ByALA@CZDqG*I-IxIhI]JSM&MjNUO1OhOXO<NXN=N&M@LvLPLXLGLFLM", "KuKsKjKNJyJ[JlJ^J@JAJUKfK8IgJ)IlI=I6IlIUJ#JKJvK4J6K&KPK|KoL0LNN!MfMIM<", "L,KiK`K@J1H$F/DiBzBjE_G`JLKpLbLKL3M#O8OoPJPrQ4Q#P~PCP-OxORO?O.OGO=O8O9" }, LS = { "Y!XmXSXzY(Z,ZLZQYbZ)Z6YpT~U@U`THTmT[TgUOVoX-XrY1Y2YdYmY*YbYhY=XrXNX2Wr", "HQHCH>H4H4H$GsGiGaGcGcGbI1IQIhJAK%K$JuJKIpIBI&HrHgHdHuI%I$I.I:IJIWIgIx", "M~MvMeMWM?M6M)LtL_L>K{KZIhIeIkISGsHHI&IwJuKeLALoM7MSMZMeM}N+N4N8N=NANA" }, LE = { "PwPwPwPwQJPwPwPwQQPwPwPwW6W4W3XrYOYAXRVWT!R!Q-PwQ/PwPwQWPwPwPwPwPwPwQ)", 0, 0 }, LW = { "DQDGD3DJDTE7EPE]EfE{EeG)CUD*D?D9DQE4F1GXH~IpJ.J3J'IrI~J=JEJHJqK6KUKmKr", "R.RAR7R9R:R:R(QbQ<Q&R'T7TTS5QoRYS^R|R8Q>P&NqN1MvNBNNN7NrNFN`O;OsPHPmQ$", "WVWzXIWpWYV.UHTaSqS'U#T{YhXcWtXGX5V_TfRNPQO>NkN[NqNsNhO4N{O,ONOgOvO}P&" }, RH = { "TzTuTiTYT/U%TdU8U$U(UnV'UgUDU@U6U-U'U$U!TvUkV?V;UpU)T%SMRpR8Q{Q|Q}Q}Q}", 0, "RMRdS@T/TQTYS^T_TzT@RJQ(P*OXO3NrNYNJN@N6N7NCNaO3OfP-P5P3P1P/P,P*P(P(P(" }, RK = { "MAMAMAMAMAJ}I[H=IDJJJfK=LRMAMAMAMAMAMAMAMAKCIaHmHYI,JGK-L!LuM?M=M<M;M;", 0, 0 }, RA = { "LaLSL(KBKnMWO}P!NvN:N4MhM!LOL1KnKOK;K6K7K}M6NBOBP-PTPQPCP,OoOaObOcOcOc", 0, "MlM[M3LZL1L^M#LiLNLnN1NyOGObOxP/P?PJPQPXPYPDP-OtOZOBO7O6O5O5O7O9O;O;O;" }, LH = { "SWT=TgTqTTT5S}SsS}T4T-SZRyRJQqQ2PSP)OoO`OOO=O)NpNpNwOjPHPXPAOiN}OuOuOu", 0, "O*NXMmMLM|O2P,PNP5OMN`N)MyMrMoMqMrMlM`MSMGM=M4M,L~LqLcLnM9MqNINqNwNvNv" }, LK = { "GEF5F#FCFlFbFZF]FWFTFjG6GdH/HfIOJ?K&KRKoL0LQLuM@M@M>L'K.JqK/KzM5K5K5K5", 0, 0 }, LA = { "TGTKS{SMSUT.TETITFT7T-T8TSTYTTTDT,SnSYSMS@S3S%RrRjRPRhRlRsRwRqRPRXRXRX", 0, "P8PWQ)Q:PyP'O?O#O7OlPLQ!Q3Q=QCQFQIQQQ^QjQvR!R+R2R<RJRZRMR%QKPtPKPFPFPF" }, RT = { "J0J5JIK4M'OZQeRkSZS]R6QhOvOENXO?P;P?OTP.O}OpObORPVOsO_OIOcOHO-MSMoN1N@", 0, 0 }, LT = { "OXODN5NqNsOpP$P0P#P8PAPiLZL.KfKRHzJ;KZLqM}NpO7O@NsNpO0NbOiOuOjO_OPO6N~", 0, 0 } },
			roll = "F/D`C3Ak@U?W>x>c>c>b>b>c>c?'=e<;<;<;<B<V<w=E={>]?F@7A-B)C(D)E,F0G3H4I3", drop = "T!T%T,T6T@TJTQTTTTTSTKT>T.SyS^S:RtRYRNRNRNRNRNRNRNR?QwQFPsPMP>P>P>P>P>", ahead = 0, side = "O_ORO2NdN5MgMFM:MBMZMxN6NDNNNXNbNkNsN|O&O.O4O;OAOFOKOOOSOVOYO[O^O_O_O_", yaw = 0, } },
		{ id = "KatanaFlat", type = "slash", f = { 36, 4, 6 }, pause = 26, zone = "mid", lunge = 0, gap = 3, fastest = 1.556,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,15,18,19,21,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46},
			pose = { R = { "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O]OXOROLOFOBO@O@O@O@O@O@O@O@O@O@", "O_OUO=NxNQN+MfMNMFMFMFMFMFMFMFMFMFMFMFMFMFMHMIMKMWMsN<NjO<OjP2PVQ!QEQ`QgQcQ`Q_Q_", "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O`O`O`O`O`O`O`O`O`O_O_O_O_O_" }, W = { "N>NANGNVNfN_NIN>N9N,N6N;N@NENPNcNiNtO&O)O.O3O:OHOKOPO]OfOsOkOkObOcOaObO[OVOQOLOG", "O5NrN.LxKLJ4I/HCH)H#H(H*H+H-H2H=HAHJHSHSHRHPHMHFH=H6HCHjIEJlLtO4P=QURZSES{T=TCT@", "O_O]OXOQOJOCO<O8O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O6O7O9O<OAOHORO_O_O_O_O_O_O_O_O_" }, N = { "P`P^PXPMPBPGPWP`PdPnPgPbP_PZPRPDP?P7P,P)P'P!OzOpOnOnOjOhObOkOlOsOsOtOsOxO{P!P&P*", "P(PNQFRrTZV2WPXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBXBWrW'V&T>R!OON&LNK6JEIrITINIQ", "O_O`OcOgOkOoOtOvOwOwOvOwOwOwOwOwOwOwOwOwOwOwOwOwOwOwOuOsOpOlOfO_O_O_O_O_O_O_O_O_" }, RS = { "Y~YpY$Y6YQYBYNY[YSYrZ1Z(Y~YxYqYnYnYrZ)Z0Z5Z9Z=ZiZ]ZaZ4X4VfV?UvZ%Z?V9U]UaV1VyX2YT", "TJTRTbTxU%T|TnTxTrTjTaTeThTkTtU(U.U9USU]UgUrV!V*V=VKVOV<UvV3VQW6W5VHU~UqUrUzV+V,", "P.P-P%OrOoO}P5P4PBPSPfPlPtP|Q.QGQQQiRCRRRaRoR}S5S@SQSnTGU2U4U4TITFU1U9U'TfT@StSX" }, RE = { "PwPwPwQ5PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwR|U?UmV<PwPwUpV{V|VBUDSrRB", 0, 0 }, RW = { "LMLOM)LoLgL6I:HEH7H(GyGQG2FwFUF5F/F-FHFQFZFcFjG2FyF}F1A+=j=_=QH#GN>m>Y@7B3C|EfG0", "M<M(K*JWHtGRGGG[H-HNHpHjHmHoHtHwHxH~I4I8I<I@ICI_ISIII/I1I`I3HcJFIPI$HfHjI.IhJ[Kf", "O9O6OAO-NxNCKLJYJSJKJFIyIYI@H{HXHRHQHsI!I-I7I>IqISIUHXBo???@??K#J,@N@CB!D'F,HPJp" }, LS = { "WrW:V@UiV<W+WWWqX=Y?Z&Z!Y^YFYCYPYZZ$Z#Z$Z%Z'Z(Z2Z6Z5Z7Z>Z?Z8Z1Y_YzZ?ZMZ@Z/YxYbYJ", "IxJ9JyL,M9MfM_M>LZKiK9K,K.K0K2K5K4K-K)K'K&K&K&K!J}K%K(K+JwJvJtK7K6K/JyJuJxJ~K(K-", "NAN4MaLVKMK-KCKrLcMaN>NUN^NeNsO)O1ODO^OdOiOnOrO{P$P#P$P%P:P@PEP*P/P:PQPZP[P[PXPX" }, LE = { "Q)QjSJUjWaX<WnVvUHSOR6QxQ~Q{QlQTQHPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPw", 0, 0 }, LW = { "KrKZJbHkFDDgD)CpCnCtC{D!D%D(D-D/D1D:D;D;D;D<D=D1D=D-D'CtCxC|D#DoD@D!D$DGDoE:EdF2", "Q$QKR>S;SIR[QWPbPCP4P+P+P1P9PBPHPKPVPiPoPsPxQ!Q4QEQ2PgP$OtOsOsQ9PrOzOsP5P`Q6QqRL", "P&P?Q5S1UmWcXYY*X~X%V|VQVQVUVVVYVWVEVmVxW!W(W-WuWYX#WrW`UfT~T:UiViUHT0T.TET[TjTi" }, RH = { "Q}RHT-U1UyVRVvW'W:W=W@WCWFWIWNWTWVWXW]W^W]X-XuY7Y.XaWyW+W.WXWkWsWtWkWYWEW2W$V{V{", 0, "P(OtOeOrP4PNPDOYNdNHNGNFNFNENDNCNBNBNAN@NGO!OpOoO=NdN;N$N2NjOIP3Q(QzRaS.SDSRSVSV" }, RK = { "M;LfJ+H_GhG=G0G=G?GFGBG>G:G7G1G)G'G$F}F|FrF/EsFHGIHhJ>KbK6J-IZI5HyHpHzI8IZItI~I~", 0, 0 }, RA = { "OcOnPMPiPtPoPfP[PCP7P8P9P:P:P<P=P=P>P?P?PJPOOcNaMkM&LLL1LnMSMuN4NJNVNTNDN.M|MuMu", 0, "O;OKOZORODO<ODOaO}P(P(P(P'P'P&P%P%P%P$P$P#OkO]O_O`OhO}P:P6OyOgORO=O$NhNQN@N3N/N/" }, LH = { "OuOYO'OwPvQ+PrPHOyOLO.O/O1O2O4O6O7O8O9O:O/NlN4MBL1KcKQKEK?K?KBKCKBK>K8KCLNO]R$SW", 0, "NvNlNMMjLyLYLrMbNhOdP-P-P-P-P.P.P.P/P/P/P5PFP^PvQ)Q2Q1Q)PyPkPfPfPgPkPuP|PqPPOLN9" }, LK = { "K5K|M@KzIxHhGyGUGeHAH~HzHvHrHkHcHaH]HWHWHcI-IsK&LrMAMAMAMAMAMAMAMAMAMAMALFH8F5Eu", 0, 0 }, LA = { "RXRYRXS*SiTVU^VZW&W$VpVsVvVyV}W&W'W*W-W.W-W'VwVZV%UdUUUJUDUCUDUCU?U7U-UFV6W2VqUd", 0, "PFPQPoQSR?R[REQYPUOYO3O3O3O3O2O2O2O2O1O1O,NxNcNONKNINKNUNbNnNsNuNwNvNrNkNhNvOyPx" }, RT = { "N@NOPAP4PhPiP6OYO-NiNEN]NmNyO(O0O/O&NVNIN=N3N)MCM[MYNOQ@S/RXQ{LqMTR&QhQ=PjP-O%MN", 0, 0 }, LT = { "N~NKM-JhHAGDGkHkJ8KTL0LELZLtM7M`MvNhOJOZOkO{P2P+PmPJPAP.OGOOOXPCP(O`OGO?O8O2O-O+", 0, 0 } },
			roll = "I3J.K%KsL]M>MtNBNcNwN~N~N~N~N~N~N~N~N~N~N~N~N~N~N~N~N~N~N~N~NnP&P/OwOwOwOwOwOwOw", drop = "P>PSQ-QzRwStTgUCU]UbUgUkUoUsUzV%V'V+V0V1V1V2V2V2V2V2V2V2V2V2V2V1V-V)V$U}U{U{U{U{", ahead = "O_OYOJO5NxN^NCN.M|MwMwMwMwMwMwMwMwMwMwMwM{N)N:NONgO!O8OKOXO_O_O_O_O_O_O_O_O_O_O_", side = "O_OhP#PEPoQ>QhR-RERNRNRNRNRNRNRNRNRNRNRNRLRGR?R4R'QuQfQVQFQ8Q)PsP^PGP2O|OmOcO_O_", yaw = 0, } },
		{ id = "KatanaThrust", type = "thrust", f = { 13, 3, 42 }, pause = 5, zone = "high", lunge = 0.3, gap = 3, fastest = 1.15,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58},
			pose = { R = { "O@OAOEOJOOOUOYO^O_O_O_O[OHO0O!O%O,O3O6O6O6O6O6O6O6O6O6O5O3O2O0O/O-O,O,O,O,O,O,O,O,O,O,O,O,O,O,O,O,O.O2O9OAOIOQOXO]O_O_", "Q_QYQMQ<Q)PvPjPfPlPzQ1Q?PzPBO|P#P.P9P>P?P?P@P@PAPAPBP>P2O~OjOTO@O/O$N}N}N}N}N}N~N~N~N~N~N~O!O!O!O!O$O)O1O;OEONOVO]O_O_", "O_O_O^O^O]O^O^O_O_O_O_O_O^O^O^O^O^O^O^O^O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "OGOFOMOZOpP$PMPGPKPQPVPXPKOVNxNSN=N-N)N-N,N'M}MvMnMhM`MWMJMIMBM,LwLhL^LWLRLNLJLFLBL>L;L7L2L.L)L%K}KzK}L$LAL]LvM1MEMUM`", "T@T8T&SlSLS4S$RMR@RGRSR`ReQiQ9Q:Q@QIQZQyR-R2R3R3R3R3R&QaQ6PIObO&NON/N%N)N,N.N1N4N7N:N=N?NANBNDNDNDNENINONgNzO4OROfOuO~", "O_O]OVONOEO<O4O.O,O,O,O,O4OHOZO_O_O_O_O_O_O_O_O_O_O_O^OZOVOQOMOHODOAO@O@O@O@O@O@O@O@O@O@O@O@O@O@O@OAOCOGOJOOOSOXO[O^O_" }, N = { "P*P*P!OqO^OKO)O+O'O#N|N|O8P+PbP{Q*Q0Q1Q.Q/Q2Q7Q=QCQHQMQTQ`QbQiQzR,R7R?RDRGRKRNRPRSRVRYR]R`RcRgRkRnRoRjRaRDR*QoQWQDQ7Q/", "IQIXIhI{J7JKJWK(K4K.K!J{KHLzMkMgMWMEM1LsLcL^L]L]L]L]LmM:MrNlOaPNQ0QYQgQdQaQ_Q[QXQUQSQQQOQMQKQJQJQJQGQ>Q1PpPUP7OqOYOJOB", "O_O`OdOiOnOtOxO|O}O}O}O}OxOlOaO_O_O_O_O_O_O_O_O_O_O_O`OaOdOfOiOlOoOpOqOqOqOqOqOqOqOqOqOqOqOqOqOqOqOpOoOmOkOhOeOcOaO`O_" }, RS = { "YTZnZ^Z@YkY9Y(X~XaXgXrX~YWY{[3[k[;Zi[!]@]G]M]S]Z]a]g]d]H[XZrYiY.X}XgXfXnXuXyX~Y$Y'Y)Y+Y,Y,Y,Y,Y*Y'Y$Y$Y*Y+X{YTYSYfYvZ$", "V,UrUsUyV)V8VIVWV[VQVGV?VKVGV3UdUgUcUHTrT^TQTJTCT=T6T5T>TsTZTkTkTpTpTmThTdT_TZTUTPTLTGTCT?T;T6T2T.T*T'T$SdSISCS9S4S1S/", "SXSWS?S#R^R;QuQTQ@Q:Q6Q1PuPlPuQ6Q'P{Q,QVQXQRQIQ>Q5Q,P|PiP+P7OzOoO`OVOOOIODO?O:O5O1O,O'N~NyNtNnNhNcN[NSNLN^NnNhNgN`NVNK" }, RE = { "RBPwPwPwP|Q.Q7Q.PwPwPwPwPwPwQNPwQ`RQR7PwPwPwPwPwPwPwPwPwPwP~Q,Q7PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPw", 0, 0 }, RW = { "G0H/HUIAJkMwR}V@XrXqXkY#W*O?J<H>H/GUH$HwHTH0GoGSG7FvFxGDJ(GZFTE)DaC!BQC3DQF-G{I|K~MmOFPdQqRlSZTBU-UYUDT8R/P{OVO>NqNQN=", "KfLvLgL#JIHdHBHpI@I+HuHaH;G)I}J5J%IbJ1J|JqJaJTJIJ@J:J3J$I[HmGvGNG5G+F}FnF`FVFPFNFOFUF]FgFrG!G0G>GLG]GuH;HrITK]K{LjMAMc", "JpLfLzM2MlP6TzXC[6[1['[<Y2QEL}K6J~J9JxL/KgK<JtJRJ0IiIhJ3LbJ&HjG6FlE*DXE;F[H7J(L)N*OvQMRkSvTpU^VDW0W[WCV.SsRVPuP_P8P!Ot" }, LS = { "YJY7XrXQX&WMVjVAVYV~W7WKW[WDWrX?X-X$WqX>Y4Z>[4[@[J[-ZGY:X2WKVyVLUqUUUWUjUyV)V4V=VDVJVNVPVRVRVRVRVQVPVQVMVIV^W+WKWXW]We", "K-K4KIKdL)LWMDNJO6OMOUOiOTOYOJO+OrP'O.N2M;LJKsKbKcL&L]MNNLO;OjP%OqOqOrOqOoOmOjOgOdOaO^OYOVOROOOKOKOROQO7NTM^LuLLL7L/L+", "PXPVPGP2OsOINbM]LrLaLaLTLqLrM)MKLeLTMMNJOBP2PgPyPyP[P'O8N=MOM$LjM'M+M.M4M7M;M?MBMEMGMHMHMHMHMGMEM?M1M+M>M|NtO]P'P;P@PB" }, LE = { "PwPwP}P|PxQAR}U@VlW9WUXZYEYMY)X=Y;Y(W&U1SMQvPwPwPwQBR<SpUbW@XNY;Y5Y;Y9Y3Y1Y.Y-Y,Y,Y-Y.Y/Y1Y2Y2Y2Y3Y5XmWdUaSDQgQ(PwPwPw", 0, 0 }, LW = { "F2FJFFFgGmHzICICICI:HuGwEuD+BCAMAZA}BQC'CWD&D@D>D=D2C|CbCGC2C&C!C3C?CKCVC`CiCrC|D)D4DADND^DmD}E0E@ETF-G+H_JDK`LPM1MYMp", "RLR|R|R]QoPUOhP2Q)QZQeQWPuQ0QVQ[QRQ2QMQ]QaQ]Q^QeQdQVQDQ-PyPuP{Q)Q%P~PsPiPgPgPiPkPoPrPuPxPyPzPzPyPwP{Q=Q`QmQGPdP8P+P6P7", "TiTtTxT7RTPdOnP(PgQ4QNQ{RnX+^O`$_z_z^2[OY|XVWfWqWsX6XxZ&[>]7]Y]T[{[Q[,ZZZ'YPXzXFWqW>ViV7UdU4TeT9SoSPS?RrQyPqP+OkObO_O]" }, RH = { "V{VGT{UIU~UwU;T!UETdU9USUlVJVdV_V>V+V!U}U}U~U~U~U~U~V#V&V*V/V4V8V;V=V>V>VBV<VuWVWwX!WuWZW7VnVHV*V*U}UbU9TdT+SKRnR<R&R&", 0, "SVSgT2U,UIUIU;T!T>T8T$S!Q<P;OtOrOtOwOuOqOmOiOeOaO^OZOSOHO8O&NqN`NPNEN@N>N<N>N>N>NBNLNZNnO%O6OAOEODOEOHOLOQOTOWOYO[O[O[" }, RK = { "I~JzMAMAMAMAMAMAK<M.MAMAMALrLuLvM:MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAKzJ=I)H0GQG-F|G$G9GZGZGgH*H[I?J/K'K~LoM5M5", 0, 0 }, RA = { "MuMDK`I2G:G8HkL-LzK[JGJ^KbL0L#L$KyKuKoKjKjKiKiKhKgKgKcKWKIK8K&JrJdJYJUJTJjK4L,M%MuNhOVP?PzQIQeQlQlQiQ_QOQ9PzPYP6OsOdOd", 0, "N/MjLiLWLsLqLLLKM#L_M)MhNiOFOWOYOWOUOVOXO[O^O`ObOdOfOjOpOwP#P+P3P:P>PAPBPBPBP7P+P#O|OyOvOrOmOiOhOiOiOiOhOgOfOdOcObObOb" }, LH = { "SWTjU#ToT<SdSRSFS:R{RGP}O$NAM|N#N-N8N?NBNFNUP?QqRSRoRnRhR^RQRER9R.R'R$R$R#R#R#R#R#R!R!R!R9RBRCR>R4R#QcQ9PaOyO?O2O[OoOo", 0, "N9LsKyKdLHN2O}P]P(NKL^KZK-JxK&J|JtJlJgJdJoKAKpLWMnN|OIOGOHOJOLOOOPOQOOOLOIOFOCOAO?O=O;O9O7O9O@OJOUO`OgOjOjOgOdOaO_O_O_" }, LK = { "EuE!E,EaF6FOFRFhFjG#H5JyMAMAMAMAMAMAMAMAMAMAJsHJG>G#G4G;GFGRGaGnGzH%H(H)H)H)H*H*H*H+H+H+GMG.F{FxG#G@GxHmIzKGLYLkKlKAKA", 0, 0 }, LA = { "UdTmT'SZSzTjT|TlTxTyT%RhRMS&SWSLS+RaRBR4RRS/SxT`U=UKUDUEUEUFUGUGUGUGUGUGUGUGUGUGUGUGUGUFUYUfUnUtUvUmUSU-TUSpS3RjRcR`R`", 0, "PxQdR3RDR*PsOGNqO?PbRBSYT3T4SwT#T0T<TDTGT>SsSQR_QFP?OvOwOvOsOoOkOhOgOhOkOnOqOsOvOxOzO{O}P!O|OvOlObOXOROPOQOUOYO]O_O_O_" }, RT = { "MNKSK_L5MFNfOaPLQLQ>Q2Q6P[P6MTMjMuN4MQK}L3LTLyMAMjN6NHNGM~O1OpP3P2PNP]P]PWPTPRPRPRPSPUPXP[P`PdPhPpPzQ$PzPHP7NxOIO>O:O;", 0, 0 }, LT = { "O+NrM~M0LGKZJ7G}E{E*DsDvE}FwG5G<G(GIILK>LlM}NeNbNNN#M;L*JPHxGjF}G:GBGQG^GcGfGhGhGgGeGcG`G[GWGRGMGGG?G>G^HcJGL,M:MzN-N=", 0, 0 } },
			roll = 24, drop = "U{UuUgUQU9T~TiTZTTTTTTTXTvU@UZUVU>T|TaTTTTTTTTTTTTTTTRTNTGT?T7T/T(T$T!T!T!T!T!T!T!T!T!T!T!T!T!T!T!SsSSS&RLQqQ:PjPJP>P>", ahead = "O_OZOPOBO4O&NyNuN|O5OSOsP/P=P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>P>", side = "O_OJNtN,M<LQK{KgKwLGM*MmNGNhNmNqNtNwNzN}O#O%O(O*O,O.O1O3O4O6O8O9O;O<O>O?O@OAOBOCODOEOEOFOGOGOHOHOIOIOIOIOJOJOJOJOJOJOJ", yaw = 0, } },
	},
	heavy = { id = "KatanaHeavyJodan", type = "slash", f = { 33, 5, 30 }, pause = 18, zone = "mid", lunge = 1.9, gap = 3, fastest = 1.139,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,14,16,19,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68},
			pose = { R = { "O_OaOeOkOtO}P*P4P=PFPLPPPRPRPRPRPRPRPRPRPRPRPQPBP$OZO7N{NrNlNgNcNaNaNaNaNaNaNaNaNaNaNaNbNdNhNlNrNxO!O*O1O9O@OGOMOSOWO[O^O_O_", 0, 0 }, W = { "M;MBMQMgN$NANcO)OKOkP*PDPXPuQ0QMQeQiQmQsQyR$R.R8R1R5R2QbQ;PUPOQFQ<Q)P{PxPyPxPwPuPsPpPlPhPgPfPdPbP`P_P_P`PcPfPjPnPrPuPwPwPtPn", "PaPdPmPvP~Q(Q0Q9QBQIQNQNQJQ@Q9Q3Q/Q/Q0Q1Q2Q3Q5Q6Q2QLQXQKQ>Q%Q'Q0Q-Q.Q.Q,Q)Q&Q#P~P}P{P{PyPxPvPuPtPsPrPpPnPlPiPgPePcPbPaP`P`Pa", 0 }, N = { "QJQDQ5P~PdPGP&OaO@O#NeNMN>N)MsM^MLMIMEMAM<M6M0M4MPMiN)N_O%O[OdO(O1O?OHOJOIOJOKOLOMOPOSOUOTOROPONOKOFOAO:O2O+O!NwNpNjNfNeNfNk", "NdNbNYNPNINBN;N3N+N$M}M}N#N,N3N9N<N;N;N:N9N8N7N5N9M~MsN#N.NENCN;N=N<N=N?NBNDNGNHNJNKNLNMNONPNQNRNSNTNVNXNZN]N_NaNcNdNeNeNeNd", 0 }, RS = { "[-[/[0[.[/[2Zx[,[8[G[S[_[g[l[h[X[P[Q[T[U[U[S[O[Y[~Ze[6[QZ]Y~ZBYbZ!Z-Z5XoY#Y@YRY[Y[YTYGYFYVYgYoYtZ#ZC[)[+[)[&[#Z}Z{ZxZxZyZ}[&", "R~S#S%S)S0S6S9S=SBSGSHSCSBSESFSFSFSESDSCS@S=S:S<SNSVS=S8RnRBRCRERHRMRQRfRhRgRgRhRjRmRqRsRsRqRoRmRjRaRHRDR@R=R:R7R5R3R2R1R0R0", "N`NdNgNgNdNbNcNbNaN_NbNiNmNpNsNwNzN{N|N~O#O&O)O&NqNdNyNyOBOmOkOhOdO_OYODOAOAOAO?O<O8O4O0O0O1O1O2O4O;OROUOVOWOXOXOYOYOXOXOVOU" }, RE = { "PwPwPwPwPwPwQ.PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQvPwPwPwPwPwPwRURNR:R0R0R;RNRiRuRkR[RQRKR<QsP{PwPwPwPwPwPwPwPwPwPwPw", 0, 0 }, RW = { "M4M#LrLgL[LSLTLaL_LWLPLJLBL5L/L2L/L+L&K~KyKuKrKkK_M$L?KiIyGgGiFfGXH)HTExFAG#GLG`G_GMG/G(GDGbGpGxH4HnIxIyIuIpIlIhIeIcIbIbIcIf", "MTMcM_MRMIMNMPN3NsOdP,P-P9P]PgP_PPPNPMPLPKPKPLPJPGOPO)N:M7K2JUI[IbI[IYHpHpHyI$I'I$HyHnHkHrH}I&I+I9IYJJJ[JgJrJ|K'K/K5K:K=K>K=", "OSONOJOEO@O>O>OKOTO`OfOgOjOsOvOtOqOqOrOrOsOsOtOtOuO^OSO9N.K-JoIAJ<JjK8H;HeILI{J2J/IyIVINInJ2JBJLJjKPLnLuLuLvLvLwLxLxLyL{L|M!" }, LS = { "Y9Y:YlYcYcY[YBY0Y3YCYHYBY@Y?Y6Y!XlXjXhXfXbX]XUX]X}X|XzYKYOYSYdYOYPYQYRYPYQYUYYY^YaYdYeY]YfYhYhYiYkYmYoYoYpYoYoYnYmYmYmYoYrYw", "KlKiKfKcK_K^K]K]KZKZKXKVKWK[KaKgKjKiKhKgKfKdKbKcKiKbKZKOKNKMKAKKKHKMKRKRKTKUKVKVKVKVKUKSKSKSKUKWKZK^K`K`K`KaKaKbKbKdKeKgKjKm", "PnPlPjPiPhPfPcP`P^P[PZPZPWPNPEP;P4P4P3P4P4P5P6P5P.P5P;PFPFPGPSPIPMPGPCPDPCPCPCPCPDPFPIPKPNPOPPPOPOPOPOPRPTPWPZP^PaPdPfPiPkPm" }, LE = { "QlQbPwPwPyPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwQAQ-PwPwPwPwPwPwPwPwPwPwPwPwPwPwQ!PwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPwPw", 0, 0 }, LW = { "I{J&JEJjK4KtLnMaN0N@NJNRNJN,MxMpMoMnMlMjMhMfMfMeMfMiMlLOI/E6D^D-C~CyCvCsCoCnCnCmClCkCiCfCfCcCcCeCfChCkCpCuC|D&D,D3D8D<D?DADA", "NxO(NlO(O9OUOzP5P'OQOFOdOiOROROfOyO|O}P!P!O~O{OyOvP@PiP#QhQiQ`Q#Q&PqPbP_P[PWPUPTPUPXP]PbPjPmPlPjPgPgPhPmPrPxP}Q$Q(Q*Q+Q+Q)Q%", "O2O<O2ODOOO[ObO^O[OaObO^O^O`O`O_O^O^O^O^O^O^O^O^O^O]OZOeR@UYVqWtXMXUX`XnY'Y1Y0Y4Y<YHYPYcYeYoYpYiYcYXYHY,XlXOX3WwWaWMW=W1W(W!" }, RH = { "R&R!R$R;R]R}RiRTR@R.Q|QsQoQpQqQvR%R!Q/RUSuTNT!U3V)VOVaW)W@WRWeXAXgXxXzXzXzXzXzXzXzXzXzXsX]Y4YVYjYkYTY'X@WJVKUKTMSSS#RTR4R&R&", 0, "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_PGQ6QKQ1PmP=OeO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RK = { "M5M:M.LTKhJ|K0KCKUKgKuL!L%L$K~KuK`K`LZIsI!J:MAMAMAMAMAMAMAMAMALPK~KhKfKfKfKfKfKfKfKfKfKnL*K/J1I1H:GUG*FyG,GYHEIJJkKZLDL{M5M5", 0, 0 }, RA = { "OdOaOaOfOhOdO]OTOLODO>O:O8O9O:O>OGONOqQ#P,N+K-HrGmH@IwJOJ_JhJnK)K5K:K:K:K:K:K:K:K:K:K:K8K2K<KbL>M(MxNnO`PEPuQ/Q,PiPHP)OnOdOd", 0, "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O&NXNVN^O%OCO[O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, LH = { "OoOqOuNpO'NnN8MZMOMKMWN#MbMcMcMeMiMdLvK:K7K5K2K(JuJdJSJBJ1J!IqIeIZITITITITITITITITITITIUIZIGIAIAILJ.JuKfM>O!OuP+OUN{OEOcOoOo", 0, 0 }, LK = { "KAK;K)M$L/L'LWM3LdL+K2IPJ5J4J3J-I~J%K!MAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAL#JKJ2JhL3M<LAK]KAKA", 0, 0 }, LA = { "R`R`R^RbS*S5S-RtRoReRWRDR-R-R.R1R9R;R,QHQJQMQPQkR<RsSJSuT2TFTYTkTvT}T}T}T}T}T}T}T}T}T}T{TtTlT`TPTDTgU(U9UYUPTvT1SBRiRfRbR`R`", 0, 0 }, RT = { "M|MmM|NFNyONP1P-O{OJO3O2NwN0MfMQMMMJMGMDM?M9M1M7MWNrO0OYMsL^LNMYLfLKL1MgMNM-LuLkLmLuM&M%LnLYLOLJL:KiJPJBJ;J6J3J1J/J/J/J1J4J8", 0, 0 }, LT = { "OwOyPLP9P0OqOGO*O3O^OcO@O:OVO]OROFOFOFOHOLOROZO[OMO+NfOdO~P:P0OXOdOaO`OdOgOhOiOjOlOnOrOmO|P!P#P#P#P&P*P1P8P?PEPJPNPQPQPOPIPA", 0, 0 } },
			roll = "J9J&IpI^ILI<I-H|HpHeHZHRHLHDHCHCHCHCHCHCHCHCHCHCHCHCHCGyG<EgD#D!D!D!D!D!D!D!D!D!D!D!D!D!D!D!D!D#D#D!D#D!D#D#D!D!D#D!D!D!D#D!", drop = "P>P<P8P1P)O}OsOiO`OWOPOLOJOJOLOPOZO^ObOfOkOpOwPQQ`S+TVUmVWW5WlX>XaXsXuXuXuXuXuXuXuXuXuXnXYX9WmW;V`V#U?TYStS4RSQxQFPyPYPEP>P>", ahead = "O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_OaOsP8PgQ@QyRRS'SMSfSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSkSk", side = 0, yaw = 0, } },
	skill = { id = "KatanaCriticalTheDraw", type = "slash", f = { 44, 5, 40 }, pause = 22, zone = "head", lunge = 2.47, gap = 1.7, fastest = 1.361,
		motion = { free = true, settle = 24, knots = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,26,29,33,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,71,73,74,75,76,77,78,79,80,81,82,83,84,86,88,89},
			pose = { R = { "O_O_O_O_O_O_O_O^OYOSOKOBO7O,N}NpNdNXNMNEN>N:N8N8N8N8N8N8N8N8N8N8N:N?NGNONYNbNiNoNsNxN|O!O!O!O!O!O!O!O!O!O!O!O!O!O&O/O:OEOJOLONOQOTOUOWOXOYOZO[O[O]O^O^O^O_O_O_", "O_O_O_O_OaOfOnOyP+P<POPeP{Q3QHQ[QmQ|R)R0R3R5R6R6R6R6R6R6R6R6R6R6R-QqQLP{PBOcO(NRN$MTM)L_LHLFLFLFLFLFLFLFLFLFLFLFLVL|MMMvN.N4N:NDNMNQNUNXN[N_NaNcNeNgNhNiNkNkNk", "O_O_O_O_O_O_O_O_O_O`OaOcOeOiOlOpOuOyO}P!P$P%P&P&P&P&P&P&P&P&P&P&P%P$P!O|OxOtOpOmOiOgOdOaO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, W = { "N;NNN_NrO0O>OUOZO`P-O[OnP-POPvQCQqR:RhQZQ1PgPLP=P3P(P(P4P<P?P=P?PBP`PkQ=QJQcR$QbQXPeP;P&P$P#O~O}O{OzOxOvOsOoOiOcOgOpP!P-P-P%OzOmObO`O^O^O_O`OcOeOhOkOnOqOuOwOw", "MdMpN2NPN}ORP#P`QXRgSNT$T?TXTrU-U@UVUOV^V&UoUdUZUSUKUGUWUrV+VQVvWMW}Xa[@X}XqWxSqPLO6NZN'MnM^MTMNMJMFMCM@M<M8M5M1M<M^N+NONaNcNcNbNbNdNfNhNkNnNrNuNxN{N~O#O'O)O*", 0 }, N = { "PbPSPGP9P%OwOfOcObOFOoOiOZOIO5N{NaNKN0O(OLOmP$P0P8P@P?P6P1P.P0P.P+OpOdO;O,NrNWNkNnOIOeOrOrOtOuOvOwOxOyO{O}P#P'P,P&OvObOQOMOROVO^OdOeOeOdOcOaO_O[OYOVOTOQOMOLOL", "QJQ@Q#PeP;OjO?NdMpLgL#KKK,JkJMJ0IuIYIYHOI#I3I<IDIKIRIUIGI/HwHTH3GiGSG:F{GvHMIfMkQ2RXSET'TBTPTYT_TcTfTiTlToTsTvTzTaS|S+RAQ{QsQnQfQ]QWQQQLQGQAQ<Q7Q2Q.Q+Q'Q#P}P}", 0 }, RS = { "YbYoYnZ*Zv[O[w[=ZVYiX~XAWtWUWCW*V<UQU:V+WRXaYCYNY@Y2Y.Y&XhX_Z:Y5X[X}Z=[7[q]+XyUpXgY#YAYBYDXWVrVFV@VUW#WNWwX<XRX~XxWpWGW_W_W]WcWnWvWjWbWaWeWlWpWmWkWhWfWdW`W]W[", "SZSLS;S+RwRgRUR1QYPrP(OCNqNPN>N0M_LmKPJ'H{H8GcGAG;G0G$FlFZFGE]EHD}DHCuCLE*FkJ$M%P+PoQ&Q'PgPJP#OqO~P6PIPYPhPuQ%Q+Q)P~PcP@P1P3P8PAPGPRPZP^P^P[PZP^PbPfPjPoPxQ&Q,", "NMNBN9N/N%MxMmMsN,NRN}OBOQORODO2OAOtQ$RCS:SlT0TAT9T,S{T!T2THU5UOU~V_W<WsVGTtQ~OALWL1L8LPM*M_N@NaNbNXNQNKNGNDNANDNON`O&ONOdOiOkOqOzOwOxO}P(P3P=PBPHPNPTPZPgPuP|" }, RE = { "PwPwQ2QNQRQOQ3Q:Q;Q4Q(P|PxPwPwPwQIRMT@ViY5[.]P^8^B^M^M^C^9^?_:^}_%_;^PZf[Q]>ZKUaPwPwPwPwPwQjSiTFTWTHS{SPS+RkRaR5R%RbRFQ?PwPwPwPwPwQ0Q<Q<Q4Q%PwPwPwPwPwPwPwPwPw", 0, 0 }, RW = { "LILHL;KqK!J>IyIvJ$JBK/U([R[q[]]4]b^!Y}^2]h]9[d[,Z{Zw[)[<[2[)[^[6YWY7^5b]b%acX$X=XNY5Y3ZNZfZGX[WtWkXWZ![>]G^=^v_[_)[AYoYjYcYcYkYxZ!YsYmYmYsY{Z$Z$Z#Z#Z#Z!Y~Y|Y|", "L_MDN-O7P=PfQ&QZRfTbW1X{WcVrVeVoWFX7YEZ`[a]5]D]6[z[^[S[K[/Z}].[)ZOZc[F]ma0dQhZh!gCgIgJfjg;hEiojnkcl2l-kxkdkLk;jejBj0hngHfofhfkfpfofrfqflfdfYfOfGf?f7f/f(eveheb", "O-O8OBOXO}P;PVPkQ)QCQ/GYA@A'A;@f@=@%C&?l@0@ZA0AlB!B,A{AjAxB&A;AsCZCx?u;_<%<(3C4!4W5m5i837|6h3x2y2j3X5)6K7X8Q9-9v9I6p5u6e7.767>7J7T7A797@7P7i7~8*848?8I8T8j9!9," }, LS = { "TtTxU?VOX,Y5YSY%XBWBVJUqUIT}TRT,T;UQVcV{V&U^UvV-V>VQVXVGV2U}UgUHTrT#T$UIT/TuXiV4Zl[pZzZCYuYOY>Y1Y$XvXlXbXYXQXHX?XFXzY1Y&XtXmXgXXXIXAX9X1X)W~WwWpWiWcW]WWWOWIWG", "P-OdNtMtM.LeLXLfM,MnNmOhPHPuQ&Q1Q<QRQhQxQhQPQFQ8Q,PpPHOkONOCOBO7NvN+LuKiK~KVKfQ1V'WiXhYCYuZ<ZYZs[-[C[Y[p]*]A][]v]T]e];[t[n]!]1]H]U]X]X]W]T]P]K]D]=]4]*[|[d[J[<", "MsMuNZO`PJPrQ$PvPUOuNyN$MIM&M-M<MFLzLXL@LJLWLMLHL@L/KnK<JxJcJBJ+J0K3L|NFMyO+OMJTFRE_ECEIESEfE}F7FNFcFuG'G2G:G=G=GvG|H[I4IIIEIAI;I7I7I6I5I4I3I0I.I*I&H~HxHhHQHC" }, LE = { "VqVIU'S3QeQ(PxQ2QeRaSsTyUdV8VaW#W6WyXeY1X^X8X<X8X5X0X.X2X5X2X5W}W8UUS7PwPwPwPwZi`5_N]$ZOY;XMX2W}WnWaWTWKWEW@W>W<W+XvYsZIZ`ZmZu[![%[%[$[$[#[!Z}Z|ZzZxZuZsZnZjZi", 0, 0 }, LW = { "JmL6N'N|O,O+O=OdO~OyORNzNGMyMcMWMZMoNSOFOgP*PPPjPxQ*Q$PgPYPXPYPhPzQ/Q9QFQ*O_HaFxMAO4O]O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", "UhUtU8SgR1Q<Q<QeQyQiQ=PsPpQ1QvRYS;T'TLT%SAS)S-S9SFSVS`SSS=S,RoRSR-QFP7NhN^O_T]W.R(PGOlO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", "Q~PoOENsO%O6O0NnNWNZNxO<ORO`OiOqOtOiO5NWNKN;MzMcMQM>M?MZMnMvN#N&N/NQO;PCPCO_T'WrPCOUOZO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, RH = { "R&R:ReTWUIULT/T?TCV0W+WGVWW4WZY?Zy[i]h^r_n`L`h`m`r`za&a-a/a/a0a0`~`X_H^}ZO[-[>ZVXMZ[RLJ'I~I{IyIxIwIwIwIwIwIwIwIwItIqIrIxJ%J!IxIvJ!J*J5JAJyLEO6Q^RzSHS;R~RiRaRa", 0, "O_O_O_P=QlRzS=SFRdQaP/NOM?LLLXM:NiQTT2U+UIUIUIUIUIUIUIUIUIUIUIUIUIUISnQNOoN{N<MvN7PhUIT/T#SzSvSsSqSpSpSpSpSpSpSpS_S6RaR6Q|QvQqQhQ^QXQTQPQEQ(PfP?OqOROFOEOFOFOF" }, RK = { "M5LoL!I'H]I|M$MAMAJQIFIyLnMAMAJJG,ERD|DLC|C^CQCOCMCJCFCCCCCCCBCBCMCkD=F1M2MAMAMAMAD.GAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAJwI.I(IqJvKPKuL&L&", 0, 0 }, RA = { "OdOsP8PrP+NMLfKuLaN:NaMtKkIcI`KdM]N^NvN}N{NlNaN_N]NXNSNNNMNMNMNMNMNKN/KEGGD5BfD.IZPpTBU&U%U%U&U&U&U&U&U&U&U&U&U&T{TgTKT1SzSoSeSNS8S,R}RrS-SpTNSuRgQWPgPNP>P8P8", 0, "O_O_O_O5NFMhL~L~MLN[OLP*PoQ!PpP&O_P0Q5R5R}SIS[S_ScShSnSsStSuSuSuSjSNQwPSOPOCO2O<OfOIJ'M*M2M6M9M;M<M=M=M=M=M=M=M=MFM^MwN/N9N=NBNHNKNLNLNLNGNJNVO$ONOhOsOtOtOtOt" }, LH = { "OoO[O.O8OsPGPiQQR-QfPbOcOLPMQcR!PpQwRvSWS{T=TMTOTRTUTZT_T`TaTaTaT!R:P4M]K=I7HrHbHKHGK{N_MLK$JSJ2I{ItItItItItItItIvI|J&J.J5J:J7JRK.KSK|LLMQN@NqO*O!NTNbNmO!O(O(", 0, "O_O_O_O_OKNmMjLGKuLfNBO:NpLjJ]ItItItItItItItItItItItItItItItItItItItItItJ*LuO7PfQaRBRQRnRBR2R@RIRORPRPRPRPRPRPRPRBQ~QTQ0P{PuPpPdPTPLPDP<P5P.P'O}OyOvOvOvOvOvOv" }, LK = { "KAKlLkLVKAJIJ-IBGqFmFvGnHEH.H_JCMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAK0GkIgMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAMAL9KVKEKXL5M=M#LhLCL5L5", 0, 0 }, LA = { "R`RcRhS0SiT.T$SWT%U`V}WCWGVqT`REQFO+MBLTL?L'KwKuKtKqKmKiKiKhKhKhLQNtR-UXW6V/UUUNUNUMXAX}XPW.V`V=V(U~U~U~U~U~U~U~UsUVU1ThTJT5T7TATRTYT]T[TlTeTLT,SaS,S'S#RzRxRx", 0, "O_O_O_O_OrPOQPRhS,RIP{P'PNRUTUU7UPUCU)TnT`TPTHTGTFTCT@T>T=T=T=T=T`UAUGTHRoPLORO$NkNXM3L<LwMaMgMnMsMuMuMuMuMuMuMuM}N3NKNbNmNpNtNxN}O#O&O+O.O3O9O?ODOGOGOGOGOGOG" }, RT = { "ODO?OWOVO:O7O*OTOzP;P_Q4Q{RrSkTHU0VQXf[2]b^,^$]b]G])[|]%[|[{]^]6]<]v^G^Z_A`8]_VvPyP?PAN%MqNePMPfPTP.OWO'NVN.MoM.LZLvLDJ|J7IzIcIEI8IMIXIXIOI@I5I5I5I5I5I5I4I2I0", 0, 0 }, LT = { "HgH|J>LSNOOQOgO5N,LTJgI*GfFPEdE0DLBlA[ASBHBuBbBWBPBKBTBnC$C2CFCSDAFeImLRL.N&OFDO>{<k=2<f<g<k<p<t<x<}=%=+=3===K=^=/=?=-=+=4=>=G=V=e=k=q=w=}>&>,>1>7><>@>E>L>R>T", 0, 0 } },
			roll = "rQr;r%qlqVqBq.pxpfpSpCp3^w^&]<[e[/ZqZg]#]$]?]]]t^,^@^A^3^0^*]']A]B[jYmX/XlG(ESClB;D/EtEsEtEtEsEtEsEtEsEsEsEsEsEsEsEsEtEsEsEsEsEsEsEsEsEsEtEtEtEsEsEsEsEsEtEtEt", drop = "P>PIPhQ7QkRDRwSJS~TVU1UlVJW,WlXQY7Y}Zv]#^+^z_@_G_M_X_e_o_r_r_s_s_b_2^L]Z[hZ{ZBZ#YvYnYhYcY`Y_Y_Y_Y_Y_Y_Y_Y_Y_Y_Y_YCX]WcVmV2UiUCTVSoSMS.RnRQR7Q{QeQPQ>Q/Q!PmPgPg", ahead = "O_O_O_O_O^OYOSOKOBO8O-O!NtNiN_NUNMNGNCNBNBNBNBNBNBNBNBNBNBNBNBNBNBNBNBNXOQP}RrU%WAY_]zb)e;f6f`f~g4g:g:g:g:g:g:g:g:g:g:g:g:g:g:g:g:g:g:g:g:g:g:g:g:g:g:g:g:g:g:", side = "O_O_O_O_OiP(PSQ0QsRaSTTJU@V4W!WeXAXmY,Y6Y6Y6Y6Y6Y6Y6Y6Y6Y6Y6Y6Y6Y6Y6Y6Y'XMWWVTUQTZT!SVS3RzRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRwRw", yaw = 0,
			slip = { "O_O_O_O_O_O_O_O_O_O_O_O_OLOFOIOQOPOSOOOtOaObOdOaOaO`O_O_O`OaO_O`ObOcOUOnOEO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", "O_O_O_O_O_O_O_O_O_O_O_O_OWOROLOMOUOdOzObO]OYOYO]O^O_O_O_O_O_O]O_OZOZOWOTO7O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", "O_O_O_O_O_O_O_O_O_O_O_O_O}OxOvOuOqOpOvOPOOOQOVO[O[O]O^O^O]O[O^O[OXO`OZOfO|O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", "O_O_O_O_O_O_O_O_O_O_O_O_OiOPO[O_OXO-N<O6OMOjOpO_O_O_O_O_O_O_O_O]OeObP)O_N~O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", "O_O_O_O_O_O_O_O_O_O_O_O_OeO`O_O_O`OaOcO^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O^O_OsO_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", "O_O_O_O_O_O_O_O_O_O_O_O_N9O2OQO]O>O@O@OqO^OdOhO_O_O_O_O_O_O_O_O^O_O]OQO_M:O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" },
			sheath = { "O_O_O_O_O_O_O_O_O_O_O_O_O`OdOhOnOtOyP#P*P1P6P9P:P:P:P:P:P:P:P:P:P:P:P9P6P/P(O~OzOwOuOsOqOoOmOkOiOhOfOeOdOcObOaO`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", "O_O_O_O_O_O_O_O_O_O_O_O_OXOJO8O%NsNjNcN[NUNPNNNNNNNNNNNNNNNNNNNNNNNNNNNVNeNtO$O-O1O5O9O=OAODOHOKONOPOSOUOWOYOZO]O^O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", "O_O_O_O_O_O_O_O_O_O_O_O_O`OaOcOdOdOdOcObO`O`O_O_O_O_O_O_O_O_O_O_O_O_O_OaOeOhOjOkOjOiOiOhOgOfOeOdOdOcObObOaOaO`O`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", "O_O_O_O_O_O_O_O_O_O_O_O_OtPHQ,QlRCRgS1SYS}T9TGTITITITITITITITITITITITESuS*R4QJQ&PuPiP]PQPGP>P5P-P&O}OwOrOmOiOfOdObO`O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", "O_O_O_O_O_O_O_O_O_O_O_O_OLN|NCMlMHM>MBMOMaMsM~N#N#N#N#N#N#N#N#N#N#N#N$N/NCN[NrO!O'O-O2O6O;O?OCOGOKONOQOTOVOXOZO[O^O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_", "O_O_O_O_O_O_O_O_O_O_O_O_OKNyN>MfMEMHMhN:NnO<OWO[O[O[O[O[O[O[O[O[O[O[OZOSOJOCO@O@OBOCOEOGOIOKOMOOOQOSOUOWOXOZO[O]O^O^O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_O_" }, } },
}
]==] })
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local BACKUP = "WeaponStylesInstallBackup"
local function log(line) table.insert(report, line) print("[WeaponStyles] " .. line) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
-- how often a piece is in a script: 0, 1 or 2 (more than once)
local function times(src, piece)
	local at = string.find(src, piece, 1, true)
	if not at then return 0 end
	return string.find(src, piece, at + 1, true) and 2 or 1, at
end

assert(MODE == "check" or MODE == "install" or MODE == "undo", "MODE is check, install or undo")
assert(not RunService:IsRunning(), "Stop the play test first: this changes the place itself")
local back = MODE == "undo"
local planned, wrong, there, todo = {}, 0, 0, 0
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	if not (s and s:IsA("LuaSourceContainer")) then
		wrong += 1
		log("MISSING script " .. p.path)
		continue
	end
	local src, done = string.gsub(s.Source, "\r\n", "\n"), 0
	for i = 1, #p.hunks do
		local h = p.hunks[back and #p.hunks + 1 - i or i]
		local o = 0 -- a place with two forms (the climbing installer writes the second): the one that stands here counts
		if h[3] and times(src, h[1]) == 0 and times(src, h[2]) == 0 then o = 2 end
		local from, to = h[o + (back and 2 or 1)], h[o + (back and 1 or 2)]
		local n, at = times(src, from)
		if from == to and n == 1 then
			there += 1
		elseif n == 1 then
			src = string.sub(src, 1, at - 1) .. to .. string.sub(src, at + #from)
			done += 1
		elseif n == 0 and times(src, to) == 1 then
			there += 1
		else
			wrong += 1
			log(("DOES NOT FIT: %s, place %d (found %d times): %s"):format(p.path, i, n, string.sub(from, 1, 160)))
		end
	end
	todo += done
	if done > 0 then table.insert(planned, { script = s, source = src, path = p.path, places = done }) end
end
for _, n in ipairs(NEW) do
	if not find(string.match(n.path, "^(.*)%.[^%.]+$")) and not string.find(n.path, "^ReplicatedStorage%.WeaponStyles%.") then
		wrong += 1
		log("MISSING place for " .. n.path)
	end
end
log(("%s: %d places to change in %d scripts, %d already done, %d don't fit, %d modules of its own"):format(MODE, todo, #planned, there, wrong, #NEW))
if MODE == "check" or wrong > 0 then
	log(wrong > 0 and "STOPPED, nothing was changed" or "everything fits, nothing was changed")
	return table.concat(report, "\n")
end

local backup = ServerStorage:FindFirstChild(BACKUP)
if not back then
	if not backup then
		backup = Instance.new("Folder")
		backup.Name = BACKUP
		backup.Parent = ServerStorage
	end
	for _, p in ipairs(planned) do
		if not backup:FindFirstChild(p.path) then
			local copy = p.script:Clone()
			copy.Name = p.path
			if copy:IsA("BaseScript") then copy.Disabled = true end
			copy.Parent = backup
		end
	end
	for _, n in ipairs(NEW) do
		local parentPath, name = string.match(n.path, "^(.*)%.([^%.]+)$")
		local parent = find(parentPath)
		local s = parent:FindFirstChild(name)
		if not s then
			s = Instance.new("ModuleScript")
			s.Name = name
			s.Parent = parent
		end
		s.Source = n.source
	end
end
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("%s: %d places (%d characters)"):format(p.path, p.places, #p.source))
end
if back then -- its own modules last: nobody asks for them any more
	for i = #NEW, 1, -1 do
		local s = find(NEW[i].path)
		if s then s:Destroy() end
	end
end
-- read again what was written
for _, p in ipairs(planned) do assert(p.script.Source == p.source, "not written whole: " .. p.path) end
for _, n in ipairs(NEW) do
	local s = find(n.path)
	assert(back and not s or not back and s and s.Source == n.source, "not written whole: " .. n.path)
end
log(back and "taken out again" or "installed and read back; play it before you save")
return table.concat(report, "\n")
