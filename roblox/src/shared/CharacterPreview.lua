-- Elysium: Ringbearers — live 3D character preview (client)
-- Put this ModuleScript in ReplicatedStorage, named "CharacterPreview".
--
-- A ViewportFrame with a WorldModel holding a copy of a character, with a
-- breathing idle, drag (mouse or touch) to turn it, wheel or pinch to zoom,
-- and the right stick / triggers on a gamepad. Used by the equipment menu
-- (with the X-ray body view) and by character creation.
--
--   local Preview = require(ReplicatedStorage.CharacterPreview)
--   local pv = Preview.new(frame)            -- fills the frame
--   pv:setModel(Preview.cloneCharacter(char)) -- or any R15 model
--   pv:setXray(true); pv.RegionHovered:Connect(fn); pv:destroy()

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")

local BODY = require(script.Parent:WaitForChild("BodyData"))

local Preview = {}
Preview.__index = Preview

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
Preview.CFG = {
	FieldOfView = 26,
	Pitch = -6, -- degrees the camera looks down
	StartYaw = 200, -- degrees; 180 = straight at the face, a little off reads better
	ZoomMin = 0.45, ZoomMax = 1.35, ZoomStart = 1, -- fraction of the full-body distance
	DragSpeed = 0.45, -- degrees per pixel
	StickSpeed = 160, -- degrees per second at full right stick
	WheelStep = 0.1,
	Spin = 0, -- degrees per second of idle turning (0 = still)
	Idle = { Breath = 2.2, BreathAmount = 2.2, LookAmount = 9, LookSpeed = 0.23, ArmSway = 3 },
	Ambient = Color3.fromRGB(120, 112, 100),
	LightColor = Color3.fromRGB(255, 236, 205),
	LightDirection = Vector3.new(-0.6, -1, 0.8),
	Floor = true,
}
local CFG = Preview.CFG

-- A copy of a live character that is safe to put in a viewport.
function Preview.cloneCharacter(char)
	local was = char.Archivable
	char.Archivable = true
	local ok, clone = pcall(function() return char:Clone() end)
	char.Archivable = was
	if not ok or not clone then return nil end
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ModuleScript") or d:IsA("Sound")
			or d:IsA("ForceField") or d:IsA("Highlight") or d:IsA("BillboardGui") or d:IsA("ProximityPrompt")
			or d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") then
			d:Destroy()
		end
	end
	return clone
end

local JOINTS = {
	"Waist", "Neck", "Root", "LeftShoulder", "RightShoulder", "LeftElbow", "RightElbow",
	"LeftHip", "RightHip", "LeftKnee", "RightKnee",
}

function Preview.new(parent, opts)
	opts = opts or {}
	local self = setmetatable({}, Preview)
	self.yaw = math.rad(opts.yaw or CFG.StartYaw)
	self.zoom = CFG.ZoomStart
	self.xray = false
	self.hoverRegion = nil
	self.selectedRegion = nil
	self.connections = {}
	self.saved = {} -- part -> { Transparency, Color, Material } while in X-ray
	self.regionTint = {} -- region id -> Color3 (installed upgrades)
	local hovered = Instance.new("BindableEvent")
	local clicked = Instance.new("BindableEvent")
	self._hovered, self._clicked = hovered, clicked
	self.RegionHovered = hovered.Event
	self.RegionClicked = clicked.Event

	local vp = Instance.new("ViewportFrame")
	vp.Name = "Preview"
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1, 1)
	vp.Ambient = CFG.Ambient
	vp.LightColor = CFG.LightColor
	vp.LightDirection = CFG.LightDirection
	vp.Active = true
	vp.Parent = parent
	self.viewport = vp
	local world = Instance.new("WorldModel")
	world.Parent = vp
	self.world = world
	local cam = Instance.new("Camera")
	cam.FieldOfView = CFG.FieldOfView
	cam.Parent = vp
	vp.CurrentCamera = cam
	self.camera = cam

	self:_bindInput()
	table.insert(self.connections, RunService.RenderStepped:Connect(function(dt) self:_step(dt) end))
	return self
end

