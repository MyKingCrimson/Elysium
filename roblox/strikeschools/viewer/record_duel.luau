-- Plays a recorded duel (animlab's scene "duel", poses of the game's own animations) through the real StrikeFX, seen from the
-- player's own camera, and prints every frame for stage.js, in record.luau's format.
local M, StrikeFX, OPT, WAY, recorder, LAYERS = ...
local vec, CFrame, new = M.vec, M.CFrame, M.new
local ws, me = M.env.workspace, M.service("Players").LocalPlayer
local now = 100
local remote = new("RemoteEvent")
remote.Name = "CombatRemote"
remote.OnClientEvent = M.signal()
remote.Parent = M.service("ReplicatedStorage")

local ORDER = { "LowerTorso", "UpperTorso", "Head", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperLeg", "RightLowerLeg", "RightFoot", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" }
local SIZE = { vec(2, 0.4, 1), vec(2, 1.6, 1), vec(1.2, 1.2, 1.2), vec(1, 1.17, 1), vec(1, 1.05, 1), vec(1, 0.3, 1), vec(1, 1.17, 1), vec(1, 1.05, 1), vec(1, 0.3, 1), vec(1, 1.22, 1), vec(1, 1.19, 1), vec(1, 0.3, 1), vec(1, 1.22, 1), vec(1, 1.19, 1), vec(1, 0.3, 1) }
local function pose(F, k)
	local j = (k - 1) * 7
	local w, x, y, z = F[j + 4], F[j + 5], F[j + 6], F[j + 7]
	return CFrame.fromMatrix(vec(F[j + 1], F[j + 2], F[j + 3]), vec(1 - 2 * (y * y + z * z), 2 * (x * y + z * w), 2 * (x * z - y * w)), vec(2 * (x * y - z * w), 1 - 2 * (x * x + z * z), 2 * (y * z + x * w)))
end
local function body(name)
	local m = new("Model")
	m.Name = name
	new("Humanoid").Parent = m
	local root = new("Part")
	root.Name, root.Size = "HumanoidRootPart", vec(2, 2, 1)
	root.Parent = m
	for i, part in ORDER do
		local p = new("Part")
		p.Name, p.Size = part, SIZE[i]
		p.Color = M.env.Color3.fromHex(if part:find("Torso") then "#7E3F33" elseif part:find("Upper") then (if part:find("Arm") then "#7E3F33" else "#3E2C1F") elseif part:find("Leg") or part:find("Foot") then "#3E2C1F" else "#D6A27C")
		p.Parent = m
	end
	m.Parent = ws
	return m
end
local function place(m, F, look)
	local at = vec(F[1], 3 + math.max(0, F[2] - 2.4), F[3])
	m.HumanoidRootPart.CFrame = CFrame.lookAt(at, at + look)
	for i, part in ORDER do m[part].CFrame = pose(F, i) end
end
local drag
local index = getmetatable(new("Part")).__index
getmetatable(new("Part")).__index = function(self, k)
	local v = index(self, k)
	if v == nil and self.d.ClassName == "Model" then return self:FindFirstChild(k) end
	return v
end
local hero, foe = body("Hero"), body("Foe")
local blade = new("Part")
blade.Name = "Blade"
blade.Size, blade.Color = vec(0.34, OPT.tip + 0.9, 0.14), M.env.Color3.fromHex("#8E9499")
local sword = new("Model")
sword.Name = "HeldWeapon"
sword.Parent = hero
blade.Parent = sword
for _, who in { hero, foe } do
	local face = new("Decal")
	face.Name, face.Face, face.Texture = "Face", M.env.Enum.NormalId.Front, "face"
	face.Parent = who.Head
