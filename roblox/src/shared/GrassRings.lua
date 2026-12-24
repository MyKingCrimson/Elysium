--!native
--!optimize 2
-- GrassRings: the still part of the meadow, in rings round the player: thick cover near by, broad patches in the middle
-- distance, ragged ones to the horizon, and the weeds and tall stands beyond the moving blades.
-- Put this ModuleScript in ReplicatedStorage, named "GrassRings". Client only, owner: grass thread.
-- Used only by GrassSystem, in GrassCarpet's place once the meadow meshes are in the game (the same calls).
--
-- How it works
--   * Each ring has its own grid of square tiles and its own meshes; a patch is one part that never moves.
--   * A patch lies on the plane of its ground (a ray in the middle, four near the corners). Where one finds a road,
--     a wall or water, or the ground is too uneven, it is split into four smaller ones, the smallest are left out.
--   * Work is spread over frames inside a budget, nearest to where you are heading first.
--   * GrassTouch asks for the patches round an effect (Rings.near): those are split once more, so a burn has a
--     finer edge, and joined again when the grass has recovered.
--   * Spare parts are parked below the map and destroyed when they have not been needed for a while.

local Meadow = require(game:GetService("ReplicatedStorage"):WaitForChild("GrassMeadow"))
local MESH = Meadow.mesh

local Rings = {}

