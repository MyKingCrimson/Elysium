"""Builds roblox/install/install_lore.lua: the Studio installer for the lore systems (NPCs, dialogue, quests,
standing, rewards), and applies the same small patches to the repo's copies of the scripts it touches.

Run from anywhere:  python3 roblox/tools/build_install_lore.py

The installer (Studio, EDIT mode, command bar or StudioService import):
  1. writes ServerStorage.Lore (all of roblox/lore except shared/, server/, client/, offline-tests/: the story, which
     players must not be able to read), writes ReplicatedStorage.Lore (roblox/lore/shared/ only) and removes every
     other module an older install left there;
  2. writes ServerScriptService.QuestService, ReputationService, DialogueService, NpcService, LifeService, FeudService, LoreServer;
  3. writes StarterPlayer.StarterPlayerScripts.LoreClient;
  4. patches GameServer, CombatServer, ItemData, ControlsData, MenuClient, AdminServer and AdminClient in place (marker [ElysiumLore]),
     so other threads' edits to those scripts survive. Each patch is skipped if already in.
Report: ServerStorage.LoreInstallReport.
"""
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
LORE = ROOT / "lore"
SRC = ROOT / "src"
OUT = ROOT / "install" / "install_lore.lua"
MARK = "[ElysiumLore]"


def long_string(text: str) -> str:
    level = 1
    while ("]" + "=" * level + "]") in text:
        level += 1
    eq = "=" * level
    return f"[{eq}[\n{text}]{eq}]"


ADMIN_LORE_TAB_V1 = """	-- [ElysiumLore] Lore: quest stages, standing, oaths, quest fights (lore NPCs are in the NPCs tab)
	if cat.lore then
		local lt = addTab("Lore", 9)
		local ll = scroller(lt, { Size = UDim2.fromScale(1, 1) })
		local o = 0
		local function nextO() o += 1 return o end
		row(ll, "Reset my story", C.Danger, "CLEAR QUESTS, FLAGS, STANDING AND OATHS OF THIS CHARACTER", {
			{ text = "Reset", onClick = function() call("Lore", "resetAll") end },
		}, nextO())
		row(ll, "Journal", nil, "OPEN THE JOURNAL (O)", { { text = "Open", onClick = function() if _G.LoreUI then _G.LoreUI.journal(true) end end } }, nextO())
		for _, q in ipairs(cat.lore.quests) do
			row(ll, "Quest: " .. q.title, nil, string.upper(q.region), {
				{ text = "Back", width = 64, onClick = function() call("Lore", "stage", { quest = q.id, how = "back" }) end },
				{ text = "Next", width = 64, variant = "primary", onClick = function() call("Lore", "stage", { quest = q.id, how = "next" }) end },
				{ text = "Done", width = 64, onClick = function() call("Lore", "stage", { quest = q.id, how = "done" }) end },
				{ text = "Reset", width = 64, onClick = function() call("Lore", "stage", { quest = q.id, how = "reset" }) end },
			}, nextO())
		end
		for _, f in ipairs(cat.lore.foes) do
			row(ll, "Quest fight: " .. f.name, C.Danger, string.upper(f.quest), {
				{ text = "Spawn", onClick = function() call("Lore", "foe", { id = f.id }) end },
			}, nextO())
		end
		for _, f in ipairs(cat.lore.factions) do
			row(ll, "Standing: " .. f.name, nil, string.upper(f.bloc), {
				{ text = "-500", width = 60, onClick = function() call("Lore", "rep", { faction = f.id, amount = -500 }) end },
				{ text = "+500", width = 60, onClick = function() call("Lore", "rep", { faction = f.id, amount = 500 }) end },
				{ text = "Swear", width = 64, onClick = function() call("Lore", "swear", { faction = f.id }) end },
			}, nextO())
		end
	end -- [ElysiumLore] end
"""

