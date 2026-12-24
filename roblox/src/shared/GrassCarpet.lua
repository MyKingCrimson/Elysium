--!native
--!optimize 2
-- Elysium: Ringbearers — the grass carpet: thick low grass under the sprigs, and all of the grass beyond them
-- Put this ModuleScript in ReplicatedStorage, named "GrassCarpet".
-- Owner: grass thread. Client only. Used by GrassSystem, which starts it, steps it and lends it its
-- ground test and colours; nothing else calls it.
--
-- How it works
--   * One part is a patch of 110 to 140 blades, 5 to 9 studs wide (meshes Carpet* and CarpetFar* in
--     ReplicatedStorage.GrassSprigs, made by roblox/tools/grass/make_grass_v3.py). Patches never move once
--     placed, so the carpet costs nothing per frame while you stand still.
--   * The world is split into the same 16-stud tiles as the sprigs. A tile near you holds 3 x 3 small
--     patches, a tile further out 2 x 2 large ones. Close by the carpet is short, so the sprigs that sway
--     and bend stand out of it; as the sprigs thin out it grows to full height, and at the very edge it
--     sinks again and takes the ground's colour, so the field has no visible end.
--   * A patch lies on the ground: a ray in its middle and one near each corner give its tilt. Where one of
--     them finds no grass (a road, a wall, water) or the ground is too uneven, the patch is split into four
--     smaller ones, and the smallest are left out.
--   * Work is spread over frames inside a budget, nearest to where you are heading first. A tile keeps
--     showing its old patches until its new ones are ready.
-- Without the meshes (GrassCarpet.load returns false) GrassSystem draws the grass the old way.
-- Tuning: CFG below. Look offline: roblox/tools/grass/carpet_preview.py (keep its numbers in step).

local Carpet = {}

local CFG = {
	Tile = 16, -- studs per tile side
	Overlap = 1.16, -- patch width over its cell, so neighbours interlock
	Height = { 1.05, 1.4 }, -- studs at full height, before the biome's height
	Root = 0.08, -- studs the roots stand in the ground
	Corner = 0.42, -- where the four outer rays land (share of the patch's width from its middle)
	Uneven = 0.6, -- studs the middle may differ from the corners before a patch is split
	Density = 1.15, -- patches a little denser than the biome's sprigs (they are what hides the ground)
	Slack = 5, -- studs a tile must move past a band's edge before it changes (no flicker on the line)
	PlanInterval = 0.5, -- seconds between checks of which tiles should exist (sooner when you cross a tile)
	Retry = 3, -- seconds before a tile whose ground had not streamed in is tried again
	Retries = 6, -- times a partly streamed tile is tried again
	Forget = 2, -- tiles further than this many ranges away are forgotten
	ClearShow = 0.3, -- height left inside a clearing or a cut (share)
	MaxDips = 24, -- live cuts (the oldest ends)
}
-- show = height (share), tint = how far the colour goes to the bare ground's; far = the large patches
local BANDS = {
	{ show = 0.62, tint = 0 },
	{ show = 0.76, tint = 0.04 },
	{ show = 0.88, tint = 0.08 },
	{ show = 1, tint = 0.12 },
	{ show = 1, tint = 0.12, far = true },
	{ show = 0.75, tint = 0.35, far = true },
	{ show = 0.45, tint = 0.65, far = true },
}
local PARK_DEPTH = -20000

local groundAt, lookAt, edgeDistance, folder
local templates = { near = {}, far = {} }
local pools = {} -- [template] = spare entries { part, w, h, color, mesh }
local limits = {} -- upper distance of each band
local farRange = 0
local tiles = {} -- [key] = tile
local work, workAt = {}, 1 -- tiles with something to do, nearest first
local planAt, planCx, planCz = 0, nil, nil
local clearings = {} -- [id] = { x, z, r, untilT }
local dips, dipNext = {}, 0
local patchCount = 0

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

local function take(mesh)
	-- a spare still waiting to be parked would be parked again after it was placed
	flushPark()
	local entry = table.remove(pools[mesh])
	if not entry then
		entry = { part = mesh:Clone(), mesh = mesh, w = 0, h = 0, color = nil }
	end
	return entry
end

local function give(entry)
	local at = entry.part.Position
	table.insert(parkParts, entry.part)
	table.insert(parkCFrames, CFrame.new(at.X, PARK_DEPTH, at.Z))
	table.insert(pools[entry.mesh], entry)
end

---------------------------------------------------------------------------
-- Placing: which patches a tile holds (worked out once, then remembered)
---------------------------------------------------------------------------
local OFFSETS = { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } }

