-- S-1: stored old versions out of ServerStorage, and back again. Edit mode, Play stopped. Nothing is uploaded.
-- WAITS FOR THE OWNER'S YES. What comes out lives on in a separate file, a whole copy of the place.
-- MODE "check"  looks only: every folder on the list, its count, and what was added to it since the list was made
--      "label"  writes into every pointer (ObjectValue) which piece of the world it means: pointers die between files
--      "out"    takes the listed folders away. Needs ARCHIVE = the name of the saved copy, and "label" before it
--      "relink" after pasting a folder back from the separate file: its pointers find their pieces again
-- Order: check, label, save, File > Save a copy as "Elysium old versions 2jan.rbxl", out, save.
-- Back: open the separate file, copy the folder, paste it into ServerStorage, relink, then that folder's own undo script.
local MODE = MODE or "check"
local ARCHIVE = ARCHIVE or ""
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "STOP: this is not the playtest file: " .. game.Name end
if game:GetService("RunService"):IsRunning() then return "STOP: end Play first" end
local SS = game:GetService("ServerStorage")
local Http = game:GetService("HttpService")
-- name = things in it on 1 Jan 21:54. Only these, never a pattern: newer copies and everything a script still names stay.
local LIST = {
	GrownBefore = 24196,
	Auramvale_Old = 8353,
	SirensEnd_Old = 7614,
	Land_Wine_Before = 7388,
	LumengardCity_Old = 6909,
	Land_Pass_Before = 6772,
	VHQ_Removed = 6069,
	Land_Bridge_Before = 4794,
	WindingWaysOld = 4702,
	Land_Aurumvale_Before = 3946,
	CoinRoadOld = 3791,
	BridgeLand_Old = 2040,
	SouthSquareOld = 1933,
	Land_Siren_Before = 1730,
	Land_Ridge_Before = 1371,
	SirensEndOld = 930,
	WoodRepairOut = 722,
	LumengardGateBefore = 718,
	GreatFiveOld = 466,
	GateCorridorRemoved = 418,
	PT21_Removed = 389,
	HearthholmBefore = 248,
	WineRiver_Old = 246,
	TallVessinaOld = 190,
	StreetLeftovers_Old = 185,
	WallTestBefore = 121,
	TallGateOld = 104,
	OldBridge_Old = 75,
	TreesBefore = 35,
	LumengardCity2_Old = 30,
	WoodRepairOld = 14,
}
local REF, AT, KIND = "OldVersionPath", "OldVersionAt", "OldVersionKind"
local names = {}
for n in LIST do table.insert(names, n) end
table.sort(names, function(a, b) return LIST[a] > LIST[b] end)

local function folderOf(n)
	local found = nil
	for _, c in SS:GetChildren() do
		if c.Name == n then
			if found then return nil, "two folders have this name" end
			found = c
		end
	end
	return found, if found then nil else "not here"
end
local function pathOf(d)
	local p = {}
	while d and d ~= game do table.insert(p, 1, d.Name) d = d.Parent end
	return Http:JSONEncode(p), d == game
end
local function spot(d)
	if d:IsA("BasePart") then return d.Position elseif d:IsA("Model") then return d:GetPivot().Position end
	return nil
end
local kids = {} -- children by name, each parent read once
local function named(parent, n)
	local t = kids[parent]
	if not t then
		t = {}
		for _, c in parent:GetChildren() do
			if t[c.Name] then table.insert(t[c.Name], c) else t[c.Name] = { c } end
		end
		kids[parent] = t
	end
	return t[n] or {}
end
local function find(v)
	local now = { game }
	for _, n in Http:JSONDecode(v:GetAttribute(REF)) do
		local nxt = {}
		for _, p in now do for _, c in named(p, n) do table.insert(nxt, c) end end
		if #nxt == 0 then return nil end
		now = nxt
	end
	local at, kind, best, far = v:GetAttribute(AT), v:GetAttribute(KIND), nil, math.huge
	for _, c in now do
		if c.ClassName ~= kind then continue end
		local s = spot(c)
		local d = if at and s then (s - at).Magnitude else 0
		if d < far then best, far = c, d end
	end
	return if far <= 0.5 then best else nil -- moved or replaced since: better no pointer than a wrong one
end

local say, total, here, pointers, labelled, dead = {}, 0, {}, 0, 0, 0
for _, n in names do
	local f, why = folderOf(n)
	if not f then table.insert(say, n .. ": " .. tostring(why)) continue end
	local all = f:GetDescendants()
	here[n] = f
	total += #all + 1
	for _, d in all do
		if not d:IsA("ObjectValue") then continue end
		if d:GetAttribute(REF) then labelled += 1 elseif d.Value then pointers += 1 else dead += 1 end
	end
	table.insert(say, string.format("%s: %d things%s", n, #all + 1, if #all + 1 == LIST[n] then "" else string.format(" (the list says %d, LOOK FIRST)", LIST[n])))
end
-- does anything outside point into them?
local inside, outside = {}, {}
for n, f in here do inside[f] = n end
local function home(d)
	while d and d.Parent and d.Parent ~= SS do d = d.Parent end
	return if d and d.Parent == SS then inside[d] else nil
end
for _, root in { workspace, game:GetService("ReplicatedStorage"), SS } do
	for _, d in root:GetDescendants() do
		if d:IsA("ObjectValue") and d.Value and home(d.Value) and not home(d) then table.insert(outside, d:GetFullName() .. " -> " .. home(d.Value)) end
	end
end
local sum = string.format("%d things in %d folders; pointers to the world: %d without label, %d labelled, %d empty; used from outside: %d", total, #names, pointers, labelled, dead, #outside)
if MODE == "check" then return sum .. "\n" .. table.concat(say, "\n") .. (if #outside > 0 then "\nUSED: " .. table.concat(outside, "\n", 1, math.min(10, #outside)) else "") end

if MODE == "label" then
	local n, lost = 0, 0
	for _, f in here do
		for _, d in f:GetDescendants() do
			if d:IsA("ObjectValue") and d.Value and not d:GetAttribute(REF) then
				local path, whole = pathOf(d.Value)
				if not whole then lost += 1 continue end
				d:SetAttribute(REF, path)
				d:SetAttribute(KIND, d.Value.ClassName)
				local s = spot(d.Value)
				if s then d:SetAttribute(AT, s) end
				n += 1
			end
		end
	end
	return string.format("labelled: %d pointers, %d mean a piece that is no longer in the game. Save, then save a copy as the separate file", n, lost)
end

if MODE == "relink" then
	local n, no = 0, 0
	for _, f in here do
		for _, d in f:GetDescendants() do
			if d:IsA("ObjectValue") and not d.Value and d:GetAttribute(REF) then
				local t = find(d)
				if t then d.Value = t n += 1 else no += 1 end
			end
		end
	end
	return string.format("relinked: %d pointers, %d pieces not found (moved or replaced since)", n, no)
end

if MODE == "out" then
	if ARCHIVE == "" then return "STOP, nothing changed: save the separate file first and give its name in ARCHIVE" end
	if pointers > 0 then return "STOP, nothing changed: " .. pointers .. " pointers have no label, run label and save the separate file again" end
	if #outside > 0 then return "STOP, nothing changed: used from outside: " .. table.concat(outside, "\n", 1, math.min(10, #outside)) end
	local out = 0
	for _, f in here do f:Destroy() out += 1 end
	SS:SetAttribute("OldVersionsIn", ARCHIVE)
	return string.format("out: %d folders, %d things; they live on in %s. Save, close and open the file again before measuring memory", out, total, ARCHIVE)
end
return "STOP: unknown MODE " .. tostring(MODE)
