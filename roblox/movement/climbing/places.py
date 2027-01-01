"""Climbing what looks climbable, the base movement recheck and long weapons in vaults: where they hook into the game's own scripts."""
import pathlib, runpy
here = pathlib.Path(__file__).resolve().parent
lab = runpy.run_path(str(here.parent.parent / "tools/animlab/climb/patch.py")) # the places in Parkour and ParkourClient, tried out by climb.py on the real shapes
CC = "StarterPlayer.StarterPlayerScripts.CombatClient"
PLACES = {
"ReplicatedStorage.Parkour": lab["PK"],
"StarterPlayer.StarterPlayerScripts.ParkourClient": lab["PC"],
CC: [
("""local FOOTFALL = require(ReplicatedStorage:WaitForChild("Footfall"))
""", """local SCALE = require(ReplicatedStorage:WaitForChild("ScalePose")) -- [WallScale] hand over hand, weapon on the back
local FOOTFALL = require(ReplicatedStorage:WaitForChild("Footfall"))
"""),
("			opts.hold = carryClass\n", "			opts.hold = carryClass\n			opts.long = carryClass == \"shield\" and (w.Reach or 0) > 4 and \"shieldspear\" or nil -- [WallScale] a spear beside a shield is still a long shaft in a vault\n"),
("		r.carryW += (carryTarget - r.carryW) * (1 - math.exp(-9 * dt))\n", "		r.carryW += (carryTarget - r.carryW) * (1 - math.exp(-(not weights.dashing and (weights.full or 0) < 0.05 and ACFG.Loco.CarryRate or 9) * dt)) -- [WallScale] the rate\n",
 "		r.carryW += (carryTarget - r.carryW) * (1 - math.exp(-(ACFG.Loco.CarryRate or 9) * dt))\n", "		r.carryW += (carryTarget - r.carryW) * (1 - math.exp(-(not weights.dashing and (weights.full or 0) < 0.05 and ACFG.Loco.CarryRate or 9) * dt)) -- [WallScale] the rate, slower in a dash\n"), # (the weapon installer's form)
("KIN.floorShare(w, weights.full or 0))", "KIN.floorShare(w, weights.full or 0, weights.long), weights.long) -- [WallScale] weights.long"),
("""			end
		end

		if DEBUG.enabled then
			local frame""", """			end
		end
		if root then SCALE.plant(char, root, r.joints, dt, weights.stow, r.locoOpts.long or carryClass) end -- [WallScale]

		if DEBUG.enabled then
			local frame"""),
],
"ReplicatedStorage.Kinematics": [
("function K.clearFloor(fore, wrist, grip, tip, butt, ground, back, state, key, dt, share)", "function K.clearFloor(fore, wrist, grip, tip, butt, ground, back, state, key, dt, share, moving) -- [WallScale] moving: in a vault or slide no shaft stands on its butt"),
("	if long ~= tip then lift *=", "	if long ~= tip and not moving then lift *="),
("function K.floorShare(wdef, full)", "function K.floorShare(wdef, full, long) -- [WallScale] long: a vault or slide whose own arm holds the weapon (Locomotion.LongArm)"),
("	return if wdef.Carry == \"greatsword\" then 0 else 1 - full\n", "	return if long and wdef.Carry ~= \"greatsword\" then 1 else 1 - full\n"),
],
"ReplicatedStorage.AnimConfig": [
("Backpedal = { stride = 0.72,", "Backpedal = { stride = 0.8,"),
("Strafe = { stride = 0.5,", "Strafe = { stride = 0.72,"),
("DipRate = 12.5, DipDamp = 0.6, DipKick = 0.38,", "DipRate = 16, DipDamp = 0.65, DipKick = 0.4,"),
("	MoveArms = 42,", "	CarryRate = 16, -- how quickly a weapon goes to its carry and comes back to the guard (per second): as fast as the legs change\n	TurnRate = 20, -- how quickly the stride swings round to a new direction (per second)\n	MoveArms = 42,"),
],
}
NEW = ["WallScale", "ScalePose"] # roblox/src/shared
# whole files of this branch against the game's: every difference goes in, but not one that would take away a line with one of these marks
SHARED = {"ReplicatedStorage.Locomotion": "src/shared/Locomotion.lua", "ReplicatedStorage.Footwork": "src/shared/Footwork.lua", "ReplicatedStorage.TravelCam": "parkour/TravelCam.lua"}
KEEP = ("[ElysiumDiving]",)
LIMBS = ("ReplicatedStorage.WeaponAnims", "src/shared/WeaponAnims.lua") # only the two functions armTo and legTo are added
TEXT = [ # what this installer says and does differently from the one for the rigging
("-- Elysium: installer of climbing a ship's shrouds, keeping a lookout, going over to a ship lashed alongside, legs on a rolling deck and wading.", "-- Elysium: installer of climbing whatever looks climbable, the quieter base movement and long weapons in vaults and slides."),
("movement/rigging/build.py: do not edit", "movement/rigging/build.py --set movement/climbing: do not edit"),
("RiggingInstallBackup", "ClimbingInstallBackup"), ("[Rigging] ", "[Climbing] "),
("--COUNT--\n", """-- What is closed on purpose is not climbed: these parts get the tag NoParkour. MARK remembers which ones this installer tagged.
local CollectionService = game:GetService("CollectionService")
local NEVER, MARK = "NoParkour", "ClimbingInstallTag"
local function closed(d)
	local n = d.Name
	return string.find(n, "^CityShellBarrier") or string.find(n, "^StopWall") or n == "StopGate" or n == "StopButtress" or n == "Shut" and d.Parent and d.Parent.Name == "SmallGates"
end
local shut, tagged, byName = {}, 0, {}
for _, d in ipairs(workspace:GetDescendants()) do
	if d:IsA("BasePart") and closed(d) then
		table.insert(shut, d)
		byName[d.Name] = (byName[d.Name] or 0) + 1
		if CollectionService:HasTag(d, NEVER) then tagged += 1 end
	end
end
local names = {}
for n, c in pairs(byName) do table.insert(names, n .. " " .. c) end
table.sort(names)
log(("closed on purpose: %d parts (%s), %d already tagged %s"):format(#shut, table.concat(names, ", "), tagged, NEVER))
"""),
("--BEFORE--\n", """for _, d in ipairs(shut) do
	if back then
		if d:GetAttribute(MARK) then CollectionService:RemoveTag(d, NEVER) d:SetAttribute(MARK, nil) end
	elseif not CollectionService:HasTag(d, NEVER) then
		CollectionService:AddTag(d, NEVER)
		d:SetAttribute(MARK, true)
	end
end
"""),
]
