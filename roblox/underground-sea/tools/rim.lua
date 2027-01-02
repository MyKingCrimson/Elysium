-- 20_rim_and_arch.lua: the ceiling's last two repairs (tools/rim.py builds this). Edit mode; nothing is uploaded; safe to run again.
-- 1 banks of mist over the rim of the field that hangs over the jetty's end (it showed as a black plate); 2 five hanging rocks close the gaps in the cave's arch, where blue corners of a colony were cut off.
-- Needs 19_one_vault.lua. Roof.Haze.Bright is left as it is. Undo: _G.BelowUndo = true, then run again (before the undo of 19).
--@BASE
local undo = _G.BelowUndo == true
_G.BelowUndo = nil
local function trim(s) return (string.gsub(s, "%s+$", "")) end
local OLD = trim([==[
@OLDROOF]==])
local NEW = trim([==[
@NEWROOF]==])
local VEIL = [==[
@VEIL]==]
local HAZE = "\t\tHaze = { On"
local home = workspace:FindFirstChild("Below")
local spur = home and home:FindFirstChild("Below_HearthSpur")
local roof = RS:FindFirstChild("BelowRoof")
assert(spur and roof, "the underground sea is not in this file")
local data = RS.Below.Source
local now = trim(roof.Source)
local i, j = string.find(data, VEIL, 1, true)

local function clear()
	local n = 0
	for _, d in spur:GetDescendants() do
		if d:GetAttribute("RimRock") then
			d.Parent = nil
			n += 1
		end
	end
	return n
end

if undo then
	if now == NEW then roof.Source = OLD .. "\n" end
	if i then RS.Below.Source = string.sub(data, 1, i - 1) .. string.sub(data, j + 1) end
	log(("taken back: mist %s, %d rocks gone"):format(if now == NEW then "gone" else "was not there", clear()))
	return done("RimAndArch")
end

-- look first
local other = {}
if now ~= OLD and now ~= NEW then table.insert(other, "BelowRoof") end
local at = string.find(data, HAZE, 1, true)
if not i and (not at or string.find(data, HAZE, at + 1, true) or string.find(data, "\t\tVeil = {", 1, true)) then table.insert(other, "Below.Roof") end
local from: MeshPart? = nil
local best = 60
for _, p in spur:GetDescendants() do
	if p:IsA("MeshPart") and string.find(p.Name, "HangRock1", 1, true) and not p:GetAttribute("RimRock") then
		local d = (p.Position - Vector3.new(-6042, -2883, 4000)).Magnitude
		if d < best then best, from = d, p end
	end
end
if not from or math.abs(from.Size.X - 51.6) > 2 or math.abs(from.Size.Y - 36.7) > 2 then table.insert(other, "the hanging rock to copy" .. (if from then " (" .. tostring(from.Size) .. ")" else "")) end
if #other > 0 then
	log("NOTHING CHANGED. Not as 19 left it: " .. table.concat(other, ", ") .. ". Send this line to the underground sea.")
	return done("RimAndArch")
end
local text = if i then data else string.sub(data, 1, at - 1) .. VEIL .. string.sub(data, at)
assert(loadstring(NEW, "BelowRoof"))
assert(loadstring(text, "Below"))
roof.Source = NEW .. "\n"
RS.Below.Source = text
log("mist over the rim: " .. (if now == NEW then "was there already" else "written") .. "; Haze.Bright is " .. tostring(string.match(text, "Haze = { On.-Bright = ([%d%.]+)")))

clear()
local src = from :: MeshPart
for n, r in { @ROCKS } do -- middle, turn, how large
	local c = src:Clone()
	c.Name = "MouthRock" .. n .. "__rock"
	c:SetAttribute("RimRock", true)
	c.Size = src.Size * (r[5] / 1.15)
	c.CFrame = CFrame.new(r[1], r[2], r[3]) * CFrame.Angles(0, math.rad(r[4]), 0) * src.CFrame.Rotation
	c.Parent = src.Parent
end
log("5 rocks hung in the arch")
log("rim and arch done")
return done("RimAndArch")