---------------------------------------------------------------------------
-- Model
---------------------------------------------------------------------------
function Preview:setModel(model)
	if self.model then self.model:Destroy() end
	self.saved = {}
	self.bones = nil
	self.model = model
	if not model then return end
	local root = model:FindFirstChild("HumanoidRootPart")
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = d == root
			d.CastShadow = false
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	model:PivotTo(CFrame.new(0, 0, 0))
	model.Parent = self.world
	-- frame on the body (armor and hair excluded so the camera doesn't jump on equip)
	local minY, maxY = math.huge, -math.huge
	for _, name in ipairs({ "Head", "LeftFoot", "RightFoot", "UpperTorso" }) do
		local p = model:FindFirstChild(name)
		if p then
			minY = math.min(minY, p.Position.Y - p.Size.Y / 2)
			maxY = math.max(maxY, p.Position.Y + p.Size.Y / 2)
		end
	end
	if minY == math.huge then
		local cf, size = model:GetBoundingBox()
		minY, maxY = cf.Position.Y - size.Y / 2, cf.Position.Y + size.Y / 2
	end
	self.height = maxY - minY
	self.feet = minY
	local head = model:FindFirstChild("Head")
	self.headY = head and head.Position.Y or maxY - 0.6
	self.joints = {}
	for _, j in ipairs(model:GetDescendants()) do
		if j:IsA("Motor6D") and table.find(JOINTS, j.Name) then self.joints[j.Name] = j end
	end
	if CFG.Floor and not self.floor then
		local f = Instance.new("Part")
		f.Name = "Floor"
		f.Shape = Enum.PartType.Cylinder
		f.Anchored = true
		f.Color = Color3.fromHex("#1e1a16")
		f.Material = Enum.Material.SmoothPlastic
		f.Size = Vector3.new(0.2, 5, 5)
		f.Parent = self.world
		local ring = f:Clone()
		ring.Name = "FloorRing"
		ring.Color = Color3.fromHex("#c9a14a")
		ring.Size = Vector3.new(0.18, 5.3, 5.3)
		ring.Parent = self.world
		self.floor, self.floorRing = f, ring
	end
	if self.floor then
		self.floor.CFrame = CFrame.new(0, self.feet - 0.1, 0) * CFrame.Angles(0, 0, math.rad(90))
		self.floorRing.CFrame = CFrame.new(0, self.feet - 0.115, 0) * CFrame.Angles(0, 0, math.rad(90))
	end
	if self.xray then
		self.xray = false
		self:setXray(true)
	end
end

---------------------------------------------------------------------------
-- Camera and idle
---------------------------------------------------------------------------
function Preview:_step(dt)
	local model = self.model
	if not (model and model.Parent and self:_visible()) then return end
	local t = os.clock()
	if self.stick and self.stick.Magnitude > 0.15 then
		self.yaw -= math.rad(self.stick.X * CFG.StickSpeed * dt)
	elseif CFG.Spin ~= 0 and not self.dragging then
		self.yaw += math.rad(CFG.Spin * dt)
	end
	if self.trigger and math.abs(self.trigger) > 0.1 then
		self:setZoom(self.zoom - self.trigger * dt * 0.8)
	end
	-- camera: full body at zoom 1, the head and shoulders when zoomed in
	local h = self.height or 5.5
	local zoomT = math.clamp((CFG.ZoomStart - self.zoom) / (CFG.ZoomStart - CFG.ZoomMin), 0, 1)
	local centerY = (self.feet or 0) + h * 0.5
	centerY = centerY + ((self.headY or centerY) - h * 0.12 - centerY) * zoomT
	local fullDist = (h * 0.62) / math.tan(math.rad(CFG.FieldOfView / 2))
	local dist = fullDist * self.zoom
	local focus = Vector3.new(0, centerY, 0)
	self.camera.CFrame = CFrame.new(focus) * CFrame.Angles(0, self.yaw, 0) * CFrame.Angles(math.rad(CFG.Pitch), 0, 0) * CFrame.new(0, 0, dist)
	self.camera.Focus = CFrame.new(focus)
	-- breathing idle on the joints
	local I = CFG.Idle
	local j = self.joints or {}
	local b = math.sin(t * math.pi * 2 / I.Breath)
	local look = math.sin(t * I.LookSpeed * math.pi * 2) * math.sin(t * I.LookSpeed * 1.7)
	local R = math.rad
	if j.Waist then j.Waist.Transform = CFrame.Angles(R(b * I.BreathAmount * 0.5), R(look * 3), 0) end
	if j.Neck then j.Neck.Transform = CFrame.Angles(R(-b * I.BreathAmount * 0.4), R(look * I.LookAmount), 0) end
	if j.LeftShoulder then j.LeftShoulder.Transform = CFrame.Angles(R(b * 1.5), 0, R(-5 - b * I.ArmSway)) end
	if j.RightShoulder then j.RightShoulder.Transform = CFrame.Angles(R(b * 1.5), 0, R(5 + b * I.ArmSway)) end
	if j.LeftElbow then j.LeftElbow.Transform = CFrame.Angles(R(8 + b * 2), 0, 0) end
	if j.RightElbow then j.RightElbow.Transform = CFrame.Angles(R(8 + b * 2), 0, 0) end
	if j.Root then j.Root.Transform = CFrame.new(0, b * 0.02, 0) end
end

function Preview:setZoom(z)
	self.zoom = math.clamp(z, CFG.ZoomMin, CFG.ZoomMax)
end

function Preview:rotate(degrees)
	self.yaw += math.rad(degrees)
end

function Preview:resetView()
	self.yaw = math.rad(CFG.StartYaw)
	self.zoom = CFG.ZoomStart
end

-- set by the owner while a gamepad drives the menu
function Preview:setGamepad(stick, trigger)
	self.stick = stick
	self.trigger = trigger
end

---------------------------------------------------------------------------
-- Input: drag to turn, wheel / pinch to zoom, hover and click regions
---------------------------------------------------------------------------
local function over(gui, pos)
	local p, s = gui.AbsolutePosition, gui.AbsoluteSize
	return pos.X >= p.X and pos.X <= p.X + s.X and pos.Y >= p.Y and pos.Y <= p.Y + s.Y
end

-- screen position (with the top bar inset) of an input
local function screenPos(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.MouseButton1 then
		return UserInputService:GetMouseLocation()
	end
	local inset = GuiService:GetGuiInset()
	return Vector2.new(input.Position.X, input.Position.Y) + inset
end

function Preview:_visible()
	local vp = self.viewport
	if not (vp.Parent and vp.Visible) then return false end
	local gui = vp:FindFirstAncestorWhichIsA("ScreenGui")
	if not (gui and gui.Enabled) then return false end
	local node = vp
	while node and node:IsA("GuiObject") do
		if not node.Visible then return false end
		node = node.Parent
	end
	return true
end

function Preview:_bindInput()
	local vp = self.viewport
	local c = self.connections
	local dragStart, lastPos, moved
	table.insert(c, vp.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			if self.touchCount and self.touchCount > 1 then return end
			self.dragging = true
			dragStart = screenPos(input)
			lastPos = dragStart
			moved = false
		end
	end))
	table.insert(c, UserInputService.InputChanged:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch then
			local pos = screenPos(input)
			if self.dragging and lastPos then
				local d = pos - lastPos
				lastPos = pos
				if (pos - dragStart).Magnitude > 6 then moved = true end
				if moved then self.yaw -= math.rad(d.X * CFG.DragSpeed) end
			elseif t == Enum.UserInputType.MouseMovement and self.xray and self:_visible() then
				self:_hover(pos)
			end
		end
	end))
	table.insert(c, UserInputService.InputEnded:Connect(function(input)
		local t = input.UserInputType
		if (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch) and self.dragging then
			self.dragging = false
			-- a click or tap that did not drag picks a region in X-ray
			if not moved and self.xray and self:_visible() then
				local pos = screenPos(input)
				local region = self:regionAt(pos)
				if region then self._clicked:Fire(region) end
			end
		end
	end))
	-- pinch to zoom
	table.insert(c, UserInputService.TouchPinch:Connect(function(positions, scale, _, state)
		if not self:_visible() or not positions[1] then return end
		local inset = GuiService:GetGuiInset()
		if not over(vp, positions[1] + inset) then return end
		if state == Enum.UserInputState.Begin then
			self.pinchStart = self.zoom
			self.dragging = false
		elseif self.pinchStart then
			self:setZoom(self.pinchStart / math.max(scale, 0.1))
		end
	end))
