-- the mines without Studio: arranges stand-in models, builds all seven, opens and rides everything, checks rules and places
local RS, SSS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService"), game:GetService("ServerStorage")
local PL = game:GetService("Players")
workspace.FallenPartsDestroyHeight = -500
local good, bad = 0, 0
local function check(ok, what) if ok then good += 1 else bad += 1 print("FAIL " .. what) end end
local function module(name, at) local m = Instance.new("ModuleScript") m.Name = name m.Parent = at return m end
local mines = Instance.new("Folder") mines.Name = "Mines" mines.Parent = RS
module("MineConfig", mines) module("MineRules", mines)
local dat = Instance.new("Folder") dat.Name = "Data" dat.Parent = mines
for _, s in ipairs(SITES) do module(s, dat) end
for _, s in ipairs(WAYS) do module(s, dat) end
module("PassageService", SSS)
REGISTERED = {}
MODS.PassageService = function() -- asks what the real service asks of a bend
	return { register = function(id, home, def)
		local a, b = home:FindFirstChild("A"), home:FindFirstChild("B")
		local function parts(m) local n = 0 for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then n += 1 end end return n end
		check(a.PrimaryPart and b.PrimaryPart and parts(a) == parts(b), id .. " two equal copies") check(parts(a) <= 300, id .. " parts " .. parts(a))
		local n, long, last = 1, 0, nil
		while a.Path:FindFirstChild(tostring(n)) do
			local p = a.PrimaryPart.CFrame:PointToObjectSpace(a.Path:FindFirstChild(tostring(n)).CFrame.p) local q = b.PrimaryPart.CFrame:PointToObjectSpace(b.Path:FindFirstChild(tostring(n)).CFrame.p)
			check((p - q).Magnitude < 0.01, id .. " same line in both") if last then long += (p - last).Magnitude end last = p n += 1
		end
		check(long - 90 > 90, id .. " long enough: " .. long) check(def.kind == "Bend", "bend") REGISTERED[id] = { a, b, long } return true
	end }
end
module("MineJoins", SSS) module("MinePlace", SSS) module("MineWorks", SSS) module("FallRescue", SSS)
local R, G, P = require(mines.MineRules), require(mines.MineConfig), require(SSS.MinePlace)

-- rules
check(math.abs(R.rideAt(1e9, 100, 16, 6) - 100) < 1e-6 and R.rideAt(0, 100, 16, 6) == 0, "ride ends")
do
	local last, jump = 0, 0
	for i = 0, 1000 do local s = R.rideAt(i / 100, 100, 16, 6) check(s >= last - 1e-9, "ride goes on") jump = math.max(jump, s - last) last = s end
	check(jump < 0.17 and jump > 0.15, "ride keeps its speed " .. jump)
	check(math.abs(R.rideAt(R.rideTime(9, 16, 6) - 1e-6, 9, 16, 6) - 9) < 0.01, "short ride")
