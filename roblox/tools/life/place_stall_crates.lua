-- Purpose: a low crate behind the staffed stalls of Astorre's square (bread, cloth, fruit), so that hands and apron show over the counter.
--   Studio, EDIT mode, AFTER install_town_people.lua (the spots stand 1.3 higher there); safe to run again.
-- Dependencies: ReplicatedStorage.Lore.LifeMaps, ServerStorage.CityInstances["Astorre City"].SouthSquare. Report: the output.
local HEIGHT, KEEPERS = 1.3, { keeper_bread = true, keeper_cloth = true, keeper_fruit = true }
local WOOD, WOOD_LIGHT, WOOD_DARK = Color3.fromRGB(122, 84, 56), Color3.fromRGB(138, 97, 64), Color3.fromRGB(62, 43, 31)

local source = game:GetService("ReplicatedStorage").Lore.LifeMaps:Clone() -- a fresh copy: Studio remembers what it once required
local maps = require(source) :: any
source:Destroy()
local square = game:GetService("ServerStorage").CityInstances["Astorre City"].SouthSquare
local old = square:FindFirstChild("StallCrates")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "StallCrates"

local function board(parent: Instance, name: string, base: CFrame, at: Vector3, size: Vector3, color: Color3)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, base * CFrame.new(at), color, Enum.Material.SmoothPlastic
	p.Anchored, p.CanTouch, p.CanQuery, p.CanCollide, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface, p.Parent = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth, parent
end

local n = 0
for _, s in ipairs(maps.astorre.spots) do
	if KEEPERS[s.id] then
		assert(math.abs(s.y - 41.7) < 0.01, s.id .. " does not stand on a crate: install_town_people.lua first")
		local crate = Instance.new("Model")
		crate.Name = "Crate_" .. s.id
		local base = CFrame.new(s.x, s.y - HEIGHT, s.z) * CFrame.Angles(0, math.rad(s.yaw), 0)
		board(crate, "Inside", base, Vector3.new(0, 0.57, 0), Vector3.new(2.5, 1.14, 1.8), WOOD_DARK)
		for i = -1, 1 do
			board(crate, "Top", base, Vector3.new(0, HEIGHT - 0.08, i * 0.68), Vector3.new(2.8, 0.16, 0.62), if i == 0 then WOOD_LIGHT else WOOD)
		end
		for side = -1, 1, 2 do
			board(crate, "Low", base, Vector3.new(0, 0.26, side * 0.95), Vector3.new(2.7, 0.44, 0.12), WOOD)
			board(crate, "High", base, Vector3.new(0, 0.84, side * 0.95), Vector3.new(2.7, 0.44, 0.12), WOOD_LIGHT)
		end
		crate.Parent = folder
		n += 1
	end
end
folder.Parent = square
print("[ElysiumLore] crates behind the stalls: " .. n .. " of 3")
