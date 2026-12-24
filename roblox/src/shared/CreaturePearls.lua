--!strict
-- Purpose: small balls of pale light that run along a creature's feelers, on this client only: pooled, capped by the quality level.
-- Dependencies: ObjectPool, QualityService, ElysiumTheme.
-- Public: new(folder) -> pearls; draw(pearls, origin, beads, faded): beads as the motion modules give them, { place, size, strength, 1.2 } (those without a fourth value are a glow under the skin and stay out); drop(pearls).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

local CFG = {
	Most = { [0] = 0, 10, 28, 40 }, -- per quality level
	Size = 1.5, Clear = 0.25, Faint = 0.05, -- against the size the motion gives; how clear the brightest still is; weaker than this is not drawn
}
export type Pearls = { folder: Instance, balls: { Part } }

local pool = POOL.new(function(): Instance
	local ball = Instance.new("Part")
	ball.Name, ball.Shape, ball.Material, ball.Color = "Pearl", Enum.PartType.Ball, Enum.Material.Neon, Theme.Color.Ink
	ball.Anchored, ball.CanCollide, ball.CanTouch, ball.CanQuery, ball.CastShadow = true, false, false, false, false
	return ball
end, CFG.Most[3])

local CreaturePearls = {}

function CreaturePearls.new(folder: Instance): Pearls
	return { folder = folder, balls = {} }
end

function CreaturePearls.draw(pearls: Pearls, origin: CFrame, beads: { any }, faded: number)
	local most, n = CFG.Most[QualityService.GetLevel()] or CFG.Most[3], 0
	for _, bead in beads do
		if n >= most then break end
		if not bead[4] or bead[3] < CFG.Faint then continue end
		n += 1
		local ball = pearls.balls[n]
		if not ball then
			ball = pool:take() :: Part
			ball.Parent = pearls.folder
			pearls.balls[n] = ball
		end
		local size = CFG.Size * bead[2]
		ball.Size = Vector3.new(size, size, size)
		ball.CFrame = origin * CFrame.new(bead[1])
		ball.Transparency = 1 - (1 - CFG.Clear) * math.min(1, bead[3]) * (1 - faded)
	end
	for i = #pearls.balls, n + 1, -1 do pool:give(table.remove(pearls.balls) :: Part) end
end

function CreaturePearls.drop(pearls: Pearls)
	for _, ball in pearls.balls do pool:give(ball) end
	table.clear(pearls.balls)
end

return CreaturePearls
