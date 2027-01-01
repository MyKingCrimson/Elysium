--!strict
-- Purpose: every spell's rules and the look of its effect, as data (no logic). First spell: Mend (healing).
-- Dependencies: none (colours are named keys of ElysiumTheme.Color, resolved by SpellFX and SigilFX).
-- Public: the table below. Server rules are read by MagicService, Fx tables by SpellFX, Input by MagicClient.

export type Spell = {
	id: string,
	name: string,
	caption: string,
	Cast: number, -- seconds from the request to the effect
	Cooldown: number, -- seconds after a finished cast
	InterruptCooldown: number, -- seconds after a cast broken by a hit
	Range: number, -- studs to a target other than yourself
	Heal: number, -- health restored
	LimbHeal: number, -- region health restored, worst regions first (LimbService.treat)
	CastMoveMul: number, -- walk speed while casting
	Fx: string, -- key of SpellData.Fx
}

---------------------------------------------------------------------------
-- Mending marks: what each kind of injury looks like while Mend closes it.
-- A mark is one small block lying on a face of a body part. SpellFX only plays
-- these tables; to change a look, change the numbers here.
--   face   Front | Back | Left | Right | Top | Outer (the side away from the body, for arms and legs)
--   at     centre on that face, shares of the face from -0.5 to 0.5 (across, up)
--   size   shares of the face (across, up); thick is studs out of the surface
--   turn   degrees, turned flat on the face
--   t      { appears, fully grown, starts to go, gone } as shares of the recipe's Time
--   grow   which way it grows in: "across" | "up" | "both" | nil; from -1 / 0 / 1 = which end stays put
--   go     how it leaves: "shrink" | "fade"
--   slide  studs it starts out from the surface (plates settling into place)
--   move   { across, up } it travels to between appearing and going
--   square size's second number is a share of the face's width, not its height (lines keep their thickness on any part)
--   along  shift along the turned line, share of the face's width (stitches spaced down a cut)
--   alongTo it travels to this `along` between appearing and starting to go (the spark that closes a cut)
--   disc   a round flat mark; shadeTo + shift = { from, to }: its colour turns to shadeTo over those shares of Time
--   off    shift across the turned line, share of the face's width (a cut that bows)
--   line   degrees of the line that along and off are measured on, when the mark itself is turned differently (default: turn)
--   hang   it hangs straight down from its spot whatever the turn (drips)
--   on     "skin": only where no hard armour covers the spot; "cloth": the same, and only where drawn clothing covers it;
--          "plate": only where hard armour does; nil: everywhere. Shade "Cloth" is the colour of the garment or soft
--          armour piece there, darkened; shade "Burr" is the colour of the plate there, lightened.
--          Marks over armour are lifted onto the covering piece by SpellFX.
--          Anatomical marks also use "bare" (no piece, no garment) and "open" (no piece; a garment may cover it).
--   wear   anatomical worn damage: only where a piece of this material covers the spot (plate | mail | leather |
--          cloth; a drawn garment counts as cloth)
--   part   which part of the region it lies on (1 = first of LimbData.Parts[region])
--   min    lowest quality level that shows it
---------------------------------------------------------------------------
export type Mark = {
	face: string, at: { number }, size: { number }, shade: string, t: { number },
	thick: number?, turn: number?, grow: string?, from: number?, go: string?, slide: number?,
	move: { number }?, part: number?, square: boolean?, along: number?, alongTo: number?, disc: boolean?, shadeTo: string?, shift: { number }?, on: string?, off: number?, hang: boolean?, line: number?, min: number?, alpha: number?, ball: boolean?, neon: boolean?,
	mesh: string?, -- a piece of MendPieceData in place of a plain block, once those meshes are in the place
	-- drawn marks: draw = image kind, variant = which drawing, single = one image without stages, tint = "cloth" | "piece",
	-- layer = order above the surface; blocks = an old block mark that only stands in while the images are missing
	draw: string?, variant: number?, single: boolean?, tint: string?, layer: number?, blocks: boolean?,
	-- anatomical marks: wear = only over a piece (or garment) of this material; tint "worn" = that piece's colour
	wear: string?,
	-- pieces with real depth (WoundPieces): piece = a key of Mend.Pieces.Kinds, long = studs, healing = only while it heals; flat = a drawing they replace
	piece: string?, long: number?, healing: boolean?, flat: boolean?,
	host: string?, -- the body part it lies on, when that is not one of the region's own
	-- bands round the trunk: wrap = which stretch of the way round, 1 (left side, far end) to WRAP; still = no chance shift;
	-- belt = where it goes under a worn belt, as a share of the room left there
	wrap: number?, still: boolean?, belt: number?,
}
export type Recipe = { Time: number, Marks: { Mark } }

local function mark(list: { Mark }, m: Mark)
	table.insert(list, m)
end

-- How big a drawing's card is against the wound in it, and how many drawings each kind has (roblox/tools/injuries/draw.js).
local DRAWN = {
	Slash = { Card = 1.35, Variants = 3 }, -- card width per unit of cut length
	Stab = { Card = 0.62, Variants = 2 }, -- card width as a share of the face, before the recipe's own scale
	Bruise = { Card = 2.1, Variants = 3 }, -- card width per unit of bruise width
	Crack = { Card = 0.9, Variants = 2 }, -- card width as a share of the face
	BlackEye = { Card = 0.42, Variants = 2 },
	Graze = { Card = 1.6, Variants = 2 }, -- card width per unit of the split's length
	Tear = { Variants = 2 }, Rent = { Variants = 2 }, Dent = { Variants = 1 },
}

-- Marks every mark added to the list since `from` as an old block mark (kept only as the stand-in for drawings).
local function asBlocks(list: { Mark }, from: number, keep: ((Mark) -> boolean)?)
	for index = from + 1, #list do
		if not keep or not keep(list[index]) then list[index].blocks = true end
	end
end

-- A bruise: a round discolouring in three soft layers. Its dark heart draws in first, the purple
-- turns to the yellow-green of an old bruise, and the last stain fades. spot = { face, across, up, width, part? }
-- Seen in Play (Dec 15): at full size and strength the blotches read as flat pink stickers under the game's bloom.
local BRUISE_SIZE = 0.72 -- share of the widths given in the recipes below

local function bruise(spots: { { any } }): Recipe
	local marks: { Mark } = {}
	for index, spot in spots do
		local face, x, y, width, part = spot[1], spot[2], spot[3], spot[4] * BRUISE_SIZE, spot[5]
		local lead = (index - 1) * 0.07
		local least = if index > 2 then 2 else 0
		local before = #marks
		mark(marks, { face = face, at = { x, y }, size = { width * DRAWN.Bruise.Card }, shade = "Skin", draw = "Bruise", variant = (index - 1) % DRAWN.Bruise.Variants + 1,
			t = { 0, 0.25 + lead, 0.55 + lead, 0.95 }, part = part, min = least, on = "skin", square = true })
		mark(marks, { face = face, at = { x, y }, size = { width * 1.5 }, shade = "Skin", draw = "Dent", single = true, tint = "piece",
			t = { 0, 0.25 + lead, 0.5 + lead, 0.9 }, part = part, min = least, on = "plate", square = true })
		before = #marks
		-- overlapping lobes, not rings, so the blotch has an uneven edge
		mark(marks, { face = face, at = { x, y }, size = { width, width }, square = true, disc = true, shade = "BruiseEdge", alpha = 0.86, thick = 0.02,
			t = { 0, 0.1, 0.5 + lead, 0.95 }, go = "fade", part = part, min = math.max(least, 1), on = "skin" })
		mark(marks, { face = face, at = { x + width * 0.08, y - width * 0.05 }, size = { width * 0.78, width * 0.78 }, square = true, disc = true,
			shade = "Bruise", shadeTo = "BruiseEdge", shift = { 0.22 + lead, 0.6 + lead }, alpha = 0.66, thick = 0.025,
			t = { 0, 0.1, 0.4 + lead, 0.82 + lead }, go = "fade", part = part, min = least, on = "skin" })
		mark(marks, { face = face, at = { x - width * 0.2, y + width * 0.12 }, size = { width * 0.5, width * 0.5 }, square = true, disc = true,
			shade = "Bruise", shadeTo = "BruiseEdge", shift = { 0.18 + lead, 0.5 + lead }, alpha = 0.68, thick = 0.027,
			t = { 0, 0.1, 0.3 + lead, 0.7 + lead }, go = "fade", part = part, min = 1, on = "skin" })
		mark(marks, { face = face, at = { x + width * 0.14, y + width * 0.02 }, size = { width * 0.36, width * 0.36 }, square = true, disc = true,
			shade = "BruiseDeep", shadeTo = "Bruise", shift = { 0.08 + lead, 0.36 + lead }, alpha = 0.62, thick = 0.03, grow = "both",
			t = { 0, 0.001, 0.1 + lead, 0.46 + lead }, go = "shrink", part = part, min = 2, on = "skin" })
		-- under hard armour the bruise cannot be seen: the plate shows a dent instead, which smooths out as the bruise heals
		mark(marks, { face = face, at = { x + width * 0.05, y - width * 0.05 }, size = { width * 0.8, width * 0.8 }, square = true, disc = true,
			shade = "DentLight", alpha = 0.55, thick = 0.012, t = { 0, 0.1, 0.45 + lead, 0.9 }, go = "fade", part = part, min = math.max(least, 1), on = "plate" })
		mark(marks, { face = face, at = { x, y }, size = { width * 0.74, width * 0.74 }, square = true, disc = true,
			shade = "Dent", alpha = 0.5, thick = 0.016, t = { 0, 0.1, 0.45 + lead, 0.9 }, go = "fade", part = part, min = least, on = "plate" })
		asBlocks(marks, before)
	end
	return { Time = 1.5, Marks = marks }
end

-- A slash: a curved cut that is widest in the middle and runs out to a point at both ends, as a blade's arc
-- leaves it. Raw rim, dark heart, a few drips below. Through cloth the weave is torn back round it; through
-- hard armour there is a rent of the same shape with a bright burr along one lip. It zips shut from one end
-- to the other behind a spark (one drip runs from the first cut and draws back up as it closes), and the pale line it leaves fades. cut = { face, across, up, length, turn, part? }
local SLASH = {
	Pieces = 7,
	Widths = { 0.25, 0.6, 0.88, 1, 0.88, 0.6, 0.25 }, -- share of the full width along the cut
	Bow = 0.07, -- how far the middle bows out of the straight line, share of the cut's length
	Core = 0.026, Rim = 0.058, Tear = 0.065, Rent = 0.08, Burr = 0.022, -- full widths, shares of the face's width
}