end

-- The owner calls this while its menu is open (the wheel would otherwise
-- also zoom the game camera).
function Preview:captureWheel(on)
	local name = "ElysiumPreviewWheel" .. tostring(self):sub(-6)
	if on then
		ContextActionService:BindActionAtPriority(name, function(_, state, input)
			if state ~= Enum.UserInputState.Change then return Enum.ContextActionResult.Pass end
			if not (self:_visible() and over(self.viewport, UserInputService:GetMouseLocation())) then
				return Enum.ContextActionResult.Sink -- don't zoom the world camera behind the menu either
			end
			self:setZoom(self.zoom - input.Position.Z * CFG.WheelStep)
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 20, Enum.UserInputType.MouseWheel)
	else
		ContextActionService:UnbindAction(name)
	end
end

---------------------------------------------------------------------------
-- Ray into the viewport's world
---------------------------------------------------------------------------
function Preview:partAt(pos)
	local vp, cam = self.viewport, self.camera
	local size = vp.AbsoluteSize
	if size.X < 1 or size.Y < 1 then return nil end
	local rel = (pos - vp.AbsolutePosition) / size
	if rel.X < 0 or rel.X > 1 or rel.Y < 0 or rel.Y > 1 then return nil end
	local tanY = math.tan(math.rad(cam.FieldOfView) / 2)
	local dx = (rel.X * 2 - 1) * tanY * (size.X / size.Y)
	local dy = (1 - rel.Y * 2) * tanY
	local cf = cam.CFrame
	local dir = (cf.RightVector * dx + cf.UpVector * dy + cf.LookVector).Unit
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { self.model }
	local hit = self.world:Raycast(cf.Position, dir * 200, params)
	return hit and hit.Instance
