--!strict
-- Purpose: the things townsfolk hold while they work, eat or carry: which model, on which body part, and how it sits there.
-- Dependencies: none (pure data). The models are MeshParts in ReplicatedStorage.LifePropModels, named as `model`; one that is not
--   in the place leaves the hand empty. Their middle hangs `at` studs (x right, y up, z back) from the middle of the body part.
-- partner = its middle hangs `middle` studs from `at`, and it lies in line with the same place on the one who carries it with them.
-- sway = it hangs there: degrees it swings forward and back with every step, and sideways with every second one.
-- roll = a round thing on the ground in front of them, its axis from left to right: the radius; it turns with their steps.
-- Public API: LifeProps[name] = { model? | box = { size = { x, y, z }, color, glow }, part, at, turn (degrees x, y, z), partner?, middle?, sway?, roll? }.

export type Prop = { model: string?, box: { size: { number }, color: string, glow: boolean }?, part: string, at: { number }, turn: { number }, partner: boolean?, middle: { number }?, sway: { number }?, roll: number? }

local props: { [string]: Prop } = {
	rake = { model = "PropRake", part = "LeftHand", at = { 0, -0.1, 0.06 }, turn = { 148, 0, 0 } }, -- modelled standing on its handle: head down
	broom = { model = "PropBroom", part = "RightHand", at = { 0, -0.45, 0.58 }, turn = { -57, 0, 0 } },
	book = { model = "PropReading", part = "UpperTorso", at = { 0, -0.1, -1.4 }, turn = { 24, 0, 0 } },
	hammer = { model = "PropHammer", part = "RightHand", at = { 0, -0.6, -0.29 }, turn = { 30, 0, 0 } },
	mallet = { model = "PropMallet", part = "RightHand", at = { 0, 0.1, -0.36 }, turn = { 90, 0, 0 } }, -- through the fist: the head stands up when the forearm lies level
	-- the bar on the anvil (its top 2.5 studs up, its middle 2 studs from the smith's spot): it lies in front of the smith, so it hangs on his middle and not on the arm that strikes it
	iron = { box = { size = { 0.9, 0.14, 0.2 }, color = "ff8a2e", glow = true }, part = "HumanoidRootPart", at = { 0.25, 0.16, -1.85 }, turn = { 0, 12, 0 } },
	bowl = { model = "PropBowl", part = "RightHand", at = { 0, -0.3, -0.25 }, turn = { -100, 0, 0 } },
	trowel = { model = "PropTrowel", part = "RightHand", at = { 0, -0.25, -0.05 }, turn = { 50, 0, 0 } },
	coin = { model = "PropCoin", part = "RightHand", at = { 0, -0.24, 0 }, turn = { 0, 0, 0 } },
	pail = { model = "PropPail", part = "LeftHand", at = { 0, -0.72, 0 }, turn = { 0, 0, 0 } },
	-- two hands hold these: on the chest, so they stay level while the arms move
	basket = { model = "PropShopping", part = "UpperTorso", at = { 0, -0.15, -1.45 }, turn = { 0, 0, 0 } },
	grapes = { model = "PropGrapes", part = "UpperTorso", at = { 0, -0.2, -1.45 }, turn = { 0, 0, 0 } },
	catch = { model = "PropCatch", part = "UpperTorso", at = { 0, -0.2, -1.45 }, turn = { 0, 0, 0 } },
	pole = { model = "PropPole", part = "UpperTorso", at = { 0.98, 0.9, 0 }, turn = { 0, 0, 0 }, partner = true, middle = { 0, 0, 2.33 } }, -- on the right shoulder
	tub = { model = "PropTub", part = "UpperTorso", at = { 0.98, 0.9, 0 }, turn = { 0, 0, 0 }, partner = true, middle = { 0, -1.3, 3.2 }, sway = { 5, 3 } }, -- the fish, hung in the middle of the pole
	barrel = { model = "PropBarrel", part = "HumanoidRootPart", at = { 0, 0, -2.3 }, turn = { 0, 0, 0 }, roll = 0.98 },
}

return props
