-- Elysium: the ships' and crews' code, rewritten, for the PLAYTEST file. Edit mode, command bar. No uploads, no models, can be run again.
-- After 3-02 to 3-07 (crews, great ships, parts, water, rigging). Any of those again only after this one's undo.
--   MODE "check"    changes nothing, says what fits
--   MODE "install"  only if everything fits; the old texts are kept in ServerStorage.ShipReworkBackup
--   MODE "undo"     puts every line back and takes the new modules out
-- Built by roblox/ships/rework/build.py: do not edit.
local MODE = "install"
assert(MODE == "check" or MODE == "install" or MODE == "undo", "MODE is check, install or undo")
local KEEP = "ShipReworkBackup" -- in ServerStorage: the old text of what is written whole

-- { name in ReplicatedStorage.Ships, length and sum of the text it replaces (0 = a new module), new text }
local WHOLE: { { any } } = {
	{ "ShipGuard", 0, 0, [=[
--!strict
-- Purpose: keeps one fault from stopping the rest: runs a piece of work, says once what went wrong, lets that piece rest for a moment and tries it again. Everything beside it goes on.
-- Dependencies: none.
-- Public: ShipGuard.new(name, clock?, log?) -> guard; guard:run(key, fn, ...) -> ok, results of fn; guard:faults(key) -> faults in a row; guard:resting(key) -> boolean; guard:forget(key); guard:measure(seconds, done) adds up what each piece costs and hands over the list; guard:mark(label, since) for a stretch inside a piece.

local CFG = {
	Rest = { 0.5, 1, 2, 4, 8 }, -- seconds a piece of work rests after its first, second, ... fault in a row
	Told = 24, -- different messages written to the log for each guard; a fault that changes its words every time may not fill it
}

local ShipGuard = {}
ShipGuard.__index = ShipGuard

export type Guard = typeof(setmetatable({} :: { name: string, clock: () -> number, log: (string) -> (), rest: { [string]: { till: number, n: number } }, told: { [string]: boolean }, count: number, meter: { [string]: { spent: number, calls: number, most: number } }? }, ShipGuard))

function ShipGuard.new(name: string, clock: (() -> number)?, log: ((string) -> ())?): Guard
	return setmetatable({ name = name, clock = clock or os.clock, log = log or warn, rest = {}, told = {}, count = 0, meter = nil :: any }, ShipGuard)
end

local function tell(self: Guard, key: string, why: any)
	local text = key .. ": " .. tostring(why)
	local same = string.gsub(text, "%d+", "#") -- ship 3 and ship 4 have the same fault
	if not self.told[same] and self.count < CFG.Told then
		self.told[same] = true
		self.count += 1
		self.log(self.name .. ", " .. text .. " (this part rests and is tried again, the others go on)")
	end
end

function ShipGuard.run(self: Guard, key: string, fn: (...any) -> ...any, ...: any): (boolean, any, any, any, any)
	local r = self.rest[key]
	if r and self.clock() < r.till then
		return false
	end
	local began = self.meter and os.clock() or 0
	local ok, a, b, c, d = pcall(fn, ...)
	if self.meter then
		self:mark(key, began)
	end
	if ok then
		if r then
			self.rest[key] = nil
		end
		return true, a, b, c, d
	end
	local n = (r and r.n or 0) + 1
	self.rest[key] = { till = self.clock() + CFG.Rest[math.min(n, #CFG.Rest)], n = n }
	tell(self, key, a)
	return false
end

-- While somebody measures: what has passed since `since` (os.clock) is written down under this label. Ship 3 and ship 4 count together.
function ShipGuard.mark(self: Guard, label: string, since: number)
	local meter = self.meter
	if not meter then
		return
	end
	local spent = os.clock() - since
	local key = string.gsub(label, " %d+$", "")
	local m = meter[key]
	if not m then
		m = { spent = 0, calls = 0, most = 0 }
		meter[key] = m
	end
	m.spent += spent
	m.calls += 1
	m.most = math.max(m.most, spent)
end

-- For so many seconds; then done(list, seconds) with the dearest first: { label, seconds spent, calls, longest call }.
function ShipGuard.measure(self: Guard, seconds: number, done: ({ any }, number) -> ())
	if self.meter then
		return
	end
	self.meter = {}
	local began = self.clock()
	task.delay(seconds, function()
		local list = {}
		for label, m in self.meter :: any do
			table.insert(list, { label, m.spent, m.calls, m.most })
		end
		self.meter = nil
		table.sort(list, function(a, b)
			return a[2] > b[2]
		end)
		done(list, self.clock() - began)
	end)
end

-- How many times in a row it has failed: 0 when it works.
function ShipGuard.faults(self: Guard, key: string): number
	local r = self.rest[key]
	return r and r.n or 0
end

function ShipGuard.resting(self: Guard, key: string): boolean
	local r = self.rest[key]
	return r ~= nil and self.clock() < r.till
end

function ShipGuard.forget(self: Guard, key: string)
	self.rest[key] = nil
end

return ShipGuard
]=] },
	{ "ShipBody", 0, 0, [=[
--!strict
-- Purpose: one joined body for everything that travels with a ship. Its root is moved once a frame; what hangs on it rides along, and a piece costs something only when it moves on the deck itself.
-- Dependencies: none. Client only. The root is anchored and every piece hangs on it, so physics has nothing to do; nothing here may ever be moved by its own CFrame: that would take the whole body along.
-- Public: ShipBody.new(name, parent?) -> body { root }; body:add(part, at, moves?, on?), body:limb(name, at) -> part, body:put(part, at, near?) -> moved, body:drop(part), body:move(cf), body:destroy(); ShipBody.weld(part, to, at); ShipBody.writes (places written since the start).

local CFG = {
	Drive = "C0", -- how a piece that moves by itself is moved: "C0", or "Transform" (then seen one frame later)
	Least = 0.004, Turn = 0.0022, -- the smallest change that is written: studs, and how far the tip of an axis of length 1 has to go
}

local ShipBody = {}
ShipBody.__index = ShipBody
ShipBody.writes = 0
ShipBody.CFG = CFG

local function plain(name: string): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency = name, Vector3.one * 0.05, 1
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless = false, false, false, false, true
	return p
end

local function joint(part: BasePart, to: BasePart, at: CFrame, moves: boolean?): JointInstance
	local j = Instance.new(if moves then "Motor6D" else "Weld") :: JointInstance
	j.Name, j.C0, j.Part0, j.Part1 = "Rides", at, to, part
	j.Parent = part
	-- last: a piece without a joint would fall out of the world
	part.Massless, part.Anchored = true, false
	return j
end

-- A piece that only ever goes where another piece goes: hair on a head, a shoe on a foot. at: its place seen from that piece.
function ShipBody.weld(part: BasePart, to: BasePart, at: CFrame)
	local old = part:FindFirstChild("Rides") :: JointInstance?
	if old then
		old:Destroy()
	end
	joint(part, to, at)
end

function ShipBody.new(name: string, parent: Instance?): any
	local root = plain(name)
	root.Anchored = true
	root.Parent = parent
	return setmetatable({ root = root, joints = {} :: { [BasePart]: JointInstance }, places = {} :: { [BasePart]: CFrame } }, ShipBody)
end

-- at: in the space of the ship. moves: it will be put elsewhere time and again. on: the limb that carries it (limbs stand at the ship's own origin while they rest).
function ShipBody.add(self: any, part: BasePart, at: CFrame, moves: boolean?, on: BasePart?)
	self:drop(part)
	self.joints[part] = joint(part, on or self.root, at, moves)
	self.places[part] = at
	ShipBody.writes += 1
end

-- Something unseen that carries others: the mast with all its yards falls by moving this one thing.
function ShipBody.limb(self: any, name: string, at: CFrame?): BasePart
	local p = plain(name)
	self:add(p, at or CFrame.identity, true)
	p.Parent = self.root.Parent
	return p
end

-- near: the smallest change worth a write, in studs (a far hand may be a little late). True when it was written.
function ShipBody.put(self: any, part: BasePart, at: CFrame, near: number?): boolean
	local was: CFrame? = self.places[part]
	if not was then
		return false
	end
	local least = near or CFG.Least
	if (at.Position - was.Position).Magnitude < least then
		local turn = if near then math.max(near * 0.7, CFG.Turn) else CFG.Turn
		if (at.XVector - was.XVector).Magnitude < turn and (at.YVector - was.YVector).Magnitude < turn then
			return false
		end
	end
	local j = self.joints[part]
	if CFG.Drive == "Transform" and j:IsA("Motor6D") then
		j.Transform = j.C0:Inverse() * at
	else
		j.C0 = at
	end
	self.places[part] = at
	ShipBody.writes += 1
	return true
end

function ShipBody.drop(self: any, part: BasePart)
	local j = self.joints[part]
	if j then
		part.Anchored = true -- first: see joint()
		j:Destroy()
		self.joints[part], self.places[part] = nil, nil
	end
end

function ShipBody.move(self: any, cf: CFrame)
	self.root.CFrame = cf
	ShipBody.writes += 1
end

function ShipBody.destroy(self: any)
	table.clear(self.joints)
	table.clear(self.places)
	self.root:Destroy()
end

return ShipBody
]=] },
	{ "ShipLoad", 0, 0, [=[
--!strict
-- Purpose: how much the other ships' crews may cost: while a client cannot hold its frame rate they are drawn as if they stood farther off, and come back once there is room. The player's own ship is never touched.
-- Dependencies: none.
-- Public: ShipLoad.new(touch) -> load; load:step(dt, others) -> share (1 = everything, CFG.Least = the least); load.share.

local CFG = {
	Frame = 1 / 57, Phone = 1 / 28.5, -- seconds a frame may take: sixty a second, thirty on a phone
	Ease = 1, -- seconds over which frames are averaged
	Every = 1, Calm = 6, Wait = 90, -- seconds between two steps down; of good frames before a step up; the longest it waits when stepping up brought the trouble back
	Down = 0.12, Up = 0.06, -- of the share, each step
	Least = 0.45,
	Hitch = 0.2, -- a frame longer than this is a hiccup (loading, a window moved), not load
}

local ShipLoad = {}
ShipLoad.__index = ShipLoad

export type Load = typeof(setmetatable({} :: { share: number, mean: number, due: number, calm: number, patience: number, rose: number, clock: number, frame: number, climbing: boolean }, ShipLoad))

function ShipLoad.new(touch: boolean): Load
	local frame = touch and CFG.Phone or CFG.Frame
	return setmetatable({ share = 1, mean = frame * 0.9, due = 0, calm = 0, patience = CFG.Calm, rose = -1e9, clock = 0, frame = frame, climbing = false }, ShipLoad)
end

function ShipLoad.step(self: Load, dt: number, others: number): number
	if dt > CFG.Hitch then
		return self.share
	end
	self.clock += dt
	self.mean += (dt - self.mean) * math.min(dt / CFG.Ease, 1)
	if others == 0 then -- nobody else's crew in sight: nothing to save
		self.share, self.calm, self.patience = 1, 0, CFG.Calm
		return 1
	end
	if self.mean > self.frame then
		self.calm = 0
		if self.clock >= self.due and self.share > CFG.Least then
			self.due = self.clock + CFG.Every
			self.share, self.climbing = math.max(self.share - CFG.Down, CFG.Least), false
			if self.clock - self.rose < CFG.Calm then -- going up was too much: longer before the next try, so that nothing comes and goes
				self.patience = math.min(self.patience * 2, CFG.Wait)
			end
		end
	else
		self.calm += dt
		if self.share < 1 and self.calm > self.patience then
			if self.climbing then -- the step before this one did no harm
				self.patience = math.max(self.patience / 2, CFG.Calm)
			end
			self.climbing = true
			self.share = math.min(self.share + CFG.Up, 1)
			self.calm, self.rose = 0, self.clock
		end
	end
	return self.share
end

return ShipLoad
]=] },
	{ "ShipControls", 0, 0, [=[
--!strict
-- Purpose: the one owner of keys, mouse, camera and view aboard. The wheel and the posts borrow them; whoever borrows next gets them whole, and giving them back always puts everything back.
-- Dependencies: ElysiumUI.
-- Public: ShipControls.start(reading), .stop(), .claim(name, Spec), .release(name), .holder() -> name?, .turn(dt) -> yaw, pitch, stick, moved (radians since the last frame), .show(cf, fov?), .lookDelta() -> Vector2, .frame() (last thing in a frame).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local K = Enum.KeyCode
local PASS, SINK = Enum.ContextActionResult.Pass, Enum.ContextActionResult.Sink
local CFG = {
	Mouse = 0.0032, Pad = 2.4, PadUp = 0.6, -- radians per pixel, radians per second, and that much of it up and down
	Dead = 0.15, -- of a stick
	Fov = 70, -- what the game looks through when nobody aboard holds the camera
}

-- actions: { name, title ("" = no button on a phone), key, gamepad key? }; keeps: actions whose keyboard key still works while the ship's book is open (nil: all);
-- act(name, down); view: it also wants the mouse and the camera; lost: called when somebody else takes the controls or they are given back
export type Spec = { actions: { { any } }, keeps: { [string]: boolean }?, priority: number, view: boolean, act: (string, boolean) -> (), lost: (() -> ())? }

local ShipControls = {}
local holder: string? = nil
local spec: Spec? = nil
local cameraWas: Enum.CameraType? = nil
local swipe = Vector2.zero
local touched: RBXScriptConnection? = nil
local reading: () -> boolean = function()
	return false
end

local function action(name: string, state: Enum.UserInputState, input: InputObject?): Enum.ContextActionResult
	local now = spec
	if not now then
		return PASS
	end
	local down = state == Enum.UserInputState.Begin
	-- with the ship's book open the mouse and the gamepad belong to the book, and of the keyboard what the holder keeps
	if reading() and input and (input.UserInputType ~= Enum.UserInputType.Keyboard or now.keeps and not now.keeps[name]) then
		if not down then
			now.act(name, false) -- what was held when the book opened is let go all the same
		end
		return PASS
	end
	now.act(name, down)
	return SINK
end

local function free(): boolean -- a menu lets go of the mouse; afterwards it looks round again
	return reading() or Players.LocalPlayer:GetAttribute("MenuOpen") == true
end

local function mouse(behaviour: Enum.MouseBehavior)
	if UserInputService.MouseBehavior ~= behaviour then
		UserInputService.MouseBehavior = behaviour
	end
end

function ShipControls.holder(): string?
	return holder
end

function ShipControls.release(name: string)
	local was = spec
	if holder ~= name or not was then
		return
	end
	holder, spec = nil, nil
	for _, a in was.actions do
		ContextActionService:UnbindAction(a[1])
	end
	if was.view then
		mouse(Enum.MouseBehavior.Default)
		local eye = workspace.CurrentCamera
		if eye then
			eye.CameraType = cameraWas or Enum.CameraType.Custom
			eye.FieldOfView = CFG.Fov
		end
		cameraWas = nil
	end
	if was.lost then
		was.lost()
	end
end

function ShipControls.claim(name: string, wanted: Spec)
	if holder then
		ShipControls.release(holder)
	end
	holder, spec = name, wanted
	swipe = Vector2.zero
	if wanted.view then
		local eye = workspace.CurrentCamera
		cameraWas = eye and eye.CameraType or nil
		mouse(free() and Enum.MouseBehavior.Default or Enum.MouseBehavior.LockCenter)
	end
	local touch = UI.isTouch()
	for _, a in wanted.actions do
		local button = touch and a[2] ~= ""
		ContextActionService:BindActionAtPriority(a[1], action, button, wanted.priority, table.unpack(a, 3))
		if button then
			ContextActionService:SetTitle(a[1], a[2])
		end
	end
end

-- How far the view was turned since the last frame: the mouse, or a finger on the free part of the screen.
function ShipControls.lookDelta(): Vector2
	local d = UserInputService:GetMouseDelta() + swipe
	swipe = Vector2.zero
	return d
end

-- The same as turns, with the right stick in it; stick: the left one, to the side. Holds the mouse as long as no book or menu wants it.
function ShipControls.turn(dt: number): (number, number, number, boolean)
	mouse(free() and Enum.MouseBehavior.Default or Enum.MouseBehavior.LockCenter)
	if reading() then
		return 0, 0, 0, false
	end
	local x, lx, ly = 0, 0, 0
	for _, pad in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if pad.KeyCode == K.Thumbstick1 then
			x = math.abs(pad.Position.X) > CFG.Dead and pad.Position.X or 0
		elseif pad.KeyCode == K.Thumbstick2 and pad.Position.Magnitude > CFG.Dead then
			lx, ly = pad.Position.X, pad.Position.Y
		end
	end
	local d = ShipControls.lookDelta()
	return -d.X * CFG.Mouse - lx * CFG.Pad * dt, -d.Y * CFG.Mouse + ly * CFG.Pad * CFG.PadUp * dt, x, d.Magnitude > 0.5 or lx ~= 0 or ly ~= 0
end

-- The picture of whoever holds the controls.
function ShipControls.show(cf: CFrame, fov: number?)
	local eye = workspace.CurrentCamera
	if not eye or not spec or not spec.view then
		return
	end
	eye.CameraType = Enum.CameraType.Scriptable
	eye.CFrame = cf
	if fov then
		eye.FieldOfView = fov
	end
end

-- A finger that turned the view while nobody here looked through it is forgotten.
function ShipControls.frame()
	swipe = Vector2.zero
end

function ShipControls.start(isReading: () -> boolean)
	reading = isReading
	if not touched then
		touched = UserInputService.InputChanged:Connect(function(input, taken)
			if not taken and input.UserInputType == Enum.UserInputType.Touch then
				swipe += Vector2.new(input.Delta.X, input.Delta.Y)
			end
		end)
	end
end

function ShipControls.stop()
	if holder then
		ShipControls.release(holder)
	end
	if touched then
		touched:Disconnect()
		touched = nil
	end
end

return ShipControls
]=] },
	{ "ShipFleet", 0, 0, [=[
--!strict
-- Purpose: every ship this client knows: what the server says of each, and how she is predicted and drawn. Each part of each ship stands on its own: a fault in one crew stops that crew, nothing else.
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, ShipSim, ShipPredict, ShipWhirl, ShipDeck, ShipView, ShipCrew, ShipFire, ShipLine, ShipSpray, ShipLoad), Sea, ElysiumUI.
-- Public: ShipFleet.ships, .Wakes, .sea, .wind(), .init(client, guard), .add(d), .drop(id), .state(...), .flags(ship, flags, at), .frame(now, dt, eye, mine?, sight?), .share() -> how much of the other crews is drawn, .stop().

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipPredict = require(Ships:WaitForChild("ShipPredict")) :: any
local ShipWhirl = require(Ships:WaitForChild("ShipWhirl")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipView = require(Ships:WaitForChild("ShipView")) :: any
local ShipCrew = require(Ships:WaitForChild("ShipCrew")) :: any
local ShipFire = require(Ships:WaitForChild("ShipFire")) :: any
local ShipLine = require(Ships:WaitForChild("ShipLine")) :: any
local ShipSpray = require(Ships:WaitForChild("ShipSpray")) :: any
local ShipLoad = require(Ships:WaitForChild("ShipLoad")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local Net = ShipConfig.Net
local CFG = {
	FarStep = 900, -- studs beyond which a ship is drawn at a third of the frames
	CrewSees = 200, -- studs within which her hands watch for a sea coming aboard
	Unseen = 6, -- a crew outside the picture moves once in so many frames
	Aside = 1.1, -- how much wider than the picture counts as in it
	Anew = 3, -- faults in a row after which a crew is made anew
	Model = 2, -- seconds between two looks whether the model of a ship drawn as a plain hull has arrived
}

local ShipFleet = {}
local ships: { [number]: any } = {}
local Wakes: { any } = {}
ShipFleet.ships, ShipFleet.Wakes = ships, Wakes

local sea = ShipWhirl.over({ height = Sea.height, ground = Sea.bed, current = Sea.current, keep = Sea.keep }, Sea.whirl)
ShipFleet.sea = sea
local windNow = { x = 0, z = -1, strength = 1 }
local client: any, guard: any
local load = ShipLoad.new(UI.isTouch())
local order: { any } = {} -- mine first, then the others in turn
local frameNo = 0

function ShipFleet.wind(): any
	local a = math.rad(ReplicatedStorage:GetAttribute("W_WindAngle") or 20)
	windNow.x, windNow.z = math.cos(a), math.sin(a)
	return windNow
end
local wind = ShipFleet.wind

---------------------------------------------------------------------- what the server says of a ship

-- What can be seen of the damage (ShipDamage.flags). The events bring the exact moment; this puts right whoever missed them.
local function setFlags(ship: any, flags: number, at: number, new: boolean?)
	if flags == ship.flags or at < (ship.flagsFrom or 0) then
		return
	end
	local now = workspace:GetServerTimeNow()
	local down, wreck = bit32.btest(flags, 2), bit32.btest(flags, 4)
	if down then
		-- a state may overtake the event that says so
		ship.view:mastDown(bit32.btest(flags, 16) and -1 or 1, (new or not wreck) and now - 60 or at)
		if not wreck then
			-- seen to be cut loose just now, or gone before we came by
			ship.view:cutLoose(bit32.btest(ship.flags, 4) and now or now - 60)
		end
	else
		ship.view:mastUp()
	end
	local creaks = bit32.btest(flags, 32)
	if creaks ~= bit32.btest(ship.flags, 32) then
		ship.view:creak(creaks and now or nil)
		if creaks then
			local mast = ShipConfig.hull(ship.hull).mast
			ShipFire.seat(ship.id, mast.x or 0, mast.foot, mast.z) -- if she burns, it is seen to burn at the mast
			if ship.id == client.aboard() then
				UI.toast("Ship", "The main mast is giving way", "Stand clear.", "warn", 2)
			end
		end
	end
	if ship.lit ~= bit32.btest(flags, 64) then
		ship.lit = bit32.btest(flags, 64)
		ship.view:lantern(ship.lit)
	end
	ship.mending = bit32.btest(flags, 128)
	ship.flags = flags
	ship.burning, ship.crippled = bit32.btest(flags, 1), bit32.btest(flags, 8)
end
ShipFleet.flags = setFlags

-- what her sides show: the new planks (from bit 8 of the flags) and a hole for every sixth or so of her hull that is gone
local function sides(ship: any)
	ship.view:planks(bit32.extract(ship.flags, 8, 3), math.max(0, math.ceil((0.9 - ship.health / ship.maxHealth) / 0.15)))
end

-- The hull and the crew as they are to be seen now. Also for a ship that is dressed a second time, when her model or her crew is made anew.
local function dress(ship: any, flags: number, at: number)
	ship.view = ShipView.new(ship.id, ship.hull)
	ship.crew = ShipCrew.new(ship.hull, ship.view.model)
	ship.crew:held(ship.holds)
	ship.flags, ship.lit, ship.burning, ship.crippled, ship.mending = 0, false, false, false, false
	ship.view:fit(ship.fit)
	setFlags(ship, flags, at, true)
	sides(ship)
	if ship.sails then
		ship.view:tear(ship.sails)
	end
end

function ShipFleet.add(d: any)
	if ships[d.id] then
		return
	end
	local s = ShipSim.new(d.hull, 0, 0, 0, 0)
	ShipSim.unpack(s, d.state)
	local hull = ShipConfig.hull(d.hull)
	local fit = d.fit or {}
	local ship = {
		id = d.id, hull = d.hull, owner = d.owner, helm = d.helm, npc = d.npc, health = d.health, maxHealth = d.maxHealth, flags = 0, fit = fit, holds = {},
		sinkingAt = d.sinkingAt, predict = ShipPredict.new(s, sea, wind), long = math.sqrt(hull.length ^ 2 + (hull.mast.top or hull.length) ^ 2) / 2, modelAt = 0,
		shed = table.find(fit, "WaveBoard") and 0.5 or 1, -- how much of the sea over her bow stays on deck (DeckWash)
		wake = { x = 0, z = 0, yaw = 0, speed = 0, length = hull.length, beam = hull.beam, slam = 0, dig = 0, leanX = 0, leanZ = 0 },
		keys = { hull = "hull " .. d.id, crew = "crew " .. d.id, fire = "fire " .. d.id },
	}
	dress(ship, d.flags or 0, d.state[1])
	ships[d.id] = ship
	table.insert(order, ship)
end

function ShipFleet.drop(id: number)
	local ship = ships[id]
	if not ship then
		return
	end
	-- out of the lists first: whatever goes wrong below, nobody meets half a ship
	ships[id] = nil
	table.remove(order, table.find(order, ship))
	client.gone(id)
	for _, key in ship.keys do
		guard:forget(key)
	end
	guard:run("putting away", ship.crew.destroy, ship.crew)
	ShipFire.drop(id)
	ShipLine.drop(id)
	ShipSpray.drop(ship)
	ship.view:destroy()
end

-- Other bow wood, another lantern, a part more.
function ShipFleet.fitted(id: number, ids: { string })
	local ship = ships[id]
	if ship then
		ship.fit = ids
		ship.view:fit(ids)
		ship.shed = table.find(ids, "WaveBoard") and 0.5 or 1
	end
end

-- Who stands at which post: one hired hand makes room at each.
function ShipFleet.held(id: number, at: { [string]: number })
	local ship = ships[id]
	if ship then
		ship.holds = at
		ship.crew:held(at)
	end
end

function ShipFleet.state(id: number, packed: { number }, lag: number, health: number, sails: number, openUntil: number, mSails: number, mSpeed: number, mTurn: number, mDrag: number, mList: number, mAccel: number, mSlope: number, mLoad: number, sail: number, rudder: number, brace: boolean, flags: number)
	local ship = ships[id]
	if not ship or packed[1] < (ship.last or 0) then
		return -- unreliable messages may overtake each other
	end
	ship.last = packed[1]
	ship.health, ship.openUntil = health, openUntil
	local steering = client.atHelm() and client.aboard() == id
	local p = ship.predict
	if not steering then
		-- somebody else steers: the same inputs give the same ship here
		p:steer(sail, rudder, brace)
	end
	p:server(packed, { sails = mSails, speed = mSpeed, turn = mTurn, drag = mDrag, list = mList, accel = mAccel, slope = mSlope, load = mLoad }, steering and lag or 0)
	setFlags(ship, flags, packed[1])
	sides(ship)
	if sails ~= ship.sails then
		ship.sails = sails
		ship.view:tear(sails)
	end
end

---------------------------------------------------------------------- one frame

local function sinkOffset(ship: any, now: number): number
	local k = math.clamp((now - ship.sinkingAt) / ShipConfig.Combat.SinkTime, 0, 1)
	local hull = ShipConfig.hull(ship.hull)
	return (hull.deck + hull.length * 0.75) * k * k
end

-- Where she is and her hull there.
local function hull(ship: any, now: number, dt: number, far: number, mine: boolean, sight: Vector3?)
	local began = os.clock()
	local pose, s = ship.predict:frame(now, dt), ship.predict.sim
	guard:mark(" . where she is", began)
	if ship.sinkingAt then
		pose.y = Sea.height(pose.x, pose.z, now) - sinkOffset(ship, now)
	end
	if ship.view.standsIn and now > ship.modelAt then -- her model came later than she did
		ship.modelAt = now + CFG.Model
		if ShipView.has(ship.hull) then
			local view, crew = ship.view, ship.crew
			dress(ship, ship.flags, now)
			crew:destroy()
			view:destroy()
		end
	end
	began = os.clock()
	local cf = ship.view:pose(pose, s, now, far)
	guard:mark(" . her hull set there", began)
	ship.pose, ship.cf = pose, cf
	ship.view.sheets = ShipSpray.has(ship)
	ship.view:clear(mine and sight or nil, dt)
	local w = ship.wake
	w.x, w.z, w.yaw, w.speed, w.slam, w.dig = pose.x, pose.z, pose.yaw, s.u, s.slam, s.dig
	local top = cf.UpVector -- how the deck slopes, so that the sea stays under its low side
	w.leanX, w.leanZ = -top.X / math.max(top.Y, 0.2), -top.Z / math.max(top.Y, 0.2)
end

-- Is any of her in the picture?
local function inView(ship: any, lens: Camera): boolean
	local at = lens.CFrame:PointToObjectSpace(ship.cf.Position)
	local size = lens.ViewportSize
	local up = math.rad(lens.FieldOfView) / 2
	local side = math.atan(math.tan(up) * size.X / math.max(size.Y, 1)) * CFG.Aside
	local reach = ship.long
	return -at.Z > -reach and math.abs(at.X) * math.cos(side) + at.Z * math.sin(side) < reach and math.abs(at.Y) * math.cos(up) + at.Z * math.sin(up) < reach
end

local function crew(ship: any, now: number, far: number, mine: boolean, lens: Camera?)
	local c, pose, s = ship.crew, ship.pose, ship.predict.sim
	local brace = ship.predict.input.brace
	local r, _, sx, sz = nil, 0, 0, 0
	if sea.whirl then
		r, _, sx, sz = sea.whirl(pose.x, pose.z, now)
	end
	c.peril = ship.predict.gone and 1 or ShipWhirl.peril(r)
	c.hole = r and math.atan2(sz, -sx) - pose.yaw or 0 -- the way to the middle, as somebody aboard turns to it
	c.mine, c.room = mine, mine and 1 or load.share
	if lens and not inView(ship, lens) and (frameNo + ship.id) % CFG.Unseen ~= 0 then
		c:ride(ship.cf)
		return -- where the camera does not look they only ride along
	end
	c.sail, c.rudder = s.sail, s.rudder -- a rower pulls as hard as she is told to go
	if far >= CFG.CrewSees then
		c.looms = 0
	elseif now >= (ship.looked or 0) then
		ship.looked = now + 0.1
		c.looms = ShipSim.looms(s, sea) -- the hands see the wave before it is aboard
	end
	c.wet = math.clamp(math.max(s.dig, s.slam * 0.8), 0, 1)
	local began = os.clock()
	c:pose(ship.cf, brace and not ship.sinkingAt, now, ship.sinkingAt and math.huge or far, ship.mending, client.stage(ship))
	guard:mark(mine and " . my crew" or " . another crew", began)
	if brace and not ship.called and mine then
		c:shout()
	end
	ship.called = brace
end

-- A crew with a fault is put out of sight, so that nobody is left standing in the sea; after a few faults it is made anew.
local function rest(ship: any)
	local c = ship.crew
	c.folder.Parent = nil
	if guard:faults(ship.keys.crew) >= CFG.Anew and not ship.anew then
		ship.anew = true -- once: if the new one fails too, it only rests longer each time
		ship.crew = ShipCrew.new(ship.hull, ship.view.model)
		ship.crew:held(ship.holds)
		guard:run("putting away", c.destroy, c)
	end
end

-- sight: the eye (ship space) of somebody who looks ahead through my ship's sails.
function ShipFleet.frame(now: number, dt: number, eye: Vector3, mine: number?, sight: Vector3?)
	frameNo += 1
	table.clear(Wakes)
	local lens = workspace.CurrentCamera
	local first, n = ships[mine or -1], #order
	local crews = 0
	ShipCrew.begin() -- so many hands move their limbs in one frame, over all ships
	for i = first and 0 or 1, n do
		local ship = if i == 0 then first else order[(i + frameNo) % n + 1]
		if i > 0 and ship == first then
			continue
		end
		local id, s = ship.id, ship.predict.sim
		local far = math.sqrt((s.x - eye.X) ^ 2 + (s.z - eye.Z) ^ 2)
		if far >= Net.Interest then
			continue
		end
		if far < CFG.FarStep or (frameNo + id) % 3 == 0 then
			local own = id == mine
			guard:run(ship.keys.hull, hull, ship, now, dt, far, own, sight)
			if ship.cf then
				crews += not own and ship.crew.hands or 0
				guard:run(ship.keys.fire, ShipFire.show, id, ship.hull, ship.cf, ship.burning, ship.crippled, wind(), far)
				if guard:run(ship.keys.crew, crew, ship, now, far, own, lens) then
					ship.anew = nil
				else
					rest(ship)
				end
			end
		end
		if not ship.sinkingAt then
			table.insert(Wakes, ship.wake)
		end
	end
	load:step(dt, crews)
end

function ShipFleet.share(): number
	return load.share
end

function ShipFleet.init(api: any, keeper: any)
	client, guard = api, keeper
end

function ShipFleet.stop()
	for id in table.clone(ships) do
		ShipFleet.drop(id)
	end
end

return ShipFleet
]=] },
	{ "ShipFooting", 0, 0, [=[
--!strict
-- Purpose: feet on a deck: which ship is under the player, carries the body with it, holds it at its work or over the side, hands it to the rigging, and draws the other players on their planks.
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, ShipSim, ShipDeck, ShipFleet, ShipStation, ShipGuard); DeckStand and Rigging when they are there.
-- Public: ShipFooting.init(client, guard, rider remote), .aboard() -> ship id?, .carry(now, dt), .riders(now), .onRider(...), .board(id, x, y, z), .hold(x?, y, z, yaw, over), .under(char) -> id?, .sight() -> Vector3?, .alive() -> boolean, .forget(id), .stop().

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipFleet = require(Ships:WaitForChild("ShipFleet")) :: any
local ShipStation = require(Ships:WaitForChild("ShipStation")) :: any

local player = Players.LocalPlayer
local ships = ShipFleet.ships :: { [number]: any }

local CFG = {
	RiderHz = 15,
	Rail = 4.5, -- studs above her deck at which feet clear the rail
	Climb = 11, -- studs a second over the rail to the plank and back
	Firm = 0.5, -- seconds between two looks whether I stand well: there I come back to if her planks ever let me through
	Forget = 1, -- seconds without a word after which another player is no longer drawn on a deck
	Follow = 14, -- how quickly they follow what is heard of them (1/s)
}

type Pin = { x: number, y: number, z: number, yaw: number, over: boolean?, release: boolean? }

local ShipFooting = {}
local client: any, guard: any, remote: any
local mine: number? = nil -- the ship under my feet
local pin: Pin? = nil -- where my work holds me, in ship space (feet)
local firm: { x: number, y: number, z: number }? = nil -- where on her I last stood well (root, ship space)
local before: any = {} -- the pose my ship had in the last frame
local riderAt = 0
local firmAt = 0
local others: { [number]: any } = {} -- user id -> their place on a deck

local function root(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function ShipFooting.alive(): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return char ~= nil and not (hum and hum.Health <= 0)
end

-- Modules of other installers: without them nobody slides or climbs. Each is asked for once, in a thread of its own, so a frame never waits.
local guests: { [string]: any } = {}
local function guest(name: string, has: string): any
	if guests[name] == nil then
		local m = ReplicatedStorage:FindFirstChild(name)
		if m then
			guests[name] = false
			task.spawn(function()
				local ok, got = pcall(require :: any, m)
				guests[name] = ok and got[has] and got or false
			end)
		end
	end
	return guests[name] or nil
end

-- Off the deck, for whatever reason: the work is over, and the server hears it once.
local function off()
	if not mine then
		return
	end
	mine, pin = nil, nil
	client.letGo()
	remote:FireServer(nil)
end

-- A step of the body towards the place its work holds it at.
local function toPin(at: Pin, ship: any, r: BasePart, px: number, py: number, pz: number, dt: number): (number, number, number)
	local hull = ShipConfig.hull(ship.hull)
	local dx, dy, dz = at.x - px, at.y + 3 - py, at.z - pz
	if at.over and math.abs(dx) > 1.5 then -- over the rail, not through it
		dy = hull.deck + CFG.Rail + 3 - py
		if dy > 0.5 and math.abs(px) > hull.beam / 2 - 1.5 then
			dx, dz = 0, 0
		end
	end
	local step = math.min(1, CFG.Climb * dt / math.max(math.sqrt(dx * dx + dy * dy + dz * dz), 0.01))
	px, py, pz = px + dx * step, py + dy * step, pz + dz * step
	local pose = ship.predict.pose
	local x, y, z = ShipSim.toWorld(pose, px, py, pz)
	r.CFrame, r.AssemblyLinearVelocity = CFrame.new(x, y, z) * CFrame.Angles(0, pose.yaw + at.yaw, 0), Vector3.zero
	if at.release and math.abs(at.x - px) + math.abs(at.y + 3 - py) + math.abs(at.z - pz) < 0.6 then
		pin = nil
	end
	return px, py, pz
end

local function step(ship: any, r: BasePart, rig: any, now: number, dt: number)
	local at, pose = r.Position, ship.predict.pose
	local _, ry = r.CFrame:ToOrientation()
	local x, y, z, yaw = ShipDeck.carry(before, pose, at.X, at.Y, at.Z, ry)
	r.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
	local px, py, pz = ShipSim.toShip(pose, x, y, z)
	local on, over, way = nil :: CFrame?, nil :: number?, nil :: Vector3? -- hands and feet on the ropes, or on the way over to her
	if rig then
		_, on, over, way = guard:run("rigging", rig.move, ship, dt)
	end
	if on then
		pin = nil
		r.CFrame, r.AssemblyLinearVelocity = on, way or Vector3.zero
		local her = over and ships[over]
		local _, turned = on:ToOrientation()
		if her then -- across: her deck carries me from here on
			mine, before, firm = over, table.clone(her.predict.pose), nil
			px, py, pz = ShipSim.toShip(before, on.X, on.Y, on.Z)
			remote:FireServer(over, px, py, pz, turned - before.yaw)
			return
		end
		px, py, pz = ShipSim.toShip(pose, on.X, on.Y, on.Z)
		yaw = turned
	end
	if pin then -- at work over the side: the plank holds me, my feet have no say
		yaw = pose.yaw + (pin :: Pin).yaw
		px, py, pz = toPin(pin :: Pin, ship, r, px, py, pz, dt)
	elseif not on then -- too steep to stand: I slide to the rail (the movement thread's rule)
		local stand = guest("DeckStand", "slip")
		if stand then
			local free = not client.atHelm() and ShipStation.post() == nil
			local ok, dx, dz = guard:run("sliding", stand.slip, r.Parent, free, ShipDeck.floors(ship.hull), dt)
			if ok and (dx ~= 0 or dz ~= 0) then
				px, pz = px + dx, pz + dz
				r.CFrame = CFrame.new(ShipSim.toWorld(pose, px, py, pz)) * r.CFrame.Rotation
			end
		end
	end
	if not (on and rig.busy()) and not ShipDeck.aboard(ship.hull, px, py - 3, pz) then
		if not ShipDeck.within(ship.hull, px, py - 3, pz) then
			off()
			return
		end
		-- through her planks and into the empty hull, however that came about: back to where I stood
		local wheel = ShipDeck.wheel(ship.hull)
		local back = firm or { x = wheel.x, y = wheel.y + 3, z = wheel.z + 1.4 }
		px, py, pz = back.x, back.y + 0.5, back.z
		r.CFrame, r.AssemblyLinearVelocity = CFrame.new(ShipSim.toWorld(pose, px, py, pz)) * CFrame.Angles(0, yaw, 0), Vector3.zero
	elseif not on and not pin and now > firmAt then
		firmAt = now + CFG.Firm
		for _, f in ShipDeck.floors(ship.hull) do
			if px > f.x0 + 1 and px < f.x1 - 1 and pz > f.z0 + 1 and pz < f.z1 - 1 and math.abs(py - 3 - f.y) < 1 then
				firm = { x = px, y = py, z = pz }
				break
			end
		end
	end
	for k in before do
		before[k] = pose[k]
	end
	if now > riderAt and not (rig and rig.busy() == "board") then
		riderAt = now + 1 / CFG.RiderHz
		remote:FireServer(ship.id, px, py, pz, yaw - pose.yaw)
	end
end

function ShipFooting.carry(now: number, dt: number)
	local r = root()
	if not r or (r.Parent :: Instance):GetAttribute("SeaSwim") == true then
		pin = nil
		off() -- dead and gone, overboard, or still on the way up the side: the deck has let go
		return
	end
	if mine and not ShipFooting.alive() then
		client.letGo() -- the dead hold no wheel and no post; the deck still carries them
	end
	local ship = mine and ships[mine]
	local rig = guest("Rigging", "move")
	if rig then
		local lens = workspace.CurrentCamera
		guard:run("rigging", rig.aboard, ship, lens and lens.CFrame.Position or r.Position)
	end
	if ship then
		step(ship, r, rig, now, dt)
		return
	end
	mine = nil
	local at = r.Position
	for id, s in ships do
		local pose = s.predict.pose
		local px, py, pz = ShipSim.toShip(pose, at.X, at.Y, at.Z)
		if ShipDeck.aboard(s.hull, px, py - 3, pz) then
			mine, before, riderAt, firm = id, table.clone(pose), 0, nil -- the server hears it at once
			return
		end
	end
end

-- Others on a deck: drawn on their plank of the ship as I see it, whatever their body's own late position says.
function ShipFooting.riders(now: number)
	for userId, a in others do
		local other = Players:GetPlayerByUserId(userId)
		local ship = ships[a.ship]
		local char = other and other.Character
		local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not r or not ship or now - a.at > CFG.Forget then
			others[userId] = nil
		elseif (char :: Model):GetAttribute("Traverse") ~= "board" then -- between two ships the body says itself where it is
			local k = 1 - math.exp(-CFG.Follow * (now - (a.drawn or now)))
			a.drawn = now
			a.sx += (a.x - a.sx) * k
			a.sy += (a.y - a.sy) * k
			a.sz += (a.z - a.sz) * k
			local pose = ship.predict.pose
			local x, y, z = ShipSim.toWorld(pose, a.sx, a.sy, a.sz)
			r.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, pose.yaw + a.yaw, 0)
		end
	end
end

function ShipFooting.onRider(userId: number, id: number, x: number, y: number, z: number, yaw: number)
	local a = others[userId]
	local now = workspace:GetServerTimeNow()
	if not a or a.ship ~= id then
		others[userId] = { ship = id, x = x, y = y, z = z, yaw = yaw, sx = x, sy = y, sz = z, at = now }
		return
	end
	a.x, a.y, a.z, a.yaw, a.at = x, y, z, yaw, now
end

-- The server has let me climb aboard (ShipService.board).
function ShipFooting.board(id: number, x: number, y: number, z: number)
	local ship, r = ships[id], root()
	if ship and r then
		local pose = ship.predict.pose
		local wx, wy, wz = ShipSim.toWorld(pose, x, y + 3, z)
		r.CFrame = CFrame.new(wx, wy, wz) * CFrame.Angles(0, pose.yaw, 0)
		r.AssemblyLinearVelocity = Vector3.zero
	end
end

-- Holds my character at a place on the ship (feet, ship space); nil lets go: back over the rail if I hang outside it.
function ShipFooting.hold(x: number?, y: number?, z: number?, yaw: number?, over: boolean?)
	local ship = mine and ships[mine]
	if x then
		pin = { x = x, y = y :: number, z = z :: number, yaw = yaw or 0, over = over }
	elseif not pin or not pin.over or not ship then
		pin = nil
	elseif not pin.release then
		local bx, by, bz = ShipDeck.side(ship.hull, pin.x, pin.z)
		pin = { x = bx, y = by, z = bz, yaw = pin.yaw, over = true, release = true }
	end
end

function ShipFooting.aboard(): number?
	return mine
end

-- The ship under somebody's feet.
function ShipFooting.under(char: Model): number?
	if char == player.Character then
		return mine
	end
	local who = Players:GetPlayerFromCharacter(char)
	local a = who and others[who.UserId]
	return a and a.ship
end

-- Where a climber looks from, so that the sails before them are see-through.
function ShipFooting.sight(): Vector3?
	local rig = guests.Rigging
	if not rig or not rig.sight then
		return nil
	end
	local _, eye = guard:run("rigging", rig.sight)
	return eye
end

-- A ship is gone.
function ShipFooting.forget(id: number)
	if mine == id then
		mine, pin = nil, nil
		client.letGo()
	end
	for userId, a in others do
		if a.ship == id then
			others[userId] = nil
		end
	end
end

function ShipFooting.init(api: any, keeper: any, rider: any)
	client, guard, remote = api, keeper, rider
end

function ShipFooting.stop()
	off()
	table.clear(others)
end

return ShipFooting
]=] },
	{ "ShipHelm", 0, 0, [=[
--!strict
-- Purpose: the player at the wheel: takes it and gives it back, steers, aims and fires, and looks out over the ship.
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, ShipSim, ShipGunnery, ShipDeck, ShipView, ShipCamera, ShipControls, ShipFleet, ShipFooting), Sea.
-- Public: ShipHelm.init(client, input remote), .on() -> boolean, .take(), .given(id), .leave(), .steer(now, dt), .camera(now, dt), .sight() -> Vector3?, .plate(now) -> what ShipHud draws, .loads(battery, at), .readyAt(battery), .struck(now, side, weight), .fight(now, foeId).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipView = require(Ships:WaitForChild("ShipView")) :: any
local ShipCamera = require(Ships:WaitForChild("ShipCamera")) :: any
local ShipControls = require(Ships:WaitForChild("ShipControls")) :: any
local ShipFleet = require(Ships:WaitForChild("ShipFleet")) :: any
local ShipFooting = require(Ships:WaitForChild("ShipFooting")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any

local K = Enum.KeyCode
local ships = ShipFleet.ships :: { [number]: any }

local CFG = {
	Holder = "wheel", -- the name under which ShipControls knows the wheel
	Priority = 3000, -- over walking and fighting: at the wheel these keys belong to the ship
	Ahead = 0.5, -- cosine of how far aside one may look and still have the sails see-through
	Level = 0.17, -- the camera looks down on the sea; level sight is a shot at middle range
	Low = -1.1, High = 1.2, First = -0.2, -- how far the view tips, and how it stands at first
	Fore = math.rad(32), Aft = math.rad(128), -- looking within this of the bow, or beyond it: her chase weapons
	Grace = 1.5, -- seconds a wheel that was given to me waits until I am seen to stand on that ship
}

-- the last three need a company (CompanyClient); the first two of them are in its book too, so touch has only the book
local ACTIONS: { { any } } = {
	{ "ShipSailUp", "Sail +", K.W, K.DPadUp }, { "ShipSailDown", "Sail -", K.S, K.DPadDown },
	{ "ShipLeft", "Port", K.A }, { "ShipRight", "Starb.", K.D },
	{ "ShipBrace", "Brace", K.F, K.ButtonL1 }, { "ShipLeave", "Leave", K.X, K.ButtonB },
	{ "ShipFire", "Fire", Enum.UserInputType.MouseButton1, K.ButtonR2 }, { "ShipAim", "Aim", Enum.UserInputType.MouseButton2, K.ButtonL2 },
	{ "ShipOil", "Oil", K.R, K.ButtonR1 }, { "ShipLash", "Board", K.E, K.ButtonX },
	{ "ShipBook", "Crew", K.C, K.ButtonY }, { "ShipMend", "", K.T, K.DPadLeft }, { "ShipLamp", "", K.L, K.DPadRight },
}

local ShipHelm = {}
local client: any, input: any
local on = false
local want = { sail = 0, rudder = 0, brace = false }
local look = { yaw = 0, pitch = -0.12 } -- the camera, against the ship's own heading
local left, right, aiming = false, false, false
local ready: { [string]: number } = {} -- battery -> when it is loaded
local sendAt = 0
local cam = ShipCamera.new(0, 0)
local points = table.create(64, Vector3.zero)
local foeAt = { x = 0, z = 0 }
local sightFrom: Vector3? = nil -- the captain's eye in ship space while looking ahead
local awaited: { id: number, till: number }? = nil
local seen: any = {
	look = look,
	sea = function(x: number, z: number): number
		return Sea.height(x, z, workspace:GetServerTimeNow())
	end,
}
local plate: any = {}

local function mine(): any
	local id = ShipFooting.aboard()
	return id and ships[id] or nil
end

-- Which weapon the camera looks along, in ship yaw.
local function battery(ship: any): string?
	local y = (look.yaw + math.pi) % (2 * math.pi) - math.pi
	local side = math.abs(y) < CFG.Fore and "fore" or math.abs(y) > CFG.Aft and "aft" or y > 0 and "port" or "starboard"
	local all = ShipConfig.hull(ship.hull).batteries
	if all[side] then
		return side
	end
	-- a small hull has one rail bow forward instead of broadsides
	return all.swivel and not all.port and math.abs(y) <= math.rad(ShipConfig.weapon(all.swivel.weapon).arc) and "swivel" or nil
end

local function fire(weapon: string?)
	local ship = mine()
	local b = ship and battery(ship)
	if b then
		local yaw, pitch = ShipGunnery.aim(ship.hull, b, look.yaw, look.pitch + CFG.Level)
		client.send("fire", b, yaw, pitch, weapon)
	end
end

local function lash()
	local me = mine()
	if not me then
		return
	end
	local a = me.predict.pose
	for id, s in ships do
		local b = s.predict.pose
		if s ~= me and s.crippled and not s.sinkingAt and math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) < ShipConfig.hull(me.hull).length then
			client.send("lash", id)
			return
		end
	end
end

local held: { [string]: (boolean) -> () } = {
	ShipLeft = function(down)
		left = down
	end,
	ShipRight = function(down)
		right = down
	end,
	ShipBrace = function(down)
		want.brace = down
	end,
	ShipAim = function(down)
		aiming = down
	end,
}
local pressed: { [string]: () -> () } = {
	ShipSailUp = function()
		want.sail = math.min(ShipConfig.MostSail, want.sail + 1)
	end,
	ShipSailDown = function()
		want.sail = math.max(0, want.sail - 1)
	end,
	ShipFire = function()
		fire(nil)
	end,
	ShipOil = function()
		fire("OilBolt")
	end,
	ShipLeave = function()
		ShipHelm.leave()
	end,
	ShipLash = lash,
	ShipBook = function()
		client.book()
	end,
	ShipMend = function()
		client.company.act("mend")
	end,
	ShipLamp = function()
		client.company.act("lamp", {})
	end,
}
local function act(name: string, down: boolean)
	if held[name] then
		held[name](down)
	elseif down then
		pressed[name]()
	end
end

-- Whatever ends it (the key, another captain, a fall overboard, death, the ship gone): all of it ends.
local function lost()
	if not on then
		return
	end
	on, left, right, aiming, want.brace, sightFrom = false, false, false, false, false, nil
	ShipFooting.hold(nil)
	ShipView.hideAim()
	if client.reading() then
		client.company.close()
	end
	client.send("leave")
end

function ShipHelm.on(): boolean
	return on
end

function ShipHelm.take()
	local id = ShipFooting.aboard()
	if id and ShipFooting.alive() then
		client.send("helm", id)
	end
end

local function begin(ship: any)
	local p = ship.predict
	want.sail, want.rudder, want.brace = math.round(p.sim.sail), 0, false
	look.yaw, look.pitch = 0, CFG.First
	cam = ShipCamera.new(p.pose.yaw, p.pose.y)
	ShipControls.claim(CFG.Holder, { actions = ACTIONS, priority = CFG.Priority, view = true, act = act, lost = lost })
	on = true
	local wheel = ShipDeck.wheel(ship.hull)
	ShipFooting.hold(wheel.x, wheel.y, wheel.z, wheel.yaw or 0)
end

-- The server has given me the wheel. I may be seen aboard a moment later than it thinks; and a wheel I can't take is given back, so that nobody finds it taken by nobody.
function ShipHelm.given(id: number)
	if on then
		return
	end
	local ship = mine()
	if ship and ship.id == id and ShipFooting.alive() then
		awaited = nil
		begin(ship)
	else
		awaited = awaited or { id = id, till = workspace:GetServerTimeNow() + CFG.Grace }
	end
end

function ShipHelm.leave()
	ShipControls.release(CFG.Holder)
end

function ShipHelm.steer(now: number, dt: number)
	local wait = awaited
	if wait then
		if now > wait.till then
			awaited = nil
			client.send("leave")
		else
			ShipHelm.given(wait.id)
		end
	end
	local ship = mine()
	if not on or not ship then
		return
	end
	local yaw, pitch, stick, moved = ShipControls.turn(dt)
	if moved then
		ShipCamera.touched(cam, now)
	end
	look.yaw += yaw
	look.pitch = math.clamp(look.pitch + pitch, CFG.Low, CFG.High)
	want.rudder = math.clamp(stick + (right and 1 or 0) - (left and 1 or 0), -1, 1)
	ship.predict:steer(want.sail, want.rudder, want.brace)
	if now > sendAt then
		sendAt = now + 1 / ShipConfig.Net.InputHz
		input:FireServer(want.sail, want.rudder, want.brace, now)
	end
	local b = battery(ship)
	if b and not want.brace then
		local n = ShipGunnery.preview(ship.predict.sim, b, look.yaw, look.pitch + CFG.Level, Sea.height, points, Vector3.new)
		ShipView.aim(points, n, now >= (ready[b] or 0))
	else
		ShipView.hideAim()
	end
end

function ShipHelm.camera(now: number, dt: number)
	sightFrom = nil
	local ship, lens = mine(), workspace.CurrentCamera
	if not on or not ship or not lens then
		return
	end
	local foeId = ShipCamera.foe(cam, now)
	local foe = foeId and ships[foeId]
	if foe then
		foeAt.x, foeAt.z = foe.predict.pose.x, foe.predict.pose.z
	end
	seen.pose, seen.hull, seen.sail, seen.aiming = ship.predict.pose, ship.hull, ship.predict.sim.sail, aiming
	seen.foe = foe and foeAt or nil
	seen.aspect = lens.ViewportSize.X / math.max(lens.ViewportSize.Y, 1)
	seen.whirl = Sea.whirl and Sea.whirl(seen.pose.x, seen.pose.z, now) or nil
	local x, y, z, yaw, pitch, roll, fov = ShipCamera.frame(cam, now, dt, seen)
	ShipControls.show(CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, roll), fov)
	if not aiming and math.cos(look.yaw) > CFG.Ahead then
		sightFrom = Vector3.new(ShipSim.toShip(seen.pose, x, y, z))
	end
end

function ShipHelm.sight(): Vector3?
	return sightFrom
end

function ShipHelm.plate(): (any, any)
	local ship = mine()
	if not on or not ship then
		return nil, nil
	end
	local b = battery(ship)
	plate.sail, plate.battery, plate.readyAt, plate.aiming, plate.facing = want.sail, b, b and ready[b] or 0, aiming, cam.yaw + look.yaw
	return ship, plate
end

function ShipHelm.loads(b: string, at: number)
	ready[b] = at
end

function ShipHelm.readyAt(b: string): number
	return ready[b] or 0
end

function ShipHelm.struck(now: number, side: number, weight: number)
	ShipCamera.struck(cam, now, side, weight)
end

function ShipHelm.fight(now: number, foeId: number)
	ShipCamera.fight(cam, now, foeId)
end

function ShipHelm.init(api: any, remote: any)
	client, input = api, remote
end

return ShipHelm
]=] },
	{ "ShipHud", 0, 0, [=[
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
local sea, wind = ShipFleet.sea, ShipFleet.wind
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
]=] },
	{ "ShipEvents", 0, 0, [=[
--!strict
-- Purpose: what the server tells of the ships, event by event: shots, hits, masts, whirlpools, lines between ships, refusals.
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, ShipSim, ShipGunnery, ShipView, ShipFire, ShipLine, ShipHands, ShipFleet, ShipHelm, ShipFooting), ElysiumUI.
-- Public: ShipEvents.on (name -> function).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local ShipView = require(Ships:WaitForChild("ShipView")) :: any
local ShipFire = require(Ships:WaitForChild("ShipFire")) :: any
local ShipLine = require(Ships:WaitForChild("ShipLine")) :: any
local ShipHands = require(Ships:WaitForChild("ShipHands")) :: any
local ShipFleet = require(Ships:WaitForChild("ShipFleet")) :: any
local ShipHelm = require(Ships:WaitForChild("ShipHelm")) :: any
local ShipFooting = require(Ships:WaitForChild("ShipFooting")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local player = Players.LocalPlayer
local ships = ShipFleet.ships :: { [number]: any }
local aboard = ShipFooting.aboard

local ShipEvents = {}
local on: { [string]: any } = {
	spawned = ShipFleet.add,
	removed = ShipFleet.drop,
	fitted = ShipFleet.fitted,
}
function on.helm(id: number, userId: number)
	local ship = ships[id]
	if ship then
		ship.helm = userId
		if userId == player.UserId then
			ShipHelm.given(id)
		elseif aboard() == id then
			ShipHelm.leave()
		end
	end
end
function on.fired(id: number, b: string, yaw: number, pitch: number, seed: number, weapon: string, packed: { number }, reload: number?)
	local ship = ships[id]
	if not ship then
		return
	end
	local s = ShipSim.new(ship.hull, 0, 0, 0, 0)
	ShipSim.unpack(s, packed)
	ShipView.volley(ShipGunnery.volley(s, b, yaw, pitch, seed, weapon))
	ShipHands.fired(id, b, workspace:GetServerTimeNow())
	ship.crew:fired(b, workspace:GetServerTimeNow())
	if id == aboard() then
		ShipHelm.loads(b, s.t + (reload or ShipConfig.weapon(weapon).reload)) -- her crew and her parts set the pace
	end
end
function on.hit(id: number, _section: string, x: number, y: number, z: number, taken: number, weapon: string, born: number, from: number?)
	local ship = ships[id]
	if ship then
		ShipView.stopBolt(born)
		local wx, wy, wz = ShipSim.toWorld(ship.predict.pose, x, y, z)
		local oil = ShipConfig.weapon(weapon).burn ~= nil
		ShipView.burst(oil and "oil" or "wood", Vector3.new(wx, wy, wz))
		if oil then
			ShipFire.seat(id, x, y, z)
		end
		local now = workspace:GetServerTimeNow()
		ship.crew:alarm(now)
		if id == aboard() and from then
			ShipHelm.fight(now, from)
			ShipHelm.struck(now, x, taken / 60)
		elseif from and from == aboard() then
			ShipHelm.fight(now, id)
		end
	end
end
on.board = ShipFooting.board
function on.boons(id: number, maxHealth: number)
	local ship = ships[id]
	if ship then
		ship.maxHealth = maxHealth
	end
end
-- the sea and the great beasts strike without a bolt: the same short kick, and the picture stays put
function on.wave(id: number, taken: number)
	local ship = ships[id]
	if ship and id == aboard() then
		ShipHelm.struck(workspace:GetServerTimeNow(), -ship.predict.pose.roll, taken / 90)
	end
end
-- the burning sea has reached her: the flames sit where it is hottest
function on.scorched(id: number, x: number, z: number)
	local ship = ships[id]
	if not ship then
		return
	end
	local px, _, pz = ShipSim.toShip(ship.predict.pose, x, ship.predict.pose.y, z)
	local hull = ShipConfig.hull(ship.hull)
	ShipFire.seat(id, math.clamp(px, -hull.beam / 2, hull.beam / 2), hull.deck, math.clamp(pz, -hull.length * 0.45, hull.length * 0.45))
	if id == aboard() then
		UI.toast("Ship", "The sea burns under her", "Steer out of the oil. Brace, and the hands put her out sooner.", "warn", 5)
	end
end
function on.rammed(a: number, b: number, closing: number)
	local mine = aboard()
	local other = a == mine and ships[b] or b == mine and ships[a]
	if other and mine then
		local now = workspace:GetServerTimeNow()
		local p = other.predict.pose
		ShipHelm.fight(now, other.id)
		ShipHelm.struck(now, (ShipSim.toShip(ships[mine].predict.pose, p.x, p.y, p.z)), closing / 40)
	end
end
function on.mast(id: number, side: number, at: number)
	local ship = ships[id]
	if ship then
		ship.view:mastDown(side, at)
		ship.flags, ship.flagsFrom = bit32.bor(ship.flags, 2 + 4 + (side < 0 and 16 or 0)), at
		if id == aboard() then
			UI.toast("Ship", "The main mast is gone", "It drags alongside until the crew has cut it loose.", "warn", 5)
		end
	end
end
function on.mended(id: number, flags: number, at: number)
	local ship = ships[id]
	if ship then
		ship.flagsFrom = at
		ShipFleet.flags(ship, flags, at)
	end
end
-- The harpoon holds: from the bow to the nearest rail of the other ship, or to the part of the beast it struck.
function on.tethered(id: number, target: any, isShip: boolean?)
	local ship = ships[id]
	local fore = ship and ShipConfig.hull(ship.hull).batteries.fore
	if not fore then
		return
	end
	local function world(s: any, x: number, y: number, z: number): Vector3
		return Vector3.new(ShipSim.toWorld(s.predict.pose, x, y, z))
	end
	local function own(): Vector3
		return world(ship, 0, fore.y, fore.from)
	end
	local prey = isShip and ships[target]
	if prey then
		local h = ShipConfig.hull(prey.hull)
		local at = own()
		local x, _, z = ShipSim.toShip(prey.predict.pose, at.X, at.Y, at.Z)
		x, z = math.clamp(x, -h.beam * 0.4, h.beam * 0.4), math.clamp(z, -h.length * 0.42, h.length * 0.42)
		ShipLine.tie(id, own, function(): Vector3?
			return ships[target] and world(prey, x, h.deck + 0.6, z) or nil
		end)
		return
	end
	local best, far = nil :: BasePart?, math.huge
	for _, p in CollectionService:GetTagged("LeviathanZone") do
		local d = p:GetAttribute("LeviathanId") == target and (p.Position - own()).Magnitude or math.huge
		if d < far then
			best, far = p, d
		end
	end
	if best then
		ShipLine.tie(id, own, function(): Vector3?
			return best.Parent and best.Position or nil
		end)
	end
end
function on.untethered(id: number)
	ShipLine.drop(id)
end
-- over the brim of the great whirlpool
function on.taken(id: number, at: number)
	local ship = ships[id]
	if ship then
		ship.predict:fall(at)
		if id == aboard() then
			ShipHelm.leave()
			UI.toast("Ship", "The brim takes her", "Hold on to anything.", "warn", 6)
		end
	end
end
function on.wreck(id: number, x: number, z: number)
	if id == aboard() then
		ShipHelm.struck(workspace:GetServerTimeNow(), (ShipSim.toShip(ships[id].predict.pose, x, 0, z)), 0.5)
	end
end
function on.crippled(id: number)
	local ship = ships[id]
	if ship then
		ship.crippled = true
		if id ~= aboard() then
			UI.toast("Ship", "She is crippled", "Come alongside at the same speed and throw the lines.", nil, 5)
		end
	end
end
function on.sinking(id: number, at: number)
	local ship = ships[id]
	if ship then
		ship.sinkingAt = at
		if id == aboard() then
			ShipHelm.leave()
			UI.toast("Ship", "She is going down", "Get clear before the masts go under.", "warn", 6)
		end
	end
end
function on.unlashed(a: number, b: number?)
	for _, id in { a, b or a } do
		if ships[id] then
			ships[id].lashed = nil
		end
	end
end
function on.lashed(a: number, b: number)
	if ships[a] and ships[b] then
		ships[a].lashed, ships[b].lashed = b, a
	end
	if a == aboard() or b == aboard() then
		UI.toast("Ship", "The lines hold", "Her crew still stands. Take the deck.", nil, 5)
	end
end
function on.refused(what: string, why: string)
	local mine = aboard()
	local me = mine and ships[mine]
	if what == "helm" and why == "taken" then
		UI.toast("Ship", (me and ShipConfig.helmName(me.hull) or "The wheel") .. (me and ShipConfig.hull(me.hull).rowed and " are taken" or " is taken"), "One captain at a time.", "warn", 3)
	elseif what == "fire" and why == "no oil" then
		UI.toast("Ship", "No oil in the hold", "Bone and iron still fly.", "warn", 3)
	elseif what == "lash" and why ~= "gone" then
		UI.toast("Ship", "The lines fall short", why == "too fast" and "Match her speed." or "Come closer, side to side.", "warn", 3)
	end
end

ShipEvents.on = on

return ShipEvents
]=] },
	{ "ShipRopes", 0, 0, [=[
--!strict
-- Purpose: the ropes of a ship her hands work with: the halyards they haul, the deck rope a whole line of them pulls on, the coils behind them, and the plank hung over the side while they mend her.
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, SailorData, SailorPose), ElysiumTheme. Client only; part of ShipCrew, every function takes the crew; all of it hangs on crew.body (ShipBody). fine: the smallest change worth a write, in studs.
-- Public: ShipRopes.halyards(crew, now, fine), .beat(crew, now, dt), .fall(crew, fine), .rig(crew, stage), .strike(crew), .destroy(crew), .setQuality(level), .Fall, .Phase.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local SailorData = require(Ships:WaitForChild("SailorData")) :: any
local SailorPose = require(Ships:WaitForChild("SailorPose")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

local CFG = {
	Rope = Vector3.new(0.13, 0.13, 1), -- the ropes of the plank over the side
	RopeUp = 8.2, -- studs from the plank to the rail
	Halyard = { Thick = 0.16, Aloft = 0.62, Grip = 4.2, Low = 2.6 }, -- the rope a hauler pulls on, how far up the mast it leads, at what height the fists hold it, and below what height it hangs loose
	Slack = { Sag = 0.17, Pieces = { [0] = 8, 12, 18, 20 }, Tail = 9, Hum = 0.07 }, -- a rope nobody pulls on: how deep it hangs (share of the way between two fists), pieces along the deck by quality, pieces from the last fist to the planks, how far it quivers when it snaps tight
	Coil = { Rings = { [0] = 1, 2, 4, 5 }, Sides = 8, Wide = 0.95, Turn = 1.7, Stow = 14 }, -- where the rope goes: rings by quality, pieces of each, studs, rope to a ring, seconds after which somebody clears it away
	Order = 4, Trim = 2, Every = 47, -- rounds they haul when the captain wants another sail, rounds now and then to keep her trimmed, seconds between those
	Sail = 0.12, -- so much more or less sail is an order
	Seen = { [0] = 70, 110, 140, 170 }, -- studs from the nearest hand within which coils, whippings and loose ends are there at all: thinner than a dot of the picture beyond that
	Marks = 4, Mark = Vector3.new(0.24, 0.24, 0.5), -- dark whippings on it: they are what shows that it runs
}

local ShipRopes = {}
-- the deck rope a line of hands hauls on: studs above the planks, how far it comes each time, how far up the mast it leads, where it lies down behind the last, how far it gives when one hangs from it
ShipRopes.Fall = { High = 2.95, Travel = 1.1, Up = 0.75, Coil = 3.2, Dip = 0.4 }
ShipRopes.Phase = 0.37 -- no two hands move alike
local PHASE = ShipRopes.Phase
local quality = 2

local function still(p: BasePart)
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
end

-- The plank they stand on to nail boards over a hole, two ropes at each end and a lantern on one of them.
function ShipRopes.rig(self: any, stage: any)
	if not self.rigged then
		self.rigged = true
		local function add(size: Vector3, color: Color3, material: Enum.Material)
			local p = Instance.new("Part")
			p.Name, p.Size, p.Color, p.Material = "Stage", size, color, material
			still(p)
			self.body:add(p, CFrame.new(stage.x, stage.y, stage.z), true)
			p.Parent = self.folder
			table.insert(self.rig, p)
		end
		add(Vector3.new(2.7, 0.35, stage.length), Color3.fromHex(ShipConfig.NewWood), Enum.Material.Wood)
		for _ = 1, 4 do
			add(CFG.Rope, Theme.Color.InkFaint, Enum.Material.Fabric)
		end
		add(Vector3.new(0.7, 1, 0.7), Theme.Color.Alarm, Enum.Material.Neon)
		if quality >= 2 then
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromHex(ShipConfig.LampCast), 22, 1.2, false
			light.Parent = self.rig[6]
		end
	end
	local at = CFrame.new(stage.x, stage.y, stage.z)
	self.body:put(self.rig[1], at * CFrame.new(0, -0.18, 0))
	for i = 0, 3 do
		local out, z = (i % 2 == 0 and 0.8 or -0.8) * stage.side, (i < 2 and -1 or 1) * (stage.length / 2 - 0.7)
		local a, b = at * Vector3.new(out, 0, z), at * Vector3.new(-stage.side * 1.7, CFG.RopeUp, z)
		local p = self.rig[2 + i]
		if self.body:put(p, CFrame.lookAt((a + b) / 2, b)) then
			p.Size = Vector3.new(CFG.Rope.X, CFG.Rope.Y, (b - a).Magnitude)
		end
	end
	self.body:put(self.rig[6], at * CFrame.new(stage.side * 0.4, 3.6, 0.7 - stage.length / 2))
end

-- A piece of rope from a on towards b. Its length is made once, so it may reach a little past b.
local function strand(a: Vector3, b: Vector3, long: number): CFrame
	local way = (b - a).Unit
	return CFrame.lookAt(a + way * (long / 2), a + way * long)
end

-- u from 0 to 1 along a loose end that leaves the fist at a, hangs, and lies down at b.
local function loose(a: Vector3, b: Vector3, u: number): Vector3
	local mid = Vector3.new(a.X + (b.X - a.X) * 0.35, b.Y, a.Z + (b.Z - a.Z) * 0.35)
	return a:Lerp(mid, u):Lerp(mid:Lerp(b, u), u)
end

-- Ring `n` of a coil round `middle`: no ring lies quite on the one below.
local function ring(middle: Vector3, n: number, side: number): Vector3
	local C = CFG.Coil
	local a, wide = side / C.Sides * 2 * math.pi + n * 0.4, C.Wide * (1 - 0.07 * (n * 1.7 % 3))
	return middle + Vector3.new(wide * math.cos(a) + 0.09 * math.sin(n * 2.3), (n - 0.5) * CFG.Halyard.Thick * 0.85, wide * math.sin(a) + 0.09 * math.cos(n * 3.1))
end

-- Are the thin things on these ropes to be seen from here? With some room at the edge, so that nothing flickers.
function ShipRopes.fine(self: any): boolean
	self.thin = self.nearest < CFG.Seen[quality] * (self.thin and 1.12 or 1)
	return self.thin
end

-- big: how many at the front of the list stay when the thin ones are put away
local function show(self: any, parts: { BasePart }, big: number, thin: boolean)
	for n, p in parts do
		local home = if thin or n <= big then self.folder else nil
		if p.Parent ~= home then
			p.Parent = home
		end
	end
end

local function cord(name: string, long: number, color: Color3, parent: { BasePart }): BasePart
	local p = Instance.new("Part")
	p.Name, p.Color, p.Material, p.Size = name, color, Enum.Material.Fabric, Vector3.new(CFG.Halyard.Thick, CFG.Halyard.Thick, long)
	still(p)
	table.insert(parent, p)
	return p
end

local function coil(name: string, rings: number, parent: { BasePart })
	for _ = 1, rings * CFG.Coil.Sides do
		cord(name, 2 * CFG.Coil.Wide * math.sin(math.pi / CFG.Coil.Sides) * 1.12, Theme.Color.InkFaint, parent)
	end
end

-- One rope for everybody who hauls, from the mast to their fists, and loose from there to a coil on the planks. It is part of the ship: only what runs or swings is moved.
local LOOSE = 4 -- pieces of the loose end
function ShipRopes.halyards(self: any, now: number, fine: number)
	local thin = ShipRopes.fine(self)
	local mast = ShipConfig.hull(self.hull).mast
	local body = self.body
	for i, at in self.places do
		local line = self.lines[i]
		if at.job ~= "haul" then
			continue
		elseif i > self.hands or self.away[i] and not self.holds[at.post] or self.brace then
			if line then
				for _, p in line.all do
					p.Parent = nil
				end
			end
			continue
		elseif not line then
			local x, z = SailorPose.rope(at.who)
			local grip = CFrame.new(at.x, at.y, at.z) * CFrame.Angles(0, at.yaw, 0) * Vector3.new(x, CFG.Halyard.Grip * SailorData[at.who].h, z)
			local top = Vector3.new(mast.x and mast.x * 0.98 or at.x, mast.foot + (mast.top - mast.foot) * CFG.Halyard.Aloft, mast.z)
			local way = (top - grip).Unit
			local foot = grip - way * ((grip.Y - at.y - CFG.Halyard.Low * SailorData[at.who].h) / way.Y) -- straight through the fists to just below the lower one
			local all, aside = {}, CFrame.Angles(0, at.yaw, 0) * Vector3.new(1.5, 0, -0.5)
			local part = cord("Halyard", (top - foot).Magnitude, Theme.Color.InkFaint, all)
			line = { part = part, at = CFrame.lookAt((foot + top) / 2, top), foot = CFrame.lookAt(foot, top), marks = {}, all = all, who = at.who, tail = {}, ring = {}, from = foot, middle = Vector3.new(foot.X, at.y, foot.Z) + aside }
			for _ = 1, CFG.Marks do
				local m = cord("Whipping", CFG.Mark.Z, Theme.Color.Ink, all)
				m.Size = CFG.Mark
				table.insert(line.marks, m)
			end
			line.lies = ring(line.middle, 1, CFG.Coil.Sides / 2)
			for n = 1, LOOSE do
				table.insert(line.tail, cord("Halyard", (loose(foot, line.lies, n / LOOSE) - loose(foot, line.lies, (n - 1) / LOOSE)).Magnitude * 1.06, Theme.Color.InkFaint, all))
			end
			coil("Halyard", 1, line.ring)
			for n, p in line.ring do
				table.insert(all, p)
				body:add(p, strand(ring(line.middle, 1, n), ring(line.middle, 1, n + 1), p.Size.Z))
			end
			body:add(part, line.at)
			for _, list in { line.marks, line.tail } do
				for _, p in list do
					body:add(p, line.foot, true)
				end
			end
			self.lines[i] = line
		end
		if line.part.Parent ~= self.folder or line.thin ~= thin then
			line.thin = thin
			show(self, line.all, 1, thin)
		end
		if not thin then
			continue
		end
		-- every pull brings rope down: the whippings come from aloft and vanish in the coil
		local apart = 3.2
		local ran = SailorPose.run(now, i * PHASE) * SailorData[line.who].h
		for n, m in line.marks do
			body:put(m, line.foot * CFrame.new(0, 0, -(((n * apart - ran) % (CFG.Marks * apart)))), fine)
		end
		local swing = Vector3.new(0.16 * math.sin(now * 2.7), 0, 0.16 * math.cos(now * 2.1))
		for n, p in line.tail do
			local a, b = (n - 1) / LOOSE, n / LOOSE
			body:put(p, strand(loose(line.from, line.lies, a) + swing * (4 * a * (1 - a)), loose(line.from, line.lies, b) + swing * (4 * b * (1 - b)), p.Size.Z), fine)
		end
	end
end

-- When the line of hands pulls: at once when the captain wants another sail, and now and then to trim. A wave over the bow stops them.
function ShipRopes.beat(self: any, now: number, dt: number)
	if not self.set then
		self.set = self.sail
	elseif math.abs(self.sail - self.set) > CFG.Sail then
		self.set = self.sail
		if self.order and now < self.order + self.rounds * SailorPose.Round then
			self.rounds = math.max(self.rounds, math.ceil((now - self.order) / SailorPose.Round) + 1) -- still coming: one more
		else
			self.order, self.rounds = now + 0.25, CFG.Order
		end
	end
	local turn = now % CFG.Every
	if not self.order and self.sail > 0 and turn < 0.5 then
		self.order, self.rounds = now - turn + 0.5, CFG.Trim
	end
	if self.order and (now > self.order + self.rounds * SailorPose.Round or self.looms > 0.55 or self.brace or self.peril > 0) then
		self.order = nil
	end
	local since = self.order and now - self.order or -1
	local to = since >= -0.25 and self.order and 1 or 0
	self.pull += math.clamp(to - self.pull, -dt / 0.35, dt / 0.25)
	self.beatAt = self.order and math.max(since, 0) or 0
	local come = self.order and since > 0 and math.floor(since / SailorPose.Round) + SailorPose.come(since) or 0
	if come > 0 then
		local more = math.max(come - (self.come or 0), 0) * ShipRopes.Fall.Travel
		self.ran += more
		self.coil = math.min(self.coil + more / CFG.Coil.Turn, CFG.Coil.Rings[quality] + 0.99)
		self.hauled = now
	elseif now - self.hauled > CFG.Coil.Stow then
		self.coil = math.max(self.coil - dt * 0.8, 0)
	end
	self.come = come
end

-- How far the rope hangs below the fists at z: tight between them while they pull, in a bow when nobody does. held = every place where a fist has it, { z, how far it is pulled down there }.
local function sag(held: { { number } }, z: number, tight: number, hum: number): number
	for i = 2, #held do
		local a, b = held[i - 1], held[i]
		if (z - a[1]) * (z - b[1]) <= 0 then
			local gap = math.max(math.abs(b[1] - a[1]), 0.01)
			local u = math.abs(z - a[1]) / gap
			return a[2] + (b[2] - a[2]) * u + 4 * u * (1 - u) * (CFG.Slack.Sag * gap * (1 - tight) + hum * math.min(gap / 3, 1))
		end
	end
	return held[#held][2]
end

-- The rope they pull: down the mast, round a block, along the deck through every fist, and in a loose bow to the coil behind the last.
function ShipRopes.fall(self: any, fine: number)
	local first, last = self.places[self.gang[1] or 0], nil :: any
	for _, i in self.gang do
		if i <= self.hands then
			last = self.places[i]
		end
	end
	local rope = self.fall
	if not last then
		if rope then
			for _, p in rope.parts do
				p.Parent = nil
			end
		end
		return
	end
	local F, S, C, mast = ShipRopes.Fall, CFG.Slack, CFG.Coil, ShipConfig.hull(self.hull).mast
	local aft = first.z > mast.z and 1 or -1
	local block = Vector3.new(first.rope, first.y + F.High, mast.z + aft * 1.2)
	if rope and rope.rings ~= C.Rings[quality] then
		for _, p in rope.parts do
			self.body:drop(p)
			p:Destroy()
		end
		rope = nil
	end
	if not rope then
		local top = Vector3.new(mast.x or 0, mast.foot + (mast.top - mast.foot) * F.Up, mast.z)
		rope = { parts = {}, aloft = CFrame.lookAt((top + block) / 2, block), along = S.Pieces[quality], rings = C.Rings[quality], middle = Vector3.new(last.rope + 0.5, last.y, last.z + aft * F.Coil) }
		local ink = Theme.Color.InkFaint
		cord("Fall", (block - top).Magnitude + 0.1, ink, rope.parts)
		for _ = 1, rope.along do
			cord("Fall", (math.abs(last.z - block.Z) + 0.2) / rope.along * 1.08, ink, rope.parts)
		end
		for _ = 1, S.Tail do
			cord("Fall", 3.6 / S.Tail, ink, rope.parts)
		end
		coil("Fall", rope.rings, rope.parts)
		for _ = 1, CFG.Marks do
			cord("Whipping", CFG.Mark.Z, Theme.Color.Ink, rope.parts).Size = CFG.Mark
		end
		for k, p in rope.parts do
			self.body:add(p, rope.aloft, k > 1)
		end
		self.fall = rope
	end
	-- where the fists are
	local held, tight, watch = { { block.Z, 0 } }, 0, self.watch
	for n, i in self.gang do
		if i > self.hands then
			break
		end
		local at, hand = self.places[i], watch.hands[i]
		local w = SailorData[at.who].w
		local far, near, pulls = SailorPose.hauling(self.beatAt, F.Travel / w, self.pull)
		far, near, tight = far + (SailorPose.Wait - far) * hand.duck, near + (SailorPose.Wait - near) * hand.duck, math.max(pulls, n == 2 and watch.slip * 0.8 or 0)
		local down = n == 2 and F.Dip * watch.slip or 0
		table.insert(held, { at.z - aft * far * w, down })
		table.insert(held, { at.z - aft * near * w, down })
	end
	local since = self.beatAt % SailorPose.Round - 0.42
	local hum = since > 0 and self.pull > 0 and S.Hum * self.pull * math.sin(since * 70) * math.exp(-since * 7) or 0
	local finish = held[#held][1]
	local function on(u: number): Vector3
		local z = block.Z + (finish - block.Z) * u
		return Vector3.new(block.X, block.Y - sag(held, z, tight, hum), z)
	end
	local parts, body = rope.parts, self.body
	local n, a = 1, on(0)
	for k = 1, rope.along do
		n += 1
		local b = on(k / rope.along)
		body:put(parts[n], strand(a, b, parts[n].Size.Z), fine)
		a = b
	end
	local thin = self.thin == true
	if not thin and rope.thin == false and parts[1].Parent == self.folder then
		return
	end
	local lies = ring(rope.middle, math.floor(self.coil) + 1, C.Sides * 0.6)
	local from = a
	for k = 1, S.Tail do
		n += 1
		local b = loose(from, lies, k / S.Tail)
		body:put(parts[n], strand(a, b, parts[n].Size.Z), fine)
		a = b
	end
	for k = 1, rope.rings do
		for side = 1, C.Sides do
			n += 1
			local there = k == 1 or k + (side - 1) / C.Sides <= self.coil + 1
			parts[n].Transparency = there and 0 or 1
			if there then
				body:put(parts[n], strand(ring(rope.middle, k, side), ring(rope.middle, k, side + 1), parts[n].Size.Z))
			end
		end
	end
	for k = 1, CFG.Marks do -- the whippings come out of the block and vanish in the coil
		n += 1
		local u = (k / CFG.Marks + self.ran / math.abs(finish - block.Z)) % 1
		body:put(parts[n], strand(on(u), on(u + 0.01), CFG.Mark.Z), fine)
	end
	if parts[1].Parent ~= self.folder or rope.thin ~= thin then
		rope.thin = thin
		show(self, parts, 1 + rope.along, thin)
	end
end

function ShipRopes.strike(self: any)
	if self.rigged then
		for _, p in self.rig do
			self.body:drop(p)
			p:Destroy()
		end
		table.clear(self.rig)
		self.rigged = false
	end
end

function ShipRopes.setQuality(level: number)
	quality = math.clamp(level, 0, 3)
end

function ShipRopes.destroy(self: any)
	ShipRopes.strike(self)
	for _, line in self.lines do
		for _, p in line.all do
			p:Destroy() -- one put aside has no parent
		end
	end
	table.clear(self.lines)
	for _, p in self.fall and self.fall.parts or {} do
		p:Destroy()
	end
	self.fall = nil
end

return ShipRopes
]=] },
	{ "ShipFigures", 6122, 714144171, [=[
--!strict
-- Purpose: the bodies of the hired hands on a client: a copy of the dressed figure ShipSailors laid out, or plain pieces until it is there, all as parts that ride the joints of SailorPose.
-- Dependencies: SailorData, SailorPose, ShipBody, ElysiumTheme; ReplicatedStorage.ShipSailors (figures), ReplicatedStorage.LifePropModels (mallet, brush). Client only.
-- Public: ShipFigures.dressed(who) -> is the real figure there, .make(who, name, tool?) -> Figure { model, trim, parts, joints, rests, trims, trimJoints, trimRests, plain, tool? }, .give(figure) (kept for the next who needs one; never use it afterwards), .Tools.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local SailorData = require(Ships:WaitForChild("SailorData")) :: any
local SailorPose = require(Ships:WaitForChild("SailorPose")) :: any
local ShipBody = require(Ships:WaitForChild("ShipBody")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

export type Figure = {
	model: Model, trim: Folder, plain: boolean,
	parts: { BasePart }, joints: { string }, rests: { CFrame }, -- always drawn: limbs, head, hair
	trims: { BasePart }, trimJoints: { string }, trimRests: { CFrame }, -- belts, shoes, eyes, tools: near the camera only
	limbs: { { part: BasePart, joint: string, rest: CFrame } }, -- one for each joint: these are moved, everything else hangs on them
	tool: { part: BasePart, both: boolean, at: CFrame }?,
}

local ShipFigures = {}
-- The world's own tools. Both are modelled with the grip at 0 and the head at -Y; at = the middle of the mesh in SailorPose.tool's space.
ShipFigures.Tools = {
	mallet = { model = "PropMallet", both = false, at = CFrame.new(0, 0.36, 0) * CFrame.Angles(math.pi, 0, 0) },
	brush = { model = "PropScrubBrush", both = true, at = CFrame.new(0, -0.78, 0) },
} :: { [string]: { model: string, both: boolean, at: CFrame } }

-- The stand-in for somebody whose figure is not there: { size, colour }.
local PLAIN: { [string]: { any } } = {
	LowerTorso = { Vector3.new(2, 0.4, 1), "Fog" }, UpperTorso = { Vector3.new(2, 1.6, 1), "InkSoft" }, Head = { Vector3.new(1.2, 1.2, 1.2), "Ink" },
	UpperArm = { Vector3.new(1, 1.2, 1), "InkSoft" }, LowerArm = { Vector3.new(0.95, 1.35, 0.95), "Ink" }, UpperLeg = { Vector3.new(1, 1.3, 1), "Fog" }, LowerLeg = { Vector3.new(0.95, 1.25, 0.95), "Fog" }, Foot = { Vector3.new(1, 0.3, 1.05), "Ink" },
}

local SMALL = 0.75 -- studs: a piece thinner than this both ways is drawn near by only
local ARRIVE = 5 -- seconds a figure whose parts are all there may still wait for its clothes, meshes and pictures

local whole: { [string]: Model } = {}
local began: { [string]: number } = {} -- when all the parts of somebody had arrived
local function template(who: string): Model?
	if whole[who] and whole[who].Parent then
		return whole[who]
	end
	local folder = ReplicatedStorage:FindFirstChild("ShipSailors")
	local model = folder and folder:FindFirstChild(who) :: Model?
	if not model then
		return nil
	end
	local all, n = model:GetDescendants(), 0
	for _, d in all do
		n += d:IsA("BasePart") and d:GetAttribute("Rest") and 1 or 0
	end
	if n < (model:GetAttribute("Parts") or math.huge) then
		return nil -- still arriving
	end
	began[who] = began[who] or workspace:GetServerTimeNow()
	if #all < (model:GetAttribute("All") or 0) and workspace:GetServerTimeNow() - began[who] < ARRIVE then
		return nil -- the parts are there, what they wear is not
	end
	whole[who] = model
	return model
end

function ShipFigures.dressed(who: string): boolean
	return template(who) ~= nil
end

local function still(p: BasePart)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
end

local function plain(who: string, f: Figure)
	local d = SailorData[who]
	for _, name in SailorPose.Pieces do
		local look = PLAIN[name] or PLAIN[string.sub(name, 1, -2)]
		local p = Instance.new("Part")
		p.Size, p.Color = Vector3.new(look[1].X * d.w, look[1].Y * d.h / 0.82, look[1].Z), Theme.Color[look[2]]
		p.Material, p.TopSurface, p.BottomSurface = Enum.Material.Fabric, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		still(p)
		p.Parent = f.model
		local joint, at = SailorPose.hang(who, name)
		local m = d.parts[name]
		table.insert(f.parts, p)
		table.insert(f.joints, joint)
		table.insert(f.rests, CFrame.new(m[1] - at.X, m[2] - at.Y, m[3]))
	end
end

-- Eyes, lips, hair ties: nothing of them is left to see where belts and shoes are put away, so they go with them. Hands stay: an arm would end in a stump.
local function small(p: BasePart): boolean
	local s = p.Size
	local middle = s.X + s.Y + s.Z - math.max(s.X, s.Y, s.Z) - math.min(s.X, s.Y, s.Z)
	return not p.CastShadow and middle < SMALL and string.find(p.Name, "Hand$") == nil
end

-- Bodies put aside: a crew that shrinks, grows or changes ships takes them from here. Making one costs a copy of two dozen parts with their pictures.
local KEEP = 32
local spare: { [string]: { any } } = {}
local kept = 0

function ShipFigures.give(f: any)
	f.model.Parent, f.trim.Parent = nil, nil
	if f.plain or kept >= KEEP then
		f.model:Destroy()
		f.trim:Destroy()
		return
	end
	kept += 1
	spare[f.key] = spare[f.key] or {}
	table.insert(spare[f.key], f)
end

local function again(key: string, name: string): Figure?
	local list = spare[key]
	local f = list and table.remove(list)
	if not f then
		return nil
	end
	kept -= 1
	f.model.Name = name
	return f
end

local build: (who: string, name: string, tool: string?) -> Figure
function ShipFigures.make(who: string, name: string, tool: string?): Figure
	local key = who .. (tool or "")
	local f: any = again(key, name)
	if not f then
		f = build(who, name, tool)
		f.key = key
	end
	return f
end

function build(who: string, name: string, tool: string?): Figure
	local trim = Instance.new("Folder")
	trim.Name = "Trim"
	local source = template(who)
	local f: Figure = {
		model = source and source:Clone() or Instance.new("Model"), trim = trim, plain = source == nil,
		parts = {}, joints = {}, rests = {}, trims = {}, trimJoints = {}, trimRests = {}, limbs = {}, tool = nil,
	}
	f.model.Name = name
	if source then
		-- each copy is read by what its parts say of themselves. Never by their place in a list: what arrives late moves every place behind it
		for _, d in f.model:GetDescendants() do
			if not d:IsA("BasePart") then
				continue
			end
			local joint, rest = d:GetAttribute("Joint"), d:GetAttribute("Rest")
			if type(joint) ~= "string" or typeof(rest) ~= "CFrame" then
				d.Transparency = 1 -- belongs to nobody's body: it would stay behind in the middle of the world
			elseif d:GetAttribute("Trim") == true or small(d) then
				table.insert(f.trims, d)
				table.insert(f.trimJoints, joint)
				table.insert(f.trimRests, rest)
				d.Parent = trim
			else
				table.insert(f.parts, d)
				table.insert(f.joints, joint)
				table.insert(f.rests, rest)
			end
		end
	else
		plain(who, f)
	end
	-- the first piece of each joint carries the others of it: hair rides the head, a shoe the foot
	local first: { [string]: any } = {}
	local function hangs(parts: { BasePart }, joints: { string }, rests: { CFrame })
		for n, p in parts do
			local limb = first[joints[n]]
			if limb then
				ShipBody.weld(p, limb.part, limb.rest:Inverse() * rests[n])
			else
				limb = { part = p, joint = joints[n], rest = rests[n] }
				first[joints[n]] = limb
				table.insert(f.limbs, limb)
			end
		end
	end
	hangs(f.parts, f.joints, f.rests)
	hangs(f.trims, f.trimJoints, f.trimRests)
	local hum = f.model:FindFirstChildOfClass("Humanoid")
	if hum then -- only because drawn clothes need one: it may not think, walk, fall or die
		hum.EvaluateStateMachine = false
		for _, state in Enum.HumanoidStateType:GetEnumItems() do
			if state ~= Enum.HumanoidStateType.None and state ~= Enum.HumanoidStateType.Physics then
				hum:SetStateEnabled(state, false)
			end
		end
	end
	local held = tool and ShipFigures.Tools[tool]
	local props = held and ReplicatedStorage:FindFirstChild("LifePropModels")
	local mesh = props and held and props:FindFirstChild(held.model)
	if mesh and held and mesh:IsA("BasePart") then
		local p = mesh:Clone()
		still(p)
		p.CastShadow = false
		p.Parent = trim
		f.tool = { part = p, both = held.both, at = held.at }
	end
	return f
end

return ShipFigures
]=] },
	{ "ShipCrew", 43855, 1875810634, [=[
--!strict
-- Purpose: the hired hands of a ship at their work: on the halyards, at the bows, at the lookout, on a plank over the side while they mend her, all down together at "Brace".
-- Dependencies: ShipConfig, ShipDeck, ShipGunnery, Muster, SailorData, SailorPose, ShipFigures (their bodies), ShipBody, ShipRopes, CrewWatch, ElysiumUI. Client only; decoration, never part of the rules.
-- Public: ShipCrew.places(hullId) -> { { x, y, z, yaw, post, job, who } }, .new(hullId, parent) -> crew; crew:pose(cf, brace, now, distance, mending, stage?), crew:ride(cf) (only carried along), crew:held({ post = userId }) (the hand there steps aside), crew:shout(), crew:fired(battery, now), crew:alarm(now) (everybody at a bow stands to it), crew:destroy(); ShipCrew.setQuality(level), .begin() (once a frame, before the crews), .Apart, .phase(hullId, post), .steering(hullId) -> job; crew.sail, crew.rudder: what a hired rower goes by; crew.room (1 to 0.45): how near they count as being, so what they cost; crew.looms, crew.wet (0 to 1): a wave over the bow (ShipSim.looms), and water on deck.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local Muster = require(Ships:WaitForChild("Muster")) :: any
local SailorData = require(Ships:WaitForChild("SailorData")) :: any
local SailorPose = require(Ships:WaitForChild("SailorPose")) :: any
local ShipFigures = require(Ships:WaitForChild("ShipFigures")) :: any
local ShipRopes = require(Ships:WaitForChild("ShipRopes")) :: any
local ShipBody = require(Ships:WaitForChild("ShipBody")) :: any
local CrewWatch = require(Ships:WaitForChild("CrewWatch")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local CFG = {
	Range = 420, -- studs from the camera within which hands are drawn
	-- What a hand costs follows how far that one hand is from the camera, not the ship: on a long deck some are near and some far. By quality.
	Near = { [0] = 60, 75, 95, 110 }, -- studs within which belts, shoes, eyes and tools are drawn
	Shade = { [0] = 0, 75, 100, 120 }, -- studs within which a hand throws a shadow
	Look = 6, -- frames between two looks at how far one hand is
	Edge = 1.15, -- put away only beyond this much more, so that nothing flickers at the edge
	Lively = { { 60, 3 }, { 120, 5 }, { 240, 10 }, { math.huge, 45 } }, -- studs, and every how many frames the limbs of my own shipmates are looked at; in between they ride the ship, and nobody stands off the deck
	Others = { { 60, 5 }, { 120, 9 }, { 240, 18 }, { math.huge, 60 } }, -- the same for the people on other ships: a few times a second
	Fine = 0.0004, -- a limb is moved only when it goes further than this share of its distance from the camera: about half a dot of the picture
	Poses = { [0] = 3, 4, 6, 9 }, -- hands that move their limbs in one frame, over all ships, by quality, my own ship two thirds of them at most; whoever must wait rides the ship and comes first in the next
	Behind = 12, -- studs behind the camera from which a hand moves as seldom as the farthest
	Ropes = { { 150, 2 }, { math.huge, 8 } }, -- studs from the nearest hand, and every how many frames the hauled ropes are bent anew
	Few = { { 320, 0.5 }, { 220, 0.75 } }, -- studs from the nearest hand beyond which only this share of them is drawn
	Dress = 0.5, -- seconds between two looks whether somebody's real figure has arrived
	Alarm = 25, -- seconds the hands stay at the bows after the last shot
	Kick = 0.45, -- seconds a stock throws whoever stands behind it
	Hands = { [0] = 5, 8, 11, 16 }, -- at most, by quality
	Down = 0.2, -- the last of them is down this many seconds after the call
	Shout = 0.9, -- seconds the call is read
}

local ShipCrew = {}
ShipCrew.__index = ShipCrew
ShipCrew.Apart = 2.7 -- how far from the middle of the plank each of the two stands
local quality = 2
local left = math.huge -- poses still free in this frame
local PHASE = ShipRopes.Phase

-- Who does which work. The rest of the crew is dealt out in turn.
local AT_POST = { sails = { "BoatAesir", "haul" }, mend = { "SeWright", "caulk" }, watch = { "SeCaller", "look" }, oil = { "BayMender", "lamp" }, fore = { "Fisher", "rail" }, helm = { "Fisher", "row" } }
local OTHERS = { "DeckOrc", "BoatWoman", "SeMender", "DeckTiefling", "Fisher", "BoatAesir", "BayMender" }
local TOOLS: { [string]: string } = { caulk = "mallet", scrub = "brush" } -- what a kind of work has in its hands (ShipFigures.Tools)
-- Decks too full for the general rule: where the other hands stand, { x, z, yaw, where their fists lie on her side: how far apart from the middle, up from the planks, out from the chest (studs) }.
local SPOTS: { [string]: { { number } } } = {
	Bulwark = { { 33.4, 32.2, -math.pi / 2 }, { -33.4, 32.2, math.pi / 2 }, { -33.4, -72.4, math.pi / 2 }, { 33.4, -72.4, -math.pi / 2 }, { -7.8, -107.4, 0 }, { 22.6, -10.4, -math.pi / 2 }, { 5, -52, 0.5 }, { -20, 92, math.pi / 2 }, { -9.5, 29.5, 0.4 }, { 24, -96, -0.4 } },
	Deepmaw = { { -23.7, -59.5, math.pi / 2 }, { 21.7, -44.6, -0.9 }, { 23.2, -17, -math.pi / 2 }, { -23.2, 37.4, math.pi / 2 }, { -11.7, -88.4, 0 }, { 5, 14, math.pi }, { -12.5, -45, 0.9 }, { -15, 76, math.pi / 2 }, { 9.6, 62, 0.2 } },
	StormCutter = { { -4.9, 15, math.pi / 2 }, { 4.6, 24, -math.pi / 2 }, { -4.6, -7, math.pi / 2 } },
	Lifter = { { 18.4, 5, -math.pi / 2 }, { 8, 30, -0.4 }, { -18.2, -10, math.pi / 2 }, { -5, -24, 0.3 } },
	Cog = { { 12.1, -8.9, -math.pi / 2, 1.1, 3.9, 1.7 }, { -11.7, -15.1, math.pi / 2, 1.1, 3.9, 1.65 }, { -7.3, 34.4, math.pi / 2, 0.9, 3.6, 1.9 } },
}
-- Posts of the muster whose rail is not where a rail is on most hulls: one step nearer to it, then the fists as above, then a step to the right.
local HOLDS: { [string]: { [string]: { number } } } = {
	WhiteOak = { fore = { -1.5 } }, -- behind her bitts
	Jaeger = { oil = { 0, nil, nil, nil, 3 } :: any }, BellTender = { mend = { 0, nil, nil, nil, -1 } :: any },
	Cog = { fore = { -0.5, 0.5, 3.1, 2.2 }, mend = { 0.3, 1.1, 3, 1.7, -1 } }, -- both hands on her stem; her clamp under the rail
}
-- Mounted bows with timber, logs or a frame behind them: how far from the keel their hand stands, and how much further aft than the bow, from the foremost bow to the last (model/clear_places.py finds them).
local BEHIND: { [string]: { [number]: { number } } } = {
	WhiteOak = { { 12.6, 0 }, { 10.4, 0 }, { 10.1, 0 }, { 12.6, 0 } },
	Ironside = { { 9.2, 1.5 }, { 11.4, 0 }, { 12.9, 0 }, { 13.3, 0 }, { 12.8, 0 }, { 11.8, -3.5 } },
	Jaeger = { [6] = { 14.45, 1 }, [7] = { 15, -1.5 } },
}
-- Decks with room for a line of hands on one rope: x of the rope, z of each, nearest to the mast first. They stand on either side of it in turn with their faces to the rope, so that it runs clear before every chest.
local GANGS: { [string]: { rope: number, z: { number } } } = {
	Cog = { rope = -1.6, z = { -8, -11.4, -14.8 } }, -- between the two beams across her deck; the hatch lies aft of the mast
}
-- Planks that are laid in a curve and stand higher than the flat floor people walk on: the floor it is for, how high amidships, how much lower towards the sides (times x * x).
local CURVED: { [string]: { floor: number, high: number, falls: number } } = { Cog = { floor = 8.64, high = 8.98, falls = 0.0017 } }
local GANG = { "SeMender", "BoatWoman", "Fisher" }

local function planks(hullId: string, list: { any }): { any }
	local c = CURVED[hullId]
	for _, p in c and list or {} do
		if math.abs(p.y - c.floor) < 0.1 then
			p.y = c.high - c.falls * p.x * p.x
		end
	end
	return list
end


-- Where they stand: one at every post but the wheel, then one behind each bow. Facing outboard.
function ShipCrew.places(hullId: string): { { x: number, y: number, z: number, yaw: number, post: string?, job: string, who: string } }
	local list: { any } = {}
	local rowed = ShipConfig.hull(hullId).rowed
	for _, p in Muster.list(hullId) do
		if rowed then -- one pair of oars, one hand: whoever comes to row sends them ashore
			if p.id == "helm" then
				table.insert(list, { x = p.x, y = p.y, z = p.z, yaw = p.yaw, post = "helm", who = AT_POST.helm[1], job = "row" })
			end
			continue
		end
		if p.id ~= "helm" and p.id ~= "port" and p.id ~= "starboard" then
			local h = HOLDS[hullId] and HOLDS[hullId][p.id]
			local near, aside = h and h[1] or 0, h and h[5] or 0
			table.insert(list, { x = p.x - math.sin(p.yaw) * near + math.cos(p.yaw) * aside, y = p.y, z = p.z - math.cos(p.yaw) * near - math.sin(p.yaw) * aside, yaw = p.yaw, post = p.id, who = AT_POST[p.id][1], job = AT_POST[p.id][2], hold = h and h[2] and { h[2], h[3], h[4] } or nil })
		end
	end
	local function floor(x: number, z: number): number?
		for _, f in ShipDeck.floors(hullId) do
			if x >= f.x0 and x <= f.x1 and z >= f.z0 and z <= f.z1 then
				return f.y
			end
		end
		return nil
	end
	local function add(x: number, z: number, yaw: number, hold: { number }?, job: string?)
		local y = floor(x, z)
		if y then
			table.insert(list, { x = x, y = y, z = z, yaw = yaw, post = x < 0 and "port" or "starboard", who = OTHERS[#list % #OTHERS + 1], job = job or "rail", hold = hold })
		end
	end
	if rowed then
		return planks(hullId, list)
	end
	local hull = ShipConfig.hull(hullId)
	if hull.bank then -- the rest sit to the oars, from amidships outward, a pair at a time
		for i = 0, #hull.bank.locks * 2 - 1 do
			local n = math.floor(i / 2)
			local oar = math.ceil(#hull.bank.locks / 2) + (n % 2 == 0 and -1 or 1) * math.ceil(n / 2)
			local lock, side = hull.bank.locks[oar], i % 2 == 0 and 1 or -1
			if lock then
				table.insert(list, { x = side * (lock.x - hull.bank.Inboard + 0.6), y = hull.deck, z = lock.z - hull.bank.Seat, yaw = math.pi, oar = oar, post = side < 0 and "port" or "starboard", who = OTHERS[i % #OTHERS + 1], job = "row" })
			end
		end
		return planks(hullId, list)
	elseif SPOTS[hullId] then
		for _, p in SPOTS[hullId] do
			-- who stands square to her has a side before them; who stands at an angle has only the deck, and that wants scrubbing
			local square = math.abs(p[3] / (math.pi / 2) - math.round(p[3] / (math.pi / 2))) < 0.01
			add(p[1], p[2], p[3], p[4] and { p[4], p[5], p[6] }, square and "rail" or "scrub")
		end
		local gang = GANGS[hullId]
		for i, z in gang and gang.z or {} do
			local who, side, aft = GANG[(i - 1) % #GANG + 1], i % 2 == 1 and 1 or -1, z > hull.mast.z and 1 or -1
			local x = gang.rope + aft * side * SailorPose.Off * SailorData[who].h
			local y = floor(x, z)
			if y then
				table.insert(list, { x = x, y = y, z = z, yaw = aft * side * math.pi / 2, who = who, job = "heave", side = side, rope = gang.rope })
			end
		end
		return planks(hullId, list)
	end
	local wheel, mast = ShipDeck.wheel(hullId), hull.mast
	if hull.crew.max >= 10 then -- a second pair of arms on the halyards, and an officer beside the wheel
		local y = floor(-hull.beam * 0.22, mast.z - 2)
		if y then
			table.insert(list, { x = -hull.beam * 0.22, y = y, z = mast.z - 2, yaw = 0.5, who = "SeMender", job = "haul" })
		end
		table.insert(list, { x = wheel.x - math.min(hull.beam * 0.22, 7.2), y = wheel.y, z = wheel.z - 3, yaw = 0.2, who = "BoatCaptain", job = "officer" })
	end
	local port, starboard = ShipGunnery.mounts(hullId, "port"), ShipGunnery.mounts(hullId, "starboard")
	for i = 1, #port do
		-- port and starboard in turn, so a small crew still stands on both sides
		local s, p = starboard[i], port[#port + 1 - i]
		local a, b = BEHIND[hullId] and BEHIND[hullId][i], BEHIND[hullId] and BEHIND[hullId][#port + 1 - i]
		add(a and a[1] or s.x * 0.68, s.z + (a and a[2] or 0), -math.pi / 2, nil, "bow")
		add(b and -b[1] or p.x * 0.68, p.z + (b and b[2] or 0), math.pi / 2, nil, "bow")
	end
	if #port == 0 then
		for i = 1, math.min(hull.crew.max, 6) do
			local side = i % 2 == 0 and 1 or -1
			add(side * hull.beam * 0.26, hull.length * (-0.26 + 0.085 * i), -side * math.pi / 2)
		end
	end
	return planks(hullId, list)
end

-- The beat somebody at a post works to, hired or not: the rope runs to the same one.
function ShipCrew.phase(hullId: string, post: string): number
	for i, p in ShipCrew.places(hullId) do
		if p.post == post then
			return i * PHASE
		end
	end
	return 0
end

-- How far somebody has let the work go and holds on instead, 0 to 1. Not all at once: the steady ones stay longest, and whoever steers never does.
function ShipCrew.fear(peril: number, phase: number, job: string): number
	if peril <= 0 or job == "helm" or job == "tiller" or job == "row" then
		return 0
	end
	local k = math.clamp((peril * 1.3 - phase * 0.618 % 1) / 0.3, 0, 1)
	return k * k * (3 - 2 * k)
end

-- How somebody stands at what she is steered with: SailorPose's job.
function ShipCrew.steering(hullId: string): string
	local h = ShipConfig.hull(hullId)
	return h.rowed and "row" or h.tiller and "tiller" or "helm"
end

function ShipCrew.setQuality(level: number)
	quality = math.clamp(level, 0, 3)
	ShipRopes.setQuality(level)
end

-- A new frame: so many hands may move their limbs in it, over all ships. The crew that is posed first (the player's own) has the first right.
function ShipCrew.begin()
	left = CFG.Poses[quality]
end

-- Where the right fist of somebody at the rail lies, as SailorPose measures it.
function ShipCrew.wood(at: any): any
	local d = SailorData[at.who]
	return at.hold and { at.hold[1] / d.w, at.hold[2] / d.h, -at.hold[3] / d.h } or nil
end

-- Down under a wave: behind the rail, behind the rope they hold, or flat on the planks.
function ShipCrew.down(self: any, i: number, job: string, now: number, phase: number, fist: number): any
	local at = self.places[i]
	if job == "haul" then
		local h = SailorPose.Halyard
		return SailorPose.at("low", now, phase, { { h[1], h[2], h[3], h[4], self.wet } })
	elseif job == "heave" then
		return SailorPose.at("low", now, phase, { { at.side, at.side * 0.75, ShipRopes.Fall.High / SailorData[at.who].h, -SailorPose.Off, self.wet } })
	end
	return SailorPose.at("duck", now, phase, { { fist, job == "rail" and 1 or 0, self.wet }, ShipCrew.wood(at) })
end

-- Water on deck takes a foot from under the second of a line, and the next one has their arm before they are gone.
function ShipCrew.stumble(self: any, i: number, pose: any, now: number, phase: number): any
	local watch, gang = self.watch, self.gang
	local k = i == gang[2] and watch.slip or i == gang[3] and watch.catch or 0
	if k <= 0 or gang[3] > self.hands or self.away[gang[2]] or self.away[gang[3]] then
		return pose
	end
	local at, one, two = self.places[i], self.places[gang[2]], self.places[gang[3]]
	local d, falls = SailorData[at.who], i == gang[2]
	local me = CFrame.new(at.x, at.y, at.z) * CFrame.Angles(0, at.yaw, 0)
	local towards = me:PointToObjectSpace(Vector3.new(one.rope, 0, falls and two.z or one.z)).X > 0 and 1 or -1
	local meet = me:PointToObjectSpace(Vector3.new(one.rope, at.y + ShipRopes.Fall.High + (falls and 0.35 or 0.15), one.z + (two.z - one.z) * (falls and 0.5 or 0.36)))
	local rope = { -towards * SailorPose.Wait, (ShipRopes.Fall.High - (falls and ShipRopes.Fall.Dip or 0)) / d.h, -SailorPose.Off }
	return SailorPose.mix(pose, SailorPose.at(falls and "slide" or "catch", now, phase, { { towards }, rope, { meet.X / d.w, meet.Y / d.h, meet.Z / d.h } }), k)
end

-- At a mounted bow: a hand on the stock while it is quiet, the cheek on it while there is somebody to shoot at, and the throw of it when it looses.
function ShipCrew.atBow(self: any, battery: string?, now: number, phase: number, ready: number): any
	local pose = SailorPose.at("tend", now, phase)
	if ready <= 0 then
		return pose
	end
	local aim = SailorPose.at("aim", now, phase)
	local since = now - (self.shots[battery or ""] or -10) - phase * 0.618 % 1 * 0.12
	if since > 0 and since < CFG.Kick then
		aim = SailorPose.mix(aim, SailorPose.at("kick", now, phase), since < 0.06 and since / 0.06 or 1 - (since - 0.06) / (CFG.Kick - 0.06))
	end
	return ready >= 1 and aim or SailorPose.mix(pose, aim, ready)
end

-- The same work in rough water and under a breaking sea: wide feet or a fist on the rail, a look at the wave, down, and the water shaken off.
function ShipCrew.weather(self: any, i: number, pose: any, job: string, yaw: number, now: number, phase: number): any
	local watch = self.watch
	local hand = watch.hands[i]
	local co, si = math.cos(yaw), math.sin(yaw)
	local x, z = watch.swayX * co - watch.swayZ * si, watch.swayX * si + watch.swayZ * co
	local fist = i % 2 == 0 and 1 or -1
	local rail = job == "rail"
	if rail then
		-- the first take hold early, the last when nobody can stand any more
		local k = math.clamp((watch.rough * 1.25 - phase * 0.618 % 1 * 0.6) / 0.35, 0, 1)
		if k > 0 then
			pose = SailorPose.mix(pose, SailorPose.at("hang", now, phase, { { x, -z, fist }, ShipCrew.wood(self.places[i]) }), k * k * (3 - 2 * k))
		end
	elseif job ~= "heave" then
		pose = SailorPose.sea(pose, watch.rough, x, -z)
	end
	pose = SailorPose.heed(pose, hand.heed * (1 - hand.duck), -yaw, i == watch.caller and job ~= "heave")
	if hand.soaked > 0 and job ~= "heave" then -- whoever has a rope in hand goes straight back to it
		local after = rail and hand.role == "cling" and "grasp" or hand.role == "wipe" and "wipe" or "soaked"
		pose = SailorPose.mix(pose, SailorPose.at(after, hand.since, phase, rail and { {}, ShipCrew.wood(self.places[i]) } or nil), hand.soaked)
	end
	if hand.duck > 0.005 then
		pose = SailorPose.mix(pose, ShipCrew.down(self, i, job, now, phase, fist), hand.duck)
		-- the arm that goes over the head goes round before the face, not through the shoulder
		local held = job == "haul" and 1 or job == "heave" and self.places[i].side or fist
		local over = pose[held < 0 and "R" or "L"]
		over[3] -= 3.6 * hand.duck * (1 - hand.duck)
	end
	return ShipCrew.stumble(self, i, pose, now, phase)
end

function ShipCrew.new(hullId: string, parent: Instance): any
	local places = ShipCrew.places(hullId)
	local self = setmetatable({
		hull = hullId, places = places, parent = parent, figures = {} :: { any }, nearest = 0, mine = false, share = 1, hands = 0, brace = false, called = -10, folder = Instance.new("Folder"), away = {}, holds = {},
		rig = {}, rigged = false, lines = {} :: { any }, body = nil :: any, frame = 0, sail = 0, rudder = 0, peril = 0, hole = 0,
		looms = 0, wet = 0, room = 1, watch = CrewWatch.new(#places), order = nil :: number?, rounds = 0, ran = 0, pull = 0, coil = 0, hauled = -99, gang = {} :: { number }, beatAt = 0, set = nil :: number?, fall = nil :: any,
		alarmed = -1e9, ready = 0, shots = {} :: { [string]: number }, dressAt = 0,
	}, ShipCrew)
	self.folder.Name = "Crew"
	self.body = ShipBody.new("CrewKeel", self.folder) -- all hands and their ropes hang on this one and ride with the deck
	for i, at in places do
		if at.job == "heave" then
			table.insert(self.gang, i)
		end
	end
	return self
end

local function grow(self: any)
	local i = self.hands + 1
	local at = self.places[i]
	local f = ShipFigures.make(at.who, "Hand" .. i, TOOLS[at.job])
	if not f.shades then -- a new body; one from the spares has been through this
		f.shade, f.shades = true, {}
		for _, p in f.parts do
			if p.CastShadow then
				table.insert(f.shades, p)
			end
		end
	end
	f.near, f.due, f.gone = false, false, false
	-- at their post from the first moment, before anybody can see them: a body comes from wherever it was last, perhaps far from the ship
	local middle = CFrame.new(at.x, at.y + 3, at.z)
	for _, limb in f.limbs do
		self.body:add(limb.part, middle, true)
	end
	if f.tool then
		self.body:add(f.tool.part, middle, true)
	end
	f.model.Parent = self.folder
	self.figures[i] = f
	self.hands = i
end

local function shrink(self: any, hands: number)
	for i = self.hands, hands + 1, -1 do
		local f = self.figures[i]
		f.model.Parent, f.trim.Parent = nil, nil
		for _, limb in f.limbs do
			self.body:drop(limb.part)
		end
		if f.tool then
			self.body:drop(f.tool.part)
		end
		ShipFigures.give(f)
		self.figures[i] = nil
	end
	self.hands = math.min(self.hands, hands)
end

-- One more figure a frame at most, so that a ship coming into sight costs no stutter; and a plain one makes room as soon as the real one has arrived.
local function muster(self: any, now: number): boolean
	local hands = math.min(#self.places, CFG.Hands[quality])
	local share = 1
	for _, few in CFG.Few do
		if share == 1 and self.nearest > few[1] * (self.share <= few[2] and 1 or CFG.Edge) then
			share = few[2]
		end
	end
	self.share = share
	hands = math.ceil(hands * share)
	if self.hands > hands then
		shrink(self, hands)
	elseif self.hands < hands then
		grow(self)
		return true
	elseif now > self.dressAt then
		self.dressAt = now + CFG.Dress
		for i, f in self.figures do
			if f.plain and ShipFigures.dressed(self.places[i].who) then
				shrink(self, i - 1)
				grow(self)
				return true
			end
		end
	end
	return false
end

-- A figure's limbs, its joints being where they are: only those that have really moved.
local function put(self: any, f: any, feet: CFrame, joints: { [string]: CFrame }, h: number, still: boolean)
	local body, fine = self.body, f.far * self.room * CFG.Fine
	for _, limb in f.limbs do
		body:put(limb.part, feet * joints[limb.joint] * limb.rest, fine)
	end
	if f.tool and f.near then
		f.tool.part.Transparency = still and 1 or 0
		body:put(f.tool.part, feet * SailorPose.tool(joints, h, f.tool.both) * f.tool.at, fine)
	end
end

-- What this hand shows at its distance, and how often it moves. off: the way to it from the camera; look: where the camera looks. away: a player has their post. True when something has just come back that has to be found its place.
local function detail(self: any, f: any, off: Vector3, look: Vector3, away: boolean): boolean
	local far = off.Magnitude / self.room
	local lively = if self.mine then CFG.Lively else CFG.Others
	f.far, f.every = far, lively[#lively][2]
	if off:Dot(look) > -CFG.Behind then
		for _, l in lively do
			if far < l[1] then
				f.every = l[2]
				break
			end
		end
	end
	if away ~= f.gone then
		f.gone = away
		f.model.Parent = if away then nil else self.folder
	end
	local near = not away and far < CFG.Near[quality] * (f.near and CFG.Edge or 1)
	local shade = far < CFG.Shade[quality] * (f.shade and CFG.Edge or 1)
	if shade ~= f.shade then
		f.shade = shade
		for _, p in f.shades do
			p.CastShadow = shade
		end
	end
	if near == f.near then
		return false
	end
	f.near = near
	f.trim.Parent = near and self.folder or nil
	return near
end

-- Somebody shoots, or is shot at: whoever has a bow stands to it.
function ShipCrew.alarm(self: any, now: number)
	self.alarmed = now
end

function ShipCrew.fired(self: any, battery: string, now: number)
	self.alarmed, self.shots[battery] = now, now
end

-- mending: the carpenter and a second hand are at the planks, over the side when there is a stage (ShipDeck.stage). A call to brace comes first.
-- brace: does the captain hold it? The movement is one for all of them, with a hair's breadth between the first and the last.
function ShipCrew.pose(self: any, cf: CFrame, brace: boolean, now: number, distance: number, mending: boolean?, stage: any)
	if distance > CFG.Range then
		self.folder.Parent = nil
		return
	end
	self.frame += 1
	self.body:move(cf)
	local lens = workspace.CurrentCamera
	local eye = lens and cf:PointToObjectSpace(lens.CFrame.Position) or Vector3.new(0, 0, distance) -- the camera, as the ship sees it
	local look = lens and cf:VectorToObjectSpace(lens.CFrame.LookVector) or Vector3.zero
	local new = muster(self, now) and self.hands or 0 -- whoever has just come has to be found a place
	local hands = self.hands
	if self.folder.Parent ~= self.parent then
		self.folder.Parent = self.parent
	end
	if brace ~= self.brace then
		self.brace, self.called = brace, now
	end
	if stage then
		ShipRopes.rig(self, stage)
	else
		ShipRopes.strike(self)
	end
	local up = cf:VectorToObjectSpace(Vector3.yAxis)
	local watch, before = self.watch, self.seen or now
	self.seen = now
	watch:step(now, self.looms, self.wet, up.X, up.Z)
	ShipRopes.beat(self, now, math.clamp(now - before, 0, 0.1))
	local every = if self.nearest < CFG.Ropes[1][1] then CFG.Ropes[1][2] else CFG.Ropes[2][2]
	if self.frame % every == 0 or not self.bent then
		self.bent = true
		local fine = math.min(self.nearest, CFG.Range) * CFG.Fine
		ShipRopes.halyards(self, now, fine)
		ShipRopes.fall(self, fine)
	end
	local since = now - self.called
	self.ready = math.clamp(self.ready + (now - self.alarmed < CFG.Alarm and 2 or -0.7) * math.clamp(now - before, 0, 0.1), 0, 1)
	local ready = self.ready * self.ready * (3 - 2 * self.ready)
	-- two at the planks: the carpenter's hand (or a player) and the first of those who only wait at a bow
	local free, nearest = nil :: number?, math.huge
	for i = 1, hands do
		local at = self.places[i]
		local figure = self.figures[i]
		local away = self.away[i] == true
		local fresh = i == new or figure.gone and not away
		if fresh or away ~= figure.gone or (self.frame + i) % CFG.Look == 0 then
			fresh = detail(self, figure, Vector3.new(at.x, at.y + 3, at.z) - eye, look, away) or fresh
		end
		nearest = math.min(nearest, figure.far)
		if away then
			continue
		end
		local second = mending and not free and (at.post == "port" or at.post == "starboard")
		if second then
			free = i
		end
		-- near by a third of them move their limbs each frame: twenty poses a second. Farther off, and on other ships, fewer do. Whoever does not is carried by the deck and costs nothing.
		if not fresh then
			figure.due = figure.due or (self.frame + i) % figure.every == 0
			if not figure.due or left <= (self.mine and CFG.Poses[quality] // 3 or 0) then
				continue
			end
		end
		figure.due = false
		left -= 1
		local late = (i * 0.618 % 1) * CFG.Down * 0.4
		local k = math.clamp((since - late) / (brace and CFG.Down * 0.6 or 0.5), 0, 1)
		k = k * k * (3 - 2 * k)
		if not brace then
			k = 1 - k
		end
		local phase, job = i * PHASE, at.job
		local x, y, z, yaw = at.x, at.y, at.z, at.yaw
		if mending and (at.post == "mend" or second) then
			job = (at.post == "mend" or self.holds.mend) and "mend" or "hold" -- one hammers, the other holds the board
			if stage then
				-- a player at the planks has the after end
				local fore = at.post == "mend" or self.holds.mend ~= nil
				x, y, z, yaw = stage.x, stage.y, stage.z + (fore and -1 or 1) * ShipCrew.Apart, stage.side * math.pi / 2
				k = 0
			end
		end
		local d = SailorData[at.who]
		local grip = nil :: any
		if job == "row" or job == "tiller" then
			grip = ShipDeck.grip(self.hull, at, d.h, d.w, now, self.sail, self.rudder)
		elseif job == "heave" then
			grip = { { at.side, ShipRopes.Fall.High / d.h, ShipRopes.Fall.Travel / d.w, self.pull } }
		end
		if job == "rail" and at.hold then
			grip = { {}, ShipCrew.wood(at) }
		end
		local pose = job == "bow" and ShipCrew.atBow(self, at.post, now, phase, ready) or SailorPose.at(job, job == "heave" and self.pull > 0 and self.beatAt or now, phase, grip)
		if job ~= "row" and job ~= "tiller" and job ~= "helm" and not (mending and (at.post == "mend" or second)) then
			pose = ShipCrew.weather(self, i, pose, job, yaw, now, phase)
		end
		local afraid = ShipCrew.fear(self.peril, phase, job)
		if afraid > 0 then
			pose = SailorPose.mix(pose, SailorPose.at("cling", now, phase, { { self.hole - yaw } }), afraid)
		end
		if k > 0 then
			pose = SailorPose.mix(pose, job == "heave" and ShipCrew.down(self, i, job, now, phase, 1) or SailorPose.at("brace", now, phase), k)
		end
		-- the soles stay on the planks, the body above them stays upright against the lean of the deck
		local feet = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
		local lean = feet:VectorToObjectSpace(up) * (1 - 0.7 * k)
		-- a brush wants two hands: whoever needs one of them for something else has laid it down
		local busy = figure.tool and figure.tool.both and (k > 0.05 or afraid > 0.05 or watch.rough > 0.5 or watch.hands[i].duck > 0.05 or watch.hands[i].soaked > 0.05)
		put(self, figure, feet, SailorPose.joints(pose, d.h, d.w, lean.X, lean.Z), d.h, busy)
	end
	self.nearest = if hands > 0 then nearest else distance
end

-- Nobody is looking: the deck carries them, nobody moves.
function ShipCrew.ride(self: any, cf: CFrame)
	if self.folder.Parent then
		self.body:move(cf)
	end
end

-- Posts that players hold. One hired figure makes room at each: the nearest to the post.
function ShipCrew.held(self: any, at: { [string]: number })
	table.clear(self.away)
	self.holds = at
	for id in at do
		local post = Muster.post(self.hull, id)
		local best, far = nil :: number?, math.huge
		for i, p in post and self.places or {} do
			local d = (p.x - post.x) ^ 2 + (p.z - post.z) ^ 2
			if p.post == id and d < far then
				best, far = i, d
			end
		end
		if best then
			self.away[best] = true
		end
	end
end

-- The mate's call, written over the deck so it is read without sound.
function ShipCrew.shout(self: any)
	local on = nil
	for i = 1, self.hands do
		if not self.away[i] then
			on = self.figures[i].parts[1]
			break
		end
	end
	if not on then
		return
	end
	if not self.call then
		local board = Instance.new("BillboardGui")
		board.Name, board.Size, board.StudsOffset, board.AlwaysOnTop = "Call", UDim2.fromOffset(160, 32), Vector3.new(0, 5, 0), true
		local label = UI.text("HudValue", "Brace!", { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = board })
		UI.halo(label)
		self.call = board
	end
	self.call.Adornee = on
	self.call.Parent = self.folder
	self.callAt = (self.callAt or 0) + 1
	local mine = self.callAt
	task.delay(CFG.Shout, function()
		if self.callAt == mine and self.call then
			self.call.Parent = nil
		end
	end)
end

function ShipCrew.destroy(self: any)
	self.callAt = nil
	if self.call then
		self.call:Destroy()
		self.call = nil
	end
	ShipRopes.destroy(self)
	shrink(self, 0)
	self.body:destroy()
	self.folder:Destroy()
end

return ShipCrew
]=] },
	{ "ShipStation", 21787, 3026555498, [=[
--!strict
-- Purpose: a player's side of a post that is not the wheel: the prompt beside it, the keys, the view along the bows, the work the post asks for, marks on the sea.
-- Dependencies: ShipClient (through .init), ReplicatedStorage.Ships (Muster, ShipConfig, ShipControls, ShipCrew, ShipFleet, ShipGunnery, ShipSim, ShipView), Sea, ElysiumUI.
-- Public: ShipStation.init(client), .start(), .frame(now, dt, ship?, helm), .post() -> id?, .muster() -> the roll?, .on (events from MusterService and ShipService), .leave(), .stop().

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Ships = script.Parent :: any
local Muster = require(Ships:WaitForChild("Muster")) :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipView = require(Ships:WaitForChild("ShipView")) :: any
local ShipCrew = require(Ships:WaitForChild("ShipCrew")) :: any
local ShipControls = require(Ships:WaitForChild("ShipControls")) :: any
local ShipFleet = require(Ships:WaitForChild("ShipFleet")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any
local Items = (require(ReplicatedStorage:WaitForChild("ItemData")) :: any).Items
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local player = Players.LocalPlayer
local K, C = Enum.KeyCode, UI.Color

local CFG = {
	Holder = "post", -- the name under which ShipControls knows the posts
	Priority = 2900, -- over walking and fighting, under the wheel
	RopesFirst = 1, -- studs by which the shrouds win from a post that is as near
	Low = -0.6, High = 0.35, -- how far a gunner may look down and up
	Level = 0.17, -- level sight is a shot at middle range, as at the wheel
	Behind = 8.5, Above = 8.5, -- where a gunner's eye is, from the post: straight behind, over the head
	Turn = math.rad(58), -- how far a gunner may look to each side of the bows
	TurnCask = math.rad(100), -- and round to either rail with a cask
	Knock = 0.75, -- seconds between two blows of the hammer
	Marks = 8,
	Settle = 0.6, -- seconds without a step after which I am back at the work
}

-- What the keys do at each post: { main, second }. Words of the plate; nil: that key does nothing there.
local WORK: { [string]: { main: string, second: string?, quiet: string } } = {
	sails = { main = "Haul", quiet = "The sails stand well" },
	port = { main = "Loose", second = "Oil bolts", quiet = "Ready" },
	starboard = { main = "Loose", second = "Oil bolts", quiet = "Ready" },
	fore = { main = "Throw", second = "Cut the line", quiet = "Ready" },
	oil = { main = "Roll a cask over", quiet = "Ready" },
	mend = { main = "Strike", quiet = "Hammer, nails and planks lie here" },
	watch = { main = "Call it out", quiet = "Look at a thing on the water and call it out" },
}

local ShipStation = {}
local client: any
local post: string? = nil
local roll: any = nil -- the server's last word on the crew of the ship under my feet
local near: any = nil -- the post I could take
local look = { yaw = 0, pitch = -0.1 }
local haulUntil, orderUntil, knockAt = 0, 0, 0
local order = ""
local plate: any
local steppedAt, overside = -10, false
local settle: (ship: any) -> ()
local pressed: RBXScriptConnection? = nil
local under: number? = nil -- the ship of the last frame
local points = table.create(64, Vector3.zero)
local marks: { any } = {} -- { gui, label, key, x, z, till, ship?, userId? }

local function me(): number
	return player.UserId
end

local function alive(): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return char ~= nil and not (hum and hum.Health <= 0)
end

local function battery(ship: any): string?
	for _, b in post and Muster.Posts[post].batteries or {} do
		if ShipConfig.hull(ship.hull).batteries[b] then
			return b
		end
	end
	return nil
end

---------------------------------------------------------------------- the plate over the action bar

local function buildPlate()
	local screen, gui = UI.screen("ShipPost", 6)
	local box = UI.panel({ Name = "Post", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -140), Size = UDim2.fromOffset(340, 84), Parent = screen }, { plate = true })
	UI.padding(box, 10, 14)
	local title = UI.text("HudValue", "", { Size = UDim2.new(1, 0, 0, 18), Parent = box })
	local line = UI.text("Small", "", { Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 20), Parent = box })
	local keys = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 44), Parent = box })
	UI.list(keys, 6, Enum.FillDirection.Horizontal, nil, Enum.VerticalAlignment.Center)
	plate = { gui = gui, box = box, title = title, line = line, keys = keys, shown = "", hints = "" }
	gui.Enabled = false
end

local PAD = { E = "X", LMB = "RT", R = "RB", X = "B" }
local function hints(list: { { string } })
	local gamepad = UI.isGamepad()
	local key = (gamepad and "pad" or "kb")
	for _, h in list do
		key ..= h[1] .. h[2]
	end
	if key == plate.hints then
		return
	end
	plate.hints = key
	for _, child in plate.keys:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for i, h in list do
		if not UI.isTouch() then -- on a phone the buttons carry their names themselves
			UI.keycap(gamepad and PAD[h[1]] or h[1], { LayoutOrder = i * 2, Parent = plate.keys })
		end
		UI.text("HudLabel", h[2], { LayoutOrder = i * 2 + 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), Parent = plate.keys })
	end
end

-- texts change when what they say changes, not every frame
local function show(title: string?, line: string, keys: { { string } }, warn: boolean?)
	plate.gui.Enabled = title ~= nil
	if not title then
		return
	end
	local key = title .. line .. tostring(warn)
	if key ~= plate.shown then
		plate.shown = key
		plate.title.Text, plate.line.Text = title, line
		plate.line.TextColor3 = warn and C.Ink or C.InkSoft
	end
	hints(keys)
end

local function nameOf(userId: number): string
	for _, s in roll and roll.roll or {} do
		if s.id == userId then
			return s.name
		end
	end
	return "Somebody"
end

local function rankOf(): string?
	for _, s in roll and roll.roll or {} do
		if s.id == me() then
			return s.rank
		end
	end
	return nil
end
ShipStation.rank = rankOf

---------------------------------------------------------------------- the work

local function fire(weapon: string?)
	local ship = client.ship()
	local b = ship and battery(ship)
	if b then
		local yaw, pitch = ShipGunnery.aim(ship.hull, b, look.yaw, look.pitch + CFG.Level)
		client.send("fire", b, yaw, pitch, weapon)
	end
end

local function main()
	local now = os.clock()
	if post == "sails" then
		if haulUntil > 0 then
			client.send("haul")
		end
	elseif post == "mend" then
		if now >= knockAt then
			knockAt = now + CFG.Knock
			client.send("stroke")
		end
	elseif post == "watch" then
		local lens = workspace.CurrentCamera
		if lens then
			local v = lens.CFrame.LookVector
			client.send("sight", math.atan2(-v.X, -v.Z))
		end
	else
		fire(nil)
	end
end

local PRESSED: { [string]: () -> () } = {
	PostMain = main,
	PostSecond = function()
		if post == "fore" then
			client.send("cut")
		elseif post == "port" or post == "starboard" then
			fire("OilBolt")
		end
	end,
	PostLeave = function()
		client.send("unpost")
	end,
	PostBook = function()
		client.book()
	end,
}
local function act(name: string, down: boolean)
	if down and post then
		PRESSED[name]()
	end
end
-- with the book open mouse and gamepad belong to it; the key that opened it shuts it, as at the wheel
local KEEPS = { PostBook = true }

local ACTIONS: { { any } } = {
	{ "PostMain", "Work", Enum.UserInputType.MouseButton1, K.ButtonR2 }, { "PostSecond", "Second", K.R, K.ButtonR1 },
	{ "PostLeave", "Leave", K.X, K.ButtonB }, { "PostBook", "Crew", K.C, K.ButtonY },
}

local function lost()
	if not post then
		return
	end
	post, haulUntil, orderUntil, overside = nil, 0, 0, false
	client.hold(nil)
	ShipView.hideAim()
end

local function letGo()
	ShipControls.release(CFG.Holder)
end

local function take(id: string, ship: any)
	letGo()
	local work, actions = WORK[id], {}
	for _, a in ACTIONS do
		if a[1] ~= "PostSecond" or work.second then
			local says = a[1] == "PostMain" and work.main or a[1] == "PostSecond" and work.second or a[2]
			table.insert(actions, { a[1], says, a[3], a[4] })
		end
	end
	local was = post
	post = id
	local b = battery(ship)
	post = was
	ShipControls.claim(CFG.Holder, { actions = actions, keeps = KEEPS, priority = CFG.Priority, view = b ~= nil, act = act, lost = lost })
	post, steppedAt = id, -10
	if b then
		look.yaw, look.pitch = ShipGunnery.Facing[b], -0.1
	end
end

-- The server's roll says where I stand; my keys and my view follow it. Also when its word came before the ship did, or before I was seen aboard.
local function follow()
	local ship = client.ship()
	local mine: string? = nil
	for id, userId in ship and roll and roll.at or {} do
		if userId == me() and id ~= "helm" then
			mine = id
		end
	end
	if mine == post then
		return
	elseif mine and WORK[mine] and roll.at.helm ~= me() and alive() then
		take(mine, ship)
	else
		letGo()
	end
end

function ShipStation.leave()
	if post then
		client.send("unpost")
		letGo()
	end
end

function ShipStation.post(): string?
	return post
end

function ShipStation.muster(): any
	return roll
end

-- E beside a post. Whoever is not on the roll asks to be.
local function use(input: InputObject, taken: boolean)
	if taken or post or not near or not alive() or input.KeyCode ~= K.E and input.KeyCode ~= K.ButtonX then
		return
	end
	if roll and not rankOf() then
		client.send("sign")
	elseif near.id == "helm" then
		client.takeHelm()
	elseif not near.holder then
		client.send("post", near.id)
	end
end

---------------------------------------------------------------------- marks on the sea

local function mark(key: string, text: string, x: number, z: number, seconds: number, shipId: number?, userId: number?)
	local m = nil
	for _, other in marks do
		if other.key == key then
			m = other
		end
	end
	if not m then
		if #marks >= CFG.Marks then
			m = table.remove(marks, 1) -- the oldest makes room
		else
			local anchor = Instance.new("Attachment")
			local gui = Instance.new("BillboardGui")
			gui.Name, gui.Size, gui.AlwaysOnTop, gui.LightInfluence = "ShipMark", UDim2.fromOffset(260, 40), true, 0
			gui.Adornee, gui.ResetOnSpawn = anchor, false
			local label = UI.text("HudValue", "", { Size = UDim2.new(1, 0, 0, 20), TextXAlignment = Enum.TextXAlignment.Center, Parent = gui })
			local far = UI.text("HudLabel", "", {
				Size = UDim2.fromOffset(74, 16), Position = UDim2.new(0.5, -37, 0, 20), TextXAlignment = Enum.TextXAlignment.Center,
				BackgroundColor3 = UI.Color.HudPlate, BackgroundTransparency = 0.35, Parent = gui, -- readable on bright foam
			})
			UI.halo(label)
			anchor.Parent = workspace.Terrain
			gui.Parent = player:WaitForChild("PlayerGui")
			m = { anchor = anchor, gui = gui, label = label, far = far }
		end
		table.insert(marks, m)
	end
	m.key, m.x, m.z, m.ship, m.userId = key, x, z, shipId, userId
	m.till = workspace:GetServerTimeNow() + seconds
	m.label.Text, m.gui.Enabled, m.told = text, true, nil
end

local function drop(m: any)
	m.gui:Destroy()
	m.anchor:Destroy()
end

local function drawMarks(now: number)
	local lens = workspace.CurrentCamera
	for i = #marks, 1, -1 do
		local m = marks[i]
		local ship = m.ship and client.byId(m.ship)
		local other = m.userId and Players:GetPlayerByUserId(m.userId)
		local root = other and other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if now > m.till or m.userId and not root then
			drop(m)
			table.remove(marks, i)
		else
			if ship then
				m.x, m.z = ship.predict.pose.x, ship.predict.pose.z
			elseif root then
				m.x, m.z = root.Position.X, root.Position.Z
			end
			-- over somebody in the water it follows the body, also when they dive
			local at = root and root.Position + Vector3.new(0, 5, 0) or Vector3.new(m.x, Sea.height(m.x, m.z, now) + 34, m.z)
			m.anchor.WorldPosition = at
			local far = lens and math.round((at - lens.CFrame.Position).Magnitude / 10) * 10 or 0
			if far ~= m.told then
				m.told = far
				m.far.Text = far .. " studs"
			end
		end
	end
end

---------------------------------------------------------------------- what the server says

local on: { [string]: (...any) -> () } = {}
ShipStation.on = on

function on.muster(now: any)
	roll = now
	local ship = client.ship()
	if ship and now then
		ShipFleet.held(ship.id, now.at) -- also for somebody who came aboard after the posts were dealt out
	end
	follow()
	if client.changed then
		client.changed()
	end
end

function on.posts(shipId: number, at: { [string]: number })
	ShipFleet.held(shipId, at)
end

function on.word(title: string, text: string, warn: boolean)
	UI.toast("On deck", title, text, warn and "warn" or nil, 5)
end

function on.order(kind: string, what: any)
	local now = workspace:GetServerTimeNow()
	if kind == "haul" then
		haulUntil = now + what
	elseif kind == "hauled" then
		haulUntil = 0
		if what == "late" then
			order, orderUntil = "The hands hauled for you", now + 3
		end
	elseif kind == "loose" then
		order, orderUntil = "The captain calls for a volley", now + 3
	elseif kind == "sail" then
		order, orderUntil = "The captain calls: " .. string.lower(what), now + 4
	elseif kind == "mend" then
		order, orderUntil = "The captain wants her mended", now + 6
	elseif kind == "post" then
		UI.toast("Orders", "The captain sends you", Muster.Posts[what].name .. ". " .. Muster.Posts[what].does, nil, 6)
	end
end

function on.sighted(key: string, name: string, x: number, z: number, where: string, by: string?, warn: boolean, shipId: number?)
	mark(key, name, x, z, Muster.Rules.MarkLives, shipId, nil)
	UI.toast("Lookout", name .. ", " .. where, (by or "The lookout") .. " calls it out.", warn and "warn" or nil, 5)
end

-- dive: they went on purpose (the attribute SeaDive of the diving code)
function on.overboard(userId: number, name: string, where: string, dive: boolean?)
	mark("p" .. userId, name, 0, 0, 180, nil, userId)
	if dive then
		UI.toast("Overboard", name .. " goes down", "The mark shows where. Lie still for them.", nil, 5)
		return
	end
	UI.toast("Overboard", name .. " is overboard", "They are " .. where .. ". Take the way off her and let them climb.", "warn", 7)
end

function on.share(items: { [string]: number })
	local out = {}
	for id, n in items do
		table.insert(out, n .. " " .. (Items[id] and Items[id].name or id))
	end
	table.sort(out)
	UI.toast("Prize", "Your share", table.concat(out, ", "), nil, 7)
end

function on.signing(userId: number, name: string)
	if client.signing then
		client.signing(userId, name)
	end
end

---------------------------------------------------------------------- one frame

local function aimCamera(ship: any, dt: number)
	local b = battery(ship)
	if not b then
		return
	end
	local yaw, pitch = ShipControls.turn(dt)
	local w = ShipConfig.weapon(ShipConfig.hull(ship.hull).batteries[b].weapon)
	local face, turn = ShipGunnery.Facing[b], w.kind == "drop" and CFG.TurnCask or CFG.Turn
	look.yaw = math.clamp(look.yaw + yaw, face - turn, face + turn)
	look.pitch = math.clamp(look.pitch + pitch, CFG.Low, CFG.High)
	local place, pose = Muster.post(ship.hull, post), ship.predict.pose
	-- the eye goes with the deck, the sight stays level: the ship rolls under the gunner
	local sin, cos = math.sin(look.yaw), math.cos(look.yaw)
	local x, y, z = ShipSim.toWorld(pose, place.x + sin * CFG.Behind, place.y + CFG.Above, place.z + cos * CFG.Behind)
	ShipControls.show(CFrame.new(x, y, z) * CFrame.Angles(0, pose.yaw + look.yaw, 0) * CFrame.Angles(look.pitch, 0, pose.roll * 0.15))
	local n = ShipGunnery.preview(ship.predict.sim, b, look.yaw, look.pitch + CFG.Level, Sea.height, points, Vector3.new)
	ShipView.aim(points, n, workspace:GetServerTimeNow() >= client.readyAt(b))
end

local function plateOf(ship: any, now: number)
	local work = WORK[post :: string]
	local line, warn = work.quiet, false
	local b = battery(ship)
	if post == "sails" and haulUntil > 0 then
		line, warn = "The wind shifts. Haul", true
	elseif post == "mend" and ship.health >= ship.maxHealth * 0.7 then
		line = "Sound enough. The rest needs a yard"
	elseif b then
		local left = client.readyAt(b) - now
		if left > 0 then
			line = ("Loading %d"):format(math.ceil(left))
		end
	end
	if now < orderUntil then
		line, warn = order, true
	end
	local keys = { { "LMB", work.main } }
	if work.second then
		table.insert(keys, { "R", work.second })
	end
	table.insert(keys, { "X", "Leave" })
	show(Muster.Posts[post :: string].name, line, keys, warn)
end

-- One key does one thing: where shrouds (Rigging's prompt) and a post are both in reach, the nearer one answers. How far the offered ropes are, or nil.
local function ropes(at: Vector3): (number?, ProximityPrompt?)
	local foot = workspace:FindFirstChild("ShroudFoot")
	local climb = foot and foot:IsA("BasePart") and foot:FindFirstChildOfClass("ProximityPrompt")
	return if climb then (((foot :: BasePart).Position - at) * Vector3.new(1, 0, 1)).Magnitude - CFG.RopesFirst else nil, climb or nil
end

local function promptOf(ship: any)
	near = nil
	local char = player.Character
	local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not r then
		return show(nil, "", {})
	end
	local x, _, z = ShipSim.toShip(ship.predict.pose, r.Position.X, r.Position.Y, r.Position.Z)
	local place = Muster.nearest(ship.hull, x, z, Muster.Rules.Reach)
	local far, climb = ropes(r.Position)
	if (char :: Model):GetAttribute("Traverse") or far and place and far < math.sqrt((place.x - x) ^ 2 + (place.z - z) ^ 2) then
		place = nil
	end
	if climb then
		climb.Enabled = place == nil
	end
	if not place then
		return show(nil, "", {})
	end
	local title = Muster.name(ship.hull, place.id)
	local def, holder = Muster.Posts[place.id], roll and roll.at[place.id]
	near = { id = place.id, holder = holder } :: any
	if not roll then
		near.id = "helm" -- a ship without a roll has only her wheel
		if place.id ~= "helm" then
			near = nil
			return show(nil, "", {})
		end
		return show(title, "", { { "E", "Take it" } })
	elseif not rankOf() then
		return show(title, "You are not one of this crew.", { { "E", "Ask to sign on" } })
	elseif holder and not (place.id == "helm" and roll.captain == me()) then
		return show(title, nameOf(holder) .. " stands here.", {})
	elseif def.mate and rankOf() == "hand" then
		near = nil
		return show(title, "For the captain and the mate.", {})
	end
	return show(title, def.does, { { "E", holder and "Take it back" or "Take the post" } })
end

-- To work is to stand at the post: whoever takes one walks the last steps by themselves, and any step of their own lets them go again.
-- A gunner sees along the bow and has no steps to take.
function settle(ship: any)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local place = Muster.post(ship.hull, post :: string)
	if not r or not place then
		return
	end
	if not battery(ship) and hum and hum.MoveDirection.Magnitude > 0.2 then
		client.hold(nil)
		steppedAt = workspace:GetServerTimeNow()
	elseif workspace:GetServerTimeNow() - steppedAt > CFG.Settle then
		local x, _, z = ShipSim.toShip(ship.predict.pose, r.Position.X, r.Position.Y, r.Position.Z)
		if (x - place.x) ^ 2 + (z - place.z) ^ 2 < Muster.Rules.Reach ^ 2 then
			client.hold(place.x, place.y, place.z, place.yaw)
		end
	end
end

-- ship: the one under my feet, or nil. helm: I am at the wheel, which has its own plate.
function ShipStation.frame(now: number, dt: number, ship: any, helm: boolean)
	drawMarks(now)
	local id = ship and ship.id or nil
	if id ~= under then
		under = id
		follow()
	end
	if ship and post == "mend" then
		local stage = client.stage(ship)
		if stage then -- over the side, beside the hired hand
			client.hold(stage.x, stage.y, stage.z + ShipCrew.Apart, stage.side * math.pi / 2, true)
			overside = true
		else
			if overside then
				client.hold(nil)
			end
			overside = false
			settle(ship)
		end
	elseif ship and post then
		settle(ship)
	end
	if not ship then
		if post then
			letGo()
		end
		near = nil
		show(nil, "", {})
	elseif helm or client.reading() then
		near = nil
		show(nil, "", {})
		if post then
			aimCamera(ship, dt)
		end
	elseif post then
		if haulUntil > 0 and now > haulUntil + 12 then
			haulUntil = 0
		end
		plateOf(ship, now)
		aimCamera(ship, dt)
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local _, climb = ropes(if r then r.Position else Vector3.zero)
		if climb then
			climb.Enabled = false -- who holds a post leaves it first
		end
	else
		promptOf(ship)
	end
end

function ShipStation.init(api: any)
	client = api
end

function ShipStation.start()
	if not plate then
		buildPlate()
	end
	pressed = UserInputService.InputBegan:Connect(use)
end

function ShipStation.stop()
	letGo()
	if pressed then
		pressed:Disconnect()
		pressed = nil
	end
	for _, m in marks do
		drop(m)
	end
	table.clear(marks)
	roll, near, under = nil, nil, nil
	show(nil, "", {})
end

return ShipStation
]=] },
	{ "ShipClient", 42428, 4144105505, [=[
--!strict
-- Purpose: a player's side of the ships: starts its parts, runs them in order every frame with a guard round each, and is the door through which everybody else speaks to them.
-- Dependencies: ReplicatedStorage.Ships (ShipGuard, ShipControls, ShipFleet, ShipFooting, ShipHelm, ShipHud, ShipEvents, ShipStation, ShipHands, ShipView, ShipFire, ShipSpray, ShipLine, ShipCrew, ShipWhirl), Sea, SeaConfig, ShipRemotes.
-- Public: ShipClient.start(), .stop(), .Wakes (array of { x, z, yaw, speed, length, beam, slam, dig, leanX, leanZ } for the sea), .aboard() -> ship id?, .atHelm() -> boolean, .ship(), .byId(id), .under(char) -> id?, .deck(char), .send(what, ...), .readyAt(battery), .takeHelm(), .leaveHelm(), .letGo() (wheel and post), .lookDelta(), .reading(), .book(), .stage(ship), .hold(x?, y, z, yaw, over); .company, .signing, .changed: set by ShipBoot.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ships = script.Parent :: any
local ShipGuard = require(Ships:WaitForChild("ShipGuard")) :: any
local ShipControls = require(Ships:WaitForChild("ShipControls")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipWhirl = require(Ships:WaitForChild("ShipWhirl")) :: any
local ShipView = require(Ships:WaitForChild("ShipView")) :: any
local ShipFire = require(Ships:WaitForChild("ShipFire")) :: any
local ShipSpray = require(Ships:WaitForChild("ShipSpray")) :: any
local ShipLine = require(Ships:WaitForChild("ShipLine")) :: any
local ShipCrew = require(Ships:WaitForChild("ShipCrew")) :: any
local ShipHands = require(Ships:WaitForChild("ShipHands")) :: any
local ShipFleet = require(Ships:WaitForChild("ShipFleet")) :: any
local ShipStation = require(Ships:WaitForChild("ShipStation")) :: any
local ShipFooting = require(Ships:WaitForChild("ShipFooting")) :: any
local ShipHelm = require(Ships:WaitForChild("ShipHelm")) :: any
local ShipHud = require(Ships:WaitForChild("ShipHud")) :: any
local ShipEvents = require(Ships:WaitForChild("ShipEvents")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any
local SeaConfig = require(ReplicatedStorage:WaitForChild("SeaConfig")) :: any

local player = Players.LocalPlayer
local BIND = "ElysiumShipHelm"
local ships = ShipFleet.ships :: { [number]: any }

local ShipClient = {}
ShipClient.Wakes = ShipFleet.Wakes
ShipClient.company = nil :: any -- CompanyClient, set by ShipBoot
ShipClient.signing = nil :: any -- MusterClient.signing and .changed, set by ShipBoot
ShipClient.changed = nil :: any

local guard = ShipGuard.new("Ships")
ShipClient.guard = guard
local remotes: any
local cons: { RBXScriptConnection } = {}

---------------------------------------------------------------------- for everybody else

ShipClient.aboard = ShipFooting.aboard
ShipClient.under = ShipFooting.under
ShipClient.hold = ShipFooting.hold
ShipClient.atHelm = ShipHelm.on
ShipClient.takeHelm = ShipHelm.take
ShipClient.leaveHelm = ShipHelm.leave
ShipClient.readyAt = ShipHelm.readyAt
ShipClient.lookDelta = ShipControls.lookDelta

function ShipClient.ship(): any
	local id = ShipFooting.aboard()
	return id and ships[id] or nil
end

function ShipClient.byId(id: number): any
	return ships[id]
end

function ShipClient.send(what: string, ...)
	remotes.Ask:FireServer(what, ...)
end

function ShipClient.reading(): boolean
	return ShipClient.company ~= nil and ShipClient.company.isOpen()
end

function ShipClient.book()
	if not ShipClient.company then
		return
	elseif ShipClient.reading() then
		ShipClient.company.close()
	else
		ShipClient.company.open("ship")
	end
end

-- Away from the wheel and from any post: dead, overboard, or the ship is gone.
function ShipClient.letGo()
	ShipHelm.leave()
	ShipStation.leave()
end

-- ShipFleet: this ship is no more.
function ShipClient.gone(id: number)
	ShipFooting.forget(id)
end

-- For whoever moves a body on a deck: the ship it stands on. slope is the lean the feet feel, in radians, starboard down = positive (ShipDeck.felt).
function ShipClient.deck(char: Model): { hull: string, pose: any, brace: boolean, wet: number, slope: number }?
	local id = ShipFooting.under(char)
	local ship = id and ships[id]
	if not ship then
		return nil
	end
	local pose = ship.predict.pose
	return { hull = ship.hull, pose = pose, brace = ship.predict.input.brace, wet = pose.wet or 1, slope = ShipDeck.felt(ship.hull, pose, ShipFleet.sea) }
end

-- The plank over the side, while they mend her to nail boards on.
function ShipClient.stage(ship: any): any
	return ship.mending and ShipDeck.stage(ship.hull) or nil
end

---------------------------------------------------------------------- one frame

local waterAt = 0
local function water(x: number, z: number): number
	return Sea.height(x, z, waterAt)
end

-- In this order: the wheel moves the ships, the ships carry the feet, the feet carry the eye. A fault in one of them costs that one only.
local function work(dt: number)
	local now = workspace:GetServerTimeNow()
	local lens = workspace.CurrentCamera
	local eye = lens and lens.CFrame.Position or Vector3.zero
	waterAt = now
	guard:run("steering", ShipHelm.steer, now, dt)
	ShipFleet.frame(now, dt, eye, ShipFooting.aboard(), ShipHelm.sight() or ShipFooting.sight())
	guard:run("deck", ShipFooting.carry, now, dt)
	guard:run("others aboard", ShipFooting.riders, now)
	guard:run("camera", ShipHelm.camera, now, dt)
	guard:run("posts", ShipStation.frame, now, dt, ShipClient.ship(), ShipHelm.on())
	guard:run("players at work", ShipHands.frame, now, dt, ships)
	guard:run("bolts", ShipView.frame, now)
	guard:run("wrecks", ShipView.wrecks, ShipWhirl.at(SeaConfig, eye.X, eye.Z), now)
	guard:run("fire", ShipFire.frame, now)
	guard:run("spray", ShipSpray.frame, now, dt, eye, ships)
	guard:run("lines", ShipLine.frame, now, water)
	local ship, plate = ShipHelm.plate()
	guard:run("plate", ShipHud.draw, ship, plate, now, dt)
	ShipControls.frame()
end

local frames = 0
local function frame(dt: number)
	local began = os.clock()
	work(dt)
	guard:mark("ALL IN A FRAME", began)
	frames += 1
end

-- For whoever looks for lost time: set the attribute Measure (seconds) on ReplicatedStorage.Ships on this client, and the cost of every part is printed and left in the attribute Measured.
local function measure()
	local seconds = Ships:GetAttribute("Measure")
	if type(seconds) ~= "number" or seconds <= 0 then
		return
	end
	local from = frames
	guard:measure(seconds, function(list, took)
		local n = math.max(frames - from, 1)
		local lines = { ("%d frames in %.1f s, %d ships; milliseconds a frame:"):format(n, took, #ShipFleet.Wakes) }
		for _, m in list do
			table.insert(lines, ("%-24s %6.3f ms  %5.1f calls a frame, longest %6.2f ms"):format(m[1], m[2] / n * 1000, m[3] / n, m[4] * 1000))
		end
		local text = table.concat(lines, "\n")
		print("[ShipCost] " .. text)
		Ships:SetAttribute("Measured", text)
		Ships:SetAttribute("Measure", nil)
	end)
end

function ShipClient.start()
	if remotes then
		return
	end
	remotes = ReplicatedStorage:WaitForChild("ShipRemotes")
	ShipFleet.init(ShipClient, guard)
	ShipFooting.init(ShipClient, guard, remotes.Rider)
	ShipHelm.init(ShipClient, remotes.Input)
	ShipStation.init(ShipClient)
	ShipControls.start(ShipClient.reading)
	ShipHud.build()
	local function quality()
		local level = player:GetAttribute("Quality") or 2
		for _, part in { ShipView, ShipFire, ShipLine, ShipSpray, ShipCrew } do
			part.setQuality(level)
		end
	end
	quality()
	table.insert(cons, player:GetAttributeChangedSignal("Quality"):Connect(quality))
	table.insert(cons, remotes.State.OnClientEvent:Connect(function(...)
		guard:run("the server's word", ShipFleet.state, ...)
	end))
	table.insert(cons, remotes.Rider.OnClientEvent:Connect(ShipFooting.onRider))
	table.insert(cons, remotes.Event.OnClientEvent:Connect(function(name, ...)
		local fn = ShipEvents.on[name] or ShipStation.on[name]
		if fn then
			fn(...)
		end
	end))
	ShipStation.start()
	-- before the camera scripts and the body's own step, so the deck and the feet move in the same frame
	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 1, frame)
	table.insert(cons, Ships:GetAttributeChangedSignal("Measure"):Connect(measure))
	remotes.Ask:FireServer("list")
end

function ShipClient.stop()
	RunService:UnbindFromRenderStep(BIND)
	for _, c in cons do
		c:Disconnect()
	end
	table.clear(cons)
	ShipClient.letGo()
	ShipFooting.stop()
	ShipStation.stop()
	ShipControls.stop()
	ShipHands.clear()
	ShipFleet.stop()
	remotes = nil
end

return ShipClient
]=] },
}
-- { script, { { old, new } ... } }: here others have lines of their own, they stay
local PATCHES: { { any } } = {
	{ "ReplicatedStorage.Ships.ShipDeck", {
		{ [=[
-- Dependencies: ShipConfig, ShipSim.
-- Public: ShipDeck.floors(hullId), .aboard(hullId, x, y, z), .carry(old, new, x, y, z, yaw) -> x, y, z, yaw, .wheel(hullId), .side(hullId, side, z) -> x, y, z, .stage(hullId) -> { x, y, z, side, length }?, .felt, .believable(hullId, x, y, z, lastX, lastY, lastZ, dt), .stroke(t, sail, rudder, side, set?) -> sweep, dip, .bankPull(sail), .handles(hullId, t, sail, rudder) -> the two ends a rower holds, .grip(hullId, at, tall, wide, t, sail, rudder) -> { left, right }?, .TillerTurn.
]=], [=[
-- Dependencies: ShipConfig, ShipSim.
-- Public: ShipDeck.floors(hullId), .aboard(hullId, x, y, z), .carry(old, new, x, y, z, yaw) -> x, y, z, yaw, .wheel(hullId), .side(hullId, side, z) -> x, y, z, .stage(hullId) -> { x, y, z, side, length }?, .felt, .believable(hullId, x, y, z, lastX, lastY, lastZ, dt), .stroke(t, sail, rudder, side, set?) -> sweep, dip, .bankPull(sail), .handles(hullId, t, sail, rudder) -> the two ends a rower holds, .grip(hullId, at, tall, wide, t, sail, rudder) -> { left, right }?, .TillerTurn. .gaps(floors) -> walls that are missing under a higher deck, .within(hullId, x, y, z) -> inside her hull, under her decks.
]=] },
		{ [=[
	return { x = spot.x + side * 2.5, y = spot.y - 4.9, z = spot.z, side = side, length = 12.5 }
]=], [=[
	return { x = spot.x + side * 2.5, y = spot.y - 4.9, z = spot.z, side = side, length = 12.5 }
end

-- Where a deck ends under a higher one and nothing closes the way in: whoever walks on there falls through the empty hull. floors: the pieces people stand on,
-- { x0, x1, z0, z1, top, bottom }; what comes back are the walls that are missing, { x0, x1, y0, y1, z0, z1 }.
local HEAD = 0.3 -- studs under a higher deck that need no wall: not even feet go in there
function ShipDeck.gaps(floors: { { x0: number, x1: number, z0: number, z1: number, top: number, bottom: number } }): { { number } }
	local walls = {}
	for _, low in floors do
		for _, high in floors do
			local aft, fore = math.abs(high.z0 - low.z1) < 0.7, math.abs(high.z1 - low.z0) < 0.7
			local x0, x1 = math.max(low.x0, high.x0), math.min(low.x1, high.x1)
			if high.bottom - low.top > HEAD and (aft or fore) and x1 - x0 > 1 then
				local z = if aft then high.z0 else high.z1 - 0.8
				table.insert(walls, { x0, x1, low.top - 0.8, high.bottom + 0.1, z, z + 0.8 })
			end
		end
	end
	return walls
end

-- Has somebody at this place (feet, ship space) got inside her hull, under her decks? Then they fell through her, which nobody should.
function ShipDeck.within(hullId: string, x: number, y: number, z: number): boolean
	local h = ShipConfig.hull(hullId)
	local side = 0 -- how far her side is from the keel here
	for _, part in h.sections do
		if z >= part.min.z and z <= part.max.z then
			side = math.max(side, part.max.x)
		end
	end
	if math.abs(x) > side - 0.5 or y < -h.draft - 6 then
		return false
	end
	local floors, middle, above = ShipDeck.floors(hullId), false, false
	for _, f in floors do
		middle = middle or f.x0 <= 0 and f.x1 >= 0 and z >= f.z0 and z <= f.z1
	end
	local aside = if middle then 9 else 0 -- two hulls side by side have open water between them
	for _, f in floors do
		if x >= f.x0 - aside and x <= f.x1 + aside and z >= f.z0 and z <= f.z1 and y < f.y - 1 then
			above = true
		end
	end
	return above
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipView", {
		{ [=[
-- Dependencies: ReplicatedStorage.ShipMeshes (one Model per hull, <hull>Fits with the parts one can fit, <hull>Far for a distance, <hull>Wreck in two halves, a SurfaceAppearance "Pale" for dyed cloth; see roblox/ships/README.md), ShipConfig, ShipSim, ShipGunnery, ShipDeck, ObjectPool, ElysiumTheme.
-- Public: ShipView.new(id, hullId) -> view; view:pose(pose, sim, now, distance?), view:creak(at?), view:mastDown(side, at), view:mastUp(), view:cutLoose(at), view:tear(share), view:fit(ids), view:lantern(lit), view:planks(planks, holes), view:clear(eye?, dt), view:destroy(); ShipView.volley(shots), .frame(now), .aim(points, n), .hideAim(), .burst(kind, position), .wrecks(whirl?, now), .setQuality(level).
]=], [=[
-- Dependencies: ReplicatedStorage.ShipMeshes (one Model per hull, <hull>Fits with the parts one can fit, <hull>Far for a distance, <hull>Wreck in two halves, a SurfaceAppearance "Pale" for dyed cloth; see roblox/ships/README.md), ShipConfig, ShipSim, ShipGunnery, ShipDeck, ObjectPool, ElysiumTheme.
-- Public: ShipView.has(hullId) -> is its model there, .new(id, hullId) -> view (view.standsIn: a plain hull); view:pose(pose, sim, now, distance?), view:creak(at?), view:mastDown(side, at), view:mastUp(), view:cutLoose(at), view:tear(share), view:fit(ids), view:lantern(lit), view:planks(planks, holes), view:clear(eye?, dt), view:destroy(); ShipView.volley(shots), .frame(now), .aim(points, n), .hideAim(), .burst(kind, position), .wrecks(whirl?, now), .setQuality(level).
]=] },
		{ [=[
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
]=], [=[
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipBody = require(Ships:WaitForChild("ShipBody")) :: any
]=] },
		{ [=[
	SailSwing = 0.09, -- how much a full sail breathes
]=], [=[
	SailSwing = 0.09, -- how much a full sail breathes
	Slow = 0.0001, -- an oar, a net or a tiller is moved only when it goes further than this share of its distance from the camera
	FarEvery = 2, -- frames between two places of a light version
]=] },
		{ [=[

-- How far a mast has turned `age` seconds after the crack: it hangs, tips, then comes down in a rush.
]=], [=[

-- Under a higher deck most models have neither floor nor wall: whoever walked on there fell through the empty hull into the sea. The missing walls, unseen like the floors they stand on.
local function close(model: Model)
	if model:GetAttribute("GreatShips") then
		return -- these have their own
	end
	local floors, first = {}, nil :: BasePart?
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and (p.Name == "WalkFloor" or p.Name == "Deck") and p.CanCollide then
			local at, size = p.Position, p.Size / 2
			first = first or p
			table.insert(floors, { x0 = at.X - size.X, x1 = at.X + size.X, z0 = at.Z - size.Z, z1 = at.Z + size.Z, top = at.Y + size.Y, bottom = at.Y - size.Y })
		end
	end
	for _, w in ShipDeck.gaps(floors) do
		local p = plain(Vector3.new(w[2] - w[1], w[4] - w[3], w[6] - w[5]), Theme.Color.Ink, "WalkWall")
		p.Transparency, p.CanCollide, p.CFrame = 1, true, CFrame.new((w[1] + w[2]) / 2, (w[3] + w[4]) / 2, (w[5] + w[6]) / 2)
		p.Parent = (first :: BasePart).Parent
	end
end

-- How far a mast has turned `age` seconds after the crack: it hangs, tips, then comes down in a rush.
]=] },
		{ [=[

function ShipView.new(id: number, hullId: string): any
]=], [=[

-- Is there a model of this hull, or only the plain stand-in?
function ShipView.has(hullId: string): boolean
	local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
	return meshes ~= nil and meshes:FindFirstChild(hullId) ~= nil
end

function ShipView.new(id: number, hullId: string): any
]=] },
		{ [=[
	model.Name = "Ship" .. id
]=], [=[
	model.Name = "Ship" .. id
	close(model)
]=] },
		{ [=[
	local parts, rel, sails, spars = {}, {}, {}, {}
]=], [=[
	local parts, rel, sails, spars = {}, {}, {}, {}
	-- one joined body: its root is moved and everything rides along; what falls with the mast hangs on a limb of its own, which is all that moves then
	local body = ShipBody.new("Keel", model)
	local top = body:limb("Aloft")
]=] },
		{ [=[
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
]=], [=[
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p ~= body.root and p ~= top then
]=] },
		{ [=[
			if opens then
]=], [=[
			if opens then
				body:add(p, p.CFrame, true, p:GetAttribute("Falls") == true and top or nil)
]=] },
		{ [=[
					p.CanCollide = false -- nobody is pushed about by a falling mast
]=], [=[
					p.CanCollide = false -- nobody is pushed about by a falling mast
					body:add(p, p.CFrame, false, top)
]=] },
		{ [=[
	end
	-- which sail is shot away first: the high ones, and those of the main mast last, because they go with it
]=], [=[
	end
	local moves = {}
	for _, k in turning do
		moves[k.index] = true
	end
	for _, i in nets do
		moves[i] = true
	end
	for i, p in parts do
		if not body.places[p] then
			body:add(p, rel[i], moves[i])
		end
	end
	-- which sail is shot away first: the high ones, and those of the main mast last, because they go with it
]=] },
		{ [=[
	return setmetatable({
		id = id, hull = hullId, model = model, parts = parts, rel = rel, frames = table.create(#parts), sails = sails, sprayAt = 0, dips = {} :: { Vector3 },
]=], [=[
	return setmetatable({
		id = id, hull = hullId, standsIn = source == nil, model = model, parts = parts, rel = rel, body = body, top = top, tick = 0, sails = sails, sprayAt = 0, dips = {} :: { Vector3 },
]=] },
		{ [=[
	}, ShipView)
]=], [=[
	}, ShipView)
end

-- One piece more on her, at its place in ship space; and everything after the pieces of her own off again.
local function hang(self: any, p: BasePart, at: CFrame)
	table.insert(self.parts, p)
	table.insert(self.rel, at)
	self.body:add(p, at)
	p.Parent = self.model
end

local function off(self: any, i: number)
	local p = self.parts[i]
	self.body:drop(p)
	p:Destroy()
	table.remove(self.parts, i)
	table.remove(self.rel, i)
]=] },
		{ [=[
	for i = #self.parts, self.bare + 1, -1 do
		self.parts[i]:Destroy()
		self.parts[i], self.rel[i], self.frames[i] = nil, nil, nil
]=], [=[
	for i = #self.parts, self.bare + 1, -1 do
		off(self, i)
]=] },
		{ [=[
				local p = mesh:Clone()
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
				table.insert(self.parts, p)
				table.insert(self.rel, p.CFrame)
]=], [=[
				local p = mesh:Clone()
				p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
]=] },
		{ [=[
				end
				p.Parent = self.model
]=], [=[
				end
				hang(self, p, p.CFrame)
]=] },
		{ [=[
	p.Material = Enum.Material.Wood
	table.insert(self.parts, p)
	table.insert(self.rel, at)
	p.Parent = self.model
]=], [=[
	p.Material = Enum.Material.Wood
	hang(self, p, at)
]=] },
		{ [=[
		if self.parts[i].Name == "SideBoard" then
			self.parts[i]:Destroy()
			table.remove(self.parts, i)
			table.remove(self.rel, i)
			self.frames[#self.parts + 1] = nil
]=], [=[
		if self.parts[i].Name == "SideBoard" then
			off(self, i)
]=] },
		{ [=[
				local p = mesh:Clone()
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
]=], [=[
				local p = mesh:Clone()
				p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
]=] },
		{ [=[
				table.insert(bow.parts, p)
				table.insert(self.parts, p)
				table.insert(self.rel, p.CFrame)
				p.Parent = self.model
]=], [=[
				table.insert(bow.parts, p)
				hang(self, p, p.CFrame)
]=] },
		{ [=[
		holder.Name = "Lantern"
		holder.Position = bow.parts[1].CFrame:PointToObjectSpace(foot + (Vector3.new(spot.x, spot.y, spot.z) - foot) * k)
]=], [=[
		holder.Name = "Lantern"
		holder.Position = self.rel[table.find(self.parts, bow.parts[1]) :: number]:PointToObjectSpace(foot + (Vector3.new(spot.x, spot.y, spot.z) - foot) * k)
]=] },
		{ [=[

-- The frame that carries everything on the broken mast, or nil while it stands.
]=], [=[

-- The frame that carries everything on the broken mast, in ship space, or nil while it stands.
]=] },
		{ [=[
		local sway = 0.045 * grow * math.sin((now - self.creakAt) * 9)
		return cf * CFrame.new(off, at.foot, at.z) * CFrame.Angles(0, 0, sway) * CFrame.new(-off, -at.foot, -at.z)
]=], [=[
		local sway = 0.045 * grow * math.sin((now - self.creakAt) * 9)
		return CFrame.new(off, at.foot, at.z) * CFrame.Angles(0, 0, sway) * CFrame.new(-off, -at.foot, -at.z)
]=] },
		{ [=[
	if m.cutAt then
		local since = now - m.cutAt
]=], [=[
	if m.cutAt then
		local since = math.min(now - m.cutAt, CFG.MastGone + 0.1) -- gone: it sinks no further, or the end of the world would take it for good
]=] },
		{ [=[
	end
	return cf * down * CFrame.new(-off, -at.foot, -at.z)
]=], [=[
	end
	return down * CFrame.new(-off, -at.foot, -at.z)
]=] },
		{ [=[
		end
		local d: any = { model = source:Clone(), parts = {}, rel = {}, frames = {} }
]=], [=[
		end
		local d: any = { model = source:Clone() }
		d.body = ShipBody.new("Keel", d.model)
]=] },
		{ [=[
		for _, p in d.model:GetChildren() do
			if p:IsA("BasePart") then
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
]=], [=[
		for _, p in d.model:GetChildren() do
			if p:IsA("BasePart") and p ~= d.body.root then
				p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
]=] },
		{ [=[
				d[p.Name] = p
				table.insert(d.parts, p)
				table.insert(d.rel, p.CFrame)
]=], [=[
				d[p.Name] = p
				d.body:add(p, p.CFrame)
]=] },
		{ [=[
	if far ~= self.isFar then
		self.isFar = far
]=], [=[
	if far ~= self.isFar then
		self.isFar = far;
		(far and self.distant.body or self.body):move(cf) -- her place first: whatever is joined comes into the world there
]=] },
		{ [=[
		local d = self.distant
		for i, r in d.rel do
			d.frames[i] = cf * r
]=], [=[
		local d = self.distant
		self.tick += 1
		if self.tick % CFG.FarEvery == 0 then
			d.body:move(cf)
]=] },
		{ [=[
		end
		workspace:BulkMoveTo(d.parts, d.frames, Enum.BulkMoveMode.FireCFrameChanged)
		if d.FarMast then
]=], [=[
		end
		if d.FarMast then
]=] },
		{ [=[
-- A net under its boom hangs plumb, but late: she rolls first, the wet net follows and swings through.
local function swingNet(self: any, cf: CFrame, now: number)
]=], [=[
-- A net under its boom hangs plumb, but late: she rolls first, the wet net follows and swings through.
local function swingNet(self: any, cf: CFrame, now: number, slow: number)
]=] },
		{ [=[
	for _, i in self.nets do
		self.frames[i] = cf * turn * self.rel[i]
]=], [=[
	for _, i in self.nets do
		self.body:put(self.parts[i], turn * self.rel[i], slow)
]=] },
		{ [=[

-- Every part of a ship moves in one BulkMoveTo call; sails also change size.
]=], [=[

-- She is moved by her root alone. Besides that only what moves on her is written: oars and tiller while they turn, a net while it swings, the broken mast, a sail that is set or taken in.
]=] },
		{ [=[
	shade(self, distance or 0)
	local frames = self.frames
	for i, r in self.rel do
		frames[i] = cf * r
	end
]=], [=[
	shade(self, distance or 0)
	local body, parts, rel = self.body, self.parts, self.rel
	local slow = (distance or 0) * CFG.Slow
	body:move(cf)
]=] },
		{ [=[
			local at = CFrame.new(hull.tiller.x, hull.tiller.y, hull.tiller.z)
			frames[k.index] = cf * at * CFrame.Angles(0, ShipDeck.TillerTurn * sim.rudder, 0) * at:Inverse() * self.rel[k.index]
]=], [=[
			local at = CFrame.new(hull.tiller.x, hull.tiller.y, hull.tiller.z)
			body:put(parts[k.index], at * CFrame.Angles(0, ShipDeck.TillerTurn * sim.rudder, 0) * at:Inverse() * rel[k.index], slow)
]=] },
		{ [=[
			local at = CFrame.new(k.side * k.lock.x, k.lock.y, k.lock.z)
			frames[k.index] = cf * at * CFrame.Angles(0, k.side * sweep, 0) * CFrame.Angles(0, 0, -k.side * (dip - (hull.bank and set.Rest or 0))) * at:Inverse() * self.rel[k.index]
]=], [=[
			local at = CFrame.new(k.side * k.lock.x, k.lock.y, k.lock.z)
			local there = at * CFrame.Angles(0, k.side * sweep, 0) * CFrame.Angles(0, 0, -k.side * (dip - (hull.bank and set.Rest or 0))) * at:Inverse() * rel[k.index]
			body:put(parts[k.index], there, slow)
]=] },
		{ [=[
	end
	swingNet(self, cf, now)
]=], [=[
	end
	swingNet(self, cf, now, slow)
]=] },
		{ [=[
	local broken = mastFrame(self, cf, now)
	if broken then
		for _, s in self.spars do
			frames[s.index] = broken * self.rel[s.index]
		end
	end
	workspace:BulkMoveTo(self.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
]=], [=[
	local broken = mastFrame(self, cf, now)
	body:put(self.top, broken or CFrame.identity, slow)
]=] },
		{ [=[
		end
		local base = s.falls and broken or cf
		local shown = k > 0.03
]=], [=[
		end
		local shown = k > 0.03
]=] },
		{ [=[
			-- it hangs from its yard: the top edge stays, the foot rises
			s.part.CFrame = base * s.rel * CFrame.new(0, s.size.Y * (1 - k) / 2, 0)
]=], [=[
			-- it hangs from its yard: the top edge stays, the foot rises
			body:put(s.part, s.rel * CFrame.new(0, s.size.Y * (1 - k) / 2, 0))
]=] },
		{ [=[
function ShipView.destroy(self: any)
]=], [=[
function ShipView.destroy(self: any)
	self.body:destroy()
]=] },
		{ [=[
local WRECKED = { "Coaster", "BellTender" } -- small enough for the race to carry
]=], [=[
local WRECKED = { "Coaster", "BellTender" } -- small enough for the race to carry
-- all of her timbers hang on the one in the middle
local function joined(m: Model): Model
	local keel = m.PrimaryPart :: BasePart
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p ~= keel then
			ShipBody.weld(p, keel, keel.CFrame:Inverse() * p.CFrame)
		end
	end
	return m
end

]=] },
		{ [=[
			end
		end
		return m
	end
]=], [=[
			end
		end
		return joined(m)
	end
]=] },
		{ [=[
	beam(Vector3.new(1.1, 1.1, 24), CFrame.new(3, 2.6, 4) * CFrame.Angles(0.35, 0.5, 0))
	return m
]=], [=[
	beam(Vector3.new(1.1, 1.1, 24), CFrame.new(3, 2.6, 4) * CFrame.Angles(0.35, 0.5, 0))
	return joined(m)
]=] },
		{ [=[
			local gx, gz = Sea.height(x + 9, z, now) - y, Sea.height(x, z + 9, now) - y
			m:PivotTo(CFrame.new(x, y - sink, z) * CFrame.Angles(gz / 9, 0, -gx / 9) * CFrame.Angles(0, now * 0.11 + no, 0) * CFrame.Angles(0.12, 0, 0.3 * math.sin(no)))
]=], [=[
			local gx, gz = Sea.height(x + 9, z, now) - y, Sea.height(x, z + 9, now) - y
			local middle = m.PrimaryPart :: BasePart
			middle.CFrame = CFrame.new(x, y - sink, z) * CFrame.Angles(gz / 9, 0, -gx / 9) * CFrame.Angles(0, now * 0.11 + no, 0) * CFrame.Angles(0.12, 0, 0.3 * math.sin(no))
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipWorld", {
		{ [=[
		local wind = self.wind()
		for _, ship in self.ships do
			stepShip(self, ship, wind, dt)
]=], [=[
		local wind = self.wind()
		for id, ship in self.ships do
			if self.guard then -- a fault in one ship holds up that one only
				self.guard:run("ship " .. id, stepShip, self, ship, wind, dt)
			else
				stepShip(self, ship, wind, dt)
			end
]=] },
		{ [=[
		end
		flyShots(self, self.t, self.t + dt)
]=], [=[
		end
		if self.guard then
			self.guard:run("bolts", flyShots, self, self.t, self.t + dt)
		else
			flyShots(self, self.t, self.t + dt)
		end
]=] },
	} },
	{ "ServerScriptService.ShipService", {
		{ [=[
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, ShipSim, ShipWorld, ShipCaptain, ShipDeck), ReplicatedStorage.Sea; hooks GiveItem; optional LeviathanService, SeaFavourService.
-- Public: ShipService.start(), .spawn(hullId, position, yaw, opts), .near, .pose, .toShip, .toWorld, .damage, .push, .hold, .release, .untether, .takeHelm, .board(player, shipId, side) -> ok, why, .handsOn(id), .riderAt(player), .get(id), .remove(id, why), .world(), .company (hooks of CompanyService), .muster (hooks of MusterService), .whirl (hook of the sea below: taken(ship, players, whole, keeps) -> true when it receives them), .ask (what clients may ask), .send(player, event, ...), .tell(ship, event, ...), .freeHelm(ship), signals .OilDropped, .Sunk.
]=], [=[
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, ShipSim, ShipWorld, ShipCaptain, ShipDeck), ReplicatedStorage.Sea; hooks GiveItem; optional LeviathanService, SeaFavourService.
-- Public: ShipService.start(), .spawn(hullId, position, yaw, opts), .near, .pose, .toShip, .toWorld, .damage, .push, .hold, .release, .untether, .takeHelm, .board(player, shipId, side) -> ok, why, .handsOn(id), .riderAt(player), .place(player, id, x, y, z) (F2), .get(id), .remove(id, why), .world(), .company (hooks of CompanyService), .muster (hooks of MusterService), .whirl (hook of the sea below: taken(ship, players, whole, keeps) -> true when it receives them), .ask (what clients may ask), .send(player, event, ...), .tell(ship, event, ...), .freeHelm(ship), signals .OilDropped, .Sunk.
]=] },
		{ [=[
local ShipWhirl = require(Ships:WaitForChild("ShipWhirl")) :: any
]=], [=[
local ShipWhirl = require(Ships:WaitForChild("ShipWhirl")) :: any
local ShipGuard = require(Ships:WaitForChild("ShipGuard")) :: any
]=] },
		{ [=[
local world: any
]=], [=[
local world: any
local guard = ShipGuard.new("ShipService")
]=] },
		{ [=[

function ShipService.takeHelm(player: Player, id: number): (boolean, string?)
]=], [=[

local function dead(player: Player): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health <= 0
end

function ShipService.takeHelm(player: Player, id: number): (boolean, string?)
]=] },
		{ [=[
	local ship = world.ships[id]
	local a = aboard[player]
]=], [=[
	local ship = world.ships[id]
	local a = not dead(player) and aboard[player]
]=] },
		{ [=[
function ask.leave(player)
	local ship = shipOf(player)
	if ship and ship.helm == player then
		ShipService.freeHelm(ship)
]=], [=[
function ask.leave(player)
	for _, ship in world.ships do -- wherever they stand now
		if ship.helm == player then
			ShipService.freeHelm(ship)
		end
]=] },
		{ [=[

-- A sailor's place on the deck, in ship space. The client carries its own body; here it is only checked and passed on.
]=], [=[

-- Off every deck: the wheel and the post are free for somebody else.
local function ashore(player: Player)
	local was = aboard[player]
	if not was then
		return
	end
	local ship = world.ships[was.ship]
	if ship and ship.helm == player then
		ShipService.freeHelm(ship)
	end
	aboard[player] = nil
	muster("rider", player, nil, was.ship)
end

-- The dead hold no wheel and no post; and whoever's body is gone stands on no deck, whatever their own machine last said.
local function bodies()
	for player, a in aboard do
		if not rootOf(player) then
			ashore(player)
		elseif dead(player) then
			local ship = world.ships[a.ship]
			if ship and ship.helm == player then
				ShipService.freeHelm(ship)
			end
			muster("fallen", player, ship)
		end
	end
end

-- A sailor's place on the deck, in ship space. The client carries its own body; here it is only checked and passed on.
]=] },
		{ [=[
	if id == nil then
		local was = aboard[player]
		aboard[player] = nil
		if was then
			muster("rider", player, nil, was.ship)
		end
]=], [=[
	if id == nil then
		ashore(player)
]=] },
		{ [=[
local function beat(dt: number)
	world:step(workspace:GetServerTimeNow())
]=], [=[
local function beat(dt: number)
	guard:run("the ships' clock", world.step, world, workspace:GetServerTimeNow())
]=] },
		{ [=[
	sinceState = 0
]=], [=[
	sinceState = 0
	guard:run("bodies", bodies)
]=] },
		{ [=[
	remotes.Event:FireClient(player, "board", id, px, py, pz)
	return true, nil
end
]=], [=[
	remotes.Event:FireClient(player, "board", id, px, py, pz)
	return true, nil
end

-- F2: sets a player who is aboard at another place on her deck (feet). Known here at once, so that the first key there counts.
function ShipService.place(player: Player, id: number, x: number, y: number, z: number)
	if aboard[player] and aboard[player].ship == id then
		aboard[player] = { ship = id, x = x, y = y + 3, z = z, at = os.clock() }
	end
	remotes.Event:FireClient(player, "board", id, x, y, z)
end
]=] },
		{ [=[
		local t = workspace:GetServerTimeNow()
		-- the first place ahead with water under the keel
		for gap = hull.length * 0.7, 700, 20 do
			local at = p + Vector3.new(look.X, 0, look.Z).Unit * (gap + (args.foe and 200 or 0))
			if Sea.depth(at.X, at.Z, t) > hull.draft + 4 then
				ShipService.spawn(id, at, yaw + math.pi / 2, { owner = not args.foe and player or nil, npc = args.foe, home = args.foe and { x = at.X, z = at.Z, radius = 400 } or nil })
				return { ok = true, msg = hull.name .. (args.foe and " (foe)" or "") .. " lies ahead of you." }
]=], [=[
		local t = workspace:GetServerTimeNow()
		local function lay(x: number, z: number, turn: number)
			ShipService.spawn(id, Vector3.new(x, p.Y, z), turn, { owner = not args.foe and player or nil, npc = args.foe, home = args.foe and { x = x, z = z, radius = 400 } or nil })
		end
		local name, least = hull.name .. (args.foe and " (foe)" or ""), hull.draft + SAIL.Clear
		-- the first place ahead with water under the keel and no other ship on it
		local way = Vector3.new(look.X, 0, look.Z).Unit
		for gap = hull.length * 0.7 + (args.foe and 200 or 0), 900, 20 do
			local at = p + way * gap
			if Sea.depth(at.X, at.Z, t) > least and #world:near(at.X, at.Z, hull.length * 0.75) == 0 then
				lay(at.X, at.Z, yaw + math.pi / 2)
				return { ok = true, msg = name .. " lies ahead of you." }
]=] },
		{ [=[
		end
		return { ok = false, msg = "No deep water ahead. Stand on a pier or beach and face the sea." }
]=], [=[
		end
		-- none there, or the tide is out (it falls 24 studs): the nearest water that carries her, whichever way
		local run, x, z, turn = openWater(p.X, p.Z, hull, t)
		if run then
			lay(x, z, turn)
			return { ok = true, msg = ("No water deep enough ahead. %s lies %d studs away, %s."):format(name, math.floor(math.sqrt((x - p.X) ^ 2 + (z - p.Z) ^ 2) / 10 + 0.5) * 10, math.abs(x - p.X) > math.abs(z - p.Z) and (x > p.X and "to the east" or "to the west") or (z > p.Z and "to the south" or "to the north")) }
		end
		return { ok = false, msg = ("No water near here carries her: she needs %d studs under her. Try at high tide or farther out."):format(math.ceil(least)) }
]=] },
		{ [=[
	world.meets = meets
]=], [=[
	world.meets = meets
	world.guard = guard
]=] },
	} },
	{ "ServerScriptService.MusterService", {
		{ [=[
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any
]=], [=[
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any
local ShipGuard = require(Ships:WaitForChild("ShipGuard")) :: any
]=] },
		{ [=[
local Service = {}
]=], [=[
local Service = {}
local guard = ShipGuard.new("MusterService")
]=] },
		{ [=[
			ShipService.company.aboard(player)
		end
	end
]=], [=[
			ShipService.company.aboard(player)
		end
	end
end

-- Dead on the deck: the post is free, the place on the roll stays.
function on.fallen(player: Player, ship)
	if ship and crewed[ship.id] then
		leavePost(ship, player.UserId)
	end
]=] },
		{ [=[

local function beat(dt: number)
]=], [=[

local function one(shipId: number, c: Crewed, ship: any, dt: number)
	local aboard = isAboard(shipId)
	local asked = next(c.m.asks) ~= nil
	Muster.serve(c.m, aboard, ship.state.t, dt)
	if asked and next(c.m.asks) == nil then
		publish(ship)
	end
	for id, userId in table.clone(c.m.at) do
		local p = byId(userId)
		local on_, at = nil, nil
		if p then
			on_, at = ShipService.riderAt(p)
		end
		local place = Muster.post(ship.hull, id)
		local stage = id == "mend" and ShipDeck.stage(ship.hull) or nil
		local over = stage and at and math.abs(at.X - stage.x) < 4 and math.abs(at.Z - stage.z) < stage.length -- at work on the plank over the side
		if on_ ~= shipId or not at or not over and (at.X - place.x) ^ 2 + (at.Z - place.z) ^ 2 > R.Leash ^ 2 then
			leavePost(ship, userId)
		end
	end
	wind(ship, c)
	watch(ship, c)
	overboard(ship, c)
	orphan(ship, c)
end

local function beat(dt: number)
]=] },
		{ [=[
local function beat(dt: number)
	for shipId, c in crewed do
]=], [=[
local function beat(dt: number)
	for shipId, c in table.clone(crewed) do
]=] },
		{ [=[
		if ship and not ship.damage.sinkingAt then
			local aboard = isAboard(shipId)
			local asked = next(c.m.asks) ~= nil
			Muster.serve(c.m, aboard, ship.state.t, dt)
			if asked and next(c.m.asks) == nil then
				publish(ship)
			end
			for id, userId in table.clone(c.m.at) do
				local p = byId(userId)
				local on_, at = nil, nil
				if p then
					on_, at = ShipService.riderAt(p)
				end
				local place = Muster.post(ship.hull, id)
				local stage = id == "mend" and ShipDeck.stage(ship.hull) or nil
				local over = stage and at and math.abs(at.X - stage.x) < 4 and math.abs(at.Z - stage.z) < stage.length -- at work on the plank over the side
				if on_ ~= shipId or not at or not over and (at.X - place.x) ^ 2 + (at.Z - place.z) ^ 2 > R.Leash ^ 2 then
					leavePost(ship, userId)
				end
			end
			wind(ship, c)
			watch(ship, c)
			overboard(ship, c)
			orphan(ship, c)
]=], [=[
		if ship and not ship.damage.sinkingAt then
			guard:run("crew " .. shipId, one, shipId, c, ship, dt) -- a fault in one crew holds up that one only
]=] },
		{ [=[
	end
	ShipService.send(player, "board", ship.id, place.x, place.y, place.z)
]=], [=[
	end
	ShipService.place(player, ship.id, place.x, place.y, place.z)
]=] },
	} },
	{ "StarterPlayer.StarterPlayerScripts.ShipBoot", {
		{ [=[
-- Every module must have arrived before the first require: a require that fails once stays failed for the whole visit.
for _, name in { "ShipConfig", "ShipSim", "ShipGunnery", "ShipDamage", "ShipWorld", "ShipCaptain", "ShipDeck", "ShipPredict", "ShipCamera", "ShipFire", "ShipLine", "SailorData", "SailorPose", "CrewWatch", "ShipCrew", "ShipHands", "ShipView", "ShipClient", "Muster", "CompanyData", "Company", "ShipItems", "ShipStation", "MusterClient", "CompanyClient" } do
]=], [=[
-- Every module must have arrived before the first require: a require that fails once stays failed for the whole visit.
for _, name in { "ShipConfig", "ShipSim", "ShipGunnery", "ShipDamage", "ShipWorld", "ShipCaptain", "ShipDeck", "ShipPredict", "ShipCamera", "ShipFire", "ShipLine", "SailorData", "SailorPose", "ShipBody", "CrewWatch", "ShipRopes", "ShipCrew", "ShipHands", "ShipView", "ShipGuard", "ShipLoad", "ShipControls", "ShipFleet", "ShipFooting", "ShipHelm", "ShipHud", "ShipEvents", "ShipClient", "Muster", "CompanyData", "Company", "ShipItems", "ShipStation", "MusterClient", "CompanyClient" } do
]=] },
	} },
	{ "ReplicatedStorage.StrikeFX", {
		{ [=[

-- a ray that only stops on the fixed world: bodies and anything loose are passed through
]=], [=[

-- a piece of a ship is not anchored itself: it hangs on a root that is
local function fixed(part: BasePart): boolean
	local root = part.AssemblyRootPart
	return part.Anchored or root ~= nil and root.Anchored
end

-- a ray that only stops on the fixed world: bodies and anything loose are passed through
]=] },
		{ [=[
		local inst = hit.Instance
		if inst:IsA("Terrain") or (inst.Anchored and not bodyOf(inst)) then return hit end
]=], [=[
		local inst = hit.Instance
		if inst:IsA("Terrain") or (fixed(inst) and not bodyOf(inst)) then return hit end
]=] },
	} },
	{ "ReplicatedStorage.Grapple", {
		{ [=[

-- A ray that looks only at the fixed world: bodies, mounts and loose things in the way are passed through.
]=], [=[

-- a piece of a ship is not anchored itself: it hangs on a root that is
local function fixed(part: BasePart): boolean
	if part.Anchored then return true end
	local root, model = part.AssemblyRootPart, part:FindFirstAncestorOfClass("Model")
	return root ~= nil and root.Anchored and not (model and model:FindFirstChildOfClass("Humanoid")) -- a player who is held still is no hold
end

-- A ray that looks only at the fixed world: bodies, mounts and loose things in the way are passed through.
]=] },
		{ [=[
		hit = workspace:Raycast(origin, direction, params)
		if not hit or hit.Instance.Anchored or hit.Instance:IsA("Terrain") then break end
]=], [=[
		hit = workspace:Raycast(origin, direction, params)
		if not hit or hit.Instance:IsA("Terrain") or fixed(hit.Instance) then break end
]=] },
		{ [=[
	-- only the fixed world holds a hook: never a player, a horse, a creature or anything loose (the server checks the same)
	if not hit.Instance.Anchored and not hit.Instance:IsA("Terrain") then return false end
]=], [=[
	-- only the fixed world holds a hook: never a player, a horse, a creature or anything loose (the server checks the same)
	if not hit.Instance:IsA("Terrain") and not fixed(hit.Instance) then return false end
]=] },
	} },
}

local function find(path: string): any
	local at: any = game
	for n, part in string.split(path, ".") do
		at = n == 1 and game:GetService(part) or at and at:FindFirstChild(part)
	end
	return at
end
local function count(s: string, what: string): number
	local n, from = 0, 1
	while true do
		local a, b = string.find(s, what, from, true)
		if not a then
			return n
		end
		n, from = n + 1, b + 1
	end
end
local function sum(s: string): number
	local h = 7
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local wrong, todo, there, steps = {}, 0, 0, {}
local ships, store = find("ReplicatedStorage.Ships"), game:GetService("ServerStorage")
local keep = store:FindFirstChild(KEEP)
if not ships then
	error("[ShipRework] no ReplicatedStorage.Ships: the ships are not in this file", 0)
end
for _, w in WHOLE do
	local name, long, check, text = w[1], w[2], w[3], w[4]
	local m = ships:FindFirstChild(name)
	local old = keep and keep:FindFirstChild(name)
	if MODE == "undo" then
		if long == 0 then
			if m then
				todo += 1
				table.insert(steps, function()
					m:Destroy()
				end)
			end
		elseif m and old then
			todo += 1
			table.insert(steps, function()
				m.Source = old.Source
			end)
		else
			table.insert(wrong, name .. ": no kept text to go back to")
		end
	elseif m and m.Source == text then
		there += 1
	elseif long == 0 then
		if m then
			table.insert(wrong, name .. ": a module of that name is there already, with another text")
		else
			todo += 1
			table.insert(steps, function()
				local new = Instance.new("ModuleScript")
				new.Name, new.Source, new.Parent = name, text, ships
			end)
		end
	elseif not m then
		table.insert(wrong, name .. ": not there")
	elseif #m.Source ~= long or sum(m.Source) ~= check then
		table.insert(wrong, ("%s: has changed since this was made (%d characters, expected %d)"):format(name, #m.Source, long))
	else
		todo += 1
		table.insert(steps, function()
			local box = store:FindFirstChild(KEEP) or Instance.new("Folder")
			box.Name, box.Parent = KEEP, store
			local copy = box:FindFirstChild(name) or Instance.new("ModuleScript")
			copy.Name, copy.Source, copy.Parent = name, m.Source, box
			m.Source = text
		end)
	end
end
local from, to = 1, 2
if MODE == "undo" then
	from, to = 2, 1
end
for _, entry in PATCHES do
	local m = find(entry[1])
	if not m then
		table.insert(wrong, entry[1] .. ": not there")
		continue
	end
	local src, list = m.Source, entry[2]
	for n = 1, #list do
		local p = list[MODE == "undo" and #list + 1 - n or n]
		local old, new = p[from], p[to]
		if #new >= #old and count(src, new) == 1 or #new < #old and count(src, old) == 0 and count(src, new) >= 1 then
			there += 1
		elseif count(src, old) == 1 then
			local a, b = string.find(src, old, 1, true)
			src = string.sub(src, 1, (a :: number) - 1) .. new .. string.sub(src, (b :: number) + 1)
			todo += 1
		else
			table.insert(wrong, ("%s, piece %d: stands there %d times: %s"):format(entry[1], n, count(src, old), string.sub(old, 1, 90)))
		end
	end
	if src ~= m.Source then
		table.insert(steps, function()
			m.Source = src
		end)
	end
end
for _, w in wrong do
	warn("[ShipRework] " .. w)
end
print(("[ShipRework] %s: %d to do, %d already done, %d don't fit"):format(MODE, todo, there, #wrong))
if MODE ~= "check" then
	if #wrong > 0 then
		error("[ShipRework] nothing was changed", 0)
	end
	for _, step in steps do
		step()
	end
	if MODE == "undo" and keep then
		keep:Destroy()
	end
	print("[ShipRework] done: " .. MODE)
end
