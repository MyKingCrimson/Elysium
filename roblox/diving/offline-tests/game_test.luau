-- One server and one client in one world, on the sea thread's real water: swim out, dive, take, lift, drown, open a held place.
LEVELS = {}
local RS, SSS, SS = services.ReplicatedStorage, services.ServerScriptService, services.ServerStorage
local set = make("Folder", "Diving", RS)
for _, n in { "DiveConfig", "DiveGround", "DiveRules", "DiveMove", "SwimPose", "DiveSack", "DiveEdge", "DivePlaces", "DivePlaceFinds", "SeaAnimalMoves", "SeaAnimal", "SeaAnimalWill", "SeaAnimalLiving", "SeaAnimalBlows", "SeaAnimalWater", "DivePlace", "DiveFilm", "InnerWater", "DiveSites", "DiveItems", "DiveLook", "DiveLife", "DiveBeasts", "DiveEel", "DiveFloor", "DiveStrew", "DiveCrawl", "DiveScene", "DiveHud", "DiveClient" } do place(n, set) end place("WaterEdge", RS)
for _, n in { "SeaWater", "Sea", "SeaConfig", "SeaField", "SeaBedData", "SeaShoreData", "SeaClear", "SeaWhirl", "SeaBeast", "SeaChurn" } do if MODS[n] then place(n, RS) end end
local Sea = lib("Sea") Sea.setClock(0, 1)
place("SeaClock", RS, { now = function() return clock end })
place("QualityService", RS, { GetLevel = function() return LEVEL or 3 end, OnChanged = function(fn) table.insert(LEVELS, fn) end })
local hex = Color3.fromHex
local theme = { Color = {}, Sea = { foam = hex("#ffffff"), orchard = { deep = hex("#1d3d47") }, reefs = { deep = hex("#14505a") } } }
THEME(theme, hex)
place("ElysiumTheme", RS, theme)
local shown = {}
local function label(_, _, props) local l = make("TextLabel") l.Text = "" for k, v in props or {} do l[k] = v end table.insert(shown, l) return l end
place("ElysiumUI", RS, { Theme = theme, isTouch = function() return false end, screen = function() local r, g = make("Frame"), make("ScreenGui") return r, g end, new = function(c, props) local i = make(c) for k, v in props or {} do i[k] = v end return i end, text = label, halo = function() end, button = function(_, _, props) return make("TextButton") end, bar = function() local b = { frame = make("Frame"), fill = make("Frame") } b.fill.BackgroundColor3 = 0 function b.set(v) assert(v == v) b.v = v end return b end })
-- the neighbours
place("MorayRig", RS, { Parts = {} })
place("MorayMotion", RS, { Strike = { frames = 146 }, new = function() return {} end, update = function() return {} end })
local ended, slain, dry, deeds, passes, circles, lured = signal(), signal(), signal(), {}, {}, {}, 0
place("LeviathanService", SSS, { Ended = ended, Slain = slain, lure = function() lured += 1 end, guard = function(kind, x) circles[kind] = x ~= nil end })
place("SeaFavourService", SSS, { deed = function(_, n) deeds[n] = (deeds[n] or 0) + 1 return 10 end, get = function() return {} end, pass = function(p, kind, s) if s then passes[kind] = s end return passes[kind] or 0 end })
place("SeaService", SSS, { DryChanged = dry })
place("ShipService", SSS, { near = function() return {} end, riderAt = function() return nil end })
place("LimbService", SSS, { hit = function(char, by, blow) BITTEN = blow.Wound end })
place("DiveService", SSS)
-- the player and the pack
local pack = { bag = {}, bar = {} }
local function count(id) local n = 0 for _, s in pack.bag do if s.id == id then n += s.count end end return n end
local full = false
local function hook(name, fn) local b = make("BindableFunction", name, SS) b.OnInvoke = fn end
hook("GiveItem", function(_, id, n) if full then return n end for _, s in pack.bag do if s.id == id then s.count += n return 0 end end table.insert(pack.bag, { id = id, count = n }) return 0 end)
hook("TakeItem", function(_, id, n) for i, s in pack.bag do if s.id == id then local t = math.min(n, s.count) s.count -= t if s.count == 0 then table.remove(pack.bag, i) end return t end end return 0 end)
ME = make("Player", "Ringbearer")
players.LocalPlayer, players.list = ME, { ME }
make("PlayerGui", "PlayerGui", ME)
rawget(ME, "d").CharacterRemoving = signal()
local function body(x, y, z)
	local char = make("Model", "Body", workspace)
	local root = make("Part", "HumanoidRootPart", char) root.Size, root.CFrame = Vector3.new(2, 2, 1), CFrame.new(x, y, z)
	char.PrimaryPart = root make("Part", "Head", char) make("Part", "LeftHand", char) make("Part", "RightHand", char).CFrame = root.CFrame
	local human = make("Humanoid", "Humanoid", char)
	ME.Character = char
	return char, root, human
end
local said = {}
local Service = lib("DiveService")
Service.init({ current = function() return { inv = pack, attributes = { Vigor = 10 } } end, notify = function(_, t) table.insert(said, t) end, carry = function() return 10, 100 end })
Service.start()
local Client = lib("DiveClient")
Client.start()
check(circles.Lotan and circles.Kishar, "the leviathans are told their places")

local char, root, human
local owedStep = 0
local function frame(dt)
	tick(dt)
	local cam = workspace.CurrentCamera
	cam.CFrame = CFrame.lookAt(root.Position - LOOKAT * 10, root.Position + LOOKAT * 10)
	Client.step(dt)
	local f, a = root:FindFirstChild("Swim"), nil
	for _, c in root:GetChildren() do if c.ClassName == "LinearVelocity" then f = c elseif c.ClassName == "AlignOrientation" then a = c end end
	local v = root.AssemblyLinearVelocity
	if f and f.ClassName == "LinearVelocity" and f.VectorVelocity then v = f.VectorVelocity else v = Vector3.new(human.MoveDirection.X * 16, v.Y - 196 * dt, human.MoveDirection.Z * 16) end
	root.AssemblyLinearVelocity = v
	root.CFrame = (a and a.CFrame and CFrame.new(root.Position + v * dt) * a.CFrame) or CFrame.new(root.Position + v * dt)
	local pose = Client.pose(char, root, dt)
	if pose then for _, j in pose do assert(j[1] == j[1] and math.abs(j[1]) < 400, "pose") end end
