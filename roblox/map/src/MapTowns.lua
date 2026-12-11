--!nocheck
-- Elysium: low-poly town recipes, one per place style in MapData.locations.
-- Each recipe is recipe(ctx, folder, loc, groundY) and builds from plain parts and wedges,
-- so the whole map stays cheap to render. ctx comes from MapBuilder (part, groundY, hash, ...).

local Towns = {}

local function R(ctx, k)
	ctx.n = (ctx.n or 0) + 1
	return ctx.hash(ctx.seed, ctx.n, k or 0)
end

-- A house: walls, a gable roof along its depth, and an optional chimney.
local function house(ctx, f, cf, w, d, h, wall, roof, roofH, chimney)
	local P, V3, CF = ctx.part, ctx.Vector3, ctx.CFrame
	roofH = roofH or w * 0.45
	P("Part", V3.new(w, h + 4, d), cf * CF.new(0, (h - 4) / 2, 0), wall, f)
	local top = cf * CF.new(0, h, 0)
	P("WedgePart", V3.new(d + 1.5, roofH, w / 2 + 0.75), top * CF.new(-w / 4 - 0.375, roofH / 2, 0) * CF.Angles(0, math.pi / 2, 0), roof, f)
	P("WedgePart", V3.new(d + 1.5, roofH, w / 2 + 0.75), top * CF.new(w / 4 + 0.375, roofH / 2, 0) * CF.Angles(0, -math.pi / 2, 0), ctx.shade(roof, 0.88), f)
	if chimney then
		P("Part", V3.new(2.5, roofH + 3, 2.5), top * CF.new(w / 4, roofH / 2 + 1, d / 4), ctx.rgb(110, 100, 96), f)
	end
	-- a door, so houses read at a glance
	P("Part", V3.new(math.min(4, w * 0.3), math.min(7, h * 0.7), 0.6), cf * CF.new(0, math.min(7, h * 0.7) / 2, -d / 2 - 0.2), ctx.rgb(70, 50, 40), f)
end
Towns.house = house

-- A tower with a steep pyramid-ish roof (two crossed gables).
local function tower(ctx, f, pos, wdt, h, wall, roof, roofH)
	local P, V3, CF = ctx.part, ctx.Vector3, ctx.CFrame
	roofH = roofH or wdt * 1.4
	local cf = CF.new(pos)
	P("Part", V3.new(wdt, h + 6, wdt), cf * CF.new(0, (h - 6) / 2, 0), wall, f)
	for k = 0, 1 do
		local top = cf * CF.new(0, h, 0) * CF.Angles(0, k * math.pi / 2 + math.pi / 4, 0)
		local rw = wdt * 1.15
		P("WedgePart", V3.new(rw * 0.7, roofH, rw / 2), top * CF.new(-rw / 4, roofH / 2, 0) * CF.Angles(0, math.pi / 2, 0), roof, f)
		P("WedgePart", V3.new(rw * 0.7, roofH, rw / 2), top * CF.new(rw / 4, roofH / 2, 0) * CF.Angles(0, -math.pi / 2, 0), ctx.shade(roof, 0.85), f)
	end
end
Towns.tower = tower

-- A ring of wall segments with gaps for gates (gaps = list of angles in radians).
local function wallRing(ctx, f, loc, radius, height, thick, segs, col, gaps)
	local P, V3, CF = ctx.part, ctx.Vector3, ctx.CFrame
	for k = 0, segs - 1 do
		local a = (k + 0.5) / segs * math.pi * 2
		local gate = false
		for _, g in ipairs(gaps or {}) do
			local d = math.abs(((a - g + math.pi) % (math.pi * 2)) - math.pi)
			if d < math.pi / segs then
				gate = true
			end
		end
		if not gate then
			local x, z = loc.x + math.cos(a) * radius, loc.z + math.sin(a) * radius
			local y = ctx.groundY(x, z)
			local len = 2 * math.pi * radius / segs + thick * 0.6
			P("Part", V3.new(thick, height + 10, len), CF.new(x, y + (height - 10) / 2, z) * CF.Angles(0, -a, 0), col, f)
			-- crenels
			for c = -1, 1, 2 do
				P("Part", V3.new(thick + 1, 4, len * 0.22), CF.new(x, y + height + 2, z) * CF.Angles(0, -a, 0) * CF.new(0, 0, c * len * 0.25), ctx.shade(col, 0.92), f)
			end
			if k % math.max(1, math.floor(segs / 8)) == 0 then
				tower(ctx, f, ctx.Vector3.new(x, y, z), thick * 2.2, height + 14, ctx.shade(col, 0.95), ctx.rgb(70, 70, 86), thick * 2.4)
			end
		end
	end
