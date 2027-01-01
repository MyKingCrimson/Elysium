--!strict
-- Purpose: sways ponytails and braids on this client, for the nearest heads only (a spring on each tail's weld).
-- Dependencies: HairData (CFG.Sway, tag), QualityService (how many heads). Hair without a Swing mesh costs nothing.
-- Public API: start(), stop(), step(state, back, side, dt) (pure maths, for tests), count() -> tagged, swaying.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HairData = require(ReplicatedStorage:WaitForChild("HairData")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local CFG = HairData.CFG
local SWAY = CFG.Sway

export type State = { back: number, side: number, vBack: number, vSide: number }
type Tail = { part: BasePart, weld: Weld, head: BasePart, rest: CFrame, state: State, active: boolean, distance: number }

local HairSway = {}
local tails: { [BasePart]: Tail } = {}
local active: { Tail } = {}
local connections: { RBXScriptConnection } = {}
local sinceRank = math.huge
local MAX_DT = 1 / 30 -- a long frame must not blow the spring up

-- One spring step toward the wanted angles (radians). back > 0 swings away from the back.
function HairSway.step(state: State, back: number, side: number, dt: number)
	local h = math.min(dt, MAX_DT)
	state.vBack += ((back - state.back) * SWAY.Stiffness - state.vBack * SWAY.Damping) * h
	state.vSide += ((side - state.side) * SWAY.Stiffness - state.vSide * SWAY.Damping) * h
	state.back = math.clamp(state.back + state.vBack * h, -SWAY.MaxIn, SWAY.MaxBack)
	state.side = math.clamp(state.side + state.vSide * h, -SWAY.MaxSide, SWAY.MaxSide)
end

local function bind(part: Instance)
	if not part:IsA("BasePart") or tails[part] then return end
	local weld = part:FindFirstChild(CFG.SwingWeld)
	if not (weld and weld:IsA("Weld") and weld.Part0) then return end -- still streaming in: rank() tries again
	tails[part] = { part = part, weld = weld, head = weld.Part0, rest = weld.C0, active = false, distance = math.huge,
		state = { back = 0, side = 0, vBack = 0, vSide = 0 } }
end

local function unbind(part: Instance)
	tails[part :: BasePart] = nil
end

local function rank()
	local camera = Workspace.CurrentCamera
	if not camera then return end
	for _, part in ipairs(CollectionService:GetTagged(CFG.SwingTag)) do
		bind(part)
	end
	local near: { Tail } = {}
	for _, tail in pairs(tails) do
		tail.distance = (tail.part.Position - camera.CFrame.Position).Magnitude
		if tail.distance <= SWAY.Range and tail.part.Transparency < 1 and tail.head:IsDescendantOf(Workspace) then
			table.insert(near, tail)
		end
	end
	table.sort(near, function(a, b) return a.distance < b.distance end)
	local budget = SWAY.MaxByQuality[QualityService.GetLevel()] or 0
	local was = active
	active = {}
	for _, tail in ipairs(was) do tail.active = false end
	for i = 1, math.min(budget, #near) do
		near[i].active = true
		table.insert(active, near[i])
	end
	for _, tail in ipairs(was) do
		if not tail.active and tail.weld.Parent then
			tail.weld.C0 = tail.rest
			tail.state = { back = 0, side = 0, vBack = 0, vSide = 0 }
		end
	end
end

local function frame(dt: number)
	sinceRank += dt
	if sinceRank >= SWAY.RankRate then
		sinceRank = 0
		rank()
	end
	for _, tail in ipairs(active) do
		if tail.weld.Parent and tail.head.Parent then
			local v = tail.head.CFrame:VectorToObjectSpace(tail.head.AssemblyLinearVelocity)
			local turn = tail.head.AssemblyAngularVelocity.Y * SWAY.TurnReach
			-- running (-Z) or falling (-Y) lifts the tail off the back; a side step or a turn throws it the other way
			local back = (-v.Z + math.max(0, -v.Y)) * SWAY.PerSpeed
			HairSway.step(tail.state, back, -(v.X + turn) * SWAY.PerSpeed, dt)
			tail.weld.C0 = tail.rest * CFrame.Angles(-tail.state.back, 0, tail.state.side)
		end
	end
end

function HairSway.count(): (number, number)
	local n = 0
	for _ in pairs(tails) do n += 1 end
	return n, #active
end

function HairSway.start()
	if #connections > 0 then return end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(CFG.SwingTag):Connect(bind))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(CFG.SwingTag):Connect(unbind))
	table.insert(connections, RunService.PreRender:Connect(frame)) -- no shared Scheduler exists yet; ClothSim does the same
end

function HairSway.stop()
	for _, c in ipairs(connections) do c:Disconnect() end
	table.clear(connections)
	for _, tail in ipairs(active) do
		if tail.weld.Parent then tail.weld.C0 = tail.rest end
	end
	table.clear(active)
	table.clear(tails)
end

return HairSway
