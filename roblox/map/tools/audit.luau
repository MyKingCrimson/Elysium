-- Quality audit of the built map, run offline with Lune:
--   lune run roblox/map/tools/audit.luau [report.txt]
-- Builds the place in memory (same as build_place.luau) and checks:
--   * parts Studio would clamp (any side over 2048) or that are unanchored
--   * floating parts: groups of touching parts that never reach the ground
--     (terrain via the builder's own groundY; in the city spaces, the Ground/Backdrop parts)
--   * roads: how far the terrain pokes through, or the road hangs over it, across its width
--   * trees and props that float above or sink under the terrain
-- Prints a summary and writes every finding (with coordinates) to the report file.
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local process = require("@lune/process")
local B = require("../src/MapBuilder")
local D = require("../src/MapData")
local T = require("../src/MapTowns")
local Ci = require("../src/MapCities")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local game = roblox.Instance.new("DataModel")
local t0 = os.clock()
local root, stats, store = B.build(D, { env = { Instance = roblox.Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = roblox.Color3, Enum = roblox.Enum, UDim2 = roblox.UDim2, Font = roblox.Font }, towns = T, cities = Ci, parent = game:GetService("Workspace"), lighting = game:GetService("Lighting"), workspace = game:GetService("Workspace") })
local groundY = stats.groundY
print(string.format("built in %.1fs", os.clock() - t0))

local report = {}
local function say(fmt, ...)
	table.insert(report, string.format(fmt, ...))
end
local counts = {}
local function count(k, n)
	counts[k] = (counts[k] or 0) + (n or 1)
end

local function pathOf(inst, stop)
	local names = {}
	local p = inst
	while p and p ~= stop and p.Parent do
		table.insert(names, 1, p.Name)
		p = p.Parent
	end
	return table.concat(names, "/")
end

-------------------------------------------------------------------- collect parts
local items = {} -- { part, cf, half, scope, path }
local function collect(top, scope)
	for _, p in ipairs(top:GetDescendants()) do
		if p:IsA("BasePart") then
			table.insert(items, { p = p, scope = scope })
		end
	end
end
collect(root, "world")
if store then collect(store, "city") end
print(#items, "parts")

-------------------------------------------------------------------- 1. sizes and anchoring
for _, it in ipairs(items) do
	local s = it.p.Size
	if s.X > 2048 or s.Y > 2048 or s.Z > 2048 then
		count("oversize")
		say("OVERSIZE %s %s size %.0f,%.0f,%.0f", it.scope, pathOf(it.p, root.Parent), s.X, s.Y, s.Z)
	end
	if s.X < 0.05 or s.Y < 0.05 or s.Z < 0.05 then
		count("tiny")
	end
	if not it.p.Anchored then
		count("unanchored")
		say("UNANCHORED %s %s", it.scope, pathOf(it.p, root.Parent))
	end
end

-------------------------------------------------------------------- 2. floating groups
-- skip what is meant to hang in the air or is invisible
local function exempt(it)
	local p = it.p
	if p.Transparency >= 0.95 then return true end
	local path = pathOf(p, root.Parent)
	it.path = path
	if path:find("/Sky/", 1, true) or path:find("^ElysiumMap/Sky") or path:find("/Water", 1, true) or path:find("/Terrain/", 1, true) then
		return true
	end
	if p.Name == "SunlessSea" or p.Name == "Sea" or p.Name == "SeaFloor" or p.Name == "AshCloud" or p.Name == "WorldBorder" then
		return true
	end
	return false
end

local CELL = 16
local grid = {}
local live = {}
local function key(i, j, k)
	return (i * 4096 + j) * 4096 + k
end
for idx, it in ipairs(items) do
	if not exempt(it) then
		local p = it.p
		local cf, s = p.CFrame, p.Size
		it.cf = cf
		it.h = Vector3.new(s.X / 2, s.Y / 2, s.Z / 2)
		local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
		local ex = math.abs(r.X) * it.h.X + math.abs(u.X) * it.h.Y + math.abs(l.X) * it.h.Z
		local ey = math.abs(r.Y) * it.h.X + math.abs(u.Y) * it.h.Y + math.abs(l.Y) * it.h.Z
		local ez = math.abs(r.Z) * it.h.X + math.abs(u.Z) * it.h.Y + math.abs(l.Z) * it.h.Z
		it.min = Vector3.new(cf.X - ex, cf.Y - ey, cf.Z - ez)
		it.max = Vector3.new(cf.X + ex, cf.Y + ey, cf.Z + ez)
		it.ax = { r, u, l }
		table.insert(live, idx)
		local span = (it.max.X - it.min.X) * (it.max.Z - it.min.Z)
		if span < 512 * 512 then
			for i = math.floor(it.min.X / CELL), math.floor(it.max.X / CELL) do
				for j = math.floor(it.min.Y / CELL), math.floor(it.max.Y / CELL) do
					for k = math.floor(it.min.Z / CELL), math.floor(it.max.Z / CELL) do
						local kk = key(i + 2048, j + 2048, k + 2048)
						local list = grid[kk]
						if not list then
							list = {}
							grid[kk] = list
						end
						table.insert(list, idx)
					end
				end
			end
		else
			it.huge = true
		end
	end
end
print(#live, "parts checked for support")

local PAD = 0.35
local function obbOverlap(a, b)
	if a.min.X > b.max.X + PAD or b.min.X > a.max.X + PAD or a.min.Y > b.max.Y + PAD or b.min.Y > a.max.Y + PAD
		or a.min.Z > b.max.Z + PAD or b.min.Z > a.max.Z + PAD then
		return false
	end
	local d = b.cf.Position - a.cf.Position
	local function sep(axis)
		local m = axis.Magnitude
		if m < 1e-6 then return false end
		axis = axis / m
		local ra = math.abs(a.ax[1]:Dot(axis)) * a.h.X + math.abs(a.ax[2]:Dot(axis)) * a.h.Y + math.abs(a.ax[3]:Dot(axis)) * a.h.Z
		local rb = math.abs(b.ax[1]:Dot(axis)) * b.h.X + math.abs(b.ax[2]:Dot(axis)) * b.h.Y + math.abs(b.ax[3]:Dot(axis)) * b.h.Z
		return math.abs(d:Dot(axis)) > ra + rb + PAD
	end
	for i = 1, 3 do
		if sep(a.ax[i]) or sep(b.ax[i]) then return false end
	end
	for i = 1, 3 do
		for j = 1, 3 do
			if sep(a.ax[i]:Cross(b.ax[j])) then return false end
		end
	end
	return true
end

-- grounded: the part's lowest corner is at or under the terrain (overworld only)
local function corners(it)
	local out = {}
	for _, sx in ipairs({ -1, 1 }) do
		for _, sy in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				table.insert(out, it.cf * Vector3.new(sx * it.h.X, sy * it.h.Y, sz * it.h.Z))
			end
		end
	end
	return out
end
local CITY_Z = 20000 -- the city spaces sit in a row at z = 23,500
local function onGround(it)
	if it.huge then return true end
	local path = it.path
	if it.scope == "city" or it.cf.Z > CITY_Z then
		local top = path:match("^[^/]+/([^/]+)") or ""
		local sub = path:match("^[^/]+/[^/]+/([^/]+)") or ""
		return sub == "Ground" or sub == "Backdrop" or it.p.Name:find("^Ground") ~= nil or it.p.Name == "CityBoundary"
	end
	for _, c in ipairs(corners(it)) do
		if c.Y <= groundY(c.X, c.Z) + 0.6 then
			return true
		end
	end
	return false
end

local state = {} -- idx -> true when grounded
local queue = {}
for _, idx in ipairs(live) do
	if onGround(items[idx]) then
		state[idx] = true
		table.insert(queue, idx)
	end
end
local hugeList = {}
for _, idx in ipairs(live) do
	if items[idx].huge then table.insert(hugeList, idx) end
end
local function neighbours(idx, fn)
	local it = items[idx]
	local seen = {}
	for i = math.floor((it.min.X - PAD) / CELL), math.floor((it.max.X + PAD) / CELL) do
		for j = math.floor((it.min.Y - PAD) / CELL), math.floor((it.max.Y + PAD) / CELL) do
			for k = math.floor((it.min.Z - PAD) / CELL), math.floor((it.max.Z + PAD) / CELL) do
				local list = grid[key(i + 2048, j + 2048, k + 2048)]
				if list then
					for _, o in ipairs(list) do
						if o ~= idx and not seen[o] then
							seen[o] = true
							fn(o)
						end
					end
				end
			end
		end
	end
end
local head = 1
while head <= #queue do
	local idx = queue[head]
	head += 1
	if not items[idx].huge then
		neighbours(idx, function(o)
			if not state[o] and obbOverlap(items[idx], items[o]) then
				state[o] = true
				table.insert(queue, o)
			end
		end)
	end
end
-- group the floating parts into islands
local islandOf = {}
local islands = {}
for _, idx in ipairs(live) do
	if not state[idx] and not islandOf[idx] then
		local isl = { idx }
		islandOf[idx] = isl
		local h = 1
		while h <= #isl do
			local cur = isl[h]
			h += 1
			neighbours(cur, function(o)
				if not state[o] and not islandOf[o] and obbOverlap(items[cur], items[o]) then
					islandOf[o] = isl
					table.insert(isl, o)
				end
			end)
		end
		table.insert(islands, isl)
	end
end
table.sort(islands, function(a, b) return #a > #b end)
local floatingParts = 0
for _, isl in ipairs(islands) do
	floatingParts += #isl
end
count("floatingIslands", #islands)
count("floatingParts", floatingParts)
local byPlace = {}
for _, isl in ipairs(islands) do
	local it = items[isl[1]]
	local lowest, gap = math.huge, 0
	for _, idx in ipairs(isl) do
		local m = items[idx]
		if m.min.Y < lowest then
			lowest = m.min.Y
		end
	end
	if it.scope == "world" and it.cf.Z < CITY_Z then
		gap = lowest - groundY(it.cf.X, it.cf.Z)
	end
	local where = it.path:match("^[^/]+/([^/]+/?[^/]*)") or it.path
	where = where:gsub("_%d+_%d+$", "")
	byPlace[where] = (byPlace[where] or 0) + #isl
	say("FLOAT %s n=%d gap=%.1f at %.0f,%.0f,%.0f  %s (%s)", it.scope, #isl, gap, it.cf.X, it.cf.Y, it.cf.Z, it.path, it.p.Name)
end
local places = {}
for k, v in pairs(byPlace) do table.insert(places, { k, v }) end
table.sort(places, function(a, b) return a[2] > b[2] end)

-------------------------------------------------------------------- 3. roads against the terrain
local roadStats = { poke = 0, hang = 0, segs = 0, worstPoke = 0, worstHang = 0 }
for _, it in ipairs(items) do
	local p = it.p
	if p.Name == "Road" and it.scope == "world" then
		roadStats.segs += 1
		local cf, s = p.CFrame, p.Size
		local maxPoke, maxHang = -math.huge, -math.huge
		for _, fx in ipairs({ -0.5, -0.25, 0, 0.25, 0.5 }) do
			for _, fz in ipairs({ -0.45, 0, 0.45 }) do
				local top = cf * Vector3.new(fx * s.X, s.Y / 2, fz * s.Z)
				local bottom = cf * Vector3.new(fx * s.X, -s.Y / 2, fz * s.Z)
				local g = groundY(top.X, top.Z)
				maxPoke = math.max(maxPoke, g - top.Y)
				maxHang = math.max(maxHang, bottom.Y - g)
			end
		end
		if maxPoke > 0.3 then
			roadStats.poke += 1
			roadStats.worstPoke = math.max(roadStats.worstPoke, maxPoke)
			if maxPoke > 2 then say("ROAD_BURIED %.1f at %.0f,%.0f %s", maxPoke, cf.X, cf.Z, pathOf(p, root)) end
		end
		if maxHang > 1.0 then
			roadStats.hang += 1
			roadStats.worstHang = math.max(roadStats.worstHang, maxHang)
			if maxHang > 3 then say("ROAD_HANGS %.1f at %.0f,%.0f %s", maxHang, cf.X, cf.Z, pathOf(p, root)) end
		end
	end
end

-------------------------------------------------------------------- 4. trees and props on the terrain
local treeStats = { trees = 0, float = 0, sunk = 0, worst = 0 }
for _, it in ipairs(items) do
	local p = it.p
	if p.Name == "Trunk" and it.scope == "world" and p.CFrame.Z < CITY_Z then
		treeStats.trees += 1
		local cf, s = p.CFrame, p.Size
		local base = cf * Vector3.new(0, -s.Y / 2, 0)
		local g = groundY(base.X, base.Z)
		local lowest = math.huge
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				local c = cf * Vector3.new(sx * s.X / 2, -s.Y / 2, sz * s.Z / 2)
				lowest = math.min(lowest, c.Y - groundY(c.X, c.Z))
			end
		end
		if lowest > 0.25 then
			treeStats.float += 1
			treeStats.worst = math.max(treeStats.worst, lowest)
			if lowest > 1.5 then say("TREE_FLOATS %.1f at %.0f,%.0f %s", lowest, base.X, base.Z, pathOf(p, root)) end
		end
	end
end

-------------------------------------------------------------------- summary
print("== summary")
for k, v in pairs(counts) do print(k, v) end
print(string.format("roads: %d segments, %d with terrain poking through (worst %.1f), %d hanging over 1 stud (worst %.1f)",
	roadStats.segs, roadStats.poke, roadStats.worstPoke, roadStats.hang, roadStats.worstHang))
print(string.format("trees: %d trunks, %d floating over 0.25 (worst %.1f)", treeStats.trees, treeStats.float, treeStats.worst))
print("floating parts by place:")
for i = 1, math.min(40, #places) do print(string.format("  %6d  %s", places[i][2], places[i][1])) end
fs.writeFile(process.args[1] or "audit.txt", table.concat(report, "\n"))
print(string.format("done in %.1fs, %d findings", os.clock() - t0, #report))
