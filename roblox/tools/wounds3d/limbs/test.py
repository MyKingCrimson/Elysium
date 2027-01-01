"""python3 test.py LUAU WORKTREE_OF_PR_53 SCRIPTS   SCRIPTS: the place's scripts after the patches (build.py writes them). Runs the limb rules of PR 53 and ours on them."""
import pathlib, subprocess, sys, tempfile
luau, tree, scripts = sys.argv[1], pathlib.Path(sys.argv[2]) / 'roblox', pathlib.Path(sys.argv[3])
lab = tree / 'tools/animlab'; here = pathlib.Path(__file__).resolve().parent; bad = 0
cards = 'MODS["CardEffects"]=function(script) return { healed=function() end, stubborn=function() return 0 end, breaks=function() return true end } end\n'
for test in (lab / 'limb_test.luau', here / 'cause_test.luau'):
    s = 'CLOCK=os.clock\n' + cards + ''.join(f'MODS["{m}"]=function(script)\n{(scripts / f"{d}.{m}.lua").read_text()}\nend\n' for m, d in (('LimbData', 'ReplicatedStorage'), ('LimbService', 'ServerScriptService')))
    s += (lab / 'engine.luau').read_text() + '\nCACHE.LimbService = nil\n' + test.read_text()
    with tempfile.TemporaryDirectory() as t:
        f = pathlib.Path(t) / 'x.luau'; f.write_text(s)
        r = subprocess.run([sys.executable, str(lab / 'run.py'), luau, str(tree), str(f)], capture_output=True, text=True)
    print((r.stdout + r.stderr)[-900:]); bad += 'all ok' not in r.stdout
sys.exit(bad)
