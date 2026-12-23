"""Builds roblox/install/install_harbour_people.lua: brings the place that got the lore system on Dec 23 2026 (01:43 Brussels) up to
the present daily life of Siren's End (carriers, dockers, places of sirens-end-life-v4, people at rest while daily life is off).

Run from anywhere:  python3 roblox/tools/build_install_harbour_people.py
It replaces only the scripts that differ from that install, and only if every one of them still holds the text it had then (or
already the new one). Daily life stays switched off or on, as it was. A later full install_lore.lua brings the same.
"""
import pathlib
import subprocess

ROOT = pathlib.Path(__file__).resolve().parents[1]
INSTALLED = "df21e2e"  # what 6-install_lore.lua wrote
REPAIRED = "1e754f6"  # what it became with the small repairs 10 to 13
OUT = ROOT / "install" / "install_harbour_people.lua"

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
SLEEP = {  # as in tools/life/life_switch.lua
    "LifeData": ("return { towns = towns, standing = standing, walk = WALK }", "return { towns = {}, standing = {}, walk = WALK }"),
    "LifeActs": ("return acts", "return { stand = acts.stand, greet = { pose = {} } }"),
}


def was(rel: str, commit: str) -> str:
    return subprocess.run(["git", "show", f"{commit}:roblox/lore/{rel}"], cwd=ROOT, capture_output=True, text=True, check=True).stdout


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
    new = (ROOT / "lore" / rel).read_text()
    if commit:
        old = was(rel, commit)
    else:  # LoreClient: only the notice words came later, not the step of the walk
        old = was(rel, REPAIRED).replace("drop = Life.pose(m, pose, drop, dt, r.loco.phase)", "drop = Life.pose(m, pose, drop, dt)")
    assert old != new, f"{name} did not change: take it out"
    awake, asleep = SLEEP.get(name, ("", ""))
    known = {number(old), number(new)}
    if awake:
        assert old.count(awake) == new.count(awake) == 1, name
        known |= {number(old.replace(awake, asleep)), number(new.replace(awake, asleep))}
    rows.append(f'\t{{ where = "{where}", name = "{name}", known = {{ {", ".join(map(str, sorted(known)))} }}, awake = {quote(awake)}, asleep = {quote(asleep)},\n\t\ttext = {quote(new)} }},\n')

OUT.write_text('''-- Purpose: Siren's End people for the harbour turn (made by roblox/tools/build_install_harbour_people.py; do not edit).
--   Studio, EDIT mode, once, BEFORE the marker sirens_end.quay is set; safe to run again. Daily life stays as it is: off or on.
--   Looks first, then writes: if one script is not the one it expects, nothing at all is changed.
-- Dependencies: the lore system of Dec 23 2026. Report: ServerStorage.HarbourPeopleReport.
local WHERE = {
	shared = game:GetService("ReplicatedStorage"):FindFirstChild("Lore"),
	story = game:GetService("ServerStorage"):FindFirstChild("Lore"),
	server = game:GetService("ServerScriptService"),
	client = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts"),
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
	if not found or not table.find(s.known, number(found.Source)) then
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
local out = game:GetService("ServerStorage"):FindFirstChild("HarbourPeopleReport") or Instance.new("StringValue")
out.Name, out.Value, out.Parent = "HarbourPeopleReport", table.concat(report, "\\n"), game:GetService("ServerStorage")
print("[ElysiumLore] harbour people:\\n" .. out.Value)
''')
print(f"wrote {OUT.relative_to(ROOT.parent)} ({OUT.stat().st_size} bytes)")
