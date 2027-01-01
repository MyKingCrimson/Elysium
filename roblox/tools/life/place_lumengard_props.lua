-- Purpose: the things Lumengard's people work at: the block being cut, the two slabs with names, the lime tub, the anvil, the clerics' vessel and the
--   bell's rope. Each stands where the hands of its act expect it (LifeCraft: block, name, paint, mix, hammer, vessel, bellrope), measured from the
--   spot in LifeMaps, so a moved spot takes its things along. Studio, EDIT mode, AFTER install_town_people.lua and place_life_props.lua; safe to run again.
--   HALL = true once round 3 (the court behind High Hall) stands: then the rope too.
-- Dependencies: ReplicatedStorage.LifePropModels, ReplicatedStorage.Lore.LifeMaps, Workspace.ElysiumMap. Report: the output.
local HALL = false
local RS = game:GetService("ReplicatedStorage")
local models, map = RS.LifePropModels, workspace.ElysiumMap
local maps = require(RS.Lore.LifeMaps:Clone()) :: any
local spots = {}
for _, town in ipairs({ "lumengard", "lumengard_hall" }) do
	for _, s in ipairs(maps[town].spots) do
		spots[s.id] = CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, math.rad(s.yaw or 0), 0)
	end
end

local old = map:FindFirstChild("LumengardWork")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "LumengardWork"

local missing, placed = {}, 0
-- zero = where the mesh's own zero stands, middle = from that zero to its middle
local function put(name: string, zero: CFrame?, middle: Vector3)
	local mesh = models:FindFirstChild(name)
	if not mesh or not zero then
		table.insert(missing, name)
		return
	end
	local p = mesh:Clone()
	p.CFrame = zero * CFrame.new(middle)
	p.Anchored, p.CanTouch, p.CanQuery, p.CanCollide, p.CastShadow = true, false, false, true, true
	p.Parent = folder
	placed += 1
end
local function at(spot: string, x: number, y: number, z: number): CFrame?
	local s = spots[spot]
	return s and s * CFrame.new(x, y, z)
end

put("PropBlock", at("block", 0, 1.98, -3.67), Vector3.new(0.088, -1.245, -0.316)) -- its dressed edge under the chisel; the foot sinks half a stud into the yard
put("PropLimeTub", at("lime", 0, 0.9, -2.72), Vector3.new(0, -0.315, 0))
put("PropAnvil", at("anvil", 0.25, 2.42, -1.85), Vector3.new(0.101, -1.227, 0)) -- the bar lies 2.56 up
put("PropNameSlab", at("name_1", -0.35, 2.52, -3.02), Vector3.new(0, -0.784, -0.374)) -- zero: on the face, where the next letter goes
put("PropNameSlab", at("name_2", 0, 2.52, -2.94), Vector3.new(0, -0.784, -0.374))
put("PropReservoir", at("vessel", 0, 2.6, -1.75), Vector3.new(0, -1.15, 0)) -- both palms on its shoulders
local foot = HALL and at("rope", 0, 6.6, -1.55)
if foot then -- from above the ringer's fists up to whatever the bell hangs in
	local hit = workspace:Raycast(foot.Position, Vector3.new(0, 60, 0))
	local long = if hit then hit.Distance else 12
	local rope = Instance.new("Part")
	rope.Name, rope.Size, rope.Color, rope.Material = "BellRopeUp", Vector3.new(0.14, long, 0.14), Color3.fromHex("8a7a5c"), Enum.Material.Fabric
	rope.CFrame = foot * CFrame.new(0, long / 2, 0)
	rope.Anchored, rope.CanCollide, rope.CanTouch, rope.CanQuery, rope.CastShadow = true, false, false, false, false
	rope.Parent, placed = folder, placed + 1
	if not hit then
		table.insert(missing, "(nothing above the rope within 60 studs: it ends in the air)")
	end
end
folder.Parent = map
print(string.format("[ElysiumLore] Lumengard's work: %d things placed%s", placed, if #missing > 0 then ", MISSING " .. table.concat(missing, " ") else ""))
