"""Builds an installer + undo that changes grass scripts from one known text to another, line by line.
python3 build_grass_repair.py OLD_DIR NEW_DIR OUT_DIR <key> "<words>"   key names the backup folder (GrassBefore<key>) and the files.
Nothing is changed unless every text is exactly the known one. With "shapes [model.fbx]" after it the shapes whose lines differ in
GrassMeadowMeshes come from an imported model (MeshParts MW_<name> in Workspace) and take the place of the ones in GrassMeadowParts.
0-check-... looks at everything and changes nothing."""
import difflib, os, re, sys

OLD, NEW, OUT, KEY, WORDS = sys.argv[1:6]
SHAPES = sys.argv[6:7] == ["shapes"]
FBX = open(sys.argv[7], "rb").read() if len(sys.argv) > 7 else b""  # every shape in this file is taken over, also one whose line stayed the same
NAMES = ["GrassMeadow", "GrassRings", "GrassSystem", "GrassTouch", "GrassMeadowMeshes"]


def quote(t):
    k = 3
    while "]" + "=" * k + "]" in t: k += 1
    return "[" + "=" * k + "[\n" + t + "]" + "=" * k + "]"


def total(t):  # a sum that notices any changed byte
    a = b = 0
    for c in t.encode(): a = (a + c) % 65521; b = (b + a) % 65521
    return b * 65536 + a


def read(d, n):
    p = os.path.join(d, n + ".lua")
    if not os.path.exists(p): return None
    t = open(p, newline="").read().replace("\r\n", "\n")
    return t if t.endswith("\n") else t + "\n"


rows, used, news = [], [], {}
for n in NAMES:
    a, b = read(OLD, n), read(NEW, n)
    if a is None or b is None or a == b: continue
    used.append(n); news[n] = total(b)
    la, lb = a.splitlines(True), b.splitlines(True); steps = []
    for op, i1, i2, j1, j2 in difflib.SequenceMatcher(None, la, lb, autojunk=False).get_opcodes():
        if op != "equal": steps.append("{ %d, %d, %s }" % (i1, i2, quote("".join(lb[j1:j2])) if j2 > j1 else '""'))
    marks = ", ".join(str(total("".join(la[i:i + 20]))) for i in range(0, len(la), 20))  # every 20 lines, to say where a text differs
    rows.append("PATCH.%s = { Old = %d, New = %d, Marks = { %s }, Steps = {\n%s\n} }\n" % (n, total(a), total(b), marks, ",\n".join(steps)))

HEAD = '''if game:GetService("RunService"):IsRunning() then return "stopped, Play is running" end
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "stopped, this file is not the playtest: " .. game.Name end
local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local BAK = "GrassBefore%s"
''' % KEY
want = []
if SHAPES:
    a, b = read(OLD, "GrassMeadowMeshes"), read(NEW, "GrassMeadowMeshes")
    for x in b.split("\n"):
        m = re.match(r"\t(\w+) = \{ W = ([\d.]+), H = ([\d.]+), Size = Vector3.new\(([\d.]+), ([\d.]+), ([\d.]+)\)", x)
        if m and (("MW_" + m[1]).encode() + b"\x00\x01" in FBX if FBX else x not in a): w, h, i, j, k = map(float, m.groups()[1:]); want.append("\t%s = { %.3f, %.3f, %.3f },\n" % (m[1], w * i, h * j, w * k))
