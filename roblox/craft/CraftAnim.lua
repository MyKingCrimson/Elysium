-- Elysium: Ringbearers — mining and smithing animation, tools in hand (client)
-- Put this ModuleScript in ReplicatedStorage.Craft, named "CraftAnim".
--
-- Procedural, like the combat animation: no uploaded animations. It writes a
-- "craft" layer into CharacterLayers (s.craft = pose, s.craftW = weight) that
-- CombatClient blends over movement * combat every frame. Every character in
-- view is animated from replicated attributes the server sets:
--   CraftAction  MineStatic | MineActive | Forge | Smelt | nil
--   CraftPhase   heat | hammer | quench | smelt
--   CraftTool    item id of the tool in hand (pickaxe), or Hammer / Tongs
--   CraftSwing   counter: +1 = one swing (wind-up -> contact -> recovery)
--   CraftAim     world point the swing aims at
-- Your own active strikes and forge taps play at once on your screen
-- (A.strike / A.tap), and the server's echo is skipped for you.
--
-- Every action has wind-up, contact and recovery; each segment eases from
-- wherever the joints are, so actions blend with no snaps, and each swing
-- picks one of three variants with a little random spread.
-- Angles: degrees in the parent's space, as in WeaponAnims.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LAYERS = require(ReplicatedStorage:WaitForChild("CharacterLayers"))
local Craft = ReplicatedStorage:WaitForChild("Craft")
local D = require(Craft:WaitForChild("CraftData"))
local PICKS = require(Craft:WaitForChild("PickaxeModels"))
local C = D.C

local A = {}
local player = Players.LocalPlayer

---------------------------------------------------------------------------
-- Poses
---------------------------------------------------------------------------
local STANCE = { RH = { 12, 0, 0 }, LH = { -8, 0, 0 }, RK = { -14, 0, 0 }, LK = { -10, 0, 0 } }
local function with(base, extra)
	local o = {}
	for k, v in pairs(base) do o[k] = v end
	for k, v in pairs(extra or {}) do o[k] = v end
	return o
end

A.Poses = {
	-- pick held across the body, head up by the right shoulder
	MineReady = with(STANCE, { RS = { 35, 15, -50 }, RE = { 90, 0, 0 }, RW = { -45, 0, 0 }, LS = { 45, 0, -20 }, LE = { 60, 0, 0 }, W = { -4, -8, 0 } }),
	HammerReady = with(STANCE, { RS = { 45, 0, 15 }, RE = { 85, 0, 0 }, RW = { -10, 0, 0 }, LS = { 50, 0, -10 }, LE = { 45, 0, 0 }, W = { -10, 6, 0 } }),
	SmeltReady = with(STANCE, { RS = { 30, 0, 6 }, RE = { 40, 0, 0 }, LS = { 30, 0, -6 }, LE = { 40, 0, 0 }, W = { -8, 0, 0 } }),
}

