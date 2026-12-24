--!strict
-- Purpose: the plain townsfolk who sleep under a creature's feelers: a few dressed bodies, made once and shared; each client copies them for itself.
-- Dependencies: RaceBodies, ArmorVisuals, EquipmentData, HairData (bodies and clothes as every NPC wears them).
-- Public: ready() -> Folder: ReplicatedStorage.CreatureSleepers, filled when it returns (the first call takes a moment).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RACE = "Human"
-- drawn clothes only: nothing of theirs costs a triangle
local PEOPLE = {
	{ body = "Male", skin = 1, brow = 2, clothes = { Underarmor = "WoolTunic", Pants = "PaddedHose" } },
	{ body = "Female", skin = 2, brow = 1, clothes = { Underarmor = "LinenShirt", Pants = "LeatherBreeches" } },
	{ body = "Male", skin = 3, brow = 1, clothes = { Underarmor = "LeatherJack", Pants = "LeatherBreeches" } },
	{ body = "Female", skin = 1, brow = 3, clothes = { Underarmor = "PilgrimWrap", Pants = "PaddedHose" } },
}

local CreatureSleepers = {}
local folder: Folder? = nil

local function dressed(person: any): Model
	local BODIES = require(ReplicatedStorage:WaitForChild("RaceBodies")) :: any
	local ARMOUR = require(ReplicatedStorage:WaitForChild("ArmorVisuals")) :: any
	local EQUIPMENT = require(ReplicatedStorage:WaitForChild("EquipmentData")) :: any
	local HAIR = require(ReplicatedStorage:WaitForChild("HairData")) :: any
	local look = BODIES.cleanLook(RACE, { body = person.body, skin = person.skin, brow = person.brow, hair = HAIR.BALD, marks = false }, true) -- the pad lies where the hair would be
	local rig = Players:CreateHumanoidModelFromDescriptionAsync(BODIES.describe(RACE, look, nil), Enum.HumanoidRigType.R15)
	for _, inst in rig:GetDescendants() do
		if inst:IsA("BaseScript") then inst:Destroy() end
	end
	BODIES.decorate(rig, RACE, look)
	local wears = {}
	for _, slot in EQUIPMENT.Slots do
		local id = person.clothes[slot.id]
		wears[slot.id] = if id and EQUIPMENT.Items[id] then { id = id } else false
	end
	ARMOUR.apply(rig, wears, look, { shadows = false })
	local hum = rig:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType, hum.HealthDisplayType = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.EvaluateStateMachine, hum.BreakJointsOnDeath = false, false
	end
	for _, inst in rig:GetDescendants() do
		if inst:IsA("BasePart") then
			inst.CanCollide, inst.CanTouch, inst.CanQuery, inst.CastShadow = false, false, false, false
			inst.Anchored = inst.Name == "HumanoidRootPart"
		end
	end
	return rig
end

function CreatureSleepers.ready(): Folder
	local made = folder
	if made then
		while not made:GetAttribute("Ready") do made:GetAttributeChangedSignal("Ready"):Wait() end -- another one began it
		return made
	end
	made = Instance.new("Folder")
	folder = made
	made.Name = "CreatureSleepers"
	made.Parent = ReplicatedStorage
	for i, person in PEOPLE do
		local ok, rig = pcall(dressed, person)
		if ok then
			rig.Name = "Sleeper" .. i
			rig.Parent = made
		else
			warn("CreatureSleepers: " .. tostring(rig))
		end
	end
	made:SetAttribute("Ready", true)
	return made
end

return CreatureSleepers
