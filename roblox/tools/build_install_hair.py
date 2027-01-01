"""Builds roblox/install/install_hair.lua: the Studio installer for the modelled hairstyles, and applies the same
small patches to the repo's copies of the scripts it touches.

Run from anywhere:  python3 roblox/tools/build_install_hair.py

In Studio, EDIT mode: import the hair_pack_*.fbx files (3D Importer, no single mesh) from roblox/models/hair/export.py,
then run the installer. It
  1. writes ReplicatedStorage.HairShapes, HairData, HairCaps, HairVisuals, HairSway and StarterPlayerScripts.HairClient;
  2. moves every imported MeshPart named Hair_<Style>_<Channel> or HairCap_<Style> into ReplicatedStorage.HairMeshes and lists missing ones;
  3. patches RaceBodies, ArmorVisuals, EquipmentService, MenuClient, AdminServer, AdminClient in place (marker [ElysiumHair]).
Safe to run again. Report: ServerStorage.HairInstallReport. NPC hair rides in install_lore.lua (NpcHair, NpcService).
"""
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
HAIR, SRC = ROOT / "hair", ROOT / "src"
OUT = ROOT / "install" / "install_hair.lua"

RACE, ARMOR = "ReplicatedStorage.RaceBodies", "ReplicatedStorage.ArmorVisuals"
EQUIP, ADMIN = "ServerScriptService.EquipmentService", "ServerScriptService.AdminServer"
PLAYER = "StarterPlayer.StarterPlayerScripts."
FILES = {
    "ReplicatedStorage.SpellFX": "shared/SpellFX.lua",RACE: "shared/RaceBodies.lua", ARMOR: "shared/ArmorVisuals.lua", EQUIP: "server/EquipmentService.lua",
         ADMIN: "server/AdminServer.server.lua", PLAYER + "MenuClient": "client/MenuClient.client.lua",
         PLAYER + "AdminClient": "client/AdminClient.client.lua"}

HAIR_PANEL = '''	-- [ElysiumHair] hair: the kind of cut, the cut, its dye. Its own panel under the body, so the side panel stays short.
	local HAIR = require(ReplicatedStorage:WaitForChild("HairData"))
	local hairBox = UI.panel({ Name = "HairPicker", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -700, 0.5, 318), Size = UDim2.fromOffset(380, 176), Parent = menu })
	UI.padding(hairBox, 12, 16)
	local OWN = "Your avatar's"
	local function hairKinds()
		local kinds = { OWN, HAIR.BALD }
		for _, group in ipairs(HAIR.Groups) do table.insert(kinds, group) end
		return kinds
	end
	local function hairRows()
		for _, ch in ipairs(hairBox:GetChildren()) do
			if ch:IsA("GuiObject") then ch:Destroy() end
		end
		local style = look.hair and HAIR.ById[look.hair]
		local kinds = hairKinds()
		local kind = table.find(kinds, if style then style.group elseif look.hair == HAIR.BALD then HAIR.BALD else OWN) or 1
		-- one row: label, back arrow, the current value, forward arrow
		local function stepper(y, label, text, step)
			UI.text("Label", label, { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(70, 30), Parent = hairBox })
			UI.text("Body", text, { Position = UDim2.fromOffset(108, y), Size = UDim2.fromOffset(202, 30), TextXAlignment = Enum.TextXAlignment.Center, Parent = hairBox })
			for x, arrow in pairs({ [76] = { "\\u{2039}", -1 }, [316] = { "\\u{203A}", 1 } }) do
				local b = UI.new("TextButton", { Position = UDim2.fromOffset(x, y + 1), Size = UDim2.fromOffset(28, 28), AutoButtonColor = false, Text = arrow[1], TextColor3 = C.Ink, FontFace = UI.Font.Body, TextSize = 14, BackgroundTransparency = 1, Parent = hairBox })
				UI.stroke(b, C.Rule, 1)
				UI.selectable(b)
				b.Activated:Connect(function() step(arrow[2]) end)
			end
		end
		stepper(0, "Hair", kinds[kind], function(by)
			local to = kinds[(kind - 1 + by) % #kinds + 1]
			local list = HAIR.InGroup[to]
			set("hair", if list then list[1].id elseif to == HAIR.BALD then HAIR.BALD else nil)
		end)
		if not style then
			UI.text("Small", look.hair == HAIR.BALD and "No hair at all." or "The hair your Roblox avatar wears. It shows once you wake.", {
				Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 36), TextWrapped = true, TextColor3 = C.Muted, Parent = hairBox })
			return
		end
		local list = HAIR.InGroup[style.group]
		local at = table.find(list, style) or 1
		stepper(36, "Style", ("%s  %d/%d"):format(style.name, at, #list), function(by) set("hair", list[(at - 1 + by) % #list + 1].id) end)
		local brow = RB.get(chosen).brows[look.brow].color
		local dyes = UI.new("Frame", { Position = UDim2.fromOffset(0, 78), Size = UDim2.new(1, 0, 0, 66), BackgroundTransparency = 1, Parent = hairBox })
		UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(28, 28), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = dyes })
		for i, dye in ipairs(HAIR.Dyes) do
			local sw = UI.new("TextButton", { LayoutOrder = i, AutoButtonColor = false, Text = i == HAIR.MATCH_BROWS and "=" or "", TextColor3 = C.Ink, FontFace = UI.Font.Body, TextSize = 14, BackgroundColor3 = dye.color or brow, BorderSizePixel = 0, Parent = dyes })
			UI.corner(sw, 2)
			UI.stroke(sw, i == look.hairDye and C.Wine or C.Rule, i == look.hairDye and 2 or 1)
			UI.selectable(sw)
			sw.Activated:Connect(function() set("hairDye", i) end)
		end
	end -- [ElysiumHair] end
'''

