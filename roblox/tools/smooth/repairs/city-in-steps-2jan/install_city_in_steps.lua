local MODE = "check" -- "check" changes nothing; "install"; "undo" takes exactly these places out again
-- Elysium: the city behind a gate is brought in earlier and evenly. Built by roblox/tools/smooth/repairs/city-in-steps-2jan/build_install.py. Edit mode, playtest file. No uploads.
-- Riding past Vessina's gate copied the whole inner city (53,000 pieces) in a few seconds and sent all of it at once. Nothing of the city is left out, and it stands at the same places.
if game:GetService("RunService"):IsRunning() then return "stopped, end Play first" end
local PLACES = {
	{ "ServerScriptService.CityGates",
[[
	prefetch = 450, -- studs from a gate at which its city starts loading
	keepNear = 700, -- a city]],
[[
	prefetch = 1500, -- studs from a gate at which its city starts loading
	keepNear = 1750, -- a city]] },
	{ "ServerScriptService.CityGates",
[[
	prestream = 400, -- [ElysiumBugfix] studs from a trigger at which its far side starts streaming to that player
]],
[[
	prestream = 400, -- [ElysiumBugfix] studs from a trigger at which its far side starts streaming to that player (on the way out of a city)
	-- on the way in the city arrives evenly: the spot round which it streams comes closer to the gate from outside, so the streets at the gate lie there first
	approach = 1200, -- studs from a gate at which that begins
	reach = 1280, -- Workspace.StreamingTargetRadius: how far round a spot the engine streams
	pace = 50, -- studs of city a second
	hurry = 250, -- the same for somebody closer than rushNear (an F2 journey ends right before a gate)
	rushNear = 120,
]] },
	{ "ServerScriptService.CityGates",
[[
	copyTime = 0.003, -- seconds of each frame spent on copying a city in
]],
[[
	copyTime = 0.003, -- seconds of each frame spent on copying a city in while somebody stands before its gate or waits behind it
	copyCalm = 0.001, -- the same while everybody is still farther than copyNear studs from its gates
	copyNear = 150,
]] },
	{ "ServerScriptService.CityGates",
[[
local cities: { [string]: CityState } = {}
]],
[[
local cities: { [string]: CityState } = {}
local gateAway: { [string]: number } = {} -- studs from the nearest player to the nearest gate of each city, once a second
]] },
	{ "ServerScriptService.CityGates",
[[
		-- a few milliseconds of copying per frame: big districts go in piece by piece, however deep they are nested
		local till = os.clock() + CONFIG.copyTime
]],
[[
		-- a little copying per frame: big districts go in piece by piece, however deep they are nested
		local function share(): number
			return if #s.waiters > 0 or next(s.inside) or (gateAway[name] or 0) < CONFIG.copyNear then CONFIG.copyTime else CONFIG.copyCalm
		end
		local till = os.clock() + share()
]] },
	{ "ServerScriptService.CityGates",
[[
				till = os.clock() + CONFIG.copyTime
]],
[[
				till = os.clock() + share()
]] },
	{ "ServerScriptService.CityGates",
[[
local focusOf: { [Player]: BasePart } = {}
local function setFocus(p: Player, part: BasePart?)
	local old = focusOf[p]
	if old == part then return end
	focusOf[p] = part :: any
	if part then pcall(function() p:AddReplicationFocus(part) end) end
	if old then pcall(function() p:RemoveReplicationFocus(old) end) end
end
Players.PlayerRemoving:Connect(function(p)
	focusOf[p] = nil
end)
]],
[[
-- far = the trigger on the other side; depth = studs of the land behind it that are within reach of the spot.
type Focus = { part: BasePart, far: BasePart, depth: number, into: boolean, speed: number }
local focusOf: { [Player]: Focus } = {}
local gliding = false
local function lay(f: Focus)
	-- a trigger looks into its city, so this is outside the walls until depth reaches the full radius
	f.part.Position = f.far.Position - f.far.CFrame.LookVector * (CONFIG.reach - f.depth)
end
local function glide()
	if gliding then return end
	gliding = true
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(0.25)
			local now, more = os.clock(), false
			for _, f in pairs(focusOf) do
				if f.depth < CONFIG.reach then
					f.depth = math.min(CONFIG.reach, f.depth + f.speed * (now - last))
					lay(f)
					more = true
				end
			end
			last = now
			if not more then break end
		end
		gliding = false
	end)
end
local function dropFocus(p: Player)
	local old = focusOf[p]
	if not old then return end
	focusOf[p] = nil
	pcall(function() p:RemoveReplicationFocus(old.part) end)
	old.part:Destroy()
end
local function setFocus(p: Player, far: BasePart?, into: boolean, away: number)
	local old = focusOf[p]
	if not far then dropFocus(p) return end
	local speed = if away < CONFIG.rushNear then CONFIG.hurry else CONFIG.pace
	if old and old.far == far then old.speed = speed return end
	-- the way out of a city, and the way back into the one just left, are wanted whole at once: most of it is here already
	local depth = if not into or (old and not old.into) then CONFIG.reach elseif old then old.depth else 0
	local part = Instance.new("Part")
	part.Name = "GateFocus"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Transparency, part.Size = 1, Vector3.one
	local f: Focus = { part = part, far = far, depth = depth, into = into, speed = speed }
	lay(f)
	part.Parent = workspace
	pcall(function() p:AddReplicationFocus(part) end) -- the new one first, so nothing both hold is let go between
	dropFocus(p)
	focusOf[p] = f
	if depth < CONFIG.reach then glide() end
end
Players.PlayerRemoving:Connect(dropFocus)
]] },
	{ "ServerScriptService.CityGates",
[[
		if b and b.d < CONFIG.prestream then
			local city, gate = b.part:GetAttribute("City") :: string?, b.part:GetAttribute("Gate") :: string?
			setFocus(p, city and gate and counterpart(b.tag == "CityGateEntry" and "CityGateExit" or "CityGateEntry", city, gate) or nil)
		elseif not b or b.d > CONFIG.prestream + 150 then
			setFocus(p, nil)
		end
]],
[[
		local into = b ~= nil and b.tag == "CityGateEntry"
		local from = if into then CONFIG.approach else CONFIG.prestream
		if b and b.d < from then
			local city, gate = b.part:GetAttribute("City") :: string?, b.part:GetAttribute("Gate") :: string?
			setFocus(p, city and gate and counterpart(into and "CityGateExit" or "CityGateEntry", city, gate) or nil, into, b.d)
		elseif not b or b.d > from + 150 then
			setFocus(p, nil, false, 0)
		end
]] },
	{ "ServerScriptService.CityGates",
[[
			if best < CONFIG.keepNear then
]],
[[
			gateAway[city] = best
			if best < CONFIG.keepNear then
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
