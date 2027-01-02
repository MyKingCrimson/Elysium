--!strict
-- Purpose: who the hired hands are and what they wear: ten people in the game's own bodies, hair and clothes, built once on the server like every other person of the world and laid out for all clients to copy.
-- Dependencies: NpcService.figure (bodies, clothes, hair), SailorData, SailorPose (who hangs on which joint). No uploads: every sheet and mesh named here is in the place already; one that is not is left off.
-- Public: ShipSailors.start() (yields; once), .People -> { [who] = { race, look, outfit, own } }. Result: ReplicatedStorage.ShipSailors[who], a Model whose parts carry Joint, Rest and Trim (ShipFigures reads them).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Ships = ReplicatedStorage:WaitForChild("Ships")
local SailorPose = require(Ships:WaitForChild("SailorPose")) :: any

local CFG = {
	Folder = "ShipSailors",
	After = 12, -- seconds after the start: the towns are built first
	Apart = 0.5, -- seconds between two of them
	Tries = 20, -- times NpcService is asked whether it is ready, five seconds apart
	Outfit = "wayfarer", -- shirt and trousers without belt or boots: the drawn clothes below take their place
}

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

local SHOES = { { model = "NpcShoe", part = "LeftFoot" }, { model = "NpcShoe", part = "RightFoot" } }
local function with(...: any): { any }
	local all = table.clone(SHOES)
	for _, piece in { ... } do
		table.insert(all, piece)
	end
	return all
end

local ShipSailors = {}

-- Each has one thing you know them by across a deck; nobody wears the sign of a town's family or of a person with a name.
ShipSailors.People = {
	SeWright = { race = "Dwarf", look = { face = "Keen", skin = 3, brow = 2, hair = "SlickBack", hairDye = 10, beard = "OnePlait", beardDye = 10 }, -- the carpenter
		own = { drawn = { shirt = "ShipwrightRig", legs = "LeatherBreeches", legsDye = hex("a08c74") }, gear = with({ model = "NpcPaverBelt", part = "LowerTorso" }) } },
	SeCaller = { race = "Human", look = { face = "Weary", skin = 3, brow = 5, hair = "SidePart", hairDye = 10, beard = "Full", beardDye = 10 }, -- the lookout, in an oilskin of the Stormwall
		own = { drawn = { shirt = "StormwallOilskin", legs = "ClothTrousers", legsDye = hex("5a5348") }, gear = with({ model = "NpcAuSweepCap", part = "Head" }) } },
	SeMender = { race = "Human", look = { face = "Gentle", skin = 5, brow = 5, hair = "Balding", hairDye = 12, beard = "Boxed", beardDye = 12 },
		own = { drawn = { shirt = "TownLinenShirt", shirtDye = hex("c9b993"), legs = "DeckSlops" }, gear = with() } },
	BoatAesir = { race = "Aesir", look = { face = "Steady", skin = 1, brow = 2, hair = "LowTied", hairDye = 8, beard = "Full", beardDye = 8 }, -- the one on the halyards
		own = { drawn = { shirt = "DeckhandStripes", legs = "ClothTrousers", legsDye = hex("5a5348") }, gear = with({ model = "NpcFisherCap", part = "Head" }) } },
	BoatWoman = { race = "Human", look = { body = "Female", face = "Bright", skin = 6, brow = 1, hair = "SlickBack", hairDye = 2 },
		own = { drawn = { shirt = "TownWoolShirt", shirtDye = hex("4e6a78"), legs = "ClothTrousers", legsDye = hex("6e6252") }, gear = with({ model = "NpcFisherBelt", part = "LowerTorso", apron = true }) } },
	BoatCaptain = { race = "Human", look = { body = "Female", face = "Stern", skin = 2, brow = 3, hair = "LowTied", hairDye = 3 }, -- the mate beside the wheel
		own = { drawn = { shirt = "CaptainsCoat", legs = "LeatherBreeches", legsDye = hex("6a5848") }, gear = with() } },
	BayMender = { race = "Human", look = { body = "Female", face = "Keen", skin = 4, brow = 3, hair = "LowBun", hairDye = 3 }, -- the one with the lamp
		own = { drawn = { shirt = "TownLinenShirt", shirtDye = hex("9fb0a8"), legs = "DeckSlops" }, gear = with({ model = "NpcSefaScarf", part = "Head" }) } },
	Fisher = { race = "Human", look = { face = "Steady", skin = 5, brow = 1, hair = "Crew", hairDye = 2, beard = "Boxed", beardDye = 2 },
		own = { drawn = { shirt = "JumperShirt", legs = "JumperLegs" }, gear = with({ model = "NpcFisherBelt", part = "LowerTorso", apron = true }) } },
	DeckOrc = { race = "Orc", look = { face = "Proud", skin = 2, brow = 1, hair = "NapeTail", hairDye = 2 },
		own = { drawn = { shirt = "LinenShirt", shirtDye = hex("c8b48c"), legs = "SmockLegs", legsDye = hex("d8ccb4") }, gear = with({ model = "NpcPaverBelt", part = "LowerTorso" }) } },
	DeckTiefling = { race = "Tiefling", look = { body = "Female", face = "Sly", skin = 3, brow = 2, hair = "Pixie", hairDye = 5 },
		own = { drawn = { shirt = "NoNameWaistcoat", legs = "DeckSlops", legsDye = hex("a89a84") }, gear = with() } },
} :: { [string]: any }

