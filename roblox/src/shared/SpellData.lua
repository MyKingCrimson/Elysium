--!strict
-- Purpose: every spell's rules and the look of its effect, as data (no logic). First spell: Mend (healing).
-- Dependencies: none (colours are named keys of ElysiumTheme.Color, resolved by SpellFX).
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
--   part   which part of the region it lies on (1 = first of LimbData.Parts[region])
--   min    lowest quality level that shows it
---------------------------------------------------------------------------
export type Mark = {
	face: string, at: { number }, size: { number }, shade: string, t: { number },
	thick: number?, turn: number?, grow: string?, from: number?, go: string?, slide: number?,
	move: { number }?, part: number?, square: boolean?, along: number?, min: number?, alpha: number?, ball: boolean?, neon: boolean?,
}
export type Recipe = { Time: number, Marks: { Mark } }

local function mark(list: { Mark }, m: Mark)
	table.insert(list, m)
end

-- A dark blotch that thins out and fades, under a line of light passing down the part.
local function bruise(spots: { { any } }): Recipe
	local marks: { Mark } = {}
	for index, spot in spots do
		mark(marks, { face = spot[1], at = { spot[2], spot[3] }, size = { spot[4], spot[5] }, shade = "Bruise", alpha = 0.3,
			thick = 0.03, t = { 0, 0.1, 0.2 + index * 0.08, 0.75 + index * 0.06 }, go = "fade", part = spot[6], min = if index > 2 then 2 else 0 })
		mark(marks, { face = spot[1], at = { spot[2] * 0.9, spot[3] + 0.08 }, size = { spot[4] * 0.55, spot[5] * 0.5 }, shade = "BruiseDeep", alpha = 0.2,
			thick = 0.035, t = { 0, 0.1, 0.1 + index * 0.08, 0.5 + index * 0.06 }, go = "shrink", part = spot[6], min = 1 })
	end
	mark(marks, { face = spots[1][1], at = { 0, 0.5 }, move = { 0, -0.5 }, size = { 1, 0.05 }, shade = "Glow", neon = true, alpha = 0.25,
		thick = 0.04, t = { 0.05, 0.1, 0.85, 1 }, go = "fade", part = spots[1][6], min = 1 })
	return { Time = 1.1, Marks = marks }
end

-- Open cuts that close from both ends while stitches of light pull them shut, leaving a pale line that fades.
local function wound(cuts: { { any } }): Recipe
	local marks: { Mark } = {}
	for index, cut in cuts do
		local face, x, y, length, turn, part = cut[1], cut[2], cut[3], cut[4], cut[5], cut[6]
		local lead = (index - 1) * 0.12
		local least = if index > 1 then 1 else 0
		mark(marks, { face = face, at = { x, y }, size = { length, 0.09 }, square = true, turn = turn, shade = "WoundEdge", thick = 0.03,
			t = { 0, 0.1, 0.2 + lead, 0.62 + lead }, go = "shrink", part = part, min = least })
		mark(marks, { face = face, at = { x, y }, size = { length * 0.92, 0.04 }, square = true, turn = turn, shade = "Wound", thick = 0.04,
			t = { 0, 0.1, 0.12 + lead, 0.55 + lead }, go = "shrink", part = part, min = least })
		mark(marks, { face = face, at = { x, y }, size = { length, 0.025 }, square = true, turn = turn, shade = "Scar", thick = 0.035,
			t = { 0.5 + lead, 0.62 + lead, 0.8, 1 }, grow = "across", from = 0, go = "fade", part = part, min = 2 })
		for stitch = -1, 1 do
			mark(marks, { face = face, at = { x, y }, along = stitch * length * 0.3, size = { 0.03, 0.17 }, square = true, turn = turn,
				shade = "Stitch", neon = true, thick = 0.05, grow = "up", from = 0, go = "fade", part = part, min = if stitch == 0 then least else 1,
				t = { 0.1 + lead + (stitch + 1) * 0.07, 0.17 + lead + (stitch + 1) * 0.07, 0.6 + lead, 0.78 + lead } })
		end
	end
	return { Time = 1.7, Marks = marks }
end

