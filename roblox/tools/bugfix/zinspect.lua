-- Lists a few remaining visible coplanar pairs in one city, for a look.
local out, k = {}, 0
for _, pr in ipairs(_G.ZV or {}) do
	if string.find(pr[1]:GetFullName(), "Auramvale", 1, true) and k < 12 then
		k += 1
		local a, b = pr[1], pr[2]
		out[#out + 1] = string.format("%s [%s %s %.2f,%.2f,%.2f] | %s [%s %s %.2f,%.2f,%.2f] area %.1f", a.Name, a.Material.Name, a.Color:ToHex(), a.Size.X, a.Size.Y, a.Size.Z, b.Name, b.Material.Name, b.Color:ToHex(), b.Size.X, b.Size.Y, b.Size.Z, pr[3])
		out[#out + 1] = "   " .. string.sub(a.Parent:GetFullName(), 1, 90) .. "  same parent: " .. tostring(a.Parent == b.Parent) .. string.format("  at %.0f %.0f %.0f", pr[4].X, pr[4].Y, pr[4].Z)
	end
end
local txt = table.concat(out, "\n")
print(txt)
game:GetService("CoreGui").ZScanGui.L.Text = txt
