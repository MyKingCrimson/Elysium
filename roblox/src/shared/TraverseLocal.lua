--!strict
-- Purpose: what pole swing, grapple and speed lines share on the local client: the body, the hand-over with Parkour, the one remote.
-- Dependencies: ReplicatedStorage.TraverseData; ReplicatedStorage.Parkour when the parkour movement is installed (optional).
-- Public: Local.body(), .owner, .take(name), .release(velocity?), .send(state, part?, point?), .speed(), .quality(), .onRefuse(fn), .onJump(fn), .moveInput(), .holders(root), .able(humanoid).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage:WaitForChild("TraverseData"))

local Local = {}

-- "pole" or "rope" while one of them moves the body; nil when nobody here does
Local.owner = nil :: string?

local player = Players.LocalPlayer :: Player
local stateRemote: RemoteEvent? = nil
local parkour: any = nil
local refused: { (string) -> () } = {}

-- The parkour module's local table, once it exists (it may be installed later than this).
local function parkourLocal(): any
	if parkour == nil then
		local module = ReplicatedStorage:FindFirstChild("Parkour")
		if module and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			parkour = if ok and type(result) == "table" then result.Local else false
		end
	end
	return parkour or nil
end

function Local.body(): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then return nil, nil, nil end
	return character, root, humanoid
end

-- True when the caller now owns the body; parkour starts no move until release.
function Local.take(name: string): boolean
	if Local.owner ~= nil then return false end
	local moves = parkourLocal()
	if moves and moves.busy then return false end
	Local.owner = name
	if moves and moves.hold then moves.hold(true) end
	return true
end

-- Gives the body back, thrown at this velocity when one is given.
function Local.release(velocity: Vector3?)
	if Local.owner == nil then return end
	Local.owner = nil
	local moves = parkourLocal()
	local function giveBack()
		-- unless someone here took the body again in the meantime
		if Local.owner == nil and moves and moves.hold then moves.hold(false) end
	end
	if not velocity then
		giveBack()
		return
	end
	if moves and moves.launch then
		moves.launch(velocity, nil, nil)
		-- the jump press that let go must not also be read by parkour as an air dash: it gets the body back after this input is over
		task.defer(giveBack)
		return
	end
	giveBack()
	local _, root = Local.body()
	if root then root.AssemblyLinearVelocity = velocity end
end

-- False while the body may not start a swing or a throw: seated (a horse, a cart), swimming or carried by the wind (Lifted).
function Local.able(humanoid: Humanoid): boolean
	local body = humanoid.Parent
	if humanoid.SeatPart ~= nil or humanoid.Sit or body and body:GetAttribute("Lifted") then return false end
	return humanoid:GetState() ~= Enum.HumanoidStateType.Swimming
end

function Local.send(state: string?, part: BasePart?, point: Vector3?)
	-- the pose on this client does not wait for the server: the same attribute, written here first
	local character = player.Character
	if character then
		character:SetAttribute(Data.Net.Attribute, state)
		if state == nil then character:SetAttribute(Data.Net.Lean, nil) end
	end
	if not stateRemote then return end
	stateRemote:FireServer(state, part, point)
end

-- Speed of the local body in studs per second.
function Local.speed(): number
	local _, root = Local.body()
	return if root then root.AssemblyLinearVelocity.Magnitude else 0
end

function Local.quality(): number
	local level = player:GetAttribute("Quality")
	if type(level) == "number" then return math.clamp(math.floor(level), 0, 3) end
	return 2
end

-- Forward (+) or back (-) and right (+) or left (-) from keys, stick or the touch pad, as the humanoid sees them.
function Local.moveInput(): (number, number)
	local _, root, humanoid = Local.body()
	local camera = workspace.CurrentCamera
	if not root or not humanoid or not camera then return 0, 0 end
	local move = humanoid.MoveDirection
	if move.Magnitude < 0.05 then return 0, 0 end
	local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.01 then return 0, 0 end
	look = look.Unit
	local right = Vector3.new(-look.Z, 0, look.X)
	return move:Dot(look), move:Dot(right)
end

-- The two constraints that can hold the body's place and facing; made once per character, switched on by whoever owns the body.
function Local.holders(root: BasePart): (AlignPosition, AlignOrientation)
	local position = root:FindFirstChild("TraverseHold")
	local turn = root:FindFirstChild("TraverseTurn")
	if position and position:IsA("AlignPosition") and turn and turn:IsA("AlignOrientation") then return position, turn end
	local attachment = Instance.new("Attachment")
	attachment.Name = "TraverseGrip"
	attachment.Parent = root
	local newPosition = Instance.new("AlignPosition")
	newPosition.Name = "TraverseHold"
	newPosition.Mode = Enum.PositionAlignmentMode.OneAttachment
	newPosition.Attachment0 = attachment
	newPosition.MaxForce = math.huge
	newPosition.MaxVelocity = math.huge
	newPosition.Enabled = false
	newPosition.Parent = root
	local newTurn = Instance.new("AlignOrientation")
	newTurn.Name = "TraverseTurn"
	newTurn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	newTurn.Attachment0 = attachment
	newTurn.MaxTorque = math.huge
	newTurn.Enabled = false
	newTurn.Parent = root
	return newPosition, newTurn
end

-- Jump presses, heard two ways: JumpRequest (touch button, default controls) and the key or pad button itself.
-- Seen in Play: while the body is held (humanoid in Physics state) Space arrives as input but no JumpRequest fires.
function Local.onJump(fn: () -> ()): { RBXScriptConnection }
	local UserInputService = game:GetService("UserInputService")
	return {
		UserInputService.JumpRequest:Connect(fn),
		UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if processed then return end
			if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then fn() end
		end),
	}
end

function Local.onRefuse(fn: (string) -> ())
	table.insert(refused, fn)
end

function Local.start()
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(Data.Net.Folder)
		stateRemote = folder:WaitForChild("State") :: RemoteEvent
		local refuse = folder:WaitForChild("Refuse") :: RemoteEvent
		refuse.OnClientEvent:Connect(function(reason: string)
			for _, fn in refused do fn(reason) end
		end)
	end)
end

return Local
