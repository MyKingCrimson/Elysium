#!/usr/bin/env python3
"""Builds install_equipment.lua: the Studio command-bar installer for race
bodies, the equipment menu and the body / X-ray menu.

    python3 roblox/install/build_install_equipment.py               # write the installer
    python3 roblox/install/build_install_equipment.py --apply-repo  # also patch the repo copies

The installer puts the new modules in place and patches six existing scripts
in place (each patch is skipped when its marker is already there), so it is
safe to run twice and keeps edits other threads made to those scripts.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "src")
OUT = os.path.join(HERE, "install_equipment.lua")

# (studio parent, name, class, repo path)
MODULES = [
    ("ReplicatedStorage", "EquipmentData", "ModuleScript", "shared/EquipmentData.lua"),
    ("ReplicatedStorage", "RaceBodies", "ModuleScript", "shared/RaceBodies.lua"),
    ("ReplicatedStorage", "BodyData", "ModuleScript", "shared/BodyData.lua"),
    ("ReplicatedStorage", "ArmorVisuals", "ModuleScript", "shared/ArmorVisuals.lua"),
    ("ReplicatedStorage", "CharacterPreview", "ModuleScript", "shared/CharacterPreview.lua"),
    ("ServerScriptService", "EquipmentService", "ModuleScript", "server/EquipmentService.lua"),
    ("StarterPlayerScripts", "EquipmentClient", "LocalScript", "client/EquipmentClient.client.lua"),
]

TAG = "[ElysiumEquip]"

# (studio parent, script name, repo path, label, marker, anchor, replacement, mode)
# replacement replaces the anchor; mode "all" replaces every occurrence.
P = []


def patch(parent, name, path, label, marker, anchor, replacement, mode="first"):
    P.append((parent, name, path, label, marker, anchor, replacement, mode))


# --- ItemData: armor lives in EquipmentData --------------------------------
patch("ReplicatedStorage", "ItemData", "shared/ItemData.lua", "ItemData: armor items",
      TAG + " armor",
      "-- What a new Ringbearer starts with.",
      """-- """ + TAG + """ armor, rings and accessories are defined in EquipmentData
do
	local ok, EQ = pcall(function() return require(script.Parent:WaitForChild("EquipmentData", 10)) end)
	if ok and EQ then
		for id, def in pairs(EQ.Items) do
			if not def.locked then Items[id] = def end
		end
	end
end

