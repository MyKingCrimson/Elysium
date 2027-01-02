-- Elysium mines: the finish after join_mines.lua, as seen in the real light (1 January 2027). Studio, Edit mode, playtest file. Safe to run again.
-- 1 Floors, carved stone and timber of the five ways get the lighter colours the mines have: the pictures on them darken what lies under.
-- 2 Plain blocks of the mine's own rock behind the doorways close the slits between the cut walls and the old floor (found by tools/mines/leaks.py).
--   Nothing collides with them; they are named Rock_way_back, lie in the mine's model and go with "undo" below.
local UNDO = false
local models = game:GetService("ServerStorage").MineModels
local BACKS = { -- mine, doorway, where the way begins, quarter turns out of the mine; boxes: along the way, to the left, up: from, to
	{ "AmethystCave", "rootA", { 176, 31.79, -16 }, 1, {
		{ -14, -12, 13, -4, -2, 16 },
		{ -20, -12, -3.9, -15, -4, -0.9 },
		{ -10, -12, 10.2, -5, -2, 13.2 },
		{ -8, -12, 15, -3, -2, 18 },
		{ -14, -12, -6.5, -12, 12, -3.5 },
		{ -16, -13.5, 8, -6, -8.5, 14 },
		{ -4, -4, 15, -2, 4, 18 },
	} },
	{ "AmethystCave", "hoistB", { -60, 4.96, 36 }, 2, {
		{ -16, -12, -5.2, -6, 12, -2.2 },
		{ -16, 4, -3.5, -6, 12, -0.5 },
	} },
	{ "CoalCave", "needleA", { 48, -249.6, -64 }, 1, {
		{ -6, -12, 15, 3, 12, 18 },
		{ -20, -12, 11.6, -18, 12, 14.6 },
		{ -18, -12, 11.6, -16, -2, 14.6 },
		{ -8, 6.2, 8, -6, 11.2, 14 },
	} },
	{ "EmeraldCave", "shieldB", { -12, -28.36, 0 }, 2, {
		{ -8, 4, -3.9, 2, 12, -0.9 },
		{ -8, 8.5, -4, -3, 13.5, 12 },
	} },
	{ "LeadCave", "shieldA", { 144, -16.05, 44 }, 3, {
		{ -12, -12, -4.4, -2, 12, -1.4 },
		{ -8, -12, 15, 2, -2, 18 },
		{ -6, -4, 13, -1, 4, 16 },
		{ -6, -13.5, 8, -4, -8.5, 14 },
		{ -4, 2.5, 15, -2, 6.5, 18 },
		{ -20, -12, -3.5, -15, 12, -0.5 },
		{ -2, -12, 10.8, 0, 12, 13.8 },
	} },
	{ "RubyCave", "cisternB", { -144, 19.05, -44 }, 1, {
		{ -16, 4, -3.5, -6, 12, -0.5 },
		{ -16, -5, -5.2, -6, 5, -2.2 },
		{ -14, -4, 13, -4, 4, 16 },
		{ -8, -12, 11.6, -6, -2, 14.6 },
		{ -16, -6.5, 11.6, -14, -2.5, 14.6 },
		{ -16, 7, -4, -6, 12, 1.5 },
		{ -10, -6.5, 15, -8, -2.5, 18 },
		{ -20, -5, -5.2, -18, 5, -2.2 },
		{ -18, -6.5, 15, -13, -2.5, 18 },
		{ -10, -12, -6.5, 0, 12, -3.5 },
	} },
}
local FLOOR, CARVED, TIMBER = 1.85, 2.2, Color3.fromRGB(148, 116, 86)
local function lift(c: Color3, f: number): Color3 return Color3.new(math.min(1, c.R * f), math.min(1, c.G * f), math.min(1, c.B * f)) end
for _, way in ipairs({ "ShieldPool", "RedCistern", "RootWater", "NeedleLake", "BucketWell" }) do
	for _, p in ipairs(models[way]:GetDescendants()) do
		if not p:IsA("MeshPart") then continue end
		local was = p:GetAttribute("ColourBefore")
		if UNDO then
			if was then p.Color = was end
			p:SetAttribute("ColourBefore", nil)
		elseif not was then
			p:SetAttribute("ColourBefore", p.Color)
			if p.Name:find("Floor") then p.Color = lift(p.Color, FLOOR)
			elseif p.Name:find("OldStone") then p.Color = lift(p.Color, CARVED)
			elseif p.Name:find("wood") then p.Color = TIMBER end
		end
	end
end
local n = 0
for _, b in ipairs(BACKS) do
	local mine = models[b[1]]
	local old = mine:FindFirstChild("Rock_way_back_" .. b[2])
	while old do old:Destroy() old = mine:FindFirstChild("Rock_way_back_" .. b[2]) end
	if UNDO then continue end
	local rock = mine:FindFirstChild("Rock_01") or mine:FindFirstChild("Rock_02")
	local at = CFrame.new(b[3][1], b[3][2], b[3][3]) * CFrame.Angles(0, b[4] * math.pi / 2, 0)
	for _, q in ipairs(b[5]) do
		local p = Instance.new("Part")
		p.Name = "Rock_way_back_" .. b[2]
		p.Size = Vector3.new(q[4] - q[1], q[6] - q[3], q[5] - q[2])
		p.CFrame = at * CFrame.new((q[1] + q[4]) / 2, (q[3] + q[6]) / 2, -(q[2] + q[5]) / 2)
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Material, p.MaterialVariant, p.Color = rock.Material, rock.MaterialVariant, rock.Color:Lerp(Color3.new(), 0.45)
		p.Parent = mine
		n += 1
	end
end
print(("[joins] finish: %d blocks behind the doorways"):format(n))
return n