local CFG = {
	Corner = 0.42, -- where the four outer rays land (share of the patch's width from its middle)
	Root = 0.08, -- studs the roots stand in the ground
	Slack = 5, -- studs a tile must move past a ring's edge before it changes
	PlanInterval = 0.5, -- seconds between checks of which tiles should exist (each ring multiplies it by its Slow)
	Retry = 3, Retries = 6, -- ground that had not streamed in is asked for again
	Forget = 1.6, -- tiles further out than this many times the ring's reach are forgotten
	ClearShow = 0.3, -- height left inside a clearing (share)
	SpareKeep = 20, -- spare parts of one mesh that are always kept
	SpareAfter = 20, -- seconds after which spares above that go, a few a frame
}
-- Tile = studs a side, N x N patches in it, Meshes = the mesh names, Height = studs at height factor 1, Wide = patch
-- width over its cell, Splits = how often it may be cut in four, Uneven = studs its middle may stand off the corners
local RINGS = {
	{ Name = "Sward", Tile = 16, N = 3, Meshes = { "Sward1", "Sward2" }, Lawn = { "Lawn1", "Lawn2" }, Height = 1.5, Wide = 1.2, Splits = 1, Uneven = 0.6, Slow = 1, Low = 0.84 },
	{ Name = "Plants", Tile = 16, N = 0, Slow = 1 },
	{ Name = "Broad", Tile = 20, N = 2, Meshes = { "Broad1", "Broad2" }, Height = 1.75, Wide = 1.22, Splits = 2, Uneven = 0.9, Slow = 2 },
	{ Name = "Horizon", Tile = 32, N = 1, Meshes = { "Horizon1", "Horizon2" }, Height = 1.9, Wide = 1.16, Splits = 1, Uneven = 2.4, Slow = 5, Far = true },
}
local PARK_DEPTH = -20000

local groundAt, edgeDistance, folder
local templates, pools, spareSince = {}, {}, {} -- by mesh name
local clearings = {}
local parts, planNext = 0, 0
local windYaw = 0
for i, ring in RINGS do
	ring.i, ring.from, ring.to, ring.tiles, ring.work, ring.workAt, ring.planAt = i, 0, 0, {}, {}, 1, 0
end

local function key(cx, cz)
	return cx * 131072 + cz
end

---------------------------------------------------------------------------
-- Parts
---------------------------------------------------------------------------
local parkParts, parkCFrames = {}, {}
local function flushPark()
	if #parkParts == 0 then return end
	workspace:BulkMoveTo(parkParts, parkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(parkParts)
	table.clear(parkCFrames)
end
local moveParts, moveCFrames = {}, {}
local function flushMoves()
	if #moveParts == 0 then return end
	workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(moveParts)
	table.clear(moveCFrames)
end

local function take(name)
	flushPark() -- a spare still waiting to be parked would be parked again after it was placed
	parts += 1
	local entry = table.remove(pools[name])
	if entry then return entry end
	return { part = templates[name]:Clone(), name = name, w = 0, h = 0, color = nil }
end

local function give(entry)
	parts -= 1
	local at = entry.part.Position
	table.insert(parkParts, entry.part)
	table.insert(parkCFrames, CFrame.new(at.X, PARK_DEPTH, at.Z))
	table.insert(pools[entry.name], entry)
end

-- Spares nobody has needed for a while are destroyed, a few a frame.
local function trim(now)
	local left = 6
	for name, pool in pools do
		if #pool <= CFG.SpareKeep then
			spareSince[name] = now
		elseif now - (spareSince[name] or now) > CFG.SpareAfter then
			while left > 0 and #pool > CFG.SpareKeep do
				table.remove(pool).part:Destroy()
				left -= 1
			end
		elseif not spareSince[name] then
			spareSince[name] = now
		end
		if left <= 0 then return end
	end
end

---------------------------------------------------------------------------
-- Placing: which patches a tile holds (worked out once, then remembered)
---------------------------------------------------------------------------
local OFFSETS = { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } }

local function placePatch(ring, set, x, z, size, splits, topY)
	local depth = ring.Far and 1200 or nil
	local pos, solid, ground, kind = groundAt(x, z, topY, depth)
	set.solid = set.solid or solid
	if not pos and not solid then
		set.missing = true
		return
	end
	local o = size * CFG.Corner
	local heights = {}
	local grows, any = pos ~= nil, pos ~= nil
	for i, at in OFFSETS do
		local p, s = groundAt(x + at[1] * o, z + at[2] * o, topY, depth)
		if p then
			heights[i] = p.Y
			any = true
		else
			grows = false
			if not s then set.missing = true end
		end
	end
	if not any then return end
	local mean = 0
	if grows then
		mean = (heights[1] + heights[2] + heights[3] + heights[4]) / 4
		if math.abs(pos.Y - mean) > ring.Uneven then grows = false end
	end
	if not grows then
		if splits > 0 then
			local q = size / 4
			for _, at in OFFSETS do
				placePatch(ring, set, x + at[1] * q, z + at[2] * q, size / 2, splits - 1, topY)
			end
		end
		return
	end
	local r1, r2, r3, pick = set.rng:NextNumber(), set.rng:NextNumber(), set.rng:NextNumber(), set.rng:NextNumber()
	local s = Meadow.spot(x, pos.Y, z, kind)
	local grown, share = Meadow.grows(x, z, s.density)
	if not grown then return end
	local gx = (heights[3] + heights[4] - heights[1] - heights[2]) / (4 * o)
	local gz = (heights[2] + heights[4] - heights[1] - heights[3]) / (4 * o)
	local up = Vector3.new(-gx, 1, -gz).Unit
	local names = if s.lawn and ring.Lawn then ring.Lawn else ring.Meshes
	local shade = 0.95 + 0.1 * r1
	local c = if s.lawn then Meadow.lawnColor(s.color, ground) else Meadow.lit(s.color)
	table.insert(set.patches, {
		-- the lower of the two heights: a patch may stand a little deep, it never floats
		plane = CFrame.fromMatrix(Vector3.new(x, math.min(pos.Y, mean), z), up:Cross(Vector3.zAxis).Unit, up),
		turn = windYaw + (r2 - 0.5) * 1.1,
		x = x, y = pos.Y, z = z, size = size,
		w = size * ring.Wide,
		h = ring.Height * s.height * share * (0.9 + 0.2 * r3),
		color = Color3.new(math.min(1, c.R * shade), math.min(1, c.G * shade), math.min(1, c.B * shade)),
		ground = ground,
		name = names[1 + math.floor(pick * #names * 0.9999)],
	})
end

local function placePlant(set, plant, topY)
	local pos, solid, ground, kind = groundAt(plant.x, plant.z, topY)
	set.solid = set.solid or solid
	if not pos then
		if not solid then set.missing = true end
		return
	end
	local s = Meadow.spot(plant.x, pos.Y, plant.z, kind)
	if not Meadow.plantGrows(plant, s) then return end
	local name = if plant.stand then plant.kind else plant.kind .. "Far"
	local mesh = MESH[name]
	table.insert(set.patches, {
		plane = CFrame.new(plant.x, pos.Y, plant.z),
		turn = plant.turn or (windYaw + (plant.roll - 0.5) * 1.1),
		x = plant.x, y = pos.Y, z = plant.z, size = 2, plant = true,
		w = mesh.W * plant.size, h = mesh.H * plant.size * math.clamp(s.height, 0.7, 1.15),
		color = Meadow.plantColor(plant, s), ground = ground, name = name,
	})
end

local function newSet(ring, tile)
	return {
		patches = {}, cell = 0, solid = false, missing = false, done = false, tries = 0, plants = nil,
		rng = Random.new(tile.cx * 15485863 + tile.cz * 32452843 + ring.i),
	}
end

-- Places cells until the set is whole (true) or the time is up (false).
local function growSet(ring, tile, set, topY, stopAt)
	if ring.N == 0 then
		if not set.plants then set.plants = Meadow.plants(tile.cx, tile.cz) end
		while set.cell < #set.plants do
			if os.clock() >= stopAt then return false end
			set.cell += 1
			placePlant(set, set.plants[set.cell], topY)
		end
		set.plants = nil
		set.done = true
		return true
	end
	local n = ring.N
	local size = ring.Tile / n
	local x0, z0 = tile.cx * ring.Tile, tile.cz * ring.Tile
	while set.cell < n * n do
		if os.clock() >= stopAt then return false end
		local i, j = set.cell // n, set.cell % n
		set.cell += 1
		local jx, jz = (set.rng:NextNumber() - 0.5) * 0.2, (set.rng:NextNumber() - 0.5) * 0.2
		placePatch(ring, set, x0 + (i + 0.5 + jx) * size, z0 + (j + 0.5 + jz) * size, size, ring.Splits, topY)
	end
	set.done = true
	return true
end

---------------------------------------------------------------------------
-- Showing
---------------------------------------------------------------------------
local function clearShare(p)
	for _, c in clearings do
		local dx, dz = p.x - c.x, p.z - c.z
		local reach = c.r + p.size * 0.5
		if dx * dx + dz * dz < reach * reach then return CFG.ClearShow end
	end
	return 1
end

local function dressOne(p, show, tint)
	local entry = p.entry
	if not entry then
		entry = take(p.name)
		p.entry = entry
	end
	p.show, p.tint = show, tint
	local mesh, part = MESH[p.name], entry.part
	local w, h = p.w, p.h * show * math.min(p.tH or 1, p.tW or 1) * clearShare(p)
	if entry.w ~= w or entry.h ~= h then
		entry.w, entry.h = w, h
		part.Size = Vector3.new(w * mesh.Size.X, h * mesh.Size.Y, w * mesh.Size.Z)
	end
	local color = p.tC
	if not color then
		color = p.color
		if tint > 0 and p.ground then
			-- a little brighter than the ground itself, because the meshes darken their own roots
			local g, k = p.ground, Meadow.CFG.Lit
			color = color:Lerp(Color3.new(math.min(1, g.R * k), math.min(1, g.G * k), math.min(1, g.B * k)), tint)
		end
		if p.haze then color = Meadow.haze(color, p.haze) end
	end
	if entry.color ~= color then
		entry.color = color
		Meadow.paint(part, color)
	end
	local off = mesh.Off
	local cf = p.plane
	if p.lx then -- pressed over: hinged at the root
		cf *= CFrame.fromAxisAngle(Vector3.new(p.lz, 0, -p.lx), p.lean)
	end
	cf = cf * CFrame.Angles(0, p.turn, 0) * CFrame.new(w * off.X, h * off.Y - CFG.Root, w * off.Z)
	if part.Parent ~= folder then
		part.CFrame = cf
		part.Parent = folder
	else
		table.insert(moveParts, part)
		table.insert(moveCFrames, cf)
	end
end

local function dropOne(p)
	if p.entry then
		give(p.entry)
		p.entry = nil
	end
end

-- a patch split for an effect: its four quarters stand in its place
local function split(p)
	if p.kids then return p.kids end
	local kids = {}
	local q = p.size / 4
	for _, at in OFFSETS do
		local plane = p.plane * CFrame.new(at[1] * q, 0, at[2] * q)
		table.insert(kids, {
			plane = plane, turn = p.turn + (at[1] + at[2] * 2) * 0.13, x = plane.X, y = plane.Y, z = plane.Z,
			size = p.size / 2, w = p.w / 2, h = p.h, color = p.color, ground = p.ground, name = p.name,
		})
	end
	p.kids = kids
	dropOne(p)
	return kids
end

local function dress(ring, set, band)
	local show, tint = band.show, band.tint
	for _, p in set.patches do
		if p.kids then
			local busy = false
			for _, kid in p.kids do busy = busy or kid.busy end
			if busy then
				for _, kid in p.kids do
					kid.haze = band.haze
					dressOne(kid, show, tint)
				end
				continue
			end
			for _, kid in p.kids do dropOne(kid) end
			p.kids = nil
		end
		p.haze = band.haze
		dressOne(p, show, tint)
	end
end

local function undress(set)
	for _, p in set.patches do
		dropOne(p)
		if p.kids then
			for _, kid in p.kids do dropOne(kid) end
		end
	end
end

-- Brings a tile to its wanted band. Returns false when the time ran out first.
local function workTile(ring, tile, topY, now, stopAt)
	local want = tile.want
	if not want then return true end
	local set = tile.set
	if set and tile.shown ~= want then set.tries, tile.retryAt = 0, 0 end
	if set and set.done and set.missing and now >= tile.retryAt and set.tries < CFG.Retries then
		-- part of its ground was not there last time: place it again (the old patches stay up meanwhile)
		local fresh = tile.fresh
		if not fresh then
			fresh = newSet(ring, tile)
			fresh.tries = set.tries + 1
			tile.fresh = fresh
		end
		if not growSet(ring, tile, fresh, topY, stopAt) then return false end
		tile.fresh = nil
		tile.retryAt = now + CFG.Retry * (fresh.tries + 1)
		set = fresh
	elseif not set then
		set = newSet(ring, tile)
		tile.set = set
	end
	if not set.done then
		if not growSet(ring, tile, set, topY, stopAt) then return false end
		tile.retryAt = now + CFG.Retry
	end
	if tile.shownSet and tile.shownSet ~= set then
		undress(tile.shownSet)
		flushPark()
	end
	tile.set = set
	dress(ring, set, ring.bands[want])
	tile.shownSet, tile.shown, tile.dirty = set, want, false
	return true
end

local function hideTile(tile)
	if tile.shownSet then undress(tile.shownSet) end
	tile.shownSet, tile.shown, tile.want = nil, nil, nil
end

---------------------------------------------------------------------------
-- Which tiles should exist
---------------------------------------------------------------------------
local function rawBand(ring, d)
	if d < ring.from or d > ring.to then return nil end
	for i, band in ring.bands do
		if d <= band.upTo then return i end
	end
	return nil
end
local function bandFor(ring, d, now)
	local b = rawBand(ring, d)
	-- a tile that is shown holds on a little; a new one appears at once, so no gap opens between two rings
	if now and b ~= now and (rawBand(ring, d - CFG.Slack) == now or rawBand(ring, d + CFG.Slack) == now) then return now end
	return b
end

local function needsWork(tile, now)
	if tile.shown ~= tile.want or tile.dirty then return true end
	local set = tile.shownSet
	return set ~= nil and set.missing and set.tries < CFG.Retries and now >= tile.retryAt
end
local byLead = function(a, b) return a.s < b.s end

local function planRing(ring, here, lead, now)
	local size = ring.Tile
	local ccx, ccz = math.floor(here.X / size), math.floor(here.Z / size)
	local reach = if ring.to > 0 then math.ceil(ring.to * 1.25 / size) else -1
	table.clear(ring.work)
	ring.workAt = 1
	local forget = (ring.to * CFG.Forget) ^ 2
	for k, tile in ring.tiles do
		if math.abs(tile.cx - ccx) > reach or math.abs(tile.cz - ccz) > reach then
			if tile.want then hideTile(tile) end
			local dx, dz = tile.x - here.X, tile.z - here.Z
			if dx * dx + dz * dz > forget then ring.tiles[k] = nil end
		end
	end
	local scale = size / 16 -- the ragged edge is drawn in tiles of 16 studs, the same for every ring
	local far2 = (ring.to * 1.25) ^ 2
	for cx = ccx - reach, ccx + reach do
		for cz = ccz - reach, ccz + reach do
			local x, z = (cx + 0.5) * size, (cz + 0.5) * size
			local dx, dz = x - here.X, z - here.Z
			local d2 = dx * dx + dz * dz
			local k = key(cx, cz)
			local tile = ring.tiles[k]
			local want = nil
			if d2 < far2 then want = bandFor(ring, edgeDistance(math.sqrt(d2), cx * scale, cz * scale), tile and tile.want) end
			if not want then
				if tile and tile.want then hideTile(tile) end
			else
				if not tile then
					tile = { cx = cx, cz = cz, x = x, z = z, s = 0, retryAt = 0 }
					ring.tiles[k] = tile
				end
				tile.want = want
				if needsWork(tile, now) then
					local lx, lz = x - lead.X, z - lead.Z
					tile.s = lx * lx + lz * lz
					table.insert(ring.work, tile)
				end
			end
		end
	end
	flushPark()
	table.sort(ring.work, byLead)
end

---------------------------------------------------------------------------
-- For GrassSystem: the same calls as GrassCarpet
---------------------------------------------------------------------------
-- deps: groundAt(x, z, topY, depth), edgeDistance(d, cx, cz), folder
function Rings.setup(deps)
	groundAt, edgeDistance, folder = deps.groundAt, deps.edgeDistance, deps.folder
end

-- source = the folder with the meadow meshes. Returns true when all of them are there.
function Rings.load(source)
	Rings.clearAll()
	for _, pool in pools do
		for _, entry in pool do entry.part:Destroy() end
	end
	table.clear(pools)
	table.clear(templates)
	if not Meadow.complete(source) then return false end
	for name in MESH do
		local mesh = source:FindFirstChild(name)
		if mesh then
			local t = mesh:Clone()
			t.Name = "Meadow"
			t.Anchored, t.Massless, t.Locked = true, true, true
			t.CanCollide, t.CanQuery, t.CanTouch, t.CastShadow = false, false, false, false
			t.Material = Enum.Material.Plaster -- matt: SmoothPlastic mirrors the low sun
			templates[name], pools[name] = t, {}
		end
	end
	windYaw = Meadow.windYaw()
	return true
end

-- near = how far the moving blades reach; r = { Sward, Plants, Broad, Horizon } in studs (0 = that ring is off).
function Rings.setRange(near, r)
	local last = nil
	local from = 0
	for i, ring in RINGS do
		local to = r[ring.Name] or 0
		if ring.Name == "Plants" then
			ring.from, ring.to = near, to
			ring.bands = { { upTo = to, show = 1, tint = 0 } }
		else
			ring.from, ring.to = math.max(0, from), to
			ring.bands = { { upTo = to, show = 1, tint = 0 } }
			if ring.Low then table.insert(ring.bands, 1, { upTo = near * 0.85, show = ring.Low, tint = 0 }) end
			if to > 0 then
				-- the next ring starts early enough that no gap can open between two grids of tiles
				local after = RINGS[i + 1]
				if after and after.Name == "Plants" then after = RINGS[i + 2] end
				from = if after then to - (ring.Tile + after.Tile) * 0.6 else to
				last = ring
			end
		end
		ring.planAt = 0
	end
	-- the very edge sinks and takes the ground's colour, so the field has no visible end
	if last then
		local b = last.bands[#last.bands]
		b.upTo = last.to * 0.6
		table.insert(last.bands, { upTo = last.to * 0.7, show = 0.95, tint = 0.15, haze = 0.12 })
		table.insert(last.bands, { upTo = last.to * 0.8, show = 0.8, tint = 0.35, haze = 0.24 })
		table.insert(last.bands, { upTo = last.to * 0.9, show = 0.6, tint = 0.6, haze = 0.36 })
		table.insert(last.bands, { upTo = last.to, show = 0.35, tint = 0.85, haze = 0.48 })
	end
end

function Rings.step(here, lead, now, budgetMs)
	local stopAt = os.clock() + budgetMs / 1000
	-- at most one ring is planned in a frame
	for k = 1, #RINGS do
		planNext = planNext % #RINGS + 1
		local ring = RINGS[planNext]
		local cx, cz = math.floor(here.X / ring.Tile), math.floor(here.Z / ring.Tile)
		if now >= ring.planAt or ((cx ~= ring.cx or cz ~= ring.cz) and now >= (ring.soonest or 0)) then
			ring.planAt, ring.cx, ring.cz = now + CFG.PlanInterval * ring.Slow, cx, cz
			ring.soonest = now + 0.1 * ring.Slow
			planRing(ring, here, lead, now)
			stopAt = math.max(stopAt, os.clock() + budgetMs / 3000) -- always get at least a little placed
			break
		end
	end
	for _, ring in RINGS do
		local topY = here.Y + (if ring.Far then 600 else 200)
		while ring.workAt <= #ring.work and os.clock() < stopAt do
			if not workTile(ring, ring.work[ring.workAt], topY, now, stopAt) then break end
			ring.workAt += 1
		end
	end
	trim(now)
	flushPark()
	flushMoves()
end

local function eachTile(ring, x0, z0, x1, z1, fn)
	for cx = math.floor(x0 / ring.Tile), math.floor(x1 / ring.Tile) do
		for cz = math.floor(z0 / ring.Tile), math.floor(z1 / ring.Tile) do
			local tile = ring.tiles[key(cx, cz)]
			if tile then fn(tile) end
		end
	end
end

local function touch(c)
	local reach = c.r + 8
	for _, ring in RINGS do
		if ring.Far then continue end
		eachTile(ring, c.x - reach, c.z - reach, c.x + reach, c.z + reach, function(tile) tile.dirty = true end)
		ring.planAt = 0
	end
end

-- Map parts arrived over this box after its tiles were placed: place them again (the old patches stay up meanwhile).
function Rings.late(x0, z0, x1, z1)
	local at = os.clock() + CFG.Retry
	for _, ring in RINGS do
		if ring.to <= 0 then continue end
		eachTile(ring, x0, z0, x1, z1, function(tile)
			for _, slot in { "set", "fresh" } do
				local set = tile[slot]
				if set then set.missing, set.tries = true, 0 end
			end
			tile.retryAt = at
		end)
	end
end

function Rings.clear(id, x, z, r)
	local c = { x = x, z = z, r = r }
	clearings[id] = c
	touch(c)
end
function Rings.unclear(id)
	local c = clearings[id]
	if not c then return end
	clearings[id] = nil
	touch(c)
end
function Rings.dip() end -- cuts are GrassTouch's work here

function Rings.clearAll()
	for _, ring in RINGS do
		for _, tile in ring.tiles do hideTile(tile) end
		table.clear(ring.tiles)
		table.clear(ring.work)
		ring.workAt, ring.planAt = 1, 0
	end
	flushPark()
end

-- parts shown, tiles still waiting
function Rings.stats()
	local waiting = 0
	for _, ring in RINGS do waiting += math.max(0, #ring.work - ring.workAt + 1) end
	return parts, waiting
end

---------------------------------------------------------------------------
-- For GrassTouch
---------------------------------------------------------------------------
-- The shown patches and plants within r of a spot. fine: patches are split in four first.
function Rings.near(x, z, r, fine)
	local list = {}
	for _, ring in RINGS do
		if ring.Name ~= "Sward" and ring.Name ~= "Plants" then continue end
		eachTile(ring, x - r - 8, z - r - 8, x + r + 8, z + r + 8, function(tile)
			local set = tile.shownSet
			if not set then return end
			for _, p in set.patches do
				local dx, dz = p.x - x, p.z - z
				local reach = r + p.size * 0.6
				if dx * dx + dz * dz > reach * reach then continue end
				if p.plant or not (fine or p.kids) then
					table.insert(list, p)
				else
					local whole = p.kids == nil
					local show, tint = p.show or 1, p.tint or 0
					for _, kid in split(p) do
						if whole then dressOne(kid, show, tint) end
						table.insert(list, kid)
						kid.tile = tile
					end
				end
				p.tile = tile
			end
		end)
	end
	return list
end

-- Shows a patch as its touch says now (tH height, tC colour, lean): only when it is on screen.
function Rings.apply(p)
	if p.entry then dressOne(p, p.show or 1, p.tint or 0) end
end

-- Its grass has recovered: quarters are joined again when their tile is next dressed.
function Rings.settle(p)
	p.busy = nil
	if p.tile then p.tile.dirty = true end
end

function Rings.flush()
	flushPark()
	flushMoves()
end

Rings.CFG = CFG
Rings.RINGS = RINGS

return Rings
