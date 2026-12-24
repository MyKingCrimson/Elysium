"""Builds roblox/install/install_face.lua: the Studio installer for beards and face items, and applies the same small
patches to the repo's copies of the scripts it touches.

Run from anywhere:  python3 roblox/tools/build_install_face.py [root of another checkout to patch instead]

In Studio, EDIT mode, after install_races.lua and install_hair.lua and before install_lore.lua and install_creator.lua:
import face_pack_beards.fbx and face_pack_items.fbx (3D Importer, no single mesh) from roblox/models/face/export.py, then run it. It
  1. writes ReplicatedStorage.FaceItemShapes, FaceItems, FaceItemVisuals, FaceItemPanel;
  2. moves every imported Beard_* and Wear_* MeshPart into ReplicatedStorage.FaceItemMeshes and lists missing ones;
  3. patches RaceBodies, ArmorVisuals, EquipmentService, EquipmentClient, AdminServer, AdminClient in place (marker [ElysiumFace]).
Safe to run again. Report: ServerStorage.FaceInstallReport.
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from build_install_hair import INSTALLER, long_string  # noqa: E402  the two installers work the same way

ROOT = pathlib.Path(__file__).resolve().parents[1]
FACE = ROOT / "face"
OUT = ROOT / "install" / "install_face.lua"
MODULES = ("FaceItemShapes", "FaceItems", "FaceItemVisuals", "FaceItemPanel")

RACE, ARMOR = "ReplicatedStorage.RaceBodies", "ReplicatedStorage.ArmorVisuals"
EQUIP, ADMIN = "ServerScriptService.EquipmentService", "ServerScriptService.AdminServer"
PLAYER = "StarterPlayer.StarterPlayerScripts."
FILES = {RACE: "shared/RaceBodies.lua", ARMOR: "shared/ArmorVisuals.lua", EQUIP: "server/EquipmentService.lua",
         ADMIN: "server/AdminServer.server.lua", PLAYER + "EquipmentClient": "client/EquipmentClient.client.lua",
         PLAYER + "AdminClient": "client/AdminClient.client.lua"}

WEAR_FACE = '''-- [ElysiumFace] The beard and face items of a look, on a body that is already decorated.
function RaceBodies.wearFace(char: Model, raceId: string?, look: any)
	local r = RaceBodies.get(raceId)
	FACEVIS.wear(char, look, HAIR.dye(look.beardDye, pick(r.brows, look.brow) :: Color3), RaceBodies.skinColor(raceId, look.skin))
end

'''

HOOKS = '''	-- [ElysiumFace] change(character) edits c.look; false = nothing to do
	local function changeFace(player, change)
		local c = api.current(player)
		if not c then return false, "Play a character first." end
		ensure(c)
		if change(c) == false then return false, "Nothing changed." end
		c.look = RACEBODY.cleanLook(c.race, c.look, true)
		if player.Character then RACEBODY.wearFace(player.Character, c.race, c.look) applyToCharacter(player) end
		S.sync(player)
		return true, "Done."
	end
	S.changeFace = changeFace
	-- an item earned in the world (quests, standing): true the first time
	bindable("GrantFaceItem", function(player, id)
		local wear = FACEITEMS.WearById[id]
		if not wear then return false, "Unknown face item." end
		local new = changeFace(player, function(c) return FACEITEMS.earn(c.look, id) end)
		if new then api.notify(player, wear.name .. " earned. Put it on under Face items in the equipment menu.") end
		return new, if new then wear.name .. " earned." else "Already owned."
	end)
	-- F2 menu (and later a barber): a beard id, "None", or a face item id (earned if need be, then put on or taken off)
	bindable("SetFace", function(player, id, dye)
		if id ~= "None" and not FACEITEMS.BeardById[id] and not FACEITEMS.WearById[id] then return false, "Unknown beard or face item." end
		return changeFace(player, function(c)
			if FACEITEMS.WearById[id] then
				FACEITEMS.earn(c.look, id)
				c.look.wears = FACEITEMS.toggle(c.look, id)
			else
				c.look.beard = if id == "None" then nil else id
				c.look.beardDye = dye
			end
			return true
		end)
	end)
'''

REMOTE = '''	elseif action == "FaceItem" then
		-- [ElysiumFace] a = an item this character owns: on or off
		if type(a) ~= "string" or not FACEITEMS.owns(c.look, a) then return end
		local now = os.clock()
		if now - (faceChanged[player] or 0) < FACEITEMS.CFG.ChangeCooldown then return end
		faceChanged[player] = now
		S.changeFace(player, function(cur) cur.look.wears = FACEITEMS.toggle(cur.look, a) end)
'''

ADMIN_HANDLER = '''-- [ElysiumFace] put any beard or face item on your own character (saved with it)
handlers.Face = function(player, id, dye)
	local hook = ServerStorage:FindFirstChild("SetFace")
	if not hook then return { ok = false, msg = "The beards and face items are not installed." } end
	local ok, msg = hook:Invoke(player, id, dye)
	return { ok = ok == true, msg = tostring(msg) }
end

'''

ADMIN_TAB = '''	-- [ElysiumFace] Beards and face items: everything in FaceItems is listed here by itself
	local okFace, faceData = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("FaceItems")) end)
	if okFace and type(faceData) == "table" then
		local fl = scroller(addTab("Face", 11), { Size = UDim2.fromScale(1, 1) })
		local dyeOpts = {}
		for i, dye in ipairs(okHair and type(hairData) == "table" and hairData.Dyes or {}) do table.insert(dyeOpts, { id = i, name = dye.name }) end
		local getDye = chipRow(fl, "Beard dye", dyeOpts, faceData.CFG.MatchBrows, 1)
		row(fl, "No beard", nil, "SHAVED", { { text = "Wear", onClick = function() call("Face", "None") end } }, 2)
		for i, beard in ipairs(faceData.Beards) do
			row(fl, beard.name, nil, "BEARD  ·  " .. string.upper(beard.group) .. "  ·  " .. beard.id, {
				{ text = "Wear", variant = "primary", onClick = function() call("Face", beard.id, getDye()) end },
			}, 2 + i)
		end
		for i, wear in ipairs(faceData.Wears) do
			row(fl, wear.name, nil, (wear.free and "FACE ITEM  ·  FREE  ·  " or "FACE ITEM  ·  EARNED  ·  ") .. string.upper(wear.place), {
				{ text = "On / off", variant = "primary", onClick = function() call("Face", wear.id) end },
			}, 2 + #faceData.Beards + i)
		end
	end -- [ElysiumFace] end
'''

# (script, anchor, mode, text): mode "after" | "before" | "replace"
PATCHES = [
    (RACE, 'local HAIRVIS = require(ReplicatedStorage:WaitForChild("HairVisuals")) :: any -- [ElysiumHair]\n', "after",
     'local FACEITEMS = require(ReplicatedStorage:WaitForChild("FaceItems")) :: any -- [ElysiumFace]\n'
     'local FACEVIS = require(ReplicatedStorage:WaitForChild("FaceItemVisuals")) :: any -- [ElysiumFace]\n'),
    (RACE, "\tout.hairDye = index(raw.hairDye, #HAIR.Dyes, HAIR.MATCH_BROWS)\n", "after",
     "\tFACEITEMS.clean(raw, out, #HAIR.Dyes, trusted) -- [ElysiumFace] beard, beardDye, wears, earned\n"),
    (RACE, "local function shown(f: any, l: any): boolean\n", "after",
     '\tif l.beard and f.name == "Race2_Dwarf_Marks" then return false end -- [ElysiumFace] a modelled beard replaces the painted one\n'),
    (RACE, "function RaceBodies.decorate(char: Model, raceId: string?, look: any)\n", "before", WEAR_FACE),
    (RACE, "\traceParts(char, r, l, skin)\nend\n", "replace",
     "\traceParts(char, r, l, skin)\n\tRaceBodies.wearFace(char, raceId, l) -- [ElysiumFace]\nend\n"),
    (ARMOR, "\tArmorVisuals.setHairHidden(char, ArmorVisuals.hairHidden(equipment, look))\n\treturn model\n", "replace",
     "\tArmorVisuals.setHairHidden(char, ArmorVisuals.hairHidden(equipment, look))\n"
     "\t-- [ElysiumFace] a hanging beard lies over a chestpiece; a closed helm (not a hood) hides beard and face items\n"
     "\tlocal faceVisuals, helm = game:GetService(\"ReplicatedStorage\"):FindFirstChild(\"FaceItemVisuals\"), EQ.itemAt(equipment, \"Helmet\")\n"
     "\tif faceVisuals then\n"
     "\t\tlocal closed = helm and helm.hidesHair == true and not (helm.look and helm.look.hood)\n"
     "\t\tlocal open = char:GetAttribute(\"ElysiumHairCap\") ~= nil -- [ElysiumHairCaps] a female cut that leaves the face free\n"
     "\t\trequire(faceVisuals).fit(char, EQ.itemAt(equipment, \"Chest\") ~= nil, closed == true and not open, open)\n"
     "\tend\n"
     "\treturn model\n"),
    (EQUIP, 'local HAIR = require(ReplicatedStorage:WaitForChild("HairData")) -- [ElysiumHair]\n', "after",
     'local FACEITEMS = require(ReplicatedStorage:WaitForChild("FaceItems")) -- [ElysiumFace]\n'
     'local faceChanged = setmetatable({}, { __mode = "k" }) -- [ElysiumFace] player -> when a face item was last changed\n'),
    (EQUIP, '\telseif action == "Request" then\n', "before", REMOTE),
    (EQUIP, "\t-- install an upgrade in a body slot: returns ok, reason\n", "before", HOOKS),
    (PLAYER + "EquipmentClient", "hairButton.Size = UDim2.fromOffset(200, 32)\n", "after",
     '-- [ElysiumFace] the list of face items this character owns\n'
     'local facePanel = require(ReplicatedStorage:WaitForChild("FaceItemPanel")).new(previewBox)\n'),
    (PLAYER + "EquipmentClient", "\trenderWho()\n\trenderSlots()\n", "before",
     '\tfacePanel:show(shownLook()) -- [ElysiumFace]\n'),
    (PLAYER + "EquipmentClient", '\tequipView.Visible = name == "Equipment"\n', "after",
     '\tfacePanel:setVisible(name == "Equipment") -- [ElysiumFace]\n'),
    (PLAYER + "EquipmentClient", "\tpredictedLook = nil\n\tif isOpen then\n", "after",
     '\t\tif pv and pv.model then require(ReplicatedStorage.RaceBodies).wearFace(pv.model, data.race, data.look) end -- [ElysiumFace]\n'),
    (ADMIN, "handlers.Heal = function(player)\n", "before", ADMIN_HANDLER),
    (PLAYER + "AdminClient", "\tshowTab(\"Items\")\n\tbuilt = true\n", "before", ADMIN_TAB),
]


def apply_repo(src_root: pathlib.Path):
    for where, anchor, mode, text in PATCHES:
        path = src_root / FILES[where]
        src = path.read_text()
        if text.strip() in src:
            continue
        if src.count(anchor) != 1:
            raise SystemExit(f"anchor not unique/found in {path.name}: {anchor!r}")
        new = {"after": anchor + text, "before": text + anchor, "replace": text}[mode]
        path.write_text(src.replace(anchor, new))
        print("patched", path.name)


# what differs from the hair installer: names, and where the wanted meshes are listed
WANTED_HAIR = '''for _, style in ipairs(require(RS.HairShapes:Clone()).Styles) do
	for _, shape in ipairs(style.meshes) do
		local name = "Hair_" .. style.id .. "_" .. shape.channel
'''
WANTED_FACE = '''local shapes, wanted = require(RS.FaceItemShapes:Clone()), {}
for _, beard in ipairs(shapes.Beards) do
	table.insert(wanted, { id = "Beard_" .. beard.id, suffix = "", meshes = beard.meshes })
	table.insert(wanted, { id = "Beard_" .. beard.id, suffix = "Plate", meshes = beard.plate or {} })
end
for _, wear in ipairs(shapes.Wears) do table.insert(wanted, { id = "Wear_" .. wear.id, suffix = "", meshes = wear.meshes }) end
for _, entry in ipairs(wanted) do
	for _, shape in ipairs(entry.meshes) do
		local name = entry.id .. "_" .. shape.channel .. entry.suffix
'''
SWAPS = [
    (WANTED_HAIR, WANTED_FACE),
    ('string.match(d.Name, "^Hair_%w+_%a+$")', '(string.match(d.Name, "^Beard_%w+_%a+$") or string.match(d.Name, "^Wear_%w+_%a+$"))'),
    ("install the modelled hairstyles (generated by roblox/tools/build_install_hair.py; do not edit)", "install the beards and face items (generated by roblox/tools/build_install_face.py; do not edit)"),
    ("after importing hair_pack_*.fbx.", "after install_races.lua and install_hair.lua, with face_pack_*.fbx imported."),
    ("HairMeshes", "FaceItemMeshes"), ("HairInstallReport", "FaceInstallReport"), ("[ElysiumHair]", "[ElysiumFace]"), ("build_install_hair.py", "build_install_face.py"),
]


def build():
    text = INSTALLER
    for a, b in SWAPS:
        assert a in text, a
        text = text.replace(a, b)
    modules = "".join(f'script(RS, "ModuleScript", "{n}", {long_string((FACE / f"{n}.lua").read_text())})\n' for n in MODULES)
    rows = "".join(f'\t{{ where = "{w}", anchor = {long_string(a)}, mode = "{m}", text = {long_string(t)} }},\n' for w, a, m, t in PATCHES)
    OUT.write_text(text.replace("@MODULES@", modules).replace("@PATCHES@", rows))
    print(f"wrote {OUT.relative_to(ROOT.parent)} ({OUT.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    apply_repo(pathlib.Path(sys.argv[1]) / "roblox" / "src" if len(sys.argv) > 1 else ROOT / "src")
    if len(sys.argv) == 1:
        build()
