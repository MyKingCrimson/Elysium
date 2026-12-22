--!strict
-- Purpose: the character creator screen: peoples on the left, body, face and hair on the right, the figure between them.
-- Dependencies: ElysiumUI, CreatorOptions, CreatorStage, CharacterPreview, RaceBodies, RaceData, HairData, ArmorVisuals, EquipmentData, QualityService.
-- Public API: CharacterCreator.open(opts) -> creator { destroy() }.
--   opts = { name = string, create = (name, raceId, look) -> (boolean, any), done = (any) -> (), back = () -> () }

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local function shared_(name: string): any return require(ReplicatedStorage:WaitForChild(name) :: ModuleScript) end
local UI = shared_("ElysiumUI")
local Options = shared_("CreatorOptions")
local Stage = shared_("CreatorStage")
local Preview = shared_("CharacterPreview")
local RB = shared_("RaceBodies")
local RACES = shared_("RaceData")
local HAIR = shared_("HairData")
local VIS = shared_("ArmorVisuals")
local EQ = shared_("EquipmentData")
local C = UI.Color

local Creator = {}
Creator.__index = Creator

Creator.CFG = {
	RigFolder = "RaceBodyRigs", -- built by EquipmentService when the server starts
	RigRetry = 1, -- seconds between looks for a body the server is still building
	UndoSteps = 40,
	TileCache = 90, -- pictures kept; the oldest make room
	TilesPerFrame = 1,
	CompactBelow = 600, -- screens lower than this get the phone layout
	CompactTouchBelow = 0.8, -- and touch screens whose full layout would shrink its buttons under a fingertip
	CompactHeight = 390,
	TurnKeys = 1, -- how hard the arrow keys turn the figure (1 = full stick)
	-- What fits in the picture, in studs. The floor stays where it is, so a dwarf looks shorter than an Aesir.
	Views = {
		body = { span = 7.95, centre = 3.12, pitch = -4 },
		face = { span = 3.6, below = 0.2, pitch = -3 },
		hair = { span = 4.7, below = 0.55, pitch = -3 },
	},
	TopRoom = 0.09, -- share of the picture kept free above antlers and tall hair
	-- the picture tiles: camera distance and height over the head, in head heights
	Tiles = {
		hair = { yaw = 24, span = 2.5, up = -0.12 },
		part = { yaw = 24, span = 2.7, up = 0.25 },
		beard = { yaw = 24, span = 2.7, up = -0.3 },
		wear = { yaw = 34, span = 1.8, up = 0 },
		extra = { yaw = 6, span = 1.35, up = 0 },
		people = { yaw = 14, span = 2.4, up = 0.1 },
		figure = { yaw = 24, whole = true },
		back = { yaw = 205, whole = true },
		arm = { yaw = 48, limb = "LeftLowerArm", span = 2.9 }, -- in lengths of that limb
	} :: { [string]: any },
	TileFov = 14,
	TileLimbs = { "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" },
	TileAmbient = Color3.fromRGB(132, 124, 116),
	TileLight = Color3.fromRGB(255, 238, 214),
}
local CFG = Creator.CFG

-- Every size in one place: the full layout is drawn at 1920x1080, the phone layout in real points.
local FULL = { left = 372, right = 470, margin = 22, pad = 20, header = 68, tab = 44, swatch = 32, chip = 34, tile = 124, hairTile = 158, caption = 38, row = 68, foot = 160, gap = 8, text = 15 }
local COMPACT = { left = 0, right = 376, margin = 0, pad = 14, header = 0, tab = 44, swatch = 44, chip = 44, tile = 118, hairTile = 134, caption = 34, row = 52, foot = 60, gap = 6, text = 14 }

local BASE_Z = 60 -- over the title menu

---------------------------------------------------------------------------
-- Bodies
---------------------------------------------------------------------------
-- The server builds each people with the regular build; lean and large are the same widths the server uses.
local function setBuild(rig: Model, raceId: string, body: number)
	local scale, bt = RB.get(raceId).scale, RB.CFG.BodyTypes[body]
	local by = Vector3.new((scale.Width + bt.width) / scale.Width, 1, (scale.Depth + bt.depth) / scale.Depth)
	if by == Vector3.one then return end
	local function moved(cf: CFrame): CFrame return CFrame.new(cf.Position * by) * cf.Rotation end
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "Head" and d.Parent == rig then
			d.Size *= by
		elseif d:IsA("Motor6D") then
			d.C0 = moved(d.C0)
			if d.Name ~= "Neck" then d.C1 = moved(d.C1) end -- the head keeps its size
		elseif d:IsA("Attachment") and d.Parent and d.Parent.Name ~= "Head" and d.Parent.Parent == rig then
			d.CFrame = moved(d.CFrame)
		end
	end
end

local function rigOf(raceId: string): Model?
	local folder = ReplicatedStorage:FindFirstChild(CFG.RigFolder)
	return folder and folder:FindFirstChild(raceId) :: Model?
end

local function dress(model: Model, raceId: string, look: any)
	RB.decorate(model, raceId, look)
	VIS.apply(model, EQ.newEquipment(), look, { shadows = true })