-- swing variants: { wind, contact, recover } (recover blends back toward ready)
A.Swings = {
	-- the right hand works in front of the chest, so that the left one reaches the haft in every part of the swing
	Mine = {
		-- 1 overhead two-hand chop
		{ wind = { RS = { 70, 60, 0 }, RE = { 55, 0, 0 }, RW = { 10, 0, 0 }, LS = { 165, 0, -8 }, LE = { 40, 0, 0 }, W = { 14, 0, 0 }, RK = { -8, 0, 0 }, LK = { -8, 0, 0 } },
			contact = { RS = { 22, 0, -65 }, RE = { 53, 0, 0 }, RW = { -40, 0, 0 }, LS = { 60, 0, -2 }, LE = { 12, 0, 0 }, W = { -24, 0, 0 }, RH = { 20, 0, 0 }, LH = { 6, 0, 0 }, RK = { -28, 0, 0 }, LK = { -20, 0, 0 } },
			recover = { RS = { 35, 15, -65 }, RE = { 120, 0, 0 }, RW = { -70, 0, 0 }, LS = { 70, 0, -8 }, LE = { 30, 0, 0 }, W = { -14, 0, 0 } } },
		-- 2 diagonal from over the right shoulder
		{ wind = { RS = { 80, 45, -20 }, RE = { 40, 0, 0 }, RW = { 30, 0, 0 }, LS = { 140, 0, 20 }, LE = { 55, 0, 0 }, W = { 10, -28, 0 }, RK = { -10, 0, 0 } },
			contact = { RS = { 18, 0, -65 }, RE = { 40, 0, 0 }, RW = { -35, 0, 0 }, LS = { 55, 0, -30 }, LE = { 15, 0, 0 }, W = { -20, 22, 0 }, RH = { 18, 0, 0 }, RK = { -25, 0, 0 }, LK = { -18, 0, 0 } },
			recover = { RS = { 30, 15, -55 }, RE = { 105, 0, 0 }, RW = { -65, 0, 0 }, LS = { 65, 0, -24 }, LE = { 35, 0, 0 }, W = { -10, 12, 0 } } },
		-- 3 low side swing, knees bent
		{ wind = { RS = { 65, 30, -60 }, RE = { 40, 0, 0 }, RW = { -40, 0, 0 }, LS = { 95, 0, 30 }, LE = { 50, 0, 0 }, W = { 4, -38, 0 }, RK = { -30, 0, 0 }, LK = { -30, 0, 0 }, RH = { 22, 0, 0 }, LH = { 14, 0, 0 } },
			contact = { RS = { 32, 0, -65 }, RE = { 81, 0, 0 }, RW = { -70, 0, 0 }, LS = { 68, 0, -40 }, LE = { 12, 0, 0 }, W = { -14, 30, 0 }, RK = { -36, 0, 0 }, LK = { -32, 0, 0 }, RH = { 26, 0, 0 }, LH = { 18, 0, 0 } },
			recover = { RS = { 25, 30, -35 }, RE = { 90, 0, 0 }, RW = { -45, 0, 0 }, LS = { 60, 0, -20 }, LE = { 35, 0, 0 }, W = { -8, 12, 0 }, RK = { -20, 0, 0 }, LK = { -18, 0, 0 } } },
	},
	Hammer = { -- shoulder + elbow + wrist + lean end near 0 at contact, so the face lands flat on the work
		{ wind = { RS = { 150, 0, 25 }, RE = { 50, 0, 0 }, RW = { 10, 0, 0 }, W = { 6, 4, 0 } },
			contact = { RS = { 55, 0, 4 }, RE = { 18, 0, 0 }, RW = { -55, 0, 0 }, W = { -16, 8, 0 } },
			recover = { RS = { 75, 0, 10 }, RE = { 45, 0, 0 }, RW = { -15, 0, 0 }, W = { -12, 6, 0 } } },
		{ wind = { RS = { 135, 0, 40 }, RE = { 60, 0, 0 }, RW = { 15, 0, 0 }, W = { 4, -6, 0 } },
			contact = { RS = { 50, 0, 10 }, RE = { 22, 0, 0 }, RW = { -52, 0, 0 }, W = { -18, 10, 0 } },
			recover = { RS = { 70, 0, 18 }, RE = { 50, 0, 0 }, RW = { -10, 0, 0 }, W = { -12, 6, 0 } } },
		{ wind = { RS = { 160, 0, 12 }, RE = { 40, 0, 0 }, RW = { 5, 0, 0 }, W = { 10, 2, 0 } },
			contact = { RS = { 60, 0, 0 }, RE = { 15, 0, 0 }, RW = { -53, 0, 0 }, W = { -20, 6, 0 } },
			recover = { RS = { 80, 0, 6 }, RE = { 40, 0, 0 }, RW = { -18, 0, 0 }, W = { -14, 5, 0 } } },
	},
	Smelt = {
		{ wind = { RS = { 70, 0, 10 }, RE = { 30, 0, 0 }, LS = { 70, 0, -10 }, LE = { 30, 0, 0 }, W = { -18, 0, 0 } },
			contact = { RS = { 85, 0, 4 }, RE = { 5, 0, 0 }, LS = { 85, 0, -4 }, LE = { 5, 0, 0 }, W = { -26, 0, 0 }, RK = { -22, 0, 0 }, LK = { -18, 0, 0 } },
			recover = { RS = { 40, 0, 6 }, RE = { 40, 0, 0 }, LS = { 40, 0, -6 }, LE = { 40, 0, 0 }, W = { -10, 0, 0 } } },
	},
}
A.Bellows = {
	down = { RS = { 55, 0, 8 }, RE = { 25, 0, 0 }, LS = { 55, 0, -8 }, LE = { 25, 0, 0 }, W = { -22, 0, 0 }, RK = { -24, 0, 0 }, LK = { -20, 0, 0 } },
	up = { RS = { 70, 0, 8 }, RE = { 70, 0, 0 }, LS = { 70, 0, -8 }, LE = { 70, 0, 0 }, W = { -8, 0, 0 }, RK = { -10, 0, 0 }, LK = { -8, 0, 0 } },
}
A.Quench = {
	lift = { RS = { 80, 0, 10 }, RE = { 40, 0, 0 }, LS = { 90, 0, -6 }, LE = { 30, 0, 0 }, W = { -6, 20, 0 } },
	plunge = { RS = { 55, 0, 30 }, RE = { 10, 0, 0 }, LS = { 60, 0, 20 }, LE = { 10, 0, 0 }, W = { -30, 30, 0 }, RK = { -22, 0, 0 }, LK = { -16, 0, 0 } },
}

