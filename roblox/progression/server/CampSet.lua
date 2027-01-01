--!strict
-- Purpose: the carved pieces of the camp (fire, pot, spit, ladle, bowl, stew, trophy post, pelt, heart, banner), set down where the code wants them. A piece that was not imported is nil, and the caller builds its plain stand-in.
-- Dependencies: CampConfig (Set: each piece's size and where its middle lies); ServerStorage.CampSet, a folder with one MeshPart for each piece, named as in Set.
-- Public API: place(parent, id, at, scale?, tint?) -> MeshPart?: at is the piece's own origin (middle of the fire on the ground, foot of the post, middle of the scoop or the bowl); has(id) -> boolean; tint(part, colour).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local SET = (require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("CampConfig")) :: any).Set

local M = {}

local function find(id: string): BasePart?
	local folder = ServerStorage:FindFirstChild("CampSet")
	local piece = folder and folder:FindFirstChild(id)
	return piece and SET[id] and piece:IsA("BasePart") and piece or nil
end
function M.has(id: string): boolean return find(id) ~= nil end

function M.tint(p: BasePart, color: Color3)
	p.Color = color
	local skin = p:FindFirstChildWhichIsA("SurfaceAppearance")
	if skin then (skin :: any).Color = color end
end
function M.place(parent: Instance, id: string, at: CFrame, scale: number?, tint: Color3?): BasePart?
	local from = find(id)
	if not from then return nil end
	local row, by = SET[id], scale or 1
	local p = from:Clone()
	local middle = Vector3.new(row.at[1], row.at[2], row.at[3]) * by
	-- size and middle come from the table, not from the import: an importer may scale a model or move its pivot
	p.Name, p.Size, p.PivotOffset = id, Vector3.new(row.size[1], row.size[2], row.size[3]) * by, CFrame.new(-middle)
	p.CFrame = at * CFrame.new(middle)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	if tint then M.tint(p, tint) end
	p.Parent = parent
	return p
end

return M
