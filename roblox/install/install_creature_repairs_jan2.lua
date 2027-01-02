-- Purpose: two repairs seen in the night stills of Jan 2. No uploads, no screen.
--   1. The eyes of the resting Elder Mind were open holes: between their rims one looked into the hollow hill and out of its back. It gets a dark inside behind
--      each group of eyes, moved with them; its hill, and the heads of the Cradle, the Stooper and the hunting Elder Mind (the same small gaps), show their inner side.
--   2. F2 offered the werewolf a second time as "a body on a practice dummy", so a bare figure stood in its legs. Only the Keeper rides a body; the list now says so.
-- Dependencies: ReplicatedStorage.Creatures, CreatureMeshes, AdminServer. Run in Edit, never in Play. Safe to run twice.
-- Public: MODE = "check" | "install" | "undo"; ends with a report. Save the place afterwards.
local MODE = "check"

local RS, SSS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService"), game:GetService("ServerStorage")
local BACKUP = "CreatureRepairsJan2Backup"
local log, bad = {}, 0
local function note(s) table.insert(log, s) end
local function fault(s) bad += 1 note("FAULT " .. s) end

-- 1. bodies
local INSIDE = { -- behind Around1 to Around3 at rest, from the root: clear of the rims and the hill, also while the hill draws itself in
	{ bone = "Around1", rest = CFrame.new(-11.0638, -5.1080, -16.6216, -0.9599, 0.1916, -0.2048, -0.0102, 0.7058, 0.7083, 0.2803, 0.6820, -0.6755), size = Vector3.new(24.38, 21.84, 1.68) },
	{ bone = "Around2", rest = CFrame.new(14.0890, -7.7952, -16.9871, -0.3286, -0.9183, 0.2210, -0.7688, 0.3960, 0.5022, -0.5486, -0.0049, -0.8360), size = Vector3.new(12.22, 15.63, 11.76) },
	{ bone = "Around3", rest = CFrame.new(-18.9112, 1.4548, -7.4188, -0.5772, -0.1362, -0.8052, -0.8007, -0.0992, 0.5908, -0.1603, 0.9857, -0.0518), size = Vector3.new(6.87, 2.64, 7.47) },
}
local DARK = Color3.fromRGB(9, 12, 14)
local DETAILS = { "Near", "Mid", "Far" }
local TWO_SIDED = { ElderRest = { "HillLeft", "HillRight" }, Cradle = { "Head" }, Stooper = { "Front" }, ElderWalker = { "Front" } } -- each with Mid and Far
local WOLVES = { "WolfHis", "WolfHers" }

