-- Plays one strike (or a combo) through the real StrikeFX and StrikeSchools along the blade path of the approved preview,
-- and prints every frame's beams, lights and particle bursts as JSON lines for view.js.
local M, StrikeFX, Schools, DATA, OPT, recorder = ...
local vec, CFrame, new = M.vec, M.CFrame, M.new
local ws, me = M.env.workspace, M.service("Players").LocalPlayer
local FPS = OPT.fps
local now = 100
local remote = new("RemoteEvent")
remote.Name = "CombatRemote"
remote.OnClientEvent = M.signal()
remote.Parent = M.service("ReplicatedStorage")

local function body(name, at, look)
	local m = new("Model")
	m.Name = name
	new("Humanoid").Parent = m
	for _, part in { "HumanoidRootPart", "UpperTorso" } do
		local p = new("Part")
		p.Name = part
		p.Size = vec(2, 2, 1)
		p.CFrame = CFrame.lookAt(at, at + look)
		p.Parent = m
	end
	m.Parent = ws
	return m
end
local hero, foe = body("Hero", vec(0, 3, 0), vec(1)), body("Foe", vec(4.3, 3, 0.4), vec(-1))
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
me:SetAttribute("Quality", OPT.quality)
ws:SetAttribute("StrikeLook", "combo") -- the new looks, also of schools that still wait for the owner
M.service("Lighting").ClockTime = OPT.clock
ws.CurrentCamera.CFrame = CFrame.lookAt(OPT.eye, OPT.look)
if OPT.school ~= "plain" then hero:SetAttribute("StrikeSchool", OPT.school) end
StrikeFX.start()
ws.DescendantAdded:fire(trail)
-- let the image warm-up pass
for _ = 1, 9 * 20 do
	now += 1 / 20
	M.set(now)
	M.service("RunService").Heartbeat:fire(1 / 20)
end

local rec = recorder(M)

for f, p in OPT.path do
	local t = (f - 1) / FPS
	now += 1 / FPS
	M.set(now)
	ws:SetAttribute("ViewTime", t)
	rec.clear()
	at.TrailBase, at.TrailTip = vec(p[1], p[2], p[3]), vec(p[4], p[5], p[6])
	for _, s in OPT.swings do
		if math.abs(t - s.from) < 0.5 / FPS then
			trail.Lifetime = s.life
			trail.Enabled = true
		elseif math.abs(t - s.to) < 0.5 / FPS then
			trail.Enabled = false
		end
		if math.abs(t - s.hit) < 0.5 / FPS then remote.OnClientEvent:fire("Hit", foe, hero, "Torso", "L", s.kind == "finisher", { kind = s.kind, reaction = "flinch" }) end
	end
	M.service("RunService").Heartbeat:fire(1 / FPS)
	assert(#M.errors == 0, tostring(M.errors[1]))
	print(rec.frame(t))
end
