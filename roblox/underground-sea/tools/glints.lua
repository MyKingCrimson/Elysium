-- 21_lamp_path.lua: lamp light on the dark water lies in uneven clumps, softer than the colonies, no longer in even stripes (tools/glints.py builds this). Edit mode; no uploads; safe to run again.
-- Writes BelowAir only, and only if it is as 12 left it. Stands alone: before or after 19 and 20. Undo: _G.BelowUndo = true, then run again.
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
if now ~= OLD and now ~= NEW then
	log("NOTHING CHANGED. Somebody has changed BelowAir since 12. Send this line to the underground sea.")
	return done("LampPath")
end
assert(loadstring(NEW, "BelowAir"))
local want = if undo then OLD else NEW
if now ~= want then air.Source = want .. "\n" end
log("lamp path: " .. (if now == want then "was so already" elseif undo then "taken back" else "written"))
return done("LampPath")
