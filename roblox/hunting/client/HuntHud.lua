--!strict
-- Purpose: the flat half of a hunt: what the trail told you, the ring of the bow, the seam, the count, the journal.
-- Dependencies: HuntConfig, HuntRules, HuntJuice, ElysiumUI, Skills.SkillData (names). Client only; the server sends every result.
-- Public: told(data), say(text, kind), gone(), ring(state), seam(view, name), cut(word, i), seamEnd(), count(data), setBook(data), openBook(), closeBook(), touch(on, down, up).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Hunting")
local C = require(Shared:WaitForChild("HuntConfig")) :: any
local R = require(Shared:WaitForChild("HuntRules")) :: any
local J = require(Shared:WaitForChild("HuntJuice")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local K = (require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillData")) :: any).K
local Col = UI.Color
local CENTER = Enum.TextXAlignment.Center

local Hud = { onSwap = nil :: (() -> ())?, green = true } -- green: one of the first hunts, which are told what to do
local root = UI.screen("HuntHUD", 6)

---------------------------------------------------------------------------
-- What the trail told you: one line and a small one, high on the screen, no panel
---------------------------------------------------------------------------
local top = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 96), Size = UDim2.fromOffset(520, 64), BackgroundTransparency = 1, Visible = false, Parent = root })
local steps = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(0, 6), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Parent = top })
UI.list(steps, 5, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
local title = UI.text("CardTitle", "", { Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 24), TextXAlignment = CENTER, Parent = top })
local under = UI.text("Small", "", { Position = UDim2.fromOffset(0, 37), Size = UDim2.new(1, 0, 0, 20), TextXAlignment = CENTER, Parent = top })
UI.halo(title)
UI.halo(under)
local dots = {}
for i = 1, C.Trail.CoatSigns do dots[i] = UI.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(22, 3), BorderSizePixel = 0, Parent = steps }) end

local function stepsTo(i: number, need: number)
	for k, d in dots do
		d.Visible = k <= need
		d.BackgroundColor3 = k <= i and Col.Ink or Col.InkFaint
		d.BackgroundTransparency = k <= i and 0 or 0.5
	end
end
-- what is told goes again by itself: the trail is on the ground, not on the screen
local shownAt = 0
local function show()
	shownAt = os.clock()
	top.Visible = true
	local mark = shownAt
	task.delay(C.View.Told, function() if shownAt == mark then top.Visible = false end end)
end
function Hud.told(d: any)
	show()
	Hud.green = d.new == true
	under.TextColor3 = Col.InkSoft
	stepsTo(d.i, d.need)
	local parts = {}
	if d.kg then table.insert(parts, ("%s kg"):format(tostring(d.kg)) .. (d.large and ", a large one" or "")) end
	if d.coat then table.insert(parts, d.coat .. " hair on a thorn") end
	title.Text = d.name .. (#parts > 0 and "  ·  " .. table.concat(parts, "  ·  ") or "")
	title.TextColor3 = d.coat and J.color("crit") or Col.Ink
	under.Text = d.sign .. (not d.lines and ". It is close now." or d.new and ". Follow the sharper prints." or "")
end
function Hud.say(text: string, kind: string?)
	show()
	under.Text = text
	under.TextColor3 = kind and J.color(kind) or Col.InkSoft
end
function Hud.gone()
	local mark = shownAt
	task.delay(2.5, function() if shownAt == mark then top.Visible = false end end)
end

---------------------------------------------------------------------------
-- The ring of the bow: it closes on the point; let go as it meets the inner circle
---------------------------------------------------------------------------
local INNER = 30
local function circle(size: number, color: Color3, thick: number): (Frame, UIStroke)
	local f = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Visible = false, Parent = root })
	UI.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f })
	return f, UI.new("UIStroke", { Color = color, Thickness = thick, Parent = f })
