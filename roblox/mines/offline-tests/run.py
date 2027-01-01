#!/usr/bin/env python3
"""The mines' server code without Studio.   python3 run.py /path/to/luau"""
import pathlib, re, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; src = here.parent; T = lambda p: p.read_text()
every = sorted(p.stem for p in (src / 'Data').glob('*.lua')); ways = ['AxholmGallery', 'BucketWell', 'DrownedStair', 'GalleryRun', 'NeedleLake', 'RedCistern', 'RootWater', 'ShieldPool']; sites = [s for s in every if s not in ways]; arr = T(src.parent / 'install/arrange_mines.lua'); a = arr.index('local PARTS = {'); b = arr.index('local ServerStorage')
ores = re.findall(r'^\t(\w+) = \{ name = "[^"]+", lvl', T(src.parent / 'craft/CraftConfig.lua'), re.M)
s = T(here / 'world.luau') + '\nMODS = {}\n'
for n in ['MineConfig', 'MineRules', 'MinePlace', 'MineJoins', 'MineWorks', 'FallRescue']: s += f'MODS.{n} = function()\n{T(src / (n + ".lua"))}\nend\n'
s += f'MODS.MineView = function()\n{T(src / "MineView.client.lua")}\nend\n'
for n in every: s += f'MODS.{n} = function()\n{T(src / "Data" / (n + ".lua"))}\nend\n'
s += arr[a:b].replace('local PARTS', 'PARTS') + '\nfunction ARRANGE()\n' + arr[b:] + '\nend\nSITES = { ' + ', '.join(f'"{n}"' for n in sites) + ' }\nWAYS = { ' + ', '.join(f'"{n}"' for n in ways) + ' }\nORES = { ' + ', '.join(f'{o} = true' for o in ores) + ' }\n' + T(here / 'test.luau')
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f: f.write(s.replace('--!strict', ''))
r = subprocess.run([sys.argv[1] if len(sys.argv) > 1 else 'luau', f.name], capture_output=True, text=True); out = r.stdout + r.stderr; print(out[-16000:]); sys.exit(0 if ' 0 failed' in out else 1)
