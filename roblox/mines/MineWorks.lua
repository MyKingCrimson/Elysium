--!strict
-- Purpose: everything people move in a mine: gates and shortcuts, bridges, falling roofs, water, lifts, the stones that answer.
--   The server decides and holds the result; the movement in between is drawn by MineView on each player's machine.
-- Dependencies: MineConfig, MineRules, MinePlace, CraftService (levels, pickaxes, saved flags, gifts).
-- Public: start(S), state(site, id), force(site, id, open) for tests and the admin menu

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SSS = game:GetService("ServerScriptService")

local folder = ReplicatedStorage:WaitForChild("Mines")
local G = require(folder:WaitForChild("MineConfig")) :: any
local R = require(folder:WaitForChild("MineRules"))
local P = require(SSS:WaitForChild("MinePlace")) :: any

type Running = {
	rec: any, work: any, node: Configuration, pieces: { string }, parts: { BasePart }, total: number,
	open: boolean, busy: boolean, turn: number, solids: { BasePart }, center: Vector3,
	twin: Running?, -- the same thing in the other copy of a way between two mines: both always do the same
}

local M = {}
local S: any
local works: { [string]: { [string]: Running } } = {}
local lastUse: { [Player]: number } = {}
local event: RemoteEvent

local function rootOf(player: Player): BasePart?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum and hum.Health > 0 and char and char.PrimaryPart or nil
end

local function flags(player: Player): any
	local k = S.data(player)
	return k and k.book.flags
end
local function key(site: string, id: string): string return "mine_" .. site .. "_" .. id end

local function tierOf(player: Player): number
	local found = S.findPickaxe(player)
	return found and found.pick.tier or 0
end

-- one use each time, from close by: the prompt's own distance is checked again, a client may lie about it
local function allowed(player: Player, at: Vector3): boolean
	local root = rootOf(player)
	local now = os.clock()
	if not root or (root.Position - at).Magnitude > G.Ask + 6 then return false end
	if lastUse[player] and now - lastUse[player] < G.CallGap then return false end
	lastUse[player] = now
	return true
end

local function button(rec: any, at: { number }, text: string, thing: string, hold: number?, parent: Instance?): (ProximityPrompt, Vector3)
	local p = Instance.new("Part")
	p.Name = "Ask"
	p.Size = Vector3.new(1, 1, 1)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Transparency = true, false, false, false, 1
	p.CFrame = rec.origin * CFrame.new(at[1], at[2], at[3])
	local a = Instance.new("ProximityPrompt")
	a.ActionText, a.ObjectText = text, thing
	a.HoldDuration = hold or 0
	a.MaxActivationDistance = G.Ask
	a.RequiresLineOfSight = false
	a.Parent = p
	p.Parent = parent or rec.model
	return a, p.Position
end

local function nobodyNear(at: Vector3, clear: number?): boolean
	for _, player in ipairs(Players:GetPlayers()) do
		local root = rootOf(player)
		if root and (root.Position - at).Magnitude < (clear or G.Clear) then return false end
	end
	return true
end

---------------------------------------------------------------------------
-- Works
---------------------------------------------------------------------------
local function solid(run: Running, state: string)
	local rule = run.work.solid or "never"
	local on = rule == "moved" and state ~= "moving" or rule == "shut" and state == "shut" or rule == "open" and state == "open"
	for _, p in ipairs(run.solids) do p.CanCollide = on end
	for _, p in ipairs(run.parts) do p.CanCollide = false end
end