-- Shared ending of the trunk and head recipes: bare skin closes over, then gives way to the body.
local function skinOver(marks: { Mark }, faces: { string }, from: number)
	for _, face in faces do
		mark(marks, { face = face, at = { 0, 0 }, size = { 1, 1 }, shade = "Skin", thick = 0.1, grow = "up", from = 1,
			t = { from, 0.88, 0.9, 1 }, go = "fade", min = if face == "Front" then 0 else 1 })
	end
end

-- Chest: breastbone and spine first, ribs reach round one pair after another, muscle lays over, skin closes.
local function brokenTorso(): Recipe
	local marks: { Mark } = {}
	mark(marks, { face = "Front", at = { 0, 0.05 }, size = { 0.1, 0.8 }, shade = "Bone", thick = 0.06, grow = "up", from = 1, t = { 0, 0.16, 0.6, 0.66 }, go = "fade" })
	mark(marks, { face = "Back", at = { 0, 0 }, size = { 0.12, 1 }, shade = "Bone", thick = 0.06, grow = "up", from = 1, t = { 0, 0.2, 0.6, 0.66 }, go = "fade", min = 1 })
	for rib = 1, 4 do
		local y = 0.42 - rib * 0.17
		local starts = 0.05 + rib * 0.045
		for side = -1, 1, 2 do
			mark(marks, { face = "Front", at = { side * 0.27, y }, size = { 0.44 - rib * 0.02, 0.07 }, turn = side * -7, shade = "Bone", thick = 0.05,
				grow = "across", from = -side, t = { starts, starts + 0.14, 0.6, 0.66 }, go = "fade", min = if rib % 2 == 0 then 1 else 0 })
			mark(marks, { face = "Back", at = { side * 0.27, y }, size = { 0.44, 0.07 }, turn = side * 7, shade = "Bone", thick = 0.05,
				grow = "across", from = -side, t = { starts, starts + 0.14, 0.6, 0.66 }, go = "fade", min = 3 })
		end
	end
	for side = -1, 1, 2 do
		mark(marks, { face = "Front", at = { side * 0.25, 0.24 }, size = { 0.46, 0.42 }, shade = "Muscle", thick = 0.08, grow = "across", from = side,
			t = { 0.32, 0.5, 0.86, 0.9 }, go = "fade" })
		for band = 1, 3 do
			mark(marks, { face = "Front", at = { side * 0.13, 0.08 - band * 0.17 }, size = { 0.22, 0.14 }, shade = if band % 2 == 0 then "Muscle" else "MuscleDark",
				thick = 0.08, grow = "up", from = 1, t = { 0.36 + band * 0.05, 0.5 + band * 0.05, 0.86, 0.9 }, go = "fade", min = 1 })
		end
		mark(marks, { face = "Back", at = { side * 0.25, 0.1 }, size = { 0.46, 0.75 }, shade = if side < 0 then "Muscle" else "MuscleDark", thick = 0.08,
			grow = "up", from = 1, t = { 0.34, 0.6, 0.86, 0.9 }, go = "fade", min = 2 })
	end
	skinOver(marks, { "Front", "Back" }, 0.6)
	return { Time = 2.8, Marks = marks }
end

-- Hips (a low, wide part): the base of the spine sets, the hip bones spread from it, two bands of muscle wrap, skin closes.
local function brokenCore(): Recipe
	local marks: { Mark } = {}
	mark(marks, { face = "Back", at = { 0, 0 }, size = { 0.16, 0.9 }, shade = "Bone", thick = 0.07, grow = "up", from = 1, t = { 0, 0.14, 0.6, 0.66 }, go = "fade" })
	mark(marks, { face = "Front", at = { 0, -0.1 }, size = { 0.12, 0.7 }, shade = "Bone", thick = 0.06, grow = "up", from = 1, t = { 0.04, 0.18, 0.6, 0.66 }, go = "fade", min = 1 })
	for side = -1, 1, 2 do
		mark(marks, { face = "Front", at = { side * 0.27, 0.05 }, size = { 0.44, 0.55 }, turn = side * 5, shade = "Bone", thick = 0.05, grow = "across", from = -side,
			t = { 0.1, 0.3, 0.6, 0.66 }, go = "fade" })
		mark(marks, { face = "Back", at = { side * 0.28, 0.1 }, size = { 0.42, 0.5 }, shade = "Bone", thick = 0.05, grow = "across", from = -side,
			t = { 0.12, 0.32, 0.6, 0.66 }, go = "fade", min = 1 })
	end
	for band = 1, 2 do
		mark(marks, { face = "Front", at = { 0, 0.75 - band * 0.5 }, size = { 0.96, 0.46 }, shade = if band == 1 then "Muscle" else "MuscleDark", thick = 0.08,
			grow = "across", from = if band == 1 then -1 else 1, t = { 0.3 + band * 0.06, 0.52 + band * 0.06, 0.86, 0.9 }, go = "fade" })
		mark(marks, { face = "Back", at = { 0, 0.75 - band * 0.5 }, size = { 0.96, 0.46 }, shade = if band == 1 then "MuscleDark" else "Muscle", thick = 0.08,
			grow = "across", from = if band == 1 then 1 else -1, t = { 0.32 + band * 0.06, 0.54 + band * 0.06, 0.86, 0.9 }, go = "fade", min = 2 })
	end
	skinOver(marks, { "Front", "Back" }, 0.6)
	return { Time = 2.8, Marks = marks }