ADMIN_HANDLER = '''-- [ElysiumHair] wear any modelled hairstyle on your own character (saved with it)
handlers.Hair = function(player, styleId, dye)
	local hook = ServerStorage:FindFirstChild("SetHair")
	if not hook then return { ok = false, msg = "The hairstyles are not installed." } end
	local ok, msg = hook:Invoke(player, styleId, dye)
	return { ok = ok == true, msg = tostring(msg) }
end

'''

ADMIN_TAB = '''	-- [ElysiumHair] Hair: every style in HairData is listed here by itself
	local okHair, hairData = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("HairData")) end)
	if okHair and type(hairData) == "table" then
		local ht = addTab("Hair", 10)
		local hl = scroller(ht, { Size = UDim2.fromScale(1, 1) })
		local dyeOpts = {}
		for i, dye in ipairs(hairData.Dyes) do table.insert(dyeOpts, { id = i, name = dye.name }) end
		local getDye = chipRow(hl, "Dye", dyeOpts, hairData.MATCH_BROWS, 1)
		row(hl, "Your avatar's own hair", nil, "SHOWS THE NEXT TIME YOU SPAWN", { { text = "Wear", onClick = function() call("Hair", "Own") end } }, 2)
		row(hl, "Bald", nil, "NO HAIR", { { text = "Wear", onClick = function() call("Hair", hairData.BALD) end } }, 3)
		for i, style in ipairs(hairData.Styles) do
			row(hl, style.name, nil, string.upper(style.group) .. "  ·  " .. style.id, {
				{ text = "Wear", variant = "primary", onClick = function() call("Hair", style.id, getDye()) end },
			}, 3 + i)
		end
	end -- [ElysiumHair] end
'''

