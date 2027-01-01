"""python3 roblox/safety/tests/run.py [luau]: FallRescue in a made-up world, outside Studio."""
import sys, subprocess, tempfile, pathlib
here = pathlib.Path(__file__).resolve().parent; luau = sys.argv[1] if len(sys.argv) > 1 else '/tmp/luau/luau'
src = (here.parent/'FallRescue.lua').read_text().replace('--!strict', '')
t = (here/'rescue.test.luau').read_text().replace('--@MODULE', 'local function MODULE(script)\n'+src+'\nend')
f = tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False); f.write(t); f.close(); sys.exit(subprocess.call([luau, f.name]))
