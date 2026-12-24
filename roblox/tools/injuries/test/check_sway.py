"""Runs the concussion sway of ConditionClient against a stand-in for Roblox's camera script.

The real step functions are cut out of the source; the stand-in starts each frame from the
look the camera has, as the real script does. Usage:
  LUAU=/path/to/luau python3 tools/injuries/test/check_sway.py [other ConditionClient.lua]
"""
import os, subprocess, sys, tempfile

here = os.path.dirname(os.path.abspath(__file__))
src = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "../../../src/client/ConditionClient.client.lua")
text = open(src, newline="").read().replace("\r\n", "\n")
block = text[text.index("-- concussion: the camera"):text.index("player.CharacterAdded:Connect(function(char)\n\tvision, hearing")]
harness = open(os.path.join(here, "sway_harness.luau")).read()
with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
    f.write(harness.replace("--@SWAY@", block))
try:
    done = subprocess.run([os.environ.get("LUAU", "luau"), f.name], capture_output=True, text=True, timeout=60)
finally:
    os.unlink(f.name)
print(done.stdout + done.stderr, end="")
sys.exit(1 if done.returncode or "FAIL" in done.stdout else 0)
