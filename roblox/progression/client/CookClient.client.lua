--!strict
-- Purpose: cooking: the window with the dishes, your meals and your bag, and the pot with its closing ring. Turn the pot as the ring meets the rim.
-- Dependencies: CookService (SkillRemote "cook"; CardRemote "Cooked", "Ate"), CookConfig, ElysiumUI, ItemData; BodyClient opens the window through _G.CookUI (hold the crouch key while you sit by a fire).
-- Public API: _G.CookUI.near() -> boolean, _G.CookUI.open().

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer :: Player
local K = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("CookConfig")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData")) :: any
local skills = ReplicatedStorage:WaitForChild("SkillRemote") :: RemoteFunction
local remote = ReplicatedStorage:WaitForChild("CardRemote") :: RemoteEvent
local Col = UI.Color
local U, off, V2 = UDim2.new, UDim2.fromOffset, Vector2.new
local CUT, CENTRE = Enum.TextTruncate.AtEnd, Enum.TextXAlignment.Center

local CFG = { Window = { 480, 800 }, Order = 30, Line = 62, Icon = 52, Ahead = 2, Missing = 6, Pot = 148, Wide = 2, Shown = 2.4 }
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
local function rest(): string return state and ("Level %d"):format(state.level) or "" end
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
local function line(id: string, name: string, first: string, second: string?, acts: { Act }, faint: boolean?)
	local f = UI.panel({ Size = U(1, -8, 0, second and CFG.Line + 16 or CFG.Line), LayoutOrder = nextO(), Parent = page }, { raised = true })
	local well = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = V2(0, 0.5), Position = U(0, 8, 0.5, 0), Size = off(CFG.Icon, CFG.Icon), Parent = f })
	local def = ITEMS.Items and ITEMS.Items[id]
	if def then UI.itemIcon(def, well) end
	local wide = -(CFG.Icon + 24 + #acts * 92)
	local x = CFG.Icon + 18
	local tint = faint and Col.InkFaint or nil
	UI.text("CardTitle", name, { Position = off(x, 9), Size = U(1, wide, 0, 20), TextTruncate = CUT, TextColor3 = tint or Col.Ink, Parent = f })
	UI.text("Small", first, { Position = off(x, 32), Size = U(1, wide, 0, 16), TextTruncate = CUT, TextColor3 = tint or Col.InkSoft, Parent = f })
	if second then UI.text("Small", second, { Position = off(x, 50), Size = U(1, wide, 0, 16), TextTruncate = CUT, TextColor3 = tint or Col.InkSoft, Parent = f }) end
	for i, a in ipairs(acts) do
		UI.button(a.text, a.run, { AnchorPoint = V2(1, 0.5), Position = U(1, -4 - (#acts - i) * 92, 0.5, 0), Size = off(86, 44), Parent = f }, a.primary and "primary" or nil)
	end
end
local function minutes(seconds: number): string
	local n = math.max(1, math.floor(seconds / 60 + 0.5))
	return n == 1 and "1 minute" or n .. " minutes"
end

-- what a dish needs, in words, and how often there is enough for it
local function needs(s: Dict, d: any): (string, number)
	local parts, often = {}, math.huge
	for _, n in ipairs(K.needs(d, 1, { onePot = s.onePot })) do
		table.insert(parts, ("%d %s"):format(n[2], itemName(n[1])))
		often = math.min(often, math.floor((s.have[n[1]] or 0) / n[2]))
	end
	local way = K.Ways[d.way]
	if way.flowers then
		local id = s.flowers[d.way == "broth" and "stew" or d.way]
		table.insert(parts, ("%d %s"):format(way.flowers, id and itemName(id) or way.rare and "rare bloom" or (way.flowers == 1 and "flower" or "flowers")))
		if not id then often = 0 end
	end
	return table.concat(parts, ", "), often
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
	if #s.meals > 0 then
		heading("What you ate")
		for _, m in ipairs(s.meals) do line(m.id, itemName(m.id), K.tell(K.bonus({ { id = m.id, till = math.huge, more = m.more } }, 0), true), minutes(m.left) .. " left", {}) end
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
	local ready, short, later = {}, {}, {}
	for _, d in ipairs(K.List) do
		local words, often = needs(s, d)
		table.insert(d.level > s.level and later or often > 0 and ready or short, { d = d, words = words, often = often })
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
	if #short > 0 then heading("You know how, but something is missing") end
	for i = #short, math.max(1, #short - CFG.Missing + 1), -1 do
		local d = short[i].d
		line(d.id, d.name, short[i].words, ("%s, %s"):format(K.tell(d.bonus, true), minutes(d.time)), {}, true)
	end
	if #later > 0 then heading("Later") end
	for i = 1, math.min(CFG.Ahead, #later) do
		local d = later[i].d
		line(d.id, d.name, ("Cooking %d"):format(d.level), ("%s, %s"):format(K.tell(d.bonus, true), minutes(d.time)), {}, true)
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
-- The pot: a ring closes on its rim. Press as the two meet
---------------------------------------------------------------------------
local hud, hudGui = UI.screen("CookHUD", CFG.Order - 1)
hudGui.Enabled = false
local board = UI.new("Frame", { Name = "Pot", BackgroundTransparency = 1, AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), Size = off(380, 420), Visible = false, Parent = hud })
local boardScale = UI.new("UIScale", { Parent = board })
local function round(size: number, props: Dict): any
	props.AnchorPoint, props.Position, props.Size, props.BorderSizePixel = V2(0.5, 0.5), UDim2.fromScale(0.5, 0.5), off(size, size), 0
	local f = UI.new("Frame", props)
	UI.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f })
	return f
end
local belly = round(CFG.Pot, { Name = "Belly", BackgroundColor3 = Col.Bg, BackgroundTransparency = 0.12, Parent = board })
local rim = UI.stroke(belly, Col.Ink, 3)
local picture = UI.new("Frame", { Name = "Dish", BackgroundTransparency = 1, AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.7, 0.7), Parent = belly })
local ring = round(CFG.Pot, { Name = "Ring", BackgroundTransparency = 1, Visible = false, Parent = board })
local ringLine = UI.stroke(ring, Col.Ink, 3)
UI.panel({ Name = "Plate", AnchorPoint = V2(0.5, 0), Position = U(0.5, 0, 0.5, 144), Size = off(340, 66), Parent = board }, { plate = true })
local name = UI.text("CardTitle", "", { Name = "Name", AnchorPoint = V2(0.5, 0), Position = U(0.5, 0, 0.5, 156), Size = off(360, 22), TextXAlignment = CENTRE, Parent = board })
local word = UI.text("Body", "", { Name = "Word", AnchorPoint = V2(0.5, 0), Position = U(0.5, 0, 0.5, 180), Size = off(360, 22), TextXAlignment = CENTRE, Parent = board })
local dots = UI.new("Frame", { Name = "Turns", BackgroundTransparency = 1, AnchorPoint = V2(0.5, 1), Position = U(0.5, 0, 0.5, -156), Size = off(200, 14), Parent = board })
UI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), Parent = dots })

