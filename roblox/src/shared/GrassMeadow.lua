--!native
--!optimize 2
-- GrassMeadow: how the meadow looks at any spot: colour, height, how wild or kept it is, which weeds grow there.
-- Put this ModuleScript in ReplicatedStorage, named "GrassMeadow". Client only, owner: grass thread.
-- Used by GrassSystem and GrassRings; needs GrassMeadowMeshes (sizes of the meshes) and GrassBiomes (which land is where).
--
-- Public API
--   Meadow.spot(x, y, z, groundKind) -> s    s.color, s.height, s.tall 0..1, s.wild 0..1, s.kept 0..1, s.density, s.shade,
--                                            s.lawn, s.thin, s.bare, s.straw 0..1, s.slim (width factor). One table, reused: read it before the next call.
--   Meadow.plants(cx, cz) -> list            the weeds and tall stands of a 16-stud tile, before the ground is asked:
--                                            { x, z, kind, size, turn, roll }. The same list every time.
--   Meadow.plantColor(kind, spot, roll), Meadow.lit(color)
--   Meadow.setLook(on) -> changed           the mist look: every colour drawn towards one deep olive green, as that look paints the ground
--   Meadow.patch(x, z, bareShare, dryShare) -> bare, straw, tussock   the patchwork of open country
--   Meadow.setMap({ at = function(x, z) -> kind, strength })  a drawn map of patches; ReplicatedStorage.MeadowMap is read by itself
--   Meadow.mesh[name], Meadow.windYaw()      mesh data; the turn that makes a mesh lean downwind
-- Look offline: roblox/tools/grass/meadow_preview.js (keep the rules in step).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))
local Biomes = require(ReplicatedStorage:WaitForChild("GrassBiomes"))
local MESH = require(ReplicatedStorage:WaitForChild("GrassMeadowMeshes"))

local Meadow = { mesh = MESH }

local rgb = Color3.fromRGB
local noise, clamp, floor = math.noise, math.clamp, math.floor

