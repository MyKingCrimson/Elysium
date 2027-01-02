-- The second sand and silt of the sea floor: no lines, larger tile, pattern turned by the engine, so that nothing repeats in rows. Edit mode, Play stopped.
-- First upload the four pictures (user's yes needed) and write their numbers here. Without them nothing is changed.
local MODE = "check" -- "check" changes nothing; "install"; "undo" gives WD_sand and WD_silt their old pictures back
local PIC: { [string]: string } = { sand_Color = "", sand_Normal = "", silt_Color = "", silt_Normal = "" } -- "rbxassetid://..."
local TILE = 34
local KEYS = { "ColorMap", "NormalMap", "StudsPerTile" }
local MS = game:GetService("MaterialService")
local say = {}
for _, kind in { "sand", "silt" } do
	local v: any = MS:FindFirstChild("WD_" .. kind)
	if not v then return "STOPPED: WD_" .. kind .. " is missing (the ocean floor is not in this file)" end
	if MODE == "install" or MODE == "check" then
		for _, map in { "Color", "Normal" } do
			if not string.match(PIC[kind .. "_" .. map], "^rbxassetid://%d+$") then return "NOTHING CHANGED: no number yet for " .. kind .. "_" .. map end
		end
	elseif v:GetAttribute("Was_ColorMap") == nil then
		return "NOTHING CHANGED: WD_" .. kind .. " still has its first pictures"
	end
end
if MODE == "check" then return "ready: four numbers are there, both surfaces found" end
for _, kind in { "sand", "silt" } do
	local v: any = MS:FindFirstChild("WD_" .. kind)
	if MODE == "install" then
		if v:GetAttribute("Was_ColorMap") == nil then
			for _, k in KEYS do v:SetAttribute("Was_" .. k, v[k]) end
		end
		v.ColorMap, v.NormalMap, v.StudsPerTile, v.MaterialPattern = PIC[kind .. "_Color"], PIC[kind .. "_Normal"], TILE, Enum.MaterialPattern.Organic
	else
		for _, k in KEYS do v[k] = v:GetAttribute("Was_" .. k) v:SetAttribute("Was_" .. k, nil) end
		v.MaterialPattern = Enum.MaterialPattern.Regular
	end
	table.insert(say, v.Name .. " " .. tostring(v.ColorMap) .. " tile " .. v.StudsPerTile .. " " .. v.MaterialPattern.Name)
end
return MODE .. ": " .. table.concat(say, "; ")
