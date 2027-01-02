"""The flashing repairs, as text swaps. flash.py IN_DIR OUT_DIR"""
import sys
I,O=sys.argv[1:3]
def load(n): return open(f'{I}/{n}.lua').read()
def sw(t,a,b):
    assert t.count(a)==1,(t.count(a),a[:90]); return t.replace(a,b)
r=load('GrassRings')
# 1 the roll of the dice belongs to the spot
r=sw(r,'''-- Places one patch, or puts its four quarters''','''-- Dice that belong to a spot: a tile placed again when more land has arrived gives every old patch the same throw.
local function roll(x, z, i)
	return math.sin(x * 12.9898 + z * 78.233 + i * 37.719) * 43758.5453 % 1
end
local function keyOf(p)
	return math.floor(p.x * 4) .. " " .. math.floor(p.z * 4) .. " " .. math.floor(p.size * 8) .. " " .. p.name
end

-- Places one patch, or puts its four quarters''')
r=sw(r,'local r1, r2, r3, pick = set.rng:NextNumber(), set.rng:NextNumber(), set.rng:NextNumber(), set.rng:NextNumber()','local r1, r2, r3, pick = roll(x, z, 1), roll(x, z, 2), roll(x, z, 3), roll(x, z, 4)')
r=sw(r,'local jx, jz = (set.rng:NextNumber() - 0.5) * 0.2, (set.rng:NextNumber() - 0.5) * 0.2','local u, v = tile.cx * n + i, tile.cz * n + j\n\t\tlocal jx, jz = (roll(u, v, ring.i + 5) - 0.5) * 0.2, (roll(u, v, ring.i + 11) - 0.5) * 0.2')
r=sw(r,'''local function newSet(ring, tile)
	return {
		patches = {}, stack = {}, cell = 0, solid = false, missing = false, done = false, tries = 0, plants = nil,
		rng = Random.new(tile.cx * 15485863 + tile.cz * 32452843 + ring.i),
	}
end''','''local function newSet()
	return { patches = {}, stack = {}, cell = 0, solid = false, missing = false, done = false, tries = 0, plants = nil }
end''')
r=r.replace('newSet(ring, tile)','newSet()')
r=sw(r,'Rise = 0.45,','Rise = 0.35,')
r=sw(r,'RiseMost = 500,','RiseMost = 900,')
# 2 patches that stand already stay the same ones
r=sw(r,'''local function undress(set)
	for _, p in set.patches do
		if p.rank then sinkOne(p) else dropOne(p) end''','''-- A tile placed again keeps the patches that stand already: the new set takes them over, and only what is new comes up.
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
		sinkOne(p)''')
r=sw(r,'''		tile.fresh = nil
		placed(tile, fresh, now, CFG.Retry * (fresh.tries + 1))''','''		tile.fresh = nil
		if tile.shownSet == set and set.done then handOver(set, fresh) end
		placed(tile, fresh, now, CFG.Retry * (fresh.tries + 1))''')
r=sw(r,'''	local list = set.patches
	while tile.dressAt < #list do''','''	local list = set.patches
	local quick = tile.shownSet ~= nil and not set.kept -- everything is new in the place of something old: no dip
	while tile.dressAt < #list do''')
r=sw(r,'''		if p.rank and tile.shownSet == set then instant = false end -- a plant that comes back rises''','''		if p.rank and tile.shownSet == set then instant = false end -- a plant that comes back rises
		if set.kept and tile.shownSet ~= set then instant = false end -- new ground beside grass that stands''')
r=sw(r,'''		instant = tile.shownSet ~= nil
	end
	return true''','''		instant = quick
	end
	return true''')
r=sw(r,'''	instant = tile.shownSet ~= nil
	local done = dress(''','''	instant = tile.shownSet ~= nil and not set.kept
	local done = dress(''')
# 4 plants: chunk and ring hand over to each other
r=sw(r,'''	tile.shownSet, tile.shown, tile.dressing = set, want, nil
	return true''','''	if not tile.shownSet then tile.stands = now + CFG.Rise end
	tile.shownSet, tile.shown, tile.dressing = set, want, nil
	return true''')
r=sw(r,'''				if not tile then
					tile = {''','''				if not tile then
					tile = {''')
r=sw(r,'''			if not want then
				if tile and tile.want then hideTile(tile) end''','''			if ring.Name == "Plants" and heldBy and d2 < (ring.from * 1.5) ^ 2 then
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
				if tile and tile.want then hideTile(tile) end''')
r=sw(r,'local groundAt, edgeDistance, folder\n','local groundAt, edgeDistance, folder\nlocal heldBy = nil -- (cx, cz) -> do the moving blades stand on this tile, and all of them\n')
r=sw(r,'groundAt, edgeDistance, folder = deps.groundAt, deps.edgeDistance, deps.folder','groundAt, edgeDistance, folder, heldBy = deps.groundAt, deps.edgeDistance, deps.folder, deps.heldBy')
r=sw(r,'''-- parts shown, tiles still waiting''','''-- Whether the still plants of a tile (16 studs, as the chunks) have come up.
function Rings.standing(cx, cz, now)
	for _, ring in RINGS do
		if ring.Name == "Plants" then
			local tile = ring.tiles[key(cx, cz)]
			return tile ~= nil and tile.shownSet ~= nil and now >= (tile.stands or 0)
		end
	end
	return true
end

-- parts shown, tiles still waiting''')
open(f'{O}/GrassRings.lua','w').write(r)

