-- Elysium: Ringbearers — the Stablemaster's screen (client)
-- Put this LocalScript in StarterPlayerScripts, named "StableClient".
-- Opens from the Stablemaster's prompt. Left: the horse for sale (or one of
-- yours), turning in a preview, with its stats, traits and price; reroll or
-- buy. Right: your stable; pick the horse G calls, inspect, rename or sell.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local H = require(ReplicatedStorage:WaitForChild("HorseData"))
local RideStyles = require(ReplicatedStorage:WaitForChild("RideStyles"))
local Saddles = require(ReplicatedStorage:WaitForChild("SaddleData"))
local Look = require(ReplicatedStorage:WaitForChild("HorseLook"))
local template = ReplicatedStorage:WaitForChild("HorseModel")
local fn = ReplicatedStorage:WaitForChild("StableRemote")
local ev = ReplicatedStorage:WaitForChild("StableEvent")
local C = UI.Color

local RARITY = {
	common = { name = "Common", color = UI.Rarity.common.color },
	-- one scale for everything graded: the item grades' words and colours
	uncommon = { name = "Fine", color = UI.Rarity.uncommon.color },
	rare = { name = "Superior", color = UI.Rarity.rare.color },
	legendary = { name = "Masterwork", color = UI.Rarity.legendary.color },
	unique = { name = "Iconic", color = UI.Rarity.unique.color },
}

local state -- from the server
local shown -- { kind = "offer" | "owned", id = }
local isOpen = false

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------
local root, gui = UI.screen("ElysiumStable", 40)
gui.Enabled = false

local dim = UI.new("TextButton", {
	Name = "Dim", AutoButtonColor = false, Text = "", Modal = true,
	BackgroundColor3 = C.Bg, BackgroundTransparency = 1, BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1), Parent = root,
})

local panel = UI.panel({
	Name = "Stable", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, UI.Size.HudMargin, 0.5, 0),
	Size = UDim2.fromOffset(1180, 700), Parent = root,
})
local panelScale = UI.new("UIScale", { Parent = panel })
UI.padding(panel, 22, 26)

-- header
local header = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 56), Parent = panel })
UI.text("Title", "Stables", { Size = UDim2.new(0.5, 0, 0, 44), Parent = header })
UI.text("Caption", "Maren Holt, Stablemaster of Hearthholm", { Position = UDim2.fromOffset(2, 42), Size = UDim2.new(0.6, 0, 0, 16), Parent = header })
local marksLabel = UI.text("Subheading", "", {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -44, 0, 6), Size = UDim2.fromOffset(300, 30),
	TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.Ink, Parent = header,
})
UI.text("Caption", "Silver Marks", {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -44, 0, 36), Size = UDim2.fromOffset(300, 16),
	TextXAlignment = Enum.TextXAlignment.Right, Parent = header,
})
local closeBtn = UI.button("X", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 6), Size = UDim2.fromOffset(34, 34), Parent = header })
UI.divider({ Position = UDim2.fromOffset(0, 62), Parent = panel }, { align = "left" })

-- left: the horse card
local left = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 80), Size = UDim2.new(0, 700, 1, -80), Parent = panel })

local viewBox = UI.new("Frame", {
	BackgroundColor3 = C.Black, BackgroundTransparency = 0.2, BorderSizePixel = 0,
	Size = UDim2.new(0, 330, 0, 330), Parent = left,
})
UI.corner(viewBox)
local viewStroke = UI.stroke(viewBox, C.Line)
local vp = UI.new("ViewportFrame", {
	BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromRGB(150, 140, 125),
	LightColor = Color3.fromRGB(255, 240, 220), LightDirection = Vector3.new(-0.6, -1, -0.4), Parent = viewBox,
})
local vpCam = Instance.new("Camera")
vpCam.FieldOfView = 34
vpCam.Parent = vp
vp.CurrentCamera = vpCam
local world = Instance.new("WorldModel")
world.Parent = vp
local flash = UI.new("Frame", { BackgroundColor3 = C.Ink, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = viewBox })
UI.corner(flash)
local reveal = UI.text("Title", "", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, 50),
	TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 5, Parent = viewBox,
})
local modeTag = UI.text("Caption", "For sale", { Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 16), ZIndex = 3, Parent = viewBox })