end
local goal, goalLine = circle(INNER, Col.Ink, 2)
local closing, closingLine = circle(INNER, Col.InkSoft, 2)
-- s = nil, or { at = Vector2 (pixels), held = seconds or nil, window = seconds or nil (an animal under the aim) }
function Hud.ring(s: any)
	goal.Visible = s ~= nil
	closing.Visible = s ~= nil and s.held ~= nil
	if not s then return end
	local scale = root.AbsoluteSize.X > 0 and root.Size.X.Scale or 1
	local at = UDim2.fromOffset(s.at.X * scale, s.at.Y * scale)
	goal.Position, closing.Position = at, at
	goalLine.Color = s.window and Col.Verdigris or Col.Ink
	goalLine.Thickness = s.window and math.clamp(s.window * 40, 2, 9) or 2 -- the band is as wide as the time you have
	if not s.held then return end
	local P = C.Bow.Period
	local left = P - (s.held % P)
	if s.held >= P and s.held % P < 0.12 then left = -(s.held % P) end -- a breath past the close it is still shown closed
	closing.Size = UDim2.fromOffset(INNER + math.max(0, left) / P * 90, INNER + math.max(0, left) / P * 90)
	closingLine.Color = s.window and math.abs(left) <= s.window and Col.Verdigris or Col.InkSoft
end

---------------------------------------------------------------------------
-- The seam: a drawn line with five points; the knife runs along it
---------------------------------------------------------------------------
local WIDE = 340
local seamBox = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.84), Size = UDim2.fromOffset(WIDE, 60), BackgroundTransparency = 1, Visible = false, Parent = root })
UI.new("Frame", { Position = UDim2.new(0, 0, 0.5, -1), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Col.InkFaint, BorderSizePixel = 0, Parent = seamBox })
local hint = UI.text("HudLabel", "", { Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = CENTER, Parent = seamBox })
UI.halo(hint)
local points, bands = {}, {}
for i = 1, C.Seam.Points do
	bands[i] = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Col.Ink, BackgroundTransparency = 0.75, BorderSizePixel = 0, Parent = seamBox })
	points[i] = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(9, 9), Rotation = 45, BorderSizePixel = 0, Parent = seamBox })
end
local knife = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(3, 34), BackgroundColor3 = Col.Ink, BorderSizePixel = 0, Parent = seamBox })
local seam: any = nil
function Hud.seam(view: any)
	seam = view
	seamBox.Visible = true
	hint.Visible = Hud.green
	hint.Text = UI.styleText("HudLabel", UI.isTouch() and "Tap on each point" or "Press on each point")
	for i, p in points do
		local at = UDim2.fromScale(view.points[i] / view.n, 0.5) -- every species has its own rhythm
		p.Position, bands[i].Position = at, at
		p.BackgroundColor3, p.Size = Col.InkSoft, UDim2.fromOffset(9, 9)
		bands[i].Size = UDim2.fromOffset(view.window * 2 / view.beat * WIDE / view.n, 18)
	end
end
function Hud.cut(word: string, i: number)
	local p = points[i]
	if not p then return end
	p.BackgroundColor3 = word == "clean" and Col.Verdigris or word == "hit" and Col.Ink or Col.Alarm
	if word ~= "miss" then p.Size = UDim2.fromOffset(15, 15) UI.tween(p, 0.2, { Size = UDim2.fromOffset(11, 11) }) end
end
function Hud.seamEnd()
	seam = nil
	seamBox.Visible = false
end
function Hud.step()
	if not seam then return end
	local x = (workspace:GetServerTimeNow() - seam.t0) / (seam.beat * seam.n)
	knife.Position = UDim2.fromScale(math.clamp(x, 0, 1.03), 0.5)
end

