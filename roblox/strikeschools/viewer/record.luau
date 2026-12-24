-- Plays one strike (or a combo) through the real StrikeFX and StrikeSchools along the blade path of the approved preview,
-- and prints every frame's beams, lights and particle bursts as JSON lines for view.js.
local M, StrikeFX, Schools, DATA, OPT = ...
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

local function n(v) return string.format("%.4g", v) end
local function v3(v) return n(v.X) .. "," .. n(v.Y) .. "," .. n(v.Z) end
local function rgb(c) return n(c.R) .. "," .. n(c.G) .. "," .. n(c.B) end
local function keys(seq, each)
	local out = {}
	for _, k in seq.Keypoints do table.insert(out, "[" .. n(k.Time) .. "," .. each(k.Value) .. "]") end
	return "[" .. table.concat(out, ",") .. "]"
end
local function frameOf(a) return a.d.WorldCFrame or CFrame.new(a.WorldPosition) end
local bursts = {}
M.onEmit(function(e, count)
	local c = frameOf(e.Parent)
	local a = e.Acceleration or vec()
	table.insert(bursts, string.format('{"n":%d,"p":[%s],"d":[%s],"tex":"%s","life":[%s,%s],"speed":[%s,%s],"spread":%s,"drag":%s,"acc":[%s],"size":%s,"alpha":%s,"col":%s,"em":%s,"z":%s,"flip":%d,"vel":%d,"br":%s}',
		count, v3(c.Position), v3(c.UpVector), e.Texture, n(e.Lifetime.Min), n(e.Lifetime.Max), n(e.Speed.Min), n(e.Speed.Max), n(e.SpreadAngle.X), n(e.Drag or 0), v3(a),
		keys(e.Size, n), keys(e.Transparency, n), keys(e.Color, rgb), n(e.LightEmission), n(e.ZOffset or 0),
		if e.FlipbookLayout then (if tostring(e.FlipbookLayout):find("8x8") then 8 elseif tostring(e.FlipbookLayout):find("4x4") then 4 else 2) else 0, if tostring(e.Orientation):find("VelocityParallel") then 1 else 0, n(e.Brightness or 1)))
end)

for f, p in OPT.path do
	local t = (f - 1) / FPS
	now += 1 / FPS
	M.set(now)
	table.clear(bursts)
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
	local beams, lights, bones, stones = {}, {}, {}, {}
	for _, d in ws:GetDescendants() do
		local class = d.d.ClassName
		if class == "Beam" and d.Enabled then
			local a, b = frameOf(d.Attachment0), frameOf(d.Attachment1)
			table.insert(beams, string.format('{"a":[%s],"ax":[%s],"ay":[%s],"b":[%s],"bx":[%s],"by":[%s],"c":[%s,%s],"w":[%s,%s],"al":%s,"col":%s,"tex":"%s","em":%s,"z":%s,"fc":%d,"seg":%d,"tl":%s,"to":%s,"ts":%s,"br":%s,"id":"%s"}',
				v3(a.Position), v3(a.XVector), v3(a.YVector), v3(b.Position), v3(b.XVector), v3(b.YVector), n(d.CurveSize0 or 0), n(d.CurveSize1 or 0), n(d.Width0), n(d.Width1),
				keys(d.Transparency, n), keys(d.Color, rgb), d.Texture or "", n(d.LightEmission), n(d.ZOffset or 0), if d.FaceCamera then 1 else 0, d.Segments, n(d.TextureLength or 1), n(d.d.offset or 0), n(d.TextureSpeed or 0), n(d.Brightness or 1), tostring(d):gsub("table: ", "")))
		elseif class == "PointLight" then
			table.insert(lights, string.format('{"p":[%s],"col":[%s],"b":%s,"r":%s}', v3(d.Parent.WorldPosition), rgb(d.Color), n(d.Brightness), n(d.Range)))
		elseif class == "Part" and d.Name == "StormStone" and d.Transparency < 1 then
			table.insert(stones, "[" .. v3(d.CFrame.Position) .. "," .. v3(d.CFrame.XVector) .. "," .. v3(d.CFrame.YVector) .. "," .. v3(d.Size) .. "," .. rgb(d.Color) .. "," .. n(d.Transparency) .. "]")
		elseif class == "MeshPart" and d.d.bones and (d.Transparency or 0) < 1 then
			local list = {}
			for _, bone in d.d.bones do
				local c = bone.d.WorldCFrame or CFrame.identity
				table.insert(list, "[" .. v3(c.Position) .. "," .. v3(c.XVector) .. "," .. v3(c.YVector) .. "," .. v3(c.ZVector) .. "]")
			end
			table.insert(bones, string.format('{"mesh":"%s","col":[%s],"tr":%s,"tex":"%s","bones":[%s]}', d.Name, rgb(d.Color), n(d.Transparency or 0), d.TextureID or "", table.concat(list, ",")))
		end
	end
	assert(#M.errors == 0, tostring(M.errors[1]))
	print(string.format('{"t":%s,"beams":[%s],"lights":[%s],"bursts":[%s],"meshes":[%s],"stones":[%s]}', n(t), table.concat(beams, ","), table.concat(lights, ","), table.concat(bursts, ","), table.concat(bones, ","), table.concat(stones, ",")))
end
