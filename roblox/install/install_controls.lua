-- Elysium: Controls installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[ControlsInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.ControlsData', class = 'ModuleScript', source = [=[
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
local REGROW = cfg(function() return SPELLS.Input.Mend.Key end, K.G)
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
		{ text = "Mend (heal you or the ally you face)", kb = { spellKey("Mend") or "=X" } },
		{ text = "Aegis (shield)", kb = { spellKey("Aegis") or "=V" } },
		{ text = "Mend, regrow hurt limbs", kb = { REGROW }, pad = { REGROW_PAD } },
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
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.ControlsSheet', class = 'LocalScript', source = [=[
-- Purpose: the controls sheet: a small panel (F1) listing everything you can do, with the keys printed on your own keyboard.
-- Dependencies: ElysiumUI (design system), ControlsData (the one list of controls).
-- Public: none. L or F1 shows or hides it; Esc closes it. It does not block play, so it can stay open while you try things.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local CONTROLS = require(ReplicatedStorage:WaitForChild("ControlsData"))
local C = UI.Color

local COLUMN_W = 400
local KEYS_W = 118
local ROW_H = 22
-- which groups stand in which column (by name, in ControlsData order otherwise)
local LEFT = { Moving = true, Fighting = true, Magic = true }

local root, gui = UI.screen("ElysiumControls", 45)
gui.Enabled = false

local panel = UI.panel({ Name = "ControlsSheet", Visible = false, AutomaticSize = Enum.AutomaticSize.Y, Parent = root }, { plate = true })
local dock = UI.dock(panel, "left", COLUMN_W * 2 + 64, 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
UI.padding(panel, UI.Space.l, UI.Space.xl)
UI.list(panel, 6)
UI.topRule(panel)

local header = UI.new("Frame", { LayoutOrder = 1, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), Parent = panel })
UI.text("WindowTitle", "Controls", { Size = UDim2.new(0.6, 0, 1, 0), Parent = header })
local layoutNote = UI.text("Caption", "", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.fromScale(1, 0),
	Size = UDim2.new(0.4, 0, 1, 0),
	TextXAlignment = Enum.TextXAlignment.Right,
	Parent = header,
})

local columns = UI.new("Frame", { LayoutOrder = 2, BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0), Parent = panel })
UI.list(columns, UI.Space.xl, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

local function column(order: number): Frame
	local col = UI.new("Frame", { LayoutOrder = order, BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromOffset(COLUMN_W, 0), Parent = columns })
	UI.list(col, 3)
	return col
end
local cols = { column(1), column(2) }

UI.text("Caption", "L or F1 hides this list · Esc closes it", { LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 18), TextColor3 = C.InkFaint, Parent = panel })

local function row(parent: Frame, order: number, caps: { string }, text: string)
	local r = UI.new("Frame", { LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, ROW_H), Parent = parent })
	local keys = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(KEYS_W, ROW_H), Parent = r })
	UI.list(keys, 3, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	for i, k in ipairs(caps) do UI.keycap(k, { LayoutOrder = i, Parent = keys }) end
	UI.text("Small", text, {
		Position = UDim2.fromOffset(KEYS_W + 8, 0),
		Size = UDim2.new(1, -KEYS_W - 8, 1, 0),
		TextColor3 = C.Ink,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = r,
	})
end

-- built when opened and when the input changes (keyboard or gamepad), never per frame
local function build()
	for _, col in ipairs(cols) do
		for _, ch in ipairs(col:GetChildren()) do
			if ch:IsA("GuiObject") then ch:Destroy() end
		end
	end
	local mode = UI.isGamepad() and "gamepad" or "keyboard"
	local order = { 0, 0 }
	for _, g in ipairs(CONTROLS.Groups) do
		local c = LEFT[g.name] and 1 or 2
		local shown = {}
		for _, e in ipairs(g) do
			local caps = CONTROLS.keys(e, mode)
			if #caps > 0 then table.insert(shown, { caps, e.text }) end
		end
		if #shown > 0 then
			order[c] += 1
			UI.text("Eyebrow", g.name, { LayoutOrder = order[c], Size = UDim2.new(1, 0, 0, 22), Parent = cols[c] })
			for _, s in ipairs(shown) do
				order[c] += 1
				row(cols[c], order[c], s[1], s[2])
			end
		end
	end
	-- say which layout the keys are shown for, so an AZERTY player can trust the caps
	local ok, a = pcall(UserInputService.GetStringForKeyCode, UserInputService, Enum.KeyCode.Q)
	layoutNote.Text = UI.styleText("Caption", mode == "gamepad" and "Gamepad" or ((ok and a == "A") and "Keys for AZERTY" or "Keys as printed"))
end

local open = false
local function setOpen(on: boolean)
	if on == open then return end
	open = on
	if on then
		build()
		gui.Enabled = true
		dock.show()
	else
		dock.hide()
		task.delay(UI.dur(UI.Motion.Panel), function()
			if not open then gui.Enabled = false end
		end)
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if UserInputService:GetFocusedTextBox() then return end
	if input.KeyCode == CONTROLS.SheetKey or (not processed and UI.keyIs(input, CONTROLS.SheetLetter)) then
		setOpen(not open)
	elseif open and input.KeyCode == Enum.KeyCode.Escape then
		setOpen(false)
	end
end)

