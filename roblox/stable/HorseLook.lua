-- Elysium: Ringbearers — paints a horse model from its look (shared)
-- Put this ModuleScript in ReplicatedStorage, named "HorseLook".
-- HorseLook.apply(model, look, breed) recolors a fresh clone of ReplicatedStorage.HorseModel,
-- adds its face and leg markings, coat pattern, mane style and feathering,
-- then scales it. Used by the server for ridden horses and by the stable's preview.

local L = {}

-- Every horse is built this much bigger than its rolled size, so horses stand
-- tall next to a Roblox character (the rolled size still varies on top).
L.Size = 1.3
-- how far a saddle may raise or lower the rider from the plain seat (studs at size 1), and a trim on top
L.SeatLift = { max = 0.6, add = 0 }
-- chest strap of a saddle: laid round each body (studs at size 1). shoulderOut = how far past the barrel the shoulder stands
L.Strap = { width = 0.1, thick = 0.04, clear = 0.05, shoulderOut = 1.16, chestHeight = 0.62 }

-- The aura that replaces the Horsemen's halo rings: a soft light and a faint
-- drifting haze centred on the head. Never louder than the horse.
L.Aura = {
	lightRange = 9, lightBrightness = 0.55,
	rate = 5, lifetime = { 2.5, 4 }, size = { 1.5, 2.4 }, opacity = 0.13,
	speed = { 0.15, 0.45 }, texture = "rbxasset://textures/particles/smoke_main.dds",
}
-- Parts smaller than this (studs, before scaling) cast no shadow: mane tufts, eyes,
-- hooves and small tack. The body, neck, legs, head and mane sheets still do.
L.ShadowMinSize = 0.9

local COAT = { "Body", "Belly", "Chest", "Withers", "Rump", "Shoulders", "Neck", "Throat", "Head", "Cheek" }
local LEGS = { "FL", "FR", "BL", "BR" }
local BODY_HOSTS = { "Body", "Rump", "Chest", "Shoulders" }

-- Style A, "old book": coats are greyed, natural and matte. Every coat, point, mane and hoof
-- colour is pulled a little toward a warm neutral and loses some saturation. Glows keep their
-- full colour (iconic horses may break the palette in that one direction).
L.Grey = { neutral = Color3.fromRGB(143, 133, 120), toward = 0.12, sat = 0.76, val = 0.95 }
local function raw(hex) return Color3.fromHex(hex) end
local function col(hex)
	local c = Color3.fromHex(hex)
	local h, s, v = c:ToHSV()
	return Color3.fromHSV(h, s * L.Grey.sat, v * L.Grey.val):Lerp(L.Grey.neutral, L.Grey.toward)
end

local function each(model, name, fn)
	for _, p in ipairs(model:GetChildren()) do
		if p.Name == name and p:IsA("BasePart") then fn(p) end
	end
end