ADMIN_LORE_TAB = """	-- [ElysiumLore] Lore: quest stages, standing, oaths, quest fights (lore NPCs are in the NPCs tab)
	if cat.lore then
		local lt = addTab("Lore", 9)
		local ll = scroller(lt, { Size = UDim2.fromScale(1, 1) })
		local o = 0
		local function nextO() o += 1 return o end
		row(ll, "Reset my story", C.Danger, "CLEAR QUESTS, FLAGS, STANDING AND OATHS OF THIS CHARACTER", {
			{ text = "Reset", onClick = function() call("Lore", "resetAll") end },
		}, nextO())
		row(ll, "Journal", nil, "OPEN THE JOURNAL (O)", { { text = "Open", onClick = function() if _G.LoreUI then _G.LoreUI.journal(true) end end } }, nextO())
		for _, q in ipairs(cat.lore.quests) do
			row(ll, "Quest: " .. q.title, nil, string.upper(q.region), {
				{ text = "Back", width = 64, onClick = function() call("Lore", "stage", { quest = q.id, how = "back" }) end },
				{ text = "Next", width = 64, variant = "primary", onClick = function() call("Lore", "stage", { quest = q.id, how = "next" }) end },
				{ text = "Done", width = 64, onClick = function() call("Lore", "stage", { quest = q.id, how = "done" }) end },
				{ text = "Reset", width = 64, onClick = function() call("Lore", "stage", { quest = q.id, how = "reset" }) end },
			}, nextO())
		end
		for _, f in ipairs(cat.lore.foes) do
			row(ll, "Quest fight: " .. f.name, C.Danger, string.upper(f.quest), {
				{ text = "Spawn", onClick = function() call("Lore", "foe", { id = f.id }) end },
			}, nextO())
		end
		for _, fe in ipairs(cat.lore.feuds or {}) do -- [ElysiumLore] feuds (faction PvP missions)
			row(ll, "Feud: " .. fe.title, nil, string.upper(fe.faction) .. " · " .. fe.marks .. " MARKS (SWEAR FIRST)", {
				{ text = "Take", width = 56, onClick = function() call("Lore", "feud", { how = "take", id = fe.id }) end },
				{ text = "+Mark", width = 60, variant = "primary", onClick = function() call("Lore", "feud", { how = "mark" }) end },
				{ text = "Drop", width = 56, onClick = function() call("Lore", "feud", { how = "drop" }) end },
				{ text = "No wait", width = 72, onClick = function() call("Lore", "feud", { how = "cooldown" }) end },
			}, nextO())
		end
		for _, f in ipairs(cat.lore.factions) do
			row(ll, "Standing: " .. f.name, nil, string.upper(f.bloc), {
				{ text = "-500", width = 60, onClick = function() call("Lore", "rep", { faction = f.id, amount = -500 }) end },
				{ text = "+500", width = 60, onClick = function() call("Lore", "rep", { faction = f.id, amount = 500 }) end },
				{ text = "Swear", width = 64, onClick = function() call("Lore", "swear", { faction = f.id }) end },
			}, nextO())
		end
	end -- [ElysiumLore] end
"""


