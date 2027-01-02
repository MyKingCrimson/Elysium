-- Purpose: the ship's book and the plate at sea, built by the real client on the stub, one scene after another. The "server" is Company itself.
local storage = game:GetService("ReplicatedStorage")
local UI, Company, Data = require(storage.ElysiumUI), require(storage.Company), require(storage.CompanyData)
local ShipConfig = require(storage.ShipConfig)
UI.itemIcon = function(def, parent) -- the stub cannot draw models: a plain shape in the item's colour stands in
	local v = UI.new("ViewportFrame", { Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = parent })
	v:SetAttribute("Icon", def.icon or "charm")
	v:SetAttribute("Color", def.iconColor and "#" .. def.iconColor:ToHex() or "#8f877d")
	return v
end
local meshes = Instance.new("Folder", storage) meshes.Name = "ShipMeshes"
for _, id in ShipConfig.HullOrder do Instance.new("Model", meshes).Name = id end
if FITTINGS then Company.learn(FITTINGS.Fittings, FITTINGS.Items) end

local c, place, gold, have, parts, out = Company.new(), { deep = 0, shore = 0, night = false, beast = false, harbour = "sirens_end" }, 900, {}, {}, nil
local folder = Instance.new("Folder", storage) folder.Name = "CompanyRemotes"
local ask, tell = Instance.new("RemoteFunction", folder), Instance.new("RemoteEvent", folder)
ask.Name, tell.Name = "Ask", "Tell"
local function server()
	local rate, why = Company.dreadRate(c, place, Company.stats(c))
	return { c = c, place = place, rate = rate, why = why, gold = gold, have = have, parts = parts, out = out, mending = false, wages = Company.wages(c), prayed = 0 }
end
rawset(ask, "InvokeServer", function(_, what, args)
	if what == "open" then return true, nil, server() end
	if what == "launch" or what == "moor" or what == "mend" then return true, nil, server() end
	local cost, no = Company.quote(c, what, args, place.harbour, place)
	if not cost then return false, no, server() end
	gold -= cost.gold
	for id, n in cost.items do
		if parts[id] then parts[id] -= n else have[id] = (have[id] or 0) - n end
	end
	local line = Company.apply(c, what, args, place.harbour)
	local got = line and line:match("^give:(.+)$")
	if got then parts[got] = (parts[got] or 0) + 1 line = nil end
	return true, line, server()
end)

local Client = require(storage.CompanyClient)
Client.start()
local SHOTS = {}
local dump = DUMP
local function shot(name, skip) settle() SHOTS[#SHOTS + 1] = { name, dump(skip) } end
local TOASTS = { ElysiumToasts = true }

-- presses the visible button with this label, wherever it is
local function press(label)
	local gui = game:GetService("Players").LocalPlayer.PlayerGui or game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
	for _, d in ipairs(gui:GetDescendants()) do
		if d:IsA("GuiButton") then
			local l = d:FindFirstChild("Label")
			local text = (l and l.Text or d.Text or ""):upper()
			local named = d.Name == label
			if not named then
				for _, k in ipairs(d:GetChildren()) do if k.ClassName == "TextLabel" and k.Text == label then named = true end end
			end
			if named or text:sub(1, #label) == label:upper() then d.Activated:Fire() return d end
		end
	end
	error("no button: " .. label)
end
return { shot = shot, press = press, toasts = TOASTS, SHOTS = SHOTS, Client = Client, Company = Company, Data = Data, tell = tell,
	set = function(f) f({ c = c, place = place, have = have, parts = parts }) end, gold = function(n) gold = n end, out = function(o) out = o end, c = c, place = place, have = have, parts = parts, UI = UI }
