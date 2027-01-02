"""Diving: new modules, the lines other systems need, items, recipes, the F2 tab and the F1 key list.
Build: python3 roblox/loot/build_install.py --set diving
Must be installed after the movement rework, the sea (install_sea.lua), the ships and the leviathans: it replaces the sea's SeaSwim."""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..')
NAME, OUT, UNDO = "Diving", "install_diving.lua", "undo_diving.lua"
MARK = "[ElysiumDiving]"

def hunk(path, anchor, start, end, after=True):
    """the piece between two marks, read from the repo's own source, so it is written once"""
    s = open(os.path.join(SRC, path), encoding='utf-8').read()
    a = s.index(start)
    piece = s[a:s.index(end, a) + len(end)]
    assert MARK in piece and s.count(anchor) == 1, (path, anchor)
    return (anchor, anchor + piece if after else piece + anchor)

def line(path, was, now):
    """one changed line; `now` is what the repo's source says"""
    s = open(os.path.join(SRC, path), encoding='utf-8').read()
    assert MARK in now and s.count(now) == 1 and was not in s.replace(now, ''), (path, now)
    return (was, now)

END = "-- [ElysiumDiving] end\n"
G, C = 'src/server/GameServer.server.lua', 'src/server/CombatServer.server.lua'
K, L = 'src/client/CombatClient.client.lua', 'src/shared/Locomotion.lua'
ONE = "[ElysiumDiving]\n"
theme = open(os.path.join(HERE, 'theme_dive.lua.txt'), encoding='utf-8').read()
PATCHES = [
    ("ReplicatedStorage.ElysiumTheme", [("-- The world tone as a function:", theme + "-- The world tone as a function:")]),
    ("ReplicatedStorage.ItemData", [hunk('src/shared/ItemData.lua', "\n-- What a new Ringbearer starts with.", "\n-- [ElysiumDiving]", END, False)]),
    ("ReplicatedStorage.ControlsData", [hunk('src/shared/ControlsData.lua', '	{\n		name = "World",\n', "	{ -- [ElysiumDiving]", END, False)]),
    ("ReplicatedStorage.Locomotion", [hunk(L, "	-- parkour: the pose of the move takes the whole body, eased in and out ----------\n", "	-- [ElysiumDiving]", END + "\n", False)]),
    ("ReplicatedStorage.Craft.RecipeConfig", [hunk('craft/RecipeConfig.lua', "R.SmithingCategoryOrder = {", "-- [ElysiumDiving]", END, False)]),
    ("ReplicatedStorage.Craft.CraftData", [hunk('craft/CraftData.lua', "function D.extend(ext) table.insert(D.extensions, ext) end\n", "-- [ElysiumDiving]", END)]),
    ("ReplicatedStorage.Craft.Recipes", [
        line('craft/Recipes.lua', "for _, e in ipairs(R.Crafting) do gradedBase[e.output] = true end", "for _, e in ipairs(R.Crafting) do if e.graded ~= false then gradedBase[e.output] = true end end -- [ElysiumDiving] a row may say it is not graded"),
        line('craft/Recipes.lua', "outputQty = e.qty or 1, graded = true,", "outputQty = e.qty or 1, graded = e.graded ~= false, -- [ElysiumDiving]"),
    ]),
    ("ServerScriptService.GameServer", [
        hunk(G, 'WaitForChild("StyleService")).init({ current = current, notify = notify })\n', "-- [ElysiumDiving]", END),
        hunk(G, "	if EQUIP.handles(def) then EQUIP.use(player, list, i) return end -- [ElysiumEquip]\n", "	if DIVE.handles(def)", ONE),
    ]),
    ("ServerScriptService.LootService", [hunk('src/server/LootService.lua', "	local spot = hit and hit.Position or position\n", "	if not hit then -- [ElysiumDiving]", END)]),
    ("ServerScriptService.CombatServer", [
        hunk(C, "	local top = 2.2\n", '	if target.char:GetAttribute("Swim") then', END),
        line(C, "	if not f.player then return 0 end\n	local late = ", '	if not f.player or f.char:GetAttribute("Swim") then return 0 end -- [ElysiumDiving] nobody falls in the water\n	local late = '),
        hunk(C, "function attack(f, kind)\n", '	local swim = f.char:GetAttribute("Swim")', END),
        line(C, "		if inAir and set.Air then\n", "		if not swim and inAir and set.Air then -- [ElysiumDiving]\n"),
        line(C, "		elseif t <= (f.dashAttackUntil or 0) or (f.sprinting and flatSpeed(f) >= ACFG.Input.SprintAttackSpeed) then\n",
             "		elseif not swim and (t <= (f.dashAttackUntil or 0) or (f.sprinting and flatSpeed(f) >= ACFG.Input.SprintAttackSpeed)) then -- [ElysiumDiving]\n"),
        hunk(C, "	rate = math.clamp(rate, 0.6, range and move.f[1] / range.startup[1] or 1.25)\n", "	if swim then rate *=", "Fight.Rate\n"),
        hunk(C, "function dodge(f, fwd, side)\n", '	if f.char:GetAttribute("Swim") then return false', "own burst\n"),
    ]),
    ("ServerScriptService.AdminServer", [hunk('src/server/AdminServer.server.lua', "-- Test hook: ServerStorage.AdminDebug", "-- [ElysiumDiving]", END + "\n", False)]),
    ("StarterPlayer.StarterPlayerScripts.AdminClient", [hunk('src/client/AdminClient.client.lua', "	end -- [ElysiumLore] end\n", "	-- [ElysiumDiving]", END)]),
    ("StarterPlayer.StarterPlayerScripts.CombatClient", [
        hunk(K, 'local PARKOUR = ReplicatedStorage:FindFirstChild("Parkour") and require(ReplicatedStorage.Parkour) -- optional: momentum moves\n', "local DIVE = ", "how swimmers look\n"),
        hunk(K, "		local moveW = 1 - r.fullW\n", "		-- [ElysiumDiving] a blow", END),
        line(K, "				local cw = mp and r.legW * combatW or 1\n", "				local cw = mp and r.legW * (src and LEG_BLOWS[src] and math.max(combatW, dryW) or combatW) or 1 -- [ElysiumDiving]\n"),
        line(K, "				local cw = combatW\n", "				local cw = math.max(combatW, dryW) -- [ElysiumDiving]\n"),
        line(K, "((riding and key == \"R\") and 1 or upperMove)\n", "((riding and key == \"R\") and 1 or upperMove) * (1 - dryW) -- [ElysiumDiving]\n"),
        line(K, " and (weights.full or 0) < 0.5\n", " and ((weights.full or 0) < 0.5 or dryW > 0.5) -- [ElysiumDiving]\n"),
        hunk(K, "		if LOCO.skirt then LOCO.skirt(char, r.joints, dt) end", "		if DIVE and DIVE.plant", ONE, False),
        hunk(K, 'char:GetAttribute("Parkour") opts.lean = char:GetAttribute("TraverseLean")\n', "			opts.swim = ", ONE),
    ]),
]
CHILDREN = ["DiveConfig", "DiveGround", "DiveRules", "DiveMove", "SwimPose", "DiveSack", "DiveEdge", "DivePlaces", "DivePlaceFinds", "SeaAnimalMoves", "SeaAnimal", "SeaAnimalWill", "SeaAnimalLiving", "SeaAnimalBlows", "SeaAnimalWater", "DivePlace", "DiveFilm", "InnerWater", "DiveSites", "DiveItems", "DiveLook", "DiveLife", "DiveBeasts", "DiveEel", "DiveFloor", "DiveStrew", "DiveCrawl", "DiveScene", "DiveHud", "DiveClient"]
NEW = [("ReplicatedStorage.Diving", "ModuleScript", "roblox/diving/Diving.lua")]
NEW += [("ReplicatedStorage.Diving." + n, "ModuleScript", "roblox/diving/%s.lua" % n) for n in CHILDREN]
NEW += [("ReplicatedStorage." + n, "ModuleScript", "roblox/src/shared/%s.lua" % n) for n in ("MorayMotion", "MorayRig", "WaterEdge")]  # the animation thread's; WaterEdge the movement thread's, whose installer brings the same file
NEW += [
    ("ServerScriptService.DiveService", "ModuleScript", "roblox/diving/DiveService.lua"),
    ("ServerScriptService.DiveServer", "Script", "roblox/diving/DiveServer.server.lua"),
    ("StarterPlayer.StarterPlayerScripts.SeaSwim", "ModuleScript", "roblox/diving/SeaSwim.lua"),
]
ADMIN = open(os.path.join(SRC, 'src/client/AdminClient.client.lua'), encoding='utf-8').read()
def tab(start, end):
    """the F2 rows from the one before `start` up to `end`"""
    return ADMIN[ADMIN.rindex("\t\trow(dl", 0, ADMIN.index(start)):ADMIN.index(end)]
