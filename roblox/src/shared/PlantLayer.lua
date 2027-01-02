--!native
--!optimize 2
-- PlantLayer: lays small plants near the player by rule: flowers, mushrooms, lanterns, hanging vines. Nothing of it is stored in the file.
-- ModuleScript for ReplicatedStorage, client only. Owner: grass thread. How to write shapes and recipes: PLANT-LAYER.md (project files,
-- grass-carpet/plant-layer/). Needs GrassWoodFloor (what stands where, paths, ground), started by GrassSystem.
--
--   Layer.start(), Layer.stop()             GrassClient starts it after the grass; without shapes or recipes it does nothing
--   Layer.tile(recipe, cx, cz, ask, hosts) -> list    what grows on a 16-stud tile, always the same: { shape, cf, scale, seen, rank, hook, sway }
--   Layer.forget(x0, z0, x1, z1)            something arrived over this box: work it out again, what stays the same stays standing
--   Layer.setQuality(name)                  High, Medium, Low, Lowest
--   Layer.stats() -> { shown, parts, made, tiles, waiting, factor }
--   Shapes: ReplicatedStorage.PlantShapes, parts <Shape>_<Surface>, _Mid, _Far, attribute Middle. Recipes: ReplicatedStorage.PlantRecipes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")

local Layer = {}
local TILE = 16
local noise, clamp, floor = math.noise, math.clamp, math.floor

local CFG = {
	Rise = 0.3, -- seconds a plant needs to come up or to sink
	Work = 0.0012, -- seconds a frame for working tiles out
	ArriveWork = 0.004, -- the same, in the first second and a half at a new place
	New = 12, -- new parts a frame; those already there are used again first
	Arrive = 60, -- new parts a frame then
	Changes = 90, -- plants a frame that may come, go or change their version
	Sweep = 0.35, -- seconds in which every tile round the player is looked at once
	Near = 72, NearSweep = 0.1, -- and those this near, first: a fast horse crosses ten studs while it looks up
	Slack = 0.05, -- a change of version goes back only this much nearer, so nothing flickers on the line
	Change = { 40, 85 }, Seen = 130, -- when a recipe names nothing
	SwayWithin = 70, SwayMost = 60,
	-- most = plants standing at once; far = how much of their distance they are seen
	Quality = { High = { most = 1500, far = 1 }, Medium = { most = 900, far = 0.8 }, Low = { most = 600, far = 0.65 }, Lowest = { most = 400, far = 0.5 } },
	Spare = 400, -- parts kept for later, all shapes together
}
Layer.CFG = CFG
local AWAY = CFrame.new(0, -4000, 0)

local function fbm(x, z, s) return noise(x, z, s) + 0.5 * noise(x * 2.1, z * 2.1, s + 3.3) end
local function key(cx, cz) return cx * 131072 + cz end

---------------------------------------------------------------------------
-- The rule: what grows on a tile
---------------------------------------------------------------------------
local function A_hash(i) return math.sin(i * 12.9898) * 43758.5453 % 1 end
local CLEAR = { "Trunk", "Stone", "Wall", "Stump", "Built" }

