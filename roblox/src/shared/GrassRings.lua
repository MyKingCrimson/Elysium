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
--   * Work is spread over frames inside a budget, nearest to where you are heading first: deciding which tiles
--     should exist, casting rays, dressing and hiding all stop when the frame's time is up and go on in the next.
--   * New patches rise out of the ground in a moment instead of popping up (moved, not resized: that is cheap).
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
	Retry = 2, Retries = 6, -- ground that had not streamed in is asked for again
	Forget = 1.6, -- tiles further out than this many times the ring's reach are forgotten
	ClearShow = 0.3, -- height left inside a clearing (share)
	ClearFlat = 0.12, -- the same where it lies pressed flat
	Soon = 0.3, -- seconds after a map part arrived before the tiles under it are placed again
	Again = 1, -- and at least this long after they were placed last
	SpareKeep = 40, -- spare parts of one mesh that are always kept
	SpareAfter = 45, -- seconds after which spares above that go, a few a frame
	Rise = 0.35, -- seconds a new patch takes to come up
	RiseMost = 1400, -- patches coming up at once (more than that: they stand at once)
	PlanShare = 0.4, -- most of a frame's time that deciding which tiles should exist may take
	SweepEvery = 1.5, -- seconds between looks for tiles left behind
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
local heldBy = nil -- (cx, cz) -> do the moving blades stand on this tile, and all of them
local templates, pools, spareSince = {}, {}, {} -- by mesh name
local clearings, clearCells = {}, {} -- by id; by cell of 16 studs, as many small ones stand about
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
	entry.rise = nil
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

-- Dice that belong to a spot: a tile placed again when more land has arrived gives every old patch the same throw.
local function roll(x, z, i)
	return math.sin(x * 12.9898 + z * 78.233 + i * 37.719) * 43758.5453 % 1
end
local function keyOf(p)
	return math.floor(p.x * 4) .. " " .. math.floor(p.z * 4) .. " " .. math.floor(p.size * 8) .. " " .. p.name
end

-- Places one patch, or puts its four quarters on the set's list (so the time can be checked between any two).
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
			for i = 4, 1, -1 do
				local at = OFFSETS[i]
				table.insert(set.stack, { x + at[1] * q, z + at[2] * q, size / 2, splits - 1 })
			end
		end
		return
	end
	local r1, r2, r3, pick = roll(x, z, 1), roll(x, z, 2), roll(x, z, 3), roll(x, z, 4)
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
		w = size * ring.Wide * s.slim,
		h = ring.Height * s.height * share * (0.9 + 0.2 * r3),
		color = Color3.new(math.min(1, c.R * shade), math.min(1, c.G * shade), math.min(1, c.B * shade)),
		ground = ground,
		name = names[1 + math.floor(pick * #names * 0.9999)],
	})
end

-- 0..1, always the same for a spot: plants with a high one go first with distance; the small ones all go early.
local SMALL = { Joint = true, Dandelion = true, Trodden1 = true, Trodden2 = true, PaleCaps = true }
local function rankOf(x, z, kind)
	local r = math.sin(x * 12.9898 + z * 78.233) * 43758.5453 % 1
	return if SMALL[kind] then 0.5 + r / 2 else r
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
		x = plant.x, y = pos.Y, z = plant.z, size = 2, plant = true, rank = rankOf(plant.x, plant.z, plant.kind),
		w = mesh.W * plant.size, h = mesh.H * plant.size * math.clamp(s.height, 0.7, 1.15),
		color = Meadow.plantColor(plant, s), ground = ground, name = name,
	})
end

-- One plant of GrassGround: it already knows its ground.
local function placeUsed(set, p)
	local name = if MESH[p.kind .. "Far"] then p.kind .. "Far" else p.kind
	local mesh = MESH[name]
	table.insert(set.patches, {
		plane = Meadow.leaning(CFrame.new(p.x, if Meadow.FLAT[p.kind] then p.y + 0.08 else p.y, p.z), p), turn = p.turn,
		x = p.x, y = p.y, z = p.z, size = 2, plant = true, rank = rankOf(p.x, p.z, p.kind), w = p.w, h = p.h, color = Meadow.useColor(p), name = name,
	})
end

