--!native
--!optimize 2
-- GrassTrail: grass that stays bent for a while where something went through, and plants that rustle.
-- Put this ModuleScript in ReplicatedStorage, named "GrassTrail". Client only, owner: grass thread. Made for hunting.
-- It decides nothing: who left a trail, where it runs and who may see it is the server's business.
--
-- API
--   Trail.set(id, points, { Width = 1.2, Seconds = 90 })   the grass lies flat along these points (the feet, in order, 2 or more).
--                                      The same id again replaces the trail; stretches that stay the same are not laid again.
--   Trail.clear(id)                    it stands up again
--   Trail.rustle(position, strength)   a plant shakes, strength 0..1. The sound belongs to the caller.
--   Trail.stats() -> trails, stretches held now
-- It goes through WorldTouch ("Press"), so bare ground stays bare and every quality level shows it within its own range.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local WorldTouch = require(ReplicatedStorage:WaitForChild("WorldTouch"))

local Trail = {}

local CFG = {
	Width = 1.2, Seconds = 90,
	Most = 3, -- stretches held at once: a fight keeps the rest of WorldTouch's places
	Near = 45, -- studs from the camera within which a stretch is held
	Hold = 12, -- seconds a stretch is asked for at a time
	Again = 9, Moved = 10, -- it is asked for again after so many seconds, or when the camera has moved so many studs (new blades have grown)
	Every = 0.25, -- seconds between two looks
	Long = 24, -- a longer leg is laid in two halves with a slight bend, as an animal walks
	Bend = 1.4, -- studs
	Trails = 8, Points = 24, -- the most trails, and points of one, that are kept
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
	local near = {}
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
	for i, leg in near do
		if i > CFG.Most then letGo(leg, now) continue end
		if leg.touch and now < leg.touch.untilT - 0.5 and now - leg.askedAt < CFG.Again and (from - leg.askedFrom).Magnitude < CFG.Moved then continue end
		-- a fresh one each time: a touch only holds the blades that stood there when it was sent
		serial += 1
		local touch = WorldTouch.send("Press", leg.a, {
			Size = leg.width, Strength = 1, Direction = leg.dir, Length = leg.length, Seconds = CFG.Hold, Id = "GrassTrail" .. serial,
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

function Trail.set(id, points, options)
	if id == nil or type(points) ~= "table" then return end
	local good = {}
	for _, p in points do
		if typeof(p) == "Vector3" and p.X == p.X and p.Y == p.Y and p.Z == p.Z then table.insert(good, p) end
	end
	if #good < 2 then return Trail.clear(id) end
	local o = if type(options) == "table" then options else {}
	local now = os.clock()
	local trail = trails[id]
	local old = {}
	if trail then
		for _, leg in trail.legs do old[leg.key] = leg end
	else
		if count >= CFG.Trails then -- the one that ends first makes room
			local first = nil
			for k, t in trails do
				if not first or t.untilT < trails[first].untilT then first = k end
			end
			Trail.clear(first)
		end
		trail = {}
		trails[id] = trail
		count += 1
	end
	-- Width is how wide it looks; grass is caught by its middle, so a little more than half of it each side
	trail.legs = legsOf(good, math.clamp(o.Width or CFG.Width, 0.5, 6) / 2 + 0.4, old)
	trail.untilT = now + math.clamp(o.Seconds or CFG.Seconds, 1, 600)
	for _, leg in old do letGo(leg, now) end
	if not conn then conn = RunService.Heartbeat:Connect(look) end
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
