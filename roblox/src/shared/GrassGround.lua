--!native
--!optimize 2
-- GrassGround: what grows on ground that is in use: trodden camps, paved streets, the water's edge.
-- Put this ModuleScript in ReplicatedStorage, named "GrassGround". Client only, owner: grass thread.
-- Used by GrassSystem and GrassRings. It knows no places: the map marks a piece of ground, this decides the rest.
--
-- For the map: give the ground piece the CollectionService tag "GroundUse" and the attribute Ground:
-- Mud, moss, straw and puddles are painted into the ground's own picture (paint_ground_in_use.py): nothing thin lies
-- on top of it that could flicker.
--   "Trodden"  camps, yards, the sides of a cart road. Bare mud where people walk, pressed grass round it, and living
--              grass and weeds only where no boot comes: against tents, walls, wheels and stacks, and along the meadow.
--   "Paved"    streets and squares. Weeds only at the foot of walls, in corners, and in a few joints near them.
--   "Bank"     silt, a slope or a ledge that dips into water. Needs the attribute WaterY (height of the surface).
--              A river that falls: WaterY at the piece's middle and WaterSlope = Vector3 (rise per stud along x and z).
--              Give the piece the tag "GrassGround" too and the meadow takes over from 2.8 studs above the water,
--              up to MeadowTo studs above it (left out: all the way; the earth between vines stays bare).
--              Bulrush and reed in the shallows, water lilies further out, sedge on the wet edge.
-- Piers, steps and moorings: tag the piece "Mooring" (long side = the way people walk). Reeds and lilies then leave a
-- clear lane of water round it and out from its end, and a trodden line leads to it over the bank.
-- Nothing grows on or in a part named Walk, NoGrass, Road..., Stair... or ...Path, nor between two walls less than 5 studs apart.
-- Wear 0 to 1 (attribute, 0.6 if left out): how much the place is used. 1 = hardly anything survives.
--
-- API
--   Ground.USES[kind]                      true for the three kinds
--   Ground.plants(cx, cz, ask) -> list     everything on a 16-stud tile: { x, y, z, kind, w, h, turn, tone, own }
--                                          w, h in studs; turn about the upright axis; tone multiplies the colour;
--                                          own = the mesh has its own colours (else: take the grass colour there)
--       ask.piece(x, z) -> kind, y, wear, waterY, flows   the marked piece on top there, or nil (no lilies where it flows)
--       ask.wall(x, y, z, dx, dz, reach) -> distance, nx, nz, door   the first standing thing that way, or nil;
--                                                  door = the middle of a house front, where people go in and out
--       ask.open(x, y, z) -> bool                  nothing overhead there (grass does not start under a roof)
--       ask.pier(x, z) -> along, side, half, track  studs past the end of the nearest pier or mooring, studs from its
--                                                  middle line, half its width, studs from the trodden line that bends away
--                                                  from it over land; nil where none is near (may be left out)
--       ask.rest()                                 called often: the caller may wait for the next frame here
--       ask.piece(x, z, true) may skip looking whether something stands there
--   Ground.start(params), Ground.stop()    follows the tagged pieces; params = RaycastParams that pass grass and people
--   Ground.tile(cx, cz, rest, topY) -> list  Ground.plants on the real world, remembered; nil where no such ground lies
--   Ground.Floor                           GrassWoodFloor, once GrassSystem has found its shapes: its plants come along in Ground.tile
--   Ground.meadow(piece, position) -> bool whether the meadow grows at this spot of a Bank
--   Ground.forget(x0, z0, x1, z1)          something arrived over this box: work it out again when asked
-- The same tile always gives the same plants.

local Ground = {}
Ground.USES = { Trodden = true, Paved = true, Bank = true }

