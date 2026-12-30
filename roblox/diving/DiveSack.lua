--!strict
-- Purpose: the sack a laden diver drags down: hangs on a rope from the right hand, points straight down and trails a little behind the hand.
-- Dependencies: DiveConfig.Sack, ElysiumTheme.Dive. Client only.
-- Public: start(), hang(char, wanted, dt) (each frame a body is posed), drop(char).
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require((script.Parent :: any):WaitForChild("DiveConfig")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local S = Config.Sack

type Hung = { sack: BasePart, rope: BasePart, sackWeld: Weld, ropeWeld: Weld, size: Vector3, shown: number, trail: Vector3, last: Vector3 }

local Sack = {}
local hung: { [Model]: Hung } = {}
local pattern: BasePart? = nil

-- radius and height of its outline from the bottom to the frilled mouth; the neck (NECK) is where the rope is tied
local OUTLINE = { { 0.42, -0.98 }, { 0.66, -0.72 }, { 0.72, -0.4 }, { 0.6, -0.02 }, { 0.36, 0.3 }, { 0.14, 0.5 }, { 0.24, 0.72 } }
local BOTTOM, NECK, SIDES = -1.02, 0.5, 12

local function build(): BasePart?
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil
	end
	local tone = mesh:AddColor(Theme.Dive.Finds.Rust, 1)
	local function face(a: number, b: number, c: number)
		mesh:SetFaceColors(mesh:AddTriangle(a, b, c), { tone, tone, tone })
	end
	local rings: { { number } } = {}
	for r, o in OUTLINE do
		rings[r] = {}
		for i = 1, SIDES do
			local a = i / SIDES * 2 * math.pi
			local lump = o[1] * (1 + 0.07 * math.sin(5 * a + o[2] * 4) + 0.06 * math.sin(3 * a - o[2] * 7)) -- full of hard things
			rings[r][i] = mesh:AddVertex(Vector3.new(math.cos(a) * lump, o[2], math.sin(a) * lump * 0.86))
		end
	end
	local foot = mesh:AddVertex(Vector3.new(0, BOTTOM, 0))
	for i = 1, SIDES do
		local j = i % SIDES + 1
		face(foot, rings[1][i], rings[1][j])
		for r = 1, #rings - 1 do
			face(rings[r][i], rings[r + 1][i], rings[r + 1][j])
			face(rings[r][i], rings[r + 1][j], rings[r][j])
		end
	end
	-- a finished mesh of fixed size only costs the memory it uses
	local slimmed, slim = pcall(AssetService.CreateEditableMeshAsync, AssetService, Content.fromObject(mesh), { FixedSize = true })
	if slimmed and slim then
		mesh:Destroy()
		mesh = slim
	end
	local ok, made = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	if not ok then
		warn("DiveSack: no sack:", made)
		return nil
	end
	local part = made :: MeshPart
	part.DoubleSided, part.Material = true, Enum.Material.Fabric
	return part
end

local function loose(p: BasePart, name: string)
	p.Name, p.Anchored, p.Massless = name, false, true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
end

local function weld(hand: BasePart, p: BasePart): Weld
	local w = Instance.new("Weld")
	w.Part0, w.Part1, w.Parent = hand, p, p
	return w
end

local function tie(char: Model, hand: BasePart): Hung?
	if not pattern then
		return nil
	end
	for old in hung do -- bodies that are gone took their sack with them
		if not old.Parent then
			hung[old] = nil
		end
	end
	local sack = pattern:Clone()
	loose(sack, "DiveSack")
	local rope = Instance.new("Part")
	loose(rope, "Rope")
	rope.Size, rope.Color, rope.Material = Vector3.new(0.09, S.Rope, 0.09), Theme.Dive.Bladder, Enum.Material.Fabric
	rope.Parent = sack
	local h: Hung = { sack = sack, rope = rope, sackWeld = weld(hand, sack), ropeWeld = weld(hand, rope), size = sack.Size, shown = 0, trail = Vector3.zero, last = hand.Position }
	sack.Parent = char
	hung[char] = h
	return h
end

function Sack.drop(char: Model)
	local h = hung[char]
	hung[char] = nil
	if h then
		h.sack:Destroy()
	end
end

function Sack.hang(char: Model, wanted: boolean, dt: number)
	local h = hung[char]
	if not h and not wanted then
		return
	end
	local hand = char:FindFirstChild("RightHand")
	if not (hand and hand:IsA("BasePart")) or h and not h.sack.Parent then
		Sack.drop(char)
		return
	end
	h = h or tie(char, hand)
	if not h then
		return
	end
	h.shown = math.clamp(h.shown + (if wanted then dt else -dt) / S.Fade, 0, 1)
	if h.shown <= 0 then
		Sack.drop(char)
		return
	end
	local at = hand.Position
	local speed = (at - h.last) / math.max(dt, 1e-3)
	h.last = at
	local drag = Vector3.new(-speed.X, 0, -speed.Z) * S.Trail
	if drag.Magnitude > S.TrailMost then
		drag = drag.Unit * S.TrailMost
	end
	h.trail = h.trail:Lerp(drag, 1 - math.exp(-S.Follow * dt))
	-- down = where it points, seen from the hand; the hand turns, the sack does not
	local down = (h.trail - Vector3.yAxis).Unit
	local side = down:Cross(Vector3.zAxis).Unit
	local turn = hand.CFrame.Rotation:Inverse() * CFrame.fromMatrix(Vector3.zero, side, -down)
	local palm = CFrame.new(0, -0.12, 0) * turn
	local k = h.shown
	h.rope.Size = Vector3.new(0.09, S.Rope * k, 0.09)
	h.ropeWeld.C0 = palm * CFrame.new(0, -S.Rope * k / 2, 0)
	h.sack.Size = h.size * k
	h.sackWeld.C0 = palm * CFrame.new(0, -S.Rope * k - (h.size.Y / 2 - (0.72 - NECK)) * k, 0)
end

function Sack.start()
	task.spawn(function()
		pattern = build()
	end)
end

return Sack