local function wound(cuts: { { any } }): Recipe
	local marks: { Mark } = {}
	local count = SLASH.Pieces
	for index, cut in cuts do
		local face, x, y, length, turn, part = cut[1], cut[2], cut[3], cut[4], cut[5], cut[6]
		local lead = (index - 1) * 0.14
		local least = if index > 1 then 1 else 0
		local zipFrom, zipTo = 0.2 + lead, 0.58 + lead
		local late = math.min(1, zipTo + 0.3)
		local bowSide = if index % 2 == 0 then -1 else 1
		local variant = (index - 1) % DRAWN.Slash.Variants + 1
		local card = length * DRAWN.Slash.Card
		mark(marks, { face = face, at = { x, y }, size = { card * 1.12 }, turn = turn, shade = "Skin", draw = "Tear", variant = (index - 1) % DRAWN.Tear.Variants + 1, single = true,
			tint = "cloth", t = { 0, zipFrom, zipTo, late }, part = part, min = 1, on = "cloth", square = true })
		mark(marks, { face = face, at = { x, y }, size = { card }, turn = turn, shade = "Skin", draw = "Rent", variant = (index - 1) % DRAWN.Rent.Variants + 1, single = true,
			tint = "piece", t = { 0, zipFrom, zipTo, late }, part = part, min = least, on = "plate", square = true })
		mark(marks, { face = face, at = { x, y }, size = { card }, turn = turn, shade = "Skin", draw = "Slash", variant = variant, layer = 1,
			t = { 0, zipFrom, zipTo, late }, part = part, min = least, on = "flesh", square = true })
		local before = #marks
		for piece = 1, count do
			local step = piece - (count + 1) / 2 -- -2 .. 2
			local along = step * length / count
			local off = bowSide * SLASH.Bow * length * (1 - (2 * step / count) ^ 2)
			local bend = turn + math.deg(math.atan(-8 * bowSide * SLASH.Bow * step / count))
			local width = SLASH.Widths[piece]
			local each = length / count * 1.12
			local closes = zipFrom + (zipTo - zipFrom) * (piece - 1) / count
			local closed = zipFrom + (zipTo - zipFrom) * piece / count
			local function lay(shade: string, full: number, thick: number, on: string?, min: number, rise: number?, t: { number }, go: string)
				mark(marks, { face = face, at = { x, y }, along = along, off = off + (rise or 0), size = { each, full * width }, square = true, turn = bend, line = turn,
					shade = shade, thick = thick, from = 1, t = t, go = go, part = part, min = min, on = on })
			end
			-- hard armour: the rent, and a burr along its upper lip
			lay("Burr", SLASH.Burr, 0.012, "plate", 2, SLASH.Rent * width * 0.5, { 0, 0.08, zipTo, late }, "fade")
			lay("Rent", SLASH.Rent, 0.014, "plate", least, nil, { 0, 0.08, zipTo, late }, "fade")
			-- cloth: the weave torn back, a shade darker than the garment
			lay("Cloth", SLASH.Tear, 0.014, "cloth", 1, nil, { 0, 0.08, zipTo, late }, "fade")
			-- the cut itself
			lay("WoundEdge", SLASH.Rim, 0.02, nil, 1, nil, { 0, 0.08, closes, closed }, "shrink")
			lay("Wound", SLASH.Core, 0.028, nil, least, nil, { 0, 0.08, closes, closed }, "shrink")
		end
		if index == 1 then
			mark(marks, { face = face, at = { x, y }, along = length * 0.12, line = turn, size = { 0.016, 0.09 }, square = true, shade = "Wound", thick = 0.024,
				grow = "up", from = 1, t = { 0, 0.08, zipFrom + 0.1, zipTo }, go = "fade", part = part, min = 2, on = "skin", hang = true })
		end
		mark(marks, { face = face, at = { x, y }, size = { length * 0.9, 0.012 }, square = true, turn = turn, off = bowSide * SLASH.Bow * length * 0.6, shade = "Scar",
			alpha = 0.25, thick = 0.022, grow = "across", from = -1, t = { zipFrom, zipTo, 0.75, 1 }, go = "fade", part = part, min = 1 })
		asBlocks(marks, before)
		-- the spark that runs along the cut as it closes belongs to both looks
		mark(marks, { face = face, at = { x, y }, along = -length / 2, alongTo = length / 2, off = bowSide * SLASH.Bow * length * 0.5, size = { 0.07, 0.07 }, square = true,
			ball = true, shade = "Stitch", neon = true, thick = 0.05, grow = "both", t = { zipFrom - 0.04, zipFrom, zipTo, zipTo + 0.07 }, go = "shrink", part = part, min = least })
	end
	return { Time = 1.6, Marks = marks }
end

-- A stab: a small round hole with a raw rim. Cloth is torn round it, a plate is holed with a burr. It draws
-- shut round a spark. stab = { face, across, up, part? }
local function pierced(stabs: { { any } }, scale: number?): Recipe
	local k = scale or 1 -- broad faces (chest, belly, head) take a smaller hole than a limb
	local marks: { Mark } = {}
	for index, stab in stabs do
		local face, x, y, part = stab[1], stab[2], stab[3], stab[4]
		local lead = (index - 1) * 0.14
		local least = if index > 1 then 1 else 0
		local shuts, shut = 0.22 + lead, 0.55 + lead
		local late = math.min(1, shut + 0.3)
		local card = DRAWN.Stab.Card * k
		mark(marks, { face = face, at = { x, y }, size = { card * 0.9 }, turn = 25, shade = "Skin", draw = "Tear", variant = index % DRAWN.Tear.Variants + 1, single = true,
			tint = "cloth", t = { 0, shuts, shut, late }, part = part, min = 1, on = "cloth", square = true })
		mark(marks, { face = face, at = { x, y }, size = { card * 0.7 }, turn = 25, shade = "Skin", draw = "Rent", variant = index % DRAWN.Rent.Variants + 1, single = true,
			tint = "piece", t = { 0, shuts, shut, late }, part = part, min = least, on = "plate", square = true })
		mark(marks, { face = face, at = { x, y }, size = { card }, shade = "Skin", draw = "Stab", variant = (index - 1) % DRAWN.Stab.Variants + 1, layer = 1,
			t = { 0, shuts, shut, late }, part = part, min = least, on = "flesh", square = true })
		local before = #marks
		local function dot(shade: string, width: number, thick: number, on: string?, min: number, t: { number }, go: string)
			mark(marks, { face = face, at = { x, y }, size = { width * k, width * k }, square = true, disc = true, shade = shade, thick = thick,
				grow = if go == "shrink" then "both" else nil, t = t, go = go, part = part, min = min, on = on })
		end
		dot("Burr", 0.19, 0.012, "plate", 2, { 0, 0.08, shut, late }, "fade")
		dot("Rent", 0.17, 0.014, "plate", least, { 0, 0.08, shut, late }, "fade")
		dot("Cloth", 0.15, 0.014, "cloth", 1, { 0, 0.08, shut, late }, "fade")
		dot("WoundEdge", 0.1, 0.02, nil, 1, { 0, 0.001, shuts, shut }, "shrink")
		dot("Wound", 0.078, 0.028, nil, least, { 0, 0.001, shuts, shut }, "shrink")
		if index == 1 then
			mark(marks, { face = face, at = { x, y - 0.01 }, size = { 0.016, 0.12 }, square = true, shade = "Wound", thick = 0.024, grow = "up", from = 1,
				t = { 0, 0.08, shuts, shut }, go = "fade", part = part, min = 2, on = "skin", hang = true })
		end
		mark(marks, { face = face, at = { x, y }, size = { 0.08, 0.08 }, square = true, ball = true, shade = "Stitch", neon = true, thick = 0.05, grow = "both",
			t = { shuts - 0.04, shuts + 0.1, shut - 0.08, shut + 0.06 }, go = "shrink", part = part, min = least })
		dot("Scar", 0.05, 0.022, nil, 1, { shut - 0.05, shut, 0.78, 1 }, "fade")
		asBlocks(marks, before, function(made: Mark): boolean
			return made.ball == true -- the closing spark belongs to both looks
		end)
	end
	return { Time = 1.5, Marks = marks }
end

-- A bruised eye: one black eye, drawn; the plain bruise stands in while the images are missing. side -1 | 1
local function blackEye(side: number): Recipe
	local recipe = bruise({ { "Front", side * 0.19, 0.08, 0.28 } })
	asBlocks(recipe.Marks, 0, function(made: Mark): boolean
		return made.draw == "Dent" -- a helm over it still dents
	end)
	for index = #recipe.Marks, 1, -1 do
		if recipe.Marks[index].draw == "Bruise" then table.remove(recipe.Marks, index) end
	end
	mark(recipe.Marks, { face = "Front", at = { side * 0.19, 0.08 }, size = { DRAWN.BlackEye.Card }, shade = "Skin", draw = "BlackEye", variant = if side < 0 then 1 else 2,
		t = { 0, 0.25, 0.55, 0.95 }, on = "skin", square = true })
	return recipe
end

-- Battering from a blunt weapon: heavy bruising and one short split in the skin.
local function battered(spots: { { any } }, split: { any }): Recipe
	local marks: { Mark } = {}
	for _, made in bruise(spots).Marks do
		table.insert(marks, made)
	end
	for _, made in wound({ split }).Marks do
		table.insert(marks, made)
	end
	-- drawn: the skin round the split is scraped
	mark(marks, { face = split[1], at = { split[2], split[3] }, size = { split[4] * DRAWN.Graze.Card }, turn = (split[5] or 0) + 20, shade = "Skin", draw = "Graze",
		variant = 1, t = { 0, 0.3, 0.6, 0.95 }, part = split[6], min = 1, on = "skin", square = true })
	return { Time = 1.6, Marks = marks }
end

-- Chest and hips: nothing is laid bare. Three gold bands are drawn across one after another, a wedge locks each, they turn verdigris and go.
-- Each runs from side to side in short stretches (left side two, front three, right side two), so that it follows the body, and thins out on the sides.
local BAND_TIME = 2.8 -- seconds, as long as a limb takes
local WRAP = 7
local WRAP_LOOK = { { 2, 0.62 }, { 1, 0.15 }, { 0, 0 }, { 0, 0 }, { 0, 0 }, { 1, 0.15 }, { 2, 0.62 } } -- { lowest quality, how clear }
local function boundTrunk(tall: number, bands: { { any } }): Recipe -- tall in studs
	local marks: { Mark } = {}
	for index, band in bands do
		local y, turn, belt = band[1], band[2], band[4]
		local starts = band[3] / BAND_TIME
		local least = if index == 1 then 0 else 1
		for stretch = 1, WRAP do
			local order = if index % 2 == 0 then WRAP - stretch else stretch - 1
			local first = starts + 0.13 * order / WRAP
			mark(marks, { face = "Front", at = { 0, y }, size = { 1, tall }, turn = turn, shade = "Stitch", shadeTo = "Glow", shift = { 0.68, 0.8 }, neon = true, mesh = "MendBand",
				thick = 0.035, wrap = stretch, still = true, belt = belt, from = if index % 2 == 0 then 1 else -1, t = { first, first + 0.13 / WRAP, 0.82, 0.97 }, go = "fade",
				alpha = WRAP_LOOK[stretch][2], min = math.max(least, WRAP_LOOK[stretch][1]) })
		end
		mark(marks, { face = "Front", at = { 0, y }, size = { tall * 0.9, tall * 2.35 }, square = true, turn = turn + 90, shade = "Stitch", shadeTo = "Glow", shift = { 0.68, 0.8 }, neon = true, mesh = "MendWedge",
			thick = 0.06, slide = 0.2, still = true, belt = belt, t = { starts + 0.1, starts + 0.17, 0.82, 0.97 }, go = "fade", min = least })
	end
	return { Time = BAND_TIME, Marks = marks }
end

-- { height on the part, degrees, start in seconds, place under a belt }
local function brokenTorso(): Recipe
	return boundTrunk(0.1, { { 0.02, -2, 0 }, { 0.24, -2, 0.42 }, { -0.2, -2, 0.84 } })
end

local function brokenCore(): Recipe
	return boundTrunk(0.06, { { 0.28, 0, 0, 0.3 }, { -0.28, 0, 0.5, 0.78 } })
end

