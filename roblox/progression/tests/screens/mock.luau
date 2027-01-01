-- a small stand-in for the Roblox client: instances, signals, input and virtual time, enough to run the real screen code and dump what it built
local MODS, CACHE = {}, {}
local function memo(make) return setmetatable({}, { __index = function(t, k) local v = make(k) rawset(t, k, v) return v end }) end
Enum = memo(function(kind) return memo(function(name)
	if name == "FromValue" then return nil end
	return { Name = name, Kind = kind, Value = 0 }
end) end)
typeof = function(v) if type(v) == "table" then return rawget(v, "__type") or (rawget(v, "Kind") and "EnumItem") or "table" end return type(v) end
---------------------------------------------------------------- values
local function class(name, methods, ops)
	local mt = ops or {}
	mt.__index = function(t, k) local f = methods[k] if type(f) == "table" and f.get then return f.get(t) end if f == nil then error(name .. " has no " .. tostring(k), 2) end return f end
	return function(t) t.__type = name return setmetatable(t, mt) end
end
local mkUDim = class("UDim", {}, { __add = function(a, b) return UDim.new(a.Scale + b.Scale, a.Offset + b.Offset) end })
UDim = { new = function(s, o) return mkUDim({ Scale = s or 0, Offset = o or 0 }) end }
local mkUDim2 = class("UDim2", {}, {
	__add = function(a, b) return UDim2.new(a.X.Scale + b.X.Scale, a.X.Offset + b.X.Offset, a.Y.Scale + b.Y.Scale, a.Y.Offset + b.Y.Offset) end,
	__sub = function(a, b) return UDim2.new(a.X.Scale - b.X.Scale, a.X.Offset - b.X.Offset, a.Y.Scale - b.Y.Scale, a.Y.Offset - b.Y.Offset) end })
UDim2 = { new = function(a, b, c, d) if c == nil and type(a) == "table" then return mkUDim2({ X = a, Y = b }) end return mkUDim2({ X = UDim.new(a, b), Y = UDim.new(c, d) }) end,
	fromOffset = function(x, y) return UDim2.new(0, x, 0, y) end, fromScale = function(x, y) return UDim2.new(x, 0, y, 0) end }
local mkV2 = class("Vector2", {})
Vector2 = { new = function(x, y) return mkV2({ X = x or 0, Y = y or 0 }) end }
Vector2.zero = Vector2.new()
local mkV3
mkV3 = class("Vector3", { Magnitude = { get = function(v) return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end }, Unit = { get = function(v) return v / v.Magnitude end },
	Cross = function(a, b) return Vector3.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end,
	Dot = function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end, Lerp = function(a, b, t) return a + (b - a) * t end }, {
	__unm = function(a) return Vector3.new(-a.X, -a.Y, -a.Z) end,
	__add = function(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end, __sub = function(a, b) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end,
	__mul = function(a, b) if type(b) == "number" then return Vector3.new(a.X * b, a.Y * b, a.Z * b) end return Vector3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z) end,
	__div = function(a, b) return Vector3.new(a.X / b, a.Y / b, a.Z / b) end })
Vector3 = { new = function(x, y, z) return mkV3({ X = x or 0, Y = y or 0, Z = z or 0 }) end }
Vector3.zero, Vector3.zAxis, Vector3.one = Vector3.new(), Vector3.new(0, 0, 1), Vector3.new(1, 1, 1)
local mkCF
mkCF = class("CFrame", { Lerp = function(a) return a end, VectorToWorldSpace = function(_, v) return v end, RightVector = { get = function() return Vector3.new(1, 0, 0) end } }, { __add = function(a, v) return CFrame.new(a.Position + v) end })
CFrame = { new = function(p) return mkCF({ Position = p or Vector3.zero, LookVector = Vector3.new(0, 0, -1) }) end, Angles = function() return CFrame.new() end, lookAt = function(p) return CFrame.new(p) end }
local mkColor
mkColor = class("Color3", {
	Lerp = function(a, b, t) return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end,
	ToHex = function(c) return ("%02x%02x%02x"):format(math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255)) end })