# (service path in the place, repo file, anchor, mode, text). mode: "after" | "before" | "replace" | "swap"
# (swap = replace if the anchor is there, else nothing: upgrades a row an earlier install wrote).
# The marker inside text makes every patch idempotent.
PATCHES = [
    # optional swap: places installed before the feuds save the lore state without its feud (pm)
    ("ServerScriptService.GameServer", "server/GameServer.server.lua",
     "\t\t\t\tlore = (type(c.lore) == \"table\" and c.lore.nf ~= nil) and { v = c.lore.v, q = c.lore.q, f = c.lore.f, r = c.lore.r, sw = c.lore.sw } or c.lore, -- [ElysiumLore]\n", "swap",
     "\t\t\t\tlore = (type(c.lore) == \"table\" and c.lore.nf ~= nil) and { v = c.lore.v, q = c.lore.q, f = c.lore.f, r = c.lore.r, sw = c.lore.sw, pm = c.lore.pm } or c.lore, -- [ElysiumLore]\n"),
    ("ServerScriptService.GameServer", "server/GameServer.server.lua",
     "\t\t\t\tstyles = c.styles, -- [ElysiumFight]\n", "after",
     "\t\t\t\tlore = (type(c.lore) == \"table\" and c.lore.nf ~= nil) and { v = c.lore.v, q = c.lore.q, f = c.lore.f, r = c.lore.r, sw = c.lore.sw, pm = c.lore.pm } or c.lore, -- [ElysiumLore]\n"),
    ("ServerScriptService.GameServer", "server/GameServer.server.lua",
     "\t\t\t\tstyles = type(c.styles) == \"table\" and c.styles or {}, -- [ElysiumFight]\n", "after",
     "\t\t\t\tlore = type(c.lore) == \"table\" and c.lore or nil, -- [ElysiumLore] quests, flags, standing (QuestService)\n"),
    ("ServerScriptService.GameServer", "server/GameServer.server.lua",
     "bindable(\"GiveItem\", function(player, id, count) return addItem(player, id, count or 1) end)\n", "after",
     """-- [ElysiumLore] quests, dialogue, standing and NPCs (roblox/lore). TakeItem removes up to count of an item
-- (a coin pressed into the road) and returns how many it took.
local function takeItem(player, id, count)
	local inv = inventory(player)
	if not (inv and type(count) == "number" and count > 0) then return 0 end
	local left = count
	for _, list in ipairs({ inv.bag, inv.bar }) do
		for i, s in ipairs(list) do
			if left > 0 and s and s.id == id then
				local n = math.min(left, s.count)
				s.count -= n
				left -= n
				if s.count <= 0 then list[i] = false end
			end
		end
	end
	sync(player)
	return count - left
end
bindable("TakeItem", takeItem)
require(game:GetService("ServerScriptService"):WaitForChild("LoreServer")).start({ current = current, notify = notify, give = addItem, take = takeItem })
-- [ElysiumLore] end
"""),
    ("ReplicatedStorage.ItemData", "shared/ItemData.lua",
     "-- What a new Ringbearer starts with.", "before",
     """-- [ElysiumLore] quest items (ReplicatedStorage.Lore.LoreItems)
do
	local lore = script.Parent:WaitForChild("Lore", 5)
	local m = lore and lore:FindFirstChild("LoreItems")
	if m then
		local ok, L = pcall(require, m)
		if ok and type(L) == "table" then
			for id, def in pairs(L) do Items[id] = def end
		end
	end
end

"""),
    ("ReplicatedStorage.ItemData", "shared/ItemData.lua",
     "material = 7, currency = 8 },", "replace",
     "material = 7, currency = 8, quest = 9 }, -- [ElysiumLore] quest"),
    # optional swap: places installed before Dec 17 05:00 have the Journal row without its gamepad bind
    ("ReplicatedStorage.ControlsData", "shared/ControlsData.lua",
     "\t\t{ text = \"Journal: quests and standing\", kb = { \"=O\" } }, -- [ElysiumLore]\n", "swap",
     "\t\t{ text = \"Journal: quests and standing\", kb = { \"=O\" }, pad = { \"Menu, then Journal\" } }, -- [ElysiumLore]\n"),
    ("ReplicatedStorage.ControlsData", "shared/ControlsData.lua",
     "\t\t{ text = \"Skills\", kb = { \"=J\" } },\n", "after",
     "\t\t{ text = \"Journal: quests and standing\", kb = { \"=O\" }, pad = { \"Menu, then Journal\" } }, -- [ElysiumLore]\n"),
    # gamepad and touch reach the journal through the pause menu (every pad button is bound already)
    ("StarterPlayer.StarterPlayerScripts.MenuClient", "client/MenuClient.client.lua",
     "\t\tentries = { { \"Resume\", \"resume\" }, { \"Characters\", \"tomenu\" }, { \"Controls\", \"Controls\" }, { \"Settings\", \"Settings\" } }\n", "replace",
     "\t\tentries = { { \"Resume\", \"resume\" }, { \"Journal\", \"journal\" }, { \"Characters\", \"tomenu\" }, { \"Controls\", \"Controls\" }, { \"Settings\", \"Settings\" } } -- [ElysiumLore] Journal\n"),
    ("StarterPlayer.StarterPlayerScripts.MenuClient", "client/MenuClient.client.lua",
     "\t\t\telseif e[2] == \"tomenu\" then\n", "before",
     "\t\t\telseif e[2] == \"journal\" then -- [ElysiumLore] the journal opens once the menu has closed\n\t\t\t\tcloseMenu()\n\t\t\t\tif _G.LoreUI then task.delay(0.2, _G.LoreUI.journal, true) end\n"),
    ("ServerScriptService.AdminServer", "server/AdminServer.server.lua",
     "local function currencyList()\n", "before",
     """-- [ElysiumLore] lore NPCs, quest objects and townsfolk join the NPC list; the Lore tab reads loreCatalog
local function loreCatalog()
	local hook = ServerStorage:FindFirstChild("LoreAdmin")
	if not hook then return nil end
	local ok, res = pcall(function() return hook:Invoke("catalog") end)
	return ok and res or nil
end
local function loreEntities()
	local list = table.clone(ENTITIES)
	local lore = loreCatalog()
	for _, n in ipairs(lore and lore.npcs or {}) do
		table.insert(list, { id = "lore:" .. n.id, name = n.name, desc = n.desc })
	end
	return list
end
-- [ElysiumLore] end

"""),
    ("ServerScriptService.AdminServer", "server/AdminServer.server.lua",
     "\t\tentities = ENTITIES,\n", "replace",
     "\t\tentities = loreEntities(), -- [ElysiumLore]\n\t\tlore = loreCatalog(),\n"),
    ("ServerScriptService.AdminServer", "server/AdminServer.server.lua",
     "handlers.SpawnEntity = function(player, opts)\n\topts = type(opts) == \"table\" and opts or {}\n", "after",
     """	if type(opts.kind) == "string" and string.sub(opts.kind, 1, 5) == "lore:" then -- [ElysiumLore]
		local hook = ServerStorage:FindFirstChild("LoreAdmin")
		if not hook then return { ok = false, msg = "The lore system is not installed." } end
		local ok, res = pcall(function() return hook:Invoke("spawn", player, { id = string.sub(opts.kind, 6) }) end)
		return ok and res or { ok = false, msg = "Lore error: " .. tostring(res) }
	end
"""),
    ("ServerScriptService.AdminServer", "server/AdminServer.server.lua",
     "handlers.Clear = function(player, mine)\n", "before",
     """-- [ElysiumLore] quest stages, standing, oaths and quest fights for testing (Lore tab)
handlers.Lore = function(player, op, args)
	local hook = ServerStorage:FindFirstChild("LoreAdmin")
	if not hook then return { ok = false, msg = "The lore system is not installed." } end
	if type(op) ~= "string" or op == "catalog" then return { ok = false, msg = "Unknown lore tool." } end
	local ok, res = pcall(function() return hook:Invoke(op, player, args) end)
	if not ok then return { ok = false, msg = "Lore error: " .. tostring(res) } end
	return res
end

"""),
    # optional swap: the Lore tab of an install before the feuds gets the feud rows
    ("StarterPlayer.StarterPlayerScripts.AdminClient", "client/AdminClient.client.lua",
     ADMIN_LORE_TAB_V1, "swap", ADMIN_LORE_TAB),
    ("StarterPlayer.StarterPlayerScripts.AdminClient", "client/AdminClient.client.lua",
     "\tshowTab(\"Items\")\n\tbuilt = true\n", "before", ADMIN_LORE_TAB),
    # who downed whom, for faction feuds (FeudService listens; nothing happens when the lore system is absent)
    ("ServerScriptService.CombatServer", "server/CombatServer.server.lua",
     "\t\t\telseif target.state ~= \"downed\" then\n\t\t\t\tdown(target)\n", "after",
     "\t\t\t\tlocal defeat = attacker and ServerStorage:FindFirstChild(\"CombatDefeat\") -- [ElysiumLore] feuds\n\t\t\t\tif defeat then defeat:Fire(target.char, attacker.char) end\n"),
]


