"""Runs service_test.luau, then crew_test.luau (or the one named): the server modules as they are, on ui-lab/roblox_stub.luau. Usage: python3 roblox/ships/offline-tests/run_service.py [crew_test]"""
import os, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); SHIPS = os.path.dirname(HERE)
read = lambda p: open(p, encoding='utf-8').read().replace('--!strict', '')
wrap = lambda s: '(function()\n' + s + '\nend)'
out = [read(SHIPS + '/ui-lab/roblox_stub.luau').replace('function require(module)\n', 'function require(module)\n\tif type(module) == "string" then module = { Name = module:match("[%w_]+$") } end\n')]
out.append('CLOCK = 1000 os = setmetatable({ clock = function() return CLOCK end, time = function() return math.floor(CLOCK) end }, { __index = os }) rawset(workspace, "GetServerTimeNow", function() return CLOCK end) rawset(workspace, "Raycast", function() return nil end)')
shared = ['ShipConfig', 'ShipSim', 'ShipGunnery', 'ShipDamage', 'ShipWhirl', 'ShipWorld', 'ShipCaptain', 'ShipDeck', 'ShipGuard', 'Muster', 'CompanyData', 'Company', 'BelowRocks', 'ShipWaters', 'HarbourBerths']
for n in shared + ['ShipService', 'MusterService', 'CompanyService']:
    out.append('MODS[%r] = %s' % (n, wrap(read(SHIPS + '/' + n + '.lua'))))
out.append('''do -- where each one lives in the game
	local rs, sss = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
	local ships = Instance.new("Folder", rs) ships.Name = "Ships"
	for _, n in {%s} do rs:FindFirstChild(n).Parent = ships end
	MODS.CraftService = true
	MODS.OilService = function() -- the burning sea stands in: it only passes on what a test fires
		OIL = OIL or { Touched = Instance.new("BindableEvent").Event, heat = function() return 0 end }
		return OIL
	end
	for _, n in { "ShipService", "MusterService", "CompanyService", "CraftService", "OilService" } do rs:FindFirstChild(n).Parent = sss end
	game:GetService("Lighting").ClockTime = 12
end''' % ', '.join('"%s"' % n for n in shared))
out.append('STAND = ' + wrap(read(HERE + '/sea_standin.lua')) + '()')
out.append('WATER = ' + wrap(read(HERE + '/whirl_water.lua')) + '()')
out.append('''MODS.Sea = function() local s = STAND.make("rough") s = WATER.over({ height = s.height }, 60000, 0)
	return { whirl = s.whirl, covers = function() return true end, height = s.height, bed = s.ground, current = s.current or function() return 0, 0 end, depth = function() return 60 end, level = function() return 0 end, deepness = function() return 0.6 end, shore = function() return 200, 1, 0 end, region = function() return "orchard", 1 end } end''')
out.append('MODS.SeaConfig = function() return { SunlessOurs = true, Whirls = { upper = { x = 60000, z = 0, reach = 2400 } } } end')
bad = 0
for test in sys.argv[1:] or ['service_test', 'crew_test']:
    f = os.path.join(tempfile.mkdtemp(), test + '.luau'); open(f, 'w').write('\n'.join(out + [read(HERE + '/' + test + '.luau')]))
    r = subprocess.run(['luau', f], capture_output=True, text=True); print(r.stdout + r.stderr); print(f if r.returncode else ''); bad = bad or r.returncode or 'ALL OK' not in r.stdout
sys.exit(bad)
