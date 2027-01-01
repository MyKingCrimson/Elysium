--!strict
-- Purpose: one piece of gear seen closer: who made it, its name, how worn it is, and what can be done with it here; the question of somebody who wants a piece mended; Smith's Eye.
-- Dependencies: GearService (SkillRemote "gear"; CardRemote "GearAsk"), GearConfig, ElysiumUI; InventoryClient opens the window through _G.GearUI.
-- Public API: _G.GearUI.open(where, i).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer :: Player
local G = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("GearConfig")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local skills = ReplicatedStorage:WaitForChild("SkillRemote") :: RemoteFunction
local remote = ReplicatedStorage:WaitForChild("CardRemote") :: RemoteEvent
local Col = UI.Color
local U, off, V2 = UDim2.new, UDim2.fromOffset, Vector2.new
local CUT, RIGHT, CENTRE = Enum.TextTruncate.AtEnd, Enum.TextXAlignment.Right, Enum.TextXAlignment.Center

local CFG = { Window = { 460, 780 }, Order = 30, CardOrder = 8, Line = 56, EyeHigh = 5 }

type Dict = { [string]: any }

-- the station you stand at: its prompt is on the screen (the server looks at the distance itself)
local part: Instance? = nil
ProximityPromptService.PromptShown:Connect(function(p) if p:GetAttribute("Station") then part = p.Parent end end)
ProximityPromptService.PromptHidden:Connect(function(p) if p.Parent == part then part = nil end end)

