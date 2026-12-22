-- Elysium: ears stay in sight under open caps. Run once in Edit mode in Elysium Remake.rbxl.
-- Changes ReplicatedStorage.RaceBodies only (races of Dec 22 must be in the place): no uploads, no imports, no other
-- script. Works before or after the hair and creator installs. A second run changes nothing. Nothing looks different
-- until ArmorVisuals passes OpenCap to RaceBodies.setCovered. It prints what it did.
local m = game:GetService("ReplicatedStorage"):FindFirstChild("RaceBodies")
if not m then error("[ElysiumRaces] stopped, nothing changed: RaceBodies is not in this place", 0) end
local EDITS = {
	{ [==[
	CoverKeys = { "LeftLowerArm", "RightLowerArm", "Tusks", "Ruff", "Tail", "Torso" },
]==],
[==[
	CoverKeys = { "LeftLowerArm", "RightLowerArm", "Tusks", "Ruff", "Tail", "Torso", "OpenCap" },
	-- OpenCap = the helmet is an open cap: these slots stay in sight although it hides the hair
	ShowUnderOpenCap = { Ears = true },
]==] },
	{ [==[
	if p:GetAttribute("HideUnderHelm") == true and char:GetAttribute(CFG.HeadCoveredAttr) == true then return true end
]==],
[==[
	if p:GetAttribute("HideUnderHelm") == true and char:GetAttribute(CFG.HeadCoveredAttr) == true then
		local open = CFG.ShowUnderOpenCap[p:GetAttribute("RaceSlot")] and char:GetAttribute(CFG.CoveredAttr .. "OpenCap") == true
		if not open then return true end
	end
]==] },
	{ [==[
-- changes to it, as a new part in the same slot.
]==],
[==[
-- changes to it, as a new part in the same slot. OpenCap = the helmet leaves the ears free. Call it after
-- ElysiumHeadCovered is set.
]==] },
	{ [==[
		if p:GetAttribute("HideUnder") then p.Transparency = if isCovered(char, p) then 1 else 0 end
]==],
[==[
		if p:GetAttribute("HideUnder") or p:GetAttribute("HideUnderHelm") then p.Transparency = if isCovered(char, p) then 1 else 0 end
]==] },
}
local src = string.gsub(m.Source, "\r", "")
if string.find(src, "ShowUnderOpenCap", 1, true) then
	print("[ElysiumRaces] open caps: already in, nothing changed")
	return
end
for i, e in ipairs(EDITS) do
	local a, b = string.find(src, e[1], 1, true)
	if not (a and b) then error(("[ElysiumRaces] stopped, nothing changed: place %d in RaceBodies looks different"):format(i), 0) end
	src = string.sub(src, 1, a - 1) .. e[2] .. string.sub(src, b + 1)
end
m.Source = src
print("[ElysiumRaces] open caps: RaceBodies patched")
