"""Builds install_werewolves.lua, one installer for everything of the peoples that is not in the playtest file yet:
  1 the werewolf as a broad, hairy human (install_werewolf_human.lua)   2 whole faces while a picture does not load (install_face_guard.lua)
  3 every face drawn as one picture (install_face_bake.lua)             4 the wolf form: bodies (install_wolf_form.lua), rows, movements, blows (wolfform/patches.py)
Run: python3 roblox/install/build_install_werewolves.py [SCRIPTS]   SCRIPTS: rbxl_scripts.py of a place file; then every place to change is looked up there and the patched scripts are written to SCRIPTS/../patched.
The four are read from their own files: build those first when their sources change."""
import importlib.util, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parents[1]; HERE = ROOT / "install"
spec = importlib.util.spec_from_file_location("patches", ROOT / "wolfform/patches.py"); FORM = importlib.util.module_from_spec(spec); spec.loader.exec_module(FORM)


def edits(name: str) -> list:
    t = (HERE / name).read_text(); t = t[t.index("local EDITS = {"):]; t = t[:re.search(r"\n\}\nlocal (function|source|src)\b", t).start()]
    found = re.findall(r'\{ (?:"(\w+)", )?\[==\[\n(.*?)\]==\],\n\[==\[\n(.*?)\]==\] \},', t + "\n", re.S)
    assert len(found) == t.count("[==[") // 2, name
    return [("ReplicatedStorage." + (m or "RaceBodies"), a, b) for m, a, b in found]


def long(s: str) -> str:
    n = 2
    while "]" + "=" * n + "]" in s: n += 1
    return "[" + "=" * n + "[\n" + s + "]" + "=" * n + "]"


src = lambda f: (ROOT / f).read_text()
PEOPLE = edits("install_werewolf_human.lua") + edits("install_face_guard.lua") + edits("install_face_bake.lua")
WOLF = [(p, a, b) for p, ps in FORM.PATCHES for a, b in ps]
NEW = [(False, "ReplicatedStorage.FaceGuard", "ModuleScript", "src/shared/FaceGuard.lua"), (False, "ReplicatedStorage.FaceBake", "ModuleScript", "src/shared/FaceBake.lua"),
       (False, "StarterPlayer.StarterPlayerScripts.FaceGuardClient", "LocalScript", "src/client/FaceGuardClient.client.lua"), (False, "StarterPlayer.StarterPlayerScripts.FaceBakeClient", "LocalScript", "src/client/FaceBakeClient.client.lua")]
NEW += [(True, *n) for n in FORM.NEW]
BODY = (HERE / "install_wolf_form.lua").read_text()