-- details to the right of the preview
local info = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(350, 0), Size = UDim2.new(1, -350, 0, 330), Parent = left })
UI.list(info, 4)
local nameLabel = UI.text("Heading", "", { LayoutOrder = 1, TextSize = 32, Size = UDim2.new(1, 0, 0, 38), Parent = info })
local rarityLabel = UI.text("Label", "", { LayoutOrder = 2, Parent = info })
local breedLabel = UI.text("Small", "", { LayoutOrder = 3, TextColor3 = C.Ink, Parent = info })
local coatLabel = UI.text("Small", "", { LayoutOrder = 4, TextColor3 = C.Muted, TextWrapped = true, Size = UDim2.new(1, 0, 0, 34), TextYAlignment = Enum.TextYAlignment.Top, Parent = info })
UI.new("Frame", { BackgroundTransparency = 1, LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 4), Parent = info })

local statRows = {}
for i, k in ipairs(H.StatOrder) do
	local row = UI.new("Frame", { BackgroundTransparency = 1, LayoutOrder = 10 + i, Size = UDim2.new(1, 0, 0, 26), Parent = info })
	UI.text("Label", k, { Size = UDim2.new(0, 120, 1, 0), TextColor3 = C.Ink, Parent = row })
	local bar = UI.bar(C.InkSoft, 10, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 124, 0.5, 0), Size = UDim2.new(1, -180, 0, 10), Parent = row })
	local grade = UI.text("Number", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 46, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 18, Parent = row })
	local hit = UI.new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), Parent = row })
	statRows[k] = { bar = bar, grade = grade, hit = hit }
end
local derivedLabel = UI.text("Caption", "", { LayoutOrder = 20, TextWrapped = true, Size = UDim2.new(1, 0, 0, 32), TextYAlignment = Enum.TextYAlignment.Top, Parent = info })

-- traits
local traitBox = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 346), Size = UDim2.new(1, 0, 0, 96), Parent = left })
UI.text("Label", "Traits", { Size = UDim2.new(1, 0, 0, 18), Parent = traitBox })
local traitList = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 1, -24), Parent = traitBox })
local traitLayout = UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(225, 32), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = traitList })
local descLabel = UI.text("Small", "", { Position = UDim2.fromOffset(0, 452), Size = UDim2.new(1, 0, 0, 40), TextWrapped = true, TextColor3 = C.Muted, TextYAlignment = Enum.TextYAlignment.Top, Font = nil, FontFace = UI.Font.BodyItalic, Parent = left })

-- actions
local actions = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 92), Parent = left })
local priceLabel = UI.text("Subheading", "", { Size = UDim2.new(0.5, 0, 0, 28), Parent = actions })
local pityLabel = UI.text("Caption", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.6, 0, 0, 28), TextXAlignment = Enum.TextXAlignment.Right, Parent = actions })
local btnRow = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 44), Parent = actions })
UI.list(btnRow, 10, Enum.FillDirection.Horizontal)
local btnA, btnALabel = UI.button("Reroll", nil, { LayoutOrder = 1, Size = UDim2.fromOffset(210, 44), Parent = btnRow })
local btnB, btnBLabel = UI.button("Buy", nil, { LayoutOrder = 2, Size = UDim2.fromOffset(210, 44), Parent = btnRow }, "primary")
local btnC, btnCLabel = UI.button("Back", nil, { LayoutOrder = 3, Size = UDim2.fromOffset(150, 44), Parent = btnRow })

-- right: your stable
local right = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 80), Size = UDim2.new(0, 400, 1, -80), Parent = panel })
local stableTitle = UI.text("Label", "Your stable", { Size = UDim2.new(1, 0, 0, 18), Parent = right })
local cards = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 3 * 106), Parent = right })
UI.list(cards, 10)
local oddsLabel = UI.text("Caption", "", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -26), Size = UDim2.new(1, 0, 0, 28), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Bottom, Parent = right })
local noticeLabel = UI.text("Small", "", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 26), TextWrapped = true, TextColor3 = C.Accent2, TextYAlignment = Enum.TextYAlignment.Bottom, Parent = right })