local function placePatch(set, x, z, size, splits, topY)
	local pos, solid, ground, kind = groundAt(x, z, topY)
	set.solid = set.solid or solid
	if not pos and not solid then
		set.missing = true
		return
	end
	local o = size * CFG.Corner
	local heights = {}
	local grows = pos ~= nil
	local any = grows
	for i, at in OFFSETS do
		local p, s = groundAt(x + at[1] * o, z + at[2] * o, topY)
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
		if math.abs(pos.Y - mean) > CFG.Uneven then grows = false end
	end
	if not grows then
		if splits > 0 then
			local q = size / 4
			for _, at in OFFSETS do
				placePatch(set, x + at[1] * q, z + at[2] * q, size / 2, splits - 1, topY)
			end
		end
		return
	end
	local keep, tall, color = lookAt(x, pos.Y, z, ground, kind, set.rng:NextNumber(), CFG.Density)
	local heightRoll, turn, pick = set.rng:NextNumber(), set.rng:NextNumber(), set.rng:NextNumber()
	if not keep then return end
	-- the plane through the corners
	local gx = (heights[3] + heights[4] - heights[1] - heights[2]) / (4 * o)
	local gz = (heights[2] + heights[4] - heights[1] - heights[3]) / (4 * o)
	local up = Vector3.new(-gx, 1, -gz).Unit
	table.insert(set.patches, {
		-- the lower of the two heights: a patch may stand a little deep, it never floats
		at = CFrame.fromMatrix(Vector3.new(x, math.min(pos.Y, mean), z), up:Cross(Vector3.zAxis).Unit, up) * CFrame.Angles(0, turn * math.pi * 2, 0),
		x = x,
		z = z,
		size = size,
		h = (CFG.Height[1] + (CFG.Height[2] - CFG.Height[1]) * heightRoll) * tall,
		color = color,
		ground = ground,
		pick = pick,
		entry = nil,
	})
end

local function newSet(tile, far)
	return {
		far = far, patches = {}, cell = 0, solid = false, missing = false, done = false, tries = 0,
		rng = Random.new(tile.cx * 15485863 + tile.cz * 32452843 + (far and 1 or 0)),
	}
end

-- Places cells until the set is whole (true) or the time is up (false).
local function growSet(tile, set, topY, stopAt)
	local n = set.far and 2 or 3
	local size = CFG.Tile / n
	local x0, z0 = tile.cx * CFG.Tile, tile.cz * CFG.Tile
	while set.cell < n * n do
		if os.clock() >= stopAt then return false end
		local i, j = set.cell // n, set.cell % n
		set.cell += 1
		local jx, jz = (set.rng:NextNumber() - 0.5) * 0.2, (set.rng:NextNumber() - 0.5) * 0.2
		placePatch(set, x0 + (i + 0.5 + jx) * size, z0 + (j + 0.5 + jz) * size, size, set.far and 2 or 1, topY)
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

