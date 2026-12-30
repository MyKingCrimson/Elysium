--!strict
-- Purpose: the movements of the six kobolds. The text of one kobold is only read once the first of its kind is seen.
-- Dependencies: CreatureClips, KoboldText<Kobold>. Made by tools/kobolds/mkclips.py; do not edit.
-- Public: of(kobold) -> { book, frames[clip], walk, run }: walk and run are the studs a second at which those clips were made. 60 pictures a second.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any

local INFO: { [string]: { names: { string }, frames: { [string]: number }, walk: number, run: number } } = {
	Claw = { names = { "Hips", "Waist", "Chest", "Neck1", "Neck2", "Head", "Jaw", "Tongue", "LidL", "LidR", "T1", "T2", "T3", "T4", "T5", "T6", "T7", "ArmL", "ForeL", "HandL", "FingL", "ArmR", "ForeR", "HandR", "ThighL", "ShinL", "FootL", "ToeL", "ThighR", "ShinR", "FootR", "ToeR", "Rag1", "Rag2" }, frames = { Idle = 480, Walk = 516, Run = 150, Strike = 221, Hit = 137, Die = 167 }, walk = 2.8, run = 10.12 },
	Horn = { names = { "Hips", "Waist", "Chest", "Neck1", "Neck2", "Head", "Jaw", "Tongue", "LidL", "LidR", "T1", "T2", "T3", "T4", "T5", "T6", "T7", "ArmL", "ForeL", "HandL", "FingL", "ArmR", "ForeR", "HandR", "ThighL", "ShinL", "FootL", "ToeL", "ThighR", "ShinR", "FootR", "ToeR", "Rag1", "Rag2", "Pack", "Trap" }, frames = { Idle = 480, Walk = 552, Run = 155, Strike = 191, Hit = 137, Die = 167 }, walk = 2.56, run = 8.8 },
	Scale = { names = { "Hips", "Waist", "Chest", "Neck1", "Neck2", "Head", "Jaw", "Tongue", "LidL", "LidR", "T1", "T2", "T3", "T4", "T5", "T6", "T7", "ArmL", "ForeL", "HandL", "ArmR", "ForeR", "HandR", "ThighL", "ShinL", "FootL", "ToeL", "ThighR", "ShinR", "FootR", "ToeR", "Rag1", "Rag2" }, frames = { Idle = 480, Walk = 528, Run = 150, Strike = 203, Hit = 137, Die = 167 }, walk = 2.4, run = 7.72 },
	Tail = { names = { "Hips", "Waist", "Chest", "Neck1", "Neck2", "Head", "Jaw", "Tongue", "LidL", "LidR", "T1", "T2", "T3", "T4", "T5", "T6", "T7", "T8", "T9", "T10", "ArmL", "ForeL", "HandL", "FingL", "ArmR", "ForeR", "HandR", "ThighL", "ShinL", "FootL", "ToeL", "ThighR", "ShinR", "FootR", "ToeR", "Rag1", "Rag2", "Lamp" }, frames = { Idle = 480, Walk = 432, Run = 132, Strike = 185, Hit = 125, Die = 167 }, walk = 3.2, run = 10.4 },
	Elder = { names = { "Hips", "Waist", "Chest", "Neck1", "Neck2", "Head", "Jaw", "Tongue", "LidL", "LidR", "T1", "T2", "T3", "T4", "T5", "T6", "T7", "ArmL", "ForeL", "HandL", "FingL", "ArmR", "ForeR", "HandR", "ThighL", "ShinL", "FootL", "ToeL", "ThighR", "ShinR", "FootR", "ToeR", "Rag1", "Rag2", "Charm", "Cape1", "Cape2", "Cape3" }, frames = { Idle = 480, Walk = 648, Run = 150, Strike = 197, Hit = 137, Die = 167 }, walk = 2, run = 7.78 },
	Young = { names = { "Hips", "Waist", "Chest", "Neck1", "Neck2", "Head", "Jaw", "Tongue", "LidL", "LidR", "T1", "T2", "T3", "T4", "T5", "T6", "T7", "ArmL", "ForeL", "HandL", "FingL", "ArmR", "ForeR", "HandR", "FingR", "ThighL", "ShinL", "FootL", "ToeL", "ThighR", "ShinR", "FootR", "ToeR" }, frames = { Idle = 480, Walk = 312, Run = 100, Strike = 191, Hit = 137, Die = 167 }, walk = 2.24, run = 6.8 },
}

local KoboldClips = {}
local open: { [string]: any } = {}

function KoboldClips.of(kobold: string): any
	local found = open[kobold]
	if not found then
		local info = INFO[kobold]
		found = { book = CLIPS.open(info.names, require(ReplicatedStorage:WaitForChild("KoboldText" .. kobold)) :: any), frames = info.frames, walk = info.walk, run = info.run }
		open[kobold] = found
	end
	return found
end

return KoboldClips
