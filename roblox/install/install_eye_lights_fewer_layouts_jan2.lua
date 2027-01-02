-- Purpose: ONLY IF 4-29 (install_elder_soft_lights_jan2.lua) costs frame time close to the resting Elder Mind: a light is laid out anew only when its size changed by more than one percent,
--   not every frame as it breathes. The look stays: all rings, same sizes. Goes for the eye lights of every creature. No uploads, no screen.
-- Dependencies: ReplicatedStorage.CreatureEyeLights. Run in Edit, never in Play. Safe to run twice; before or after 4-29.
-- Public: MODE = "check" | "install" | "undo"; ends with a report. Save the place afterwards.
local MODE = "check"

local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local BACKUP = "EyeLightsFewerLayoutsJan2Backup"
local log, bad = {}, 0
local function note(s) table.insert(log, s) end
local function fault(s) bad += 1 note("FAULT " .. s) end

-- { script, { old, new }... }; each old text stands there exactly once
local EDITS = {
	{ "CreatureEyeLights", {
		{ "\tFar = 160, -- studs\n", "\tFar = 160, -- studs\n\tStep = 0.01, -- a light is laid out anew once its size is this share away from what it was\n" },
		{ "\t\tgui.Size = UDim2.fromScale(size, size)\n", "\t\tif math.abs(gui.Size.X.Scale - size) > CFG.Step * size then gui.Size = UDim2.fromScale(size, size) end\n" },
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
	print("[ElysiumEyeLightsFewerLayouts] " .. text)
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