end

-- Skull: plates drift in and lock, brow and jaw set, cheek muscle runs down, skin closes.
local function brokenHead(): Recipe
	local marks: { Mark } = {}
	local plates: { { any } } = { { "Top", 0 }, { "Left", 0.06 }, { "Right", 0.1 }, { "Back", 0.14 } }
	for index, plate in plates do
		mark(marks, { face = plate[1], at = { 0, 0 }, size = { 0.94, 0.94 }, shade = "Bone", thick = 0.05, slide = 0.7, grow = "both", from = 0,
			t = { plate[2], plate[2] + 0.2, 0.62, 0.68 }, go = "fade", min = if index > 2 then 1 else 0 })
	end
	mark(marks, { face = "Front", at = { 0, 0.33 }, size = { 0.94, 0.3 }, shade = "Bone", thick = 0.05, slide = 0.5, t = { 0.1, 0.3, 0.62, 0.68 }, go = "fade" })
	mark(marks, { face = "Front", at = { 0, -0.36 }, size = { 0.8, 0.24 }, shade = "Bone", thick = 0.05, slide = 0.5, t = { 0.18, 0.36, 0.62, 0.68 }, go = "fade" })
	mark(marks, { face = "Front", at = { 0, -0.05 }, size = { 0.12, 0.42 }, shade = "Bone", thick = 0.05, grow = "up", from = 1, t = { 0.24, 0.36, 0.62, 0.68 }, go = "fade", min = 1 })
	for side = -1, 1, 2 do
		for strand = 1, 2 do
			mark(marks, { face = "Front", at = { side * (0.16 + strand * 0.13), -0.08 }, size = { 0.11, 0.62 }, shade = if strand == 1 then "Muscle" else "MuscleDark",
				thick = 0.07, grow = "up", from = 1, t = { 0.34 + strand * 0.05, 0.56 + strand * 0.05, 0.86, 0.9 }, go = "fade", min = strand - 1 })
		end
	end
	skinOver(marks, { "Front", "Left", "Right", "Back", "Top" }, 0.62)
	return { Time = 2.8, Marks = marks }
end

-- Eyes: dark sockets, the eyeballs swell, the irises light, a blink of light, then the face returns.
local function brokenEyes(): Recipe
	local marks: { Mark } = {}
	for side = -1, 1, 2 do
		local x = side * 0.19
		mark(marks, { face = "Front", at = { x, 0.1 }, size = { 0.26, 0.2 }, shade = "Socket", thick = 0.03, t = { 0, 0.06, 0.8, 1 }, grow = "both", from = 0, go = "fade" })
		mark(marks, { face = "Front", at = { x, 0.1 }, size = { 0.19, 0.19 }, shade = "Eye", thick = 0.1, ball = true, grow = "both", from = 0, t = { 0.12, 0.45, 0.8, 1 }, go = "shrink" })
		mark(marks, { face = "Front", at = { x, 0.1 }, size = { 0.09, 0.09 }, shade = "Glow", neon = true, thick = 0.16, ball = true, grow = "both", from = 0,
			t = { 0.42, 0.58, 0.8, 1 }, go = "shrink" })
		mark(marks, { face = "Front", at = { x, 0.1 }, size = { 0.3, 0.035 }, shade = "Stitch", neon = true, thick = 0.18, grow = "across", from = 0, t = { 0.6, 0.66, 0.7, 0.8 }, go = "fade", min = 1 })
	end
	return { Time = 2, Marks = marks }
