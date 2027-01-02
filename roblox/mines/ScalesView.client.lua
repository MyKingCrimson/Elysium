--!strict
-- Purpose: tips the Platinum Cave's stones on this player's machine towards the angle the server decided, with a low grinding of stone.
-- Dependencies: MineRules.tilt, MineConfig.Mines.<Site>.scales, Data.<Site>.scales; attributes NearMine (player) and Lean (each stone's model, set by MineScales).
-- Public: none. Works only while a stone is on its way; one sound for all stones, made when the mine wakes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local folder = ReplicatedStorage:WaitForChild("Mines")
local G = require(folder:WaitForChild("MineConfig")) :: any
local R = require(folder:WaitForChild("MineRules")) :: any

local CFG = {
	Ease = 2.5, -- degrees before its end at which a stone begins to slow down
	Grind = "rbxasset://sounds/impact_water.mp3", Pitch = 0.16, Volume = 0.45, Far = 120, -- a very slow version of a sound every player has already
}
local player = Players.LocalPlayer
local turn = 0 -- a new mine ends the watch over the old one
local clear: (() -> ())? = nil

type Stone = { model: Model, shape: any, lean: number }

local function watch(site: string, mine: number)
	local c = G.Mines[site] and G.Mines[site].scales
	local home = c and workspace:WaitForChild("Mines", 20)
	local model = home and home:WaitForChild(site, 20)
	local box = model and model:WaitForChild("Pieces", 20)
	if not box or turn ~= mine then return end
	local data = require((folder :: any).Data[site]) :: any
	local origin = model:GetAttribute("Origin") :: CFrame
	local stones: { [Instance]: Stone } = {}
	local bin: { RBXScriptConnection } = {}
	local frame: RBXScriptConnection? = nil

	local ear = Instance.new("Part")
	ear.Name, ear.Anchored, ear.CanCollide, ear.CanQuery, ear.CanTouch, ear.Transparency, ear.Size = "Scales", true, false, false, false, 1, Vector3.one
	local hum = Instance.new("Sound")
	hum.SoundId, hum.PlaybackSpeed, hum.Volume, hum.Looped, hum.RollOffMaxDistance = CFG.Grind, CFG.Pitch, 0, true, CFG.Far
	hum.Parent = ear
	ear.Parent = workspace.CurrentCamera

	local function goal(s: Stone): number return s.model:GetAttribute("Lean") or s.shape.rest end
	local function stand(s: Stone) s.model:PivotTo(origin * CFrame.new(R.tilt(s.shape, s.lean))) end
	local function sleep()
		if frame then frame:Disconnect() end
		frame = nil
		hum:Stop()
	end
	local function step(dt: number)
		local moving, most = false, 0
		for _, s in stones do
			local far = goal(s) - s.lean
			if far == 0 then continue end
			moving = true
			local v = c.speed * math.clamp(math.abs(far) / CFG.Ease, 0.15, 1)
			s.lean = if math.abs(far) <= v * dt then goal(s) else s.lean + math.sign(far) * v * dt
			stand(s)
			if v > most then
				most = v
				ear.Position = (origin * CFrame.new(s.shape.at[1], s.shape.at[2], s.shape.at[3])).Position
			end
		end
		hum.Volume = CFG.Volume * most / c.speed
		if not moving then sleep() end
	end
	local function wake()
		if frame then return end
		frame = RunService.PreSimulation:Connect(step) -- before the characters are moved, so their feet find the stone where it is
		hum:Play()
	end
	local function take(m: Instance)
		local shape = data.scales[m.Name]
		if stones[m] or not (shape and c.hold[m.Name] and m:IsA("Model")) then return end
		local s: Stone = { model = m, shape = shape, lean = 0 }
		s.lean = goal(s) -- whoever comes later sees it as it is
		stones[m] = s
		stand(s)
		table.insert(bin, m:GetAttributeChangedSignal("Lean"):Connect(wake))
		table.insert(bin, m.DescendantAdded:Connect(function() task.defer(stand, s) end)) -- a piece that streams in late lies where the server has it
	end
	for _, m in box:GetChildren() do take(m) end
	table.insert(bin, box.ChildAdded:Connect(take))
	table.insert(bin, box.ChildRemoved:Connect(function(m) stones[m] = nil end))
	clear = function()
		sleep()
		for _, b in bin do b:Disconnect() end
		ear:Destroy()
	end
end

local function near()
	turn += 1
	if clear then clear() end
	clear = nil
	local site = player:GetAttribute("NearMine")
	if type(site) == "string" then task.spawn(watch, site, turn) end
end
player:GetAttributeChangedSignal("NearMine"):Connect(near)
near()
