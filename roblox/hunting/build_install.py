#!/usr/bin/env python3
"""Builds roblox/install/install_hunt.lua and undo_hunt.lua from patches_hunt.py with the shared builder (roblox/loot/build_install.py),
plus the one thing it does not do: the folder ReplicatedStorage.Hunting. python3 roblox/hunting/build_install.py [--dry <folder of live scripts> [--out <folder>]]"""
import pathlib, runpy, sys
here = pathlib.Path(__file__).resolve().parent
sys.argv[1:1] = ['--set', 'hunting:patches_hunt']
if '--dry' in sys.argv:  # the builder wants --dry first
    i = sys.argv.index('--dry'); d = sys.argv[i:i + 2]; del sys.argv[i:i + 2]; sys.argv[1:1] = d
    i = sys.argv.index('--set'); s = sys.argv[i:i + 2]; del sys.argv[i:i + 2]; sys.argv += s
runpy.run_path(str(here.parent / 'loot/build_install.py'), run_name='__main__')
out = here.parent / 'install'
def put(name, before, line):
    f = out / name; t = f.read_text(); assert t.count(before) == 1, (name, before)
    f.write_text(t.replace(before, line + before))
put('install_hunt.lua', '\n-- 3. new scripts', '\nif not game:GetService("ReplicatedStorage"):FindFirstChild("Hunting") then\n\tlocal f = Instance.new("Folder")\n\tf.Name = "Hunting"\n\tf.Parent = game:GetService("ReplicatedStorage")\nend')
put('undo_hunt.lua', '\nbackup:Destroy()\n', '\nlocal f = game:GetService("ReplicatedStorage"):FindFirstChild("Hunting")\nif f and #f:GetChildren() == 0 then f:Destroy() end')