end
local function go(seconds, each) for _ = 1, seconds * 30 do frame(1 / 30) if each and each() then return true end end end
LOOKAT = Vector3.new(0, 0, -1)
local Sites = lib("DiveSites")
local jaeger = Sites.ById.jaeger
char, root, human = body(jaeger.x, 12, jaeger.z)
--@ the two halves begin alike up to here
go(1) KEYS[Enum.KeyCode.Space] = true go(5) KEYS[Enum.KeyCode.Space] = nil go(2)
check(char:GetAttribute("SeaSwim") == true and Client.isSwimming(), "fell in and swims")
check(math.abs(root.Position.Y - Sea.height(root.Position.X, root.Position.Z, clock)) < 6, "floats with the waves: " .. root.Position.Y)
check(Service.state(ME).wet, "the server sees it too")
check(char:GetAttribute("Swim") == "top", "head in the air: " .. tostring(char:GetAttribute("Swim")))
local breath0 = Service.state(ME).rules.breath
-- down to the wreck
KEYS[Enum.KeyCode.C] = true
go(14)
KEYS[Enum.KeyCode.C] = nil
local d = Service.state(ME)
check(root.Position.Y < -70, "at the wreck: " .. root.Position.Y)
check(root.Position.Y > jaeger.floor - 1, "not through the floor")
check(char:GetAttribute("Swim") == "under" and d.rules.breath < breath0 - 10, "holds its breath")
check(math.abs(Client.view.breath - d.rules.breath) < 3, ("bar %f server %f"):format(Client.view.breath, d.rules.breath))
check(Client.view.depth > 60, "knows how deep")
-- a find
local finds = workspace:FindFirstChild("DiveFinds")
local function nearFind(kind)
	for _, c in finds:GetChildren() do if c:GetAttribute("DiveFind") == kind then return c end end
end
local function grab(kind, wait_)
	local model = nearFind(kind)
	check(model, "there is a " .. kind)
	root.CFrame = CFrame.new(model:GetPivot().Position + Vector3.new(0, 3, 0))
	tick(0.2)
	local prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true)
	prompt.PromptButtonHoldBegan:Fire(ME)
	clock += wait_ or prompt.HoldDuration
	prompt.Triggered:Fire(ME)
	return model