end
Towns.wallRing = wallRing

-- Scatter n houses in a ring between rIn and rOut, each facing the centre, without overlaps.
local function scatter(ctx, f, loc, n, rIn, rOut, make)
	local placed = {}
	local tries = 0
	local count = 0
	while count < n and tries < n * 12 do
		tries += 1
		local a = R(ctx, 1) * math.pi * 2
		local r = rIn + (rOut - rIn) * math.sqrt(R(ctx, 2))
		local x, z = loc.x + math.cos(a) * r, loc.z + math.sin(a) * r
		local ok = true
		for _, p in ipairs(placed) do
			if (p[1] - x) ^ 2 + (p[2] - z) ^ 2 < 22 * 22 then
				ok = false
				break
			end
		end
		if ok then
			table.insert(placed, { x, z })
			count += 1
			local y = ctx.groundY(x, z)
			local face = ctx.lookAt(ctx.Vector3.new(x, y, z), ctx.Vector3.new(loc.x, y, loc.z))
			make(face * ctx.CFrame.Angles(0, math.pi, 0), count, x, z, y)
		end
	end
end
Towns.scatter = scatter

local function plaza(ctx, f, loc, y, r, col)
	local p = ctx.part("Part", ctx.Vector3.new(r * 2, 3, r * 2), ctx.CFrame.new(loc.x, y - 0.8, loc.z) * ctx.CFrame.Angles(0, math.pi / 4, 0), col, f, ctx.Enum.Material.Cobblestone)
	p.CastShadow = false
end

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
	light(ctx, flame, ctx.rgb(255, 170, 90), 26, 2)
end

---------------------------------------------------------------- recipes