---------------------------------------------------------------------------
-- The count
---------------------------------------------------------------------------
local WHEN = { any = "at any hour", dawn = "at dawn", dusk = "at dusk", night = "by night", rain = "in the rain", fog = "in fog", fullmoon = "under a full moon" }
-- what hunters say of a species' rarest coat: 1 a rumour, 2 its tracks, 3 it has been seen and walks at its hour
function Hud.tale(id: string, stage: number): string
	local coats = C.Species[id].coats
	local c = coats[#coats]
	local name = c[2] .. " " .. K.Creatures[id].name
	if stage >= 3 then return ("The %s has been seen. It walks %s."):format(name, WHEN[c[5]]) end
	return (stage == 2 and "Tracks of a %s were found. Keep hunting its kind." or "Hunters speak of a %s."):format(name)
end
local card: any = nil
function Hud.count(d: any)
	Hud.seamEnd() -- the seam is off the screen before the count comes
	if card then card:Destroy() end
	local rows = #d.lines
	local panel = UI.panel({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -UI.Size.HudMargin, 0.5, 0), Size = UDim2.fromOffset(280, 134 + rows * 20 + (d.asked and 20 or 0)), Parent = root }, { plate = true })
	card = panel
	UI.topRule(panel, d.coat and J.color("crit") or nil)
	UI.text("CardTitle", d.name, { Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -32, 0, 22), Parent = panel })
	local notes = { tostring(d.kg) .. " kg" }
	if d.record then table.insert(notes, "your largest") end
	if d.tale then task.delay(1.5, Hud.say, Hud.tale(d.tale[1], d.tale[2])) end
	if d.coat then table.insert(notes, d.coat .. " coat" .. (d.fresh and ", new in your journal" or "")) end
	UI.text("Small", table.concat(notes, "  ·  "), { Position = UDim2.fromOffset(16, 34), Size = UDim2.new(1, -32, 0, 18), TextColor3 = (d.record or d.fresh) and Col.Ink or Col.InkSoft, Parent = panel })
	local lasts = J.tally(panel, d.lines, { Position = UDim2.fromOffset(16, 60), Size = UDim2.new(1, -32, 0, rows * 20) })
	task.delay(lasts, function()
		if panel ~= card then return end
		local y = 68 + rows * 20
		UI.grade(d.grade, { Position = UDim2.fromOffset(16, y), Size = UDim2.new(0.6, 0, 0, 16), Parent = panel }, { reveal = true })
		UI.text("HudValue", tostring(d.total), { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, y), Size = UDim2.fromOffset(60, 16), TextXAlignment = Enum.TextXAlignment.Right, Parent = panel })
		if d.prime > 0 then UI.text("Small", d.prime == 1 and "1 prime hide" or d.prime .. " prime hides", { Position = UDim2.fromOffset(16, y + 20), Size = UDim2.new(1, -32, 0, 18), TextColor3 = Col.Ink, Parent = panel }) end
		if d.asked then UI.text("Small", "Asked for, and brought in", { Position = UDim2.fromOffset(16, y + 40), Size = UDim2.new(1, -32, 0, 18), TextColor3 = Col.Ink, Parent = panel }) end
		if d.xp > 0 then UI.text("HudValue", ("+%d Hunting"):format(d.xp), { Position = UDim2.new(0, 16, 1, -26), Size = UDim2.new(1, -32, 0, 16), TextColor3 = Col.InkSoft, Parent = panel }) end
		J.sound(d.grade == "masterwork" and "slam" or "ring", 1, 0.35)
	end)
	task.delay(lasts + 4, function()
		if panel ~= card then return end
		card = nil
		panel:Destroy()
	end)
end

---------------------------------------------------------------------------
-- The journal
---------------------------------------------------------------------------
local data: any = nil
local page: any = nil
function Hud.closeBook()
	if not page then return end
	page:Destroy()
	page = nil
	UI.setOverlay("HuntJournal", nil)
end
local function outNow(id: string, i: number): boolean
	for _, o in data.out or {} do if o[1] == id and o[2] == i then return true end end
	return false
end
-- a book is paper: the light sheet of the design system (UI.Vellum), ink on it, no colour but the coats' own
local P = UI.Vellum
local function write(kind: string, text: string, props: any): TextLabel
	props.TextColor3 = props.TextColor3 or P.Ink
	return UI.text(kind, text, props)
end
local function press(text: string, run: () -> (), props: any): TextButton
	local b = UI.new("TextButton", { AutoButtonColor = true, BackgroundColor3 = P.Surface2, BorderSizePixel = 0, FontFace = UI.Font.LabelBold, TextSize = 12, TextColor3 = P.Ink, Text = string.upper(text) })
	for k, v in props do b[k] = v end
	UI.corner(b, UI.Radius)
	UI.stroke(b, P.InkFaint)
	b.Activated:Connect(run)
	return b
