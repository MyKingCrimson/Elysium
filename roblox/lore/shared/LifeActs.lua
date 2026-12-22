--!strict
-- Purpose: how townsfolk look while they do something: a resting pose per act plus small swings, laid over the movement
--   layer (Locomotion) that already breathes, walks and looks about.
-- Dependencies: none (pure data). Joint keys and signs are WeaponAnims.Joints: +x lifts an arm or a thigh forward.
-- Public API: LifeActs[act] = { pose = { [joint] = { x, y, z } }, swing = { [joint] = { x, y, z, perSecond, phase } }?, sit = true?, kneel = true?, ground = true? }.

export type Act = { pose: { [string]: { number } }, swing: { [string]: { number } }?, sit: boolean?, kneel: boolean?, ground: boolean? }

local SIT = { RH = { 88, 0, 5 }, LH = { 86, 0, -6 }, RK = { -86, 0, 0 }, LK = { -80, 0, 0 } }

local function sitting(arms: { [string]: { number } }): { [string]: { number } }
	local out = table.clone(SIT)
	for joint, a in pairs(arms) do
		out[joint] = a
	end
	return out
end

local acts: { [string]: Act } = {
	stand = { pose = {} },
	play = { pose = {} }, -- children: LifePath runs them about, the movement layer does the rest
	-- hands low in front, a word now and then with one hand
	talk = { pose = { RS = { 24, -14, 0 }, RE = { 62, 0, 0 }, LS = { 10, 0, -4 }, LE = { 16, 0, 0 } },
		swing = { RS = { 9, 0, 0, 0.45, 0 }, RE = { 14, 0, 0, 0.7, 0.3 }, N = { 4, 6, 0, 0.31, 0.6 } } },
	-- long pulls through the rows
	rake = { pose = { RS = { 46, -10, 0 }, RE = { 40, 0, 0 }, LS = { 62, 12, 0 }, LE = { 24, 0, 0 }, W = { -14, 0, 0 }, N = { -8, 0, 0 } },
		swing = { RS = { 16, 0, 0, 0.42, 0 }, LS = { 18, 0, 0, 0.42, 0 }, W = { 7, 5, 0, 0.42, 0.25 } } },
	-- low beside the animal, hands in turn
	milk = { pose = sitting({ RS = { 58, 0, 0 }, RE = { 26, 0, 0 }, LS = { 58, 0, 0 }, LE = { 26, 0, 0 }, W = { -16, 0, 0 }, N = { -10, 0, 0 } }),
		swing = { RE = { 13, 0, 0, 1.1, 0 }, LE = { 13, 0, 0, 1.1, 0.5 } }, sit = true },
	-- hand over hand on the well rope
	draw = { pose = { RS = { 74, -16, 0 }, RE = { 44, 0, 0 }, LS = { 74, 16, 0 }, LE = { 44, 0, 0 }, W = { -8, 0, 0 }, N = { -12, 0, 0 } },
		swing = { RS = { 26, 0, 0, 0.55, 0 }, LS = { 26, 0, 0, 0.55, 0.5 }, W = { 5, 0, 0, 1.1, 0 } } },
	-- one hand offers, the other counts
	trade = { pose = { RS = { 58, 8, 0 }, RE = { 28, 0, 0 }, LS = { 30, 14, 0 }, LE = { 62, 0, 0 } },
		swing = { RS = { 10, 6, 0, 0.23, 0 }, LE = { 8, 0, 0, 0.6, 0.2 }, N = { 0, 10, 0, 0.17, 0 } } },
	-- net or cloth in the lap, small quick hands
	mend = { pose = sitting({ RS = { 40, -16, 0 }, RE = { 64, 0, 0 }, LS = { 40, 16, 0 }, LE = { 64, 0, 0 }, W = { -8, 0, 0 }, N = { -20, 0, 0 } }),
		swing = { RE = { 10, 0, 0, 0.8, 0 }, RS = { 6, 0, 0, 0.8, 0.25 } }, sit = true },
	-- hammer up, then down hard: two swings of different speed never look like a clock
	hammer = { pose = { RS = { 78, 0, 0 }, RE = { 62, 0, 0 }, LS = { 40, 8, 0 }, LE = { 34, 0, 0 }, W = { -10, 0, 0 }, N = { -14, 0, 0 } },
		swing = { RS = { 34, 0, 0, 0.75, 0 }, RE = { 26, 0, 0, 0.75, 0.08 }, W = { 6, 0, 0, 0.75, 0.5 } } },
	sweep = { pose = { RS = { 44, -12, 0 }, RE = { 48, 0, 0 }, LS = { 36, 14, 0 }, LE = { 30, 0, 0 }, W = { -10, 0, 0 } },
		swing = { W = { 0, 12, 0, 0.5, 0 }, RS = { 6, 8, 0, 0.5, 0 }, LS = { 6, 8, 0, 0.5, 0 } } },
	-- on one knee, a coin pushed into the road with the thumb, and a moment more
	press = { pose = { LH = { 90, 0, 8 }, LK = { -90, 0, 0 }, RH = { 2, 0, 0 }, RK = { -88, 0, 0 }, W = { -22, 0, 0 }, N = { -14, 0, 0 },
		RS = { 48, -12, 0 }, RE = { 30, 0, 0 }, LS = { 26, 6, 0 }, LE = { 34, 0, 0 } }, swing = { RS = { 7, 0, 0, 0.3, 0 }, W = { 4, 0, 0, 0.3, 0.1 } }, kneel = true },
	pray = { pose = { RS = { 44, -30, 0 }, RE = { 68, 0, 0 }, LS = { 44, 30, 0 }, LE = { 68, 0, 0 }, N = { -22, 0, 0 } },
		swing = { N = { 3, 0, 0, 0.12, 0 } } },
	sit = { pose = sitting({ RS = { 28, -6, 0 }, RE = { 26, 0, 0 }, LS = { 28, 6, 0 }, LE = { 26, 0, 0 } }), swing = { N = { 2, 12, 0, 0.09, 0 } }, sit = true },
	-- down on the verge, arms on the knees
	sit_ground = { pose = { RH = { 112, 0, 8 }, LH = { 104, 0, -8 }, RK = { -78, 0, 0 }, LK = { -66, 0, 0 }, W = { -12, 0, 0 }, N = { -14, 0, 0 },
		RS = { 62, -6, 0 }, RE = { 22, 0, 0 }, LS = { 58, 6, 0 }, LE = { 24, 0, 0 } }, swing = { N = { 3, 7, 0, 0.06, 0 } }, ground = true },
	-- a cup to the mouth, slowly, and down again
	drink = { pose = sitting({ RS = { 42, -10, 0 }, RE = { 66, 0, 0 }, LS = { 26, 6, 0 }, LE = { 30, 0, 0 } }),
		swing = { RS = { 22, 0, 0, 0.07, 0 }, RE = { 34, 0, 0, 0.07, 0 }, N = { 6, 5, 0, 0.07, 0 } }, sit = true },
}

-- A passer-by greeted: the right hand goes up once (LoreClient fades it in and out over whatever else is going on).
acts.greet = { pose = { RS = { 128, 0, 16 }, RE = { 34, 0, 0 } }, swing = { RE = { 14, 0, 8, 1.6, 0 } } }

return acts
