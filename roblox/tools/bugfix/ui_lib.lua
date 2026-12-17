local plr = game:GetService("Players").LocalPlayer
local function show(txt)
	local g = plr.PlayerGui:FindFirstChild("PerfGui") or Instance.new("ScreenGui")
	g.Name = "PerfGui"; g.ResetOnSpawn = false; g.DisplayOrder = 1000; g.Enabled = true; g.Parent = plr.PlayerGui
	local lb = g:FindFirstChild("L") or Instance.new("TextLabel")
	lb.Name = "L"; lb.Size = UDim2.fromOffset(980, 420); lb.Position = UDim2.fromOffset(10, 40)
	lb.BackgroundColor3 = Color3.new(0, 0, 0); lb.BackgroundTransparency = 0.15; lb.TextColor3 = Color3.new(1, 1, 1)
	lb.TextSize = 14; lb.Font = Enum.Font.Code; lb.TextWrapped = true
	lb.TextXAlignment = Enum.TextXAlignment.Left; lb.TextYAlignment = Enum.TextYAlignment.Top; lb.Parent = g
	lb.Text = txt; lb.Visible = true
	print(txt)
end
