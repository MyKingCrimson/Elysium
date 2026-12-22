"""Builds roblox/install/install_weapon_metals.lua: files the weapon packs (neutral and per metal) and wires them in.

Purpose: one edit-mode script for the sculpted weapons, shields and tools: meshes, facing, data, service, held
weapons, thumbnails and the F2 menu. Live scripts run ahead of the repository, so they are patched in place.
Dependencies: build_install_items.py (mesh filing), src/shared/ItemModels.lua, ItemModelData.lua, craft/PickaxeModels.lua.
Usage: python roblox/tools/build_install_weapon_metals.py
"""
from __future__ import annotations

import re

from build_install_items import ROOT, TEMPLATE, WEAPONS

METALS = re.findall(r'"(\w+)"', re.search(r"EveryMetal = \{\s*Metals = \{(.*?)\}", (ROOT / "craft/CraftConfig.lua").read_text(), re.S).group(1))
KEEP_FACING = {"Scutum", "Aspis", "RoundShield", "Saya"}  # shields and the sheath face -Z already
TOOLS = ["Pickaxe", "Hammer", "Hatchet"]


def between(path: str, start: str, end: str) -> str:
    """The text of a source file from `start` up to (not including) `end`."""
    text = (ROOT / path).read_text()
    a = text.index(start)
    return text[a:text.index(end, a)]


def lua(text: str) -> str:
    assert "]==]" not in text
    return "[==[\n" + text + "]==]"  # Lua drops the first newline


def patch(where: str, label: str, marker: str, find: str, replace: str) -> str:
    return f'patch({where}, "{label}", {lua(marker)}, {lua(find)}, {lua(replace)})\n'


# The light in the item pictures, before and after: dark grey items could not be told apart.
LIGHT_OLD = {
    "ElysiumUI": '\t\t-- warm and dark, lit from the upper left, the colour of old paper\n\t\tAmbient = Color3.fromRGB(120, 112, 102),\n\t\tLightColor = Color3.fromRGB(255, 243, 224),\n\t\tLightDirection = Vector3.new(1, -1, -1),\n',
    "ItemPreview": '\tvp.Ambient = Color3.fromRGB(150, 140, 125)\n\tvp.LightColor = Color3.fromRGB(255, 240, 215)\n\tvp.LightDirection = Vector3.new(-1, -1.4, -0.8)\n',
}
LIGHT_NEW = {
    "ElysiumUI": '\t\t-- warm, lit from the front and the upper left: grey items must stay easy to tell apart on a dark slot\n\t\tAmbient = Color3.fromRGB(178, 170, 158),\n\t\tLightColor = Color3.fromRGB(255, 246, 232),\n\t\tLightDirection = Vector3.new(0.55, -0.7, -1.2),\n',
    "ItemPreview": '\tvp.Ambient = Color3.fromRGB(178, 170, 158)\n\tvp.LightColor = Color3.fromRGB(255, 246, 232)\n\tvp.LightDirection = Vector3.new(-0.55, -0.7, -1.2)\n',
}


def patches() -> str:
    craft = 'at(RS, "Craft", "%s")'
    server = 'at(game:GetService("ServerScriptService"), "%s")'
    config_end = "\t-- Item types forged at the anvil or the jeweller's bench.\n"
    parse = "\tif not (T and not T.cut and table.find(%s, matId)) then return nil end\n"
    loop = "\t\t\t%sfor _, m in ipairs(%s) do\n"
    out = [
        patch(craft % "CraftConfig", "CraftConfig: every metal", "EveryMetal = {", config_end,
              between("craft/CraftConfig.lua", "\t-- Weapons and tools exist in every one", config_end) + config_end),
        patch(craft % "CraftConfig", "CraftConfig: maces are held", 'Weight = 6 }, weapon = "Mace" },',
              'Weight = 6 },\n\t\t\tnote = "No mace fighting style yet: carried, not wielded" },', 'Weight = 6 }, weapon = "Mace" },'),
        patch(craft % "CraftData", "CraftData: metalsOf", "function D.metalsOf(", '-- parses "Sword_Steel@Fine"',
              between("craft/CraftData.lua", "-- every metal a type exists in", '-- parses "Sword_Steel@Fine"') + '-- parses "Sword_Steel@Fine"'),
        patch(craft % "CraftData", "CraftData: parse", parse % "D.metalsOf(typeId)", parse % "T.metals", parse % "D.metalsOf(typeId)"),
        patch(craft % "ItemPreview", "ItemPreview: metal model", "-- the sculpted mesh, in the item's own metal", "\tlocal craft = def.craft or {}\n\tif wm then\n",
              between("craft/ItemPreview.lua", "\tlocal craft = def.craft or {}\n", "\t\tlocal clone = wm:Clone()")),
        patch(craft % "ItemPreview", "ItemPreview: every item", "return require(ReplicatedStorage.ItemModels).build(def)", "return craft.type and require(ReplicatedStorage.ItemModels).build(def)",
              "return require(ReplicatedStorage.ItemModels).build(def)"),
        patch(craft % "ItemPreview", "ItemPreview: light", LIGHT_NEW["ItemPreview"], LIGHT_OLD["ItemPreview"], LIGHT_NEW["ItemPreview"]),
        patch('at(RS, "ElysiumUI")', "ElysiumUI: item pictures lit from the front", LIGHT_NEW["ElysiumUI"], LIGHT_OLD["ElysiumUI"], LIGHT_NEW["ElysiumUI"]),
        patch('at(RS, "ItemData")', "ItemData: Bag of Holding", 'model = "BagOfHolding"', 'icon = "bag", iconColor = Color3.fromHex("#6f5a8a")',
              'icon = "bag", model = "BagOfHolding", iconColor = Color3.fromHex("#6f5a8a")'),
        patch(server % "AdminServer", "AdminServer: metalsOf", "local function metalsOf(", "local function forgeCatalog()\n",
              between("src/server/AdminServer.server.lua", "local function metalsOf(", "local function forgeCatalog()") + "local function forgeCatalog()\n"),
        patch(server % "AdminServer", "AdminServer: forged picker", loop % ("", "metalsOf(id, T)"), loop % ("", "T.metals"), loop % ("", "metalsOf(id, T)")),
        patch(server % "AdminServer", "AdminServer: craftables list", loop % ("\t", "metalsOf(typeId, T)"), loop % ("\t", "T.metals"), loop % ("\t", "metalsOf(typeId, T)")),
        patch(server % "GameServer", "GameServer: held weapon", "ITEM_MODELS.showHeld(char, def)", "\tITEM_MODELS.tintHeld(char, def and def.iconColor)\n", "\tITEM_MODELS.showHeld(char, def)\n"),
    ]
    return "".join(out)


