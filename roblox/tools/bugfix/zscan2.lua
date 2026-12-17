-- Z-fight scan, step 2: of the coplanar pairs in _G.ZF keep the ones that can be SEEN to flicker
-- (different colour or material), group them by folder, show the list.
local function differs(a, b)
	local ca, cb = a.Color, b.Color
	return a.Material ~= b.Material or math.abs(ca.R - cb.R) + math.abs(ca.G - cb.G) + math.abs(ca.B - cb.B) > 0.04
end
local function group(p)
	local names, x = {}, p.Parent
	while x and x ~= workspace do table.insert(names, 1, x.Name); x = x.Parent end
	return table.concat(names, ".", 1, math.min(#names, 3))
end
local vis, by = {}, {}
for _, pr in ipairs(_G.ZF or {}) do
	if differs(pr[1], pr[2]) then
		vis[#vis + 1] = pr
		local g = group(pr[1])
		by[g] = (by[g] or 0) + 1
	end
end
_G.ZV = vis
local list = {}
for k, v in pairs(by) do list[#list + 1] = { k, v } end
table.sort(list, function(a, b) return a[2] > b[2] end)
local lines = { string.format("VISIBLE coplanar pairs=%d of %d", #vis, #(_G.ZF or {})) }
for i = 1, math.min(30, #list) do lines[#lines + 1] = list[i][2] .. "  " .. string.sub(list[i][1], 1, 110) end
local txt = table.concat(lines, "\n")
print(txt)
game:GetService("CoreGui").ZScanGui.L.Text = txt