SET_HAIR = '''	-- [ElysiumHair] F2 menu (and later a barber): styleId from HairData, "Bald", or "Own" for the avatar's hair
	bindable("SetHair", function(player, styleId, dye)
		local c = api.current(player)
		if not c then return false, "Play a character first." end
		ensure(c)
		if styleId ~= "Own" and not HAIR.isStyle(styleId) then return false, "Unknown hairstyle." end
		c.look.hair = styleId ~= "Own" and styleId or nil
		c.look.hairDye = dye
		c.look = RACEBODY.cleanLook(c.race, c.look, true)
		if player.Character then
			RACEBODY.decorate(player.Character, c.race, c.look)
			applyToCharacter(player)
		end
		S.sync(player)
		return true, styleId == "Own" and "Your own hair is back the next time you spawn." or "Hair changed."
	end)
'''

# (script, anchor, mode, text): mode "after" | "before" | "replace"
PATCHES = [
    (RACE, 'local IDS = require(ReplicatedStorage:WaitForChild("RaceAssetIds")) :: any\n', "after",
     'local HAIR = require(ReplicatedStorage:WaitForChild("HairData")) :: any -- [ElysiumHair]\n'
     'local HAIRVIS = require(ReplicatedStorage:WaitForChild("HairVisuals")) :: any -- [ElysiumHair]\n'),
    (RACE, "\tif type(raw.hideHair) == \"boolean\" then out.hideHair = raw.hideHair end\n", "after",
     "\t-- [ElysiumHair] hair: a HairData style id, \"Bald\", or nil for the avatar's own hair; hairDye: HairData.Dyes index\n"
     "\tif HAIR.isStyle(raw.hair) then out.hair = raw.hair end\n"
     "\tout.hairDye = index(raw.hairDye, #HAIR.Dyes, HAIR.MATCH_BROWS)\n"),
    (RACE, "\tif hair and #hair > 0 then\n", "replace",
     "\tif hair and #hair > 0 and not l.hair then -- [ElysiumHair] a modelled style replaces the avatar's hair\n"),
    (RACE, "\traceParts(char, r, l, skin)\nend\n", "before",
     "\tHAIRVIS.clear(char) -- [ElysiumHair]\n"
     "\tif l.hair then\n"
     "\t\tHAIRVIS.dropAvatarHair(char)\n"
     "\t\tHAIRVIS.wear(char, l.hair, HAIR.dye(l.hairDye, pick(r.brows, l.brow) :: Color3), skin)\n"
     "\tend\n"),
    (ARMOR, "function ArmorVisuals.setHairHidden(char, hidden)\n", "after",
     "\tlocal hairVisuals = game:GetService(\"ReplicatedStorage\"):FindFirstChild(\"HairVisuals\") -- [ElysiumHair]\n"
     "\tif hairVisuals then require(hairVisuals).setHidden(char, hidden) end\n"),
    (ARMOR, "\tif hairVisuals then require(hairVisuals).setHidden(char, hidden) end\n", "after",
     "\thidden = hidden or (char:GetAttribute(\"ElysiumHairCap\") or \"all\") ~= \"all\" -- [ElysiumHairCaps] an avatar's own hair can't be trimmed: under an open helm it goes\n"),
    (EQUIP, 'local RACEBODY = require(ReplicatedStorage:WaitForChild("RaceBodies"))\n', "after",
     'local HAIR = require(ReplicatedStorage:WaitForChild("HairData")) -- [ElysiumHair]\n'),
    (EQUIP, "\t-- install an upgrade in a body slot: returns ok, reason\n", "before", SET_HAIR),
    (PLAYER + "MenuClient", "\tif rp then rp:Destroy() end\n", "after",
     "\tlocal hp = menu:FindFirstChild(\"HairPicker\") -- [ElysiumHair]\n\tif hp then hp:Destroy() end\n"),
    (PLAYER + "MenuClient", "\t\t\tlook = clean(nil)\n\t\t\tpaint()\n", "replace",
     "\t\t\tlook = clean({ hair = look.hair, hairDye = look.hairDye }) -- [ElysiumHair] another people keeps the hair\n\t\t\tpaint()\n"),
    (PLAYER + "MenuClient", "\t-- face style: the rolled face, its grade, and a reroll button while rerolls are left\n", "before", HAIR_PANEL),
    (PLAYER + "MenuClient", "\t\tlocal r = RB.get(chosen)\n\t\tfaceRow()\n", "after", "\t\thairRows() -- [ElysiumHair]\n"),
    (ADMIN, "handlers.Heal = function(player)\n", "before", ADMIN_HANDLER),
    (PLAYER + "AdminClient", "\tshowTab(\"Items\")\n\tbuilt = true\n", "before", ADMIN_TAB),
    # [ElysiumHead] the drawn head one level deeper, or the engine stretches it with the body's width (dwarf, orc, elves)
    (RACE, '\t\tName = "ElysiumHeadShell",\n', "after", '\t\tHolder = "ElysiumHead", -- [ElysiumHead] a model around it: the engine stretches loose parts right under a scaled body when it enters the world\n'),
    (RACE, 'ipairs({ "ElysiumFace", CFG.HeadShell.Name })', "replace", 'ipairs({ "ElysiumFace", CFG.HeadShell.Holder, CFG.HeadShell.Name })'),
    (RACE, '\tweld(shell, head, head.CFrame, char)\n\tshell.CastShadow = true\n\tshell.Parent = char\n', "replace", '\tlocal holder = Instance.new("Model") -- [ElysiumHead]\n\tholder.Name = H.Holder\n\tweld(shell, head, head.CFrame, holder)\n\tshell.CastShadow = true\n\tholder.Parent = char\n'),
    (RACE, '\tmesh.Scale = Vector3.one * H.MeshScale * s\n', "replace", '\tmesh.Scale = Vector3.one * H.MeshScale -- [ElysiumHead] a Head mesh grows with its part already; times s drew it s twice\n'),
    (RACE, '\tlocal w = Instance.new("WeldConstraint")\n\tw.Part0 = target\n\tw.Part1 = p\n\tw.Parent = p\n', "replace", '\tlocal w = Instance.new("Weld") -- [ElysiumHead] fixed offset: a WeldConstraint takes its offset later, when the rig has already moved the head\n\tw.Part0, w.Part1, w.C0 = target, p, target.CFrame:ToObjectSpace(cf)\n\tw.Parent = p\n'),
    ("ReplicatedStorage.SpellFX", '(shell and character:FindFirstChild(shell))', "replace", '(shell and character:FindFirstChild(shell, true))'),
]


