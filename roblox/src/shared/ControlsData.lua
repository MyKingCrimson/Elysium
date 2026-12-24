-- Purpose: the one list of every control in the game, for the controls sheet (F1), the HUD hints and the pause menu.
-- Dependencies: Parkour, TraverseData, SpellData, Skills.SkillConfig (their key fields are read, not copied), UserInputService.
-- Public: ControlsData.Groups, .label(bind), .keys(entry, mode), .hud(), .rows(mode), .SheetKey, .SheetLetter.

-- A keyboard bind is one of:
--   an Enum.KeyCode  a key by POSITION (Roblox key codes follow QWERTY positions); shown
--                    with the letter printed on the player's own keyboard, so on AZERTY
--                    KeyCode.Q shows "A" and KeyCode.W shows "Z"
--   "=X"             a key by its PRINTED letter (scripts that use UI.keyIs), shown as X
--   any other text   a fixed label ("LMB", "Hold", "Sprint at a low edge")
-- Keep these in step with the scripts that bind the keys; where a system keeps its key
-- in config (Parkour, TraverseData, SpellData, SkillConfig), it is read from there.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local function try(name: string)
	local m = ReplicatedStorage:FindFirstChild(name, true)
	if not (m and m:IsA("ModuleScript")) then return nil end
	local ok, res = pcall(require, m)
	return ok and res or nil
end
local PARKOUR = try("Parkour")
local TRAVERSE = try("TraverseData")
local SPELLS = try("SpellData")
local SKILLS = try("SkillConfig")

local K = Enum.KeyCode
local function cfg(get: () -> any, default: any): any
	local ok, v = pcall(get)
	return (ok and v ~= nil) and v or default
end

local SLIDE = cfg(function() return PARKOUR.Config.Slide.Key end, K.C)
local HOOK = cfg(function() return TRAVERSE.Grapple.Key end, K.Y)
local HOOK_PAD = cfg(function() return TRAVERSE.Grapple.Pad end, K.DPadUp)
local DROP = cfg(function() return TRAVERSE.Pole.DropKey end, K.C)
local REGROW = cfg(function() return SPELLS.Input.Mend.Key end, K.X)
local REGROW_PAD = cfg(function() return SPELLS.Input.Mend.Pad end, K.ButtonR3)

-- a SkillConfig spell's key: keyCode (by position) wins over key (printed letter)
local function spellKey(id: string): any
	local sp = cfg(function() return SKILLS.Spells[id] end, nil)
	if not sp then return nil end
	return sp.keyCode or ("=" .. tostring(sp.key))
end

local ControlsData = {}
-- L by its printed letter, and F1 (Studio keeps F1 for its own help while testing)
ControlsData.SheetKey = K.F1
ControlsData.SheetLetter = "L"

local NAMES = {
	[K.Space] = "Space", [K.LeftControl] = "Ctrl", [K.LeftShift] = "Shift", [K.Escape] = "Esc",
	[K.F1] = "F1", [K.F2] = "F2", [K.Tab] = "Tab", [K.Return] = "Enter",
	[K.ButtonA] = "A", [K.ButtonB] = "B", [K.ButtonX] = "X", [K.ButtonY] = "Y",
	[K.ButtonL1] = "LB", [K.ButtonR1] = "RB", [K.ButtonL2] = "LT", [K.ButtonR2] = "RT",
	[K.ButtonL3] = "L3", [K.ButtonR3] = "R3", [K.ButtonSelect] = "View",
	[K.DPadUp] = "▲", [K.DPadDown] = "▼", [K.DPadLeft] = "◀", [K.DPadRight] = "▶",
}

-- The text on a key cap for one bind, on this player's keyboard layout.
function ControlsData.label(bind: any): string
	if typeof(bind) == "EnumItem" then
		if NAMES[bind] then return NAMES[bind] end
		local ok, printed = pcall(UserInputService.GetStringForKeyCode, UserInputService, bind)
		if ok and type(printed) == "string" and printed ~= "" then return string.upper(printed) end
		return bind.Name
	end
	local s = tostring(bind)
	if string.sub(s, 1, 1) == "=" then return string.sub(s, 2) end
	return s
end