-- riding style: how you sit a horse, rolled like a horse and kept once found
local styleBox = UI.panel({ Position = UDim2.fromOffset(0, 356), Size = UDim2.new(1, 0, 0, 104), Parent = right }, { raised = true })
UI.padding(styleBox, 10, 14)
UI.text("Caption", "RIDING STYLE", { Size = UDim2.new(1, -80, 0, 16), Parent = styleBox })
local styleName = UI.text("Subheading", "", { Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, -80, 0, 26), TextTruncate = Enum.TextTruncate.AtEnd, Parent = styleBox })
local styleInfo = UI.text("Caption", "", { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd, Parent = styleBox })
local stylePrev = UI.button("<", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -38, 0, 10), Size = UDim2.fromOffset(32, 32), Parent = styleBox })
local styleNext = UI.button(">", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 10), Size = UDim2.fromOffset(32, 32), Parent = styleBox })
local styleRoll, styleRollLabel = UI.button("Roll style", nil, { Position = UDim2.fromOffset(0, 62), Size = UDim2.fromOffset(176, 30), Parent = styleBox })
local styleCount = UI.text("Caption", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 62), Size = UDim2.fromOffset(180, 30), TextXAlignment = Enum.TextXAlignment.Right, Parent = styleBox })
local styleHit = UI.new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.new(1, -80, 0, 58), Parent = styleBox })

-- saddle: found by rolling, kept once found, worn on any horse that is not an Iconic
local saddleBox = UI.panel({ Position = UDim2.fromOffset(0, 464), Size = UDim2.new(1, 0, 0, 100), Parent = right }, { raised = true })
UI.padding(saddleBox, 10, 14)
UI.text("Caption", "SADDLE", { Size = UDim2.new(1, -80, 0, 16), Parent = saddleBox })
local saddleName = UI.text("Subheading", "", { Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, -80, 0, 26), TextTruncate = Enum.TextTruncate.AtEnd, Parent = saddleBox })
local saddleInfo = UI.text("Caption", "", { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd, Parent = saddleBox })
local saddlePrev = UI.button("<", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -38, 0, 10), Size = UDim2.fromOffset(32, 32), Parent = saddleBox })
local saddleNext = UI.button(">", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 10), Size = UDim2.fromOffset(32, 32), Parent = saddleBox })
local saddleRoll, saddleRollLabel = UI.button("Roll saddle", nil, { Position = UDim2.fromOffset(0, 62), Size = UDim2.fromOffset(176, 30), Parent = saddleBox })
local saddleCount = UI.text("Caption", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 62), Size = UDim2.fromOffset(180, 30), TextXAlignment = Enum.TextXAlignment.Right, Parent = saddleBox })

do
	local parts = {}
	for _, k in ipairs(H.RarityOrder) do
		table.insert(parts, ('<font color="#%s">%s %s%%</font>'):format(RARITY[k].color:ToHex(), RARITY[k].name, tostring(H.Rarity[k].odds)))
	end
	oddsLabel.Text = string.upper("Odds per roll:  ") .. table.concat(parts, "   ")
end


---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local noticeToken = 0
local function notice(text, color)
	noticeToken += 1
	local t = noticeToken
	noticeLabel.Text = text or ""
	noticeLabel.TextColor3 = color or C.InkSoft
	noticeLabel.TextTransparency = 0
	task.delay(5, function()
		if noticeToken == t then UI.tween(noticeLabel, UI.Motion.Slow, { TextTransparency = 1 }) end
	end)
end

local function fmt(n)
	local s = tostring(math.floor(n))
	while true do
		local k
		s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
		if k == 0 then break end
	end
	return s
end

local function findOwned(id)
	for _, h in ipairs(state and state.horses or {}) do
		if h.id == id then return h end
	end
end

local function shownHorse()
	if not state then return nil end
	if shown and shown.kind == "owned" then
		local h = findOwned(shown.id)
		if h then return h, "owned" end
	end
	return state.offer, "offer"
end

-- preview model
local previewModel, previewKey
local function setPreview(h)
	local key = h and h.id
	if key == previewKey then return end
	previewKey = key
	if previewModel then previewModel:Destroy() previewModel = nil end
	if not h then return end
	local m = template:Clone()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ProximityPrompt") then d:Destroy() end
	end
	Look.apply(m, h.look, h.breed)
	m:PivotTo(CFrame.new(0, 3.8 * (m:GetAttribute("Scale") or 1), 0))
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then p.Anchored = true end
	end
	m.Parent = world
	previewModel = m