local CFG = {
	Tile = 16,
	Wear = 0.6,
	TroddenCells = 8, -- cells a side (a cell of 2 studs holds at most one thing)
	Near = 2.6, -- studs from a standing thing where nobody steps
	Clear = 0.8, -- a tuft's middle keeps this far from a wall
	Kerb = 2, -- a wall lower than this is a kerb or a step: people step over it, only small things grow there
	Seeds = 18, -- places a tile looks for a wall from
	Look = 9, -- how far each looks
	Joints = 34, -- places a tile looks for an open joint
	Shallow = 2.6, -- deepest water reed stands in
	Turn = 7, -- studs from a pier's end to where its trodden line turns along the water
	Lane = 26, Path = 40, -- studs the clear water, and the trodden line on land, go on past a pier's ends
	WetEdge = 1.3, -- height above the water where the wet edge ends
	Meadow = 2.8, Top = 3.6, -- height above the water where the meadow begins, and where the bank's own plants end
	Sky = 260, -- anything standing up to this high over a spot is a roof
	Door = 3, -- studs each side of the middle of a house front that stay free
	Alley = 5, -- between two standing things closer than this people walk from wall to wall: nothing grows at their feet
	Kept = 0.6, -- studs beside a walkway that stay free
}
Ground.CFG = CFG

local noise, clamp = math.noise, math.clamp
local function ss(a, b, v)
	local q = clamp((v - a) / (b - a), 0, 1)
	return q * q * (3 - 2 * q)
end
local function fbm(x, z, s)
	return noise(x, z, s) + 0.5 * noise(x * 2.1, z * 2.1, s + 3.3)
end
local DIRS = {}
for i = 0, 7 do DIRS[i + 1] = { math.cos(i * math.pi / 4), math.sin(i * math.pi / 4) } end

-- The nearest standing thing within reach: distance and the way it faces, or nil.
local function nearest(ask, x, y, z, reach, step)
	local best, nx, nz, door = nil, 0, 0, nil
	for i = 1, 8, step do
		local d, a, b, c = ask.wall(x, y, z, DIRS[i][1], DIRS[i][2], reach)
		if d and (not best or d < best) then best, nx, nz, door = d, a, b, c end
	end
	return best, nx, nz, door
end

local function put(list, x, y, z, kind, w, h, turn, tone, own)
	table.insert(list, { x = x, y = y, z = z, kind = kind, w = w, h = h, turn = turn, tone = tone, own = own })
end

-- Camps -----------------------------------------------------------------------------------------------------------
local function trodden(list, x, y, z, wear, rng, ask, inland)
	local a, b, c, turn = rng:NextNumber(), rng:NextNumber(), rng:NextNumber(), rng:NextNumber() * 6.283
	local used = wear + 0.55 * fbm(x / 13, z / 13, 12.3) + 0.12 * (a - 0.5)
	-- where the meadow begins, grass creeps in
	local edge = 0
	for i = 1, if inland then 0 else 8, 2 do
		if ask.piece(x + DIRS[i][1] * 5, z + DIRS[i][2] * 5, true) ~= "Trodden" then edge += 0.16 end
		if ask.piece(x + DIRS[i][1] * 2.5, z + DIRS[i][2] * 2.5, true) ~= "Trodden" then edge += 0.14 end
	end
	used -= edge
	local d, nx, nz = nil, 0, 0
	-- walked so bare that a wall beside it changes nothing: not asked
	if used < 1.32 then d, nx, nz = nearest(ask, x, y + 0.7, z, CFG.Near, 2) end
	if d and ask.wall(x, y + 0.7, z, nx, nz, CFG.Alley - d) then d = nil end -- a way through between two things is walked bare
	if d and d < CFG.Clear then x += nx * (CFG.Clear - d) z += nz * (CFG.Clear - d) end -- beside the wall, not through it
	if d then used -= 0.62 * (1 - d / CFG.Near * 0.75) end
	if used > 0.7 then
		if b > 0.93 then put(list, x, y, z, "Trodden1", 1.6 + a, 0.26, turn, 0.72, false) end
	elseif used > 0.4 then
		if b < 0.8 then put(list, x, y, z, if c < 0.5 then "Trodden1" else "Trodden2", 2.7 + 1.1 * a, 0.42, turn, 0.8 + 0.1 * c, false) end
	else
		local low = ss(0, 0.4, used)
		put(list, x, y, z, if c < 0.5 then "Tuft1" else "Tuft2", 2.1 + 0.6 * a, (1.25 - 0.65 * low) * (0.8 + 0.4 * b), turn, 0.92, false)
		if low > 0.3 and c < 0.5 then put(list, x + 0.5, y, z + 0.4, "Trodden2", 2.6, 0.36, turn + 1, 0.82, false) end
		if d and a < 0.2 then
			local k = 0.5 + 0.35 * b
			local kind = if c < 0.35 then "Nettle" elseif c < 0.7 then "Dock" else "Dandelion"
			put(list, x, y, z, kind, 2.8 * k, (if kind == "Dandelion" then 0.9 else 2.4) * k, turn, 0.95, true)
		end
	end
