--!nocheck
-- Elysium: the major cities as their own instances.
--
-- Each major city is built twice. The overworld keeps a light shell (walls, gatehouses,
-- rooftops; see Towns.shell), and this module builds the full city in its own space far
-- from the continent: ground, streets, walls, districts of detailed houses, and its points
-- of interest, each a landmark with a name. The detailed city goes to
-- ServerStorage.CityInstances and is copied into Workspace only while someone is in it
-- (runtime/CityGates.server.lua). Its gatehouses stay in Workspace all the time: that is
-- where players wait, doors shut, while the city loads.
--
-- City spaces sit in a row east of the continent (x = 30,000), 6,000 studs apart, so the
-- overworld and the cities never stream in together.

local Cities = {}

local BASE = 40 -- ground height of every city space
-- where the city spaces are built: a row south of the overworld, 5,000 studs apart, so the
-- whole game stays within about 30,000 studs of the origin
local INSTANCE = { z = 23500, x0 = -17500, step = 5000 }
-- the barbican in front of every city gate (studs; see the barbicans section of Cities.build)
local BARBICAN = {
	innerZ = 4, -- the inner gate stands on the outer face of the city wall
	length = 40, -- courtyard length, inner gate to outer gate
	width = 28, -- courtyard width between the side walls
	wallH = 22,
	gateDepth = 10, -- depth of the outer gatehouse
	towerW = 10,
}
local TILE = 8 -- ground is laid in strips of 8-stud tiles

---------------------------------------------------------------- small helpers
local function R(ctx, k)
	ctx.n = (ctx.n or 0) + 1
	return ctx.hash(ctx.seed, ctx.n, k or 0)