end
check(not R.canOpen({ id = "a", saved = true }, "near", false, 99, 9), "near side shut") check(R.canOpen({ id = "a", saved = true }, "near", true, 1, 0), "near side after")
check(not R.canOpen({ id = "a", need = { tier = 3 } }, "far", false, 99, 2), "soft pickaxe") check(not R.canOpen({ id = "a", need = { level = 5 } }, "far", false, 4, 9), "level")
check(not R.canOpen({ id = "a", once = true, saved = true }, "far", true, 9, 9), "gift once")
do local seen = {} for _, k in ipairs(R.tune(7, function(a, b) return math.random(a, b) end)) do seen[k] = true end check(#seen == 7, "tune has every note") end

-- stand-in for the importer, then the real arranging script
local imp = Instance.new("Folder") imp.Name = "MineImport" imp.Parent = SS
for site, list in pairs(PARTS) do
	local m = Instance.new("Model") m.Name = site
	for _, q in ipairs(list) do local p = Instance.new("MeshPart") p.Name = q[1] p.Size = Vector3.new(q[6], q[7], q[8]) p.Parent = m end
	m.Parent = imp
end
ARRANGE()
for _, s in ipairs(SITES) do check(P.has(s), s .. " arranged") end for _, s in ipairs(WAYS) do check(P.has(s), s .. " arranged") end

-- a mouth of the map: the doorway lies on it and the mine runs away from where the front looks, whichever way that is
do
	local map = Instance.new("Folder") map.Name = "ElysiumMap" map.Parent = workspace
	local places = Instance.new("Folder") places.Name = "Locations" places.Parent = map
	for _, s in ipairs(SITES) do
		local data = require(dat:FindFirstChild(s)) local door = G.Door[s] or data.mouth
		for q = 0, 3 do
			local mark = Instance.new("Part") mark.Name = s .. "Mouth" mark.Parent = places
			mark.CFrame = CFrame.new(-6520 + q * 40, 129.4, 4684) * CFrame.Angles(0, q * math.pi / 2, 0)
			local o = P.placed(s, nil)
			local d = o * Vector3.new(door[1], door[2], door[3]) - mark.CFrame.p
			check(math.abs(d.X) <= 2.01 and math.abs(d.Z) <= 2.01 and math.abs(d.Y) < 1e-6, s .. " its door on the mark, quarter " .. q)
			check(mark.CFrame:PointToObjectSpace(o * Vector3.new(door[1] + 50, door[2], door[3])).Z > 47, s .. " runs into the hill, quarter " .. q)
			mark.Parent = nil
		end
	end
	-- where the ground was cut for a mine it stands on its fitted place, whatever the mark says; without the cut the mark counts
	local ground = Instance.new("Folder") ground.Name = "Ground" ground.Parent = map
	for s, q in pairs(G.Spots) do
		check(q[1] % 4 == 0 and q[3] % 4 == 0, s .. " fitted place on the grain of the water")
		check(P.placed(s, nil) == nil, s .. " no cut, no mark: not placed")
		local cut = Instance.new("Folder") cut.Name = "Mine_" .. s cut.Parent = ground
		local o = P.placed(s, nil)
		check(o and (o.p - Vector3.new(q[1], q[2], q[3])).Magnitude < 1e-6, s .. " stands on its fitted place")
	end
	map.Parent = nil
end

-- the world: Lead Cave under a mouth of the map, turned; the rest in the deep grid
G.Places.LeadCave = { 103, 21, -57, 1 }
local W = { activeShare = 0.5, n = 0, makeVein = function(id, ore, mode, zone, cf) check(cf.t == "CFrame" and ORES[ore], id .. " vein " .. ore) VEINS += 1 end }
VEINS = 0
for i, s in ipairs(SITES) do
	BLOCKS.Air = 0
	local rec = P.build({ id = s }, W, Vector3.new(i * 1000, 0, 0), { NextNumber = function() return 0.4 end })
	check(rec ~= nil, s .. " built")
	check((BLOCKS.Air > 0) == (s == "LeadCave"), s .. " ground dug only under its mouth")
	local lo, hi = R.bounds(rec.data.air)
	check(rec.under or rec.origin.Y + lo[2] >= -480, s .. " above the fall height")
	local cfg = G.Mines[s]
	local function near(q, what) -- a player must be able to stand within reach of it
		local best = 1e9
		for i = 1, #rec.data.air, 6 do
			local a = rec.data.air
			local dx = math.max(a[i] - q[1], 0, q[1] - a[i] - a[i + 3]) local dy = math.max(a[i + 1] - q[2], 0, q[2] - a[i + 1] - a[i + 4]) local dz = math.max(a[i + 2] - q[3], 0, q[3] - a[i + 2] - a[i + 5])
			best = math.min(best, math.sqrt(dx * dx + dy * dy + dz * dz))
		end
		check(best < 4, ("%s %s is %.1f studs inside the rock"):format(s, what, best))
	end
	for _, w in ipairs(cfg.works or {}) do
		if w.ask then near(w.ask, w.id) end
		if w.near and not (w.id == "oldfall" or w.id == "plug") then near(w.near, w.id .. " near") end
		for _, n in ipairs(w.pieces) do
			if n:sub(1, 1) == "@" then check(rec.data.groups[n:sub(2)] and #rec.data.groups[n:sub(2)] > 0, s .. " group " .. n) else check(rec.pieces[n], s .. " piece " .. n) end
		end
	end
	for name, r in pairs(cfg.rides or {}) do
		local way = rec.data.rides[name]
		check(way and rec.pieces[way.piece], s .. " ride " .. name)
		for stop in pairs(way.stops) do check(r.stops[stop], s .. " stop " .. stop) end
		for stop in pairs(r.stops) do check(way.stops[stop], s .. " stop " .. stop) end
	end
end
check(VEINS > 80, "veins " .. VEINS)

-- a player who may do everything
local flags = {}
local level, tier, got = 99, 6, {}
local S = {
	data = function() return { book = { flags = flags } } end, level = function() return level end, notify = function(_, t) SAID = t end, save = function() end,
	findPickaxe = function() return tier > 0 and { pick = { tier = tier } } or nil end, add = function(_, id, n) got[id] = (got[id] or 0) + n return 0 end,
}
local me = Instance.new("Player") me.Name = "Test"
local char, root, hum = Instance.new("Model"), Instance.new("Part"), Instance.new("Humanoid") hum.FloorMaterial = Enum.Material.Air hum.Health = 100 hum.HipHeight, hum.WalkSpeed, hum.MoveDirection = 2, 16, Vector3.zero
root.Parent = char hum.Health = 100 hum.Parent = char char.PrimaryPart = root me.Character = char
PLAYERS = { me }
local M = require(SSS.MineWorks)
M.start(S)
local function ask(site, thing, text)
	local list = {}
	for _, d in ipairs(P.records[site].model:GetDescendants()) do
		if d.ClassName == "ProximityPrompt" and d.ObjectText == thing and (not text or d.ActionText == text) then table.insert(list, d) end
	end
	return list
end
local function press(a) local p = a.Parent local at = p.ClassName == "Attachment" and p.WorldPosition or p.CFrame.p char:PivotTo(CFrame.new(at)) RUN(0.7) a.Triggered:Fire(me) RUN(0.1) end
local function away() char:PivotTo(CFrame.new(0, 5000, 0)) end

-- every work opens, moves its pieces, and shuts again when nobody is near
for _, s in ipairs(SITES) do
	for _, w in ipairs(G.Mines[s].works or {}) do
		if w.ask then
			local a = ask(s, w.thing)[1]
			check(a, s .. " " .. w.id .. " has a button")
			level, tier = 0, 0
			if w.need then press(a) check(M.state(s, w.id) == false, s .. " " .. w.id .. " refuses a beginner") end
			level, tier = 99, 6
			press(a) check(M.state(s, w.id) == true, s .. " " .. w.id .. " opens")
			RUN(9) away() RUN((w.open or 0) + 20)
			check(M.state(s, w.id) == not w.open or not M.state(s, w.id), s .. " " .. w.id .. " shuts")
		end
	end
end
check(got.Ore_Emerald == 2 and got.Ore_Ruby == 3, "gifts") press(ask("EmeraldCave", "The one that woke")[1]) check(got.Ore_Emerald == 2, "gift only once: " .. tostring(SAID))
-- shortcuts: closed from the near side for a stranger
flags = {}
for _, q in ipairs({ { "LeadCave", "Old fall", "oldfall" }, { "CoalCave", "Iron grate", "grate" }, { "AmethystCave", "Daylight behind the stone", "plug" } }) do
	local a = ask(q[1], q[2])
	press(a[2]) check(not M.state(q[1], q[3]), q[3] .. " shut from this side") press(a[1]) check(M.state(q[1], q[3]), q[3] .. " opens from behind") away() RUN(400) check(not M.state(q[1], q[3]), q[3] .. " shut again") press(a[2]) check(M.state(q[1], q[3]), q[3] .. " now from both sides")
	away() RUN(400)
end
-- rides
local function ride(site, id) for _, d in ipairs(P.records[site].model:GetDescendants()) do if d:GetAttribute("Ride") == id then return d end end end
local function where(site, id) local f = ride(site, id).PrimaryPart return P.records[site].origin:PointToObjectSpace(f.CFrame.p) end
flags = {}
local down = ask("CoalCave", "The lift", "Down")[1]
for i, y in ipairs({ -38, -190 }) do press(down) RUN(25) check(math.abs(where("CoalCave", "cage").Y - y) < 0.6, "cage at " .. y .. " is " .. where("CoalCave", "cage").Y) end
press(down) RUN(25) check(math.abs(where("CoalCave", "cage").Y + 190) < 0.6, "the workings are boarded up: " .. tostring(SAID))
for _, a in ipairs(ask("CoalCave", "The lift", "Call it")) do if a.Parent.CFrame.Y - P.records.CoalCave.origin.Y < -240 then press(a) RUN(15) end end
check(math.abs(where("CoalCave", "cage").Y + 250) < 0.6, "called from the workings")
check(not M.state("CoalCave", "boards"), "the boards stay barred for an empty lift") press(ask("CoalCave", "Boarded up door")[1]) check(M.state("CoalCave", "boards"), "the bar is lifted")
press(ask("CoalCave", "The lift", "Up")[1]) RUN(20) check(flags.mine_CoalCave_cage, "lift remembered") press(down) RUN(20) check(math.abs(where("CoalCave", "cage").Y + 250) < 0.6, "now it stops there")
check(ride("CoalCave", "cage").PrimaryPart ~= nil and M.state("CoalCave", "boards"), "the door stands open at the workings")
press(ask("HearthholmDelve", "Ore bucket", "Down")[1]) RUN(12) check(math.abs(where("HearthholmDelve", "bucket").Y) < 6, "bucket tied: " .. tostring(SAID))
local calls = ask("HearthholmDelve", "Ore bucket", "Call it") for _, a in ipairs(calls) do if a.Parent.CFrame.Y - P.records.HearthholmDelve.origin.Y < -30 then press(a) RUN(12) end end
check(where("HearthholmDelve", "bucket").Y < -55, "bucket below") press(ask("HearthholmDelve", "Ore bucket", "Up")[1]) RUN(12) check(where("HearthholmDelve", "bucket").Y > -6 and flags.mine_HearthholmDelve_bucket, "bucket up with me")
for _ = 1, 3 do press(ask("RubyCave", "Crane", "On")[1] or ask("RubyCave", "Crane", "Down")[1]) RUN(45) end
check(where("RubyCave", "crane").Y < 2, "crane at the foot, " .. where("RubyCave", "crane").Y)
-- the stone that answers
local am = P.records.AmethystCave
local notes = ask("AmethystCave", "Crystal")
check(#notes == 15, "15 notes")
local s2 = am.data.steps.Step02
local top = am.origin * Vector3.new(s2[1], s2[2] + s2[5] / 2 + 3, s2[3])
local function step() for _, p in ipairs(am.model:GetDescendants()) do if p:IsA("BasePart") and p.Name == "Step02_01" then return p.CFrame.Y end end end
local rest = step() me:SetAttribute("InCave", "AmethystCave")
press(notes[2]) char:PivotTo(CFrame.new(top)) RUN(4) check(math.abs(step() - rest) < 0.01, "a step that was asked carries") RUN(45) check(step() < rest - 5, "a step that was not asked sinks") away() RUN(8) check(math.abs(step() - rest) < 0.01, "and comes back")
press(notes[8]) check(M.state("AmethystCave", "bridge"), "the great crystal leans") press(ask("AmethystCave", "The closed heart")[1])
local tune = SENT[3] or SENT[2]
check(type(tune) == "table" and #tune == 7, "a tune is given") for _, k in ipairs(tune) do press(notes[8 + k]) end
check(M.state("AmethystCave", "heart") and got.Ore_Amethyst == 3, "the heart opens")
-- who is inside
char:PivotTo(P.records.LeadCave.origin * CFrame.new(90, -3, 0)) RUN(1) check(me:GetAttribute("InCave") == "LeadCave", "inside under the hill")
char:PivotTo(P.records.LeadCave.origin * CFrame.new(90, 70, 0)) RUN(1) check(me:GetAttribute("InCave") == nil and me:GetAttribute("NearMine") == "LeadCave", "not inside on top of it")
-- the player's side: walk into each mine, work it, look at the light, walk out
PL.LocalPlayer = me
local ev = mines:WaitForChild("MineEvent")
local RSv = game:GetService("RunService")
EVERY = function() for _, f in ipairs(table.clone(RSv.PreSimulation.list)) do f(1 / 60) end end
module("MineView", RS)
away() RUN(2)
task.spawn(MODS.MineView)
local L = game:GetService("Lighting")
for _, q in ipairs({ 0, 3 }) do
	me:SetAttribute("Quality", q)
	for _, s in ipairs(SITES) do
		local rec = P.records[s]
		local w = rec.data.way[#rec.data.way]
		char:PivotTo(rec.origin * CFrame.new(w[1], w[2] + 3, w[3])) RUN(3)
		check(L.Brightness < 0.4 and L:GetAttribute("SkyOverride"), s .. " is dark inside " .. L.Brightness)
		local lit = 0 for _, d in ipairs(workspace.CurrentCamera:GetDescendants()) do if d.ClassName == "PointLight" and d.Name == "PointLight" and d.Enabled ~= false and d.Brightness > 0 then lit += 1 end end
		check(lit <= G.Light.Pool[q] + 2, s .. " lamps " .. lit)
		for _, k in ipairs(G.Mines[s].works or {}) do M.force(s, k.id, true) RUN(0.8) end
		for _, d in ipairs(rec.model:GetDescendants()) do if d:GetAttribute("Ride") then press(d.PrimaryPart:FindFirstChild("Attachment") and ask(s, G.Mines[s].rides[d:GetAttribute("Ride")].thing, "Up")[1] or ask(s, "Crane")[1]) RUN(2) end end
		RUN(6)
	end
end
for i = 1, 15 do ev.OnClientEvent:Fire("Note", "AmethystCave", i, true) end ev.OnClientEvent:Fire("Tune", { 1, 2, 3 }) RUN(3)
char:PivotTo(P.records.CoalCave.origin * CFrame.new(60, -392, 0)) RUN(3) check(BOUND, "the lamp can be put out in the Quiet") do local n = 0 for _, m in pairs(KEPT) do n += 1 check(m == P.records.CoalCave.model, "only the mine one is in stays loaded") end check(n == 1, "the mine one is in stays loaded") end local before = L.ExposureCompensation
BOUND("MineLamp", Enum.UserInputState.Begin) RUN(9) check(L.ExposureCompensation > before + 1, "eyes learn the dark") away() RUN(3)
check(math.abs(L.Brightness - 2) < 1e-6 and L:GetAttribute("SkyOverride") == nil and L.ExposureCompensation == 0, "the sky gets its light back")
check(#workspace.CurrentCamera:GetChildren() == 0, "nothing left behind")
EVERY = nil
check(not FAILED, "no script error")
local hook = SS:FindFirstChild("MineAdmin") check(#hook.OnInvoke(nil, "list", {}).list == #SITES, "F2 list") check(hook.OnInvoke(me, "go", { site = "RubyCave", deep = true }).ok, "F2 go") check(hook.OnInvoke(me, "work", { site = "RubyCave", id = "great", open = true }).ok and M.state("RubyCave", "great"), "F2 work")
-- the ways down: none without a mouth or under the end of the world, both with
local J = require(SSS.MineJoins)
workspace.FallenPartsDestroyHeight = -500
for _, line in ipairs(J.build()) do check(line:find("waits until"), "a mine in the grid has no way down: " .. line) end
G.Places.HearthholmDelve, G.Places.CoalCave = { -5600, 60, 5000, 2 }, { -12000, 300, -2800, 0 }
check(P.build({ id = "CoalCave" }, W, nil, { NextNumber = function() return 0.4 end }), "coal under its mouth") G.Places.CoalCave[2] = -100
check(P.build({ id = "CoalCave" }, W, nil, { NextNumber = function() return 0.4 end }) == nil, "too deep for the end of the world: not built") FAILED = false
P.build({ id = "HearthholmDelve" }, W, nil, { NextNumber = function() return 0.4 end })
for _, line in ipairs(J.build()) do check(line:find("FallenPartsDestroyHeight") or line:find("waits until") or not line:find("Stair") and not line:find("Gallery"), "no way down yet: " .. line) end
workspace.FallenPartsDestroyHeight = -9000
for _, line in ipairs(J.build()) do check(line:find("stands") or line:find("waits until"), line) end
EVERY = function() for _, f in ipairs(table.clone(RSv.PreSimulation.list)) do f(1 / 60) end end
for id, join in pairs(P.joins) do
	if join.to then continue end
	local cfg, data = G.Joins[id], join.data
	local rec = P.records[join.mine]
	local seam = join.copies.A * CFrame.new(0, 2, 0)
	local q = rec.origin:PointToObjectSpace((join.copies.A * CFrame.new(-3, 2, 0)).p)
	check(R.inside(rec.data.air, q.X, q.Y, q.Z), id .. " begins where the mine ends")
	local last = data.path[#data.path]
	local e = join.copies.B * Vector3.new(last[1], last[2], last[3]) check((e - Vector3.new(cfg.sea[1], cfg.sea[2], cfg.sea[3])).Magnitude < 0.01, id .. " comes out at the sea")
	if cfg.seaTurn then local d = join.copies.B * CFrame.new(1, 0, 0) check((d.p - join.copies.B.p).Z > 0.99, id .. " comes out walking south") end
	-- walk it: mine, way, unseen change in the middle, sea; the light may never jump
	me:SetAttribute("UnderSea", nil) char:SetAttribute("Below", nil)
	local w = rec.data.way[1] away() RUN(4)
	char:PivotTo(join.copies.A * CFrame.new(-8, 3, 0)) RUN(5)
	check(me:GetAttribute("NearMine") == join.mine and L.Brightness < 0.02, id .. " dark before the way " .. L.Brightness)
	local before, worst, side = L.Ambient, 0, "A"
	for i, p in ipairs(data.path) do
		if i == math.floor(#data.path / 2) then side = "B" me:SetAttribute("UnderSea", true) end
		char:PivotTo(join.copies[side] * CFrame.new(p[1], p[2] + 3, p[3]))
		for _ = 1, 6 do
			RUN(0.1) worst = math.max(worst, math.abs(L.Ambient[1] - before[1]), math.abs(L.Ambient[2] - before[2]), math.abs(L.Ambient[3] - before[3])) before = L.Ambient
			check(L.Brightness < 0.02, id .. " no daylight on the way " .. L.Brightness)
		end
	end
	check(worst < 5, id .. " light changes slowly, at most " .. worst) check(me:GetAttribute("InCave") == id and char:GetAttribute("Below") == "Way", id .. " knows its walker")
	char:PivotTo(CFrame.new(cfg.sea[1], cfg.sea[2] - 20, cfg.sea[3] + 200)) RUN(2)
	check(me:GetAttribute("NearMine") == nil and me:GetAttribute("InCave") == "Below" and L.Brightness < 0.02, id .. " out at the sea, no flash of day " .. tostring(me:GetAttribute("InCave")))
	away() me:SetAttribute("UnderSea", nil) RUN(3)
	check(me:GetAttribute("InCave") == nil and math.abs(L.Brightness - 2) < 1e-6 and L:GetAttribute("SkyOverride") == nil, id .. " the day comes back above " .. L.Brightness)
	check(hook.OnInvoke(me, "go", { site = id, deep = true }).ok and char:GetAttribute("Below"), "F2 go below " .. id)
end
check(next(P.joins) and REGISTERED.DrownedStair and REGISTERED.AxholmGallery, "both ways stand") check(not FAILED, "no script error in the ways")
-- the ways from mine to mine: every mine on its fitted place
do
	EVERY = nil
	local map = Instance.new("Folder") map.Name = "ElysiumMap" map.Parent = workspace
	local ground = Instance.new("Folder") ground.Name = "Ground" ground.Parent = map
	G.Places = {}
	for _, s in ipairs(SITES) do
		local cut = Instance.new("Folder") cut.Name = "Mine_" .. s cut.Parent = ground
		check(P.build({ id = s }, W, nil, { NextNumber = function() return 0.4 end }), s .. " on its fitted place")
	end
	MODS.MineWorks2 = MODS.MineWorks
	local M2 = require(module("MineWorks2", SSS)) -- a fresh one: it makes the ways and their works as on a new server
	M2.start(S)
	local between = {}
	for id, cfg in pairs(G.Joins) do check(P.joins[id], id .. " stands") if cfg.to then table.insert(between, id) end end
	check(#between == 5, "five ways between mines")
	local hook2 for _, c in ipairs(SS:GetChildren()) do if c.Name == "MineAdmin" then hook2 = c end end
	check(#hook2.OnInvoke(nil, "list", {}).list == #SITES + 7, "F2 lists the ways too")
	EVERY = function() for _, f in ipairs(table.clone(RSv.PreSimulation.list)) do f(1 / 60) end end
	local function box(cf, a) local lo, hi = R.bounds(a) local p, q = cf * Vector3.new(lo[1], lo[2], lo[3]), cf * Vector3.new(hi[1], hi[2], hi[3]) return p, q end
	for _, id in ipairs(between) do
		local join, cfg = P.joins[id], G.Joins[id] local data, path = join.data, join.path local last = path[#path]
		for side, mine in pairs({ A = cfg.mine, B = cfg.to.mine }) do
			local at, rec = join.copies[side], P.records[mine]
			local door = side == "A" and cfg.at or cfg.to.at
			local e = side == "A" and path[1] or last
			check((at * Vector3.new(e[1], e[2], e[3]) - rec.origin * Vector3.new(door[1], door[2], door[3])).Magnitude < 0.01, id .. side .. " at its doorway")
			check(at.X % 4 < 0.01 or at.X % 4 > 3.99, id .. side .. " on the grain of the water x " .. at.X) check(at.Z % 4 < 0.01 or at.Z % 4 > 3.99, id .. side .. " z " .. at.Z)
			-- its hall touches no hall of any mine or other way, except at the doorway
			local a, hits = data.air, 0
			for i = 1, #a, 6 do
				if side == "A" and a[i] < 2 or side == "B" and a[i] + a[i + 3] > last[1] - 2 then continue end
				local p = at * Vector3.new(a[i] + a[i + 3] / 2, a[i + 1] + a[i + 4] / 2, a[i + 2] + a[i + 5] / 2)
				for s, r in pairs(P.records) do local q = r.origin:PointToObjectSpace(p) if R.inside(r.data.air, q.X, q.Y, q.Z) then hits += 1 HIT = s print(id, side, math.floor(a[i]), math.floor(a[i+1]), math.floor(a[i+2]), a[i+3], a[i+4], a[i+5], 'mine at', math.floor(q.X), math.floor(q.Y), math.floor(q.Z)) end end
				for o, j in pairs(P.joins) do if o ~= id then for _, c in pairs(j.copies) do local q = c:PointToObjectSpace(p) if R.inside(j.data.air, q.X, q.Y, q.Z) then hits += 1 HIT = o end end end end
			end
			check(hits == 0, ("%s%s runs through %s (%d boxes)"):format(id, side, tostring(HIT), hits))
			for _, w in ipairs(cfg.works) do
				for _, n in ipairs(w.pieces) do check(join.recs[side].pieces[n], id .. " piece " .. n) end
				for _, q in ipairs({ w.ask, w.near }) do check(R.inside(data.air, q[1], q[2], q[3]), id .. " button in the open " .. w.id) end
			end
		end
		check(math.abs((join.copies.A.Y - join.copies.B.Y) % 4) < 0.02 or math.abs((join.copies.A.Y - join.copies.B.Y) % 4 - 4) < 0.02, id .. " water equally high in its cells " .. (join.copies.A.Y - join.copies.B.Y) % 4)
		-- the shortcut: a stranger opens it only from behind, both copies follow, later from everywhere, it shuts only when both are empty
		local w = cfg.works[1]
		local function prompts(side) local list = {} for _, d in ipairs(join.recs[side].model:GetDescendants()) do if d.ClassName == "ProximityPrompt" then table.insert(list, d) end end return list end
		local function use(side, s) -- stand s studs along the way and press what is nearest
			local x, y, z = R.along(path, 1, #path, s) local here = join.copies[side] * Vector3.new(x, y, z)
			local best, far = nil, 1e9 for _, a in ipairs(prompts(side)) do local d = (a.Parent.CFrame.p - here).Magnitude if d < far then best, far = a, d end end
			char:PivotTo(CFrame.new(here)) RUN(0.7) best.Triggered:Fire(me) RUN(0.1) return far
		end
		local function runs(side) return join.recs[side].model.Works[w.id]:GetAttribute("Open") end
		flags = {} level, tier = 1, 0
		local nearAt = w.near and R.nearestOn(path, w.near[1], w.near[2], w.near[3]) or w.beyond - 4
		local farAt = R.nearestOn(path, w.ask[1], w.ask[2], w.ask[3]) check(farAt > w.beyond, id .. " opener behind " .. farAt)
		local reach = use("A", nearAt) check(reach < G.Ask + 6, id .. " near button in reach " .. reach) check(not runs("A"), id .. " shut for a stranger: " .. tostring(SAID))
		reach = use("B", farAt) check(reach < G.Ask, id .. " far button in reach " .. reach) check(runs("A") and runs("B"), id .. " opens in both copies") check(flags["mine_" .. id .. "_" .. w.id], id .. " remembered")
		local poses = data.poses[w.pieces[1]] local e = poses[#poses]
		RUN(w.water and 30 or 6)
		for side, rec in pairs(join.recs) do check(w.solid == "never" or (rec.pieces[w.pieces[1]].WorldPivot.p - rec.origin * Vector3.new(e[2], e[3], e[4])).Magnitude < 0.01, id .. side .. " stands open") if w.water then check(rec.model:GetAttribute("Water1") == data.water[1].dry, id .. side .. " is dry") end if w.climb then for _, t in ipairs(rec.model.Ladders:GetChildren()) do check(t.CanCollide, id .. " ladder carries") end end end
		RUN(w.open + 20) check(runs("A"), id .. " waits for the one who stands there") away() RUN(8) check(not runs("A") and not runs("B"), id .. " shuts in both") RUN(w.water and 30 or 6)
		if w.climb then check(not join.recs.A.model.Ladders:GetChildren()[1].CanCollide, id .. " ladder is up again") end if w.water then check(join.recs.B.model:GetAttribute("Water1") == data.water[1].level, id .. " full again") end
		use("A", nearAt) check(runs("B"), id .. " now from this side too") away() RUN(w.open + 40) level, tier = 99, 6
		-- walk through: one mine, its doorway, the way, the unseen change, the other doorway, the other mine, and back; the light never jumps
		for _, back in ipairs({ false, true }) do
			me:SetAttribute("UnderSea", nil) char:SetAttribute("Below", nil)
			local from, to = back and cfg.to.mine or cfg.mine, back and cfg.mine or cfg.to.mine
			local pts = {}
			for i = 1, 5 do table.insert(pts, join.copies.A * CFrame.new(-18 + i * 3, 3, 0)) end
			for i, p in ipairs(path) do table.insert(pts, join.copies[i < #path / 2 and "A" or "B"] * CFrame.new(p[1], p[2] + 3, p[3])) end
			for i = 1, 5 do table.insert(pts, join.copies.B * CFrame.new(last[1] + i * 3, last[2] + 3, last[3])) end
			if back then local o = {} for i = #pts, 1, -1 do table.insert(o, pts[i]) end pts = o end
			away() RUN(4) char:PivotTo(pts[1]) RUN(6)
			check(me:GetAttribute("InCave") == from, id .. " starts in " .. from .. ", is " .. tostring(me:GetAttribute("InCave")))
			local before, exp, worst, jump = L.Ambient, L.ExposureCompensation, 0, 0
			for _, c in ipairs(pts) do
				char:PivotTo(c)
				for _ = 1, 6 do
					RUN(0.1) worst = math.max(worst, math.abs(L.Ambient[1] - before[1]), math.abs(L.Ambient[2] - before[2]), math.abs(L.Ambient[3] - before[3])) jump = math.max(jump, math.abs(L.ExposureCompensation - exp)) before, exp = L.Ambient, L.ExposureCompensation
					check(L.Brightness < 0.5, id .. " no daylight " .. L.Brightness) check(me:GetAttribute("InCave") ~= nil, id .. " always under a roof")
				end
			end
			RUN(3) check(me:GetAttribute("InCave") == to, id .. " ends in " .. to) check(worst < 9 and jump < 0.08, ("%s light changes slowly, at most %.1f and %.3f"):format(id, worst, jump)) check(char:GetAttribute("Below") == nil, id .. " is not the sea's")
		end
		check(hook2.OnInvoke(me, "go", { site = id, deep = true }).ok and char:GetAttribute("Below") == nil, "F2 go " .. id) check(hook2.OnInvoke(me, "work", { site = id, id = w.id, open = true }).ok and runs("B"), "F2 work " .. id)
		RUN(1) check(hook2.OnInvoke(me, "forget", { site = id }).ok and not next(flags), "F2 forget " .. id) away() RUN(3)
	end
	check(not FAILED, "no script error between the mines")
	EVERY = nil map.Parent = nil
end
-- falling out of the world
do
	local F = require(SSS.FallRescue) local root = char.PrimaryPart local human = char:FindFirstChildOfClass("Humanoid")
	local n = F.count local ground = nil
	rawset(workspace, "Raycast", function() return ground end)
	local function at(x, y, v, floor) root.AssemblyLinearVelocity = Vector3.new(0, v, 0) human.FloorMaterial = floor char:PivotTo(CFrame.new(x, y, 0)) RUN(0.6) end
	local air, grass = Enum.Material.Air, Enum.Material.Grass
	at(0, 100, 0, grass) at(20, 100, 0, grass)
	at(24, -40, -200, air) check(F.count == n + 1 and math.abs(root.Position.Y - 104) < 0.1 and math.abs(root.Position.X) < 0.1, "brought back to firm ground " .. table.concat({ root.Position.X, root.Position.Y, F.count - n }, " "))
	at(0, 100, 0, grass) ground = {} at(4, -40, -200, air) check(F.count == n + 1, "a real drop is left alone")
	ground = nil at(4, -300, -30, air) check(F.count == n + 1, "a diver is left alone")
	at(4, 40, -200, air) check(F.count == n + 1, "a short fall is left alone")
	human.Health = 0 at(4, -400, -300, air) check(F.count == n + 1, "the dead stay") human.Health = 100
end
FAILED = false
print(("%d checks, %d failed"):format(good + bad, bad))
