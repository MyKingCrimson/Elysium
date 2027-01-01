-- Elysium: installer of climbing whatever looks climbable, the quieter base movement and long weapons in vaults and slides.
-- Built by roblox/movement/rigging/build.py --set movement/climbing: do not edit. Runs in Edit mode, uploads nothing, can be run again.
--   MODE "check"    changes nothing: says for every place whether it fits, is already there, or doesn't fit
--   MODE "install"  only if every place fits; keeps a copy of each script first (ServerStorage.ClimbingInstallBackup)
--   MODE "undo"     takes exactly these changes out again and leaves what others changed since
local MODE = "check"

local PATCHES, NEW, report = {}, {}, {}
table.insert(PATCHES, { path = "ReplicatedStorage.AnimConfig", hunks = {
{ [=[
Backpedal = { stride = 0.72,]=], [=[
Backpedal = { stride = 0.8,]=] },
{ [=[
Strafe = { stride = 0.5,]=], [=[
Strafe = { stride = 0.72,]=] },
{ [=[
DipRate = 12.5, DipDamp = 0.6, DipKick = 0.38,]=], [=[
DipRate = 16, DipDamp = 0.65, DipKick = 0.4,]=] },
{ [=[
	MoveArms = 42,]=], [=[
	CarryRate = 16, -- how quickly a weapon goes to its carry and comes back to the guard (per second): as fast as the legs change
	TurnRate = 20, -- how quickly the stride swings round to a new direction (per second)
	MoveArms = 42,]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.Footwork", hunks = {
{ [=[
	ground: ((x: number, z: number, y: number) -> (number?, Vector3?))?, -- how much higher a body would stand there
	onFoot: ((side: number, x: number, z: number, y: number, kind: string, strength: number) -> ())?,
]=], [=[
	ground: ((x: number, z: number, y: number) -> (number?, Vector3?))?, -- how much higher a body would stand there
	tilts: boolean?, -- the ground itself moves (a deck): it is looked at anew every frame
	onFoot: ((side: number, x: number, z: number, y: number, kind: string, strength: number) -> ())?,
]=] },
{ [=[
		ft.load += ((if ft.down then 1 else 0) - ft.load) * k
		if not f.ground then ft.floorTo = f.y ft.floor = f.y end
]=], [=[
		ft.load += ((if ft.down then 1 else 0) - ft.load) * k
		if f.tilts then sample(ft, f, ft.x, ft.z) end
		if not f.ground then ft.floorTo = f.y ft.floor = f.y end
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.Kinematics", hunks = {
{ [=[
function K.clearFloor(fore, wrist, grip, tip, butt, ground, back, state, key, dt, share)]=], [=[
function K.clearFloor(fore, wrist, grip, tip, butt, ground, back, state, key, dt, share, moving) -- [WallScale] moving: in a vault or slide no shaft stands on its butt]=] },
{ [=[
	if long ~= tip then lift *=]=], [=[
	if long ~= tip and not moving then lift *=]=] },
{ [=[
function K.floorShare(wdef, full)]=], [=[
function K.floorShare(wdef, full, long) -- [WallScale] long: a vault or slide whose own arm holds the weapon (Locomotion.LongArm)]=] },
{ [=[
	return if wdef.Carry == "greatsword" then 0 else 1 - full
]=], [=[
	return if long and wdef.Carry ~= "greatsword" then 1 else 1 - full
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.Locomotion", hunks = {
{ [=[
	local function three(id) return { tr[id .. "1"] or 0, tr[id .. "2"] or 0, tr[id .. "3"] or 0 } end
	MOVES[name] = { n = m.n, loop = m.loop, full = m.full, seconds = m.frames / CFG.FPS, y = tr.y or 0, R = three("R"), W = three("W"), N = three("N"),
		legR = m.full and limb("R"), legL = m.full and limb("L"),
]=], [=[
	local function three(id) return { tr[id .. "1"] or 0, tr[id .. "2"] or 0, tr[id .. "3"] or 0 } end
	MOVES[name] = { name = name, n = m.n, loop = m.loop, full = m.full, seconds = m.frames / CFG.FPS, y = tr.y or 0, R = three("R"), W = three("W"), N = three("N"),
		legR = m.full and limb("R"), legL = m.full and limb("L"),
]=] },
{ [=[
		footR = not m.full and { tr.rf1 or 0, tr.rf2 or 0, tr.rf3 or 0, tr.rf4 or 0 }, footL = not m.full and { tr.lf1 or 0, tr.lf2 or 0, tr.lf3 or 0, tr.lf4 or 0 } }
end
-- Empty hands on a wall swing in plain curves: fn(u, own) -> shoulder x, out, elbow, wrist. own: the arm on the side
]=], [=[
		footR = not m.full and { tr.rf1 or 0, tr.rf2 or 0, tr.rf3 or 0, tr.rf4 or 0 }, footL = not m.full and { tr.lf1 or 0, tr.lf2 or 0, tr.lf3 or 0, tr.lf4 or 0 } }
end
-- A long weapon (greatsword, polearm, staff) in a move that folds the body: the arm that holds it takes one pose for the
-- whole move, found by tools/animlab/long_arms.luau so that blade and shaft stay out of the legs, the chest and the
-- ground. Per move and carry class: shoulder x, y, out, elbow, wrist x, y, z. No row = the one-handed arm of the bank.
L.LongHold = { greatsword = true, spear = true, staff = true }
L.LongArm = { -- found by tools/animlab/long_arms.luau
	-- vaults: the weapon rests over the right shoulder, point back, elbow low, a hand's width from the neck (set by hand
	-- from the carry of a run; arm_probe.luau says where it lies). Slide: a greatsword trails behind the body with its
	-- point just over the ground, a shaft lies low along the outside of the hip, point ahead.
	vaultstep = { greatsword = { 40, 0, 28, 128, 68, 0, 0 }, spear = { 40, 0, 28, 128, 68, 0, 0 }, staff = { 40, 0, 28, 128, 68, 0, 0 }, shieldspear = { -90, 0, 15, 0, 150, 0, 0 } },
	vaultside = { greatsword = { 40, 0, 38, 128, 45, -30, 20 }, spear = { 40, 0, 38, 128, 45, -30, 20 }, staff = { 40, 0, 38, 128, 45, -30, 20 }, shieldspear = { -90, 0, 10, 0, 120, 0, 0 } },
	vault = { greatsword = { 50, 0, 30, 120, 72, 0, 0 }, spear = { 50, 0, 30, 120, 72, 0, 0 }, staff = { 50, 0, 30, 120, 72, 0, 0 }, shieldspear = { -100, 0, 0, 0, 180, -15, -35 } },
	slide = { greatsword = { -35, 0, 0, 30, 150, -20, 20 }, spear = { -60, 0, 10, 84, -30, 18, 0 }, staff = { -60, 0, 10, 84, -30, 18, 0 }, shieldspear = { -80, 0, 45, 0, 180, 0, 0 } },
	-- a roll: one pose for each quarter of it. Only the spear beside a shield has a clean one; greatsword, spear and
	-- staff keep the arm of the bank (every pose tried swept them through the ground between the quarters)
	roll = { shieldspear = { { -40, 0, 10, 30, 210, 0, 0 }, { 40, 0, 0, 30, 330, 0, 0 }, { 100, 0, 5, 30, 330, 0, 0 }, { 100, 0, 5, 30, 300, 0, 0 } } },
	airdash = { greatsword = { 40, 0, 28, 128, 68, 0, 0 }, -- trails behind the body, like in the slide
		spear = { -15, 0, 15, 90, -30, 0, 0 },
		staff = { 0, 0, 0, 80, -80, 0, 0 },
		shieldspear = { -28, 0, 14, 40, 182, 0, 0 } },
}
for name, rows in pairs(L.LongArm) do if MOVES[name] then MOVES[name].long = rows end end
-- Climbing takes both hands: a long weapon swings onto the back before the first grip and returns on top. The climb
-- never waits for it. weights.stow (0..1) says how far it is there; whoever welds the weapon shows it with L.stowed.
-- how the body answers each: follow = how fast the weapon follows the hand (20: it arrives some 3 frames late)
L.Heavy = {
	greatsword = { follow = 20, swing = 0, hips = 3.5, pull = 5, balance = 13 },
	spear = { follow = 34, swing = 7, hips = 1, pull = 0, balance = 5 },
	staff = { follow = 34, swing = 7, hips = 1, pull = 0, balance = 5 },
	shieldspear = { follow = 34, swing = 5, hips = 0, pull = 0, balance = 0 },
}
L.StowSeconds = 0.15
L.Stow = { -- where the grip lies on the chest: flat and slanted across the back, clear of the head and the arms: a sword's hilt at the right shoulder and its point down, a shaft past the left side of the head
	greatsword = CFrame.new(0.55, 0.6, 0.74) * CFrame.Angles(0, 0, math.rad(148)),
	spear = CFrame.new(-0.5, 0.5, 0.95) * CFrame.Angles(0, 0, math.rad(30)),
	staff = CFrame.new(-0.5, 0.5, 0.95) * CFrame.Angles(0, 0, math.rad(30)),
	shieldspear = CFrame.new(-0.5, 0.5, 0.95) * CFrame.Angles(0, 0, math.rad(30)),
}
-- held: the weapon's CFrame in the hand; chest: the UpperTorso's; w: weights.stow. The weapon's CFrame to show.
function L.stowed(class, chest, held, w)
	local at = L.Stow[class]
	if not at or w <= 0 then return held end
	-- on its way it swings out past the right shoulder, not through the chest
	local k = smooth(w)
	local c = held:Lerp(chest * at, k)
	return c + chest:VectorToWorldSpace(Vector3.new(1.3, 0.7, 0.3)) * math.sin(math.pi * k)
end
-- Empty hands on a wall swing in plain curves: fn(u, own) -> shoulder x, out, elbow, wrist. own: the arm on the side
]=], [=[
		footR = not m.full and { tr.rf1 or 0, tr.rf2 or 0, tr.rf3 or 0, tr.rf4 or 0 }, footL = not m.full and { tr.lf1 or 0, tr.lf2 or 0, tr.lf3 or 0, tr.lf4 or 0 } }
end
-- A long weapon (greatsword, polearm, staff) in a move that folds the body: the arm that holds it takes one pose for the
-- whole move, found by tools/animlab/long_arms.luau so that blade and shaft stay out of the legs, the chest and the
-- ground. Per move and carry class: shoulder x, y, out, elbow, wrist x, y, z. No row = the one-handed arm of the bank.
L.LongHold = { greatsword = true, spear = true, staff = true }
L.LongArm = { -- found by tools/animlab/long_arms.luau
	-- vaults: the weapon rests over the right shoulder, point back, elbow low, a hand's width from the neck (set by hand
	-- from the carry of a run; arm_probe.luau says where it lies). Slide: a greatsword trails behind the body with its
	-- point just over the ground, a shaft lies low along the outside of the hip, point ahead.
	vaultstep = { greatsword = { 40, 0, 28, 128, 68, 0, 0 }, spear = { 40, 0, 28, 128, 68, 0, 0 }, staff = { 40, 0, 28, 128, 68, 0, 0 }, shieldspear = { -90, 0, 15, 0, 150, 0, 0 } },
	vaultside = { greatsword = { 40, 0, 38, 128, 45, -30, 20 }, spear = { 40, 0, 38, 128, 45, -30, 20 }, staff = { 40, 0, 38, 128, 45, -30, 20 }, shieldspear = { -90, 0, 10, 0, 120, 0, 0 } },
	vault = { greatsword = { 50, 0, 30, 120, 72, 0, 0 }, spear = { 50, 0, 30, 120, 72, 0, 0 }, staff = { 50, 0, 30, 120, 72, 0, 0 }, shieldspear = { -100, 0, 0, 0, 180, -15, -35 } },
	slide = { greatsword = { -35, 0, 0, 30, 150, -20, 20 }, spear = { -60, 0, 10, 84, -30, 18, 0 }, staff = { -60, 0, 10, 84, -30, 18, 0 }, shieldspear = { -80, 0, 45, 0, 180, 0, 0 } },
	-- a roll: one pose for each quarter of it. Only the spear beside a shield has a clean one; greatsword, spear and
	-- staff keep the arm of the bank (every pose tried swept them through the ground between the quarters)
	roll = { shieldspear = { { -40, 0, 10, 30, 210, 0, 0 }, { 40, 0, 0, 30, 330, 0, 0 }, { 100, 0, 5, 30, 330, 0, 0 }, { 100, 0, 5, 30, 300, 0, 0 } } },
	airdash = { greatsword = { 40, 0, 28, 128, 68, 0, 0 }, -- trails behind the body, like in the slide
		spear = { -15, 0, 15, 90, -30, 0, 0 },
		staff = { 0, 0, 0, 80, -80, 0, 0 },
		shieldspear = { -28, 0, 14, 40, 182, 0, 0 } },
}
for name, rows in pairs(L.LongArm) do if MOVES[name] then MOVES[name].long = rows end end
-- Climbing takes both hands: a long weapon swings onto the back before the first grip and returns on top. The climb
-- never waits for it. weights.stow (0..1) says how far it is there; whoever welds the weapon shows it with L.stowed.
-- how the body answers each: follow = how fast the weapon follows the hand (20: it arrives some 3 frames late)
L.Heavy = {
	greatsword = { follow = 20, swing = 0, hips = 3.5, pull = 5, balance = 13 },
	spear = { follow = 34, swing = 7, hips = 1, pull = 0, balance = 5 },
	staff = { follow = 34, swing = 7, hips = 1, pull = 0, balance = 5 },
	shieldspear = { follow = 34, swing = 5, hips = 0, pull = 0, balance = 0 },
}
L.StowSeconds = 0.15
L.Stow = { -- where the grip lies on the chest: slanted across the back, point up over the left shoulder
	greatsword = CFrame.new(0.15, -0.2, 0.85) * CFrame.Angles(0, 0, math.rad(32)),
	spear = CFrame.new(0.1, 0.5, 1.1) * CFrame.Angles(0, 0, math.rad(24)),
	staff = CFrame.new(0.1, 0.5, 1.1) * CFrame.Angles(0, 0, math.rad(24)),
	shieldspear = CFrame.new(0.1, 0.5, 1.1) * CFrame.Angles(0, 0, math.rad(24)),
}
-- held: the weapon's CFrame in the hand; chest: the UpperTorso's; w: weights.stow. The weapon's CFrame to show.
function L.stowed(class, chest, held, w)
	local at = L.Stow[class]
	if not at or w <= 0 then return held end
	-- on its way it swings out past the right shoulder, not through the chest
	local k = smooth(w)
	local c = held:Lerp(chest * at, k)
	return c + chest:VectorToWorldSpace(Vector3.new(1.3, 0.7, 0.3)) * math.sin(math.pi * k)
end
-- Empty hands on a wall swing in plain curves: fn(u, own) -> shoulder x, out, elbow, wrist. own: the arm on the side
]=], [=[
		footR = not m.full and { tr.rf1 or 0, tr.rf2 or 0, tr.rf3 or 0, tr.rf4 or 0 }, footL = not m.full and { tr.lf1 or 0, tr.lf2 or 0, tr.lf3 or 0, tr.lf4 or 0 } }
end
-- A long weapon (greatsword, polearm, staff) in a move that folds the body: the arm that holds it takes one pose for the
-- whole move, found by tools/animlab/long_arms.luau so that blade and shaft stay out of the legs, the chest and the
-- ground. Per move and carry class: shoulder x, y, out, elbow, wrist x, y, z. No row = the one-handed arm of the bank.
L.LongHold = { greatsword = true, spear = true, staff = true }
L.LongArm = { -- found by tools/animlab/long_arms.luau
	-- vaults: the weapon rests over the right shoulder, point back, elbow low, a hand's width from the neck (set by hand
	-- from the carry of a run; arm_probe.luau says where it lies). Slide: a greatsword trails behind the body with its
	-- point just over the ground, a shaft lies low along the outside of the hip, point ahead.
	vaultstep = { greatsword = { 40, 0, 28, 128, 68, 0, 0 }, spear = { 40, 0, 28, 128, 68, 0, 0 }, staff = { 40, 0, 28, 128, 68, 0, 0 }, shieldspear = { -90, 0, 15, 0, 150, 0, 0 } },
	vaultside = { greatsword = { 40, 0, 38, 128, 45, -30, 20 }, spear = { 40, 0, 38, 128, 45, -30, 20 }, staff = { 40, 0, 38, 128, 45, -30, 20 }, shieldspear = { -90, 0, 10, 0, 120, 0, 0 } },
	vault = { greatsword = { 50, 0, 30, 120, 72, 0, 0 }, spear = { 50, 0, 30, 120, 72, 0, 0 }, staff = { 50, 0, 30, 120, 72, 0, 0 }, shieldspear = { -100, 0, 0, 0, 180, -15, -35 } },
	slide = { greatsword = { -35, 0, 0, 30, 150, -20, 20 }, spear = { -60, 0, 10, 84, -30, 18, 0 }, staff = { -60, 0, 10, 84, -30, 18, 0 }, shieldspear = { -80, 0, 45, 0, 180, 0, 0 } },
	-- a roll: one pose for each quarter of it. Only the spear beside a shield has a clean one; greatsword, spear and
	-- staff keep the arm of the bank (every pose tried swept them through the ground between the quarters)
	roll = { shieldspear = { { -40, 0, 10, 30, 210, 0, 0 }, { 40, 0, 0, 30, 330, 0, 0 }, { 100, 0, 5, 30, 330, 0, 0 }, { 100, 0, 5, 30, 300, 0, 0 } } },
	airdash = { greatsword = { 40, 0, 28, 128, 68, 0, 0 }, -- trails behind the body, like in the slide
		spear = { -15, 0, 15, 90, -30, 0, 0 },
		staff = { 0, 0, 0, 80, -80, 0, 0 },
		shieldspear = { -28, 0, 14, 40, 182, 0, 0 } },
}
for name, rows in pairs(L.LongArm) do if MOVES[name] then MOVES[name].long = rows end end
-- Climbing takes both hands: a long weapon swings onto the back before the first grip and returns on top. The climb
-- never waits for it. weights.stow (0..1) says how far it is there; whoever welds the weapon shows it with L.stowed.
-- how the body answers each: follow = how fast the weapon follows the hand (20: it arrives some 3 frames late)
L.Heavy = {
	greatsword = { follow = 20, swing = 0, hips = 3.5, pull = 5, balance = 13 },
	spear = { follow = 34, swing = 7, hips = 1, pull = 0, balance = 5 },
	staff = { follow = 34, swing = 7, hips = 1, pull = 0, balance = 5 },
	shieldspear = { follow = 34, swing = 5, hips = 0, pull = 0, balance = 0 },
}
L.StowSeconds = 0.15
L.Stow = { -- where the grip lies on the chest: flat and slanted across the back, clear of the head and the arms: a sword's hilt at the right shoulder and its point down, a shaft past the left side of the head
	greatsword = CFrame.new(0.55, 0.6, 0.74) * CFrame.Angles(0, 0, math.rad(148)),
	spear = CFrame.new(-0.5, 0.5, 0.95) * CFrame.Angles(0, 0, math.rad(30)),
	staff = CFrame.new(-0.5, 0.5, 0.95) * CFrame.Angles(0, 0, math.rad(30)),
	shieldspear = CFrame.new(-0.5, 0.5, 0.95) * CFrame.Angles(0, 0, math.rad(30)),
}
-- held: the weapon's CFrame in the hand; chest: the UpperTorso's; w: weights.stow. The weapon's CFrame to show.
function L.stowed(class, chest, held, w)
	local at = L.Stow[class]
	if not at or w <= 0 then return held end
	-- on its way it swings out past the right shoulder, not through the chest
	local k = smooth(w)
	local c = held:Lerp(chest * at, k)
	return c + chest:VectorToWorldSpace(Vector3.new(1.3, 0.7, 0.3)) * math.sin(math.pi * k)
end
-- Empty hands on a wall swing in plain curves: fn(u, own) -> shoulder x, out, elbow, wrist. own: the arm on the side
]=] },
{ [=[
			local blade = sg > 0 and bladeR or sg < 0 and bladeL or false
			local arm = (own and m.armR or m.armL)[blade] or m.armL[blade]
]=], [=[
			local blade = sg > 0 and bladeR or sg < 0 and bladeL or false
			local long = sg > 0 and mir > 0 and m.long and m.long[blade]
			if blade and blade ~= "shield" then blade = true end
			local arm = (own and m.armR or m.armL)[blade] or m.armL[blade]
]=] },
{ [=[
			-- arms are kept as angles of their own side: + is always outward
			if m.swing and (not blade or blade == true and m.trail) then
				local x, z, e, h, y, hy, hz = (blade and m.trail or m.swing)(u, own)
]=], [=[
			-- arms are kept as angles of their own side: + is always outward
			if long then
				if type(long[1]) == "table" then
					-- one pose for each part of the move, run into each other
					local n = #long
					local x = math.clamp(u, 0, 1) * n - 0.5
					local i = math.clamp(math.floor(x), 0, n - 1)
					local a, b, t = long[math.max(i, 1)], long[math.min(i + 1, n)], smooth(x - i)
					put(out, "RS", lerp(a[1], b[1], t), lerp(a[2], b[2], t), lerp(a[3], b[3], t))
					put(out, "RE", lerp(a[4], b[4], t), 0, 0)
					put(out, "RW", a[5] + wrapDeg(b[5] - a[5]) * t, lerp(a[6], b[6], t), lerp(a[7], b[7], t))
				else
					put(out, "RS", long[1], long[2], long[3])
					put(out, "RE", long[4], 0, 0)
					put(out, "RW", long[5], long[6], long[7])
				end
			elseif m.swing and (not blade or blade == true and m.trail) then
				local x, z, e, h, y, hy, hz = (blade and m.trail or m.swing)(u, own)
]=] },
{ [=[
local REACH = LEG.Thigh + LEG.Shin - 0.015
local STAND = LEG.Thigh + LEG.Shin -- hip above a standing ankle
]=], [=[
local REACH = LEG.Thigh + LEG.Shin - 0.015
local ANKLE = 30 -- degrees a standing foot may be turned against its shin before it gives way
local STAND = LEG.Thigh + LEG.Shin -- hip above a standing ankle
]=] },
{ [=[
	local hx, hz, k, ax, az = KIN.legIK(sg, l.X, l.Y + LEG.HipY, l.Z, pel, toe)
	local v = 1 - w
]=], [=[
	local hx, hz, k, ax, az = KIN.legIK(sg, l.X, l.Y + LEG.HipY, l.Z, pel, toe)
	-- A bent leg that is carried out to the side turns its shin, and the foot with it: stepping sideways a standing
	-- sole would twist on its spot by up to 60 degrees, and a heel lifted on a turned foot would roll it onto its edge.
	-- So the ankle is worked out from the foot itself: level, its toes where it was set down (`turn` from the hips),
	-- the heel lifted about its own width.
	local ay = turn
	do
		local shin = pel * CFrame.Angles(math.rad(hx), 0, math.rad(hz)) * CFrame.Angles(math.rad(k), 0, 0)
		local pl = pel.LookVector
		local a = shin:Inverse() * CFrame.Angles(0, math.atan2(-pl.X, -pl.Z) + math.rad(turn), 0) * CFrame.Angles(-math.rad(toe), 0, 0)
		local back, rightV, upV = -a.LookVector, a.RightVector, a.UpVector -- Rx * Ry * Rz read back
		if math.abs(back.X) < 0.98 then
			local sx, sy, sz = math.deg(math.atan2(-back.Y, back.Z)), math.deg(math.asin(back.X)), math.deg(math.atan2(-upV.X, rightV.X))
			-- no ankle twists further than this: in a hard turn the foot comes round with the leg instead of snapping after it
			local past = math.max(0, math.abs(sy) - ANKLE)
			local give = math.min(1, past / 45)
			ax, az = sx + (ax - sx) * give, sz + (az - sz) * give
			ay = sy - math.sign(sy) * past * 0.7
		end
	end
	local v = 1 - w
]=] },
{ [=[
		p[1] = p[1] * v + (i == 1 and hx or i == 2 and k or ax) * w
		p[2] = p[2] * v + (i == 3 and turn or 0) * w
		p[3] = p[3] * v + (i == 1 and hz or i == 3 and az or 0) * w
]=], [=[
		p[1] = p[1] * v + (i == 1 and hx or i == 2 and k or ax) * w
		p[2] = p[2] * v + (i == 3 and ay or 0) * w
		p[3] = p[3] * v + (i == 1 and hz or i == 3 and az or 0) * w
]=] },
{ [=[
local NONE = { 1, 1 }
local weightsOut = { move = 0, travel = 0, run = 0, air = 0, full = 0, carry = 0, phase = 0, land = 0 }

]=], [=[
local NONE = { 1, 1 }
local weightsOut = { stow = 0, long = false, dashing = false, move = 0, travel = 0, run = 0, air = 0, full = 0, carry = 0, phase = 0, land = 0 }

-- The body now lives in another space (it came aboard a ship, or left one): what it remembers of places is forgotten, its stride goes on.
function L.moved(st)
	FOOT.free(st.fw)
	st.fw.primed = false
	st.takeY = nil
end

]=] },
{ [=[
--     onFoot = fn(side, x, z, y, "step" | "push" | "land" | "skid" | "slide", strength 0..1), world studs, y as a root height;
--     skirt = bool (a long stiff skirt: see L.skirt);
]=], [=[
--     onFoot = fn(side, x, z, y, "step" | "push" | "land" | "skid" | "slide", strength 0..1), world studs, y as a root height;
--     deck = a DeckLegs State, on a moving ship: balance, stagger, brace, slide; wade = WaterEdge.wade(depth), standing in water;
--     skirt = bool (a long stiff skirt: see L.skirt);
]=] },
{ [=[
	local dashing = st.dashT > 0
	local dirRate = dashing and 35 or 14
	if speed > 1 then
]=], [=[
	local dashing = st.dashT > 0
	local dirRate = dashing and 35 or LC.TurnRate or 14
	if speed > 1 then
]=] },
{ [=[
	fr.ground, fr.onFoot = full_.ground, onFoot
	FOOT.weight(fw, dt, fr)
]=], [=[
	fr.ground, fr.onFoot = full_.ground, onFoot
	local deck = full_.deck -- a moving deck underfoot (DeckLegs): balance, brace, slide
	fr.tilts = deck ~= nil
	local wade = full_.wade -- water over the ground (WaterEdge.wade): { deep, lift }
	if wade and wade.deep <= 0 and wade.lift <= 0 then wade = nil end
	FOOT.weight(fw, dt, fr)
]=] },
{ [=[
	local short = lerp(1, SF.stride, sa * sa) * lerp(1, BP.stride, back) * lerp(0.5, 1, smooth(st.speed / LC.Gaits.walk.speed))
	local len = g.stride / cadMul * short
]=], [=[
	local short = lerp(1, SF.stride, sa * sa) * lerp(1, BP.stride, back) * lerp(0.5, 1, smooth(st.speed / LC.Gaits.walk.speed))
	if deck then short *= deck.short end
	if wade then
		-- in the shallows the feet come clear of the water; deeper they push through it in shorter steps
		short *= 1 - 0.24 * wade.deep
		g.lift += 0.62 * wade.lift * math.clamp(st.speed / 4, 0, 1)
	end
	local len = g.stride / cadMul * short
]=] },
{ [=[
	swayZ += math.clamp((fw.shiftX * fr.bx + fw.shiftZ * fr.bz) / scale, -most, most) * free

	-- arms: opposite arm and leg, a beat behind them; elbows fold as the pace rises -------
	local sw = carry and carry.swing or NONE
]=], [=[
	swayZ += math.clamp((fw.shiftX * fr.bx + fw.shiftZ * fr.bz) / scale, -most, most) * free

	if deck then
		-- hips first, chest after them; the neck keeps the eyes on the horizon
		local on = (1 - st.air) * (1 - dw)
		add(pose, "R", deck.tiltF * 0.45, 0, -deck.tiltR * 0.45, on)
		add(pose, "W", deck.tiltF * 0.55, 0, -deck.tiltR * 0.55, on)
		swayX += deck.hipX / scale * on
		swayZ += deck.hipZ / scale * on
		sink += deck.sink * on
	end

	-- arms: opposite arm and leg, a beat behind them; elbows fold as the pace rises -------
	local sw = carry and carry.swing or NONE
]=] },
{ [=[
	add(pose, "LE", elbow + 8 * eR * wa, 0, 0, lArm)
	-- they are the last to hear of a start or a stop
]=], [=[
	add(pose, "LE", elbow + 8 * eR * wa, 0, 0, lArm)
	if deck then
		-- out to both sides for balance, the one over the high side higher; a catching step flings the other one up
		local out, hi, fl = deck.arms, deck.high, deck.fling
		add(pose, "RS", 10 * out - 8 * deck.crouch, 0, 38 * out + 26 * hi * out - 42 * math.min(0, fl) + 14 * math.max(0, fl), rArm)
		add(pose, "LS", 10 * out - 8 * deck.crouch, 0, -(38 * out - 26 * hi * out + 42 * math.max(0, fl) - 14 * math.min(0, fl)), lArm)
		add(pose, "RE", 26 * out + 30 * deck.crouch, 0, 0, rArm)
		add(pose, "LE", 26 * out + 30 * deck.crouch, 0, 0, lArm)
	end
	if wade then
		-- the body leans into the water and turns from the hips; the arms are kept out of it, bent, and row along
		local on = wade.deep * (1 - st.air) * (1 - dw)
		local row = 14 * aR * w
		add(pose, "R", -7 * on * w, 0, 0, 1)
		add(pose, "W", -5 * on * w, 8 * aR * on * w, 0, 1)
		add(pose, "RS", 24 * on + (armAmp * aR * 0.6 + row) * on, 0, 46 * on, rArm)
		add(pose, "LS", 24 * on - (armAmp * aR * 0.6 + row) * on, 0, -46 * on, lArm)
		add(pose, "RE", 22 * on, 0, 0, rArm)
		add(pose, "LE", 22 * on, 0, 0, lArm)
	end
	-- they are the last to hear of a start or a stop
]=] },
{ [=[
	local stepR, stepL = 0, 0
	if idle > 0.95 and not full_.guard and fw.R.step < 0 and fw.L.step < 0 then
		if not st.nextGesture then st.nextGesture = st.time + lerp(ID.every[1], ID.every[2], math.random()) end
]=], [=[
	local stepR, stepL = 0, 0
	if idle > 0.95 and not full_.guard and not (deck and deck.rough > 0.2) and fw.R.step < 0 and fw.L.step < 0 then
		if not st.nextGesture then st.nextGesture = st.time + lerp(ID.every[1], ID.every[2], math.random()) end
]=] },
{ [=[
	local hold = full_.hold
	local bladeR, bladeL = hold ~= nil and hold ~= "bow", hold == "shield" and "shield" or hold == "dual" or hold == "bow"
	local dashDrop, full = 0, 0
	local spots, spotK, spotMir -- where a dash that is not `full` puts the feet
]=], [=[
	local hold = full_.hold
	-- (a long weapon is named by its class, or by opts.long when a shield hand carries a spear beside it)
	local bladeR, bladeL = hold ~= nil and hold ~= "bow" and (full_.long or L.LongHold[hold] and hold or true), hold == "shield" and "shield" or hold == "dual" or hold == "bow"
	local dashDrop, full = 0, 0
	local stowing = type(opts) == "table" and (opts.parkour == "climb" or opts.parkour == "scale") and type(bladeR) == "string" and L.Stow[bladeR] ~= nil
	st.stow = math.clamp((st.stow or 0) + (stowing and dt or -dt) / L.StowSeconds, 0, 1)
	weightsOut.long, weightsOut.dashing = false, st.dashT > 0
	weightsOut.stow, weightsOut.stowClass = st.stow, stowing and bladeR or st.stow > 0 and weightsOut.stowClass or nil
	local spots, spotK, spotMir -- where a dash that is not `full` puts the feet
]=] },
{ [=[
				full = k
			else
]=], [=[
				full = k
				weightsOut.long = type(bladeR) == "string" and m.long ~= nil and m.long[bladeR] ~= nil
			else
]=] },
{ [=[
			end
			d = readMove(shownPose, m, u, mir, bladeR, bladeL) * scale
			soften(st.pkArms, shownPose, dt, st.pkT <= dt * 1.5)
			if st.pkState == "slide" then
]=], [=[
			end
			d = readMove(shownPose, m, u, mir, stowing and false or bladeR, bladeL) * scale
			soften(st.pkArms, shownPose, dt, st.pkT <= dt * 1.5)
			-- the body answers a long weapon's weight. Control is back at once; only the weight follows.
			local heavy = not stowing and type(bladeR) == "string" and m.long and m.long[bladeR] and L.Heavy[bladeR]
			weightsOut.long = heavy ~= nil and heavy ~= false
			if heavy then
				local t, rw = st.pkT or 0, shownPose.RW
				-- the weapon arrives after the hand that carries it
				local q = st.longW
				if not q then q = { rw[1], rw[2], rw[3] } st.longW = q end
				local k = 1 - math.exp(-heavy.follow * dt)
				q[1] += wrapDeg(rw[1] - q[1]) * k q[2] += (rw[2] - q[2]) * k q[3] += (rw[3] - q[3]) * k
				rw[1], rw[2], rw[3] = q[1], q[2], q[3]
				rw[1] += heavy.swing * math.exp(-t * 9) * math.sin(t * 22) -- a light shaft swings along for a moment
				local w = smooth(t / 0.12)
				shownPose.R[3] += heavy.hips * w -- the hips lean against it
				shownPose.W[3] -= heavy.hips * 0.6 * w
				shownPose.RS[1] -= heavy.pull * w -- and it pulls its shoulder back
				shownPose.LS[3] -= heavy.balance * w -- the free arm balances
				shownPose.LS[1] += heavy.balance * 0.4 * w
			else
				st.longW = nil
			end
			if st.pkState == "slide" then
]=] },
{ [=[
			local half = lerp(0.48, 0.4, run) * sg
			wish.x, wish.z, wish.up, wish.toe, wish.u, wish.ahead = half * cy + alongX * ahead, -half * sy + alongZ * ahead, up, toe, u, ahead
]=], [=[
			local half = lerp(0.48, 0.4, run) * sg
			if deck then half += deck.wide * 0.7 * sg end
			wish.x, wish.z, wish.up, wish.toe, wish.u, wish.ahead = half * cy + alongX * ahead, -half * sy + alongZ * ahead, up, toe, u, ahead
]=] },
{ [=[
			wish.homeUp = sg > 0 and stepR or stepL
		end
]=], [=[
			wish.homeUp = sg > 0 and stepR or stepL
			if deck then
				-- the foot on the side of the fall goes furthest; sliding, one leads down the deck and one trails
				local lead = (math.abs(deck.splitX) > 0.2 and (deck.splitX > 0 and 1 or -1) or 1) * sg
				wish.homeX += deck.wide * sg + deck.stepX * (deck.stepX * sg > 0 and 1 or 0.55) + deck.splitX * lead
				wish.homeZ += deck.stepZ + deck.splitZ * lead
				wish.x += deck.stepX * 0.6
				wish.z += deck.stepZ * 0.4
			end
		end
]=] },
{ [=[
			plant(pose, side, x, z, rise, tilt, pel, swayX, py, swayZ, own, spots and 0 or away, spots and 1 or ft.load)
		end
]=], [=[
			plant(pose, side, x, z, rise, tilt, pel, swayX, py, swayZ, own, spots and 0 or away, spots and 1 or ft.load)
			if deck then pose[side .. "A"][3] += math.deg(math.atan(deck.sideR)) * own * (1 - math.clamp(ft.up * 2, 0, 1)) end -- the sole lies on the slanting plank
		end
]=] },
{ [=[
	weightsOut.full = full
	weightsOut.phase = p
]=], [=[
	weightsOut.full = full
	if weightsOut.long or st.stow > 0 then st.longOut = 0.25 else st.longOut = math.max(0, (st.longOut or 0) - dt) end
	weightsOut.long = st.longOut > 0 and not stowing -- on the way out of the move as well
	weightsOut.phase = p
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.Parkour", hunks = {
{ [=[
	AirDash = {
		Charges = 1,]=], [=[
	-- [WallScale] after the run up a wall the hands stay on it: a climb that lasts, on every face too steep to walk
	Scale = {
		Up = 7, Down = 8, Side = 5.5, Close = 8, -- studs per second: up, down, along the wall, in to it or off it
		StandOff = 1.55, Reach = 2.6, -- from the body's centre to the wall; how far the hands feel for it
		Steepest = 0.64, -- |normal.Y| of a face that is climbed: from 50 degrees up to one that leans 40 degrees over you
		Facing = 0.5, Least = 3, -- how squarely you face it (dot); how much of the chest must find something to hold
		Edge = 3.4, Stand = 0.5, -- a top this far over the body's centre is pulled over, and it may slope this much (normal.Y)
		Depths = { 0.9, 1.5, 2.2, 3 }, Lean = 1.1, LeanMost = 1.9, Lips = { 1.2, 2, 3, 4 }, -- studs behind the edge where a foothold is felt for; out from under a lip
		Catch = 90, -- studs/s lost per second when the hands catch a fall
		Time = 0.34, Lunge = 0.4, -- seconds of the pull over the top; of a jump upward on the wall
		Winded = 6, -- studs/s down the wall when the breath is gone
		Mantle = { After = 0.12, Slow = 7 }, -- walking into a low edge for this long steps or climbs onto it, slower than this
		-- a body that is wedged: after this long, this little moved, it is eased to the nearest place it fits
		Shut = 1.35, Ease = { After = 0.6, Push = 1.2, Still = 0.3, Time = 0.22, Far = { 0, 1.5, 3, 4.5, 6 }, Up = { 0.5, 2, 4, 6.5, 9 }, Floor = 30, Most = 16 },
	},
	AirDash = {
		Charges = 1,]=] },
{ [=[
climb = true, slide = true]=], [=[
climb = true, scale = true, slide = true]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.TravelCam", hunks = {
{ [=[
-- default since 2026), so the ways to do it are tried in turn until the hips really follow; if none does, the view stays bare too.
local WAYS = { "C0", "Attachment", "Transform", "none" }
local hips, hipsOf, low = nil :: any, nil :: Model?, nil :: BasePart?
]=], [=[
-- default since 2026), so the ways to do it are tried in turn until the hips really follow; if none does, the view stays bare too.
-- Root: the whole figure goes aside for the picture alone and is back in its place before the next physics step, so speed, hits and
-- the server never see it (Dec 24 in Studio: today's joints obey neither an attachment nor a pose set this late in the frame)
local WAYS = { "C0", "Attachment", "Transform", "Root", "none" }
local rootAside, rootTrue, rootShown = nil :: BasePart?, CFrame.identity, CFrame.identity
local function rootBack()
	local r = rootAside
	if not r then return end
	rootAside = nil
	if not r.Parent then return end
	local at = r.CFrame
	r.CFrame = if at == rootShown then rootTrue else at + (rootTrue.Position - rootShown.Position) -- (moved by someone since: their word counts)
end
local hips, hipsOf, low = nil :: any, nil :: Model?, nil :: BasePart?
]=] },
{ [=[
	local still = by.Magnitude < 0.004
	if still and not hipsSet then return true end
]=], [=[
	local still = by.Magnitude < 0.004
	if WAYS[way] == "Root" then
		rootBack()
		if still then return true end
		local before = (low :: BasePart).Position
		rootAside, rootTrue = root, root.CFrame
		root.CFrame = rootTrue + by
		rootShown = root.CFrame
		if not wayKept and by.Magnitude > 0.03 then
			wayTried += 1
			if ((low :: BasePart).Position - before - by).Magnitude < by.Magnitude * 0.3 then wayWorked += 1 end
			if wayTried >= 6 then
				wayKept = wayWorked >= 4
				if not wayKept then
					rootBack()
					nextWay(char, root, way + 1)
					return false
				end
			end
		end
		return true
	end
	if still and not hipsSet then return true end
]=] },
{ [=[
	if not cam then return end
	place(dt, char, root, hum)
]=], [=[
	if not cam then return end
	rootBack() -- (normally long done)
	place(dt, char, root, hum)
]=] },
{ [=[
	end)
	-- sprint, gallop and landing read the lens between frames: they must find their own value, never ours
]=], [=[
	end)
	RunService.PreSimulation:Connect(rootBack)
	-- sprint, gallop and landing read the lens between frames: they must find their own value, never ours
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.WeaponAnims", hunks = {
{ [=[
	local most = A.ArmTurnRate * dt
	return angle > most and from:Lerp(to, most / angle) or to
end

-- Two-bone IK: returns the LeftShoulder and LeftElbow Transforms that put the
]=], [=[
	local most = A.ArmTurnRate * dt
	return angle > most and from:Lerp(to, most / angle) or to
end

-- Two-bone IK: the shoulder and elbow Transforms that put a hand on `target` (world), the elbow where the pose has it.
-- torsoCF: where the chest is, if that is known better than from the last picture.
function A.armTo(char, right, target, torsoCF)
	local torso = char:FindFirstChild("UpperTorso")
	local side = right and "Right" or "Left"
	local ua, la, hand = char:FindFirstChild(side .. "UpperArm"), char:FindFirstChild(side .. "LowerArm"), char:FindFirstChild(side .. "Hand")
	if not (torso and ua and la and hand) then return end
	local ls, le, lw = ua:FindFirstChild(side .. "Shoulder"), la:FindFirstChild(side .. "Elbow"), hand:FindFirstChild(side .. "Wrist")
	if not (ls and le and lw) then return end
	local _, sc0, sc1 = frames(ls)
	local _, ec0, ec1 = frames(le)
	local _, wc0 = frames(lw)
	local l1 = (ec0.Position - sc1.Position).Magnitude
	local l2 = (wc0.Position - ec1.Position).Magnitude + 0.25
	local bone = ec0.Position - sc1.Position
	-- the shoulder joint sits beside the arm, so a straight arm reaches a little less far than its bones add up to
	local reach = math.sqrt(bone.X ^ 2 + (Vector3.new(0, bone.Y, bone.Z).Magnitude + l2) ^ 2) - 0.01
	local tcf = torsoCF or torso.CFrame
	local s = (tcf * sc0).Position
	local toT = target - s
	if toT.Magnitude < 1e-3 then return end
	local dir = toT.Unit
	local d = math.clamp(toT.Magnitude, math.abs(l1 - l2) + 0.05, reach)
	local cosA = math.clamp((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1)
	-- the elbow goes to the side where the pose has it: clips keep it clear of the body
	local pole = (tcf * sc0 * ls.Transform * sc1:Inverse() * ec0).Position - s
	local n = pole - dir * pole:Dot(dir)
	if n.Magnitude < 0.08 then
		pole = tcf:VectorToWorldSpace(Vector3.new(right and 0.6 or -0.6, -1, 0.2))
		n = pole - dir * pole:Dot(dir)
		if n.Magnitude < 1e-3 then n = right and tcf.RightVector or -tcf.RightVector end
	end
	n = n.Unit
	local elbow = s + dir * cosA * l1 + n * math.sqrt(1 - cosA * cosA) * l1
	local handPos = s + dir * d
	-- the shoulder joint sits beside the arm, not on top of it: the hinge of the elbow (x) is the
	-- axis square to the forearm that puts the upper arm's own elbow end on that spot
	local u, f = (elbow - s).Unit, (handPos - elbow).Unit
	local side = u - f * u:Dot(f)
	local x = tcf.RightVector
	if side.Magnitude > 1e-3 then
		local want = math.clamp(bone.X / l1 / side.Magnitude, -1, 1)
		side = side.Unit
		local up = f:Cross(side)
		x = side * want - up * math.sqrt(1 - want * want) -- of the two ways, the one an elbow can bend
	end
	-- upper arm: x known, y from the bone
	local flat = Vector3.new(0, bone.Y, bone.Z)
	local across = u * l1 - x * bone.X
	local uaRot
	if across.Magnitude > 1e-3 and flat.Magnitude > 1e-3 then
		uaRot = CFrame.fromMatrix(Vector3.zero, x, -(across - x * across:Dot(x)).Unit)
	else
		uaRot = limbRotation(s, elbow, x)
	end
	local uaCF = CFrame.new(s - uaRot:VectorToWorldSpace(sc1.Position)) * uaRot
	local laRot = limbRotation(elbow, handPos, x)
	local laCF = CFrame.new(elbow - laRot:VectorToWorldSpace(ec1.Position)) * laRot
	local shoulderT = sc0:Inverse() * tcf:Inverse() * uaCF * sc1
	local elbowT = ec0:Inverse() * uaCF:Inverse() * laCF * ec1
	return shoulderT, elbowT, ls, le
end

-- The same for a leg: the hip and knee Transforms that put that ankle on `target` (world), knee forward. hipsCF: where the LowerTorso is
-- (default: last frame's). side: how far the knee points outward (0 = straight ahead).
function A.legTo(char, right, target, hipsCF, side)
	local name = right and "Right" or "Left"
	local hips, ul, ll, foot = char:FindFirstChild("LowerTorso"), char:FindFirstChild(name .. "UpperLeg"), char:FindFirstChild(name .. "LowerLeg"), char:FindFirstChild(name .. "Foot")
	if not (hips and ul and ll and foot) then return end
	local hj, kj, aj = ul:FindFirstChild(name .. "Hip"), ll:FindFirstChild(name .. "Knee"), foot:FindFirstChild(name .. "Ankle")
	if not (hj and kj and aj) then return end
	local _, hc0, hc1 = frames(hj)
	local _, kc0, kc1 = frames(kj)
	local _, ac0 = frames(aj)
	local thigh, shin = kc0.Position - hc1.Position, ac0.Position - kc1.Position
	local l1, l2 = thigh.Magnitude, shin.Magnitude
	local tcf = hipsCF or hips.CFrame
	local from = (tcf * hc0).Position
	local to = target - from
	if to.Magnitude < 1e-3 then return end
	local dir, d = to.Unit, math.clamp(to.Magnitude, math.abs(l1 - l2) + 0.05, l1 + l2 - 0.01)
	-- a foot at the height of the hips or above: the knee points up, or it would flip over when the foot passes straight ahead
	local high = math.max(0, dir:Dot(tcf.UpVector) + 0.3) * 2.4
	local ahead = tcf.LookVector + tcf.UpVector * (0.25 + high) + tcf.RightVector * ((right and 1 or -1) * (side or 0))
	local n = ahead - dir * ahead:Dot(dir)
	if n.Magnitude < 1e-3 then return end
	n = n.Unit
	local cosA = math.clamp((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1)
	local knee = from + dir * cosA * l1 + n * math.sqrt(1 - cosA * cosA) * l1
	local ankle = from + dir * d
	local x = dir:Cross(n) -- the hinge: the front of the leg looks where the knee points
	local uRot = limbRotation(from, knee, x)
	local uCF = CFrame.new(from - uRot:VectorToWorldSpace(hc1.Position)) * uRot
	local lRot = limbRotation(knee, ankle, x)
	local lCF = CFrame.new(knee - lRot:VectorToWorldSpace(kc1.Position)) * lRot
	return hc0:Inverse() * tcf:Inverse() * uCF * hc1, kc0:Inverse() * uCF:Inverse() * lCF * kc1, hj, kj
end

-- Two-bone IK: returns the LeftShoulder and LeftElbow Transforms that put the
]=] }
} })
table.insert(PATCHES, { path = "StarterPlayer.StarterPlayerScripts.CombatClient", hunks = {
{ [=[
local FOOTFALL = require(ReplicatedStorage:WaitForChild("Footfall"))
]=], [=[
local SCALE = require(ReplicatedStorage:WaitForChild("ScalePose")) -- [WallScale] hand over hand, weapon on the back
local FOOTFALL = require(ReplicatedStorage:WaitForChild("Footfall"))
]=] },
{ [=[
			opts.hold = carryClass
]=], [=[
			opts.hold = carryClass
			opts.long = carryClass == "shield" and (w.Reach or 0) > 4 and "shieldspear" or nil -- [WallScale] a spear beside a shield is still a long shaft in a vault
]=] },
{ [=[
		r.carryW += (carryTarget - r.carryW) * (1 - math.exp(-9 * dt))
]=], [=[
		r.carryW += (carryTarget - r.carryW) * (1 - math.exp(-(not weights.dashing and (weights.full or 0) < 0.05 and ACFG.Loco.CarryRate or 9) * dt)) -- [WallScale] the rate
]=], [=[
		r.carryW += (carryTarget - r.carryW) * (1 - math.exp(-(ACFG.Loco.CarryRate or 9) * dt))
]=], [=[
		r.carryW += (carryTarget - r.carryW) * (1 - math.exp(-(not weights.dashing and (weights.full or 0) < 0.05 and ACFG.Loco.CarryRate or 9) * dt)) -- [WallScale] the rate, slower in a dash
]=] },
{ [=[
KIN.floorShare(w, weights.full or 0))]=], [=[
KIN.floorShare(w, weights.full or 0, weights.long), weights.long) -- [WallScale] weights.long]=] },
{ [=[
			end
		end

		if DEBUG.enabled then
			local frame]=], [=[
			end
		end
		if root then SCALE.plant(char, root, r.joints, dt, weights.stow, r.locoOpts.long or carryClass) end -- [WallScale]

		if DEBUG.enabled then
			local frame]=] }
} })
table.insert(PATCHES, { path = "StarterPlayer.StarterPlayerScripts.ParkourClient", hunks = {
{ [=[
local CFG = PARKOUR.Config
]=], [=[
local CFG = PARKOUR.Config
local SCALE = require(ReplicatedStorage:WaitForChild("WallScale")) -- [WallScale] what can be held on to
local SC = CFG.Scale
]=] },
{ [=[
local state = nil -- nil | "wallrun" | "climb" | "slide" | "vault"]=], [=[
local state = nil -- nil | "wallrun" | "climb" | "scale" | "slide" | "vault"]=] },
{ [=[
local jumped, wantJump = false, 0]=], [=[
local climbTime = CFG.Climb.Time -- [WallScale] a jump on the wall is a shorter run up it
local scaleVy, blockedFor = 0, 0 -- [WallScale] the fall the hands still have to stop; how long a low edge has been in the way
local good, goodAt, still, stillFor, easing = nil, 0, nil, 0, nil -- [WallScale] last free place, and a wedged body's way out
local jumped, wantJump = false, 0]=] },
{ [=[
	if state == "wallrun" or state == "climb" or state == "vault" then holdRotation(false) end]=], [=[
	if state == "wallrun" or state == "climb" or state == "scale" or state == "vault" then holdRotation(false) end]=] },
{ [=[
local function tryWalls()
	local pos = root.Position
]=], [=[
-- [WallScale] on a ladder or in the water the Humanoid moves the body itself
local function elsewhere()
	local now = hum:GetState()
	return now == Enum.HumanoidStateType.Climbing or now == Enum.HumanoidStateType.Swimming
end

local function tryWalls()
	if elsewhere() then return false end
	local pos = root.Position
]=] },
{ [=[
	local dir, speed = unit(flat(root.AssemblyLinearVelocity))
	if not PARKOUR.fastEnough]=], [=[
	if char:GetAttribute("Stance") then return false end -- [WallScale] crouched, sitting or crawling already
	local dir, speed = unit(flat(root.AssemblyLinearVelocity))
	if not PARKOUR.fastEnough]=] },
{ [=[
local function tryVault(fromAir, missed)]=], [=[
-- [WallScale] up onto what WallScale found: first up, then in, so the knees clear the edge
local function pullOver(to, points)
	local look = unit(flat(to - root.Position))
	if look.Magnitude == 0 then look = unit(flat(root.CFrame.LookVector)) end
	local length, from = 0, root.Position
	points = points or { to }
	for _, p in ipairs(points) do length += (p - from).Magnitude from = p end
	leave(false)
	state, t0 = "vault", clock()
	local time = points[2] and math.max(SC.Time, length / 16) or SC.Time
	vault = { from = root.Position, to = to, dir = look, speed = hum.WalkSpeed * 0.6, time = time, points = points[2] and points, length = length, late = true }
	holdRotation(true)
	show("vault", time + 0.08)
	return true
end

local function tryVault(fromAir, missed)]=] },
{ [=[
	-- climb: a wall straight ahead
]=], [=[
	-- climb: a wall straight ahead
	local rough -- [WallScale] a face the single feeler misses: tilted, rough, or beside the middle
]=] },
{ [=[
		if isWall(hit) and wallFree(hit.Instance, hit.Normal) and -hit.Normal:Dot(look) >= CFG.Climb.Facing and move:Dot(-hit.Normal) > 0.4 then
			leave(false)
			state, t0, climbed = "climb", clock(), true
]=], [=[
		if isWall(hit) and wallFree(hit.Instance, hit.Normal) and -hit.Normal:Dot(look) >= CFG.Climb.Facing and move:Dot(-hit.Normal) > 0.4 then
			leave(false)
			state, t0, climbed, climbTime = "climb", clock(), true, CFG.Climb.Time
]=] },
{ [=[
	-- wall run: a wall to one side, and you moving along it
]=], [=[
	-- [WallScale] the run up is spent, or the face is no smooth wall: hands on it
	if not (char and char:GetAttribute("Heavier")) then
		rough = SCALE.hold(ray, pos, look)
		if rough and wallFree(rough.part, rough.normal) and -rough.flat:Dot(look) >= SC.Facing and -rough.flat:Dot(move) > 0.4 then
			local up = vel.Y
			leave(false)
			wall = { normal = rough.flat, part = rough.part, hold = rough }
			holdRotation(true)
			if climbed or up < -20 then
				state, t0, scaleVy = "scale", clock(), math.min(up, 0)
				show("scale")
			else
				state, t0, climbed, climbTime = "climb", clock(), true, CFG.Climb.Time
				show("climb")
			end
			return true
		end
	end
	-- wall run: a wall to one side, and you moving along it
]=] },
{ [=[
	elseif state == "climb" then
		local n, part = wall.normal, wall.part
]=], [=[
	elseif state == "scale" and hum.MoveDirection:Dot(-wall.normal) > 0.3 and not char:GetAttribute("Winded") then -- [WallScale] up the wall in one leap
		state, t0, climbTime = "climb", clock() - CFG.Climb.Time * 0.3, CFG.Climb.Time * 0.3 + SC.Lunge
		show("climb")
	elseif state == "climb" or state == "scale" then
		local n, part = wall.normal, wall.part
]=] },
{ [=[
		slideHeld = true
		if not (root and hum) then return end
]=], [=[
		slideHeld = true
		if not (root and hum) then return end
		if state == "scale" then -- [WallScale] let go
			lastWall, lastWallAt, lastNormal = wall.part, clock(), wall.normal
			leave(false)
			clearShown()
			slideHeld = false
			return
		end
]=] },
{ [=[
	local u = (now - t0) / C.Time
	local hit = ray(root.Position, -wall.normal * (C.Reach + 0.6))
	if tryVault(true) then return end
	if u >= 1 or not isWall(hit) or hum.MoveDirection:Dot(-wall.normal) < 0.2 or not free() then
]=], [=[
	local u = (now - t0) / climbTime
	local hit = ray(root.Position, -wall.normal * (C.Reach + 0.6))
	if tryVault(true) then return end
	local pushing = hum.MoveDirection:Dot(-wall.normal) >= 0.2
	local held = free() and pushing and SCALE.hold(ray, root.Position, -wall.normal, C.Reach + 0.6) -- [WallScale]
	if held then
		local most = math.min(SC.Edge, 1 + C.Speed * (1 - u * u) * 0.3)
		local top = SCALE.over(ray, root.Position, -wall.normal, root.Size.Y / 2 + hum.HipHeight, u < 0.6 and most or SC.Edge)
		if top then pullOver(top.to) return end
		local lid = ray(root.Position, UP * 2.6)
		if u >= 0.8 or lid then -- the run is spent: climb on by hand
			wall.hold, wall.normal, wall.part = held, held.flat, held.part
			state, t0, scaleVy = "scale", now, 0
			show("scale")
			return
		end
		driveVector(UP * (C.Speed * (1 - u * u)) - held.flat * math.clamp((held.gap - C.StandOff) * 12, -6, 6))
		face(-held.flat)
		return
	end
	if u >= 1 or not isWall(hit) or not pushing or not free() then
]=] },
{ [=[
local function stepSlide(dt, now)
]=], [=[
-- [WallScale] hand over hand: toward the wall is up, away from it down, sideways along it; no key, and you hang there
local function stepScale(dt, now)
	local half = root.Size.Y / 2 + hum.HipHeight
	local pos, n = root.Position, wall.normal
	local move = flat(hum.MoveDirection)
	local held = SCALE.hold(ray, pos, -n, SC.Reach + 0.6 + (wall.lean or 0))
	local up, side = move:Dot(-n), move:Dot(n:Cross(UP))
	if math.abs(up) < 0.25 then up = 0 end
	if math.abs(side) < 0.25 then side = 0 end
	if not free() then leave(false) clearShown() return end
	if side ~= 0 then
		local way = n:Cross(UP) * (side > 0 and 1 or -1)
		local inner = SCALE.hold(ray, pos, way, 1.7)
		if inner then
			held = inner -- an inner corner: on to the next wall
		elseif not held then
			held = SCALE.hold(ray, pos - n * 2.2 + way * 0.6, -way, 3.4) -- an outer corner: round it
			if held then held.gap = SC.StandOff end
		end
	end
	if up > 0 then
		local top = SCALE.over(ray, pos, -n, half, SC.Edge)
		if top then pullOver(top.to) return end
		local lip = held and SCALE.around(ray, pos, held, half)
		if lip then
			if #lip == 3 then pullOver(lip[3], lip) else wall.lip = lip end
			if state ~= "scale" then return end
		end
	end
	if wall.lip then -- out from under the lip and up its face
		local to = wall.lip[1]
		local d = to - pos
		if d.Magnitude < 0.4 then table.remove(wall.lip, 1) if not wall.lip[1] then wall.lip = nil end end
		if up <= 0 or now - (wall.lipAt or now) > 1.5 then wall.lip = nil end
		wall.lipAt = wall.lip and (wall.lipAt or now) or nil
		if wall.lip then driveVector(unit(d) * SC.Up * 1.3) return end
	end
	if not held or (grounded() and up <= 0 and now - t0 > 0.15) then
		if not held and tryVault(true) then return end
		lastWall, lastWallAt = nil, 0
		leave(false)
		clearShown()
		return
	end
	local turn = 1 - math.exp(-12 * dt)
	wall.normal, wall.part, wall.hold = unit(n:Lerp(held.flat, turn)), held.part, held
	if char:GetAttribute("Winded") then up, side = -SC.Winded / SC.Down, 0 end
	scaleVy = math.min(0, scaleVy + SC.Catch * dt)
	-- a ledge the feelers pass by can still catch the shoulders: no way up for a moment, and the body leans out round it
	local risen = (pos.Y - (wall.y or pos.Y - 1)) / math.max(dt, 1 / 240)
	wall.y = pos.Y
	wall.lean = math.clamp((wall.lean or 0) + (up > 0 and now - t0 > 0.15 and risen < SC.Up * up * 0.35 and 9 or -3) * dt, 0, SC.LeanMost)
	driveVector(SCALE.step(held, up, side, SC.StandOff + wall.lean) + UP * scaleVy)
	face(-wall.normal)
end

-- [WallScale] a body that is wedged is eased to the nearest place it fits. Nobody stays stuck.
local probe, over
local function fits(p)
	if not probe then
		probe = Instance.new("Part")
		probe.Size = Vector3.new(1.7, 4.4, 1.7)
		probe.Anchored, probe.CanCollide, probe.CanQuery, probe.CanTouch, probe.Transparency = true, false, false, false, 1
		over = OverlapParams.new()
		over.FilterType = Enum.RaycastFilterType.Exclude
		over.RespectCanCollide = true
		over.MaxParts = 1
	end
	over.FilterDescendantsInstances = { char, probe }
	probe.CFrame = CFrame.new(p + UP * 0.2)
	probe.Parent = workspace
	local found = workspace:GetPartsInPart(probe, over)
	probe.Parent = nil
	return #found == 0
end
local function stepWedged(dt, now)
	local E = SC.Ease
	local pos = root.Position
	if easing then
		local u = math.min(1, (now - easing.at) / E.Time)
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = root.CFrame.Rotation + easing.from:Lerp(easing.to, u)
		if u >= 1 then easing = nil end
		return
	end
	if next(holders) or hum.SeatPart or root.Anchored or elsewhere() then stillFor = 0 return end
	local onGround = grounded()
	if onGround and now - goodAt > 0.3 and (not good or (good - pos).Magnitude > 2) and not SCALE.shut(ray, pos) then good, goodAt = pos, now end
	if not still or (pos - still).Magnitude > E.Still then still, stillFor = pos, 0 return end
	if (onGround or state == "scale") and (hum.MoveDirection.Magnitude < 0.5 or state == "scale" and hum.MoveDirection:Dot(-wall.normal) < 0.25) then stillFor = 0 return end
	stillFor += dt
	if stillFor < (onGround and E.Push or E.After) then return end
	stillFor = 0
	if onGround and not SCALE.shut(ray, pos) then return end
	local to = SCALE.free(fits, ray, pos, good)
	if to then
		leave(false)
		clearShown()
		easing = { from = pos, to = to, at = now }
	end
end

local function stepSlide(dt, now)
]=] },
{ [=[
	if vault.peak then
]=], [=[
	if vault.points then -- [WallScale] round a lip: along the corners of the way
		local left, a = vault.length * u2, vault.from
		local p = vault.to
		for _, b in ipairs(vault.points) do
			local d = (b - a).Magnitude
			if left <= d then p = a:Lerp(b, left / math.max(d, 1e-3)) break end
			left -= d
			a = b
		end
		driveVector((p - root.Position) / math.max(dt, 1 / 240))
		face(vault.dir)
		return
	elseif vault.late then -- [WallScale] up first, then in
		y = vault.from.Y + (vault.to.Y - vault.from.Y) * smooth(u2 / 0.7)
	elseif vault.peak then
]=] },
{ [=[
	local target = Vector3.new(
		vault.from.X + (vault.to.X - vault.from.X) * u2,
		y,
		vault.from.Z + (vault.to.Z - vault.from.Z) * u2)
]=], [=[
	local ux = vault.late and smooth((u2 - 0.3) / 0.7) or u2 -- [WallScale]
	local target = Vector3.new(
		vault.from.X + (vault.to.X - vault.from.X) * ux,
		y,
		vault.from.Z + (vault.to.Z - vault.from.Z) * ux)
]=] },
{ [=[
			if tryVault(false) then return end
		end
]=], [=[
			if tryVault(false) then return end
		elseif isGrounded and hum.MoveDirection.Magnitude > 0.5 and flat(vel).Magnitude < SC.Mantle.Slow and not char:GetAttribute("Stance") then
			-- [WallScale] walked into a low edge: step or climb onto it, no sprint needed
			blockedFor += dt
			if blockedFor > SC.Mantle.After and tryVault(false) then blockedFor = 0 return end
		end
		if not isGrounded or flat(vel).Magnitude >= SC.Mantle.Slow then blockedFor = 0 end
]=] },
{ [=[
	elseif state == "climb" then stepClimb(dt, now)
]=], [=[
	elseif state == "climb" then stepClimb(dt, now)
	elseif state == "scale" then stepScale(dt, now) -- [WallScale]
]=] },
{ [=[
	stepFree(dt, now)
	if shown]=], [=[
	stepFree(dt, now)
	stepWedged(dt, now) -- [WallScale]
	if shown]=] }
} })
table.insert(NEW, { path = "ReplicatedStorage.WallScale", source = [=[
--!strict
-- Purpose: finds what a body can hold on to, where its edge is, and a free place for a body that is wedged.
--   One rule for the whole world: every solid face steeper than a walk is climbed, unless it is tagged NoParkour.
-- Dependencies: Parkour (Config.Scale). The caller gives the ray, so the player's own body and creatures are left out.
-- Public: hold(ray, pos, into) -> Hold?, step(...) -> velocity, over(...) -> Over?, around(...) -> {Vector3}?,
--   free(fits, ray, pos, good) -> Vector3?

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local PARKOUR = require(ReplicatedStorage:WaitForChild("Parkour")) :: any
local CFG = PARKOUR.Config.Scale
local NEVER = PARKOUR.Config.Tags.Never
local UP = Vector3.yAxis

export type Ray = (from: Vector3, dir: Vector3) -> any
export type Hold = { normal: Vector3, point: Vector3, part: any, flat: Vector3, gap: number }
export type Over = { to: Vector3, edge: Vector3 }

local M = {}

local function flatUnit(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	local m = f.Magnitude
	return if m > 1e-3 then f / m else nil
end
local function never(hit: any): boolean
	return hit.Instance:IsA("TrussPart") or CollectionService:HasTag(hit.Instance, NEVER) -- a ladder is climbed by Roblox itself
end
M.never = never

-- A hand does not need a flat wall under the middle of the chest: seven feelers, each with its own weight.
local FEEL = { { 0, 0, 3 }, { 0, 1.5, 2 }, { 0, -1.5, 2 }, { 0.7, 0.5, 1 }, { -0.7, 0.5, 1 }, { 0, 2.3, 1 }, { 0, -2.4, 1 } }

-- What lies in front of the body: the mean face, and the nearest point of it. nil: nothing to hold on to
function M.hold(ray: Ray, pos: Vector3, into: Vector3, reach: number?): Hold?
	local look = flatUnit(into)
	if not look then return nil end
	local right = look:Cross(UP)
	local sum, weight, near, part, point = Vector3.zero, 0, math.huge, nil :: any, nil :: any
	for _, f in ipairs(FEEL) do
		local from = pos + right * f[1] + UP * f[2]
		local hit = ray(from, look * (reach or CFG.Reach))
		if hit and math.abs(hit.Normal.Y) <= CFG.Steepest and not never(hit) and hit.Normal:Dot(look) < -0.2 then
			sum += hit.Normal * f[3]
			weight += f[3]
			local gap = (hit.Position - from):Dot(look)
			if gap < near then near, part, point = gap, hit.Instance, hit.Position end
		end
	end
	if weight < CFG.Least or sum.Magnitude < 1e-3 then return nil end
	local normal = sum.Unit
	local flat = flatUnit(normal)
	if not flat then return nil end
	return { normal = normal, point = point, part = part, flat = flat, gap = near }
end

-- The velocity of a body on a wall. up, side: -1 .. 1, side along normal x up
function M.step(h: Hold, up: number, side: number, standOff: number): Vector3
	local rise = UP - h.normal * h.normal.Y
	rise = if rise.Magnitude > 1e-3 then rise.Unit else UP
	local along = h.flat:Cross(UP)
	local speed = if up > 0 then CFG.Up else CFG.Down
	return rise * (up * speed) + along * (side * CFG.Side) - h.flat * math.clamp((h.gap - standOff) * 10, -CFG.Close, CFG.Close)
end

local function room(ray: Ray, floor: Vector3, half: number): boolean
	local low = floor + UP * 0.25
	if ray(low, UP * (half * 2 + 0.2)) then return false end
	-- and it is no slit: shoulders need their place too
	local mid = floor + UP * (half + 0.6)
	return not (ray(mid, Vector3.xAxis * 0.9) and ray(mid, -Vector3.xAxis * 0.9)) and not (ray(mid, Vector3.zAxis * 0.9) and ray(mid, -Vector3.zAxis * 0.9))
end

-- A place to stand on top, felt for at several depths behind the edge, so a round or rough top is found too.
-- half: from the body's centre to its feet; most: how high the top may lie over the centre
function M.over(ray: Ray, pos: Vector3, into: Vector3, half: number, most: number): Over?
	local look = flatUnit(into)
	if not look then return nil end
	local from = pos
	if ray(pos, UP * (most + 0.5)) then
		-- something hangs over the head: reach round it from a little further out
		if ray(pos, look * -CFG.Lean) then return nil end
		from = pos - look * CFG.Lean
		if ray(from, UP * (most + 0.5)) then return nil end
	end
	local high = from + UP * (most + 0.5)
	local past = (pos - from):Dot(look)
	for _, d in ipairs(CFG.Depths) do
		local way = look * (d + past)
		if ray(high, way) then return nil end -- the wall goes on
		local top = ray(high + way, UP * -(most + 0.5 + half * 0.5))
		if top and top.Normal.Y >= CFG.Stand and not never(top) and room(ray, top.Position, half) then
			return { to = top.Position + UP * (half + 0.15), edge = Vector3.new(pos.X, top.Position.Y, pos.Z) + look * 0.8 }
		end
	end
	return nil
end

-- Round a lip that hangs out over the body: the corners of the way, or nil when it is too deep
function M.around(ray: Ray, pos: Vector3, h: Hold, half: number): { Vector3 }?
	local lid = ray(pos, UP * (half + 1))
	if not lid or never(lid) then return nil end
	for _, out in ipairs(CFG.Lips) do
		local way = h.flat * out
		if ray(pos, way) then return nil end
		local a = pos + way
		if not ray(a, UP * (half + 1.5)) then
			local b = a + UP * (half + 1.5)
			local o = M.over(ray, b - UP * 0.5, -h.flat, half, 2.5)
			if o then return { a, Vector3.new(a.X, math.max(o.to.Y, a.Y), a.Z), o.to } end
			if M.hold(ray, b, -h.flat, out + CFG.Reach) then return { a, b } end
			return nil
		end
	end
	return nil
end

local RING = table.create(8) :: { Vector3 }
for i = 1, 8 do RING[i] = Vector3.new(math.cos(i * math.pi / 4), 0, math.sin(i * math.pi / 4)) end

-- Is the body held from every side?
function M.shut(ray: Ray, pos: Vector3): boolean
	for _, d in ipairs(RING) do
		if not ray(pos - UP * 1, d * CFG.Shut) and not ray(pos + UP * 1, d * CFG.Shut) then return false end
	end
	return true
end

-- The nearest place a body fits, in sight of the last place it stood freely or of the body itself: never through a wall.
function M.free(fits: (Vector3) -> boolean, ray: Ray, pos: Vector3, good: Vector3?): Vector3?
	for _, far in ipairs(CFG.Ease.Far) do
		for _, up in ipairs(CFG.Ease.Up) do
			for _, d in ipairs(RING) do
				local p = pos + d * far + UP * up
				if ray(p, UP * -CFG.Ease.Floor) and (not ray(pos, p - pos) or not ray(pos, UP * up) and not ray(pos + UP * up, d * far) or good ~= nil and not ray(good, p - good)) and fits(p) then return p end
				if far == 0 then break end
			end
		end
	end
	return if good and fits(good) and (good - pos).Magnitude <= CFG.Ease.Most then good else nil
end

return M
]=] })
table.insert(NEW, { path = "ReplicatedStorage.ScalePose", source = [=[
--!strict
-- Purpose: how a body looks on a wall, on rock and on a ladder: every hand and foot keeps its own hold in the world until the body has gone on far enough, then it reaches for the next one on the real face.
-- Dependencies: Parkour (Local.state, attribute "Parkour" = "scale"), Locomotion (Stow, stowed, weights.stow: long weapons are on the back from the run up the wall on), WeaponAnims (armTo, legTo, toJoint), Players. Client only.
-- Public: ScalePose.plant(char, root, joints, dt, stow?, class?) for CombatClient, after its own pose; .on(char) -> boolean

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Anims = require(ReplicatedStorage:WaitForChild("WeaponAnims")) :: any
local Parkour = require(ReplicatedStorage:WaitForChild("Parkour")) :: any
local Loco = require(ReplicatedStorage:WaitForChild("Locomotion")) :: any

local CFG = {
	Fade = 0.16, -- seconds from any other pose into this one and back
	Range = 130, -- studs from the camera
	Lead = 0.8, Behind = 0.8, Across = 0.35, -- studs ahead of its place a limb lands, and how far behind it is left before it goes: a long arm and a bent one; the share of both that is taken off on the way sideways
	Reach = 0.19, Slow = 0.3, Off = 0.34, -- seconds of one reach at full pace and at rest; how far it leaves the wall on the way
	Overlap = 0.6, -- on the way down the next pair lets go this far into the reach, or the feet are left up at the chest
	Slip = 0.2, Far = 0.7, -- a limb this far from its hold because it can't reach so far goes next; at rest one this far off is set right at once
	Late = 1.25, -- a limb left this far behind, as when the body turns back, goes at once
	Settle = 0.3, SettleAfter = 0.2, -- at rest a limb this far off its place is set right, once, this long after the last move
	Stagger = 0.5, -- at rest and on the way sideways one pair holds this far over its place and the other under it: nobody hangs with both hands level
	Edge = { Near = 70, Up = { 0.2, 0.25 }, Down = { 0.6, 0.45 }, Side = { 0, 0.3, -0.3, 0.6, -0.6 }, In = 0.14, Good = 0.2, Flat = 0.5, Sole = 0.34, Out = 0.3 }, -- a hand or foot goes to a real edge this near its place: looked for within these studs of the camera, this far up and down (hand, foot); how flat its top is; the ankle stands over and before it
	Out = 1.3, Ankle = 0.75, -- how much the knee of a high foot goes out to the side; the most an ankle bends (radians)
	Sway = 0.26, Close = 0.08, Toe = 8, -- studs the hips swing over the loaded foot, and go in to the wall; degrees the toes point up
	Deep = 3.2, Flat = 1.35, Skin = 0.08, Sole = 0.42, -- how deep a hold may lie; where it is taken to be when nothing is found; the palm and the ankle stand off it
	LadderEvery = 0.15, LadderDeep = 2.3, -- how often somebody in the air is looked at for a ladder, and how near it is
	Back = Vector3.new(0.08, 0.05, 0.74), BackTurn = 148, Top = 1.25, -- where the middle of a weapon lies on the back, its slant in degrees, and how high its grip may stand over the chest's middle
}
-- where the limbs like to be: right, up from the body's middle; arms first
local PLACE: { [string]: { number } } = { RH = { 0.75, 1.85 }, LH = { -0.75, 1.85 }, RF = { 0.62, -2.03 }, LF = { -0.62, -2.03 } }
local PARTNER = { RH = "LF", LF = "RH", LH = "RF", RF = "LH" }
local ORDER = { "RH", "LF", "LH", "RF" }

type Limb = { at: Vector3, from: Vector3, to: Vector3, t: number, n: Vector3, set: boolean, slip: number }
type Body = { w: number, limbs: { [string]: Limb }?, last: Vector3, v: Vector3, rest: number, hands: number, feet: number, n: Vector3, ladder: boolean, near: boolean, look: number, welds: { [any]: CFrame }, backs: { [any]: CFrame }, stow: number, pair: string? }

local ScalePose = {}
local bodies: { [Model]: Body } = {}
local looked: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function ends(joint: any): (CFrame, CFrame)
	if joint:IsA("Motor6D") then return joint.C0, joint.C1 end
	return joint.Attachment0.CFrame, joint.Attachment1.CFrame
end
local function after(base: CFrame, joint: any): CFrame
	local c0, c1 = ends(joint)
	return base * c0 * joint.Transform * c1:Inverse()
end

-- somebody in the air right before a ladder (a TrussPart) climbs it: Roblox moves that body itself
local function ladder(char: Model, root: BasePart): boolean
	local human = char:FindFirstChildOfClass("Humanoid")
	if not human or human.Health <= 0 or human.SeatPart then return false end
	if char == (Players.LocalPlayer and Players.LocalPlayer.Character) then return human:GetState() == Enum.HumanoidStateType.Climbing end
	params.FilterDescendantsInstances = { char }
	for _, y in { 0, -2 } do
		local hit = workspace:Raycast(root.Position + Vector3.new(0, y, 0), root.CFrame.LookVector * CFG.LadderDeep, params)
		if hit and hit.Instance:IsA("TrussPart") then
			return workspace:Raycast(root.Position, Vector3.new(0, -3.3, 0), params) == nil
		end
	end
	return false
end

local function climbing(char: Model): boolean
	if char == (Players.LocalPlayer and Players.LocalPlayer.Character) then return Parkour.Local.state == "scale" end
	return char:GetAttribute("Parkour") == "scale"
end

-- the hold for one limb, `way` studs on from its place
-- the nearest edge over or under a spot on the face
local function edge(at: Vector3, n: Vector3, hand: boolean): Vector3?
	local E = CFG.Edge
	local up, down = E.Up[if hand then 1 else 2], E.Down[if hand then 1 else 2]
	local best, most = nil :: Vector3?, math.huge
	for _, k in { -E.In, E.In } do -- the top of what sticks out here, or of what sticks out below it
		local hit = workspace:Raycast(at + n * k + Vector3.yAxis * up, Vector3.yAxis * -(up + down), params)
		if hit and hit.Normal.Y >= E.Flat then
			local off = math.abs(hit.Position.Y - at.Y)
			if off < most then best, most = hit.Position + n * math.max(0, -k), off end
		end
	end
	return best
end
local function hold(root: BasePart, b: Body, right: Vector3, key: string, way: Vector3): (Vector3, Vector3)
	local p = PLACE[key]
	local from = root.Position + right * p[1] + Vector3.yAxis * p[2] + way
	local hand = key == "RH" or key == "LH"
	local off = if hand then CFG.Skin else CFG.Sole
	if b.near then
		local E = CFG.Edge
		local best, most = nil :: Vector3?, math.huge
		for _, x in E.Side do
			if math.abs(x) * 0.7 >= most then break end
			local face = workspace:Raycast(from + right * x, -b.n * CFG.Deep, params)
			local top = face and edge(face.Position, b.n, hand)
			if top then
				local far = math.abs(top.Y - from.Y) + math.abs(x) * 0.7
				if far < most then best, most = top, far end
				if far < E.Good then break end
			end
		end
		if best then return if hand then best + Vector3.yAxis * CFG.Skin else best + Vector3.yAxis * E.Sole + b.n * E.Out, b.n end
	end
	local hit = workspace:Raycast(from, -b.n * CFG.Deep, params)
	if hit and hit.Normal:Dot(b.n) > 0.2 then return hit.Position + hit.Normal * off, hit.Normal end
	return from - b.n * (CFG.Flat - off), b.n
end

-- a weapon flat on the back, its middle between the shoulders, the grip up at the right one; a shield hangs upright
local function onBack(model: any, isRight: boolean): CFrame
	local grip = model.PrimaryPart or model:FindFirstChild("Grip")
	local box, size = model:GetBoundingBox()
	local middle = if grip then grip.CFrame:PointToObjectSpace(box.Position) else Vector3.zero
	local shield = math.max(size.X, size.Z) > size.Y * 0.6
	local staff = size.Y / 2 - middle.Y > 1.9 -- much haft below the hand: its head goes up, or it drags over the rock
	local turn = if size.X < size.Z then CFrame.Angles(0, math.rad(90), 0) else CFrame.identity
	local slant = if shield then 0 elseif staff then CFG.BackTurn - 180 elseif isRight then CFG.BackTurn else -CFG.BackTurn
	local lie = CFrame.Angles(0, 0, math.rad(slant)) * turn
	local at = CFG.Back + Vector3.new(0, 0, (math.min(size.X, size.Z) - 0.15) / 2 + (if isRight then 0 else 0.16)) - lie:VectorToWorldSpace(middle)
	return CFrame.new(at.X, math.min(at.Y, CFG.Top), at.Z) * lie
end

-- both hands are needed: the weapon hangs on the back. Long ones have their own place there (Locomotion.Stow)
local function carry(char: Model, chest: CFrame, joints: { [string]: any }, b: Body, w: number, class: string?)
	local long = class and Loco.Stow[class]
	for _, name in { "EquippedWeapon", "OffHandWeapon" } do
		local model = char:FindFirstChild(name)
		local weld = model and model:FindFirstChild("GripWeld", true) :: any
		local hand = weld and weld.Part0
		if hand and hand.Parent == char and (hand.Name == "RightHand" or hand.Name == "LeftHand") then
			local q = if hand.Name == "RightHand" then "R" else "L"
			if joints[q .. "S"] and joints[q .. "E"] and joints[q .. "W"] then
				local base = b.welds[weld]
				if not base then base = weld.C0 b.welds[weld] = base end
				local at = after(after(after(chest, joints[q .. "S"]), joints[q .. "E"]), joints[q .. "W"])
				if long and q == "R" then
					weld.C0 = at:Inverse() * Loco.stowed(class, chest, at * base * weld.C1:Inverse(), math.max(w, b.stow)) * weld.C1
				else
					local back = b.backs[weld]
					if not back then back = onBack(model, q == "R") b.backs[weld] = back end
					weld.C0 = base:Lerp(at:Inverse() * chest * back * weld.C1, w)
				end
			end
		end
	end
end

local function forget(char: Model, b: Body)
	for weld, c0 in b.welds do
		if weld.Parent then weld.C0 = c0 end
	end
	bodies[char] = nil
end

function ScalePose.on(char: Model): boolean
	local b = bodies[char]
	return b ~= nil and b.w > 0
end

function ScalePose.plant(char: Model, root: BasePart, joints: { [string]: any }, dt: number, stow: number?, class: string?)
	local b = bodies[char]
	local want = climbing(char)
	local stow = if class and Loco.Stow[class] then stow or 0 else 0
	if not want then
		if not b and stow <= 0 and root.AssemblyLinearVelocity.Magnitude > 30 then return end
		if b and b.ladder then
			b.look -= dt
			if b.look <= 0 then b.look, b.ladder = CFG.LadderEvery, ladder(char, root) end
			want = b.ladder
		elseif not b then
			local now = os.clock()
			if now >= (looked[char] or 0) then
				looked[char] = now + CFG.LadderEvery
				want = ladder(char, root)
			end
		end
	end
	if not b then
		if not want and stow <= 0 then return end
		local lens = workspace.CurrentCamera
		if not lens or (lens.CFrame.Position - root.Position).Magnitude > CFG.Range then return end
		b = { w = 0, limbs = nil, last = root.Position, v = Vector3.zero, rest = 0, hands = 0, feet = 0, n = -root.CFrame.LookVector, ladder = want and not climbing(char), near = false, look = CFG.LadderEvery, welds = {}, backs = {}, stow = 0, pair = nil }
		bodies[char] = b
		char.Destroying:Once(function() bodies[char] = nil end)
	end
	local b = b :: Body
	b.w = math.clamp(b.w + (if want then dt else -dt) / CFG.Fade, 0, 1)
	b.stow = math.max(stow, b.stow - dt / Loco.StowSeconds)
	if b.w <= 0 and not want then
		if b.stow <= 0 or not joints.R or not joints.W then
			forget(char, b)
		else -- the run up the wall: the legs and arms are Locomotion's, only a long weapon is on its way to the back
			b.limbs, b.last, b.n = nil, root.Position, -root.CFrame.LookVector
			carry(char, after(after(root.CFrame, joints.R), joints.W), joints, b, 0, class)
		end
		return
	end
	dt = math.max(dt, 1 / 1000)
	params.FilterDescendantsInstances = { char }

	-- which way the body goes
	local v = (root.Position - b.last) / dt
	b.last = root.Position
	if v.Magnitude > 60 then v = Vector3.zero b.limbs = nil end
	b.v = b.v:Lerp(v, 1 - math.exp(-14 * dt))
	b.n = -root.CFrame.LookVector
	local right = root.CFrame.RightVector
	local pace = b.v.Magnitude
	b.rest = if pace > 0.6 then 0 else b.rest + dt
	local way = if pace > 0.6 then b.v.Unit else Vector3.zero

	local eye = workspace.CurrentCamera
	b.near = not b.ladder and eye ~= nil and (eye.CFrame.Position - root.Position).Magnitude < CFG.Edge.Near
	local limbs = b.limbs
	if not limbs then
		limbs = {}
		for key in PLACE do
			local at, n = hold(root, b, right, key, Vector3.yAxis * (if key == "RH" or key == "LF" then CFG.Stagger else -CFG.Stagger))
			limbs[key] = { at = at, from = at, to = at, t = 1, n = n, set = false, slip = 0 }
		end
		b.limbs = limbs
	end
	local limbs = limbs :: { [string]: Limb }

	-- A hand and the foot across from it go together; the other two hold the weight meanwhile.
	if want then
		local busy = false
		for _, key in ORDER do busy = busy or limbs[key].t < (if b.v.Y < -3 then CFG.Overlap else 1) end
		local function gapOf(key: string): Vector3
			local p = PLACE[key]
			local gap = root.Position + right * p[1] + Vector3.yAxis * p[2] - limbs[key].at
			return gap - b.n * gap:Dot(b.n)
		end
		local speed = math.clamp(pace / 6, 0, 1)
		local lead = if b.hands >= 0 then 1 else -1 -- the pair that is higher stays the higher one
		local function stagger(key: string): Vector3
			return Vector3.yAxis * (CFG.Stagger * lead * (if key == "RH" or key == "LF" then 1 else -1) * (if pace > 0.6 then 1 - math.abs(way.Y) else 1))
		end
		local part = 1 - CFG.Across * (1 - math.abs(way.Y))
		local flight = pace * (CFG.Slow + (CFG.Reach - CFG.Slow) * speed) -- what the body goes on during one reach
		local most, go = if busy then CFG.Late else 0, nil :: string?
		for _, key in ORDER do
			if limbs[key].t < 1 then continue end
			local gap = gapOf(key)
			local behind = -1
			if pace > 0.6 then
				local along = gap:Dot(way)
				behind = along + math.max(0, (gap - way * along).Magnitude - 0.6) - CFG.Behind * part
				-- the pairs take turns evenly: the one goes when the other has carried the body half of its way, or both would reach one right after the other
				local other = limbs[if key == "RH" or key == "LF" then "LH" else "RH"]
				if behind > 0 and behind < CFG.Late - CFG.Behind and other.t >= 1 and gapOf(if other == limbs.LH then "LH" else "RH"):Dot(way) < -flight / 2 - 0.1 then behind = -1 end
				if along > 0 and limbs[key].slip > CFG.Slip then behind = math.max(behind, limbs[key].slip) end
			elseif not limbs[key].set then
				local off = (gap + stagger(key)).Magnitude
				behind = if b.rest > CFG.SettleAfter or off > CFG.Far then off - CFG.Settle else -1 -- out of reach, as when the body stops in the middle of it: at once
			end
			if behind > most then most, go = behind, key end
		end
		if go then
			for _, key in { go, PARTNER[go] } do
				local l = limbs[key]
				if l.t < 1 then continue end
				local far = stagger(key)
				if pace > 0.6 then far += way * (CFG.Lead * part * (0.35 + 0.65 * speed) + flight) end
				l.from, l.t, l.set = l.at, 0, pace <= 0.6
				l.to, l.n = hold(root, b, right, key, far)
			end
		end
	end
	local seconds = CFG.Slow + (CFG.Reach - CFG.Slow) * math.clamp(pace / 6, 0, 1)
	for _, l in limbs do
		if l.t < 1 then
			l.t = math.min(1, l.t + dt / seconds)
			l.at = l.from:Lerp(l.to, smooth(l.t)) + b.n * (CFG.Off * math.sin(math.pi * l.t))
		end
	end

	-- the trunk follows the hands: the shoulder of the higher hand goes up and in, the hips swing over the standing foot
	local function height(key: string): number return limbs[key].at.Y - root.Position.Y end
	local soft = 1 - math.exp(-9 * dt)
	b.hands += (math.clamp((height("RH") - height("LH")) / 1.6, -1, 1) - b.hands) * soft
	b.feet += (math.clamp((height("RF") - height("LF")) / 1.2, -1, 1) - b.feet) * soft
	local hands, feet = b.hands, b.feet
	local up = math.clamp(b.v.Y / 6, -1, 1)
	local side = math.clamp(b.v:Dot(right) / 5, -1, 1)
	local breath = math.sin(os.clock() * 2.1) * math.clamp(b.rest * 2, 0, 1)
	local w = smooth(b.w)
	local pose: { [string]: { number } } = {
		R = { -5 + 1.2 * breath, -5 * feet - 6 * side, 5 * feet - 5 * side },
		W = { 3 - 1.5 * breath, 12 * hands - 4 * side, 15 * hands - 3 * side },
		N = { if up < -0.2 then -26 else 14 + 12 * math.max(up, 0), -28 * side - 5 * hands, 0 },
		RS = { 25, 0, 20 }, RE = { 95, 0, 0 }, RW = { 24, 0, 0 }, LS = { 25, 0, -20 }, LE = { 95, 0, 0 }, LW = { 24, 0, 0 },
		RH = { 60, 0, 16 }, RK = { -70, 0, 0 }, RA = { 14, 0, 0 }, LH = { 60, 0, -16 }, LK = { -70, 0, 0 }, LA = { 14, 0, 0 },
	}
	for key, angles in pose do
		local joint = joints[key]
		if joint then joint.Transform = joint.Transform:Lerp(Anims.toJoint(joint, angles), w) end
	end
	if not joints.R or not joints.W then return end
	-- the hips swing over the foot that carries, the lower one, and go in to the wall
	joints.R.Transform = Anims.offset(joints.R, Vector3.new(-CFG.Sway * feet * w, 0, -CFG.Close * w)) * joints.R.Transform
	local hips = after(root.CFrame, joints.R)
	local chest = after(hips, joints.W)
	for _, isRight in { true, false } do
		local q = if isRight then "R" else "L"
		local a, e, tip = joints[q .. "S"], joints[q .. "E"], joints[q .. "W"]
		if a and e and tip then
			local own = (after(after(chest, a), e) * (ends(tip)) * CFrame.new(0, -0.25, 0)).Position
			local x, y = Anims.armTo(char, isRight, own:Lerp(limbs[q .. "H"].at, w), chest)
			if x then
				a.Transform, e.Transform = a.Transform:Lerp(x, math.min(1, w * 4)), e.Transform:Lerp(y, math.min(1, w * 4))
				limbs[q .. "H"].slip = if w < 1 then 0 else ((after(after(chest, a), e) * (ends(tip)) * CFrame.new(0, -0.25, 0)).Position - limbs[q .. "H"].at).Magnitude
			end
		end
		a, e, tip = joints[q .. "H"], joints[q .. "K"], joints[q .. "A"]
		if a and e and tip then
			local own = (after(after(hips, a), e) * (ends(tip))).Position
			local x, y = Anims.legTo(char, isRight, own:Lerp(limbs[q .. "F"].at, w), hips, 0.6 + CFG.Out * math.clamp((height(q .. "F") + 2) / 0.9, 0, 1))
			if x then
				a.Transform, e.Transform = a.Transform:Lerp(x, math.min(1, w * 4)), e.Transform:Lerp(y, math.min(1, w * 4))
				-- the sole lies level on its hold, the toes to the wall, as far as an ankle bends
				local c0, c1 = ends(tip)
				local shin = after(after(hips, a), e) * c0
				limbs[q .. "F"].slip = if w < 1 then 0 else (shin.Position - limbs[q .. "F"].at).Magnitude
				local flat = root.CFrame.Rotation * CFrame.Angles(math.rad(CFG.Toe), if isRight then -0.2 else 0.2, 0) * c1
				local bend = shin.Rotation:Inverse() * flat.Rotation
				local axis, angle = bend:ToAxisAngle()
				tip.Transform = tip.Transform:Lerp(CFrame.fromAxisAngle(axis, math.clamp(angle, -CFG.Ankle, CFG.Ankle)), w)
			end
		end
	end

	carry(char, chest, joints, b, w, class)
end

return ScalePose
]=] })
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local BACKUP = "ClimbingInstallBackup"
local function log(line) table.insert(report, line) print("[Climbing] " .. line) end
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
		local o = 0 -- a place with two forms (another installer writes the second): the one that stands here counts
		if h[3] and times(src, h[1]) == 0 and times(src, h[2]) == 0 then o = 2 end
		local from, to = h[o + (back and 2 or 1)], h[o + (back and 1 or 2)]
		local n, at = times(src, from)
		if #to > #from and string.find(to, from, 1, true) and times(src, to) == 1 then -- (the new lines stand around the old ones)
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
	if not find(string.match(n.path, "^(.*)%.[^%.]+$")) then
		wrong += 1
		log("MISSING place for " .. n.path)
	end
end
log(("%s: %d places to change in %d scripts, %d already done, %d don't fit, %d modules of its own"):format(MODE, todo, #planned, there, wrong, #NEW))
-- What is closed on purpose is not climbed: these parts get the tag NoParkour. MARK remembers which ones this installer tagged.
local CollectionService = game:GetService("CollectionService")
local NEVER, MARK = "NoParkour", "ClimbingInstallTag"
local function closed(d)
	local n = d.Name
	return string.find(n, "^CityShellBarrier") or string.find(n, "^StopWall") or n == "StopGate" or n == "StopButtress" or n == "Shut" and d.Parent and d.Parent.Name == "SmallGates"
end
local shut, tagged, byName = {}, 0, {}
for _, d in ipairs(workspace:GetDescendants()) do
	if d:IsA("BasePart") and closed(d) then
		table.insert(shut, d)
		byName[d.Name] = (byName[d.Name] or 0) + 1
		if CollectionService:HasTag(d, NEVER) then tagged += 1 end
	end
end
local names = {}
for n, c in pairs(byName) do table.insert(names, n .. " " .. c) end
table.sort(names)
log(("closed on purpose: %d parts (%s), %d already tagged %s"):format(#shut, table.concat(names, ", "), tagged, NEVER))
if MODE == "check" or wrong > 0 then
	log(wrong > 0 and "STOPPED, nothing was changed" or "everything fits, nothing was changed")
	return table.concat(report, "\n")
end

for _, d in ipairs(shut) do
	if back then
		if d:GetAttribute(MARK) then CollectionService:RemoveTag(d, NEVER) d:SetAttribute(MARK, nil) end
	elseif not CollectionService:HasTag(d, NEVER) then
		CollectionService:AddTag(d, NEVER)
		d:SetAttribute(MARK, true)
	end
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
--AFTER--
log(back and "taken out again" or "installed and read back; play it before you save")
return table.concat(report, "\n")
