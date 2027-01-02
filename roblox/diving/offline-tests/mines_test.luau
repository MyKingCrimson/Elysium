-- The water inside the mines: the same strokes, breath and way out as in the sea, dry halls stay dry, and nobody notices the unseen change in the middle of a way.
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
local Water, Sea_, M = lib("InnerWater"), Sea, lib("DiveConfig").Move
local DEEP = Sites.ById.jaeger -- the mines of this test lie under a sunken ship: her floor and her air are not theirs
local home = make("Folder", "Data", make("Folder", "Mines", RS))
MODS.NeedleLake, MODS.RedCistern = function() return WAYS.NeedleLake end, function() return WAYS.RedCistern end
MODS.CoalCave = function() return { water = {} } end
for _, n in { "NeedleLake", "RedCistern", "CoalCave" } do place(n, home) end
local mines, ways = make("Folder", "Mines", workspace), make("Folder", "Passages", workspace)
local function stand(parent, name, at) local m = make("Model", name, parent) m:SetAttribute("Origin", at) return m end
local A, B = CFrame.new(DEEP.x, -700, DEEP.z), CFrame.new(DEEP.x + 3000, -900, DEEP.z - 5000) * CFrame.Angles(0, math.pi / 2, 0)
stand(mines, "CoalCave", A * CFrame.new(-60, 0, 0))
local copies = {}
for _, n in { "NeedleLake", "RedCistern" } do
	local way, off = make("Folder", n, ways), CFrame.new(0, 0, if n == "RedCistern" then 900 else 0)
	copies[n] = { stand(way, "A", A * off), stand(way, "B", B * off) }
end

-- who is where
ME:SetAttribute("InCave", "CoalCave")
local function at(way, side, x, y, z) local o = copies[way][side]:GetAttribute("Origin") return (o * CFrame.new(x, y, z)).Position end
Water.into(ME, at("NeedleLake", 1, -40, 1, 0)) check(Water.pool() == nil, "a dry tunnel under the sea is dry")
Water.into(ME, at("NeedleLake", 1, 30, -8, -25)) check(Water.pool() and math.abs(Water.pool() + 704) < 1e-3, "the way's water, though the mark still names the mine")
check(Water.depth(0, 0, 0) > 3 and Water.bed(0, 0) < -707, "its depth")
do -- a ladder that hangs in the water is climbed, not swum round
	local rungs, rung = make("Folder", "Ladders", copies.NeedleLake[1]), make("Part", "Ladder")
	rung.CanCollide, rung.Size, rung.CFrame, rung.Parent = true, Vector3.new(2, 12, 0.4), CFrame.new(at("NeedleLake", 1, 30, -6, -25)), rungs
	Water.into(ME, at("NeedleLake", 1, 30, -8, -23)) check(Water.pool() == nil and not Water.covers(0, 0), "at a ladder one climbs")
	Water.into(ME, at("NeedleLake", 1, 30, -8, -29)) check(Water.pool() ~= nil, "a step further one swims")
	Water.into(ME, at("NeedleLake", 1, 30, -14, -25)) check(Water.pool() ~= nil, "under its foot one swims")
	rungs:Destroy()
end
Water.into(ME, at("NeedleLake", 2, 30, -8, -25)) check(Water.pool() and math.abs(Water.pool() + 904) < 1e-3, "and in the other copy")
Water.into() check(Water.pool() == nil and Water.height(DEEP.x, DEEP.z, 5) == Sea.height(DEEP.x, DEEP.z, 5) and Water.depth(DEEP.x, DEEP.z, 5) == Sea.depth(DEEP.x, DEEP.z, 5), "without a place it is the sea")
ME:SetAttribute("InCave", nil)
Water.into(ME, at("NeedleLake", 1, 30, -8, -25)) check(Water.pool() == nil, "who is in no mine is in no mine's water")
ME:SetAttribute("InCave", "CoalCave")

-- along a way from end to end at a swimmer's pace, the body moved by hand, with the change in the middle
local function travel(name, speed, back)
	local path, n = WAYS[name].path, 0
	local long = 0 for i = 1, #path - 1 do long += (Vector3.new(table.unpack(path[i + 1])) - Vector3.new(table.unpack(path[i]))).Magnitude end
	local function point(s) for i = 1, #path - 1 do local a, b = Vector3.new(table.unpack(path[i])), Vector3.new(table.unpack(path[i + 1])) local l = (b - a).Magnitude if s <= l then return a + (b - a) * (s / l) end s -= l end return Vector3.new(table.unpack(path[#path])) end
	local root = body(0, 0, 0)
	local human, char = ME.Character:FindFirstChild("Humanoid"), ME.Character
	human.Health, human.MaxHealth = 100, 100
	local side = if back then 2 else 1
	local most, least, changes, was, wet, secs, gap = 0, 1e9, 0, false, 0, 0, 0
	local s, full = 0, nil
	tick(0.4) -- the server finds the body
	while s < long do
		s += speed / 30 secs += 1 / 30
		local k = if back then long - s else s
		if (side == 1) == (not back) and s > long / 2 then side = 3 - side end
		ME:SetAttribute("InCave", if side == 1 and k < 40 then "CoalCave" else name) -- the mine's name for the first steps, and late
		local p = at(name, side, point(k).X, point(k).Y + 1.5, point(k).Z) 
		root.CFrame = CFrame.new(p)
		workspace.CurrentCamera.CFrame = CFrame.lookAt(p + Vector3.new(0, 2, 8), p)
		tick(1 / 30) Client.step(1 / 30)
		local d = Service.state(ME)
		full = full or d.rules.breath
		if Client.isSwimming() then wet += 1 / 30 most = math.max(most, Client.view.depth) check(Client.view.depth < 25, ("the chest feels a depth of %.0f at %.0f of %s"):format(Client.view.depth, k, name)) end
		if Client.isSwimming() ~= was then was = not was changes += 1 end
		least = math.min(least, d.rules.breath)
		if d.wet and Client.isSwimming() then gap = math.max(gap, math.abs(Client.view.breath - d.rules.breath)) end
		check(d.pool or not d.wet, "the server knows whose water it is")
	end
	check(gap < 4, ("%s: the bar and the server differ by %.1f"):format(name, gap))
	check(human.Health == 100, name .. ": nobody is hurt: " .. human.Health)
	print(("%s %s: %.0f s, %.0f in the water, in and out %d times, deepest %.1f, breath %.0f of %.0f"):format(name, if back then "back" else "there", secs, wet, changes, most, least, full))
	return changes, least, wet
end
for _, name in { "NeedleLake", "RedCistern" } do for _, back in { false, true } do
	local changes, least, wet = travel(name, M.Under * 0.9, back)
	check(wet > 5, name .. " is swum") check(least > 0, name .. " is done on one breath")
end end
ME:SetAttribute("InCave", "RedCistern")
Water.into(ME, at("RedCistern", 1, 30, -8, 28)) check(Water.pool(), "full") copies.RedCistern[1]:SetAttribute("Water1", -16)
Water.into(ME, at("RedCistern", 1, 30, -8, 28)) check(Water.pool() == nil, "drained: no water, nobody drowns")
