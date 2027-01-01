--!strict
-- Purpose: the movements of the wolf form, his and hers. The text of one is only read once the first of its kind is seen.
-- Dependencies: CreatureClips, WolfTextHis, WolfTextHers. Made by tools/wolfform/mkclips.py; do not edit.
-- Public: of("His" | "Hers") -> { book, frames[clip], walk, run }: walk and run are the studs a second at which those clips were made. 60 pictures a second.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any

local INFO: { [string]: { names: { string }, frames: { [string]: number }, walk: number, run: number } } = {
	His = { names = { "Hips", "Waist", "Chest", "Ribs", "Hackles", "Neck1", "Neck2", "Head", "Jaw", "Tongue", "LipL", "BrowL", "LidL", "EarL", "LipR", "BrowR", "LidR", "EarR", "T1", "T2", "T3", "T4", "T5", "T6", "ClavL", "ArmL", "ArmTwL", "ForeL", "ForeTwL", "HandL", "Index1L", "Index2L", "Middle1L", "Middle2L", "Ring1L", "Ring2L", "Little1L", "Little2L", "Thumb1L", "Thumb2L", "ClavR", "ArmR", "ArmTwR", "ForeR", "ForeTwR", "HandR", "Index1R", "Index2R", "Middle1R", "Middle2R", "Ring1R", "Ring2R", "Little1R", "Little2R", "Thumb1R", "Thumb2R", "ThighL", "ShinL", "FootL", "ToeL", "ThighR", "ShinR", "FootR", "ToeR", "BeardA1", "BeardA2", "BeardA3", "BeardB1", "BeardB2", "BeardB3", "BraidA1", "BraidA2", "BraidA3" }, frames = { Idle = 720, Walk = 330, Run = 136, Howl = 185, Rake = 175, Bite = 167, Hit = 99, Die = 199 }, walk = 3.84, run = 18.4 },
	Hers = { names = { "Hips", "Waist", "Chest", "Ribs", "Hackles", "Neck1", "Neck2", "Head", "Jaw", "Tongue", "LipL", "BrowL", "LidL", "EarL", "LipR", "BrowR", "LidR", "EarR", "T1", "T2", "T3", "T4", "T5", "T6", "ClavL", "ArmL", "ArmTwL", "ForeL", "ForeTwL", "HandL", "Index1L", "Index2L", "Middle1L", "Middle2L", "Ring1L", "Ring2L", "Little1L", "Little2L", "Thumb1L", "Thumb2L", "ClavR", "ArmR", "ArmTwR", "ForeR", "ForeTwR", "HandR", "Index1R", "Index2R", "Middle1R", "Middle2R", "Ring1R", "Ring2R", "Little1R", "Little2R", "Thumb1R", "Thumb2R", "ThighL", "ShinL", "FootL", "ToeL", "ThighR", "ShinR", "FootR", "ToeR", "BraidA1", "BraidA2", "BraidA3", "BraidB1", "BraidB2", "BraidB3", "BraidC1", "BraidC2", "BraidC3" }, frames = { Idle = 720, Walk = 330, Run = 136, Howl = 185, Rake = 175, Bite = 167, Hit = 99, Die = 199 }, walk = 3.84, run = 18.4 },
}

local WolfClips = {}
local open: { [string]: any } = {}

function WolfClips.of(who: string): any
	local found = open[who]
	if not found then
		local info = INFO[who]
		found = { book = CLIPS.open(info.names, require(ReplicatedStorage:WaitForChild("WolfText" .. who)) :: any), frames = info.frames, walk = info.walk, run = info.run }
		open[who] = found
	end
	return found
end

return WolfClips
