#!/usr/bin/env python3
"""python3 globals.py LUAU_COMPILE FILE... : names a script reads that nobody declares (a local used outside its block). The dry run can't see these: it compares text."""
import re, subprocess, sys
KNOWN = set("""game workspace script Enum Vector3 Vector2 Vector3int16 CFrame Instance task Color3 UDim2 UDim RaycastParams OverlapParams TweenInfo Random NumberRange NumberSequence
NumberSequenceKeypoint ColorSequence ColorSequenceKeypoint BrickColor Ray Rect Font PhysicalProperties DateTime Region3 Axes Faces tick time warn wait spawn delay shared settings elapsedTime
typeof print require pairs ipairs next type tostring tonumber pcall xpcall error assert select unpack setmetatable getmetatable rawget rawset rawequal rawlen newproxy
math table string os debug coroutine utf8 bit32 buffer vector _G _VERSION gcinfo plugin Content UserSettings AxisAngle SharedTable Path2DControlPoint CatalogSearchParams RotationCurveKey FloatCurveKey PluginDrag DockWidgetPluginGuiInfo Secret loadstring""".split())
bad = 0
for f in sys.argv[2:]:
    out = subprocess.run([sys.argv[1], "--text", "-O0", f], capture_output=True, text=True, errors="replace").stdout
    for name in sorted(set(re.findall(r"(?:GETGLOBAL|SETGLOBAL)\b.*\['([^']+)'\]", out)) | {m.split(".")[0] for m in re.findall(r"GETIMPORT\b.*\[([\w.]+)\]", out)}):
        if name not in KNOWN: bad += 1; print(f"{f.split('/')[-1]}: nobody declares '{name}'")
print("globals:", "all ok" if not bad else f"{bad} to look at")
sys.exit(bad > 0)