end
local spin = 0
RunService.RenderStepped:Connect(function(dt)
	if not isOpen then return end
	spin += dt * 0.35
	local k = Look.Size or 1
	local target = Vector3.new(0, 3.3 * k, 0)
	local dist = 15.5 * k
	vpCam.CFrame = CFrame.lookAt(target + Vector3.new(math.sin(spin) * dist, 2.2 * k, math.cos(spin) * dist), target)
end)

-- a trait chip with its description on hover
local function traitChip(id, order)
	local T = H.Traits[id]
	if not T then return end
	-- a quirk is trouble; everything else is ink. Gold is not spent on a trait.
	local color = (T.quirk and C.Alarm) or C.Ink
	local chip = UI.new("TextButton", {
		AutoButtonColor = false, LayoutOrder = order, Text = "", BackgroundColor3 = C.Panel2, BackgroundTransparency = 0.2, BorderSizePixel = 0,
		Parent = traitList,
	})
	UI.corner(chip, 2)
	UI.stroke(chip, (T.golden or T.signature) and C.WineSoft or C.Rule)
	UI.new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(3, 9), BackgroundColor3 = color, BorderSizePixel = 0, Parent = chip })
	UI.text("Label", T.name, { Position = UDim2.fromOffset(24, 0), Size = UDim2.new(1, -28, 1, 0), TextColor3 = color, TextTruncate = Enum.TextTruncate.AtEnd, Parent = chip })
	chip.MouseEnter:Connect(function()
		UI.showTooltip({
			title = T.name, titleColor = color,
			caption = T.signature and "Signature trait" or (T.golden and "Legendary trait" or (T.quirk and "Fault" or "Trait")),
			body = T.desc,
		})
	end)
	chip.MouseLeave:Connect(function() UI.hideTooltip() end)
	return chip
end

local function derivedText(h)
	local s = H.derive(h)
	return ("Canter %.0f  ·  Gallop %.0f  ·  Gallop for %.0fs  ·  Full speed in %.1fs  ·  %d health"):format(s.canter, s.gallop, s.staminaSecs, s.accelTime, s.vitality)
end

---------------------------------------------------------------------------
-- Render
---------------------------------------------------------------------------
local cardEntries = {}
local sellArmed -- id armed for a second click
local renameBox