def long_string(text: str) -> str:
    level = 1
    while ("]" + "=" * level + "]") in text:
        level += 1
    eq = "=" * level
    return f"[{eq}[\n{text}]{eq}]"


def apply_repo():
    for where, anchor, mode, text in PATCHES:
        if where.endswith("MenuClient"):
            continue    # CharacterCreator replaced this picker; the patch only serves a place that does not have it yet
        path = SRC / FILES[where]
        src = path.read_text()
        if text.strip() in src:
            continue
        if src.count(anchor) != 1:
            raise SystemExit(f"anchor not unique/found in {path.name}: {anchor!r}")
        new = {"after": anchor + text, "before": text + anchor, "replace": text}[mode]
        path.write_text(src.replace(anchor, new))
        print("patched repo", path.name)


INSTALLER = """-- Elysium: install the modelled hairstyles (generated by roblox/tools/build_install_hair.py; do not edit).
-- Run in Studio in EDIT mode, after importing hair_pack_*.fbx. Safe to run again. Report: ServerStorage.HairInstallReport.
local RS = game:GetService("ReplicatedStorage")
local report = {}
local function note(s) table.insert(report, s) print("[ElysiumHair] " .. s) end
local function script(parent, class, name, source)
	local s = parent:FindFirstChild(name)
	if not s then s = Instance.new(class) s.Name = name s.Parent = parent end
	s.Source = source
	note("wrote " .. name)
end
@MODULES@
-- the imported meshes: one template per name, wherever the importer put them
local store = RS:FindFirstChild("HairMeshes") or Instance.new("Folder")
store.Name = "HairMeshes"
store.Parent = RS
local leftovers = {}
for _, d in ipairs(workspace:GetDescendants()) do
	if d:IsA("MeshPart") and (string.match(d.Name, "^Hair_%w+_%a+$") or string.match(d.Name, "^HairCap_%w+$")) then
		local old = store:FindFirstChild(d.Name)
		if old then old:Destroy() end
		local top = d:FindFirstAncestorWhichIsA("Model")
		if top then leftovers[top] = true end
		d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow = true, false, false, false, false
		d.CollisionFidelity = Enum.CollisionFidelity.Box
		d.RenderFidelity = Enum.RenderFidelity.Automatic
		d.Parent = store
	end
end
for model in pairs(leftovers) do
	if model ~= workspace and #model:GetChildren() == 0 then model:Destroy() end
end
local have, missing, resized = 0, {}, {}
for _, style in ipairs(require(RS.HairShapes:Clone()).Styles) do
	for _, shape in ipairs(style.meshes) do
		local name = "Hair_" .. style.id .. "_" .. shape.channel
		local part = store:FindFirstChild(name)
		if not part then table.insert(missing, name)
		else
			have += 1
			-- a mesh that came in turned on its side has its sides swapped (scale does not matter)
			local want, got = Vector3.new(shape.size[1], shape.size[2], shape.size[3]).Unit, part.Size.Unit
			if (want - got).Magnitude > 0.03 then table.insert(resized, name) end
		end
	end
end
note(("HairMeshes holds %d meshes, %d missing"):format(have, #missing))
for _, name in ipairs(missing) do note("MISSING MESH " .. name) end
for _, name in ipairs(resized) do note("WRONG PROPORTIONS (import axes?) " .. name) end

local PATCHES = {
@PATCHES@}
local function find(path)
	local inst = game
	for name in string.gmatch(path, "[^%.]+") do
		inst = inst and (inst == game and game:GetService(name) or inst:FindFirstChild(name))
	end
	return inst
end
for i, p in ipairs(PATCHES) do
	local sc = find(p.where)
	if not sc then note(("MISSING %s (patch %d skipped)"):format(p.where, i)) continue end
	local src = sc.Source
	local a, b = string.find(src, p.anchor, 1, true)
	if string.find(src, (p.text:gsub("^%s+", ""):gsub("%s+$", "")), 1, true) then
		note(("%s patch %d already in"):format(p.where, i))
	elseif not a then
		note(("ANCHOR NOT FOUND in %s, patch %d skipped: fix by hand (see build_install_hair.py)"):format(p.where, i))
	else
		local from = p.mode == "after" and b + 1 or a
		local to = p.mode == "before" and a or b + 1
		sc.Source = string.sub(src, 1, from - 1) .. p.text .. string.sub(src, to)
		note(("patched %s (patch %d)"):format(p.where, i))
	end
end

local out = game:GetService("ServerStorage"):FindFirstChild("HairInstallReport") or Instance.new("StringValue")
out.Name = "HairInstallReport"
out.Value = table.concat(report, "\\n")
out.Parent = game:GetService("ServerStorage")
print("[ElysiumHair] done: see ServerStorage.HairInstallReport")
"""


def build():
    modules = "".join(f'script(RS, "ModuleScript", "{n}", {long_string((HAIR / f"{n}.lua").read_text())})\n' for n in ("HairShapes", "HairData", "HairCaps", "HairVisuals", "HairSway"))
    modules += f'script(game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts"), "LocalScript", "HairClient", {long_string((HAIR / "HairClient.client.lua").read_text())})\n'
    rows = "".join(f'\t{{ where = "{w}", anchor = {long_string(a)}, mode = "{m}", text = {long_string(t)} }},\n' for w, a, m, t in PATCHES)
    OUT.write_text(INSTALLER.replace("@MODULES@", modules).replace("@PATCHES@", rows))
    print(f"wrote {OUT.relative_to(ROOT.parent)} ({OUT.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    apply_repo()
    build()
