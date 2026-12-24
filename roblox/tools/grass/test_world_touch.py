#!/usr/bin/env python3
"""Offline checks of src/shared/WorldTouch.lua under the Luau command line tool.

    python3 roblox/tools/grass/test_world_touch.py [path to luau]
"""
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
MODULE = (ROOT / "src/shared/WorldTouch.lua").read_text().replace("--!strict", "").replace("export type", "type")

STUBS = """
local clock = 100
local os = { clock = function() return clock end }
local V = {}
V.__index = function(v, k)
	if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end
	if k == "Unit" then local m = v.Magnitude return V.new(v.X / m, v.Y / m, v.Z / m) end
	return nil
end
V.__sub = function(a, b) return V.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.new = function(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, V) end
local Vector3 = V
local function typeof(v) return getmetatable(v) == V and "Vector3" or type(v) end
local workspace = { CurrentCamera = { CFrame = { Position = V.new(0, 5, 0) } } }
local task = { spawn = function(fn, ...) return coroutine.resume(coroutine.create(fn), ...) end }
"""

TESTS = """
local fails, checks = 0, 0
local function check(ok, what)
	checks += 1
	if not ok then fails += 1 print("FAIL " .. what) end
end
local function near(a, b) return math.abs(a - b) < 1e-6 end
local at = V.new(0, 0, 0)

-- bad input
check(Touch.send("Nope", at) == nil, "unknown kind")
check(Touch.send("Cut", nil) == nil, "no position")
check(Touch.send("Cut", V.new(0 / 0, 0, 0)) == nil, "position that is not a number")
local odd = Touch.send("Cut", at, { Size = 0 / 0, Strength = "x", Seconds = -4, Length = math.huge })
check(odd and odd.size == 4 and odd.strength == 1 and odd.seconds == 0.05 and odd.length == 0, "bad options fall back")
check(Touch.send("Cut", at, { Size = 900 }).size == 12, "size is capped")
Touch.clear()

-- listeners: a broken one does not stop the others
local heard = {}
local stopBad = Touch.listen(function() error("broken") end)
local stop = Touch.listen(function(t, widened) table.insert(heard, { t, widened }) end)
local fire = Touch.send("Burn", at, { Size = 1.7, Seconds = 0.6, Id = "a" })
check(#heard == 1 and heard[1][1] == fire and heard[1][2] == false, "listener hears a touch")

-- one fire, three hits
check(near(Touch.reach(fire, clock), 0), "fire starts at nothing")
clock += 0.6
check(near(Touch.reach(fire, clock), 1.7), "first step done")
check(Touch.send("Burn", at, { Size = 2.7, Seconds = 0.7, Id = "a" }) == fire, "same Id widens")
check(#heard == 2 and heard[2][2] == true, "listener hears the widening")
check(near(Touch.reach(fire, clock), 1.7), "no jump when it widens")
local last = 0
for i = 1, 14 do
	clock += 0.05
	local r = Touch.reach(fire, clock)
	check(r >= last, "reach never shrinks")
	last = r
end
check(near(last, 2.7), "second step done")
clock += 0.1
Touch.send("Burn", at, { Size = 2, Id = "a" })
check(near(Touch.reach(fire, clock + 9), 2.7), "a smaller hit does not shrink it")
check(#Touch.live(clock) == 1, "still one fire")
check(Touch.send("Burn", V.new(9, 0, 0), { Id = "b" }) ~= fire and #Touch.live(clock) == 2, "another Id is another fire")
clock += 60
check(#Touch.live(clock) == 0, "forgotten in time")
check(Touch.send("Burn", at, { Id = "a" }) ~= fire, "a dead fire is not widened")
stopBad() stop()
local before = #heard
Touch.send("Cut", at)
check(#heard == before, "stopped listener hears nothing")
Touch.clear()

-- edges
local ring = Touch.send("Blast", at, { Size = 9 })
check(near(Touch.field(ring, 3, 4), 5), "a ring is round")
local burn = Touch.send("Burn", at, { Size = 5 })
local lo, hi = 9, 0
for i = 0, 359 do
	local a = math.rad(i)
	local f = Touch.field(burn, 4 * math.cos(a), 4 * math.sin(a))
	lo, hi = math.min(lo, f), math.max(hi, f)
end
check(lo > 3 and lo < 3.9 and hi > 4.1 and hi < 5, "a fire's edge is uneven, not wild")
check(near(Touch.field(burn, 0, 0), 0), "lit from its middle")

-- a line: runs along while it widens, nothing behind the start
local breath = Touch.send("Burn", at, { Size = 4, Length = 30, Direction = V.new(0, -3, 2) })
check(near(breath.direction.Z, 1) and breath.direction.Y == 0, "direction is flattened")
check(Touch.field(breath, 0, 5) < Touch.field(breath, 0, 25), "near end first")
check(Touch.field(breath, 0, 29) <= 4 and Touch.field(breath, 0, 36) > 4 and Touch.field(breath, 0, -6) > 4 and Touch.field(breath, 7, 15) > 4, "line has ends and sides")
check(Touch.send("Wind", at, { Length = 10, Direction = V.new(0, 1, 0) }).direction == nil, "straight up is no direction")

-- a cone: narrow at the mouth, wide at the end
local cone = Touch.send("Frost", at, { Size = 2, Spread = 10, Length = 30, Direction = V.new(0, 0, 1) })
check(Touch.field(cone, 7, 28) <= 2 and Touch.field(cone, 5, 3) > 2, "a cone widens")
check(Touch.send("Blast", at, { Size = 5, Spread = 9 }).spread == 5, "no cone without a length")

-- something that stays: sent again with its Id it lasts, and stays one touch
Touch.clear()
local body = Touch.send("Press", at, { Size = 25, Seconds = 8, Id = "cradle" })
check(near(Touch.reach(body, clock + 0.2), 25), "a press is there at once")
clock += 6
check(Touch.send("Press", at, { Size = 25, Seconds = 8, Id = "cradle" }) == body and #Touch.live(clock) == 1, "a press is prolonged")
clock += 7
check(#Touch.live(clock) == 1, "still pressed")
clock += 2
check(#Touch.live(clock) == 0, "released when nobody renews it")

-- caps
Touch.clear()
for _ = 1, 50 do Touch.send("Cut", at) end
check(#Touch.live(clock) == 32, "cap on High")
Touch.setQuality("Lowest")
check(#Touch.live(clock) == 8, "cap on Lowest")
check(Touch.send("Cut", V.new(70, 0, 0)) == nil, "too far on Lowest")
Touch.setQuality("nonsense")
check(Touch.send("Cut", V.new(70, 0, 0)) == nil, "unknown quality changes nothing")
print(checks .. " checks, " .. fails .. " failed")
if fails > 0 then error("failed") end
"""

source = STUBS + "local Touch = (function()\n" + MODULE + "\nend)()\n" + TESTS
with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
    f.write(source)
sys.exit(subprocess.run([sys.argv[1] if len(sys.argv) > 1 else "luau", f.name]).returncode)