end
for i, p in PIECES or {} do -- duel.py --houses: what really stands round the green
	local part = new("Part")
	part.Name, part.Size, part.Color, part.Anchored, part.Transparency = "Piece", vec(p.s[1], p.s[2], p.s[3]), M.env.Color3.new(p.k[1], p.k[2], p.k[3]), true, 0
	part.CFrame = CFrame.new(vec(p.c[1], p.c[2], p.c[3]))
	part.d.piece, part.d.full, part.d.tris = i - 1, part.Size.X, p.t
	part.Parent = ws
	table.insert(M.near, part)
end
-- hair and belt as stage.js draws them, so that a copy of a whole person has them
local EXTRA = { { "Head", vec(1.3, 0.55, 1.3), vec(0, 0.45, 0.05), "#1f1a1c" }, { "Head", vec(1.3, 0.9, 0.4), vec(0, 0.1, 0.48), "#1f1a1c" }, { "LowerTorso", vec(2.06, 0.2, 1.06), vec(0, 0.12, 0), "#2a211b" }, { "UpperTorso", vec(0.35, 1.5, 1.03), vec(0.35, 0, 0), "#3a2c22" } }
local worn = {}
for _, e in EXTRA do
	local p = new("Part")
	p.Name, p.Size, p.Color, p.Parent = "Worn", e[2], M.env.Color3.fromHex(e[4]), foe
	table.insert(worn, { part = p, on = e[1], at = CFrame.new(e[3]) })
end
local trail = new("Trail")
trail.Name = "SwingTrail"
trail.Color = M.env.ColorSequence.new(M.env.Color3.new(1, 1, 1))
local at = { TrailBase = vec(), TrailTip = vec() }
for name, slot in { TrailBase = "Attachment0", TrailTip = "Attachment1" } do
	local a = new("Attachment")
	a.Name = name
	a.d.follow = function() return at[name] end
	a.Parent = blade
	trail[slot] = a
end
trail.Parent = blade
-- the other one's weapon is only a line here: what a defence draws between two weapons asks for its ends
local theirs = {}
do
	local part = new("Part")
	part.Name, part.Size, part.Transparency, part.Parent = "Edge", vec(0.1, 0.1, 0.1), 1, foe
	for _, name in { "TrailBase", "TrailTip" } do
		local a = new("Attachment")
		a.Name = name
		a.d.follow = function() return theirs[name] or vec() end
		a.Parent = part
	end
end
me.Character = if OPT.mine == "foe" then foe else hero
me:SetAttribute("Quality", OPT.quality)
ws:SetAttribute("StrikeLook", OPT.look)
if OPT.kind ~= "" then ws:SetAttribute("StrikeNature", OPT.kind) end
if OPT.reduced then me:SetAttribute(OPT.reduced, true) end
M.service("Lighting").ClockTime = OPT.clock
local function camera(c)
	local q = OPT.foe[1]
	local eyes = { foe2 = { vec(c[1] - 4.5, 6.4, c[3] - 14), vec(c[1] - 1.5, 3.6, c[3]) }, foe = { vec(c[1] + 2.2, 6.4, c[3] - 15), vec(c[1], 3.6, c[3]) }, side = { vec(c[1] + 13, 5.5, c[3] + 1), vec(c[1], 3.6, c[3] - 3) }, wide = { vec(q[1] + 11, 6.4, q[3] + 7), vec(q[1], 3.3, q[3]) } } -- the second looks of stage.js
	local eye = eyes[OPT.cam]
	if eye then
		ws.CurrentCamera.CFrame = CFrame.lookAt(eye[1], eye[2])
		ws.CurrentCamera.FieldOfView = 70
		return
	end
	local e = math.rad(15)
	local aim = vec(c[1], c[2], c[3])
	ws.CurrentCamera.CFrame = CFrame.lookAt(aim + vec(math.sin(c[4]) * math.cos(e), math.sin(e), math.cos(c[4]) * math.cos(e)) * 12.5, aim)
	ws.CurrentCamera.FieldOfView = 70