FACING = r'''
-- 2. The FBX import puts edges on -X; WeaponData wants them on +X. Tools and shields already sit right.
for _, name in ipairs({ %TURN% }) do
	for _, suffix in ipairs({ "", "_Tint" }) do
		local mesh = meshes:FindFirstChild(name .. suffix)
		if mesh and not mesh:GetAttribute("FacingTurned") then
			mesh:SetAttribute("Rel", CFrame.Angles(0, math.pi, 0) * mesh:GetAttribute("Rel"))
			mesh:SetAttribute("FacingTurned", true)
		end
	end
end
local absent = {}
for _, name in ipairs({ %METAL_MODELS% }) do
	if not meshes:FindFirstChild(name) then table.insert(absent, name) end
end
note("metal models missing (they show the tinted neutral one): " .. #absent .. " " .. table.concat(absent, " "))
'''

PATCHER = r'''
-- 4. Patch the live scripts in place.
local function at(root, ...)
	for _, name in ipairs({ ... }) do root = root and root:FindFirstChild(name) end
	return root
end
local function patch(target, label, marker, find, replace)
	if not target then note(label .. ": SCRIPT MISSING") return end
	local source = target.Source
	if string.find(source, marker, 1, true) then note(label .. ": already patched") return end
	local a, b = string.find(source, find, 1, true)
	if not a then note(label .. ": ANCHOR NOT FOUND, left alone") return end
	target.Source = string.sub(source, 1, a - 1) .. replace .. string.sub(source, b + 1)
	note(label .. ": patched")
end
'''


def quoted(names) -> str:
    return ", ".join(f'"{n}"' for n in names)


def main() -> None:
    types = ["Dagger", "Sword", "Mace", "Spear", "Greataxe"]
    metal_models = [t + m for t in types + TOOLS for m in METALS]
    data = (ROOT / "src/shared/ItemModelData.lua").read_text()
    unknown = [name for name in metal_models if f"\t{name} = {{" not in data]
    assert not unknown, f"not in ItemModelData (run write_model_data.py --merge), the game would show the neutral model: {unknown}"
    turn = [w for w in WEAPONS if w not in KEEP_FACING] + [t + m for t in types for m in METALS]
    twins, service, weapons = (TEMPLATE.index(mark) for mark in ("-- 2. A left-limb twin", "-- 3. The service", "-- 5. Weapons for the hand"))
    callers = TEMPLATE.index("-- 4. Patch the live callers")
    hands = "".join(f'local target = at(RS, "Craft", "{name}")\nif target then target.Source = ' + lua((ROOT / f"craft/{name}.lua").read_text())
                    + f' note("{name} written") else note("{name}: SCRIPT MISSING") end\n\n' for name in ("PickaxeModels", "CraftAnim"))
    small = ROOT / "install/install_tools_in_hand.lua"  # only the two scripts, for a place that already has the metals
    small.write_text("-- Tools in the hand (generated by roblox/tools/build_install_weapon_metals.py). Command bar or plugin, safe to run twice.\n"
                     'local RS = game:GetService("ReplicatedStorage")\nlocal function note(text) print("[tools in hand] " .. text) end\n'
                     "local function at(root, ...)\n\tfor _, name in ipairs({ ... }) do root = root and root:FindFirstChild(name) end\n\treturn root\nend\n" + hands.replace("local target =", "target =").replace("target =", "local target =", 1))
    text = (TEMPLATE[:twins].replace("Item models installer (generated by roblox/tools/build_install_items.py", "Weapons in eleven metals (generated by roblox/tools/build_install_weapon_metals.py")
            + FACING.lstrip().replace("%TURN%", quoted(turn)).replace("%METAL_MODELS%", quoted(metal_models)) + "\n" + TEMPLATE[service:callers].rstrip() + "\n"
            + PATCHER + patches()
            + hands
            + TEMPLATE[weapons:].replace("ItemModelsInstallReport", "WeaponMetalsInstallReport"))
    shared = ROOT / "src/shared"
    text = text.replace("%WEAPONS%", quoted(WEAPONS)).replace("%DATA%", (shared / "ItemModelData.lua").read_text()).replace("%SERVICE%", (shared / "ItemModels.lua").read_text())
    target = ROOT / "install/install_weapon_metals.lua"
    target.write_text(text)
    print(target, len(text), "bytes;", len(metal_models), "metal models")


if __name__ == "__main__":
    main()
