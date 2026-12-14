-- Design system, last pieces: the equipment and recipe-book menus dock to the
-- left edge, and combat tell colours come from the Theme hues. Edits the live
-- scripts in place, so other work in them is kept. Run once in the Studio
-- command bar in edit mode. Safe to run again. Report: ServerStorage.DesignFinishReport.
local SPS = game:GetService("StarterPlayer").StarterPlayerScripts
local log = {}
local function patch(script, mark, find, put)
	if not script then table.insert(log, "MISSING script") return end
	local src = script.Source
	if string.find(src, mark, 1, true) then table.insert(log, "already installed  " .. script.Name) return end
	local a, b = string.find(src, find, 1, true)
	if not a or string.find(src, find, b + 1, true) then table.insert(log, "ANCHOR NOT FOUND, skipped  " .. script.Name) return end
	script.Source = string.sub(src, 1, a - 1) .. put .. string.sub(src, b + 1)
	table.insert(log, "wrote  " .. script.Name)
end
patch(SPS:FindFirstChild("EquipmentClient"), "docked to the left edge", "\tName = \"Equipment\",\n\tAnchorPoint = Vector2.new(0.5, 0.5),\n\tPosition = UDim2.fromScale(0.5, 0.5),\n", "\tName = \"Equipment\",\n\t-- docked to the left edge like every other menu; the world stays visible beside it\n\tAnchorPoint = Vector2.new(0, 0.5),\n\tPosition = UDim2.new(0, UI.Size.HudMargin, 0.5, 0),\n")
patch(SPS:FindFirstChild("CraftBookClient"), "docked to the left edge", "local win = UI.panel({ Name = \"RecipeBook\", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size", "-- docked to the left edge like every other menu; the world stays visible beside it\nlocal win = UI.panel({ Name = \"RecipeBook\", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, UI.Size.HudMargin, 0.5, 0), Size")
patch(game:GetService("ServerScriptService"):FindFirstChild("CombatServer"), "Light = ACFG.Hue.ink", "local COLORS = {\n\tLight = Color3.fromRGB(255, 220, 60),\n\tHeavy = Color3.fromRGB(255, 60, 40),\n\tBlock = Color3.fromRGB(80, 150, 255),\n\tParry = Color3.fromRGB(255, 255, 255),\n\tStunned = Color3.fromRGB(170, 80, 255),\n\tDowned = Color3.fromRGB(40, 40, 40),\n\tDodge = Color3.fromRGB(120, 255, 160),\n}\n", "-- Tell colours from the design system: force is pale, a heavy is a warning.\nlocal COLORS = {\n\tLight = ACFG.Hue.ink,\n\tHeavy = ACFG.Hue.alarm,\n\tBlock = ACFG.Hue.inkSoft,\n\tParry = ACFG.Hue.ink,\n\tStunned = ACFG.Hue.wineSoft,\n\tDowned = ACFG.Hue.bg,\n\tDodge = ACFG.Hue.inkFaint,\n}\n")
local report = game:GetService("ServerStorage"):FindFirstChild("DesignFinishReport") or Instance.new("StringValue")
report.Name = "DesignFinishReport"
report.Value = table.concat(log, " | ")
report.Parent = game:GetService("ServerStorage")
