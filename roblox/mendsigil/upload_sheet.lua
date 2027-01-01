-- Elysium Mend sigil: uploads MendSigilSheet.png (white masks, no red, nothing gory) and writes its id into
-- ReplicatedStorage.SpellData's Fx.Sigil.Sheet. Run from the command bar in Edit mode, after install_mend_sigil.lua.
-- One upload only. On any moderation notice stop, and do not run it again. The id is kept in ServerStorage.MendSigilSheetId.
local ServerStorage = game:GetService("ServerStorage")
local AssetService = game:GetService("AssetService")
local data = game:GetService("ReplicatedStorage"):FindFirstChild("SpellData")
assert(data and string.find(data.Source, "\t\t\tSheet = %d+,"), "run install_mend_sigil.lua first")
local kept = ServerStorage:FindFirstChild("MendSigilSheetId")
if not kept then
	local file = game:GetService("StudioService"):PromptImportFile({ "png" })
	assert(file and file.Name == "MendSigilSheet.png", "pick MendSigilSheet.png")
	local image = AssetService:CreateEditableImageAsync(Content.fromUri(file:GetTemporaryId()))
	local result, id = AssetService:CreateAssetAsync(image, Enum.AssetType.Image, { Name = "Elysium cuneiform seal", Description = "White cuneiform signs, star and ring" })
	assert(result == Enum.CreateAssetResult.Success, "upload failed: " .. tostring(result))
	kept = Instance.new("StringValue")
	kept.Name = "MendSigilSheetId"
	kept.Value = tostring(id)
	kept.Parent = ServerStorage
end
local source, hits = string.gsub(data.Source, "\t\t\tSheet = %d+,", "\t\t\tSheet = " .. kept.Value .. ",", 1)
assert(hits == 1, "Sheet line not found in SpellData")
data.Source = source
print("[MendSigil] SpellData.Fx.Sigil.Sheet = " .. kept.Value)