-- a mark welded to host; cf in world space
local function mark(model, host, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name = "Marking"
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.CastShadow = false
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	local w = Instance.new("WeldConstraint")
	w.Part0 = host
	w.Part1 = p
	w.Parent = p
	p.Parent = model
	return p
end

-- a flat spot lying on the surface of an ellipsoid part, in local direction d
local function spot(model, host, d, w, h, color, thick)
	local a, b, c = host.Size.X / 2, host.Size.Y / 2, host.Size.Z / 2
	d = d.Unit
	local t = 1 / math.sqrt((d.X / a) ^ 2 + (d.Y / b) ^ 2 + (d.Z / c) ^ 2)
	local p = d * t
	local n = Vector3.new(p.X / (a * a), p.Y / (b * b), p.Z / (c * c)).Unit
	thick = thick or 0.06
	local up = math.abs(n:Dot(Vector3.zAxis)) > 0.9 and Vector3.yAxis or Vector3.zAxis
	local cf = host.CFrame * CFrame.lookAt(p - n * thick * 0.25, p + n, up)
	return mark(model, host, Vector3.new(w, h, thick), cf, color)
end

-- move a welded part and re-weld it where it now sits
local function move(p, cf)
	local to
	for _, w in ipairs(p:GetChildren()) do
		if w:IsA("WeldConstraint") then to = w.Part0 w:Destroy() end
	end
	p.CFrame = cf
	if to then
		local w = Instance.new("WeldConstraint")
		w.Part0 = to
		w.Part1 = p
		w.Parent = p
	end
end

local function randDir(rng, yMin, yMax, sideOnly)
	for _ = 1, 20 do
		local d = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
		if d.Magnitude > 0.2 and d.Magnitude <= 1 then
			d = d.Unit
			if d.Y >= yMin and d.Y <= yMax and (not sideOnly or math.abs(d.X) > 0.35) then return d end
		end
	end
	return Vector3.new(1, 0, 0)
end

local function scatter(model, rng, hosts, count, sizeMin, sizeMax, color, yMin, yMax)
	for i = 1, count do
		local host = model:FindFirstChild(hosts[(i - 1) % #hosts + 1])
		if host then
			local s = rng:NextNumber(sizeMin, sizeMax)
			spot(model, host, randDir(rng, yMin or -0.5, yMax or 1), s, s * rng:NextNumber(0.8, 1.25), color)
		end
	end
end

---------------------------------------------------------------------------
-- Blocky bodies: the imported meshes in ReplicatedStorage.HorseBodies.
-- dress() welds a body's meshes onto the template's skeleton, moves the
-- leg, neck and tail joints to where that body bends, fits the saddle to its
-- back and hides the template's own shapes. Breeds without their own body
-- borrow the closest one.
---------------------------------------------------------------------------
local BODY_FOR = { Cob = "Draft", Palfrey = "Sandrunner", Steppe = "Steppe", Draft = "Draft", Destrier = "Destrier", Sandrunner = "Sandrunner" }
local KEEP = { Saddle = true, Pommel = true, PommelCap = true, Cantle = true, Blanket = true, BlanketTrim = true, Girth = true, Flap = true, StirrupLeather = true, Stirrup = true }
local HOST = { Body = "Body", Neck = "Neck", Tail = "TailDock" }

function L.dress(model, name)
	local bodies = game:GetService("ReplicatedStorage"):FindFirstChild("HorseBodies")
	local src = bodies and name and bodies:FindFirstChild(name)
	local root = model:FindFirstChild("HumanoidRootPart")
	if not (src and root) or model:GetAttribute("Body") then return nil end
	local F = root.CFrame * CFrame.new(0, -3.8, 0) -- the template's ground, before any scaling
	local auraColor
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") and p ~= root and not p:IsA("Seat") and not KEEP[p.Name] then
			p.Transparency = 1
			p.CastShadow = false
		end
	end
	for _, s in ipairs(src:GetChildren()) do
		if s:IsA("MeshPart") then
			local seg = s:GetAttribute("Seg")
			local host = model:FindFirstChild(HOST[seg] or seg)
			-- a halo ring (a big flat disc of trim behind the head) is not built:
			-- its colour becomes the aura's
			local sz = s.Size
			if seg == "Neck" and s:GetAttribute("Role") == "Trim" and math.min(sz.X, sz.Y, sz.Z) < 0.2 and sz.X + sz.Y + sz.Z > 4 then
				auraColor = s.Color
				host = nil
			end
			if host then
				local p = s:Clone()
				p.Anchored = false
				p.CFrame = F * s.CFrame
				local w = Instance.new("WeldConstraint")
				w.Part0 = host
				w.Part1 = p
				w.Parent = p
				p.Parent = model
			end
		end
	end
	local function joint(motorName, attr)
		local m = model:FindFirstChild(motorName, true)
		local v = src:GetAttribute(attr)
		if m and m:IsA("Motor6D") and m.Part0 and m.Part1 and v then
			local w = F * CFrame.new(v)
			m.C0 = m.Part0.CFrame:ToObjectSpace(w)
			m.C1 = m.Part1.CFrame:ToObjectSpace(w)
		end
	end
	for _, leg in ipairs(LEGS) do
		joint(leg .. "Hip", leg .. "Hip")
		joint(leg .. "KneeJoint", leg .. "Knee")
	end
	joint("NeckJoint", "NeckJoint")
	joint("TailJoint", "TailJoint")
	-- saddle and tack sit on this body's back and hug its sides
	local dy = (src:GetAttribute("BodyTop") or 4.75) - 4.75
	local half = src:GetAttribute("HalfWidth") or 0.975
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") and (KEEP[p.Name] or p:IsA("Seat")) then
			-- blocky tack to match the blocky body
			for _, m in ipairs(p:GetChildren()) do if m:IsA("SpecialMesh") then m:Destroy() end end
			if p:IsA("Part") and p.Shape ~= Enum.PartType.Block then p.Shape = Enum.PartType.Block end
			local lp = F:ToObjectSpace(p.CFrame)
			local x = lp.X
			local side = x >= 0 and 1 or -1
			if p.Name == "Flap" then x = side * (half + 0.04)
			elseif p.Name == "StirrupLeather" or p.Name == "Stirrup" then x = side * (half + 0.11) end
			if p.Name == "Girth" then p.Size = Vector3.new(half * 2 + 0.06, p.Size.Y, p.Size.Z)
			elseif p.Name == "Blanket" then p.Size = Vector3.new(half * 2 + 0.16, p.Size.Y, p.Size.Z)
			elseif p.Name == "BlanketTrim" then p.Size = Vector3.new(half * 2 + 0.2, p.Size.Y, p.Size.Z)
			elseif p.Name == "Saddle" then p.Size = Vector3.new(math.min(p.Size.X, half * 2 + 0.1), p.Size.Y, p.Size.Z) end
			move(p, F * CFrame.new(x, lp.Y + dy, lp.Z) * lp.Rotation)
		end
	end
	if auraColor then
		-- centred between the eyes, which is the middle of the head
		local eyes, neck = src:FindFirstChild("Neck_Ink"), model:FindFirstChild("Neck")
		if eyes and neck then
			local A = L.Aura
			local at = Instance.new("Attachment")
			at.Name = "Aura"
			at.Parent = neck
			at.WorldPosition = (F * eyes.CFrame).Position
			local light = Instance.new("PointLight")
			light.Color = auraColor
			light.Range = A.lightRange
			light.Brightness = A.lightBrightness
			light.Shadows = false
			light.Parent = at
			local e = Instance.new("ParticleEmitter")
			e.Name = "Haze"
			e.Texture = A.texture
			e.Color = ColorSequence.new(auraColor)
			e.LightEmission = 0.8
			e.LightInfluence = 0
			e.Rate = A.rate
			e.Lifetime = NumberRange.new(A.lifetime[1], A.lifetime[2])
			e.Speed = NumberRange.new(A.speed[1], A.speed[2])
			e.SpreadAngle = Vector2.new(180, 180)
			e.Rotation = NumberRange.new(0, 360)
			e.RotSpeed = NumberRange.new(-12, 12)
			e.Size = NumberSequence.new(A.size[1], A.size[2])
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1 - A.opacity), NumberSequenceKeypoint.new(1, 1) })
			e.LockedToPart = true
			e:SetAttribute("FX", true) -- HorseFX quiets it out of range
			e.Parent = at
		end
	end
	model:SetAttribute("Body", name)
	model:SetAttribute("BarrelHalfWidth", half)
	-- the barrel's top and belly, measured from the Body part's centre
	model:SetAttribute("BarrelTop", (src:GetAttribute("BodyTop") or 4.75) - 3.75)
	model:SetAttribute("BarrelBottom", (src:GetAttribute("BodyBottom") or 2.75) - 3.75)
	return src
end

