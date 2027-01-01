-- the real BodyClient: the keys, the warning before a fear, the veils
local function expect(name, ok) if not ok then print("FAIL " .. name) end end
local pushed = signal()
RS.CardRemote = { OnClientEvent = pushed, IsA = function() return true end }
local local_ = { busy = false }
MODS.Parkour = function() return { Local = local_, fastEnough = function() return FAST == true end } end
SERVICES.Lighting = make("Lighting") SERVICES.Lighting.ClockTime = 12
rawset(UIS, "IsGamepadButtonDown", function() return TRIGGER == true end)
local steps = {}
rawset(SERVICES.RunService, "BindToRenderStep", function(_, n, _, f) steps[n] = f end)
Enum.RenderPriority = { Input = { Value = 100 }, Camera = { Value = 200 } }
rawset(UIS, "JumpRequest", signal()) rawset(Char, "ChildAdded", signal()) rawset(Player, "CharacterAdded", signal())
SERVICES.CollectionService = { GetTagged = function() return {} end, GetInstanceAddedSignal = function() return signal() end } rawset(SERVICES.ContextActionService, "UnbindAction", function() end)
rawset(SERVICES.ContextActionService, "SetTitle", function() end)
rawset(Camera, "CFrame", CFrame.new(Vector3.new(0, 5, 10)))
props.Humanoid.MoveDirection, props.Humanoid.FloorMaterial, props.Humanoid.SeatPart = true, true, true
props.ColorCorrectionEffect = { Brightness = true, Contrast = true }
Root.AssemblyLinearVelocity, Root.Position = Vector3.zero, Vector3.new(0, 3, 0)
Hum.FloorMaterial, Hum.MoveDirection = Enum.Material.Grass, Vector3.zero
local asked, answer = {}, { true }
RS.SkillRemote = { InvokeServer = function(_, action, a) table.insert(asked, action .. " " .. a.want) return table.unpack(answer) end }
MODS.BodyClient({ Parent = make("Folder"), Name = "BodyClient" })
run(0.2)
shot("body-none")
pushed:Fire("Dread", { time = 4 }) run(0.5) shot("body-warning") run(5)
pushed:Fire("Firm", {}) run(2)
pushed:Fire("Blind", { kind = "Bright", time = 4 }) run(0.1) shot("body-dazzled") run(6)
pushed:Fire("Blind", { kind = "Dark", time = 4 }) run(0.1) shot("body-darkened") run(6)
shot("body-gone")
-- the keys
local function key(name, state) return bound[name].f(name, Enum.UserInputState[state]) end
local function tap(name, hold) key(name, "Begin") run(hold or 0.1) key(name, "End") run(0.4) end
local function lastAsked() return asked[#asked] end
tap("BodyLow") expect("a tap crouches", lastAsked() == "stance crouch" and #asked == 1)
Char:SetAttribute("Stance", "crouch") tap("BodyLow") expect("a tap stands up", lastAsked() == "stance stand")
Char:SetAttribute("Stance", nil) tap("BodyLow", 0.5) expect("holding sits down, once", lastAsked() == "stance sit" and #asked == 3)
Char:SetAttribute("Stance", "sit") tap("BodyLow", 1) expect("held while sitting: a fire", lastAsked() == "stance camp") tap("BodyLow", 0.5) expect("half held: you stand up", lastAsked() == "stance stand") asked = { 1, 2, 3 } Char:SetAttribute("Stance", nil)
FAST = true tap("BodyLow") expect("running: the key is the slide's", #asked == 3) FAST = false
local_.busy = true tap("BodyLow") expect("not while another move runs", #asked == 3) local_.busy = false
Hum.FloorMaterial = Enum.Material.Air tap("BodyLow") expect("not in the air", #asked == 3) Hum.FloorMaterial = Enum.Material.Grass
tap("BodyLowPad") expect("the pad asks for the trigger", #asked == 3) TRIGGER = true expect("with it the press is taken", key("BodyLowPad", "Begin") == Enum.ContextActionResult.Sink) key("BodyLowPad", "End") run(0.4) expect("and crouches", #asked == 4) TRIGGER = false
expect("the key itself is left to others", key("BodyLow", "Begin") == Enum.ContextActionResult.Pass) key("BodyLow", "End") run(0.4)
Char:SetAttribute("Stance", "sit") Hum.MoveDirection = Vector3.new(0, 0, 1) for _ = 1, 30 do steps.ElysiumBodyCamera(1 / 60) end run(0.1) expect("a step gets you up", lastAsked() == "stance stand") expect("the camera went down", Camera.CFrame.Position.Y < 4)
Hum.MoveDirection = Vector3.zero Char:SetAttribute("Stance", nil)
local went rawset(Hum, "Move", function(_, d) went = d end) Char:SetAttribute("Afraid", "run") pushed:Fire("Flee", { from = Vector3.new(0, 3, -10), time = 1 }) steps.ElysiumBodyFlee() expect("fear moves you away", went and went.Z > 0.9) run(2) went = nil steps.ElysiumBodyFlee() expect("and lets you go", went == nil)
Player:SetAttribute("CardNightEyes", true) Player:SetAttribute("InCave", "x") run(2) local eye = SERVICES.Lighting:FindFirstChild("NightEyes") expect("the dark is lighter", eye and eye.Brightness > 0.05) Player:SetAttribute("InCave", nil) run(2) expect("outside by day it is not", eye and math.abs(eye.Brightness) < 0.01)
-- the rows of the F2 menu, with stand-in building blocks
do
	local M, B = require({ __mod = "ProgressionAdmin" }), require({ __mod = "BodyConfig" })
	local sent, rows, boxes, hang = {}, {}, {}, make("Frame")
	rawset(SERVICES, "RunService", SERVICES.RunService)
	local function row(_, title, _, note, buttons) local r = make("Frame", title) rows[title] = { r = r, buttons = buttons, note = note } return r end
	local function textBox(r, _, _, text) local b = make("TextLabel", "Box") b.Text = text rawset(b, "IsFocused", function() return false end) rawset(b, "FocusLost", signal()) boxes[r.p.Name] = b return b end
	M.build({ player = Player, list = hang, row = row, textBox = textBox, label = function() end, heading = function() end, call = function(_, _, a) table.insert(sent, a) if a.op == "tune" then B.tune(a.a.id, a.a.level) end end })
	for _, t in ipairs(B.Tune) do if t.switch then rows[t.name].buttons[2].onClick() expect(t.id .. " off", B.value(t.id) == 0) rows[t.name].buttons[1].onClick() expect(t.id .. " on", B.value(t.id) == 1) continue end expect("a row for " .. t.id, rows[t.name] and boxes[t.name].Text == ("%g"):format(t.least <= B.value(t.id) and B.value(t.id) or -1)) end
	rows.Running.buttons[2].onClick() expect("one step more", B.value("Run") == 2.5) rows.Running.buttons[3].onClick() expect("as built", B.value("Run") == 2)
	boxes.Running.Text = "7" boxes.Running.FocusLost:Fire() expect("typed", B.value("Run") == 7) rows.Running.buttons[3].onClick()
	for _, n in ipairs({ 1, 2, 3, 4, 5 }) do rows.Body.buttons[n].onClick() end expect("the row Body asks", sent[#sent].op == "body" and sent[#sent].a.how == "fall")
end
