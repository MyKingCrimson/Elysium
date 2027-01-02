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
	for _, hull in { "Skiff", "Coaster", "BellTender", "Longship", "WhiteOak", "Jaeger" } do
		local cf = CFrame.new(10, 4, -20)
		local crew = Crew.new(hull, Instance.new("Folder", workspace))
		local stage = Deck.stage(hull)
		for f = 1, 40 do Crew.begin() crew:pose(cf, f > 20 and f < 30, CLOCK + f / 60, f % 2 == 0 and 60 or 300, f < 15 or f > 33, (f < 15 or f > 33) and stage or nil) end
		assert(#crew.parts == crew.hands * 13 and #crew.frames == #crew.parts, hull .. ": thirteen pieces each")
		for _, p in crew.parts do local at = p.CFrame.Position assert(at.X == at.X and math.abs(at.X) < 90 and math.abs(at.Z) < 120, hull .. ": a piece went astray") end
				assert((#crew.rig == 6) == (stage ~= nil), hull .. ": the plank")
		Crew.begin() crew:pose(cf, false, CLOCK + 4, 40, false, nil) -- everybody back at work
		for i, at in crew.places do -- whoever hauls has a rope, and it runs through their fists
			local line = crew.lines[i]
			assert((line ~= nil and line.part.Parent ~= nil) == (at.job == "haul" and i <= crew.hands), hull .. ": a halyard for every hauler")
			if line then
				local near = math.huge -- one hand may just be reaching up
				for piece, side in { [5] = -1, [7] = 1 } do
					local on = line.part.CFrame:PointToObjectSpace(crew.parts[(i - 1) * 13 + piece].CFrame * require(storage.SailorPose).fist(at.who, side))
					near = math.min(near, math.sqrt(on.X ^ 2 + on.Y ^ 2))
				end
				assert(near < 0.6, ("%s: the fist is %.1f off the rope"):format(hull, near))
			end
		end
		crew:destroy()
	end
	-- a dressed figure takes the plain one's place as soon as all of it has arrived; belts and tools only near the camera; a bow is manned after a shot
	local Data, Pose = require(storage.SailorData), require(storage.SailorPose)
	local wardrobe = Instance.new("Folder", storage) wardrobe.Name = "ShipSailors"
	local function dress(who)
		local m = Instance.new("Model") m.Name = who
		for _, name in { "LowerTorso", "UpperTorso", "Head", "UpperArmL", "LowerArmL", "HandL", "UpperArmR", "LowerArmR", "HandR", "UpperLegL", "LowerLegL", "FootL", "UpperLegR", "LowerLegR", "FootR", "Hair", "Belt" } do
			local part = Instance.new("MeshPart", m) part.Name = name
			local joint, at = Pose.hang(who, name == "Hair" and "Head" or name == "Belt" and "LowerTorso" or name)
			part:SetAttribute("Joint", joint) part:SetAttribute("Rest", CFrame.new(0, at.Y * 0, 0)) part:SetAttribute("Trim", name == "Belt")
		end
		m.Parent = wardrobe return m
	end
	local crew = Crew.new("WhiteOak", Instance.new("Folder", workspace)) local t = CLOCK + 10
	local function run(seconds, far) for _ = 1, seconds * 60 do t += 1 / 60 CLOCK += 1 / 60 local cf, a = CFrame.new(0, 3 * math.sin(t), 0), crew.places[1]
		workspace.CurrentCamera.CFrame = cf * CFrame.new(a.x, a.y + 3, a.z + (far or 60)) Crew.begin() crew:pose(cf, false, t, far or 60, false, nil) end end
	run(1) local before = #crew.parts assert(before == crew.hands * 13 and crew.figures[1].plain, "plain until the wardrobe is there")
	for who in Data do dress(who) end run(2) assert(#crew.parts == before, "nobody puts on half a figure")
	-- on a player's machine the parts are there first; the head's mesh, clothes and pictures come later, some of them never
	local late = {} for _, m in wardrobe:GetChildren() do m:SetAttribute("All", 20) m:SetAttribute("Parts", 17) if m.Name ~= "Fisher" then table.insert(late, m) end end
	run(2) assert(#crew.parts == before, "nobody comes without clothes")
	for _, m in late do Instance.new("SpecialMesh", m.Head) Instance.new("SurfaceAppearance", m.UpperTorso) Instance.new("Shirt", m) end
	run(12) -- Fisher's never come: after a while he is taken as he is, and when they do come the next copy still holds
	Instance.new("SpecialMesh", wardrobe.Fisher.Head) Crew.setQuality(0) run(1) Crew.setQuality(2) run(1)
	assert(#crew.parts == crew.hands * 16 and #crew.frames == #crew.parts, "all dressed: " .. #crew.parts) for _, f in crew.figures do assert(not f.plain) end run(0.5, 30) for i = 1, 3 do assert(crew.figures[i].trim.Parent == crew.folder, "belts on") end
	for i, p in crew.parts do assert(p.CFrame == crew.frames[i] and p.CFrame.Position.Y > -60, "every part is moved") end
	local one = crew.figures[1]
	run(0.2, 90) run(0.2, 105) assert(one.trim.Parent, "not put away at the edge") run(0.2, 115) assert(not one.trim.Parent, "put away far off")
	run(0.2, 105) assert(not one.trim.Parent, "nor taken out at the edge") run(0.1, 90) assert(crew.figures[1].trim.Parent and one.trims[1].CFrame.Position.Y > -60, "and back")
	for _, p in one.parts do p.CastShadow = true end one.shades = table.clone(one.parts) run(0.1, 150) assert(not one.shade and not one.parts[1].CastShadow, "no shadow far off") run(0.1, 60) assert(one.parts[1].CastShadow, "and back with it")
	-- far off and behind the camera the limbs move less often, yet nobody leaves the deck in any picture
	local posed, joints = 0, Pose.joints Pose.joints = function(...) posed += 1 return joints(...) end
	local was = {} for _, far in { 60, 170, 260, -60 } do
		posed = 0 for _ = 1, 60 do run(1 / 60, far) for i, f in crew.figures do local at, p = crew.places[i], crew.frames[f.first + 1].Position - Vector3.new(0, 3 * math.sin(t), 0) assert((p - Vector3.new(at.x, at.y + 3, at.z)).Magnitude < 4.5, "off the deck at " .. far) end end
		table.insert(was, posed) end
	Pose.joints = joints print("poses a second at 60, 170, 260 studs and behind the camera:", table.concat(was, ", ")) assert(was[2] < was[1] * 0.75 and was[3] < was[1] * 0.45 and was[4] < was[1] * 0.6)
	local all = crew.hands run(1, 420) assert(crew.hands == math.ceil(all * 0.5), "fewer very far off: " .. crew.hands) run(1, 370) assert(crew.hands < all) run(1, 300) assert(crew.hands == math.ceil(all * 0.75), "some back: " .. crew.hands) run(1, 200) assert(crew.hands == all and #crew.parts == #crew.frames, "all of them again")
	local bow for i, at in crew.places do if at.job == "bow" and i <= crew.hands then bow = bow or i end end assert(bow, "somebody has a bow")
	crew:fired(crew.places[bow].post, t) run(1) assert(crew.ready == 1, "they stand to it") run(40) assert(crew.ready == 0, "and stand down")
	Crew.setQuality(3) run(1) crew:held({ [crew.places[bow].post] = 7 }) run(0.2) local gone = 0 for i = 1, crew.hands do if crew.away[i] then gone += 1 assert(crew.frames[crew.figures[i].first + 1].Position.Y < -4000, "room for a player") end end assert(gone == 1)
	crew:held({}) run(0.2) for i = 1, crew.hands do assert(crew.frames[crew.figures[i].first + 1].Position.Y > -60, "the hand is back") end
	-- a ship ten thousand studs from where the figures were dressed: on her deck in the very first picture, every part, dressed or plain
	do
		local real, out, seen = workspace.BulkMoveTo, CFrame.new(8000, 3, -6000), 0
		for _, plain in { false, true } do
			wardrobe.Name = plain and "Away" or "ShipSailors"
			for _, hull in { "WhiteOak", "Ironside", "Bulwark", "Deepmaw" } do
				local c = Crew.new(hull, Instance.new("Folder", workspace))
				for f = 1, 30 do
					rawset(workspace, "BulkMoveTo", function(_, p, l) assert(#p == #l) for _, x in p do if x.Name ~= "Halyard" and x.Name ~= "Whipping" and x.Name ~= "Fall" then seen += 1 local d = (x.CFrame.Position - out.Position).Magnitude assert(d < 200 or x.CFrame.Position.Y < -4000, ("%s: %s stood %.0f studs from the ship before its first move"):format(hull, x.Name, d)) end end real(workspace, p, l) end)
					c:pose(out, false, t + f / 60, 60, false, nil)
				end
				for _, p in c.parts do assert((p.CFrame.Position - out.Position).Magnitude < 200, hull .. ": on her deck") end
				c:destroy()
			end
		end
		rawset(workspace, "BulkMoveTo", real) wardrobe.Name = "ShipSailors" assert(seen > 1000)
	end
	-- two full ships side by side, hands moved as on a fast machine: what the poses cost
	local other = Crew.new("Jaeger", Instance.new("Folder", workspace)) run(1)
	local real, n = os.clock(), 600 for _ = 1, n do t += 1 / 60 local cf = CFrame.new(0, 3 * math.sin(t), 0) Crew.begin() crew:pose(cf, false, t, 60) other:pose(cf, false, t, 60) end
	print(("two full ships: %d hands, %d parts, %.3f ms a picture on the stand-ins"):format(crew.hands + other.hands, #crew.parts + #other.parts, (os.clock() - real) / n * 1000))
	crew:destroy() other:destroy() Crew.setQuality(2) wardrobe:Destroy()
	stand("mend") roll({ ann, bo, cy, you }, { helm = 1, mend = 7 }) assert(Station.post() == "mend", "at the repairs")
	local function flags(n) s.t = CLOCK storage.ShipRemotes.State.OnClientEvent:Fire(1, ShipSim.pack(s), 0, 900, 0.8, 0, 1, 1, 1, 1, 0, 1, 1, 0.5, 0, 0, false, n) end
	local function feet() local p = Client.ship().predict.pose local x, y, z = ShipSim.toShip(p, root.Position.X, root.Position.Y, root.Position.Z) return x, y - 3, z end
	local stage = Deck.stage("Jaeger")
	flags(64 + 128) frames(240)
	local x, y, z = feet() assert(math.abs(x - stage.x) < 0.3 and math.abs(y - stage.y) < 0.3, ("on the plank: %.1f %.1f %.1f"):format(x, y, z))
	assert(Client.aboard() == 1, "still aboard over the side")
	flags(64) frames(240) x, y, z = feet() assert(math.abs(x) < 17 and y > 12, ("back over the rail: %.1f %.1f %.1f"):format(x, y, z))
end
-- a player at a post works with their own body, and every client sees it
do
	local Hands, Layers, Pose = require(storage.ShipHands), require(storage.CharacterLayers), require(storage.SailorPose)
	local players, uhum = game:GetService("Players"), Instance.new("Humanoid", char) uhum.Health = 100
	rawset(players, "GetPlayerByUserId", function(_, id) return id == 7 and me or nil end)
	root.Size = Vector3.new(2, 2, 1) uhum.HipHeight = 2 uhum.MoveDirection = Vector3.zero
	-- the figure put together again from the turns, limb by limb
	local function fist(work, side)
		local t = work.turn
		local s = side > 0 and "R" or "L"
		local hip = root.CFrame * CFrame.new(0, -3, 0) * CFrame.new(Vector3.new(0, 3, 0) + work.shift) * t.R
		local back = hip * t.W
		local upper = back * CFrame.new(side * 1.45, 1.35, 0) * t[s .. "S"]
		return (upper * CFrame.new(0, -0.85, 0) * t[s .. "E"] * CFrame.new(0, -1.15, 0)).Position
	end
	for _, id in { "sails", "watch", "oil", "port", "starboard", "fore" } do
		stand(id) workspace.CurrentCamera.CFrame = CFrame.new(root.Position) roll({ ann, bo, cy, you }, { helm = 1, [id] = 7 }) ev:Fire("posts", 1, { helm = 1, [id] = 7 }) frames(90)
		local state = Layers.peek(char)
		assert(state and state.work and state.work.weight == 1, id .. ": at work")
		for key, cf in state.work.turn do assert(cf.Position.Magnitude < 1e-6 and cf.UpVector.X == cf.UpVector.X, id .. " " .. key) end
		local joint = Instance.new("Motor6D")
		assert(Layers.apply(char, "RS", joint, CFrame.identity).UpVector.Y < 0.99, id .. ": the arm is laid over the walk")
		if id == "sails" then -- the rope runs through a player's fists too
			local line for _, l in Client.byId(1).crew.lines do if l.part.Parent and (l.part.Position - root.Position).Magnitude < 90 then
				local near = math.huge
				for _, side in { -1, 1 } do local on = l.part.CFrame:PointToObjectSpace(fist(state.work, side)) near = math.min(near, math.sqrt(on.X ^ 2 + on.Y ^ 2)) end
				line = math.min(line or math.huge, near)
			end end
			assert(line and line < 0.6, "the fist is " .. tostring(line) .. " off the rope")
			uhum.MoveDirection = Vector3.new(1, 0, 0) frames(2) root.CFrame += Vector3.new(0, 0, 3) frames(40)
			assert(state.work == nil, "a step of one's own ends it") uhum.MoveDirection = Vector3.zero frames(120)
			assert(state.work and state.work.weight == 1, "and standing still brings it back")
		end
	end
	ev:Fire("fired", 1, "fore", 0, 0, 1, "KeelHarpoon", ShipSim.pack(s), 5) frames(3)
	roll({ ann, bo, cy, you }, { helm = 1 }) ev:Fire("posts", 1, { helm = 1 }) frames(40)
	assert(Layers.peek(char).work == nil, "gone from the post, gone from the work")
end
print("crew: all ok")