end

local MEND = {
	-- shades: a key of ElysiumTheme.Color, a Color3, or "Skin" (the part's own colour)
	Shades = {
		Bone = Color3.fromRGB(226, 216, 196),
		Muscle = "Health",
		MuscleDark = Color3.fromRGB(110, 28, 34),
		Wound = Color3.fromRGB(96, 14, 20),
		WoundEdge = Color3.fromRGB(168, 62, 58),
		Scar = Color3.fromRGB(232, 200, 186),
		Stitch = "Gold",
		Bruise = Color3.fromRGB(74, 48, 92),
		BruiseDeep = Color3.fromRGB(44, 30, 60),
		Glow = "Verdigris",
		Socket = Color3.fromRGB(28, 16, 18),
		Eye = Color3.fromRGB(240, 236, 226),
	},
	Stagger = 0.18, -- seconds between regions when several mend at once
	MaxMarks = 96, -- marks alive at once on this client; further recipes wait out
	-- by severity (1 bruised, 2 wounded, 3 broken) then region; arms and legs that were broken regrow whole (Fx.Regrow)
	Bruised = {
		Head = bruise({ { "Front", -0.2, 0.2, 0.4, 0.35 }, { "Left", 0.1, 0, 0.5, 0.4 } }),
		Eyes = bruise({ { "Front", -0.19, 0.1, 0.3, 0.26 }, { "Front", 0.19, 0.1, 0.3, 0.26 } }),
		Torso = bruise({ { "Front", 0.2, 0.15, 0.4, 0.35 }, { "Front", -0.22, -0.2, 0.34, 0.3 }, { "Back", 0, 0.1, 0.5, 0.4 } }),
		Core = bruise({ { "Front", -0.15, 0, 0.5, 0.8 }, { "Back", 0.15, 0, 0.4, 0.8 } }),
		Arm = bruise({ { "Outer", 0, 0.1, 0.7, 0.4, 1 }, { "Front", 0, -0.1, 0.6, 0.35, 2 }, { "Outer", 0, 0, 0.6, 0.5, 3 } }),
		Leg = bruise({ { "Front", 0, 0, 0.7, 0.4, 1 }, { "Outer", 0, 0.15, 0.6, 0.3, 2 }, { "Front", 0, -0.2, 0.6, 0.3, 2 } }),
	},
	Wounded = {
		Head = wound({ { "Front", -0.18, 0.3, 0.5, -20 }, { "Left", 0, 0, 0.6, 35 } }),
		Eyes = wound({ { "Front", 0.19, 0.12, 0.34, 70 }, { "Front", -0.19, 0.12, 0.3, 110 } }),
		Torso = wound({ { "Front", 0.05, 0.1, 0.8, 32 }, { "Front", -0.2, -0.25, 0.4, -18 }, { "Back", 0, 0, 0.7, -28 } }),
		Core = wound({ { "Front", 0, 0, 0.7, -8 }, { "Back", 0.1, 0, 0.45, 8 } }),
		Arm = wound({ { "Outer", 0, 0.05, 0.8, 55, 1 }, { "Front", 0, 0, 0.75, -50, 2 } }),
		Leg = wound({ { "Front", 0, 0.1, 0.8, 50, 1 }, { "Outer", 0, 0, 0.75, -55, 2 } }),
	},
	Broken = {
		Head = brokenHead(),
		Eyes = brokenEyes(),
		Torso = brokenTorso(),
		Core = brokenCore(),
	},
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
		Mend = { Key = Enum.KeyCode.G, Pad = Enum.KeyCode.ButtonR3 },
	},

	-- Effect looks. Colours are ElysiumTheme.Color keys. Counts are per quality level 0..3.
	Fx = {
		MaxDistance = 140, -- studs from the camera beyond which an effect is not drawn at all
		MaxActive = 24, -- effects alive at once on this client (the oldest is ended early); one Mend on a badly hurt body runs up to 13
		Textures = { -- own images once uploaded (roblox/assets/vfx); empty = Roblox's built-in sparkle
			Glow = "",
			Spark = "",
		},
		Heal = {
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
		-- A broken region knitting back, in four clear stages: bone, muscle, skin, then the limb itself.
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
		},
		Mend = MEND,
	},
}
