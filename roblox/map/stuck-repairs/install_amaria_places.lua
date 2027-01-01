-- Map markers in ElysiumMap.Locations for the places where Amaria's corrupted live. Edit mode, PLAYTEST file only. No uploads.
-- MODE "check" only lists; "build" sets them; "undo" takes away what this file set. Runs again safely.
-- Each marker stands 6 studs before a front door and looks away from it. Two of them wait for round 3 of Lumengard; run this again after it.
local MODE = MODE or "check"
assert(game.Name:lower():find("playtest"), "playtest file only")
local map = workspace.ElysiumMap
local places = map.Locations
local ROWS = { -- name, x, y, z, look x, look z, what must stand first
	{ "amaria.back", -6774.3, 124.6, 4819.0, -0.839, 0.545 }, -- Hearthholm, second house of the row between the green and the graveyard lane
	{ "amaria.held", -6826.6, 120.4, 5030.0, -0.682, 0.731 }, -- Hearthholm, the house right below the keep
	{ "amaria.seen", -4518.5, 179.1, -1164.6, 0.220, -0.976 }, -- Aurumvale, poor quarter by the town wall
	{ "amaria.known", -2188.3, 235.4, 4889.4, -0.996, -0.090, "LumengardCity3" }, -- Lumengard, the house beside the Inquisition's watch house
	{ "amaria.inquisition", -2182.0, 235.4, 4865.0, 0, 1, "LumengardCity3" }, -- before the watch house's door
}
local out = {}
for _, r in ROWS do
	local name, old = r[1], places:FindFirstChild(r[1])
	if MODE == "undo" then
		if old and old:GetAttribute("AmariaPlace") then
			old:Destroy()
			table.insert(out, name .. " taken away")
		end
	elseif r[7] and not map:FindFirstChild(r[7], true) then
		table.insert(out, name .. " waits for " .. r[7])
	elseif old and not old:GetAttribute("AmariaPlace") then
		table.insert(out, name .. " is already there, not mine, left alone")
	else
		if MODE == "build" then
			if old then old:Destroy() end
			local p = Instance.new("Part")
			p.Name, p.Size = name, Vector3.new(1, 1, 1)
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Transparency = true, false, false, false, false, 1
			local at = Vector3.new(r[2], r[3], r[4])
			p.CFrame = CFrame.new(at) * CFrame.Angles(0, math.atan2(-r[5], -r[6]), 0)
			p:SetAttribute("Radius", 0) -- a quest spot, not a place name on the screen
			p:SetAttribute("AmariaPlace", true)
			p.Parent = places
		end
		table.insert(out, string.format("%s %s (%.1f, %.1f, %.1f)", name, MODE == "build" and "set at" or "would stand at", r[2], r[3], r[4]))
	end
end
return MODE .. ": " .. table.concat(out, " | ")
