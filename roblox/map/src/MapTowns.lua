--!nocheck
-- Elysium: towns and landmarks for the low-poly map.
--
-- Towns.build lays a place out like a real town: a landmark in the middle, main streets
-- from it to each gate (where roads arrive), ring streets, houses on lots along both
-- sides of every street facing it, and (for walled places) a ring wall with gatehouses.
-- Each style below sets the palette, house shapes, streets and landmark.
-- Everything is plain parts and wedges so the map stays cheap to render.

local Towns = {}
local V3g -- Vector3, set from ctx (Lune has no global Vector3)

---------------------------------------------------------------- world scale standard
-- One table for every size in the world, so towns, cities and the overworld agree.
-- A player is about 5.5 studs tall (1.8 m), so 1 m is about 3 studs. Places people move
-- through use "gameplay scale", about 1.25x real, so doors, rooms and streets never feel tight.
local SCALE = {
	charHeight = 5.5, -- studs, the reference character
	studsPerMetre = 3,
	gameplay = 1.25,
	door = { w = 5, h = 8 }, -- every house door, fits the tallest race
	bigDoor = { w = 7, h = 11 }, -- inns, halls, temples, shops on squares
	gateDoor = { w = 12, h = 14 }, -- city and barbican gates
	storey = 12, -- outside height of one storey
	groundStorey = { 12, 14 }, -- ground floors are a little taller
	ceiling = 13, -- inside, floor to ceiling
	window = { w = 3, h = 4, sill = 3.5 }, -- sill height above the floor
	plinth = 1.6, -- the stone base every house stands on
	road = { main = 22, gilded = 24, pass = 14, street = 14, alley = 8, path = 10 },
	stair = { rise = 0.6, run = 1 },
	seat = 1.6, -- bench and chair seat height
	table = 2.6,
	counter = 3.4,
	lampPost = 10,
}
Towns.SCALE = SCALE

local function R(ctx, k)
	ctx.n = (ctx.n or 0) + 1
	return ctx.hash(ctx.seed, ctx.n, k or 0)
