--!strict
-- Purpose: the kobolds' home in the Old Workings of the Coal Cave: fills it when somebody is in the mine, puts it away when nobody is, and remembers who is left and what they know.
-- Dependencies: KoboldDen (numbers), KoboldSmall (their bodies), KoboldMind (what each does), CreatureService's World, MinePlace (where the mine stands; the players' InCave and NearMine), ItemModels (the heap of what they carried off), ServerStorage.KoboldCorner (the shapes of tools/kobolds/nest.py; without them they live there just the same).
-- Public: start(world, hunter), by CreatureMinds; state(), learn(), reset(), empty(); ServerStorage.KoboldHome:Invoke(action, player?) -> { ok, msg } for the F2 menu.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local DEN = require(script.Parent:WaitForChild("KoboldDen")) :: any
local MIND = require(script.Parent:WaitForChild("KoboldMind")) :: any
local SMALL = require(script.Parent:WaitForChild("KoboldSmall")) :: any
local CFG = DEN.CFG

-- What lies in the heap: models the game has (ItemModels.build), studs from its middle (x along the way, y up, z towards the rock), degrees, how large, its metal.
local HEAP: { { item: any, at: { number }, turn: { number }, size: number? } } = {
	{ item = { model = "Coal" }, at = { -0.9, 0.5, 0.5 }, turn = { 0, 40, 0 }, size = 2.1 },
	{ item = { model = "Coal" }, at = { 0.9, 0.55, 0.6 }, turn = { 20, 130, 0 }, size = 2.3 },
	{ item = { model = "Coal" }, at = { 0, 1.15, 1 }, turn = { 0, 210, 30 }, size = 2 },
	{ item = { model = "Coal" }, at = { -2, 0.3, -0.3 }, turn = { 0, 300, 10 }, size = 1.3 },
	{ item = { model = "Coal" }, at = { 2, 0.3, -0.2 }, turn = { 0, 80, 0 }, size = 1.4 },
	{ item = { model = "Pickaxe", iconColor = Color3.fromRGB(112, 106, 102) }, at = { -1.7, 1.75, 0.3 }, turn = { 20, 8, 16 }, size = 1.1 },
	{ item = { model = "Pickaxe", iconColor = Color3.fromRGB(140, 92, 62) }, at = { 0.3, 1.6, -0.7 }, turn = { -74, 24, 10 } },
	{ item = { model = "RoundShield", iconColor = Color3.fromRGB(118, 104, 90) }, at = { 1.4, 1.5, 1.1 }, turn = { 14, 0, 0 }, size = 0.9 },
	{ item = { model = "Hammer", iconColor = Color3.fromRGB(112, 106, 102) }, at = { -0.4, 1.5, 0.3 }, turn = { -80, -50, 10 } },
	{ item = { model = "Satchel" }, at = { -1, 0.55, -0.9 }, turn = { -12, 20, 6 }, size = 1.1 },
	{ item = { model = "Flask" }, at = { 0.5, 0.35, -1.1 }, turn = { 0, 30, 78 }, size = 1.1 },
	{ item = { model = "Coins" }, at = { 1.2, 0.2, -1.2 }, turn = { 0, 0, 0 }, size = 1.1 },
}

-- Where the middle of each shape of their corner is, studs from the mine's mouth (printed by tools/kobolds/nest.py).
local CORNER: { [string]: { number } } = {
	KoboldSacks = { 8.294, -249.521, -50.670 },
	KoboldCloth = { 8.290, -249.676, -50.163 },
	KoboldStraw = { 8.483, -249.659, -50.186 },
	KoboldCrate = { 3.735, -249.555, -48.238 },
	KoboldSack = { 8.600, -249.719, -42.424 },
	KoboldCage = { 3.640, -248.786, -48.422 },
	KoboldScratches = { 3.994, -246.639, -49.862 },
}

local KoboldHome = {}
local World: any = nil
local den: any = nil
local kinds: { string } = table.clone(CFG.People) -- who lives there while they are put away
local know = 0
local corner: Folder? = nil
local leftAt, emptyAt = 0, 0 -- when nobody was there any more; when the last of them fell
local filled, heap = false, nil :: Model?
local WARM = Color3.fromRGB(255, 176, 92) -- their lantern, the light of KoboldData.Glow.Lamp