end

-- Streets ---------------------------------------------------------------------------------------------------------
-- A group along the foot of a wall. (nx, nz) is the way the wall faces.
local function foot(list, taken, x, z, nx, nz, wear, rng, ask)
	local rich = 0.7 + 1.1 * fbm(x / 9, z / 9, 31.7) - 0.75 * (wear - 0.4)
	if rich < 0.2 then return end
	local tx, tz = -nz, nx
	local face = math.atan2(nx, nz) -- a wall weed leans to its +z
	for i = -4, 4 do
		local a, b, c = rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
		-- bare stretches between the groups, or a long wall gets a hedge
		if noise((x + tx * i * 1.25) / 4.3, (z + tz * i * 1.25) / 4.3, 57.3) < -0.08 then continue end
		if a > rich * (1 - 0.11 * math.abs(i)) then continue end
		local px, pz = x + tx * (i * 1.25 + b * 0.6), z + tz * (i * 1.25 + b * 0.6)
		local kind, y = ask.piece(px + nx * 0.3, pz + nz * 0.3)
		if kind ~= "Paved" then continue end
		-- the wall must still be there (not a doorway: people walk through those)
		local d, _, _, door = ask.wall(px + nx * 1.2, y + 0.7, pz + nz * 1.2, -nx, -nz, 2)
		if not d or door then continue end
		if ask.wall(px + nx * 1.2, y + 0.7, pz + nz * 1.2, nx, nz, CFG.Alley - d) then continue end
		local qx, qz = px + nx * (1.2 - d + 0.1), pz + nz * (1.2 - d + 0.1)
		local key = qx // 1.1 * 4096 + qz // 1.1 -- one plant to a place, however often this wall is found
		if taken[key] then continue end
		taken[key] = true
		local k = (0.42 + 0.5 * c) * (0.7 + 0.5 * clamp(rich, 0, 1))
		local tone = 0.88 + 0.2 * b
		local kerb = not ask.wall(px + nx * 1.2, y + CFG.Kerb, pz + nz * 1.2, -nx, -nz, 2.6)
		if kerb then k *= 0.6 end
		-- a corner between two walls: nobody sweeps there
		local corner = ask.wall(qx + nx * 0.4, y + 0.7, qz + nz * 0.4, tx, tz, 1.6) or ask.wall(qx + nx * 0.4, y + 0.7, qz + nz * 0.4, -tx, -tz, 1.6)
		if corner and not kerb and a < 0.5 then
			put(list, qx + nx * 0.6, y, qz + nz * 0.6, if c < 0.6 then "Nettle" else "Dock", 2.7 * (k + 0.1), 2.3 * (k + 0.15), b * 6.283, tone, true)
		elseif c < 0.55 and not kerb then
			put(list, qx, y, qz, "Wallweed", 2.6 * k, 1.7 * k, face, tone, true)
		elseif c < 0.92 then
			put(list, qx + nx * 0.25, y, qz + nz * 0.25, "Joint", 1.5 * k + 0.4, 1.35 * k + 0.2, face, tone, true)
		else
			put(list, qx + nx * 0.4, y, qz + nz * 0.4, "Dandelion", 1.3 * k + 0.2, 0.85 * k + 0.1, b * 6.283, tone, true)
		end
	end
