-- Stand-ins for the parts of Roblox the creator screen touches: instances, signals, vectors, frames. Not a renderer.
local function class(name, fields, methods, ops)
	local mt = ops or {}
	mt.__index = function(self, k)
		local f = fields[k]
		if f then return f(self) end
		return methods[k]
	end
	mt.__type = name
	return mt
end
local KIND = {}
local function tagged(mt, name) KIND[mt] = name return mt end
local rawtype = type
function typeof(v)
	local mt = rawtype(v) == "table" and getmetatable(v)
	return mt and KIND[mt] or rawtype(v)
end

local V3
local function v3(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3) end
local function both(f) return function(a, b)
	if rawtype(a) == "number" then a = v3(a, a, a) end
	if rawtype(b) == "number" then b = v3(b, b, b) end
	return v3(f(a.X, b.X), f(a.Y, b.Y), f(a.Z, b.Z))
end end
V3 = tagged(class("Vector3", {
	Magnitude = function(s) return math.sqrt(s.X ^ 2 + s.Y ^ 2 + s.Z ^ 2) end,
	Unit = function(s) local m = math.sqrt(s.X ^ 2 + s.Y ^ 2 + s.Z ^ 2) return v3(s.X / m, s.Y / m, s.Z / m) end,
}, {
	Abs = function(s) return v3(math.abs(s.X), math.abs(s.Y), math.abs(s.Z)) end,
	Lerp = function(a, b, t) return a + (b - a) * t end,
	Dot = function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end,
	Cross = function(a, b) return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end,
}, { __add = both(function(a, b) return a + b end), __sub = both(function(a, b) return a - b end), __mul = both(function(a, b) return a * b end),
	__div = both(function(a, b) return a / b end), __unm = function(a) return v3(-a.X, -a.Y, -a.Z) end,
	__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end }), "Vector3")
Vector3 = { new = v3, zero = v3(), one = v3(1, 1, 1), xAxis = v3(1, 0, 0), yAxis = v3(0, 1, 0), zAxis = v3(0, 0, 1) }

local V2
local function v2(x, y) return setmetatable({ X = x or 0, Y = y or 0 }, V2) end
local function both2(f) return function(a, b)
	if rawtype(a) == "number" then a = v2(a, a) end
	if rawtype(b) == "number" then b = v2(b, b) end
	return v2(f(a.X, b.X), f(a.Y, b.Y))
end end
V2 = tagged(class("Vector2", { Magnitude = function(s) return math.sqrt(s.X ^ 2 + s.Y ^ 2) end }, {}, {
	__add = both2(function(a, b) return a + b end), __sub = both2(function(a, b) return a - b end),
	__mul = both2(function(a, b) return a * b end), __div = both2(function(a, b) return a / b end),
	__eq = function(a, b) return a.X == b.X and a.Y == b.Y end }), "Vector2")
Vector2 = { new = v2, zero = v2(), one = v2(1, 1) }

-- a frame = position + the three columns of its rotation
local CF
local function cf(p, x, y, z) return setmetatable({ p = p, x = x, y = y, z = z }, CF) end
local function turn(f, v) return f.x * v.X + f.y * v.Y + f.z * v.Z end
local function mul(a, b)
	if typeof(b) == "Vector3" then return a.p + turn(a, b) end
	return cf(a.p + turn(a, b.p), turn(a, b.x), turn(a, b.y), turn(a, b.z))
end
local function inverse(f)
	local x, y, z = v3(f.x.X, f.y.X, f.z.X), v3(f.x.Y, f.y.Y, f.z.Y), v3(f.x.Z, f.y.Z, f.z.Z)
	local r = cf(v3(), x, y, z)
	return cf(-turn(r, f.p), x, y, z)
end
CF = tagged(class("CFrame", {
	Position = function(s) return s.p end, X = function(s) return s.p.X end, Y = function(s) return s.p.Y end, Z = function(s) return s.p.Z end,
	RightVector = function(s) return s.x end, UpVector = function(s) return s.y end, LookVector = function(s) return -s.z end,
	Rotation = function(s) return cf(v3(), s.x, s.y, s.z) end,
}, {
	Inverse = inverse,
	ToObjectSpace = function(a, b) return inverse(a) * b end,
	ToWorldSpace = function(a, b) return a * b end,
	PointToObjectSpace = function(a, v) return inverse(a) * v end,
	PointToWorldSpace = function(a, v) return a * v end,
	VectorToWorldSpace = function(a, v) return turn(a, v) end,
	VectorToObjectSpace = function(a, v) return turn(inverse(a), v) end,
	Lerp = function(a, b) return b end,
}, { __mul = mul, __add = function(a, v) return cf(a.p + v, a.x, a.y, a.z) end, __sub = function(a, v) return cf(a.p - v, a.x, a.y, a.z) end }), "CFrame")
local ID = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }
local function rx(a) local c, s = math.cos(a), math.sin(a) return cf(v3(), v3(1, 0, 0), v3(0, c, s), v3(0, -s, c)) end
local function ry(a) local c, s = math.cos(a), math.sin(a) return cf(v3(), v3(c, 0, -s), v3(0, 1, 0), v3(s, 0, c)) end
local function rz(a) local c, s = math.cos(a), math.sin(a) return cf(v3(), v3(c, s, 0), v3(-s, c, 0), v3(0, 0, 1)) end
CFrame = {
	new = function(x, y, z) return cf(typeof(x) == "Vector3" and x or v3(x, y, z), ID[1], ID[2], ID[3]) end,
	Angles = function(x, y, z) return rx(x) * ry(y) * rz(z) end,
	lookAt = function(from, to)
		local back = (from - to).Unit
		local right = Vector3.yAxis:Cross(back).Unit
		return cf(from, right, back:Cross(right), back)
	end,
}
CFrame.fromEulerAnglesXYZ, CFrame.identity = CFrame.Angles, CFrame.new()
CFrame.fromMatrix = function(p, x, y, z) return cf(p, x, y, z or x:Cross(y)) end

local C3
local function c3(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C3) end
C3 = tagged(class("Color3", {}, {
	Lerp = function(a, b, t) return c3(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end,
	ToHSV = function(s) return 0, 0, math.max(s.R, s.G, s.B) end,
	ToHex = function(s) return ("%02x%02x%02x"):format(s.R * 255, s.G * 255, s.B * 255) end,
}, { __eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end }), "Color3")
Color3 = { new = c3, fromRGB = function(r, g, b) return c3(r / 255, g / 255, b / 255) end, fromHSV = function(_, _, v) return c3(v, v, v) end,
	fromHex = function(h) h = h:gsub("#", "") return c3(tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255) end }

local function bag(name)
	local mt = tagged({ __index = {} }, name)
	return function(...) return setmetatable({ ... }, mt) end
end
UDim = { new = bag("UDim") }
local ud2 = bag("UDim2")
UDim2 = { new = ud2, fromScale = function(x, y) return ud2(x, 0, y, 0) end, fromOffset = function(x, y) return ud2(0, x, 0, y) end }
Font = { new = bag("Font"), fromEnum = bag("Font"), fromName = bag("Font") }
Rect = { new = bag("Rect") }
TweenInfo = { new = bag("TweenInfo") }
ColorSequence = { new = bag("ColorSequence") }
NumberSequence = { new = bag("NumberSequence") }
ColorSequenceKeypoint, NumberSequenceKeypoint, NumberRange = ColorSequence, ColorSequence, ColorSequence
RaycastParams, OverlapParams = { new = function() return {} end }, { new = function() return {} end }
Random = { new = function() return { NextInteger = function(_, a, b) return math.random(a, b) end, NextNumber = function(_, a, b) return (a or 0) + math.random() * ((b or 1) - (a or 0)) end } end }

local enums = {}
Enum = setmetatable({}, { __index = function(_, group)
	enums[group] = enums[group] or setmetatable({}, { __index = function(t, k)
		if k == "GetEnumItems" then return function() return {} end end
		local item = { Name = k, Value = 0, EnumType = group }
		rawset(t, k, item)
		return item
	end })
	return enums[group]
end })

---------------------------------------------------------------------------
-- Signals and instances
---------------------------------------------------------------------------
LIVE = 0 -- connections that nobody has disconnected
local function signal()
	local s = { list = {} }
	function s.Connect(_, fn)
		assert(fn, "Connect without a function")
		LIVE += 1
		local c = { fn = fn, Connected = true }
		function c.Disconnect() if c.Connected then c.Connected = false LIVE -= 1 s.list[c] = nil end end
		s.list[c] = true
		return c
	end
	s.Once = s.Connect
	function s.Fire(_, ...)
		local now = {}
		for c in pairs(s.list) do table.insert(now, c) end
		for _, c in ipairs(now) do if c.Connected then c.fn(...) end end
	end
	return s
end
local SIGNALS = {}
for name in ("Activated MouseEnter MouseLeave InputBegan InputChanged InputEnded Focused FocusLost SelectionGained SelectionLost Changed Completed ChildAdded ChildRemoved DescendantAdded AncestryChanged Destroying RenderStepped Heartbeat TouchPinch TouchMoved LastInputTypeChanged PlayerRemoving PlayerAdded CharacterAdded Event OnClientEvent GetInstanceAddedSignal"):gmatch("%S+") do SIGNALS[name] = true end
local ISA = {
	PVInstance = { Part = true, MeshPart = true, Model = true }, BasePart = { Part = true, MeshPart = true, WedgePart = true }, GuiButton = { TextButton = true, ImageButton = true },
	GuiObject = { Frame = true, TextButton = true, TextLabel = true, TextBox = true, ImageLabel = true, ImageButton = true, ViewportFrame = true, ScrollingFrame = true },
}
ISA.PVInstance = { Part = true, MeshPart = true, Model = true, WorldModel = true }
local DEFAULT = {
	Size = { Part = function() return v3(4, 1, 2) end, MeshPart = function() return v3(1, 1, 1) end }, 
}
local I = {}
local IM
local function make(className, name)
	local self = setmetatable({ _p = { ClassName = className, Name = name or className, Archivable = true }, _c = {}, _s = {}, _a = {} }, IM)
	local p = self._p
	if ISA.BasePart[className] then p.Size, p.CFrame, p.Transparency, p.Color = v3(1, 1, 1), CFrame.identity, 0, c3(1, 1, 1) end
	if ISA.GuiObject[className] then p.Visible, p.AbsoluteSize, p.AbsolutePosition = true, v2(100, 100), v2() end
	if className == "ScreenGui" then p.Enabled, p.AbsoluteSize, p.AbsolutePosition = true, SCREEN, v2() end
	if className == "Motor6D" or className == "Weld" then p.C0, p.C1, p.Enabled = CFrame.identity, CFrame.identity, true end
	if className == "Attachment" then p.CFrame = CFrame.identity end
	if className == "Camera" then p.CFrame, p.FieldOfView, p.ViewportSize = CFrame.identity, 70, SCREEN end
	if className == "ScrollingFrame" then p.CanvasPosition = v2() end
	if className == "TextButton" or className == "TextBox" or className == "ImageButton" then p.Active = true end
	return self
end
IM = tagged({
	__index = function(self, k)
		if I[k] then return I[k] end
		if SIGNALS[k] then
			self._s[k] = self._s[k] or signal()
			return self._s[k]
		end
		local p = rawget(self, "_p")
		if k == "Position" and p.CFrame and ISA.BasePart[p.ClassName] then return p.CFrame.p end
		return p[k]
	end,
	__newindex = function(self, k, v)
		local p = rawget(self, "_p")
		assert(not p.Dead or k ~= "Parent" or v == nil, "Parent of a destroyed " .. p.ClassName .. " set: " .. p.Name)
		if k == "Parent" then
			local old = p.Parent
			if old then table.remove(old._c, table.find(old._c, self)) end
			p.Parent = v
			if v then table.insert(v._c, self) end
			return
		end
		if k == "Position" and ISA.BasePart[p.ClassName] then p.CFrame = CFrame.new(v) * p.CFrame.Rotation return end
		assert(not (ISA.GuiObject[p.ClassName] and (k == "Size" or k == "Position") and typeof(v) ~= "UDim2"), p.Name .. "." .. k .. " is no UDim2")
		assert(not (k:match("Color3$") and typeof(v) ~= "Color3"), p.Name .. "." .. k .. " is no Color3")
		assert(k ~= "Text" or rawtype(v) == "string", p.Name .. ".Text is " .. rawtype(v))
		p[k] = v
		local s = self._s["prop:" .. k]
		if s then s:Fire() end
	end,
	__tostring = function(self) return self._p.Name end,
}, "Instance")
function I.GetChildren(self) return table.clone(self._c) end
function I.GetDescendants(self)
	local out = {}
	local function walk(n) for _, c in ipairs(n._c) do table.insert(out, c) walk(c) end end
	walk(self)
	return out
end
function I.FindFirstChild(self, name, deep)
	for _, c in ipairs(deep and self:GetDescendants() or self._c) do if c.Name == name then return c end end
	return nil
end
function I.FindFirstChildOfClass(self, name) for _, c in ipairs(self._c) do if c.ClassName == name then return c end end return nil end
function I.FindFirstChildWhichIsA(self, name, deep) for _, c in ipairs(deep and self:GetDescendants() or self._c) do if c:IsA(name) then return c end end return nil end
function I.FindFirstAncestorWhichIsA(self, name) local n = self.Parent while n do if n:IsA(name) then return n end n = n.Parent end return nil end
I.FindFirstAncestorOfClass = I.FindFirstAncestorWhichIsA
function I.WaitForChild(self, name) return self:FindFirstChild(name) or error("WaitForChild: " .. name) end
function I.IsA(self, name) local c = self.ClassName return c == name or name == "Instance" or (ISA[name] ~= nil and ISA[name][c] == true) end
function I.IsDescendantOf(self, other) local n = self.Parent while n do if n == other then return true end n = n.Parent end return false end
function I.Destroy(self)
	for _, c in ipairs(self:GetChildren()) do c:Destroy() end
	self.Parent = nil
	for _, s in pairs(self._s) do for c in pairs(s.list) do c.Disconnect() end end
	self._p.Dead = true
end
function I.ClearAllChildren(self) for _, c in ipairs(self:GetChildren()) do c:Destroy() end end
function I.Clone(self)
	local map = {}
	local function copy(n)
		local new = make(n.ClassName)
		for k, v in pairs(n._p) do if k ~= "Parent" then new._p[k] = v end end
		new._a = table.clone(n._a)
		map[n] = new
		for _, c in ipairs(n._c) do copy(c).Parent = new end
		return new
	end
	local out = copy(self)
	for _, new in pairs(map) do for k, v in pairs(new._p) do if k ~= "Parent" and map[v] then new._p[k] = map[v] end end end
	return out
end
function I.GetAttribute(self, k) return self._a[k] end
function I.SetAttribute(self, k, v) self._a[k] = v end
function I.GetPropertyChangedSignal(self, k) local key = "prop:" .. k self._s[key] = self._s[key] or signal() return self._s[key] end
I.GetAttributeChangedSignal = I.GetPropertyChangedSignal
function I.GetBoundingBox(self) return CFrame.identity, v3(4, 5.5, 2) end
function I.GetScale() return 1 end
function I.Fire(self, ...) self.Event:Fire(...) end
Instance = { new = function(name, parent) local i = make(name) if parent then i.Parent = parent end return i end }

---------------------------------------------------------------------------
-- The game, its services, and the module loader
---------------------------------------------------------------------------
SCREEN = v2(1920, 1080)
local SERVICE = {}
local EXTRA = {
	UserInputService = { GetLastInputType = function() return Enum.UserInputType.MouseMovement end, GetFocusedTextBox = function() return nil end, GetMouseLocation = function() return v2() end, TouchEnabled = false, GetStringForKeyCode = function() return "" end },
	GuiService = { GetGuiInset = function() return v2(), v2() end },
	StarterGui = { GetCoreGuiEnabled = function() return true end, SetCoreGuiEnabled = function() end },
	RunService = { IsServer = function() return false end, IsClient = function() return true end, IsStudio = function() return false end },
	CollectionService = { GetTagged = function() return {} end, HasTag = function() return false end, AddTag = function() end, GetInstanceAddedSignal = signal, GetInstanceRemovedSignal = signal },
	TweenService = { Create = function(_, inst, _, goal) return { Completed = signal(), Cancel = function() end, Play = function() for k, v in pairs(goal) do inst[k] = v end end } end },
	TextService = {}, ContentProvider = {}, HttpService = {}, SoundService = {},
	ContextActionService = { BOUND = {}, BindActionAtPriority = function(self, name, fn) self.BOUND[name] = fn end, UnbindAction = function(self, name) self.BOUND[name] = nil end, BindAction = function(self, name, fn) self.BOUND[name] = fn end },
}
game = make("DataModel", "game")
rawset(I, "GetService", function(_, name)
	if not SERVICE[name] then
		SERVICE[name] = make(name)
		for k, v in pairs(EXTRA[name] or {}) do rawset(SERVICE[name], k, v) end
		SERVICE[name].Parent = game
	end
	return SERVICE[name]
end)
workspace = game:GetService("Workspace")
workspace.CurrentCamera = Instance.new("Camera", workspace)
local me = Instance.new("Player", game:GetService("Players"))
rawset(game:GetService("Players"), "LocalPlayer", me)
Instance.new("Folder", me).Name = "PlayerGui"

LATER = {}
task = {
	spawn = function(fn, ...) fn(...) end,
	defer = function(fn, ...) table.insert(LATER, { fn, ... }) end,
	delay = function(_, fn, ...) table.insert(LATER, { fn, ... }) end,
	wait = function() return 0 end, cancel = function() end,
}
function settle()
	for _ = 1, 20 do
		local now = LATER
		if #now == 0 then return end
		LATER = {}
		for _, j in ipairs(now) do j[1](table.unpack(j, 2)) end
	end
end
warn = print

local storage = game:GetService("ReplicatedStorage")
local LOADED = {}
MODS = setmetatable({}, { __newindex = function(t, name, fn)
	rawset(t, name, fn)
	Instance.new("ModuleScript", storage).Name = name
end })
function require(module)
	local name = module.Name
	if LOADED[name] == nil then
		script = module
		LOADED[name] = MODS[name]()
	end
	return LOADED[name]
end

MODS["ElysiumTheme"] = function()
--!strict
-- ElysiumTheme: every value of the Elysium Game design system (colours, type, space, motion, ornament ids).
-- Dependencies: none. Safe to require on the server and the client.
-- API: Theme.Color / Vellum / Alpha / Grade / GradeOrder / Rarity / Font / Type / Space / Size / Motion / Image / Sky,
--      Theme.gradeKey(word), Theme.worldLabel(label, kind).
--
-- Put this ModuleScript in ReplicatedStorage, named "ElysiumTheme". This is the
-- one source: no colour, size, font or duration is typed anywhere else. The
-- interface reaches it through ElysiumUI (which adds the components); server
-- scripts that draw text on the world (nameplates, signs) require it directly.
--
--   Sunless (Theme.Color)  the game: the HUD and every menu.
--   Vellum  (Theme.Vellum) paper: books, scrolls, letters, the atlas.

local UI = {} :: any

---------------------------------------------------------------------------
-- Tokens
---------------------------------------------------------------------------
local function hex(s)
	return Color3.fromHex(s)
end

-- Sunless. Names follow the design system's tokens (bg -> Bg, surface-2 ->
-- Surface2, ink-soft -> InkSoft ...).
UI.Color = {
	Bg = hex("#14110F"), -- the ground of a menu
	Surface = hex("#1B1714"), -- raised areas: panels, cards
	Surface2 = hex("#221D19"), -- recessed areas: slot wells, bar tracks, previews
	Ink = hex("#E9E3D9"), -- text
	InkSoft = hex("#A79F94"), -- secondary lines
	InkFaint = hex("#8F877D"), -- small tracked-caps labels only
	Rule = hex("#2F2822"), -- hairline borders
	RuleSoft = hex("#241F1A"),
	Wine = hex("#C4605A"), -- the house: current tab, selected slot, focus
	WineSoft = hex("#A8514C"), -- hover borders, ornament
	WineOnSurface = hex("#E9E3D9"), -- small wine text on a raised ground (ink in Sunless)
	Alarm = hex("#D9934A"), -- trouble, and nothing else
	Gold = hex("#C2A059"), -- hope. Rule 3: gold is earned
	OnWine = hex("#14110F"), -- text on a wine fill
	OnAlarm = hex("#14110F"), -- text on an alarm fill
	FocusRing = hex("#C4605A"),
	Verdigris = hex("#7FB09A"),
	Tide = hex("#8FB0D6"),
	-- Kairos (owner, Dec 17): the whole city in a greyed green between verdigris and tide
	KairosGreen = hex("#8EA99E"),
	Health = hex("#C4605A"), -- wine
	Stamina = hex("#7FB09A"), -- verdigris
	Mana = hex("#8FB0D6"), -- tide
	HudPlate = hex("#14110F"), -- with UI.Alpha.HudPlate
	WorldHalo = hex("#14110F"), -- 1px stroke round text drawn on the world
	Scrim = hex("#000000"),
	Abyss = hex("#050404"),
	Fog = hex("#4D463F"),
	Wax = hex("#8F3C3C"),
}
-- BackgroundTransparency for the tokens that carry an alpha.
UI.Alpha = { Wash = 0.9, HudPlate = 0.1, Scrim = 0.53 }

-- Vellum: read this table instead of UI.Color for one sheet and its children.
UI.Vellum = {
	Bg = hex("#EFEDE7"), Surface = hex("#F8F6F2"), Surface2 = hex("#E7E3DA"),
	Ink = hex("#1A1614"), InkSoft = hex("#55504B"), InkFaint = hex("#69625B"),
	Rule = hex("#D8D3C9"), RuleSoft = hex("#E4DFD6"),
	Wine = hex("#5E1F1F"), WineSoft = hex("#8A3A3A"), WineOnSurface = hex("#5E1F1F"),
	Alarm = hex("#8C4A12"), Gold = hex("#8A6D33"),
	OnWine = hex("#F8F6F2"), OnAlarm = hex("#F8F6F2"), FocusRing = hex("#5E1F1F"),
	Verdigris = hex("#2F6652"), Tide = hex("#2F4F7A"),
	Health = hex("#5E1F1F"), Stamina = hex("#2F6652"), Mana = hex("#2F4F7A"),
	Wax = hex("#5E1F1F"),
}

-- The game's own resources keep their names and take the system's fills:
-- Health is health (wine), Poise is stamina (verdigris), Resolve is mana (tide).
UI.Color.Poise = UI.Color.Stamina
-- Blood (effects): wine-soft darkened halfway toward bg. In Elysium blood is the colour of Vessina's
-- wine, dark and close, never bright red (VFX master prompt, Blood family).
UI.Color.Blood = UI.Color.WineSoft:Lerp(UI.Color.Bg, 0.45)
UI.Color.Resolve = UI.Color.Mana

-- Names from the first interface (before the design system), kept so older
-- scripts keep working. New code uses the names above.
do
	local C = UI.Color
	C.Panel = C.Surface
	C.Panel2 = C.Surface2
	C.Muted = C.InkSoft
	C.Line = C.Rule
	C.LineHi = C.WineSoft
	C.Accent = C.Wine
	C.AccentHi = C.Wine
	C.Accent2 = C.Verdigris
	C.Black = C.Bg
	C.Danger = C.Alarm
	C.Parry = C.Ink
	C.Stagger = C.Alarm
	C.HealthChip = C.Ink
end

-- The six grades, in their fixed order. A grade is never shown by colour
-- alone: it always carries its word or its wedge count (UI.grade).
UI.GradeOrder = { "poor", "common", "fine", "superior", "masterwork", "mythic" }
UI.Grade = {
	poor = { name = "Poor", pips = 1, color = hex("#8F877D") },
	common = { name = "Common", pips = 2, color = hex("#E9E3D9") },
	fine = { name = "Fine", pips = 3, color = hex("#7FB09A") },
	superior = { name = "Superior", pips = 4, color = hex("#8FB0D6") },
	masterwork = { name = "Masterwork", pips = 5, color = hex("#D9837B") },
	mythic = { name = "Mythic", pips = 6, color = hex("#C2A059") },
}
-- Item data written before the six grades used five rarity words. They are
-- the same scale now: uncommon is Fine, rare is Superior, legendary is
-- Masterwork, unique (and iconic) is Mythic.
local GRADE_ALIAS = { uncommon = "fine", rare = "superior", legendary = "masterwork", unique = "mythic", iconic = "mythic" }
function UI.gradeKey(word)
	if type(word) ~= "string" then return "common" end
	local k = string.lower(word)
	k = GRADE_ALIAS[k] or k
	return UI.Grade[k] and k or "common"
end
UI.Rarity = setmetatable({}, {
	__index = function(_, word)
		if type(word) ~= "string" then return nil end
		local k = string.lower(word)
		k = GRADE_ALIAS[k] or k
		return UI.Grade[k]
	end,
})

-- Fonts. Roblox cannot load the system's font files; it has its own
-- catalogue. FontFamily holds the wanted family where the catalogue has it and
-- the system's named fallback where it does not (never a mix of the two).
UI.FontFamily = {
	Display = "rbxasset://fonts/families/RomanAntique.json", -- wanted: Cinzel
	Body = "rbxasset://fonts/families/Merriweather.json", -- wanted: Gelasio
	Hand = "rbxasset://fonts/families/Fondamento.json", -- wanted: IM Fell English
	UI = "rbxasset://fonts/families/BuilderSans.json",
}
local function face(family, weight, style)
	local ok, f = pcall(Font.new, UI.FontFamily[family], weight or Enum.FontWeight.Regular, style or Enum.FontStyle.Normal)
	if ok then return f end
	return Font.fromEnum(Enum.Font.SourceSans)
end
UI.Font = {
	Display = face("Display", Enum.FontWeight.Medium),
	DisplayBold = face("Display", Enum.FontWeight.SemiBold),
	Body = face("Body", Enum.FontWeight.Regular),
	BodyItalic = face("Body", Enum.FontWeight.Regular, Enum.FontStyle.Italic),
	BodyBold = face("Body", Enum.FontWeight.SemiBold),
	Label = face("UI", Enum.FontWeight.Regular),
	LabelBold = face("UI", Enum.FontWeight.SemiBold),
	Hand = face("Hand", Enum.FontWeight.Regular),
	HandItalic = face("Hand", Enum.FontWeight.Regular, Enum.FontStyle.Italic),
}

-- Type styles (px at 1920x1080). caps: the style sets its text in capitals;
-- track: thin spaces between characters stand in for letter spacing.
UI.Type = {
	-- the design system's styles
	RegionTitle = { font = "DisplayBold", size = 44, caps = true, track = true, color = "Ink" },
	WindowTitle = { font = "DisplayBold", size = 21, caps = true, color = "Ink" },
	CardTitle = { font = "Display", size = 16, color = "Ink" },
	Judgement = { font = "DisplayBold", size = 28, caps = true, color = "Ink" },
	Damage = { font = "DisplayBold", size = 22, color = "Ink" },
	Prose = { font = "Body", size = 17, color = "Ink" },
	Lede = { font = "BodyItalic", size = 17, color = "InkSoft" },
	Small = { font = "Body", size = 14, color = "InkSoft" },
	Eyebrow = { font = "Label", size = 11, caps = true, track = true, color = "InkFaint" },
	TabLabel = { font = "LabelBold", size = 11, caps = true, color = "InkSoft" },
	HudLabel = { font = "LabelBold", size = 10, caps = true, color = "InkSoft" },
	HudValue = { font = "LabelBold", size = 11, color = "Ink" },
	Flag = { font = "Label", size = 10, caps = true, color = "InkFaint" },
	Table = { font = "Label", size = 14, color = "Ink" },
	Document = { font = "Hand", size = 19, color = "Ink" },
	Signature = { font = "HandItalic", size = 22, color = "Ink" },
	-- names from the first interface, mapped onto the styles above
	Hero = { font = "DisplayBold", size = 88, caps = true, track = true, color = "Ink" },
	Title = { font = "DisplayBold", size = 21, caps = true, color = "Ink" },
	Heading = { font = "Display", size = 21, color = "Ink" },
	Subheading = { font = "Display", size = 17, color = "Ink" },
	Body = { font = "Body", size = 15, color = "Ink" },
	Label = { font = "LabelBold", size = 11, caps = true, color = "InkSoft" },
	Caption = { font = "Label", size = 11, caps = true, color = "InkFaint" },
	Number = { font = "LabelBold", size = 13, color = "Ink" },
}

-- Space and layout
UI.Space = { xs = 4, s = 8, m = 12, l = 16, xl = 22, xxl = 34, [4] = 4, [8] = 8, [12] = 12, [16] = 16, [22] = 22, [26] = 26, [34] = 34 }
UI.Radius = 3 -- radius-sm: buttons, inputs, key caps
UI.RadiusXS = 2 -- radius-xs: slots, chips, tabs, flags
UI.Size = { PanelNarrow = 360, PanelWide = 760, Slot = 56, SlotSmall = 40, BarHeight = 10, HudMargin = 22, TapMin = 44 }

-- Four durations and one curve (fast out, slow to rest, no overshoot).
UI.Motion = {
	State = 0.12, -- hover, press, a bar changing, a slot filling
	Panel = 0.22, -- a panel, tooltip, toast or dialogue arriving or leaving
	Travel = 0.42, -- the map flying to a place, the preview camera settling
	Reveal = 0.9, -- a grade revealed, a level gained, a region named. Once.
	Ease = Enum.EasingStyle.Cubic,
}
UI.Motion.Fast = UI.Motion.State
UI.Motion.Base = UI.Motion.Panel
UI.Motion.Slow = UI.Motion.Reveal

-- Uploaded ornament (white on transparent, tinted with ImageColor3) and the
-- seal (its own inks, never tinted). An empty id draws nothing, or a plain
-- stand-in where the mark carries meaning (the grade pips).
UI.Image = {
	Pip = "rbxassetid://78883569247544", -- the single wedge, AS: counts a grade
	WedgeRule = "rbxassetid://125807581998758", -- divides major movements
	Tailpiece = "rbxassetid://98694240417056", -- closes a record
	Frieze = "rbxassetid://83703619005291", -- edges the most important panel on screen
	Corner = "rbxassetid://138341315861116", -- frames an epigraph or title block
	Bullet = "rbxassetid://78883569247544",
	Seal = "rbxassetid://125309957643008", -- vvh-seal-dark: loading and title screens
	SealFoil = "rbxassetid://95588425306655", -- vvh-seal-foil-dark: the title screen alone
	SealMark = "rbxassetid://96291764794519", -- vvh-seal-mark-dark: the small mark in a menu corner
}

-- The sky (look A "smoke and vellum", proposed Dec 13): no blue by day, the
-- red giant's light is the colour of old paper, dusk is the wine hour, night
-- sits near Bg and is never blue. SkySystem, FogService and WeatherFX read this
-- table; no sky colour is typed anywhere else. To change the look, change
-- these values only.
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
UI.Sky = {
	-- Skybox faces (plain gradients, roblox/assets/sky). Empty = keep the place's
	-- own Sky textures. Vellum: pale warm grey. Slate: a faint greyed blue.
	-- Smoke: darker grey.
	-- Painted skies, one per weather and time of day plus the event skies
	-- (roblox/tools/paint_skies.py). The sky is the one place the game is richly
	-- coloured. Haze is the sky's horizon colour, which the fog takes on.
	-- BEGIN SKIES (generated)
	Skies = {
		BlueHour = { Lf = "rbxassetid://123376423858193", Bk = "rbxassetid://82302994005003", Rt = "rbxassetid://79658485575444", Ft = "rbxassetid://75942502700370", Up = "rbxassetid://127632919129023", Haze = hex("#4A60A8"), Cloud = hex("#A8D0FF") },
		ClearDawn = { Lf = "rbxassetid://95820681982625", Bk = "rbxassetid://77086162043932", Rt = "rbxassetid://89528318430535", Ft = "rbxassetid://92780232701747", Up = "rbxassetid://137907926717712", Haze = hex("#E7B4C4"), Cloud = hex("#FFD9B8") },
		ClearDay = { Lf = "rbxassetid://140432192668219", Bk = "rbxassetid://97896943635938", Rt = "rbxassetid://84077525677366", Ft = "rbxassetid://83685885281210", Up = "rbxassetid://79770402059439", Haze = hex("#C9BDE8"), Cloud = hex("#FFF6EA") },
		ClearDusk = { Lf = "rbxassetid://111050723760955", Bk = "rbxassetid://126825206954178", Rt = "rbxassetid://119477433471335", Ft = "rbxassetid://139847945187680", Up = "rbxassetid://127245003136672", Haze = hex("#C7578C"), Cloud = hex("#FFA070") },
		ClearNight = { Lf = "rbxassetid://107652553530138", Bk = "rbxassetid://91852312351282", Rt = "rbxassetid://102724078958520", Ft = "rbxassetid://135872979492135", Up = "rbxassetid://100114285682538", Haze = hex("#33276A"), Cloud = hex("#8478C8") },
		CloudyDawn = { Lf = "rbxassetid://120564342821031", Bk = "rbxassetid://95417652544485", Rt = "rbxassetid://132085668500047", Ft = "rbxassetid://90128551827769", Up = "rbxassetid://116938172628443", Haze = hex("#C8A8D0"), Cloud = hex("#FFD0B0") },
		CloudyDay = { Lf = "rbxassetid://89498014692103", Bk = "rbxassetid://91640846004682", Rt = "rbxassetid://115911985104349", Ft = "rbxassetid://99042875938740", Up = "rbxassetid://123074406876330", Haze = hex("#C4BAE4"), Cloud = hex("#FFFAF2") },
		CloudyDusk = { Lf = "rbxassetid://135337422200516", Bk = "rbxassetid://77864044634646", Rt = "rbxassetid://97843058246899", Ft = "rbxassetid://91214268433592", Up = "rbxassetid://122369946259485", Haze = hex("#A04C8A"), Cloud = hex("#FF9A58") },
		CloudyNight = { Lf = "rbxassetid://98909441919098", Bk = "rbxassetid://95491439275075", Rt = "rbxassetid://74345309865178", Ft = "rbxassetid://121275222314066", Up = "rbxassetid://105345671336640", Haze = hex("#2A2258"), Cloud = hex("#B8B4E8") },
		FogDawn = { Lf = "rbxassetid://118773777353025", Bk = "rbxassetid://90024938138189", Rt = "rbxassetid://135042940261385", Ft = "rbxassetid://87562877385613", Up = "rbxassetid://93832115074173", Haze = hex("#E4DAEC"), Cloud = hex("#F2ECF6") },
		FogDay = { Lf = "rbxassetid://86850059400164", Bk = "rbxassetid://119757973930370", Rt = "rbxassetid://76368449808376", Ft = "rbxassetid://140537729756830", Up = "rbxassetid://105607607251987", Haze = hex("#D2C8E0"), Cloud = hex("#E8E0F0") },
		FogDusk = { Lf = "rbxassetid://130298098675537", Bk = "rbxassetid://117586723447838", Rt = "rbxassetid://129094259135314", Ft = "rbxassetid://100780005026837", Up = "rbxassetid://111477635151029", Haze = hex("#E0A898"), Cloud = hex("#F4C8A0") },
		FogNight = { Lf = "rbxassetid://75429693467464", Bk = "rbxassetid://93425770617993", Rt = "rbxassetid://83342093491494", Ft = "rbxassetid://130806997591255", Up = "rbxassetid://113936699934480", Haze = hex("#2A2A5C"), Cloud = hex("#44447C") },
		FullMoon = { Lf = "rbxassetid://71813723540161", Bk = "rbxassetid://70813852707175", Rt = "rbxassetid://103113249188824", Ft = "rbxassetid://85519833660842", Up = "rbxassetid://88005088060245", Haze = hex("#443E88"), Cloud = hex("#C8C4F0") },
		Lightning = { Lf = "rbxassetid://72828617945166", Bk = "rbxassetid://87154822520157", Rt = "rbxassetid://126118078277918", Ft = "rbxassetid://129882464250021", Up = "rbxassetid://136980642570388", Haze = hex("#4A4470"), Cloud = hex("#E8E4FF") },
		OvercastDawn = { Lf = "rbxassetid://105320015445949", Bk = "rbxassetid://72899289243857", Rt = "rbxassetid://97964836469393", Ft = "rbxassetid://129680554950281", Up = "rbxassetid://86343878503857", Haze = hex("#C8B0C8"), Cloud = hex("#E6D0DC") },
		OvercastDay = { Lf = "rbxassetid://85085411993993", Bk = "rbxassetid://82503185206940", Rt = "rbxassetid://75019588672903", Ft = "rbxassetid://81680121036629", Up = "rbxassetid://130821377519778", Haze = hex("#9C94B8"), Cloud = hex("#C6BEDC") },
		OvercastDusk = { Lf = "rbxassetid://82957280034596", Bk = "rbxassetid://73733881166397", Rt = "rbxassetid://81710399775101", Ft = "rbxassetid://70842847891711", Up = "rbxassetid://139833191911893", Haze = hex("#7A4860"), Cloud = hex("#9A6078") },
		OvercastNight = { Lf = "rbxassetid://84110711017875", Bk = "rbxassetid://134639687599521", Rt = "rbxassetid://126395421941064", Ft = "rbxassetid://132994063161007", Up = "rbxassetid://110777865108280", Haze = hex("#3C3050"), Cloud = hex("#584A7A") },
		RainDawn = { Lf = "rbxassetid://135325383930305", Bk = "rbxassetid://71698674751192", Rt = "rbxassetid://140157887146961", Ft = "rbxassetid://140550541632404", Up = "rbxassetid://137003434294962", Haze = hex("#857E9E"), Cloud = hex("#A098B8") },
		RainDay = { Lf = "rbxassetid://132825971289062", Bk = "rbxassetid://126748231637556", Rt = "rbxassetid://99602377301990", Ft = "rbxassetid://74223293056371", Up = "rbxassetid://112620335455531", Haze = hex("#6E6890"), Cloud = hex("#8E88B0") },
		RainDusk = { Lf = "rbxassetid://84679769238882", Bk = "rbxassetid://75232635452957", Rt = "rbxassetid://130273625359276", Ft = "rbxassetid://118752937262735", Up = "rbxassetid://85520252038390", Haze = hex("#5A3050"), Cloud = hex("#8A3C48") },
		RainNight = { Lf = "rbxassetid://83960229897695", Bk = "rbxassetid://131256136546212", Rt = "rbxassetid://137311364012444", Ft = "rbxassetid://106507758552599", Up = "rbxassetid://97401714781113", Haze = hex("#34346A"), Cloud = hex("#54528C") },
		StormDawn = { Lf = "rbxassetid://94419852068851", Bk = "rbxassetid://84958622392059", Rt = "rbxassetid://125350620119939", Ft = "rbxassetid://137241177064913", Up = "rbxassetid://93220441109993", Haze = hex("#3A3848"), Cloud = hex("#5E5880") },
		StormDay = { Lf = "rbxassetid://100388996128805", Bk = "rbxassetid://133353708000978", Rt = "rbxassetid://102072953148025", Ft = "rbxassetid://120520653203181", Up = "rbxassetid://104092027003796", Haze = hex("#2E2648"), Cloud = hex("#5A5080") },
		StormDusk = { Lf = "rbxassetid://109860021186997", Bk = "rbxassetid://104677017901811", Rt = "rbxassetid://100496742936634", Ft = "rbxassetid://122595061087022", Up = "rbxassetid://70948474744736", Haze = hex("#4A2030"), Cloud = hex("#7A3028") },
		StormNight = { Lf = "rbxassetid://133995113094957", Bk = "rbxassetid://102096149017910", Rt = "rbxassetid://90467168871755", Ft = "rbxassetid://131963197738348", Up = "rbxassetid://86756343180327", Haze = hex("#2E2A40"), Cloud = hex("#4C4470") },
	},
	-- END SKIES
	-- The flat cloud cards CloudCards.lua moves round the camera (painted by
	-- roblox/tools/paint_cloud_cards.py; near white, tinted by each sky's Cloud colour).
	-- BEGIN CLOUD CARDS (generated)
	CloudCards = { Images = { "rbxassetid://84160554758787", "rbxassetid://92068120060068", "rbxassetid://129887509128275", "rbxassetid://126130419546371", "rbxassetid://126790390635863", "rbxassetid://110897868388096" } },
	-- END CLOUD CARDS
	Skyboxes = {
		Vellum = { Lf = "rbxassetid://124009160621480", Bk = "rbxassetid://125399515547387", Rt = "rbxassetid://88145812363357", Ft = "rbxassetid://111046781389457", Up = "rbxassetid://121405555810649", Dn = "rbxassetid://116622637386225" },
		Slate = { Lf = "rbxassetid://125769752360920", Bk = "rbxassetid://111187681390946", Rt = "rbxassetid://140296596473700", Ft = "rbxassetid://101193234249147", Up = "rbxassetid://140449326319961", Dn = "rbxassetid://83352597917581" },
		Smoke = { Lf = "rbxassetid://91058466025558", Bk = "rbxassetid://126771561459044", Rt = "rbxassetid://111648493345701", Ft = "rbxassetid://136260416189714", Up = "rbxassetid://113820520664033", Dn = "rbxassetid://83131524794809" },
	},
	-- What each season does to the sky, in order spring, summer, autumn, winter.
	-- Bright multiplies the light; Density, Haze and Saturation are added;
	-- Stars multiplies the star count.
	Seasons = {
		{ Skybox = "Vellum", Bright = 1, Density = 0, Haze = 0, Saturation = 0, Stars = 1 },
		{ Skybox = "Slate", Bright = 1.06, Density = -0.03, Haze = -0.25, Saturation = 0.05, Stars = 1 },
		{ Skybox = "Vellum", Bright = 0.95, Density = 0.03, Haze = 0.3, Saturation = -0.03, Stars = 0.9 },
		{ Skybox = "Smoke", Bright = 0.84, Density = 0.06, Haze = 0.5, Saturation = -0.08, Stars = 1.15 },
	},
	Stars = { Color = UI.Color.Ink, Line = UI.Color.InkSoft },
	-- Added to the place's own "old book" ColorCorrection; weather, season and
	-- the hour (each key's Sat and Tint) add to it.
	Grade = { Saturation = -0.15, Contrast = 0 },
	RedGiant = {
		Core = rgb(226, 170, 128), -- high in the sky: pale, paper-warm
		HorizonCore = UI.Color.Wine, -- low: the wine hour
		Glow = rgb(214, 132, 104),
		HorizonGlow = rgb(214, 120, 110),
		-- the painted living star (sky-bodies v5, approved Dec 17): Day high in the sky, Dusk low
		Painted = {
			DayCentre = hex("#FCE8C4"), DayEdge = hex("#EFA46C"), DayGlow = hex("#F6D2A8"), DayHot = hex("#FFF4E2"), DayFlare = hex("#FFC08C"),
			DuskCentre = hex("#FFB48E"), DuskEdge = UI.Color.Wine, DuskGlow = hex("#F88A68"), DuskHot = hex("#FFD8BE"), DuskFlare = hex("#FF9670"),
			Haze = hex("#D8544E"), -- the wide flat band along the horizon at the wine hour
			Wine = hex("#C4483C"), -- the lower limb below about 8 degrees
		},
	},
	BlueDwarf = {
		Core = rgb(236, 246, 255),
		Glow = UI.Color.Tide,
		-- a small sun of its own, not a star: white-blue swirling face, soft short shafts
		Painted = { Centre = hex("#D6E8FF"), Edge = hex("#5F8CCB"), Glow = UI.Color.Tide, Rays = hex("#DCEAFA"), Ring = UI.Color.Tide, Hot = hex("#EEF6FF") },
	},
	BlueHour = { Tint = UI.Color.Tide, Strength = 0.45 },
	Moon = { Tint = UI.Color.Ink, Halo = UI.Color.Ink, GiltRim = UI.Color.Gold, Earthshine = UI.Color.Tide },
	Lightning = { Ambient = UI.Color.Ink, Outdoor = UI.Vellum.Surface, Bolt = UI.Vellum.Surface, Light = UI.Color.Ink },
	Clouds = { Fair = UI.Vellum.Surface2, Storm = rgb(66, 61, 56), MapFair = UI.Vellum.Surface2, MapStorm = rgb(86, 80, 74) },
	-- fog tint (design system `fog`): FogService and GroundMist; night uses the dark value.
	-- Ash is the fog of the ash lands. Forest is teal (owner's choice, Dec 14, after the
	-- stylised forest reference clip): verdigris softened towards the day fog.
	Fog = { Dawn = hex("#A39B90"), Day = rgb(196, 190, 180), Night = UI.Color.Fog, Forest = UI.Color.Verdigris:Lerp(rgb(196, 190, 180), 0.3), Ash = UI.Color.Fog, Kairos = UI.Color.KairosGreen },
	-- the far land painted on the horizon ring (HorizonRing.lua), before light and haze tint it
	Horizon = {
		Grass = hex("#74805A"), Forest = hex("#4E5E44"), Rock = hex("#8E877C"),
		Basalt = hex("#46403E"), -- the Colum's eastern volcanoes
		Snow = UI.Color.Ink, Sea = hex("#3E5A78"),
	},
	-- Kairos: permanent green twilight; its fog ring is lit from inside by cold green fell-fire.
	Kairos = {
		Ambient = UI.Color.KairosGreen:Lerp(rgb(0, 0, 0), 0.6),
		OutdoorAmbient = UI.Color.KairosGreen:Lerp(rgb(0, 0, 0), 0.5),
		Atmosphere = UI.Color.KairosGreen:Lerp(rgb(0, 0, 0), 0.12),
		Decay = UI.Color.Verdigris:Lerp(rgb(0, 0, 0), 0.55),
		Tint = UI.Color.KairosGreen:Lerp(rgb(255, 255, 255), 0.72),
	},
	Rain = { Drop = rgb(196, 193, 187), Puddle = rgb(52, 47, 43) },
	-- Lighting by hour. Sat is added to the grade's saturation, Dens and Haze to
	-- the atmosphere (thinner at night, so the stars show). Values were tuned in
	-- the place: the engine's own sunset is orange, so the wine hour leans on
	-- a rose Tint and a lower Sat.
	-- Night at the darkest (first) and the full moon.
	NightDark = {
		Bright = 0.12, Amb = UI.Color.Bg, Out = UI.Color.Surface2, Shift = rgb(62, 55, 48),
		AtmoCol = rgb(30, 26, 23), Decay = rgb(16, 13, 11), Tint = rgb(255, 252, 248), Sat = 0, Dens = -0.09, Haze = -1.2, Exp = -0.35,
	},
	NightFull = {
		Bright = 0.65, Amb = rgb(46, 41, 36), Out = rgb(98, 91, 82), Shift = UI.Color.InkSoft,
		AtmoCol = UI.Color.Fog, Decay = rgb(44, 38, 33), Tint = rgb(255, 252, 248), Sat = 0, Dens = -0.09, Haze = -1.2, Exp = -0.05,
	},
	-- Day, keyed by game hour. "N" = the moon-scaled night above.
	Keys = {
		{ 0, "N" },
		{ 5.2, "N" },
		{ 6.0, { Bright = 0.9, Amb = rgb(74, 62, 56), Out = rgb(140, 112, 98), Shift = rgb(220, 160, 140), AtmoCol = rgb(176, 160, 150), Decay = rgb(112, 96, 92), Tint = rgb(255, 232, 232), Sat = -0.1, Dens = 0, Haze = 0, Exp = 0.05 } },
		{ 7.2, { Bright = 1.7, Amb = rgb(84, 76, 70), Out = rgb(150, 132, 118), Shift = rgb(236, 206, 176), AtmoCol = rgb(204, 198, 188), Decay = rgb(140, 132, 124), Tint = rgb(255, 250, 246), Sat = 0, Dens = 0, Haze = 0, Exp = 0.05 } },
		{ 9.0, { Bright = 2.2, Amb = rgb(80, 75, 70), Out = rgb(142, 134, 124), Shift = rgb(240, 232, 220), AtmoCol = rgb(214, 213, 209), Decay = rgb(150, 150, 150), Tint = rgb(248, 250, 255), Sat = -0.08, Dens = 0, Haze = 0, Exp = 0 } },
		{ 15.0, { Bright = 2.2, Amb = rgb(80, 75, 70), Out = rgb(142, 134, 124), Shift = rgb(240, 232, 220), AtmoCol = rgb(214, 213, 209), Decay = rgb(150, 150, 150), Tint = rgb(248, 250, 255), Sat = -0.08, Dens = 0, Haze = 0, Exp = 0 } },
		{ 16.8, { Bright = 1.7, Amb = rgb(86, 74, 68), Out = rgb(154, 126, 112), Shift = rgb(232, 180, 150), AtmoCol = rgb(200, 176, 168), Decay = rgb(130, 104, 104), Tint = rgb(255, 238, 238), Sat = -0.06, Dens = 0, Haze = 0, Exp = 0.05 } },
		{ 18.0, { Bright = 0.9, Amb = rgb(72, 50, 52), Out = rgb(132, 80, 80), Shift = rgb(206, 104, 96), AtmoCol = rgb(150, 92, 96), Decay = rgb(72, 40, 48), Tint = rgb(255, 212, 224), Sat = -0.17, Dens = 0, Haze = 0, Exp = 0.05 } },
		{ 18.9, "N" },
		{ 24, "N" },
	},
}

-- World tone A (owner's choice, Dec 13): every world part colour is pulled
-- towards ink and vellum. Applied once to the place by
-- install/apply_world_tone.lua; new world content uses the same numbers.
UI.WorldTone = {
	Saturation = 0.55, -- share of the original saturation that is kept
	Value = 0.9, -- share of the original brightness that is kept
	Warm = 0.25, -- blend towards the neutral ramp below
	Low = Color3.fromRGB(20, 17, 15), -- dark end of the ramp
	High = Color3.fromRGB(233, 227, 217), -- light end of the ramp
}

-- The world tone as a function: world content that is built while the game
-- runs passes its colours through this so it matches the toned map.
function UI.worldTone(color: Color3): Color3
	local t = UI.WorldTone
	local h, s, v = color:ToHSV()
	local value = v * t.Value
	return Color3.fromHSV(h, s * t.Saturation, value):Lerp(t.Low:Lerp(t.High, value), t.Warm)
end

-- Text drawn straight on the world with no plate (a nameplate, a sign, a
-- damage number): the style's font and size, ink, and the 1px world halo.
function UI.worldLabel(label: TextLabel, kind: string?): TextLabel
	local t = UI.Type[kind or "CardTitle"] or UI.Type.CardTitle
	label.FontFace = UI.Font[t.font]
	label.TextSize = t.size
	label.TextColor3 = UI.Color[t.color] or UI.Color.Ink
	label.TextStrokeTransparency = 1
	if not label:FindFirstChild("WorldHalo") then
		local halo = Instance.new("UIStroke")
		halo.Name = "WorldHalo"
		halo.Color = UI.Color.WorldHalo
		halo.Thickness = 1
		halo.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		halo.Parent = label
		-- [ElysiumBugfix] a stroke does not fade with its text: without this the outline of a
		-- faded label stays on screen (the city titles that never went away)
		halo.Transparency = label.TextTransparency
		label:GetPropertyChangedSignal("TextTransparency"):Connect(function()
			halo.Transparency = label.TextTransparency
		end)
	end
	return label
end

return UI
end
MODS["ElysiumUI"] = function()
-- Elysium: Ringbearers — the interface theme (shared, client side)
-- Put this ModuleScript in ReplicatedStorage, named "ElysiumUI".
--
-- This is the one Theme module the Elysium Game design system asks for
-- ("Building it in Roblox"): every colour, size, font and duration of the
-- interface lives here, and every interface script reads from it.
--
--   Sunless (UI.Color)  the game: the HUD and every menu.
--   Vellum  (UI.Vellum) paper: books, scrolls, letters, the atlas.
--
-- The five rules, in short: ink and vellum first; wine is the house and the
-- thing selected, alarm is trouble, gold is hope and is earned; borders, not
-- shadows; silence is a feature. No gradients, glows, bevels or rounded cards.
--
-- Usage:  local UI = require(ReplicatedStorage.ElysiumUI)
--         local root = UI.screen("Inventory", 20)
--         local panel = UI.panel({ Size = UDim2.fromOffset(760, 600), Parent = root })

local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local UI = {}

---------------------------------------------------------------------------
-- Tokens: all of them live in ElysiumTheme (one source, shared with the
-- server). They are re-exported here so interface scripts need one require.
---------------------------------------------------------------------------
local Theme = require(script.Parent:WaitForChild("ElysiumTheme"))
for key, value in pairs(Theme) do
	UI[key] = value
end
UI.Theme = Theme
local function hex(s)
	return Color3.fromHex(s)
end

---------------------------------------------------------------------------
-- Settings shared by every client script (modules are shared per client)
---------------------------------------------------------------------------
local settingsChanged = Instance.new("BindableEvent")
UI.Settings = {
	UIScale = 1, -- 0.9 / 1 / 1.15
	ShowHints = true,
	MenuMotion = true,
}
UI.SettingsChanged = settingsChanged.Event
function UI.setSetting(key, value)
	UI.Settings[key] = value
	settingsChanged:Fire(key, value)
end

-- Open/close state of full-screen panels, so scripts don't fight over the mouse.
local overlayChanged = Instance.new("BindableEvent")
UI.Overlay = {}
UI.OverlayChanged = overlayChanged.Event
function UI.setOverlay(name, open)
	UI.Overlay[name] = open or nil
	overlayChanged:Fire(name, open)
end
function UI.anyOverlay(except)
	for k in pairs(UI.Overlay) do
		if k ~= except then return true end
	end
	return false
end

---------------------------------------------------------------------------
-- Input mode: "mouse", "touch" or "gamepad", from the last input used.
-- Screens re-lay themselves out for touch (bigger targets, no key hints)
-- and drive selection for gamepads.
---------------------------------------------------------------------------
local GuiService = game:GetService("GuiService")
local modeChanged = Instance.new("BindableEvent")
UI.InputModeChanged = modeChanged.Event
local function modeOf(t)
	if t == Enum.UserInputType.Touch then return "touch" end
	if string.find(t.Name, "Gamepad") then return "gamepad" end
	if t == Enum.UserInputType.Keyboard or string.find(t.Name, "Mouse") then return "mouse" end
	return nil
end
UI.InputMode = modeOf(UserInputService:GetLastInputType())
	or (UserInputService.TouchEnabled and not UserInputService.MouseEnabled and "touch")
	or (UserInputService.GamepadEnabled and not UserInputService.MouseEnabled and "gamepad")
	or "mouse"
UserInputService.LastInputTypeChanged:Connect(function(t)
	local m = modeOf(t)
	if m and m ~= UI.InputMode then
		UI.InputMode = m
		modeChanged:Fire(m)
	end
end)
-- Roblox key codes follow QWERTY key positions. A letter shortcut should follow
-- the letter printed on the player's keyboard (on AZERTY, M sits where ; is).
function UI.keyIs(input, letter)
	local kc = input.KeyCode
	local ok, printed = pcall(UserInputService.GetStringForKeyCode, UserInputService, kc)
	if ok and type(printed) == "string" and printed ~= "" then
		return printed:upper() == letter
	end
	return kc == Enum.KeyCode[letter]
end

function UI.isTouch() return UI.InputMode == "touch" end
function UI.isGamepad() return UI.InputMode == "gamepad" end

-- Point gamepad selection at a button (does nothing for mouse and touch).
function UI.select(obj)
	if UI.InputMode == "gamepad" and obj and obj:IsDescendantOf(game) then
		GuiService.SelectedObject = obj
	end
end
function UI.clearSelection()
	GuiService.SelectedObject = nil
end

-- Keyboard and gamepad focus: a solid 2px ring, 2px off the control.
local selectionRing = Instance.new("Frame")
selectionRing.Name = "ElysiumSelection"
selectionRing.BackgroundTransparency = 1
selectionRing.Size = UDim2.new(1, 8, 1, 8)
selectionRing.Position = UDim2.fromOffset(-4, -4)
do
	local st = Instance.new("UIStroke")
	st.Color = UI.Color.FocusRing
	st.Thickness = 2
	st.Parent = selectionRing
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, 2)
	cr.Parent = selectionRing
end
function UI.selectable(obj)
	obj.Selectable = true
	obj.SelectionImageObject = selectionRing
	return obj
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
function UI.new(className, props, children)
	local inst = Instance.new(className)
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	if parent then inst.Parent = parent end
	return inst
end

local function apply(inst, props)
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then inst[k] = v end
	end
	if props and props.Parent then inst.Parent = props.Parent end
	return inst
end

-- Reduced motion: every interface duration is zero.
UI.Settings.ReducedMotion = UI.Settings.ReducedMotion or false
function UI.dur(t)
	return UI.Settings.ReducedMotion and 0 or t
end

-- One curve for everything. The style and direction arguments are accepted
-- for older callers and ignored: nothing in the interface overshoots.
function UI.tween(inst, time, props, _style, _direction)
	local t = TweenService:Create(inst, TweenInfo.new(UI.dur(time), UI.Motion.Ease, Enum.EasingDirection.Out), props)
	t:Play()
	return t
end
-- A bar's fill moves linearly.
function UI.tweenLinear(inst, time, props)
	local t = TweenService:Create(inst, TweenInfo.new(UI.dur(time), Enum.EasingStyle.Linear), props)
	t:Play()
	return t
end

function UI.corner(parent, r)
	return UI.new("UICorner", { CornerRadius = UDim.new(0, math.min(r or UI.Radius, UI.Radius)), Parent = parent })
end

function UI.stroke(parent, color, thickness, transparency)
	return UI.new("UIStroke", {
		Color = color or UI.Color.Rule,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

-- The 1px halo round text drawn straight on the world (no plate behind it).
function UI.halo(label)
	local stroke = UI.new("UIStroke", {
		Color = UI.Color.WorldHalo,
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		Transparency = label.TextTransparency,
		Parent = label,
	})
	-- [ElysiumBugfix] the outline fades with its text (a stroke ignores TextTransparency)
	label:GetPropertyChangedSignal("TextTransparency"):Connect(function()
		stroke.Transparency = label.TextTransparency
	end)
	return stroke
end

-- A wash: the accent at a tenth, as the ground of a hover or selected row.
function UI.wash(frame, color)
	frame.BackgroundColor3 = color or UI.Color.Wine
	frame.BackgroundTransparency = UI.Alpha.Wash
	return frame
end

function UI.padding(parent, all, horizontal)
	local v = UDim.new(0, all)
	local h = UDim.new(0, horizontal or all)
	return UI.new("UIPadding", { PaddingTop = v, PaddingBottom = v, PaddingLeft = h, PaddingRight = h, Parent = parent })
end

function UI.list(parent, padding, direction, hAlign, vAlign)
	return UI.new("UIListLayout", {
		Padding = UDim.new(0, padding or 0),
		FillDirection = direction or Enum.FillDirection.Vertical,
		HorizontalAlignment = hAlign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = vAlign or Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = parent,
	})
end

-- Tracked capitals: thin spaces between characters (a TextLabel has no
-- letter spacing). Used where tracking matters most.
function UI.track(s)
	local out = {}
	for _, c in utf8.codes(s) do
		table.insert(out, utf8.char(c))
	end
	return table.concat(out, "\u{2009}")
end

-- An uploaded ornament or the seal. Returns nil while the image has no id.
function UI.image(key, props, tint)
	local id = UI.Image[key]
	if not id or id == "" then return nil end
	local img = UI.new("ImageLabel", {
		Name = key,
		BackgroundTransparency = 1,
		Image = id,
		ScaleType = Enum.ScaleType.Fit,
		ImageColor3 = (string.sub(key, 1, 4) == "Seal") and Color3.new(1, 1, 1) or (tint or UI.Color.WineSoft),
	})
	return apply(img, props)
end

---------------------------------------------------------------------------
-- Screens: one ScreenGui per layer, scaled to the viewport (1080p = 1)
---------------------------------------------------------------------------
local screens = {}
local function viewportScale()
	local cam = workspace.CurrentCamera
	local v = cam and cam.ViewportSize or Vector2.new(1920, 1080)
	-- fit the 1920x1080 layout; phones stop at 0.5 so text stays readable
	return math.clamp(math.min(v.X / 1920, v.Y / 1080), 0.5, 1.6) * (UI.Settings.UIScale or 1)
end
local function rescale()
	local s = viewportScale()
	for _, sc in ipairs(screens) do
		if sc.Parent then sc.Value.Scale = s end
	end
end
UI.SettingsChanged:Connect(function(key)
	if key == "UIScale" then rescale() end
end)
task.defer(function()
	local cam = workspace.CurrentCamera
	if cam then cam:GetPropertyChangedSignal("ViewportSize"):Connect(rescale) end
end)

-- The design is laid out at 1920x1080. A child frame sized to
-- viewport / scale keeps scale-based positions correct after UIScale.
function UI.screen(name, displayOrder)
	local player = Players.LocalPlayer
	local gui = UI.new("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = displayOrder or 0,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local root = UI.new("Frame", {
		Name = "Root",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	local scale = UI.new("UIScale", { Parent = root })
	local function fit()
		local s = viewportScale()
		scale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
	end
	table.insert(screens, { Parent = gui, Value = scale })
	scale:GetPropertyChangedSignal("Scale"):Connect(function()
		root.Size = UDim2.fromScale(1 / scale.Scale, 1 / scale.Scale)
	end)
	fit()
	return root, gui
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------
-- kind: any key of UI.Type (RegionTitle, WindowTitle, CardTitle, Prose, Lede,
-- Small, Eyebrow, TabLabel, HudLabel, HudValue, Flag, Table, Document, ...).
-- Labels are written in sentence case; the style sets its own capitals.
function UI.styleText(kind, text)
	local t = UI.Type[kind] or UI.Type.Body
	text = text or ""
	if t.caps and not string.find(text, "<", 1, true) then
		text = string.upper(text)
		if t.track then text = UI.track(text) end
	end
	return text
end
function UI.text(kind, text, props)
	local t = UI.Type[kind] or UI.Type.Body
	local label = UI.new("TextLabel", {
		BackgroundTransparency = 1,
		FontFace = UI.Font[t.font],
		TextSize = t.size,
		TextColor3 = UI.Color[t.color] or UI.Color.Ink,
		Text = UI.styleText(kind, text),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		RichText = true,
		Size = UDim2.new(1, 0, 0, math.ceil(t.size * 1.35)),
	})
	return apply(label, props)
end

---------------------------------------------------------------------------
-- Surfaces
---------------------------------------------------------------------------
-- A Panel: a bordered surface sheet on the world. A 1px rule border, no
-- shadow, no blur behind it, no rounded corners.
--   opts.raised  a recessed well (surface-2) instead of a sheet
--   opts.plate   the ground behind anything that sits over the 3D world
--   opts.frieze  the frieze along the top edge: one panel on screen at most
function UI.panel(props, opts)
	opts = opts or {}
	local p = UI.new("Frame", {
		BackgroundColor3 = opts.plate and UI.Color.HudPlate or (opts.raised and UI.Color.Surface2 or UI.Color.Surface),
		BackgroundTransparency = opts.plate and UI.Alpha.HudPlate or (opts.transparency or 0),
		BorderSizePixel = 0,
	})
	UI.stroke(p, UI.Color.Rule)
	if opts.frieze then
		UI.image("Frieze", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 6),
			Size = UDim2.new(1, -32, 0, 10),
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(19, 10),
			ZIndex = 2,
			Parent = p,
		})
	end
	return apply(p, props)
end

-- The 2px wine rule along the top of a tooltip, toast or dialogue.
function UI.topRule(parent, color)
	return UI.new("Frame", {
		Name = "TopRule",
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = color or UI.Color.Wine,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = parent,
	})
end

-- A hairline rule. opts.wedge sets the wedge rule in its middle (it divides
-- major movements: under a region title, between the acts of a quest).
function UI.divider(props, opts)
	opts = opts or {}
	local d = UI.new("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 9),
	})
	UI.new("Frame", {
		Name = "Line",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = opts.color or UI.Color.Rule,
		BorderSizePixel = 0,
		Parent = d,
	})
	if opts.wedge then
		UI.image("WedgeRule", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(120, 16),
			BackgroundColor3 = UI.Color.Surface,
			Parent = d,
		}, opts.gold and UI.Color.Gold or nil)
	end
	return apply(d, props)
end

-- A key cap: the key's name in a small bordered box.
function UI.keycap(key, props)
	local k = UI.new("TextLabel", {
		BackgroundColor3 = UI.Color.Surface2,
		BorderSizePixel = 0,
		FontFace = UI.Font.LabelBold,
		TextSize = 11,
		TextColor3 = UI.Color.Ink,
		Text = string.upper(key),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(20, 20),
	})
	UI.corner(k, UI.Radius)
	UI.stroke(k, UI.Color.Rule)
	UI.padding(k, 0, 5)
	return apply(k, props)
end

---------------------------------------------------------------------------
-- Button
--   variant "primary": on-wine text on a wine fill. One per panel at most.
--   variant "ghost":   the quiet button: no fill, a rule border.
--   variant "menu":    a large title-screen entry in the display face.
-- Hover changes colour or border, never size. Labels are written in
-- sentence case; the button sets them in capitals itself.
---------------------------------------------------------------------------
function UI.button(text, onClick, props, variant)
	variant = variant or "ghost"
	local menu = variant == "menu"
	local primary = variant == "primary"
	local C = UI.Color
	local b = UI.new("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = C.Wine,
		BackgroundTransparency = primary and 0 or 1,
		BorderSizePixel = 0,
		Text = "",
		Size = menu and UDim2.fromOffset(340, 48) or UDim2.fromOffset(180, 38),
	})
	local label = UI.new("TextLabel", {
		Name = "Label",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		FontFace = menu and UI.Font.Display or UI.Font.LabelBold,
		TextSize = menu and 24 or 12,
		TextColor3 = primary and C.OnWine or C.Ink,
		Text = string.upper(text),
		TextXAlignment = menu and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center,
		Parent = b,
	})
	local stroke
	if not menu then
		UI.corner(b, UI.Radius)
		stroke = UI.stroke(b, primary and C.Wine or C.Rule)
	end
	local hovered = false
	local function paint()
		local f = UI.Motion.State
		if not b.Active then
			label.TextColor3 = C.InkFaint
			b.BackgroundColor3 = C.Surface2
			b.BackgroundTransparency = menu and 1 or 0
			if stroke then stroke.Color = C.Rule end
			return
		end
		if menu then
			UI.tween(label, f, { TextColor3 = hovered and C.Wine or C.Ink })
		elseif primary then
			b.BackgroundTransparency = 0
			UI.tween(b, f, { BackgroundColor3 = hovered and C.Wine:Lerp(C.Ink, 0.18) or C.Wine })
			label.TextColor3 = C.OnWine
			stroke.Color = C.Wine
		else
			b.BackgroundColor3 = C.Wine
			UI.tween(b, f, { BackgroundTransparency = hovered and UI.Alpha.Wash or 1 })
			UI.tween(stroke, f, { Color = hovered and C.WineSoft or C.Rule })
			label.TextColor3 = C.Ink
		end
	end
	b.MouseEnter:Connect(function() hovered = true paint() end)
	b.MouseLeave:Connect(function() hovered = false paint() end)
	UI.selectable(b)
	b.SelectionGained:Connect(function() hovered = true paint() end)
	b.SelectionLost:Connect(function() hovered = false paint() end)
	-- a disabled button keeps its shape and drops to ink-faint on surface-2;
	-- the caller states the reason in words beside it
	b:GetPropertyChangedSignal("Active"):Connect(paint)
	if onClick then b.Activated:Connect(onClick) end
	return apply(b, props), label
end

-- Tabs and toggles: a row of choices. The current one is wine-wash with a
-- wine-soft border. choices = { {text, value}, ... }
local function tabButton(text, parent)
	local btn = UI.new("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = UI.Color.Wine,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = UI.Font.LabelBold,
		TextSize = 11,
		TextColor3 = UI.Color.InkSoft,
		Text = string.upper(text),
		Parent = parent,
	})
	UI.corner(btn, UI.RadiusXS)
	local stroke = UI.stroke(btn, UI.Color.Rule)
	UI.selectable(btn)
	local function set(on)
		btn.BackgroundTransparency = on and UI.Alpha.Wash or 1
		stroke.Color = on and UI.Color.WineSoft or UI.Color.Rule
		btn.TextColor3 = on and UI.Color.WineOnSurface or UI.Color.InkSoft
	end
	return btn, set
end
UI.tabButton = tabButton

function UI.choice(labelText, choices, current, onChange, props)
	local row = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34) })
	UI.text("Label", labelText, { Size = UDim2.new(0.45, 0, 1, 0), Parent = row })
	local box = UI.new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.new(0.55, 0, 0, 30),
		BackgroundTransparency = 1,
		Parent = row,
	})
	UI.list(box, 4, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right)
	local buttons = {}
	local function set(value)
		current = value
		for _, entry in ipairs(buttons) do entry.set(entry.value == value) end
	end
	for i, c in ipairs(choices) do
		local btn, setOn = tabButton(c[1], box)
		btn.LayoutOrder = i
		btn.Size = UDim2.new(1 / #choices, -4, 1, 0)
		btn.Activated:Connect(function()
			set(c[2])
			if onChange then onChange(c[2]) end
		end)
		table.insert(buttons, { set = setOn, value = c[2] })
	end
	set(current)
	return apply(row, props), set
end

---------------------------------------------------------------------------
-- Bars: a flat fill on a surface-2 track. No gloss, no gradient, no ticks.
-- The fill moves linearly; damage leaves a paler ghost of the lost section
-- for 400 ms, healing has none.
---------------------------------------------------------------------------
function UI.bar(color, height, props)
	local back = UI.new("Frame", {
		BackgroundColor3 = UI.Color.Surface2,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, height or UI.Size.BarHeight),
		ClipsDescendants = true,
	})
	local ghost = UI.new("Frame", {
		Name = "Ghost",
		BackgroundColor3 = (color or UI.Color.Health):Lerp(UI.Color.Ink, 0.55),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = back,
	})
	local fill = UI.new("Frame", {
		Name = "Fill",
		BackgroundColor3 = color or UI.Color.Health,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = back,
	})
	local last = 1
	local token = 0
	local obj = { frame = back, fill = fill }
	function obj.set(frac)
		frac = math.clamp(frac, 0, 1)
		if math.abs(frac - last) < 0.0005 then return end
		UI.tweenLinear(fill, UI.Motion.State, { Size = UDim2.fromScale(frac, 1) })
		token += 1
		local mine = token
		if frac < last then
			task.delay(0.4, function()
				if token == mine then ghost.Size = UDim2.fromScale(frac, 1) end
			end)
		else
			ghost.Size = UDim2.fromScale(frac, 1)
		end
		last = frac
	end
	return apply(back, props) and obj
end

---------------------------------------------------------------------------
-- Grade: one to six wedges and the grade's word. Never colour alone.
--   UI.grade("fine", props)                 wedges and the word
--   UI.grade("fine", props, { pips = true }) wedges alone (inside a slot)
--   UI.grade("fine", props, { reveal = true }) the wedges count up one at a
--     time, then the word appears. For a finished craft, once.
--   opts.size (wedge height), opts.textKind (type style of the word),
--   opts.centre (the row sizes to its content, for an anchored placement)
---------------------------------------------------------------------------
function UI.pips(count, color, parent, size)
	size = size or 9
	local hasImage = UI.Image.Pip ~= ""
	-- the uploaded wedge lies on its side in a square; the stand-in is an upright stroke
	local width = hasImage and size or math.ceil(size * 0.5)
	local holder = UI.new("Frame", {
		Name = "Pips",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(count * width + (count - 1) * 2, size),
		Parent = parent,
	})
	UI.list(holder, 2, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local list = {}
	for i = 1, count do
		local pip
		if hasImage then
			pip = UI.new("ImageLabel", {
				BackgroundTransparency = 1, Image = UI.Image.Pip, ImageColor3 = color,
				ScaleType = Enum.ScaleType.Fit,
			})
		else
			-- stand-in until the wedge is uploaded: a plain upright stroke
			pip = UI.new("Frame", { BackgroundColor3 = color, BorderSizePixel = 0 })
		end
		pip.Name = "Pip" .. i
		pip.LayoutOrder = i
		pip.Size = UDim2.fromOffset(width, size)
		pip.Parent = holder
		list[i] = pip
	end
	return holder, list
end

function UI.grade(word, props, opts)
	opts = opts or {}
	local key = UI.gradeKey(word)
	local g = UI.Grade[key]
	local row = UI.new("Frame", {
		Name = "Grade",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 14),
	})
	local height = math.max(14, opts.size or 9)
	if opts.centre then
		row.Size = UDim2.fromOffset(0, height)
		row.AutomaticSize = Enum.AutomaticSize.X
	else
		row.Size = UDim2.new(1, 0, 0, height)
	end
	UI.list(row, math.max(6, math.floor(height / 2)), Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local _, pips = UI.pips(g.pips, g.color, row, opts.size or 9)
	local label
	if not opts.pips then
		label = UI.text(opts.textKind or "Flag", g.name, {
			LayoutOrder = 2,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, height),
			TextColor3 = g.color,
			Parent = row,
		})
	else
		row.Size = UDim2.fromOffset(g.pips * 7, opts.size or 9)
	end
	if opts.reveal and not UI.Settings.ReducedMotion then
		local step = UI.Motion.Reveal / (g.pips + 2)
		for _, p in ipairs(pips) do
			if p:IsA("ImageLabel") then p.ImageTransparency = 1 else p.BackgroundTransparency = 1 end
		end
		if label then label.TextTransparency = 1 end
		task.spawn(function()
			for _, p in ipairs(pips) do
				task.wait(step)
				if p:IsA("ImageLabel") then p.ImageTransparency = 0 else p.BackgroundTransparency = 0 end
			end
			task.wait(step)
			if label then UI.tween(label, UI.Motion.Panel, { TextTransparency = 0 }) end
			if key == "mythic" then
				-- Mythic alone: a single gilt sweep across the wedges
				local sweep = UI.new("Frame", {
					Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = UI.Color.Gold, BackgroundTransparency = 0.3,
					BorderSizePixel = 0, ZIndex = 4, Parent = pips[1].Parent,
				})
				local t = UI.tween(sweep, UI.Motion.Reveal, { Position = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1 })
				t.Completed:Once(function() sweep:Destroy() end)
			end
		end)
	end
	return apply(row, props), g
end

-- The border of a slot by grade: plain for Poor and Common, the grade's
-- colour from Fine upward, so better things stand out.
function UI.gradeBorder(word)
	local key = UI.gradeKey(word)
	if key == "poor" or key == "common" then return UI.Color.Rule end
	return UI.Grade[key].color
end

---------------------------------------------------------------------------
-- Tooltip: the at-a-glance box. A surface sheet with a 2px wine top rule
-- (never recoloured by grade), following the cursor or sitting beside the
-- selected slot.
-- lines = { caption= (eyebrow: kind and material), title=, grade=, body=,
--           stats={ {label, value, delta?} }, req=, reqUnmet=, lore=, hint= }
---------------------------------------------------------------------------
local tipRoot, tip, tipBody
local function buildTip()
	tipRoot = UI.screen("ElysiumTooltip", 100)
	tip = UI.panel({
		Name = "Tooltip",
		Size = UDim2.fromOffset(280, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		ZIndex = 50,
		Parent = tipRoot,
	})
	UI.topRule(tip)
	tipBody = UI.new("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = tip,
	})
	UI.padding(tipBody, 12, 14)
	UI.list(tipBody, 4)
end
local tipAnchor
function UI.showTooltip(lines, anchor)
	if not tip then buildTip() end
	for _, c in ipairs(tipBody:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local order = 0
	local function add(inst)
		order += 1
		inst.LayoutOrder = order
		inst.Parent = tipBody
		return inst
	end
	if lines.caption then add(UI.text("Eyebrow", lines.caption)) end
	add(UI.text("CardTitle", lines.title or "", { TextSize = 17, Size = UDim2.new(1, 0, 0, 24) }))
	if lines.grade then add(UI.grade(lines.grade)) end
	add(UI.divider({ Size = UDim2.new(1, 0, 0, 7) }))
	if lines.body then
		add(UI.text("Small", lines.body, {
			TextWrapped = true,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			TextYAlignment = Enum.TextYAlignment.Top,
			LineHeight = 1.15,
		}))
	end
	for _, s in ipairs(lines.stats or {}) do
		local row = add(UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18) }))
		UI.text("HudLabel", s[1], { Size = UDim2.fromScale(0.5, 1), Parent = row })
		local value = tostring(s[2])
		-- a comparison is a signed number; the colour only agrees with the sign
		local d = s[3]
		if type(d) == "number" and d ~= 0 then
			local col = d > 0 and UI.Color.Verdigris or UI.Color.Alarm
			value = value .. string.format('  <font color="#%s">%s%s</font>', col:ToHex(), d > 0 and "+" or "\u{2212}", tostring(math.abs(d)))
		end
		UI.text("HudValue", value, {
			Size = UDim2.fromScale(0.5, 1),
			Position = UDim2.fromScale(0.5, 0),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextSize = 13,
			Parent = row,
		})
	end
	if lines.req then
		add(UI.text("Small", lines.req, { TextColor3 = lines.reqUnmet and UI.Color.Alarm or UI.Color.InkSoft, Size = UDim2.new(1, 0, 0, 20) }))
	end
	if lines.lore then
		add(UI.text("Document", lines.lore, {
			TextSize = 16,
			TextColor3 = UI.Color.InkSoft,
			TextWrapped = true,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			TextYAlignment = Enum.TextYAlignment.Top,
		}))
	end
	if lines.hint then
		add(UI.text("Flag", lines.hint, { Size = UDim2.new(1, 0, 0, 18) }))
	end
	tip.Visible = true
	tipAnchor = anchor
	UI.moveTooltip()
end
function UI.moveTooltip()
	if not (tip and tip.Visible) then return end
	local m = UserInputService:GetMouseLocation()
	if tipAnchor and tipAnchor.Parent then
		-- gamepad / touch: beside the slot, never over it
		m = tipAnchor.AbsolutePosition + Vector2.new(tipAnchor.AbsoluteSize.X - 10, -10)
	end
	local s = tipRoot.Parent:FindFirstChildOfClass("UIScale") or tipRoot:FindFirstChildOfClass("UIScale")
	local k = s and s.Scale or 1
	local view = workspace.CurrentCamera.ViewportSize
	local x, y = m.X / k + 18, m.Y / k + 18
	local w, h = tip.AbsoluteSize.X / k, tip.AbsoluteSize.Y / k
	if x + w > view.X / k - 8 then x = m.X / k - w - 18 end
	if y + h > view.Y / k - 8 then y = view.Y / k - h - 8 end
	tip.Position = UDim2.fromOffset(x, y)
end
function UI.hideTooltip()
	if tip then tip.Visible = false end
	tipAnchor = nil
end
UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement and not tipAnchor then UI.moveTooltip() end
end)

---------------------------------------------------------------------------
-- Toasts: the right edge, newest at the top, three at most; a fourth waits.
-- Each enters from the right, holds four seconds and leaves.
--   UI.toast(key, title, detail, kind)   kind: nil | "warn" | "hope"
-- key is one or two words saying what kind of news it is ("Recipe",
-- "Crafting"); the title names the thing. No exclamation marks.
-- "hope" is for a level gained, a Mythic item and the full moon, nothing else.
---------------------------------------------------------------------------
local toastRoot, toastStack
local toastQueue, toastLive, toastSerial = {}, 0, 0
local showToast
local function nextToast()
	if toastLive >= 3 or #toastQueue == 0 then return end
	showToast(table.remove(toastQueue, 1))
end
function showToast(t)
	if not toastRoot then
		toastRoot = UI.screen("ElysiumToasts", 60)
		toastStack = UI.new("Frame", {
			Name = "Toasts",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -UI.Size.HudMargin, 0, 150),
			Size = UDim2.fromOffset(300, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = toastRoot,
		})
		UI.list(toastStack, 8)
	end
	toastLive += 1
	toastSerial += 1
	local C = UI.Color
	local accent = (t.kind == "warn" and C.Alarm) or (t.kind == "hope" and C.Gold) or C.Wine
	local holder = UI.new("Frame", {
		Name = "Toast",
		LayoutOrder = -toastSerial, -- newest at the top
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ClipsDescendants = false,
		Parent = toastStack,
	})
	local card = UI.panel({
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UDim2.fromOffset(8, 0),
		Parent = holder,
	}, { plate = true })
	UI.topRule(card, accent)
	local body = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = card })
	UI.padding(body, 10, 12)
	UI.list(body, 2)
	UI.text("HudLabel", t.key or "Notice", { LayoutOrder = 1, Parent = body })
	UI.text("CardTitle", t.title or "", {
		LayoutOrder = 2,
		TextColor3 = (t.kind == "warn" and C.Alarm) or C.Ink,
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Parent = body,
	})
	if t.detail and t.detail ~= "" then
		UI.text("Small", t.detail, {
			LayoutOrder = 3,
			TextWrapped = true,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			Parent = body,
		})
	end
	UI.tween(card, UI.Motion.Panel, { Position = UDim2.fromOffset(0, 0) })
	task.delay(t.seconds or 4, function()
		UI.tween(card, UI.Motion.Panel, { Position = UDim2.fromOffset(8, 0) })
		task.wait(UI.dur(UI.Motion.Panel))
		holder:Destroy()
		toastLive -= 1
		nextToast()
	end)
end
function UI.toast(key, title, detail, kind, seconds)
	table.insert(toastQueue, { key = key, title = title, detail = detail, kind = kind, seconds = seconds })
	nextToast()
end

---------------------------------------------------------------------------
-- Docking a menu: a panel sits against the left or right edge and slides
-- 8px from it; the character and the world stay visible beside it. The
-- world is never blurred or dimmed behind a menu.
---------------------------------------------------------------------------
function UI.dock(panel, side, width, height)
	local m = UI.Size.HudMargin
	local right = side == "right"
	panel.AnchorPoint = Vector2.new(right and 1 or 0, 0.5)
	if width and height then panel.Size = UDim2.fromOffset(width, height) end
	local shown = UDim2.new(right and 1 or 0, right and -m or m, 0.5, 0)
	local hidden = UDim2.new(right and 1 or 0, right and -(m - 8) or (m - 8), 0.5, 0)
	panel.Position = hidden
	local dock = {}
	function dock.show()
		panel.Position = hidden
		panel.Visible = true
		UI.tween(panel, UI.Motion.Panel, { Position = shown })
	end
	function dock.hide()
		UI.tween(panel, UI.Motion.Panel, { Position = hidden })
		task.delay(UI.dur(UI.Motion.Panel), function()
			if panel.Position == hidden then panel.Visible = false end
		end)
	end
	return dock
end

---------------------------------------------------------------------------
-- Item thumbnails. There is no icon set: an item is shown by a render of the
-- item itself, in a ViewportFrame, lit from the upper left, on the slot's
-- well. Weapons use their model; everything else gets a small model built
-- here from parts until real art replaces it.
---------------------------------------------------------------------------
local function mk(m, size, cf, color, material, shape, extra)
	local p = Instance.new(shape == "Wedge" and "WedgePart" or "Part")
	if shape == "Ball" then p.Shape = Enum.PartType.Ball end
	if shape == "Cylinder" then p.Shape = Enum.PartType.Cylinder end
	p.Anchored = true
	p.CanCollide = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in pairs(extra or {}) do p[k] = v end
	p.Parent = m
	return p
end
local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local METAL, CLOTH, WOODM, STONE, GLASS = Enum.Material.Metal, Enum.Material.Fabric, Enum.Material.Wood, Enum.Material.Slate, Enum.Material.Glass
local LEATHER = hex("#5B4636")
local TIMBER = hex("#6E6257")
local IRON = hex("#6B6762")
local function band(m, radius, thick, cf, color, material, n)
	n = n or 12
	for i = 1, n do
		local a = (i / n) * math.pi * 2
		mk(m, V3(thick, thick, radius * 2 * math.sin(math.pi / n) + 0.03), cf * ANG(0, a, 0) * CF(radius, 0, 0), color, material)
	end
end

local SHAPE = {}
function SHAPE.coin(m, c)
	mk(m, V3(0.12, 1.2, 1.2), CF(0, 0, 0) * ANG(0, 0, rad(90)), c, METAL, "Cylinder")
	mk(m, V3(0.12, 1.2, 1.2), CF(0.5, 0.12, 0.3) * ANG(0, 0, rad(90)), c:Lerp(Color3.new(0, 0, 0), 0.12), METAL, "Cylinder")
	mk(m, V3(0.12, 1.2, 1.2), CF(-0.3, 0.24, -0.2) * ANG(0, 0, rad(90)), c, METAL, "Cylinder")
end
function SHAPE.flask(m, c)
	mk(m, V3(1.1, 1.1, 1.1), CF(0, 0, 0), c, GLASS, "Ball", { Transparency = 0.15 })
	mk(m, V3(0.7, 0.36, 0.36), CF(0, 0.75, 0) * ANG(0, 0, rad(90)), c, GLASS, "Cylinder", { Transparency = 0.15 })
	mk(m, V3(0.22, 0.4, 0.4), CF(0, 1.15, 0) * ANG(0, 0, rad(90)), TIMBER, WOODM, "Cylinder")
end
function SHAPE.roll(m, c)
	mk(m, V3(1.2, 0.8, 0.8), CF(0, 0, 0), c, CLOTH, "Cylinder")
	mk(m, V3(1.22, 0.3, 0.3), CF(0, 0, 0), c:Lerp(Color3.new(0, 0, 0), 0.25), CLOTH, "Cylinder")
	mk(m, V3(0.5, 0.05, 0.6), CF(0.2, -0.38, 0.5) * ANG(rad(-15), 0, 0), c, CLOTH)
end
function SHAPE.scroll(m, c)
	mk(m, V3(1.5, 0.5, 0.5), CF(0, 0, 0), UI.Vellum.Surface, CLOTH, "Cylinder")
	mk(m, V3(0.16, 0.56, 0.56), CF(0, 0, 0), c or UI.Color.Wax, Enum.Material.SmoothPlastic, "Cylinder")
end
function SHAPE.bag(m, c)
	mk(m, V3(1.3, 1.1, 0.9), CF(0, 0, 0), c, CLOTH)
	mk(m, V3(1.1, 0.4, 0.75), CF(0, 0.7, 0), c:Lerp(Color3.new(0, 0, 0), 0.15), CLOTH)
	mk(m, V3(0.9, 0.1, 0.1), CF(0, 0.55, 0.46), LEATHER, Enum.Material.Leather)
	mk(m, V3(0.16, 0.16, 0.06), CF(0, 0.25, 0.47), IRON, METAL)
end
function SHAPE.ring(m, c, def)
	band(m, 0.55, 0.14, ANG(rad(90), 0, 0), c, METAL)
	local gem = def and def.look and def.look.gem
	if gem then mk(m, V3(0.3, 0.3, 0.3), CF(0, 0.62, 0) * ANG(rad(45), 0, rad(45)), gem, GLASS) end
end
function SHAPE.pendant(m, c, def)
	band(m, 0.6, 0.05, CF(0, 0.45, 0) * ANG(rad(90), 0, 0), IRON, METAL, 14)
	mk(m, V3(0.36, 0.36, 0.14), CF(0, -0.3, 0) * ANG(0, 0, rad(45)), (def and def.look and def.look.gem) or c, GLASS)
	mk(m, V3(0.5, 0.5, 0.08), CF(0, -0.3, -0.06) * ANG(0, 0, rad(45)), IRON, METAL)
end
function SHAPE.charm(m, c)
	mk(m, V3(0.04, 0.8, 0.04), CF(0, 0.5, 0), LEATHER, Enum.Material.Leather)
	mk(m, V3(0.9, 0.26, 0.26), CF(0, -0.3, 0) * ANG(0, 0, rad(78)), c, Enum.Material.SmoothPlastic, "Cylinder")
end
function SHAPE.cloak(m, c, def)
	mk(m, V3(1.2, 1.6, 0.12), CF(0, -0.1, 0) * ANG(rad(6), 0, 0), c, CLOTH)
	mk(m, V3(1.5, 0.3, 0.5), CF(0, 0.8, 0.05), c:Lerp(Color3.new(0, 0, 0), 0.12), CLOTH)
	mk(m, V3(0.18, 0.18, 0.08), CF(0, 0.8, 0.32), (def and def.look and def.look.trim) or IRON, METAL)
end
function SHAPE.loaf(m, c)
	mk(m, V3(1.5, 0.8, 0.8), CF(0, 0, 0), c, Enum.Material.Sand, "Cylinder")
	for i = -1, 1 do
		mk(m, V3(0.08, 0.1, 0.6), CF(i * 0.35, 0.38, 0) * ANG(0, rad(25), 0), c:Lerp(Color3.new(0, 0, 0), 0.3), Enum.Material.Sand)
	end
end
function SHAPE.bar(m, c)
	mk(m, V3(1.8, 0.45, 0.8), CF(0, 0, 0), c, METAL)
	mk(m, V3(1.5, 0.15, 0.55), CF(0, 0.3, 0), c:Lerp(Color3.new(1, 1, 1), 0.08), METAL)
end
function SHAPE.ore(m, c)
	local rock = hex("#3A342F")
	mk(m, V3(1.2, 0.9, 1), CF(0, 0, 0) * ANG(rad(12), rad(20), rad(8)), rock, STONE)
	mk(m, V3(0.7, 0.6, 0.7), CF(0.5, 0.3, 0.2) * ANG(rad(30), rad(10), rad(40)), rock, STONE)
	mk(m, V3(0.4, 0.3, 0.4), CF(-0.25, 0.42, 0.3) * ANG(rad(20), rad(40), 0), c, METAL)
	mk(m, V3(0.3, 0.25, 0.3), CF(0.45, 0.1, 0.55) * ANG(rad(50), 0, rad(20)), c, METAL)
end
function SHAPE.gem(m, c)
	mk(m, V3(0.8, 0.8, 0.8), CF(0, 0, 0) * ANG(rad(45), rad(35), 0), c, GLASS, nil, { Transparency = 0.1, Reflectance = 0.2 })
	mk(m, V3(0.56, 0.56, 0.56), CF(0, 0, 0) * ANG(0, rad(45), rad(45)), c, GLASS, nil, { Transparency = 0.1, Reflectance = 0.2 })
end
function SHAPE.core(m, c)
	mk(m, V3(1, 1, 1), CF(0, 0, 0), c, GLASS, "Ball", { Transparency = 0.1 })
	band(m, 0.62, 0.08, ANG(rad(70), 0, rad(15)), IRON, METAL)
end
function SHAPE.hide(m, c)
	mk(m, V3(1.6, 0.08, 1.2), CF(0, 0, 0), c, Enum.Material.Leather)
	for _, s in ipairs({ { -0.8, -0.6 }, { 0.8, -0.6 }, { -0.8, 0.6 }, { 0.8, 0.6 } }) do
		mk(m, V3(0.5, 0.08, 0.3), CF(s[1], 0, s[2]) * ANG(0, rad(s[1] * s[2] > 0 and 35 or -35), 0), c, Enum.Material.Leather)
	end
end
function SHAPE.meat(m, c)
	mk(m, V3(1.1, 0.7, 0.8), CF(0, 0, 0) * ANG(0, 0, rad(10)), c, Enum.Material.SmoothPlastic)
	mk(m, V3(0.9, 0.2, 0.2), CF(0.85, 0.1, 0) , UI.Vellum.Surface2, Enum.Material.SmoothPlastic, "Cylinder")
end
function SHAPE.bone(m, c)
	mk(m, V3(1.5, 0.2, 0.2), CF(0, 0, 0), c, Enum.Material.SmoothPlastic, "Cylinder")
	for _, x in ipairs({ -0.75, 0.75 }) do
		mk(m, V3(0.3, 0.3, 0.3), CF(x, 0.1, 0), c, Enum.Material.SmoothPlastic, "Ball")
		mk(m, V3(0.3, 0.3, 0.3), CF(x, -0.1, 0), c, Enum.Material.SmoothPlastic, "Ball")
	end
end
function SHAPE.horn(m, c)
	for i = 0, 4 do
		local t = i / 4
		mk(m, V3(0.42, 0.46 - t * 0.32, 0.46 - t * 0.32), CF(-0.6 + t * 1.2, t * t * 0.7, 0) * ANG(0, 0, rad(t * 55)), c, Enum.Material.SmoothPlastic, "Cylinder")
	end
end
function SHAPE.fang(m, c)
	mk(m, V3(0.36, 1.1, 0.36), CF(0, 0, 0) * ANG(0, 0, rad(180)), c, Enum.Material.SmoothPlastic, "Wedge")
	mk(m, V3(0.36, 0.3, 0.36), CF(0, 0.7, 0), c:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.SmoothPlastic)
end
function SHAPE.feather(m, c)
	mk(m, V3(0.05, 1.7, 0.05), CF(0, 0, 0) * ANG(0, 0, rad(-20)), UI.Vellum.Surface2, Enum.Material.SmoothPlastic)
	mk(m, V3(0.5, 1.2, 0.04), CF(0.1, 0.25, 0) * ANG(0, 0, rad(-20)), c, CLOTH)
end
function SHAPE.sinew(m, c)
	band(m, 0.5, 0.1, ANG(rad(80), 0, 0), c, CLOTH)
	band(m, 0.42, 0.1, CF(0, 0.08, 0) * ANG(rad(96), 0, rad(8)), c:Lerp(Color3.new(0, 0, 0), 0.15), CLOTH)
end
function SHAPE.strap(m, c)
	mk(m, V3(1.7, 0.08, 0.32), CF(0, 0, 0) * ANG(0, rad(15), 0), c, Enum.Material.Leather)
	mk(m, V3(0.26, 0.1, 0.4), CF(0.75, 0.01, -0.2) * ANG(0, rad(15), 0), IRON, METAL)
end
function SHAPE.arrowheads(m, c)
	for i = -1, 1 do
		mk(m, V3(0.1, 0.7, 0.4), CF(i * 0.5, 0.1, 0) * ANG(0, rad(90), 0), c, METAL, "Wedge")
		mk(m, V3(0.1, 0.7, 0.4), CF(i * 0.5, 0.1, 0) * ANG(0, rad(-90), 0), c, METAL, "Wedge")
		mk(m, V3(0.4, 0.14, 0.14), CF(i * 0.5, -0.4, 0) * ANG(0, 0, rad(90)), c, METAL, "Cylinder")
	end
end
local function hafted(m, c, head)
	mk(m, V3(0.16, 2, 0.16), CF(0, 0, 0), TIMBER, WOODM)
	head(CF(0, 0.85, 0))
end
function SHAPE.pick(m, c)
	hafted(m, c, function(cf)
		mk(m, V3(1.5, 0.2, 0.2), cf, c, METAL)
		mk(m, V3(0.2, 0.36, 0.2), cf * CF(0.82, -0.08, 0) * ANG(0, 0, rad(-25)), c, METAL)
		mk(m, V3(0.2, 0.36, 0.2), cf * CF(-0.82, -0.08, 0) * ANG(0, 0, rad(25)), c, METAL)
	end)
end
function SHAPE.hatchet(m, c)
	hafted(m, c, function(cf)
		mk(m, V3(0.6, 0.5, 0.14), cf * CF(0.3, 0, 0), c, METAL)
		mk(m, V3(0.14, 0.7, 0.14), cf * CF(0.62, 0, 0), c:Lerp(Color3.new(1, 1, 1), 0.15), METAL)
	end)
end
function SHAPE.hammer(m, c)
	hafted(m, c, function(cf) mk(m, V3(0.9, 0.46, 0.46), cf, c, METAL) end)
end
function SHAPE.mace(m, c)
	hafted(m, c, function(cf)
		mk(m, V3(0.6, 0.6, 0.6), cf, c, METAL, "Ball")
		for i = 0, 3 do mk(m, V3(0.16, 0.16, 0.9), cf * ANG(0, rad(i * 45), 0), c, METAL) end
	end)
end
function SHAPE.knife(m, c)
	mk(m, V3(0.16, 0.6, 0.12), CF(0, -0.6, 0), LEATHER, Enum.Material.Leather)
	mk(m, V3(0.4, 0.08, 0.16), CF(0, -0.28, 0), IRON, METAL)
	mk(m, V3(0.2, 1, 0.05), CF(0, 0.26, 0), c, METAL)
end
function SHAPE.fist(m, c)
	mk(m, V3(0.8, 0.7, 0.5), CF(0, 0.1, 0), c, CLOTH)
	mk(m, V3(0.6, 0.5, 0.45), CF(0, -0.5, 0), c:Lerp(Color3.new(0, 0, 0), 0.2), CLOTH)
	mk(m, V3(0.84, 0.16, 0.54), CF(0, 0.3, 0), c:Lerp(Color3.new(1, 1, 1), 0.15), CLOTH)
end
function SHAPE.blade(m, c)
	mk(m, V3(0.16, 0.5, 0.12), CF(0, -1, 0), LEATHER, Enum.Material.Leather)
	mk(m, V3(0.6, 0.1, 0.16), CF(0, -0.7, 0), IRON, METAL)
	mk(m, V3(0.22, 2, 0.05), CF(0, 0.35, 0), c, METAL)
end
local function trimOf(def, c)
	return (def and def.look and def.look.trim) or c:Lerp(Color3.new(0, 0, 0), 0.25)
end
local function armourMat(def)
	local s = def and def.look and def.look.style
	return (s == "plate" or s == "mail") and METAL or (s == "leather" and Enum.Material.Leather or CLOTH)
end
function SHAPE.armor_helmet(m, c, def)
	mk(m, V3(1.1, 1.1, 1.1), CF(0, 0.1, 0), c, armourMat(def), "Ball")
	mk(m, V3(1.16, 0.5, 1.16), CF(0, -0.3, 0), c, armourMat(def))
	mk(m, V3(1.2, 0.12, 1.2), CF(0, -0.05, 0), trimOf(def, c), armourMat(def))
	mk(m, V3(0.7, 0.1, 0.1), CF(0, -0.22, 0.56), UI.Color.Abyss, Enum.Material.SmoothPlastic)
end
function SHAPE.armor_chest(m, c, def)
	mk(m, V3(1.3, 1.4, 0.7), CF(0, 0, 0), c, armourMat(def))
	mk(m, V3(0.6, 0.5, 0.8), CF(-0.9, 0.5, 0), c, armourMat(def))
	mk(m, V3(0.6, 0.5, 0.8), CF(0.9, 0.5, 0), c, armourMat(def))
	mk(m, V3(1.34, 0.16, 0.74), CF(0, -0.62, 0), trimOf(def, c), armourMat(def))
end
function SHAPE.armor_underarmor(m, c, def)
	mk(m, V3(1.2, 1.5, 0.5), CF(0, 0, 0), c, CLOTH)
	mk(m, V3(0.4, 1.1, 0.4), CF(-0.85, 0.2, 0) * ANG(0, 0, rad(-14)), c, CLOTH)
	mk(m, V3(0.4, 1.1, 0.4), CF(0.85, 0.2, 0) * ANG(0, 0, rad(14)), c, CLOTH)
end
function SHAPE.armor_belt(m, c, def)
	band(m, 0.75, 0.2, ANG(rad(78), 0, 0), c, Enum.Material.Leather, 14)
	mk(m, V3(0.36, 0.34, 0.1), CF(0, -0.15, 0.76), trimOf(def, IRON), METAL)
end
function SHAPE.armor_gloves(m, c, def)
	for _, x in ipairs({ -0.5, 0.5 }) do
		mk(m, V3(0.6, 0.7, 0.3), CF(x, 0.2, 0), c, armourMat(def))
		mk(m, V3(0.66, 0.5, 0.36), CF(x, -0.45, 0), trimOf(def, c), armourMat(def))
		mk(m, V3(0.18, 0.4, 0.26), CF(x - 0.42 * (x < 0 and 1 or -1), 0.05, 0) * ANG(0, 0, rad(x < 0 and 25 or -25)), c, armourMat(def))
	end
end
function SHAPE.armor_pants(m, c, def)
	mk(m, V3(1.2, 0.5, 0.6), CF(0, 0.7, 0), c, armourMat(def))
	mk(m, V3(0.54, 1.4, 0.56), CF(-0.33, -0.2, 0), c, armourMat(def))
	mk(m, V3(0.54, 1.4, 0.56), CF(0.33, -0.2, 0), c, armourMat(def))
	mk(m, V3(1.24, 0.14, 0.64), CF(0, 0.9, 0), trimOf(def, c), Enum.Material.Leather)
end
function SHAPE.armor_boots(m, c, def)
	for _, x in ipairs({ -0.45, 0.45 }) do
		mk(m, V3(0.5, 1, 0.5), CF(x, 0.1, -0.15), c, armourMat(def))
		mk(m, V3(0.52, 0.36, 0.95), CF(x, -0.42, 0.08), c, armourMat(def))
		mk(m, V3(0.56, 0.14, 0.56), CF(x, 0.55, -0.15), trimOf(def, c), armourMat(def))
	end
end
SHAPE.amulet = SHAPE.pendant
SHAPE.bandage = SHAPE.roll

-- how each shape is turned to the camera: { pitch, yaw, roll } in degrees
local POSE = {
	coin = { 60, 20, 0 }, hide = { 55, 20, 0 }, bar = { 25, 35, 0 }, ore = { 20, 30, 0 }, strap = { 55, 0, 0 },
	pick = { 0, 20, -40 }, hatchet = { 0, 20, -40 }, hammer = { 0, 20, -40 }, mace = { 0, 20, -40 },
	knife = { 0, 20, -45 }, blade = { 0, 20, -45 }, feather = { 0, 0, -20 }, bone = { 0, 0, -30 },
	armor_helmet = { 10, 30, 0 }, armor_chest = { 8, 25, 0 }, armor_boots = { 10, 40, 0 }, armor_gloves = { 5, 20, 0 },
	armor_pants = { 5, 25, 0 }, armor_underarmor = { 5, 25, 0 }, armor_belt = { 0, 0, 0 }, bag = { 10, 30, 0 },
	loaf = { 25, 30, 0 }, roll = { 20, 35, 0 }, scroll = { 15, 30, 0 }, meat = { 20, 30, 0 }, arrowheads = { 10, 25, 0 },
}

-- A Model of the item, or nil when nothing can be shown. Each item's model is
-- built once and cloned for every slot that shows it.
local modelCache = setmetatable({}, { __mode = "k" })
local buildItemModel
function UI.itemModel(def)
	local template = modelCache[def]
	if not template then
		template = buildItemModel(def)
		modelCache[def] = template
	end
	return template and template:Clone()
end
function buildItemModel(def)
	local RS = game:GetService("ReplicatedStorage")
	-- [ItemModels] the sculpted mesh first; the drawn shapes below remain the fallback
	local meshModule = RS:FindFirstChild("ItemModels")
	local okMesh, mesh = pcall(function() return meshModule and require(meshModule).build(def) end)
	if okMesh and mesh then
		local held = def.kind == "weapon" or def.model
		mesh:PivotTo(held and (ANG(0, 0, rad(-45)) * ANG(0, rad(def.iconYaw or 70), 0)) or ANG(rad(12), rad(28), 0))
		return mesh
	end
	local weapons = RS:FindFirstChild("Weapons")
	local source = def.model and weapons and weapons:FindFirstChild(def.model)
	if source then
		local clone = source:Clone()
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				if d.Name == "Grip" then d.Transparency = 1 end
			elseif d:IsA("Script") or d:IsA("LocalScript") then
				d:Destroy()
			end
		end
		-- lay the weapon diagonally, blade up and to the right
		clone:PivotTo(ANG(0, 0, rad(-45)) * ANG(0, rad(def.iconYaw or 70), 0))
		return clone
	end
	local shape = def.icon
	if def.model and not shape then shape = "blade" end
	local build = shape and SHAPE[shape]
	if not build then
		-- unknown kind: by what the item is, never a letter or a symbol
		local kind = def.kind
		build = (kind == "weapon" and SHAPE.blade) or (kind == "consumable" and SHAPE.flask)
			or (kind == "bag" and SHAPE.bag) or SHAPE.ore
		shape = (kind == "weapon" and "blade") or nil
	end
	local m = Instance.new("Model")
	build(m, def.iconColor or IRON, def)
	local pose = POSE[shape or ""] or { 12, 28, 0 }
	local pivot = m:GetBoundingBox()
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") then
			p.CFrame = ANG(rad(pose[1]), rad(pose[2]), rad(pose[3])) * pivot:ToObjectSpace(p.CFrame)
		end
	end
	return m
end

function UI.itemIcon(def, parent)
	local holder = UI.new("Frame", {
		Name = "Icon",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = parent,
	})
	local model = UI.itemModel(def)
	if not model then return holder end
	local vp = UI.new("ViewportFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		-- warm and dark, lit from the upper left, the colour of old paper
		Ambient = Color3.fromRGB(120, 112, 102),
		LightColor = Color3.fromRGB(255, 243, 224),
		LightDirection = Vector3.new(1, -1, -1),
		Parent = holder,
	})
	model.Parent = vp
	local cf, size = model:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 20
	local extent = math.max(size.X, size.Y) * 0.5
	local dist = extent / math.tan(rad(10)) * (def.model and 0.92 or 1.2) + size.Z * 0.5
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, 0, dist), cf.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam
	return holder
end

return UI
end
MODS["QualityConfig"] = function()
-- Purpose: data for QualityService and its consumers (no logic).
-- Dependencies: none.  Public: the table below.
return {
	Levels = { [0] = "Lowest", [1] = "Low", [2] = "Medium", [3] = "High" },
	DefaultPhone = 1,   -- touch-only devices
	DefaultOther = 3,   -- PC, console
	-- Materials: at or below this level, MaterialService.Elysium variants are swapped for their
	-- MaterialService.ElysiumLow "<name>Lo" twins (512 px colour + normal, no roughness map).
	MaterialLowAtOrBelow = 1,
	-- base materials overridden map-wide: { material, high variant name }
	MaterialOverrides = {
		{ Enum.Material.ClayRoofTiles, "ElyRoofTiles" },
		{ Enum.Material.Cobblestone, "ElyCobbles" },
		{ Enum.Material.Grass, "ElyGrass" },
		{ Enum.Material.Ground, "ElyDirt" },
		{ Enum.Material.Limestone, "ElyStone" },
		{ Enum.Material.Plaster, "ElyPlaster" },
		{ Enum.Material.Rock, "ElyRock" },
		{ Enum.Material.RoofShingles, "ElyShingles" },
		{ Enum.Material.Sand, "ElySand" },
		{ Enum.Material.Snow, "ElySnow" },
		{ Enum.Material.WoodPlanks, "ElyPlanks" },
	},
	-- variants set part by part (swapped on each part this client has streamed in)
	MaterialPerPart = {
		ElyAsh = true,
		ElyBark = true,
		ElyBasalt = true,
		ElyCopper = true,
		ElyCrops = true,
		ElyGilded = true,
		ElyStoneDark = true,
		ElyStonePale = true,
		ElyThatch = true,
		ElyTurf = true,
	},
}
end
MODS["QualityService"] = function()
--!strict
-- Purpose: the one quality level (0 lowest .. 3 high) every visual effect on this client scales by.
-- Dependencies: QualityConfig.  Public: GetLevel(), SetLevel(n), OnChanged(fn) -> RBXScriptConnection, Changed (signal).
-- Mirrored to Players.LocalPlayer attribute "Quality" so UI and scripts that cannot require can still read it.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local Config = require(script.Parent:WaitForChild("QualityConfig"))

local QualityService = {}
local changed = Instance.new("BindableEvent")
QualityService.Changed = changed.Event
local level: number

local function defaultLevel(): number
	if UIS.TouchEnabled and not UIS.KeyboardEnabled and not UIS.GamepadEnabled then return Config.DefaultPhone end
	return Config.DefaultOther
end

function QualityService.GetLevel(): number
	return level
end

function QualityService.SetLevel(n: number)
	n = math.clamp(math.floor(n), 0, 3)
	if n == level then return end
	level = n
	local player = Players.LocalPlayer
	if player then player:SetAttribute("Quality", n) end
	changed:Fire(n)
end

function QualityService.OnChanged(fn: (number) -> ()): RBXScriptConnection
	return changed.Event:Connect(fn)
end

level = defaultLevel()
local player = Players.LocalPlayer
if player then
	local saved = player:GetAttribute("Quality")
	if typeof(saved) == "number" then level = math.clamp(saved, 0, 3) end
	player:SetAttribute("Quality", level)
	-- a Settings menu or another script may set the attribute directly
	player:GetAttributeChangedSignal("Quality"):Connect(function()
		local v = player:GetAttribute("Quality")
		if typeof(v) == "number" then QualityService.SetLevel(v) end
	end)
end
return QualityService
end
MODS["BodyData"] = function()
-- Elysium: Ringbearers — body regions and body upgrades (shared)
-- Put this ModuleScript in ReplicatedStorage, named "BodyData".
--
-- The Body tab of the equipment menu shows the character in X-ray and lets
-- the player pick a region. Each region has upgrade slots: places where a
-- body modification (a graft, a rune, a fey bargain, a prosthetic...) can
-- be installed later. The upgrades themselves come later; this file is the
-- data structure they plug into.
--
-- Saved per character as  body = { [regionId] = { [slotId] = { id =, rank = } } }
-- (empty slots are left out). EquipmentService validates every install
-- against this file, so adding an upgrade is: add an entry to Upgrades,
-- then call ServerStorage.InstallBodyUpgrade:Invoke(player, region, slot, id).
--
-- Upgrade fields:
--   name, desc, rarity          as items
--   regions = { "Head", ... }   where it can go (any slot of a matching kind)
--   kind                        must match the slot's kind
--   stats = { Stat = n }        per rank, same stat ids as EquipmentData.Stats
--   maxRank                     ranks it can be raised to (default 1)
--   requires = { Race = {...} } optional: only these peoples
--   tint                        colour the region glows in the X-ray view
--   enabled = false             listed but not installable yet

local function hex(s) return Color3.fromHex(s) end

local B = {}

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
B.CFG = {
	XrayBody = { color = hex("#7fa7c8"), transparency = 0.72 },
	XrayBone = { color = hex("#efe6d4"), transparency = 0.05 },
	XrayJoint = { color = hex("#c9a14a"), transparency = 0.1 },
	Hover = hex("#e6c46e"),
	Selected = hex("#c9a14a"),
	Installed = hex("#7c9c84"),
}

-- Slot kinds: what sort of upgrade fits (names shown in the menu).
B.SlotKinds = {
	Graft = { name = "Graft", desc = "Flesh and bone, changed or replaced." },
	Rune = { name = "Rune", desc = "A mark cut or burned into the body." },
	Sense = { name = "Sense", desc = "Sight, hearing, and what lies past them." },
	Core = { name = "Core", desc = "The heart, the breath, and the ring's hold on you." },
}

---------------------------------------------------------------------------
-- Regions, in menu order. parts = R15 parts that belong to the region (the
-- X-ray view highlights them); the Eyes region uses the drawn eye parts.
---------------------------------------------------------------------------
B.Regions = {
	{ id = "Head", name = "Head", parts = { "Head" },
		desc = "Skull and mind.",
		slots = { { id = "Crown", kind = "Rune" }, { id = "Mind", kind = "Graft" } } },
	{ id = "Eyes", name = "Eyes", parts = { "EyeL", "EyeR" },
		desc = "What you see, and what sees you back.",
		slots = { { id = "Sight", kind = "Sense" } } },
	{ id = "Torso", name = "Torso", parts = { "UpperTorso" },
		desc = "Ribs, lungs and the ring-mark over the heart.",
		slots = { { id = "Chest", kind = "Graft" }, { id = "Back", kind = "Rune" } } },
	{ id = "Core", name = "Core", parts = { "LowerTorso" },
		desc = "Gut and spine: where a body keeps its balance.",
		slots = { { id = "Heart", kind = "Core" }, { id = "Spine", kind = "Graft" } } },
	{ id = "LeftArm", name = "Left arm", parts = { "LeftUpperArm", "LeftLowerArm", "LeftHand" },
		desc = "The off hand.",
		slots = { { id = "Arm", kind = "Graft" }, { id = "Hand", kind = "Rune" } } },
	{ id = "RightArm", name = "Right arm", parts = { "RightUpperArm", "RightLowerArm", "RightHand" },
		desc = "The sword hand, and the ring's.",
		slots = { { id = "Arm", kind = "Graft" }, { id = "Hand", kind = "Rune" } } },
	{ id = "LeftLeg", name = "Left leg", parts = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" },
		desc = "",
		slots = { { id = "Leg", kind = "Graft" } } },
	{ id = "RightLeg", name = "Right leg", parts = { "RightUpperLeg", "RightLowerLeg", "RightFoot" },
		desc = "",
		slots = { { id = "Leg", kind = "Graft" } } },
}
B.RegionById = {}
B.RegionOfPart = {} -- R15 part name -> region id
for _, r in ipairs(B.Regions) do
	B.RegionById[r.id] = r
	r.slotById = {}
	for _, s in ipairs(r.slots) do r.slotById[s.id] = s end
	for _, p in ipairs(r.parts) do B.RegionOfPart[p] = r.id end
end

---------------------------------------------------------------------------
-- Upgrades catalog. Placeholders only (enabled = false): they show the
-- shape of the data and appear greyed out in the menu.
---------------------------------------------------------------------------
B.Upgrades = {
	AshSight = {
		name = "Ash-Sight", rarity = "rare", kind = "Sense", regions = { "Eyes" },
		desc = "Eyes washed in the ash of the old city. See footprints in the dark.",
		stats = { Ward = 2 }, maxRank = 3, tint = hex("#9a8f86"), enabled = false,
	},
	IronMarrow = {
		name = "Iron Marrow", rarity = "uncommon", kind = "Graft", regions = { "LeftLeg", "RightLeg", "LeftArm", "RightArm" },
		desc = "Dwarf smiths can set iron in a bone so it never breaks the same way twice.",
		stats = { Poise = 3 }, maxRank = 2, tint = hex("#9aa0a6"), enabled = false,
	},
	RingwardRune = {
		name = "Ringward Rune", rarity = "legendary", kind = "Core", regions = { "Core" },
		desc = "A rune that holds the ring's cracks together a little longer.",
		stats = { Health = 10 }, maxRank = 1, tint = hex("#c9a14a"), enabled = false,
	},
}
for id, u in pairs(B.Upgrades) do u.id = id end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
function B.newBody()
	return {}
end

-- Can upgrade id go in region/slot for this race? Returns ok, reason.
function B.canInstall(upgradeId, regionId, slotId, race)
	local u = B.Upgrades[upgradeId]
	local r = B.RegionById[regionId]
	local s = r and r.slotById[slotId]
	if not (u and r and s) then return false, "No such upgrade or slot." end
	if u.enabled == false then return false, "Not available yet." end
	if u.kind ~= s.kind then return false, "That does not fit there." end
	if not table.find(u.regions, regionId) then return false, "That does not fit there." end
	if u.requires and u.requires.Race and not table.find(u.requires.Race, race) then
		return false, "Not for your people."
	end
	return true
end

-- Total stats from installed upgrades.
function B.totals(body)
	local t = {}
	for regionId, slots in pairs(body or {}) do
		if B.RegionById[regionId] then
			for _, e in pairs(slots) do
				local u = type(e) == "table" and B.Upgrades[e.id]
				if u and u.stats then
					for k, v in pairs(u.stats) do t[k] = (t[k] or 0) + v * (e.rank or 1) end
				end
			end
		end
	end
	return t
end

-- Clean a saved body table (drops unknown regions, slots and upgrades).
function B.unpack(raw)
	local out = {}
	if type(raw) ~= "table" then return out end
	for _, r in ipairs(B.Regions) do
		local slots = raw[r.id]
		if type(slots) == "table" then
			for _, s in ipairs(r.slots) do
				local e = slots[s.id]
				local u = type(e) == "table" and B.Upgrades[e.id]
				if u then
					out[r.id] = out[r.id] or {}
					out[r.id][s.id] = { id = e.id, rank = math.clamp(tonumber(e.rank) or 1, 1, u.maxRank or 1) }
				end
			end
		end
	end
	return out
end

return B
end
MODS["EquipmentData"] = function()
-- Elysium: Ringbearers — equipment: slots, armor, rings, accessories, sets (shared)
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
	Underarmor = { name = "Underarmour", note = "Worn beneath the chestpiece" },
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
	{ id = "Armor", name = "Armour", fmt = "%d" },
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
		caption = "Underarmour · cloth",
		desc = "A long-sleeved shirt of undyed linen. Everyone starts somewhere.",
		stats = { Resolve = 2 },
		look = { style = "cloth", color = LINEN, trim = LINEN },
	},
	Gambeson = {
		name = "Quilted Gambeson", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 3,
		caption = "Underarmour · padded",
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
			{ pieces = 4, stats = { Armor = 10 }, text = "+10 Armour" },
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
		local worn = equipment and equipment[s.id]
		if worn and worn.dur == 0 then def = nil end -- [Wardrobe] broken underarmour gives nothing until it is repaired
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
		out[s.id] = (e and s.id ~= "Ring1") and { id = e.id, dur = e.dur } or 0 -- [Wardrobe] dur: underarmour wear
	end
	return out
end
function E.unpack(raw)
	if type(raw) ~= "table" then return E.newEquipment() end
	local eq = {}
	for _, s in ipairs(E.Slots) do
		local e = raw[s.id]
		local def = type(e) == "table" and E.Items[e.id]
		eq[s.id] = (def and s.id ~= "Ring1" and E.fits(def, s.id)) and { id = e.id, dur = type(e.dur) == "number" and e.dur or nil } or false -- [Wardrobe]
	end
	return eq
end

return E
end
MODS["ArmorVisuals"] = function()
-- Elysium: Ringbearers — draws worn equipment on a character (shared)
-- Put this ModuleScript in ReplicatedStorage, named "ArmorVisuals".
--
-- The server calls apply() on the real character (so everyone sees your
-- gear); the equipment menu calls it on its preview clone so a change shows
-- the moment you click, before the server answers.
--
-- Every piece is a plain low-poly Part welded to an R15 body part and sized
-- as a fraction of that part, so the same armor fits a Dwarf, a Human and a
-- Werewolf without per-race models. Pieces are massless and take no
-- collision, touch or query, so combat and movement ignore them.

local EQ = require(script.Parent:WaitForChild("EquipmentData"))

local ArmorVisuals = {}

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
ArmorVisuals.CFG = {
	ModelName = "ElysiumArmor",
	-- layering: how much bigger than the body part each layer is
	Under = 1.04, Pants = 1.07, Chest = 1.12, Boots = 1.13, Gloves = 1.14, Belt = 1.2,
	Materials = {
		cloth = Enum.Material.Fabric,
		leather = Enum.Material.Leather,
		mail = Enum.Material.DiamondPlate,
		plate = Enum.Material.Metal,
	},
	TrimMaterial = Enum.Material.Metal,
	RingLight = { Range = 4, Brightness = 0.8 },
	-- which hand each ring slot sits on, and its knuckle (-1..1 across the hand)
	RingPlaces = {
		Ring1 = { hand = "RightHand", x = -0.25 },
		Ring2 = { hand = "LeftHand", x = 0.25 },
		Ring3 = { hand = "LeftHand", x = -0.15 },
		Ring4 = { hand = "RightHand", x = 0.15 },
		Ring5 = { hand = "LeftHand", x = 0.45 },
	},
}
local CFG = ArmorVisuals.CFG

local function materialOf(style)
	return CFG.Materials[style or "cloth"] or Enum.Material.Fabric
end

---------------------------------------------------------------------------
-- Piece builder
---------------------------------------------------------------------------
-- piece(ctx, partName, size (fraction of the part), offset (fraction of
-- the part's size), color, material, rot (CFrame), name)
local function piece(ctx, partName, size, offset, color, material, rot, name)
	local body = ctx.char:FindFirstChild(partName)
	if not (body and body:IsA("BasePart")) then return nil end
	local s = body.Size
	local p = Instance.new("Part")
	p.Name = name or (ctx.slot .. "_" .. partName)
	p.Size = Vector3.new(math.max(0.05, s.X * size.X), math.max(0.05, s.Y * size.Y), math.max(0.05, s.Z * size.Z))
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = ctx.shadows
	p:SetAttribute("ArmorSlot", ctx.slot)
	p:SetAttribute("ArmorStyle", ctx.style)
	p:SetAttribute("BodyPart", partName)
	p.CFrame = body.CFrame * CFrame.new(s.X * offset.X, s.Y * offset.Y, s.Z * offset.Z) * (rot or CFrame.identity)
	local w = Instance.new("WeldConstraint")
	w.Part0 = body
	w.Part1 = p
	w.Parent = p
	p.Parent = ctx.folder
	return p
end

local V = Vector3.new
local function sides(fn)
	fn("Left", -1)
	fn("Right", 1)
end

---------------------------------------------------------------------------
-- One builder per slot type. look = the item's look table.
---------------------------------------------------------------------------
local build = {}

function build.Helmet(ctx, look)
	local m, c, t = materialOf(look.style), look.color, look.trim or look.color
	if look.visor then
		-- closed plate helm: shell, brow band, visor slit, crest
		piece(ctx, "Head", V(1.22, 1.18, 1.22), V(0, 0.05, 0), c, m)
		piece(ctx, "Head", V(1.25, 0.09, 1.25), V(0, 0.22, 0), t, CFG.TrimMaterial)
		piece(ctx, "Head", V(0.75, 0.06, 0.05), V(0, 0.08, -0.62), Color3.fromHex("#0b0908"), Enum.Material.SmoothPlastic)
		piece(ctx, "Head", V(0.08, 0.5, 0.05), V(0, -0.2, -0.62), t, CFG.TrimMaterial)
		if look.crest then
			piece(ctx, "Head", V(0.14, 0.35, 1.0), V(0, 0.75, 0.05), look.crest, Enum.Material.Fabric)
		end
		return
	end
	-- open hood / coif: cap, back and cheeks, face left clear
	piece(ctx, "Head", V(1.2, 0.34, 1.22), V(0, 0.44, 0.02), c, m)
	piece(ctx, "Head", V(1.2, 1.08, 0.4), V(0, 0.02, 0.42), c, m)
	sides(function(_, x)
		piece(ctx, "Head", V(0.16, 0.95, 0.95), V(x * 0.54, 0.02, 0.05), c, m)
	end)
	if look.hood then
		-- a soft point at the back and a trimmed edge round the face
		piece(ctx, "Head", V(0.5, 0.4, 0.4), V(0, 0.42, 0.6), c, m, CFrame.Angles(math.rad(35), 0, 0))
		piece(ctx, "Head", V(1.24, 0.06, 0.08), V(0, 0.28, -0.58), t, materialOf("leather"))
	end
	if look.coif then
		-- mail falls to the shoulders; an arming-cap band at the brow
		piece(ctx, "Head", V(1.45, 0.3, 1.45), V(0, -0.58, 0.05), c, m)
		piece(ctx, "Head", V(1.24, 0.08, 1.24), V(0, 0.26, 0), t, Enum.Material.Fabric)
	end
end

function build.Chest(ctx, look)
	local m, c, t = materialOf(look.style), look.color, look.trim or look.color
	local k = CFG.Chest
	piece(ctx, "UpperTorso", V(k, 1.05, k + 0.06), V(0, 0, 0), c, m)
	piece(ctx, "LowerTorso", V(k, 1.0, k + 0.06), V(0, 0, 0), c, m)
	-- trim along the hem and up the front
	piece(ctx, "LowerTorso", V(k + 0.02, 0.18, k + 0.08), V(0, -0.45, 0), t, CFG.TrimMaterial)
	if look.style == "plate" then
		piece(ctx, "UpperTorso", V(0.08, 0.95, 0.06), V(0, 0, -0.6), t, CFG.TrimMaterial)
		piece(ctx, "UpperTorso", V(k + 0.03, 0.08, k + 0.09), V(0, 0.48, 0), t, CFG.TrimMaterial)
	elseif look.style == "leather" then
		-- side lacing
		sides(function(_, x)
			piece(ctx, "UpperTorso", V(0.04, 0.8, 0.5), V(x * 0.56, -0.05, 0), t, materialOf("leather"))
		end)
	end
	if look.style == "mail" or look.style == "plate" then
		-- skirt over the thighs
		sides(function(side)
			piece(ctx, side .. "UpperLeg", V(1.18, 0.42, 1.22), V(0, 0.3, 0), c, m)
		end)
	end
	if look.surcoat then
		piece(ctx, "UpperTorso", V(0.7, 1.0, 0.04), V(0, -0.02, -0.6), look.surcoat, Enum.Material.Fabric)
		piece(ctx, "UpperTorso", V(0.7, 1.0, 0.04), V(0, -0.02, 0.6), look.surcoat, Enum.Material.Fabric)
		piece(ctx, "LowerTorso", V(0.7, 1.4, 0.04), V(0, -0.5, -0.6), look.surcoat, Enum.Material.Fabric)
	end
	if look.pauldrons then
		sides(function(side, x)
			piece(ctx, side .. "UpperArm", V(1.5, 0.42, 1.45), V(x * 0.08, 0.36, 0), c, m, CFrame.Angles(0, 0, math.rad(x * -12)))
			piece(ctx, side .. "UpperArm", V(1.55, 0.08, 1.5), V(x * 0.1, 0.16, 0), t, CFG.TrimMaterial, CFrame.Angles(0, 0, math.rad(x * -12)))
		end)
	end
end

function build.Underarmor(ctx, look)
	local m, c, t = materialOf(look.style), look.color, look.trim or look.color
	local k = CFG.Under
	piece(ctx, "UpperTorso", V(k, 1.02, k + 0.02), V(0, 0, 0), c, m)
	piece(ctx, "LowerTorso", V(k, 1.0, k + 0.02), V(0, 0, 0), c, m)
	sides(function(side)
		piece(ctx, side .. "UpperArm", V(k + 0.03, 1.0, k + 0.03), V(0, 0, 0), c, m)
		piece(ctx, side .. "LowerArm", V(k + 0.02, 0.85, k + 0.02), V(0, 0.07, 0), c, m)
	end)
	if look.quilted then
		for i = -1, 1 do
			piece(ctx, "UpperTorso", V(k + 0.01, 0.04, k + 0.03), V(0, i * 0.28, 0), t, m)
		end
	end
end

function build.Belt(ctx, look)
	local c, t = look.color, look.trim or look.color
	local k = CFG.Belt
	piece(ctx, "LowerTorso", V(k, 0.4, k + 0.06), V(0, 0.15, 0), c, materialOf("leather"))
	piece(ctx, "LowerTorso", V(0.2, 0.5, 0.06), V(0, 0.15, -0.64), t, CFG.TrimMaterial)
	if look.tassel then
		piece(ctx, "LowerTorso", V(0.08, 1.2, 0.06), V(-0.35, -0.5, -0.62), look.tassel, Enum.Material.Fabric)
	end
end

function build.Gloves(ctx, look)
	local m, c, t = materialOf(look.style), look.color, look.trim or look.color
	local k = CFG.Gloves
	sides(function(side)
		piece(ctx, side .. "Hand", V(k, k, k), V(0, 0, 0), c, m)
		piece(ctx, side .. "LowerArm", V(k + 0.04, 0.42, k + 0.04), V(0, -0.3, 0), c, m)
		piece(ctx, side .. "LowerArm", V(k + 0.07, 0.08, k + 0.07), V(0, -0.1, 0), t, CFG.TrimMaterial)
		if look.style == "plate" then
			piece(ctx, side .. "Hand", V(k + 0.04, 0.3, 0.3), V(0, -0.15, -0.45), t, CFG.TrimMaterial)
		end
	end)
end

function build.Pants(ctx, look)
	local m, c, t = materialOf(look.style), look.color, look.trim or look.color
	local k = CFG.Pants
	piece(ctx, "LowerTorso", V(k, 1.02, k + 0.02), V(0, 0, 0), c, m)
	sides(function(side)
		piece(ctx, side .. "UpperLeg", V(k, 1.02, k + 0.02), V(0, 0, 0), c, m)
		piece(ctx, side .. "LowerLeg", V(k - 0.01, 1.0, k), V(0, 0, 0), c, m)
		-- knee: leather patch, or a plate poleyn
		local knee = look.style == "plate" and V(0.75, 0.3, 0.3) or V(0.6, 0.25, 0.1)
		piece(ctx, side .. "LowerLeg", knee, V(0, 0.42, -0.55), t, look.style == "plate" and CFG.TrimMaterial or materialOf("leather"))
	end)
end

function build.Boots(ctx, look)
	local m, c, t = materialOf(look.style), look.color, look.trim or look.color
	local k = CFG.Boots
	sides(function(side)
		piece(ctx, side .. "Foot", V(k, k + 0.05, k - 0.02), V(0, 0.02, 0), c, m)
		piece(ctx, side .. "LowerLeg", V(k, 0.55, k), V(0, -0.23, 0), c, m)
		piece(ctx, side .. "LowerLeg", V(k + 0.03, 0.07, k + 0.03), V(0, 0.04, 0), t, look.style == "plate" and CFG.TrimMaterial or m)
		if look.greaves or look.style == "plate" then
			piece(ctx, side .. "LowerLeg", V(0.6, 0.7, 0.12), V(0, -0.05, -0.6), t, CFG.TrimMaterial)
		end
	end)
end

local function buildRing(ctx, slotId, def)
	local place = CFG.RingPlaces[slotId]
	if not place then return end
	local look = def.look or {}
	local band = piece(ctx, place.hand, V(0.3, 0.12, 1.12), V(place.x, -0.28, 0), look.color or Color3.new(0.6, 0.6, 0.6), CFG.TrimMaterial, nil, slotId)
	if look.gem then
		local gem = piece(ctx, place.hand, V(0.22, 0.14, 0.22), V(place.x, -0.28, -0.6), look.gem,
			look.glow and Enum.Material.Neon or Enum.Material.Glass, nil, slotId .. "Gem")
		if gem and look.glow then
			local light = Instance.new("PointLight")
			light.Color = look.color or look.gem
			light.Range = CFG.RingLight.Range
			light.Brightness = CFG.RingLight.Brightness
			light.Shadows = false
			light.Parent = gem
		end
	end
	if band and def.locked then band:SetAttribute("Locked", true) end
end

local function buildAccessory(ctx, def)
	local look = def.look or {}
	local c, t = look.color, look.trim or look.color
	if look.kind == "cloak" then
		local torso = ctx.char:FindFirstChild("UpperTorso")
		local lower = ctx.char:FindFirstChild("LowerTorso")
		local leg = ctx.char:FindFirstChild("LeftUpperLeg")
		if not (torso and lower and leg) then return end
		-- a rigid fall from the shoulders to the knees, flaring a little
		local drop = (torso.Size.Y + lower.Size.Y + leg.Size.Y * 0.95) / torso.Size.Y
		piece(ctx, "UpperTorso", V(1.25, drop, 0.1), V(0, 0.5 - drop / 2, 0.62), c, Enum.Material.Fabric, CFrame.Angles(math.rad(-5), 0, 0))
		piece(ctx, "UpperTorso", V(1.3, 0.22, 0.5), V(0, 0.45, 0.4), c, Enum.Material.Fabric) -- folded collar
		sides(function(_, x)
			piece(ctx, "UpperTorso", V(0.12, 0.12, 0.08), V(x * 0.45, 0.38, -0.58), t, CFG.TrimMaterial)
		end)
	elseif look.kind == "pendant" then
		piece(ctx, "UpperTorso", V(0.5, 0.04, 0.05), V(0, 0.32, -0.6), t, CFG.TrimMaterial, CFrame.Angles(0, 0, 0))
		piece(ctx, "UpperTorso", V(0.11, 0.17, 0.08), V(0, 0.12, -0.62), c, Enum.Material.Glass)
	elseif look.kind == "charm" then
		piece(ctx, "LowerTorso", V(0.04, 0.9, 0.05), V(0.5, -0.3, -0.5), t, materialOf("leather"))
		piece(ctx, "LowerTorso", V(0.07, 0.45, 0.1), V(0.5, -0.85, -0.5), c, Enum.Material.SmoothPlastic)
	end
end

---------------------------------------------------------------------------
-- Hair under a helmet
---------------------------------------------------------------------------
local function isHair(acc)
	local ok, t = pcall(function() return acc.AccessoryType end)
	return not ok or t == Enum.AccessoryType.Hair or t == Enum.AccessoryType.Unknown
end

function ArmorVisuals.setHairHidden(char, hidden)
	local hairVisuals = game:GetService("ReplicatedStorage"):FindFirstChild("HairVisuals") -- [ElysiumHair]
	if hairVisuals then require(hairVisuals).setHidden(char, hidden) end
	hidden = hidden or (char:GetAttribute("ElysiumHairCap") or "all") ~= "all" -- [ElysiumHairCaps] an avatar's own hair can't be trimmed: under an open helm it goes
	for _, acc in ipairs(char:GetChildren()) do
		if acc:IsA("Accessory") and isHair(acc) then
			for _, p in ipairs(acc:GetDescendants()) do
				if p:IsA("BasePart") then
					if p:GetAttribute("BaseTransparency") == nil then p:SetAttribute("BaseTransparency", p.Transparency) end
					p.Transparency = hidden and 1 or p:GetAttribute("BaseTransparency")
				end
			end
		end
	end
end

-- Should hair show? The player's choice wins; otherwise the helmet's default.
function ArmorVisuals.hairHidden(equipment, look)
	local helm = EQ.itemAt(equipment, "Helmet")
	if not helm then return false end
	if look and type(look.hideHair) == "boolean" then return look.hideHair end
	return helm.hidesHair == true
end

---------------------------------------------------------------------------
-- Draw everything worn. equipment = { [slotId] = { id = } | false }.
-- opts.shadows: cast shadows (off in the preview's viewport)
---------------------------------------------------------------------------
function ArmorVisuals.apply(char, equipment, look, opts)
	opts = opts or {}
	local old = char:FindFirstChild(CFG.ModelName)
	if old then old:Destroy() end
	if not char:FindFirstChild("UpperTorso") then
		warn("ArmorVisuals: " .. char.Name .. " is not an R15 body; armor not drawn")
		return nil
	end
	local model = Instance.new("Model")
	model.Name = CFG.ModelName
	local ctx = { char = char, folder = model, slot = "", shadows = opts.shadows ~= false }
	for _, s in ipairs(EQ.Slots) do
		local def = EQ.itemAt(equipment, s.id)
		if def then
			ctx.slot = s.id
			ctx.style = def.look and def.look.style
			if s.type == "Ring" then
				buildRing(ctx, s.id, def)
			elseif s.type == "Accessory" then
				buildAccessory(ctx, def)
			elseif build[s.type] and def.look then
				build[s.type](ctx, def.look)
			end
		end
	end
	model.Parent = char
	ArmorVisuals.setHairHidden(char, ArmorVisuals.hairHidden(equipment, look))
	-- [ElysiumFace] a hanging beard lies over a chestpiece; a closed helm (not a hood) hides beard and face items
	local faceVisuals, helm = game:GetService("ReplicatedStorage"):FindFirstChild("FaceItemVisuals"), EQ.itemAt(equipment, "Helmet")
	if faceVisuals then
		local closed = helm and helm.hidesHair == true and not (helm.look and helm.look.hood)
		local open = char:GetAttribute("ElysiumHairCap") ~= nil -- [ElysiumHairCaps] a female cut that leaves the face free
		require(faceVisuals).fit(char, EQ.itemAt(equipment, "Chest") ~= nil, closed == true and not open, open)
	end
	return model
end

return ArmorVisuals
end
MODS["RaceLookData"] = function()
--!strict
-- GENERATED by roblox/tools/races/export.cjs from races.js, faces.js and parts.js. Do not edit:
-- change the sources and export again. Static data for RaceBodies (ReplicatedStorage.RaceLookData).
-- Faces: one Decal per layer, image id from RaceAssetIds by name; a layer with style = true names a
-- shared face style image, Face_<style id>_<name>. FaceStyles: the faces a character can roll (grade
-- = how rare; eyes = special eyes replacing the pupil; share = style whose brows and mouth it uses).
-- FaceExtras: picked extras (scars, paint, piercings), image Extra_<id>, dyed from ExtraColors.
-- Parts: MeshParts named as the
-- mesh, in ReplicatedStorage.RaceParts; size and offset in studs for a 1.2-stud head (Head anchor)
-- or from the back of the waist (Waist anchor), Roblox axes. Face crop: 720 wrap px.

return {
	Fixed = { gold = Color3.fromHex("#c9a85c"), iron = Color3.fromHex("#5a5e62"), gem = Color3.fromHex("#8a6bb8"), bead = Color3.fromHex("#e8e2d0"), inner = Color3.fromHex("#c98a7a") },
	FaceStyles = {
		{ id = "Steady", name = "Steady", grade = "Common" },
		{ id = "Keen", name = "Keen", grade = "Common" },
		{ id = "Hooded", name = "Hooded", grade = "Common" },
		{ id = "Bright", name = "Bright", grade = "Common" },
		{ id = "Stern", name = "Stern", grade = "Common" },
		{ id = "Sly", name = "Sly", grade = "Common" },
		{ id = "Weary", name = "Weary", grade = "Common" },
		{ id = "Proud", name = "Proud", grade = "Common" },
		{ id = "Wary", name = "Wary", grade = "Common" },
		{ id = "Grim", name = "Grim", grade = "Common" },
		{ id = "Gentle", name = "Gentle", grade = "Common" },
		{ id = "Glare", name = "Glare", grade = "Fine", eyes = "glare", share = "Keen" },
		{ id = "Sleepless", name = "Sleepless", grade = "Fine", eyes = "dull", share = "Hooded" },
		{ id = "Mismatched", name = "Mismatched", grade = "Fine", eyes = "mismatch", share = "Steady" },
		{ id = "Scarred", name = "Scarred", grade = "Fine", eyes = "scar", share = "Stern" },
		{ id = "Squint", name = "Squint", grade = "Fine", eyes = "shut", share = "Bright" },
		{ id = "Teary", name = "Teary", grade = "Fine", eyes = "teary", share = "Gentle" },
		{ id = "Starstruck", name = "Starstruck", grade = "Superior", eyes = "star", share = "Bright" },
		{ id = "Pinpoint", name = "Pinpoint", grade = "Superior", eyes = "pinpoint", share = "Bright" },
		{ id = "Spiral", name = "Spiral", grade = "Superior", eyes = "spiral", share = "Steady" },
		{ id = "Hollow", name = "Hollow", grade = "Superior", eyes = "hollow", share = "Stern" },
		{ id = "Cross", name = "Cross", grade = "Superior", eyes = "cross", share = "Keen" },
		{ id = "Ghost", name = "Ghost", grade = "Superior", eyes = "ghost", share = "Weary" },
		{ id = "Fierce", name = "Fierce", grade = "Masterwork" },
		{ id = "Eclipse", name = "Eclipse", grade = "Masterwork", eyes = "eclipse", share = "Keen" },
		{ id = "Lotus", name = "Lotus", grade = "Masterwork", eyes = "lotus", share = "Gentle" },
		{ id = "Crowned", name = "Crowned", grade = "Mythic", eyes = "crown", share = "Proud" },
		{ id = "Voidstar", name = "Voidstar", grade = "Mythic", eyes = "voidstar", share = "Stern" },
	},
	GradeWeights = { Common = 58, Fine = 25, Superior = 11, Masterwork = 5, Mythic = 1 },
	FaceExtras = {
		{ id = "Freckles", name = "Freckles" },
		{ id = "CheekScar", name = "Cheek scar" },
		{ id = "LipScar", name = "Lip scar" },
		{ id = "NoseScar", name = "Nose scar" },
		{ id = "Bandage", name = "Bandage" },
		{ id = "EyeStripes", name = "Eye stripes" },
		{ id = "WarPaint", name = "War paint" },
		{ id = "Tear", name = "Tear tattoo" },
		{ id = "Runes", name = "Cheek runes" },
		{ id = "NoseRing", name = "Nose ring" },
		{ id = "BrowRings", name = "Brow rings" },
		{ id = "Mole", name = "Beauty mark" },
	},
	ExtraColors = {
		{ name = "Natural", color = Color3.fromHex("#ffffff") },
		{ name = "Ink", color = Color3.fromHex("#3a3438") },
		{ name = "Ochre", color = Color3.fromHex("#b0563a") },
		{ name = "Woad", color = Color3.fromHex("#4a6a9a") },
		{ name = "Ash", color = Color3.fromHex("#d8d4cc") },
		{ name = "Gold", color = Color3.fromHex("#d0a850") },
	},
	Races = {
		Human = {
			build = "Medium height, even build",
			scale = { Height = 1, Width = 1, Depth = 1, Head = 1, BodyType = 0, Proportion = 0 },
			skins = {
				{ name = "Fair", color = Color3.fromHex("#f1d3b8") },
				{ name = "Light", color = Color3.fromHex("#e2b48f") },
				{ name = "Olive", color = Color3.fromHex("#c79a6e") },
				{ name = "Tan", color = Color3.fromHex("#a87650") },
				{ name = "Brown", color = Color3.fromHex("#7c5233") },
				{ name = "Deep", color = Color3.fromHex("#4e321f") },
			},
			lip = Color3.fromHex("#8a3a34"),
			face = "Steady",
			eyes = {
				{ name = "Brown", color = Color3.fromHex("#5b3b22") },
				{ name = "Hazel", color = Color3.fromHex("#7a6a3a") },
				{ name = "Green", color = Color3.fromHex("#4f6e44") },
				{ name = "Blue", color = Color3.fromHex("#4a6a8a") },
				{ name = "Grey", color = Color3.fromHex("#7a8288") },
			},
			brows = {
				{ name = "Dark brown", color = Color3.fromHex("#3a2618") },
				{ name = "Black", color = Color3.fromHex("#1c1714") },
				{ name = "Auburn", color = Color3.fromHex("#7a3a20") },
				{ name = "Blond", color = Color3.fromHex("#b8995a") },
				{ name = "Grey", color = Color3.fromHex("#8a8680") },
			},
			marks = {
				{ name = "Natural", color = Color3.fromHex("#ffffff") },
			},
			faces = {
				{ name = "Human_Shade", layer = "Shade" },
				{ name = "Human_MarksUnder", layer = "MarksUnder", tint = "mark" },
				{ name = "Brows", layer = "Brows", tint = "brow", style = true },
				{ name = "Whites", layer = "Whites", style = true },
				{ name = "Iris_round", layer = "Iris", tint = "eye", style = true },
				{ name = "Shine", layer = "Shine", style = true },
				{ name = "Mouth", layer = "Mouth", tint = "lip", style = true },
			},
			slots = {  },
		},
		Dwarf = {
			build = "Short and broad, a head under a Human",
			scale = { Height = 0.8, Width = 1.25, Depth = 1.2, Head = 1.1, BodyType = 0, Proportion = 0 },
			skins = {
				{ name = "Ruddy", color = Color3.fromHex("#e0a98a") },
				{ name = "Weathered", color = Color3.fromHex("#c58f6c") },
				{ name = "Copper", color = Color3.fromHex("#a86a45") },
				{ name = "Umber", color = Color3.fromHex("#7a4c30") },
				{ name = "Stone", color = Color3.fromHex("#9a8f86") },
			},
			lip = Color3.fromHex("#8a3a34"),
			face = "Steady",
			eyes = {
				{ name = "Coal", color = Color3.fromHex("#2b1d12") },
				{ name = "Iron", color = Color3.fromHex("#4a5054") },
				{ name = "Amber", color = Color3.fromHex("#8a5a1a") },
				{ name = "Moss", color = Color3.fromHex("#4a5a30") },
			},
			brows = {
				{ name = "Copper", color = Color3.fromHex("#7a3518") },
				{ name = "Black", color = Color3.fromHex("#1c1714") },
				{ name = "Ash", color = Color3.fromHex("#6a6460") },
				{ name = "Gold", color = Color3.fromHex("#a8803a") },
				{ name = "White", color = Color3.fromHex("#d8d2c8") },
			},
			marks = {
				{ name = "Beard", color = Color3.fromHex("#ffffff") },
			},
			faces = {
				{ name = "Dwarf_Shade", layer = "Shade" },
				{ name = "Dwarf_MarksUnder", layer = "MarksUnder", tint = "brow" },
				{ name = "BrowsThick", layer = "Brows", tint = "brow", style = true },
				{ name = "Whites", layer = "Whites", style = true },
				{ name = "Iris_round", layer = "Iris", tint = "eye", style = true },
				{ name = "Shine", layer = "Shine", style = true },
				{ name = "Mouth", layer = "Mouth", tint = "lip", style = true },
				{ name = "Dwarf_MarksOver", layer = "MarksOver", tint = "brow" },
			},
			slots = {  },
		},
		Vampire = {
			build = "Tall and slender",
			scale = { Height = 1.05, Width = 0.88, Depth = 0.9, Head = 0.97, BodyType = 0.25, Proportion = 0.6 },
			skins = {
				{ name = "Bone", color = Color3.fromHex("#efe6dc") },
				{ name = "Ashen", color = Color3.fromHex("#d8d2cf") },
				{ name = "Grave", color = Color3.fromHex("#c3c0c6") },
				{ name = "Dusk", color = Color3.fromHex("#a49a9c") },
				{ name = "Nightborn", color = Color3.fromHex("#6e6264") },
			},
			lip = Color3.fromHex("#6e1e24"),
			face = "Sly",
			eyes = {
				{ name = "Blood", color = Color3.fromHex("#b3221e") },
				{ name = "Wine", color = Color3.fromHex("#7a1a2a") },
				{ name = "Ember", color = Color3.fromHex("#c2501e") },
				{ name = "Violet", color = Color3.fromHex("#6a2a6a") },
			},
			brows = {
				{ name = "Black", color = Color3.fromHex("#1f1a1c") },
				{ name = "Raven", color = Color3.fromHex("#2a2430") },
				{ name = "Silver", color = Color3.fromHex("#b8b4b0") },
				{ name = "Crimson", color = Color3.fromHex("#5a1a1e") },
			},
			marks = {
				{ name = "Natural", color = Color3.fromHex("#ffffff") },
				{ name = "Faint", color = Color3.fromHex("#d8d0d8") },
			},
			faces = {
				{ name = "Vampire_Shade", layer = "Shade" },
				{ name = "Vampire_MarksUnder", layer = "MarksUnder", tint = "mark" },
				{ name = "Brows", layer = "Brows", tint = "brow", style = true },
				{ name = "Whites", layer = "Whites", style = true },
				{ name = "Iris_slit", layer = "Iris", tint = "eye", style = true },
				{ name = "Shine", layer = "Shine", style = true },
				{ name = "Mouth", layer = "Mouth", tint = "lip", style = true },
				{ name = "Vampire_MarksOver", layer = "MarksOver", tint = "mark" },
			},
			slots = {  },
		},
		Werewolf = {
			build = "The tallest people, heavy-shouldered",
			scale = { Height = 1.14, Width = 1.12, Depth = 1.1, Head = 1, BodyType = 0.5, Proportion = 0.15 },
			skins = {
				{ name = "Weathered", color = Color3.fromHex("#d7a983") },
				{ name = "Tanned", color = Color3.fromHex("#b07a52") },
				{ name = "Bark", color = Color3.fromHex("#8a5a3a") },
				{ name = "Peat", color = Color3.fromHex("#5e3e29") },
				{ name = "Frost", color = Color3.fromHex("#d9cbbd") },
			},
			lip = Color3.fromHex("#8a3a34"),
			face = "Keen",
			eyes = {
				{ name = "Amber", color = Color3.fromHex("#d8a028") },
				{ name = "Gold", color = Color3.fromHex("#c2a040") },
				{ name = "Moon", color = Color3.fromHex("#c8d0c0") },
				{ name = "Ember", color = Color3.fromHex("#c2601e") },
			},
			brows = {
				{ name = "Grey wolf", color = Color3.fromHex("#6b5a48") },
				{ name = "Black", color = Color3.fromHex("#2a2420") },
				{ name = "Red", color = Color3.fromHex("#8a4a24") },
				{ name = "White", color = Color3.fromHex("#d8d0c0") },
				{ name = "Brown", color = Color3.fromHex("#5a3e28") },
			},
			marks = {
				{ name = "Fur", color = Color3.fromHex("#ffffff") },
			},
			partDyes = {
				{ name = "Fur", color = Color3.fromHex("#6b5a48") },
			},
			furFromBrow = true,
			faces = {
				{ name = "Werewolf_Shade", layer = "Shade" },
				{ name = "Werewolf_MarksUnder", layer = "MarksUnder", tint = "brow" },
				{ name = "BrowsThick", layer = "Brows", tint = "brow", style = true },
				{ name = "Whites", layer = "Whites", style = true },
				{ name = "Iris_round", layer = "Iris", tint = "eye", style = true },
				{ name = "Shine", layer = "Shine", style = true },
				{ name = "Mouth", layer = "Mouth", tint = "lip", style = true },
				{ name = "Werewolf_MarksOver", layer = "MarksOver", tint = "brow" },
			},
			slots = {
				{
					slot = "Ears",
					anchor = "Head",
					shapes = {
						{
							shape = "Ears_Wolf",
							meshes = {
								{ name = "Werewolf_Ears_Wolf_Hair", channel = "hair", size = { 1.0741, 0.5498, 0.094 }, offset = { 0.0009, 0.7126, 0.05 } },
								{ name = "Werewolf_Ears_Wolf_Inner", channel = "inner", size = { 0.914, 0.3289, 0.018 }, offset = { -0.002, 0.6746, 0 } },
								{ name = "Werewolf_Ears_Wolf_HairTip", channel = "hairTip", size = { 0.9095, 0.2063, 0.04 }, offset = { -0.0107, 0.6106, -0.01 } },
							},
						},
					},
				},
				{
					slot = "Tail",
					anchor = "Waist",
					shapes = {
						{
							shape = "Tail_Wolf",
							meshes = {
								{ name = "Werewolf_Tail_Wolf_Hair", channel = "hair", size = { 0.9469, 1.4399, 0.7499 }, offset = { -0.3856, -0.639, 0.3015 } },
								{ name = "Werewolf_Tail_Wolf_HairTip", channel = "hairTip", size = { 0.2573, 0.5349, 0.3562 }, offset = { -0.68, -1.3126, 0.2696 } },
							},
						},
					},
				},
			},
		},
		HighElf = {
			build = "Tall and slender",
			scale = { Height = 1.08, Width = 0.9, Depth = 0.9, Head = 0.96, BodyType = 0.2, Proportion = 0.5 },
			skins = {
				{ name = "Pearl", color = Color3.fromHex("#f3ebe4") },
				{ name = "Ivory", color = Color3.fromHex("#eadfd6") },
				{ name = "Lilac", color = Color3.fromHex("#dccfd8") },
				{ name = "Honey", color = Color3.fromHex("#cbbcae") },
			},
			lip = Color3.fromHex("#8a3a34"),
			face = "Hooded",
			eyes = {
				{ name = "Violet", color = Color3.fromHex("#8a6bb8") },
				{ name = "Lavender", color = Color3.fromHex("#a89ac8") },
				{ name = "Gold", color = Color3.fromHex("#c2a059") },
				{ name = "Ice", color = Color3.fromHex("#9ab8c8") },
			},
			brows = {
				{ name = "Flax", color = Color3.fromHex("#b8ad8c") },
				{ name = "Silver", color = Color3.fromHex("#c8c4bc") },
				{ name = "Copper", color = Color3.fromHex("#9a5a30") },
				{ name = "Ink", color = Color3.fromHex("#2a2430") },
			},
			marks = {
				{ name = "Gold", color = Color3.fromHex("#ffffff") },
				{ name = "Silver", color = Color3.fromHex("#d0d4dc") },
				{ name = "Rose", color = Color3.fromHex("#e8b0b8") },
			},
			partDyes = {
				{ name = "Gold", color = Color3.fromHex("#c9a85c") },
				{ name = "Silver", color = Color3.fromHex("#b8bcc4") },
			},
			faces = {
				{ name = "HighElf_Shade", layer = "Shade" },
				{ name = "HighElf_MarksUnder", layer = "MarksUnder", tint = "mark" },
				{ name = "Brows", layer = "Brows", tint = "brow", style = true },
				{ name = "Whites", layer = "Whites", style = true },
				{ name = "Iris_round", layer = "Iris", tint = "eye", style = true },
				{ name = "Shine", layer = "Shine", style = true },
				{ name = "Mouth", layer = "Mouth", tint = "lip", style = true },
				{ name = "HighElf_MarksOver", layer = "MarksOver", tint = "mark" },
			},
			slots = {
				{
					slot = "Ears",
					anchor = "Head",
					shapes = {
						{
							shape = "Ears_Long",
							meshes = {
								{ name = "HighElf_Ears_Long_Skin", channel = "skin", size = { 2.3508, 0.4626, 0.3365 }, offset = { 0, 0.0788, -0.0718 } },
								{ name = "HighElf_Ears_Long_SkinDark", channel = "skinDark", size = { 2.0315, 0.3511, 0.2125 }, offset = { 0, 0.0314, -0.0756 } },
							},
						},
					},
				},
				{
					slot = "Circlet",
					anchor = "Head",
					optional = true,
					shapes = {
						{
							shape = "Circlet_Seer",
							meshes = {
								{ name = "HighElf_Circlet_Seer_Gold", channel = "gold", size = { 1.3336, 0.0909, 1.3336 }, offset = { 0, 0.2155, 0 } },
								{ name = "HighElf_Circlet_Seer_Gem", channel = "gem", size = { 0.12, 0.18, 0.12 }, offset = { 0, 0.156, -0.6572 } },
							},
						},
					},
				},
			},
		},
		WoodElf = {
			build = "Medium height, lithe",
			scale = { Height = 1, Width = 0.92, Depth = 0.92, Head = 0.98, BodyType = 0.15, Proportion = 0.4 },
			skins = {
				{ name = "Peat", color = Color3.fromHex("#5c4844") },
				{ name = "Silt", color = Color3.fromHex("#4b3c3a") },
				{ name = "Mire", color = Color3.fromHex("#3c3234") },
				{ name = "Night", color = Color3.fromHex("#2f2a2c") },
			},
			lip = Color3.fromHex("#8a3a34"),
			face = "Gentle",
			eyes = {
				{ name = "Pale", color = Color3.fromHex("#cfe3d6") },
				{ name = "Moonlit", color = Color3.fromHex("#d8dcec") },
				{ name = "Moss", color = Color3.fromHex("#b8d8a0") },
				{ name = "Ember", color = Color3.fromHex("#e8c890") },
			},
			brows = {
				{ name = "Silver", color = Color3.fromHex("#d8d6cf") },
				{ name = "White", color = Color3.fromHex("#eeece6") },
				{ name = "Ash", color = Color3.fromHex("#a8a49c") },
			},
			marks = {
				{ name = "Glow", color = Color3.fromHex("#ffffff") },
				{ name = "Teal", color = Color3.fromHex("#a8e0d0") },
				{ name = "Gold", color = Color3.fromHex("#f0d890") },
			},
			faces = {
				{ name = "WoodElf_Shade", layer = "Shade" },
				{ name = "Brows", layer = "Brows", tint = "brow", style = true },
				{ name = "Whites", layer = "Whites", style = true, eyesOnly = true },
				{ name = "Iris_glow", layer = "Iris", tint = "eye", style = true },
				{ name = "Shine", layer = "Shine", style = true },
				{ name = "Mouth", layer = "Mouth", tint = "lip", style = true },
				{ name = "WoodElf_MarksOver", layer = "MarksOver", tint = "mark" },
			},
			slots = {
				{
					slot = "Ears",
					anchor = "Head",
					shapes = {
						{
							shape = "Ears_Droop",
							meshes = {
								{ name = "WoodElf_Ears_Droop_Skin", channel = "skin", size = { 2.2129, 0.3566, 0.2455 }, offset = { 0, -0.0558, -0.027 } },
								{ name = "WoodElf_Ears_Droop_SkinDark", channel = "skinDark", size = { 1.9425, 0.3043, 0.1475 }, offset = { 0, -0.0371, -0.0419 } },
								{ name = "WoodElf_Ears_Droop_Bead", channel = "bead", size = { 1.3, 0.2, 0.06 }, offset = { 0, -0.27, 0.02 } },
								{ name = "WoodElf_Ears_Droop_Gem", channel = "gem", size = { 1.3, 0.06, 0.06 }, offset = { 0, -0.27, 0.02 } },
							},
						},
					},
				},
			},
		},
		Tiefling = {
			build = "Medium height",
			scale = { Height = 1, Width = 0.98, Depth = 0.98, Head = 1, BodyType = 0.1, Proportion = 0.2 },
			skins = {
				{ name = "Infernal", color = Color3.fromHex("#a8514c") },
				{ name = "Plum", color = Color3.fromHex("#8a4a6a") },
				{ name = "Dusk", color = Color3.fromHex("#6e5a72") },
				{ name = "Mortal", color = Color3.fromHex("#c4a29a") },
				{ name = "Cinder", color = Color3.fromHex("#5a3a3a") },
			},
			lip = Color3.fromHex("#8a3a34"),
			face = "Keen",
			eyes = {
				{ name = "Gold", color = Color3.fromHex("#c2a059") },
				{ name = "Ember", color = Color3.fromHex("#d07030") },
				{ name = "White", color = Color3.fromHex("#e8e0d0") },
				{ name = "Black", color = Color3.fromHex("#2a2224") },
			},
			brows = {
				{ name = "Black", color = Color3.fromHex("#2a1c1c") },
				{ name = "Plum", color = Color3.fromHex("#4a2438") },
				{ name = "Ash", color = Color3.fromHex("#6a6064") },
			},
			marks = {
				{ name = "Brand", color = Color3.fromHex("#ffffff") },
				{ name = "Gold", color = Color3.fromHex("#e0c070") },
			},
			partDyes = {
				{ name = "Horn", color = Color3.fromHex("#6e5e52") },
				{ name = "Obsidian", color = Color3.fromHex("#2a2628") },
				{ name = "Ivory", color = Color3.fromHex("#d8ccb4") },
				{ name = "Blood", color = Color3.fromHex("#6a2422") },
			},
			faces = {
				{ name = "Tiefling_Shade", layer = "Shade" },
				{ name = "Brows", layer = "Brows", tint = "brow", style = true },
				{ name = "Whites", layer = "Whites", style = true, eyesOnly = true },
				{ name = "Iris_none", layer = "Iris", tint = "eye", style = true },
				{ name = "Shine", layer = "Shine", style = true },
				{ name = "Mouth", layer = "Mouth", tint = "lip", style = true },
				{ name = "Tiefling_MarksOver", layer = "MarksOver", tint = "mark" },
			},
			slots = {
				{
					slot = "Horns",
					anchor = "Head",
					shapes = {
						{
							shape = "Horns_Ram",
							meshes = {
								{ name = "Tiefling_Horns_Ram_Part", channel = "part", size = { 1.6424, 0.6537, 0.7986 }, offset = { 0, 0.6359, 0.1983 } },
							},
						},
						{
							shape = "Horns_Swept",
							meshes = {
								{ name = "Tiefling_Horns_Swept_Part", channel = "part", size = { 0.866, 0.5005, 0.9821 }, offset = { 0, 0.6671, 0.2776 } },
							},
						},
					},
				},
				{
					slot = "Tail",
					anchor = "Waist",
					shapes = {
						{
							shape = "Tail_Spade",
							meshes = {
								{ name = "Tiefling_Tail_Spade_Skin", channel = "skin", size = { 1.126, 1.4721, 0.8011 }, offset = { -0.512, -0.689, 0.0768 } },
								{ name = "Tiefling_Tail_Spade_SkinDark", channel = "skinDark", size = { 0.1779, 0.2762, 0.138 }, offset = { -1.0611, -1.5492, -0.3539 } },
							},
						},
					},
				},
			},
		},
		Orc = {
			build = "Tall and broad",
			scale = { Height = 1.08, Width = 1.2, Depth = 1.15, Head = 1.05, BodyType = 0.3, Proportion = 0 },
			skins = {
				{ name = "Sage", color = Color3.fromHex("#93a072") },
				{ name = "Moss", color = Color3.fromHex("#7f8c62") },
				{ name = "Fen", color = Color3.fromHex("#66724f") },
				{ name = "Stone", color = Color3.fromHex("#8a8478") },
				{ name = "Slate", color = Color3.fromHex("#5e5a4c") },
			},
			lip = Color3.fromHex("#8a3a34"),
			face = "Stern",
			eyes = {
				{ name = "Rust", color = Color3.fromHex("#6b2a1a") },
				{ name = "Amber", color = Color3.fromHex("#a8701e") },
				{ name = "Black", color = Color3.fromHex("#1e1a16") },
				{ name = "Yellow", color = Color3.fromHex("#b8a030") },
			},
			brows = {
				{ name = "Black", color = Color3.fromHex("#2a2a1c") },
				{ name = "Brown", color = Color3.fromHex("#4a3a24") },
				{ name = "Grey", color = Color3.fromHex("#6a6a60") },
			},
			marks = {
				{ name = "Ochre red", color = Color3.fromHex("#ffffff") },
				{ name = "Ash", color = Color3.fromHex("#c8c8c8") },
				{ name = "Blue", color = Color3.fromHex("#8aa0c8") },
			},
			partDyes = {
				{ name = "Ivory", color = Color3.fromHex("#efe4cc") },
				{ name = "Yellowed", color = Color3.fromHex("#d8c89a") },
				{ name = "Black", color = Color3.fromHex("#3a3430") },
			},
			faces = {
				{ name = "Orc_Shade", layer = "Shade" },
				{ name = "Orc_MarksUnder", layer = "MarksUnder", tint = "mark" },
				{ name = "BrowsThick", layer = "Brows", tint = "brow", style = true },
				{ name = "Whites", layer = "Whites", style = true },
				{ name = "Iris_round", layer = "Iris", tint = "eye", style = true },
				{ name = "Shine", layer = "Shine", style = true },
				{ name = "Mouth", layer = "Mouth", tint = "lip", style = true },
				{ name = "Orc_MarksOver", layer = "MarksOver", tint = "mark" },
			},
			slots = {
				{
					slot = "Ears",
					anchor = "Head",
					shapes = {
						{
							shape = "Ears_Orc",
							meshes = {
								{ name = "Orc_Ears_Orc_Skin", channel = "skin", size = { 1.6912, 0.3071, 0.1376 }, offset = { 0, 0.001, 0.0265 } },
								{ name = "Orc_Ears_Orc_SkinDark", channel = "skinDark", size = { 1.5819, 0.2846, 0.0715 }, offset = { 0, -0.0019, -0.0031 } },
								{ name = "Orc_Ears_Orc_Gold", channel = "gold", size = { 1.4908, 0.128, 0.098 }, offset = { 0, -0.025, 0.06 } },
							},
						},
					},
				},
				{
					slot = "Tusks",
					anchor = "Head",
					shapes = {
						{
							shape = "Tusks_Curved",
							meshes = {
								{ name = "Orc_Tusks_Curved_Part", channel = "part", size = { 0.57, 0.3377, 0.1751 }, offset = { 0, -0.2259, -0.5707 } },
							},
						},
					},
				},
			},
		},
		Aesir = {
			build = "Tall, built heavy",
			scale = { Height = 1.06, Width = 1.05, Depth = 1, Head = 1, BodyType = 0.2, Proportion = 0.1 },
			skins = {
				{ name = "Pale make", color = Color3.fromHex("#ddd0c2") },
				{ name = "Clay", color = Color3.fromHex("#cdb9a6") },
				{ name = "Ochre", color = Color3.fromHex("#a99482") },
				{ name = "Iron", color = Color3.fromHex("#7d6c60") },
			},
			lip = Color3.fromHex("#8a3a34"),
			face = "Weary",
			eyes = {
				{ name = "Storm", color = Color3.fromHex("#5a7aa0") },
				{ name = "Ice", color = Color3.fromHex("#9ab8c8") },
				{ name = "Grey", color = Color3.fromHex("#7a8288") },
				{ name = "Green", color = Color3.fromHex("#5a7a5a") },
			},
			brows = {
				{ name = "Ash", color = Color3.fromHex("#8a8478") },
				{ name = "Black", color = Color3.fromHex("#2a2420") },
				{ name = "Red", color = Color3.fromHex("#8a4a24") },
				{ name = "Blond", color = Color3.fromHex("#b8995a") },
			},
			marks = {
				{ name = "Rune blue", color = Color3.fromHex("#ffffff") },
				{ name = "Ember", color = Color3.fromHex("#f0b080") },
				{ name = "Pale", color = Color3.fromHex("#e0e0e0") },
			},
			partDyes = {
				{ name = "Bone", color = Color3.fromHex("#e6dcc6") },
				{ name = "Black horn", color = Color3.fromHex("#3a3430") },
				{ name = "Gilded", color = Color3.fromHex("#c9a85c") },
			},
			faces = {
				{ name = "Aesir_Shade", layer = "Shade" },
				{ name = "Aesir_MarksUnder", layer = "MarksUnder", tint = "mark" },
				{ name = "Brows", layer = "Brows", tint = "brow", style = true },
				{ name = "Whites_rune", layer = "Whites", style = true },
				{ name = "Iris_rune", layer = "Iris", tint = "eye", style = true },
				{ name = "Shine", layer = "Shine", style = true },
				{ name = "Mouth", layer = "Mouth", tint = "lip", style = true },
				{ name = "Aesir_MarksOver", layer = "MarksOver", tint = "mark" },
			},
			slots = {
				{
					slot = "Graft",
					anchor = "Head",
					shapes = {
						{
							shape = "Graft_Antler",
							meshes = {
								{ name = "Aesir_Graft_Antler_Part", channel = "part", size = { 0.5822, 1.1742, 0.3051 }, offset = { 0.6529, 0.939, 0.0923 } },
								{ name = "Aesir_Graft_Antler_Iron", channel = "iron", size = { 0.2208, 0.1822, 0.2 }, offset = { 0.4836, 0.504, 0.03 } },
								{ name = "Aesir_Graft_Antler_Gold", channel = "gold", size = { 0.216, 0.036, 0.216 }, offset = { 0.4836, 0.524, 0.03 } },
							},
						},
					},
				},
			},
		},
		Vanir = {
			build = "Medium height, lithe",
			scale = { Height = 1, Width = 0.96, Depth = 0.96, Head = 1, BodyType = 0.15, Proportion = 0.3 },
			skins = {
				{ name = "Lichen", color = Color3.fromHex("#b9c4a6") },
				{ name = "Sage", color = Color3.fromHex("#a8b49a") },
				{ name = "Sand", color = Color3.fromHex("#c6ab8e") },
				{ name = "Tide", color = Color3.fromHex("#8e9aa6") },
			},
			lip = Color3.fromHex("#8a3a34"),
			face = "Bright",
			eyes = {
				{ name = "Chartreuse", color = Color3.fromHex("#b7c25a") },
				{ name = "Amber", color = Color3.fromHex("#c8902a") },
				{ name = "Sea", color = Color3.fromHex("#5a9a9a") },
				{ name = "Bark", color = Color3.fromHex("#6a4a2a") },
			},
			brows = {
				{ name = "Moss", color = Color3.fromHex("#4a5a3a") },
				{ name = "Bark", color = Color3.fromHex("#4a3424") },
				{ name = "Sea", color = Color3.fromHex("#3a5a5a") },
			},
			marks = {
				{ name = "Gold-green", color = Color3.fromHex("#ffffff") },
				{ name = "Autumn", color = Color3.fromHex("#e8b070") },
				{ name = "Frost", color = Color3.fromHex("#d0e0e8") },
			},
			partDyes = {
				{ name = "Spring", color = Color3.fromHex("#7f9a4e") },
				{ name = "Autumn", color = Color3.fromHex("#b0702e") },
				{ name = "Winter", color = Color3.fromHex("#9aa8a8") },
				{ name = "Bloom", color = Color3.fromHex("#b0607a") },
			},
			faces = {
				{ name = "Vanir_Shade", layer = "Shade" },
				{ name = "Vanir_MarksUnder", layer = "MarksUnder", tint = "mark" },
				{ name = "Brows", layer = "Brows", tint = "brow", style = true },
				{ name = "Whites", layer = "Whites", style = true },
				{ name = "Iris_goat", layer = "Iris", tint = "eye", style = true },
				{ name = "Shine", layer = "Shine", style = true },
				{ name = "Mouth", layer = "Mouth", tint = "lip", style = true },
			},
			slots = {
				{
					slot = "Growth",
					anchor = "Head",
					shapes = {
						{
							shape = "Growth_Leaves",
							meshes = {
								{ name = "Vanir_Growth_Leaves_PartDark", channel = "partDark", size = { 1.7969, 0.2874, 0.3986 }, offset = { 0, 0.2814, 0.2115 } },
								{ name = "Vanir_Growth_Leaves_Inner", channel = "inner", size = { 1.7408, 0.2479, 0.3793 }, offset = { 0, 0.2749, 0.2019 } },
								{ name = "Vanir_Growth_Leaves_Part", channel = "part", size = { 1.6864, 0.2304, 0.1344 }, offset = { 0, 0.2832, 0.2196 } },
								{ name = "Vanir_Growth_Leaves_Gold", channel = "gold", size = { 1.2852, 0.07, 0.07 }, offset = { 0, 0.264, -0.12 } },
							},
						},
					},
				},
			},
		},
	},
}
end
MODS["RaceAssetIds"] = function()
--!strict
-- Elysium race face images: Roblox asset id per face layer (0 = not uploaded yet; RaceBodies then
-- draws the old part-built eyes). Filled in after the upload in Studio; export.cjs keeps the ids
-- already here and adds new layer names as 0. ReplicatedStorage.RaceAssetIds.

return {
	Faces = {
		["Face_Steady_Brows"] = 76606333287932,
		["Face_Steady_Whites"] = 117119223202870,
		["Face_Steady_Iris_round"] = 75244780593554,
		["Face_Steady_Shine"] = 82204024356439,
		["Face_Steady_Mouth"] = 97031520817243,
		["Face_Keen_Brows"] = 138844540140236,
		["Face_Keen_Whites"] = 106616245260683,
		["Face_Keen_Iris_round"] = 121320197278360,
		["Face_Keen_Shine"] = 107922067614871,
		["Face_Keen_Mouth"] = 71137082356952,
		["Face_Hooded_Brows"] = 71432644275888,
		["Face_Hooded_Whites"] = 131995404831381,
		["Face_Hooded_Iris_round"] = 106431699532322,
		["Face_Hooded_Shine"] = 72363140148927,
		["Face_Hooded_Mouth"] = 79887628074973,
		["Face_Bright_Brows"] = 72443560401702,
		["Face_Bright_Whites"] = 125549660345343,
		["Face_Bright_Iris_round"] = 98854485618934,
		["Face_Bright_Shine"] = 133614525777323,
		["Face_Bright_Mouth"] = 74512633071889,
		["Face_Stern_Brows"] = 110598520209734,
		["Face_Stern_Whites"] = 136291381004428,
		["Face_Stern_Iris_round"] = 134217018099583,
		["Face_Stern_Shine"] = 126105040148411,
		["Face_Stern_Mouth"] = 103757760954846,
		["Face_Sly_Brows"] = 86333449449323,
		["Face_Sly_Whites"] = 126549127472831,
		["Face_Sly_Iris_round"] = 136418203925084,
		["Face_Sly_Shine"] = 81934653091302,
		["Face_Sly_Mouth"] = 122231893124035,
		["Face_Weary_Brows"] = 99707475462656,
		["Face_Weary_Whites"] = 89511847284431,
		["Face_Weary_Iris_round"] = 128517907393213,
		["Face_Weary_Shine"] = 107584051755364,
		["Face_Weary_Mouth"] = 123858548093333,
		["Face_Proud_Brows"] = 130531635123952,
		["Face_Proud_Whites"] = 72104302513144,
		["Face_Proud_Iris_round"] = 100522609674510,
		["Face_Proud_Shine"] = 92291360021936,
		["Face_Proud_Mouth"] = 114615833804746,
		["Face_Wary_Brows"] = 94428453501726,
		["Face_Wary_Whites"] = 118513679260381,
		["Face_Wary_Iris_round"] = 82206328278335,
		["Face_Wary_Shine"] = 112859611889347,
		["Face_Wary_Mouth"] = 89680027251954,
		["Face_Grim_Brows"] = 83873097578208,
		["Face_Grim_Whites"] = 110731018156013,
		["Face_Grim_Iris_round"] = 99220504266509,
		["Face_Grim_Shine"] = 135433624539277,
		["Face_Grim_Mouth"] = 135949297906904,
		["Face_Gentle_Brows"] = 110120466325307,
		["Face_Gentle_Whites"] = 92851604788713,
		["Face_Gentle_Iris_round"] = 85049218458804,
		["Face_Gentle_Shine"] = 77366967767547,
		["Face_Gentle_Mouth"] = 91085968376410,
		["Face_Glare_Whites"] = 87250344638730,
		["Face_Glare_Iris_glare"] = 127419662167516,
		["Face_Glare_Shine"] = 122298030009125,
		["Face_Sleepless_Whites"] = 109709445408886,
		["Face_Sleepless_Iris_dull"] = 94751843088412,
		["Face_Sleepless_Shine"] = 82760277965412,
		["Face_Mismatched_Whites"] = 119792631174695,
		["Face_Mismatched_Iris_mismatch"] = 118235171013824,
		["Face_Mismatched_Shine"] = 127627192202038,
		["Face_Scarred_Whites"] = 107909349925423,
		["Face_Scarred_Iris_scar"] = 72228024451556,
		["Face_Scarred_Shine"] = 86765585848562,
		["Face_Squint_Whites"] = 90755953276364,
		["Face_Squint_Iris_shut"] = 90755953276364,
		["Face_Squint_Shine"] = 104069669161871,
		["Face_Teary_Whites"] = 122254419915983,
		["Face_Teary_Iris_teary"] = 121482014797145,
		["Face_Teary_Shine"] = 113061349106502,
		["Face_Starstruck_Whites"] = 115062661335419,
		["Face_Starstruck_Iris_star"] = 123064721646893,
		["Face_Starstruck_Shine"] = 99483332647256,
		["Face_Pinpoint_Whites"] = 116134765783170,
		["Face_Pinpoint_Iris_pinpoint"] = 111459374152676,
		["Face_Pinpoint_Shine"] = 117989588382222,
		["Face_Spiral_Whites"] = 109653201479300,
		["Face_Spiral_Iris_spiral"] = 135977879435909,
		["Face_Spiral_Shine"] = 71069053467479,
		["Face_Hollow_Whites"] = 138698358716810,
		["Face_Hollow_Iris_hollow"] = 99078918101869,
		["Face_Hollow_Shine"] = 78582038427147,
		["Face_Cross_Whites"] = 89319722775647,
		["Face_Cross_Iris_cross"] = 132729523353656,
		["Face_Cross_Shine"] = 106133551950396,
		["Face_Ghost_Whites"] = 79217572544324,
		["Face_Ghost_Iris_ghost"] = 114366660192341,
		["Face_Ghost_Shine"] = 96630006055294,
		["Face_Fierce_Brows"] = 74939644868302,
		["Face_Fierce_Whites"] = 99393520517700,
		["Face_Fierce_Iris_round"] = 95072805078378,
		["Face_Fierce_Shine"] = 119536477550892,
		["Face_Fierce_Mouth"] = 118702765672280,
		["Face_Eclipse_Whites"] = 99100582747582,
		["Face_Eclipse_Iris_eclipse"] = 115117510592494,
		["Face_Eclipse_Shine"] = 73000136081978,
		["Face_Lotus_Whites"] = 93207362218216,
		["Face_Lotus_Iris_lotus"] = 89601677418962,
		["Face_Lotus_Shine"] = 108829492724236,
		["Face_Crowned_Whites"] = 136614357934345,
		["Face_Crowned_Iris_crown"] = 90755953276364,
		["Face_Crowned_Shine"] = 117030626886083,
		["Face_Voidstar_Whites"] = 81562359464778,
		["Face_Voidstar_Iris_voidstar"] = 75477423886608,
		["Face_Voidstar_Shine"] = 107808675827974,
		["Face_Steady_BrowsThick"] = 72445407084610,
		["Face_Keen_BrowsThick"] = 87780018202265,
		["Face_Hooded_BrowsThick"] = 110458576000589,
		["Face_Bright_BrowsThick"] = 72123665200645,
		["Face_Stern_BrowsThick"] = 83014328965174,
		["Face_Sly_BrowsThick"] = 78238607038282,
		["Face_Weary_BrowsThick"] = 89913849186841,
		["Face_Proud_BrowsThick"] = 110075577554980,
		["Face_Wary_BrowsThick"] = 120724081131536,
		["Face_Grim_BrowsThick"] = 101953114840026,
		["Face_Gentle_BrowsThick"] = 135155625604323,
		["Face_Fierce_BrowsThick"] = 119814644951864,
		["Face_Steady_Iris_slit"] = 131876297529829,
		["Face_Keen_Iris_slit"] = 112413998436224,
		["Face_Hooded_Iris_slit"] = 94258483097898,
		["Face_Bright_Iris_slit"] = 114575545483801,
		["Face_Stern_Iris_slit"] = 79973632236579,
		["Face_Sly_Iris_slit"] = 76855803561120,
		["Face_Weary_Iris_slit"] = 71334669050418,
		["Face_Proud_Iris_slit"] = 100868935479668,
		["Face_Wary_Iris_slit"] = 119177912674955,
		["Face_Grim_Iris_slit"] = 117694663933156,
		["Face_Gentle_Iris_slit"] = 101533423222141,
		["Face_Fierce_Iris_slit"] = 78453237845296,
		["Face_Steady_Iris_glow"] = 75621288574264,
		["Face_Keen_Iris_glow"] = 111827246056166,
		["Face_Hooded_Iris_glow"] = 128950670006495,
		["Face_Bright_Iris_glow"] = 139294083101334,
		["Face_Stern_Iris_glow"] = 83004746150208,
		["Face_Sly_Iris_glow"] = 109515572452389,
		["Face_Weary_Iris_glow"] = 140198720394152,
		["Face_Proud_Iris_glow"] = 116808907640333,
		["Face_Wary_Iris_glow"] = 103238141676709,
		["Face_Grim_Iris_glow"] = 100496550336767,
		["Face_Gentle_Iris_glow"] = 96435545484025,
		["Face_Fierce_Iris_glow"] = 119208973921074,
		["Face_Steady_Iris_none"] = 133926995671457,
		["Face_Keen_Iris_none"] = 92444696537198,
		["Face_Hooded_Iris_none"] = 94545100055521,
		["Face_Bright_Iris_none"] = 137087239206683,
		["Face_Stern_Iris_none"] = 72174020425031,
		["Face_Sly_Iris_none"] = 132862484916686,
		["Face_Weary_Iris_none"] = 74152561574617,
		["Face_Proud_Iris_none"] = 134499553648607,
		["Face_Wary_Iris_none"] = 85141959233717,
		["Face_Grim_Iris_none"] = 132852722047222,
		["Face_Gentle_Iris_none"] = 132344370699689,
		["Face_Fierce_Iris_none"] = 124523814188632,
		["Face_Steady_Whites_rune"] = 118951894199938,
		["Face_Steady_Iris_rune"] = 124997896467646,
		["Face_Keen_Whites_rune"] = 132950479204953,
		["Face_Keen_Iris_rune"] = 118621961624434,
		["Face_Hooded_Whites_rune"] = 74848966701858,
		["Face_Hooded_Iris_rune"] = 133765725716615,
		["Face_Bright_Whites_rune"] = 136530656103745,
		["Face_Bright_Iris_rune"] = 139402176908858,
		["Face_Stern_Whites_rune"] = 118920654753329,
		["Face_Stern_Iris_rune"] = 131602761729412,
		["Face_Sly_Whites_rune"] = 118135809222921,
		["Face_Sly_Iris_rune"] = 112939413626717,
		["Face_Weary_Whites_rune"] = 107113134316485,
		["Face_Weary_Iris_rune"] = 139916674541670,
		["Face_Proud_Whites_rune"] = 91055475024030,
		["Face_Proud_Iris_rune"] = 126818540476605,
		["Face_Wary_Whites_rune"] = 81719846255298,
		["Face_Wary_Iris_rune"] = 101781996803171,
		["Face_Grim_Whites_rune"] = 91939684887836,
		["Face_Grim_Iris_rune"] = 98418764692324,
		["Face_Gentle_Whites_rune"] = 83357378623986,
		["Face_Gentle_Iris_rune"] = 103130059733765,
		["Face_Fierce_Whites_rune"] = 125658361770055,
		["Face_Fierce_Iris_rune"] = 101691742145846,
		["Face_Steady_Iris_goat"] = 135381425100692,
		["Face_Keen_Iris_goat"] = 106263477320218,
		["Face_Hooded_Iris_goat"] = 104663172757059,
		["Face_Bright_Iris_goat"] = 77844292312344,
		["Face_Stern_Iris_goat"] = 92570964388940,
		["Face_Sly_Iris_goat"] = 101871781556126,
		["Face_Weary_Iris_goat"] = 128527289921197,
		["Face_Proud_Iris_goat"] = 122362857227993,
		["Face_Wary_Iris_goat"] = 88885481664022,
		["Face_Grim_Iris_goat"] = 116386848876951,
		["Face_Gentle_Iris_goat"] = 122070016220188,
		["Face_Fierce_Iris_goat"] = 110742402167302,
		["Extra_Freckles"] = 124705004249812,
		["Extra_CheekScar"] = 111906926955109,
		["Extra_LipScar"] = 86117701763128,
		["Extra_NoseScar"] = 112664321667317,
		["Extra_Bandage"] = 109531094949528,
		["Extra_EyeStripes"] = 106375211517211,
		["Extra_WarPaint"] = 133514115747105,
		["Extra_Tear"] = 120721653317645,
		["Extra_Runes"] = 85017577659726,
		["Extra_NoseRing"] = 82203651189875,
		["Extra_BrowRings"] = 134150682614460,
		["Extra_Mole"] = 76921200283630,
		["Human_Shade"] = 117606972719579,
		["Human_MarksUnder"] = 83002048061282,
		["Dwarf_Shade"] = 108336533993650,
		["Dwarf_MarksUnder"] = 131073059038095,
		["Dwarf_MarksOver"] = 136860339820887,
		["Vampire_Shade"] = 111457453707698,
		["Vampire_MarksUnder"] = 106987835305364,
		["Vampire_MarksOver"] = 76595699321231,
		["Werewolf_Shade"] = 128795745118562,
		["Werewolf_MarksUnder"] = 102654620845418,
		["Werewolf_MarksOver"] = 74307951525715,
		["HighElf_Shade"] = 117606972719579,
		["HighElf_MarksUnder"] = 134653818673290,
		["HighElf_MarksOver"] = 103400282949945,
		["WoodElf_Shade"] = 136581634950943,
		["WoodElf_MarksOver"] = 78116392455025,
		["Tiefling_Shade"] = 136581634950943,
		["Tiefling_MarksOver"] = 104077180549358,
		["Orc_Shade"] = 128795745118562,
		["Orc_MarksUnder"] = 88808246665796,
		["Orc_MarksOver"] = 139170480871761,
		["Aesir_Shade"] = 136581634950943,
		["Aesir_MarksUnder"] = 134576183392233,
		["Aesir_MarksOver"] = 78640139482149,
		["Vanir_Shade"] = 132890370975900,
		["Vanir_MarksUnder"] = 94361549148358,
	},
}
end
MODS["RaceBodies"] = function()
--!strict
-- Elysium: Ringbearers. Race base bodies (shared: server on real characters, client on previews).
-- Depends on: RaceLookData (generated race data), RaceAssetIds (face image ids), ReplicatedStorage.RaceParts
--   (MeshParts for race parts, imported from roblox/assets/races/parts). RaceData holds names and blurbs.
-- API: get, heightStuds, skinColor, cleanLook, rollFace, describe, hairFrom, decorate, BodyParts, Races,
--   FaceStyles, FaceById, GradeWeights, FaceExtras, ExtraColors, CFG.
--
-- Every people is the blocky R15 body with the STANDARD Roblox head, so the player's own Roblox hair
-- sits as it does on their avatar (owner's rule, Dec 14). From the avatar only the hair is kept.
-- A people is told apart by its scales, skin range, a stack of face decals (shade, markings, brows,
-- eyes, mouth), each dyed from the look, and small mesh race parts (ears, horns, tusks, tails...).
-- Missing face images or meshes never break a body: it falls back to the old drawn eyes and simply
-- leaves out a part whose mesh is not in the place yet.
--
-- Scale reference: a Human is about 5.5 studs tall (1 m = 3 studs). Doors are 8 studs. The place's
-- Avatar Settings must not force one character height, or every people would be the same size.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local DATA = require(ReplicatedStorage:WaitForChild("RaceLookData")) :: any
local IDS = require(ReplicatedStorage:WaitForChild("RaceAssetIds")) :: any
local HAIR = require(ReplicatedStorage:WaitForChild("HairData")) :: any -- [ElysiumHair]
local HAIRVIS = require(ReplicatedStorage:WaitForChild("HairVisuals")) :: any -- [ElysiumHair]
local FACEITEMS = require(ReplicatedStorage:WaitForChild("FaceItems")) :: any -- [ElysiumFace]
local FACEVIS = require(ReplicatedStorage:WaitForChild("FaceItemVisuals")) :: any -- [ElysiumFace]

local RaceBodies = {}

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
RaceBodies.CFG = {
	StudsPerHeightScale = 5.5, -- 1.0 body height scale with the blocky R15 body
	HairTypes = { "Hair" }, -- avatar accessory types that count as hair
	PartsFolder = "RaceParts", -- ReplicatedStorage folder of race part MeshParts
	PartsModel = "ElysiumRaceParts", -- model under the character holding the welded parts
	FacePrefix = "ElysiumFace_", -- face decals on the head are named this plus the layer
	HeadRefHeight = 1.2, -- head height the part meshes were made for
	-- order of the face decals, bottom to top (ZIndex)
	FaceOrder = { "Shade", "MarksUnder", "Brows", "Whites", "Iris", "Shine", "Mouth", "MarksOver", "Extra1", "Extra2" },
	MaxExtras = 2, -- face extras (scars, paint, piercings) a player may pick
	-- shared with gear (ArmorVisuals, cloth): race-part slots a full helm hides (attribute
	-- HideUnderHelm on each part), and slots cloth drapes over (CollectionService tag)
	HideUnderHelm = { Ears = true, Horns = true, Circlet = true, Graft = true, Growth = true },
	ClothColliderSlots = { Tail = true },
	-- Head parts that sit where a player's Roblox hair sits grow by this much while the body wears
	-- hair, so horns and antlers still show above a big hairstyle (seen buried at 1.0 in Play).
	HairClearance = { Horns = 1.35, Graft = 1.2, Growth = 1.2 },
	-- Studio's OBJ importer turned the race meshes half a circle about Y (ram horns curled
	-- forward in Play); every race mesh is turned back by this about its own centre.
	MeshTurn = CFrame.Angles(0, math.pi, 0),
	-- The ear designs swept their tips forward. The imported ear meshes are already mirrored
	-- front to back, so they skip MeshTurn and are mirrored about the ear root (z, head units)
	-- instead; beads and gems hanging at the root keep their place.
	EarMirror = {
		Shapes = { Ears_Long = true, Ears_Droop = true, Ears_Orc = true },
		RootZ = 0.06,
		KeepChannels = { bead = true, gem = true },
	},
	ClothColliderTag = "ClothCollider",
	HeadCoveredAttr = "ElysiumHeadCovered", -- character attribute set by ArmorVisuals
	-- Since Roblox's dynamic head migration, Head = 0 spawns a dynamic MeshPart head with a baked
	-- face, and decals on it follow its UV atlas. The drawn faces need the classic head, so a
	-- classic-shaped shell (SpecialMesh Head) is welded over it and the dynamic head is hidden.
	HeadShell = {
		Name = "ElysiumHeadShell",
		Holder = "ElysiumHead", -- [ElysiumHead] a model around it: the engine stretches loose parts right under a scaled body when it enters the world
		MeshScale = 1.2, -- classic head mesh scale that draws a head HeadRefHeight studs tall
		PartSize = Vector3.new(2, 1, 1), -- classic head part box at that scale
	},
	-- Invisible eye targets over the drawn eyes, so the body X-ray menu can still pick and light
	-- the Eyes region (it reads parts with BodyRegion = "Eyes" in the ElysiumFace model).
	-- Fractions of the visible head size, measured from the face images (eye centres at 31% and
	-- 69% across, 45% down; eye 14% x 6.4%).
	EyeTargets = {
		Across = 0.1875,
		Up = 0.053,
		Depth = 0.46,
		Size = Vector3.new(0.14, 0.07, 0.04),
	},
	-- body types on top of each people's own scale
	BodyTypes = {
		{ name = "Lean", width = -0.08, depth = -0.06 },
		{ name = "Regular", width = 0, depth = 0 },
		{ name = "Large", width = 0.1, depth = 0.08 },
	},
	DefaultBodyType = 2,
	-- part channels: how dark the "dark" variants are, how pale fur tips are
	DarkenBy = 0.22,
	TipLighten = 0.6,
	MetalChannels = { gold = true, iron = true },
	-- face styles are rolled (Gakuran-style), never picked: grade weights come from RaceLookData
	FaceRerolls = 5, -- rerolls a player gets while making a character (the first roll is free)
	FaceImagePrefix = "Face_", -- shared face style images are named Face_<style id>_<layer name>
	-- fallback face (old drawn eyes and brows) while the face images are not uploaded
	Fallback = {
		EyeSize = Vector3.new(0.16, 0.2, 0.06), -- fraction of the head's size
		EyeSpacing = 0.21,
		EyeHeight = 0.06,
		FaceDepth = 0.48,
	},
}
local CFG = RaceBodies.CFG

---------------------------------------------------------------------------
-- Races: the generated data, plus the old fields callers read (scale, skins, build, eyes)
---------------------------------------------------------------------------
RaceBodies.FaceStyles = DATA.FaceStyles :: { any } -- { id, name, grade, eyes?, share? }
RaceBodies.GradeWeights = DATA.GradeWeights :: { [string]: number } -- roll weight per grade
RaceBodies.FaceExtras = DATA.FaceExtras :: { any } -- { id, name }, picked freely
RaceBodies.ExtraColors = DATA.ExtraColors :: { any } -- { name, color }
RaceBodies.FaceById = {} :: { [string]: any }
for _, st in ipairs(RaceBodies.FaceStyles) do RaceBodies.FaceById[st.id] = st end
local extraIds: { [string]: boolean } = {}
for _, e in ipairs(RaceBodies.FaceExtras) do extraIds[e.id] = true end
RaceBodies.Races = {} :: { [string]: any }
for id, r in pairs(DATA.Races) do
	local view = table.clone(r)
	view.eyeColor = r.eyes[1].color
	RaceBodies.Races[id] = view
end

function RaceBodies.get(raceId: string?): any
	return RaceBodies.Races[raceId or "Human"] or RaceBodies.Races.Human
end

-- Height in studs, for UI ("about 6.3 studs / 2.1 m")
function RaceBodies.heightStuds(raceId: string?): number
	return RaceBodies.get(raceId).scale.Height * CFG.StudsPerHeightScale
end

local function pick(list: { any }?, index: number?): Color3?
	if not list or #list == 0 then return nil end
	local e = list[index or 1] or list[1]
	return e.color
end

function RaceBodies.skinColor(raceId: string?, skinIndex: number?): Color3
	return pick(RaceBodies.get(raceId).skins, skinIndex) :: Color3
end

---------------------------------------------------------------------------
-- Look: what the player chose, saved on the character. Ids and numbers only.
--   skin, eye, brow, mark, part: palette indices (1 = default)
--   face: face style id (saved by id, so new styles never shift old saves); only the server
--     sets it (rollFace). extras: up to CFG.MaxExtras { id = extra id, color = ExtraColors index }
--   marks: false hides the markings; body: body type index
--   parts: shape index per race-part slot (0 = off, only for optional slots)
--   hideHair: helmet rule override (EquipmentService)
---------------------------------------------------------------------------
local function index(v: any, max: number, default: number, allowZero: boolean?): number
	local n = tonumber(v)
	if n and n == math.floor(n) and n <= max and (n >= 1 or (allowZero and n == 0)) then return n end
	return default
end

local function defaultFace(r: any): string
	return RaceBodies.FaceById[r.face] and r.face or RaceBodies.FaceStyles[1].id
end

-- trusted: true for looks the server stored or rolled itself. A client's face is never trusted:
-- it becomes the people's default face, and the server puts its own roll in afterwards.
function RaceBodies.cleanLook(raceId: string?, look: any, trusted: boolean?): any
	local r = RaceBodies.get(raceId)
	local raw = type(look) == "table" and look or {}
	local face = (trusted and type(raw.face) == "string" and RaceBodies.FaceById[raw.face]) and raw.face or defaultFace(r)
	local out: any = {
		face = face,
		skin = index(raw.skin, #r.skins, 1),
		eye = index(raw.eye, #r.eyes, 1),
		brow = index(raw.brow, #r.brows, 1),
		mark = index(raw.mark, #r.marks, 1),
		part = index(raw.part, r.partDyes and #r.partDyes or 1, 1),
		body = index(raw.body, #CFG.BodyTypes, CFG.DefaultBodyType),
		parts = {},
	}
	if raw.marks == false then out.marks = false end
	local rawParts = type(raw.parts) == "table" and raw.parts or {}
	for i, slot in ipairs(r.slots or {}) do
		out.parts[i] = index(rawParts[i], #slot.shapes, 1, slot.optional == true)
	end
	if type(raw.hideHair) == "boolean" then out.hideHair = raw.hideHair end
	-- [ElysiumHair] hair: a HairData style id, "Bald", or nil for the avatar's own hair; hairDye: HairData.Dyes index
	if HAIR.isStyle(raw.hair) then out.hair = raw.hair end
	out.hairDye = index(raw.hairDye, #HAIR.Dyes, HAIR.MATCH_BROWS)
	FACEITEMS.clean(raw, out, #HAIR.Dyes, trusted) -- [ElysiumFace] beard, beardDye, wears, earned
	out.extras = {}
	if type(raw.extras) == "table" then
		for i = 1, CFG.MaxExtras do
			local e = raw.extras[i]
			if type(e) == "table" and type(e.id) == "string" and extraIds[e.id] then
				table.insert(out.extras, { id = e.id, color = index(e.color, #RaceBodies.ExtraColors, 1) })
			end
		end
	end
	return out
end

-- Server only: roll a face style. Each grade has a weight (GradeWeights), split evenly between
-- the styles of that grade. rng: a Random (tests pass their own). Returns a face style id.
function RaceBodies.rollFace(rng: Random?): string
	local roll = rng or Random.new()
	local total = 0
	local byGrade: { [string]: { string } } = {}
	for _, st in ipairs(RaceBodies.FaceStyles) do
		if not byGrade[st.grade] then
			byGrade[st.grade] = {}
			total += RaceBodies.GradeWeights[st.grade] or 0
		end
		table.insert(byGrade[st.grade], st.id)
	end
	local at = roll:NextNumber() * total
	for grade, list in pairs(byGrade) do
		at -= RaceBodies.GradeWeights[grade] or 0
		if at < 0 then return list[roll:NextInteger(1, #list)] end
	end
	return RaceBodies.FaceStyles[1].id
end

---------------------------------------------------------------------------
-- HumanoidDescription for a body. hair = accessory specs from the player's avatar, already
-- filtered to hair (hairFrom). Head = 0 keeps the standard Roblox head.
---------------------------------------------------------------------------
function RaceBodies.describe(raceId: string?, look: any, hair: { any }?): HumanoidDescription
	local r = RaceBodies.get(raceId)
	local l = RaceBodies.cleanLook(raceId, look, true) -- shows a stored look as it is
	local skin = RaceBodies.skinColor(raceId, l.skin)
	local bt = CFG.BodyTypes[l.body]
	local d = Instance.new("HumanoidDescription")
	for _, prop in ipairs({ "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Face", "Shirt", "Pants", "GraphicTShirt" }) do
		(d :: any)[prop] = 0
	end
	for _, prop in ipairs({ "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" }) do
		(d :: any)[prop] = skin
	end
	d.HeightScale = r.scale.Height
	d.WidthScale = r.scale.Width + bt.width
	d.DepthScale = r.scale.Depth + bt.depth
	d.HeadScale = r.scale.Head
	d.BodyTypeScale = r.scale.BodyType
	d.ProportionScale = r.scale.Proportion
	pcall(function() (d :: any).UseAvatarSettings = false end)
	if hair and #hair > 0 and not l.hair then -- [ElysiumHair] a modelled style replaces the avatar's hair
		local ok = pcall(function() d:SetAccessories(hair, true) end)
		if not ok then
			-- older API: rigid hair only
			local ids = {}
			for _, a in ipairs(hair) do
				if not a.IsLayered then table.insert(ids, tostring(a.AssetId)) end
			end
			d.HairAccessory = table.concat(ids, ",")
		end
	end
	return d
end

-- Keep only the hair from an avatar's description.
function RaceBodies.hairFrom(avatarDescription: HumanoidDescription?): { any }
	local out = {}
	if not avatarDescription then return out end
	local ok, list = pcall(function() return avatarDescription:GetAccessories(true) end)
	if ok and list then
		for _, a in ipairs(list) do
			local t = a.AccessoryType
			local name = typeof(t) == "EnumItem" and t.Name or tostring(t)
			if table.find(CFG.HairTypes, name) then table.insert(out, a) end
		end
	else
		for id in string.gmatch(avatarDescription.HairAccessory or "", "%d+") do
			table.insert(out, { AssetId = tonumber(id), AccessoryType = Enum.AccessoryType.Hair, IsLayered = false })
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Decorate a spawned body: skin colour, face decals, race parts. Safe to call again:
-- it replaces what it made.
---------------------------------------------------------------------------
local BODY_PARTS = {
	"Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
	"RightUpperLeg", "RightLowerLeg", "RightFoot",
}
RaceBodies.BodyParts = BODY_PARTS

local function quiet(p: BasePart)
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
end

local function weld(p: BasePart, target: BasePart, cf: CFrame, parent: Instance)
	quiet(p)
	p.CFrame = cf
	local w = Instance.new("Weld") -- [ElysiumHead] fixed offset: a WeldConstraint takes its offset later, when the rig has already moved the head
	w.Part0, w.Part1, w.C0 = target, p, target.CFrame:ToObjectSpace(cf)
	w.Parent = p
	p.Parent = parent
end

local function clearFace(head: BasePart, char: Model)
	for _, d in ipairs(head:GetChildren()) do
		if d:IsA("Decal") and (d.Name:lower() == "face" or d.Name:sub(1, #CFG.FacePrefix) == CFG.FacePrefix) then d:Destroy() end
	end
	for _, name in ipairs({ "ElysiumFace", CFG.HeadShell.Holder, CFG.HeadShell.Name }) do
		local old = char:FindFirstChild(name)
		if old then old:Destroy() end
	end
	if head:IsA("MeshPart") then head.Transparency = 0 end -- faceSurface hides it again
end

-- The surface the face is drawn on: the head itself when it is classic, else a classic shell
-- welded over the dynamic head (which is hidden; its hair attachments still carry the hair).
local function faceSurface(char: Model, head: BasePart, skin: Color3): BasePart
	if not head:IsA("MeshPart") then return head end
	local H = CFG.HeadShell
	local s = head.Size.Y / CFG.HeadRefHeight
	local shell = Instance.new("Part")
	shell.Name = H.Name
	shell.Size = H.PartSize * s
	shell.Color = skin
	shell.Material = Enum.Material.SmoothPlastic
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Scale = Vector3.one * H.MeshScale -- [ElysiumHead] a Head mesh grows with its part already; times s drew it s twice
	mesh.Parent = shell
	local holder = Instance.new("Model") -- [ElysiumHead]
	holder.Name = H.Holder
	weld(shell, head, head.CFrame, holder)
	shell.CastShadow = true
	holder.Parent = char
	head.Transparency = 1
	head.TextureID = "" -- the baked dynamic face would show through X-ray views
	for _, d in ipairs(head:GetChildren()) do
		if d:IsA("Decal") then d:Destroy() end
	end
	return shell
end

-- invisible eye targets over the drawn eyes (see CFG.EyeTargets)
local function eyeTargets(char: Model, surface: BasePart, r: any, l: any)
	local E = CFG.EyeTargets
	local face = Instance.new("Model")
	face.Name = "ElysiumFace"
	face.Parent = char
	local d = surface.Size.Y * (surface == char:FindFirstChild("Head") and 1 or CFG.HeadShell.MeshScale)
	for _, side in ipairs({ -1, 1 }) do
		local eye = Instance.new("Part")
		eye.Name = side < 0 and "EyeL" or "EyeR"
		eye.Size = E.Size * d
		eye.Transparency = 1
		eye.Material = Enum.Material.SmoothPlastic
		eye.Color = pick(r.eyes, l.eye) :: Color3
		eye:SetAttribute("BodyRegion", "Eyes")
		weld(eye, surface, surface.CFrame * CFrame.new(side * E.Across * d, E.Up * d, -E.Depth * d), face)
	end
end

-- the tint of a face layer from the look
local function layerColor(r: any, l: any, tint: string?): Color3
	if tint == "eye" then return pick(r.eyes, l.eye) :: Color3 end
	if tint == "brow" then return pick(r.brows, l.brow) :: Color3 end
	if tint == "mark" then return pick(r.marks, l.mark) :: Color3 end
	if tint == "lip" then return r.lip or Color3.new(1, 1, 1) end
	return Color3.new(1, 1, 1)
end

-- the image name of a layer: a face style layer names the shared image of the chosen style.
-- Special eyes replace the people's pupil; brows and mouth may be the base style's (share).
local function imageName(f: any, l: any): string
	if not f.style then return f.name end
	local st = RaceBodies.FaceById[l.face]
	local name = f.name
	if st.eyes and f.layer == "Iris" then name = "Iris_" .. st.eyes end
	if st.eyes and f.layer == "Whites" then name = "Whites" end
	local id = (st.share and (f.layer == "Brows" or f.layer == "Mouth")) and st.share or st.id
	return CFG.FaceImagePrefix .. id .. "_" .. name
end

-- the layers a look shows: eye whites of a people without them only come with special eyes
local function shown(f: any, l: any): boolean
	if l.beard and f.name == "Race2_Dwarf_Marks" then return false end -- [ElysiumFace] a modelled beard replaces the painted one
	if f.eyesOnly and not RaceBodies.FaceById[l.face].eyes then return false end
	local isMark = f.layer == "MarksUnder" or f.layer == "MarksOver"
	return not (isMark and l.marks == false)
end

local function hasImages(r: any, l: any): boolean
	for _, f in ipairs(r.faces or {}) do
		if shown(f, l) and (IDS.Faces[imageName(f, l)] or 0) == 0 then return false end
	end
	for _, e in ipairs(l.extras or {}) do
		if (IDS.Faces["Extra_" .. e.id] or 0) == 0 then return false end
	end
	return r.faces ~= nil and #r.faces > 0
end

local function faceDecals(head: BasePart, r: any, l: any)
	for _, f in ipairs(r.faces) do
		if shown(f, l) then
			local d = Instance.new("Decal")
			d.Name = CFG.FacePrefix .. f.layer
			d.Face = Enum.NormalId.Front
			d.Texture = "rbxassetid://" .. tostring(IDS.Faces[imageName(f, l)])
			d.Color3 = layerColor(r, l, f.tint)
			d.ZIndex = table.find(CFG.FaceOrder, f.layer) or 1
			d.Parent = head
		end
	end
end

-- the picked extras: one Decal each, above the face, dyed from ExtraColors
local function extraDecals(head: BasePart, l: any)
	for i, e in ipairs(l.extras or {}) do
		local d = Instance.new("Decal")
		d.Name = CFG.FacePrefix .. "Extra" .. i
		d.Face = Enum.NormalId.Front
		d.Texture = "rbxassetid://" .. tostring(IDS.Faces["Extra_" .. e.id])
		d.Color3 = (RaceBodies.ExtraColors[e.color] or RaceBodies.ExtraColors[1]).color
		d.ZIndex = table.find(CFG.FaceOrder, "Extra" .. i) or #CFG.FaceOrder
		d.Parent = head
	end
end

-- The old face: two eye parts and two brow parts, used until the images are uploaded
local function fallbackFace(char: Model, head: BasePart, r: any, l: any)
	local face = Instance.new("Model")
	face.Name = "ElysiumFace"
	face.Parent = char
	local F, s = CFG.Fallback, head.Size
	for _, side in ipairs({ -1, 1 }) do
		local eye = Instance.new("Part")
		eye.Name = side < 0 and "EyeL" or "EyeR"
		eye.Size = Vector3.new(s.X * F.EyeSize.X, s.Y * F.EyeSize.Y, s.Z * F.EyeSize.Z)
		eye.Material = Enum.Material.SmoothPlastic
		eye.Color = pick(r.eyes, l.eye) :: Color3
		eye:SetAttribute("BodyRegion", "Eyes")
		weld(eye, head, head.CFrame * CFrame.new(side * s.X * F.EyeSpacing, s.Y * F.EyeHeight, -s.Z * F.FaceDepth), face)
		local brow = Instance.new("Part")
		brow.Name = side < 0 and "BrowL" or "BrowR"
		brow.Size = Vector3.new(s.X * 0.22, s.Y * 0.05, s.Z * 0.05)
		brow.Material = Enum.Material.SmoothPlastic
		brow.Color = pick(r.brows, l.brow) :: Color3
		weld(brow, head, head.CFrame * CFrame.new(side * s.X * F.EyeSpacing, s.Y * (F.EyeHeight + 0.17), -s.Z * (F.FaceDepth - 0.005)), face)
	end
end

local function channelColor(r: any, l: any, skin: Color3, channel: string): Color3
	local black, white = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
	local dye = pick(r.partDyes, l.part) or skin
	local fur = pick(r.brows, l.brow) :: Color3
	if channel == "skin" then return skin end
	if channel == "skinDark" then return skin:Lerp(black, CFG.DarkenBy) end
	if channel == "hair" then return fur end
	if channel == "hairTip" then return fur:Lerp(white, CFG.TipLighten) end
	if channel == "part" then return dye end
	if channel == "partDark" then return dye:Lerp(black, CFG.DarkenBy) end
	return DATA.Fixed[channel] or white
end

local function bodyHeightScale(char: Model): number
	local hum = char:FindFirstChildOfClass("Humanoid")
	local v = hum and hum:FindFirstChild("BodyHeightScale")
	return (v and v:IsA("NumberValue")) and v.Value or 1
end

-- does the body wear Roblox hair (the avatar's hair accessories)?
local function wearsHair(char: Model): boolean
	for _, acc in ipairs(char:GetChildren()) do
		if acc:IsA("Accessory") then
			local ok, t = pcall(function() return (acc :: any).AccessoryType end)
			if ok and t == Enum.AccessoryType.Hair then return true end
		end
	end
	return false
end

local function raceParts(char: Model, r: any, l: any, skin: Color3)
	local old = char:FindFirstChild(CFG.PartsModel)
	if old then old:Destroy() end
	local folder = ReplicatedStorage:FindFirstChild(CFG.PartsFolder)
	local head = char:FindFirstChild("Head") :: BasePart?
	local waist = char:FindFirstChild("LowerTorso") :: BasePart?
	if not (folder and r.slots and #r.slots > 0) then return end
	local hair = wearsHair(char)
	local holder = Instance.new("Model")
	holder.Name = CFG.PartsModel
	holder.Parent = char
	for i, slot in ipairs(r.slots) do
		local shape = slot.shapes[l.parts[i] or 1]
		local anchor = slot.anchor == "Waist" and waist or head
		if shape and anchor then
			local scale, base
			if slot.anchor == "Waist" then
				scale = bodyHeightScale(char)
				base = anchor.CFrame * CFrame.new(0, -anchor.Size.Y / 2, anchor.Size.Z / 2)
			else
				scale = anchor.Size.Y / CFG.HeadRefHeight * (hair and CFG.HairClearance[slot.slot] or 1)
				base = anchor.CFrame
			end
			local mirror = CFG.EarMirror.Shapes[shape.shape] == true
			for _, m in ipairs(shape.meshes) do
				local oz, turn = m.offset[3], CFG.MeshTurn
				if mirror and not CFG.EarMirror.KeepChannels[m.channel] then
					oz, turn = 2 * CFG.EarMirror.RootZ - oz, CFrame.identity
				end
				local template = folder:FindFirstChild(m.name)
				if template and template:IsA("BasePart") then
					local p = template:Clone()
					p.Size = Vector3.new(m.size[1], m.size[2], m.size[3]) * scale
					p.Color = channelColor(r, l, skin, m.channel)
					p.Material = CFG.MetalChannels[m.channel] and Enum.Material.Metal or Enum.Material.SmoothPlastic
					p:SetAttribute("RaceSlot", slot.slot)
					p:SetAttribute("HideUnderHelm", CFG.HideUnderHelm[slot.slot] == true)
					-- ArmorVisuals sets ElysiumHeadCovered under hoods and helms; rebuilt parts follow it
					if CFG.HideUnderHelm[slot.slot] and char:GetAttribute(CFG.HeadCoveredAttr) == true then p.Transparency = 1 end
					if CFG.ClothColliderSlots[slot.slot] then CollectionService:AddTag(p, CFG.ClothColliderTag) end
					weld(p, anchor, base * CFrame.new(Vector3.new(m.offset[1], m.offset[2], oz) * scale) * turn, holder)
				end
			end
		end
	end
end

-- [ElysiumFace] The beard and face items of a look, on a body that is already decorated.
function RaceBodies.wearFace(char: Model, raceId: string?, look: any)
	local r = RaceBodies.get(raceId)
	FACEVIS.wear(char, look, HAIR.dye(look.beardDye, pick(r.brows, look.brow) :: Color3), RaceBodies.skinColor(raceId, look.skin))
end

function RaceBodies.decorate(char: Model, raceId: string?, look: any)
	local r = RaceBodies.get(raceId)
	local l = RaceBodies.cleanLook(raceId, look, true) -- shows a stored look as it is
	local skin = RaceBodies.skinColor(raceId, l.skin)
	for _, name in ipairs(BODY_PARTS) do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") then p.Color = skin end
	end
	local head = char:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then return end
	clearFace(head, char)
	if hasImages(r, l) then
		local surface = faceSurface(char, head, skin)
		faceDecals(surface, r, l)
		extraDecals(surface, l)
		eyeTargets(char, surface, r, l)
	else
		fallbackFace(char, head, r, l)
	end
	HAIRVIS.clear(char) -- [ElysiumHair]
	if l.hair then
		HAIRVIS.dropAvatarHair(char)
		HAIRVIS.wear(char, l.hair, HAIR.dye(l.hairDye, pick(r.brows, l.brow) :: Color3), skin)
	end
	raceParts(char, r, l, skin)
	RaceBodies.wearFace(char, raceId, l) -- [ElysiumFace]
end

return RaceBodies
end
MODS["HairShapes"] = function()
--!strict
-- Purpose: the hairstyles and where their meshes sit (GENERATED by roblox/models/hair/export.py; do not edit).
-- Dependencies: none (pure data). Studs, in the space of a head 1.2 studs tall: x right, y up, -z the face.
-- Public API: { Groups = { name }, Styles = { { id, name, group, tris, pivot?, meshes = { { channel, size, offset } } } } }.

return {
	Groups = { "Cropped", "Short", "Medium", "Long", "Tails", "Buns", "Braids", "Curls", "Locs", "Warrior" },
	Styles = {
		{ id = "Buzz", name = "Buzz cut", group = "Cropped", tris = 1008, meshes = { { channel = "Stubble", size = { 1.2401, 1.0924, 1.1971 }, offset = { 0, 0.0798, 0.0231 } } } },
		{ id = "BuzzPeak", name = "Widow's crop", group = "Cropped", tris = 2424, meshes = { { channel = "Hair", size = { 1.29, 1.1364, 1.2737 }, offset = { 0.0045, 0.0959, 0.0229 } } } },
		{ id = "Crew", name = "Crew cut", group = "Cropped", tris = 1928, meshes = { { channel = "Hair", size = { 1.2109, 0.4619, 1.146 }, offset = { 0, 0.5111, -0.0195 } }, { channel = "Stubble", size = { 1.2401, 1.0924, 1.1971 }, offset = { 0, 0.0798, 0.0231 } } } },
		{ id = "Caesar", name = "Caesar", group = "Cropped", tris = 2570, meshes = { { channel = "Hair", size = { 1.3289, 1.1905, 1.3476 }, offset = { 0.0042, 0.1024, 0.0031 } } } },
		{ id = "FrenchCrop", name = "Textured crop", group = "Cropped", tris = 1892, meshes = { { channel = "Hair", size = { 1.0417, 0.5123, 1.2589 }, offset = { 0, 0.5235, -0.0666 } }, { channel = "Stubble", size = { 1.2339, 1.0874, 1.1911 }, offset = { 0, 0.0783, 0.0228 } } } },
		{ id = "Tonsure", name = "Monk's tonsure", group = "Cropped", tris = 1378, meshes = { { channel = "Hair", size = { 1.3951, 1.0421, 1.3304 }, offset = { 0.0005, 0.0402, 0.0277 } } } },
		{ id = "Balding", name = "Old soldier's fringe", group = "Cropped", tris = 1166, meshes = { { channel = "Hair", size = { 1.3859, 0.936, 0.9277 }, offset = { 0.0035, -0.0095, 0.2403 } } } },
		{ id = "SidePart", name = "Side part", group = "Short", tris = 2800, meshes = { { channel = "Hair", size = { 1.4483, 1.1838, 1.3535 }, offset = { -0.0059, 0.1473, 0.0704 } } } },
		{ id = "SlickBack", name = "Slicked back", group = "Short", tris = 2174, meshes = { { channel = "Hair", size = { 1.4914, 1.2323, 1.3526 }, offset = { 0, 0.1275, 0.0813 } } } },
		{ id = "Quiff", name = "Quiff", group = "Short", tris = 1772, meshes = { { channel = "Hair", size = { 1.1925, 0.5838, 1.2006 }, offset = { 0, 0.5983, -0.0488 } }, { channel = "Stubble", size = { 1.2339, 1.0874, 1.1911 }, offset = { 0, 0.0783, 0.0228 } } } },
		{ id = "Pompadour", name = "Pompadour", group = "Short", tris = 2860, meshes = { { channel = "Hair", size = { 1.5147, 1.4622, 1.3455 }, offset = { 0.0002, 0.2373, 0.0061 } } } },
		{ id = "SweptUndercut", name = "Swept undercut", group = "Short", tris = 1928, meshes = { { channel = "Hair", size = { 1.1234, 0.7928, 1.1578 }, offset = { -0.2074, 0.4046, -0.0347 } }, { channel = "Stubble", size = { 1.2339, 1.0874, 1.1911 }, offset = { 0, 0.0783, 0.0228 } } } },
		{ id = "Spiky", name = "Short spikes", group = "Short", tris = 2036, meshes = { { channel = "Hair", size = { 1.4944, 1.529, 1.5384 }, offset = { -0.0675, 0.318, -0.0688 } } } },
		{ id = "Tousled", name = "Tousled", group = "Short", tris = 2274, meshes = { { channel = "Hair", size = { 1.4858, 1.2307, 1.5153 }, offset = { 0.0098, 0.1707, 0.0196 } } } },
		{ id = "Bedhead", name = "Bedhead", group = "Short", tris = 1932, meshes = { { channel = "Hair", size = { 1.4845, 1.3533, 1.4935 }, offset = { 0.0065, 0.1973, 0.0327 } } } },
		{ id = "BowlCut", name = "Bowl cut", group = "Short", tris = 3652, meshes = { { channel = "Hair", size = { 1.5109, 0.7577, 1.4747 }, offset = { 0.0001, 0.319, 0.0184 } }, { channel = "Stubble", size = { 1.2339, 1.0874, 1.1911 }, offset = { 0, 0.0783, 0.0228 } } } },
		{ id = "EmoFringe", name = "Heavy side fringe", group = "Short", tris = 2760, meshes = { { channel = "Hair", size = { 1.4329, 1.1553, 1.4291 }, offset = { -0.0053, 0.133, 0.0464 } } } },
		{ id = "Fauxhawk", name = "Fauxhawk", group = "Short", tris = 2342, meshes = { { channel = "Hair", size = { 1.3066, 1.3892, 1.2244 }, offset = { 0.0002, 0.2045, 0.0503 } } } },
		{ id = "FlatTop", name = "Flat top", group = "Short", tris = 3482, meshes = { { channel = "Hair", size = { 1.1945, 0.5672, 1.211 }, offset = { 0.0026, 0.5622, -0.0016 } }, { channel = "Stubble", size = { 1.2339, 1.0874, 1.1911 }, offset = { 0, 0.0783, 0.0228 } } } },
		{ id = "Pixie", name = "Pixie cut", group = "Short", tris = 2732, meshes = { { channel = "Hair", size = { 1.4461, 1.1629, 1.3884 }, offset = { -0.0035, 0.1369, 0.0658 } } } },
		{ id = "Curtains", name = "Curtains", group = "Medium", tris = 2154, meshes = { { channel = "Hair", size = { 1.5405, 1.1507, 1.3717 }, offset = { -0.0001, 0.1081, 0.0991 } } } },
		{ id = "Shag", name = "Shag", group = "Medium", tris = 3124, meshes = { { channel = "Hair", size = { 1.6351, 1.2737, 1.4979 }, offset = { 0.0006, 0.0469, 0.0656 } } } },
		{ id = "WolfCut", name = "Wolf cut", group = "Medium", tris = 3828, meshes = { { channel = "Hair", size = { 1.6931, 1.786, 1.5601 }, offset = { 0, -0.2057, 0.0635 } } } },
		{ id = "Mullet", name = "Mullet", group = "Medium", tris = 2590, meshes = { { channel = "Hair", size = { 1.6315, 1.7292, 1.5096 }, offset = { 0.0154, -0.1844, 0.0713 } } } },
		{ id = "ChinBob", name = "Chin-length bob", group = "Medium", tris = 2446, meshes = { { channel = "Hair", size = { 1.5878, 1.2655, 1.3357 }, offset = { 0, 0.052, 0.1222 } } } },
		{ id = "BobBangs", name = "Bob with bangs", group = "Medium", tris = 2578, meshes = { { channel = "Hair", size = { 1.5855, 1.2226, 1.4873 }, offset = { 0, 0.0727, 0.0453 } } } },
		{ id = "AsymBob", name = "Slanted bob", group = "Medium", tris = 2446, meshes = { { channel = "Hair", size = { 1.5692, 1.2735, 1.347 }, offset = { -0.006, 0.0468, 0.1143 } } } },
		{ id = "Lob", name = "Shoulder-length", group = "Medium", tris = 2300, meshes = { { channel = "Hair", size = { 1.5634, 1.275, 1.3008 }, offset = { 0.0011, 0.0475, 0.1193 } } } },
		{ id = "Waves", name = "Shoulder waves", group = "Medium", tris = 2620, meshes = { { channel = "Hair", size = { 1.6584, 1.275, 1.3677 }, offset = { 0.0147, 0.0475, 0.127 } } } },
		{ id = "HimeShort", name = "Court cut", group = "Medium", tris = 2578, meshes = { { channel = "Hair", size = { 1.5728, 1.2753, 1.4824 }, offset = { -0, 0.0477, 0.0418 } } } },
		{ id = "Tucked", name = "Tucked behind the ears", group = "Medium", tris = 2400, meshes = { { channel = "Hair", size = { 1.4087, 1.2733, 1.3067 }, offset = { -0.0006, 0.0467, 0.1223 } } } },
		{ id = "LongStraight", name = "Long and straight", group = "Long", tris = 2634, meshes = { { channel = "Hair", size = { 1.881, 2.5272, 1.5643 }, offset = { 0, -0.5864, 0.0576 } } } },
		{ id = "LongBangs", name = "Long with bangs", group = "Long", tris = 3058, meshes = { { channel = "Hair", size = { 1.8612, 2.4781, 1.5651 }, offset = { 0, -0.5609, 0.057 } } } },
		{ id = "Hime", name = "Princess cut", group = "Long", tris = 2870, meshes = { { channel = "Hair", size = { 1.8501, 2.4328, 1.5383 }, offset = { 0, -0.5376, 0.0703 } } } },
		{ id = "LongWaves", name = "Long waves", group = "Long", tris = 3154, meshes = { { channel = "Hair", size = { 1.7908, 2.5326, 1.6875 }, offset = { -0.027, -0.5832, 0.0608 } } } },
		{ id = "SideSwept", name = "Swept over one shoulder", group = "Long", tris = 2632, meshes = { { channel = "Hair", size = { 1.6414, 2.2785, 1.4798 }, offset = { -0.0435, -0.4548, 0.0177 } } } },
		{ id = "Layered", name = "Long layers", group = "Long", tris = 2634, meshes = { { channel = "Hair", size = { 1.8134, 2.1413, 1.525 }, offset = { 0, -0.3877, 0.0634 } } } },
		{ id = "WaistLength", name = "Waist-length", group = "Long", tris = 2894, meshes = { { channel = "Hair", size = { 1.9077, 2.9266, 1.5852 }, offset = { 0, -0.787, 0.0579 } } } },
		{ id = "SlickLong", name = "Swept back and long", group = "Long", tris = 2372, meshes = { { channel = "Hair", size = { 1.7172, 2.4794, 1.4286 }, offset = { 0, -0.5103, 0.1196 } } } },
		{ id = "LooseMane", name = "Wild mane", group = "Long", tris = 3416, meshes = { { channel = "Hair", size = { 1.8137, 2.3449, 1.7321 }, offset = { -0.0061, -0.4651, 0.1027 } } } },
		{ id = "LowTail", name = "Low ponytail", group = "Tails", tris = 3384, pivot = { -0, -0.021, 0.69 }, meshes = { { channel = "Hair", size = { 1.3329, 1.205, 1.3334 }, offset = { 0.0049, 0.1166, 0.0609 } }, { channel = "Tie", size = { 0.2877, 0.287, 0.1916 }, offset = { -0, -0.045, 0.742 } }, { channel = "Swing", size = { 0.5672, 1.7757, 0.4835 }, offset = { 0.0154, -0.8316, 0.8693 } } } },
		{ id = "HighTail", name = "High ponytail", group = "Tails", tris = 3916, pivot = { -0, 0.7203, 0.279 }, meshes = { { channel = "Hair", size = { 1.3409, 1.3132, 1.2995 }, offset = { -0.0011, 0.1657, 0.0439 } }, { channel = "Tie", size = { 0.2874, 0.2681, 0.2196 }, offset = { -0, 0.7643, 0.339 } }, { channel = "Swing", size = { 0.8108, 2.3487, 1.0829 }, offset = { 0.0019, -0.2446, 0.7697 } } } },
		{ id = "SideTail", name = "Side ponytail", group = "Tails", tris = 3880, pivot = { -0.6415, 0.3314, 0.2592 }, meshes = { { channel = "Hair", size = { 1.4008, 1.2521, 1.409 }, offset = { -0.0511, 0.1447, 0.0073 } }, { channel = "Tie", size = { 0.1811, 0.2916, 0.2923 }, offset = { -0.6975, 0.3514, 0.2672 } }, { channel = "Swing", size = { 0.8188, 1.9234, 1.3495 }, offset = { -1.0209, -0.4879, -0.2751 } } } },
		{ id = "TwinTails", name = "Twin tails", group = "Tails", tris = 3944, meshes = { { channel = "Hair", size = { 2.7865, 1.9477, 1.6991 }, offset = { -0.0034, -0.2775, 0.1509 } }, { channel = "Tie", size = { 1.568, 0.2603, 0.2692 }, offset = { 0, 0.4718, 0.1244 } } } },
		{ id = "LowTwins", name = "Low twin tails", group = "Tails", tris = 3912, meshes = { { channel = "Hair", size = { 2.2067, 1.929, 1.5413 }, offset = { 0.0047, -0.287, -0.114 } }, { channel = "Tie", size = { 1.4077, 0.1962, 0.2408 }, offset = { 0, -0.1466, 0.3881 } } } },
		{ id = "NapeTail", name = "Nape tail", group = "Tails", tris = 2664, pivot = { -0, -0.3815, 0.6489 }, meshes = { { channel = "Hair", size = { 1.4798, 1.1532, 1.3675 }, offset = { 0.0035, 0.1093, 0.0948 } }, { channel = "Tie", size = { 0.1883, 0.1552, 0.1675 }, offset = { -0, -0.4175, 0.6809 } }, { channel = "Swing", size = { 0.2637, 1.1601, 0.2631 }, offset = { 0.0028, -0.9203, 0.7387 } } } },
		{ id = "HalfUp", name = "Half-up", group = "Tails", tris = 3984, pivot = { -0, 0.6584, 0.6277 }, meshes = { { channel = "Hair", size = { 1.7451, 2.3798, 1.3993 }, offset = { 0, -0.3601, 0.1401 } }, { channel = "Tie", size = { 0.2596, 0.265, 0.128 }, offset = { -0, 0.6664, 0.6797 } }, { channel = "Swing", size = { 0.4693, 1.6649, 0.5201 }, offset = { -0.0111, -0.0686, 0.8757 } } } },
		{ id = "Topknot", name = "Topknot", group = "Buns", tris = 2936, meshes = { { channel = "Hair", size = { 1.3426, 1.5697, 1.3105 }, offset = { -0.0029, 0.302, 0.0487 } }, { channel = "Tie", size = { 0.3171, 0.1293, 0.3214 }, offset = { 0, 0.7296, 0.0947 } } } },
		{ id = "HalfKnot", name = "Half topknot", group = "Buns", tris = 3912, meshes = { { channel = "Hair", size = { 1.6851, 2.1103, 1.3911 }, offset = { 0, 0.0752, 0.1355 } }, { channel = "Tie", size = { 0.2936, 0.1297, 0.2975 }, offset = { -0, 0.8034, 0.1724 } } } },
		{ id = "LowBun", name = "Low bun", group = "Buns", tris = 2940, meshes = { { channel = "Hair", size = { 1.3329, 1.2049, 1.6322 }, offset = { 0.005, 0.1166, 0.2103 } } } },
		{ id = "MessyBun", name = "Messy bun", group = "Buns", tris = 3488, meshes = { { channel = "Hair", size = { 1.3568, 1.6358, 1.3134 }, offset = { -0.0022, 0.327, 0.0508 } }, { channel = "Tie", size = { 0.3289, 0.1559, 0.3323 }, offset = { -0, 0.7217, 0.1872 } } } },
		{ id = "SpaceBuns", name = "Twin buns", group = "Buns", tris = 3840, meshes = { { channel = "Hair", size = { 1.6057, 1.4481, 1.3657 }, offset = { -0.0015, 0.2279, -0.0145 } }, { channel = "Tie", size = { 1.3387, 0.1452, 0.3087 }, offset = { 0, 0.5926, 0.1673 } } } },
		{ id = "Chignon", name = "Netted chignon", group = "Buns", tris = 3258, meshes = { { channel = "Hair", size = { 1.3569, 1.2189, 1.5751 }, offset = { 0.004, 0.1234, 0.2262 } }, { channel = "Tie", size = { 0.7363, 0.7552, 0.256 }, offset = { -0, -0.0833, 0.9188 } } } },
		{ id = "SingleBraid", name = "Single braid", group = "Braids", tris = 3728, pivot = { -0, -0.021, 0.69 }, meshes = { { channel = "Hair", size = { 1.3329, 1.205, 1.3334 }, offset = { 0.0049, 0.1166, 0.0609 } }, { channel = "Tie", size = { 0.2029, 0.079, 0.2042 }, offset = { 0, -1.75, 0.78 } }, { channel = "Swing", size = { 0.387, 1.9257, 0.2522 }, offset = { -0.0007, -0.9473, 0.7737 } } } },
		{ id = "TwinBraids", name = "Twin braids", group = "Braids", tris = 3752, meshes = { { channel = "Hair", size = { 1.7952, 2.2568, 1.4317 }, offset = { 0.0058, -0.4512, -0.0619 } }, { channel = "Tie", size = { 1.3276, 0.0746, 0.1658 }, offset = { -0, -1.42, -0.68 } } } },
		{ id = "SideBraid", name = "Braid over the shoulder", group = "Braids", tris = 3814, meshes = { { channel = "Hair", size = { 1.6412, 2.4731, 1.5206 }, offset = { -0.1325, -0.4719, -0.0467 } }, { channel = "Tie", size = { 0.195, 0.0875, 0.1922 }, offset = { -0.56, -1.55, -0.7 } } } },
		{ id = "CrownBraid", name = "Crown braid", group = "Braids", tris = 3822, meshes = { { channel = "Hair", size = { 1.3522, 1.2103, 1.3274 }, offset = { 0.0003, 0.122, 0.0534 } } } },
		{ id = "Raider", name = "Raider's braid", group = "Braids", tris = 3008, meshes = { { channel = "Hair", size = { 0.7387, 2.0671, 1.4543 }, offset = { 0, -0.1761, 0.1295 } }, { channel = "Stubble", size = { 1.2339, 1.0874, 1.1911 }, offset = { 0, 0.0783, 0.0228 } }, { channel = "Tie", size = { 0.2376, 0.0925, 0.2392 }, offset = { 0, -1.05, 0.76 } } } },
		{ id = "Shieldmaiden", name = "Shieldmaiden", group = "Braids", tris = 3842, meshes = { { channel = "Hair", size = { 1.6929, 2.3567, 1.5006 }, offset = { 0, -0.3716, 0.1433 } }, { channel = "Tie", size = { 1.0381, 0.2291, 0.1881 }, offset = { 0, -0.6206, 0.8148 } } } },
		{ id = "ElvenHalf", name = "Elven half braid", group = "Braids", tris = 3754, meshes = { { channel = "Hair", size = { 1.8559, 2.6363, 1.6791 }, offset = { 0, -0.5318, 0.1254 } }, { channel = "Tie", size = { 0.1447, 0.0589, 0.1462 }, offset = { 0, -0.95, 0.9 } } } },
		{ id = "BoxBraids", name = "Box braids", group = "Braids", tris = 3690, meshes = { { channel = "Hair", size = { 1.8448, 2.087, 1.598 }, offset = { 0.0047, -0.3326, 0.0509 } } } },
		{ id = "BraidBob", name = "Braided bob", group = "Braids", tris = 3992, meshes = { { channel = "Hair", size = { 1.5819, 1.2736, 1.3489 }, offset = { -0.0015, 0.0806, 0.1162 } }, { channel = "Tie", size = { 1.5933, 0.2645, 1.0303 }, offset = { 0, -0.2996, 0.2271 } } } },
		{ id = "Cornrows", name = "Cornrows", group = "Braids", tris = 3960, meshes = { { channel = "Hair", size = { 1.359, 1.0973, 1.3004 }, offset = { 0.0001, 0.131, 0.03 } }, { channel = "Stubble", size = { 1.2339, 1.0874, 1.1911 }, offset = { 0, 0.0783, 0.0228 } } } },
		{ id = "CornrowTails", name = "Cornrows with tails", group = "Braids", tris = 3878, meshes = { { channel = "Hair", size = { 1.3739, 1.8727, 1.4267 }, offset = { 0.0003, -0.249, 0.0999 } }, { channel = "Stubble", size = { 1.2339, 1.0874, 1.1911 }, offset = { 0, 0.0783, 0.0228 } }, { channel = "Tie", size = { 1.1472, 0.2193, 0.2684 }, offset = { 0, -0.9179, 0.7206 } } } },
		{ id = "Afro", name = "Afro", group = "Curls", tris = 3924, meshes = { { channel = "Hair", size = { 2.0223, 1.8229, 1.9384 }, offset = { 0.0029, 0.3214, 0.1074 } } } },
		{ id = "ShortAfro", name = "Short natural", group = "Curls", tris = 2544, meshes = { { channel = "Hair", size = { 1.4394, 1.1869, 1.2917 }, offset = { -0.0018, 0.1285, 0.0719 } } } },
		{ id = "AfroPuffs", name = "Afro puffs", group = "Curls", tris = 3896, meshes = { { channel = "Hair", size = { 2.0819, 1.6527, 1.2611 }, offset = { -0.0046, 0.3304, 0.0344 } }, { channel = "Tie", size = { 1.4561, 0.2136, 0.3561 }, offset = { 0, 0.5479, 0.2268 } } } },
		{ id = "CurlyTop", name = "Curly top fade", group = "Curls", tris = 2276, meshes = { { channel = "Hair", size = { 1.0946, 0.6569, 1.3191 }, offset = { -0.0039, 0.5848, -0.029 } }, { channel = "Stubble", size = { 1.2339, 1.0874, 1.1911 }, offset = { 0, 0.0783, 0.0228 } } } },
		{ id = "CurlyCrop", name = "Curly crop", group = "Curls", tris = 2082, meshes = { { channel = "Hair", size = { 1.4549, 1.2354, 1.4191 }, offset = { -0, 0.1528, 0.0251 } } } },
		{ id = "CurlyBob", name = "Curly bob", group = "Curls", tris = 3896, meshes = { { channel = "Hair", size = { 1.7365, 1.2773, 1.43 }, offset = { 0.0133, 0.0486, 0.1511 } } } },
		{ id = "Ringlets", name = "Ringlets", group = "Curls", tris = 3980, meshes = { { channel = "Hair", size = { 1.8407, 2.1357, 1.6628 }, offset = { -0.0035, -0.3821, 0.0616 } } } },
		{ id = "LongCurls", name = "Long curls", group = "Curls", tris = 3934, meshes = { { channel = "Hair", size = { 1.8371, 2.2052, 1.6732 }, offset = { -0.0126, -0.4162, 0.0519 } } } },
		{ id = "BantuKnots", name = "Bantu knots", group = "Curls", tris = 3059, meshes = { { channel = "Hair", size = { 1.5362, 1.3368, 1.4272 }, offset = { 0, 0.201, 0.1354 } } } },
		{ id = "ShortLocs", name = "Short locs", group = "Locs", tris = 3808, meshes = { { channel = "Hair", size = { 1.694, 1.311, 1.6536 }, offset = { 0.0025, 0.1831, 0.0081 } } } },
		{ id = "LongLocs", name = "Long locs", group = "Locs", tris = 3966, meshes = { { channel = "Hair", size = { 1.8607, 2.461, 1.7481 }, offset = { -0.0014, -0.4634, -0.0291 } }, { channel = "Tie", size = { 1.5231, 0.5544, 1.6963 }, offset = { -0.0014, -0.638, -0.0521 } } } },
		{ id = "LocTail", name = "Tied locs", group = "Locs", tris = 3824, pivot = { -0, 0.6224, 0.5461 }, meshes = { { channel = "Hair", size = { 1.4564, 1.262, 1.335 }, offset = { -0.0006, 0.1466, 0.069 } }, { channel = "Tie", size = { 0.4004, 0.3478, 0.3026 }, offset = { -0, 0.6534, 0.5836 } }, { channel = "Swing", size = { 0.5442, 2.0042, 0.5567 }, offset = { 0.0041, -0.1512, 0.7962 } } } },
		{ id = "LocFade", name = "Locs over a fade", group = "Locs", tris = 3684, meshes = { { channel = "Hair", size = { 1.5947, 0.6894, 1.5692 }, offset = { 0.0002, 0.459, -0.0023 } }, { channel = "Stubble", size = { 1.2339, 1.0874, 1.1911 }, offset = { 0, 0.0783, 0.0228 } } } },
		{ id = "Mohawk", name = "Mohawk", group = "Warrior", tris = 1570, meshes = { { channel = "Hair", size = { 0.2995, 1.4547, 1.6107 }, offset = { -0, 0.4613, 0.3102 } }, { channel = "Stubble", size = { 1.2339, 1.0874, 1.1911 }, offset = { 0, 0.0783, 0.0228 } } } },
		{ id = "LibertySpikes", name = "Spiked crest", group = "Warrior", tris = 1564, meshes = { { channel = "Hair", size = { 0.4, 1.5583, 2.0235 }, offset = { -0, 0.5932, 0.2335 } }, { channel = "Stubble", size = { 1.2339, 1.0874, 1.1911 }, offset = { 0, 0.0783, 0.0228 } } } },
		{ id = "WarHawk", name = "Long warhawk", group = "Warrior", tris = 3128, meshes = { { channel = "Hair", size = { 0.8038, 2.3317, 1.3801 }, offset = { -0.0015, -0.284, 0.1188 } }, { channel = "Stubble", size = { 1.2339, 1.0874, 1.1911 }, offset = { 0, 0.0783, 0.0228 } } } },
		{ id = "HalfShaved", name = "Half shaved", group = "Warrior", tris = 2298, meshes = { { channel = "Hair", size = { 1.3808, 2.1474, 1.5033 }, offset = { 0.2007, -0.3715, 0.0565 } }, { channel = "Stubble", size = { 1.2339, 1.0874, 1.1911 }, offset = { 0, 0.0783, 0.0228 } } } },
		{ id = "Chonmage", name = "Shaven-crown topknot", group = "Warrior", tris = 2732, meshes = { { channel = "Hair", size = { 1.2962, 1.4608, 0.941 }, offset = { 0, 0.2536, 0.2225 } }, { channel = "Stubble", size = { 1.2182, 1.075, 1.1685 }, offset = { 0, 0.0745, 0.0257 } }, { channel = "Tie", size = { 0.2351, 0.1696, 0.2353 }, offset = { -0, 0.6637, 0.4726 } } } },
		{ id = "WarBraids", name = "War braids", group = "Warrior", tris = 2885, meshes = { { channel = "Hair", size = { 1.348, 2.0621, 1.5028 }, offset = { 0, -0.2575, 0.1526 } }, { channel = "Tie", size = { 0.6857, 0.1698, 0.2356 }, offset = { 0, -0.9661, 0.7819 } } } },
		{ id = "DreadHawk", name = "Loc crest", group = "Warrior", tris = 3952, meshes = { { channel = "Hair", size = { 0.748, 2.2443, 1.5496 }, offset = { -0.0014, -0.13, 0.2035 } }, { channel = "Stubble", size = { 1.2339, 1.0874, 1.1911 }, offset = { 0, 0.0783, 0.0228 } } } },
		{ id = "BeadedElder", name = "Elder's beaded locks", group = "Warrior", tris = 3964, meshes = { { channel = "Hair", size = { 1.7725, 2.2799, 1.7024 }, offset = { 0, -0.45, -0.0104 } }, { channel = "Tie", size = { 1.457, 1.4274, 0.6253 }, offset = { 0, -0.7697, -0.5824 } } } },
		{ id = "Shaggy", name = "Over the eyes", group = "Short", tris = 2552, meshes = { { channel = "Hair", size = { 1.516, 1.1967, 1.5053 }, offset = { 0.0098, 0.1523, 0.0395 } } } },
		{ id = "Feathered", name = "Feathered wings", group = "Medium", tris = 2468, meshes = { { channel = "Hair", size = { 1.6243, 1.2752, 1.3633 }, offset = { 0.0001, 0.0476, 0.1322 } } } },
		{ id = "SpikyLong", name = "Long wild spikes", group = "Long", tris = 3044, meshes = { { channel = "Hair", size = { 2.0207, 2.4737, 1.5989 }, offset = { 0, -0.1122, 0.0675 } } } },
		{ id = "LowTied", name = "Tied low and long", group = "Tails", tris = 3340, pivot = { -0, -0.1066, 0.6797 }, meshes = { { channel = "Hair", size = { 1.334, 1.2095, 1.338 }, offset = { 0.0051, 0.1184, 0.0631 } }, { channel = "Tie", size = { 0.3689, 1.7155, 0.3921 }, offset = { 0, -0.8811, 0.7924 } }, { channel = "Swing", size = { 0.3864, 2.1485, 0.3451 }, offset = { -0.0086, -1.1258, 0.8006 } } } },
		{ id = "BubbleTail", name = "Banded ponytail", group = "Tails", tris = 4000, pivot = { -0, 0.7052, 0.3645 }, meshes = { { channel = "Hair", size = { 1.3363, 1.2817, 1.3011 }, offset = { 0.0012, 0.1578, 0.0447 } }, { channel = "Tie", size = { 0.2704, 2.073, 0.6334 }, offset = { -0, -0.2342, 0.737 } }, { channel = "Swing", size = { 0.5231, 2.3042, 0.6588 }, offset = { 0.0049, -0.3475, 0.787 } } } },
		{ id = "HighBraid", name = "High braided tail", group = "Tails", tris = 3772, pivot = { -0, 0.7232, 0.2522 }, meshes = { { channel = "Hair", size = { 1.3411, 1.3082, 1.3002 }, offset = { -0.0015, 0.1711, 0.0442 } }, { channel = "Tie", size = { 0.318, 2.4132, 0.7396 }, offset = { -0, -0.287, 0.5731 } }, { channel = "Swing", size = { 0.3864, 2.5594, 0.8406 }, offset = { -0.0021, -0.3302, 0.6526 } } } },
		{ id = "CurlyTail", name = "Curly ponytail", group = "Tails", tris = 3946, pivot = { -0, 0.6259, 0.5061 }, meshes = { { channel = "Hair", size = { 1.3397, 1.229, 1.3168 }, offset = { 0.003, 0.1311, 0.0525 } }, { channel = "Tie", size = { 0.3297, 0.2898, 0.2532 }, offset = { -0, 0.6569, 0.5436 } }, { channel = "Swing", size = { 0.8487, 1.6538, 0.8172 }, offset = { 0.0154, 0.018, 0.9449 } } } },
		{ id = "SideBun", name = "Side bun", group = "Buns", tris = 3162, meshes = { { channel = "Hair", size = { 1.5581, 1.2451, 1.4579 }, offset = { -0.1086, 0.1451, 0.0491 } } } },
		{ id = "BunUndercut", name = "Undercut with a knot", group = "Buns", tris = 3696, meshes = { { channel = "Hair", size = { 1.1077, 0.7249, 1.2029 }, offset = { -0.0016, 0.7168, 0.0098 } }, { channel = "Stubble", size = { 1.2339, 1.0874, 1.1911 }, offset = { 0, 0.0783, 0.0228 } }, { channel = "Tie", size = { 0.3053, 0.1349, 0.3094 }, offset = { -0, 0.7364, 0.1582 } } } },
		{ id = "DutchBraids", name = "Boxer braids", group = "Braids", tris = 3868, meshes = { { channel = "Hair", size = { 1.4273, 2.1814, 1.457 }, offset = { 0.0007, -0.3194, 0.1012 } }, { channel = "Tie", size = { 0.6467, 0.0608, 0.1483 }, offset = { 0, -1.25, 0.73 } } } },
		{ id = "RowsLoose", name = "Side rows, loose top", group = "Braids", tris = 3045, meshes = { { channel = "Hair", size = { 1.544, 2.0479, 1.5295 }, offset = { 0.1005, -0.3218, 0.0616 } }, { channel = "Stubble", size = { 1.2339, 1.0874, 1.1911 }, offset = { 0, 0.0783, 0.0228 } } } },
		{ id = "FroHawk", name = "Coiled crest", group = "Curls", tris = 2234, meshes = { { channel = "Hair", size = { 0.7615, 1.0412, 1.2985 }, offset = { 0.0229, 0.4207, 0.0483 } }, { channel = "Stubble", size = { 1.2339, 1.0874, 1.1911 }, offset = { 0, 0.0783, 0.0228 } } } },
		{ id = "DrillCurls", name = "Noble ringlets", group = "Curls", tris = 3672, meshes = { { channel = "Hair", size = { 2.1794, 1.9803, 1.541 }, offset = { -0.0012, -0.3099, -0.1146 } }, { channel = "Tie", size = { 1.4926, 0.309, 0.3083 }, offset = { 0, 0.3401, 0.2558 } } } },
		{ id = "Twists", name = "Two-strand twists", group = "Locs", tris = 3846, meshes = { { channel = "Hair", size = { 1.7019, 1.3151, 1.6976 }, offset = { 0.0008, 0.1852, 0.0158 } } } },
		{ id = "RatTail", name = "Prentice's lock", group = "Cropped", tris = 3328, meshes = { { channel = "Hair", size = { 1.2995, 1.9832, 1.3899 }, offset = { 0.004, -0.3185, 0.0669 } }, { channel = "Tie", size = { 0.0987, 0.0404, 0.0997 }, offset = { -0.38, -1.15, 0.7 } } } },
		{ id = "Halo", name = "Seer's drape", group = "Long", tris = 3229, meshes = { { channel = "Hair", size = { 1.9052, 2.5768, 1.5783 }, offset = { 0, -0.6122, 0.0636 } }, { channel = "Tie", size = { 1.4538, 0.2107, 1.4717 }, offset = { 0.0001, 0.4341, 0.0298 } } } },
		{ id = "DruidMane", name = "Hedge-witch's tangle", group = "Warrior", tris = 3656, meshes = { { channel = "Hair", size = { 1.9411, 2.291, 1.608 }, offset = { 0, -0.4541, 0.0794 } }, { channel = "Tie", size = { 1.2531, 0.115, 0.2231 }, offset = { 0, -0.99, -0.69 } } } },
	},
}
end
MODS["HairData"] = function()
--!strict
-- Purpose: hair settings and dyes, and the lookups over the generated hairstyles (players and NPCs).
-- Dependencies: ReplicatedStorage.HairShapes (generated by roblox/models/hair/export.py).
-- Public API: CFG, Groups, Styles, ById, InGroup, Dyes, BALD, MATCH_BROWS, isStyle(id), dye(index, brow).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shapes = require(ReplicatedStorage:WaitForChild("HairShapes")) :: any

type Shape = { channel: string, size: { number }, offset: { number } }
type Style = { id: string, name: string, group: string, tris: number, pivot: { number }?, meshes: { Shape } }

local HairData = {}

HairData.CFG = {
	MeshFolder = "HairMeshes", -- ReplicatedStorage folder of the imported MeshParts, named Hair_<Style>_<Channel>
	ModelName = "ElysiumHair", -- model under the character holding the welded hair
	CapPrefix = "HairCap_", -- meshes in the same folder: what a style shows under an open helm (HairCaps)
	CapAttribute = "ElysiumHairCap", -- on the character, set by ArmorVisuals: "cap" (open helm), "all" (diadem) or nothing
	HeadHeight = 1.2, -- head height the meshes were made for
	Turn = CFrame.Angles(0, math.pi, 0), -- Studio's importer lands these files back to front (seen on the race parts, Dec 22 2026): undone about each mesh's own centre
	StubbleSkin = 0.5, -- how much skin shows through shaved hair
	TieColor = Color3.fromHex("#8c6a32"), -- bands, rings and beads: the design system's old bronze
	SwingTag = "ElysiumHairSwing", -- tails and braids that sway on the client (HairSway)
	SwingWeld = "HairSwing",
	Sway = {
		Range = 60, -- studs
		MaxByQuality = { [0] = 0, [1] = 4, [2] = 8, [3] = 16 }, -- nearest heads that sway, by QualityService level
		RankRate = 0.5, -- seconds between choosing the nearest heads
		Stiffness = 60,
		Damping = 9,
		PerSpeed = 0.022, -- radians per stud/s of the head's movement
		TurnReach = 0.9, -- studs behind the neck, for how far a turn throws the tail out
		MaxBack = 0.75, -- radians away from the back
		MaxIn = 0.06, -- radians toward the back, so a tail does not sink into the body
		MaxSide = 0.4,
	},
}

HairData.BALD = "Bald"
HairData.MATCH_BROWS = 1 -- dye index that follows the brow (or fur) colour

HairData.Groups = Shapes.Groups :: { string }
HairData.Styles = Shapes.Styles :: { Style }
HairData.ById = {} :: { [string]: Style }
HairData.InGroup = {} :: { [string]: { Style } }
for _, group in ipairs(HairData.Groups) do
	HairData.InGroup[group] = {}
end
for _, style in ipairs(HairData.Styles) do
	HairData.ById[style.id] = style
	table.insert(HairData.InGroup[style.group], style)
end

-- Saved by index: add new dyes at the end only.
HairData.Dyes = {
	{ name = "As the brows", color = nil },
	{ name = "Black", color = Color3.fromHex("#241d1c") },
	{ name = "Dark brown", color = Color3.fromHex("#4f3220") },
	{ name = "Chestnut", color = Color3.fromHex("#66412a") },
	{ name = "Auburn", color = Color3.fromHex("#7a3a20") },
	{ name = "Red", color = Color3.fromHex("#9a4a24") },
	{ name = "Copper", color = Color3.fromHex("#b5672f") },
	{ name = "Blond", color = Color3.fromHex("#b8995a") },
	{ name = "Pale blond", color = Color3.fromHex("#dcc695") },
	{ name = "Ash", color = Color3.fromHex("#7d766c") },
	{ name = "Silver", color = Color3.fromHex("#c8c4bc") },
	{ name = "White", color = Color3.fromHex("#ebe7de") },
	{ name = "Raven", color = Color3.fromHex("#2f2a3a") },
	{ name = "Crimson", color = Color3.fromHex("#6a1c22") },
	{ name = "Rose", color = Color3.fromHex("#b07a80") },
	{ name = "Violet", color = Color3.fromHex("#5a3f6e") },
	{ name = "Deep blue", color = Color3.fromHex("#2f456b") },
	{ name = "Verdigris", color = Color3.fromHex("#4f8a78") },
	{ name = "Moss", color = Color3.fromHex("#4a5a3a") },
	{ name = "Gold", color = Color3.fromHex("#c9a24a") },
} :: { { name: string, color: Color3? } }

function HairData.isStyle(id: any): boolean
	return type(id) == "string" and (id == HairData.BALD or HairData.ById[id] ~= nil)
end

function HairData.dye(index: number?, brow: Color3): Color3
	local entry = HairData.Dyes[index or HairData.MATCH_BROWS]
	return entry and entry.color or brow
end

return HairData
end
MODS["HairCaps"] = function()
--!strict
-- Purpose: what each hairstyle shows under an open helm (GENERATED by roblox/models/hair/export_caps.py; do not edit).
-- Dependencies: none (pure data). Studs, in the space of a head 1.2 studs tall, as in HairShapes.
-- Public API: { [style] = { keep = { channel = true }, size?, offset?, as?, deep? } }: channels that stay as they are, and the place of the
--   mesh HairCap_<Style> that stands in for the rest; as = worn like that style's low tie instead. A style that is not listed fits under a helm whole.
--   deep = what it is worn like under a helm that reaches down to the nape: another style, false = all of it is up in the helm, or the
--   place { size, offset } of the mesh HairCap_<Style>Deep: the same hair pressed close to the head.

return {
	Buzz = { keep = { Stubble = true } },
	BuzzPeak = { keep = {}, size = { 1.29, 0.7923, 1.2248 }, offset = { 0.0045, -0.0762, 0.0474 }, deep = { size = { 1.2732, 0.7923, 1.2054 }, offset = { 0.0027, -0.0762, 0.0377 } } },
	Crew = { keep = { Stubble = true } },
	Caesar = { keep = {}, size = { 1.3166, 0.8128, 1.2414 }, offset = { 0.0014, -0.0864, 0.0562 }, deep = { size = { 1.2747, 0.8128, 1.206 }, offset = { 0.0028, -0.0864, 0.0385 } } },
	FrenchCrop = { keep = { Stubble = true } },
	Tonsure = { keep = {}, size = { 1.3148, 0.8008, 1.2424 }, offset = { 0.0022, -0.0804, 0.0562 }, deep = { size = { 1.279, 0.8008, 1.2019 }, offset = { 0.004, -0.0804, 0.036 } } },
	Balding = { keep = {}, size = { 1.3125, 0.7976, 0.8988 }, offset = { 0.0034, -0.0788, 0.2317 }, deep = { size = { 1.2703, 0.7976, 0.8539 }, offset = { 0.0051, -0.0788, 0.2149 } } },
	SidePart = { keep = {}, size = { 1.3127, 0.7646, 1.1969 }, offset = { 0.0036, -0.0623, 0.099 }, deep = { size = { 1.2744, 0.7646, 1.1443 }, offset = { 0.0042, -0.0623, 0.0727 } } },
	SlickBack = { keep = {}, size = { 1.3305, 0.8086, 1.1532 }, offset = { 0.0013, -0.0843, 0.125 }, deep = { size = { 1.273, 0.8086, 1.096 }, offset = { 0.0026, -0.0843, 0.0964 } } },
	Quiff = { keep = { Stubble = true } },
	Pompadour = { keep = {}, size = { 1.3171, 0.8138, 1.1037 }, offset = { 0.0002, -0.0869, 0.1269 }, deep = { size = { 1.2719, 0.8138, 1.0659 }, offset = { 0.0019, -0.0869, 0.1082 } } },
	SweptUndercut = { keep = { Stubble = true } },
	Spiky = { keep = {}, size = { 1.3143, 0.7665, 1.248 }, offset = { 0.0015, -0.0632, 0.0591 }, deep = { size = { 1.2672, 0.7665, 1.2085 }, offset = { 0.0052, -0.0632, 0.0394 } } },
	Tousled = { keep = {}, size = { 1.31, 0.7646, 1.2474 }, offset = { 0.0033, -0.0623, 0.0588 }, deep = { size = { 1.2675, 0.7646, 1.2089 }, offset = { 0.0051, -0.0623, 0.0395 } } },
	Bedhead = { keep = {}, size = { 1.2985, 0.7993, 1.2856 }, offset = { 0.0072, -0.0797, 0.0873 }, deep = { size = { 1.2622, 0.7993, 1.2004 }, offset = { 0.0118, -0.0797, 0.0447 } } },
	BowlCut = { keep = { Stubble = true }, size = { 1.3188, 0.3798, 1.251 }, offset = { -0, 0.1301, 0.0583 }, deep = { size = { 1.2835, 0.3798, 1.211 }, offset = { 0.0018, 0.1301, 0.0383 } } },
	EmoFringe = { keep = {}, size = { 1.3158, 0.7646, 1.2635 }, offset = { -0.0016, -0.0623, 0.0676 }, deep = { size = { 1.2772, 0.7646, 1.2089 }, offset = { 0.0025, -0.0623, 0.0404 } } },
	Fauxhawk = { keep = {}, size = { 1.3066, 0.8101, 1.0461 }, offset = { 0.0002, -0.085, 0.1394 }, deep = { size = { 1.2753, 0.8101, 1.0228 }, offset = { 0, -0.085, 0.1293 } } },
	FlatTop = { keep = { Stubble = true } },
	Pixie = { keep = {}, size = { 1.3131, 0.7646, 1.2406 }, offset = { -0.002, -0.0623, 0.0768 }, deep = { size = { 1.272, 0.7646, 1.1884 }, offset = { 0.0019, -0.0623, 0.0507 } } },
	Curtains = { keep = {}, size = { 1.3128, 0.7873, 1.2503 }, offset = { 0.0001, -0.0736, 0.1057 }, deep = { size = { 1.2755, 0.7873, 1.1628 }, offset = { 0.0027, -0.0736, 0.062 } } },
	Shag = { keep = {}, size = { 1.4772, 0.91, 1.3612 }, offset = { -0.0017, -0.135, 0.1164 }, deep = false },
	WolfCut = { keep = {}, size = { 1.6931, 1.4187, 1.5219 }, offset = { 0, -0.3893, 0.0721 }, deep = "NapeTail" },
	Mullet = { keep = {}, size = { 1.6315, 1.369, 1.3648 }, offset = { 0.0154, -0.3645, 0.1436 }, deep = "NapeTail" },
	ChinBob = { keep = {}, size = { 1.475, 0.9008, 1.2337 }, offset = { -0, -0.1304, 0.1185 }, deep = false },
	BobBangs = { keep = {}, size = { 1.4845, 0.8585, 1.2993 }, offset = { 0.0001, -0.1093, 0.0823 }, deep = { size = { 1.2851, 0.8585, 1.2107 }, offset = { -0, -0.1093, 0.0381 } } },
	AsymBob = { keep = {}, size = { 1.4401, 0.91, 1.2398 }, offset = { 0.0319, -0.135, 0.1166 }, deep = false },
	Lob = { keep = {}, size = { 1.5223, 0.91, 1.2345 }, offset = { 0.0067, -0.135, 0.1287 }, deep = false },
	Waves = { keep = {}, size = { 1.5122, 0.91, 1.2374 }, offset = { 0.0136, -0.135, 0.13 }, deep = false },
	HimeShort = { keep = {}, size = { 1.4526, 0.91, 1.3179 }, offset = { 0.0006, -0.135, 0.0915 }, deep = { size = { 1.2854, 0.91, 1.2107 }, offset = { 0.0005, -0.135, 0.0379 } } },
	Tucked = { keep = {}, size = { 1.3083, 0.91, 1.1916 }, offset = { 0.0029, -0.135, 0.1532 }, deep = { size = { 1.2731, 0.91, 1.085 }, offset = { 0.0061, -0.135, 0.1 } } },
	LongStraight = { keep = {}, size = { 1.881, 2.17, 1.5643 }, offset = { 0, -0.765, 0.0576 }, deep = "NapeTail" },
	LongBangs = { keep = {}, size = { 1.8612, 2.12, 1.5651 }, offset = { 0, -0.74, 0.057 }, deep = "NapeTail" },
	Hime = { keep = {}, size = { 1.8501, 2.074, 1.4069 }, offset = { 0, -0.717, 0.136 }, deep = "NapeTail" },
	LongWaves = { keep = {}, size = { 1.7908, 2.1695, 1.6875 }, offset = { -0.027, -0.7647, 0.0608 }, deep = "NapeTail" },
	SideSwept = { keep = {}, size = { 1.5383, 1.914, 1.4485 }, offset = { -0.0951, -0.637, 0.0021 }, deep = "NapeTail" },
	Layered = { keep = {}, size = { 1.8134, 1.7783, 1.5212 }, offset = { 0, -0.5692, 0.0615 }, deep = "NapeTail" },
	WaistLength = { keep = {}, size = { 1.9077, 2.5703, 1.5852 }, offset = { 0, -0.9652, 0.0579 }, deep = "NapeTail" },
	SlickLong = { keep = {}, size = { 1.7172, 2.07, 1.2916 }, offset = { 0, -0.715, 0.1881 }, deep = "NapeTail" },
	LooseMane = { keep = {}, size = { 1.7869, 1.9575, 1.6655 }, offset = { -0.0195, -0.6588, 0.0693 }, deep = "NapeTail" },
	LowTail = { keep = { Tie = true, Swing = true }, size = { 1.3121, 0.8059, 1.0994 }, offset = { 0.0038, -0.0829, 0.1379 }, deep = "NapeTail" },
	HighTail = { as = "LowTail", keep = {}, deep = "NapeTail" },
	SideTail = { as = "LowTail", keep = {}, deep = "NapeTail" },
	TwinTails = { as = "LowTwins", keep = {}, deep = "NapeTail" },
	LowTwins = { keep = { Tie = true }, size = { 2.2067, 1.5715, 1.5388 }, offset = { 0.0047, -0.4658, -0.1153 }, deep = "NapeTail" },
	NapeTail = { keep = { Tie = true, Swing = true }, size = { 1.3134, 0.7873, 1.2032 }, offset = { -0.0008, -0.0736, 0.0813 }, deep = { size = { 1.2776, 0.7873, 1.1633 }, offset = { 0.0015, -0.0736, 0.0614 } } },
	HalfUp = { keep = {}, size = { 1.7451, 1.87, 1.5995 }, offset = { 0, -0.615, 0.2993 }, deep = "NapeTail" },
	Topknot = { keep = {}, size = { 1.3105, 0.8028, 1.0944 }, offset = { -0.0011, -0.0814, 0.1368 }, deep = { size = { 1.2717, 0.8028, 1.0546 }, offset = { -0.0025, -0.0814, 0.1168 } } },
	HalfKnot = { keep = {}, size = { 1.6851, 1.3, 1.3378 }, offset = { 0, -0.33, 0.1621 }, deep = "NapeTail" },
	LowBun = { keep = {}, size = { 1.3118, 0.8059, 1.3036 }, offset = { 0.0039, -0.0829, 0.24 }, deep = false },
	MessyBun = { keep = {}, size = { 1.3045, 0.8109, 1.0951 }, offset = { -0.002, -0.0854, 0.1366 }, deep = { size = { 1.2693, 0.8109, 1.0552 }, offset = { -0.0024, -0.0854, 0.1167 } } },
	SpaceBuns = { keep = {}, size = { 1.3159, 0.8161, 1.2421 }, offset = { 0.0019, -0.0881, 0.0473 }, deep = { size = { 1.2803, 0.8161, 1.2086 }, offset = { 0.0034, -0.0881, 0.0305 } } },
	Chignon = { keep = {}, size = { 1.312, 0.8061, 1.4013 }, offset = { 0.0037, -0.083, 0.2191 }, deep = false },
	SingleBraid = { keep = { Tie = true, Swing = true }, size = { 1.3121, 0.8059, 1.0994 }, offset = { 0.0038, -0.0829, 0.1379 }, deep = "NapeTail" },
	TwinBraids = { keep = { Tie = true }, size = { 1.7952, 1.8996, 1.4317 }, offset = { 0.0058, -0.6298, -0.0619 }, deep = "NapeTail" },
	SideBraid = { keep = { Tie = true }, size = { 1.6124, 2.0285, 1.4914 }, offset = { -0.1469, -0.6942, -0.0613 }, deep = "NapeTail" },
	CrownBraid = { keep = {}, size = { 1.306, 0.8032, 1.0873 }, offset = { 0.0036, -0.0816, 0.1377 }, deep = { size = { 1.2701, 0.8032, 1.0504 }, offset = { 0.0058, -0.0816, 0.1192 } } },
	Raider = { keep = { Tie = true, Stubble = true }, size = { 0.4353, 1.5297, 0.3554 }, offset = { 0.0006, -0.4448, 0.6789 }, deep = "NapeTail" },
	Shieldmaiden = { keep = { Tie = true }, size = { 1.6929, 1.87, 1.3519 }, offset = { 0, -0.615, 0.2177 }, deep = "NapeTail" },
	ElvenHalf = { keep = { Tie = true }, size = { 1.8559, 2.17, 1.6791 }, offset = { 0, -0.765, 0.1254 }, deep = "NapeTail" },
	BoxBraids = { keep = {}, size = { 1.8448, 1.6961, 1.598 }, offset = { 0.0047, -0.5281, 0.0509 }, deep = "NapeTail" },
	BraidBob = { keep = { Tie = true }, size = { 1.4687, 0.8762, 1.2196 }, offset = { -0.0066, -0.1181, 0.1419 }, deep = false },
	Cornrows = { keep = { Stubble = true }, size = { 1.3215, 0.7377, 1.0981 }, offset = { 0.0002, -0.0488, 0.1311 }, deep = { size = { 1.2743, 0.7377, 1.0626 }, offset = { 0.0022, -0.0488, 0.1133 } } },
	CornrowTails = { keep = { Tie = true, Stubble = true }, size = { 1.3264, 1.5053, 1.2734 }, offset = { 0.0008, -0.4327, 0.1766 }, deep = { size = { 1.2759, 1.5053, 1.2734 }, offset = { 0.0022, -0.4327, 0.1766 } } },
	Afro = { as = "ShortAfro", keep = {} },
	ShortAfro = { keep = {}, size = { 1.319, 0.7849, 1.0549 }, offset = { -0, -0.0725, 0.1606 }, deep = { size = { 1.2765, 0.7849, 1.0096 }, offset = { 0.0025, -0.0725, 0.138 } } },
	AfroPuffs = { keep = {}, size = { 1.3168, 0.8159, 1.1398 }, offset = { 0.0016, -0.088, 0.095 }, deep = { size = { 1.2814, 0.8159, 1.102 }, offset = { 0.0017, -0.088, 0.0762 } } },
	CurlyTop = { keep = { Stubble = true } },
	CurlyCrop = { keep = {}, size = { 1.3132, 0.7849, 1.2676 }, offset = { 0.0018, -0.0725, 0.0688 }, deep = { size = { 1.2732, 0.7849, 1.2058 }, offset = { 0.0068, -0.0725, 0.0379 } } },
	CurlyBob = { keep = {}, size = { 1.6007, 0.91, 1.314 }, offset = { -0.0185, -0.135, 0.1539 }, deep = false },
	Ringlets = { keep = {}, size = { 1.8407, 1.77, 1.6628 }, offset = { -0.0035, -0.565, 0.0616 }, deep = "NapeTail" },
	LongCurls = { keep = {}, size = { 1.8371, 1.8387, 1.6732 }, offset = { -0.0126, -0.5994, 0.0519 }, deep = "NapeTail" },
	BantuKnots = { keep = {}, size = { 1.2373, 0.7874, 1.0921 }, offset = { 0.0049, -0.0737, 0.139 }, deep = { size = { 1.2224, 0.7874, 1.051 }, offset = { 0.0043, -0.0737, 0.1195 } } },
	ShortLocs = { keep = {}, size = { 1.3195, 0.7924, 1.2653 }, offset = { -0, -0.0762, 0.0677 }, deep = { size = { 1.2826, 0.7924, 1.2047 }, offset = { 0.0022, -0.0762, 0.0374 } } },
	LongLocs = { keep = { Tie = true }, size = { 1.8607, 2.0139, 1.6964 }, offset = { -0.0014, -0.6869, -0.055 }, deep = "NapeTail" },
	LocTail = { keep = {}, size = { 1.3194, 1.4733, 1.373 }, offset = { 0.0002, -0.4167, 0.3053 }, deep = "NapeTail" },
	LocFade = { keep = { Stubble = true } },
	Mohawk = { keep = { Stubble = true } },
	LibertySpikes = { keep = { Stubble = true } },
	WarHawk = { keep = { Stubble = true }, size = { 0.7372, 1.7698, 0.2895 }, offset = { 0.0006, -0.5649, 0.6523 }, deep = { size = { 0.6976, 1.7698, 0.2895 }, offset = { 0.0037, -0.5649, 0.6523 } } },
	HalfShaved = { keep = { Stubble = true }, size = { 0.8043, 1.7652, 1.5033 }, offset = { 0.489, -0.5626, 0.0565 }, deep = "NapeTail" },
	Chonmage = { keep = { Stubble = true }, size = { 1.2937, 0.7969, 0.9282 }, offset = { 0.0013, -0.0784, 0.2181 }, deep = { size = { 1.2749, 0.7969, 0.8831 }, offset = { 0.0022, -0.0784, 0.201 } } },
	WarBraids = { keep = { Tie = true }, size = { 1.3175, 1.6086, 1.3543 }, offset = { 0.0007, -0.4843, 0.2269 }, deep = "NapeTail" },
	DreadHawk = { keep = { Stubble = true }, size = { 0.7082, 1.5721, 0.4553 }, offset = { -0.0032, -0.4661, 0.7347 }, deep = "NapeTail" },
	BeadedElder = { as = "LongLocs", keep = {}, deep = "NapeTail" },
	Shaggy = { keep = {}, size = { 1.3131, 0.7661, 1.2381 }, offset = { 0.0021, -0.063, 0.072 }, deep = { size = { 1.2689, 0.7661, 1.1911 }, offset = { 0.0039, -0.063, 0.0485 } } },
	Feathered = { keep = {}, size = { 1.4039, 0.91, 1.2595 }, offset = { -0.0003, -0.135, 0.1685 }, deep = false },
	SpikyLong = { keep = {}, size = { 1.6825, 1.669, 1.5349 }, offset = { 0.0003, -0.5145, 0.0917 }, deep = "NapeTail" },
	LowTied = { keep = { Tie = true, Swing = true }, size = { 1.3114, 0.8064, 1.1084 }, offset = { 0.0036, -0.0832, 0.1425 }, deep = "NapeTail" },
	BubbleTail = { keep = {}, size = { 1.3137, 1.8196, 1.5278 }, offset = { -0.0015, -0.5898, 0.3525 }, deep = "NapeTail" },
	HighBraid = { as = "SingleBraid", keep = {}, deep = "NapeTail" },
	CurlyTail = { keep = {}, size = { 1.3125, 1.1289, 1.7178 }, offset = { 0.002, -0.2444, 0.4473 }, deep = false },
	SideBun = { keep = {}, size = { 1.2964, 0.7974, 1.2528 }, offset = { 0.0026, -0.0787, 0.0634 }, deep = false },
	BunUndercut = { keep = { Stubble = true } },
	DutchBraids = { keep = { Tie = true }, size = { 1.3138, 1.7301, 1.2408 }, offset = { 0.0016, -0.5451, 0.2093 }, deep = { size = { 1.2755, 1.7301, 1.2401 }, offset = { 0.0038, -0.5451, 0.2096 } } },
	RowsLoose = { keep = { Stubble = true }, size = { 1.5323, 1.6657, 1.5224 }, offset = { 0.1063, -0.5129, 0.058 }, deep = "NapeTail" },
	FroHawk = { keep = { Stubble = true } },
	DrillCurls = { as = "LongCurls", keep = {}, deep = "NapeTail" },
	Twists = { keep = {}, size = { 1.3091, 0.7924, 1.2498 }, offset = { 0.002, -0.0762, 0.0599 }, deep = { size = { 1.2753, 0.7924, 1.2098 }, offset = { 0.002, -0.0762, 0.0399 } } },
	RatTail = { keep = { Tie = true }, size = { 1.2995, 1.6301, 1.1455 }, offset = { 0.004, -0.495, 0.1891 }, deep = { size = { 1.2743, 1.6301, 1.1441 }, offset = { 0.0024, -0.495, 0.1898 } } },
	Halo = { keep = {}, size = { 1.9052, 2.2206, 1.5783 }, offset = { 0, -0.7903, 0.0636 }, deep = "NapeTail" },
	DruidMane = { keep = { Tie = true }, size = { 1.9411, 1.9196, 1.5952 }, offset = { 0, -0.6398, 0.073 }, deep = "NapeTail" },
}
end
MODS["HairVisuals"] = function()
--!strict
-- Purpose: puts a modelled hairstyle on a character's head, dyes it, and hides or trims it under helms (server and previews).
-- Dependencies: ReplicatedStorage.HairData, HairCaps (generated), HairMeshes (imported MeshParts). Reads the character's
--   attribute ElysiumHairCap, which ArmorVisuals sets before it calls setHidden: "cap" = only the hair below the brow band,
--   "deep" = the same under a helm that reaches down to the nape: long hair is tied at the nape, the rest is tucked in.
-- Public API: wear(char, styleId, dye, skin) -> boolean, clear(char), isWorn(char), setHidden(char, hidden), dropAvatarHair(char).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HairData = require(ReplicatedStorage:WaitForChild("HairData")) :: any
local HairCaps = require(ReplicatedStorage:WaitForChild("HairCaps")) :: any
local CFG = HairData.CFG

local HairVisuals = {}

local function vector(a: { number }): Vector3
	return Vector3.new(a[1], a[2], a[3])
end

local function colorOf(channel: string, dye: Color3, skin: Color3): Color3
	if channel == "Tie" then return CFG.TieColor end
	if channel == "Stubble" then return dye:Lerp(skin, CFG.StubbleSkin) end
	return dye
end

function HairVisuals.clear(char: Model)
	local old = char:FindFirstChild(CFG.ModelName)
	if old then old:Destroy() end
end

function HairVisuals.isWorn(char: Model): boolean
	return char:FindFirstChild(CFG.ModelName) ~= nil
end

-- The avatar's own hair goes when a modelled style (or a bald head) is chosen.
function HairVisuals.dropAvatarHair(char: Model)
	for _, acc in ipairs(char:GetChildren()) do
		if acc:IsA("Accessory") and acc.AccessoryType == Enum.AccessoryType.Hair then acc:Destroy() end
	end
end

-- One hair mesh on the head. pivot: where it swings from; nil for hair that sits still.
local function hang(head: BasePart, template: BasePart, shape: any, pivotAt: { number }?, color: Color3): BasePart
	local scale = head.Size.Y / CFG.HeadHeight
	local p = template:Clone()
	p.Size = vector(shape.size) * scale
	p.Color = color
	p.Material = shape.channel == "Tie" and Enum.Material.Metal or Enum.Material.SmoothPlastic
	p.Anchored, p.Massless = false, true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	local rest = CFrame.new(vector(shape.offset) * scale)
	local pivot = CFrame.new(pivotAt and vector(pivotAt) * scale or rest.Position)
	local swings = shape.channel == "Swing"
	local weld = Instance.new("Weld")
	weld.Name = swings and CFG.SwingWeld or "HairWeld"
	weld.Part0, weld.Part1 = head, p
	weld.C0 = pivot
	weld.C1 = (pivot:Inverse() * rest * CFG.Turn):Inverse()
	p.CFrame = head.CFrame * rest * CFG.Turn
	weld.Parent = p
	if swings then CollectionService:AddTag(p, CFG.SwingTag) end
	return p
end

-- The meshes that stand in for a style under an open helm, by name: its own trimmed one, or all that shows of a low-tied style.
local function standIns(styleId: string, cap: any, deep: boolean): { [string]: { shape: any, pivot: { number }? } }
	local out = {}
	local source = cap.as or styleId
	if cap.tucked then return out end
	local trimmed = HairCaps[source]
	if deep and trimmed and type(trimmed.deep) == "table" then
		out[CFG.CapPrefix .. source .. "Deep"] = { shape = trimmed.deep }
	elseif trimmed and trimmed.size then
		out[CFG.CapPrefix .. source] = { shape = trimmed }
	end
	if cap.as then
		local style = HairData.ById[source]
		for _, shape in ipairs(style.meshes) do
			if not trimmed or trimmed.keep[shape.channel] then
				out["Hair_" .. source .. "_" .. shape.channel] = { shape = shape, pivot = style.pivot }
			end
		end
	end
	return out
end

-- How a style is worn under the headgear the character has on; nil = whole.
local function capOf(char: Model, styleId: string): any
	local mode, cap = char:GetAttribute(CFG.CapAttribute), HairCaps[styleId]
	if not cap or (mode ~= "cap" and mode ~= "deep") then return nil end
	if mode == "deep" and cap.deep ~= nil and type(cap.deep) ~= "table" then
		return { keep = {}, as = cap.deep or nil, tucked = not cap.deep }
	end
	return cap
end

-- Shows what the headgear leaves in sight. Stand-ins exist only while an open helm is worn.
local function refresh(char: Model, model: Model)
	local styleId = model:GetAttribute("Style") :: string
	local hidden = model:GetAttribute("Hidden") == true
	local cap = if hidden then nil else capOf(char, styleId)
	local wanted = if cap then standIns(styleId, cap, char:GetAttribute(CFG.CapAttribute) == "deep") else {}
	local own = "^Hair_" .. styleId .. "_(%a+)$"
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") then
			local channel = string.match(p.Name, own)
			if channel then
				p.Transparency = if not hidden and (not cap or cap.keep[channel]) then 0 else 1
			elseif wanted[p.Name] then
				wanted[p.Name] = nil -- already on the head
			else
				p:Destroy()
			end
		end
	end
	local head, folder = char:FindFirstChild("Head") :: BasePart?, ReplicatedStorage:FindFirstChild(CFG.MeshFolder)
	for name, part in pairs(wanted) do
		local template = folder and folder:FindFirstChild(name)
		if head and template and template:IsA("BasePart") then
			local dye = model:GetAttribute("Dye") :: Color3
			hang(head, template, part.shape, part.pivot, colorOf(part.shape.channel or "Hair", dye, model:GetAttribute("Skin") :: Color3)).Parent = model
		end
	end
end

function HairVisuals.setHidden(char: Model, hidden: boolean)
	local model = char:FindFirstChild(CFG.ModelName)
	if not (model and model:IsA("Model")) then return end
	model:SetAttribute("Hidden", hidden)
	refresh(char, model)
end

-- Replaces the hair the character wears. False when the style has no mesh in the place (the head stays bare).
function HairVisuals.wear(char: Model, styleId: string, dye: Color3, skin: Color3): boolean
	HairVisuals.clear(char)
	local style = HairData.ById[styleId]
	local head = char:FindFirstChild("Head") :: BasePart?
	local folder = ReplicatedStorage:FindFirstChild(CFG.MeshFolder)
	if not (style and head and folder) then return false end
	local model = Instance.new("Model")
	model.Name = CFG.ModelName
	model:SetAttribute("Style", styleId)
	model:SetAttribute("Dye", dye)
	model:SetAttribute("Skin", skin)
	for _, shape in ipairs(style.meshes) do
		local template = folder:FindFirstChild("Hair_" .. styleId .. "_" .. shape.channel)
		if template and template:IsA("BasePart") then
			hang(head, template, shape, style.pivot, colorOf(shape.channel, dye, skin)).Parent = model
		end
	end
	if #model:GetChildren() == 0 then
		model:Destroy()
		return false
	end
	refresh(char, model)
	model.Parent = char
	return true
end

return HairVisuals
end
MODS["FaceItemShapes"] = function()
--!strict
-- Purpose: the beards and face items and where their meshes sit (GENERATED by roblox/models/face/export.py; do not edit).
-- Dependencies: none (pure data). Studs, in the space of a head 1.2 studs tall: x right, y up, -z the face.
-- Public API: { Groups, Beards = { { id, name, group, tris, long?, meshes = { { channel, size, offset } }, plate? = { the same, over a breastplate } } },
--   Wears = { { id, name, place, where, free?, tris, meshes } } }.

return {
	Groups = { "Short", "Moustaches", "Full", "Long", "Braided" },
	Beards = {
		{ id = "Boxed", name = "Trimmed square", group = "Short", tris = 1710, meshes = { { channel = "Hair", size = { 1.3856, 0.7733, 0.7424 }, offset = { 0, -0.357, -0.3306 } }, { channel = "Lip", size = { 0.7507, 0.2863, 0.1732 }, offset = { 0, -0.3261, -0.5798 } } }, plate = { { channel = "Hair", size = { 1.3856, 0.585, 0.8524 }, offset = { 0, -0.2628, -0.3856 } }, { channel = "Lip", size = { 0.7507, 0.2682, 0.1631 }, offset = { 0, -0.317, -0.5848 } } } },
		{ id = "Handlebar", name = "Handlebar", group = "Moustaches", tris = 804, meshes = { { channel = "Lip", size = { 1.15, 0.3184, 0.3529 }, offset = { 0, -0.2927, -0.545 } } } },
		{ id = "Court", name = "Court point", group = "Short", tris = 908, meshes = { { channel = "Hair", size = { 0.3927, 0.5167, 0.4388 }, offset = { 0.0036, -0.6599, -0.4954 } }, { channel = "Lip", size = { 1.069, 0.2082, 0.1689 }, offset = { 0, -0.2277, -0.5811 } } }, plate = { { channel = "Hair", size = { 0.3927, 0.2202, 0.4663 }, offset = { 0.0036, -0.5116, -0.5917 } } } },
		{ id = "Chops", name = "Captain's whiskers", group = "Full", tris = 1224, meshes = { { channel = "Hair", size = { 1.3682, 0.6321, 0.6356 }, offset = { 0, -0.1869, -0.2564 } }, { channel = "Lip", size = { 0.9592, 0.2142, 0.1957 }, offset = { 0, -0.29, -0.5945 } } } },
		{ id = "Smith", name = "Smith's beard", group = "Long", tris = 2616, long = true, meshes = { { channel = "Hair", size = { 1.4305, 1.5021, 0.9215 }, offset = { 0, -0.6789, -0.4167 } }, { channel = "Tie", size = { 0.4174, 0.1638, 0.3887 }, offset = { 0, -1.14, -0.7143 } }, { channel = "Lip", size = { 0.8112, 0.6171, 0.365 }, offset = { 0, -0.4914, -0.7175 } } }, plate = { { channel = "Hair", size = { 1.4305, 1.5021, 1.3491 }, offset = { 0, -0.6789, -0.6305 } }, { channel = "Tie", size = { 0.4174, 0.1638, 0.2982 }, offset = { 0, -1.14, -1.193 } }, { channel = "Lip", size = { 0.8112, 0.6171, 0.6214 }, offset = { 0, -0.4914, -0.8457 } } } },
		{ id = "Stubble", name = "Stubble", group = "Short", tris = 788, meshes = { { channel = "Stubble", size = { 1.214, 0.7199, 0.6456 }, offset = { 0, -0.23, -0.2812 } } } },
		{ id = "Circle", name = "Round beard", group = "Short", tris = 974, meshes = { { channel = "Hair", size = { 0.6356, 0.3858, 0.4368 }, offset = { -0, -0.5257, -0.4681 } }, { channel = "Lip", size = { 0.6701, 0.2879, 0.1509 }, offset = { 0, -0.3269, -0.5888 } } }, plate = { { channel = "Hair", size = { 0.6356, 0.2131, 0.4643 }, offset = { -0, -0.4393, -0.5643 } }, { channel = "Lip", size = { 0.6701, 0.2688, 0.1384 }, offset = { 0, -0.3173, -0.5951 } } } },
		{ id = "Strap", name = "Jaw band", group = "Short", tris = 1164, meshes = { { channel = "Hair", size = { 1.3629, 0.7509, 0.7068 }, offset = { 0, -0.3355, -0.3136 } } }, plate = { { channel = "Hair", size = { 1.3629, 0.5829, 0.8168 }, offset = { 0, -0.2515, -0.3686 } } } },
		{ id = "Pencil", name = "Clerk's line", group = "Moustaches", tris = 272, meshes = { { channel = "Lip", size = { 0.5992, 0.1385, 0.1035 }, offset = { 0, -0.2724, -0.589 } } } },
		{ id = "Walrus", name = "Ferryman's moustache", group = "Moustaches", tris = 736, meshes = { { channel = "Lip", size = { 0.7612, 0.3708, 0.2708 }, offset = { 0, -0.3683, -0.5907 } } } },
		{ id = "Horseshoe", name = "Horseshoe", group = "Moustaches", tris = 684, meshes = { { channel = "Lip", size = { 0.7635, 0.4071, 0.2582 }, offset = { 0, -0.3864, -0.5527 } } } },
		{ id = "Full", name = "Full beard", group = "Full", tris = 1926, meshes = { { channel = "Hair", size = { 1.4305, 1.0048, 0.8617 }, offset = { 0, -0.4303, -0.3868 } }, { channel = "Lip", size = { 0.8092, 0.3871, 0.1836 }, offset = { 0, -0.3764, -0.6282 } } }, plate = { { channel = "Hair", size = { 1.4305, 0.6993, 0.9717 }, offset = { 0, -0.2775, -0.4418 } }, { channel = "Lip", size = { 0.8092, 0.3065, 0.2551 }, offset = { 0, -0.3361, -0.6639 } } } },
		{ id = "Forked", name = "Forked beard", group = "Long", tris = 2068, long = true, meshes = { { channel = "Hair", size = { 1.4305, 1.2663, 0.8838 }, offset = { 0, -0.561, -0.3978 } }, { channel = "Lip", size = { 0.8237, 0.5571, 0.345 }, offset = { 0, -0.4614, -0.7075 } } }, plate = { { channel = "Hair", size = { 1.4305, 1.2663, 1.2402 }, offset = { 0, -0.561, -0.576 } }, { channel = "Lip", size = { 0.8237, 0.5571, 0.5662 }, offset = { 0, -0.4614, -0.8181 } } } },
		{ id = "Wild", name = "Road beard", group = "Long", tris = 2414, long = true, meshes = { { channel = "Hair", size = { 1.4983, 1.4147, 0.9199 }, offset = { 0, -0.6334, -0.4121 } }, { channel = "Lip", size = { 0.8509, 0.5971, 0.3471 }, offset = { 0, -0.4814, -0.7065 } } }, plate = { { channel = "Hair", size = { 1.4983, 1.4147, 1.3381 }, offset = { 0, -0.6334, -0.6212 } }, { channel = "Lip", size = { 0.8509, 0.5971, 0.5969 }, offset = { 0, -0.4814, -0.8316 } } } },
		{ id = "OnePlait", name = "One ringed plait", group = "Braided", tris = 3180, long = true, meshes = { { channel = "Hair", size = { 1.4305, 1.9321, 0.8936 }, offset = { 0, -0.8939, -0.4027 } }, { channel = "Tie", size = { 0.4174, 0.846, 0.3787 }, offset = { 0, -1.28, -0.7093 } }, { channel = "Lip", size = { 0.8196, 0.5571, 0.3842 }, offset = { 0, -0.4614, -0.7279 } } }, plate = { { channel = "Hair", size = { 1.4305, 1.9321, 1.2993 }, offset = { 0, -0.8939, -0.6056 } }, { channel = "Tie", size = { 0.4174, 0.846, 0.35 }, offset = { 0, -1.28, -1.092 } }, { channel = "Lip", size = { 0.8196, 0.5571, 0.5943 }, offset = { 0, -0.4614, -0.8329 } } } },
		{ id = "TwinPlaits", name = "Two ringed plaits", group = "Braided", tris = 3108, long = true, meshes = { { channel = "Hair", size = { 1.4632, 1.872, 0.9212 }, offset = { 0, -0.864, -0.4159 } }, { channel = "Tie", size = { 0.8948, 0.7323, 0.3774 }, offset = { 0, -1.2769, -0.7087 } }, { channel = "Lip", size = { 0.8187, 0.5771, 0.4508 }, offset = { 0, -0.4714, -0.7646 } } }, plate = { { channel = "Hair", size = { 1.4632, 1.872, 1.2759 }, offset = { 0, -0.864, -0.5933 } }, { channel = "Tie", size = { 0.8948, 0.7323, 0.3557 }, offset = { 0, -1.2769, -1.132 } }, { channel = "Lip", size = { 0.8187, 0.5771, 0.658 }, offset = { 0, -0.4714, -0.8682 } } } },
	},
	Wears = {
		{ id = "RoadCoin", name = "Road-coin earring", place = "The Viatics", where = "ear", free = true, tris = 514, meshes = { { channel = "Metal", size = { 0.141, 0.3176, 0.1453 }, offset = { -0.6307, -0.2107, -0.1803 } } } },
		{ id = "TitanHook", name = "Titan-bone nose ring", place = "Siren's End", where = "nose", free = true, tris = 336, meshes = { { channel = "Matte", size = { 0.1866, 0.1633, 0.0485 }, offset = { 0.0002, -0.1978, -0.6414 } }, { channel = "Metal", size = { 0.1004, 0.066, 0.0676 }, offset = { 0, -0.249, -0.651 } } } },
		{ id = "TideChain", name = "Tide-gift brow chain", place = "Thalassys", where = "brow", tris = 1208, meshes = { { channel = "Metal", size = { 1.2515, 0.1022, 0.5352 }, offset = { 0, 0.2248, -0.3915 } }, { channel = "Matte", size = { 0.6886, 0.2762, 0.1816 }, offset = { 0, 0.1168, -0.6188 } } } },
		{ id = "GrownBand", name = "Grown-wood band", place = "Arrendell", where = "brow", free = true, tris = 1100, meshes = { { channel = "Matte", size = { 1.5262, 0.3036, 1.4302 }, offset = { 0, 0.2853, 0.0231 } } } },
		{ id = "RoseGlasses", name = "Red-glass spectacles", place = "Vessina Sangrata", where = "eyes", free = true, tris = 704, meshes = { { channel = "Glass", size = { 0.7182, 0.2702, 0.0566 }, offset = { 0, 0.064, -0.6991 } }, { channel = "Metal", size = { 1.2771, 0.3038, 0.8391 }, offset = { -0.0001, 0.064, -0.3306 } } } },
		{ id = "StormPatch", name = "Captain's eye patch", place = "StormWall", where = "eyes", free = true, tris = 796, meshes = { { channel = "Matte", size = { 1.2935, 0.4474, 1.2896 }, offset = { -0.0044, 0.1407, 0.01 } }, { channel = "Metal", size = { 0.3031, 0.2917, 0.1641 }, offset = { -0.2288, 0.053, -0.5782 } } } },
		{ id = "Loupe", name = "Naturalist's loupe", place = "Auramvale", where = "eyes", tris = 922, meshes = { { channel = "Glass", size = { 0.3498, 0.5444, 0.2053 }, offset = { 0.2651, 0.2012, -0.791 } }, { channel = "Metal", size = { 0.5425, 0.5924, 0.6811 }, offset = { 0.3315, 0.1958, -0.5658 } }, { channel = "Matte", size = { 1.3037, 0.212, 1.2635 }, offset = { 0.0023, 0.2263, 0.022 } } } },
		{ id = "DuskVeil", name = "Dusk veil", place = "Vessina Sangrata", where = "mouth", tris = 1408, meshes = { { channel = "Matte", size = { 1.2966, 0.7142, 0.5523 }, offset = { 0, -0.406, -0.406 } }, { channel = "Metal", size = { 1.3334, 0.8232, 0.6404 }, offset = { 0, -0.4187, -0.3832 } } } },
		{ id = "WallGuard", name = "Paladin's face guard", place = "Lumengard", where = "mouth", tris = 1420, meshes = { { channel = "Matte", size = { 1.3077, 0.5784, 1.4 }, offset = { 0, -0.3326, -0.045 } }, { channel = "Metal", size = { 1.3492, 0.6061, 0.7124 }, offset = { 0, -0.3352, -0.4056 } } } },
		{ id = "PhysicianMask", name = "Physician's mask", place = "The Third Ring, Kairos", where = "mask", tris = 1532, meshes = { { channel = "Matte", size = { 1.2619, 0.7586, 1.4319 }, offset = { 0, -0.1078, -0.084 } }, { channel = "Metal", size = { 1.2781, 0.7161, 0.9482 }, offset = { 0, -0.154, -0.5854 } }, { channel = "Glass", size = { 0.6938, 0.21, 0.0691 }, offset = { 0, 0.064, -0.7334 } } } },
		{ id = "HopSprig", name = "Hop sprig", place = "Brewham", where = "ear", tris = 362, meshes = { { channel = "Matte", size = { 0.2388, 0.454, 0.6022 }, offset = { -0.6337, 0.1748, -0.148 } } } },
		{ id = "TrophyTooth", name = "Trophy tooth", place = "The Aesir of the Fringe", where = "ear", tris = 336, meshes = { { channel = "Metal", size = { 0.1804, 0.2069, 0.1336 }, offset = { -0.6414, -0.1008, -0.0903 } }, { channel = "Matte", size = { 0.0913, 0.2854, 0.1946 }, offset = { -0.6684, -0.3262, -0.1495 } } } },
		{ id = "TabletBand", name = "Tablet band", place = "Babili", where = "brow", tris = 632, meshes = { { channel = "Metal", size = { 1.2769, 0.0988, 1.3132 }, offset = { 0, 0.2328, -0.017 } }, { channel = "Matte", size = { 0.9014, 0.1609, 0.2292 }, offset = { 0, 0.2399, -0.5464 } } } },
		{ id = "ForgeGoggles", name = "Forge goggles", place = "Astorre", where = "eyes", tris = 880, meshes = { { channel = "Matte", size = { 1.264, 0.37, 1.3659 }, offset = { 0, 0.064, -0.051 } }, { channel = "Metal", size = { 1.2556, 0.33, 0.6492 }, offset = { 0, 0.064, -0.4802 } }, { channel = "Glass", size = { 0.7472, 0.236, 0.0678 }, offset = { 0, 0.064, -0.7538 } } } },
		{ id = "MendedMask", name = "Mended half mask", place = "Auramvale", where = "eyes", tris = 1364, meshes = { { channel = "Matte", size = { 1.2631, 0.4622, 1.4034 }, offset = { 0, 0.0762, -0.0248 } }, { channel = "Metal", size = { 0.9348, 0.4013, 0.2735 }, offset = { -0.0525, 0.0923, -0.5588 } } } },
		{ id = "BreathCloth", name = "Shipwright's breath cloth", place = "AshenFell", where = "mouth", tris = 932, meshes = { { channel = "Matte", size = { 1.2874, 0.4798, 1.4336 }, offset = { 0, -0.3046, 0.0049 } }, { channel = "Metal", size = { 0.4504, 0.0805, 0.1182 }, offset = { 0, -0.114, -0.6678 } } } },
	},
}
end
MODS["FaceItems"] = function()
--!strict
-- Purpose: beards and face items as data: settings, captions, what goes with what, and which looks are allowed.
-- Dependencies: ReplicatedStorage.FaceItemShapes (generated by roblox/models/face/export.py).
-- Public API: CFG, Groups, Beards, BeardById, InGroup, Wears, WearById, clean(raw, out, dyes, trusted), toggle(look, id) -> { id },
--   owns(look, id), earn(look, id) -> boolean, shows(look) -> { beard, lip, wears }, wearsAt(look, where) -> boolean.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shapes = require(ReplicatedStorage:WaitForChild("FaceItemShapes")) :: any

type Shape = { channel: string, size: { number }, offset: { number } }
type Beard = { id: string, name: string, group: string, tris: number, long: boolean?, meshes: { Shape }, plate: { Shape }? }
type Wear = { id: string, name: string, place: string, where: string, free: boolean?, tris: number, line: string, meshes: { Shape } }

local FaceItems = {}

FaceItems.CFG = {
	MeshFolder = "FaceItemMeshes", -- ReplicatedStorage folder of the imported MeshParts (Beard_*, Wear_*)
	ModelName = "ElysiumFaceItems", -- model under the character holding the welded meshes
	PlateAttr = "ElysiumBeardOverPlate", -- character attribute: a chestpiece is worn, hanging beards lie in front of it
	RaceParts = "ElysiumRaceParts", -- RaceBodies' model; its CrownSlot goes out of sight under a brow item
	CrownSlot = "Circlet",
	HeadCoveredAttr = "ElysiumHeadCovered", -- character attribute from ArmorVisuals: a helm hides the race parts of the head
	HeadHeight = 1.2, -- head height the meshes were made for
	Turn = CFrame.Angles(0, math.pi, 0), -- Studio's importer lands these files back to front (seen on the race parts, Dec 22 2026): undone about each mesh's own centre
	TieColor = Color3.fromHex("#8c6a32"), -- rings on plaits: the design system's old bronze, as on hair
	GlassClear = 0.35, -- transparency of lenses
	MaxWears = 3,
	ChangeCooldown = 0.25, -- seconds between changes the server accepts from one player
	MatchBrows = 1, -- beard dye index that follows the brow colour (HairData.Dyes)
}

-- places on the face that cannot be used at the same time, besides one item per place
local CLASH: { [string]: { string } } = { mask = { "eyes", "mouth" }, eyes = { "mask" }, mouth = { "mask" } }
-- what an item puts out of sight: the moustache, the jaw (short beards; a long one hangs out below), the nose
local COVERS: { [string]: { lip: boolean?, jaw: boolean? } } = {
	PhysicianMask = { lip = true },
	WallGuard = { lip = true },
	DuskVeil = { lip = true, jaw = true },
	BreathCloth = { lip = true, jaw = true },
}

local LINES: { [string]: string } = {
	RoadCoin = "A first road-coin, kept instead of pressed into the Path.",
	TitanHook = "Leviathan bone, ten years in seawater, from the bone-shipwrights.",
	GrownBand = "A living shoot of trained wood with three moonstones.",
	RoseGlasses = "Panes of the coloured glass in Vessina's churches.",
	StormPatch = "A rim of green copper and the rod that takes the lightning.",
	TideChain = "Pearl and coral, given to a guest who asked with respect.",
	Loupe = "Brass and glass of the Naturalist Society, with a second lens that folds down.",
	DuskVeil = "Wine cloth on a silver chain, for Vessina's long dusk.",
	WallGuard = "White enamel and gold, for eleven days on the Wall.",
	PhysicianMask = "Leather, green glass and a drum of herbs to breathe through.",
	HopSprig = "Off the best bine in town, tucked behind the ear.",
	TrophyTooth = "From the last worthy opponent, bound in iron.",
	TabletBand = "Lapis and fired clay. The wedges say which school you argue for.",
	ForgeGoggles = "Smoked glass, for forges that never go cold.",
	MendedMask = "Porcelain, broken once and mended in gold.",
	BreathCloth = "Tied on before the shift, with a copper clip at the nose.",
}

FaceItems.Groups = Shapes.Groups :: { string }
FaceItems.Beards = Shapes.Beards :: { Beard }
FaceItems.Wears = Shapes.Wears :: { Wear }
FaceItems.BeardById = {} :: { [string]: Beard }
FaceItems.InGroup = {} :: { [string]: { Beard } }
FaceItems.WearById = {} :: { [string]: Wear }
for _, group in ipairs(FaceItems.Groups) do
	FaceItems.InGroup[group] = {}
end
for _, beard in ipairs(FaceItems.Beards) do
	FaceItems.BeardById[beard.id] = beard
	table.insert(FaceItems.InGroup[beard.group], beard)
end
for _, wear in ipairs(FaceItems.Wears) do
	wear.line = LINES[wear.id] or ""
	FaceItems.WearById[wear.id] = wear
end

local function clashes(a: Wear, b: Wear): boolean
	return a.where == b.where or table.find(CLASH[a.where] or {}, b.where) ~= nil
end

function FaceItems.owns(look: any, id: string): boolean
	local wear = FaceItems.WearById[id]
	return wear ~= nil and (wear.free == true or table.find(look.earned or {}, id) ~= nil)
end

-- What is worn after a click on this item: off when it was on; else on, and whatever sits in its place comes off.
function FaceItems.toggle(look: any, id: string): { string }
	local wear, out, was = FaceItems.WearById[id], {}, false
	for _, other in ipairs(look.wears or {}) do
		if other == id then
			was = true
		elseif not clashes(wear, FaceItems.WearById[other]) then
			table.insert(out, other)
		end
	end
	if not was then
		if #out >= FaceItems.CFG.MaxWears then table.remove(out, 1) end -- the oldest makes room
		table.insert(out, id)
	end
	return out
end

-- Adds an item to what this look may wear. False when it is free or already earned.
function FaceItems.earn(look: any, id: string): boolean
	if not FaceItems.WearById[id] or FaceItems.owns(look, id) then return false end
	look.earned = look.earned or {}
	table.insert(look.earned, id)
	return true
end

-- Copies the valid face fields of raw into out: beard (id or nil), beardDye (1..dyes), wears and earned (ids).
-- An untrusted look (from a client) earns nothing, so it can only wear the free items.
function FaceItems.clean(raw: any, out: any, dyes: number, trusted: boolean?)
	if type(raw.beard) == "string" and FaceItems.BeardById[raw.beard] then out.beard = raw.beard end
	local dye = raw.beardDye
	out.beardDye = if type(dye) == "number" and dye % 1 == 0 and dye >= 1 and dye <= dyes then dye else FaceItems.CFG.MatchBrows
	out.wears, out.earned = {}, {}
	if trusted and type(raw.earned) == "table" then
		for i = 1, #FaceItems.Wears do
			local id = raw.earned[i]
			if type(id) == "string" then FaceItems.earn(out, id) end
		end
	end
	if type(raw.wears) ~= "table" then return end
	for i = 1, FaceItems.CFG.MaxWears do
		local id = raw.wears[i]
		if type(id) == "string" and FaceItems.owns(out, id) and not table.find(out.wears, id) then
			out.wears = FaceItems.toggle(out, id)
		end
	end
end

function FaceItems.wearsAt(look: any, where: string): boolean
	for _, id in ipairs(look.wears or {}) do
		if FaceItems.WearById[id].where == where then return true end
	end
	return false
end

-- What can be seen of a look: masks and veils hide what is under them.
function FaceItems.shows(look: any): { beard: boolean, lip: boolean, wears: { string } }
	local lip, jaw, mouth = true, true, false
	for _, id in ipairs(look.wears or {}) do
		local cover = COVERS[id]
		if cover then
			mouth = true
			if cover.lip then lip = false end
			if cover.jaw then jaw = false end
		end
	end
	local wears = {}
	for _, id in ipairs(look.wears or {}) do
		if not (mouth and FaceItems.WearById[id].where == "nose") then table.insert(wears, id) end
	end
	local beard = look.beard and FaceItems.BeardById[look.beard]
	return { beard = beard ~= nil and (jaw or beard.long == true), lip = beard ~= nil and lip, wears = wears }
end

return FaceItems
end
MODS["FaceItemVisuals"] = function()
--!strict
-- Purpose: puts a beard and face items on a character's head, and fits them to the armour worn (server and previews).
-- Dependencies: ReplicatedStorage.FaceItems, ReplicatedStorage.FaceItemMeshes (imported MeshParts).
-- Public API: wear(char, look, dye, skin), clear(char), fit(char, overPlate, hidden, openHelm).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FaceItems = require(ReplicatedStorage:WaitForChild("FaceItems")) :: any
local CFG = FaceItems.CFG

local Visuals = {}

-- finish or channel -> how a mesh is drawn; the colour of a face item lies in its vertex colours, so its part is white
local WHITE = Color3.new(1, 1, 1)
local METAL = { Tie = true, Metal = true }

local function vector(a: { number }): Vector3
	return Vector3.new(a[1], a[2], a[3])
end

local function add(model: Model, head: BasePart, folder: Instance, name: string, shape: any, color: Color3)
	local template = folder:FindFirstChild(name)
	if not (template and template:IsA("BasePart")) then return end
	local scale = head.Size.Y / CFG.HeadHeight
	local p = template:Clone()
	p.Size = vector(shape.size) * scale
	p.Color = color
	p.Material = if METAL[shape.channel] then Enum.Material.Metal else Enum.Material.SmoothPlastic
	p.Transparency = if shape.channel == "Glass" then CFG.GlassClear else 0
	p.Anchored, p.Massless = false, true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	local rest = CFrame.new(vector(shape.offset) * scale) * CFG.Turn
	p.CFrame = head.CFrame * rest
	local weld = Instance.new("Weld")
	weld.Name = "FaceItemWeld"
	weld.Part0, weld.Part1, weld.C0 = head, p, rest
	weld.Parent = p
	p.Parent = model
end

local function build(char: Model, model: Model, look: any, dye: Color3, skin: Color3)
	local head = char:FindFirstChild("Head") :: BasePart?
	local folder = ReplicatedStorage:FindFirstChild(CFG.MeshFolder)
	if not (head and folder) then return end
	local shows = FaceItems.shows(look)
	local beard = look.beard and FaceItems.BeardById[look.beard]
	if beard then
		local over = {}
		if char:GetAttribute(CFG.PlateAttr) == true then
			for _, shape in ipairs(beard.plate or {}) do over[shape.channel] = shape end
		end
		for _, shape in ipairs(beard.meshes) do
			local channel = shape.channel
			if if channel == "Lip" then shows.lip else shows.beard then
				local color = if channel == "Tie" then CFG.TieColor elseif channel == "Stubble" then skin else dye
				add(model, head, folder, "Beard_" .. beard.id .. "_" .. channel .. (if over[channel] then "Plate" else ""), over[channel] or shape, color)
			end
		end
	end
	for _, id in ipairs(shows.wears) do
		for _, shape in ipairs(FaceItems.WearById[id].meshes) do
			add(model, head, folder, "Wear_" .. id .. "_" .. shape.channel, shape, WHITE)
		end
	end
end

-- A people's own circlet lies where a brow item goes: it hides while one is worn.
local function hideCrown(char: Model, hide: boolean)
	local parts = char:FindFirstChild(CFG.RaceParts)
	for _, p in ipairs(parts and parts:GetChildren() or {}) do
		if p:IsA("BasePart") and p:GetAttribute("RaceSlot") == CFG.CrownSlot and (hide or p:GetAttribute("UnderFaceItem")) then
			p:SetAttribute("UnderFaceItem", hide or nil)
			p.Transparency = if hide or char:GetAttribute(CFG.HeadCoveredAttr) == true then 1 else 0
		end
	end
end

function Visuals.clear(char: Model)
	local old = char:FindFirstChild(CFG.ModelName)
	if old then old:Destroy() end
end

-- Replaces what the character wears on its face. look: a cleaned look (beard, wears).
function Visuals.wear(char: Model, look: any, dye: Color3, skin: Color3)
	Visuals.clear(char)
	hideCrown(char, FaceItems.wearsAt(look, "brow"))
	if not look.beard and #(look.wears or {}) == 0 then return end
	local model = Instance.new("Model")
	model.Name = CFG.ModelName
	-- kept on the model, so fit() can build it again without knowing the look
	model:SetAttribute("Beard", look.beard)
	model:SetAttribute("Wears", table.concat(look.wears or {}, ","))
	model:SetAttribute("Dye", dye)
	model:SetAttribute("Skin", skin)
	build(char, model, look, dye, skin)
	model.Parent = char
end

-- openHelm: an open helm or a diadem lies where brow items go, so only those hide.
local function setHidden(char: Model, hidden: boolean, openHelm: boolean?)
	local model = char:FindFirstChild(CFG.ModelName)
	if not model then return end
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") then
			local item = openHelm and FaceItems.WearById[string.match(p.Name, "^Wear_(%w+)_") or ""]
			local covered = hidden or (item and item.where == "brow")
			p.Transparency = if covered then 1 elseif string.match(p.Name, "_Glass$") then CFG.GlassClear else 0
		end
	end
end

-- Called whenever the armour changes. overPlate: a chestpiece is worn; hidden: a closed helm is; openHelm: an open one is.
function Visuals.fit(char: Model, overPlate: boolean, hidden: boolean, openHelm: boolean?)
	if (char:GetAttribute(CFG.PlateAttr) == true) ~= overPlate then
		char:SetAttribute(CFG.PlateAttr, overPlate)
		local model = char:FindFirstChild(CFG.ModelName)
		local beard = model and FaceItems.BeardById[model:GetAttribute("Beard")]
		if model and beard and beard.plate then
			local wears = string.split(model:GetAttribute("Wears"), ",")
			if wears[1] == "" then wears = {} end
			Visuals.wear(char, { beard = beard.id, wears = wears }, model:GetAttribute("Dye"), model:GetAttribute("Skin"))
		end
	end
	setHidden(char, hidden, openHelm)
end

return Visuals
end
MODS["FaceItemPanel"] = function()
--!strict
-- Purpose: the list in the equipment menu where a player puts on and takes off the face items their character owns.
-- Dependencies: ElysiumUI, FaceItems, ReplicatedStorage.EquipmentRemote (action "FaceItem", checked on the server).
-- Public API: new(parent) -> panel; panel:show(look), panel:setVisible(on) (the button), panel:close().

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local FaceItems = require(ReplicatedStorage:WaitForChild("FaceItems")) :: any
local C = UI.Color

local CFG = {
	Button = Vector2.new(120, 32),
	Edge = 12,
	Width = 276,
	Row = 46, -- a finger's height
	Z = 5, -- over the figure
}

local Panel = {}
Panel.__index = Panel

function Panel.new(parent: Instance): any
	local self = setmetatable({ rows = {} }, Panel) :: any
	self.remote = ReplicatedStorage:WaitForChild("EquipmentRemote")
	self.button = UI.button("Face items", function() self:_toggle() end, {
		Name = "FaceItems", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -CFG.Edge, 0, CFG.Edge), Size = UDim2.fromOffset(CFG.Button.X, CFG.Button.Y), ZIndex = CFG.Z, Parent = parent,
	}, "ghost")
	local top = CFG.Edge * 2 + CFG.Button.Y
	self.box = UI.panel({
		Name = "FaceItemList", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -CFG.Edge, 0, top),
		Size = UDim2.new(0, CFG.Width, 1, -top - 60), Visible = false, ZIndex = CFG.Z, Parent = parent,
	}, { raised = true })
	self.list = UI.new("ScrollingFrame", {
		Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -12, 1, -16), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, ScrollBarImageColor3 = C.Rule, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y, Selectable = false, ZIndex = CFG.Z, Parent = self.box,
	})
	UI.list(self.list, 4)
	for i, wear in ipairs(FaceItems.Wears) do self:_row(i, wear) end
	return self
end

function Panel._row(self: any, order: number, wear: any)
	local b = UI.new("TextButton", {
		Name = wear.id, LayoutOrder = order, AutoButtonColor = false, Text = "", BorderSizePixel = 0, BackgroundColor3 = C.Wine, BackgroundTransparency = 1,
		Size = UDim2.new(1, -8, 0, CFG.Row), ZIndex = CFG.Z, Parent = self.list,
	})
	UI.corner(b, UI.RadiusXS)
	local stroke = UI.stroke(b, C.Rule)
	UI.selectable(b)
	local name = UI.text("Body", wear.name, { Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 0, 20), ZIndex = CFG.Z, Parent = b })
	local line = UI.text("Small", "", { Position = UDim2.fromOffset(10, 24), Size = UDim2.new(1, -20, 0, 16), ZIndex = CFG.Z, Parent = b })
	b.Activated:Connect(function()
		if self.look and FaceItems.owns(self.look, wear.id) then self.remote:FireServer("FaceItem", wear.id) end
	end)
	self.rows[wear.id] = { button = b, stroke = stroke, name = name, line = line }
end

function Panel._toggle(self: any)
	self.box.Visible = not self.box.Visible
	if self.box.Visible and UI.isGamepad() then UI.select(self.rows[FaceItems.Wears[1].id].button) end
end

-- Paints which items are owned and worn.
function Panel.show(self: any, look: any)
	self.look = look
	for _, wear in ipairs(FaceItems.Wears) do
		local row = self.rows[wear.id]
		local owned, on = FaceItems.owns(look, wear.id), table.find(look.wears or {}, wear.id) ~= nil
		row.name.TextColor3 = if owned then C.Ink else C.Muted
		row.line.Text = if on then "Worn  ·  " .. wear.place elseif owned then wear.place else "To be earned  ·  " .. wear.place
		row.line.TextColor3 = C.Muted
		row.stroke.Color = if on then C.Wine else C.Rule
		row.button.BackgroundTransparency = if on then UI.Alpha.Wash else 1
	end
end

function Panel.close(self: any)
	self.box.Visible = false
end

function Panel.setVisible(self: any, on: boolean)
	self.button.Visible = on
	if not on then self:close() end
end

return Panel
end
MODS["NpcWorld"] = function()
--!strict
-- Purpose: where the lore NPCs stand, what they wear, which barks they speak; townsfolk extras; quest objects.
-- Dependencies: none (pure data). Read by NpcService (server) and LoreClient (barks, visibility).
-- Public API: returns { places, spawns, extras, objects, peoples }.
--
-- Placement: each place names marker(s) under Workspace.ElysiumMap.Locations (tried in order, the first found
-- wins) and an offset in studs from it. A Part tagged NpcPost with attribute NpcId = <spawn id> overrides the data
-- (the map thread hand-places those). All offsets here are proposals until the posts exist.

type Place = { anchors: { string }, offset: { number } }
type Spawn = {
	id: string,             -- unique in the world; also the NpcPost NpcId
	npc: string?,           -- lore NPC id (defaults to id)
	quest: string?,         -- questline whose NPC entry and greeting this spawn uses (defaults to the first that lists it)
	place: string?,         -- key of places (defaults to the lore NPC's place)
	offset: { number }?,    -- added to the place's offset
	outfit: string,         -- NpcOutfits key
	creature: string?,      -- a creature body (CreatureVisuals) worn instead of the outfit, once the place has it
	creatureGreeting: string?, -- the greeting node when it wears its creature body (a scene the stand-in would not show)
	race: string?,          -- RaceData id, when the lore people is not a playable people
	look: { [string]: any }?, -- RaceBodies look fields (skin, body, hideHair, beard, wears: FaceItems ids)
	barks: string?,         -- Barks.places key
	onlyWhen: { [string]: any }?, -- Condition: shown to (and talkable by) players for whom it holds
	faction: string?,       -- Factions id, shown in the journal
	face: number?,          -- yaw in degrees
	post: boolean?,         -- false: never stood at an NpcPost (a quest room, not the map's marker)
}

-- RaceData ids for lore peoples
local peoples: { [string]: string } = {
	Human = "Human", Dwarf = "Dwarf", Vampire = "Vampire", Werewolf = "Werewolf", HighElf = "HighElf",
	SwampbornElf = "WoodElf", Tiefling = "Tiefling", Orc = "Orc", Aesir = "Aesir", Vanir = "Vanir",
	Mindflayer = "Human", Unknown = "Human", None = "Human",
}

local function at(anchors: { string }, x: number, z: number, y: number?): Place
	return { anchors = anchors, offset = { x, y or 0, z } }
end

local HH = { "Hearthholm" }
local BREW = { "Brewham" }
local VES = { "Vessina Sangrata" }
local LUM = { "Lumengard" }
local KAI = { "The City of Kairos" }
local AST = { "Astorre City" }

local places: { [string]: Place } = {
	["hearthholm.green"] = at(HH, 0, 10),
	["hearthholm.wharf_path"] = at({}, 0, 0), -- only where the map has a marker of that name: the last stretch from the wharf
	["hearthholm.tavern"] = at(HH, 16, 6),
	["hearthholm.shrine_aranyi"] = at(HH, -22, 14),
	["hearthholm.smithy"] = at(HH, 20, -18),
	["hearthholm.mansion"] = at(HH, -8, -44),
	["hearthholm.mansion.desk"] = at(HH, -12, -50),
	["hearthholm.graveyard"] = at(HH, -20, -58), -- behind the manor; marked once the village stands on the coast
	["hearthholm.crypt_door"] = at(HH, -4, -54), -- the grate under the grave house
	["hearthholm.crypt"] = at(HH, -6, -64),
	["hearthholm.keep"] = at(HH, 6, -80),
	["hearthholm.keep_gate"] = at(HH, 6, -70), -- outside, before the great gate
	["hearthholm.keep_side_door"] = at(HH, 22, -72), -- outside, at the small door
	["hearthholm.keep.throne"] = at(HH, 6, -92),
	["hearthholm.carriage"] = at(HH, 44, 4), -- on the village's own road; the Gilded Path does not come here
	-- The crossroads where the coin road to Vessina leaves the Gilded Path. It needs a marker of this name once Hearthholm stands on the
	-- coast: the fallback is the old village edge, right only while the Path still passes the village.
	["gilded_path.vessina_road"] = at(HH, 40, -6),
	["gilded_path.waystation_fallowmere"] = at({ "Fallowmere", "Brewham Road", "Brewham" }, -30, 20),
	["gilded_path.worn_stretch"] = at({ "Brewham Road", "Brewham" }, 60, 0),
	-- the other waystations and the road works: only where the map has a marker of that name
	["gilded_path.waystation_astorre"] = at({}, 0, 0),
	["gilded_path.waystation_halfway"] = at({}, 0, 0),
	["gilded_path.waystation_last_lantern"] = at({}, 0, 0),
	["gilded_path.works_sirens_end"] = at({}, 0, 0),
	["gilded_path.works_wall_road"] = at({}, 0, 0),
	["orchard.wood_east_of_path"] = at({ "East Orchard Hamlet", "Brewham" }, 90, 30),
	["brewham.barley_mow"] = at(BREW, 10, 8),
	["brewham.behind_barley_mow"] = at(BREW, 14, 22),
	-- where daily life begins once the map marks it (LifeData): never guessed
	["brewham.market"] = at({}, 0, 0),
	["vessina.vineyard"] = at({}, 0, 0),
	["vessina.street"] = at({}, 0, 0),
	["sirens_end.quay"] = at({}, 0, 0),
	["fishing_bay.beach"] = at({}, 0, 0),
	["auramvale.coin_road"] = at({}, 0, 0),
	["brewham.fenner_maltings"] = at(BREW, -24, -12),
	["brewham.river_road_inn"] = at({ "Riverside Road", "Brewham" }, 30, -30),
	["auramvale.guildhall"] = at({ "Merchant's Guild Hall", "Auramvale" }, 0, 8),
	["auramvale.copper_steps"] = at({ "Lower Town Market", "Auramvale" }, -10, 0),
	["auramvale.river_wharves"] = at({ "Vintners' Quay", "Auramvale" }, 12, 0),
	["auramvale.scriveners_hall"] = at({ "Sundial Court", "Auramvale" }, 0, -10),
	["auramvale.arena"] = at({ "The Auramvale Arena", "Auramvale" }, 0, 14),
	["auramvale.fey_market"] = at({ "The Fey Stair", "Auramvale" }, 0, 6),
	["sedgecombe.green"] = at({ "Sedgecombe", "Riverside Hamlet" }, 0, 6),
	["sedgecombe.well"] = at({ "Sedgecombe", "Riverside Hamlet" }, 8, -4),
	["sedgecombe.tunnels.deep"] = at({ "Sedgecombe", "Riverside Hamlet" }, 10, -10, -14),
	["vessina.wine_gate"] = at({ "The Gilded Gate", "Vessina Sangrata" }, 0, 10),
	["vessina.aglionero_court"] = at(VES, -30, 10),
	["vessina.outside_walls.still"] = at({ "Vessina South Road", "Vessina Sangrata" }, 40, 60),
	["vessina.baroleris_salon"] = at({ "Palazzo Quarter", "Vessina Sangrata" }, 10, -6),
	["vessina.river_inn"] = at({ "Vintners' Row", "Vessina Sangrata" }, 0, 8),
	["vessina.river_scales"] = at({ "The Tariff House", "Vessina Sangrata" }, 0, 6),
	["vessina.nebbiarno_cellar"] = at({ "House Nebbiarno", "Vessina Sangrata" }, 0, 8),
	["vessina.sangiovessa_house"] = at({ "Palazzo Sangiovessa", "Palazzo Sanguinius", "Vessina Sangrata" }, 0, 10),
	["vessina.long_road"] = at({ "Wine Road", "Vessina Sangrata" }, 0, 40),
	["lumengard.gate"] = at(LUM, 0, 30),
	["lumengard.inquisition_hall"] = at({ "The Inquisition Citadel", "Lumengard" }, 0, 10),
	["lumengard.wall.third_reservoir"] = at({ "The Watch Corridor", "Lumengard" }, 0, -20),
	["lumengard.first_flame"] = at({ "Temple Quarter", "Lumengard" }, 0, 8),
	["lumengard.convoy"] = at({ "The Drill Yard", "Lumengard" }, 0, 12),
	-- Astorre City: the human plain below, the dwarven terraces above (offsets are guesses until NpcPosts)
	["astorre.lower_square"] = at(AST, 0, 30),
	["astorre.terraces"] = at(AST, -20, -40),
	["astorre.library"] = at(AST, 25, 10),
	["astorre.seam"] = at(AST, -40, -90),
	["astorre.deep_cellar"] = at(AST, 10, -20),
	-- Kairos: the four rings around the spire (offsets are guesses until the map places NpcPosts)
	["kairos.outer_ring"] = at(KAI, 0, 120),
	["kairos.second_ring"] = at(KAI, 70, 60),
	["kairos.third_ring"] = at(KAI, -60, 40),
	["kairos.atelier"] = at(KAI, -80, 10),
	["kairos.mortuary"] = at(KAI, -50, -20),
	["kairos.archive"] = at(KAI, 30, -30),
	["kairos.high_court"] = at(KAI, 0, -50),
}

local spawns: { Spawn } = {
	-- Hearthholm (The sealed keep) -------------------------------------------------------------------------------
	{ id = "joe", outfit = "keeper", barks = "hearthholm", faction = "hearthholm", look = { skin = 3, beard = "Walrus" } },
	{ id = "shrinekeeper", outfit = "shrine", barks = "hearthholm", faction = "hearthholm", look = { body = "Female", skin = 2 } },
	{ id = "smith", outfit = "smith", barks = "hearthholm", faction = "hearthholm", look = { beard = "Smith", wears = { "ForgeGoggles" } } },
	-- post = false: she is met in the throne room, never at an NpcPost by the keep's gate
	{ id = "lady", outfit = "lady_varrow", look = { body = "Female" }, place = "hearthholm.keep.throne", faction = "hearthholm", post = false,
		onlyWhen = { stageIs = { quest = "sealed_keep", stage = "throne_room" }, notFlag = "lady_defeated", marked = "hearthholm.crypt_door" } },
	{ id = "lady_gate", npc = "lady", quest = "sealed_keep", outfit = "lady_varrow", look = { body = "Female" }, place = "hearthholm.keep_gate", faction = "hearthholm", post = false,
		onlyWhen = { stageIs = { quest = "sealed_keep", stage = "throne_room" }, flag = "scene_lady_comes_out", notFlag = "lady_defeated", notMarked = "hearthholm.crypt_door" } },
	-- Brother Ancel walks the road and turns up in Brewham later
	{ id = "ancel", quest = "road_remembers", outfit = "viatic", faction = "viaticum", look = { beard = "Boxed", wears = { "RoadCoin" } } },
	{ id = "ancel_brewham", npc = "ancel", quest = "second_pour", place = "brewham.barley_mow", offset = { 4, 0, 3 },
		outfit = "viatic", faction = "viaticum", look = { beard = "Boxed", wears = { "RoadCoin" } } },
	-- The road (The road remembers) --------------------------------------------------------------------------------
	{ id = "aldith", outfit = "waystation", barks = "gilded_path", faction = "viaticum", look = { body = "Female", wears = { "GrownBand" } } },
	{ id = "crew_lead", outfit = "road_crew", barks = "gilded_path", faction = "viaticum", look = { wears = { "RoadCoin" } } },
	{ id = "hild", outfit = "waystation", barks = "gilded_path", faction = "viaticum",
		look = { body = "Female", face = "Keen", skin = 1, brow = 4, marks = false, hair = "DutchBraids", hairDye = 8, wears = { "RoadCoin" } } },
	{ id = "perrin", outfit = "waystation", barks = "gilded_path", faction = "viaticum",
		look = { face = "Gentle", skin = 2, brow = 3, hair = "Tousled", hairDye = 5, beard = "Chops", beardDye = 5 } },
	{ id = "berit", outfit = "waystation", barks = "gilded_path", faction = "viaticum",
		look = { body = "Female", part = 2, face = "Hooded", skin = 2, brow = 1, hair = "SideBraid", hairDye = 12 } },
	{ id = "dorrin", outfit = "road_crew", barks = "road_works", faction = "viaticum",
		look = { face = "Stern", skin = 2, brow = 1, hair = "Topknot", hairDye = 2, beard = "Horseshoe", beardDye = 2 } },
	{ id = "sefa", outfit = "road_crew", barks = "road_works", faction = "viaticum",
		look = { body = "Female", face = "Keen", skin = 4, brow = 2, hair = "SlickBack", hairDye = 2, wears = { "RoadCoin" } } },
	{ id = "harl", outfit = "bandit", look = { beard = "Stubble" }, onlyWhen = { stageIs = { quest = "road_remembers", stage = "worn_stretch" }, notFlag = "harl_fight" } },
	{ id = "tobin", outfit = "viatic", faction = "viaticum",
		onlyWhen = { stageAtLeast = { quest = "road_remembers", stage = "off_road" } } },
	-- Brewham (The second pour) -------------------------------------------------------------------------------------
	{ id = "rosamund", outfit = "keeper", barks = "brewham", faction = "brewham", look = { body = "Female", wears = { "HopSprig" } } },
	{ id = "wat", outfit = "labourer", barks = "brewham", faction = "brewham", look = { beard = "Chops", wears = { "HopSprig" } } },
	{ id = "corrado", outfit = "montefalcor", faction = "h_montefalcor", look = { beard = "Court" } },
	-- Auramvale (Thirty names) -----------------------------------------------------------------------------------------
	{ id = "mistress", outfit = "guild", look = { body = "Female" }, barks = "auramvale", faction = "guild" },
	{ id = "bettine", outfit = "villager_c", barks = "auramvale", faction = "mafia", look = { body = "Female", skin = 2 } },
	{ id = "lucan", outfit = "wharf", barks = "auramvale", faction = "mafia" },
	{ id = "ottilie", outfit = "sister", look = { body = "Female" }, barks = "auramvale", faction = "mafia" },
	{ id = "champion", outfit = "gladiator", barks = "auramvale", faction = "mafia", race = "Orc" },
	{ id = "stallkeeper", outfit = "fey", race = "HighElf" },
	-- Sedgecombe (The quiet village) ------------------------------------------------------------------------------------
	{ id = "nell", outfit = "child" },
	{ id = "reeve", outfit = "villager", look = { skin = 1, beard = "Full", beardDye = 11, hairDye = 11 } },
	{ id = "flayer", outfit = "mindflayer", creature = "FieldKeeper", creatureGreeting = "flayer_meet", race = "Human", look = { skin = 6, hideHair = true },
		onlyWhen = { stageAtLeast = { quest = "quiet_village", stage = "tunnels" }, notFlag = "flayer_fight" } },
	-- Vessina Sangrata (The host drinks last) ----------------------------------------------------------------------------
	{ id = "ilaria", outfit = "vessina_servant", barks = "vessina", faction = "h_sangiovessa" },
	{ id = "cassio", outfit = "aglionero", barks = "vessina", faction = "h_aglionero" },
	{ id = "teo", outfit = "new_wave", faction = "new_wave", look = { beard = "Stubble" } },
	{ id = "livia", outfit = "baroleris", barks = "vessina", faction = "h_baroleris" },
	{ id = "saule", outfit = "inquisition_agent", faction = "inquisition", look = { beard = "Handlebar" } },
	{ id = "sanguinius", outfit = "sangiovessa", faction = "h_sangiovessa" },
	-- Lumengard and the Wall (The eleventh day) ------------------------------------------------------------------------------
	{ id = "holt", outfit = "inquisitor", barks = "lumengard", faction = "inquisition" },
	{ id = "holt_hearthholm", npc = "holt", quest = "eleventh_day", place = "hearthholm.keep_gate", offset = { 7, 0, 5 },
		outfit = "inquisitor", faction = "inquisition",
		onlyWhen = { stageAtLeast = { quest = "eleventh_day", stage = "convoy" } } },
	{ id = "venn", outfit = "wall_paladin", barks = "lumengard", faction = "paladins", look = { beard = "Boxed" } },
	{ id = "pell", outfit = "flame_priest", barks = "lumengard", faction = "asthopholean" },
	{ id = "corwen", place = "lumengard.convoy", offset = { 5, 0, 0 }, outfit = "hired_blade",
		onlyWhen = { notFlag = "met_thirteenth" } },
	{ id = "cleric", outfit = "asthopholean", faction = "asthopholean", look = { beard = "Strap" } },
	-- Astorre City (The seam not mined) ---------------------------------------------------------------------------------
	{ id = "tolliver", outfit = "labourer", barks = "astorre", faction = "astorre", look = { beard = "Full" } },
	{ id = "gunnhild", outfit = "smith", barks = "astorre", faction = "astorre", look = { body = "Female", wears = { "ForgeGoggles" } } },
	{ id = "orrin", outfit = "scholar", faction = "astorre", look = { beard = "OnePlait", beardDye = 11, hairDye = 11 } },
	{ id = "haggler", outfit = "hired_blade", barks = "astorre", look = { wears = { "TrophyTooth" } } },
	-- The City of Kairos (The fog parts) ---------------------------------------------------------------------------------
	{ id = "hesper", outfit = "kairos_clerk", barks = "kairos", faction = "spire" },
	{ id = "corvin", outfit = "kairos_notary", barks = "kairos", faction = "spire", look = { skin = 6, beard = "Pencil" } },
	{ id = "ysolde", outfit = "houndmaster", barks = "kairos", faction = "spire" },
	{ id = "nim", outfit = "labourer", faction = "rebellion", onlyWhen = { stageAtLeast = { quest = "fog_parts", stage = "courier" } } },
	{ id = "soulful", outfit = "kairos_notary", faction = "rebellion", look = { skin = 6 }, onlyWhen = { flag = "warned_courier" } },
	{ id = "sorter", outfit = "thinking_machine", look = { skin = 6 } },
	{ id = "luprecal", outfit = "kairos_lich", faction = "spire", look = { skin = 6 } },
}

-- Townsfolk: no talk, only walk-past barks. Plain underarmour (owner's rule) and a few in armour where it suits.
-- needs = the marker of a town with a day plan (LifeData). While daily life is switched off they stand at rest = "town/spot" of
-- LifeMaps; those without one do not come at all, or they would all stand on the marker.
-- city = the walkable copy of a city they live in (a child of Workspace.LiveCities): they are there only while the copy is.
type Extra = { id: string, name: string, role: string, place: string, onlyWhen: any?, offset: { number }, outfit: string,
	race: string?, look: { [string]: any }?, barks: string?, face: number?, needs: string?, rest: string?, act: string?, hush: boolean?, city: string? }
-- The book: Hearthholm's children, elders and wounded are shut in the keep when the story begins. So the village is quiet
-- and only grown people are about until this player has brought them out; then the rest come back to the green.
local FREED = { stageAtLeast = { quest = "sealed_keep", stage = "aftermath" } }

local extras: { Extra } = {
	{ id = "hh_villager_1", name = "Milkmaid", role = "Hearthholm", place = "hearthholm.green", offset = { -6, 0, 2 }, outfit = "villager", barks = "hearthholm",
		look = { body = "Female", face = "Bright", skin = 2, brow = 3, hair = "SlickBack", hairDye = 5 } },
	{ id = "hh_villager_2", name = "Villager", role = "Hearthholm", place = "hearthholm.green", offset = { 7, 0, -3 }, outfit = "villager_b", barks = "hearthholm",
		look = { face = "Sly", skin = 4, brow = 2, hair = "LowBun", hairDye = 2 } },
	{ id = "hh_stall", name = "Stallkeeper", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "hearthholm",
		look = { body = "Female", face = "Bright", skin = 3, brow = 1, hair = "CrownBraid", hairDye = 11 } },
	{ id = "hh_farmhand", name = "Farmhand", role = "Hearthholm", place = "hearthholm.green", offset = { 2, 0, 9 }, outfit = "labourer", race = "Dwarf", barks = "hearthholm",
		look = { face = "Gentle", skin = 1, brow = 1, hair = "LowTied", hairDye = 6, beard = "Wild", beardDye = 6 } },
	-- the rest of the village: LifeData gives them their day, so they need the new village
	{ id = "hh_talker_1", name = "Villager", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "villager", barks = "hearthholm",
		look = { face = "Bright", skin = 3, brow = 1, hair = "Balding", hairDye = 3, beard = "Chops", beardDye = 3 } },
	{ id = "hh_talker_2", name = "Villager", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "villager_b", barks = "hearthholm",
		look = { body = "Female", face = "Sly", skin = 2, brow = 3, hair = "CrownBraid", hairDye = 6 } },
	{ id = "hh_oldman", name = "Old villager", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "villager_c", barks = "hearthholm",
		look = { face = "Gentle", skin = 2, brow = 5, hair = "LowTied", hairDye = 12, beard = "Full", beardDye = 12 } },
	{ id = "hh_child_1", name = "Child", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "child", barks = "hearthholm",
		look = { face = "Bright", skin = 4, brow = 1, hair = "Tousled", hairDye = 3 } },
	{ id = "hh_child_2", name = "Child", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "child", barks = "hearthholm",
		look = { face = "Bright", skin = 1, brow = 3, hair = "TwinBraids", hairDye = 8 } },
	{ id = "hh_carrier", name = "Carrier", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "labourer", barks = "hearthholm",
		look = { face = "Steady", skin = 6, brow = 2, hair = "Crew", hairDye = 2 } },
	{ id = "hh_waller", name = "Waller", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", offset = { 0, 0, 0 }, outfit = "labourer", race = "Dwarf", barks = "hearthholm",
		look = { face = "Stern", skin = 2, brow = 1, hair = "SlickBack", hairDye = 10, beard = "Smith", beardDye = 10 } },
	-- by the water, so only once the map has the wharf
	{ id = "hh_fisher", name = "Fisher", onlyWhen = FREED, role = "Hearthholm", place = "hearthholm.wharf_path", offset = { 7, 0, 3 }, outfit = "wharf", barks = "hearthholm",
		look = { face = "Weary", skin = 5, brow = 2, hair = "Crew", hairDye = 10, beard = "Boxed", beardDye = 10 } },
	{ id = "gp_pilgrim", name = "Pilgrim", role = "On the Gilded Path", place = "gilded_path.vessina_road", offset = { 8, 0, 6 }, outfit = "villager_c", barks = "gilded_path",
		look = { face = "Gentle", skin = 2, brow = 5, hair = "SlickBack", hairDye = 12 } },
	{ id = "gp_carter", name = "Carter", role = "On the Gilded Path", place = "gilded_path.waystation_fallowmere", offset = { 6, 0, -4 }, outfit = "labourer", race = "Orc", barks = "gilded_path", look = { beard = "Circle" } },
	{ id = "ws_priest", name = "Road priest", role = "Between two walks", place = "gilded_path.waystation_astorre", offset = { 6, 0, 3 }, outfit = "viatic", barks = "gilded_path",
		look = { face = "Gentle", skin = 3, brow = 1, hair = "LowTied", hairDye = 10, beard = "Full", beardDye = 10, wears = { "RoadCoin" } } },
	{ id = "ws_carter", name = "Carter", role = "On the Gilded Path", place = "gilded_path.waystation_halfway", offset = { 6, 0, 3 }, outfit = "labourer", race = "Dwarf", barks = "gilded_path",
		look = { face = "Sly", skin = 1, brow = 1, hair = "LowTied", hairDye = 6, beard = "Wild", beardDye = 6 } },
	{ id = "ws_paladin", name = "Paladin of the Wall", role = "On the way home", place = "gilded_path.waystation_last_lantern", offset = { 6, 0, 3 }, outfit = "wall_paladin", barks = "gilded_path",
		look = { face = "Weary", skin = 3, brow = 1, hair = "Crew", hairDye = 3, beard = "Stubble", beardDye = 3 } },
	{ id = "rw_mason", name = "Mason", role = "Viatic road crew", place = "gilded_path.works_sirens_end", offset = { -5, 0, 3 }, outfit = "road_crew", race = "Dwarf", barks = "road_works",
		look = { face = "Keen", skin = 2, brow = 3, hair = "Balding", hairDye = 10, beard = "OnePlait", beardDye = 10 } },
	{ id = "rw_novice", name = "Novice", role = "Six months on the road", place = "gilded_path.works_sirens_end", offset = { 5, 0, 4 }, outfit = "waystation", race = "Tiefling", barks = "road_works",
		look = { face = "Bright", skin = 1, brow = 1, hair = "Pixie", hairDye = 5, wears = { "RoadCoin" } } },
	{ id = "rw_paver", name = "Paver", role = "Viatic road crew", place = "gilded_path.works_wall_road", offset = { -5, 0, 3 }, outfit = "road_crew", race = "Orc", barks = "road_works",
		look = { face = "Weary", skin = 1, brow = 2, hair = "SweptUndercut", hairDye = 3, beard = "Stubble", beardDye = 3 } },
	{ id = "rw_coinlayer", name = "Coin layer", role = "Viatic road crew", place = "gilded_path.works_wall_road", offset = { 5, 0, 4 }, outfit = "road_crew", barks = "road_works",
		look = { face = "Steady", skin = 6, brow = 2, hair = "Crew", hairDye = 2, beard = "Boxed", beardDye = 2 } },
	-- travellers: LifeData walks them along the road; they exist only once the map marks the new crossroads
	{ id = "tr_priest", name = "Road priest", role = "Walking the road", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "viatic", race = "Aesir", barks = "gilded_path",
		look = { face = "Steady", skin = 1, brow = 2, hair = "LowBun", hairDye = 9, wears = { "RoadCoin" } } },
	{ id = "tr_pilgrim", name = "Pilgrim", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "villager_c", race = "Dwarf", barks = "gilded_path",
		look = { face = "Bright", skin = 3, brow = 1, hair = "Tousled", hairDye = 6 } },
	{ id = "tr_carter", name = "Carter", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "labourer", race = "Orc", barks = "gilded_path",
		look = { face = "Weary", skin = 2, brow = 2, hair = "SweptUndercut", hairDye = 2, beard = "Circle", beardDye = 2 } },
	{ id = "tr_trader", name = "Trader", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "gilded_path",
		look = { face = "Sly", skin = 5, brow = 1, hair = "Crew", hairDye = 2, beard = "Boxed", beardDye = 2 } },
	{ id = "wine_drover", name = "Drover", role = "With the wine from Vessina", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "labourer", race = "Dwarf", barks = "gilded_path",
		look = { face = "Steady", skin = 2, brow = 1, hair = "Balding", hairDye = 6, beard = "Full", beardDye = 6 } },
	{ id = "goods_drover", name = "Drover", role = "With goods from Astorre", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "labourer", barks = "gilded_path",
		look = { face = "Steady", skin = 4, brow = 2, hair = "SidePart", hairDye = 3, beard = "Boxed", beardDye = 3 } },
	{ id = "hay_drover", name = "Drover", role = "With hay for Brewham", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "labourer", barks = "gilded_path",
		look = { body = "Female", face = "Bright", skin = 2, brow = 3, hair = "SideBraid", hairDye = 5 } },
	{ id = "tr_singer", name = "Traveller", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "villager", race = "Tiefling", barks = "gilded_path",
		look = { face = "Bright", skin = 2, brow = 1, hair = "Pixie", hairDye = 5 } },
	{ id = "tr_elf", name = "Traveller", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "scholar", race = "WoodElf", barks = "gilded_path",
		look = { face = "Gentle", skin = 1, brow = 1, hair = "LowTied", hairDye = 3 } },
	{ id = "tr_paladin_out", name = "Paladin of the Wall", role = "Going up to the Wall", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "wall_paladin", race = "HighElf", barks = "gilded_path",
		look = { face = "Stern", skin = 2, brow = 2, hair = "LowBun", hairDye = 5 } },
	{ id = "tr_paladin_home", name = "Paladin of the Wall", role = "On the way home", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "wall_paladin", race = "Orc", barks = "gilded_path",
		look = { face = "Weary", skin = 3, brow = 2, hair = "Crew", hairDye = 2, beard = "Stubble", beardDye = 2 } },
	{ id = "tr_cleric", name = "Cleric", role = "Going up to the Wall", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "asthopholean", barks = "gilded_path",
		look = { face = "Gentle", skin = 5, brow = 1, hair = "Crew", hairDye = 2 } },
	-- Brewham, Vessina and Siren's End at work: LifeData gives them their day, so each waits for its town's marker
	{ id = "br_hopper_1", name = "Hop picker", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "villager", race = "WoodElf", barks = "brewham",
		look = { body = "Female", face = "Gentle", skin = 1, brow = 1, hair = "SideBraid", hairDye = 8 } },
	{ id = "br_hopper_2", name = "Hop picker", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "labourer", race = "Tiefling", barks = "brewham",
		look = { face = "Steady", skin = 2, brow = 2, hair = "Tousled", hairDye = 2 } },
	{ id = "br_cooper", name = "Cooper", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "labourer", race = "Dwarf", barks = "brewham",
		look = { face = "Stern", skin = 2, brow = 2, hair = "Balding", hairDye = 6, beard = "Chops", beardDye = 6 } },
	{ id = "br_market", name = "Market woman", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "brewham",
		look = { body = "Female", face = "Proud", skin = 3, brow = 2, hair = "LowBun", hairDye = 5 } },
	{ id = "br_buyer", name = "Householder", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "villager", barks = "brewham",
		look = { body = "Female", face = "Sly", skin = 5, brow = 2, hair = "CrownBraid", hairDye = 2 } },
	{ id = "br_child_1", name = "Child", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "child", barks = "brewham",
		look = { face = "Bright", skin = 2, brow = 1, hair = "Tousled", hairDye = 6 } },
	{ id = "br_child_2", name = "Child", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "child", barks = "brewham",
		look = { face = "Bright", skin = 5, brow = 1, hair = "TwinBraids", hairDye = 2 } },
	{ id = "ve_picker_1", name = "Vine worker", role = "Vessina Sangrata", place = "vessina.vineyard", needs = "vessina.vineyard", offset = { 0, 0, 0 }, outfit = "labourer", barks = "vessina",
		look = { body = "Female", face = "Bright", skin = 4, brow = 1, hair = "Pixie", hairDye = 2 } },
	{ id = "ve_picker_2", name = "Vine worker", role = "Vessina Sangrata", place = "vessina.vineyard", needs = "vessina.vineyard", offset = { 0, 0, 0 }, outfit = "labourer", race = "Orc", barks = "vessina",
		look = { face = "Gentle", skin = 1, brow = 2, hair = "Crew", hairDye = 2 } },
	{ id = "ve_cooper", name = "Cooper", role = "Vessina Sangrata", place = "vessina.vineyard", needs = "vessina.vineyard", offset = { 0, 0, 0 }, outfit = "labourer", barks = "vessina",
		look = { face = "Steady", skin = 3, brow = 2, hair = "SidePart", hairDye = 3, beard = "Boxed", beardDye = 3 } },
	{ id = "ve_yard_guard", name = "Yard guard", role = "Vessina Sangrata", place = "vessina.vineyard", needs = "vessina.vineyard", offset = { 0, 0, 0 }, outfit = "hired_blade", barks = "vessina",
		look = { face = "Stern", skin = 6, brow = 2, hair = "Crew", hairDye = 2, beard = "Boxed", beardDye = 2 } },
	{ id = "ve_seller", name = "Street seller", role = "Vessina Sangrata", place = "vessina.street", needs = "vessina.street", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "vessina",
		look = { body = "Female", face = "Sly", skin = 2, brow = 3, hair = "LowBun", hairDye = 5 } },
	{ id = "ve_dusk_1", name = "Gentleman", role = "Vessina Sangrata", place = "vessina.street", needs = "vessina.street", offset = { 0, 0, 0 }, outfit = "noble", race = "Vampire", barks = "vessina",
		look = { face = "Proud", skin = 1, brow = 2, hair = "LowTied", hairDye = 2 } },
	{ id = "ve_dusk_2", name = "Lady", role = "Vessina Sangrata", place = "vessina.street", needs = "vessina.street", offset = { 0, 0, 0 }, outfit = "noble", race = "Vampire", barks = "vessina",
		look = { body = "Female", face = "Proud", skin = 2, brow = 1, hair = "CrownBraid", hairDye = 2 } },
	{ id = "se_hauler", name = "Dockhand", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/crane", offset = { 0, 0, 0 }, outfit = "wharf", race = "Aesir", barks = "sirens_end",
		look = { face = "Steady", skin = 1, brow = 2, hair = "LowTied", hairDye = 8, beard = "Full", beardDye = 8 } },
	{ id = "se_fishwife", name = "Fish seller", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/fish_keeper", offset = { 0, 0, 0 }, outfit = "wharf", barks = "sirens_end",
		look = { body = "Female", face = "Bright", skin = 6, brow = 1, hair = "SlickBack", hairDye = 2 } },
	{ id = "se_mender", name = "Net mender", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/fish_front", offset = { 0, 0, 0 }, outfit = "wharf", barks = "sirens_end",
		look = { face = "Weary", skin = 3, brow = 5, hair = "Balding", hairDye = 12, beard = "Full", beardDye = 12 } },
	{ id = "se_shipwright", name = "Shipwright", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/slip_door", offset = { 0, 0, 0 }, outfit = "labourer", race = "Dwarf", barks = "sirens_end",
		look = { face = "Keen", skin = 1, brow = 2, hair = "SlickBack", hairDye = 10, beard = "OnePlait", beardDye = 10 } },
	{ id = "se_caller", name = "Old sailor", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/pier_end", offset = { 0, 0, 0 }, outfit = "villager_c", barks = "sirens_end",
		look = { body = "Female", face = "Stern", skin = 4, brow = 5, hair = "LowBun", hairDye = 12 } },
	{ id = "se_child_1", name = "Child", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/play_1", offset = { 0, 0, 0 }, outfit = "child", barks = "sirens_end",
		look = { face = "Bright", skin = 6, brow = 1, hair = "Crew", hairDye = 2 } },
	{ id = "se_child_2", name = "Child", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/play_2", offset = { 0, 0, 0 }, outfit = "child", barks = "sirens_end",
		look = { face = "Bright", skin = 3, brow = 1, hair = "TwinBraids", hairDye = 8 } },
	{ id = "se_bearer_1", name = "Fish carrier", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/fish_unload", offset = { 0, 0, 0 }, outfit = "wharf", barks = "sirens_end",
		look = { face = "Weary", skin = 6, brow = 5, hair = "Crew", hairDye = 12, beard = "Boxed", beardDye = 12 } },
	{ id = "se_bearer_2", name = "Fish carrier", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", offset = { 0, 0, 0 }, outfit = "wharf", barks = "sirens_end",
		look = { body = "Female", face = "Steady", skin = 5, brow = 2, hair = "SlickBack", hairDye = 2 } },
	{ id = "se_docker_1", name = "Docker", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/barrel_stack_1", offset = { 0, 0, 0 }, outfit = "labourer", barks = "sirens_end",
		look = { face = "Steady", skin = 4, brow = 2, hair = "SidePart", hairDye = 3, beard = "Boxed", beardDye = 3 } },
	{ id = "se_docker_2", name = "Docker", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/barrel_stack_2", offset = { 0, 0, 0 }, outfit = "labourer", race = "Vanir", barks = "sirens_end",
		look = { face = "Keen", skin = 2, brow = 2, hair = "LowTied", hairDye = 5 } },
	-- The fishing bay below the golden road: one family, an orange net float on a neck cord is their mark. Nobody of a quest.
	{ id = "bay_woman", name = "Fisher", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/rack_1", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "fishing_bay",
		look = { body = "Female", face = "Keen", skin = 6, brow = 1, hair = "CornrowTails", hairDye = 2 } },
	{ id = "bay_fisher", name = "Fisher", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/boat_2_side", offset = { 0, 0, 0 }, outfit = "wharf", barks = "fishing_bay",
		look = { face = "Steady", skin = 5, brow = 1, hair = "ShortLocs", hairDye = 2, beard = "Full", beardDye = 2 } },
	{ id = "bay_youth", name = "Fisher's child", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/shore_look", offset = { 0, 0, 0 }, outfit = "villager", barks = "fishing_bay",
		look = { face = "Hooded", skin = 5, brow = 2, hair = "CurlyCrop", hairDye = 3 } },
	{ id = "bay_orc", name = "Fisher", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/boat_tarring", offset = { 0, 0, 0 }, outfit = "labourer", race = "Orc", barks = "fishing_bay",
		look = { face = "Gentle", hair = "NapeTail", hairDye = 2, beard = "Stubble", beardDye = 2 } },
	{ id = "bay_mender", name = "Net mender", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/net_mender", offset = { 0, 0, 0 }, outfit = "villager_c", barks = "fishing_bay",
		look = { body = "Female", face = "Gentle", skin = 2, brow = 4, hair = "SingleBraid", hairDye = 6 } },
	{ id = "bay_elder", name = "Elder", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/door_3", offset = { 0, 0, 0 }, outfit = "villager_c", barks = "fishing_bay",
		look = { body = "Female", face = "Weary", skin = 6, brow = 5, hair = "BeadedElder", hairDye = 12 } },
	{ id = "bay_child_1", name = "Child", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/crab_1", offset = { 0, 0, 0 }, outfit = "child", barks = "fishing_bay",
		look = { face = "Bright", skin = 5, brow = 4, hair = "AfroPuffs", hairDye = 6 } },
	{ id = "bay_child_2", name = "Child", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/crab_2", offset = { 0, 0, 0 }, outfit = "child", race = "Orc", barks = "fishing_bay",
		look = { face = "Bright", hair = "Tousled", hairDye = 2 } },
	{ id = "br_drinker", name = "Drinker", role = "Brewham", place = "brewham.barley_mow", offset = { -5, 0, 2 }, outfit = "villager_b", barks = "brewham" },
	{ id = "br_maltster", name = "Maltster", role = "Brewham", place = "brewham.fenner_maltings", offset = { 5, 0, 3 }, outfit = "labourer", barks = "brewham", look = { wears = { "HopSprig" } } },
	{ id = "au_porter", name = "Porter", role = "Auramvale", place = "auramvale.river_wharves", offset = { -6, 0, 2 }, outfit = "wharf", race = "Orc", barks = "auramvale", look = { beard = "Horseshoe" } },
	{ id = "au_clerk", name = "Guild clerk", role = "Auramvale", place = "auramvale.guildhall", offset = { 6, 0, 2 }, outfit = "guild", race = "Tiefling", barks = "auramvale", look = { wears = { "RoseGlasses" } } },
	-- The coin road, in the walkable city: whoever trades there wears the Guild's band. Nobody of a quest.
	{ id = "au_bookmaker", name = "Bookmaker", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_bets", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "guild", race = "Dwarf", barks = "auramvale",
		look = { face = "Sly", skin = 1, brow = 5, hair = "LowTied", hairDye = 6, beard = "Handlebar", beardDye = 6 } },
	{ id = "au_baker", name = "Baker", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_baker", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "auramvale",
		look = { body = "Female", face = "Bright", skin = 5, brow = 1, hair = "LowBun", hairDye = 2 } },
	{ id = "au_mapmaker", name = "Mapmaker", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_mapmaker", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "scholar", race = "HighElf", barks = "auramvale",
		look = { face = "Gentle", skin = 6, brow = 2, hair = "LowTied", hairDye = 10, wears = { "Loupe" } } },
	{ id = "au_sweeper", name = "Sweeper", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/sweep", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "labourer", race = "Orc", barks = "auramvale",
		look = { face = "Gentle", skin = 1, hair = "NapeTail", hairDye = 10 } },
	{ id = "au_cask_1", name = "Carrier", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_jars_south", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "labourer", barks = "auramvale",
		look = { body = "Female", face = "Steady", skin = 2, brow = 5, hair = "SingleBraid", hairDye = 6 } },
	{ id = "au_cask_2", name = "Carrier", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_copper_south", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "labourer", barks = "auramvale",
		look = { face = "Keen", skin = 6, brow = 1, hair = "ShortLocs", hairDye = 2, beard = "Circle", beardDye = 2 } },
	{ id = "au_trader", name = "Trader", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/bazaar_back", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "villager_c", race = "WoodElf", barks = "auramvale",
		look = { face = "Hooded", skin = 5, hair = "Pixie", hairDye = 11 } },
	{ id = "au_watch_1", name = "City watch", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/road_west", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "guild", barks = "auramvale",
		look = { body = "Female", face = "Steady", skin = 2, brow = 4, hair = "SingleBraid", hairDye = 8 } },
	{ id = "au_watch_2", name = "City watch", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/fountain", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "guild", barks = "auramvale",
		look = { face = "Gentle", skin = 5, brow = 1, hair = "Crew", hairDye = 2, beard = "Boxed", beardDye = 2 } },
	{ id = "au_watch", name = "Guild watch", role = "Auramvale", place = "auramvale.guildhall", offset = { -6, 0, 5 }, outfit = "hired_blade", barks = "auramvale" },
	-- Sedgecombe: they stand together and talk, fall silent while a player is near, and carry on afterwards. No lines of their own.
	{ id = "sc_villager", name = "Villager", role = "Sedgecombe", place = "sedgecombe.green", offset = { 6, 0, 2 }, face = -117, outfit = "villager", act = "talk", hush = true,
		look = { face = "Gentle", skin = 2, brow = 4, hair = "LowBun", hairDye = 9 } },
	{ id = "sc_villager_2", name = "Villager", role = "Sedgecombe", place = "sedgecombe.green", offset = { 10, 0, 2 }, face = 117, outfit = "villager_b", act = "talk", hush = true,
		look = { face = "Gentle", skin = 5, brow = 4, hair = "Pixie", hairDye = 3 } },
	{ id = "sc_villager_3", name = "Villager", role = "Sedgecombe", place = "sedgecombe.green", offset = { 8, 0, 5.5 }, face = 0, outfit = "villager", act = "talk", hush = true,
		look = { face = "Gentle", skin = 3, brow = 4, hair = "Crew", hairDye = 6, beard = "Full", beardDye = 6 } },
	{ id = "as_market", name = "Market woman", role = "Astorre", place = "astorre.lower_square", offset = { 7, 0, 3 }, outfit = "villager_b", barks = "astorre",
		look = { face = "Proud", skin = 3, brow = 2, hair = "SlickBack", hairDye = 2 } },
	{ id = "as_terrace", name = "Householder", role = "Astorre, the terraces", place = "astorre.lower_square", offset = { -7, 0, 5 }, outfit = "labourer", race = "Dwarf", barks = "astorre",
		look = { face = "Stern", skin = 2, brow = 3, hair = "SlickBack", hairDye = 2, beard = "OnePlait", beardDye = 2 } },
	{ id = "as_student", name = "Student", role = "Astorre", place = "astorre.library", offset = { 6, 0, 3 }, outfit = "scholar", race = "Tiefling", barks = "astorre",
		look = { face = "Keen", skin = 1, brow = 1, hair = "Tousled", hairDye = 2 } },
	{ id = "ve_guard", name = "House guard", role = "Vessina Sangrata", place = "vessina.wine_gate", offset = { 6, 0, 0 }, outfit = "vessina_guard", race = "Vampire", barks = "vessina" },
	{ id = "ve_servant", name = "Servant", role = "Vessina Sangrata", place = "vessina.wine_gate", offset = { -6, 0, 2 }, outfit = "vessina_servant", barks = "vessina", look = { wears = { "DuskVeil" } } },
	{ id = "lu_guard", name = "Paladin of the Wall", role = "Lumengard", place = "lumengard.gate", offset = { 6, 0, 0 }, outfit = "wall_guard", barks = "lumengard", look = { wears = { "WallGuard" } } },
	{ id = "lu_guard_2", name = "Paladin of the Wall", role = "Lumengard", place = "lumengard.gate", offset = { -6, 0, 0 }, outfit = "wall_guard", race = "Aesir", barks = "lumengard", look = { beard = "Forked" } },
	{ id = "lu_cleric", name = "Cleric", role = "Lumengard", place = "lumengard.first_flame", offset = { 6, 0, 3 }, outfit = "asthopholean", barks = "lumengard" },
}

-- Quest objects: an invisible anchor with a prompt (the map draws the thing itself), or a rig (people to lead out).
--   node: a dialogue node in quest; doc: a document in quest, opened directly; effects: applied on use;
--   toast: an interface line shown on use; when: Condition to show it to a player; once: hidden after use.
type Object = { id: string, name: string, prompt: string, quest: string, place: string, offset: { number }?,
	node: string?, doc: string?, effects: { any }?, toast: string?, when: { [string]: any }?, once: boolean?,
	rig: { outfit: string, race: string?, look: { [string]: any }? }? }
local objects: { Object } = {
	{ id = "joes_notice", name = "Notice", prompt = "Read", quest = "sealed_keep", place = "hearthholm.tavern",
		offset = { -3, 2, 0 }, node = "notice_door" },
	{ id = "lords_desk", name = "The lord's desk", prompt = "Search", quest = "sealed_keep", place = "hearthholm.mansion.desk",
		node = "mansion_box", when = { stageAtLeast = { quest = "sealed_keep", stage = "mansion" }, marked = "hearthholm.crypt_door" } },
	{ id = "crypt_door", name = "The grave house", prompt = "Look", quest = "sealed_keep", place = "hearthholm.crypt_door",
		node = "grave_house", when = { stageIs = { quest = "sealed_keep", stage = "mansion" }, marked = "hearthholm.crypt_door" } },
	{ id = "lord_bier", name = "The lord's pyre", prompt = "Look", quest = "sealed_keep", place = "hearthholm.graveyard",
		node = "lord_bier", when = { stageIs = { quest = "sealed_keep", stage = "mansion" }, notMarked = "hearthholm.crypt_door" } },
	{ id = "side_door", name = "The side door", prompt = "Unlock", quest = "sealed_keep", place = "hearthholm.keep_side_door", offset = { 0, 2, 0 },
		node = "side_door", when = { stageIs = { quest = "sealed_keep", stage = "household" }, notFlag = "side_door_open", notMarked = "hearthholm.crypt_door" } },
	{ id = "survivor_1", name = "Old Marta", prompt = "Lead out", quest = "sealed_keep", place = "hearthholm.keep", offset = { -7, 0, 0 },
		rig = { outfit = "villager_c", look = { skin = 2 } }, effects = { { setFlag = "household_1" } }, once = true,
		toast = "Marta knows her own name. You walk her to the door.",
		when = { stageIs = { quest = "sealed_keep", stage = "household" }, marked = "hearthholm.crypt_door" } },
	{ id = "survivor_2", name = "A boy", prompt = "Lead out", quest = "sealed_keep", place = "hearthholm.keep", offset = { 0, 0, 6 },
		rig = { outfit = "child" }, effects = { { setFlag = "household_2" } }, once = true,
		toast = "He asks for his mother. That is a good sign. You walk him to the door.",
		when = { stageIs = { quest = "sealed_keep", stage = "household" }, marked = "hearthholm.crypt_door" } },
	{ id = "survivor_3", name = "A wounded guard", prompt = "Lead out", quest = "sealed_keep", place = "hearthholm.keep", offset = { 6.5, 0, -2 },
		rig = { outfit = "hired_blade" }, effects = { { setFlag = "household_3" } }, once = true,
		toast = "He is cold, and he complains about it. You help him to the door.",
		when = { stageIs = { quest = "sealed_keep", stage = "household" }, marked = "hearthholm.crypt_door" } },
	-- the same three, when they come out at the side door
	{ id = "survivor_1_out", name = "Old Marta", prompt = "Lead away", quest = "sealed_keep", place = "hearthholm.keep_side_door", offset = { -4, 0, 4 },
		rig = { outfit = "villager_c", look = { skin = 2 } }, effects = { { setFlag = "household_1" } }, once = true,
		toast = "Marta knows her own name. You send her across the green to Joe.",
		when = { stageIs = { quest = "sealed_keep", stage = "household" }, flag = "side_door_open", notMarked = "hearthholm.crypt_door" } },
	{ id = "survivor_2_out", name = "A boy", prompt = "Lead away", quest = "sealed_keep", place = "hearthholm.keep_side_door", offset = { 0, 0, 5 },
		rig = { outfit = "child" }, effects = { { setFlag = "household_2" } }, once = true,
		toast = "He asks for his mother. That is a good sign. You send him across the green to Joe.",
		when = { stageIs = { quest = "sealed_keep", stage = "household" }, flag = "side_door_open", notMarked = "hearthholm.crypt_door" } },
	{ id = "survivor_3_out", name = "A wounded guard", prompt = "Lead away", quest = "sealed_keep", place = "hearthholm.keep_side_door", offset = { 4, 0, 4 },
		rig = { outfit = "hired_blade" }, effects = { { setFlag = "household_3" } }, once = true,
		toast = "He is cold, and he complains about it. You help him to the nearest bench.",
		when = { stageIs = { quest = "sealed_keep", stage = "household" }, flag = "side_door_open", notMarked = "hearthholm.crypt_door" } },
	{ id = "waystation_song", name = "Chalked song", prompt = "Read", quest = "road_remembers", place = "gilded_path.waystation_fallowmere",
		offset = { 4, 2, -2 }, doc = "tavern_song" },
	{ id = "waystation_lesson", name = "The first lesson", prompt = "Read", quest = "road_remembers", place = "gilded_path.waystation_fallowmere",
		offset = { -4, 2, -2 }, doc = "first_lesson" },
	{ id = "works_notice", name = "Notice board", prompt = "Read", quest = "road_remembers", place = "gilded_path.works_sirens_end",
		offset = { 0, 2, -5 }, doc = "works_notice" },
	{ id = "tobin_letter", name = "Brother Tobin's letter", prompt = "Read", quest = "road_remembers", place = "gilded_path.waystation_fallowmere",
		offset = { 0, 2, -4 }, doc = "tobin_letter", when = { stageAtLeast = { quest = "road_remembers", stage = "letters" } } },
	{ id = "barley_mow_tracks", name = "Cart tracks", prompt = "Look", quest = "second_pour", place = "brewham.behind_barley_mow",
		node = "trail_barley", when = { stageIs = { quest = "second_pour", stage = "trail" } } },
	{ id = "brewham_song", name = "The Brewham song", prompt = "Read", quest = "second_pour", place = "brewham.barley_mow",
		offset = { -2, 2, -3 }, doc = "tavern_song", when = { flag = "brewham_friend" } },
	{ id = "fund_ledger", name = "Road fund ledger", prompt = "Read", quest = "second_pour", place = "brewham.barley_mow",
		offset = { 2, 1, -3 }, doc = "fund_ledger", when = { stageAtLeast = { quest = "second_pour", stage = "factor" } } },
	{ id = "fey_chalk", name = "Chalk on a door", prompt = "Look", quest = "thirty_names", place = "auramvale.fey_market",
		offset = { -6, 2, 0 }, node = "fey_signs", when = { stageAtLeast = { quest = "thirty_names", stage = "market" } } },
	{ id = "survey_card", name = "Survey card", prompt = "Read", quest = "quiet_village", place = "sedgecombe.tunnels.deep",
		offset = { -6, 0, 0 }, doc = "university_note", when = { stageAtLeast = { quest = "quiet_village", stage = "tunnels" } } },
	{ id = "toll_slip", name = "Toll slip", prompt = "Read", quest = "host_drinks_last", place = "vessina.river_scales",
		doc = "toll_slip", when = { stageAtLeast = { quest = "host_drinks_last", stage = "still" } } },
	{ id = "astorre_seam", name = "The seam", prompt = "Look", quest = "seam_not_mined", place = "astorre.seam",
		node = "seam_look", when = { stageIs = { quest = "seam_not_mined", stage = "survey" } } },
	{ id = "kairos_berth", name = "An empty berth", prompt = "Look", quest = "fog_parts", place = "auramvale.river_wharves",
		offset = { 10, 0, 6 }, node = "ferryman_berth", effects = { { startQuest = "fog_parts" } },
		when = { questDone = "eleventh_day", stageBefore = { quest = "fog_parts", stage = "fog" } } },
	{ id = "nebbiarno_door", name = "A black iron door", prompt = "Look", quest = "host_drinks_last", place = "vessina.nebbiarno_cellar",
		node = "nebbiarno_door", when = { stageIs = { quest = "host_drinks_last", stage = "chamber" } } },
}

-- Things the map puts in the world for as long as a part of the story lasts: the tag on them is their id, goneWhen = a
-- Condition; the player for whom it holds no longer sees them.
local scenery: { { id: string, goneWhen: { [string]: any } } } = {
	{ id = "HearthholmBedroll", goneWhen = FREED }, -- nobody sleeps on the green once the keep is open
	-- the lord's pyre burns from the moment this player has lit it until the village has its people back
	{ id = "HearthholmPyreFire", goneWhen = { any = { { stageBefore = { quest = "sealed_keep", stage = "household" } }, FREED } } },
}

return { places = places, spawns = spawns, extras = extras, scenery = scenery, objects = objects, peoples = peoples }
end
MODS["LoreConfig"] = function()
--!strict
-- Purpose: the server's numbers and switches of the lore systems: NPCs, talking, quests, standing (reputation), rewards.
-- Dependencies: none. Lives in ServerStorage.Lore (rewards name story turns). What the screen needs is in LoreUiConfig.
-- Public API: returns the config table. Systems read it; nothing writes it at run time.

local C = {}

-- Talking to NPCs ------------------------------------------------------------------------------------------
C.Talk = {
	PromptRange = 9, -- studs: ProximityPrompt MaxActivationDistance on an NPC or object
	Range = 14, -- studs: the server ends a talk once the player walks further than this from the speaker
	RequestGap = 0.2, -- seconds between two requests from one player (rate limit)
	TurnToFace = true, -- the NPC turns to the player who is talking to it
	Key = Enum.KeyCode.E, -- ProximityPrompt key (gamepad: ButtonX)
	MaxReplies = 4, -- design system: four replies at most
	NothingToSay = "%s has nothing to say to you now.", -- interface voice, when no node applies
}

-- NPCs in the world ------------------------------------------------------------------------------------------
C.Npc = {
	Folder = "LoreNpcs", -- Workspace folder of spawned NPCs (ModelStreamingMode Atomic per model)
	SpawnPerTick = 2, -- NPC rigs built per tick at start-up (each costs a description load)
	TickSeconds = 0.4,
	GroundRayUp = 12, -- studs above the planned spot the ground ray starts (low: the Hearthholm marker sits under the Rise's overhang)
	ExactRayUp = 2, -- the same for a place the map marks itself: under a ceiling the ray must not start above it
	GroundRayDown = 120,
	PostTag = "NpcPost", -- CollectionService tag on a hand-placed Part; attribute NpcId names the NPC it places
	RetryAnchorSeconds = 20, -- the map streams and loads late: missing anchors are tried again this often
	RetryAnchorTimes = 6,
	PostRayUp = 5.9, -- a hand-placed post lower than a person under the real ground is lifted onto it
	-- The village that stands until the new Hearthholm comes: its hill covers the Hearthholm marker, so the places get spots of
	-- their own (x, just above the ground, z). Used only while that hill (Part) is there; a marker of the place's name still wins.
	Interim = {
		Village = "Hearthholm", Part = "Rise",
		Places = {
			["hearthholm.green"] = { -3046, 209.8, 1948 },
			["hearthholm.tavern"] = { -3053, 209.3, 1981.6 },
			["hearthholm.shrine_aranyi"] = { -3027, 214, 1927 },
			["hearthholm.smithy"] = { -3103, 209.9, 1933 },
			["hearthholm.mansion"] = { -3015, 209, 1842 },
			["hearthholm.graveyard"] = { -3015, 209.1, 1825 },
			["hearthholm.carriage"] = { -3106, 209.7, 1998 },
			["hearthholm.keep_gate"] = { -2848, 243, 1917 }, -- before the boarded gate on the hill
			["hearthholm.keep_side_door"] = { -2860.5, 243, 1893 },
			["gilded_path.vessina_road"] = { -3100, 209, 1890 },
		},
		Nudge = { smith = { 0, 0, -3.2 } }, -- off his post: a pillar of the forge stands right in front of it
	},
}

-- Scenes, objects and quest foes ------------------------------------------------------------------------------
C.World = {
	CheckHz = 1, -- server checks scenes and foe triggers this often (one throttled Heartbeat; no Scheduler exists)
	SceneRadius = 18, -- default studs round a scene's place
	FoeTriggerRange = 40, -- a quest foe appears when an eligible player comes this close to its place
	FoeCreditRange = 60, -- eligible players this close when it falls share the win
	FoeDespawnSeconds = 180, -- a quest foe with no eligible player in range goes away after this long
	FoeStuckSeconds = 6, -- a foe walking in from afar that has stood still this long, nobody near, is set down at its place
	FoeStuckClear = 40, -- "nobody near": no player within this many studs of it
	FoeArrived = 8, -- this close to its place it has arrived
	CreatureLinger = 9, -- seconds a beaten creature stays, to let its sleeper go; NpcService then removes it
	-- body a blade can hit, in studs around the root (CombatServer SpawnDummy `hit`): a guess until the model is measured
	CreatureHit = {
		FieldKeeper = { radius = 1.8, below = 2.7, above = 5.2, back = 0.8 },
	},
	FoeMode = "bandit", -- CombatServer SpawnDummy mode for quest foes (attacks players who come near)
	FoeWeapon = "Sword",
}

-- Quests ------------------------------------------------------------------------------------------------------
C.Quest = {
	-- what a new character starts with: the Carriage, then Hearthholm
	Start = { { quest = "sealed_keep", stage = "carriage", play = "carriage_wake" } },
	-- startQuest ids that name a thread, not a questline: they start the listed questline (or only set the flag)
	Aliases = {
		long_road_south = { quest = "road_remembers" }, -- the main thread south runs through arcs 2, 4, 6 and 7
		viatic_novice = { flag = "viatic_novice" }, -- the novice questline is not written yet
	},
	-- giveItem ids in the quest data -> ItemData ids (LoreItems); false = the game already gives it
	ItemAliases = {
		ring_of_potential = false, -- the Ringbearer Ring is worn from creation (EquipmentData Ring1)
		key_crypt_grate = "CryptGrateKey",
		brewham_road_fund = "RoadFundChest",
		reserve_store_chit = "ReserveStoreChit",
		reservoir_component = "ReservoirComponent",
	},
	MaxFlags = 600, -- cap per character (saves stay small); oldest auto flags (talked_, scene_) go first
	TalkedFlagPrefix = "talked_", -- set when a talk with an NPC starts, for rules and greetings
	SceneFlagPrefix = "scene_", -- set when a scene has played for this character
	RuleFlagPrefix = "rule_", -- set when a one-time rule has fired
}

-- Standing (reputation) ----------------------------------------------------------------------------------------
-- Points per faction. Tier i holds from Thresholds[i]; the ladders in Factions.lua name the six tiers
-- (index 3 is neutral). A faction's start offset moves a new character to the middle of that tier.
C.Rep = {
	Thresholds = { -math.huge, -1000, -200, 300, 1200, 3000 },
	TierStart = { -1500, -600, 0, 600, 1800, 3500 },
	Min = -3000,
	Max = 5000,
	-- standing gained or lost with one faction moves its relations by these shares (one step, no chains)
	Ripple = { ally = 0.25, rival = -0.15, enemy = -0.3, owes = 0.1 },
	-- swearing to a faction (one per bloc): needed for faction missions, PvP missions included
	SwearTier = 4,
	SwearCooldownHours = 72, -- before a character may swear to another faction of the same bloc
	UnswearPenalty = 400, -- points lost with the faction one leaves
	ShowHiddenAt = 1, -- a hidden faction is listed once its points differ from the start by at least this
}

-- Face items (FaceItems ids) a faction gives once a character stands this high with it: tier = index in the faction's ladder.
C.FaceRewards = {
	brewham = { tier = 4, item = "HopSprig" },
	beleth_tribes = { tier = 4, item = "TrophyTooth" },
	babili = { tier = 4, item = "TabletBand" },
	astorre = { tier = 4, item = "ForgeGoggles" },
	ashenfell = { tier = 4, item = "BreathCloth" },
	university = { tier = 4, item = "Loupe" },
	h_levithar = { tier = 4, item = "TideChain" }, -- the house whose long routes pass Thalassys
	guild = { tier = 5, item = "MendedMask" },
	third_ring = { tier = 5, item = "PhysicianMask" },
	paladins = { tier = 5, item = "WallGuard" },
	h_sangiovessa = { tier = 5, item = "DuskVeil" },
} :: { [string]: { tier: number, item: string } }

-- Feuds: faction PvP missions between sworn rivals (Data/factions/Feuds.lua; rules LoreFeuds, credit FeudService).
-- A mark is a player sworn to an `against` faction, downed by the feud's holder off the Gilded Path.
C.Feud = {
	SameVictimMinutes = 30, -- one victim counts once in this window for the same holder (no farming a friend)
	MarksPerHour = 6, -- most marks one holder can take in an hour (per server; not saved)
	CooldownMinutes = 45, -- after a feud is finished or dropped, before the next one can be taken
	MarkStanding = 40, -- each mark also adds this much standing with the feud's faction
	BriefMax = 300, -- characters: three lines of the Dialogue panel
	Rewards = { -- on the last mark: gold, and standing with the faction that gave the feud (ripples apply)
		feud_house = { gold = 220, standing = 450 },
		feud_common = { gold = 160, standing = 400 },
		feud_inquisition = { gold = 200, standing = 450 },
		feud_cult = { gold = 140, standing = 500 },
		feud_spire = { gold = 240, standing = 420 },
		feud_auramvale = { gold = 200, standing = 420 },
	},
}

-- Rewards. Effects name a key; the sizes live here (never in the quest data).
--   gold        CraftService purse
--   items       { { id, count } } through ServerStorage.GiveItem
--   take        { { id, count } } removed if carried (a coin pressed into the road); never fails the reward
--   rep         { { faction | "bloc:<id>", amount } }
--   repIf       { { flag | notFlag, faction, amount } }: only when the flag condition holds
--   xp          { { skill, amount } } through SkillService.addXP (skills: Strength, Dexterity, Magic, Hunting)
--   completes   questline id marked done (journal)
C.Rewards = {
	sealed_keep_complete = {
		gold = 150,
		rep = { { "hearthholm", 900 }, { "inquisition", 150 } },
		xp = { { "Strength", 120 } },
		completes = "sealed_keep",
	},
	road_blessing_by_cost = {
		take = { { "PathCoin", 1 } },
		rep = { { "viaticum", 120 } },
	},
	road_remembers_complete = {
		gold = 120,
		rep = { { "viaticum", 800 } },
		repIf = { { flag = "report_shielded", faction = "viaticum", amount = 150 } },
		completes = "road_remembers",
	},
	second_pour_complete = {
		gold = 60,
		rep = { { "brewham", 900 } },
		repIf = {
			{ flag = "paid_wat_debt", faction = "h_montefalcor", amount = 200 },
			{ flag = "wat_season", faction = "h_montefalcor", amount = -150 },
		},
		completes = "second_pour",
	},
	thirty_names_complete = {
		gold = 300,
		rep = { { "guild", 600 } },
		repIf = {
			{ flag = "spared_lucan", faction = "mafia", amount = 500 },
			{ flag = "named_lucan", faction = "mafia", amount = -600 },
			{ flag = "arena_throw", faction = "mafia", amount = 300 },
			{ flag = "arena_won", faction = "guild", amount = 300 },
		},
		completes = "thirty_names",
	},
	quiet_village_complete = {
		gold = 200,
		rep = { { "university", 400 } },
		completes = "quiet_village",
	},
	host_drinks_last_complete = {
		gold = 250,
		rep = { { "h_sangiovessa", 500 } },
		repIf = {
			{ flag = "new_wave_barge", faction = "new_wave", amount = 700 },
			{ flag = "burned_still", faction = "h_aglionero", amount = 500 },
			{ flag = "lied_to_aglionero", faction = "h_aglionero", amount = -500 },
			{ flag = "opened_chamber", faction = "h_nebbiarno", amount = -700 },
			{ flag = "opened_chamber", faction = "inquisition", amount = 300 },
			{ flag = "left_chamber_shut", faction = "h_nebbiarno", amount = 300 },
		},
		completes = "host_drinks_last",
	},
	eleventh_day_complete = {
		gold = 400,
		rep = { { "inquisition", 900 }, { "paladins", 600 }, { "asthopholean", 300 }, { "hearthholm", 500 } },
		repIf = { { flag = "reported_venn", faction = "paladins", amount = -300 } },
		xp = { { "Magic", 150 } },
		completes = "eleventh_day",
	},
	seam_not_mined_complete = {
		gold = 200,
		rep = { { "astorre", 300 } },
		repIf = {
			{ flag = "seam_left", faction = "astorre", amount = 500 },
			{ flag = "seam_dug", faction = "astorre", amount = -700 },
		},
		completes = "seam_not_mined",
	},
	fog_parts_complete = {
		gold = 350,
		rep = { { "spire", 400 } },
		repIf = {
			{ flag = "reported_courier", faction = "spire", amount = 300 },
			{ flag = "warned_courier", faction = "rebellion", amount = 600 },
			{ flag = "warned_courier", faction = "spire", amount = -200 },
		},
		completes = "fog_parts",
	},
	-- smaller steps (QuestFlow rules and foes)
	kairos_ferry = { take = { { "PathCoin", 1 } } }, -- one obol, the common coin of the road
	kairos_exiled = { rep = { { "spire", -600 } } },
	refused_first_glass = { rep = { { "bloc:sangrata", -400 } } },
	green_held = { rep = { { "hearthholm", 300 } } },
	crypt_burned = { rep = { { "hearthholm", 200 }, { "inquisition", 100 } } },
	household_saved = { rep = { { "hearthholm", 100 } } },
	harl_driven_off = { rep = { { "viaticum", 150 } } },
	brannagh_beaten = { gold = 80, rep = { { "guild", 150 } } },
	convoy_held = { rep = { { "paladins", 200 } } },
	flayer_killed = { rep = { { "university", 150 } } },
}

return C
end
-- Checks the data, the saved fields, who may wear what, what hides under what, and the meshes on a body.
local storage = game:GetService("ReplicatedStorage")
local function module(name) return require(storage:FindFirstChild(name)) end
local Face, Race, Visuals, Armour, Npc, Lore = module("FaceItems"), module("RaceBodies"), module("FaceItemVisuals"), module("ArmorVisuals"), module("NpcWorld"), module("LoreConfig")
local function same(list, text) assert(table.concat(list, ",") == text, table.concat(list, ",") .. " is not " .. text) end

-- data
assert(#Face.Beards == 16 and #Face.Wears == 16)
local free = 0
for _, w in ipairs(Face.Wears) do
	assert(w.line ~= "", "no caption for " .. w.id)
	assert(w.tris <= 1600 and #w.meshes > 0 and #w.meshes <= 3, w.id)
	if w.free then free += 1 end
end
assert(free == 5)
for _, b in ipairs(Face.Beards) do assert(b.tris <= 3200 and #b.meshes > 0 and Face.InGroup[b.group], b.id) end
local given = {}
for faction, reward in pairs(Lore.FaceRewards) do
	assert(Face.WearById[reward.item] and not Face.WearById[reward.item].free and not given[reward.item], faction)
	given[reward.item] = true
end
for _, w in ipairs(Face.Wears) do assert(w.free or given[w.id], "nobody gives " .. w.id) end
for _, list in ipairs({ Npc.spawns, Npc.extras }) do
	for _, s in ipairs(list) do
		local look = s.look or {}
		assert(look.beard == nil or Face.BeardById[look.beard], s.id)
		for _, id in ipairs(look.wears or {}) do assert(Face.WearById[id], s.id .. " " .. id) end
	end
end

-- looks: a client can only bring free items, and earned ones only count from the server
local function clean(look, trusted) return Race.cleanLook("Human", look, trusted) end
same(clean({ wears = { "DuskVeil", "RoadCoin" }, earned = { "DuskVeil" } }).wears, "RoadCoin")
assert(#clean({ earned = { "DuskVeil" } }).earned == 0)
same(clean({ wears = { "DuskVeil", "RoadCoin" }, earned = { "DuskVeil", "DuskVeil", "Nope", "RoadCoin", 4 } }, true).wears, "DuskVeil,RoadCoin")
same(clean({ earned = { "DuskVeil", "DuskVeil", "Nope", "RoadCoin", 4 } }, true).earned, "DuskVeil")
for _, bad in { "NoSuch", 12, {}, true } do
	local l = clean({ beard = bad, beardDye = if bad == 12 then nil else bad, wears = bad, earned = bad }, true)
	assert(l.beard == nil and l.beardDye == 1 and #l.wears == 0 and #l.earned == 0)
end
assert(clean(nil).beard == nil and #clean(nil).wears == 0, "old saves stay as they were")
for _, dye in { 0, 21, 1.5, 0 / 0, math.huge } do assert(clean({ beardDye = dye }).beardDye == 1) end

-- one item a place; a mask takes eyes and mouth; three at most
local all = { earned = {}, wears = {} }
for _, w in ipairs(Face.Wears) do Face.earn(all, w.id) end
assert(#all.earned == 11 and Face.earn(all, "DuskVeil") == false)
local function click(id) all.wears = Face.toggle(all, id) return all.wears end
click("RoseGlasses") same(click("DuskVeil"), "RoseGlasses,DuskVeil")
same(click("PhysicianMask"), "PhysicianMask")
same(click("Loupe"), "Loupe")
same(click("Loupe"), "")
click("RoadCoin") click("TitanHook") click("GrownBand") same(click("Loupe"), "TitanHook,GrownBand,Loupe")
same(click("TabletBand"), "TitanHook,Loupe,TabletBand")
same(clean({ wears = { "RoseGlasses", "StormPatch", "RoadCoin", "GrownBand" } }).wears, "StormPatch,RoadCoin")

-- what shows
local function shows(beard, ...) return Face.shows({ beard = beard, wears = { ... } }) end
assert(shows("Boxed").beard and shows("Boxed").lip)
assert(shows("Boxed", "WallGuard").beard and not shows("Boxed", "WallGuard").lip)
assert(not shows("Boxed", "DuskVeil").beard and shows("Smith", "DuskVeil").beard)
same(shows(nil, "TitanHook", "BreathCloth").wears, "BreathCloth")

-- on a body: templates for every mesh, counts, shape over a chestpiece, hiding, no leftovers
local folder = Instance.new("Folder", storage)
folder.Name = Face.CFG.MeshFolder
local function template(name) local p = Instance.new("MeshPart", folder) p.Name = name end
for _, b in ipairs(Face.Beards) do
	for _, m in ipairs(b.meshes) do template("Beard_" .. b.id .. "_" .. m.channel) end
	for _, m in ipairs(b.plate or {}) do template("Beard_" .. b.id .. "_" .. m.channel .. "Plate") end
end
for _, w in ipairs(Face.Wears) do
	for _, m in ipairs(w.meshes) do template("Wear_" .. w.id .. "_" .. m.channel) end
end
local char = Instance.new("Model")
for _, name in { "Head", "UpperTorso", "LowerTorso" } do
	local p = Instance.new("MeshPart", char)
	p.Name, p.Size, p.CFrame = name, Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 4, 0)
end
local function names()
	local model, out = char:FindFirstChild(Face.CFG.ModelName), {}
	for _, p in ipairs(model and model:GetChildren() or {}) do table.insert(out, p.Name) end
	return table.concat(out, ",")
end
local function dress(look) Race.wearFace(char, "Human", Race.cleanLook("Human", look, true)) end
for _, b in ipairs(Face.Beards) do
	dress({ beard = b.id })
	local plain = names()
	assert(plain ~= "" and not plain:find("Plate"), b.id)
	Visuals.fit(char, true, false)
	assert((names():find("Plate") ~= nil) == (b.plate ~= nil), b.id .. " over a chestpiece")
	dress({ beard = b.id }) -- a new look keeps the shape
	assert((names():find("Plate") ~= nil) == (b.plate ~= nil))
	Visuals.fit(char, false, false)
	assert(names() == plain, b.id .. " back over a shirt")
end
dress({ beard = "Smith", wears = { "RoseGlasses", "PhysicianMask" }, earned = { "PhysicianMask" } })
assert(not names():find("Lip") and not names():find("RoseGlasses"), names())
dress({ wears = { "RoseGlasses" } })
local model = char:FindFirstChild(Face.CFG.ModelName)
local function glass() return model:FindFirstChild("Wear_RoseGlasses_Glass").Transparency end
assert(glass() == Face.CFG.GlassClear)
Visuals.fit(char, false, true)
for _, p in ipairs(model:GetChildren()) do assert(p.Transparency == 1) end
Visuals.fit(char, false, false)
assert(glass() == Face.CFG.GlassClear)

-- an open helm hides what lies on the brow and nothing else
dress({ wears = { "RoseGlasses", "GrownBand" } })
model = char:FindFirstChild(Face.CFG.ModelName)
Visuals.fit(char, false, false, true)
assert(glass() == Face.CFG.GlassClear and model:FindFirstChild("Wear_GrownBand_Matte").Transparency == 1)
Visuals.fit(char, false, false)
assert(model:FindFirstChild("Wear_GrownBand_Matte").Transparency == 0)

-- the circlet of a people goes under a brow item and comes back
local parts = Instance.new("Model", char)
parts.Name = Face.CFG.RaceParts
local circlet = Instance.new("MeshPart", parts)
circlet:SetAttribute("RaceSlot", "Circlet")
circlet.Transparency = 0
dress({ wears = { "GrownBand" } })
assert(circlet.Transparency == 1)
dress({})
assert(circlet.Transparency == 0 and names() == "")
dress({ wears = { "GrownBand" } })
char:SetAttribute(Face.CFG.HeadCoveredAttr, true)
dress({})
assert(circlet.Transparency == 1, "a circlet stays under the helm when the brow item comes off")
char:SetAttribute(Face.CFG.HeadCoveredAttr, false)

-- armour: any chestpiece lifts the beard, a hood leaves the face, a helm closes it
dress({ beard = "Wild" })
local function wear(helmet, chest) Armour.apply(char, { Helmet = helmet and { id = helmet }, Chest = chest and { id = chest } }, {}, {}) end
local function hidden() return char:FindFirstChild(Face.CFG.ModelName):GetChildren()[1].Transparency == 1 end
wear(nil, "WayfarerJerkin") assert(names():find("Plate") and not hidden())
wear("WayfarerHood", nil) assert(not names():find("Plate") and not hidden())
wear("VanguardHelm", nil) assert(hidden())
wear(nil, nil) assert(not hidden())

-- the list in the equipment menu: owned items are sent to the server, the others are not
local remote = Instance.new("RemoteEvent", storage)
remote.Name = "EquipmentRemote"
local sent = {}
rawset(remote, "FireServer", function(_, action, id) table.insert(sent, action .. " " .. id) end)
local box = Instance.new("Frame")
local panel = module("FaceItemPanel").new(box)
panel:show(clean({ wears = { "RoadCoin" } }))
panel.rows.RoadCoin.button.Activated:Fire()
panel.rows.DuskVeil.button.Activated:Fire()
settle()
same(sent, "FaceItem RoadCoin")
assert(panel.rows.RoadCoin.line.Text:find("Worn") and panel.rows.DuskVeil.line.Text:find("earned"))
panel:setVisible(false)
assert(not panel.box.Visible and not panel.button.Visible)
-- hair on the same body: an open helm swaps the high tail for the low one, and taking it off brings it back
do
	local Hair, HairData, HairCaps = module("HairVisuals"), module("HairData"), module("HairCaps")
	local dye = Color3.new(1, 1, 1)
	local meshes = Instance.new("Folder", storage)
	meshes.Name = HairData.CFG.MeshFolder
	local function mesh(name) local p = Instance.new("MeshPart", meshes) p.Name = name end
	for _, style in ipairs(HairData.Styles) do
		for _, m in ipairs(style.meshes) do mesh("Hair_" .. style.id .. "_" .. m.channel) end
		if HairCaps[style.id] and HairCaps[style.id].size then mesh("HairCap_" .. style.id) end
		if HairCaps[style.id] and type(HairCaps[style.id].deep) == "table" then mesh("HairCap_" .. style.id .. "Deep") end
	end
	local function shown()
		local out = {}
		for _, p in ipairs(char:FindFirstChild(HairData.CFG.ModelName):GetChildren()) do
			if p.Transparency == 0 then table.insert(out, p.Name) end
		end
		table.sort(out)
		return table.concat(out, " ")
	end
	Hair.wear(char, "HighTail", dye, dye)
	local whole = shown()
	assert(whole:find("Hair_HighTail_Swing"), whole)
	char:SetAttribute("ElysiumHairCap", "cap")
	for _ = 1, 2 do Hair.setHidden(char, false) end
	assert(shown() == "HairCap_LowTail Hair_LowTail_Swing Hair_LowTail_Tie", shown())
	Hair.setHidden(char, true)
	assert(shown() == "", "hidden: " .. shown())
	char:SetAttribute("ElysiumHairCap", nil)
	Hair.setHidden(char, false)
	assert(shown() == whole, shown())
	char:SetAttribute("ElysiumHairCap", "cap")
	for _, style in ipairs(HairData.Styles) do
		Hair.wear(char, style.id, dye, dye)
		assert(HairCaps[style.id] == nil or not shown():find("Hair_" .. style.id .. "_Hair"), style.id .. " shows its whole hair under a helm")
	end
	-- a helm down to the nape: long hair is tied, short hair is pressed close, a tucked-in bob is gone
	char:SetAttribute("ElysiumHairCap", "deep")
	for id, want in pairs({ BobBangs = "HairCap_BobBangsDeep", LongWaves = "HairCap_NapeTailDeep", NapeTail = "HairCap_NapeTailDeep", ChinBob = "" }) do
		Hair.wear(char, id, dye, dye)
		assert(shown():sub(1, math.max(#want, 1)) == want, id .. " under a deep helm: " .. shown())
	end
	for _, style in ipairs(HairData.Styles) do
		Hair.wear(char, style.id, dye, dye)
		local s = shown()
		assert(not s:find("HairCap_") or s:find("HairCap_%w+Deep"), style.id .. " is not pressed close under a deep helm: " .. s)
	end
	char:SetAttribute("ElysiumHairCap", nil)
	Hair.clear(char)
end
print("face item tests passed")
