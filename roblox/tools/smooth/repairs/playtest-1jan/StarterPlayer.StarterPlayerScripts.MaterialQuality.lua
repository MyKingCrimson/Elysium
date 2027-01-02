-- Purpose: on low quality, swap world materials to their 512 px "<name>Lo" twins, on this client only.
-- Dependencies: QualityService, QualityConfig, MaterialService.Elysium / ElysiumLow.  Public: none.
-- Runtime scripts cannot edit MaterialVariant maps, so we switch which variant is used instead.
local RS = game:GetService("ReplicatedStorage")
local MS = game:GetService("MaterialService")
local Quality = require(RS:WaitForChild("QualityService"))
local Config = require(RS:WaitForChild("QualityConfig"))
MS:WaitForChild("ElysiumLow")

local low = false
local perPartLo = {}
for name in pairs(Config.MaterialPerPart) do perPartLo[name .. "Lo"] = name end

local function swapPart(p)
	local v = p.MaterialVariant
	if v == "" then return end
	if low and Config.MaterialPerPart[v] then p.MaterialVariant = v .. "Lo"
	elseif not low and perPartLo[v] then p.MaterialVariant = perPartLo[v] end
end

local function apply(level)
	local want = level <= Config.MaterialLowAtOrBelow
	if want == low then return end
	low = want
	for _, o in ipairs(Config.MaterialOverrides) do
		MS:SetBaseMaterialOverride(o[1], low and (o[2] .. "Lo") or o[2])
	end
	for i, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("BasePart") then swapPart(d) end
		if i % 20000 == 0 then task.wait() end -- spread the one-time pass over frames
	end
end

-- parts streaming in arrive with the server's (high) variant
require(game:GetService("ReplicatedStorage"):WaitForChild("Arrivals")).parts(50, workspace, function(d)
	if low then swapPart(d) end
end)
apply(Quality.GetLevel())
Quality.OnChanged(apply)
