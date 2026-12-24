-- Purpose: the real HUD at the wheel, one picture for each half second of the night film (film/night): dread climbs, the lantern is lit, repairs eat timber.
local L = LAB
local storage = game:GetService("ReplicatedStorage")
local ShipSim, Client = require(storage.ShipSim), require(storage.ShipClient)
local folder = Instance.new("Folder", storage) folder.Name = "ShipRemotes"
for _, n in { "Ask", "Event", "Input", "State", "Rider" } do
	local r = Instance.new("RemoteEvent", folder) r.Name = n
	rawset(r, "FireServer", function() end)
end
local me = game:GetService("Players").LocalPlayer me.UserId = 7
local char = Instance.new("Model", workspace) local root = Instance.new("Part", char) root.Name = "HumanoidRootPart" me.Character = char
Client.company = L.Client
Client.start()
local s = ShipSim.new("Jaeger", 0, 0, 0, CLOCK)
local ev = folder.Event.OnClientEvent
ev:Fire("spawned", { id = 1, hull = "Jaeger", owner = 7, helm = 0, health = 1180, maxHealth = 1800, flags = 0, state = ShipSim.pack(s), fit = {} })
local function frames(n) for _ = 1, n do CLOCK += 1 / 60 for _, fn in BOUND do fn(1 / 60) end end end
local x, y, z = ShipSim.toWorld(s, 0, 18.4, 30)
root.CFrame = CFrame.new(x, y, z)
frames(3) ev:Fire("helm", 1, 7)
L.Client.act("buyShip", { id = "Jaeger" })
local cas = game:GetService("ContextActionService")
local key = { UserInputType = Enum.UserInputType.Keyboard }
local up = 0
local function sail(n) while up < n do up += 1 cas.BOUND.ShipSailUp("ShipSailUp", Enum.UserInputState.Begin, key) end while up > n do up -= 1 cas.BOUND.ShipSailDown("ShipSailDown", Enum.UserInputState.Begin, key) end end
local function shot(name, dread, rate, why, timber, oil, health, lit, mending, sails)
	sail(sails) CLOCK += 1
	folder.State.OnClientEvent:Fire(1, ShipSim.pack(s), 0, health, 1, 0, 1, 1, 1, 1, 0, 1, 1, 0.5, 1, 0, false, lit and 64 or 0)
	L.tell.OnClientEvent:Fire("Tick", dread, rate, why, 23, 17, oil, timber, 4, lit, mending, nil)
	frames(3) L.shot(name)
end
for i = 0, 14 do local t = i / 2 local lit = t >= 3 shot(string.format("dusk_%02d", i), lit and 47 - (t - 3) * 0.4 or 45.5 + t * 0.5, lit and -1.2 or 2, "Deep water", 9, 12, 640, lit, false, 3) end
for i = 0, 16 do local t = i / 2 local n = (t >= 2.2 and 1 or 0) + (t >= 5.2 and 1 or 0) shot(string.format("mend_%02d", i), 41 - t * 0.2, -0.5, "Night, by lantern", 9 - n, 11, 640 + n * 90, true, true, 1) end