Color3 = { new = function(r, g, b) return mkColor({ R = r or 0, G = g or 0, B = b or 0 }) end, fromRGB = function(r, g, b) return Color3.new(r / 255, g / 255, b / 255) end,
	fromHex = function(h) h = h:gsub("#", "") return Color3.fromRGB(tonumber(h:sub(1, 2), 16), tonumber(h:sub(3, 4), 16), tonumber(h:sub(5, 6), 16)) end }
Font = { new = function(f, w, s) return { __type = "Font", Family = f, Weight = w, Style = s } end, fromEnum = function() return Font.new("x") end }
TweenInfo = { new = function() return {} end }
RaycastParams = { new = function() return {} end }
ColorSequence, NumberSequence, NumberRange = { new = function() return {} end }, { new = function() return {} end }, { new = function() return {} end }
ColorSequenceKeypoint, NumberSequenceKeypoint = ColorSequence, NumberSequence
---------------------------------------------------------------- time
local now, queue = 0, {}
os = { clock = function() return now end, time = function() return 0 end }
local function resume(co, ...) local ok, e = coroutine.resume(co, ...) if not ok then error(tostring(e) .. "\n" .. debug.traceback(co), 0) end end
local function later(t, co, args) table.insert(queue, { at = now + t, co = co, args = args or {} }) end
task = {
	spawn = function(f, ...) local co = type(f) == "thread" and f or coroutine.create(f) resume(co, ...) return co end,
	defer = function(f, ...) later(0, coroutine.create(f), { ... }) end,
	delay = function(t, f, ...) later(t, coroutine.create(f), { ... }) end,
	wait = function(t) later(math.max(t or 0, 0.02), coroutine.running()) coroutine.yield() return t end,
}
local stepped
local function run(seconds)
	local goal = now + seconds
	while true do
		local best
		for i, q in ipairs(queue) do if q.at <= goal and (not best or q.at < queue[best].at) then best = i end end
		if not best then break end
		local q = table.remove(queue, best)
		now = math.max(now, q.at)
		if coroutine.status(q.co) == "suspended" then resume(q.co, table.unpack(q.args)) end
	end
	now = goal
	stepped:Fire(0.1)
end
---------------------------------------------------------------- signals and instances
local live = 0
local function signal()
	local s = { list = {} }
	function s:Connect(f)
		assert(type(f) == "function")
		local c = { Connected = true } self.list[c] = f live += 1
		c.Disconnect = function(me) if self.list[me] then self.list[me] = nil live -= 1 end end
		return c
	end
	function s:Once(f) local c c = self:Connect(function(...) c:Disconnect() f(...) end) return c end
	function s:Fire(...) local fs = {} for _, f in pairs(self.list) do table.insert(fs, f) end for _, f in ipairs(fs) do task.spawn(f, ...) end end
	return s
