#!/usr/bin/env python3
"""cave-lids.json + the changed scripts -> ../install/cave_doors.lua.   python3 build_cavedoors.py"""
import json, pathlib, subprocess, difflib
here = pathlib.Path(__file__).resolve().parent; BEFORE = '838699ea'  # as lift_stop.lua leaves them
n = lambda x: ('%.2f' % x).rstrip('0').rstrip('.') if x else '0'; q = lambda s: '[==[\n' + s + ']==]'; P = []
for path, f in (('ReplicatedStorage.Mines.MineConfig', 'MineConfig.lua'), ('ServerScriptService.MinePlace', 'MinePlace.lua')):
    a = subprocess.run(['git', 'show', f'{BEFORE}:./{f}'], cwd=here, capture_output=True, text=True, check=True).stdout.splitlines(True); b = (here / f).read_text().splitlines(True); R = []
    for tag, i, j, k, l in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if tag == 'equal': continue
        if R and i - R[-1][1] < 6: R[-1][1], R[-1][3] = j, l
        else: R.append([i, j, k, l])
    for i, j, k, l in R:
        g = 1
        while True:
            x, y = ''.join(a[max(0, i - g):j + g]), ''.join(b[max(0, k - g):l + g])
            if ''.join(a).count(x) == 1 and ''.join(b).count(y) == 1: break
            g += 1
        P.append((path, x, y))
T = 'ServerScriptService.TravelService'  # belongs to the admin menu: only these three places
P.append((T, 'hook: { any }? }\n', 'hook: { any }?, set: CFrame? }\n'))
P.append((T, '''	for _, cave in map.CaveEntrances:GetChildren() do
		local part = cave:FindFirstChildWhichIsA("BasePart", true)
		if part then
			local cf = if cave:IsA("Model") then cave:GetPivot() else part.CFrame
			add(caves, { id = cave.Name, name = spaced(cave.Name), note = "CAVE MOUTH", rise = CONFIG.caveRise, at = cf.Position, inner = 24, look = cf.Position, own = cave })
		end
	end
''', '''	-- every cave by its real door, on a spot that was walked; the last three old mines stand where the world put them at its start
	local mines = ReplicatedStorage:FindFirstChild("Mines")
	local stands = if mines and mines:FindFirstChild("MineConfig") then (require(mines.MineConfig) :: any).Stands else {}
	for id, s in stands do
		local eye = Vector3.new(s[1], s[2] + 3.2, s[3])
		add(caves, { id = id, name = spaced(id), note = "CAVE MOUTH", at = eye, inner = 0, set = CFrame.lookAt(eye, Vector3.new(s[4], eye.Y, s[6])) })
	end
	local old = workspace:FindFirstChild("CraftWorld") and workspace.CraftWorld:FindFirstChild("Entrances")
	for _, d in if old then old:GetDescendants() else {} do
		local id = if d:IsA("BasePart") and d.Name == "Mouth" then d:GetAttribute("CaveEntrance") else nil
		if id and not stands[id] then
			local foot = (d.CFrame * CFrame.new(0, -5.2, 15)).Position
			add(caves, { id = id, name = spaced(id), note = "CAVE MOUTH", at = foot, inner = 0, rise = CONFIG.caveRise, look = d.Position, own = d.Parent })
		end
	end
'''))
P.append((T, '''	if not p or p.hook then
		return nil
	end
''', '''	if not p or p.hook then
		return nil
	end
	if p.set then
		return p.set
	end
'''))
M = 'ServerScriptService.MiningService'  # a closed way says so, and how far one still has to go; it does not name what lies behind
P.append((M, '''		S.notify(player, ("You need Mining %d to find your way in here."):format(cave.minLevel))
''', '''		S.notify(player, ("The way on is closed to you: the rock only opens to a miner of level %d. Your Mining is %d."):format(cave.minLevel, S.level(player, "Mining")))
'''))
for _, x, y in P: assert y not in x
L = json.loads((here / 'cave-lids.json').read_text())
data = ''.join(f'\t{s} = {{ ' + ', '.join('{ ' + ', '.join(map(n, b)) + ' }' for b in l) + ' },\n' for s, l in L.items())
text = (here / 'cavedoors-template.lua').read_text().replace('--DATA\n', data).replace('--PATCHES\n', ''.join(f'\t{{ "{p}", {q(x)}, {q(y)} }},\n' for p, x, y in P))
(here.parent / 'install/cave_doors.lua').write_text(text); print(len(text), 'characters,', len(P), 'changes,', sum(map(len, L.values())), 'lids')
