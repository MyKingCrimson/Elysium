--!strict
-- Purpose: cooking: the window with the dishes and your bag, and the turning of the pot over the fire: a ring closes round the real pot, press as it meets the rim.
-- Dependencies: CookService (SkillRemote "cook"; CardRemote "Cooked", "Ate"), CookConfig, CookScene (ladle, hiss, camera), ElysiumUI, ItemData; BodyClient opens the window through _G.CookUI (hold the crouch key while you sit by a fire).
-- Public API: _G.CookUI.near() -> boolean, _G.CookUI.open().

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer :: Player
local K = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("CookConfig")) :: any
local SCENE = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("CookScene")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData")) :: any
local skills = ReplicatedStorage:WaitForChild("SkillRemote") :: RemoteFunction
local remote = ReplicatedStorage:WaitForChild("CardRemote") :: RemoteEvent
local Col = UI.Color
local U, off, V2 = UDim2.new, UDim2.fromOffset, Vector2.new
local CUT, CENTRE = Enum.TextTruncate.AtEnd, Enum.TextXAlignment.Center

local CFG = { Window = { 480, 800 }, Order = 30, Line = 64, Icon = 60, Ahead = 2, Missing = 6, Button = { 86, 44 }, Touch = { 102, 62 }, Pot = 260, Phone = 1.22, Words = 1.45, Wide = 2, Dot = 18, Shown = 4.5, Late = 4 } -- Pot: the rim at 1080p; Phone: how much larger it is there, Words: the plate under it once more
type Dict = { [string]: any }

local function itemName(id: string): string
	local def = ITEMS.Items and ITEMS.Items[id]
	return def and def.name or id
end
local function near(): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camps = workspace:FindFirstChild("Camps")
	if not root or not camps then return false end
	for _, m in ipairs(camps:GetChildren()) do
		if m:IsA("Model") and m.Name == "Campfire" and (m:GetPivot().Position - root.Position).Magnitude <= K.Near then return true end
	end
	return false
