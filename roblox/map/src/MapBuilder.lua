--!nocheck
-- Elysium: low-poly world builder.
--
-- Builds the continent of Aster Eve from MapData (made by tools/prep_map.py):
-- faceted terrain out of WedgePart triangles with blended colours, the sea and the
-- Sunless Sea, rivers, roads, trees and props by biome, clouds, and a laid-out town
-- for every named place plus the landmarks (MapTowns).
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
	terrainThickness = 4, -- studs; triangles are slabs this thick under the surface
	jitter = 0.2, -- fraction of a cell each vertex is nudged sideways, for the faceted look
	-- studs a block may bend before it is merged into one big quad (scaled up for bigger blocks)
	flatTolerance = { default = 3, o = 8, s = 8, m = 16, v = 14, k = 14, a = 8, d = 8, p = 10, x = 10, n = 6 },
	-- facets are at least this many cells wide (2 = 128 studs), except where players walk (towns, roads)
	minSpan = { default = 2, s = 4 },
	seaFloorY = -40,
	chunkCells = 16, -- terrain folders are 16x16 cells (1,024 studs)
	waterTransparency = 0.3,
	snowLine = 560,
	-- chance of a tree (or rock, shard...) per 64-stud cell, and of a second one
	treeDensity = { f = 0.62, n = 0.66, p = 0.45, g = 0.07, j = 0.2, r = 0.25, h = 0.42, q = 0.62, a = 0.1,
		d = 0.03, m = 0.05, v = 0.06, k = 0.06, x = 0.05, b = 0.0 },
	secondTree = { f = 0.35, n = 0.4, p = 0.3, q = 0.4, h = 0.2 },
	coverDensity = 0.35, -- bushes, grass tufts and flowers near roads and towns
	vineDensity = 0.6,
	clouds = 70,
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

local function vnoise(x, z, seed)
	local i, j = math.floor(x), math.floor(z)
	local tx, tz = x - i, z - j
	tx, tz = tx * tx * (3 - 2 * tx), tz * tz * (3 - 2 * tz)
	local a = hash(i, j, seed) * (1 - tx) + hash(i + 1, j, seed) * tx
	local b = hash(i, j + 1, seed) * (1 - tx) + hash(i + 1, j + 1, seed) * tx
	return a * (1 - tz) + b * tz
end