local function render()
	if not state then return end
	marksLabel.Text = fmt(state.marks)
	local h, kind = shownHorse()
	if not h then return end
	local R = RARITY[h.rarity] or RARITY.common
	setPreview(h)
	modeTag.Text = string.upper(kind == "offer" and "For sale" or (h.id == state.active and "Yours  ·  called with G" or "Yours"))
	nameLabel.Text = h.name
	nameLabel.TextColor3 = R.color
	rarityLabel.Text = string.upper(R.name .. (h.iconic and "  ·  one of a kind" or ""))
	rarityLabel.TextColor3 = R.color
	viewStroke.Color = (h.rarity == "legendary" or h.rarity == "unique") and R.color or C.Line
	local B = H.Breeds[h.breed]
	breedLabel.Text = B.name .. ("  ·  size %d%%"):format(math.floor((h.look.scale or 1) * 100 + 0.5))
	coatLabel.Text = h.iconic and H.describeLook(h.look):gsub("^Rare coat", "Its own coat") or H.describeLook(h.look)
	for _, k in ipairs(H.StatOrder) do
		local r = h.stats[k]
		statRows[k].bar.set(r / 1.15)
		statRows[k].bar.fill.BackgroundColor3 = r >= 0.8 and C.Ink or C.InkSoft
		statRows[k].grade.Text = H.grade(r)
		statRows[k].grade.TextColor3 = r >= 0.8 and C.Ink or C.InkSoft
	end
	derivedLabel.Text = derivedText(h)
	for _, c in ipairs(traitList:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	if #h.traits == 0 then
		UI.text("Small", "None", { TextColor3 = C.Muted, Parent = traitList })
	end
	for i, id in ipairs(h.traits) do traitChip(id, i) end
	descLabel.Text = h.iconic and H.Iconic[h.iconic].desc or B.desc

	if kind == "offer" then
		priceLabel.Text = fmt(h.price) .. " Marks"
		pityLabel.Text = ("A legendary or iconic horse is certain within %d rolls"):format(state.pityLeft)
		btnALabel.Text = ("REROLL  ·  %d"):format(H.RollCost)
		btnBLabel.Text = #state.horses >= H.MaxHorses and "STABLE FULL" or "BUY"
		btnC.Visible = false
	else
		local refund = math.max(25, math.floor(h.price * 0.4 / 5 + 0.5) * 5)
		priceLabel.Text = ("Sells for %s Marks"):format(fmt(refund))
		pityLabel.Text = ""
		btnALabel.Text = h.id == state.active and "CALLED WITH G" or "RIDE THIS ONE"
		btnBLabel.Text = sellArmed == h.id and "CONFIRM SELL" or "SELL"
		btnC.Visible = true
	end

	-- riding style
	local st = RideStyles.get(state.style)
	local SR = RARITY[st.rarity] or RARITY.common
	styleName.Text = st.name
	styleName.TextColor3 = SR.color
	styleInfo.Text = SR.name .. "  ·  after " .. st.inspired
	styleRollLabel.Text = ("ROLL STYLE  ·  %d"):format(RideStyles.RollCost)
	styleCount.Text = ("%d / %d found  ·  sure within %d"):format(#(state.styles or {}), #RideStyles.Order, state.stylePityLeft or RideStyles.Pity)
	local styleStroke = styleBox:FindFirstChildOfClass("UIStroke")
	if styleStroke then styleStroke.Color = (st.rarity == "legendary" or st.rarity == "unique") and SR.color or C.Line end

	-- saddle
	local sd = Saddles.get(state.saddle)
	local SDR = sd and (RARITY[sd.rarity] or RARITY.common)
	saddleName.Text = sd and sd.name or "Plain saddle"
	saddleName.TextColor3 = sd and SDR.color or C.Ink
	saddleInfo.Text = sd and (SDR.name .. "  ·  after " .. sd.after) or "The stable's own tack"
	saddleRollLabel.Text = ("ROLL SADDLE  ·  %d"):format(Saddles.RollCost)
	saddleCount.Text = ("%d / %d found  ·  sure within %d"):format(#(state.saddles or {}), #Saddles.Order, state.saddlePityLeft or Saddles.Pity)
	local saddleStroke = saddleBox:FindFirstChildOfClass("UIStroke")
	if saddleStroke then saddleStroke.Color = (sd and (sd.rarity == "legendary" or sd.rarity == "unique")) and SDR.color or C.Line end

	-- stable cards
	stableTitle.Text = ("YOUR STABLE  ·  %d / %d"):format(#state.horses, H.MaxHorses)
	for _, e in ipairs(cardEntries) do e:Destroy() end
	cardEntries = {}
	for i = 1, H.MaxHorses do
		local o = state.horses[i]
		local card = UI.panel({ LayoutOrder = i, Size = UDim2.new(1, 0, 0, 96), Parent = cards }, { raised = true, ornament = o ~= nil and o.id == state.active })
		table.insert(cardEntries, card)
		if not o then
			UI.text("Small", "Empty stall", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.Muted, Parent = card })
			card.BackgroundTransparency = 0.6
		else
			local OR = RARITY[o.rarity] or RARITY.common
			UI.padding(card, 10, 14)
			UI.text("Subheading", o.name, { Size = UDim2.new(1, -90, 0, 26), TextColor3 = OR.color, Parent = card })
			UI.text("Caption", OR.name .. "  ·  " .. H.Breeds[o.breed].name, { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 16), Parent = card })
			local grades = {}
			for _, k in ipairs(H.StatOrder) do table.insert(grades, k:sub(1, 3):upper() .. " " .. H.grade(o.stats[k])) end
			UI.text("Caption", table.concat(grades, "   "), { Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 16), TextColor3 = C.Ink, Parent = card })
			local traitNames = {}
			for _, id in ipairs(o.traits) do table.insert(traitNames, H.Traits[id] and H.Traits[id].name or id) end
			UI.text("Caption", #traitNames > 0 and table.concat(traitNames, ", ") or "No traits", { Position = UDim2.fromOffset(0, 66), Size = UDim2.new(1, 0, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd, Parent = card })
			if o.id == state.active then
				UI.text("Caption", "Active", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(90, 20), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.Accent, Parent = card })
			end
			local hit = UI.new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = card })
			local stroke = card:FindFirstChildOfClass("UIStroke")
			if shown and shown.kind == "owned" and shown.id == o.id and stroke then stroke.Color = C.Accent end
			hit.MouseEnter:Connect(function() if stroke then stroke.Color = C.LineHi end end)
			hit.MouseLeave:Connect(function() if stroke then stroke.Color = (shown and shown.id == o.id) and C.Accent or C.Line end end)
			hit.Activated:Connect(function()
				shown = { kind = "owned", id = o.id }
				sellArmed = nil
				render()
			end)
		end
	end
