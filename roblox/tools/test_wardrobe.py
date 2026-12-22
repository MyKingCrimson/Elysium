"""Offline test of the server Wardrobe module (claim, wear, break, swap, mend costs, cap, save round trip).

Purpose: checks src/server/Wardrobe.lua with stubbed Roblox services, before a Studio turn.
Dependencies: the Luau CLI (luau-lang/luau releases). Usage: python3 tools/test_wardrobe.py /path/to/luau
Public API: none (prints "N passed, M failed", exits 1 on a failure).
"""
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
HARNESS = r'''
local CFG = (function() %s end)()
local ITEMS = { Items = setmetatable({ LinenShirt = {name="Linen", slot="Underarmor"}, Gambeson = {name="Gambeson", slot="Underarmor"}, Comp_ClothWrap = {name="Cloth wrap"}, Comp_LeatherStrap={name="Strap"}, Sword={name="Sword", slot="MainHand"} },
  { __index = function(t, k) local b = string.match(k, "^(%%w+)@") return b and rawget(t, b) or nil end }) }
local Recipes = { get = function(id) if id == "Crafting:Gambeson" then return { materials = { {item="Comp_ClothWrap", qty=8}, {item="Comp_LeatherStrap", qty=2} } } end end }
local RS = { WaitForChild = function(_, n) return n end, FindFirstChild = function(_, n) if n == "Craft" then return { FindFirstChild = function() return { IsA = function() return true end, __r = true } end } end end }
game = { GetService = function() return RS end }
local realRequire = require
require = function(x) if x == "WardrobeConfig" then return CFG elseif x == "ItemData" then return ITEMS elseif type(x) == "table" and x.__r then return Recipes end return realRequire(x) end
local W = (function() %s end)()
''' + r'''local pass, fail = 0, 0
local function check(n, c) if c then pass += 1 else fail += 1 print("FAIL " .. n) end end
local c = { equipment = { Underarmor = { id = "LinenShirt" } }, inv = { bag = { { id = "Comp_ClothWrap", count = 10 }, { id = "Comp_LeatherStrap", count = 1 } }, bar = {} } }
check("isUnder", W.isUnder("Gambeson@Fine") and not W.isUnder("Sword"))
check("claim", W.claim(c, "Gambeson@Fine", 1) == 0 and #c.wardrobe == 1)
local e
for i = 1, 100 do local r = W.wear(c, 5) if r == "broke" then e = r break end end
check("wear breaks", e == "broke" and c.equipment.Underarmor.dur == 0)
local l = W.list(c)
check("list worn cost", l.worn.cost ~= nil and l.owned[1].cost == nil)
check("swap", (W.swap(c, 1)) and c.equipment.Underarmor.id == "Gambeson@Fine" and c.wardrobe[1].id == "LinenShirt")
c.equipment.Underarmor.dur = 50
local cost = W.repairCost(c, 0)
check("cost half of half", cost[1][1] == "Comp_ClothWrap" and cost[1][2] == 2 and cost[2][2] == 1)
check("repair", (W.repair(c, 0)) and c.equipment.Underarmor.dur == 100 and c.inv.bag[1].count == 8 and c.inv.bag[2] == false)
check("broken linen repair (fallback)", W.repairCost(c, 1)[1][2] == 2)
check("wear update leaves the owned out", W.list(c, true).owned == nil and W.list(c, true).worn ~= nil)
for i = 1, CFG.WardrobeSize + 6 do W.claim(c, "LinenShirt", 1) end
check("wardrobe cap", #c.wardrobe == CFG.WardrobeSize)
local p = W.pack(c) local c2 = { equipment = { Underarmor = {id="LinenShirt"} }, inv = { bag = {}, bar = {} } }
W.unpack(c2, p)
check("pack round trip", #c2.wardrobe == #c.wardrobe)
print(pass .. " passed, " .. fail .. " failed")
'''


def main():
    cfg = (ROOT / "src/shared/WardrobeConfig.lua").read_text().replace("--!strict", "")
    cfg = cfg.replace("Enum.KeyCode.U", '"U"').replace("Enum.KeyCode.ButtonY", '"Y"').replace("Vector2.new(0, 76)", "0")
    ward = (ROOT / "src/server/Wardrobe.lua").read_text().replace("--!strict", "")
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
        f.write(HARNESS % (cfg, ward))
    out = subprocess.run([sys.argv[1], f.name], capture_output=True, text=True)
    print(out.stdout + out.stderr)
    sys.exit(0 if " 0 failed" in out.stdout else 1)


if __name__ == "__main__":
    main()
