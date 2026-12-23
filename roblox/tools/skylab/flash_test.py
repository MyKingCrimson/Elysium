"""Forces lightning on the real SkySystem outside Roblox, far more often than any storm, and counts the flashes that
reach Lighting: at most CFG.Flash.PerSecond in any second, dark again within the fade, weaker with reduced motion.

    python3 roblox/tools/skylab/flash_test.py
"""
import os
import subprocess
import sys
import tempfile

from smoke_sky import MOCK, sources

DRIVE = r"""
local base = v3(0, 300, 0)
camera.CFrame = CFrame.lookAt(base, base + v3(1, 0.1, 0))
local clockNow = 100
os = { clock = function() return clockNow end }
local GuiService = game:GetService("GuiService")
GuiService.ReducedMotionEnabled = false
SkySystem.start()
now.clock = 22
local FPS, F = 60, SkySystem.CFG.Flash
local function frame()
	clockNow += 1 / FPS
	stepped(1 / FPS)
	return Lighting.ExposureCompensation
end
for _ = 1, 300 do frame() end
local dark = frame()

-- strikes a second, each as WeatherFX sends it: a flash and a 0.6 echo after 0.12 s
local function storm(perSecond, seconds)
	local rises, peak, last, due = {}, 0, dark, {}
	for i = 0, seconds * FPS do
		if i % math.floor(FPS / perSecond) == 0 then
			table.insert(due, { i, 1 })
			table.insert(due, { i + math.floor(0.12 * FPS), 0.6 })
		end
		for _, d in due do if d[1] == i then SkySystem.flash(d[2]) end end
		local e = frame()
		if e > last + 0.01 then table.insert(rises, i / FPS) end
		peak, last = math.max(peak, e - dark), e
	end
	local most = 0
	for i, t in rises do
		local n = 0
		for j = i, #rises do if rises[j] - t < 1 then n += 1 end end
		most = math.max(most, n)
	end
	for _ = 1, 2 * FPS do frame() end
	return #rises, most, peak
end
for _, rate in { 0.2, 1, 5, 20 } do
	local n, most, peak = storm(rate, 20)
	print(string.format("%4.1f strikes a second: %3d flashes in 20 s, at most %d in any second, brightest +%.2f exposure", rate, n, most, peak))
	assert(most <= F.PerSecond, "too many flashes in a second")
end
SkySystem.flash(1)
local frames = 0
repeat frames += 1 until frame() - dark < 0.01 or frames > 600
print(string.format("one full flash is gone after %.2f s", frames / FPS))
assert(frames / FPS <= F.Fade + 0.05, "a flash lingers")
local _, _, full = storm(1, 5)
GuiService.ReducedMotionEnabled = true
local _, _, reduced = storm(1, 5)
print(string.format("reduced motion: +%.2f instead of +%.2f", reduced, full))
assert(reduced < full * 0.5, "reduced motion does not soften the flash")
"""

if __name__ == "__main__":
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
        f.write(MOCK.replace("local services = {", 'local services = {\n\tGuiService = Instance.new("GuiService"),') + "local os = os\n" + sources() + DRIVE)
    r = subprocess.run([os.environ.get("LUAU", "luau"), "-O2", f.name], capture_output=True, text=True)
    os.unlink(f.name)
    print((r.stdout + r.stderr)[-1800:])
    sys.exit(r.returncode)
