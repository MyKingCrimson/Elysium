--!strict
-- Elysium: face style rolls for character creation (server). Faces are rolled, never picked.
-- Depends on: RaceBodies (FaceStyles, GradeWeights, rollFace, CFG.FaceRerolls). Makes ReplicatedStorage.FaceRollRemote.
-- API: FaceRolls.take(player) -> face style id for a new character (EquipmentService.newCharacter).
--
-- The client asks through FaceRollRemote: "Get" shows the player's current roll (the first is
-- free), "Reroll" spends one of CFG.FaceRerolls. Making a character takes the roll and the
-- next character starts again with a fresh roll and full rerolls.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RACEBODY = require(ReplicatedStorage:WaitForChild("RaceBodies")) :: any

local FaceRolls = {}

FaceRolls.CFG = {
	Cooldown = 0.4, -- seconds between two rolls of one player (rate limit)
}
local CFG = FaceRolls.CFG

type Pending = { face: string, left: number, at: number }
local pending: { [Player]: Pending } = {}
local rng = Random.new()

local function fresh(): Pending
	return { face = RACEBODY.rollFace(rng), left = RACEBODY.CFG.FaceRerolls, at = os.clock() }
end

local function get(player: Player): Pending
	local p = pending[player]
	if not p then
		p = fresh()
		pending[player] = p
	end
	return p
end

-- The face for a character being made now; clears the roll so the next character rolls again
function FaceRolls.take(player: Player?): string
	if not player then return RACEBODY.rollFace(rng) end
	local face = get(player).face
	pending[player] = nil
	return face
end

local remote = ReplicatedStorage:FindFirstChild("FaceRollRemote") :: RemoteFunction?
if not remote then
	local made = Instance.new("RemoteFunction")
	made.Name = "FaceRollRemote"
	made.Parent = ReplicatedStorage
	remote = made
end

(remote :: RemoteFunction).OnServerInvoke = function(player: Player, action: any)
	local p = get(player)
	if action == "Reroll" then
		local now = os.clock()
		if p.left <= 0 or now - p.at < CFG.Cooldown then return p.face, p.left end
		p.face = RACEBODY.rollFace(rng)
		p.left -= 1
		p.at = now
	end
	return p.face, p.left
end

Players.PlayerRemoving:Connect(function(player: Player)
	pending[player] = nil
end)

return FaceRolls
