-- Elysium: whole faces while a picture does not load (built by install/build_install_face_guard.py).
-- Run once in Edit mode in Elysium Remake.rbxl. No uploads, no imports. Writes ReplicatedStorage.FaceGuard and
-- StarterPlayerScripts.FaceGuardClient and patches five places in RaceBodies; any order with the other installers.
-- It checks everything first and changes nothing if a place looks different. A second run changes nothing.
local RS = game:GetService("ReplicatedStorage")
local race = RS:FindFirstChild("RaceBodies")
if not race then error("[ElysiumFaceGuard] stopped, nothing changed: RaceBodies is not in this place", 0) end
local EDITS = {
	{ [==[
	LitEye = 235 / 255,]==],
[==[
	FaceTag = "ElysiumDrawnFace", -- [ElysiumFaceBake] on every drawn head, for FaceBake and FaceGuard
	LitEye = 235 / 255,]==] },
	{ [==[
	FaceTag = "ElysiumDrawnFace", -- [ElysiumFaceBake] on every drawn head, for FaceBake and FaceGuard
]==],
[==[
	-- [ElysiumFaceGuard] FaceGuard (client) shows the first of these that is not the own face while a picture does not load
	StandInFaces = { "Steady", "Gentle" },
	StandInAttr = "StandIn", -- + layer: picture id
	StandInColorAttr = "StandInColor", -- + layer: its dye
	FaceTag = "ElysiumDrawnFace", -- [ElysiumFaceBake] on every drawn head, for FaceBake and FaceGuard
]==] },
	{ [==[
-- The old face: two eye parts]==],
[==[
-- [ElysiumFaceGuard] writes the stand-in face on the head, so that a client can show it without knowing the look
local function standInFace(head: BasePart, r: any, l: any)
	local other = table.clone(l)
	other.face = if l.face == CFG.StandInFaces[1] then CFG.StandInFaces[2] else CFG.StandInFaces[1]
	for _, f in ipairs(r.faces) do
		local id = if f.style then imageId(imageName(r, other, f)) else 0
		if id ~= 0 then
			head:SetAttribute(CFG.StandInAttr .. f.layer, id)
			head:SetAttribute(CFG.StandInColorAttr .. f.layer, layerColor(r, other, f.tint))
		end
	end
end

-- The old face: two eye parts]==] },
	{ [==[
		eyeTargets(char, surface, r, l)
]==],
[==[
		CollectionService:AddTag(surface, CFG.FaceTag) -- [ElysiumFaceBake]
		eyeTargets(char, surface, r, l)
]==] },
	{ [==[
		CollectionService:AddTag(surface, CFG.FaceTag) -- [ElysiumFaceBake]
]==],
[==[
		standInFace(surface, r, l) -- [ElysiumFaceGuard]
		CollectionService:AddTag(surface, CFG.FaceTag) -- [ElysiumFaceBake]
]==] },
}
local src, changed = string.gsub(race.Source, "\r", ""), 0
for i, e in ipairs(EDITS) do
	if not string.find(src, e[2], 1, true) then
		local a, b = string.find(src, e[1], 1, true)
		if not (a and b) then error(("[ElysiumFaceGuard] stopped, nothing changed: place %d in RaceBodies looks different"):format(i), 0) end
		src = string.sub(src, 1, a - 1) .. e[2] .. string.sub(src, b + 1)
		changed += 1
	end
end
local function write(class, name, parent, source)
	local s = parent:FindFirstChild(name) or Instance.new(class)
	s.Name = name
	if s.Source ~= source then s.Source = source end
	s.Parent = parent