UI.InputModeChanged:Connect(function()
	if open then build() end
end)

-- other scripts (the pause menu) can open it
local hook = Instance.new("BindableEvent")
hook.Name = "ToggleControls"
hook.Parent = script
hook.Event:Connect(function() setOpen(not open) end)
]=] })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.EquipmentClient', hunks = { { [=[
	OpenKey = "C", -- printed letter]=], [=[
	OpenKey = "P", -- printed letter ([ElysiumControls] C is slide)]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.MountClient', hunks = { { [=[
	if input.KeyCode == Enum.KeyCode.G then
		remote:FireServer("Summon")]=], [=[
	if input.KeyCode == Enum.KeyCode.N then -- [ElysiumControls] G is the Mend spell
		remote:FireServer("Summon")]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Skills.SkillConfig', hunks = { { [=[
		name = "Ember Bolt", key = "Z", kind = "damage",]=], [=[
		-- [ElysiumControls] by position: the key left of X on every layout (W on AZERTY, Z on QWERTY);
		-- a printed "Z" is the forward key on AZERTY
		name = "Ember Bolt", key = "Z", keyCode = Enum.KeyCode.Z, kind = "damage",]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.SkillsClient', hunks = { { [=[
local K = D.K
]=], [=[
local K = D.K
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
]=] }, { [=[
	UI.text("Caption", sp.key .. "  " .. sp.name,]=], [=[
	UI.text("Caption", spellKeyText(sp) .. "  " .. sp.name,]=] }, { [=[
		table.insert(t, ("[%s] %s: %d mana, %.1f s. %s"):format(sp.key, sp.name,]=], [=[
		table.insert(t, ("[%s] %s: %d mana, %.1f s. %s"):format(spellKeyText(sp), sp.name,]=] }, { [=[
		if UI.keyIs(input, K.Spells[id].key) then cast(id) return end]=], [=[
		if spellKeyIs(input, K.Spells[id]) then cast(id) return end]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.HUDClient', hunks = { { [=[
for i, h in ipairs({
	{ "LMB", "Combo" }, { "R", "Heavy" }, { "RMB", "Feint" }, { "F", "Block · Parry" },
	{ "Q", "Dash" }, { "Ctrl", "Sprint" }, { "B", "Inventory" }, { "M", "Menu" }, { "H", "Hide hints" },
}) do]=], [=[
-- [ElysiumControls] from the one list of controls, with the keys printed on this keyboard
for i, h in ipairs(require(ReplicatedStorage:WaitForChild("ControlsData")).hud()) do]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.MenuClient', hunks = { { [=[
			{ { "Q" }, "Dash in the direction you move" },
			{ { "W", "W" }, "Sprint (or Left Ctrl)" },]=], [=[
			-- [ElysiumControls] position keys shown as printed on this keyboard (Q is A on AZERTY)
			{ { CONTROLS_LABEL(Enum.KeyCode.Q) }, "Dash in the direction you move" },
			{ { CONTROLS_LABEL(Enum.KeyCode.W), CONTROLS_LABEL(Enum.KeyCode.W) }, "Sprint (or Left Ctrl)" },]=] }, { [=[
			{ { "M" }, "This menu" },
		}
	end]=], [=[
			{ { "M" }, "This menu" },
			{ { "F1" }, "Every control, on one sheet" },
		}
	end]=] }, { [=[
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
]=], [=[
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local CONTROLS_LABEL = require(ReplicatedStorage:WaitForChild("ControlsData")).label -- [ElysiumControls]
]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("ControlsInstallBackup") or Instance.new("Folder")
backup.Name = "ControlsInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("ControlsInstallReport") or Instance.new("StringValue")
rv.Name = "ControlsInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[ControlsInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

