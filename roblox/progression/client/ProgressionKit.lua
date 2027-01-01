--!strict
-- Purpose: the building blocks the character screens share: the page grid for wide screens and phones, pictures, rows, tracks, flags.
-- Dependencies: ElysiumUI (and through it ElysiumTheme: every colour, size and time), ProgressionArt.
-- Public API: layout(), stage(root), text, picture, prose, track, scroll, pair, rule, flag, rarity, press, button, ground, arrive, clear, count.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local Art = require(script.Parent:WaitForChild("ProgressionArt")) :: any
local Col = UI.Color

local Kit = { UI = UI }

---------------------------------------------------------------------------
-- The grid. The screens were drawn at 1600 x 900, and at 844 x 390 for phones; the stage keeps that height and is as
-- wide as the screen allows.
---------------------------------------------------------------------------
export type Layout = { [string]: any }
local WIDE: Layout = {
	phone = false, height = 900, least = 1600,
	margin = 28, top = 28, left = 408, right = 408, pad = 24, tabHeight = 46, picture = 236, footer = 74,
	row = 46, gap = 10, tiles = 3, tileHeight = 126, tilePicture = 82, jobPicture = 76, jobHeight = 112,
	slot = 122, slotPicture = 92, slotRows = 1, centre = 660,
	card = { lift = 10, top = 168, height = 548, width = 324, gap = 24, picture = 234, pad = 24 },
}
local PHONE: Layout = {
	phone = true, height = 390, least = 844,
	margin = 0, top = 46, left = 300, right = 288, pad = 14, tabHeight = 46, picture = 92, footer = 56,
	row = 46, gap = 6, tiles = 2, tileHeight = 100, tilePicture = 58, jobPicture = 56, jobHeight = 90,
	slot = 52, slotPicture = 52, slotRows = 2, centre = 246,
	card = { lift = 4, top = 52, height = 268, width = 270, peek = 238, gap = 8, picture = 88, pad = 12 },
}

-- the layout for this screen and the scale that fits it
function Kit.layout(): (Layout, number)
	local camera = workspace.CurrentCamera
	local v = camera and camera.ViewportSize or Vector2.new(1920, 1080)
	local L = (v.Y < 560 or v.X < 900) and PHONE or WIDE
	return L, math.min(v.Y / L.height, v.X / L.least) * (L.phone and 1 or UI.Settings.UIScale or 1)
end

-- a frame inside a UI.screen root, in the units of the layout
function Kit.stage(root: any): (Frame, Layout)
	local L, scale = Kit.layout()
	local base = root:FindFirstChildOfClass("UIScale")
	local s = scale / (base and base.Scale or 1)
	local stage = UI.new("Frame", { Name = "Stage", BackgroundTransparency = 1, Size = UDim2.fromScale(1 / s, 1 / s), Parent = root })
	UI.new("UIScale", { Scale = s, Parent = stage })
	return stage, L
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------
-- a style of ElysiumTheme.Type; on a phone the style's phone size
function Kit.text(L: Layout, kind: string, text: string, props: any?): any
	local t = UI.Type[kind]
	local size = L.phone and t.phone or t.size
	local p = props or {}
	p.TextSize = p.TextSize or size
	p.Size = p.Size or UDim2.new(1, 0, 0, math.ceil(size * 1.35))
	return UI.text(kind, text, p)
end
-- a paragraph: as high as its text
function Kit.prose(L: Layout, kind: string, text: string, props: any?): any
	local p = props or {}
	p.TextWrapped, p.AutomaticSize, p.TextYAlignment = true, Enum.AutomaticSize.Y, Enum.TextYAlignment.Top
	p.Size = p.Size or UDim2.new(1, 0, 0, 0)
	p.LineHeight = 1.12
	return Kit.text(L, kind, text, p)
end

---------------------------------------------------------------------------
-- Pictures, tracks, flags
---------------------------------------------------------------------------
function Kit.picture(key: string, props: any): any
	local id = Art.image(key)
	local frame: any
	if id then
		frame = UI.new("ImageLabel", { Image = id, ScaleType = Enum.ScaleType.Crop, BackgroundColor3 = Col.Bg, BorderSizePixel = 0 })
		if Art.Part[key] then frame.ImageRectSize = Art.Part[key] end
	else
		frame = UI.new("Frame", { BackgroundColor3 = Col.Bg, BorderSizePixel = 0 })
		UI.image("Tailpiece", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.36), Parent = frame }, Col.Fog)
	end
	frame.Name = "Picture"
	for k, v in pairs(props) do if k ~= "Parent" then frame[k] = v end end
	frame.Parent = props.Parent
	return frame
end

-- a thin line that fills. set(part) moves it; set(part, true) puts it there at once
function Kit.track(height: number, props: any, color: any?): (any, (number, boolean?) -> ())
	local back = UI.new("Frame", { Name = "Track", BackgroundColor3 = Col.Rule, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, height) })
	local fill = UI.new("Frame", { Name = "Fill", BackgroundColor3 = color or Col.InkSoft, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), Parent = back })
	for k, v in pairs(props) do if k ~= "Parent" then back[k] = v end end
	back.Parent = props.Parent
	return back, function(part: number, now: boolean?)
		local size = UDim2.fromScale(math.clamp(part, 0, 1), 1)
		if now then fill.Size = size else UI.tween(fill, UI.Motion.Travel, { Size = size }) end
	end
end

function Kit.scroll(props: any, gap: number?): any
	local s = UI.new("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = Col.Fog,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, Selectable = false,
	})
	if gap then UI.list(s, gap) end
	for k, v in pairs(props) do if k ~= "Parent" then s[k] = v end end
	s.Parent = props.Parent
	return s
end

