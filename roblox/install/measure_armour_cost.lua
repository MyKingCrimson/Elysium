-- Measurement helper, not game code: paste into the CLIENT command bar in Play (stand still, Studio focused, 40 s after spawn).
-- Alternates each thing off / on twice in the same spot and prints fps and p99 frame time to a label in PlayerGui.
-- Changes are local to this client and are put back; nothing is saved.
local Players, RunService, Tags = game:GetService("Players"), game:GetService("RunService"), game:GetService("CollectionService")
local SAMPLE_SECONDS, SETTLE_SECONDS = 8, 1.5
local player = Players.LocalPlayer
local char = player.Character
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "ArmourCost", false, 999
local label = Instance.new("TextLabel")
label.Size, label.Position = UDim2.fromOffset(620, 330), UDim2.fromOffset(20, 120)
label.BackgroundColor3, label.TextColor3 = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
label.Font, label.TextSize = Enum.Font.Code, 15
label.TextXAlignment, label.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
label.Text, label.Parent, gui.Parent = "measuring...", gui, player.PlayerGui

local function sample(): string
	task.wait(SETTLE_SECONDS)
	local frames = {}
	local connection = RunService.RenderStepped:Connect(function(dt) table.insert(frames, dt) end)
	task.wait(SAMPLE_SECONDS)
	connection:Disconnect()
	table.sort(frames)
	local total = 0
	for _, dt in ipairs(frames) do total += dt end
	local p99 = frames[math.max(1, math.floor(#frames * 0.99))]
	return string.format("%5.1f fps  p99 %5.1f ms", #frames / total, p99 * 1000)
end

local function armourParts(): { BasePart }
	local list = {}
	local armour = char:FindFirstChild("ElysiumArmor")
	for _, d in ipairs(armour and armour:GetDescendants() or {}) do
		if d:IsA("BasePart") then table.insert(list, d) end
	end
	return list
end

local function reparent(name: string): (boolean) -> ()
	local thing = char:FindFirstChild(name)
	return function(on) if thing then thing.Parent = on and char or nil end end
end

local cloths = Tags:GetTagged("ElysiumCloth")
local tests = {
	{ "armour worn", reparent("ElysiumArmor") },
	{ "armour shadows", function(on) for _, p in ipairs(armourParts()) do p.CastShadow = on end end },
	{ "race parts", reparent("ElysiumRaceParts") },
	{ "cloth sim", function(on) for _, c in ipairs(cloths) do if on then Tags:AddTag(c, "ElysiumCloth") else Tags:RemoveTag(c, "ElysiumCloth") end end end },
}

task.spawn(function()
	local lines = { string.format("armour parts %d, cloths %d, instances %d", #armourParts(), #cloths, #workspace:GetDescendants()) }
	for _, test in ipairs(tests) do
		for round = 1, 2 do
			for _, on in ipairs({ false, true }) do
				test[2](on)
				table.insert(lines, string.format("%-15s %-3s #%d  %s", test[1], on and "ON" or "OFF", round, sample()))
				label.Text = table.concat(lines, "\n")
			end
		end
	end
	table.insert(lines, "done")
	label.Text = table.concat(lines, "\n")
end)