local function newSet()
	return { patches = {}, stack = {}, cell = 0, solid = false, missing = false, done = false, tries = 0, plants = nil }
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
		if Rings.Use then
			-- camps, streets and wet edges: worked out in pieces, as the time allows
			if not set.job then
				set.job = coroutine.create(function()
					for _, p in Rings.Use.tile(tile.cx, tile.cz, function()
						if os.clock() >= set.stopAt then coroutine.yield() end
					end, topY) or {} do
						placeUsed(set, p)
						if os.clock() >= set.stopAt then coroutine.yield() end
					end
				end)
			end
			set.stopAt = stopAt
			local ok, why = coroutine.resume(set.job)
			if not ok then
				warn("[GrassRings] GrassGround failed:", why)
			elseif coroutine.status(set.job) ~= "dead" then
				return false
			end
			set.job = nil
		end
		set.plants = nil
		set.done = true
		return true
	end
	local n = ring.N
	local size = ring.Tile / n
	local x0, z0 = tile.cx * ring.Tile, tile.cz * ring.Tile
	local stack = set.stack
	while true do
		local quarter = table.remove(stack)
		if quarter then
			placePatch(ring, set, quarter[1], quarter[2], quarter[3], quarter[4], topY)
			if os.clock() >= stopAt then return false end
			continue
		end
		if set.cell >= n * n then break end
		if os.clock() >= stopAt then return false end
		local i, j = set.cell // n, set.cell % n
		set.cell += 1
		local u, v = tile.cx * n + i, tile.cz * n + j
		local jx, jz = (roll(u, v, ring.i + 5) - 0.5) * 0.2, (roll(u, v, ring.i + 11) - 0.5) * 0.2
		placePatch(ring, set, x0 + (i + 0.5 + jx) * size, z0 + (j + 0.5 + jz) * size, size, ring.Splits, topY)
	end
	set.done = true
	return true
end

