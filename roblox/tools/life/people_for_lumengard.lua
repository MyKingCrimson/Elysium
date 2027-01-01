-- Purpose: wakes Lumengard's people: checks every spot and lane point of LifeMaps against the real floor, then sets the marker their daily life waits
--   for; with QUEST = true also the five places of "The eleventh day", so its people move from the old inner city into the new one.
--   Studio, EDIT mode, LAST; safe to run again. Nothing is moved or deleted.
--   CHECK = true only reports. HALL = true once round 3 stands. QUEST = true in the same turn in which the old inner city goes to storage, never before.
--   BACK = true takes away what this script set.
-- Dependencies: Workspace.ElysiumMap.Locations, ReplicatedStorage.Lore.LifeMaps. Report: the output.
local CHECK, HALL, QUEST, BACK = true, false, false, false
local OFF = 0.25 -- studs between a spot and the floor that still look right
local places = workspace.ElysiumMap.Locations
local source = (game:GetService("ReplicatedStorage") :: any).Lore.LifeMaps
assert(string.find(source.Source, "\tlumengard = {", 1, true), "install_town_people.lua first")
local maps = require(source:Clone()) :: any

local function floor(x: number, y: number, z: number): number?
	local hit = workspace:Raycast(Vector3.new(x, y + 3, z), Vector3.new(0, -12, 0))
	return hit and hit.Position.Y
end

local wrong = 0
for _, town in ipairs(if HALL then { "lumengard", "lumengard_hall" } else { "lumengard" }) do
	local function look(name: string, x: number, y: number, z: number)
		local f = floor(x, y, z)
		if not f or math.abs(f - y) > OFF then
			wrong += 1
			print(string.format("  %s %s: in the list %.1f, the floor %s", town, name, y, if f then string.format("%.2f", f) else "MISSING"))
		end
	end
	for _, s in ipairs(maps[town].spots) do
		look(s.id, s.x, s.y, s.z)
	end
	for i, lane in ipairs(maps[town].lanes) do
		for n, p in ipairs(lane) do
			look("lane " .. i .. " point " .. n, p[1], p[2], p[3])
		end
	end
end
print(string.format("[ElysiumLore] Lumengard: %d places off the floor", wrong))

-- Pell stands beside the lanes of the clergy camp: at the shrine itself somebody is praying most of the day
local MARKS = { { "lumengard.square", Vector3.new(-2330, 208, 5300), true }, { "lumengard.council_door", Vector3.new(-2560, 264, 4868), HALL },
	{ "lumengard.gate", Vector3.new(-2405, 207.2, 5795), QUEST }, { "lumengard.inquisition_hall", Vector3.new(-2242, 263.1, 4838), QUEST },
	{ "lumengard.first_flame", Vector3.new(-2212, 235.2, 5152), QUEST }, { "lumengard.convoy", Vector3.new(-2770, 207, 4901), QUEST },
	{ "lumengard.wall.third_reservoir", Vector3.new(-3180, 214, 7900), QUEST } }
if not CHECK then
	for _, m in ipairs(MARKS) do
		local marker = places:FindFirstChild(m[1])
		if BACK and marker and marker:GetAttribute("PeopleThread") then
			marker:Destroy()
			print("  away: " .. m[1])
		elseif not BACK and m[3] then
			marker = marker or Instance.new("Part")
			marker.Name, marker.Size, marker.Position, marker.Transparency = m[1], Vector3.one, m[2], 1
			marker.Anchored, marker.CanCollide, marker.CanQuery, marker.CanTouch, marker.CastShadow = true, false, false, false, false
			marker:SetAttribute("PeopleThread", true)
			marker.Parent = places
			print("  set: " .. m[1])
		end
	end
end