local function kindsNow(): { string }
	if not filled then return kinds end
	local list = {}
	for _, b in den.people do table.insert(list, b.own.kind) end
	return list
end

-- Nobody gets stuck on one of them: whoever comes through goes past them as through grass. Their blows and yours still meet.
local function pass(b: any, char: Model)
	for _, part in char:GetChildren() do
		if not (part:IsA("BasePart") and part.CanCollide) then continue end
		local free = Instance.new("NoCollisionConstraint")
		free.Part0, free.Part1 = b.root, part
		free.Parent = b.root -- and goes when the kobold goes
		part.Destroying:Once(function() free:Destroy() end)
	end
end

local function passAll(char: Model)
	for _, b in den.people do
		if not b.own.passes[char] then
			b.own.passes[char] = true
			pass(b, char)
		end
	end
end

local function settle(kind: string, s: number, side: number, facing: Vector3?): any
	local at = den.origin:PointToWorldSpace(den.way:at(s, side))
	local size, n = CFG.Size, 0
	for _, other in den.people do n += if other.own.kind == "KoboldYoung" then 1 else 0 end
	if kind == "KoboldYoung" and n % 2 == 1 and size ~= "" then size = "Tiny" end -- no two beside each other alike
	local b = World.bear(kind .. size, CFrame.lookAt(at, at + (facing or den.origin:VectorToWorldSpace(den.way:turn(s)))))
	if not b then return nil end
	MIND.settle(b, den, kind, s)
	table.insert(den.people, b)
	b.own.passes = setmetatable({}, { __mode = "k" })
	for char in den.seen do passAll(char) end
	return b
end

-- A young one: it drops off the tail of the one who has understood, and rolls to its feet before the heap.
local function born(pupil: any)
	local from = World.origin(pupil) * CFrame.new(0, 1.2, 2)
	local b = settle("KoboldYoung", CFG.Nest.s, 0.6)
	if not b then return end
	local to = World.origin(b)
	MIND.company(den)
	local hop = CFG.Lesson.Hop
	World.show(b, "roam")
	World.fly(b, hop, function(t: number): CFrame
		local u = math.clamp(t / hop, 0, 1)
		return CFrame.new(from.Position:Lerp(to.Position, u) + Vector3.new(0, 2.2 * u * (1 - u), 0)) * to.Rotation
	end, function() World.carry(b, false) end)
end

local function buildHeap()
	local found = ReplicatedStorage:FindFirstChild("ItemModels")
	if not found then return end
	local items = require(found) :: any
	local model = Instance.new("Model")
	model.Name = "KoboldHeap"
	local nest = CFG.Nest
	local middle = den.way:at(nest.s, nest.side)
	local foot = World.ground(den.origin:PointToWorldSpace(middle), 3) or den.origin:PointToWorldSpace(middle)
	local towards = den.origin:VectorToWorldSpace(den.way:at(nest.s, nest.side - 1) - middle)
	local base = CFrame.lookAt(foot, foot - towards) -- its back to the rock: +z goes into it
	for _, one in HEAP do
		local piece = items.build(one.item)
		if not piece then continue end
		if one.size then piece:ScaleTo(one.size) end
		piece:PivotTo(base * CFrame.new(one.at[1], one.at[2], one.at[3]) * CFrame.Angles(math.rad(one.turn[1]), math.rad(one.turn[2]), math.rad(one.turn[3])))
		for _, part in piece:GetDescendants() do
			if part:IsA("BasePart") then part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false end
		end
		piece.Parent = model
	end
	model.Parent = workspace
	heap = model
end

local function still(part: BasePart)
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
end