end

local function playReveal(rarity)
	local R = RARITY[rarity] or RARITY.common
	flash.BackgroundColor3 = R.color
	flash.BackgroundTransparency = (rarity == "legendary" or rarity == "unique") and 0.1 or 0.55
	UI.tween(flash, 0.6, { BackgroundTransparency = 1 })
	if rarity == "legendary" or rarity == "unique" then
		reveal.Text = string.upper(R.name)
		reveal.TextColor3 = R.color
		reveal.TextTransparency = 0
		reveal.TextStrokeTransparency = 0.4
		reveal.Size = UDim2.new(1, 0, 0, 40)
		UI.tween(reveal, 0.35, { Size = UDim2.new(1, 0, 0, 58) }, Enum.EasingStyle.Back)
		task.delay(1.4, function()
			UI.tween(reveal, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 })
		end)
	end
end

local function request(action, arg)
	local ok, result = pcall(function() return fn:InvokeServer(action, arg) end)
	if not ok or not result then
		notice("The Stablemaster didn't hear you. Try again.", C.Danger)
		return nil
	end
	if result.state then state = result.state end
	if result.msg and result.msg ~= "" then notice(result.msg, result.ok and C.InkSoft or C.Alarm) end
	return result
end

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------
btnA.Activated:Connect(function()
	local h, kind = shownHorse()
	if not h then return end
	if kind == "offer" then
		local r = request("Reroll")
		if r and r.ok then
			sellArmed = nil
			render()
			playReveal(r.rolled)
		end
	elseif h.id ~= state.active then
		request("SetActive", h.id)
		render()
	end
end)

btnB.Activated:Connect(function()
	local h, kind = shownHorse()
	if not h then return end
	if kind == "offer" then
		local r = request("Buy")
		if r and r.ok and r.bought then
			shown = { kind = "owned", id = r.bought }
			render()
			playReveal(findOwned(r.bought) and findOwned(r.bought).rarity or "common")
		else
			render()
		end
	else
		if sellArmed ~= h.id then
			sellArmed = h.id
			render()
			return
		end
		sellArmed = nil
		local r = request("Sell", h.id)
		if r and r.ok then shown = nil end
		render()
	end
end)

btnC.Activated:Connect(function()
	shown = nil
	sellArmed = nil
	render()
end)

local function ownedStyles()
	local list = {}
	for _, id in ipairs(RideStyles.Order) do
		if state and table.find(state.styles or {}, id) then table.insert(list, id) end
	end
	return list
