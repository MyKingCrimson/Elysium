-- Applies world tone A from the design system to the place. Run once in the
-- Studio command bar in edit mode, after saving a backup of the place.
-- Painted textures stay; only part colours change. Neon and characters are skipped.
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local T = { Saturation = 0.55, Value = 0.9, Warm = 0.25, Low = Color3.fromRGB(20, 17, 15), High = Color3.fromRGB(233, 227, 217) }
local themeModule = RS:FindFirstChild("ElysiumTheme")
if themeModule then
	local ok, theme = pcall(require, themeModule)
	if ok and type(theme) == "table" and theme.WorldTone then T = theme.WorldTone end
end
local report = SS:FindFirstChild("WorldToneReport") or Instance.new("StringValue")
report.Name = "WorldToneReport"
report.Parent = SS
local map = workspace:FindFirstChild("ElysiumMap")
if not map then report.Value = "stopped: no ElysiumMap" return end
if map:GetAttribute("ElyWorldTone") then report.Value = "stopped: tone " .. tostring(map:GetAttribute("ElyWorldTone")) .. " is already applied" return end
local roots = { map, workspace:FindFirstChild("HearthholmStables"), SS:FindFirstChild("CityInstances") }
local done, skipped = 0, 0
report.Value = "running"
for _, root in roots do
	for i, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			local model = d:FindFirstAncestorWhichIsA("Model")
			if d.Material == Enum.Material.Neon or (model and model:FindFirstChildOfClass("Humanoid")) then
				skipped += 1
			else
				local h, s, v = d.Color:ToHSV()
				local nv = v * T.Value
				d.Color = Color3.fromHSV(h, s * T.Saturation, nv):Lerp(T.Low:Lerp(T.High, nv), T.Warm)
				done += 1
			end
		end
		if i % 25000 == 0 then task.wait() end
	end
end
map:SetAttribute("ElyWorldTone", "A")
report.Value = ("done: %d parts toned, %d skipped"):format(done, skipped)