s=load('GrassSystem')
# blades rise and sink
s=sw(s,'''-- Gives a blade its parts for a detail band (from the pools).''','''-- Meadow blades come up and sink away in a moment; nothing pops. Cover.still = true while blades take the place of the same ones.
Cover.moving, Cover.still = {}, false
Cover.RISE, Cover.MOST = 0.3, 1200 -- seconds; blades on their way at once (after a jump the rest stands at once)
function Cover.full(b) -- no room for another one; close to you there is always some
	local here, most = Cover.here, Cover.MOST
	if #Cover.moving < most then return false end
	return not here or #Cover.moving >= most * 2 or (b.pos - here).Magnitude > 34
end
function Cover.rise(b)
	if not Cover.meadow or Cover.still or Cover.full(b) then return end
	b.down, b.cf0 = b.hShown or b.h, nil
	local r = { b = b, h = b.down, t = os.clock() }
	b.rise = r
	table.insert(Cover.moving, r)
end
-- Takes the blade's parts away from it: they sink and then go to their pools. False = do it at once.
function Cover.sink(b)
	if not b.sprig or not b.cf0 or not Cover.meadow or Cover.still or Cover.full(b) then return false end
	table.insert(Cover.moving, { p = b.part, v = b.variant, cf = if b.rise then CFrame.new(0, -b.down, 0) * b.cf0 else b.cf0, h = b.hShown or b.h, t = os.clock(), f = b.fpart, fcf = b.fcf })
	b.part, b.sprig, b.fpart, b.bloom, b.ch, b.cf0, b.rise, b.down = nil, nil, nil, nil, nil, nil, nil, nil
	return true
end
-- One step for all of them, added to the list of parts to move.
function Cover.moveAll(now, n, parts, cfs, seat)
	local list = Cover.moving
	for i = #list, 1, -1 do
		local r = list[i]
		local b, k = r.b, (now - r.t) / Cover.RISE
		local done = k >= 1
		if b then
			if b.rise ~= r or not b.part then
				done = true
			else
				local left = if done then 0 else (1 - k) * (1 - k)
				b.down = r.h * left
				if b.cf0 then
					local cf = if done then b.cf0 else CFrame.new(0, -b.down, 0) * b.cf0
					n += 1
					parts[n], cfs[n] = b.part, cf
					if b.fpart then
						n += 1
						parts[n], cfs[n] = b.fpart, cf * b.tip * b.seat
					end
				end
				if done then b.rise, b.down = nil, nil end
			end
		elseif done then
			giveSprig(r.p, r.v)
			if r.f then Cover.giveFlower(r.f) end
		else
			local low = CFrame.new(0, -r.h * k * k, 0)
			n += 1
			parts[n], cfs[n] = r.p, low * r.cf
			if r.f and r.fcf then
				n += 1
				parts[n], cfs[n] = r.f, low * r.fcf
			end
		end
		if done then
			list[i] = list[#list]
			list[#list] = nil
		end
	end
	return n
end
-- Everything still on its way, at once (before the grass is cleared).
function Cover.endMoves()
	for _, r in Cover.moving do
		if r.b then
			if r.b.rise == r then r.b.rise, r.b.down = nil, nil end
		else
			giveSprig(r.p, r.v)
			if r.f then Cover.giveFlower(r.f) end
		end
	end
	table.clear(Cover.moving)
end

-- Gives a blade its parts for a detail band (from the pools).''')
s=sw(s,'''-- Returns a blade's parts to the pools (parked: call flushPark after).
local function releaseBlade(b)
''','''-- Returns a blade's parts to the pools (parked: call flushPark after).
Cover.giveFlower = giveFlower
local function releaseBlade(b)
	if Cover.sink(b) then return end
	b.rise, b.down, b.cf0 = nil, nil, nil
''')
s=sw(s,'''		cf = bladeCFrame(b, ax, az)
		n += 1
		parts[n] = b.part''','''		cf = bladeCFrame(b, ax, az)
		if b.sprig then
			b.cf0 = cf -- where it stands, for a blade that comes up or goes
			if b.rise then
				if parts == Cover.list then return n end -- Cover.moveAll moves it this frame
				cf = CFrame.new(0, -b.down, 0) * cf
			end
		end
		n += 1
		parts[n] = b.part''')
s=sw(s,'''		n += 1
		parts[n] = b.fpart
		cfs[n] = cf * b.tip * b.seat
''','''		n += 1
		parts[n] = b.fpart
		cf = cf * b.tip * b.seat
		cfs[n], b.fcf = cf, cf
''')
s=sw(s,'''		b.push, b.pushV, b.pushX, b.pushZ, b.flat = 0, 0, 0, 0, 0
		if b.flower''','''		b.push, b.pushV, b.pushX, b.pushZ, b.flat = 0, 0, 0, 0, 0
		Cover.rise(b)
		if b.flower''')
