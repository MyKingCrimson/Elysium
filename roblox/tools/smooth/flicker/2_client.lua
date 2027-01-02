-- Flicker recorder, part 2. Play, CLIENT, after part 1. Answers at once and works on by itself for about 3.5 minutes; then part 3 reads the table.
-- It walks, runs, rides and sails fixed lines through the places below, turns the camera, and writes down what comes, goes or changes its
-- transparency in one go near the camera. It changes nothing that stays. MODE "watch" only looks for WATCH seconds while somebody plays.
-- MODE "plain" runs the same route but looks at nothing except the time of the frames: beside a "route" run it shows what the recorder itself costs.
local MODE, WATCH = "route", 120
local ONLY = nil -- e.g. { "Golden Wood" }: only these places

local LAND = { walk = 16, run = 28, ride = 60, sail = 40 }
-- name, x, y (nil = on the ground), z, direction in degrees (0 = -Z, 90 = -X), way of moving, seconds
local PLACES = {
	{ "Golden Wood", -3136, 249, 3148, 219, "walk", 9 },
	{ "War Road", -2634, nil, 4150, 180, "ride", 9 },
	{ "Vessina's meadow", -6213, nil, 800, 150, "ride", 10 },
	{ "Vessina's harbour", -6180, 100, 1640, 120, "run", 8 },
	{ "Brewham's meadow", -7936, nil, -3384, 290, "run", 9 },
	{ "Working Wood", -2655, 203, -1590, 313, "ride", 9 },
	{ "Elven Wood", 1772, 169, 2243, 317, "walk", 9 },
	{ "Vine Wood", -8172, 144, 3678, 331, "ride", 9 },
	{ "Hearthholm's coast", -6620, nil, 5130, 140, "run", 8 },
	{ "Sea off Hearthholm", -6700, "sea", 5900, 180, "sail", 10 },
	{ "Sea towards the coast", -6900, "sea", 6600, 10, "sail", 12 },
	{ "Underground sea", -12600, "below", -2330, 200, "sail", 12 },
	{ "Rope Harbour", -12590, -2992, -2369, 290, "walk", 8 },
}
local SETTLE = 6 -- seconds at each place before the line begins: what comes in then is counted apart, as "arriving"
local NEAR, SMALL = 420, 0.03 -- studs; size over distance below which nobody sees it
local STEP, BACK = 0.4, 1 -- a change of visibility this large in one look is a switch; gone and back within a second is a flash
local SLICE = 0.0015 -- seconds of a frame the recorder takes for looking round

local Players, RS, Run, Lighting, CS, Log = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("Lighting"), game:GetService("CollectionService"), game:GetService("LogService")
local player = Players.LocalPlayer
if RS:GetAttribute("FlickerState") == "running" then return "already running" end
RS:SetAttribute("FlickerState", "running")
local clock = os.clock
local own, ownNow = 0, 0 -- seconds the recorder took, in all on the lines and in this frame
local began = clock()
local links, rows, place, phase = {}, {}, "start", "arriving"
local function row(kind, who, what, d, sight)
	local key = kind .. "|" .. who .. "|" .. what
	local r = rows[key]
	if not r then r = { kind = kind, who = who, what = what, moving = 0, arriving = 0, sight = 0, near = math.huge, places = {}, first = clock() - began, back = 0, backs = 0 } rows[key] = r end
	r[phase] += 1
	if sight then r.sight += 1 end
	if d then r.near = math.min(r.near, d) end
	if phase == "moving" then r.places[place] = (r.places[place] or 0) + 1 end
	return r
end
-- who shows it: the folder on top, and for the land the group below it
local WHO = {
	ForestFarLocal = "ForestLOD", ClientClouds = "CloudCards", ClientMistSheets = "MistAwe", ClientWeather = "WeatherFX", ClientMeadowGround = "MeadowGround",
	BelowRoof = "BelowRoof", ClientMoonGlow = "SkySystem", DiveLife = "DiveLife", ShipSpray = "ShipSpray",
}
local char = player.Character
local function origin(p)
	if char and p:IsDescendantOf(char) then return nil end
	local top, under = p, nil
	while top.Parent and top.Parent ~= workspace do under, top = top, top.Parent end
	if top == workspace.CurrentCamera then return "camera", p.Name end
	local name = string.gsub(p.Name, "%d+", "#")
	if top.Name == "ElysiumMap" then return "land streaming: " .. (if under and under ~= p then under.Name else "ElysiumMap"), name end
	return WHO[top.Name] or top.Name, name