end
-- on a phone the 1080p design is drawn at half size: what a finger has to hit gets its size back
local function finger(screen: any): number
	local scale = screen:FindFirstChildOfClass("UIScale")
	return UI.isTouch() and math.clamp(1 / (scale and scale.Scale or 1), 1, 2) or 1
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local root, gui = UI.screen("ElysiumCook", CFG.Order)
gui.Enabled = false
local window = UI.panel({ Name = "Cook", Size = off(CFG.Window[1], CFG.Window[2]), Visible = false, Parent = root })
local dock = UI.dock(window, "right", CFG.Window[1], CFG.Window[2])
UI.padding(window, 18, 22)
UI.text("WindowTitle", "Cooking", { Size = U(1, -100, 0, 28), Parent = window })
local notice = UI.text("Small", "", { Name = "Notice", Position = off(0, 32), Size = U(1, -100, 0, 18), TextTruncate = CUT, Parent = window })
local windowScale = UI.new("UIScale", { Parent = window })
local open = false
local state: Dict? = nil
local asking = false
local setOpen: (boolean) -> ()
local render: () -> ()
local begin: (Dict) -> ()
local close = UI.button("Close", function() setOpen(false) end, { AnchorPoint = V2(1, 0), Position = U(1, 0, 0, -6), Size = off(88, 44), Parent = window })
local page = UI.new("ScrollingFrame", {
	Name = "Page", BackgroundTransparency = 1, BorderSizePixel = 0, Position = off(0, 58), Size = U(1, 0, 1, -58), CanvasSize = U(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = Col.Rule, Parent = window,
})
UI.list(page, 6)
UI.new("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 2), Parent = page }) -- room for the edges

local function fit()
	local s = finger(root)
	local cam = workspace.CurrentCamera
	local own = root:FindFirstChildOfClass("UIScale")
	local high = (cam and cam.ViewportSize.Y or 1080) / (own and own.Scale or 1) / s
	windowScale.Scale = s
	window.Size = off(CFG.Window[1], math.min(CFG.Window[2], high - 2 * UI.Size.HudMargin / s))
end
local said = 0
local function minutes(seconds: number): string
	local n = math.max(1, math.floor(seconds / 60 + 0.5))
	return UI.isTouch() and n .. " min" or n == 1 and "1 minute" or n .. " minutes"
end
-- the line under the title: your level, and the meal you have in you
local function rest(): string
	if not state then return "" end
	local out = { ("Level %d"):format(state.level) }
	for _, m in ipairs(state.meals) do table.insert(out, ("%s, %s"):format(itemName(m.id), minutes(m.left))) end
	return table.concat(out, "  ·  ")
end
local function say(words: string, bad: boolean?)
	if not open then return UI.toast("Cooking", words, nil, bad and "warn" or nil, 4) end
	said += 1
	local this = said
	notice.Text, notice.TextColor3 = words, bad and Col.Alarm or Col.Ink
	task.delay(5, function() if said == this then notice.Text, notice.TextColor3 = rest(), Col.InkSoft end end)
end
local function ask(op: string, more: Dict?)
	if asking then return end
	asking = true
	local a: Dict = { op = op }
	for k, v in pairs(more or {}) do a[k] = v end
	task.spawn(function()
		local sent, ok, words, now = pcall(function(): (any, any, any) return skills:InvokeServer("cook", a) end)
		asking = false
		if not sent then return end
		if now then
			state = now
			if open then
				if notice.Text == "" or op == "look" then notice.Text, notice.TextColor3 = rest(), Col.InkSoft end
				render()
			end
		end
		if words then say(words, not ok) end
		if ok and op == "start" and now and now.pot then begin(now.pot) end
	end)
end

local order = 0
local function nextO(): number order += 1 return order end
local function heading(words: string) UI.text("Eyebrow", words, { Size = U(1, -8, 0, 26), TextYAlignment = Enum.TextYAlignment.Bottom, LayoutOrder = nextO(), Parent = page }) end
local function prose(words: string) UI.text("Small", words, { Size = U(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, LayoutOrder = nextO(), Parent = page }) end
type Act = { text: string, run: () -> (), primary: boolean? }
-- one dish: its picture, its name, one or two words under it, and what you can do
local function line(id: string, name: string, first: string, second: string?, acts: { Act }, missing: boolean?)
	local b = UI.isTouch() and CFG.Touch or CFG.Button
	local step = b[1] + 6
	local f = UI.panel({ Size = U(1, -8, 0, second and CFG.Line + 16 or math.max(CFG.Line, b[2] + 8)), LayoutOrder = nextO(), Parent = page }, { raised = true })
	local well = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = V2(0, 0.5), Position = U(0, 8, 0.5, 0), Size = off(CFG.Icon, CFG.Icon), Parent = f })
	local def = ITEMS.Items and ITEMS.Items[id]
	if def then UI.itemIcon(def, well) end
	local wide = -(CFG.Icon + 24 + #acts * step)
	local x = CFG.Icon + 18
	local tint = missing and Col.InkSoft or nil
	UI.text("CardTitle", name, { Position = off(x, 9), Size = U(1, wide, 0, 20), TextTruncate = CUT, TextColor3 = tint or Col.Ink, Parent = f })
	UI.text("Small", first, { Position = off(x, 32), Size = U(1, wide, 0, 16), TextTruncate = CUT, TextColor3 = missing and Col.Alarm or Col.InkSoft, Parent = f })
	if second then UI.text("Small", second, { Position = off(x, 50), Size = U(1, wide, 0, 16), TextTruncate = CUT, Parent = f }) end
	for i, a in ipairs(acts) do
		UI.button(a.text, a.run, { AnchorPoint = V2(1, 0.5), Position = U(1, -6 - (#acts - i) * step, 0.5, 0), Size = off(b[1], b[2]), Parent = f }, a.primary and "primary" or nil)
	end
end
-- what a dish needs, in words; how often there is enough for it; and what is missing
local function needs(s: Dict, d: any): (string, number, string)
	local parts, often, lacks = {}, math.huge, {}
	for _, n in ipairs(K.needs(d, 1, { onePot = s.onePot })) do
		local short = n[2] - (s.have[n[1]] or 0)
		table.insert(parts, ("%d %s"):format(n[2], itemName(n[1])))
		if short > 0 then table.insert(lacks, ("%d %s"):format(short, itemName(n[1]))) end
		often = math.min(often, math.floor((s.have[n[1]] or 0) / n[2]))
	end
	local way = K.Ways[d.way]
	if way.flowers then
		local id = s.flowers[d.way == "broth" and "stew" or d.way]
		local words = ("%d %s"):format(way.flowers, id and itemName(id) or way.rare and "rare bloom" or (way.flowers == 1 and "flower" or "flowers"))
		table.insert(parts, words)
		if not id then
			often = 0
			table.insert(lacks, words)
		end
	end
	return table.concat(parts, ", "), often, table.concat(lacks, ", ")
end
function render()
	if not open then return end
	for _, x in ipairs(page:GetChildren()) do if x:IsA("GuiObject") then x:Destroy() end end
	order = 0
	local s = state
	if not s then return end
	if s.kept then
		heading("Still in the pot")
		line(s.kept.id, itemName(s.kept.id), ("%d did not fit in your bag"):format(s.kept.n), nil, { { text = "Take", run = function() ask("take") end, primary = true } })
	end
	local ready, short, later = {}, {}, {}
	for _, d in ipairs(K.List) do
		local words, often, lacks = needs(s, d)
		table.insert(d.level > s.level and later or often > 0 and ready or short, { d = d, words = words, often = often, lacks = lacks })
	end
	heading(#ready > 0 and "You can cook" or "Nothing to cook yet")
	if #ready == 0 then prose("Hunters bring meat and bones, flowers grow in every region. Both are sold at the market.") end
	for i = #ready, 1, -1 do -- the best you can make stands first
		local r = ready[i]
		local d = r.d
		local times = d.way == "roast" and math.min(s.most, r.often) or 1
		local n = d.makes * times
		line(d.id, n > 1 and ("%s x%d"):format(d.name, n) or d.name, r.words .. (times > 1 and (" each") or ""), ("%s, %s"):format(K.tell(d.bonus, true), minutes(d.time)), {
			{ text = "Cook", run = function() ask("start", { id = d.id, times = times }) end, primary = i == #ready },
		})
	end
	if #s.bag > 0 then
		heading("In your bag")
		for _, b in ipairs(s.bag) do
			local d = K.Dishes[b.id]
			line(b.id, ("%s x%d"):format(d.name, b.n), K.tell(d.bonus, true), nil, {
				{ text = "Share", run = function() ask("share", { id = b.id }) end }, { text = "Eat", run = function() ask("eat", { id = b.id }) say("You start to eat.") end },
			})
		end
		prose("Share hands one to everybody of your group who sits by this fire.")
	end
	if #short > 0 then heading("You know how, but something is missing") end
	for i = #short, math.max(1, #short - CFG.Missing + 1), -1 do
		local d = short[i].d
		line(d.id, d.name, "Missing: " .. short[i].lacks, ("%s, %s"):format(K.tell(d.bonus, true), minutes(d.time)), {}, true)
	end
	if #later > 0 then heading("Later") end
	for i = 1, math.min(CFG.Ahead, #later) do
		local d = later[i].d
		line(d.id, d.name, ("At level %d"):format(d.level), ("%s, %s"):format(K.tell(d.bonus, true), minutes(d.time)), {})
	end
	if UI.isGamepad() then UI.select(close) end
end
function setOpen(on: boolean)
	if on == open or on and (player:GetAttribute("CharacterName") == nil or UI.anyOverlay("Cook")) then return end
	open = on
	UI.setOverlay("Cook", on)
	if on then
		gui.Enabled = true
		fit()
		state = nil
		notice.Text = ""
		render()
		dock.show()
		ask("look")
	else
		dock.hide()
		if UI.isGamepad() then UI.clearSelection() end
		task.delay(UI.dur(UI.Motion.Panel) + 0.05, function() if not open then gui.Enabled = false end end)
	end
end
game:GetService("UserInputService").InputBegan:Connect(function(input)
	if open and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then setOpen(false) end
end)
player:GetAttributeChangedSignal("CharacterName"):Connect(function() if player:GetAttribute("CharacterName") == nil then setOpen(false) end end)

---------------------------------------------------------------------------
-- The pot: it hangs over the fire in the world. On the screen only a rim round it, a ring that closes, and a dot for every turn
---------------------------------------------------------------------------
local hud, hudGui = UI.screen("CookHUD", CFG.Order - 1)
hudGui.Enabled = false
local board = UI.new("Frame", { Name = "Pot", BackgroundTransparency = 1, AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = off(CFG.Pot, CFG.Pot), Visible = false, ZIndex = 2, Parent = hud })
local boardScale = UI.new("UIScale", { Parent = board })
-- anywhere on the screen counts, also where the phone has its own buttons
local anywhere = UI.new("TextButton", { Name = "Anywhere", BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Selectable = false, Size = UDim2.fromScale(1, 1), Visible = false, Parent = hud })
local function round(size: number, props: Dict): any
	props.AnchorPoint, props.Position, props.Size, props.BorderSizePixel, props.BackgroundTransparency, props.Parent = V2(0.5, 0.5), UDim2.fromScale(0.5, 0.5), off(size, size), 0, 1, board
	local f = UI.new("Frame", props)
	UI.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f })
	return f
end
local glow = UI.stroke(round(CFG.Pot, { Name = "Glow" }), Col.Ink, 16) -- lights up as the two meet
glow.Transparency = 1
local rim = UI.stroke(round(CFG.Pot, { Name = "Rim" }), Col.Ink, 4)
local ring = round(CFG.Pot, { Name = "Ring", Visible = false })
local ringLine = UI.stroke(ring, Col.Wine, 7)
-- under the rim: the turns, the dish, what the last turn was
local foot = UI.new("Frame", { Name = "Foot", BackgroundTransparency = 1, AnchorPoint = V2(0.5, 0), Position = U(0.5, 0, 1, 16), Size = off(300, 94), Parent = board })
local footScale = UI.new("UIScale", { Parent = foot })
UI.panel({ Name = "Plate", Size = UDim2.fromScale(1, 1), Parent = foot }, { plate = true })
local dots = UI.new("Frame", { Name = "Turns", BackgroundTransparency = 1, Position = off(0, 8), Size = U(1, 0, 0, 26), Parent = foot })
local name = UI.text("CardTitle", "", { Name = "Name", Position = off(0, 38), Size = U(1, 0, 0, 22), TextXAlignment = CENTRE, Parent = foot })
local word = UI.text("Body", "", { Name = "Word", Position = off(0, 62), Size = U(1, 0, 0, 22), TextXAlignment = CENTRE, Parent = foot })
UI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = dots })

local buzzer: any = nil
local function buzz()
	if not buzzer then
		local made, h = pcall(function() return Instance.new("HapticEffect" :: any) :: any end)
		if not made then return end
		buzzer = h
		h.Type = (Enum :: any).HapticEffectType.UIClick
		h.Parent = workspace
	end
	pcall(function() buzzer:Play() end)
end

local KEYS = "CookTurn"
local pot: Dict? = nil
local frame: RBXScriptConnection? = nil
local function stop()
	if frame then frame:Disconnect() end
	frame = nil
	ring.Visible, anywhere.Visible, glow.Transparency = false, false, 1
	ContextActionService:UnbindAction(KEYS)
end
local function mark(p: Dict, i: number, score: number)
	local d = p.dots[i]
	local good = score > 0
	d.dot.BackgroundColor3, d.dot.BackgroundTransparency, d.edge.Color = good and Col.Ink or Col.Alarm, good and 0 or 1, good and Col.Ink or Col.Alarm
	d.dot.Size = score == K.Score.perfect and off(CFG.Dot + 6, CFG.Dot + 6) or off(CFG.Dot, CFG.Dot)
	word.Text, word.TextColor3 = score == K.Score.perfect and "Just right" or good and "Good" or "Missed", good and Col.Ink or Col.Alarm
	rim.Thickness, rim.Color = good and 10 or 3, good and Col.Ink or Col.Alarm
	UI.tween(rim, UI.Motion.Panel, { Thickness = 4, Color = Col.Ink })
	glow.Transparency = 1
	if good then SCENE.stir(p.kitchen) end
end
local close_: () -> ()
local function press()
	local p = pot
	if not p then return end
	local at = os.clock() - p.from
	local i = p.next
	local due = p.turns[i]
	if not due or at < due - K.Turn.ring then return end
	p.next = i + 1
	mark(p, i, K.judge(at - due, p.wide)) -- what you see at once; the server judges the same way and decides
	task.spawn(pcall, function() skills:InvokeServer("cook", { op = "turn", i = i, at = at }) end)
end
local function step()
	local p = pot
	if not p then return end
	local at = os.clock() - p.from
	local i = p.next
	local due = p.turns[i]
	if due and at > due + K.Window.good * p.wide then
		p.next = i + 1
		mark(p, i, 0)
		return
	end
	local left = due and due - at or nil
	ring.Visible = left ~= nil and left <= K.Turn.ring
	if left and ring.Visible then
		local wide = math.max(0.85, 1 + (CFG.Wide - 1) * left / K.Turn.ring)
		ring.Size = off(CFG.Pot * wide, CFG.Pot * wide)
		ringLine.Transparency = math.clamp((left / K.Turn.ring - 0.75) / 0.25, 0, 0.9)
		-- the two meet: the rim lights up, the pot hisses, the phone buzzes once
		local meet = math.clamp(1 - math.abs(left) / (K.Window.good * p.wide), 0, 1)
		glow.Transparency = 1 - 0.75 * meet
		rim.Thickness = 4 + 5 * meet
		if left <= K.Window.perfect and p.told ~= i then
			p.told = i
			SCENE.hiss(p.kitchen)
			buzz()
		end
	end
	if at > p.turns[#p.turns] + CFG.Late then close_() end -- the server never answered
end
-- the rim lies round the real pot, wherever the camera shows it
local function place()
	local p, cam = pot, workspace.CurrentCamera
	local goal = p and p.kitchen and p.kitchen.Parent and p.kitchen:GetAttribute("Goal")
	if not cam or typeof(goal) ~= "Vector3" then return end
	local at, seen = cam:WorldToViewportPoint(goal - Vector3.new(0, 0.35, 0))
	if seen then board.Position = UDim2.fromScale(math.clamp(at.X / cam.ViewportSize.X, 0.2, 0.8), math.clamp(at.Y / cam.ViewportSize.Y, 0.25, 0.56)) end
end
function close_()
	stop()
	pot = nil
	board.Visible, hudGui.Enabled = false, false
	SCENE.release()
end
-- a few steps to the pot, turned to the fire
local function slide(p: Dict)
	local char = player.Character
	local body = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (char and body and p.fire) then return end
	local seat: Vector3 = p.seat or body.Position
	if p.seat then
		local goal = CFrame.lookAt(seat, Vector3.new(p.fire.X, seat.Y, p.fire.Z))
		game:GetService("TweenService"):Create(body, TweenInfo.new(K.View.Slide, Enum.EasingStyle.Sine), { CFrame = goal }):Play()
	end
	SCENE.look(p.fire, seat, { char, workspace:FindFirstChild("Camps") :: any })
end
function begin(p: Dict)
	setOpen(false)
	stop()
	p.from, p.next, p.dots = os.clock(), 1, {}
	pot = p
	for _, x in ipairs(dots:GetChildren()) do if x:IsA("Frame") then x:Destroy() end end
	for i = 1, #p.turns do
		local d = UI.new("Frame", { BackgroundColor3 = Col.Bg, BackgroundTransparency = 0.5, BorderSizePixel = 0, Size = off(CFG.Dot, CFG.Dot), LayoutOrder = i, Parent = dots })
		UI.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = d })
		p.dots[i] = { dot = d, edge = UI.stroke(d, Col.Ink, 2) }
	end
	name.Text = itemName(p.id)
	word.TextColor3 = Col.Ink
	word.Text = UI.isTouch() and "Tap as the ring meets the rim" or UI.isGamepad() and "Press A as the ring meets the rim" or "Press Space as the ring meets the rim"
	boardScale.Scale, footScale.Scale = UI.isTouch() and CFG.Phone or 1, UI.isTouch() and CFG.Words or 1
	hudGui.Enabled, board.Visible, anywhere.Visible = true, true, true
	slide(p)
	ContextActionService:BindActionAtPriority(KEYS, function(_, press_: Enum.UserInputState): Enum.ContextActionResult
		if UI.anyOverlay() then return Enum.ContextActionResult.Pass end
		if press_ == Enum.UserInputState.Begin then press() end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
	frame = RunService.RenderStepped:Connect(function()
		place()
		step()
	end)
end
anywhere.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then press() end
end)
player.CharacterRemoving:Connect(function() if pot then close_() end end)
SCENE.watch()
local OUT = { fine = "Cooked to perfection", plain = "Done", scorched = "Scorched, half of it is lost" }
remote.OnClientEvent:Connect(function(kind: string, d: any)
	if type(d) ~= "table" then return end
	if kind == "Ate" then
		if open then ask("look") end
	elseif kind == "Cooked" then
		stop()
		local this = pot
		name.Text = ("%s x%d"):format(itemName(d.id), d.n)
		word.Text, word.TextColor3 = OUT[d.how] or "Done", d.how == "scorched" and Col.Alarm or Col.Ink
		SCENE.pull(K.View.Pull) -- the bowls go round
		if d.kept then UI.toast("Cooking", ("Your bag is full: %d wait in the pot."):format(d.kept), nil, "warn", 5) end
		task.delay(CFG.Shown, function()
			if pot ~= this then return end
			close_()
			if near() and not UI.anyOverlay() then setOpen(true) end -- the next dish is one press away
		end)
	end
end)

_G.CookUI = { near = near, open = function() if not pot then setOpen(true) end end }