---------------------------------------------------------------------------
-- Tools in hand (built locally for every character)
---------------------------------------------------------------------------
local function tp(model, size, cf, color, mat, name)
	local p = Instance.new("Part")
	p.Name = name or "Part"
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.Metal
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Anchored = false
	p.Parent = model
	return p
end

local STATION_METAL = Color3.fromHex("#8d8a86")
local TOOL_SCALE = 1.15 -- hammers and hatchets, against the size they have in a pack or on the ground

local function weldTool(m, grip)
	for _, p in ipairs(m:GetChildren()) do
		if p ~= grip then
			local w = Instance.new("WeldConstraint")
			w.Part0 = grip
			w.Part1 = p
			w.Parent = p
		end
	end
	m.PrimaryPart = grip
	return m
end

-- tool built in grip space: grip at the origin, handle along -Z, head "up" (+Y)
function A.buildTool(toolId)
	local def = D.get(toolId)
	if def and D.pickaxeOf(def) then return PICKS.build(toolId) end -- one model per tier
	local metal = def and def.iconColor or STATION_METAL
	local wood = Color3.fromHex("#6b4a2e")
	local m = Instance.new("Model")
	m.Name = "CraftTool"
	local grip = tp(m, Vector3.new(0.3, 0.3, 0.3), CFrame.new(), wood, Enum.Material.Wood, "Grip")
	grip.Transparency = 1
	local kind = (toolId == "Hammer" and "hammer") or (toolId == "Tongs" and "tongs") or "pick"
	-- the forge's own hammer has no item behind it; forged hammers and hatchets do
	if kind ~= "tongs" and PICKS.sculpted(def or { craft = { type = toolId }, iconColor = STATION_METAL }, m, TOOL_SCALE) then
		return weldTool(m, grip)
	end
	if kind == "pick" then
		tp(m, Vector3.new(0.28, 0.28, 3.4), CFrame.new(0, 0, -1.2), wood, Enum.Material.Wood, "Handle")
		local head = CFrame.new(0, 0, -2.85)
		tp(m, Vector3.new(0.42, 0.5, 0.5), head, metal, Enum.Material.Metal, "Eye")
		tp(m, Vector3.new(0.26, 1.25, 0.32), head * CFrame.new(0, 0.62, 0.12) * CFrame.Angles(math.rad(-14), 0, 0), metal, Enum.Material.Metal, "PickUp")
		tp(m, Vector3.new(0.22, 1.25, 0.3), head * CFrame.new(0, -0.62, 0.12) * CFrame.Angles(math.rad(14), 0, 0), metal, Enum.Material.Metal, "PickDown")
		tp(m, Vector3.new(0.12, 0.35, 0.16), head * CFrame.new(0, 1.32, 0.32) * CFrame.Angles(math.rad(-30), 0, 0), metal:Lerp(Color3.new(1, 1, 1), 0.25), Enum.Material.Metal, "TipUp")
	elseif kind == "hammer" then
		tp(m, Vector3.new(0.24, 0.24, 1.9), CFrame.new(0, 0, -0.6), wood, Enum.Material.Wood, "Handle")
		tp(m, Vector3.new(0.5, 1.0, 0.5), CFrame.new(0, 0.1, -1.55), Color3.fromHex("#55585c"), Enum.Material.Metal, "Head")
	else
		tp(m, Vector3.new(0.12, 0.12, 2.2), CFrame.new(0.08, 0, -0.9), Color3.fromHex("#3a3c3f"), Enum.Material.Metal, "ArmA")
		tp(m, Vector3.new(0.12, 0.12, 2.2), CFrame.new(-0.08, 0, -0.9), Color3.fromHex("#3a3c3f"), Enum.Material.Metal, "ArmB")
		local hot = tp(m, Vector3.new(0.3, 0.12, 0.9), CFrame.new(0, 0, -2.2), Color3.fromHex("#ff7a1a"), Enum.Material.Neon, "Work")
		local l = Instance.new("PointLight")
		l.Color = Color3.fromHex("#ff9a4a")
		l.Range = 6
		l.Parent = hot
	end
	return weldTool(m, grip)
