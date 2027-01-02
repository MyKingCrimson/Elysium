--!strict
-- Purpose: after a journey from the F2 menu the camera looks where the player was set down looking.
-- Dependencies: TravelService sets the player attribute TravelLook (x and z = where to look, y = only there to make each journey new).
-- Public: none.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local BACK, UP = 12, 4 -- studs behind and above the head
local player = Players.LocalPlayer

player:GetAttributeChangedSignal("TravelLook"):Connect(function()
	local v = player:GetAttribute("TravelLook")
	if typeof(v) ~= "Vector3" then return end
	RunService.RenderStepped:Wait()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = workspace.CurrentCamera
	local look = Vector3.new(v.X, 0, v.Z)
	if not (root and camera and look.Magnitude > 0.1) or camera.CameraType ~= Enum.CameraType.Custom then return end
	local head = root.Position + Vector3.new(0, 2, 0)
	camera.CFrame = CFrame.lookAt(head - look.Unit * BACK + Vector3.new(0, UP, 0), head)
end)
