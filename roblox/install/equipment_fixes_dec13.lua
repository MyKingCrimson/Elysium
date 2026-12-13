-- Elysium equipment fixes from the Dec 13 Studio test. Paste into the command bar in EDIT mode (not Play), Ctrl+Enter.
-- Safe to run twice. Replaces CharacterPreview and EquipmentData (no other thread changed them) and patches EquipmentClient in place,
-- so the Fighting Styles tab and other threads' edits stay.
local RS=game:GetService("ReplicatedStorage")
do local s=RS:FindFirstChild("CharacterPreview",true) if s then s.Source=[====[-- Elysium: Ringbearers — live 3D character preview (client)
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
	self.chain = {}
	self.joints = {}
	if not model then return end
	local root = model:FindFirstChild("HumanoidRootPart")
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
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
			d.CastShadow = false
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
	if root then root.CFrame = CFrame.new() end
	model.Parent = self.world
	self.transforms = {}
	self:_pose()
	self:_measure()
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
	local minY, maxY, halfW = math.huge, -math.huge, 0
	for _, j in ipairs(self.chain or {}) do
		for _, p in ipairs({ j.p0, j.p1 }) do
			local pos, sz = p.Position, p.Size
			minY = math.min(minY, pos.Y - sz.Y / 2)
			maxY = math.max(maxY, pos.Y + sz.Y / 2)
			halfW = math.max(halfW, math.abs(pos.X) + sz.X / 2, math.abs(pos.Z) + sz.Z / 2)
		end
	end
	if minY == math.huge then
		local cf, size = model:GetBoundingBox()
		minY, maxY, halfW = cf.Position.Y - size.Y / 2, cf.Position.Y + size.Y / 2, math.max(size.X, size.Z) / 2
	end
	self.height = maxY - minY
	self.feet = minY
	self.halfWidth = halfW
	local head = model:FindFirstChild("Head")
	self.headY = head and head.Position.Y or maxY - 0.6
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
	-- camera: full body at zoom 1, the head and shoulders when zoomed in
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
	-- breathing idle on the joints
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
]====] print("EQFIX: CharacterPreview",#s.Source) else warn("EQFIX: CharacterPreview missing") end end
do local s=RS:FindFirstChild("EquipmentData",true) if s then s.Source=[====[-- Elysium: Ringbearers — equipment: slots, armor, rings, accessories, sets (shared)
-- Put this ModuleScript in ReplicatedStorage, named "EquipmentData".
--
-- ItemData merges Items below into its own table, so armor sits in the pack
-- like any other item and the inventory draws it. Equipping moves the item
-- from the pack into its slot (EquipmentService on the server).
--
-- Item fields on top of ItemData's (name, rarity, weight, desc, caption):
--   kind   "armor" | "ring" | "accessory"
--   slot   the slot type it goes in (see SlotTypes); rings fit any free ring
--          slot but the first, accessories any accessory slot
--   stats  { Armor =, Poise =, Health =, Resolve =, Speed =, Ward = } (see Stats)
--   set    key in Sets: wearing several pieces of a set gives its bonuses
--   look   how ArmorVisuals draws it: style (cloth | leather | mail | plate),
--          color, trim, and per-slot extras (hood, crest, visor, cape ...)
--   hidesHair  helmets: hide hair by default (the player can override it)
-- Stats are shown and totalled (character attributes Gear<Stat>) but not
-- wired into combat yet: balance comes later, by the owner's call.

local function hex(s) return Color3.fromHex(s) end

local E = {}

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
E.CFG = {
	RingSlots = 5, -- ring slot 1 always holds the Ringbearer Ring
	AccessorySlots = 4,
	LockedRing = "RingbearerRing",
}

-- Slot types and the slots the menu draws, in order. Ids are saved, so
-- don't rename them.
E.SlotTypes = {
	Helmet = { name = "Helmet" },
	Chest = { name = "Chestpiece" },
	Underarmor = { name = "Underarmor", note = "Worn beneath the chestpiece" },
	Belt = { name = "Belt" },
	Gloves = { name = "Gloves" },
	Pants = { name = "Pants" },
	Boots = { name = "Boots" },
	Ring = { name = "Ring" },
	Accessory = { name = "Accessory" },
}

E.Slots = {} -- { id =, type =, index = } in display order
E.SlotById = {}
local function addSlot(id, type, index)
	local s = { id = id, type = type, index = index }
	table.insert(E.Slots, s)
	E.SlotById[id] = s
end
for _, t in ipairs({ "Helmet", "Chest", "Underarmor", "Belt", "Gloves", "Pants", "Boots" }) do addSlot(t, t) end
for i = 1, E.CFG.RingSlots do addSlot("Ring" .. i, "Ring", i) end
for i = 1, E.CFG.AccessorySlots do addSlot("Accessory" .. i, "Accessory", i) end

-- Stats in display order. fmt: how a value reads; better: higher is better.
E.Stats = {
	{ id = "Armor", name = "Armor", fmt = "%d" },
	{ id = "Poise", name = "Poise", fmt = "%d" },
	{ id = "Health", name = "Health", fmt = "%d" },
	{ id = "Resolve", name = "Resolve", fmt = "%d" },
	{ id = "Ward", name = "Ward", fmt = "%d" },
	{ id = "Speed", name = "Speed", fmt = "%+.1f" },
}

---------------------------------------------------------------------------
-- Palettes for the drawn armor
---------------------------------------------------------------------------
local LINEN, WOOL, LEATHER, DARKLEATHER = hex("#d9cdb4"), hex("#6b5a46"), hex("#7a5434"), hex("#4a3424")
local IRON, STEEL, BRASS, GILT = hex("#6d6a66"), hex("#9aa0a6"), hex("#b08d48"), hex("#c9a14a")
local SAGE, CRIMSON = hex("#55705c"), hex("#7e2421")

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------
E.Items = {
	-- The Ringbearer Ring: in ring slot 1 for good. Not a pack item.
	RingbearerRing = {
		name = "Ringbearer Ring", kind = "ring", slot = "Ring", rarity = "unique", stack = 1, weight = 0,
		locked = true, icon = "ring", iconColor = GILT,
		caption = "Ring · bound",
		desc = "Given by the Carriage to every soul it brings back. It cracks each time you are executed; on the fifth crack it shatters. It cannot be taken off.",
		stats = {},
		look = { color = GILT, gem = hex("#f4ecdc"), glow = true },
	},

	-- Wayfarer: light leather, for the road
	WayfarerHood = {
		name = "Wayfarer Hood", kind = "armor", slot = "Helmet", set = "Wayfarer", rarity = "common", stack = 1, weight = 1,
		caption = "Helmet · leather", hidesHair = true,
		desc = "Oiled leather and a wool lining. Keeps the Orchard rain off and the wind out of your ears.",
		stats = { Armor = 2, Resolve = 2 },
		look = { style = "leather", color = LEATHER, trim = DARKLEATHER, hood = true },
	},
	WayfarerJerkin = {
		name = "Wayfarer Jerkin", kind = "armor", slot = "Chest", set = "Wayfarer", rarity = "common", stack = 1, weight = 4,
		caption = "Chestpiece · leather",
		desc = "Boiled leather over the chest and back, laced at the sides so it fits anyone the Carriage brings.",
		stats = { Armor = 6, Poise = 2 },
		look = { style = "leather", color = LEATHER, trim = DARKLEATHER },
	},
	WayfarerGloves = {
		name = "Wayfarer Gloves", kind = "armor", slot = "Gloves", set = "Wayfarer", rarity = "common", stack = 1, weight = 0.5,
		caption = "Gloves · leather",
		desc = "Soft enough to string a bow, stiff enough to catch a rope.",
		stats = { Armor = 1 },
		look = { style = "leather", color = DARKLEATHER, trim = LEATHER },
	},
	WayfarerTrousers = {
		name = "Wayfarer Trousers", kind = "armor", slot = "Pants", set = "Wayfarer", rarity = "common", stack = 1, weight = 2,
		caption = "Pants · cloth",
		desc = "Heavy wool with leather knees.",
		stats = { Armor = 3 },
		look = { style = "cloth", color = WOOL, trim = LEATHER },
	},
	WayfarerBoots = {
		name = "Wayfarer Boots", kind = "armor", slot = "Boots", set = "Wayfarer", rarity = "common", stack = 1, weight = 1.5,
		caption = "Boots · leather",
		desc = "Resoled more times than anyone remembers.",
		stats = { Armor = 2, Speed = 0.5 },
		look = { style = "leather", color = DARKLEATHER, trim = LEATHER },
	},

	-- Orchard Warden: mail, the road wardens' issue
	WardenCoif = {
		name = "Warden Coif", kind = "armor", slot = "Helmet", set = "Warden", rarity = "uncommon", stack = 1, weight = 2.5,
		caption = "Helmet · mail", hidesHair = true,
		desc = "A mail hood over an arming cap, as the wardens of the Gilded Path wear it.",
		stats = { Armor = 4, Poise = 2 },
		look = { style = "mail", color = IRON, trim = SAGE, coif = true },
	},
	WardenHauberk = {
		name = "Warden Hauberk", kind = "armor", slot = "Chest", set = "Warden", rarity = "uncommon", stack = 1, weight = 9,
		caption = "Chestpiece · mail",
		desc = "Riveted rings to the thigh, a sage surcoat over it. Heavy on the shoulders, light on the conscience.",
		stats = { Armor = 12, Poise = 6, Speed = -0.5 },
		look = { style = "mail", color = IRON, trim = SAGE, surcoat = SAGE, pauldrons = true },
	},
	WardenGauntlets = {
		name = "Warden Gauntlets", kind = "armor", slot = "Gloves", set = "Warden", rarity = "uncommon", stack = 1, weight = 1.5,
		caption = "Gloves · mail",
		desc = "Mail mittens on leather gloves, with a steel plate over the knuckles.",
		stats = { Armor = 3, Poise = 1 },
		look = { style = "mail", color = IRON, trim = LEATHER },
	},
	WardenChausses = {
		name = "Warden Chausses", kind = "armor", slot = "Pants", set = "Warden", rarity = "uncommon", stack = 1, weight = 5,
		caption = "Pants · mail",
		desc = "Mail leggings laced to a belt under the hauberk.",
		stats = { Armor = 6, Poise = 2 },
		look = { style = "mail", color = IRON, trim = LEATHER },
	},
	WardenSabatons = {
		name = "Warden Boots", kind = "armor", slot = "Boots", set = "Warden", rarity = "uncommon", stack = 1, weight = 2,
		caption = "Boots · leather and steel",
		desc = "Riding boots with steel shin plates.",
		stats = { Armor = 3, Poise = 1 },
		look = { style = "leather", color = DARKLEATHER, trim = STEEL, greaves = true },
	},

	-- Gilded Vanguard: plate, rare and heavy
	VanguardHelm = {
		name = "Vanguard Helm", kind = "armor", slot = "Helmet", set = "Vanguard", rarity = "legendary", stack = 1, weight = 5,
		caption = "Helmet · plate", hidesHair = true,
		desc = "A closed helm with a gilt crest, from the armouries of Auramvale.",
		stats = { Armor = 8, Poise = 5, Ward = 2 },
		look = { style = "plate", color = STEEL, trim = GILT, visor = true, crest = CRIMSON },
	},
	VanguardCuirass = {
		name = "Vanguard Cuirass", kind = "armor", slot = "Chest", set = "Vanguard", rarity = "legendary", stack = 1, weight = 16,
		caption = "Chestpiece · plate",
		desc = "Breastplate, backplate and pauldrons, edged in gilt. Every Ringbearer who has worn it has died in it at least once.",
		stats = { Armor = 22, Poise = 12, Speed = -1 },
		look = { style = "plate", color = STEEL, trim = GILT, pauldrons = true },
	},
	VanguardGauntlets = {
		name = "Vanguard Gauntlets", kind = "armor", slot = "Gloves", set = "Vanguard", rarity = "legendary", stack = 1, weight = 2.5,
		caption = "Gloves · plate",
		desc = "Fingered plate gauntlets with gilt cuffs.",
		stats = { Armor = 5, Poise = 2 },
		look = { style = "plate", color = STEEL, trim = GILT },
	},
	VanguardGreaves = {
		name = "Vanguard Greaves", kind = "armor", slot = "Pants", set = "Vanguard", rarity = "legendary", stack = 1, weight = 9,
		caption = "Pants · plate",
		desc = "Cuisses, poleyns and greaves over padded hose.",
		stats = { Armor = 10, Poise = 6, Speed = -0.5 },
		look = { style = "plate", color = STEEL, trim = GILT },
	},
	VanguardSabatons = {
		name = "Vanguard Sabatons", kind = "armor", slot = "Boots", set = "Vanguard", rarity = "legendary", stack = 1, weight = 3,
		caption = "Boots · plate",
		desc = "Articulated steel shoes. Loud on cobbles.",
		stats = { Armor = 5, Poise = 2 },
		look = { style = "plate", color = STEEL, trim = GILT },
	},

	-- Underarmor, worn beneath the chestpiece
	LinenShirt = {
		name = "Linen Undershirt", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 0.5,
		caption = "Underarmor · cloth",
		desc = "A long-sleeved shirt of undyed linen. Everyone starts somewhere.",
		stats = { Resolve = 2 },
		look = { style = "cloth", color = LINEN, trim = LINEN },
	},
	Gambeson = {
		name = "Quilted Gambeson", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 3,
		caption = "Underarmor · padded",
		desc = "Layers of quilted linen. Under mail it stops the rings from being driven into you.",
		stats = { Armor = 4, Poise = 3 },
		look = { style = "cloth", color = hex("#b9a27c"), trim = hex("#8c7655"), quilted = true },
	},

	-- Belts
	LeatherBelt = {
		name = "Leather Belt", kind = "armor", slot = "Belt", rarity = "common", stack = 1, weight = 0.5,
		caption = "Belt",
		desc = "Brass buckle, room for a pouch.",
		stats = { Resolve = 1 },
		look = { style = "leather", color = DARKLEATHER, trim = BRASS },
	},
	WardenBelt = {
		name = "Warden's Sword Belt", kind = "armor", slot = "Belt", set = "Warden", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Belt",
		desc = "A broad belt with a sage-dyed tassel, the mark of a road warden.",
		stats = { Poise = 2, Resolve = 2 },
		look = { style = "leather", color = DARKLEATHER, trim = SAGE, tassel = SAGE },
	},

	-- Rings (slots 2-5)
	IronBand = {
		name = "Iron Band", kind = "ring", slot = "Ring", rarity = "common", stack = 1, weight = 0.05,
		icon = "ring", iconColor = IRON, caption = "Ring",
		desc = "Plain iron. Some say it keeps the fey honest.",
		stats = { Ward = 1 },
		look = { color = IRON },
	},
	OrchardRing = {
		name = "Ring of the Orchard", kind = "ring", slot = "Ring", rarity = "uncommon", stack = 1, weight = 0.05,
		icon = "ring", iconColor = SAGE, caption = "Ring",
		desc = "A copper ring set with a green stone, cut like an apple seed.",
		stats = { Health = 5 },
		look = { color = BRASS, gem = hex("#5f9a6a") },
	},
	SangrataSignet = {
		name = "Sangrata Signet", kind = "ring", slot = "Ring", rarity = "rare", stack = 1, weight = 0.05,
		icon = "ring", iconColor = CRIMSON, caption = "Ring",
		desc = "The seal of one of the ten Houses of Vessina Sangrata. Which one is scratched off.",
		stats = { Resolve = 4, Ward = 2 },
		look = { color = hex("#2c2624"), gem = CRIMSON },
	},

	-- Accessories (4 slots)
	TravelCloak = {
		name = "Traveler's Cloak", kind = "accessory", slot = "Accessory", rarity = "common", stack = 1, weight = 1.5,
		icon = "cloak", iconColor = WOOL, caption = "Accessory · cloak",
		desc = "A hooded wool cloak, pinned at the shoulder.",
		stats = { Ward = 1 },
		look = { kind = "cloak", color = WOOL, trim = BRASS },
	},
	WardenCloak = {
		name = "Warden's Cloak", kind = "accessory", slot = "Accessory", set = "Warden", rarity = "uncommon", stack = 1, weight = 1.5,
		icon = "cloak", iconColor = SAGE, caption = "Accessory · cloak",
		desc = "Sage wool with an iron clasp: the Gilded Path is under watch.",
		stats = { Ward = 2, Poise = 1 },
		look = { kind = "cloak", color = SAGE, trim = IRON },
	},
	AshPendant = {
		name = "Ash Pendant", kind = "accessory", slot = "Accessory", rarity = "rare", stack = 1, weight = 0.1,
		icon = "pendant", iconColor = hex("#9a8f86"), caption = "Accessory · amulet",
		desc = "A sliver of the ash that buried the old city, sealed in glass.",
		stats = { Ward = 3, Health = 3 },
		look = { kind = "pendant", color = hex("#9a8f86"), trim = GILT },
	},
	HuntersCharm = {
		name = "Hunter's Charm", kind = "accessory", slot = "Accessory", rarity = "common", stack = 1, weight = 0.1,
		icon = "charm", iconColor = hex("#d9cdb4"), caption = "Accessory · charm",
		desc = "A wolf's tooth on a thong, hung from the belt.",
		stats = { Speed = 0.5 },
		look = { kind = "charm", color = hex("#e8ddc8"), trim = LEATHER },
	},
}

-- every equippable item takes one pack slot and never stacks
for id, def in pairs(E.Items) do
	def.id = id
	def.stack = 1
	def.icon = def.icon or ("armor_" .. string.lower(def.slot))
	def.iconColor = def.iconColor or (def.look and def.look.color)
end

---------------------------------------------------------------------------
-- Sets: bonuses by pieces worn
---------------------------------------------------------------------------
E.Sets = {
	Wayfarer = {
		name = "Wayfarer",
		bonuses = {
			{ pieces = 2, stats = { Resolve = 5 }, text = "+5 Resolve" },
			{ pieces = 4, stats = { Speed = 1 }, text = "+1 Speed" },
		},
	},
	Warden = {
		name = "Orchard Warden",
		bonuses = {
			{ pieces = 2, stats = { Poise = 5 }, text = "+5 Poise" },
			{ pieces = 4, stats = { Armor = 10 }, text = "+10 Armor" },
			{ pieces = 6, stats = { Ward = 4, Health = 10 }, text = "+4 Ward, +10 Health" },
		},
	},
	Vanguard = {
		name = "Gilded Vanguard",
		bonuses = {
			{ pieces = 3, stats = { Poise = 15 }, text = "+15 Poise" },
			{ pieces = 5, stats = { Health = 20, Ward = 5 }, text = "+20 Health, +5 Ward" },
		},
	},
}
-- how many pieces each set has (for "2 / 5")
for id, set in pairs(E.Sets) do
	set.id = id
	set.size = 0
	for _, def in pairs(E.Items) do
		if def.set == id then set.size += 1 end
	end
end

---------------------------------------------------------------------------
-- What a new character wears, and the test kit given in Studio
---------------------------------------------------------------------------
E.Starter = { Underarmor = "LinenShirt", Pants = "WayfarerTrousers", Boots = "WayfarerBoots", Belt = "LeatherBelt" }
E.DevKit = {
	"WayfarerHood", "WayfarerJerkin", "WayfarerGloves",
	"WardenCoif", "WardenHauberk", "WardenGauntlets", "WardenChausses", "WardenSabatons", "WardenBelt", "WardenCloak",
	"VanguardHelm", "VanguardCuirass", "VanguardGauntlets", "VanguardGreaves", "VanguardSabatons",
	"Gambeson", "IronBand", "OrchardRing", "SangrataSignet", "TravelCloak", "AshPendant", "HuntersCharm",
}

---------------------------------------------------------------------------
-- Helpers (server and client)
---------------------------------------------------------------------------
function E.isEquipment(def)
	return type(def) == "table" and (def.kind == "armor" or def.kind == "ring" or def.kind == "accessory") and def.slot ~= nil
end

-- Does item def fit in slot id?
function E.fits(def, slotId)
	local slot = E.SlotById[slotId]
	if not (slot and E.isEquipment(def)) then return false end
	if slotId == "Ring1" then return def.id == E.CFG.LockedRing end
	if def.locked then return false end
	return def.slot == slot.type
end

-- The slots an item could go in, in order (first free one is picked on click).
function E.slotsFor(def)
	local out = {}
	for _, s in ipairs(E.Slots) do
		if E.fits(def, s.id) then table.insert(out, s.id) end
	end
	return out
end

-- equipment = { [slotId] = { id = itemId } or false }
local function itemAt(equipment, slotId)
	if slotId == "Ring1" then return E.Items[E.CFG.LockedRing] end
	local e = equipment and equipment[slotId]
	return e and E.Items[e.id] or nil
end
E.itemAt = itemAt

-- Pieces worn per set, and the bonuses that are active.
function E.setsWorn(equipment)
	local count = {}
	for _, s in ipairs(E.Slots) do
		local def = itemAt(equipment, s.id)
		if def and def.set then count[def.set] = (count[def.set] or 0) + 1 end
	end
	local out = {}
	for setId, n in pairs(count) do
		local set = E.Sets[setId]
		if set then
			local active = {}
			for _, b in ipairs(set.bonuses) do
				table.insert(active, { pieces = b.pieces, text = b.text, on = n >= b.pieces, stats = b.stats })
			end
			table.insert(out, { id = setId, name = set.name, worn = n, size = set.size, bonuses = active })
		end
	end
	table.sort(out, function(a, b) return a.worn > b.worn end)
	return out
end

-- Total stats from every worn item plus active set bonuses.
function E.totals(equipment)
	local t = {}
	for _, st in ipairs(E.Stats) do t[st.id] = 0 end
	for _, s in ipairs(E.Slots) do
		local def = itemAt(equipment, s.id)
		if def and def.stats then
			for k, v in pairs(def.stats) do t[k] = (t[k] or 0) + v end
		end
	end
	for _, set in ipairs(E.setsWorn(equipment)) do
		for _, b in ipairs(set.bonuses) do
			if b.on then
				for k, v in pairs(b.stats) do t[k] = (t[k] or 0) + v end
			end
		end
	end
	return t
end

-- Totals if item def were put in slotId (nil def = slot emptied).
function E.totalsWith(equipment, slotId, def)
	local copy = {}
	for k, v in pairs(equipment or {}) do copy[k] = v end
	copy[slotId] = def and { id = def.id } or false
	return E.totals(copy)
end

-- Weight of everything worn (counts toward the carry limit).
function E.weight(equipment)
	local w = 0
	for _, s in ipairs(E.Slots) do
		local def = itemAt(equipment, s.id)
		if def then w += def.weight or 0 end
	end
	return w
end

function E.newEquipment()
	local eq = {}
	for _, s in ipairs(E.Slots) do eq[s.id] = false end
	for slotId, id in pairs(E.Starter) do
		if E.Items[id] then eq[slotId] = { id = id } end
	end
	return eq
end

-- DataStore-safe copies (no holes: empty = 0)
function E.pack(equipment)
	local out = {}
	for _, s in ipairs(E.Slots) do
		local e = equipment and equipment[s.id]
		out[s.id] = (e and s.id ~= "Ring1") and { id = e.id } or 0
	end
	return out
end
function E.unpack(raw)
	if type(raw) ~= "table" then return E.newEquipment() end
	local eq = {}
	for _, s in ipairs(E.Slots) do
		local e = raw[s.id]
		local def = type(e) == "table" and E.Items[e.id]
		eq[s.id] = (def and s.id ~= "Ring1" and E.fits(def, s.id)) and { id = e.id } or false
	end
	return eq
end

return E
]====] print("EQFIX: EquipmentData",#s.Source) else warn("EQFIX: EquipmentData missing") end end
do local s=game:GetService("StarterPlayer"):FindFirstChild("EquipmentClient",true) if not s then warn("EQFIX: EquipmentClient missing") else local src=s.Source
do local o=[====[local closeButton = UI.button("✕", nil, {]====] local n=[====[local closeButton = UI.button("X", nil, {]====] if string.find(src,n,1,true) then print("EQFIX: already has: "..o:sub(1,30)) else local i,j=string.find(src,o,1,true) if i then src=src:sub(1,i-1)..n..src:sub(j+1) print("EQFIX: patched: "..o:sub(1,30)) else warn("EQFIX: not found: "..o:sub(1,30)) end end end
do local o=[====[local function screenPos(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		return Vector2.new(input.Position.X, input.Position.Y) + GuiService:GetGuiInset()
	end
	return UserInputService:GetMouseLocation()
end]====] local n=[====[-- pointer position in GUI space (AbsolutePosition does not count the top bar inset)
local function screenPos(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		return Vector2.new(input.Position.X, input.Position.Y)
	end
	return UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
end]====] if string.find(src,n,1,true) then print("EQFIX: already has: "..o:sub(1,30)) else local i,j=string.find(src,o,1,true) if i then src=src:sub(1,i-1)..n..src:sub(j+1) print("EQFIX: patched: "..o:sub(1,30)) else warn("EQFIX: not found: "..o:sub(1,30)) end end end
do local o=[====[dim.Activated:Connect(function() setOpen(false) end)]====] local n=[====[dim.Activated:Connect(function()
	-- only a click outside the panel closes it (clicks on the 3D figure reach the dim too)
	local m = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
	local p, sz = panel.AbsolutePosition, panel.AbsoluteSize
	local x, y = m.X, m.Y
	if x >= p.X and x <= p.X + sz.X and y >= p.Y and y <= p.Y + sz.Y then return end
	setOpen(false)
end)]====] if string.find(src,n,1,true) then print("EQFIX: already has: "..o:sub(1,30)) else local i,j=string.find(src,o,1,true) if i then src=src:sub(1,i-1)..n..src:sub(j+1) print("EQFIX: patched: "..o:sub(1,30)) else warn("EQFIX: not found: "..o:sub(1,30)) end end end
s.Source=src print("EQFIX: EquipmentClient",#src) end end
