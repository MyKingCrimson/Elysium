"""Builds the add-ons that bring a place with the lore system of Dec 23 2026 (01:43 Brussels) up to a later daily life.

Run from anywhere:  python3 roblox/tools/build_install_people.py harbour|bay|auramvale|towns
harbour = install/install_harbour_people.lua: Siren's End, frozen as it was handed over (commit b0dfc04).
bay     = install/install_fishing_bay.lua: the fishing bay too, frozen at commit 7f250ac with the lanes of 62dc0ad; runs over the harbour add-on or without it.
auramvale = install/install_auramvale_people.lua: the coin road included, frozen at commit 3b07b36; runs over the bay add-on, the harbour's or neither.
towns = install/install_town_people.lua: the timber river and Astorre's square, over the lore that is live since Dec 23 2026, 17:49 (install_lore_combined.lua). One file for
  both Studio turns: a place sleeps until its marker is set.
An add-on replaces only the scripts that differ, and only if every one of them still holds a text it had before (or already the
new one). Daily life stays switched off or on, as it was. A later full install_lore.lua brings the same.
"""
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
INSTALLED = "df21e2e"  # what 6-install_lore.lua wrote
REPAIRED = "1e754f6"  # what it became with the small repairs 10 to 13
HARBOUR = "b0dfc04"  # the harbour add-on
BAY = "7f250ac"  # the fishing bay add-on
BAY_MAPS = "62dc0ad"  # its lanes from bay-life-v5; the coin road's spots in the same file rest until its own add-on
AURAMVALE = "3b07b36"  # the coin road add-on
LIVE = "388bf1c"  # what install_lore_combined.lua wrote: the outfits of the named people, daily life on
TOWNS = "473d156"  # what install_town_people.lua wrote on Dec 23 2026, 22:38 Brussels
EIGHT = "58e92d0"  # the next one, with the eight of the woods and fields (studio-turn-hand-tools): this runs over it or without it
CRITIC = "7fcc959"  # the critic's round (studio-turn-critic-round): this runs over it or without it
CLOTHES = "8d01e26"  # own clothes for Hearthholm, Brewham and the road (studio-turn-town-clothes-2), LIVE since Dec 24 2026, 04:07 Brussels
OUTFITS = "20ec030"  # NpcOutfits as it went in with it
TOOLS = "1fb34ba6"  # and the three scripts changed Dec 24 2026, 09:35 Brussels (tools not grey, two cuffs)
PLAYTEST = {'NpcWorld': 344992469, 'LifeMaps': 1273773787}  # sums of the two scripts other threads changed in the playtest file (Jan 1 2027: the new places' people, the pier moved); their changes are in this repo now
BREWHAM = "498328a"  # everything as it is LIVE since Dec 24 2026, 08:28 Brussels (Brewham finished): the next one runs over this
TURNS = {
    "harbour": ("install_harbour_people.lua", "HarbourPeopleReport", "harbour people", "Siren's End people for the harbour turn", "sirens_end.quay"),
    "bay": ("install_fishing_bay.lua", "FishingBayReport", "fishing bay", "the family of the fishing bay (and Siren's End people)", "fishing_bay.beach"),
    "auramvale": ("install_auramvale_people.lua", "AuramvalePeopleReport", "Auramvale's people", "the people of the coin road in Auramvale (and the fishing bay's and Siren's End's)", "auramvale.coin_road"),
    "towns": ("install_town_people.lua", "TownPeopleReport", "the timber crew and Astorre's square", "the crew of the timber river and the people of Astorre's square", "timber_river.camp, astorre.square one of golden_road.* or brewham.war_wood"),
}
TURN = sys.argv[1]
NAME, REPORT, SHORT, WHAT, MARKER = TURNS[TURN]
OUT = ROOT / "install" / NAME

# folder in the place, script, file under lore/, the text it has there now
SCRIPTS = [
    ("shared", "LifeActs", "shared/LifeActs.lua", INSTALLED),
    ("shared", "LifeData", "shared/LifeData.lua", INSTALLED),
    ("shared", "LifeFx", "shared/LifeFx.lua", INSTALLED),
    ("shared", "LifeMaps", "shared/LifeMaps.lua", INSTALLED),
    ("shared", "LifePath", "shared/LifePath.lua", INSTALLED),
    ("shared", "LifeProps", "shared/LifeProps.lua", INSTALLED),
    ("shared", "LifeShow", "shared/LifeShow.lua", INSTALLED),
    ("story", "NpcWorld", "NpcWorld.lua", INSTALLED),
    ("server", "NpcService", "server/NpcService.lua", REPAIRED),
    ("server", "LifeService", "server/LifeService.lua", INSTALLED),
    ("client", "LoreClient", "client/LoreClient.client.lua", None),
]
if TURN != "harbour":
    SCRIPTS += [("shared", "LoreUiConfig", "shared/LoreUiConfig.lua", INSTALLED), ("ambient", "Barks", "Data/ambient/Barks.lua", INSTALLED)]
