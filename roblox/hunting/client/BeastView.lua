--!strict
--!native
--!optimize 2
-- Purpose: dresses an animal to hunt in its sculpted body and moves it (BeastMotion, a bird by BirdMotion); the block body the server built stays below, out of sight.
-- Dependencies: BeastMotion, BirdMotion, <Animal>Rig, the creature base (BoneRig, MotionMath, CreatureMeshes), ReplicatedStorage.Creatures.Hunt<Animal> (install_hunt_animals.lua). Client only.
-- Public: animate(model, state, dt) -> true when this animal is ours to move; false = the block body moves as before (no body filed, or the base is not in).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Hunting")
local V3, FLAT = Vector3.new, Vector3.new(1, 0, 1)

local CFG = {
	Full = 55, Half = 120, -- studs: every frame, every second frame, beyond that every fourth
	Ground = 45, -- studs: nearer than this each hoof asks for its own ground
	Reach = 2.5, -- studs a hoof goes up or down to find it
	Look = 0.4, Eye = 110, Angry = 4, -- seconds between two looks for who it listens to, and how far it sees; how long it stays angry after a blow
}
local WEARS: { [string]: string } = { MoonmarkedWolf = "Wolf" } -- who wears another's body (its own coat and size)
local EXTRA: { [string]: string } = { MoonmarkedWolf = "Mane" } -- and a piece of its own on it
local M = {}
local parts: any = nil -- the modules, once; false when the creature base is missing
local function load_(): any
	if parts ~= nil then return parts end
	local ok, res = pcall(function()
		for _, name in { "BoneRig", "MotionMath", "CreatureMeshes", "CreatureEyeLights" } do assert(ReplicatedStorage:FindFirstChild(name), name) end
		local moves = {} -- by animal: who moves it
		for _, name in { "BeastMotion", "BirdMotion" } do
			local B = require(Shared:WaitForChild(name) :: any) :: any
			for id in B.Kinds do moves[id] = B end
		end
		return { moves = moves, MESH = require(ReplicatedStorage:FindFirstChild("CreatureMeshes") :: any) :: any, rigs = {} }
	end)
	parts = ok and res or false
	return parts
end
local function rigOf(P: any, id: string): any
	if P.rigs[id] == nil then
		local m = Shared:FindFirstChild(id .. "Rig")
		P.rigs[id] = m and (require(m) :: any).Parts or false
	end
	return P.rigs[id]
end

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
local function exclude() -- people and animals are no ground
	local out: { Instance } = {}
	for _, name in { "Creatures", "HuntView" } do
		local f = workspace:FindFirstChild(name)
		if f then table.insert(out, f) end
	end
	for _, p in Players:GetPlayers() do if p.Character then table.insert(out, p.Character) end end
	rays.FilterDescendantsInstances = out
end

local function dress(model: Model, root: BasePart): any
	local who = model:GetAttribute("CreatureId") :: string
	local id = WEARS[who] or who
	local P = load_()
	local folder = ReplicatedStorage:FindFirstChild("Creatures")
	local template = folder and folder:FindFirstChild("Hunt" .. tostring(id))
	local rig = P and template and P.moves[id] and rigOf(P, id)
	local hum, body = model:FindFirstChildOfClass("Humanoid"), model:FindFirstChild("Body") :: BasePart?
	if not (rig and hum and body) then return false end
	local skills = ReplicatedStorage:FindFirstChild("Skills")
	local config = skills and skills:FindFirstChild("SkillConfig")
	local def = config and (require(config) :: any).Creatures[who]
	local size = root.Size.Z / (template:GetAttribute("Long") :: number) -- this animal against the one that was sculpted
	local skin = template:Clone() :: Model
	skin.Name = "Skin"
	skin:ScaleTo(size)
	for _, piece in skin:GetChildren() do
		if not piece:IsA("BasePart") then continue end
		local shape = piece:GetAttribute("Shape")
		if shape and shape ~= EXTRA[who] then
			piece:Destroy()
			continue
		end
		local rest = piece:GetAttribute("Rest") :: CFrame
		piece:SetAttribute("Rest", rest.Rotation + rest.Position * size)
		piece.Color, piece.Anchored = if shape then body.Color:Lerp(Color3.new(1, 1, 1), 0.1) else body.Color, false -- its coat: the picture is clear where there is only hair
		local weld = Instance.new("Weld")
		weld.Name, weld.Part0, weld.Part1, weld.Parent = "ToRoot", root, piece, piece
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 end
	end
	skin.Parent = model
	local st: any = {
		id = id, size = size, hum = hum, under = hum.HipHeight + root.Size.Y / 2, root = root, skin = skin, P = P,
		B = P.moves[id], motion = P.moves[id].new(rig, id, math.random(1, 9999)), view = P.MESH.new(skin, rig, 0), wait = 0, owed = 0, since = 0, attack = def and def.attack, calm = 99, hp = hum.Health, look = 0, pose = {},
	}
	model.Destroying:Connect(function() P.MESH.drop(st.view) end)
	return st
