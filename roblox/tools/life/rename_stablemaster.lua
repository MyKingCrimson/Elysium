-- Purpose: Hearthholm's stablemaster gets a name of her own, Bettany Alder; Maren Holt is the inquisitor of the story.
--   Studio, EDIT mode, once; safe to run again. Changes a name, a sign and one line of text, nothing else.
-- Dependencies: Workspace.HearthholmStables, StarterPlayerScripts.StableClient. Prints what it changed.
local OLD, NEW = "Maren Holt", "Bettany Alder"
local stables = workspace:FindFirstChild("HearthholmStables")
local changed = {}
for _, d in ipairs(stables and stables:GetDescendants() or {}) do
	if d:IsA("Humanoid") and d.DisplayName == OLD then
		d.DisplayName = NEW
		table.insert(changed, "the name over the head")
	elseif d:IsA("ProximityPrompt") and d.ObjectText == OLD then
		d.ObjectText = NEW
		table.insert(changed, "the prompt")
	end
	if d.Name == OLD then
		d.Name = NEW
		table.insert(changed, "the model")
	end
end
local client = game:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("StableClient")
if client then
	local from, to = string.find(client.Source, OLD .. ", Stablemaster", 1, true)
	if from then
		client.Source = string.sub(client.Source, 1, from - 1) .. NEW .. ", Stablemaster" .. string.sub(client.Source, to + 1)
		table.insert(changed, "the stable window")
	end
end
print("[Stablemaster] " .. (#changed > 0 and table.concat(changed, ", ") or "nothing to change") .. (stables and "" or "; HearthholmStables is missing") .. (client and "" or "; StableClient is missing"))
for _, s in ipairs(game:GetDescendants()) do -- another script that looks her up by name would break
	if s:IsA("LuaSourceContainer") and not s:IsDescendantOf(game:GetService("ServerStorage")) and string.find(s.Source, 'FindFirstChild%("' .. OLD) then
		warn("[Stablemaster] still looks for the old name: " .. s:GetFullName())
	end
end
