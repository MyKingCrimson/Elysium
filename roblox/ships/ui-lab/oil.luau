-- Purpose: a burning cask on the stub: rolled over the side it tumbles, bursts and leaves nothing behind; the burning sea is called out. Out: picture 60.
local L = LAB
local storage = game:GetService("ReplicatedStorage")
local ShipSim, Client, Deck, Config = require(storage.ShipSim), require(storage.ShipClient), require(storage.ShipDeck), require(storage.ShipConfig)
local folder = Instance.new("Folder", storage) folder.Name = "ShipRemotes"
local sent = {}
for _, n in { "Ask", "Event", "Input", "State", "Rider" } do
	local r = Instance.new("RemoteEvent", folder) r.Name = n
	rawset(r, "FireServer", function(_, ...) sent[n] = { ... } end)
end
local me = game:GetService("Players").LocalPlayer me.UserId = 7
local char = Instance.new("Model", workspace) local root = Instance.new("Part", char) root.Name = "HumanoidRootPart" me.Character = char
Client.company = L.Client
Client.start()
local ev = folder.Event.OnClientEvent
local function frames(n, each) for _ = 1, n do CLOCK += 1 / 60 for _, fn in BOUND do fn(1 / 60) end if each then each() end end end
local real = Instance.new
Instance.new = function(class, parent) -- models that can be moved as one
	local i = real(class, parent)
	if class == "Model" then
		local at = CFrame.new()
		rawset(i, "PivotTo", function(_, cf) at = cf end)
		rawset(i, "GetPivot", function() return at end)
	end
	return i
end
local bursts = {}
require(storage.ShipView).burst = function(kind) bursts[kind] = (bursts[kind] or 0) + 1 end -- the stub has no particles
local fails = 0
local function check(name, ok, note) print((ok and "ok    " or "FAIL  ") .. name, note or "") if not ok then fails += 1 end end

local s = ShipSim.new("Jaeger", 0, 0, 0, CLOCK)
ev:Fire("spawned", { id = 1, hull = "Jaeger", owner = 7, helm = 0, health = 100, maxHealth = 120, flags = 0, state = ShipSim.pack(s), fit = {} })
local w = Deck.wheel("Jaeger")
root.CFrame = CFrame.new(ShipSim.toWorld(s, 0, w.y + 3, w.z + 1.4))
frames(5)
for level = 0, 3 do
	require(storage.ShipView).setQuality(level)
	s.t = CLOCK
	bursts = {}
	ev:Fire("fired", 1, "aft", math.pi + 0.8, 0, 5, "OilCask", ShipSim.pack(s), 12)
	local seen, turned, low, last = 0, 0, 1e9, nil
	frames(150, function()
		for _, m in workspace:GetDescendants() do
			if m.Name == "Cask" then
				local cf = m:GetPivot()
				seen += 1
				low = math.min(low, cf.Position.Y)
				turned += last and (cf.LookVector - last).Magnitude or 0
				last = cf.LookVector
			end
		end
	end)
	check("quality " .. level .. ": one cask flies about a second, tumbles, bursts and is put away", seen > 40 and seen < 100 and turned > 3 and bursts.oil == 1 and bursts.splash == 1 and bursts.wood == 1, seen .. " frames, turned " .. turned)
end
ev:Fire("scorched", 1, 5, 20)
ev:Fire("scorched", 99, 5, 20)
frames(10)
L.shot("60-the-sea-burns")
print(fails == 0 and "ALL OK" or fails .. " FAILED")
