-- Purpose: says in under a minute what the ships in view cost to DRAW: takes one group after another out of the picture and reads the engine's own counters with and without it.
-- Dependencies: none. Run it on the CLIENT in Play, with the camera still, the ships side by side and the quality you want to know about. Studio's window must be in front, or the screen slows down by itself.
-- Public: prints a table, returns it as text. Everything is put back as it was, also after an error; nothing is saved, moved or destroyed.
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Lighting = game:GetService("Lighting")
local SETTLE, READ = 0.7, 1.2 -- seconds after a change before reading, and of reading

local ships = workspace:FindFirstChild("ClientShips")
if not ships or #ships:GetChildren() == 0 then
	return "no ship is drawn here: nothing to measure"
end

local function within(top: Instance, test: (Instance) -> boolean): { Instance }
	local out = {}
	for _, d in top:GetDescendants() do
		if (d:IsA("BasePart") or d:IsA("Decal")) and test(d) then
			table.insert(out, d)
		end
	end
	return out
end
local function crewOf(d: Instance): boolean
	return d:FindFirstAncestor("Crew") ~= nil
end
local function figure(d: Instance): boolean -- a body or what it wears, not a rope
	return crewOf(d) and (d.Parent :: Instance).Name ~= "Crew"
end

-- take away: what is hidden; or a pair of functions (away, back)
type Group = { name: string, hide: { Instance }?, unshade: { Instance }?, away: (() -> ())?, back: (() -> ())? }
local groups: { Group } = {
	{ name = "crews: bodies, clothes, faces", hide = within(ships, figure) },
	{ name = "crews: only the faces' pictures", hide = within(ships, function(d) return d:IsA("Decal") and crewOf(d) end) },
	{ name = "crews: only their shadows", unshade = within(ships, function(d) return d:IsA("BasePart") and crewOf(d) end) },
	{ name = "ropes in the crews' hands", hide = within(ships, function(d) return crewOf(d) and not figure(d) end) },
	{ name = "hulls, masts and sails", hide = within(ships, function(d) return not crewOf(d) and string.sub(d.Name, 1, 4) ~= "Fit_" end) },
	{ name = "hulls: only their shadows", unshade = within(ships, function(d) return d:IsA("BasePart") and not crewOf(d) end) },
	{ name = "fitted parts and small works", hide = within(ships, function(d) return string.sub(d.Name, 1, 4) == "Fit_" end) },
}
for _, model in ships:GetChildren() do
	local big = Vector3.zero
	pcall(function() big = (model :: Model):GetExtentsSize() end)
	table.insert(groups, { name = ("%s alone, %d studs long, all of her"):format(model.Name, math.max(big.X, big.Z)), hide = within(model, function() return true end) })
end
for _, name in { "ShipSpray", "ClientSea", "ForestFarLocal" } do
	local top = workspace:FindFirstChild(name)
	if top then
		table.insert(groups, { name = name .. " taken out", away = function() top.Parent = nil end, back = function() top.Parent = workspace end })
	end
end
table.insert(groups, { name = "ratlines", hide = nil, away = nil, back = nil })
do
	local last = groups[#groups]
	local found = {}
	for _, p in workspace:GetChildren() do
		if p.Name == "Ratlines" then table.insert(found, p) end
	end
	last.away = function() for _, p in found do p.Parent = nil end end
	last.back = function() for _, p in found do p.Parent = workspace end end
end
local shadows = Lighting.GlobalShadows
table.insert(groups, { name = "all shadows in the world", away = function() Lighting.GlobalShadows = false end, back = function() Lighting.GlobalShadows = shadows end })
table.insert(groups, { name = "ALL SHIPS at once", hide = within(ships, function() return true end) })

local function read(): { number }
	task.wait(SETTLE)
	local n, sum, keys = 0, { 0, 0, 0, 0, 0, 0 }, { "RenderCPUFrameTime", "RenderGPUFrameTime", "SceneDrawcallCount", "SceneTriangleCount", "ShadowsDrawcallCount", "ShadowsTriangleCount" }
	local from = os.clock()
	while os.clock() - from < READ do
		RunService.RenderStepped:Wait()
		n += 1
		for i, key in keys do
			local ok, v = pcall(function() return (Stats :: any)[key] end)
			sum[i] += ok and type(v) == "number" and v or 0
		end
	end
	local out = { n / (os.clock() - from) }
	for i, v in sum do out[i + 1] = v / n end
	return out
end

local lines = {}
local function line(name: string, r: { number }, count: number)
	local text = ("%-46s %5.1f fps  CPU %6.2f  GPU %6.2f ms  draws %5d  triangles %8d  shadow draws %5d  shadow triangles %8d  (%d pieces)"):format(name, r[1], r[2], r[3], r[4], r[5], r[6], r[7], count)
	table.insert(lines, text)
	print("[DrawProbe] " .. text)
end

line("as it is", read(), 0)
for _, g in groups do
	local was: { [Instance]: number } = {}
	local lit: { BasePart } = {}
	local ok, why = pcall(function()
		for _, d in g.hide or {} do
			was[d] = (d :: any).Transparency;
			(d :: any).Transparency = 1
		end
		for _, d in g.unshade or {} do
			if (d :: BasePart).CastShadow then
				table.insert(lit, d :: BasePart);
				(d :: BasePart).CastShadow = false
			end
		end
		if g.away then g.away() end
		line("WITHOUT " .. g.name, read(), #(g.hide or g.unshade or {}))
	end)
	for d, t in was do (d :: any).Transparency = t end
	for _, p in lit do p.CastShadow = true end
	if g.back then g.back() end
	if not ok then table.insert(lines, g.name .. ": " .. tostring(why)) end
end
line("as it is, once more", read(), 0)
return table.concat(lines, "\n")
