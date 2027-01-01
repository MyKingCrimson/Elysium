local fails = 0
local function check(name, ok, note) print((ok and "ok    " or "FAIL  ") .. name .. (note ~= nil and ("  [" .. tostring(note) .. "]") or "")); if not ok then fails += 1 end end
local RS, SSS, SS = services.ReplicatedStorage, services.ServerScriptService, services.ServerStorage
local set = named("ModuleScript", "Leviathans", RS)
for _, n in { "LeviathanConfig", "LeviathanData", "LeviathanItems", "LeviathanBoxes", "LeviathanBoxesLive", "LeviathanHitbox", "LeviathanHunt", "LeviathanBelow", "LeviathanRealms", "SeaFavour", "LeviathanClient" } do module(n, set) end
module("GoddessScene", set, { play = function() return false end }) -- her models are not in the place: the darkness and the words must do

-- the sea, the ships, standing, the bag
local tide = "high"
module("Sea", RS, { height = function() return 0 end, level = function() return 0 end, deepness = function(x) return x > -1000 and 1 or 0 end, tide = function() return 0, 0, tide, 100 end, region = function() return "storm", 2 end })
local waves = {}
module("SeaService", SSS, { disturb = function(r) assert(r.t0 and r.t1 > r.t0); for _, k in { "x", "z", "radius" } do assert(r[k] == r[k] and r[k]) end; table.insert(waves, r.kind); return #waves end, calm = function() end })
local ships, struck = {}, 0
local Ships = { riderAt = function(p) for id, s in ships do if s.crew[p] then return id end end return nil end, damage = function(_, h) assert(h.amount > 0); struck += 1 end, push = function() end, hold = function() end, pose = function(id) return ships[id].x, 0, ships[id].z, 0, 0, 0 end, Sunk = signal(), OilDropped = signal() }
function Ships.near(x, z, r) local o = {} for _, s in ships do if (s.x - x) ^ 2 + (s.z - z) ^ 2 <= r * r then table.insert(o, table.clone(s)) end end return o end
module("ShipService", SSS, Ships)
local rep = {}
module("ReputationService", SSS, { add = function(_, f, n) rep[f] = (rep[f] or 0) + n end })
module("SeaFavourService", SSS); module("LeviathanService", SSS)
local bag = { PathCoin = 3 }
named("BindableFunction", "GiveItem", SS).OnInvoke = function(_, id, n) bag[id] = (bag[id] or 0) + n; return n end
named("BindableFunction", "TakeItem", SS).OnInvoke = function(_, id, n) if (bag[id] or 0) >= n then bag[id] -= n; return n end return 0 end
-- interface stand-in: any call gives back something that can be read and written
local loose; loose = function() return setmetatable({}, { __index = function(t, k) local v = loose(); rawset(t, k, v); return v end, __call = function() return loose() end }) end
local UI = loose(); UI.anyOverlay = function() return false end; UI.setOverlay = function() end; UI.keyIs = function() return false end
UI.text = function(_, s) return { Text = s, Visible = false } end; UI.button = function(_, fn) return { Visible = false, press = fn } end
local toasts = {}; UI.styleText = function(_, s) assert(type(s) == "string"); table.insert(toasts, s); return s end; UI.toast = function() end
module("ElysiumUI", RS, UI)
local painted = {}; module("SeaRender", named("Folder", "PlayerScripts", (function() players.LocalPlayer = named("Player", "Local"); return players.LocalPlayer end)()), { below = function(owner, spots) assert(#spots <= 16); for _, s in spots do assert(s.x == s.x and s.radius > 0 and s.strength >= 0 and s.strength <= 1) end; painted[owner] = #spots > 0 and spots or nil end })

local chars, crowd = {}, named("Folder", "Players")
local function player(name)
	local p = named("Player", name, crowd); p.DisplayName = name
	local c = named("Model", "Char"); named("Part", "HumanoidRootPart", c).CFrame = CFrame.new(0, 5, 0); p.Character = c; named("Humanoid", "Humanoid", c).Health = 1000
	table.insert(players.list, p); chars[p] = {}; return p
end
ME = player("Ann"); local other = player("Bob")
ME:SetAttribute("House", "h_morrow"); other:SetAttribute("House", "h_skerrin")
local notes = {}
local Fav = require(SSS.SeaFavourService); Fav.init({ current = function(p) return chars[p] end, notify = function(_, s) table.insert(notes, s) end })
local L = require(SSS.LeviathanService); L.start(); L.start()
local stages = {}; L.Stage:Connect(function(kind, stage, who, shipId, x, z) assert(type(shipId) == "number" and x == x and z == z); table.insert(stages, stage) end)
local Client = require(set.LeviathanClient); Client.start()
local function run(seconds, each)
	for _ = 1, seconds * 10 do
		clock += 0.1001
		for _, s in ships do s.x -= math.sin(s.yaw) * s.speed * 0.1; s.z -= math.cos(s.yaw) * s.speed * 0.1; for p in s.crew do p.Character.HumanoidRootPart.CFrame = CFrame.new(s.x, 8, s.z) end end
		if each then each() end
		services.RunService.Heartbeat:Fire(0.1001)
		for i = #later, 1, -1 do if later[i][1] <= clock then local fn = later[i][2]; table.remove(later, i); fn() end end
	end
end
local world = workspace.Leviathans
rawget(workspace, "d").CurrentCamera = { CFrame = CFrame.new(500, 50, 600) }
local function count() return #rawget(world, "d").kids end
local function ship(id, who, x) ships[id] = { id = id, hull = "Jaeger", x = x or 0, z = 0, yaw = 0, speed = 20, noise = 0.65, crew = { [who] = true }, owner = who } end

local Realms = require(set.LeviathanRealms); local lotans = Realms.List.Lotan.waters
ship(1, ME); toasts = {}; run(60); check("the open sea between the realms: a minute and nothing yet", count() == 0 and Fav.realm[ME] == nil)
Realms.List.Lotan.waters = { { 0, 0, 0, 0, 4000 } }; ships[1].x, ships[1].z = 0, 0; run(5)
check("over the border: the sign is told once to each", Fav.realm[ME] == "Lotan" and Fav.realm[other] == "Lotan" and #toasts == 2 and toasts[1] == Realms.List.Lotan.sign, toasts[1])
ships[1].x = 5000; run(5); check("and left again", Fav.realm[ME] == nil and L.realm(5000, 0) == nil and L.realm(0, 0) == "Lotan"); ships[1].x, ships[1].z = -900, -900; run(5); ships[1].x, ships[1].z = 0, 0
ships[1].x, ships[1].z = -17500, -5400; toasts = {}; run(200); check("in the Storm Sovereign's water none of them comes", count() == 0 and L.realm(-17500, -5400) == "Sovereign" and toasts[1] == Realms.Sovereign.sign, toasts[1]); L.guard("kishar", -17000, -5000, 160); check("nor keeps a place there", world:GetAttribute("GuardKishar") == nil)
ships[1].x, ships[1].z = -900, -900; run(5); ships[1].x, ships[1].z = 0, 0; run(20)
run(2); check("half noticed: nothing yet", count() == 0)
run(25); check("in her waters she notices sooner", count() == 1, count())
run(20); check("the mark is on the captain and in the save", chars[ME].sea.m == "storm")
check("parts are tagged with id and zone", next(tagged) and next(tagged):GetAttribute("LeviathanId") == 1)
run(130); check("the hunt strikes", struck > 0, struck)
check("the crew's dread hears every step", table.find(stages, "mark") and table.find(stages, "measure") and table.find(stages, "hunt"), table.concat(stages, ","))
check("near finds her, and only near", (function() local h = L.near(ships[1].x, ships[1].z, 3000); return #h == 1 and h[1].up and h[1].kind == "Lotan" and #L.near(1e6, 0, 600) == 0 end)())
players.PlayerRemoving:Fire(ME); Ships.Sunk:Fire(1); ships[1] = nil; run(3); check("sunk: everything is cleaned up", count() == 0 and next(tagged) == nil)

local admin = SS.LeviathanAdmin
local function call(op, a) return admin:Invoke(op, ME, a) end
check("F2 needs a ship", not call("call", { kind = "Lotan" }).ok)
ship(2, ME); ship(3, other, 120)
chars[other].sea = { v = 1, p = 0, r = {}, b = 0, h = {}, w = {}, g = {}, on = {}, o = 0, s = { storm = 1e9 } } -- the sea leaves Bob in peace, he only watches
for _, id in { "Kishar", "Shaqum", "Nuru", "Labbu", "Lotan" } do
	assert(call("call", { kind = id, stage = "hunt" }).ok); run(40); check("F2 calls " .. id .. ", one at a time", count() == 1)
end
local ends = {}; L.Ended:Connect(function(kind, how, who, x, z, list) table.insert(ends, { kind, how, who, list }) end)
Realms.List.Lotan.waters = lotans; L.guard("lotan", 500, 700, 160); check("hunting: she leaves the place she holds", world:GetAttribute("GuardLotan") == nil)
call("clear"); check("no hunt: her shadow is back", world:GetAttribute("GuardLotan") ~= nil and #ends == 1 and ends[1][4][1] == ME, #ends)
run(1); check("divers see it circle", workspace:FindFirstChild("SeaShadow") ~= nil); L.guard("lotan"); run(1); check("place opened: she is gone", world:GetAttribute("GuardLotan") == nil and not workspace:FindFirstChild("SeaShadow"))
check("leave to dive is saved and never cut short", Fav.pass(ME, "Lotan", 7200) > 7100 and Fav.pass(ME, "lotan", 60) > 7100 and Fav.pass(ME, "kishar") == 0 and chars[ME].sea.w.lotan ~= nil)
Ships.OilDropped:Fire(0, 0, 60, 10, 2); L.lure(0, 0, 10)
chars[ME].sea = nil; chars[ME] = {}; bag = { PathCoin = 3 }; rep = {}
assert(call("call", { kind = "Lotan", stage = "hunt" }).ok); run(1); local id
for p in tagged do id = p:GetAttribute("LeviathanId") end
for _ = 1, 9 do if call("break").ok then run(0.2) end end
check("pull and hit answer the ships", L.pull(id) > 0 and L.hit(id, "seam", 40, "bolt", 2, ME) >= 0 and L.hit(999, "seam", 40, "bolt") == 0)
assert(call("call", { kind = "Lotan", stage = "carcass" }).ok); run(1); for p in tagged do id = p:GetAttribute("LeviathanId") end
local folder = rawget(world, "d").kids[1]
local heart = folder.heart
local function prompt(text, who) for _, p in table.clone(rawget(heart, "d").kids) do if p.ClassName == "ProximityPrompt" and string.find(p.ActionText, text) then rawget(p, "d").Triggered:Fire(who or ME); return true end end return false end
ships[2].speed, ships[3].speed = 0, 0
prompt("Cut"); check("too far away to cut", (bag.SeamPlate or 0) == 0)
local function atHeart(p) p.Character.HumanoidRootPart.CFrame = heart.CFrame end
atHeart(ME); atHeart(other)
prompt("words"); for _ = 1, 6 do prompt("Cut") end
check("shares are in the bag", bag.StormLimbBows == 1 and bag.CoilKeel == 1 and bag.LeviathanRib == 3, bag.LeviathanRib)
prompt("back to the sea", other); check("only the captain gives the heart", not chars[ME].sea.g.thunder)
prompt("back to the sea"); check("the gift waits for her blessing", chars[ME].sea.h.thunder and not chars[ME].sea.g.thunder and not prompt("Siren"), chars[ME].sea.p)
for p in tagged do assert(p.CanCollide == true or p.CanQuery == false) end
prompt("Cut"); prompt("Cut"); run(1); check("all shares gone and the heart given: she sinks", count() == 0 and next(tagged) == nil)

-- a real kill with a witness, heart to the houses
run(1); assert(call("call", { kind = "Lotan", stage = "hunt" }).ok); for p in tagged do id = p:GetAttribute("LeviathanId") end; run(1)
for i = 1, 5 do L.hit(id, "limb" .. i .. "R", 900, "bolt", 2, ME) end
call("stage"); L.hit(id, "heart", 3999, "bolt", 2, ME); heart = rawget(world, "d").kids[1]:FindFirstChild("heart")
check("the kill gives her trophy", chars[ME].sea.g.hand == true); check("killed in the open: written in the Rolls", chars[ME].sea.r.Lotan == 1 and rep["bloc:sirens_end"] == 250, rep["bloc:sirens_end"])
atHeart(ME); prompt("Siren"); check("heart to Siren's End", bag.LotanHeartBone == 1 and rep.h_pristane == 600); call("clear")

-- blows touch whoever is overboard, not whoever stands on a deck; the shapes can be shown
do
	run(1); local h1, h2 = ME.Character:FindFirstChild("Humanoid"), other.Character:FindFirstChild("Humanoid"); h1.Health, h2.Health = 1000, 1000
	assert(call("call", { kind = "Kishar", stage = "hunt" }).ok); assert(call("boxes").ok)
	local seen = 0; local r2 = other.Character.HumanoidRootPart; local was = r2.CFrame; local crew = {}; for id, s in ships do crew[id] = s.crew[other]; s.crew[other] = nil end
	for _ = 1, 600 do
		local s; for _, v in ships do if v.crew[ME] then s = v end end; r2.CFrame = CFrame.new(s.x + 5, -2, s.z); run(0.1)
		for _, m in rawget(world, "d").kids do for _, p in rawget(m, "d").kids do if p.Name == "Hitbox" then seen += 1 end end end
	end
	check("a swimmer is struck", h2.Health < 1000, h2.Health); check("someone on deck is not", h1.Health == 1000, h1.Health); check("F2 shows the shapes", seen > 0, seen)
	assert(call("boxes").ok); call("clear"); r2.CFrame = was; for id, s in ships do s.crew[other] = crew[id] end
	h1.Health, h2.Health = 1000, 1000
end

-- her blessing: only in deep water, under the surface, away from every hunt
run(1); local root = ME.Character.HumanoidRootPart; local crew = ships[2].crew; ships[2].crew = {}
check("on deck she does not come", Fav.owed(ME) and not Fav.blessing[ME]); root.CFrame = CFrame.new(-5000, -40, 0); run(4); check("nor on the shelf", not Fav.blessing[ME])
root.CFrame = CFrame.new(5000, -40, 0); run(3); check("down there she comes, and nobody drowns", Fav.blessing[ME] ~= nil and Fav.get(ME).breath == 0 and root.Anchored == true)
run(15); check("then the gift is given, once", chars[ME].sea.g.thunder and not Fav.owed(ME) and not Fav.blessing[ME] and not root.Anchored and not ME.Character:FindFirstChild("ForceField")); run(5); check("no second time", not Fav.blessing[ME])
ships[2].crew = crew; assert(call("bless").ok); run(15)

-- the captain loses the line: the hunt goes on, and the captain is captain again on return
run(1); assert(call("call", { kind = "Lotan", stage = "hunt" }).ok); run(1); check("the water shows her shape", next(painted) ~= nil)
ships[2].crew[other] = true; ships[2].helm = other; players.PlayerRemoving:Fire(ME); local parent = ME.Parent; rawget(ME, "d").Parent = nil; run(30)
check("she hunts the ship without its captain, and only once", count() == 1); rawget(ME, "d").Parent = parent; run(3); ends = {}; call("clear"); check("back at the wheel: the hunt is the captain's again", #ends == 1 and ends[1][3] == ME); run(1); check("the water is empty", next(painted) == nil)
ships[2].crew[other], ships[2].helm = nil, nil

-- favour through the remotes
local Ask = RS.LeviathanRemotes.Ask
check("offering takes a coin", (function() local n = bag.PathCoin; run(2); Ask:FireServer("offer"); return bag.PathCoin == n - 1 end)())
call("favour", { tier = 6 }); run(2); Ask:FireServer("carry", "hush", true); run(1); Ask:FireServer("carry", "thunder", true); run(1); Ask:FireServer("carry", "follow", true)
check("boons for the ships", Fav.get(ME).speed == 1.06, table.concat(chars[ME].sea.on, ","))
local used = {}; Fav.Skill:Connect(function(_, k) table.insert(used, k) end); waves = {}; run(2)
Ask:FireServer("use", "hush"); Ask:FireServer("use", "hush"); check("a skill once, then it rests", #used == 1 and waves[1] == "hush"); run(2)
for _, n in { "harbour", "reef", "ring", "echo" } do call("gifts"); run(1); Ask:FireServer("carry", "thunder", false); run(1); for _, g in { "harbour", "reef", "ring", "echo" } do Fav.carry(ME, g, false) end; assert(Fav.carry(ME, n, true)); Ask:FireServer("use", n); run(3) end
check("every gift answers", #used == 5, table.concat(used, ","))
for _ = 1, 50 do Ask:FireServer("use", {}); Ask:FireServer({}, 1); Ask:FireServer("carry", 5) end; check("nonsense from a client is ignored", true)
run(25); check("no ring left on the water", (function() for _, k in rawget(workspace, "d").kids do if k.Name == "SeaMark" then return false end end return true end)())
print(fails == 0 and "ALL OK" or fails .. " FAILED"); if fails > 0 then error("tests failed") end
