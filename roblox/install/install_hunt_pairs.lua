-- Elysium: the female hunting hats in ArmorVisuals (hair, ears) and the hunting coats in its tail list. Edit mode. Safe to run again.
-- Dependencies: ReplicatedStorage.ArmorVisuals with the female helms' tables (install_haircaps.lua). Run after install_cloth_sim.lua.
-- Public API: none; writes ServerStorage.HuntPairsReport.
local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local target, lines = RS:FindFirstChild("ArmorVisuals"), {}

local function patch(label: string, find: string, replace: string)
	if not target then table.insert(lines, label .. ": SCRIPT MISSING") return end
	local source = target.Source
	if string.find(source, replace, 1, true) then table.insert(lines, label .. ": already in place") return end
	local a, b = string.find(source, find, 1, true)
	if not a then table.insert(lines, label .. ": NOT APPLIED (the place differs here)") return end
	target.Source = string.sub(source, 1, a - 1) .. replace .. string.sub(source, b + 1)
	table.insert(lines, label .. ": applied")
end

patch("open hats", 'VanguardLady = "cap", WarlordLady = "deep" }',
	'VanguardLady = "cap", WarlordLady = "deep",\n\tDeerLady = "cap", MoonmarkedLady = "cap", HareLady = "deep", BoarLady = "deep", BearLady = "deep" }')
patch("ears", 'IronLady = "ears", WayfarerLady = true }',
	'IronLady = "ears", WayfarerLady = true,\n\tDeerLady = "ears", MoonmarkedLady = "ears" }')
patch("coats over tails", "CrestCoat = true, BannerCoat = true }",
	"CrestCoat = true, BannerCoat = true,\n\tHareCoat = true, DeerCoat = true, BoarCoat = true, BearCoat = true, MoonCoat = true,\n"
	.. "\tRiderTails = true, FawnTunic = true, BeaterJacket = true, ClawCoat = true, BearPelt = true, CrescentCoat = true }")

local report = SS:FindFirstChild("HuntPairsReport") or Instance.new("StringValue")
report.Name = "HuntPairsReport"
report.Value = table.concat(lines, "\n")
report.Parent = SS
print(report.Value)
