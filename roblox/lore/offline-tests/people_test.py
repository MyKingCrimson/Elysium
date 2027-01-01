"""Runs an add-on for townsfolk (install/install_harbour_people.lua or install/install_fishing_bay.lua) over the place as it was left on Dec 23 2026 (the installers and repairs that ran there,
in their order), with daily life off and on, and checks who stands where once the town's marker is set. bay: over the harbour add-on and without it; auramvale: over the bay's too.

Usage: python3 roblox/lore/offline-tests/people_test.py <luau binary> <folder studio-turn-people> harbour|bay|auramvale|timber|astorre|warner|fields|working_wood|war_wood|brewham|axholm|lumengard|lumengard_hall
timber, astorre, warner, fields, working_wood, war_wood: the same add-on (install_town_people.lua) over the lore that is live since the outfits turn; the folder is then studio-turn-outfits.
"""
import pathlib
import re
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
turn = pathlib.Path(sys.argv[2])
TURN = sys.argv[3]
FILE, REPORT, TOWN, MARKER, AWAKE, RESTING = {  # AWAKE, RESTING = how many of the town come with daily life on and off
    "harbour": ("install_harbour_people.lua", "HarbourPeopleReport", "sirens_end", "sirens_end.quay", 11, 10),
    "bay": ("install_fishing_bay.lua", "FishingBayReport", "fishing_bay", "fishing_bay.beach", 8, 8),
    "auramvale": ("install_auramvale_people.lua", "AuramvalePeopleReport", "auramvale", "auramvale.coin_road", 9, 9),
    "timber": ("install_town_people.lua", "TownPeopleReport", "timber_river", "timber_river.camp", 7, 7),
    "astorre": ("install_town_people.lua", "TownPeopleReport", "astorre", "astorre.square", 16, 16),
    "warner": ("install_town_people.lua", "TownPeopleReport", "wood_six", "golden_road.wood_six", 1, 1),
    "fields": ("install_town_people.lua", "TownPeopleReport", "fields", "golden_road.fields", 3, 3),
    "working_wood": ("install_town_people.lua", "TownPeopleReport", "working_wood", "golden_road.working_wood", 4, 4),
    "war_wood": ("install_town_people.lua", "TownPeopleReport", "war_wood", "brewham.war_wood", 1, 1),
    "brewham": ("install_town_people.lua", "TownPeopleReport", "brewham", "brewham.market", 20, 0),
    "axholm": ("install_town_people.lua", "TownPeopleReport", "axholm", "axholm.yard", 23, 0),
    "lumengard": ("install_town_people.lua", "TownPeopleReport", "lumengard", "lumengard.square", 22, 0),
    "lumengard_hall": ("install_town_people.lua", "TownPeopleReport", "lumengard_hall", "lumengard.council_door", 15, 0),
}[TURN]
FROZEN = {"harbour": "b0dfc04", "bay": "7f250ac", "auramvale": "3b07b36"}  # as they were handed over
BAY_MAPS = "62dc0ad"  # LifeMaps of the bay: newer lanes


def source(rel: str) -> str:  # what the add-on brings
    if TURN not in FROZEN:
        return (ROOT / "lore" / rel).read_text()
    commit = BAY_MAPS if TURN == "bay" and rel == "shared/LifeMaps.lua" else FROZEN[TURN]
    return subprocess.run(["git", "show", f"{commit}:roblox/lore/{rel}"], cwd=ROOT, capture_output=True, text=True, check=True).stdout


