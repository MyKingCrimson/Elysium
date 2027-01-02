-- Purpose: the real interface for the film (film/night), one picture for each half second: the book ashore, the wheel, dread by night, a blow, repairs with two at the planks.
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
frames(1) ev:Fire("helm", 1, 7) frames(3)
for _, id in { "ShipTimber", "SailCanvas", "WhaleBone", "WhaleSinew", "Bar_Iron", "WhaleOil", "LeviathanHide" } do L.have[id] = 60 end
L.gold(9000)
local a = L.Client.act
a("buyShip", { id = "Jaeger" }) a("hands", { n = 23 }) a("buy", { id = "stores", n = 17 }) a("buy", { id = "oil", n = 12 }) a("buy", { id = "timber", n = 9 }) a("buy", { id = "canvas", n = 4 })
for _, id in { "DrakeSkull", "HidePlating" } do a("buyPart", { id = id }) a("fit", { id = id }) end
L.gold(1310)
local marrow, isk, dionne = { id = 7, name = "Marrow", rank = "captain" }, { id = 2, name = "Iskander", rank = "mate" }, { id = 4, name = "Dionne" }
local function roll(at, asks) ev:Fire("muster", { ship = 1, captain = 7, roll = { marrow, isk }, at = at, asks = asks or {} }) frames(2) end
roll({ helm = 7 })
L.Client.open("ship") L.press("SHIP") L.shot("book_0", L.toasts)
a("buyPart", { id = "RedLantern" }) a("fit", { id = "RedLantern" }) L.press("SHIP") L.shot("book_1", L.toasts)
L.press("POSTS") L.shot("book_2", L.toasts)
roll({ helm = 7, sails = 2 }) L.press("POSTS") L.shot("book_3", L.toasts)
L.Client.close()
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
local function pic(...) shot(...) end
for i = 0, 10 do local t = i / 2 pic(string.format("sail_%02d", i), 6 + t * 0.2, 0.4, "Out of harbour", 9, 12, 1800, false, false, math.min(1 + math.floor(t), 3)) end
local spoke, later = false, task.delay -- the lab runs every delay before a picture, and a toast would be gone
for i = 0, 16 do local t = i / 2 local lit = t >= 5
	if t >= 2 and not spoke then spoke = true rawset(task, "delay", function() end) L.tell.OnClientEvent:Fire("Say", "Maelis Orrin", L.Data.Voices.Maelis[3], false) end
	if t == 7 then rawset(task, "delay", later) for _, g in game:GetService("Players").LocalPlayer.PlayerGui:GetChildren() do if g.Name == "ElysiumToasts" then for _, d in g:GetChildren() do d:Destroy() end end end end
	pic(string.format("dusk_%02d", i), lit and 56 - (t - 5) * 0.6 or 44 + t * 2.4, lit and -1.2 or 3, lit and "Night, by lantern" or "Deep water, by night", 9, 12, 1800, lit, false, 3) end
for i = 0, 12 do local t = i / 2 pic(string.format("blow_%02d", i), 53 + (t >= 2 and 5 or 0), 1, "Night, by lantern", 9, 12, t >= 2 and 1060 or 1800, true, false, 3) end
roll({ helm = 7, mend = 2 })
for i = 0, 20 do local t = i / 2 local n = (t >= 2.5 and 1 or 0) + (t >= 5.5 and 1 or 0) pic(string.format("mend_%02d", i), 52 - t * 0.4, -0.8, "Night, by lantern", 9 - n, 11, 1060 + n * 110, true, true, 1) end
