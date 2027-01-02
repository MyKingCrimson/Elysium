local MODE = "check" -- "check" changes nothing; "install"; "undo" takes exactly these places out again
-- Elysium: things that flashed in and out. Built by roblox/tools/smooth/repairs/flicker-2jan/build_install.py. Edit mode, playtest file, after step 4-20.
-- Trees keep a far shape until their own parts have come; painted land, crystals at cave mouths and the sea in a mine mouth change without a jump. No uploads, nothing looks plainer.
if game:GetService("RunService"):IsRunning() then return "stopped, end Play first" end
local PLACES = {
	{ "StarterPlayer.StarterPlayerScripts.ForestLOD", [=[
A tree that streams out keeps its far shape standing.
]=], [=[
A tree that streams out keeps its far shape standing.
-- The model of a tree is always on the client, its parts come and go: only a tree with trunk and leaves counts as there (Entry.here), until then another shape stands in.
]=] },
	{ "StarterPlayer.StarterPlayerScripts.ForestLOD", [=[
model: Model?, conn: RBXScriptConnection?,]=], [=[
model: Model?, here: boolean, conn: RBXScriptConnection?, left: RBXScriptConnection?,]=] },
	{ "StarterPlayer.StarterPlayerScripts.ForestLOD", [=[
model = nil, conn = nil, deep = false]=], [=[
model = nil, here = false, conn = nil, left = nil, deep = false]=] },
	{ "StarterPlayer.StarterPlayerScripts.ForestLOD", [=[
	if not e.model then return if not hasHorizon[e.name] or d <= CONFIG.horizon then 2 elseif d > CONFIG.crownOnly * (if e.level == 4 then CONFIG.overlap else 1) then 4 else 3 end
]=], [=[
	-- there or not, every tree goes by the same distances: nothing changes at the moment its model comes or goes
]=] },
	{ "StarterPlayer.StarterPlayerScripts.ForestLOD", [=[
	if hasNear[e.name] and Quality.GetLevel() >= CONFIG.nearQuality and not past(near + e.jitter * 0.5, 1) then return 0 end
	return 1
]=], [=[
	if hasNear[e.name] and Quality.GetLevel() >= CONFIG.nearQuality and not past(near + e.jitter * 0.5, 1) then return 0 end
	return if e.here then 1 else 2 -- its own parts are not there yet, or gone again: it was bare ground here, and then a tree all at once
]=] },
	{ "StarterPlayer.StarterPlayerScripts.ForestLOD", [=[
local function add(m: Instance)
]=], [=[
local function whole(m: Instance): boolean
	return m:FindFirstChild("Trunk") ~= nil and m:FindFirstChild("Leaves") ~= nil
end
local function add(m: Instance)
]=] },
	{ "StarterPlayer.StarterPlayerScripts.ForestLOD", [=[
	if e.conn then e.conn:Disconnect() end
	e.k[1] = nil :: any -- new parts]=], [=[
	if e.conn then e.conn:Disconnect() end
	if e.left then e.left:Disconnect() end
	e.k[1] = nil :: any -- new parts]=] },
	{ "StarterPlayer.StarterPlayerScripts.ForestLOD", [=[
	e.conn = m.ChildAdded:Connect(function(p) -- parts can stream in after their model
]=], [=[
	local was = e.here
	e.here = whole(m)
	if was and not e.here then settle(e) end
	e.left = m.ChildRemoved:Connect(function(p)
		if not e.here or e.model ~= m or (p.Name ~= "Trunk" and p.Name ~= "Leaves") or whole(m) then return end
		e.here = false
		if e.level == 1 or e.next == 1 then settle(e) end -- the stand-in is there in the same frame
	end)
	e.conn = m.ChildAdded:Connect(function(p) -- parts can stream in after their model
		if not e.here and whole(m) then e.here = true end -- the next round fades them in over the stand-in
]=] },
	{ "StarterPlayer.StarterPlayerScripts.ForestLOD", [=[
	if e.conn then e.conn:Disconnect() end
	e.model, e.conn, e.k[1] = nil, nil, nil :: any]=], [=[
	if e.conn then e.conn:Disconnect() end
	if e.left then e.left:Disconnect() end
	e.model, e.here, e.conn, e.left, e.k[1] = nil, false, nil, nil, nil :: any]=] },
	{ "StarterPlayer.StarterPlayerScripts.ForestLOD", [=[
local cursor = 0
RunService.Heartbeat]=], [=[
-- a shape drawn for the first time shows nothing until its mesh has been fetched: a whole kind of tree went away for a moment
task.spawn(function()
	pcall(function() game:GetService("ContentProvider"):PreloadAsync({ shapes, oldFar }) end)
end)

local cursor = 0
local last: Vector3? = nil -- where the camera was
RunService.Heartbeat]=] },
	{ "StarterPlayer.StarterPlayerScripts.ForestLOD", [=[
	while #incoming > 0 and os.clock() < stop do]=], [=[
	if last and (last - eye).Magnitude > 300 then -- a jump: the round below needs most of a second for all trees, those near are right at once
		for _, e in list do
			if (e.at - eye).Magnitude < 700 then settle(e) end
		end
	end
	last = eye
	while #incoming > 0 and os.clock() < stop do]=] },
	{ "StarterPlayer.StarterPlayerScripts.MeadowGround", [=[
	clear(cell)
	if not on() then
]=], [=[
	local old = cell.meshes -- the land that lies there stays until the new one has been drawn for some frames: it was bare in between
	cell.meshes = {}
	if #old > 0 then task.delay(CFG.Over, clear, { meshes = old }) end
	if not on() then
]=] },
	{ "StarterPlayer.StarterPlayerScripts.MeadowGround", [=[
	Full = 10, --]=], [=[
	Over = 0.25, -- seconds the old painting of a piece lies under the new one
	Full = 10, --]=] },
	{ "StarterPlayer.StarterPlayerScripts.MeadowGround", [=[
local function clear(cell: Cell)]=], [=[
local function clear(cell: any)]=] },
	{ "StarterPlayer.StarterPlayerScripts.CaveLook", [=[
every = 0.5, far = 260, near = 110, leave = 1.08, lowLevel = 3 } -- leave: what shows goes again a little further out than it came]=], [=[
every = 0.1, far = 260, near = 110, soft = 40, lowLevel = 3 } -- soft: studs over which they fade
local bright: { [Light]: number } = setmetatable({}, { __mode = "k" }) :: any -- what each lamp gives when it is fully there]=] },
	{ "StarterPlayer.StarterPlayerScripts.CaveLook", [=[
			local show = (p.Position - eye).Magnitude - math.max(p.Size.X, p.Size.Z) / 2 < reach * (if p.LocalTransparencyModifier < 0.5 then CONFIG.leave else 1)
			if low and p:GetAttribute("Kind") == "Soft" then show = false end
			p.LocalTransparencyModifier = if show then 0 else 1
			local l = p:FindFirstChildOfClass("PointLight")
			if l then l.Enabled = show end
]=], [=[
			local off = (p.Position - eye).Magnitude - math.max(p.Size.X, p.Size.Z) / 2
			local k = math.clamp((reach - off) / CONFIG.soft, 0, 1)
			if low and p:GetAttribute("Kind") == "Soft" then k = 0 end
			if p.LocalTransparencyModifier ~= 1 - k then p.LocalTransparencyModifier = 1 - k end
			local l = p:FindFirstChildOfClass("PointLight")
			if l then
				if not bright[l] then bright[l] = l.Brightness end
				if l.Enabled ~= (k > 0) then l.Enabled = k > 0 end
				if k > 0 and l.Brightness ~= bright[l] * k then l.Brightness = bright[l] * k end
			end
]=] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [=[
	if k > 0.5 and own and not sea then]=], [=[
	if k > 0.9 and own and not sea then -- not back before 0.7: whoever stood halfway down a mouth saw the sea come and go]=] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [=[
	elseif k <= 0.5 and sea then]=], [=[
	elseif k <= 0.7 and sea then]=] },
}
local function find(path: string): any
	local node: any = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (if node == game then game:GetService(part :: any) else node:FindFirstChild(part))
	end
	return node
end
local function count(text: string, what: string): number
	local n, at = 0, 1
	while true do
		local a, b = string.find(text, what, at, true)
		if not a then return n end
		n, at = n + 1, (b :: number) + 1
	end
end
local function swap(text: string, a: string, b: string): string
	local from, to = string.find(text, a, 1, true)
	return string.sub(text, 1, (from :: number) - 1) .. b .. string.sub(text, (to :: number) + 1)
end
local text: { [string]: string }, order, todo, done, wrong, absent = {}, {}, 0, 0, {}, {}
local from, to, step = 1, #PLACES, 1
if MODE == "undo" then from, to, step = #PLACES, 1, -1 end
for i = from, to, step do
	local path, old, new = PLACES[i][1], PLACES[i][2], PLACES[i][3]
	local script = find(path)
	if not script then absent[path] = true continue end -- a part of the game that is not in this file (the whale oil, say)
	if not text[path] then text[path] = script.Source table.insert(order, path) end
	if MODE == "undo" then old, new = new, old end
	local has, is = count(text[path], new), count(text[path], old)
	local inside = string.find(new, old, 1, true) ~= nil -- the new text may hold the old one, and the other way round
	local already = if inside then has == 1 else has == 1 and is == 0
	if MODE == "undo" and is == 0 then already = true elseif MODE == "undo" then already = false end
	if already then
		done += 1
	elseif is == 1 then
		text[path] = swap(text[path], old, new)
		todo += 1
	else
		table.insert(wrong, path .. ", place " .. i .. " (found " .. is .. " times)")
	end
end
local names = {}
for path in absent do table.insert(names, path) end
local say = ("%s: %d places to change, %d already done, %d don't fit%s"):format(MODE, todo, done, #wrong, if #names > 0 then ", not in this file: " .. table.concat(names, ", ") else "")
if #wrong > 0 then return say .. "\nDOES NOT FIT, nothing was changed:\n" .. table.concat(wrong, "\n") end
if MODE ~= "install" and MODE ~= "undo" then return say .. "\neverything fits, nothing was changed" end
for _, path in order do
	local script = find(path)
	if script.Source ~= text[path] then script.Source = text[path] end
end
for _, path in order do
	if find(path).Source ~= text[path] then return say .. "\nSTOPPED: " .. path .. " does not read back" end
end
return say .. "\n" .. (if MODE == "undo" then "taken out" else "installed") .. " and read back"
