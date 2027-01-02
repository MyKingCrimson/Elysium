-- The seas under the ground are water like every other: covered, swum, dived and breathed the same way, and nothing of the sea above is seen or felt there.
LEVELS = {}
local RS, SSS, SS = services.ReplicatedStorage, services.ServerScriptService, services.ServerStorage
local set = make("Folder", "Diving", RS)
for _, n in { "DiveConfig", "DiveGround", "DiveRules", "DiveMove", "SwimPose", "DiveSack", "DiveEdge", "DivePlaces", "DivePlaceFinds", "SeaAnimalMoves", "SeaAnimal", "SeaAnimalWill", "SeaAnimalLiving", "SeaAnimalBlows", "SeaAnimalWater", "DivePlace", "DiveFilm", "InnerWater", "DiveSites", "DiveItems", "DiveLook", "DiveLife", "DiveBeasts", "DiveEel", "DiveFloor", "DiveStrew", "DiveCrawl", "DiveScene", "DiveHud", "DiveClient" } do place(n, set) end place("WaterEdge", RS)
for _, n in { "SeaWater", "Sea", "SeaConfig", "SeaField", "SeaBedData", "SeaShoreData", "SeaClear", "SeaWhirl", "SeaBeast", "SeaChurn" } do if MODS[n] then place(n, RS) end end
local Sea = lib("Sea") Sea.setClock(0, 1)
place("SeaClock", RS, { now = function() return clock end })
place("QualityService", RS, { GetLevel = function() return 1 end, OnChanged = function() end })
local hex = Color3.fromHex
local theme = { Color = {}, Sea = { foam = hex("#ffffff"), orchard = { deep = hex("#1d3d47") }, reefs = { deep = hex("#14505a") }, under = { deep = hex("#0E1D24") }, core = { deep = hex("#060709") } } }
THEME(theme, hex)
place("ElysiumTheme", RS, theme)
place("MorayRig", RS, { Parts = {} })
place("MorayMotion", RS, { Strike = { frames = 146 }, new = function() return {} end, update = function() return {} end })
local function label(_, _, props) local l = make("TextLabel") l.Text = "" for k, v in props or {} do l[k] = v end return l end
place("ElysiumUI", RS, { Theme = theme, isTouch = function() return false end, screen = function() local r, g = make("Frame"), make("ScreenGui") return r, g end, new = function(c, props) local i = make(c) for k, v in props or {} do i[k] = v end return i end, text = label, halo = function() end, button = function(_, _, props) return make("TextButton") end, bar = function() local b = { frame = make("Frame"), fill = make("Frame") } b.fill.BackgroundColor3 = 0 function b.set(v) assert(v == v) b.v = v end return b end })
place("LimbService", SSS, { hit = function(char, by, blow) BITTEN = blow.Wound end })
place("DiveService", SSS)
ME = make("Player", "Ringbearer")
players.LocalPlayer, players.list = ME, { ME }
make("PlayerGui", "PlayerGui", ME)
rawget(ME, "d").CharacterRemoving = signal()
local Sites = lib("DiveSites")
local function body(x, y, z)
	local char = make("Model", "Body", workspace)
	local root = make("Part", "HumanoidRootPart", char) root.Size, root.CFrame = Vector3.new(2, 2, 1), CFrame.new(x, y, z)
	char.PrimaryPart = root make("Part", "Head", char) make("Humanoid", "Humanoid", char)
	ME.Character = char
	return root
end
local said = {}
local Service = lib("DiveService")
Service.init({ current = function() return { inv = { bag = {}, bar = {} }, attributes = { Vigor = 10 } } end, notify = function(_, t) table.insert(said, t) end, carry = function() return 10, 100 end })
Service.start()
local ask = function(op, arg) return SS:FindFirstChild("DiveAdmin"):Invoke(op, ME, arg) end
local Client = lib("DiveClient")
Client.start()
local Water, M = lib("InnerWater"), lib("DiveConfig").Move
if not Sea.at then
	Water.into(ME, Vector3.new(0, -3010, 0)) check(not Water.covers(0, 0) and Water.below() == nil, "an older sea: nothing is there, as before")
	print("  an older sea, which knows nothing of the waters below")
else
	local L, cam = services.Lighting, workspace.CurrentCamera
	local function where(water) -- open water a good way from the islands
		for x = -12000, 12000, 700 do for z = -5000, 5000, 700 do
			if water.covers(x, z) and water.base - water.bed(x, z) > 90 then return x, z end
		end end
		error("no open water in " .. water.id)
	end
	for _, id in { "under", "core" } do
		local water = Sea[id]
		local x, z = where(water)
		Water.into(ME, Vector3.new(x, water.base - 20, z))
		check(Water.below() == id and Water.covers(x, z) and Water.pool() == nil and math.abs(Water.level(x, z, 5) - water.base) < 1, id .. " is chosen")
		check(Water.region(x, z) == id and Water.depth(x, z, 5) > 90, "its own word and depth")
		ME:SetAttribute("InCave", "Below") Water.into(ME, Vector3.new(x, water.base - 20, z)) check(Water.covers(x, z), "the mark of the world below is no mine")
		ME:SetAttribute("InCave", "CoalCave") Water.into(ME, Vector3.new(x, water.base - 20, z)) check(not Water.covers(x, z), "a dry mine as deep as that stays dry")
		ME:SetAttribute("InCave", "Below")
		L.FogStart, L.FogEnd, L.FogColor = 3, 777, hex("#123456")
		local root = body(x, water.base + 4, z)
		local char, human = ME.Character, ME.Character:FindFirstChild("Humanoid")
		human.Health, human.HipHeight = 100, 2
		local swam, breath
		for f = 1, 60 * 24 do

			cam.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 2, 8), root.Position)
			tick(1 / 60) Client.step(1 / 60)
			local d = Service.state(ME)
			if Client.isSwimming() then swam = true end
			if f == 300 then root.CFrame = CFrame.new(x, water.base - 40, z) end
			if f > 300 then root.CFrame = CFrame.new(root.Position.X, water.base - 40, root.Position.Z) end
			if f == 420 then
				check(d.wet and d.under and d.region == id and math.abs(d.depth - 40) < 2, ("the server: under, %.1f deep in %s"):format(d.depth, d.region))
				check(L.FogEnd == 120 and math.abs(L.FogColor.R - hex(if id == "under" then "#0E1D24" else "#060709").R) < 1e-3, "the mist takes the water's tone")
				breath = d.rules.breath
			end
		end
		check(swam, "the body swims")
		local d = Service.state(ME)
		check(d.rules.breath < breath and d.rules.cold > 0, "breath goes, cold comes")
		check(d.pool and next(lib("DivePlace").all()) == nil, "no place of the upper sea is there")
		local sunk = Service.sink(Vector3.new(x, water.base - 1, z)) check(sunk.Y < water.base - 1 and sunk.Y > water.base - 200, "a drowned pack sinks there, not to the bed of the upper sea")
		root.CFrame = CFrame.new(x, water.base + 60, z)
		cam.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 2, 8), root.Position)
		for _ = 1, 60 do tick(1 / 60) Client.step(1 / 60) end
		check(L.FogEnd == 777 and math.abs(L.FogColor.R - hex("#123456").R) < 1e-3, "above the water the mist is as it was")
		ME:SetAttribute("InCave", "CoalCave") tick(1 / 60) Client.step(1 / 60) check(not Client.isSwimming(), "into a dry mine: out of the water") ME:SetAttribute("InCave", nil)
		print(("  %s: swum and dived at %d, %d; %.0f studs of water"):format(id, x, z, Water.depth(x, z, 5)))
	end
end
