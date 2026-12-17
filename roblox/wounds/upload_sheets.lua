-- Elysium wounds: uploads the picked InjurySheet<N>.png colour sheets (only those; _n/_r are for the later
-- SurfaceAppearance step) and writes their ids into ReplicatedStorage.SpellData's Fx.Mend.Sheets line.
-- Run from the command bar in Edit mode, after install_wounds.lua. Ids are also kept in ServerStorage.WoundSheetIds.
-- Upload ONE sheet per run and check for any moderation notice before the next (Dec 17: a realistic sheet got the
-- owner's account a warning). Only the toned-down ink sheets (roblox/assets/injuries_safe) may be uploaded.
-- Earlier runs' ids are read back from WoundSheetIds; SpellData is written once all 8 are in.
local SS = game:GetService("StudioService")
local AS = game:GetService("AssetService")
local out = game:GetService("ServerStorage"):FindFirstChild("WoundSheetIds") or Instance.new("StringValue")
out.Name = "WoundSheetIds"
out.Parent = game:GetService("ServerStorage")
local ids, lines = {}, {}
for line in string.gmatch(out.Value, "[^\n]+") do
	local n, id = string.match(line, "^InjurySheet(%d+)%.png = (%d+) Enum%.CreateAssetResult%.Success$")
	if n then ids[tonumber(n)] = tonumber(id) end
	table.insert(lines, line)
end
for _, f in ipairs(SS:PromptImportFiles({ "png" }) or {}) do
	local n = tonumber(string.match(f.Name, "^InjurySheet(%d+)%.png$"))
	if n then
		local ok, result, id = pcall(function()
			local img = AS:CreateEditableImageAsync(Content.fromUri(f:GetTemporaryId()))
			return AS:CreateAssetAsync(img, Enum.AssetType.Image, { Name = "Elysium marks " .. n, Description = "Elysium stylised ink marks atlas" })
		end)
		if ok and result == Enum.CreateAssetResult.Success then ids[n] = id end
		table.insert(lines, f.Name .. " = " .. (if ok then tostring(id) .. " " .. tostring(result) else "ERR " .. tostring(result)))
		out.Value = table.concat(lines, "\n")
	end
end
local count = 0
for i = 1, 8 do if ids[i] then count += 1 end end
if count < 8 then
	warn("[WoundSheets] only " .. count .. " of 8 sheets uploaded; SpellData not changed. See ServerStorage.WoundSheetIds")
	return
end
local data = game:GetService("ReplicatedStorage"):FindFirstChild("SpellData")
assert(data, "ReplicatedStorage.SpellData missing")
local list = {}
for i = 1, 8 do list[i] = tostring(ids[i]) end
local src, hits = string.gsub(data.Source, "Sheets = {[%d%s,]*},", "Sheets = { " .. table.concat(list, ", ") .. " },", 1)
assert(hits == 1, "Sheets line not found in SpellData")
data.Source = src
print("[WoundSheets] 8 sheets uploaded, SpellData.Fx.Mend.Sheets = " .. table.concat(list, ", "))