end
local GUI = "Position Size AnchorPoint AutomaticSize BackgroundColor3 BackgroundTransparency BorderSizePixel ClipsDescendants LayoutOrder Visible ZIndex Active Selectable SelectionImageObject Rotation "
local TEXT = "Text TextColor3 TextSize TextTransparency TextWrapped TextXAlignment TextYAlignment TextTruncate LineHeight FontFace RichText TextStrokeTransparency "
local PROPS = {
	SurfaceGui = "Face SizingMode CanvasSize Adornee LightInfluence Brightness MaxDistance ClipsDescendants Enabled", BillboardGui = "Size Adornee LightInfluence Brightness MaxDistance ClipsDescendants Enabled StudsOffsetWorldSpace AlwaysOnTop",
	Frame = GUI, TextLabel = GUI .. TEXT, TextButton = GUI .. TEXT .. "AutoButtonColor Modal", ImageLabel = GUI .. "Image ImageColor3 ImageTransparency ScaleType TileSize ImageRectSize ImageRectOffset",
	ScrollingFrame = GUI .. "ScrollBarThickness ScrollBarImageColor3 CanvasSize CanvasPosition AutomaticCanvasSize ScrollingDirection",
	UIListLayout = "Padding FillDirection HorizontalAlignment VerticalAlignment SortOrder", UIGridLayout = "CellPadding CellSize SortOrder",
	UIPadding = "PaddingTop PaddingBottom PaddingLeft PaddingRight", UIStroke = "Color Thickness Transparency ApplyStrokeMode", UICorner = "CornerRadius", UIScale = "Scale",
	ScreenGui = "Enabled DisplayOrder ResetOnSpawn IgnoreGuiInset ZIndexBehavior", Camera = "ViewportSize CameraType CFrame", Humanoid = "Health MaxHealth Sit DisplayDistanceType NameDisplayDistance FloorMaterial",
	Part = "Position CFrame Size Anchored CanCollide CanQuery CanTouch CastShadow Transparency Shape Material Color AssemblyLinearVelocity LocalTransparencyModifier",
}
local FIRST = { Visible = true, Enabled = true, Active = false, LayoutOrder = 0, ZIndex = 1, BackgroundTransparency = 0, AnchorPoint = Vector2.new(), Position = UDim2.new(0, 0, 0, 0), Size = UDim2.new(0, 0, 0, 0), Scale = 1, TextTransparency = 0, ImageTransparency = 0, Transparency = 0, Thickness = 1, DisplayOrder = 0, TextBounds = Vector2.new(24, 24) }
local EVENTS = { "Activated", "MouseButton1Click", "MouseEnter", "MouseLeave", "InputBegan", "InputEnded", "InputChanged", "SelectionGained", "SelectionLost", "Event", "HealthChanged", "CharacterAdded", "CharacterRemoving", "RenderStepped", "Heartbeat", "OnClientEvent", "LastInputTypeChanged" }
local isEvent, props = {}, {}
for _, e in ipairs(EVENTS) do isEvent[e] = true end
for c, list in pairs(PROPS) do props[c] = {} for p in list:gmatch("%S+") do props[c][p] = true end end
local M = {}
local Inst = { __type = "Instance" }
local function make(cls, name)
	return setmetatable({ __type = "Instance", ClassName = cls, p = { Name = name or cls }, kids = {}, sig = {}, attr = {}, changed = {}, gone = false, up = false }, Inst)
end
Inst.__index = function(t, k)
	if M[k] then return M[k] end
	if k == "Parent" then return rawget(t, "up") or nil end
	if isEvent[k] then local s = rawget(t, "sig")[k] or signal() t.sig[k] = s return s end
	local v = rawget(t, "p")[k]
	if v ~= nil then return v end
	local cls = rawget(t, "ClassName")
	if (props[cls] and props[cls][k]) or k == "TextBounds" then if cls == "TextButton" and k == "Active" then return true end return FIRST[k] end
	if k == "AbsoluteSize" then return VIEW end
	for _, c in ipairs(t.kids) do if c.p.Name == k then return c end end
	error(("%s '%s' has no %s"):format(cls, t.p.Name, tostring(k)), 2)
end
Inst.__newindex = function(t, k, v)
	if k == "Parent" then
		assert(not t.gone or v == nil, "parent of a destroyed " .. t.p.Name)
		if t.up then table.remove(t.up.kids, table.find(t.up.kids, t)) end
		rawset(t, "up", v or false)
		if v then table.insert(v.kids, t) end
		return
	end
	if k ~= "Name" and props[t.ClassName] and not props[t.ClassName][k] then error(("%s has no property %s"):format(t.ClassName, k), 2) end
	if t.p[k] ~= v then t.p[k] = v if t.changed[k] then t.changed[k]:Fire() end end