end
local function pick(ctx, list)
	return list[1 + math.floor(R(ctx) * #list) % #list]
end

---------------------------------------------------------------- occupancy grid (8-stud cells)
local function footprint(cf, w, d, pad, fn)
	for x = -w / 2 - pad, w / 2 + pad, 4 do
		for z = -d / 2 - pad, d / 2 + pad, 4 do
			local p = cf * V3g.new(x, 0, z)
			if fn(math.floor(p.X / 8), math.floor(p.Z / 8)) then
				return true
			end
		end
	end
	return false
end
local function isFree(grid, cf, w, d, pad)
	return not footprint(cf, w, d, pad, function(i, j)
		return grid[i * 100003 + j]
	end)
end
local function occupy(grid, cf, w, d, pad)
	footprint(cf, w, d, pad, function(i, j)
		grid[i * 100003 + j] = true
		return false
	end)
end
local function occupyCircle(grid, x, z, r)
	for i = math.floor((x - r) / 8), math.floor((x + r) / 8) do
		for j = math.floor((z - r) / 8), math.floor((z + r) / 8) do
			if ((i + 0.5) * 8 - x) ^ 2 + ((j + 0.5) * 8 - z) ^ 2 <= r * r then
				grid[i * 100003 + j] = true
			end
		end
	end
end

---------------------------------------------------------------- building blocks
-- A house standing on `cf` (ground level, front facing -Z, i.e. along LookVector).
-- Sizes follow SCALE: the ground storey is 12-14 studs, an upper storey 12, the door 5x8
-- (o.bigDoor: 7x11) and windows 3x4 with the sill at 3.5 studs.
local function house(ctx, f, cf, o)
	local P, V3, CF, C = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb
	local S = SCALE
	local w, d = math.max(o.w, S.door.w + 4), math.max(o.d, 10)
	local h = math.max(o.h, S.groundStorey[1])
	o.h = h
	local rh = o.roofH or w * 0.5
	local neon = o.lit and ctx.Enum.Material.Neon or nil
	local base = S.plinth
	local win, door = S.window, o.bigDoor and S.bigDoor or S.door
	ctx.stats.houses += 1
	P("Part", V3.new(w + 1.4, 4, d + 1.4), cf * CF.new(0, -0.4, 0), o.base or C(120, 114, 108), f)
	P("Part", V3.new(w, h, d), cf * CF.new(0, base + h / 2, 0), o.wall, f)
	local top = base + h
	if o.storeys == 2 then
		local h2 = S.storey
		P("Part", V3.new(w + 1.2, h2, d + 1.2), cf * CF.new(0, top + h2 / 2, 0), o.wall2 or ctx.shade(o.wall, 1.04), f)
		for s = -1, 1, 2 do
			P("Part", V3.new(win.w, win.h, 0.4), cf * CF.new(s * w * 0.25, top + win.sill + win.h / 2, -d / 2 - 0.75), o.window, f, neon).CastShadow = false
		end
		if o.timber then
			P("Part", V3.new(w + 1.4, 0.8, 0.5), cf * CF.new(0, top, -d / 2 - 0.7), o.trim, f)
		end
		top += h2
	end
	if o.timber then
		for s = -1, 1, 2 do
			P("Part", V3.new(0.8, h, 0.5), cf * CF.new(s * (w / 2 - 0.2), base + h / 2, -d / 2 - 0.15), o.trim, f)
		end
	end
	-- roof: two slopes with eaves, and a ridge beam
	local rw, rd = w / 2 + 1.4, d + 2.4
	local t = cf * CF.new(0, top, 0)
	P("WedgePart", V3.new(rd, rh, rw), t * CF.new(-rw / 2, rh / 2, 0) * CF.Angles(0, math.pi / 2, 0), o.roof, f)
	P("WedgePart", V3.new(rd, rh, rw), t * CF.new(rw / 2, rh / 2, 0) * CF.Angles(0, -math.pi / 2, 0), ctx.shade(o.roof, 0.86), f)
	P("Part", V3.new(0.9, 0.9, rd + 0.4), t * CF.new(0, rh + 0.1, 0), ctx.shade(o.roof, 0.7), f)
	-- door (with a frame) and ground-floor windows
	P("Part", V3.new(door.w + 1, door.h + 0.6, 0.4), cf * CF.new(0, base + (door.h + 0.6) / 2, -d / 2 - 0.1), o.trim or C(70, 56, 44), f)
	P("Part", V3.new(door.w, door.h, 0.5), cf * CF.new(0, base + door.h / 2, -d / 2 - 0.2), o.door or C(80, 56, 40), f)
	if w >= door.w + 2 * win.w + 4 then
		for s = -1, 1, 2 do
			local wx = s * math.max(w * 0.3, door.w / 2 + win.w / 2 + 1.2)
			P("Part", V3.new(win.w, win.h, 0.4), cf * CF.new(wx, base + win.sill + win.h / 2, -d / 2 - 0.15), o.window, f, neon).CastShadow = false
		end
	end
	if o.chimney then
		P("Part", V3.new(2.6, rh + 4, 2.6), t * CF.new(w / 4, rh / 2 + 1.5, d / 4), C(116, 104, 98), f)
	end
	if ctx.houseLog then -- city builds keep a list, for the low-detail copy seen from the overworld
		table.insert(ctx.houseLog, { cf = cf, w = w, d = d, top = top, rh = rh, wall = o.wall, roof = o.roof })
	end
	return top + rh
end
Towns.house = house

-- A square tower with a pyramid-ish roof (two crossed gables), or battlements if no roof colour.
local function tower(ctx, f, pos, wdt, h, wall, roof, roofH)
	local P, V3, CF = ctx.part, ctx.Vector3, ctx.CFrame
	roofH = roofH or wdt * 1.3
	local cf = CF.new(pos)
	P("Part", V3.new(wdt, h + 8, wdt), cf * CF.new(0, (h - 8) / 2, 0), wall, f)
	P("Part", V3.new(wdt + 2, 2.5, wdt + 2), cf * CF.new(0, h - 1, 0), ctx.shade(wall, 0.9), f)
	if roof then
		for k = 0, 1 do
			local top = cf * CF.new(0, h, 0) * CF.Angles(0, k * math.pi / 2, 0)
			local rw = wdt + 2
			P("WedgePart", V3.new(rw * 0.72, roofH, rw / 2), top * CF.new(-rw / 4, roofH / 2, 0) * CF.Angles(0, math.pi / 2, 0), roof, f)
			P("WedgePart", V3.new(rw * 0.72, roofH, rw / 2), top * CF.new(rw / 4, roofH / 2, 0) * CF.Angles(0, -math.pi / 2, 0), ctx.shade(roof, 0.85), f)
		end
	else
		for k = 0, 3 do
			P("Part", V3.new(wdt * 0.3, 4, 2), cf * CF.Angles(0, k * math.pi / 2, 0) * CF.new(0, h + 2, wdt / 2), wall, f)
		end
	end
end
Towns.tower = tower

local function light(ctx, parent, color, range, brightness)
	local l = ctx.Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness or 1.5
	l.Shadows = false
	l.Parent = parent
end

local function fire(ctx, f, x, z)
	local y = ctx.groundY(x, z)
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		ctx.part("Part", ctx.Vector3.new(2, 1.2, 2), ctx.CFrame.new(x + math.cos(a) * 3, y + 0.3, z + math.sin(a) * 3) * ctx.CFrame.Angles(0, a, 0), ctx.rgb(110, 104, 100), f)
	end
	local flame = ctx.part("WedgePart", ctx.Vector3.new(2.5, 4, 2.5), ctx.CFrame.new(x, y + 2, z), ctx.rgb(255, 150, 50), f, ctx.Enum.Material.Neon)
	flame.CanCollide = false
	flame.CastShadow = false
	light(ctx, flame, ctx.rgb(255, 170, 90), 28, 2)
end

local function stall(ctx, f, cf, awning)
	local P, V3, CF = ctx.part, ctx.Vector3, ctx.CFrame
	P("Part", V3.new(10, 3.5, 4), cf * CF.new(0, 1.5, 0), ctx.rgb(130, 96, 66), f, ctx.Enum.Material.Wood)
	for s = -1, 1, 2 do
		P("Part", V3.new(0.8, 9, 0.8), cf * CF.new(s * 4.6, 4.5, 2.6), ctx.rgb(96, 72, 52), f)
	end
	P("WedgePart", V3.new(11, 2.5, 7), cf * CF.new(0, 9.5, -0.5) * CF.Angles(0, math.pi, 0), awning, f)
end

local function lampPost(ctx, f, x, z)
	local y = ctx.groundY(x, z)
	ctx.part("Part", ctx.Vector3.new(0.9, 10, 0.9), ctx.CFrame.new(x, y + 4, z), ctx.rgb(50, 44, 40), f)
	local l = ctx.part("Part", ctx.Vector3.new(1.6, 1.6, 1.6), ctx.CFrame.new(x, y + 9.6, z) * ctx.CFrame.Angles(0, math.rad(45), 0), ctx.rgb(255, 206, 120), f, ctx.Enum.Material.Neon)
	l.CastShadow = false
end

local function plaza(ctx, f, x, z, r, col)
	local y = ctx.groundY(x, z)
	for k = 0, 1 do
		local p = ctx.part("Part", ctx.Vector3.new(r * 1.7, 2, r * 1.7), ctx.CFrame.new(x, y - 0.4, z) * ctx.CFrame.Angles(0, k * math.pi / 4, 0), col, f, ctx.Enum.Material.Cobblestone)
		p.CastShadow = false
	end
end

---------------------------------------------------------------- walls
-- A ring wall (n sides; 4 = square) with a gatehouse at each gate angle.
local function ringWall(ctx, f, loc, radius, height, thick, col, roof, sides, gates, wood, banner)
	local P, V3, CF, E = ctx.part, ctx.Vector3, ctx.CFrame, ctx.Enum
	local mat = wood and E.Material.Wood or nil
	local rot = sides == 4 and math.pi / 4 or 0
	local function corner(k)
		local a = k / sides * math.pi * 2 + rot
		return loc.x + math.cos(a) * radius, loc.z + math.sin(a) * radius
	end
	local function gatePoint(g)
		if sides == 4 then
			local c, s = math.cos(g), math.sin(g)
			local m = math.max(math.abs(c), math.abs(s))
			return loc.x + c / m * radius * math.cos(math.pi / 4), loc.z + s / m * radius * math.cos(math.pi / 4)
		end
		return loc.x + math.cos(g) * radius, loc.z + math.sin(g) * radius
	end
	local gp = {}
	for _, g in ipairs(gates) do
		local gx, gz = gatePoint(g)
		table.insert(gp, { gx, gz })
	end
	local function nearGate(x, z)
		for _, p in ipairs(gp) do
			if (x - p[1]) ^ 2 + (z - p[2]) ^ 2 < 30 * 30 then
				return true
			end
		end
		return false
	end
	for k = 0, sides - 1 do
		local ax, az = corner(k)
		local bx, bz = corner(k + 1)
		local len = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
		local n = math.max(1, math.ceil(len / 30))
		for s = 0, n - 1 do
			local t0, t1 = s / n, (s + 1) / n
			local x0, z0 = ax + (bx - ax) * t0, az + (bz - az) * t0
			local x1, z1 = ax + (bx - ax) * t1, az + (bz - az) * t1
			local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
			if not nearGate(mx, mz) then
				local gy = math.min(ctx.groundY(x0, z0), ctx.groundY(x1, z1), ctx.groundY(mx, mz))
				local seg = len / n + thick * 0.5
				local cf = ctx.lookAt(V3.new(mx, gy, mz), V3.new(x1, gy, z1))
				if wood then
					for p = 0, math.floor(seg / 3.2) do
						P("Part", V3.new(3, height + 6 + (p % 2) * 2, 3), cf * CF.new(0, (height - 6) / 2 + (p % 2), -seg / 2 + p * 3.2), ctx.shade(col, 0.92 + (p % 3) * 0.05), f, mat)
					end
				else
					P("Part", V3.new(thick, height + 10, seg), cf * CF.new(0, (height - 10) / 2, 0), col, f)
					for c = -1, 1, 2 do
						P("Part", V3.new(thick + 0.6, 4, seg * 0.22), cf * CF.new(0, height + 2, c * seg * 0.25), ctx.shade(col, 0.92), f)
					end
				end
			end
		end
		if not wood then
			tower(ctx, f, V3.new(ax, ctx.groundY(ax, az), az), thick * 2.4, height + 16, ctx.shade(col, 0.95), roof)
		end
	end
	for _, p in ipairs(gp) do
		local gx, gz = p[1], p[2]
		local gy = ctx.groundY(gx, gz)
		local cf = ctx.lookAt(V3.new(gx, gy, gz), V3.new(loc.x, gy, loc.z))
		for s = -1, 1, 2 do
			if wood then
				P("Part", V3.new(4, height + 12, 4), cf * CF.new(s * 14, (height + 2) / 2, 0), col, f, mat)
			else
				tower(ctx, f, (cf * CF.new(s * 18, 0, 0)).Position, thick * 2, height + 20, ctx.shade(col, 0.97), roof)
			end
		end
		P("Part", V3.new(30, 7, wood and 3 or thick + 2), cf * CF.new(0, height + (wood and 2 or 6), 0), ctx.shade(col, wood and 0.8 or 1.03), f, mat)
		if banner then
			local b = P("Part", V3.new(5, 12, 0.4), cf * CF.new(0, height - 4, thick / 2 + 1.5), banner, f)
			b.CanCollide = false
		end
	end
end
Towns.ringWall = ringWall

---------------------------------------------------------------- landmarks at the heart of each town
local LANDMARK = {}

function LANDMARK.palace(ctx, f, x, z, y)
	local P, V3, CF, C, E = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb, ctx.Enum
	local stone, dark, gold = C(76, 78, 100), C(52, 54, 72), C(232, 196, 96)
	local base = CF.new(x, y, z)
	P("Part", V3.new(150, 8, 150), base * CF.new(0, 1, 0), C(180, 172, 160), f)
	P("Part", V3.new(96, 44, 96), base * CF.new(0, 25, 0), stone, f)
	for k = 0, 3 do
		local a = k * math.pi / 2
		P("Part", V3.new(14, 36, 50), base * CF.Angles(0, a, 0) * CF.new(0, 21, 52), ctx.shade(stone, 1.06), f)
		for b = -1, 1, 2 do
			P("WedgePart", V3.new(5, 30, 10), base * CF.Angles(0, a, 0) * CF.new(b * 30, 19, 53) * CF.Angles(0, math.pi, 0), dark, f)
		end
	end
	P("Part", V3.new(60, 36, 60), base * CF.new(0, 64, 0) * CF.Angles(0, math.pi / 4, 0), dark, f)
	P("Part", V3.new(38, 30, 38), base * CF.new(0, 96, 0), stone, f)
	P("Part", V3.new(26, 26, 26), base * CF.new(0, 120, 0) * CF.Angles(0, math.pi / 4, 0), dark, f)
	P("Part", V3.new(9, 110, 9), base * CF.new(0, 180, 0) * CF.Angles(0, math.pi / 4, 0), dark, f)
	local tip = P("Part", V3.new(4, 20, 4), base * CF.new(0, 244, 0) * CF.Angles(0, math.pi / 4, 0), gold, f, E.Material.Neon)
	tip.CastShadow = false
	for _, o in ipairs({ { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }) do
		tower(ctx, f, V3.new(x + o[1] * 56, y, z + o[2] * 56), 18, 90, stone, dark, 40)
	end
	return 120
end

function LANDMARK.arena(ctx, f, x, z, y)
	local P, V3, CF, C = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb
	local sand = P("Part", V3.new(2, 120, 120), CF.new(x, y + 0.3, z) * CF.Angles(0, 0, math.pi / 2), C(214, 190, 140), f)
	sand.Shape = ctx.Enum.PartType.Cylinder
	sand.Name = "ArenaFloor"
	for k = 0, 27 do
		local cf = CF.new(x, y, z) * CF.Angles(0, -k / 28 * math.pi * 2, 0)
		P("Part", V3.new(15, 22, 10), cf * CF.new(0, 9, 66), C(186, 176, 160), f)
		P("Part", V3.new(15, 12, 10), cf * CF.new(0, 16, 75), C(168, 158, 144), f)
		if k % 2 == 0 then
			P("Part", V3.new(4, 10, 4), cf * CF.new(0, 32, 79), C(160, 150, 138), f)
		end
	end
	return 90
end

function LANDMARK.market(ctx, f, x, z, y)
	local P, V3, CF, C = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb
	plaza(ctx, f, x, z, 46, C(176, 164, 146))
	local cols = { C(196, 60, 52), C(60, 110, 176), C(220, 190, 80), C(70, 150, 90) }
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		local sx, sz = x + math.cos(a) * 28, z + math.sin(a) * 28
		local gy = ctx.groundY(sx, sz)
		stall(ctx, f, ctx.lookAt(V3.new(sx, gy, sz), V3.new(x, gy, z)), cols[1 + k % 4])
	end
	P("Part", V3.new(14, 3, 14), CF.new(x, y + 1, z) * CF.Angles(0, math.pi / 4, 0), C(190, 184, 174), f)
	local w = P("Part", V3.new(12, 1, 12), CF.new(x, y + 2.4, z) * CF.Angles(0, math.pi / 4, 0), C(80, 160, 200), f, ctx.Enum.Material.Glass)
	w.Transparency = 0.2
	P("Part", V3.new(2.5, 9, 2.5), CF.new(x, y + 5, z), C(200, 194, 184), f)
	return 52
end

function LANDMARK.keep(ctx, f, x, z, y, o)
	local P, V3, CF = ctx.part, ctx.Vector3, ctx.CFrame
	local s = o.scale or 1
	P("Part", V3.new(60 * s, 50 * s, 60 * s), CF.new(x, y + 22 * s, z), o.wall, f)
	P("Part", V3.new(40 * s, 24 * s, 40 * s), CF.new(x, y + 58 * s, z), ctx.shade(o.wall, 0.94), f)
	for _, q in ipairs({ { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }) do
		tower(ctx, f, V3.new(x + q[1] * 32 * s, y, z + q[2] * 32 * s), 14 * s, 78 * s, o.wall, o.roof, 24 * s)
	end
	return 60 * s
end

function LANDMARK.cathedral(ctx, f, x, z, y, o)
	local P, V3, CF = ctx.part, ctx.Vector3, ctx.CFrame
	local cf = CF.new(x, y, z)
	P("Part", V3.new(40, 46, 110), cf * CF.new(0, 21, 0), o.wall, f)
	local rh = 34
	P("WedgePart", V3.new(110, rh, 21), cf * CF.new(-10.5, 44 + rh / 2, 0) * CF.Angles(0, math.pi / 2, 0), o.roof, f)
	P("WedgePart", V3.new(110, rh, 21), cf * CF.new(10.5, 44 + rh / 2, 0) * CF.Angles(0, -math.pi / 2, 0), ctx.shade(o.roof, 0.85), f)
	for s = -1, 1, 2 do
		tower(ctx, f, (cf * CF.new(s * 16, 0, -58)).Position, 16, 120, o.wall, o.roof, 60)
		for b = -2, 2 do
			P("WedgePart", V3.new(4, 30, 10), cf * CF.new(s * 24, 15, b * 22) * CF.Angles(0, s * math.pi / 2, 0), ctx.shade(o.wall, 0.85), f)
		end
	end
	local rose = P("Part", V3.new(12, 12, 0.6), cf * CF.new(0, 34, -55.4) * CF.Angles(0, 0, math.pi / 4), ctx.rgb(200, 40, 60), f, ctx.Enum.Material.Neon)
	rose.CastShadow = false
	-- the ten vampire houses: manors with towers on the inner ring
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2 + 0.3
		local mx, mz = x + math.cos(a) * 150, z + math.sin(a) * 150
		local gy = ctx.groundY(mx, mz)
		local mcf = ctx.lookAt(V3.new(mx, gy, mz), V3.new(x, gy, z))
		house(ctx, f, mcf, { w = 22, d = 26, h = 16, storeys = 2, roofH = 18, wall = o.wall, roof = o.roof, trim = ctx.rgb(30, 26, 30),
			window = ctx.rgb(200, 50, 60), lit = true })
		tower(ctx, f, (mcf * CF.new(13, 0, 10)).Position, 8, 56 + R(ctx) * 20, ctx.shade(o.wall, 0.9), o.roof, 26)
	end
	return 80
end

function LANDMARK.dome(ctx, f, x, z, y)
	local P, V3, CF, C, E = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb, ctx.Enum
	P("Part", V3.new(110, 6, 110), CF.new(x, y + 1, z) * CF.Angles(0, math.pi / 8, 0), C(226, 234, 226), f)
	local dome = P("Part", V3.new(80, 80, 80), CF.new(x, y + 12, z), C(70, 186, 168), f, E.Material.Glass)
	dome.Shape = E.PartType.Ball
	dome.Transparency = 0.3
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		local sx, sz = x + math.cos(a) * 62, z + math.sin(a) * 62
		local sy = ctx.groundY(sx, sz)
		local h = 70 + R(ctx) * 60
		P("Part", V3.new(7, h, 7), CF.new(sx, sy + h / 2 - 2, sz) * CF.Angles(0, a + math.pi / 4, 0), C(240, 244, 238), f)
		P("Part", V3.new(10, 4, 10), CF.new(sx, sy + h * 0.7, sz) * CF.Angles(0, a, 0), C(200, 220, 210), f)
		local tip = P("WedgePart", V3.new(5, 14, 5), CF.new(sx, sy + h + 5, sz) * CF.Angles(0, a, 0), C(150, 255, 214), f, E.Material.Neon)
		tip.CastShadow = false
	end
	return 80
end

function LANDMARK.well(ctx, f, x, z, y)
	local P, V3, CF, C = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb
	plaza(ctx, f, x, z, 24, C(150, 136, 112))
	P("Part", V3.new(7, 4, 7), CF.new(x, y + 1.5, z), C(134, 128, 120), f)
	for s = -1, 1, 2 do
		P("Part", V3.new(0.8, 8, 0.8), CF.new(x + s * 3, y + 5, z), C(96, 72, 52), f)
	end
	P("WedgePart", V3.new(8, 2.5, 4), CF.new(x, y + 10, z - 2) * CF.Angles(0, math.pi, 0), C(120, 70, 50), f)
	P("WedgePart", V3.new(8, 2.5, 4), CF.new(x, y + 10, z + 2), C(110, 64, 46), f)
	return 26
end

function LANDMARK.ribs(ctx, f, x, z, y)
	local P, V3, CF, C = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb
	local bone = C(232, 226, 208)
	for k = 0, 7 do
		local rz = z - 70 + k * 20
		for s = -1, 1, 2 do
			for seg = 0, 4 do
				local a = seg / 5 * math.pi / 2
				local r = 44 - k * 1.5
				P("Part", V3.new(4.5, 15, 4.5), CF.new(x + s * math.cos(a) * r, y + math.sin(a) * r * 1.5 + 6, rz) * CF.Angles(0, 0, s * (a - math.pi / 2) * 0.85), bone, f)
			end
		end
	end
	P("Part", V3.new(36, 26, 30), CF.new(x, y + 12, z - 96) * CF.Angles(0.2, 0, 0), bone, f)
	P("WedgePart", V3.new(30, 12, 26), CF.new(x, y + 5, z - 116) * CF.Angles(0, math.pi, 0), ctx.shade(bone, 0.9), f)
	return 90
end

function LANDMARK.ship(ctx, f, x, z, y, o)
	local P, V3, CF, C, E = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb, ctx.Enum
	local hull = o.hull or C(214, 222, 216)
	local cf = CF.new(x, y + 7, z) * CF.Angles(0, 0.4, 0)
	P("Part", V3.new(16, 8, 54), cf, hull, f)
	P("Part", V3.new(18, 2, 56), cf * CF.new(0, 4.5, 0), ctx.shade(hull, 0.9), f)
	P("WedgePart", V3.new(16, 8, 16), cf * CF.new(0, 0, -35) * CF.Angles(0, math.pi, 0), hull, f)
	P("Part", V3.new(1.6, 54, 1.6), cf * CF.new(0, 30, 0), C(90, 80, 70), f)
	P("Part", V3.new(24, 20, 0.5), cf * CF.new(0, 34, 0.6), C(234, 230, 216), f)
	for s = -1, 1, 2 do
		P("Part", V3.new(3, 4, 70), CF.new(x, y, z) * CF.Angles(0, 0.4, 0) * CF.new(s * 7, 1, 0), C(70, 56, 44), f, E.Material.Wood)
	end
	local forge = P("Part", V3.new(6, 4, 6), CF.new(x + 30, y + 2, z - 10), C(255, 120, 40), f, E.Material.Neon)
	light(ctx, forge, C(255, 140, 60), 30, 2)
	return 50
end

function LANDMARK.greathall(ctx, f, x, z, y, o)
	house(ctx, f, ctx.CFrame.new(x, y, z) * ctx.CFrame.Angles(0, R(ctx) * math.pi, 0),
		{ w = 20, d = 46, h = 10, roofH = 16, wall = o.wall, roof = o.roof, trim = o.trim, window = o.window, timber = true, chimney = true })
	fire(ctx, f, x + 26, z + 10)
	return 40
end

function LANDMARK.stormtower(ctx, f, x, z, y)
	local P, V3, CF, C, E = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb, ctx.Enum
	tower(ctx, f, V3.new(x, y, z), 30, 160, C(72, 74, 92), C(40, 42, 56), 36)
	for k = 0, 23 do
		local a = k / 24 * math.pi * 2
		local r = 220 + R(ctx) * 120
		local c = P("Part", V3.new(220, 60, 150), CF.new(x + math.cos(a) * r, y + 330 + R(ctx) * 80, z + math.sin(a) * r) * CF.Angles(0, -a, 0.1), C(50, 52, 64), f)
		c.CanCollide = false
	end
	for k = 0, 4 do
		local a = k / 5 * math.pi * 2 + 0.4
		local bx, bz = x + math.cos(a) * 130, z + math.sin(a) * 130
		for s = 0, 2 do
			local bolt = P("Part", V3.new(2.2, 70, 2.2), CF.new(bx + s * 8, y + 290 - s * 60, bz) * CF.Angles(0.25 * (s % 2 == 0 and 1 or -1), a, 0.2), C(196, 224, 255), f, E.Material.Neon)
			bolt.CanCollide = false
			bolt.CastShadow = false
		end
	end
	return 40
end

function LANDMARK.spire(ctx, f, x, z, y)
	local P, V3, CF, C, E = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb, ctx.Enum
	local h0 = 0
	for k = 0, 6 do
		local w, h = 64 - k * 8, 90 - k * 8
		local p = P("Part", V3.new(w, h, w), CF.new(x, y + h0 + h / 2 - 2, z) * CF.Angles(0, k * 0.4, 0), C(22, 20, 30), f, E.Material.Glass)
		p.Reflectance = 0.15
		h0 += h - 4
	end
	local tip = P("WedgePart", V3.new(8, 44, 8), CF.new(x, y + h0 + 20, z), C(150, 90, 255), f, E.Material.Neon)
	tip.CastShadow = false
	return 70
end

function LANDMARK.inn(ctx, f, x, z, y)
	local P, V3, CF, C, E = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb, ctx.Enum
	local cf = CF.new(x, y, z) * CF.Angles(0, math.pi / 2, 0)
	house(ctx, f, cf, { w = 34, d = 26, h = 12, storeys = 2, roofH = 15, wall = C(150, 110, 74), wall2 = C(206, 186, 150),
		roof = C(124, 64, 44), trim = C(70, 50, 38), window = C(255, 196, 110), lit = true, timber = true, chimney = true })
	local lamp = P("Part", V3.new(1.6, 1.6, 1.6), cf * CF.new(0, 10, -14.5), C(255, 210, 130), f, E.Material.Neon)
	light(ctx, lamp, C(255, 190, 120), 34, 2)
	P("Part", V3.new(1, 12, 1), cf * CF.new(22, 6, -20), C(90, 70, 52), f, E.Material.Wood)
	P("Part", V3.new(9, 3.5, 0.6), cf * CF.new(22, 11, -20), C(130, 96, 64), f, E.Material.Wood).Name = "HearthholmSign"
	fire(ctx, f, x - 34, z + 22)
	-- the Carriage that delivers Ringbearers
	local cx, cz = x + 48, z - 14
	local cy = ctx.groundY(cx, cz)
	local body = CF.new(cx, cy, cz) * CF.Angles(0, 0.4, 0)
	P("Part", V3.new(8, 7, 14), body * CF.new(0, 6.5, 0), C(40, 34, 40), f)
	P("Part", V3.new(9, 1.2, 15), body * CF.new(0, 10.4, 0), C(190, 160, 90), f)
	for _, q in ipairs({ { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }) do
		local wheel = P("Part", V3.new(1, 6, 6), body * CF.new(q[1] * 4.6, 3, q[2] * 4.6), C(90, 70, 50), f, E.Material.Wood)
		wheel.Shape = E.PartType.Cylinder
	end
	return 40
end

function LANDMARK.tents(ctx, f, x, z, y)
	fire(ctx, f, x, z)
	return 16
end

function LANDMARK.golems(ctx, f, x, z, y)
	local P, V3, CF, C = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb
	local metal, moss = C(130, 132, 128), C(80, 130, 70)
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2 + 0.5
		local gx, gz = x + math.cos(a) * (80 + R(ctx) * 120), z + math.sin(a) * (80 + R(ctx) * 120)
		local gy = ctx.groundY(gx, gz)
		local s = 1 + R(ctx) * 0.8
		local cf = CF.new(gx, gy, gz) * CF.Angles(0, a + R(ctx), (R(ctx) - 0.5) * 0.3)
		P("Part", V3.new(6 * s, 16 * s, 6 * s), cf * CF.new(-6 * s, 8 * s, 0), metal, f)
		P("Part", V3.new(6 * s, 16 * s, 6 * s), cf * CF.new(6 * s, 8 * s, 0), metal, f)
		P("Part", V3.new(22 * s, 18 * s, 12 * s), cf * CF.new(0, 25 * s, 0), metal, f)
		P("Part", V3.new(9 * s, 8 * s, 9 * s), cf * CF.new(0, 38 * s, 0), moss, f)
		P("Part", V3.new(5 * s, 20 * s, 5 * s), cf * CF.new(-14 * s, 22 * s, 0) * CF.Angles(0, 0, 0.3), metal, f)
		P("Part", V3.new(5 * s, 20 * s, 5 * s), cf * CF.new(14 * s, 20 * s, 0) * CF.Angles(0, 0, -0.5), metal, f)
		ctx.plant("jungle", gx + 20, gz + 10, 1.3, f, k)
	end
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		local rx, rz = x + math.cos(a) * 40, z + math.sin(a) * 40
		P("Part", V3.new(20, 6 + R(ctx) * 18, 6), CF.new(rx, ctx.groundY(rx, rz) + 4, rz) * CF.Angles(0, -a, (R(ctx) - 0.5) * 0.3), C(120, 120, 112), f)
	end
	return 60
end

---------------------------------------------------------------- styles
local function C3(ctx, t)
	return ctx.rgb(t[1], t[2], t[3])
end
-- size = { min width, max width, min depth, max depth, min wall height, max wall height }
local STYLES = {
	grand = { walls = { 200, 192, 178 }, wallRoof = { 64, 72, 98 }, wallH = 34, sides = 24, banner = { 40, 60, 140 },
		house = { { 232, 222, 200 }, { 220, 206, 182 }, { 240, 232, 216 } }, roof = { { 70, 86, 116 }, { 86, 96, 126 }, { 112, 64, 58 } },
		trim = { 90, 70, 56 }, storeys = 0.6, timber = 0.4, size = { 12, 20, 14, 22, 12, 14 }, street = { 172, 162, 150 }, rings = { 0.4, 0.7 },
		rows = 2, landmark = "palace", districts = { "arena", "market" } },
	mountain = { walls = { 150, 146, 140 }, wallRoof = { 70, 80, 110 }, wallH = 26, sides = 14, banner = { 200, 170, 70 },
		house = { { 160, 154, 146 }, { 148, 142, 134 } }, roof = { { 76, 86, 110 }, { 64, 72, 96 } }, trim = { 80, 70, 64 },
		storeys = 0.3, timber = 0.1, size = { 12, 16, 14, 18, 12, 14 }, street = { 150, 146, 140 }, rings = { 0.55 }, rows = 1,
		landmark = "keep", districts = { "market" } },
	gothic = { walls = { 74, 64, 72 }, wallRoof = { 120, 26, 40 }, wallH = 32, sides = 20, banner = { 150, 20, 36 },
		house = { { 82, 70, 80 }, { 94, 80, 88 }, { 70, 62, 70 } }, roof = { { 128, 28, 42 }, { 104, 22, 34 } }, trim = { 34, 28, 32 },
		storeys = 0.75, timber = 0.0, size = { 10, 15, 14, 20, 13, 18 }, roofMul = 0.9, street = { 96, 88, 92 }, rings = { 0.42, 0.72 },
		rows = 2, landmark = "cathedral", districts = { "market" }, window = { 200, 50, 60 } },
	fortress = { walls = { 220, 210, 186 }, wallRoof = { 170, 140, 70 }, wallH = 44, sides = 4, banner = { 220, 190, 80 },
		house = { { 214, 204, 180 }, { 200, 190, 168 } }, roof = { { 150, 120, 70 }, { 120, 100, 70 } }, trim = { 110, 90, 60 },
		storeys = 0.4, timber = 0.0, size = { 12, 16, 14, 20, 12, 14 }, street = { 196, 188, 170 }, rings = { 0.5 }, rows = 1,
		landmark = "keep", landmarkScale = 1.5, districts = { "market" } },
	elven = { house = { { 238, 240, 232 }, { 226, 234, 226 } }, roof = { { 70, 150, 112 }, { 60, 130, 120 } }, trim = { 150, 190, 170 },
		storeys = 0.5, timber = 0.0, size = { 10, 14, 12, 16, 12, 14 }, roofMul = 1.1, street = { 214, 226, 216 }, rings = { 0.5 },
		rows = 1, landmark = "dome", window = { 150, 230, 210 }, lit = true },
	hearth = { house = { { 176, 140, 100 }, { 190, 156, 112 } }, roof = { { 110, 70, 52 }, { 196, 160, 84 } }, trim = { 76, 56, 42 },
		storeys = 0.1, timber = 0.6, size = { 10, 14, 12, 15, 12, 14 }, street = { 150, 120, 86 }, streetMat = "Ground", rings = {}, rows = 1,
		landmark = "inn", fence = true, lit = true },
	village = { house = { { 186, 150, 106 }, { 200, 170, 124 }, { 170, 136, 98 } }, roof = { { 196, 160, 84 }, { 150, 90, 56 } },
		trim = { 86, 64, 46 }, storeys = 0.15, timber = 0.5, size = { 10, 15, 12, 16, 12, 14 }, street = { 150, 120, 86 },
		streetMat = "Ground", rings = { 0.55 }, rows = 1, landmark = "well", fields = true },
	bones = { house = { { 134, 124, 112 }, { 118, 112, 104 } }, roof = { { 66, 78, 92 }, { 84, 90, 100 } }, trim = { 220, 214, 196 },
		storeys = 0.3, timber = 0.5, size = { 10, 14, 12, 16, 12, 14 }, street = { 140, 134, 124 }, rings = { 0.55 }, rows = 1,
		landmark = "ribs" },
	basalt = { house = { { 50, 46, 48 }, { 60, 54, 56 } }, roof = { { 90, 44, 38 }, { 70, 40, 36 } }, trim = { 30, 28, 30 },
		storeys = 0.2, timber = 0.0, size = { 11, 15, 12, 16, 12, 14 }, street = { 70, 66, 66 }, rings = { 0.55 }, rows = 1,
		landmark = "ship", window = { 255, 140, 60 }, lit = true },
	nordic = { walls = { 104, 80, 58 }, wood = true, wallH = 14, sides = 18, house = { { 110, 82, 58 }, { 98, 74, 54 } },
		roof = { { 78, 62, 48 }, { 90, 74, 56 } }, trim = { 60, 46, 36 }, storeys = 0.0, timber = 0.3, size = { 12, 15, 24, 32, 12, 14 },
		roofMul = 1.3, street = { 130, 110, 86 }, streetMat = "Ground", rings = { 0.6 }, rows = 1, landmark = "greathall" },
	camp = { tents = true, landmark = "tents" },
	storm = { walls = { 72, 74, 92 }, wallRoof = { 40, 42, 56 }, wallH = 26, sides = 12, banner = { 90, 120, 200 },
		house = { { 90, 92, 108 }, { 80, 82, 98 } }, roof = { { 50, 52, 66 } }, trim = { 40, 40, 50 }, storeys = 0.3, timber = 0,
		size = { 10, 13, 12, 15, 12, 14 }, street = { 90, 92, 104 }, rings = { 0.55 }, rows = 1, landmark = "stormtower" },
	golem = { landmark = "golems", noStreets = true },
	obsidian = { walls = { 30, 28, 38 }, wallRoof = { 80, 50, 120 }, wallH = 32, sides = 16, banner = { 120, 60, 200 },
		house = { { 48, 44, 56 }, { 58, 52, 66 } }, roof = { { 74, 52, 100 }, { 60, 44, 84 } }, trim = { 20, 18, 26 },
		storeys = 0.5, timber = 0, size = { 10, 14, 12, 18, 12, 14 }, street = { 52, 50, 60 }, rings = { 0.45, 0.75 }, rows = 1,
		landmark = "spire", window = { 170, 110, 255 }, lit = true },
	fort = { walls = { 160, 152, 140 }, wallRoof = { 90, 70, 60 }, wallH = 22, sides = 4, banner = { 40, 60, 140 },
		house = { { 150, 140, 126 } }, roof = { { 96, 70, 56 } }, trim = { 70, 56, 46 }, storeys = 0, timber = 0.3,
		size = { 12, 15, 26, 30, 12, 14 }, street = { 140, 120, 96 }, streetMat = "Ground", rings = {}, rows = 1, landmark = "keep", landmarkScale = 0.6 },
}
Towns.STYLES = STYLES

---------------------------------------------------------------- the town builder
function Towns.build(ctx, f, loc, y)
	V3g = ctx.Vector3
	local st = STYLES[loc.style] or STYLES.village
	local V3, CF, E = ctx.Vector3, ctx.CFrame, ctx.Enum
	local grid = {}
	local Rr = loc.size
	local gates = loc.gates or {}
	if #gates == 0 then
		local g0 = R(ctx) * math.pi * 2
		gates = { g0, g0 + math.pi * (0.8 + R(ctx) * 0.4) }
	end
	local o = {
		wall = st.walls and C3(ctx, st.walls), roof = st.wallRoof and C3(ctx, st.wallRoof),
		trim = st.trim and C3(ctx, st.trim) or ctx.rgb(60, 50, 40), window = ctx.rgb(60, 70, 88),
		scale = st.landmarkScale or 1,
	}
	if st.house then
		o.wall = o.wall or C3(ctx, st.house[1])
		o.roof = o.roof or C3(ctx, st.roof[1])
	end
	if loc.name == "AshenFell" then
		o.hull = ctx.rgb(214, 222, 216) -- ghostwood
	elseif loc.name == "Onsrun" then
		o.hull = ctx.rgb(236, 228, 206) -- white oak
	end

	local K = LANDMARK[st.landmark](ctx, f, loc.x, loc.z, y, o) or 30
	occupyCircle(grid, loc.x, loc.z, K)
	if st.landmark == "cathedral" then
		for k = 0, 9 do
			local a = k / 10 * math.pi * 2 + 0.3
			occupyCircle(grid, loc.x + math.cos(a) * 150, loc.z + math.sin(a) * 150, 26)
		end
	end

	if st.tents then
		local hides = { ctx.rgb(150, 120, 90), ctx.rgb(120, 96, 76), ctx.rgb(176, 150, 120) }
		for k = 1, 30 do
			local a, r = R(ctx) * math.pi * 2, 24 + R(ctx) * (Rr - 30)
			local x, z = loc.x + math.cos(a) * r, loc.z + math.sin(a) * r
			local gy = ctx.groundY(x, z)
			local cf = ctx.lookAt(V3.new(x, gy, z), V3.new(loc.x, gy, loc.z))
			if isFree(grid, cf, 12, 14, 3) then
				occupy(grid, cf, 12, 14, 3)
				local col = hides[1 + k % 3]
				ctx.part("WedgePart", V3.new(14, 10, 6), cf * CF.new(-3, 5, 0) * CF.Angles(0, math.pi / 2, 0), col, f)
				ctx.part("WedgePart", V3.new(14, 10, 6), cf * CF.new(3, 5, 0) * CF.Angles(0, -math.pi / 2, 0), ctx.shade(col, 0.85), f)
				if k % 6 == 0 then
					fire(ctx, f, x + 14, z)
				end
			end
		end
		return
	end
	if st.noStreets then
		return
	end

	-- districts (arena, market) on the first ring, as far from the gates as possible
	local districts = {}
	for _, name in ipairs(st.districts or {}) do
		local best, bestD = 0, -1
		for t = 0, 15 do
			local a = t / 16 * math.pi * 2
			local d = math.huge
			for _, g in ipairs(gates) do
				d = math.min(d, math.abs(((a - g + math.pi) % (math.pi * 2)) - math.pi))
			end
			for _, other in ipairs(districts) do
				d = math.min(d, math.abs(((a - other + math.pi) % (math.pi * 2)) - math.pi))
			end
			if d > bestD then
				best, bestD = a, d
			end
		end
		local rr = Rr * ((st.rings and st.rings[1]) or 0.5) + (name == "arena" and Rr * 0.14 or 0)
		local x, z = loc.x + math.cos(best) * rr, loc.z + math.sin(best) * rr
		occupyCircle(grid, x, z, LANDMARK[name](ctx, f, x, z, ctx.groundY(x, z), o))
		table.insert(districts, best)
	end

	-- streets: main streets from the centre out through each gate, then ring streets
	local streets = {}
	local wallR = st.walls and Rr * 0.97 or Rr
	for _, g in ipairs(gates) do
		local c, s = math.cos(g), math.sin(g)
		table.insert(streets, { width = 16, pts = { { loc.x + c * K * 0.8, loc.z + s * K * 0.8 }, { loc.x + c * (Rr + 20), loc.z + s * (Rr + 20) } } })
	end
	for _, rf in ipairs(st.rings or {}) do
		local pts = {}
		local nseg = math.max(10, math.floor(Rr * rf * 2 * math.pi / 60))
		for k = 0, nseg do
			local a = k / nseg * math.pi * 2
			table.insert(pts, { loc.x + math.cos(a) * Rr * rf, loc.z + math.sin(a) * Rr * rf })
		end
		table.insert(streets, { width = 12, pts = pts })
	end
	local smat = E.Material[st.streetMat or "Cobblestone"]
	local scol = C3(ctx, st.street)
	for _, s in ipairs(streets) do
		ctx.ribbon(s.pts, s.width, 16, scol, f, 0.3, smat, "Street")
		for k = 1, #s.pts - 1 do
			local a, b = s.pts[k], s.pts[k + 1]
			local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
			for t = 0, len, 6 do
				occupyCircle(grid, a[1] + (b[1] - a[1]) * t / len, a[2] + (b[2] - a[2]) * t / len, s.width / 2)
			end
		end
	end

	if st.walls then
		ringWall(ctx, f, loc, wallR, st.wallH, 8, C3(ctx, st.walls), st.wallRoof and C3(ctx, st.wallRoof), st.sides, gates, st.wood,
			st.banner and C3(ctx, st.banner))
		for k = 0, 89 do
			local a = k / 90 * math.pi * 2
			occupyCircle(grid, loc.x + math.cos(a) * wallR, loc.z + math.sin(a) * wallR, 16)
		end
	end

	-- lots along every street, both sides, facing the street
	local sz = st.size
	local roofMul = st.roofMul or 0.5
	local limit = st.walls and wallR - 14 or Rr
	for si, s in ipairs(streets) do
		for k = 1, #s.pts - 1 do
			local a, b = s.pts[k], s.pts[k + 1]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local len = math.sqrt(dx * dx + dz * dz)
			local ux, uz = dx / len, dz / len
			local t = 4
			while t < len - 4 do
				local w = sz[1] + R(ctx) * (sz[2] - sz[1])
				local d = sz[3] + R(ctx) * (sz[4] - sz[3])
				for side = -1, 1, 2 do
					for row = 0, (st.rows or 1) - 1 do
						local off = s.width / 2 + 9 + d / 2 + row * (d + 8)
						local x = a[1] + ux * (t + w / 2) - uz * off * side
						local z = a[2] + uz * (t + w / 2) + ux * off * side
						if math.sqrt((x - loc.x) ^ 2 + (z - loc.z) ^ 2) + d / 2 < limit then
							local gy = ctx.groundY(x, z)
							local cf = ctx.lookAt(V3.new(x, gy, z), V3.new(x + uz * side * 10, gy, z - ux * side * 10))
							if isFree(grid, cf, w, d, 1) then
								local p1, p2 = cf * V3.new(w / 2, 0, d / 2), cf * V3.new(-w / 2, 0, -d / 2)
								local y1, y2 = ctx.groundY(p1.X, p1.Z), ctx.groundY(p2.X, p2.Z)
								if math.abs(y1 - y2) < 7 then
									occupy(grid, cf, w, d, 1)
									local lit = st.lit or R(ctx) < 0.25
									local win = st.window and C3(ctx, st.window) or (lit and ctx.rgb(255, 200, 120) or ctx.rgb(60, 70, 88))
									house(ctx, f, cf * CF.new(0, math.min(y1, y2) - gy, 0), {
										w = w, d = d, h = sz[5] + R(ctx) * (sz[6] - sz[5]), roofH = w * roofMul,
										storeys = (R(ctx) < (st.storeys or 0)) and 2 or 1,
										wall = C3(ctx, pick(ctx, st.house)), roof = C3(ctx, pick(ctx, st.roof)), trim = C3(ctx, st.trim),
										window = win, lit = lit, timber = R(ctx) < (st.timber or 0), chimney = R(ctx) < 0.35,
									})
								end
							end
						end
					end
				end
				t += w + 4 + R(ctx) * 6
			end
		end
		if si <= #gates then -- lamp posts along the main streets
			local a, b = s.pts[1], s.pts[#s.pts]
			local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
			local nx, nz = -(b[2] - a[2]) / len, (b[1] - a[1]) / len
			for t = 30, len - 20, 70 do
				local x, z = a[1] + (b[1] - a[1]) * t / len, a[2] + (b[2] - a[2]) * t / len
				lampPost(ctx, f, x + nx * (s.width / 2 + 1.5), z + nz * (s.width / 2 + 1.5))
			end
		end
	end

	if st.fields then
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2 + 0.2
			local x, z = loc.x + math.cos(a) * (Rr + 60), loc.z + math.sin(a) * (Rr + 60)
			local p = ctx.part("Part", V3.new(70, 2, 44), CF.new(x, ctx.groundY(x, z) + 0.1, z) * CF.Angles(0, a, 0),
				k % 3 == 0 and ctx.rgb(222, 196, 96) or (k % 3 == 1 and ctx.rgb(150, 172, 70) or ctx.rgb(176, 140, 90)), f)
			p.CastShadow = false
		end
	end
	if st.fence then
		for k = 0, 35 do
			if k % 9 ~= 0 then
				local a = k / 36 * math.pi * 2
				local x, z = loc.x + math.cos(a) * Rr, loc.z + math.sin(a) * Rr
				ctx.part("Part", V3.new(1, 4, 2 * math.pi * Rr / 36), CF.new(x, ctx.groundY(x, z) + 2, z) * CF.Angles(0, -a, 0), ctx.rgb(120, 92, 66), f, E.Material.Wood)
			end
		end
	end
end


---------------------------------------------------------------- shells of the instanced cities
-- A major city's full streets and houses live in its own instance (MapCities). Out here it
-- keeps its walls, gatehouses, landmark and a field of rooftops, so it still reads as a city
-- from the road, at a fraction of the parts. An invisible ring inside the walls keeps
-- players out; the gates take them into the city instead. Returns the gates, each with a
-- CFrame on the ground at the gate whose -Z points into the city.
function Towns.shell(ctx, f, loc, y, spec)
	V3g = ctx.Vector3
	local st = STYLES[loc.style] or STYLES.village
	local V3, CF = ctx.Vector3, ctx.CFrame
	local Rr = loc.size
	local gates = loc.gates or {}
	if #gates == 0 then
		gates = spec.gates
	end
	local wallCol, roofCol = C3(ctx, spec.wall), C3(ctx, spec.wallRoof)
	local o = { wall = wallCol, roof = roofCol, trim = ctx.rgb(60, 50, 40), window = ctx.rgb(60, 70, 88), scale = st.landmarkScale or 1 }
	local K = LANDMARK[st.landmark](ctx, f, loc.x, loc.z, y, o) or 30
	if st.landmark == "cathedral" then
		K = 170
	end
	local wallR = Rr * 0.97
	ringWall(ctx, f, loc, wallR, spec.wallH, 8, wallCol, roofCol, spec.sides, gates, false, C3(ctx, spec.banner))
	local out = {}
	for _, g in ipairs(gates) do
		local gx, gz
		if spec.sides == 4 then
			local c, sn = math.cos(g), math.sin(g)
			local m = math.max(math.abs(c), math.abs(sn))
			gx, gz = loc.x + c / m * wallR * math.cos(math.pi / 4), loc.z + sn / m * wallR * math.cos(math.pi / 4)
		else
			gx, gz = loc.x + math.cos(g) * wallR, loc.z + math.sin(g) * wallR
		end
		local gy = ctx.groundY(gx, gz)
		local cf = ctx.lookAt(V3.new(gx, gy, gz), V3.new(loc.x, gy, loc.z))
		for side = -1, 1, 2 do
			ctx.part("Part", V3.new(30, spec.wallH + 12, 8), cf * CF.new(side * 38, (spec.wallH + 12) / 2 - 4, 0), wallCol, f)
		end
		-- the gate passage: a dark doorway, so the city beyond reads as unseen
		ctx.part("Part", V3.new(26, 24, 2), cf * CF.new(0, 12, -6), ctx.rgb(26, 22, 20), f)
		table.insert(out, { angle = g, x = gx, z = gz, y = gy, cf = cf })
	end
	-- rooftops: cheap houses (a block and two roof slopes) in rings between the landmark and the wall
	local pal = st.house or { spec.stone }
	local roofs = st.roof or { spec.roof }
	local function nearGate(a, r)
		for _, g in ipairs(gates) do
			local d = math.abs(((a - g + math.pi) % (math.pi * 2)) - math.pi)
			if d * r < 22 then
				return true
			end
		end
		return false
	end
	for r = K + 24, wallR - 26, 30 do
		local n = math.floor(2 * math.pi * r / 26)
		for k = 0, n - 1 do
			local a = (k + R(ctx) * 0.4) / n * math.pi * 2
			if not nearGate(a, r) and R(ctx) < 0.85 then
				local x, z = loc.x + math.cos(a) * r, loc.z + math.sin(a) * r
				local gy = ctx.groundY(x, z)
				local w, d, h = 12 + R(ctx) * 8, 14 + R(ctx) * 8, 9 + R(ctx) * 8
				local cf = ctx.lookAt(V3.new(x, gy, z), V3.new(loc.x, gy, loc.z))
				ctx.part("Part", V3.new(w, h + 4, d), cf * CF.new(0, h / 2 - 2, 0), C3(ctx, pick(ctx, pal)), f)
				local rc = C3(ctx, pick(ctx, roofs))
				local rh = w * 0.45
				ctx.part("WedgePart", V3.new(d + 1, rh, w / 2 + 0.8), cf * CF.new(-w / 4 - 0.4, h + rh / 2, 0) * CF.Angles(0, math.pi / 2, 0), rc, f)
				ctx.part("WedgePart", V3.new(d + 1, rh, w / 2 + 0.8), cf * CF.new(w / 4 + 0.4, h + rh / 2, 0) * CF.Angles(0, -math.pi / 2, 0), ctx.shade(rc, 0.86), f)
			end
		end
	end
	-- keep players out of the empty inside: an invisible ring just inside the walls
	for k = 0, 47 do
		local a = k / 48 * math.pi * 2
		local rr = wallR - 14
		local b = ctx.part("Part", V3.new(2 * math.pi * rr / 48 + 4, 220, 4),
			CF.new(loc.x + math.cos(a) * rr, y + 90, loc.z + math.sin(a) * rr) * CF.Angles(0, -a - math.pi / 2, 0), ctx.rgb(255, 255, 255), f)
		b.Name = "CityShellBarrier"
		b.Transparency = 1
		b.CastShadow = false
		b.CanQuery = false
	end
	return out
end

---------------------------------------------------------------- landmarks out in the world
function Towns.landmark(ctx, f, lm)
	V3g = ctx.Vector3
	local P, V3, CF, C, E = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb, ctx.Enum
	local x, z = lm.x, lm.z
	local y = ctx.groundY(x, z)
	if lm.kind == "waterfall" then
		-- the lip is the highest ground just north of the marker; the water falls to the bay
		local topY, topZ = y, z
		for d = 0, 300, 10 do
			local gy = ctx.groundY(x, z - d)
			if gy > topY then
				topY, topZ = gy, z - d
			end
		end
		local h = topY + 2
		local falls = P("Part", V3.new(70, h, 6), CF.new(x, h / 2, topZ + 8), C(200, 232, 245), f, E.Material.Glass)
		falls.Transparency = 0.15
		falls.CanCollide = false
		for k = 0, 3 do
			local s = P("Part", V3.new(60 - k * 10, h * (0.9 - k * 0.15), 2), CF.new(x + (k - 1.5) * 12, h * (0.9 - k * 0.15) / 2, topZ + 12 + k), C(240, 250, 255), f, E.Material.Neon)
			s.Transparency = 0.55
			s.CanCollide = false
			s.CastShadow = false
		end
		for k = 0, 7 do
			local m = P("Part", V3.new(30 + R(ctx) * 30, 14 + R(ctx) * 12, 30 + R(ctx) * 20), CF.new(x + (R(ctx) - 0.5) * 90, 6, topZ + 30 + R(ctx) * 40) * CF.Angles(0, R(ctx) * 3, 0), C(245, 248, 252), f)
			m.Transparency = 0.45
			m.CanCollide = false
			m.CastShadow = false
		end
	elseif lm.kind == "pyramid" then
		local stone = C(92, 88, 84)
		for k = 0, 7 do
			local s = 200 - k * 25
			P("Part", V3.new(s, 18, s), CF.new(x, y + 6 + k * 16, z), ctx.shade(stone, 0.9 + (k % 2) * 0.08), f)
		end
		local cap = P("WedgePart", V3.new(20, 26, 20), CF.new(x, y + 145, z), C(236, 200, 110), f, E.Material.Neon)
		cap.CastShadow = false
		P("Part", V3.new(24, 30, 14), CF.new(x, y + 14, z - 104), C(30, 28, 30), f)
	elseif lm.kind == "passgate" then
		local cf = CF.new(x, y, z) * CF.Angles(0, -0.5, 0)
		for s = -1, 1, 2 do
			tower(ctx, f, (cf * CF.new(s * 34, 0, 0)).Position, 22, 70, C(132, 104, 88), C(80, 56, 48), 26)
		end
		P("Part", V3.new(60, 14, 18), cf * CF.new(0, 56, 0), C(140, 110, 94), f)
		for b = -2, 2 do
			P("Part", V3.new(2, 40, 2), cf * CF.new(b * 8, 28, 0), C(60, 50, 44), f)
		end
	elseif lm.kind == "ruin" then
		local stone = C(150, 150, 146)
		P("Part", V3.new(26, 50, 26), CF.new(x, y + 20, z) * CF.Angles(0, 0.3, 0.05), stone, f)
		for k = 0, 9 do
			local a = k / 10 * math.pi * 2
			local rx, rz = x + math.cos(a) * 60, z + math.sin(a) * 60
			P("Part", V3.new(30, 8 + R(ctx) * 24, 7), CF.new(rx, ctx.groundY(rx, rz) + 6, rz) * CF.Angles(0, -a, (R(ctx) - 0.5) * 0.2), ctx.shade(stone, 0.9 + R(ctx) * 0.1), f)
		end
		local beacon = P("Part", V3.new(5, 5, 5), CF.new(x, y + 48, z), C(255, 200, 120), f, E.Material.Neon)
		light(ctx, beacon, C(255, 200, 120), 60, 2)
	end
	-- "marker" landmarks (The Neck, River's Fortune) are named locations only
end

-- The Wall of Light, sealing the Valley of Amaria's only northern exit.
function Towns.wallOfLight(ctx, f, wall)
	V3g = ctx.Vector3
	local P, V3, CF, C, E = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb, ctx.Enum
	local ax, az, bx, bz = wall.from[1], wall.from[2], wall.to[1], wall.to[2]
	local len = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
	local n = math.ceil(len / 70)
	local stone = C(166, 156, 140)
	for k = 0, n - 1 do
		local t0, t1 = k / n, (k + 1) / n
		local x, z = ax + (bx - ax) * (t0 + t1) / 2, az + (bz - az) * (t0 + t1) / 2
		local gy = math.min(ctx.groundY(x, z), ctx.groundY(ax + (bx - ax) * t0, az + (bz - az) * t0), ctx.groundY(ax + (bx - ax) * t1, az + (bz - az) * t1))
		local top = ctx.groundY(x, z) + wall.height
		local h = top - gy + 40
		P("Part", V3.new(34, h, len / n + 2), ctx.lookAt(V3.new(x, gy - 40 + h / 2, z), V3.new(bx, gy - 40 + h / 2, bz)), ctx.shade(stone, 0.94 + (k % 3) * 0.04), f)
		local topCf = ctx.lookAt(V3.new(x, top, z), V3.new(bx, top, bz))
		for c = -1, 1, 2 do
			P("Part", V3.new(36, 6, len / n * 0.25), topCf * CF.new(0, 3, c * len / n * 0.25), ctx.shade(stone, 0.9), f)
		end
		local beam = P("Part", V3.new(22, 3, len / n + 2), topCf * CF.new(0, 1, 0), C(255, 244, 190), f, E.Material.Neon)
		beam.CastShadow = false
		local veil = P("Part", V3.new(2, 160, len / n + 2), topCf * CF.new(0, 82, 0), C(255, 240, 170), f, E.Material.Neon)
		veil.Transparency = 0.9
		veil.CanCollide = false
		veil.CastShadow = false
		if k % 4 == 0 then
			tower(ctx, f, V3.new(x, gy, z), 44, h - 34, stone, C(206, 176, 96), 36)
		end
	end
	local mx, mz = (ax + bx) / 2, (az + bz) / 2
	local gy = ctx.groundY(mx, mz)
	local cf = ctx.lookAt(V3.new(mx, gy, mz), V3.new(bx, gy, bz)) * CF.Angles(0, math.pi / 2, 0)
	local gate = P("Part", V3.new(50, 70, 2), cf * CF.new(0, 35, -18), C(255, 236, 170), f, E.Material.Neon)
	gate.Transparency = 0.2
end

-- Lantern buoys along the ferry route from Siren's End.
function Towns.ferryLights(ctx, f, pts)
	local P, V3, CF, C, E = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb, ctx.Enum
	for k = 1, #pts - 1 do
		local a, b = pts[k], pts[k + 1]
		local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		for t = 0, len, 420 do
			local x, z = a[1] + (b[1] - a[1]) * t / len, a[2] + (b[2] - a[2]) * t / len
			P("Part", V3.new(5, 3, 5), CF.new(x, 0.5, z) * CF.Angles(0, math.rad(45), 0), C(120, 40, 36), f)
			P("Part", V3.new(0.8, 9, 0.8), CF.new(x, 5, z), C(60, 50, 44), f)
			local l = P("Part", V3.new(1.6, 1.6, 1.6), CF.new(x, 10, z), C(255, 210, 130), f, E.Material.Neon)
			l.CastShadow = false
		end
	end
end

return Towns