---------------------------------------------------------------------------
-- v2 bodies (ReplicatedStorage.HorseBodies2): baked coat patterns, swinging
-- mane and tail links, moving ears, and six legs where the body has them.
-- Each body carries its rig as attributes: J_<segment> (pivot, Vector3, in
-- the body's frame: ground y = 0, head toward -Z) and P_<segment> (parent).
-- Its Patterns folder holds one SurfaceAppearance per coat pattern (a white
-- mask; the pattern colour tints it and the coat shows through elsewhere).
---------------------------------------------------------------------------
L.ManeCode = { normal = "MF", long = "MF", roached = "MR", braided = "MB", running = "MN", mohawk = "MH", wild = "MW" }
L.TailCode = { full = "TF", knot = "TK", braided = "TB" }
L.Materials = { Ice = Enum.Material.Ice, Wood = Enum.Material.Wood, Leaf = Enum.Material.Grass, Petal = Enum.Material.SmoothPlastic, Glow = Enum.Material.Neon }
local CORE = { Body = true, Neck = true, FLUpper = true, FRUpper = true, BLUpper = true, BRUpper = true, FLLower = true, FRLower = true, BLLower = true, BRLower = true }

local function hairGroup(seg)
	if seg == "FK" then return "FK" end
	local two = seg:sub(1, 2)
	if two == "MF" or two == "TF" or two == "TK" or two == "TB" then return two end
	if seg:match("^M[RBNHWP]$") then return seg end
	return nil
end

local function hiddenPart(model, name, cf)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.CFrame = cf
	p.Parent = model
	return p
end

local function motor(name, p0, p1, w)
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = p0
	m.Part1 = p1
	m.C0 = p0.CFrame:ToObjectSpace(w)
	m.C1 = p1.CFrame:ToObjectSpace(w)
	m.Parent = p0
	return m
end

function L.dress2(model, name, look)
	local bodies = game:GetService("ReplicatedStorage"):FindFirstChild("HorseBodies2")
	local src = bodies and name and bodies:FindFirstChild(name)
	local root = model:FindFirstChild("HumanoidRootPart")
	if not (src and root) or model:GetAttribute("Body") then return nil end
	local F = root.CFrame * CFrame.new(0, -3.8, 0) -- the template's ground, before any scaling
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") and p ~= root and not p:IsA("Seat") and not KEEP[p.Name] then
			p.Transparency = 1
			p.CastShadow = false
		end
	end
	local function pivot(seg)
		local v = src:GetAttribute("J_" .. seg)
		return v and F * CFrame.new(v)
	end
	-- which hair this horse wears
	local want = {}
	if look and not look.fixed then
		want[L.ManeCode[look.maneStyle or "normal"] or "MF"] = true
		want[L.TailCode[look.tailStyle or "full"] or "TF"] = true
		want.FK = (look.maneStyle ~= "roached")
		want.MP = true
	end
	local function wanted(seg)
		local g = hairGroup(seg)
		if not g then return true end
		if not look or look.fixed then return true end
		return want[g] or false
	end

	-- core joints sit where this body bends
	local function place(motorName, seg)
		local m = model:FindFirstChild(motorName, true)
		local w = pivot(seg)
		if m and m:IsA("Motor6D") and m.Part0 and m.Part1 and w then
			m.C0 = m.Part0.CFrame:ToObjectSpace(w)
			m.C1 = m.Part1.CFrame:ToObjectSpace(w)
		end
	end
	for _, leg in ipairs(LEGS) do
		place(leg .. "Hip", leg .. "Upper")
		place(leg .. "KneeJoint", leg .. "Lower")
	end
	place("NeckJoint", "Neck")

	-- hosts: the template's parts for the core, new hidden parts (with their
	-- own motors) for the middle legs, ears and every link of hair
	local hosts = {}
	for seg in pairs(CORE) do hosts[seg] = model:FindFirstChild(seg) end
	local pending = {}
	for _, a in ipairs(src:GetAttributes() and (function()
		local t = {}
		for k in pairs(src:GetAttributes()) do if k:sub(1, 2) == "P_" then table.insert(t, k:sub(3)) end end
		return t
	end)() or {}) do
		if not hosts[a] and wanted(a) then table.insert(pending, a) end
	end
	local guard = 0
	while #pending > 0 and guard < 400 do
		guard += 1
		local seg = table.remove(pending, 1)
		local parent = hosts[src:GetAttribute("P_" .. seg)]
		if parent then
			local w = pivot(seg)
			local h = hiddenPart(model, seg, w)
			hosts[seg] = h
			local mname
			if seg == "MLUpper" or seg == "MRUpper" then mname = seg:sub(1, 2) .. "Hip"
			elseif seg == "MLLower" or seg == "MRLower" then mname = seg:sub(1, 2) .. "KneeJoint"
			elseif seg == "EarL" or seg == "EarR" then mname = seg .. "Joint"
			elseif hairGroup(seg) then mname = "Hair_" .. seg
			else mname = seg .. "Joint" end   -- Hind, Head, Jaw, Lid?, ??Foot
			motor(mname, parent, h, w)
		elseif src:GetAttribute("P_" .. seg) then
			table.insert(pending, seg) -- its parent isn't built yet
		end
	end

	-- the quarters carry the hind legs, so the loin can flex
	if hosts.Hind then
		for _, leg in ipairs({ "BL", "BR" }) do
			local m = model:FindFirstChild(leg .. "Hip", true)
			local w = pivot(leg .. "Upper")
			if m and m:IsA("Motor6D") and m.Part1 and w then
				m.Part0 = hosts.Hind
				m.C0 = hosts.Hind.CFrame:ToObjectSpace(w)
				m.C1 = m.Part1.CFrame:ToObjectSpace(w)
			end
		end
	end
	local blink = src:GetAttribute("V_Blink")
	if blink then model:SetAttribute("Blink", blink) end

	-- the meshes
	local coatParts, pointParts = {}, {}
	for _, s in ipairs(src:GetChildren()) do
		if s:IsA("MeshPart") then
			local seg = s:GetAttribute("Seg")
			local host = hosts[seg]
			if host and wanted(seg) then
				local p = s:Clone()
				p.Anchored = false
				p.CanCollide = false
				p.Massless = true
				p.CFrame = F * s.CFrame
				local w = Instance.new("WeldConstraint")
				w.Part0 = host
				w.Part1 = p
				w.Parent = p
				p.Parent = model
				local kind = s:GetAttribute("Kind")
				if kind and L.Materials[kind] then p.Material = L.Materials[kind] end
				local role = s:GetAttribute("Role")
				if role == "Coat" then table.insert(coatParts, p) elseif role == "Points" then table.insert(pointParts, p) end
			end
		end
	end
	model:SetAttribute("CoatParts", #coatParts)

	-- saddle and tack sit on this body's back and hug its sides
	local dy = (src:GetAttribute("BodyTop") or 4.75) - 4.75
	local half = src:GetAttribute("HalfWidth") or 0.975
	local dz = src:GetAttribute("SaddleZ") or 0
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") and (KEEP[p.Name] or p:IsA("Seat")) then
			for _, m in ipairs(p:GetChildren()) do if m:IsA("SpecialMesh") then m:Destroy() end end
			if p:IsA("Part") and p.Shape ~= Enum.PartType.Block then p.Shape = Enum.PartType.Block end
			local lp = F:ToObjectSpace(p.CFrame)
			local x = lp.X
			local side = x >= 0 and 1 or -1
			if p.Name == "Flap" then x = side * (half + 0.04)
			elseif p.Name == "StirrupLeather" or p.Name == "Stirrup" then x = side * (half + 0.11) end
			if p.Name == "Girth" then p.Size = Vector3.new(half * 2 + 0.06, p.Size.Y, p.Size.Z)
			elseif p.Name == "Blanket" then p.Size = Vector3.new(half * 2 + 0.16, p.Size.Y, p.Size.Z)
			elseif p.Name == "BlanketTrim" then p.Size = Vector3.new(half * 2 + 0.2, p.Size.Y, p.Size.Z)
			elseif p.Name == "Saddle" then p.Size = Vector3.new(math.min(p.Size.X, half * 2 + 0.1), p.Size.Y, p.Size.Z) end
			move(p, F * CFrame.new(x, lp.Y + dy, lp.Z + dz) * lp.Rotation)
		end
	end

	-- a found saddle (or an Iconic's own) takes the place of the plain tack. It was built on a
	-- reference back, so it is stretched to this body's width, depth and length about the seat.
	local okS, Saddles = pcall(require, game:GetService("ReplicatedStorage"):FindFirstChild("SaddleData"))
	local sadId = okS and look and ((look.iconic and Saddles.forIconic(look.iconic)) or (not look.iconic and look.saddle)) or nil
	local sadDef = sadId and Saddles.get(sadId)
	local sadSrc = sadDef and game:GetService("ReplicatedStorage"):FindFirstChild("Saddles") and game:GetService("ReplicatedStorage").Saddles:FindFirstChild(sadId)
	local back = okS and Saddles.Backs[name]
	if sadSrc and back then
		local host
		for _, p in ipairs(model:GetChildren()) do
			if p:IsA("BasePart") and KEEP[p.Name] then
				local w = p:FindFirstChildOfClass("WeldConstraint")
				if p.Name == "Saddle" and w then host = w.Part0 end
				p.Transparency = 1
				p.CastShadow = false
				p:SetAttribute("Hidden", true)
			end
		end
		host = host or root
		local R = sadDef.ref
		local sv = Vector3.new(back.w / R.w, back.d / R.d, back.h / R.h)
		local a0, a1 = Vector3.new(0, R.y, R.z), Vector3.new(0, back.y, back.z)
		local holder = Instance.new("Model")
		holder.Name = "SaddleModel"
		local breast, boss
		for _, sp in ipairs(sadSrc:GetChildren()) do
			if sp:IsA("BasePart") and sp:GetAttribute("Strap") == "breast" then breast = sp
			elseif sp:IsA("BasePart") and sp:GetAttribute("Strap") == "boss" then boss = sp end
		end
		for _, sp in ipairs(sadSrc:GetChildren()) do
			if sp:IsA("BasePart") and not sp:GetAttribute("Strap") then
				local q = sp:Clone()
				local rot = sp.CFrame.Rotation
				local ls = rot:VectorToObjectSpace(sv)
				q.Size = sp.Size * Vector3.new(math.abs(ls.X), math.abs(ls.Y), math.abs(ls.Z))
				q.CFrame = F * CFrame.new(a1 + (sp.Position - a0) * sv) * rot
				q.Anchored = false
				q.CanCollide, q.CanTouch, q.CanQuery, q.Massless = false, false, false, true
				local w = Instance.new("WeldConstraint")
				w.Part0 = host
				w.Part1 = q
				w.Parent = q
				q.Parent = holder
			end
		end
		-- the chest strap is laid round this horse's own shoulders and chest, never stretched from the
		-- reference, so it cannot cut through a broad horse or hang off a narrow one
		if breast then
			local function strapPart(a, b, wide, thick, src)
				local p = Instance.new("Part")
				p.Name = "ChestStrap"
				p.Size = Vector3.new(thick, wide, (b - a).Magnitude + thick)
				p.CFrame = F * CFrame.lookAt((a + b) / 2, b)
				p.Color, p.Material, p.Reflectance = src.Color, src.Material, src.Reflectance
				p.Anchored = false
				p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
				p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
				local w = Instance.new("WeldConstraint")
				w.Part0 = host
				w.Part1 = p
				w.Parent = p
				p.Parent = holder
				return p
			end
			local half = src:GetAttribute("HalfWidth") or back.w / 2
			local top, bottom = src:GetAttribute("BodyTop") or back.y, src:GetAttribute("BodyBottom") or (back.y - back.d)
			local front = src:GetAttribute("BodyFront") or (back.z - back.h * 1.9)
			local depth = top - bottom
			local out = half * L.Strap.shoulderOut + L.Strap.clear
			local chestY = bottom + depth * L.Strap.chestHeight
			for _, side in ipairs({ -1, 1 }) do
				local pts = {
					Vector3.new(side * (half * 0.86 + L.Strap.clear), top - depth * 0.2, back.z - 0.5 * sv.Z),   -- under the front of the saddle
					Vector3.new(side * out, top - depth * 0.3, (back.z + front) / 2),                       -- along the ribs
					Vector3.new(side * out, chestY + depth * 0.06, front + (back.z - front) * 0.2),              -- round the point of the shoulder
					Vector3.new(side * half * 0.62, chestY, front - L.Strap.clear * 0.6),                      -- onto the chest
				}
				for i = 1, #pts - 1 do strapPart(pts[i], pts[i + 1], L.Strap.width, L.Strap.thick, breast) end
			end
			local a, b = Vector3.new(-half * 0.62, chestY, front - L.Strap.clear * 0.6), Vector3.new(half * 0.62, chestY, front - L.Strap.clear * 0.6)
			strapPart(a, b, L.Strap.width * 1.2, L.Strap.thick, breast)
			if boss then
				local p = strapPart(Vector3.new(0, chestY, front - L.Strap.clear * 0.6 - 0.02), Vector3.new(0, chestY, front - L.Strap.clear * 0.6 - 0.07), 0.28, 0.28, boss)
				p.Name = "ChestBoss"
			end
		end
		-- the rider sits on THIS saddle: the seat goes to where its leather is on this horse, so a deep
		-- war saddle, a thin racing pad and a tall or broad horse all put the rider on the seat
		if R.sit then
			local plain, seat
			for _, p in ipairs(model:GetChildren()) do
				if p:IsA("Seat") then seat = p elseif p.Name == "Saddle" and p:IsA("BasePart") then plain = p end
			end
			if seat and plain then
				local was = F:ToObjectSpace(plain.CFrame).Y + plain.Size.Y / 2
				local now = a1.Y + (R.sit - R.y) * sv.Y
				local lift = math.clamp(now - was, -L.SeatLift.max, L.SeatLift.max) + L.SeatLift.add
				move(seat, CFrame.new(F.UpVector * lift) * seat.CFrame)
				model:SetAttribute("SeatLift", lift)
			end
		end
		holder.Parent = model
		model:SetAttribute("Saddle", sadId)
	end

	-- the Horsemen's aura, centred on the head
	local auraColor = src:GetAttribute("AuraColor")
	local headAt = src:GetAttribute("HeadCentre")
	local neck = model:FindFirstChild("Neck")
	if auraColor and headAt and neck then
		local A = L.Aura
		local at = Instance.new("Attachment")
		at.Name = "Aura"
		at.Parent = neck
		at.WorldPosition = (F * CFrame.new(headAt)).Position
		local light = Instance.new("PointLight")
		light.Color = auraColor
		light.Range = A.lightRange
		light.Brightness = A.lightBrightness
		light.Shadows = false
		light.Parent = at
		local e = Instance.new("ParticleEmitter")
		e.Name = "Haze"
		e.Texture = A.texture
		e.Color = ColorSequence.new(auraColor)
		e.LightEmission = 0.8
		e.LightInfluence = 0
		e.Rate = A.rate
		e.Lifetime = NumberRange.new(A.lifetime[1], A.lifetime[2])
		e.Speed = NumberRange.new(A.speed[1], A.speed[2])
		e.SpreadAngle = Vector2.new(180, 180)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-12, 12)
		e.Size = NumberSequence.new(A.size[1], A.size[2])
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1 - A.opacity), NumberSequenceKeypoint.new(1, 1) })
		e.LockedToPart = true
		e:SetAttribute("FX", true) -- HorseFX quiets it out of range
		e.Parent = at
		-- a slow pulse: the client breathes the light in and out
		at:SetAttribute("Pulse", A.lightBrightness)
	end
	-- breath at the nostrils
	local muzzle = src:GetAttribute("Muzzle")
	if muzzle and neck then
		local at = Instance.new("Attachment")
		at.Name = "Muzzle"
		at.Parent = neck
		at.WorldPosition = (F * CFrame.new(muzzle)).Position
		local e = Instance.new("ParticleEmitter")
		e.Name = "Breath"
		e.Texture = L.Aura.texture
		e.Color = ColorSequence.new(Color3.fromRGB(235, 240, 245))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new(0.25, 1.2)
		e.Lifetime = NumberRange.new(0.8, 1.4)
		e.Speed = NumberRange.new(1.2, 2)
		e.EmissionDirection = Enum.NormalId.Front
		e.SpreadAngle = Vector2.new(15, 15)
		e.Drag = 2
		e.Rate = 1.2
		e.Enabled = false
		e.Parent = at
	end

	model:SetAttribute("Body", name)
	model:SetAttribute("BodyV", 2)
	model:SetAttribute("BarrelHalfWidth", half)
	model:SetAttribute("BarrelTop", (src:GetAttribute("BodyTop") or 4.75) - 3.75)
	model:SetAttribute("BarrelBottom", (src:GetAttribute("BodyBottom") or 2.75) - 3.75)
	return src, coatParts, pointParts