end
local function pick(ctx, list)
	return list[1 + math.floor(R(ctx) * #list) % #list]
end
local V3g -- Vector3 from the builder's environment (Lune has no global Vector3)

-- occupancy: every street piece, wall, building and prop that is placed registers its
-- footprint (an oriented rectangle or a circle) in a spatial hash, and nothing is placed
-- where it would overlap something already there.
local CELL = 24
local function newSpace()
	return { cells = {} }
end
local function shapeAdd(sp, s)
	local r = s.br
	for i = math.floor((s.x - r) / CELL), math.floor((s.x + r) / CELL) do
		for j = math.floor((s.z - r) / CELL), math.floor((s.z + r) / CELL) do
			local k = i * 100003 + j
			local c = sp.cells[k]
			if not c then
				c = {}
				sp.cells[k] = c
			end
			table.insert(c, s)
		end
	end
	return s
end
local function overlaps(a, b)
	local dx, dz = b.x - a.x, b.z - a.z
	if dx * dx + dz * dz >= (a.br + b.br) ^ 2 then
		return false
	end
	if a.r and b.r then
		return true
	end
	if a.r then
		a, b = b, a
		dx, dz = -dx, -dz
	end
	if b.r then -- rectangle a, circle b
		local lx, lz = dx * a.ux + dz * a.uz, -dx * a.uz + dz * a.ux
		local cx, cz = math.clamp(lx, -a.hw, a.hw), math.clamp(lz, -a.hd, a.hd)
		return (lx - cx) ^ 2 + (lz - cz) ^ 2 < b.r * b.r
	end
	for q = 1, 4 do -- separating axes of two rectangles
		local px, pz
		if q == 1 then
			px, pz = a.ux, a.uz
		elseif q == 2 then
			px, pz = -a.uz, a.ux
		elseif q == 3 then
			px, pz = b.ux, b.uz
		else
			px, pz = -b.uz, b.ux
		end
		local ra = a.hw * math.abs(a.ux * px + a.uz * pz) + a.hd * math.abs(-a.uz * px + a.ux * pz)
		local rb = b.hw * math.abs(b.ux * px + b.uz * pz) + b.hd * math.abs(-b.uz * px + b.ux * pz)
		if math.abs(dx * px + dz * pz) >= ra + rb then
			return false
		end
	end
	return true
end
local function shapeHits(sp, s)
	local r = s.br
	for i = math.floor((s.x - r) / CELL), math.floor((s.x + r) / CELL) do
		for j = math.floor((s.z - r) / CELL), math.floor((s.z + r) / CELL) do
			local c = sp.cells[i * 100003 + j]
			if c then
				for _, o in ipairs(c) do
					if o ~= s and overlaps(s, o) then
						return true
					end
				end
			end
		end
	end
	return false
end
local function circ(x, z, r)
	return { x = x, z = z, r = r, br = r }
end
-- the footprint of a w x d thing on cf (front = -Z), grown by pad, reaching `front` further forward
local function rectCF(cf, w, d, pad, front)
	front = front or 0
	local c = cf * V3g.new(0, 0, -front / 2)
	local rv = cf.RightVector
	local hw, hd = w / 2 + pad, d / 2 + pad + front / 2
	return { x = c.X, z = c.Z, ux = rv.X, uz = rv.Z, hw = hw, hd = hd, br = math.sqrt(hw * hw + hd * hd) }
end
local function rectSeg(x0, z0, x1, z1, hw)
	local dx, dz = x1 - x0, z1 - z0
	local len = math.sqrt(dx * dx + dz * dz)
	local ux, uz = -dz / len, dx / len -- across the segment
	local hd = len / 2
	return { x = (x0 + x1) / 2, z = (z0 + z1) / 2, ux = ux, uz = uz, hw = hw, hd = hd, br = math.sqrt(hw * hw + hd * hd) }
end
local function occupyCircle(grid, x, z, r)
	shapeAdd(grid, circ(x, z, r))
end
local function occupySeg(grid, x0, z0, x1, z1, hw)
	shapeAdd(grid, rectSeg(x0, z0, x1, z1, hw))
end
local function footprintHits(grid, cf, w, d, pad, front)
	return shapeHits(grid, rectCF(cf, w, d, pad, front))
end
local function occupyRect(grid, cf, w, d, pad, front)
	shapeAdd(grid, rectCF(cf, w, d, pad, front))
end
local function gridHit(grid, x, z, r)
	return shapeHits(grid, circ(x, z, r or 1))
end
-- place-if-free helpers for props: test, then claim
local function claimCircle(grid, x, z, r)
	local s = circ(x, z, r)
	if shapeHits(grid, s) then
		return false
	end
	shapeAdd(grid, s)
	return true
end
local function claimRect(grid, cf, w, d, pad, front)
	local s = rectCF(cf, w, d, pad, front)
	if shapeHits(grid, s) then
		return false
	end
	shapeAdd(grid, s)
	return true
end

---------------------------------------------------------------- building kit
-- Every builder takes (k, f, cf, ...) where k is the city kit (below), f the folder and cf a
-- CFrame on the ground whose -Z side is the front.
local function makeKit(ctx)
	local k = {}
	local V3, CF = ctx.Vector3, ctx.CFrame
	local E = ctx.Enum
	k.ctx, k.V3, k.CF, k.E = ctx, V3, CF, E
	function k.box(f, cf, sx, sy, sz, col, mat)
		return ctx.part("Part", V3.new(sx, sy, sz), cf, col, f, mat)
	end
	-- a box standing on cf (its bottom at cf's height)
	function k.block(f, cf, x, y, z, sx, sy, sz, col, mat)
		return ctx.part("Part", V3.new(sx, sy, sz), cf * CF.new(x, y + sy / 2, z), col, f, mat)
	end
	function k.neon(f, cf, sx, sy, sz, col)
		local p = ctx.part("Part", V3.new(sx, sy, sz), cf, col, f, E.Material.Neon)
		p.CastShadow = false
		return p
	end
	function k.cyl(f, cf, len, d, col, mat) -- along cf's X axis
		local p = ctx.part("Part", V3.new(len, d, d), cf, col, f, mat)
		p.Shape = E.PartType.Cylinder
		return p
	end
	function k.disc(f, x, y, z, d, h, col, mat) -- a flat round slab, top at y
		local p = ctx.part("Part", V3.new(h, d, d), CF.new(x, y - h / 2, z) * CF.Angles(0, 0, math.pi / 2), col, f, mat)
		p.Shape = E.PartType.Cylinder
		return p
	end
	function k.ball(f, cf, d, col, mat)
		local p = ctx.part("Part", V3.new(d, d, d), cf, col, f, mat)
		p.Shape = E.PartType.Ball
		return p
	end
	-- a gable roof over a w x d footprint whose eaves sit at cf
	function k.gable(f, cf, w, d, h, col)
		local rw = w / 2
		ctx.part("WedgePart", V3.new(d, h, rw), cf * CF.new(-rw / 2, h / 2, 0) * CF.Angles(0, math.pi / 2, 0), col, f)
		ctx.part("WedgePart", V3.new(d, h, rw), cf * CF.new(rw / 2, h / 2, 0) * CF.Angles(0, -math.pi / 2, 0), ctx.shade(col, 0.86), f)
	end
	-- a four-sided spire roof (two crossed gables) on a w-square top
	function k.spire(f, cf, w, h, col)
		for r = 0, 1 do
			local t = cf * CF.Angles(0, r * math.pi / 2, 0)
			ctx.part("WedgePart", V3.new(w * 0.72, h, w / 2), t * CF.new(-w / 4, h / 2, 0) * CF.Angles(0, math.pi / 2, 0), col, f)
			ctx.part("WedgePart", V3.new(w * 0.72, h, w / 2), t * CF.new(w / 4, h / 2, 0) * CF.Angles(0, -math.pi / 2, 0), ctx.shade(col, 0.85), f)
		end
	end
	function k.column(f, cf, h, d, col)
		k.block(f, cf, 0, 0, 0, d + 1.6, 1.4, d + 1.6, ctx.shade(col, 0.92))
		k.cyl(f, cf * CF.new(0, h / 2, 0) * CF.Angles(0, 0, math.pi / 2), h, d, col)
		k.block(f, cf, 0, h - 1.4, 0, d + 1.6, 1.4, d + 1.6, ctx.shade(col, 0.92))
	end
	-- steps up to a podium along the front (-Z) of a w-wide podium. The caller gives the
	-- overall flight as n steps of rise x run; it is rebuilt to the scale standard
	-- (SCALE.stair: rise about 0.6, run about 1) over the same height and length.
	function k.steps(f, cf, w, n, rise, run, col)
		local st = ctx.towns.SCALE.stair
		local H, L = n * rise, n * run
		local m = math.max(1, math.ceil(H / st.rise - 0.01))
		local r2, run2 = H / m, math.max(L / m, st.run * 0.6)
		for s = 0, m - 1 do
			k.block(f, cf, 0, 0, -s * run2 + (run - run2) / 2, w, (m - s) * r2, run2 + 0.05, ctx.shade(col, 1 - (s % 2) * 0.03))
		end
	end
	function k.tower(f, cf, w, h, wall, roof, roofH)
		k.block(f, cf, 0, -2, 0, w, h + 2, w, wall)
		k.block(f, cf, 0, h - 2, 0, w + 2, 2.4, w + 2, ctx.shade(wall, 0.9))
		if roof then
			k.spire(f, cf * CF.new(0, h, 0), w + 2, roofH or w * 1.4, roof)
		else
			for r = 0, 3 do
				k.block(f, cf * CF.Angles(0, r * math.pi / 2, 0), 0, h, w / 2, w * 0.3, 3.5, 2, wall)
			end
		end
	end
	function k.banner(f, cf, h, col)
		k.block(f, cf, 0, 0, 0, 0.5, h, 0.5, ctx.rgb(60, 52, 46))
		local b = k.block(f, cf, 1.8, h - 7.5, 0, 3.2, 6.5, 0.3, col, E.Material.Fabric)
		b.CastShadow = false
	end
	function k.torch(f, cf, lit)
		k.block(f, cf, 0, 0, 0, 0.5, 2.6, 0.5, ctx.rgb(70, 54, 40))
		local fl = k.neon(f, cf * CF.new(0, 3, 0) * CF.Angles(0, math.pi / 4, 0), 0.9, 1.2, 0.9, ctx.rgb(255, 170, 80))
		if lit then
			local l = ctx.Instance.new("PointLight")
			l.Color = ctx.rgb(255, 176, 100)
			l.Range = 22
			l.Brightness = 1.6
			l.Shadows = false
			l.Parent = fl
		end
	end
	function k.lamp(f, x, y, z, col)
		k.box(f, CF.new(x, y + 5, z), 0.9, 10, 0.9, ctx.rgb(46, 42, 40))
		k.box(f, CF.new(x, y + 10.2, z), 2.4, 0.5, 2.4, ctx.rgb(46, 42, 40))
		k.neon(f, CF.new(x, y + 9.3, z) * CF.Angles(0, math.pi / 4, 0), 1.5, 1.6, 1.5, col or ctx.rgb(255, 206, 130))
	end
	function k.bench(f, cf, col)
		k.block(f, cf, 0, 1.0, 0, 6, 0.6, 2, col or ctx.rgb(120, 90, 62), E.Material.Wood) -- seat top at 1.6 (SCALE.seat)
		for s = -1, 1, 2 do
			k.block(f, cf, s * 2.4, 0, 0, 0.6, 1.0, 1.8, ctx.rgb(70, 64, 60))
		end
	end
	-- a city guard standing at ease with spear and shield, about 5.5 studs tall (front = -Z)
	function k.guard(f, cf, col)
		local skin, mail, dark = ctx.rgb(200, 160, 130), ctx.rgb(130, 132, 140), ctx.rgb(56, 48, 44)
		for s = -1, 1, 2 do
			k.block(f, cf, s * 0.5, 0, 0, 0.9, 2.6, 0.9, dark) -- legs
		end
		k.block(f, cf, 0, 2.6, 0, 2.1, 2.0, 1.1, mail) -- body
		k.block(f, cf, 0, 2.4, -0.02, 2.2, 1.3, 1.16, col, E.Material.Fabric) -- tabard
		for s = -1, 1, 2 do
			k.block(f, cf, s * 1.45, 2.7, 0, 0.75, 1.9, 0.8, mail) -- arms
		end
		k.block(f, cf, 0, 4.6, 0, 1.1, 1.0, 1.0, skin) -- head
		k.block(f, cf, 0, 5.2, 0, 1.3, 0.6, 1.2, ctx.rgb(150, 152, 160), E.Material.Metal) -- helmet
		k.box(f, cf * CF.new(1.6, 3.6, -0.4), 0.25, 8.5, 0.25, ctx.rgb(110, 84, 60)) -- spear
		k.box(f, cf * CF.new(1.6, 8.2, -0.4) * CF.Angles(0, math.pi / 4, 0), 0.45, 1.3, 0.45, ctx.rgb(190, 192, 200), E.Material.Metal)
		k.box(f, cf * CF.new(-1.75, 2.8, -0.2), 0.4, 2.8, 2.2, col) -- shield
	end
	function k.barrel(f, cf, col)
		k.cyl(f, cf * CF.new(0, 1.7, 0) * CF.Angles(0, 0, math.pi / 2), 3.4, 2.8, col or ctx.rgb(124, 86, 56), E.Material.Wood)
	end
	function k.crate(f, cf, s)
		s = s or 3
		k.block(f, cf, 0, 0, 0, s, s, s, ctx.rgb(150, 116, 76), E.Material.Wood)
	end
	function k.stall(f, cf, awning)
		k.block(f, cf, 0, 0, 0, 10, 3.4, 4, ctx.rgb(130, 96, 66), E.Material.Wood)
		for s = -1, 1, 2 do
			k.block(f, cf, s * 4.6, 0, 2.6, 0.8, 9, 0.8, ctx.rgb(96, 72, 52))
		end
		ctx.part("WedgePart", V3.new(11, 2.5, 7), cf * CF.new(0, 9.5, -0.5) * CF.Angles(0, math.pi, 0), awning, f)
		-- goods on the counter
		for g = -1, 1 do
			k.block(f, cf, g * 3, 3.4, -0.6, 1.6, 1.2, 1.6, ctx.shade(awning, 1.25))
		end
	end
	function k.tree(f, x, y, z, s, kind, seed)
		ctx.plant(kind or "oak", x, z, s or 1, f, seed or math.floor(x * 7 + z * 13), y)
	end
	-- a blocky statue on a pedestal
	function k.statue(f, cf, s, stone, pose)
		local col = stone or ctx.rgb(196, 190, 178)
		k.block(f, cf, 0, 0, 0, 10 * s, 3 * s, 10 * s, ctx.shade(col, 0.85))
		k.block(f, cf, 0, 3 * s, 0, 7 * s, 6 * s, 7 * s, ctx.shade(col, 0.92))
		local b = cf * CF.new(0, 9 * s, 0)
		for l = -1, 1, 2 do
			k.block(f, b, l * 1.1 * s, 0, 0, 1.8 * s, 6 * s, 2 * s, col)
		end
		k.block(f, b, 0, 6 * s, 0, 5 * s, 6 * s, 2.6 * s, col)
		k.block(f, b, 0, 12 * s, 0, 2.4 * s, 2.6 * s, 2.4 * s, col) -- head sits on the shoulders (was 0.2*s above them)
		for a = -1, 1, 2 do
			local raise = (pose == "raise" and a == 1) and -2.4 or 0
			k.box(f, b * CF.new(a * 3.3 * s, 9 * s, 0) * CF.Angles(raise, 0, a * 0.12), 1.6 * s, 5.5 * s, 1.6 * s, col)
		end
		if pose == "sword" then
			k.box(f, b * CF.new(3.6 * s, 12 * s, -1.2 * s), 0.5 * s, 10 * s, 0.9 * s, ctx.shade(col, 1.1))
		end
	end
	-- a flat paved round plaza; top at y + 0.2
	function k.plaza(f, x, y, z, r, col)
		local p = k.disc(f, x, y + 0.2, z, r * 2, 1.2, col, E.Material.Cobblestone)
		p.CastShadow = false
		return p
	end
	function k.sign(f, cf, w, h, text, col, textCol)
		local board = k.box(f, cf, w, h, 0.6, col or ctx.rgb(70, 52, 38), E.Material.Wood)
		local gui = ctx.Instance.new("SurfaceGui")
		gui.Face = E.NormalId.Front
		gui.SizingMode = E.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 24
		gui.LightInfluence = 0.4
		local t = ctx.Instance.new("TextLabel")
		t.Size = ctx.UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Text = text
		t.TextScaled = true
		if ctx.Font then
			t.FontFace = ctx.Font.fromEnum(E.Font.Garamond)
		end
		t.TextColor3 = textCol or ctx.rgb(240, 222, 170)
		t.Parent = gui
		gui.Parent = board
		return board
	end
	return k
end
Cities.makeKit = makeKit

---------------------------------------------------------------- house details
-- Extra small things on a house built by Towns.house: awnings, shop signs, barrels, crates,
-- flower boxes, door lanterns and balconies. cf is the house's ground frame (front = -Z).
local function decorateHouse(kit, ctx, f, cf, o)
	local CF = kit.CF
	local w, d, h = o.w, o.d, o.h
	local front = -d / 2
	local E = kit.E
	local S = ctx.towns.SCALE
	local door, win = o.bigDoor and S.bigDoor or S.door, S.window
	local doorH = door.h
	local sill = S.plinth + win.sill -- window sill height above the ground frame
	local hasWin = w >= door.w + 2 * win.w + 4
	local winX = math.max(w * 0.3, door.w / 2 + win.w / 2 + 1.2)
	-- every house: a door step; most: shutters beside the windows
	local step = kit.block(f, cf, 0, 0, front - 1.4, door.w + 1.4, 1.0, 1.4, ctx.shade(o.base or ctx.rgb(120, 114, 108), 1.1))
	step.CastShadow = false
	if hasWin and R(ctx) < 0.5 then
		local sc = ctx.shade(o.trim or ctx.rgb(70, 60, 50), 1.15)
		for s = -1, 1, 2 do
			for e2 = -1, 1, 2 do
				kit.block(f, cf, s * winX + e2 * (win.w / 2 + 0.6), sill, front - 0.3, 1.1, win.h, 0.25, sc).CastShadow = false
			end
		end
	end
	if hasWin and R(ctx) < 0.3 then -- flower boxes under the windows
		for s = -1, 1, 2 do
			local fb = kit.block(f, cf, s * winX, sill - 0.9, front - 0.7, win.w + 0.4, 0.9, 1, ctx.rgb(80, 120, 60))
			fb.CastShadow = false
			kit.block(f, cf, s * winX, sill, front - 0.7, win.w, 0.5, 0.7, pick(ctx, { ctx.rgb(220, 70, 80), ctx.rgb(240, 200, 80), ctx.rgb(200, 120, 220) })).CastShadow = false
		end
	end
	if R(ctx) < 0.2 then -- a lantern by the door
		kit.neon(f, cf * CF.new(door.w / 2 + 1.1, 1.6 + doorH - 0.6, front - 0.8), 0.9, 1.3, 0.9, ctx.rgb(255, 196, 120))
	end
	if R(ctx) < 0.16 then -- a woodpile against the side wall, under the eaves
		local sx = (R(ctx) < 0.5 and -1 or 1) * (w / 2 + 0.75)
		kit.block(f, cf, sx, 1.6, d * 0.18, 1.1, 2.6, d * 0.45, ctx.rgb(118, 84, 56), E.Material.WoodPlanks).CastShadow = false
	end
	if o.lite then
		return -- a back-row house: nothing in front, it faces a yard
	end
	if R(ctx) < 0.42 then
		local aw = o.awning or pick(ctx, { ctx.rgb(170, 60, 50), ctx.rgb(60, 110, 80), ctx.rgb(200, 160, 70), ctx.rgb(70, 90, 150) })
		ctx.part("WedgePart", kit.V3.new(math.min(w * 0.7, 10), 1.6, 3.2), cf * CF.new(0, 1.6 + doorH + 1.2, front - 1.6) * CF.Angles(0, math.pi, 0), aw, f)
	end
	if R(ctx) < 0.28 then -- a hanging shop sign
		kit.block(f, cf, w / 2 - 1.2, 1.6 + h * 0.62, front - 1.4, 0.4, 0.4, 3, ctx.rgb(50, 44, 40))
		kit.block(f, cf, w / 2 - 1.2, 1.6 + h * 0.62 - 2.6, front - 2.4, 0.3, 2.4, 2.6, o.signCol or ctx.rgb(190, 150, 80), E.Material.Wood)
	end
	-- one thing either side of the door, never in front of it
	local slotL, slotR = -(w / 2 - 1.8), w / 2 - 1.8
	if slotR - 1.5 > door.w / 2 + 0.6 then
		local r = R(ctx)
		for _, sx in ipairs({ slotL, slotR }) do
			r = R(ctx)
			local at = cf * CF.new(sx, 0.2, front - 1.9)
			if r < 0.18 then
				kit.barrel(f, at)
			elseif r < 0.3 then
				kit.crate(f, at * CF.Angles(0, R(ctx) * 0.6, 0), 2.6)
			elseif r < 0.44 then -- a potted plant
				kit.block(f, at, 0, 0, 0, 1.6, 1.6, 1.6, ctx.rgb(170, 96, 64))
				local leaf = kit.block(f, at * CF.Angles(0, 0.6, 0), 0, 1.6, 0, 2.2, 2.0, 2.2, pick(ctx, { ctx.rgb(70, 130, 60), ctx.rgb(90, 150, 70) }))
				leaf.CastShadow = false
			elseif r < 0.52 then -- sacks
				for q = -1, 1, 2 do
					kit.block(f, at * CF.Angles(0, q * 0.3, 0), q * 0.7, 0, 0, 1.4, 1.8, 1.2, ctx.rgb(196, 176, 130), E.Material.Fabric)
				end
			elseif r < 0.58 then -- a small bench against the wall
				kit.block(f, at * CF.new(0, 0, 0.6), 0, S.seat - 0.6, 0, 2.6, 0.4, 1.2, ctx.rgb(120, 90, 62), E.Material.Wood)
				kit.block(f, at * CF.new(0, 0, 0.6), 0, 0, 0, 2.2, S.seat - 0.6, 0.6, ctx.rgb(90, 70, 52))
			end
		end
	end
	if o.storeys == 2 and R(ctx) < 0.3 then -- a balcony on the upper floor
		local top = 1.6 + h
		kit.block(f, cf, 0, top - 0.4, front - 1.8, w * 0.55, 0.6, 3, ctx.shade(o.wall, 0.8))
		kit.block(f, cf, 0, top + 0.2, front - 3.2, w * 0.55, 2.2, 0.3, o.trim or ctx.rgb(60, 50, 40))
	end
end

---------------------------------------------------------------- points of interest
-- Each returns the radius it takes up. o carries the city palette and the poi entry.
local POI = {}

function POI.fountain(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local p = cf.Position
	local r = o.size or 60
	kit.plaza(f, p.X, p.Y, p.Z, r, o.pave)
	kit.disc(f, p.X, p.Y + 2.4, p.Z, 34, 2.4, o.stone)
	local w = kit.disc(f, p.X, p.Y + 2.6, p.Z, 31, 0.6, ctx.rgb(90, 170, 200), kit.E.Material.Glass)
	w.Transparency = 0.25
	kit.disc(f, p.X, p.Y + 6, p.Z, 6, 4, o.stone)
	kit.disc(f, p.X, p.Y + 7.4, p.Z, 14, 1.4, o.stone)
	if o.statue ~= false then
		kit.statue(f, cf * CF.new(0, 7.4, 0), 0.7, o.statueCol or o.stone, o.pose or "raise")
	end
	for a = 0, 3 do
		local q = cf * CF.Angles(0, a * math.pi / 2 + math.pi / 4, 0)
		kit.bench(f, q * CF.new(0, 0.2, -26) * CF.Angles(0, math.pi, 0))
		local tp = q * CF.new(0, 0, -(r - 12))
		kit.disc(f, tp.X, p.Y + 1.6, tp.Z, 9, 1.6, o.stone)
		kit.tree(f, tp.X, p.Y + 1.6, tp.Z, 1.1, o.tree or "oak", a + 3)
	end
	for a = 0, 7 do
		local q = cf * CF.Angles(0, a * math.pi / 4, 0) * CF.new(0, 0, -(r - 4))
		if a % 2 == 1 then
			kit.lamp(f, q.X, p.Y, q.Z)
		end
	end
	return r
end

-- a columned hall on a podium, with an optional tower, dome or clock
function POI.hall(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local s = o.scale or 1
	local W, D, H = 70 * s, 54 * s, 30 * s
	kit.block(f, cf, 0, 0, 0, W + 16, 5, D + 16, ctx.shade(o.stone, 0.88))
	kit.steps(f, cf * CF.new(0, 0, -(D + 16) / 2), W * 0.6, 4, 1.25, 3, o.stone)
	local top = cf * CF.new(0, 5, 0)
	kit.block(f, top, 0, 0, 4 * s, W, H, D - 8 * s, o.stone)
	kit.block(f, top, 0, H, 4 * s, W + 2, 2.4, D - 6 * s, ctx.shade(o.stone, 0.9))
	kit.gable(f, top * CF.new(0, H + 2.4, 0) * CF.Angles(0, math.pi / 2, 0), D, W + 3, 14 * s, o.roof)
	-- portico
	for c = -3, 3 do
		kit.column(f, top * CF.new(c * W / 7.2, 0, -D / 2 + 3), H, 3.4 * s, ctx.shade(o.stone, 1.05))
	end
	ctx.part("WedgePart", kit.V3.new(W, 8 * s, 6), top * CF.new(0, H + 2.4 + 4 * s, -D / 2 + 3) * CF.Angles(0, math.pi, 0), ctx.shade(o.stone, 1.02), f)
	kit.block(f, top, 0, 0, -D / 2 + 6, 10, 16, 1, ctx.rgb(70, 50, 36), kit.E.Material.Wood)
	for b = -1, 1, 2 do
		kit.banner(f, top * CF.new(b * W * 0.32, 0, -D / 2 - 4), 22, o.accent)
	end
	if o.tower then
		local tcf = top * CF.new(W / 2 - 8, 0, D / 2 - 8)
		kit.tower(f, tcf, 16, H + 46 * s, o.stone, o.roof, 26)
		if o.clock then
			local face = kit.disc(f, 0, 0, 0, 9, 0.6, o.gold or ctx.rgb(230, 200, 110))
			face.CFrame = tcf * CF.new(0, H + 36 * s, -8.3) * CF.Angles(0, math.pi / 2, 0)
		end
	end
	if o.dome then
		kit.ball(f, top * CF.new(0, H + 10 * s, 4 * s), 30 * s, o.gold or ctx.rgb(220, 190, 90), kit.E.Material.Metal)
		local dp = (top * CF.new(0, H + 4, 4 * s)).Position
		kit.disc(f, dp.X, dp.Y, dp.Z, 32 * s, 6, o.stone)
	end
	return math.max(W, D) * 0.62 + 12
end

function POI.arena(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local p = cf.Position
	local r = o.size or 100
	local floor = kit.disc(f, p.X, p.Y + 0.4, p.Z, r * 1.25, 1, ctx.rgb(214, 190, 140), kit.E.Material.Sand)
	floor.Name = "ArenaFloor"
	local n = 36
	for a = 0, n - 1 do
		local q = cf * CF.Angles(0, a / n * math.pi * 2, 0)
		local seg = 2 * math.pi * r / n + 1
		kit.block(f, q, 0, 0, r * 0.7, seg * 0.72, 4, 8, ctx.shade(o.stone, 0.8)) -- low wall round the sand
		for t = 0, 3 do -- seating tiers
			kit.block(f, q, 0, 0, r * 0.7 + 7 + t * 6, seg * (0.78 + t * 0.06), 5 + t * 4.5, 6, ctx.shade(o.stone, 0.9 + t * 0.03))
		end
		if a % 9 ~= 0 then -- outer arcade, with four entrances left open
			kit.block(f, q, 0, 0, r * 0.7 + 34, seg * 0.38, 36, 6, o.stone)
			kit.block(f, q, 0, 22, r * 0.7 + 34, seg + 0.5, 5, 6, ctx.shade(o.stone, 0.94))
			kit.block(f, q, 0, 36, r * 0.7 + 34, seg + 0.5, 4, 6, ctx.shade(o.stone, 0.9))
		else
			kit.banner(f, q * CF.new(seg / 2, 0, r * 0.7 + 38), 40, o.accent)
		end
	end
	return r * 0.7 + 40
end

function POI.bazaar(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local p = cf.Position
	local size = o.size or 70
	local pv = kit.block(f, cf, 0, -0.6, 0, size * 2, 1, size * 2, o.pave, kit.E.Material.Cobblestone)
	pv.CastShadow = false
	local cols = o.awnings or { ctx.rgb(196, 60, 52), ctx.rgb(60, 110, 176), ctx.rgb(220, 190, 80), ctx.rgb(70, 150, 90), ctx.rgb(150, 80, 160) }
	local n = 0
	for gx = -2, 2 do
		for gz = -2, 2 do
			if not (gx == 0 and gz == 0) then
				n += 1
				local q = cf * CF.new(gx * size * 0.36, 0, gz * size * 0.36) * CF.Angles(0, (gz % 2 == 0) and 0 or math.pi, 0)
				kit.stall(f, q, cols[1 + n % #cols])
				if n % 3 == 0 then
					kit.crate(f, q * CF.new(6.5, 0, 1.5), 2.6)
					kit.barrel(f, q * CF.new(-6.6, 0, 1.6))
				end
			end
		end
	end
	-- a covered hall in the middle
	for c = -1, 1, 2 do
		for d = -1, 1, 2 do
			kit.column(f, cf * CF.new(c * 9, 0, d * 9), 14, 2, o.stone)
		end
	end
	kit.spire(f, cf * CF.new(0, 14, 0), 24, 9, o.roof)
	return size + 6
end

function POI.barracks(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local s = o.size or 60
	local yard = kit.block(f, cf, 0, -0.6, 0, s * 2, 1, s * 2, ctx.rgb(170, 150, 120), kit.E.Material.Ground)
	yard.CastShadow = false
	for side = 0, 3 do
		local q = cf * CF.Angles(0, side * math.pi / 2, 0)
		if side ~= 0 then
			kit.block(f, q, 0, 0, s, s * 2, 14, 4, o.stone)
		else
			for g = -1, 1, 2 do
				kit.block(f, q, g * (s / 2 + 8), 0, -s, s - 16, 14, 4, o.stone)
			end
		end
		kit.tower(f, q * CF.new(s, 0, s), 12, 26, o.stone, o.roof, 14)
	end
	-- long barracks along the back, armoury along one side
	local b = cf * CF.new(0, 0, s - 18)
	kit.block(f, b, 0, 0, 0, s * 1.6, 14, 22, ctx.shade(o.stone, 1.04))
	kit.gable(f, b * CF.new(0, 14, 0) * CF.Angles(0, math.pi / 2, 0), 22, s * 1.6, 10, o.roof)
	-- training dummies and weapon racks
	for d = -2, 2 do
		local q = cf * CF.new(d * 12, 0, -10)
		kit.block(f, q, 0, 0, 0, 0.8, 7, 0.8, ctx.rgb(110, 84, 60))
		kit.block(f, q, 0, 4.5, 0, 4, 0.8, 0.8, ctx.rgb(110, 84, 60))
		kit.block(f, q, 0, 5.6, 0, 2.2, 2.8, 2, ctx.rgb(200, 180, 130), kit.E.Material.Fabric)
	end
	for d = -1, 1, 2 do
		local q = cf * CF.new(-s + 10, 0, d * 16)
		kit.block(f, q, 0, 0, 0, 1.5, 6, 10, ctx.rgb(100, 76, 54), kit.E.Material.Wood)
		for w = -2, 2 do
			kit.block(f, q, 1.2, 1, w * 2, 0.4, 7, 0.4, ctx.rgb(170, 170, 176), kit.E.Material.Metal)
		end
	end
	kit.banner(f, cf * CF.new(0, 0, 0), 30, o.accent)
	return s + 8
end

function POI.cathedral(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local s = o.scale or 1
	local L, W, H = 120 * s, 40 * s, 46 * s
	kit.block(f, cf, 0, 0, 0, W + 30, 3, L + 30, ctx.shade(o.stone, 0.86))
	kit.steps(f, cf * CF.new(0, 0, -(L + 30) / 2), W, 3, 1, 3, o.stone)
	local b = cf * CF.new(0, 3, 0)
	kit.block(f, b, 0, 0, 0, W, H, L, o.stone)
	kit.gable(f, b * CF.new(0, H, 0), W + 2, L + 2, 34 * s, o.roof)
	-- transept
	kit.block(f, b, 0, 0, L * 0.18, W * 2.2, H * 0.85, W * 0.8, ctx.shade(o.stone, 0.96))
	kit.gable(f, b * CF.new(0, H * 0.85, L * 0.18) * CF.Angles(0, math.pi / 2, 0), W * 0.8 + 2, W * 2.2 + 2, 26 * s, o.roof)
	for side = -1, 1, 2 do
		kit.tower(f, b * CF.new(side * (W / 2 - 4), 0, -L / 2 + 4), 16 * s, 110 * s, o.stone, o.roof, 60 * s)
		for bb = -2, 2 do
			ctx.part("WedgePart", kit.V3.new(4, 30 * s, 10), b * CF.new(side * (W / 2 + 5), 15 * s, bb * L * 0.16) * CF.Angles(0, side * math.pi / 2, 0), ctx.shade(o.stone, 0.85), f)
		end
	end
	local rose = kit.neon(f, b * CF.new(0, H * 0.72, -L / 2 - 0.4) * CF.Angles(0, 0, math.pi / 4), 13 * s, 13 * s, 0.6, o.glass or ctx.rgb(200, 40, 60))
	rose.Name = "RoseWindow"
	kit.block(f, b, 0, 0, -L / 2 - 0.3, 10 * s, 22 * s, 1, ctx.rgb(60, 40, 34), kit.E.Material.Wood)
	for side = -1, 1, 2 do
		for wdw = -2, 2 do
			kit.neon(f, b * CF.new(side * (W / 2 + 0.3), H * 0.5, wdw * L * 0.16 + L * 0.08), 0.4, 14 * s, 5 * s, o.glass or ctx.rgb(200, 40, 60))
		end
	end
	return L * 0.6 + 16
end

-- a walled manor with a tower and a garden: one of Vessina's Ten Houses, a Titan House...
function POI.manor(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local s = o.scale or 1
	local gw, gd = 64 * s, 70 * s
	local lawn = kit.block(f, cf, 0, -0.5, 0, gw, 1, gd, o.lawn or ctx.rgb(70, 100, 60), kit.E.Material.Grass)
	lawn.CastShadow = false
	for side = 0, 3 do
		local q = cf * CF.Angles(0, side * math.pi / 2, 0)
		local half = (side % 2 == 0) and gd / 2 or gw / 2
		local len = (side % 2 == 0) and gw or gd
		if side == 0 then
			for g = -1, 1, 2 do
				kit.block(f, q, g * (len / 4 + 4), 0, -half, len / 2 - 8, 6, 2, ctx.shade(o.stone, 0.8))
			end
			for g = -1, 1, 2 do
				kit.block(f, q, g * 6, 0, -half, 3, 10, 3, ctx.shade(o.stone, 0.75))
				kit.neon(f, q * CF.new(g * 6, 11, -half), 1.4, 1.6, 1.4, o.lanternCol or ctx.rgb(255, 80, 90))
			end
			for bar = -2, 2 do
				kit.block(f, q, bar * 2, 0, -half, 0.4, 8, 0.4, ctx.rgb(30, 28, 30), kit.E.Material.Metal)
			end
		else
			kit.block(f, q, 0, 0, -half, len, 6, 2, ctx.shade(o.stone, 0.8))
		end
	end
	local hcf = cf * CF.new(0, 0, 10 * s)
	ctx.towns.house(ctx, f, hcf, { w = 30 * s, d = 26 * s, h = 14 * s, storeys = 2, roofH = 18 * s, wall = o.stone, roof = o.roof,
		trim = o.trim or ctx.rgb(30, 26, 30), window = o.windowCol or ctx.rgb(200, 50, 60), lit = true, chimney = true })
	kit.tower(f, hcf * CF.new(15 * s, 0, 8 * s), 9 * s, 60 * s + R(ctx) * 16, ctx.shade(o.stone, 0.9), o.roof, 26 * s)
	-- hedges and a path
	local path = kit.block(f, cf, 0, -0.2, -gd / 4, 6, 0.6, gd / 2, o.pave)
	path.CastShadow = false
	for side = -1, 1, 2 do
		for hh = 0, 2 do
			kit.block(f, cf, side * 10, 0, -gd / 2 + 8 + hh * 9, 4, 3.5, 7, ctx.rgb(44, 84, 48))
		end
	end
	if o.crest then
		kit.banner(f, cf * CF.new(-gw / 2 + 4, 0, -gd / 2 + 4), 20, o.crest)
	end
	return math.max(gw, gd) * 0.62
end

function POI.quay(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local s = o.size or 60
	for wh = -1, 1 do
		local q = cf * CF.new(wh * 32, 0, 14)
		kit.block(f, q, 0, 0, 0, 26, 18, 30, ctx.shade(o.stone, 0.95 + wh * 0.04))
		kit.gable(f, q * CF.new(0, 18, 0), 26, 30, 10, o.roof)
		kit.block(f, q, 0, 0, -15.3, 10, 12, 0.6, ctx.rgb(70, 50, 36), kit.E.Material.Wood)
	end
	for b = 0, 11 do
		local x, z = -s + 8 + (b % 6) * 4.2, -10 - math.floor(b / 6) * 4.2
		kit.barrel(f, cf * CF.new(x, 0, z), o.barrelCol)
		if b % 3 == 0 then
			kit.barrel(f, cf * CF.new(x + 2, 3.4, z), o.barrelCol)
		end
	end
	-- a crane
	local cr = cf * CF.new(s - 14, 0, -14)
	kit.block(f, cr, 0, 0, 0, 2.4, 30, 2.4, ctx.rgb(100, 76, 54), kit.E.Material.Wood)
	kit.block(f, cr, 0, 28, -8, 1.6, 1.6, 20, ctx.rgb(100, 76, 54), kit.E.Material.Wood)
	kit.block(f, cr, 0, 14, -17, 0.3, 14, 0.3, ctx.rgb(60, 56, 52))
	kit.crate(f, cr * CF.new(0, 11, -17), 4)
	for c = 0, 4 do
		kit.crate(f, cf * CF.new(10 + c * 4, 0, -12) * CF.Angles(0, c * 0.4, 0), 3)
	end
	return s + 10
end

function POI.theatre(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local r = o.size or 60
	local p = cf.Position
	kit.plaza(f, p.X, p.Y, p.Z, r + 6, o.pave)
	for a = 0, 14 do -- a horseshoe of stacked boxes and arches
		local ang = math.pi * 0.15 + a / 14 * math.pi * 1.7
		local q = cf * CF.Angles(0, ang, 0)
		local seg = r * 1.7 * math.pi / 15
		kit.block(f, q, 0, 0, r, seg, 34, 10, o.stone)
		kit.block(f, q, 0, 34, r, seg + 0.6, 4, 11, ctx.shade(o.stone, 0.88))
		kit.neon(f, q * CF.new(0, 22, r - 5.2), seg * 0.4, 8, 0.4, o.glass or ctx.rgb(255, 200, 140))
	end
	-- stage house at the open end
	local st = cf * CF.new(0, 0, -r + 6)
	kit.block(f, st, 0, 0, 0, r * 1.1, 40, 16, ctx.shade(o.stone, 1.05))
	kit.gable(f, st * CF.new(0, 40, 0), r * 1.1, 16, 12, o.roof)
	kit.block(f, st, 0, 0, 10, r * 0.8, 4, 8, ctx.rgb(110, 70, 50), kit.E.Material.Wood)
	local curtain = kit.block(f, st, 0, 4, 8.2, r * 0.7, 20, 0.6, o.accent, kit.E.Material.Fabric)
	curtain.Name = "Curtain"
	-- a cupola on a drum over the stage house's ridge (the dome used to hang in mid-air over
	-- the open auditorium, touching nothing)
	local ridge = st * CF.new(0, 52, 0)
	kit.disc(f, ridge.X, ridge.Y + 5, ridge.Z, 16, 10, ctx.shade(o.stone, 0.95))
	kit.ball(f, ridge * CF.new(0, 5, 0), 15, o.roof)
	return r + 14
end

function POI.citadel(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local s = o.scale or 1
	local w = 90 * s
	for side = 0, 3 do
		local q = cf * CF.Angles(0, side * math.pi / 2, 0)
		kit.block(f, q, 0, 0, w / 2, w, 24 * s, 6, ctx.shade(o.stone, 0.94))
		kit.tower(f, q * CF.new(w / 2, 0, w / 2), 16 * s, 48 * s, o.stone, o.roof, 22 * s)
	end
	kit.block(f, cf, 0, 0, 0, w * 0.55, 60 * s, w * 0.55, o.stone)
	kit.block(f, cf, 0, 60 * s, 0, w * 0.4, 26 * s, w * 0.4, ctx.shade(o.stone, 0.95))
	kit.spire(f, cf * CF.new(0, 86 * s, 0), w * 0.42, 34 * s, o.roof)
	kit.block(f, cf, 0, 0, -w / 2, 16, 18, 8, ctx.rgb(60, 44, 34), kit.E.Material.Wood)
	for b = -1, 1, 2 do
		kit.banner(f, cf * CF.new(b * 14, 0, -w / 2 - 6), 26, o.accent)
	end
	return w * 0.72 + 6
end

function POI.statue(kit, f, cf, o)
	local p = cf.Position
	kit.plaza(f, p.X, p.Y, p.Z, o.size or 26, o.pave)
	kit.statue(f, cf, o.scale or 2.2, o.statueCol or o.stone, o.pose or "sword")
	for a = 0, 3 do
		local q = cf * kit.CF.Angles(0, a * math.pi / 2 + math.pi / 4, 0) * kit.CF.new(0, 0, -(o.size or 26) + 4)
		kit.lamp(f, q.X, p.Y, q.Z, o.glass)
	end
	return (o.size or 26) + 4
end

function POI.forge(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	kit.block(f, cf, 0, 0, 6, 50, 18, 34, ctx.shade(o.stone, 0.8))
	kit.gable(f, cf * CF.new(0, 18, 6), 50, 34, 10, ctx.rgb(70, 62, 60))
	for c = -1, 1, 2 do
		kit.block(f, cf, c * 16, 18, 14, 6, 26, 6, ctx.rgb(90, 80, 76))
		kit.neon(f, cf * CF.new(c * 16, 45, 14), 4, 1, 4, ctx.rgb(255, 120, 40))
	end
	-- open front with glowing furnaces and anvils
	for c = -1, 1 do
		local g = kit.neon(f, cf * CF.new(c * 14, 3, -11.5), 6, 5, 1, ctx.rgb(255, 120, 40))
		if c == 0 then
			local l = ctx.Instance.new("PointLight")
			l.Color, l.Range, l.Brightness = ctx.rgb(255, 140, 60), 30, 2
			l.Parent = g
		end
		kit.block(f, cf, c * 14, 0, -20, 3, 2.6, 1.6, ctx.rgb(60, 60, 64), kit.E.Material.Metal)
		kit.block(f, cf, c * 14, 2.6, -20, 4.6, 1.2, 2, ctx.rgb(70, 70, 76), kit.E.Material.Metal)
	end
	return 40
end

-- a tall tower with a crown: bells, an observatory dome, or a lightning crown
function POI.belltower(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local h = o.height or 90
	kit.block(f, cf, 0, 0, 0, 22, h, 22, o.stone)
	kit.block(f, cf, 0, h, 0, 26, 3, 26, ctx.shade(o.stone, 0.9))
	for c = -1, 1, 2 do
		for d = -1, 1, 2 do
			kit.block(f, cf, c * 10, h + 3, d * 10, 4, 16, 4, o.stone)
		end
	end
	local top = cf * CF.new(0, h + 19, 0)
	kit.block(f, top, 0, 0, 0, 26, 3, 26, ctx.shade(o.stone, 0.9))
	if o.crown == "dome" then
		kit.ball(f, top * CF.new(0, 8, 0), 24, o.gold or ctx.rgb(200, 210, 230), kit.E.Material.Metal)
		kit.block(f, top * CF.new(0, 14, 0) * CF.Angles(0.5, 0, 0), 0, 0, 0, 3, 3, 22, ctx.rgb(150, 140, 110), kit.E.Material.Metal)
	elseif o.crown == "lightning" then
		kit.spire(f, top * CF.new(0, 3, 0), 26, 30, o.roof)
		for b = 0, 3 do
			local bolt = kit.neon(f, top * CF.Angles(0, b * math.pi / 2, 0) * CF.new(0, 46 + b * 6, 0) * CF.Angles(0.4, 0, 0.3), 1.6, 26, 1.6, ctx.rgb(196, 224, 255))
			bolt.CanCollide = false
		end
	else
		kit.spire(f, top * CF.new(0, 3, 0), 26, 26, o.roof)
		for b = -1, 1, 2 do
			kit.cyl(f, cf * CF.new(b * 4, h + 10, 0) * CF.Angles(0, 0, math.pi / 2), 6, 6, o.gold or ctx.rgb(196, 160, 80), kit.E.Material.Metal)
		end
	end
	kit.block(f, cf, 0, 0, -11.3, 8, 14, 1, ctx.rgb(60, 44, 34), kit.E.Material.Wood)
	return 24
end

function POI.docks(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local wood = ctx.rgb(120, 92, 66)
	local y0 = -(o.dropToWater or 3)
	for pier = -1, 1 do
		local q = cf * CF.new(pier * 50, 0, 0)
		kit.block(f, q, 0, y0 + 1.4, -60, 12, 1.2, 120, wood, kit.E.Material.WoodPlanks)
		for post = 0, 7 do
			for s = -1, 1, 2 do
				kit.block(f, q, s * 6, y0 - 8, -post * 16 - 4, 1.4, 11, 1.4, ctx.shade(wood, 0.8))
			end
		end
		if pier ~= 0 then -- a moored ship beside each outer pier
			local ship = q * CF.new(pier * 20, y0, -70)
			local hull = o.hull or ctx.rgb(96, 70, 50)
			kit.block(f, ship, 0, -3, 0, 14, 8, 50, hull)
			kit.block(f, ship, 0, 5, 0, 15, 1.2, 50, ctx.shade(hull, 1.15))
			ctx.part("WedgePart", kit.V3.new(14, 8, 12), ship * CF.new(0, 1, -31) * CF.Angles(0, math.pi, 0), hull, f)
			kit.block(f, ship, 0, 6, 4, 1.2, 40, 1.2, ctx.rgb(90, 80, 70))
			local sail = kit.block(f, ship, 0, 18, 4.6, 20, 18, 0.4, o.sail or ctx.rgb(230, 226, 210), kit.E.Material.Fabric)
			sail.CastShadow = false
			if o.harpoons then
				kit.block(f, ship * CF.new(0, 7, -26) * CF.Angles(-0.4, 0, 0), 0, 0, 0, 1, 1, 14, ctx.rgb(170, 170, 176), kit.E.Material.Metal)
			end
		end
	end
	for c = 0, 5 do
		kit.crate(f, cf * CF.new(-30 + c * 12, 0, 8) * CF.Angles(0, c, 0), 3)
	end
	return 80
end

function POI.dome(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local s = o.scale or 1
	local p = cf.Position
	kit.disc(f, p.X, p.Y + 6, p.Z, 120 * s, 6, o.stone)
	kit.steps(f, cf * CF.new(0, 0, -60 * s), 30, 4, 1.5, 3, o.stone)
	local d = kit.ball(f, cf * CF.new(0, 14, 0), 84 * s, o.glass or ctx.rgb(70, 186, 168), kit.E.Material.Glass)
	d.Transparency = 0.3
	for a = 0, 7 do
		local q = cf * CF.Angles(0, a * math.pi / 4, 0) * CF.new(0, 6, -54 * s)
		local h = 60 + (a % 2) * 30
		kit.block(f, q, 0, 0, 0, 6, h, 6, ctx.shade(o.stone, 1.05))
		kit.neon(f, q * CF.new(0, h + 6, 0) * CF.Angles(0, math.pi / 4, 0), 3, 10, 3, o.gold or ctx.rgb(150, 255, 214))
	end
	return 66 * s
end

function POI.shrine(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local p = cf.Position
	kit.plaza(f, p.X, p.Y, p.Z, 30, o.pave)
	for a = 0, 7 do
		local q = cf * CF.Angles(0, a * math.pi / 4, 0) * CF.new(0, 0, -22)
		kit.column(f, q, 18, 2.6, o.stone)
	end
	kit.disc(f, p.X, p.Y + 19.5, p.Z, 50, 1.5, ctx.shade(o.stone, 0.92))
	kit.tree(f, p.X, p.Y + 0.2, p.Z, 2.6, o.tree or "oak", 17)
	kit.neon(f, cf * CF.new(0, 1.5, -10), 4, 1, 4, o.glass or ctx.rgb(140, 255, 180))
	return 34
end

-- a great door carved into a cliff face (cf faces out of the cliff)
function POI.sealeddoor(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	kit.block(f, cf, 0, 0, 3, 70, 60, 4, ctx.shade(o.stone, 0.8))
	kit.block(f, cf, 0, 0, 0, 40, 46, 4, ctx.shade(o.stone, 0.65))
	kit.block(f, cf, 0, 0, -1, 1, 46, 3, ctx.rgb(40, 36, 34))
	for r = 0, 5 do
		kit.neon(f, cf * CF.new(-15 + r * 6, 30 + (r % 2) * 6, -2.2), 2, 3, 0.3, ctx.rgb(120, 170, 255)).Transparency = 0.4
	end
	for s = -1, 1, 2 do
		kit.statue(f, cf * CF.new(s * 30, 0, -6), 2, ctx.shade(o.stone, 0.9), "sword")
	end
	kit.block(f, cf, 0, 0, -12, 46, 1, 18, ctx.shade(o.stone, 0.75))
	return 36
end

function POI.arch(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local gold = o.gold or ctx.rgb(226, 188, 84)
	for s = -1, 1, 2 do
		kit.block(f, cf, s * 18, 0, 0, 8, 40, 8, gold, kit.E.Material.Metal)
	end
	kit.block(f, cf, 0, 40, 0, 46, 8, 9, gold, kit.E.Material.Metal)
	kit.neon(f, cf * CF.new(0, 50, 0) * CF.Angles(0, 0, math.pi / 4), 6, 6, 2, ctx.rgb(255, 230, 150))
	return 26
end

function POI.ribway(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local bone = o.bone or ctx.rgb(232, 226, 208)
	local n = o.count or 8
	for k = 0, n - 1 do
		local q = cf * CF.new(0, 0, -k * 22)
		-- each rib is a chain of bones along a quarter ellipse, every bone running from one
		-- point of the curve to the next so the chain is unbroken (the old bones were placed
		-- side by side and left gaps), tapering towards the tip
		for s = -1, 1, 2 do
			local function at(a)
				return q * kit.V3.new(s * math.cos(a) * 30, math.sin(a) * 48 - 1, 0)
			end
			for seg = 0, 5 do
				local a0, a1 = seg / 6 * math.pi * 0.45, (seg + 1) / 6 * math.pi * 0.45
				local p0, p1 = at(a0), at(a1)
				local w = 4.4 - seg * 0.35
				kit.box(f, ctx.lookAt((p0 + p1) / 2, p1), w, w, (p1 - p0).Magnitude + w * 0.8, bone)
			end
		end
	end
	return 30
end

function POI.skull(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local bone = o.bone or ctx.rgb(228, 220, 200)
	local p = cf.Position
	kit.plaza(f, p.X, p.Y, p.Z, 54, o.pave)
	local h = cf * CF.new(0, 0, 10) * CF.Angles(-0.15, 0, 0)
	kit.block(f, h, 0, 0, 0, 40, 30, 50, bone)
	kit.block(f, h, 0, 22, 6, 34, 16, 40, ctx.shade(bone, 0.95))
	for s = -1, 1, 2 do
		kit.block(f, h, s * 11, 14, -25.5, 10, 9, 2, ctx.rgb(30, 30, 34))
	end
	kit.block(f, h, 0, -4, -18, 36, 6, 28, ctx.shade(bone, 0.92))
	for t = -3, 3 do
		ctx.part("WedgePart", kit.V3.new(3, 8, 3), h * CF.new(t * 5, 0, -26), ctx.rgb(244, 240, 226), f)
	end
	return 56
end

function POI.statuering(kit, f, cf, o)
	local p = cf.Position
	local r = o.size or 70
	kit.plaza(f, p.X, p.Y, p.Z, r, o.pave)
	local n = o.count or 24
	for a = 0, n - 1 do
		local q = cf * kit.CF.Angles(0, a / n * math.pi * 2, 0) * kit.CF.new(0, 0, -(r - 8)) * kit.CF.Angles(0, math.pi, 0)
		kit.statue(f, q, 1 + (a % 3) * 0.2, o.statueCol or o.stone, (a % 2 == 0) and "raise" or "sword")
	end
	return r
end

function POI.spire(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local h0 = 0
	local glass = ctx.rgb(22, 20, 30)
	for k = 0, 7 do
		local w, h = 80 - k * 9, 100 - k * 9
		local p = kit.block(f, cf * CF.Angles(0, k * 0.4, 0), 0, h0 - 2, 0, w, h, w, glass, kit.E.Material.Glass)
		p.Reflectance = 0.15
		h0 += h - 4
	end
	kit.neon(f, cf * CF.new(0, h0 + 22, 0), 8, 44, 8, o.glass or ctx.rgb(150, 90, 255))
	return 60
end

function POI.stilts(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local wood = ctx.rgb(110, 90, 64)
	local n = o.count or 8
	for k = 0, n - 1 do
		local a = k / n * math.pi * 2
		local q = cf * CF.Angles(0, a, 0) * CF.new(0, 0, -34)
		for c = -1, 1, 2 do
			for d = -1, 1, 2 do
				kit.block(f, q, c * 6, -6, d * 5, 1.2, 14, 1.2, ctx.shade(wood, 0.8))
			end
		end
		ctx.towns.house(ctx, f, q * CF.new(0, 6, 0), { w = 14, d = 12, h = 8, roofH = 7, wall = ctx.rgb(120, 104, 80), roof = ctx.rgb(70, 92, 60),
			trim = wood, window = ctx.rgb(255, 210, 140), lit = k % 2 == 0 })
		kit.block(f, cf * CF.Angles(0, a, 0), 0, 5.4, -17, 3.5, 0.6, 22, wood, kit.E.Material.WoodPlanks)
	end
	kit.disc(f, cf.Position.X, cf.Position.Y + 6, cf.Position.Z, 22, 0.8, wood, kit.E.Material.WoodPlanks)
	return 46
end

function POI.greenhouse(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	kit.block(f, cf, 0, 0, 0, 70, 2, 44, ctx.shade(o.stone, 0.9))
	local g = kit.block(f, cf, 0, 2, 0, 66, 22, 40, ctx.rgb(170, 230, 210), kit.E.Material.Glass)
	g.Transparency = 0.45
	g.CanCollide = false
	for c = -3, 3 do
		kit.block(f, cf, c * 11, 2, 0, 0.8, 24, 41, ctx.shade(o.stone, 1.05))
	end
	kit.gable(f, cf * CF.new(0, 24, 0) * CF.Angles(0, math.pi / 2, 0), 40, 66, 10, ctx.rgb(150, 220, 200))
	for t = -2, 2 do
		kit.tree(f, cf.Position.X + t * 11, cf.Position.Y + 2, cf.Position.Z + (t % 2) * 8 - 4, 0.9, t % 2 == 0 and "jungle" or "bloom", t + 40)
	end
	return 46
end

-- a round stone cistern with a well-house roof
function POI.cistern(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local r = o.size or 30
	local p = cf.Position
	kit.plaza(f, p.X, p.Y, p.Z, r + 4, o.pave)
	kit.disc(f, p.X, p.Y + 3, p.Z, r * 1.5, 3, ctx.shade(o.stone, 0.9))
	local w = kit.disc(f, p.X, p.Y + 3.2, p.Z, r * 1.36, 0.6, ctx.rgb(70, 130, 150), kit.E.Material.Glass)
	w.Transparency = 0.2
	for a = 0, 7 do
		local q = cf * CF.Angles(0, a * math.pi / 4, 0)
		kit.column(f, q * CF.new(0, 3, -r * 0.7), 14, 2.4, o.stone)
	end
	kit.disc(f, p.X, p.Y + 19, p.Z, r * 1.5, 2, ctx.shade(o.stone, 0.85))
	kit.ball(f, CF.new(p.X, p.Y + 20, p.Z), r * 0.9, o.roof)
	return r + 4
end

-- a stepped temple: four shrinking tiers, a stair up the front and a shrine on top
function POI.ziggurat(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local s = o.size or 46
	local y = 0
	for t = 0, 3 do
		local w = s * 2 - t * s * 0.36
		kit.block(f, cf, 0, y, 0, w, 8, w, ctx.shade(o.stone, 0.88 + t * 0.04))
		for c = 0, 3 do
			local q = cf * CF.Angles(0, c * math.pi / 2 + math.pi / 4, 0)
			kit.block(f, q, 0, y + 8, w * 0.69, 3, 3, 3, o.gold)
		end
		y += 8
	end
	kit.steps(f, cf * CF.new(0, 0, -s), s * 0.5, 16, 2, 2.2, ctx.shade(o.stone, 1.05))
	local top = cf * CF.new(0, y, 0)
	kit.block(f, top, 0, 0, 0, s * 0.6, 14, s * 0.6, o.stone)
	kit.spire(f, top * CF.new(0, 14, 0), s * 0.6 + 2, 12, o.gold)
	kit.neon(f, top * CF.new(0, 7, -s * 0.3 - 0.3), 6, 9, 0.4, ctx.rgb(255, 210, 120))
	for b = -1, 1, 2 do
		kit.banner(f, cf * CF.new(b * s * 0.36, 0, -s - 6), 24, o.accent)
	end
	return s * 1.05 + 6
end

-- a bathhouse: a ring of small domes round a big one
function POI.domes(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local r = o.size or 30
	local p = cf.Position
	kit.plaza(f, p.X, p.Y, p.Z, r + 6, o.pave)
	kit.block(f, cf, 0, 0, 0, r * 0.9, 12, r * 0.9, o.stone)
	kit.ball(f, cf * CF.new(0, 12, 0), r * 0.9, ctx.rgb(236, 236, 232))
	for a = 0, 4 do
		local q = cf * CF.Angles(0, a / 5 * math.pi * 2, 0) * CF.new(0, 0, -r * 0.75)
		kit.block(f, q, 0, 0, 0, 12, 8, 12, o.stone)
		kit.ball(f, q * CF.new(0, 8, 0), 12, ctx.rgb(226, 228, 226))
	end
	return r + 6
end

function POI.palace(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	local s = o.scale or 1
	local W = 110 * s
	kit.block(f, cf, 0, 0, 0, W + 24, 4, W + 24, ctx.shade(o.stone, 0.86))
	kit.steps(f, cf * CF.new(0, 0, -(W + 24) / 2), 40, 3, 1.33, 3, o.stone)
	local b = cf * CF.new(0, 4, 0)
	-- four wings round a courtyard
	for side = 0, 3 do
		local q = b * CF.Angles(0, side * math.pi / 2, 0)
		kit.block(f, q, 0, 0, W / 2 - 12, W, 30 * s, 24, o.stone)
		kit.gable(f, q * CF.new(0, 30 * s, W / 2 - 12), W, 24, 12, o.roof)
		for wdw = -3, 3 do
			kit.neon(f, q * CF.new(wdw * W / 8, 18 * s, W / 2 + 0.4), 3, 6, 0.4, o.windowCol or ctx.rgb(255, 214, 150))
		end
		kit.tower(f, q * CF.new(W / 2, 0, W / 2), 18 * s, 56 * s, o.stone, o.roof, 26 * s)
	end
	kit.block(f, b, 0, 0, -W / 2 + 0.2, 14, 20, 2, ctx.rgb(60, 44, 34), kit.E.Material.Wood)
	-- the keep rises out of the courtyard
	kit.block(f, b, 0, 0, 0, W * 0.36, 64 * s, W * 0.36, ctx.shade(o.stone, 1.04))
	kit.spire(f, b * CF.new(0, 64 * s, 0), W * 0.38, 40 * s, o.roof)
	if o.twin then -- Astorre's two crowns: one dwarven tower, one human
		kit.tower(f, b * CF.new(-W * 0.18, 0, W * 0.18), 16, 100 * s, ctx.rgb(120, 116, 112), nil)
		kit.tower(f, b * CF.new(W * 0.18, 0, W * 0.18), 14, 110 * s, ctx.rgb(230, 226, 214), o.roof, 34)
	end
	for g = -1, 1, 2 do
		kit.banner(f, cf * CF.new(g * 20, 4, -W / 2 - 14), 26, o.accent)
	end
	return W * 0.72 + 10
end

function POI.contracthall(kit, f, cf, o)
	-- a severe hall of black stone with a violet light over the door
	local ctx, CF = kit.ctx, kit.CF
	kit.block(f, cf, 0, 0, 0, 60, 40, 44, o.stone)
	kit.block(f, cf, 0, 40, 0, 46, 14, 34, ctx.shade(o.stone, 1.1))
	kit.spire(f, cf * CF.new(0, 54, 0), 34, 30, o.roof)
	kit.block(f, cf, 0, 0, -22.4, 12, 22, 1, ctx.rgb(30, 26, 34))
	kit.neon(f, cf * CF.new(0, 28, -22.6) * CF.Angles(0, 0, math.pi / 4), 8, 8, 0.4, o.glass or ctx.rgb(170, 110, 255))
	for s = -1, 1, 2 do
		kit.statue(f, cf * CF.new(s * 20, 0, -30), 1.4, ctx.shade(o.stone, 1.4), "raise")
	end
	return 40
end

function POI.feystair(kit, f, cf, o)
	local ctx, CF = kit.ctx, kit.CF
	kit.block(f, cf, 0, -0.3, 0, 26, 0.8, 26, ctx.rgb(90, 84, 80), kit.E.Material.Slate)
	for st = 0, 5 do
		kit.block(f, cf, 0, -0.6 - st * 1.2, -6 + st * 2.4, 8, 0.6, 2.6, ctx.rgb(70, 66, 64))
	end
	for s = -1, 1, 2 do
		kit.block(f, cf, s * 5.5, 0, 0, 1.5, 9, 14, ctx.rgb(110, 104, 96))
	end
	kit.block(f, cf, 0, 9, 0, 12.5, 1.5, 3, ctx.rgb(110, 104, 96))
	for m = 0, 9 do
		local q = cf * CF.new((R(ctx) - 0.5) * 20, 1 + R(ctx) * 10, (R(ctx) - 0.5) * 20)
		local w = kit.neon(f, q, 0.7, 0.7, 0.7, pick(ctx, { ctx.rgb(160, 255, 220), ctx.rgb(220, 160, 255), ctx.rgb(255, 230, 150) }))
		w.CanCollide = false
	end
	local b = kit.neon(f, cf * CF.new(0, -4, 6), 7, 6, 0.4, ctx.rgb(170, 120, 255))
	b.Transparency = 0.3
	return 18
end

---------------------------------------------------------------- house styles
local HSTYLE = {
	uptown = { walls = { { 232, 230, 222 }, { 214, 218, 216 }, { 240, 236, 226 } }, roofs = { { 70, 90, 104 }, { 96, 120, 126 }, { 60, 74, 90 } },
		trim = { 110, 120, 126 }, size = { 13, 18, 14, 20, 12, 14 }, storeys = 0.6, timber = 0, lit = 0.3 },
	sangrata = { walls = { { 214, 186, 150 }, { 200, 170, 136 }, { 224, 200, 166 }, { 190, 150, 120 } }, roofs = { { 176, 84, 56 }, { 156, 70, 50 }, { 190, 100, 64 }, { 130, 40, 44 } },
		trim = { 110, 70, 50 }, size = { 10, 15, 12, 17, 12, 14 }, storeys = 0.65, timber = 0.15, lit = 0.4 },
	cream = { walls = { { 226, 214, 190 }, { 214, 200, 176 }, { 236, 226, 204 } }, roofs = { { 70, 84, 120 }, { 84, 96, 130 }, { 150, 80, 60 } },
		trim = { 90, 70, 52 }, size = { 12, 18, 14, 20, 12, 14 }, storeys = 0.6, timber = 0.3, lit = 0.25 },
	narrows = { walls = { { 120, 104, 92 }, { 100, 90, 84 }, { 132, 116, 100 } }, roofs = { { 60, 56, 60 }, { 74, 62, 56 } },
		trim = { 50, 40, 34 }, size = { 10, 13, 12, 16, 12, 14 }, storeys = 0.75, timber = 0.5, lit = 0.45 },
	gothic = { walls = { { 84, 72, 82 }, { 70, 62, 72 }, { 96, 84, 92 } }, roofs = { { 120, 26, 40 }, { 90, 22, 34 }, { 60, 40, 56 } },
		trim = { 30, 26, 30 }, size = { 12, 16, 14, 20, 12, 16 }, storeys = 0.8, timber = 0, lit = 0.5, window = { 200, 50, 60 } },
	vintner = { walls = { { 176, 136, 112 }, { 156, 116, 100 }, { 190, 150, 120 } }, roofs = { { 120, 40, 46 }, { 140, 60, 50 } },
		trim = { 80, 50, 40 }, size = { 12, 18, 14, 22, 12, 14 }, storeys = 0.4, timber = 0.4, lit = 0.3 },
	fortress = { walls = { { 226, 218, 198 }, { 214, 206, 186 }, { 236, 230, 214 } }, roofs = { { 170, 140, 70 }, { 150, 124, 64 }, { 90, 100, 130 } },
		trim = { 120, 100, 70 }, size = { 12, 16, 14, 20, 12, 14 }, storeys = 0.5, timber = 0, lit = 0.25 },
	refuge = { walls = { { 200, 170, 140 }, { 150, 170, 190 }, { 190, 200, 160 }, { 210, 180, 190 } }, roofs = { { 150, 90, 56 }, { 80, 110, 90 }, { 120, 80, 120 } },
		trim = { 90, 70, 52 }, size = { 10, 15, 12, 16, 12, 14 }, storeys = 0.5, timber = 0.4, lit = 0.35 },
	dwarf = { walls = { { 120, 116, 112 }, { 104, 100, 98 }, { 132, 126, 120 } }, roofs = { { 70, 80, 110 }, { 84, 86, 96 } },
		trim = { 70, 66, 62 }, size = { 14, 20, 14, 20, 12, 14 }, storeys = 0.25, timber = 0, lit = 0.35, roofMul = 0.3 },
	plains = { walls = { { 196, 176, 146 }, { 206, 190, 160 }, { 186, 166, 136 } }, roofs = { { 150, 90, 56 }, { 110, 70, 52 }, { 70, 80, 110 } },
		trim = { 80, 60, 44 }, size = { 12, 17, 13, 18, 12, 14 }, storeys = 0.45, timber = 0.5, lit = 0.25 },
	elven = { walls = { { 238, 240, 232 }, { 226, 234, 226 }, { 244, 244, 236 } }, roofs = { { 70, 150, 112 }, { 60, 130, 120 }, { 90, 160, 140 } },
		trim = { 150, 190, 170 }, size = { 12, 16, 12, 18, 12, 14 }, storeys = 0.5, timber = 0, lit = 0.3, roofMul = 0.7 },
	swamp = { walls = { { 120, 104, 80 }, { 100, 92, 72 } }, roofs = { { 70, 92, 60 }, { 86, 80, 56 } }, trim = { 70, 56, 40 },
		size = { 10, 13, 11, 14, 12, 14 }, storeys = 0, timber = 0.3, lit = 0.4 },
	bones = { walls = { { 134, 124, 112 }, { 118, 112, 104 }, { 146, 136, 124 } }, roofs = { { 66, 78, 92 }, { 84, 90, 100 } },
		trim = { 220, 214, 196 }, size = { 11, 16, 13, 18, 12, 14 }, storeys = 0.5, timber = 0.6, lit = 0.35 },
	storm = { walls = { { 86, 88, 104 }, { 74, 76, 92 }, { 98, 100, 114 } }, roofs = { { 40, 42, 56 }, { 56, 58, 74 } },
		trim = { 50, 52, 64 }, size = { 11, 15, 12, 17, 12, 14 }, storeys = 0.6, timber = 0, lit = 0.55, window = { 180, 210, 255 } },
	obsidian = { walls = { { 40, 38, 48 }, { 52, 48, 60 } }, roofs = { { 80, 50, 120 }, { 60, 40, 90 } }, trim = { 120, 90, 170 },
		size = { 12, 16, 12, 18, 12, 16 }, storeys = 0.7, timber = 0, lit = 0.6, window = { 170, 110, 255 } },
	living = { walls = { { 160, 146, 140 }, { 176, 164, 160 }, { 146, 140, 150 } }, roofs = { { 90, 70, 110 }, { 110, 90, 80 } },
		trim = { 80, 66, 76 }, size = { 10, 14, 12, 16, 12, 14 }, storeys = 0.4, timber = 0.4, lit = 0.35 },
	medical = { walls = { { 226, 226, 230 }, { 214, 220, 222 } }, roofs = { { 70, 120, 110 }, { 60, 100, 96 } }, trim = { 120, 160, 150 },
		size = { 16, 22, 16, 22, 12, 14 }, storeys = 0.7, timber = 0, lit = 0.5, window = { 160, 255, 200 } },
}

---------------------------------------------------------------- the eight cities
-- Angles: 0 = east (+X), pi/2 = south (+Z), -pi/2 = north. r is a fraction of the radius.
-- A point of interest faces the middle of the city unless it gives `yaw` (the way its front faces).
local PI = math.pi
local SPECS = {}
Cities.SPECS = SPECS
Cities.ORDER = { "Auramvale", "Vessina Sangrata", "Lumengard", "Astorre City", "Arrendell", "Siren's End", "StormWall", "The City of Kairos" }

---------------------------------------------------------------- drawn cities
-- Auramvale and Vessina Sangrata follow the owner's Dungeondraft battlemaps. Their specs are written in
-- battlemap pixels (map.cx/cy is the middle, map.s studs per pixel, image up = north) and drawn() turns
-- them into local studs: an outline wall, gates with an inward direction, streets, rivers and canals.
local function distSeg(px, pz, ax, az, bx, bz)
	local dx, dz = bx - ax, bz - az
	local l2 = dx * dx + dz * dz
	local t = l2 > 0 and math.clamp(((px - ax) * dx + (pz - az) * dz) / l2, 0, 1) or 0
	local qx, qz = ax + dx * t - px, az + dz * t - pz
	return math.sqrt(qx * qx + qz * qz)
end
local function distLine(px, pz, pts, closed)
	local best = math.huge
	local n = #pts
	for i = 1, closed and n or n - 1 do
		local a, b = pts[i], pts[i % n + 1]
		local d = distSeg(px, pz, a[1], a[2], b[1], b[2])
		if d < best then
			best = d
		end
	end
	return best
end
local function pip(px, pz, poly)
	local inside = false
	local j = #poly
	for i = 1, #poly do
		local xi, zi, xj, zj = poly[i][1], poly[i][2], poly[j][1], poly[j][2]
		if (zi > pz) ~= (zj > pz) and px < (xj - xi) * (pz - zi) / (zj - zi) + xi then
			inside = not inside
		end
		j = i
	end
	return inside
end
-- a polyline moved sideways by d (positive = to the left of the direction of travel, in X/Z)
local function offsetLine(pts, d)
	local out = {}
	for i = 1, #pts do
		local a, b = pts[math.max(1, i - 1)], pts[math.min(#pts, i + 1)]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local l = math.sqrt(dx * dx + dz * dz)
		table.insert(out, { pts[i][1] - dz / l * d, pts[i][2] + dx / l * d })
	end
	return out
end
local function circlePts(cx, cz, r, step)
	local pts = {}
	local n = math.max(16, math.floor(2 * math.pi * r / (step or 24)))
	for k = 0, n do
		local a = k / n * math.pi * 2
		table.insert(pts, { cx + math.cos(a) * r, cz + math.sin(a) * r })
	end
	return pts
end

local function drawn(spec)
	local m = spec.map
	local function M(p)
		return { (p[1] - m.cx) * m.s, (p[2] - m.cy) * m.s }
	end
	local function ML(list)
		local o = {}
		for _, p in ipairs(list) do
			table.insert(o, M(p))
		end
		return o
	end
	spec.drawn = true
	spec.poly = ML(spec.outline)
	spec.gates, spec.gatePts = {}, {}
	for _, g in ipairs(spec.gatesAt) do
		local a, b = M(g[1]), M(g[2])
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local d = math.sqrt(dx * dx + dz * dz)
		table.insert(spec.gatePts, { x = a[1], z = a[2], ix = dx / d, iz = dz / d })
		table.insert(spec.gates, math.atan2(a[2], a[1]))
	end
	spec.streetsL = {}
	for _, s in ipairs(spec.streets or {}) do
		local pts
		if s.circle then
			local c = M(s.circle)
			pts = circlePts(c[1], c[2], s.circle[3] * m.s, 20)
		else
			pts = ML(s.pts)
		end
		table.insert(spec.streetsL, { width = s.w, pts = pts, avenue = s.avenue, col = s.col, trees = s.trees, lift = s.lift or (s.avenue and 0.02 or 0.1), outside = s.outside })
	end
	spec.wallsL = {}
	for _, w in ipairs(spec.innerWalls or {}) do
		table.insert(spec.wallsL, ML(w))
	end
	spec.riversL = {}
	for _, r in ipairs(spec.rivers or {}) do
		local pts = ML(r.pts)
		local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
		for _, p in ipairs(pts) do
			x0, z0, x1, z1 = math.min(x0, p[1]), math.min(z0, p[2]), math.max(x1, p[1]), math.max(z1, p[2])
		end
		local pad = r.hw + 1
		table.insert(spec.riversL, { pts = pts, hw = r.hw, canal = r.canal, paths = r.paths, x0 = x0 - pad, z0 = z0 - pad, x1 = x1 + pad, z1 = z1 + pad })
	end
	spec.poolsL = {}
	for _, p in ipairs(spec.pools or {}) do
		local c = M(p)
		table.insert(spec.poolsL, { x = c[1], z = c[2], rx = p[3] * m.s, rz = p[4] * m.s })
	end
	if #spec.riversL > 0 or #spec.poolsL > 0 then
		spec.water = function(lx, lz)
			for _, p in ipairs(spec.poolsL) do
				if ((lx - p.x) / p.rx) ^ 2 + ((lz - p.z) / p.rz) ^ 2 < 1 then
					return true
				end
			end
			for _, r in ipairs(spec.riversL) do
				if lx > r.x0 and lx < r.x1 and lz > r.z0 and lz < r.z1 and distLine(lx, lz, r.pts) < r.hw then
					return true
				end
			end
			return false
		end
	end
	spec.noLanesL = {}
	for _, b in ipairs(spec.noLanes or {}) do
		local a, c = M({ b[1], b[2] }), M({ b[3], b[4] })
		table.insert(spec.noLanesL, { a[1], a[2], c[1], c[2] })
	end
	for _, p in ipairs(spec.pois) do
		if p.px then
			local q = M({ p.px, p.py })
			p.x, p.z = q[1], q[2]
		end
		if p.face then
			p.faceL = M(p.face)
		end
	end
	for _, d in ipairs(spec.districts or {}) do
		if d.box then
			local a, c = M({ d.box[1], d.box[2] }), M({ d.box[3], d.box[4] })
			d.boxL = { a[1], a[2], c[1], c[2] }
		end
	end
	spec.forestsL = {}
	for _, fz in ipairs(spec.forests or {}) do
		local c = M(fz)
		table.insert(spec.forestsL, { c[1], c[2], fz[3] * m.s })
	end
	return spec
end

local GOLD_ROAD = { 206, 170, 96 }

-- Auramvale, after "Aurumvale.map.png": a walled grid city split by the Watch corridor, with the arena
-- on the east road, the guild hall and market by the crossroads, and the temple quarter in the south.
SPECS["Auramvale"] = drawn({
	map = { cx = 855, cy = 738, s = 1.1 },
	radius = 840, sides = 4, wallH = 34, wall = { 200, 192, 178 }, wallRoof = { 64, 72, 98 }, banner = { 40, 60, 140 },
	stone = { 214, 206, 190 }, roof = { 64, 72, 98 }, accent = { 40, 60, 140 }, gold = { 230, 196, 96 },
	pave = { 178, 168, 150 }, street = { 150, 136, 116 }, inside = { 150, 136, 112 }, backdrop = "orchard", style = "cream",
	outline = {
		{ 450, 137 }, { 620, 100 }, { 780, 73 }, { 960, 66 }, { 1114, 64 }, { 1312, 168 }, { 1350, 260 }, { 1360, 456 },
		{ 1365, 600 }, { 1362, 800 }, { 1305, 840 }, { 1305, 1000 }, { 1302, 1290 }, { 1256, 1365 }, { 1050, 1395 },
		{ 845, 1403 }, { 600, 1390 }, { 408, 1315 }, { 370, 1150 }, { 385, 1000 }, { 395, 840 }, { 385, 800 },
		{ 380, 560 }, { 360, 393 }, { 360, 273 },
	},
	-- gate point, then a point inside the walls it opens towards
	gatesAt = { { { 1362, 490 }, { 1250, 490 } }, { { 845, 1403 }, { 845, 1300 } }, { { 371, 495 }, { 480, 495 } }, { { 830, 71 }, { 830, 180 } } },
	innerWalls = { -- the Watch corridor between the old town and the temple quarter
		{ { 395, 840 }, { 555, 893 }, { 822, 893 } }, { { 882, 893 }, { 1113, 893 }, { 1305, 840 } },
		{ { 385, 1000 }, { 555, 968 }, { 822, 968 } }, { { 882, 968 }, { 1113, 968 }, { 1305, 1000 } },
	},
	streets = {
		{ w = 26, avenue = true, outside = true, col = GOLD_ROAD, trees = true, pts = { { 830, -140 }, { 830, 71 }, { 830, 480 } } },
		{ w = 26, avenue = true, outside = true, col = GOLD_ROAD, trees = true, pts = { { 830, 492 }, { 838, 700 }, { 845, 893 }, { 845, 1403 }, { 850, 1620 } } },
		{ w = 26, avenue = true, outside = true, col = GOLD_ROAD, pts = { { 80, 500 }, { 371, 495 }, { 520, 490 }, { 640, 486 }, { 830, 490 } } },
		{ w = 26, avenue = true, col = GOLD_ROAD, pts = { { 830, 490 }, { 980, 486 } } },
		{ w = 26, avenue = true, outside = true, col = GOLD_ROAD, pts = { { 1150, 486 }, { 1362, 490 }, { 1640, 492 } } },
		{ w = 16, col = GOLD_ROAD, circle = { 1065, 482, 88 } }, -- the ring road round the arena
		{ w = 14, pts = { { 560, 931 }, { 1110, 931 } } }, -- inside the corridor
		{ w = 14, pts = { { 392, 1150 }, { 1300, 1150 } } },
		{ w = 12, pts = { { 380, 300 }, { 820, 300 } } },
		{ w = 12, pts = { { 845, 300 }, { 1345, 300 } } },
		{ w = 12, pts = { { 390, 700 }, { 1360, 700 } } },
	},
	laneGrid = { spacing = 62, width = 8, wobble = 9, breaks = 0.05 },
	noLanes = { { 380, 875, 1320, 990 } },
	districts = {
		{ name = "The Narrows", box = { 355, 90, 800, 470 }, style = "narrows" },
		{ name = "Temple Quarter", box = { 360, 985, 1320, 1420 }, style = "uptown" },
	},
	forests = { { 90, 110, 300 }, { 1520, 110, 280 }, { 110, 1500, 300 }, { 1500, 1510, 280 } },
	pools = { { 1462, 1062, 88, 58 } },
	rivers = { { hw = 7, pts = { { 1520, 1100 }, { 1555, 1200 }, { 1580, 1330 }, { 1600, 1460 } } } },
	fields = { cols = { { 214, 176, 80 }, { 120, 150, 70 }, { 150, 110, 70 }, { 196, 160, 70 }, { 100, 140, 60 } }, rows = { { 236, 200, 100 }, { 90, 130, 60 }, { 120, 86, 56 } } },
	pois = {
		{ kind = "fountain", name = "The Crossroads", px = 830, py = 490, size = 36, pose = "raise",
			blurb = "Where the four roads of the Orchard cross. Every deal in Auramvale starts or ends here." },
		{ kind = "hall", name = "Merchant's Guild Hall", px = 736, py = 242, face = { 830, 242 }, tower = true, clock = true, scale = 1.0,
			blurb = "Licenses, standards, trade disputes and the city watch: the legitimate face of Auramvale." },
		{ kind = "arena", name = "The Auramvale Arena", px = 1065, py = 482, size = 60,
			blurb = "Contracts, territory and leadership are settled here in blood." },
		{ kind = "bazaar", name = "The Grand Bazaar", px = 735, py = 585, face = { 735, 480 }, size = 54,
			blurb = "Stalls from every corner of the Orchard, and a few from places that do not appear on maps." },
		{ kind = "barracks", name = "Watch Barracks", px = 690, py = 931, face = { 690, 860 }, size = 30,
			blurb = "The Guild's city watch drills here. Some of them also answer to someone else." },
		{ kind = "cistern", name = "The Old Cistern", px = 1000, py = 931, size = 30,
			blurb = "The city's water, kept behind two walls. Whoever holds the corridor holds Auramvale." },
		{ kind = "dome", name = "The Gilded Octagon", px = 1255, py = 345, scale = 0.55, glass = { 214, 170, 90 },
			blurb = "The Guild's counting house. Every coin that crosses the Orchard is weighed here once." },
		{ kind = "statue", name = "Sundial Court", px = 1185, py = 282, size = 30, pose = "raise",
			blurb = "The Guild keeps the Orchard's hours. Contracts fall due when this shadow says so." },
		{ kind = "ziggurat", name = "Temple of the First Harvest", px = 1062, py = 1022, face = { 1062, 1150 }, size = 46,
			blurb = "The oldest stones in Auramvale. The first fruit of every season is laid on its steps." },
		{ kind = "dome", name = "The Observatory", px = 1172, py = 1040, scale = 0.42, glass = { 220, 226, 230 },
			blurb = "Its keepers chart the stars over the Orchard, and the comings and goings of the Fey Market." },
		{ kind = "domes", name = "The Bathhouse", px = 1088, py = 1100, size = 30,
			blurb = "Hot water, cold water and quiet rooms. More deals are closed here than in the Guild Hall." },
		{ kind = "fountain", name = "The Orchard Garden", px = 1132, py = 1226, size = 46, tree = "birch", pose = "sword",
			blurb = "A walled garden of the first orchard trees, kept by the temple." },
		{ kind = "dome", px = 1225, py = 1205, scale = 0.32, glass = { 200, 210, 214 } },
		{ kind = "hall", name = "Guild Vault", px = 952, py = 1042, face = { 845, 1042 }, scale = 0.6,
			blurb = "Four walls, one door, and the Guild's sworn word that nothing inside has ever been stolen." },
		{ kind = "manor", house = true, px = 505, py = 1072, face = { 505, 1150 } },
		{ kind = "manor", house = true, px = 645, py = 1072, face = { 645, 1150 } },
		{ kind = "feystair", name = "The Fey Stair", px = 560, py = 1250,
			blurb = "A stair down to the Fey Marketplace, which the Guild has decided does not exist. Tonight it is here." },
		{ kind = "marker", name = "The Narrows", px = 560, py = 330, radius = 170,
			blurb = "Tight streets that the Mafia keeps. On paper, the Mafia does not exist." },
		{ kind = "marker", name = "The Watch Corridor", px = 450, py = 931, radius = 80,
			blurb = "Two walls and a killing yard at each end. The old town and the temple quarter meet only here." },
	},
})

-- Vessina Sangrata, after "Vessina Sangrata.jpg": an oval city cut by the River of Wine, laced with wine
-- canals that drain into the Great Vat, with the Gilded Path running through it from gate to gate.
SPECS["Vessina Sangrata"] = drawn({
	map = { cx = 750, cy = 635, s = 0.95 },
	radius = 730, sides = 20, wallH = 32, wall = { 96, 76, 72 }, wallRoof = { 120, 26, 40 }, banner = { 150, 20, 36 },
	stone = { 120, 100, 96 }, roof = { 120, 26, 40 }, accent = { 150, 20, 36 }, gold = { 200, 170, 110 }, glass = { 200, 40, 60 },
	pave = { 168, 146, 120 }, street = { 150, 128, 108 }, inside = { 140, 120, 98 }, backdrop = "vineyard", style = "sangrata",
	outline = {
		{ 130, 215 }, { 260, 110 }, { 420, 75 }, { 700, 55 }, { 990, 70 }, { 1150, 120 }, { 1300, 240 }, { 1400, 380 },
		{ 1460, 440 }, { 1490, 560 }, { 1475, 760 }, { 1420, 880 }, { 1290, 1030 }, { 1050, 1150 }, { 760, 1205 },
		{ 450, 1180 }, { 220, 1080 }, { 90, 900 }, { 30, 700 }, { 20, 520 }, { 50, 350 },
	},
	gatesAt = { { { 1312, 257 }, { 1250, 330 } }, { { 752, 1204 }, { 760, 1110 } }, { { 22, 440 }, { 120, 440 } }, { { 700, 55 }, { 700, 150 } }, { { 1485, 610 }, { 1390, 610 } } },
	streets = {
		{ w = 18, avenue = true, outside = true, col = GOLD_ROAD, pts = { { 1420, 160 }, { 1312, 257 }, { 1260, 330 }, { 1200, 400 }, { 1185, 450 },
			{ 1160, 520 }, { 1100, 620 }, { 1040, 720 }, { 991, 821 }, { 940, 910 }, { 880, 1000 }, { 800, 1120 }, { 752, 1204 }, { 720, 1340 } } },
		{ w = 14, avenue = true, outside = true, pts = { { -130, 440 }, { 22, 440 }, { 180, 450 }, { 290, 470 } } },
		{ w = 14, avenue = true, outside = true, pts = { { 700, -90 }, { 700, 55 }, { 690, 250 } } },
		{ w = 14, avenue = true, outside = true, pts = { { 1640, 600 }, { 1485, 610 }, { 1380, 620 }, { 1300, 640 } } },
		{ w = 14, avenue = true, pts = { { 955, 335 }, { 962, 440 }, { 966, 540 }, { 960, 650 } } }, -- Ponte dei Mercanti
		{ w = 14, avenue = true, pts = { { 150, 735 }, { 240, 805 }, { 335, 880 } } }, -- the long west bridge
	},
	rivers = {
		{ hw = 30, paths = true, pts = { { 1600, 320 }, { 1440, 390 }, { 1300, 420 }, { 1180, 445 }, { 1000, 480 }, { 830, 520 }, { 700, 560 },
			{ 560, 610 }, { 430, 670 }, { 320, 740 }, { 240, 810 }, { 170, 920 }, { 130, 1050 }, { 100, 1320 } } },
		{ hw = 9, canal = true, paths = true, pts = { { 250, 150 }, { 420, 110 }, { 600, 95 }, { 800, 92 }, { 1000, 112 }, { 1150, 170 }, { 1260, 260 } } },
		{ hw = 9, canal = true, paths = true, pts = { { 300, 320 }, { 480, 265 }, { 700, 240 }, { 900, 228 }, { 1080, 245 }, { 1240, 330 } } },
		{ hw = 9, canal = true, paths = true, pts = { { 290, 470 }, { 450, 390 }, { 620, 350 }, { 780, 335 }, { 950, 325 }, { 1120, 345 }, { 1270, 385 } } },
		{ hw = 9, canal = true, paths = true, pts = { { 420, 110 }, { 340, 250 }, { 290, 470 }, { 260, 620 } } },
		{ hw = 9, canal = true, paths = true, pts = { { 380, 770 }, { 520, 745 }, { 720, 725 }, { 900, 705 }, { 1100, 690 }, { 1300, 675 }, { 1440, 640 } } },
		{ hw = 9, canal = true, paths = true, pts = { { 560, 900 }, { 760, 880 }, { 920, 880 }, { 1005, 880 } } },
		{ hw = 9, canal = true, paths = true, pts = { { 1135, 870 }, { 1300, 830 }, { 1430, 770 } } },
		{ hw = 9, canal = true, paths = true, pts = { { 1010, 915 }, { 1005, 1050 }, { 1020, 1150 }, { 1030, 1250 } } },
	},
	pools = { { 680, 545, 100, 44 }, { 1070, 880, 72, 46 } }, -- the palazzo basin and the Great Vat
	waterColor = { 120, 16, 34 }, boatCol = { 46, 36, 40 }, boats = 50,
	laneGrid = { spacing = 60, width = 8, wobble = 12, breaks = 0.06, angle = -0.32 },
	districts = {
		{ name = "Palazzo Quarter", box = { 430, 280, 940, 520 }, style = "gothic" },
		{ name = "Vintners' Row", box = { 300, 520, 700, 760 }, style = "vintner" },
	},
	forests = {},
	fields = { cols = { { 110, 60, 80 }, { 150, 120, 60 }, { 110, 120, 60 }, { 140, 60, 70 }, { 120, 80, 100 } }, rows = { { 90, 40, 70 }, { 80, 110, 50 }, { 200, 160, 70 }, { 150, 40, 60 } } },
	pois = {
		{ kind = "palace", name = "Palazzo Sanguinius", px = 680, py = 418, yaw = PI / 2, scale = 0.72, windowCol = { 220, 60, 70 },
			blurb = "Sanguinius is still alive and still sharp. Nothing in Vessina happens without his palazzo hearing of it." },
		{ kind = "fountain", name = "Palazzo Gardens", px = 640, py = 700, size = 34, tree = "birch", statueCol = { 150, 30, 46 },
			blurb = "The palazzo's gardens across the basin. Guests are welcome until sundown." },
		{ kind = "theatre", name = "The Opera House", px = 995, py = 178, size = 44,
			blurb = "The Houses made themselves too cultured to destroy. This is where they prove it." },
		{ kind = "arena", name = "The Crimson Arena", px = 1092, py = 1030, size = 36,
			blurb = "Duels between the Houses' champions. The sand is never raked clean." },
		{ kind = "cathedral", name = "The Blood Cathedral", px = 1235, py = 965, face = { 1070, 880 }, scale = 0.72,
			blurb = "Where the Houses keep their blood-rites. Beauty is armor." },
		{ kind = "theatre", name = "Theatre of Masks", px = 205, py = 375, size = 38,
			blurb = "Every seat is masked, so no one can say which House applauded." },
		{ kind = "statuering", name = "Piazza of the Masks", px = 507, py = 1040, size = 40, count = 16,
			blurb = "Sixteen statues of founders whose faces were carved as masks. Nobody agrees who they were." },
		{ kind = "quay", name = "Vintners' Quay", px = 505, py = 568, yaw = 1.14, size = 52, barrelCol = { 110, 50, 44 },
			blurb = "Every barrel of the Orchard's wine passes these warehouses on its way to Lumengard." },
		{ kind = "manor", name = "House Nebbiarno", px = 150, py = 625, crest = { 90, 20, 30 }, optional = true,
			blurb = "One of the Ten Houses, keeper of a restricted blood-lore that no outsider has read." },
		{ kind = "manor", name = "The Ten Houses", px = 860, py = 165, crest = { 150, 20, 36 }, optional = true,
			blurb = "Ten vampire houses rule Vessina Sangrata. Their manors ring the old city." },
		{ kind = "manor", house = true, px = 560, py = 180, optional = true }, { kind = "manor", house = true, px = 390, py = 245, optional = true },
		{ kind = "manor", house = true, px = 1340, py = 470, optional = true }, { kind = "manor", house = true, px = 1310, py = 750, optional = true },
		{ kind = "manor", house = true, px = 640, py = 1120, optional = true }, { kind = "manor", house = true, px = 880, py = 1110, optional = true },
		{ kind = "manor", house = true, px = 1210, py = 1080, optional = true }, { kind = "manor", house = true, px = 250, py = 560, optional = true },
		{ kind = "manor", house = true, px = 1380, py = 560, optional = true }, { kind = "manor", house = true, px = 330, py = 1000, optional = true },
		{ kind = "manor", house = true, px = 1130, py = 560, optional = true }, { kind = "manor", house = true, px = 800, py = 620, optional = true },
		{ kind = "marker", name = "The River of Wine", px = 430, py = 670, radius = 80,
			blurb = "Crimson with grape silt this season. It runs to the sea through the only trade route to Lumengard." },
		{ kind = "marker", name = "The Great Vat", px = 1070, py = 880, radius = 90,
			blurb = "Every canal in Vessina drains here. What is drawn off the top is wine; what settles is not discussed." },
		{ kind = "marker", name = "Ponte dei Mercanti", px = 964, py = 488, radius = 40,
			blurb = "A bridge of shops over the River of Wine. Rents are paid by the barrel." },
		{ kind = "marker", name = "The Gilded Path", px = 1150, py = 540, radius = 60,
			blurb = "The Gilded Path runs through Vessina from gate to gate. No House may draw blood on it." },
	},
})

SPECS["Lumengard"] = {
	radius = 640, sides = 4, wallH = 44, wall = { 220, 210, 186 }, wallRoof = { 170, 140, 70 }, banner = { 220, 190, 80 },
	stone = { 230, 222, 202 }, roof = { 170, 140, 70 }, accent = { 220, 190, 80 }, gold = { 240, 210, 110 }, glass = { 255, 226, 140 },
	pave = { 196, 188, 168 }, street = { 176, 168, 150 }, inside = { 170, 166, 140 }, backdrop = "plain", style = "fortress",
	gates = { 0, PI / 2, PI, -PI / 2 }, rings = { 0.4, 0.68 }, spokes = false, grid = true,
	districts = { { name = "The Refuge Quarter", a0 = PI / 2, a1 = PI, r0 = 0.3, style = "refuge" } },
	pois = {
		{ kind = "citadel", name = "The Inquisition Citadel", r = 0, scale = 1.15,
			blurb = "The Inquisition and the military command that keep the Wall standing." },
		{ kind = "barracks", name = "The Drill Yard", a = -PI / 4, r = 0.5, size = 74,
			blurb = "Recruits of every race learn to hold a line here." },
		{ kind = "cathedral", name = "Chapel of the Unbroken Prayer", a = -3 * PI / 4, r = 0.46, scale = 0.85,
			blurb = "Clerics pray here in rotating shifts that have not paused in 103 years. Their prayers power the Wall." },
		{ kind = "forge", name = "The Arsenal Forges", a = PI / 4, r = 0.56,
			blurb = "Arms for the Wall, made day and night." },
		{ kind = "hall", name = "Refuge Hall", a = 3 * PI / 4, r = 0.3, scale = 0.8,
			blurb = "Lumengard was founded as a refuge for the weak. All races are still welcome here." },
		{ kind = "statue", name = "Statue of Seraphion DiVero", a = 3 * PI / 4, r = 0.62, scale = 3.2, pose = "sword", size = 30,
			blurb = "The man who built the Wall of Light and turned a refuge into a war machine." },
	},
}

SPECS["Astorre City"] = {
	radius = 620, sides = 14, wallH = 30, wall = { 150, 146, 140 }, wallRoof = { 70, 80, 110 }, banner = { 200, 170, 70 },
	stone = { 160, 154, 146 }, roof = { 70, 80, 110 }, accent = { 200, 170, 70 }, gold = { 226, 188, 84 },
	pave = { 150, 144, 136 }, street = { 132, 126, 118 }, inside = { 130, 140, 100 }, backdrop = "mountains", style = "plains",
	gates = { PI / 2, PI }, innerAvenues = { { -PI / 2, 0.78 } }, rings = { 0.42, 0.72 }, spokes = true,
	-- the dwarven upper city stands on a shelf of rock along the north
	tier = function(lx, lz)
		return lz < -80 and 56 or 0
	end,
	districts = { { name = "The Upper Halls", zMax = -80, style = "dwarf" } },
	pois = {
		{ kind = "fountain", name = "Crown Square", r = 0, size = 52, pose = "sword",
			blurb = "The heart of the human plains district, at the foot of the dwarven shelf." },
		{ kind = "palace", name = "Palace of Two Crowns", a = -PI / 2 - 0.5, r = 0.5, scale = 0.8, twin = true,
			blurb = "Royalty born of both bloods by deliberate policy: one crown dwarven, one human." },
		{ kind = "sealeddoor", name = "The Sealed Door", x = 190, z = -77, yaw = PI / 2,
			blurb = "Beneath Astorre lie the sealed halls of the ancient dwarves. The royalty know why it is sealed. The commoners do not." },
		{ kind = "forge", name = "The Deep Forges", a = -PI / 2 + 0.75, r = 0.62,
			blurb = "Dwarven fires that have not gone out since the city was cut." },
		{ kind = "bazaar", name = "Lower Town Market", a = 3 * PI / 4, r = 0.46, size = 60,
			blurb = "Dwarven steel and plains grain change hands here." },
		{ kind = "arch", name = "The Gilded Gate", a = PI / 2, r = 0.86, reserve = false,
			blurb = "The Gilded Path begins here and runs south, safe from bloodshed, all the way to Lumengard." },
	},
}

SPECS["Arrendell"] = {
	radius = 580, sides = 16, wallH = 28, wall = { 226, 232, 222 }, wallRoof = { 70, 150, 112 }, banner = { 70, 150, 112 },
	stone = { 236, 238, 228 }, roof = { 70, 150, 112 }, accent = { 70, 150, 112 }, gold = { 150, 255, 214 }, glass = { 70, 186, 168 },
	pave = { 210, 216, 204 }, street = { 196, 204, 192 }, inside = { 110, 150, 96 }, backdrop = "swamp", style = "elven",
	gates = { -PI / 2, 0 }, rings = { 0.3, 0.58 }, spokes = true,
	-- three tiers: the High Seers on top, the Green Guild in the middle, the Swampborn below
	tier = function(lx, lz)
		local r = math.sqrt(lx * lx + lz * lz)
		return (r < 170 and 40) or (r < 336 and 20) or 0
	end,
	water = function(lx, lz)
		local r = math.sqrt(lx * lx + lz * lz)
		return r > 400 and r < 560 and lz > 60 and math.abs(lx) < 380
	end,
	waterColor = { 70, 96, 70 },
	districts = { { name = "The Swampborn Reaches", r0 = 0.6, style = "swamp" } },
	pois = {
		{ kind = "dome", name = "Dome of the High Seers", r = 0, scale = 0.95,
			blurb = "The High Seers dream here, beautiful and addicted. Their ancestors built what no elf alive can repeat." },
		{ kind = "greenhouse", name = "Green Guild Conservatory", a = PI / 4, r = 0.43,
			blurb = "Artisans, merchants and botanists: the Green Guild runs the practical machinery of Arrendell." },
		{ kind = "shrine", name = "Shrine of Alathea", a = -3 * PI / 4, r = 0.43, tree = "bloom",
			blurb = "They pray to Alathea. They do not know she is Aranyi." },
		{ kind = "stilts", name = "Swampborn Wharf", x = 0, z = 470, count = 7,
			blurb = "The Swampborn were made servants by their own kind. They remember everything the city above has forgotten." },
		{ kind = "belltower", name = "The Old Spires", a = PI - 0.5, r = 0.72, crown = "dome", height = 110,
			blurb = "Ancient high-elf work. Nobody alive knows how it was raised." },
	},
}

SPECS["Siren's End"] = {
	radius = 580, sides = 18, wallH = 28, wall = { 120, 116, 110 }, wallRoof = { 66, 78, 92 }, banner = { 200, 60, 50 },
	stone = { 134, 126, 116 }, roof = { 66, 78, 92 }, accent = { 200, 60, 50 }, gold = { 228, 220, 200 },
	pave = { 130, 126, 120 }, street = { 116, 110, 104 }, inside = { 120, 126, 110 }, backdrop = "coast", style = "bones",
	gates = { PI, -PI / 2 }, rings = { 0.4, 0.7 }, spokes = true,
	-- the harbour: the Cradle's water reaches in from the east
	water = function(lx, lz)
		return lx > 300
	end,
	waterColor = { 30, 40, 52 },
	quays = { { 300, -660, 300, 660 } },
	pois = {
		{ kind = "skull", name = "Trophy Plaza", r = 0,
			blurb = "The skull of a leviathan, slain in the open Sunless Sea to found a noble house." },
		{ kind = "ribway", name = "The Rib Way", a = PI, r = 0.62, reserve = false, count = 9,
			blurb = "The city is built on the bones of what it has killed. Loud by choice, so it is always heard." },
		{ kind = "docks", name = "Leviathan Harbor", x = 300, z = 40, yaw = 0, harpoons = true, sail = { 200, 196, 186 }, hull = { 70, 60, 54 },
			blurb = "Hunters of the Resplendent Abyss sail from here, past the lip of the Cradle." },
		{ kind = "manor", name = "The Six Titan Houses", a = -2.5, r = 0.62, crest = { 200, 60, 50 }, lawn = { 90, 100, 86 },
			blurb = "To found a house here, you must kill a leviathan. Six have done it." },
		{ kind = "manor", house = true, a = -1.0, r = 0.62, lawn = { 90, 100, 86 } }, { kind = "manor", house = true, a = 2.1, r = 0.62, lawn = { 90, 100, 86 } },
		{ kind = "manor", house = true, a = 2.65, r = 0.66, lawn = { 90, 100, 86 } }, { kind = "manor", house = true, a = 1.25, r = 0.66, lawn = { 90, 100, 86 } },
		{ kind = "manor", house = true, a = -2.0, r = 0.82, lawn = { 90, 100, 86 } },
		{ kind = "belltower", name = "The Roaring Bells", a = -0.7, r = 0.34, height = 96,
			blurb = "Siren's End survives its losses by being heard." },
		{ kind = "contracthall", name = "Kairos Contract House", a = 2.3, r = 0.3, glass = { 170, 110, 255 },
			blurb = "The Titan Houses' lines are kept alive by contracts with Kairos. This is where they are signed." },
	},
}

SPECS["StormWall"] = {
	radius = 540, sides = 12, wallH = 30, wall = { 72, 74, 92 }, wallRoof = { 40, 42, 56 }, banner = { 90, 120, 200 },
	stone = { 92, 94, 110 }, roof = { 40, 42, 56 }, accent = { 90, 120, 200 }, gold = { 196, 224, 255 }, glass = { 180, 210, 255 },
	pave = { 96, 98, 108 }, street = { 84, 86, 96 }, inside = { 88, 100, 92 }, backdrop = "sea", style = "storm",
	gates = { PI / 2, -PI / 2 }, rings = { 0.42, 0.72 }, spokes = true, storm = true,
	water = function(lx, lz)
		return lx < -330
	end,
	waterColor = { 40, 54, 70 },
	quays = { { -330, -620, -330, 620 } },
	pois = {
		{ kind = "belltower", name = "The Sovereign's Eye", r = 0, crown = "lightning", height = 160,
			blurb = "The city gathered round the Storm Sovereign. Thunder is the evening's light." },
		{ kind = "hall", name = "Hall of Captains", a = PI / 4, r = 0.42, scale = 0.9, tower = true,
			blurb = "The Council of Captains decides who may sail the western waters." },
		{ kind = "hall", name = "The Tariff House", a = 3 * PI / 4, r = 0.4, scale = 0.65,
			blurb = "Permission to navigate is issued here, and the Sovereign's tariff collected." },
		{ kind = "belltower", name = "The Weather Observatory", a = -PI / 4, r = 0.55, crown = "dome", height = 80,
			blurb = "The finest weather-knowledge in the world is written down here." },
		{ kind = "docks", name = "Storm Harbor", x = -330, z = -60, yaw = PI, hull = { 60, 62, 76 }, sail = { 180, 190, 210 },
			blurb = "No ship crosses the western waters without StormWall's leave." },
	},
}

SPECS["The City of Kairos"] = {
	radius = 640, sides = 16, wallH = 32, wall = { 30, 28, 38 }, wallRoof = { 80, 50, 120 }, banner = { 120, 60, 200 },
	stone = { 46, 42, 56 }, roof = { 80, 50, 120 }, accent = { 120, 60, 200 }, gold = { 200, 170, 255 }, glass = { 170, 110, 255 },
	pave = { 70, 66, 80 }, street = { 60, 56, 70 }, inside = { 70, 76, 70 }, backdrop = "sea", style = "living",
	gates = { PI / 2, -PI / 2 }, rings = { 0.27, 0.5, 0.75 }, spokes = true,
	tier = function(lx, lz)
		return (lx * lx + lz * lz < 168 * 168) and 24 or 0
	end,
	districts = {
		{ name = "The Living Commune", r0 = 0.75, style = "living" },
		{ name = "The Undead Commune", r0 = 0.5, r1 = 0.75, style = "obsidian" },
		{ name = "The Third Ring", r0 = 0.27, r1 = 0.5, style = "medical" },
	},
	pois = {
		{ kind = "statuering", name = "The Inner Sanctum", r = 0, size = 150, count = 32, statueCol = { 70, 64, 84 },
			blurb = "Statues of Kairos in his sixty-four forms surround the Obsidian Spire." },
		{ kind = "spire", name = "The Obsidian Spire", r = 0, reserve = false,
			blurb = "Kairos, the First Lich, rules from here. He did not earn immortality. He took it." },
		{ kind = "contracthall", name = "Hall of the Second Life", a = PI / 2 + 0.4, r = 0.84,
			blurb = "Every visitor is offered the Contract of Second Life. The upper class has almost all signed." },
		{ kind = "hall", name = "The Third Ring Infirmary", a = -PI / 4, r = 0.38, scale = 0.75, stone = { 226, 226, 230 }, roof = { 70, 120, 110 },
			blurb = "In the Third Ring, doctors are royalty." },
		{ kind = "marker", name = "The Undead Commune", a = 3 * PI / 4, r = 0.62, radius = 120,
			blurb = "The upper class here is almost entirely undead." },
		{ kind = "marker", name = "The Living Commune", a = -3 * PI / 4, r = 0.86, radius = 120,
			blurb = "The living keep to the outer ring, for now." },
	},
}

---------------------------------------------------------------- terrain pieces
local function triangle(ctx, f, a, b, c, color, thick)
	local V3 = ctx.Vector3
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local nrm = right.Y > 0 and right or -right
	local push = -nrm * (thick / 2)
	ctx.part("WedgePart", V3.new(thick, height, math.abs(ab:Dot(back))), ctx.CFrame.fromMatrix((a + b) / 2 + push, right, up, back), color, f)
	ctx.part("WedgePart", V3.new(thick, height, math.abs(ac:Dot(back))), ctx.CFrame.fromMatrix((a + c) / 2 + push, -right, up, -back), color, f)
end

local BACKDROP = {
	orchard = { heights = { 0, 10, 50, 150, 300 }, cols = { { 118, 164, 76 }, { 100, 150, 70 }, { 90, 130, 70 }, { 120, 140, 110 }, { 150, 150, 140 } } },
	vineyard = { heights = { 0, 8, 40, 120, 240 }, cols = { { 120, 110, 74 }, { 110, 96, 70 }, { 100, 120, 66 }, { 120, 130, 100 }, { 150, 150, 140 } } },
	plain = { heights = { 0, 6, 30, 120, 340 }, cols = { { 150, 170, 100 }, { 140, 160, 90 }, { 120, 140, 90 }, { 150, 140, 130 }, { 220, 220, 230 } } },
	mountains = { heights = { 0, 20, 90, 260, 520 }, cols = { { 130, 150, 100 }, { 120, 130, 100 }, { 130, 124, 116 }, { 140, 134, 128 }, { 236, 240, 246 } }, north = 2.2 },
	swamp = { heights = { 0, -6, 20, 90, 200 }, cols = { { 90, 110, 70 }, { 70, 90, 64 }, { 80, 104, 66 }, { 96, 110, 90 }, { 120, 130, 120 } } },
	coast = { heights = { 0, 8, 40, 110, 220 }, cols = { { 120, 126, 110 }, { 130, 130, 120 }, { 120, 116, 110 }, { 110, 108, 104 }, { 140, 140, 140 } }, seaEast = true },
	sea = { heights = { 0, -30, -40, -40, -40 }, cols = { { 200, 190, 150 }, { 70, 80, 90 }, { 60, 70, 80 }, { 60, 70, 80 }, { 60, 70, 80 } }, islands = true },
}

---------------------------------------------------------------- the builder
Cities.BARBICAN = BARBICAN
Cities.INSTANCE = INSTANCE
function Cities.origin(name)
	for i, n in ipairs(Cities.ORDER) do
		if n == name then
			return INSTANCE.x0 + (i - 1) * INSTANCE.step, BASE, INSTANCE.z
		end
	end
	return nil
end

-- the point on the wall where a gate sits (same rule as Towns.ringWall)
local function gatePoint(ox, oz, radius, sides, g)
	if sides == 4 then
		local c, s = math.cos(g), math.sin(g)
		local m = math.max(math.abs(c), math.abs(s))
		return ox + c / m * radius * math.cos(math.pi / 4), oz + s / m * radius * math.cos(math.pi / 4)
	end
	return ox + math.cos(g) * radius, oz + math.sin(g) * radius
end

-- The city's footprint in its own local frame (origin = city centre): the wall outline (or
-- radius), the farthest wall point, and every gate with its outward direction and the point in
-- front of its barbican's outer gate. The overworld uses this to flatten the site and to bring
-- its roads to the real gates, so outside and inside match.
function Cities.footprint(name)
	local spec = SPECS[name]
	if not spec then
		return nil
	end
	local fp = { poly = spec.poly, R = spec.radius, gates = {} }
	if spec.poly then
		local R = 0
		for _, q in ipairs(spec.poly) do
			R = math.max(R, math.sqrt(q[1] * q[1] + q[2] * q[2]))
		end
		fp.R = R
	end
	local depth = BARBICAN.innerZ + BARBICAN.length + BARBICAN.gateDepth
	local function add(gx, gz, ix, iz, ang)
		table.insert(fp.gates, { x = gx, z = gz, ux = -ix, uz = -iz, angle = ang,
			outX = gx - ix * (depth + 24), outZ = gz - iz * (depth + 24) })
	end
	if spec.drawn then
		for gi, gp in ipairs(spec.gatePts) do
			add(gp.x, gp.z, gp.ix, gp.iz, spec.gates[gi])
		end
	else
		for _, g in ipairs(spec.gates or {}) do
			local gx, gz = gatePoint(0, 0, spec.radius, spec.sides, g)
			local d = math.sqrt(gx * gx + gz * gz)
			add(gx, gz, -gx / d, -gz / d, g)
		end
		if spec.sides == 4 then
			fp.R = spec.radius
		end
	end
	return fp
end

-- signed distance to the wall line: negative inside the city, positive outside
function Cities.footprintDist(fp, lx, lz)
	if fp.poly then
		local d = distLine(lx, lz, fp.poly, true)
		return pip(lx, lz, fp.poly) and -d or d
	end
	return math.sqrt(lx * lx + lz * lz) - fp.R
end

function Cities.insideFootprint(fp, lx, lz, margin)
	if fp.poly then
		return pip(lx, lz, fp.poly) and (not margin or distLine(lx, lz, fp.poly, true) >= margin)
	end
	return lx * lx + lz * lz < (fp.R - (margin or 0)) ^ 2
end

-- The overworld copy of a built city, moved by `offset`: its walls, gate towers, barbicans,
-- streets, paving, quays and the outline of every landmark, with each house as a plain block
-- and roof. From outside the walls (or from a hill) it is the same city the player walks into.
function Cities.shell(ctx, res, offset, parent)
	local V3, CF = ctx.Vector3, ctx.CFrame
	local origin = res.origin
	local spec = res.spec
	local fp = Cities.footprint(res.city.Name)
	local n0 = ctx.stats.parts
	local function inside(p, margin)
		local q = p - origin
		return Cities.insideFootprint(fp, q.X, q.Z, margin)
	end
	local function copy(part, folder)
		local c = part:Clone()
		for _, ch in ipairs(c:GetChildren()) do
			if not ch:IsA("SurfaceGui") then
				ch:Destroy()
			end
		end
		c.CFrame = part.CFrame + offset
		c.Parent = folder
		ctx.stats.parts += 1
		return c
	end
	local function copyFolder(src, dest, keep)
		for _, d in ipairs(src:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 1 and (not keep or keep(d)) then
				copy(d, dest)
			end
		end
	end
	local fWalls = ctx.folder("Walls", parent)
	copyFolder(res.city.Walls, fWalls)
	copyFolder(res.gatehouses, fWalls, function(d)
		return d.Name ~= "GatehouseFloor" or true
	end)
	local fGround = ctx.folder("Ground", parent)
	copyFolder(res.city.Ground, fGround, function(d)
		return (d.Name == "GroundIn" or d.Name == "Retaining" or d.Name == "Quay") and inside(d.CFrame.Position, -12)
	end)
	copyFolder(res.city.Streets, ctx.folder("Streets", parent), function(d)
		return inside(d.CFrame.Position, -4)
	end)
	-- landmarks: everything big enough to read from outside
	local fPoi = ctx.folder("Landmarks", parent)
	copyFolder(res.city.PointsOfInterest, fPoi, function(d)
		local sz = d.Size
		return math.max(sz.X, sz.Y, sz.Z) >= 8 and inside(d.CFrame.Position, -20)
	end)
	-- houses: one block and a roof each
	local fHouses = ctx.folder("Rooftops", parent)
	for _, h in ipairs(res.houses or {}) do
		local cf = h.cf + offset
		local w, d, top = h.w, h.d, h.top
		-- the block reaches 14 studs down, so houses that stand on terraces in the city (which
		-- the copy leaves out) still meet the ground instead of floating
		ctx.part("Part", V3.new(w, top + 14, d), cf * CF.new(0, top / 2 - 7, 0), h.wall, fHouses)
		local rw, rd = w / 2 + 1.4, d + 2.4
		local t = cf * CF.new(0, top, 0)
		ctx.part("WedgePart", V3.new(rd, h.rh, rw), t * CF.new(-rw / 2, h.rh / 2, 0) * CF.Angles(0, math.pi / 2, 0), h.roof, fHouses)
		ctx.part("WedgePart", V3.new(rd, h.rh, rw), t * CF.new(rw / 2, h.rh / 2, 0) * CF.Angles(0, -math.pi / 2, 0), ctx.shade(h.roof, 0.86), fHouses)
	end
	-- water under the rivers and canals, only as wide as the walls (the terrain hides the rest)
	if spec.water then
		local R = fp.R + 10
		local wc = spec.waterColor and ctx.rgb(spec.waterColor[1], spec.waterColor[2], spec.waterColor[3]) or ctx.rgb(48, 96, 120)
		local w = ctx.part("Part", V3.new(2 * R, 1, 2 * R), CF.new(origin + offset + V3.new(0, -3.5, 0)), wc, fGround, ctx.Enum.Material.Glass)
		w.Name = "Water"
		w.Transparency = 0.15
		w.CastShadow = false
	end
	-- keep players out of the copy: an invisible fence just inside the wall line
	local fence = ctx.folder("Barrier", parent)
	local pts = fp.poly
	if not pts then
		pts = {}
		for k = 0, 47 do
			local a = k / 48 * math.pi * 2
			table.insert(pts, { math.cos(a) * fp.R * (spec.sides == 4 and 0.71 or 1), math.sin(a) * fp.R * (spec.sides == 4 and 0.71 or 1) })
		end
	end
	local c0 = origin + offset
	for i = 1, #pts do
		local a, b = pts[i], pts[i % #pts + 1]
		-- pull the fence 14 studs in towards the centre
		local function pull(q)
			local l = math.sqrt(q[1] * q[1] + q[2] * q[2])
			local k = math.max(0, l - 14) / math.max(l, 1)
			return V3.new(c0.X + q[1] * k, c0.Y, c0.Z + q[2] * k)
		end
		local pa, pb = pull(a), pull(b)
		local len = (pb - pa).Magnitude
		if len > 0.5 then
			local mid = (pa + pb) / 2
			local bcf = ctx.lookAt(mid, pb) * CF.new(0, 100, 0)
			local bar = ctx.part("Part", V3.new(4, 240, len + 4), bcf, ctx.rgb(255, 255, 255), fence)
			bar.Name = "CityShellBarrier"
			bar.Transparency = 1
			bar.CastShadow = false
			bar.CanQuery = false
		end
	end
	return ctx.stats.parts - n0
end

function Cities.build(baseCtx, Towns, name)
	local spec = SPECS[name]
	local ox, _, oz = Cities.origin(name)
	V3g = baseCtx.Vector3
	local V3, CF, E = baseCtx.Vector3, baseCtx.CFrame, baseCtx.Enum
	local rgb = baseCtx.rgb
	local function col(t)
		return rgb(t[1], t[2], t[3])
	end
	local Rr = spec.radius
	local tierFn = spec.tier or function()
		return 0
	end
	local waterFn = spec.water or function()
		return false
	end
	local function isWater(x, z)
		return waterFn(x - ox, z - oz)
	end
	local poly = spec.poly
	-- inside the city wall (local coordinates), at least `margin` studs from it
	local function insideL(lx, lz, margin)
		if poly then
			return pip(lx, lz, poly) and (not margin or distLine(lx, lz, poly, true) >= margin)
		end
		return lx * lx + lz * lz < (Rr - (margin or 0)) ^ 2
	end
	local function groundY(x, z)
		if isWater(x, z) then
			return BASE - 3
		end
		return BASE + tierFn(x - ox, z - oz)
	end
	local houseLog = {}
	local ctx = setmetatable({ groundY = groundY, seed = #name * 977 + 13, n = 0, towns = Towns, houseLog = houseLog }, { __index = baseCtx })
	local kit = makeKit(ctx)
	local grid = newSpace()

	local city = ctx.Instance.new("Model")
	city.Name = name
	local fGround = ctx.folder("Ground", city)
	local fStreets = ctx.folder("Streets", city)
	local fWalls = ctx.folder("Walls", city)
	local fProps = ctx.folder("Props", city)
	local fPoi = ctx.folder("PointsOfInterest", city)
	local houseF = {}
	local function houseFolder(x, z)
		local s = math.floor(((math.atan2(z - oz, x - ox) + PI) / (2 * PI)) * 8) % 8 + 1
		houseF[s] = houseF[s] or ctx.folder("Houses_" .. s, city)
		return houseF[s]
	end
	local gatehouses = ctx.Instance.new("Model")
	gatehouses.Name = name

	local o0 = {
		stone = col(spec.stone), roof = col(spec.roof), accent = col(spec.accent), gold = col(spec.gold), pave = col(spec.pave),
		glass = spec.glass and col(spec.glass) or nil,
	}

	---------------------------------------------------------------- ground
	local extent = Rr + 80
	local insideCol, outsideCol = col(spec.inside), col(BACKDROP[spec.backdrop].cols[1])
	for zz = -extent, extent - TILE, TILE do
		local runStart, runKey = nil, nil
		local function flush(xEnd)
			if runStart then
				local h, inside = runKey[1], runKey[2]
				local len = xEnd - runStart
				local p = ctx.part("Part", V3.new(len, 4 + h, TILE), CF.new(ox + runStart + len / 2, BASE + h - (4 + h) / 2, oz + zz + TILE / 2),
					inside and insideCol or outsideCol, fGround)
				p.CastShadow = false
				p.Name = inside and "GroundIn" or "GroundOut"
			end
			runStart, runKey = nil, nil
		end
		for xx = -extent, extent, TILE do
			local cx, cz = xx + TILE / 2, zz + TILE / 2
			local r = math.sqrt(cx * cx + cz * cz)
			local keyv = nil
			if xx < extent and r <= extent and not waterFn(cx, cz) then
				keyv = { tierFn(cx, cz), poly and pip(cx, cz, poly) or (not poly and r < Rr - 4) }
			end
			if not keyv or not runKey or keyv[1] ~= runKey[1] or keyv[2] ~= runKey[2] then
				flush(xx)
				if keyv then
					runStart, runKey = xx, keyv
				end
			end
		end
		flush(extent)
	end
	-- retaining walls where a tier meets the ground below (sampled round the tier edges)
	if spec.tier then
		for zz = -extent, extent, TILE do
			for xx = -extent, extent, TILE do
				local r = math.sqrt(xx * xx + zz * zz)
				if r < Rr then
					local h = tierFn(xx, zz)
					for _, d in ipairs({ { TILE, 0 }, { 0, TILE } }) do
						local h2 = tierFn(xx + d[1], zz + d[2])
						if h2 ~= h then
							local top, bot = math.max(h, h2), math.min(h, h2)
							local mx, mz = xx + d[1] / 2, zz + d[2] / 2
							ctx.part("Part", V3.new(d[1] == 0 and TILE + 1 or 3, top - bot + 2, d[1] == 0 and 3 or TILE + 1),
								CF.new(ox + mx, BASE + bot + (top - bot) / 2 + 1, oz + mz), ctx.shade(o0.stone, 0.8), fGround).Name = "Retaining"
						end
					end
				end
			end
		end
	end
	-- quay walls along straight shores, covering the steps of the tiles
	for _, q in ipairs(spec.quays or {}) do
		local ax, az, bx, bz = q[1], q[2], q[3], q[4]
		local len = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
		local n = math.ceil(len / 24)
		for k = 0, n - 1 do
			local x0, z0 = ax + (bx - ax) * k / n, az + (bz - az) * k / n
			local x1, z1 = ax + (bx - ax) * (k + 1) / n, az + (bz - az) * (k + 1) / n
			local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
			if mx * mx + mz * mz < (Rr + 74) ^ 2 then
				local c = V3.new(ox + mx, BASE - 2, oz + mz)
				local qp = ctx.part("Part", V3.new(10, 4.8, len / n + 0.5), ctx.lookAt(c, V3.new(ox + x1, BASE - 2, oz + z1)), ctx.shade(o0.stone, 0.85), fGround, E.Material.Slate)
				qp.Name = "Quay"
			end
		end
	end
	-- drawn rivers, canals and pools: stone quays along both banks, hiding the steps of the ground tiles
	do
		local function quayPiece(x0, z0, x1, z1, nx, nz, w)
			local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
			if mx * mx + mz * mz > (extent - 6) ^ 2 or waterFn(mx + nx * (w / 2 + 3), mz + nz * (w / 2 + 3)) then
				return -- off the ground, or where another channel joins this one
			end
			local len = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
			local c = V3.new(ox + mx, BASE - 2, oz + mz)
			local qp = ctx.part("Part", V3.new(w, 4.8, len + 1), ctx.lookAt(c, V3.new(ox + x1, BASE - 2, oz + z1)), ctx.shade(o0.stone, 0.85), fGround, E.Material.Slate)
			qp.Name = "Quay"
			qp.CastShadow = false
		end
		for _, r in ipairs(spec.riversL or {}) do
			for side = -1, 1, 2 do
				local edge = offsetLine(r.pts, side * r.hw)
				for k = 1, #edge - 1 do
					local a, b = edge[k], edge[k + 1]
					local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
					local n = math.max(1, math.ceil(len / 20))
					local dx, dz = (b[1] - a[1]) / len, (b[2] - a[2]) / len
					local nx, nz = -dz * side, dx * side -- away from the water
					for s2 = 0, n - 1 do
						quayPiece(a[1] + (b[1] - a[1]) * s2 / n, a[2] + (b[2] - a[2]) * s2 / n, a[1] + (b[1] - a[1]) * (s2 + 1) / n, a[2] + (b[2] - a[2]) * (s2 + 1) / n,
							nx, nz, r.canal and 7 or 10)
					end
				end
			end
		end
		for _, pl in ipairs(spec.poolsL or {}) do
			local n = 56
			for k = 0, n - 1 do
				local a0, a1 = k / n * PI * 2, (k + 1) / n * PI * 2
				local x0, z0 = pl.x + math.cos(a0) * pl.rx, pl.z + math.sin(a0) * pl.rz
				local x1, z1 = pl.x + math.cos(a1) * pl.rx, pl.z + math.sin(a1) * pl.rz
				local am = (a0 + a1) / 2
				local nx, nz = math.cos(am) / pl.rx, math.sin(am) / pl.rz
				local nl = math.sqrt(nx * nx + nz * nz)
				quayPiece(x0, z0, x1, z1, nx / nl, nz / nl, 10)
			end
		end
	end
	-- water: a plane under the whole space (players wade in it), and a sea beyond the backdrop
	local bd = BACKDROP[spec.backdrop]
	if spec.water or bd.heights[1] < 0 or bd.seaEast then
		local wc = spec.waterColor and col(spec.waterColor) or rgb(48, 96, 120)
		for qx = -1, 1, 2 do
			for qz = -1, 1, 2 do
				local w = ctx.part("Part", V3.new(1900, 1, 1900), CF.new(ox + qx * 950, BASE - 3.5, oz + qz * 950), wc, fGround, E.Material.Glass)
				w.Name = "Water"
				w.Transparency = 0.15
				w.CastShadow = false
			end
		end
	end

	-- backdrop: rings of low-poly hills (or sea and islands) out to the horizon
	local radii = { extent, extent + 160, extent + 420, extent + 800, extent + 1300 }
	local NA = 40
	local verts = {}
	for ri, rad in ipairs(radii) do
		verts[ri] = {}
		for a = 0, NA - 1 do
			local ang = a / NA * PI * 2
			local h = bd.heights[ri]
			if ri > 1 then
				h = h * (0.6 + ctx.hash(a, ri, 41) * 0.8)
				if bd.north then
					h = h * (1 + bd.north * math.max(0, -math.sin(ang)))
				end
				if bd.seaEast and math.cos(ang) > 0.3 then
					h = -40
				end
				if bd.islands and ri == 4 and ctx.hash(a, 5, 42) < 0.25 then
					h = 60 + ctx.hash(a, 6, 42) * 120
				end
			end
			local jr = ri > 1 and (ctx.hash(a, ri, 43) - 0.5) * 60 or 0
			verts[ri][a] = V3.new(ox + math.cos(ang) * (rad + jr), BASE + h, oz + math.sin(ang) * (rad + jr))
		end
	end
	local fBack = ctx.folder("Backdrop", city)
	for ri = 1, #radii - 1 do
		for a = 0, NA - 1 do
			local a2 = (a + 1) % NA
			local p00, p10, p01, p11 = verts[ri][a], verts[ri][a2], verts[ri + 1][a], verts[ri + 1][a2]
			local function tc(p)
				local h = p.Y - BASE
				local c = col(bd.cols[math.clamp(ri + (h > 200 and 1 or 0), 1, 5)])
				if h < -4 then
					c = rgb(60, 70, 80)
				end
				return ctx.shade(c, 0.94 + ctx.hash(a, ri, 44) * 0.12)
			end
			triangle(ctx, fBack, p00, p10, p11, tc(p11), 6)
			triangle(ctx, fBack, p00, p11, p01, tc(p01), 6)
		end
	end
	-- an invisible ring keeps players inside the city space
	for a = 0, 47 do
		local ang = a / 48 * PI * 2
		local b = ctx.part("Part", V3.new(2 * PI * (Rr + 66) / 48 + 6, 400, 4),
			CF.new(ox + math.cos(ang) * (Rr + 66), BASE + 150, oz + math.sin(ang) * (Rr + 66)) * CF.Angles(0, -ang + PI / 2, 0), rgb(255, 255, 255), fGround)
		b.Name = "CityBoundary"
		b.Transparency = 1
		b.CastShadow = false
		b.CanQuery = false
	end
	if spec.storm then
		for k = 0, 29 do
			local ang = k / 30 * PI * 2
			local rr = 200 + ctx.hash(k, 1, 45) * 700
			local c = ctx.part("Part", V3.new(260, 50, 180), CF.new(ox + math.cos(ang) * rr, BASE + 300 + ctx.hash(k, 2, 45) * 60, oz + math.sin(ang) * rr) * CF.Angles(0, -ang, 0.08),
				rgb(46, 48, 60), fBack)
			c.CanCollide = false
			c.CastShadow = k % 2 == 0
			if k % 5 == 0 then
				local bolt = kit.neon(fBack, CF.new(ox + math.cos(ang) * rr, BASE + 200, oz + math.sin(ang) * rr) * CF.Angles(0.2, ang, 0.25), 2.4, 180, 2.4, rgb(196, 224, 255))
				bolt.CanCollide = false
			end
		end
	end

	---------------------------------------------------------------- points of interest
	local poiList = {}
	local gateAng = spec.gates
	for pi, p in ipairs(spec.pois) do
		local x, z
		if p.x then
			x, z = ox + p.x, oz + p.z
		else
			local a, rr = p.a or 0, (p.r or 0) * Rr
			x, z = ox + math.cos(a) * rr, oz + math.sin(a) * rr
		end
		local y = groundY(x, z)
		local cf
		if p.faceL then
			cf = ctx.lookAt(V3.new(x, y, z), V3.new(ox + p.faceL[1], y, oz + p.faceL[2]))
		elseif p.yaw then
			cf = CF.new(x, y, z) * CF.Angles(0, -p.yaw - PI / 2, 0)
		elseif (p.r or 1) == 0 and not p.x then
			local g = gateAng[1]
			cf = ctx.lookAt(V3.new(x, y, z), V3.new(x + math.cos(g), y, z + math.sin(g)))
		else
			cf = ctx.lookAt(V3.new(x, y, z), V3.new(ox, y, oz))
		end
		local o = setmetatable({}, { __index = function(_, kk)
			local v = p[kk]
			if v ~= nil then
				if type(v) == "table" and type(v[1]) == "number" and #v == 3 then
					return col(v)
				end
				return v
			end
			return o0[kk]
		end })
		local skip = false
		if p.optional then -- drop a spare building that would stand in a canal or on a street
			for k = 0, 11 do
				local a = k / 12 * PI * 2
				for _, rr in ipairs({ 20, 45 }) do
					if isWater(x + math.cos(a) * rr, z + math.sin(a) * rr) or not insideL(x - ox + math.cos(a) * rr, z - oz + math.sin(a) * rr, 16) then
						skip = true
					end
				end
			end
			for _, s in ipairs(spec.streetsL or {}) do
				if distLine(x - ox, z - oz, s.pts) < s.width / 2 + 40 then
					skip = true
				end
			end
		end
		if skip then
			continue
		end
		local f = ctx.folder("POI_" .. (p.name or ("House" .. pi)), city)
		local rad = p.radius or 40
		if p.kind ~= "marker" then
			rad = POI[p.kind](kit, f, cf, o) or rad
		end
		if p.reserve ~= false and p.kind ~= "marker" then
			occupyCircle(grid, x, z, rad)
		elseif p.kind == "ribway" or p.kind == "arch" then -- keep houses off the arches that span a street
			for t = 0, (p.kind == "ribway" and (p.count or 8) * 22 or 0), 11 do
				local q = cf * V3.new(0, 0, -t)
				for side = -1, 1, 2 do
					local e = cf * V3.new(side * (p.kind == "ribway" and 30 or 18), 0, -t)
					occupyCircle(grid, e.X, e.Z, 8)
				end
			end
		end
		table.insert(poiList, { x = x, z = z, r = rad, reserve = p.reserve ~= false and p.kind ~= "marker" })
		if p.name then
			local m = ctx.part("Part", V3.new(4, 4, 4), CF.new(x, y + 6, z), rgb(255, 255, 255), fPoi)
			m.Name = p.name
			m.Transparency = 1
			m.CanCollide = false
			m.CanQuery = false
			m.CastShadow = false
			m:SetAttribute("Radius", rad + 30)
			m:SetAttribute("Blurb", p.blurb or "")
			m:SetAttribute("Kind", p.kind)
		end
	end
	local function inPoi(x, z, pad)
		for _, q in ipairs(poiList) do
			if q.reserve and (x - q.x) ^ 2 + (z - q.z) ^ 2 < (q.r + (pad or 0)) ^ 2 then
				return true
			end
		end
		return false
	end
	local centreR = 0
	for _, q in ipairs(poiList) do
		if (q.x - ox) ^ 2 + (q.z - oz) ^ 2 < 1 and q.reserve then
			centreR = math.max(centreR, q.r)
		end
	end

	---------------------------------------------------------------- streets
	local wallR = Rr
	local streets = {}
	local gates = {}
	if spec.drawn then
		for gi, gp in ipairs(spec.gatePts) do
			table.insert(gates, { angle = spec.gates[gi], x = ox + gp.x, z = oz + gp.z, ix = gp.ix, iz = gp.iz, name = "Gate" .. gi })
		end
		local function W(list)
			local pts = {}
			for _, q in ipairs(list) do
				table.insert(pts, { ox + q[1], oz + q[2] })
			end
			return pts
		end
		for _, s in ipairs(spec.streetsL) do
			table.insert(streets, { width = s.width, avenue = s.avenue, col = s.col, trees = s.trees, lift = s.lift, outside = s.outside, pts = W(s.pts) })
		end
		-- embankments along the river and towpaths along the canals
		for _, r in ipairs(spec.riversL) do
			if r.paths then
				for side = -1, 1, 2 do
					local w = r.canal and 9 or 12
					table.insert(streets, { width = w, towpath = true, lift = 0.16, pts = W(offsetLine(r.pts, side * (r.hw + w / 2 + 5))) })
				end
			end
		end
		-- the lane grid: wobbly lanes both ways, broken at random so no two blocks are the same
		local lg = spec.laneGrid
		if lg then
			local ca, sa = math.cos(lg.angle or 0), math.sin(lg.angle or 0)
			local function noLane(lx, lz)
				for _, b in ipairs(spec.noLanesL) do
					if lx > math.min(b[1], b[3]) and lx < math.max(b[1], b[3]) and lz > math.min(b[2], b[4]) and lz < math.max(b[2], b[4]) then
						return true
					end
				end
				return false
			end
			for dir = 0, 1 do
				local u = -Rr + lg.spacing / 2
				while u < Rr do
					local uu = u + (R(ctx) - 0.5) * lg.spacing * 0.35
					local pts = {}
					local function flush()
						if #pts >= 2 then
							table.insert(streets, { width = lg.width or 8, lane = true, lift = 0.2 + dir * 0.04, pts = pts })
						end
						pts = {}
					end
					local ph = R(ctx) * 10
					for v = -Rr, Rr, 24 do
						local wob = math.sin(v / 110 + ph) * (lg.wobble or 0)
						local a, b = uu + wob, v
						if dir == 1 then
							a, b = v, uu + wob
						end
						local lx, lz = a * ca - b * sa, a * sa + b * ca
						if insideL(lx, lz, 16) and not noLane(lx, lz) and not inPoi(ox + lx, oz + lz, 6) and R(ctx) > (lg.breaks or 0) then
							table.insert(pts, { ox + lx, oz + lz })
						else
							flush()
						end
					end
					flush()
					u += lg.spacing
				end
			end
		end
	else
		for gi, g in ipairs(gateAng) do
			local gx, gz = gatePoint(ox, oz, wallR, spec.sides, g)
			table.insert(gates, { angle = g, x = gx, z = gz, name = "Gate" .. gi })
			local d = math.sqrt((gx - ox) ^ 2 + (gz - oz) ^ 2)
			local ux, uz = (gx - ox) / d, (gz - oz) / d
			table.insert(streets, { width = 22, avenue = true, pts = { { ox + ux * (centreR - 4), oz + uz * (centreR - 4) }, { gx + ux * 10, gz + uz * 10 } } })
		end
		for _, ia in ipairs(spec.innerAvenues or {}) do
			local ux, uz = math.cos(ia[1]), math.sin(ia[1])
			table.insert(streets, { width = 20, avenue = true, pts = { { ox + ux * (centreR - 4), oz + uz * (centreR - 4) }, { ox + ux * Rr * ia[2], oz + uz * Rr * ia[2] } } })
		end
		for _, rf in ipairs(spec.rings or {}) do
			local pts = {}
			local nseg = math.max(16, math.floor(Rr * rf * 2 * PI / 40))
			for k = 0, nseg do
				local a = k / nseg * PI * 2
				table.insert(pts, { ox + math.cos(a) * Rr * rf, oz + math.sin(a) * Rr * rf })
			end
			table.insert(streets, { width = 14, pts = pts, ring = rf, lift = 0.06 })
		end
		-- narrow lanes: a ring between each pair of streets, so no block is too deep to fill
		do
			local rs = { (centreR + 30) / Rr }
			for _, rf in ipairs(spec.rings or {}) do
				table.insert(rs, rf)
			end
			table.insert(rs, 0.95)
			for i2 = 1, #rs - 1 do
				local rf = (rs[i2] + rs[i2 + 1]) / 2
				if (rs[i2 + 1] - rs[i2]) * Rr > 90 then
					local pts = {}
					local nseg = math.max(16, math.floor(Rr * rf * 2 * PI / 36))
					for k = 0, nseg do
						local a = k / nseg * PI * 2
						table.insert(pts, { ox + math.cos(a) * Rr * rf, oz + math.sin(a) * Rr * rf })
					end
					table.insert(streets, { width = 8, pts = pts, lane = true, lift = 0.12 })
				end
			end
		end
		if spec.spokes then
			local all = {}
			for _, g in ipairs(gateAng) do
				table.insert(all, g)
			end
			table.sort(all)
			for i2 = 1, #all do
				local a0, a1 = all[i2], all[i2 % #all + 1]
				if a1 <= a0 then
					a1 += 2 * PI
				end
				local r0 = Rr * ((spec.rings and spec.rings[1]) or 0.4)
				-- one spoke per ~170 studs of the first ring between two gates, more lanes further out
				local n = math.max(1, math.floor((a1 - a0) * r0 / 170))
				for k = 1, n do
					local am = a0 + (a1 - a0) * k / (n + 1)
					table.insert(streets, { width = 12, lift = 0.18, pts = { { ox + math.cos(am) * r0, oz + math.sin(am) * r0 }, { ox + math.cos(am) * (Rr - 20), oz + math.sin(am) * (Rr - 20) } } })
				end
				local r1 = Rr * ((spec.rings and spec.rings[#spec.rings]) or 0.7)
				local m = math.max(1, math.floor((a1 - a0) * r1 / 120))
				for k = 1, m + 1 do
					local am = a0 + (a1 - a0) * (k - 0.5) / (m + 1)
					table.insert(streets, { width = 8, lane = true, lift = 0.24, pts = { { ox + math.cos(am) * r1, oz + math.sin(am) * r1 }, { ox + math.cos(am) * (Rr - 20), oz + math.sin(am) * (Rr - 20) } } })
				end
			end
		end
		if spec.grid then -- Lumengard: a square grid of cross streets
			for gx = -2, 2 do
				if gx ~= 0 then
					local off = gx * Rr * 0.2
					table.insert(streets, { width = 12, lift = 0.03, pts = { { ox + off, oz - Rr * 0.62 }, { ox + off, oz + Rr * 0.62 } } })
					table.insert(streets, { width = 12, lift = 0.09, pts = { { ox - Rr * 0.62, oz + off }, { ox + Rr * 0.62, oz + off } } })
				end
			end
		end
	end
	local scol = col(spec.street)
	local laneBridges = {}
	for _, s in ipairs(streets) do
		for k = 1, #s.pts - 1 do
			local a, b = s.pts[k], s.pts[k + 1]
			local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
			local n = math.max(1, math.ceil(len / 20))
			for t = 0, n - 1 do
				local x0, z0 = a[1] + (b[1] - a[1]) * t / n, a[2] + (b[2] - a[2]) * t / n
				local x1, z1 = a[1] + (b[1] - a[1]) * (t + 1) / n, a[2] + (b[2] - a[2]) * (t + 1) / n
				local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
				local rr = math.sqrt((mx - ox) ^ 2 + (mz - oz) ^ 2)
				local okSeg
				if not spec.drawn then
					okSeg = rr < Rr + 12
				elseif s.outside then
					okSeg = rr < extent - 8
				else
					okSeg = insideL(mx - ox, mz - oz, s.lane and 10 or 6)
				end
				-- where a smaller street runs into one already laid, the one already there carries on unbroken
				local under = false
				if okSeg and not s.avenue then
					local probe = circ(mx, mz, 0.5)
					for _, o in ipairs(grid.cells[math.floor(mx / CELL) * 100003 + math.floor(mz / CELL)] or {}) do
						if o.street and o.hw > 0 and overlaps(probe, o) and o.hw - 1 >= s.width / 2 - 0.5 then
							under = true
							break
						end
					end
				end
				if okSeg and under then
					occupySeg(grid, x0, z0, x1, z1, s.width / 2 + 1)
				elseif okSeg and not inPoi(mx, mz, 2) then
					local sh = rectSeg(x0, z0, x1, z1, s.width / 2 + 1)
					sh.street = true
					shapeAdd(grid, sh)
					local y0, y1 = groundY(x0, z0), groundY(x1, z1)
					local wet = isWater(mx, mz) or isWater(x0, z0) or isWater(x1, z1)
					local seg = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
					local sc = s.col and col(s.col) or scol
					local skipWet = wet and (s.towpath or (s.lane and isWater(mx, mz) and isWater(x0, z0) and isWater(x1, z1)))
					if wet and not skipWet and s.lane then -- lanes share bridges: at most one every 80 studs
						for _, q in ipairs(laneBridges) do
							if (q[1] - mx) ^ 2 + (q[2] - mz) ^ 2 < 80 * 80 then
								skipWet = true
								break
							end
						end
						if not skipWet then
							table.insert(laneBridges, { mx, mz })
						end
					end
					if skipWet then
						-- a towpath does not cross water, and a lane only bridges a narrow canal
					elseif wet then -- a bridge over the river or harbour
						local by = BASE + 0.6 + (s.lift or 0) + (k % 2) * 0.015
						local cf = ctx.lookAt(V3.new(mx, by, mz), V3.new(x1, by, z1))
						kit.box(fStreets, cf, s.width, 1.6, seg + 1, s.avenue and ctx.shade(o0.stone, 0.9) or rgb(120, 92, 66), s.avenue and nil or E.Material.WoodPlanks)
						for side = -1, 1, 2 do
							kit.box(fStreets, cf * CF.new(side * (s.width / 2 + 0.6), 2, 0), 1.2, 3, seg + 1, ctx.shade(o0.stone, 0.8))
						end
						kit.box(fStreets, cf * CF.new(0, -8, 0), s.width * 0.4, 14, 3, ctx.shade(o0.stone, 0.7))
					elseif math.abs(y1 - y0) < 0.5 then
						-- pieces of one straight run meet end to end; neighbouring runs sit 0.015 apart so
						-- the corners where they overlap never share a surface
						local lift = 0.25 + (s.lift or 0) + (k % 2) * 0.015
						local cf = ctx.lookAt(V3.new(mx, y0 + lift, mz), V3.new(x1, y0 + lift, z1))
						local p = kit.box(fStreets, cf, s.width, 0.6, seg + 0.02, s.lane and ctx.shade(sc, 0.92) or sc, E.Material.Cobblestone)
						p.CastShadow = false
						if t == 0 and k > 1 and not isWater(x0, z0) then -- fill the outside of the bend with a round joint
							local pa = s.pts[k - 1]
							local d1x, d1z = a[1] - pa[1], a[2] - pa[2]
							local d2x, d2z = b[1] - a[1], b[2] - a[2]
							local cosA = (d1x * d2x + d1z * d2z) / math.max(0.01, math.sqrt(d1x * d1x + d1z * d1z) * math.sqrt(d2x * d2x + d2z * d2z))
							if cosA < 0.9995 then
								local jd = kit.disc(fStreets, x0, y0 + 0.25 + (s.lift or 0) + 0.28, z0, s.width, 0.6, s.lane and ctx.shade(sc, 0.92) or sc, E.Material.Cobblestone)
								jd.CastShadow = false
							end
						end
					else -- a ramp where the street climbs a tier
						local lowX, lowZ, highY, lowY = x0, z0, math.max(y0, y1), math.min(y0, y1)
						if y0 > y1 then
							lowX, lowZ = x1, z1
						end
						local ux, uz = (lowX - mx) / (seg / 2), (lowZ - mz) / (seg / 2)
						local rise = highY - lowY
						local L = rise * 2.6
						local c = V3.new(mx + ux * L / 2, lowY + rise / 2, mz + uz * L / 2)
						local cf = ctx.lookAt(c, c + V3.new(ux, 0, uz))
						ctx.part("WedgePart", V3.new(s.width, rise, L), cf, sc, fStreets, E.Material.Cobblestone)
						for side = -1, 1, 2 do
							kit.box(fStreets, cf * CF.new(side * (s.width / 2 + 0.8), 0, 0), 1.6, rise + 2, L, ctx.shade(o0.stone, 0.85))
						end
					end
				end
			end
		end
	end

	---------------------------------------------------------------- walls
	local wallCol, roofCol = col(spec.wall), col(spec.wallRoof)
	-- keep the ground in front of every gate clear for its barbican
	for _, g in ipairs(gates) do
		local G = ctx.lookAt(V3.new(g.x, BASE, g.z), g.ix and V3.new(g.x + g.ix, BASE, g.z + g.iz) or V3.new(ox, BASE, oz))
		local depth = BARBICAN.innerZ + BARBICAN.length + BARBICAN.gateDepth
		occupyRect(grid, G * CF.new(0, 0, depth / 2 + 2), BARBICAN.width + 2 * BARBICAN.towerW + 6, depth + 8, 0)
	end
	if spec.drawn then
		-- a wall along a drawn outline (closed) or an inner wall (open), towers at the corners
		local function wallRun(pts, closed, gatesOn)
			local n = #pts
			local H, thick = spec.wallH, 8
			local function nearGate(x, z)
				if gatesOn then
					for _, g in ipairs(gates) do
						if (x - g.x) ^ 2 + (z - g.z) ^ 2 < 30 * 30 then
							return true
						end
					end
				end
				return false
			end
			for i = 1, closed and n or n - 1 do
				local a, b = pts[i], pts[i % n + 1]
				local ax, az, bx, bz = ox + a[1], oz + a[2], ox + b[1], oz + b[2]
				local len = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
				local m = math.max(1, math.ceil(len / 30))
				for s2 = 0, m - 1 do
					local x0, z0 = ax + (bx - ax) * s2 / m, az + (bz - az) * s2 / m
					local x1, z1 = ax + (bx - ax) * (s2 + 1) / m, az + (bz - az) * (s2 + 1) / m
					local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
					occupySeg(grid, x0, z0, x1, z1, 9)
					if not nearGate(mx, mz) then
						local seg = len / m + thick * 0.5
						local cf = ctx.lookAt(V3.new(mx, BASE, mz), V3.new(x1, BASE, z1))
						if isWater(mx, mz) then -- a water gate: the wall rides on an arch over the river
							kit.block(fWalls, cf, 0, 12, 0, thick, H - 12, seg, wallCol)
							kit.block(fWalls, cf, 0, 9, 0, thick * 0.5, 3, seg, ctx.shade(wallCol, 0.7))
						else
							kit.block(fWalls, cf, 0, -10, 0, thick, H + 10, seg, wallCol)
						end
						for c = -1, 1, 2 do
							kit.block(fWalls, cf, 0, H, c * seg * 0.25, thick + 0.6, 4, seg * 0.22, ctx.shade(wallCol, 0.92))
						end
					end
				end
				occupyCircle(grid, ax, az, 14)
				if (closed or i > 1) and not isWater(ax, az) and not nearGate(ax, az) then
					kit.tower(fWalls, CF.new(ax, BASE, az), thick * 2.4, H + 16, ctx.shade(wallCol, 0.95), roofCol)
				end
			end
			if not closed then -- towers at both ends of an inner wall
				for _, q in ipairs({ pts[1], pts[n] }) do
					kit.tower(fWalls, CF.new(ox + q[1], BASE, oz + q[2]), thick * 2.2, H + 12, ctx.shade(wallCol, 0.95), roofCol)
				end
			end
		end
		wallRun(poly, true, true)
		for _, w in ipairs(spec.wallsL) do
			wallRun(w, false, false)
		end
		for _, g in ipairs(gates) do
			local cf = ctx.lookAt(V3.new(g.x, BASE, g.z), V3.new(g.x + g.ix, BASE, g.z + g.iz))
			for side = -1, 1, 2 do
				kit.tower(fWalls, cf * CF.new(side * 18, 0, 0), 16, spec.wallH + 20, ctx.shade(wallCol, 0.97), roofCol)
				kit.block(fWalls, cf, side * 38, -2, 0, 30, spec.wallH + 12, 8, wallCol)
			end
			kit.block(fWalls, cf, 0, spec.wallH + 3, 0, 30, 7, 10, ctx.shade(wallCol, 1.03))
			local bn = kit.block(fWalls, cf, 0, spec.wallH - 12, 6.5, 5, 12, 0.4, col(spec.banner), E.Material.Fabric)
			bn.CanCollide = false
		end
	else
		Towns.ringWall(ctx, fWalls, { x = ox, z = oz }, wallR, spec.wallH, 8, wallCol, roofCol, spec.sides, gateAng, false, col(spec.banner))
		for _, g in ipairs(gates) do
			local cf = ctx.lookAt(V3.new(g.x, BASE, g.z), V3.new(ox, BASE, oz))
			for side = -1, 1, 2 do -- close the gaps between the gate towers and the wall
				kit.block(fWalls, cf, side * 38, -2, 0, 30, spec.wallH + 12, 8, wallCol)
			end
		end
		for k = 0, 89 do
			local a = k / 90 * PI * 2
			occupyCircle(grid, ox + math.cos(a) * wallR, oz + math.sin(a) * wallR, 18)
		end
	end

	---------------------------------------------------------------- street furniture spots
	-- lamps, avenue trees and benches claim their spots before the houses, so no house front
	-- or doorstep ends up on top of them; they are built with the rest of the furniture below
	local spots = {}
	local function spotOk(x, z)
		return (not spec.drawn or insideL(x - ox, z - oz, 12)) and not isWater(x, z) and not inPoi(x, z, 3)
	end
	for _, s in ipairs(streets) do
		if s.avenue then
			local side = 1
			local segs = spec.drawn and #s.pts - 1 or 1
			for k = 1, segs do
				local a, b = s.pts[k], s.pts[k + 1]
				if not spec.drawn then
					a, b = s.pts[1], s.pts[#s.pts]
				end
				local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
				local ux, uz = (b[1] - a[1]) / len, (b[2] - a[2]) / len
				local nx, nz = -uz, ux
				for t = 24, len - 30, 44 do
					local x, z = a[1] + ux * t, a[2] + uz * t
					local lx, lz = x + nx * (s.width / 2 + 2.2) * side, z + nz * (s.width / 2 + 2.2) * side
					if spotOk(lx, lz) and not isWater(x, z) and claimCircle(grid, lx, lz, 1.1) then
						table.insert(spots, { kind = "lamp", x = lx, z = lz, nx = nx * side, nz = nz * side, banner = R(ctx) < 0.4 })
					end
					if s.trees then -- an avenue of trees between the lamps
						for ts = -1, 1, 2 do
							local tx, tz = x + ux * 22 + nx * (s.width / 2 + 5) * ts, z + uz * 22 + nz * (s.width / 2 + 5) * ts
							if spotOk(tx, tz) and claimCircle(grid, tx, tz, 4.5) then
								table.insert(spots, { kind = "tree", x = tx, z = tz })
							end
						end
					end
					side = -side
				end
			end
		elseif s.ring and spec.boulevard and s.ring == spec.rings[spec.boulevard] then
			for k = 1, #s.pts - 1 do
				local a, b = s.pts[k], s.pts[k + 1]
				local x, z = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
				local rr = math.sqrt((x - ox) ^ 2 + (z - oz) ^ 2)
				local tx, tz = ox + (x - ox) * (rr - s.width / 2 - 5) / rr, oz + (z - oz) * (rr - s.width / 2 - 5) / rr
				if spotOk(tx, tz) and claimCircle(grid, tx, tz, 4.5) then
					table.insert(spots, { kind = "tree", x = tx, z = tz })
				end
			end
		end
	end
	for _, g in ipairs(gateAng) do -- benches where the gate roads meet the rings
		for _, rf in ipairs(spec.rings or {}) do
			for side = -1, 1, 2 do
				local a = g + side * 0.07 / rf
				local x, z = ox + math.cos(a) * Rr * rf * 0.9, oz + math.sin(a) * Rr * rf * 0.9
				if spotOk(x, z) then
					local y = groundY(x, z)
					local bcf = ctx.lookAt(V3.new(x, y, z), V3.new(ox, y, oz))
					if claimRect(grid, bcf, 6, 2.4, 0.3) then
						table.insert(spots, { kind = "bench", cf = bcf })
					end
				end
			end
		end
	end

	---------------------------------------------------------------- little squares
	-- here and there a street opens into a small square on one side: a well, a fountain or a
	-- shade tree, market stalls round it, benches, crates and a lamp
	local fSq = ctx.folder("Squares", city)
	do
		local cand = {}
		for _, s in ipairs(streets) do
			if not s.towpath and not s.outside and s.width <= 16 then
				for k = 1, #s.pts - 1 do
					local a, b = s.pts[k], s.pts[k + 1]
					local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
					if len > 1 then
						table.insert(cand, { (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, -(b[2] - a[2]) / len, (b[1] - a[1]) / len, s.width })
					end
				end
			end
		end
		local want = math.max(6, math.floor(Rr * Rr / 36000))
		local placed = {}
		local tries = 0
		local awnings = { rgb(170, 60, 50), rgb(60, 110, 80), rgb(200, 160, 70), rgb(70, 90, 150), rgb(150, 70, 120) }
		while #placed < want and tries < want * 40 and #cand > 0 do
			tries += 1
			local c = cand[1 + math.floor(R(ctx) * #cand) % #cand]
			local r = 17 + R(ctx) * 7
			local sd = R(ctx) < 0.5 and -1 or 1
			local x, z = c[1] + c[3] * sd * (c[5] / 2 + r * 0.6), c[2] + c[4] * sd * (c[5] / 2 + r * 0.6)
			local ok = (if spec.drawn then insideL(x - ox, z - oz, r + 16) else (x - ox) ^ 2 + (z - oz) ^ 2 < (Rr - r - 40) ^ 2) and not inPoi(x, z, r + 8)
			if ok then
				for _, q in ipairs(placed) do
					if (q[1] - x) ^ 2 + (q[2] - z) ^ 2 < 150 * 150 then
						ok = false
					end
				end
			end
			local y = groundY(x, z)
			if ok then
				for a = 0, 7 do
					local px, pz = x + math.cos(a * PI / 4) * r, z + math.sin(a * PI / 4) * r
					if isWater(px, pz) or math.abs(groundY(px, pz) - y) > 0.5 then
						ok = false
					end
				end
			end
			-- the middle must be free of streets and anything else
			if ok and shapeHits(grid, circ(x, z, 7)) then
				ok = false
			end
			if ok then
				table.insert(placed, { x, z })
				local face = ctx.lookAt(V3.new(x, y, z), V3.new(x - c[3] * sd, y, z - c[4] * sd)) -- -Z towards the street
				local pv = kit.plaza(fSq, x, y - 0.1, z, r, ctx.shade(o0.pave, 0.96))
				pv.Name = "Square"
				shapeAdd(grid, circ(x, z, 6.5))
				local kind = R(ctx)
				if kind < 0.35 then -- a well with a little roof
					kit.disc(fSq, x, y + 3, z, 7, 3, ctx.shade(o0.stone, 0.85))
					local wtr = kit.disc(fSq, x, y + 2.6, z, 5.4, 0.3, rgb(60, 100, 120), E.Material.Glass)
					wtr.Transparency = 0.2
					for q = -1, 1, 2 do
						kit.block(fSq, face, q * 2.8, 3, 0, 0.6, 6.4, 0.6, rgb(90, 70, 50), E.Material.Wood)
					end
					kit.gable(fSq, face * CF.new(0, 9.4, 0) * CF.Angles(0, PI / 2, 0), 4, 8, 2.4, ctx.shade(o0.roof, 0.9))
					kit.block(fSq, face, 0, 6.2, 0, 5, 0.5, 0.5, rgb(80, 64, 50), E.Material.Wood)
				elseif kind < 0.6 then -- a small fountain
					kit.disc(fSq, x, y + 2, z, 12, 2, o0.stone)
					local wtr = kit.disc(fSq, x, y + 2.2, z, 10.6, 0.5, rgb(90, 170, 200), E.Material.Glass)
					wtr.Transparency = 0.25
					kit.disc(fSq, x, y + 6, z, 2.4, 4, o0.stone)
					kit.disc(fSq, x, y + 6.6, z, 5, 0.6, o0.stone)
				elseif kind < 0.85 then -- a shade tree in a round bench
					kit.disc(fSq, x, y + 1.6, z, 9, 1.6, ctx.shade(o0.stone, 0.9))
					kit.tree(fSq, x, y + 1.6, z, 1.2, spec.yardTree or "oak", math.floor(x + z))
					for q = 0, 3 do
						kit.bench(fSq, face * CF.Angles(0, q * PI / 2 + PI / 4, 0) * CF.new(0, 0, -6.2) * CF.Angles(0, PI, 0))
					end
				else -- a market cross and a notice board
					kit.block(fSq, face, 0, 0, 0, 4, 2, 4, ctx.shade(o0.stone, 0.85))
					kit.block(fSq, face, 0, 2, 0, 1.2, 12, 1.2, o0.stone)
					kit.block(fSq, face, 0, 10.4, 0, 5, 1.2, 1.2, o0.stone)
					kit.block(fSq, face * CF.new(0, 0, 3), 0, 0, 0, 0.5, 6, 0.5, rgb(90, 70, 50))
					kit.block(fSq, face * CF.new(0, 0, 3.4), 0, 3.4, 0, 4, 2.8, 0.3, rgb(120, 90, 62), E.Material.Wood)
					for q = -1, 1, 2 do
						kit.block(fSq, face * CF.new(q * 1, 0, 3.0), 0, 4, 0, 1.2, 1.4, 0.1, rgb(236, 226, 200)).CastShadow = false
					end
				end
				-- stalls round the back half, facing the middle
				local nst = 1 + math.floor(R(ctx) * 3)
				for q = 1, nst do
					local a = PI * (0.55 + 0.9 * (q - 0.5) / nst) + (R(ctx) - 0.5) * 0.2
					local sp = face * CF.Angles(0, a, 0) * CF.new(0, 0, -(r - 5))
					local scf = ctx.lookAt(sp.Position, V3.new(x, sp.Position.Y, z))
					if claimRect(grid, scf, 11, 7.5, 0.3) then
						kit.stall(fSq, scf, awnings[1 + math.floor(R(ctx) * #awnings) % #awnings])
						if R(ctx) < 0.6 then
							local cc = scf * CF.new(6.6, 0, 1)
							if claimCircle(grid, cc.X, cc.Z, 1.8) then
								kit.crate(fSq, cc * CF.Angles(0, R(ctx), 0), 2.4)
							end
						end
					end
				end
				for q = 1, 2 do -- benches and barrels on the open side
					local a = PI * (1.55 + (q - 1.5) * 0.5)
					local bp = face * CF.Angles(0, a, 0) * CF.new(0, 0, -(r - 4))
					local bcf = ctx.lookAt(bp.Position, V3.new(x, bp.Position.Y, z)) * CF.Angles(0, PI, 0)
					if claimRect(grid, bcf, 6, 2.4, 0.3) then
						kit.bench(fSq, bcf)
					end
				end
				local lp = face * CF.new(r - 3, 0, 0)
				if claimCircle(grid, lp.X, lp.Z, 1.1) then
					kit.lamp(fSq, lp.X, y, lp.Z)
				end
				shapeAdd(grid, circ(x, z, r - 2)) -- the rest of the square stays open
			end
		end
	end

	---------------------------------------------------------------- districts of houses
	local function styleAt(x, z)
		local lx, lz = x - ox, z - oz
		local rf = math.sqrt(lx * lx + lz * lz) / Rr
		local a = math.atan2(lz, lx)
		for _, d in ipairs(spec.districts or {}) do
			local ok = true
			if d.boxL then
				ok = lx > math.min(d.boxL[1], d.boxL[3]) and lx < math.max(d.boxL[1], d.boxL[3]) and lz > math.min(d.boxL[2], d.boxL[4]) and lz < math.max(d.boxL[2], d.boxL[4])
			end
			if ok and d.a0 then
				local da = ((a - d.a0) % (2 * PI))
				ok = da <= ((d.a1 - d.a0) % (2 * PI))
			end
			if ok and d.r0 and rf < d.r0 then
				ok = false
			end
			if ok and d.r1 and rf > d.r1 then
				ok = false
			end
			if ok and d.zMax and lz > d.zMax then
				ok = false
			end
			if ok then
				return HSTYLE[d.style], d
			end
		end
		return HSTYLE[spec.style]
	end
	local limit = wallR - 22
	local houses = {}
	for _, s in ipairs(streets) do
		for k = 1, #s.pts - 1 do
			local a, b = s.pts[k], s.pts[k + 1]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local len = math.sqrt(dx * dx + dz * dz)
			local ux, uz = dx / len, dz / len
			local t = 3
			while t < len - 3 do
				local st = styleAt(a[1] + ux * t, a[2] + uz * t)
				local sz = st.size
				local w = sz[1] + R(ctx) * (sz[2] - sz[1])
				local d = sz[3] + R(ctx) * (sz[4] - sz[3])
				for side = -1, 1, 2 do
					for row = 0, 2 do
						local off = s.width / 2 + 5 + d / 2 + row * (d + 6)
						local x = a[1] + ux * (t + w / 2) - uz * off * side
						local z = a[2] + uz * (t + w / 2) + ux * off * side
						local rr = math.sqrt((x - ox) ^ 2 + (z - oz) ^ 2)
						local fits
						if spec.drawn then
							fits = insideL(x - ox, z - oz, math.max(w, d) * 0.72 + 6)
						else
							fits = rr + d / 2 < limit
						end
						if fits and not inPoi(x, z, d / 2 + 4) then
							local gy = groundY(x, z)
							local cf = ctx.lookAt(V3.new(x, gy, z), V3.new(x + uz * side * 10, gy, z - ux * side * 10))
							local frontReach = row == 0 and 2.2 or 0.6
							if not footprintHits(grid, cf, w + 2.8, d + 2.4, 0.3, frontReach) then
								local okGround = not isWater(x, z)
								for _, c in ipairs({ { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }) do
									local p = cf * V3.new(c[1] * w / 2, 0, c[2] * d / 2)
									if isWater(p.X, p.Z) or math.abs(groundY(p.X, p.Z) - gy) > 0.5 then
										okGround = false
									end
								end
								if okGround then
									occupyRect(grid, cf, w + 2.8, d + 2.4, 0.3, frontReach)
									local st2 = styleAt(x, z)
									local lit = R(ctx) < (st2.lit or 0.3)
									local win = st2.window and col(st2.window) or (lit and rgb(255, 200, 120) or rgb(60, 70, 88))
									local ho = {
										w = w, d = d, h = sz[5] + R(ctx) * (sz[6] - sz[5]), roofH = w * (st2.roofMul or 0.5),
										storeys = (R(ctx) < (st2.storeys or 0)) and 2 or 1,
										wall = col(pick(ctx, st2.walls)), roof = col(pick(ctx, st2.roofs)), trim = col(st2.trim),
										window = win, lit = lit, timber = R(ctx) < (st2.timber or 0), chimney = R(ctx) < 0.35,
									}
									local hf = houseFolder(x, z)
									local topY = Towns.house(ctx, hf, cf, ho)
									ho.lite = row > 0
									decorateHouse(kit, ctx, hf, cf, ho)
									table.insert(houses, { cf = cf, w = w, d = d, h = ho.h, eave = 1.6 + math.max(ho.h, 12) + (ho.storeys == 2 and 12 or 0), top = topY,
										row = row, street = s, side = side, folder = hf, wall = ho.wall })
								end
							end
						end
					end
				end
				t += w + 3 + R(ctx) * 4
			end
		end
	end

	---------------------------------------------------------------- back-lot houses
	-- the deep middles of blocks that no street reaches get houses too, facing the nearest street
	do
		local SC = 48
		local hash = {}
		for _, s in ipairs(streets) do
			if not s.outside and not s.towpath then
				for k = 1, #s.pts - 1 do
					local a, b = s.pts[k], s.pts[k + 1]
					local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
					for tt = 0, len, 12 do
						local x, z = a[1] + (b[1] - a[1]) * tt / math.max(len, 0.01), a[2] + (b[2] - a[2]) * tt / math.max(len, 0.01)
						local kk = math.floor(x / SC) * 100003 + math.floor(z / SC)
						hash[kk] = hash[kk] or {}
						table.insert(hash[kk], { x, z })
					end
				end
			end
		end
		for zz = -Rr, Rr, 21 do
			for xx = -Rr, Rr, 21 do
				local x, z = ox + xx + (R(ctx) - 0.5) * 6, oz + zz + (R(ctx) - 0.5) * 6
				local rr = math.sqrt((x - ox) ^ 2 + (z - oz) ^ 2)
				local inside = if spec.drawn then insideL(x - ox, z - oz, 18) else (rr < Rr - 40 and rr > centreR + 10)
				if inside and R(ctx) < 0.8 and not isWater(x, z) and not inPoi(x, z, 14) then
					local best, bd = nil, 90
					local ci, cj = math.floor(x / SC), math.floor(z / SC)
					for i = -2, 2 do
						for j = -2, 2 do
							for _, q in ipairs(hash[(ci + i) * 100003 + cj + j] or {}) do
								local dd = math.sqrt((q[1] - x) ^ 2 + (q[2] - z) ^ 2)
								if dd < bd then
									best, bd = q, dd
								end
							end
						end
					end
					if best and bd > 16 then
						local st = styleAt(x, z)
						local sz = st.size
						local w = sz[1] + R(ctx) * (sz[2] - sz[1])
						local d = sz[3] + R(ctx) * (sz[4] - sz[3])
						local gy = groundY(x, z)
						local cf = ctx.lookAt(V3.new(x, gy, z), V3.new(best[1], gy, best[2]))
						if not footprintHits(grid, cf, w + 2.8, d + 2.4, 0.3, 0.6) then
							local okGround = true
							for _, c in ipairs({ { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }) do
								local p = cf * V3.new(c[1] * (w / 2 + 1), 0, c[2] * (d / 2 + 1))
								if isWater(p.X, p.Z) or math.abs(groundY(p.X, p.Z) - gy) > 0.5 then
									okGround = false
								end
							end
							if okGround then
								occupyRect(grid, cf, w + 2.8, d + 2.4, 0.3, 0.6)
								local lit = R(ctx) < (st.lit or 0.3)
								local ho = {
									w = w, d = d, h = sz[5] + R(ctx) * (sz[6] - sz[5]), roofH = w * (st.roofMul or 0.5),
									storeys = (R(ctx) < (st.storeys or 0)) and 2 or 1,
									wall = col(pick(ctx, st.walls)), roof = col(pick(ctx, st.roofs)), trim = col(st.trim),
									window = st.window and col(st.window) or (lit and rgb(255, 200, 120) or rgb(60, 70, 88)), lit = lit,
									timber = R(ctx) < (st.timber or 0), chimney = R(ctx) < 0.35, lite = true,
								}
								local hf = houseFolder(x, z)
								Towns.house(ctx, hf, cf, ho)
								decorateHouse(kit, ctx, hf, cf, ho)
							end
						end
					end
				end
			end
		end
	end

	---------------------------------------------------------------- yards
	-- the ground the lots left empty becomes back yards: trees, vegetable beds, washing,
	-- woodpiles, sheds, wells, carts, hedges and fences. Each thing claims its own footprint.
	local cloths = { rgb(236, 232, 220), rgb(200, 210, 226), rgb(220, 190, 170), rgb(180, 70, 60), rgb(110, 140, 180), rgb(220, 206, 140) }
	local function washing(f, cf, len, y0)
		-- a line from x = -len/2 to len/2 at height y0, with cloths pegged on it
		local ln = kit.block(f, cf, 0, y0, 0, len, 0.15, 0.15, rgb(200, 196, 186))
		ln.CanCollide = false
		ln.CastShadow = false
		local n = math.floor(len / 3)
		for q = 1, n do
			if R(ctx) < 0.7 then
				local hgt = 1.4 + R(ctx) * 1.4
				local cl = kit.block(f, cf, -len / 2 + (q - 0.5) * len / n, y0 - hgt, 0, 1.8 + R(ctx) * 0.6, hgt, 0.12, cloths[1 + math.floor(R(ctx) * #cloths) % #cloths], E.Material.Fabric)
				cl.CanCollide = false
				cl.CastShadow = false
			end
		end
	end
	for zz = -Rr, Rr, 14 do
		for xx = -Rr, Rr, 14 do
			local x, z = ox + xx + 7 + (R(ctx) - 0.5) * 5, oz + zz + 7 + (R(ctx) - 0.5) * 5
			local rr = math.sqrt((x - ox) ^ 2 + (z - oz) ^ 2)
			local y = groundY(x, z)
			if (if spec.drawn then insideL(x - ox, z - oz, 14) else (rr < Rr - 30 and rr > centreR + 10)) and not isWater(x, z) and not inPoi(x, z, 6)
				and math.abs(groundY(x + 6, z) - y) < 0.5 and math.abs(groundY(x - 6, z) - y) < 0.5 and math.abs(groundY(x, z + 6) - y) < 0.5 and math.abs(groundY(x, z - 6) - y) < 0.5 then
				local roll = R(ctx)
				local fy = houseFolder(x, z)
				local cf = CF.new(x, y, z) * CF.Angles(0, math.floor(R(ctx) * 4) * PI / 2 + (R(ctx) - 0.5) * 0.3, 0)
				if roll < 0.16 then
					local sc = 0.8 + R(ctx) * 0.5
					if claimCircle(grid, x, z, 4 * sc) then
						kit.tree(fy, x, y, z, sc, spec.yardTree or (R(ctx) < 0.3 and "birch" or "oak"), math.floor(x + z * 3))
					end
				elseif roll < 0.23 then
					if claimCircle(grid, x, z, 2.4) then
						ctx.plant("bush", x, z, 1, fy, math.floor(x * 3 + z), y)
					end
				elseif roll < 0.3 then -- a vegetable bed
					if claimRect(grid, cf, 10, 7, 0.4) then
						kit.block(fy, cf, 0, -0.2, 0, 10, 0.6, 7, rgb(96, 72, 50), E.Material.Ground).CastShadow = false
						local green = pick(ctx, { rgb(80, 140, 60), rgb(110, 150, 60), rgb(70, 120, 70) })
						for q = -1, 1 do
							kit.block(fy, cf, 0, 0.4, q * 2.2, 9, 0.9, 1.2, green, E.Material.Grass).CastShadow = false
						end
					end
				elseif roll < 0.36 then -- washing on a line between two posts
					if claimRect(grid, cf, 9, 3, 0.3) then
						for q = -1, 1, 2 do
							kit.block(fy, cf, q * 4.2, 0, 0, 0.4, 7, 0.4, rgb(100, 80, 60), E.Material.Wood)
						end
						washing(fy, cf, 8.4, 6.6)
					end
				elseif roll < 0.4 then -- a woodpile with a chopping block
					if claimRect(grid, cf, 6, 4, 0.3) then
						kit.block(fy, cf, 0, 0, 0.8, 5.4, 2.6, 1.8, rgb(118, 84, 56), E.Material.WoodPlanks)
						kit.cyl(fy, cf * CF.new(1.2, 0.8, -1.4) * CF.Angles(0, 0, PI / 2), 1.6, 1.8, rgb(140, 104, 70), E.Material.Wood)
					end
				elseif roll < 0.44 then -- a shed
					if claimRect(grid, cf, 8, 7, 0.4) then
						kit.block(fy, cf, 0, 0, 0, 7, 6, 6, rgb(130, 100, 70), E.Material.WoodPlanks)
						kit.gable(fy, cf * CF.new(0, 6, 0), 8, 7, 3, ctx.shade(o0.roof, 0.9))
					end
				elseif roll < 0.46 then -- a well
					if claimCircle(grid, x, z, 4.2) then
						kit.block(fy, cf, 0, 0, 0, 6, 3, 6, ctx.shade(o0.stone, 0.8))
						kit.block(fy, cf, 0, 3, 0, 0.6, 6, 0.6, rgb(90, 70, 50))
						kit.block(fy, cf, 0, 8.4, 0, 7, 0.8, 3, ctx.shade(o0.roof, 0.9))
					end
				elseif roll < 0.49 then -- a hand cart
					if claimRect(grid, cf, 6, 10, 0.3) then
						kit.block(fy, cf, 0, 1.6, 0, 5, 2.4, 9, rgb(120, 90, 60), E.Material.Wood)
						for s2 = -1, 1, 2 do
							kit.cyl(fy, cf * CF.new(s2 * 3, 2, 2.6), 0.8, 4, rgb(80, 60, 44), E.Material.Wood)
						end
						if R(ctx) < 0.5 then
							kit.block(fy, cf, 0, 4, 0.5, 4, 1.6, 5, rgb(214, 190, 110), E.Material.Grass) -- a load of hay
						end
					end
				elseif roll < 0.54 then -- a hedge
					if claimRect(grid, cf, 12, 3, 0.2) then
						kit.block(fy, cf, 0, 0, 0, 12, 3, 3, rgb(52, 92, 52))
					end
				elseif roll < 0.58 then -- a stretch of fence
					if claimRect(grid, cf, 10, 1.2, 0.2) then
						for q = -1, 1 do
							kit.block(fy, cf, q * 4.6, 0, 0, 0.5, 3.4, 0.5, rgb(110, 86, 62), E.Material.Wood)
						end
						for q = 0, 1 do
							kit.block(fy, cf, 0, 1.2 + q * 1.4, 0, 9.6, 0.35, 0.25, rgb(130, 102, 74), E.Material.Wood)
						end
					end
				elseif roll < 0.6 then -- a bench under the eaves
					if claimRect(grid, cf, 6, 2.4, 0.3) then
						kit.bench(fy, cf)
					end
				end
			end
		end
	end

	---------------------------------------------------------------- washing across the lanes
	-- between two houses that face each other across a narrow street
	do
		local fronts = {}
		local function fkey(x, z)
			return math.floor(x / 12) * 100003 + math.floor(z / 12)
		end
		for _, hh in ipairs(houses) do
			if hh.row == 0 then
				local p = hh.cf * V3.new(0, 0, -hh.d / 2)
				hh.fx, hh.fz = p.X, p.Z
				local k = fkey(p.X, p.Z)
				fronts[k] = fronts[k] or {}
				table.insert(fronts[k], hh)
			end
		end
		for _, hh in ipairs(houses) do
			if hh.row == 0 and hh.street.width <= 14 and not hh.street.avenue and R(ctx) < 0.3 then
				local lv = hh.cf.LookVector
				local gap = hh.street.width + 10
				local tx, tz = hh.fx + lv.X * gap, hh.fz + lv.Z * gap
				local best, bd = nil, 7
				for i = -1, 1 do
					for j = -1, 1 do
						for _, o2 in ipairs(fronts[fkey(tx, tz) + i * 100003 + j] or {}) do
							local dd = math.sqrt((o2.fx - tx) ^ 2 + (o2.fz - tz) ^ 2)
							local lv2 = o2.cf.LookVector
							if o2 ~= hh and dd < bd and lv2.X * lv.X + lv2.Z * lv.Z < -0.8 then
								best, bd = o2, dd
							end
						end
					end
				end
				if best and not best.washed then
					hh.washed, best.washed = true, true
					local y = groundY(hh.fx, hh.fz) + math.min(hh.eave, best.eave) - 1.2
					local a, b = V3.new(hh.fx, y, hh.fz), V3.new(best.fx, y, best.fz)
					local len = (b - a).Magnitude
					local wcf = ctx.lookAt((a + b) / 2, b) * CF.Angles(0, PI / 2, 0)
					washing(hh.folder, wcf * CF.new(0, -y, 0), len, y)
				end
			end
		end
	end

	---------------------------------------------------------------- bunting over the avenues
	do
		local flagCols = { o0.accent, o0.gold, rgb(236, 232, 220), ctx.shade(o0.roof, 1.2) }
		for _, s in ipairs(streets) do
			if s.avenue and s.width >= 14 then
				for k = 1, #s.pts - 1 do
					local a, b = s.pts[k], s.pts[k + 1]
					local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
					local ux, uz = (b[1] - a[1]) / len, (b[2] - a[2]) / len
					local nx, nz = -uz, ux
					for tt = 70, len - 40, 130 do
						if R(ctx) < 0.45 then
							local x, z = a[1] + ux * tt, a[2] + uz * tt
							local off = s.width / 2 + 2.2
							local px1, pz1, px2, pz2 = x + nx * off, z + nz * off, x - nx * off, z - nz * off
							if spotOk(px1, pz1) and spotOk(px2, pz2) and not isWater(x, z) and not gridHit(grid, px1, pz1, 0.6) and not gridHit(grid, px2, pz2, 0.6) then
								occupyCircle(grid, px1, pz1, 0.6)
								occupyCircle(grid, px2, pz2, 0.6)
								local y = groundY(x, z)
								for _, pp in ipairs({ { px1, pz1 }, { px2, pz2 } }) do
									kit.box(fProps, CF.new(pp[1], y + 8, pp[2]), 0.6, 16, 0.6, rgb(90, 70, 52), E.Material.Wood)
								end
								local span = off * 2
								local bcf = ctx.lookAt(V3.new(x, y + 15, z), V3.new(px1, y + 15, pz1)) * CF.Angles(0, PI / 2, 0)
								-- the rope sags the same way as its flags (it was one straight bar, so the
								-- middle flags hung a stud below it)
								local function sagAt(fx)
									return 1.2 * (1 - (2 * fx / span) ^ 2)
								end
								for q = 0, 5 do
									local x0, x1 = -span / 2 + q * span / 6, -span / 2 + (q + 1) * span / 6
									local p0 = bcf * V3.new(x0, -sagAt(x0), 0)
									local p1 = bcf * V3.new(x1, -sagAt(x1), 0)
									local rope = kit.box(fProps, ctx.lookAt((p0 + p1) / 2, p1), 0.12, 0.12, (p1 - p0).Magnitude + 0.1, rgb(200, 190, 170))
									rope.CanCollide = false
								end
								local nf = math.floor(span / 2.6)
								for q = 1, nf do
									local fx = -span / 2 + (q - 0.5) * span / nf
									local sag = 1.2 * (1 - (2 * fx / span) ^ 2)
									local fl = ctx.part("WedgePart", V3.new(0.1, 1.8, 1.4), bcf * CF.new(fx, -0.9 - sag, 0) * CF.Angles(PI, 0, 0) * CF.Angles(0, PI / 2, 0),
										flagCols[1 + q % #flagCols], fProps, E.Material.Fabric)
									fl.CanCollide = false
									fl.CastShadow = false
								end
							end
						end
					end
				end
			end
		end
	end

	---------------------------------------------------------------- boats
	-- rowboats moored in the water near the banks, never under a bridge or on a quay
	if spec.water then
		local fB = ctx.folder("Boats", city)
		local hullCol = spec.boatCol and col(spec.boatCol) or rgb(110, 80, 56)
		local n = 0
		for _ = 1, 3000 do
			if n >= (spec.boats or 36) then
				break
			end
			local x, z = ox + (R(ctx) * 2 - 1) * (Rr + 40), oz + (R(ctx) * 2 - 1) * (Rr + 40)
			if isWater(x, z) then
				local best, bd = nil, nil
				for a = 0, 15 do
					local ang = a / 16 * PI * 2
					for dd = 2, 34, 2 do
						if not isWater(x + math.cos(ang) * dd, z + math.sin(ang) * dd) then
							if not bd or dd < bd then
								best, bd = ang, dd
							end
							break
						end
					end
				end
				if bd and bd >= 10 and bd <= 24 then
					local wy = BASE - 3
					local p0 = V3.new(x, wy, z)
					local bcf = ctx.lookAt(p0, p0 + V3.new(-math.sin(best), 0, math.cos(best))) -- along the bank
					if claimRect(grid, bcf, 4.6, 13, 0.4) then
						n += 1
						kit.block(fB, bcf, 0, -0.6, 0, 4, 1.8, 9, hullCol, E.Material.WoodPlanks)
						for q = -1, 1, 2 do
							ctx.part("WedgePart", V3.new(4, 1.8, 2), bcf * CF.new(0, 0.3, q * 5.5) * CF.Angles(0, q > 0 and PI or 0, 0), hullCol, fB, E.Material.WoodPlanks)
						end
						kit.block(fB, bcf, 0, 1.0, 0, 3.4, 0.3, 1.2, rgb(150, 116, 80), E.Material.Wood)
						kit.box(fB, bcf * CF.new(1.4, 1.4, 1) * CF.Angles(0.15, 0.3, 0), 0.3, 0.3, 8, rgb(150, 116, 80), E.Material.Wood)
						if R(ctx) < 0.4 then
							kit.barrel(fB, bcf * CF.new(0, 0.3, -2.6))
						end
					end
				end
			end
		end
	end

	---------------------------------------------------------------- street furniture
	for i2, sp in ipairs(spots) do
		if sp.kind == "tree" then
			kit.tree(fProps, sp.x, groundY(sp.x, sp.z), sp.z, 0.85, spec.avenueTree or "oak", i2 * 7)
		elseif sp.kind == "lamp" then
			local y = groundY(sp.x, sp.z)
			kit.lamp(fProps, sp.x, y, sp.z)
			if sp.banner then
				local bcf = ctx.lookAt(V3.new(sp.x, y, sp.z), V3.new(sp.x + sp.nx, y, sp.z + sp.nz))
				kit.block(fProps, bcf, 0, 7, 0.9, 3, 5.5, 0.3, o0.accent, E.Material.Fabric).CastShadow = false
			end
		elseif sp.kind == "bench" then
			kit.bench(fProps, sp.cf)
		end
	end

	---------------------------------------------------------------- outskirts of a drawn city: fields and woods
	if spec.drawn and spec.fields then
		local fOut = ctx.folder("Outskirts", city)
		local CELL = 56
		local fc = spec.fields
		for zz = -extent, extent - CELL, CELL do
			for xx = -extent, extent - CELL, CELL do
				local cx, cz = xx + CELL / 2, zz + CELL / 2
				local x, z = ox + cx, oz + cz
				local nearGate = false
				for _, g in ipairs(gates) do
					if (x - g.x) ^ 2 + (z - g.z) ^ 2 < 90 * 90 then
						nearGate = true
					end
				end
				if cx * cx + cz * cz < (extent - 36) ^ 2 and not pip(cx, cz, poly) and distLine(cx, cz, poly, true) > 46 and not nearGate and not isWater(x, z) then
					local forest = false
					for _, fz in ipairs(spec.forestsL) do
						if (cx - fz[1]) ^ 2 + (cz - fz[2]) ^ 2 < fz[3] ^ 2 then
							forest = true
						end
					end
					if forest then
						for k = 1, 4 do
							local tx, tz = x + (R(ctx) - 0.5) * CELL, z + (R(ctx) - 0.5) * CELL
							if not isWater(tx, tz) and not gridHit(grid, tx, tz, 4) then
								kit.tree(fOut, tx, BASE, tz, 1.1 + R(ctx) * 0.7, R(ctx) < 0.35 and "pine" or "oak", math.floor(tx * 3 + tz))
							end
						end
					else
						local clear = true
						for _, c in ipairs({ { 0, 0 }, { -24, -24 }, { 24, -24 }, { -24, 24 }, { 24, 24 } }) do
							if gridHit(grid, x + c[1], z + c[2], 3) or isWater(x + c[1], z + c[2]) then
								clear = false
							end
						end
						if clear and R(ctx) < 0.85 then
							local cf = CF.new(x, BASE, z) * CF.Angles(0, (R(ctx) < 0.5 and 0 or PI / 2) + (R(ctx) - 0.5) * 0.12, 0)
							local base = kit.block(fOut, cf, 0, -0.7, 0, CELL - 6, 1, CELL - 6, col(pick(ctx, fc.cols)), E.Material.Grass)
							base.CastShadow = false
							if R(ctx) < 0.75 then
								local rc = col(pick(ctx, fc.rows))
								for row = -2, 2 do
									local rp = kit.block(fOut, cf, row * 9, 0.2, 0, 3.4, 1.4, CELL - 12, rc, E.Material.Grass)
									rp.CastShadow = false
								end
							elseif R(ctx) < 0.5 then
								kit.tree(fOut, x + (R(ctx) - 0.5) * 30, BASE, z + (R(ctx) - 0.5) * 30, 1, "oak", math.floor(x + z))
							end
						end
					end
				end
			end
		end
	end

	---------------------------------------------------------------- barbicans (always in Workspace)
	-- Each gate has a barbican in front of it: outer gate -> a walled courtyard about 40 studs
	-- long -> the inner gate into the city. Players arriving from the overworld appear in the
	-- courtyard with the inner gate shut while the city loads; then its portcullis lifts and the
	-- doors swing open on the street beyond. The outer gate stays shut: walking up to it takes
	-- you back out. Frame G: origin on the wall line, -Z into the city, +Z out along the road.
	local B = Cities.BARBICAN
	local exits = {}
	local guardCol = col(spec.banner)
	for _, g in ipairs(gates) do
		local m = ctx.Instance.new("Model")
		m.Name = g.name
		m.Parent = gatehouses
		local G = ctx.lookAt(V3.new(g.x, BASE, g.z), g.ix and V3.new(g.x + g.ix, BASE, g.z + g.iz) or V3.new(ox, BASE, oz))
		local dark, trimC = ctx.shade(wallCol, 0.8), ctx.shade(wallCol, 0.9)
		local wood, iron = rgb(104, 74, 50), rgb(54, 52, 56)
		local z0, z1 = B.innerZ, B.innerZ + B.length -- courtyard
		local hw = B.width / 2
		local L = B.length
		local outerZ = z1 + B.gateDepth -- outer face of the outer gatehouse
		-- floor: the road runs through the courtyard
		local floor = kit.block(m, G, 0, -1.2, (z0 + outerZ) / 2, B.width + 2, 1.3, outerZ - z0 + 2, ctx.shade(o0.pave, 0.9), E.Material.Cobblestone)
		floor.Name = "GatehouseFloor"
		kit.block(m, G, 0, -1.0, (z0 + outerZ) / 2, 12, 1.15, outerZ - z0 + 2, ctx.shade(o0.street or o0.pave, 0.82), E.Material.Cobblestone).CastShadow = false
		-- side walls with a wall-walk and battlements
		for side = -1, 1, 2 do
			kit.block(m, G, side * (hw + 1.75), -4, (z0 + z1) / 2, 3.5, B.wallH + 4, L, wallCol)
			kit.block(m, G, side * (hw + 0.6), B.wallH - 1.2, (z0 + z1) / 2, 2.6, 1.2, L, trimC) -- walk edge
			for c = 0, math.floor(L / 6) - 1 do
				kit.block(m, G, side * (hw + 2.9), B.wallH, z0 + 3 + c * 6, 1.2, 3.2, 3, wallCol)
			end
			-- buttresses and torches along the inside
			for t = 0, 2 do
				local tz = z0 + 6 + t * (L - 12) / 2
				kit.block(m, G, side * (hw - 0.4), 0, tz, 1.6, B.wallH - 2, 3, dark)
				kit.torch(m, G * CF.new(side * (hw - 1.6), 8.5, tz) * CF.Angles(0, 0, side * 0.25), t ~= 1)
			end
			-- banners between the buttresses
			for t = 0, 1 do
				local bz = z0 + 6 + (t + 0.5) * (L - 12) / 2
				local bn = kit.block(m, G, side * (hw - 0.3), 9, bz, 0.3, 10, 5, guardCol, E.Material.Fabric)
				bn.CastShadow = false
				kit.block(m, G, side * (hw - 0.3), 19, bz, 0.4, 0.4, 6, iron)
			end
		end
		-- the inner gate: two piers, an arch, doors and a portcullis (the doors and portcullis are
		-- templates; each player's own copies open, see CityGates.client.lua)
		local gw, gh = ctx.towns.SCALE.gateDoor.w, ctx.towns.SCALE.gateDoor.h
		for side = -1, 1, 2 do
			kit.block(m, G, side * (gw / 2 + 2.5), -2, z0 + 1.8, 5, gh + 8, 5.6, trimC)
			kit.block(m, G, side * ((hw + gw / 2 + 5) / 2), -2, z0 + 1.8, hw - gw / 2 - 5 + 0.1, B.wallH + 2, 5.4, wallCol)
		end
		kit.block(m, G, 0, gh, z0 + 1.8, gw + 10, 6, 5.8, trimC)
		-- above the arch the front rises to the city wall's height, closing the city gate's passage
		local frontH = math.max(B.wallH, spec.wallH + 5)
		kit.block(m, G, 0, gh + 6, z0 + 1.8, B.width + 7, frontH - gh - 6, 5.4, wallCol)
		for c = 0, 4 do
			kit.block(m, G, -B.width / 2 + 1 + c * (B.width - 2) / 4, frontH, z0 + 1.8, 2.6, 3, 5.4, wallCol)
		end
		local sign = kit.sign(m, G * CF.new(0, gh + 3, z0 + 4.2), gw + 4, 3.4, string.upper(name), rgb(60, 46, 34))
		sign.Name = "CitySign"
		local function template(p, kind, hinge)
			p.Transparency = 1
			p.CanCollide = false
			p.CanQuery = false
			p.CastShadow = false
			p:SetAttribute("City", name)
			p:SetAttribute("Gate", g.name)
			p:SetAttribute("ShownTransparency", 0)
			if kind == "Lift" then
				p:SetAttribute("Kind", "Lift")
				p:SetAttribute("LiftHeight", gh - 1)
			else
				p:SetAttribute("Hinge", hinge)
			end
			p:AddTag("CityGateDoor")
		end
		for side = -1, 1, 2 do
			local leaf = ctx.part("Part", V3.new(gw / 2, gh, 1.2), G * CF.new(side * gw / 4, gh / 2, z0 + 0.6), wood, m, E.Material.WoodPlanks)
			leaf.Name = "DoorTemplate"
			template(leaf, "Swing", side < 0 and "L" or "R")
		end
		for k = 0, 6 do -- portcullis bars, on the courtyard side of the doors
			local bar = ctx.part("Part", V3.new(0.6, gh, 0.6), G * CF.new(-gw / 2 + 0.6 + k * (gw - 1.2) / 6, gh / 2, z0 + 3.2), iron, m, E.Material.Metal)
			bar.Name = "PortcullisTemplate"
			template(bar, "Lift")
		end
		for k = 1, 3 do
			local rail = ctx.part("Part", V3.new(gw, 0.5, 0.7), G * CF.new(0, k * gh / 4, z0 + 3.2), iron, m, E.Material.Metal)
			rail.Name = "PortcullisTemplate"
			template(rail, "Lift")
		end
		-- the outer gatehouse: two towers, a shut gate with its portcullis down, a road sign
		local oz0 = z1
		for side = -1, 1, 2 do
			kit.tower(m, G * CF.new(side * (hw + 3), 0, oz0 + B.gateDepth / 2), B.towerW, B.wallH + 10, ctx.shade(wallCol, 0.95), roofCol)
			kit.block(m, G, side * (gw / 2 + 2), -2, oz0 + B.gateDepth / 2, 4, gh + 6, B.gateDepth, trimC)
		end
		kit.block(m, G, 0, gh, oz0 + B.gateDepth / 2, gw + 4.6, B.wallH - gh + 2, B.gateDepth - 0.6, wallCol)
		kit.block(m, G, 0, gh - 0.5, oz0 + 1, gw + 2, 1, 2, dark)
		for k = 0, 6 do
			kit.block(m, G, -gw / 2 + 0.6 + k * (gw - 1.2) / 6, 0, oz0 + 1.6, 0.6, gh, 0.6, iron, E.Material.Metal)
		end
		for k = 1, 3 do
			kit.block(m, G, 0, k * gh / 4, oz0 + 1.6, gw, 0.5, 0.7, iron, E.Material.Metal)
		end
		for side = -1, 1, 2 do
			kit.block(m, G, side * gw / 4, 0, oz0 + B.gateDepth / 2 + 1, gw / 2, gh, 1.2, wood, E.Material.WoodPlanks)
		end
		local out = kit.sign(m, G * CF.new(0, gh + 2.5, oz0 - 0.4) * CF.Angles(0, PI, 0), 14, 3, "To the road", rgb(60, 46, 34))
		out.Name = "RoadSign"
		-- guards: two at each gate, facing the courtyard
		for side = -1, 1, 2 do
			kit.guard(m, G * CF.new(side * (gw / 2 + 3.4), 0, z0 + 7) * CF.Angles(0, PI, 0), guardCol)
			kit.guard(m, G * CF.new(side * (gw / 2 + 3.4), 0, z1 - 4), guardCol)
		end
		-- life in the courtyard: a bench, barrels, crates, a trough, a weapon rack, hay
		kit.bench(m, G * CF.new(-(hw - 2.4), 0, (z0 + z1) / 2) * CF.Angles(0, PI / 2, 0))
		kit.barrel(m, G * CF.new(hw - 2.2, 0, z0 + 13))
		kit.barrel(m, G * CF.new(hw - 2.2, 0, z0 + 16.2))
		kit.crate(m, G * CF.new(hw - 2.4, 0, z0 + 19.6) * CF.Angles(0, 0.3, 0), 2.8)
		kit.block(m, G, -(hw - 2.2), 0, z1 - 12, 2.4, 2.2, 6, ctx.shade(o0.stone, 0.9))
		local water = kit.block(m, G, -(hw - 2.2), 1.9, z1 - 12, 1.8, 0.2, 5.4, rgb(70, 120, 150), E.Material.Glass)
		water.Transparency = 0.2
		kit.block(m, G, hw - 1.2, 0, z1 - 14, 0.6, 5, 6, wood) -- weapon rack
		for k = 0, 3 do
			kit.block(m, G, hw - 1.9, 0, z1 - 16.4 + k * 1.6, 0.3, 6.5, 0.3, rgb(120, 96, 70))
		end
		kit.block(m, G, hw - 2.6, 0, z1 - 7, 3, 2.4, 3.6, rgb(206, 180, 100), E.Material.Grass).CastShadow = false
		-- markers and triggers
		local arrive = ctx.part("Part", V3.new(2, 0.2, 2), G * CF.new(0, 0.1, (z0 + z1) / 2 + 4), rgb(255, 255, 255), m)
		arrive.Name = "Arrive"
		local inner = ctx.part("Part", V3.new(2, 0.2, 2), G * CF.new(0, 0.1, -60), rgb(255, 255, 255), m)
		inner.Name = "Inner"
		local exit = ctx.part("Part", V3.new(gw + 2, 12, 4), G * CF.new(0, 6, z1 - 2.5), rgb(255, 255, 255), m)
		exit.Name = "ExitTrigger"
		exit.CanTouch = true
		exit:SetAttribute("City", name)
		exit:SetAttribute("Gate", g.name)
		exit:AddTag("CityGateExit")
		for _, p in ipairs({ arrive, inner, exit }) do
			p.Transparency = 1
			p.CanQuery = false
			p.CastShadow = false
			p.CanCollide = false
		end
		pcall(function()
			m.ModelStreamingMode = E.ModelStreamingMode.Atomic
		end)
		g.outer = G * CF.new(0, 0, outerZ) -- the outer face, facing out along -Z of this frame
		g.G = G
		table.insert(exits, { trigger = exit, angle = g.angle, name = g.name, G = G })
	end

	ctx.houseLog = nil
	return { city = city, gatehouses = gatehouses, gates = gates, exits = exits, houses = houseLog, origin = V3.new(ox, BASE, oz), spec = spec }
end

Cities.POI = POI

return Cities