local CFG = {
	Tile = 16, -- studs per side of a tile of plants (the same as GrassSystem's chunks)
	Lit = 1.35, -- parts are set this much brighter: the meshes darken their own roots (measured in Studio, Dec 24)
	Grey = -0.08, -- and this far away from grey (until Dec 31 -0.35: straw turned orange and green lime in the mist look)
	Lawn = 1.8, -- the same for a mown lawn, over the ground's colour
	Night = 0.5, -- by night every blade is this share brighter
	Bare = 0.45, -- ground thicker than this never shows bare holes, only shorter grass
	WeedTries = 36, StandTries = 16, -- candidates per tile
	Wind = Vector3.new(1, 0, 0.35), -- the prevailing wind, until WindField says otherwise
	Shade = 0.7, -- under trees the grass is this share brighter, or the look's deep shadow swallows it (black in the playtest)
	ShadeThin = 0.5, -- share of the grass that is missing there: fern and leaf litter take its place
	WeedScale = 1.12, -- weeds in wild places are this much larger
}
Meadow.CFG = CFG
-- the plants of GrassGround; FLAT = they lie on the water, wind and feet do not move them
local USED = { Trodden1 = true, Trodden2 = true, Joint = true, Wallweed = true, Reed = true,
	ReedFar = true, Cattail = true, Sedge = true, Lily = true }
Meadow.FLAT = { Lily = true, Ivy = true, IvyFar = true, PaleCaps = true, WoodMoss = true, WoodDrift = true }
-- the plants of GrassWoodFloor: everything else works without them
local FLOOR = { LaceFern = true, LaceFernFar = true, PaleCaps = true, Bilberry = true, BilberryFar = true, Ivy = true,
	IvyFar = true, Shoots = true, ShootsFar = true, WoodBell = true, WoodBellFar = true, WoodMoss = true, WoodDrift = true }

-- Colours per grass set of GrassBiomes: deep, fresh, dry, seed heads, shade. tall = height factor, stands = how many
-- patches of tall seed grass, weeds = how many weeds.
local LANDS = {
	Meadow = { rgb(62, 88, 48), rgb(98, 122, 62), rgb(130, 126, 74), rgb(166, 150, 104), rgb(50, 82, 62), tall = 1, stands = 1, weeds = 1 },
	Lush = { rgb(60, 92, 50), rgb(98, 126, 66), rgb(118, 130, 74), rgb(172, 164, 104), rgb(48, 86, 58), tall = 1.15, stands = 0.7, weeds = 1 },
	Causse = { rgb(102, 102, 64), rgb(134, 124, 82), rgb(154, 134, 92), rgb(176, 154, 112), rgb(88, 94, 64), tall = 0.85, stands = 1.8, weeds = 0.7 },
	Coast = { rgb(58, 88, 68), rgb(86, 116, 82), rgb(112, 124, 90), rgb(150, 150, 112), rgb(50, 80, 66), tall = 0.62, stands = 0.15, weeds = 0.5 },
	Heath = { rgb(84, 88, 58), rgb(112, 104, 72), rgb(130, 92, 116), rgb(150, 108, 138), rgb(70, 80, 62), tall = 0.7, stands = 0.5, weeds = 0.6 },
	Marsh = { rgb(44, 74, 56), rgb(74, 100, 66), rgb(94, 108, 66), rgb(134, 122, 82), rgb(40, 68, 58), tall = 1.35, stands = 1.3, weeds = 0.7 },
	Ash = { rgb(112, 108, 94), rgb(132, 126, 108), rgb(146, 138, 120), rgb(164, 154, 134), rgb(100, 98, 88), tall = 0.7, stands = 0.3, weeds = 0.1 },
	Upland = { rgb(84, 98, 56), rgb(116, 122, 70), rgb(142, 132, 82), rgb(168, 152, 106), rgb(72, 92, 62), tall = 0.82, stands = 1.1, weeds = 0.6 },
	Alpine = { rgb(70, 92, 58), rgb(98, 116, 72), rgb(122, 124, 80), rgb(154, 146, 106), rgb(60, 86, 62), tall = 0.5, stands = 0.1, weeds = 0.3 },
	Forest = { rgb(62, 78, 24), rgb(90, 102, 28), rgb(116, 106, 38), rgb(144, 118, 60), rgb(54, 72, 26), tall = 0.58, stands = 0.06, weeds = 1.5 },
	Bank = { rgb(54, 86, 50), rgb(88, 118, 62), rgb(112, 122, 70), rgb(156, 146, 98), rgb(46, 80, 58), tall = 1.2, stands = 1.2, weeds = 0.8 },
	Dune = { rgb(128, 124, 88), rgb(150, 144, 104), rgb(168, 158, 118), rgb(182, 170, 132), rgb(118, 116, 88), tall = 0.9, stands = 0, weeds = 0 },
}
Meadow.LANDS = LANDS

-- Places with their own care (studs: middle and radius, the last third of it fading out, or half sizes hx, hz of a walled place). wild 0 = mown lawn,
-- 0.5 = ordinary meadow, 1 = nobody has cut it for years. tall = height factor; dry, fresh = towards those colours;
-- thin = share of the grass that is missing (trampled ground).
local PLACES = {
	-- where people live: short inside and in a band round the walls (hx, hz = half the size of the place in studs;
	-- middles and sizes measured by the map thread, Dec 24)
	{ x = -6214, z = 1631, hx = 789, hz = 628, wild = 0.12, name = "Vessina" },
	{ x = -3919, z = -1299, hx = 600, hz = 788, wild = 0.12, name = "Auramvale" },
	{ x = -5230, z = -6915, hx = 631, hz = 660, wild = 0.14, name = "Astorre" },
	{ x = -2634, z = 4925, hx = 926, hz = 926, wild = 0.12, name = "Lumengard" },
	{ x = 4028, z = -3477, hx = 529, hz = 609, wild = 0.14, name = "Siren's End" },
	{ x = 1557, z = 6439, hx = 613, hz = 617, wild = 0.14, name = "Arrendell" },
	{ x = -17223, z = -4866, hx = 564, hz = 564, wild = 0.16, name = "StormWall" },
	{ x = 11954, z = 8022, hx = 664, hz = 664, wild = 0.16, name = "Kairos" },
	{ x = -6831, z = 4786, r = 330, wild = 0.2, name = "Hearthholm" },
	{ x = -6566, z = -3067, r = 300, wild = 0.22, name = "Brewham" },
	{ x = -433, z = -324, r = 160, wild = 0.25, name = "Riverside Hamlet" },
	{ x = 1534, z = -2742, r = 160, wild = 0.25, name = "East Orchard Hamlet" },
	{ x = -2233, z = 1164, r = 150, wild = 0.2, name = "Orchard Watchfort" },
	-- trodden ground
	{ x = -4252, z = -3896, r = 60, wild = 0.2, tall = 0.8, thin = 0.2, name = "waystation" },
	{ x = -3910, z = 281, r = 60, wild = 0.2, tall = 0.8, thin = 0.2, name = "waystation" },
	{ x = -3140, z = 2584, r = 60, wild = 0.2, tall = 0.8, thin = 0.2, name = "waystation" },
	{ x = -7762, z = -4339, r = 165, wild = 0.22, tall = 0.8, thin = 0.3, name = "timber camp" },
	-- ruins the land has taken back
	{ x = -6899, z = -999, r = 90, wild = 1, tall = 1.2, name = "round ruin west of Emerald Cave" },
	{ x = -7172, z = -1174, r = 130, wild = 1, tall = 1.2, name = "the ruin beside it" },
	{ x = 2424, z = 2105, r = 70, wild = 0.95, tall = 1.15, name = "broken end of the elven way" },
	{ x = -6158, z = -2760, r = 40, wild = 0.95, tall = 1.1, name = "leaning stones with old weapons" },
	-- the six woods and the harvest field (map thread, woods-ground-for-grass-v1.md)
	{ x = -2989, z = 3002, r = 200, wild = 0.45, tall = 0.62, name = "golden road under the oaks" },
	{ x = -3478, z = 1575, r = 150, wild = 0.9, tall = 1.2, dry = 0.8, name = "harvest field" },
	{ x = -2600, z = -1560, r = 110, wild = 0.45, tall = 0.55, thin = 0.4, name = "charcoal burners" },
	{ x = -7745, z = -1420, r = 130, wild = 0.45, tall = 0.72, fresh = 0.4, name = "the old war" },
	{ x = -575, z = 3780, r = 230, wild = 0.4, tall = 0.6, fresh = 0.75, name = "the elves" },
	{ x = -950, z = -5550, r = 210, wild = 0.6, tall = 0.7, dry = 0.7, thin = 0.3, name = "round the hollow" },
	{ x = -950, z = -5550, r = 90, wild = 0.6, tall = 0.95, fresh = 0.8, name = "the hollow" },
	{ x = -8176, z = 3700, r = 190, wild = 0.95, tall = 1.25, dry = 0.75, name = "the wild vines" },
	{ x = -8131, z = 3608, r = 45, wild = 1, tall = 1.3, dry = 0.5, name = "summer house in the vines" },
}
Meadow.PLACES = PLACES
-- Where grass is really kept short: cells of 16 studs beside houses and walls, read from the map itself by
-- tools/grass/offline/bake_kept.py (run it again when a town is rebuilt). Until Jan 2 the whole box round a town was lawn, with the
-- fields outside its walls. x, z = the corner, n = cells along z, runs = lengths of wild, kept, wild, ... cells.
local KEPT = {
	["Vessina"] = { x = -7054, z = 951, n = 85, runs = "42,3,82,3,81,5,80,5,81,4,75,12,68,20,61,28,55,31,51,36,47,40,44,42,41,46,38,48,36,51,34,52,32,54,30,47,2,8,28,45,4,9,26,46,3,11,24,49,1,11,24,63,22,64,21,65,19,40,1,27,17,39,2,28,16,70,14,71,14,71,14,37,1,33,14,36,1,33,15,36,1,33,15,35,1,34,14,35,2,34,14,35,1,35,14,71,14,33,2,36,14,33,2,36,14,33,2,37,13,32,3,37,13,32,2,38,13,31,3,38,12,73,12,73,12,73,12,31,1,41,12,31,1,42,11,30,2,42,11,30,2,42,8,33,1,42,9,79,6,79,6,79,6,2,1,29,2,47,7,29,1,48,7,78,7,63,3,12,7,63,9,3,10,29,1,32,5,11,7,28,2,33,3,12,7,28,2,34,2,12,7,28,2,34,2,12,7,28,2,33,3,12,7,28,2,33,3,12,7,28,2,33,4,11,7,63,4,11,7,63,3,12,7,27,2,34,3,12,7,27,2,34,3,12,8,26,2,35,1,13,8,26,2,35,1,13,9,25,2,34,2,13,10,24,1,34,2,14,10,24,1,34,2,14,11,23,1,33,3,14,11,23,1,32,1,17,11,23,1,50,12,22,1,50,12,73,13,72,13,19,2,38,3,10,13,19,2,35,6,10,14,6,1,11,1,34,8,10,15,5,1,11,1,35,7,10,16,16,1,36,7,9,16,16,1,36,7,9,17,15,1,35,8,9,17,13,2,35,9,9,18,12,2,36,8,9,19,11,1,37,7,10,18,11,2,38,6,10,18,12,1,39,5,10,19,54,2,10,21,2,1,49,2,10,27,46,2,10,28,45,2,10,29,44,3,9,31,54,36,49,41,9,1,34,43,5,6,31,43,5,10,24,47,4,15,14,76,4,98" },
	["Auramvale"] = { x = -4567, z = -2139, n = 105, runs = "0,4,1,13,8,6,2,16,1,19,6,47,8,6,2,16,1,19,5,46,10,6,2,36,5,14,1,31,10,4,4,36,5,46,2,4,4,6,2,36,5,47,1,4,4,6,2,36,5,18,6,23,1,4,4,67,5,24,1,3,5,67,5,24,1,4,4,3,3,61,5,24,1,4,4,3,3,61,5,24,1,4,4,6,1,36,2,22,6,24,1,3,4,43,2,22,5,25,8,43,2,22,5,25,8,43,2,22,5,30,4,42,6,18,5,30,4,42,2,22,5,70,2,28,5,70,2,28,5,70,1,29,5,70,1,29,5,103,2,103,2,79,4,20,2,79,4,15,1,3,3,37,1,41,4,21,1,37,9,33,4,21,1,37,9,33,4,21,1,37,9,34,4,57,10,34,4,57,10,34,4,57,10,34,4,57,10,34,4,57,10,95,10,95,10,95,10,95,10,95,10,71,2,2,1,3,1,11,1,3,10,59,5,27,1,7,11,49,1,4,5,57,1,37,10,63,4,28,10,84,9,3,9,85,4,12,6,100,3,102,2,103,2,78,1,23,3,76,3,54,1,47,3,40,2,12,1,47,3,41,1,60,3,14,8,80,3,14,8,80,3,14,8,80,3,14,7,81,2,15,7,81,2,13,9,31,4,46,2,13,1,37,8,44,2,12,2,36,11,42,2,4,1,6,3,35,13,41,2,6,8,34,15,5,4,31,2,6,8,33,16,6,3,39,8,32,18,47,8,4,3,25,18,36,1,10,8,4,3,25,19,35,1,10,15,25,19,35,1,10,7,5,3,25,19,35,1,10,7,33,18,36,5,6,7,33,18,37,4,6,8,25,3,5,16,39,3,6,8,34,15,53,3,34,14,55,2,36,11,56,2,37,9,57,10,30,6,59,1,4,5,95,1,4,4,7,2,87,1,4,4,7,2,1,3,83,1,4,4,7,2,72,4,11,1,4,4,6,4,5,2,19,1,44,4,11,9,6,3" },
	["Astorre"] = { x = -5910, z = -7627, n = 89, runs = "219,5,79,15,68,25,6,4,45,4,3,38,44,45,44,45,43,46,43,31,1,15,42,48,41,49,40,50,40,50,39,51,38,53,36,54,26,3,6,55,25,3,6,36,1,18,24,4,6,56,22,5,6,56,22,5,6,56,21,6,6,48,1,8,19,7,6,58,18,7,6,58,17,8,6,5,4,50,16,8,6,5,4,19,1,6,1,13,2,8,16,8,6,4,5,20,2,2,5,21,15,9,6,4,5,21,1,6,2,7,1,13,14,9,6,30,1,6,3,20,14,9,6,37,3,10,3,8,12,10,6,37,7,18,11,10,6,33,7,22,11,10,6,62,11,10,6,12,1,9,1,3,1,19,1,4,2,9,10,11,6,6,3,3,1,6,1,2,5,35,8,25,3,3,1,6,1,2,7,33,8,25,3,3,2,4,2,2,5,35,10,23,3,3,8,2,5,23,4,9,9,23,3,6,5,6,2,2,1,7,1,5,1,5,4,9,9,23,3,6,5,6,5,5,19,3,1,7,6,23,3,6,5,5,6,5,19,3,1,7,6,23,3,6,5,5,6,5,19,3,1,7,6,23,3,6,5,5,6,5,19,3,1,7,6,23,3,6,5,6,5,5,9,2,8,11,6,23,3,6,5,6,1,14,3,6,4,9,8,24,3,3,8,2,5,14,3,18,8,25,3,3,8,2,2,17,3,18,8,25,3,3,8,2,1,18,2,2,1,16,10,11,6,6,3,3,8,2,1,18,1,20,11,10,6,22,1,18,1,4,1,15,11,10,6,41,1,4,2,14,11,10,6,45,3,14,11,10,6,42,3,16,13,9,6,61,13,9,6,39,1,20,14,9,6,6,3,51,15,8,6,7,2,10,1,39,16,8,6,8,1,50,16,8,6,59,17,7,6,58,18,7,6,57,20,6,6,57,21,5,6,28,1,27,22,5,6,28,1,27,23,4,6,56,24,3,5,56,25,3,5,56,33,30,1,24,34,31,1,22,36,26,1,3,1,20,38,26,1,3,1,19,39,26,1,3,1,18,40,26,1,3,1,16,42,46,43,45,44,44,45,43,46,41,56,29,62,1,1,22,71,13,80,5,221" },
	["Lumengard"] = { x = -3610, z = 3949, n = 122, runs = "17,5,15,5,20,5,72,5,15,5,20,5,60,3,9,5,28,26,51,5,36,35,46,5,33,44,40,5,12,4,12,53,36,5,1,5,6,8,6,58,33,5,1,5,6,9,3,22,6,5,6,25,24,3,8,5,6,28,12,5,12,19,24,3,8,5,6,24,17,3,18,17,21,3,8,7,8,17,43,17,19,3,7,9,7,14,51,12,19,3,7,9,5,13,56,13,26,9,3,15,59,12,24,27,61,10,24,5,3,19,63,10,22,5,2,13,1,5,64,11,21,5,2,22,63,10,20,15,2,4,3,5,65,9,16,17,3,4,3,5,66,9,15,16,4,4,3,5,67,10,13,14,13,5,68,9,8,3,1,15,3,5,5,4,70,9,7,8,2,7,5,5,80,8,7,16,6,5,1,4,76,9,5,15,7,10,2,5,71,7,5,6,1,8,2,15,2,5,71,7,5,6,1,6,4,5,1,9,2,5,72,6,5,5,1,7,4,8,3,3,3,5,72,6,3,3,5,19,10,4,73,5,3,5,3,19,87,5,3,27,87,5,3,20,1,5,88,5,3,20,1,5,1,4,83,5,3,12,3,5,2,4,1,4,83,5,6,9,11,2,2,4,83,5,8,7,15,4,32,5,46,5,3,2,3,6,51,8,44,5,3,2,3,6,1,3,46,9,44,5,3,2,2,11,41,16,42,5,3,2,2,11,2,9,30,17,41,5,6,12,2,9,29,20,39,5,6,11,3,9,29,20,39,5,5,13,2,9,29,22,37,5,5,14,1,9,29,24,35,4,6,22,30,26,34,5,5,21,29,29,33,5,5,8,2,7,33,30,32,5,5,8,3,6,33,32,30,5,4,9,3,6,33,33,29,5,4,9,3,3,36,35,27,5,4,9,42,36,26,4,5,5,47,6,1,29,25,4,5,9,43,7,1,30,23,4,4,10,43,2,1,35,23,4,4,10,43,2,2,34,23,4,4,10,43,3,2,33,22,5,4,10,43,38,22,6,3,5,48,14,1,23,22,6,3,5,48,15,1,24,20,6,3,5,44,44,20,6,3,5,42,46,20,5,4,5,41,81,40,6,8,68,40,5,5,4,2,66,39,5,5,5,4,55,4,5,38,5,6,5,5,54,4,5,38,4,8,4,6,23,1,29,4,5,38,4,19,14,3,35,4,5,37,5,19,15,2,35,4,5,37,4,21,51,4,5,37,4,21,51,4,5,37,4,22,50,4,6,36,4,22,20,3,17,3,7,4,6,4,6,26,4,22,3,1,7,4,2,1,2,3,8,1,7,6,5,5,5,4,6,26,4,22,6,1,8,8,6,2,8,6,5,5,5,4,6,26,4,21,7,1,13,3,17,5,5,5,5,4,6,26,4,21,7,1,37,1,5,5,6,3,5,28,4,20,5,3,37,1,5,5,6,36,4,19,6,4,42,5,7,35,5,18,5,5,42,6,6,36,5,16,7,4,42,6,6,36,6,14,8,4,42,7,6,36,6,12,55,7,6,37,7,8,23,1,33,7,7,37,75,3,7,38,74,4,6,40,72,4,7,44,63,8,7,48,34,15,10,8,8,47,23,3,3,1,4,15,2,3,5,9,7,47,23,3,2,2,4,15,2,3,5,10,7,46,22,32,5,11,6,46,22,32,5,11,7,45,22,32,5,12,7,44,20,34,5,12,8,43,19,35,5,13,7,43,19,35,5,13,9,41,9,44,6,15,7,93,7,15,8,90,9,15,9,86,12,16,10,84,11,18,9,82,11,21,9,78,13,24,9,74,12,27,10,71,12,31,10,66,15,31,11,63,15,35,10,59,17,37,11,55,15,42,13,49,16,46,13,43,17,52,14,7,4,25,18,54,17,4,4,20,20,59,23,12,26,64,55,69,51,74,42,85,33,95,18,104,4,70" },
	["Siren's End"] = { x = 3444, z = -4141, n = 83, runs = "3196,2,80,4,79,4,79,4,79,4,75,13,58,10,1,14,2,9,47,36,45,40,43,40,44,39,43,40,35,55,28,55,13,392,1,1101,23,48,12,35,5,76,7,43" },
	["Arrendell"] = { x = 893, z = 5767, n = 84, runs = "800,3,81,5,78,7,67,6,3,8,7,4,55,7,1,11,6,6,42,4,6,32,41,43,40,30,1,13,40,29,8,7,40,10,5,1,1,9,10,8,40,9,8,11,4,13,40,12,2,15,2,13,39,40,1,7,36,40,2,8,32,6,2,19,3,12,2,8,32,6,2,11,2,5,6,9,3,8,31,5,2,12,3,4,8,19,31,21,1,3,9,19,28,28,9,19,28,29,6,6,1,15,26,12,2,16,3,25,26,10,4,4,2,31,3,5,25,9,5,4,1,32,3,5,25,9,5,36,5,8,22,7,6,29,4,3,5,9,22,5,6,30,4,3,6,8,23,3,7,29,5,3,5,9,13,3,7,3,7,29,5,3,5,9,11,11,1,3,7,29,5,3,5,9,10,16,7,29,5,3,3,11,10,16,7,32,2,16,11,16,7,50,11,16,5,49,15,10,2,3,4,9,2,35,1,3,17,3,7,3,3,10,2,34,1,4,27,5,1,10,2,34,1,4,25,7,1,10,2,41,22,19,1,42,22,62,22,43,1,18,22,49,4,9,22,18,1,29,5,9,23,28,2,17,5,8,24,28,3,16,4,8,27,9,3,14,3,16,4,5,30,9,4,10,6,16,3,5,31,11,3,31,3,5,32,10,3,30,3,5,37,8,1,31,1,6,38,17,5,23,41,14,7,9,3,9,42,13,11,6,4,9,43,12,10,4,6,9,43,12,10,3,6,10,43,14,7,20,43,15,6,20,43,40,45,30,56,25,63,21,63,8,1,12,64,20,64,4,3,12,72,6,78,6,78,6,77,9,75,9,75,8,78,5,79,5,79,4,207" },
	["StormWall"] = { x = -17839, z = -5482, n = 77, runs = "511,4,51,3,17,9,48,3,17,11,47,2,16,13,46,3,15,3,4,7,45,3,15,2,6,7,45,2,14,3,7,7,44,19,8,7,43,19,10,6,40,10,3,10,9,6,37,8,11,8,7,7,35,5,1,3,11,3,1,6,6,7,22,1,9,5,4,2,11,2,4,5,5,8,20,4,4,6,6,3,9,3,5,5,4,9,20,6,1,5,1,5,1,6,1,4,1,5,3,5,4,9,20,37,2,3,6,9,20,43,5,3,2,5,19,58,19,59,14,3,1,59,13,64,11,48,1,17,11,48,1,18,10,67,10,35,1,31,10,35,2,30,9,69,8,69,7,62,1,8,6,71,3,86,1,13,1,20,1,41,2,46,1,28,1,22,2,75,2,42,4,29,2,40,7,28,3,9,1,28,8,28,3,9,1,8,1,19,8,28,2,19,1,19,9,28,1,38,10,29,1,37,10,67,10,67,11,65,12,38,1,26,12,28,1,35,13,64,14,63,14,63,14,62,16,24,1,36,16,61,17,59,19,57,21,54,24,53,25,51,27,49,29,47,31,45,33,43,35,41,37,39,41,33,47,27,53,21,60,13,68,5,267" },
	["Kairos"] = { x = 11242, z = 7310, n = 89, runs = "307,9,75,19,65,29,57,35,52,39,48,42,46,45,42,48,40,51,37,53,34,57,31,59,29,61,27,63,26,63,25,65,23,67,21,68,21,69,19,71,17,72,17,73,15,75,14,75,13,77,12,77,12,8,1,68,11,78,11,78,11,79,10,79,10,79,9,81,8,81,8,38,1,42,8,38,1,3,1,38,8,20,1,17,5,11,1,26,7,7,1,31,5,39,6,7,4,5,1,22,5,27,1,11,3,10,1,8,1,78,1,9,1,88,1,58,1,89,1,83,1,4,1,9,3,39,5,27,1,3,2,6,6,21,1,17,5,39,7,38,5,38,8,38,1,3,1,38,8,38,1,3,1,38,8,38,1,42,8,81,9,79,10,10,1,15,1,52,10,8,2,69,10,78,11,78,12,77,12,77,12,77,13,75,14,75,15,66,1,6,17,71,18,71,19,69,21,67,22,66,24,65,25,63,26,62,28,61,29,59,31,56,35,53,37,50,41,47,43,45,46,41,49,39,52,35,58,27,66,19,77,5,309" },
	["Hearthholm"] = { x = -7215, z = 4402, n = 48, runs = "29,5,43,6,40,9,39,9,36,12,35,14,34,15,33,15,30,19,29,20,29,21,27,21,22,27,21,27,20,12,2,14,18,13,4,14,15,15,5,15,13,13,3,3,2,14,13,20,1,16,14,17,1,16,10,3,1,34,8,8,1,31,8,6,3,4,5,19,11,7,2,6,2,15,1,6,11,5,2,30,11,37,11,21,1,14,12,37,12,7,1,29,11,6,3,23,2,3,11,6,4,22,2,3,12,5,1,26,1,3,13,4,1,21,1,4,1,3,14,23,4,3,3,1,15,28,4,1,15,5,1,22,4,1,16,26,23,24,25,11,1,7,30,8,4,6,24,5,5,2,4,6,26,7,3,12,25,8,3,12,25,8,3,11,26,8,3,8,30,5,6,7,30,5,78" },
	["Brewham"] = { x = -6918, z = -3419, n = 44, runs = "94,4,39,6,6,3,18,2,7,8,1,4,1,4,16,4,6,8,1,4,1,4,1,3,10,6,7,7,1,5,1,3,1,3,9,8,6,18,1,2,9,8,7,20,10,7,11,16,6,3,1,6,10,18,6,3,2,3,11,19,6,3,16,15,29,4,1,11,28,4,2,10,5,3,20,16,4,5,20,15,4,5,3,3,16,12,6,5,1,6,15,3,1,7,7,11,20,6,7,11,15,4,1,7,6,11,15,12,5,9,18,13,3,8,15,3,5,4,1,11,1,3,16,3,5,4,1,11,2,4,14,3,5,4,2,11,1,4,22,17,1,4,23,17,1,5,24,22,22,22,23,21,23,16,2,3,11,1,3,3,6,15,14,4,2,3,7,15,12,6,1,2,8,4,1,10,1,2,7,8,11,4,1,14,6,9,8,6,2,14,6,7,9,22,7,5,11,2,3,16,7,3,18,8,1,7,29,2,6,6,39,3,95" },
	["Riverside Hamlet"] = { x = -641, z = -532, n = 26, runs = "89,6,20,6,18,8,16,10,13,9,1,6,9,18,9,17,10,16,9,17,9,7,1,9,9,7,1,2,1,6,9,8,2,7,10,16,10,15,12,14,12,14,13,12,16,8,31,4,22,4,22,4,22,4,23,3" },
	["East Orchard Hamlet"] = { x = 1326, z = -2950, n = 26, runs = "88,3,1,2,20,6,19,9,14,13,13,14,11,15,11,16,10,16,9,17,9,7,1,9,9,17,9,17,10,16,10,16,10,15,12,13,14,12,15,9,17,6,22,4,22,4,64" },
	["Orchard Watchfort"] = { x = -2433, z = 964, n = 25, runs = "130,2,1,1,3,2,5,2,8,18,7,18,8,17,8,12,2,3,8,3,1,8,2,3,8,3,1,8,2,3,8,3,1,7,3,3,8,3,3,5,3,3,8,3,3,5,3,3,8,3,3,5,3,3,8,3,3,5,3,3,8,3,11,3,8,3,11,3,8,3,11,3,7,18,7,18,8,17,53" },
}
for name, a in KEPT do
	local at, on = 0, false
	a.cells = {}
	for run in string.gmatch(a.runs, "%d+") do
		local len = tonumber(run)
		if on then
			for i = at, at + len - 1 do a.cells[i] = true end
		end
		at, on = at + len, not on
	end
	a.last = at // a.n - 1
end
for _, p in PLACES do p.map = KEPT[p.name] end
-- 0 open country .. 1 beside houses, with a soft ragged edge
local function keptAt(a, x, z)
	local u, v = (x - a.x) / 16 - 0.5 + 0.9 * noise(x / 21, z / 21, 5.5), (z - a.z) / 16 - 0.5 + 0.9 * noise(x / 21, z / 21, 8.5)
	local i, j = floor(u), floor(v)
	if i < 0 or j < 0 or i >= a.last or j >= a.n - 1 then return 0 end
	local fu, fv, c, k = u - i, v - j, a.cells, i * a.n + j
	local low = (if c[k] then 1 - fv else 0) + (if c[k + 1] then fv else 0)
	local high = (if c[k + a.n] then 1 - fv else 0) + (if c[k + a.n + 1] then fv else 0)
	local s = clamp((low + (high - low) * fu - 0.25) / 0.5, 0, 1)
	return s * s * (3 - 2 * s)
end

local function ss(a, b, v)
	local q = clamp((v - a) / (b - a), 0, 1)
	return q * q * (3 - 2 * q)
end
local function fbm(x, z, s)
	return noise(x, z, s) + 0.5 * noise(x * 2.1, z * 2.1, s + 3.3) + 0.25 * noise(x * 4.3, z * 4.3, s + 7.7)
end
Meadow.fbm = fbm

-- Palettes after the world tone, as plain numbers: palette[set index] = { r, g, b of the five colours, one after another }
local palette, landOf = nil, nil
local function prepare()
	palette, landOf = {}, {}
	for i, name in Biomes.ORDER do
		local land = LANDS[name] or LANDS.Meadow
		local flat = {}
		for k = 1, 5 do
			local c = Theme.worldTone(land[k])
			flat[k * 3 - 2], flat[k * 3 - 1], flat[k * 3] = c.R, c.G, c.B
		end
		palette[i], landOf[i] = flat, land
	end
end

-- Roads and paths: the grass gathers beside them in steps, bare earth, short grass, tall grass, then weeds and fern.
-- addWay says whether the piece was new. Every piece is a rectangle { x, z, wx, wz (its long way), long, half (half its length and width), reach }.
local WAY = 32
local ways, wayKeys = {}, {}
function Meadow.addWay(x, z, wx, wz, long, half, reach)
	local key = math.round(x * 2) .. " " .. math.round(z * 2)
	if wayKeys[key] then return false end -- streaming brings the same piece again
	wayKeys[key] = true
	local q = { x = x, z = z, wx = wx, wz = wz, long = long, half = half, reach = reach }
	local ex = math.abs(wx) * long + math.abs(wz) * half + reach * 2
	local ez = math.abs(wz) * long + math.abs(wx) * half + reach * 2
	for i = (x - ex) // WAY, (x + ex) // WAY do
		for j = (z - ez) // WAY, (z + ez) // WAY do
			local k = i * 65536 + j
			local list = ways[k]
			if not list then list = {} ways[k] = list end
			table.insert(list, q)
		end
	end
	return true
end
-- 0 at the edge of a road or on it, 1 where its influence ends (12 studs from a road, 4 from a path), never a straight line.
-- Second: how much open sky a road lets into a wood here (0..1), so its edge is meadow and not forest floor.
function Meadow.way(x, z)
	local list = ways[x // WAY * 65536 + z // WAY]
	if not list then return 1, 0 end
	local best, road = 2, 2
	for _, q in list do
		local dx, dz = x - q.x, z - q.z
		local u = math.max(math.abs(dx * q.wx + dz * q.wz) - q.long, 0)
		local v = math.max(math.abs(dx * q.wz - dz * q.wx) - q.half, 0)
		local r = math.sqrt(u * u + v * v) / q.reach
		if r < best then best = r end
		if q.reach > 8 and r < road then road = r end
	end
	local light = 1 - ss(0.9, 2, road)
	if best >= 1.4 then return 1, light end
	return clamp(best + 0.34 * noise(x / 6.5, z / 6.5, 31.7) + 0.12 * noise(x / 2.1, z / 2.1, 37.3), 0, 1), light
end
function Meadow.clearWays() ways, wayKeys = {}, {} end

-- The care of a spot: wild, height factor, dry, fresh, thin.
local cache = { x = nil, z = nil, wild = 0.5, tall = 1, dry = 0, fresh = 0, thin = 0 }
local function care(x, z)
	if cache.x == x and cache.z == z then return cache end
	local wild = clamp(0.5 + 0.55 * fbm(x / 95, z / 95, 61.3), 0.25, 0.85)
	-- a few stretches of country that nobody has touched
	wild += (0.97 - wild) * ss(0.3, 0.5, fbm(x / 420, z / 420, 17.9))
	local tall, dry, fresh, thin = 1, 0, 0, 0
	for _, p in PLACES do
		local dx, dz = math.abs(x - p.x), math.abs(z - p.z)
		local k = 0
		if p.map then
			k = keptAt(p.map, x, z)
		elseif p.hx then
			-- a walled place: short to 40 studs outside it, wild from about 90
			dx, dz = math.max(dx - p.hx, 0), math.max(dz - p.hz, 0)
			if dx < 110 and dz < 110 then k = 1 - ss(40, 90, math.sqrt(dx * dx + dz * dz) + 18 * noise(x / 34, z / 34, 5.5)) end
		else
			local d2 = dx * dx + dz * dz
			if d2 < p.r * p.r * 1.4 then k = 1 - ss(0.66, 1, math.sqrt(d2) / p.r + 0.22 * noise(x / 34, z / 34, 5.5)) end
		end
		if k > 0 then
			wild += (p.wild - wild) * k
			tall += ((p.tall or 1) - tall) * k
			dry += ((p.dry or 0) - dry) * k
			fresh += ((p.fresh or 0) - fresh) * k
			thin += ((p.thin or 0) - thin) * k
		end
	end
	cache.x, cache.z, cache.wild, cache.tall, cache.dry, cache.fresh, cache.thin = x, z, wild, tall, dry, fresh, thin
	return cache
end
Meadow.care = care

function Meadow.wildness(x, z)
	return care(x, z).wild
end

-- 0 short, 1 a tall stand
local function tallness(x, z)
	return clamp(0.5 + 1.15 * fbm(x / 62, z / 62, 21.7) + 0.35 * noise(x / 14, z / 14, 23.4), 0, 1)
end
Meadow.tallness = tallness

-- The patchwork over the green: drifts of straw, bare earth, trodden lines, tussocks, 50 to 300 studs across and never
-- even. earth, straw = colours as they end on the blades; bare, dry = how much of the land they take (0..1);
-- rough = how much the height jumps from tuft to tuft. By grass set, and for some stretches of country by place.
local MIX = {
	Meadow = { earth = rgb(92, 74, 55), straw = rgb(140, 131, 96), bare = 0.36, dry = 0.26, rough = 0.5 },
	Lush = { earth = rgb(76, 60, 42), straw = rgb(136, 126, 82), bare = 0.2, dry = 0.3, rough = 0.5 },
	Causse = { earth = rgb(120, 98, 70), straw = rgb(158, 138, 96), bare = 0.6, dry = 0.75, rough = 0.6 },
	Coast = { earth = rgb(104, 84, 62), straw = rgb(138, 126, 84), bare = 0.45, dry = 0.45, rough = 0.45 },
	Heath = { earth = rgb(74, 56, 44), straw = rgb(122, 98, 66), bare = 0.5, dry = 0.6, rough = 0.6 },
	Ash = { earth = rgb(64, 58, 54), straw = rgb(120, 110, 90), bare = 0.7, dry = 0.4, rough = 0.5 },
	Marsh = { earth = rgb(56, 48, 36), straw = rgb(116, 104, 62), bare = 0.3, dry = 0.35, rough = 0.6 },
	Upland = { earth = rgb(92, 74, 54), straw = rgb(144, 128, 88), bare = 0.45, dry = 0.65, rough = 0.6 },
	Alpine = { earth = rgb(88, 80, 70), straw = rgb(132, 122, 86), bare = 0.6, dry = 0.4, rough = 0.4 },
	Forest = { earth = rgb(66, 50, 38), straw = rgb(110, 98, 62), bare = 0.3, dry = 0.2, rough = 0.3 },
	Bank = { earth = rgb(74, 60, 44), straw = rgb(126, 116, 68), bare = 0.25, dry = 0.2, rough = 0.5 },
	Dune = { earth = rgb(150, 134, 100), straw = rgb(158, 142, 98), bare = 0.4, dry = 0.6, rough = 0.4 },
}
local STRETCH = {
	{ x = -8950, z = 1980, r = 1050, earth = rgb(122, 66, 44), straw = rgb(152, 112, 68), bare = 0.62, dry = 0.65, rough = 0.6, name = "red shore by Vessina" },
	{ x = -7808, z = -12680, r = 2600, earth = rgb(84, 60, 40), straw = rgb(126, 98, 60), bare = 0.72, dry = 0.8, rough = 0.6, name = "moor round Coppmansthorpe" },
	{ x = 2768, z = -9976, r = 2400, earth = rgb(50, 44, 42), straw = rgb(98, 86, 68), bare = 0.85, dry = 0.65, rough = 0.6, name = "black hills over Ashen Fell" },
}
local MOSS = rgb(66, 82, 40) -- in the hollows
Meadow.MIX, Meadow.STRETCH = MIX, STRETCH
local mixOf = nil
local mixed = { er = 0, eg = 0, eb = 0, sr = 0, sg = 0, sb = 0, bare = 0, dry = 0, rough = 0 }
local function addMix(m, k)
	local o = mixed
	o.er += m.earth.R * k o.eg += m.earth.G * k o.eb += m.earth.B * k
	o.sr += m.straw.R * k o.sg += m.straw.G * k o.sb += m.straw.B * k
	o.bare += m.bare * k o.dry += m.dry * k o.rough += m.rough * k
end
local function scaleMix(k)
	for name, v in mixed do mixed[name] = v * k end
end
-- the narrow line of sheep and people through open country: 1 in its middle
local function line(x, z)
	local f = noise(x / 210, z / 210, 53.9) + 0.13 * noise(x / 41, z / 41, 57.1)
	if math.abs(f) > 0.03 then return 0 end
	local gx = noise((x + 1) / 210, z / 210, 53.9) + 0.13 * noise((x + 1) / 41, z / 41, 57.1) - f
	local gz = noise(x / 210, (z + 1) / 210, 53.9) + 0.13 * noise(x / 41, (z + 1) / 41, 57.1) - f
	return 1 - ss(1.1, 3, math.abs(f) / math.max(math.sqrt(gx * gx + gz * gz), 1e-4))
end
-- A place may bring its own drawn map of patches, so ground and grass agree: ReplicatedStorage.MeadowMap (art style thread),
-- at(x, z) -> "earth" | "path" | "dry" | "moss" | "grass", strength 0..1; nil where it has nothing to say.
local mapAt = nil
-- Every area of that map also names its tones (its AREAS): earth, dry, moss and grass there take them, so a new region needs
-- nothing here. Brewham was matched by eye in the game and liked by the owner (Dec 31): it keeps its own MIX, and is the measure.
local LAND = {}
local MEASURE = { 96, 106, 58 } -- Brewham's grass tone, and what its blades come to before the mesh's own shade:
local BLADE = { 107, 117, 65 }
function Meadow.setMap(m)
	mapAt = if type(m) == "table" and type(m.at) == "function" then m.at else nil
	table.clear(LAND)
	for _, a in if mapAt and type(m.AREAS) == "table" then m.AREAS else {} do
		local t = a.tones
		if a.name == "Brewham" or not (t and t.earth and t.dry and t.moss and t.grass) then continue end
		table.insert(LAND, { x = a.x, z = a.z, r = a.r, earth = rgb(t.earth[1], t.earth[2], t.earth[3]), straw = rgb(t.dry[1], t.dry[2], t.dry[3]),
			moss = rgb(t.moss[1], t.moss[2], t.moss[3]), bare = a.bare, dry = a.dry, rough = 0.5,
			grass = Color3.new(t.grass[1] / MEASURE[1] * BLADE[1] / 255, t.grass[2] / MEASURE[2] * BLADE[2] / 255, t.grass[3] / MEASURE[3] * BLADE[3] / 255) })
	end
end
Meadow.LAND = LAND
do
	local inst = ReplicatedStorage:FindFirstChild("MeadowMap")
	if not inst then
		local ok, loaded = pcall(function() return game:IsLoaded() end)
		if ok and not loaded then game.Loaded:Wait() inst = ReplicatedStorage:FindFirstChild("MeadowMap") end -- still on its way
	end
	if inst then
		local ok, m = pcall(require, inst)
		if ok then Meadow.setMap(m) end
	end
end
-- -> bare 0..1, straw 0..1, tussock -1..1 at a spot; `bareShare`, `dryShare` = how much of the land
function Meadow.patch(x, z, bareShare, dryShare)
	local fine = noise(x / 8.5, z / 8.5, 12.3)
	local b = fbm(x / 118, z / 118, 34.6) + 0.42 * noise(x / 24, z / 24, 36.2) + 0.2 * fine
	local bare = ss(0.78 - 0.85 * bareShare, 1.02 - 0.85 * bareShare, b)
	local d = fbm(x / 165, z / 165, 71.8) + 0.5 * noise(x / 31, z / 31, 73.4) + 0.35 * fine
	local dry = ss(0.5 - 0.95 * dryShare, 1.05 - 0.95 * dryShare, d)
	-- round a bare spot the grass is dry first
	dry = math.max(dry, 0.7 * ss(0.5 - 0.85 * bareShare, 0.8 - 0.85 * bareShare, b))
	return math.max(bare, line(x, z)), dry, noise(x / 5.2, z / 5.2, 15.8)
end

-- The mist look (Dec 24, settled by the owner): the same rule its ground repaint uses, so blades and ground stay one.
local LOOK = { Hue = 0.235, Saturation = 0.1, Most = 0.5, Value = 0.88, Mix = 0.6, Weeds = 0.82 } -- until Dec 31 Mix 0.88 and Most 0.78: one loud green everywhere
local look = false
function Meadow.setLook(on)
	on = on == true
	if on == look then return false end
	look = on
	return true
end
local function toned(c)
	if not look then return c end
	local h, s, v = c:ToHSV()
	-- grey ash and purple heath keep their own colour, bare tan land most of it
	local mix = LOOK.Mix * ss(0.05, 0.13, h) * (1 - ss(0.4, 0.46, h)) * ss(0.08, 0.16, s)
	if mix <= 0 then return c end
	return c:Lerp(Color3.fromHSV(LOOK.Hue, math.min(s + LOOK.Saturation, LOOK.Most), v * LOOK.Value), mix)
end

function Meadow.lit(c)
	local g = c.R * 0.3 + c.G * 0.6 + c.B * 0.1
	local a, k = CFG.Grey, CFG.Lit
	return Color3.new(math.min(1, (c.R + (g - c.R) * a) * k), math.min(1, (c.G + (g - c.G) * a) * k), math.min(1, (c.B + (g - c.B) * a) * k))
end

-- By night the dark roots would swallow the whole meadow, so every part is painted a little brighter then. The
-- change goes in five steps through dusk and dawn; after each one the parts are painted again, a few a frame.
local painted = setmetatable({}, { __mode = "k" }) -- part -> its colour by day
local gain, queue, queueAt = 1, nil, 1
function Meadow.bright(c)
	if gain == 1 then return c end
	return Color3.new(math.min(1, c.R * gain), math.min(1, c.G * gain), math.min(1, c.B * gain))
end
function Meadow.paint(part, c)
	painted[part] = c
	part.Color = Meadow.bright(c)
end
function Meadow.setNight(share) -- 0 by day, 1 at night
	local g = 1 + math.round(share * 5) / 5 * CFG.Night
	if g == gain then return end
	gain, queue, queueAt = g, {}, 1
	for part in painted do table.insert(queue, part) end
end
function Meadow.repaint(most) -- every frame
	if not queue then return end
	for _ = 1, most do
		local part = queue[queueAt]
		if not part then queue = nil return end
		queueAt += 1
		if painted[part] then part.Color = Meadow.bright(painted[part]) end
	end
end

-- A lawn is short and thin, so its ground shows: the blades take the ground's own colour, a good deal brighter
-- because their dark roots are most of what you see (otherwise they turn black in shade and at night).
function Meadow.lawnColor(c, ground)
	local g, k = if ground then c:Lerp(ground, 0.8) else c, CFG.Lawn
	return Color3.new(math.min(1, g.R * k), math.min(1, g.G * k), math.min(1, g.B * k))
end

-- The far end of the meadow fades towards the air behind it: paler and greyer, never a dark edge against the mist.
local HAZE, HAZE_LOOK = rgb(158, 168, 146), rgb(166, 158, 142)
function Meadow.haze(c, share)
	return c:Lerp(if look then HAZE_LOOK else HAZE, share)
end

local spot = { color = Color3.new(), height = 1, tall = 0, wild = 0.5, kept = 0, density = 1, shade = 0, lawn = false, stands = 1, weeds = 1, slim = 1, bare = 0, straw = 0 }
local five = table.create(15, 0)
function Meadow.spot(x, y, z, groundKind)
	if not palette then prepare() end
	local m = Biomes.sample(x, y, z, groundKind)
	local w = m.w
	for k = 1, 15 do five[k] = 0 end
	local landTall, stands, weeds, shade = 0, 0, 0, 0
	for i, name in Biomes.ORDER do
		local wi = w[i]
		if wi > 0 then
			local p, land = palette[i], landOf[i]
			for k = 1, 15 do five[k] += wi * p[k] end
			landTall += wi * land.tall
			stands += wi * land.stands
			weeds += wi * land.weeds
			if name == "Forest" then shade = wi end
		end
	end
	local c = care(x, z)
	local wild = c.wild
	local t = tallness(x, z)
	local kept = 1 - ss(0.12, 0.3, wild)
	-- one smooth field of colour, the same for near blades and far patches
	local toFresh = clamp(0.5 + fbm(x / 130, z / 130, 41.1) + 0.7 * noise(x / 23, z / 23, 47.2), 0, 1)
	toFresh += (1 - toFresh) * c.fresh
	local toDry = math.max(0.85 * ss(0, 0.45, fbm(x / 150, z / 150, 43.9) + 0.3 * noise(x / 30, z / 30, 48.6)) * (1 - c.fresh), c.dry)
	local toGold = 0.42 * ss(0.66, 0.95, t)
	local mown = kept * 0.85
	local stripe = 0.35 + (if math.sin((x * 0.8 + z * 0.25) * 0.55) > 0 then 0.2 else 0)
	local old = 0.3 * ss(0.65, 1, wild)
	local way, light = Meadow.way(x, z)
	landTall += (1.25 - landTall) * light * shade
	local verge = light * shade -- the lit edge of a wood
	shade *= 1 - 0.85 * light
	local dark = 0.65 * shade
	local out1, out2, out3 = 0, 0, 0
	for k = 1, 3 do
		local deep, fresh, dry, gold, cool = five[k], five[k + 3], five[k + 6], five[k + 9], five[k + 12]
		local v = deep + (fresh - deep) * toFresh
		v += (dry - v) * toDry
		v += (gold - v) * toGold
		v += (fresh + (deep - fresh) * stripe - v) * mown
		v += (dry - v) * old
		v += (cool - v) * dark
		if k == 1 then out1 = v elseif k == 2 then out2 = v else out3 = v end
	end
	local lift = 1 + CFG.Shade * shade
	local c1 = toned(Color3.new(out1, out2, out3))
	local grey, soft = (c1.R + c1.G + c1.B) / 3, 0.58 * shade + 0.3 * verge -- shade is soft light: a little greyer too
	local r, g, b = (c1.R + (grey - c1.R) * soft) * lift, (c1.G + (grey - c1.G) * soft) * lift, (c1.B + (grey - c1.B) * soft) * lift
	-- the patchwork: straw, earth, tussocks
	if not mixOf then
		mixOf = {}
		for i, name in Biomes.ORDER do mixOf[i] = MIX[name] or MIX.Meadow end
	end
	scaleMix(0)
	for i in Biomes.ORDER do
		if w[i] > 0 then addMix(mixOf[i], w[i]) end
	end
	for _, q in STRETCH do
		local dx, dz = x - q.x, z - q.z
		local d2 = dx * dx + dz * dz
		if d2 < q.r * q.r then
			local k = 1 - ss(0.6, 1, math.sqrt(d2) / q.r)
			scaleMix(1 - k)
			addMix(q, k)
		end
	end
	local mr, mg, mb = MOSS.R, MOSS.G, MOSS.B
	local tended = kept -- how far the hand of people smooths the patches out; round a drawn town the land still shows through
	for _, q in LAND do -- the drawn regions do not overlap
		local dx, dz = x - q.x, z - q.z
		local d2 = dx * dx + dz * dz
		if d2 < q.r * q.r then
			local k = 1 - ss(q.r - 80, q.r, math.sqrt(d2))
			scaleMix(1 - k)
			addMix(q, k)
			mr += (q.moss.R - mr) * k mg += (q.moss.G - mg) * k mb += (q.moss.B - mb) * k
			tended = kept * (1 - 0.65 * k)
			local kg = 0.7 * k * (1 - 0.6 * shade) -- the rest stays the land's own play of greens
			r += (q.grass.R - r) * kg g += (q.grass.G - g) * kg b += (q.grass.B - b) * kg
			break
		end
	end
	local open = (1 - 0.75 * tended) * (1 - shade) * (1 - 0.8 * c.fresh)
	local bare, straw, tuft = Meadow.patch(x, z, mixed.bare, mixed.dry)
	-- groups of tall dry clumps over a base of ankle-high grass
	local group = ss(0.1, 0.42, noise(x / 15, z / 15, 26.4) + 0.5 * noise(x / 47, z / 47, 28.2) + 0.25 * (t - 0.5)) * open
	straw += (1 - straw) * 0.55 * group
	local moss, worn = 0, 0
	if mapAt then
		local kind, k = mapAt(x, z)
		if kind and k > 0 then
			-- what the map names counts fully; the grass's own patches give way to it
			if kind == "earth" or kind == "path" then
				bare = math.max(bare, k)
				worn = if kind == "path" then k else 0.65 * k
			else
				bare *= 1 - k
				if kind == "dry" then straw += (1 - straw) * k elseif kind == "moss" then straw *= 1 - k moss = k end
			end
		end
	end
	bare *= open
	straw *= (1 - 0.55 * tended) * (1 - 0.7 * shade) * (1 - 0.8 * c.fresh)
	local kd = clamp(0.6 * ss(0.5, 1, straw) + 0.14 * tuft * straw, 0, 0.78) -- fresh green leads, straw stands in patches
	r += (mixed.sr - r) * kd g += (mixed.sg - g) * kd b += (mixed.sb - b) * kd
	if moss > 0 then
		local km = 0.7 * moss
		r += (mr - r) * km g += (mg - g) * km b += (mb - b) * km
	end
	local ke = (0.45 + 0.43 * worn) * bare
	r += (mixed.er - r) * ke g += (mixed.eg - g) * ke b += (mixed.eb - b) * ke
	local v = 1 + 0.16 * tuft * (1 - shade)
	spot.color = Color3.new(math.min(1, r * v), math.min(1, g * v), math.min(1, b * v))
	spot.bare, spot.straw = bare, straw
	spot.tall, spot.wild, spot.kept, spot.shade, spot.lawn = t, wild, kept, shade, kept > 0.5
	-- three heights: ankle-high, knee-high drifts, tall clumps
	local h = 0.74 + 0.78 * t + 0.5 * group * (1 - 0.5 * bare)
	h += (0.72 + t - h) * shade
	h += (0.95 - h) * kept -- a lawn hides its ground and still moves
	spot.height = h * (1 + 0.3 * ss(0.6, 1, wild)) * (1 - 0.3 * shade) * landTall * c.tall
	spot.height *= math.max(1 + 0.6 * mixed.rough * tuft * (1 - 0.6 * kept), 0.7) * (1 - 0.12 * bare - 0.25 * worn * bare) * (1 - 0.06 * moss)
	spot.slim = 1 - (0.1 + 0.5 * worn) * bare -- short blades as wide as tall ones look like loose triangles
	if spot.lawn then spot.height *= 0.85 end
	spot.density = m.density * (1 - c.thin) * (1 - CFG.ShadeThin * shade)
	if shade > 0.3 then spot.density *= 1 - 0.95 * ss(0.3, 0.7, shade) * Meadow.floor(x, z) end
	spot.density *= 1 - (0.08 + 0.82 * worn) * bare -- bare earth keeps drifts of short brown blades, a path hardly any
	if way < 1 then
		spot.density *= ss(0.12, 0.4, way)
		spot.height *= 0.55 + 0.45 * ss(0.2, 0.7, way)
		if way < 0.6 then weeds, stands = 0, 0 end
	end
	if bare > 0.4 then weeds, stands = weeds * 0.35, 0 end
	local wood = Meadow.Floor and Meadow.Floor.meadow(x, z, shade)
	if wood then -- one of the five woods: its own floor
		local k = if wood.Bare then 1 else ss(0.15, 0.5, shade)
		spot.density *= 1 + (wood.Density - 1) * k
		spot.height *= 1 + (wood.Height - 1) * k
		spot.color = spot.color:Lerp(wood.Color, wood.Mix * k)
		weeds *= 1 - k -- its ferns, nettles and brambles come from GrassWoodFloor
		if wood.Bare then stands = 0 end
	end
	spot.stands, spot.weeds = stands, weeds
	return spot
end

-- Whether grass stands at a spot of thin ground. By noise, so near blades and far patches leave out the same drifts.
-- The second value is the height share: between the drifts of fairly thick ground short blades still cover the soil.
function Meadow.grows(x, z, density)
	if density >= 0.8 then return true, 1 end
	if clamp(noise(x / 11, z / 11, 77.4) * 0.8 + noise(x / 3.1, z / 3.1, 78.8) * 0.5 + 0.5, 0, 1) < density then return true, 1 end
	if density > CFG.Bare then return true, 0.45 end
	return false, 0
end

---------------------------------------------------------------------------
-- Weeds and tall stands
---------------------------------------------------------------------------
local WILD = { "Bramble", "Thistle", "Nettle", "Bracken", "Parsley", "Thistle", "Mullein", "Bracken", "Dock", "Parsley", "Poppy" }
local OPEN = { "Dock", "Parsley", "Thistle", "Dandelion", "Poppy", "Mullein" }
local SHADE = { "Bracken", "Bracken", "Bramble" }
local function hash(i, j, s)
	return math.sin(i * 127.1 + j * 311.7 + s * 74.7) * 43758.5453 % 1
end

-- How bare the floor of a wood is at a spot: 0 grown over, 1 only leaves, moss and earth. Open patches between the
-- drifts of fern, and here and there the narrow winding trail of an animal.
local function trailField(x, z)
	return noise(x / 74, z / 74, 93.1) + 0.22 * noise(x / 19, z / 19, 95.7)
end
function Meadow.floor(x, z)
	local open = ss(0.0, 0.26, fbm(x / 24, z / 24, 88.4))
	local f = trailField(x, z)
	if math.abs(f) < 0.12 then
		local gx, gz = trailField(x + 0.5, z) - f, trailField(x, z + 0.5) - f
		local d = math.abs(f) * 0.5 / math.max(math.sqrt(gx * gx + gz * gz), 1e-4) -- studs from its middle, about
		open = math.max(open, 1 - ss(1.3, 2.5, d))
	end
	return open
end

function Meadow.plants(cx, cz)
	local size = CFG.Tile
	local rng = Random.new(cx * 49979687 + cz * 67867967 + 6)
	local list = {}
	for _ = 1, CFG.WeedTries do
		local x, z = (cx + rng:NextNumber()) * size, (cz + rng:NextNumber()) * size
		local q, pick, a, b = rng:NextNumber(), rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
		local wild = care(x, z).wild
		if wild < 0.21 then
			if q < 0.09 then table.insert(list, { x = x, z = z, kind = "Dandelion", size = 0.75 + 0.2 * a, turn = b * 6.283, roll = a }) end
			continue
		end
		-- groups of one or two kinds with quiet grass between them
		local quiet = ss(-0.12, 0.2, fbm(x / 48, z / 48, 81.6))
		local drift = ss(0, 0.35, fbm(x / 17, z / 17, 66.2))
		local far = ss(0.75, 0.95, wild)
		local tame, rough = 0.02 + 0.5 * drift, 0.05 + 0.75 * drift * drift
		local way, light = Meadow.way(x, z)
		local shade = Biomes.forestAt(x, z) * (1 - 0.35 * light)
		-- a wood is never tame: fern stands in drifts under the trees, whatever the grass there is like
		local many = math.max(quiet * (tame + (rough - tame) * far) * (0.14 + 0.86 * ss(0.45, 0.9, wild)), 0.34 * ss(0.3, 0.8, shade) * ss(-0.2, 0.25, fbm(x / 21, z / 21, 66.2)))
		if q > many or (shade > 0.3 and Meadow.floor(x, z) > 0.35) or way < 0.62 then continue end
		local sort = floor(hash(floor(x / 12 + noise(x / 9, z / 9, 5.1)), floor(z / 12 + noise(x / 13, z / 13, 6.2)), if pick < 0.3 then 72 else 71) * 100)
		local kinds = if shade > 0.4 then SHADE elseif wild > 0.75 then WILD else OPEN
		table.insert(list, {
			x = x, z = z, kind = kinds[1 + sort % #kinds], turn = b * 6.283, roll = a,
			size = (if shade > 0.4 then 0.62 + 0.62 * a else 0.78 + 0.5 * a) * (if wild > 0.75 then CFG.WeedScale else 1),
		})
	end
	for _ = 1, CFG.StandTries do -- tall patches with seed heads
		local x, z = (cx + rng:NextNumber()) * size, (cz + rng:NextNumber()) * size
		local q, a, b = rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
		if q > 1.8 * ss(0.54, 0.85, tallness(x, z)) or care(x, z).wild < 0.28 then continue end
		table.insert(list, { x = x, z = z, kind = if b > 0.5 then "Stand1" else "Stand2", size = 0.92 + 0.22 * a, turn = nil, roll = a, stand = q })
	end
	return list
end

-- Whether a plant of the list stands on this ground (asked once the ground is known).
function Meadow.plantGrows(p, s)
	if p.stand then return p.stand <= s.stands * ss(0.54, 0.85, s.tall) and s.shade < 0.4 end
	return p.roll * 7.31 % 1 < s.weeds
end

function Meadow.plantColor(p, s)
	if p.stand then
		if not palette then prepare() end
		return Meadow.lit(s.color:Lerp(toned(Color3.new(five[10], five[11], five[12])), if look then 0.6 else 0.35))
	end
	local v = (0.9 + 0.1 * p.roll) * (if look then LOOK.Weeds + (1 - LOOK.Weeds) * s.shade else 1)
	return Color3.new(v, v, v)
end

---------------------------------------------------------------------------
-- The turn that makes a mesh lean downwind (the meshes lean to their +X)
---------------------------------------------------------------------------
local yaw = nil
function Meadow.windYaw()
	if yaw then return yaw end
	local dx, dz = CFG.Wind.X, CFG.Wind.Z
	local m = ReplicatedStorage:FindFirstChild("WindField")
	local ok, x, z = pcall(function()
		return require(m).direction()
	end)
	if ok and type(x) == "number" and type(z) == "number" and x * x + z * z > 1e-4 then dx, dz = x, z end
	yaw = math.atan2(-dz, dx)
	return yaw
end
function Meadow.readWind() yaw = nil end

-- True when every mesh is there. Clump1Single and Sward1Single are only a test.
function Meadow.complete(folder)
	if not folder then return false end
	for name in MESH do
		local part = folder:FindFirstChild(name)
		if not (part and part:IsA("MeshPart")) and string.sub(name, -6) ~= "Single" and not USED[name] and not FLOOR[name] then return false end
	end
	return true
end
-- Whether the plants of camps, streets and wet edges (GrassGround) are there too: the meadow works without them.
function Meadow.hasUse(folder)
	for name in USED do
		if not MESH[name] or not folder:FindFirstChild(name) then return false end
	end
	return true
end
function Meadow.hasFloor(folder)
	for name in FLOOR do
		if not MESH[name] or not folder:FindFirstChild(name) then return false end
	end
	return true
end
-- A plant that lies low follows the slope it stands on.
function Meadow.leaning(cf, p)
	local rise = math.sqrt((p.sx or 0) ^ 2 + (p.sz or 0) ^ 2)
	if rise < 0.02 then return cf end
	return cf * CFrame.fromAxisAngle(Vector3.new(-p.sz / rise, 0, p.sx / rise), math.atan(rise))
end
-- The colour of one of GrassGround's plants: its own, or that of the grass there.
function Meadow.useColor(p)
	if p.r then
		local k = if look then LOOK.Weeds else 1
		return Color3.new(math.min(1, p.r * k), math.min(1, p.g * k), math.min(1, p.b * k))
	end
	if p.own then
		local v = math.min(1, p.tone * (if look then LOOK.Weeds else 1))
		return Color3.new(v, v, v)
	end
	local c = Meadow.lit(Meadow.spot(p.x, p.y, p.z, "Grass").color)
	return Color3.new(math.min(1, c.R * p.tone), math.min(1, c.G * p.tone), math.min(1, c.B * p.tone))
end

return Meadow
