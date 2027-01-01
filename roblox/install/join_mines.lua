-- Elysium mines: the five ways between the mines (made by mines/build_joins.py). Run in Studio, Edit mode, playtest file only.
-- Before: import the six glb files of studio-turn-joins with the 3D Importer (scale 1, "Import only as a model" on) and put the models,
--   named like their files (ShieldPool, RedCistern, RootWater, NeedleLake, BucketWell, MineOpenings), into ServerStorage.MineImport.
-- MODE "check" changes nothing and says what would stand in the way; "install" checks first and stops at any fault; "undo" puts everything back.
local MODE = "check"
local PATCHES = { -- script, old text, new text
	{ "ReplicatedStorage.Mines.MineConfig", [==[
-- One stands as soon as its mine has a mouth on the map, the Passage service is in and FallenPartsDestroyHeight is low enough.
G.Joins = {
]==], [==[
-- One stands as soon as its mine has a mouth on the map, the Passage service is in and FallenPartsDestroyHeight is low enough.
-- With `to` a way ends in another mine instead (the same numbers there: the turn looks out of that mine). Its works are as in G.Mines,
-- with `beyond`: studs along the way after which a player stands on the far side, from where a shortcut is opened for the first time;
-- climb: the way's ladders carry only while it is open.
G.Joins = {
]==] },
	{ "ReplicatedStorage.Mines.MineConfig", [==[
	AxholmGallery = { mine = "CoalCave", at = { 32, -192, 92 }, turn = -1, sea = { -12250, -2640, -2900 } },
}
]==], [==[
	AxholmGallery = { mine = "CoalCave", at = { 32, -192, 92 }, turn = -1, sea = { -12250, -2640, -2900 } },
	ShieldPool = { mine = "LeadCave", at = { 144, -16.05, 44 }, turn = 3, to = { mine = "EmeraldCave", at = { -12, -28.36, 0 }, turn = 2 }, works = {
		{ id = "gate", pieces = { "gate" }, solid = "shut", ask = { 55.6, -2.5, -4.2 }, beyond = 91, text = "Lift the gate", thing = "War gate", hold = 2, open = 300, saved = true },
	} },
	RedCistern = { mine = "EmeraldCave", at = { 116, -41.49, -4 }, turn = 0, to = { mine = "RubyCave", at = { -144, 19.05, -44 }, turn = 1 }, works = {
		{ id = "drain", pieces = { "wheel", "wheel2" }, solid = "never", ask = { 119.1, 4.1, -2.8 }, near = { 21.4, 3.6, -2.3 }, at = { 70.9, -3, 0.5 }, clear = 90, beyond = 114, text = "Turn the wheel", thing = "Cistern wheel", hold = 3, open = 420, water = true, saved = true },
	} },
	RootWater = { mine = "AmethystCave", at = { 176, 31.79, -16 }, turn = 1, to = { mine = "SapphireCave", at = { 168, -19.85, -20 }, turn = 1 }, works = {
		{ id = "raft", pieces = { "raft" }, solid = "moved", ask = { 82.2, -2, -2.1 }, beyond = 122, text = "Let the raft fall", thing = "Raft on a rope", hold = 1.5, open = 300, saved = true },
	} },
	NeedleLake = { mine = "CoalCave", at = { 48, -249.6, -64 }, turn = 1, to = { mine = "LeadCave", at = { 180, -7.97, 4 }, turn = 0 }, works = {
		{ id = "sluice", pieces = { "board" }, solid = "shut", ask = { 87.7, -1.6, -25.1 }, beyond = 147, text = "Pull up the board", thing = "Sluice in the dam", hold = 2, open = 300, saved = true },
	} },
	BucketWell = { mine = "HearthholmDelve", at = { 60, -21.47, -20 }, turn = 1, to = { mine = "AmethystCave", at = { -60, 4.96, 36 }, turn = 2 }, works = {
		{ id = "ladder", pieces = { "ladder" }, solid = "open", climb = true, ask = { 52, -27, 25.4 }, near = { 39, 3, 25.2 }, beyond = 68, text = "Let the ladder down", thing = "Rope ladder", hold = 1.5, open = 300, saved = true },
	} },
}
]==] },
	{ "ReplicatedStorage.Mines.MineConfig", [==[
	Keep = 26, -- studs into the way in which the mine behind you stays awake: until the first corner hides it
	Under = -1000, -- below this height nothing is a mine any more, it is the sea's
]==], [==[
	Keep = 26, -- studs into the way in which the mine behind you stays awake: until the first corner hides it
	Sleeve = 15, -- studs of hewn doorway between a mine's hall and the start of a way to another mine: they belong to the mine
	Width = 20, -- half the breadth of the halls on the ways between mines: so far from the middle line the Passage service still counts people
	Under = -1000, -- below this height nothing is a mine any more, it is the sea's
]==] },
	{ "ServerScriptService.MinePlace", [==[
-- Public: has(site), build(site, W, atPos?, rng) -> record?, watch(), siteAt(pos) -> in, near; records, joins
]==], [==[
-- Public: has(site), build(site, W, atPos?, rng) -> record?, watch(), siteAt(pos) -> in, near, ladders(list, origin) -> Folder; records, joins
]==] },
	{ "ServerScriptService.MinePlace", [==[
function P.water(rec: Record, basin: any, low: number, high: number, wet: boolean)
]==], [==[
function P.water(rec: any, basin: any, low: number, high: number, wet: boolean)
]==] },
	{ "ServerScriptService.MinePlace", [==[
	end
end
]==], [==[
	end
end

-- ropes and rungs are climbed on hidden trusses
function P.ladders(list: { { number } }, origin: CFrame): Folder
	local ladders = Instance.new("Folder")
	ladders.Name = "Ladders"
	for _, c in ipairs(list) do
		local t = Instance.new("TrussPart")
		local h = math.max(2, math.floor(c[4] / 2) * 2)
		t.Size = Vector3.new(2, h, 2)
		t.CFrame = origin * CFrame.new(c[1], c[2] + h / 2, c[3])
		t.Anchored, t.Transparency, t.CastShadow = true, 1, false
		t.Parent = ladders
	end
	return ladders
end
]==] },
	{ "ServerScriptService.MinePlace", [==[
	-- ropes and rungs are climbed on hidden trusses
	local ladders = Instance.new("Folder")
	ladders.Name = "Ladders"
	for _, c in ipairs(data.climb) do
		local t = Instance.new("TrussPart")
		local h = math.max(2, math.floor(c[4] / 2) * 2)
		t.Size = Vector3.new(2, h, 2)
		t.CFrame = o * CFrame.new(c[1], c[2] + h / 2, c[3])
		t.Anchored, t.Transparency, t.CastShadow = true, 1, false
		t.Parent = ladders
	end
	ladders.Parent = model
]==], [==[
	P.ladders(data.climb, o).Parent = model
]==] },
	{ "ServerScriptService.MinePlace", [==[
				if side == "A" and R.nearestOn(join.path, q.X, q.Y, q.Z) < G.Join.Keep then return join.mine, join.mine end
				return id, id
			end
]==], [==[
				local s = R.nearestOn(join.path, q.X, q.Y, q.Z)
				if side == "A" and s < G.Join.Keep then return join.mine, join.mine end
				if join.to and side == "B" and s > join.length - G.Join.Keep then return join.to, join.to end
				return id, id
			elseif join.to then -- the hewn doorway before it
				local far = join.path[#join.path]
				local x, y, z = q.X, q.Y, q.Z
				if side == "B" then x, y, z = far[1] - q.X, q.Y - far[2], q.Z - far[3] end
				if x > -G.Join.Sleeve and x <= 0 and y > -1.5 and y < 11 and math.abs(z) < 6 then
					local mine = side == "A" and join.mine or join.to
					return mine, mine
				end
			end
]==] },
	{ "ServerScriptService.MinePlace", [==[
						if (G.Joins[id] or root.Position.Y < -300) and not char:GetAttribute("Below") then char:SetAttribute("Below", "Way") end
						if root.Position.Y > -200 and not G.Joins[id] and char:GetAttribute("Below") then char:SetAttribute("Below", nil) end
]==], [==[
						local sea = G.Joins[id] and G.Joins[id].sea
						if (sea or root.Position.Y < -300) and not char:GetAttribute("Below") then char:SetAttribute("Below", "Way") end
						if root.Position.Y > -200 and not sea and char:GetAttribute("Below") then char:SetAttribute("Below", nil) end
]==] },
	{ "ServerScriptService.MineJoins", [==[
-- Purpose: the ways from the mines down to the sea below. Each is one bend that stands twice, at the mine (A) and at the sea (B);
]==], [==[
-- Purpose: the ways from the mines down to the sea below and from one mine to another. Each is one bend that stands twice, at the mine (A) and at its other end (B);
]==] },
	{ "ServerScriptService.MineJoins", [==[
local function copy(id: string, side: string, at: CFrame, data: any): Model
]==], [==[
local function copy(id: string, side: string, at: CFrame, data: any): (Model, { [string]: Model })
]==] },
	{ "ServerScriptService.MineJoins", [==[
	line.Parent = model
	-- the end nobody ever reaches in this copy is shut
]==], [==[
	line.Parent = model
	local pieces: { [string]: Model } = {}
	local box = model:FindFirstChild("Pieces")
	for _, p in ipairs(box and box:GetChildren() or {}) do
		local poses = data.poses[p.Name]
		if p:IsA("Model") and poses then
			p:PivotTo(at * P.cframe(poses[1]))
			pieces[p.Name] = p
		end
	end
	if #data.climb > 0 then P.ladders(data.climb, at).Parent = model end
	-- the end nobody ever reaches in this copy is shut
]==] },
	{ "ServerScriptService.MineJoins", [==[
	local lamp = G.Light.Lamp
	for i, l in ipairs(data.lamps) do
]==], [==[
	local lamp = G.Light.Lamp
	local glass = Color3.fromRGB(lamp.colour[1], lamp.colour[2], lamp.colour[3])
	for i, l in ipairs(data.lamps) do
]==] },
	{ "ServerScriptService.MineJoins", [==[
		g.Shape, g.Material, g.Color, g.Transparency = Enum.PartType.Cylinder, Enum.Material.Neon, Color3.fromRGB(lamp.colour[1], lamp.colour[2], lamp.colour[3]), 0
]==], [==[
		g.Shape, g.Material, g.Color, g.Transparency = Enum.PartType.Cylinder, Enum.Material.Neon, l[5] and Color3.fromRGB(l[5][1], l[5][2], l[5][3]) or glass, l[5] and 1 or 0 -- with a colour of its own it comes out of stone or mushrooms, without a lamp
]==] },
	{ "ServerScriptService.MineJoins", [==[
	return model
]==], [==[
	return model, pieces
]==] },
	{ "ServerScriptService.MineJoins", [==[
	local data = require((folder :: any).Data[id]) :: any
	local a = rec.origin * CFrame.new(join.at[1], join.at[2], join.at[3]) * CFrame.Angles(0, join.turn * math.pi / 2, 0)
]==], [==[
	local data = require((folder :: any).Data[id]) :: any
	local to = join.to
	local other = to and P.records[to.mine]
	if to and not (other and other.under) then return id .. ": waits until " .. to.mine .. " has its mouth on the map" end
	local a = rec.origin * CFrame.new(join.at[1], join.at[2], join.at[3]) * CFrame.Angles(0, join.turn * math.pi / 2, 0)
]==] },
	{ "ServerScriptService.MineJoins", [==[
	local b = CFrame.new(join.sea[1], join.sea[2], join.sea[3]) * (join.seaTurn and CFrame.Angles(0, join.seaTurn * math.pi / 2, 0) or a.Rotation) * CFrame.new(-last[1], -last[2], -last[3])
]==], [==[
	local out: CFrame -- where the way comes out, looking on
	if to then
		out = other.origin * CFrame.new(to.at[1], to.at[2], to.at[3]) * CFrame.Angles(0, (to.turn + 2) * math.pi / 2, 0)
	else
		out = CFrame.new(join.sea[1], join.sea[2], join.sea[3]) * (join.seaTurn and CFrame.Angles(0, join.seaTurn * math.pi / 2, 0) or a.Rotation)
	end
	local b = out * CFrame.new(-last[1], -last[2], -last[3])
]==] },
	{ "ServerScriptService.MineJoins", [==[
	home.Name = id
	for side, at in pairs({ A = a, B = b }) do
]==], [==[
	home.Name = id
	local recs = {}
	for side, at in pairs({ A = a, B = b }) do
]==] },
	{ "ServerScriptService.MineJoins", [==[
		copy(id, side, at, data).Parent = home
]==], [==[
		local model, pieces = copy(id, side, at, data)
		recs[side] = { site = id, data = data, model = model, origin = at, pieces = pieces }
		for _, basin in ipairs(data.water) do P.water(recs[side], basin, -1e4, basin.level, true) end
		model.Parent = home
]==] },
	{ "ServerScriptService.MineJoins", [==[
	local ok = (require(service) :: any).register(id, home, { kind = "Bend" })
]==], [==[
	local ok = (require(service) :: any).register(id, home, { kind = "Bend", width = to and G.Join.Width or nil })
]==] },
	{ "ServerScriptService.MineJoins", [==[
	P.joins[id] = { mine = join.mine, data = data, path = data.path, length = R.pathLength(data.path, 1, #data.path), copies = { A = a, B = b } }
]==], [==[
	P.joins[id] = { mine = join.mine, to = to and to.mine, recs = recs, data = data, path = data.path, length = R.pathLength(data.path, 1, #data.path), copies = { A = a, B = b } }
]==] },
	{ "ServerScriptService.MineWorks", [==[
	open: boolean, busy: boolean, turn: number, solids: { BasePart },
]==], [==[
	open: boolean, busy: boolean, turn: number, solids: { BasePart }, center: Vector3,
	twin: Running?, -- the same thing in the other copy of a way between two mines: both always do the same
]==] },
	{ "ServerScriptService.MineWorks", [==[
local function nobodyNear(at: Vector3): boolean
]==], [==[
local function nobodyNear(at: Vector3, clear: number?): boolean
]==] },
	{ "ServerScriptService.MineWorks", [==[
		if root and (root.Position - at).Magnitude < G.Clear then return false end
]==], [==[
		if root and (root.Position - at).Magnitude < (clear or G.Clear) then return false end
]==] },
	{ "ServerScriptService.MineWorks", [==[
local function move(run: Running, open: boolean)
]==], [==[
local function move(run: Running, open: boolean, led: boolean?)
	if run.twin and not led then move(run.twin, open, true) end
]==] },
	{ "ServerScriptService.MineWorks", [==[
	local w = run.work
	local center = run.rec.origin * CFrame.new(unpack((w.at or w.ask or run.rec.data.marks.heart or { 0, 0, 0 }) :: { number }))
	run.node:SetAttribute("At", workspace:GetServerTimeNow())
]==], [==[
	local w = run.work
	run.node:SetAttribute("At", workspace:GetServerTimeNow())
]==] },
	{ "ServerScriptService.MineWorks", [==[
				if root and (root.Position - center.Position).Magnitude < w.under and player.Character then player.Character:PivotTo(safe) end
]==], [==[
				if root and (root.Position - run.center).Magnitude < w.under and player.Character then player.Character:PivotTo(safe) end
]==] },
	{ "ServerScriptService.MineWorks", [==[
	if open and w.open then
]==], [==[
	if open and w.open and not led then
		local function free(): boolean return nobodyNear(run.center, w.clear) and (not run.twin or nobodyNear(run.twin.center, w.clear)) end
]==] },
	{ "ServerScriptService.MineWorks", [==[
			while run.turn == mine and not nobodyNear(center.Position) do task.wait(3) end
]==], [==[
			while run.turn == mine and not free() do task.wait(3) end
]==] },
	{ "ServerScriptService.MineWorks", [==[
	local run: Running = { rec = rec, work = w, node = node, pieces = names(rec, w.pieces), parts = {}, total = 0.6, open = false, busy = false, turn = 0, solids = {} }
]==], [==[
	local run: Running = { rec = rec, work = w, node = node, pieces = names(rec, w.pieces), parts = {}, total = 0.6, open = false, busy = false, turn = 0, solids = {},
		center = rec.origin * Vector3.new(unpack((w.at or w.ask or rec.data.marks.heart or { 0, 0, 0 }) :: { number })) }
]==] },
	{ "ServerScriptService.MineWorks", [==[
	if w.ask then
		local a, at = button(rec, w.ask, w.text, w.thing, w.hold)
		a.Triggered:Connect(function(player) if allowed(player, at) then use(run, player, "far") end end)
]==], [==[
	if w.climb then
		local trusses = rec.model:FindFirstChild("Ladders")
		for _, t in ipairs(trusses and trusses:GetChildren() or {}) do table.insert(run.solids, t) end
]==] },
	{ "ServerScriptService.MineWorks", [==[
	if w.near then
		local a, at = button(rec, w.near, w.text, w.thing, w.hold)
		a.Triggered:Connect(function(player) if allowed(player, at) then use(run, player, "near") end end)
]==], [==[
	for i, at in pairs({ w.ask, w.near }) do
		local a, pos = button(rec, at, w.text, w.thing, w.hold)
		a.Triggered:Connect(function(player)
			if not allowed(player, pos) then return end
			local side = i == 1 and "far" or "near"
			if w.beyond then -- on a way the buttons may be reached round a gate: what counts is where the player is
				local q = rec.origin:PointToObjectSpace((rootOf(player) :: BasePart).Position)
				side = R.nearestOn(rec.data.path, q.X, q.Y, q.Z) > w.beyond and "far" or "near"
			end
			use(run, player, side)
		end)
]==] },
	{ "ServerScriptService.MineWorks", [==[
		for id in pairs(P.joins) do table.insert(list, { id = id, name = (id:gsub("(%l)(%u)", "%1 %2")), works = {} }) end
]==], [==[
		for id in pairs(P.joins) do
			local w = {}
			for _, q in ipairs(G.Joins[id].works or {}) do table.insert(w, { id = q.id, name = (q.thing or q.id):lower() }) end
			table.insert(list, { id = id, name = (id:gsub("(%l)(%u)", "%1 %2")), works = w })
		end
]==] },
	{ "ServerScriptService.MineWorks", [==[
	if join and op == "go" and player and player.Character and rootOf(player) then -- "Go" is its mine's end, "Deep" the sea's end
]==], [==[
	if join and op == "go" and player and player.Character and rootOf(player) then -- "Go" is its mine's end, "Deep" the other one
]==] },
	{ "ServerScriptService.MineWorks", [==[
		if args.deep then player.Character:SetAttribute("Below", "Way") end
]==], [==[
		if args.deep and not join.to then player.Character:SetAttribute("Below", "Way") end
]==] },
	{ "ServerScriptService.MineWorks", [==[
	if not rec then return { ok = false, msg = "No such mine." } end
]==], [==[
	if not rec and not join then return { ok = false, msg = "No such mine." } end
]==] },
	{ "ServerScriptService.MineWorks", [==[
		for _, line in ipairs((require(joins) :: any).build()) do print("[Mines] " .. line) end
	end
]==], [==[
		for _, line in ipairs((require(joins) :: any).build()) do print("[Mines] " .. line) end
		for id, join in pairs(P.joins) do -- what people move on the ways stands twice and moves as one
			local ok, err = pcall(function()
				works[id] = {}
				for _, w in ipairs(G.Joins[id].works or {}) do
					local pair = {}
					for side, rec in pairs(join.recs) do
						local home = rec.model:FindFirstChild("Works") or Instance.new("Folder")
						home.Name = "Works"
						pair[side] = addWork(rec, w, home)
						home.Parent = rec.model
					end
					pair.A.twin, pair.B.twin = pair.B, pair.A
					works[id][w.id] = pair.A
				end
			end)
			if not ok then warn("[Mines] " .. id .. ": " .. tostring(err)) end
		end
	end
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
type Moving = { pieces: { any }, parts: { any }, started: number, open: boolean, total: number, grow: number? }
]==], [==[
type Moving = { origin: CFrame, pieces: { any }, parts: { any }, started: number, open: boolean, total: number, grow: number? }
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
	join: { path: any, length: number, from: { number } }?, -- a way to the sea below: its light turns into the sea's
]==], [==[
	join: { path: any, length: number, from: { number }, mine: string, goal: any, sea: boolean }?, -- a way to the sea below or to another mine: its light turns into that of the other end
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
local toSea = 0 -- on a way down: 0 at the mine, 1 at the sea
]==], [==[
local toSea = 0 -- on a way: 0 at its mine, 1 at the other end, the sea or another mine
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
	end
	return look
]==], [==[
	end
	look.outdoor = look.ambient
	return look
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
local SEA: any = nil
]==], [==[
-- a mine's light in the same words, as it is deep inside
local function litBy(mist: { number }, f: number): Color3
	return Color3.fromRGB(math.min(255, mist[1] * f), math.min(255, mist[2] * f), math.min(255, mist[3] * f))
end
local SHINE = 0.15
local function mineLook(site: string, mist: { number }): any
	local l = lightOf(site)
	return { ambient = litBy(mist, l.Ambient), outdoor = litBy(mist, l.Outdoor), exposure = l.Exposure, shine = SHINE, density = l.Density, haze = l.Haze, mist = litBy(mist, l.Air), far = litBy(mist, l.Air) }
end
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
	local s, L, k = saved, lightOf(v.site), depth
]==], [==[
	local s, L, k = saved, lightOf(v.join and v.join.mine or v.site), depth
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
	SEA = SEA or v.join and seaLook()
]==], [==[
	local goal = v.join and v.join.goal
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
		local c = Color3.fromRGB(math.min(255, mist[1] * f), math.min(255, mist[2] * f), math.min(255, mist[3] * f))
		return w > 0 and c:Lerp(SEA[key], w) or c
]==], [==[
		local c = litBy(mist, f)
		return w > 0 and c:Lerp(goal[key], w) or c
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
	local function mix(own: number, key: string): number return w > 0 and own + (SEA[key] - own) * w or own end
]==], [==[
	local function mix(own: number, key: string): number return w > 0 and own + (goal[key] - own) * w or own end
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
	Lighting.OutdoorAmbient = s.outdoor:Lerp(lit(L.Outdoor, "ambient"), k)
]==], [==[
	Lighting.OutdoorAmbient = s.outdoor:Lerp(lit(L.Outdoor, "outdoor"), k)
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
	Lighting.EnvironmentSpecularScale = s.specular + (mix(0.15, "shine") - s.specular) * k
]==], [==[
	Lighting.EnvironmentSpecularScale = s.specular + (mix(SHINE, "shine") - s.specular) * k
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
			local to = join.at
			if join.mine == v.site and (q - Vector3.new(to[1], to[2], to[3])).Magnitude < G.Join.Keep + 10 then return 1 end
]==], [==[
			local other = join.to
			local to = join.mine == v.site and join.at or other and other.mine == v.site and other.at
			if to and (q - Vector3.new(to[1], to[2], to[3])).Magnitude < G.Join.Keep + 10 then return 1 end
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
			piece.model:PivotTo(v.origin * cframe(piece.poses[a]):Lerp(cframe(piece.poses[b]), u))
]==], [==[
			piece.model:PivotTo(m.origin * cframe(piece.poses[a]):Lerp(cframe(piece.poses[b]), u))
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
	if not cfg then return end
]==], [==[
	local model = node.Parent and node.Parent.Parent -- the mine, or one of the two copies of a way
	if not (cfg and model and model:IsA("Model")) then return end
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
		local box = v.model:FindFirstChild("Pieces")
]==], [==[
		local box = model:FindFirstChild("Pieces")
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
			local model, poses = box and box:FindFirstChild(n), v.data.poses[n]
			if model and model:IsA("Model") and poses then
]==], [==[
			local piece, poses = box and box:FindFirstChild(n), v.data.poses[n]
			if piece and piece:IsA("Model") and poses then
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
					for _, p in ipairs(model:GetDescendants()) do
]==], [==[
					for _, p in ipairs(piece:GetDescendants()) do
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
				table.insert(pieces, { model = model, poses = poses, parts = parts })
]==], [==[
				table.insert(pieces, { model = piece, poses = poses, parts = parts })
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
		v.moving[node] = { pieces = pieces, parts = {}, started = node:GetAttribute("At") or workspace:GetServerTimeNow(), open = node:GetAttribute("Open") == true, total = total, grow = cfg.grow }
]==], [==[
		v.moving[node] = { origin = model:GetAttribute("Origin") or v.origin, pieces = pieces, parts = {}, started = node:GetAttribute("At") or workspace:GetServerTimeNow(), open = node:GetAttribute("Open") == true, total = total, grow = cfg.grow }
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
		h.Brightness += ((lampOut and 0 or G.Light.Hand.power * depth * (1 - toSea)) - h.Brightness) * 0.35 -- on the way down the sea's dark takes over
]==], [==[
		h.Brightness += ((lampOut and 0 or G.Light.Hand.power * depth * (1 - (view and view.join and view.join.sea and toSea or 0))) - h.Brightness) * 0.35 -- on the way down the sea's dark takes over
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
-- the copy of a way down in which the player stands
]==], [==[
-- the copy of a way in which the player stands
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[

local function openJoin(site: string)
]==], [==[

-- how far the light of the other end has come: 0 to 1
local function onTheWay(v: View): number
	local root, join = rootPart(), v.join
	if not (root and join) then return 0 end
	local q = v.origin:PointToObjectSpace(root.Position)
	local u = math.clamp((R.nearestOn(join.path, q.X, q.Y, q.Z) - G.Join.Keep) / (join.length - G.Join.Keep * 2), 0, 1)
	return u * u * (3 - 2 * u)
end

local function openJoin(site: string)
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
	if not (model and dataModule and from) then return end
	local data = require(dataModule) :: any
	local own = Instance.new("Folder")
	own.Name = "MineView"
]==], [==[
	if not (model and dataModule and from) then return end
	local data = require(dataModule) :: any
	local other = join.to and (folder :: any).Data:FindFirstChild(join.to.mine)
	local own = Instance.new("Folder")
	own.Name = "MineView"
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
	view = {
		site = site, data = { air = data.air, look = (require(from) :: any).look }, cfg = {}, model = model, origin = model:GetAttribute("Origin"), bin = {}, home = own,
]==], [==[
	local v: View = {
		site = site, data = { air = data.air, look = (require(from) :: any).look, poses = data.poses, groups = data.groups }, cfg = { works = join.works }, model = model, origin = model:GetAttribute("Origin"), bin = {}, home = own,
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
		join = { path = data.path, length = R.pathLength(data.path, 1, #data.path), from = data.path[1] },
	}
end
]==], [==[
		join = { path = data.path, length = R.pathLength(data.path, 1, #data.path), from = data.path[1], mine = join.mine, sea = other == nil,
			goal = other and mineLook(join.to.mine, (require(other) :: any).look.mist) or seaLook() },
	}
	view = v
	if not other then return end
	toSea = onTheWay(v) -- it may begin at either end
	local home = model.Parent :: Instance
	local function came(d: Instance)
		if view == v and d:IsA("Configuration") and d.Parent and d.Parent.Name == "Works" then watchWork(v, d) end
	end
	for _, d in ipairs(home:GetDescendants()) do came(d) end
	table.insert(v.bin, home.DescendantAdded:Connect(function(d) task.defer(came, d) end))
end
]==] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[
				local q = v.origin:PointToObjectSpace(root.Position)
				local u = math.clamp((R.nearestOn(v.join.path, q.X, q.Y, q.Z) - G.Join.Keep) / (v.join.length - G.Join.Keep * 2), 0, 1)
				goal = u * u * (3 - 2 * u)
]==], [==[
				goal = onTheWay(v)
]==] },
	{ "ReplicatedStorage.Diving.InnerWater", [==[
-- Dependencies: Sea; Mines.Data.<Site>.water; workspace.Mines.<Site> (attributes Origin, Water<n> = where basin n stands now, set by MineWorks); player attribute InCave.
]==], [==[
-- Dependencies: Sea; Mines.Data.<Site>.water; workspace.Mines.<Site> or the copies in workspace.Passages.<Site> (attributes Origin, Water<n> = where basin n stands now, set by MineWorks); player attribute InCave.
]==] },
	{ "ReplicatedStorage.Diving.InnerWater", [==[
	local model = all and all:FindFirstChild(site :: string)
	local origin = model and model:GetAttribute("Origin")
]==], [==[
	local model = all and all:FindFirstChild(site :: string)
	if not model then -- a way between two mines stands twice: the copy this place lies in is the near one
		local ways, far = workspace:FindFirstChild("Passages"), math.huge
		local way = ways and ways:FindFirstChild(site :: string)
		for _, copy in way and way:GetChildren() or {} do
			local at = copy:GetAttribute("Origin")
			local d = typeof(at) == "CFrame" and ((at :: CFrame).Position - p).Magnitude or math.huge
			if d < far then model, far = copy, d end
		end
	end
	local origin = model and model:GetAttribute("Origin")
]==] },
	{ "ReplicatedStorage.Mines.Data.LeadCave", [==[
at = { 174.204, -8.119, 2.456 }, face = { -0.839, 0.544 }]==], [==[
at = { 167.46, -8.74, 14 }, face = { -1, 0 }]==] },
	{ "ReplicatedStorage.Mines.Data.EmeraldCave", [==[
at = { -5.924, -28.647, 2.628 }, face = { 0.995, 0.099 }]==], [==[
at = { -3.59, -29.24, 7.5 }, face = { 1, 0 }]==] },
	{ "ReplicatedStorage.Mines.Data.HearthholmDelve", [==[
at = { 57.041, -21.605, -15.021 }, face = { 0.116, 0.993 }]==], [==[
at = { 36.56, -22.82, 14.5 }, face = { -0.383, 0.924 }]==] },
}
local DATA = {
	ShieldPool = [==[
-- ShieldPool: made by tools/mines/lua.py from the model, do not write here. Studs from the mouth, y up.
return {
	look = { stone = "MineRockWarm", tint = { 224, 228, 220 }, rock = { 128, 118, 108 }, floor = { 115, 106, 97 }, mist = { 22, 32, 26 }, timber = { 126, 102, 80 }, old = { 96, 88, 80 } },
	lamps = { { 13, 6.05, -3.746, 0.5 }, { 119, 6.74, 6.758, 0.5 }, { 48.7, -2.294, -30.05, 0.8 }, { 53.26, 3, -1.072, 0.6, { 126, 200, 130 } }, { 74.832, 0, 2.42, 0.4, { 126, 200, 130 } } },
	veins = {},
	day = {},
	marks = {  },
	steps = {  },
	climb = {},
	groups = {  },
	poses = { gate = { { 0, 52.874, 0, -8.06, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 1, 52.874, 3.65, -8.06, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 2, 52.874, 7.3, -8.06, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 3, 52.874, 10.95, -8.06, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 4, 52.874, 14.6, -8.06, 1, 0, 0, 0, 1, 0, 0, 0, 1 } } },
	rides = {  },
	mouth = { 0, 0, 0 },
	way = { { 0, 0, 0 }, { 9.031, 0, 0 }, { 19.046, 0, -0.213 }, { 22.891, -2.091, -8.577 }, { 23.253, -5.794, -17.601 }, { 26.333, -8.223, -26.525 }, { 36.277, -8.279, -27.126 }, { 45.308, -8.329, -27.178 }, { 52.195, -8.385, -21.775 }, { 52.69, -19, -11.752 }, { 53.142, -19, -2.732 }, { 59.21, -8.39, 3.54 }, { 69.244, -8.348, 3.463 }, { 79.181, -8.307, 2.806 }, { 82.269, -8.269, -5.092 }, { 82.757, -8.227, -15.115 }, { 86.56, -6.889, -23.54 }, { 95.56, -3.543, -23.872 }, { 105.595, 0.174, -23.922 }, { 111.707, 0.69, -17.717 }, { 112.072, 0.69, -8.693 }, { 112.958, 0.69, 1.239 }, { 121.965, 0.69, 4 }, { 132, 0.69, 4 } },
	water = { { level = -5, dry = {}, boxes = { 12, -8, -24, 52, 4, 4, 16, -8, -20, 12, 4, 12, 16, -12, -24, 48, 4, 4, 16, -12, -28, 44, 8, 4, 16, -8, -32, 44, 4, 4, 20, -12, -32, 40, 4, 4, 20, -8, -36, 36, 4, 4, 24, -12, -36, 28, 4, 4, 28, -8, -20, 4, 4, 8, 40, -20, -16, 20, 16, 20, 40, -16, -20, 24, 12, 4, 44, -20, 4, 8, 16, 4, 44, -24, -16, 8, 4, 20, 48, -16, 8, 4, 12, 4, 48, -20, -20, 16, 4, 4, 52, -12, 4, 32, 8, 8, 52, -16, 4, 4, 4, 4, 52, -24, -16, 8, 4, 16, 60, -12, -4, 28, 8, 8, 60, -20, -16, 4, 8, 16, 60, -24, -12, 4, 4, 8, 60, -12, -16, 4, 8, 12, 60, -8, -28, 4, 4, 4, 68, -8, -8, 24, 4, 4, 72, -8, -20, 20, 4, 12, 76, -12, -8, 16, 4, 4, 76, -12, -28, 12, 4, 20, 76, -8, -28, 24, 4, 8, 80, -8, -32, 20, 4, 4, 84, -12, 4, 4, 8, 4, 88, -8, -4, 4, 4, 8, 88, -12, -4, 4, 4, 4, 88, -12, -20, 4, 4, 8, 92, -8, -20, 4, 4, 4 } } },
	air = { -4, 0, -8, 28, 4, 16, -4, 4, 4, 32, 4, 4, -4, 8, -8, 32, 4, 12, -4, 4, -8, 36, 4, 4, 0, -4, -8, 24, 4, 16, 0, 8, 4, 24, 4, 4, 0, 4, -4, 28, 4, 8, 0, 12, 0, 8, 4, 4, 0, 12, -4, 4, 4, 4, 12, -8, -24, 52, 4, 4, 16, -8, -20, 12, 16, 12, 16, 8, -16, 12, 4, 8, 16, -12, -24, 48, 4, 4, 16, -4, -24, 48, 12, 4, 16, -12, -28, 44, 16, 4, 16, -8, -32, 44, 4, 4, 16, -4, -32, 40, 8, 4, 20, 12, 0, 4, 4, 4, 20, 8, -24, 8, 4, 8, 20, 4, -28, 44, 4, 4, 20, -12, -32, 40, 4, 4, 20, 4, -32, 40, 4, 4, 20, -8, -36, 36, 4, 4, 20, -4, -36, 32, 4, 4, 24, -4, -8, 4, 8, 12, 24, -12, -36, 28, 4, 4, 24, 0, -36, 28, 4, 4, 28, -4, -20, 4, 8, 20, 28, 4, -4, 4, 8, 4, 28, 8, -8, 4, 4, 4, 28, 4, -20, 4, 4, 12, 28, -8, -20, 4, 4, 8, 40, -20, -16, 20, 24, 20, 40, 4, -4, 48, 4, 4, 40, 4, -20, 24, 4, 16, 40, -16, -20, 24, 20, 4, 44, -20, 4, 8, 28, 4, 44, -24, -16, 8, 4, 20, 44, 4, 0, 44, 4, 4, 44, 8, 0, 24, 4, 4, 44, 8, -12, 20, 4, 12, 44, 12, -24, 16, 4, 24, 44, 8, -28, 16, 4, 16, 44, 8, -32, 12, 4, 4, 44, 4, -36, 4, 4, 4, 48, -16, 8, 4, 24, 4, 48, 8, 4, 20, 4, 4, 48, 12, 0, 16, 4, 8, 48, 16, 0, 12, 4, 4, 48, 16, -4, 8, 4, 4, 48, 16, -8, 4, 4, 4, 48, 16, -20, 12, 4, 8, 48, -20, -20, 16, 4, 4, 48, 16, -24, 8, 4, 4, 48, 12, -28, 8, 4, 4, 52, -12, 4, 32, 16, 8, 52, 4, 4, 28, 4, 8, 52, 8, 8, 12, 4, 4, 52, -16, 4, 4, 4, 4, 52, 16, 4, 8, 4, 4, 52, -24, -16, 8, 4, 16, 52, 16, -12, 4, 4, 4, 56, 0, -32, 4, 4, 4, 60, -12, -4, 28, 16, 8, 60, -20, -16, 4, 8, 16, 60, -24, -12, 4, 4, 8, 60, -12, -16, 4, 16, 12, 60, 8, -24, 4, 4, 8, 60, -8, -28, 4, 4, 4, 64, -4, -8, 4, 4, 4, 68, -8, -8, 24, 4, 4, 72, -4, -8, 20, 4, 4, 72, -8, -20, 20, 4, 12, 72, -4, -24, 44, 4, 4, 76, -12, -8, 16, 4, 4, 76, 0, -28, 16, 4, 24, 76, 4, -24, 12, 4, 20, 76, -12, -28, 12, 4, 20, 76, -4, -20, 16, 4, 12, 76, -8, -28, 24, 4, 8, 76, -4, -28, 40, 4, 4, 80, 4, 4, 4, 4, 4, 80, 4, -28, 40, 4, 4, 80, -8, -32, 20, 12, 4, 84, -12, 4, 4, 16, 4, 84, 4, -32, 32, 4, 4, 88, -8, -4, 4, 12, 8, 88, -12, -4, 4, 4, 4, 88, -12, -20, 4, 4, 8, 88, 4, -24, 32, 4, 8, 92, -8, -20, 4, 12, 4, 92, 0, -28, 28, 4, 8, 92, 8, -24, 28, 4, 4, 92, 8, -28, 24, 4, 4, 96, -4, -20, 24, 8, 4, 96, 8, -20, 24, 4, 4, 96, 8, -32, 16, 4, 4, 100, -4, -32, 12, 8, 4, 104, 0, -4, 28, 8, 12, 104, -4, -4, 28, 4, 8, 104, 8, -4, 32, 4, 8, 104, -4, -16, 16, 16, 12, 104, 12, -24, 12, 4, 4, 104, 12, -28, 8, 4, 4, 108, 0, 8, 28, 12, 4, 108, -4, 4, 24, 4, 4, 108, 8, 4, 28, 4, 4, 108, 12, -4, 8, 4, 4, 108, 12, -16, 4, 4, 12, 112, 12, 4, 20, 4, 4, 112, 12, 0, 8, 4, 4, 112, 12, -20, 4, 4, 8, 112, 0, -32, 4, 4, 4, 116, -4, 8, 16, 4, 4, 124, 12, 0, 8, 4, 4, 132, 0, -4, 4, 8, 4 },
	path = { { 0, 0, 0 }, { 6.003, 0, 0 }, { 12.006, 0, 0 }, { 18.009, 0, -0.012 }, { 22.481, -0.032, -3.523 }, { 22.91, -2.284, -9.047 }, { 23.13, -4.562, -14.597 }, { 23.358, -6.839, -20.147 }, { 24.952, -8.213, -25.484 }, { 30.513, -8.247, -27.097 }, { 36.516, -8.28, -27.127 }, { 42.519, -8.314, -27.161 }, { 48.493, -8.347, -26.911 }, { 52.122, -8.38, -22.559 }, { 52.422, -10, -17.147 }, { 52.719, -10, -11.152 }, { 53.02, -10, -5.156 }, { 53.835, -10, 0.736 }, { 58.06, -8.395, 3.503 }, { 64.061, -8.37, 3.503 }, { 70.064, -8.345, 3.457 }, { 76.067, -8.32, 3.411 }, { 81.228, -8.295, 0.943 }, { 82.259, -8.27, -4.888 }, { 82.552, -8.245, -10.883 }, { 82.842, -8.22, -16.879 }, { 84.602, -7.747, -22.349 }, { 89.849, -5.659, -23.84 }, { 95.478, -3.574, -23.871 }, { 101.107, -1.489, -23.901 }, { 106.743, 0.566, -23.908 }, { 111.31, 0.69, -20.56 }, { 111.835, 0.69, -14.603 }, { 112.076, 0.69, -8.605 }, { 112.306, 0.69, -2.606 }, { 114.265, 0.69, 2.817 }, { 119.994, 0.69, 4 }, { 125.997, 0.69, 4 }, { 132, 0.69, 4 } },
}
]==],
	RedCistern = [==[
-- RedCistern: made by tools/mines/lua.py from the model, do not write here. Studs from the mouth, y up.
return {
	look = { stone = "MineRockWarm", tint = { 226, 218, 206 }, rock = { 150, 118, 102 }, floor = { 135, 106, 91 }, mist = { 36, 30, 24 }, timber = { 126, 102, 80 }, old = { 96, 88, 80 } },
	lamps = { { 13, 6.05, -3.485, 0.5 }, { 127, 6.59, 3.262, 0.5 }, { 49.989, -5.95, -2.048, 0 }, { 61.168, -5.95, 8.719, 0 }, { 70.882, -5.95, -7.211, 0 }, { 60.941, 5.2, 0.579, 0.8 }, { 80.941, 5.2, 0.428, 0.8 }, { 56.941, 7, 0.609, 0.6, { 255, 176, 112 } }, { 84.7, 7, 1.502, 0.6, { 255, 176, 112 } } },
	veins = {},
	day = {},
	marks = {  },
	steps = {  },
	climb = {},
	groups = {  },
	poses = { wheel = { { 0, 118.705, 4.14, -3.96, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.3, 118.705, 4.14, -3.96, 0.786, -0.615, 0.067, 0.615, 0.765, -0.193, 0.067, 0.193, 0.979 }, { 0.6, 118.705, 4.14, -3.96, 0.244, -0.94, 0.237, 0.94, 0.17, -0.295, 0.237, 0.295, 0.925 }, { 0.9, 118.705, 4.14, -3.96, -0.37, -0.824, 0.43, 0.824, -0.505, -0.259, 0.43, 0.259, 0.865 }, { 1.2, 118.705, 4.14, -3.96, -0.768, -0.32, 0.555, 0.32, -0.942, -0.1, 0.555, 0.1, 0.826 }, { 1.5, 118.705, 4.14, -3.96, -0.762, 0.335, 0.554, -0.335, -0.936, 0.105, 0.554, -0.105, 0.826 }, { 1.8, 118.705, 4.14, -3.96, -0.356, 0.832, 0.426, -0.832, -0.49, 0.261, 0.426, -0.261, 0.866 }, { 2.1, 118.705, 4.14, -3.96, 0.26, 0.937, 0.233, -0.937, 0.186, 0.294, 0.233, -0.294, 0.927 }, { 2.4, 118.705, 4.14, -3.96, 0.796, 0.602, 0.064, -0.602, 0.776, 0.189, 0.064, -0.189, 0.98 }, { 2.7, 118.705, 4.14, -3.96, 1, -0.016, 0, 0.016, 1, -0.005, 0, 0.005, 1 }, { 3, 118.705, 4.14, -3.96, 0.776, -0.627, 0.07, 0.627, 0.754, -0.197, 0.07, 0.197, 0.978 } }, wheel2 = { { 0, 21.918, 3.6, -3.347, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.3, 21.918, 3.6, -3.347, 0.786, -0.615, 0.067, 0.615, 0.765, -0.193, 0.067, 0.193, 0.979 }, { 0.6, 21.918, 3.6, -3.347, 0.244, -0.94, 0.237, 0.94, 0.17, -0.295, 0.237, 0.295, 0.925 }, { 0.9, 21.918, 3.6, -3.347, -0.37, -0.824, 0.43, 0.824, -0.505, -0.259, 0.43, 0.259, 0.865 }, { 1.2, 21.918, 3.6, -3.347, -0.768, -0.32, 0.555, 0.32, -0.942, -0.1, 0.555, 0.1, 0.826 }, { 1.5, 21.918, 3.6, -3.347, -0.762, 0.335, 0.554, -0.335, -0.936, 0.105, 0.554, -0.105, 0.826 }, { 1.8, 21.918, 3.6, -3.347, -0.356, 0.832, 0.426, -0.832, -0.49, 0.261, 0.426, -0.261, 0.866 }, { 2.1, 21.918, 3.6, -3.347, 0.26, 0.937, 0.233, -0.937, 0.186, 0.294, 0.233, -0.294, 0.927 }, { 2.4, 21.918, 3.6, -3.347, 0.796, 0.602, 0.064, -0.602, 0.776, 0.189, 0.064, -0.189, 0.98 }, { 2.7, 21.918, 3.6, -3.347, 1, -0.016, 0, 0.016, 1, -0.005, 0, 0.005, 1 }, { 3, 21.918, 3.6, -3.347, 0.776, -0.627, 0.07, 0.627, 0.754, -0.197, 0.07, 0.197, 0.978 } } },
	rides = {  },
	mouth = { 0, 0, 0 },
	way = { { 0, 0, 0 }, { 9.031, 0, 0 }, { 19.045, 0, 0.211 }, { 22.867, -1.859, 8.579 }, { 23.221, -7.88, 18.607 }, { 27.282, -12, 26.786 }, { 37.306, -12, 26.879 }, { 47.302, -12, 26.507 }, { 50.864, -12, 17.944 }, { 51.22, -12, 7.916 }, { 56.28, -12, 0.625 }, { 66.313, -12, 0.539 }, { 75.344, -12, 0.47 }, { 85.045, -12, 1.769 }, { 86.919, -12, 11.333 }, { 87.28, -12, 21.361 }, { 92.762, -12, 28.187 }, { 102.796, -9.393, 28.13 }, { 112.759, -3.674, 27.602 }, { 115.889, 0.54, 18.727 }, { 116.242, 0.54, 8.699 }, { 119.957, 0.54, 0.252 }, { 129.966, 0.54, 0 }, { 140, 0.54, 0 } },
	water = { { level = -3, dry = -16, boxes = { 0, -4, 4, 32, 4, 4, 0, -4, -4, 28, 4, 8, 0, -4, -8, 24, 4, 4, 16, -12, 20, 40, 12, 12, 16, -16, 24, 40, 4, 4, 16, -12, 16, 16, 12, 4, 16, -8, 12, 16, 8, 4, 16, -8, 8, 12, 8, 4, 20, -8, 32, 32, 4, 4, 20, -16, 28, 36, 4, 4, 24, -12, 32, 28, 4, 4, 24, -4, 32, 28, 4, 4, 24, -16, 20, 32, 4, 4, 28, -16, 32, 8, 4, 4, 28, -4, 8, 4, 4, 4, 44, -16, 32, 4, 4, 4, 44, -16, -4, 16, 16, 24, 48, -16, -8, 44, 16, 4, 52, -12, -12, 36, 12, 4, 56, -12, 20, 4, 12, 8, 56, -16, -12, 32, 4, 4, 60, -16, -4, 36, 16, 16, 80, -16, 20, 20, 16, 12, 80, -16, 12, 16, 16, 8, 84, -16, 32, 16, 16, 4, 100, -12, 20, 8, 12, 16, 108, -8, 24, 8, 8, 12, 108, -8, 20, 4, 8, 4, 108, -4, 0, 16, 4, 20, 112, -4, 20, 12, 4, 4, 112, -4, -4, 28, 4, 4, 116, -4, 24, 4, 4, 12, 120, -4, 24, 4, 4, 8, 120, -4, -8, 20, 4, 4, 124, -4, 0, 16, 4, 8 } } },
	air = { -4, 0, 0, 36, 4, 8, -4, 4, 4, 36, 8, 4, -4, 8, -4, 32, 4, 8, -4, 0, -4, 32, 4, 4, -4, 0, -8, 28, 12, 4, 0, -4, 4, 32, 4, 4, 0, -4, -4, 28, 4, 8, 0, 4, 0, 32, 4, 4, 0, 4, -4, 28, 4, 4, 0, 12, -4, 4, 4, 4, 0, -4, -8, 24, 4, 4, 4, 12, 0, 4, 4, 4, 16, -12, 20, 40, 16, 12, 16, -16, 24, 40, 4, 4, 16, 4, 20, 40, 4, 8, 16, 8, 8, 12, 4, 16, 16, -12, 16, 16, 20, 4, 16, -8, 12, 16, 16, 4, 16, -8, 8, 12, 16, 4, 20, -8, 32, 32, 4, 4, 20, -16, 28, 36, 4, 4, 20, 4, 28, 32, 4, 4, 20, 8, 24, 36, 4, 4, 20, 12, 0, 4, 4, 8, 24, -12, 32, 28, 4, 4, 24, -4, 32, 28, 8, 4, 24, 8, 28, 28, 4, 4, 24, -16, 20, 32, 4, 4, 28, -16, 32, 8, 4, 4, 28, -4, 8, 4, 16, 4, 32, 8, 20, 24, 4, 4, 44, -16, 32, 4, 4, 4, 44, -16, -4, 16, 20, 24, 44, 4, -4, 12, 4, 24, 44, 8, 0, 12, 4, 16, 48, 8, 16, 8, 4, 4, 48, 12, -4, 44, 4, 12, 48, 8, -8, 44, 4, 8, 48, -16, -8, 44, 24, 4, 52, -12, -12, 36, 20, 4, 56, -12, 20, 4, 16, 8, 56, 4, -4, 40, 4, 16, 56, 8, 0, 36, 4, 12, 56, 12, -8, 32, 4, 4, 56, -16, -12, 32, 4, 4, 60, -16, -4, 36, 20, 16, 60, 8, -12, 20, 4, 4, 80, -16, 20, 20, 20, 12, 80, 4, 20, 44, 4, 8, 80, -16, 12, 16, 20, 8, 80, 4, 12, 12, 8, 8, 84, -16, 32, 16, 20, 4, 84, 4, 28, 40, 4, 4, 84, 8, 24, 36, 4, 8, 84, 8, 20, 8, 4, 4, 84, 12, 8, 4, 4, 8, 88, 4, 32, 32, 4, 4, 88, 12, 8, 4, 4, 4, 92, 4, 12, 4, 4, 4, 92, 8, 0, 4, 4, 4, 100, -12, 20, 8, 16, 16, 104, 8, 32, 12, 4, 4, 108, -8, 24, 8, 12, 12, 108, -8, 20, 4, 12, 4, 108, 8, 0, 16, 4, 24, 108, -4, 0, 16, 12, 20, 108, 0, -4, 32, 8, 4, 112, 12, 16, 8, 4, 12, 112, -4, 20, 12, 8, 4, 112, 12, 0, 8, 4, 4, 112, -4, -4, 28, 4, 4, 112, 8, -4, 32, 4, 4, 112, 0, -8, 32, 8, 4, 116, -4, 24, 4, 8, 12, 116, 12, 4, 4, 4, 8, 116, 8, -8, 28, 4, 4, 120, -4, 24, 4, 4, 8, 120, 0, 24, 4, 4, 4, 120, 8, 24, 4, 4, 4, 120, -4, -8, 20, 4, 4, 124, -4, 0, 16, 16, 8, 124, 12, -4, 8, 4, 4, 128, 12, 0, 8, 4, 4, 140, 0, 4, 4, 12, 4, 140, 8, 0, 4, 4, 4 },
	path = { { 0, 0, 0 }, { 6.134, 0, 0 }, { 12.268, 0, 0 }, { 18.395, 0, 0.079 }, { 22.604, 0, 4.033 }, { 22.9, -2.41, 9.496 }, { 23.085, -5.566, 14.752 }, { 23.279, -8, 20.235 }, { 25.282, -8, 25.768 }, { 31.144, -8, 26.909 }, { 37.278, -8, 26.879 }, { 43.411, -8, 26.845 }, { 49.148, -8, 25.327 }, { 50.804, -8, 19.629 }, { 51.022, -8, 13.499 }, { 51.239, -8, 7.369 }, { 53.221, -8, 1.816 }, { 59.071, -8, 0.593 }, { 65.205, -8, 0.547 }, { 71.339, -8, 0.501 }, { 77.472, -8, 0.454 }, { 83.549, -8, 0.848 }, { 86.711, -8, 5.68 }, { 86.936, -8, 11.809 }, { 87.157, -8, 17.939 }, { 87.466, -8, 24.061 }, { 91.587, -8, 28.086 }, { 97.714, -8, 28.158 }, { 103.848, -8, 28.124 }, { 109.39, -5.635, 28.097 }, { 114.274, -2.595, 26.484 }, { 115.792, 0.377, 21.51 }, { 116.007, 0.54, 15.397 }, { 116.222, 0.54, 9.267 }, { 116.779, 0.54, 3.195 }, { 121.598, 0.54, 0.011 }, { 127.732, 0.54, 0 }, { 133.866, 0.54, 0 }, { 140, 0.54, 0 } },
}
]==],
	RootWater = [==[
-- RootWater: made by tools/mines/lua.py from the model, do not write here. Studs from the mouth, y up.
return {
	look = { stone = "MineRockSea", tint = { 214, 220, 232 }, rock = { 104, 104, 118 }, floor = { 93, 93, 106 }, mist = { 20, 30, 44 }, timber = { 126, 102, 80 }, old = { 96, 88, 80 } },
	lamps = { { 13, 6.05, -4.148, 0.5 }, { 48.995, -4.259, 5.04, 0.575, { 110, 196, 190 } }, { 48.897, -6.099, 8.743, 0.325, { 110, 196, 190 } }, { 87.688, -3.597, 0.458, 0.675, { 110, 196, 190 } }, { 82.56, -5.565, -6.304, 0.4, { 110, 196, 190 } }, { 40.088, -5.248, 29.936, 0.425, { 110, 196, 190 } }, { 100.072, -4.981, -30.698, 0.45, { 110, 196, 190 } }, { 80.606, 2, 0.833, 0.65, { 110, 150, 236 } }, { 61.608, 6, 1.129, 0.5, { 140, 130, 214 } } },
	veins = {},
	day = {},
	marks = {  },
	steps = {  },
	climb = {},
	groups = {  },
	poses = { raft = { { 0, 79.806, -4.55, 0.845, 0.131, 0.991, 0.014, -0.991, 0.13, 0.015, 0.014, -0.015, 1 }, { 0.5, 79.806, -4.55, 0.845, 0.19, 0.982, 0.013, -0.982, 0.19, 0.015, 0.013, -0.015, 1 }, { 1, 79.806, -4.55, 0.845, 0.409, 0.913, 0.009, -0.913, 0.408, 0.014, 0.009, -0.014, 1 }, { 1.4, 79.806, -4.55, 0.845, 0.697, 0.717, 0.005, -0.717, 0.697, 0.011, 0.005, -0.011, 1 }, { 1.8, 79.806, -4.55, 0.845, 0.949, 0.315, 0.001, -0.315, 0.949, 0.005, 0.001, -0.005, 1 }, { 2.05, 79.806, -4.55, 0.845, 0.999, -0.05, 0, 0.05, 0.999, -0.001, 0, 0.001, 1 }, { 2.3, 79.806, -4.55, 0.845, 0.999, 0.05, 0, -0.05, 0.999, 0.001, 0, -0.001, 1 }, { 2.6, 79.806, -4.55, 0.845, 1, 0, 0, 0, 1, 0, 0, 0, 1 } } },
	rides = {  },
	mouth = { 0, 0, 0 },
	way = { { 0, 0, 0 }, { 9.028, 0, 0 }, { 19.04, 0, 0.21 }, { 22.855, -1.068, 8.573 }, { 23.152, -4.187, 17.596 }, { 26.336, -7.601, 26.399 }, { 36.304, -7.642, 26.755 }, { 46.334, -7.683, 26.627 }, { 51.533, -7.719, 20.533 }, { 51.82, -7.76, 10.506 }, { 54.98, -8.422, 1.671 }, { 64.944, -18, 1.077 }, { 73.972, -18, 0.936 }, { 83.81, -9.032, -0.113 }, { 86.191, -7.762, -9.409 }, { 86.477, -7.721, -19.437 }, { 89.692, -7.684, -27.196 }, { 99.657, -7.643, -27.743 }, { 109.682, -7.602, -27.732 }, { 113.89, -4.133, -19.712 }, { 114.186, -0.867, -10.689 }, { 116.22, 0.36, -1.213 }, { 125.969, 0.36, 0 }, { 136, 0.36, 0 } },
	water = { { level = -4.5, dry = {}, boxes = { 16, -8, 20, 40, 4, 12, 16, -8, 16, 16, 4, 4, 16, -8, 12, 12, 4, 4, 20, -8, 32, 32, 4, 4, 20, -12, 24, 36, 4, 8, 24, -12, 20, 36, 4, 4, 36, -12, 32, 4, 4, 4, 36, -8, 16, 24, 4, 4, 44, -12, -4, 16, 4, 24, 44, -8, -4, 16, 4, 20, 48, -12, -8, 44, 8, 4, 52, -16, 0, 36, 4, 4, 52, -16, -8, 32, 4, 8, 52, -12, -12, 40, 8, 4, 56, -8, 20, 4, 4, 8, 56, -20, -8, 28, 4, 20, 56, -16, 4, 32, 4, 8, 56, -20, -12, 24, 8, 4, 60, -20, 12, 4, 4, 4, 60, -12, -4, 28, 8, 16, 64, -16, 12, 8, 4, 4, 72, -20, 12, 4, 4, 4, 76, -8, -24, 20, 4, 12, 80, -12, -28, 12, 4, 16, 80, -8, -32, 40, 4, 8, 84, -12, -32, 32, 4, 4, 84, -8, -36, 32, 4, 4, 88, -12, -4, 4, 8, 12, 88, -12, -36, 24, 4, 4, 92, -8, -12, 4, 4, 16, 92, -12, -28, 20, 4, 8, 96, -8, -24, 28, 4, 4, 108, -8, -20, 12, 4, 4 } } },
	air = { -4, 0, 0, 36, 4, 8, -4, 4, 4, 36, 4, 4, -4, 8, -4, 32, 4, 8, -4, 0, -8, 32, 4, 8, -4, 4, -8, 28, 8, 4, 0, -4, -4, 28, 4, 12, 0, 8, 4, 28, 4, 4, 0, 4, 0, 32, 4, 4, 0, 4, -4, 28, 4, 4, 0, -4, -8, 24, 4, 4, 12, 4, 8, 20, 4, 8, 16, -8, 20, 40, 4, 12, 16, 0, 20, 40, 4, 12, 16, 4, 20, 36, 4, 12, 16, -4, 20, 44, 4, 8, 16, 8, 20, 16, 4, 4, 16, -8, 16, 16, 16, 4, 16, 8, 8, 12, 4, 12, 16, -8, 12, 12, 12, 4, 16, -4, 8, 16, 8, 4, 16, 12, -4, 8, 4, 4, 20, -8, 32, 32, 4, 4, 20, 0, 32, 32, 4, 4, 20, -12, 24, 36, 4, 8, 20, -4, 28, 36, 4, 4, 20, 8, 24, 24, 4, 4, 20, 12, 0, 4, 4, 4, 24, -4, 32, 28, 4, 4, 24, 8, 28, 20, 4, 4, 24, -12, 20, 36, 4, 4, 24, 12, 8, 4, 4, 4, 28, 4, 32, 8, 4, 4, 28, -4, 12, 4, 8, 4, 28, 8, 8, 4, 4, 8, 36, -12, 32, 4, 4, 4, 36, -8, 16, 24, 4, 4, 40, 0, 16, 20, 4, 4, 40, -4, 0, 56, 8, 4, 44, 4, 32, 4, 4, 4, 44, -12, -4, 16, 4, 24, 44, -4, 4, 16, 4, 16, 44, 4, -4, 16, 4, 24, 44, -8, -4, 16, 4, 20, 44, 0, 4, 16, 4, 12, 44, 8, -4, 16, 4, 20, 44, 12, -4, 44, 4, 12, 44, -4, -8, 52, 8, 8, 48, 8, 16, 8, 4, 8, 48, 12, 8, 4, 4, 8, 48, 16, 0, 40, 4, 8, 48, 16, -4, 36, 4, 4, 48, -12, -8, 44, 8, 4, 48, 4, -8, 48, 4, 4, 48, 8, -8, 44, 4, 4, 52, 4, 20, 4, 4, 8, 52, 12, 8, 4, 4, 4, 52, -16, 0, 36, 4, 4, 52, -16, -8, 32, 4, 8, 52, 12, -8, 36, 4, 4, 52, -12, -12, 40, 20, 4, 56, -8, 20, 4, 4, 8, 56, 0, 20, 4, 4, 8, 56, 4, 20, 4, 4, 4, 56, -20, -8, 28, 4, 20, 56, -16, 4, 32, 4, 8, 56, -20, -12, 24, 8, 4, 60, -20, 12, 4, 4, 4, 60, -4, 4, 8, 4, 12, 60, -12, -4, 28, 8, 16, 60, 0, 4, 28, 12, 8, 60, 4, -4, 36, 4, 8, 60, 8, -4, 32, 4, 8, 60, 8, -12, 4, 4, 4, 64, -16, 12, 8, 4, 4, 64, 16, -8, 4, 4, 4, 68, -4, 4, 20, 4, 8, 72, -20, 12, 4, 4, 4, 72, -4, 12, 8, 4, 4, 72, 16, -8, 8, 4, 4, 72, 8, -12, 4, 4, 4, 76, -8, -24, 20, 8, 12, 76, 0, -16, 20, 4, 4, 76, 0, -24, 48, 4, 4, 80, 4, 12, 4, 4, 4, 80, 8, -12, 12, 4, 4, 80, -12, -28, 12, 4, 16, 80, 4, -32, 12, 4, 20, 80, 8, -20, 8, 4, 8, 80, 0, -20, 16, 4, 4, 80, -8, -32, 40, 12, 8, 84, 8, -28, 8, 4, 8, 84, -12, -32, 32, 4, 4, 84, -8, -36, 32, 12, 4, 88, 4, 4, 4, 4, 8, 88, -12, -4, 4, 8, 12, 88, -4, 4, 4, 8, 4, 88, 8, 4, 4, 4, 4, 88, 12, -4, 4, 4, 8, 88, 8, -20, 4, 4, 4, 88, 8, -32, 12, 4, 4, 88, -12, -36, 24, 4, 4, 88, 4, -36, 28, 4, 4, 92, -8, -12, 4, 4, 16, 92, 8, -4, 4, 4, 4, 92, -4, -12, 4, 8, 4, 92, -12, -28, 20, 4, 8, 92, 4, -28, 32, 4, 8, 92, 8, -28, 28, 4, 4, 92, 4, -32, 28, 4, 4, 96, -8, -24, 28, 8, 4, 104, 4, -8, 32, 4, 8, 104, 0, -8, 36, 4, 4, 104, -4, -20, 20, 12, 12, 104, 8, -32, 12, 4, 4, 108, -4, -8, 28, 4, 12, 108, 0, -4, 32, 4, 8, 108, 4, 0, 28, 8, 4, 108, 8, -8, 32, 4, 8, 108, 12, -8, 8, 4, 4, 108, 8, -24, 12, 4, 16, 108, -8, -20, 12, 4, 4, 112, -4, 4, 24, 16, 4, 112, 12, 0, 8, 4, 4, 112, 12, -4, 4, 4, 4, 112, 12, -20, 8, 4, 4, 120, -4, -28, 4, 8, 4, 128, 12, -4, 8, 4, 4, 136, 0, 4, 4, 12, 4, 136, 8, 0, 4, 4, 4, 136, 4, -8, 4, 4, 4 },
	path = { { 0, 0, 0 }, { 6.015, 0, 0 }, { 12.03, 0, 0 }, { 18.045, 0, 0.011 }, { 22.493, 0, 3.572 }, { 22.88, -1.333, 9.339 }, { 23.068, -3.297, 15.021 }, { 23.252, -5.261, 20.704 }, { 25.296, -7.228, 25.756 }, { 31.01, -7.62, 26.809 }, { 37.025, -7.645, 26.747 }, { 43.04, -7.669, 26.679 }, { 48.918, -7.694, 25.882 }, { 51.525, -7.718, 20.801 }, { 51.698, -7.743, 14.788 }, { 51.869, -7.767, 8.776 }, { 53.197, -7.792, 3.061 }, { 58.001, -9.5, 1.185 }, { 64.015, -9.5, 1.092 }, { 70.029, -9.5, 0.998 }, { 76.044, -9.5, 0.904 }, { 82.047, -9.5, 0.671 }, { 85.761, -7.789, -2.803 }, { 86.174, -7.764, -8.784 }, { 86.344, -7.74, -14.797 }, { 86.517, -7.715, -20.81 }, { 88.343, -7.69, -26.308 }, { 94.026, -7.666, -27.679 }, { 100.041, -7.641, -27.748 }, { 106.056, -7.617, -27.809 }, { 111.737, -6.935, -26.793 }, { 113.822, -4.886, -21.79 }, { 114.006, -2.839, -16.137 }, { 114.192, -0.792, -10.484 }, { 114.39, 0.36, -4.659 }, { 117.979, 0.36, -0.245 }, { 123.97, 0.36, 0 }, { 129.985, 0.36, 0 }, { 136, 0.36, 0 } },
}
]==],
	NeedleLake = [==[
-- NeedleLake: made by tools/mines/lua.py from the model, do not write here. Studs from the mouth, y up.
return {
	look = { stone = "MineRockSea", tint = { 216, 222, 220 }, rock = { 122, 116, 108 }, floor = { 109, 104, 97 }, mist = { 18, 30, 30 }, timber = { 126, 102, 80 }, old = { 96, 88, 80 } },
	lamps = { { 13, 6.05, -3.9, 0.5 }, { 131, 5.18, 3.079, 0.5 }, { 90.001, -8.95, -30.546, 1 }, { 93.476, -8.95, -12.719, 0.9 }, { 64.951, 1.48, -5.797, 1.064, { 92, 214, 170 } }, { 69.501, -0.596, 3.867, 0.877, { 92, 214, 170 } }, { 79.799, 0.296, -5.492, 0.962, { 92, 214, 170 } }, { 72.771, -2.741, -7.838, 0.656, { 92, 214, 170 } }, { 82.688, -5.531, 2.049, 0.605, { 92, 214, 170 } }, { 73.568, 9, -2.396, 0.45, { 92, 214, 170 } } },
	veins = {},
	day = {},
	marks = {  },
	steps = {  },
	climb = {},
	groups = {  },
	poses = { board = { { 0, 89.793, 0, -20.901, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.75, 89.793, 1.9, -20.901, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 1.5, 89.793, 3.8, -20.901, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 2.25, 89.793, 5.7, -20.901, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 3, 89.793, 7.6, -20.901, 1, 0, 0, 0, 1, 0, 0, 0, 1 } } },
	rides = {  },
	mouth = { 0, 0, 0 },
	way = { { 0, 0, 0 }, { 9.035, 0, 0 }, { 19.05, 0, -0.217 }, { 22.842, -3.253, -8.603 }, { 23.116, -9.002, -17.634 }, { 27.03, -14.047, -25.912 }, { 37.05, -14.266, -26.144 }, { 46.085, -14.462, -26.199 }, { 51.495, -14.68, -19.209 }, { 52.428, -14.899, -9.214 }, { 56.954, -10.702, -1.326 }, { 65.984, -5.4, -1.326 }, { 76.022, -5.4, -1.418 }, { 86.024, -11.249, -1.784 }, { 89.54, -15, -9.322 }, { 89.758, -15, -19.358 }, { 93.694, -15, -27.585 }, { 102.711, -12.275, -27.821 }, { 112.749, -6.364, -27.884 }, { 119.845, -0.87, -22.764 }, { 120.145, -0.87, -12.73 }, { 120.586, -0.87, -3.719 }, { 128.942, -0.87, 0 }, { 138.981, -0.87, 0 } },
	water = { { level = -4, dry = {}, boxes = { 12, -8, -24, 48, 4, 4, 16, -8, -20, 16, 4, 12, 16, -12, -32, 16, 4, 20, 16, -16, -28, 44, 4, 8, 16, -8, -28, 44, 4, 4, 20, -16, -32, 36, 4, 4, 20, -8, -32, 36, 4, 4, 24, -16, -36, 28, 8, 4, 24, -8, -36, 20, 4, 4, 28, -16, -20, 32, 4, 4, 32, -12, -32, 8, 4, 16, 40, -12, -28, 20, 4, 8, 40, -12, -32, 16, 4, 4, 44, -8, -12, 52, 4, 16, 44, -16, -16, 16, 8, 16, 44, -20, -16, 12, 4, 4, 44, -8, -20, 16, 4, 8, 44, -12, -20, 16, 4, 4, 48, -12, 0, 16, 4, 8, 48, -8, 4, 48, 4, 4, 48, -16, 0, 8, 4, 4, 48, -20, -12, 4, 4, 12, 48, -20, -24, 8, 4, 8, 52, -16, 4, 4, 4, 4, 52, -20, -12, 8, 4, 8, 60, -8, 8, 28, 4, 4, 60, -12, -12, 4, 4, 12, 64, -8, -16, 4, 4, 4, 72, -8, -16, 28, 4, 4, 80, -12, -28, 8, 4, 40, 80, -16, -28, 20, 4, 24, 80, -8, -28, 20, 4, 12, 84, -16, -4, 12, 4, 8, 84, -20, -32, 12, 4, 28, 84, -16, -32, 24, 12, 4, 88, -16, 4, 8, 8, 4, 88, -12, -28, 12, 4, 32, 88, -20, -4, 8, 4, 4, 88, -16, -36, 20, 12, 4, 92, -20, -36, 8, 4, 4, 96, -16, -4, 4, 4, 4, 96, -8, -12, 4, 4, 12, 96, -20, -32, 4, 4, 12, 100, -16, -28, 8, 12, 8, 108, -12, -36, 4, 8, 16, 112, -8, -36, 4, 4, 16, 116, -8, -36, 4, 4, 12, 120, -8, -32, 4, 4, 4 } } },
	air = { -4, 0, -8, 32, 4, 16, -4, 4, 4, 32, 4, 4, -4, 8, -8, 32, 4, 12, -4, 4, -8, 36, 4, 4, 0, -4, -8, 24, 4, 16, 0, 8, 4, 24, 4, 4, 0, 4, -4, 28, 4, 8, 12, -4, -20, 20, 4, 4, 12, -8, -24, 48, 4, 4, 16, 12, -4, 8, 4, 8, 16, -8, -20, 16, 4, 12, 16, -4, -16, 16, 8, 8, 16, 4, -12, 16, 4, 4, 16, 8, -12, 12, 4, 4, 16, -12, -32, 16, 4, 20, 16, 4, -20, 12, 4, 8, 16, 0, -24, 16, 4, 8, 16, -16, -28, 44, 4, 8, 16, -4, -28, 16, 4, 8, 16, -8, -28, 44, 4, 4, 16, 0, -28, 12, 4, 4, 20, 8, -16, 8, 4, 4, 20, 8, -20, 4, 4, 4, 20, 4, -24, 8, 4, 4, 20, 4, -28, 4, 4, 4, 20, -16, -32, 36, 4, 4, 20, -8, -32, 36, 4, 4, 20, -4, -32, 12, 4, 4, 24, -4, -8, 4, 4, 12, 24, -16, -36, 28, 8, 4, 24, -8, -36, 20, 4, 4, 28, 0, -8, 4, 4, 12, 28, -4, -8, 4, 4, 8, 28, 4, -4, 4, 8, 4, 28, 8, -8, 4, 4, 4, 28, -16, -20, 32, 4, 4, 32, -12, -32, 8, 4, 16, 40, -12, -28, 20, 4, 8, 40, -12, -32, 16, 4, 4, 44, -8, -12, 52, 4, 16, 44, 0, -12, 56, 4, 16, 44, -16, -16, 16, 8, 16, 44, -4, -12, 56, 4, 12, 44, 4, -4, 56, 4, 4, 44, -20, -16, 12, 4, 4, 44, -8, -20, 16, 12, 8, 44, -12, -20, 16, 4, 4, 44, -4, -24, 16, 4, 4, 44, 0, -24, 12, 4, 4, 48, -12, 0, 16, 4, 8, 48, -8, 4, 48, 12, 4, 48, -16, 0, 8, 4, 4, 48, -4, 0, 52, 4, 4, 48, 4, 0, 48, 4, 4, 48, -20, -12, 4, 4, 12, 48, 8, -12, 48, 4, 12, 48, 4, -8, 52, 4, 4, 48, 4, -12, 48, 4, 4, 48, 4, -16, 32, 4, 4, 48, 8, -16, 8, 4, 4, 48, -20, -24, 8, 4, 8, 48, 4, -20, 8, 4, 4, 48, -4, -28, 8, 4, 4, 52, -16, 4, 4, 4, 4, 52, 4, 4, 44, 4, 4, 52, 8, 0, 40, 4, 8, 52, 12, -4, 40, 4, 8, 52, -20, -12, 8, 4, 8, 56, -4, 8, 36, 4, 4, 56, 12, 4, 32, 4, 4, 56, 16, -4, 20, 4, 8, 56, 12, -8, 40, 4, 4, 60, -8, 8, 28, 4, 4, 60, 0, 8, 32, 8, 4, 60, 8, 8, 28, 4, 4, 60, -12, -12, 4, 4, 12, 60, 16, -8, 24, 4, 4, 60, 12, -12, 24, 4, 4, 60, 0, -16, 12, 4, 4, 64, -8, -16, 4, 8, 4, 68, 16, 4, 8, 4, 4, 68, -4, -16, 32, 4, 4, 72, -8, -16, 28, 4, 4, 76, 16, -4, 8, 4, 4, 76, 0, -16, 4, 4, 4, 80, -12, -28, 8, 4, 40, 80, 16, 0, 8, 4, 4, 80, -16, -28, 20, 4, 24, 80, -8, -28, 20, 8, 12, 80, 0, -24, 20, 4, 8, 84, -16, -4, 12, 4, 8, 84, -20, -32, 12, 4, 28, 84, 0, -16, 12, 12, 4, 84, 4, -32, 12, 4, 16, 84, 8, -28, 8, 4, 12, 84, 0, -32, 44, 4, 8, 84, -16, -32, 24, 16, 4, 88, -16, 4, 8, 8, 4, 88, -12, -28, 12, 4, 32, 88, -20, -4, 8, 4, 4, 88, 16, -4, 4, 4, 4, 88, 12, -12, 4, 4, 4, 88, 8, -32, 36, 4, 4, 88, -16, -36, 20, 20, 4, 92, 8, 0, 4, 4, 4, 92, 12, -4, 4, 4, 4, 92, 8, -28, 36, 4, 4, 92, -20, -36, 8, 4, 4, 92, 4, -36, 32, 4, 4, 96, -16, -4, 4, 4, 4, 96, -8, -12, 4, 4, 12, 96, -20, -32, 4, 4, 12, 96, 4, -32, 32, 4, 12, 100, -16, -28, 8, 16, 8, 100, 0, -24, 28, 4, 4, 108, -12, -36, 4, 12, 16, 108, 8, -24, 20, 4, 4, 108, 0, -36, 16, 4, 4, 112, -4, -4, 36, 4, 8, 112, 0, -8, 32, 4, 12, 112, 4, -8, 32, 8, 8, 112, -4, -8, 32, 4, 4, 112, -4, -32, 16, 4, 24, 112, 0, -20, 16, 12, 12, 112, -8, -36, 4, 4, 16, 112, -4, -36, 12, 4, 4, 112, 8, -36, 4, 4, 4, 116, -4, 4, 32, 12, 4, 116, 4, 0, 28, 8, 4, 116, -8, -36, 4, 4, 12, 120, 8, 4, 24, 4, 4, 120, -8, -32, 4, 4, 4, 144, 8, -4, 4, 4, 8, 144, 0, -8, 4, 8, 4 },
	path = { { 0, 0, 0 }, { 6.08, 0, 0 }, { 12.16, 0, 0 }, { 18.236, 0, -0.048 }, { 22.529, -0.185, -3.805 }, { 22.852, -3.45, -8.913 }, { 23.009, -6.714, -14.04 }, { 23.169, -9, -19.452 }, { 25.157, -9, -24.937 }, { 30.847, -9.464, -26.108 }, { 36.533, -10.5, -26.141 }, { 42.613, -10.5, -26.18 }, { 48.586, -10.5, -25.571 }, { 51.32, -9, -21.07 }, { 51.887, -9, -15.016 }, { 52.451, -9, -8.963 }, { 53.849, -9, -3.154 }, { 59.274, -8.777, -1.265 }, { 64.245, -5.4, -1.31 }, { 70.325, -5.4, -1.366 }, { 76.405, -5.4, -1.422 }, { 81.949, -6.864, -1.473 }, { 86.993, -9, -2.258 }, { 89.5, -9, -7.475 }, { 89.631, -9, -13.553 }, { 89.764, -9, -19.632 }, { 90.775, -9, -25.514 }, { 96.105, -9, -27.774 }, { 102.185, -9, -27.817 }, { 108.246, -8.861, -27.857 }, { 113.538, -5.9, -27.888 }, { 118.364, -2.809, -26.363 }, { 119.897, -0.87, -21.167 }, { 120.074, -0.87, -15.09 }, { 120.26, -0.87, -9.013 }, { 120.875, -0.87, -3.01 }, { 125.76, -0.87, -0.006 }, { 131.84, -0.87, 0 }, { 137.92, -0.87, 0 }, { 144, -0.87, 0 } },
}
]==],
	BucketWell = [==[
-- BucketWell: made by tools/mines/lua.py from the model, do not write here. Studs from the mouth, y up.
return {
	look = { stone = "MineRockWarm", tint = { 222, 216, 226 }, rock = { 128, 118, 116 }, floor = { 115, 106, 104 }, mist = { 32, 27, 42 }, timber = { 126, 102, 80 }, old = { 96, 88, 80 } },
	lamps = { { 13, 6.05, -3.756, 0.5 }, { 131, -18.52, 3.246, 0.5 }, { 30.828, 6.05, 35.228, 0.6 }, { 46.956, -36.421, 21.992, 0.22, { 176, 112, 236 } }, { 64.022, -35.5, 12.163, 0.25, { 176, 112, 236 } }, { 64.628, -37.276, -0.967, 0.28, { 176, 112, 236 } }, { 77.268, -32.458, 5.596, 0.31, { 176, 112, 236 } }, { 91.994, -26.09, 1.567, 0.34, { 176, 112, 236 } }, { 87.806, -23.198, 16.165, 0.37, { 176, 112, 236 } }, { 95.93, -17.694, 23.554, 0.4, { 176, 112, 236 } }, { 105.77, -19.982, 30.885, 0.43, { 176, 112, 236 } }, { 115.259, -20.302, 23.666, 0.46, { 176, 112, 236 } }, { 122.433, -18.746, 15.672, 0.49, { 176, 112, 236 } }, { 118.389, -18.336, 2.908, 0.52, { 176, 112, 236 } } },
	veins = {},
	day = {},
	marks = {  },
	steps = {  },
	climb = { { 47.563, -34, 25.332, 34.6 } },
	groups = {  },
	poses = { ladder = { { 0, 47.563, 53.4, 25.332, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.35, 47.563, 50.4, 25.332, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.9, 47.563, 37.4, 25.332, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 1.4, 47.563, 18.4, 25.332, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 1.65, 47.563, 9.4, 25.332, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 1.8, 47.563, 9.9, 25.332, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 2, 47.563, 9.4, 25.332, 1, 0, 0, 0, 1, 0, 0, 0, 1 } } },
	rides = {  },
	mouth = { 0, 0, 0 },
	way = { { 0, 0, 0 }, { 8.035, 0, 0 }, { 17.074, 0, 0 }, { 24.498, 0, 3.63 }, { 24.972, 0, 11.634 }, { 25.287, 0, 20.668 }, { 29.177, 0, 27.971 }, { 37.192, 0, 28.228 }, { 46.231, -42, 28.318 }, { 55.27, -42, 28.416 }, { 60.745, -42, 23.679 }, { 61.069, -42, 14.646 }, { 61.534, -42, 5.631 }, { 67.804, -42, 1.86 }, { 76.843, -39.167, 1.982 }, { 85.862, -34.533, 2.283 }, { 89.904, -30.414, 8.506 }, { 90.84, -25.78, 17.496 }, { 92.907, -24.57, 26.098 }, { 100.513, -24.57, 27.714 }, { 109.551, -24.57, 27.801 }, { 118.189, -24.57, 26.362 }, { 119.887, -24.57, 18.758 }, { 120.205, -24.57, 9.725 }, { 122.201, -24.57, 1.237 }, { 129.939, -24.57, 0 }, { 138.978, -24.57, 0 } },
	water = { { level = -30, dry = {}, boxes = { 40, -44, 16, 24, 8, 24, 40, -36, 20, 24, 8, 20, 40, -32, 16, 28, 4, 4, 44, -36, 16, 24, 4, 4, 52, -44, 0, 16, 12, 16, 56, -32, -4, 12, 4, 20, 56, -44, -4, 24, 12, 4, 60, -44, -8, 16, 4, 4, 60, -36, -8, 28, 4, 4, 64, -44, 16, 4, 8, 20, 64, -36, 20, 4, 8, 16, 64, -40, -8, 16, 4, 4, 64, -32, -8, 24, 4, 4, 68, -40, 24, 4, 4, 8, 68, -44, 20, 4, 4, 8, 68, -36, 20, 4, 4, 8, 68, -32, 24, 4, 4, 4, 68, -44, 0, 4, 16, 12, 68, -32, -4, 28, 4, 4, 72, -40, 0, 12, 12, 12, 72, -44, 0, 8, 4, 8, 80, -40, -4, 8, 8, 4, 84, -32, 0, 12, 4, 16, 84, -36, 0, 4, 4, 12, 84, -40, 0, 4, 4, 8, 88, -36, -4, 8, 4, 12, 96, -32, 4, 4, 4, 8 } } },
	air = { -4, 0, 4, 40, 4, 4, -4, 4, 4, 36, 4, 4, -4, 0, -4, 36, 4, 8, -4, 8, -4, 36, 4, 8, -4, 0, -8, 32, 8, 4, -4, 8, -8, 28, 4, 4, 0, -4, -4, 32, 4, 12, 0, 8, 4, 32, 4, 4, 0, 4, -4, 32, 4, 8, 0, 12, -4, 4, 4, 4, 0, -4, -8, 28, 4, 4, 16, 0, 24, 52, 4, 8, 16, 4, 20, 48, 4, 12, 16, -4, 20, 52, 4, 8, 16, 8, 24, 48, 4, 4, 16, 0, 20, 48, 4, 4, 16, 8, 20, 36, 4, 4, 16, -4, 16, 36, 4, 4, 16, 0, 16, 32, 4, 4, 16, 4, 16, 28, 8, 4, 16, -4, 8, 16, 16, 8, 16, 12, -4, 4, 4, 4, 20, -4, 28, 44, 4, 8, 20, 0, 32, 44, 4, 4, 20, 4, 32, 40, 4, 4, 20, 8, 28, 36, 4, 8, 20, 12, 16, 4, 4, 12, 20, 12, 8, 8, 4, 4, 20, 12, 4, 4, 4, 4, 24, 0, 36, 32, 4, 4, 24, 4, 36, 20, 8, 4, 24, 12, 32, 20, 4, 4, 24, 12, 20, 20, 4, 4, 28, -4, 36, 32, 4, 4, 28, 12, 24, 24, 4, 8, 32, 12, 36, 12, 4, 4, 32, 16, 20, 8, 4, 4, 32, 12, 16, 12, 4, 4, 32, 0, 8, 4, 4, 4, 36, 16, 24, 8, 4, 4, 40, -44, 16, 24, 8, 24, 40, -36, 20, 24, 32, 20, 40, 16, 28, 4, 4, 4, 40, -32, 16, 28, 8, 4, 40, -24, 16, 24, 4, 4, 40, -20, 16, 16, 16, 4, 44, -28, 40, 12, 4, 4, 44, -36, 16, 24, 4, 4, 52, -24, 40, 4, 4, 4, 52, 12, 24, 8, 4, 4, 52, -44, 0, 16, 12, 16, 56, 8, 28, 4, 4, 4, 56, -32, -4, 12, 4, 20, 56, -44, -4, 24, 12, 4, 60, 8, 20, 4, 4, 4, 60, -20, 16, 4, 4, 4, 60, -28, 0, 40, 4, 4, 60, -24, 0, 36, 4, 4, 60, -28, -4, 36, 4, 4, 60, -44, -8, 16, 4, 4, 60, -36, -8, 28, 4, 4, 64, -44, 16, 4, 8, 20, 64, -36, 20, 4, 32, 16, 64, -4, 28, 4, 4, 4, 64, -28, 4, 36, 8, 4, 64, -20, 0, 32, 4, 4, 64, -24, -4, 32, 4, 4, 64, -20, -4, 28, 4, 4, 64, -40, -8, 16, 4, 4, 64, -32, -8, 24, 8, 4, 68, -40, 24, 4, 4, 8, 68, -12, 24, 4, 4, 8, 68, -44, 20, 4, 4, 8, 68, -36, 20, 4, 4, 8, 68, -32, 24, 4, 20, 4, 68, -8, 24, 4, 4, 4, 68, -28, 20, 4, 8, 4, 68, -16, 20, 4, 4, 4, 68, -44, 0, 4, 16, 12, 68, -28, 8, 32, 4, 4, 68, -20, 4, 28, 4, 4, 68, -32, -4, 28, 4, 4, 72, -40, 0, 12, 12, 12, 72, -44, 0, 8, 4, 8, 76, -24, 8, 24, 4, 4, 80, -24, 16, 24, 4, 4, 80, -20, 16, 20, 4, 4, 80, -24, 12, 20, 4, 4, 80, -16, 0, 16, 4, 4, 80, -40, -4, 8, 8, 4, 80, -16, -4, 8, 4, 4, 80, -24, -8, 8, 4, 4, 84, -28, 20, 40, 12, 12, 84, -16, 24, 44, 4, 4, 84, -16, 20, 40, 4, 4, 84, -28, 12, 16, 4, 8, 84, -16, 4, 12, 4, 16, 84, -32, 0, 12, 4, 16, 84, -20, 8, 16, 4, 8, 84, -36, 0, 4, 4, 12, 84, -40, 0, 4, 4, 8, 88, -24, 32, 36, 8, 4, 88, -16, 28, 36, 4, 4, 88, -36, -4, 8, 4, 12, 88, -28, -8, 4, 4, 4, 92, -28, 32, 28, 4, 4, 96, -16, 32, 24, 4, 4, 96, -32, 4, 4, 4, 8, 104, -12, 28, 4, 4, 4, 112, -28, 0, 16, 16, 20, 112, -24, -4, 32, 8, 4, 116, -28, -4, 32, 4, 4, 116, -16, -4, 32, 4, 4, 116, -24, -8, 32, 8, 4, 120, -28, -8, 28, 4, 4, 120, -16, -8, 24, 4, 4, 124, -24, 20, 4, 8, 12, 124, -28, 20, 4, 4, 8, 124, -12, -4, 8, 4, 4, 128, -28, 0, 20, 4, 8, 128, -24, 4, 20, 12, 4, 128, -24, 0, 16, 12, 4, 144, -16, 0, 4, 4, 4 },
	path = { { 0, 0, 0 }, { 6.037, 0, 0 }, { 12.073, 0, 0 }, { 18.11, 0, 0.001 }, { 23.563, 0, 1.921 }, { 24.834, 0, 7.684 }, { 25.044, 0, 13.717 }, { 25.255, 0, 19.75 }, { 26.143, 0, 25.64 }, { 31.285, 0, 28.175 }, { 37.321, 0, 28.229 }, { 41.216, -2.985, 28.266 }, { 41.788, -8.994, 28.272 }, { 42.36, -15.003, 28.278 }, { 42.932, -21.013, 28.284 }, { 43.505, -27.022, 28.29 }, { 44.077, -33.032, 28.295 }, { 48.633, -35, 28.344 }, { 54.669, -35, 28.411 }, { 59.899, -35, 26.079 }, { 60.863, -35.374, 20.417 }, { 61.057, -36.5, 14.985 }, { 61.273, -36.5, 8.953 }, { 62.548, -35.313, 3.711 }, { 67.966, -35, 1.862 }, { 74.002, -35, 1.944 }, { 80.038, -35, 2.025 }, { 85.939, -34.491, 2.313 }, { 89.529, -31.729, 5.976 }, { 90.195, -28.974, 11.3 }, { 90.751, -26.22, 16.643 }, { 91.339, -24.57, 22.278 }, { 94.396, -24.57, 27.131 }, { 100.352, -24.57, 27.712 }, { 106.389, -24.57, 27.772 }, { 112.425, -24.57, 27.826 }, { 118.102, -24.57, 26.432 }, { 119.813, -24.57, 20.852 }, { 120.026, -24.57, 14.819 }, { 120.238, -24.57, 8.787 }, { 120.933, -24.57, 2.841 }, { 125.89, -24.57, 0.002 }, { 131.927, -24.57, 0 }, { 137.963, -24.57, 0 }, { 144, -24.57, 0 } },
}
]==],
}
local PARTS = { -- the ways: name, surface, place, size, moving piece
	ShieldPool = {
		{ "Floor_01", "Floor", 15.291, -1.724, -13.54, 28.58, 13.36, 37.26 },
		{ "Floor_02", "Floor", 41.649, -9.548, -11.607, 35.07, 19.23, 41.61 },
		{ "Floor_03", "Floor", 73.92, -9.121, -9.954, 35.51, 19.94, 38.31 },
		{ "Floor_04", "Floor", 111.254, 0.966, -10.298, 41.43, 12.17, 39.05 },
		{ "Rock_01", "Rock", 23.026, -3.392, -13.529, 46.06, 28.87, 38.92 },
		{ "Rock_02", "Rock", 50.915, -1.492, -11.393, 19.95, 35.32, 42.76 },
		{ "Rock_03", "Rock", 70.643, -1.864, -9.832, 32.9, 34.45, 39.64 },
		{ "Rock_04", "Rock", 108.562, 1.879, -10.146, 47.18, 20.35, 39.84 },
		{ "Bronze_bronze_01", "Bronze", 62.16, 2.499, -12.026, 52.87, 22.09, 40.03 },
		{ "OldStone_cut_01", "OldStone", 30.062, -1.95, -2.339, 60.57, 36.04, 15.58 },
		{ "OldStone_cut_02", "OldStone", 54.309, -1.95, -8.06, 17.82, 36.04, 4.14 },
		{ "OldStone_cut_03", "OldStone", 62.439, -1.95, -8.524, 6.53, 36.04, 3.05 },
		{ "OldStone_cut_04", "OldStone", 64.33, -1.95, -8.645, 5.7, 36.04, 2.97 },
		{ "OldStone_cut_05", "OldStone", 65.365, -2.9, -8.708, 4.71, 34.14, 2.96 },
		{ "OldStone_cut_06", "OldStone", 66.034, -1.95, -8.738, 3.37, 32.24, 2.66 },
		{ "OldStone_cut_07", "OldStone", 67.296, 7.48, -8.825, 0.6, 13.1, 2.73 },
		{ "OldStone_cut_08", "OldStone", 67.656, 7.55, -8.892, 0.13, 1.84, 2.6 },
		{ "OldStone_cut_09", "OldStone", 99.144, 8.65, 0.733, 62.86, 4.04, 16.93 },
		{ "OldStone_cut_10", "OldStone", 130.673, 5.44, 4, 0.2, 10.7, 10.9 },
		{ "OldStone_cut_11", "OldStone", 131.46, 5.44, 4, 1.53, 10.7, 10.9 },
		{ "Crystal_gem_01", "Crystal", 69.261, 0.094, 3.174, 31.59, 5.59, 13.91 },
		{ "Iron_iron_01", "Iron", 32.856, 2.628, -11.887, 40.71, 22.16, 40.11 },
		{ "Iron_iron_02", "Iron", 57.612, 2.49, -10.757, 9.88, 22.43, 28.38 },
		{ "Iron_iron_03", "Iron", 90.709, -0.345, -5.434, 57.58, 16.81, 27.37 },
		{ "Timber_wood_01", "Timber", 36.381, -0.081, -12.194, 47.08, 17.67, 40.87 },
		{ "Timber_wood_02", "Timber", 88.978, 0.588, -9.846, 60.36, 19.05, 38.41 },
		{ "Move_gate_bronze", "Bronze", 0, -2.55, 0.146, 10.21, 17.5, 1.31, "gate" },
	},
	RedCistern = {
		{ "Floor_01", "Floor", 14.777, -5.465, 13.184, 27.55, 12.97, 36.01 },
		{ "Floor_02", "Floor", 46.049, -5.872, 11.635, 50.1, 12.31, 41.21 },
		{ "Floor_03", "Floor", 90.152, -5.517, 12.238, 44.83, 13.05, 42.1 },
		{ "Floor_04", "Floor", 125.476, -1.84, 13.982, 29.01, 5.76, 38.49 },
		{ "Rock_01", "Rock", 22.934, -0.566, 13.356, 45.86, 22.77, 37.96 },
		{ "Rock_02", "Rock", 55.024, 0.547, 11.359, 30.75, 25.12, 41.76 },
		{ "Rock_03", "Rock", 80.189, 0.642, 12.025, 29.87, 25.36, 43.09 },
		{ "Rock_04", "Rock", 101.845, -0.478, 16.059, 23.26, 23.1, 35.37 },
		{ "Rock_05", "Rock", 125.809, 3.586, 13.863, 28.36, 15.38, 38.94 },
		{ "OldStone_cut_01", "OldStone", 14.37, -0.755, 11.062, 29.19, 22.11, 33.42 },
		{ "OldStone_cut_02", "OldStone", 47.613, 0.45, 11.667, 40.89, 26.1, 41.57 },
		{ "OldStone_cut_03", "OldStone", 92.645, 0.45, 12.271, 37.64, 26.1, 42.9 },
		{ "OldStone_cut_04", "OldStone", 125.114, 4.275, 11.386, 30.22, 13.23, 34.07 },
		{ "Iron_iron_01", "Iron", 37.011, 3.02, 2.617, 49.02, 19.44, 13.2 },
		{ "Iron_iron_02", "Iron", 71.055, -0.38, 0.754, 19.77, 12.64, 16.93 },
		{ "Iron_iron_03", "Iron", 104.01, 9.058, 1.845, 46.98, 9.22, 3.83 },
		{ "OldStone_statue_01", "OldStone", 57.683, -6.178, 8.721, 31.09, 12.33, 33.03 },
		{ "OldStone_statue_02", "OldStone", 81.683, -6.229, 9.417, 25.81, 12.24, 34.56 },
		{ "Timber_wood_01", "Timber", 37.214, 1.2, 1.59, 48.75, 12.32, 15.35 },
		{ "Timber_wood_02", "Timber", 64.809, -4.8, -0.273, 12.47, 0.32, 19.08 },
		{ "Timber_wood_03", "Timber", 99.043, 1.47, -1.975, 56.23, 12.86, 15.67 },
		{ "Move_wheel_iron", "Iron", -0.002, 0, -0.416, 3.64, 3.67, 2.21, "wheel" },
		{ "Move_wheel2_iron", "Iron", -0.002, 0, -0.416, 3.64, 3.67, 2.21, "wheel2" },
	},
	RootWater = {
		{ "Floor_01", "Floor", 15.247, -2.387, 13.343, 28.49, 10.57, 37.06 },
		{ "Floor_02", "Floor", 50.6, -10.106, 11.354, 47.87, 16.05, 41.08 },
		{ "Floor_03", "Floor", 90.338, -0.57, -11.269, 42.11, 35.12, 44.08 },
		{ "Floor_04", "Floor", 122.389, -3.21, -13.6, 27.18, 8.58, 38.78 },
		{ "Rock_01", "Rock", 23.984, 1.623, 13.326, 48.1, 18.77, 39.17 },
		{ "Rock_02", "Rock", 58.045, -0.313, 11.322, 27.15, 35.55, 41.94 },
		{ "Rock_03", "Rock", 80.382, -0.075, -11.035, 27.77, 35.94, 44.57 },
		{ "Rock_04", "Rock", 112.362, 1.95, -13.822, 47.29, 19.67, 40.05 },
		{ "Crystal_gem_01", "Crystal", 75.079, 1.436, -6.504, 36.28, 6.13, 34.89 },
		{ "Iron_iron_01", "Iron", 13, 6.335, -4.148, 1, 2.07, 1 },
		{ "MushStem_mush_01", "MushStem", 63.993, -6.029, 15.962, 48.75, 5.69, 29.44 },
		{ "MushStem_mush_02", "MushStem", 91.431, -5.644, -14.968, 18.48, 6.44, 33.15 },
		{ "MushGill_mush_01", "MushGill", 63.698, -3.94, 17.114, 50.67, 2.93, 29 },
		{ "MushGill_mush_02", "MushGill", 74.867, -3.577, -14.607, 54.14, 2.5, 35.71 },
		{ "MushCap_mush_01", "MushCap", 63.712, -3.876, 17.126, 50.7, 3.02, 28.98 },
		{ "MushCap_mush_02", "MushCap", 74.867, -3.193, -14.631, 54.14, 3.22, 35.66 },
		{ "Root_root_01", "Root", 28.98, 4.689, 10.644, 58.91, 28.13, 45.53 },
		{ "Root_root_02", "Root", 62.309, -0.041, 5.088, 13.04, 37.78, 34.42 },
		{ "Root_root_03", "Root", 72.108, 0.006, 0.826, 15.91, 37.5, 27.12 },
		{ "Root_root_04", "Root", 106.602, 3.634, -10.025, 60.07, 30.55, 48.75 },
		{ "Timber_wood_01", "Timber", 12.952, 7.2, -5.248, 0.22, 0.32, 3 },
		{ "Timber_wood_02", "Timber", 13.048, 7.2, -5.248, 0.22, 0.32, 3 },
		{ "Timber_wood_03", "Timber", 13.16, 7.2, -5.248, 0, 0.13, 3 },
		{ "Timber_wood_04", "Timber", 79.685, -9.8, -2.76, 0, 17.4, 0.66 },
		{ "Timber_wood_05", "Timber", 80.135, -9.8, 0.846, 0.9, 17.4, 8.8 },
		{ "Timber_wood_06", "Timber", 80.431, -9.8, 0.835, 1.25, 17.4, 8.82 },
		{ "Move_raft_wood", "Timber", -11.217, 0.138, 0.173, 22.02, 1.18, 6.31, "raft" },
		{ "Move_raft_rope", "Rope", -11.1, 0.538, 0.174, 20.2, 0.8, 4.51, "raft" },
	},
	NeedleLake = {
		{ "Floor_01", "Floor", 15.524, -5.14, -12.338, 29.05, 18.14, 37.38 },
		{ "Floor_02", "Floor", 48.856, -10.015, -12.062, 45.62, 10.09, 41.39 },
		{ "Floor_03", "Floor", 81.996, -7.591, -11.981, 31.96, 15.14, 42.09 },
		{ "Floor_04", "Floor", 108.826, -7.46, -16.809, 29.52, 14.98, 33.38 },
		{ "Floor_05", "Floor", 129.506, -2.133, -13.491, 28.97, 4.6, 37.22 },
		{ "Rock_01", "Rock", 13.522, -1.474, -12.353, 27.02, 25.16, 37.41 },
		{ "Rock_02", "Rock", 34.692, -2.349, -14.171, 29.18, 25.3, 37.17 },
		{ "Rock_03", "Rock", 61.594, 0.582, -11.352, 32.94, 31.25, 40.83 },
		{ "Rock_04", "Rock", 85.803, 0.239, -12.23, 22.16, 30.67, 42.59 },
		{ "Rock_05", "Rock", 105.909, -2.688, -16.845, 22.76, 24.76, 34.68 },
		{ "Rock_06", "Rock", 129.193, 2.856, -13.791, 29.67, 14.58, 40.5 },
		{ "OldStone_cut_01", "OldStone", 42.618, 0.419, -8.099, 50.68, 32.22, 31.2 },
		{ "OldStone_cut_02", "OldStone", 76.866, 3.124, -6.501, 19.44, 28.2, 29.82 },
		{ "OldStone_cut_03", "OldStone", 104.04, -0.829, -12.938, 42.09, 30.28, 38.45 },
		{ "Iron_iron_01", "Iron", 13, 6.335, -3.9, 1, 2.07, 1 },
		{ "Iron_iron_02", "Iron", 90.001, -8.665, -30.546, 1, 2.07, 1 },
		{ "Iron_iron_03", "Iron", 112.238, -1.6, -4.82, 38.52, 16.2, 16.8 },
		{ "MushStem_mush_01", "MushStem", 73.107, -2.713, -1.69, 19.85, 11.69, 13.68 },
		{ "MushGill_mush_01", "MushGill", 72.322, -0.715, -1.665, 23.76, 7.98, 17.07 },
		{ "MushCap_mush_01", "MushCap", 72.322, -0.126, -1.665, 23.76, 9.12, 17.07 },
		{ "Timber_wood_01", "Timber", 6.619, 4.466, -0.65, 13.08, 10.17, 11.7 },
		{ "Timber_wood_02", "Timber", 20.305, 4.466, -3.923, 14.48, 10.17, 5.15 },
		{ "Timber_wood_03", "Timber", 22.458, 4.466, -3.524, 10.18, 10.17, 4.36 },
		{ "Timber_wood_04", "Timber", 56.369, 2.875, -11.272, 60.06, 13.35, 19.85 },
		{ "Timber_wood_05", "Timber", 89.823, 0.27, -25.583, 6.86, 16.46, 14.51 },
		{ "Timber_wood_06", "Timber", 115.158, 0.36, -8.999, 57.53, 16.64, 29.36 },
		{ "Move_board_wood", "Timber", 0, -0.56, -0, 5.81, 9.9, 0.63, "board" },
		{ "Move_board_iron", "Iron", -0.008, -0.2, 0.35, 4.3, 10.4, 0.25, "board" },
		{ "Move_board_rope", "Rope", 0, 6.5, -0, 0.2, 3.4, 0.2, "board" },
	},
	BucketWell = {
		{ "Floor_01", "Floor", 21.504, 0.767, 15.914, 41.01, 2.47, 43.27 },
		{ "Floor_02", "Floor", 58.939, -26.076, 17.092, 33.94, 32.14, 41.48 },
		{ "Floor_03", "Floor", 85.364, -28.491, 14.403, 20.56, 22.81, 36.08 },
		{ "Floor_04", "Floor", 106.375, -27.491, 17.555, 28.41, 9.01, 31.91 },
		{ "Floor_05", "Floor", 129.993, -24.293, 13.298, 27.98, 0.8, 37.89 },
		{ "Rock_01", "Rock", 22.439, -12.448, 16.063, 44.87, 41.41, 44.96 },
		{ "Rock_02", "Rock", 22.007, 10.165, 15.959, 44.13, 9.99, 44.75 },
		{ "Rock_03", "Rock", 53.995, -29.851, 18.213, 21.98, 24.59, 42.31 },
		{ "Rock_04", "Rock", 53.243, -4.599, 28.161, 20.88, 38.4, 20.76 },
		{ "Rock_05", "Rock", 76.818, -19.04, 15.732, 32.35, 45.94, 40.06 },
		{ "Rock_06", "Rock", 103.662, -23.028, 15.697, 28.84, 20.11, 36.48 },
		{ "Rock_07", "Rock", 129.658, -18.876, 13.52, 28.72, 11.63, 39.93 },
		{ "OldStone_cut_01", "OldStone", 47.024, -8.176, 27.958, 17.4, 46.34, 15.57 },
		{ "Crystal_gem_01", "Crystal", 71.676, -26.003, 9.589, 55.97, 23.63, 27.39 },
		{ "Crystal_gem_02", "Crystal", 112.878, -18.803, 16.38, 31.65, 8.94, 38.1 },
		{ "CrystalGlow_glow_01", "CrystalGlow", 70.588, -27.071, 9.636, 52.54, 21.88, 28.22 },
		{ "CrystalGlow_glow_02", "CrystalGlow", 110.454, -17.895, 16.907, 30.75, 7.97, 34.02 },
		{ "Iron_iron_01", "Iron", 21.664, 6.335, 15.736, 18.33, 2.07, 39.98 },
		{ "Iron_iron_02", "Iron", 31.078, 6.335, 35.228, 0.5, 2.07, 1 },
		{ "Iron_iron_03", "Iron", 31.22, 6.045, 35.228, 0.22, 1.49, 0.71 },
		{ "Iron_iron_04", "Iron", 31.227, 6.045, 35.228, 0.2, 1.49, 0.71 },
		{ "Iron_iron_05", "Iron", 130.573, -18.525, 3.246, 0.15, 1.49, 0.71 },
		{ "Iron_iron_06", "Iron", 130.609, -18.525, 3.246, 0.22, 1.49, 0.71 },
		{ "Iron_iron_07", "Iron", 130.662, -18.55, 3.242, 0.12, 1.34, 0.7 },
		{ "Iron_iron_08", "Iron", 131, -18.235, 3.246, 1, 2.07, 1 },
		{ "Rope_rope_01", "Rope", 40.519, 7.213, 28.264, 12.09, 6.38, 0.33 },
		{ "Timber_wood_01", "Timber", 18.728, 4.75, 15.737, 37.3, 11.52, 44.19 },
		{ "Timber_wood_02", "Timber", 41.704, 4.75, 25.007, 11.52, 11.52, 13.44 },
		{ "Timber_wood_03", "Timber", 47.433, 9.6, 28.101, 0.06, 0.9, 5.2 },
		{ "Timber_wood_04", "Timber", 47.459, 9.6, 25.731, 0.01, 0.9, 0.7 },
		{ "Timber_wood_05", "Timber", 115.102, -15.543, 6.872, 0, 1.05, 0.12 },
		{ "Timber_wood_06", "Timber", 115.351, -20.088, 6.395, 0.49, 10.14, 1.01 },
		{ "Timber_wood_07", "Timber", 115.793, -20.57, 6.433, 1.32, 9.24, 0.99 },
		{ "Timber_wood_08", "Timber", 120.315, -20.104, 6.592, 10.43, 10.17, 1.41 },
		{ "Timber_wood_09", "Timber", 127.424, -20.104, 1.048, 6.2, 10.17, 12.5 },
		{ "Timber_wood_10", "Timber", 136.76, -20.104, 0.323, 14.32, 10.17, 11.05 },
		{ "Move_ladder_wood", "Timber", 0, -19.2, -0, 0.32, 36.24, 2.3, "ladder" },
		{ "Move_ladder_rope", "Rope", 0.001, -19.251, -0.011, 0.27, 38.5, 2.24, "ladder" },
	},
}
local OPENINGS = { -- pieces of the mines with their doorway: name, surface, place, size
	{ "LeadCave__Rock_way_shield", "Rock", 143.986, -10.934, 42.861, 11.68, 10.83, 7.48 },
	{ "LeadCave__Rock_way_needle", "Rock", 175.243, -2.85, 3.98, 14.71, 10.84, 11.69 },
	{ "LeadCave__Floor_09", "Floor", 137.91, 12.907, 24.847, 74.36, 62.21, 37.83 },
	{ "LeadCave__Rock_13", "Rock", 151.567, -3.771, 24.14, 49.31, 27.64, 39.24 },
	{ "LeadCave__Rock_16", "Rock", 155.065, 25.01, -25.069, 51.95, 66.23, 63.87 },
	{ "EmeraldCave__Rock_way_shield", "Rock", -9.259, -23.24, -0, 10.68, 10.84, 11.65 },
	{ "EmeraldCave__Rock_way_cistern", "Rock", 114.012, -36.37, -4.02, 9.18, 10.84, 11.69 },
	{ "EmeraldCave__Crystal_gem_07", "Crystal", 89.602, -49.127, -20.726, 45.77, 27.76, 36.66 },
	{ "EmeraldCave__Floor_01", "Floor", -11.523, -12.994, 0.448, 38.84, 34.03, 41.42 },
	{ "EmeraldCave__Rock_03", "Rock", 27.934, 8.769, 19.378, 73.88, 75.75, 35.07 },
	{ "EmeraldCave__Rock_04", "Rock", 27.016, -14.573, -15.484, 72.57, 30.37, 40.43 },
	{ "EmeraldCave__Rock_05", "Rock", 88.311, -48.521, 19.31, 54.19, 31.06, 39.82 },
	{ "EmeraldCave__Rock_06", "Rock", 86.237, -1.571, 19.228, 53.48, 67.08, 40.23 },
	{ "EmeraldCave__Rock_07", "Rock", 88.14, -47.999, -17.321, 54.31, 30.79, 42.78 },
	{ "EmeraldCave__Rock_08", "Rock", 86.691, -19.593, -17.693, 51.48, 33.37, 41.09 },
	{ "CoalCave__Rock_way_needle", "Rock", 48, -244.48, -61.223, 11.65, 10.84, 10.75 },
	{ "CoalCave__Timber_wood_01", "Timber", 22.356, -251.756, -25.5, 57.31, 20.49, 63.6 },
	{ "CoalCave__Timber_wood_02", "Timber", 28.398, -130, -18.671, 69.4, 264, 77.26 },
	{ "CoalCave__Rock_40", "Rock", 52.947, -271.332, -34.811, 34.37, 65.3, 60.97 },
	{ "CoalCave__Rock_43", "Rock", 74.262, -218.246, -57.318, 66.08, 46.77, 32.35 },
	{ "RubyCave__Rock_way_cistern", "Rock", -144, 24.17, -40.958, 11.65, 10.84, 11.28 },
	{ "RubyCave__Timber_nwood_02", "Timber", -146.963, 21.741, -14.482, 72.72, 41.35, 34.68 },
	{ "RubyCave__Floor_02", "Floor", -161.81, 26.379, -18.024, 48.37, 19.29, 40.43 },
	{ "RubyCave__Rock_08", "Rock", -164.044, 32.987, -18.642, 44.43, 28.55, 42.01 },
	{ "RubyCave__Rock_09", "Rock", -123.643, 29.448, -34.189, 42.94, 68.6, 71.09 },
	{ "AmethystCave__Rock_way_root", "Rock", 176, 36.91, -11.89, 11.65, 10.84, 13.42 },
	{ "AmethystCave__Rock_way_hoist", "Rock", -57.209, 10.08, 36.02, 10.78, 10.84, 11.69 },
	{ "AmethystCave__Floor_03", "Floor", -52.891, 5.833, 36.043, 12.19, 9.61, 56.1 },
	{ "AmethystCave__Floor_13", "Floor", 189.068, 36.458, 12.308, 37.96, 81.59, 68.76 },
	{ "AmethystCave__Rock_03", "Rock", -22.978, 7.072, 40.479, 72.29, 31.88, 46.84 },
	{ "AmethystCave__Rock_18", "Rock", 175.191, 52.773, 9.9, 75.63, 124.58, 74.16 },
	{ "SapphireCave__Rock_way_root", "Rock", 168, -14.73, -16.282, 11.65, 10.84, 12.64 },
	{ "SapphireCave__Floor_04", "Floor", 143.846, -34.082, -0.048, 76.31, 32.2, 70.17 },
	{ "SapphireCave__Rock_08", "Rock", 161.192, -26.225, -14.308, 44.37, 47.55, 29.92 },
	{ "HearthholmDelve__Rock_way_hoist", "Rock", 60, -16.35, -17.96, 11.65, 10.84, 9.28 },
	{ "HearthholmDelve__CopperOre_vein1_01", "CopperOre", 68.127, -18.668, -14.712, 7.79, 3.86, 4.18 },
	{ "HearthholmDelve__Timber_wood_10", "Timber", 35.215, -24.209, 0.368, 37.47, 26.06, 66.6 },
	{ "HearthholmDelve__Floor_24", "Floor", 58.234, -38.614, -3.121, 40.31, 45.09, 32.26 },
	{ "HearthholmDelve__Floor_27", "Floor", 46.244, 10.012, -20.089, 64.29, 54.02, 38.78 },
	{ "HearthholmDelve__Rock_31", "Rock", 54.485, -38.124, -17.815, 48.87, 57.8, 31.97 },
	{ "HearthholmDelve__Rock_33", "Rock", 37.33, 4.448, -21.951, 69.78, 31.2, 41.72 },
}
local ServerStorage = game:GetService("ServerStorage")
local AssetService = game:GetService("AssetService")
local MaterialService = game:GetService("MaterialService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local models, mines = ServerStorage:FindFirstChild("MineModels"), ReplicatedStorage:FindFirstChild("Mines")
local faults = {}
local function fault(...) table.insert(faults, string.format(...)) end
if not (models and mines) then error("[joins] the seven mines are not in this file") end
if game:GetService("RunService"):IsRunning() then error("[joins] stop the playtest first") end

local function scriptAt(path)
	local at = game
	for name in path:gmatch("[^%.]+") do
		at = at and (at == game and game:GetService(name) or at:FindFirstChild(name))
	end
	return at
end
local function plain(s) return (s:gsub("\r\n", "\n")) end
local function count(s, what)
	local n, from = 0, 1
	while true do
		local a, b = s:find(what, from, true)
		if not a then return n, n end
		n, from = n + 1, b + 1
	end
end
-- what a script would read after its patches; forwards or back
local function patched(path, back)
	local s = scriptAt(path)
	if not s then fault("no script %s", path) return nil end
	local source, changed = plain(s.Source), 0
	for i, p in ipairs(PATCHES) do
		if p[1] == path then
			local old, new = back and p[3] or p[2], back and p[2] or p[3]
			if (count(source, p[3]) > 0) ~= (back == true) then continue end -- is so already
			if count(source, old) ~= 1 then
				fault("%s: text %d stands there %d times: %s", path, i, count(source, old), old:sub(1, 60))
				continue
			end
			local a, b = source:find(old, 1, true)
			source, changed = source:sub(1, a - 1) .. new .. source:sub(b + 1), changed + 1
		end
	end
	return source, changed, s
end
local function write(back)
	local seen = {}
	for _, p in ipairs(PATCHES) do
		if not seen[p[1]] then
			seen[p[1]] = true
			local source, changed, s = patched(p[1], back)
			if s and changed > 0 then
				ScriptEditorService:UpdateSourceAsync(s, function() return source end)
				print(("[joins] %s: %d places changed"):format(p[1], changed))
			end
		end
	end
end

-- where an opening belongs: "LeadCave__Rock_13" is the piece Rock_13 of the Lead Cave; a Rock_way_ piece is new
local function home(name) return name:match("^(%w-)__(.+)$") end
local kept = ServerStorage:FindFirstChild("MineJoinUndo")

if MODE == "undo" then
	if not kept then error("[joins] nothing to undo") end
	for _, q in ipairs(OPENINGS) do
		local site, piece = home(q[1])
		local now = models[site]:FindFirstChild(piece)
		local was = kept:FindFirstChild(site) and kept[site]:FindFirstChild(piece)
		if now and (was or piece:find("^Rock_way_")) then now:Destroy() end
		if was then was.Parent = models[site] end
	end
	for site in pairs(PARTS) do
		if models:FindFirstChild(site) then models[site]:Destroy() end
		if mines.Data:FindFirstChild(site) then mines.Data[site]:Destroy() end
	end
	write(true)
	kept:Destroy()
	for _, f in ipairs(faults) do warn("[joins] " .. f) end
	print("[joins] undone")
	return
end

-- check ------------------------------------------------------------------------------------------------------------------
local source = ServerStorage:FindFirstChild("MineImport")
local found = {}
local function collect(file)
	local raw = source and source:FindFirstChild(file)
	found[file] = {}
	if not raw then fault("%s is not imported", file) return end
	for _, d in ipairs(raw:GetDescendants()) do
		if d:IsA("MeshPart") then found[file][(d.Name:gsub("%.%d+$", ""))] = d end
	end
end
local function wanted(file, list)
	collect(file)
	for _, q in ipairs(list) do
		local p = found[file][q[1]]
		if p then
			local d = p.Size - Vector3.new(math.max(q[6], 0.05), math.max(q[7], 0.05), math.max(q[8], 0.05))
			if d.Magnitude > 0.3 then fault("%s %s has another size: import it at scale 1", file, q[1]) end
		elseif next(found[file]) then
			fault("%s: %s is missing", file, q[1])
		end
	end
end
for site, list in pairs(PARTS) do wanted(site, list) end
wanted("MineOpenings", OPENINGS)
for _, q in ipairs(OPENINGS) do
	local site, piece = home(q[1])
	local was = models:FindFirstChild(site) and models[site]:FindFirstChild(piece)
	if not was and not piece:find("^Rock_way_") then fault("%s has no piece %s", site, piece) end
	if was and piece:find("^Rock_way_") then fault("%s has its doorway %s already: run undo first", site, piece) end
end
local done = {}
for _, p in ipairs(PATCHES) do
	if not done[p[1]] then
		done[p[1]] = true
		patched(p[1], false)
	end
end
if not game:GetService("ServerScriptService"):FindFirstChild("PassageService") then fault("the Passage service is not in") end
-- nothing of the world may stand in a way, and every way needs ground over it
do
	local spots = loadstring(plain(mines.MineConfig.Source))().Spots
	local function spot(site)
		local n = spots[site]
		return CFrame.new(n[1], n[2], n[3]) * CFrame.Angles(0, n[4] * math.pi / 2, 0)
	end
	local map = workspace:FindFirstChild("ElysiumMap")
	local look, up = OverlapParams.new(), RaycastParams.new()
	look.MaxParts = 40
	up.FilterType, up.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { map }
	local copies = {
		{ way = "ShieldPool", mine = "LeadCave", at = { 144, -16.05, 44 }, turn = 3 },
		{ way = "ShieldPool", mine = "EmeraldCave", at = { -12, -28.36, 0 }, turn = 4, far = true },
		{ way = "RedCistern", mine = "EmeraldCave", at = { 116, -41.49, -4 }, turn = 0 },
		{ way = "RedCistern", mine = "RubyCave", at = { -144, 19.05, -44 }, turn = 3, far = true },
		{ way = "RootWater", mine = "AmethystCave", at = { 176, 31.79, -16 }, turn = 1 },
		{ way = "RootWater", mine = "SapphireCave", at = { 168, -19.85, -20 }, turn = 3, far = true },
		{ way = "NeedleLake", mine = "CoalCave", at = { 48, -249.6, -64 }, turn = 1 },
		{ way = "NeedleLake", mine = "LeadCave", at = { 180, -7.97, 4 }, turn = 2, far = true },
		{ way = "BucketWell", mine = "HearthholmDelve", at = { 60, -21.47, -20 }, turn = 1 },
		{ way = "BucketWell", mine = "AmethystCave", at = { -60, 4.96, 36 }, turn = 4, far = true },
	}
	for _, c in ipairs(copies) do
		local data = loadstring(DATA[c.way])()
		local last, air = data.path[#data.path], data.air
		local at = spot(c.mine) * CFrame.new(c.at[1], c.at[2], c.at[3]) * CFrame.Angles(0, c.turn * math.pi / 2, 0)
		if c.far then at = at * CFrame.new(-last[1], -last[2], -last[3]) end
		local names, thin = {}, 0
		for i = 1, #air, 6 do
			local middle = at * CFrame.new(air[i] + air[i + 3] / 2, air[i + 1] + air[i + 4] / 2, air[i + 2] + air[i + 5] / 2)
			for _, p in ipairs(workspace:GetPartBoundsInBox(middle, Vector3.new(air[i + 3] - 1, air[i + 4] - 1, air[i + 5] - 1), look)) do
				if p.Transparency < 1 and not (p:IsA("MeshPart") and p.Size.Magnitude > 200) then names[p:GetFullName()] = true end
			end
			local h = workspace:Raycast(middle.Position + Vector3.new(0, 400, 0), Vector3.new(0, -400, 0), up)
			if not h then thin += 1 end
		end
		local n = 0
		for name in pairs(names) do
			n += 1
			if n <= 3 then print(("[joins] look at it: %s stands in %s at %s"):format(name, c.way, c.mine)) end
		end
		print(("[joins] %s at %s: %d things in the way, %d of %d boxes without ground over them"):format(c.way, c.mine, n, thin, #air / 6))
	end
end
for _, f in ipairs(faults) do warn("[joins] " .. f) end
if MODE ~= "install" then
	print(("[joins] check: %d faults. Nothing was changed."):format(#faults))
	return
end
if #faults > 0 then error("[joins] not installed: first the faults above") end

-- install ----------------------------------------------------------------------------------------------------------------
if not kept then
	kept = Instance.new("Folder")
	kept.Name = "MineJoinUndo"
	kept.Parent = ServerStorage
end
write(false)
for site, text in pairs(DATA) do
	local s = mines.Data:FindFirstChild(site) or Instance.new("ModuleScript")
	s.Name, s.Source = site, text
	s.Parent = mines.Data
end
local G = loadstring(plain(mines.MineConfig.Source))()
local SOLID = { exact = Enum.CollisionFidelity.PreciseConvexDecomposition, hull = Enum.CollisionFidelity.Hull, none = Enum.CollisionFidelity.Box }
local function rgb(c) return Color3.fromRGB(c[1], c[2], c[3]) end
local soft = {}
local function shape(raw, name, q)
	local s = G.Surfaces[q[2]]
	local p = raw:Clone()
	p:ClearAllChildren()
	local size = Vector3.new(math.max(q[6], 0.05), math.max(q[7], 0.05), math.max(q[8], 0.05))
	p.Name, p.Size = name, size
	p.CFrame = CFrame.new(q[3], q[4], q[5]) * CFrame.Angles(0, math.pi, 0) -- the importer lays every shape down half a turn round
	p.Anchored, p.CanTouch, p.Massless = true, false, false
	local ok, made = pcall(function() -- the property alone does not change the real collision: the mesh has to be made with it
		return AssetService:CreateMeshPartAsync(p.MeshContent, { CollisionFidelity = SOLID[s.solid], RenderFidelity = s.fine and Enum.RenderFidelity.Precise or Enum.RenderFidelity.Automatic })
	end)
	if ok then
		p:ApplyMesh(made)
		p.Size = size
	else
		table.insert(soft, name)
	end
	return p, s
end
for site, list in pairs(PARTS) do
	local look = loadstring(DATA[site])().look
	local model, pieces = Instance.new("Model"), Instance.new("Folder")
	model.Name, pieces.Name = site, "Pieces"
	pieces.Parent = model
	for _, q in ipairs(list) do
		local p, s = shape(found[site][q[1]], q[1], q)
		p.Color = rgb(type(s.colour) == "string" and look[s.colour] or s.colour)
		p.Material = Enum.Material[s.material]
		local stone = s.own == "MineRock" and look.stone
		if stone and MaterialService:FindFirstChild(stone, true) then
			p.MaterialVariant, p.Color = stone, rgb(look.tint)
		elseif s.own and MaterialService:FindFirstChild(s.own, true) then
			p.MaterialVariant = s.own
			if s.tint then p.Color = rgb(s.tint) end
		end
		local picture = s.picture and ServerStorage:FindFirstChild(s.picture)
		if picture then
			local own = picture:Clone()
			if s.tint then own.Color = rgb(s.tint) end
			own.Parent = p
		end
		p.Reflectance = s.shine or 0
		p.CanCollide = s.solid ~= "none"
		p.CanQuery, p.CastShadow = p.CanCollide, p.CanCollide
		if q[9] then
			local m = pieces:FindFirstChild(q[9])
			if not m then
				m = Instance.new("Model")
				m.Name, m.WorldPivot = q[9], CFrame.new()
				m.Parent = pieces
			end
			p:SetAttribute("Solid", p.CanCollide or nil)
			p.Parent = m
		else
			p.Parent = model
		end
	end
	model.WorldPivot = CFrame.new()
	local old = models:FindFirstChild(site)
	if old then old:Destroy() end
	model.Parent = models
	print(("[joins] %s: %d parts"):format(site, #list))
end
-- the pieces with a doorway look like the ones they replace, whatever was done to those since
local function dress(p, like)
	for _, k in ipairs({ "Color", "Material", "MaterialVariant", "Reflectance", "CastShadow", "CanCollide", "CanQuery", "CanTouch", "Transparency" }) do p[k] = like[k] end
	for k, v in pairs(like:GetAttributes()) do p:SetAttribute(k, v) end
	for _, c in ipairs(like:GetChildren()) do c:Clone().Parent = p end
end
local rock = {}
for _, sleeves in ipairs({ false, true }) do
	for _, q in ipairs(OPENINGS) do
		local site, piece = home(q[1])
		if (piece:find("^Rock_way_") ~= nil) == sleeves then
			local was = models[site]:FindFirstChild(piece)
			local p = shape(found.MineOpenings[q[1]], piece, q)
			local like = was or rock[site]
			dress(p, like)
			if was then
				if q[2] == "Rock" then rock[site] = was end
				local shelf = kept:FindFirstChild(site) or Instance.new("Folder")
				shelf.Name, shelf.Parent = site, kept
				was.Parent = shelf
			end
			p.Parent = models[site]
		end
	end
end
if #soft > 0 then warn("[joins] no exact collision for " .. table.concat(soft, " ")) end
print("[joins] in. Press Play: the output says that all seven ways stand; F2, Mines, lists them with Go, Deep and Open.")