end
if changed > 0 then race.Source = src end
write("ModuleScript", "FaceGuard", RS, [==[
--!strict
-- Purpose: no player ever sees an empty face. When a face picture does not load on this client it is asked for again, and
--   meanwhile the head shows a whole common face; if that fails too, plain eyes. Local and visual only: nothing is saved or sent.
-- Dependencies: RaceBodies (tags the drawn head with CFG.FaceTag and writes the stand-in pictures on it as attributes).
-- API: FaceGuard.start(), FaceGuard.stop(), FaceGuard.failed() -> pictures that do not load now.
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RACE = (require(ReplicatedStorage:WaitForChild("RaceBodies")) :: any).CFG

local FaceGuard = {}

FaceGuard.CFG = {
	Retry = { 0, 2, 10, 60 }, -- seconds before each new try; the stand-in shows from the first try that fails
}

type Picture = { failed: boolean, trying: boolean, faces: { [any]: boolean }, link: RBXScriptConnection? }
type Face = {
	surface: BasePart,
	own: { [string]: { decal: Decal, texture: string, color: Color3 } }, -- by layer
	added: { Decal }, -- layers only the stand-in has
	mode: string, -- "own", "standIn" or "plain"
	link: RBXScriptConnection?,
}

local pictures: { [string]: Picture } = {}
local faces: { [Instance]: Face } = {}
local links: { RBXScriptConnection } = {}

local function standInOf(face: Face, layer: string): (string?, Color3?)
	local id = face.surface:GetAttribute(RACE.StandInAttr .. layer)
	if not id then return nil, nil end
	return "rbxassetid://" .. tostring(id), face.surface:GetAttribute(RACE.StandInColorAttr .. layer) :: any
end

local function isFailed(texture: string?): boolean
	local p = texture and pictures[texture]
	return p ~= nil and (p :: Picture).failed
end

local use: (Face, string) -> ()

-- plain eyes: the invisible eye targets of RaceBodies, made visible on this client
local function plainEyes(face: Face, on: boolean)
	local char = face.surface:FindFirstAncestorWhichIsA("Model")
	while char and not char:FindFirstChild("ElysiumFace") do char = char:FindFirstAncestorWhichIsA("Model") end
	for _, eye in ipairs(char and (char :: any).ElysiumFace:GetChildren() or {}) do
		if eye:IsA("BasePart") then eye.Transparency = if on then 0 else 1 end
	end
end

local function show(face: Face, mode: string)
	if face.mode == mode then return end
	if face.mode == "plain" or mode == "plain" then plainEyes(face, mode == "plain") end
	face.mode = mode
	for _, d in ipairs(face.added) do d:Destroy() end
	table.clear(face.added)
	for layer, own in pairs(face.own) do
		local texture, color = own.texture, own.color
		if mode == "standIn" then
			local other, dye = standInOf(face, layer)
			if other then texture, color = other, dye or color end
		end
		own.decal.Texture, own.decal.Color3 = texture, color
	end
	if mode ~= "standIn" then return end
	for i, layer in ipairs(RACE.FaceOrder) do
		local texture, color = standInOf(face, layer)
		if texture and not face.own[layer] then
			local d = Instance.new("Decal")
			d.Name = RACE.FacePrefix .. layer
			d.Face, d.ZIndex, d.Texture, d.Color3 = Enum.NormalId.Front, i, texture, color or Color3.new(1, 1, 1)
			table.insert(face.added, d)
			d.Parent = face.surface
		end
	end
end

-- Only the pictures of the rolled face count: without a marking or an extra a face is still whole.
local function settle(face: Face)
	local missing, noStandIn = false, false
	for layer, own in pairs(face.own) do
		missing = missing or (standInOf(face, layer) ~= nil and isFailed(own.texture))
	end
	if missing then
		for _, layer in ipairs(RACE.FaceOrder) do
			local texture = standInOf(face, layer)
			if texture then
				use(face, texture) -- from now on it is watched too
				noStandIn = noStandIn or isFailed(texture)
			end
		end
	end
	show(face, if not missing then "own" elseif noStandIn then "plain" else "standIn")
end

-- the engine only draws a picture that came late once the property is written again
local function redraw(face: Face, texture: string)
	for _, d in ipairs(face.surface:GetChildren()) do
		if d:IsA("Decal") and d.Texture == texture then
			d.Texture = ""
			d.Texture = texture
		end
	end
end

local function retry(texture: string, p: Picture)
	if p.trying then return end
	p.trying = true
	for _, delay in ipairs(FaceGuard.CFG.Retry) do
		if delay > 0 then task.wait(delay) end
		if pictures[texture] ~= p then return end -- nobody shows it any more
		local good = false
		pcall(function()
			ContentProvider:PreloadAsync({ texture } :: any, function(_, status) good = status == Enum.AssetFetchStatus.Success end)
		end)
		if pictures[texture] ~= p then return end
		local changed = p.failed == good
		p.failed = not good
		for face in pairs(table.clone(p.faces)) do
			if changed then settle(face) end
			if good then redraw(face, texture) end
		end
		if good then break end
	end
	p.trying = false
end

local function check(texture: string, p: Picture, status: Enum.AssetFetchStatus)
	if status == Enum.AssetFetchStatus.Failure or status == Enum.AssetFetchStatus.TimedOut then task.spawn(retry, texture, p) end
end

function use(face: Face, texture: string)
	local p = pictures[texture]
	if p then
		p.faces[face] = true
		return
	end
	local new: Picture = { failed = false, trying = false, faces = { [face] = true } }
	pictures[texture] = new
	new.link = ContentProvider:GetAssetFetchStatusChangedSignal(texture :: any):Connect(function(status) check(texture, new, status) end)
	check(texture, new, ContentProvider:GetAssetFetchStatus(texture :: any))
end

local function forget(surface: Instance)
	local face = faces[surface]
	if not face then return end
	faces[surface] = nil
	if face.link then face.link:Disconnect() end
	for texture, p in pairs(pictures) do
		p.faces[face] = nil
		if next(p.faces) == nil then
			if p.link then p.link:Disconnect() end
			pictures[texture] = nil
		end
	end
end

local function watch(surface: Instance)
	if faces[surface] or not surface:IsA("BasePart") then return end
	local face: Face = { surface = surface, own = {}, added = {}, mode = "own" }
	faces[surface] = face
	local function layer(d: Instance)
		if not d:IsA("Decal") or table.find(face.added, d) or string.sub(d.Name, 1, #RACE.FacePrefix) ~= RACE.FacePrefix then return end
		face.own[string.sub(d.Name, #RACE.FacePrefix + 1)] = { decal = d, texture = d.Texture, color = d.Color3 }
		use(face, d.Texture)
	end
	face.link = surface.ChildAdded:Connect(layer)
	for _, d in ipairs(surface:GetChildren()) do layer(d) end
	settle(face)
end

function FaceGuard.start()
	if #links > 0 then return end
	table.insert(links, CollectionService:GetInstanceAddedSignal(RACE.FaceTag):Connect(watch))
	table.insert(links, CollectionService:GetInstanceRemovedSignal(RACE.FaceTag):Connect(forget))
	for _, surface in ipairs(CollectionService:GetTagged(RACE.FaceTag)) do watch(surface) end
end

function FaceGuard.stop()
	for _, link in ipairs(links) do link:Disconnect() end
	table.clear(links)
	for surface, face in pairs(table.clone(faces)) do
		show(face, "own")
		forget(surface)
	end
end

function FaceGuard.failed(): { string }
	local out = {}
	for texture, p in pairs(pictures) do
		if p.failed then table.insert(out, texture) end
	end
	return out
end

return FaceGuard
]==])
write("LocalScript", "FaceGuardClient", game:GetService("StarterPlayer").StarterPlayerScripts, [==[
-- Elysium: Ringbearers — keeps every face whole when a picture does not load (client)
-- Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "FaceGuardClient".
-- The system itself is ReplicatedStorage.FaceGuard.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage:WaitForChild("FaceGuard")).start()
]==])
print(("[ElysiumFaceGuard] installed, %d of %d places changed in RaceBodies"):format(changed, #EDITS))
