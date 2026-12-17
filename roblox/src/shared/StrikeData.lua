--!strict
-- Purpose: every number and colour of the strike effects (sword wind, blood, cracks in walls and floors), read by StrikeFX.
-- Dependencies: ElysiumTheme (colours, through the world tone).
-- Public: the config table: Range, Wind, Blood, Crack, Debris.

local Theme = require((script.Parent :: Instance):WaitForChild("ElysiumTheme")) :: any

local StrikeData = {
	-- nothing is drawn for a strike further than this from the camera
	Range = 140,

	-- Sword wind: the blade's swing leaves a pale crescent of moving air that flies on and thins out.
	-- Taken from the swing trail the combat client already shows during a strike's active frames (its tip
	-- and base are sampled every frame), so it follows the real arc of every weapon and move.
	-- Strength runs from 0 (a quick light) to 1 (a heavy, skill or finisher), read from the trail's Lifetime
	-- between Life[1] and Life[2] (AnimConfig.Trail: light 0.11 ... skill 0.26).
	Wind = {
		Life = { 0.11, 0.26 },
		Points = 9, -- the arc is drawn with this many points (8 segments)
		MinArc = 1.2, -- studs the tip must travel for a crescent at all
		Width = { 0.35, 0.95 }, -- widest part of the crescent, light to heavy (studs)
		Thick = 0.06,
		Travel = { 3, 9 }, -- studs it flies on along the swing's facing, light to heavy
		Grow = { 1.15, 1.6 }, -- how much it spreads while flying
		Seconds = { 0.28, 0.5 }, -- how long it lasts
		Alpha = { 0.55, 0.3 }, -- starting transparency, light to heavy
		Color = Theme.Color.Ink,
		Material = Enum.Material.ForceField,
		Thrust = 0.55, -- a path whose chord is this share of its length or more is a thrust: a straight gust instead
		Grass = { 0.5, 1 }, -- strength of the grass laid flat along the wind's path
		Max = { [0] = 1, 3, 6, 10 }, -- live crescents by quality level
		-- level 0 (gameplay-critical hit marker only): one flat card, for heavies and finishers alone
		Level0MinStrength = 0.6,
		-- a thin fog strand along the trailing edge: gone on dark ground, the silhouette on snow, sand and gold
		Rim = { Color = Theme.Color.Fog, Alpha = 0.55, Behind = 0.06, Width = 0.08 },
		Level0Material = Enum.Material.SmoothPlastic,
	},

	-- Blood from a hit on flesh: drops thrown along the blow that splash where they land and fade.
	Blood = {
		Drops = { light = 4, heavy = 8, skill = 8, finisher = 12, sprint = 6, air = 7, spell = 0, bump = 0 },
		Share = { [0] = 0, 0.4, 0.7, 1 }, -- of those, by quality level
		Speed = { 9, 18 }, -- studs/s along the blow
		Rise = { 3, 9 },
		Spread = 5, -- studs/s sideways scatter
		Gravity = 0.55, -- share of workspace.Gravity (drops are a little floaty, so they read)
		Size = { 0.1, 0.22 },
		Color = Theme.Color.Blood,
		Splat = { Size = { 0.45, 1.2 }, Thick = 0.03, Darken = 0.75, Stay = 16, Fade = 4 },
		MaxDrops = 60,
		MaxSplats = { [0] = 6, 16, 28, 40 },
		Level0Splat = true, -- level 0: no drops, one splat under the hit
		DropLife = 1.6, -- a drop that never lands is gone after this
	},

	-- Cracks: a body thrown into a wall or slammed to the floor breaks the surface it hits.
	Crack = {
		Reactions = { knockdown = true, stagger = true }, -- hit reactions that can throw a body hard enough
		Watch = 0.45, -- seconds after the hit a thrown body is followed for a wall
		Reach = 2.4, -- studs ahead of the body's centre a wall must be
		FloorAfter = 0.3, -- a knockdown cracks the floor this long after the hit
		Rays = { 6, 9 },
		Length = { 1.4, 3.2 }, -- studs per crack ray
		Bends = 3, -- segments per ray
		Width = { 0.07, 0.15 },
		Thick = 0.04,
		Lift = 0.02, -- studs off the surface
		Darken = 0.3, -- crack colour: the surface's own, this bright
		Dent = 0.9, -- diameter of the dark centre (studs)
		Stay = 14,
		Fade = 3,
		Max = { [0] = 2, 3, 6, 10 }, -- level 0 keeps the crack itself (it marks a knockdown); no chips or dust there
		Fallback = Theme.Color.Fog, -- surface colour when the hit part gives none
		Draw = 0.08, -- seconds the crack takes to run out from the centre (no pop-in)
		NeverTag = "NoCrack",
	},

	-- Chips knocked out of a cracked surface, and a puff of its dust.
	Debris = {
		Count = { [0] = 0, 3, 5, 8 },
		Size = { 0.15, 0.4 },
		Speed = { 8, 16 },
		Life = 1.1,
		Dust = { Count = 3, Size = { 1.2, 2.6 }, Life = 0.6, Alpha = 0.45, Color = Theme.Color.Fog, TowardFog = 0.3 }, -- dust = the surface colour lightened toward fog
	},
}

return StrikeData
