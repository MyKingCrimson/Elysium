-- Elysium: Ringbearers — the Crafting skill's rhythm minigame (client)
-- Put this ModuleScript in ReplicatedStorage.Craft, named "RhythmGame".
--
-- RhythmGame.play(opts) -> raw inputs (yields until the run ends)
--   opts = { parent = Frame, map = RhythmMap.build(...), itemId = string,
--            steps = { "Cut", "Stitch", ... }, reduceFlashing = bool, title = string }
-- Hit circles with closing approach rings; sliders (hold and follow the ball)
-- and spinners (hold and spin) at higher difficulty. Perfect / Great / Good /
-- Miss, a combo counter, a short procedural beat. The item assembles beside
-- the field as notes land: each hit adds a step.
-- Input: mouse / touch direct (Z and X also press at the cursor); gamepad: an
-- assisted cursor that leans toward the next note, A or R2 to press.
-- Only raw input goes back: the server scores the run (RhythmMap.score).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Craft = script.Parent
local RM = require(Craft:WaitForChild("RhythmMap"))
local R = require(Craft:WaitForChild("RecipeConfig"))
local ItemPreview = require(Craft:WaitForChild("ItemPreview"))
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local Rh = R.Rhythm

local G = {}

local JCOLOR = {
	-- verdicts step down the ink ramp; Perfect is not gold (gold waits for the grade)
	Perfect = UI.Color.Ink, Great = UI.Color.InkSoft,
	Good = UI.Color.InkFaint, Miss = UI.Color.Alarm,
}

local function playSound(id, speed, volume)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.PlaybackSpeed = speed or 1
	s.Volume = volume or 0.4
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 3)
end

local function circle(parent, d, color, z)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(d, d)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = z or 2
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	f.Parent = parent
	return f
end

