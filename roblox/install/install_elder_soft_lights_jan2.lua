-- Purpose: softer lights in the resting Elder Mind's eyes: a small bright heart that fades out into the dark of the eye, where a flat hard disc stood. No uploads, no screen.
--   Seen in the stills of Jan 2 (picture-round/out/r-elder-rest-eyes-night.jpg against r-elder-rest-eyes-night-proposal.jpg).
--   Only the resting Elder Mind: its eyes are the only ones with a `fore` (install_elder_eye_lights_jan2.lua, 4-28). Places, sizes and brightness stay as they are,
--   and every other mindflayer keeps its lights exactly as they were.
-- Dependencies: ReplicatedStorage.CreatureEyeLights as 4-28 left it. Run in Edit, never in Play. Safe to run twice. 4-28 can be run again or undone with this in place.
-- Public: MODE = "check" | "install" | "undo"; ends with a report. Save the place afterwards.
local MODE = "check"

local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local BACKUP = "ElderSoftLightsJan2Backup"
local log, bad = {}, 0
local function note(s) table.insert(log, s) end
local function fault(s) bad += 1 note("FAULT " .. s) end

-- { script, { old, new }... }; each old text stands there exactly once
local EDITS = {
	{ "CreatureEyeLights", {
		{ "\tMost = 60, -- kept ready in the pool\n}\n",
			"\tMost = 60, -- kept ready in the pool\n"
			.. "\tSoft = { { 1, 0.93 }, { 0.78, 0.9 }, { 0.58, 0.84 }, { 0.4, 0.7 }, { 0.26, 0.35 }, { 0.15, 0 } }, -- a soft light, for eyes with a `fore`: rings from the outside in, { share of the whole, how clear }\n"
			.. "\tCold = 0.3, MostSoft = 34, -- how far a soft light goes from ink towards tide; two creatures' worth kept ready\n}\n" },
		{ "type Lamp = { name: string, size: number,", "type Lamp = { name: string, soft: boolean, size: number," },
		{ "local function round(share: number, clear: number): Frame\n", "local function round(share: number, clear: number, colour: Color3?): Frame\n" },
		{ "dot.BorderSizePixel = Theme.Color.Ink, clear, 0\n", "dot.BorderSizePixel = colour or Theme.Color.Ink, clear, 0\n" },
		{ "local pool = POOL.new(function(): Instance\n\tlocal holder", "local function point(): (Attachment, BillboardGui)\n\tlocal holder" },
		{ "\tround(1, CFG.Haze).Parent = gui\n\tround(CFG.Core, 0).Parent = gui\n\tgui.Parent = holder\n\treturn holder\nend, CFG.Most)\n",
			"\tgui.Parent = holder\n\treturn holder, gui\nend\n\n"
			.. "local plain = POOL.new(function(): Instance\n\tlocal holder, gui = point()\n\tround(1, CFG.Haze).Parent = gui\n\tround(CFG.Core, 0).Parent = gui\n\treturn holder\nend, CFG.Most)\n\n"
			.. "local soft = POOL.new(function(): Instance\n\tlocal holder, gui = point()\n\tlocal colour = Theme.Color.Ink:Lerp(Theme.Color.Tide, CFG.Cold)\n"
			.. "\tfor i, ring in CFG.Soft do\n\t\tlocal dot = round(ring[1], ring[2], colour)\n\t\tdot.ZIndex = i\n\t\tdot.Parent = gui\n\tend\n\treturn holder\nend, CFG.MostSoft)\n" },
		{ "then pool:give(holder) else", "then (if lamp.soft then soft else plain):give(holder) else" },
		{ "{ name = name, size =", "{ name = name, soft = part.fore ~= nil, size =" },
		{ "holder = pool:take() :: Attachment\n", "holder = (if lamp.soft then soft else plain):take() :: Attachment\n" },
	} },
}

local function count(text, piece)
	local n, at = 0, 1
	while true do
		local a, b = string.find(text, piece, at, true)
		if not a then return n end
		n, at = n + 1, b + 1
	end
end
local function swap(text, old, new)
	local a, b = string.find(text, old, 1, true)
	return string.sub(text, 1, a - 1) .. new .. string.sub(text, b + 1)
end
local function finish()
	note(if bad > 0 then ("%d FAULTS, nothing was changed"):format(bad) else MODE .. " ok")
	local text = table.concat(log, "\n")
	print("[ElysiumElderSoftLights] " .. text)
	return text
end

if game:GetService("RunService"):IsRunning() then fault("this runs in Edit, not in Play") end
local back = MODE == "undo"
local backup = SS:FindFirstChild(BACKUP)

-- what each script becomes; nothing is written until all is well. Undo takes only these places back, so later changes in the same script stay.
local plans = {}
for _, edit in EDITS do
	local name, pairsOf = edit[1], edit[2]
	local s = RS:FindFirstChild(name)
	if not s then fault("no ReplicatedStorage." .. name) continue end
	local text, made, done, missing = s.Source, 0, 0, 0
	local crlf = string.find(text, "\r\n", 1, true) ~= nil
	if crlf then text = string.gsub(text, "\r\n", "\n") end
	for i, e in pairsOf do
		local from, to = if back then e[2] else e[1], if back then e[1] else e[2]
		local new = count(text, e[2]) -- an old text may be a part of its new one: look for the new one first
		if (new == 1) ~= back then done += 1
		elseif count(text, from) == 1 then text = swap(text, from, to) made += 1
		else missing += 1 note(("%s: place %d stands there %d times"):format(name, i, count(text, from))) end
	end
	if crlf then text = string.gsub(text, "\n", "\r\n") end
	if missing > 0 then fault(name .. " is not the script this was written for") end
	if made > 0 and loadstring then
		local f, err = loadstring(text)
		if not f then fault(name .. " would not compile: " .. tostring(err)) end
	end
	note(("%s: %d of %d places to change, %d already so"):format(name, made, #pairsOf, done))
	table.insert(plans, { name = name, s = s, text = text, made = made })
end
if MODE == "check" or bad > 0 then return finish() end

if not back and not backup then
	backup = Instance.new("Folder")
	backup.Name = BACKUP
	backup.Parent = SS
end
for _, plan in plans do
	if plan.made == 0 then continue end
	if not back and not backup:FindFirstChild(plan.name) then
		local copy = plan.s:Clone()
		copy.Parent = backup
	end
	plan.s.Source = plan.text
	note("changed " .. plan.name)
end
if back and backup then backup:Destroy() end
return finish()
