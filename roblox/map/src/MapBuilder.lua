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
	local stats = { parts = 0, triangles = 0, trees = 0, towns = 0, houses = 0 }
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
		r = { rgb(Color3, 206, 102, 170), rgb(Color3, 184, 88, 160) },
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
		if bestN * 4 >= sp * sp * 3 or sp <= 2 then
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
					n += 1
					local d = (gx * gx + gz * gz) / 100
					local sz = 600 + hash(n, 3, 3) * 500
					local c = part("Part", Vector3.new(sz, 140 + hash(n, 5, 3) * 120, sz * (0.7 + hash(n, 6, 3) * 0.3)),
						CFrame.new(x, 900 + hash(n, 4, 3) * 140 - d * 120, z) * CFrame.Angles(math.rad(hash(n, 7, 3) * 24 - 12), hash(n, 8, 3) * math.pi, math.rad(hash(n, 9, 3) * 24 - 12)),
						shade(ashColor, 0.8 + hash(n, 10, 3) * 0.4), roof)
					c.Name = "AshCloud"
					c.CanCollide = false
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

	for _, river in ipairs(data.rivers or {}) do
		local f = folder(river.name, waterF)
		local col = river.kind == "wine" and rgb(Color3, 150, 36, 58) or rgb(Color3, 90, 170, 196)
		for _, p in ipairs((ribbon(river.points, 46, 32, col, f, 1.0, MAT.Glass, "River"))) do
			p.Transparency = 0.12
			p.CanCollide = false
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
	local DIAMOND = CFrame.Angles(math.rad(45), 0, math.rad(35.26))
	local function blob(cf, s, col, f)
		return part("Part", Vector3.new(s, s, s), cf * DIAMOND, col, f)
	end
	local LEAF = {
		oak = rgb(Color3, 72, 134, 62), bloom = rgb(Color3, 228, 124, 192), corrupt = rgb(Color3, 116, 134, 62),
		dark = rgb(Color3, 48, 86, 52), jungle = rgb(Color3, 56, 152, 76), autumn = rgb(Color3, 196, 132, 58),
	}
	local FLOWERS = { rgb(Color3, 240, 220, 90), rgb(Color3, 236, 120, 150), rgb(Color3, 245, 245, 245), rgb(Color3, 150, 130, 230) }
	local function plant(kind, x, z, s, f, seed)
		local y = groundY(x, z)
		local base = CFrame.new(x, y, z) * CFrame.Angles(0, hash(seed, 1, 1) * math.pi * 2, 0)
		local v = 0.9 + hash(seed, 6, 6) * 0.2
		stats.trees += 1
		if kind == "pine" or kind == "snowpine" or kind == "darkpine" then
			local green = (kind == "snowpine" and rgb(Color3, 52, 94, 72)) or (kind == "darkpine" and rgb(Color3, 40, 84, 60)) or rgb(Color3, 50, 108, 62)
			local tiers = s > 1.25 and 3 or 2
			local hgt = 30 * s
			part("Part", Vector3.new(2.2 * s, hgt * 0.45, 2.2 * s), base * CFrame.new(0, hgt * 0.2, 0), TRUNK, f)
			for t = 0, tiers - 1 do
				local w = (15 - t * 4) * s
				local h = (13 - t * 2) * s
				local cf = base * CFrame.new(0, hgt * 0.25 + t * 8 * s + h / 2, 0) * CFrame.Angles(0, t * math.pi / 2, 0)
				local top = t == tiers - 1 and kind == "snowpine"
				part("WedgePart", Vector3.new(w, h, w / 2), cf * CFrame.new(0, 0, w / 4), top and rgb(Color3, 236, 242, 246) or shade(green, v + t * 0.06), f)
				part("WedgePart", Vector3.new(w, h, w / 2), cf * CFrame.new(0, 0, -w / 4) * CFrame.Angles(0, math.pi, 0), top and rgb(Color3, 214, 224, 232) or shade(green, (v - 0.08) + t * 0.06), f)
			end
		elseif kind == "dead" then
			local c = rgb(Color3, 30, 28, 30)
			part("Part", Vector3.new(2.2 * s, 20 * s, 2.2 * s), base * CFrame.new(0, 9 * s, 0) * CFrame.Angles(0.1, 0, 0.08), c, f)
			part("Part", Vector3.new(1.2 * s, 9 * s, 1.2 * s), base * CFrame.new(2.5 * s, 15 * s, 0) * CFrame.Angles(0, 0, -0.7), c, f)
		elseif kind == "rock" or kind == "basalt" or kind == "redrock" then
			local col = (kind == "basalt" and rgb(Color3, 42, 38, 40)) or (kind == "redrock" and rgb(Color3, 140, 104, 90)) or rgb(Color3, 132, 126, 120)
			for r = 0, 1 + math.floor(hash(seed, 7, 7) * 2) do
				local rs = (9 - r * 3) * s
				part("Part", Vector3.new(rs, rs * 0.7, rs * 0.85), base * CFrame.new(r * 4 * s, rs * 0.2, r * 3 * s) * CFrame.Angles(hash(seed, r, 2), hash(seed, r, 3), hash(seed, r, 4)), shade(col, 0.9 + r * 0.07), f)
			end
		elseif kind == "glass" then
			for r = 0, 1 do
				local p = part("WedgePart", Vector3.new(2 * s, (14 - r * 5) * s, 5 * s), base * CFrame.new(r * 4, 6 * s, r * 2) * CFrame.Angles(0.3 - r * 0.6, r, 0.2), rgb(Color3, 170, 226, 236), f, MAT.Glass)
				p.Transparency = 0.3
			end
		elseif kind == "vine" then
			part("Part", Vector3.new(3.4 * s, 4.5 * s, 12 * s), base * CFrame.new(0, 2.4 * s, 0), rgb(Color3, 140 + math.floor(hash(seed, 5, 5) * 40), 26, 44), f)
		elseif kind == "bush" then
			blob(base * CFrame.new(0, 2 * s, 0), 6 * s, shade(rgb(Color3, 72, 128, 60), v), f)
			blob(base * CFrame.new(3 * s, 1.4 * s, 1 * s), 4 * s, shade(rgb(Color3, 86, 140, 64), v), f)
		elseif kind == "tuft" then
			local col = shade(rgb(Color3, 108, 156, 70), v)
			part("WedgePart", Vector3.new(0.4, 3 * s, 2 * s), base * CFrame.new(0, 1.2 * s, 0), col, f).CastShadow = false
			part("WedgePart", Vector3.new(0.4, 2.4 * s, 2 * s), base * CFrame.new(0, 1 * s, 0) * CFrame.Angles(0, 2.1, 0), col, f).CastShadow = false
		elseif kind == "flowers" then
			local col = FLOWERS[1 + math.floor(hash(seed, 8, 8) * 4) % 4]
			for r = 0, 2 do
				local p = part("Part", Vector3.new(1.2, 1.2, 1.2), base * CFrame.new((r - 1) * 2.5, 1, hash(seed, r, 9) * 3) * DIAMOND, col, f)
				p.CastShadow = false
				p.CanCollide = false
			end
		else
			local leaf = LEAF[kind] or LEAF.oak
			local hgt = (kind == "jungle" and 22 or 14) * s
			part("Part", Vector3.new(2.4 * s, hgt, 2.4 * s), base * CFrame.new(0, hgt / 2 - 1, 0), TRUNK, f)
			blob(base * CFrame.new(0, hgt + 3 * s, 0), 12 * s, shade(leaf, v), f)
			blob(base * CFrame.new(4 * s, hgt + 1 * s, 2 * s), 8 * s, shade(leaf, v * 0.92), f)
			blob(base * CFrame.new(-3 * s, hgt + 6 * s, -2 * s), 8 * s, shade(leaf, v * 1.08), f)
		end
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
	}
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
	if Towns then
		for n, loc in ipairs(data.locations) do
			local f = folder(loc.name, townsF)
			ctx.seed, ctx.n = n * 101, 0
			Towns.build(ctx, f, loc, groundY(loc.x, loc.z))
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

	-------------------------------------------------------------- nature
	local KIND = { f = "oak", g = "oak", n = "darkpine", p = "snowpine", j = "corrupt", r = "bloom", h = "dark", q = "jungle",
		a = "dead", d = "glass", m = "rock", v = "basalt", k = "redrock", x = "rock" }
	for j = 0, NZ - 1 do
		for i = 0, NX - 1 do
			local key = j * NX + i
			if not townCells[key] then
				local b = bio(i, j)
				local slope = math.abs(hv(i + 1, j + 1) - hv(i, j)) + math.abs(hv(i + 1, j) - hv(i, j + 1))
				local f = chunkFolder(i, j)
				local onRoad = roadCells[key]
				if b == "w" then
					if not onRoad and hash(i, j, 31) < CFG.vineDensity and slope < 24 then
						for r = 0, 3 do
							plant("vine", wx(i) + 8 + r * 15, wz(j) + CELL / 2, 1.2, f, key * 4 + r)
						end
					end
				elseif not onRoad then
					local dens = CFG.treeDensity[b] or 0
					if dens > 0 and hash(i, j, 21) < dens and (slope < 50 or b == "m" or b == "k" or b == "v") then
						local kind = KIND[b]
						if b == "f" and (hv(i, j) > 90 or hash(i, j, 22) < 0.3) then
							kind = "pine"
						elseif b == "f" and hash(i, j, 22) > 0.93 then
							kind = "autumn"
						end
						plant(kind, wx(i) + (0.15 + hash(i, j, 23) * 0.7) * CELL, wz(j) + (0.15 + hash(i, j, 24) * 0.7) * CELL, 0.85 + hash(i, j, 25) * 0.6, f, key)
						if hash(i, j, 26) < (CFG.secondTree[b] or 0) then
							plant(kind, wx(i) + (0.1 + hash(i, j, 27) * 0.8) * CELL, wz(j) + (0.1 + hash(i, j, 28) * 0.8) * CELL, 0.8 + hash(i, j, 29) * 0.5, f, key + 7)
						end
					end
				end
				-- the Orchard's farmland: fields in patchwork, and fruit orchards in rows
				if b == "g" and not onRoad and slope < 8 then
					local farm = vnoise(i / 7, j / 7, 33)
					if farm > 0.62 and hash(i, j, 34) < 0.8 then
						local fc = ({ rgb(Color3, 214, 190, 92), rgb(Color3, 150, 176, 72), rgb(Color3, 168, 132, 88), rgb(Color3, 190, 176, 96) })[1 + math.floor(hash(i, j, 35) * 4) % 4]
						local x, z = wx(i) + CELL / 2, wz(j) + CELL / 2
						local p = part("Part", Vector3.new(CELL * 0.86, 2, CELL * 0.86), CFrame.new(x, groundY(x, z) - 0.6, z) * CFrame.Angles(0, (hash(i, j, 36) - 0.5) * 0.1, 0), fc, f)
						p.CastShadow = false
						p.Name = "Field"
					elseif farm < 0.3 and vnoise(i / 5, j / 5, 37) > 0.55 then
						for r = 0, 2 do
							for c = 0, 2 do
								local x, z = wx(i) + 11 + r * 21, wz(j) + 11 + c * 21
								local y = groundY(x, z)
								stats.trees += 1
								part("Part", Vector3.new(1.4, 6, 1.4), CFrame.new(x, y + 2.5, z), TRUNK, f)
								blob(CFrame.new(x, y + 7.5, z) * CFrame.Angles(0, hash(i + r, j + c, 38), 0), 7,
									hash(i + r, j + c, 39) < 0.3 and rgb(Color3, 120, 150, 60) or rgb(Color3, 84, 140, 62), f)
							end
						end
					end
				end
				-- ground cover where players walk: along roads and around towns
				if isDetail(i, j) and (b == "g" or b == "f" or b == "j" or b == "h") and slope < 30 then
					for r = 0, 2 do
						if hash(i, j, 40 + r) < CFG.coverDensity then
							local x, z = wx(i) + hash(i, j, 50 + r) * CELL, wz(j) + hash(i, j, 60 + r) * CELL
							local ci, cj = cellAt(x, z)
							if not roadCells[cj * NX + ci] then
								local roll = hash(i, j, 80 + r)
								local kind = roll < 0.5 and "tuft" or (roll < 0.78 and "bush" or (roll < 0.93 and "flowers" or "rock"))
								plant(kind, x, z, kind == "rock" and 0.5 or 1, f, key * 3 + r)
							end
						end
					end
				end
			end
		end
	end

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
	return root, stats
end

return Builder