end
local function paved(list, x0, z0, rng, ask)
	local taken = {}
	for _ = 1, CFG.Seeds do
		local x, z, turn = x0 + rng:NextNumber() * CFG.Tile, z0 + rng:NextNumber() * CFG.Tile, rng:NextNumber() * 1.571
		local kind, y, wear = ask.piece(x, z)
		if kind ~= "Paved" or not ask.open(x, y, z) then continue end
		for i = 0, 3 do
			local dx, dz = math.cos(turn + i * 1.5708), math.sin(turn + i * 1.5708)
			local d, nx, nz = ask.wall(x, y + 0.7, z, dx, dz, CFG.Look)
			-- each stretch of wall belongs to the tile it stands in, or two tiles would plant it twice as thick
			if d and (x + dx * d) // CFG.Tile == x0 // CFG.Tile and (z + dz * d) // CFG.Tile == z0 // CFG.Tile then
				foot(list, taken, x + dx * d, z + dz * d, nx, nz, wear, rng, ask)
			end
		end
		ask.rest()
	end
	for _ = 1, CFG.Joints do -- the joints: near the walls only, the middle of a street is walked bare
		local x, z = x0 + rng:NextNumber() * CFG.Tile, z0 + rng:NextNumber() * CFG.Tile
		local a, b, c = rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
		local kind, y, wear = ask.piece(x, z)
		if kind ~= "Paved" or a > 0.95 - 0.6 * wear + 0.5 * fbm(x / 7, z / 7, 44.1) or not ask.open(x, y, z) then continue end
		local d, nx, nz, door = nearest(ask, x, y + 0.7, z, 5, 2)
		if d and not door and d > 0.4 and b > d / 5 and not ask.wall(x, y + 0.7, z, nx, nz, CFG.Alley - d) then
			local k = (0.35 + 0.4 * c) * (1.15 - d / 8)
			put(list, x, y, z, if a < 0.14 then "Dandelion" else "Joint", 1.5 * k, 1.05 * k, math.atan2(nx, nz) + (if b > 0.8 then 1.571 else 0), 0.85 + 0.2 * c, true)
		end
		ask.rest()
	end
end