-- What a new Ringbearer starts with.""")
patch("ReplicatedStorage", "ItemData", "shared/ItemData.lua", "ItemData: sort order",
      "armor = 2, ring = 3",
      "KindOrder = { weapon = 1, consumable = 2, bag = 3, material = 4, currency = 5 },",
      "KindOrder = { weapon = 1, armor = 2, ring = 3, accessory = 4, consumable = 5, bag = 6, material = 7, currency = 8 },")

# --- ElysiumUI: drawn icons for armor, rings and accessories ----------------
ICONS = """	elseif shape == "ring" then
		local band = part(Vector2.new(0.5, 0.56), Vector2.new(0.46, 0.46), c, 0, 99)
		band.BackgroundTransparency = 1
		UI.new("UIAspectRatioConstraint", { Parent = band })
		UI.stroke(band, c, 4)
		local gem = part(Vector2.new(0.5, 0.3), Vector2.new(0.16, 0.16), def.look and def.look.gem or UI.Color.AccentHi, 45)
		UI.new("UIAspectRatioConstraint", { Parent = gem })
	elseif shape == "cloak" then
		part(Vector2.new(0.5, 0.58), Vector2.new(0.5, 0.58), c, 0, 6)
		part(Vector2.new(0.5, 0.3), Vector2.new(0.62, 0.12), c, 0, 4)
		part(Vector2.new(0.5, 0.3), Vector2.new(0.09, 0.09), (def.look and def.look.trim) or UI.Color.Accent, 45)
	elseif shape == "pendant" then
		part(Vector2.new(0.41, 0.36), Vector2.new(0.03, 0.34), UI.Color.Muted, 28)
		part(Vector2.new(0.59, 0.36), Vector2.new(0.03, 0.34), UI.Color.Muted, -28)
		local gem = part(Vector2.new(0.5, 0.62), Vector2.new(0.2, 0.2), c, 45)
		UI.new("UIAspectRatioConstraint", { Parent = gem })
		UI.stroke(gem, UI.Color.Accent, 1)
	elseif shape == "charm" then
		part(Vector2.new(0.5, 0.32), Vector2.new(0.03, 0.32), UI.Color.Muted)
		part(Vector2.new(0.5, 0.62), Vector2.new(0.13, 0.32), c, 12, 8)
	elseif shape == "armor_helmet" then
		part(Vector2.new(0.5, 0.46), Vector2.new(0.5, 0.42), c, 0, 10)
		part(Vector2.new(0.5, 0.62), Vector2.new(0.6, 0.08), (def.look and def.look.trim) or c, 0, 2)
		part(Vector2.new(0.5, 0.5), Vector2.new(0.3, 0.05), UI.Color.Black)
	elseif shape == "armor_chest" then
		part(Vector2.new(0.5, 0.57), Vector2.new(0.48, 0.52), c, 0, 4)
		part(Vector2.new(0.5, 0.33), Vector2.new(0.72, 0.15), c, 0, 5)
		part(Vector2.new(0.5, 0.29), Vector2.new(0.14, 0.1), UI.Color.Panel2, 0, 3)
		part(Vector2.new(0.5, 0.8), Vector2.new(0.5, 0.06), (def.look and def.look.trim) or c)
	elseif shape == "armor_underarmor" then
		part(Vector2.new(0.5, 0.56), Vector2.new(0.42, 0.5), c, 0, 3)
		part(Vector2.new(0.27, 0.46), Vector2.new(0.12, 0.36), c, 22, 3)
		part(Vector2.new(0.73, 0.46), Vector2.new(0.12, 0.36), c, -22, 3)
	elseif shape == "armor_belt" then
		part(Vector2.new(0.5, 0.5), Vector2.new(0.74, 0.14), c, 0, 2)
		local buckle = part(Vector2.new(0.5, 0.5), Vector2.new(0.16, 0.22), UI.Color.Panel2, 0, 2)
		UI.stroke(buckle, (def.look and def.look.trim) or UI.Color.Accent, 2)
	elseif shape == "armor_gloves" then
		part(Vector2.new(0.5, 0.52), Vector2.new(0.32, 0.3), c, 0, 4)
		for i = 0, 3 do part(Vector2.new(0.39 + i * 0.075, 0.33), Vector2.new(0.055, 0.16), c, 0, 3) end
		part(Vector2.new(0.3, 0.5), Vector2.new(0.08, 0.16), c, -30, 3)
		part(Vector2.new(0.5, 0.74), Vector2.new(0.38, 0.12), (def.look and def.look.trim) or c, 0, 2)
	elseif shape == "armor_pants" then
		part(Vector2.new(0.5, 0.28), Vector2.new(0.46, 0.12), (def.look and def.look.trim) or c, 0, 2)
		part(Vector2.new(0.4, 0.58), Vector2.new(0.19, 0.5), c, 4, 2)
		part(Vector2.new(0.6, 0.58), Vector2.new(0.19, 0.5), c, -4, 2)
	elseif shape == "armor_boots" then
		part(Vector2.new(0.44, 0.42), Vector2.new(0.22, 0.42), c, 0, 2)
		part(Vector2.new(0.52, 0.68), Vector2.new(0.42, 0.16), c, 0, 4)
		part(Vector2.new(0.44, 0.24), Vector2.new(0.26, 0.06), (def.look and def.look.trim) or c)
	elseif shape == "loaf" then"""
patch("ReplicatedStorage", "ElysiumUI", "shared/ElysiumUI.lua", "ElysiumUI: equipment icons",
      'shape == "armor_helmet"',
      '	elseif shape == "loaf" then',
      ICONS)

# --- GameServer -------------------------------------------------------------
GS = ("ServerScriptService", "GameServer", "server/GameServer.server.lua")
patch(*GS, "GameServer: require EquipmentService", TAG + " race bodies",
      "local DEF = ITEMS.Items\n",
      "local DEF = ITEMS.Items\n-- " + TAG + " race bodies, worn gear and body upgrades\n"
      "local EQUIP = require(game:GetService(\"ServerScriptService\"):WaitForChild(\"EquipmentService\"))\n")
patch(*GS, "GameServer: worn gear weight", "EQUIP.load(c)",
      "\tlocal a = c.attributes or {}\n\tlocal capacity = ITEMS.Carry.Base",
      "\tload += EQUIP.load(c) -- " + TAG + " worn gear\n\tlocal a = c.attributes or {}\n\tlocal capacity = ITEMS.Carry.Base")
patch(*GS, "GameServer: save gear", "EQUIP.packEquipment",
      "deaths = c.deaths, proficiencies = c.proficiencies, attributes = c.attributes,\n",
      "deaths = c.deaths, proficiencies = c.proficiencies, attributes = c.attributes,\n"
      "\t\t\t\tequipment = EQUIP.packEquipment(c), body = c.body or {}, look = EQUIP.packLook(c), -- " + TAG + "\n")
patch(*GS, "GameServer: load gear", "EQUIP.unpackInto",
      "\t\t\t\t\tactive = (c.inv and c.inv.active) or 0,\n\t\t\t\t},\n\t\t\t}\n",
      "\t\t\t\t\tactive = (c.inv and c.inv.active) or 0,\n\t\t\t\t},\n\t\t\t}\n"
      "\t\t\tEQUIP.unpackInto(profile.slots[i], c) -- " + TAG + "\n")
patch(*GS, "GameServer: look from character creation", "action, a, b, cc, dd)",
      "profileRemote.OnServerInvoke = function(player, action, a, b, cc)",
      "profileRemote.OnServerInvoke = function(player, action, a, b, cc, dd)")
patch(*GS, "GameServer: new character gear", "EQUIP.newCharacter",
      "proficiencies = profs, attributes = { Strength = 0, Vigor = 0 }, inv = newInventory(),\n\t\t}\n",
      "proficiencies = profs, attributes = { Strength = 0, Vigor = 0 }, inv = newInventory(),\n\t\t}\n"
      "\t\tEQUIP.newCharacter(entry.data.slots[slot], dd) -- " + TAG + " skin, starter clothes\n")
patch(*GS, "GameServer: spawn on the race body", "EQUIP.spawn(player)",
      "if player.Parent and current(player) then player:LoadCharacter() end",
      "if player.Parent and current(player) then EQUIP.spawn(player) end -- " + TAG + " race body")
patch(*GS, "GameServer: wear from the pack", "EQUIP.handles(def)",
      "\tlocal use = def.use\n\tif not use then",
      "\tif EQUIP.handles(def) then EQUIP.use(player, list, i) return end -- " + TAG + "\n\tlocal use = def.use\n\tif not use then")
patch(*GS, "GameServer: dress the character", "EQUIP.onCharacter",
      "\t\tchar:SetAttribute(\"Race\", c.race)\n\t\tsync(player)\n",
      "\t\tchar:SetAttribute(\"Race\", c.race)\n\t\tsync(player)\n\t\ttask.spawn(EQUIP.onCharacter, player, char) -- " + TAG + "\n")
patch(*GS, "GameServer: start EquipmentService", "EQUIP.init(",
      "local function container(inv, name)",
      "-- " + TAG + " hand the equipment service the profile functions\n"
      "EQUIP.init({ current = current, sync = sync, notify = notify })\n\nlocal function container(inv, name)")

# --- InventoryClient ----------------------------------------------------------
IC = ("StarterPlayerScripts", "InventoryClient", "client/InventoryClient.client.lua")
patch(*IC, "InventoryClient: armor tooltips", TAG + " armor stats",
      "\tlocal stats = weaponStats(def)\n",
      """\tlocal stats = weaponStats(def)
	-- """ + TAG + """ armor stats and hint
	if def.stats and (def.kind == "armor" or def.kind == "ring" or def.kind == "accessory") then
		for _, k in ipairs({ "Armor", "Poise", "Health", "Resolve", "Ward", "Speed" }) do
			local v = def.stats[k]
			if v and v ~= 0 then table.insert(stats, { k, (k == "Speed" and "%+.1f" or "%d"):format(v) }) end
		end
		if def.set then table.insert(stats, { "Set", def.set }) end
		hint = "Right-click to wear  ·  C opens Equipment"
	end