-- 2. scripts: { path, { old, new }... }; each old text stands there exactly once
local EDITS = {
	{ "ReplicatedStorage.CreatureMeshes", RS:FindFirstChild("CreatureMeshes"), {
		{ "local function take(view: View, inst: Instance)\n",
			"-- [ElysiumInside] a stiff piece with the attribute Follows is carried by that bone: how far it is from rest, in the axes of the root\n"
			.. "local function carried(view: View, pose: { [string]: CFrame }, name: string?): CFrame\n"
			.. "\tlocal part = name and view.known[name]\n"
			.. "\tif not part then return CFrame.identity end\n"
			.. "\treturn carried(view, pose, part.parent) * CFrame.new(part.pivot) * (pose[name :: string] or CFrame.identity) * CFrame.new(-part.pivot)\n"
			.. "end\n\n"
			.. "local function carry(view: View, set: Set, pose: { [string]: CFrame })\n"
			.. "\tfor _, piece in set.pieces do -- the server lifts every weld once (CreatureService: toOrigin) and a rooted body is never placed: read it from a piece that stays\n"
			.. "\t\tlocal weld, rest = piece:FindFirstChild(\"ToRoot\"), piece:GetAttribute(\"Rest\")\n"
			.. "\t\tif not view.follows[piece] and weld and weld:IsA(\"Weld\") and typeof(rest) == \"CFrame\" then\n"
			.. "\t\t\tview.off = weld.C0 * rest:Inverse()\n"
			.. "\t\t\tbreak\n"
			.. "\t\tend\n"
			.. "\tend\n"
			.. "\tfor _, piece in set.pieces do\n"
			.. "\t\tlocal bone = view.follows[piece]\n"
			.. "\t\tlocal weld, rest = bone and piece:FindFirstChild(\"ToRoot\"), piece:GetAttribute(\"Rest\")\n"
			.. "\t\tif weld and weld:IsA(\"Weld\") and typeof(rest) == \"CFrame\" then weld.C0 = view.off * carried(view, pose, bone) * rest end\n"
			.. "\tend\n"
			.. "end\n\n"
			.. "local function take(view: View, inst: Instance)\n" },
		{ "\t\ttable.insert(set.pieces, inst)\n",
			"\t\ttable.insert(set.pieces, inst)\n"
			.. "\t\tlocal follows = inst:GetAttribute(\"Follows\") -- [ElysiumInside]\n"
			.. "\t\tif type(follows) == \"string\" then view.follows[inst] = follows end\n" },
		{ "\tfor _, shape in view.shapes do\n\t\tfor _, set in shape.sets do\n\t\t\tfor _, list in {",
			"\tview.follows[inst] = nil -- [ElysiumInside]\n\tfor _, shape in view.shapes do\n\t\tfor _, set in shape.sets do\n\t\t\tfor _, list in {" },
		{ "dark: number, faded: number, links: { RBXScriptConnection },\n}",
			"dark: number, faded: number, links: { RBXScriptConnection },\n\tfollows: { [Instance]: string }, off: CFrame, -- [ElysiumInside]\n}" },
		{ "tints = {}, dark = 0, faded = 0, links = {} }", "tints = {}, dark = 0, faded = 0, links = {}, follows = {}, off = CFrame.identity }" },
		{ "\t\tif bones.Light1 then eyes = bones end\n",
			"\t\tif bones.Light1 then eyes = bones end\n"
			.. "\t\tif next(view.follows) then carry(view, shape.sets[shape.detail], pose) end -- [ElysiumInside]\n" },
		{ "\tlocal off = root.CFrame:Inverse() * origin\n", "\tlocal off = root.CFrame:Inverse() * origin\n\tlocal last = view.off:Inverse() -- [ElysiumInside]\n\tview.off = off\n" },
		{ "then weld.C0 = off * rest end\n",
			"then weld.C0 = if view.follows[piece] then off * last * weld.C0 else off * rest end -- [ElysiumInside]\n" },
	} },
	{ "ServerScriptService.AdminServer", SSS:FindFirstChild("AdminServer"), {
		{ "if body:GetAttribute(\"BodyTag\") ~= \"CreatureBody\" then", "if body:GetAttribute(\"BodyTag\") == \"KeeperBody\" then" },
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

local bodies = RS:FindFirstChild("Creatures")
if game:GetService("RunService"):IsRunning() then fault("this runs in Edit, not in Play") end
if not bodies then fault("no ReplicatedStorage.Creatures") end

-- what each script becomes; nothing is written until all is well
local plans = {}
for _, edit in EDITS do
	local path, s, pairsOf = edit[1], edit[2], edit[3]
	if not s then fault("no " .. path) continue end
	local text, made, done, missing = s.Source, 0, 0, 0
	local crlf = string.find(text, "\r\n", 1, true) ~= nil
	if crlf then text = string.gsub(text, "\r\n", "\n") end
	for i, e in pairsOf do
		if count(text, e[2]) == 1 then done += 1
		elseif count(text, e[1]) == 1 then text = swap(text, e[1], e[2]) made += 1
		else missing += 1 note(("%s: place %d stands there %d times"):format(path, i, count(text, e[1]))) end
	end
	if crlf then text = string.gsub(text, "\n", "\r\n") end
	if missing > 0 then fault(path .. " is not the script this was written for") end
	if made > 0 then
		local f, err = true, nil
		if loadstring then f, err = loadstring(text) end
		if not f then fault(path .. " would not compile: " .. tostring(err)) end
	end
	note(("%s: %d of %d places to change, %d already in"):format(path, made, #pairsOf, done))
	table.insert(plans, { path = path, s = s, text = text, made = made })
end

local function meshes()
	local list = {}
	for kind, names in TWO_SIDED do
		local body = bodies and bodies:FindFirstChild(kind)
		if not body then fault("no body " .. kind) continue end
		for _, name in names do
			for _, detail in { "", "Mid", "Far" } do
				local mesh = body:FindFirstChild(name .. detail)
				if mesh and mesh:IsA("MeshPart") then table.insert(list, mesh) else fault("no mesh " .. kind .. "." .. name .. detail) end
			end
		end
	end
	return list
end
local shells = meshes()
local open = 0
for _, mesh in shells do if not mesh.DoubleSided then open += 1 end end
note(("%d meshes show their inner side, %d still to do"):format(#shells, open))
local rest = bodies and bodies:FindFirstChild("ElderRest")
if rest and not (rest:FindFirstChild("Eyes") and rest.Eyes:FindFirstChild("Around1", true)) then fault("ElderRest has no bone Around1") end
for _, name in WOLVES do
	local wolf = bodies and bodies:FindFirstChild(name)
	note(name .. ": " .. (if not wolf then "not in this place" else "BodyTag " .. tostring(wolf:GetAttribute("BodyTag"))))
end

local function inside(on)
	for _, old in rest:GetChildren() do
		if string.sub(old.Name, 1, 6) == "Inside" then old:Destroy() end
	end
	if not on then return 0 end
	local n = 0
	for i, one in INSIDE do
		for _, detail in DETAILS do
			local part = Instance.new("Part")
			part.Name = "Inside" .. i .. (if detail == "Near" then "" else detail)
			part.Size, part.Color, part.Material = one.size, DARK, Enum.Material.SmoothPlastic
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow, part.Massless = true, false, false, false, false, true
			part.Transparency = if detail == "Near" then 0 else 1
			part:SetAttribute("Detail", detail)
			part:SetAttribute("Rest", one.rest)
			part:SetAttribute("Follows", one.bone)
			local round = Instance.new("SpecialMesh")
			round.MeshType = Enum.MeshType.Sphere
			round.Parent = part
			local root = rest.Eyes.CFrame * (rest.Eyes:GetAttribute("Rest") :: CFrame):Inverse()
			part.CFrame = root * one.rest
			part.Parent = rest
			n += 1
		end
	end
	return n
end

local function finish()
	note(if bad > 0 then ("%d FAULTS, nothing was changed"):format(bad) else MODE .. " ok")
	local text = table.concat(log, "\n")
	print("[ElysiumCreatureRepairs] " .. text)
	return text
end

local backup = SS:FindFirstChild(BACKUP)
if MODE == "undo" then
	if not backup then return "no " .. BACKUP .. ", nothing to undo" end
	for _, edit in EDITS do -- only these places go back, so later changes in the same script stay
		local s = edit[2]
		if not s then continue end
		local text = s.Source
		local crlf = string.find(text, "\r\n", 1, true) ~= nil
		if crlf then text = string.gsub(text, "\r\n", "\n") end
		for i = #edit[3], 1, -1 do
			local e = edit[3][i]
			if count(text, e[2]) == 1 then text = swap(text, e[2], e[1]) end
		end
		s.Source = if crlf then (string.gsub(text, "\n", "\r\n")) else text
	end
	if rest then inside(false) end
	for _, mesh in shells do
		if backup:GetAttribute(mesh.Parent.Name .. "_" .. mesh.Name) == false then mesh.DoubleSided = false end
	end
	for _, name in WOLVES do
		local wolf = bodies and bodies:FindFirstChild(name)
		if wolf and backup:GetAttribute(name) == "none" then wolf:SetAttribute("BodyTag", nil) end
	end
	backup:Destroy()
	log = {}
	bad = 0
	note("the scripts, the dark insides and the wolves' tag are as they were")
	return finish()
end
if MODE ~= "install" or bad > 0 then return finish() end

if not backup then
	backup = Instance.new("Folder")
	backup.Name = BACKUP
	backup.Parent = SS
end
for _, mesh in shells do
	local key = mesh.Parent.Name .. "_" .. mesh.Name
	if backup:GetAttribute(key) == nil then backup:SetAttribute(key, mesh.DoubleSided == true) end
	mesh.DoubleSided = true
end
note(("%d dark pieces inside ElderRest"):format(inside(true)))
for _, name in WOLVES do
	local wolf = bodies:FindFirstChild(name)
	if wolf and wolf:GetAttribute("BodyTag") ~= "CreatureBody" then
		if backup:GetAttribute(name) == nil then backup:SetAttribute(name, wolf:GetAttribute("BodyTag") or "none") end
		wolf:SetAttribute("BodyTag", "CreatureBody")
		note(name .. ": tagged as a creature's own body")
	end
end
for _, plan in plans do
	if plan.made == 0 then continue end
	if not backup:FindFirstChild(plan.path) then
		local copy = plan.s:Clone()
		copy.Name = plan.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
	plan.s.Source = plan.text
	note("changed " .. plan.path)
end
return finish()