end
camera(OPT.cams[1])
place(hero, OPT.me[1], vec(0, 0, -1))
place(foe, OPT.foe[1], vec(0, 0, 1))
hero:SetAttribute("StrikeSchool", OPT.school)
hero:SetAttribute("Weapon", OPT.weapon)
if OPT.wish ~= "" then hero:SetAttribute("StrikeWish", OPT.wish) end
StrikeFX.start()
require(M.service("ReplicatedStorage"):FindFirstChild("StrikeGuard")).take()
ws.DescendantAdded:fire(trail)
for _ = 1, 9 * 20 do
	now += 1 / 20
	M.set(now)
	M.service("RunService").Heartbeat:fire(1 / 20)
end
-- CharacterLayers' override layer on arms and legs, as CombatClient shows it (WeaponAnims' angles about the parent's axes)
local function near(a, b, w)
	local y = a.YVector:Lerp(b.YVector, w).Unit
	local x = a.XVector:Lerp(b.XVector, w)
	return CFrame.fromMatrix(a.Position, (x - y * x:Dot(y)).Unit, y)
end
local CHAINS = { { "UpperTorso", { "RS", "RE", "RW" }, { "RightUpperArm", "RightLowerArm", "RightHand" } }, { "UpperTorso", { "LS", "LE", "LW" }, { "LeftUpperArm", "LeftLowerArm", "LeftHand" } },
	{ "LowerTorso", { "RH", "RK", "RA" }, { "RightUpperLeg", "RightLowerLeg", "RightFoot" } }, { "LowerTorso", { "LH", "LK", "LA" }, { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" } } }
function drag(m, f)
	M.service("RunService").PreAnimation:fire(1 / 60)
	local s = LAYERS.all[m]
	if not s then return end
	local any = s.drop > 0.002
	if any then
		for i, part in ORDER do m[part].CFrame = m[part].CFrame - vec(0, s.drop, 0) end
	end
	-- waist and neck lean about their foot; what hangs on them goes along
	for _, l in { { "W", "UpperTorso", { "Head", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand" }, "LowerTorso" }, { "N", "Head", {}, "UpperTorso" } } do
		local o, w = s.over[l[1]], s.overW[l[1]] or 0
		if not o or w < 0.002 then continue end
		any = true
		local own, base = m[l[2]].CFrame, m[l[4]].CFrame
		local aim = (base - base.Position) * CFrame.Angles(math.rad(o[1]), math.rad(o[2]), math.rad(o[3]))
		local pivot = own * vec(0, -m[l[2]].Size.Y / 2, 0)
		local turned = near(own - own.Position, aim, math.min(1, w))
		local now_ = turned + pivot + turned * vec(0, m[l[2]].Size.Y / 2, 0)
		local move = now_ * own:Inverse()
		m[l[2]].CFrame = now_
		for _, k in l[3] do m[k].CFrame = move * m[k].CFrame end
	end
	for _, c in CHAINS do
		if (s.overW[c[2][1]] or 0) < 0.002 then continue end
		any = true
		local parent = m[c[1]].CFrame
		local rel, joints = {}, {}
		local before = parent
		for i, name in c[3] do
			local cf, h = m[name].CFrame, m[name].Size.Y / 2
			joints[i] = cf * vec(0, h, 0)
			rel[i] = before:Inverse() * cf
			before = cf
		end
		local pivot = joints[1]
		before = parent
		for i, name in c[3] do
			local h = m[name].Size.Y / 2
			local o, w = s.over[c[2][i]], s.overW[c[2][i]] or 0
			local flat = before - before.Position
			local own = flat * (rel[i] - rel[i].Position)
			local aim = if o then flat * CFrame.Angles(math.rad(o[1]), math.rad(o[2]), math.rad(o[3])) else own
			local turned = near(own, aim, math.min(1, w))
			before = turned + pivot - turned * vec(0, h, 0)
			m[name].CFrame = before
			pivot = before * vec(0, -h, 0)
		end
	end
	s.over, s.overW, s.drop = {}, {}, 0
	if not any then return end
	local out = {}
	for _, part in ORDER do
		local c = m[part].CFrame
		local x, y, z = c.XVector, c.YVector, c.ZVector
		local w4 = math.sqrt(math.max(0, 1 + x.X + y.Y + z.Z)) / 2
		local a = math.sqrt(math.max(0, 1 + x.X - y.Y - z.Z)) / 2 * (if y.Z - z.Y < 0 then -1 else 1)
		local b = math.sqrt(math.max(0, 1 - x.X + y.Y - z.Z)) / 2 * (if z.X - x.Z < 0 then -1 else 1)
		local d = math.sqrt(math.max(0, 1 - x.X - y.Y + z.Z)) / 2 * (if x.Y - y.X < 0 then -1 else 1)
		for _, v in { c.Position.X, c.Position.Y, c.Position.Z, w4, a, b, d } do table.insert(out, string.format("%.4g", v)) end
	end
	print("FOE " .. f .. " " .. table.concat(out, ","))
end
local rec = recorder(M)
local worst = 0
for f, F in OPT.me do
	now += 1 / 60
	M.set(now)
	rec.clear()
	local turn = OPT.turns[f] or 0 -- duel.py --orbit: both walk round the one who is struck
	place(hero, F, vec(-math.sin(turn), 0, -math.cos(turn)))
	place(foe, OPT.foe[f], vec(math.sin(turn), 0, math.cos(turn)))
	blade.CFrame = pose(F, 16) * CFrame.new(0, (OPT.tip - 0.9) / 2, 0)
	drag(foe, f)
	for _, w in worn do w.part.CFrame = foe[w.on].CFrame * w.at end
	camera(OPT.cams[f])
	WAY.now = f
	do -- between two swings the points still ride on the blade
		local c = pose(F, 16)
		at.TrailTip = c * vec(0, OPT.tip, 0)
		at.TrailBase = c * vec(0, OPT.tip + (OPT.base - OPT.tip) * 0.55, 0)
	end
	do
		local c = pose(OPT.foe[f], 16)
		theirs.TrailTip, theirs.TrailBase = c * vec(0, OPT.foeTip, 0), c * vec(0, OPT.foeBase, 0)
	end
	local answer = OPT.answers[f]
	if answer then
		if answer[1] == "GuardBreak" or answer[1] == "Dash" then remote.OnClientEvent:fire(answer[1], foe) else remote.OnClientEvent:fire(answer[1], foe, hero, answer[2]) end
	end
	local opening = OPT.swings[1]
	if (opening.kind == "first" or opening.kind == "skill") and f == opening.from - 38 then remote.OnClientEvent:fire("Swing", hero, OPT.weapon, "Heavy", 1, 40 / 60, 0.7, { slot = "Skill" }) end
	for _, s in OPT.swings do
		local share = s.width
		if f >= s.from - 1 and f <= s.to + 1 then
			local c = pose(F, 16)
			at.TrailTip = c * vec(0, s.tip, 0)
			at.TrailBase = c * vec(0, s.tip + (s.base - s.tip) * share, 0)
		end
		if f == s.from then
			WAY.swing = s
			trail.Lifetime = s.life
			trail.Enabled = true
		elseif f == s.to then trail.Enabled = false end
		if f == s.hit and not answer then remote.OnClientEvent:fire("Hit", foe, hero, "Torso", "L", false, { kind = if s.kind == "first" then "skill" else s.kind, reaction = "flinch", stop = if s.kind == "skill" then 6 else 0, frame = if s.kind == "first" then 0 else 99 }) end
	end
	local t0 = CLOCK()
	M.service("RunService").Heartbeat:fire(1 / 60)
	worst = math.max(worst, CLOCK() - t0)
	assert(#M.errors == 0, tostring(M.errors[1]))
	print(rec.frame((f - 1) / 60))
end
print("worst frame ms " .. worst * 1000)
