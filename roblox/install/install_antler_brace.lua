-- Elysium: the Aesir's antler without the lower end of its temple brace, for under a brow band or brim
-- (built by install/build_install_antler.py). Edit mode in Elysium Remake.rbxl, AFTER install_races_opencap.lua and after
-- importing antler_bare.fbx (3D Importer, two meshes, no pictures). Moves the two meshes into ReplicatedStorage.RaceParts and
-- patches RaceLookData and RaceBodies. Checks everything first and changes nothing if something is missing or different.
-- A second run changes nothing. Shows nothing until ArmorVisuals passes Graft = true to setCovered.
local RS = game:GetService("ReplicatedStorage")
local MESHES = { RacePart_Graft_AntlerBare_Iron = Vector3.new(0.5058, 0.4675, 0.4585), RacePart_Graft_AntlerBare_Gold = Vector3.new(0.474, 0.3964, 0.441) }
local EDITS = {
	{ "RaceLookData", [==[
								{ name = "RacePart_Graft_Antler_Gold", channel = "gold", size = { 0.474, 0.6631, 0.441 }, offset = { -0.5087, 0.4757, -0.24 } },
							},
]==],
[==[
								{ name = "RacePart_Graft_Antler_Gold", channel = "gold", size = { 0.474, 0.6631, 0.441 }, offset = { -0.5087, 0.4757, -0.24 } },
							},
							covered = {
								{ name = "RacePart_Graft_Antler_Part", channel = "part", size = { 1.035, 1.4901, 0.6159 }, offset = { -0.8649, 1.195, -0.3172 } },
								{ name = "RacePart_Graft_AntlerBare_Iron", channel = "iron", size = { 0.5058, 0.4675, 0.4585 }, offset = { -0.4395, 0.5095, -0.2458 } },
								{ name = "RacePart_Graft_AntlerBare_Gold", channel = "gold", size = { 0.474, 0.3964, 0.441 }, offset = { -0.5087, 0.609, -0.24 } },
							},
]==] },
	{ "RaceBodies", [==[
"OpenCap", "OpenCrown" },]==],
[==[
"OpenCap", "OpenCrown", "Graft" },]==] },
	{ "RaceBodies", [==[
				OTHER_POSE[shape.meshes[i].name] =]==],
[==[
				if hung.name == shape.meshes[i].name then continue end -- this channel looks the same in both
				OTHER_POSE[shape.meshes[i].name] =]==] },
	{ "RaceBodies", [==[
		for _, m in ipairs(shape and (if hung then shape.covered else shape.meshes) or {}) do
			local t = template(m.name)
]==],
[==[
		for j, m in ipairs(shape and (if hung then shape.covered else shape.meshes) or {}) do
			local t = template(m.name)
			if hung and not t then -- the second pose is not in the place yet
				m = shape.meshes[j]
				t = template(m.name)
			end
]==] },
}
local function stop(why) error("[ElysiumAntler] stopped, nothing changed: " .. why, 0) end
local folder = RS:FindFirstChild("RaceParts") or stop("no RaceParts")
local found = {}
for name, size in pairs(MESHES) do
	local p = folder:FindFirstChild(name) or workspace:FindFirstChild(name, true)
	if not (p and p:IsA("MeshPart")) then stop("import antler_bare.fbx first, missing " .. name) end
	if (p.Size.Unit - size.Unit).Magnitude > 0.03 then stop("wrong proportions (import axes?): " .. name) end
	found[name] = p
end
local source, changed = {}, 0
for i, e in ipairs(EDITS) do
	local m = RS:FindFirstChild(e[1]) or stop("no " .. e[1])
	local src = source[m] or string.gsub(m.Source, "\r", "")
	if not string.find(src, e[3], 1, true) then
		local a, b = string.find(src, e[2], 1, true)
		if not (a and b) then stop(("place %d in %s looks different (install_races_opencap.lua first?)"):format(i, e[1])) end
		src = string.sub(src, 1, a - 1) .. e[3] .. string.sub(src, b + 1)
		changed += 1
	end
	source[m] = src
end
for _, p in pairs(found) do
	local top = p.Parent
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = folder
	if top ~= folder and top ~= workspace and #top:GetChildren() == 0 then top:Destroy() end
end
if changed > 0 then
	for m, src in pairs(source) do m.Source = src end
end
print(("[ElysiumAntler] installed, %d of %d places changed"):format(changed, #EDITS))