end

function Preview:regionAt(pos)
	local part = self:partAt(pos)
	if not part then return nil end
	return part:GetAttribute("BodyRegion") or BODY.RegionOfPart[part.Name]
end

function Preview:_hover(pos)
	local region = self:regionAt(pos)
	if region ~= self.hoverRegion then
		self.hoverRegion = region
		self:_paintRegions()
		self._hovered:Fire(region)
	end
end

---------------------------------------------------------------------------
-- X-ray: armor and hair hidden, the body glassy, a skeleton inside
---------------------------------------------------------------------------
local function regionOf(part)
	return part:GetAttribute("BodyRegion") or BODY.RegionOfPart[part.Name]
end

local function boneFor(model, part, folder)
	local B = BODY.CFG.XrayBone
	local function bone(size, offset, shape, rot)
		local b = Instance.new("Part")
		b.Name = "Bone"
		b.Shape = shape or Enum.PartType.Block
		b.Size = size
		b.Color = B.color
		b.Transparency = B.transparency
		b.Material = Enum.Material.SmoothPlastic
		b.CanQuery = false
		b.CanCollide = false
		b.Massless = true
		b.CastShadow = false
		b.CFrame = part.CFrame * offset * (rot or CFrame.identity)
		local w = Instance.new("WeldConstraint")
		w.Part0 = part
		w.Part1 = b
		w.Parent = b
		b.Parent = folder
		return b
	end
	local s = part.Size
	local n = part.Name
	if n == "Head" then
		bone(Vector3.new(s.X * 0.72, s.Y * 0.72, s.Z * 0.75), CFrame.new(0, s.Y * 0.06, 0), Enum.PartType.Ball)
		bone(Vector3.new(s.X * 0.5, s.Y * 0.18, s.Z * 0.45), CFrame.new(0, -s.Y * 0.28, -s.Z * 0.08))
	elseif n == "UpperTorso" then
		bone(Vector3.new(s.X * 0.09, s.Y * 0.95, s.Z * 0.12), CFrame.new(0, 0, s.Z * 0.22)) -- spine
		bone(Vector3.new(s.X * 0.08, s.Y * 0.55, s.Z * 0.06), CFrame.new(0, s.Y * 0.1, -s.Z * 0.36)) -- sternum
		for i = 0, 3 do
			bone(Vector3.new(s.X * (0.72 - i * 0.07), s.Y * 0.045, s.Z * 0.62), CFrame.new(0, s.Y * (0.28 - i * 0.17), 0))
		end
		bone(Vector3.new(s.X * 0.8, s.Y * 0.06, s.Z * 0.1), CFrame.new(0, s.Y * 0.42, -s.Z * 0.2)) -- collarbones
	elseif n == "LowerTorso" then
		bone(Vector3.new(s.X * 0.09, s.Y * 0.9, s.Z * 0.12), CFrame.new(0, s.Y * 0.1, s.Z * 0.22))
		bone(Vector3.new(s.X * 0.75, s.Y * 0.4, s.Z * 0.45), CFrame.new(0, -s.Y * 0.15, 0)) -- pelvis
	elseif n:find("Hand") or n:find("Foot") then
		bone(Vector3.new(s.X * 0.55, s.Y * 0.5, s.Z * 0.7), CFrame.identity)
	else
		-- long bone along the limb: a cylinder (its axis is X, so turn it upright)
		bone(Vector3.new(s.Y * 0.88, math.min(s.X, s.Z) * 0.24, math.min(s.X, s.Z) * 0.24), CFrame.identity,
			Enum.PartType.Cylinder, CFrame.Angles(0, 0, math.rad(90)))
	end