-- The water's edge ------------------------------------------------------------------------------------------------
local function bank(list, x, y, z, wear, water, flows, rng, ask)
	local along, side, half, track = nil, 0, 0, 0
	if ask.pier then along, side, half, track = ask.pier(x, z) end
	local a, b, c, turn = rng:NextNumber(), rng:NextNumber(), rng:NextNumber(), rng:NextNumber() * 6.283
	local up = y - water
	local drift = 0.5 + 1.25 * fbm(x / 15, z / 15, 71.9) -- reeds stand in a few beds with open water between them
	local quiet = 1.15 - 0.8 * wear
	if up < -CFG.Shallow or up > CFG.Meadow + (CFG.Top - CFG.Meadow) * a then return end -- too deep, or the meadow's
	local lean = (a - 0.5) * 1.2
	if along then
		local ragged = 1.6 * noise(x / 5, z / 5, 8.8)
		if up < 0.6 then
			-- boats come and go here: open water beside it and out from its end
			if side < half + 7 + ragged - 0.1 * along and along < CFG.Lane then return end
		elseif along < CFG.Path then
			local off = track - math.max(half * 0.75, 1.5) - 0.6 * ragged * math.min(1, along / 6)
			if off < 0 then return end -- walked bare
			if off < 3 then -- where nobody quite steps the grass gathers
				put(list, x, y, z, if c < 0.5 then "Tuft1" else "Tuft2", 2.3 + 0.5 * a, 1.15 + 0.55 * b, turn, 0.92, false)
				if b < 0.12 then put(list, x, y, z, "Dock", 2, 1.7, turn, 0.95, true) end
				return
			end
		end
	end
	if up < 0.25 then
		if drift > 0.62 and b < 0.62 * quiet then
			local tall = 0.72 + 0.4 * c
			local kind = if noise(x / 14, z / 14, 5.1) > -0.05 then "Reed" else "Cattail"
			put(list, x, y - 0.1, z, kind, (if kind == "Reed" then 4.4 else 3) * (0.8 + 0.3 * a), (if kind == "Reed" then 6.6 else 5.2) * tall, lean, 0.88 + 0.2 * c, true)
		elseif not flows and drift < 0.42 and up < -0.5 and b < 0.16 * quiet then
			put(list, x, water + 0.12, z, "Lily", 3.4 + 2 * a, 0.26, turn, 0.9 + 0.2 * c, true)
		elseif up > -0.5 and b < 0.55 then
			put(list, x, y - 0.1, z, "Sedge", 2.2 + 0.9 * a, 1.5 + 0.7 * c, turn, 0.85 + 0.2 * c, true)
		end
	elseif up < CFG.WetEdge then
		if b < 0.5 * quiet then
			put(list, x, y - 0.05, z, "Sedge", 2 + a, 1.1 + 0.8 * c, turn, 0.9 + 0.2 * c, true)
		elseif b < 0.6 * quiet then
			put(list, x, y, z, "Dock", 2.1, 1.7, turn, 0.95, true)
		elseif b < 0.92 then
			put(list, x, y, z, if c < 0.5 then "Tuft1" else "Tuft2", 2.2 + 0.6 * a, 0.7 + 0.5 * c, turn, 0.85, false)
		end
		put(list, x + 0.7 * (b - 0.5), y, z + 0.7 * (c - 0.5), if a < 0.5 then "Trodden1" else "Trodden2", 2.6 + a, 0.55, turn + 2, 0.85, false)
	else
		put(list, x, y, z, if c < 0.5 then "Tuft1" else "Tuft2", 2.4 + 0.6 * a, 0.75 + 0.5 * b, turn, 0.92, false)
		put(list, x + b - 0.5, y, z + c - 0.5, if a < 0.5 then "Trodden1" else "Trodden2", 3 + a, 0.7, turn + 2, 0.9, false)
		if a < 0.05 then put(list, x, y, z, "Dandelion", 1.2, 0.8, turn, 1, true) end
	end
end

-- What ask.pier answers, for a set of { x, z, wx, wz (the way people walk), long, half (half its length and width) }.
function Ground.nearPier(set, x, z)
	local best, along, side, half, track = math.huge, nil, 0, 0, 0
	for _, q in set do
		local dx, dz = x - q.x, z - q.z
		local far = q.long + CFG.Path
		if dx > far or dx < -far or dz > far or dz < -far then continue end
		if q.long < 1.5 then -- a single post
			local d = math.sqrt(dx * dx + dz * dz)
			if not along and d < 4.5 then along, side, half, track = 0, d, -2.5, d end
			continue
		end
		local u, v = math.max(math.abs(dx * q.wx + dz * q.wz) - q.long, 0), dz * q.wx - dx * q.wz
		local bend = if (q.x * 0.37 + q.z * 0.73) % 1 < 0.5 then 1 else -1
		-- the trodden line: straight up from the pier, then round a corner and along the water
		local t = math.abs(v)
		if u > CFG.Turn then t = math.sqrt(t * t + (u - CFG.Turn) ^ 2) end
		if v * bend > 0 then t = math.min(t, math.abs(u - CFG.Turn - 0.8 * noise(v / 9, q.x / 7, 3.3))) end
		v = math.abs(v)
		local near = u + math.min(v, t)
		if u < CFG.Path and v < CFG.Path and math.min(v, t) < q.half + 12 and near < best then
			best, along, side, half, track = near, u, v, q.half, t
		end
	end
	return along, side, half, track
end

