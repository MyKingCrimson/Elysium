--!strict
-- Purpose: draws spell effects on this client (healing charge and release, limbs knitting back). Cosmetic only.
-- Dependencies: SpellData (looks), ElysiumTheme (colours), ObjectPool, SigilFX (wedge-script sigils), CharacterLayers (the casting arm), LimbData (region parts); GrassSystem (optional).
-- Public: start(), stop(), heal(target, look?), regrow(character, regionId, delay?), mend(character, regionId, severity, delay?, from?) -> seconds?, hold(character, regionId, look, seed?) -> drop?, strike(character, regionId, kind), armourReport(character) -> lines, setInjuriesShown(on), holdShare(), stats() -> { active, pooled }.
--   Listens to ReplicatedStorage.MagicRemotes.Fx: (phase "Start" | "Release" | "Cancel", caster, spellId, target?, mask?).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SpellData = require(ReplicatedStorage:WaitForChild("SpellData"))
local Theme = (require :: any)(ReplicatedStorage:WaitForChild("ElysiumTheme"))
local BuildQueue = require(ReplicatedStorage:WaitForChild("BuildQueue"))
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local SigilFX = require(ReplicatedStorage:WaitForChild("SigilFX"))
local MendBody = require(ReplicatedStorage:WaitForChild("MendBody"))
local WoundPieces = require(ReplicatedStorage:WaitForChild("WoundPieces"))
local ArmourSurface = require(ReplicatedStorage:WaitForChild("ArmourSurface"))
local LimbMend = require(ReplicatedStorage:WaitForChild("LimbMend"))
local Layers = (require :: any)(ReplicatedStorage:WaitForChild("CharacterLayers"))
local LimbData = (require :: any)(ReplicatedStorage:WaitForChild("LimbData"))
local RaceBodies = (require :: any)(ReplicatedStorage:WaitForChild("RaceBodies"))

local CFG = SpellData.Fx
local HEAL = CFG.Heal
local REGROW = CFG.Regrow

-- Regions that visibly regrow as a limb; the others (head, trunk) only knit.
local LIMB_REGIONS = { LeftArm = true, RightArm = true, LeftLeg = true, RightLeg = true }
local RING_PIXELS = 256
local TAU = math.pi * 2

type Effect = {
	update: (now: number) -> boolean, -- false when the effect is over
	cleanup: () -> (),
}

local Fx = {}

local folder: Folder? = nil
local active: { Effect } = {}
local charges: { [Model]: Effect } = {}
local sigils: { [Model]: SigilFX.Sigil } = {} -- the sigil each caster is holding
local landing: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- when a sigil's strands reach a body (os.clock)
local landed: { [Model]: string } = setmetatable({}, { __mode = "k" }) :: any -- and which layout sent them
local hidden: { [BasePart]: number } = {} -- limb parts hidden by a regrow, with the transparency to give back
local stepConn: RBXScriptConnection? = nil
local remoteConn: RBXScriptConnection? = nil
local started = false
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------
local function level(): number
	local player = Players.LocalPlayer
	local value = player and player:GetAttribute("Quality")
	if typeof(value) == "number" then return math.clamp(math.floor(value), 0, 3) end
	return 3
end

local function colour(key: string | Color3): Color3
	if typeof(key) == "Color3" then return key end
	return Theme.Color[key] or Color3.new(1, 1, 1)
end

local function easeOut(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v * v
end

local function span(u: number, from: number, to: number): number
	return math.clamp((u - from) / (to - from), 0, 1)
end

local function fxFolder(): Folder
	local existing = folder
	if existing and existing.Parent then return existing end
	local made = Instance.new("Folder")
	made.Name = "ClientFx"
	made.Parent = workspace
	folder = made
	return made
end

local function rootOf(character: Model): BasePart?
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function tooFar(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude > CFG.MaxDistance
end

local function eyeDistance(position: Vector3): number
	local camera = workspace.CurrentCamera
	return if camera then (camera.CFrame.Position - position).Magnitude else 0
end

-- The ground under a character, so rings lie on it and not at hip height.
local function groundUnder(character: Model, root: BasePart): Vector3
	local ignore: { Instance } = { fxFolder(), character }
	local grass = workspace:FindFirstChild("ClientGrass")
	if grass then table.insert(ignore, grass) end
	rayParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -14, 0), rayParams)
	if hit then return hit.Position end
	return root.Position - Vector3.new(0, 3, 0)
end

local function plainPart(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.Locked = true
end

---------------------------------------------------------------------------
-- Pools
---------------------------------------------------------------------------
local blockPool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "FxBlock"
	plainPart(part)
	part.Material = Enum.Material.SmoothPlastic
	return part
end, 128)

-- A drawn injury: an unseen card that carries one image per stage on its outer face.
local CARD_STAGES = { "Fresh", "Closing", "Healed" }
local cardPool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "FxCard"
	plainPart(part)
	part.Transparency = 1
	for order, stage in CARD_STAGES do
		-- a Texture, not a Decal: it can show one cell of a sheet (tile size and offset are set when the card is sized)
		local decal = Instance.new("Texture")
		decal.Name = stage
		decal.ZIndex = order -- a fixed draw order, so two stages never swap places while they cross-fade
		decal.Face = Enum.NormalId.Front -- seen in Play: the card's -Z is the side that looks out of the body
		decal.Transparency = 1
		decal.Parent = part
	end
	return part
end, 48)

local function giveMark(part: BasePart)
	if part.Name == "FxCard" then
		for _, stage in CARD_STAGES do
			(part:FindFirstChild(stage) :: Decal).Transparency = 1
		end
		cardPool:give(part)
	elseif not LimbMend.keep(part) then
		blockPool:give(part)
	end
end

local leafPool = ObjectPool.new(function(): Instance
	local part = Instance.new("WedgePart")
	part.Name = "FxLeaf"
	plainPart(part)
	part.Material = Enum.Material.SmoothPlastic
	part.Size = Vector3.new(0.05, 0.36, 0.22)
	return part
end, 32)

local function strokeRing(parent: Instance, name: string, scale: number, thickness: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(scale, scale)
	frame.BackgroundTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Name = "Stroke"
	stroke.Thickness = thickness
	stroke.Parent = frame
	frame.Parent = parent
	return frame
end

-- A ground ring is drawn by a SurfaceGui (two stroked circles), so it needs no image.
local ringPool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "FxRing"
	plainPart(part)
	part.Transparency = 1
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Gui"
	gui.Face = Enum.NormalId.Top
	gui.CanvasSize = Vector2.new(RING_PIXELS, RING_PIXELS)
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.Parent = part
	local margin = 1 - HEAL.RingStroke * 2
	strokeRing(gui, "Outer", margin, RING_PIXELS * HEAL.RingStroke)
	strokeRing(gui, "Inner", margin * 0.74, RING_PIXELS * HEAL.RingStroke * 0.4)
	return part
end, 8)

local function styleEmitter(emitter: ParticleEmitter, texture: string)
	if texture ~= "" then emitter.Texture = texture end
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Rate = 0
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- A kit is one invisible part carrying everything particle-like an effect needs.
local kitPool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "FxKit"
	plainPart(part)
	part.Transparency = 1
	part.Shape = Enum.PartType.Ball
	local inward = Instance.new("ParticleEmitter")
	inward.Name = "In"
	styleEmitter(inward, CFG.Textures.Glow)
	inward.Shape = Enum.ParticleEmitterShape.Sphere
	inward.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	inward.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	inward.Parent = part
	local burst = Instance.new("ParticleEmitter")
	burst.Name = "Burst"
	styleEmitter(burst, CFG.Textures.Spark)
	burst.Shape = Enum.ParticleEmitterShape.Sphere
	burst.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	burst.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	burst.Drag = 3
	burst.Parent = part
	local light = Instance.new("PointLight")
	light.Name = "Light"
	light.Shadows = false
	light.Enabled = false
	light.Parent = part
	return part
end, 12)

local pillarPool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "FxPillar"
	plainPart(part)
	part.Transparency = 1
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	local low = Instance.new("Attachment")
	low.Name = "Low"
	low.Parent = part
	local high = Instance.new("Attachment")
	high.Name = "High"
	high.Parent = part
	local beam = Instance.new("Beam")
	beam.Name = "Beam"
	beam.Attachment0 = low
	beam.Attachment1 = high
	beam.FaceCamera = true
	beam.Segments = 1
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.6, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Parent = part
	return part
end, 6)

local highlightPool = ObjectPool.new(function(): Instance
	local highlight = Instance.new("Highlight")
	highlight.Name = "FxGlow"
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	return highlight
end, 6)

---------------------------------------------------------------------------
-- Effect runner: one RenderStepped connection, only while something is alive
---------------------------------------------------------------------------
local function finishEffect(effect: Effect)
	local index = table.find(active, effect)
	if not index then return end
	table.remove(active, index)
	effect.cleanup()
end

local function step()
	local now = os.clock()
	for index = #active, 1, -1 do
		local effect = active[index]
		local ok, alive = pcall(effect.update, now)
		if not ok or not alive then finishEffect(effect) end
	end
	if #active == 0 and stepConn then
		stepConn:Disconnect()
		stepConn = nil
	end
end

local function run(effect: Effect)
	if #active >= CFG.MaxActive then finishEffect(active[1]) end
	table.insert(active, effect)
	if not stepConn then stepConn = RunService.RenderStepped:Connect(step) end
end

---------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------
local function ringStrokes(ring: Part): (UIStroke, UIStroke)
	local gui = ring:FindFirstChild("Gui") :: SurfaceGui
	local outer = (gui:FindFirstChild("Outer") :: Frame):FindFirstChild("Stroke") :: UIStroke
	local inner = (gui:FindFirstChild("Inner") :: Frame):FindFirstChild("Stroke") :: UIStroke
	return outer, inner
end

local function takeRing(look: any): Part
	local ring = ringPool:take() :: Part
	local outer, inner = ringStrokes(ring)
	outer.Color = colour(look.Color)
	inner.Color = colour(look.Accent)
	outer.Transparency = 1
	inner.Transparency = 1
	ring.Parent = fxFolder()
	return ring
end

local function placeRing(ring: Part, ground: Vector3, radius: number, turn: number, fade: number)
	local diameter = math.max(radius * 2, 0.1)
	ring.Size = Vector3.new(diameter, 0.05, diameter)
	ring.CFrame = CFrame.new(ground + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, turn, 0)
	local outer, inner = ringStrokes(ring)
	outer.Transparency = fade
	inner.Transparency = math.min(1, fade + 0.15)
end

local function takeKit(look: any, diameter: number): Part
	local kit = kitPool:take() :: Part
	kit.Size = Vector3.new(diameter, diameter, diameter)
	local sequence = ColorSequence.new(colour(look.Color), colour(look.Accent))
	local inward = kit:FindFirstChild("In") :: ParticleEmitter
	inward.Color = sequence
	inward.Rate = 0
	local burst = kit:FindFirstChild("Burst") :: ParticleEmitter
	burst.Color = sequence
	local light = kit:FindFirstChild("Light") :: PointLight
	light.Color = colour(look.Color)
	light.Enabled = false
	kit.Parent = fxFolder()
	return kit
end

-- Where a caster holds the charge: between the hands, else in front of the chest.
local function castPoint(character: Model, root: BasePart): Vector3
	local left = character:FindFirstChild("LeftHand")
	local right = character:FindFirstChild("RightHand")
	if left and right and left:IsA("BasePart") and right:IsA("BasePart") then
		return (left.Position + right.Position) / 2 + root.CFrame.LookVector * 0.5
	end
	return root.Position + root.CFrame.LookVector * 1.3 + Vector3.new(0, 0.6, 0)
end

---------------------------------------------------------------------------
-- Healing: charge
---------------------------------------------------------------------------
local function startCharge(caster: Model, seconds: number, look: any)
	local root = rootOf(caster)
	if not root or tooFar(root.Position) then return end
	local old = charges[caster]
	if old then finishEffect(old) end

	local quality = level()
	local t0 = os.clock()
	local ended: number? = nil -- set when the cast releases or breaks: the charge fades out
	local ground = groundUnder(caster, root)
	local ring = takeRing(look)
	local orb = blockPool:take() :: Part
	orb.Shape = Enum.PartType.Ball
	orb.Material = Enum.Material.Neon
	orb.Color = colour(look.Color)
	orb.Transparency = 0.1
	orb.Parent = fxFolder()
	local kit = takeKit(look, 6)
	local inward = kit:FindFirstChild("In") :: ParticleEmitter
	inward.Lifetime = NumberRange.new(0.7, 0.95)
	inward.Speed = NumberRange.new(3, 3.6)
	inward.Size = NumberSequence.new(0.22, 0.05)
	inward.Rate = look.ChargeMotes[quality] or 0
	local light = kit:FindFirstChild("Light") :: PointLight
	light.Range = look.Light.Range * 0.6
	light.Brightness = 0
	light.Enabled = quality >= 1

	local effect: Effect
	effect = {
		update = function(now: number): boolean
			local liveRoot = rootOf(caster)
			if not liveRoot or not caster.Parent then return false end
			local u = math.min((now - t0) / seconds, 1)
			local fade = 0
			if ended then
				fade = (now - ended) / 0.18
				if fade >= 1 then return false end
			elseif now - t0 > seconds + 0.5 then
				ended = now -- the release never arrived (lost packet): fade out by ourselves
			end
			local point = castPoint(caster, liveRoot)
			local size = look.Orb.From + (look.Orb.To - look.Orb.From) * easeOut(u)
			size *= (1 + look.Orb.Pulse * math.sin(now * look.Orb.PulseHz * TAU)) * (1 - fade)
			orb.Size = Vector3.new(size, size, size)
			orb.CFrame = CFrame.new(point)
			kit.CFrame = CFrame.new(point)
			light.Brightness = look.Light.Brightness * 0.5 * u * (1 - fade)
			local here = Vector3.new(liveRoot.Position.X, ground.Y, liveRoot.Position.Z)
			placeRing(ring, here, look.Radius * look.RingGrow * easeOut(u), math.rad(look.RingSpin) * (now - t0), 1 - (1 - fade) * math.min(1, u * 3))
			return true
		end,
		cleanup = function()
			if charges[caster] == effect then charges[caster] = nil end
			inward.Rate = 0
			light.Enabled = false
			ringPool:give(ring)
			blockPool:give(orb)
			kitPool:give(kit)
		end,
	}
	charges[caster] = effect
	run(effect)