local KEYS = "CookTurn"
local pot: Dict? = nil
local frame: RBXScriptConnection? = nil
local function stop()
	if frame then frame:Disconnect() end
	frame = nil
	ring.Visible = false
	ContextActionService:UnbindAction(KEYS)
end
local function mark(p: Dict, i: number, score: number)
	local d = p.dots[i]
	d.BackgroundTransparency, d.BackgroundColor3 = score == 0 and 0.6 or 0, score == 0 and Col.InkFaint or Col.Ink
	d.Size = score == K.Score.perfect and off(14, 14) or off(10, 10)
	word.Text = score == K.Score.perfect and "Just right" or score > 0 and "Good" or "Missed"
	rim.Thickness = score > 0 and 6 or 2
	UI.tween(rim, UI.Motion.Panel, { Thickness = 3 })
end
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
		local wide = math.max(0.8, 1 + (CFG.Wide - 1) * left / K.Turn.ring)
		ring.Size = off(CFG.Pot * wide, CFG.Pot * wide)
		ringLine.Transparency = math.clamp((left / K.Turn.ring - 0.7) / 0.3, 0, 0.9)
		ringLine.Color = math.abs(left) <= K.Window.good * p.wide and Col.Tide or Col.Ink
	end
end
function begin(p: Dict)
	setOpen(false)
	stop()
	p.from, p.next, p.dots = os.clock(), 1, {}
	pot = p
	for _, x in ipairs(dots:GetChildren()) do if x:IsA("Frame") then x:Destroy() end end
	for i = 1, #p.turns do
		local d = UI.new("Frame", { BackgroundColor3 = Col.InkFaint, BackgroundTransparency = 0.3, BorderSizePixel = 0, Size = off(10, 10), LayoutOrder = i, Parent = dots })
		UI.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = d })
		p.dots[i] = d
	end
	picture:ClearAllChildren()
	local def = ITEMS.Items and ITEMS.Items[p.id]
	if def then UI.itemIcon(def, picture) end
	name.Text = itemName(p.id)
	word.Text = UI.isTouch() and "Tap as the ring meets the rim" or UI.isGamepad() and "Press A as the ring meets the rim" or "Press Space as the ring meets the rim"
	boardScale.Scale = math.min(finger(hud), 1.6)
	hudGui.Enabled, board.Visible = true, true
	ContextActionService:BindActionAtPriority(KEYS, function(_, press_: Enum.UserInputState): Enum.ContextActionResult
		if UI.anyOverlay() then return Enum.ContextActionResult.Pass end
		if press_ == Enum.UserInputState.Begin then press() end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Space, Enum.KeyCode.ButtonA, Enum.UserInputType.MouseButton1, Enum.UserInputType.Touch)
	frame = RunService.RenderStepped:Connect(step)
end
local OUT = { fine = "Cooked to perfection", plain = "Done", scorched = "Scorched, half of it is lost" }
remote.OnClientEvent:Connect(function(kind: string, d: any)
	if type(d) ~= "table" then return end
	if kind == "Ate" then
		if open then ask("look") end
	elseif kind == "Cooked" then
		stop()
		local this = pot
		name.Text = ("%s x%d"):format(itemName(d.id), d.n)
		word.Text = OUT[d.how] or "Done"
		if d.kept then UI.toast("Cooking", ("Your bag is full: %d wait in the pot."):format(d.kept), nil, "warn", 5) end
		task.delay(CFG.Shown, function()
			if pot ~= this then return end
			pot = nil
			board.Visible, hudGui.Enabled = false, false
			if near() and not UI.anyOverlay() then setOpen(true) end -- the next dish is one press away
		end)
	end
end)

_G.CookUI = { near = near, open = function() if not pot then setOpen(true) end end }