local function pick(L, a) return L.Kinds[1 + floor(a * 0.99999 * #L.Kinds)] end

local function rim(L, deep) return if L.Rim then clamp((deep - L.Rim[1]) / (L.Rim[2] - L.Rim[1]), 0, 1) else deep end
-- the turn that lays a long shape beside the path: its narrow side looks away from it
local function along(ask, x, z)
	local a, b = 0, 0
	for i = 0, 15 do
		local c, s = math.cos(i * 0.3927), math.sin(i * 0.3927)
		local w = ask.path(x + c * 2.5, z + s * 2.5)
		a += c * w
		b += s * w
	end
	return math.atan2(-b, a)
end
local function lying(L, ask, x, y, z) -- a ring in one piece lies with the slope
	if not L.Slope then return CFrame.new(x, y, z) end
	local e = L.Wide or 4
	local up = Vector3.new(((ask.ground(x - e, z) or y) - (ask.ground(x + e, z) or y)) / (2 * e), 1, ((ask.ground(x, z - e) or y) - (ask.ground(x, z + e) or y)) / (2 * e)).Unit
	local right = (Vector3.new(1, 0, 0) - up * up.X).Unit
	return CFrame.fromMatrix(Vector3.new(x, y, z), right, up)
end
local function scatter(list, taken, index, L, cx, cz, ask, boost)
	local rng = Random.new(cx * 73856093 + cz * 19349663 + index * 83492791 + 29)
	local n = math.max(1, math.round(TILE / L.Cell))
	local cell = TILE / n
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			local x, z = (cx * n + i + rng:NextNumber()) * cell, (cz * n + j + rng:NextNumber()) * cell
			local a, b, c, d = rng:NextNumber(), rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
			if ask.rest then ask.rest() end
			local deep = rim(L, ask.deep(x, z)) -- 0 outside .. 1 inside
			if deep <= 0 then continue end
			local v = (L.Base or 0.2) + (L.Patch or 0) * fbm(x / (L.Scale or 20), z / (L.Scale or 20), L.Seed or index)
			if L.By then
				for group, rule in L.By do
					local far = ask.near(x, z, group, rule[1])
					if far then v += rule[2] * (1 - far / rule[1]) end
				end
			end
			local path = 99
			if L.Path or L.Verge then
				path = ask.path(x, z) + 0.8 * noise(x / 4.3, z / 4.3, 15.2)
				if path < (L.Path or 0) then continue end
				if L.Verge then v += L.Verge[2] * math.max(0, 1 - path / L.Verge[1]) end
			end
			v = v * (if boost then boost(x, z) else 1) * deep
			if a > v then continue end
			local keep, free = L.Clear or 0, true
			if keep >= 0 then
				for _, group in CLEAR do
					if ask.near(x, z, group, keep + 0.01) then free = false break end
				end
			end
			if not free then continue end
			local own = L.Room or 0
			for _, t in taken do
				local r = own + t[3]
				if (t[1] - x) ^ 2 + (t[2] - z) ^ 2 < r * r then free = false break end
			end
			if not free then continue end
			local y = ask.ground(x, z)
			if not y then continue end
			y -= L.Sink or 0
			local size = L.Size or { 0.85, 1.15 }
			local scale = (size[1] + (size[2] - size[1]) * b) * (0.7 + 0.3 * deep)
			scale = math.round(scale * 16) / 16 -- few sizes, so parts can be used again
			local cf = CFrame.new(x, y, z)
			if L.Slope then
				local e = L.Wide or 1.6
				local y1, y2, y3, y4 = ask.ground(x + e, z), ask.ground(x - e, z), ask.ground(x, z + e), ask.ground(x, z - e)
				if not (y1 and y2 and y3 and y4) then continue end -- half of it would hang over a path or a pond
				local up = Vector3.new((y2 - y1) / (2 * e), 1, (y4 - y3) / (2 * e)).Unit
				if up.Y < 0.8 then continue end
				local middle = (y1 + y2 + y3 + y4) / 4
				if math.abs(middle - y) > 0.5 then continue end -- over an edge
				local right = Vector3.new(1, 0, 0) - up * up.X
				right = right.Unit
				cf = CFrame.fromMatrix(Vector3.new(x, math.min(y, middle), z), right, up)
			end
			if own > 0 then table.insert(taken, { x, z, own }) end
			table.insert(list, { shape = pick(L, d), cf = cf * CFrame.Angles(0, if L.Along then along(ask, x, z) else d * 97 % 1 * 6.283, 0), scale = scale, seen = L.Seen, rank = c })
		end
	end
end

local function ring(list, taken, index, L, cx, cz, ask)
	for i = -1, 1 do
		for j = -1, 1 do
			for _, s in ask.things(cx + i, cz + j, L.Around) do
				local rng = Random.new(floor(s.x) * 73856093 + floor(s.z) * 19349663 + index)
				if rng:NextNumber() > (L.Share or 1) * (if L.Rim then rim(L, ask.deep(s.x, s.z)) else 1) then continue end
				local at = L.At or { 0, 0 }
				table.insert(taken, { s.x + at[1], s.z + at[2], L.Keep or L.Radius + 0.9 })
				for k = 1, L.Count do
					local a, b, c, d = rng:NextNumber(), rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
					local turn = (k + 0.55 * (a - 0.5)) / L.Count * 6.283
					local r = L.Radius * (0.93 + 0.14 * c)
					local x, z = s.x + at[1] + math.cos(turn) * r, s.z + at[2] + math.sin(turn) * r
					if x // TILE ~= cx or z // TILE ~= cz or ask.deep(x, z) <= 0 or ask.path(x, z) < 0.5 then continue end
					local y = ask.ground(x, z)
					if not y then continue end
					local size = L.Size or { 0.85, 1.15 }
					table.insert(list, { shape = pick(L, d), cf = lying(L, ask, x, y - (L.Sink or 0), z) * CFrame.Angles(0, c * 6.283, 0),
						scale = math.round((size[1] + (size[2] - size[1]) * b) * 16) / 16, seen = L.Seen, rank = c })
				end
			end
		end
	end
end

-- A hanging shape must end in the air: 6.5 studs over a way, 1 stud elsewhere. Too long here: a shorter kind of the layer, else a
-- little smaller, else none. long = the recipe's Long: how far each shape hangs down. (Master 1, for the Vine Wood)
local function fit(L, long, shape, scale, at, ask)
	local y = ask.ground(at.X, at.Z)
	for r = 4, 12, 4 do -- there is no ground to plant on over a path: the nearest beside it
		if y then break end
		y = ask.ground(at.X + r, at.Z) or ask.ground(at.X - r, at.Z) or ask.ground(at.X, at.Z + r) or ask.ground(at.X, at.Z - r)
	end
	if not y then return nil end
	local space = at.Y - y - (if ask.path(at.X, at.Z) < 7 then 6.5 else 1)
	if long[shape] * scale <= space then return shape, scale end
	local best, most = nil, 0
	for _, kind in L.Kinds do
		local l = (long[kind] or 1e9) * scale
		if l <= space and l > most then best, most = kind, l end
	end
	if best then return best, scale end
	if long[shape] * 0.6 <= space then return shape, space / long[shape] end
	return nil
end

-- what hangs on trees or sits on bushes, bastions and walls: hosts = { { name, cf, size } } whose middle lies on this tile
local function hang(list, index, L, recipe, ask, hosts)
	for _, h in hosts do
		local points = recipe.Hosts and recipe.Hosts[h.name]
		if not points then continue end
		-- points from the foot: shares of 100 studs at scale 1, standing on the tree's pivot. The box of a Trunk differs per version of
		-- a tree, its pivot is always the foot.
		if (recipe.Foot or points.Foot) and h.foot then h = { name = h.name, cf = h.foot, size = Vector3.one * 100 * h.k, foot = h.foot, k = h.k } end
		local p = h.cf.Position
		local deep = rim(L, ask.deep(p.X, p.Z))
		if deep <= 0 then continue end
		local rng = Random.new(floor(p.X * 4) * 73856093 + floor(p.Z * 4) * 19349663 + index * 83492791)
		local n = 0
		local first = rng:NextInteger(0, #points - 1) -- not always the same bough
		for k = 1, #points do
			local q = points[1 + (first + k) % #points]
			local a, b, c, d = rng:NextNumber(), rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
			if q[1] ~= L.Hook or a > (L.Share or 1) * deep or n >= (L.Most or 99) then continue end
			n += 1
			local at = h.cf * Vector3.new(q[2] * h.size.X, q[3] * h.size.Y, q[4] * h.size.Z)
			local size, name = L.Size or { 0.85, 1.15 }, pick(L, c)
			if L.HostSize then size = { size[1] * h.size.Y / L.HostSize, size[2] * h.size.Y / L.HostSize } end
			local lean, grow = CFrame.identity, L.Grow
			local tree = q[1] == "bark" and ask.tree and ask.tree(h.name)
			if tree and h.foot then -- wound round this tree's own foot, as wide as this trunk is
				at = h.foot * Vector3.new(tree[3] * h.k, 0, tree[4] * h.k)
				lean = CFrame.Angles(tree[6], 0, -tree[5])
				local own = recipe.Shapes and recipe.Shapes[name]
				if own and own.Wraps then
					local fits = tree[2] * h.k / own.Wraps
					size, grow = { fits, fits * 1.08 }, false
				end
			end
			local scale = size[1] + (size[2] - size[1]) * b
			local fine = if L.HostSize or L.Grow then 64 else 16
			if grow then scale *= h.k or h.size.Y / 100 end -- as large as its tree
			if recipe.Long and recipe.Long[name] then
				name, scale = fit(L, recipe.Long, name, scale, at, ask)
				if not name then n -= 1 continue end
				scale = floor(scale * fine) / fine
			else
				scale = math.round(scale * fine) / fine
			end
			-- with a turn it sits on the host as it was drawn, without one it hangs straight down and looks anywhere
			local turned = if q[5] then (h.cf - p) * lean * CFrame.Angles(0, math.rad(q[5]), 0) else CFrame.Angles(0, d * 6.283, 0)
			table.insert(list, { shape = name, cf = CFrame.new(at) * turned, scale = scale,
				seen = L.Seen, rank = b, hook = true, sway = L.Sway })
		end
	end
end

function Layer.tile(recipe, cx, cz, ask, hosts)
	local list, taken = {}, {}
	local boost = nil
	if recipe.Boost then
		boost = function(x, z)
			local k = 1
			for _, q in recipe.Boost do
				local d = math.sqrt((x - q[1]) ^ 2 + (z - q[2]) ^ 2) / q[3]
				if d < 1 then k = math.max(k, 1 + (math.min(q[4], 2) - 1) * (1 - d * d)) end
			end
			return k
		end
	end
	for index, L in recipe.Layers do -- rings first: nothing else grows in them
		if L.Ring then ring(list, taken, index, L, cx, cz, ask) end
		for i = #list, 1, -1 do if list[i].L then break end list[i].L = L end
	end
	for index, L in recipe.Layers do
		if L.Places then -- exactly there: { x, z, height in the world or nil for on the ground, turn in degrees, scale }
			for i, q in L.Places do
				if q[1] // TILE == cx and q[2] // TILE == cz then
					local y = q[3] or ask.ground(q[1], q[2])
					local a = A_hash(i * 7 + index)
					if y then
						table.insert(list, { shape = pick(L, a), cf = CFrame.new(q[1], y, q[2]) * CFrame.Angles(0, if q[4] then math.rad(q[4]) else a * 6.283, 0),
							scale = q[5] or 1, seen = L.Seen, rank = a, hook = q[3] ~= nil, sway = L.Sway })
					end
				end
			end
		elseif L.Hook then
			hang(list, index, L, recipe, ask, hosts)
		elseif not L.Ring then
			scatter(list, taken, index, L, cx, cz, ask, boost)
		end
		for i = #list, 1, -1 do if list[i].L then break end list[i].L = L end
	end
	return list
end
-- a layer's Tint = { one, other }, colours 0 to 255: pale shapes take an area's own colour, each plant a step between the two
local function tint(L, x, z)
	local a, b = L.Tint[1], L.Tint[2] or L.Tint[1]
	local t = math.round(clamp(0.5 + 0.9 * noise(x / 9, z / 9, 44.3) + 0.5 * noise(x / 1.7, z / 1.7, 45.9), 0, 1) * 6) / 6
	return Color3.new((a[1] + (b[1] - a[1]) * t) / 255, (a[2] + (b[2] - a[2]) * t) / 255, (a[3] + (b[3] - a[3]) * t) / 255)
end

---------------------------------------------------------------------------
-- Where a recipe holds
---------------------------------------------------------------------------
local recipes = {}
local floorOf = nil -- GrassWoodFloor

-- a wood GrassWoodPlaces doesn't know brings its own outline: Cells = "x:z+n,z;x:..." in squares of 64 studs, as there
local function ownCell(recipe)
	if not recipe.at then
		local cells = {}
		for _, row in string.split(recipe.Cells, ";") do
			local x, runs = string.match(row, "^(%-?%d+):(.+)$")
			for _, run in string.split(runs, ",") do
				local z, n = string.match(run, "^(%-?%d+)%+?(%d*)$")
				for i = 0, tonumber(n) or 0 do cells[key(tonumber(x), tonumber(z) + i)] = recipe.Wood end
			end
		end
		recipe.at = function(x, z) return cells[key(x // Layer.cell, z // Layer.cell)] end
	end
	return recipe.at
end

-- 0 outside .. 1 deep inside: falls off over Edge studs within the outline and ends Outside studs beyond it
local function depth(recipe, x, z)
	local edge, out = recipe.Edge or 90, recipe.Outside or 40
	local d = -1e9 -- studs inside the outline, negative outside
	if recipe.Area then
		for _, q in recipe.Area do d = math.max(d, q[3] - math.sqrt((x - q[1]) ^ 2 + (z - q[2]) ^ 2)) end
	else
		local C, at = Layer.cell, if recipe.Cells then ownCell(recipe) else floorOf.woodAt
		local n = math.ceil(math.max(edge, out) / C)
		local here = at(x, z) == recipe.Wood
		local best = math.huge
		local i0, j0 = x // C, z // C
		for i = i0 - n, i0 + n do
			for j = j0 - n, j0 + n do
				if (at((i + 0.5) * C, (j + 0.5) * C) == recipe.Wood) ~= here then
					local dx, dz = math.max(i * C - x, 0, x - (i + 1) * C), math.max(j * C - z, 0, z - (j + 1) * C)
					best = math.min(best, dx * dx + dz * dz)
				end
			end
		end
		d = if here then math.sqrt(best) else -math.sqrt(best)
	end
	d += 14 * noise(x / 37, z / 37, 71.9) -- never a straight line
	local t = clamp((d + out) / (edge + out), 0, 1)
	return t * t * (3 - 2 * t)
end
Layer.depth = depth

local function recipeAt(cx, cz)
	local x, z = (cx + 0.5) * TILE, (cz + 0.5) * TILE
	for _, r in recipes do
		if depth(r, x, z) > 0 then return r end
	end
	return nil
end

---------------------------------------------------------------------------
-- Shapes and their parts
---------------------------------------------------------------------------
local shapes = {} -- [name] = { near = { spec }, mid, far, change, seen, tall }; spec = { part, middle, size, spares }
local parts, made, spare = 0, 0, 0
local folder = nil

local function readShapes(source)
	for _, p in source:GetDescendants() do
		if not p:IsA("BasePart") then continue end
		local name, level = p.Name, "near"
		local base, last = string.match(name, "^(.+)_(%a+)$")
		if last == "Mid" or last == "Far" then name, level = base, string.lower(last) end
		local shape = string.match(name, "^(.-)_") or name
		local s = shapes[shape]
		if not s then s = { near = {}, mid = {}, far = {}, tall = 1 } shapes[shape] = s end
		local middle = p:GetAttribute("Middle")
		if typeof(middle) ~= "Vector3" then
			warn("[PlantLayer] " .. p.Name .. " has no Middle, its shape is left out")
			s.broken = true
			continue
		end
		local t = p:Clone()
		t.Anchored, t.Massless, t.Locked = true, true, true
		t.CanCollide, t.CanQuery, t.CanTouch, t.CastShadow = false, false, false, false
		-- an import turns meshes half round in their own axes: the shapes script says so with Turned, here it is undone
		local offset = if p:GetAttribute("Turned") then CFrame.Angles(0, math.pi, 0) else CFrame.identity
		table.insert(s[level], { part = t, middle = middle, turn = offset, size = p.Size, spares = {} })
		s.tall = math.max(s.tall, middle.Y + p.Size.Y / 2)
	end
	for name, s in shapes do
		if s.broken or #s.near == 0 then shapes[name] = nil continue end
		if #s.mid == 0 then s.mid = s.near end
		if #s.far == 0 then s.far = s.mid end
	end
end

local moved, movedTo, nMoved = {}, {}, 0
local slot = {} -- a part put away and taken again in one frame is moved once
local function move(p, cf)
	local i = slot[p]
	if not i then
		nMoved += 1
		i = nMoved
		slot[p], moved[i] = i, p
	end
	movedTo[i] = cf
end
local function flush()
	if nMoved == 0 then return end
	for i = #moved, nMoved + 1, -1 do moved[i], movedTo[i] = nil, nil end
	workspace:BulkMoveTo(moved, movedTo, Enum.BulkMoveMode.FireCFrameChanged)
	nMoved = 0
	table.clear(slot)
end

local budget = 0
-- whether all parts of a version can be had now: from the spares, or new ones within this frame's room
local function room(specs)
	local need = 0
	for _, spec in specs do
		if #spec.spares == 0 then need += 1 end
	end
	return need <= budget or budget == CFG.New -- a shape of very many parts gets a frame of its own
end
local function take(spec, scale)
	local p = table.remove(spec.spares)
	if p then spare -= 1 else
		p = spec.part:Clone()
		p.Parent = folder
		made += 1
		budget -= 1
	end
	parts += 1
	local size = spec.size * scale
	if p.Size ~= size then p.Size = size end
	return p
end
local function give(spec, p)
	parts -= 1
	if spare >= CFG.Spare then p:Destroy() made -= 1 return end
	spare += 1
	table.insert(spec.spares, p)
	if spec.part.Transparency ~= p.Transparency then p.Transparency = spec.part.Transparency end
	move(p, AWAY)
end

---------------------------------------------------------------------------
-- Plants coming, going and changing
---------------------------------------------------------------------------
local tiles = {} -- [key] = { cx, cz, x, z, list, state }
local shown, factor, quality = 0, 1, CFG.Quality.High
local running = {} -- plants on their way up or down
local clock = 0

local function pose(q, down)
	local cf = q.swung or q.cf
	if down ~= 0 and not q.hook then cf -= cf.UpVector * down end
	return cf
end
local function place(q)
	local cf = pose(q, q.down or 0)
	for i, spec in q.specs do move(q.parts[i], cf * spec.turn * CFrame.new(spec.middle * q.scale)) end
end
local function wear(q, level)
	local s = shapes[q.shape]
	local specs = s[level]
	if q.specs == specs then q.level = level return true end
	if not room(specs) then return false end
	local old, was = q.parts, q.specs
	q.parts = {}
	for i, spec in specs do
		local p = take(spec, q.scale)
		local color = q.tint or spec.part.Color
		if p.Color ~= color then p.Color = color end
		q.parts[i] = p
	end
	q.specs, q.level = specs, level
	if old then
		for i, spec in was do give(spec, old[i]) end
	end
	return true
end
local function fade(q, t) -- what hangs can't come out of the ground: it fades
	for i, spec in q.specs do
		local own = spec.part.Transparency
		q.parts[i].Transparency = own + (1 - own) * t
	end
end
local function drop(q)
	for i, spec in q.specs do give(spec, q.parts[i]) end
	q.parts, q.specs, q.level, q.goes, q.t, q.down, q.swung = nil, nil, nil, nil, nil, nil, nil
	shown -= 1
end
local function appear(q, level, at)
	if not wear(q, level) then return false end
	shown += 1
	q.t, q.goes = at, 1
	q.down = shapes[q.shape].tall * q.scale
	if q.hook then fade(q, 1) end
	place(q)
	running[q] = true
	return true
end
local function leave(q)
	if q.goes == -1 then return end
	q.t = if q.goes == 1 then clock - (CFG.Rise - (clock - q.t)) else clock -- turned round half way
	q.goes = -1
	running[q] = true
end
local function run()
	for q in running do
		local t = clamp((clock - q.t) / CFG.Rise, 0, 1)
		t = t * t * (3 - 2 * t)
		local up = if q.goes == 1 then t else 1 - t
		if q.hook then
			local step = math.round((1 - up) * 6) / 6
			if q.step ~= step then q.step = step fade(q, step) end
		else
			q.down = (1 - up) * shapes[q.shape].tall * q.scale
			place(q)
		end
		if t >= 1 then
			running[q] = nil
			if q.goes == -1 then drop(q) else q.goes, q.down = nil, 0 if q.hook then fade(q, 0) end place(q) end
			q.step = nil
		end
	end
end

local function levelFor(q, d)
	local s = shapes[q.shape]
	local a, b = s.change[1], s.change[2]
	if q.level == "mid" then a *= 1 - CFG.Slack elseif q.level == "near" then a *= 1 + CFG.Slack end
	if q.level == "far" then b *= 1 - CFG.Slack elseif q.level then b *= 1 + CFG.Slack end
	return if d < a then "near" elseif d < b then "mid" else "far"
end

-- one look at a tile. What has no room this frame is left as it is and tried again at the next look; going never waits
local changes = 0
local arrived = 1.5 -- until then everything stands at once: just started, or just arrived somewhere else
local function look(tile, ex, ey, ez)
	local share = quality.far * factor
	for _, q in tile.list or {} do
		local dx, dy, dz = q.x - ex, q.y - ey, q.z - ez
		local d = math.sqrt(dx * dx + dz * dz + 0.25 * dy * dy)
		local seen = q.far * share
		if d < 30 then seen = math.max(seen, 30) end
		if not q.level then
			if d < seen and changes > 0 and appear(q, levelFor(q, d), if clock < arrived then clock - CFG.Rise else clock) then changes -= 1 end
		elseif d > seen * (if q.goes ~= -1 then 1 + CFG.Slack else 1) then
			leave(q)
		else
			if q.goes == -1 then -- back in sight before it was gone
				q.t = clock - (CFG.Rise - (clock - q.t))
				q.goes = 1
			end
			local level = levelFor(q, d)
			if level ~= q.level and changes > 0 and wear(q, level) then
				changes -= 1
				if q.goes and q.hook then fade(q, q.step or 0) end
				place(q)
			end
		end
	end
end

---------------------------------------------------------------------------
-- The world round the player
---------------------------------------------------------------------------
local tagged = {} -- [key] = { [part] = true }: hosts the game can't find with a query
local hostKeys = nil
local function hostAt(p) return key(p.Position.X // TILE, p.Position.Z // TILE) end
local function hostsOn(cx, cz, y)
	local found = {}
	for p in tagged[key(cx, cz)] or {} do table.insert(found, { name = p.Name, cf = p.CFrame, size = p.Size }) end
	if hostKeys then
		local around = workspace:GetPartBoundsInBox(CFrame.new((cx + 0.5) * TILE, y, (cz + 0.5) * TILE), Vector3.new(TILE, 240, TILE))
		for _, p in around do
			if p.Name ~= "Trunk" or not p.Parent then continue end
			local at = p.Position
			if at.X // TILE ~= cx or at.Z // TILE ~= cz then continue end
			local m, foot, k = p.Parent, nil, nil
			if m:IsA("Model") and floorOf.tree(m.Name) then foot, k = m:GetPivot(), m:GetScale() end
			table.insert(found, { name = m.Name, cf = p.CFrame, size = p.Size, foot = foot, k = k })
		end
	end
	return found
end

local function same(q) -- a plant's name: where it stands and what it is
	local p = q.cf.Position
	return q.shape .. floor(p.X * 20) .. "/" .. floor(p.Y * 20) .. "/" .. floor(p.Z * 20) .. "/" .. q.scale
end

-- what a recipe itself says lies there: Things = { Fallen = { { x, z, half width, half depth, turn in degrees }, ... } }
local LOOK = 32 -- studs round a tile that are still asked for
local function ownThings(r, cx, cz)
	if not r.lying then
		r.lying = {}
		for group, rows in r.Things do
			for _, q in rows do
				local t = math.rad(q[5] or 0)
				local a, b = q[3] or 0.5, q[4] or q[3] or 0.5
				local thing = { g = group, x = q[1], z = q[2], a = a, b = b, c = math.cos(t), s = -math.sin(t) }
				local wide = math.max(a, b) + LOOK
				for i = (q[1] - wide) // TILE, (q[1] + wide) // TILE do
					for j = (q[2] - wide) // TILE, (q[2] + wide) // TILE do
						local k = key(i, j)
						r.lying[k] = r.lying[k] or {}
						table.insert(r.lying[k], thing)
					end
				end
			end
		end
	end
	return r.lying[key(cx, cz)]
end
local function addThings(ask, list)
	local near, things = ask.near, ask.things
	ask.near = function(x, z, g, within)
		local best = near(x, z, g, within)
		for _, q in list do
			if q.g == g then
				local dx, dz = x - q.x, z - q.z
				local u, v = math.max(math.abs(dx * q.c + dz * q.s) - q.a, 0), math.max(math.abs(dz * q.c - dx * q.s) - q.b, 0)
				local d = math.sqrt(u * u + v * v)
				if d < within and (not best or d < best) then best = d end
			end
		end
		return best
	end
	ask.things = function(tx, tz, g)
		local found = things(tx, tz, g)
		for _, q in list do
			if q.g == g and q.x // TILE == tx and q.z // TILE == tz then table.insert(found, q) end
		end
		return found
	end
end

local worker, deadline = nil, 0
local function rest()
	if os.clock() > deadline then coroutine.yield() end
end
local queue = {}
local function work(tile)
	local r = tile.recipe
	local ask = floorOf.world(tile.cx, tile.cz, tile.top, rest)
	if not ask then tile.again = clock + 1.5 return end -- its ground is not there yet
	local lying = r.Things and ownThings(r, tile.cx, tile.cz)
	if lying then addThings(ask, lying) end
	local holes, ground = false, ask.ground
	ask.ground = function(x, z)
		local y = ground(x, z)
		if not y then holes = true end
		return y
	end
	ask.tree = floorOf.tree
	ask.deep = function(x, z) return depth(r, x, z) end
	local list = Layer.tile(r, tile.cx, tile.cz, ask, hostsOn(tile.cx, tile.cz, tile.top))
	local keep, next_ = {}, {}
	for _, q in tile.list or {} do keep[same(q)] = q end
	for _, q in list do
		local s = shapes[q.shape]
		if not s then continue end
		local p = q.cf.Position
		q.x, q.y, q.z = p.X, p.Y, p.Z
		if q.L.Tint then q.tint = tint(q.L, p.X, p.Z) end
		-- each plant has its own distance, so a wood thins out and never ends on a line
		q.far = (q.seen or s.seen) * (0.62 + 0.38 * (q.rank * 7.31 % 1))
		local k = same(q)
		table.insert(next_, keep[k] or q)
		keep[k] = nil
	end
	for _, q in keep do
		if q.level then q.lost = true leave(q) end
	end
	tile.list, tile.stale, tile.again = next_, false, nil
	-- a place without ground may only be ground that is still to come: looked at a few times more
	tile.tries = (tile.tries or 0) + 1
	if holes and tile.tries <= 3 then tile.stale, tile.again = true, clock + 3 * tile.tries end
end

local reach = 0
local ex, ey, ez = 0, 0, 0
local lastPlan, lastX, lastZ = -1, 1e9, 1e9
local order, at, nearAt, nNear = {}, 1, 1, 0
local function plan()
	local cx0, cz0, n = ex // TILE, ez // TILE, math.ceil(reach * quality.far / TILE)
	for i = -n, n do
		for j = -n, n do
			if i * i + j * j > (n + 0.7) ^ 2 then continue end
			local cx, cz = cx0 + i, cz0 + j
			local k = key(cx, cz)
			if tiles[k] == nil then
				local r = recipeAt(cx, cz)
				tiles[k] = if r then { cx = cx, cz = cz, x = (cx + 0.5) * TILE, z = (cz + 0.5) * TILE, recipe = r, stale = true } else false
			end
		end
	end
	table.clear(order)
	local far = (reach * quality.far + 3 * TILE) ^ 2
	for k, t in tiles do
		if not t then
			local cx = (k + 65536) // 131072
			if math.abs(cx - cx0) > n + 12 or math.abs(k - cx * 131072 - cz0) > n + 12 then tiles[k] = nil end
			continue
		end
		t.d = (t.x - ex) ^ 2 + (t.z - ez) ^ 2
		if t.d > far then
			local busy = false
			for _, q in t.list or {} do
				if q.level then busy = true if q.goes ~= -1 then leave(q) end end
			end
			if not busy then tiles[k] = nil end
		else
			table.insert(order, t)
		end
	end
	table.sort(order, function(a, b) return a.d < b.d end)
	nNear = 0
	while order[nNear + 1] and order[nNear + 1].d < CFG.Near ^ 2 do nNear += 1 end
end

-- the nearest tile that still has to be worked out
local function nextTile()
	for _, t in order do
		if t.stale and not (t.again and t.again > clock) then return t end
	end
	return nil
end

local swayAt = 0
local function sway()
	swayAt += 1
	if swayAt % 2 == 1 then return end -- thirty times a second is smooth for a slow swing
	local n = 0
	for _, t in order do
		if t.d > (CFG.SwayWithin + TILE) ^ 2 or n >= CFG.SwayMost then break end
		for _, q in t.list or {} do
			if q.sway and q.level and q.level ~= "far" and n < CFG.SwayMost then
				n += 1
				local p = q.cf.Position
				-- still at the border of what swings, so nothing stops or starts with a jerk
				local a = math.rad(q.sway) * clamp((CFG.SwayWithin - math.sqrt((p.X - ex) ^ 2 + (p.Z - ez) ^ 2)) / 20, 0, 1)
				local s, c = math.sin(clock * 0.9 + p.X * 0.21 + p.Z * 0.13), math.sin(clock * 0.63 + p.Z * 0.27)
				local cf = CFrame.new(p) * CFrame.Angles(a * s, 0, a * 0.6 * c) * (q.cf - p)
				q.swung = cf
				place(q)
			end
		end
	end
end

local function step(dt)
	clock += dt
	local cam = workspace.CurrentCamera
	if not cam then return end
	local p = cam.CFrame.Position
	local speed = math.sqrt((p.X - ex) ^ 2 + (p.Z - ez) ^ 2)
	local jumped = speed > 120
	ex, ey, ez = p.X, p.Y, p.Z
	if jumped or clock - lastPlan > 0.5 or (ex - lastX) ^ 2 + (ez - lastZ) ^ 2 > 64 then
		lastPlan, lastX, lastZ = clock, ex, ez
		if jumped then arrived, at = clock + 1.5, 1 end
		plan()
	end
	-- work tiles out
	deadline = os.clock() + (if clock < arrived then CFG.ArriveWork else CFG.Work)
	repeat
		if not worker then
			local t = nextTile()
			if not t then break end
			t.top = ey + 60
			worker = coroutine.create(work)
			local ok, why = coroutine.resume(worker, t)
			if not ok then warn("[PlantLayer]", why) t.stale = false end
		else
			local ok, why = coroutine.resume(worker)
			if not ok then warn("[PlantLayer]", why) end
		end
		if worker and coroutine.status(worker) == "dead" then worker = nil end
	until os.clock() > deadline
	-- look at a share of the tiles; what had no room is looked at again first
	budget, changes = CFG.New, CFG.Changes
	if clock < arrived then budget, changes = CFG.Arrive, 4 * CFG.Changes end
	for _ = 1, math.min(math.ceil(nNear * dt / CFG.NearSweep), nNear) do
		if nearAt > nNear then nearAt = 1 end
		look(order[nearAt], ex, ey, ez)
		nearAt += 1
	end
	for _ = 1, math.min(math.ceil((#order - nNear) * dt / CFG.Sweep), #order - nNear) do
		if at > #order or at <= nNear then at = nNear + 1 end
		look(order[at], ex, ey, ez)
		at += 1
	end
	-- a limit for the whole screen, reached slowly: from far to near, never at the feet
	if shown > quality.most then factor = math.max(0.35, factor - 0.12 * dt) elseif shown < 0.88 * quality.most and factor < 1 then factor = math.min(1, factor + 0.06 * dt) end
	run()
	sway()
	flush()
end

function Layer.forget(x0, z0, x1, z1)
	for _, t in tiles do
		if t and t.x > x0 - 24 and t.x < x1 + 24 and t.z > z0 - 24 and t.z < z1 + 24 then t.stale, t.again = true, nil end
	end
end
function Layer.setQuality(name)
	quality = CFG.Quality[name] or CFG.Quality.High
	lastPlan = -1
end
function Layer.stats()
	local n, waiting = 0, 0
	for _, t in tiles do
		if t then n += 1 if t.stale then waiting += 1 end end
	end
	return { shown = shown, parts = parts, made = made, tiles = n, waiting = waiting, factor = factor }
end
function Layer.each(fn) -- for tests: every plant that stands
	for _, t in tiles do
		for _, q in t and t.list or {} do
			if q.level then fn(q) end
		end
	end
	for q in running do
		if q.lost then fn(q) end
	end
end

local links = {}
function Layer.start()
	if folder then return true end
	local source, rules, f = ReplicatedStorage:FindFirstChild("PlantShapes"), ReplicatedStorage:FindFirstChild("PlantRecipes"), ReplicatedStorage:FindFirstChild("GrassWoodFloor")
	if not (source and rules and f) then return false end
	floorOf = require(f)
	if not floorOf.world then warn("[PlantLayer] GrassWoodFloor is too old") return false end
	local places = ReplicatedStorage:FindFirstChild("GrassWoodPlaces")
	Layer.cell = if places then require(places).Cell else 64
	readShapes(source)
	for _, m in rules:GetChildren() do
		if not m:IsA("ModuleScript") then continue end
		local ok, r = pcall(require, m)
		if not ok or type(r) ~= "table" or not r.Layers then warn("[PlantLayer] recipe " .. m.Name .. ":", r) continue end
		r.Name = m.Name
		for name, own in r.Shapes or {} do
			if shapes[name] then shapes[name].change, shapes[name].seen = own.Change, own.Seen end
		end
		if r.Replaces and r.Wood then
			floorOf.WOODS[r.Wood] = {}
			floorOf.forget(-1e6, -1e6, 1e6, 1e6)
		end
		if r.Hosts and next(r.Hosts) then hostKeys = true end
		for _, L in r.Layers do
			for _, n in L.Kinds do
				if not shapes[n] then warn("[PlantLayer] " .. m.Name .. " asks for " .. n .. ", which is not in PlantShapes") end
			end
			reach = math.max(reach, L.Seen or 0)
		end
		table.insert(recipes, r)
	end
	for _, s in shapes do
		s.change, s.seen = s.change or CFG.Change, s.seen or CFG.Seen
		reach = math.max(reach, s.seen)
	end
	if #recipes == 0 then return false end
	folder = Instance.new("Folder")
	folder.Name = "ClientPlants"
	folder.Parent = workspace
	local function arrive(p)
		if not p:IsA("BasePart") then return end
		local k = hostAt(p)
		tagged[k] = tagged[k] or {}
		tagged[k][p] = true
		local t = tiles[k]
		if t then t.stale = true end
	end
	for _, p in CollectionService:GetTagged("PlantHost") do arrive(p) end
	table.insert(links, CollectionService:GetInstanceAddedSignal("PlantHost"):Connect(arrive))
	table.insert(links, CollectionService:GetInstanceRemovedSignal("PlantHost"):Connect(function(p)
		local k = hostAt(p)
		if tagged[k] then tagged[k][p] = nil end
	end))
	floorOf.Changed = Layer.forget
	-- a tree that streams in brings what hangs on it, and nothing may stand in its foot
	table.insert(links, workspace.DescendantAdded:Connect(function(p)
		if p.Name ~= "Trunk" or not p:IsA("BasePart") then return end
		local at_ = p.Position
		for i = -1, 1 do
			for j = -1, 1 do
				local t = tiles[key(at_.X // TILE + i, at_.Z // TILE + j)]
				if t then t.stale, t.again = true, clock + 0.4 end -- its neighbours come along
			end
		end
	end))
	local grass = workspace:FindFirstChild("ClientGrass")
	if grass then
		local function read() Layer.setQuality(grass:GetAttribute("Quality")) end
		read()
		table.insert(links, grass:GetAttributeChangedSignal("Quality"):Connect(read))
	end
	table.insert(links, RunService.Heartbeat:Connect(step))
	return true
end
function Layer.stop()
	for _, c in links do c:Disconnect() end
	table.clear(links)
	if folder then folder:Destroy() end
	folder, worker, shown, parts, made, spare = nil, nil, 0, 0, 0, 0
	tiles, running, order, recipes, shapes, tagged = {}, {}, {}, {}, {}, {}
	if floorOf then floorOf.Changed = nil end
end

return Layer
