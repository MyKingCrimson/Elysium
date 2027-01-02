-- Purpose: the lights in the resting Elder Mind's eyes, as in the picture approved on Dec 24: a small cold point far inside every eye. No uploads, no screen.
--   Seen in the stills of Jan 2: at rest only the deepest eye of each group kept a light (3 of 17), and the rims hid even those from where a player stands.
--   Now all seventeen keep one while it rests, a little brighter once an eye has found you, and each hangs as deep in its eye as it can and still be seen.
--   They still go out one by one as it shells up. No eyeballs; rims, dark insides and every other mindflayer stay as they are.
-- Dependencies: ReplicatedStorage.CreatureEyeLights, EyeCluster, ElderRestMotion, ElderRestRig. Run in Edit, never in Play. Safe to run twice; goes with install_creature_repairs_jan2.lua, in any order.
-- Public: MODE = "check" | "install" | "undo"; ends with a report. Save the place afterwards.
local MODE = "check"

local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local BACKUP = "ElderEyeLightsJan2Backup"
local log, bad = {}, 0
local function note(s) table.insert(log, s) end
local function fault(s) bad += 1 note("FAULT " .. s) end

-- { script, { old, new }... }; each old text stands there exactly once
local EDITS = {
	{ "CreatureEyeLights", {
		{ "rise: number, holder: Attachment?,", "rise: number, fore: CFrame, holder: Attachment?," },
		{ "rise = part.rise.Magnitude, holder = nil", "rise = part.rise.Magnitude, fore = CFrame.new(part.fore or Vector3.zero), holder = nil" },
		{ "ToObjectSpace(bone.TransformedWorldCFrame)", "ToObjectSpace(bone.TransformedWorldCFrame * lamp.fore)" },
		{ "\tFront = 0.45, -- how far before the floor of its eye it stands, in shares of its size\n",
			"\tFront = 0.45, -- how far before the floor of its eye it stands, in shares of its size; a part's `fore` brings it further up, where the rims would hide it\n" },
	} },
	{ "EyeCluster", {
		{ "wind: number?, lit: number?)\n", "wind: number?, lit: number?, rest: number?)\n" },
		{ "\t\t\tlocal glow = if found then CFG.Seen else calm\n",
			"\t\t\tif rest then calm = rest + CFG.RestBreath * math.sin(t * 2 * math.pi / CFG.Breath - i) end\n"
			.. "\t\t\tlocal glow = if found then math.max(CFG.Seen, (rest or 0) + CFG.RestSeen) else calm\n" },
		{ "\tSeen = 0.42, -- how much of its light an eye shows once it has found you\n",
			"\tSeen = 0.42, -- how much of its light an eye shows once it has found you\n"
			.. "\tRestBreath = 0.05, RestSeen = 0.16, -- where every eye keeps a light at rest (`rest`): how much it breathes, and how much more it shows once it has found you\n" },
		{ "-- lit: 1, or less as they go out: the last to notice first, the deepest last.\n",
			"-- lit: 1, or less as they go out: the last to notice first, the deepest last. rest: how much of its light every eye keeps with nobody near; nil: only the deepest do.\n" },
	} },
	{ "ElderRestMotion", {
		{ "nil, 0, 1 - MM.between(shelling, 0.2, 5))\n", "nil, 0, 1 - MM.between(shelling, 0.2, 5), CFG.EyesAtRest)\n" },
		{ "local CFG = {\n", "local CFG = {\n\tEyesAtRest = 0.42, -- how much of its light every eye shows while it rests\n" },
	} },
	{ "ElderRestRig", { -- fore: from the floor of the eye towards its rim
		{ "light = 1, rise = Vector3.new(-0.1183, 0.1332, -0.3494) }", "light = 1, rise = Vector3.new(-0.1183, 0.1332, -0.3494), fore = Vector3.new(-0.696, 0.800, -1.901) }" },
		{ "light = 2, rise = Vector3.new(-0.1179, 0.15, -0.2867) }", "light = 2, rise = Vector3.new(-0.1179, 0.15, -0.2867), fore = Vector3.new(-0.729, 0.973, -1.856) }" },
		{ "light = 3, rise = Vector3.new(-0.0139, 0.0915, -0.2628) }", "light = 3, rise = Vector3.new(-0.0139, 0.0915, -0.2628), fore = Vector3.new(-0.041, 0.390, -1.190) }" },
		{ "light = 4, rise = Vector3.new(-0.0198, 0.1317, -0.2163) }", "light = 4, rise = Vector3.new(-0.0198, 0.1317, -0.2163), fore = Vector3.new(-0.158, 0.882, -1.349) }" },
		{ "light = 5, rise = Vector3.new(-0.0622, 0.0748, -0.1229) }", "light = 5, rise = Vector3.new(-0.0622, 0.0748, -0.1229), fore = Vector3.new(-0.433, 0.540, -0.895) }" },
		{ "light = 6, rise = Vector3.new(-0.0271, 0.039, -0.1659) }", "light = 6, rise = Vector3.new(-0.0271, 0.039, -0.1659), fore = Vector3.new(-0.105, 0.170, -0.757) }" },
		{ "light = 7, rise = Vector3.new(-0.0406, 0.0406, -0.1483) }", "light = 7, rise = Vector3.new(-0.0406, 0.0406, -0.1483), fore = Vector3.new(-0.179, 0.190, -0.608) }" },
		{ "light = 8, rise = Vector3.new(-0.0273, 0.0966, -0.0948) }", "light = 8, rise = Vector3.new(-0.0273, 0.0966, -0.0948), fore = Vector3.new(-0.179, 0.679, -0.675) }" },
		{ "light = 9, rise = Vector3.new(-0.0155, 0.0437, -0.0626) }", "light = 9, rise = Vector3.new(-0.0155, 0.0437, -0.0626), fore = Vector3.new(-0.119, 0.317, -0.480) }" },
		{ "light = 10, rise = Vector3.new(-0.0012, 0.0242, -0.0888) }", "light = 10, rise = Vector3.new(-0.0012, 0.0242, -0.0888), fore = Vector3.new(-0.019, 0.105, -0.368) }" },
		{ "light = 11, rise = Vector3.new(0.0282, 0.0395, -0.1871) }", "light = 11, rise = Vector3.new(0.0282, 0.0395, -0.1871), fore = Vector3.new(0.122, 0.172, -0.844) }" },
		{ "light = 12, rise = Vector3.new(0.006, 0.0337, -0.1395) }", "light = 12, rise = Vector3.new(0.006, 0.0337, -0.1395), fore = Vector3.new(0.007, 0.152, -0.590) }" },
		{ "light = 13, rise = Vector3.new(0.0522, 0.0354, -0.0836) }", "light = 13, rise = Vector3.new(0.0522, 0.0354, -0.0836), fore = Vector3.new(0.352, 0.214, -0.540) }" },
		{ "light = 14, rise = Vector3.new(0.0057, 0.0212, -0.0531) }", "light = 14, rise = Vector3.new(0.0057, 0.0212, -0.0531), fore = Vector3.new(0.043, 0.157, -0.403) }" },
		{ "light = 15, rise = Vector3.new(-0.043, 0.0796, -0.1188) }", "light = 15, rise = Vector3.new(-0.043, 0.0796, -0.1188), fore = Vector3.new(-0.326, 0.576, -0.900) }" },
		{ "light = 16, rise = Vector3.new(-0.0635, 0.0415, -0.0848) }", "light = 16, rise = Vector3.new(-0.0635, 0.0415, -0.0848), fore = Vector3.new(-0.469, 0.334, -0.609) }" },
		{ "light = 17, rise = Vector3.new(0.0019, 0.0575, -0.0474) }", "light = 17, rise = Vector3.new(0.0019, 0.0575, -0.0474), fore = Vector3.new(0.018, 0.307, -0.254) }" },
		{ "rise: Vector3?, shut: Vector3?", "rise: Vector3?, fore: Vector3?, shut: Vector3?" },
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
	print("[ElysiumElderEyeLights] " .. text)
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
