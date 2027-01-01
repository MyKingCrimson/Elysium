-- Purpose: a low step before each of Brewham's two open vats: the brewer is a dwarf and the rim is 2.5 studs high.
--   Studio, EDIT mode, AFTER the life map with the raised spots (kettle_1, kettle_3 at 159.9); safe to run again.
-- Dependencies: ReplicatedStorage.Lore.LifeMaps, Workspace.ElysiumMap. Report: the output.
local HEIGHT, GROUND, BREWERS = 0.5, 159.4, { kettle_1 = true, kettle_3 = true }
local WOOD, WOOD_LIGHT, WOOD_DARK = Color3.fromRGB(122, 84, 56), Color3.fromRGB(138, 97, 64), Color3.fromRGB(62, 43, 31)

local source = game:GetService("ReplicatedStorage").Lore.LifeMaps:Clone() -- a fresh copy: Studio remembers what it once required
local maps = require(source) :: any
source:Destroy()
local map = workspace.ElysiumMap
local old = map:FindFirstChild("BrewhamVatSteps")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "BrewhamVatSteps"

local function board(name: string, base: CFrame, at: Vector3, size: Vector3, color: Color3)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, base * CFrame.new(at), color, Enum.Material.WoodPlanks
	p.Anchored, p.CanTouch, p.CanQuery, p.CanCollide, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface, p.Parent = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth, folder
end

local n = 0
for _, s in ipairs(maps.brewham.spots) do
	if BREWERS[s.id] then
		assert(math.abs(s.y - GROUND - HEIGHT) < 0.01, s.id .. " does not stand on a step: the new LifeMaps first")
		local base = CFrame.new(s.x, GROUND, s.z) * CFrame.Angles(0, math.rad(s.yaw), 0)
		-- the vat's side begins 0.85 studs before her: the step ends at 0.75
		board("Inside", base, Vector3.new(0, 0.19, 0.1), Vector3.new(2.4, 0.38, 1.5), WOOD_DARK)
		for i = 0, 1 do
			board("Top", base, Vector3.new(0, HEIGHT - 0.06, -0.33 + i * 0.86), Vector3.new(2.7, 0.12, 0.82), if i == 0 then WOOD_LIGHT else WOOD)
		end
		n += 1
	end
end
folder.Parent = map
print("[ElysiumLore] steps before the vats: " .. n .. " of 2")