function Ground.plants(cx, cz, ask)
	local list, size = {}, CFG.Tile
	local rng = Random.new(cx * 73856093 + cz * 19349663 + 11)
	local x0, z0 = cx * size, cz * size
	local n = CFG.TroddenCells
	local cell = size / n
	-- a tile well inside the camp need not look for the meadow's edge
	local inland = true
	for i = -1, 3 do
		for j = -1, 3 do inland = inland and ask.piece(x0 + (i + 0.5) * size / 3, z0 + (j + 0.5) * size / 3, true) == "Trodden" end
	end
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			local x, z = x0 + (i + rng:NextNumber()) * cell, z0 + (j + rng:NextNumber()) * cell
			local kind, y, wear, water, flows = ask.piece(x, z)
			if kind and kind ~= "Paved" and not ask.open(x, y, z) then
				kind = nil
			end
			if kind == "Trodden" then
				trodden(list, x, y, z, wear, rng, ask, inland)
			elseif kind == "Bank" and water then
				bank(list, x, y, z, wear, water, flows, rng, ask)
			end
			ask.rest()
		end
	end
	paved(list, x0, z0, rng, ask)
	return list
end

---------------------------------------------------------------------------
-- The real world: which pieces are marked, and what the rays find
---------------------------------------------------------------------------
local KINDS = { "Trodden1", "Trodden2", "Joint", "Wallweed", "Reed", "ReedFar", "Cattail", "Sedge", "Lily" }
Ground.KINDS = KINDS -- the meshes only this module uses

local TAG, PIER = "GroundUse", "Mooring"
local piers = {} -- [piece] = where it lies
local HUGE = 4096 -- a piece over more tiles than this is kept on a list of its own
local cells, large, boxes = {}, {}, {} -- [tile] = { [piece] = true }; { [piece] = box }; [piece] = box
local lists, building, count = {}, {}, 0
local conns = {}
local around = nil -- the caller's RaycastParams
local function key(cx, cz) return cx * 131072 + cz end

local function eachCell(b, fn)
	for cx = b.x0 // CFG.Tile, b.x1 // CFG.Tile do
		for cz = b.z0 // CFG.Tile, b.z1 // CFG.Tile do fn(key(cx, cz)) end
	end
end
function Ground.forget(x0, z0, x1, z1)
	if Ground.Floor then Ground.Floor.forget(x0, z0, x1, z1) end
	if next(lists) == nil and next(building) == nil then return end
	x0, z0, x1, z1 = x0 - CFG.Look, z0 - CFG.Look, x1 + CFG.Look, z1 + CFG.Look -- a wall counts for the tile beside it too
	if (x1 - x0) * (z1 - z0) > HUGE * 256 then
		lists, building, count = {}, {}, 0
		return
	end
	eachCell({ x0 = x0, z0 = z0, x1 = x1, z1 = z1 }, function(k)
		if lists[k] then lists[k] = nil count -= 1 end
		building[k] = nil
	end)
end
local function add(p)
	if boxes[p] or not p:IsA("BasePart") or not Ground.USES[p:GetAttribute("Ground")] then return end
	local cf, sz = p.CFrame, p.Size
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local hx = (math.abs(r.X) * sz.X + math.abs(u.X) * sz.Y + math.abs(l.X) * sz.Z) / 2
	local hy = (math.abs(r.Y) * sz.X + math.abs(u.Y) * sz.Y + math.abs(l.Y) * sz.Z) / 2
	local hz = (math.abs(r.Z) * sz.X + math.abs(u.Z) * sz.Y + math.abs(l.Z) * sz.Z) / 2
	local at = cf.Position
	local b = { x0 = at.X - hx, x1 = at.X + hx, z0 = at.Z - hz, z1 = at.Z + hz, y0 = at.Y - hy, y1 = at.Y + hy }
	boxes[p] = b
	if (hx * 2 / CFG.Tile + 1) * (hz * 2 / CFG.Tile + 1) > HUGE then
		large[p] = b
	else
		eachCell(b, function(k)
			local c = cells[k]
			if not c then c = {} cells[k] = c end
			c[p] = true
		end)
	end
	Ground.forget(b.x0, b.z0, b.x1, b.z1)
end
local function remove(p)
	local b = boxes[p]
	if not b then return end
	boxes[p], large[p] = nil, nil
	eachCell(b, function(k)
		local c = cells[k]
		if c then
			c[p] = nil
			if next(c) == nil then cells[k] = nil end
		end
	end)