---------------------------------------------------------------------------
-- Showing
---------------------------------------------------------------------------
local function clearShare(p)
	local list = clearCells[p.x // 16 * 65536 + p.z // 16]
	if not list then return 1 end
	local show = 1
	for _, c in list do
		local dx, dz = p.x - c.x, p.z - c.z
		local reach = c.r + p.size * 0.5
		if dx * dx + dz * dz < reach * reach then show = math.min(show, if c.flat then CFG.ClearFlat else CFG.ClearShow) end
	end
	return show
end

Rings.quick = 1 -- GrassSystem: shorter at a gallop
local rising = {} -- patches coming up: { entry, cf = where it will stand, h, t }
local instant = false -- true while patches take the place of others: those must not dip
local clockNow = 0
local function dressOne(p, show, tint, wide)
	local entry, new = p.entry, false
	if not entry then
		entry, new = take(p.name), true
		p.entry = entry
	end
	p.show, p.tint = show, tint
	local mesh, part = MESH[p.name], entry.part
	local w, h = p.w * (wide or 1), p.h * show * math.min(p.tH or 1, p.tW or 1) * clearShare(p)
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
	entry.cf = cf
	if entry.rise then -- still coming up: only its goal changes
		entry.rise.cf = cf
		return
	end
	if new and not instant and #rising < CFG.RiseMost then
		local r = { entry = entry, cf = cf, h = h * mesh.Size.Y * 0.95, t = clockNow, s = CFG.Rise * Rings.quick }
		entry.rise = r
		table.insert(rising, r)
		cf *= CFrame.new(0, -r.h, 0)
	end
	if part.Parent ~= folder then
		part.CFrame = cf
		part.Parent = folder
	else
		table.insert(moveParts, part)
		table.insert(moveCFrames, cf)
	end
end

local function riseAll(now)
	for i = #rising, 1, -1 do
		local r = rising[i]
		local done = r.entry.rise ~= r -- given back meanwhile
		if not done and r.down then
			local k = (now - r.t) / r.s
			done = k >= 1
			if done then
				r.entry.rise = nil
				give(r.entry)
			else
				table.insert(moveParts, r.entry.part)
				table.insert(moveCFrames, r.cf * CFrame.new(0, -r.h * k * k, 0))
			end
		elseif not done then
			local left = 1 - (now - r.t) / r.s
			done = left <= 0
			table.insert(moveParts, r.entry.part)
			table.insert(moveCFrames, if done then r.cf else r.cf * CFrame.new(0, -r.h * left * left, 0))
			if done then r.entry.rise = nil end
		end
		if done then
			rising[i] = rising[#rising]
			rising[#rising] = nil
		end
	end
end

local function dropOne(p)
	if p.entry then
		give(p.entry)
		p.entry = nil
	end
end

-- The same, but it sinks away instead of vanishing (a plant too far off to be shown).
local function sinkOne(p)
	local entry = p.entry
	if not entry then return end
	if #rising >= CFG.RiseMost or not entry.cf then return dropOne(p) end
	local r = { entry = entry, cf = entry.cf, h = (entry.h or 1) * MESH[p.name].Size.Y, t = clockNow, s = CFG.Rise * Rings.quick, down = true }
	entry.rise, p.entry = r, nil
	table.insert(rising, r)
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

-- Dresses the tile's patches from where it stopped last time. Returns false when the time ran out first.
local function dress(tile, set, band, stopAt)
	local show, tint = band.show, band.tint
	local list = set.patches
	local quick = tile.shownSet ~= nil and not set.kept -- everything is new in the place of something old: no dip
	while tile.dressAt < #list do
		if tile.dressAt % 3 == 2 and os.clock() >= stopAt then return false end
		tile.dressAt += 1
		local p = list[tile.dressAt]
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
			instant = true
		end
		p.haze = band.haze
		if p.rank and tile.shownSet == set then instant = false end -- a plant that comes back rises
		if set.kept and tile.shownSet ~= set then instant = false end -- new ground beside grass that stands
		if band.keep and p.rank and p.rank > band.keep then
			sinkOne(p)
		else
			dressOne(p, show, tint, band.wide)
		end
		instant = quick
	end
	return true
end

-- A tile placed again keeps the patches that stand already: the new set takes them over, and only what is new comes up.
local function handOver(old, new)
	local have, left = {}, {}
	for _, p in old.patches do
		local k = keyOf(p)
		if have[k] then table.insert(left, p) else have[k] = p end
	end
	for i, p in new.patches do
		local k = keyOf(p)
		local was = have[k]
		if was then
			have[k] = nil
			was.plane, was.turn, was.w, was.h, was.y, was.color, was.ground = p.plane, p.turn, p.w, p.h, p.y, p.color, p.ground
			new.patches[i], new.kept = was, true
		end
	end
	for _, p in have do table.insert(left, p) end
	old.patches = left
end

local function undress(set)
	for _, p in set.patches do
		sinkOne(p)
		if p.kids then
			for _, kid in p.kids do dropOne(kid) end
		end
	end
end

-- A set is whole: when to ask again for ground it did not find. Soon, if land arrived while it was being placed.
local function placed(tile, set, now, wait)
	tile.placedAt, tile.due = now, nil
	if set.late and set.missing then
		set.tries, wait, tile.due = 0, CFG.Again, true
	end
	set.late = nil
	tile.retryAt = now + wait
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
			fresh = newSet()
			fresh.tries = set.tries + 1
			tile.fresh = fresh
		end
		if not growSet(ring, tile, fresh, topY, stopAt) then return false end
		tile.fresh = nil
		if tile.shownSet == set and set.done then handOver(set, fresh) end
		placed(tile, fresh, now, CFG.Retry * (fresh.tries + 1))
		set = fresh
	elseif not set then
		set = newSet()
		tile.set = set
	end
	if not set.done then
		if not growSet(ring, tile, set, topY, stopAt) then return false end
		placed(tile, set, now, CFG.Retry)
	end
	tile.set = set
	if tile.dressing ~= set or tile.dressBand ~= want or tile.dirty then
		if tile.dressing and tile.dressing ~= set and tile.dressing ~= tile.shownSet then undress(tile.dressing) end
		tile.dressing, tile.dressBand, tile.dressAt, tile.dirty = set, want, 0, false
	end
	instant = tile.shownSet ~= nil and not set.kept
	local done = dress(tile, set, ring.bands[want], stopAt)
	instant = false
	if not done then return false end
	-- the old patches go only now that the new ones stand
	if tile.shownSet and tile.shownSet ~= set then
		undress(tile.shownSet)
		flushPark()
	end
	if not tile.shownSet then tile.stands = now + CFG.Rise end
	tile.shownSet, tile.shown, tile.dressing = set, want, nil
	return true
end

local function hideTile(tile)
	if tile.dressing and tile.dressing ~= tile.shownSet then undress(tile.dressing) end
	if tile.shownSet then undress(tile.shownSet) end
	tile.shownSet, tile.shown, tile.want, tile.dressing = nil, nil, nil, nil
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

-- Which tiles a ring wants, worked out column by column over as many frames as it takes; the old list of work goes
-- on meanwhile.
local function beginPlan(ring, here, lead)
	local size = ring.Tile
	local reach = if ring.to > 0 then math.ceil(ring.to * 1.25 / size) else -1
	local ccx, ccz = math.floor(here.X / size), math.floor(here.Z / size)
	local last = ring.lastHere
	if last and (here - last).Magnitude > 100 then ring.sweepAt = 0 end -- a jump: what stood there is left behind
	ring.lastHere = here
	ring.plan = { here = here, lead = lead, cx = ccx - reach, to = ccx + reach, z0 = ccz - reach, z1 = ccz + reach, list = {} }
end

local function planSome(ring, now, stopAt)
	local p = ring.plan
	local size, here, lead, list = ring.Tile, p.here, p.lead, p.list
	local scale = size / 16 -- the ragged edge is drawn in tiles of 16 studs, the same for every ring
	local far2 = (ring.to * 1.25) ^ 2
	while p.cx <= p.to do
		local cx = p.cx
		local x = (cx + 0.5) * size
		local dx = x - here.X
		for cz = p.z0, p.z1 do
			local z = (cz + 0.5) * size
			local dz = z - here.Z
			local d2 = dx * dx + dz * dz
			local k = key(cx, cz)
			local tile = ring.tiles[k]
			local want = nil
			if d2 < far2 then want = bandFor(ring, edgeDistance(math.sqrt(d2), cx * scale, cz * scale), tile and tile.want) end
			if ring.Name == "Plants" and heldBy and d2 < (ring.from * 1.5) ^ 2 then
				-- the moving grass holds these plants while it stands; they change hands only when the other side is ready
				local holds, whole = heldBy(cx, cz)
				if holds and whole then
					want = nil
				elseif tile and tile.want and not want then
					want = tile.want
				elseif not holds and not want and math.sqrt(d2) > ring.from * 0.7 then
					want = 1
				end
			end
			if not want then
				if tile and tile.want then hideTile(tile) end
			else
				if not tile then
					tile = { cx = cx, cz = cz, x = x, z = z, s = 0, retryAt = 0, placedAt = 0, dressAt = 0 }
					ring.tiles[k] = tile
				end
				tile.want = want
				if needsWork(tile, now) then
					local lx, lz = x - lead.X, z - lead.Z
					tile.s = lx * lx + lz * lz
					table.insert(list, tile)
				end
			end
		end
		p.cx += 1
		if p.cx <= p.to and os.clock() >= stopAt then break end
	end
	flushPark()
	if p.cx <= p.to then return false end
	table.sort(list, byLead)
	ring.work, ring.workAt, ring.plan = list, 1, nil
	return true
end

-- Tiles left behind (after a jump, or when you outran a plan) are hidden, and those far away forgotten.
local function sweepSome(ring, here, now, stopAt)
	local list = ring.sweep
	if not list then
		if now < (ring.sweepAt or 0) then return end
		ring.sweepAt = now + CFG.SweepEvery * ring.Slow
		list = {}
		for k in ring.tiles do table.insert(list, k) end
		ring.sweep = list
	end
	local reach, forget = ring.to * 1.25 + ring.Tile, (ring.to * CFG.Forget) ^ 2
	for i = 1, #list do
		local k = table.remove(list)
		local tile = ring.tiles[k]
		if tile then
			local dx, dz = tile.x - here.X, tile.z - here.Z
			local d2 = dx * dx + dz * dz
			if d2 > reach * reach and tile.want then hideTile(tile) end
			if d2 > forget and not tile.want then ring.tiles[k] = nil end
		end
		if i % 32 == 0 and os.clock() >= stopAt then break end
	end
	flushPark()
	if #list == 0 then ring.sweep = nil end
end

---------------------------------------------------------------------------
-- For GrassSystem: the same calls as GrassCarpet
---------------------------------------------------------------------------
-- deps: groundAt(x, z, topY, depth), edgeDistance(d, cx, cz), folder
function Rings.setup(deps)
	groundAt, edgeDistance, folder, heldBy = deps.groundAt, deps.edgeDistance, deps.folder, deps.heldBy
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
	return true, Meadow.hasUse(source)
end

-- near = how far the moving blades reach; r = { Sward, Plants, Broad, Horizon } in studs (0 = that ring is off).
function Rings.setRange(near, r)
	local last = nil
	local from = 0
	for i, ring in RINGS do
		local to = r[ring.Name] or 0
		if ring.Name == "Plants" then
			ring.from, ring.to = near, to
			-- fewer and broader with distance: thin stalks that are narrower than a pixel would shimmer
			ring.bands = {
				{ upTo = to * 0.5, show = 1, tint = 0 },
				{ upTo = to * 0.68, show = 0.97, tint = 0, keep = 0.72, wide = 1.1 },
				{ upTo = to * 0.84, show = 0.9, tint = 0, keep = 0.48, wide = 1.25 },
				{ upTo = to, show = 0.75, tint = 0, keep = 0.26, wide = 1.45 },
			}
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
		ring.planAt, ring.plan = 0, nil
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

local turnNo = 0
function Rings.step(here, lead, now, budgetMs)
	clockNow = now
	local t0 = os.clock()
	local stopAt = t0 + budgetMs / 1000
	local planStop = t0 + budgetMs / 1000 * CFG.PlanShare
	-- at most one ring is being planned at a time
	local planning = nil
	for _, ring in RINGS do
		if ring.plan then planning = ring break end
	end
	for _ = 1, if planning then 0 else #RINGS do
		planNext = planNext % #RINGS + 1
		local ring = RINGS[planNext]
		local cx, cz = math.floor(here.X / ring.Tile), math.floor(here.Z / ring.Tile)
		if now >= ring.planAt or ((cx ~= ring.cx or cz ~= ring.cz) and now >= (ring.soonest or 0)) then
			ring.planAt, ring.cx, ring.cz = now + CFG.PlanInterval * ring.Slow, cx, cz
			ring.soonest = now + 0.1 * ring.Slow
			beginPlan(ring, here, lead)
			planning = ring
			break
		end
	end
	if planning then
		planSome(planning, now, planStop)
	else
		sweepSome(RINGS[planNext], here, now, planStop)
		planNext = planNext % #RINGS + 1
	end
	-- the inner rings first; every fourth frame the outer ones, so a long ride does not leave the distance empty
	turnNo += 1
	local outer = turnNo % 4 == 0
	for i = 1, #RINGS do
		local ring = RINGS[if outer then #RINGS + 1 - i else i]
		local topY = here.Y + (if ring.Far then 600 else 200)
		while ring.workAt <= #ring.work and os.clock() < stopAt and #rising < CFG.RiseMost - 250 do -- the rest waits for room to come up
			local tile = ring.work[ring.workAt]
			if tile.want and needsWork(tile, now) and not workTile(ring, tile, topY, now, stopAt) then break end
			ring.workAt += 1
		end
	end
	trim(now)
	flushPark()
	riseAll(now)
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

-- A map part arrived over this box after its tiles were placed: place them again soon (the old patches stay up
-- meanwhile). onlyGround: it is ground for grass itself, so only tiles that missed some ground need it.
function Rings.late(x0, z0, x1, z1, onlyGround)
	local now = os.clock()
	for _, ring in RINGS do
		if ring.to <= 0 then continue end
		eachTile(ring, x0, z0, x1, z1, function(tile)
			local any = false
			for _, slot in { "set", "fresh" } do
				local set = tile[slot]
				if set and not set.done then
					set.late = true -- still being placed: part of it was asked for before this arrived
				elseif set and (set.missing or not onlyGround) then
					set.missing, set.tries, any = true, 0, true
				end
			end
			-- never pushed back by the next part that arrives: that kept whole fields bare while the map streamed in
			if any and not tile.due then
				tile.due, tile.retryAt = true, math.max(now + CFG.Soon, tile.placedAt + CFG.Again)
			end
		end)
	end
end

function Rings.clear(id, x, z, r, flat)
	local c = { x = x, z = z, r = r, flat = flat, cells = {} }
	clearings[id] = c
	local reach = r + 10 -- half a wide patch
	for i = (x - reach) // 16, (x + reach) // 16 do
		for j = (z - reach) // 16, (z + reach) // 16 do
			local k = i * 65536 + j
			clearCells[k] = clearCells[k] or {}
			table.insert(clearCells[k], c)
			table.insert(c.cells, k)
		end
	end
	touch(c)
end
function Rings.unclear(id)
	local c = clearings[id]
	if not c then return end
	clearings[id] = nil
	for _, k in c.cells do
		local list = clearCells[k]
		table.remove(list, table.find(list, c))
		if #list == 0 then clearCells[k] = nil end
	end
	touch(c)
end
function Rings.dip() end -- cuts are GrassTouch's work here

function Rings.clearAll()
	for _, ring in RINGS do
		for _, tile in ring.tiles do hideTile(tile) end
		table.clear(ring.tiles)
		ring.work, ring.workAt, ring.planAt, ring.plan, ring.sweep = {}, 1, 0, nil, nil
	end
	for i = #rising, 1, -1 do -- those still sinking belong to no tile any more
		local r = rising[i]
		if r.down and r.entry.rise == r then
			table.remove(rising, i)
			give(r.entry)
		end
	end
	flushPark()
end

-- Whether the still plants of a tile (16 studs, as the chunks) have come up.
function Rings.standing(cx, cz, now)
	for _, ring in RINGS do
		if ring.Name == "Plants" then
			local tile = ring.tiles[key(cx, cz)]
			return tile ~= nil and tile.shownSet ~= nil and now >= (tile.stands or 0)
		end
	end
	return true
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
						if whole then
							instant = true
							dressOne(kid, show, tint)
							instant = false
						end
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