if TURN == "towns":
    changed = {"LifeActs", "LifeData", "LifeFx", "LifeMaps", "LifePath", "LifeProps", "LifeShow", "NpcWorld", "LoreUiConfig", "Barks", "NpcOutfits", "NpcService", "LoreCore", "LoreRegistry", "LoreClient"}
    SCRIPTS += [("story", "NpcOutfits", "NpcOutfits.lua", OUTFITS), ("story", "LoreCore", "LoreCore.lua", LIVE), ("story", "LoreRegistry", "LoreRegistry.lua", LIVE)]
    SCRIPTS = [(where, name, rel, OUTFITS if name == "NpcOutfits" else LIVE) for where, name, rel, _ in SCRIPTS if name in changed]
    SCRIPTS += [("shared", name, f"shared/{name}.lua", "") for name in ("LifeCraftTwo", "LifeCraftThree", "LifeCraftFour", "LifeCraft", "LifeHands", "LifeWork")]  # these are new
SLEEP = {  # as in tools/life/life_switch.lua
    "LifeData": ("return { towns = towns, standing = standing, walk = WALK }", "return { towns = {}, standing = {}, walk = WALK }"),
    "LifeActs": ("return acts", "return { stand = acts.stand, greet = { pose = {} } }"),
    "LoreUiConfig": ("LookRange = 12, LookDegrees", "LookRange = 0, LookDegrees"),
}


def was(rel: str, commit: str) -> str:
    return subprocess.run(["git", "show", f"{commit}:roblox/lore/{rel}"], cwd=ROOT, capture_output=True, text=True, check=True).stdout


def dressed(text: str) -> str:
    """NpcOutfits as EIGHT stands in the place since Dec 24 2026, 00:58 Brussels: plain trousers of their own cloth, the terrace clothes renamed."""
    for a, b in (('"DeephallShirt"', '"TerraceShirt"'), ('"DeephallLegs"', '"TerraceLegs"'), *(
            (f'legs = "ClothTrousers", legsDye = Color3.fromHex("{dye}") }}, --', f'legs = "{legs}", legsDye = Color3.fromHex("{dye}") }}, --')
            for dye, legs in (("7a6248", "PlainWool"), ("5c6874", "PlainCanvas"), ("a08c6a", "PlainLinen"), ("66704e", "PlainCord"), ("7c5650", "PlainWool")))):
        assert a in text, a
        text = text.replace(a, b)
    return text


def number(text: str) -> int:
    """The same sum as in the installer: tells whether a script still holds a text we know."""
    h = 7
    for b in text.encode():
        h = (h * 31 + b) % 2147483647
    return h


def quote(text: str) -> str:
    eq = "="
    while f"]{eq}]" in text:
        eq += "="
    return f"[{eq}[\n{text}]{eq}]"