out = """-- Elysium: the werewolves, people and wolf form, and lighter faces for all ten peoples (built by install/build_install_werewolves.py; do not edit).
-- Run in Edit mode, in the PLAYTEST file. Everything is looked up first; if one place looks different nothing at all is changed. Safe to run again.
-- Before: import the six Wolf_*.fbx (without them the rest goes in and the wolf form waits for a second run), and upload
-- Race2_Werewolf_Hair.png and put its id in HAIR_ID (with 0 the werewolf people have no sideburns; run again later with the id).
-- The faces need Game Settings > Security > "Allow Mesh / Image APIs"; without it they stay as they are now.
-- Undo: ServerStorage.WerewolvesInstallBackup holds every changed script; delete FaceBakeClient to draw faces the old way.
local HAIR_ID = 0
local SS = game:GetService("ServerStorage")
local log = {}
local function note(s) table.insert(log, s) end
local function stop(why) error("[ElysiumWerewolves] stopped, nothing changed: " .. why, 0) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do node = node and (if node == game then game:GetService(part) else node:FindFirstChild(part)) end
	return node
end
-- { part of the wolf form?, script, what stands there, what comes there }
local EDITS = {
""" + "".join(f"\t{{ {'true' if w else 'false'}, \"{p}\", {long(a)},\n{long(b)} }},\n" for w, es in ((False, PEOPLE), (True, WOLF)) for p, a, b in es) + """}
local NEW = {
""" + "".join(f"\t{{ {'true' if w else 'false'}, \"{p}\", \"{c}\", {long(src(f))} }},\n" for w, p, c, f in NEW) + """}
local NEEDS = { """ + ", ".join(f'"{n}"' for n in FORM.NEEDS) + """ }

-- 1. everything is worked out first
local source, was, order, changed = {}, {}, {}, 0
local function read(path)
	local s = find(path) or stop("no " .. path)
	if not source[s] then
		source[s] = (string.gsub(s.Source, "\\r", ""))
		was[s] = source[s]
		table.insert(order, { s, path })
	end
	return s
end
for _, path in ipairs(NEEDS) do
	if not find(path) then stop("no " .. path .. ": the creature base and the kobolds come first") end
end
local late = {}
for i, e in ipairs(EDITS) do
	local s = read(e[2])
	local src = late[s] or source[s]
	if not string.find(src, e[4], 1, true) then
		local a, b = string.find(src, e[3], 1, true)
		if not (a and b) then stop(("place %d in %s looks different"):format(i, e[2])) end
		if string.find(src, e[3], b + 1, true) then stop(("place %d stands twice in %s"):format(i, e[2])) end
		src = string.sub(src, 1, a - 1) .. e[4] .. string.sub(src, b + 1)
		changed += 1
	end
	if e[1] then late[s] = src else source[s] = src end
end
if HAIR_ID ~= 0 then
	local ids = read("ReplicatedStorage.RaceAssetIds")
	local src = string.gsub(source[ids], '\\n[ \\t]*%["Race2_Werewolf_Hair"%] = %d+,', "")
	local a, b = string.find(src, '\\n[ \\t]*%["Face2_Steady_Face"%] = %d+,')
	if not (a and b) then stop("RaceAssetIds looks different") end
	source[ids] = string.sub(src, 1, b) .. string.format('\\n\\t\\t["Race2_Werewolf_Hair"] = %d,', HAIR_ID) .. string.sub(src, b + 1)
end

-- 2. the bodies of the wolf form, if they have been imported
do
""" + BODY + """
end
local bodies = find("ReplicatedStorage.Creatures")
local form = bodies ~= nil and bodies:FindFirstChild("WolfHis") ~= nil and bodies:FindFirstChild("WolfHers") ~= nil
if form then
	for s, src in pairs(late) do source[s] = src end
end

-- 3. a copy of every script that changes, then the changes
local backup = SS:FindFirstChild("WerewolvesInstallBackup") or Instance.new("Folder")
backup.Name = "WerewolvesInstallBackup"
backup.Parent = SS
local patched = 0
for _, o in ipairs(order) do
	local s, path = o[1], o[2]
	if source[s] ~= was[s] then
		if not backup:FindFirstChild(path) then
			local copy = s:Clone()
			copy.Name = path
			if copy:IsA("BaseScript") then copy.Disabled = true end
			copy.Parent = backup
		end
		patched += 1
	end
end
for _, n in ipairs(NEW) do -- first what the changed scripts ask for
	if n[1] and not form then continue end
	local parentPath, name = string.match(n[2], "^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	local s = parent:FindFirstChild(name) or Instance.new(n[3])
	s.Name = name
	if s.Source ~= n[4] then s.Source = n[4] end
	s.Parent = parent
end
for _, o in ipairs(order) do
	if source[o[1]] ~= was[o[1]] then
		o[1].Source = source[o[1]]
		note("changed " .. o[2])
	end
end
note(if form then "wolf form: in, both bodies; F2 menu, creatures, WolfHis and WolfHers" else "wolf form: WAITS, import the six Wolf_*.fbx and run this again")
note(if HAIR_ID ~= 0 then "sideburns: picture " .. HAIR_ID else "sideburns: no picture yet (HAIR_ID)")
note(("%d scripts changed"):format(patched))
local report = SS:FindFirstChild("WerewolvesInstallReport") or Instance.new("StringValue")
report.Name, report.Value, report.Parent = "WerewolvesInstallReport", table.concat(log, "\\n"), SS
print("[ElysiumWerewolves] " .. report.Value)
"""
(HERE / "install_werewolves.lua").write_text(out); print("wrote install_werewolves.lua,", len(out) // 1024, "KB,", len(PEOPLE) + len(WOLF), "places,", len(NEW), "scripts")
if len(sys.argv) > 1:
    place = pathlib.Path(sys.argv[1]); to = place.parent / "patched"; to.mkdir(exist_ok=True); now = {}
    for p, a, b in PEOPLE + WOLF:
        s = now.get(p) or (place / (p + ".lua")).read_text(encoding="utf-8-sig").replace("\r", "")
        assert b in s or s.count(a) == 1, (p, s.count(a), a[:80]); now[p] = s if b in s else s.replace(a, b)
    for p, s in now.items(): (to / (p + ".lua")).write_text(s)
    for _, p, _, f in NEW: (to / (p + ".lua")).write_text(src(f))
    print("every place found in", place, "->", ", ".join(now))
