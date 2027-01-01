--!strict
-- Purpose: one drawn lightning bolt: a crooked channel with branches that stands for an instant and fades smoothly (no flicker).
-- Dependencies: ElysiumTheme.Sky.Lightning, ObjectPool, QualityService, RunService. Client only.
-- Public: LightningBolt.path(top, ground, seed, joints, wild) -> points (pure), LightningBolt.strike(top, ground, seed), LightningBolt.warm(), LightningBolt.CFG
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local CFG = {
	-- by quality level 0..3; halvings: the channel is broken in two this many times (4 = 16 pieces)
	Halvings = { [0] = 3, 4, 4, 5 },
	Branches = { [0] = 0, 2, 3, 5 },
	BranchHalvings = 3,
	BranchFrom = { 0.12, 0.7 }, -- where along the channel a branch leaves it
	BranchLong = { 0.22, 0.45 }, -- its length as a share of what is left below
	Wild = 0.16, -- how far a break strays from the straight line, as a share of the piece's length
	Thin = { 1 / 420, 1.4, 9 }, -- thickness: this share of the distance to the eye, never thinner or thicker than these studs
	Tip = 0.45, -- the foot is this share as thick as the top
	BranchThick = 0.4,
	Halo = { Wide = 5, Transparency = 0.86 }, -- a pale sleeve round the channel, from quality 1
	Hold = 0.07, -- seconds at full strength
	Fade = 0.34, -- seconds until it is gone
	WarmStep = 8, -- parts laid by in one call of warm()
	PoolCap = 160, -- spare parts kept
}
local LightningBolt = { CFG = CFG }

type Live = { parts: { Part }, rest: { number }, age: number }
local live: { Live } = {}
local loop: RBXScriptConnection? = nil
local folder: Folder? = nil -- its own: a caller's folder may be thrown away while a bolt still stands in it

-- The crooked line from top to ground: every piece is broken in its middle, again and again, each break smaller than the last.
function LightningBolt.path(top: Vector3, ground: Vector3, seed: number, halvings: number, wild: number): { Vector3 }
	local rng = Random.new(seed)
	local line = { top, ground }
	for _ = 1, halvings do
		local finer = { line[1] }
		for i = 2, #line do
			local a, b = line[i - 1], line[i]
			local stray = (b - a).Magnitude * wild
			local mid = (a + b) / 2 + Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.35, 0.35), rng:NextNumber(-1, 1)) * stray
			table.insert(finer, mid)
			table.insert(finer, b)
		end
		line = finer
	end
	return line
end

local pool = ObjectPool.new(function(): Instance
	local p = Instance.new("Part")
	p.Name = "Bolt"
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = Theme.Sky.Lightning.Bolt
	return p
end, CFG.PoolCap)

-- Makes a few spare parts ahead of time, up to the pool's cap.
function LightningBolt.warm()
	for _ = 1, math.min(CFG.WarmStep, CFG.PoolCap - pool:size()) do
		pool:give(pool._make())
	end
end

local function step(dt: number)
	for i = #live, 1, -1 do
		local bolt = live[i]
		bolt.age += dt
		local gone = math.clamp((bolt.age - CFG.Hold) / CFG.Fade, 0, 1)
		if gone >= 1 then
			for _, p in bolt.parts do
				pool:give(p)
			end
			table.remove(live, i)
		elseif gone > 0 then
			for n, p in bolt.parts do
				p.Transparency = 1 - (1 - bolt.rest[n]) * (1 - gone) * (1 - gone)
			end
		end
	end
	if #live == 0 and loop then
		loop:Disconnect()
		loop = nil
	end
end

function LightningBolt.strike(top: Vector3, ground: Vector3, seed: number)
	local level = QualityService.GetLevel()
	local into = folder
	if not into then
		into = Instance.new("Folder")
		into.Name = "ClientBolts"
		into.Parent = workspace
		folder = into
	end
	local bolt: Live = { parts = {}, rest = {}, age = 0 }
	local eye = workspace.CurrentCamera.CFrame.Position
	local function lay(line: { Vector3 }, thick: number, halo: boolean)
		for i = 2, #line do
			local a, b = line[i - 1], line[i]
			local size = thick * (1 - (1 - CFG.Tip) * (i - 1) / (#line - 1))
			for sleeve = 0, if halo then 1 else 0 do
				local wide = if sleeve == 1 then size * CFG.Halo.Wide else size
				local rest = if sleeve == 1 then CFG.Halo.Transparency else 0
				local p = pool:take() :: Part
				p.Size = Vector3.new(wide, wide, (b - a).Magnitude + size * 0.5) -- a little over, so that the bends stay closed
				p.CFrame = CFrame.lookAt((a + b) / 2, b)
				p.Transparency = rest
				p.Parent = into
				table.insert(bolt.parts, p)
				table.insert(bolt.rest, rest)
			end
		end
	end
	local away = ((top + ground) / 2 - eye).Magnitude
	local thick = math.clamp(away * CFG.Thin[1], CFG.Thin[2], CFG.Thin[3])
	local main = LightningBolt.path(top, ground, seed, CFG.Halvings[level], CFG.Wild)
	lay(main, thick, level > 0)
	local rng = Random.new(seed + 1)
	for n = 1, CFG.Branches[level] do
		local at = main[math.floor(rng:NextNumber(CFG.BranchFrom[1], CFG.BranchFrom[2]) * #main) + 1]
		local left = at.Y - ground.Y
		local long = left * rng:NextNumber(CFG.BranchLong[1], CFG.BranchLong[2])
		local turn = rng:NextNumber(0, 2 * math.pi)
		local foot = at + Vector3.new(math.cos(turn) * long * 0.8, -long, math.sin(turn) * long * 0.8)
		lay(LightningBolt.path(at, foot, seed + 1 + n, CFG.BranchHalvings, CFG.Wild), thick * CFG.BranchThick, false)
	end
	table.insert(live, bolt)
	if not loop then
		loop = RunService.PreRender:Connect(step)
	end
end

return LightningBolt
