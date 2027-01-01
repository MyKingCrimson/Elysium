-- after install_vessina_repair: two hollows of StuckPlaces are good ground now, so the safety net must not pull anybody away there. Edit mode, playtest file. MODE "check" | "build" | "undo"
local MODE = MODE or "check"
assert(string.find(string.lower(game.Name), "playtest"), "not the playtest file, nothing done")
local m = game:GetService("ServerScriptService").StuckPlaces
local keep = game:GetService("ServerStorage"):FindFirstChild("StuckPlacesBeforeVessina")
if MODE == "undo" then
	assert(keep, "nothing to undo")
	m.Source = keep.Source
	keep:Destroy()
	return "StuckPlaces is as it was"
end
assert(not keep, "was done already")
local out, gone = {}, {}
for _, line in m.Source:split("\n") do
	local x, z = line:match("^(%-?%d+) %-?%d+ (%-?%d+) %-?%d+ %-?%d+ ")
	if x and ((x == "-5468" and z == "2525") or (x == "-5253" and z == "2530")) then
		table.insert(gone, x .. "," .. z)
	else
		table.insert(out, line)
	end
end
assert(#gone == 2, "found " .. #gone .. " of the 2 entries, nothing done")
if MODE ~= "build" then
	return "found both"
end
local copy = m:Clone()
copy.Name = "StuckPlacesBeforeVessina"
copy.Parent = game:GetService("ServerStorage")
m.Source = table.concat(out, "\n")
return "taken out: " .. table.concat(gone, " ")
