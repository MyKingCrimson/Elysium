"""Controls pass (Dec 15): key clashes fixed and the F1 controls sheet. Same format as roblox/loot/patches.py."""
MARKER = "[ElysiumControls]"
NAME = "Controls"
OUT = "install_controls.lua"

PATCHES = [
	("StarterPlayer.StarterPlayerScripts.EquipmentClient", [
("""	OpenKey = "C", -- printed letter""",
"""	OpenKey = "P", -- printed letter ([ElysiumControls] C is slide)"""),
	]),
	("StarterPlayer.StarterPlayerScripts.MountClient", [
("""	if input.KeyCode == Enum.KeyCode.G then
		remote:FireServer("Summon")""",
"""	if input.KeyCode == Enum.KeyCode.N then -- [ElysiumControls] G is the Mend spell
		remote:FireServer("Summon")"""),
	]),
	("ReplicatedStorage.Skills.SkillConfig", [
("""		name = "Ember Bolt", key = "Z", kind = "damage",""",
"""		-- [ElysiumControls] by position: the key left of X on every layout (W on AZERTY, Z on QWERTY);
		-- a printed "Z" is the forward key on AZERTY
		name = "Ember Bolt", key = "Z", keyCode = Enum.KeyCode.Z, kind = "damage","""),
	]),
	("StarterPlayer.StarterPlayerScripts.SkillsClient", [
("""local K = D.K
""",
"""local K = D.K
-- [ElysiumControls] a spell's key: by position (keyCode) when it has one, else by printed letter
local function spellKeyText(sp)
	if sp.keyCode then
		local ok, s = pcall(UserInputService.GetStringForKeyCode, UserInputService, sp.keyCode)
		if ok and type(s) == "string" and s ~= "" then return string.upper(s) end
	end
	return sp.key
end
local function spellKeyIs(input, sp)
	if sp.keyCode then return input.KeyCode == sp.keyCode end
	return UI.keyIs(input, sp.key)
end
"""),
("""	UI.text("Caption", sp.key .. "  " .. sp.name,""",
"""	UI.text("Caption", spellKeyText(sp) .. "  " .. sp.name,"""),
("""		table.insert(t, ("[%s] %s: %d mana, %.1f s. %s"):format(sp.key, sp.name,""",
"""		table.insert(t, ("[%s] %s: %d mana, %.1f s. %s"):format(spellKeyText(sp), sp.name,"""),
("""		if UI.keyIs(input, K.Spells[id].key) then cast(id) return end""",
"""		if spellKeyIs(input, K.Spells[id]) then cast(id) return end"""),
	]),
	("StarterPlayer.StarterPlayerScripts.HUDClient", [
("""for i, h in ipairs({
	{ "LMB", "Combo" }, { "R", "Heavy" }, { "RMB", "Feint" }, { "F", "Block · Parry" },
	{ "Q", "Dash" }, { "Ctrl", "Sprint" }, { "B", "Inventory" }, { "M", "Menu" }, { "H", "Hide hints" },
}) do""",
"""-- [ElysiumControls] from the one list of controls, with the keys printed on this keyboard
for i, h in ipairs(require(ReplicatedStorage:WaitForChild("ControlsData")).hud()) do"""),
	]),
	("StarterPlayer.StarterPlayerScripts.MenuClient", [
("""			{ { "Q" }, "Dash in the direction you move" },
			{ { "W", "W" }, "Sprint (or Left Ctrl)" },""",
"""			-- [ElysiumControls] position keys shown as printed on this keyboard (Q is A on AZERTY)
			{ { CONTROLS_LABEL(Enum.KeyCode.Q) }, "Dash in the direction you move" },
			{ { CONTROLS_LABEL(Enum.KeyCode.W), CONTROLS_LABEL(Enum.KeyCode.W) }, "Sprint (or Left Ctrl)" },"""),
("""			{ { "M" }, "This menu" },
		}
	end""",
"""			{ { "M" }, "This menu" },
			{ { "F1" }, "Every control, on one sheet" },
		}
	end"""),
("""local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
""",
"""local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local CONTROLS_LABEL = require(ReplicatedStorage:WaitForChild("ControlsData")).label -- [ElysiumControls]
"""),
	]),
]

NEW = [
	("ReplicatedStorage.ControlsData", "ModuleScript", "roblox/src/shared/ControlsData.lua"),
	("StarterPlayer.StarterPlayerScripts.ControlsSheet", "LocalScript", "roblox/src/client/ControlsSheet.client.lua"),
]
