-- Elysium: swap in the new map build and keep the place's own look. Command bar, edit mode
-- (not Play). Insert ElysiumMapBundle.rbxm into Workspace first (drag the file into the 3D view).
-- 1. Copies Color, Material, MaterialVariant and Reflectance from the current map (and city
--    interiors) onto the matching parts of the bundle; parts that changed (graded roads, the
--    softened ground round Astorre, the bridge) are styled like matched parts of the same
--    original colour and material. MaterialService (palette textures) is not touched.
-- 2. Puts the bundle in place of Workspace.ElysiumMap, ServerStorage.CityInstances and the
--    CityGates / CityGatesClient / ForestLife scripts. The old map is kept, renamed, in
--    ServerStorage.OldMapBackup until you delete it, so nothing is lost if something looks off.
local SS = game:GetService("ServerStorage")
local SSS = game:GetService("ServerScriptService")
local SP = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local b = workspace:FindFirstChild("ElysiumMapBundle")
assert(b, "Insert ElysiumMapBundle.rbxm into Workspace first")
local oldMap, oldCities = workspace:FindFirstChild("ElysiumMap"), SS:FindFirstChild("CityInstances")
assert(oldMap, "no Workspace.ElysiumMap to take the look from")
local newMap, newCities = b:FindFirstChild("ElysiumMap"), b:FindFirstChild("CityInstances")
local t0 = os.clock()
local function r(v) return math.floor(v * 10 + 0.5) end
local fmt = string.format
local function key(p)
	local c, s = p.Position, p.Size
	return fmt("%s|%s|%d|%d|%d|%d|%d|%d", p.ClassName, p.Name, r(c.X), r(c.Y), r(c.Z), r(s.X), r(s.Y), r(s.Z))
end
local function flatKey(p)
	local c, s = p.Position, p.Size
	return fmt("%s|%s|%d|%d|%d|%d|%d", p.ClassName, p.Name, r(c.X), r(c.Z), r(s.X), r(s.Y), r(s.Z))
end
local index, flat, used = {}, {}, {}
local liveN = 0
local function indexTree(top, scope)
	if not top then return end
	for _, d in ipairs(top:GetDescendants()) do
		if d:IsA("BasePart") then
			liveN += 1
			local k1, k2 = scope .. key(d), scope .. flatKey(d)
			local l = index[k1] if not l then l = {} index[k1] = l end table.insert(l, d)
			l = flat[k2] if not l then l = {} flat[k2] = l end table.insert(l, d)
		end
	end
end
indexTree(oldMap, "W") indexTree(oldCities, "C")
local function rgb(c) return math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) end
local groups, unmatched, matched = {}, {}, 0
local function take(d, src)
	local R, G, B = rgb(d.Color)
	local mk = d.ClassName .. "|" .. d.Material.Name
	d.Color, d.Material, d.MaterialVariant, d.Reflectance = src.Color, src.Material, src.MaterialVariant, src.Reflectance
	local g = groups[mk] if not g then g = {} groups[mk] = g end
	local ck = R * 65536 + G * 256 + B
	if not g[ck] then g[ck] = { o = { R, G, B }, src = src } end
end
local function walk(top, scope)
	if not top then return end
	for _, d in ipairs(top:GetDescendants()) do
		if d:IsA("BasePart") then
			local src
			for _, l in ipairs({ index[scope .. key(d)] or {}, flat[scope .. flatKey(d)] or {} }) do
				for _, c in ipairs(l) do if not used[c] then src = c break end end
				if src then break end
			end
			if src then used[src] = true take(d, src) matched += 1 else table.insert(unmatched, d) end
		end
	end
end
walk(newMap, "W") walk(newCities, "C")
local lists = {}
for mk, g in pairs(groups) do local l = {} for _, e in pairs(g) do table.insert(l, e) end lists[mk] = l end
local mapped, left = 0, 0
for _, d in ipairs(unmatched) do
	local l = lists[d.ClassName .. "|" .. d.Material.Name] or lists["Part|" .. d.Material.Name]
	if l then
		local R, G, B = rgb(d.Color)
		local best, bd = nil, math.huge
		for _, e in ipairs(l) do
			local dd = (e.o[1] - R) ^ 2 + (e.o[2] - G) ^ 2 + (e.o[3] - B) ^ 2
			if dd < bd then best, bd = e, dd end
		end
		local s = best.src
		local lr, lg, lb = rgb(s.Color)
		local function sc(lv, ov, nv) return math.clamp(lv * (nv + 8) / (ov + 8), 0, 255) end
		d.Color = Color3.fromRGB(sc(lr, best.o[1], R), sc(lg, best.o[2], G), sc(lb, best.o[3], B))
		d.Material, d.MaterialVariant, d.Reflectance = s.Material, s.MaterialVariant, s.Reflectance
		mapped += 1
	else
		left += 1
	end
end
local lost = 0
for _, top in ipairs({ oldMap, oldCities }) do
	if top then for _, d in ipairs(top:GetDescendants()) do if d:IsA("BasePart") and not used[d] then lost += 1 end end end
end
print(fmt("MAP style: old map %d parts; new: %d copied, %d styled by colour, %d as built; %d old parts had no match (%.0fs)",
	liveN, matched, mapped, left, lost, os.clock() - t0))
-- anything someone added inside the old map by hand (scripts, models without parts) is reported
for _, d in ipairs(oldMap:GetDescendants()) do
	if d:IsA("LuaSourceContainer") or d:IsA("Light") or d:IsA("Sound") then warn("MAP note: old map holds " .. d:GetFullName()) end
end
-- swap, keeping the old map as a backup in ServerStorage
local backup = SS:FindFirstChild("OldMapBackup") if backup then backup:Destroy() end
backup = Instance.new("Folder") backup.Name = "OldMapBackup" backup.Parent = SS
oldMap.Parent = backup
if oldCities then oldCities.Parent = backup end
for _, n in ipairs({ "CityGates", "CityGatesClient", "ForestLife" }) do
	for _, p in ipairs({ SSS, SP, workspace }) do
		local o = p:FindFirstChild(n)
		if o and o:IsA("BaseScript") and o.Parent ~= b then o.Disabled = true o.Parent = backup end
	end
end
local lc = workspace:FindFirstChild("LiveCities") if lc then lc:Destroy() end
newMap.Parent = workspace
newCities.Parent = SS
for n, p in pairs({ CityGates = SSS, CityGatesClient = SP, ForestLife = SP }) do
	local s = b:FindFirstChild(n) s.Parent = p s.Disabled = false
end
b:Destroy()
workspace.StreamingEnabled = true
print("MAP done: new map in place, old one in ServerStorage.OldMapBackup. Play-test, then save (Ctrl+S).")
