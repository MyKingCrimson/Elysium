-- every kind of print is shaped, fresh and old, with fewer than four toes too (HuntView.shape, taken out of the source by run.py)
Color3, UDim2 = { fromHex = function(h) return h end }, { fromScale = function(x, y) return { x, y } end }
local n = 0
for _, kind in { "hoof", "paw", "pad", "bird", "unknown" } do
	for _, fresh in { 1, 0.3 } do
		local g = setmetatable({}, { __index = function(t, k) local f = { Name = k } rawset(t, k, f) return f end })
		SHAPED({ Ground = g }, kind, fresh)
		local pits = 0
		for i = 1, 4 do if g["Pit" .. i].Visible then pits += 1 end end
		assert(pits == (kind == "hoof" and 2 or (kind == "pad" or kind == "bird") and 3 or 4), kind .. " " .. pits)
		n += 1
	end
end
print(n .. " prints shaped, 0 failed")
