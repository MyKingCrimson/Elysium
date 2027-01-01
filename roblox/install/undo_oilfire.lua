-- Takes install_oilfire.lua back out. Run in Edit mode. Only what that installer put in is removed; later changes of others stay.
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local PATCHES = {}
table.insert(PATCHES, { path = "ReplicatedStorage.ElysiumTheme", hunks = { { [=[
-- Text drawn straight on the world with no plate (a nameplate, a sign, a
]=], [=[
-- [ElysiumOilFire] burning dwarf whale oil: slivers of burning oil, pale where the flames stand, red round them, dark red glints outside (two tones each), the light it throws, and what the water takes of it
UI.OilFire = {
	oil = { hex("#FF4D0D"), hex("#E62908") },
	hot = { hex("#FF9A45"), hex("#FF6A20") },
	glint = { hex("#8E2209"), hex("#D24A14") },
	lamp = hex("#FF4A1C"),
	-- the film of oil on the water: before the fire, firelight and lantern light on it, the blue lip of the front, just caught, its pale rim, burning, its last glow
	film = { dark = Color3.new(0.012, 0.007, 0.008), sheen = Color3.new(1, 0.23, 0.07), lantern = Color3.new(0.17, 0.1, 0.045), first = Color3.new(0.03, 0.03, 0.10), young = Color3.new(1, 0.4, 0.07), hot = Color3.new(1, 0.5, 0.12), oil = Color3.new(0.95, 0.2, 0.025), low = Color3.new(0.3, 0.03, 0.006) },
	water = Color3.new(1, 0.13, 0.035),
}

-- Text drawn straight on the world with no plate (a nameplate, a sign, a
]=] } } })
table.insert(PATCHES, { path = "ServerScriptService.AdminServer", hunks = { { [=[
-- [ElysiumMagic] for testing healing: breaks every limb region of your character
]=], [=[
-- [ElysiumOilFire] a cask of burning whale oil before you, or all of it out
handlers.OilFire = function(player, what)
	local hook = ServerStorage:FindFirstChild("OilAdmin")
	if not hook then return { ok = false, msg = "Burning oil is not installed." } end
	local ok, msg = hook:Invoke(player, tostring(what))
	return { ok = ok, msg = msg }
end

-- [ElysiumMagic] for testing healing: breaks every limb region of your character
]=] } } })
table.insert(PATCHES, { path = "StarterPlayer.StarterPlayerScripts.AdminClient", hunks = { { [=[
		row(tl, "Break my limbs", nil,]=], [=[
		-- [ElysiumOilFire]
		row(tl, "Burning whale oil", nil, "A CASK BURSTS ON THE WATER BEFORE YOU", {
			{ text = "Drop", variant = "primary", onClick = function() call("OilFire", "drop") end },
			{ text = "Put out", width = 90, onClick = function() call("OilFire", "clear") end },
		}, 29)
		row(tl, "Break my limbs", nil,]=] } } })
local NEW = { "StarterPlayer.StarterPlayerScripts.OilClient", "ServerScriptService.OilServer", "ServerScriptService.OilService", "ReplicatedStorage.OilFire.OilView", "ReplicatedStorage.OilFire.OilWater", "ReplicatedStorage.OilFire.OilSheet", "ReplicatedStorage.OilFire.OilLook", "ReplicatedStorage.OilFire.OilStore", "ReplicatedStorage.OilFire.OilField", "ReplicatedStorage.OilFire.OilConfig", "ReplicatedStorage.OilFire" }
local planned = {}
for _, p in PATCHES do
	local s = find(p.path)
	assert(s, "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	for i, h in p.hunks do
		local at = string.find(src, h[2], 1, true)
		if at then
			src = src:sub(1, at - 1) .. h[1] .. src:sub(at + #h[2])
		else
			print(("[OilFireUndo] piece %d of %s is not there as installed: left alone"):format(i, p.path))
		end
	end
	table.insert(planned, { s, src })
end
for _, p in planned do
	p[1].Source = p[2]
end
for _, path in NEW do
	local s = find(path)
	if s then
		s.Parent = nil
	end
end
print("[OilFireUndo] done")
