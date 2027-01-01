-- What the painted faces save. Play, client command bar, standing still before a crowd with Studio in front.
-- Prints draw calls, frame time and texture memory with faces in layers and as one picture, twice over.
local RunService, Stats = game:GetService("RunService"), game:GetService("Stats")
local FaceBake = require(game:GetService("ReplicatedStorage").FaceBake)
local function measure(label)
	local n, time, calls = 0, 0, 0
	while time < 5 do
		time += RunService.RenderStepped:Wait()
		n += 1
		calls += Stats.SceneDrawcallCount
	end
	local s = FaceBake.stats()
	print(("%s: %.0f draw calls, %.2f ms a frame, textures %.0f MB, %d of %d faces painted%s"):format(label, calls / n, time / n * 1000,
		Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsTexture), s.baked, s.heads, s.off and " (NOT ALLOWED HERE)" or ""))
end
for _ = 1, 2 do
	FaceBake.stop()
	task.wait(3)
	measure("layers     ")
	FaceBake.start()
	repeat task.wait(1) until FaceBake.stats().waiting == 0 or FaceBake.stats().off
	task.wait(3)
	measure("one picture")
end