local function dress(set, band)
	local meshes = band.far and templates.far or templates.near
	for _, p in set.patches do
		local entry = p.entry
		if not entry then
			entry = take(meshes[1 + math.floor(p.pick * #meshes * 0.9999)])
			p.entry = entry
			patchCount += 1
		end
		local part = entry.part
		local w, h = p.size * CFG.Overlap, p.h * band.show * clearShare(p)
		if entry.w ~= w or entry.h ~= h then
			entry.w, entry.h = w, h
			part.Size = Vector3.new(w, h, w)
		end
		local color = p.color:Lerp(p.ground, band.tint)
		if entry.color ~= color then
			entry.color = color
			part.Color = color
		end
		local cf = p.at * CFrame.new(0, h / 2 - CFG.Root, 0)
		if part.Parent ~= folder then
			part.CFrame = cf
			part.Parent = folder
		else
			table.insert(moveParts, part)
			table.insert(moveCFrames, cf)
		end
	end
end

local function undress(set)
	for _, p in set.patches do
		if p.entry then
			give(p.entry)
			p.entry = nil
			patchCount -= 1
		end
	end
end

-- Brings a tile to its wanted band. Returns false when the time ran out first.
local function workTile(tile, topY, now, stopAt)
	local want = tile.want
	if not want then return true end
	local band = BANDS[want]
	local slot = band.far and "far" or "near"
	local set = tile[slot]
	if set and tile.shown ~= want then
		-- it came closer or went further since: worth asking again for ground that never arrived
		set.tries, tile.retryAt = 0, 0
	end
	if set and set.done and set.missing and now >= tile.retryAt and set.tries < CFG.Retries then
		-- part of its ground was not there last time: place it again (the old patches stay up meanwhile)
		local tries = set.tries + 1
		set = tile.fresh
		if not set or set.far ~= (band.far or false) then
			set = newSet(tile, band.far or false)
			set.tries = tries
			tile.fresh = set
		end
		if not growSet(tile, set, topY, stopAt) then return false end
		tile.fresh = nil
		tile.retryAt = now + CFG.Retry * (tries + 1)
	elseif not set then
		set = newSet(tile, band.far or false)
		tile[slot] = set
	end
	if not set.done then
		if not growSet(tile, set, topY, stopAt) then return false end
		tile.retryAt = now + CFG.Retry
	end
	tile[slot] = set
	if tile.shownSet and tile.shownSet ~= set then
		undress(tile.shownSet)
		flushPark()
	end
	dress(set, band)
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
local function rawBand(d)
	for i, upTo in limits do
		if d <= upTo then return i end
	end
	return nil
end

local function bandFor(d, now)
	local b = rawBand(d)
	if now and b ~= now and (rawBand(d - CFG.Slack) == now or rawBand(d + CFG.Slack) == now) then return now end
	return b
end

local function needsWork(tile, now)
	if tile.shown ~= tile.want or tile.dirty then return true end
	local set = tile.shownSet
	return set ~= nil and set.missing and set.tries < CFG.Retries and now >= tile.retryAt
end

local byLead = function(a, b) return a.s < b.s end

local function plan(here, lead, now)
	-- cuts that have grown back
	for i = #dips, 1, -1 do
		if now >= dips[i].untilT then
			Carpet.unclear(dips[i].id)
			table.remove(dips, i)
		end
	end
	local size = CFG.Tile
	local ccx, ccz = math.floor(here.X / size), math.floor(here.Z / size)
	local reach = math.ceil(farRange * 1.25 / size)
	table.clear(work)
	workAt = 1
	local forget = (farRange * CFG.Forget) ^ 2
	for k, tile in tiles do
		local dx, dz = tile.x - here.X, tile.z - here.Z
		if math.abs(tile.cx - ccx) > reach or math.abs(tile.cz - ccz) > reach then
			if tile.want then hideTile(tile) end
			if dx * dx + dz * dz > forget then tiles[k] = nil end
		end
	end
	for cx = ccx - reach, ccx + reach do
		for cz = ccz - reach, ccz + reach do
			local x, z = (cx + 0.5) * size, (cz + 0.5) * size
			local dx, dz = x - here.X, z - here.Z
			local d = edgeDistance(math.sqrt(dx * dx + dz * dz), cx, cz)
			local k = key(cx, cz)
			local tile = tiles[k]
			local want = bandFor(d, tile and tile.want)
			if not want then
				if tile and tile.want then hideTile(tile) end
			else
				if not tile then
					tile = { cx = cx, cz = cz, x = x, z = z, s = 0, retryAt = 0 }
					tiles[k] = tile
				end
				tile.want = want
				if needsWork(tile, now) then
					local lx, lz = x - lead.X, z - lead.Z
					tile.s = lx * lx + lz * lz
					table.insert(work, tile)
				end
			end
		end
	end
	flushPark()
	table.sort(work, byLead)
end

---------------------------------------------------------------------------
-- For GrassSystem
---------------------------------------------------------------------------
-- deps: groundAt(x, z, topY) -> position, solid, colour, kind (GrassSystem's ground test);
--       lookAt(x, y, z, ground, kind, roll, density) -> keep, height factor, colour;
--       edgeDistance(d, cx, cz); folder (where the parts go).
function Carpet.setup(deps)
	groundAt, lookAt, edgeDistance, folder = deps.groundAt, deps.lookAt, deps.edgeDistance, deps.folder
end

-- True when a mesh in GrassSprigs belongs to the carpet, not to the sprigs.
function Carpet.owns(name)
	return string.sub(name, 1, 6) == "Carpet"
end

-- Reads the patch meshes from the sprig folder. Returns true when both sizes are there.
function Carpet.load(source)
	Carpet.clearAll()
	for _, pool in pools do
		for _, entry in pool do entry.part:Destroy() end
	end
	table.clear(pools)
	table.clear(templates.near)
	table.clear(templates.far)
	for _, child in source and source:GetChildren() or {} do
		if child:IsA("MeshPart") and Carpet.owns(child.Name) then
			local t = child:Clone()
			t.Name = "Carpet"
			t.Anchored = true
			t.CanCollide = false
			t.CanQuery = false
			t.CanTouch = false
			t.CastShadow = false
			t.Massless = true
			t.Material = Enum.Material.SmoothPlastic
			t.Locked = true
			table.insert(string.sub(child.Name, 1, 9) == "CarpetFar" and templates.far or templates.near, t)
			pools[t] = {}
		end
	end
	return #templates.near > 0 and #templates.far > 0
end

-- near = how far the sprigs reach, far = how far the carpet does (studs).
function Carpet.setRange(near, far)
	limits = { near * 0.42, near * 0.62, near * 0.8, near * 1.02, far * 0.7, far * 0.86, far }
	farRange = far
	planAt = 0
end

function Carpet.step(here, lead, now, budgetMs)
	local stopAt = os.clock() + budgetMs / 1000
	local cx, cz = math.floor(here.X / CFG.Tile), math.floor(here.Z / CFG.Tile)
	if now >= planAt or cx ~= planCx or cz ~= planCz then
		planAt, planCx, planCz = now + CFG.PlanInterval, cx, cz
		plan(here, lead, now)
		-- the plan itself may use up the budget: always get at least a little placed
		stopAt = math.max(stopAt, os.clock() + budgetMs / 3000)
	end
	local topY = here.Y + 200
	while workAt <= #work and os.clock() < stopAt do
		if not workTile(work[workAt], topY, now, stopAt) then break end
		workAt += 1
	end
	flushPark()
	flushMoves()
end

local function touch(c)
	local reach = c.r + CFG.Tile / 2
	for cx = math.floor((c.x - reach) / CFG.Tile), math.floor((c.x + reach) / CFG.Tile) do
		for cz = math.floor((c.z - reach) / CFG.Tile), math.floor((c.z + reach) / CFG.Tile) do
			local tile = tiles[key(cx, cz)]
			if tile then tile.dirty = true end
		end
	end
	planAt = 0
end

-- Map parts arrived over this box after its tiles were placed: place them again (the old patches stay up meanwhile).
function Carpet.late(x0, z0, x1, z1)
	local at = os.clock() + CFG.Retry
	for cx = math.floor(x0 / CFG.Tile), math.floor(x1 / CFG.Tile) do
		for cz = math.floor(z0 / CFG.Tile), math.floor(z1 / CFG.Tile) do
			local tile = tiles[key(cx, cz)]
			if tile then
				for _, slot in { "near", "far", "fresh" } do
					local set = tile[slot]
					if set then set.missing, set.tries = true, 0 end
				end
				tile.retryAt = at
			end
		end
	end
end

-- Keeps the carpet low within r of a spot (GrassSystem.clear) until Carpet.unclear(id).
function Carpet.clear(id, x, z, r)
	local c = { x = x, z = z, r = r }
	clearings[id] = c
	touch(c)
end

function Carpet.unclear(id)
	local c = clearings[id]
	if not c then return end
	clearings[id] = nil
	touch(c)
end

-- The same for a cut (GrassSystem.cut): the carpet stays low for a while.
function Carpet.dip(x, z, r, seconds)
	local now = os.clock()
	for _, dip in dips do
		if (dip.x - x) ^ 2 + (dip.z - z) ^ 2 < 4 then
			dip.untilT = now + seconds
			return
		end
	end
	if #dips >= CFG.MaxDips then
		Carpet.unclear(dips[1].id)
		table.remove(dips, 1)
	end
	dipNext += 1
	local id = "dip" .. dipNext
	table.insert(dips, { id = id, x = x, z = z, untilT = now + seconds })
	Carpet.clear(id, x, z, r)
end

function Carpet.clearAll()
	for _, tile in tiles do hideTile(tile) end
	flushPark()
	table.clear(tiles)
	table.clear(work)
	workAt, planAt = 1, 0
end

-- patches shown, tiles still waiting
function Carpet.stats()
	return patchCount, math.max(0, #work - workAt + 1)
end

Carpet.CFG = CFG
Carpet.BANDS = BANDS

return Carpet