function G.play(opts)
	local map = opts.map
	local p = map.params
	local reduce = opts.reduceFlashing == true
	local A = RM.ASPECT
	local player = Players.LocalPlayer

	-- layout: the playfield in the middle, the item assembling on the left
	local screen = Instance.new("Frame")
	screen.Name = "Rhythm"
	screen.Size = UDim2.fromScale(1, 1)
	screen.BackgroundColor3 = UI.Color.Bg
	screen.BackgroundTransparency = 0.25
	screen.BorderSizePixel = 0
	screen.ZIndex = 1
	screen.Parent = opts.parent

	local field = Instance.new("Frame")
	field.Name = "Field"
	field.AnchorPoint = Vector2.new(0.5, 0.5)
	field.Position = UDim2.fromScale(0.56, 0.52)
	field.Size = UDim2.fromScale(0.62, 0.72)
	field.BackgroundColor3 = UI.Color.Panel
	field.BackgroundTransparency = 0.2
	field.BorderSizePixel = 0
	field.ClipsDescendants = false
	field.Parent = screen
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = A
	ar.Parent = field
	UI.corner(field, 6)
	local glow = UI.stroke(field, UI.Color.Accent, 2, 0.6)

	local side = UI.panel({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.03, 0.52), Size = UDim2.fromScale(0.19, 0.5), Parent = screen })
	UI.text("Caption", opts.title or "Crafting", { Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 16), Parent = side })
	local preview = ItemPreview.viewport(side, { position = UDim2.fromOffset(0, 30), size = UDim2.new(1, 0, 1, -110) })
	preview:set(opts.itemId)
	preview:reveal(0)
	local stepLabel = UI.text("Subheading", "Ready", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -50), Size = UDim2.new(1, -28, 0, 26), Parent = side })
	local progBack = UI.bar(UI.Color.InkSoft, 8, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -20), Size = UDim2.new(1, -28, 0, 8), Parent = side })

	progBack.set(0)
	local comboLabel = UI.text("Title", "", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.25, 0, 0.97, 0), Size = UDim2.fromOffset(300, 50), Parent = screen })
	local accLabel = UI.text("Number", "100.00%", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.97, 0, 0.04, 0), Size = UDim2.fromOffset(200, 24), TextXAlignment = Enum.TextXAlignment.Right, Parent = screen })
	local hint = UI.text("Caption", UI.isGamepad() and "A or R2 to hit · hold through sliders · spin the stick on spinners"
		or (UI.isTouch() and "Tap as the ring meets the circle · hold and follow sliders · spin on spinners"
		or "Click (or Z / X) as the ring meets the circle · hold and follow sliders · spin on spinners"),
		{ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.56, 0, 0.06, 0), Size = UDim2.fromOffset(900, 16), TextXAlignment = Enum.TextXAlignment.Center, Parent = screen })
	local timeBar = UI.bar(UI.Color.InkFaint, 4, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.56, 0, 0.1, 0), Size = UDim2.new(0.62, 0, 0, 4), Parent = screen })

	-- cursor (gamepad / touch feedback)
	local cursor = circle(screen, 18, UI.Color.Ink, 20)
	cursor.BackgroundTransparency = 0.3
	cursor.Visible = UI.isGamepad()

	local function fieldPx() return field.AbsolutePosition, field.AbsoluteSize end
	local function toField(sx, sy)
		local pos, size = fieldPx()
		return (sx - pos.X) / math.max(1, size.Y), (sy - pos.Y) / math.max(1, size.Y)
	end
	local function toScreenScale(x, y) return UDim2.fromScale(x / A, y) end
	local function rpx() return field.AbsoluteSize.Y * map.radius * 2 end

	-- notes' UI, built just before they appear
	local ui = {}
	local judged = {}
	local state = {
		presses = {}, releases = {}, samples = {}, held = false, combo = 0, maxCombo = 0, points = 0, count = 0, hits = 0,
		gx = A / 2, gy = 0.5, lastSample = -1,
	}
	local t0 = os.clock()
	local function now() return os.clock() - t0 end

	local function particles(x, y, color, n)
		n = reduce and math.min(n, 3) or n
		for _ = 1, n do
			local d = circle(field, math.random(4, 9), color, 6)
			d.Position = toScreenScale(x, y)
			local a = math.random() * math.pi * 2
			local r = 0.04 + math.random() * 0.06
			UI.tween(d, 0.45, { Position = toScreenScale(x + math.cos(a) * r, y + math.sin(a) * r), BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
			Debris:AddItem(d, 0.5)
		end
	end

	local function popText(x, y, text, color, size)
		local t = UI.text("Subheading", text, { AnchorPoint = Vector2.new(0.5, 0.5), Position = toScreenScale(x, y - 0.06), Size = UDim2.fromOffset(160, 26),
			TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = color, ZIndex = 8, Parent = field })
		if size then t.TextSize = size end
		UI.tween(t, 0.6, { Position = toScreenScale(x, y - 0.11), TextTransparency = 1 }, Enum.EasingStyle.Quad)
		Debris:AddItem(t, 0.65)
	end

	local function crack()
		-- a miss: a small crack on the work, never harsh
		local c = Instance.new("Frame")
		c.AnchorPoint = Vector2.new(0.5, 0.5)
		c.Position = UDim2.fromScale(0.35 + math.random() * 0.3, 0.3 + math.random() * 0.3)
		c.Size = UDim2.new(0.25, 0, 0, 2)
		c.Rotation = math.random(-50, 50)
		c.BackgroundColor3 = UI.Color.Bg
		c.BackgroundTransparency = 0.2
		c.BorderSizePixel = 0
		c.ZIndex = 5
		c.Parent = preview.vp
		UI.tween(c, 1.2, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		Debris:AddItem(c, 1.3)
	end

	local function award(j, x, y)
		state.count += 1
		state.points += Rh.Points[j]
		if j == "Miss" then
			if state.combo >= 5 then popText(x, y, "combo lost", UI.Color.Muted) end
			state.combo = 0
			playSound(R.Sounds.Miss, 0.6, 0.18)
			crack()
		else
			state.combo += 1
			state.hits += 1
			state.maxCombo = math.max(state.maxCombo, state.combo)
			local step = R.Scale[math.min(#R.Scale, 1 + math.floor(state.combo / 4))]
			playSound(R.Sounds.Hit, 2 ^ (step / 12), 0.35)
			particles(x, y, JCOLOR[j], j == "Perfect" and 10 or 6)
			-- the item takes another step
			local steps = opts.steps or { "Shape", "Fit" }
			stepLabel.Text = steps[(state.hits - 1) % #steps + 1]
			preview:reveal(state.hits / math.max(1, #map.notes))
			progBack.set(state.hits / math.max(1, #map.notes))
			preview:pulse()
			for _, m in ipairs(Rh.Milestones) do
				if state.combo == m then
					popText(A / 2, 0.5, m .. " in a row", UI.Color.InkSoft, 28)
					playSound(R.Sounds.Reveal, 1.5, 0.4)
					if not reduce then
						local ring = circle(field, 10, UI.Color.Accent, 3)
						ring.BackgroundTransparency = 0.6
						ring.Position = UDim2.fromScale(0.5, 0.5)
						UI.tween(ring, 0.6, { Size = UDim2.fromOffset(field.AbsoluteSize.Y, field.AbsoluteSize.Y), BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
						Debris:AddItem(ring, 0.7)
					end
				end
			end
		end
		popText(x, y, j, JCOLOR[j])
		comboLabel.Text = state.combo > 1 and (state.combo .. "×") or ""
		accLabel.Text = ("%.2f%%"):format(state.points / (Rh.Points.Perfect * math.max(1, state.count)) * 100)
		-- glow rises with the combo (held back with reduce flashing)
		local g = math.clamp(state.combo / 30, 0, 1)
		glow.Transparency = reduce and 0.6 or (0.6 - g * 0.5)
		glow.Thickness = reduce and 2 or (2 + g * 3)
	end

	local function judgePress(t, x, y)
		local hitR = map.radius * Rh.HitSlack
		for i, n in ipairs(map.notes) do
			if not judged[i] and (n.kind == "circle" or n.kind == "slider") and not (n.kind == "slider" and judged["h" .. i]) then
				local e = t - n.t
				if e > p.good then continue end
				if e < -p.good then break end
				if math.sqrt((x - n.x) ^ 2 + (y - n.y) ^ 2) <= hitR then
					local j = RM.judge(p, e)
					if n.kind == "circle" then
						judged[i] = j
						award(j, n.x, n.y)
						if ui[i] then ui[i].root:Destroy() ui[i] = nil end
					else
						judged["h" .. i] = j -- the slide decides the rest
						particles(n.x, n.y, JCOLOR[j], 4)
					end
					return
				end
			end
		end
	end

	local function press(sx, sy)
		local t = now()
		local x, y = toField(sx, sy)
		if #state.presses > 0 and t - state.presses[#state.presses][1] < Rh.MinClickGap then return end
		table.insert(state.presses, { t, x, y })
		state.held = true
		judgePress(t, x, y)
	end
	local function release()
		if not state.held then return end
		state.held = false
		table.insert(state.releases, now())
	end

	-- the pointer in screen pixels
	local inset = GuiService:GetGuiInset()
	local touchPos
	local function pointer()
		if UI.isGamepad() then
			local pos, size = fieldPx()
			return pos.X + state.gx * size.Y, pos.Y + state.gy * size.Y
		end
		if touchPos then return touchPos.X, touchPos.Y end
		local m = UserInputService:GetMouseLocation()
		return m.X, m.Y
	end

	-- input
	local conns = {}
	table.insert(conns, UserInputService.InputBegan:Connect(function(input)
		local ut = input.UserInputType
		if ut == Enum.UserInputType.MouseButton1 then
			local x, y = pointer()
			press(x, y)
		elseif ut == Enum.UserInputType.Touch then
			touchPos = Vector2.new(input.Position.X, input.Position.Y + inset.Y)
			press(touchPos.X, touchPos.Y)
		elseif input.KeyCode == Enum.KeyCode.Z or input.KeyCode == Enum.KeyCode.X then
			local x, y = pointer()
			press(x, y)
		end
	end))
	table.insert(conns, UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			touchPos = Vector2.new(input.Position.X, input.Position.Y + inset.Y)
		end
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(input)
		local ut = input.UserInputType
		if ut == Enum.UserInputType.MouseButton1 or ut == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.Z or input.KeyCode == Enum.KeyCode.X then
			release()
		end
	end))
	ContextActionService:BindActionAtPriority("RhythmPad", function(_, st)
		if st == Enum.UserInputState.Begin then
			local x, y = pointer()
			press(x, y)
		elseif st == Enum.UserInputState.End then
			release()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 70, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonR2)
	-- the camera and character stay put while the field takes the mouse
	ContextActionService:BindActionAtPriority("RhythmBlock", function() return Enum.ContextActionResult.Sink end, false,
		Enum.ContextActionPriority.High.Value + 69, Enum.KeyCode.Space, Enum.KeyCode.ButtonB)

	-- the beat: kick on the beat, hat on the off-beat, snare on 2 and 4
	local beatIdx = 0
	local rng = Random.new(map.seed + 7)
	local fills = {}
	for b = 0, 200 do fills[b] = rng:NextNumber() < 0.18 end

	local done = false
	local finished = Instance.new("BindableEvent")
	local function build(i, n)
		local root = Instance.new("Frame")
		root.BackgroundTransparency = 1
		root.Size = UDim2.fromScale(1, 1)
		root.ZIndex = 2
		root.Parent = field
		local e = { root = root }
		local d = rpx()
		if n.kind == "spinner" then
			local big = circle(root, field.AbsoluteSize.Y * 0.7, UI.Color.Panel2, 2)
			big.Position = UDim2.fromScale(0.5, 0.5)
			big.BackgroundTransparency = 0.3
			UI.stroke(big, UI.Color.Accent, 3, 0.2)
			local meter = circle(root, 10, UI.Color.Accent, 3)
			meter.Position = UDim2.fromScale(0.5, 0.5)
			meter.BackgroundTransparency = 0.4
			local lab = UI.text("Heading", "Spin", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(200, 30),
				TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = root })
			e.big, e.meter, e.label = big, meter, lab
			e.spin, e.lastA = 0, nil
		else
			if n.kind == "slider" then
				-- the path as a row of beads, and the ball to follow
				local pts = {}
				local steps = 18
				for s = 0, steps do
					local bx, by = RM.ballAt(n, n.t + (n.t2 - n.t) * s / steps)
					local bead = circle(root, d * 0.75, UI.Color.Panel2, 2)
					bead.Position = toScreenScale(bx, by)
					bead.BackgroundTransparency = 0.25
					table.insert(pts, bead)
				end
				local tail = circle(root, d * 0.8, UI.Color.Line, 2)
				local ex, ey = RM.ballAt(n, n.t2)
				tail.Position = toScreenScale(ex, ey)
				e.ball = circle(root, d * 0.9, UI.Color.AccentHi, 5)
				e.ball.Visible = false
				e.follow = circle(root, d * Rh.FollowRadius, UI.Color.Accent, 4)
				e.follow.BackgroundTransparency = 1
				UI.stroke(e.follow, UI.Color.Accent, 2, 0.4)
				e.follow.Visible = false
			end
			local head = circle(root, d, UI.Color.Accent, 3)
			head.Position = toScreenScale(n.x, n.y)
			UI.stroke(head, UI.Color.Ink, 2, 0)
			local num = UI.text("Number", tostring(((i - 1) % 9) + 1), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = UI.Color.Bg, ZIndex = 4, Parent = head })
			num.TextSize = math.max(12, d * 0.45)
			local ring = circle(root, d * 3, UI.Color.Accent, 3)
			ring.BackgroundTransparency = 1
			ring.Position = toScreenScale(n.x, n.y)
			UI.stroke(ring, UI.Color.AccentHi, 3, 0)
			e.head, e.ring = head, ring
		end
		ui[i] = e
		return e
	end

	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		if done then return end
		local t = now()
		-- beat track
		while Rh.LeadIn + beatIdx * map.beat * 0.5 <= t + 0.02 do
			local half = beatIdx % 2 == 1
			local bar = beatIdx % 8
			if not half then
				playSound(R.Sounds.Kick, 1.1, 0.22)
				if bar == 2 or bar == 6 then playSound(R.Sounds.Snare, 1.6, 0.08) end
			else
				playSound(R.Sounds.Hat, 1.8, 0.07)
				if fills[math.floor(beatIdx / 2) % 200] then playSound(R.Sounds.Kick, 1.25, 0.12) end
			end
			beatIdx += 1
		end
		timeBar.set(math.clamp(1 - t / map.length, 0, 1))
		-- gamepad assisted cursor: the stick moves it, and it leans toward the next note
		if UI.isGamepad() then
			cursor.Visible = true
			local stick = Vector2.zero
			for _, st in ipairs(UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1)) do
				if st.KeyCode == Enum.KeyCode.Thumbstick1 then stick = Vector2.new(st.Position.X, -st.Position.Y) end
			end
			local spinning
			for i, n in ipairs(map.notes) do
				if n.kind == "spinner" and t >= n.t and t <= n.t2 and not judged[i] then spinning = n break end
			end
			if spinning and stick.Magnitude > 0.4 then
				-- spinners: the stick's direction is the cursor around the centre
				local u = stick.Unit
				state.gx, state.gy = A / 2 + u.X * 0.25, 0.5 + u.Y * 0.25
			else
				if stick.Magnitude > 0.15 then
					state.gx = math.clamp(state.gx + stick.X * dt * 1.4, 0, A)
					state.gy = math.clamp(state.gy + stick.Y * dt * 1.4, 0, 1)
				end
				local target
				for i, n in ipairs(map.notes) do
					if not judged[i] and n.kind ~= "spinner" then
						if n.kind == "slider" and judged["h" .. i] and t <= n.t2 then
							target = { RM.ballAt(n, t) }
						elseif not judged["h" .. i] and n.t - t < p.approach + 0.2 then
							target = { n.x, n.y }
						end
						if target then break end
					end
				end
				if target then
					local k = math.min(1, dt * 7)
					state.gx += (target[1] - state.gx) * k
					state.gy += (target[2] - state.gy) * k
				end
			end
			local pos, size = fieldPx()
			cursor.Position = UDim2.fromOffset(pos.X + state.gx * size.Y, pos.Y + state.gy * size.Y)
		else
			cursor.Visible = false
		end
		-- samples while a slider or spinner is live and the button is held
		local live = false
		for _, n in ipairs(map.notes) do
			if n.kind ~= "circle" and t >= n.t - 0.05 and t <= n.t2 then live = true break end
			if n.t > t + 1 then break end
		end
		if live and state.held and t - state.lastSample >= 1 / RM.SAMPLE_RATE then
			local sx, sy = pointer()
			local x, y = toField(sx, sy)
			table.insert(state.samples, { t, x, y })
			state.lastSample = t
		end
		-- notes
		for i, n in ipairs(map.notes) do
			if judged[i] then continue end
			local appear = n.t - p.approach
			if t < appear then break end
			local e = ui[i] or build(i, n)
			local endT = (n.kind == "circle") and (n.t + p.good) or n.t2
			if n.kind == "spinner" then
				if t >= n.t then
					if state.held then
						local sx, sy = pointer()
						local x, y = toField(sx, sy)
						local a = math.atan2(y - 0.5, x - A / 2)
						if e.lastA then
							local da = a - e.lastA
							if da > math.pi then da -= 2 * math.pi elseif da < -math.pi then da += 2 * math.pi end
							e.spin += math.abs(da)
							if math.abs(da) > 0.05 and math.random() < 0.2 then playSound(R.Sounds.Spin, 1 + e.spin / 30, 0.12) end
						end
						e.lastA = a
					else
						e.lastA = nil
					end
					local need = p.spinRate * (n.t2 - n.t) * 2 * math.pi
					local f = math.clamp(e.spin / need, 0, 1)
					local s = field.AbsoluteSize.Y * 0.7 * f
					e.meter.Size = UDim2.fromOffset(s, s)
					e.big.Rotation = math.deg(e.spin)
					e.label.Text = f >= 1 and "Clear" or "Spin"
				end
				if t > endT then
					local ratio = e.spin / (2 * math.pi) / math.max(0.5, p.spinRate * (n.t2 - n.t))
					local j = ratio >= 1 and "Perfect" or (ratio >= 0.75 and "Great" or (ratio >= 0.5 and "Good" or "Miss"))
					judged[i] = j
					award(j, A / 2, 0.5)
					e.root:Destroy()
					ui[i] = nil
				end
			else
				-- approach ring closes onto the circle
				if e.ring then
					local k = math.clamp((n.t - t) / p.approach, 0, 1)
					local d = rpx()
					e.ring.Size = UDim2.fromOffset(d * (1 + 2 * k), d * (1 + 2 * k))
					e.ring.Visible = t < n.t + 0.05
					local fade = math.clamp((t - appear) / 0.2, 0, 1)
					e.head.BackgroundTransparency = 1 - fade
				end
				if n.kind == "slider" and t >= n.t then
					local bx, by = RM.ballAt(n, t)
					e.ball.Visible = true
					e.ball.Position = toScreenScale(bx, by)
					e.follow.Visible = state.held
					e.follow.Position = e.ball.Position
					if e.head then e.head.Visible = false end
				end
				if t > endT then
					if n.kind == "circle" then
						judged[i] = "Miss"
						award("Miss", n.x, n.y)
					else
						-- the slide: same rule the server uses
						local head = judged["h" .. i] or "Miss"
						local expect = math.max(1, math.floor((n.t2 - n.t) * RM.EXPECT_RATE))
						local inside = 0
						for _, s in ipairs(state.samples) do
							if s[1] >= n.t and s[1] <= n.t2 then
								local bx, by = RM.ballAt(n, s[1])
								if math.sqrt((s[2] - bx) ^ 2 + (s[3] - by) ^ 2) <= map.radius * Rh.FollowRadius then inside += 1 end
							end
						end
						local follow = math.min(1, inside / expect)
						local j
						if head == "Miss" then j = follow >= Rh.FollowGreat and "Good" or "Miss"
						elseif follow >= Rh.FollowGreat then j = head
						elseif follow >= Rh.FollowGood then j = RM.Down[head]
						else j = "Miss" end
						judged[i] = j
						local ex, ey = RM.ballAt(n, n.t2)
						award(j, ex, ey)
					end
					e.root:Destroy()
					ui[i] = nil
				end
			end
		end
		if t > map.length + 0.25 then
			done = true
			finished:Fire()
		end
	end)

	finished.Event:Wait()
	conn:Disconnect()
	for _, c in ipairs(conns) do c:Disconnect() end
	ContextActionService:UnbindAction("RhythmPad")
	ContextActionService:UnbindAction("RhythmBlock")
	if state.held then table.insert(state.releases, now()) end
	preview:reveal(1)
	task.delay(0.3, function()
		preview:destroy()
		screen:Destroy()
	end)
	return {
		presses = state.presses, releases = state.releases, samples = state.samples,
	}, { maxCombo = state.maxCombo, accuracy = state.points / (Rh.Points.Perfect * math.max(1, #map.notes)) }
end

return G
