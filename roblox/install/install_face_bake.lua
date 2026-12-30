-- Elysium: every face drawn as one picture instead of four to six (built by install/build_install_face_bake.py).
-- Run once in Edit mode in Elysium Remake.rbxl. No uploads, no imports. Writes ReplicatedStorage.FaceBake and
-- StarterPlayerScripts.FaceBakeClient and patches two places in RaceBodies; any order with the other installers.
-- It checks everything first and changes nothing if a place looks different. A second run changes nothing.
-- Needs Game Settings > Security > "Allow Mesh / Image APIs"; without it every face simply stays as it is now.
-- Undo: delete StarterPlayerScripts.FaceBakeClient.
local RS = game:GetService("ReplicatedStorage")
local race = RS:FindFirstChild("RaceBodies")
if not race then error("[ElysiumFaceBake] stopped, nothing changed: RaceBodies is not in this place", 0) end
local EDITS = {
	{ [==[
	LitEye = 235 / 255,]==],
[==[
	FaceTag = "ElysiumDrawnFace", -- [ElysiumFaceBake] on every drawn head, for FaceBake and FaceGuard
	LitEye = 235 / 255,]==] },
	{ [==[
		eyeTargets(char, surface, r, l)
]==],
[==[
		CollectionService:AddTag(surface, CFG.FaceTag) -- [ElysiumFaceBake]
		eyeTargets(char, surface, r, l)
]==] },
}
local src, changed = string.gsub(race.Source, "\r", ""), 0
for i, e in ipairs(EDITS) do
	if not string.find(src, e[2], 1, true) then
		local a, b = string.find(src, e[1], 1, true)
		if not (a and b) then error(("[ElysiumFaceBake] stopped, nothing changed: place %d in RaceBodies looks different"):format(i), 0) end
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
write("ModuleScript", "FaceBake", RS, [==[
--!strict
-- Purpose: draw a face as one picture. RaceBodies puts up to six pictures (markings, brows, iris, face, extras) on a head, each a
--   draw call; this client paints them into one and hides the layers. Local and visual only: nothing is saved or sent.
-- Dependencies: RaceBodies (tags the drawn head with CFG.FaceTag, names its layers CFG.FacePrefix + layer).
-- API: FaceBake.start(), FaceBake.stop(), FaceBake.stats() -> { heads, baked, pictures, waiting, off }.
local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local RACE = (require(ReplicatedStorage:WaitForChild("RaceBodies")) :: any).CFG

local FaceBake = {}

FaceBake.CFG = {
	Name = "ElysiumBakedFace",
	Size = 512, -- pixels of the one picture; a head fills about 120 lines of a 1440p screen at 10 studs
	Rest = 0.5, -- seconds a face must stay unchanged before it is painted (a character is built in steps)
	Gap = 0.1, -- seconds between two faces, so a crowd arriving never costs one long frame
	Overlap = 0.25, -- seconds the finished picture already lies over its layers before they go, so a face never blinks
	KeepUnused = 24, -- finished pictures kept for faces that may come back
	MaxFailures = 3, -- after so many failures in a row this client leaves all faces as layers
	Retry = 20, -- seconds before the next try after a failure
}
local CFG = FaceBake.CFG

type Picture = { content: any, users: number, used: number }
-- what a layer looked like when we last saw or wrote it: signals can come later than our own writes
type Layer = { texture: string, color: Color3, transparency: number, links: { RBXScriptConnection } }
type Head = {
	surface: BasePart,
	layers: { [Decal]: Layer },
	links: { RBXScriptConnection },
	changedAt: number,
	key: string?, -- of the picture it shows now
	baked: Decal?,
}

local heads: { [Instance]: Head } = {}
local waiting: { [Head]: true } = {}
local pictures: { [string]: Picture } = {}
local links: { RBXScriptConnection } = {}
local running, working, off = false, false, false
local failures = 0

local function hide(head: Head, on: boolean)
	for d, layer in pairs(head.layers) do
		layer.transparency = if on then 1 else 0
		d.Transparency = layer.transparency
	end
end

-- back to the layers
local function open(head: Head)
	local picture = head.key and pictures[head.key]
	if picture then
		picture.users -= 1
		picture.used = os.clock()
	end
	head.key = nil
	if head.baked then
		hide(head, false)
		head.baked:Destroy()
		head.baked = nil
	end
end

local function sorted(head: Head): { Decal }
	local list = {}
	for d in pairs(head.layers) do table.insert(list, d) end
	table.sort(list, function(a, b) return a.ZIndex < b.ZIndex end)
	return list
end

local function keyOf(list: { Decal }): string
	local parts = {}
	for _, d in ipairs(list) do table.insert(parts, d.Texture .. d.Color3:ToHex()) end
	return table.concat(parts, "|")
end

-- One picture from the layers, bottom first. Errors or returns nil when this client may not or can not (memory, permission).
local function paint(list: { Decal }): any
	local size = Vector2.new(CFG.Size, CFG.Size)
	local made: { any } = {}
	local function blank(): any
		local image = (AssetService :: any):CreateEditableImage({ Size = size })
		if not image then error("no memory for a picture") end
		table.insert(made, image)
		return image
	end
	local ok, result = pcall(function()
		local canvas, layer = blank(), blank()
		canvas:DrawRectangle(Vector2.zero, size, Color3.new(), 1, Enum.ImageCombineType.Overwrite)
		for _, d in ipairs(list) do
			local texture, dye = d.Texture, d.Color3
			local source = (AssetService :: any):CreateEditableImageAsync((Content :: any).fromUri(texture))
			if not source then error("no memory for " .. texture) end
			table.insert(made, source)
			layer:DrawImageTransformed(size / 2, size / source.Size, 0, source, { CombineType = Enum.ImageCombineType.Overwrite })
			source:Destroy()
			if dye ~= Color3.new(1, 1, 1) then
				layer:DrawRectangle(Vector2.zero, size, dye, 0, Enum.ImageCombineType.Multiply)
			end
			canvas:DrawImage(Vector2.zero, layer, Enum.ImageCombineType.BlendSourceOver)
			task.wait() -- one layer a frame
		end
		local status, content = (AssetService :: any):CreateDataModelContentAsync((Content :: any).fromObject(canvas))
		if status ~= (Enum :: any).CreateContentResult.Success then error("no room for a finished picture") end
		return content
	end)
	for _, image in ipairs(made) do pcall(image.Destroy, image) end
	if not ok then error(result, 0) end
	return result
end

local function tidy()
	local unused = {}
	for key, p in pairs(pictures) do
		if p.users <= 0 then table.insert(unused, key) end
	end
	table.sort(unused, function(a, b) return pictures[a].used > pictures[b].used end)
	for i = CFG.KeepUnused + 1, #unused do pictures[unused[i]] = nil end
end

local function show(head: Head, key: string, picture: Picture)
	open(head)
	picture.users += 1
	head.key = key
	local d = Instance.new("Decal")
	d.Name = CFG.Name
	d.Face = Enum.NormalId.Front
	d.ZIndex = #RACE.FaceOrder + 1;
	(d :: any).TextureContent = picture.content
	d.Parent = head.surface
	head.baked = d
	task.wait(CFG.Overlap)
	if head.baked == d then hide(head, true) end -- else it changed meanwhile
end

-- the nearest face that has come to rest
local function nextHead(): Head?
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local best, bestAt = nil, math.huge
	for head in pairs(waiting) do
		if os.clock() - head.changedAt < CFG.Rest then continue end
		local at = (head.surface.Position - eye).Magnitude
		if at < bestAt then best, bestAt = head, at end
	end
	return best
end

local function bake(head: Head)
	local list = sorted(head)
	waiting[head] = nil
	if #list < 2 then return end
	for _, d in ipairs(list) do
		if d.Transparency > 0 then return end -- someone else is fading or hiding this face: its layers stay
	end
	local key, changedAt = keyOf(list), head.changedAt
	local picture = pictures[key]
	if not picture then
		local ok, content = pcall(paint, list)
		if not running then return end
		if not ok then
			failures += 1
			off = failures >= CFG.MaxFailures
			if off then warn("[FaceBake] faces stay in layers on this client: " .. tostring(content)) end
			if heads[head.surface] == head then waiting[head] = true end
			task.wait(CFG.Retry)
			return
		end
		failures = 0
		picture = { content = content, users = 0, used = os.clock() }
		pictures[key] = picture
	end
	if heads[head.surface] == head and head.changedAt == changedAt then show(head, key, picture) end -- else it waits again already
	tidy()
end

local function work()
	if working then return end
	working = true
	while running and not off and next(waiting) do
		local head = nextHead()
		if head then bake(head) end
		task.wait(CFG.Gap)
	end
	working = false
end

local function changed(head: Head)
	open(head)
	head.changedAt = os.clock()
	if off then return end
	waiting[head] = true
	task.spawn(work)
end

local function forget(surface: Instance)
	local head = heads[surface]
	if not head then return end
	heads[surface] = nil
	waiting[head] = nil
	open(head)
	for _, link in ipairs(head.links) do link:Disconnect() end
	for _, layer in pairs(head.layers) do
		for _, link in ipairs(layer.links) do link:Disconnect() end
	end
	tidy()
end

local function watch(surface: Instance)
	-- pictures in menus (ViewportFrames) keep their layers: they are few, close and change all the time
	if heads[surface] or not surface:IsA("BasePart") or not surface:IsDescendantOf(Workspace) then return end
	local head: Head = { surface = surface, layers = {}, links = {}, changedAt = 0 }
	heads[surface] = head
	local copied = surface:FindFirstChild(CFG.Name) -- a copy of a painted head
	if copied then copied:Destroy() end
	local function added(d: Instance)
		if not d:IsA("Decal") or string.sub(d.Name, 1, #RACE.FacePrefix) ~= RACE.FacePrefix then return end
		if copied then d.Transparency = 0 end
		local layer: Layer = { texture = d.Texture, color = d.Color3, transparency = d.Transparency, links = {} }
		local function look()
			local seen = d.Transparency
			if d.Texture == layer.texture and d.Color3 == layer.color and seen == layer.transparency then return end
			local theirs = seen ~= layer.transparency
			layer.texture, layer.color = d.Texture, d.Color3
			changed(head)
			if theirs then layer.transparency, d.Transparency = seen, seen end -- not ours: keep what they set
		end
		for _, property in ipairs({ "Texture", "Color3", "Transparency" }) do
			table.insert(layer.links, d:GetPropertyChangedSignal(property):Connect(look))
		end
		head.layers[d] = layer
		changed(head)
	end
	table.insert(head.links, surface.ChildAdded:Connect(added))
	table.insert(head.links, surface.ChildRemoved:Connect(function(d: Instance)
		local layer = head.layers[d :: Decal]
		if not layer then return end
		for _, link in ipairs(layer.links) do link:Disconnect() end
		head.layers[d :: Decal] = nil
		changed(head)
	end))
	for _, d in ipairs(surface:GetChildren()) do added(d) end
	copied = nil
end

function FaceBake.start()
	if running then return end
	running = true
	table.insert(links, CollectionService:GetInstanceAddedSignal(RACE.FaceTag):Connect(watch))
	table.insert(links, CollectionService:GetInstanceRemovedSignal(RACE.FaceTag):Connect(forget))
	for _, surface in ipairs(CollectionService:GetTagged(RACE.FaceTag)) do watch(surface) end
end

function FaceBake.stop()
	running = false
	for _, link in ipairs(links) do link:Disconnect() end
	table.clear(links)
	for surface in pairs(table.clone(heads)) do forget(surface) end
	table.clear(pictures)
end

function FaceBake.stats(): { [string]: any }
	local out = { heads = 0, baked = 0, pictures = 0, waiting = 0, off = off }
	for _, head in pairs(heads) do
		out.heads += 1
		if head.baked then out.baked += 1 end
	end
	for _ in pairs(pictures) do out.pictures += 1 end
	for _ in pairs(waiting) do out.waiting += 1 end
	return out
end

return FaceBake
]==])
write("LocalScript", "FaceBakeClient", game:GetService("StarterPlayer").StarterPlayerScripts, [==[
-- Elysium: Ringbearers — draws every face as one picture instead of four to six (client)
-- Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "FaceBakeClient".
-- The system itself is ReplicatedStorage.FaceBake.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage:WaitForChild("FaceBake")).start()
]==])
print(("[ElysiumFaceBake] installed, %d of %d places changed in RaceBodies"):format(changed, #EDITS))