end

-- paint a v2 body: role colours, white legs, feathering, and the baked pattern
local function paintBody2(model, look, src, coatParts, pointParts, white)
	local coat, points, mane = col(look.coat), col(look.points), col(look.mane)
	local tail = col(look.tail or look.mane)
	local glow = look.glow and raw(look.glow)
	if not look.fixed then
		for _, p in ipairs(model:GetChildren()) do
			local role = p:IsA("MeshPart") and p:GetAttribute("Role")
			if role then
				local seg = p:GetAttribute("Seg") or ""
				local leg = seg:sub(1, 2)
				local kind = look.legs and look.legs[leg]
				local hair = hairGroup(seg)
				if role == "Coat" then
					p.Color = coat
					if look.shine then p.Reflectance = look.shine end
				elseif role == "Points" then
					if seg == "Neck" or seg == "Head" or seg == "Jaw" then p.Color = col(look.muzzle or look.points)
					elseif kind == "sock" or kind == "stocking" then p.Color = white
					else p.Color = points end
				elseif role == "Mane" then
					if seg:match("Lower$") then
						-- feathering round the hooves of heavy horses
						if look.feather then
							p.Color = (kind and white) or col(look.featherColor or look.mane)
						else
							p:Destroy()
						end
					else
						p.Color = (hair == "TF" or hair == "TK" or hair == "TB") and tail or mane
						p.Material = glow and Enum.Material.Neon or Enum.Material.SmoothPlastic
						if glow then p.Color = p.Color:Lerp(Color3.new(0, 0, 0), 0.3) end
					end
				elseif role == "Hoof" then
					p.Color = col(look.hoof or "#3a332c")
				elseif role == "White" then
					p.Color = white
				end
			end
		end
	end
	if look.transparency then
		for _, p in ipairs(model:GetChildren()) do
			if p:IsA("MeshPart") and p:GetAttribute("Role") then p.Transparency = look.transparency end
		end
	end
	-- the coat is a texture: hair running nose to tail and a satin sheen on every
	-- horse ("fur"), and the pattern, a baked mask tinted the pattern colour, on top.
	-- Gold and iron marks (filigree, scales) are metallic too.
	local pat = look.pattern
	local masks = src:FindFirstChild("Patterns")
	if masks then
		local sa = pat and masks:FindFirstChild(pat.kind)
		local fur = masks:FindFirstChild("fur")
		local onLegs = pat and (pat.kind == "leopard" or pat.kind == "pinto" or pat.kind == "feathers" or pat.kind == "cracks"
			or pat.kind == "embers" or pat.kind == "stars" or pat.kind == "vines")
		local function put(p, with)
			local c = with:Clone()
			if with == sa then c.Color = col(pat.color) end
			c.AlphaMode = Enum.AlphaMode.Overlay
			c.Parent = p
		end
		for _, p in ipairs(coatParts) do
			if p.Parent and (sa or fur) then put(p, sa or fur) end
		end
		for _, p in ipairs(pointParts) do
			if p.Parent then
				if sa and onLegs then put(p, sa) elseif fur then put(p, fur) end
			end
		end
	end
