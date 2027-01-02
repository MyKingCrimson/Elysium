--!strict
-- Purpose: the crew of players in the ship's book (who stands where, ranks, sending somebody to a post) and the card of whoever asks to sign on.
-- Dependencies: ReplicatedStorage.Ships (Muster, ShipClient, ShipStation), ElysiumUI.
-- Public: MusterClient.start(), .page(body, kit), .any() -> boolean (is there a roll to show).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Ships = script.Parent :: any
local Muster = require(Ships:WaitForChild("Muster")) :: any
local ShipClient = require(Ships:WaitForChild("ShipClient")) :: any
local ShipStation = require(Ships:WaitForChild("ShipStation")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local C = UI.Color
local U, off, V2 = UDim2.new, UDim2.fromOffset, Vector2.new
local ROW, RIGHT = Enum.FillDirection.Horizontal, Enum.TextXAlignment.Right
local WAIT = 40 -- seconds the card stands: a little less than the question lives on the server

local MusterClient = {}
local picked: number? = nil -- the sailor being sent to a post
local card: any
local asking: { { id: number, name: string, till: number } } = {}

function MusterClient.any(): boolean
	return ShipStation.muster() ~= nil
end

local function who(userId: number): string
	for _, s in ShipStation.muster().roll do
		if s.id == userId then
			return s.id == Players.LocalPlayer.UserId and "You" or s.name
		end
	end
	return "Somebody"
end

---------------------------------------------------------------------- the page

-- kit: { column, scroller, wrap, render } of CompanyClient, so both write the same book.
function MusterClient.page(body: any, kit: any)
	local m = ShipStation.muster()
	local ship = ShipClient.ship()
	if not m or not ship then
		kit.wrap("Lede", "Posts are filled at sea. Go aboard with your people first.", kit.column(body, off(0, 20), U(1, 0, 0, 0), 8), 1)
		return
	end
	local rank = ShipStation.rank()
	local captain, commands = rank == "captain", rank == "captain" or rank == "mate"
	local left = kit.column(body, off(0, 0), off(392, 640), 6)
	UI.text("Eyebrow", picked and who(picked) .. " goes to" or "Posts", { LayoutOrder = 0, Parent = left })
	for i, id in Muster.Order do
		local def = Muster.Posts[id]
		if Muster.post(ship.hull, id) then
			local holder = m.at[id]
			local row = UI.panel({ Size = U(1, 0, 0, 56), LayoutOrder = i, Parent = left }, { raised = holder ~= nil })
			UI.text("CardTitle", def.name, { Position = off(12, 8), Size = off(150, 20), Parent = row })
			UI.text("Small", holder and who(holder) or def.hired, { Position = off(12, 30), Size = off(230, 18), TextColor3 = holder and C.Ink or C.InkFaint, Parent = row })
			if picked and id ~= "helm" and not holder then
				UI.button("Send", function()
					ShipClient.send("call", picked, id)
					picked = nil
					kit.render()
				end, { Position = U(1, -92, 0, 11), Size = off(80, 34), Parent = row })
			elseif holder then
				UI.text("Flag", holder == Players.LocalPlayer.UserId and "Your post" or "Held", { Position = U(1, -112, 0, 0), Size = off(100, 56), TextXAlignment = RIGHT, TextColor3 = C.InkSoft, Parent = row })
			end
		end
	end
	local right = kit.scroller(body, off(412, 0), U(1, -412, 1, 0), 8)
	UI.text("Eyebrow", "On the roll", { LayoutOrder = 0, Parent = right })
	for i, s in m.roll do
		local mine = s.id == Players.LocalPlayer.UserId
		local tools = captain and not mine or mine and not captain
		local row = UI.panel({ Size = U(1, -8, 0, commands and not mine and 96 or tools and 96 or 52), LayoutOrder = i, Parent = right }, { raised = true })
		UI.text("CardTitle", s.name, { Position = off(12, 8), Size = U(1, -110, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
		UI.text("Flag", Muster.Ranks[s.rank], { Position = U(1, -102, 0, 8), Size = off(90, 20), TextXAlignment = RIGHT, TextColor3 = C.InkSoft, Parent = row })
		UI.text("Small", s.rank == "captain" and "Two shares, and pays for the ship" or "One share of what she takes", { Position = off(12, 28), Size = U(1, -24, 0, 18), Parent = row })
		local buttons = UI.new("Frame", { BackgroundTransparency = 1, Position = off(12, 54), Size = U(1, -24, 0, 32), Parent = row })
		UI.list(buttons, 6, ROW)
		if commands and not mine then
			UI.button(picked == s.id and "Never mind" or "Send", function()
				picked = picked ~= s.id and s.id or nil
				kit.render()
			end, { Size = off(picked == s.id and 104 or 64, 32), Parent = buttons })
		end
		if captain and not mine then
			UI.button(s.rank == "mate" and "Crew" or "Mate", function()
				ShipClient.send("rank", s.id, s.rank == "mate" and "hand" or "mate")
			end, { Size = off(68, 32), Parent = buttons })
		end
		if tools then
			UI.button(mine and "Leave the crew" or "Strike off", function()
				ShipClient.send("dismiss", s.id)
			end, { Size = off(mine and 136 or 96, 32), Parent = buttons })
		end
	end
	for i, a in commands and m.asks or {} do
		local row = UI.panel({ Size = U(1, -8, 0, 88), LayoutOrder = 100 + i, Parent = right }, { raised = true })
		UI.text("CardTitle", a.name .. " asks to sign on", { Position = off(12, 8), Size = U(1, -24, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
		local buttons = UI.new("Frame", { BackgroundTransparency = 1, Position = off(12, 42), Size = U(1, -24, 0, 34), Parent = row })
		UI.list(buttons, 6, ROW)
		UI.button("Take them on", function()
			ShipClient.send("answer", a.id, true)
		end, { Size = off(128, 34), Parent = buttons }, "primary")
		UI.button("Not today", function()
			ShipClient.send("answer", a.id, false)
		end, { Size = off(104, 34), Parent = buttons })
	end
	if #m.roll == 1 and #m.asks == 0 and captain then
		kit.wrap("Small", "Friends who come aboard can sign on at any post. The hands there step aside for them, and step back in when they go.", right, 90)
	end
end

---------------------------------------------------------------------- the card at the edge of the screen

local function showCard()
	local a = asking[1]
	card.gui.Enabled = a ~= nil
	if a then
		card.title.Text = a.name .. " asks to sign on"
	end
end

local function answer(yes: boolean)
	local a = table.remove(asking, 1)
	if a then
		ShipClient.send("answer", a.id, yes)
	end
	showCard()
end

local function buildCard()
	local screen, gui = UI.screen("ShipSigning", 7)
	local box = UI.panel({ Name = "Signing", AnchorPoint = V2(1, 0.5), Position = U(1, -UI.Size.HudMargin, 0.5, 0), Size = off(300, 116), Parent = screen }, { plate = true })
	UI.padding(box, 14, 16)
	local title = UI.text("CardTitle", "", { Size = U(1, 0, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd, Parent = box })
	UI.text("Small", "They take a post and one share.", { Position = off(0, 22), Size = U(1, 0, 0, 18), Parent = box })
	UI.button("Take them on", function()
		answer(true)
	end, { Position = off(0, 52), Size = off(140, 36), Parent = box }, "primary")
	UI.button("Not today", function()
		answer(false)
	end, { Position = off(150, 52), Size = off(118, 36), Parent = box })
	if not UI.isTouch() then
		-- at the wheel the mouse steers, so two keys answer as well; a gamepad answers in the ship's book
		UI.keycap("Y", { AnchorPoint = V2(1, 0), Position = off(140, 44), Parent = box })
		UI.keycap("N", { AnchorPoint = V2(1, 0), Position = off(268, 44), Parent = box })
	end
	card = { gui = gui, title = title }
	gui.Enabled = false
end

function MusterClient.signing(userId: number, name: string)
	for _, a in asking do
		if a.id == userId then
			return
		end
	end
	table.insert(asking, { id = userId, name = name, till = os.clock() + WAIT })
	showCard()
	task.delay(WAIT, function()
		for i, a in asking do
			if a.id == userId then
				table.remove(asking, i)
				break
			end
		end
		showCard()
	end)
end

-- Somebody else may have answered in the book.
function MusterClient.changed()
	local m = ShipStation.muster()
	for i = #asking, 1, -1 do
		local still = false
		for _, a in m and m.asks or {} do
			still = still or a.id == asking[i].id
		end
		if not still then
			table.remove(asking, i)
		end
	end
	if picked and not m then
		picked = nil
	end
	showCard()
end

function MusterClient.start()
	buildCard()
	UserInputService.InputBegan:Connect(function(input, taken)
		if #asking > 0 and not taken and (input.KeyCode == Enum.KeyCode.Y or input.KeyCode == Enum.KeyCode.N) then
			answer(input.KeyCode == Enum.KeyCode.Y)
		end
	end)
end

return MusterClient