""")
patch(*IC, "InventoryClient: Equipment button", TAG + " Equipment button",
      'UI.text("Label", "Ringbearer  ·  " .. player.DisplayName, {',
      """-- """ + TAG + """ Equipment button: swaps to the equipment screen
UI.button("Equipment", function()
	local s = player:WaitForChild("PlayerScripts"):FindFirstChild("EquipmentClient")
	local hook = s and s:FindFirstChild("ToggleEquipment")
	if hook then hook:Fire() end
end, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -300, 0, 24),
	Size = UDim2.fromOffset(150, 32),
	Parent = panel,
}, "ghost")
UI.text("Label", "Ringbearer  ·  " .. player.DisplayName, {""")

# --- ControlsClient: no attacks from inside the equipment screen ------------
CC = ("StarterPlayerScripts", "ControlsClient", "client/ControlsClient.client.lua")
patch(*CC, "ControlsClient: block combat in the equipment screen", "UI.Overlay.Equipment",
      "if UI.Overlay.Menu or UI.Overlay.Inventory then",
      "if UI.Overlay.Menu or UI.Overlay.Inventory or UI.Overlay.Equipment then", mode="all")
patch(*CC, "ControlsClient: hide touch buttons in the equipment screen", "(UI.Overlay.Inventory or UI.Overlay.Equipment)",
      "root.Visible = not UI.Overlay.Inventory",
      "root.Visible = not (UI.Overlay.Inventory or UI.Overlay.Equipment)")

# --- MenuClient: skin tones and a body preview in character creation ---------
MC = ("StarterPlayerScripts", "MenuClient", "client/MenuClient.client.lua")
patch(*MC, "MenuClient: race preview cleanup", "racePreviewObj -- " + TAG,
      "local function clearSide()\n",
      """local racePreviewObj -- """ + TAG + """ body preview in character creation
local function clearSide()
	if racePreviewObj then racePreviewObj:destroy() racePreviewObj = nil end
	local rp = menu:FindFirstChild("RacePreview")
	if rp then rp:Destroy() end
""")
patch(*MC, "MenuClient: skin picker and body preview", TAG + " skin tone",
      "\tpaint()\n\tspacer(40, 6)\n",
      """	paint()
	-- """ + TAG + """ skin tone and a live preview of the people's body
	local RB = require(ReplicatedStorage:WaitForChild("RaceBodies"))
	local PreviewMod = require(ReplicatedStorage:WaitForChild("CharacterPreview"))
	local skin = 1
	spacer(30, 6)
	UI.text("Label", "Skin", { LayoutOrder = 31, Parent = side })
	local swatchRow = UI.new("Frame", { LayoutOrder = 32, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 38), Parent = side })
	UI.list(swatchRow, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local buildLabel = UI.text("Caption", "", { LayoutOrder = 33, TextColor3 = C.Accent2, Parent = side })
	local box3d = UI.panel({
		Name = "RacePreview",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -700, 0.5, 0),
		Size = UDim2.fromOffset(380, 620),
		Parent = menu,
	})
	UI.text("Caption", "Drag to turn", { Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(200, 14), ZIndex = 3, Parent = box3d })
	racePreviewObj = PreviewMod.new(box3d)
	racePreviewObj:captureWheel(true)
	local rigShown, tries = nil, 0
	local function refreshLook()
		local r = RB.get(chosen)
		if skin > #r.skins then skin = 1 end
		for _, ch in ipairs(swatchRow:GetChildren()) do
			if ch:IsA("GuiObject") then ch:Destroy() end
		end
		for i, s in ipairs(r.skins) do
			local sw = UI.new("TextButton", {
				LayoutOrder = i, AutoButtonColor = false, Text = "", Size = UDim2.fromOffset(34, 34),
				BackgroundColor3 = s.color, BorderSizePixel = 0, Parent = swatchRow,
			})
			UI.corner(sw, 2)
			UI.stroke(sw, i == skin and C.AccentHi or C.Line, i == skin and 2 or 1)
			UI.selectable(sw)
			sw.Activated:Connect(function()
				skin = i
				refreshLook()
			end)
		end
		buildLabel.Text = ("%s  ·  %s  ·  about %.1f m"):format(r.skins[skin].name, r.build, RB.heightStuds(chosen) / 3)
		if not racePreviewObj then return end
		local rigs = ReplicatedStorage:FindFirstChild("RaceBodyRigs")
		local rig = rigs and rigs:FindFirstChild(chosen)
		if rig then
			if rigShown ~= chosen then
				rigShown = chosen
				racePreviewObj:setModel(rig:Clone())
			end
			if racePreviewObj.model then RB.decorate(racePreviewObj.model, chosen, { skin = skin }) end
		elseif tries < 10 then
			-- the server is still building the preview bodies
			tries += 1
			task.delay(1, function() if racePreviewObj then refreshLook() end end)
		end
	end
	local basePaint = paint
	paint = function()
		basePaint()
		refreshLook()
	end
	refreshLook()
	spacer(40, 6)
""")
patch(*MC, "MenuClient: send the skin with Create", "box.Text, chosen, { skin = skin }",
      'ask("Create", slot, box.Text, chosen)',
      'ask("Create", slot, box.Text, chosen, { skin = skin })')


# ---------------------------------------------------------------------------
def long_string(text):
    level = 2
    while ("]" + "=" * level + "]") in text:
        level += 1
    eq = "=" * level
    return "[" + eq + "[" + text + "]" + eq + "]"


def apply_repo():
    for parent, name, path, label, marker, anchor, repl, mode in P:
        fp = os.path.join(SRC, path)
        s = open(fp, encoding="utf-8").read()
        if marker in s:
            print("repo: already there:", label)
            continue
        n = s.count(anchor)
        if n == 0:
            sys.exit("repo: anchor not found for " + label)
        s = s.replace(anchor, repl) if mode == "all" else s.replace(anchor, repl, 1)
        open(fp, "w", encoding="utf-8").write(s)
        print("repo: patched", label)


def build():
    out = []
    out.append("""-- Elysium: Ringbearers — install race bodies, the equipment menu and the body / X-ray menu.
-- Generated by roblox/install/build_install_equipment.py; edit the sources under roblox/src, not this file.
-- Paste into Studio's command bar (View > Command Bar) and press Enter. Run install_ui.lua first.
-- Adds: ReplicatedStorage.EquipmentData, RaceBodies, BodyData, ArmorVisuals, CharacterPreview;
--       ServerScriptService.EquipmentService; StarterPlayerScripts.EquipmentClient.
-- Patches in place (each patch runs once, and is skipped if already there):
--   ItemData, ElysiumUI, GameServer, InventoryClient, ControlsClient, MenuClient.
-- Running it twice is safe. If install_ui.lua is run again later, run this again after it.
local SP = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local parents = { ReplicatedStorage = RS, ServerScriptService = SSS, StarterPlayerScripts = SP }
local function put(parentName, name, class, source)
	local parent = parents[parentName]
	local old = parent:FindFirstChild(name)
	if old then old:Destroy() end
	local s = Instance.new(class)
	s.Name = name
	s.Source = source
	s.Parent = parent
	print(("Elysium Equip: installed %s.%s (%d chars)"):format(parentName, name, #source))
end
local problems = 0
local function patch(parentName, name, label, marker, anchor, replacement, all)
	local obj = parents[parentName]:FindFirstChild(name)
	if not obj then warn("Elysium Equip: " .. parentName .. "." .. name .. " not found (run install_ui.lua first)") problems += 1 return end
	local s = obj.Source
	if s:find(marker, 1, true) then print("Elysium Equip: " .. label .. " already there") return end
	local i, j = s:find(anchor, 1, true)
	if not i then warn("Elysium Equip: could not place " .. label .. " (anchor not found)") problems += 1 return end
	local outText, from = {}, 1
	repeat
		table.insert(outText, s:sub(from, i - 1))
		table.insert(outText, replacement)
		from = j + 1
		if not all then break end
		i, j = s:find(anchor, from, true)
	until not i
	table.insert(outText, s:sub(from))
	obj.Source = table.concat(outText)
	print("Elysium Equip: patched " .. label)
end
""")
    for parent, name, cls, path in MODULES:
        src = open(os.path.join(SRC, path), encoding="utf-8").read()
        out.append('put("%s", "%s", "%s", %s)\n' % (parent, name, cls, long_string(src)))
    for parent, name, path, label, marker, anchor, repl, mode in P:
        out.append('patch("%s", "%s", %s, %s, %s, %s, %s)\n' % (
            parent, name, long_string(label), long_string(marker), long_string(anchor), long_string(repl),
            "true" if mode == "all" else "false"))
    out.append("""if problems == 0 then
	print("Elysium Equip: done. Press Play: C (or View on a gamepad, Gear on touch) opens Equipment.")
else
	warn(("Elysium Equip: finished with %d problem(s), see above."):format(problems))
end
""")
    open(OUT, "w", encoding="utf-8").write("".join(out))
    print("wrote", OUT)


if __name__ == "__main__":
    if "--apply-repo" in sys.argv:
        apply_repo()
    build()