stub = re.search(r"STUB = r'''(.*?)'''", (ROOT / "lore/offline-tests/install_test.py").read_text(), re.S).group(1)
stub += r'''
Vector3 = { new = function(x, y, z) return { x, y, z } end }
Color3 = Color3 or { fromHex = function(hex) return hex end }
function Node:FindFirstChildOfClass() return nil end
Node.__index = function(t, k)
	if Node[k] ~= nil then return Node[k] end
	for _, c in ipairs(rawget(t, "kids")) do if c.Name == k then return c end end
	if k == "Parent" or k == "Value" or k == "Source" then return nil end
	error(tostring(k) .. " is not a valid member") -- as Studio does: a real script has no field it was never given
end
typeof = function(v) return if getmetatable(v) == Node then "Instance" else type(v) end
'''
run = lambda text: f"do local function run()\n{text}\nend run() end\n"
piece = lambda name: run((turn / name).read_text())
new = (ROOT / "install" / FILE).read_text()
quote = lambda t: "[====[\n" + t + "]====]"
FILES = {"NpcWorld": "NpcWorld.lua", "NpcService": "server/NpcService.lua", "LifeService": "server/LifeService.lua", "LoreClient": "client/LoreClient.client.lua",
         **{n: f"shared/{n}.lua" for n in ("LifeActs", "LifeData", "LifeFx", "LifeMaps", "LifePath", "LifeProps", "LifeShow")}}
if TURN != "harbour":
    FILES |= {"LoreUiConfig": "shared/LoreUiConfig.lua", "Barks": "Data/ambient/Barks.lua"}
LATE = TURN in ("timber", "astorre", "warner", "fields", "working_wood", "war_wood", "brewham", "axholm", "lumengard", "lumengard_hall")
if LATE:
    FILES |= {"NpcOutfits": "NpcOutfits.lua", "LoreCore": "LoreCore.lua"}
    FILES |= {n: f"shared/{n}.lua" for n in ("LifeCraftTwo", "LifeCraftThree", "LifeCraftFour", "LifeCraft", "LifeHands", "LifeWork")}
check = "local WANT = {" + ", ".join(f"{n} = {quote(source(f))}" for n, f in FILES.items()) + "}\n" + r'''
local SS, SSS = game:GetService("ServerStorage"), game:GetService("ServerScriptService")
local function holds(name)
	for _, at in ipairs({ RS:FindFirstChild("Lore"), SS:FindFirstChild("Lore"), SS:FindFirstChild("Lore"):FindFirstChild("Data"):FindFirstChild("ambient"), SSS, game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts") }) do
		local s = at:FindFirstChild(name)
		if s then return s end
	end
	error("no " .. name)
end
local function same(asleep)
	for name, text in pairs(WANT) do
		if not (asleep and (name == "LifeData" or name == "LifeActs" or name == "LoreUiConfig")) then assert(holds(name).Source == text, name .. " is not the repo's") end
	end
	assert((string.find(holds("LifeData").Source, "return { towns = {}", 1, true) ~= nil) == asleep, "LifeData sleep")
	assert((string.find(holds("LifeActs").Source, "return acts", 1, true) == nil) == asleep, "LifeActs sleep")
end
local function reported(what) assert(string.find(SS:FindFirstChild("HarbourPeopleReport").Value, what, 1, true), SS:FindFirstChild("HarbourPeopleReport").Value) end
'''
service = source("server/NpcService.lua")
rest = service[service.index("-- Where townsfolk stand while daily life is switched off."):service.index("---", service.index("local function restAt"))]
queue = service[service.index("type Job ="):service.index("-- Quest fights") - 118]
life = source("server/LifeService.lua")
life = life[life.index("-- Does somebody have a day to walk"):life.index("function S.start(")]
world = r'''
local function mod(name) return assert(loadstring_(name)) end
for _, asleep in ipairs({ true, false }) do
	local Data, Maps, S = { towns = {} }, LIFEMAPS(), {}
	if not asleep then Data = { towns = { sirens_end = { people = setmetatable({}, { __index = function() return true end }) } } } end
	local CFrame = { new = function(x, y, z) return setmetatable({ Position = { x, y, z }, Rotation = setmetatable({}, { __add = function(_, p) return { rest = p } end }) }, { __mul = function(a) return a end }) end, Angles = function() end }
''' + life + r'''
	local Life, built, came, rested = S, {}, {}, {}
	local reg = { spawnOrder = {}, objectOrder = {}, extras = EXTRAS, marked = { ["sirens_end.quay"] = true }, places = setmetatable({}, { __index = function() return { anchors = {} } end }) }
	local CFG = { SpawnPerTick = 1000, RetryAnchorTimes = 0 }
	local function groundAt(p) return p end
	local function standAt(id) return {} end
	local function makeExtra(e, cf) came[e.id] = true rested[e.id] = cf.rest return {} end
	local function makeSpawn() end
	local function makeObject() end
''' + rest + queue + r'''
	runQueue(jobs())
	local n, seen = 0, {}
	for _, e in ipairs(EXTRAS) do
		if e.needs == "sirens_end.quay" and came[e.id] then
			n += 1
			if asleep then
				local key = table.concat(rested[e.id], " ")
				assert(not seen[key], "two people on one spot: " .. e.id)
				seen[key] = true
			else
				assert(rested[e.id] == nil, e.id)
			end
		end
	end
	assert(n == (asleep and 10 or 11), "harbour people: " .. n)
	assert(came.hh_villager_1 and not came.hh_stall, "others")
end
'''
world = world.replace("sirens_end.quay", MARKER).replace("sirens_end = {", TOWN + " = {").replace("asleep and 10 or 11", f"asleep and {RESTING} or {AWAKE}")
world = world.replace("local function mod(name) return assert(loadstring_(name)) end\n", "")
extras = source("NpcWorld.lua")
extras = extras[extras.index("local FREED ="):extras.index("\n}\n", extras.index("local extras: ")) + 3]
maps = source("shared/LifeMaps.lua")
check = check.replace("HarbourPeopleReport", REPORT)
if LATE:
    before = stub + piece("3-install_lore_combined.lua")
