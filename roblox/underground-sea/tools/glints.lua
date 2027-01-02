-- 21_lamp_path.lua: lamp light on the dark water lies in uneven clumps, softer than the colonies, no longer in even stripes (tools/glints.py builds this). Edit mode; no uploads; safe to run again.
-- Writes BelowAir only, and only if it is as 12 or the sea's installer (1-12) left it. Stands alone: before or after 19 and 20. Undo: _G.BelowUndo = true, then run again.
--@BASE
local undo = _G.BelowUndo == true
_G.BelowUndo = nil
local function trim(s) return (string.gsub(s, "%s+$", "")) end
local OLD = trim([==[
@OLD]==])
local NEW = trim([==[
@NEW]==])
local air = RS:FindFirstChild("BelowAir")
assert(air, "the underground sea is not in this file")
local now = trim(air.Source)
if string.find(now, "sea + 0.55", 1, true) then -- the sea's own installer raised the foot of the beams from 0.55 to 1.3: whichever is here stays
	OLD, NEW = (string.gsub(OLD, "sea %+ 1%.3", "sea + 0.55")), (string.gsub(NEW, "sea %+ 1%.3", "sea + 0.55"))
end
if now ~= OLD and now ~= NEW then
	log("NOTHING CHANGED. Somebody has changed BelowAir since 12 and the sea's installer. Send this line to the underground sea.")
	return done("LampPath")
end
assert(loadstring(NEW, "BelowAir"))
local want = if undo then OLD else NEW
if now ~= want then air.Source = want .. "\n" end
log("lamp path: " .. (if now == want then "was so already" elseif undo then "taken back" else "written"))
return done("LampPath")
