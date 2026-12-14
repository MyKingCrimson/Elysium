-- Adds a Graphics choice to the Settings menu. It sets the player's Quality
-- attribute, which QualityService follows. Edits MenuClient in place. Run once
-- in the Studio command bar in edit mode. Safe to run again.
local s = game:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("MenuClient")
local result
local find, put = "\tend, { LayoutOrder = 12, Parent = side })\n\tspacer(20, 6)\n", "\tend, { LayoutOrder = 12, Parent = side })\n\t-- QualityService follows the player's Quality attribute (0 lowest to 3 high, names as in QualityConfig.Levels)\n\tlocal quality = player:GetAttribute(\"Quality\")\n\tUI.choice(\"Graphics\", { { \"Lowest\", 0 }, { \"Low\", 1 }, { \"Medium\", 2 }, { \"High\", 3 } }, typeof(quality) == \"number\" and quality or 3, function(v)\n\t\tplayer:SetAttribute(\"Quality\", v)\n\tend, { LayoutOrder = 13, Parent = side })\n\tspacer(20, 6)\n"
if not s then result = "MISSING MenuClient"
elseif string.find(s.Source, 'UI.choice("Graphics"', 1, true) then result = "already installed  MenuClient"
else
	local a, b = string.find(s.Source, find, 1, true)
	if not a or string.find(s.Source, find, b + 1, true) then result = "ANCHOR NOT FOUND, skipped  MenuClient"
	else s.Source = string.sub(s.Source, 1, a - 1) .. put .. string.sub(s.Source, b + 1) result = "wrote  MenuClient" end
end
local report = game:GetService("ServerStorage"):FindFirstChild("GraphicsSettingReport") or Instance.new("StringValue")
report.Name = "GraphicsSettingReport"
report.Value = result
report.Parent = game:GetService("ServerStorage")