end

-- What CombatServer puts in the hands; a sheath stays at the hip.
local HELD = { "EquippedWeapon", "OffHandWeapon" }

local function heldParts(char)
	local parts = {}
	for _, name in ipairs(HELD) do
		local held = char:FindFirstChild(name)
		if held and held:GetAttribute("OffHand") ~= "sheath" then
			for _, d in ipairs(held:GetDescendants()) do
				if d:IsA("BasePart") then table.insert(parts, d) end
			end
		end
	end
	return parts
end

local function hideWeapon(st)
	st.hidden = heldParts(st.char)
end

local function showWeapon(st)
	for _, p in ipairs(st.hidden or {}) do p.LocalTransparencyModifier = 0 end
	st.hidden = nil
end

-- Roblox's camera shows every part of a character again when something new (the tool) joins it, so the hidden weapon is
-- kept hidden on each frame.
local function keepHidden(st)
	for _, p in ipairs(st.hidden or {}) do
		if p.LocalTransparencyModifier < 1 then p.LocalTransparencyModifier = 1 end
	end
end

---------------------------------------------------------------------------
-- Per-character state
---------------------------------------------------------------------------
local chars = {} -- [char] = state

local function newState(char)
	return { char = char, w = 0, pose = {}, seg = nil, queue = {}, lastSwing = char:GetAttribute("CraftSwing") or 0, variant = 0, rng = Random.new(), tool = nil, toolId = nil }
end

local function copyPose(p)
	local o = {}
	for k, v in pairs(p) do o[k] = { v[1], v[2], v[3] } end
	return o
end

-- go to `to` over dur seconds from wherever the joints are now
local function segment(st, to, dur, ease)
	table.insert(st.queue, { to = to, dur = math.max(dur, 0.03), ease = ease or "inout" })
end

local function easeF(kind, a)
	if kind == "in" then return a * a end
	if kind == "out" then return 1 - (1 - a) ^ 3 end
	return a * a * (3 - 2 * a)
end

local function jitter(st, pose, amount)
	local o = {}
	for k, v in pairs(pose) do
		local j = 1 + (st.rng:NextNumber() * 2 - 1) * amount
		o[k] = { v[1] * j, v[2] * j, v[3] * j }
	end
	return o
end

-- aim: bend the strike toward a world point (pitch through shoulders and waist, yaw through the waist)
local function aimed(st, pose, aim)
	if not aim then return pose end
	local root = st.char:FindFirstChild("HumanoidRootPart")
	if not root then return pose end
	local lp = root.CFrame:PointToObjectSpace(aim)
	local flat = math.max(0.5, math.sqrt(lp.X * lp.X + lp.Z * lp.Z))
	local pitch = math.deg(math.atan2(lp.Y + 0.5, flat)) -- + = above the hips
	local yaw = math.deg(math.atan2(-lp.X, -lp.Z))
	local o = copyPose(pose)
	local dp = math.clamp(pitch, -45, 45)
	for _, k in ipairs({ "RS", "LS" }) do
		if o[k] then o[k][1] += dp * 0.55 end
	end
	o.W = o.W or { 0, 0, 0 }
	o.W[1] += -math.clamp(-dp, 0, 45) * 0.35
	o.W[2] += math.clamp(yaw, -35, 35) * 0.6
	if dp < -15 then
		o.RK = { -30 + dp * 0.4, 0, 0 }
		o.LK = { -26 + dp * 0.4, 0, 0 }
	end
	return o
end

local function readyFor(action)
	if action == "MineStatic" or action == "MineActive" then return A.Poses.MineReady end
	if action == "Forge" then return A.Poses.HammerReady end
	if action == "Smelt" then return A.Poses.SmeltReady end
	return nil
end

