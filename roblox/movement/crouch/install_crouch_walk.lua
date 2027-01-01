-- Elysium: installer of the crouch walk's legs (Locomotion, opts.low). Goes in after install_climbing.lua.
-- Built by roblox/movement/rigging/build.py --set movement/crouch: do not edit. Runs in Edit mode, uploads nothing, can be run again.
--   MODE "check"    changes nothing: says for every place whether it fits, is already there, or doesn't fit
--   MODE "install"  only if every place fits; keeps a copy of each script first (ServerStorage.CrouchInstallBackup)
--   MODE "undo"     takes exactly these changes out again and leaves what others changed since
local MODE = "check"

local PATCHES, NEW, report = {}, {}, {}
table.insert(PATCHES, { path = "ReplicatedStorage.AnimConfig", hunks = {
{ [=[
	ArmBack = 22,]=], [=[
	Crouch = { stride = 0.9, side = 0.85, lift = 0.16, toe = 0.6, bob = 0.3, roll = 0.3, sway = 0.5, open = 72, wide = 0.12, round = 0.3, TurnRate = 14, Knee = 0.5, Ankle = 45 }, -- walking with the hips at knee height: multipliers on the gait; lift, wide (feet apart) and round (how far a foot swings out past the knee) in studs, open in degrees
	ArmBack = 22,]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.Locomotion", hunks = {
{ [=[
		frame = { x = 0, y = 0, z = 0, yaw = 0, point = 0, face = 0, scale = 1, rx = 1, rz = 0, bx = 0, bz = 1, vx = 0, vz = 0, speed = 0, grounded = true, dashing = false, aim = 0, own = 1 },
		gait = { phase = 0, duty = 0.5, swing = 0.2, alongX = 0, alongZ = -1, contact = 1, front = 0.5,
]=], [=[
		frame = { x = 0, y = 0, z = 0, yaw = 0, point = 0, face = 0, scale = 1, rx = 1, rz = 0, bx = 0, bz = 1, vx = 0, vz = 0, speed = 0, grounded = true, dashing = false, aim = 0, own = 1 },
		kneeOut = {}, -- how far each leg is turned out of the hip in a crouch (radians)
		gait = { phase = 0, duty = 0.5, swing = 0.2, alongX = 0, alongZ = -1, contact = 1, front = 0.5,
]=] },
{ [=[
-- turn: degrees the foot points away from the hips; weight: 0..1, how far it stands on the ground.
local function plant(pose, side, x, z, up, toe, pel, px, py, pz, w, turn, weight)
	local sg = side == "R" and 1 or -1
]=], [=[
-- turn: degrees the foot points away from the hips; weight: 0..1, how far it stands on the ground.
local function plant(pose, side, x, z, up, toe, pel, px, py, pz, w, turn, weight, low, out, dt)
	local sg = side == "R" and 1 or -1
]=] },
{ [=[
	local dx, dy, dz = x - px - hip.X, -STAND + up - py - hip.Y, z - pz - hip.Z
	dy = math.min(dy, -0.62) -- in a deep crouch the foot has less room to swing under the hip
	local flat = math.sqrt(dx * dx + dz * dz)
	local most = math.sqrt(math.max(0.01, REACH * REACH - dy * dy))
]=], [=[
	local dx, dy, dz = x - px - hip.X, -STAND + up - py - hip.Y, z - pz - hip.Z
	local flat = math.sqrt(dx * dx + dz * dz)
	-- in a deep crouch the foot has less room to swing under the hip; out beside it there is more
	dy = math.min(dy, -lerp(0.62, math.sqrt(math.max(0.02, 0.38 - flat * flat)), low or 0))
	local most = math.sqrt(math.max(0.01, REACH * REACH - dy * dy))
]=] },
{ [=[
	local l = pel:VectorToObjectSpace(Vector3.new(dx + hip.X, dy + hip.Y, dz + hip.Z))
	local hx, hz, k, ax, az = KIN.legIK(sg, l.X, l.Y + LEG.HipY, l.Z, pel, toe)
	-- A bent leg that is carried out to the side turns its shin, and the foot with it: stepping sideways a standing
]=], [=[
	local l = pel:VectorToObjectSpace(Vector3.new(dx + hip.X, dy + hip.Y, dz + hip.Z))
	-- a folded leg hardly goes sideways: the whole leg turns out of the hip, as much as it takes and no more, and the knee points the way the foot is
	local hy, leg = 0, pel
	if low and low > 0 then
		local X, Z = (l.X - LEG.HipX * sg) * sg, -l.Z -- outward, ahead of the hip joint
		local fold = math.clamp((X * X + l.Y * l.Y + Z * Z - LEG.Thigh ^ 2 - LEG.Shin ^ 2) / (2 * LEG.Thigh * LEG.Shin), -1, 1)
		local lim, rho = math.max(LEG.Thigh + LEG.Shin * fold, 0.35) * LC.Crouch.Knee, math.sqrt(X * X + Z * Z)
		if math.abs(X) > lim then
			local at, to = math.atan2(Z, X), math.acos(math.sign(X) * lim / rho)
			local a, b = wrapRad(to - at), wrapRad(-to - at)
			hy = -sg * low * math.clamp(if math.abs(a) < math.abs(b) then a else b, -0.7, 1.15)
		end
	end
	if out then -- (a knee swings round, it never snaps from in to out)
		hy = approach(out[side] or 0, hy, LC.Crouch.TurnRate, dt)
		out[side] = hy
		if math.abs(hy) < 1e-3 then hy = 0 end
	end
	if hy ~= 0 then
		leg = pel * CFrame.Angles(0, hy, 0)
		local t = CFrame.Angles(0, -hy, 0) * Vector3.new(l.X - LEG.HipX * sg, l.Y, l.Z)
		l = Vector3.new(t.X + LEG.HipX * sg, t.Y, t.Z)
	end
	local hx, hz, k, ax, az = KIN.legIK(sg, l.X, l.Y + LEG.HipY, l.Z, leg, toe)
	-- A bent leg that is carried out to the side turns its shin, and the foot with it: stepping sideways a standing
]=] },
{ [=[
	do
		local shin = pel * CFrame.Angles(math.rad(hx), 0, math.rad(hz)) * CFrame.Angles(math.rad(k), 0, 0)
		local pl = pel.LookVector
]=], [=[
	do
		local shin = leg * CFrame.Angles(math.rad(hx), 0, math.rad(hz)) * CFrame.Angles(math.rad(k), 0, 0)
		local pl = pel.LookVector
]=] },
{ [=[
		local a = shin:Inverse() * CFrame.Angles(0, math.atan2(-pl.X, -pl.Z) + math.rad(turn), 0) * CFrame.Angles(-math.rad(toe), 0, 0)
		local back, rightV, upV = -a.LookVector, a.RightVector, a.UpVector -- Rx * Ry * Rz read back
		if math.abs(back.X) < 0.98 then
			local sx, sy, sz = math.deg(math.atan2(-back.Y, back.Z)), math.deg(math.asin(back.X)), math.deg(math.atan2(-upV.X, rightV.X))
]=], [=[
		local a = shin:Inverse() * CFrame.Angles(0, math.atan2(-pl.X, -pl.Z) + math.rad(turn), 0) * CFrame.Angles(-math.rad(toe), 0, 0)
		if low and low > 0.5 then -- a folded shin lies almost flat: what is too much twist is taken from the foot's turn as a whole, its sole stays level
			local rest = CFrame.Angles(math.rad(ax), 0, math.rad(az))
			local far = math.acos(math.clamp((rest.LookVector:Dot(a.LookVector) + rest.RightVector:Dot(a.RightVector) + rest.UpVector:Dot(a.UpVector) - 1) / 2, -1, 1))
			if far > math.rad(LC.Crouch.Ankle) then a = rest:Lerp(a, math.rad(LC.Crouch.Ankle) / far) end
		end
		local back, rightV, upV = -a.LookVector, a.RightVector, a.UpVector -- Rx * Ry * Rz read back
		if low and low > 0.5 then
			ax, ay, az = math.deg(math.atan2(-back.Y, back.Z)), math.deg(math.asin(math.clamp(back.X, -1, 1))), math.deg(math.atan2(-upV.X, rightV.X))
		elseif math.abs(back.X) < 0.98 then
			local sx, sy, sz = math.deg(math.atan2(-back.Y, back.Z)), math.deg(math.asin(back.X)), math.deg(math.atan2(-upV.X, rightV.X))
]=] },
{ [=[
		end
	end
	local v = 1 - w
	for i = 1, 3 do
]=], [=[
		end
	end
	local hipY = 0
	if hy ~= 0 then -- turn, then swing, read back as the joint's own Rx * Ry * Rz
		local a = CFrame.Angles(0, hy, 0) * CFrame.Angles(math.rad(hx), 0, math.rad(hz))
		local bk, rt, up_ = -a.LookVector, a.RightVector, a.UpVector
		hx, hipY, hz = math.deg(math.atan2(-bk.Y, bk.Z)), math.deg(math.asin(math.clamp(bk.X, -1, 1))), math.deg(math.atan2(-up_.X, rt.X))
	end
	local v = 1 - w
	for i = 1, 3 do
]=] },
{ [=[
		p[1] = p[1] * v + (i == 1 and hx or i == 2 and k or ax) * w
		p[2] = p[2] * v + (i == 3 and ay or 0) * w
		p[3] = p[3] * v + (i == 1 and hz or i == 3 and az or 0) * w
	end
end

]=], [=[
		p[1] = p[1] * v + (i == 1 and hx or i == 2 and k or ax) * w
		p[2] = p[2] * v + (i == 3 and ay or i == 1 and hipY or 0) * w
		p[3] = p[3] * v + (i == 1 and hz or i == 3 and az or 0) * w
	end
end

-- leans a joint forward or back after the turn it already has
local function pitch(pose, key, deg)
	local v = pose[key]
	if not v or math.abs(deg) < 0.05 then return end
	local a = CFrame.Angles(math.rad(v[1]), math.rad(v[2]), math.rad(v[3])) * CFrame.Angles(math.rad(deg), 0, 0)
	local bk, rt, up = -a.LookVector, a.RightVector, a.UpVector
	v[1], v[2], v[3] = math.deg(math.atan2(-bk.Y, bk.Z)), math.deg(math.asin(math.clamp(bk.X, -1, 1))), math.deg(math.atan2(-up.X, rt.X))
end

]=] },
{ [=[
		g.lift += 0.62 * wade.lift * math.clamp(st.speed / 4, 0, 1)
	end
	local len = g.stride / cadMul * short
	local contact = math.min(len * g.duty, LC.MaxContact * lerp(1, 0.62, sa * sa))
]=], [=[
		g.lift += 0.62 * wade.lift * math.clamp(st.speed / 4, 0, 1)
	end
	-- crouched (opts.low 0..1): the hips stay down, so the steps are low and level and the feet go round the knees, not under them
	local low, CR = full_.low or 0, LC.Crouch
	if low > 0 then
		short *= lerp(1, lerp(CR.stride, CR.side, sa * sa), low)
		g.lift, g.toe, g.strike = lerp(g.lift, CR.lift, low), g.toe * lerp(1, CR.toe, low), g.strike * (1 - low)
		g.sink, g.bob, g.roll, g.sway = g.sink * (1 - low), g.bob * lerp(1, CR.bob, low), g.roll * lerp(1, CR.roll, low), g.sway * lerp(1, CR.sway, low)
	end
	local len = g.stride / cadMul * short
	local contact = math.min(len * g.duty, LC.MaxContact * lerp(1, 0.62, sa * sa))
]=] },
{ [=[
	-- the hips open toward the way you travel, the chest stays on target
	local open = SF.open * s * (1 - 0.25 * fa) * w * (f > -0.25 and -1 or 1)
	st.open = approach(st.open or 0, open, 12, dt)
]=], [=[
	-- the hips open toward the way you travel, the chest stays on target
	local open = lerp(SF.open, CR.open, low) * s * (1 - 0.25 * fa) * w * (f > -0.25 and -1 or 1)
	if low > 0 then open -= ((full_.baseYaw or 0) + (full_.baseR and full_.baseR[2] or 0)) * low * w end -- (a guard that stands side-on brings its hips round for the crouch walk; the chest stays)
	st.open = approach(st.open or 0, open, 12, dt)
]=] },
{ [=[
	end

	sink += dip + 0.55 * lh
	if full_.skirt then sink *= L.Skirt.Sink end -- legs that may not bend cannot let the hips down
]=], [=[
	end

	local neckR, neckW = pose.R, pose.W -- what the neck answers to
	if low > 0 and full_.baseR then
		-- hips turned to the side must not carry the stance's forward lean with them, or the body tips over its shoulder: the waist leans instead
		local give = -full_.baseR[1] * (1 - math.max(0, math.cos(math.rad(st.open)))) * low * (1 - full)
		local cr, cw = neckR or { 0, 0, 0 }, neckW or { 0, 0, 0 }
		neckR, neckW = { cr[1], cr[2], cr[3] }, { cw[1], cw[2], cw[3] } -- (the chest keeps its lean, so the head has nothing to answer)
		pitch(pose, "R", give)
		pitch(pose, "W", -give)
	end
	sink += dip + 0.55 * lh
	if full_.skirt then sink *= L.Skirt.Sink end -- legs that may not bend cannot let the hips down
]=] },
{ [=[
			if deck then half += deck.wide * 0.7 * sg end
			wish.x, wish.z, wish.up, wish.toe, wish.u, wish.ahead = half * cy + alongX * ahead, -half * sy + alongZ * ahead, up, toe, u, ahead
]=], [=[
			if deck then half += deck.wide * 0.7 * sg end
			if low > 0 then half += low * (CR.wide + CR.round * math.sin(math.pi * math.clamp((u - duty) / (1 - duty), 0, 1))) * sg end
			wish.x, wish.z, wish.up, wish.toe, wish.u, wish.ahead = half * cy + alongX * ahead, -half * sy + alongZ * ahead, up, toe, u, ahead
]=] },
{ [=[
			local away = math.clamp(wrapDeg(math.deg(turn) - r[2] * up_ - base), -LC.Feet.Turn, LC.Feet.Turn)
			plant(pose, side, x, z, rise, tilt, pel, swayX, py, swayZ, own, spots and 0 or away, spots and 1 or ft.load)
			if deck then pose[side .. "A"][3] += math.deg(math.atan(deck.sideR)) * own * (1 - math.clamp(ft.up * 2, 0, 1)) end -- the sole lies on the slanting plank
]=], [=[
			local away = math.clamp(wrapDeg(math.deg(turn) - r[2] * up_ - base), -LC.Feet.Turn, LC.Feet.Turn)
			plant(pose, side, x, z, rise, tilt, pel, swayX, py, swayZ, own, spots and 0 or away, spots and 1 or ft.load, low, st.kneeOut, dt)
			if deck then pose[side .. "A"][3] += math.deg(math.atan(deck.sideR)) * own * (1 - math.clamp(ft.up * 2, 0, 1)) end -- the sole lies on the slanting plank
]=] },
{ [=[
	-- head stabilisation: the neck takes back a share of what the body below it does
	local r, wst = pose.R, pose.W
	-- angles are wrapped first: a whole turn (roll, flip) ends at 360, which is no lean at all,
]=], [=[
	-- head stabilisation: the neck takes back a share of what the body below it does
	local r, wst = neckR or pose.R, neckW or pose.W
	-- angles are wrapped first: a whole turn (roll, flip) ends at 360, which is no lean at all,
]=] }
} })
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local BACKUP = "CrouchInstallBackup"
local function log(line) table.insert(report, line) print("[Crouch] " .. line) end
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
--COUNT--
if MODE == "check" or wrong > 0 then
	log(wrong > 0 and "STOPPED, nothing was changed" or "everything fits, nothing was changed")
	return table.concat(report, "\n")
end

--BEFORE--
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