-- on a phone the 1080p design is drawn at half size: what a finger has to hit gets its size back
local function finger(screen: any): number
	local scale = screen:FindFirstChildOfClass("UIScale")
	return UI.isTouch() and math.clamp(1 / (scale and scale.Scale or 1), 1, 2) or 1
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local root, gui = UI.screen("ElysiumGear", CFG.Order)
gui.Enabled = false
local window = UI.panel({ Name = "Gear", Size = off(CFG.Window[1], CFG.Window[2]), Visible = false, Parent = root })
local dock = UI.dock(window, "right", CFG.Window[1], CFG.Window[2])
UI.padding(window, 18, 22)
local title = UI.text("WindowTitle", "", { Size = U(1, -100, 0, 28), TextTruncate = CUT, Parent = window })
local notice = UI.text("Small", "", { Name = "Notice", Position = off(0, 32), Size = U(1, -100, 0, 18), TextTruncate = CUT, Parent = window })
local windowScale = UI.new("UIScale", { Parent = window })
local open, where, index = false, "bag", 1 :: any
local state: Dict? = nil
local asking, sure = false, false -- sure: melting was pressed once
local setOpen: (boolean) -> ()
local render: () -> ()
local close = UI.button("Close", function() setOpen(false) end, { AnchorPoint = V2(1, 0), Position = U(1, 0, 0, -6), Size = off(88, 44), Parent = window })
local page = UI.new("ScrollingFrame", {
	Name = "Page", BackgroundTransparency = 1, BorderSizePixel = 0, Position = off(0, 54), Size = U(1, 0, 1, -54), CanvasSize = U(0, 0, 0, 0),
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
local function say(words: string, bad: boolean?)
	if not open then return UI.toast("Gear", words, nil, bad and "warn" or nil, 4) end
	said += 1
	local this = said
	notice.Text, notice.TextColor3 = words, bad and Col.Alarm or Col.Ink
	task.delay(6, function() if said == this then notice.Text = "" end end)
end
local function ask(op: string, more: Dict?)
	if asking then return end
	asking, sure = true, false
	local a: Dict = { op = op, where = where, i = index, part = part }
	for k, v in pairs(more or {}) do a[k] = v end
	task.spawn(function()
		local sent, ok, words, now = pcall(function(): (any, any, any) return skills:InvokeServer("gear", a) end)
		asking = false
		if not sent then return end
		if words then say(words, not ok) end
		if now and open then
			state = now
			render()
		end
	end)
end

local order = 0
local function nextO(): number order += 1 return order end
local function prose(kind: string, words: string) UI.text(kind, words, { Size = U(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, LayoutOrder = nextO(), Parent = page }) end
local function heading(words: string) UI.text("Eyebrow", words, { Size = U(1, -8, 0, 26), TextYAlignment = Enum.TextYAlignment.Bottom, LayoutOrder = nextO(), Parent = page }) end
local function fact(label: string, words: string)
	local f = UI.new("Frame", { BackgroundTransparency = 1, Size = U(1, -8, 0, 22), LayoutOrder = nextO(), Parent = page })
	UI.text("Body", label, { Size = UDim2.fromScale(0.32, 1), TextColor3 = Col.InkSoft, Parent = f })
	UI.text("Body", words, { Position = UDim2.fromScale(0.32, 0), Size = UDim2.fromScale(0.68, 1), TextXAlignment = RIGHT, TextColor3 = Col.Ink, TextTruncate = CUT, Parent = f })
end
-- one line: what, a word under it, and the button that does it
local function line(name: string, note: string?, button: string, act: () -> (), primary: boolean?)
	local f = UI.panel({ Size = U(1, -8, 0, CFG.Line), LayoutOrder = nextO(), Parent = page }, { raised = true })
	UI.text("CardTitle", name, { Position = off(12, note and 8 or 18), Size = U(1, -140, 0, 20), TextTruncate = CUT, Parent = f })
	if note then UI.text("Small", note, { Position = off(12, 30), Size = U(1, -140, 0, 16), TextTruncate = CUT, Parent = f }) end
	UI.button(button, act, { AnchorPoint = V2(1, 0.5), Position = U(1, -4, 0.5, 0), Size = off(116, 44), Parent = f }, primary and "primary" or nil)
end
local function naming()
	heading("Give it a name")
	local f = UI.new("Frame", { BackgroundTransparency = 1, Size = U(1, -8, 0, 46), LayoutOrder = nextO(), Parent = page })
	local box = UI.new("TextBox", {
		Name = "NameBox", Position = off(1, 1), Size = U(1, -130, 0, 44), BackgroundColor3 = Col.Bg, BorderSizePixel = 0, ClearTextOnFocus = false, FontFace = UI.Font.Display, TextSize = 18,
		TextColor3 = Col.Ink, PlaceholderText = "Its name, once and for all", PlaceholderColor3 = Col.InkFaint, Text = "", TextXAlignment = Enum.TextXAlignment.Left, Parent = f,
	})
	UI.new("UIPadding", { PaddingLeft = UDim.new(0, 12), Parent = box })
	UI.corner(box, UI.Radius)
	UI.stroke(box, Col.Rule)
	UI.button("Name it", function() ask("sign", { text = box.Text }) end, { AnchorPoint = V2(1, 0), Position = U(1, -4, 0, 1), Size = off(116, 44), Parent = f }, "primary")
	prose("Small", ("%d to %d letters. It can't be changed later, and a piece with a name can't go to the market."):format(G.Name.Least, G.Name.Most))
end

function render()
	if not open then return end
	for _, x in ipairs(page:GetChildren()) do if x:IsA("GuiObject") then x:Destroy() end end
	order = 0
	local p: Dict? = state and state.piece
	title.Text = p and p.title or "Gear"
	if p then
		for _, r in ipairs(p.rows) do fact(r[1], r[2]) end
		if #p.rows == 0 then prose("Body", "Nothing is known about who made it.") end
		if p.price then
			heading("Mend it")
			local need = ("%d x %s, at %s"):format(p.bars, p.bar, p.job == "Smithing" and "an anvil" or "a workbench")
			line("With your own hands", p.able and need or ("Needs %s %d"):format(p.job, p.level), "Mend", function() ask("mend") end, p.able)
			for _, o in ipairs(p.smiths) do line(o.name, ("For %d gold"):format(p.pay), "Ask", function() ask("askMend", { id = o.id }) end) end
			prose("Small", ("Any anvil mends everything you have for gold, this piece for %d. Another player's hand costs %d."):format(p.price, p.pay))
		end
		if p.sign then naming() end
		if p.fit then
			heading("Made to measure")
			for _, o in ipairs(p.fit) do line(o.id == player.UserId and o.name .. " (you)" or o.name, "Weighs 10% less on them, for good", "Fit", function() ask("fit", { id = o.id }) end) end
		end
		if p.sharpen or p.pocket or p.melt then heading("What else you can do") end
		if p.sharpen then line("Sharpen it", "At an anvil: +5% to monsters for an hour", "Sharpen", function() ask("sharpen") end) end
		if p.pocket then line("Hidden pocket", p.pocket == "in" and "It stays with you when you die" or "One small thing that death leaves you", p.pocket == "in" and "Take out" or "Hide", function() ask("pocket") end) end
		if p.melt then line("Melt it down", ("At a furnace: it turns into %d x %s"):format(p.melt.n, p.melt.name), sure and "Yes, melt" or "Melt", function()
			if sure then return ask("melt") end
			sure = true -- it can't be undone: asked twice
			render()
		end, sure) end
	end
	local worn = state and state.worn or {}
	if #worn > 0 then
		heading("What you wear")
		for _, w in ipairs(worn) do
			if not (where == "worn" and index == w.i) then
				line(w.name, G.state(w.wear), "Look", function()
					where, index = "worn", w.i
					ask("look")
				end)
			end
		end
	end
	if UI.isGamepad() then UI.select(close) end
end
function setOpen(on: boolean)
	if on == open or on and (player:GetAttribute("CharacterName") == nil or UI.anyOverlay("Gear")) then return end
	open = on
	notice.Text = ""
	UI.setOverlay("Gear", on)
	if on then
		gui.Enabled = true
		fit()
		state = nil
		render()
		dock.show()
		ask("look")
	else
		dock.hide()
		if UI.isGamepad() then UI.clearSelection() end
		task.delay(UI.dur(UI.Motion.Panel) + 0.05, function() if not open then gui.Enabled = false end end)
	end
end
_G.GearUI = { open = function(at: any, i: any)
	where, index = at, i
	setOpen(true)
end }
game:GetService("UserInputService").InputBegan:Connect(function(input)
	if open and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then setOpen(false) end
end)
player:GetAttributeChangedSignal("CharacterName"):Connect(function() if player:GetAttribute("CharacterName") == nil then setOpen(false) end end)

---------------------------------------------------------------------------
-- Somebody asks you to mend a piece
---------------------------------------------------------------------------
local hud = UI.screen("GearHUD", CFG.CardOrder)
local KEYS = "GearAnswer"
local queue: { Dict } = {}
local card = UI.panel({ Name = "Mending", AnchorPoint = V2(1, 0.5), Position = U(1, -UI.Size.HudMargin, 0.5, 0), Size = off(340, 146), Visible = false, Parent = hud }, { plate = true })
UI.padding(card, 14, 16)
local cardScale = UI.new("UIScale", { Parent = card })
local cardTitle = UI.text("CardTitle", "", { Size = U(1, 0, 0, 22), TextTruncate = CUT, Parent = card })
local cardNote = UI.text("Small", "", { Position = off(0, 23), Size = U(1, 0, 0, 18), TextTruncate = CUT, Parent = card })
local cardHow = UI.text("Small", "", { Position = off(0, 42), Size = U(1, 0, 0, 18), TextTruncate = CUT, Parent = card })
local keys = {}
local showCard: () -> ()
local function drop(d: Dict)
	local at = table.find(queue, d)
	if at then table.remove(queue, at) end
	showCard()
end
local busy = false
local function answer(yes: boolean)
	local d = queue[1]
	if not d or busy then return end
	busy = true
	task.spawn(function()
		local sent, ok, words = pcall(function(): (any, any) return skills:InvokeServer("gear", { op = yes and "mendYes" or "mendNo", id = d.id, part = part }) end)
		busy = false
		if sent and words then UI.toast("Gear", words, nil, not ok and "warn" or nil, 4) end
		if ok or not yes then drop(d) end -- not at the anvil yet: the question stands
	end)
end
UI.button("Mend it", function() answer(true) end, { Position = off(0, 74), Size = off(148, 44), Parent = card }, "primary")
UI.button("Not now", function() answer(false) end, { Position = off(160, 74), Size = off(148, 44), Parent = card })
for i, letter in ipairs({ "Y", "N" }) do keys[i] = UI.keycap(letter, { AnchorPoint = V2(1, 0), Position = off(i == 1 and 148 or 308, 66), ZIndex = 3, Parent = card }) end
local bound = false
function showCard()
	local d = queue[1]
	card.Visible = d ~= nil
	if d then
		cardScale.Scale = finger(hud)
		cardTitle.Text = ("%s asks: mend %s"):format(d.name, d.item)
		cardNote.Text = ("You get %d gold and use %d x %s."):format(d.pay, d.n, d.bar)
		cardHow.Text = UI.isGamepad() and "At your station: D-pad up is yes, down is no." or d.job == "Smithing" and "Stand at an anvil to say yes." or "Stand at a workbench to say yes."
		for _, k in ipairs(keys) do k.Visible = not (UI.isTouch() or UI.isGamepad()) end
	end
	-- the keys belong to the card while it stands
	if d and not bound then
		bound = true
		ContextActionService:BindActionAtPriority(KEYS, function(_, press: Enum.UserInputState, input: InputObject)
			if UI.anyOverlay("GearHUD") then return Enum.ContextActionResult.Pass end
			if press == Enum.UserInputState.Begin then answer(input.KeyCode == Enum.KeyCode.Y or input.KeyCode == Enum.KeyCode.DPadUp) end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Y, Enum.KeyCode.N, Enum.KeyCode.DPadUp, Enum.KeyCode.DPadDown)
	elseif not d and bound then
		bound = false
		ContextActionService:UnbindAction(KEYS)
	end
end
remote.OnClientEvent:Connect(function(kind: string, d: any)
	if kind ~= "GearAsk" or type(d) ~= "table" then return end
	for _, q in ipairs(table.clone(queue)) do if q.id == d.id then drop(q) end end
	table.insert(queue, d)
	showCard()
	task.delay(d.time or G.Mend.Asked, function() drop(d) end)
end)
UI.InputModeChanged:Connect(showCard)

---------------------------------------------------------------------------
-- Smith's Eye: how worn the gear of the one nearest to you is
---------------------------------------------------------------------------
local eye, eyeText: any = nil, nil
local looking = 0
local function nearest(): Model?
	local here = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local best, far = nil :: Model?, G.Cards.Eye.studs
	if not here then return nil end
	for _, p in ipairs(Players:GetPlayers()) do
		local r = p ~= player and p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local d = r and (r.Position - here.Position).Magnitude or math.huge
		if d < far then best, far = p.Character, d end
	end
	return best
end
local function look()
	local char = nearest()
	if not char then
		if eye then eye.Enabled = false end
		return
	end
	if not eye then
		eye = UI.new("BillboardGui", { Name = "SmithsEye", Size = off(260, 20), StudsOffsetWorldSpace = Vector3.new(0, CFG.EyeHigh, 0), AlwaysOnTop = true, LightInfluence = 0, Parent = player:WaitForChild("PlayerGui") })
		eyeText = UI.text("Small", "", { Size = UDim2.fromScale(1, 1), TextXAlignment = CENTRE, TextColor3 = Col.Ink, Parent = eye })
		UI.halo(eyeText)
	end
	local weapon, armour = char:GetAttribute("WeaponWear"), char:GetAttribute("ArmourWear")
	eye.Adornee, eye.Enabled = char:FindFirstChild("HumanoidRootPart"), true
	eyeText.Text = (weapon and ("Weapon %d%% worn, "):format(weapon) or "") .. (weapon and "armour" or "Armour") .. (" %d%% worn"):format(armour or 0)
end
local function watch()
	looking += 1
	local this = looking
	if not player:GetAttribute("CardSmithsEye") then
		if eye then eye.Enabled = false end
		return
	end
	task.spawn(function() -- only while the card is in your deck
		while looking == this do
			look()
			task.wait(G.Cards.Eye.every)
		end
	end)
end
player:GetAttributeChangedSignal("CardSmithsEye"):Connect(watch)
watch()
