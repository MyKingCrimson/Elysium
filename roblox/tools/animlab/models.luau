-- prints the part-built weapon models as JSON for the renderer
local WM = require({ __mod = "WeaponModels" })
local out = {}
for name, spec in pairs(WM.Specs) do
	local ps = {}
	for _, s in ipairs(spec) do
		local r = s[6] or { 0, 0, 0 }
		if WM.turned(name) then -- as build() turns it: the edge from -Z to +X. A tilt about X becomes one about Z
			s = table.clone(s)
			local w, at = s[2], s[3]
			s[3] = { -at[3], at[2], at[1] }
			if not s[7] or s[7].Name ~= "Cylinder" then s[2], r = { w[3], w[2], w[1] }, { -r[3], r[2], r[1] } end
		end
		table.insert(ps, string.format('{"s":[%g,%g,%g],"p":[%g,%g,%g],"r":[%g,%g,%g],"c":"%s","shape":"%s"}', s[2][1], s[2][2], s[2][3], s[3][1], s[3][2], s[3][3], r[1], r[2], r[3], s[4].hex, s[7] and s[7].Name or "Block"))
	end
	table.insert(out, '"' .. name .. '":[' .. table.concat(ps, ",") .. "]")
end
print("{" .. table.concat(out, ",") .. "}")