-- Which piece of SailorPose a limb of the game's body is.
local LIMBS: { [string]: string } = { LowerTorso = "LowerTorso", UpperTorso = "UpperTorso", Head = "Head" }
for side, k in { Left = "L", Right = "R" } do
	for _, limb in { "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot" } do
		LIMBS[side .. limb] = limb .. k
	end
end

-- From a part that is fastened to the body, the limb that carries it.
local function carriers(rig: Model): { [BasePart]: string }
	local next: { [BasePart]: { BasePart } } = {}
	local function join(a: Instance?, b: Instance?)
		if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
			next[a], next[b] = next[a] or {}, next[b] or {}
			table.insert(next[a], b)
			table.insert(next[b], a)
		end
	end
	local carried: { [BasePart]: string } = {}
	local open: { BasePart } = {}
	for _, d in rig:GetDescendants() do
		if d:IsA("WeldConstraint") or d:IsA("JointInstance") then
			join((d :: any).Part0, (d :: any).Part1)
		elseif d:IsA("RigidConstraint") or d:IsA("AnimationConstraint") then
			local a, b = (d :: any).Attachment0, (d :: any).Attachment1
			join(a and a.Parent, b and b.Parent)
		elseif d:IsA("BasePart") and d.Parent == rig and LIMBS[d.Name] then
			carried[d] = LIMBS[d.Name]
			table.insert(open, d)
		end
	end
	while #open > 0 do
		local part = table.remove(open, 1) :: BasePart
		for _, other in next[part] or {} do
			if not carried[other] and other.Name ~= "HumanoidRootPart" then
				carried[other] = carried[part]
				table.insert(open, other)
			end
		end
	end
	return carried
end

local function under(part: Instance, rig: Model, name: string): boolean
	local at = part.Parent
	while at and at ~= rig do
		if at.Name == name then
			return true
		end
		at = at.Parent
	end
	return false
end

-- A living figure turned into pieces that lie still until a client moves them: no joints, no scripts, nothing for physics, sway or cloth to find.
function ShipSailors.lay(rig: Model, who: string): Model
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	local sole = math.huge
	local carried = carriers(rig)
	for part, piece in carried do
		if string.find(piece, "Foot", 1, true) and part.Parent == rig then
			sole = math.min(sole, root.CFrame:PointToObjectSpace(part.Position).Y - part.Size.Y / 2)
		end
	end
	local feet = root.CFrame * CFrame.new(0, sole, 0)
	local lie: { { any } } = {}
	for part, piece in carried do
		table.insert(lie, { part, piece, feet:ToObjectSpace(part.CFrame) })
	end
	for _, d in rig:GetDescendants() do
		for _, tag in CollectionService:GetTags(d) do
			CollectionService:RemoveTag(d, tag)
		end
		if d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") or d:IsA("LuaSourceContainer") or d:IsA("Attachment") or d:IsA("Animator") or d:IsA("Sound") or d:IsA("ParticleEmitter") then
			d:Destroy()
		elseif d:IsA("BasePart") and not carried[d] then
			d:Destroy()
		end
	end
	for _, l in lie do
		local part, piece, rest = l[1] :: BasePart, l[2] :: string, l[3] :: CFrame
		local joint, at = SailorPose.hang(who, piece)
		local limb = part.Parent == rig and LIMBS[part.Name] ~= nil
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = true, false, false, false, true
		part.CastShadow = limb and part.Name ~= "LeftHand" and part.Name ~= "RightHand"
		part.CFrame = rest
		part:SetAttribute("Joint", joint)
		part:SetAttribute("Rest", CFrame.new(-at) * rest)
		part:SetAttribute("Trim", not limb and piece ~= "Head") -- belts, shoes, aprons: seen from near only
	end
	local hum = rig:FindFirstChildOfClass("Humanoid")
	if hum then -- it stays for the drawn clothes, and does nothing else
		hum.RequiresNeck, hum.BreakJointsOnDeath, hum.EvaluateStateMachine = false, false, false
		hum.DisplayDistanceType, hum.HealthDisplayType = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.PlatformStand = true
	end
	rig.PrimaryPart = nil
	rig:SetAttribute("Parts", #lie) -- a client waits until all of them have arrived,
	rig:SetAttribute("All", #rig:GetDescendants()) -- and a while for everything they wear
	rig.Name = who
	return rig
end

local started = false
function ShipSailors.start()
	if started then
		return
	end
	started = true
	local npc = ServerScriptService:FindFirstChild("NpcService")
	if not npc then
		warn("ShipSailors: no NpcService in this place, the hired hands stay plain")
		return
	end
	local NpcService = require(npc) :: any
	local folder = Instance.new("Folder")
	folder.Name = CFG.Folder
	folder.Parent = ReplicatedStorage
	task.wait(CFG.After)
	local tries = 0
	while not (NpcService.figure and NpcService.ready()) do
		tries += 1
		if not NpcService.figure or tries > CFG.Tries then
			warn("ShipSailors: NpcService cannot build figures here, the hired hands stay plain")
			return
		end
		task.wait(5)
	end
	for who, p in ShipSailors.People do
		local ok, rig = pcall(NpcService.figure, "ship_" .. who, p.race, p.look, CFG.Outfit, p.own)
		if ok and rig then
			ShipSailors.lay(rig, who).Parent = folder
		else
			warn("ShipSailors: " .. who .. " stays plain: " .. tostring(rig))
		end
		task.wait(CFG.Apart)
	end
end

return ShipSailors