end
-- a flat spot on a blocky body part, in local direction d. The body is
-- treated as a rounded box (superellipse), close to the blocky loft's shape.
local function meshSpot(model, host, d, w, h, color, thick)
	local a, b, c = host.Size.X / 2, host.Size.Y / 2, host.Size.Z / 2
	local n = 3.2
	d = d.Unit
	local t = 1 / ((math.abs(d.X / a) ^ n + math.abs(d.Y / b) ^ n + math.abs(d.Z / c) ^ n) ^ (1 / n))
	local p = d * t
	local g = Vector3.new(
		math.sign(p.X) * math.abs(p.X) ^ (n - 1) / a ^ n,
		math.sign(p.Y) * math.abs(p.Y) ^ (n - 1) / b ^ n,
		math.sign(p.Z) * math.abs(p.Z) ^ (n - 1) / c ^ n).Unit
	thick = thick or 0.06
	local up = math.abs(g:Dot(Vector3.yAxis)) > 0.9 and Vector3.zAxis or Vector3.yAxis
	local cf = host.CFrame * CFrame.lookAt(p + g * 0.01, p + g * 2, up)
	local s = mark(model, host, Vector3.new(w, h, thick), cf, color)
	s:FindFirstChildOfClass("SpecialMesh"):Destroy() -- blocky spots on a blocky horse
	return s
