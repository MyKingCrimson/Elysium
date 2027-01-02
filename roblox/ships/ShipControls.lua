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
