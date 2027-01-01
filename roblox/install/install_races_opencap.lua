-- Elysium: ears stay in sight under open caps, race parts stay hidden under face items. Run once in Edit mode in Elysium Remake.rbxl.
-- Changes ReplicatedStorage.RaceBodies only (races of Dec 22 must be in the place): no uploads, no imports, no other
-- script. Works before or after the hair and creator installs. A second run changes nothing. Nothing looks different
-- until ArmorVisuals passes OpenCap and OpenCrown to setCovered or a face item sets UnderFaceItem. It prints what it did.
local m = game:GetService("ReplicatedStorage"):FindFirstChild("RaceBodies")
if not m then error("[ElysiumRaces] stopped, nothing changed: RaceBodies is not in this place", 0) end
local EDITS = {
	{ [==[
local function isCovered(char: Model, p: Instance): boolean
]==],
[==[
local function isCovered(char: Model, p: Instance): boolean
	if p:GetAttribute("UnderFaceItem") == true then return true end -- a face item is worn over it
]==] },
	{ [==[
	CoverKeys = { "LeftLowerArm", "RightLowerArm", "Tusks", "Ruff", "Tail", "Torso" },
]==],
[==[
	CoverKeys = { "LeftLowerArm", "RightLowerArm", "Tusks", "Ruff", "Tail", "Torso", "OpenCap", "OpenCrown" },
	-- slots that stay in sight although the helmet hides the hair, and the cover key that says so:
	-- OpenCap = the ears are free, OpenCrown = nothing stands where the horns grow
	ShowUnderOpenCap = { Ears = "OpenCap", Horns = "OpenCrown", Growth = "OpenCrown", Graft = "OpenCrown" },
]==] },
	{ [==[
	if p:GetAttribute("HideUnderHelm") == true and char:GetAttribute(CFG.HeadCoveredAttr) == true then return true end
]==],
[==[
	if p:GetAttribute("HideUnderHelm") == true and char:GetAttribute(CFG.HeadCoveredAttr) == true then
		local key = CFG.ShowUnderOpenCap[p:GetAttribute("RaceSlot")]
		if not (key and char:GetAttribute(CFG.CoveredAttr .. key) == true) then return true end
	end
]==] },
	{ [==[
-- changes to it, as a new part in the same slot.
]==],
[==[
-- changes to it, as a new part in the same slot. OpenCap = the helmet leaves the ears free, OpenCrown the
-- horns. Call it after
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
local changed = 0
for i, e in ipairs(EDITS) do
	if not string.find(src, e[2], 1, true) then
		local a, b = string.find(src, e[1], 1, true)
		if not (a and b) then error(("[ElysiumRaces] stopped, nothing changed: place %d in RaceBodies looks different"):format(i), 0) end
		src = string.sub(src, 1, a - 1) .. e[2] .. string.sub(src, b + 1)
		changed += 1
	end
end
if changed > 0 then m.Source = src end
print(("[ElysiumRaces] open caps and face items: %d of %d places changed in RaceBodies"):format(changed, #EDITS))
