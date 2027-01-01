-- Purpose: the things Axholm's people work at: the trunk being split, the oar on its trestles, the tar kettle, the cook's pot, the chalk board
--   on the wagon and a few billets beside every wood stack. Each stands where the hands of its act expect it (LifeCraft: shave, tar, knock, cook,
--   stack_tall), measured from the spot in LifeMaps, so a moved spot takes its things along. Studio, EDIT mode, AFTER install_town_people.lua and
--   place_life_props.lua; safe to run again.
-- Dependencies: ReplicatedStorage.LifePropModels, ReplicatedStorage.Lore.LifeMaps, Workspace.ElysiumMap. Report: the output.
local RS = game:GetService("ReplicatedStorage")
local models, map = RS.LifePropModels, workspace.ElysiumMap
local spots = {}
for _, s in ipairs((require(RS.Lore.LifeMaps:Clone()) :: any).axholm.spots) do
	spots[s.id] = CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, math.rad(s.yaw or 0), 0)
end

local old = map:FindFirstChild("AxholmWork")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "AxholmWork"

local missing, placed = {}, 0
-- zero = where the mesh's own zero stands, middle = from that zero to its middle
local function put(name: string, zero: CFrame?, middle: Vector3, solid: boolean?)
	local mesh = models:FindFirstChild(name)
	if not mesh or not zero then
		table.insert(missing, name)
		return
	end
	local p = mesh:Clone()
	p.CFrame = zero * CFrame.new(middle)
	p.Anchored, p.CanTouch, p.CanQuery, p.CanCollide, p.CastShadow = true, false, false, solid == true, solid == true
	p.Parent = folder
	placed += 1
end
local function at(spot: string, x: number, y: number, z: number, turn: number?): CFrame?
	local s = spots[spot]
	return s and s * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(turn or 0), 0)
end

put("PropSplitLog", at("split", 0.35, 3.01, -1.95, 180), Vector3.new(-0.01, -1.326, 0.629), true) -- the middle wedge under the mallet, the first plank on the far side
put("PropOar", at("oars", 0, 3.05, -4.6, 90), Vector3.new(-0.1, -1.583, -0.006), true) -- its blade to her
put("PropTarKettle", at("tar", 0.1, 0, -2.45), Vector3.new(0, 0.804, -0.031), true)
put("PropCookPot", at("pot", 0.55, 1.9, -2.45), Vector3.new(0, -0.987, 0), true) -- its zero: the middle of the soup
do -- flat on the wagon's side between the wheels, at the height of a small orc's hand
	local side, out = Vector3.new(-12197.35, 107, -4040.35), Vector3.new(-0.903, 0, 0.429)
	put("PropChalkBoard", CFrame.lookAt(side, side + out), Vector3.new(0, 0, -0.003))
end
for i = 1, 6 do -- the next armful, on the ground to the right
	for n, r in ipairs({ { 1.7, 0.05, -1.3, -53 }, { 2.5, 0.05, -0.7, -48 } }) do
		put("PropBillets", at("wood_" .. i, r[1], r[2], r[3], r[4]), Vector3.new(0.019, 0.321, -0.016))
	end
end
folder.Parent = map
print(string.format("[ElysiumLore] Axholm's work: %d things placed%s", placed, if #missing > 0 then ", MISSING " .. table.concat(missing, " ") else ""))
