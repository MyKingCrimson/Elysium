--!native
--!optimize 2
-- GrassMeadow: how the meadow looks at any spot: colour, height, how wild or kept it is, which weeds grow there.
-- Put this ModuleScript in ReplicatedStorage, named "GrassMeadow". Client only, owner: grass thread.
-- Used by GrassSystem and GrassRings; needs GrassMeadowMeshes (sizes of the meshes) and GrassBiomes (which land is where).
--
-- Public API
--   Meadow.spot(x, y, z, groundKind) -> s    s.color, s.height, s.tall 0..1, s.wild 0..1, s.kept 0..1, s.density, s.shade,
--                                            s.lawn, s.thin. One table, reused: read it before the next call.
--   Meadow.plants(cx, cz) -> list            the weeds and tall stands of a 16-stud tile, before the ground is asked:
--                                            { x, z, kind, size, turn, roll }. The same list every time.
--   Meadow.plantColor(kind, spot, roll), Meadow.lit(color)
--   Meadow.setLook(on) -> changed           the mist look: every colour drawn towards one deep olive green, as that look paints the ground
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
	Grey = -0.35, -- and this far away from grey: Roblox's soft light washes pale blades out
	Lawn = 1.8, -- the same for a mown lawn, over the ground's colour
	Night = 0.5, -- by night every blade is this share brighter
	Bare = 0.45, -- ground thicker than this never shows bare holes, only shorter grass
	WeedTries = 36, StandTries = 16, -- candidates per tile
	Wind = Vector3.new(1, 0, 0.35), -- the prevailing wind, until WindField says otherwise
	Shade = 1.1, -- under trees the grass is this share brighter, or the look's deep shadow swallows it (black in the playtest)
	ShadeThin = 0.5, -- share of the grass that is missing there: fern and leaf litter take its place
	WeedScale = 1.12, -- weeds in wild places are this much larger
}
Meadow.CFG = CFG
-- the plants of GrassGround; FLAT = they lie on the water, wind and feet do not move them
local USED = { Trodden1 = true, Trodden2 = true, Joint = true, Wallweed = true, Reed = true,
	ReedFar = true, Cattail = true, Sedge = true, Lily = true }
Meadow.FLAT = { Lily = true }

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
	Forest = { rgb(48, 78, 46), rgb(74, 104, 56), rgb(100, 106, 62), rgb(136, 124, 84), rgb(42, 72, 52), tall = 0.72, stands = 0.1, weeds = 1.2 },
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
		if p.hx then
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

-- The mist look (Dec 24, settled by the owner): the same rule its ground repaint uses, so blades and ground stay one.
local LOOK = { Hue = 0.222, Saturation = 0.27, Most = 0.78, Value = 0.7, Mix = 0.88, Weeds = 0.82 }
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

local spot = { color = Color3.new(), height = 1, tall = 0, wild = 0.5, kept = 0, density = 1, shade = 0, lawn = false, stands = 1, weeds = 1 }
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
	local grey, soft = (c1.R + c1.G + c1.B) / 3, 0.4 * shade -- shade is soft light: a little greyer too
	spot.color = Color3.new(math.min(1, (c1.R + (grey - c1.R) * soft) * lift), math.min(1, (c1.G + (grey - c1.G) * soft) * lift), math.min(1, (c1.B + (grey - c1.B) * soft) * lift))
	spot.tall, spot.wild, spot.kept, spot.shade, spot.lawn = t, wild, kept, shade, kept > 0.5
	local h = 0.72 + t
	h += (0.56 - h) * kept
	spot.height = h * (1 + 0.3 * ss(0.6, 1, wild)) * (1 - 0.3 * shade) * landTall * c.tall
	if spot.lawn then spot.height *= 0.7 end
	spot.density = m.density * (1 - c.thin) * (1 - CFG.ShadeThin * shade)
	if shade > 0.3 then spot.density *= 1 - 0.95 * ss(0.3, 0.7, shade) * Meadow.floor(x, z) end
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
		local shade = Biomes.forestAt(x, z)
		-- a wood is never tame: fern stands in drifts under the trees, whatever the grass there is like
		local many = math.max(quiet * (tame + (rough - tame) * far) * (0.14 + 0.86 * ss(0.45, 0.9, wild)), 0.34 * ss(0.3, 0.8, shade) * ss(-0.2, 0.25, fbm(x / 21, z / 21, 66.2)))
		if q > many or (shade > 0.3 and Meadow.floor(x, z) > 0.35) then continue end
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
		if not (part and part:IsA("MeshPart")) and string.sub(name, -6) ~= "Single" and not USED[name] then return false end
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
-- The colour of one of GrassGround's plants: its own, or that of the grass there.
function Meadow.useColor(p)
	if p.own then
		local v = math.min(1, p.tone * (if look then LOOK.Weeds else 1))
		return Color3.new(v, v, v)
	end
	local c = Meadow.lit(Meadow.spot(p.x, p.y, p.z, "Grass").color)
	return Color3.new(math.min(1, c.R * p.tone), math.min(1, c.G * p.tone), math.min(1, c.B * p.tone))
end

return Meadow
