--!nocheck
-- Elysium: low-poly world builder.
--
-- Builds the continent of Aster Eve from MapData (made by tools/prep_map.py):
-- faceted terrain out of WedgePart triangles, sea and the Sunless Sea, rivers,
-- roads, trees and rocks, and a low-poly town for every named place on the map.
--
-- Runs in Roblox Studio (command bar or a plugin) and in Lune (tools/build_place.luau),
-- so the same code makes the place file. Roblox types come in through `env`:
--
--   local Builder = require(MapBuilder)
--   Builder.build(require(MapData), {
--       env = { Instance = Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = Color3, Enum = Enum },
--       towns = require(MapTowns), parent = workspace, lighting = game:GetService("Lighting"), workspace = workspace,
--   })

local Builder = {}

local CFG = {
	terrainThickness = 4, -- studs; the triangles are slabs this thick under the surface
	jitter = 0.18, -- fraction of a cell that each vertex is nudged sideways, for the faceted look
	-- studs a block may bend before it is merged into one big quad (scaled up for bigger blocks)
	flatTolerance = { default = 2.5, o = 8, s = 8, m = 12, v = 12, k = 12, a = 6, d = 6, p = 8, x = 8 },
	-- facets are at least this many cells wide (2 = 96 studs); the sea floor is barely seen, so 4
	minSpan = { default = 2, s = 4 },
	seaFloorY = -40, -- the sea floor plate; terrain deeper than this is not built
	chunkCells = 16, -- terrain folders are 16x16 cells (768 studs)
	waterTransparency = 0.25,
	treeDensity = { f = 0.55, g = 0.05, p = 0.45, w = 0.0, j = 0.16, r = 0.22, h = 0.35, q = 0.55, a = 0.07, d = 0.025, m = 0.03, v = 0.05, k = 0.05, x = 0.04, b = 0.0 },
	vineDensity = 0.55, -- wine fields: rows of red vines
	snowLine = 470, -- studs; Colum faces above this turn to snow (with some noise)
}
Builder.CFG = CFG

local function rgb(C, r, g, b)
	return C.fromRGB(r, g, b)
end

-- deterministic hash noise in 0..1 (the same in Studio and Lune)
local function hash(a, b, c)
	local v = math.sin(a * 12.9898 + b * 78.233 + (c or 0) * 37.719) * 43758.5453
	return v - math.floor(v)
end
Builder.hash = hash

