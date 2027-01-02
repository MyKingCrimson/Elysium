-- Elysium mines: the way from Hearthholm Delve down to the sea below, open and easy to find (1 January 2027). Studio, Edit mode, playtest file. Safe to run again.
-- The pump let the pool sink to -81 only, and the old tunnel behind it dips to -117: a flooded, black bend without air where everybody stopped.
-- 1 The water leaves the whole tunnel. 2 Both pumps work for everybody, so nobody is shut in, the pump says what it does, and the water waits until nobody is in the tunnel.
-- 3 Glowing caps (the ones of Needle Lake) stand along the tunnel; they show under the water before it sinks.
-- 4 Bucket Well: by its rope ladder a swimmer is let go, so hands can take the rungs (InnerWater).
local SES = game:GetService("ScriptEditorService")
local RS, SSS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService"), game:GetService("ServerStorage")
local GLOW = { -- studs from the mine's mouth (on the floor), size, quarter turns
	{ 40.9, -71.5, 12.5, 0.34, 1 }, { 26.2, -79.1, 34.4, 0.3, 0 }, { 10.4, -85.5, 51.5, 0.3, 2 }, { -0.3, -93.5, 76.7, 0.36, 3 }, { 25.8, -99.6, 75.6, 0.28, 0 },
	{ 36, -105.3, 100.4, 0.4, 2 }, { 58.2, -110.8, 83.9, 0.32, 0 }, { 68.4, -113.3, 104.1, 0.38, 1 }, { 90.8, -116.8, 86, 0.4, 3 },
	{ 100.7, -114, 103, 0.28, 2 }, { 115.8, -102.4, 95, 0.3, 0 }, { 128.1, -89.6, 101.6, 0.28, 1 }, { 143, -74.8, 110.5, 0.3, 2 }, { 156.5, -59.3, 121, 0.26, 0 },
}
local said = {}
local function change(at: LuaSourceContainer, mark: string, from: string, to: string)
	local s = (at :: any).Source
	if s:find(mark, 1, true) then table.insert(said, at.Name .. ": already done") return end
	local a, b = s:find(from, 1, true)
	assert(a and not s:find(from, b + 1, true), at.Name .. ": the text to change is not there once: " .. from)
	SES:UpdateSourceAsync(at, function() return s:sub(1, a - 1) .. to .. s:sub(b + 1) end)
	table.insert(said, at.Name .. ": changed")
end
local data = RS.Mines.Data.HearthholmDelve
change(data, "dry = -121", "dry = -81.3", "dry = -121")
local lamps = {}
for _, g in ipairs(GLOW) do table.insert(lamps, ("{ %g, %g, %g, 0.8, { 92, 214, 170 } }"):format(g[1], g[2] + 8 * g[4] + 1, g[3])) end
change(data, "{ 92, 214, 170 }", "{ -126.749, 6.931, 47.44, 0.7 } }", "{ -126.749, 6.931, 47.44, 0.7 }, " .. table.concat(lamps, ", ") .. " }")
change(RS.Mines.MineRules, "work.both", 'if side == "near" and not saved then', 'if side == "near" and not saved and not work.both then')
change(RS.Mines.MineRules, "both: boolean?", "once: boolean?,", "once: boolean?, both: boolean?,")
change(RS.Mines.MineConfig, "said = ", 'swing = "pump" }', 'swing = "pump", both = true, at = { 90, -95, 70 }, clear = 125, said = "The water is sinking. There are old steps under it, and a light." }')
change(SSS.MineWorks, "w.said", "	move(run, true)\n	give(player, run)", "	if w.said then S.notify(player, w.said) end\n	move(run, true)\n	give(player, run)")
change(RS.Diving.InnerWater, "a rope ladder that hangs", "	local e = CFG.Edge\n", [[
	local e = CFG.Edge
	local rungs = model:FindFirstChild("Ladders")
	for _, t in rungs and rungs:GetChildren() or {} do -- a rope ladder that hangs in the water: whoever is at it climbs and does not swim
		if t.CanCollide and p.Y > t.Position.Y - t.Size.Y / 2 - 1 and (Vector3.new(p.X, 0, p.Z) - Vector3.new(t.Position.X, 0, t.Position.Z)).Magnitude < CFG.Rung then return nil, 0 end
	end
]])
change(RS.Diving.InnerWater, "Rung = ", "	Region = \"bay\"", "	Rung = 3.2, -- this near to an open ladder the hands take it\n	Region = \"bay\"")
local mine, lake = SS.MineModels.HearthholmDelve, SS.MineModels.NeedleLake
for _, p in ipairs(mine:GetChildren()) do if p.Name:sub(1, 9) == "Mush_down" then p:Destroy() end end
local stem, cap, gill = lake:FindFirstChild("MushStem_mush_01", true), lake:FindFirstChild("MushCap_mush_01", true), lake:FindFirstChild("MushGill_mush_01", true)
local foot = Vector3.new(stem.Position.X, stem.Position.Y - stem.Size.Y / 2, stem.Position.Z)
for i, g in ipairs(GLOW) do
	local at = mine.WorldPivot * CFrame.new(g[1], g[2] - 0.5, g[3]) * CFrame.Angles(0, g[5] * math.pi / 2 + i * 0.7, 0)
	for _, from in ipairs({ stem, cap, gill }) do
		local p = from:Clone()
		p.Name = "Mush_down_" .. i .. from.Name:sub(5, 8)
		p.Size = from.Size * g[4]
		p.CFrame = at * CFrame.new((from.Position - foot) * g[4]) * from.CFrame.Rotation
		p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
		p.Parent = mine
	end
end
table.insert(said, #GLOW .. " glowing caps stand")
return table.concat(said, "\n")