function Kit.rule(props: any?): any
	local r = UI.new("Frame", { Name = "Rule", BackgroundColor3 = Col.Rule, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 1) })
	for k, v in pairs(props or {}) do if k ~= "Parent" then r[k] = v end end
	if props and props.Parent then r.Parent = props.Parent end
	return r
end

-- a name on the left, a number on the right
function Kit.pair(L: Layout, name: string, value: string, props: any?, color: any?): any
	local row = UI.new("Frame", { Name = "Pair", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, L.phone and 26 or 34) })
	Kit.text(L, "Soft", name, { Size = UDim2.new(0.7, 0, 1, 0), Parent = row })
	Kit.text(L, "Figure", value, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.5, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = color or Col.Ink, Parent = row })
	for k, v in pairs(props or {}) do if k ~= "Parent" then row[k] = v end end
	if props and props.Parent then row.Parent = props.Parent end
	return row
end

-- a small filled word on a picture
function Kit.flag(L: Layout, text: string, color: any, parent: any): any
	local f = UI.new("Frame", { Name = "Flag", BackgroundColor3 = color, BorderSizePixel = 0, Position = UDim2.fromOffset(5, 5), Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3, Parent = parent })
	UI.corner(f, UI.RadiusXS)
	UI.padding(f, 0, 6)
	Kit.text(L, "Key", text, { Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextSize = 10, TextColor3 = Col.OnAlarm, ZIndex = 3, Parent = f })
	return f
end

-- one to three wedges and the card's rarity in words
local RARITY = { Common = { 1, Col.InkSoft }, Rare = { 2, UI.Grade.superior.color }, Legendary = { 3, UI.Grade.masterwork.color } } :: { [string]: { any } }
function Kit.rarity(L: Layout, word: string, props: any?): any
	local r = RARITY[word] or RARITY.Common
	local row = UI.new("Frame", { Name = "Rarity", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16) })
	UI.list(row, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	UI.pips(r[1], r[2], row, 12)
	Kit.text(L, "Key", word, { LayoutOrder = 2, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextColor3 = r[2], Parent = row })
	for k, v in pairs(props or {}) do if k ~= "Parent" then row[k] = v end end
	if props and props.Parent then row.Parent = props.Parent end
	return row
end

---------------------------------------------------------------------------
-- Things to press
---------------------------------------------------------------------------
-- a bare button with a border; paint(on) shows whether it is the chosen one. plain: no border until hovered or chosen
function Kit.press(props: any, onClick: () -> (), plain: boolean?): (any, (boolean) -> (), any)
	local b = UI.new("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = plain and Col.Wine or Col.Surface2, BackgroundTransparency = plain and 1 or 0, BorderSizePixel = 0 })
	local stroke = UI.stroke(b, Col.Rule, 1, plain and 1 or 0)
	local on, over = false, false
	local function paint()
		stroke.Color = on and Col.Wine or over and Col.WineSoft or Col.Rule
		stroke.Thickness = (on and not plain) and 2 or 1
		if plain then
			stroke.Transparency = on and 0 or 1
			UI.tween(b, UI.Motion.State, { BackgroundTransparency = on and UI.Alpha.Wash or over and 0.95 or 1 })
		else
			b.BackgroundColor3 = on and Col.Wine:Lerp(Col.Surface, UI.Alpha.Wash) or Col.Surface2
		end
	end
	b.MouseEnter:Connect(function() over = true paint() end)
	b.MouseLeave:Connect(function() over = false paint() end)
	UI.selectable(b)
	b.Activated:Connect(onClick)
	for k, v in pairs(props) do if k ~= "Parent" then b[k] = v end end
	b.Parent = props.Parent
	return b, function(chosen: boolean) on = chosen paint() end, stroke
end

function Kit.button(L: Layout, text: string, onClick: () -> (), props: any, variant: string?): (any, any)
	local b, label = UI.button(text, onClick, props, variant)
	label.TextSize = L.phone and 11 or 12
	if not variant then b.BackgroundColor3 = Col.Surface end
	return b, label
end

-- a button that stands on the world gets the plate's ground behind it
function Kit.ground(button: any)
	local g = UI.new("Frame", { Name = "Ground", BackgroundColor3 = Col.HudPlate, BackgroundTransparency = UI.Alpha.HudPlate, BorderSizePixel = 0, AnchorPoint = button.AnchorPoint, Position = button.Position, Size = button.Size, ZIndex = 0, Parent = button.Parent })
	UI.corner(g, UI.Radius)
	button.ZIndex = 2
end

-- new things arrive: they slide 8 px and are simply there afterwards
function Kit.arrive(frame: any, dx: number?, dy: number?)
	local at = frame.Position
	frame.Position = at + UDim2.fromOffset(dx or 0, dy or 0)
	UI.tween(frame, UI.Motion.Panel, { Position = at })
end

function Kit.clear(frame: any)
	for _, child in ipairs(frame:GetChildren()) do
		if child:IsA("GuiObject") then child:Destroy() end
	end
end

-- the key that uses the ability in a slot, as it is printed on this keyboard
function Kit.abilityKey(slot: number): string
	local keys = require(script.Parent:WaitForChild("ProgressionConfig")) :: any
	if UI.isTouch() then return tostring(slot) end
	if UI.isGamepad() then return keys.Abilities.PadNames[slot] end
	local name = keys.Abilities.Keys[slot]
	if name == "LeftAlt" then return "Alt" end
	local service = game:GetService("UserInputService")
	local ok, printed = pcall(service.GetStringForKeyCode, service, (Enum.KeyCode :: any)[name])
	return ok and type(printed) == "string" and printed ~= "" and string.upper(printed) or name
end
function Kit.count(n: number, one: string, many: string): string return n .. " " .. (n == 1 and one or many) end

return Kit