end

---------------------------------------------------------------------------
-- Picture tiles: still pictures, drawn one a frame and kept. Only the figure in the middle is alive.
---------------------------------------------------------------------------
local Tiles = {}
Tiles.__index = Tiles

function Tiles.new(): any
	local self = setmetatable({ made = {}, order = {}, queue = {} }, Tiles) :: any
	self.shelf = UI.new("Folder", { Name = "CreatorTiles" })
	return self
end

function Tiles._draw(self: any, vp: ViewportFrame, raceId: string, look: any, view: string): boolean
	local source = rigOf(raceId)
	if not source then return false end
	local spec = CFG.Tiles[view]
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local rig = source:Clone()
	if view == "figure" or view == "back" then setBuild(rig, raceId, look.body) end
	rig.Parent = world
	dress(rig, raceId, look)
	local hum = rig:FindFirstChildOfClass("Humanoid")
	if hum then hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true end
	end
	local head = rig:FindFirstChild("Head") :: BasePart
	local target, span
	local limbPart = spec.limb and rig:FindFirstChild(spec.limb) :: BasePart?
	if limbPart then
		target, span = limbPart.Position, spec.span * limbPart.Size.Y
	elseif spec.whole or spec.limb then
		local box, size = rig:GetBoundingBox()
		target, span = box.Position, size.Y * 1.06
	else
		for _, name in ipairs(CFG.TileLimbs) do
			local limb = rig:FindFirstChild(name)
			if limb then limb:Destroy() end
		end
		target, span = head.Position + Vector3.new(0, spec.up * head.Size.Y, 0), spec.span * head.Size.Y
	end
	local cam = Instance.new("Camera")
	cam.FieldOfView = CFG.TileFov
	local dist = span / 2 / math.tan(math.rad(CFG.TileFov / 2))
	local facing = head.CFrame.Rotation * CFrame.Angles(0, math.rad(180 + spec.yaw), 0)
	cam.CFrame = CFrame.new(target) * facing * CFrame.Angles(math.rad(-3), 0, 0) * CFrame.new(0, 0, dist)
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.LightDirection = cam.CFrame:VectorToWorldSpace(Vector3.new(0.6, -0.8, -1)) -- from the upper left
	return true
end

-- Puts the picture of a look in `well`; it is drawn when its turn comes.
function Tiles.show(self: any, well: GuiObject, raceId: string, look: any, view: string)
	local key = Options.key(raceId, look, view)
	local vp = self.made[key]
	if not vp then
		vp = UI.new("ViewportFrame", {
			Name = "Picture",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Ambient = CFG.TileAmbient,
			LightColor = CFG.TileLight,
		})
		self.made[key] = vp
		table.insert(self.queue, { key = key, vp = vp, raceId = raceId, look = look, view = view })
	else
		table.remove(self.order, table.find(self.order, key))
	end
	table.insert(self.order, key)
	vp.Parent = well
end

-- Takes the pictures out of a list before the list is destroyed.
function Tiles.rescue(self: any, list: Instance)
	for _, d in ipairs(list:GetDescendants()) do
		if d:IsA("ViewportFrame") and d.Name == "Picture" then d.Parent = self.shelf end
	end
	local at = 1
	while #self.order > CFG.TileCache and at <= #self.order do
		local key = self.order[at]
		if self.made[key].Parent == self.shelf then
			self.made[key]:Destroy()
			self.made[key] = nil
			table.remove(self.order, at)
		else
			at += 1
		end
	end
end

function Tiles.step(self: any)
	for _ = 1, CFG.TilesPerFrame do
		-- pictures that are no longer on screen wait until they are asked for again
		local job
		while #self.queue > 0 and not job do
			job = table.remove(self.queue, 1)
			if job.vp.Parent == self.shelf or not job.vp.Parent then
				self.made[job.key] = nil
				local at = table.find(self.order, job.key)
				if at then table.remove(self.order, at) end
				job.vp:Destroy()
				job = nil
			end
		end
		if not job then return end
		if not self:_draw(job.vp, job.raceId, job.look, job.view) then
			table.insert(self.queue, job) -- the server is still building this body
			return
		end
	end
end

function Tiles.destroy(self: any)
	for _, vp in pairs(self.made) do vp:Destroy() end
	self.made, self.order, self.queue = {}, {}, {}
	self.shelf:Destroy()
end

---------------------------------------------------------------------------
-- Small pieces of interface
---------------------------------------------------------------------------
local function clear(frame: Instance)
	for _, c in ipairs(frame:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
end

local function flow(parent: Instance, gap: number, order: number): Frame
	local f = UI.new("Frame", { LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = parent })
	UI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Wraps = true, Padding = UDim.new(0, gap), SortOrder = Enum.SortOrder.LayoutOrder, Parent = f })
	return f
end

