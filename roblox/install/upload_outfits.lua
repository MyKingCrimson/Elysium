-- Purpose: uploads the drawn outfits' sheets (<Key>Shirt.png, <Key>Legs.png) and writes their ids into ReplicatedStorage.OutfitSheets, which BodyCloth reads.
-- Dependencies: Studio, Edit mode, command bar; the PNG files on this computer (project files item-textures/wardrobe/sheets and roblox/assets/cloth/under).
-- Public API: none. Safe to run again: sheets that already have an id are skipped, so a broken run goes on where it stopped.
local RS = game:GetService("ReplicatedStorage")
local AssetService = game:GetService("AssetService")
local files = game:GetService("StudioService"):PromptImportFiles({ "png" }) or {}

local module = RS:FindFirstChild("OutfitSheets") or Instance.new("ModuleScript")
module.Name = "OutfitSheets"
local ids: { [string]: number } = {}
for name, id in string.gmatch(module.Source, "\t([%w_]+) = (%d+),") do ids[name] = tonumber(id) :: number end

local function save()
	local names = {}
	for name in pairs(ids) do table.insert(names, name) end
	table.sort(names)
	local lines = { "--!strict", "-- OutfitSheets: uploaded sheet ids of the drawn outfits, by sheet name.", "-- Dependencies: none (data, written by install/upload_outfits.lua).",
		"-- Public API: the table { [sheet name] = asset id }, read by BodyCloth.", "return {" }
	for _, name in ipairs(names) do table.insert(lines, ("\t%s = %d,"):format(name, ids[name])) end
	table.insert(lines, "}\n")
	module.Source = table.concat(lines, "\n")
	module.Parent = RS
end

local done, failed = 0, {}
for _, file in ipairs(files) do
	local name = string.gsub(file.Name, "%.png$", "")
	if not ids[name] then
		local ok, result, id = pcall(function()
			local image = AssetService:CreateEditableImageAsync(Content.fromUri(file:GetTemporaryId()))
			return AssetService:CreateAssetAsync(image, Enum.AssetType.Image, { Name = "Elysium cloth " .. name, Description = "Elysium drawn clothing" })
		end)
		if ok and result == Enum.CreateAssetResult.Success and type(id) == "number" then
			ids[name] = id
			done += 1
			save() -- after every sheet, so nothing is uploaded twice
		else
			table.insert(failed, name .. ": " .. tostring(result))
			if #failed >= 3 then break end -- a limit or a refusal: stop and look, do not press on
		end
	end
end
print(("[OutfitUpload] %d uploaded now, %d failed"):format(done, #failed), table.concat(failed, "; "))