end

local function addPier(p)
	if piers[p] or not p:IsA("BasePart") then return end
	local cf, sz = p.CFrame, p.Size
	local way, long, wide = cf.RightVector, sz.X, sz.Z
	if sz.Z > sz.X then way, long, wide = cf.LookVector, sz.Z, sz.X end
	local flat = math.max(math.sqrt(way.X * way.X + way.Z * way.Z), 1e-3)
	local at = cf.Position
	piers[p] = { x = at.X, z = at.Z, wx = way.X / flat, wz = way.Z / flat, long = long / 2, half = wide / 2 }
	local r = long / 2 + CFG.Path
	Ground.forget(at.X - r, at.Z - r, at.X + r, at.Z + r)
end
local function removePier(p) piers[p] = nil end
function Ground.pier(x, z)
	return Ground.nearPier(piers, x, z)
end

local function waterAt(p, x, z)
	local y = p:GetAttribute("WaterY")
	local slope = y and p:GetAttribute("WaterSlope")
	if slope then
		local at = p.Position
		y += slope.X * (x - at.X) + slope.Z * (z - at.Z)
	end
	return y
end
function Ground.meadow(p, at)
	local y = waterAt(p, at.X, at.Z)
	if not y or at.Y - y < CFG.Meadow or at.Y - y > (p:GetAttribute("MeadowTo") or math.huge) then return false end
	if next(piers) == nil then return true end
	local along, _, half, track = Ground.pier(at.X, at.Z)
	return not along or along > CFG.Path or track > math.max(half, 1.5) + 3
end

function Ground.start(params)
	around = params
	if #conns > 0 then return end
	local Tags = game:GetService("CollectionService")
	for _, p in Tags:GetTagged(PIER) do addPier(p) end
	table.insert(conns, Tags:GetInstanceAddedSignal(PIER):Connect(addPier))
	table.insert(conns, Tags:GetInstanceRemovedSignal(PIER):Connect(removePier))
	for _, p in Tags:GetTagged(TAG) do add(p) end
	table.insert(conns, Tags:GetInstanceAddedSignal(TAG):Connect(add))
	table.insert(conns, Tags:GetInstanceRemovedSignal(TAG):Connect(remove))
end
function Ground.stop()
	for _, c in conns do c:Disconnect() end
	table.clear(conns)
	cells, large, boxes, lists, building, count, piers = {}, {}, {}, {}, {}, 0, {}
end

-- Parts people are meant to walk on, by the names the map gives them. One that lies level with the marked ground is not
-- seen by a ray from above, so they are gathered once per tile.
local function isWay(name)
	name = string.lower(name)
	return name == "walk" or name == "nograss" or string.match(name, "path$") ~= nil or string.match(name, "^road") ~= nil
		or string.find(name, "_road_", 1, true) ~= nil or string.match(name, "^stair") ~= nil
end
Ground.isWay = isWay
local function waysIn(cx, cz, y0, y1)
	local found, size = {}, CFG.Tile + 2 * CFG.Look
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Exclude
	over.FilterDescendantsInstances = around.FilterDescendantsInstances
	for _, p in workspace:GetPartBoundsInBox(CFrame.new((cx + 0.5) * CFG.Tile, (y0 + y1) / 2, (cz + 0.5) * CFG.Tile), Vector3.new(size, y1 - y0 + 6, size), over) do
		if not boxes[p] and isWay(p.Name) then table.insert(found, { p.CFrame, p.Size.X / 2 + CFG.Kept, p.Size.Y / 2, p.Size.Z / 2 + CFG.Kept }) end
	end
	return found
end