-- One place decides how a chosen thing looks: a wine border over a wine wash.
local function choice(props: any, on: boolean): TextButton
	local b = UI.new("TextButton", {
		AutoButtonColor = false,
		Text = "",
		BackgroundColor3 = on and C.Wine or C.Surface2,
		BackgroundTransparency = on and UI.Alpha.Wash or 0,
		BorderSizePixel = 0,
	})
	for k, v in pairs(props) do
		if k ~= "Parent" then b[k] = v end
	end
	UI.corner(b, UI.RadiusXS)
	local stroke = UI.stroke(b, on and C.Wine or C.Rule, on and 2 or 1)
	UI.selectable(b)
	if not on then
		b.MouseEnter:Connect(function() stroke.Color = C.WineSoft end)
		b.MouseLeave:Connect(function() stroke.Color = C.Rule end)
	end
	b.Parent = props.Parent
	return b
end

---------------------------------------------------------------------------
-- Opening
---------------------------------------------------------------------------
function Creator.open(opts: any): any
	local self = setmetatable({}, Creator) :: any
	self.opts = opts
	self.name = opts.name
	self.mode = "body"
	self.history = {}
	self.connections = {}
	self.random = Random.new()
	self.race = RACES.Order[1]
	self.rolled, self.rerolls = nil, 0
	self.rollRemote = ReplicatedStorage:FindFirstChild("FaceRollRemote")
	self.look = self:_clean({})
	self.tiles = Tiles.new()

	local quality = shared_("QualityService").GetLevel()
	self.stage = Stage.new(quality)
	self.gui = UI.new("ScreenGui", {
		Name = "ElysiumCreator",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, -- clear of a phone's notch
		DisplayOrder = BASE_Z,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	self.root = UI.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = self.gui })
	self.scale = UI.new("UIScale", { Parent = self.root })
	self:_layout()
	self:_bind()
	self:_getFace()
	return self
end

function Creator._on(self: any, signal: RBXScriptSignal, fn: (...any) -> ())
	table.insert(self.connections, signal:Connect(fn))
end

function Creator._clean(self: any, look: any): any
	local out = RB.cleanLook(self.race, look)
	if self.rolled then out.face = self.rolled end -- the roll is the server's; the picture only shows it
	return out
end

function Creator._getFace(self: any)
	if not self.rollRemote then return end
	task.spawn(function()
		local ok, face, left = pcall(function() return self.rollRemote:InvokeServer("Get") end)
		if self.closed or not ok or type(face) ~= "string" then return end
		self.rolled, self.rerolls = face, left
		self.look = self:_clean(self.look)
		self:_refresh()
	end)
end

---------------------------------------------------------------------------
-- Layout: the full screen, or the phone's
---------------------------------------------------------------------------
function Creator._fit(self: any): (boolean, number)
	local size = self.gui.AbsoluteSize
	local full = math.min(size.X / 1920, size.Y / 1080)
	if size.Y < CFG.CompactBelow or (UI.isTouch() and full < CFG.CompactTouchBelow) then
		return true, math.clamp(math.min(size.Y / CFG.CompactHeight, size.X / 844), 1, 1.6)
	end
	return false, math.clamp(full, 0.5, 1.6) * (UI.Settings.UIScale or 1)
end

function Creator._layout(self: any)
	local compact, scale = self:_fit()
	self.compact = compact
	self.size = if compact then COMPACT else FULL
	self.scale.Scale = scale
	self.root.Size = UDim2.fromScale(1 / scale, 1 / scale)
	if self.preview then self.preview:destroy() self.preview = nil end
	if self.leftList then self.tiles:rescue(self.leftList) end
	if self.body then self.tiles:rescue(self.body) end
	clear(self.root)
	self.leftList = nil
	self.shown = nil

	local s = self.size
	local free = UI.new("Frame", { -- the open middle: drag to turn the figure
		Name = "Free",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(if compact then 0 else s.left + s.margin, 0),
		Size = UDim2.new(1, -(s.right + s.margin + (if compact then 0 else s.left + s.margin)), 1, 0),
		Parent = self.root,
	})
	self.free = free
	local seen = { centre = nil :: number?, span = nil :: number?, at = 0 }
	self.stage.frame = function(pv: any) return self:_frame(pv, seen) end
	self.preview = Preview.new(free, { stage = self.stage })
	self.preview:captureWheel(true)

	if not compact then self:_peoplePanel() end
	-- the phone has no room for the list on the left, so the peoples are its first tab
	if not self.tab or not compact and self.tab == "People" then self.tab = if compact then "People" else "Body" end
	self:_optionPanel()
	self:_viewButtons()
	self:_refresh()
end

