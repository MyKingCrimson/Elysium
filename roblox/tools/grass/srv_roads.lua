-- server: lists golden road pieces (by colour), spread out, for the client's Road button
local map = workspace.ElysiumMap
local best, names = {}, {}
for _, leg in map.Roads:GetChildren() do
	local l = {}
	for _, p in leg:GetDescendants() do
		if p.Name == "GildedPath" and p:IsA("BasePart") then table.insert(l, p) end
	end
	if #l > 0 then
		table.insert(names, leg.Name .. "=" .. #l)
		-- three pieces of every leg
		for i = 1, 3 do table.insert(best, l[math.clamp(math.floor((i - 0.5) / 3 * #l) + 1, 1, #l)]) end
	end
end
local out = {}
local k = #best
for i = 1, k do
	local p = best[i]
	table.insert(out, string.format("%d,%d,%d", p.Position.X, p.Position.Y, p.Position.Z))
end
workspace:SetAttribute("GoldRoad", table.concat(out, ";"))
workspace:SetAttribute("GoldRoadInfo", best[1]:GetFullName() .. " | " .. table.concat(names, " "))
return true