end

local function paintBody(model, look, rng, white)
	local coat, points, mane = col(look.coat), col(look.points), col(look.mane)
	local tail = col(look.tail or look.mane)
	local glow = look.glow and raw(look.glow)
	local pat = look.pattern
	local pintoLegs = {}
	if pat and pat.kind == "pinto" then
		for _, leg in ipairs(LEGS) do pintoLegs[leg] = rng:NextNumber() < 0.45 end
	end
	if not look.fixed then
		for _, p in ipairs(model:GetChildren()) do
			local role = p:IsA("MeshPart") and p:GetAttribute("Role")
			if role then
				local seg = p:GetAttribute("Seg")
				local leg = seg:sub(1, 2)
				local kind = look.legs and look.legs[leg]
				if role == "Coat" then
					p.Color = (pintoLegs[leg] and col(pat.color)) or coat
					if look.shine then p.Reflectance = look.shine end
				elseif role == "Points" then
					if seg == "Neck" or seg == "Head" or seg == "Jaw" then p.Color = col(look.muzzle or look.points)
					elseif kind == "sock" or kind == "stocking" then p.Color = white
					elseif pintoLegs[leg] then p.Color = col(pat.color)
					else p.Color = points end
				elseif role == "Mane" then
					p.Color = seg == "Tail" and tail or mane
					p.Material = glow and Enum.Material.Neon or Enum.Material.SmoothPlastic
					-- neon blooms toward white; a darker base keeps the hue
					if glow then p.Color = p.Color:Lerp(Color3.new(0, 0, 0), 0.3) end
				elseif role == "Hoof" then
					p.Color = col(look.hoof or "#3a332c")
				elseif role == "White" then
					p.Color = white
				end
			end
		end
	end
	-- coat pattern as blocky spots on the barrel
	local host = model:FindFirstChild("Body_Coat")
	if not (pat and host) or look.fixed then return end
	local pc = col(pat.color)
	local function scatterB(count, sMin, sMax, c, yMin, yMax, zMin)
		for _ = 1, count do
			local d = randDir(rng, yMin, yMax)
			if not zMin or d.Z >= zMin then
				local s = rng:NextNumber(sMin, sMax)
				meshSpot(model, host, d, s, s * rng:NextNumber(0.8, 1.25), c)
			end
		end
	end
	if pat.kind == "dapple" then scatterB(46, 0.22, 0.4, pc, -0.6, 0.9)
	elseif pat.kind == "roan" then scatterB(90, 0.08, 0.14, pc, -1, 1)
	elseif pat.kind == "fleabit" then scatterB(80, 0.06, 0.11, pc, -1, 1)
	elseif pat.kind == "pinto" then
		for _ = 1, rng:NextInteger(5, 8) do
			local s = rng:NextNumber(0.8, 1.5)
			meshSpot(model, host, randDir(rng, -0.8, 0.7, true), s, s * rng:NextNumber(0.7, 1.3), pc, 0.08)
		end
	elseif pat.kind == "appaloosa" then
		for _ = 1, 26 do
			local d = randDir(rng, 0.25, 1)
			d = Vector3.new(d.X, d.Y, math.abs(d.Z) * 0.9 + 0.25)
			local s = rng:NextNumber(0.3, 0.5)
			meshSpot(model, host, d, s, s, pc, 0.07)
		end
		for _ = 1, 18 do
			local d = randDir(rng, 0.3, 1)
			d = Vector3.new(d.X, d.Y, math.abs(d.Z) * 0.9 + 0.25)
			local s = rng:NextNumber(0.1, 0.18)
			meshSpot(model, host, d, s, s, col(look.points), 0.1)
		end
	elseif pat.kind == "dorsal" then
		meshSpot(model, host, Vector3.yAxis, 0.14, host.Size.Z * 0.82, pc, 0.07)
	end