end
local function stepStyle(dir)
	local list = ownedStyles()
	if #list < 2 then
		notice("Roll to find more riding styles.", C.Muted)
		return
	end
	local i = table.find(list, state.style) or 1
	request("SetStyle", list[(i - 1 + dir) % #list + 1])
	render()
end
stylePrev.Activated:Connect(function() stepStyle(-1) end)
styleNext.Activated:Connect(function() stepStyle(1) end)
styleRoll.Activated:Connect(function()
	local r = request("RollStyle")
	if r and r.ok then
		render()
		playReveal(r.rolled)
	end
end)
local function stepSaddle(dir)
	-- the plain saddle first, then every saddle found, in catalogue order
	local list = { "" }
	for _, id in ipairs(Saddles.Order) do
		if state and table.find(state.saddles or {}, id) then table.insert(list, id) end
	end
	if #list < 2 then
		notice("Roll to find saddles.", C.Muted)
		return
	end
	local i = table.find(list, state.saddle or "") or 1
	request("SetSaddle", list[(i - 1 + dir) % #list + 1])
	render()
end
saddlePrev.Activated:Connect(function() stepSaddle(-1) end)
saddleNext.Activated:Connect(function() stepSaddle(1) end)
saddleRoll.Activated:Connect(function()
	local r = request("RollSaddle")
	if r and r.ok then
		render()
		playReveal(r.rolled)
	end
end)
styleHit.MouseEnter:Connect(function()
	if not state then return end
	local st = RideStyles.get(state.style)
	local SR = RARITY[st.rarity] or RARITY.common
	UI.showTooltip({ title = st.name, titleColor = SR.color, caption = SR.name .. " riding style  ·  after " .. st.inspired, body = st.desc })
end)
styleHit.MouseLeave:Connect(function() UI.hideTooltip() end)

-- rename: double-click the name of one of your horses
local nameEdit = UI.new("TextBox", {
	Visible = false, ClearTextOnFocus = false, BackgroundColor3 = C.Panel2, BorderSizePixel = 0,
	FontFace = UI.Font.Display, TextSize = 30, TextColor3 = C.Ink, TextXAlignment = Enum.TextXAlignment.Left,
	Size = UDim2.new(1, 0, 0, 38), Position = UDim2.fromOffset(350, 0), ZIndex = 6, Parent = left,
})
UI.stroke(nameEdit, C.Accent)
local nameHit = UI.new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.new(1, 0, 1, 0), Parent = nameLabel })
local lastClick = 0
nameHit.Activated:Connect(function()
	local h, kind = shownHorse()
	if kind ~= "owned" or h.iconic then return end
	if os.clock() - lastClick < 0.4 then
		nameEdit.Size = UDim2.new(0, 330, 0, 38)
		nameEdit.Text = h.name
		nameEdit.Visible = true
		nameEdit:CaptureFocus()
	end
	lastClick = os.clock()
end)
nameHit.MouseEnter:Connect(function()
	local h, kind = shownHorse()
	if kind == "owned" and not h.iconic then UI.showTooltip({ title = "Rename", body = "Double-click to give this horse a new name." }) end
end)
nameHit.MouseLeave:Connect(function() UI.hideTooltip() end)
nameEdit.FocusLost:Connect(function(enter)
	nameEdit.Visible = false
	local h, kind = shownHorse()
	if enter and kind == "owned" and nameEdit.Text ~= h.name then
		request("Rename", { id = h.id, name = nameEdit.Text })
		render()
	end
end)

---------------------------------------------------------------------------
-- Open and close
---------------------------------------------------------------------------
local function setOpen(open)
	if open == isOpen then return end
	if open and UI.anyOverlay("Stable") then return end
	isOpen = open
	UI.setOverlay("Stable", open)
	UI.hideTooltip()
	if open then
		shown = nil
		sellArmed = nil
		gui.Enabled = true
		local r = request("Get")
		if r then render() end
	else
		gui.Enabled = false
	end
end
_G.ElysiumStableOpen = setOpen

closeBtn.Activated:Connect(function() setOpen(false) end)
dim.Activated:Connect(function() setOpen(false) end)
UserInputService.InputBegan:Connect(function(input)
	if isOpen and input.KeyCode == Enum.KeyCode.Escape then setOpen(false) end
end)

ev.OnClientEvent:Connect(function(event, arg)
	if event == "Open" then
		setOpen(true)
	elseif event == "Close" then
		setOpen(false)
	elseif event == "Notice" then
		if isOpen then notice(arg, C.Muted) end
		-- out in the world, show it above the hotbar
		local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
		local t = pg:FindFirstChild("ElysiumStableToast")
		if not t then
			local r2, g2 = UI.screen("ElysiumStableToast", 30)
			g2.Name = "ElysiumStableToast"
			UI.text("Body", "", {
				Name = "Toast", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -150),
				Size = UDim2.fromOffset(800, 24), TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.5, Parent = r2,
			})
			t = g2
		end
		local label = t:FindFirstChild("Toast", true)
		label.Text = arg
		label.TextTransparency = 0
		label.TextStrokeTransparency = 0.5
		local token = os.clock()
		label:SetAttribute("T", token)
		task.delay(3.5, function()
			if label:GetAttribute("T") == token then UI.tween(label, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 }) end
		end)
	end
end)
