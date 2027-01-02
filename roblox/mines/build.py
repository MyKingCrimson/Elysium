#!/usr/bin/env python3
"""Puts the mines' code together.
  python3 build.py        changes the marked places in the older scripts of this repo and writes
                          ../install/install_mines.lua and ../install/arrange_mines.lua"""
import json, pathlib, sys
d = pathlib.Path(__file__).resolve().parent; repo = d.parent; sys.path.insert(0, str(repo / 'tools/mines'))
SITES = dict(delve='HearthholmDelve', lead='LeadCave', amethyst='AmethystCave', sapphire='SapphireCave', emerald='EmeraldCave', ruby='RubyCave', coal='CoalCave', bend_stair='DrownedStair', bend_gallery='AxholmGallery', bend_run='GalleryRun',
    way_shield='ShieldPool', way_cistern='RedCistern', way_root='RootWater', way_needle='NeedleLake', way_hoist='BucketWell')
FILES = [('ReplicatedStorage', 'ModuleScript', 'MineConfig', 'MineConfig.lua'), ('ReplicatedStorage', 'ModuleScript', 'MineRules', 'MineRules.lua')] + [('Data', 'ModuleScript', s, f'Data/{s}.lua') for s in SITES.values()] + [
    ('ServerScriptService', 'ModuleScript', 'MinePlace', 'MinePlace.lua'), ('ServerScriptService', 'ModuleScript', 'MineJoins', 'MineJoins.lua'), ('ServerScriptService', 'ModuleScript', 'MineWorks', 'MineWorks.lua'), ('ServerScriptService', 'ModuleScript', 'MineBreath', 'MineBreath.lua'), ('ServerScriptService', 'ModuleScript', 'FallRescue', 'FallRescue.lua'), ('StarterPlayerScripts', 'LocalScript', 'MineView', 'MineView.client.lua'), ('StarterPlayerScripts', 'LocalScript', 'BreathView', 'BreathView.client.lua')]
