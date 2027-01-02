--!strict
-- GrassReactions: makes the grass answer to fights (client). Swings sweep it, heavy bladed swings crop it, dashes part it.
-- Dependencies: GrassSystem (sweep, cut), WeaponData (weapon class), ReplicatedStorage.CombatRemote (the server's Swing and Dash events).
-- Public API: GrassReactions.start(), GrassReactions.stop(), GrassReactions.config

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Grass = require(ReplicatedStorage:WaitForChild("GrassSystem")) :: any
local WeaponData = require(ReplicatedStorage:WaitForChild("WeaponData")) :: any

local touchModule = ReplicatedStorage:FindFirstChild("WorldTouch")
local WorldTouch = (touchModule and require(touchModule :: any)) :: any -- there whenever the meadow is

local CFG = {
	Remote = "CombatRemote",
	Range = 110, -- studs from the camera beyond which fights do not touch the grass
	FeetBelow = 3, -- studs from the root part down to the ground
	Swing = {
		Light = { Length = 7, Width = 6, Strength = 0.6, Time = 0.45 },
		Heavy = { Length = 10, Width = 8, Strength = 0.95, Time = 0.7 },
	},
	-- reach of the sweep by weapon class (1 where a class is not listed)
	Reach = { dagger = 0.7, fists = 0.6, greatsword = 1.3, greataxe = 1.3, spear = 1.4, staff = 1.3 },
	-- classes whose heavy swing crops the grass
	Cuts = { sword = true, greatsword = true, axe = true, greataxe = true, dual = true },
	Cut = { Ahead = 4.5, Radius = 3.2 },
	-- in the meadow (Grass.meadow()) an ordinary swing only bends the grass and nicks a few blades: the owner wants it
	-- subtle. Power moves send their own WorldTouch.
	Meadow = {
		Light = { Length = 7, Width = 6, Strength = 0.35 },
		Heavy = { Length = 10, Width = 8, Strength = 0.6 },
		Blunt = 0.35, -- bend only, for weapons without an edge
		Dash = 0.55,
	},
	Dash = { Length = 12, Width = 4, Strength = 0.8, Time = 0.5 },
	MaxPending = 16, -- swings waiting for their wind-up at one time
}

local Reactions = { config = CFG }

local connection: RBXScriptConnection? = nil
local pending = 0
local generation = 0

local function rootOf(character: any): BasePart?
	if typeof(character) ~= "Instance" then return nil end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return nil end
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - root.Position).Magnitude > CFG.Range then return nil end
	return root
end

local function weaponClass(weaponId: any): string
	local weapon = type(weaponId) == "string" and (WeaponData[weaponId] or (WeaponData.Weapons and WeaponData.Weapons[weaponId])) or nil
	return type(weapon) == "table" and type(weapon.Class) == "string" and weapon.Class or ""
end

local function swing(character: any, weaponId: any, kind: any)
	local root = rootOf(character)
	if not root then return end
	local heavy = kind == "Heavy"
	local look = heavy and CFG.Swing.Heavy or CFG.Swing.Light
	local class = weaponClass(weaponId)
	local reach = CFG.Reach[class] or 1
	local feet = root.Position - Vector3.new(0, CFG.FeetBelow, 0)
	local forward = root.CFrame.LookVector
	if Grass.meadow and Grass.meadow() then
		local soft = heavy and CFG.Meadow.Heavy or CFG.Meadow.Light
		if CFG.Cuts[class] or class == "dagger" then
			WorldTouch.send("Cut", feet, { Size = soft.Width / 2, Strength = soft.Strength, Direction = forward, Length = soft.Length * reach })
		else
			Grass.sweep(feet, forward, soft.Length * reach, soft.Width, if heavy then soft.Strength else CFG.Meadow.Blunt, 0.5)
		end
		return
	end
	Grass.sweep(feet, forward, look.Length * reach, look.Width, look.Strength, look.Time)
	if heavy and CFG.Cuts[class] then
		Grass.cut(feet + Vector3.new(forward.X, 0, forward.Z) * CFG.Cut.Ahead * reach, CFG.Cut.Radius * reach)
	end
end

local function onCombat(what: any, character: any, a: any, b: any, _c: any, d: any)
	if what == "Swing" then
		-- a = weapon id, b = "Light" | "Heavy", d = wind-up in seconds: the grass moves when the blade does
		if pending >= CFG.MaxPending then return end
		pending += 1
		local mine = generation
		task.delay(math.clamp(tonumber(d) or 0, 0, 2), function()
			pending -= 1
			if mine == generation then swing(character, a, b) end
		end)
	elseif what == "Dash" then
		-- b = direction of the dash
		local root = rootOf(character)
		if not root or typeof(b) ~= "Vector3" then return end
		local look = CFG.Dash
		Grass.sweep(root.Position - Vector3.new(0, CFG.FeetBelow, 0), b, look.Length, look.Width, if Grass.meadow and Grass.meadow() then CFG.Meadow.Dash else look.Strength, look.Time)
	end
end

function Reactions.start()
	if connection then return end
	generation += 1
	local mine = generation
	task.spawn(function()
		local remote = ReplicatedStorage:WaitForChild(CFG.Remote, 30)
		if mine ~= generation or connection or not remote or not remote:IsA("RemoteEvent") then return end
		connection = remote.OnClientEvent:Connect(onCombat)
	end)
end

function Reactions.stop()
	generation += 1 -- swings still waiting for their wind-up are dropped
	if connection then
		connection:Disconnect()
		connection = nil
	end
end

return Reactions