-- The nest, the table, the scratches, the lantern, and the two things they have in their hands (KoboldPoses moves those on each client; Rest is where they lie).
local function buildCorner()
	local folder = Instance.new("Folder")
	folder.Name = "KoboldCorner"
	local shapes = ServerStorage:FindFirstChild("KoboldCorner")
	for name, at in CORNER do
		local shape = shapes and shapes:FindFirstChild(name, true)
		if not (shape and shape:IsA("BasePart")) then continue end
		local part = shape:Clone()
		still(part)
		part.CFrame = den.origin * CFrame.new(at[1], at[2], at[3]) * (shape:GetAttribute("Turn") or CFrame.identity)
		part.Parent = folder
	end
	local function spot(one: any): CFrame
		local at = den.origin:PointToWorldSpace(den.way:at(one.s, one.side))
		at = (World.ground(at, 3) or at) + Vector3.new(0, one.up or 0, 0)
		return CFrame.lookAt(at, at + den.origin:VectorToWorldSpace(den.way:turn(one.s)))
	end
	local sack = folder:FindFirstChild("KoboldSack") :: BasePart?
	if sack then -- its frame lies from the one who pulls to the other; Sits: how the mesh lies in that frame
		local one, two = CFG.Bands.Carriers.Scenes[1][1].at, CFG.Bands.Carriers.Scenes[1][2].at
		local along = (den.way:at(two[1], two[2]) - den.way:at(one[1], one[2])) * Vector3.new(1, 0, 1)
		local rest = CFrame.lookAt(sack.Position, sack.Position + den.origin:VectorToWorldSpace(along))
		sack:SetAttribute("Sits", rest:ToObjectSpace(sack.CFrame))
		sack:SetAttribute("Rest", rest)
		sack:SetAttribute("Whole", sack.Size) -- they stretch it (KoboldPoses)
	end
	-- what they take into their hands: Rest is where it lies, Held where they hold it up, or the other end of its way
	local items = ReplicatedStorage:FindFirstChild("ItemModels")
	local function thing(name: string, item: any, size: number, lies: CFrame, high: CFrame?)
		local model = items and (require(items) :: any).build(item)
		if not model then return end
		model.Name = name
		model:ScaleTo(size)
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then still(part) end
		end
		model:PivotTo(lies)
		model:SetAttribute("Rest", lies)
		model:SetAttribute("Held", high)
		model.Parent = folder
	end
	local at = CFG.Corner
	thing("KoboldFind", { model = "CutGem", iconColor = Color3.fromRGB(240, 170, 60) }, 1, spot(at.Find), spot(at.Held))
	local one, two = spot(at.Lump), spot(at.Ends)
	thing("KoboldLump", { model = "Coal" }, 1.15, CFrame.lookAt(one.Position, two.Position), CFrame.lookAt(two.Position, two.Position * 2 - one.Position))
	thing("KoboldStone", { model = "CutGem", iconColor = Color3.fromRGB(120, 150, 170) }, 0.8, spot(at.Stone), spot(at.Eye))
	for i, lump in at.Seam do thing("KoboldSeam" .. i, { model = "Coal" }, lump.size, spot(lump) * CFrame.Angles(0, math.rad(lump.turn), 0)) end
	local flame = Instance.new("Part")
	flame.Name, flame.Shape, flame.Size, flame.Material, flame.Color = "KoboldLantern", Enum.PartType.Ball, Vector3.one * 0.3, Enum.Material.Neon, WARM
	still(flame)
	flame.CFrame = spot(CFG.Corner.Lantern) * CFrame.new(0, 0.28, 0)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = WARM, 15, 1.5, false
	light.Parent = flame
	flame.Parent = folder
	folder.Parent = workspace
	corner = folder
end