-- Where the camera looks: the whole figure on its fixed floor, or the head.
function Creator._frame(self: any, pv: any, seen: any): (number, number, number)
	local kind = if self.mode == "body" then "body" elseif self.tab == "Hair" then "hair" else "face"
	local v = CFG.Views[kind]
	local centre, span
	if v.centre then
		-- antlers and high tails fit: the picture grows upwards from the same floor
		local floor = v.centre / v.span
		span = math.max(v.span, (self.top or 0) / (0.5 + floor - CFG.TopRoom))
		centre = span * floor
	else
		centre, span = (pv.headY or 4) - (pv.feet or 0) - v.below, v.span
	end
	self.stage.pitch = v.pitch
	local now = os.clock()
	if seen.span and not UI.Settings.ReducedMotion then
		local ease = 1 - math.exp(-(now - seen.at) / (UI.Motion.Travel / 3))
		centre, span = seen.centre + (centre - seen.centre) * ease, seen.span + (span - seen.span) * ease
	end
	seen.centre, seen.span, seen.at = centre, span, now
	local view = workspace.CurrentCamera.ViewportSize
	local middle = self.free.AbsolutePosition.X + self.free.AbsoluteSize.X / 2 + self.gui.AbsolutePosition.X
	return centre, span, (middle - view.X / 2) / view.Y
end

function Creator._list(self: any, parent: Instance, props: any): ScrollingFrame
	local list = UI.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.WineSoft,
		ScrollBarImageTransparency = 0,
		Selectable = false,
	})
	for k, v in pairs(props) do list[k] = v end
	UI.list(list, self.size.gap * 2)
	UI.new("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 12), Parent = list })
	list.Parent = parent
	return list
end

---------------------------------------------------------------------------
-- Left: the ten peoples
---------------------------------------------------------------------------
function Creator._peoplePanel(self: any)
	local s = self.size
	local panel = UI.panel({ Name = "Peoples", Position = UDim2.fromOffset(s.margin, s.margin), Size = UDim2.new(0, s.left, 1, -2 * s.margin), Parent = self.root })
	UI.text("WindowTitle", "The ten peoples", { Position = UDim2.fromOffset(s.pad, 12), Size = UDim2.new(1, -2 * s.pad, 0, 34), Parent = panel })
	UI.divider({ Position = UDim2.fromOffset(0, 52), Parent = panel })
	self.leftList = self:_list(panel, { Name = "List", Position = UDim2.fromOffset(8, 62), Size = UDim2.new(1, -16, 1, -62 - 200) })
	self.leftList:FindFirstChildOfClass("UIListLayout").Padding = UDim.new(0, 0)
	self.about = UI.new("Frame", { Name = "About", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, s.pad, 1, -14), Size = UDim2.new(1, -2 * s.pad, 0, 180), BackgroundTransparency = 1, Parent = panel })
end