end
local human0 = human
grab("iron", 0.2)
check(count("OldShipIron") == 0, "no taking faster than hands work")
grab("iron")
check(count("OldShipIron") >= 3, "iron in the pack")
check(d.taken == 1, "one of the given four")
full = true grab("cask") check(count("SealedCask") == 0 and nearFind("cask"), "a full pack leaves it there") full = false
grab("cask") grab("copper") grab("name") grab("oak")
check(d.taken == 4, "a name is not a taking: " .. d.taken)
grab("cask")
check(d.taken == 5 and said[#said]:find("More than is given"), "the fifth is noticed")
check(count("DrownedName") == 1, "carries a name")
-- far away nothing can be taken
do -- the hands go to what is being taken, show it, and let go
	local hub, prompt = services.ProximityPromptService, nearFind("chest"):FindFirstChildWhichIsA("ProximityPrompt", true)
	hub.PromptButtonHoldBegan:Fire(prompt) frame(1 / 30) check(Client.pose(char, root, 1 / 30), "a pose at the chest")
	check(Client.reaching(), "reaches for the chest")
	hub.PromptTriggered:Fire(prompt) hub.PromptButtonHoldEnded:Fire(prompt) frame(1 / 30) check(Client.reaching(), "holds it for a moment")
	for _ = 1, 70 do frame(1 / 30) end check(not Client.reaching(), "and lets go")
	hub.PromptButtonHoldBegan:Fire(prompt) frame(1 / 30) hub.PromptButtonHoldEnded:Fire(prompt) check(not Client.reaching(), "whoever lets the key go lets the chest go")
	hub.PromptButtonHoldBegan:Fire(prompt) frame(1 / 30) human.MoveDirection = Vector3.new(1, 0, 0) frame(1 / 30) check(not Client.reaching(), "whoever swims on lets go") human.MoveDirection = Vector3.zero
	hub.PromptButtonHoldBegan:Fire(human) check(not Client.reaching(), "other prompts are none of its business")
end
do local model = nearFind("chest") local was = root.CFrame root.CFrame = CFrame.new(root.Position + Vector3.new(60, 0, 0)) tick(0.2)
	local prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true) prompt.PromptButtonHoldBegan:Fire(ME) clock += 5 prompt.Triggered:Fire(ME)
	check(count("PathCoin") == 0, "not from sixty studs away") root.CFrame = was end
-- kit
local function use(id) for i, s in pack.bag do if s.id == id then Service.use(ME, pack.bag, i) return end end error("no " .. id) end
SS:FindFirstChild("DiveAdmin"):Invoke("kit", ME)
tick(0.2)
human.Health = 100
local oil = count("WhaleOil")
use("DiversLamp") check(count("WhaleOil") == oil - 1 and char:GetAttribute("DiveLamp") > clock, "the lamp burns oil")
frame(1 / 30)
check(workspace:FindFirstChild("DiveScene"):FindFirstChild("DiveLamp"), "and is seen")
go(1) check(lured > 0, "and from below")
SS:FindFirstChild("GiveItem"):Invoke(ME, "BogOak", 20)
local wood = count("BogOak")
use("LiftBladder") check(count("BogOak") == 0 and wood > 0, "the heaviest goes up")
local lift = finds:FindFirstChild("DiveLift")
for _ = 1, 100 do tick(0.2) end
human.Health = 100
check(math.abs(lift.Position.Y - Sea.height(lift.Position.X, lift.Position.Z, clock)) < 4, "it bobs at the surface")
root.CFrame = CFrame.new(lift.Position) tick(0.2)
lift:FindFirstChildWhichIsA("ProximityPrompt").Triggered:Fire(ME)
check(count("BogOak") == wood and not finds:FindFirstChild("DiveLift"), "taken once, and gone")
-- a name given back
use("DrownedName") check(count("DrownedName") == 0 and deeds.name_returned == 1, "the words are said")
-- drowning, and a death that leaves nothing behind
Client.step(1 / 30)
KEYS[Enum.KeyCode.C] = true
human.Health = 100
SS:FindFirstChild("DiveAdmin"):Invoke("breath", ME, 0.02)
root.CFrame = CFrame.new(jaeger.x + 40, -40, jaeger.z)
local t0 = clock
go(20, function() return human.Health <= 0 end)
check(human.Health <= 0 and clock - t0 > 6, "drowned after " .. clock - t0)
KEYS[Enum.KeyCode.C] = nil
Client.step(1 / 30)
check(not Client.isSwimming(), "the dead do not swim")
local sunk = Service.sink(root.Position)
check(sunk.Y >= jaeger.floor and sunk.Y <= root.Position.Y, "the pack sinks")
-- a held place
char:Destroy()
local toll = Sites.ById.toll
char, root, human = body(toll.x, -100, toll.z)
tick(0.2) tick(0.2)
check(Service.state(ME).wet, "at the Toll Fleet")
local before = count("StormGlass")
local st = Service.state(ME)
grab("glass") check(count("StormGlass") > before and st.heed > 0.1, "everything can be taken, and is heard: " .. st.heed)
do -- she comes: warned, chosen, struck; and past whoever got away
	local came, spot = 0, root.CFrame
	rawget(RS:FindFirstChild("DiveRemote"), "d").OnClientEvent:Connect(function(what) if what == "comes" then came += 1 end end)
	local function blow(away) human.Health = 100 st.rules.breath = 40 root.CFrame = spot SS:FindFirstChild("DiveAdmin"):Invoke("heed", ME, 1) local t0 = clock tick(0.2) check(human.Health > 95, "first the warning") for _ = 1, 20 do st.rules.breath = 40 tick(0.2) if away and clock - t0 > 2.2 then root.CFrame = spot + Vector3.new(20, 0, 0) end end return human.Health end
	local left = blow(false) check(left < 45 and left > 20, "the blow: " .. left) check(came == 1 and st.heed < 0.6, "once: " .. came)
	check(blow(true) > 90, "and past whoever swam clear") root.CFrame = spot
	SS:FindFirstChild("DiveAdmin"):Invoke("heed", ME, 0.5) st.rules.breath = 40 for _ = 1, 100 do tick(0.2) st.rules.breath = 40 end check(st.heed < 0.1, "whoever lies still is forgotten: " .. st.heed) human.Health = 100
end
ended:Fire("Lotan", "escaped", ME, 0, 0, { ME }) check(not ME:GetAttribute("DivePass_Lotan"), "running away calms nobody")
ended:Fire("Lotan", "letgo", ME, 0, 0, { ME }) st.heed = 0 grab("glass") check(st.heed == 0, "she lets her crew take in peace")
check(passes.Lotan == 7200, "kept with the character")
SS:FindFirstChild("DiveAdmin"):Invoke("guard", ME, { kind = "Lotan", how = "hold" })
passes.Lotan = nil
local offering = Sites.ById.offering
slain:Fire({ kind = "Nuru" }) check(RS:GetAttribute("DiveOpen_Nuru") > clock + 2000 and circles.Nuru == false, "slain: open to all")
root.CFrame = CFrame.new(offering.x, -150, offering.z) for _ = 1, 3 do tick(0.2) end
human.Health = 100
grab("toll") check(count("TollCoin") >= 4 and deeds.offering_robbed == 1, "but what was given is still hers")
clock += 2500 tick(0.2) check(circles.Nuru == true, "afterwards another one comes")
-- eel
local function typeof_(v) return v ~= nil and v.X ~= nil end
local street = Sites.ById.street
char:Destroy() char, root, human = body(street.x, -10, street.z)
for _ = 1, 3 do tick(0.2) end
local hole = finds:FindFirstChild("DiveEel")
check(hole, "an eel lives here")
root.CFrame = hole.CFrame * CFrame.new(0, 3, -9)
local hp = human.Health
for _ = 1, 100 do tick(0.2) if Service.state(ME).wet then break end end -- low water bares the street
for _ = 1, 8 do tick(0.2) Client.step(0.03) end
check(human.Health < hp - 5, "it bites whoever stays")
check(typeof_(hole:GetAttribute("Aim")) and hole:GetAttribute("Reach") <= 12.2, "clients know where to and how far")
hp = human.Health
for _ = 1, 60 do tick(0.2) root.CFrame = hole.CFrame * CFrame.new(math.sin(clock * 2.2) * 9, 5, math.cos(clock * 2.2) * 9) end
check(human.Health > hp - 30, "whoever keeps moving is mostly missed: " .. hp - human.Health)
-- life: the same for everybody, inside the quality level's number, and in soft steps
local Life = lib("DiveLife")
local fish, jellies, worst = 0, 0, 0
for i = -200, 200, 7 do for j = -200, 200, 7 do local h = Life.home(i, j) if h.school then fish += 1 check(h.school.y < -6 and h.school.y > Sites.floor(h.school.x, h.school.z, Sea.bed(h.school.x, h.school.z)) + 5, "a school swims in the water") end jellies += #h.jellies end end
check(fish > 100 and jellies > 100, "the sea lives: " .. fish .. " schools, " .. jellies .. " jellyfish")
for seed = 1, 9 do local _, was = Life.beat(0, seed) for n = 1, 900 do local k, gone = Life.beat(n / 60, seed) check(k >= 0 and k <= 1 and gone >= was - 1e-9 and gone - was < 0.06, "a beat without a jump: " .. gone - was) was = gone end end
local reef = Sites.ById.gardens
workspace.CurrentCamera.CFrame = CFrame.new(reef.x, -30, reef.z)
for n = 1, 60 do tick(0.05) Life.step(0.05, clock, true) local f, l = Life.count() check(f <= lib("DiveConfig").Life.Fish[3] and l <= 20, "within its number") end
local f, l = Life.count() check(f + l > 0 and MOVED > 0, "something swims at the gardens: " .. f .. " pieces, " .. l .. " jellyfish")
print("  at the gardens:", f, "pieces of fish,", l, "jellyfish,", MOVED, "parts moved in the last frame")
workspace.CurrentCamera.CFrame = CFrame.new(reef.x, 25, reef.z)
for n = 1, 20 do tick(0.05) Life.step(0.05, clock, false) end
local parts0 = KEEPS.Part
RS:SetAttribute("DiveLifeAt", Vector3.new(reef.x, -20, reef.z)) for n = 1, 20 do tick(0.05) Life.step(0.05, clock, true) end
workspace.CurrentCamera.CFrame = CFrame.new(0, 200, 0) RS:SetAttribute("DiveLifeAt", nil) for n = 1, 30 do tick(0.05) Life.step(0.05, clock, false) end
f, l = Life.count() check(f == 0 and l == 0, "put away: " .. f .. ", " .. l)
-- the large animals: the same for everybody, always in the water, clear of the ground and of one another's walls, in whole and smooth bodies
do
	local Beasts, B = lib("DiveBeasts"), lib("DiveConfig").Beasts
	local kinds = {}
	for i = -90, 90 do for j = -90, 90 do local b = Beasts.home(i, j) if b then
		kinds[b.kind] = (kinds[b.kind] or 0) + 1
		check(b.y < -B.Kinds[b.kind].bob[1] - 2 and b.y > b.bed + 2, b.kind .. " in the water: " .. b.y .. " over " .. b.bed)
	end end end
	check(kinds.turtle > 50 and kinds.ray > 50 and kinds.bass > 50, "all three live in the sea")
	print("  large animals in the whole sea:", kinds.turtle, "turtles,", kinds.ray, "rays,", kinds.bass, "bass")
	for _, site in Sites.Sites do for _, b in Beasts.around(site) do check(b.y < -5 and b.y > site.floor + 3, site.id .. " " .. b.kind .. " at " .. b.y .. " over " .. site.floor) end end
	for kind in B.Kinds do -- no jump from one frame to the next, and every joint holds: the point a wing turns about is the same on both sides
		local was = Beasts.pieces(kind, 0, 1, 0)
		for n = 1, 1200 do
			local is = Beasts.pieces(kind, n / 60, 1, 0)
			for k, one in is do check((one[2].Position - was[k][2].Position).Magnitude < 0.12, kind .. " moves softly") end
			local function seam(a, b) local h = B.Pieces[is[b][1]].hinge local p, q = is[a][2] * (h - B.Pieces[is[a][1]].middle), is[b][2] * (h - B.Pieces[is[b][1]].middle) check((p - q).Magnitude < 1e-4, kind .. " holds together") end
			if kind == "turtle" then seam(1, 2) seam(1, 3) elseif kind == "ray" then seam(1, 2) seam(2, 3) seam(1, 4) seam(4, 5) else seam(1, 2) seam(2, 3) end
			was = is
		end
	end
	workspace.CurrentCamera.CFrame = CFrame.new(reef.x, -30, reef.z)
	for n = 1, 30 do tick(0.05) Beasts.step(0.05, clock, true) end
	check(Beasts.count() == 0, "without its models nothing is drawn")
	local meshes = make("Folder", "DiveMeshes", RS)
	for name in B.Pieces do make("MeshPart", name, meshes) end
	for level, most in B.Most do
		LEVEL = level
		local before = nil
		for n = 1, 100 do
			tick(0.05) Beasts.step(0.05, clock, true)
			check(n < 12 or Beasts.count() <= most, "within its number")
			local box, first = workspace:FindFirstChild("DiveBeasts"), nil
			for _, p in box:GetChildren() do local c = p.CFrame.Position check(c.Y < Sea.level(c.X, c.Z, clock) and c.Y > Sites.floor(c.X, c.Z, Sea.bed(c.X, c.Z)), p.Name .. " between ground and surface") end
		end
		check(Beasts.count() > 0, "the gardens have large animals on level " .. level)
	end
	LEVEL = nil for n = 1, 30 do tick(0.05) Beasts.step(0.05, clock, true) end
	print("  at the gardens:", Beasts.count(), "large animals,", MOVED, "parts moved in a frame")
	local kinds0 = KEEPS.MeshPart
	RS:SetAttribute("DiveBeast", "ray") RS:SetAttribute("DiveBeastAt", Vector3.new(reef.x, -40, reef.z)) local c0 = Beasts.count()
	for n = 1, 20 do tick(0.05) Beasts.step(0.05, clock, true) end
	check(Beasts.count() == c0 + 1, "the F2 menu brings one")
	RS:SetAttribute("DiveBeastAt", nil) workspace.CurrentCamera.CFrame = CFrame.new(0, 200, 0) for n = 1, 20 do tick(0.05) Beasts.step(0.05, clock, false) end
	check(Beasts.count() == 0, "put away")
	meshes:Destroy()
end
-- the bright hearts for the sea: each jellyfish's own, following it every frame, and none under water
do
	local laid, sent = nil, 0
	local list = make("Folder", "PlayerScripts", ME)
	local clock0 = services.Lighting.ClockTime services.Lighting.ClockTime = 1
	place("SeaRender", list, { below = function() end, hearts = function(_, l) laid = l sent += 1 end })
	workspace.CurrentCamera.CFrame = CFrame.new(reef.x, 25, reef.z)
	for n = 1, 60 do tick(0.05) Life.step(0.05, clock, false) end
	check(laid and #laid > 6 and not laid[1].core and laid[#laid].core, "corals first, then jellyfish: " .. (laid and #laid or 0))
	local h, times = laid[#laid], sent
	local x = h.x tick(0.02) Life.step(0.02, clock, false) tick(0.02) Life.step(0.02, clock, false) check(h.x ~= x and sent <= times + 1, "it follows without being sent again")
	LEVEL = 0 for n = 1, 30 do tick(0.05) Life.step(0.05, clock, false) end
	for n = 2, #laid do check(laid[n].far >= laid[n - 1].far, "the nearest first on the lowest level") end
	LEVEL = nil for n = 1, 30 do tick(0.05) Life.step(0.05, clock, true) end check(laid == nil, "none under water")
	workspace.CurrentCamera.CFrame = CFrame.new(0, 200, 0) for n = 1, 30 do tick(0.05) Life.step(0.05, clock, false) end check(laid == nil, "none far away")
	services.Lighting.ClockTime = clock0
end
-- at the lowest water nothing swims in the air, and nothing lies in the sand
do
	local low, at = 99, 0
	for n = 0, 5400, 10 do local l = Sea.level(reef.x, reef.z, n) if l < low then low, at = l, n end end
	check(low < -15, "a real ebb: " .. low)
	workspace.CurrentCamera.CFrame = CFrame.new(reef.x, 25, reef.z)
	local seen = 0
	for n = 1, 200 do Life.step(0.05, at + n * 0.05, false) if n > 12 then for _, f in workspace:GetChildren() do if f.Name == "DiveLife" then for _, p in f:GetChildren() do local c = p.CFrame.Position local l = Sea.level(c.X, c.Z, at + n * 0.05) if c.Y ~= 0 then seen += 1 check(p.Name == "Part" or c.Y < l - 1, p.Name .. " in the air at ebb: " .. c.Y .. " over " .. l) end end end end end end
	check(seen > 1000, "life at ebb: " .. seen)
	workspace.CurrentCamera.CFrame = CFrame.new(0, 200, 0) for n = 1, 30 do tick(0.05) Life.step(0.05, clock, false) end
end
-- a place seen from above is only a hint, and what lies there doesn't show; under water it is whole again
do
	local Scene = lib("DiveScene")
	local models = make("Folder", "DiveModels", RS) local model = make("Model", reef.model, models) local stone = make("Part", "Stone", model) local glow = make("Part", "Glow", model)
	stone.CFrame, glow.CFrame = CFrame.new(reef.x, reef.floor + 12, reef.z), CFrame.new(reef.x, reef.floor + 12, reef.z)
	stone.Color, stone.Material, glow.Color, glow.Material = Color3.new(1, 1, 1), "Enum.Material.Slate", Color3.new(1, 1, 1), Enum.Material.Neon
	local find = make("Model", "clam", finds) find:SetAttribute("DiveFind", "clam") local shell = make("Part", "Shell", find)
	local function look(y, under) workspace.CurrentCamera.CFrame = CFrame.new(reef.x, y, reef.z) for _ = 1, 25 do tick(0.05) Scene.step(0.05, clock, under) end local seenOne for _, f in workspace:GetChildren() do if f.Name == "DiveScene" then local c = f:FindFirstChild(reef.model) if c then seenOne = c end end end return seenOne end
	local there = look(-30, true) check(there and there:FindFirstChild("Stone").Color.R == 1 and shell.LocalTransparencyModifier ~= 1, "whole under water")
	there = look(25, false) check(there:FindFirstChild("Stone").Color.R < 0.6 and there:FindFirstChild("Glow").Color.R < 0.6, "only a hint from above: " .. there:FindFirstChild("Stone").Color.R) check(shell.LocalTransparencyModifier == 1, "a find doesn't show from the deck")
	there = look(-30, true) check(there:FindFirstChild("Stone").Color.R == 1 and shell.LocalTransparencyModifier == 0, "whole again")
	-- weak devices get the light version, at once when the level changes, and the full one again after it
	local low = make("Model", reef.model .. "_Low", models) local few = make("Part", "Few", low) few.Color, few.Material = Color3.new(1, 1, 1), "Enum.Material.Slate" few.CFrame = CFrame.new(reef.x, reef.floor + 12, reef.z)
	local function level(n) LEVEL = n for _, fn in LEVELS do fn(n) end return look(-30, true) end
	there = level(0) check(there:FindFirstChild("Few") and not there:FindFirstChild("Stone"), "light on the lowest")
	there = level(3) check(there:FindFirstChild("Stone") and not there:FindFirstChild("Few"), "full on high")
	find:Destroy()
end
-- put straight at the surface (F2 "Above", a fall between two looks) the server sees a swimmer too, at high water as well
do
	local hook = SS:FindFirstChild("DiveAdmin")
	for k = 0, 6 do
		root.CFrame = CFrame.new(0, 400, 0) go(4)
		check(char:GetAttribute("SeaSwim") ~= true and not Service.state(ME).wet, "dry in the air")
		clock += 211 * k
		root.AssemblyLinearVelocity = Vector3.zero
		hook:Invoke("site", ME, "offering")
		go(3)
		check(Client.isSwimming() and Service.state(ME).wet and char:GetAttribute("SeaSwim") == true, "both sides know the swimmer")
		check(Client.pose(char, root, 1 / 30) ~= nil, "a pose")
	end
	do -- a full pack drags a sack down with the right hand, plate alone does not, and it goes when the diver swims on
		local function sink(load, armour) -- lets the diver hang still in deep water
			human.MoveDirection = Vector3.zero
			for _ = 1, 90 do char:SetAttribute("CarryShare", load) char:SetAttribute("GearArmor", armour) root.CFrame = CFrame.new(root.Position.X, -60, root.Position.Z) frame(1 / 30) end
			return char:FindFirstChild("DiveSack")
		end
		hook:Invoke("site", ME, "offering") go(2)
		check(not sink(0, 0), "no sack without a load")
		local sack = sink(1.2, 0) check(sack, "a full pack: the sack hangs there")
		local at = sack:FindFirstChildOfClass("Weld").C0
		check(at.Position.Y < -0.9 and at.UpVector.Y > 0.9, "straight down")
		check(not sink(0, 60), "plate alone: no sack") check(not char:FindFirstChild("DiveSack"), "and the old one is gone")
		char:SetAttribute("CarryShare", 0) char:SetAttribute("GearArmor", 0)
	end
	for k = 0, 3 do -- wading in: the body rises the moment the feet lose the ground, so the server never sees them deep
		root.CFrame, root.AssemblyLinearVelocity = CFrame.new(0, 400, 0), Vector3.zero go(4) root.AssemblyLinearVelocity = Vector3.zero
		tick(0.2)
		root.CFrame = CFrame.new(jaeger.x, Sea.height(jaeger.x, jaeger.z, clock) - 1.25, jaeger.z)
		go(2)
		check(Client.isSwimming() and Service.state(ME).wet and char:GetAttribute("SeaSwim") == true, "whoever wades in is seen by the server")
	end
	table.clear(pack.bag) table.clear(pack.bar) go(3)
	local told = hook:Invoke("floor", ME, "offering") check(tostring(told.msg):find("Bare lungs"), "warned at the floor of the Offering: " .. tostring(told.msg))
	go(6, function() return Client.view.turn end) check(Client.view.broken and human.Health > 5 and Client.view.turn and Client.view.breath > lib("DiveRules").way(Client.view.rules, Service.state(ME).env), ("told to turn back: under %s depth %.0f breath %.1f of %.1f way %.1f"):format(tostring(Client.view.under), Client.view.depth, Client.view.breath, Client.view.full, lib("DiveRules").way(Client.view.rules, Service.state(ME).env)))
	-- not everybody in the water is afloat: on a deck under the surface's line one stands
	human.Health = 100
end
-- the deep is dark, not black: what the screen shows of the water itself, by day and by night
do
	local Look, L, cam = lib("DiveLook"), services.Lighting, workspace.CurrentCamera
	local colour = L:FindFirstChild("DiveColour")
	for _, hour in { 0, 12 } do for depth = 5, 185, 20 do
		L.ClockTime = hour cam.CFrame = CFrame.new(7077, -depth, 13775)
		for _ = 1, 10 do Look.step(0.1, true, depth, clock) end
		local function shown(k) return (L.FogColor[k] * colour.TintColor[k] + colour.Brightness - 0.5) * (1 + colour.Contrast) + 0.5 end
		local lum = 0.3 * shown("R") + 0.59 * shown("G") + 0.11 * shown("B")
		check(lum > 0.04, ("nothing to see at %d by hour %d: %.3f"):format(depth, hour, lum))
		if depth > 130 then check(lum < 0.2, "the deep stays dark: " .. lum) end
	end end
end
-- the drawn sea is told how far a diver sees, only when that changes, and that the eye is out again, also when a cave has taken it away meanwhile
do
	local Look, cam = lib("DiveLook"), workspace.CurrentCamera
	local drawn, told = make("Folder", "ClientSea", workspace), 0
	cam.CFrame = CFrame.new(7077, -20, 13775)
	Look.step(0.1, true, 20, clock)
	local sight = drawn:GetAttribute("Diver")
	check(type(sight) == "number" and sight >= services.Lighting.FogEnd and sight < services.Lighting.FogEnd + 10, "the sea knows how far a diver sees: " .. tostring(sight))
	local set = drawn.SetAttribute
	rawset(drawn, "SetAttribute", function(...) told += 1 return set(...) end)
	for _ = 1, 50 do Look.step(0.02, true, 20, clock) end
	check(told == 0, "and is told once: " .. told)
	rawset(drawn, "SetAttribute", nil)
	drawn.Parent = nil
	for _ = 1, 20 do Look.step(0.1, false, 0, clock) end
	check(drawn:GetAttribute("Diver") == nil, "the eye is out: the whole sea again")
	drawn:Destroy()
end
-- everything sleeps when nobody is there
char:Destroy() ME.Character = nil
local parts = KEEPS.Model
for _ = 1, 400 do tick(0.2) end
check(#finds:GetChildren() == 0, "nothing is left awake: " .. #finds:GetChildren())
local bad = SS:FindFirstChild("DiveAdmin"):Invoke("nonsense", ME) check(bad.ok == false, "unknown tool")
RS:FindFirstChild("DiveRemote"):FireServer("nonsense") RS:FindFirstChild("DiveRemote"):FireServer(nil) RS:FindFirstChild("DiveRemote"):FireServer({})
--@ second half: places_test
-- the seventeen places and the nine animals, with stand-in models of the names the arranger gives
do
	local SeaAnimal, Moves, Places, Place, Film = lib("SeaAnimal"), lib("SeaAnimalMoves"), lib("DivePlaces"), lib("DivePlace"), lib("DiveFilm")
	local worst = 0
	for _, f in FIXTURE do -- the movement is the approved one, bone by bone
		for i, a in SeaAnimal.turns(f[1], f[2], f[3]) do for k = 1, 3 do worst = math.max(worst, math.abs(a[k] - f[4][i][k])) end end
	end
	check(#FIXTURE == 63 and worst < 0.05, ("the bones turn as in the drawing: %.4f degrees apart"):format(worst))
	check(not Places.on(), "without models the older sites stand")
	check(Sites.floor(Places.ById.Q.x, Places.ById.Q.z, -300) == lib("DiveGround").y(Places.ById.Q.x, Places.ById.Q.z, -300), "and only the land of the open sea is there")
	local store, animals = make("Folder", "DivePlaces"), make("Folder", "SeaAnimals", RS)
	for _, p in Places.List do
		local m = make("Model", "Place_" .. p.id, store)
		for i = 1, 3 do local part = make("MeshPart", p.id .. "_" .. i, m) part.Color, part.Material = Color3.new(1, 1, 1), Enum.Material.SmoothPlastic m.PrimaryPart = part end
		if p.id == "F" then m:FindFirstChild("F_3"):SetAttribute("Flash", true) end
		if p.id == "G" then m:FindFirstChild("G_3"):SetAttribute("Roof", true) end
	end
	store.Parent = RS
	for _, kind in SeaAnimal.Kinds do
		local moves, mesh = Moves[kind], make("MeshPart", "Sea_" .. kind, animals)
		mesh.Color, mesh.Material = Color3.new(1, 1, 1), Enum.Material.SmoothPlastic
		local rig = make("Bone", "Rig", mesh) rig.WorldPosition, rig.WorldCFrame = Vector3.zero, CFrame.new(0, 0, 0)
		for _, n in moves.names do make("Bone", n, rig).WorldCFrame = CFrame.Angles(0.4, 1.1, -0.3) end -- an import that turned them
		check(moves.called and SeaAnimal.seconds(kind) > 2, kind .. " has a name and a blow")
	end
	check(Places.on(), "the models are seen when they come")
	local Look, L, cam = lib("DiveLook"), services.Lighting, workspace.CurrentCamera
	local before = { MeshPart = KEEPS.MeshPart, Beam = KEEPS.Beam, ParticleEmitter = KEEPS.ParticleEmitter, PointLight = KEEPS.PointLight, Attachment = KEEPS.Attachment, Model = KEEPS.Model }
	-- the film: every place comes, stands, is filmed, goes
	while Sea.level(Places.ById.A.x, Places.ById.A.z, clock) < -1 or Sea.level(Places.ById.A.x, Places.ById.A.z, clock + 700) < -6 do clock += 20 end -- at high water: the film is no dive, at the lowest tide the street stands half dry
	rawget(ME, "d").CharacterRemoving:Fire()
	char, root, human = body(6120, 40, -3890)
	human.Health = 100
	go(3)
	-- a blow strikes whoever is in its way, once; whoever keeps away is left alone
	do
		local Blows, strikes = lib("SeaAnimalBlows"), 0
		for _, p in Places.List do
			for i, a in p.animals do
				local hit, seed, t0 = Blows.Kinds[a.kind], Blows.seed(p, i), clock
				while true do local x = Blows.act(i, seed, t0, a.kind) if x >= 0 and x < 0.3 then t0 -= x break end t0 += 0.25 end
				local life = lib("SeaAnimalLiving").new(a.kind, seed, a.size)
				local act = (hit.from + hit.to) / 2
				local where, by = life:step(Blows.road(p, i), t0 + act, 0, nil, act, SeaAnimal)
				local _, line = next(SeaAnimal.points(a.kind, by, hit.line))
				local tip = where * (line[#line] * a.size)
				if tip.Y > Sea.level(tip.X, tip.Z, t0) - 4 then continue end -- the fluke of the highest whale strikes in the air
				for _, off in { 0, 45 } do
					local there = CFrame.new(tip + Vector3.new(0, 0, off))
					clock = t0 - 6 for _ = 1, 20 do root.CFrame = there tick(0.28) end -- it has been in the water for a while
					root.CFrame, human.Health = there, 100 BITTEN = nil
					local d = Service.state(ME) if d then d.rules.breath, d.rules.cold = 60, 0 end
					local low, times, big = 100, 0, 0
					for _ = 1, 30 do root.CFrame = there tick(0.1) if human.Health < low - 5 then times += 1 big = low - human.Health end low = math.min(low, human.Health) end
					if off == 0 then
						check(times == 1 and math.abs(big - hit.harm * 100) < 4 and BITTEN == hit.wound, ("%s %s: struck %d times, %.0f health left, %s"):format(p.id, a.kind, times, low, tostring(BITTEN))) strikes += 1
					else
						check(times == 0, a.kind .. " strikes nobody out of its reach")
					end
				end
			end
		end
		check(strikes > 18, "nearly all of them") print("  the server saw " .. strikes .. " blows land")
		human.Health = 100
	end
	local hud = make("ScreenGui", "HUD", ME:FindFirstChild("PlayerGui")) hud.Enabled = true
	local home = root.CFrame.Position
	for _, level in { 3, 0 } do
		LEVEL = level for _, fn in LEVELS do fn(level) end
		cam.CameraType, cam.FieldOfView = "own", 70
		local r = SS:FindFirstChild("DiveAdmin"):Invoke("film", ME, "all")
		check(r.ok and Film.running() and hud.Enabled == false and root.Anchored, "the film runs")
		local seen, most, t, names = {}, 0, 0, 0
		while Film.running() and t < 400 do
			local dt = 1 / 30
			tick(dt) t += dt
			RENDER(dt)
			Client.step(dt)
			if Film.running() then
				local pose = Client.pose(char, root, dt) check(pose and pose.R[1] == pose.R[1], "it swims")
				local p = Places.near(root.Position.X, root.Position.Z, 0)
				check(p, "the swimmer is at a place") seen[p.id] = true
				most = math.max(most, KEEPS.MeshPart)
				check(root.Position.Y > p.y - 2 and root.Position.Y < Sea.level(root.Position.X, root.Position.Z, clock) - 1, ("%s: the swimmer is under water: %.1f"):format(p.id, root.Position.Y))
				if t % 3 < dt then
					check(cam.CFrame.Position.Y > p.y and cam.CFrame.Position.Y < Sea.level(p.x, p.z, clock) - 0.5, ("%s: the camera is under water: %.1f"):format(p.id, cam.CFrame.Position.Y))
					local w, share = Place.water(cam.CFrame.Position.X, cam.CFrame.Position.Z)
					if ME:FindFirstChild("PlayerGui"):FindFirstChild("DiveFilm"):FindFirstChildOfClass("Frame").BackgroundTransparency > 0 then check(w and share == 1 and math.abs(L.FogEnd - w.near - w.far) < 1, "its own water: " .. p.id .. L.FogEnd) end
				end
			end
		end
		check(not Film.running() and t < 17 * 18, ("it ends: %.0f s"):format(t))
		for _, p in Places.List do check(seen[p.id], "filmed " .. p.id) end
		check(#Film.results == 17, "a reading for each") for _, one in Film.results do check(one.came and one.fps > 29 and one.fps < 31, one.id .. one.fps) end
		check(hud.Enabled and not root.Anchored and cam.FieldOfView == 70 and (root.CFrame.Position - home).Magnitude < 1, "everything as before")
		print(("  the film at quality %d:	%.0f s, at most %d meshes at once"):format(level, t, most))
	end
	check(SS:FindFirstChild("DiveAdmin"):Invoke("film", ME, "Z").msg == "No such place.", "no film of nowhere")
	SS:FindFirstChild("DiveAdmin"):Invoke("film", ME, "K") check(Film.running(), "one place") Film.stop() check(not Film.running() and hud.Enabled, "broken off")
	-- the menu
	LEVEL = 3 for _, fn in LEVELS do fn(3) end
	for _, kind in SeaAnimal.Kinds do human.Health = 100 local r = SS:FindFirstChild("DiveAdmin"):Invoke("animal", ME, kind) check(r.ok and r.msg:find("swims ahead"), kind) root.CFrame = CFrame.new(6120, -20, -3890) for _ = 1, 40 do tick(1 / 30) Client.step(1 / 30) end check(workspace:FindFirstChild("DiveScene"):FindFirstChild("Sea_" .. kind), kind .. " came") end
	-- up and down over a place: its glows go when the eye leaves the water
	local C = Places.ById.C
	cam.CFrame = CFrame.lookAt(Vector3.new(C.x, -30, C.z), Vector3.new(C.x, -40, C.z - 20)) for _ = 1, 60 do tick(1 / 30) lib("DiveScene").step(1 / 30, clock, true) end
	local standing_ = Place.standing("C") check(standing_ and standing_:FindFirstChild("Wet"), "lamps and fish under water")
	cam.CFrame = CFrame.lookAt(Vector3.new(C.x, 25, C.z), Vector3.new(C.x, -40, C.z - 20)) for _ = 1, 60 do tick(1 / 30) lib("DiveScene").step(1 / 30, clock, false) end
	check(Place.standing("C") == standing_ and not standing_:FindFirstChild("Wet"), "from above only its shape")
	-- nothing is left when the diver has gone
	cam.CFrame = CFrame.new(0, 40, 0) clock += 200 for _ = 1, 700 do tick(1 / 30) lib("DiveScene").step(1 / 30, clock, false) end
	check(next(Place.all()) == nil, "every place is gone")
	for class, n in before do check(KEEPS[class] <= n + (if class == "MeshPart" then 40 else 12), ("left over: %s %d, was %d"):format(class, KEEPS[class], n)) end
	char:Destroy() ME.Character = nil
end
do -- what lies in the new places: every one wakes, lies on its own ground, can be taken, and can be breathed at
	local Places, Sites = lib("DivePlaces"), lib("DiveSites")
	check(#Sites.Sites == 16 and Sites.ById.J and Sites.ById.toll.radius == Places.Radius, "sixteen sites: " .. #Sites.Sites)
	rawget(ME, "d").CharacterRemoving:Fire()
	local seen, near = 0, 0
	for _, site in Sites.Sites do
		check(site.laid, site.id)
		local where = {}
		for _, find in site.finds do
			check(Sites.Kinds[find.kind], find.kind) check(math.sqrt(find.x ^ 2 + find.z ^ 2) < Places.Radius, site.id .. " " .. find.kind .. " outside")
			local x, z = Sites.place(site, find.x, find.z)
			local up = site.floor + find.y - Sites.ground(x, z, Sea.bed(x, z)) seen += 1 if math.abs(up) < 3 then near += 1 end
			check(site.floor + find.y < -8, site.id .. ": under the lowest water") table.insert(where, { x, site.floor + find.y, z, find.kind })
		end
		if ME.Character then ME.Character:Destroy() end
		char, root, human = body(where[1][1], where[1][2] + 3, where[1][3]) human.Health = 100 SS:FindFirstChild("DiveAdmin"):Invoke("finds", ME)
		for _ = 1, 3 do tick(0.2) end
		for _, w in where do
			local best = 1e9 for _, c in workspace:FindFirstChild("DiveFinds"):GetChildren() do if c:GetAttribute("DiveFind") == w[4] then local p = c:GetPivot().Position best = math.min(best, (p - Vector3.new(w[1], w[2], w[3])).Magnitude) end end
			check(best < 3, ("%s: a %s where the model has room for it: %.1f"):format(site.id, w[4], best))
		end
		for _, pocket in site.air do local x, z = Sites.place(site, pocket.x, pocket.z) check(Sites.air(site, x, site.floor + pocket.y, z), "air at " .. site.id) end
	end
	check(near > seen * 0.85, ("the server knows the ground: %d of %d"):format(near, seen))
	local J = Sites.ById.J local x, z = Sites.place(J, -44, -104) local sunk = Service.sink(Vector3.new(x, J.floor + 40, z))
	check(sunk.Y > J.floor + 29, "a pack sinks onto the terrace, not into it: " .. sunk.Y - J.floor)
end
do -- out over an edge, on a moving deck too, up from the crawl, and in flat from a run
	local Edge, Water = lib("DiveEdge"), lib("WaterEdge")
	local at, yaw = Vector3.new(6120, 0, -3890), 0
	local quay = make("Part", "Quay", workspace) quay.CFrame = CFrame.new(at.X, 0, at.Z - 14)
	local EDGE, TOP, RISE, WALL, LEAN = at.Z - 4, 3, 2, 1e9, 0
	local function edge() return EDGE + (quay.CFrame.Position.Z - (at.Z - 14)) end
	GROUND = function(from, by)
		if math.abs(by.Y) < 0.01 then -- level
			local face = if from.Y < TOP then edge() else edge() - WALL
			local d = from.Z - face
			if by.Z < 0 and d >= 0 and d <= -by.Z then return { Position = Vector3.new(from.X, from.Y, face), Normal = Vector3.new(0, 0, 1), Distance = d, Instance = quay } end
			return nil
		end
		local floor = if from.Z < edge() then TOP - LEAN * math.clamp(1 - (edge() - from.Z), 0, 1) else -60
		if from.Y > floor and from.Y + by.Y < floor then return { Position = Vector3.new(from.X, floor, from.Z), Normal = Vector3.yAxis, Distance = from.Y - floor, Instance = quay } end
	end
	local function gone() rawget(ME, "d").CharacterRemoving:Fire(char) char:Destroy() end
	local function wet()
		gone() char, root, human = body(at.X, Sea.height(at.X, at.Z, clock) - 1.2, at.Z) human.Health = 100
		LOOKAT = Vector3.new(0, 0, -1)
		human.MoveDirection = Vector3.zero go(1.5)
		check(Client.isSwimming(), "in the water before the quay")
		root.CFrame = CFrame.new(at.X, root.Position.Y, edge() + 2.2) human.MoveDirection = Vector3.new(0, 0, -1) go(0.1)
		TOP = Sea.height(at.X, at.Z, clock) + RISE
	end
	local function joint() return { C0 = CFrame.new(0, -1, 0), C1 = CFrame.new(0, -0.2, 0), Transform = CFrame.identity, IsA = function() return true end } end
	local function joints() local j = {} for _, k in { "R", "W", "RS", "RE", "LS", "LE", "RH", "RK" } do j[k] = joint() end return j end
	local asked = {}
	place("WeaponAnims", RS, { armTo = function(_, right, spot) asked[if right then "R" else "L"] = spot return CFrame.identity, CFrame.identity end, legTo = function(_, _, spot) asked.foot = spot return CFrame.identity, CFrame.identity end })
	local function out(run, sail)
		wet()
		services.UserInputService.InputBegan:Fire({ KeyCode = Enum.KeyCode.Space, UserInputType = "" }, false)
		if not run then human.MoveDirection = Vector3.zero end
		local last, seconds, far, loco = root.Position, 0, 0, { phase = 0 }
		table.clear(asked) local seen = {}
		while Client.isSwimming() do
			if sail then quay.CFrame += Vector3.new(0, 0, sail / 60) end
			frame(1 / 60) seconds += 1 / 60
			Client.plant(char, root, joints(), loco, 1 / 60)
			local step = (root.Position - last).Magnitude last = root.Position
			far = math.max(far, step)
			check(seconds < 3, ("the climb ends: %.2f %.2f top %.2f sea %.2f %s"):format(root.Position.Y, root.Position.Z - edge(), TOP, Sea.height(at.X, at.Z, clock), tostring(root.AssemblyLinearVelocity.Z)))
			for _, side in { "R", "L" } do local h = asked[side] seen[side] = seen[side] or h asked[side] = nil if h and Client.isSwimming() then check(math.abs(h.Z - edge()) < 0.8 + LEAN * 0.3 and h.Y < TOP + 0.4, ("the palm is on the edge: %.2f %.2f"):format(h.Z - edge(), h.Y)) end end
		end
		check(seen.R and seen.L and asked.foot, "both hands and a foot")
		check(far < 0.75, ("no leap in the climb: %.2f"):format(far))
		return seconds, loco
	end
	local s, loco = out(true)
	check(math.abs(root.Position.Y - (TOP + 3)) < 0.45 and root.Position.Z < edge() - 1.5, ("stands on the quay: %.2f %.2f"):format(root.Position.Y, root.Position.Z - edge()))
	check(root.AssemblyLinearVelocity.Z < -10 and loco.phase == math.pi, "and is running")
	local quick = s
	out(false) check(math.abs(root.AssemblyLinearVelocity.Z) < 3 and root.Position.Z > edge() - 2.2, "whoever holds still stands at the edge")
	RISE = 6.5 s = out(true) check(s > quick and s < 1.6, ("a higher wall takes longer: %.2f"):format(s)) RISE = 2
	WALL = 2 out(true) check(root.Position.Z > edge() - 1.6, "a house behind the edge is not climbed into: " .. root.Position.Z - edge()) WALL = 1e9
	LEAN = 1.2 out(true) LEAN = 0
	out(true, -9) check(root.Position.Z < edge() - 1.3 and root.Position.Z > edge() - 3.4, ("a deck under way takes its climber along: %.2f"):format(root.Position.Z - edge()))
	quay.CFrame = CFrame.new(at.X, 0, at.Z - 14)
	-- the lying that is left goes over into the pose: the same body, seen, from one frame to the next
	local move = { yaw = 0, pitch = 1.2 }
	Edge.settle(1.2, 0.2)
	local j, base = joints(), CFrame.new(4, 5, 6) * CFrame.Angles(0, 0.7, 0) local part = make("Part", "R", char) part.CFrame = base
	local rested_ = base * j.R.C0 * j.R.C1:Inverse()
	local want = base * CFrame.Angles(-1.2, 0, 0) * CFrame.Angles(0, 0.2, 0) * base:Inverse() * rested_
	Edge.plant(1e-6, part, j, nil, false)
	local got = base * j.R.C0 * j.R.Transform * j.R.C1:Inverse()
	check((got.Position - want.Position).Magnitude < 0.01 and (got.UpVector - want.UpVector).Magnitude < 0.01, "lies as it lay in the water")
	for _ = 1, 30 do j = joints() Edge.plant(1 / 60, part, j, nil, false) end check(j.R.Transform.UpVector.Y > 0.9999, "and stands")
	-- a sprint off the quay, the other way
	local function jump(speed, up)
		Edge.clear()
		TOP = Sea.height(at.X, at.Z, clock) + 2
		gone() char, root, human = body(at.X, TOP + 3, edge() + 0.6) human.FloorMaterial = Enum.Material.Air
		LOOKAT = Vector3.new(0, 0, 1) root.CFrame *= CFrame.Angles(0, math.pi, 0)
		local v, flat, deepest, t = Vector3.new(0, up, speed), 0, 1e9, 0
		root.AssemblyLinearVelocity = v
		clock += 1
		while not Client.isSwimming() and t < 3 do
			local dt = 1 / 60 t += dt
			v = Vector3.new(0, v.Y - 196 * dt, speed) root.CFrame += v * dt root.AssemblyLinearVelocity = v
			tick(dt) Client.step(dt) local pose = Client.pose(char, root, dt) if pose then flat = Edge.lying() end
		end
		check(Client.isSwimming(), "in the water") local diving = Edge.diving()
		if diving then check(root.CFrame.UpVector.Y < 0.8, "the root lies as the body lay") end
		for _ = 1, 90 do frame(1 / 60) deepest = math.min(deepest, root.Position.Y - Sea.height(root.Position.X, root.Position.Z, clock)) end
		check(Client.isSwimming() and not Edge.diving() and Edge.lying() == 0, "and swims on")
		return flat, diving, deepest
	end
	human.MoveDirection = Vector3.zero
	local flat, diving, deepest = jump(22, 30) check(diving and flat > 1, ("a flat dive: %.2f"):format(flat)) check(deepest < -1.5 and deepest > -9, "shallow: " .. deepest)
	flat, diving = jump(6, 0) check(not diving and flat == 0, "a step off the edge is no dive")
	human.FloorMaterial = nil
	GROUND = nil quay:Destroy() RS:FindFirstChild("WeaponAnims"):Destroy()
	gone() ME.Character = nil
end
