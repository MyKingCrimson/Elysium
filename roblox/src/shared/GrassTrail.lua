--!native
--!optimize 2
-- GrassTrail: grass that stays bent for a while where something went through, and plants that rustle.
-- Put this ModuleScript in ReplicatedStorage, named "GrassTrail". Client only, owner: grass thread. Made for hunting.
-- It decides nothing: who left a trail, where it runs and who may see it is the server's business.
--
-- API
--   Trail.set(id, points, { Width = 1.2, Seconds = 90 })   the grass lies flat along these points (the feet, in order, 2 or more).
--                                      The same id again replaces the trail; stretches that stay the same are not laid again.
--   Trail.print(id, position, direction, { Width = 1, Seconds = 90, Fresh = 1 }) -> CFrame or nil
--                                      the blades round a print lie outward. Fresh 0..1: an old one has partly closed again.
--                                      Returns the spot on the ground, upright on its slope, looking the way the animal went;
--                                      nil where no print can be left (stone, roads). The print itself belongs to the caller.
--   Trail.clear(id)                    it stands up again (trails and prints)
--   Trail.hush(seconds, radius)        the grass round the player stops swaying (30 studs if left out); 0 = the wind comes back
--   Trail.rustle(position, strength)   a plant shakes, strength 0..1. The sound belongs to the caller.
--   Trail.stats() -> trails, stretches held now
-- It goes through WorldTouch ("Press"), so bare ground stays bare and every quality level shows it within its own range.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local WorldTouch = require(ReplicatedStorage:WaitForChild("WorldTouch"))

local Trail = {}

local CFG = {
	Width = 1.2, Seconds = 90,
	Prints = 4, -- prints held open at once
	Most = 3, -- stretches held at once: a fight keeps the rest of WorldTouch's places
	Near = 45, -- studs from the camera within which a stretch is held
	Hold = 12, -- seconds a stretch is asked for at a time
	Again = 9, Moved = 10, -- it is asked for again after so many seconds, or when the camera has moved so many studs (new blades have grown)
	Every = 0.25, -- seconds between two looks
	Long = 24, -- a longer leg is laid in two halves with a slight bend, as an animal walks
	Bend = 1.4, -- studs
	Trails = 24, Points = 24, -- the most trails and prints together, and points of one trail, that are kept
}
Trail.CFG = CFG

local trails = {} -- [id] = { untilT, legs }; leg = { a, dir, length, width, key, touch, askedAt, askedFrom }
local count, serial = 0, 0
local conn, nextAt = nil, 0

local function letGo(leg, now)
	if leg.touch then
		leg.touch.untilT = math.min(leg.touch.untilT, now + 0.2)
		leg.touch = nil
	end
end

local function distance(leg, p)
	local dx, dz = p.X - leg.a.X, p.Z - leg.a.Z
	local u = math.clamp(dx * leg.dir.X + dz * leg.dir.Z, 0, leg.length)
	dx, dz = dx - leg.dir.X * u, dz - leg.dir.Z * u
	return math.sqrt(dx * dx + dz * dz + (p.Y - leg.a.Y) ^ 2)
end

local function look()
	local now = os.clock()
	if now < nextAt then return end
	nextAt = now + CFG.Every
	local camera = workspace.CurrentCamera
	if not camera then return end
	local from = camera.CFrame.Position
	local near, held = {}, { 0, 0 }
	for id, trail in trails do
		if now >= trail.untilT then
			for _, leg in trail.legs do letGo(leg, now) end
			trails[id] = nil
			count -= 1
			continue
		end
		for _, leg in trail.legs do
			leg.d = distance(leg, from)
			if leg.d <= CFG.Near then table.insert(near, leg) else letGo(leg, now) end
		end
	end
	table.sort(near, function(p, q) return p.d < q.d end)
	for _, leg in near do
		local kind = if leg.dir == Vector3.zero then 2 else 1
		held[kind] += 1
		if held[kind] > (if kind == 1 then CFG.Most else CFG.Prints) then letGo(leg, now) continue end
		if leg.touch and now < leg.touch.untilT - 0.5 and now - leg.askedAt < CFG.Again and (from - leg.askedFrom).Magnitude < CFG.Moved then continue end
		-- a fresh one each time: a touch only holds the blades that stood there when it was sent
		serial += 1
		local touch = WorldTouch.send("Press", leg.a, {
			Size = leg.width, Strength = 1, Direction = if kind == 1 then leg.dir else nil, Length = leg.length, Seconds = CFG.Hold, Id = "GrassTrail" .. serial,
		})
		if touch then
			letGo(leg, now) -- the old one ends just after the new one holds: nothing stands up in between
			leg.touch, leg.askedAt, leg.askedFrom = touch, now, from
		end
		break -- one a look: never two searches in a frame
	end
	if count == 0 then
		conn:Disconnect()
		conn = nil
	end
end

