--!strict
-- Purpose: crystals that carry their own light: the ones round the player shine, the rest glimmer, so the light walks along into the geode.
-- Dependencies: CollectionService tag CaveGlow (a MeshPart with a SurfaceAppearance, or a PointLight) with the attributes Low, High and Reach; a MeshPart with the attribute Core is the second way to glow (Neon facets), seen only while workspace has the attribute CaveGlowNeon; player attribute Quality (0 to 3).
-- Public: none. Asleep while no tagged piece is streamed in; far from all of them it looks up once a second.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local TAG = "CaveGlow"
local CFG = {
	Near = 0.1, Far = 1, -- seconds between two looks, close by and away
	Awake = 170, -- studs from the nearest piece
	Follow = 0.22, -- share of the way to its goal a piece takes at each look: the light comes and goes softly
	Core = 0.7, -- how solid a Neon facet gets with somebody beside it
	Step = 0.012, -- smaller changes are not written
}
type Piece = { at: CFrame, half: Vector3, low: number, high: number, reach: number, now: number, set: (number) -> () }
local player = Players.LocalPlayer
local pieces: { [Instance]: Piece } = {}
local running = false

local function quality(): number
	local q = player:GetAttribute("Quality")
	return if type(q) == "number" then q else 2
end

local function add(i: Instance)
	local set: (number) -> ()
	local part: BasePart
	if i:IsA("PointLight") then
		part = i.Parent :: BasePart
		set = function(v) i.Brightness = v i.Enabled = v > 0.02 and quality() >= 1 end
	elseif i:IsA("MeshPart") and i:GetAttribute("Core") then
		part = i
		local most = i:GetAttribute("High") or 1.6
		set = function(v) part.Transparency = if workspace:GetAttribute("CaveGlowNeon") then 1 - CFG.Core * math.clamp(v / most, 0, 1) else 1 end
	elseif i:IsA("MeshPart") then
		local skin = i:FindFirstChildOfClass("SurfaceAppearance")
		if not skin then return end
		part = i
		set = function(v) (skin :: any).EmissiveStrength = v end
	else
		return
	end
	local low = i:GetAttribute("Low") or 0.3
	pieces[i] = { at = part.CFrame, half = part.Size / 2, low = low, high = i:GetAttribute("High") or 1.6, reach = i:GetAttribute("Reach") or 28, now = low, set = set }
	set(low)
end

-- studs from a point to the piece's box
local function away(p: Piece, at: Vector3): number
	local l = p.at:PointToObjectSpace(at)
	return (Vector3.new(math.max(math.abs(l.X) - p.half.X, 0), math.max(math.abs(l.Y) - p.half.Y, 0), math.max(math.abs(l.Z) - p.half.Z, 0))).Magnitude
end

local function run()
	if running then return end
	running = true
	while next(pieces) do
		local root = player.Character and player.Character.PrimaryPart
		local nearest = math.huge
		if root then
			for i, p in pieces do
				local d = away(p, root.Position)
				nearest = math.min(nearest, d)
				local k = math.clamp(1 - d / p.reach, 0, 1)
				local goal = p.low + (p.high - p.low) * k * k * (3 - 2 * k)
				goal += (i:GetAttribute("Boost") or 0) -- a wave of light that somebody else sends through them (BreathView)
				local v = p.now + (goal - p.now) * CFG.Follow
				if math.abs(v - p.now) > CFG.Step then
					p.now = v
					p.set(v)
				end
			end
		end
		task.wait(if nearest < CFG.Awake then CFG.Near else CFG.Far)
	end
	running = false
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(function(i)
	task.defer(function() -- its skin arrives with it, a moment later
		if not i:IsDescendantOf(workspace) then return end
		add(i)
		run()
	end)
end)
workspace:GetAttributeChangedSignal("CaveGlowNeon"):Connect(function() for _, p in pieces do p.set(p.now) end end)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(i) pieces[i] = nil end)
for _, i in CollectionService:GetTagged(TAG) do if i:IsDescendantOf(workspace) then add(i) end end
task.spawn(run)
