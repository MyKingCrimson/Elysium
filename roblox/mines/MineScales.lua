--!strict
-- Purpose: the Platinum Cave's stones on their needles: the server weighs who stands on them and decides how far each one tips.
-- Dependencies: MineRules (lean, onStone), MinePlace's record of the mine (Data.scales), MineConfig.Mines.<Site>.scales, CraftService (what somebody carries).
-- Public: start(rec, cfg, S). Each stone's model carries the attribute Lean (degrees, the goal); ScalesView moves the stone there on every player's machine.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local R = require(ReplicatedStorage:WaitForChild("Mines"):WaitForChild("MineRules")) :: any

type Stone = { name: string, shape: any, hold: number, lean: number, goal: number, model: Model }
local M = {}

function M.start(rec: any, c: any, S: any)
	local stones: { Stone } = {}
	for name, hold in pairs(c.hold) do
		local shape, model = rec.data.scales[name], rec.pieces[name]
		if shape and model then
			model:SetAttribute("Lean", shape.rest)
			table.insert(stones, { name = name, shape = shape, hold = hold, lean = shape.rest, goal = shape.rest, model = model })
		end
	end
	local weighed: { [Player]: { w: number, at: number } } = {}
	local told: { [Player]: number } = {}
	Players.PlayerRemoving:Connect(function(p) weighed[p], told[p] = nil, nil end)

	local function weight(player: Player, now: number): number
		local test = player:GetAttribute("TestWeight") -- set by the admin menu only
		if type(test) == "number" then return test end
		local k = weighed[player]
		if k and now - k.at < c.again then return k.w end
		local blocks = 0
		for _, ore in ipairs(c.ores) do blocks += S.count(player, "Ore_" .. ore) end
		local w = 1 + math.min(blocks / c.block, c.most)
		weighed[player] = { w = w, at = now }
		return w
	end

	local function look(gone: number): boolean
		local now, here = os.clock(), false
		local pull: { [Stone]: number } = {}
		for _, player in ipairs(Players:GetPlayers()) do
			local char = player:GetAttribute("InCave") == rec.site and player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local root = char and char.PrimaryPart
			if not (hum and root and hum.Health > 0) then continue end
			here = true
			local q = rec.origin:PointToObjectSpace(root.Position)
			for _, s in stones do
				local out = R.onStone(s.shape, s.lean, q.X, q.Y, q.Z, c.reach)
				if not out then continue end
				local w = weight(player, now)
				pull[s] = (pull[s] or 0) + w * out
				if w > s.hold and out * s.shape.rest > 0 and math.abs(out) > 0.5 and now - (told[player] or -math.huge) > c.tell then
					told[player] = now
					S.notify(player, c.said)
				end
				break
			end
		end
		for _, s in stones do
			s.lean += math.clamp(s.goal - s.lean, -c.speed * gone, c.speed * gone)
			local goal = R.lean(s.shape.rest, s.hold, c.soft, pull[s] or 0)
			if math.abs(goal - s.goal) > c.step or goal ~= s.goal and not pull[s] then -- small shifts are not worth a message
				s.goal = goal
				s.model:SetAttribute("Lean", goal)
			end
		end
		return here
	end
	task.spawn(function()
		local last = os.clock()
		while rec.model.Parent do
			local now = os.clock()
			local here = look(now - last)
			last = now
			task.wait(here and c.look or c.idle)
		end
	end)
end

return M
