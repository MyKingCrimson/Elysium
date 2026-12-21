"""Runs the sky's own Luau painters (SkyPainter, HorizonRing) outside Roblox and returns their pictures.

Needs the Luau command line tool (github.com/luau-lang/luau releases); path in $LUAU.
"""
import os
import re
import subprocess
import tempfile

import numpy as np

LUAU = os.environ.get("LUAU", "luau")
SRC = os.path.join(os.path.dirname(__file__), "..", "..", "src", "shared")

STUBS = r"""
local Vector3 = {}
local V = {}
V.__index = function(t, k)
	if k == "Unit" then local m = math.sqrt(t.X^2 + t.Y^2 + t.Z^2) return Vector3.new(t.X/m, t.Y/m, t.Z/m) end
	if k == "Dot" then return function(a, b) return a.X*b.X + a.Y*b.Y + a.Z*b.Z end end
end
function Vector3.new(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, V) end
local Color3 = {}
local C = {}
C.__index = { Lerp = function(a, b, t) return Color3.new(a.R+(b.R-a.R)*t, a.G+(b.G-a.G)*t, a.B+(b.B-a.B)*t) end }
function Color3.new(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C) end
function Color3.fromRGB(r, g, b) return Color3.new(r/255, g/255, b/255) end
function Color3.fromHex(h) h = string.gsub(h, "#", "") return Color3.fromRGB(tonumber(string.sub(h,1,2),16), tonumber(string.sub(h,3,4),16), tonumber(string.sub(h,5,6),16)) end
local Any
Any = setmetatable({}, { __index = function() return Any end, __call = function() return Any end })
local game, workspace, Enum, UDim2, UDim, Vector2, Font, NumberSequence, ColorSequence, Instance, CFrame, TweenInfo, Content = Any, Any, Any, Any, Any, Any, Any, Any, Any, Any, Any, Any, Any
local NumberRange, NumberSequenceKeypoint, ColorSequenceKeypoint, Rect, PhysicalProperties, script = Any, Any, Any, Any, Any, Any
local function hexdump(b)
	local out, n = {}, buffer.len(b)
	for i = 0, n - 4, 4 do out[#out + 1] = string.format("%08x", buffer.readu32(b, i)) end
	return table.concat(out)
end
"""


def read(name, rev=None):
    if rev:
        return subprocess.check_output(["git", "show", f"{rev}:roblox/src/shared/{name}.lua"], cwd=SRC).decode()
    return open(os.path.join(SRC, name + ".lua")).read()


def module(name, rev=None, tail=""):
    """The module's source as a local function call; requires of sky modules resolve to earlier locals."""
    s = read(name, rev).replace("--!strict", "")
    s = re.sub(r'require\(script\.Parent:WaitForChild\("(\w+)"\)\)', r"\1", s)
    s = re.sub(r"\nreturn (\w+)\s*$", lambda m: f"\n{tail}\nreturn {m.group(1)}\n", s)
    s = re.sub(r"\nexport type", "\ntype", s)
    return f"local {name} = (function()\n{s}\nend)()\n"


def run(code):
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
        f.write(STUBS + code)
    r = subprocess.run([LUAU, "-O2", f.name], capture_output=True, text=True)
    if r.returncode or r.stderr:
        raise RuntimeError((r.stderr or r.stdout)[-2000:])
    os.unlink(f.name)
    return r.stdout.split("\n")


def picture(line, w, h):
    v = np.frombuffer(bytes.fromhex(line), ">u4").reshape(h, w)
    return np.stack([v & 255, (v >> 8) & 255, (v >> 16) & 255, v >> 24], -1).astype(np.float32) / 255
