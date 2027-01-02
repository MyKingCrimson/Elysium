-- 21_lamp_path.lua: lamp light on the dark water lies in uneven clumps, softer than the colonies, no longer in even stripes (tools/glints.py builds this). Edit mode; no uploads; safe to run again.
-- Writes BelowAir only, and only if it is as 12 or the sea's installer (1-12) left it. Stands alone: before or after 19 and 20. Undo: _G.BelowUndo = true, then run again.
-- shared head of every script of this turn
local ServerStorage, RS = game:GetService("ServerStorage"), game:GetService("ReplicatedStorage")
local report = {}
local function log(s) table.insert(report, s) print("[Below] " .. s) end
local function done(name)
	local rv = ServerStorage:FindFirstChild("BelowReport_" .. name) or Instance.new("StringValue")
	rv.Name, rv.Value, rv.Parent = "BelowReport_" .. name, os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n"), ServerStorage
	return rv.Value
end

local undo = _G.BelowUndo == true
_G.BelowUndo = nil
local function trim(s) return (string.gsub(s, "%s+$", "")) end
local OLD = trim([==[
--!strict
-- Purpose: what lies between the eye and a place under the continent: pale haze behind each great shape, broken lamp light on black water, the Falls far off.
-- Dependencies: ReplicatedStorage.Below (.Air). Client only; Beams with the engine's own soft pictures, all out of fixed pools, nothing uploaded.
-- Public: BelowAir.show(core: boolean) a few times a second (chooses), BelowAir.frame() every frame (moves at most 16 strips), BelowAir.hide().
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Below = require(RS:WaitForChild("Below")) :: any
local AIR = Below.Air

type Veil = { beams: { Beam }, foot: { Attachment }, head: { Attachment }, thick: number }
type Strip = { beam: Beam, near: Attachment, far: Attachment, lamp: Vector3?, wide: number }

local BelowAir = {}
local FLAT = Vector3.new(1, 0, 1)
local holder: Part? = nil
local veils: { Veil } = {}
local strips: { Strip } = {}
local lamps: { [PointLight]: boolean } = {}
local watching: { RBXScriptConnection } = {}
local heat: { Vector3 } = {} -- places where the core's fire meets the water and can be seen
local heatAt = 0

local function level(): number
	local q = Players.LocalPlayer:GetAttribute("Quality")
	return if type(q) == "number" then math.clamp(math.floor(q), 0, 3) else 3
end

local function place(): Part
	local p = holder
	if p and p.Parent then return p end
	local new = Instance.new("Part")
	new.Name, new.Anchored, new.Transparency, new.Size = "BelowAir", true, 1, Vector3.one
	new.CanCollide, new.CanQuery, new.CanTouch, new.CastShadow = false, false, false, false
	new.CFrame = CFrame.new(0, Below.Sea, 0)
	new.Parent = workspace
	holder = new
	table.clear(veils)
	table.clear(strips)
	return new
end

local function pair(): (Beam, Attachment, Attachment)
	local home = place()
	local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	a.Parent, b.Parent = home, home
	beam.Attachment0, beam.Attachment1 = a, b
	beam.FaceCamera, beam.LightInfluence, beam.CurveSize0, beam.CurveSize1 = true, 0, 0, 0
	beam.Enabled = false
	beam.Parent = home
	return beam, a, b
end

-- a veil: a few soft puffs inside each other. Its brightest part lies at the water, half of it under it; so it thins out to the sides and the top without an edge
local function veil(i: number): Veil
	local v = veils[i]
	if not v then
		v = { beams = {}, foot = {}, head = {}, thick = -1 }
		for k = 1, AIR.Layers do
			local beam, a, b = pair()
			beam.Segments, beam.Brightness = 12, AIR.Bright
			beam.Texture, beam.TextureMode, beam.TextureLength, beam.TextureSpeed = AIR.Puff, Enum.TextureMode.Stretch, 0.97, 0
			v.beams[k], v.foot[k], v.head[k] = beam, a, b
		end
		veils[i] = v
	end
	return v
end

-- sink and rise: how far it goes on under its foot and over its top, in parts of its height
local function draw(v: Veil, at: Vector3, wide: number, tall: number, colour: Color3, thick: number, sink: number, rise: number)
	local layers = math.min(AIR.Layers, 1 + level())
	for k, beam in v.beams do
		beam.Enabled = k <= layers and thick > 0.004
		if beam.Enabled then
			local w = wide * 1.7 * (1 - (k - 1) / AIR.Layers * 0.85)
			beam.Width0, beam.Width1 = w, w
			beam.Color = ColorSequence.new(colour)
			v.foot[k].WorldPosition, v.head[k].WorldPosition = at - Vector3.new(0, tall * sink, 0), at + Vector3.new(0, tall * (1 + rise - (k - 1) * 0.06), 0)
		end
	end
	if math.abs(v.thick - thick) > 0.004 then
		v.thick = thick
		local a = 1 - (1 - thick) ^ (AIR.Layers / layers) -- as thick with fewer layers
		local fade = NumberSequence.new(1 - a) -- even all along: far off the engine only draws a beam's two ends, clear ends would take the veil away
		for _, beam in v.beams do beam.Transparency = fade end
	end
end

local function off(v: Veil)
	for _, beam in v.beams do beam.Enabled = false end
end

-- lamp light on water: not a line but short bright pieces, closer together near the middle
local function broken(seed: number): NumberSequence
	local r = Random.new(seed)
	local keys = { NumberSequenceKeypoint.new(0, 1) }
	for i = 1, 17 do
		local t = i / 18
		local body = math.sin(t * math.pi) ^ 0.7
		local lit = if i % 2 == 0 then body * r:NextNumber(0.45, 0.8) else body * r:NextNumber(0, 0.12)
		keys[#keys + 1] = NumberSequenceKeypoint.new(t + r:NextNumber(-0.015, 0.015), 1 - lit)
	end
	keys[#keys + 1] = NumberSequenceKeypoint.new(1, 1)
	return NumberSequence.new(keys)
end

local function strip(i: number): Strip
	local s = strips[i]
	if not s then
		local beam, a, b = pair()
		beam.Segments, beam.LightEmission, beam.Transparency, beam.Brightness = 40, 1, broken(i * 977), 3
		beam.Texture, beam.TextureMode, beam.TextureSpeed = AIR.Glint, Enum.TextureMode.Wrap, 0 -- each repeat is one glint, lying across
		s = { beam = beam, near = a, far = b, lamp = nil, wide = 1 }
		strips[i] = s
	end
	return s
end

local function watch()
	if #watching > 0 then return end
	local all = workspace:FindFirstChild("Below")
	if not all then return end
	local function add(d: Instance)
		if d:IsA("PointLight") and (d.Name == "Lamp" or d.Name == "Fire") then lamps[d] = true end
	end
	for _, d in all:GetDescendants() do add(d) end
	watching[1] = all.DescendantAdded:Connect(add)
	watching[2] = all.DescendantRemoving:Connect(function(d) lamps[d :: any] = nil end)
end

local function seeHeat(eye: Vector3)
	if os.clock() < heatAt then return end
	heatAt = os.clock() + 1.5
	table.clear(heat)
	local hall = workspace.Below:FindFirstChild("Below_" .. Below.Core.Island)
	if not hall then return end
	local only = RaycastParams.new()
	only.FilterType, only.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { hall }
	local middle = AIR.Core.Middle :: Vector3
	local from = Vector3.new(eye.X, Below.Core.Sea + 40, eye.Z)
	local to = (middle - from) * FLAT
	if to.Magnitude < 1500 then return end
	for i = -6, 6 do
		local dir = CFrame.Angles(0, math.rad(i * 5.5), 0):VectorToWorldSpace(to.Unit)
		local hit = workspace:Raycast(from, dir * 5000 + Vector3.new(0, 90, 0), only)
		if hit and string.find(hit.Instance.Name, "core_fire", 1, true) then table.insert(heat, hit.Position) end
	end
end

local function choose(eye: Vector3, core: boolean)
	local sea = if core then Below.Core.Sea else Below.Sea
	local most = AIR.Strips[level() + 1]
	local list: { { at: Vector3, d: number, colour: Color3, wide: number } } = {}
	if core then
		seeHeat(eye)
		for _, p in heat do list[#list + 1] = { at = p, d = 0, colour = AIR.Core.Glint, wide = 16 } end
	else
		watch()
		for lamp in lamps do
			local part = lamp.Parent
			if part and part:IsA("BasePart") then
				local p = part.Position
				local d = ((p - eye) * FLAT).Magnitude
				if d > 25 and d < AIR.StripFar and p.Y > sea and p.Y < sea + 170 then
					list[#list + 1] = { at = p, d = d / lamp.Range, colour = lamp.Color, wide = 0.6 + lamp.Range * 0.035 }
				end
			end
		end
	end
	table.sort(list, function(a, b) return a.d < b.d end)
	for i = 1, math.max(#strips, math.min(most, #list)) do
		local s = strip(i)
		local l = if i <= most then list[i] else nil
		s.lamp = l and l.at or nil
		if l then
			s.wide = l.wide
			s.beam.Color = ColorSequence.new(if core then l.colour else l.colour:Lerp(AIR.Amber, 0.8))
		end
		s.beam.Enabled = l ~= nil
	end
end

function BelowAir.frame()
	local camera = workspace.CurrentCamera
	if not camera or #strips == 0 then return end
	local eye = camera.CFrame.Position
	local sea = if eye.Y < Below.Core.Top then Below.Core.Sea else Below.Sea
	local high = eye.Y - sea
	if high < 1 then high = 1 end
	for _, s in strips do
		local lamp = s.lamp
		if lamp then
			local to = (eye - lamp) * FLAT
			local far = to.Magnitude
			local up = math.max(lamp.Y - sea, 2)
			-- where a still mirror would show the lamp; the waves pull it out both ways, most of all towards the eye
			local mirror = up / (up + high)
			local a, b = math.clamp(mirror - 0.28, 0.01, 0.9), math.clamp(mirror + 0.32, 0.06, 0.97)
			local foot = Vector3.new(lamp.X, sea + 1.3, lamp.Z)
			s.far.WorldPosition, s.near.WorldPosition = foot + to * a, foot + to * b
			local depth = 1 + far * 0.004
			local w = s.wide * depth * 2
			s.beam.Width1, s.beam.Width0, s.beam.TextureLength = w, w * 1.25, w * 0.23 -- Width0 is the end at the eye
		end
	end
end

function BelowAir.show(core: boolean)
	local camera = workspace.CurrentCamera
	if not camera then return end
	place()
	local eye = camera.CFrame.Position
	local n = 0
	for _, h in AIR.Haze do
		if (h.core == true) == core then
			local to = (h.at - eye) * FLAT
			local d = to.Magnitude
			if d < h.far then
				n += 1
				-- it stands behind the shape as seen from here, and goes when one walks into it
				local thick = h.thick * math.clamp((d - h.wide * 0.18) / (h.wide * 0.25), 0, 1) * math.clamp((h.far - d) / 400, 0, 1)
				local at = h.at + (if d > 1 then to.Unit else Vector3.xAxis) * h.behind
				draw(veil(n), at, h.wide, h.tall, h.colour or AIR.Colour, thick, 1.4, 0.4)
			end
		end
	end
	local falls = AIR.Falls
	if not core and falls then
		local to = (falls.At - eye) * FLAT
		local d = to.Magnitude
		if d < falls.Far and d > 700 then
			-- farther than the mist lets one see: drawn nearer and smaller, so that it stands at the right place in the view
			local k = math.min(1, falls.Drawn / d)
			local at = Vector3.new(eye.X, eye.Y + (Below.Sea - eye.Y) * k, eye.Z) + to * k
			n += 1
			draw(veil(n), at, falls.Wide * k, (Below.Roof.Height - Below.Sea) * k * 1.7, falls.Colour, falls.Thick, 0.2, 0.2) -- past the roof: a veil fades towards its top
			n += 1
			draw(veil(n), at, falls.Wide * 4 * k, 190 * k, falls.Colour, falls.Thick * 0.8, 1.4, 0.4)
		end
	end
	for i = n + 1, #veils do off(veils[i]) end
	choose(eye, core)
end

function BelowAir.hide()
	for _, c in watching do c:Disconnect() end
	table.clear(watching)
	table.clear(lamps)
	table.clear(heat)
	table.clear(veils)
	table.clear(strips)
	if holder then holder:Destroy() holder = nil end
end

return BelowAir
]==])
local NEW = trim([==[
--!strict
-- Purpose: what lies between the eye and a place under the continent: pale haze behind each great shape, broken lamp light on black water, the Falls far off.
-- Dependencies: ReplicatedStorage.Below (.Air). Client only; Beams with the engine's own soft pictures, all out of fixed pools, nothing uploaded.
-- Public: BelowAir.show(core: boolean) a few times a second (chooses), BelowAir.frame() every frame (moves at most 16 strips of two beams), BelowAir.hide().
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Below = require(RS:WaitForChild("Below")) :: any
local AIR = Below.Air

type Veil = { beams: { Beam }, foot: { Attachment }, head: { Attachment }, thick: number }
type Glints = { beam: Beam, near: Attachment, far: Attachment, wide: number, long: number, side: number }
type Strip = { parts: { Glints }, lamp: Vector3?, wide: number }

local BelowAir = {}
local FLAT = Vector3.new(1, 0, 1)
local holder: Part? = nil
local veils: { Veil } = {}
local strips: { Strip } = {}
local lamps: { [PointLight]: boolean } = {}
local watching: { RBXScriptConnection } = {}
local heat: { Vector3 } = {} -- places where the core's fire meets the water and can be seen
local heatAt = 0

local function level(): number
	local q = Players.LocalPlayer:GetAttribute("Quality")
	return if type(q) == "number" then math.clamp(math.floor(q), 0, 3) else 3
end

local function place(): Part
	local p = holder
	if p and p.Parent then return p end
	local new = Instance.new("Part")
	new.Name, new.Anchored, new.Transparency, new.Size = "BelowAir", true, 1, Vector3.one
	new.CanCollide, new.CanQuery, new.CanTouch, new.CastShadow = false, false, false, false
	new.CFrame = CFrame.new(0, Below.Sea, 0)
	new.Parent = workspace
	holder = new
	table.clear(veils)
	table.clear(strips)
	return new
end

local function pair(): (Beam, Attachment, Attachment)
	local home = place()
	local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	a.Parent, b.Parent = home, home
	beam.Attachment0, beam.Attachment1 = a, b
	beam.FaceCamera, beam.LightInfluence, beam.CurveSize0, beam.CurveSize1 = true, 0, 0, 0
	beam.Enabled = false
	beam.Parent = home
	return beam, a, b
end

-- a veil: a few soft puffs inside each other. Its brightest part lies at the water, half of it under it; so it thins out to the sides and the top without an edge
local function veil(i: number): Veil
	local v = veils[i]
	if not v then
		v = { beams = {}, foot = {}, head = {}, thick = -1 }
		for k = 1, AIR.Layers do
			local beam, a, b = pair()
			beam.Segments, beam.Brightness = 12, AIR.Bright
			beam.Texture, beam.TextureMode, beam.TextureLength, beam.TextureSpeed = AIR.Puff, Enum.TextureMode.Stretch, 0.97, 0
			v.beams[k], v.foot[k], v.head[k] = beam, a, b
		end
		veils[i] = v
	end
	return v
end

-- sink and rise: how far it goes on under its foot and over its top, in parts of its height
local function draw(v: Veil, at: Vector3, wide: number, tall: number, colour: Color3, thick: number, sink: number, rise: number)
	local layers = math.min(AIR.Layers, 1 + level())
	for k, beam in v.beams do
		beam.Enabled = k <= layers and thick > 0.004
		if beam.Enabled then
			local w = wide * 1.7 * (1 - (k - 1) / AIR.Layers * 0.85)
			beam.Width0, beam.Width1 = w, w
			beam.Color = ColorSequence.new(colour)
			v.foot[k].WorldPosition, v.head[k].WorldPosition = at - Vector3.new(0, tall * sink, 0), at + Vector3.new(0, tall * (1 + rise - (k - 1) * 0.06), 0)
		end
	end
	if math.abs(v.thick - thick) > 0.004 then
		v.thick = thick
		local a = 1 - (1 - thick) ^ (AIR.Layers / layers) -- as thick with fewer layers
		local fade = NumberSequence.new(1 - a) -- even all along: far off the engine only draws a beam's two ends, clear ends would take the veil away
		for _, beam in v.beams do beam.Transparency = fade end
	end
end

local function off(v: Veil)
	for _, beam in v.beams do beam.Enabled = false end
end

-- lamp light on water: a few clumps of glints, no two gaps alike, two or three of them long; brightest near the lamp, thinning out towards the eye (0 is the end at the eye)
local CLUMPS, GAPS = { 0.035, 0.05, 0.045, 0.08, 0.07, 0.12 }, { 0.1, 0.13, 0.04, 0.11, 0.03, 0.05, 0.02 }
local function broken(r: Random): NumberSequence
	local long, gap, all = {}, {}, 0
	for n, v in CLUMPS do long[n] = v * r:NextNumber(0.8, 1.3) all += long[n] end
	for n, v in GAPS do gap[n] = v * r:NextNumber(0.7, 1.4) all += gap[n] end
	local keys = { NumberSequenceKeypoint.new(0, 1) }
	local t = 0
	for n, v in long do -- 6 clumps of 3 and both ends: 20 keys, the most a sequence may have
		t += gap[n] / all
		local w = v / all
		local lit = math.min((0.2 + 0.7 * (t + w / 2) ^ 1.2) * r:NextNumber(0.75, 1.1), 0.95)
		table.insert(keys, NumberSequenceKeypoint.new(t, 1))
		table.insert(keys, NumberSequenceKeypoint.new(t + w * r:NextNumber(0.3, 0.7), 1 - lit))
		t += w
		table.insert(keys, NumberSequenceKeypoint.new(t, 1))
	end
	table.insert(keys, NumberSequenceKeypoint.new(1, 1))
	return NumberSequence.new(keys)
end

-- two beams a lamp, a wide and a narrow one beside its middle: their glints repeat at different lengths, so they never fall into even stripes
local function strip(i: number): Strip
	local s = strips[i]
	if not s then
		local r = Random.new(i * 977)
		s = { parts = {}, lamp = nil, wide = 1 }
		for n = 1, 2 do
			local beam, a, b = pair()
			beam.Segments, beam.LightEmission, beam.Transparency, beam.Brightness = 40, 1, broken(r), if n == 1 then 1.7 else 1.2
			beam.Texture, beam.TextureMode, beam.TextureSpeed = AIR.Glint, Enum.TextureMode.Wrap, 0 -- each repeat is one glint, lying across
			s.parts[n] = { beam = beam, near = a, far = b, wide = if n == 1 then 0.8 else 0.5, long = 0.23 * (if n == 1 then 1 else 1.62) * r:NextNumber(0.85, 1.35), side = if n == 1 then 0 else r:NextNumber(0.15, 0.28) * (if r:NextNumber() < 0.5 then -1 else 1) }
		end
		strips[i] = s
	end
	return s
end

local function watch()
	if #watching > 0 then return end
	local all = workspace:FindFirstChild("Below")
	if not all then return end
	local function add(d: Instance)
		if d:IsA("PointLight") and (d.Name == "Lamp" or d.Name == "Fire") then lamps[d] = true end
	end
	for _, d in all:GetDescendants() do add(d) end
	watching[1] = all.DescendantAdded:Connect(add)
	watching[2] = all.DescendantRemoving:Connect(function(d) lamps[d :: any] = nil end)
end

local function seeHeat(eye: Vector3)
	if os.clock() < heatAt then return end
	heatAt = os.clock() + 1.5
	table.clear(heat)
	local hall = workspace.Below:FindFirstChild("Below_" .. Below.Core.Island)
	if not hall then return end
	local only = RaycastParams.new()
	only.FilterType, only.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { hall }
	local middle = AIR.Core.Middle :: Vector3
	local from = Vector3.new(eye.X, Below.Core.Sea + 40, eye.Z)
	local to = (middle - from) * FLAT
	if to.Magnitude < 1500 then return end
	for i = -6, 6 do
		local dir = CFrame.Angles(0, math.rad(i * 5.5), 0):VectorToWorldSpace(to.Unit)
		local hit = workspace:Raycast(from, dir * 5000 + Vector3.new(0, 90, 0), only)
		if hit and string.find(hit.Instance.Name, "core_fire", 1, true) then table.insert(heat, hit.Position) end
	end
end

local function choose(eye: Vector3, core: boolean)
	local sea = if core then Below.Core.Sea else Below.Sea
	local most = AIR.Strips[level() + 1]
	local list: { { at: Vector3, d: number, colour: Color3, wide: number } } = {}
	if core then
		seeHeat(eye)
		for _, p in heat do list[#list + 1] = { at = p, d = 0, colour = AIR.Core.Glint, wide = 16 } end
	else
		watch()
		for lamp in lamps do
			local part = lamp.Parent
			if part and part:IsA("BasePart") then
				local p = part.Position
				local d = ((p - eye) * FLAT).Magnitude
				if d > 25 and d < AIR.StripFar and p.Y > sea and p.Y < sea + 170 then
					list[#list + 1] = { at = p, d = d / lamp.Range, colour = lamp.Color, wide = 0.6 + lamp.Range * 0.035 }
				end
			end
		end
	end
	table.sort(list, function(a, b) return a.d < b.d end)
	for i = 1, math.max(#strips, math.min(most, #list)) do
		local s = strip(i)
		local l = if i <= most then list[i] else nil
		s.lamp = l and l.at or nil
		if l then
			s.wide = l.wide
			local colour = ColorSequence.new(if core then l.colour else l.colour:Lerp(AIR.Amber, 0.8))
			for _, g in s.parts do g.beam.Color = colour end
		end
		for n, g in s.parts do g.beam.Enabled = l ~= nil and (n == 1 or level() > 0) end
	end
end

function BelowAir.frame()
	local camera = workspace.CurrentCamera
	if not camera or #strips == 0 then return end
	local eye = camera.CFrame.Position
	local sea = if eye.Y < Below.Core.Top then Below.Core.Sea else Below.Sea
	local high = eye.Y - sea
	if high < 1 then high = 1 end
	for _, s in strips do
		local lamp = s.lamp
		if lamp then
			local to = (eye - lamp) * FLAT
			local far = to.Magnitude
			local up = math.max(lamp.Y - sea, 2)
			-- where a still mirror would show the lamp; the waves pull it out both ways, most of all towards the eye
			local mirror = up / (up + high)
			local a, b = math.clamp(mirror - 0.28, 0.01, 0.9), math.clamp(mirror + 0.32, 0.06, 0.97)
			local foot = Vector3.new(lamp.X, sea + 1.3, lamp.Z)
			local depth = 1 + far * 0.004
			local w = s.wide * depth * 2
			local across = if far > 1 then Vector3.new(-to.Z, 0, to.X) / far else Vector3.xAxis
			for _, g in s.parts do
				if not g.beam.Enabled then continue end
				local aside = foot + across * (w * g.side)
				g.far.WorldPosition, g.near.WorldPosition = aside + to * a, aside + to * b
				g.beam.Width1, g.beam.Width0, g.beam.TextureLength = w * g.wide, w * g.wide * 1.15, w * g.long -- Width0 is the end at the eye
			end
		end
	end
end

function BelowAir.show(core: boolean)
	local camera = workspace.CurrentCamera
	if not camera then return end
	place()
	local eye = camera.CFrame.Position
	local n = 0
	for _, h in AIR.Haze do
		if (h.core == true) == core then
			local to = (h.at - eye) * FLAT
			local d = to.Magnitude
			if d < h.far then
				n += 1
				-- it stands behind the shape as seen from here, and goes when one walks into it
				local thick = h.thick * math.clamp((d - h.wide * 0.18) / (h.wide * 0.25), 0, 1) * math.clamp((h.far - d) / 400, 0, 1)
				local at = h.at + (if d > 1 then to.Unit else Vector3.xAxis) * h.behind
				draw(veil(n), at, h.wide, h.tall, h.colour or AIR.Colour, thick, 1.4, 0.4)
			end
		end
	end
	local falls = AIR.Falls
	if not core and falls then
		local to = (falls.At - eye) * FLAT
		local d = to.Magnitude
		if d < falls.Far and d > 700 then
			-- farther than the mist lets one see: drawn nearer and smaller, so that it stands at the right place in the view
			local k = math.min(1, falls.Drawn / d)
			local at = Vector3.new(eye.X, eye.Y + (Below.Sea - eye.Y) * k, eye.Z) + to * k
			n += 1
			draw(veil(n), at, falls.Wide * k, (Below.Roof.Height - Below.Sea) * k * 1.7, falls.Colour, falls.Thick, 0.2, 0.2) -- past the roof: a veil fades towards its top
			n += 1
			draw(veil(n), at, falls.Wide * 4 * k, 190 * k, falls.Colour, falls.Thick * 0.8, 1.4, 0.4)
		end
	end
	for i = n + 1, #veils do off(veils[i]) end
	choose(eye, core)
end

function BelowAir.hide()
	for _, c in watching do c:Disconnect() end
	table.clear(watching)
	table.clear(lamps)
	table.clear(heat)
	table.clear(veils)
	table.clear(strips)
	if holder then holder:Destroy() holder = nil end
end

return BelowAir
]==])
local air = RS:FindFirstChild("BelowAir")
assert(air, "the underground sea is not in this file")
local now = trim(air.Source)
if string.find(now, "sea + 0.55", 1, true) then -- the sea's own installer raised the foot of the beams from 0.55 to 1.3: whichever is here stays
	OLD, NEW = (string.gsub(OLD, "sea %+ 1%.3", "sea + 0.55")), (string.gsub(NEW, "sea %+ 1%.3", "sea + 0.55"))
end
if now ~= OLD and now ~= NEW then
	log("NOTHING CHANGED. Somebody has changed BelowAir since 12 and the sea's installer. Send this line to the underground sea.")
	return done("LampPath")
end
assert(loadstring(NEW, "BelowAir"))
local want = if undo then OLD else NEW
if now ~= want then air.Source = want .. "\n" end
log("lamp path: " .. (if now == want then "was so already" elseif undo then "taken back" else "written"))
return done("LampPath")