-- one swing: wind-up, contact (snappy), recovery, back to ready
local function playSwing(st, set, timing, aim)
	local list = A.Swings[set]
	local i = st.variant
	repeat i = st.rng:NextInteger(1, #list) until i ~= st.variant or #list == 1
	st.variant = i
	local v = list[i]
	local ready = readyFor(st.action) or A.Poses.MineReady
	st.queue = {}
	st.seg = nil -- the wind-up starts from wherever the joints are right now
	segment(st, jitter(st, with(ready, v.wind), 0.06), timing.wind, "out")
	segment(st, aimed(st, with(ready, v.contact), aim), timing.contact, "in")
	segment(st, with(ready, v.recover), timing.recover, "out")
	segment(st, ready, timing.settle or 0.35, "inout")
	st.contactAt = os.clock() + timing.wind + timing.contact
end

local function timingFor(st)
	if st.action == "MineStatic" then
		local def = st.toolId and D.get(st.toolId)
		local pick = def and D.pickaxeOf(def)
		local iv = pick and D.staticInterval(pick) or 2.4
		return { wind = iv * 0.42, contact = iv * 0.05, recover = iv * 0.2, settle = iv * 0.25 }
	elseif st.action == "MineActive" then
		return { wind = 0.17, contact = 0.1, recover = 0.3, settle = 0.45 } -- long enough to be read, short enough for the fastest clicks
	elseif st.action == "Forge" then
		return { wind = 0.2, contact = 0.06, recover = 0.16, settle = 0.3 }
	end
	return { wind = 0.35, contact = 0.12, recover = 0.4, settle = 0.4 }
end

A.onContact = nil -- function(char, action, aim) set by CraftClient for sparks/chips

local function attachTool(st, toolId)
	local held = st.char:FindFirstChild(HELD[1])
	if st.toolId == toolId then
		if toolId and held ~= st.held then hideWeapon(st) end -- another weapon was drawn meanwhile
		st.held = held
		keepHidden(st)
		return
	end
	st.held = held
	if st.tool then st.tool:Destroy() st.tool = nil end
	st.toolId = toolId
	if not toolId then
		showWeapon(st)
		return
	end
	local hand = st.char:FindFirstChild("RightHand") or st.char:FindFirstChild("Right Arm")
	if not hand then return end
	local tool = A.buildTool(toolId)
	tool:PivotTo(hand.CFrame * CFrame.new(0, -0.2, 0))
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = tool.PrimaryPart
	weld.C0 = CFrame.new(0, -0.2, 0)
	weld.Parent = tool.PrimaryPart
	tool.Parent = st.char
	st.tool = tool
	hideWeapon(st)
	keepHidden(st)
end

local function stateOf(char)
	local st = chars[char]
	if not st then
		st = newState(char)
		chars[char] = st
		char.AncestryChanged:Connect(function(_, parent)
			if not parent then chars[char] = nil end
		end)
	end
	return st
end

-- your own strike / tap: play now (the server's echo is skipped)
function A.strike(aim)
	local char = player.Character
	if not char then return end
	local st = stateOf(char)
	st.action = st.action or "MineActive"
	st.ownUntil = os.clock() + 0.5
	playSwing(st, "Mine", timingFor(st), aim)
end
function A.tap()
	local char = player.Character
	if not char then return end
	local st = stateOf(char)
	st.action = "Forge"
	st.ownUntil = os.clock() + 0.5
	playSwing(st, "Hammer", timingFor(st), nil)
end
-- local forge phase override for your own minigame (bellows / quench)
function A.localPhase(phase, value)
	local char = player.Character
	if not char then return end
	local st = stateOf(char)
	st.localPhase = phase
	st.localValue = value
	st.ownUntil = os.clock() + 0.5
end

---------------------------------------------------------------------------
-- Frame update
---------------------------------------------------------------------------
-- the best pickaxe a character carries hangs across the back (server sets CarriedPick)
local backs = {} -- [char] = { id, model }
A.BackOffset = { pos = Vector3.new(0.45, -0.75, 0.62), dir = Vector3.new(-0.45, 0.89, 0), side = Vector3.new(0.89, 0.45, 0) }
local function updateBack(char)
	local want = char:GetAttribute("CarriedPick")
	local st = chars[char]
	if st and st.toolId then want = nil end -- in the hand instead
	local b = backs[char]
	if b and b.id == want and b.model.Parent then return end
	if b then b.model:Destroy() backs[char] = nil end
	if not want then return end
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not torso then return end
	local model = A.buildTool(want)
	local o = A.BackOffset
	local rel = CFrame.lookAt(o.pos, o.pos + o.dir, o.side)
	model:PivotTo(torso.CFrame * rel)
	local weld = Instance.new("Weld")
	weld.Part0 = torso
	weld.Part1 = model.PrimaryPart
	weld.C0 = rel
	weld.Parent = model.PrimaryPart
	model.Name = "CarriedPick"
	model.Parent = char
	backs[char] = { id = want, model = model }
end

local function step(dt)
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		if char and (char:GetAttribute("CraftAction") or chars[char]) then stateOf(char) end
		if char then updateBack(char) end
	end
	for char in pairs(backs) do
		if not char.Parent then backs[char] = nil end
	end
	for char, st in pairs(chars) do
		if not char.Parent then
			chars[char] = nil
		else
			local action = char:GetAttribute("CraftAction")
			local own = char == player.Character
			if own and st.ownUntil and os.clock() < st.ownUntil and not action then action = st.action end
			if action ~= st.action then
				st.action = action
				st.queue = {}
				st.seg = nil
				local ready = readyFor(action)
				if ready then segment(st, ready, 0.35, "inout") end
			end
			attachTool(st, action and (char:GetAttribute("CraftTool") or (action == "Forge" and "Hammer") or nil) or nil)
			-- swings from the server
			local n = char:GetAttribute("CraftSwing") or 0
			if n ~= st.lastSwing then
				st.lastSwing = n
				local skipOwn = own and (action == "MineActive" or action == "Forge")
				if action and not skipOwn then
					local set = (action == "Forge" and "Hammer") or (action == "Smelt" and "Smelt") or "Mine"
					playSwing(st, set, timingFor(st), char:GetAttribute("CraftAim"))
				end
			end
			-- forge phases that are loops, not swings
			local phase = (own and st.localPhase) or char:GetAttribute("CraftPhase")
			if action == "Forge" and #st.queue == 0 then
				if phase == "heat" then
					local pumping = own and st.localPhase == "heat" and st.localValue or (math.sin(os.clock() * 5) > 0)
					target = pumping and A.Bellows.down or A.Bellows.up
					segment(st, with(STANCE, target), 0.18, "inout")
				elseif phase == "quench" then
					local down = own and st.localValue
					segment(st, with(STANCE, down and A.Quench.plunge or A.Quench.lift), down and 0.25 or 0.4, "inout")
				end
			end
			-- run the segment queue
			local seg = st.seg
			if not seg and #st.queue > 0 then
				seg = table.remove(st.queue, 1)
				seg.from = copyPose(st.pose)
				seg.t0 = os.clock()
				st.seg = seg
			end
			if seg then
				local a = math.clamp((os.clock() - seg.t0) / seg.dur, 0, 1)
				local e = easeF(seg.ease, a)
				local pose = {}
				local keys = {}
				for k in pairs(seg.to) do keys[k] = true end
				for k in pairs(seg.from) do keys[k] = true end
				for k in pairs(keys) do
					local f = seg.from[k] or { 0, 0, 0 }
					local t = seg.to[k] or { 0, 0, 0 }
					pose[k] = { f[1] + (t[1] - f[1]) * e, f[2] + (t[2] - f[2]) * e, f[3] + (t[3] - f[3]) * e }
				end
				st.pose = pose
				if a >= 1 then st.seg = nil end
			end
			if st.contactAt and os.clock() >= st.contactAt then
				st.contactAt = nil
				if A.onContact then task.spawn(A.onContact, char, st.action, char:GetAttribute("CraftAim")) end
			end
			-- weight: fade in with an action, fade out after (no snap back)
			local wantW = action and 1 or 0
			st.w += (wantW - st.w) * (1 - math.exp(-dt / 0.12))
			if not action and st.w < 0.01 then
				st.w = 0
				attachTool(st, nil)
			end
			-- legs walk normally when moving
			local root = char:FindFirstChild("HumanoidRootPart")
			local moving = root and (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > 3
			local s = LAYERS.get(char)
			local out = {}
			for k, v in pairs(st.pose) do
				if not (moving and (k == "RH" or k == "LH" or k == "RK" or k == "LK" or k == "R")) then out[k] = v end
			end
			s.craft = out
			s.craftW = st.w
		end
	end
end
RunService.RenderStepped:Connect(step)

return A