function Builder.build(data, opts)
	local env = opts.env
	local Instance, Vector3, CFrame, Color3, Enum = env.Instance, env.Vector3, env.CFrame, env.Color3, env.Enum
	local yieldFn = opts.yield -- optional: called every so often so Studio stays responsive
	local stats = { parts = 0, triangles = 0, trees = 0, towns = 0 }
	local made = 0
	local function tick()
		made += 1
		if yieldFn and made % 2000 == 0 then
			yieldFn()
		end
	end

	-- CFrame.lookAt, written out with fromMatrix: Lune's own lookAt flips the Z axis.
	local function lookAt(pos, target)
		local look = target - pos
		if look.Magnitude < 1e-6 then
			return CFrame.new(pos)
		end
		look = look.Unit
		local right = look:Cross(Vector3.new(0, 1, 0))
		if right.Magnitude < 1e-6 then
			right = Vector3.new(1, 0, 0)
		end
		right = right.Unit
		local up = right:Cross(look)
		return CFrame.fromMatrix(pos, right, up, -look)
	end

	local MAT = Enum.Material
	local SMOOTH = MAT.SmoothPlastic

	local function part(class, size, cf, color, parent, material)
		local p = Instance.new(class)
		p.Anchored = true
		p.CanTouch = false
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material or SMOOTH
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = parent
		stats.parts += 1
		tick()
		return p
	end
	local function folder(name, parent)
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
		return f
	end

	-------------------------------------------------------------- data
	local CELL, NX, NZ = data.cell, data.nx, data.nz
	local VX = NX + 1
	local biomeStr = string.gsub(data.biome, "%s", "")
	local heightStr = string.gsub(data.height, "%s", "")
	assert(#biomeStr == NX * NZ, "biome size mismatch")
	assert(#heightStr == VX * (NZ + 1) * 2, "height size mismatch")
	local alph = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local dec = {}
	for i = 1, 64 do
		dec[string.byte(alph, i)] = i - 1
	end
	local H = table.create and table.create(VX * (NZ + 1)) or {}
	for k = 0, VX * (NZ + 1) - 1 do
		local hi = dec[string.byte(heightStr, k * 2 + 1)]
		local lo = dec[string.byte(heightStr, k * 2 + 2)]
		H[k] = (hi * 64 + lo) * data.heightStep - data.heightOffset
	end
	local function hv(i, j) -- vertex height
		if i < 0 then i = 0 elseif i > NX then i = NX end
		if j < 0 then j = 0 elseif j > NZ then j = NZ end
		return H[j * VX + i]
	end
	local function bio(i, j) -- cell biome char
		if i < 0 or j < 0 or i >= NX or j >= NZ then
			return "o"
		end
		local k = j * NX + i + 1
		return string.sub(biomeStr, k, k)
	end
	local X0, Z0 = -NX / 2 * CELL, -NZ / 2 * CELL
	local function wx(i)
		return X0 + i * CELL
	end
	local function wz(j)
		return Z0 + j * CELL
	end
	-- ground height at a world position (bilinear over the height grid)
	-- Terrain triangles are registered in buckets once built, so groundY returns the exact
	-- faceted surface (trees, roads and houses then sit on the facets, not on a smoothed guess).
	local BUCKET = CELL
	local buckets = {}
	local function registerTri(a, b, c)
		local bx0 = math.floor((math.min(a.X, b.X, c.X) - X0) / BUCKET)
		local bx1 = math.floor((math.max(a.X, b.X, c.X) - X0) / BUCKET)
		local bz0 = math.floor((math.min(a.Z, b.Z, c.Z) - Z0) / BUCKET)
		local bz1 = math.floor((math.max(a.Z, b.Z, c.Z) - Z0) / BUCKET)
		local tri = { a.X, a.Y, a.Z, b.X, b.Y, b.Z, c.X, c.Y, c.Z }
		for bz = bz0, bz1 do
			for bx = bx0, bx1 do
				local key = bz * 4096 + bx
				local list = buckets[key]
				if not list then
					list = {}
					buckets[key] = list
				end
				table.insert(list, tri)
			end
		end
	end
	local function surfaceY(x, z)
		local list = buckets[math.floor((z - Z0) / BUCKET) * 4096 + math.floor((x - X0) / BUCKET)]
		if not list then
			return nil
		end
		for _, t in ipairs(list) do
			local x1, z1, x2, z2, x3, z3 = t[1], t[3], t[4], t[6], t[7], t[9]
			local det = (z2 - z3) * (x1 - x3) + (x3 - x2) * (z1 - z3)
			if math.abs(det) > 1e-9 then
				local l1 = ((z2 - z3) * (x - x3) + (x3 - x2) * (z - z3)) / det
				local l2 = ((z3 - z1) * (x - x3) + (x1 - x3) * (z - z3)) / det
				local l3 = 1 - l1 - l2
				if l1 >= -1e-6 and l2 >= -1e-6 and l3 >= -1e-6 then
					return l1 * t[2] + l2 * t[5] + l3 * t[8]
				end
			end
		end
		return nil
	end
	local function groundY(x, z)
		local sy = surfaceY(x, z)
		if sy then
			return sy
		end
		local fx, fz = (x - X0) / CELL, (z - Z0) / CELL
		local i, j = math.floor(fx), math.floor(fz)
		local tx, tz = fx - i, fz - j
		local a = hv(i, j) * (1 - tx) + hv(i + 1, j) * tx
		local b = hv(i, j + 1) * (1 - tx) + hv(i + 1, j + 1) * tx
		return a * (1 - tz) + b * tz
	end
	local function cellAt(x, z)
		return math.floor((x - X0) / CELL), math.floor((z - Z0) / CELL)
	end
	Builder.groundY = groundY

	-------------------------------------------------------------- palette
	local PAL = {
		g = { rgb(Color3, 112, 160, 74), rgb(Color3, 124, 168, 80), rgb(Color3, 100, 148, 68) },
		f = { rgb(Color3, 78, 126, 58), rgb(Color3, 70, 116, 54), rgb(Color3, 88, 134, 62) },
		w = { rgb(Color3, 128, 96, 66), rgb(Color3, 118, 88, 62), rgb(Color3, 136, 104, 70) },
		b = { rgb(Color3, 228, 208, 156), rgb(Color3, 220, 200, 148) },
		p = { rgb(Color3, 226, 232, 238), rgb(Color3, 214, 222, 230), rgb(Color3, 236, 240, 244) },
		m = { rgb(Color3, 124, 114, 106), rgb(Color3, 112, 104, 98), rgb(Color3, 136, 124, 112) },
		v = { rgb(Color3, 58, 52, 52), rgb(Color3, 48, 44, 44), rgb(Color3, 70, 60, 56) },
		l = { rgb(Color3, 255, 104, 24), rgb(Color3, 255, 140, 30) },
		k = { rgb(Color3, 128, 96, 84), rgb(Color3, 116, 86, 78), rgb(Color3, 140, 106, 90) },
		j = { rgb(Color3, 96, 128, 70), rgb(Color3, 104, 118, 74) },
		r = { rgb(Color3, 204, 98, 168), rgb(Color3, 186, 86, 156), rgb(Color3, 214, 120, 182) },
		d = { rgb(Color3, 232, 214, 168), rgb(Color3, 224, 204, 158), rgb(Color3, 238, 222, 180) },
		a = { rgb(Color3, 78, 78, 80), rgb(Color3, 68, 68, 72), rgb(Color3, 88, 86, 86) },
		h = { rgb(Color3, 66, 100, 62), rgb(Color3, 58, 90, 56) },
		q = { rgb(Color3, 64, 142, 80), rgb(Color3, 56, 128, 72) },
		x = { rgb(Color3, 96, 98, 118), rgb(Color3, 86, 88, 108) },
		o = { rgb(Color3, 176, 164, 120), rgb(Color3, 160, 150, 112) },
		s = { rgb(Color3, 22, 20, 26), rgb(Color3, 30, 28, 32) },
	}
	local ROCK = { rgb(Color3, 120, 112, 104), rgb(Color3, 108, 100, 94) }
	local SNOW = { rgb(Color3, 240, 244, 248), rgb(Color3, 228, 234, 242) }
	local DEEP = rgb(Color3, 70, 96, 104)

	local function lerpColor(a, b, t)
		return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
	end
	local function shade(c, f)
		return Color3.new(math.min(1, c.R * f), math.min(1, c.G * f), math.min(1, c.B * f))
	end

	-------------------------------------------------------------- root
	local root = Instance.new("Model")
	root.Name = "ElysiumMap"
	local terrainF = folder("Terrain", root)
	local waterF = folder("Water", root)
	local roadsF = folder("Roads", root)
	local townsF = folder("Towns", root)
	local markersF = folder("Locations", root)
	local zonesF = folder("SafeZones", root)
	local skyF = folder("Sky", root)

	local chunks = {}
	local function chunkFolder(i, j)
		local cx, cz = math.floor(i / CFG.chunkCells), math.floor(j / CFG.chunkCells)
		local key = cx * 1000 + cz
		local f = chunks[key]
		if not f then
			f = folder(string.format("Chunk_%d_%d", cx, cz), terrainF)
			chunks[key] = f
		end
		return f
	end

	-------------------------------------------------------------- triangles
	local thick = CFG.terrainThickness
	local function triangle(a, b, c, color, parent, material)
		-- one triangle out of two right-angle wedges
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
		local n = right.Y > 0 and right or -right -- the face normal that points up
		local push = -n * (thick / 2)
		local w1 = part("WedgePart", Vector3.new(thick, height, math.abs(ab:Dot(back))),
			CFrame.fromMatrix((a + b) / 2 + push, right, up, back), color, parent, material)
		local w2 = part("WedgePart", Vector3.new(thick, height, math.abs(ac:Dot(back))),
			CFrame.fromMatrix((a + c) / 2 + push, -right, up, -back), color, parent, material)
		stats.triangles += 1
		registerTri(a, b, c)
		return w1, w2
	end

	-- vertex positions with sideways jitter; edge midpoints of merged blocks are pinned
	local pinned = {}
	local function vpos(i, j)
		local key = j * VX + i
		local p = pinned[key]
		if p then
			return p
		end
		local jx, jz = 0, 0
		if i > 0 and i < NX and j > 0 and j < NZ then
			jx = (hash(i, j, 1) - 0.5) * 2 * CFG.jitter * CELL
			jz = (hash(i, j, 2) - 0.5) * 2 * CFG.jitter * CELL
		end
		local y = math.max(hv(i, j), CFG.seaFloorY - 2)
		return Vector3.new(wx(i) + jx, y, wz(j) + jz)
	end

	local function triColor(bch, a, b, c, i, j, salt)
		local pal = PAL[bch] or PAL.g
		local col = pal[1 + math.floor(hash(i, j, salt) * #pal) % #pal]
		local n = (b - a):Cross(c - a).Unit
		local ny = math.abs(n.Y)
		local cy = (a.Y + b.Y + c.Y) / 3
		local material
		if bch == "l" then
			material = MAT.Neon
		elseif bch == "o" or bch == "s" then
			if bch == "o" then
				col = lerpColor(col, DEEP, math.clamp(-cy / 36, 0, 1))
			end
		else
			-- steep faces show rock; high Colum and Beleth faces carry snow
			local rocky = (bch == "g" or bch == "f" or bch == "j" or bch == "h" or bch == "q" or bch == "w" or bch == "b")
			if rocky and ny < 0.78 then
				col = ROCK[1 + math.floor(hash(i, j, salt + 7) * 2) % 2]
			end
			local snowAt = CFG.snowLine + (hash(i, j, 9) - 0.5) * 120
			if (bch == "m" or bch == "p" or bch == "k" or bch == "x") and cy > snowAt and ny > 0.45 then
				col = SNOW[1 + math.floor(hash(i, j, salt + 3) * 2) % 2]
			elseif bch == "p" and ny < 0.7 then
				col = ROCK[1]
			end
		end
		-- per-face brightness, so the facets read even under flat light
		return shade(col, 0.94 + hash(i, j, salt + 11) * 0.12), material
	end

	local function skipCell(i, j)
		-- deep sea and the sunless crater are not built (the sea floor plate covers them)
		local b = bio(i, j)
		if b ~= "o" and b ~= "s" then
			return false
		end
		local floor = CFG.seaFloorY + 1
		return hv(i, j) < floor and hv(i + 1, j) < floor and hv(i, j + 1) < floor and hv(i + 1, j + 1) < floor
	end

	-- Quadtree: merge blocks of 8, 4 or 2 cells into one quad where the ground is flat enough
	-- (mountains, deserts and sea floor always merge to at least 2, for big low-poly facets).
	-- Edge vertices of a merged block are pinned onto the block's edge so neighbours meet without gaps.
	local covered = {} -- cell key -> true once a merged block owns it
	local blocks = {} -- { i0, j0, span }, biggest first
	local function blockBiome(i0, j0, sp)
		-- the block's main biome, or nil if it holds lava or no biome covers 3/4 of it
		local count, best, bestN = {}, nil, 0
		for dj = 0, sp - 1 do
			for di = 0, sp - 1 do
				local b = bio(i0 + di, j0 + dj)
				if b == "l" then
					return nil
				end
				count[b] = (count[b] or 0) + 1
				if count[b] > bestN then
					best, bestN = b, count[b]
				end
			end
		end
		if bestN * 4 >= sp * sp * 3 or sp <= 2 then
			return best
		end
		return nil
	end
	local function flatEnough(i0, j0, sp, tol)
		local h00, h10, h01, h11 = hv(i0, j0), hv(i0 + sp, j0), hv(i0, j0 + sp), hv(i0 + sp, j0 + sp)
		for dj = 0, sp do
			for di = 0, sp do
				local tx, tz = di / sp, dj / sp
				local e = (h00 * (1 - tx) + h10 * tx) * (1 - tz) + (h01 * (1 - tx) + h11 * tx) * tz
				if math.abs(hv(i0 + di, j0 + dj) - e) > tol then
					return false
				end
			end
		end
		return true
	end
	for _, sp in ipairs({ 8, 4, 2 }) do
		for j0 = 0, NZ - sp, sp do
			for i0 = 0, NX - sp, sp do
				if not covered[j0 * NX + i0] then
					local bch = blockBiome(i0, j0, sp)
					if bch then
						local minSpan = CFG.minSpan[bch] or CFG.minSpan.default
						local tol = (CFG.flatTolerance[bch] or CFG.flatTolerance.default) * math.sqrt(sp / 2)
						if sp <= minSpan or flatEnough(i0, j0, sp, tol) then
							table.insert(blocks, { i0, j0, sp })
							for dj = 0, sp - 1 do
								for di = 0, sp - 1 do
									covered[(j0 + dj) * NX + i0 + di] = true
								end
							end
						end
					end
				end
			end
		end
	end
	for _, blk in ipairs(blocks) do
		local i0, j0, sp = blk[1], blk[2], blk[3]
		local c00, c10, c01, c11 = vpos(i0, j0), vpos(i0 + sp, j0), vpos(i0, j0 + sp), vpos(i0 + sp, j0 + sp)
		for k = 1, sp - 1 do
			local t = k / sp
			local function pin(i, j, p)
				local key = j * VX + i
				if not pinned[key] then
					pinned[key] = p
				end
			end
			pin(i0 + k, j0, c00:Lerp(c10, t))
			pin(i0 + k, j0 + sp, c01:Lerp(c11, t))
			pin(i0, j0 + k, c00:Lerp(c01, t))
			pin(i0 + sp, j0 + k, c10:Lerp(c11, t))
		end
	end

	local function quad(i, j, span, bch)
		-- one quad of `span` cells as two triangles; diagonal alternates for a woven look
		if skipCell(i, j) and skipCell(i + span - 1, j + span - 1) and skipCell(i + span - 1, j) and skipCell(i, j + span - 1) then
			return
		end
		local p00, p10, p01, p11 = vpos(i, j), vpos(i + span, j), vpos(i, j + span), vpos(i + span, j + span)
		local f = chunkFolder(i, j)
		local t1, t2
		if (i / span + j / span) % 2 == 0 then
			t1, t2 = { p00, p10, p11 }, { p00, p11, p01 }
		else
			t1, t2 = { p00, p10, p01 }, { p10, p11, p01 }
		end
		stats.by = stats.by or {}
		local kk = bch .. span
		stats.by[kk] = (stats.by[kk] or 0) + 2
		local c1, m1 = triColor(bch, t1[1], t1[2], t1[3], i, j, 1)
		triangle(t1[1], t1[2], t1[3], c1, f, m1)
		local c2, m2 = triColor(bch, t2[1], t2[2], t2[3], i, j, 2)
		triangle(t2[1], t2[2], t2[3], c2, f, m2)
	end

	for _, blk in ipairs(blocks) do
		quad(blk[1], blk[2], blk[3], bio(blk[1], blk[2]))
	end
	for j = 0, NZ - 1 do
		for i = 0, NX - 1 do
			if not covered[j * NX + i] then
				quad(i, j, 1, bio(i, j))
			end
		end
	end

	-------------------------------------------------------------- sea
	local W, D = NX * CELL, NZ * CELL
	local TILE = 2048
	local seaColor = rgb(Color3, 52, 124, 152)
	local floorColor = rgb(Color3, 40, 62, 72)
	for tx = 0, math.ceil(W / TILE) - 1 do
		for tz = 0, math.ceil(D / TILE) - 1 do
			local sx = math.min(TILE, W - tx * TILE)
			local sz = math.min(TILE, D - tz * TILE)
			local cx, cz = X0 + tx * TILE + sx / 2, Z0 + tz * TILE + sz / 2
			local sea = part("Part", Vector3.new(sx, 1, sz), CFrame.new(cx, -0.6, cz), seaColor, waterF, MAT.Glass)
			sea.Name = "Sea"
			sea.Transparency = CFG.waterTransparency
			sea.CanCollide = false
			sea.CastShadow = false
			local fl = part("Part", Vector3.new(sx, 2, sz), CFrame.new(cx, CFG.seaFloorY - 1, cz), floorColor, waterF)
			fl.Name = "SeaFloor"
			fl.CastShadow = false
		end
	end
	-- a world border the sea cannot be crossed past
	for _, s in ipairs({ { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } }) do
		local len = (s[1] == 0) and W or D
		local n = math.ceil(len / TILE)
		for k = 0, n - 1 do
			local seg = math.min(TILE, len - k * TILE)
			local along = -len / 2 + k * TILE + seg / 2
			local cf, size
			if s[1] == 0 then
				cf = CFrame.new(along, 200, s[2] * (D / 2 + 2))
				size = Vector3.new(seg, 500, 4)
			else
				cf = CFrame.new(s[1] * (W / 2 + 2), 200, along)
				size = Vector3.new(4, 500, seg)
			end
			local b = part("Part", size, cf, seaColor, waterF)
			b.Name = "WorldBorder"
			b.Transparency = 1
			b.CastShadow = false
		end
	end

	-- the Sunless Sea: black water in rows over the crater, under a roof of ash
	local sunlessRows = {}
	for j = 0, NZ - 1 do
		local runStart = nil
		for i = 0, NX do
			local isS = i < NX and bio(i, j) == "s"
			if isS and not runStart then
				runStart = i
			elseif not isS and runStart then
				table.insert(sunlessRows, { runStart, i - 1, j })
				runStart = nil
			end
		end
	end
	-- merge rows 4 cells tall to keep the part count low
	local ashColor = rgb(Color3, 34, 32, 36)
	local minI, maxI, minJ, maxJ = math.huge, -math.huge, math.huge, -math.huge
	for k = 1, #sunlessRows, 4 do
		local r = sunlessRows[k]
		local i0, i1, j0 = r[1], r[2], r[3]
		local j1 = j0
		for m = k + 1, math.min(k + 3, #sunlessRows) do
			local q = sunlessRows[m]
			if q[3] == j1 + 1 then
				i0, i1, j1 = math.min(i0, q[1]), math.max(i1, q[2]), q[3]
			end
		end
		minI, maxI, minJ, maxJ = math.min(minI, i0), math.max(maxI, i1), math.min(minJ, j0), math.max(maxJ, j1)
		local x0, x1 = wx(i0), wx(i1 + 1)
		local z0, z1 = wz(j0), wz(j1 + 1)
		local len = x1 - x0
		local seg = math.ceil(len / TILE)
		for s = 0, seg - 1 do
			local sx = math.min(TILE, len - s * TILE)
			local p = part("Part", Vector3.new(sx, 1, z1 - z0), CFrame.new(x0 + s * TILE + sx / 2, 0.3, (z0 + z1) / 2),
				rgb(Color3, 8, 8, 12), waterF)
			p.Name = "SunlessSea"
			p.Reflectance = 0.12 -- opaque on purpose: no sorting fights with the sea glass below
			p.CanCollide = false
			p.CastShadow = false
		end
	end
	if minI < math.huge then
		-- the ash roof: lumpy clusters of dark cloud, low over the crater, that block the sun
		local cx, cz = (wx(minI) + wx(maxI + 1)) / 2, (wz(minJ) + wz(maxJ + 1)) / 2
		local rx, rz = (wx(maxI + 1) - wx(minI)) / 2, (wz(maxJ + 1) - wz(minJ)) / 2
		local roof = folder("AshRoof", skyF)
		local n = 0
		for gz = -1, 1, 0.125 do
			for gx = -1, 1, 0.125 do
				local d = gx * gx + gz * gz
				if d <= 1.1 then
					n += 1
					local x = cx + (gx + (hash(n, 1, 3) - 0.5) * 0.1) * rx * 1.05
					local z = cz + (gz + (hash(n, 2, 3) - 0.5) * 0.1) * rz * 1.05
					local sz = 300 + hash(n, 3, 3) * 260
					local y = 560 + hash(n, 4, 3) * 90 - d * 60
					local c = part("Part", Vector3.new(sz, 90 + hash(n, 5, 3) * 80, sz * (0.7 + hash(n, 6, 3) * 0.3)),
						CFrame.new(x, y, z) * CFrame.Angles(math.rad(hash(n, 7, 3) * 24 - 12), hash(n, 8, 3) * math.pi, math.rad(hash(n, 9, 3) * 24 - 12)),
						shade(ashColor, 0.8 + hash(n, 10, 3) * 0.4), roof)
					c.Name = "AshCloud"
					c.CanCollide = false
				end
			end
		end
	end

	-------------------------------------------------------------- polylines (roads and rivers)
	local function samplePolyline(points, step)
		local out = {}
		for k = 1, #points - 1 do
			local ax, az = points[k][1], points[k][2]
			local bx, bz = points[k + 1][1], points[k + 1][2]
			local len = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
			local n = math.max(1, math.floor(len / step))
			for s = 0, n - 1 do
				local t = s / n
				table.insert(out, { ax + (bx - ax) * t, az + (bz - az) * t })
			end
		end
		local last = points[#points]
		table.insert(out, { last[1], last[2] })
		return out
	end
	local function ribbon(points, width, step, color, parentF, lift, material, thickness, name)
		local pts = samplePolyline(points, step)
		local made_ = {}
		for k = 1, #pts - 1 do
			local a, b = pts[k], pts[k + 1]
			local ya, yb = groundY(a[1], a[2]) + lift, groundY(b[1], b[2]) + lift
			local pa, pb = Vector3.new(a[1], ya, a[2]), Vector3.new(b[1], yb, b[2])
			local len = (pb - pa).Magnitude
			local p = part("Part", Vector3.new(width, thickness or 1, len + width * 0.35), lookAt((pa + pb) / 2, pb),
				color, parentF, material)
			p.Name = name or "Segment"
			p.CastShadow = false
			table.insert(made_, p)
		end
		return made_, pts
	end

	for _, river in ipairs(data.rivers or {}) do
		local f = folder(river.name, waterF)
		local col = river.kind == "wine" and rgb(Color3, 150, 36, 58) or seaColor
		for _, p in ipairs((ribbon(river.points, 34, 30, col, f, 1.2, MAT.Glass, 1, "River"))) do
			p.Transparency = 0.15
			p.CanCollide = false
		end
	end

	local roadCells = {}
	for _, road in ipairs(data.roads) do
		local f = folder(road.name, roadsF)
		local gilded = road.kind == "gilded"
		local col = gilded and rgb(Color3, 222, 184, 72) or rgb(Color3, 146, 116, 82)
		local _, pts = ribbon(road.points, gilded and 16 or 10, 24, col, f, 0.35, gilded and MAT.SmoothPlastic or MAT.Ground, 1, "Road")
		for _, p in ipairs(pts) do
			local i, j = cellAt(p[1], p[2])
			for di = -1, 1 do
				for dj = -1, 1 do
					roadCells[(j + dj) * NX + i + di] = true
				end
			end
		end
		if gilded then
			-- lantern posts, and a no-PvP zone along the whole path (tagged for the combat scripts)
			for k = 1, #pts, 7 do
				local p = pts[k]
				local nxt = pts[math.min(k + 1, #pts)]
				local dx, dz = nxt[1] - p[1], nxt[2] - p[2]
				local l = math.max(1e-3, math.sqrt(dx * dx + dz * dz))
				local sx, sz = -dz / l * 12, dx / l * 12
				local side = (k % 2 == 0) and 1 or -1
				local x, z = p[1] + sx * side, p[2] + sz * side
				local y = groundY(x, z)
				local post = part("Part", Vector3.new(1, 10, 1), CFrame.new(x, y + 4, z), rgb(Color3, 60, 50, 44), f, MAT.Wood)
				post.Name = "LanternPost"
				local lamp = part("Part", Vector3.new(1.6, 1.6, 1.6), CFrame.new(x, y + 9.6, z) * CFrame.Angles(0, math.rad(45), 0),
					rgb(Color3, 255, 214, 120), f, MAT.Neon)
				lamp.Name = "Lantern"
				lamp.CastShadow = false
			end
			for k = 1, #pts - 1, 4 do
				local a, b = pts[k], pts[math.min(k + 4, #pts)]
				local pa = Vector3.new(a[1], groundY(a[1], a[2]), a[2])
				local pb = Vector3.new(b[1], groundY(b[1], b[2]), b[2])
				local len = (pb - pa).Magnitude
				if len > 1 then
					local z = part("Part", Vector3.new(70, 40, len + 30), lookAt((pa + pb) / 2 + Vector3.new(0, 15, 0), pb + Vector3.new(0, 15, 0)),
						rgb(Color3, 255, 220, 120), zonesF)
					z.Name = "NoPvP"
					z.Transparency = 1
					z.CanCollide = false
					z.CanQuery = false
					z.CastShadow = false
					z:SetAttribute("Zone", "The Gilded Path")
					if z.AddTag then
						pcall(function()
							z:AddTag("NoPvP")
						end)
					end
				end
			end
		end
	end

	-------------------------------------------------------------- vegetation and rocks
	local town = {}
	for _, loc in ipairs(data.locations) do
		local i, j = cellAt(loc.x, loc.z)
		local r = math.ceil(loc.size / CELL) + 1
		for di = -r, r do
			for dj = -r, r do
				town[(j + dj) * NX + i + di] = true
			end
		end
	end

	local TRUNK = rgb(Color3, 98, 72, 52)
	local function tree(kind, x, z, s, f, seed)
		local y = groundY(x, z) - 1.5
		local rot = CFrame.Angles(0, hash(seed, 1, 1) * math.pi * 2, 0)
		local base = CFrame.new(x, y, z) * rot
		stats.trees += 1
		if kind == "pine" or kind == "snowpine" then
			local hgt = 26 * s
			part("Part", Vector3.new(2 * s, hgt * 0.5, 2 * s), base * CFrame.new(0, hgt * 0.25, 0), TRUNK, f)
			local green = kind == "snowpine" and rgb(Color3, 52, 92, 70) or rgb(Color3, 46, 104, 60)
			for t = 0, 1 do
				local w = (12 - t * 5) * s
				local h = (12 - t * 2) * s
				part("WedgePart", Vector3.new(w, h, w), base * CFrame.new(0, hgt * 0.3 + t * 8 * s + h / 2, 0) * CFrame.Angles(0, t * 1.2, 0),
					t == 1 and kind == "snowpine" and rgb(Color3, 236, 242, 246) or shade(green, 0.9 + t * 0.15), f)
				part("WedgePart", Vector3.new(w, h, w), base * CFrame.new(0, hgt * 0.3 + t * 8 * s + h / 2, 0) * CFrame.Angles(0, t * 1.2 + math.pi, 0),
					shade(green, 0.85 + t * 0.15), f)
			end
		elseif kind == "dead" then
			part("WedgePart", Vector3.new(2.5 * s, 22 * s, 3 * s), base * CFrame.new(0, 11 * s, 0) * CFrame.Angles(0.15, 0, 0.1), rgb(Color3, 28, 26, 28), f)
		elseif kind == "rock" or kind == "basalt" then
			local col = kind == "basalt" and rgb(Color3, 40, 36, 38) or rgb(Color3, 128, 122, 116)
			part("Part", Vector3.new(9 * s, 6 * s, 7 * s), base * CFrame.new(0, 2 * s, 0) * CFrame.Angles(hash(seed, 2, 2), hash(seed, 3, 3), hash(seed, 4, 4)), col, f)
		elseif kind == "glass" then
			local p = part("WedgePart", Vector3.new(2 * s, 14 * s, 5 * s), base * CFrame.new(0, 6 * s, 0) * CFrame.Angles(0.3, 0, 0.2), rgb(Color3, 170, 226, 236), f, MAT.Glass)
			p.Transparency = 0.35
		elseif kind == "vine" then
			part("Part", Vector3.new(3 * s, 4 * s, 10 * s), base * CFrame.new(0, 2.2 * s, 0), rgb(Color3, 150 + math.floor(hash(seed, 5, 5) * 40), 28, 44), f)
		else
			-- broadleaf: trunk and two tilted blocks
			local leaf = ({
				oak = rgb(Color3, 70, 132, 62),
				bloom = rgb(Color3, 226, 120, 190),
				corrupt = rgb(Color3, 110, 132, 60),
				dark = rgb(Color3, 46, 82, 50),
				jungle = rgb(Color3, 54, 150, 74),
			})[kind] or rgb(Color3, 70, 132, 62)
			local hgt = 14 * s
			part("Part", Vector3.new(2.2 * s, hgt, 2.2 * s), base * CFrame.new(0, hgt / 2, 0), TRUNK, f)
			part("Part", Vector3.new(14 * s, 10 * s, 14 * s), base * CFrame.new(0, hgt + 2 * s, 0) * CFrame.Angles(0.35, 0.6, 0.2), shade(leaf, 0.9 + hash(seed, 6, 6) * 0.2), f)
			part("Part", Vector3.new(9 * s, 8 * s, 9 * s), base * CFrame.new(1.5 * s, hgt + 7 * s, -1 * s) * CFrame.Angles(-0.3, 1.1, 0.4), shade(leaf, 1.05), f)
		end
	end
	local KIND = { f = "oak", g = "oak", p = "snowpine", j = "corrupt", r = "bloom", h = "dark", q = "jungle", a = "dead",
		d = "glass", m = "rock", v = "basalt", k = "rock", x = "rock" }
	for j = 0, NZ - 1 do
		for i = 0, NX - 1 do
			local key = j * NX + i
			if not roadCells[key] and not town[key] then
				local b = bio(i, j)
				local slope = math.abs(hv(i + 1, j + 1) - hv(i, j)) + math.abs(hv(i + 1, j) - hv(i, j + 1))
				if b == "w" then
					-- vine rows across the wine fields
					if hash(i, j, 31) < CFG.vineDensity and slope < 20 then
						for r = 0, 2 do
							local x = wx(i) + 8 + r * 14
							local z = wz(j) + CELL / 2
							tree("vine", x, z, 1.2, chunkFolder(i, j), key * 3 + r)
						end
					end
				else
					local dens = CFG.treeDensity[b] or 0
					if dens > 0 and hash(i, j, 21) < dens and (slope < 40 or b == "m" or b == "k" or b == "v") then
						local kind = KIND[b]
						if b == "f" and (hv(i, j) > 70 or hash(i, j, 22) < 0.35) then
							kind = "pine"
						end
						local x = wx(i) + (0.2 + hash(i, j, 23) * 0.6) * CELL
						local z = wz(j) + (0.2 + hash(i, j, 24) * 0.6) * CELL
						tree(kind, x, z, 0.85 + hash(i, j, 25) * 0.6, chunkFolder(i, j), key)
						-- forests get a second tree, so they read as woods from the ground
						if (b == "f" or b == "p" or b == "q") and hash(i, j, 26) < 0.5 then
							local x2 = wx(i) + (0.1 + hash(i, j, 27) * 0.8) * CELL
							local z2 = wz(j) + (0.1 + hash(i, j, 28) * 0.8) * CELL
							tree(kind, x2, z2, 0.8 + hash(i, j, 29) * 0.5, chunkFolder(i, j), key + 7)
						end
					end
				end
			end
		end
	end

	-------------------------------------------------------------- towns
	local Towns = opts.towns
	local ctx = {
		part = part, folder = folder, groundY = groundY, hash = hash, rgb = function(r, g, b)
			return Color3.fromRGB(r, g, b)
		end, shade = shade, lookAt = lookAt, Vector3 = Vector3, CFrame = CFrame, Color3 = Color3, Enum = Enum, Instance = Instance,
	}
	for n, loc in ipairs(data.locations) do
		local f = folder(loc.name, townsF)
		local y = groundY(loc.x, loc.z)
		local recipe = Towns[loc.style] or Towns.village
		ctx.seed = n * 101
		recipe(ctx, f, loc, y)
		stats.towns += 1
		local m = part("Part", Vector3.new(4, 4, 4), CFrame.new(loc.x, y + 6, loc.z), Color3.new(1, 1, 1), markersF)
		m.Name = loc.name
		m.Transparency = 1
		m.CanCollide = false
		m.CanQuery = false
		m.CastShadow = false
		m:SetAttribute("Kind", loc.kind)
		m:SetAttribute("Style", loc.style)
		m:SetAttribute("Radius", loc.size)
	end
	-- the Wall of Light, sealing the Valley of Amaria
	if data.wall then
		Towns.wallOfLight(ctx, folder("The Wall of Light", townsF), data.wall)
	end

	-------------------------------------------------------------- spawn
	for _, loc in ipairs(data.locations) do
		if loc.style == "hearth" then
			local x, z = loc.x + 26, loc.z + 30
			local sp = Instance.new("SpawnLocation")
			sp.Name = "HearthholmSpawn"
			sp.Anchored = true
			sp.Size = Vector3.new(12, 1, 12)
			sp.CFrame = CFrame.new(x, groundY(x, z) + 0.6, z)
			sp.Color = rgb(Color3, 196, 160, 112)
			sp.Material = MAT.WoodPlanks
			sp.Neutral = true
			sp.Duration = 0
			sp.Parent = root
		end
	end

	-------------------------------------------------------------- lighting
	if opts.lighting then
		local L = opts.lighting
		L.ClockTime = 14.5
		L.GeographicLatitude = 35
		L.Brightness = 2.6
		L.Ambient = rgb(Color3, 70, 70, 80)
		L.OutdoorAmbient = rgb(Color3, 128, 126, 132)
		L.EnvironmentDiffuseScale = 0.6
		L.EnvironmentSpecularScale = 0.3
		L.GlobalShadows = true
		L.ShadowSoftness = 0.25
		pcall(function()
			L.Technology = Enum.Technology.Future
		end)
		for _, c in ipairs(L:GetChildren()) do
			if c.ClassName == "Atmosphere" or c.ClassName == "ColorCorrectionEffect" or c.ClassName == "SunRaysEffect" or c.ClassName == "BloomEffect" then
				c:Destroy()
			end
		end
		local atm = Instance.new("Atmosphere")
		atm.Density = 0.3
		atm.Offset = 0.15
		atm.Color = rgb(Color3, 199, 214, 226)
		atm.Decay = rgb(Color3, 120, 132, 150)
		atm.Glare = 0.2
		atm.Haze = 1.4
		atm.Parent = L
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Saturation = 0.12
		cc.Contrast = 0.06
		cc.TintColor = rgb(Color3, 255, 250, 242)
		cc.Parent = L
		local bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.6
		bloom.Size = 30
		bloom.Threshold = 1.6
		bloom.Parent = L
		local rays = Instance.new("SunRaysEffect")
		rays.Intensity = 0.04
		rays.Spread = 0.6
		rays.Parent = L
	end
	if opts.workspace then
		local ws = opts.workspace
		pcall(function()
			ws.StreamingEnabled = true
			ws.StreamingMinRadius = 192
			ws.StreamingTargetRadius = 1024
		end)
	end

	root.Parent = opts.parent
	return root, stats
end

return Builder
