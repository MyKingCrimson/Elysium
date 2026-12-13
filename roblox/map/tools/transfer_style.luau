-- Carry the look of a styled place over to a freshly built map bundle.
--   lune run transfer_style.luau <styled place .rbxl> <ElysiumMapBundle.rbxm> <out .rbxm>
-- The playtest place's map was restyled in Studio (palette B colours, materials, MaterialVariants)
-- after it was built. A new build of the map comes out in the generator's colours, so this copies
-- each part's Color, Material, MaterialVariant and Reflectance from the styled place:
--   1. same part (class, name, position and size match): copied as is;
--   2. a changed part (new terrain along a graded road, a new bridge...): styled like the
--      matched parts that had the same (or the nearest) original colour and material.
-- It also lists styled parts that have no counterpart in the new build (edits made by hand in
-- Studio that the swap would lose), so nothing goes missing silently.
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local process = require("@lune/process")
local Color3 = roblox.Color3
local a = process.args
assert(#a >= 3, "usage: transfer_style.luau styled.rbxl bundle.rbxm out.rbxm")

local live = roblox.deserializePlace(fs.readFile(a[1]))
local bundle = roblox.deserializeModel(fs.readFile(a[2]))[1]
local liveMap = live:GetService("Workspace"):FindFirstChild("ElysiumMap")
local liveCities = live:GetService("ServerStorage"):FindFirstChild("CityInstances")
assert(liveMap, "no Workspace.ElysiumMap in the styled place")

local function r(v, q) return math.floor(v / q + 0.5) end
local function key(p)
	local c, s = p.CFrame, p.Size
	return string.format("%s|%s|%d|%d|%d|%d|%d|%d", p.ClassName, p.Name, r(c.X, 0.1), r(c.Y, 0.1), r(c.Z, 0.1), r(s.X, 0.1), r(s.Y, 0.1), r(s.Z, 0.1))
end
-- the same, ignoring height: trees and props that only sank a little into a slope still match
local function flatKey(p)
	local c, s = p.CFrame, p.Size
	return string.format("%s|%s|%d|%d|%d|%d|%d", p.ClassName, p.Name, r(c.X, 0.1), r(c.Z, 0.1), r(s.X, 0.1), r(s.Y, 0.1), r(s.Z, 0.1))
end
local function rgb(c) return math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) end
local function style(p)
	local mv = ""
	pcall(function() mv = p.MaterialVariant end)
	return { Color = p.Color, Material = p.Material, MaterialVariant = mv, Reflectance = p.Reflectance }
end
local function apply(p, st)
	p.Color = st.Color
	p.Material = st.Material
	pcall(function() p.MaterialVariant = st.MaterialVariant end)
	p.Reflectance = st.Reflectance
end

