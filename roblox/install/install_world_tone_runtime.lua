-- Makes world content that is built while the game runs take world tone A:
-- mine parts (CraftWorld) and grass flowers (GrassSystem). Edits the live
-- scripts in place, so other work in them is kept. Run once in the Studio
-- command bar in edit mode. Safe to run again. Report: ServerStorage.WorldToneReport.
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local log = {}
local function patch(script, edits)
	if not script then table.insert(log, "MISSING script") return end
	local src = script.Source
	if string.find(src, "Theme.worldTone", 1, true) then table.insert(log, "already installed  " .. script.Name) return end
	for _, e in edits do
		local a, b = string.find(src, e[1], 1, true)
		if not a or string.find(src, e[1], b + 1, true) then table.insert(log, "ANCHOR NOT FOUND, skipped  " .. script.Name) return end
		src = string.sub(src, 1, a - 1) .. e[2] .. string.sub(src, b + 1)
	end
	script.Source = src
	table.insert(log, "wrote  " .. script.Name)
end
local theme = RS:FindFirstChild("ElysiumTheme")
if not theme or not string.find(theme.Source, "function UI.worldTone", 1, true) then
	table.insert(log, "stopped: ElysiumTheme has no worldTone")
else
	patch(game:GetService("ServerScriptService"):FindFirstChild("CraftWorld"), {
		{ "\tend\n\tp.Parent = props.Parent\n", "\tend\n\t-- Built at run time, so it takes the world tone here (lights stay as they are).\n\tif p.Material ~= Enum.Material.Neon then p.Color = Theme.worldTone(p.Color) end\n\tp.Parent = props.Parent\n" },
	})
	patch(RS:FindFirstChild("GrassSystem"), {
		{ "local ReplicatedStorage = game:GetService(\"ReplicatedStorage\")\n", "local ReplicatedStorage = game:GetService(\"ReplicatedStorage\")\nlocal Theme = require(ReplicatedStorage:WaitForChild(\"ElysiumTheme\"))\n" },
		{ "local flowerColor = CFG.FlowerColors[rng:NextInteger(1, #CFG.FlowerColors)]\n", "local flowerColor = Theme.worldTone(CFG.FlowerColors[rng:NextInteger(1, #CFG.FlowerColors)])\n" },
	})
end
local report = SS:FindFirstChild("WorldToneReport") or Instance.new("StringValue")
report.Name = "WorldToneReport"
report.Value = table.concat(log, " | ")
report.Parent = SS
