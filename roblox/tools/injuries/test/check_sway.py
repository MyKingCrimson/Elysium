"""Runs the concussion sway of ConditionClient and the mining shake of CraftClient against a stand-in for Roblox's camera script.

The real step functions are cut out of the source; the stand-in starts each frame from the
look the camera has, as the real script does. Usage:
  LUAU=/path/to/luau python3 tools/injuries/test/check_sway.py [other ConditionClient.lua [other CraftClient.lua]]
"""
import os, subprocess, sys, tempfile

here = os.path.dirname(os.path.abspath(__file__))
src = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "../../../src/client/ConditionClient.client.lua")
text = open(src, newline="").read().replace("\r\n", "\n")
block = text[text.index("-- concussion: the camera"):text.index("player.CharacterAdded:Connect(function(char)\n\tvision, hearing")]
craft_src = sys.argv[2] if len(sys.argv) > 2 else os.path.join(here, "../../../craft/CraftClient.lua")
craft = open(craft_src, newline="").read().replace("\r\n", "\n")
end = craft.index("-- stop static mining when you walk off on purpose")
if "-- a struck rock shakes the camera" in craft:
    shake = craft[craft.index("-- a struck rock shakes the camera"):end]
else:  # before the repair it sat in the RenderStepped loop
    shake = "RunService.RenderStepped:Connect(function(dt)\n" + craft[craft.index("\tif camShake > 0 then"):end]
harness = open(os.path.join(here, "sway_harness.luau")).read()
with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
    f.write(harness.replace("--@SWAY@", block).replace("--@SHAKE@", shake))
try:
    done = subprocess.run([os.environ.get("LUAU", "luau"), f.name], capture_output=True, text=True, timeout=60)
finally:
    os.unlink(f.name)
print(done.stdout + done.stderr, end="")
sys.exit(1 if done.returncode or "FAIL" in done.stdout else 0)