PATCHES = [
    ('CraftWorld', 'craft/CraftWorld.lua', "local caveSlot = 0\nlocal function caveOrigin()" , None),
    ('CraftWorld', 'craft/CraftWorld.lua', "-- the mine head on the surface: a timbered adit in a rocky outcrop; coal at the mouth\n", """-- [ElysiumMines] a refined mine takes the place of the old cave as soon as its model is in ServerStorage.MineModels.
-- With a mouth given by the map it stands under it and is walked into; without one it lies in the deep grid behind the old entrance.
W.activeShare = C.Caves.ActiveShare
local function refined()
	local m = game:GetService("ServerScriptService"):FindFirstChild("MinePlace")
	return m and ReplicatedStorage:FindFirstChild("Mines") and require(m) or nil
end
function W.buildRefined(site, entranceCF, rng)
	local MP = refined()
	if not (MP and MP.has(site.id)) then return nil end
	local rec = MP.build(site, W, entranceCF and caveOrigin() or nil, rng)
	if not rec then return nil end
	local way, special = rec.data.way, require(ReplicatedStorage.Mines.MineConfig).Inside[site.id]
	local from = special or { way[1][1], way[1][2] + 3.2, way[1][3] }
	local look = special and { 0, from[2], 0 } or { way[2][1], from[2], way[2][3] }
	local inside = rec.origin * CFrame.lookAt(Vector3.new(from[1], from[2], from[3]), Vector3.new(look[1], look[2], look[3]))
	if entranceCF then
		local lever = part({ Name = "WayOut", Size = Vector3.new(1, 1, 1), CFrame = inside * CFrame.new(0, 0, 4), Transparency = 1, CanCollide = false, CanQuery = false, Parent = rec.model })
		local pr = Instance.new("ProximityPrompt")
		pr.ActionText = "Go back out"
		pr.ObjectText = site.name
		pr.MaxActivationDistance = 9
		pr.RequiresLineOfSight = false
		pr.Parent = lever
		lever:SetAttribute("CaveExit", site.id)
	end
	W.caves[site.id] = { entrance = entranceCF or inside, inside = inside, zones = {}, name = site.name, origin = rec.origin.Position, cavs = {},
		minLevel = (C.Caves.Types[site.cave] or {}).minLevel }
	return rec
end
-- [ElysiumMines] end

-- the mine head on the surface: a timbered adit in a rocky outcrop; coal at the mouth
"""),
    ('CraftWorld', 'craft/CraftWorld.lua', """				local pos
				if site.live and site.anchor then
""", """				local MP = refined() -- [ElysiumMines]
				if MP and MP.has(site.id) and MP.placed(site.id, W) then
					W.buildRefined(site, nil, rng)
					table.insert(report, "mine " .. site.id .. " stands under its mouth")
					return
				end
				local pos
				if site.live and site.anchor then
"""),
    ('CraftWorld', 'craft/CraftWorld.lua', "					W.buildCave(site, entryCF)\n", "					if not W.buildRefined(site, entryCF, rng) then W.buildCave(site, entryCF) end -- [ElysiumMines]\n"),
    ('CraftServer', 'craft/CraftServer.lua', "ReplicatedStorage:SetAttribute(\"CraftReady\", true)\n", """-- [ElysiumMines] lifts, gates, bridges and water of the refined mines
if ReplicatedStorage:FindFirstChild("Mines") and SSS:FindFirstChild("MineWorks") then
	local ok, err = pcall(function() require(SSS.MineWorks).start(S) end)
	if not ok then warn("[Mines] " .. tostring(err)) end
end
ReplicatedStorage:SetAttribute("CraftReady", true)
"""),
    ('CraftClient', 'craft/CraftClient.lua', """player:GetAttributeChangedSignal("InCave"):Connect(function()
	applyCave(player:GetAttribute("InCave") ~= nil)
end)
applyCave(player:GetAttribute("InCave") ~= nil)
""", """-- [ElysiumMines] a refined mine brings its own light (MineView)
local function oldCave()
	local id = player:GetAttribute("InCave")
	if type(id) ~= "string" then return id ~= nil end
	local refined, ways = workspace:FindFirstChild("Mines"), workspace:FindFirstChild("Passages")
	return not (refined and refined:FindFirstChild(id) or ways and ways:FindFirstChild(id))
end
player:GetAttributeChangedSignal("InCave"):Connect(function()
	if not saved and player:GetAttribute("InCave") == "Below" and player:GetAttribute("UnderSea") then return end -- on foot through a mine: the sea has its light already
	applyCave(oldCave())
end)
applyCave(oldCave())
"""),
    ('AdminServer', 'src/server/AdminServer.server.lua', "local lastCall = {}\nlocal function invoke(player, action, a, b)\n", """-- [ElysiumMines] go into a refined mine, work its lifts, gates and water without level or pickaxe
handlers.Mines = function(player, op, args)
	local hook = ServerStorage:FindFirstChild("MineAdmin")
	if not hook then return { ok = false, msg = "No refined mine stands in this world yet." } end
	return hook:Invoke(player, op, type(args) == "table" and args or {})
end

local lastCall = {}
local function invoke(player, action, a, b)
"""),
    ('AdminServer', 'src/server/AdminServer.server.lua', "		lore = loreCatalog(),\n", "		lore = loreCatalog(),\n		mines = ServerStorage:FindFirstChild(\"MineAdmin\") and ServerStorage.MineAdmin:Invoke(nil, \"list\", {}).list or nil, -- [ElysiumMines]\n"),
    ('AdminClient', 'src/client/AdminClient.client.lua', """	end -- [ElysiumLore] end
""", """	end -- [ElysiumLore] end
	-- [ElysiumMines] every refined mine with everything that moves in it
	if cat.mines and #cat.mines > 0 then
		local ml = scroller(addTab("Mines", 10), { Size = UDim2.fromScale(1, 1) })
		local o = 0
		for _, m in ipairs(cat.mines) do
			o += 1
			row(ml, m.name, nil, "GO TO ITS MOUTH, OR TO ITS LAST PLACE", {
				{ text = "Go", width = 64, variant = "primary", onClick = function() call("Mines", "go", { site = m.id }) end },
				{ text = "Deep", width = 70, onClick = function() call("Mines", "go", { site = m.id, deep = true }) end },
				{ text = "Forget", width = 74, onClick = function() call("Mines", "forget", { site = m.id }) end },
			}, o)
			for _, w in ipairs(m.works) do
				o += 1
				row(ml, m.name .. ": " .. w.name, nil, "OPEN OR CLOSE IT, WITHOUT LEVEL OR PICKAXE", {
					{ text = "Open", width = 70, onClick = function() call("Mines", "work", { site = m.id, id = w.id, open = true }) end },
					{ text = "Close", width = 74, onClick = function() call("Mines", "work", { site = m.id, id = w.id, open = false }) end },
				}, o)
			end
			if m.breath then
				o += 1
				row(ml, m.name .. ": the mountain's breath", nil, "RUMBLES, THEN CARRIES UP WHOEVER STANDS IN THE CHIMNEY", {
					{ text = "Now", width = 64, onClick = function() call("Mines", "breath", { site = m.id }) end },
				}, o)
			end
		end
	end -- [ElysiumMines] end
"""),
]
PATCHES = [p for p in PATCHES if p[3]]