local function fill()
	if filled then return end
	local now = os.clock()
	local empty = if #kinds == 0 then (now - emptyAt) / 60 else 0
	kinds, know = DEN.grow(kinds, know, (now - leftAt) / 60, empty)
	filled = true
	den.know, den.lookedAt, den.anger, den.lesson = know, now, nil, nil
	table.clear(den.seen)
	table.clear(den.strikers)
	table.clear(den.does)
	local bands, n = DEN.bands(kinds), {}
	for i, kind in kinds do
		local band = bands[i]
		n[band] = (n[band] or 0) + 1
		local spots = CFG.Bands[band].Scenes[1]
		local spot = spots[math.min(n[band], #spots)]
		settle(kind, spot.at[1], spot.at[2])
	end
	MIND.company(den)
	buildHeap()
	buildCorner()
end

local function putAway()
	if not filled then return end
	kinds, know, leftAt = kindsNow(), den.know, os.clock()
	filled = false
	local all = den.people
	den.people = {}
	for _, b in all do b.model:Destroy() end
	if heap then heap:Destroy() end
	if corner then corner:Destroy() end
	heap, corner = nil, nil
end

-- One of them lies there no longer, or was taken away.
local function left(b: any)
	local i = table.find(den.people, b)
	if not i then return end
	table.remove(den.people, i)
	MIND.company(den)
	if #den.people == 0 then emptyAt = os.clock() end
end

---------------------------------------------------------------------------
-- Who is in the mine: MinePlace tells each player's InCave and NearMine
---------------------------------------------------------------------------
local leaving = 0

local function here(): boolean
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("InCave") == CFG.Mine or player:GetAttribute("NearMine") == CFG.Mine and player:GetAttribute("InCave") ~= nil then return true end
	end
	return false
end

local function count()
	leaving += 1
	if here() then
		fill()
		return
	end
	local mine = leaving
	task.delay(CFG.Linger, function()
		if mine == leaving and not here() then putAway() end
	end)
end

local function follow(player: Player)
	player:GetAttributeChangedSignal("InCave"):Connect(count)
	player:GetAttributeChangedSignal("NearMine"):Connect(count)
	count()
end

---------------------------------------------------------------------------
-- For tests and the F2 menu
---------------------------------------------------------------------------
function KoboldHome.state(): { filled: boolean, people: { string }, know: number, angry: boolean, lesson: boolean }
	return { filled = filled, people = kindsNow(), know = if filled then den.know else know, angry = den.anger ~= nil, lesson = den.lesson ~= nil }
end

-- They know enough for one more at once.
function KoboldHome.learn()
	if filled then den.know = CFG.Know.Need else know = CFG.Know.Need end
end

-- As on the first day.
function KoboldHome.reset()
	putAway()
	kinds, know, leftAt = table.clone(CFG.People), 0, os.clock()
	if here() then fill() end
end

-- None are left, and the piece that was left behind gets up the next time somebody comes.
function KoboldHome.empty()
	putAway()
	kinds, know, emptyAt = {}, 0, os.clock() - CFG.Know.Empty * 60
end

local function admin(action: string, player: Player?): { ok: boolean, msg: string }
	if action == "go" then
		local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not (root and root:IsA("BasePart")) then return { ok = false, msg = "You have no character." } end
		local at = den.origin:PointToWorldSpace(den.way:at(8, 0)) + Vector3.new(0, 4, 0)
		root.CFrame = CFrame.lookAt(at, at + den.origin:VectorToWorldSpace(den.way:turn(8)))
		return { ok = true, msg = "The Old Workings of the Coal Cave. They are further in." }
	elseif action == "learn" then
		KoboldHome.learn()
		return { ok = true, msg = "They know enough for one more. Stand back from their heap and watch." }
	elseif action == "reset" then
		KoboldHome.reset()
		return { ok = true, msg = "Two pairs and a group of four live there, as on the first day." }
	elseif action == "empty" then
		KoboldHome.empty()
		return { ok = true, msg = "None are left. Leave the mine and come back: one young one will have got up." }
	end
	return { ok = false, msg = "Unknown request." }
end

function KoboldHome.start(world: any, hunter: any)
	World = world
	MIND.start(world, hunter)
	SMALL.bodies()
	task.spawn(function()
		while not ReplicatedStorage:GetAttribute("CraftReady") do ReplicatedStorage:GetAttributeChangedSignal("CraftReady"):Wait() end
		local found = script.Parent:FindFirstChild("MinePlace")
		local rec = found and (require(found) :: any).records[CFG.Mine]
		if not rec then return end -- this place has no Coal Cave
		den = { origin = rec.origin, way = DEN.way(CFG.Way), people = {}, seen = {}, strikers = {}, bands = {}, does = {}, know = 0, lookedAt = 0, born = born, left = left, pass = passAll }
		leftAt = os.clock()
		local hook = Instance.new("BindableFunction")
		hook.Name = "KoboldHome"
		hook.OnInvoke = admin
		hook.Parent = ServerStorage
		Players.PlayerAdded:Connect(follow)
		Players.PlayerRemoving:Connect(function() task.defer(count) end)
		for _, player in Players:GetPlayers() do follow(player) end
	end)
end

return KoboldHome