FIND = '''-- the new shapes, imported into Workspace
local WANT = {
''' + "".join(want) + '''}
local found, models, got, count, wrong = {}, {}, 0, 0, {}
local parts = RS:FindFirstChild("GrassMeadowParts")
if not parts then return "stopped, nothing changed: there are no grass shapes in this file" end
for n in WANT do
	count += 1
	if not parts:FindFirstChild(n) then return "stopped, nothing changed: GrassMeadowParts has no " .. n end
end
for _, d in workspace:GetDescendants() do
	local n = if d:IsA("MeshPart") then string.match(d.Name, "^MW_(%w+)$") else nil
	local w = n and WANT[n]
	if w and not found[n] then
		found[n] = d
		got += 1
		local z = d.Size
		if math.abs(z.X - w[1]) > 0.03 * w[1] + 0.01 or math.abs(z.Y - w[2]) > 0.03 * w[2] + 0.01 or math.abs(z.Z - w[3]) > 0.03 * w[3] + 0.01 then
			table.insert(wrong, string.format("%s %.2f %.2f %.2f", n, z.X, z.Y, z.Z))
		end
		local m = d:FindFirstAncestorOfClass("Model")
		if m and m ~= workspace then models[m] = true end
	end
end
if #wrong > 0 then return "stopped, nothing changed: wrong size (import scale?): " .. table.concat(wrong, "; ") end
if got < count and not CHECK then return "stopped, nothing changed: " .. got .. " of the " .. count .. " shapes are in Workspace, import the model file first" end
''' if SHAPES else ""
PUT = '''parts:Clone().Parent = bak
for n, d in found do
	for _, c in d:GetChildren() do c:Destroy() end
	parts[n]:Destroy()
	d.Name = n
	d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
	d.Color, d.Material = Color3.new(1, 1, 1), Enum.Material.Plaster
	pcall(function() d.CollisionFidelity = Enum.CollisionFidelity.Box end)
	pcall(function() d.RenderFidelity = Enum.RenderFidelity.Performance end)
	pcall(function() d.DoubleSided = false end)
	d.Parent = parts
end
for m in models do
	if m.Parent and not m:FindFirstChildWhichIsA("BasePart", true) then m:Destroy() end
end
table.insert(said, got .. " shapes")
''' if SHAPES else ""
LIST = "{ " + ", ".join('"%s"' % n for n in used) + " }"
low = KEY.lower()
NOTE = "FIRST import the model file into Workspace." if SHAPES else "No import, no upload."
body = (f'''-- Elysium playtest: {WORDS}. Edit mode. Undo: 2-undo-grass-{low}.lua. {NOTE}
-- GENERATED by roblox/tools/grass/build_grass_repair.py.
''' + HEAD + "local CHECK = %s\n" + "local PATCH = {}\n" + "".join(rows) + '''local function total(t)
	local a, b = 0, 0
	for i = 1, #t do a = (a + string.byte(t, i)) % 65521 b = (b + a) % 65521 end
	return b * 65536 + a
end
-- a text that is not the known one: how long it is and the first lines that differ, for the grass thread
local function differs(n, p, text)
	local lines = {}
	for line in string.gmatch(text, "[^\\n]*\\n") do table.insert(lines, line) end
	for i, mark in p.Marks do
		local part = table.concat(lines, "", math.min((i - 1) * 20 + 1, #lines + 1), math.min(i * 20, #lines))
		if total(part) ~= mark then return string.format("%s is not the known one: %d characters, %d lines, other from lines %d to %d on:\\n%s", n, #text, #lines, i * 20 - 19, i * 20, part) end
	end
	return string.format("%s is not the known one: %d characters, %d lines, longer at its end:\\n%s", n, #text, #lines, table.concat(lines, "", #p.Marks * 20 + 1, math.min(#lines, #p.Marks * 20 + 20)))
end
local NEW, done, all, unknown = {}, 0, 0, {}
for n, p in PATCH do
	all += 1
	local m = RS:FindFirstChild(n)
	if not m then return "stopped, nothing changed: there is no " .. n end
	local text = string.gsub(m.Source, "\\r\\n", "\\n")
	if string.sub(text, -1) ~= "\\n" then text ..= "\\n" end
	local sum = total(text)
	if sum == p.New then done += 1 continue end
	if sum ~= p.Old then table.insert(unknown, differs(n, p, text)) continue end
	local lines, out, at = {}, {}, 1
	for line in string.gmatch(text, "[^\\n]*\\n") do table.insert(lines, line) end
	for _, s in p.Steps do
		table.move(lines, at, s[1], #out + 1, out)
		table.insert(out, s[3])
		at = s[2] + 1
	end
	table.move(lines, at, #lines, #out + 1, out)
	local new = table.concat(out)
	if total(new) ~= p.New then return "stopped, nothing changed: " .. n .. " came out wrong" end
	NEW[n] = new
end
if #unknown > 0 then return "stopped, nothing changed: " .. table.concat(unknown, "\\n") end
if done == all then return "it is in already" end
if done > 0 or SS:FindFirstChild(BAK) then return "stopped, nothing changed: half of it is in, run the undo first" end
@@FIND@@if CHECK then return "fits, nothing changed" .. @@SAY@@ end
local bak, said = Instance.new("Folder"), {}
bak.Name = BAK
for n in NEW do RS[n]:Clone().Parent = bak end
@@PUT@@bak.Parent = SS
for n, text in NEW do
	RS[n].Source = text
	table.insert(said, n .. " " .. #RS[n].Source)
end
table.sort(said)
return "in: " .. table.concat(said, ", ")
''')
body = body.replace("@@FIND@@", FIND).replace("@@PUT@@", PUT).replace("@@SAY@@", '": " .. got .. " of " .. count .. " shapes are in Workspace"' if SHAPES else '""')
for name, flag in (("1-install", "false"), ("0-check", "true")):
    open(os.path.join(OUT, f"{name}-grass-{low}.lua"), "w").write(body.replace("local CHECK = %s", "local CHECK = " + flag))
open(os.path.join(OUT, f"2-undo-grass-{low}.lua"), "w").write(f'''-- Elysium playtest: takes out again: {WORDS}. Edit mode.
''' + HEAD + f'''local bak = SS:FindFirstChild(BAK)
if not bak then return "stopped, there is no backup " .. BAK end
for _, n in {LIST} do
	if not (RS:FindFirstChild(n) and bak:FindFirstChild(n)) then return "stopped, nothing changed: " .. n .. " is missing" end
end
local function total(t)
	local a, b = 0, 0
	for i = 1, #t do a = (a + string.byte(t, i)) % 65521 b = (b + a) % 65521 end
	return b * 65536 + a
end
for n, sum in {{ {", ".join(f"{n} = {s}" for n, s in news.items())} }} do
	local text = string.gsub(RS[n].Source, "\\r\\n", "\\n")
	if string.sub(text, -1) ~= "\\n" then text ..= "\\n" end
	if total(text) ~= sum then return "stopped, nothing changed: " .. n .. " was changed after this, undo the later step first" end
end
for _, n in {LIST} do RS[n].Source = bak[n].Source end
''' + ('''if not bak:FindFirstChild("GrassMeadowParts") then return "stopped: the old shapes are missing" end
RS.GrassMeadowParts:Destroy()
bak.GrassMeadowParts.Parent = RS
''' if SHAPES else "") + '''bak:Destroy()
return "taken out again"
''')
print(KEY, used, [os.path.getsize(os.path.join(OUT, f)) for f in sorted(os.listdir(OUT)) if f.endswith(".lua")])
