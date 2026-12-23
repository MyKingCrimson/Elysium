-- Sky v5 photo helper (Play, CLIENT command bar, loaded as a ModuleScript). Hides the HUD, holds the
-- camera 40 studs above where you stand, aims it by ReplicatedStorage attribute SkyShot
-- ("sun", "moon", "north", "east", "west") and shows fps over 3 s windows. Run again to stop.
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local L = game:GetService("Lighting")
local player = game:GetService("Players").LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local old = pg:FindFirstChild("SkyShotInfo")
local cam = workspace.CurrentCamera
if old then
	old.Parent = nil
	Run:UnbindFromRenderStep("SkyShot")
	cam.CameraType = Enum.CameraType.Custom
	for _, g in pg:GetChildren() do
		if g:IsA("ScreenGui") and g:GetAttribute("SkyShotHid") then g.Enabled = true g:SetAttribute("SkyShotHid", nil) end
	end
	return true
end
for _, g in pg:GetChildren() do
	if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "SkyBodies" then g.Enabled = false g:SetAttribute("SkyShotHid", true) end
end
local gui = Instance.new("ScreenGui")
gui.Name = "SkyShotInfo"
gui.DisplayOrder = 1000
local lab = Instance.new("TextLabel")
lab.Size = UDim2.fromOffset(560, 28)
lab.Position = UDim2.fromOffset(8, 8)
lab.BackgroundTransparency = 0.5
lab.BackgroundColor3 = Color3.new(0, 0, 0)
lab.TextColor3 = Color3.new(1, 1, 1)
lab.TextScaled = true
lab.Parent = gui
gui.Parent = pg
local char = player.Character
local base = (char and char:FindFirstChild("HumanoidRootPart") and char.HumanoidRootPart.Position or cam.CFrame.Position) + Vector3.new(0, 40, 0)
cam.CameraType = Enum.CameraType.Scriptable
local frames, t0, worst = 0, os.clock(), 0
local dirs = { north = Vector3.new(0, 0.03, -1), east = Vector3.new(1, 0.03, 0), west = Vector3.new(-1, 0.03, 0), south = Vector3.new(0, 0.03, 1) }
Run:BindToRenderStep("SkyShot", 2 ^ 30, function(dt)
	local mode = RS:GetAttribute("SkyShot") or "north"
	local at = RS:GetAttribute("SkyShotAt") -- optional Vector3: where to stand instead
	local pos = if typeof(at) == "Vector3" then at else base
	local look
	if mode == "sun" then
		look = L:GetSunDirection()
	elseif mode == "moon" then
		look = -L:GetSunDirection()
	else
		look = dirs[mode] or dirs.north
	end
	local tilt = RS:GetAttribute("SkyShotTilt") or -0.06 -- optional: added to the look height
	look = Vector3.new(look.X, math.max(look.Y + tilt, -0.05), look.Z).Unit
	cam = workspace.CurrentCamera -- menus may swap the camera object
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = CFrame.lookAt(pos, pos + look)
	frames += 1
	worst = math.max(worst, dt)
	local span = os.clock() - t0
	if span >= 3 then
		local ring = workspace:FindFirstChild("ClientHorizon")
		lab.Text = string.format("%s  fps %.1f  worst %.1f ms  ring %s  clock %.2f", mode, frames / span, worst * 1000,
			ring and "on" or "off", L.ClockTime)
		frames, t0, worst = 0, os.clock(), 0
	end
end)
return true
