-- Elysium races: is a face picture taken down, does it load? Changes nothing in the place. Edit mode answers only the first
-- (Dec 23: PreloadAsync said Failure there for all 361 while they show fine in Play); whether they load shows in Play (show_faces.lua).
-- For every picture: PreloadAsync's status. For each one that fails, and the 15 reported on Dec 23: what Roblox says it is.
-- A picture Roblox took down has "Content Deleted" as its name (kept apart, listed as TAKEN DOWN). Report: the Output.
local ContentProvider, Market = game:GetService("ContentProvider"), game:GetService("MarketplaceService")
local IDS = require(game:GetService("ReplicatedStorage").RaceAssetIds).Faces
local REPORTED = { "Keen_Brows", "Keen_Iris_round", "Keen_Face", "Sly_Brows", "Bright_Iris_round", "Squint_Brows", "Squint_Face", "Cross_Brows",
	"Cross_Iris_own", "Cross_Face", "Fierce_Brows", "Fierce_Iris_own", "Fierce_Face", "Lotus_Iris_own", "Lotus_BrowsHeavy" }

local nameOf, list, status = {}, {}, {}
for name, id in pairs(IDS) do
	if id ~= 0 then
		local content = "rbxassetid://" .. id
		nameOf[content] = name
		table.insert(list, content)
	end
end
ContentProvider:PreloadAsync(list, function(content, s) status[content] = s.Name end)

local look, counts = {}, {}
for _, content in ipairs(list) do
	local s = status[content] or "None"
	counts[s] = (counts[s] or 0) + 1
	if s ~= "Success" then look[nameOf[content]] = true end
end
for _, name in ipairs(REPORTED) do look["Face2_" .. name] = true end
for s, n in pairs(counts) do print(("[RaceFaces] %s: %d of %d"):format(s, n, #list)) end

local down = 0
for name in pairs(look) do
	local id = IDS[name]
	local ok, info = pcall(Market.GetProductInfo, Market, id, Enum.InfoType.Asset)
	local text = if ok then ("type %s, \"%s\""):format(tostring(info.AssetTypeId), tostring(info.Name)) else tostring(info)
	if string.find(string.lower(text), "content deleted", 1, true) then
		down += 1
		text = "TAKEN DOWN, " .. text
	end
	print(("[RaceFaces] %s %d: %s, %s"):format(name, id, status["rbxassetid://" .. id] or "None", text))
	task.wait(0.2)
end
print(("[RaceFaces] done, taken down: %d"):format(down))