end
function M:Destroy() self.Parent = nil rawset(self, "gone", true) for _, s in pairs(self.sig) do for c in pairs(s.list) do c:Disconnect() end end for _, s in pairs(self.changed) do for c in pairs(s.list) do c:Disconnect() end end for _, k in ipairs(table.clone(self.kids)) do k:Destroy() end end
function M:GetChildren() return table.clone(self.kids) end
function M:GetDescendants() local out = {} local function go(x) for _, k in ipairs(x.kids) do table.insert(out, k) go(k) end end go(self) return out end
function M:FindFirstChild(n) for _, c in ipairs(self.kids) do if c.p.Name == n then return c end end return nil end
function M:WaitForChild(n) return self:FindFirstChild(n) or error("nothing called " .. n .. " in " .. self.p.Name, 2) end
function M:FindFirstChildOfClass(n) for _, c in ipairs(self.kids) do if c.ClassName == n then return c end end return nil end
function M:ClearAllChildren() for _, k in ipairs(self:GetChildren()) do k:Destroy() end end
function M:IsA(n) local c = self.ClassName return c == n or (n == "BasePart" and c == "Part") or (n == "GuiObject" and PROPS[c] ~= nil and PROPS[c]:sub(1, 20) == GUI:sub(1, 20)) end
function M:IsDescendantOf() return true end
function M:GetAttribute(n) return self.attr[n] end
function M:SetAttribute(n, v) self.attr[n] = v local s = self.changed["@" .. n] if s then s:Fire() end end
function M:GetAttributeChangedSignal(n) self.changed["@" .. n] = self.changed["@" .. n] or signal() return self.changed["@" .. n] end
function M:GetPropertyChangedSignal(n) self.changed[n] = self.changed[n] or signal() return self.changed[n] end
function M:Fire(...) self.Event:Fire(...) end
Instance = { new = function(cls) return make(cls) end }
---------------------------------------------------------------- services
local PlayerGui, Workspace = make("PlayerGui"), make("Workspace")
local Camera = make("Camera") Camera.ViewportSize = VIEW Camera.CameraType = Enum.CameraType.Custom Camera.CFrame = CFrame.new() Camera.Parent = Workspace
rawset(Workspace, "CurrentCamera", Camera) rawset(Workspace, "Raycast", function() return nil end)
workspace = Workspace
local Player = make("Player", "Kai") PlayerGui.Parent = Player
rawset(Player, "CharacterAdded", signal()) rawset(Player, "CharacterRemoving", signal())
local Char = make("Model", "Kai") local Hum = make("Humanoid") Hum.Health, Hum.MaxHealth = 81, 100 Hum.Parent = Char
local Root = make("Part", "HumanoidRootPart") Root.Position = Vector3.zero Root.CFrame = CFrame.new() Root.Parent = Char
rawset(Player, "Character", Char)
stepped = signal()
local UIS = make("UserInputService")
for k, v in pairs({ TouchEnabled = PHONE, MouseEnabled = not PHONE, GamepadEnabled = false }) do UIS.p[k] = v end
rawset(UIS, "GetLastInputType", function() return PHONE and Enum.UserInputType.Touch or Enum.UserInputType.Keyboard end)
rawset(UIS, "GetFocusedTextBox", function() return nil end)
rawset(UIS, "GetStringForKeyCode", function(_, k) return k.Name end)
local Gui = make("GuiService") rawset(Gui, "SelectedObject", nil)
local RS, SSS = {}, {}
local function folder(self, n) return self[n] or (MODS[n] and { __mod = n }) or nil end
local modFolder = { WaitForChild = function(_, m) assert(MODS[m], "no module " .. m) return { __mod = m } end, FindFirstChild = function(_, m) return MODS[m] and { __mod = m } or nil end }
RS.WaitForChild = function(_, n) return (n == "Progression" or n == "Skills") and modFolder or folder(RS, n) or error("nothing called " .. n) end
RS.FindFirstChild = function(_, n) return folder(RS, n) end
SSS.WaitForChild = function(_, n) return { __mod = n } end
local bound = {}
local SERVICES = {
	ContextActionService = { BindActionAtPriority = function(_, n, f, _, _, ...) bound[n] = { f = f, keys = { ... } } end, UnbindAction = function(_, n) bound[n] = nil end },
	Players = { LocalPlayer = Player, PlayerRemoving = signal(), GetPlayers = function() return { Player } end }, ReplicatedStorage = RS, ServerScriptService = SSS,
	TweenService = { Create = function(_, inst, _, goal) return { Completed = signal(), Play = function() for k, v in pairs(goal) do inst[k] = v end end } end },
	RunService = { RenderStepped = stepped, Heartbeat = stepped }, UserInputService = UIS, GuiService = Gui, CollectionService = { GetTagged = function() return {} end },
}
game = { GetService = function(_, n) return SERVICES[n] or error("no service " .. n) end }
Random = { new = function() local s = 7 return { NextNumber = function() s = s * 48271 % 2147483647 return s / 2147483647 end } end }
-- a module's own script: its folder, and attributes
local function ownScript(n)
	local keep = make("Folder", n)
	return { Name = n, Parent = setmetatable({ Parent = { FindFirstChild = function() return nil end } }, { __index = modFolder }),
		GetAttribute = function(_, k) return keep:GetAttribute(k) end, SetAttribute = function(_, k, v) keep:SetAttribute(k, v) end, GetAttributeChangedSignal = function(_, k) return keep:GetAttributeChangedSignal(k) end }