-- Every control, by group. kb and pad are lists of binds (shown side by side).
-- pad = nil: no gamepad control yet.
ControlsData.Groups = {
	{
		name = "Moving",
		{ text = "Move", kb = { K.W, K.A, K.S, K.D }, pad = { "Left stick" } },
		{ text = "Jump; again in the air for an air dash", kb = { K.Space }, pad = { K.ButtonA } },
		{ text = "Sprint (or tap forward twice)", kb = { K.LeftControl }, pad = { K.ButtonL3 }, hud = "Sprint" },
		{ text = "Slide while running", kb = { SLIDE }, pad = { K.ButtonB } },
		{ text = "Vault: sprint at a low edge", kb = { "Sprint" }, pad = { "Sprint" } },
		{ text = "Wall run or climb: run along or into a wall; jump kicks off", kb = { "Run" }, pad = { "Run" } },
	},
	{
		name = "Fighting",
		{ text = "Light combo", kb = { "LMB" }, pad = { K.ButtonR1 }, hud = "Combo" },
		{ text = "Heavy attack (hold to charge)", kb = { K.R }, pad = { K.ButtonR2 }, hud = "Heavy" },
		{ text = "Feint, early in a wind-up", kb = { "RMB" }, pad = { K.ButtonL2 }, hud = "Feint" },
		{ text = "Block; tap just before a hit to parry", kb = { K.F }, pad = { K.ButtonL1 }, hud = "Block · Parry" },
		{ text = "Dash in the direction you move", kb = { K.Q }, pad = { K.ButtonB }, hud = "Dash" },
		{ text = "Weapon skill", kb = { K.T } },
		{ text = "Hotbar; the held weapon's key again holsters", kb = { "1–9" }, pad = { K.DPadLeft, K.DPadRight } },
	},
	{
		name = "Magic",
		{ text = "Ember Bolt", kb = { spellKey("EmberBolt") or K.Z } },
		{ text = "Mend: close wounds and set broken limbs (you or the ally you face)", kb = { REGROW }, pad = { REGROW_PAD } },
		{ text = "Aegis (shield)", kb = { spellKey("Aegis") or "=V" } },
	},
	{
		name = "Swing and hook",
		{ text = "Grappling hook: hold to swing, tap to zip", kb = { HOOK }, pad = { HOOK_PAD } },
		{ text = "Swing bars catch you as you fall; let go of a bar", kb = { DROP }, pad = { K.ButtonB } },
		{ text = "Climb onto the bar from a hang", kb = { K.Space }, pad = { K.ButtonA } },
	},
	{
		name = "Riding",
		{ text = "Call your horse", kb = { K.N } },
		{ text = "Gallop on or off", kb = { K.LeftControl }, pad = { K.ButtonL3 } },
		{ text = "Charge", kb = { K.F }, pad = { K.ButtonR3 } },
		{ text = "Jump", kb = { K.Space }, pad = { K.ButtonA } },
		{ text = "Rein back (at a standstill)", kb = { K.C } },
		{ text = "Get off", kb = { K.X }, pad = { K.ButtonB } },
	},
	{ -- [ElysiumShips]
		name = "At the wheel",
		{ text = "More sail, less sail", kb = { K.W, K.S }, pad = { K.DPadUp, K.DPadDown } },
		{ text = "Turn the wheel", kb = { K.A, K.D }, pad = { "Left stick" } },
		{ text = "Look: the side you look at is the side that fires", kb = { "Mouse" }, pad = { "Right stick" } },
		{ text = "Aim closer; fire", kb = { "RMB", "LMB" }, pad = { K.ButtonL2, K.ButtonR2 } },
		{ text = "Fire oil bolts", kb = { K.R }, pad = { K.ButtonR1 } },
		{ text = "Brace the crew against bolts and waves", kb = { K.F }, pad = { K.ButtonL1 } },
		{ text = "Throw the lines at a crippled ship", kb = { K.E }, pad = { K.ButtonX } },
		{ text = "Leave the wheel", kb = { K.X }, pad = { K.ButtonB } },
		{ text = "The ship's book: crew, hold, parts, log", kb = { K.C }, pad = { K.ButtonY } },
		{ text = "Hands to repairs, or back", kb = { K.T }, pad = { K.DPadLeft } },
		{ text = "Light the lantern, or put it out", kb = { K.L }, pad = { K.DPadRight } },
	},
	{ -- [ElysiumShips]
		name = "At a post on a ship",
		{ text = "Take the post you stand at, or ask to sign on", kb = { K.E }, pad = { K.ButtonX } },
		{ text = "The work: loose, haul, strike, throw, call it out", kb = { "LMB" }, pad = { K.ButtonR2 } },
		{ text = "Oil bolts at the bows; cut the harpoon's line", kb = { K.R }, pad = { K.ButtonR1 } },
		{ text = "Look along the bows", kb = { "Mouse" }, pad = { "Right stick" } },
		{ text = "Leave the post", kb = { K.X }, pad = { K.ButtonB } },
		{ text = "Captain: take somebody on, or not", kb = { K.Y, K.N }, pad = { "In the ship's book" } },
	},
	{
		name = "World",
		{ text = "Use, talk, search a sack", kb = { K.E }, pad = { K.ButtonX } },
		{ text = "Drop: drag an item out of the inventory", kb = { "Drag" }, pad = { "Drop button" } },
		{ text = "Raise or lower a visor", kb = { "^" } },
	},
	{
		name = "Menus",
		{ text = "Inventory", kb = { "=B", "=I" }, pad = { K.ButtonY }, hud = true },
		{ text = "Equipment and body", kb = { "=P" }, pad = { K.ButtonSelect } },
		{ text = "Fighting styles", kb = { "=K" } },
		{ text = "Skills", kb = { "=J" } },
		{ text = "Journal: quests and standing", kb = { "=O" }, pad = { "Menu, then Journal" } }, -- [ElysiumLore]
		{ text = "Menu", kb = { "=M" }, pad = { K.DPadDown }, hud = true },
		{ text = "This list of controls", kb = { "=L", K.F1 }, hud = "Controls" },
		{ text = "Show or hide these hints", kb = { K.H }, hud = "Hide hints" },
	},
}

-- The key caps for one entry: "keyboard" or "gamepad".
function ControlsData.keys(entry, mode: string): { string }
	local list = mode == "gamepad" and entry.pad or entry.kb
	local out = {}
	for i, b in ipairs(list or {}) do out[i] = ControlsData.label(b) end
	return out
end

-- The short list in the HUD's corner: { key text, caption }.
function ControlsData.hud(): { { string } }
	local out = {}
	for _, g in ipairs(ControlsData.Groups) do
		for _, e in ipairs(g) do
			if e.hud then
				local caption = type(e.hud) == "string" and e.hud or e.text
				table.insert(out, { ControlsData.keys(e, "keyboard")[1], caption })
			end
		end
	end
	return out
end

-- Rows for a plain list (the pause menu): { { key caps }, text }, entries without a bind in this mode left out.
function ControlsData.rows(mode: string): { any }
	local out = {}
	for _, g in ipairs(ControlsData.Groups) do
		for _, e in ipairs(g) do
			local caps = ControlsData.keys(e, mode)
			if #caps > 0 then table.insert(out, { caps, e.text }) end
		end
	end
	return out
end

return ControlsData