rows = []
for where, name, rel, commit in SCRIPTS:
    new = was(rel, HARBOUR) if TURN == "harbour" else was(rel, BAY_MAPS if name == "LifeMaps" else BAY) if TURN == "bay" else was(rel, AURAMVALE) if TURN == "auramvale" else (ROOT / "lore" / rel).read_text()
    if commit == "":
        old = ""
    elif commit:
        old = was(rel, commit)
    else:  # LoreClient: only the notice words came later, not the step of the walk
        old = was(rel, REPAIRED).replace("drop = Life.pose(m, pose, drop, dt, r.loco.phase)", "drop = Life.pose(m, pose, drop, dt)")
    assert old != new, f"{name} did not change: take it out"
    assert len(new) < 199_000, f"{name}: Roblox refuses a script of 200,000 characters"
    awake, asleep = SLEEP.get(name, ("", ""))
    if TURN == "towns":
        texts = [old, new] if old else [new]
        if name not in ("LifeCraftThree", "LifeCraftFour"):  # came later
            texts.append(was(rel, TOWNS))
        texts += [was(rel, EIGHT), was(rel, CRITIC), was(rel, CLOTHES), was(rel, BREWHAM), was(rel, TOOLS)]
        if name == "NpcOutfits":
            texts.append(dressed(was(rel, EIGHT)))
        if name == "NpcWorld":  # the sheaf loader's hair, flat under the straw hat (the same turn)
            texts.append(was(rel, EIGHT).replace('face = "Gentle", skin = 5, brow = 2, hair = "ShortLocs"', 'face = "Gentle", skin = 5, brow = 2, hair = "Cornrows"'))
    else:
        texts = [old, new] + ([was(rel, REPAIRED), was(rel, HARBOUR)] if TURN != "harbour" else []) + ([was(rel, BAY)] if TURN != "harbour" else []) + ([was(rel, BAY_MAPS)] if TURN == "auramvale" else [])
    known = {number(t) for t in texts} | ({PLAYTEST[name]} if TURN == "towns" and name in PLAYTEST else set())
    if awake:
        assert old.count(awake) == new.count(awake) == 1, name
        known |= {number(t.replace(awake, asleep)) for t in texts}
    rows.append(f'\t{{ where = "{where}", name = "{name}", known = {{ {", ".join(map(str, sorted(known)))} }}, {"" if old else "fresh = true, "}awake = {quote(awake)}, asleep = {quote(asleep)},\n\t\ttext = {quote(new)} }},\n')

OUT.write_text('''-- Purpose: ''' + WHAT + ''' (made by roblox/tools/build_install_people.py; do not edit).
--   Studio, EDIT mode, once, BEFORE the marker ''' + MARKER + ''' is set; safe to run again. Daily life stays as it is: off or on.
--   Looks first, then writes: if one script is not the one it expects, nothing at all is changed.
-- Dependencies: the lore system of Dec 23 2026. Report: ServerStorage.''' + REPORT + '''.
local WHERE = {
	shared = game:GetService("ReplicatedStorage"):FindFirstChild("Lore"),
	story = game:GetService("ServerStorage"):FindFirstChild("Lore"),
	server = game:GetService("ServerScriptService"),
''' + ("""	ambient = game:GetService("ServerStorage"):FindFirstChild("Lore") and game:GetService("ServerStorage").Lore:FindFirstChild("Data"):FindFirstChild("ambient"),
""" if TURN != "harbour" else "") + '''	client = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts"),
}
local SCRIPTS = {
''' + "".join(rows) + '''}

local function number(text)
	local h = 7
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 2147483647
	end
	return h
end

local report, plan, wrong = {}, {}, 0
for _, s in ipairs(SCRIPTS) do
	local found = WHERE[s.where] and WHERE[s.where]:FindFirstChild(s.name)
	if not found and s.fresh and WHERE[s.where] then
		table.insert(plan, { s, s.text })
	elseif not found or not table.find(s.known, number(found.Source)) then
		wrong += 1
		table.insert(report, "STOPPED: " .. s.name .. (found and " was changed by somebody else" or " is missing"))
	else
		local text = s.text
		if s.asleep ~= "" and string.find(found.Source, s.asleep, 1, true) then
			local a, b = string.find(text, s.awake, 1, true)
			text = string.sub(text, 1, a - 1) .. s.asleep .. string.sub(text, b + 1)
		end
		table.insert(plan, { found, text })
	end
end
if wrong == 0 then
	for _, p in ipairs(plan) do
		if typeof(p[1]) == "table" then -- a module this place has never had
			local new = Instance.new("ModuleScript")
			new.Name, new.Parent = p[1].name, WHERE[p[1].where]
			p[1] = new
		end
		local same = p[1].Source == p[2]
		if not same then
			p[1].Source = p[2]
		end
		table.insert(report, p[1].Name .. (same and " already in" or " written"))
	end
	local asleep = string.find(WHERE.shared.LifeData.Source, "return { towns = {}, standing = {}", 1, true)
	table.insert(report, "daily life is " .. (asleep and "off" or "on"))
else
	table.insert(report, "nothing was changed")
end
local out = game:GetService("ServerStorage"):FindFirstChild("''' + REPORT + '''") or Instance.new("StringValue")
out.Name, out.Value, out.Parent = "''' + REPORT + '''", table.concat(report, "\\n"), game:GetService("ServerStorage")
print("[ElysiumLore] ''' + SHORT + ''':\\n" .. out.Value)
''')
print(f"wrote {OUT.relative_to(ROOT.parent)} ({OUT.stat().st_size} bytes)")