-- index the styled parts (several parts can share a key: keep a list)
-- each styled part is a record { part, used, scope, path } (Lune hands out a fresh userdata for
-- an instance on every access, so instances can't be table keys)
local index, flatIndex, records, liveCount = {}, {}, {}, 0
local function indexTree(top, scope)
	if not top then return end
	for _, d in ipairs(top:GetDescendants()) do
		if d:IsA("BasePart") then
			local rec = { part = d, used = false, scope = scope }
			table.insert(records, rec)
			for _, pair in ipairs({ { index, key(d) }, { flatIndex, flatKey(d) } }) do
				local k = scope .. pair[2]
				local l = pair[1][k]
				if not l then l = {} pair[1][k] = l end
				table.insert(l, rec)
			end
			liveCount += 1
		end
	end
end
indexTree(liveMap, "W")
indexTree(liveCities, "C")

local newMap, newCities = bundle:FindFirstChild("ElysiumMap"), bundle:FindFirstChild("CityInstances")
local matched, unmatchedList = 0, {}
-- the new build's own materials, read before any styling, group the colour matches
local pairsByMat = {} -- class|material -> { [rgb] = { orig, styles } }

local function walk(top, scope)
	if not top then return end
	for _, d in ipairs(top:GetDescendants()) do
		if d:IsA("BasePart") then
			local src = nil
			for _, l in ipairs({ index[scope .. key(d)] or {}, flatIndex[scope .. flatKey(d)] or {} }) do
				for _, rec in ipairs(l) do
					if not rec.used then src = rec break end
				end
				if src then break end
			end
			if src then
				src.used = true
				src = src.part
				local o = { rgb(d.Color) }
				local st = style(src)
				local mk = d.ClassName .. "|" .. tostring(d.Material)
				apply(d, st)
				matched += 1
				local grp = pairsByMat[mk]
				if not grp then grp = {} pairsByMat[mk] = grp end
				local ck = o[1] * 65536 + o[2] * 256 + o[3]
				local e = grp[ck]
				if not e then e = { orig = o, styles = {} } grp[ck] = e end
				local sr, sg, sb = rgb(st.Color)
				local sk = string.format("%d,%d,%d|%s|%s|%.2f", sr, sg, sb, tostring(st.Material), tostring(st.MaterialVariant), st.Reflectance)
				local se = e.styles[sk]
				if not se then se = { n = 0, st = st } e.styles[sk] = se end
				se.n += 1
			else
				table.insert(unmatchedList, d)
			end
		end
	end
end
walk(newMap, "W")
walk(newCities, "C")

-- flatten the groups for nearest-colour lookups
local groups = {}
for mk, grp in pairs(pairsByMat) do
	local list = {}
	for _, e in pairs(grp) do
		local best = nil
		for _, se in pairs(e.styles) do if not best or se.n > best.n then best = se end end
		table.insert(list, { o = e.orig, st = best.st })
	end
	groups[mk] = list
end
local mapped, left = 0, 0
for _, d in ipairs(unmatchedList) do
	local mk = d.ClassName .. "|" .. tostring(d.Material)
	local list = groups[mk] or groups["Part|" .. tostring(d.Material)]
	if list and #list > 0 then
		local R, G, B = rgb(d.Color)
		local best, bd = nil, math.huge
		for _, e in ipairs(list) do
			local dd = (e.o[1] - R) ^ 2 + (e.o[2] - G) ^ 2 + (e.o[3] - B) ^ 2
			if dd < bd then best, bd = e, dd end
		end
		local st = best.st
		-- keep the part's own shade: scale the styled colour by how this part differs from the match
		local lr, lg, lb = rgb(st.Color)
		local function sc(lv, ov, nv) return math.clamp(lv * (nv + 8) / (ov + 8), 0, 255) end
		local c = Color3.fromRGB(sc(lr, best.o[1], R), sc(lg, best.o[2], G), sc(lb, best.o[3], B))
		apply(d, { Color = c, Material = st.Material, MaterialVariant = st.MaterialVariant, Reflectance = st.Reflectance })
		mapped += 1
	else
		left += 1
	end
end

-- styled parts the new build has no counterpart for (hand edits, or parts the fixes replaced)
local lost = {}
local lostN = 0
for _, rec in ipairs(records) do
	if not rec.used then
		lostN += 1
		local path, p = {}, rec.part.Parent
		while p and p.Parent and #path < 2 do table.insert(path, 1, p.Name) p = p.Parent end
		local k = (rec.scope == "W" and "Workspace" or "ServerStorage") .. ": " .. table.concat(path, "/")
		lost[k] = (lost[k] or 0) + 1
	end
end

fs.writeFile(a[3], roblox.serializeModel({ bundle }))
print(string.format("styled place: %d map parts; new build: %d copied exactly, %d styled by colour match, %d left as built",
	liveCount, matched, mapped, left))
print(string.format("styled parts with no counterpart in the new build: %d", lostN))
local lk = {}
for k, v in pairs(lost) do table.insert(lk, { k, v }) end
table.sort(lk, function(x, y) return x[2] > y[2] end)
for i = 1, math.min(25, #lk) do print(string.format("  %6d  %s", lk[i][2], lk[i][1])) end
-- extra objects in the styled map that are not parts (models, scripts, lights someone added)
local extras = 0
for _, d in ipairs(liveMap:GetDescendants()) do
	if d:IsA("LuaSourceContainer") then extras += 1 print("  note: script inside the styled map: " .. d:GetFullName()) end
end
print("wrote " .. a[3])
