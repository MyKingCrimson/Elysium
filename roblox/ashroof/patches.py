"""The roof of ash over the Sunless Sea: new scripts, and one line each in the scripts that paint the sky. See roblox/loot/build_install.py."""
import os
NAME = 'AshRoof'
OUT = 'install_ashroof.lua'
MARKER = '[ElysiumAshRoof]'
HERE = os.path.dirname(os.path.abspath(__file__))
S = 'ReplicatedStorage.'
TAG = ' -- [ElysiumAshRoof]'
with open(os.path.join(HERE, 'src', 'theme_ashroof.lua.txt'), encoding='utf-8') as f:
    THEME = f.read()
THEME_AT = "-- Text drawn straight on the world with no plate (a nameplate, a sign, a\n"


def after(line, more):
    return (line, line + more)


NEED = 'local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any' + TAG + '\n'
SPOKEN = 'local HorizonRing = require(ReplicatedStorage:WaitForChild("HorizonRing"))\n'
PATCHES = [
	(S + 'ElysiumTheme', [(THEME_AT, THEME + "\n" + THEME_AT)]),
	(S + 'SkySystem', [
		after(SPOKEN, NEED),
		after('local function skyBlocked(origin, dir)\n', '\tif AshRoof.closed() or AshRoof.behindWall(origin, dir) then return true end' + TAG + '\n'),
		after('function Sky.flash(strength)\n', '\tif AshRoof.closed() then return end' + TAG + ' no light comes through the ash\n'),
		after('	Lighting.Brightness = bright * lightDip\n', '\tAshRoof.written = true' + TAG + '\n'),
	]),
	(S + 'HorizonRing', [
		after('local SeaField = require(script.Parent:WaitForChild("SeaField"))\n', NEED),
		('	if not started or refused then return end\n	local pos = cam.CFrame.Position\n', '	if not started or refused then return end\n	landTint, haze = AshRoof.dark(landTint), AshRoof.dark(haze)' + TAG + '\n	if sides then sides = { sun = sides.sun, toward = AshRoof.dark(sides.toward), away = AshRoof.dark(sides.away) } end\n	local pos = cam.CFrame.Position\n'),
	]),
	(S + 'CloudCards', [
		after('local WindField = require(ReplicatedStorage:WaitForChild("WindField")) :: any\n', NEED),
		('	local hide = 1 - veil * CFG.VeilHide\n', '	local hide = (1 - veil * CFG.VeilHide) * AshRoof.left()' + TAG + '\n'),
	]),
	(S + 'WeatherFX', [
		after('local WindField = require(ReplicatedStorage:WaitForChild("WindField"))\n', NEED),
		('	if flat < CFG.BoltRange then\n', '	if flat < CFG.BoltRange and not AshRoof.closed() then' + TAG + ' under the ash thunder is only heard\n'),
	]),
	(S + 'GroundMist', [
		after('local SeaFloat = require(game:GetService("ReplicatedStorage"):WaitForChild("SeaFloat")) -- [ElysiumSea]\n', NEED),
		('	amount = math.clamp(a, 0, 1)\n', '	amount = math.clamp(a, 0, 1) * AshRoof.left()' + TAG + '\n'),
	]),
	(S + 'MistAwe', [
		after('local GroundMist: any = require(ReplicatedStorage:WaitForChild("GroundMist"))\n', NEED),
		('	local strength = now.Sheet * amount\n', '	local strength = now.Sheet * amount * AshRoof.left()' + TAG + '\n'),
	]),
	(S + 'Diving.DiveLook', [
		after('local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any\n', NEED),
		after('	local sun = math.clamp(math.min(hour - 5.5, 18.5 - hour) / 1.5, 0.12, 1)\n', '	sun += (0.12 - sun) * AshRoof.light' + TAG + ' under the ash the water is as dark as at night\n'),
	]),
]

FOLDER = 'roblox/ashroof/src/'
NEW = [
	(S + 'AshRoof', 'ModuleScript', FOLDER + 'shared/AshRoof.lua'),
	(S + 'AshStain', 'ModuleScript', FOLDER + 'shared/AshStain.lua'),
	('StarterPlayer.StarterPlayerScripts.AshStainView', 'ModuleScript', FOLDER + 'client/AshStainView.lua'),
	('StarterPlayer.StarterPlayerScripts.AshNear', 'ModuleScript', FOLDER + 'client/AshNear.lua'),
	('StarterPlayer.StarterPlayerScripts.AshRoofView', 'ModuleScript', FOLDER + 'client/AshRoofView.lua'),
	('StarterPlayer.StarterPlayerScripts.AshRoofClient', 'LocalScript', FOLDER + 'client/AshRoofClient.client.lua'),
]
