-- Elysium: Ringbearers — extra animation layers (client)
-- Put this ModuleScript in ReplicatedStorage, named "CharacterLayers".
--
-- CombatClient writes every joint each frame as  movement * combat  (see
-- CombatClient's PreSimulation loop). This module adds two more layers on
-- top, owned by other client scripts (ConditionClient: hit reactions,
-- low-health idle, limps, broken arms):
--   override  pose blended in by weight (0..1): the joint is pulled toward
--             an absolute pose, e.g. a broken arm hanging limp
--   additive  rotation added on top, in the parent's space: flinches, sway
--   drop      studs the whole body sinks (buckling knees)
-- Angles use the WeaponAnims convention (degrees, parent space).
-- Modules are shared by every LocalScript on a client, so writers and
-- CombatClient see the same table.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ANIM = require(ReplicatedStorage:WaitForChild("WeaponAnims"))

local L = {}

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
L.CFG = {
	MaxAngle = 160, -- clamp on summed additive angles
}

local states = setmetatable({}, { __mode = "k" }) -- [character] = state

-- The layer state of a character (created on first use).
--   s.add[key]  = {x, y, z}      summed additive angles, rebuilt every frame by the writer
--   s.over[key] = {x, y, z}      override pose,  s.overW[key] = weight
--   s.drop      = studs
function L.get(char)
	local s = states[char]
	if not s then
		s = { add = {}, over = {}, overW = {}, drop = 0 }
		states[char] = s
	end
	return s
end

function L.peek(char)
	return states[char]
end

function L.clear(char)
	states[char] = nil
end

local function clampA(v)
	local m = L.CFG.MaxAngle
	return { math.clamp(v[1], -m, m), math.clamp(v[2], -m, m), math.clamp(v[3], -m, m) }
end

-- Called by CombatClient for each joint after it has built  movement * combat.
-- key: WeaponAnims joint key (RS, W, N ...); joint: the Motor6D; cf: its Transform.
function L.apply(char, key, joint, cf)
	local s = states[char]
	if not s then return cf end
	-- [ElysiumShips] somebody working at a post of a ship (ShipHands): work = { turn = {[key] = rotation against the parent part}, shift, weight }
	local work = s.work
	if work and not s.puppet and work.turn[key] then
		local a0 = joint:IsA("Motor6D") and joint.C0 or joint.Attachment0 and joint.Attachment0.CFrame or CFrame.identity
		local held = a0.Rotation:Inverse() * work.turn[key] * a0.Rotation
		if key == "R" then held = ANIM.offset(joint, work.shift) * held end
		return cf:Lerp(held, work.weight)
	end
	local w = s.overW[key]
	local o = s.over[key]
	if o and w and w > 0.001 then
		cf = cf:Lerp(ANIM.toJoint(joint, o), math.min(w, 1))
	end
	local a = s.add[key]
	if a and (a[1] ~= 0 or a[2] ~= 0 or a[3] ~= 0) then
		cf = ANIM.toJoint(joint, clampA(a)) * cf
	end
	if key == "R" and s.drop ~= 0 then
		cf = ANIM.offset(joint, Vector3.new(0, -s.drop, 0)) * cf
	end
	return cf
end

return L