local function real(pieces, y0, y1, rest, ways)
	local only = RaycastParams.new()
	only.FilterType = Enum.RaycastFilterType.Include
	only.FilterDescendantsInstances = pieces
	local ask = { rest = rest or function() end, pier = if next(piers) then Ground.pier else nil }
	function ask.piece(x, z, rough)
		-- the marked piece itself, also under the eaves of a roof
		local hit = workspace:Raycast(Vector3.new(x, y1 + 1, z), Vector3.new(0, y0 - y1 - 2, 0), only)
		if not hit or hit.Normal.Y < 0.6 then return nil end
		local p, y = hit.Instance, hit.Position.Y
		if not rough then
			local top = workspace:Raycast(Vector3.new(x, y + 2.6, z), Vector3.new(0, -2.55, 0), around)
			if top and not boxes[top.Instance] then return nil end -- a crate, a step, a road over it
			for _, w in ways do
				local at = w[1]:PointToObjectSpace(Vector3.new(x, y, z))
				if math.abs(at.X) < w[2] and math.abs(at.Z) < w[4] and at.Y > -w[3] - 2.6 and at.Y < w[3] + 1.2 then return nil end
			end
		end
		return p:GetAttribute("Ground"), y, p:GetAttribute("Wear") or CFG.Wear, waterAt(p, x, z), p:GetAttribute("WaterSlope") ~= nil
	end
	function ask.wall(x, y, z, dx, dz, reach)
		local hit = workspace:Raycast(Vector3.new(x, y, z), Vector3.new(dx * reach, 0, dz * reach), around)
		local p = hit and hit.Instance
		if not p or boxes[p] or not p.Anchored then return nil end -- a cart rolls on: no weed grows round it
		local n = hit.Normal
		local flat = math.sqrt(n.X * n.X + n.Z * n.Z)
		if flat < 0.5 then return nil end
		-- a house is one box with its front drawn on it: the door is taken to be in the middle
		local door, sz = nil, p.Size
		if sz.Y >= 10 and sz.X >= 14 and sz.Z >= 14 then
			local at, face = p.CFrame:PointToObjectSpace(hit.Position), p.CFrame:VectorToObjectSpace(n)
			door = math.abs(if math.abs(face.X) > math.abs(face.Z) then at.Z else at.X) < CFG.Door
		end
		return hit.Distance, n.X / flat, n.Z / flat, door
	end
	function ask.open(x, y, z)
		-- from above, so that a spot inside a solid house is not taken for open ground
		return workspace:Raycast(Vector3.new(x, y + CFG.Sky, z), Vector3.new(0, 1 - CFG.Sky, 0), around) == nil
	end
	return ask
end

local function usedTile(cx, cz, rest)
	local k = key(cx, cz)
	if lists[k] then return lists[k] end
	local pieces, y0, y1 = {}, math.huge, -math.huge
	local function take(p)
		local b = boxes[p]
		table.insert(pieces, p)
		y0, y1 = math.min(y0, b.y0), math.max(y1, b.y1)
	end
	for p in cells[k] or {} do take(p) end
	for p, b in large do
		if b.x0 < (cx + 1) * CFG.Tile and b.x1 > cx * CFG.Tile and b.z0 < (cz + 1) * CFG.Tile and b.z1 > cz * CFG.Tile then take(p) end
	end
	if #pieces == 0 then return nil end
	-- the neighbours' pieces too: the edge of a tile looks a few studs further
	local own = {}
	for _, p in pieces do own[p] = true end
	for i = -1, 1 do
		for j = -1, 1 do
			for p in cells[key(cx + i, cz + j)] or {} do
				if not own[p] then own[p] = true take(p) end
			end
		end
	end
	building[k] = true
	local list = Ground.plants(cx, cz, real(pieces, y0, y1, rest, waysIn(cx, cz, y0, y1)))
	if building[k] then
		building[k] = nil
		if count >= 900 then lists, count = {}, 0 end
		if not lists[k] then count += 1 end
		lists[k] = list
	end
	return list
end
-- topY: from how high to look for a wood's floor
function Ground.tile(cx, cz, rest, topY)
	local used = usedTile(cx, cz, rest)
	local floor = if Ground.Floor then Ground.Floor.tile(cx, cz, topY, rest) else nil
	if not (used and floor) then return used or floor end
	local both = table.clone(used)
	table.move(floor, 1, #floor, #both + 1, both)
	return both
end

return Ground