def long(s):
    n = 4
    while ']' + '=' * n + ']' in s: n += 1
    return f"[{'=' * n}[\n{s}]{'=' * n}]"


for name, path, a, b in PATCHES:
    f = repo / path; raw = f.read_bytes().decode('utf-8'); crlf = '\r\n' in raw; s = raw.replace('\r\n', '\n')
    if b in s: continue
    if s.count(a) != 1: raise SystemExit(f'{path}: found {s.count(a)} times: {a[:70]!r}')
    s = s.replace(a, b); f.write_bytes((s.replace('\n', '\r\n') if crlf else s).encode('utf-8')); print('changed', path)
from sites import SITES_
num = lambda q: ('%.2f' % q).rstrip('0').rstrip('.')
spots = {SITES[k]: v for k, v in SITES_.items() if 'outline' in v}
c = (d / 'MineConfig.lua').read_text(); a = c.index('G.Spots = {'); b = c.index('}\n', c.index('\n', a) if c[a:].startswith('G.Spots = {\n') else a) + 2
c = c[:a] + 'G.Spots = {\n' + ''.join(f"\t{k} = {{ {', '.join(num(q) for q in v['o'])}, {v['q']} }},\n" for k, v in spots.items()) + '}\n' + c[b:]; (d / 'MineConfig.lua').write_text(c)
# the hole in the ground, in the mine's studs with y up: z = -y of the model
L = ''.join(f"\t{k} = {{ at = {{ {', '.join(num(q) for q in v['o'])}, {v['q']} }}, outline = {{ {num(v['outline'][0])}, {num(v['outline'][1])}, {num(-v['outline'][3])}, {num(-v['outline'][2])} }}{', old = ' + chr(34) + v['old'] + chr(34) if v.get('old') else ''} }},\n" for k, v in spots.items())
F = (d / 'fit-template.lua').read_text().replace('--SPOTS--', 'local SPOTS = { -- from tools/mines/sites.py\n' + L + '}'); (repo / 'install/fit_ground.lua').write_text(F); print('fit_ground.lua', len(F))
T = (d / 'install-template.lua').read_text()
T = T.replace('--FILES--', '\n'.join(f'\t{{ "{at}", "{cls}", "{name}", {long((d / f).read_text())} }},' for at, cls, name, f in FILES if at != 'Data'))
T = T.replace('--PATCHES--', '\n'.join(f'\t{{ "{name}", {long(a)}, {long(b)} }},' for name, _, a, b in PATCHES))
(repo / 'install/install_mines.lua').write_text(T); print('install_mines.lua', len(T))
B = '''-- Elysium mines, step 1b: places, movements, hollows and water of the seven mines (made from the models). Run after install_mines.lua. Safe to run again.
local FILES = {
%s
}
local home = game:GetService("ReplicatedStorage"):FindFirstChild("Mines")
if not home then
	warn("[mines] run install_mines.lua first")
	return
end
local data = home:FindFirstChild("Data")
if not data then
	data = Instance.new("Folder")
	data.Name = "Data"
	data.Parent = home
end
for _, f in ipairs(FILES) do
	local s = data:FindFirstChild(f[1])
	if not s then
		s = Instance.new("ModuleScript")
		s.Name = f[1]
		s.Parent = data
	end
	s.Source = f[2]
end
print("[mines] data of " .. #FILES .. " mines is in")
''' % '\n'.join(f'\t{{ "{name}", {long((d / f).read_text())} }},' for at, cls, name, f in FILES if at == 'Data')
(repo / 'install/install_mines_data.lua').write_text(B); print('install_mines_data.lua', len(B))
from mines import MINES, OUT
R = []
for m, site in SITES.items():
    J = json.load(open(f'{OUT}/{m}/{site}.json')); g = lambda v: ('%.3f' % v).rstrip('0').rstrip('.')
    R.append(f'\t{site} = {{\n' + '\n'.join('\t\t{ "%s", "%s", %s%s },' % (p['name'], p['mat'], ', '.join(g(v) for v in [*p['at'], *p['size']]), f', "{p["move"]}"' if p.get('move') else '') for p in J['parts']) + '\n\t},')
A = (d / 'arrange-template.lua').read_text().replace('--PARTS--', '\n'.join(R)); (repo / 'install/arrange_mines.lua').write_text(A); print('arrange_mines.lua', len(A))