end
function Hud.openBook()
	Hud.closeBook()
	if not data then return end
	page = UI.panel({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, UI.Size.HudMargin, 0.5, 0), Size = UDim2.fromOffset(460, 622), BackgroundColor3 = P.Bg, Parent = root })
	for _, line in page:GetChildren() do if line:IsA("UIStroke") then line.Color = P.Rule end end
	UI.topRule(page, P.Wine)
	UI.setOverlay("HuntJournal", true)
	write("WindowTitle", "Hunter's journal", { Position = UDim2.fromOffset(24, 18), Size = UDim2.new(1, -48, 0, 30), Parent = page })
	write("Eyebrow", "Asked for now", { Position = UDim2.fromOffset(24, 58), Size = UDim2.new(1, -48, 0, 14), TextColor3 = P.InkSoft, Parent = page })
	write("CardTitle", data.ask or "Nothing yet", { Position = UDim2.fromOffset(24, 74), Size = UDim2.new(1, -190, 0, 24), TextWrapped = true, Parent = page })
	local swap = press(data.swap > 0 and ("In %d min"):format(math.ceil(data.swap / 60)) or "Ask for another", function() if data.swap <= 0 and Hud.onSwap then Hud.onSwap() end end, { Position = UDim2.new(1, -154, 0, 64), Size = UDim2.fromOffset(130, 38), Parent = page })
	write("Small", ("Brought in: %d  ·  Chain of clean hunts: %d of %d"):format(data.asks, data.chain, C.Count.ChainMost), { Position = UDim2.fromOffset(24, 104), Size = UDim2.new(1, -48, 0, 18), TextColor3 = P.InkSoft, Parent = page })
	UI.divider({ Position = UDim2.fromOffset(24, 125), Size = UDim2.new(1, -48, 0, 9), Parent = page }, { color = P.Rule })
	write("Small", data.tale and Hud.tale(data.tale[1], data.tale[2]) or "Rare coats, and when they show themselves", { Position = UDim2.fromOffset(24, 136), Size = UDim2.new(1, -48, 0, 18), TextColor3 = P.InkSoft, Parent = page })
	for n, id in K.CreatureOrder do
		local sp, e = C.Species[id], data.kinds[id]
		if not sp then continue end
		local row = UI.new("Frame", { Position = UDim2.fromOffset(24, 108 + n * 54), Size = UDim2.new(1, -48, 0, 50), BackgroundTransparency = 1, Parent = page })
		write("CardTitle", K.Creatures[id].name, { Size = UDim2.new(0.5, 0, 0, 22), TextColor3 = e and P.Ink or P.InkFaint, Parent = row })
		write("Small", e and ("%d taken  ·  largest %s kg"):format(e.n, tostring(e.best)) or "Not taken yet", { Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0.5, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = P.InkSoft, Parent = row })
		for i, c in sp.coats do
			local has, out = R.hasCoat(e, i), outNow(id, i)
			local cell = UI.new("Frame", { Position = UDim2.new((i - 1) / 3, 0, 0, 24), Size = UDim2.new(1 / 3, -6, 0, 20), BackgroundTransparency = 1, Parent = row })
			local chip = UI.new("Frame", { Position = UDim2.fromOffset(0, 4), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = has and Color3.fromHex(c[3]) or P.Surface2, BorderSizePixel = 0, Parent = cell })
			UI.stroke(chip, (has or out) and P.Ink or P.InkFaint)
			write("Flag", has and c[2] or (c[5] == "any" and "any hour" or WHEN[c[5]]) .. (out and ", now" or ""), { Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -18, 1, 0), TextColor3 = (has or out) and P.Ink or P.InkFaint, Parent = cell })
		end
	end
	press("Close", Hud.closeBook, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(140, 36), Parent = page })
	UI.select(swap)
end
function Hud.setBook(d: any)
	if not d then return end
	data = d
	if page then Hud.openBook() end
end

---------------------------------------------------------------------------
-- Touch: one large button, for the draw and for the seam
---------------------------------------------------------------------------
local thumb: any = nil
function Hud.touch(text: string?, down: (() -> ())?, up: (() -> ())?)
	if thumb then thumb:Destroy() thumb = nil end
	if not (text and down and UI.isTouch()) then return end
	thumb = UI.button(text, nil, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -150, 1, -210), Size = UDim2.fromOffset(104, 104), Parent = root }, "primary")
	thumb.InputBegan:Connect(function(i: InputObject) if i.UserInputType == Enum.UserInputType.Touch then down() end end)
	thumb.InputEnded:Connect(function(i: InputObject) if up and i.UserInputType == Enum.UserInputType.Touch then up() end end)
end

return Hud