function Creator._peoples(self: any, parent: Instance, columns: number)
	local s = self.size
	local grid = parent
	if columns > 1 then
		grid = UI.new("Frame", { LayoutOrder = 1, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = parent })
		UI.new("UIGridLayout", { CellSize = UDim2.new(1 / columns, -s.gap, 0, s.row), CellPadding = UDim2.fromOffset(s.gap, s.gap), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	end
	for i, id in ipairs(RACES.Order) do
		local on = id == self.race
		local b = choice({ Name = "people/" .. id, LayoutOrder = i, Size = UDim2.new(1, 0, 0, s.row), Parent = grid }, on)
		if not on and columns == 1 then b.BackgroundTransparency = 1 end
		local well = UI.new("Frame", { Position = UDim2.fromOffset(6, 2), Size = UDim2.fromOffset(s.row - 4, s.row - 4), BackgroundTransparency = 1, Parent = b })
		local look = RB.cleanLook(id, Options.PeopleLooks[id])
		self.tiles:show(well, id, look, "people")
		UI.text(if columns > 1 then "Body" else "CardTitle", RACES[id].name, { Position = UDim2.fromOffset(s.row + 8, 0), Size = UDim2.new(1, -s.row - 12, 1, 0), TextWrapped = true, Parent = b })
		b.Activated:Connect(function() self:_choosePeople(id) end)
	end
end

function Creator._aboutPeople(self: any, parent: Instance)
	local r = RACES[self.race]
	UI.list(parent, 6)
	UI.text("Lede", r.blurb, { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextSize = 15, TextWrapped = true, Parent = parent })
	UI.text("Caption", ("%s  ·  about %.1f m"):format(RB.get(self.race).build, RB.heightStuds(self.race) / 3), { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 20), Parent = parent })
	for i, line in ipairs({ { "Gift", r.passive }, { "Burden", r.drawback } }) do
		local row = UI.new("Frame", { LayoutOrder = 2 + i, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = parent })
		UI.text("Label", line[1], { Size = UDim2.fromOffset(74, 20), Parent = row })
		UI.text("Body", line[2], { Position = UDim2.fromOffset(80, 0), Size = UDim2.new(1, -80, 0, 20), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Parent = row })
	end
end

---------------------------------------------------------------------------
-- Right: tabs, options, name, board
---------------------------------------------------------------------------
function Creator._optionPanel(self: any)
	local s, compact = self.size, self.compact
	local panel = UI.panel({
		Name = "Options",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -s.margin, 0, s.margin),
		Size = UDim2.new(0, s.right, 1, -2 * s.margin),
		Parent = self.root,
	}, { frieze = not compact })
	if not compact then
		UI.text("WindowTitle", "A new Ringbearer", { Position = UDim2.fromOffset(s.pad, 24), Size = UDim2.new(1, -90, 0, 34), Parent = panel })
		UI.image("Seal", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -s.pad, 0, 22), Size = UDim2.fromOffset(34, 34), Parent = panel })
		UI.divider({ Position = UDim2.fromOffset(0, s.header - 5), Parent = panel })
	end
	local tabs = UI.new("Frame", { Name = "Tabs", Position = UDim2.fromOffset(s.pad, s.header + 10), Size = UDim2.new(1, -2 * s.pad, 0, s.tab), BackgroundTransparency = 1, Parent = panel })
	self.tabNames = if compact then { "People", table.unpack(Options.TABS) } else Options.TABS
	UI.new("UIGridLayout", { CellSize = UDim2.new(1 / #self.tabNames, -s.gap, 1, 0), CellPadding = UDim2.fromOffset(s.gap, 0), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Parent = tabs })
	self.tabButtons = {}
	for i, name in ipairs(self.tabNames) do
		local b, set = UI.tabButton(name, tabs)
		b.LayoutOrder = i
		b.Activated:Connect(function() self:_setTab(name) end)
		self.tabButtons[name] = { button = b, set = set }
	end
	local top = s.header + s.tab + 18
	self.body = self:_list(panel, { Name = "Body", Position = UDim2.fromOffset(s.pad - 2, top), Size = UDim2.new(1, -2 * s.pad + 14, 1, -top - s.foot) })
	self.foot = UI.new("Frame", { Name = "Foot", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, s.foot), BackgroundTransparency = 1, Parent = panel })
	self:_footer(false)
end

function Creator._footer(self: any, asking: boolean)
	local s = self.size
	clear(self.foot)
	UI.divider({ Position = UDim2.fromOffset(0, -4), Parent = self.foot })
	local inner = UI.new("Frame", { Position = UDim2.fromOffset(s.pad, 8), Size = UDim2.new(1, -2 * s.pad, 1, -16), BackgroundTransparency = 1, Parent = self.foot })
	if asking then return self:_askToBoard(inner) end
	local compact = self.compact
	if not compact then UI.text("Label", "Name", { Size = UDim2.new(1, 0, 0, 20), Parent = inner }) end
	local box = UI.new("TextBox", {
		Name = "NameBox",
		Position = UDim2.fromOffset(0, if compact then 0 else 24),
		Size = if compact then UDim2.new(1, -196, 0, 44) else UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = C.Bg,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		FontFace = UI.Font.Display,
		TextSize = if compact then 17 else 21,
		TextColor3 = C.Ink,
		PlaceholderText = "Your name in this life",
		PlaceholderColor3 = C.InkFaint,
		Text = self.name,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClipsDescendants = true,
		Parent = inner,
	})
	UI.corner(box, UI.Radius)
	UI.padding(box, 0, 12)
	UI.selectable(box)
	local stroke = UI.stroke(box, C.Rule)
	box.Focused:Connect(function() stroke.Color = C.Wine end)
	box.FocusLost:Connect(function()
		stroke.Color = C.Rule
		self.name = box.Text
	end)
	box:GetPropertyChangedSignal("Text"):Connect(function() self.name = box.Text end)
	local board = UI.button("Board the Carriage", function() self:_footer(true) end, {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1),
		Size = if compact then UDim2.fromOffset(188, 44) else UDim2.new(1, -120, 0, 44), Parent = inner,
	}, "primary")
	self.boardButton = board
	if not compact then
		UI.button("Back", function() self:_back() end, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromOffset(110, 44), Parent = inner }, "ghost")
	end
end

-- The last look before boarding: it says what cannot be changed later.
function Creator._askToBoard(self: any, inner: Frame)
	local compact = self.compact
	self.asking = true
	local parent: any = inner
	if compact then -- the phone's foot is too low for the question, so it takes the list's place
		self.tiles:rescue(self.body)
		clear(self.body)
		parent = UI.new("Frame", { LayoutOrder = 1, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 160), Parent = self.body })
	end
	UI.text("CardTitle", ("Board as %s, %s?"):format(self.name, RACES[self.race].name), { Size = UDim2.new(1, 0, 0, 24), TextSize = 18, TextTruncate = Enum.TextTruncate.AtEnd, RichText = false, Parent = parent })
	local note = UI.text("Small", "Your people, name, face, body and hair stay as they are for this life. Only your clothes change along the way.", {
		Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 44), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Parent = parent,
	})
	local row = { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromOffset(130, 44), Parent = inner }
	UI.button("Look again", function() self:_stopAsking() end, row, "ghost")
	local go
	go = UI.button("Board the Carriage", function()
		if self.busy then return end
		self.busy = true
		go.Active = false
		local ok, answer = self.opts.create(self.name, self.race, self.look)
		self.busy = false
		if self.closed then return end
		if ok then return self.opts.done(answer) end
		go.Active = true
		note.Text = tostring(answer)
		note.TextColor3 = C.Alarm or C.Danger
	end, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.new(1, -140, 0, 44), Parent = inner }, "primary")
	UI.select(go)
end