local function legsOf(points, width, old)
	local legs = {}
	local function leg(a, b)
		local d = b - a
		local flat = Vector3.new(d.X, 0, d.Z)
		local length = flat.Magnitude
		if length < 0.5 or length > 80 then return end
		local key = string.format("%.1f %.1f %.1f %.1f %.2f", a.X, a.Z, b.X, b.Z, width)
		-- the height of its middle: the grass is looked for within 8 studs of that
		table.insert(legs, old[key] or { a = Vector3.new(a.X, (a.Y + b.Y) / 2, a.Z), dir = flat / length, length = length, width = width, key = key })
		old[key] = nil
	end
	for i = 1, math.min(#points, CFG.Points) - 1 do
		local a, b = points[i], points[i + 1]
		local d = b - a
		if d.Magnitude > CFG.Long then
			local side = math.sin(a.X * 0.37 + b.Z * 0.73) * CFG.Bend / math.max(d.Magnitude, 1)
			local mid = (a + b) / 2 + Vector3.new(-d.Z * side, 0, d.X * side)
			leg(a, mid)
			leg(mid, b)
		else
			leg(a, b)
		end
	end
	return legs
end

-- Finds or makes the trail of this id. Where there are too many, the one that ends first makes room.
local function open(id)
	local trail = trails[id]
	if trail then return trail end
	if count >= CFG.Trails then
		local first = nil
		for k, t in trails do
			if not first or t.untilT < trails[first].untilT then first = k end
		end
		Trail.clear(first)
	end
	trail = { legs = {}, untilT = 0 }
	trails[id] = trail
	count += 1
	if not conn then conn = RunService.Heartbeat:Connect(look) end
	return trail
end

function Trail.set(id, points, options)
	if id == nil or type(points) ~= "table" then return end
	local good = {}
	for _, p in points do
		if typeof(p) == "Vector3" and p.X == p.X and p.Y == p.Y and p.Z == p.Z then table.insert(good, p) end
	end
	if #good < 2 then return Trail.clear(id) end
	local o = if type(options) == "table" then options else {}
	local now = os.clock()
	local trail, old = open(id), {}
	for _, leg in trail.legs do old[leg.key] = leg end
	-- Width is how wide it looks; grass is caught by its middle, so a little more than half of it each side
	trail.legs = legsOf(good, math.clamp(o.Width or CFG.Width, 0.5, 6) / 2 + 0.4, old)
	trail.untilT = now + math.clamp(o.Seconds or CFG.Seconds, 1, 600)
	for _, leg in old do letGo(leg, now) end
end

local Cover = nil -- GrassCover, looked for at the first print
function Trail.print(id, position, direction, options)
	if id == nil or typeof(position) ~= "Vector3" or position ~= position then return nil end
	if Cover == nil then
		local m = ReplicatedStorage:FindFirstChild("GrassCover")
		local ok, mod = pcall(function() return require(m) end)
		Cover = ok and mod or false
	end
	if not Cover then return nil end
	local at, normal = Cover.soil(position)
	if not at then return nil end
	local o = if type(options) == "table" then options else {}
	local now = os.clock()
	local fresh = math.clamp(o.Fresh or 1, 0, 1)
	local width = math.clamp(o.Width or 1, 0.3, 8)
	local trail = open(id)
	for _, leg in trail.legs do letGo(leg, now) end
	trail.untilT = now + math.clamp(o.Seconds or CFG.Seconds, 1, 600)
	trail.legs = { { a = at, dir = Vector3.zero, length = 0, width = math.max(width * 0.5 + 0.15 + 0.55 * fresh, 0.5), key = "print" } }
	local way = if typeof(direction) == "Vector3" then direction - normal * direction:Dot(normal) else Vector3.zero
	if way.Magnitude < 1e-3 then way = Vector3.zAxis - normal * normal.Z end
	way = way.Unit
	return CFrame.fromMatrix(at, way:Cross(normal), normal, -way)
end

local Grass = nil
function Trail.hush(seconds, radius)
	if Grass == nil then
		local m = ReplicatedStorage:FindFirstChild("GrassSystem")
		local ok, mod = pcall(function() return require(m) end)
		Grass = ok and mod or false
	end
	if not (Grass and Grass.hush) then return end
	local camera = workspace.CurrentCamera
	local me = game:GetService("Players").LocalPlayer
	local body = me and me.Character and me.Character:FindFirstChild("HumanoidRootPart")
	Grass.hush(if body then body.Position elseif camera then camera.CFrame.Position else nil, radius, seconds)
end

function Trail.clear(id)
	local trail = trails[id]
	if not trail then return end
	local now = os.clock()
	for _, leg in trail.legs do letGo(leg, now) end
	trails[id] = nil
	count -= 1
end

function Trail.rustle(position, strength)
	local s = math.clamp(if type(strength) == "number" then strength else 0.5, 0, 1)
	-- below WorldTouch.POWER a press only shakes the grass; twice, as leaves swing back
	local function shake(k) WorldTouch.send("Press", position, { Size = 1 + 1.5 * k, Strength = 0.5, Seconds = 0.3 }) end
	shake(s)
	if s > 0.3 then task.delay(0.28, shake, s * 0.5) end
end

function Trail.stats()
	local held = 0
	for _, trail in trails do
		for _, leg in trail.legs do if leg.touch then held += 1 end end
	end
	return count, held
end

return Trail
