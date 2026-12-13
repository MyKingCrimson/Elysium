-- Elysium: Ringbearers — placeholder creature models (shared)
-- Put this ModuleScript in ReplicatedStorage.Skills, named "CreatureModels".
--
-- Builds blocky stand-in bodies from parts (no uploaded meshes): small
-- (hares), bird (grouse) and quad (deer, boar, wolf, bear). The server builds
-- them; legs, head and tail hang on Motor6Ds named Leg<FL|FR|BL|BR>, Neck and
-- Tail so clients can animate them (CreatureModels.animate). Replace a look
-- with a real model later by keeping those joint names.

local M = {}

local function hex(s) return Color3.fromHex(s) end

local function part(model, name, size, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = true
	p.Parent = model
	return p
end

-- joins child to parent at the joint point (in parent space); child hangs from it
local function motor(name, parent, child, jointInParent, childOffset)
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = parent
	m.Part1 = child
	m.C0 = jointInParent
	m.C1 = childOffset
	m.Parent = parent
	return m
end

local function weld(parent, child, offset)
	local w = Instance.new("Weld")
	w.Part0 = parent
	w.Part1 = child
	w.C0 = offset
	w.Parent = parent
	return w
end

-- returns the Model (not parented). def = SkillConfig.Creatures[id]
function M.build(id, def)
	local look = def.look or {}
	local s = look.size or 1
	local col = hex(look.color or "#7a6a58")
	local belly = hex(look.belly or look.color or "#9a8a78")
	local model = Instance.new("Model")
	model.Name = def.name or id

	local bodyLen, bodyH, bodyW, legLen
	if look.kind == "small" then
		bodyLen, bodyH, bodyW, legLen = 2.2, 1.3, 1.2, 0.6
	elseif look.kind == "bird" then
		bodyLen, bodyH, bodyW, legLen = 1.6, 1.2, 1.1, 0.7
	else
		bodyLen, bodyH, bodyW, legLen = 4.2, 1.9, 1.7, 2.3
		if look.stocky then bodyH, bodyW, legLen = 2.3, 2.1, 1.7 end
	end
	bodyLen, bodyH, bodyW, legLen = bodyLen * s, bodyH * s, bodyW * s, legLen * s

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(bodyW, bodyH, bodyLen)
	root.Transparency = 1
	root.CanCollide = true
	root.CanTouch = false
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	root.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.3, 0.1)
	root.Parent = model
	model.PrimaryPart = root

	local body = part(model, "Body", Vector3.new(bodyW, bodyH, bodyLen), col)
	body.CanQuery = true
	weld(root, body, CFrame.new())
	local underside = part(model, "Belly", Vector3.new(bodyW * 0.86, bodyH * 0.35, bodyLen * 0.8), belly)
	weld(body, underside, CFrame.new(0, -bodyH * 0.38, 0))

	-- head on a neck joint at the front-top of the body (-Z is forward)
	local headSize
	if look.kind == "bird" then
		headSize = Vector3.new(0.6, 0.6, 0.7) * s
	elseif look.kind == "small" then
		headSize = Vector3.new(0.8, 0.8, 0.9) * s
	else
		headSize = Vector3.new(bodyW * 0.62, bodyH * 0.62, bodyLen * 0.3)
	end
	local head = part(model, "Head", headSize, col)
	local neckPt = CFrame.new(0, bodyH * 0.32, -bodyLen * 0.5)
	motor("Neck", body, head, neckPt, CFrame.new(0, -headSize.Y * 0.2, headSize.Z * 0.35))
	local snout = part(model, "Snout", Vector3.new(headSize.X * 0.55, headSize.Y * 0.5, headSize.Z * (look.kind == "bird" and 0.55 or 0.6)),
		look.kind == "bird" and hex("#c9a14a") or belly)
	weld(head, snout, CFrame.new(0, -headSize.Y * 0.15, -headSize.Z * 0.65))
	for _, x in ipairs({ -1, 1 }) do
		local eye = part(model, "Eye", Vector3.new(0.12, 0.12, 0.12) * math.max(s, 0.6), look.glow and hex(look.glow) or Color3.new(0.05, 0.04, 0.03), look.glow and Enum.Material.Neon or nil)
		weld(head, eye, CFrame.new(x * headSize.X * 0.45, headSize.Y * 0.15, -headSize.Z * 0.3))
	end

	-- ears, antlers, tusks
	if look.ears == "long" then
		for _, x in ipairs({ -1, 1 }) do
			local e = part(model, "Ear", Vector3.new(0.18, 0.9, 0.3) * s, col)
			weld(head, e, CFrame.new(x * headSize.X * 0.25, headSize.Y * 0.85, headSize.Z * 0.15) * CFrame.Angles(0.25, 0, x * 0.15))
		end
	elseif look.ears == "pointed" or look.ears == "round" then
		for _, x in ipairs({ -1, 1 }) do
			local sz = look.ears == "pointed" and Vector3.new(0.3, 0.5, 0.2) or Vector3.new(0.35, 0.3, 0.2)
			local e = part(model, "Ear", sz * s, col)
			weld(head, e, CFrame.new(x * headSize.X * 0.32, headSize.Y * 0.6, headSize.Z * 0.2))
		end
	end
	if look.antlers then
		for _, x in ipairs({ -1, 1 }) do
			local a = part(model, "Antler", Vector3.new(0.15, 1.4, 0.15) * s, hex("#cbb08a"))
			weld(head, a, CFrame.new(x * headSize.X * 0.3, headSize.Y * 1.0, headSize.Z * 0.1) * CFrame.Angles(-0.2, 0, x * 0.45))
			local b = part(model, "Antler", Vector3.new(0.12, 0.7, 0.12) * s, hex("#cbb08a"))
			weld(a, b, CFrame.new(0, 0.35 * s, -0.25 * s) * CFrame.Angles(-0.9, 0, 0))
		end
	end
	if look.tusks then
		for _, x in ipairs({ -1, 1 }) do
			local t = part(model, "Tusk", Vector3.new(0.12, 0.45, 0.12) * s, hex("#efe4cc"))
			weld(snout, t, CFrame.new(x * headSize.X * 0.3, 0.15 * s, -headSize.Z * 0.2) * CFrame.Angles(-0.4, 0, x * 0.3))
		end
	end

	-- legs (quads and hares) or two legs (birds)
	local legW = (look.kind == "quad") and math.max(0.35, bodyW * 0.24) or 0.22 * s
	local legSpots = look.kind == "bird"
		and { { "LegBL", -0.25, 0.1 }, { "LegBR", 0.25, 0.1 } }
		or { { "LegFL", -0.32, -0.38 }, { "LegFR", 0.32, -0.38 }, { "LegBL", -0.32, 0.38 }, { "LegBR", 0.32, 0.38 } }
	for _, spot in ipairs(legSpots) do
		local leg = part(model, spot[1], Vector3.new(legW, legLen, legW), look.kind == "bird" and hex("#c9a14a") or col)
		local hip = CFrame.new(spot[2] * bodyW, -bodyH * 0.35, spot[3] * bodyLen)
		motor(spot[1], body, leg, hip, CFrame.new(0, legLen * 0.5, 0))
	end

	-- tail
	local tailSize = look.tail == "bushy" and Vector3.new(0.45, 0.45, 1.6) * s
		or (look.kind == "bird" and Vector3.new(0.7, 0.15, 0.8) * s or Vector3.new(0.25, 0.25, 0.5) * s)
	local tail = part(model, "Tail", tailSize, look.kind == "small" and hex("#efe6d6") or col)
	motor("Tail", body, tail, CFrame.new(0, bodyH * 0.3, bodyLen * 0.5), CFrame.new(0, 0, -tailSize.Z * 0.45) * CFrame.Angles(look.kind == "bird" and -0.3 or 0.5, 0, 0))

	if look.glow then
		local light = Instance.new("PointLight")
		light.Color = hex(look.glow)
		light.Range = 14
		light.Brightness = 1.4
		light.Parent = body
	end

	local hum = Instance.new("Humanoid")
	hum.MaxHealth = def.hp
	hum.Health = def.hp
	hum.WalkSpeed = def.speed
	hum.HipHeight = math.max(0.2, legLen - bodyH * 0.15) -- root bottom to the feet
	hum.DisplayName = def.name
	hum.HealthDisplayDistance = 40
	hum.NameDisplayDistance = 40
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	hum.RequiresNeck = false
	hum.BreakJointsOnDeath = false
	hum.AutoJumpEnabled = true
	hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Swimming, true)
	hum.Parent = model

	model:SetAttribute("CreatureId", id)
	model:SetAttribute("Level", def.level)
	return model
end

-- Client: swings legs, bobs the neck and wags the tail from the root's speed.
-- state = { phase = number } per model, owned by the caller.
local LEG_PHASE = { LegFL = 0, LegBR = 0, LegFR = math.pi, LegBL = math.pi }
function M.animate(model, state, dt)
	local root = model.PrimaryPart
	local body = model:FindFirstChild("Body")
	if not (root and body) then return end
	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local dead = model:GetAttribute("Corpse")
	state.phase = (state.phase or 0) + dt * (2 + speed * 0.55)
	local amp = dead and 0 or math.clamp(speed / 14, 0, 1) * 0.75
	for _, m in ipairs(body:GetChildren()) do
		if m:IsA("Motor6D") then
			local ph = LEG_PHASE[m.Name]
			if ph then
				m.Transform = CFrame.Angles(math.sin(state.phase + ph) * amp, 0, 0)
			elseif m.Name == "Neck" then
				m.Transform = CFrame.Angles(dead and 0.6 or math.sin(state.phase * 2) * 0.06 * (0.3 + amp), 0, 0)
			elseif m.Name == "Tail" then
				m.Transform = CFrame.Angles(0, math.sin(state.phase * 1.7) * (dead and 0 or 0.25), 0)
			end
		end
	end
end

return M