function Builder.build(data, opts)
	local env = opts.env
	local Instance, Vector3, CFrame, Color3, Enum = env.Instance, env.Vector3, env.CFrame, env.Color3, env.Enum
	local yieldFn = opts.yield
	local stats = { parts = 0, triangles = 0, trees = 0, towns = 0, houses = 0, natureParts = 0, townParts = 0 }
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
		if yieldFn and stats.parts % 2000 == 0 then
			yieldFn()
		end
		return p
	end
	local function folder(name, parent)
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
		return f
	end
	-- CFrame.lookAt written out with fromMatrix (Lune's lookAt flips the Z axis)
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
		return CFrame.fromMatrix(pos, right, right:Cross(look), -look)
	end
	local function lerpColor(a, b, t)
		return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
	end
	local function shade(c, f)
		return Color3.new(math.min(1, c.R * f), math.min(1, c.G * f), math.min(1, c.B * f))
	end

	-------------------------------------------------------------- data
	local CELL, NX, NZ = data.cell, data.nx, data.nz
	local VX = NX + 1
	local biomeStr = string.gsub(data.biome, "%s", "")
	local detailStr = string.gsub(data.detail or "", "%s", "")
	local heightStr = string.gsub(data.height, "%s", "")
	assert(#biomeStr == NX * NZ, "biome size mismatch")
	assert(#heightStr == VX * (NZ + 1) * 2, "height size mismatch")
	local alph = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local dec = {}
	for i = 1, 64 do
		dec[string.byte(alph, i)] = i - 1
	end
	local H = {}
	for k = 0, VX * (NZ + 1) - 1 do
		H[k] = (dec[string.byte(heightStr, k * 2 + 1)] * 64 + dec[string.byte(heightStr, k * 2 + 2)]) * data.heightStep - data.heightOffset
	end
	local function hv(i, j)
		i = math.clamp(i, 0, NX)
		j = math.clamp(j, 0, NZ)
		return H[j * VX + i]
	end
	local function bio(i, j)
		if i < 0 or j < 0 or i >= NX or j >= NZ then
			return "o"
		end
		local k = j * NX + i + 1
		return string.sub(biomeStr, k, k)
	end
	local function isDetail(i, j)
		if i < 0 or j < 0 or i >= NX or j >= NZ or #detailStr == 0 then
			return false
		end
		return string.byte(detailStr, j * NX + i + 1) == 49
	end
	local X0, Z0 = -NX / 2 * CELL, -NZ / 2 * CELL
	local function wx(i)
		return X0 + i * CELL
	end
	local function wz(j)
		return Z0 + j * CELL
	end
	local function cellAt(x, z)
		return math.floor((x - X0) / CELL), math.floor((z - Z0) / CELL)
	end

	-- Terrain triangles go into buckets as they are built, so groundY returns the exact
	-- faceted surface and everything placed later sits on the facets.
	local buckets = {}
	local function registerTri(a, b, c)
		local tri = { a.X, a.Y, a.Z, b.X, b.Y, b.Z, c.X, c.Y, c.Z }
		for bz = math.floor((math.min(a.Z, b.Z, c.Z) - Z0) / CELL), math.floor((math.max(a.Z, b.Z, c.Z) - Z0) / CELL) do
			for bx = math.floor((math.min(a.X, b.X, c.X) - X0) / CELL), math.floor((math.max(a.X, b.X, c.X) - X0) / CELL) do
				local key = bz * 8192 + bx
				local list = buckets[key]
				if not list then
					list = {}
					buckets[key] = list
				end
				table.insert(list, tri)
			end
		end
	end
	local function groundY(x, z)
		local list = buckets[math.floor((z - Z0) / CELL) * 8192 + math.floor((x - X0) / CELL)]
		if list then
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
		end
		local fx, fz = (x - X0) / CELL, (z - Z0) / CELL
		local i, j = math.floor(fx), math.floor(fz)
		local tx, tz = fx - i, fz - j
		local a = hv(i, j) * (1 - tx) + hv(i + 1, j) * tx
		local b = hv(i, j + 1) * (1 - tx) + hv(i + 1, j + 1) * tx
		return a * (1 - tz) + b * tz
	end

	-------------------------------------------------------------- palette
	-- two colours per biome; smooth noise blends between them across the land
	local PAL = {
		g = { rgb(Color3, 118, 164, 76), rgb(Color3, 146, 172, 84) },
		f = { rgb(Color3, 74, 122, 58), rgb(Color3, 92, 134, 60) },
		n = { rgb(Color3, 62, 98, 66), rgb(Color3, 76, 110, 70) },
		w = { rgb(Color3, 132, 100, 68), rgb(Color3, 118, 110, 64) },
		b = { rgb(Color3, 230, 212, 160), rgb(Color3, 216, 198, 150) },
		p = { rgb(Color3, 230, 236, 242), rgb(Color3, 214, 224, 234) },
		m = { rgb(Color3, 128, 118, 108), rgb(Color3, 110, 104, 100) },
		v = { rgb(Color3, 60, 52, 52), rgb(Color3, 46, 42, 44) },
		l = { rgb(Color3, 255, 104, 24), rgb(Color3, 255, 150, 40) },
		k = { rgb(Color3, 132, 98, 84), rgb(Color3, 112, 86, 80) },
		j = { rgb(Color3, 98, 130, 72), rgb(Color3, 118, 126, 78) },
		r = { rgb(Color3, 196, 126, 168), rgb(Color3, 168, 136, 140) },
		d = { rgb(Color3, 234, 216, 170), rgb(Color3, 222, 200, 156) },
		a = { rgb(Color3, 80, 80, 82), rgb(Color3, 64, 64, 68) },
		h = { rgb(Color3, 66, 102, 62), rgb(Color3, 80, 108, 64) },
		q = { rgb(Color3, 64, 144, 82), rgb(Color3, 80, 150, 76) },
		x = { rgb(Color3, 98, 100, 118), rgb(Color3, 84, 86, 104) },
		o = { rgb(Color3, 182, 170, 126), rgb(Color3, 168, 160, 120) },
		s = { rgb(Color3, 24, 22, 28), rgb(Color3, 30, 28, 32) },
	}
	local ROCK = rgb(Color3, 122, 114, 106)
	local DARKROCK = rgb(Color3, 92, 86, 82)
	local SNOW = rgb(Color3, 240, 244, 250)
	local DEEP = rgb(Color3, 70, 98, 108)
	local SOFT = { g = true, f = true, n = true, j = true, h = true, q = true, w = true, b = true, r = true }

	local vcache = {}
	local function vcolor(i, j)
		local key = j * VX + i
		local c = vcache[key]
		if c then
			return c
		end
		local m = vnoise(i / 9, j / 9, 5) * 0.7 + vnoise(i / 3, j / 3, 6) * 0.3
		local r, g, b, n = 0, 0, 0, 0
		for dj = -1, 0 do
			for di = -1, 0 do
				local pal = PAL[bio(i + di, j + dj)] or PAL.g
				local col = lerpColor(pal[1], pal[2], m)
				r, g, b, n = r + col.R, g + col.G, b + col.B, n + 1
			end
		end
		-- ridges catch light, hollows darken: a cheap ambient-occlusion look
		local curv = hv(i, j) - (hv(i - 2, j) + hv(i + 2, j) + hv(i, j - 2) + hv(i, j + 2)) / 4
		local f = 1 + math.clamp(curv / 45, -0.1, 0.1)
		c = Color3.new(math.min(1, r / n * f), math.min(1, g / n * f), math.min(1, b / n * f))
		vcache[key] = c
		return c
	end

	local function triColor(bch, a, b, c, ca, cb, cc, salt, i, j)
		local col = Color3.new((ca.R + cb.R + cc.R) / 3, (ca.G + cb.G + cc.G) / 3, (ca.B + cb.B + cc.B) / 3)
		local ny = math.abs((b - a):Cross(c - a).Unit.Y)
		local cy = (a.Y + b.Y + c.Y) / 3
		if bch == "l" then
			return PAL.l[1 + math.floor(hash(i, j, salt) * 2) % 2], MAT.Neon
		elseif bch == "o" then
			col = lerpColor(col, DEEP, math.clamp(-cy / 34, 0, 1))
		elseif bch ~= "s" then
			if SOFT[bch] then
				col = lerpColor(col, ROCK, math.clamp((0.84 - ny) / 0.18, 0, 1))
			elseif bch == "m" or bch == "k" then
				col = lerpColor(col, DARKROCK, math.clamp((0.6 - ny) / 0.3, 0, 0.6))
			end
			local snowAt = CFG.snowLine + (vnoise(i / 4, j / 4, 9) - 0.5) * 220
			if (bch == "m" or bch == "k" or bch == "x" or bch == "p" or bch == "n") and ny > 0.42 then
				col = lerpColor(col, SNOW, math.clamp((cy - snowAt) / 90, 0, 1))
			end
		end
		return shade(col, 0.97 + hash(i, j, salt + 11) * 0.06), nil
	end

	-------------------------------------------------------------- root
	local root = Instance.new("Model")
	root.Name = "ElysiumMap"
	local terrainF = folder("Terrain", root)
	local waterF = folder("Water", root)
	local roadsF = folder("Roads", root)
	local townsF = folder("Towns", root)
	local landmarksF = folder("Landmarks", root)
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
	local function chunkAt(x, z)
		local i, j = cellAt(x, z)
		return chunkFolder(math.clamp(i, 0, NX - 1), math.clamp(j, 0, NZ - 1))
	end

	-------------------------------------------------------------- terrain triangles
	local thick = CFG.terrainThickness
	local function triangle(a, b, c, color, parent, material)
		registerTri(a, b, c)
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
		part("WedgePart", Vector3.new(thick, height, math.abs(ab:Dot(back))), CFrame.fromMatrix((a + b) / 2 + push, right, up, back), color, parent, material)
		part("WedgePart", Vector3.new(thick, height, math.abs(ac:Dot(back))), CFrame.fromMatrix((a + c) / 2 + push, -right, up, -back), color, parent, material)
		stats.triangles += 1
	end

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
		return Vector3.new(wx(i) + jx, math.max(hv(i, j), CFG.seaFloorY - 2), wz(j) + jz)
	end
	local function skipCell(i, j)
		local b = bio(i, j)
		if b ~= "o" and b ~= "s" then
			return false
		end
		local floor = CFG.seaFloorY + 1
		return hv(i, j) < floor and hv(i + 1, j) < floor and hv(i, j + 1) < floor and hv(i + 1, j + 1) < floor
	end

	-- Quadtree: merge blocks of 8, 4 or 2 cells into one quad where the ground allows it.
	-- Edge vertices of merged blocks are pinned onto the block edges so neighbours meet without gaps.
	local covered, blocks = {}, {}
	local function blockInfo(i0, j0, sp)
		local count, best, bestN, detail = {}, nil, 0, false
		for dj = 0, sp - 1 do
			for di = 0, sp - 1 do
				local b = bio(i0 + di, j0 + dj)
				if b == "l" then
					return nil
				end
				if isDetail(i0 + di, j0 + dj) then
					detail = true
				end
				count[b] = (count[b] or 0) + 1
				if count[b] > bestN then
					best, bestN = b, count[b]
				end
			end
		end
		-- the bloom keeps its own facets, so its pink edges follow the meadows instead of big blocks
		if (bestN * 4 >= sp * sp * 3 and not (count.r and bestN < sp * sp)) or sp <= 2 then
			return best, detail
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
					local bch, detail = blockInfo(i0, j0, sp)
					if bch then
						local minSpan = detail and 1 or (CFG.minSpan[bch] or CFG.minSpan.default)
						local tol = (CFG.flatTolerance[bch] or CFG.flatTolerance.default) * math.sqrt(sp / 2) * (detail and 0.5 or 1)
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
		local function pin(i, j, p)
			local key = j * VX + i
			if not pinned[key] then
				pinned[key] = p
			end
		end
		for k = 1, sp - 1 do
			local t = k / sp
			pin(i0 + k, j0, c00:Lerp(c10, t))
			pin(i0 + k, j0 + sp, c01:Lerp(c11, t))
			pin(i0, j0 + k, c00:Lerp(c01, t))
			pin(i0 + sp, j0 + k, c10:Lerp(c11, t))
		end
	end

	local function quad(i, j, sp, bch)
		if skipCell(i, j) and skipCell(i + sp - 1, j + sp - 1) and skipCell(i + sp - 1, j) and skipCell(i, j + sp - 1) then
			return
		end
		local p00, p10, p01, p11 = vpos(i, j), vpos(i + sp, j), vpos(i, j + sp), vpos(i + sp, j + sp)
		local c00, c10, c01, c11 = vcolor(i, j), vcolor(i + sp, j), vcolor(i, j + sp), vcolor(i + sp, j + sp)
		local f = chunkFolder(i, j)
		-- split along the diagonal that keeps ridges and valleys in shape
		if math.abs(p00.Y - p11.Y) <= math.abs(p10.Y - p01.Y) then
			local col, m = triColor(bch, p00, p10, p11, c00, c10, c11, 1, i, j)
			triangle(p00, p10, p11, col, f, m)
			col, m = triColor(bch, p00, p11, p01, c00, c11, c01, 2, i, j)
			triangle(p00, p11, p01, col, f, m)
		else
			local col, m = triColor(bch, p00, p10, p01, c00, c10, c01, 1, i, j)
			triangle(p00, p10, p01, col, f, m)
			col, m = triColor(bch, p10, p11, p01, c10, c11, c01, 2, i, j)
			triangle(p10, p11, p01, col, f, m)
		end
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
	local seaColor = rgb(Color3, 46, 128, 156)
	for tx = 0, math.ceil(W / TILE) - 1 do
		for tz = 0, math.ceil(D / TILE) - 1 do
			local sx, sz = math.min(TILE, W - tx * TILE), math.min(TILE, D - tz * TILE)
			local cx, cz = X0 + tx * TILE + sx / 2, Z0 + tz * TILE + sz / 2
			local sea = part("Part", Vector3.new(sx, 1, sz), CFrame.new(cx, -0.6, cz), seaColor, waterF, MAT.Glass)
			sea.Name = "Sea"
			sea.Transparency = CFG.waterTransparency
			sea.CanCollide = false
			sea.CastShadow = false
			local fl = part("Part", Vector3.new(sx, 2, sz), CFrame.new(cx, CFG.seaFloorY - 1, cz), rgb(Color3, 38, 64, 76), waterF)
			fl.Name = "SeaFloor"
			fl.CastShadow = false
		end
	end
	for _, s in ipairs({ { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } }) do
		local len = (s[1] == 0) and W or D
		for k = 0, math.ceil(len / TILE) - 1 do
			local seg = math.min(TILE, len - k * TILE)
			local along = -len / 2 + k * TILE + seg / 2
			local cf, size
			if s[1] == 0 then
				cf, size = CFrame.new(along, 300, s[2] * (D / 2 + 2)), Vector3.new(seg, 800, 4)
			else
				cf, size = CFrame.new(s[1] * (W / 2 + 2), 300, along), Vector3.new(4, 800, seg)
			end
			local b = part("Part", size, cf, seaColor, waterF)
			b.Name = "WorldBorder"
			b.Transparency = 1
			b.CastShadow = false
		end
	end

	-- the Sunless Sea: opaque black water in strips over the crater, under a roof of ash
	local rows = {}
	for j = 0, NZ - 1 do
		local start = nil
		for i = 0, NX do
			local isS = i < NX and bio(i, j) == "s"
			if isS and not start then
				start = i
			elseif not isS and start then
				table.insert(rows, { start, i - 1, j })
				start = nil
			end
		end
	end
	local minI, maxI, minJ, maxJ = math.huge, -math.huge, math.huge, -math.huge
	for _, r in ipairs(rows) do
		minI, maxI, minJ, maxJ = math.min(minI, r[1]), math.max(maxI, r[2]), math.min(minJ, r[3]), math.max(maxJ, r[3])
		local x0, x1 = wx(r[1]), wx(r[2] + 1)
		local len = x1 - x0
		for s = 0, math.ceil(len / TILE) - 1 do
			local sx = math.min(TILE, len - s * TILE)
			local p = part("Part", Vector3.new(sx, 1, CELL), CFrame.new(x0 + s * TILE + sx / 2, 0.3, wz(r[3]) + CELL / 2), rgb(Color3, 8, 8, 12), waterF)
			p.Name = "SunlessSea"
			p.Reflectance = 0.12
			p.CanCollide = false
			p.CastShadow = false
		end
	end
	local ashColor = rgb(Color3, 34, 32, 36)
	if minI < math.huge then
		local cx, cz = (wx(minI) + wx(maxI + 1)) / 2, (wz(minJ) + wz(maxJ + 1)) / 2
		local rx, rz = (wx(maxI + 1) - wx(minI)) / 2, (wz(maxJ + 1) - wz(minJ)) / 2
		local roof = folder("AshRoof", skyF)
		local n = 0
		for gz = -10, 10 do
			for gx = -10, 10 do
				local x = cx + (gx / 10 + (hash(gx, gz, 3) - 0.5) * 0.08) * rx
				local z = cz + (gz / 10 + (hash(gx, gz, 4) - 0.5) * 0.08) * rz
				local i, j = cellAt(x, z)
				local over = false
				for dj = -3, 3, 3 do
					for di = -3, 3, 3 do
						if bio(i + di, j + dj) == "s" then
							over = true
						end
					end
				end
				if over then
					-- a low, even overcast: flat round slabs that overlap into one dark ceiling
					n += 1
					local d = (gx * gx + gz * gz) / 100
					local sz = 900 + hash(n, 3, 3) * 500
					local y = 880 + hash(n, 4, 3) * 16 - d * 30
					local c = part("Part", Vector3.new(70 + hash(n, 5, 3) * 10, sz, sz),
						CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.pi / 2) * CFrame.Angles((hash(n, 7, 3) - 0.5) * 0.04, 0, 0),
						shade(ashColor, 0.9 + hash(n, 10, 3) * 0.2), roof)
					c.Shape = Enum.PartType.Cylinder
					c.Name = "AshCloud"
					c.CanCollide = false
					c.CanQuery = false
					if hash(n, 11, 3) < 0.5 then
						local u = part("Part", Vector3.new(40, sz * 0.55, sz * 0.55),
							CFrame.new(x + (hash(n, 12, 3) - 0.5) * sz * 0.4, y - 40, z + (hash(n, 13, 3) - 0.5) * sz * 0.4) * CFrame.Angles(0, 0, math.pi / 2),
							shade(ashColor, 0.75), roof)
						u.Shape = Enum.PartType.Cylinder
						u.Name = "AshCloud"
						u.CanCollide = false
						u.CanQuery = false
						u.CastShadow = false
					end
				end
			end
		end
	end

	-------------------------------------------------------------- ribbons (roads, streets, rivers)
	local function samplePolyline(points, step)
		local out = {}
		for k = 1, #points - 1 do
			local ax, az, bx, bz = points[k][1], points[k][2], points[k + 1][1], points[k + 1][2]
			local n = math.max(1, math.floor(math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2) / step))
			for s = 0, n - 1 do
				local t = s / n
				table.insert(out, { ax + (bx - ax) * t, az + (bz - az) * t })
			end
		end
		table.insert(out, { points[#points][1], points[#points][2] })
		return out
	end
	local function ribbon(points, width, step, color, parentF, lift, material, name)
		local pts = samplePolyline(points, step)
		local made = {}
		for k = 1, #pts - 1 do
			local a, b = pts[k], pts[k + 1]
			local ya = math.max(groundY(a[1], a[2]), groundY((a[1] + b[1]) / 2, (a[2] + b[2]) / 2) - 0.3)
			local yb = groundY(b[1], b[2])
			local l2 = lift + (k % 2) * 0.08 -- alternate heights so overlapping segments never z-fight
			local pa, pb = Vector3.new(a[1], ya + l2, a[2]), Vector3.new(b[1], yb + l2, b[2])
			local len = (pb - pa).Magnitude
			if len > 0.5 then
				local p = part("Part", Vector3.new(width, 1.2, len + width * 0.3), lookAt((pa + pb) / 2, pb), color, parentF or chunkAt(a[1], a[2]), material)
				p.Name = name or "Segment"
				p.CastShadow = false
				table.insert(made, p)
			end
		end
		return made, pts
	end

	local riverPts = {} -- { x, z, normal x, normal z, kind, surface y } along every river, for its banks
	for _, river in ipairs(data.rivers or {}) do
		local f = folder(river.name, waterF)
		local col = river.kind == "wine" and rgb(Color3, 150, 36, 58) or rgb(Color3, 90, 170, 196)
		local made, pts = ribbon(river.points, 46, 32, col, f, 1.0, MAT.Glass, "River")
		for _, p in ipairs(made) do
			p.Transparency = 0.12
			p.CanCollide = false
		end
		for k = 1, #pts - 1 do
			local dx, dz = pts[k + 1][1] - pts[k][1], pts[k + 1][2] - pts[k][2]
			local l = math.max(1e-3, math.sqrt(dx * dx + dz * dz))
			table.insert(riverPts, { pts[k][1], pts[k][2], -dz / l, dx / l, river.kind == "wine" and "wine" or "fresh", groundY(pts[k][1], pts[k][2]) + 1.0 })
		end
	end

	local roadCells = {}
	for _, road in ipairs(data.roads) do
		local f = folder(road.name, roadsF)
		local gilded = road.kind == "gilded"
		local col = gilded and rgb(Color3, 224, 186, 76) or (road.kind == "pass" and rgb(Color3, 150, 130, 108) or rgb(Color3, 148, 118, 84))
		local _, pts = ribbon(road.points, gilded and 22 or 14, 24, col, f, 0.25, gilded and MAT.SmoothPlastic or MAT.Ground, "Road")
		for _, p in ipairs(pts) do
			local i, j = cellAt(p[1], p[2])
			for di = -1, 1 do
				for dj = -1, 1 do
					roadCells[(j + dj) * NX + i + di] = true
				end
			end
		end
		-- lantern posts: every ~170 studs on the Gilded Path, every ~340 on other roads
		local every = gilded and 7 or 14
		for k = 1, #pts, every do
			local p, nxt = pts[k], pts[math.min(k + 1, #pts)]
			local dx, dz = nxt[1] - p[1], nxt[2] - p[2]
			local l = math.max(1e-3, math.sqrt(dx * dx + dz * dz))
			local side = (k % 2 == 0) and 1 or -1
			local off = gilded and 16 or 12
			local x, z = p[1] - dz / l * off * side, p[2] + dx / l * off * side
			local y = groundY(x, z)
			local yaw = CFrame.Angles(0, math.atan2(dx, dz), 0)
			part("Part", Vector3.new(1, 11, 1), CFrame.new(x, y + 4.5, z), rgb(Color3, 60, 50, 44), f, MAT.Wood).Name = "LanternPost"
			part("Part", Vector3.new(3, 0.6, 1), CFrame.new(x, y + 10.3, z) * yaw, rgb(Color3, 60, 50, 44), f, MAT.Wood)
			local lamp = part("Part", Vector3.new(1.4, 1.8, 1.4), CFrame.new(x, y + 9, z) * yaw * CFrame.new(1.2, 0, 0),
				gilded and rgb(Color3, 255, 214, 120) or rgb(Color3, 255, 190, 110), f, MAT.Neon)
			lamp.Name = "Lantern"
			lamp.CastShadow = false
		end
		if gilded then
			for k = 1, #pts - 1, 4 do
				local a, b = pts[k], pts[math.min(k + 4, #pts)]
				local pa = Vector3.new(a[1], groundY(a[1], a[2]) + 20, a[2])
				local pb = Vector3.new(b[1], groundY(b[1], b[2]) + 20, b[2])
				local len = (pb - pa).Magnitude
				if len > 1 then
					local z = part("Part", Vector3.new(90, 50, len + 30), lookAt((pa + pb) / 2, pb), rgb(Color3, 255, 220, 120), zonesF)
					z.Name = "NoPvP"
					z.Transparency = 1
					z.CanCollide = false
					z.CanQuery = false
					z.CastShadow = false
					z:SetAttribute("Zone", "The Gilded Path")
					pcall(function()
						z:AddTag("NoPvP")
					end)
				end
			end
		end
	end

	local TRUNK = rgb(Color3, 96, 70, 50)
	local BIRCHBARK = rgb(Color3, 224, 220, 208)
	local DIAMOND = CFrame.Angles(math.rad(45), 0, math.rad(35.26))
	local Y45 = CFrame.Angles(0, math.pi / 4, 0)
	local SIDE = CFrame.Angles(0, 0, math.pi / 2) -- turns a cylinder's X axis upright
	local function deco(p)
		p.CastShadow = false
		p.CanCollide = false
		p.CanQuery = false
		return p
	end
	local function blob(cf, s, col, f)
		return part("Part", Vector3.new(s, s, s), cf * DIAMOND, col, f)
	end
	-- a faceted crown: two cubes stood on a corner, turned 60 degrees apart, read as a low-poly ball;
	-- tall crowns (birches) stack the two instead
	local Y60 = CFrame.Angles(0, math.rad(60), 0)
	local function gem(cf, w, h, col, f)
		local e = w * 0.62
		if h > w * 1.3 then
			part("Part", Vector3.new(e, e, e), cf * CFrame.new(0, -h * 0.18, 0) * DIAMOND, col, f)
			part("Part", Vector3.new(e * 0.85, e * 0.85, e * 0.85), cf * CFrame.new(0, h * 0.22, 0) * Y60 * DIAMOND, shade(col, 1.08), f)
		else
			part("Part", Vector3.new(e, e, e), cf * DIAMOND, col, f)
			part("Part", Vector3.new(e, e, e), cf * Y60 * DIAMOND, shade(col, 1.08), f)
		end
	end
	local function cyl(len, d, cf, col, f, mat)
		local p = part("Part", Vector3.new(len, d, d), cf, col, f, mat)
		p.Shape = Enum.PartType.Cylinder
		return p
	end
	local LEAF = {
		oak = rgb(Color3, 72, 134, 62), bloom = rgb(Color3, 236, 134, 196), corrupt = rgb(Color3, 116, 134, 62),
		dark = rgb(Color3, 48, 86, 52), jungle = rgb(Color3, 56, 152, 76), autumn = rgb(Color3, 206, 136, 56),
		birch = rgb(Color3, 128, 174, 74), gold = rgb(Color3, 214, 176, 64),
	}
	local OAKS = { rgb(Color3, 72, 134, 62), rgb(Color3, 84, 142, 58), rgb(Color3, 62, 122, 64), rgb(Color3, 96, 146, 60) }
	local FLOWERS = { rgb(Color3, 240, 220, 90), rgb(Color3, 236, 120, 150), rgb(Color3, 245, 245, 245), rgb(Color3, 150, 130, 230),
		rgb(Color3, 232, 96, 72) }
	local GRASS = { rgb(Color3, 104, 154, 66), rgb(Color3, 122, 166, 70), rgb(Color3, 90, 140, 62), rgb(Color3, 150, 170, 80) }
	local function plantOne(kind, x, z, s, f, seed, y)
		y = y or groundY(x, z)
		local base = CFrame.new(x, y, z) * CFrame.Angles(0, hash(seed, 1, 1) * math.pi * 2, 0)
		local v = 0.9 + hash(seed, 6, 6) * 0.2
		local tilt = CFrame.Angles((hash(seed, 2, 2) - 0.5) * 0.2, 0, (hash(seed, 3, 3) - 0.5) * 0.2)
		stats.trees += 1
		if kind == "pine" or kind == "snowpine" or kind == "darkpine" then
			local green = (kind == "snowpine" and rgb(Color3, 52, 94, 72)) or (kind == "darkpine" and rgb(Color3, 40, 84, 60)) or rgb(Color3, 50, 108, 62)
			-- a cone from two crossed wedge prisms looks like a pine from every side; big ones get a lower skirt
			local hgt = 34 * s
			local snowy = kind == "snowpine"
			part("Part", Vector3.new(2.2 * s, hgt * 0.3, 2.2 * s), base * CFrame.new(0, hgt * 0.13, 0), TRUNK, f)
			local function cone(y0, w, h, col, col2)
				for r = 0, 1 do
					local cf = base * CFrame.new(0, y0 + h / 2, 0) * CFrame.Angles(0, r * math.pi / 2, 0)
					-- a WedgePart's tall face is on its +Z side, so the +Z half is turned round to meet the other in the middle
					part("WedgePart", Vector3.new(w * 0.5, h, w / 2), cf * CFrame.new(0, 0, w / 4) * CFrame.Angles(0, math.pi, 0), r == 0 and col or col2, f)
					part("WedgePart", Vector3.new(w * 0.5, h, w / 2), cf * CFrame.new(0, 0, -w / 4), r == 0 and col2 or col, f)
				end
			end
			if s > 1.9 then
				cone(hgt * 0.18, 17 * s, 13 * s, shade(green, v - 0.06), shade(green, v - 0.14))
			end
			-- snow pines are frosted: one prism dusted pale, the other green
			cone(hgt * 0.24, 13 * s, hgt * 0.76, snowy and lerpColor(green, rgb(Color3, 236, 242, 248), 0.55) or shade(green, v + 0.04), snowy and shade(green, v) or shade(green, v - 0.05))
		elseif kind == "birch" then
			local hgt = 20 * s
			part("Part", Vector3.new(1.5 * s, hgt, 1.5 * s), base * tilt * CFrame.new(0, hgt / 2 - 1, 0), BIRCHBARK, f)
			gem(base * tilt * CFrame.new(0, hgt + 2 * s, 0), 9 * s, 15 * s, shade(hash(seed, 4, 4) < 0.15 and LEAF.gold or LEAF.birch, v), f)
		elseif kind == "dead" then
			local c = rgb(Color3, 30, 28, 30)
			part("Part", Vector3.new(2.2 * s, 20 * s, 2.2 * s), base * CFrame.new(0, 9 * s, 0) * CFrame.Angles(0.1, 0, 0.08), c, f)
			part("Part", Vector3.new(1.2 * s, 9 * s, 1.2 * s), base * CFrame.new(2.5 * s, 15 * s, 0) * CFrame.Angles(0, 0, -0.7), c, f)
		elseif kind == "rock" or kind == "basalt" or kind == "redrock" or kind == "boulder" or kind == "snowrock" then
			local col = (kind == "basalt" and rgb(Color3, 42, 38, 40)) or (kind == "redrock" and rgb(Color3, 140, 104, 90)) or rgb(Color3, 132, 126, 120)
			local n = kind == "boulder" and 0 or 1 + math.floor(hash(seed, 7, 7) * 2)
			for r = 0, n do
				local rs = (9 - r * 3) * s
				part("Part", Vector3.new(rs, rs * 0.7, rs * 0.85), base * CFrame.new(r * 4 * s, rs * 0.2, r * 3 * s) * CFrame.Angles(hash(seed, r, 2), hash(seed, r, 3), hash(seed, r, 4)), shade(col, 0.9 + r * 0.07), f)
			end
			if kind == "snowrock" then
				part("Part", Vector3.new(7 * s, 1.2 * s, 6 * s), base * CFrame.new(0, 3.4 * s, 0) * CFrame.Angles(0.15, 0, 0.1), rgb(Color3, 238, 242, 248), f)
			end
		elseif kind == "glass" then
			for r = 0, 1 do
				local p = part("WedgePart", Vector3.new(2 * s, (14 - r * 5) * s, 5 * s), base * CFrame.new(r * 4, 6 * s, r * 2) * CFrame.Angles(0.3 - r * 0.6, r, 0.2), rgb(Color3, 170, 226, 236), f, MAT.Glass)
				p.Transparency = 0.3
			end
		elseif kind == "vine" then
			part("Part", Vector3.new(3.4 * s, 4.5 * s, 12 * s), base * CFrame.new(0, 2.4 * s, 0), rgb(Color3, 140 + math.floor(hash(seed, 5, 5) * 40), 26, 44), f)
		elseif kind == "bush" then
			local col = shade(OAKS[1 + math.floor(hash(seed, 9, 9) * 4) % 4], v * 0.95)
			gem(base * CFrame.new(0, 2.2 * s, 0), 7 * s, 5 * s, col, f)
		elseif kind == "berrybush" then
			gem(base * CFrame.new(0, 2.2 * s, 0), 7 * s, 5 * s, shade(rgb(Color3, 60, 116, 58), v), f)
			deco(part("Part", Vector3.new(1.2, 1.2, 1.2), base * CFrame.new(2 * s, 4.4 * s, 1.5 * s) * DIAMOND, rgb(Color3, 196, 40, 60), f))
		elseif kind == "tuft" then
			-- a clump of blades fanned out around one spot
			local col = shade(GRASS[1 + math.floor(hash(seed, 8, 8) * 4) % 4], v)
			for r = 0, 1 do
				local h = (2.6 + hash(seed, r, 12) * 1.8) * s
				deco(part("WedgePart", Vector3.new(0.35, h, 2.2 * s), base * CFrame.Angles(0, r * 2.4, 0) * CFrame.new(0.6, h / 2 - 0.3, 0) * CFrame.Angles(0, 0, -0.18), r == 1 and shade(col, 1.1) or col, f))
			end
		elseif kind == "tallgrass" then
			local col = shade(rgb(Color3, 168, 176, 84), v)
			for r = 0, 1 do
				deco(part("WedgePart", Vector3.new(0.35, 5 * s, 2.2 * s), base * CFrame.Angles(0, r * 1.9, 0) * CFrame.new(0.5, 2.2 * s, 0) * CFrame.Angles(0, 0, -0.12), shade(col, 1 + r * 0.08), f))
			end
		elseif kind == "fern" then
			local col = shade(rgb(Color3, 64, 120, 56), v)
			for r = 0, 1 do
				deco(part("WedgePart", Vector3.new(0.4, 1.6 * s, 5 * s), base * CFrame.Angles(0, r * math.pi, 0) * CFrame.new(0, 1.4 * s, 2.2 * s) * CFrame.Angles(-0.5, 0, 0), shade(col, 1 + r * 0.06), f))
			end
		elseif kind == "flowers" then
			local col = FLOWERS[1 + math.floor(hash(seed, 8, 8) * #FLOWERS) % #FLOWERS]
			for r = 0, 2 do
				deco(part("Part", Vector3.new(1.3, 1.3, 1.3), base * CFrame.new((r - 1) * 2.5, 1.1, hash(seed, r, 9) * 3) * DIAMOND, col, f))
			end
		elseif kind == "pinkflowers" then
			for r = 0, 2 do
				deco(part("Part", Vector3.new(1.4, 1.4, 1.4), base * CFrame.new((r - 1) * 2.6, 1.1, hash(seed, r, 9) * 3) * DIAMOND,
					r == 1 and rgb(Color3, 250, 236, 246) or rgb(Color3, 240, 120, 190), f))
			end
		elseif kind == "mushroom" then
			for r = 0, 0 do
				local cf = base * CFrame.new(r * 2.4, 0, r * 1.5)
				local sc = s * (1 - r * 0.35)
				deco(part("Part", Vector3.new(0.8 * sc, 2 * sc, 0.8 * sc), cf * CFrame.new(0, 1 * sc, 0), rgb(Color3, 236, 228, 214), f))
				deco(part("Part", Vector3.new(2.6 * sc, 1 * sc, 2.6 * sc), cf * CFrame.new(0, 2.2 * sc, 0) * Y45, rgb(Color3, 200, 46, 40), f))
			end
		elseif kind == "stump" then
			cyl(3 * s, 3.2 * s, base * CFrame.new(0, 1 * s, 0) * SIDE, TRUNK, f)
			deco(part("Part", Vector3.new(2.6 * s, 0.3, 2.6 * s), base * CFrame.new(0, 2.6 * s, 0) * Y45, rgb(Color3, 196, 160, 112), f))
		elseif kind == "log" then
			local p = cyl(16 * s, 2.6 * s, base * CFrame.new(0, 1.1 * s, 0) * CFrame.Angles(0, 0, 0.04), rgb(Color3, 104, 78, 56), f)
			p.Name = "FallenLog"
			deco(part("Part", Vector3.new(7 * s, 0.6, 1.8 * s), base * CFrame.new(-2 * s, 2.4 * s, 0), rgb(Color3, 86, 128, 58), f))
		elseif kind == "reeds" then
			for r = 0, 2 do
				local h = (6 + hash(seed, r, 13) * 4) * s
				local cf = base * CFrame.new((r - 1) * 1.6, h / 2 - 0.5, hash(seed, r, 14) * 2) * CFrame.Angles(0.08 * (r - 1), 0, 0.06)
				deco(part("Part", Vector3.new(0.4, h, 0.4), cf, rgb(Color3, 118, 140, 66), f))
				deco(part("Part", Vector3.new(0.8, 1.6, 0.8), cf * CFrame.new(0, h / 2 - 0.4, 0), rgb(Color3, 110, 78, 50), f))
			end
		elseif kind == "lily" then
			deco(part("Part", Vector3.new(4 * s, 0.2, 4 * s), CFrame.new(x, y + 0.15, z) * Y45, rgb(Color3, 70, 140, 66), f))
		elseif kind == "haybale" then
			cyl(5, 5, base * CFrame.new(0, 2.4, 0), rgb(Color3, 216, 186, 96), f).Name = "HayBale"
			if hash(seed, 9, 2) < 0.5 then
				cyl(5, 5, base * CFrame.new(6, 2.4, 1.5) * CFrame.Angles(0, 0.4, 0), rgb(Color3, 206, 176, 90), f)
			end
		elseif kind == "scarecrow" then
			part("Part", Vector3.new(0.7, 8, 0.7), base * CFrame.new(0, 4, 0), TRUNK, f)
			part("Part", Vector3.new(6, 0.6, 0.6), base * CFrame.new(0, 6, 0), TRUNK, f)
			part("Part", Vector3.new(2.6, 3, 1.4), base * CFrame.new(0, 5.6, 0), rgb(Color3, 150, 70, 54), f)
			part("Part", Vector3.new(1.6, 1.6, 1.6), base * CFrame.new(0, 8.1, 0), rgb(Color3, 220, 196, 120), f)
			part("Part", Vector3.new(3, 0.4, 3), base * CFrame.new(0, 9.1, 0) * Y45, rgb(Color3, 180, 150, 80), f)
		elseif kind == "standingstones" then
			for r = 0, 6 do
				local a = r / 7 * math.pi * 2
				local h = 9 + hash(seed, r, 15) * 6
				local p = part("Part", Vector3.new(3.5, h, 2.5), base * CFrame.new(math.cos(a) * 16, h / 2 - 1, math.sin(a) * 16) * CFrame.Angles(0, -a, (hash(seed, r, 16) - 0.5) * 0.15),
					shade(rgb(Color3, 140, 136, 128), 0.9 + hash(seed, r, 17) * 0.2), f)
				p.Name = "StandingStone"
			end
			part("Part", Vector3.new(6, 1.6, 4), base * CFrame.new(0, 0.4, 0), rgb(Color3, 120, 116, 110), f)
		elseif kind == "windmill" then
			local stone = rgb(Color3, 196, 186, 166)
			part("Part", Vector3.new(14, 26, 14), base * CFrame.new(0, 12, 0), stone, f)
			part("Part", Vector3.new(12, 26, 12), base * CFrame.new(0, 13, 0) * Y45, shade(stone, 0.94), f)
			part("WedgePart", Vector3.new(16, 9, 8), base * CFrame.new(0, 29.5, 4) * CFrame.Angles(0, math.pi, 0), rgb(Color3, 150, 74, 56), f)
			part("WedgePart", Vector3.new(16, 9, 8), base * CFrame.new(0, 29.5, -4), rgb(Color3, 136, 66, 50), f)
			part("Part", Vector3.new(3, 5, 1), base * CFrame.new(0, 3, -7.4), rgb(Color3, 96, 66, 44), f, MAT.Wood)
			local hub = base * CFrame.new(0, 24, -8.6)
			part("Part", Vector3.new(2.4, 2.4, 2), hub, TRUNK, f, MAT.Wood)
			local spin = hash(seed, 5, 1) * math.pi
			for r = 0, 3 do
				local arm = hub * CFrame.Angles(0, 0, spin + r * math.pi / 2)
				part("Part", Vector3.new(1, 22, 0.6), arm * CFrame.new(0, 11, -0.6), TRUNK, f, MAT.Wood).Name = "WindmillSail"
				deco(part("Part", Vector3.new(4.5, 16, 0.3), arm * CFrame.new(2.6, 13, -0.6), rgb(Color3, 236, 228, 206), f, MAT.Fabric))
			end
		elseif kind == "bones" then
			local c = rgb(Color3, 214, 206, 186)
			for r = 0, 2 do
				part("Part", Vector3.new(1.2, 9 - r, 1.2), base * CFrame.new(r * 3 - 3, 3.5, 0) * CFrame.Angles(0, 0, 0.5 - r * 0.15), c, f)
			end
		else
			local leaf = LEAF[kind] or OAKS[1 + math.floor(hash(seed, 9, 9) * 4) % 4]
			local hgt = (kind == "jungle" and 22 or 13) * s
			part("Part", Vector3.new(2.4 * s, hgt, 2.4 * s), base * tilt * CFrame.new(0, hgt / 2 - 1, 0), TRUNK, f)
			gem(base * tilt * CFrame.new(0, hgt + 4 * s, 0), (kind == "jungle" and 18 or 15) * s, (kind == "jungle" and 9 or 12) * s, shade(leaf, v), f)
			if s >= 2.1 then
				gem(base * tilt * CFrame.new(4.5 * s, hgt + 1 * s, 2.5 * s) * Y45, 9 * s, 8 * s, shade(leaf, v * 0.9), f)
			end
		end
	end

	stats.byKind = {}
	local function plant(kind, x, z, s, f, seed, y)
		local p0 = stats.parts
		plantOne(kind, x, z, s, f, seed, y)
		stats.byKind[kind] = (stats.byKind[kind] or 0) + stats.parts - p0
	end

	-------------------------------------------------------------- towns and landmarks (before nature, so trees keep out)
	local townCells = {}
	local function reserve(x, z, radius)
		local i, j = cellAt(x, z)
		local r = math.ceil(radius / CELL)
		for di = -r, r do
			for dj = -r, r do
				if (di * di + dj * dj) * CELL * CELL <= radius * radius then
					townCells[(j + dj) * NX + i + di] = true
				end
			end
		end
	end
	for _, loc in ipairs(data.locations) do
		reserve(loc.x, loc.z, loc.size + 50)
	end
	for _, lm in ipairs(data.landmarks or {}) do
		reserve(lm.x, lm.z, lm.size)
	end

	local Towns = opts.towns
	local ctx = {
		part = part, folder = folder, groundY = groundY, hash = hash, ribbon = ribbon, lookAt = lookAt,
		shade = shade, lerpColor = lerpColor, stats = stats,
		rgb = function(r, g, b)
			return Color3.fromRGB(r, g, b)
		end,
		Vector3 = Vector3, CFrame = CFrame, Color3 = Color3, Enum = Enum, Instance = Instance, plant = plant,
		UDim2 = env.UDim2, Font = env.Font,
	}
	-- the major cities: a shell out here, the full city in its own instance (MapCities)
	local Cities = opts.cities
	local cityStore, gatehouseF = nil, nil
	if Cities then
		cityStore = Instance.new("Folder")
		cityStore.Name = "CityInstances"
		gatehouseF = folder("CityGatehouses", root)
	end
	local function nearestGate(list, angle)
		local best, bestD = nil, math.huge
		for _, g in ipairs(list) do
			local d = math.abs(((g.angle - angle + math.pi) % (math.pi * 2)) - math.pi)
			if d < bestD then
				best, bestD = g, d
			end
		end
		return best
	end
	local function buildInstanced(f, loc)
		local spec = Cities.SPECS[loc.name]
		local owGates = Towns.shell(ctx, f, loc, groundY(loc.x, loc.z), spec)
		local p0 = stats.parts
		local res = Cities.build(ctx, Towns, loc.name)
		stats.cityParts = (stats.cityParts or 0) + stats.parts - p0
		res.city.Parent = cityStore
		res.gatehouses.Parent = gatehouseF
		for _, g in ipairs(owGates) do
			local target = nearestGate(res.gates, g.angle)
			local trig = part("Part", Vector3.new(30, 22, 8), g.cf * CFrame.new(0, 11, 1), Color3.new(1, 1, 1), f)
			trig.Name = "CityGateEntry"
			trig.Transparency = 1
			trig.CanCollide = false
			trig.CanQuery = false
			trig.CastShadow = false
			trig.CanTouch = true
			trig:SetAttribute("City", loc.name)
			trig:SetAttribute("Gate", target.name)
			trig:AddTag("CityGateEntry")
		end
		for _, e in ipairs(res.exits) do
			local og = nearestGate(owGates, e.angle)
			local out = (og.cf * CFrame.new(0, 0, 46)).Position
			local pos = Vector3.new(out.X, groundY(out.X, out.Z) + 0.5, out.Z)
			e.trigger:SetAttribute("ReturnPos", pos)
			e.trigger:SetAttribute("ReturnLook", (pos - Vector3.new(loc.x, pos.Y, loc.z)).Unit)
		end
		stats.cities = (stats.cities or 0) + 1
	end
	local function marker(name, x, z, attrs)
		local m = part("Part", Vector3.new(4, 4, 4), CFrame.new(x, groundY(x, z) + 6, z), Color3.new(1, 1, 1), markersF)
		m.Name = name
		m.Transparency = 1
		m.CanCollide = false
		m.CanQuery = false
		m.CastShadow = false
		for k, v in pairs(attrs) do
			m:SetAttribute(k, v)
		end
	end
	local townStart = stats.parts
	if Towns then
		for n, loc in ipairs(data.locations) do
			local f = folder(loc.name, townsF)
			ctx.seed, ctx.n = n * 101, 0
			if Cities and Cities.SPECS[loc.name] then
				buildInstanced(f, loc)
			else
				Towns.build(ctx, f, loc, groundY(loc.x, loc.z))
			end
			stats.towns += 1
			marker(loc.name, loc.x, loc.z, { Kind = loc.kind, Style = loc.style, Radius = loc.size })
		end
		for n, lm in ipairs(data.landmarks or {}) do
			ctx.seed, ctx.n = 7000 + n * 31, 0
			Towns.landmark(ctx, folder(lm.name, landmarksF), lm)
			marker(lm.name, lm.x, lm.z, { Kind = lm.kind, Radius = lm.size })
		end
		if data.wall then
			ctx.seed, ctx.n = 9001, 0
			Towns.wallOfLight(ctx, folder("The Wall of Light", landmarksF), data.wall)
		end
		if data.ferry then
			Towns.ferryLights(ctx, folder("Ferry Route", landmarksF), data.ferry)
		end
	end
	stats.townParts = stats.parts - townStart

	-------------------------------------------------------------- nature
	-- Forests grow where a slow noise says so, more in valleys and on lower hillsides, and
	-- thin out at their edges; open ground gets grass clumps, flowers and the odd lone tree.
	local KIND = { f = "oak", g = "oak", n = "darkpine", p = "snowpine", j = "corrupt", r = "bloom", h = "dark", q = "jungle",
		a = "dead", d = "glass", m = "rock", v = "basalt", k = "redrock", x = "rock" }
	local FOREST = { f = 0.78, n = 0.85, p = 0.4, q = 0.85, h = 0.72, j = 0.3, r = 0.35, g = 0 }
	local MEADOW = { g = true, f = true, j = true, h = true, r = true, q = true, n = true }
	local function forestKind(b, i, j, s)
		local h = hv(i, j)
		local roll = hash(i, j, s)
		if b == "g" or b == "f" then
			if h > 150 then
				return "pine"
			elseif h > 70 then
				return roll < 0.5 and "pine" or (roll < 0.85 and "oak" or "birch")
			end
			return roll < 0.5 and "oak" or (roll < 0.72 and "birch" or (roll < 0.94 and "pine" or "autumn"))
		elseif b == "h" then
			return roll < 0.35 and "darkpine" or "dark"
		elseif b == "n" then
			return roll < 0.12 and "birch" or "darkpine"
		elseif b == "r" then
			return roll < 0.75 and "bloom" or "birch"
		elseif b == "j" then
			return roll < 0.55 and "corrupt" or (roll < 0.8 and "bloom" or "oak")
		end
		return KIND[b] or "oak"
	end
	local function forestAt(b, i, j)
		local base = FOREST[b]
		if not base then
			return 0
		end
		local patch = vnoise(i / 13, j / 13, 91) * 0.65 + vnoise(i / 4, j / 4, 92) * 0.35
		local h = hv(i, j)
		local around = (hv(i - 3, j) + hv(i + 3, j) + hv(i, j - 3) + hv(i, j + 3)) / 4
		local valley = math.clamp((around - h) / 25, -0.4, 0.6) -- ground lower than its neighbours
		if b == "g" then
			return (patch - 0.56) * 2.6 + valley * 0.7
		end
		return base + (patch - 0.5) * 1.3 + valley * 0.4
	end

	local riverCells = {}
	for _, rp in ipairs(riverPts) do
		local i, j = cellAt(rp[1], rp[2])
		for di = -1, 1 do
			for dj = -1, 1 do
				riverCells[(j + dj) * NX + i + di] = true
			end
		end
	end
	local function isWater(i, j)
		local b = bio(i, j)
		return b == "o"
	end

	local natureStart = stats.parts
	local lastMill = {}
	for j = 0, NZ - 1 do
		for i = 0, NX - 1 do
			local key = j * NX + i
			if not townCells[key] then
				local b = bio(i, j)
				local slope = math.abs(hv(i + 1, j + 1) - hv(i, j)) + math.abs(hv(i + 1, j) - hv(i, j + 1))
				local f = chunkFolder(i, j)
				local onRoad = roadCells[key]
				local onRiver = riverCells[key]
				local x0, z0 = wx(i), wz(j)
				local function spot(salt)
					local x, z = x0 + (0.08 + hash(i, j, salt) * 0.84) * CELL, z0 + (0.08 + hash(i, j, salt + 1) * 0.84) * CELL
					local ci, cj = cellAt(x, z)
					local k2 = cj * NX + ci
					if roadCells[k2] or townCells[k2] or (riverCells[k2] and onRiver) then
						return nil
					end
					return x, z
				end
				local isField = false
				-- the Orchard's farmland: fields in patchwork, and fruit orchards in rows
				if b == "g" and not onRoad and not onRiver and slope < 8 then
					local farm = vnoise(i / 7, j / 7, 33)
					if farm > 0.62 and hash(i, j, 34) < 0.8 then
						isField = true
						local fc = ({ rgb(Color3, 214, 190, 92), rgb(Color3, 150, 176, 72), rgb(Color3, 168, 132, 88), rgb(Color3, 190, 176, 96) })[1 + math.floor(hash(i, j, 35) * 4) % 4]
						local x, z = x0 + CELL / 2, z0 + CELL / 2
						local yaw = (hash(i, j, 36) - 0.5) * 0.1
						local lo, hi = math.huge, -math.huge
						for _, o in ipairs({ { -0.43, -0.43 }, { 0.43, -0.43 }, { -0.43, 0.43 }, { 0.43, 0.43 }, { 0, 0 } }) do
							local gy = groundY(x + o[1] * CELL, z + o[2] * CELL)
							lo, hi = math.min(lo, gy), math.max(hi, gy)
						end
						local top = hi + 0.3
						local thickF = top - lo + 1
						local p = part("Part", Vector3.new(CELL * 0.86, thickF, CELL * 0.86), CFrame.new(x, top - thickF / 2, z) * CFrame.Angles(0, yaw, 0), fc, f)
						p.CastShadow = false
						p.Name = "Field"
						-- crop rows on green and gold fields
						if fc.G > fc.R * 0.85 or hash(i, j, 41) < 0.4 then
							for r = 0, 2 do
								local rz = (r - 1) * 16
								local q = part("Part", Vector3.new(CELL * 0.8, 1, 3), CFrame.new(x, top + 0.4, z) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, rz), shade(fc, 0.86), f)
								q.CastShadow = false
								q.CanCollide = false
							end
						end
						local roll = hash(i, j, 42)
						local far = true
						for _, m in ipairs(lastMill) do
							if (m[1] - x) ^ 2 + (m[2] - z) ^ 2 < 900 * 900 then
								far = false
							end
						end
						if roll < 0.06 and far and not isDetail(i, j) then
							table.insert(lastMill, { x, z })
							plant("windmill", x + 40, z + 10, 1, f, key)
						elseif roll < 0.2 then
							plant("haybale", x + (hash(i, j, 43) - 0.5) * 30, z + (hash(i, j, 44) - 0.5) * 30, 1, f, key)
						elseif roll < 0.24 then
							plant("scarecrow", x, z, 1, f, key)
						end
					elseif farm < 0.3 and vnoise(i / 5, j / 5, 37) > 0.55 then
						isField = true
						for r = 0, 2 do
							for c = 0, 2 do
								local x, z = x0 + 11 + r * 21, z0 + 11 + c * 21
								local y = groundY(x, z)
								stats.trees += 1
								part("Part", Vector3.new(1.4, 6, 1.4), CFrame.new(x, y + 2.5, z), TRUNK, f)
								local fruit = hash(i + r, j + c, 39)
								gem(CFrame.new(x, y + 8, z) * CFrame.Angles(0, hash(i + r, j + c, 38), 0), 7, 6,
									fruit < 0.3 and rgb(Color3, 120, 150, 60) or (fruit > 0.85 and rgb(Color3, 232, 196, 214) or rgb(Color3, 84, 140, 62)), f)
							end
						end
					end
				end

				if b == "w" then
					if not onRoad and hash(i, j, 31) < CFG.vineDensity and slope < 24 then
						for r = 0, 3 do
							plant("vine", x0 + 8 + r * 15, z0 + CELL / 2, 1.2, f, key * 4 + r)
						end
					end
				elseif not onRoad and not isField then
					local fd = forestAt(b, i, j)
					if slope > 40 then
						fd -= (slope - 40) / 30
					end
					local nTrees = 0
					if fd > 0.7 then
						nTrees = hash(i, j, 89) < 0.35 and 3 or 2
					elseif fd > 0.4 then
						nTrees = hash(i, j, 89) < 0.6 and 2 or 1
					elseif fd > 0.12 then
						nTrees = hash(i, j, 90) < 0.6 and 1 or 0
					end
					if nTrees > 0 then
						-- forest: big trees on a jittered 2x2 grid, one smaller one, and undergrowth
						local q0 = math.floor(hash(i, j, 93) * 4)
						for t = 0, nTrees - 1 do
							local q = (q0 + t) % 4
							local x = x0 + (q % 2) * CELL / 2 + (0.15 + hash(i, j, 94 + t) * 0.7) * CELL / 2
							local z = z0 + math.floor(q / 2) * CELL / 2 + (0.15 + hash(i, j, 98 + t) * 0.7) * CELL / 2
							local ci, cj = cellAt(x, z)
							if not roadCells[cj * NX + ci] and not riverCells[cj * NX + ci] then
								local kind = forestKind(b, i, j, 100 + t)
								local s = t == 2 and (0.9 + hash(i, j, 104) * 0.3) or (1.4 + hash(i, j, 105 + t) * 0.9)
								if kind == "pine" or kind == "darkpine" or kind == "snowpine" then
									s *= 0.9
								end
								plant(kind, x, z, s, f, key * 5 + t)
							end
						end
						local u = hash(i, j, 110)
						local x, z = spot(111)
						if x and (b == "f" or b == "g" or b == "h" or b == "n" or b == "q" or b == "j" or b == "r") then
							local kind = u < 0.22 and "bush" or (u < 0.6 and "fern" or (u < 0.7 and "berrybush" or (u < 0.8 and "mushroom" or (u < 0.88 and "stump" or (u < 0.96 and "log" or "boulder")))))
							plant(kind, x, z, kind == "boulder" and 0.6 or 1, f, key * 5 + 4)
						elseif x and b == "p" and u < 0.2 then
							plant("snowrock", x, z, 0.6, f, key * 5 + 4)
						end
					else
						local dens = CFG.treeDensity[b] or 0
						if dens > 0 and hash(i, j, 21) < dens and (slope < 50 or b == "m" or b == "k" or b == "v") then
							local kind = KIND[b]
							if b == "g" or b == "f" then
								kind = forestKind(b, i, j, 22)
							end
							local x, z = spot(23)
							if x then
								plant(kind, x, z, 0.9 + hash(i, j, 25) * 0.7, f, key)
							end
						end
					end
					-- open ground: grass clumps and flowers, thicker where players walk
					if MEADOW[b] and nTrees < 2 and slope < 30 then
						local clump = vnoise(i / 3, j / 3, 95)
						local n = (clump > 0.5 and 1 or 0) + (isDetail(i, j) and 1 or 0)
						for r = 0, n - 1 do
							local x, z = spot(120 + r * 2)
							if x then
								plant((b == "g" and hash(i, j, 130 + r) < 0.25) and "tallgrass" or "tuft", x, z, 1 + hash(i, j, 131 + r) * 0.4, f, key * 7 + r)
							end
						end
						if b == "r" or vnoise(i / 5, j / 5, 96) > 0.68 then
							local x, z = spot(140)
							if x then
								plant(b == "r" and "pinkflowers" or "flowers", x, z, 1, f, key * 7 + 5)
							end
						end
						local roll = hash(i, j, 141)
						if roll < 0.025 then
							local x, z = spot(142)
							if x then
								plant("boulder", x, z, 0.5 + hash(i, j, 143) * 0.5, f, key * 7 + 6)
							end
						elseif roll < 0.04 and isDetail(i, j) then
							local x, z = spot(144)
							if x then
								plant("bush", x, z, 1, f, key * 7 + 6)
							end
						elseif roll > 0.9985 and b == "g" and slope < 10 then
							plant("standingstones", x0 + CELL / 2, z0 + CELL / 2, 1, f, key)
						end
					elseif (b == "m" or b == "k" or b == "x") and hash(i, j, 150) < 0.07 then
						local x, z = spot(151)
						if x then
							plant(hv(i, j) > CFG.snowLine and "snowrock" or (b == "k" and "redrock" or "boulder"), x, z, 0.6 + hash(i, j, 152) * 0.6, f, key * 7 + 6)
						end
					elseif b == "a" and hash(i, j, 153) < 0.04 then
						local x, z = spot(154)
						if x then
							plant(hash(i, j, 155) < 0.5 and "bones" or "basalt", x, z, 0.6, f, key * 7 + 6)
						end
					end
					-- shores: reeds on green coasts
					if MEADOW[b] and hv(i, j) < 10 and (isWater(i - 1, j) or isWater(i + 1, j) or isWater(i, j - 1) or isWater(i, j + 1)) and hash(i, j, 160) < 0.6 then
						local x, z = spot(161)
						if x and groundY(x, z) > 0.6 then
							plant("reeds", x, z, 1, f, key * 7 + 3)
						end
					end
				end
			end
		end
	end
	-- river banks: reeds, stones and lily pads
	for k, rp in ipairs(riverPts) do
		if k % 3 == 0 then
			local nx, nz = rp[3], rp[4]
			for side = -1, 1, 2 do
				local roll = hash(k, side, 170)
				local d = 27 + hash(k, side, 171) * 6
				local x, z = rp[1] + nx * d * side, rp[2] + nz * d * side
				local ci, cj = cellAt(x, z)
				local b = bio(ci, cj)
				if not townCells[cj * NX + ci] and not roadCells[cj * NX + ci] and b ~= "o" then
					local f = chunkAt(x, z)
					if roll < 0.45 and MEADOW[b] then
						plant("reeds", x, z, 1, f, k * 2 + side)
					elseif roll < 0.6 then
						plant("boulder", x, z, 0.35, f, k * 2 + side)
					end
				end
			end
			if rp[5] == "fresh" and hash(k, 0, 172) < 0.25 then
				local off = (hash(k, 0, 173) - 0.5) * 30
				plant("lily", rp[1] + nx * off, rp[2] + nz * off, 0.8 + hash(k, 0, 174) * 0.6, chunkAt(rp[1], rp[2]), k, rp[6] + 0.6)
			end
		end
	end
	stats.natureParts = stats.parts - natureStart

	-------------------------------------------------------------- clouds
	local cloudF = folder("Clouds", skyF)
	for k = 1, CFG.clouds do
		local x, z = X0 + hash(k, 1, 77) * W, Z0 + hash(k, 2, 77) * D
		local i, j = cellAt(x, z)
		if bio(i, j) ~= "s" then
			local y = 1300 + hash(k, 3, 77) * 500
			local s = 120 + hash(k, 4, 77) * 140
			for c = 0, 4 do
				local p = part("Part", Vector3.new(s * (1 - c * 0.12), s * 0.55, s * (0.8 - c * 0.08)),
					CFrame.new(x + (c - 2) * s * 0.45, y + hash(k, c, 78) * s * 0.25, z + (hash(k, c, 79) - 0.5) * s * 0.6) * CFrame.Angles(0, hash(k, c, 80), 0),
					rgb(Color3, 250, 250, 252), cloudF)
				p.CanCollide = false
				p.CastShadow = false
				p.CanQuery = false
			end
		end
	end

	-------------------------------------------------------------- spawn
	for _, loc in ipairs(data.locations) do
		if loc.style == "hearth" then
			local x, z = loc.x - 30, loc.z + 40
			local sp = Instance.new("SpawnLocation")
			sp.Name = "HearthholmSpawn"
			sp.Anchored = true
			sp.Size = Vector3.new(14, 1, 14)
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
		atm.Density = 0.28
		atm.Offset = 0.12
		atm.Color = rgb(Color3, 199, 214, 226)
		atm.Decay = rgb(Color3, 120, 132, 150)
		atm.Glare = 0.2
		atm.Haze = 1.2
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
		pcall(function()
			opts.workspace.StreamingEnabled = true
			opts.workspace.StreamingMinRadius = 256
			opts.workspace.StreamingTargetRadius = 1280
		end)
	end

	root.Parent = opts.parent
	return root, stats, cityStore
end

return Builder
