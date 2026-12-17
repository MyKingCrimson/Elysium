-- Adds the animation-overhaul weapons to SkillConfig's weapon tags (they gave no skill XP).
local m = game:GetService("ReplicatedStorage").Skills.SkillConfig
local s = m.Source
local anchor = "\t\tFists = { STR = 60, DEX = 40 }, -- (proposed)\n"
local add = "\t\t-- animation overhaul weapons (same split as WeaponData.<weapon>.Tag)\n"
	.. "\t\tKarambit = { DEX = 100 }, Rapier = { DEX = 100 }, Katana = { DEX = 100 }, Sabre = { DEX = 100 },\n"
	.. "\t\tLongsword = { STR = 50, DEX = 50 }, Gladius = { STR = 50, DEX = 50 }, Greatsword = { STR = 100 },\n"
	.. "\t\tQiang = { DEX = 100 }, Hoplite = { DEX = 100 }, Bo = { DEX = 100 },\n"
	.. "\t\tBattleaxe = { STR = 100 }, VikingAxe = { STR = 100 }, Mace = { STR = 100 },\n"
	.. "\t\tKali = { DEX = 100 }, TwinBlades = { DEX = 100 },\n"
	.. "\t\tTwinsun = { STR = 70, MAG = 30 }, Moonglaive = { DEX = 60, MAG = 40 }, -- iconic placeholders (proposed)\n"
local msg
s = s:gsub("\r", "")
if s:find("Karambit = {", 1, true) then
	msg = "SKILLS already patched"
else
	local i, j = s:find(anchor, 1, true)
	if i then
		m.Source = s:sub(1, j) .. add .. s:sub(j + 1)
		msg = "SKILLS patched"
	else
		msg = "SKILLS anchor NOT found"
	end
end
print(msg)
game:GetService("CoreGui").ZScanGui.L.Text = msg