else:
    before = stub + piece("6-install_lore.lua") + piece("7-life_switch.lua") + "".join(piece(n) for n in ("10-npc_ring.lua", "12-notice_labels.lua", "13-village_spots.lua"))
SWITCH = "4-life_switch.lua" if LATE else "7-life_switch.lua"
text = before + check
if LATE:  # daily life is on there: once over it as it is, then asleep like the others
    text = before + check + run(new) + 'reported("LifeShow written") reported("LifeCraft written") reported("daily life is on") same(false)\n' + 'print("OVER THE LIVE ONE OK")\n' + before + run((turn / SWITCH).read_text().replace("local ON = true", "local ON = false")) + check
text += run(new) + 'reported("LifeShow written") reported("daily life is off") same(true)\n' + run(new) + 'reported("LifeShow already in") same(true)\n'
text += run((turn / SWITCH).read_text().replace("local ON = false", "local ON = true")) + "same(false)\n" + run(new) + 'reported("daily life is on") same(false)\n'
text += 'holds("LifeShow").Source ..= " " holds("NpcWorld").Source = "old"\n' + run(new) + 'reported("STOPPED: LifeShow") reported("nothing was changed") assert(holds("NpcWorld").Source == "old")\nprint("HARBOUR INSTALL OK")'
stand = "type Extra = any\nlocal LIFEMAPS = function()\n" + maps + "\nend\n" + extras.replace("local extras: { Extra }", "local EXTRAS: any") + world + '\nprint("PEOPLE OK")'
stand = "local Color3 = { fromHex = function(hex) return hex end }\n" + stand
texts = [text, stand]
order = ["install_harbour_people.lua", "install_fishing_bay.lua", "install_auramvale_people.lua"]
if TURN in ("bay", "auramvale"):  # the way it will most likely go: the earlier ones first
    texts.append(before + "".join(run((ROOT / "install" / n).read_text()) for n in order[:order.index(FILE)]) + check + run(new) + 'reported("LifeShow written") reported("daily life is off") same(true) print("AFTER THE EARLIER ONES OK")')
if LATE:  # over what the same add-on brought on Dec 23, 22:38
    first = subprocess.run(["git", "show", f"473d156:roblox/install/{FILE}"], cwd=ROOT, capture_output=True, text=True, check=True).stdout
    texts.append(before + run(first) + check + run(new) + 'reported("LifeData written") reported("LifeCraftThree written") reported("daily life is on") same(false) print("OVER THE FIRST TOWNS OK")')
bad = 0
for one in texts:
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
        f.write(one)
    done = subprocess.run([sys.argv[1], f.name], capture_output=True, text=True)
    print("\n".join((done.stdout + done.stderr).splitlines()[-14:]))
    bad |= done.returncode
sys.exit(bad)