BEASTS, FILMS, SITES = "\t\tlocal beasts = {}\n", "\t\tlocal films = {", "\t\tfor i, site in ipairs(dives.Sites.Sites) do"
# What the playtest already holds, of Dec 24 or its second round (the newer first): brought up to date by a second run of the installer.
def before_heed(text):  # the row "The leviathan of a held place" came last
    lines = text.split("\n")
    kept = [l for l in lines if 'call("Dive", "heed"' not in l]
    assert len(kept) == len(lines) - 1
    return "\n".join(kept)
# The weapons' installer keeps this block with its own measures of a body (BOXES.Margin).
KEPT = ['	if target.char:GetAttribute("Swim") then -- [ElysiumDiving] a swimmer is met where the body lies\n']
LAST = "		end\n	end " + END  # the tab as it ended before the open sea's rows
SEA_ROWS = ADMIN[ADMIN.index('		for i, id in ipairs({ "orchard", "storm"'):ADMIN.index("	end " + END)]
LAND = theme[theme.index("	Land = {"):theme.index("	Finds = {")]
BEFORE_LAND = theme[theme.rindex("\n", 0, theme.index("	Land = {") - 1) + 1:theme.index("	Land = {")]
LIFE = theme[theme.index("	Life = {"):theme.index("\n", theme.index("	Life = {")) + 1]
WATER = theme[theme.index("	Water = {"):theme.index("	Breath = ")]
WAS = [
    ("ReplicatedStorage.ElysiumTheme", '\tRegion = { reefs = hex("#5FB0AE"), storm = hex("#51707A"), north = hex("#5C8F8E"), south = hex("#46598A"), cradle = hex("#6F9196") }, -- pulls the fog a little towards the sea it is in\n', WATER),
    ("ReplicatedStorage.ElysiumTheme", '\tLife = { Glow = { hex("#63F0DD"), hex("#A98CFF"), hex("#FF86A8") }, Fish = hex("#B9CDCA"), Deep = hex("#12303F") }, -- cold or the reef\'s own colours, never gold\n', LIFE),
    ("ReplicatedStorage.ElysiumTheme", BEFORE_LAND + "	Finds = {", BEFORE_LAND + LAND + "	Finds = {"),
    ("StarterPlayer.StarterPlayerScripts.AdminClient", '"Dive find: " .. dives.Sites.Kinds[id].name, nil, "LIES AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "find", id) end } }, 40 + i)\n' + LAST, '"Dive find: " .. dives.Sites.Kinds[id].name, nil, "LIES AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "find", id) end } }, 40 + i)\n		end\n' + SEA_ROWS + "	end " + END),
    ('ReplicatedStorage.ElysiumTheme', 'Mote = hex("#A9C6BB"),\n', 'Mote = hex("#A9C6BB"), Ink = hex("#10141B"),\n'),
    ("StarterPlayer.StarterPlayerScripts.AdminClient", before_heed(tab(BEASTS, SITES)), tab(BEASTS, SITES)),
    ("StarterPlayer.StarterPlayerScripts.AdminClient", before_heed(tab(BEASTS, FILMS)), tab(BEASTS, SITES)),
    ("StarterPlayer.StarterPlayerScripts.AdminClient", tab(BEASTS, BEASTS), tab(BEASTS, SITES)),
    ("ReplicatedStorage.ElysiumTheme", 'fog = hex("#143A5A"), tint = hex("#6E93A6")', 'fog = hex("#1F5676"), tint = hex("#7F9FB0")'),
    ("ReplicatedStorage.ElysiumTheme", 'fog = hex("#080F26"), tint = hex("#4C6478")', 'fog = hex("#20425C"), tint = hex("#7E97A8")'),
    ("ReplicatedStorage.ElysiumTheme", 'LampCast = hex("#FF8F45"), Glass', 'LampCast = hex("#FF8F45"), Eyes = hex("#9CC6D8"), Glass'),
    ("ReplicatedStorage.ElysiumTheme", 'Lamp = hex("#A3231A"), LampCast', 'Lamp = hex("#FFB45E"), Iron = hex("#2C2926"), LampCast'),
]