function Creator._stopAsking(self: any)
	self.asking = false
	self:_footer(false)
	self:_refresh()
	UI.select(self.boardButton)
end

---------------------------------------------------------------------------
-- Middle: whole body, close-up, surprise, undo
---------------------------------------------------------------------------
function Creator._viewButtons(self: any)
	local compact = self.compact
	local bar = UI.new("Frame", {
		Name = "View",
		AnchorPoint = if compact then Vector2.new(0, 1) else Vector2.new(0.5, 1),
		Position = if compact then UDim2.new(0, 10, 1, -12) else UDim2.new(0.5, 0, 1, -58),
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		Parent = self.free,
	})
	UI.list(bar, self.size.gap, if compact then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal)
	local function add(order: number, text: string, width: number, fn: () -> ()): (TextButton, any)
		local b, set = UI.tabButton(text, bar)
		b.LayoutOrder = order
		b.Size = UDim2.fromOffset(if compact then 104 else width, 44)
		local ground = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.HudPlate, BackgroundTransparency = UI.Alpha.HudPlate, BorderSizePixel = 0, ZIndex = 0, Parent = b })
		UI.corner(ground, UI.RadiusXS)
		b.Activated:Connect(fn)
		return b, set
	end
	self.modeButtons = {}
	if compact then
		local b = add(1, "Close-up", 0, function() self:_setMode(if self.mode == "body" then "face" else "body") end)
		self.modeSwap = b
	else
		for i, m in ipairs({ { "body", "Whole body" }, { "face", "Close-up" } }) do
			local _, set = add(i, m[2], 124, function() self:_setMode(m[1]) end)
			self.modeButtons[m[1]] = set
		end
		self.modeSwap = nil
	end
	add(3, "Surprise me", 130, function() self:_apply(Options.surprise(self.race, self.look, self.random)) end)
	local undo = add(4, "Undo", 84, function() self:_undo() end)
	self.undoButton = undo
	if compact then
		add(5, "Back", 84, function() self:_back() end)
	else
		self.hint = UI.text("Small", "", {
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = C.HudPlate, BackgroundTransparency = UI.Alpha.HudPlate, Parent = self.free,
		})
		UI.padding(self.hint, 0, 12)
	end
	self:_paintMode()
end

local HINTS = {
	gamepad = "Right stick turns  ·  triggers zoom  ·  L1 and R1 change tab",
	touch = "Drag to turn  ·  pinch to zoom",
	mouse = "Drag to turn  ·  wheel to zoom",
}
function Creator._paintMode(self: any)
	for id, set in pairs(self.modeButtons) do set(id == self.mode) end
	if self.modeSwap then self.modeSwap.Text = string.upper(if self.mode == "body" then "Close-up" else "Whole body") end
	if self.hint and self.hint.Parent then
		self.hint.Text = "A surprise keeps your people and your face  ·  " .. (HINTS[UI.InputMode] or HINTS.mouse)
	end
	self.undoButton.TextColor3 = if #self.history > 0 then C.InkSoft else C.InkFaint
end

function Creator._setMode(self: any, mode: string)
	self.mode = mode
	self.preview:setZoom(1)
	self:_paintMode()
end

---------------------------------------------------------------------------
-- Changing the look
---------------------------------------------------------------------------
function Creator._remember(self: any)
	table.insert(self.history, { race = self.race, look = self.look })
	if #self.history > CFG.UndoSteps then table.remove(self.history, 1) end
end

function Creator._apply(self: any, look: any)
	self:_remember()
	self.look = self:_clean(look)
	self:_refresh()
end

function Creator._choosePeople(self: any, id: string)
	if id == self.race then return end
	self:_remember()
	self.race = id
	self.look = self:_clean({ -- another people keeps the hair, the beard and the face items
		hair = self.look.hair, hairDye = self.look.hairDye, beard = self.look.beard, beardDye = self.look.beardDye, wears = self.look.wears,
	})
	self:_refresh()
end

function Creator._undo(self: any)
	local was = table.remove(self.history)
	if not was then return end
	self.race = was.race
	self.look = self:_clean(was.look) -- a reroll is not undone: the face stays the newest roll
	self:_refresh()
end

function Creator._setTab(self: any, name: string)
	if self.asking then
		self.asking = false
		self:_footer(false)
	end
	self.tab = name
	self.group = nil
	-- each tab opens with the view that shows it best; the buttons still change it
	self.mode = if name == "Face" or name == "Hair" then "face" else "body"
	self.preview:setZoom(1)
	self.body.CanvasPosition = Vector2.zero
	self:_refresh()
end

function Creator._reroll(self: any)
	if self.rolling or self.rerolls <= 0 or not self.rollRemote then return end
	self.rolling = true
	local ok, face, left = pcall(function() return self.rollRemote:InvokeServer("Reroll") end)
	self.rolling = false
	if self.closed or not ok or type(face) ~= "string" then return end
	self.rolled, self.rerolls = face, left
	self.look = self:_clean(self.look)
	self.revealFace = true
	self:_refresh()
	self.revealFace = false
end