-- One crack: a crooked dark line over a face. Gold light runs along it from its first point, the dark closes
-- behind the light, and the gold fades. points are { across, up } on a square face.
local function crack(marks: { Mark }, face: string, points: { { number } }, starts: number, ends: number, least: number)
	local pieces = #points - 1
	for piece = 1, pieces do
		local a, b = points[piece], points[piece + 1]
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local length = math.sqrt(dx * dx + dy * dy)
		local turn = math.deg(math.atan2(dy, dx))
		local lit = starts + (ends - starts) * (piece - 1) / pieces
		local done = starts + (ends - starts) * piece / pieces
		mark(marks, { face = face, at = { (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 }, size = { length * 1.05, 0.022 }, square = true, turn = turn, shade = "Crack",
			thick = 0.02, from = 1, t = { 0, 0.08, lit, done }, go = "shrink", min = least })
		mark(marks, { face = face, at = { (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 }, size = { length * 1.05, 0.03 }, square = true, turn = turn, shade = "Stitch", neon = true,
			thick = 0.026, grow = "across", from = -1, t = { lit, done, 0.74, 0.98 }, go = "fade", min = least })
	end
end

-- Skull: nothing is laid bare. Cracks show across the head and are sealed with gold light, brow first.
local function brokenHead(): Recipe
	local marks: { Mark } = {}
	crack(marks, "Front", { { -0.3, 0.5 }, { -0.16, 0.3 }, { -0.24, 0.12 }, { -0.02, -0.04 }, { 0.08, -0.3 } }, 0.16, 0.56, 0)
	crack(marks, "Front", { { -0.16, 0.3 }, { 0.08, 0.36 }, { 0.26, 0.22 } }, 0.3, 0.5, 1)
	crack(marks, "Top", { { -0.3, -0.5 }, { -0.12, -0.2 }, { -0.2, 0.08 }, { 0.06, 0.3 } }, 0.12, 0.44, 1)
	crack(marks, "Left", { { 0.5, 0.2 }, { 0.2, 0.28 }, { 0.02, 0.1 }, { -0.2, 0.16 } }, 0.24, 0.56, 2)
	crack(marks, "Right", { { -0.5, -0.05 }, { -0.2, 0.06 }, { 0.05, -0.1 } }, 0.34, 0.6, 2)
	crack(marks, "Back", { { 0.2, 0.5 }, { 0.05, 0.2 }, { 0.16, -0.05 } }, 0.3, 0.58, 2)
	asBlocks(marks, 0)
	-- drawn: one crack across the brow and one on each side of the skull, sealed with gold and fading to a pale line
	for index, spot in { { "Front", -0.08, 0.12, 0 }, { "Left", 0, 0.1, 1 }, { "Right", 0, 0.08, 2 } } :: { { any } } do
		local lead = (index - 1) * 0.08
		mark(marks, { face = spot[1], at = { spot[2], spot[3] }, size = { DRAWN.Crack.Card }, turn = (index - 1) * 70, shade = "Skin", draw = "Crack",
			variant = (index - 1) % DRAWN.Crack.Variants + 1, t = { 0, 0.2 + lead, 0.56 + lead, 0.96 }, min = spot[4], square = true })
	end
	return { Time = 2.2, Marks = marks }
end

-- Eyes: sight returns. The shadow over each eye lifts, a line of light opens across them, each eye gives one glint.
local function brokenEyes(): Recipe
	local marks: { Mark } = {}
	for side = -1, 1, 2 do
		local x = side * 0.19
		mark(marks, { face = "Front", at = { x, 0.1 }, size = { 0.22, 0.22 }, square = true, disc = true, shade = "Socket", alpha = 0.65, thick = 0.02,
			t = { 0, 0.1, 0.2, 0.62 }, go = "fade" })
		mark(marks, { face = "Front", at = { x, 0.1 }, size = { 0.1, 0.1 }, square = true, disc = true, shade = "Glow", neon = true, thick = 0.035, grow = "both",
			t = { 0.5, 0.6, 0.66, 0.92 }, go = "shrink" })
	end
	mark(marks, { face = "Front", at = { 0, 0.1 }, size = { 0.8, 0.02 }, square = true, shade = "Glow", neon = true, thick = 0.03, grow = "across", from = 0,
		t = { 0.22, 0.5, 0.58, 0.8 }, go = "fade", min = 1 })
	-- drawn: both eyes blackened; the old socket shadows only stand in for them
	for _, made in marks do
		if made.shade == "Socket" then made.blocks = true end
	end
	for index, side in { -1, 1 } do
		mark(marks, { face = "Front", at = { side * 0.19, 0.08 }, size = { DRAWN.BlackEye.Card }, shade = "Skin", draw = "BlackEye", variant = index,
			t = { 0, 0.2, 0.5, 0.9 }, square = true })
	end
	return { Time = 1.6, Marks = marks }
end

---------------------------------------------------------------------------
-- Anatomical injuries (Dec 17, approved by the user and the VFX critic): every region group x what made it
-- (cut, pierce, blunt) x tier (1 bruised, 2 wounded, 3 broken) has its own drawings (roblox/tools/injuries_v2,
-- previews wounds-v4 / wounds-v5). One spot per region. What shows depends on what covers the spot:
--   bare skin           the skin drawings (open and closed injuries)
--   drawn garment only  the cloth damage in the garment's colour, the open wounds through it, blood
--   a worn piece        that material's damage in the piece's colour (plate, mail, leather, cloth) and the
--                       wearer's blood on top, never tinted, so a hurt fighter reads as hurt in any armour
-- skin entries:  { drawing, variant, studs wide, across, up (studs), turn, drip, piece }   drip = blood runs from the lower lip, piece = instead of PIECE_SKIN's
-- worn entries:  { drawing, variant, share of a torso's width, across, up (shares), turn, tinted }   untinted = blood
---------------------------------------------------------------------------
local ANATOMY_SPOTS = { -- face, across, up (shares of the face), part, face width in studs (skin sizes are given in studs), body part it lies on instead of the region's own (a belt covers the whole LowerTorso, so a gut wound shows on the belly)
	Head = { "Front", 0.08, 0.3, 1, 1.2 }, Eyes = { "Front", -0.19, 0.08, 1, 1.2 }, Torso = { "Front", -0.15, 0.05, 1, 2 },
	Core = { "Front", 0.14, -0.3, 1, 2, "UpperTorso" }, Arm = { "Front", 0, 0, 1, 1 }, Leg = { "Front", 0, 0, 1, 1 },
}
-- worn damage is drawn for a torso; on other parts it is scaled and turned to lie along the limb
local WORN_FIT = { Head = { 1.3, 0 }, Eyes = { 1.1, 0 }, Torso = { 1, 0 }, Core = { 1, 0 }, Arm = { 1.5, 70 }, Leg = { 1.5, 70 } }
-- closed injuries (under the skin) only show on bare skin; the rest also show through a torn garment
local CLOSED = { Bruise = true, BlackEye = true, Ribs = true, Egg = true, Flank = true, Swollen = true, Closed = true, Graze = true }
-- drawings with one image (no closing and healed stages)
local SINGLE = { Closed = true, Open = true, Drip = true }
local T_WOUND = { 0, 0.25, 0.55, 0.95 } -- fresh, closing (stitched with verdigris), healed line, gone
local T_WORN = { 0, 0.25, 0.6, 0.9 } -- the damage to what is worn goes with the injury under it
local T_BLOOD = { 0, 0.12, 0.3, 0.45 } -- blood is the first thing Mend clears

-- Damage with real depth (WoundPieces, approved by the owner Dec 22): these take the place of the flat drawings below once
-- their meshes are in the place. Until then the drawings show as before.
-- worn: material -> cause -> what is built for tiers 1..3 { kind, studs long on a torso }; what is missing keeps its drawing
local PIECE_WORN = {
	cloth = { cut = { { "Cloth", 0.6 }, { "Cloth", 1.05 }, { "Cloth", 1.3 } }, pierce = { { "Cloth", 0.32 }, { "Cloth", 0.42 }, { "Cloth", 0.55 } } },
	leather = { cut = { { "Leather", 0.6 }, { "Leather", 1.05 }, { "Leather", 1.3 } }, pierce = { { "Leather", 0.32 }, { "Leather", 0.42 }, { "Leather", 0.55 } } },
	plate = { cut = { nil :: any, { "Plate", 1 }, { "Plate", 1.25 } }, pierce = { nil :: any, { "PlateHole", 0.34 }, { "PlateHole", 0.46 } } },
	mail = { cut = { nil :: any, { "Mail", 0.9 }, { "Mail", 1.15 } }, pierce = { nil :: any, { "Mail", 0.36 }, { "Mail", 0.48 } } },
}
for material, name in { cloth = "Cloth", leather = "Leather", plate = "Plate", mail = "Mail" } do
	PIECE_WORN[material].claw = { { "Claw" .. name, 0.75 }, { "Claw" .. name, 1.1 }, { "Claw" .. name, 1.35 } }
	PIECE_WORN[material].bite = { { "Bite" .. name, 0.6 }, { "Bite" .. name, 0.8 }, { "Bite" .. name, 1 } }
end
-- how damage lies on each region: share of its torso length, degrees
local PIECE_FIT = { Head = { 0.55, 14 }, Eyes = { 0.4, 10 }, Torso = { 1, 24 }, Core = { 0.55, -8 }, Arm = { 0.6, -30 }, Leg = { 0.62, 26 } }
-- skin drawings that become a flat ink line or dot: { kind, length as a share of the drawing's width }
local PIECE_SKIN: { [string]: { any } } = { Nick = { "Line", 0.7 }, Lac = { "Line", 0.85 }, Split = { "Line", 0.7 }, Skull = { "Line", 0.8 }, Slit = { "Dot", 0.28 }, Open = { "Line", 0.8 } }
-- skin drawings a ring of light draws together as they heal
local PIECE_RING = { Bruise = true, BlackEye = true, Egg = true, Ribs = true, Flank = true, Swollen = true, Closed = true }

local function anatomy(group: string, skin: { { any } }, worn: { [string]: { { any } } }, cause: string, tier: number): Recipe
	local spot = ANATOMY_SPOTS[group]
	local face, x, y, part, studs = spot[1], spot[2], spot[3], spot[4], spot[5]
	local fit = WORN_FIT[group]
	local marks: { Mark } = {}
	for material, list in worn do
		local built = PIECE_WORN[material] and PIECE_WORN[material][cause] and PIECE_WORN[material][cause][tier]
		if built then
			local lie = PIECE_FIT[group]
			mark(marks, { face = face, at = { x, y }, size = { 1 }, turn = lie[2], shade = "Skin", piece = built[1], long = built[2] * lie[1], t = T_WORN, part = part,
				wear = material, square = true })
		end
		for index, w in list do
			local blood = not w[7]
			mark(marks, { face = face, at = { x + w[4] * fit[1], y + w[5] * fit[1] }, size = { w[3] * fit[1] }, turn = (w[6] or 0) + fit[2], shade = "Skin",
				draw = w[1], variant = w[2], single = true, tint = if blood then nil else "worn", layer = index - 1, t = if blood then T_BLOOD else T_WORN,
				part = part, wear = material, square = true, min = if blood and w[1] == "Soak" then 2 else 0, flat = blood or built ~= nil })
		end
	end
	for index, k in skin do
		local size = k[3] / studs
		local at = { x + k[4] / studs, y + k[5] / studs }
		local built = k[8] or PIECE_SKIN[k[1]]
		if built then
			mark(marks, { face = face, at = at, size = { 1 }, turn = k[6], shade = "Skin", piece = built[1], long = math.min(k[3], studs) * built[2], t = T_WOUND, part = part,
				on = "bare", square = true })
		elseif PIECE_RING[k[1]] and (k :: any).ring ~= false then
			mark(marks, { face = face, at = at, size = { 1 }, shade = "Skin", piece = "Ring", long = math.min(k[3], studs) * 0.8, t = T_WOUND, part = part, on = "bare", square = true,
				min = 1, healing = true })
		end
		if k[1] then mark(marks, { face = face, at = at, size = { size }, turn = k[6], shade = "Skin", draw = k[1], variant = k[2], single = SINGLE[k[1]],
			layer = if CLOSED[k[1]] then index - 1 else 3 + index, t = T_WOUND, part = part, on = if CLOSED[k[1]] then "bare" else "open", square = true, flat = built ~= nil, faint = (k :: any).faint }) end
		if k[7] then
			-- two runs of blood hang from the lower lip, one long, one short; quality 1 and up
			for run = 1, 2 do
				local share = if run == 1 then 0.42 else 0.32
				mark(marks, { face = face, at = { at[1] + size * (if run == 1 then -0.1 else 0.14), at[2] - size * 0.04 }, size = { math.max(size * share, 0.07) },
					shade = "Skin", draw = "Drip", variant = (index + run) % 3 + 1, single = true, hang = true, layer = 6 + run, t = T_BLOOD, part = part,
					on = "bare", square = true, min = 1, flat = true }) -- fabric does not drip: runs show on bare skin only
			end
		end
	end
	for _, made in marks do
		made.host = spot[6]
	end
	return { Time = 2.4, Marks = marks } -- the thread needs 1.7 s after it lands (CloseAt)
end

local T, B = true, false -- worn entries: tinted with the piece, or blood
-- worn damage by material, cause and tier (identical for every region; scaled by WORN_FIT)
local WORN = {
	cut = {
		{ plate = { { "Scrape", 1, 0.4, 0, 0, 18, T } }, mail = { { "Scrape", 1, 0.35, 0, 0, 18, T } }, leather = { { "Scrape", 1, 0.35, 0, 0, 18, T } }, cloth = { { "Tear", 1, 0.25, 0, 0, 18, T } } },
		{ plate = { { "Rent", 1, 0.48, 0, 0, 18, T }, { "Seep", 1, 0.48, 0, 0, 18, B } }, mail = { { "Links", 1, 0.48, 0, 0, 18, T }, { "Seep", 1, 0.48, 0, 0, 18, B } },
			leather = { { "Hide", 1, 0.48, 0, 0, 18, T }, { "Seep", 1, 0.48, 0, 0, 18, B } },
			cloth = { { "Soak", 1, 0.38, 0, -0.03, 0, B }, { "Tear", 1, 0.45, 0, 0, 18, T }, { "Seep", 1, 0.45, 0, 0, 18, B } } },
		{ plate = { { "RentWide", 1, 0.52, 0, 0, 18, T }, { "Seep", 1, 0.52, 0, 0, 18, B }, { "Seep", 1, 0.4, 0.05, -0.025, 14, B } },
			mail = { { "Soak", 1, 0.45, 0, -0.04, 0, B }, { "Links", 1, 0.58, 0, 0, 18, T }, { "Seep", 1, 0.55, 0, 0, 18, B } },
			leather = { { "Soak", 1, 0.45, 0, -0.04, 0, B }, { "Hide", 2, 0.52, 0, 0, 18, T }, { "Seep", 1, 0.52, 0, 0, 18, B } },
			cloth = { { "Soak", 2, 0.58, 0, -0.04, 0, B }, { "Tear", 2, 0.52, 0, 0, 18, T }, { "Seep", 1, 0.52, 0, 0, 18, B } } },
	},
	pierce = {
		{ plate = { { "Pock", 1, 0.25, 0, 0, -20, T } }, mail = { { "Pock", 1, 0.22, 0, 0, -20, T } }, leather = { { "HideHole", 1, 0.22, 0, 0, 0, T } }, cloth = { { "TearHole", 1, 0.18, 0, 0, 0, T } } },
		{ plate = { { "Punct", 1, 0.28, 0, 0, 0, T }, { "Seep", 2, 0.28, 0, -0.01, 0, B } }, mail = { { "Links", 2, 0.28, 0, 0, 0, T }, { "Seep", 2, 0.28, 0, -0.01, 0, B } },
			leather = { { "HideHole", 1, 0.31, 0, 0, 0, T }, { "Seep", 2, 0.22, 0, -0.005, 0, B } },
			cloth = { { "Soak", 1, 0.3, 0, -0.025, 0, B }, { "TearHole", 1, 0.22, 0, 0, 0, T }, { "Seep", 2, 0.22, 0, -0.005, 0, B } } },
		{ plate = { { "Punct", 2, 0.35, 0, 0, 0, T }, { "Seep", 2, 0.35, 0, -0.01, 0, B } },
			mail = { { "Soak", 1, 0.35, 0, -0.03, 0, B }, { "Links", 2, 0.38, 0, 0, 0, T }, { "Seep", 2, 0.38, 0, -0.01, 0, B } },
			leather = { { "Soak", 1, 0.38, 0, -0.03, 0, B }, { "HideHole", 1, 0.38, 0, 0, 0, T }, { "Seep", 2, 0.28, 0, -0.005, 0, B } },
			cloth = { { "Soak", 2, 0.48, 0, -0.035, 0, B }, { "TearHole", 1, 0.28, 0, 0, 0, T }, { "Seep", 2, 0.28, 0, -0.005, 0, B } } },
	},
	blunt = {
		{ plate = { { "Dent", 1, 0.28, 0, 0, 0, T } }, mail = { { "Dent", 1, 0.2, 0, 0, 0, T } }, leather = { { "Scuff", 1, 0.38, 0, 0, -10, T } }, cloth = { { "Scuff", 1, 0.38, 0, 0, -10, T } } },
		{ plate = { { "Dent", 1, 0.42, 0, 0, 0, T } }, mail = { { "Dent", 1, 0.3, 0, 0, 0, T } }, leather = { { "Crush", 1, 0.38, 0, 0, -10, T } },
			cloth = { { "Crush", 1, 0.38, 0, 0, -10, T }, { "Soak", 1, 0.22, 0.025, 0, 0, B } } },
		{ plate = { { "DentCrack", 1, 0.48, 0, 0, 0, T }, { "Seep", 2, 0.25, -0.025, -0.015, 10, B } },
			mail = { { "Dent", 1, 0.35, 0, 0, 0, T }, { "Links", 2, 0.25, 0.025, 0.01, 0, T }, { "Seep", 2, 0.25, 0.025, 0, 0, B } },
			leather = { { "Crush", 1, 0.43, 0, 0, -10, T }, { "Soak", 1, 0.3, 0, -0.02, 0, B }, { "Hide", 1, 0.25, 0, 0, 30, T }, { "Seep", 1, 0.25, 0, 0, 30, B } },
			cloth = { { "Crush", 1, 0.43, 0, 0, -10, T }, { "Soak", 2, 0.45, 0, -0.025, 0, B } } },
	},
}

-- A stab in the face is one thin slanted line on a cheek: dots above the eyes read as a second pair of eyebrows. The one of
-- the Head and the one of the Eyes lie at different heights and slants, so that together they never make a pair.
local FACE_STAB = { "Line", 0.85 }

-- the skin drawings by region group, cause and tier (wounds-v4 chart)
local SKIN = {
	Head = {
		cut = { { { "Nick", 1, 0.55, 0, 0, -12 } }, { { "Lac", 2, 0.5, 0, 0, -10, true } }, { { "Skull", 1, 0.62, 0, 0, -8, true } } },
		pierce = { { { "Slit", 1, 0.18, 0.2, -0.64, -32, false, FACE_STAB } }, { { "Slit", 1, 0.34, 0.2, -0.64, -32, true, FACE_STAB } }, { { "Skull", 2, 0.62, 0, 0, 30, true } } },
		blunt = { { { "Egg", 1, 0.56, 0, -0.14, 0 } }, { { "Egg", 1, 0.56, 0, -0.14, 0 }, { "Split", 1, 0.4, 0, 0, -6, true } }, { { "Skull", 3, 0.66, 0, 0, 0, true } } },
	},
	Eyes = {
		cut = { { { "Nick", 1, 0.5, 0, 0.15, -8 } }, { { "BlackEye", 1, 0.54, 0, -0.02, 0 }, { "Lac", 2, 0.3, 0, 0.15, -8, true } }, { { "Swollen", 1, 0.62, 0, -0.03, 0 } } },
		pierce = { { { "Slit", 1, 0.14, -0.1, -0.2, 58, false, FACE_STAB } }, { { "BlackEye", 1, 0.54, 0, -0.02, 0 }, { "Slit", 1, 0.22, -0.1, -0.2, 58, true, FACE_STAB } }, { { "Swollen", 1, 0.62, 0, -0.03, 0 } } },
		blunt = { { { "BlackEye", 1, 0.54, 0, -0.02, 0 } }, { { "BlackEye", 2, 0.58, 0, -0.02, 0 }, { "Split", 1, 0.24, 0, 0.17, 0, true } }, { { "Swollen", 1, 0.62, 0, -0.03, 0 } } },
	},
	Torso = {
		cut = { { { "Nick", 1, 0.6, 0, 0, 24 } }, { { "Lac", 1, 0.95, 0.15, 0, 24, true } }, { { "Ribs", 2, 0.95, 0, -0.1, 8 }, { "Lac", 1, 0.95, 0.15, 0, 24, true } } },
		pierce = { { { "Slit", 1, 0.22, 0, 0, 10 } }, { { "Slit", 1, 0.42, 0, 0, 10, true } }, { { "Ribs", 2, 0.95, 0, -0.1, 8 }, { "Slit", 1, 0.42, 0, 0, 10, true } } },
		blunt = { { { "Ribs", 1, 0.9, 0, -0.05, 8 } }, { { "Ribs", 1, 0.9, 0, -0.05, 8 }, { "Graze", 1, 0.6, 0.05, 0.05, 20 } }, { { "Ribs", 2, 1.0, 0, -0.05, 8 } } },
	},
	Core = {
		cut = { { { "Nick", 1, 0.6, 0, 0, -16 } }, { { "Lac", 1, 0.95, 0, 0, -16, true } }, { { "Flank", 1, 1.1, 0, -0.02, -6 }, { "Lac", 1, 0.95, 0, 0, -16, true } } },
		pierce = { { { "Slit", 1, 0.22, 0, 0, 0 } }, { { "Slit", 1, 0.42, 0, 0, 0, true } }, { { "Flank", 1, 1.1, 0, -0.02, -6 }, { "Slit", 1, 0.42, 0, 0, 0, true } } },
		blunt = { { { "Bruise", 1, 0.6, 0, 0, 0 } }, { { "Flank", 1, 1.0, 0, 0, -6 } }, { { "Flank", 1, 1.15, 0, 0, -6 }, { "Bruise", 2, 0.6, -0.15, 0.05, 0 } } },
	},
	Arm = {
		cut = { { { "Nick", 1, 0.62, 0, 0, 70 } }, { { "Lac", 1, 0.85, 0, 0, 78, true } }, { { "Open", 1, 0.85, 0, 0, 90, true } } },
		pierce = { { { "Slit", 1, 0.2, 0, 0, 80 } }, { { "Slit", 2, 0.4, 0, 0, 80, true } }, { { "Open", 2, 0.9, 0, 0, 90, true } } },
		blunt = { { { "Bruise", 1, 0.55, 0, 0, 0 }, { "Graze", 1, 0.6, 0, 0.05, 80 } }, { { "Split", 1, 0.5, 0, 0, 80, true } }, { { "Closed", 1, 1.25, 0, 0, 90 } } },
	},
}
SKIN.Leg = {
	cut = SKIN.Arm.cut,
	pierce = SKIN.Arm.pierce,
	blunt = { { { "Bruise", 2, 0.55, 0, 0, 0 }, { "Graze", 2, 0.6, 0, 0.05, 80 } }, SKIN.Arm.blunt[2], SKIN.Arm.blunt[3] },
}

-- Claws and teeth: one flat ink mark at { studs long, across, up, degrees }, with a bruise under the worst bite. No drawing stands behind them.
local CREATURE = {
	Head = { claw = { 0.7, 0.18, -0.55, -62 }, bite = { 0.52, 0.2, -0.68, -12 } },
	Eyes = { claw = { 0.62, -0.02, -0.12, 62 }, bite = { 0.46, -0.06, -0.42, 14 } },
	Torso = { claw = { 1.15, 0.12, 0, 28 }, bite = { 0.95, 0.12, 0, 14 } },
	Core = { claw = { 1, 0, 0, -20 }, bite = { 0.85, 0, 0, -8 } },
	Arm = { claw = { 0.85, 0, 0, 62 }, bite = { 0.72, 0, 0, 82 } },
	Leg = { claw = { 0.9, 0, 0, 58 }, bite = { 0.76, 0, 0, 84 } },
}
local BY_TIER = { 0.72, 0.88, 1 } -- how large, for tiers 1..3
WORN.claw, WORN.bite = WORN.cut, WORN.pierce
for group, list in CREATURE do
	for cause, k in list do
		local tiers = {}
		for tier = 1, 3 do
			local long = k[1] * BY_TIER[tier]
			-- one piece as long as given: { drawing (none), variant, studs, across, up, degrees, blood, piece }
			local skin = { { false, 1, long, k[2], k[3], k[4], false, { if cause == "claw" then "ClawSkin" else "BiteSkin", 1 } } } :: { any }
			if tier == 3 and cause == "bite" and group ~= "Eyes" then table.insert(skin, 1, { "BlackEye", 1, long * 1.95, k[2], k[3], k[4], ring = false, faint = 0.5 }) end -- a soft ring just inside the teeth (the ring drawing of the black eye), pale in the middle; it only ever fades
			tiers[tier] = skin
		end
		(SKIN :: any)[group][cause] = tiers
	end
end

local function anatomyAll(): { [string]: { [string]: Recipe } }
	local all: { [string]: { [string]: Recipe } } = {}
	for group, causes in SKIN do
		local byKey: { [string]: Recipe } = {}
		for cause, tiers in causes do
			for tier, skin in tiers do
				byKey[cause .. tier] = anatomy(group, skin, WORN[cause][tier], cause, tier)
			end
		end
		all[group] = byKey
	end
	return all
end

local MEND = {
	-- shades: a key of ElysiumTheme.Color, a Color3, or "Skin" (the part's own colour)
	Creature = { claw = "cut", bite = "pierce" }, -- causes whose marks need the meshes of the set "Creature", and what they are shown as without them
	Shades = {
		Bone = Color3.fromRGB(226, 216, 196),
		Muscle = "Health",
		MuscleDark = Color3.fromRGB(110, 28, 34),
		Wound = Color3.fromRGB(96, 14, 20),
		WoundEdge = Color3.fromRGB(168, 62, 58),
		Scar = Color3.fromRGB(232, 200, 186),
		Stitch = "Gold",
		Bruise = Color3.fromRGB(74, 46, 84),
		BruiseDeep = Color3.fromRGB(44, 28, 58),
		BruiseEdge = Color3.fromRGB(118, 108, 66), -- the yellow-green of a bruise on its way out
		Crack = Color3.fromRGB(40, 24, 22),
		Rent = Color3.fromRGB(22, 18, 18), -- the gap of a cut through armour
		Burr = Color3.fromRGB(214, 208, 196), -- raised bright metal round a rent
		Dent = Color3.fromRGB(26, 22, 22),
		DentLight = Color3.fromRGB(236, 230, 218),
		Glow = "Verdigris",
		Socket = Color3.fromRGB(28, 16, 18),
	},
	Stagger = 0.18, -- seconds between regions when several mend at once
	-- Drawn injuries (roblox/assets/injuries, made by roblox/tools/injuries): the drawings are packed into
	-- sheets of Grid x Grid cells (atlas.py); Sheets holds the uploaded sheets' asset ids and Images says where
	-- each drawing sits (sheet, column, row from the top left). While Sheets[1] is 0 the block marks stand in.
	-- Lift = studs the lowest card lies off the surface. FlipU / FlipV turn the cell walk round if a face
	-- shows the sheet mirrored.
	-- DarkSkin: bare skin below this luminance gets its marks tinted by Tint, scaled down with the skin (darker, desaturated) so wounds,
	-- bruises and scars darken dark skin instead of reading as pink or bright lines (VFX critic, Dec 17).
	-- Layer = studs each further drawing lies higher. A drawing follows the surface: where that bends by more than Bend studs under it, it is cut into
	-- at most Strips by Rows tiles (by quality level). Drawn = share of its cell a drawing fills, MostProud = studs a strip may rise to clear a ledge.
	Drawn = { Lift = 0.016, Layer = 0.004, Bend = 0.012, Strips = { [0] = 1, 3, 4, 5 }, Rows = { [0] = 1, 2, 3, 4 }, Drawn = 0.7, MostProud = 0.018, Thick = 0.02, Fade = 0.08, Grid = 4, FlipU = false, FlipV = false,
		DarkSkin = { Below = 0.5, Tint = Color3.fromRGB(150, 128, 124), Better = Color3.fromRGB(168, 138, 186) },
		-- every other skin mark is multiplied by this: keeps the ink marks grey-plum, never tan
		SkinTint = Color3.fromRGB(214, 204, 214) },
	-- InjurySheet1..8 (v2 to v5 drawings, Dec 17); 0 until the installer uploads them. Their normal and roughness
	-- maps (InjurySheet<N>_n / _r) wait for the PBR cards.
	-- Damage with real depth (WoundPieces). Shapes come from WoundPieceData; lengths below are shares of the damage's own length unless they say studs.
	Pieces = {
		Folder = "WoundPieceMeshes", -- in ReplicatedStorage (not the module WoundPieces): one MeshPart per entry of WoundPieceData, built by the installer; without it the drawings stand in
		-- Edge = the raised border (Sink = share of its height it goes down when shut; more on armour, whose damage sits off the surface), Hole = the layer seen through it (Inside = its colour, else the skin's), Lighten = torn metal is brighter, Ink = the flat mark on skin (Share of the length, Up from the lower edge)
		-- Material: none = SmoothPlastic. Fabric and Leather are painted over in this game (their own brown shows through any tint)
		Kinds = {
			Cloth = { Edge = "TornClothEdge", Hole = "TornClothHole", Flap = "TornClothFlap", Ink = "InjuryInkLine", InkShare = 0.32, InkUp = 0.1, Stitches = true },
			Leather = { Edge = "TornLeatherEdge", Sink = 1.4, Hole = "TornLeatherHole", Inside = Color3.fromRGB(40, 31, 27), Flap = "TornLeatherFlap", Stitches = true },
			-- under leather lies a dark lining, not skin; burst rings show the dark padding under them, not skin
			Mail = { Edge = "TornLeatherEdge", Sink = 1.4, Hole = "TornLeatherHole", Inside = Color3.fromRGB(30, 27, 28), Stitches = true },
			Plate = { Edge = "SplitPlateEdge", Sink = 1.35, Material = Enum.Material.Metal, Lighten = 0.25, Stitches = true },
			PlateHole = { Edge = "StabbedPlate", Material = Enum.Material.Metal, Lighten = 0.25, Stitches = true, Reach = 0.16 },
			Line = { Ink = "InjuryInkLine", Stitches = true, Reach = 0.035 },
			Dot = { Ink = "InjuryInkDot", Stitches = true, Reach = 0.25 },
			Ring = { Ring = true },
			-- what claws and teeth leave. Set = the meshes that came in together, Stitch = share of the usual number of stitches, Over = how far one reaches past the edge
			ClawCloth = { Set = "Creature", Edge = "ClawedClothEdge", Hole = "ClawedClothHole", Ink = "InjuryClawHairline", Stitches = true, Stitch = 1.5, Over = 0.035 },
			ClawLeather = { Set = "Creature", Edge = "ClawedLeatherEdge", Sink = 1.4, Hole = "ClawedLeatherHole", Inside = Color3.fromRGB(40, 31, 27), Stitches = true, Stitch = 1.5, Over = 0.035 },
			ClawMail = { Set = "Creature", Edge = "ClawedMailEdge", Sink = 1.4, Lighten = 0.7, Hole = "ClawedLeatherHole", Inside = Color3.fromRGB(15, 13, 14), Stitches = true, Stitch = 1.5, Over = 0.035 },
			ClawPlate = { Set = "Creature", Edge = "ClawedPlateEdge", Sink = 1.35, Material = Enum.Material.Metal, Lighten = 0.25, Stitches = true, Stitch = 1.5, Over = 0.035 },
			ClawSkin = { Set = "Creature", Ink = "InjuryClawInk", Stitches = true, Stitch = 1.5, Over = 0.035 },
			BiteCloth = { Set = "Creature", Edge = "BittenClothEdge", Hole = "BittenClothHole", Stitches = true, Stitch = 1.5, Over = 0.02 },
			BiteLeather = { Set = "Creature", Edge = "BittenLeatherEdge", Sink = 1.4, Hole = "BittenLeatherHole", Inside = Color3.fromRGB(40, 31, 27), Stitches = true, Stitch = 1.5, Over = 0.02 },
			BiteMail = { Set = "Creature", Edge = "BittenMailEdge", Sink = 1.4, Lighten = 0.7, Hole = "BittenLeatherHole", Inside = Color3.fromRGB(15, 13, 14), Stitches = true, Stitch = 1.5, Over = 0.02 },
			BitePlate = { Set = "Creature", Edge = "BittenPlateEdge", Sink = 1.35, Material = Enum.Material.Metal, Lighten = 0.25, Stitches = true, Stitch = 1.5, Over = 0.02 },
			BiteSkin = { Set = "Creature", Ink = "InjuryBiteInk", Ring = true, RingFrom = 1.45, RingTo = 1.2 }, -- one ring closes round it and stays clear of the teeth marks: a thread per tooth would be a comb
		} :: { [string]: any },
		Time = { -- seconds after the thread lands
			Run = 0.42, Shut = { 0.12, 0.62 }, Flash = 0.68, FlashWide = 0.12, Cool = { 0.72, 0.98 }, Sink = { 1.15, 1.7 }, Gone = { 0.85, 1.25 }, HoleGone = { 0.5, 0.64 }, FlapGone = { 0.5, 0.75 }, Ring = { 0.05, 0.85 },
		},
		Settle = "Verdigris", HotWhite = 0.25,
		Ink = Color3.fromRGB(38, 24, 28), InkDark = 0.85, InkBehind = 0.026, InkBlack = { Below = 0.4, Share = 0.85 }, -- on skin darker than Below the ink goes this far to black, or it is lost there
		InkBehindTear = Color3.fromRGB(16, 15, 17), -- no skin mixed in, dry or wet: against the shaded skin it would turn red-brown
		InkLift = 0.014, Scar = 0.22, HoleShade = 0.4, HoleCloth = 0.45, -- skin behind torn cloth lies in its shade: this far to the cloth's colour, then to black
		RimLight = 0.28, RimDown = 0.016, RimUnder = 0.02, -- on skin darker than InkBlack.Below creature marks get a lighter rim along their lower side: how light, studs down, studs under the ink
		 EdgeSink = 0.85,
		Stitches = { [0] = 3, 5, 6, 8 }, StitchGap = 0.1, StitchSpread = 0.84, StitchOver = 0.07, StitchThick = 0.021, StitchWide = 0.082, StitchLean = 10, StitchVary = 0.15, -- Gap, Thick and Wide in studs: short damage gets fewer
		SinkDeep = 0.03, -- studs
		-- in the sea and just out of it: worn edges go dark (share left of their colour) and shine a little, ink on skin is washed out (share left), a flap floats out (radians)
		Wet = {
			under = { Cloth = 0.72, Shine = 0, Ink = 0.72, Float = 0.95 },
			soaked = { Cloth = 0.6, Shine = 0.04, Ink = 0.82, Float = 0 },
		} :: { [string]: any },
		FlapFrom = 1, FlapTurn = 2.9, FlapLift = 0.03, -- Turn in radians
		Lamps = 6, LampFrom = 2, LampRange = 4, LampLight = 0.3, Needle = 0.035, NeedleSoft = 0.35, NeedleUp = 0.07, -- lights alive at once on this client, all without shadows; studs
		Lift = 0.012, -- studs off the surface
		CoverLeast = 0.35, -- half width a worn piece needs, as a share of the damage's length, to be what is torn
		Overlaid = { Steps = 5, Under = 0.06, Rough = 15, Skin = 1.2, Hidden = 1.6, Bare = 4, Proud = 4, Other = 0.8, Unlike = 0.3, Away = 0.003, Tall = 0.2, Enough = 0.8, Smaller = { 0.85, 0.7 }, Cross = 5, --[[ Rough = what armour that is not one flat plane under the mark counts, per stud it is off on average; Skin = what a place on bare skin between armour counts, Hidden = what is added if the armour covers all of the mark there, Bare = what a spot past the armour's edge counts, Proud = what the one highest or deepest spot counts, per stud; Other = what a spot of another material or colour counts, Unlike = how different that colour is (red, green and blue together); Away = what each further place of Clear costs; Tall = studs to each side from which a mark is looked at in five rows; Enough = share in the way that is let be, else the mark is made Smaller ]] Hang = { UpperTorso = "Head" } }, -- Hang = pieces of another body part that hang over this one (the cape of a hood); points looked at each side of the middle of a tear for a strap on top; studs a piece may lie below the torn one and still count
		DrawnShade = 0.28, -- drawn garments and painted armour are darker than their tint (the drawing has its own shading): torn edges on them are taken this far to black
		-- damage takes the colour of the armour where it lies (ArmourSurface.skin). Red cloth frays grey (Red = how much redder than its other colours, Padding = how far to Pad), or it would look like open flesh; Metal = how grey bare metal is; what shows through is the piece's own colour taken Inside to Dark
		Spot = { Red = 0.1, Padding = 0.7, Pad = Color3.fromRGB(126, 118, 108), Metal = 0.7, Dark = Color3.fromRGB(20, 19, 21), Inside = 0.86 },
		CurveRound = 6, -- how square armour meshes are across: 2 = a round tube, more = a flat front with rounded sides (fitted to the blocky bodies)
		CurveMost = 0.95, -- how near the side of a curved piece damage still follows it (share of its half width)
		Flip = { Core = true, RightArm = true, LeftLeg = true }, -- regions whose split metal lies the other way round, so that neighbours do not show one outline twice; not for pieces with a Flap, which would hang upward
		Beside = { Torso = "Core", Core = "Torso" }, -- regions that lie against each other: the second one hurt keeps clear of the first (Overlaid.Cross = how much that counts)
		Low = { Head = true, Eyes = true }, -- regions that strands reach from below
		Spare = 24, -- unused copies kept of each piece
		Warm = { InjuryInkLine = 12, InjuryInkDot = 6, GoldStitch = 24, GoldRing = 4, TornClothEdge = 6, TornClothHole = 6, TornClothFlap = 6, TornLeatherEdge = 6, TornLeatherHole = 6, TornLeatherFlap = 4, SplitPlateEdge = 4, StabbedPlate = 3 }, -- copies made ahead, one a quiet frame
	},
	Sheets = { 75559387983694, 77843934621131, 136346363578823, 87304621428924, 80978553325741, 79570692131571, 119083019224869, 85729940060808, 91453866744016, 97762661832342 },
	Images = {
		BlackEye1_Closing = { 1, 0, 0 }, BlackEye1_Fresh = { 1, 1, 0 }, BlackEye1_Healed = { 1, 2, 0 }, BlackEye2_Closing = { 1, 3, 0 },
		BlackEye2_Fresh = { 1, 0, 1 }, BlackEye2_Healed = { 1, 1, 1 }, Bruise1_Closing = { 1, 2, 1 }, Bruise1_Fresh = { 1, 3, 1 },
		Bruise1_Healed = { 1, 0, 2 }, Bruise2_Closing = { 1, 1, 2 }, Bruise2_Fresh = { 1, 2, 2 }, Bruise2_Healed = { 1, 3, 2 },
		Bruise3_Closing = { 1, 0, 3 }, Bruise3_Fresh = { 1, 1, 3 }, Bruise3_Healed = { 1, 2, 3 }, Closed1 = { 1, 3, 3 },
		Crack1_Closing = { 2, 0, 0 }, Crack1_Fresh = { 2, 1, 0 }, Crack1_Healed = { 2, 2, 0 }, Crack2_Closing = { 2, 3, 0 },
		Crack2_Fresh = { 2, 0, 1 }, Crack2_Healed = { 2, 1, 1 }, Crush1 = { 2, 2, 1 }, Dent1 = { 2, 3, 1 },
		DentCrack1 = { 2, 0, 2 }, Drip1 = { 2, 1, 2 }, Drip2 = { 2, 2, 2 }, Drip3 = { 2, 3, 2 },
		Egg1_Closing = { 2, 0, 3 }, Egg1_Fresh = { 2, 1, 3 }, Egg1_Healed = { 2, 2, 3 }, Flank1_Closing = { 2, 3, 3 },
		Flank1_Fresh = { 3, 0, 0 }, Flank1_Healed = { 3, 1, 0 }, Graze1_Closing = { 3, 2, 0 }, Graze1_Fresh = { 3, 3, 0 },
		Graze1_Healed = { 3, 0, 1 }, Graze2_Closing = { 3, 1, 1 }, Graze2_Fresh = { 3, 2, 1 }, Graze2_Healed = { 3, 3, 1 },
		Hide1 = { 3, 0, 2 }, Hide2 = { 3, 1, 2 }, HideHole1 = { 3, 2, 2 }, Lac1_Closing = { 3, 3, 2 },
		Lac1_Fresh = { 3, 0, 3 }, Lac1_Healed = { 3, 1, 3 }, Lac2_Closing = { 3, 2, 3 }, Lac2_Fresh = { 3, 3, 3 },
		Lac2_Healed = { 4, 0, 0 }, Links1 = { 4, 1, 0 }, Links2 = { 4, 2, 0 }, Nick1_Closing = { 4, 3, 0 },
		Nick1_Fresh = { 4, 0, 1 }, Nick1_Healed = { 4, 1, 1 }, Open1 = { 4, 2, 1 }, Open2 = { 4, 3, 1 },
		Pock1 = { 4, 0, 2 }, Punct1 = { 4, 1, 2 }, Punct2 = { 4, 2, 2 }, Rent1 = { 4, 3, 2 },
		Rent2 = { 4, 0, 3 }, RentWide1 = { 4, 1, 3 }, Ribs1_Closing = { 4, 2, 3 }, Ribs1_Fresh = { 4, 3, 3 },
		Ribs1_Healed = { 5, 0, 0 }, Ribs2_Closing = { 5, 1, 0 }, Ribs2_Fresh = { 5, 2, 0 }, Ribs2_Healed = { 5, 3, 0 },
		Scrape1 = { 5, 0, 1 }, Scuff1 = { 5, 1, 1 }, Seep1 = { 5, 2, 1 }, Seep2 = { 5, 3, 1 },
		Skull1_Closing = { 5, 0, 2 }, Skull1_Fresh = { 5, 1, 2 }, Skull1_Healed = { 5, 2, 2 }, Skull2_Closing = { 5, 3, 2 },
		Skull2_Fresh = { 5, 0, 3 }, Skull2_Healed = { 5, 1, 3 }, Skull3_Closing = { 5, 2, 3 }, Skull3_Fresh = { 5, 3, 3 },
		Skull3_Healed = { 6, 0, 0 }, Slash1_Closing = { 6, 1, 0 }, Slash1_Fresh = { 6, 2, 0 }, Slash1_Healed = { 6, 3, 0 },
		Slash2_Closing = { 6, 0, 1 }, Slash2_Fresh = { 6, 1, 1 }, Slash2_Healed = { 6, 2, 1 }, Slash3_Closing = { 6, 3, 1 },
		Slash3_Fresh = { 6, 0, 2 }, Slash3_Healed = { 6, 1, 2 }, Slit1_Closing = { 6, 2, 2 }, Slit1_Fresh = { 6, 3, 2 },
		Slit1_Healed = { 6, 0, 3 }, Slit2_Closing = { 6, 1, 3 }, Slit2_Fresh = { 6, 2, 3 }, Slit2_Healed = { 6, 3, 3 },
		Soak1 = { 7, 0, 0 }, Soak2 = { 7, 1, 0 }, Split1_Closing = { 7, 2, 0 }, Split1_Fresh = { 7, 3, 0 },
		Split1_Healed = { 7, 0, 1 }, Stab1_Closing = { 7, 1, 1 }, Stab1_Fresh = { 7, 2, 1 }, Stab1_Healed = { 7, 3, 1 },
		Stab2_Closing = { 7, 0, 2 }, Stab2_Fresh = { 7, 1, 2 }, Stab2_Healed = { 7, 2, 2 }, Swollen1_Closing = { 7, 3, 2 },
		Swollen1_Fresh = { 7, 0, 3 }, Swollen1_Healed = { 7, 1, 3 }, Tear1 = { 7, 2, 3 }, Tear2 = { 7, 3, 3 },
		TearHole1 = { 8, 0, 0 },
	} :: { [string]: { number } },
	-- Softer bruises, swellings, grazes and dents (tools/injuries_v3/paint.py writes these lines). Used instead of the drawing of the same name as soon as
	-- their sheets are uploaded (Sheets 9 and 10, 0 until then). The fourth number = size of the cell beside the old ones: these fill theirs. Two stages: the second fades.
	Better = {
		Bruise1_Fresh = { 9, 0, 0, 0.500 }, Bruise1_Closing = { 9, 1, 0, 0.500 }, Bruise2_Fresh = { 9, 2, 0, 0.438 }, Bruise2_Closing = { 9, 3, 0, 0.438 },
		Bruise3_Fresh = { 9, 0, 1, 0.479 }, Bruise3_Closing = { 9, 1, 1, 0.479 }, BlackEye1_Fresh = { 9, 2, 1, 0.459 }, BlackEye1_Closing = { 9, 3, 1, 0.459 },
		BlackEye2_Fresh = { 9, 0, 2, 0.475 }, BlackEye2_Closing = { 9, 1, 2, 0.475 }, Swollen1_Fresh = { 9, 2, 2, 0.469 }, Swollen1_Closing = { 9, 3, 2, 0.469 },
		Egg1_Fresh = { 9, 0, 3, 0.415 }, Egg1_Closing = { 9, 1, 3, 0.415 }, Ribs1_Fresh = { 9, 2, 3, 0.769 }, Ribs1_Closing = { 9, 3, 3, 0.769 },
		Ribs2_Fresh = { 10, 0, 0, 0.775 }, Ribs2_Closing = { 10, 1, 0, 0.775 }, Flank1_Fresh = { 10, 2, 0, 0.715 }, Flank1_Closing = { 10, 3, 0, 0.715 },
		Graze1_Fresh = { 10, 0, 1, 0.517 }, Graze1_Closing = { 10, 1, 1, 0.517 }, Graze2_Fresh = { 10, 2, 1, 0.599 }, Graze2_Closing = { 10, 3, 1, 0.599 },
		Closed1 = { 10, 0, 2, 0.678 }, Dent1 = { 10, 1, 2, 0.481 }, DentCrack1 = { 10, 2, 2, 0.498 }, Scuff1 = { 10, 3, 2, 0.579 },
		Crush1 = { 10, 0, 3, 0.467 },
	} :: { [string]: { number } },
	-- body parts whose visible surface is another part of the character: marks are laid on that one when it is there
	Shells = { Head = "ElysiumHeadShell" }, -- RaceBodies hides the real Head and draws the face on this shell
	-- parts that are round, not boxes: marks on their sides are wrapped onto the curve (value = radius as a share of half the part's depth)
	Round = { Head = 1, ElysiumHeadShell = 1 },
	RoundLimit = 0.92, -- how far round towards the silhouette a mark may sit (sine of the angle)
	-- bands round a broken trunk: Round = studs they run on along each side, Inner = where the front stops being flat (share of its half width),
	-- Belt = armour slot they keep clear of, BeltLeast = how wide a piece in it must be (share of the body), Room = least share left under it,
	-- Pair = studs under it that two bands need
	Wrap = { Round = 0.3, Inner = 0.55, Belt = "Belt", BeltLeast = 0.5, Room = 0.25, Pair = 0.3, Look = { -0.36, -0.18, 0, 0.18, 0.36 }, Middle = { 0 } }, -- Look = where along the front the highest point is looked for
	MaxMarks = 128, -- marks alive at once on this client; further recipes wait out
	-- Worn armour, found on any character without naming a single item. A piece is any BasePart inside one of
	-- Models that carries the attribute BodyPart (the body part it is fixed to). What it is made of is read, in
	-- this order, from: its attribute InjuryLook ("plate" | "soft" | "none"), its attribute ArmorStyle through
	-- Styles, its attribute ArmorSlot through Slots, else Default. "none" = the piece is ignored (straps, trim).
	-- Attribute InjuryLift (studs) overrides how far a mark stands off the limb's surface on that piece.
	Armour = {
		Models = { "ElysiumArmor" },
		Styles = { cloth = "soft", leather = "soft", mail = "plate", plate = "plate" },
		-- what a piece is made of for the anatomical damage drawings (attribute InjuryMaterial overrides): plate | mail | leather | cloth
		Materials = { cloth = "cloth", leather = "leather", mail = "mail", plate = "plate" },
		Slots = { Underarmor = "soft" },
		Default = "plate",
		OpenNear = 0.13, -- studs round a small mark that are looked at for it
		OpenMost = 0.2, -- share of a mark that may lie over an opening in the armour; more, and it lies on the skin behind it
		Close = 0.004, -- the same where the piece's own shape is known (ArmourSurface): its heights are already the highest near each point
		Gap = 0.025, -- studs a mark sits off a piece (0.01 z-fought with the piece at a distance: the flicker)
		WornLighten = 0.1, -- dents, scrapes and scuffs drawn on a piece: its own colour, this much lighter
		WornCool = Color3.new(0.9, 0.99, 1), -- those drawings are a little warm (measured on steel); this takes them back to grey
		BurrLighten = 0.55, -- a rent's burr is the piece's own colour, this much lighter
	},
	-- drawn clothing (BodyCloth): which instance clothes which body parts, and how much darker torn weave is
	Clothing = { Shirt = { "UpperTorso", "UpperArm", "LowerArm" }, Pants = { "LowerTorso", "UpperLeg", "LowerLeg" }, Darken = 0.6, TearMax = 0.3, Shadow = Color3.fromRGB(46, 30, 24), -- torn weave: the garment colour, this far towards Shadow
		Names = { Shirt = "ElysiumShirt", Pants = "ElysiumPants" } }, -- Names: BodyCloth's drawn garments, looked for before any other Shirt / Pants.
	-- so no two injuries sit alike: each one is shifted and turned a little, the same way while held and while it mends
	Vary = { Shift = 0.07, Turn = 16, Fixed = { Eyes = true } }, -- shares of the face, degrees; regions that must stay put
	Strike = { [0] = 0, 3, 6, 9 }, -- flecks thrown when an injury lands, by quality level
	CloseAt = 0.25, -- share of a recipe at which stitches appear (T_WOUND); a Mend sigil lands its strands on it
	HoldAt = 0.1, -- share of a recipe at which an injury is shown while it lasts (cuts open, bruise dark, cracks dark)
	MaxHeld = { [0] = 24, 60, 110, 160 }, -- marks held on bodies at once on this client, by quality level
	Motes = { [0] = 0, 0, 3, 5 }, -- motes rising from a part as its injury closes
	-- by look (1 Bruised, 2 Wounded = slashed, 3 Broken, 4 Pierced, 5 Battered) then region; arms and legs that were broken regrow whole (Fx.Regrow)
	Bruised = {
		Head = bruise({ { "Front", -0.14, -0.1, 0.3 }, { "Front", 0.17, -0.17, 0.3 } }),
		Eyes = blackEye(-1),
		Torso = bruise({ { "Front", 0.2, 0.15, 0.36 }, { "Front", -0.22, -0.2, 0.28 }, { "Back", 0, 0.1, 0.4 } }),
		Core = bruise({ { "Front", -0.2, 0, 0.17 }, { "Back", 0.2, 0, 0.17 } }),
		Arm = bruise({ { "Outer", 0, 0.1, 0.6, 1 }, { "Front", 0.05, -0.1, 0.5, 2 } }),
		Leg = bruise({ { "Front", 0, 0, 0.6, 1 }, { "Outer", 0, 0.1, 0.5, 2 } }),
	},
	Wounded = {
		Head = wound({ { "Front", -0.13, -0.1, 0.28, -18 }, { "Front", 0.17, -0.17, 0.24, 30 } }),
		Eyes = wound({ { "Front", 0.17, 0.2, 0.2, 14 } }),
		Torso = wound({ { "Front", 0.05, 0.1, 0.55, 28 }, { "Back", 0, 0, 0.5, -24 } }),
		Core = wound({ { "Front", 0.1, 0, 0.4, -6 }, { "Back", -0.1, 0, 0.35, 6 } }),
		Arm = wound({ { "Outer", 0, 0, 0.7, 62, 1 }, { "Front", 0, 0, 0.6, -58, 2 } }),
		Leg = wound({ { "Front", 0, 0, 0.7, 58, 1 }, { "Outer", 0, 0, 0.6, -60, 2 } }),
	},
	Pierced = {
		Head = pierced({ { "Front", -0.14, -0.1 }, { "Front", 0.17, -0.17 } }, 0.7),
		Eyes = pierced({ { "Front", 0.2, 0.18 } }, 0.7),
		Torso = pierced({ { "Front", 0.18, 0.14 }, { "Front", -0.14, -0.18 }, { "Back", 0.05, 0.1 } }, 0.6),
		Core = pierced({ { "Front", -0.18, 0 }, { "Back", 0.15, 0 } }, 0.6),
		Arm = pierced({ { "Outer", 0, 0.1, 1 }, { "Front", 0.05, 0, 2 } }),
		Leg = pierced({ { "Front", 0.05, 0.1, 1 }, { "Outer", 0, 0, 2 } }),
	},
	Battered = {
		Head = battered({ { "Front", -0.13, -0.1, 0.36 }, { "Front", 0.17, -0.17, 0.34 } }, { "Front", -0.13, -0.04, 0.16, -12 }),
		Eyes = battered({ { "Front", -0.19, 0.08, 0.32 } }, { "Front", -0.17, 0.2, 0.14, 8 }),
		Torso = battered({ { "Front", 0.18, 0.12, 0.46 }, { "Front", -0.2, -0.2, 0.36 }, { "Back", 0, 0.1, 0.5 } }, { "Front", 0.18, 0.14, 0.2, 20 }),
		Core = battered({ { "Front", -0.2, 0, 0.19 }, { "Back", 0.2, 0, 0.19 } }, { "Front", -0.2, 0, 0.12, 0 }),
		Arm = battered({ { "Outer", 0, 0.08, 0.72, 1 }, { "Front", 0.05, -0.1, 0.6, 2 } }, { "Outer", 0, 0.1, 0.3, 40, 1 }),
		Leg = battered({ { "Front", 0, 0, 0.72, 1 }, { "Outer", 0, 0.1, 0.6, 2 } }, { "Front", 0, 0.02, 0.3, 40, 1 }),
	},
	Broken = {
		Head = brokenHead(),
		Eyes = brokenEyes(),
		Torso = brokenTorso(),
		Core = brokenCore(),
	},
	-- by region group (Head, Eyes, Torso, Core, Arm, Leg), then "<cause><tier>" (cut1 .. blunt3); InjuryFX wears these
	Anatomy = anatomyAll(),
	Spots = ANATOMY_SPOTS, -- where each group's injury sits: the strands of a Mend land there
	-- Damage does not run across a strap, a buckle or another layer: when something lies on top of its place it moves to the first of
	-- these that is free (shares of the face, from its own place), else to the one with the least on it. Regions left out stay put.
	Clear = {
		-- up and towards the left shoulder (minus is the body's left): the other side low down belongs to Core
		Torso = { { 0, 0 }, { -0.1, -0.12 }, { -0.08, 0.16 }, { -0.08, -0.05 }, { -0.18, 0.06 }, { -0.18, -0.08 }, { -0.12, -0.18 }, { -0.2, 0.18 }, { -0.24, 0.1 }, { 0.32, 0.22 }, { 0.42, 0.18 }, { -0.24, 0 }, { -0.24, -0.2 }, { -0.2, 0 } },
		Core = { { 0, 0 }, { 0, 0.1 }, { -0.3, 0 }, { 0.12, 0.04 }, { -0.42, 0.06 }, { 0.1, 0.14 }, { -0.36, 0.14 }, { 0, -0.14 }, { -0.3, -0.14 }, { 0.3, -0.14 } },
		Arm = { { 0, 0 }, { 0, 0.15 }, { 0, -0.15 }, { 0.12, 0 }, { -0.12, 0 }, { 0, 0.28 }, { 0, -0.28 } },
		Leg = { { 0, 0 }, { 0, 0.15 }, { 0, -0.15 }, { 0.12, 0 }, { -0.12, 0 }, { 0, 0.28 }, { 0, -0.28 } },
		Head = { { 0, 0 }, { -0.16, 0 }, { 0.16, 0 }, { 0, 0.15 }, { 0, -0.15 }, { -0.3, 0.08 }, { -0.16, 0.2 } },
	} :: { [string]: { { number } } },
}

local Mend: Spell = {
	id = "Mend",
	name = "Mend",
	caption = "CLOSE WOUNDS AND SET BROKEN LIMBS",
	Cast = 0.9,
	Cooldown = 12,
	InterruptCooldown = 4,
	Range = 28,
	Heal = 35,
	LimbHeal = 60,
	CastMoveMul = 0.45,
	Fx = "Heal",
}

return {
	Spells = { Mend = Mend } :: { [string]: Spell },
	Order = { "Mend" },

	-- Until talents exist every Ringbearer knows these. Replace with the character's own list then.
	KnownByAll = { Mend = true } :: { [string]: boolean },

	Net = {
		Folder = "MagicRemotes", -- in ReplicatedStorage: Cast (RemoteEvent), Fx (UnreliableRemoteEvent)
		MinGap = 0.25, -- seconds between cast requests from one player
		FxRange = 160, -- studs from the caster within which players are sent the effect
	},

	Input = {
		Mend = { Key = Enum.KeyCode.X, Pad = Enum.KeyCode.ButtonR3 }, -- one Mend (the skills HUD shows it as X too)
	},

	-- Effect looks. Colours are ElysiumTheme.Color keys. Counts are per quality level 0..3.
	Fx = {
		MaxDistance = 140, -- studs from the camera beyond which an effect is not drawn at all
		MaxActive = 24, -- effects alive at once on this client (the oldest is ended early); one Mend on a badly hurt body runs up to 13
		Textures = { -- own images once uploaded (roblox/assets/vfx); empty = Roblox's built-in sparkle
			Glow = "",
			Spark = "",
		},
		-- Wedge-script sigils (SigilFX): a spell's look names a layout here and draws that instead of its charge orb and
		-- burst. All strokes are cells of one white sheet (roblox/tools/mend_sigil/paint.py), tinted from the Theme.
		Sigil = {
			Sheet = 106314385578885, -- image id of roblox/assets/vfx/MendSigilSheet.png; 0 = not uploaded, the look falls back to its orb and ring
			CellSize = 256,
			Cells = { -- column, row
				SignKU3 = { 0, 0 }, SignZI = { 1, 0 }, SignTI = { 2, 0 }, SignLA = { 3, 0 }, SignME = { 0, 1 }, SignA = { 1, 1 }, SignZU = { 2, 1 }, SignSHU = { 3, 1 },
				Ring = { 0, 2 }, Holy = { 1, 2 }, Crack = { 2, 2 }, Burst = { 3, 2 }, Star = { 0, 3 }, Halo = { 1, 3 }, Pulse = { 2, 3 }, Mote = { 3, 3 },
			},
			-- It is worn on the casting arm (owner, Dec 21): the seal round the wrist, two smaller hoops up the arm, the mark past the fingertips.
			Radius = { Least = 1, Most = 1.4, Hole = 0.64 }, -- studs; Hole = the ring's opening as a share of its radius, made wide enough for the arm
			Canvas = 2.4, -- the seal's sheet as a share of its width: room for the pieces to fly in
			SealBack = 0, -- studs behind the fingertips: small as it is, it clears the hand there and stays off the face
			Ahead = 0.4, -- the mark, studs past the fingertips: further out it slides over the rim when seen from the side
			-- At = share of the arm from the shoulder, Size = share of the seal, Lean = degrees, Turn = degrees per second. On the release they run down the arm into the mark.
			Hoops = { { At = 0.36, Size = 0.63, Lean = 9, Turn = 29 }, { At = 0.6, Size = 0.72, Lean = -8, Turn = -29 } },
			HoopTime = { Gap = 0.07, Close = 0.12, Run = 0.16, Late = 0.04, Shrink = 0.45 },
			-- The body behind it moves by MendBody: the left arm holds the seal, since the right may hold a weapon, unless the left is broken.
			-- Seconds: Raise for a cast seen late, Drop from a broken cast. StillBelow = studs per second at which only the arm still takes the pose.
			Arm = { Raise = 0.14, Drop = 0.2, StillBelow = 8 },
			Offset = Vector3.new(-1.2, 0.8, -1.6), -- the fingertips of a body without hands, from its root
			Spin = 8, -- degrees per second
			Press = 0.15, -- how much larger a stroke is on the frame it is stamped
			Glow = { Brightness = 2.3, Deepen = 0.85, Signs = 0.25 }, -- how far above white its guis shine, how much deeper the tint is made for it, how much hotter the signs are than the ring
			-- light it throws, without shadows: Held on the caster from Below studs under the mark, so a pale face does not burn out (down to its share Dip while the strands fly), one Swell on the wounds as they close (Time seconds, Off studs in front of them); Most alive at once on this client
			Light = { Range = 9, Held = 1.1, Below = 0.6, Dip = 0.5, Swell = 2.2, Time = 0.7, Off = 1.4, Most = 4 },
			PeakWhite = 0.3, -- how far the shimmer and the release go from lit gold toward white
			ClayFog = 0.35, -- shares toward another Theme colour: dry clay toward Fog, cracks toward Bg
			CrackBg = 0.4,
			CrackSize = 1.1, -- shares of the sigil's width; the cracks sit on the ring's own scale
			BurstSize = 0.75,
			FlashSize = 1.1,
			Time = { -- seconds; Draw from the start of the cast, Lost past its end, the others from the release or the break
				Draw = 0.27,
				Press = 0.06,
				Lost = 0.5,
				Burst = 0.06,
				Flash = 0.12,
				Crack = 0.08,
				Shatter = 0.3, -- the seal comes apart
				Land = 0.3, -- strands reach the wound; SpellFX closes the marks on this beat
			},
			Strands = { Count = { [0] = 0, 3, 5, 5 }, Width = 0.09, Tail = 0.15, Stagger = 0.02, Lift = 0.18, MostLift = 2.5 },
			-- How it goes (owner, Dec 21: "in a more distinct way"), counted from the shatter. The rim flies apart in its four quarters,
			-- the signs burn out one by one, and the domain's mark rises alone and leaves a glint. Decoration only: the heal has landed.
			Ending = {
				Full = 4, -- seals that may end in full at once on this client; the rest end as at quality level 1
				Inward = 0.15, -- share of their throw the pieces keep on the side of the caster's head
				Quarters = { Away = 0.23, Turn = 32, Fall = 0.46, From = 0.3, To = 0.6 }, -- shares of the diameter, degrees, fade seconds
				Signs = { Away = 0.75, Turn = 70, Fall = 0.38, First = 0.18, Gap = 0.035, Fade = 0.16 }, -- thrown at level 3, burn in place at 2
				Mark = { Rise = 0.15, Swell = 0.6, Drift = 0.1, Leave = 0.4, Gone = 0.65, Still = 0.25 }, -- what stands inside the frame rises alone; Still = fade seconds at level 0 and for a broken cast
				Frame = { Open = 0.9, Turn = 46, Time = 0.35, Fade = 0.15, Gone = 0.4 }, -- its frame opens outward and is gone
				Wave = { From = 1.1, To = 1.6, Time = 0.22, Clear = 0.35 },
				Glint = { Size = 0.55, Time = 0.18, Above = 0.25 },
				Dust = { [0] = 0, 0, 8, 22 },
			},
			Pulse = { From = 0.4, To = 0.8, Time = 0.2, Forward = 0.9, Most = 5 }, -- ring card studs
			Halo = { Size = 1.45, Strength = 0.85 },
			Shimmer = { Turn = 0.75, Breath = 7 }, -- seconds for the light to run round the signs; the star's own pace
			Motes = { Rate = { [0] = 0, 6, 11, 17 }, Size = 0.14 },
			Wound = { Gain = 2.5, Hot = 0.1, Cool = 0.4 }, -- stitches: tint strength (ink is dark), and the seconds after landing between which they cool to Settle
			Flakes = { Count = { [0] = 0, 0, 10, 20 }, Size = 0.13, Gravity = 6, Hold = 0.5, Gone = 0.9 },
			-- One seal per spell, all of it data. Color, Clay and Settle are Theme.Color keys: the light it is drawn in, what it dries to,
			-- what a wound it closes cools to. Gold is for Mend and holy magic only (owner, Dec 21); other schools take their lore colour.
			-- Centre: the mark of the spell's domain, upright while the ring turns (owner, Dec 21). Frame Holy = a diamond of four
			-- wedges (from the sign SILIM: whole, well), cell Star = the god-star inside it. edge = share of the radius where the strands leave its sides.
			-- Strokes (the ring first, it is what breaks into quarters): at = share of the radius from the centre, turn = degrees, size = share of the radius, sheen = how the shimmer lights it, min = lowest quality level; stamped in this order
			Layouts = {
				Mend = { Color = "CastGold", Clay = "Gold", Settle = "Verdigris", Centre = { frame = "Holy", cell = "Star", size = 1.05, edge = 0.46 }, Strokes = { -- holy, breath, life (two signs), divine power, healer (two signs), hand
					{ cell = "Ring", at = { 0, 0 }, size = 2.2 },
					{ cell = "SignKU3", at = { 0.000, 0.692 }, turn = 0, size = 0.36, sheen = "run", place = 0 },
					{ cell = "SignZI", at = { 0.489, 0.489 }, turn = -45, size = 0.42, sheen = "run", place = 0.125, min = 1 },
					{ cell = "SignTI", at = { 0.692, 0.000 }, turn = -90, size = 0.42, sheen = "run", place = 0.25, min = 1 },
					{ cell = "SignLA", at = { 0.489, -0.489 }, turn = -135, size = 0.42, sheen = "run", place = 0.375 },
					{ cell = "SignME", at = { 0.000, -0.692 }, turn = -180, size = 0.42, sheen = "run", place = 0.5, min = 1 },
					{ cell = "SignA", at = { -0.489, -0.489 }, turn = -225, size = 0.42, sheen = "run", place = 0.625 },
					{ cell = "SignZU", at = { -0.692, 0.000 }, turn = -270, size = 0.42, sheen = "run", place = 0.75, min = 1 },
					{ cell = "SignSHU", at = { -0.489, 0.489 }, turn = -315, size = 0.42, sheen = "run", place = 0.875, min = 1 },
				} },
			},
		},
		Heal = {
			Sigil = "Mend", -- layout in Sigil.Layouts; everything below down to GrassImpulse is the look without it
			Color = "Verdigris",
			Accent = "Gold",
			Radius = 7, -- ground ring, studs
			RingGrow = 0.6, -- share of the radius the ring reaches while charging
			RingStroke = 0.035, -- ring line thickness, share of its diameter
			RingSpin = 40, -- degrees per second
			RingFade = 1.2, -- seconds the ring lingers after release
			Shock = { Scale = 1.8, Time = 0.5 }, -- shockwave ring: final size (x radius) and seconds
			Orb = { From = 0.25, To = 0.95, Pulse = 0.12, PulseHz = 5 }, -- charge orb diameters, studs
			Pillar = { Height = 15, Width = 3.2, Time = 0.75 },
			Light = { Range = 14, Brightness = 2.2, Time = 0.6 },
			ChargeMotes = { [0] = 0, 8, 14, 22 }, -- per second, drawn inward
			BurstMotes = { [0] = 0, 10, 22, 36 }, -- once, at release
			Leaves = { [0] = 0, 0, 8, 14 }, -- parts spiralling up round the target
			LeafTime = 1.5,
			LeafRise = 7.5,
			LeafTurns = 1.4,
			TargetGlow = 0.8, -- seconds the healed character is washed with the colour (quality 2+)
			GrassImpulse = { Scale = 1.7, Strength = 0.9, Time = 0.7 },
			GrassBloom = { Scale = 1.2, Time = 9 }, -- flowers open in the grass around the healed for this long
		},
		-- A broken region knitting back. Glass is what plays once its meshes are in the place (LimbMend); the block stages below stand in until then.
		-- Stages are { from, until } as shares of Time; they overlap a little so nothing pops.
		Regrow = {
			Time = 2.8, -- seconds per region
			Stagger = 0.3, -- seconds between regions when several mend at once
			Stages = {
				Bone = { 0, 0.34 }, -- shafts grow out joint by joint, each ending in a knuckle
				Muscle = { 0.3, 0.64 }, -- strands run down the bone one after another, then swell
				Skin = { 0.6, 0.9 }, -- bare skin closes over the muscle from the top down
				Limb = { 0.88, 1 }, -- the real limb (with its clothing) fades back in
			},
			BoneWidth = 0.3, -- shares of the limb part's thickness
			JointWidth = 0.48,
			JointLength = 0.14, -- share of the limb part's length
			Strands = 4, -- muscle strands per limb part at Detail 2
			StrandWidth = { 0.2, 0.46 }, -- thin when they arrive, swollen when done
			StrandSpread = 0.21, -- how far strands sit from the bone's centre line
			MuscleWidth = 0.86, -- the single sheath used at Detail 0 and 1
			SkinWidth = 0.97,
			Detail = { [0] = 0, 1, 2, 2 }, -- by quality: 0 shaft + sheath + skin, 1 adds knuckles, 2 adds strands
			Bone = Color3.fromRGB(226, 216, 196),
			Muscle = "Health", -- wine
			MuscleShade = 0.22, -- every other strand is this much darker
			Outline = "Wine",
			Gore = true, -- inward flecks of the muscle colour while it knits; false turns them off for everyone
			GoreMotes = { [0] = 0, 6, 12, 18 }, -- per second per region
			-- The see-through limb (owner's pick, Dec 23): it stays in place, heals inside in gold light, and three bands pull it straight.
			Glass = {
				Folder = "MendPieceMeshes", RingFolder = "WoundPieceMeshes", ClothKind = "ClothKind", -- in ReplicatedStorage: one MeshPart per entry of MendPieceData; the ring comes from the wound pieces; ClothKind = ClothData.KindAttribute
				Time = { -- seconds after the strands land
					Away = { 0, 0.2 }, Bone = { 0.1, 0.72 }, Cord = { 0.5, 1.4 }, Wind = 0.3, Pull = 0.12, Snap = 1.62, Snapped = 1.7,
					Skin = { 1.72, 2.1 }, SkinIn = { 2.08, 2.16 }, Limb = { 2.14, 2.34 }, Ring = { 1.68, 2.1 }, Cool = { 2, 2.28 }, Sink = { 2.28, 2.72 }, All = 2.8,
				},
				-- At = place from the elbow or knee, as a share of the shorter part, above (+) or below (-) it; Lean = degrees, gone once the limb is straight; the last one is the only one on Lowest
				Bands = { { At = -0.36, Lean = 3, Starts = 0.92, Flip = 1 }, { At = 0.36, Lean = 2, Starts = 1.12, Flip = -1 }, { At = 0, Lean = -2.5, Starts = 1.32, Flip = 1 } },
				Most = { [0] = 2, 4, 8, 12 }, -- limbs healing in full at once on this client, by quality; more play as on Lowest
				Front = 0.95, Pane = 0.84, Walls = 0.32, -- how clear the limb itself, the dark near sides and the dark far walls are
				Dark = Color3.fromRGB(28, 21, 40), Bone = Color3.fromRGB(174, 142, 78), BoneMaterial = Enum.Material.Neon, CordMaterial = Enum.Material.Neon,
				-- glowing pieces burn out to white in the game long before they look bright here: resting bands in Gold, CastGold only while one is pulled tight; from bright to dim: bands (skin edge and ring the same), bones, cords
				Gold = "Gold", Hot = "CastGold", Settle = "Verdigris", CordDim = 0.32,
				InnerTop = 0.12, -- studs bone and cords stay under the shoulder or hip end
				LevelTo = { 25, 50 }, -- degrees the joint is bent: up to the first the lower band lies parallel to the others, from the second on square to its own part
				BoneWide = 0.175, KnobWide = 0.36, KnobTall = 0.62, -- shares of the limb's thickness; Tall = of the knob's own width
				Cords = { [0] = 0, 3, 5, 5 }, CordWide = 0.12, CordOut = 0.68, CordTurn = 0.7, CordStagger = 0.4, -- Wide in studs, Out = share of the half width, Turn in radians per part
				BandOff = 0.012, BandLoose = 0.13, SinkDeep = 0.05, WedgeSize = 1.4, WedgeOver = 0.024, SkinWide = 0.975, SkinIn = 0.03,
				RingFrom = 1.2, RingTo = 2.3, RingThick = 0.8, RingLean = 8, -- widths of the limb; degrees
				Lamps = 4, LampFrom = 2, LampRange = 5, LampLight = 0.6, -- lights alive at once, all without shadows
				Crooked = { Arm = 26, Leg = 14 }, Past = 0.14, -- degrees the lower part stands off while it is broken; how far past straight it gives on the snap
				Spare = 32,
				Warm = { MendBand = 24, MendCord = 12, MendWedge = 6, MendBoneShaft = 4, MendBoneEnd = 4, MendSkinEdge = 8, MendLimbWalls = 4 }, -- copies made ahead: two limbs' worth, one a quiet frame
			},
		},
		Mend = MEND,
	},
}
