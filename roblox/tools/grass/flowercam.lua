-- client (Play): frames every flower near you in turn, 4 s each, then lets the camera go. Run srv_grow.lua first.
local lp = game:GetService("Players").LocalPlayer
local Run = game:GetService("RunService")
local cam = workspace.CurrentCamera
local FP = game:GetService("ReplicatedStorage").Alchemy.FlowerParts
local tour = lp.PlayerGui:FindFirstChild("GrassTour")
if tour then tour.Enabled = false end
pcall(function() Run:UnbindFromRenderStep("GrassTourCam") end)
local nameOf = {}
for _, t in FP:GetChildren() do
	local id, part = string.match(t.Name, "^(%a+)_(%a+)$")
	if id and t:IsA("MeshPart") then nameOf[t.MeshId] = id end
end
local at = {}
for _, p in workspace.AlchemyFlowers:GetDescendants() do
	if p:IsA("MeshPart") and nameOf[p.MeshId] then
		local id = nameOf[p.MeshId]
		local a = at[id] or { sum = Vector3.zero, n = 0 }
		at[id] = a
		a.sum += p.Position a.n += 1
	end
end
local ids = {}
for id in at do table.insert(ids, id) end
table.sort(ids)
local g = Instance.new("ScreenGui") g.Name = "FlowerCam" g.DisplayOrder = 80 g.Parent = lp.PlayerGui
local l = Instance.new("TextLabel")
l.Size, l.Position, l.TextSize, l.Font = UDim2.fromOffset(420, 40), UDim2.fromOffset(420, 20), 20, Enum.Font.Code
l.BackgroundColor3, l.TextColor3, l.Text, l.Parent = Color3.new(1, 1, 1), Color3.new(0, 0, 0), #ids .. " kinds", g
local cf
Run:BindToRenderStep("FlowerCam", Enum.RenderPriority.Camera.Value + 2, function()
	if cf then cam.CameraType = Enum.CameraType.Scriptable cam.CFrame = cf end
end)
local r = lp.Character.HumanoidRootPart
task.spawn(function()
	task.wait(1)
	for i, id in ids do
		local c = at[id].sum / at[id].n
		r.Anchored = true
		r.CFrame = CFrame.new(c + Vector3.new(9, 3, 9))
		cf = CFrame.lookAt(c + Vector3.new(-3.6, 2.4, -3.6), c + Vector3.new(0, 0.1, 0))
		l.Text = i .. "/" .. #ids .. " " .. id .. " (" .. at[id].n .. " parts)"
		task.wait(4)
	end
	Run:UnbindFromRenderStep("FlowerCam")
	cam.CameraType = Enum.CameraType.Custom
	r.Anchored = false
	g:Destroy()
	if tour then tour.Enabled = true end
end)
return true
