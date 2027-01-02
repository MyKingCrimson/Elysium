--!strict
-- Purpose: the plate of whoever steers: her name and sail, loading or ready, the wind, her hull; in a great whirlpool the larger plate with the arrow that shows the way out.
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, ShipWhirl, ShipFleet), ElysiumUI.
-- Public: ShipHud.build(), .draw(ship?, s, now, dt), s = { sail, battery, readyAt, aiming, facing (the camera's course) }; ship nil hides it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipWhirl = require(Ships:WaitForChild("ShipWhirl")) :: any
local ShipFleet = require(Ships:WaitForChild("ShipFleet")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local ShipHud = {}
local wind = ShipFleet.wind
local hud: any

local PLATE = { Whirl = 2, WhirlTouch = 1.3, Beside = 210, Up = -90, Arrow = 72, Turn = 6 } -- in a whirlpool: how much larger the plate is, points beside the middle of the screen and above its foot, the arrow and how quickly it turns (1/s)

local function buildPlate(name: string, k: number, props: any): any
	local at = UI.isTouch() and UDim2.new(0, 16, 0, 64) or props.Position
	local plate = UI.panel({ Name = name, Size = UDim2.fromOffset(props.Width, 80 * k), Position = props.whirl and at or props.Position, AnchorPoint = props.whirl and UI.isTouch() and Vector2.zero or props.AnchorPoint, Parent = props.Parent }, { plate = true })
	UI.padding(plate, 10 * k, 14 * k)
	local left = props.whirl and (PLATE.Arrow + 14) or 0
	local function line(kind: string, x: number, wide: number, y: number, more: any?): any
		local label = UI.text(kind, "", { Size = UDim2.new(wide, -left * wide, 0, 18 * k), Position = UDim2.new(x, left * (1 - x), 0, y * k), Parent = plate })
		label.TextSize *= k
		for key, value in more or {} do
			label[key] = value
		end
		return label
	end
	return {
		frame = plate, title = line("HudValue", 0, 1, 0),
		bar = UI.bar(UI.Color.Ink, 6 * k, { Size = UDim2.new(1, -left, 0, 6 * k), Position = UDim2.fromOffset(left, 24 * k), Parent = plate }),
		note = line("HudLabel", 0, 0.6, 38), blow = line("HudLabel", 0.6, 0.4, 38, { TextXAlignment = Enum.TextXAlignment.Right }),
	}
end

-- an arrow of three strokes; it turns as one
local function buildArrow(parent: Instance): any
	local arrow = UI.new("Frame", { Name = "WayOut", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(PLATE.Arrow, PLATE.Arrow), Parent = parent })
	for _, stroke in { { 0, 0, 60, 0 }, { -11, -18, 32, 40 }, { 11, -18, 32, -40 } } do
		UI.new("Frame", { BorderSizePixel = 0, BackgroundColor3 = UI.Color.Alarm, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, stroke[1], 0.5, stroke[2]), Size = UDim2.fromOffset(6, stroke[3]), Rotation = stroke[4], Parent = arrow })
	end
	return arrow
end

function ShipHud.build()
	local screen, gui = UI.screen("ShipHud", 6)
	local k = UI.isTouch() and PLATE.WhirlTouch or PLATE.Whirl
	local calm = buildPlate("Ship", 1, { Width = 348, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -140), Parent = screen })
	local race = buildPlate("Whirlpool", k, { whirl = true, Width = 300 * k, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -PLATE.Beside, 1, PLATE.Up), Parent = screen })
	race.arrow, race.turned, race.frame.Visible = buildArrow(race.frame), 0, false
	hud = { gui = gui, calm = calm, race = race, shown = "" }
	gui.Enabled = false
end

-- texts change on events, not every frame: only when what they say changes
function ShipHud.draw(ship: any, at: any, now: number, dt: number)
	if hud.gui.Enabled ~= (ship ~= nil) then
		hud.gui.Enabled = ship ~= nil
	end
	if not ship then
		return
	end
	local b = at.battery
	local left = b and math.max(0, at.readyAt - now) or 0
	local set = ShipConfig.stageName(ship.hull, at.sail)
	local every = at.sail == ShipConfig.MostSail
	if every and ship.predict.sim.sail < ShipConfig.MostSail - 1 + 0.05 then
		set = ShipConfig.stageName(ship.hull, ShipConfig.MostSail - 1) -- she only carries it out of a fight, with enough hands
	end
	local state = not next(ShipConfig.hull(ship.hull).batteries) and "No bows aboard" or not b and (ShipConfig.hull(ship.hull).batteries.port and "Look to a side or astern to aim" or "Look ahead or astern to aim") or left > 0 and string.format("Loading %.0f", math.ceil(left)) or "Ready"
	local p, w = ship.predict.pose, wind()
	local along = -(w.x * math.sin(p.yaw) + w.z * math.cos(p.yaw)) -- 1: it blows where she goes
	local blow = ShipConfig.hull(ship.hull).rowed and "Two oars" or along > 0.6 and "Wind behind" or along > -0.35 and "Wind on the beam" or "Into the wind"
	local r, foam, sx, sz = nil, 0, 0, 0
	local sea = ship.water.hull
	if sea.whirl then
		r, foam, sx, sz = sea.whirl(p.x, p.z, now)
	end
	local plate, tone, lost = hud.calm, UI.Color.InkSoft, false
	if r then
		-- in a whirlpool the captain needs three things: is she winning, what lies under her, and which way is out
		plate = hud.race
		local w0 = hud.whirl
		if not w0 or now - w0.at > 3 then
			w0 = { at = now, r = r, gain = 0 }
			hud.whirl = w0
		elseif now - w0.at > 0.5 then
			w0.gain += ((r - w0.r) / (now - w0.at) - w0.gain) * 0.4
			w0.at, w0.r = now, r
		end
		if left <= 0 and not at.aiming then
			state = w0.gain > 1.5 and "Winning clear" or w0.gain > -1.5 and "Holding her own" or "Losing ground"
		end
		lost = w0.gain <= -1.5
		blow = foam > 0.5 and "White water" or "Dark water"
		if lost then
			local turn = -math.deg(ShipWhirl.near(ShipWhirl.course(sx, sz, foam), at.facing)) -- up: straight ahead in the picture
			hud.race.turned += ((turn - hud.race.turned + 180) % 360 - 180) * (1 - math.exp(-PLATE.Turn * dt))
			hud.race.arrow.Rotation = math.round(hud.race.turned)
		end
	end
	if state == "Losing ground" then
		tone = UI.Color.Alarm
	end
	local key = set .. state .. blow .. math.round(ship.health) .. (r and "w" or "") .. (lost and "l" or "")
	if key == hud.shown then
		return
	end
	hud.shown = key
	hud.calm.frame.Visible, hud.race.frame.Visible, hud.race.arrow.Visible = not r, r ~= nil, lost
	plate.title.Text = ShipConfig.hull(ship.hull).name .. "  ·  " .. set
	plate.note.Text, plate.note.TextColor3 = state, tone
	plate.blow.Text = blow
	plate.bar.set(ship.health / ship.maxHealth)
end

return ShipHud