end

function Preview:setXray(on)
	if on == self.xray then return end
	self.xray = on
	local model = self.model
	if not model then return end
	if on then
		local X = BODY.CFG.XrayBody
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
				self.saved[d] = { d.Transparency, d.Color, d.Material }
				if regionOf(d) and d.Parent == model then
					d.Transparency = X.transparency
					d.Color = X.color
					d.Material = Enum.Material.SmoothPlastic
				elseif regionOf(d) then
					-- the drawn eyes: lit, and pickable for the Eyes region
					d.Material = Enum.Material.Neon
					d.CanQuery = true
				else
					d.Transparency = 1 -- armor, hair, weapons, brows
					d.CanQuery = false
				end
			elseif d:IsA("Decal") then
				self.saved[d] = { d.Transparency }
				d.Transparency = 1
			end
		end
		local folder = Instance.new("Model")
		folder.Name = "XrayBones"
		for _, d in ipairs(model:GetChildren()) do
			if d:IsA("BasePart") and BODY.RegionOfPart[d.Name] then boneFor(model, d, folder) end
		end
		-- joints: a gilt bead at every joint
		local J = BODY.CFG.XrayJoint
		for _, m in ipairs(model:GetDescendants()) do
			if m:IsA("Motor6D") and m.Part0 and m.Part1 and m.Name ~= "Root" then
				local bead = Instance.new("Part")
				bead.Name = "Joint"
				bead.Shape = Enum.PartType.Ball
				local r = math.min(m.Part1.Size.X, m.Part1.Size.Z) * 0.3
				bead.Size = Vector3.new(r, r, r)
				bead.Color = J.color
				bead.Transparency = J.transparency
				bead.Material = Enum.Material.SmoothPlastic
				bead.CanQuery = false
				bead.Massless = true
				bead.CFrame = m.Part1.CFrame * m.C1
				local w = Instance.new("WeldConstraint")
				w.Part0 = m.Part1
				w.Part1 = bead
				w.Parent = bead
				bead.Parent = folder
			end
		end
		folder.Parent = model
		self.bones = folder
		self:_paintRegions()
	else
		for inst, v in pairs(self.saved) do
			if inst.Parent then
				if inst:IsA("Decal") then
					inst.Transparency = v[1]
				else
					inst.Transparency, inst.Color, inst.Material = v[1], v[2], v[3]
				end
			end
		end
		self.saved = {}
		if self.bones then self.bones:Destroy() end
		self.bones = nil
		self.hoverRegion = nil
	end
end

-- region id -> Color3 for installed upgrades (drawn under hover/selection)
function Preview:setRegionTints(map)
	self.regionTint = map or {}
	self:_paintRegions()
end

function Preview:selectRegion(id)
	self.selectedRegion = id
	self:_paintRegions()
end

function Preview:hoverRegionId(id)
	self.hoverRegion = id
	self:_paintRegions()
end

function Preview:_paintRegions()
	if not (self.xray and self.model) then return end
	local X, C = BODY.CFG.XrayBody, BODY.CFG
	for _, d in ipairs(self.model:GetChildren()) do
		if d:IsA("BasePart") then
			local r = BODY.RegionOfPart[d.Name]
			if r then
				local color, tr = self.regionTint[r] or X.color, X.transparency
				if r == self.selectedRegion then
					color, tr = C.Selected, 0.45
				elseif r == self.hoverRegion then
					color, tr = C.Hover, 0.55
				end
				d.Color = color
				d.Transparency = tr
			end
		end
	end
	local face = self.model:FindFirstChild("ElysiumFace")
	if face then
		for _, e in ipairs(face:GetChildren()) do
			if e:GetAttribute("BodyRegion") == "Eyes" then
				local saved = self.saved[e]
				e.Color = (self.selectedRegion == "Eyes" and C.Selected) or (self.hoverRegion == "Eyes" and C.Hover)
					or (saved and saved[2]) or e.Color
			end
		end
	end
end

function Preview:destroy()
	self:captureWheel(false)
	for _, c in ipairs(self.connections) do c:Disconnect() end
	self.connections = {}
	self.viewport:Destroy()
end

return Preview
