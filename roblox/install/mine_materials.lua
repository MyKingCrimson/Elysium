-- Elysium mines, step 2b (optional, before arrange_mines.lua): the four own surfaces as MaterialVariants. Run in Studio (Edit mode).
-- Fill in the ids after uploading the eight pictures from the project folder mines/upload/. An empty id is skipped. Safe to run again.
local IDS = { -- colour, normal
	MineRock = { "", "", base = "Rock", studs = 22 },
	MineFloor = { "", "", base = "Ground", studs = 11 },
	MineTimber = { "", "", base = "Wood", studs = 8 },
	MineOldStone = { "", "", base = "Slate", studs = 10 },
}
local MaterialService = game:GetService("MaterialService")
for name, q in pairs(IDS) do
	if q[1] == "" then
		print("[mines] " .. name .. " has no picture yet, the plain Roblox surface stays")
	else
		local v = MaterialService:FindFirstChild(name) or Instance.new("MaterialVariant")
		v.Name, v.BaseMaterial, v.StudsPerTile = name, Enum.Material[q.base], q.studs
		v.ColorMap, v.NormalMap = "rbxassetid://" .. q[1], q[2] ~= "" and "rbxassetid://" .. q[2] or ""
		v.MaterialPattern = Enum.MaterialPattern.Regular
		v.Parent = MaterialService
		print("[mines] " .. name .. " is in")
	end
end
