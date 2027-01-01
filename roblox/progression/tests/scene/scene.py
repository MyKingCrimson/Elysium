#!/usr/bin/env python3
"""Draws the cooking in the world without Roblox: the real CookModels, CampModels, StancePoses, CookScene put the parts, three.js draws them.
scene.py <live scripts> <folder with node_modules/three> <out.jpg> <dish id> <good turns> <seconds after the last> [end] [camp] [WxH] [high: eye, look, fov] [set=<folder with the carved pieces as fbx and png>]
scene.py <live scripts> models: every model is built once for every dish; a colour or a size that is missing stops it, as Studio would."""
import json, pathlib, re, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parents[1]
models = sys.argv[2:3] == ['models']
live, three, out, dish, good, last = sys.argv[1:7] if not models else [sys.argv[1], '', '', 'Meal_stew_Deer', '0', '0']; rest = (['set=x'] if sys.argv[3:4] == ['set'] else []) if models else sys.argv[7:]; end = 'end' in rest
size = next((x for x in rest if re.fullmatch(r'\d+x\d+', x)), '1600x900'); carved = next((x[4:] for x in rest if x.startswith('set=')), ''); eye = next((x for x in rest if x.startswith('eye=')), '')
mods = {m: (root / f / (m + '.lua')).read_text() for f, ms in {'shared': ['CookConfig', 'StancePoses', 'CookScene', 'BodyConfig', 'CampConfig'], 'server': ['CookModels', 'CampModels', 'CampSet']}.items() for m in ms}
mods['QualityService'] = 'LEVEL = 3 return { GetLevel = function() return LEVEL end, OnChanged = function(f) CHANGED = f end }'
mods['ElysiumTheme'] = (pathlib.Path(live) / 'ReplicatedStorage.ElysiumTheme.lua').read_text().replace('\r\n', '\n')
s = (here / 'rbx.luau').read_text() + '\nlocal MODS, CACHE = {}, {}\nscript = setmetatable({}, { __index = function(_, k) return k == "Parent" and { WaitForChild = function(_, n) return { __mod = n } end } or nil end })\nfunction require(x) local m = x.__mod if CACHE[m] == nil then CACHE[m] = MODS[m]() end return CACHE[m] end\n'
for m, src in mods.items(): s += 'MODS["%s"] = function()\n%s\nend\n' % (m, re.sub(r'^export type', 'type', src.replace('--!strict', ''), flags=re.M))
s += f'local DISH, GOOD, LAST, END, CARVED, CAMPED = "{dish}", {good}, {last}, {str(end).lower()}, {str(bool(carved)).lower()}, {str('camp' in rest).lower()}\n' + (here / ('models.luau' if models else 'cook.luau')).read_text()
f = pathlib.Path(tempfile.mkdtemp()) / 'scene.luau'; f.write_text(s)
r = subprocess.run(['/opt/luau/luau', str(f)], capture_output=True, text=True)
if r.returncode: sys.exit(r.stderr[-1500:] + str(f))
if models: sys.exit(print(r.stdout.strip()))
parts, info, emit = [], {}, []
for l in r.stdout.splitlines():
    a = l.split('\t')
    if a[0] == 'PART': parts.append(a[1:5] + [[float(x) for x in a[5].split(',')]])
    elif a[0] == 'EMIT': emit.append(json.loads(a[1]))
    elif a[0] in ('CAM', 'GOAL'): info[a[0]] = [float(x) for x in a[1].split(',')]
    else: print(l)
if eye: info['CAM'] = [float(x) for x in eye[4:].split(',')]
w, h = map(int, size.split('x')); job = {'parts': parts, 'cam': info['CAM'], 'goal': info['GOAL'], 'w': w, 'h': h, 'good': int(good), 'end': end, 'carved': bool(carved), 'emit': emit}
j = f.parent / 'job.json'; j.write_text(json.dumps(job)); print(len(parts), 'parts')
sys.exit(subprocess.call(['node', str(here / 'scene.js'), str(j), str(pathlib.Path(three).resolve()), out, carved]))
