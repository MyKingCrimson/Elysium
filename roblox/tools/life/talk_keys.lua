-- Purpose: in a talk the number keys only pick a reply; they no longer also change the weapon or item in hand.
--   Studio, EDIT mode, once; safe to run again. In the repo already (InventoryClient, CombatClient).
-- Dependencies: StarterPlayerScripts, ElysiumUI.Overlay.Dialogue (LoreClient sets it). Report: ServerStorage.HeadFixReport.
local RS, report = game:GetService("StarterPlayer").StarterPlayerScripts, {}
local PATCHES = {
	{ [=[
InventoryClient]=], [=[
	if n and n <= ITEMS.BarSize and player.Character then
]=], [=[
replace]=], [=[
	if n and n <= ITEMS.BarSize and player.Character and not UI.Overlay.Dialogue then -- in a talk the numbers pick a reply
]=] },
	{ [=[
CombatClient]=], [=[
		if slot then remote:FireServer("Equip", WEAPONS.Order[slot]) end]=], [=[
replace]=], [=[
		local talking = require(game:GetService("ReplicatedStorage"):WaitForChild("ElysiumUI")).Overlay.Dialogue -- the numbers pick a reply
		if slot and not talking then remote:FireServer("Equip", WEAPONS.Order[slot]) end]=] },
}
for i, p in ipairs(PATCHES) do
	local module = RS:FindFirstChild(p[1])
	local src = module and module.Source or ""
	local a, b = string.find(src, p[2], 1, true)
	if string.find(src, p[4], 1, true) then
		table.insert(report, i .. " already in")
	elseif not a then
		table.insert(report, i .. " ANCHOR NOT FOUND in " .. p[1])
	else
		module.Source = string.sub(src, 1, if p[3] == "after" then b else a - 1) .. p[4] .. string.sub(src, if p[3] == "before" then a else b + 1)
		table.insert(report, i .. " patched " .. p[1])
	end
end
local out = game:GetService("ServerStorage"):FindFirstChild("HeadFixReport") or Instance.new("StringValue")
out.Name, out.Value, out.Parent = "HeadFixReport", table.concat(report, "\n"), game:GetService("ServerStorage")