def apply_repo():
    for _, rel, anchor, mode, text in PATCHES:
        path = SRC / rel
        src = path.read_text()
        if text.strip() in src:
            continue
        if mode == "swap" and anchor not in src:
            continue
        if src.count(anchor) != 1:
            raise SystemExit(f"anchor not unique/found in {rel}: {anchor!r}")
        if mode == "after":
            src = src.replace(anchor, anchor + text)
        elif mode == "before":
            src = src.replace(anchor, text + anchor)
        else:
            src = src.replace(anchor, text)
        path.write_text(src)
        print("patched repo", rel)


def story_modules():
    mods = []
    for path in sorted(LORE.rglob("*.lua")):
        rel = path.relative_to(LORE)
        if rel.parts[0] in ("shared", "server", "client", "offline-tests"):
            continue
        mods.append((list(rel.parts[:-1]), path.stem, path.read_text()))
    return mods


def build():
    parts = ["""-- Elysium: install the lore systems (generated by roblox/tools/build_install_lore.py; do not edit).
-- Run in Studio in EDIT mode (not Play). Idempotent: run again after rebuilding.
-- Writes ServerStorage.Lore (story, server only), ReplicatedStorage.Lore (LoreUiConfig, LoreItems), the lore server modules and LoreClient; patches GameServer, ItemData,
-- ControlsData, AdminServer and AdminClient in place (marker [ElysiumLore]). Report: ServerStorage.LoreInstallReport.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local report = {}
local function note(s) table.insert(report, s) print("[ElysiumLore] " .. s) end

local function folder(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then f = Instance.new("Folder") f.Name = name f.Parent = parent end
	return f
end
local function script(parent, class, name, source)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= class then s:Destroy() s = nil end
	if not s then s = Instance.new(class) s.Name = name s.Parent = parent end
	s.Source = source
	return s
end

if not RS:FindFirstChild("HairData") then error("[ElysiumLore] run install_hair.lua first: NPC hair needs ReplicatedStorage.HairData") end
local lore = folder(game:GetService("ServerStorage"), "Lore")
local shared = folder(RS, "Lore")
"""]
    count = 0
    for folders, name, text in story_modules():
        parent = "lore"
        for f in folders:
            parent = f'folder({parent}, "{f}")'
        parts.append(f'script({parent}, "ModuleScript", "{name}", {long_string(text)})\n')
        count += 1
    parts.append(f'note("wrote ServerStorage.Lore ({count} modules)")\n')
    shared = sorted((LORE / "shared").glob("*.lua"))
    keep = ", ".join(f"{p.stem} = true" for p in shared)
    parts.append(f"""do -- older installs kept the whole story here, where every player's machine gets a copy
	local keep, gone = {{ {keep} }}, 0
	for _, old in ipairs(shared:GetChildren()) do
		if not keep[old.Name] then old:Destroy() gone += 1 end
	end
	note(("removed %d old story objects from ReplicatedStorage.Lore"):format(gone))
end
""")
    for path in shared:
        assert len(path.read_text()) < 199_000, f"{path.name}: Roblox refuses a script of 200,000 characters"
        parts.append(f'script(shared, "ModuleScript", "{path.stem}", {long_string(path.read_text())})\n')
    parts.append(f'note("wrote ReplicatedStorage.Lore ({len(shared)} modules)")\n')
    for path in sorted((LORE / "server").glob("*.lua")):
        parts.append(f'script(SSS, "ModuleScript", "{path.stem}", {long_string(path.read_text())})\n')
        parts.append(f'note("wrote ServerScriptService.{path.stem}")\n')
    client = (LORE / "client" / "LoreClient.client.lua").read_text()
    parts.append(f'script(game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts"), "LocalScript", "LoreClient", {long_string(client)})\n')
    parts.append('note("wrote StarterPlayerScripts.LoreClient")\n')

    rows = []
    for where, _, anchor, mode, text in PATCHES:
        rows.append("\t{ where = %s, anchor = %s, mode = \"%s\", text = %s },\n" % (
            long_string(where), long_string(anchor), mode, long_string(text)))
    parts.append("local PATCHES = {\n" + "".join(rows) + "}\n")
    parts.append("""
local function find(path)
	local inst = game
	for name in string.gmatch(path, "[^%.]+") do
		inst = inst and (inst == game and game:GetService(name) or inst:FindFirstChild(name))
	end
	return inst
end
-- long strings drop the first newline: the texts above start with one extra on purpose
local function body(s) return s end
for i, p in ipairs(PATCHES) do
	local sc = find(p.where)
	local anchor, text = body(p.anchor), body(p.text)
	if not sc then
		note(("MISSING %s (patch %d skipped)"):format(p.where, i))
	elseif string.find(sc.Source, (text:gsub("^%s+", ""):gsub("%s+$", "")), 1, true) then
		note(("%s patch %d already in"):format(p.where, i))
	else
		local a, b = string.find(sc.Source, anchor, 1, true)
		if not a and p.mode == "swap" then
			note(("%s patch %d not needed"):format(p.where, i))
		elseif not a then
			note(("ANCHOR NOT FOUND in %s, patch %d skipped: fix by hand (see build_install_lore.py)"):format(p.where, i))
		else
			local src = sc.Source
			if p.mode == "after" then
				sc.Source = string.sub(src, 1, b) .. text .. string.sub(src, b + 1)
			elseif p.mode == "before" then
				sc.Source = string.sub(src, 1, a - 1) .. text .. string.sub(src, a)
			else
				sc.Source = string.sub(src, 1, a - 1) .. text .. string.sub(src, b + 1)
			end
			note(("patched %s (patch %d)"):format(p.where, i))
		end
	end
end

local out = game:GetService("ServerStorage"):FindFirstChild("LoreInstallReport") or Instance.new("StringValue")
out.Name = "LoreInstallReport"
out.Value = table.concat(report, "\\n")
out.Parent = game:GetService("ServerStorage")
print("[ElysiumLore] done: see ServerStorage.LoreInstallReport")
""")
    OUT.write_text("".join(parts))
    print(f"wrote {OUT.relative_to(ROOT.parent)} ({OUT.stat().st_size // 1024} KB)")


apply_repo()
build()
