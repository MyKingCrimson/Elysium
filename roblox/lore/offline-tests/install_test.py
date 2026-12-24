"""Runs install/install_lore.lua over a stand-in place that still holds an older install, and checks that no story
module is left where players can read it.

Usage: python3 roblox/lore/offline-tests/install_test.py <luau binary>
"""
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
STUB = r'''
local Node = {}
Node.__index = function(t, k) return Node[k] end
local function new(cls, name) return setmetatable({ ClassName = cls, Name = name or cls, kids = {} }, Node) end
Node.__newindex = function(t, k, v)
	rawset(t, k, v)
	if k == "Parent" and v then table.insert(v.kids, t) end
end
function Node:FindFirstChild(n) for _, c in ipairs(self.kids) do if c.Name == n then return c end end return nil end
Node.WaitForChild = Node.FindFirstChild
function Node:GetChildren() return table.clone(self.kids) end
function Node:Destroy() local p = self.Parent table.remove(p.kids, table.find(p.kids, self)) end
Instance = { new = new }
local services = {}
game = { GetService = function(_, n) services[n] = services[n] or new("Service", n) return services[n] end }
local function put(parent, cls, name) local c = new(cls, name) c.Parent = parent return c end
local RS = game:GetService("ReplicatedStorage")
put(RS, "ModuleScript", "HairData")
put(game:GetService("StarterPlayer"), "Folder", "StarterPlayerScripts")
local old = put(RS, "Folder", "Lore")
put(put(put(old, "Folder", "Data"), "Folder", "orchard"), "ModuleScript", "Q_ThirtyNames")
for _, n in ipairs({ "LoreConfig", "LoreRegistry", "NpcWorld", "LoreItems" }) do put(old, "ModuleScript", n) end
'''
CHECK = r'''
local names = {}
for _, c in ipairs(old.kids) do table.insert(names, c.Name) end
table.sort(names)
assert(table.concat(names, " ") == "LifeActs LifeCraft LifeCraftFour LifeCraftThree LifeCraftTwo LifeData LifeFx LifeHands LifeMaps LifePath LifeProps LifeShow LifeWork LoreItems LoreUiConfig", "ReplicatedStorage.Lore holds: " .. table.concat(names, " "))
local story = game:GetService("ServerStorage"):FindFirstChild("Lore")
assert(story.Data == nil and story:FindFirstChild("Data"):FindFirstChild("orchard"):FindFirstChild("Q_ThirtyNames"), "story not on the server")
assert(story:FindFirstChild("LoreRegistry") and story:FindFirstChild("LoreConfig"), "registry not on the server")
-- nothing that reaches players may carry writers' sources, notes or conditions
local client = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts"):FindFirstChild("LoreClient")
local sent = table.clone(old.kids)
table.insert(sent, client)
for _, m in ipairs(sent) do
	for _, w in ipairs({ "src =", "notes =", "canon =", "Changeling", "DM notes", "LoreRegistry", "ServerStorage", "Sanguinius" }) do
		assert(not string.find(m.Source, w, 1, true), m.Name .. " mentions " .. w)
	end
end
'''
install = (ROOT / "install/install_lore.lua").read_text()
runs = "\n".join(f"do local function run()\n{install}\nend run() end" for _ in range(2))
with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
    f.write(STUB + runs + CHECK + 'print("INSTALL OK")')
done = subprocess.run([sys.argv[1], f.name], capture_output=True, text=True)
print("\n".join(l for l in (done.stdout + done.stderr).splitlines() if "MISSING" not in l)[-1500:])
sys.exit(done.returncode)
