-- The client driver Rigging itself, offline: on every hull beside every hull, lashed: a run at the rail and a jump, or the prompt at the steps inside a high bulwark. And up the shrouds, out again.
-- Prints for each pair what becomes of it, the largest step of the body and turn of a joint per 1/60 s, and where the feet end. Run with water.py, EXTRA=Rigging=src/shared/Rigging.lua. Args: gap, hull (only this one), "track"
local GAP, ONLY, TRACK = tonumber(ARGS[1] or "9"), ARGS[2] ~= "all" and ARGS[2] or nil, ARGS[3] == "track"
local SIM, CONFIG, DECK = require({ __mod = "ShipSim" }), require({ __mod = "ShipConfig" }), require({ __mod = "ShipDeck" })
local DT = 1 / 60
local clockNow = 1
os = setmetatable({ clock = function() return clockNow end }, { __index = os })
local RSV = game:GetService("ReplicatedStorage")
MODS.Ships = function() return {} end
for _, n in { "ShipSim", "ShipConfig", "ShipDeck" } do MODS["Ships." .. n] = function() return require({ __mod = n }) end end
local body = Body.new(nil)
local char, root = body.char, body.root
setmetatable(root, { __index = function(r, k) if k == "Position" then return r.CFrame.Position end end })
root.Size, char.attr = Vector3.new(2, 2, 1), {}
function char.GetAttribute(s, k) return s.attr[k] end
local human = { HipHeight = 2, AutoRotate = true, FloorMaterial = "Wood", MoveDirection = Vector3.zero, ChangeState = function() end }
function char.FindFirstChildOfClass() return human end
RSV.LocalPlayer = { Character = char }
RSV.BindAction = function() end RSV.UnbindAction = function() end RSV.SetTitle = function() end
RaycastParams = { new = function() return {} end }
local parts, holdCF = 0, nil
workspace = { CurrentCamera = { CFrame = CFrame.new(0, 10, 0) }, Spherecast = function() return nil end }
local prompt
Instance = { new = function(c)
	local o = { Class = c }
	if c == "Part" then parts += 1 end
	function o.Destroy() parts -= 1 end
	if c == "ProximityPrompt" then prompt = o o.Triggered = { Connect = function(_, f) o.fire = f end } end
	return o
end }
ColorSequence, NumberSequence = { new = function(x) return x end }, { new = function(x) return x end }
Color3.fromRGB = Color3.fromRGB
task = { spawn = function(f) f() end }
local jump, go, sent = nil, 0, {}
local LOCAL = { owner = nil }
function LOCAL.body() return char, root, human end
function LOCAL.take(n) if LOCAL.owner then return false end LOCAL.owner = n return true end
function LOCAL.release() LOCAL.owner = nil end
function LOCAL.able() return true end
function LOCAL.send(s) char.attr.Traverse = s table.insert(sent, s or "-") end
function LOCAL.moveInput() return go, 0 end
function LOCAL.onJump(f) jump = f end
function LOCAL.onRefuse() end
MODS.TraverseLocal = function() return LOCAL end
MODS.TraverseData = function() return { Net = { Attribute = "Traverse" } } end
local ships, mine = {}, nil
MODS["Ships.ShipClient"] = function() return { ship = function() return ships[mine] end, byId = function(id) return ships[id] end, atHelm = function() return false end, deck = function() return nil end } end
local RIG = require({ __mod = "Rigging" })
RIG.start()
local function boat(id, hull, x)
	local s = SIM.new(hull, x, 0, 0, 0)
	s.y = 0
	ships[id] = { id = id, hull = hull, predict = { pose = s }, view = {} }
	return ships[id]
