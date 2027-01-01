-- builds every model of the camp and the kitchen with the real theme: a part without a size, a place, a colour or a material fails
workspace = Instance.new("Folder") workspace.Name = "Workspace"
local function find(_, n) return { __mod = n, WaitForChild = find, FindFirstChild = find } end
game = { GetService = function(_, n) return n == "CollectionService" and { AddTag = function() end } or { WaitForChild = find, FindFirstChild = find } end }
local K, B = require({ __mod = "CookConfig" }), require({ __mod = "BodyConfig" })
local CAMP, MODELS = require({ __mod = "CampModels" }), require({ __mod = "CookModels" })
local seen = 0
local function look(what, x)
	assert(x, what .. ": nothing was built")
	if x.IsA and x:IsA("BasePart") then
		seen += 1
		for _, k in ipairs({ "Size", "CFrame", "Color", "Material" }) do if x[k] == nil then error(what .. ": " .. x.Name .. " has no " .. k) end end
	end
	for _, c in ipairs(x:GetChildren()) do look(what, c) end
end
local O = Vector3.new(0, 0, 0)
local camp = CAMP.fire(O, false) CAMP.post(camp, O) look("camp", camp) look("truce", CAMP.fire(O, true)) look("banner", CAMP.banner(O))
local char = Instance.new("Model") local root = Instance.new("Part") root.Name, root.Size, root.CFrame, root.Color, root.Material = "UpperTorso", Vector3.new(2, 2, 1), CFrame.new(0, 3, 0), Color3.fromRGB(1, 1, 1), Enum.Material.Plastic root.Parent = char
look("lamp", (CAMP.lamp(char, root, B.Lamp)))
local dishes = 0
for id, dish in pairs(K.Dishes) do
	dishes += 1
	local m = MODELS.kitchen(camp, O, Vector3.new(0, 0, 4), dish, nil) look(id, m)
	for n = 1, 3 do MODELS.season(m, dish, n, 3) look(id .. " turn " .. n, m) end
	look(id .. " bowl", MODELS.bowl(char, root, dish)) MODELS.served(m) look(id .. " served", m)
	m = MODELS.kitchen(camp, O, Vector3.new(0, 0, 4), dish, nil) MODELS.burnt(m) look(id .. " burnt", m)
end
print("models: " .. dishes .. " dishes, " .. seen .. " parts looked at, all with size, place, colour and material")