end
function require(x)
	local n = x.__mod
	if CACHE[n] == nil then CACHE[n] = MODS[n](ownScript(n)) end
	return CACHE[n]
end
---------------------------------------------------------------- what was built, as JSON
local function js(v)
	local t = type(v)
	if t == "string" then return '"' .. v:gsub('[%c"\\]', function(c) return ("\\u%04x"):format(c:byte()) end) .. '"' end
	if t == "number" or t == "boolean" then return tostring(v) end
	local k = typeof(v)
	if k == "UDim" then return ("[%g,%g]"):format(v.Scale, v.Offset) end
	if k == "UDim2" then return ("[%g,%g,%g,%g]"):format(v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset) end
	if k == "Vector2" then return ("[%g,%g]"):format(v.X, v.Y) end
	if k == "Color3" then return '"#' .. v:ToHex() .. '"' end
	if k == "EnumItem" then return '"' .. v.Name .. '"' end
	if k == "Font" then return js((v.Family:match("([%w]+)%.json") or "x") .. " " .. v.Weight.Name .. " " .. v.Style.Name) end
	return "null"
end
local function dump(x)
	local parts, kids = {}, {}
	for k, v in pairs(x.p) do table.insert(parts, js(k) .. ":" .. js(v)) end
	for _, c in ipairs(x.kids) do if c.ClassName ~= "BillboardGui" then table.insert(kids, dump(c)) end end -- marks in the world have no place on a flat picture
	return ('{"c":"%s","p":{%s},"k":[%s]}'):format(x.ClassName, table.concat(parts, ","), table.concat(kids, ","))
end
local function shot(name, settle)
	run(settle or 1)
	local out = {}
	for _, g in ipairs(PlayerGui.kids) do if g.ClassName == "ScreenGui" and g.Enabled then table.insert(out, dump(g)) end end
	print(("SHOT\t%s\t%g\t%g\t[%s]"):format(name, VIEW.X, VIEW.Y, table.concat(out, ",")))
end
local function find(name, from)
	for _, d in ipairs((from or PlayerGui):GetDescendants()) do if d.p.Name == name and (d.ClassName == "TextButton") then return d end end
	error("no button " .. name)
end
local function labelled(words)
	for _, d in ipairs(PlayerGui:GetDescendants()) do
		if (d.ClassName == "TextLabel" or d.ClassName == "TextButton") and d.p.Text and d.p.Text:upper() == words:upper() then return d.ClassName == "TextButton" and d or d.up end
	end
	error("no button that says " .. words)
end
local function press(b) assert(b.Active ~= false, "asleep: " .. b.p.Name) b.Activated:Fire() run(0.3) end
local function key(name)
	local input, sunk = { KeyCode = Enum.KeyCode[name], UserInputType = name:find("Button") and Enum.UserInputType.Gamepad1 or Enum.UserInputType.Keyboard }, false
	for n, b in pairs(table.clone(bound)) do if table.find(b.keys, input.KeyCode) then sunk = b.f(n, Enum.UserInputState.Begin, input) == Enum.ContextActionResult.Sink end end
	UIS.InputBegan:Fire(input, sunk) run(0.3)
	return sunk
end