end

local function endCharge(caster: Model)
	local effect = charges[caster]
	if effect then finishEffect(effect) end
end

---------------------------------------------------------------------------
-- Healing: the wedge-script sigil (SigilFX), in place of the orb, ring and burst
---------------------------------------------------------------------------
-- The arm a caster holds the sigil on: its side, its upper arm and hand. Nil for a body without them.
local function castingArm(caster: Model): (string?, BasePart?, BasePart?)
	for _, side in if caster:GetAttribute("LimbBroken_LeftArm") == true then { "Right", "Left" } else { "Left", "Right" } do
		local upper, hand = caster:FindFirstChild(side .. "UpperArm"), caster:FindFirstChild(side .. "Hand")
		if upper and hand and upper:IsA("BasePart") and hand:IsA("BasePart") then return side, upper, hand end
	end
	return nil, nil, nil
end

-- The shoulder and the fingertips.
local function armEnds(upper: BasePart, hand: BasePart): (Vector3, Vector3)
	return upper.CFrame * Vector3.new(0, upper.Size.Y / 2, 0), hand.CFrame * Vector3.new(0, -hand.Size.Y / 2, 0)
end

-- How far a body is standing still and free to take a pose: 1 at rest, 0 at a run, in the saddle or in the middle of a swing.
local function stillness(character: Model): number
	local root = rootOf(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Sit or humanoid.SeatPart or character:GetAttribute("Traverse") then return 0 end
	local state = character:GetAttribute("CombatState")
	if state == "windup" or state == "recovery" or state == "downed" then return 0 end
	local v = root.AssemblyLinearVelocity
	return 1 - math.clamp(Vector2.new(v.X, v.Z).Magnitude / (CFG :: any).Sigil.Arm.StillBelow, 0, 1)
end

-- The healed player feels the thread land: a flinch, a breath while the wounds are sewn, then full height (MendBody).
local function moveHealed(target: Model, released: number)
	local effect: Effect
	effect = {
		update = function(now: number): boolean
			local t = MendBody.Release + now - released
			if t >= MendBody.HealedOver or not target.Parent then return false end
			local added, drop = MendBody.healed(t)
			local still = stillness(target)
			for _, angles in added do
				for axis = 1, 3 do angles[axis] *= still end
			end
			Layers.move(target, effect, added, drop * still)
			return true
		end,
		cleanup = function()
			Layers.move(target, effect, nil)
		end,
	}
	run(effect)
end

local function openSigil(caster: Model, seconds: number, layout: string): SigilFX.Sigil?
	local root = rootOf(caster)
	if not root or tooFar(root.Position) then return nil end
	local old = charges[caster]
	if old then finishEffect(old) end
	local rule = (CFG :: any).Sigil
	local arm = rule.Arm
	local side, upper, hand = castingArm(caster)
	local reach, wide = 2, 0
	if upper and hand then
		local shoulder, tip = armEnds(upper, hand)
		reach = (tip - shoulder).Magnitude
		wide = Vector2.new(hand.Size.X, hand.Size.Z).Magnitude
	end
	local sigil = SigilFX.new(layout, {
		seconds = seconds,
		quality = level(),
		parent = fxFolder(),
		reach = reach,
		wide = wide,
		out = if side == "Right" then 1 else -1,
		at = function(): CFrame?
			local liveRoot = rootOf(caster)
			if not liveRoot or not caster.Parent then return nil end
			if not upper or not hand or not upper.Parent or not hand.Parent then return liveRoot.CFrame * CFrame.new(rule.Offset) end
			local shoulder, tip = armEnds(upper, hand)
			local back = shoulder - tip
			if back.Magnitude < 0.05 then return liveRoot.CFrame * CFrame.new(rule.Offset) end
			back = back.Unit
			-- upright as the body stands; an arm straight out to the side takes the hand's own turn instead
			local right = liveRoot.CFrame.RightVector
			if math.abs(right:Dot(back)) > 0.95 then right = hand.CFrame.LookVector end
			right = (right - back * right:Dot(back)).Unit
			return CFrame.fromMatrix(tip, right, back:Cross(right), back)
		end,
	})
	local layer = Layers.get(caster)
	local t0 = os.clock()
	local from = layer.castW or 0 -- a second cast right after the first: the arm is still up
	local rightArm = side == "Right"
	local effect: Effect
	-- The whole body stands behind the cast (MendBody): the arm comes up as the hoops close, the body gives on the release and settles once
	-- the seal is gone. The arm is held whatever the legs do; hips, chest and head only take the pose while the body stands. CombatClient applies it.
	local function moveArm(now: number)
		layer = Layers.get(caster) -- ConditionClient may have cleared it
		if not side or (layer.castBy ~= nil and layer.castBy ~= effect) then return end
		layer.castBy = effect
		local released, broken = sigil.ended()
		local t = if released then MendBody.Release + now - released else math.min((now - t0) * MendBody.Release / math.max(seconds, 0.1), MendBody.Hold)
		local pose, weight, added, drop = MendBody.caster(t, rightArm)
		-- a cast seen only from its release still raises the arm instead of snapping it up; a second cast finds it already up
		if seconds <= 0 then weight *= math.max(from, 1 - (1 - math.clamp((now - t0) / arm.Raise, 0, 1)) ^ 3) end
		if not released then weight = math.max(weight, from) end
		local share = 1
		if broken and not released then share = 1 - math.clamp((now - broken) / arm.Drop, 0, 1) end
		local still = stillness(caster) * share
		for _, angles in added do
			for axis = 1, 3 do angles[axis] *= still end
		end
		layer.cast = pose
		layer.castW = weight * share
		layer.castK = { R = still, W = still, N = still }
		Layers.move(caster, effect, added, drop * still)
	end
	effect = {
		update = function(now: number): boolean
			moveArm(now)
			return sigil.update(now)
		end,
		cleanup = function()
			if layer.castBy == effect then
				layer.castBy, layer.cast, layer.castW, layer.castK = nil, nil, 0, nil
			end
			Layers.move(caster, effect, nil)
			if charges[caster] == effect then
				charges[caster] = nil
				sigils[caster] = nil
			end
			sigil.cleanup()
		end,
	}
	layer.castBy = effect -- the newest cast has the arm
	charges[caster] = effect
	sigils[caster] = sigil
	run(effect)
	return sigil
end

-- How far a body's skin lies inside its part's box at `spot` (from the part's middle) on the side `out` points to: some bodies have a waist (RaceBodies).
local function sunkAt(host: BasePart, out: Vector3, spot: Vector3): number
	if not RaceBodies.sunk or math.abs(out.Y) > 0.5 then return 0 end -- a place saved before the shaped bodies went in has no such function
	if math.abs(out.Z) > 0.5 then return RaceBodies.sunk(host, if out.Z < 0 then "Front" else "Back", spot.X / host.Size.X, spot.Y / host.Size.Y) end
	return RaceBodies.sunk(host, if out.X < 0 then "Left" else "Right", spot.Z / host.Size.Z, spot.Y / host.Size.Y)
end

-- A region's own name for what all arms and all legs share (SpellData: Anatomy, Spots, Clear).
local function groupOf(regionId: string): string
	return if string.find(regionId, "Arm") then "Arm" elseif string.find(regionId, "Leg") then "Leg" else regionId
end

-- The place on a body where a region's injury is shown, as it moves; nil once the part is gone.
local function regionSpot(character: Model, regionId: string): (() -> Vector3?)?
	local names = LimbData.Parts[regionId]
	local spot = (CFG :: any).Mend.Spots[groupOf(regionId)]
	local host = names and character:FindFirstChild(spot and spot[6] or names[1])
	if not host or not host:IsA("BasePart") then return nil end
	local x, y = if spot then spot[2] else 0, if spot then spot[3] else 0
	return function(): Vector3?
		if not host.Parent then return nil end
		local size = host.Size
		local at = Vector3.new(x * size.X, y * size.Y, -size.Z / 2)
		return host.CFrame * (at + Vector3.new(0, 0, sunkAt(host, Vector3.new(0, 0, -1), at)))
	end
end

-- The spell lands: strands run to every region that got better, or to the chest when only health came back.
local function releaseSigil(caster: Model, target: Model, layout: string, mask: unknown)
	local sigil = sigils[caster] or openSigil(caster, 0, layout) -- no Start seen: it appears whole
	if not sigil then return end
	local ends: { () -> Vector3? } = {}
	local low: { [() -> Vector3?]: boolean } = {}
	if type(mask) == "number" then
		for index, regionId in LimbData.Regions do
			local spot = if bit32.extract(mask, (index - 1) * 2, 2) > 0 then regionSpot(target, regionId) else nil
			if spot then
				table.insert(ends, spot)
				low[spot] = (CFG :: any).Mend.Pieces.Low[regionId]
			end
		end
	end
	if #ends == 0 then
		local chest = regionSpot(target, "Torso")
		if chest then table.insert(ends, chest) end
	end
	local now = os.clock()
	sigil.release(now, ends, low)
	landing[target] = now + SigilFX.landTime()
	landed[target] = layout
	if target ~= caster then moveHealed(target, now) end
	-- it now plays out by itself; a new cast may start its own
	charges[caster] = nil
	sigils[caster] = nil
end

---------------------------------------------------------------------------
-- Healing: release
---------------------------------------------------------------------------
local function grassImpulse(position: Vector3, look: any)
	local module = ReplicatedStorage:FindFirstChild("GrassSystem")
	if not module or not module:IsA("ModuleScript") then return end
	local ok, grass = pcall(require :: any, module)
	if ok and type(grass) == "table" and type(grass.impulse) == "function" then
		(grass :: any).impulse(position, look.Radius * look.GrassImpulse.Scale, look.GrassImpulse.Strength, look.GrassImpulse.Time)
		if look.GrassBloom and type(grass.bloom) == "function" then
			(grass :: any).bloom(position, look.Radius * look.GrassBloom.Scale, look.GrassBloom.Time)
		end
	end
end

-- The burst on the healed character: ring, shockwave, pillar, motes, leaves, light, glow.
function Fx.heal(target: Model, lookOverride: any?)
	local look = lookOverride or HEAL
	local root = rootOf(target)
	if not root or tooFar(root.Position) then return end
	local quality = level()
	local t0 = os.clock()
	local ground = groundUnder(target, root)
	local total = math.max(look.RingFade, look.LeafTime, look.Pillar.Time, look.Shock.Time)

	local ring = takeRing(look)
	local shock = takeRing(look)
	local kit = takeKit(look, 1.2)
	local burst = kit:FindFirstChild("Burst") :: ParticleEmitter
	burst.Lifetime = NumberRange.new(0.6, 1.1)
	burst.Speed = NumberRange.new(6, 12)
	burst.Size = NumberSequence.new(0.28, 0)
	kit.CFrame = CFrame.new(root.Position)
	burst:Emit(look.BurstMotes[quality] or 0)
	local light = kit:FindFirstChild("Light") :: PointLight
	light.Range = look.Light.Range
	light.Enabled = quality >= 1

	local pillar: Part? = nil
	local beam: Beam? = nil
	if quality >= 1 then
		local made = pillarPool:take() :: Part
		made.CFrame = CFrame.new(ground)
		local high = made:FindFirstChild("High") :: Attachment
		high.Position = Vector3.new(0, look.Pillar.Height, 0)
		local b = made:FindFirstChild("Beam") :: Beam
		b.Color = ColorSequence.new(colour(look.Color), colour(look.Accent))
		b.Width0, b.Width1 = 0, 0
		made.Parent = fxFolder()
		pillar, beam = made, b
	end

	local leaves: { BasePart } = {}
	local leafSeeds: { number } = {}
	local leafFrames: { CFrame } = {}
	for index = 1, look.Leaves[quality] or 0 do
		local leaf = leafPool:take() :: BasePart
		leaf.Color = colour(if index % 3 == 0 then look.Accent else look.Color)
		leaf.Transparency = 0
		leaf.Parent = fxFolder()
		leaves[index] = leaf
		leafSeeds[index] = (index * 0.618034) % 1
		leafFrames[index] = CFrame.new(ground)
	end

	local glow: Highlight? = nil
	if quality >= 2 then
		local made = highlightPool:take() :: Highlight
		made.FillColor = colour(look.Color)
		made.OutlineTransparency = 1
		made.FillTransparency = 1
		made.Adornee = target
		made.Parent = fxFolder()
		glow = made
	end

	grassImpulse(ground, look)

	run({
		update = function(now: number): boolean
			local t = now - t0
			if t >= total then return false end
			local liveRoot = rootOf(target)
			local centre = if liveRoot then Vector3.new(liveRoot.Position.X, ground.Y, liveRoot.Position.Z) else ground
			local spin = math.rad(look.RingSpin) * t
			placeRing(ring, centre, look.Radius * (look.RingGrow + (1 - look.RingGrow) * easeOut(t / 0.25)), spin, span(t, look.RingFade * 0.35, look.RingFade))
			local s = t / look.Shock.Time
			placeRing(shock, centre, look.Radius * look.Shock.Scale * easeOut(s), -spin, math.clamp(s, 0, 1))
			light.Brightness = look.Light.Brightness * (1 - span(t, 0, look.Light.Time))
			if beam and pillar then
				local p = t / look.Pillar.Time
				-- widens fast, thins slowly
				local width = if p < 0.2 then look.Pillar.Width * easeOut(p / 0.2) else look.Pillar.Width * (1 - span(p, 0.2, 1))
				beam.Width0, beam.Width1 = width, width * 0.6
				pillar.CFrame = CFrame.new(centre)
			end
			if glow then
				local g = t / look.TargetGlow
				glow.FillTransparency = if g >= 1 then 1 else 0.5 + 0.5 * math.abs(g * 2 - 1)
			end
			local count = #leaves
			if count > 0 then
				local u = math.min(t / look.LeafTime, 1)
				for index = 1, count do
					local seed = leafSeeds[index]
					local lu = math.clamp(u * 1.25 - seed * 0.25, 0, 1) -- leaves start a moment apart
					local angle = seed * TAU * 3 + look.LeafTurns * TAU * lu
					local radius = look.Radius * (0.28 + 0.3 * seed) * (1 - 0.35 * lu)
					local offset = Vector3.new(math.cos(angle) * radius, 0.3 + look.LeafRise * easeOut(lu) * (0.6 + 0.4 * seed), math.sin(angle) * radius)
					leafFrames[index] = CFrame.new(centre + offset) * CFrame.Angles(angle * 2.3, angle, lu * 9)
					leaves[index].Transparency = span(lu, 0.7, 1)
				end
				workspace:BulkMoveTo(leaves, leafFrames, Enum.BulkMoveMode.FireCFrameChanged)
			end
			return true
		end,
		cleanup = function()
			light.Enabled = false
			ringPool:give(ring)
			ringPool:give(shock)
			kitPool:give(kit)
			if pillar then pillarPool:give(pillar) end
			if glow then
				glow.Adornee = nil
				highlightPool:give(glow)
			end
			for _, leaf in leaves do
				leafPool:give(leaf)
			end
		end,
	})
end

---------------------------------------------------------------------------
-- Limbs knitting back
---------------------------------------------------------------------------
-- What a worn piece is made of, for injuries: "plate", "soft" or "none" (see SpellData.Fx.Mend.Armour).
local function pieceLook(piece: BasePart): string
	local rule = (CFG :: any).Mend.Armour
	local own = piece:GetAttribute("InjuryLook")
	if type(own) == "string" then return own end
	local style = piece:GetAttribute("ArmorStyle")
	if type(style) == "string" and rule.Styles[style] then return rule.Styles[style] end
	local slot = piece:GetAttribute("ArmorSlot")
	if type(slot) == "string" and rule.Slots[slot] then return rule.Slots[slot] end
	return rule.Default
end

-- What a worn piece is made of for the anatomical damage drawings: plate | mail | leather | cloth.
local function materialOf(piece: BasePart): string
	local rule = (CFG :: any).Mend.Armour
	local own = piece:GetAttribute("InjuryMaterial")
	if type(own) == "string" then return own end
	local style = piece:GetAttribute("ArmorStyle")
	if type(style) == "string" and rule.Materials[style] then return rule.Materials[style] end
	return if pieceLook(piece) == "plate" then "plate" else "cloth"
end

-- Worn armour pieces of a character, by the name of the body part each is fixed to.
local function armourOf(character: Model): { [string]: { BasePart } }
	local byPart: { [string]: { BasePart } } = {}
	for _, modelName in (CFG :: any).Mend.Armour.Models do
		local model = character:FindFirstChild(modelName)
		if model then
			for _, piece in model:GetDescendants() do
				local name = if piece:IsA("BasePart") then piece:GetAttribute("BodyPart") else nil
				if type(name) == "string" and pieceLook(piece :: BasePart) ~= "none" then
					local list = byPart[name] or {}
					byPart[name] = list
					table.insert(list, piece :: BasePart)
				end
			end
		end
	end
	return byPart
end

-- One limb part's layers. from..to is its share of each stage, so the upper arm leads and the hand comes last.
type Segment = {
	limb: BasePart,
	worn: { BasePart },
	from: number,
	to: number,
	shaft: Part,
	knobTop: Part?,
	knobEnd: Part?,
	strands: { Part },
	skin: Part,
}

local STAGES = REGROW.Stages
local GLASS = REGROW.Glass
-- corner offsets of the muscle strands round the bone, in units of StrandSpread
local STRAND_SPOTS = { Vector2.new(1, 1), Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1) }

local function takeLayer(shade: Color3): Part
	local part = blockPool:take() :: Part
	part.Shape = Enum.PartType.Block
	part.Material = Enum.Material.SmoothPlastic
	part.Color = shade
	part.Transparency = 1
	part.Parent = fxFolder()
	return part
end

-- A block lying along a limb part, growing down from its upper end. width and
-- offsets are shares of the limb's thickness; from/grow are shares of its length.
local function lay(part: Part, limb: BasePart, width: number, from: number, grow: number, offX: number, offZ: number)
	if grow <= 0.004 then
		part.Transparency = 1
		return
	end
	local size = limb.Size
	local length = size.Y * grow
	part.Transparency = 0
	part.Size = Vector3.new(size.X * width, length, size.Z * width)
	part.CFrame = limb.CFrame * CFrame.new(size.X * offX, size.Y * (0.5 - from) - length / 2, size.Z * offZ)
end

local function stage(u: number, range: { number }): number
	return span(u, range[1], range[2])
end

local function buildSegments(character: Model, limbs: { BasePart }, detail: number): { Segment }
	local segments: { Segment } = {}
	local muscle = colour(REGROW.Muscle)
	local dark = muscle:Lerp(Color3.new(0, 0, 0), REGROW.MuscleShade)
	local armour = armourOf(character)
	for index, limb in limbs do
		hidden[limb] = limb.Transparency
		limb.Transparency = 1
		-- armour fixed to a limb that is gone goes with it, and comes back with it
		local worn: { BasePart } = {}
		for _, piece in armour[limb.Name] or {} do
			if hidden[piece] == nil then
				hidden[piece] = piece.Transparency
				piece.Transparency = 1
				table.insert(worn, piece)
			end
		end
		local strands: { Part } = {}
		for strand = 1, if detail >= 2 then REGROW.Strands else 1 do
			strands[strand] = takeLayer(if strand % 2 == 0 then dark else muscle)
		end
		table.insert(segments, {
			limb = limb,
			worn = worn,
			from = (index - 1) / #limbs,
			to = index / #limbs,
			shaft = takeLayer(REGROW.Bone),
			knobTop = if detail >= 1 then takeLayer(REGROW.Bone) else nil,
			knobEnd = if detail >= 1 then takeLayer(REGROW.Bone) else nil,
			strands = strands,
			skin = takeLayer(limb.Color), -- a limb part's own colour is the character's skin tone
		})
	end
	return segments
end

local function drawSegment(segment: Segment, boneU: number, muscleU: number, skinU: number, limbU: number)
	local limb = segment.limb
	local bone = span(boneU, segment.from, segment.to)
	local flesh = span(muscleU, segment.from, segment.to)
	local skin = span(skinU, segment.from, segment.to)
	-- bone shows until muscle has covered this part
	local boneShown = flesh < 1
	lay(segment.shaft, limb, REGROW.BoneWidth, 0, if boneShown then bone else 0, 0, 0)
	if segment.knobTop and segment.knobEnd then
		local knob = REGROW.JointLength
		lay(segment.knobTop, limb, REGROW.JointWidth, 0, if boneShown then knob * span(bone, 0, 0.2) else 0, 0, 0)
		lay(segment.knobEnd, limb, REGROW.JointWidth * span(bone, 0.85, 1), 1 - knob, if boneShown and bone > 0.85 then knob else 0, 0, 0)
	end
	-- muscle shows until skin has covered this part
	local count = #segment.strands
	if count == 1 then
		lay(segment.strands[1], limb, REGROW.MuscleWidth, 0, if skin < 1 then flesh else 0, 0, 0)
	else
		local width = REGROW.StrandWidth[1] + (REGROW.StrandWidth[2] - REGROW.StrandWidth[1]) * span(flesh, 0.55, 1)
		for index, part in segment.strands do
			-- strands start one after another and all arrive by 0.7
			local run = span(flesh, (index - 1) * 0.12, 0.34 + index * 0.09)
			local spot = STRAND_SPOTS[(index - 1) % #STRAND_SPOTS + 1]
			lay(part, limb, width, 0, if skin < 1 then run else 0, spot.X * REGROW.StrandSpread, spot.Y * REGROW.StrandSpread)
		end
	end
	-- skin closes from the top down, then gives way to the real limb
	lay(segment.skin, limb, REGROW.SkinWidth, 0, if limbU < 1 then skin else 0, 0, 0)
	limb.Transparency = 1 + ((hidden[limb] or 0) - 1) * limbU
	for _, piece in segment.worn do
		piece.Transparency = 1 + ((hidden[piece] or 0) - 1) * limbU
	end
end

local function releaseSegments(segments: { Segment })
	for _, segment in segments do
		local back = hidden[segment.limb]
		if back ~= nil then
			hidden[segment.limb] = nil
			-- the limb may be gone with its character
			pcall(function()
				segment.limb.Transparency = back
			end)
		end
		for _, piece in segment.worn do
			local shown = hidden[piece]
			hidden[piece] = nil
			if shown ~= nil then
				pcall(function()
					piece.Transparency = shown
				end)
			end
		end
		blockPool:give(segment.shaft)
		if segment.knobTop then blockPool:give(segment.knobTop) end
		if segment.knobEnd then blockPool:give(segment.knobEnd) end
		for _, part in segment.strands do
			blockPool:give(part)
		end
		blockPool:give(segment.skin)
	end
end

-- An arm or leg mends inside its own see-through shape (LimbMend). It is one effect, so whatever ends it gives the limb back.
local mending: { [BasePart]: boolean } = {}

local function mendLimb(character: Model, regionId: string, delay: number)
	local limbs: { BasePart } = {}
	for _, name in LimbData.Parts[regionId] do
		local limb = character:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then table.insert(limbs, limb) end
	end
	local key = limbs[1]
	if #limbs < 2 or mending[key] then return end
	mending[key] = true
	local quality = level()
	local t0 = os.clock() + delay
	local limb: LimbMend.Limb? = nil
	local outline: Highlight? = nil
	local isArm = string.find(regionId, "Arm") ~= nil
	local side = LimbData.Side[regionId] or 1
	local joint = (if side < 0 then "L" else "R") .. (if isArm then "E" else "K")
	local degrees = (if isArm then GLASS.Crooked.Arm else GLASS.Crooked.Leg) * side
	local unasked: (() -> ())? = nil -- set while the limb waits for its turn in BuildQueue
	local function build()
		local live = LimbMend.new({ character = character, limbs = limbs, quality = quality, parent = fxFolder() })
		limb = live
		t0 = math.max(t0, os.clock()) -- it starts at its beginning, a few frames late if many heal at once
		if quality >= 2 then
			local made = highlightPool:take() :: Highlight
			made.FillTransparency = 1
			made.OutlineColor = colour(GLASS.Gold)
			made.OutlineTransparency = 1
			made.Adornee = live.outline
			made.Parent = fxFolder()
			outline = made
		end
	end
	local effect: Effect
	effect = {
		update = function(now: number): boolean
			if not character.Parent or not limbs[1].Parent or not limbs[2].Parent then return false end
			local t = now - t0
			if t < 0 then return true end
			local live = limb
			if not live then
				unasked = unasked or BuildQueue.add(eyeDistance(limbs[1].Position), build)
				return t < GLASS.Time.All -- its turn never came, or it could not be made
			end
			if t >= GLASS.Time.All then return false end
			live.draw(t)
			-- the lower part stands crooked until the bands have pulled it straight
			Layers.move(character, effect, { [joint] = { 0, 0, degrees * live.bend(t) } })
			if outline then outline.OutlineTransparency = 1 - 0.7 * stage(t, GLASS.Time.Away) * (1 - stage(t, GLASS.Time.Limb)) end
			return true
		end,
		cleanup = function()
			mending[key] = nil
			if unasked then unasked() end
			Layers.move(character, effect, nil)
			if outline then
				outline.Adornee = nil
				highlightPool:give(outline)
			end
			if limb then limb.cleanup() end
		end,
	}
	run(effect)
end

-- One region of a character mends: bone grows out, muscle strands cover it, skin closes over, the limb returns.
-- Head and trunk regions keep their shape and only show the outline and flecks.
function Fx.regrow(character: Model, regionId: string, delay: number?)
	local names = LimbData.Parts[regionId]
	local root = rootOf(character)
	if not names or not root or tooFar(root.Position) then return end
	if LIMB_REGIONS[regionId] and LimbMend.ready() then
		mendLimb(character, regionId, delay or 0)
		return
	end
	local quality = level()
	local t0 = os.clock() + (delay or 0)
	local isLimb = LIMB_REGIONS[regionId] == true

	local limbs: { BasePart } = {}
	for _, name in names do
		local limb = character:FindFirstChild(name)
		if limb and limb:IsA("BasePart") and hidden[limb] == nil then table.insert(limbs, limb) end
	end
	if #limbs == 0 then return end

	local shown = false
	local segments: { Segment } = {}
	local outline: Highlight? = nil
	local kit: Part? = nil
	local flecks: ParticleEmitter? = nil

	local function show()
		shown = true
		if isLimb then segments = buildSegments(character, limbs, REGROW.Detail[quality] or 0) end
		if quality >= 2 then
			local made = highlightPool:take() :: Highlight
			made.FillTransparency = 1
			made.OutlineColor = colour(if LimbMend.ready() then GLASS.Gold else REGROW.Outline) -- gold with the gold bands, wine with the old regrowth
			made.OutlineTransparency = 0
			made.Adornee = limbs[1]
			made.Parent = fxFolder()
			outline = made
		end
		local rate = REGROW.GoreMotes[quality] or 0
		if REGROW.Gore and rate > 0 then
			local made = takeKit({ Color = REGROW.Muscle, Accent = REGROW.Muscle }, 2.4)
			local inward = made:FindFirstChild("In") :: ParticleEmitter
			inward.Lifetime = NumberRange.new(0.35, 0.5)
			inward.Speed = NumberRange.new(2.2, 2.8)
			inward.Size = NumberSequence.new(0.16, 0.04)
			kit, flecks = made, inward
		end
	end

	run({
		update = function(now: number): boolean
			if not character.Parent then return false end
			local u = (now - t0) / REGROW.Time
			if u < 0 then return true end
			if u >= 1 then return false end
			if not shown then show() end
			local boneU, muscleU = stage(u, STAGES.Bone), stage(u, STAGES.Muscle)
			local skinU, limbU = stage(u, STAGES.Skin), stage(u, STAGES.Limb)
			for _, segment in segments do
				drawSegment(segment, boneU, muscleU, skinU, limbU)
			end
			if outline then outline.OutlineTransparency = stage(u, STAGES.Limb) end
			if kit and flecks then
				-- flecks gather where the muscle is knitting at this moment
				kit.CFrame = limbs[math.min(#limbs, 1 + math.floor(muscleU * #limbs))].CFrame
				flecks.Rate = if muscleU > 0 and muscleU < 1 then REGROW.GoreMotes[quality] or 0 else 0
			end
			return true
		end,
		cleanup = function()
			releaseSegments(segments)
			if outline then
				outline.Adornee = nil
				highlightPool:give(outline)
			end
			if kit and flecks then
				flecks.Rate = 0
				kitPool:give(kit)
			end
		end,
	})
end

---------------------------------------------------------------------------
-- Mending marks: bruises fading, cuts stitched shut, trunk, skull and eyes rebuilt (recipes in SpellData.Fx.Mend)
---------------------------------------------------------------------------
local MEND = (CFG :: any).Mend
local SEVERITY = { "Bruised", "Wounded", "Broken", "Pierced", "Battered" }
-- face -> the part's axis that points out of it, then the axes that run across and up on it
local FACES: { [string]: { Vector3 } } = {
	Front = { Vector3.new(0, 0, -1), Vector3.new(1, 0, 0), Vector3.new(0, 1, 0) },
	Back = { Vector3.new(0, 0, 1), Vector3.new(-1, 0, 0), Vector3.new(0, 1, 0) },
	Left = { Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1), Vector3.new(0, 1, 0) },
	Right = { Vector3.new(1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 1, 0) },
	Top = { Vector3.new(0, 1, 0), Vector3.new(1, 0, 0), Vector3.new(0, 0, 1) },
}
local WRAP = MEND.Wrap
local marksAlive = 0
local heldAlive = 0
local injuriesShown = false

type LiveMark = { part: Part, host: BasePart, axes: { Vector3 }, def: any, alpha: number, shade: Color3, shadeTo: Color3?, cover: number?, dx: number, dy: number, dturn: number, cardW: number?, measure: BasePart?, share: number?, sunk: number?, weld: Weld?, wound: WoundPieces.Wound?, hiding: RBXScriptConnection?, ends: { Vector3 }?, strips: { Strip }?, zoom: number? }
type Strip = { part: Part, rel: CFrame, wide: number, tall: number, index: number, count: number, row: number, rows: number, weld: Weld? } -- one slice of a drawing
type Curve = (x: number, y: number) -> number

-- Puts a mark at `rel` in its host's space. A welded mark moves with the body inside the engine's own step;
-- setting a world CFrame from a script lands a frame behind a moving limb, so the mark slid and shimmered.
local function place(live: LiveMark, rel: CFrame)
	local weld = live.weld
	if weld then
		weld.C0 = rel
	else
		live.part.CFrame = live.host.CFrame * rel
	end
end

local function hold(part: Part, host: BasePart): Weld
	local weld = Instance.new("Weld")
	weld.Name = "Hold"
	weld.Part0 = host
	weld.Part1 = part
	weld.C0 = host.CFrame:ToObjectSpace(part.CFrame)
	weld.Parent = part
	part.Anchored = false
	return weld
end

local function attach(live: LiveMark)
	if live.strips then
		for _, strip in live.strips do
			strip.part.CFrame = live.host.CFrame * strip.rel
			local weld = hold(strip.part, live.host)
			weld.C0 = strip.rel
			strip.weld = weld
		end
		return
	end
	live.weld = hold(live.part, live.host)
end

local function detach(part: Part)
	part.Anchored = true
	local weld = part:FindFirstChild("Hold")
	if weld then weld:Destroy() end
end

local function eachPart(live: LiveMark, run: (part: Part) -> ())
	if not live.strips then
		run(live.part)
		return
	end
	for _, strip in live.strips do
		run(strip.part)
	end
end

-- The camera hides a player's own body in first person; a mark goes and comes back with the part it lies on.
local function followHiding(live: LiveMark)
	local host = live.host
	local function follow()
		local amount = host.LocalTransparencyModifier
		if live.wound then
			live.wound.hide(amount)
			return
		end
		eachPart(live, function(part: Part)
			part.LocalTransparencyModifier = amount
			for _, child in part:GetChildren() do
				if child:IsA("Decal") then child.LocalTransparencyModifier = amount end
			end
		end)
	end
	live.hiding = host:GetPropertyChangedSignal("LocalTransparencyModifier"):Connect(follow)
	if host.LocalTransparencyModifier > 0 then follow() end
end

local function dropMark(live: LiveMark)
	if live.hiding then live.hiding:Disconnect() end
	if live.wound then
		live.wound.cleanup()
		return
	end
	eachPart(live, function(part: Part)
		detach(part)
		part.LocalTransparencyModifier = 0
		for _, child in part:GetChildren() do
			if child:IsA("Decal") then child.LocalTransparencyModifier = 0 end
		end
		giveMark(part)
	end)
end

local function shadeOf(key: string, host: BasePart): Color3
	if key == "Skin" then return host.Color end
	local value = MEND.Shades[key]
	return if value ~= nil then colour(value) else Color3.new(1, 1, 1)
end

-- Where a drawing sits: its sheet's asset, its cell (column, row) and that cell's size beside the old ones, or nil while the sheets are
-- not uploaded. The better drawing (SpellData: Better) goes first once its sheet is there.
local function imageOf(def: any, stage: string?): (string?, number, number, number?)
	local name = def.draw .. tostring(def.variant or 1) .. (if stage then "_" .. stage else "")
	for _, images in { MEND.Better, MEND.Images } do
		local cell = images[name]
		local id = cell and MEND.Sheets[cell[1]]
		if id and id ~= 0 then return "rbxassetid://" .. tostring(id), cell[2], cell[3], cell[4] end
	end
	return nil, 0, 0, nil
end

-- True once the drawn sheets are uploaded; until then the old block marks stand in.
local function drawnReady(): boolean
	local id = MEND.Sheets[1]
	return id ~= nil and id ~= 0
end

-- Shows one cell of its sheet on a strip's face, or the slice of it that this strip carries.
local function showCell(texture: Texture, strip: Strip)
	local grid = MEND.Drawn.Grid
	local col = texture:GetAttribute("Col") or 0
	local row = texture:GetAttribute("Row") or 0
	local cellW = strip.wide * strip.count -- the cell as wide as this strip stretches it
	-- the face is seen from outside, where the card's own right is on the left: slices count from the other end
	local slice = (strip.count - strip.index) / strip.count
	texture.StudsPerTileU = cellW * grid
	local cellH = strip.tall * strip.rows
	texture.StudsPerTileV = cellH * grid
	texture.OffsetStudsU = cellW * ((if MEND.Drawn.FlipU then grid - 1 - col else col) + slice)
	texture.OffsetStudsV = cellH * ((if MEND.Drawn.FlipV then grid - 1 - row else row) + (strip.rows - strip.row) / strip.rows)
end

-- Where a mark of the anatomical recipes lies on its body part, `lift` studs off the surface: flat on a face, carried round the curve of a round head.
local function seat(live: LiveMark, lift: number): (Vector3, Vector3, Vector3, Vector3)
	local def, host = live.def, live.host
	local across, up, out = live.axes[2], live.axes[3], live.axes[1]
	local size = (live.measure or host).Size
	local faceW, faceH = math.abs(across:Dot(size)), math.abs(up:Dot(size))
	local x, y = (def.at[1] + live.dx) * faceW, (def.at[2] + live.dy) * faceH
	local round = MEND.Round[host.Name]
	if round and not live.cover and math.abs(out.Y) < 0.5 then
		-- a round head: the mark is laid flat against the curve there, not held on a plane in front of the face
		local radius = math.abs(out:Dot(size)) / 2 * round
		local angle = math.asin(math.clamp(x / radius, -MEND.RoundLimit, MEND.RoundLimit))
		local outAt = out * math.cos(angle) + across * math.sin(angle)
		across = across * math.cos(angle) - out * math.sin(angle)
		return outAt * (radius + lift) + up * y, across, up, outAt
	end
	local spot = across * x + up * y
	local sunk = live.sunk
	if not sunk then
		sunk = if live.cover then 0 else sunkAt(host, out, spot)
		if sunk > 0 and not def.piece then
			-- a drawing is a flat card: it goes no deeper than the shallowest point under it, or a corner would be buried
			local half = def.size[1] * faceW / 2
			for _, side in { across * half, across * -half, up * half, up * -half } do
				sunk = math.min(sunk, sunkAt(host, out, spot + side))
			end
		end
		live.sunk = sunk
	end
	return out * ((live.cover or math.abs(out:Dot(size)) / 2) - sunk + lift) + spot, across, up, out
end

-- Damage with real depth: seated once, then it moves by itself (WoundPieces).
local function drawWound(live: LiveMark, u: number, time: number)
	local since = (u - MEND.CloseAt) * time;
	(live.wound :: WoundPieces.Wound).draw(if since >= 0 then since else nil)
end

-- A drawn mark: fresh while it lasts, the closing drawing between t[2] and t[3], the healed one fading out by t[4].
local function drawCard(live: LiveMark, u: number)
	local def = live.def
	local t = def.t
	local fresh, closing, healed = 1, 1, 1
	if u >= t[1] and u < t[4] then
		local fade = MEND.Drawn.Fade
		local shown = span(u, t[1], t[1] + fade)
		if def.single then
			-- torn cloth, rents and dents have one drawing: it stays until the wound under it has closed
			fresh = 1 - shown * (1 - span(u, t[3], t[4]))
		elseif def.faint then
			-- a faint bruise has one drawing and only ever fades: three drawings crossing would lighten and darken again
			fresh = 1 - def.faint * shown * (1 - span(u, t[2], t[4]))
		elseif live.zoom then
			-- a better drawing has two stages: the second one only fades
			local toClosing = span(u, t[2], t[2] + fade)
			fresh = 1 - shown * (1 - toClosing)
			closing = 1 - toClosing * (1 - span(u, t[3], t[4]))
		else
			local toClosing = span(u, t[2], t[2] + fade)
			local toHealed = span(u, t[3], t[3] + fade)
			fresh = 1 - shown * (1 - toClosing)
			closing = 1 - toClosing * (1 - toHealed)
			healed = 1 - toHealed * (1 - span(u, t[3] + fade, t[4]))
		end
	end
	local seated = live.cardW ~= nil
	live.cardW = 1
	for _, strip in live.strips :: { Strip } do
		local part = strip.part
		local a, b, c = part:FindFirstChild("Fresh") :: Texture, part:FindFirstChild("Closing") :: Texture, part:FindFirstChild("Healed") :: Texture
		a.Transparency, b.Transparency, c.Transparency = fresh, closing, healed
		if not seated then
			part.Size = Vector3.new(strip.wide, strip.tall, MEND.Drawn.Thick)
			showCell(a, strip)
			showCell(b, strip)
			showCell(c, strip)
			if strip.weld then strip.weld.C0 = strip.rel else part.CFrame = live.host.CFrame * strip.rel end
		end
	end
end

local function cool(live: LiveMark, u: number)
	if not live.shadeTo then return end
	local far = span(u, live.def.shift[1], live.def.shift[2])
	live.part.Color = live.shade:Lerp(live.shadeTo, far)
	if live.def.neon then live.part.Material = if far < 0.6 then Enum.Material.Neon else Enum.Material.SmoothPlastic end
end

local function drawMark(live: LiveMark, u: number)
	local def, host, part = live.def, live.host, live.part
	if def.draw then
		drawCard(live, u)
		return
	end
	local t = def.t
	if live.ends then
		-- one stretch of a band round the trunk: it grows from the end the band comes from
		local grown = span(u, t[1], t[2])
		part.Transparency = if u < t[1] or u >= t[4] or grown <= 0.02 then 1 else live.alpha + (1 - live.alpha) * span(u, t[3], t[4])
		if part.Transparency >= 1 then return end
		cool(live, u)
		local a, b = live.ends[1], live.ends[2]
		if def.from > 0 then a, b = b, a end
		local long = (b - a).Magnitude * grown
		local right = (live.ends[1] - live.ends[2]).Unit
		local out = right:Cross(Vector3.yAxis).Unit
		part.Size = Vector3.new(long, def.size[2], def.thick)
		place(live, CFrame.fromMatrix(a + (b - a) * (grown / 2) + out * def.thick / 2, right, out:Cross(right), out))
		return
	end
	if u < t[1] or u >= t[4] then
		part.Transparency = 1
		return
	end
	local grown = easeOut(span(u, t[1], t[2]))
	local leaving = if u > t[3] then span(u, t[3], t[4]) else 0
	local across, up = live.axes[2], live.axes[3]
	local out = live.axes[1]
	local size = (live.measure or host).Size
	local faceW = math.abs(across:Dot(size))
	local faceH = math.abs(up:Dot(size))
	local depth = live.cover or math.abs(out:Dot(size)) / 2
	local w, h = def.size[1] * faceW, def.size[2] * (if def.square then faceW else faceH)
	local sx, sy = 1, 1
	if def.grow == "across" or def.grow == "both" then sx = grown end
	if def.grow == "up" or def.grow == "both" then sy = grown end
	local alpha = live.alpha
	if def.go == "shrink" then
		-- a cut closes along its length; anything else shrinks evenly
		sx *= 1 - leaving
		if def.grow == "both" or def.ball then sy *= 1 - leaving end
	else
		alpha += (1 - alpha) * leaving
	end
	if def.grow == nil and def.slide == nil then alpha += (1 - alpha) * (1 - grown) end
	if sx <= 0.01 or sy <= 0.01 then
		part.Transparency = 1
		return
	end
	local x, y = def.at[1] + live.dx, def.at[2] + live.dy
	if def.move then
		local travel = span(u, t[1], t[3])
		x += (def.move[1] - x) * travel
		y += (def.move[2] - y) * travel
	end
	-- the end that stays put while it grows
	local from = def.from or 0
	local shiftX = if def.grow == "across" or def.go == "shrink" then from * (1 - sx) * def.size[1] / 2 else 0
	local shiftY = if def.grow == "up" then from * (1 - sy) * h / faceH / 2 else 0
	local thick = def.thick or 0.04
	local lift = depth + thick / 2 + (if def.slide then def.slide * (1 - grown) else 0)
	local turn = math.rad((def.turn or 0) + live.dturn)
	local lean = if def.hang then 0 else turn -- a drip is placed along the cut but hangs straight
	-- worked out in studs so a turned line stays straight on a face that is not square:
	-- along and off follow the cut's line, the growing end follows the mark's own lean
	local along = def.along or 0
	if def.alongTo then along += (def.alongTo - along) * span(u, t[2], t[3]) end
	local lineX, lineY = along * faceW, (def.off or 0) * faceW
	local ownX, ownY = shiftX * faceW, shiftY * faceH - (if def.hang then h / 2 else 0)
	cool(live, u)
	local line = if def.line then math.rad(def.line + live.dturn) else turn
	local spot = out * lift
		+ across * (x * faceW + lineX * math.cos(line) - lineY * math.sin(line) + ownX * math.cos(lean) - ownY * math.sin(lean))
		+ up * (y * faceH + lineX * math.sin(line) + lineY * math.cos(line) + ownX * math.sin(lean) + ownY * math.cos(lean))
	part.Transparency = alpha
	if def.disc then
		-- a cylinder's round faces look along its X axis, which is turned to point out of the surface
		local d = math.min(w * sx, h * sy)
		part.Size = Vector3.new(thick, d, d)
		place(live, CFrame.fromMatrix(spot, out, up))
		return
	elseif def.ball then
		local d = math.min(w * sx, h * sy)
		part.Size = Vector3.new(d, d, d)
	else
		part.Size = Vector3.new(w * sx, h * sy, thick)
	end
	if part:IsA("MeshPart") then
		-- a mesh in a left-handed frame is inside out: it lies along -across, its turn counted the other way
		place(live, CFrame.fromMatrix(spot, -across, up, out) * CFrame.Angles(0, 0, -lean))
		return
	end
	place(live, CFrame.fromMatrix(spot, across, up, out) * CFrame.Angles(0, 0, lean))
end

-- How far a worn mesh still stands out at `share` (-1 to 1) of its half width across, as a share of its depth.
local function bulge(share: number, round: number): number
	return math.max(0, 1 - math.abs(share) ^ round) ^ (1 / round)
end

-- How far a box reaches from its centre along a direction, both given in the host's space.
local function reach(rel: CFrame, size: Vector3, axis: Vector3): number
	return (math.abs(rel.XVector:Dot(axis)) * size.X + math.abs(rel.YVector:Dot(axis)) * size.Y + math.abs(rel.ZVector:Dot(axis)) * size.Z) / 2
end

-- How much of a mark lies over an opening in the armour (an eye slit, a collar), 0 to 1: a mark that would hang in it belongs on the skin behind.
local function bareShare(shape: ArmourSurface.Surface, axes: { Vector3 }, spot: Vector3, def: any, size: Vector3): number
	local half = (def.long or def.size[1] * math.abs(axes[2]:Dot(size)) * MEND.Drawn.Drawn) / 2 * MEND.Pieces.Overlaid.Smaller[#MEND.Pieces.Overlaid.Smaller]
	local turn = math.rad(def.turn or 0)
	local along, beside = axes[2] * math.cos(turn) + axes[3] * math.sin(turn), axes[3] * math.cos(turn) - axes[2] * math.sin(turn)
	local tall = math.max(half * (if def.piece then WoundPieces.tall(def.piece) else 1), MEND.Armour.OpenNear)
	half = math.max(half, MEND.Armour.OpenNear)
	local bare = 0
	for x = -2, 2 do
		for y = -1, 1 do
			local at = spot + along * (half * x / 2 * 0.9) + beside * (tall * y * 0.8)
			if not shape.at(at.X, at.Y) then bare += 1 end
		end
	end
	return bare / 15
end

-- What lies over a spot of a body part's face: the distance from the part's centre out to the top of the
-- armour there (nil when bare) and the piece itself. Pieces carrying InjuryLift say it themselves. A plain part
-- is its box. A mesh is curved: its box's top is only reached in the middle, so taking it everywhere stood marks
-- off the stone near a piece's edges. A mesh is taken as round about the limb's length (a sleeve, a cuirass, a
-- greave), its surface falling off across the face like a circle.
local function coverAt(host: BasePart, axes: { Vector3 }, def: any, pieces: { BasePart }?, vary: Vector3): (number?, BasePart?, ArmourSurface.Surface?, number?)
	if not pieces then return nil, nil, nil, nil end
	local out, across, up = axes[1], axes[2], axes[3]
	local size = host.Size
	local surface = math.abs(out:Dot(size)) / 2
	local spot = across * ((def.at[1] + vary.X) * math.abs(across:Dot(size))) + up * ((def.at[2] + vary.Y) * math.abs(up:Dot(size)))
	local best: number? = nil
	local over: BasePart? = nil
	local under: ArmourSurface.Surface? = nil
	local hidden: number? = nil -- on the skin in an opening: how much of the mark the armour round it covers
	local models: { [Instance]: ArmourSurface.Surface | false } = {} -- the meshes of one model share its surface
	-- a buckle or a stud under a long tear says nothing about what is torn: only pieces about as wide as the damage count, if there are any
	local least = if def.long then def.long * MEND.Pieces.CoverLeast else 0
	local wide = false
	for _, piece in pieces do
		if piece.Transparency < 1 then
			local rel = host.CFrame:ToObjectSpace(piece.CFrame)
			local offset = rel.Position - spot
			if math.abs(offset:Dot(across)) <= reach(rel, piece.Size, across) and math.abs(offset:Dot(up)) <= reach(rel, piece.Size, up) then
				local lift = piece:GetAttribute("InjuryLift")
				local top
				local shape: ArmourSurface.Surface? = nil
				local model = piece.Parent
				if out.Z < -0.5 and model and type(lift) ~= "number" then
					local known = models[model]
					if known == nil then
						known = ArmourSurface.of(piece, host) or false
						models[model] = known
					end
					shape = known or nil
				end
				if shape then
					-- its true height there; where the armour leaves the body bare nothing is torn
					local height = shape.at(spot.X, spot.Y)
					local bare = bareShare(shape, axes, spot, def, size)
					if not height or bare > MEND.Armour.OpenMost then
						hidden = math.max(hidden or 0, 1 - bare)
						continue
					end
					top = shape.lie(spot.X, spot.Y)
				elseif type(lift) == "number" then
					top = surface + lift
				elseif piece:IsA("MeshPart") then
					local side = offset:Dot(across) / math.max(reach(rel, piece.Size, across), 1e-3)
					top = rel.Position:Dot(out) + reach(rel, piece.Size, out) * bulge(side, if def.piece then MEND.Pieces.CurveRound else 2)
				else
					top = rel.Position:Dot(out) + reach(rel, piece.Size, out)
				end
				local fits = reach(rel, piece.Size, across) >= least
				if (shape or top > surface) and (not best or (fits and not wide) or (fits == wide and top > best)) then
					best = top
					over = piece
					wide = fits
					under = shape
				end
			end
		end
	end
	return if best then best + (if under then MEND.Armour.Close else MEND.Armour.Gap) else nil, over, under, hidden
end

-- The lower edge of the belt over a body part, as a share of its height; nil without one. Straps and buckles in the same slot are too narrow to count.
local function beltEdge(character: Model, host: BasePart): number?
	local low: number? = nil
	for _, modelName in MEND.Armour.Models do
		local model = character:FindFirstChild(modelName)
		for _, piece in if model then model:GetDescendants() else {} do
			if piece:IsA("BasePart") and piece:GetAttribute("ArmorSlot") == WRAP.Belt and piece:GetAttribute("BodyPart") == host.Name and piece.Transparency < 1 then
				local rel = host.CFrame:ToObjectSpace(piece.CFrame)
				if reach(rel, piece.Size, Vector3.xAxis) * 2 >= host.Size.X * WRAP.BeltLeast then
					low = math.min(low or 1, (rel.Position.Y - reach(rel, piece.Size, Vector3.yAxis)) / host.Size.Y)
				end
			end
		end
	end
	return low
end

-- One stretch of the way round the trunk at height `y` (studs from the part's middle): its two ends, just off what is worn there or off
-- the body, whose waist it follows. nil when a neighbour covers it, which is so on a straight front.
local function wrapEnds(host: BasePart, def: any, pieces: { BasePart }?, y: number): { Vector3 }?
	local half = host.Size / 2
	local lift = MEND.Pieces.Lift
	local share = y / host.Size.Y
	local function off(face: string): (number, boolean)
		local axes = FACES[face]
		local cover = nil
		for _, x in if face == "Front" then WRAP.Look else WRAP.Middle do -- the highest point the band goes over
			local there = coverAt(host, axes, { at = { x, share } }, pieces, Vector3.zero)
			if there and (not cover or there > cover) then cover = there end
		end
		return cover or (math.abs(axes[1]:Dot(half)) + lift), cover ~= nil
	end
	local front, worn = off("Front")
	local left, right = off("Left"), off("Right")
	local slope = math.tan(math.rad(def.turn or 0))
	local function depth(x: number): number -- of the front at x
		return if worn then front else front - sunkAt(host, Vector3.new(0, 0, -1), Vector3.new(math.clamp(x, -half.X, half.X), y, 0))
	end
	local function width(side: number, z: number): number -- of a side at z
		local wide = if side < 0 then left else right
		return if worn then wide else wide - sunkAt(host, Vector3.new(side, 0, 0), Vector3.new(0, y, math.clamp(z, -half.Z, half.Z)))
	end
	local function onFront(x: number): Vector3
		return Vector3.new(x, y + x * slope, -depth(x))
	end
	local function onSide(side: number, back: number): Vector3
		local corner = width(side, -half.Z)
		local z = -depth(side * corner) + back
		local x = side * width(side, z)
		return Vector3.new(x, y + side * corner * slope, z)
	end
	local function stretch(a: Vector3, b: Vector3): { Vector3 } -- a band's thickness longer at both ends, so that they close at the corners
		local more = (b - a).Unit * def.thick
		return { a - more, b + more }
	end
	local inner = half.X * WRAP.Inner
	local straight = math.abs(depth(half.X) - depth(0)) < 0.02 and math.abs(depth(-half.X) - depth(0)) < 0.02
	local n = def.wrap
	if n == 1 then return stretch(onSide(-1, WRAP.Round), onSide(-1, WRAP.Round / 2)) end
	if n == 2 then return stretch(onSide(-1, WRAP.Round / 2), onSide(-1, 0)) end
	if n == 6 then return stretch(onSide(1, 0), onSide(1, WRAP.Round / 2)) end
	if n == 7 then return stretch(onSide(1, WRAP.Round / 2), onSide(1, WRAP.Round)) end
	if straight then return if n == 4 then stretch(onSide(-1, 0), onSide(1, 0)) else nil end
	if n == 3 then return stretch(onSide(-1, 0), onFront(-inner)) end
	if n == 5 then return stretch(onFront(inner), onSide(1, 0)) end
	return stretch(onFront(-inner), onFront(inner))
end

-- What colour a worn piece shows: painted meshes say it themselves, for their own Color only tints the painting.
local function pieceColor(piece: BasePart): Color3
	local told = piece:GetAttribute("ArmorColor")
	return if typeof(told) == "Color3" then told:Lerp(Color3.new(0, 0, 0), MEND.Pieces.DrawnShade) else piece.Color
end

-- What is torn at a spot (studs from the host's middle) and its colour there: a known surface tells it for that very spot, else the item does.
local function wornAt(piece: BasePart, under: ArmourSurface.Surface?, spot: Vector3): (string, Color3)
	local style = materialOf(piece)
	if under then
		local kind, seen = under.skin(spot.X, spot.Y)
		if kind then
			local shown = seen or pieceColor(piece)
			local grey = 0.299 * shown.R + 0.587 * shown.G + 0.114 * shown.B
			-- torn red cloth reads as open flesh: its frayed edge shows the grey padding instead. Bare metal has next to no colour of its own.
			local rule = MEND.Pieces.Spot
			local red = shown.R - math.max(shown.G, shown.B) - math.max(shown.G - shown.B, 0) -- brown leather is red too, but its green stands well over its blue
			local pale = if kind == "metal" then rule.Metal elseif red > rule.Red then rule.Padding else 0
			local toward = if kind == "metal" then Color3.new(grey, grey, grey) else rule.Pad
			return if kind == "metal" then "plate" elseif style == "leather" then "leather" else "cloth", shown:Lerp(toward, pale)
		end
	end
	return style, pieceColor(piece)
end

-- Where a mark lies on its body part, from the part's middle.
local function spotOf(host: BasePart, axes: { Vector3 }, def: any, vary: Vector3): Vector3
	return axes[2] * ((def.at[1] + vary.X) * math.abs(axes[2]:Dot(host.Size))) + axes[3] * ((def.at[2] + vary.Y) * math.abs(axes[3]:Dot(host.Size)))
end

-- The colour of the drawn garment over a body part (Shirt or Pants tint), or nil where the part is bare.
local function clothOver(character: Model, host: BasePart): Color3?
	for class, names in MEND.Clothing :: { [string]: any } do
		if class ~= "Names" and type(names) == "table" then
			for _, name in names do
				if string.find(host.Name, name, 1, true) then
					-- the game's own drawn garment first: a character can also carry the player's Roblox shirt, unseen
					local own = MEND.Clothing.Names[class]
					local garment = (own and character:FindFirstChild(own)) or character:FindFirstChildOfClass(class)
					if garment and (garment:IsA("Shirt") or garment:IsA("Pants")) then return garment.Color3 end
					return nil
				end
			end
		end
	end
	return nil
end

-- The shift (across, up) and turn that set one injury apart from the next, from its seed.
local function varyOf(regionId: string, seed: number?): Vector3
	local rule = MEND.Vary
	if not seed or rule.Fixed[regionId] then return Vector3.zero end
	local random = Random.new(seed)
	return Vector3.new(random:NextNumber(-rule.Shift, rule.Shift), random:NextNumber(-rule.Shift, rule.Shift), random:NextNumber(-rule.Turn, rule.Turn))
end

-- How long a mark is, in studs: a drawing is as wide as its cell is filled.
local function longOf(host: BasePart, axes: { Vector3 }, def: any): number
	return def.long or def.size[1] * math.abs(axes[2]:Dot(host.Size)) * MEND.Drawn.Drawn
end

-- How much of a tear's length has something else lying on the piece it is in, 0 to 1. Pieces are read as the boxes they are, turned as they are.
local function overlaid(host: BasePart, axes: { Vector3 }, def: any, pieces: { BasePart }, over: { BasePart }, vary: Vector3, share: number?): number
	local top, torn, under = coverAt(host, axes, def, pieces, vary)
	if not top or not torn then return 0 end
	local out, across, up = axes[1], axes[2], axes[3]
	local spot = spotOf(host, axes, def, vary)
	local long = longOf(host, axes, def) * (share or 1)
	local turn = math.rad((def.turn or 0) + vary.Z)
	local along = across * math.cos(turn) + up * math.sin(turn)
	local rule = MEND.Pieces.Overlaid
	local hits, uneven = 0, 0
	if under then
		-- ledges, folds, gems and gaps under the mark count too, over all of it: it lies best where the armour is nearest to one plane
		local beside = up * math.cos(turn) - across * math.sin(turn)
		local gap, tall = long / 2 / rule.Steps, (if def.piece then WoundPieces.tall(def.piece) else 1) * long / 2
		local rows = if tall > rule.Tall then 2 else 1 -- a wide mark is looked at in five rows, a narrow one in three
		local kind, colour = under.skin(spot.X, spot.Y)
		local count = (rows * 2 + 1) * (rule.Steps * 2 + 1)
		local heights: { number } = table.create(count)
		local sum, leanX, leanY, squareX, squareY = 0, 0, 0, 0, 0
		for row = -rows, rows do
			for step = -rule.Steps, rule.Steps do
				local at = spot + along * (step * gap) + beside * (row / rows * tall)
				local height = under.near(at.X, at.Y)
				table.insert(heights, height)
				sum += height
				leanX += height * step
				leanY += height * row
				squareX += step * step
				squareY += row * row
				if not under.at(at.X, at.Y) then hits += rule.Bare / (rows * 2 + 1) end
				-- a buckle, a gem, a strap or another cloth: made of something else than what is torn
				local other, seen = under.skin(at.X, at.Y)
				if other ~= kind then
					hits += rule.Other / (rows * 2 + 1)
				elseif colour and seen then
					hits += rule.Other * math.clamp((math.abs(colour.R - seen.R) + math.abs(colour.G - seen.G) + math.abs(colour.B - seen.B)) / rule.Unlike - 0.5, 0, 1) / (rows * 2 + 1)
				end
			end
		end
		local index, squares, most = 0, 0, 0
		for row = -rows, rows do
			for step = -rule.Steps, rule.Steps do
				index += 1
				local off = heights[index] - sum / count - leanX / squareX * step - leanY / squareY * row
				squares += off * off
				most = math.max(most, math.abs(off))
			end
		end
		uneven = math.sqrt(squares / count) * rule.Rough + most * rule.Proud
	end
	for step = -rule.Steps, rule.Steps do
		local at = spot + along * (step / rule.Steps * long / 2)
		for _, piece in over do
			if piece == torn or piece.Transparency >= 1 or (under and piece.Parent == torn.Parent) then continue end -- a known surface has all of its model in it
			local rel = host.CFrame:ToObjectSpace(piece.CFrame)
			if rel.Position:Dot(out) + reach(rel, piece.Size, out) < top - rule.Under then continue end -- it lies below what is torn
			-- straight through the piece's own middle, so that only its outline counts and not its height
			local inside = rel:PointToObjectSpace(at + out * (rel.Position - at):Dot(out))
			if math.abs(inside.X) <= piece.Size.X / 2 and math.abs(inside.Y) <= piece.Size.Y / 2 and math.abs(inside.Z) <= piece.Size.Z / 2 then
				hits += 1
				break
			end
		end
	end
	return hits / (rule.Steps * 2 + 1) + uneven
end

-- Where each held injury was put, so that it is healed on the same spot although hoods and straps have moved since. Goes with the character.
-- lines: where its torn pieces lie while they are on the body, for the region beside it.
type Line = { middle: Vector3, along: Vector3, wide: number }
local settled: { [Model]: { [string]: { seed: number?, shift: Vector3, lines: { Line }? } } } = setmetatable({}, { __mode = "k" }) :: any

-- The torn pieces of an injury as thick lines, seen from the front or back of the character. Only for regions that lie against another (SpellData: Beside).
local function linesOf(character: Model, regionId: string, recipe: any, vary: Vector3): { Line }?
	local root = character:FindFirstChild("HumanoidRootPart")
	if not MEND.Pieces.Beside[regionId] or not root or not root:IsA("BasePart") then return nil end
	local names = LimbData.Parts[regionId]
	local lines: { Line } = {}
	for _, def in recipe.Marks do
		local host = character:FindFirstChild(def.host or names[math.min(def.part or 1, #names)])
		local axes = FACES[def.face]
		if not def.piece or not axes or not host or not host:IsA("BasePart") then continue end
		local turn = math.rad((def.turn or 0) + vary.Z)
		local rel = root.CFrame:ToObjectSpace(host.CFrame)
		local half = longOf(host, axes, def) / 2
		table.insert(lines, { middle = rel * (spotOf(host, axes, def, vary) + axes[1] * (math.abs(axes[1]:Dot(host.Size)) / 2)),
			along = rel:VectorToWorldSpace(axes[2] * math.cos(turn) + axes[3] * math.sin(turn)) * half, wide = WoundPieces.tall(def.piece) * half })
	end
	return lines
end

-- How much of one injury lies over the one beside it, 0 to 1.
local function crossing(mine: { Line }, theirs: { Line }): number
	local most = 0
	for _, a in mine do
		for _, b in theirs do
			if a.middle.Z * b.middle.Z < 0 then continue end -- one in front, one behind
			local over = 0
			for step = -2, 2 do
				local at = a.middle + a.along * (step / 2)
				local long = b.along.Magnitude
				local t = math.clamp((at - b.middle):Dot(b.along) / math.max(long * long, 1e-6), -1, 1)
				local off = (at - b.middle - b.along * t) * Vector3.new(1, 1, 0)
				if off.Magnitude < a.wide + b.wide then over += 1 / 5 end
			end
			most = math.max(most, over)
		end
	end
	return most
end

-- The shift that takes an injury off straps and buckles and out from under other layers (SpellData: Clear); its own when nothing is in the way.
local function clearOf(character: Model, regionId: string, recipe: any, armour: { [string]: { BasePart } }, vary: Vector3): Vector3
	local places = MEND.Clear[groupOf(regionId)]
	local names = LimbData.Parts[regionId]
	if not places or not names or not WoundPieces.ready() then return vary end
	local best, least = vary, math.huge
	local smallest = MEND.Pieces.Overlaid.Smaller[#MEND.Pieces.Overlaid.Smaller] -- as small as it can be made there
	local all: { [string]: { BasePart } } = {}
	for hostName, hanging in MEND.Pieces.Overlaid.Hang do
		if armour[hostName] and armour[hanging] then all[hostName] = table.move(armour[hanging], 1, #armour[hanging], #armour[hostName] + 1, table.clone(armour[hostName])) end
	end
	local beside = MEND.Pieces.Beside[regionId]
	local near = beside and settled[character] and settled[character][beside]
	local theirs = near and near.lines
	for index, place in places do
		local moved = vary + Vector3.new(place[1], place[2], 0)
		local most = 0
		if theirs then most = crossing(linesOf(character, regionId, recipe, moved) or {}, theirs) * MEND.Pieces.Overlaid.Cross end
		for _, def in recipe.Marks do
			local hostName = def.host or names[math.min(def.part or 1, #names)]
			local pieces, axes = armour[hostName], FACES[def.face]
			local host = character:FindFirstChild(hostName)
			if def.wear and (def.piece or (def.draw and not def.flat)) and pieces and axes and host and host:IsA("BasePart") then
				local _, torn, under, hidden = coverAt(host, axes, def, pieces, moved)
				-- skin that shows beside armour: good if all of the mark is seen, bad if it would vanish under an edge
				if not torn and hidden then most = math.max(most, MEND.Pieces.Overlaid.Skin + hidden * MEND.Pieces.Overlaid.Hidden) end
				if torn and wornAt(torn, under, spotOf(host, axes, def, moved)) == def.wear then most = math.max(most, overlaid(host, axes, def, pieces, all[hostName] or pieces, moved, smallest)) end
			end
		end
		if most == 0 and index == 1 then return moved end
		most += (index - 1) * MEND.Pieces.Overlaid.Away -- all else equal it stays where it was struck
		if most < least then best, least = moved, most end
	end
	return best
end

local wetBodies: { [Model]: string? } = setmetatable({}, { __mode = "k" }) :: any -- see Fx.setWet

local function settle(character: Model, regionId: string, seed: number?, shift: Vector3, lines: { Line }?)
	local list = settled[character] or {}
	settled[character] = list
	list[regionId] = { seed = seed, shift = shift, lines = lines }
end

local function settledShift(character: Model, regionId: string, seed: number?): Vector3?
	local was = settled[character] and settled[character][regionId]
	return if was and seed and was.seed == seed then was.shift else nil
end

-- severity: a number (1 bruised .. 5 battered, the old looks) or an anatomical key "<cause><tier>" (cut1 .. blunt3)
local function recipeFor(regionId: string, severity: number | string): any
	local key = groupOf(regionId)
	if type(severity) == "string" then
		local group = MEND.Anatomy and MEND.Anatomy[key]
		-- what claws and teeth leave needs meshes of its own: a cut or stab until they are in the place
		local cause = string.sub(severity, 1, -2)
		if MEND.Creature[cause] and not WoundPieces.ready("Creature") then severity = MEND.Creature[cause] .. string.sub(severity, -1) end
		return group and group[severity]
	end
	local set = MEND[SEVERITY[severity] or ""]
	return set and set[key]
end

-- How far the surface falls away beside the middle of a mark, in the frame seat() gives: x along -across (a piece's own right), y up.
local function curveUnder(live: LiveMark, piece: BasePart?, under: ArmourSurface.Surface?): Curve
	local host, axes, def, cover = live.host, live.axes, live.def, live.cover
	local size = (live.measure or host).Size
	local middle = axes[2] * ((def.at[1] + live.dx) * math.abs(axes[2]:Dot(size))) + axes[3] * ((def.at[2] + live.dy) * math.abs(axes[3]:Dot(size)))
	if under then
		-- the armour's own shape
		local top = under.lie(middle.X, middle.Y)
		return function(x: number, y: number): number
			local at = middle - axes[2] * x + axes[3] * y
			return top - under.lie(at.X, at.Y)
		end
	elseif cover and piece and piece:IsA("MeshPart") then
		-- a curved piece falls away to the sides (the same curve coverAt reads): the damage follows it down
		local rel = host.CFrame:ToObjectSpace(piece.CFrame)
		local wide, deep = math.max(reach(rel, piece.Size, axes[2]), 1e-3), reach(rel, piece.Size, axes[1])
		local x0 = middle:Dot(axes[2]) - rel.Position:Dot(axes[2])
		local round = if def.piece then MEND.Pieces.CurveRound else 2 -- as coverAt has it
		local function top(x: number): number
			return deep * bulge(math.clamp(x / wide, -MEND.Pieces.CurveMost, MEND.Pieces.CurveMost), round)
		end
		return function(x: number): number
			return top(x0) - top(x0 - x)
		end
	elseif cover then
		return function(): number
			return 0
		end
	elseif MEND.Round[host.Name] and math.abs(axes[1].Y) < 0.5 then
		-- round about its height, as seat() reads it: what lies beside the middle lies further back
		local radius = math.abs(axes[1]:Dot(size)) / 2 * MEND.Round[host.Name]
		return function(x: number): number
			return radius - math.sqrt(math.max(0, radius * radius - x * x))
		end
	end
	-- the bare body itself may fall away under a long mark
	local deep = sunkAt(host, axes[1], middle)
	return function(x: number, y: number): number
		return sunkAt(host, axes[1], middle - axes[2] * x + axes[3] * y) - deep
	end
end

-- Lays a drawing on the surface under it: one card where that is flat, else tiles that share their edges, each showing its own slice.
local function layCard(live: LiveMark, curve: Curve)
	local def = live.def
	local rule = MEND.Drawn
	local w = def.size[1] * math.abs(live.axes[2]:Dot((live.measure or live.host).Size)) * (live.zoom or 1) * (live.share or 1)
	local spot, across, up, out = seat(live, 0)
	local lift = rule.Lift + rule.Layer * (def.layer or 0)
	local turn = math.rad((def.turn or 0) + live.dturn)
	if def.hang then
		-- a run of blood hangs straight down from the spot, whatever the wound's turn (its image runs from the top edge)
		spot -= up * (w / 2)
		turn = 0
	end
	local function point(u: number, v: number): Vector3 -- on the surface, u and v along the card's own sides
		local x, y = u * math.cos(turn) - v * math.sin(turn), u * math.sin(turn) + v * math.cos(turn)
		return spot + across * x + up * y - out * curve(-x, y)
	end
	local half = w / 2 * (if live.zoom then 1 else rule.Drawn) -- an old drawing fills only the middle of its cell
	local bentU, bentV = 0, 0
	for step = -2, 2 do
		bentU = math.max(bentU, math.abs(curve(-half * step / 2 * math.cos(turn), half * step / 2 * math.sin(turn))))
		bentV = math.max(bentV, math.abs(curve(half * step / 2 * math.sin(turn), half * step / 2 * math.cos(turn))))
	end
	-- a card cut in n lies n * n times as close to a round surface: as few cuts as it takes
	local quality = level()
	local count = math.clamp(math.ceil(math.sqrt(bentU / rule.Bend)), 1, rule.Strips[quality] or 1)
	local rows = math.clamp(math.ceil(math.sqrt(bentV / rule.Bend)), 1, rule.Rows[quality] or 1)
	local strips = live.strips :: { Strip }
	-- neighbours share their corners, already lifted off the surface, or a gap would open between two tiles on a round one
	local corners: { { Vector3 } } = {}
	for index = 0, count do
		corners[index] = {}
		for row = 0, rows do
			local u, v = (index / count - 0.5) * w, (row / rows - 0.5) * w
			local step = w * 0.05
			local normal = (point(u + step, v) - point(u - step, v)):Cross(point(u, v + step) - point(u, v - step)).Unit
			corners[index][row] = point(u, v) + (if normal:Dot(out) < 0 then -normal else normal) * lift
		end
	end
	for index = 1, count do
		for row = 1, rows do
			local u0, u1, v0, v1 = ((index - 1) / count - 0.5) * w, (index / count - 0.5) * w, ((row - 1) / rows - 0.5) * w, (row / rows - 0.5) * w
			local a, b, c, d = corners[index - 1][row - 1], corners[index][row - 1], corners[index - 1][row], corners[index][row]
			local right, top = ((b - a) + (d - c)).Unit, ((c - a) + (d - b)).Unit
			local normal = right:Cross(top).Unit
			if normal:Dot(out) < 0 then normal = -normal end
			top = normal:Cross(right).Unit
			if top:Dot(up * math.cos(turn) - across * math.sin(turn)) < 0 then top = -top end
			local middle = (a + b + c + d) / 4
			-- high enough that the armour does not come through between its corners
			local proud = 0
			for x = 1, 3 do
				for y = 1, 3 do proud = math.max(proud, (point(u0 + (u1 - u0) * x / 4, v0 + (v1 - v0) * y / 4) - middle):Dot(normal) + lift / 2) end
			end
			middle += normal * (math.min(proud, rule.MostProud) - rule.Thick / 2)
			local part = live.part
			if #strips > 0 then
				part = cardPool:take() :: Part
				part.Parent = live.part.Parent
				for _, stage in CARD_STAGES do
					local own, first = part:FindFirstChild(stage) :: Texture, live.part:FindFirstChild(stage) :: Texture
					own.Texture, own.Color3, own.Transparency = first.Texture, first.Color3, 1
					own:SetAttribute("Col", first:GetAttribute("Col"))
					own:SetAttribute("Row", first:GetAttribute("Row"))
				end
			end
			table.insert(strips, { part = part, rel = CFrame.fromMatrix(middle, right, top, -normal), wide = ((b - a).Magnitude + (d - c).Magnitude) / 2,
				tall = ((c - a).Magnitude + (d - b).Magnitude) / 2, index = index, count = count, row = row, rows = rows })
		end
	end
	live.cardW = nil
end

-- Where even the best spot is uneven the damage is smaller, so that it ends beside a buckle or a ledge instead of crossing it.
local function shareOf(host: BasePart, axes: { Vector3 }, def: any, pieces: { BasePart }, vary: Vector3): number
	local rule = MEND.Pieces.Overlaid
	local share = 1
	for _, smaller in rule.Smaller do
		if overlaid(host, axes, def, pieces, pieces, vary, share) <= rule.Enough then break end
		share = smaller
	end
	return share
end

-- Takes a block from the pool and dresses it as this mark on this character, or nil when its part is missing.
-- healing: the piece will be sewn shut now, so it takes its thread with it (WoundPieces).
local function makeMark(character: Model, regionId: string, def: any, armour: { [string]: { BasePart } }, vary: Vector3, healing: boolean): LiveMark?
	-- the flat drawings that pieces with real depth replace, and the pieces themselves while their meshes are not in the place
	local built = WoundPieces.ready() and (def.piece == nil or WoundPieces.has(def.piece))
	if (def.flat and built) or (def.piece and not built) or (def.healing and not healing) then return nil end
	local names = LimbData.Parts[regionId]
	local side = LimbData.Side[regionId] or 0
	local hostName = def.host or names[math.min(def.part or 1, #names)]
	-- a body part can be stood in for by a shell that is what you actually see (the races' drawn head)
	local shell = MEND.Shells[hostName]
	local host = (shell and character:FindFirstChild(shell, true)) or character:FindFirstChild(hostName)
	-- a shell's own Size is not what is seen (the races' head shell is a 2 x 1 x 1 part with a mesh, measured in Play): marks are laid out by the size of the part it stands in for
	local stoodFor = character:FindFirstChild(hostName)
	local measure: BasePart? = if host and host.Name == shell and stoodFor and stoodFor:IsA("BasePart") then stoodFor else nil
	local face = def.face
	if face == "Outer" then face = if side < 0 then "Left" elseif side > 0 then "Right" else "Front" end
	local axes = FACES[face]
	if not host or not host:IsA("BasePart") or not axes then return nil end
	if def.still then
		vary = Vector3.zero
		local edge = if def.belt then beltEdge(character, host) else nil
		if edge and edge > WRAP.Room - 0.5 then
			local place = def.belt
			if (edge + 0.5) * host.Size.Y < WRAP.Pair then -- room for one band only: the first, in the middle
				if place > 0.5 then return nil end
				place = 0.5
			end
			vary = Vector3.new(0, edge - (edge + 0.5) * place - def.at[2], 0)
		end
	end
	local ends = if def.wrap then wrapEnds(host, def, armour[hostName], (def.at[2] + vary.Y) * host.Size.Y) else nil
	if def.wrap and not ends then return nil end
	local pieces = armour[hostName]
	local cover, piece, under = coverAt(host, axes, def, pieces, vary)
	if def.still and not def.wrap and not cover then
		-- the wedge lies on the band, so as deep as the body is there
		cover = math.abs(axes[1]:Dot(host.Size)) / 2 - sunkAt(host, axes[1], Vector3.new(0, (def.at[2] + vary.Y) * host.Size.Y, 0))
	end
	local made: string?, shown: Color3 = nil, host.Color
	if piece then
		made, shown = wornAt(piece, under, spotOf(host, axes, def, vary))
	end
	local hard = piece ~= nil and (if under then made == "plate" else pieceLook(piece) == "plate")
	-- soft armour tears like cloth, in its own colour; else the drawn garment, if any
	local cloth = if hard then nil elseif piece then (if under then shown else piece.Color) else clothOver(character, host)
	-- anatomical marks: what covers the spot decides which drawings show (SpellData: anatomy)
	local garment = if piece then nil else clothOver(character, host)
	if def.wear and def.wear ~= (if piece then made elseif garment then "cloth" else nil) then return nil end
	if def.on == "bare" and (piece or garment) then return nil end
	if def.on == "open" and piece then return nil end
	if def.on == "plate" and not hard then return nil end
	if (def.on == "skin" or def.on == "flesh") and hard then return nil end
	if def.on == "cloth" and not cloth then return nil end
	-- drawn marks need their images; the block marks they replace stand in until those are uploaded
	local ready = drawnReady()
	if def.draw and not ready then return nil end
	if def.blocks and ready then return nil end
	if def.piece then
		local live: LiveMark = { part = nil :: any, host = host, axes = axes, def = def, alpha = 0, shade = host.Color, cover = cover, measure = measure, dx = vary.X, dy = vary.Y, dturn = vary.Z }
		-- seat's axes are left-handed (across x up points into the body). A mesh in such a frame is inside out, so a piece
		-- lies along -across, and its turn is counted the other way to lie as the drawn marks do.
		local rule = MEND.Pieces
		local over = rule.Flip[regionId] and rule.Kinds[def.piece].Edge and not rule.Kinds[def.piece].Flap
		local turn = -((def.turn or 0) + live.dturn) + (if over then 180 else 0)
		local share = if under and piece and pieces then shareOf(host, axes, def, pieces, vary) else 1
		local curve = curveUnder(live, piece, under)
		local wound = WoundPieces.new({ kind = def.piece, length = def.long * share, host = host, parent = fxFolder(),
			tint = if garment then garment:Lerp(Color3.new(0, 0, 0), MEND.Pieces.DrawnShade) elseif piece then shown else host.Color, skin = host.Color,
			inside = if under and piece then shown:Lerp(MEND.Pieces.Spot.Dark, MEND.Pieces.Spot.Inside) else nil,
			quality = level(), turn = turn, healing = healing, curve = curve, wet = wetBodies[character] })
		local spot, across, top, out = seat(live, MEND.Pieces.Lift)
		wound.place(CFrame.fromMatrix(spot, -across, top, out) * CFrame.Angles(0, 0, math.rad(turn)))
		wound.draw(nil)
		live.wound = wound
		return live
	end
	if def.draw then
		local card = cardPool:take() :: Part
		card.Parent = fxFolder()
		local tint = Color3.new(1, 1, 1)
		local _, _, _, better = imageOf(def, if def.single then nil else "Fresh")
		if def.tint == "cloth" and cloth then
			tint = cloth
		elseif def.tint == "piece" and piece then
			tint = piece.Color:Lerp(Color3.new(1, 1, 1), MEND.Armour.BurrLighten)
		elseif def.tint == "worn" and piece and better then
			tint = shown:Lerp(Color3.new(1, 1, 1), MEND.Armour.BurrLighten) -- its lights are the beaten metal itself, as bright as a torn edge
		elseif def.tint == "worn" and piece then
			local own, cool = shown:Lerp(Color3.new(1, 1, 1), MEND.Armour.WornLighten), MEND.Armour.WornCool
			tint = Color3.new(own.R * cool.R, own.G * cool.G, own.B * cool.B)
		elseif def.tint == "worn" and garment then
			-- a tear in cloth shows the dark layer under it: the garment's own colour darkened, never lightened
			tint = garment:Lerp(MEND.Clothing.Shadow, MEND.Clothing.Darken)
			-- pale cloth stays tan after that: pull it further until the inside reads as shadow
			local light = 0.299 * tint.R + 0.587 * tint.G + 0.114 * tint.B
			if light > MEND.Clothing.TearMax then tint = tint:Lerp(MEND.Clothing.Shadow, 1 - MEND.Clothing.TearMax / light) end
		elseif def.tint == nil and not piece then
			-- skin marks are tinted toward the house grey-plum. The drawing lies over the skin, it does not multiply it, so on
			-- dark skin the tint goes down with the skin, squared: a fixed one was a pale patch on the darkest faces (seen in Play)
			local skin, dark = host.Color, MEND.Drawn.DarkSkin
			local light = 0.299 * skin.R + 0.587 * skin.G + 0.114 * skin.B
			-- the better drawings are violet through and through, so they may stay that on dark skin
			tint = if light >= dark.Below then MEND.Drawn.SkinTint
				elseif better then Color3.new(0, 0, 0):Lerp(dark.Better, light / dark.Below)
				else Color3.new(0, 0, 0):Lerp(dark.Tint, (light / dark.Below) ^ 2)
		end
		local size: number? = nil
		for _, stage in CARD_STAGES do
			local decal = card:FindFirstChild(stage) :: Decal
			decal.Transparency = 1
			if size and stage == "Healed" then break end -- a better drawing has none
			local image, col, row, zoom = imageOf(def, if def.single then nil else stage)
			size = zoom
			decal.Texture = image or ""
			decal:SetAttribute("Col", col)
			decal:SetAttribute("Row", row)
			decal.Color3 = tint
			if def.single then break end
		end
		local live: LiveMark = { part = card, host = host, axes = axes, def = def, alpha = 0, shade = tint, shadeTo = nil, cover = cover, measure = measure,
			dx = vary.X, dy = vary.Y, dturn = vary.Z, strips = {}, zoom = size, share = if under and piece and pieces and def.wear then shareOf(host, axes, def, pieces, vary) else 1 }
		layCard(live, curveUnder(live, piece, under))
		return live
	end
	local shade: Color3
	if def.shade == "Cloth" and cloth then
		shade = cloth:Lerp(MEND.Clothing.Shadow, MEND.Clothing.Darken)
	elseif def.shade == "Burr" and piece then
		shade = piece.Color:Lerp(Color3.new(1, 1, 1), MEND.Armour.BurrLighten)
	else
		shade = shadeOf(def.shade, host)
	end
	local mesh = def.mesh ~= nil and LimbMend.ready()
	local part = if mesh then LimbMend.loose(def.mesh) :: any else takeLayer(shade)
	if mesh then
		part.Color = shade
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = fxFolder()
	end
	if def.neon then part.Material = Enum.Material.Neon end
	if def.ball then part.Shape = Enum.PartType.Ball elseif def.disc then part.Shape = Enum.PartType.Cylinder end
	return { part = part, host = host, axes = axes, def = def, alpha = def.alpha or 0, shade = shade,
		shadeTo = if def.shadeTo then shadeOf(def.shadeTo, host) else nil, cover = cover, measure = measure, dx = vary.X, dy = vary.Y, dturn = vary.Z, ends = ends }
end

-- A few motes of light rise from a part as its injury closes (quality 2 and up).
local function mendMotes(host: BasePart, quality: number)
	local count = MEND.Motes[quality] or 0
	if count <= 0 then return end
	local kit = takeKit({ Color = MEND.Shades.Glow, Accent = MEND.Shades.Stitch }, math.max(host.Size.X, host.Size.Z))
	kit.CFrame = host.CFrame
	local burst = kit:FindFirstChild("Burst") :: ParticleEmitter
	burst.Lifetime = NumberRange.new(0.5, 0.9)
	burst.Speed = NumberRange.new(0.6, 1.4)
	burst.Acceleration = Vector3.new(0, 3, 0)
	burst.Size = NumberSequence.new(0.12, 0)
	burst:Emit(count)
	task.delay(1, function()
		kitPool:give(kit)
	end)
end

-- One region mends an injury that was not a lost limb. severity: 1 bruised, 2 wounded, 3 broken (head, eyes, trunk),
-- or an anatomical key such as "cut2" (see recipeFor).
-- from: the share of the recipe already past, for marks that were being held on the body (see Fx.hold).
-- seed: the same number the marks were held with, so they close where they sat.
-- taking: takes away the marks that were held (Fx.hold). It is called in the moment the closing ones stand in their place, or when nothing plays.
-- Returns the seconds until it is over, or nil when nothing is played.
function Fx.mend(character: Model, regionId: string, severity: number | string, delay: number?, from: number?, seed: number?, taking: (() -> ())?): number?
	local root = rootOf(character)
	local recipe = recipeFor(regionId, severity)
	if not LimbData.Parts[regionId] or not root or not recipe or tooFar(root.Position) then
		if taking then taking() end
		return nil
	end
	local quality = level()
	local wait = (delay or 0) - (from or 0) * recipe.Time
	local t0 = os.clock() + wait
	local live: { LiveMark } = {}
	local shown = false
	local held = from or 0
	local late = 0 -- seconds it had to wait for its turn in BuildQueue
	local unasked: (() -> ())? = nil

	-- Marks that were worn wait for the strands of a Mend, so the stitches appear as the strands arrive. The release and
	-- the healed limbs reach this client in either order, so this is asked every frame.
	local function awaitStrands(now: number)
		local land = landing[character]
		if not from or not land or now > land then return end
		t0 = land - MEND.CloseAt * recipe.Time + late
	end

	-- Stitches laid by a sigil wear the spell's colour as the strands arrive, then cool to the one its layout names.
	local settled = false
	local function tintMarks(now: number)
		local land = landing[character]
		if settled or not from or not land or now < land or now > land + recipe.Time then return end
		local tint, done = SigilFX.woundTint(landed[character], now - land)
		settled = done
		for _, mark in live do
			if mark.strips and not mark.def.single then
				for _, strip in mark.strips do (strip.part:FindFirstChild("Closing") :: Texture).Color3 = tint end
			end
		end
	end

	-- The thread of a wound a spell closes glows in the spell's light.
	local lightened = false
	local function lightThread(now: number)
		local land = landing[character]
		if lightened or not land or now > land + recipe.Time then return end
		local shine, cool = SigilFX.threadColours(landed[character])
		if not shine or not cool then return end
		lightened = true
		for _, mark in live do
			if mark.wound then mark.wound.light(shine, cool) end
		end
	end

	local function show()
		shown = true
		local armour = armourOf(character)
		local vary = settledShift(character, regionId, seed) or clearOf(character, regionId, recipe, armour, varyOf(regionId, seed))
		for _, def in recipe.Marks do
			if (def.min or 0) <= quality and marksAlive < MEND.MaxMarks then
				local mark = makeMark(character, regionId, def, armour, vary, true)
				if mark then
					marksAlive += 1
					if not mark.wound then attach(mark) end
					followHiding(mark)
					table.insert(live, mark)
				end
			end
		end
		if live[1] then mendMotes(live[1].host, quality) end
		if taking then taking() end
	end

	local function draw(u: number)
		for _, mark in live do
			if mark.wound then drawWound(mark, u, recipe.Time) else drawMark(mark, u) end
		end
	end

	local asked = 0
	local function build()
		late = os.clock() - asked
		if late < 0.05 then late = 0 end -- its turn came at once
		t0 += late
		show()
		draw(held)
	end

	run({
		update = function(now: number): boolean
			if not character.Parent then return false end
			awaitStrands(now)
			local u = math.max((now - t0) / recipe.Time, held)
			if now < t0 and held == 0 then return true end
			if not shown then
				if not unasked then
					asked = now
					unasked = BuildQueue.add(eyeDistance(root.Position), build)
				end
				return now - asked < recipe.Time -- its turn never came, or it could not be made
			end
			if u >= 1 then return false end
			lightThread(now)
			draw(u)
			tintMarks(now)
			return true
		end,
		cleanup = function()
			if unasked then unasked() end
			if taking then taking() end
			for _, mark in live do
				dropMark(mark)
			end
			marksAlive -= #live
		end,
	})
	return wait + recipe.Time
end

-- Shows a region's injury on the body and leaves it there: the recipe's marks as they stand at MEND.HoldAt,
-- welded to the body so they cost nothing per frame. Returns a function that takes them away again.
-- To heal them in view: call the returned function, then Fx.mend(..., 0, MEND.HoldAt).
function Fx.hold(character: Model, regionId: string, severity: number | string, seed: number?): (() -> ())?
	local recipe = recipeFor(regionId, severity)
	if not LimbData.Parts[regionId] or not recipe then return nil end
	local quality = level()
	local at = MEND.HoldAt
	local marks: { LiveMark } = {}
	local armour = armourOf(character)
	local vary = clearOf(character, regionId, recipe, armour, varyOf(regionId, seed))
	local lines = linesOf(character, regionId, recipe, vary)
	settle(character, regionId, seed, vary, lines)
	for _, def in recipe.Marks do
		if (def.min or 0) <= quality and def.t[1] <= at and at < def.t[3] and heldAlive < (MEND.MaxHeld[quality] or 0) then
			local mark = makeMark(character, regionId, def, armour, vary, false)
			if mark then
				if not mark.wound then
					drawMark(mark, at)
					attach(mark)
				end
				followHiding(mark)
				heldAlive += 1
				table.insert(marks, mark)
			end
		end
	end
	if #marks == 0 then return nil end
	local gone = false
	return function()
		if gone then return end
		gone = true
		local was = settled[character] and settled[character][regionId]
		if was and was.lines == lines then was.lines = nil end -- closed: the region beside it is free again
		heldAlive -= #marks
		for _, mark in marks do
			dropMark(mark)
		end
	end
end

-- The moment an injury lands: a few flecks fly from the spot. Sparks off hard armour, dust from a blunt blow, else red.
function Fx.strike(character: Model, regionId: string, kind: string)
	local names = LimbData.Parts[regionId]
	local root = rootOf(character)
	local count = MEND.Strike[level()] or 0
	if not names or not root or count <= 0 or tooFar(root.Position) then return end
	local host = character:FindFirstChild(names[1])
	if not host or not host:IsA("BasePart") then return end
	local plated = false
	for _, piece in armourOf(character)[host.Name] or {} do
		if pieceLook(piece) == "plate" then plated = true end
	end
	local shade = if plated then MEND.Shades.Stitch elseif kind == "blunt" then MEND.Shades.Scar else MEND.Shades.Wound
	local kit = takeKit({ Color = shade, Accent = shade }, math.max(host.Size.X, host.Size.Z))
	kit.CFrame = host.CFrame
	local burst = kit:FindFirstChild("Burst") :: ParticleEmitter
	burst.Lifetime = NumberRange.new(0.25, 0.45)
	burst.Speed = NumberRange.new(4, 8)
	burst.Acceleration = Vector3.new(0, -18, 0)
	burst.Size = NumberSequence.new(0.09, 0)
	burst:Emit(count)
	task.delay(0.6, function()
		kitPool:give(kit)
	end)
end

-- For whoever adds armour: what the injury system sees on a dressed character. One line per worn piece
-- (body part, look, where the look was read from) and one per BasePart it cannot use, with the reason.
function Fx.armourReport(character: Model): { string }
	local lines: { string } = {}
	for _, modelName in MEND.Armour.Models do
		local model = character:FindFirstChild(modelName)
		if not model then
			table.insert(lines, "no model named " .. modelName .. " on " .. character.Name)
			continue
		end
		for _, piece in model:GetDescendants() do
			if piece:IsA("BasePart") then
				local body = piece:GetAttribute("BodyPart")
				if type(body) ~= "string" then
					table.insert(lines, "IGNORED " .. piece:GetFullName() .. ": no BodyPart attribute")
				elseif not character:FindFirstChild(body) then
					table.insert(lines, "IGNORED " .. piece:GetFullName() .. ": BodyPart " .. body .. " is not a part of this body")
				else
					local from = if piece:GetAttribute("InjuryLook") ~= nil then "InjuryLook"
						elseif MEND.Armour.Styles[piece:GetAttribute("ArmorStyle") :: any] then "ArmorStyle"
						elseif MEND.Armour.Slots[piece:GetAttribute("ArmorSlot") :: any] then "ArmorSlot"
						else "default"
					table.insert(lines, string.format("%s on %s: %s (from %s), damage drawn as %s", piece.Name, body, pieceLook(piece), from, materialOf(piece)))
				end
			end
		end
	end
	return lines
end

-- InjuryFX calls this with true once it shows injuries itself; spell releases then leave the closing of marks to it.
function Fx.setInjuriesShown(on: boolean)
	if on and not injuriesShown then
		-- the first copies are made while nothing happens, not in the middle of a fight
		WoundPieces.warm(BuildQueue.idle)
		LimbMend.warm(BuildQueue.idle)
	end
	injuriesShown = on
end

-- A body in the water ("under"), or out of it with its clothes still wet ("soaked"); nil = dry. Read when marks are made: InjuryFX makes them anew.
function Fx.setWet(character: Model, state: string?)
	wetBodies[character] = state
end

function Fx.holdShare(): number
	return MEND.HoldAt
end

---------------------------------------------------------------------------
-- Remote
---------------------------------------------------------------------------
local function onFx(phase: unknown, caster: unknown, spellId: unknown, target: unknown, mask: unknown)
	-- a character that has not streamed in arrives as nil: nothing to draw on
	if typeof(caster) ~= "Instance" or not caster:IsA("Model") or type(spellId) ~= "string" then return end
	local spell = SpellData.Spells[spellId]
	local look = spell and (CFG :: any)[spell.Fx]
	if not spell or type(look) ~= "table" then return end
	local layout: string? = if SigilFX.ready(look.Sigil) then look.Sigil else nil
	if phase == "Start" then
		if layout then openSigil(caster, spell.Cast, layout) else startCharge(caster, spell.Cast, look) end
	elseif phase == "Cancel" then
		local sigil = sigils[caster]
		if sigil then sigil.crumble(os.clock()) else endCharge(caster) end
	elseif phase == "Release" then
		local aim = if typeof(target) == "Instance" and target:IsA("Model") then target else caster
		if layout then
			releaseSigil(caster, aim, layout, mask)
			local aimRoot = rootOf(aim)
			if aimRoot and not tooFar(aimRoot.Position) then grassImpulse(groundUnder(aim, aimRoot), look) end
		else
			endCharge(caster)
			Fx.heal(aim, look)
		end
		if type(mask) == "number" and mask > 0 then
			-- two bits per region: 1 a bruise went, 2 a wound closed, 3 a break mended
			local order = 0
			local lands = if layout then SigilFX.landTime() else 0 -- limbs start to knit as the strands arrive
			for index, regionId in LimbData.Regions do
				local severity = bit32.extract(mask, (index - 1) * 2, 2)
				if severity > 0 then
					if severity == 3 then Fx.regrow(aim, regionId, lands + order * REGROW.Stagger) end
					if not injuriesShown and (severity < 3 or not LIMB_REGIONS[regionId]) then Fx.mend(aim, regionId, severity, lands + order * MEND.Stagger) end
					order += 1
				end
			end
		end
	end
end

function Fx.stats(): { active: number, pooled: number }
	local pooled = blockPool:size() + leafPool:size() + ringPool:size() + kitPool:size() + pillarPool:size() + highlightPool:size() + SigilFX.pooled() + WoundPieces.pooled() + LimbMend.pooled()
	return { active = #active, pooled = pooled }
end

function Fx.start()
	if started then return end
	started = true
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild(SpellData.Net.Folder)
		local remote = remotes:WaitForChild("Fx") :: UnreliableRemoteEvent
		if started then remoteConn = remote.OnClientEvent:Connect(onFx) end
	end)
end

function Fx.stop()
	if not started then return end
	started = false
	if remoteConn then
		remoteConn:Disconnect()
		remoteConn = nil
	end
	for index = #active, 1, -1 do
		finishEffect(active[index])
	end
	if stepConn then
		stepConn:Disconnect()
		stepConn = nil
	end
end

return Fx
