--!strict
-- Purpose: the movements of the six boulder crabs. The text of one crab is only read once it wakes; one that sleeps needs a single picture.
-- Dependencies: CreatureClips, BoulderText<Crab>. Made by tools/boulder/mkclips.py; do not edit. 60 pictures a second.
-- Public: Info[crab] = { speed (studs a second), stride (studs in one turn of its legs), turns (of its legs in the clip Walk), swing (share of a turn a foot is in the air), way (where it walks,
--   seen from itself), feet[leg] = how far that leg is in its turn when Walk begins, mid[leg] = where it stands halfway through its step, cracks (second), dust = { { second, place, strength } } }; of(crab) -> { body, husk }: two books.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any
local V = Vector3.new

local BoulderClips = {}
BoulderClips.Info = {
	Meadow = {
		names = { "Body", "Tree1", "House1", "Core", "LegL1_1", "LegL1_2", "LegL1_3", "LegL2_1", "LegL2_2", "LegL2_3", "LegL3_1", "LegL3_2", "LegL3_3", "LegL4_1", "LegL4_2", "LegL4_3", "ArmL", "ForeL", "ClawL", "FingL", "EyeL", "FeelAL", "FeelBL", "LegR1_1", "LegR1_2", "LegR1_3", "LegR2_1", "LegR2_2", "LegR2_3", "LegR3_1", "LegR3_2", "LegR3_3", "LegR4_1", "LegR4_2", "LegR4_3", "ArmR", "ForeR", "ClawR", "FingR", "EyeR", "FeelAR", "FeelBR", "MouthL", "MouthR", "Tree2", "House2" },
		husk = { "Crust1", "Crust2", "Crust3", "Crust4", "Crust5", "Crust6", "Crust7", "Crust8", "Crust9", "Crust10", "Crust11", "Crust12", "Crust13", "Crust14", "Crust15", "Crust16", "Crust17", "Crust18", "Crust19", "Crust20", "Crust21", "Crust22", "Crust23", "Crust24", "Crust25", "Crust26", "Crust27", "Crust28", "Crust29", "Crust30", "Crust31", "Crust32", "Crust33", "Crust34", "Crust35", "Crust36", "Crust37", "Crust38", "Crust39", "Crust40", "Crust41", "Crust42", "Crust43", "Crust44", "Crust45", "Crust46", "Crust47", "Crust48", "Crust49", "Crust50", "Crust51", "Crust52", "Crust53" },
		frames = { Asleep = 0, Wake = 900, Break = 900, Idle = 600, Walk = 216 },
		speed = 10.4, stride = 37.44, turns = 1, swing = 0.215, way = V(0, 0, -1),
		feet = { LegL1 = 0.6179, LegL2 = 0.3679, LegL3 = 0.1179, LegL4 = 0.8679, LegR1 = 0.1179, LegR2 = 0.8679, LegR3 = 0.6179, LegR4 = 0.3679 },
		mid = { LegL1 = V(-60.828, -0.5, -44.09), LegL2 = V(-66.188, -0.5, -11.789), LegL3 = V(-70.119, -0.5, 13.104), LegL4 = V(-56.533, -0.5, 45.111), LegR1 = V(58.028, -0.5, -37.635), LegR2 = V(70.057, -0.5, -17.707), LegR3 = V(65.784, -0.5, 17.892), LegR4 = V(58.427, -0.5, 43.454) },
		cracks = 4.03, dust = { { 3.8, V(-22, 1, -46), 1.5 }, { 4.26, V(22, 1, -44), 1.5 }, { 5.06, V(-31.6, 0.6, -42), 1.5 }, { 5.52, V(-28, 0.8, -66), 1.4 }, { 5.64, V(21.8, 0.6, -42.8), 1.5 }, { 5.98, V(26, 0.8, -62), 1.4 }, { 6.07, V(-38.6, 0.6, -26.2), 1.1 }, { 6.14, V(-54.8, 0.6, -23.8), 1.5 }, { 6.15, V(47.8, 0.6, -28.2), 1.5 }, { 6.6, V(52.4, 0.6, -12.6), 1.5 }, { 6.6, V(38.6, 0.6, -26.2), 1.1 }, { 7.39, V(-56.6, 0.6, 17.2), 1.5 }, { 7.42, V(-53, 0.6, -2.6), 1.5 }, { 7.52, V(-40.4, 0.6, -9.8), 1.1 }, { 7.94, V(51, 0.6, 17), 1.5 }, { 7.99, V(40.4, 0.6, -9.8), 1.1 }, { 8.47, V(-48, 0.6, 37.8), 1.5 }, { 8.58, V(40.4, 0.6, 9.8), 1.1 }, { 8.75, V(20.8, 0.6, 41.6), 1.5 }, { 8.98, V(-40.4, 0.6, 9.8), 1.1 }, { 9.24, V(5, 0.6, 49.8), 1.5 }, { 9.48, V(-18, 0.6, 49.4), 1.5 }, { 9.51, V(-38.6, 0.6, 28), 1.1 }, { 9.9, V(38.6, 0.6, 28), 1.1 } },
	},
	Shore = {
		names = { "Body", "House1", "Core", "LegL1_1", "LegL1_2", "LegL1_3", "LegL2_1", "LegL2_2", "LegL2_3", "LegL3_1", "LegL3_2", "LegL3_3", "LegL4_1", "LegL4_2", "LegL4_3", "LegR1_1", "LegR1_2", "LegR1_3", "LegR2_1", "LegR2_2", "LegR2_3", "LegR3_1", "LegR3_2", "LegR3_3", "LegR4_1", "LegR4_2", "LegR4_3", "ArmL", "ForeL", "ClawL", "FingL", "ArmR", "ForeR", "ClawR", "FingR", "EyeL", "FeelAL", "FeelBL", "EyeR", "FeelAR", "FeelBR", "MouthL", "MouthR", "House2" },
		husk = { "Crust1", "Crust2", "Crust3", "Crust4", "Crust5", "Crust6", "Crust7", "Crust8", "Crust9", "Crust10", "Crust11", "Crust12", "Crust13", "Crust14", "Crust15", "Crust16", "Crust17", "Crust18", "Crust19", "Crust20", "Crust21", "Crust22", "Crust23", "Crust24", "Crust25", "Crust26", "Crust27", "Crust28", "Crust29", "Crust30", "Crust31", "Crust32", "Crust33", "Crust34", "Crust35", "Crust36", "Crust37", "Crust38", "Crust39", "Crust40", "Crust41", "Crust42", "Crust43", "Crust44", "Crust45", "Crust46", "Crust47", "Crust48", "Crust49", "Crust50", "Crust51", "Crust52", "Crust53", "Crust54", "Crust55", "Crust56", "Crust57", "Crust58", "Crust59", "Crust60", "Crust61", "Crust62" },
		frames = { Asleep = 0, Wake = 810, Break = 810, Idle = 480, Walk = 228 },
		speed = 26, stride = 24.7, turns = 4, swing = 0.42, way = V(-1, 0, 0),
		feet = { LegL1 = 0.6167, LegL2 = 0.1167, LegL3 = 0.6167, LegL4 = 0.1167, LegR1 = 0.1167, LegR2 = 0.6167, LegR3 = 0.1167, LegR4 = 0.6167 },
		mid = { LegL1 = V(-69.517, -0.5, -59.887), LegL2 = V(-78.915, -0.5, -17.491), LegL3 = V(-82.597, -0.5, 19.158), LegL4 = V(-66.213, -0.5, 59.945), LegR1 = V(67.123, -0.5, -53.247), LegR2 = V(82.38, -0.5, -23.54), LegR3 = V(78.698, -0.5, 23.873), LegR4 = V(67.872, -0.5, 58.351) },
		cracks = 3.53, dust = { { 4.58, V(-47.4, 0.6, 4.2), 1.5 }, { 5.05, V(-52.6, 0.6, -18.4), 1.5 }, { 5.23, V(-39.6, 0.6, -29.4), 1.5 }, { 5.5, V(-39.2, 0.6, 43.2), 1.5 }, { 5.61, V(-46.8, 0.4, -30.6), 1.1 }, { 5.82, V(-22.4, 0.6, -43.2), 1.5 }, { 5.89, V(-48.4, 0.4, -10.2), 1.1 }, { 5.95, V(-19.4, 0.6, 48.2), 1.5 }, { 6.16, V(-48.4, 0.4, 12), 1.1 }, { 6.44, V(-46.8, 0.4, 32.2), 1.1 }, { 6.71, V(46.8, 0.4, -30.6), 1.1 }, { 6.88, V(9.4, 0.6, 44.6), 1.5 }, { 6.99, V(48.4, 0.4, -10.2), 1.1 }, { 7.19, V(22.8, 0.6, -41.8), 1.5 }, { 7.27, V(48.4, 0.4, 12), 1.1 }, { 7.54, V(46.8, 0.4, 32.2), 1.1 }, { 7.62, V(36.8, 0.6, 47.4), 1.5 }, { 7.82, V(43.6, 0.6, -28.8), 1.5 }, { 8.01, V(47.4, 0.6, -24), 1.5 }, { 8.44, V(49, 0.6, 15.4), 1.5 } },
	},
	Moor = {
		names = { "Body", "Core", "LegL1_1", "LegL1_2", "LegL1_3", "LegL2_1", "LegL2_2", "LegL2_3", "LegL3_1", "LegL3_2", "LegL3_3", "LegL4_1", "LegL4_2", "LegL4_3", "LegR1_1", "LegR1_2", "LegR1_3", "LegR2_1", "LegR2_2", "LegR2_3", "LegR3_1", "LegR3_2", "LegR3_3", "LegR4_1", "LegR4_2", "LegR4_3", "ArmL", "ForeL", "ClawL", "FingL", "ArmR", "ForeR", "ClawR", "FingR", "EyeL", "FeelAL", "FeelBL", "EyeR", "FeelAR", "FeelBR", "MouthL", "MouthR" },
		husk = { "Crust1", "Crust2", "Crust3", "Crust4", "Crust5", "Crust6", "Crust7", "Crust8", "Crust9", "Crust10", "Crust11", "Crust12", "Crust13", "Crust14", "Crust15", "Crust16", "Crust17", "Crust18", "Crust19", "Crust20", "Crust21", "Crust22", "Crust23", "Crust24", "Crust25", "Crust26", "Crust27", "Crust28", "Crust29", "Crust30", "Crust31", "Crust32", "Crust33", "Crust34", "Crust35", "Crust36", "Crust37", "Crust38", "Crust39", "Crust40", "Crust41", "Crust42", "Crust43", "Crust44", "Crust45", "Crust46", "Crust47", "Crust48", "Crust49", "Crust50", "Crust51", "Crust52", "Crust53", "Crust54", "Crust55", "Crust56", "Crust57", "Crust58", "Crust59" },
		frames = { Asleep = 0, Wake = 972, Break = 972, Idle = 720, Walk = 300 },
		speed = 7.2, stride = 36, turns = 1, swing = 0.215, way = V(0, 0, -1),
		feet = { LegL1 = 0.2087, LegL2 = 0.9587, LegL3 = 0.7087, LegL4 = 0.4587, LegR1 = 0.7087, LegR2 = 0.4587, LegR3 = 0.2087, LegR4 = 0.9587 },
		mid = { LegL1 = V(-51.412, -0.5, -38.428), LegL2 = V(-55.068, -0.5, -7.345), LegL3 = V(-58.879, -0.5, 12.938), LegL4 = V(-46.374, -0.5, 41.629), LegR1 = V(48.348, -0.5, -31.306), LegR2 = V(59.228, -0.5, -13.826), LegR3 = V(54.268, -0.5, 18.219), LegR4 = V(48.397, -0.5, 39.773) },
		cracks = 3.94, dust = { { 4.89, V(-23.2, 0.6, -23), 1.5 }, { 5.46, V(30.4, 0.6, -30.8), 1.5 }, { 5.8, V(40.8, 0.6, -17.4), 1.5 }, { 5.88, V(-35, 0.6, -8.2), 1.5 }, { 6.08, V(41.6, 0.6, -14), 1.5 }, { 6.64, V(-26.4, 0.4, -18.6), 1.1 }, { 6.7, V(-42.8, 0.6, -9.8), 1.5 }, { 6.75, V(-46.8, 0.6, 10.2), 1.5 }, { 7.15, V(26.4, 0.4, -18.6), 1.1 }, { 7.2, V(43, 0.6, 9.2), 1.5 }, { 7.66, V(-28, 0.4, -5.4), 1.1 }, { 7.72, V(-40, 0.6, 33.2), 1.5 }, { 7.89, V(23.8, 0.6, 33.4), 1.5 }, { 8.17, V(28, 0.4, -5.4), 1.1 }, { 8.36, V(8.2, 0.6, 42.2), 1.5 }, { 8.5, V(-12.6, 0.6, 49.4), 1.5 }, { 8.68, V(28, 0.4, 8.8), 1.1 }, { 9.19, V(-28, 0.4, 8.8), 1.1 }, { 9.71, V(-26.4, 0.4, 22.4), 1.1 }, { 10.22, V(26.4, 0.4, 22.4), 1.1 } },
	},
	Forest = {
		names = { "Body", "Tree1", "Tree2", "Tree3", "Tree4", "Tree5", "Tree6", "House1", "Core", "LegL1_1", "LegL1_2", "LegL1_3", "LegL2_1", "LegL2_2", "LegL2_3", "LegL3_1", "LegL3_2", "LegL3_3", "LegL4_1", "LegL4_2", "LegL4_3", "LegR1_1", "LegR1_2", "LegR1_3", "LegR2_1", "LegR2_2", "LegR2_3", "LegR3_1", "LegR3_2", "LegR3_3", "LegR4_1", "LegR4_2", "LegR4_3", "ArmL", "ForeL", "ClawL", "FingL", "ArmR", "ForeR", "ClawR", "FingR", "EyeL", "FeelAL", "FeelBL", "EyeR", "FeelAR", "FeelBR", "MouthL", "MouthR", "Tree7", "Tree8", "Tree9", "Tree10", "Tree11", "Tree12", "House2" },
		husk = { "Crust1", "Crust2", "Crust3", "Crust4", "Crust5", "Crust6", "Crust7", "Crust8", "Crust9", "Crust10", "Crust11", "Crust12", "Crust13", "Crust14", "Crust15", "Crust16", "Crust17", "Crust18", "Crust19", "Crust20", "Crust21", "Crust22", "Crust23", "Crust24", "Crust25", "Crust26", "Crust27", "Crust28", "Crust29", "Crust30", "Crust31", "Crust32", "Crust33", "Crust34", "Crust35", "Crust36", "Crust37", "Crust38", "Crust39", "Crust40", "Crust41", "Crust42", "Crust43", "Crust44", "Crust45", "Crust46", "Crust47", "Crust48", "Crust49", "Crust50", "Crust51", "Crust52", "Crust53", "Crust54", "Crust55", "Crust56", "Crust57", "Crust58", "Crust59", "Crust60", "Crust61" },
		frames = { Asleep = 0, Wake = 876, Break = 876, Idle = 600, Walk = 264 },
		speed = 6, stride = 13.2, turns = 2, swing = 0.215, way = V(0, 0, -1),
		feet = { LegL1 = 0.4388, LegL2 = 0.1888, LegL3 = 0.9388, LegL4 = 0.6888, LegR1 = 0.9388, LegR2 = 0.6888, LegR3 = 0.4388, LegR4 = 0.1888 },
		mid = { LegL1 = V(-53.327, -0.5, -38.868), LegL2 = V(-55.221, -0.5, -8.834), LegL3 = V(-59.269, -0.5, 10.785), LegL4 = V(-50.405, -0.302, 39.201), LegR1 = V(50.5, -0.5, -31.767), LegR2 = V(59.128, -0.5, -15.344), LegR3 = V(54.891, -0.5, 16.052), LegR4 = V(52.372, 1.588, 37.306) },
		cracks = 4.45, dust = { { 5.43, V(-24.6, 0.6, -37.4), 1.5 }, { 5.83, V(22.8, 0.6, -40), 1.5 }, { 6.27, V(43.2, 0.6, -21.6), 1.5 }, { 6.37, V(-44.4, 0.6, -16.2), 1.5 }, { 6.59, V(-53.6, 0.4, -10.2), 1.1 }, { 6.65, V(52.2, 0.6, -8.4), 1.5 }, { 6.97, V(53.6, 0.4, -10.2), 1.1 }, { 7.22, V(-56.2, 0.6, 17.8), 1.5 }, { 7.26, V(-55.4, 0.6, -4.8), 1.5 }, { 7.34, V(-51.8, 0.4, -30.6), 1.1 }, { 7.72, V(51.8, 0.4, -30.6), 1.1 }, { 7.78, V(55.4, 0.6, 21.4), 1.5 }, { 8.1, V(-53.6, 0.4, 11.6), 1.1 }, { 8.11, V(-45.6, 0.6, 39.8), 1.5 }, { 8.16, V(35.8, 0.6, 42.8), 1.5 }, { 8.48, V(53.6, 0.4, 11.6), 1.1 }, { 8.78, V(9.8, 0.6, 55.2), 1.5 }, { 8.85, V(-51.8, 0.4, 34), 1.1 }, { 8.99, V(-8.2, 0.6, 49), 1.5 }, { 9.23, V(51.8, 0.4, 34), 1.1 } },
	},
	Basalt = {
		names = { "Body", "Core", "LegL1_1", "LegL1_2", "LegL1_3", "LegL2_1", "LegL2_2", "LegL2_3", "LegL3_1", "LegL3_2", "LegL3_3", "LegL4_1", "LegL4_2", "LegL4_3", "LegR1_1", "LegR1_2", "LegR1_3", "LegR2_1", "LegR2_2", "LegR2_3", "LegR3_1", "LegR3_2", "LegR3_3", "LegR4_1", "LegR4_2", "LegR4_3", "ArmL", "ForeL", "ClawL", "FingL", "ArmR", "ForeR", "ClawR", "FingR", "EyeL", "FeelAL", "FeelBL", "EyeR", "FeelAR", "FeelBR", "MouthL", "MouthR" },
		husk = { "Crust1", "Crust2", "Crust3", "Crust4", "Crust5", "Crust6", "Crust7", "Crust8", "Crust9", "Crust10", "Crust11", "Crust12", "Crust13", "Crust14", "Crust15", "Crust16", "Crust17", "Crust18", "Crust19", "Crust20", "Crust21", "Crust22", "Crust23", "Crust24", "Crust25", "Crust26", "Crust27", "Crust28", "Crust29", "Crust30", "Crust31", "Crust32", "Crust33", "Crust34", "Crust35", "Crust36", "Crust37", "Crust38", "Crust39", "Crust40", "Crust41", "Crust42", "Crust43", "Crust44", "Crust45", "Crust46", "Crust47", "Crust48", "Crust49", "Crust50", "Crust51", "Crust52", "Crust53", "Crust54", "Crust55", "Crust56" },
		frames = { Asleep = 0, Wake = 900, Break = 900, Idle = 660, Walk = 264 },
		speed = 10.8, stride = 47.52, turns = 1, swing = 0.215, way = V(0, 0, -1),
		feet = { LegL1 = 0.2664, LegL2 = 0.0164, LegL3 = 0.7664, LegL4 = 0.5164, LegR1 = 0.7664, LegR2 = 0.5164, LegR3 = 0.2664, LegR4 = 0.0164 },
		mid = { LegL1 = V(-62.411, -0.5, -57.677), LegL2 = V(-73.175, -0.5, -15.724), LegL3 = V(-77.111, -0.5, 18.878), LegL4 = V(-58.81, -0.5, 58.551), LegR1 = V(59.764, -0.5, -50.141), LegR2 = V(77.124, -0.5, -22.499), LegR3 = V(72.688, -0.5, 24.077), LegR4 = V(60.64, -0.5, 56.835) },
		cracks = 3.95, dust = { { 4.55, V(-31.4, 0.4, -6.8), 0.88 }, { 4.97, V(18, 0.6, -39.4), 1.5 }, { 5.04, V(-20.6, 0.6, -31.4), 1.5 }, { 5.28, V(31.4, 0.4, 8.8), 0.88 }, { 5.86, V(-37, 0.6, -22.8), 1.5 }, { 6.01, V(-29.8, 0.4, 23.8), 0.88 }, { 6.01, V(39, 0.6, -23.4), 1.5 }, { 6.53, V(44.6, 0.6, -11.2), 1.5 }, { 6.74, V(29.8, 0.4, -20.4), 0.88 }, { 6.99, V(-46, 0.6, -11), 1.5 }, { 7.35, V(-43.2, 0.6, 11), 1.5 }, { 7.47, V(-31.4, 0.4, 8.8), 0.88 }, { 7.82, V(43.8, 0.6, 11), 1.5 }, { 8.2, V(31.4, 0.4, -6.8), 0.88 }, { 8.39, V(33.2, 0.6, 32.4), 1.5 }, { 8.39, V(-32.8, 0.6, 32), 1.5 }, { 8.86, V(14.4, 0.6, 38.4), 1.5 }, { 8.93, V(-29.8, 0.4, -20.4), 0.88 }, { 9.3, V(-14.8, 0.6, 39.2), 1.5 }, { 9.65, V(29.8, 0.4, 23.8), 0.88 } },
	},
	Young = {
		names = { "Body", "Tree1", "Core", "LegL1_1", "LegL1_2", "LegL1_3", "LegL2_1", "LegL2_2", "LegL2_3", "LegL3_1", "LegL3_2", "LegL3_3", "LegL4_1", "LegL4_2", "LegL4_3", "LegR1_1", "LegR1_2", "LegR1_3", "LegR2_1", "LegR2_2", "LegR2_3", "LegR3_1", "LegR3_2", "LegR3_3", "LegR4_1", "LegR4_2", "LegR4_3", "ArmL", "ForeL", "ClawL", "FingL", "ArmR", "ForeR", "ClawR", "FingR", "EyeL", "FeelAL", "FeelBL", "EyeR", "FeelAR", "FeelBR", "MouthL", "MouthR", "Tree2" },
		husk = { "Crust1", "Crust2", "Crust3", "Crust4", "Crust5", "Crust6", "Crust7", "Crust8", "Crust9", "Crust10", "Crust11", "Crust12", "Crust13", "Crust14", "Crust15", "Crust16", "Crust17", "Crust18", "Crust19", "Crust20", "Crust21", "Crust22", "Crust23", "Crust24", "Crust25", "Crust26", "Crust27", "Crust28", "Crust29", "Crust30", "Crust31", "Crust32", "Crust33", "Crust34", "Crust35", "Crust36", "Crust37", "Crust38", "Crust39", "Crust40", "Crust41", "Crust42", "Crust43", "Crust44", "Crust45", "Crust46" },
		frames = { Asleep = 0, Wake = 480, Break = 480, Idle = 360, Walk = 202 },
		speed = 14.8, stride = 8.288, turns = 6, swing = 0.42, way = V(0, 0, -1),
		feet = { LegL1 = 0.3488, LegL2 = 0.8488, LegL3 = 0.3488, LegL4 = 0.8488, LegR1 = 0.8488, LegR2 = 0.3488, LegR3 = 0.8488, LegR4 = 0.3488 },
		mid = { LegL1 = V(-21.085, -0.21, -15.852), LegL2 = V(-22.956, -0.21, -3.788), LegL3 = V(-24.699, -0.21, 4.315), LegL4 = V(-19.681, -0.21, 15.485), LegR1 = V(19.852, -0.21, -13.033), LegR2 = V(24.66, -0.21, -6.373), LegR3 = V(22.789, -0.21, 6.406), LegR4 = V(20.539, -0.21, 14.732) },
		cracks = 4.65, dust = { { 4.85, V(-10.4, 0.4, -7.8), 1.1 }, { 4.92, V(10.4, 0.4, -7.8), 1.1 }, { 4.99, V(-11.2, 0.4, -2.8), 1.1 }, { 5.06, V(11.2, 0.4, -2.8), 1.1 }, { 5.13, V(11.2, 0.4, 2.8), 1.1 }, { 5.2, V(-11.2, 0.4, 2.8), 1.1 }, { 5.22, V(8.4, 0.6, 14.4), 1.5 }, { 5.22, V(-13, 0.6, -9.8), 1.5 }, { 5.25, V(9.6, 0.6, -10.4), 1.5 }, { 5.27, V(-10.4, 0.4, 8.2), 1.1 }, { 5.28, V(-16.8, 0.6, -4.2), 1.5 }, { 5.34, V(-2.6, 0.6, 17.2), 1.5 }, { 5.34, V(10.4, 0.4, 8.2), 1.1 }, { 5.38, V(-17, 0.6, 5.4), 1.5 }, { 5.39, V(16.2, 0.6, -4.4), 1.5 }, { 5.42, V(-12.8, 0.6, 12.2), 1.5 }, { 5.44, V(16.6, 0.6, 6.2), 1.5 } },
	},
} :: { [string]: any }

local open: { [string]: any } = {}

function BoulderClips.of(crab: string): { body: any, husk: any }
	local found = open[crab]
	if not found then
		local info = BoulderClips.Info[crab]
		local text = require(ReplicatedStorage:WaitForChild("BoulderText" .. crab)) :: any
		found = { body = CLIPS.open(info.names, text), husk = CLIPS.open(info.husk, text) }
		open[crab] = found
	end
	return found
end

return BoulderClips
