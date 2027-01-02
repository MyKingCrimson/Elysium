local MODE = "check" -- "check" changes nothing; "install"; "undo" takes exactly these places out again
-- Elysium: things that flashed in and out, second part. Built by roblox/tools/smooth/repairs/flicker-2jan-2/build_install.py. Edit mode, playtest file, after steps 1-26 and 4-33.
-- The eye gets used to light without jumps, rivers and painted land come in softly, walls are painted as they arrive, trees change more slowly, the water round a ship stays when the sea skips a beat. No uploads, nothing looks plainer.
if game:GetService("RunService"):IsRunning() then return "stopped, end Play first" end
local PLACES = {
	{ "ReplicatedStorage.LensFX",
[[
local used = 1 -- the light the eye is used to
]],
[[
local used = 1 -- the light the eye is used to
local seen = 1 -- the light there is, drawn out over CFG.Eye.Ease
]] },
	{ "ReplicatedStorage.LensFX",
[[
		ToLight = 1.5, -- seconds to get used to more light
]],
[[
		ToLight = 1.5, -- seconds to get used to more light
		Ease = 0.6, -- seconds: the open sky is counted with five rays, so the light itself goes in steps of a fifth and the whole screen jumped with each
]] },
	{ "ReplicatedStorage.LensFX",
[[
	local light = lightNow(directions)
	local time =]],
[[
	seen += (lightNow(directions) - seen) * math.min(1, dt / CFG.Eye.Ease)
	local light = seen
	local time =]] },
	{ "ReplicatedStorage.WaterSystem",
[[
	mp.Reflectance = if opts.name == "WineRiver" then 0.03 else 0.12
	mp.Parent = folder
]],
[[
	mp.Reflectance = if opts.name == "WineRiver" then 0.03 else 0.12
	-- not in the world yet: manageRivers shows it once it has its colours
]] },
	{ "ReplicatedStorage.WaterSystem",
[[
			rm.hidden[sg.part] = true
			sg.part.LocalTransparencyModifier = 1
]],
[[
			rm.hidden[sg.part] = true -- manageRivers hides them when this mesh is drawn
]] },
	{ "ReplicatedStorage.WaterSystem",
[[
	rm.hidden = { [p] = true }
	p.LocalTransparencyModifier = 1
]],
[[
	rm.hidden = { [p] = true }
]] },
	{ "ReplicatedStorage.WaterSystem",
[[
			rm.hidden[s] = true
			s.LocalTransparencyModifier = 1
]],
[[
			rm.hidden[s] = true
]] },
	{ "ReplicatedStorage.WaterSystem",
[[
		local old = riverMeshes
		riverMeshes = fresh
]],
[[
		local old = riverMeshes
		for _, rm in ipairs(fresh) do -- the new water has its colours before anyone sees it
			if not rm.part.Parent then
				updateRibbon(rm, serverNow())
				rm.part.Parent = folder
			end
		end
		riverMeshes = fresh
		task.wait() -- and it is drawn before the old water, or the plain piece of the map under it, goes
		task.wait()
]] },
	{ "ReplicatedStorage.WaterSystem",
[[
		-- pieces hidden by an old mesh but not by a new one show again
		for _, rm in ipairs(fresh) do
]],
[[
		-- pieces hidden by an old mesh but not by a new one show again
		for _, rm in ipairs(if riverMeshes == fresh then fresh else {}) do -- not when the water was stopped meanwhile
]] },
	{ "StarterPlayer.StarterPlayerScripts.PaintedSurfaces",
[[
function(d) if on() then add(root, d) end end)]],
[[
function(d)
			if not on() then return end
			if #queue == 0 and d:IsA("BasePart") then paint(d, root) else add(root, d) end -- at once: it waited in a second line here, the last come first, and stood plain meanwhile
		end)]] },
	{ "StarterPlayer.StarterPlayerScripts.MeadowGround",
[[
	Over = 0.25, -- seconds the old painting of a piece lies under the new one
]],
[[
	Over = 0.25, -- seconds the old painting of a piece lies under the new one
	Soft = 0.8, -- seconds in which the first painting of a piece comes up over its plain ground
]] },
	{ "StarterPlayer.StarterPlayerScripts.MeadowGround",
[[
local function breathe()
]],
[[
local function rise(done: { any }) -- the first painting of a piece: it stood there all at once
	local from = os.clock()
	local function step(): boolean
		local left = math.max(0, 1 - (os.clock() - from) / CFG.Soft)
		for _, m in done do m.part.LocalTransparencyModifier = left end
		return left > 0
	end
	if not step() then return end
	task.spawn(function()
		repeat task.wait() until not step()
	end)
end
local function breathe()
]] },
	{ "StarterPlayer.StarterPlayerScripts.MeadowGround",
[[
	for _, m in done do m.part.Parent = folder table.insert(cell.meshes, m) end
]],
[[
	if #old == 0 then rise(done) end
	for _, m in done do m.part.Parent = folder table.insert(cell.meshes, m) end
]] },
	{ "StarterPlayer.StarterPlayerScripts.ForestLOD",
[[
overlap = 0.88, fade = 0.7,]],
[[
overlap = 0.88, fade = 1.2,]] },
	{ "ReplicatedStorage.Ships.ShipSpray",
[[
passed: number, laid: boolean,]],
[[
passed: number, laid: boolean, missed: number,]] },
	{ "ReplicatedStorage.Ships.ShipSpray",
[[
passed = 0, laid = false,]],
[[
passed = 0, laid = false, missed = 0,]] },
	{ "ReplicatedStorage.Ships.ShipSpray",
[[
	d.laid = water:sea(pose, render.at, dt)
]],
[[
	if water:sea(pose, render.at, dt) then
		d.laid, d.missed = true, 0
	else -- one corner without fine sea is enough for a no: what is drawn stays for a moment, all of it went and came back at once
		d.missed += dt
		if d.missed > MISSES then
			d.laid = false
		end
	end
]] },
	{ "ReplicatedStorage.Ships.ShipSpray",
[[
-- First half of a step: the sea by her planks.
]],
[[
local MISSES = 0.6 -- seconds the water round a ship stays as it was while the fine sea has no answer

-- First half of a step: the sea by her planks.
]] },
	{ "ReplicatedStorage.Ships.ShipSpray",
[[
			return water:press(x, z, y)
		end
		writeSea(d)
]],
[[
			return water:press(x, z, y)
		end
		if d.missed == 0 then
			writeSea(d)
		end
]] },
	{ "ReplicatedStorage.Ships.ShipSpray",
[[
	if d.laid then
		water:fly(eye, dt)
]],
[[
	if d.laid and d.missed == 0 then
		water:fly(eye, dt)
]] },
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
