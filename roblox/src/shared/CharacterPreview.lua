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
--
-- [CharacterCreator] opts.stage = { world, camera, origin, frame(self) -> centreY, span, shift, setFocus }
-- shows the figure in the real world instead (CreatorStage): the world camera looks at it, the
-- game's own light falls on it, and `frame` decides what fits in the picture (studs).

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

-- A body joint as { joint, p0, p1, c0, c1 }: a Motor6D, or an
-- AnimationConstraint (Roblox's newer avatar joints) between two attachments.
local function jointInfo(d)
	if d:IsA("Motor6D") and d.Part0 and d.Part1 then
		return { joint = d, name = d.Name, p0 = d.Part0, p1 = d.Part1, c0 = d.C0, c1 = d.C1 }
	end
	if d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1
		and d.Attachment0.Parent and d.Attachment0.Parent:IsA("BasePart")
		and d.Attachment1.Parent and d.Attachment1.Parent:IsA("BasePart") then
		return { joint = d, name = d.Name, p0 = d.Attachment0.Parent, p1 = d.Attachment1.Parent,
			c0 = d.Attachment0.CFrame, c1 = d.Attachment1.CFrame }
	end
	return nil
end
Preview.jointInfo = jointInfo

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

	self.stage = opts.stage
	self.origin = opts.stage and opts.stage.origin or CFrame.identity
	if self.stage then
		-- the frame only catches the drag; the figure stands in the world behind it
		local area = Instance.new("Frame")
		area.Name = "Preview"
		area.BackgroundTransparency = 1
		area.Size = UDim2.fromScale(1, 1)
		area.Active = true
		area.Parent = parent
		self.viewport = area
		self.world = self.stage.world
		self.camera = self.stage.camera
	else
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
	end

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
	self.chain = {}
	self.joints = {}
	if not model then return end
	local root = model:FindFirstChild("HumanoidRootPart")
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		if self.stage then
			-- the joints are posed by hand: a live humanoid in the world would die without them
			hum.RequiresNeck = false
			hum.BreakJointsOnDeath = false
			hum.EvaluateStateMachine = false
			hum.PlatformStand = true
		end
	end
	-- The body is posed by hand (forward kinematics from the Motor6Ds), so it
	-- never depends on whatever pose the character was in when copied, and
	-- does not rely on the viewport's world solving joints. Body parts are
	-- anchored, their joints off; anything welded to a body part (armor,
	-- hair, weapon, bones) is unanchored and follows it.
	local motors = {}
	local seen = {}
	for _, d in ipairs(model:GetDescendants()) do
		local info = jointInfo(d)
		if info and not seen[info.p1] then
			seen[info.p1] = true -- one joint per part (a part can't have two parents)
			table.insert(motors, info)
			if table.find(JOINTS, info.name) then self.joints[info.name] = d end
		elseif d:IsA("BallSocketConstraint") or d:IsA("HingeConstraint") then
			d.Enabled = false -- the newer avatar joints' limits: not needed for a posed figure
		end
	end
	local bodyParts = { [root or false] = true }
	for _, m in ipairs(motors) do
		bodyParts[m.p0] = true
		bodyParts[m.p1] = true
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = bodyParts[d] == true
			d.CastShadow = self.stage ~= nil
			if self.stage then d.CanCollide, d.CanTouch, d.CanQuery = false, false, false end
		end
	end
	-- order the joints from the root outwards
	local placed = { [root or false] = true }
	local remaining = motors
	for _ = 1, 20 do
		local nextRound = {}
		for _, m in ipairs(remaining) do
			if placed[m.p0] then
				table.insert(self.chain, { name = m.name, p0 = m.p0, p1 = m.p1, c0 = m.c0, c1inv = m.c1:Inverse() })
				placed[m.p1] = true
				m.joint.Enabled = false
			else
				table.insert(nextRound, m)
			end
		end
		remaining = nextRound
		if #remaining == 0 then break end
	end
	self.root = root
	if root then root.CFrame = self.origin end
	model.Parent = self.world
	self.transforms = {}
	self:_pose()
	self:_measure()
	if CFG.Floor and not self.floor and not self.stage then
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
	self:_measure()
	if self.xray then
		self.xray = false
		self:setXray(true)
	end
end

-- Place every body part from the root along the joint chain.
function Preview:_pose()
	if not self.root then return end
	local cfs = { [self.root] = self.root.CFrame }
	local T = self.transforms or {}
	for _, j in ipairs(self.chain or {}) do
		local base = cfs[j.p0] or j.p0.CFrame
		local cf = base * j.c0 * (T[j.name] or CFrame.identity) * j.c1inv
		cfs[j.p1] = cf
		j.p1.CFrame = cf
	end
end

-- Size of the body for framing (armor and hair left out so equipping
-- doesn't move the camera).
function Preview:_measure()
	local model = self.model
	if not model then return end
	local base = self.root and self.root.CFrame or self.origin
	local minY, maxY, halfW = math.huge, -math.huge, 0
	for _, j in ipairs(self.chain or {}) do
		for _, p in ipairs({ j.p0, j.p1 }) do
			local pos, sz = base:PointToObjectSpace(p.Position), p.Size
			minY = math.min(minY, pos.Y - sz.Y / 2)
			maxY = math.max(maxY, pos.Y + sz.Y / 2)
			halfW = math.max(halfW, math.abs(pos.X) + sz.X / 2, math.abs(pos.Z) + sz.Z / 2)
		end
	end
	if minY == math.huge then
		local cf, size = model:GetBoundingBox()
		local mid = cf.Position.Y - base.Position.Y
		minY, maxY, halfW = mid - size.Y / 2, mid + size.Y / 2, math.max(size.X, size.Z) / 2
	end
	self.height = maxY - minY
	self.feet = minY
	self.halfWidth = halfW
	local head = model:FindFirstChild("Head")
	self.headY = head and head.Position.Y - base.Position.Y or maxY - 0.6
	if self.floor then
		self.floor.CFrame = CFrame.new(0, self.feet - 0.1, 0) * CFrame.Angles(0, 0, math.rad(90))
		self.floorRing.CFrame = CFrame.new(0, self.feet - 0.115, 0) * CFrame.Angles(0, 0, math.rad(90))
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
	if self.stage then self:_stageCamera() else self:_viewportCamera() end
	self:_idle(t)
end

-- camera: full body at zoom 1, the head and shoulders when zoomed in
function Preview:_viewportCamera()
	local h = self.height or 5.5
	local zoomT = math.clamp((CFG.ZoomStart - self.zoom) / (CFG.ZoomStart - CFG.ZoomMin), 0, 1)
	local centerY = (self.feet or 0) + h * 0.5
	centerY = centerY + ((self.headY or centerY) - h * 0.12 - centerY) * zoomT
	local tanY = math.tan(math.rad(CFG.FieldOfView / 2))
	local size = self.viewport.AbsoluteSize
	local aspect = (size.Y > 0) and (size.X / size.Y) or 1
	local fullDist = math.max((h * 0.78) / tanY, ((self.halfWidth or 1.5) * 1.15) / (tanY * aspect))
	local dist = fullDist * self.zoom
	local focus = Vector3.new(0, centerY, 0)
	self.camera.CFrame = CFrame.new(focus) * CFrame.Angles(0, self.yaw, 0) * CFrame.Angles(math.rad(CFG.Pitch), 0, 0) * CFrame.new(0, 0, dist)
	self.camera.Focus = CFrame.new(focus)
end

-- The world camera keeps the figure at the middle of the free space between the panels: `shift` is
-- how far (share of the screen height) that middle lies right of the screen's own middle.
function Preview:_stageCamera()
	local centerY, span, shift = self.stage.frame(self)
	local fov = CFG.FieldOfView
	local shown = span * self.zoom
	local dist = shown / 2 / math.tan(math.rad(fov / 2))
	local turn = self.origin * CFrame.Angles(0, self.stage.yaw or 0, 0) * CFrame.Angles(math.rad(self.stage.pitch or CFG.Pitch), 0, 0)
	local focus = self.origin.Position + Vector3.new(0, centerY, 0)
	self.camera.CameraType = Enum.CameraType.Scriptable
	self.camera.FieldOfView = fov
	self.camera.CFrame = CFrame.new(focus) * turn.Rotation * CFrame.new(-shift * shown, 0, dist)
	self.camera.Focus = CFrame.new(focus)
	self.stage:setFocus(dist)
	-- the figure turns, not the camera, so the light and the room stay where they are; its feet stay on the floor
	if self.root then self.root.CFrame = self.origin * CFrame.new(0, -(self.feet or 0), 0) * CFrame.Angles(0, -self.yaw, 0) end
end

-- breathing idle on the joints
function Preview:_idle(t)
	local I = CFG.Idle
	local b = math.sin(t * math.pi * 2 / I.Breath)
	local look = math.sin(t * I.LookSpeed * math.pi * 2) * math.sin(t * I.LookSpeed * 1.7)
	local R = math.rad
	local T = self.transforms
	T.Waist = CFrame.Angles(R(b * I.BreathAmount * 0.5), R(look * 3), 0)
	T.Neck = CFrame.Angles(R(-b * I.BreathAmount * 0.4), R(look * I.LookAmount), 0)
	T.LeftShoulder = CFrame.Angles(R(b * 1.5), 0, R(-5 - b * I.ArmSway))
	T.RightShoulder = CFrame.Angles(R(b * 1.5), 0, R(5 + b * I.ArmSway))
	T.LeftElbow = CFrame.Angles(R(8 + b * 2), 0, 0)
	T.RightElbow = CFrame.Angles(R(8 + b * 2), 0, 0)
	T.Root = CFrame.new(0, b * 0.02, 0)
	self:_pose()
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

-- pointer position in GUI space (AbsolutePosition does not count the top bar inset)
local function mousePos()
	return UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
end
local function screenPos(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.MouseButton1 then
		return mousePos()
	end
	return Vector2.new(input.Position.X, input.Position.Y)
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
		if not over(vp, positions[1]) then return end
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
			if not (self:_visible() and over(self.viewport, mousePos())) then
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
					d.CanQuery = true -- pickable on the figure (live characters may have it off)
				elseif regionOf(d) then
					-- the eyes (part eyes, or the hidden targets over drawn eyes): shown, lit, pickable
					d.Transparency = 0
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
		for _, j in ipairs(self.chain or {}) do
			local m = { Part1 = j.p1, C1 = j.c1inv:Inverse() }
			if j.name ~= "Root" then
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