-- Auramvale: walled capital, dark palace with a spire, and the Arena.
function Towns.grand(ctx, f, loc, y)
	local P, V3, CF, C = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb
	plaza(ctx, f, loc, y, 60, C(170, 160, 146))
	local stone, dark = C(72, 74, 96), C(52, 54, 72)
	local base = CF.new(loc.x, y, loc.z)
	P("Part", V3.new(64, 34, 64), base * CF.new(0, 13, 0), stone, f)
	P("Part", V3.new(40, 30, 40), base * CF.new(0, 42, 0) * CF.Angles(0, math.pi / 4, 0), dark, f)
	P("Part", V3.new(26, 24, 26), base * CF.new(0, 66, 0), stone, f)
	P("Part", V3.new(8, 70, 8), base * CF.new(0, 110, 0) * CF.Angles(0, math.pi / 4, 0), dark, f)
	local tip = P("Part", V3.new(3, 14, 3), base * CF.new(0, 150, 0) * CF.Angles(0, math.pi / 4, 0), C(240, 200, 90), f, ctx.Enum.Material.Neon)
	tip.CastShadow = false
	for _, o in ipairs({ { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }) do
		tower(ctx, f, V3.new(loc.x + o[1] * 36, y, loc.z + o[2] * 36), 12, 52, stone, dark, 22)
	end
	wallRing(ctx, f, loc, loc.size * 0.95, 30, 8, 28, C(168, 160, 148), { 0, math.pi / 2, math.pi, -math.pi / 2 })
	-- The Auramvale Arena
	local ax, az = loc.x + loc.size * 0.5, loc.z - loc.size * 0.32
	local ay = ctx.groundY(ax, az)
	local sand = P("Part", V3.new(2, 76, 76), CF.new(ax, ay + 0.2, az) * CF.Angles(0, 0, math.pi / 2), C(214, 190, 140), f)
	sand.Shape = ctx.Enum.PartType.Cylinder
	sand.Name = "ArenaFloor"
	for k = 0, 19 do
		local a = k / 20 * math.pi * 2
		P("Part", V3.new(8, 20, 13), CF.new(ax + math.cos(a) * 42, ay + 8, az + math.sin(a) * 42) * CF.Angles(0, -a, 0), C(180, 170, 156), f)
		P("Part", V3.new(8, 10, 13), CF.new(ax + math.cos(a) * 49, ay + 13, az + math.sin(a) * 49) * CF.Angles(0, -a, 0), C(160, 150, 138), f)
	end
	local walls, roofs = { C(226, 216, 196), C(214, 200, 176), C(236, 228, 212) }, { C(70, 84, 112), C(92, 70, 70), C(76, 90, 120) }
	scatter(ctx, f, loc, 46, 60, loc.size * 0.85, function(cf, i)
		local w, d = 12 + R(ctx) * 8, 14 + R(ctx) * 10
		house(ctx, f, cf, w, d, 10 + R(ctx) * 12, walls[1 + i % 3], roofs[1 + i % 3], nil, i % 4 == 0)
	end)
end

-- Astorre City: stone town at the Colum's foot, with the gate where the Gilded Path begins.
function Towns.mountain(ctx, f, loc, y)
	local P, V3, CF, C = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb
	plaza(ctx, f, loc, y, 34, C(150, 146, 140))
	tower(ctx, f, V3.new(loc.x, y, loc.z), 22, 60, C(140, 136, 130), C(70, 80, 110), 28)
	-- the Path's gate, south of town
	local gx, gz = loc.x + 10, loc.z + loc.size * 0.9
	local gy = ctx.groundY(gx, gz)
	for s = -1, 1, 2 do
		P("Part", V3.new(8, 44, 8), CF.new(gx + s * 14, gy + 18, gz), C(226, 196, 110), f)
	end
	P("Part", V3.new(38, 7, 9), CF.new(gx, gy + 42, gz), C(236, 206, 116), f)
	scatter(ctx, f, loc, 20, 30, loc.size * 0.85, function(cf, i)
		house(ctx, f, cf, 12 + R(ctx) * 6, 14 + R(ctx) * 8, 9 + R(ctx) * 6, C(150, 144, 136), C(80, 90, 118), nil, true)
	end)
end

-- Vessina Sangrata: high-gothic wine city of ten vampire houses.
function Towns.gothic(ctx, f, loc, y)
	local P, V3, CF, C = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb
	plaza(ctx, f, loc, y, 36, C(96, 84, 90))
	local stone, red = C(62, 54, 62), C(132, 28, 40)
	P("Part", V3.new(30, 40, 60), CF.new(loc.x, y + 16, loc.z), stone, f)
	tower(ctx, f, V3.new(loc.x, y, loc.z - 34), 14, 80, stone, red, 40)
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2
		local r = loc.size * 0.55
		local x, z = loc.x + math.cos(a) * r, loc.z + math.sin(a) * r
		local hy = ctx.groundY(x, z)
		house(ctx, f, ctx.lookAt(V3.new(x, hy, z), V3.new(loc.x, hy, loc.z)), 18, 22, 16, stone, red, 14)
		tower(ctx, f, V3.new(x + 12, hy, z + 12), 7, 44 + R(ctx) * 20, ctx.shade(stone, 0.9), red, 22)
	end
	scatter(ctx, f, loc, 22, 44, loc.size * 0.9, function(cf, i)
		house(ctx, f, cf, 10 + R(ctx) * 6, 12 + R(ctx) * 8, 10 + R(ctx) * 8, C(84, 72, 80), C(116, 30, 44), 9)
	end)
end

-- Lumengard: the southern bulwark, a square fortress.
function Towns.fortress(ctx, f, loc, y)
	local P, V3, CF, C = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb
	local stone, gold = C(214, 204, 178), C(196, 160, 80)
	local base = CF.new(loc.x, y, loc.z)
	P("Part", V3.new(80, 46, 80), base * CF.new(0, 18, 0), stone, f)
	P("Part", V3.new(50, 24, 50), base * CF.new(0, 52, 0), ctx.shade(stone, 0.92), f)
	for _, o in ipairs({ { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }) do
		tower(ctx, f, V3.new(loc.x + o[1] * 42, y, loc.z + o[2] * 42), 18, 74, stone, gold, 24)
	end
	local s = loc.size * 0.8
	for side = 0, 3 do
		local a = side * math.pi / 2
		for k = -3, 3 do
			if not (side == 3 and k == 0) then
				local lx, lz = math.cos(a) * s + -math.sin(a) * k * s / 3.5, math.sin(a) * s + math.cos(a) * k * s / 3.5
				local x, z = loc.x + lx, loc.z + lz
				local wy = ctx.groundY(x, z)
				P("Part", V3.new(10, 44, s / 3.5 + 4), CF.new(x, wy + 14, z) * CF.Angles(0, -a, 0), stone, f)
			end
		end
		tower(ctx, f, V3.new(loc.x + math.cos(a + math.pi / 4) * s * 1.41, ctx.groundY(loc.x + math.cos(a + math.pi / 4) * s * 1.41, loc.z + math.sin(a + math.pi / 4) * s * 1.41), loc.z + math.sin(a + math.pi / 4) * s * 1.41), 22, 60, stone, gold, 22)
	end
	scatter(ctx, f, loc, 16, 70, s * 0.9, function(cf, i)
		house(ctx, f, cf, 12, 16, 12, C(200, 190, 168), C(120, 100, 70), nil, true)
	end)
end

-- Arrendell, the Verdant Veil: white elven spires and glass domes.
function Towns.elven(ctx, f, loc, y)
	local P, V3, CF, C, E = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb, ctx.Enum
	plaza(ctx, f, loc, y, 40, C(206, 222, 210))
	local white, teal = C(236, 240, 234), C(70, 186, 168)
	local dome = P("Part", V3.new(56, 56, 56), CF.new(loc.x, y + 6, loc.z), teal, f, E.Material.Glass)
	dome.Shape = E.PartType.Ball
	dome.Transparency = 0.3
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		local x, z = loc.x + math.cos(a) * 50, loc.z + math.sin(a) * 50
		local sy = ctx.groundY(x, z)
		local h = 50 + R(ctx) * 40
		P("Part", V3.new(6, h, 6), CF.new(x, sy + h / 2 - 2, z) * CF.Angles(0, a, 0), white, f)
		local tip = P("WedgePart", V3.new(5, 12, 5), CF.new(x, sy + h + 4, z) * CF.Angles(0, a, 0), C(150, 255, 214), f, E.Material.Neon)
		tip.CastShadow = false
	end
	scatter(ctx, f, loc, 16, 70, loc.size * 0.9, function(cf, i)
		house(ctx, f, cf, 10 + R(ctx) * 6, 14, 10 + R(ctx) * 6, white, C(64, 150, 110), 10)
	end)
end

-- Hearthholm: one warm inn on the Gilded Path. The arrival town, so it gets extra detail.
function Towns.hearth(ctx, f, loc, y)
	local P, V3, CF, C, E = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb, ctx.Enum
	local wood, roof = C(150, 110, 74), C(120, 62, 44)
	local cf = CF.new(loc.x, y, loc.z) * CF.Angles(0, math.pi / 2, 0)
	house(ctx, f, cf, 30, 24, 16, wood, roof, 13, true)
	-- glowing windows and a lantern over the door
	for s = -1, 1, 2 do
		local win = P("Part", V3.new(4, 4, 0.6), cf * CF.new(s * 9, 9, -12.2), C(255, 196, 110), f, E.Material.Neon)
		win.CastShadow = false
	end
	local lamp = P("Part", V3.new(1.6, 1.6, 1.6), cf * CF.new(0, 10, -13), C(255, 210, 130), f, E.Material.Neon)
	light(ctx, lamp, C(255, 190, 120), 30, 2)
	P("Part", V3.new(1, 12, 1), cf * CF.new(20, 6, -18), C(90, 70, 52), f, E.Material.Wood)
	local sign = P("Part", V3.new(8, 3, 0.6), cf * CF.new(20, 11, -18), C(130, 96, 64), f, E.Material.Wood)
	sign.Name = "HearthholmSign"
	fire(ctx, f, loc.x - 26, loc.z + 18)
	-- the Carriage that delivers Ringbearers
	local cx, cz = loc.x + 40, loc.z - 10
	local cy = ctx.groundY(cx, cz)
	local body = CF.new(cx, cy, cz) * CF.Angles(0, 0.4, 0)
	P("Part", V3.new(8, 7, 14), body * CF.new(0, 6.5, 0), C(40, 34, 40), f)
	P("Part", V3.new(9, 1.2, 15), body * CF.new(0, 10.4, 0), C(190, 160, 90), f)
	for _, o in ipairs({ { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }) do
		local w = P("Part", V3.new(1, 6, 6), body * CF.new(o[1] * 4.6, 3, o[2] * 4.6), C(90, 70, 50), f, E.Material.Wood)
		w.Shape = E.PartType.Cylinder
	end
	-- a few cottages and a fence
	scatter(ctx, f, loc, 6, 40, loc.size * 0.9, function(c, i)
		house(ctx, f, c, 10 + R(ctx) * 4, 12 + R(ctx) * 4, 8 + R(ctx) * 3, C(176, 140, 100), C(110, 70, 52), 7, i % 2 == 0)
	end)
	for k = 0, 23 do
		local a = k / 24 * math.pi * 2
		if k % 6 ~= 0 then
			local x, z = loc.x + math.cos(a) * loc.size, loc.z + math.sin(a) * loc.size
			local fy = ctx.groundY(x, z)
			P("Part", V3.new(1, 4, 2 * math.pi * loc.size / 24), CF.new(x, fy + 2, z) * CF.Angles(0, -a, 0), C(120, 92, 66), f, E.Material.Wood)
		end
	end
end

-- Farming villages: Brewham's barley and hops, and the PC Settlement.
function Towns.village(ctx, f, loc, y)
	local P, V3, CF, C = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb
	plaza(ctx, f, loc, y, 16, C(140, 124, 100))
	-- well
	P("Part", V3.new(6, 4, 6), CF.new(loc.x, y + 1.5, loc.z), C(130, 126, 120), f)
	P("Part", V3.new(7, 1, 7), CF.new(loc.x, y + 9, loc.z) * CF.Angles(0, math.pi / 4, 0), C(110, 70, 50), f)
	scatter(ctx, f, loc, 13, 24, loc.size * 0.7, function(cf, i)
		house(ctx, f, cf, 10 + R(ctx) * 6, 12 + R(ctx) * 8, 8 + R(ctx) * 4, C(186, 150, 106), C(140, 84, 52), nil, i % 3 == 0)
	end)
	-- fields
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2 + 0.3
		local x, z = loc.x + math.cos(a) * loc.size * 1.05, loc.z + math.sin(a) * loc.size * 1.05
		local fy = ctx.groundY(x, z)
		local p = P("Part", V3.new(40, 2, 26), CF.new(x, fy + 0.2, z) * CF.Angles(0, a, 0), k % 2 == 0 and C(222, 196, 96) or C(150, 170, 70), f)
		p.CastShadow = false
	end
end

-- Siren's End: hunters of the Abyss, built on the bones of what they killed.
function Towns.bones(ctx, f, loc, y)
	local P, V3, CF, C = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb
	local bone = C(230, 224, 206)
	for k = 0, 5 do
		local z = loc.z - 50 + k * 20
		for s = -1, 1, 2 do
			for seg = 0, 3 do
				local a = seg / 4 * math.pi / 2
				local r = 34
				local x = loc.x + s * math.cos(a) * r
				local h = math.sin(a) * r * 1.6
				local by = ctx.groundY(loc.x, z)
				P("Part", V3.new(4, 16, 4), CF.new(x, by + h + 6, z) * CF.Angles(0, 0, s * (a - math.pi / 2) * 0.9), bone, f)
			end
		end
	end
	scatter(ctx, f, loc, 14, 50, loc.size * 0.9, function(cf, i)
		house(ctx, f, cf, 10 + R(ctx) * 6, 12 + R(ctx) * 6, 8 + R(ctx) * 4, C(120, 112, 104), C(60, 70, 84), 8)
	end)
end

-- AshenFell and Onsrun: black basalt towns that build ships.
function Towns.basalt(ctx, f, loc, y)
	local P, V3, CF, C, E = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb, ctx.Enum
	local stone = C(46, 42, 44)
	scatter(ctx, f, loc, 12, 20, loc.size * 0.8, function(cf, i)
		house(ctx, f, cf, 12 + R(ctx) * 4, 14 + R(ctx) * 6, 9, stone, C(80, 40, 36), 7, true)
		local win = P("Part", V3.new(3, 3, 0.6), cf * CF.new(3, 6, -8.2), C(255, 140, 60), f, E.Material.Neon)
		win.CastShadow = false
	end)
	-- a ship on its slipway (ghostwood at AshenFell, white oak at Onsrun)
	local sx, sz = loc.x + loc.size * 0.6, loc.z + 20
	local sy = ctx.groundY(sx, sz)
	local hull = C(214, 222, 216)
	local cf = CF.new(sx, sy + 6, sz)
	P("Part", V3.new(12, 6, 40), cf, hull, f)
	P("WedgePart", V3.new(12, 6, 12), cf * CF.new(0, 0, -26) * CF.Angles(0, math.pi, 0), hull, f)
	P("Part", V3.new(1.5, 40, 1.5), cf * CF.new(0, 22, 0), C(90, 80, 70), f)
	P("Part", V3.new(18, 14, 0.5), cf * CF.new(0, 26, 0.5), C(230, 226, 214), f)
end

-- Beleth towns: longhouses inside a palisade.
function Towns.nordic(ctx, f, loc, y)
	local P, V3, CF, C, E = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb, ctx.Enum
	scatter(ctx, f, loc, 9, 20, loc.size * 0.7, function(cf, i)
		house(ctx, f, cf, 12, 30, 7, C(106, 80, 58), C(70, 56, 44), 10, true)
	end)
	fire(ctx, f, loc.x, loc.z)
	local r = loc.size * 0.95
	for k = 0, 39 do
		if k % 10 ~= 0 then
			local a = k / 40 * math.pi * 2
			local x, z = loc.x + math.cos(a) * r, loc.z + math.sin(a) * r
			local py = ctx.groundY(x, z)
			P("Part", V3.new(3, 14, 2 * math.pi * r / 40), CF.new(x, py + 5, z) * CF.Angles(0, -a, 0), C(92, 70, 52), f, E.Material.Wood)
		end
	end
end

-- Yaegnte: seasonal camps that follow the herds.
function Towns.camp(ctx, f, loc, y)
	local P, V3, CF, C = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb
	local hides = { C(150, 120, 90), C(120, 96, 76), C(176, 150, 120) }
	scatter(ctx, f, loc, 10, 14, loc.size * 0.8, function(cf, i)
		local w, d, h = 10, 12, 9
		P("WedgePart", V3.new(d, h, w / 2), cf * CF.new(-w / 4, h / 2, 0) * CF.Angles(0, math.pi / 2, 0), hides[1 + i % 3], f)
		P("WedgePart", V3.new(d, h, w / 2), cf * CF.new(w / 4, h / 2, 0) * CF.Angles(0, -math.pi / 2, 0), ctx.shade(hides[1 + i % 3], 0.85), f)
	end)
	fire(ctx, f, loc.x, loc.z)
	fire(ctx, f, loc.x + 40, loc.z - 20)
end

-- StormWall: a city inside an endless storm.
function Towns.storm(ctx, f, loc, y)
	local P, V3, CF, C, E = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb, ctx.Enum
	tower(ctx, f, V3.new(loc.x, y, loc.z), 26, 130, C(70, 72, 90), C(40, 42, 56), 30)
	scatter(ctx, f, loc, 10, 30, loc.size * 0.85, function(cf, i)
		house(ctx, f, cf, 10, 12, 10, C(90, 92, 108), C(50, 52, 66), 8)
	end)
	for k = 0, 15 do
		local a = k / 16 * math.pi * 2
		local r = 140 + R(ctx) * 80
		local c = P("Part", V3.new(160, 40, 110), CF.new(loc.x + math.cos(a) * r, y + 240 + R(ctx) * 60, loc.z + math.sin(a) * r) * CF.Angles(0, -a, 0.1), C(52, 54, 66), f)
		c.CanCollide = false
	end
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2 + 0.4
		local x, z = loc.x + math.cos(a) * 90, loc.z + math.sin(a) * 90
		local bolt = P("Part", V3.new(2, 120, 2), CF.new(x, y + 170, z) * CF.Angles(0.25, a, 0.2), C(190, 220, 255), f, E.Material.Neon)
		bolt.CanCollide = false
		bolt.CastShadow = false
	end
end

-- The Bound Isle: machine golems at war with the jungle.
function Towns.golem(ctx, f, loc, y)
	local P, V3, CF, C = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb
	local metal, moss = C(130, 132, 128), C(80, 130, 70)
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2 + 0.5
		local x, z = loc.x + math.cos(a) * 60, loc.z + math.sin(a) * 60
		local gy = ctx.groundY(x, z)
		local cf = CF.new(x, gy, z) * CF.Angles(0, a + R(ctx), 0)
		P("Part", V3.new(5, 14, 5), cf * CF.new(-5, 7, 0), metal, f)
		P("Part", V3.new(5, 14, 5), cf * CF.new(5, 7, 0), metal, f)
		P("Part", V3.new(18, 16, 10), cf * CF.new(0, 22, 0), metal, f)
		P("Part", V3.new(8, 7, 8), cf * CF.new(0, 34, 0), moss, f)
		P("Part", V3.new(4, 18, 4), cf * CF.new(-12, 20, 0) * CF.Angles(0, 0, 0.3), metal, f)
		P("Part", V3.new(4, 18, 4), cf * CF.new(12, 18, 0) * CF.Angles(0, 0, -0.5), metal, f)
	end
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		local x, z = loc.x + math.cos(a) * 25, loc.z + math.sin(a) * 25
		local gy = ctx.groundY(x, z)
		P("Part", V3.new(18, 6 + R(ctx) * 14, 5), CF.new(x, gy + 4, z) * CF.Angles(0, -a, (R(ctx) - 0.5) * 0.3), C(120, 120, 112), f)
	end
end

-- Kairos at World's End: an obsidian spire.
function Towns.obsidian(ctx, f, loc, y)
	local P, V3, CF, C, E = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb, ctx.Enum
	local obs = C(22, 20, 30)
	local base = CF.new(loc.x, y, loc.z)
	local h0 = 0
	for k = 0, 4 do
		local w = 44 - k * 8
		local h = 70 - k * 6
		local p = P("Part", V3.new(w, h, w), base * CF.new(0, h0 + h / 2 - 2, 0) * CF.Angles(0, k * 0.4, 0), obs, f, E.Material.Glass)
		p.Reflectance = 0.15
		h0 += h - 4
	end
	local tip = P("WedgePart", V3.new(6, 30, 6), base * CF.new(0, h0 + 13, 0), C(150, 90, 255), f, E.Material.Neon)
	tip.CastShadow = false
	scatter(ctx, f, loc, 16, 50, loc.size * 0.9, function(cf, i)
		house(ctx, f, cf, 10 + R(ctx) * 6, 12 + R(ctx) * 6, 10 + R(ctx) * 6, C(46, 42, 54), C(70, 50, 96), 9)
	end)
end

-- The Wall of Light, sealing the Valley of Amaria's only northern exit.
function Towns.wallOfLight(ctx, f, wall)
	local P, V3, CF, C, E = ctx.part, ctx.Vector3, ctx.CFrame, ctx.rgb, ctx.Enum
	local ax, az, bx, bz = wall.from[1], wall.from[2], wall.to[1], wall.to[2]
	local len = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
	local n = math.ceil(len / 60)
	local stone = C(160, 150, 136)
	for k = 0, n - 1 do
		local t0, t1 = k / n, (k + 1) / n
		local x, z = ax + (bx - ax) * (t0 + t1) / 2, az + (bz - az) * (t0 + t1) / 2
		local gy = math.min(ctx.groundY(x, z), ctx.groundY(ax + (bx - ax) * t0, az + (bz - az) * t0), ctx.groundY(ax + (bx - ax) * t1, az + (bz - az) * t1))
		local top = math.max(ctx.groundY(x, z) + wall.height, 120)
		local h = top - gy + 30
		local cf = ctx.lookAt(V3.new(x, gy - 30 + h / 2, z), V3.new(bx, gy - 30 + h / 2, bz))
		P("Part", V3.new(26, h, len / n + 2), cf, ctx.shade(stone, 0.94 + (k % 3) * 0.04), f)
		local beam = P("Part", V3.new(18, 3, len / n + 2), ctx.lookAt(V3.new(x, top + 1, z), V3.new(bx, top + 1, bz)), C(255, 244, 190), f, E.Material.Neon)
		beam.CastShadow = false
		local veil = P("Part", V3.new(2, 160, len / n + 2), ctx.lookAt(V3.new(x, top + 82, z), V3.new(bx, top + 82, bz)), C(255, 240, 170), f, E.Material.Neon)
		veil.Transparency = 0.82
		veil.CanCollide = false
		veil.CastShadow = false
		if k % 4 == 0 then
			tower(ctx, f, V3.new(x, gy, z), 34, h - 14, stone, C(200, 170, 90), 30)
		end
	end
end

return Towns