s=sw(s,'''	n = housekeeping(now, n)
''','''	n = housekeeping(now, n)
	if #Cover.moving > 0 then
		n = Cover.moveAll(now, n, movedParts, movedCFrames)
		-- parts that have sunk are parked in one go; none of them is in the list above
		flushPark()
	end
''')
s=sw(s,'''	if Cover.Touch then Cover.Touch.reset() end
	for k in pairs(chunks) do hideChunk(k) end''','''	if Cover.Touch then Cover.Touch.reset() end
	Cover.still = true
	for k in pairs(chunks) do hideChunk(k) end
	Cover.still = false
	Cover.endMoves()''')
s=sw(s,'local movedParts, movedCFrames = {}, {}','local movedParts, movedCFrames = {}, {}\nCover.list = movedParts')
# 5 curved
s=sw(s,'''		hideChunk(k)
		showChunk(k, data, ws, wx, wz, lod)
		return
	end''','''		hideChunk(k)
		showChunk(k, data, ws, wx, wz, lod)
		workChunk(k, chunks[k], math.huge) -- in the same frame, or the near grass blinks
		return
	end''')
# renew swaps the same blades
s=sw(s,'''	hideChunk(job.k)
	cache[job.k] = job.data
	showChunk(job.k, job.data, ws, wx, wz, lod)
	workChunk(job.k, chunks[job.k], math.huge)''','''	Cover.still = true
	hideChunk(job.k)
	cache[job.k] = job.data
	showChunk(job.k, job.data, ws, wx, wz, lod)
	workChunk(job.k, chunks[job.k], math.huge)
	Cover.still = false''')
# 3 slack
s=sw(s,'''				local d = edgeDistance(sqrt(mx * mx + mz * mz), cx, cz)
				if d <= radius then
					local k = key(cx, cz)
					want[k] = true
					local ch = chunks[k]
					local lod = lodFor(d)''','''				local d = edgeDistance(sqrt(mx * mx + mz * mz), cx, cz)
				local k = key(cx, cz)
				local ch = chunks[k]
				-- what stands holds on a little, so walking to and fro over an edge changes nothing
				if d <= radius or (ch and d <= radius + 5) then
					want[k] = true
					local lod = lodFor(d)
					if ch then
						ch.leave = nil
						if ch.lod ~= lod and (lodFor(d - 3) == ch.lod or lodFor(d + 3) == ch.lod) then lod = ch.lod end
					end''')
# 4 chunk waits for the ring's plants
s=sw(s,'''-- Which chunks should exist: grows missing ones nearest first''','''-- A chunk out of range stays until the still plants of its tile have come up (they are the same plants), 2 seconds at most.
function Cover.heldBy(cx, cz)
	local ch = chunks[key(cx, cz)]
	if not ch or ch.leave then return false, false end
	return true, ch.n >= ch.target
end
function Cover.mayGo(k, now, here)
	local ch = chunks[k]
	if not ch or not Cover.meadow then return true end
	ch.leave = ch.leave or now
	local dx, dz = ch.data.x - here.X, ch.data.z - here.Z
	local far = Cover.radius() * 1.25 + 24
	return dx * dx + dz * dz > far * far or now - ch.leave > 2 or Cover.Rings.standing(ch.data.cx, ch.data.cz, now)
end

-- Which chunks should exist: grows missing ones nearest first''')
s=sw(s,'''	for _ = 1, math.min(math.max(CFG.HidesPerFrame, #Cover.drop // 6), #Cover.drop) do
		local k = table.remove(Cover.drop)
		if not want[k] then hideChunk(k) end
	end''','''	local goes = math.max(CFG.HidesPerFrame, #Cover.drop // 6)
	for i = #Cover.drop, 1, -1 do
		local k = Cover.drop[i]
		if want[k] then
			table.remove(Cover.drop, i)
		elseif goes > 0 and Cover.mayGo(k, now, here) then
			hideChunk(k)
			table.remove(Cover.drop, i)
			goes -= 1
		end
	end''')
s=sw(s,'edgeDistance = edgeDistance, folder = folder }','edgeDistance = edgeDistance, folder = folder, heldBy = Cover.heldBy }')
# 7 quality
s=sw(s,'''	level = LEVEL_OF[name] or level
	if started then clearAll() end
	Cover.refresh()''','''	level = LEVEL_OF[name] or level
	if started and Cover.meadow then
		-- what stands stays: its chunks are counted again one by one, and the rings only change their reach
		for k in pairs(cache) do
			if not chunks[k] then cache[k] = nil cacheCount -= 1 end
		end
		growJob, Cover.job = nil, nil
		for k in pairs(chunks) do Cover.stale[k] = os.clock() end
	elseif started then
		clearAll()
	end
	Cover.refresh()''')
open(f'{O}/GrassSystem.lua','w').write(s)
import shutil
for n in('GrassMeadow','GrassTouch'): shutil.copy(f'{I}/{n}.lua',f'{O}/{n}.lua')
