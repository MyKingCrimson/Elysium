-- Purpose: the real clients of a crew of players on the stub: a stranger's prompt, a gunner's view, the captain's card and page, the crew's book. Out: pictures 30 to 36.
local L = LAB
local storage = game:GetService("ReplicatedStorage")
local ShipSim, Client, Station, Muster = require(storage.ShipSim), require(storage.ShipClient), require(storage.ShipStation), require(storage.Muster)
local MusterClient = require(storage.MusterClient)
local folder = Instance.new("Folder", storage) folder.Name = "ShipRemotes"
local sent = {}
for _, n in { "Ask", "Event", "Input", "State", "Rider" } do
	local r = Instance.new("RemoteEvent", folder) r.Name = n
	rawset(r, "FireServer", function(_, ...) sent[n] = { ... } end)
end
local function mesh(parent, name) local p = Instance.new("MeshPart", parent) p.Name = name return p end
mesh(storage.ShipMeshes.Jaeger, "Hull")
Instance.new("Terrain", workspace).Name = "Terrain" workspace.Terrain = workspace:FindFirstChild("Terrain")
local me = game:GetService("Players").LocalPlayer me.UserId = 7
local char = Instance.new("Model", workspace) local root = Instance.new("Part", char) root.Name = "HumanoidRootPart" me.Character = char
Client.company, Client.signing = L.Client, MusterClient.signing
Client.changed = function() MusterClient.changed() L.Client.refresh() end
Client.start() MusterClient.start()
local ev = folder.Event.OnClientEvent
local s = ShipSim.new("Jaeger", 0, 0, 0, CLOCK)
ev:Fire("spawned", { id = 1, hull = "Jaeger", owner = 1, helm = 1, health = 1500, maxHealth = 1800, flags = 0, state = ShipSim.pack(s), fit = {} })
local function frames(n) for _ = 1, n do CLOCK += 1 / 60 for _, fn in BOUND do fn(1 / 60) end end end
local uis, cas = game:GetService("UserInputService"), game:GetService("ContextActionService")
local B, E = Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode.E, UserInputType = Enum.UserInputType.Keyboard }
local function stand(id) local p = Muster.post("Jaeger", id) ev:Fire("board", 1, p.x, p.y, p.z) frames(3) end
stand("port")
local ann, bo, cy = { id = 1, name = "Ann", rank = "captain" }, { id = 2, name = "Bo", rank = "mate" }, { id = 3, name = "Cyrane", rank = "hand" }
local function roll(list, at, asks) ev:Fire("muster", { ship = 1, captain = list[1].id, roll = list, at = at, asks = asks or {} }) frames(2) end
roll({ ann, bo }, { helm = 1 }) L.shot("30-a-stranger-at-the-bows", L.toasts)
uis.InputBegan:Fire(E, false) assert(sent.Ask[1] == "sign", "E asks to sign on")
local you = { id = 7, name = "Kai", rank = "hand" }
roll({ ann, bo, cy, you }, { helm = 1, sails = 3 }) L.shot("31-free-post", L.toasts)
uis.InputBegan:Fire(E, false) assert(sent.Ask[1] == "post" and sent.Ask[2] == "port", "E takes the post")
roll({ ann, bo, cy, you }, { helm = 1, sails = 3, port = 7 }) assert(Station.post() == "port", "at the bows")
assert(workspace.CurrentCamera.CameraType == Enum.CameraType.Scriptable and uis.MouseBehavior == Enum.MouseBehavior.LockCenter, "the gunner's view")
ev:Fire("order", "loose") ev:Fire("sighted", "s2", "Coaster", 400, -300, "off the port bow", nil, false, nil) frames(2) L.shot("32-the-captain-calls", L.toasts)
cas.BOUND.PostMain("PostMain", B, E) assert(sent.Ask[1] == "fire" and sent.Ask[2] == "port", "looses")
cas.BOUND.PostSecond("PostSecond", B, E) assert(sent.Ask[5] == "OilBolt", "oil bolts")
cas.BOUND.PostLeave("PostLeave", B, E) assert(sent.Ask[1] == "unpost", "leaves")
roll({ ann, bo, cy, you }, { helm = 1, sails = 7 }) assert(Station.post() == "sails" and not cas.BOUND.PostSecond, "aloft")
assert(workspace.CurrentCamera.CameraType ~= Enum.CameraType.Scriptable, "own camera again")
ev:Fire("order", "haul", 9) frames(1) L.shot("33-the-wind-shifts", L.toasts)
cas.BOUND.PostMain("PostMain", B, E) assert(sent.Ask[1] == "haul", "hauls") ev:Fire("order", "hauled")
roll({ ann, bo, cy, you }, { helm = 1 }) assert(Station.post() == nil and not cas.BOUND.PostMain, "free")
ev:Fire("share", { ShipTimber = 2, WhaleOil = 1 })
char:SetAttribute("SeaSwim", true) frames(2) assert(Client.aboard() == nil) char:SetAttribute("SeaSwim", nil) ev:Fire("muster", nil) frames(1)
-- as the captain
stand("helm") local kai = { id = 7, name = "Kai", rank = "captain" }
L.Client.act("buyShip", { id = "Jaeger" })
roll({ kai, bo, cy }, { helm = 7, port = 2, sails = 3 }, { { id = 4, name = "Dionne" }, { id = 5, name = "Dionne" } }) ev:Fire("helm", 1, 7) ev:Fire("signing", 4, "Dionne") frames(2)
uis.InputBegan:Fire({ KeyCode = Enum.KeyCode.Y }, false) assert(sent.Ask[1] == "answer" and sent.Ask[2] == 4 and sent.Ask[3] == true, "Y takes them on")
local later = task.delay rawset(task, "delay", function() end) ev:Fire("signing", 5, "Dionne") rawset(task, "delay", later) -- the lab runs every delay before a picture
L.shot("34-somebody-asks", L.toasts)
L.Client.open("posts") frames(1) L.shot("35-the-posts", L.toasts)
print("crew: all ok")