---------------------------------------------------------------------------
-- Drawing the options
---------------------------------------------------------------------------
function Creator._refresh(self: any)
	if self.closed or self.asking then return end
	-- the control in use is made again below, so the gamepad's focus goes back to it by name
	local selected = GuiService.SelectedObject
	local focus = selected and selected:IsDescendantOf(self.root) and selected.Name or nil
	local at = self.body.CanvasPosition
	self.tiles:rescue(self.body)
	clear(self.body)
	for name, t in pairs(self.tabButtons) do t.set(name == self.tab) end
	if self.leftList then
		self.tiles:rescue(self.leftList)
		clear(self.leftList)
		self:_peoples(self.leftList, 1)
		clear(self.about)
		local old = self.about:FindFirstChildOfClass("UIListLayout")
		if old then old:Destroy() end
		self:_aboutPeople(self.about)
	end
	if self.tab == "People" then
		self:_peoples(self.body, 2)
		self:_aboutPeople(UI.new("Frame", { LayoutOrder = 2, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = self.body }))
	else
		for i, section in ipairs(Options.tab(self.tab, self.race, self.look, self.group)) do self:_section(i, section) end
	end
	self.body.CanvasPosition = at
	self:_paintMode()
	self:_showFigure()
	if focus and UI.isGamepad() then
		local again = self.root:FindFirstChild(focus, true)
		if again then UI.select(again) end
	end
end

function Creator._section(self: any, order: number, section: any)
	local s = self.size
	local box = UI.new("Frame", { Name = section.id, LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = self.body })
	UI.list(box, s.gap)
	if section.label ~= "" then
		local head = UI.new("Frame", { LayoutOrder = 1, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Parent = box })
		UI.text("Label", section.label, { Size = UDim2.new(0.6, 0, 1, 0), Parent = head })
		UI.text("Lede", section.value, { Position = UDim2.fromScale(0.4, 0), Size = UDim2.fromScale(0.6, 1), TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right, Parent = head })
	end
	if section.kind == "face" then return self:_faceCard(box) end
	if section.kind == "note" then
		UI.text("Lede", section.value, { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, Parent = box })
		return
	end
	if section.kind == "tiles" then return self:_tileGrid(box, section) end
	local row = flow(box, s.gap, 2)
	for i, item in ipairs(section.items) do
		local name = ("%s/%d"):format(section.id, i)
		local b
		if item.color then
			b = choice({ Name = name, LayoutOrder = i, Size = UDim2.fromOffset(s.swatch, s.swatch), Parent = row }, item.on)
			b.BackgroundColor3, b.BackgroundTransparency = item.color, 0
		else
			b = self:_chip(row, name, i, item)
		end
		b.Activated:Connect(function() self:_pick(item) end)
	end
end

function Creator._chip(self: any, row: Instance, name: string, order: number, item: any): TextButton
	local s = self.size
	local b = choice({ Name = name, LayoutOrder = order, Size = UDim2.fromOffset(0, s.chip), AutomaticSize = Enum.AutomaticSize.X, FontFace = UI.Font.Body, TextSize = s.text, TextColor3 = if item.on then C.Ink else C.InkSoft, Text = item.name, Parent = row }, item.on)
	UI.padding(b, 0, if item.swatch then 30 else 12)
	if item.swatch then -- "as the brows" also shows which colour that is
		UI.new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -20, 0.5, 0), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = item.swatch, BorderSizePixel = 0, Parent = b })
	end
	return b
end

function Creator._pick(self: any, item: any)
	if item.group and item.view ~= "extra" then self.group = item.group end
	if item.look then self:_apply(item.look) else self:_refresh() end
end

function Creator._tileGrid(self: any, box: Instance, section: any)
	local s = self.size
	local columns = if self.compact then 3 else section.columns or 3
	local height = if section.id == "style" or section.id == "beard" then s.hairTile else s.tile
	local grid = UI.new("Frame", { LayoutOrder = 2, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = box })
	UI.new("UIGridLayout", { CellSize = UDim2.new(1 / columns, -s.gap, 0, height), CellPadding = UDim2.fromOffset(s.gap, s.gap), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	for i, item in ipairs(section.items) do
		local b = choice({ Name = ("%s/%d"):format(section.id, i), LayoutOrder = i, Parent = grid }, item.on)
		local well = UI.new("Frame", { Size = UDim2.new(1, 0, 1, -s.caption), BackgroundTransparency = 1, ClipsDescendants = true, Parent = b })
		self.tiles:show(well, self.race, item.look, item.view)
		UI.text("Body", item.name, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 3, 1, 0), Size = UDim2.new(1, -6, 0, s.caption), TextSize = 13, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Parent = b })
		b.Activated:Connect(function() self:_pick(item) end)
	end
end

