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
-- over the side: a player at the repairs stands on the plank beside a hired hand, and comes back over the rail
do
	local Deck, Crew = require(storage.ShipDeck), require(storage.ShipCrew)
	for _, hull in { "Coaster", "Longship", "WhiteOak", "Jaeger" } do
		local cf = CFrame.new(10, 4, -20)
		local crew = Crew.new(hull, Instance.new("Folder", workspace))
		local stage = Deck.stage(hull)
		for f = 1, 40 do crew:pose(cf, f > 20 and f < 30, CLOCK + f / 60, f % 2 == 0 and 60 or 300, f < 15 or f > 33, (f < 15 or f > 33) and stage or nil) end
		assert(#crew.parts == crew.hands * 11 and #crew.frames == #crew.parts, hull .. ": eleven pieces each")
		for _, p in crew.parts do local at = p.CFrame.Position assert(at.X == at.X and math.abs(at.X) < 90 and math.abs(at.Z) < 120, hull .. ": a piece went astray") end
				assert((#crew.rig == 6) == (stage ~= nil), hull .. ": the plank")
		crew:pose(cf, false, CLOCK + 4, 40, false, nil) -- everybody back at work
		for i, at in crew.places do -- whoever hauls has a rope, and it runs through their fists
			local line = crew.lines[i]
			assert((line ~= nil and line.part.Parent ~= nil) == (at.job == "haul" and i <= crew.hands), hull .. ": a halyard for every hauler")
			if line then
				local near = math.huge -- one hand may just be reaching up
				for piece, side in { [5] = -1, [7] = 1 } do
					local on = line.part.CFrame:PointToObjectSpace(crew.parts[(i - 1) * 11 + piece].CFrame * require(storage.SailorPose).fist(at.who, side))
					near = math.min(near, math.sqrt(on.X ^ 2 + on.Y ^ 2))
				end
				assert(near < 0.6, ("%s: the fist is %.1f off the rope"):format(hull, near))
			end
		end
		crew:destroy()
	end
	stand("mend") roll({ ann, bo, cy, you }, { helm = 1, mend = 7 }) assert(Station.post() == "mend", "at the repairs")
	local function flags(n) storage.ShipRemotes.State.OnClientEvent:Fire(1, ShipSim.pack(s), 0, 900, 0.8, 0, 1, 1, 1, 1, 0, 1, 1, 0.5, 1, 0, false, n) end
	local function feet() local p = Client.ship().predict.pose local x, y, z = ShipSim.toShip(p, root.Position.X, root.Position.Y, root.Position.Z) return x, y - 3, z end
	local stage = Deck.stage("Jaeger")
	flags(64 + 128) frames(240)
	local x, y, z = feet() assert(math.abs(x - stage.x) < 0.3 and math.abs(y - stage.y) < 0.3, ("on the plank: %.1f %.1f %.1f"):format(x, y, z))
	assert(Client.aboard() == 1, "still aboard over the side")
	flags(64) frames(240) x, y, z = feet() assert(math.abs(x) < 11 and y > 6, ("back over the rail: %.1f %.1f %.1f"):format(x, y, z))
end
print("crew: all ok")
