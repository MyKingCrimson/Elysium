-- Purpose: says what each picture costs while diving, by taking one thing away at a time. Run in Play on the Client with the diver already under water in the place to be measured (Drowned Street: F2, Diving).
-- Nothing is saved; everything comes back except the sea and the other water at the end, so stop Play afterwards. About 70 seconds; keep the window the same size and do not touch the camera.
-- Result: a table of lines, printed and returned. "without X" a good deal faster than "as it is" = X is what costs.
local Run, Stats, Lighting, Players = game:GetService("RunService"), game:GetService("Stats"), game:GetService("Lighting"), game:GetService("Players")
local SECONDS, lines = 4, {}

local function measure(name: string)
	task.wait(0.8)
	local n, cpu, gpu, worst, t0 = 0, 0, 0, 0, os.clock()
	while os.clock() - t0 < SECONDS do
		local dt = Run.RenderStepped:Wait()
		n += 1
		cpu += Stats.RenderCPUFrameTime
		gpu += Stats.RenderGPUFrameTime
		worst = math.max(worst, dt)
	end
	local s = os.clock() - t0
	local line = ("%-34s %5.1f fps  %5.1f ms  worst %4.0f ms  render cpu %.4f  gpu %.4f  physics %.2f ms  draws %d  triangles %d"):format(name, n / s, s / n * 1000, worst * 1000, cpu / n, gpu / n, Stats.PhysicsStepTime * 1000, Stats.SceneDrawcallCount, Stats.SceneTriangleCount)
	table.insert(lines, line)
	print("[dive cost] " .. line)
end

local function without(name: string, things: { Instance? })
	local from = {}
	for _, thing in things do
		if thing then
			local home = thing.Parent
			if pcall(function() (thing :: any).Parent = nil end) then -- a locked parent: leave it where it is
				table.insert(from, { thing, home })
			end
		end
	end
	measure(("without %s%s"):format(name, if #from == 0 then " (not found)" else ""))
	for _, f in from do
		pcall(function() f[1].Parent = f[2] end)
	end
end

local scene = workspace:FindFirstChild("DiveScene")
local models, meshes = {}, {}
for _, m in if scene then scene:GetDescendants() else {} do
	if m:IsA("Model") and m.Name:match("^Place_") then
		table.insert(models, m)
	elseif m:IsA("MeshPart") and m:FindFirstChildWhichIsA("Bone", true) then
		table.insert(meshes, m)
	end
end
local walls = {}
for _, p in workspace:GetChildren() do
	if p.Name == "DiveWall" or p.Name == "DiveRoof" then
		table.insert(walls, p)
	end
end
local gui = Players.LocalPlayer:WaitForChild("PlayerGui")

measure("as it is")
without("the place's models", models)
without("the sea animals", meshes)
without("shafts, motes, the eye's light", { workspace:FindFirstChild("DiveEye") })
without("the veil over the picture", { gui:FindFirstChild("DiveVeil") })
without("walls and roof (slower = they help)", walls)
local shadows = Lighting.GlobalShadows
Lighting.GlobalShadows = false
measure("without shadows")
Lighting.GlobalShadows = shadows
measure("as it is, once more")
without("the picture of the sea", { workspace:FindFirstChild("ClientSea") })
Run:UnbindFromRenderStep("ElysiumSea") -- from here on only a new Play brings it back
measure("without the sea's work")
Run:UnbindFromRenderStep("ElysiumWater")
measure("and without rivers and wading")
return table.concat(lines, "\n")
