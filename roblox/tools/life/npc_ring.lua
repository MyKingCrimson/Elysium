-- Purpose: townspeople and quest people no longer wear the Ringbearer's glowing ring (only players do).
--   Studio, EDIT mode, once; safe to run again. In the repo already (lore/server/NpcService.lua): the next install_lore.lua brings it too.
-- Dependencies: ServerScriptService.NpcService. Report: ServerStorage.HeadFixReport.
local RS, report = game:GetService("ServerScriptService"), {}
local PATCHES = {
	{ [=[
NpcService]=], [=[
local function quiet(hum: Humanoid)
]=], [=[
before]=], [=[
-- Dresses a body like a player, without the Ringbearer's ring: only players wear one, and ArmorVisuals always adds it.
local function dress(rig: Model, eq: any, look: any)
	ArmorVisuals.apply(rig, eq, look)
	local worn = rig:FindFirstChild(ArmorVisuals.CFG.ModelName)
	for _, name in ipairs({ "Ring1", "Ring1Gem" }) do
		local p = worn and worn:FindFirstChild(name)
		if p then
			p:Destroy()
		end
	end
end

]=] },
	{ [=[
NpcService]=], [=[
pcall(ArmorVisuals.apply, rig, equipmentFor(outfitId), clean)]=], [=[
replace]=], [=[
pcall(dress, rig, equipmentFor(outfitId), clean)]=] },
	{ [=[
NpcService]=], [=[
pcall(ArmorVisuals.apply, m, equipmentFor(def.outfit), look)]=], [=[
replace]=], [=[
pcall(dress, m, equipmentFor(def.outfit), look)]=] },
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
