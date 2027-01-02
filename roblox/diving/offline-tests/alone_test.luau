-- The first test copy has only the sea and the movement: no ships, no leviathans, no favour. Everything must run, and the held places stay shut.
LEVELS = {}
local RS, SSS, SS = services.ReplicatedStorage, services.ServerScriptService, services.ServerStorage
local set = make("Folder", "Diving", RS)
for _, n in { "DiveConfig", "DiveGround", "DiveRules", "DiveMove", "SwimPose", "DiveSack", "DiveEdge", "DivePlaces", "DivePlaceFinds", "SeaAnimalMoves", "SeaAnimal", "SeaAnimalWill", "SeaAnimalLiving", "SeaAnimalBlows", "SeaAnimalWater", "DivePlace", "DiveFilm", "InnerWater", "DiveSites", "DiveItems", "DiveLook", "DiveLife", "DiveBeasts", "DiveEel", "DiveFloor", "DiveStrew", "DiveCrawl", "DiveScene", "DiveHud", "DiveClient" } do place(n, set) end place("WaterEdge", RS)
for _, n in { "SeaWater", "Sea", "SeaConfig", "SeaField", "SeaBedData", "SeaShoreData", "SeaClear", "SeaWhirl", "SeaBeast", "SeaChurn" } do if MODS[n] then place(n, RS) end end
local Sea = lib("Sea") Sea.setClock(0, 1)
place("SeaClock", RS, { now = function() return clock end })
place("QualityService", RS, { GetLevel = function() return 1 end, OnChanged = function() end })
local hex = Color3.fromHex
local theme = { Color = {}, Sea = { foam = hex("#ffffff"), orchard = { deep = hex("#1d3d47") }, reefs = { deep = hex("#14505a") } } }
THEME(theme, hex)
place("ElysiumTheme", RS, theme)
place("MorayRig", RS, { Parts = {} })
place("MorayMotion", RS, { Strike = { frames = 146 }, new = function() return {} end, update = function() return {} end })
place("LimbService", SSS, { hit = function(char, by, blow) BITTEN = blow.Wound end })
place("DiveService", SSS)
ME = make("Player", "Ringbearer")
players.LocalPlayer, players.list = ME, { ME }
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
for _, site in Sites.Sites do
	body(site.x, site.floor + 8, site.z)
	for _ = 1, 40 do tick(0.1) end
	check(#workspace:FindFirstChild("DiveFinds"):GetChildren() > 0, site.name .. " wakes")
	if site.guard then
		check(ask("guard", { kind = site.guard, how = "letgo" }).ok, "F2 opens " .. site.name)
		check((ME:GetAttribute("DivePass_" .. site.guard) or RS:GetAttribute("DiveOpen_" .. site.guard) or 0) > clock, site.name .. " stands open")
		check(ask("guard", { kind = site.guard, how = "hold" }).ok, "and shut again")
	end
	RS:FindFirstChild("DiveRemote"):FireServer("board")
end
-- the F2 menu: a spot by lot in every sea, and one piece of the sea's ground ahead of you
do
	local Sea, Ground = lib("Sea"), lib("DiveGround")
	for _, id in { "orchard", "storm", "north", "reefs", "south", "cradle", "bay", "sunless" } do
		local said = ask("sea", id).msg
		local p = ME.Character.PrimaryPart.Position
		check(string.find(said, "by lot") and Sea.region(p.X, p.Z) == id, "by lot in " .. id .. ": " .. tostring(said))
	end
	check(ask("sea", "moon").msg == "No such sea.", "no sea of that name")
	check(string.find(ask("piece", "longship").msg, "ahead") and string.find(services.ReplicatedStorage:GetAttribute("DiveSeaPiece"), "^longship:"), "a piece ahead of you")
	check(ask("piece", "castle").msg == "No such piece.", "no piece of that name")
end