end

-- whom it listens to: the nearest person; where that is, seen from it
local function watched(st: any, at: CFrame): Vector3?
	local best: Vector3?, far = nil, CFG.Eye
	for _, p in Players:GetPlayers() do
		local head = p.Character and p.Character:FindFirstChild("Head") :: BasePart?
		local d = head and (head.Position - at.Position).Magnitude or far
		if head and d < far then best, far = head.Position, d end
	end
	return best
end

-- the earth its hoof throws back, or its snout throws up: one emitter that never runs by itself
local function throw(st: any, where: Vector3, many: number)
	if not st.earth then
		local at = Instance.new("Attachment")
		at.Name = "Scrape"
		local e = Instance.new("ParticleEmitter")
		e.Name, e.Enabled, e.Texture = "Earth", false, "rbxasset://textures/particles/smoke_main.dds"
		e.Color, e.LightInfluence = ColorSequence.new(Color3.fromRGB(74, 58, 42)), 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0.16) }) -- clods, not smoke
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(0.45, 0.75), NumberRange.new(5, 9), Vector2.new(18, 18)
		e.Acceleration, e.EmissionDirection, e.Parent = V3(0, -22, 0), Enum.NormalId.Back, at
		at.Parent = st.root
		st.earth, st.spot = e, at
	end
	st.spot.Position = where
	st.earth:Emit(many)
end