end
local eye, look = Vector3.zero, Vector3.zAxis
local function seen(pos, size)
	local off = pos - eye
	local d = off.Magnitude
	local near = math.max(d - size / 2, 1)
	return near, (near < NEAR and size / math.max(d, 1) > SMALL), (d < size or off.Unit:Dot(look) > 0.55)
end
local function alpha(p)
	if p.Position.Y < -15000 then return 0 end -- parked
	return (1 - p.Transparency) * (1 - math.clamp(p.LocalTransparencyModifier, 0, 1))
end

-- 1. parts that come and go
local fresh, lost = {}, {} -- this frame
local goneAt = {} -- [who|name|spot] = time: a flash when it is back soon
local function spot(p) local q = p.Position return string.format("%s/%d/%d/%d", p.Name, q.X // 4, q.Y // 4, q.Z // 4) end
table.insert(links, workspace.DescendantAdded:Connect(function(p) if p:IsA("BasePart") then table.insert(fresh, p) end end))
table.insert(links, workspace.DescendantRemoving:Connect(function(p)
	if not p:IsA("BasePart") or alpha(p) < STEP then return end -- had faded out already
	local d, big, sight = seen(p.Position, p.Size.Magnitude)
	if not big then return end
	local who, what = origin(p)
	if who then lost[spot(p)] = { who, what, d, sight } end
end))
local function comings(now)
	for _, p in fresh do
		if not p:IsDescendantOf(workspace) then continue end
		local a = alpha(p)
		if a < STEP then continue end -- fades in
		local d, big, sight = seen(p.Position, p.Size.Magnitude)
		if not big then continue end
		local who, what = origin(p)
		if not who then continue end
		local at = spot(p)
		if lost[at] then lost[at] = nil continue end -- one took the other's place in the same frame
		local was = goneAt[at]
		if was and now - was < BACK then
			local r = row("FLASH gone and back", who, what, d, sight)
			r.back += now - was r.backs += 1
		else
			row("appears", who, what, d, sight)
		end
	end
	for at, l in lost do
		row("vanishes", l[1], l[2], l[3], l[4])
		goneAt[at] = now
	end
	table.clear(fresh) table.clear(lost)
end

-- 2. parts that stay and switch their transparency, material or place
local near = {}
local watch, state, cursor = {}, setmetatable({}, { __mode = "k" }), 1
local function gatherAll() -- in small bites: in one go it was a slow frame of its own every three seconds
	local stop = clock() + SLICE
	local function bite()
		if clock() > stop then
			coroutine.yield()
			stop = clock() + SLICE
		end
	end
	local list = {}
	local map = workspace:FindFirstChild("ElysiumMap")
	for _, top in workspace:GetChildren() do
		if top == map or top == char or top:IsA("Terrain") or top:IsA("Camera") or Players:GetPlayerFromCharacter(top) then continue end
		if top:IsA("BasePart") then table.insert(list, top) continue end
		if not (top:IsA("Folder") or top:IsA("Model")) then continue end
		local n = 0
		bite()
		for i, p in top:GetDescendants() do
			if i % 100 == 0 then bite() end
			if p:IsA("BasePart") and p.Size.Magnitude > 1.5 then
				n += 1
				if n > 4000 then break end
				if (p.Position - eye).Magnitude < NEAR + p.Size.Magnitude then table.insert(list, p) end
			end
		end
	end
	for _, p in near do if p.Parent then table.insert(list, p) end end
	watch, cursor = list, 1
end
local gathering: thread? = nil
local function gather() -- true: done
	gathering = gathering or coroutine.create(gatherAll)
	local ok, why = coroutine.resume(gathering :: thread)
	if coroutine.status(gathering :: thread) == "dead" then gathering = nil end
	if not ok then error(why) end
	return gathering == nil
end
-- what stands round the line that begins: once, while it is still arriving, because going through the whole land takes a moment
local lamps = {}
local function sweep()
	local from = clock()
	near, lamps = {}, {}
	local map = workspace:FindFirstChild("ElysiumMap")
	for _, e in if map then map:GetDescendants() else {} do
		if e:IsA("BasePart") then
			if #near < 3000 and e.Size.Magnitude > 3 and (e.Position - eye).Magnitude < 260 then table.insert(near, e) end
		elseif e:IsA("Light") or e:IsA("ParticleEmitter") or e:IsA("Beam") then
			local part = e:FindFirstAncestorWhichIsA("BasePart")
			if part and (part.Position - eye).Magnitude < 260 then lamps[e] = (e :: any).Enabled end
		end
	end
	ownNow += clock() - from
end
local cover, lastCover, dips = {}, {}, {} -- how many parts of a folder are in sight: a dip that heals within a second is a flash of the whole layer
local function lookRound(now)
	local stop = clock() + SLICE
	while cursor <= #watch and clock() < stop do
		for _ = 1, 20 do
			local p = watch[cursor]
			cursor += 1
			if not p then break end
			if not p.Parent then state[p] = nil continue end
			local a = alpha(p)
			local s = state[p]
			local d, big, sight = seen(p.Position, p.Size.Magnitude)
			if s then
				local change = a - s.a
				if math.abs(change) > STEP and now - s.t < 0.5 and (big or s.big) then
					local who, what = origin(p)
					if who and who ~= "ClientGrass" then
						if change > 0 and s.off and now - s.off < BACK then
							local r = row("FLASH off and on", who, what, d, sight)
							r.back += now - s.off r.backs += 1
						else
							-- looked at last more than an eighth of a second ago: a quick fade looks the same from here
							row((if change > 0 then "switched on" else "switched off") .. (if now - s.t > 0.125 then " or faded" else ""), who, what, d, sight)
						end
						if change < 0 then s.off = now end
					end
				end
				if s.m ~= p.Material and big and a > 0.1 then
					local who, what = origin(p)
					if who then row("material " .. s.m.Name .. " to " .. p.Material.Name, who, what, d, sight) end
				end
				s.a, s.t, s.m, s.big = a, now, p.Material, big
			else
				state[p] = { a = a, t = now, m = p.Material, big = big }
			end
			if a > 0.3 and big and sight and d < 150 then
				local who = origin(p)
				if who then cover[who] = (cover[who] or 0) + 1 end
			end
		end
	end
	if cursor > #watch then
		for who, n in lastCover do
			local c = cover[who] or 0
			local dip = dips[who]
			if not dip and n >= 20 and c < n * 0.7 then dips[who] = { from = n, t = now, low = c }
			elseif dip then
				dip.low = math.min(dip.low, c)
				if c > dip.from * 0.9 then
					if now - dip.t < BACK then
						local r = row("FLASH of a layer", who, string.format("%d%% of it gone", 100 * (1 - dip.low / dip.from) // 10 * 10), nil, true)
						r.back += now - dip.t r.backs += 1
					end
					dips[who] = nil
				elseif now - dip.t > BACK then dips[who] = nil end
			end
		end
		cover, lastCover, cursor = {}, cover, 1
	end
end

-- 3. light, air, sky pictures, lamps
local VALUES = {
	{ Lighting, { Brightness = 0.25, ExposureCompensation = 0.12, EnvironmentDiffuseScale = 0.15, EnvironmentSpecularScale = 0.15, FogEnd = 400, ShadowSoftness = 0.2 } },
	Atmosphere = { Density = 0.03, Haze = 0.25, Offset = 0.08, Glare = 0.3 }, ColorCorrectionEffect = { Brightness = 0.03, Contrast = 0.05, Saturation = 0.06 },
	BloomEffect = { Intensity = 0.15 }, SunRaysEffect = { Intensity = 0.05 }, DepthOfFieldEffect = { FarIntensity = 0.15, NearIntensity = 0.15 }, Clouds = { Cover = 0.08, Density = 0.08 },
}
local old = {}
local function check(who, what, v, step)
	local key = who .. "." .. what
	local o = old[key]
	if o == nil then old[key] = { v = v, at = -9, by = 0 } return end
	if type(v) == "number" then
		local by = v - o.v
		if math.abs(by) > step then
			local now = clock()
			if o.by * by < 0 and now - o.at < BACK then local r = row("FLASH of light or sky", who, what, nil, true) r.back += now - o.at r.backs += 1
			else row("light or sky jumps", who, what, nil, true) end
			o.at, o.by = now, by
		end
	elseif v ~= o.v then
		local now = clock()
		if now - o.at < BACK then local r = row("FLASH of light or sky", who, what, nil, true) r.back += now - o.at r.backs += 1
		else row("light or sky switches", who, what, nil, true) end
		o.at = now
	end
	o.v = v
end
local effects, pictures = {}, {}
local function gatherSky()
	effects, pictures = {}, {}
	for _, from in { Lighting, workspace.CurrentCamera, workspace.Terrain } do
		for _, e in from:GetChildren() do if VALUES[e.ClassName] then table.insert(effects, e) end end
	end
	for _, gui in player.PlayerGui:GetChildren() do
		if gui:IsA("ScreenGui") and (gui.Name == "SkyBodies" or gui.Name == "LensFX" or string.find(gui.Name, "Sky") or string.find(gui.Name, "Cloud")) then
			for _, p in gui:GetDescendants() do if p:IsA("ImageLabel") or p:IsA("CanvasGroup") then table.insert(pictures, { p, gui }) end end
		end
	end
end
local function gatherLamps()
	for e in lamps do if e.Parent then lamps[e] = (e :: any).Enabled end end
end
local function sky()
	for what, step in VALUES[1][2] do check("Lighting", what, (Lighting :: any)[what], step) end
	local a, o = Lighting.Ambient, Lighting.OutdoorAmbient
	check("Lighting", "Ambient", a.R + a.G + a.B, 0.12) check("Lighting", "OutdoorAmbient", o.R + o.G + o.B, 0.12)
	for _, e in effects do
		if not e.Parent then continue end
		if e.ClassName ~= "Atmosphere" and e.ClassName ~= "Clouds" then check(e.Name, "Enabled", (e :: any).Enabled, 0) end
		for what, step in VALUES[e.ClassName] do check(e.Name, what, (e :: any)[what], step) end
	end
	for i, t in pictures do
		local p, gui = t[1], t[2]
		if not p.Parent then continue end
		local on, q = gui.Enabled, p
		while on and q and q ~= gui do if q:IsA("GuiObject") and not q.Visible then on = false end q = q.Parent end
		local clear = if p:IsA("CanvasGroup") then p.GroupTransparency else p.ImageTransparency
		local group = p:FindFirstAncestorWhichIsA("CanvasGroup")
		if group then clear = 1 - (1 - clear) * (1 - group.GroupTransparency) end
		check(gui.Name, p.Name .. "(" .. i .. ")", if on then 1 - clear else 0, 0.3)
	end
	for e, was in lamps do
		if not e.Parent then lamps[e] = nil continue end
		if (e :: any).Enabled ~= was then
			lamps[e] = (e :: any).Enabled
			local part = e:FindFirstAncestorWhichIsA("BasePart")
			local who = part and origin(part)
			if who then row(if was then "goes out" else "comes on", who, e.ClassName .. " of " .. string.gsub(part.Name, "%d+", "#"), (part.Position - eye).Magnitude, true) end
		end
	end
end

-- 4. woods without trees: the map's model is there, its parts are not, and no far shape stands in for them
local trees = {}
for _, m in CS:GetTagged("ForestClump") do if m:IsA("Model") then table.insert(trees, { m = m, at = m:GetPivot().Position }) end end
local empties, most = 0, 0
local function woods()
	local far = workspace:FindFirstChild("ForestFarLocal")
	local have = {}
	for _, p in if far then far:GetChildren() else {} do
		local q = p.Position
		if (q - eye).Magnitude < 520 then for dx = -1, 1 do for dz = -1, 1 do have[(q.X // 12 + dx) * 65536 + q.Z // 12 + dz] = true end end end
	end
	local empty, all = 0, 0
	for _, t in trees do
		local off = t.at - eye
		if off.Magnitude > 420 then continue end
		all += 1
		local leaves = t.m:FindFirstChild("Leaves")
		if leaves and alpha(leaves) > 0.3 then continue end
		if not have[t.at.X // 12 * 65536 + t.at.Z // 12] then empty += 1 end
	end
	if empty > 0 then
		local r = row("TREES MISSING", "ForestLOD", "no shape at all, looks with any missing", nil, true)
		r.most = math.max(r.most or 0, empty)
		r.of = all
	end
	empties += empty most = math.max(most, empty)
end

-- 5. ground that is not there
local rays = RaycastParams.new()
rays.RespectCanCollide = true
if char then rays.FilterDescendantsInstances = { char } end
local function groundAhead()
	if eye.Y < -1000 or string.find(place, "Sea") then return end
	local flat = Vector3.new(look.X, 0, look.Z).Unit
	for i = 1, 3 do for side = -1, 1 do
		local at = eye + flat * i * 90 + flat:Cross(Vector3.yAxis) * side * i * 40
		if not workspace:Raycast(at + Vector3.new(0, 250, 0), Vector3.new(0, -700, 0), rays) then row("no ground", "land streaming", (i * 90) .. " studs ahead", i * 90, true) end
	end end
end

local frames, slow, verySlow, total, warnings = 0, 0, 0, 0, {}
table.insert(links, Log.MessageOut:Connect(function(text, kind)
	if kind ~= Enum.MessageType.MessageWarning and kind ~= Enum.MessageType.MessageError then return end
	local key = string.sub(text, 1, 140)
	warnings[key] = (warnings[key] or 0) + 1
end))
table.insert(links, player:GetAttributeChangedSignal("Quality"):Connect(function() row("quality level changes", "QualityService", tostring(player:GetAttribute("Quality")), nil, true) end))
for _, name in { "InCave", "NearMine" } do
	table.insert(links, player:GetAttributeChangedSignal(name):Connect(function() if phase == "moving" then row("mark changes", name, tostring(player:GetAttribute(name)), nil, true) end end))
end

-- 6. where the time of a frame goes, per place. Stats is the engine's own count; a name it does not know is left out
local Stats = game:GetService("Stats")
local COUNTS = { "HeartbeatTimeMs", "PhysicsStepTimeMs", "RenderCPUFrameTime", "RenderGPUFrameTime", "SceneDrawcallCount", "SceneTriangleCount", "ShadowsDrawcallCount", "MovingPrimitivesCount", "DataReceiveKbps" }
local spans, slowest, arrived, before = {}, {}, 0, nil
table.insert(links, workspace.DescendantAdded:Connect(function() arrived += 1 end))
local stepFrom, lastSpan = 0, 0
Run:BindToRenderStep("FlickerRecorderFirst", Enum.RenderPriority.First.Value - 10, function() stepFrom = clock() end)
local function timeOf(dt) -- dt is how long the frame before this one took: it goes with what that frame did
	local was = before
	before = { arrived = arrived, step = clock() - stepFrom, own = ownNow, at = clock() }
	arrived = 0
	if phase ~= "moving" or not was then return end
	local p = spans[place]
	if not p then p = { n = 0, t = 0, slow = 0, step = 0, own = 0, arrived = 0, counts = {}, asked = 0 } spans[place] = p end
	p.n += 1 p.t += dt p.step += was.step p.own += was.own p.arrived += was.arrived
	own += was.own
	if dt > 1 / 20 then
		p.slow += 1
		table.insert(slowest, { dt = dt, place = place, at = was.at - began, arrived = was.arrived, step = was.step, own = was.own })
		if #slowest > 400 then
			table.sort(slowest, function(a, b) return a.dt > b.dt end)
			for i = #slowest, 41, -1 do slowest[i] = nil end
		end
	end
	if p.n % 10 == 0 then
		p.asked += 1
		for _, name in COUNTS do
			local ok, v = pcall(function() return (Stats :: any)[name] end)
			if ok and type(v) == "number" then p.counts[name] = (p.counts[name] or 0) + v end
		end
	end
end

local nextGather, nextWoods, nextLamps = 0, 0, 0
local BIND = "FlickerRecorder"
Run:BindToRenderStep(BIND, Enum.RenderPriority.Last.Value + 10, function(dt)
	local now = clock()
	local cam = workspace.CurrentCamera
	eye, look = cam.CFrame.Position, cam.CFrame.LookVector
	if phase == "moving" then
		frames += 1 total += dt
		if dt > 1 / 30 then slow += 1 end
		if dt > 1 / 20 then verySlow += 1 end
	end
	timeOf(dt)
	ownNow = 0
	if MODE == "plain" then table.clear(fresh) table.clear(lost) return end
	local ok, why = pcall(function()
		comings(now)
		sky()
		if now > nextWoods then nextWoods = now + 0.5 woods() groundAhead()
		elseif now > nextLamps then nextLamps = now + 4 gatherLamps()
		elseif now > nextGather and cursor == 1 then if gather() then nextGather = now + 3 end
		else lookRound(now) end
	end)
	if not ok then row("RECORDER FAULT", "recorder", tostring(why), nil, false) end
	ownNow += clock() - now
end)

local EACH = 8
local function finish(note)
	Run:UnbindFromRenderStep(BIND)
	Run:UnbindFromRenderStep("FlickerRecorderFirst")
	for _, l in links do l:Disconnect() end
	local list = {}
	for _, r in rows do table.insert(list, r) end
	local function weight(r) return (if string.find(r.kind, "FLASH") or string.find(r.kind, "MISSING") then 1e6 else 0) + r.sight * 10 + r.moving end
	table.sort(list, function(a, b) return weight(a) > weight(b) end)
	local out = { string.format("%s | %.0f s, %d frames on the lines, %.1f a second, %d slower than 1/30, %d slower than 1/20 | trees missing at most %d", note, clock() - began, frames, frames / math.max(total, 0.01), slow, verySlow, most),
	}
	local function say(...) table.insert(out, string.format(...)) end
	say("--- time, per place: frames a second, slower than 1/20, in ms a frame: whole, scripts of the render step, the recorder itself; pieces that arrived a second; then the engine's counts")
	for _, p in if MODE == "watch" then { { "watching" } } else PLACES do
		local q = spans[p[1]]
		if not q then continue end
		local counts = {}
		for _, name in COUNTS do if q.counts[name] then table.insert(counts, string.format("%s %.4g", name, q.counts[name] / math.max(q.asked, 1))) end end
		say("%s | %.1f | %d | %.1f | %.2f | %.2f | %.0f | %s", p[1], q.n / math.max(q.t, 0.01), q.slow, 1000 * q.t / q.n, 1000 * q.step / q.n, 1000 * q.own / q.n, q.arrived / math.max(q.t, 0.01), table.concat(counts, ", "))
	end
	say("the recorder itself: %.2f ms a frame", 1000 * own / math.max(frames, 1))
	say("--- the slowest frames: ms | place | second of the run | pieces that arrived | render step scripts ms | recorder ms")
	table.sort(slowest, function(a, b) return a.dt > b.dt end)
	for i = 1, math.min(#slowest, 40) do
		local q = slowest[i]
		say("%.0f | %s | %.1f | %d | %.1f | %.1f", q.dt * 1000, q.place, q.at, q.arrived, q.step * 1000, q.own * 1000)
	end
	-- all rows of one kind and one owner together first: single sky pictures filled the whole table once
	local groups, order = {}, {}
	for _, r in list do
		local key = r.kind .. " | " .. r.who
		local g = groups[key]
		if not g then g = { key = key, kind = r.kind, rows = 0, moving = 0, arriving = 0, sight = 0, near = math.huge, places = {} } groups[key] = g table.insert(order, g) end
		g.rows += 1 g.moving += r.moving g.arriving += r.arriving g.sight += r.sight g.near = math.min(g.near, r.near)
		for p, n in r.places do g.places[p] = (g.places[p] or 0) + n end
	end
	table.sort(order, function(a, b) return weight(a) > weight(b) end)
	local function where(places) local w = {} for p, n in places do table.insert(w, p .. " " .. n) end return table.concat(w, ", ") end
	say("--- summary: what | who | rows | on the lines | while arriving | in sight | nearest | where")
	for _, g in order do say("%s | %d | %d | %d | %d | %s | %s", g.key, g.rows, g.moving, g.arriving, g.sight, if g.near < 1e9 then tostring(math.floor(g.near)) else "-", where(g.places)) end
	say("--- rows, at most %d of each kind and owner: what | who | name | on the lines | while arriving | in sight | nearest | back after | where", EACH)
	local told = {}
	for i, r in list do
		local key = r.kind .. " | " .. r.who
		told[key] = (told[key] or 0) + 1
		if told[key] > EACH then continue end
		table.insert(out, string.format("%s | %s | %s | %d | %d | %d | %s | %s | %s%s", r.kind, r.who, r.what, r.moving, r.arriving, r.sight, if r.near < 1e9 then tostring(math.floor(r.near)) else "-",
			if r.backs > 0 then string.format("%.2f s", r.back / r.backs) else "-", where(r.places), if r.most then string.format(" (most %d of %d)", r.most, r.of) else ""))
	end
	table.insert(out, "--- warnings")
	for text, n in warnings do table.insert(out, n .. "x " .. text) end
	local box = RS:FindFirstChild("FlickerTable") or Instance.new("StringValue")
	box.Name, box.Value, box.Parent = "FlickerTable", string.sub(table.concat(out, "\n"), 1, 190000), RS
	RS:SetAttribute("FlickerState", "done")
end

task.spawn(function()
	gatherSky()
	if MODE == "watch" then
		began = clock()
		place = "watching"
		sweep()
		phase = "moving"
		for i = 1, WATCH do task.wait(1) if i % 5 == 0 then gatherSky() end if i % 30 == 0 then sweep() end end
		finish("watched")
		return
	end
	local jump = RS:WaitForChild("FlickerJump", 5)
	if not jump then finish("part 1 has not run on the server") return end
	local cam = workspace.CurrentCamera
	local wasType, wasCF = cam.CameraType, cam.CFrame
	local note = "route done"
	for _, p in PLACES do
		if ONLY and not table.find(ONLY, p[1]) then continue end
		char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root then note = "the character is gone at " .. p[1] break end
		rays.FilterDescendantsInstances = { char }
		place, phase = p[1], "arriving"
		RS:SetAttribute("FlickerPlace", p[1])
		local afloat = p[3] == "sea" or p[3] == "below"
		local y = if p[3] == "sea" then 7 elseif p[3] == "below" then -2990 else p[3]
		local ok, at = pcall(jump.InvokeServer, jump, p[2], y, p[4], afloat)
		if not ok or not at then row("RECORDER FAULT", "recorder", "no jump to " .. p[1], nil, false) continue end
		local way = math.rad(p[5])
		local dir = Vector3.new(-math.sin(way), 0, -math.cos(way))
		local pos, speed, long = at, LAND[p[6]], p[7]
		local t, height, swept = -SETTLE, at.Y, false
		cam.CameraType = Enum.CameraType.Scriptable
		while t < long do
			local dt = Run.Heartbeat:Wait()
			t += dt
			if not root.Parent then break end
			if not swept and t > -1 then swept = true sweep() end
			if t > 0 then
				if phase == "arriving" then phase = "moving" gatherSky() end
				pos += dir * speed * dt
			end
			if not afloat then
				local hit = workspace:Raycast(Vector3.new(pos.X, height + 12, pos.Z), Vector3.new(0, -60, 0), rays)
				if hit then height += math.clamp(hit.Position.Y + 3.2 - height, -40 * dt, 40 * dt) end
			end
			root.CFrame = CFrame.lookAlong(Vector3.new(pos.X, height, pos.Z), dir)
			root.AssemblyLinearVelocity = if t > 0 then dir * speed else Vector3.zero
			-- one look to the left, one to the right, and once quickly round
			local q = math.clamp(t / long, 0, 1)
			local turn = if q < 0.7 then math.sin(q / 0.7 * 2 * math.pi) * 1.1 else (q - 0.7) / 0.3 * 2 * math.pi
			local view = CFrame.Angles(0, way + turn, 0)
			local back = if p[6] == "sail" then 26 else 13
			cam.CFrame = CFrame.new(Vector3.new(pos.X, height + back * 0.3 + 2, pos.Z)) * view * CFrame.Angles(-0.1, 0, 0) * CFrame.new(0, 0, back)
		end
		phase = "arriving"
		if clock() - began > 250 then note = "stopped after 250 s at " .. p[1] break end
	end
	cam.CameraType, cam.CFrame = wasType, wasCF
	finish(note)
end)
return "started; read with part 3 in about 210 seconds"
