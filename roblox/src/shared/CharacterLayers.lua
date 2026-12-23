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
--   cast      the arm a caster holds a sigil on (SpellFX): s.cast[key] = {x, y, z}, s.castW = weight,
--             s.castK[key] = share of that weight for one joint (default 1)
--   moves     whole-body movements other effects add, each under its own owner: L.move(char, owner, add, drop); nil add ends it.
--             Kept apart from add and drop, which ConditionClient rebuilds every frame
--   puppet    [ElysiumKeeper] the whole body held by something else (KeeperClient): s.puppet = { angles = {[key] = {x, y, z}},
--             drop, legs = 0..1 (how much of the legs it holds; the rest walks) }. Wins over every other layer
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

-- A movement laid on top of everything else, by one owner (any table or string). add = { [key] = {x, y, z} } or nil to end it.
function L.move(char, owner, add, drop)
	local s = L.get(char)
	s.moves = s.moves or {}
	s.moves[owner] = add and { add = add, drop = drop or 0 } or nil
	if next(s.moves) == nil then s.moves = nil end
end

-- True while a spell holds the character's arm up: two-handed weapons then let the left hand go.
function L.casting(char)
	local s = states[char]
	return s ~= nil and (s.castW or 0) > 0.1
end

local function clampA(v)
	local m = L.CFG.MaxAngle
	return { math.clamp(v[1], -m, m), math.clamp(v[2], -m, m), math.clamp(v[3], -m, m) }
end

-- [ElysiumKeeper] A joint of a body that is held (see puppet above).
local LEGS = { RH = true, LH = true, RK = true, LK = true, RA = true, LA = true }
function L.hold(puppet, key, joint, cf)
	local held = ANIM.toJoint(joint, puppet.angles[key] or { 0, 0, 0 })
	if LEGS[key] then return cf:Lerp(held, puppet.legs) end
	if key == "R" then return ANIM.offset(joint, Vector3.new(0, -puppet.drop, 0)) * held end
	return held
end

-- Called by CombatClient for each joint after it has built  movement * combat.
-- key: WeaponAnims joint key (RS, W, N ...); joint: the Motor6D; cf: its Transform.
function L.apply(char, key, joint, cf)
	local s = states[char]
	if not s then return cf end
	local puppet = s.puppet
	if puppet then -- [ElysiumKeeper]
		puppet.seen = os.clock()
		return L.hold(puppet, key, joint, cf)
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
	-- [ElysiumMendSigil] the arm that casts, held out through its sigil
	local held = s.cast and s.cast[key]
	if held and s.castW and s.castW > 0.001 then
		cf = cf:Lerp(ANIM.toJoint(joint, held), math.min(s.castW, 1) * (s.castK and s.castK[key] or 1))
	end
	local drop = s.drop
	if s.moves then
		for _, move in pairs(s.moves) do
			local more = move.add[key]
			if more and (more[1] ~= 0 or more[2] ~= 0 or more[3] ~= 0) then
				cf = ANIM.toJoint(joint, clampA(more)) * cf
			end
			drop += move.drop
		end
	end
	if key == "R" and drop ~= 0 then
		cf = ANIM.offset(joint, Vector3.new(0, -drop, 0)) * cf
	end
	return cf
end

return L