local function stand(run: Running, last: boolean)
	for _, name in ipairs(run.pieces) do
		local piece, poses = run.rec.pieces[name], run.rec.data.poses[name]
		if piece then piece:PivotTo(run.rec.origin * P.cframe(last and poses[#poses] or poses[1])) end
	end
end

local function shown(run: Running, open: boolean)
	-- a thing that is broken away is gone while open; a thing that grows is there only while open
	local hide = run.work.vanish and open or run.work.grow and not open
	if run.work.vanish or run.work.grow then
		for _, p in ipairs(run.solids) do p.Transparency = hide and 1 or p:GetAttribute("Clear") or 0 end
	end
	for _, p in ipairs(run.parts) do p.Transparency = open and 0 or 1 end
end

local function move(run: Running, open: boolean, led: boolean?)
	if run.twin and not led then move(run.twin, open, true) end
	run.turn += 1
	local mine = run.turn
	run.open, run.busy = open, true
	solid(run, "moving")
	local w = run.work
	run.node:SetAttribute("At", workspace:GetServerTimeNow())
	run.node:SetAttribute("Open", open)
	task.delay(run.total, function()
		if run.turn ~= mine then return end
		-- whoever stands where something heavy lands is put aside, never crushed
		if open and w.under and w.safe then
			local safe = run.rec.origin * CFrame.new(w.safe[1], w.safe[2], w.safe[3])
			for _, player in ipairs(Players:GetPlayers()) do
				local root = rootOf(player)
				if root and (root.Position - run.center).Magnitude < w.under and player.Character then player.Character:PivotTo(safe) end
			end
		end
		stand(run, open)
		shown(run, open)
		solid(run, open and "open" or "shut")
		run.busy = false
	end)
	if w.water then
		task.spawn(function()
			local steps = 24
			for i = 1, steps do
				task.wait(1)
				if run.turn ~= mine then return end
				for n, basin in ipairs(run.rec.data.water) do
					if basin.dry then
						local d = basin.level - basin.dry
						if open then
							local low = basin.level - d * i / steps -- whole cells of the grid: a thin slice of air clears nothing
							P.water(run.rec, basin, low, math.min(low + 9, basin.level + 1), false)
							run.rec.model:SetAttribute("Water" .. n, low) -- swimmers read it (Diving.InnerWater)
						else
							local high = basin.dry + d * i / steps
							P.water(run.rec, basin, math.max(high - 9, basin.dry), high, true)
							run.rec.model:SetAttribute("Water" .. n, high)
						end
					end
				end
			end
		end)
	end
	if open and w.open and not led then
		local function free(): boolean return nobodyNear(run.center, w.clear) and (not run.twin or nobodyNear(run.twin.center, w.clear)) end
		task.delay(w.open + run.total, function()
			while run.turn == mine and not free() do task.wait(3) end
			if run.turn == mine then move(run, false) end
		end)
	end
end

local function give(player: Player, run: Running)
	local gift = run.work.gift
	if not gift then return end
	local left = S.add(player, "Ore_" .. gift[1], gift[2])
	if left and left > 0 then S.notify(player, "Your pack is full. Some of it stays behind.") end
	S.save(player)
end

local function use(run: Running, player: Player, side: string)
	if run.busy then return end
	local w, id = run.work, key(run.rec.site, run.work.id)
	local f = flags(player)
	if not f then return end
	local saved = f[id] == true
	local ok, why = R.canOpen(w, side, saved, S.level(player, "Mining"), w.need and w.need.tier and tierOf(player) or 0)
	if not ok then
		S.notify(player, why)
		return
	end
	if run.open then return end
	if w.pay and not saved then -- laid down once, by whoever opens it for the first time
		if not S.remove(player, "Ore_" .. w.pay[1], w.pay[2]) then
			S.notify(player, w.pay[3])
			return
		end
	end
	if w.saved and not saved then
		f[id] = true
		if not w.once then S.notify(player, "This way stays open for you.") end
	end
	if w.said then S.notify(player, w.said) end
	move(run, true)
	give(player, run)
end

local function names(rec: any, list: { string }): { string }
	local out = {}
	for _, n in ipairs(list) do
		if n:sub(1, 1) == "@" then
			for _, m in ipairs(rec.data.groups[n:sub(2)] or {}) do table.insert(out, m) end
		else
			table.insert(out, n)
		end
	end
	return out
end

local function addWork(rec: any, w: any, home: Instance): Running
	local node = Instance.new("Configuration")
	node.Name = w.id
	node:SetAttribute("Open", false)
	local run: Running = { rec = rec, work = w, node = node, pieces = names(rec, w.pieces), parts = {}, total = 0.6, open = false, busy = false, turn = 0, solids = {},
		center = rec.origin * Vector3.new(unpack((w.at or w.ask or rec.data.marks.heart or { 0, 0, 0 }) :: { number })) }
	for _, name in ipairs(run.pieces) do
		local poses, piece = rec.data.poses[name], rec.pieces[name]
		if poses then run.total = math.max(run.total, poses[#poses][1]) end
		if piece then
			for _, p in ipairs(piece:GetDescendants()) do
				if p:IsA("BasePart") then
					if p.Transparency > 0 then p:SetAttribute("Clear", p.Transparency) end
					if p:GetAttribute("Solid") then table.insert(run.solids, p) elseif w.vanish or w.grow then table.insert(run.solids, p) end
				end
			end
		end
	end
	if w.grow then run.total = w.grow * #run.pieces + 1.2 end
	if w.water then run.total = math.max(run.total, 3) end
	for _, prefix in ipairs(w.parts or {}) do
		for _, p in ipairs(rec.model:GetDescendants()) do
			if p:IsA("BasePart") and p.Name:sub(1, #prefix) == prefix then table.insert(run.parts, p) end
		end
	end
	if w.climb then
		local trusses = rec.model:FindFirstChild("Ladders")
		for _, t in ipairs(trusses and trusses:GetChildren() or {}) do table.insert(run.solids, t) end
	end
	for i, at in pairs({ w.ask, w.near }) do
		local a, pos = button(rec, at, i == 2 and w.nearText or w.text, w.thing, w.hold)
		a.Triggered:Connect(function(player)
			if not allowed(player, pos) then return end
			local side = i == 1 and "far" or "near"
			if w.beyond then -- on a way the buttons may be reached round a gate: what counts is where the player is
				local q = rec.origin:PointToObjectSpace((rootOf(player) :: BasePart).Position)
				side = R.nearestOn(rec.data.path, q.X, q.Y, q.Z) > w.beyond and "far" or "near"
			end
			use(run, player, side)
		end)
	end
	shown(run, false)
	solid(run, "shut")
	node.Parent = home
	return run
end

---------------------------------------------------------------------------
-- Rides: a floor that really moves, so people stand on it
---------------------------------------------------------------------------
local GUARD = 9 -- height of the unseen sides of a ride on its way
local function addRide(rec: any, id: string, r: any, runs: { [string]: Running })
	local way = rec.data.rides[id]
	local piece: Model = rec.pieces[way.piece]
	if not (way and piece) then return end
	local path, stops = way.path, way.stops
	local order = {}
	for name, i in pairs(stops) do table.insert(order, { name = name, i = i }) end
	table.sort(order, function(a, b) return a.i < b.i end)

	-- floor and rails are plain boxes: the model itself never collides
	local fw, fd, fy = r.floor[1], r.floor[2], r.floor[3]
	local body = Instance.new("Model")
	body.Name = "Ride_" .. id
	local function plate(size: Vector3, at: CFrame): BasePart
		local p = Instance.new("Part")
		p.Size, p.Transparency, p.CanTouch, p.CastShadow = size, 1, false, false
		p.CFrame = at
		p.CustomPhysicalProperties = PhysicalProperties.new(4, 0.9, 0, 5, 1)
		p.Parent = body
		return p
	end
	local start = path[1]
	local base = rec.origin * CFrame.new(start[1], start[2], start[3])
	local floor = plate(Vector3.new(fw, 0.8, fd), base * CFrame.new(0, fy - 0.42, 0))
	floor.Name = "Floor"
	for _, s in ipairs({ { fw / 2, 0, 0.3, fd }, { -fw / 2, 0, 0.3, fd }, { 0, fd / 2, fw, 0.3 }, { 0, -fd / 2, fw, 0.3 } }) do
		if r.gate and (s[1] ~= 0 or r.gate == 3 and s[2] < 0) then continue end -- the open sides of the cage, where people step in and out
		plate(Vector3.new(s[3], r.rail, s[4]), base * CFrame.new(s[1], fy + r.rail / 2, s[2]))
	end
	local guards: { BasePart } = {} -- high sides on every edge, solid only on the way: nobody falls out over a crest
	for _, s in ipairs({ { fw / 2 + 0.3, 0, 0.3, fd + 1 }, { -fw / 2 - 0.3, 0, 0.3, fd + 1 }, { 0, fd / 2 + 0.3, fw + 1, 0.3 }, { 0, -fd / 2 - 0.3, fw + 1, 0.3 } }) do
		local g = plate(Vector3.new(s[3], GUARD, s[4]), base * CFrame.new(s[1], fy + GUARD / 2, s[2]))
		g.CanCollide, g.Massless = false, true
		table.insert(guards, g)
	end
	local function guard(on: boolean)
		for _, g in ipairs(guards) do g.CanCollide = on end
	end
	local function hang(model: Model, at: CFrame)
		model:PivotTo(at)
		for _, p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") then
				p.CanCollide, p.Massless = false, true
				p.Parent = body
			end
		end
		model:Destroy()
	end
	hang(piece, base)
	if r.hook and rec.pieces[r.hook] then hang(rec.pieces[r.hook], base * CFrame.new(0, r.hang, 0)) end
	for _, p in ipairs(body:GetChildren()) do
		if p:IsA("BasePart") and p ~= floor then
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = floor, p, floor
			p.Anchored = false
		end
	end
	local hold = Instance.new("Attachment")
	hold.Position = Vector3.new(0, 0.42 - fy, 0)
	hold.Parent = floor
	local pos = Instance.new("AlignPosition")
	pos.Mode, pos.Attachment0 = Enum.PositionAlignmentMode.OneAttachment, hold
	pos.MaxForce, pos.MaxVelocity, pos.Responsiveness = math.huge, 80, 60
	pos.Position = base.Position
	pos.Parent = floor
	local turn = Instance.new("AlignOrientation")
	turn.Mode, turn.Attachment0 = Enum.OrientationAlignmentMode.OneAttachment, hold
	turn.RigidityEnabled, turn.CFrame = true, base.Rotation
	turn.Parent = floor
	floor.Anchored = true
	body.PrimaryPart = floor
	body:SetAttribute("Ride", id)
	body.Parent = rec.model

	-- where the way brushes the rock the two pass through each other: a bump would throw people off
	local probe = Instance.new("Part")
	probe.Size, probe.Transparency, probe.Anchored, probe.CanCollide, probe.CanTouch = Vector3.new(fw + 1.6, GUARD + 1, fd + 1.6), 1, true, false, false
	probe.Parent = workspace
	local around = OverlapParams.new()
	around.FilterType, around.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { rec.model }
	local free: { [BasePart]: boolean } = {}
	for i = 1, #path - 1 do
		local a, b = Vector3.new(path[i][1], path[i][2], path[i][3]), Vector3.new(path[i + 1][1], path[i + 1][2], path[i + 1][3])
		local n = math.max(1, math.ceil((b - a).Magnitude / 2))
		for k = 0, n do
			probe.CFrame = rec.origin * CFrame.new(a:Lerp(b, k / n)) * CFrame.new(0, fy + GUARD / 2, 0)
			for _, p in ipairs(workspace:GetPartsInPart(probe, around)) do
				if p.CanCollide and p.Anchored and not free[p] and not p:IsDescendantOf(body) then
					free[p] = true
					for _, own in ipairs(body:GetChildren()) do
						if own:IsA("BasePart") and (own.CanCollide or table.find(guards, own)) then
							local c = Instance.new("NoCollisionConstraint")
							c.Part0, c.Part1, c.Parent = own, p, own
						end
					end
				end
			end
		end
	end
	probe:Destroy()

	local counter: Model? = way.counter and rec.pieces[way.counter] or nil
	local here, busy = 1, false
	local function open(player: Player, i: number): boolean -- may this player go to stop i
		if not r.farOnly or order[i].name ~= r.far then return true end
		local f = flags(player)
		return f ~= nil and f[key(rec.site, id)] == true
	end
	local function aboard(): boolean
		for _, player in ipairs(Players:GetPlayers()) do
			local root = rootOf(player)
			if root then
				local q = floor.CFrame:PointToObjectSpace(root.Position)
				if math.abs(q.X) < fw / 2 + 1 and math.abs(q.Z) < fd / 2 + 1 and q.Y > 0 and q.Y < 8 then return true end
			end
		end
		return false
	end
	local function go(i: number)
		if busy or i == here or not order[i] then return end
		busy = true
		body:SetAttribute("Moving", true)
		local from, to = order[here].i, order[i].i
		local length = R.pathLength(path, math.min(from, to), math.max(from, to))
		local speed = aboard() and G.Ride.speed or G.Ride.empty
		guard(true)
		task.wait(G.Ride.wait)
		floor.Anchored = false
		if floor:CanSetNetworkOwnership() then floor:SetNetworkOwner(nil) end
		local t, whole = 0, R.rideTime(length, speed, G.Ride.ramp)
		local first, last = path[from], path[to]
		while t < whole do
			t += RunService.Heartbeat:Wait()
			local s = R.rideAt(t, length, speed, G.Ride.ramp)
			local x, y, z = R.along(path, from, to, s)
			pos.Position = rec.origin * Vector3.new(x, y, z)
		end
		local goal = rec.origin * Vector3.new(last[1], last[2], last[3])
		local late = 0
		while late < 4 and (hold.WorldPosition - goal).Magnitude > 0.08 do late += RunService.Heartbeat:Wait() end
		floor.AssemblyLinearVelocity, floor.AssemblyAngularVelocity = Vector3.zero, Vector3.zero -- a parked floor that keeps its speed carries people off like a belt
		floor.Anchored = true
		floor.AssemblyLinearVelocity = Vector3.zero
		body:PivotTo(CFrame.new(goal) * base.Rotation * CFrame.new(0, fy - 0.42, 0))
		if counter then -- the other bucket has gone the other way; machines near it drew it moving
			local c = rec.data.poses[way.counter][1]
			counter:PivotTo(rec.origin * CFrame.new(c[2], c[3] + (first[2] - last[2]) * (i > here and 1 or 0), c[4]))
		end
		guard(false)
		here, busy = i, false
		body:SetAttribute("Moving", false)
		local door = runs[r.stops[order[i].name].opens]
		if door and not door.open and aboard() then move(door, true) end -- barred from the far side; whoever may ride there is let out
	end
	body:SetAttribute("Moving", false)

	local function ride(step: number)
		return function(player: Player)
			if busy or not allowed(player, floor.Position) then return end
			if r.far and not r.farOnly and order[here].name ~= r.far and not (flags(player) or {})[key(rec.site, id)] then
				S.notify(player, "It is tied down below. Somebody has to free it from there.")
				return
			end
			local i = here + step
			while order[i] and not open(player, i) do i += step end
			if not order[i] then
				S.notify(player, step > 0 and "It goes no farther from here." or "This is the top.")
				return
			end
			local f = flags(player)
			if r.far and order[here].name == r.far and f and not f[key(rec.site, id)] then
				f[key(rec.site, id)] = true
				S.notify(player, "From now on it carries you from every side.")
			end
			go(i)
		end
	end
	for _, q in ipairs({ { "On", 1, 1.2 }, { "Back", -1, -1.2 } }) do
		local a = Instance.new("ProximityPrompt")
		local hook = Instance.new("Attachment")
		hook.Position = Vector3.new(q[3] :: number, 3.4, 0)
		hook.Parent = floor
		a.ActionText, a.ObjectText = q[1] == "On" and (path[#path][2] < path[1][2] and "Down" or "On") or (path[#path][2] < path[1][2] and "Up" or "Back"), r.thing
		a.KeyboardKeyCode = q[1] == "On" and Enum.KeyCode.E or Enum.KeyCode.R
		a.GamepadKeyCode = q[1] == "On" and Enum.KeyCode.ButtonX or Enum.KeyCode.ButtonY
		a.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
		a.UIOffset = Vector2.new(0, q[1] == "On" and 0 or 76)
		a.MaxActivationDistance, a.RequiresLineOfSight = 5, false
		a.Parent = hook
		a.Triggered:Connect(ride(q[2] :: number))
	end
	for i, stop in ipairs(order) do
		local info = r.stops[stop.name]
		local w = path[stop.i]
		local a, at = button(rec, info.at or { w[1], w[2] + 3, w[3] }, "Call it", r.thing, 0)
		-- a pump or a door often stands beside it: with one key for both, the camera chose which of them offered itself
		a.KeyboardKeyCode, a.GamepadKeyCode, a.Exclusivity, a.UIOffset = Enum.KeyCode.G, Enum.KeyCode.ButtonY, Enum.ProximityPromptExclusivity.AlwaysShow, Vector2.new(0, -110)
		a.Triggered:Connect(function(player)
			if busy or here == i or not allowed(player, at) then return end
			if r.far and not r.farOnly and stop.name ~= r.far and not (flags(player) or {})[key(rec.site, id)] then
				S.notify(player, "The other end is tied down below.")
				return
			end
			go(i)
		end)
	end
end

---------------------------------------------------------------------------
-- The stone that answers (Amethyst Cave)
---------------------------------------------------------------------------
local function addNotes(rec: any, n: any, runs: { [string]: Running })
	local places = rec.data.marks.notes
	local home = Instance.new("Configuration")
	home.Name = "Notes"
	home.Parent = rec.model
	local held: { number } = {}
	local tunes: { [Player]: { order: { number }, at: number } } = {}
	local rng = Random.new()
	Players.PlayerRemoving:Connect(function(p) tunes[p] = nil end)

	local function struck(player: Player, i: number)
		local good = true
		if i <= n.cross then
			held[i] = os.clock() + n.hold
			home:SetAttribute("Held" .. i, workspace:GetServerTimeNow() + n.hold)
		elseif i == n.tune[1] - 1 then
			local run = runs.bridge
			if run and not run.open and not run.busy then move(run, true) end
		else
			local t = tunes[player]
			local k = i - n.tune[1] + 1
			local run = runs.heart
			if not t and run and not run.open then S.notify(player, "The heart is closed. Listen to it first, then strike its seven crystals in that order.") end
			if t and run and not run.open then
				good = t.order[t.at] == k
				t.at = good and t.at + 1 or 1
				if t.at > #t.order then
					tunes[player] = nil
					move(run, true)
					give(player, run)
				elseif not good then
					event:FireClient(player, "Tune", t.order)
				end
			end
		end
		event:FireAllClients("Note", rec.site, i, good)
	end
	-- the heart's seven stand so close that the key may be offered for a neighbour: it strikes the one the player stands at
	local function meant(player: Player, i: number): number
		local root = rootOf(player)
		if i < n.tune[1] or not root then return i end
		local q = rec.origin:PointToObjectSpace(root.Position)
		local best, far = i, math.huge
		for k = n.tune[1], n.tune[2] do
			local d = (Vector3.new(places[k][1], q.Y, places[k][3]) - q).Magnitude
			if d < far then best, far = k, d end
		end
		return best
	end
	for i, p in ipairs(places) do
		local a, at = button(rec, { p[1], p[2] + 0.6, p[3] }, "Strike it", "Crystal", 0)
		a.MaxActivationDistance = 8
		a.Triggered:Connect(function(player) if allowed(player, at) then struck(player, meant(player, i)) end end)
	end
	-- the heart hums its tune to whoever comes up to it and has none yet
	local heart = rec.data.marks.heart
	local a, at = button(rec, { heart[1] - 6, heart[2] + 2.4, heart[3] }, "Listen", "The closed heart", 0.6)
	-- the seven crystals stand between it and the player: with one key for both, only the crystals ever offered themselves
	a.KeyboardKeyCode, a.GamepadKeyCode, a.Exclusivity = Enum.KeyCode.G, Enum.KeyCode.ButtonY, Enum.ProximityPromptExclusivity.AlwaysShow
	a.UIOffset = Vector2.new(0, -110)
	local function hum(player: Player)
		if runs.heart and runs.heart.open then return end
		local t = tunes[player]
		if not t then
			t = { order = R.tune(n.tune[2] - n.tune[1] + 1, function(x, y) return rng:NextInteger(x, y) end), at = 1 }
			tunes[player] = t
		end
		t.at = 1
		event:FireClient(player, "Tune", t.order)
	end
	a.Triggered:Connect(function(player) if allowed(player, at) then hum(player) end end)

	-- the seven tops: one that was not asked first sinks under whoever stands on it
	local tops: { { parts: { BasePart }, rest: { CFrame }, at: Vector3, r: number, busy: boolean } } = {}
	for i = 1, n.cross do
		local name = ("Step%02d"):format(i)
		local b = rec.data.steps[name]
		local parts, rest = {}, {}
		for _, p in ipairs(rec.model:GetDescendants()) do
			if p:IsA("BasePart") and p.Name:sub(1, 6) == name then
				if b and n.wide then
					local off = rec.origin:PointToObjectSpace(p.Position) - Vector3.new(b[1], b[2], b[3])
					p.Size *= Vector3.new(n.wide, 1, n.wide)
					p.CFrame += rec.origin:VectorToWorldSpace(Vector3.new(off.X, 0, off.Z) * (n.wide - 1))
				end
				table.insert(parts, p)
				table.insert(rest, p.CFrame)
			end
		end
		if b then table.insert(tops, { parts = parts, rest = rest, at = Vector3.new(b[1], b[2] + b[5] / 2, b[3]), r = math.min(b[4], b[6]) / 2 * (n.wide or 1) + 0.6, busy = false }) end
	end
	local function sink(i: number)
		local top = tops[i]
		top.busy = true
		home:SetAttribute("Sink" .. i, workspace:GetServerTimeNow())
		task.wait(n.down)
		for k, p in ipairs(top.parts) do p.CFrame = top.rest[k] * CFrame.new(0, -n.sink, 0) end
		task.wait(n.back)
		for k, p in ipairs(top.parts) do p.CFrame = top.rest[k] end
		top.busy = false
	end
	local told: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	local function tell(player: Player) -- why it sinks, now and then
		if os.clock() - (told[player] or -math.huge) < 20 then return end
		told[player] = os.clock()
		S.notify(player, "It sinks: this pillar was not asked. Strike the small crystal beside it first, then it carries you.")
	end
	task.spawn(function()
		while rec.model.Parent do
			task.wait(0.25)
			for _, player in ipairs(Players:GetPlayers()) do
				local root = player:GetAttribute("InCave") == rec.site and rootOf(player)
				if root then
					local q = rec.origin:PointToObjectSpace(root.Position)
					if not tunes[player] and runs.heart and not runs.heart.open and (q - Vector3.new(heart[1], heart[2] + 2, heart[3])).Magnitude < n.near then
						hum(player)
						S.notify(player, "The heart hums. Strike its seven crystals in the order they light up.")
					end
					for i, top in ipairs(tops) do
						local dx, dz = q.X - top.at.X, q.Z - top.at.Z
						if not top.busy and (held[i] or 0) < os.clock() and dx * dx + dz * dz < top.r * top.r and q.Y > top.at.Y and q.Y < top.at.Y + 4.2 then
							task.spawn(sink, i)
							tell(player)
						end
					end
				end
			end
		end
	end)
end

---------------------------------------------------------------------------
-- F2 menu: list, go, work, forget (the caller, AdminServer, has checked that the player is an admin)
local function admin(player: Player?, op: string, args: any): any
	if op == "list" then
		local list = {}
		for id in pairs(P.records) do
			local w = {}
			for _, q in ipairs(G.Mines[id].works or {}) do table.insert(w, { id = q.id, name = (q.thing or q.id):lower() }) end
			table.insert(list, { id = id, name = (id:gsub("(%l)(%u)", "%1 %2")), works = w, breath = G.Mines[id].breath ~= nil, scales = G.Mines[id].scales ~= nil })
		end
		for id in pairs(P.joins) do
			local w = {}
			for _, q in ipairs(G.Joins[id].works or {}) do table.insert(w, { id = q.id, name = (q.thing or q.id):lower() }) end
			table.insert(list, { id = id, name = (id:gsub("(%l)(%u)", "%1 %2")), works = w })
		end
		table.sort(list, function(a, b) return a.id < b.id end)
		return { ok = true, list = list }
	end
	local join = type(args.site) == "string" and P.joins[args.site]
	if join and op == "go" and player and player.Character and rootOf(player) then -- "Go" is its mine's end, "Deep" the other one
		local q = args.deep and join.path[#join.path - 1] or join.path[2]
		if args.deep and not join.to then player.Character:SetAttribute("Below", "Way") end
		player.Character:PivotTo(join.copies[args.deep and "B" or "A"] * CFrame.new(q[1], q[2] + 4, q[3]))
		return { ok = true, msg = "There." }
	end
	local rec = type(args.site) == "string" and P.records[args.site]
	if not rec and not join then return { ok = false, msg = "No such mine." } end
	if op == "work" then
		if not (works[args.site] and works[args.site][args.id]) then return { ok = false, msg = "No such thing in this mine." } end
		M.force(args.site, args.id, args.open == true)
		return { ok = true, msg = args.open and "It opens." or "It closes." }
	end
	if not player then return { ok = false, msg = "No player." } end
	if op == "go" then
		if not (player.Character and rootOf(player)) then return { ok = false, msg = "You have no character." } end
		local q = args.deep and rec.data.way[#rec.data.way] or (G.Inside[args.site] or rec.data.mouth)
		player.Character:PivotTo(rec.origin * CFrame.new(q[1], q[2] + 4, q[3]))
		return { ok = true, msg = "There." }
	elseif op == "breath" then
		if not G.Mines[args.site].breath then return { ok = false, msg = "This mine does not breathe." } end
		(require(SSS:WaitForChild("MineBreath")) :: any).now(args.site)
		return { ok = true, msg = "The mountain breathes in." }
	elseif op == "heavy" then -- to try the tipping stones without a full sack
		player:SetAttribute("TestWeight", args.on and 3 or nil)
		return { ok = true, msg = args.on and "You weigh as much as with a full sack." or "You weigh what you carry." }
	elseif op == "forget" then
		local f = flags(player)
		for k in pairs(f or {}) do
			if type(k) == "string" and k:sub(1, #args.site + 6) == "mine_" .. args.site .. "_" then f[k] = nil end
		end
		return { ok = true, msg = "Your shortcuts and gifts in this mine are forgotten." }
	end
	return { ok = false, msg = "Unknown request." }
end

function M.start(service: any)
	S = service
	event = Instance.new("RemoteEvent")
	event.Name = "MineEvent"
	event.Parent = folder
	Players.PlayerRemoving:Connect(function(p) lastUse[p] = nil end)
	for id, rec in pairs(P.records) do
		local cfg = G.Mines[id]
		local ok, err = pcall(function()
			local home = Instance.new("Folder")
			home.Name = "Works"
			home.Parent = rec.model
			local runs: { [string]: Running } = {}
			works[id] = runs
			for _, w in ipairs(cfg.works or {}) do runs[w.id] = addWork(rec, w, home) end
			for name, r in pairs(cfg.rides or {}) do addRide(rec, name, r, runs) end
			if cfg.notes then addNotes(rec, cfg.notes, runs) end
			if cfg.breath then (require(SSS:WaitForChild("MineBreath")) :: any).start(rec, cfg.breath) end
			if cfg.scales then (require(SSS:WaitForChild("MineScales")) :: any).start(rec, cfg.scales, S) end
		end)
		if not ok then warn("[Mines] " .. id .. ": " .. tostring(err)) end
	end
	local joins = SSS:FindFirstChild("MineJoins")
	if joins and next(P.records) then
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
	P.watch()
	local rescue = SSS:FindFirstChild("FallRescue")
	if rescue then (require(rescue) :: any).start() end
	if next(P.records) then
		local hook = Instance.new("BindableFunction")
		hook.Name = "MineAdmin"
		hook.OnInvoke = admin
		hook.Parent = game:GetService("ServerStorage")
	end
end

function M.state(site: string, id: string): boolean?
	local run = works[site] and works[site][id]
	return run and run.open
end

function M.force(site: string, id: string, open: boolean)
	local run = works[site] and works[site][id]
	if run and run.open ~= open then move(run, open) end
end

return M
