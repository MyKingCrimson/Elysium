-- Takes install_ashroof.lua back out. Run in Edit mode. Only what that installer put in is removed; later changes of others stay.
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
-- [ElysiumAshRoof] the roof of ash over the Sunless Sea: the bank and its two rows of billows by day, the little that is left to see by under it, its falling flakes, a lantern's light on the crests (ShipConfig.LampCast), and the great cloud seen from the whole map (stain, its foot, the glow of fires under it by night)
UI.AshRoof = { wall = hex("#090808"), billow = { hex("#161313"), hex("#3B3532") }, left = Color3.new(0.03, 0.04, 0.055), hang = hex("#4A4548"), flake = hex("#8A817B"), glint = hex("#FF8F45"), stain = hex("#4F4744"), stainFoot = hex("#3B322E"), ember = hex("#5E1D10") }

-- Text drawn straight on the world with no plate (a nameplate, a sign, a
]=] } } })
table.insert(PATCHES, { path = "ReplicatedStorage.SkySystem", hunks = { { [=[
local HorizonRing = require(ReplicatedStorage:WaitForChild("HorizonRing"))
]=], [=[
local HorizonRing = require(ReplicatedStorage:WaitForChild("HorizonRing"))
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
local function skyBlocked(origin, dir)
]=], [=[
local function skyBlocked(origin, dir)
	if AshRoof.closed() or AshRoof.behindWall(origin, dir) then return true end -- [ElysiumAshRoof]
]=] }, { [=[
function Sky.flash(strength)
]=], [=[
function Sky.flash(strength)
	if AshRoof.closed() then return end -- [ElysiumAshRoof] no light comes through the ash
]=] }, { [=[
	Lighting.Brightness = bright * lightDip
]=], [=[
	Lighting.Brightness = bright * lightDip
	AshRoof.written = true -- [ElysiumAshRoof]
]=] } } })
table.insert(PATCHES, { path = "ReplicatedStorage.HorizonRing", hunks = { { [=[
local SeaField = require(script.Parent:WaitForChild("SeaField"))
]=], [=[
local SeaField = require(script.Parent:WaitForChild("SeaField"))
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
	if not started or refused then return end
	local pos = cam.CFrame.Position
]=], [=[
	if not started or refused then return end
	landTint, haze = AshRoof.dark(landTint), AshRoof.dark(haze) -- [ElysiumAshRoof]
	if sides then sides = { sun = sides.sun, toward = AshRoof.dark(sides.toward), away = AshRoof.dark(sides.away) } end
	local pos = cam.CFrame.Position
]=] } } })
table.insert(PATCHES, { path = "ReplicatedStorage.CloudCards", hunks = { { [=[
local WindField = require(ReplicatedStorage:WaitForChild("WindField")) :: any
]=], [=[
local WindField = require(ReplicatedStorage:WaitForChild("WindField")) :: any
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
	local hide = 1 - veil * CFG.VeilHide
]=], [=[
	local hide = (1 - veil * CFG.VeilHide) * AshRoof.left() -- [ElysiumAshRoof]
]=] } } })
table.insert(PATCHES, { path = "ReplicatedStorage.WeatherFX", hunks = { { [=[
local WindField = require(ReplicatedStorage:WaitForChild("WindField"))
]=], [=[
local WindField = require(ReplicatedStorage:WaitForChild("WindField"))
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
	if flat < CFG.BoltRange then
]=], [=[
	if flat < CFG.BoltRange and not AshRoof.closed() then -- [ElysiumAshRoof] under the ash thunder is only heard
]=] } } })
table.insert(PATCHES, { path = "ReplicatedStorage.GroundMist", hunks = { { [=[
local SeaFloat = require(game:GetService("ReplicatedStorage"):WaitForChild("SeaFloat")) -- [ElysiumSea]
]=], [=[
local SeaFloat = require(game:GetService("ReplicatedStorage"):WaitForChild("SeaFloat")) -- [ElysiumSea]
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
	amount = math.clamp(a, 0, 1)
]=], [=[
	amount = math.clamp(a, 0, 1) * AshRoof.left() -- [ElysiumAshRoof]
]=] } } })
table.insert(PATCHES, { path = "ReplicatedStorage.MistAwe", hunks = { { [=[
local GroundMist: any = require(ReplicatedStorage:WaitForChild("GroundMist"))
]=], [=[
local GroundMist: any = require(ReplicatedStorage:WaitForChild("GroundMist"))
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
	local strength = now.Sheet * amount
]=], [=[
	local strength = now.Sheet * amount * AshRoof.left() -- [ElysiumAshRoof]
]=] } } })
table.insert(PATCHES, { path = "ReplicatedStorage.Diving.DiveLook", hunks = { { [=[
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
]=], [=[
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
	local sun = math.clamp(math.min(hour - 5.5, 18.5 - hour) / 1.5, 0.12, 1)
]=], [=[
	local sun = math.clamp(math.min(hour - 5.5, 18.5 - hour) / 1.5, 0.12, 1)
	sun += (0.12 - sun) * AshRoof.light -- [ElysiumAshRoof] under the ash the water is as dark as at night
]=] } } })
local NEW = { "StarterPlayer.StarterPlayerScripts.AshRoofClient", "StarterPlayer.StarterPlayerScripts.AshRoofView", "StarterPlayer.StarterPlayerScripts.AshNear", "StarterPlayer.StarterPlayerScripts.AshStainView", "ReplicatedStorage.AshStain", "ReplicatedStorage.AshRoof" }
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
			print(("[AshRoofUndo] piece %d of %s is not there as installed: left alone"):format(i, p.path))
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
print("[AshRoofUndo] done")
