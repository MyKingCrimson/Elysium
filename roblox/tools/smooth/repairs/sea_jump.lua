-- Repair (Dec 30): the drawn sea worked out its whole grid in ONE frame whenever the camera jumped (a city gate, a Passage,
-- waking up, leaving a cave): 30 ms or more on the owner's PC. Now that work is spread, 3 ms a frame. Edit mode; safe to run twice.
local function patch(script_: any, edits: { { string } })
	local src = script_.Source
	if src:find("sea_jump", 1, true) then
		return script_.Name .. " had it already"
	end
	for n, e in edits do
		local a, b = src:find(e[1], 1, true)
		assert(a, script_.Name .. ": place " .. n .. " not found")
		assert(not src:find(e[1], b + 1, true), script_.Name .. ": place " .. n .. " twice")
		src = src:sub(1, a - 1) .. e[2] .. src:sub(b + 1)
	end
	script_.Source = src
	return script_.Name .. " repaired"
end
local RS, SP = game:GetService("ReplicatedStorage") :: any, (game:GetService("StarterPlayer") :: any).StarterPlayerScripts
local one = patch(RS.SeaSurface, {
	{ "function SeaSurface.follow(self: any, x: number, z: number): boolean", "-- rest, if given, is called between corners and may yield, so that a long jump can be spread over frames (sea_jump)\nfunction SeaSurface.follow(self: any, x: number, z: number, rest: (() -> ())?): boolean" },
	{ "\t\t\tspot = { place, look, self.level[i] <= 2 }\n", "\t\t\tspot = { place, look, self.level[i] <= 2 }\n\t\t\tif rest then\n\t\t\t\trest()\n\t\t\tend\n" },
})
local two = patch(SP.SeaRender, {
	{ "local PAINTED = {", [[
-- The same after a jump (a gate, a way between two places, waking up), a little every frame (sea_jump). The old water stays where it was until then.
local JUMP, SLICE = 100, 0.003 -- studs at once that count as a jump; seconds of work a frame
local catching: thread? = nil
local function catchUp()
	local began = os.clock()
	local function rest()
		if os.clock() - began > SLICE then
			coroutine.yield()
			began = os.clock()
		end
	end
	surface:follow(workspace.CurrentCamera.CFrame.X, workspace.CurrentCamera.CFrame.Z, rest)
	for _, ring in rings do
		for a = ring.a, ring.b, 48 do
			surface:move(SeaClock.now(), a, math.min(a + 47, ring.b))
			rest()
		end
		surface:slope(ring.a, ring.b)
		rest()
		vectors(from, ring.a, ring.b)
		vectors(to, ring.a, ring.b)
		paintAll(ring.a, ring.b)
		rest()
	end
	-- nobody sees the old water any more, so its pieces may move one by one
	for _, target in if foam then { foam, table.unpack(sheets) } else sheets do
		target.part.CFrame = CFrame.new(surface.cx + target.ox, -target.drop, surface.cz + target.oz)
		slidePicture(target)
		rest()
	end
	placeFar(SeaClock.now())
	coroutine.yield()
	local now = SeaClock.now()
	for _, ring in rings do
		ring.t0, ring.t1, ring.cursor = now, now + ring.period, ring.a
	end
end

-- true while the water is still being worked out
local function behind(now: number): boolean
	local at = workspace.CurrentCamera.CFrame.Position
	if not catching then
		local jumped = math.max(math.abs(at.X - surface.cx), math.abs(at.Z - surface.cz)) > JUMP
		if not jumped and folder and folder.Parent == workspace then
			return false
		end
		catching = coroutine.create(catchUp)
	end
	local ok, why = coroutine.resume(catching :: thread)
	if not ok then
		warn("SeaRender: catching up failed:", why)
		whole(now)
	elseif coroutine.status(catching :: thread) ~= "dead" then
		return true
	end
	catching = nil
	if folder then
		folder.Parent = workspace
	end
	return false
end

local PAINTED = {]] },
	{ "\tif hidden() then\n\t\tfolder.Parent = nil\n", "\tif hidden() then\n\t\tfolder.Parent, catching = nil, nil\n" },
	{ "\tif folder.Parent ~= workspace then\n\t\tfolder.Parent = workspace\n\t\twhole(now)\n\tend\n\tlightUp()\n\tgather()\n", "\tlightUp()\n\tgather()\n\tif behind(now) then\n\t\treturn\n\tend\n" },
	{ "\tcollars, spray, glints = nil, nil, nil\n", "\tcollars, spray, glints = nil, nil, nil\n\tcatching = nil\n" },
})
print("SEA JUMP", one, two)
return one .. ", " .. two
