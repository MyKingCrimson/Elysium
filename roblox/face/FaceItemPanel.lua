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