local function move(model: Model, st: any, dt: number, dist: number)
	local root, size = st.root :: BasePart, st.size
	local dead = model:GetAttribute("Corpse") ~= nil or st.hum.Health <= 0
	local cf = root.CFrame
	local at: CFrame
	if dead then
		if not st.dead then
			st.dead = st.at and 0 or 30 -- seen falling, or found lying
			local way = cf.LookVector * FLAT
			local from = st.at and watched(st, st.at) -- it goes down on the side away from whoever brought it down
			st.fall = from and (if st.at:PointToObjectSpace(from).X > 0 then 1 else -1) or nil
			st.at = st.at or CFrame.lookAlong(cf.Position - V3(0, root.Size.X / 2, 0), way.Magnitude > 0.1 and way or Vector3.zAxis)
		end
		st.dead += dt
		at = st.at
		if st.dead > 6 and st.lies then return st.P.MESH.place(st.view, root, at) end -- it lies still: nothing left to work out
		st.lies = st.dead > 6
	else
		local way = cf.LookVector * FLAT
		at = CFrame.lookAlong(cf.Position - V3(0, st.under, 0), way.Magnitude > 0.1 and way or Vector3.zAxis)
		st.at = at
	end
	local mood = model:GetAttribute("Mood")
	st.since = mood == st.mood and st.since + dt or 0
	st.mood = mood
	if st.hum.Health < st.hp - 0.5 then st.hurt = 0 elseif st.hurt then st.hurt = st.hurt < 1 and st.hurt + dt or nil end
	st.hp = st.hum.Health
	-- its blow: the server says when it winds up; the numbers are those the server strikes with
	local fights = model:GetAttribute("CombatState")
	if st.attack and fights == "windup" and st.fights ~= "windup" then st.blow, st.calm = 0, 0
	elseif st.blow then st.blow = fights ~= "stunned" and fights ~= "downed" and st.blow < st.attack.Windup + st.attack.Recovery + 0.3 and -- the last steps back
			 st.blow + dt or nil end
	st.fights = fights
	st.calm += dt
	local temper = not dead and model:GetAttribute("Temper") or nil
	if temper then st.calm = 0 end
	st.look -= dt
	if st.look <= 0 then
		st.look = CFG.Look
		exclude()
		st.sees = (temper or mood and mood ~= "feed") and watched(st, at) or nil
	elseif mood == "rise" and not st.sees then st.sees = watched(st, at) end
	local v = dead and Vector3.zero or root.AssemblyLinearVelocity * FLAT
	local speed = v.Magnitude
	local here = CFrame.new(at.Position / size) * at.Rotation -- worked out at the size it was sculpted in
	local pose, lift = st.B.update(st.motion, dt, {
		at = here, speed = speed / size, mood = not dead and mood or nil, since = st.since, hurt = st.hurt,
		angry = st.calm < CFG.Angry, warn = temper == "warn", blow = not dead and st.blow or nil, hit = st.attack and st.attack.Windup, over = st.attack and st.attack.Windup + st.attack.Recovery,
		dead = dead and math.max(st.dead, 1e-3) or nil, fall = st.fall,
		way = speed > 0.6 and at:VectorToObjectSpace(v.Unit) or nil,
		look = st.sees and here:PointToObjectSpace(st.sees / size) or nil,
		ground = dist < CFG.Ground and function(w: Vector3): number
			local hit = workspace:Raycast(V3(w.X * size, at.Y + CFG.Reach, w.Z * size), V3(0, -CFG.Reach * 2, 0), rays)
			return (hit and hit.Position.Y or at.Y) / size
		end or nil,
	})
	if dist < CFG.Full and not dead then
		local digs = st.motion.digs or 0
		if st.motion.scraped then
			local hoof = st.motion.feet.FR.home
			if st.motion.stomps then -- both forepaws, and ahead of them
				for _, s in { -1.4, 1.4 } do throw(st, V3(hoof.X * s * size, 0.1 - st.under, (hoof.Z - 0.6) * size), 12) end
			else throw(st, V3(hoof.X * size, 0.1 - st.under, (hoof.Z + 0.35) * size), 7) end
		elseif digs > 0 and (digs > (st.dug or 0) or st.motion.t > (st.digAt or 0)) then
			local snout = st.motion.rig.world.Head * V3(0, -0.1, -0.9)
			throw(st, V3(snout.X * size, 0.1 - st.under, snout.Z * size), if digs > (st.dug or 0) then 4 * digs else 2)
			st.digAt = st.motion.t + 0.12
		end
		st.dug = digs
	end
	for name, turn in pose do st.pose[name] = size == 1 and turn or turn.Rotation + turn.Position * size end
	st.P.MESH.pose(st.view, st.pose)
	st.P.MESH.place(st.view, root, at * (lift.Rotation + lift.Position * size))
end

-- called every frame for each animal near (SkillsClient, through CreatureModels.animate)
function M.animate(model: Model, state: any, dt: number): boolean
	local st = state.beast
	if st == false then return false end
	local root = model.PrimaryPart
	if not root then return false end
	if not st then
		st = dress(model, root)
		state.beast = st
		if not st then return false end
	end
	local dist = (workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude
	st.owed += dt
	st.wait -= 1
	if st.wait > 0 then return true end
	st.wait = dist < CFG.Full and 1 or dist < CFG.Half and 2 or 4
	local step = math.min(st.owed, 0.1)
	st.owed = 0
	st.P.MESH.choose(st.view, dist)
	move(model, st, step, dist)
	return true
end

return M