end

function L.apply(model, look, breed)
	local coat, shade, points, mane = col(look.coat), col(look.shade or look.coat), col(look.points), col(look.mane)
	local tail = col(look.tail or look.mane)
	local white = Color3.fromHex("#ebe5da")
	local rng = Random.new((look.pattern and look.pattern.seed) or 1)
	local bodies2 = game:GetService("ReplicatedStorage"):FindFirstChild("HorseBodies2")
	local bodyName = look.body or (bodies2 and breed and bodies2:FindFirstChild(breed) and breed) or BODY_FOR[breed or ""]
	local dressed, coatParts, pointParts = L.dress2(model, bodyName, look)
	if dressed then
		paintBody2(model, look, dressed, coatParts, pointParts, white)
	else
		dressed = L.dress(model, bodyName)
		if dressed then paintBody(model, look, rng, white) end
	end
	if look.iconic then model:SetAttribute("Iconic", look.iconic) end
	local glowOnly = dressed ~= nil

	local glow = look.glow and raw(look.glow)
	if not glowOnly then
	for _, n in ipairs(COAT) do each(model, n, function(p) p.Color = coat end) end
	each(model, "Ear", function(p) p.Color = shade end)
	each(model, "Muzzle", function(p) p.Color = col(look.muzzle or look.coat) end)
	for _, leg in ipairs(LEGS) do
		each(model, leg .. "Upper", function(p) p.Color = coat end)
		each(model, leg .. "Knee", function(p) p.Color = shade end)
		each(model, leg .. "Lower", function(p) p.Color = points end)
		each(model, leg .. "Fetlock", function(p) p.Color = points end)
		each(model, leg .. "Pastern", function(p) p.Color = points end)
		each(model, leg .. "Hoof", function(p) p.Color = col(look.hoof or "#3a332c") end)
	end
	local hairMat = glow and Enum.Material.Neon or Enum.Material.Fabric
	for _, n in ipairs({ "Mane", "Forelock" }) do
		each(model, n, function(p) p.Color = mane p.Material = hairMat end)
	end
	for _, n in ipairs({ "TailDock", "Tail" }) do
		each(model, n, function(p) p.Color = tail p.Material = hairMat end)
	end
	if look.shine then
		for _, n in ipairs(COAT) do each(model, n, function(p) p.Reflectance = look.shine end) end
	end

	-- mane style
	local ms = look.maneStyle or "normal"
	if ms == "long" then
		each(model, "Mane", function(p) p.Size = Vector3.new(p.Size.X * 1.25, p.Size.Y * 1.45, p.Size.Z * 1.2) move(p, p.CFrame * CFrame.new(0.05, -0.12, 0)) end)
		each(model, "Tail", function(p) p.Size = Vector3.new(p.Size.X * 1.15, p.Size.Y * 1.2, p.Size.Z * 1.1) end)
		each(model, "Forelock", function(p) p.Size = p.Size * Vector3.new(1.1, 1.3, 1.3) end)
	elseif ms == "roached" then
		each(model, "Mane", function(p) p.Size = Vector3.new(p.Size.X * 0.6, p.Size.Y * 0.55, p.Size.Z * 0.8) move(p, p.CFrame * CFrame.new(-0.08, 0.05, 0)) end)
		each(model, "Forelock", function(p) p.Size = p.Size * 0.6 end)
	end

	-- face marking (replaces the template's blaze)
	each(model, "Blaze", function(p) p:Destroy() end)
	local head = model:FindFirstChild("Head")
	local face = look.face or "none"
	if head and face ~= "none" then
		local H = head.CFrame
		if face == "star" then
			mark(model, head, Vector3.new(0.3, 0.07, 0.32), H * CFrame.new(0, 0.465, 0.3), white)
		elseif face == "strip" then
			mark(model, head, Vector3.new(0.13, 0.08, 1.3), H * CFrame.new(0, 0.455, -0.3), white)
		elseif face == "blaze" then
			mark(model, head, Vector3.new(0.28, 0.08, 1.55), H * CFrame.new(0, 0.46, -0.3), white)
		elseif face == "bald" then
			mark(model, head, Vector3.new(0.87, 0.55, 1.75), H * CFrame.new(0, 0.24, -0.32), white)
			each(model, "Muzzle", function(p) p.Color = Color3.fromHex("#d9b9a0") end)
		elseif face == "snip" then
			mark(model, head, Vector3.new(0.22, 0.08, 0.32), H * CFrame.new(0, 0.25, -1.0), white)
		end
	end

	-- leg markings
	for leg, kind in pairs(look.legs or {}) do
		each(model, leg .. "Pastern", function(p) p.Color = white end)
		if kind == "sock" or kind == "stocking" then
			each(model, leg .. "Fetlock", function(p) p.Color = white end)
			each(model, leg .. "Lower", function(p) p.Color = white end)
		end
		if kind == "stocking" then
			each(model, leg .. "Knee", function(p) p.Color = white end)
		end
	end

	-- feathering on heavy horses
	if look.feather then
		local fc = col(look.featherColor or look.mane)
		for _, leg in ipairs(LEGS) do
			local f = model:FindFirstChild(leg .. "Fetlock")
			local lower = model:FindFirstChild(leg .. "Lower")
			if f and lower then
				mark(model, lower, Vector3.new(0.6, 0.55, 0.66), f.CFrame * CFrame.new(0, 0.02, 0.06), (look.legs and look.legs[leg]) and white or fc, Enum.Material.Fabric)
			end
		end
	end

	-- coat pattern
	local pat = look.pattern
	if pat then
		local pc = col(pat.color)
		if pat.kind == "dapple" then
			scatter(model, rng, BODY_HOSTS, 44, 0.28, 0.5, pc, -0.6, 0.9)
			scatter(model, rng, { "Neck" }, 6, 0.22, 0.34, pc, -1, 1)
		elseif pat.kind == "roan" then
			scatter(model, rng, { "Body", "Rump", "Chest", "Shoulders", "Neck", "Belly" }, 96, 0.1, 0.17, pc, -1, 1)
		elseif pat.kind == "fleabit" then
			scatter(model, rng, { "Body", "Rump", "Chest", "Shoulders", "Neck", "Head", "Cheek" }, 84, 0.08, 0.14, pc, -1, 1)
		elseif pat.kind == "pinto" then
			local n = rng:NextInteger(5, 8)
			for i = 1, n do
				local host = model:FindFirstChild(({ "Body", "Rump", "Chest", "Neck", "Body", "Shoulders" })[rng:NextInteger(1, 6)])
				local s = rng:NextNumber(1.0, 1.9)
				if host then spot(model, host, randDir(rng, -0.8, 0.7, true), s, s * rng:NextNumber(0.7, 1.3), pc, 0.09) end
			end
			for _, leg in ipairs(LEGS) do
				if rng:NextNumber() < 0.45 then
					each(model, leg .. "Upper", function(p) p.Color = pc end)
					each(model, leg .. "Knee", function(p) p.Color = pc end)
					each(model, leg .. "Lower", function(p) p.Color = pc end)
					each(model, leg .. "Fetlock", function(p) p.Color = pc end)
					each(model, leg .. "Pastern", function(p) p.Color = pc end)
				end
			end
		elseif pat.kind == "appaloosa" then
			local rump = model:FindFirstChild("Rump")
			if rump then
				local blanket = mark(model, rump, rump.Size * Vector3.new(1.03, 0.8, 1.03), rump.CFrame * CFrame.new(0, 0.32, 0.05), pc)
				for _ = 1, 22 do
					local s = rng:NextNumber(0.14, 0.26)
					spot(model, blanket, randDir(rng, 0.1, 1), s, s, col(look.points))
				end
			end
			each(model, "Muzzle", function(p) p.Color = Color3.fromHex("#b89a88") end)
		elseif pat.kind == "dorsal" then
			for _, h in ipairs({ { "Withers", 1.3 }, { "Body", 3.4 }, { "Rump", 1.9 } }) do
				local host = model:FindFirstChild(h[1])
				if host then spot(model, host, Vector3.new(0, 1, 0), 0.16, h[2], pc, 0.07) end
			end
			-- leg barring
			for _, leg in ipairs(LEGS) do
				each(model, leg .. "Knee", function(p) p.Color = pc end)
			end
		end
	end

	end -- template look

	-- iconic touches
	if glow then
		local neck = model:FindFirstChild("Neck")
		if neck then
			local light = Instance.new("PointLight")
			light.Color = glow
			light.Range = 10
			light.Brightness = 0.8
			light.Parent = neck
		end
	end
	if look.embers and not model:GetAttribute("BodyV") then
		for _, leg in ipairs(LEGS) do
			local hoof = model:FindFirstChild(leg .. "Hoof")
			if hoof then
				local e = Instance.new("ParticleEmitter")
				e.Name = "Embers"
				e.Color = ColorSequence.new(Color3.fromHex("#ffb347"), Color3.fromHex("#ff4a1a"))
				e.LightEmission = 1
				e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0) })
				e.Lifetime = NumberRange.new(0.4, 0.8)
				e.Speed = NumberRange.new(2, 5)
				e.SpreadAngle = Vector2.new(60, 60)
				e.Acceleration = Vector3.new(0, 6, 0)
				e.Rate = 0
				e.Parent = hoof
			end
		end
	end

	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and p.CastShadow and math.max(p.Size.X, p.Size.Y, p.Size.Z) < L.ShadowMinSize then
			p.CastShadow = false
		end
	end

	-- size
	local s = (look.scale or 1) * L.Size
	if math.abs(s - 1) > 0.001 then model:ScaleTo(s) end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then hum.HipHeight = 2.8 * s end
	if model:GetAttribute("BarrelHalfWidth") and not model:GetAttribute("BarrelScaled") then
		for _, a in ipairs({ "BarrelHalfWidth", "BarrelTop", "BarrelBottom" }) do
			if model:GetAttribute(a) then model:SetAttribute(a, model:GetAttribute(a) * s) end
		end
		model:SetAttribute("BarrelScaled", true)
	end
	model:SetAttribute("Scale", s)
	model:SetAttribute("Size", s)
	return model
end

return L
