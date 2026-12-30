-- Plays a recorded duel (animlab's scene "duel", poses of the game's own animations) through the real StrikeFX, seen from the
-- player's own camera, and prints every frame for stage.js, in record.luau's format.
local M, StrikeFX, OPT, WAY, recorder = ...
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
local index = getmetatable(new("Part")).__index
getmetatable(new("Part")).__index = function(self, k)
	local v = index(self, k)
	if v == nil and self.d.ClassName == "Model" then return self:FindFirstChild(k) end
	return v
end
local hero, foe = body("Hero"), body("Foe")
local blade = new("Part")
blade.Name = "Blade"
blade.Parent = hero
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
me.Character = hero
me:SetAttribute("Quality", OPT.quality)
ws:SetAttribute("StrikeLook", OPT.look)
if OPT.reduced then me:SetAttribute(OPT.reduced, true) end
M.service("Lighting").ClockTime = OPT.clock
local function camera(c)
	local e = math.rad(15)
	local aim = vec(c[1], c[2], c[3])
	ws.CurrentCamera.CFrame = CFrame.lookAt(aim + vec(math.sin(c[4]) * math.cos(e), math.sin(e), math.cos(c[4]) * math.cos(e)) * 12.5, aim)
	ws.CurrentCamera.FieldOfView = 70
end
camera(OPT.cams[1])
place(hero, OPT.me[1], vec(0, 0, -1))
place(foe, OPT.foe[1], vec(0, 0, 1))
hero:SetAttribute("StrikeSchool", OPT.school)
StrikeFX.start()
ws.DescendantAdded:fire(trail)
for _ = 1, 9 * 20 do
	now += 1 / 20
	M.set(now)
	M.service("RunService").Heartbeat:fire(1 / 20)
end
local rec = recorder(M)
local worst = 0
for f, F in OPT.me do
	now += 1 / 60
	M.set(now)
	rec.clear()
	place(hero, F, vec(0, 0, -1))
	place(foe, OPT.foe[f], vec(0, 0, 1))
	camera(OPT.cams[f])
	WAY.now = f
	do -- between two swings the points still ride on the blade
		local c = pose(F, 16)
		at.TrailTip = c * vec(0, OPT.tip, 0)
		at.TrailBase = c * vec(0, OPT.tip + (OPT.base - OPT.tip) * 0.55, 0)
	end
	for _, s in OPT.swings do
		local share = s.width
		if f >= s.from - 1 and f <= s.to + 1 then
			local c = pose(F, 16)
			at.TrailTip = c * vec(0, OPT.tip, 0)
			at.TrailBase = c * vec(0, OPT.tip + (OPT.base - OPT.tip) * share, 0)
		end
		if f == s.from then
			WAY.swing = s
			trail.Lifetime = s.life
			trail.Enabled = true
		elseif f == s.to then trail.Enabled = false end
		if f == s.hit then remote.OnClientEvent:fire("Hit", foe, hero, "Torso", "L", false, { kind = s.kind, reaction = "flinch" }) end
	end
	local t0 = CLOCK()
	M.service("RunService").Heartbeat:fire(1 / 60)
	worst = math.max(worst, CLOCK() - t0)
	assert(#M.errors == 0, tostring(M.errors[1]))
	print(rec.frame((f - 1) / 60))
end
print("worst frame ms " .. worst * 1000)