end
local function sway(s, k) s.predict.pose.roll, s.predict.pose.pitch, s.predict.pose.y = 0.05 * math.sin(clockNow * 0.9 + k), 0.02 * math.sin(clockNow * 0.7 + k), 0.6 * math.sin(clockNow * 0.8 + k) end
local function world(s, v) return Vector3.new(SIM.toWorld(s.predict.pose, v.X, v.Y, v.Z)) end
local function inShip(s, v) return Vector3.new(SIM.toShip(s.predict.pose, v.X, v.Y, v.Z)) end
local function turned(a, b) local _, t = (a:Inverse() * b).Rotation:ToAxisAngle() return math.deg(t) end
-- at: where the body stands (ship space, feet); run: studs/s to starboard; press: what starts it
local function try(A, B, at, run, press, up)
	mine, go, LOCAL.owner, char.attr.Traverse = A.id, 0, nil, nil
	table.clear(sent)
	local place, worst, worstTurn, at1, at2 = at + Vector3.new(0, 3, 0), 0, 0, 0, 0
	local started, seconds, lastPose, lastAt, lastMode, modes = false, 0, {}, nil, "", {}
	root.CFrame = CFrame.new(world(A, place)) * CFrame.Angles(0, -math.pi / 2, 0)
	for _, j in body.joints do j.Transform = CFrame.identity end
	for f = 1, 60 * 30 do
		clockNow += DT
		sway(A, 0) if B then sway(B, 1.3) end
		local ship = ships[mine]
		if not RIG.busy() then
			if started then break end
			place += Vector3.new(run * DT, 0, 0)
			root.CFrame, root.AssemblyLinearVelocity = CFrame.new(world(ship, place)) * CFrame.Angles(0, -math.pi / 2, 0), Vector3.new(run, 0, 0)
			human.MoveDirection = Vector3.new(1, 0, 0)
		end
		RIG.aboard(ship, root.CFrame.Position)
		if f == 12 then press() started = RIG.busy() if not started then return "no" end end
		if up then go = up(seconds) end
		local cf, to = RIG.move(ship, DT)
		if cf then
			seconds += DT
			root.CFrame = cf
			if to then mine = to end
			local p = inShip(ships[A.id], cf.Position)
			if lastAt and (p - lastAt).Magnitude > worst then worst, at1 = (p - lastAt).Magnitude, seconds end
			lastAt = p
			if TRACK then print(string.format("%.2f %s %.2f %.2f %.2f", seconds, char.attr.Traverse or "-", p.X, p.Y, p.Z)) end
		end
		RIG.plant(char, root, body.joints, DT)
		for k, j in body.joints do
			if lastPose[k] and seconds > 0.25 then local t = turned(lastPose[k], j.Transform) if ARGS[3] == "turns" and t > 18 then print(string.format("   %s %s@%.3f %.0f", char.attr.Traverse or "-", k, seconds, t)) end if t > worstTurn then worstTurn, at2 = t, k .. string.format("@%.2f", seconds) end end
			lastPose[k] = j.Transform
		end
		if seconds > 28 then RIG.move({ id = -1 }, DT) return "ON THE ROPES" end
	end
	local p = inShip(ships[mine], root.CFrame.Position)
	local floor = nil
	for _, d in DECK.floors(ships[mine].hull) do if p.X > d.x0 - 0.5 and p.X < d.x1 + 0.5 and p.Z > d.z0 - 0.5 and p.Z < d.z1 + 0.5 and math.abs(d.y + 3 - p.Y) < math.abs((floor or 1e3) + 3 - p.Y) then floor = d.y end end
	return string.format("%s%s %.2fs, step %.2f@%.2f turn %.0f %s, feet %.2f over the deck", mine == A.id and "STAYED " or "", table.concat(sent, ">"), seconds, worst, at1, worstTurn, at2, floor and p.Y - 3 - floor or -999)
end
local HULLS = { "Skiff", "Coaster", "BellTender", "StormCutter", "Lifter", "Cog", "Longship", "WhiteOak", "Ironside", "Jaeger", "Bulwark", "Deepmaw" }
local RC, DS = require({ __mod = "RigClimb" }), require({ __mod = "DeckStand" })
for _, a in HULLS do
	if ONLY and a ~= ONLY then continue end
	for _, b in HULLS do
		if ARGS[4] and b ~= ARGS[4] then continue end
		table.clear(ships)
		local A = boat(1, a, 0)
		local B = boat(2, b, (CONFIG.hull(a).beam + CONFIG.hull(b).beam) / 2 + GAP)
		A.lashed, B.lashed = 2, 1
		local said = {}
		for _, d in DECK.floors(a) do -- from every deck, a run at the rail
			local z = math.clamp(0, math.min(d.z0 + 3, d.z1 - 2), d.z1 - 2)
			local rail = DS.rail(a, 1, z)
			if rail and rail.X - d.x1 < 4 and math.abs(rail.Y - d.y) < 4.2 then
				table.insert(said, "jump from y " .. d.y .. ": " .. try(A, B, Vector3.new(math.min(rail.X, d.x1) - (if rail.X - d.x1 > 3 then 4 else 6), d.y, z), 15, function() jump() end))
			end
		end
		for n, l in RC.ladders(a) do
			if l.wall and l.side == 1 then
				local offeredText
				table.insert(said, "steps " .. n .. ": " .. try(A, B, l.wall.foot + Vector3.new(-1.6, 0, 0), 0, function() offeredText = prompt.ActionText if offeredText == "Board her" then prompt.fire() end end))
				if said[#said]:find("no$") then said[#said] ..= " (" .. tostring(offeredText) .. ")" end
			end
		end
		print(a, "->", b, #said > 0 and table.concat(said, " | ") or "no rail to leap from")
	end
end
do
	for _, a in HULLS do
		if ONLY and a ~= ONLY then continue end
		table.clear(ships)
		local A = boat(1, a, 0)
		for n, l in RC.ladders(a) do
			if l.side == 1 then
				local w = l.wall
				local at = if w then w.foot + w.out * 1.5 else Vector3.new(l.foot.X - 1.8, a == "StormCutter" and 3.51 or l.foot.Y, (l.foot + l.along * l.gate).Z + 1.6)
				print(a, "ropes", n, try(A, nil, at, 0, function() prompt.fire() end, function(t) if t > 12 and t < 12.2 then jump() end return if t < 10 then 1 elseif t > 16 then -1 else 0 end), "rungs parts left", parts)
				RIG.aboard(nil, Vector3.zero)
			end
		end
	end
end