-- The face is a roll of the server's: its name, its grade, and the rerolls that are left.
function Creator._faceCard(self: any, box: Instance)
	local style = RB.FaceById[self.look.face]
	local card = UI.panel({ LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 62), Parent = box }, { raised = true })
	UI.text("CardTitle", style.name, { Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -180, 0, 24), Parent = card })
	UI.grade(style.grade, { Position = UDim2.fromOffset(12, 36), Size = UDim2.new(1, -180, 0, 14), Parent = card }, { reveal = self.revealFace })
	local can = self.rollRemote ~= nil and self.rerolls > 0
	local b = UI.button(if can then ("Reroll · %d left"):format(self.rerolls) else "No rerolls left", function() self:_reroll() end, {
		Name = "roll/1", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(150, 44), Parent = card,
	}, "ghost")
	b.Active = can
end

---------------------------------------------------------------------------
-- The figure in the middle
---------------------------------------------------------------------------
function Creator._showFigure(self: any)
	local preview = self.preview
	local wanted = self.race .. self.look.body
	if self.shown ~= wanted then
		local rig = rigOf(self.race)
		if not rig then
			-- the server is still building the bodies
			if not self.waiting then
				self.waiting = true
				task.delay(CFG.RigRetry, function()
					self.waiting = false
					if not self.closed then self:_showFigure() end
				end)
			end
			return
		end
		local model = rig:Clone()
		setBuild(model, self.race, self.look.body)
		if preview.model then preview.model:Destroy() end
		preview:setModel(model)
		self.shown = wanted
	end
	local model = preview.model
	dress(model, self.race, self.look)
	local root = model:FindFirstChild("HumanoidRootPart")
	local top = 0
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			if d.Transparency < 1 and root then
				local at = root.CFrame:ToObjectSpace(d.CFrame)
				local half = (at.RightVector:Abs() * d.Size.X + at.UpVector:Abs() * d.Size.Y + at.LookVector:Abs() * d.Size.Z) / 2
				top = math.max(top, at.Position.Y + half.Y)
			end
		end
	end
	self.top = top - (preview.feet or 0)
end

---------------------------------------------------------------------------
-- Input and closing
---------------------------------------------------------------------------
local ACTION = "ElysiumCreator"
function Creator._bind(self: any)
	self:_on(RunService.RenderStepped, function() self.tiles:step() end)
	local pending = false
	local function relayout()
		if pending then return end
		pending = true
		task.defer(function()
			pending = false
			if self.closed then return end
			local compact, scale = self:_fit()
			if compact ~= self.compact then
				self.asking = false
				self:_layout()
			else
				self.scale.Scale = scale
				self.root.Size = UDim2.fromScale(1 / scale, 1 / scale)
			end
		end)
	end
	self:_on(self.gui:GetPropertyChangedSignal("AbsoluteSize"), relayout)
	self:_on(UI.InputModeChanged, function()
		relayout()
		self:_paintMode()
		if UI.isGamepad() then UI.select(self.tabButtons[self.tab].button) end
	end)

	local stick, zoom, keys = Vector3.zero, { 0, 0 }, { 0, 0 }
	local function steer()
		local turn = stick.X + (keys[2] - keys[1]) * CFG.TurnKeys
		self.preview:setGamepad(Vector3.new(turn, 0, 0), zoom[2] - zoom[1])
	end
	local K, S, R = Enum.KeyCode, Enum.UserInputState, Enum.ContextActionResult
	local function act(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		if UserInputService:GetFocusedTextBox() then return R.Pass end
		local key, down = input.KeyCode, state == S.Begin
		if key == K.Thumbstick2 then
			stick = if state == S.End then Vector3.zero else input.Position
			steer()
		elseif key == K.ButtonL2 or key == K.ButtonR2 then
			zoom[if key == K.ButtonL2 then 1 else 2] = if state == S.End then 0 else input.Position.Z
			steer()
		elseif key == K.Left or key == K.Right then
			keys[if key == K.Left then 1 else 2] = if state == S.End or state == S.Cancel then 0 else 1
			steer()
		elseif down and (key == K.ButtonL1 or key == K.ButtonR1) then
			local i = table.find(self.tabNames, self.tab) or 1
			local to = self.tabNames[(i - 1 + (if key == K.ButtonL1 then -1 else 1)) % #self.tabNames + 1]
			self:_setTab(to)
			UI.select(self.tabButtons[to].button)
		elseif down and key == K.ButtonB then
			if self.asking then self:_stopAsking() else self:_back() end
		elseif down and key == K.ButtonY then
			self:_undo()
		end
		return R.Sink
	end
	ContextActionService:BindActionAtPriority(ACTION, act, false, Enum.ContextActionPriority.High.Value + 30,
		K.Thumbstick2, K.ButtonL2, K.ButtonR2, K.ButtonL1, K.ButtonR1, K.ButtonB, K.ButtonY, K.Left, K.Right)
	if UI.isGamepad() then UI.select(self.tabButtons[self.tab].button) end
end

function Creator._back(self: any)
	if not self.busy then self.opts.back() end
end

function Creator.destroy(self: any)
	if self.closed then return end
	self.closed = true
	ContextActionService:UnbindAction(ACTION)
	for _, c in ipairs(self.connections) do c:Disconnect() end
	if self.preview then self.preview:destroy() end
	self.tiles:destroy()
	self.gui:Destroy()
	self.stage:destroy()
end

return Creator
