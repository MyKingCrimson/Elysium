--!strict
-- Purpose: every number and colour of the strike effects (sword wind, blood, cracks in walls and floors), read by StrikeFX.
-- Dependencies: StrikeComboData, ElysiumTheme (colours, through the world tone).
-- Public: the config table: Range, Assets, Colors, Trail, Ribbon, Crescent, Wind, Contact, Schools, Blood, Crack, Debris.

local Theme = require((script.Parent :: Instance):WaitForChild("ElysiumTheme")) :: any

local ComboRows = require((script.Parent :: Instance):WaitForChild("StrikeComboData")) :: any

local StrikeData = {
	-- nothing is drawn for a strike further than this from the camera
	Range = 140,

	-- Uploaded images (asset ids, uploaded Dec 17 2026; mesh textures: ink_stroke 104553597242422, thrust_wind 103412086044643; 0 = not uploaded yet: that layer falls back to the plain part look or is skipped).
	-- Painted by roblox/models/strikefx/strike_assets.py (out/ folder, file name in brackets).
	Assets = {
		InkTrail = 104553597242422, -- [ink_stroke.png] the ink stroke drawn along the blade by its own swing trail, head on the newest end (user Dec 17: ink_trail.png 85716468100753 ran backwards)
		Starburst = 131442840036595, -- [starburst_sheet.png] 2x2 flipbook, 8 straight spikes
		Core = 79169740348869, -- [starburst_0.png] the one hard core frame
		Spark = 107653231548236, -- [spark_leaf.png]
		Splatter = 138570541373044, -- [blood_sheet.png] 2x2 flipbook
		Dust = 102767354141270, -- [dust_puff.png]
		Cracks = { 87050333700622, 85847696455494, 95200348093274 }, -- [crack_1.png, crack_2.png, crack_3.png]
		-- colourable stroke: white masks of the ink stroke's dark body and light rim, each tinted by Colors (0 = the baked two-value stroke above)
		InkBody = 108771891169122, -- [ink_body.png]
		InkRim = 137577353729268, -- [ink_rim.png]
		-- School strikes, painted by roblox/models/strikefx/school_textures.py (out/schools). White masks, tinted by Theme.Strike.
		-- 0 = not uploaded yet: the element is drawn with the plain stand-in named in Schools.StandIn, or as a flat band.
		StrikeCut = 139551764940051, -- [strike_cut.png] bright at the blade's edge, gone at its root
		FireStrikeFlame = 87288140821084, -- [fire_strike_flame.png] 4x4 flipbook, one flame eroding
		StrikeGlow = 104738138342907, -- [strike_glow.png] soft round dot: embers, motes
		BloodStrikeSplash = 116334860657256, -- [blood_strike_splash.png] one strand of the stream a blood strike draws back
		StormStrikeBolt = 114324494242274, -- [storm_strike_bolt.png] hard core in a soft glow
		SeaStrikeWater = 135183444431691, -- [sea_strike_water.png] torn water strip
		SeaStrikeFoam = 134722898771108, -- [sea_strike_foam.png] foam lace on the ground
		SeaStrikeDrop = 95708489313014, -- [sea_strike_drop.png] torn drop of a splash
		HolyStrikeShaft = 103715762922881, -- [holy_strike_shaft.png] soft shaft of light
		-- The combo strikes, made by roblox/models/strikefx/combo_textures.py (out/combo). While one is 0 its school keeps the older look.
		FireStrikeLickA = 126315679568349, -- [fire_strike_lick_a.png] 8x8 flipbook of a simulated flame, in its own colours
		FireStrikeLickB = 104740542959638, -- [fire_strike_lick_b.png]
		FireStrikeGround = 123494481264191, -- [fire_strike_ground.png] the same for a flame that keeps burning
		SeaStrikeSkin = 71975877322129, -- [sea_strike_skin.png] streaks and foam on the sheet of water; its clear parts show the mesh's colour
		HolyStrikeWedge = 81938060510784, -- [holy_strike_wedge.png] one line of the Wholeness sign
		HolyStrikeStar = 76613369251454, -- [holy_strike_star.png] the star in its middle
		-- The heavy storm strike, made by roblox/models/strikefx/storm_textures.py (out/heavy). While one is 0 the storm keeps its combo look.
		StormBoltA = 134308024002089, -- [storm_bolt_a.png] the whole branching bolt
		StormBoltB = 102910466051355, -- [storm_bolt_b.png] a second shape of it
		StormBoltC = 88401876626225, -- [storm_bolt_c.png] what is left of it
		StormArcA = 122421336049765, -- [storm_arc_a.png] one arc with its side branches
		StormMark = 135240759568296, -- [storm_mark.png]
		StormCutCloud = 138538224596690, -- [storm_cut_cloud.png] torn cloud behind the blade, tiles along it
		StormCutVeins = 129246179756846, -- [storm_cut_veins.png] the lightning inside it
		StormScorch = 83457024690005, -- [storm_scorch.png] the figure lightning leaves in the ground
		StormChar = 75446490422855, -- [storm_char.png] burnt ground under it
		StormRing = 75521625708721, -- [storm_ring.png] shock ring
		StormBurst = 77155282453533, -- [storm_burst.png] 4x4 flipbook, a star of lightning
		StormSmoke = 78470275286086, -- [storm_smoke.png] 4x4 flipbook, one billow in light and shade
		-- The heavy fire strike, made by roblox/models/strikefx/fire_textures.py (out/heavy), all in their own colours. While one is 0 the fire keeps its combo look.
		FireTongue = 128257849858120, -- [fire_tongue.png] 8x8 flipbook: a lick that gets out
		FireBlade = 95119465919971, -- [fire_blade.png] laid over the blade: burnt to coal
		FireEdge = 107205830343945, -- [fire_edge.png] what glows out of it
		FireWake = 120671122203234, -- [fire_wake.png] the air it cut, tiles along it
		FireEaten = 106465792464980, -- [fire_eaten.png] what it touched burns away like paper
		FireDry = 79791847467888, -- [fire_dry.png] ground the heat has killed
		FirePillar = 104225747632581, -- [fire_pillar.png] 4x4 flipbook: the fire gets out
		-- The heavy sea strike, made by roblox/models/strikefx/sea_textures.py (out/heavy), all in their own colours. While one is 0 the sea keeps its combo look.
		SeaTorn = 75623110933493, -- [sea_torn.png] thrown water that tears, 4 x 4 flipbook, flies upwards
		SeaJet = 117323326045810, -- [sea_jet.png] water let out under all its weight, tiles along it
		SeaMist = 112001149962249, -- [sea_mist.png] what the wind tears off it
		SeaBand = 115897497834711, -- [sea_band.png] the water a blade drags, tiles along it
		-- The heavy holy strike, made by roblox/models/strikefx/holy_textures.py (out/heavy). While one is 0 holy keeps its combo look.
		HolyChain = 113307536218008, -- [holy_chain.png] four links of a golden chain, tiles along it
		HolyCuff = 132961355092620, -- [holy_cuff.png] the shackle at its end
		HolyShaft = 109525345283188, -- [holy_shaft.png] the light that comes down
		HolyFall = 82680984943338, -- [holy_fall.png] glints that run down it, tiles
		HolyPool = 76207600419804, -- [holy_pool.png] its light on the ground
		HolyBand = 130454036929868, -- [holy_band.png] what the blade leaves, tiles along it
		-- The heavy blood strike, made by roblox/models/strikefx/blood_textures.py (out/heavy). While one is 0 blood keeps its older look.
		BloodBand = 98075052209412, -- [blood_band.png] the sheet of liquid the blade drags, tiles along it
		BloodThread = 106151702719691, -- [blood_thread.png] one thread of the leash, tiles
		BloodCoat = 121940704101660, -- [blood_coat.png] what lies over the blade that has drunk
		BloodPool = 76603821849382, -- [blood_pool.png] what gathers on the ground behind them
		-- The nature strike, made by roblox/models/strikefx/nature_textures.py (out/heavy), in their own colours. While one is 0 its strikes are plain white.
		NaturePetal = 132371419188430, -- [nature_petal.png] 4x4 flipbook, painted without colour: one petal as it tumbles
		NaturePetalStream = 118383330415255, -- [nature_petal_stream.png] a wind full of them, tiles along it
		NatureLeaf = 96271235874496, -- [nature_leaf.png] 4x4 flipbook, painted without colour: one leaf as it tumbles
		NatureLeafStream = 114172662639156, -- [nature_leaf_stream.png] a wind full of them, tiles along it
		NatureNeedle = 136502748544664, -- [nature_needle.png] 4x4 flipbook, painted without colour: one pair of needles as it tumbles
		NatureNeedleStream = 110728814405165, -- [nature_needle_stream.png] a wind full of them, tiles along it
		NatureSeed = 109268530361868, -- [nature_seed.png] 4x4 flipbook, painted without colour: one winged seed as it tumbles
		NatureSeedStream = 103164725997987, -- [nature_seed_stream.png] a wind full of them, tiles along it
		NatureBloom = 70632045535660, -- [nature_bloom.png] 4x4 flipbook, painted without colour: one snow blossom as it tumbles
		NatureBloomStream = 79156017470497, -- [nature_bloom_stream.png] a wind full of them, tiles along it
		-- The death strike, made by roblox/models/strikefx/death_textures.py (out/heavy). While one is 0 its strikes are plain white.
		DeathBand = 120860507607736, -- [death_band.png] a cut out of the world, tiles along it
		DeathBound = 79753232482503, -- [death_bound.png] a ruled line that loses its order towards the foot
		DeathRot = 136380682900618, -- [death_rot.png] black that breaks up what it lies on, tiles
		DeathShred = 85404759300709, -- [death_shred.png] 4x4 flipbook: a piece that is less and less
		DeathFlash = 82910394877283, -- [death_flash.png] the one light at the end
		-- The plain strike, made by roblox/models/strikefx/plain_textures.py (out/heavy). While one is 0 the white ribbon of StrikeFX is drawn.
		PlainBand = 117686340037700, -- [plain_band.png] the cut, tiles along it
		PlainLine = 123108601496479, -- [plain_line.png] half of the line that snaps
		PlainGrass = 103206772103760, -- [plain_grass.png] a torn blade of grass
		PlainArc = 109789061207039, -- [plain_arc.png] the cut that flies on
		-- The force strike, made by roblox/models/strikefx/force_textures.py (out/heavy). While one is 0 its strikes are plain white.
		ForceCap = 73419936370335, -- [force_cap.png] the front of the weight, seen from the side
		ForceRing = 94650880910290, -- [force_ring.png] the shock that runs out over the ground
		ForceCrater = 137382628199729, -- [force_crater.png] ground that has given way, its cracks
		-- The ash strike, made by roblox/models/strikefx/ash_textures.py (out/heavy). While one is 0 its strikes are plain white.
		AshInk = 132396660765576, -- [ash_ink.png] a strand of colour that leaves a body, white so it takes any colour
		AshFlake = 128174427650868, -- [ash_flake.png] 4x4 flipbook: a burnt flake that curls as it falls
		AshGround = 103083005559694, -- [ash_ground.png] ash that lies on the ground
		AshBand = 86363279345508, -- [ash_band.png] the cut, tiles along it
		-- Amaria's corruption strike, made by roblox/models/strikefx/corruption_textures.py (out/heavy). While one is 0 its strikes are plain white.
		WishSheet = 133629200583564, -- [wish_sheet.png] a swing that stays: pale linen with straight wine lines, tiles along it
		WishLine = 139305018399674, -- [wish_line.png] one of the lines on a body
		WishPluck = 87421626779939, -- [wish_pluck.png] the same line while it swings like a string
		WishGround = 77120159406270, -- [wish_ground.png] torn pieces of lines on the ground
		BreathFrostCloud = 0, -- [breath_frost_cloud.png] 8x8 flipbook of curling fog, for a creature's cold breath (BreathData)
	},

	-- Colours of the strike look. Change them here for everyone, per weapon in Weapons, or per character with the
	-- attributes named in Attributes (a Color3 on the character model: a skill, a curse, a faction can set them).
	-- Order: character attribute, then the school of the strike (Schools), then FxColor (rim only), then the weapon's entry, then the defaults.
	Colors = {
		Body = Theme.Strike.Cut, -- the body of the stroke and crescent (plain white: owner, Dec 21)
		Rim = Theme.Strike.Cut, -- the light edge, and the starburst, core frame, sparks, thrust ring and speed lines
		Weapons = {
			-- example: Katana = { Body = Theme.Strike.Cut, Rim = Theme.Color.Gold },
		},
		Attributes = { Body = "StrikeBody", Rim = "StrikeRim" },
	},

	-- The weapon's own swing trail (made by the combat client on every swing) is restyled into the ink stroke,
	-- so the stroke is drawn exactly where each blade travels. Only when Assets.InkTrail is set.
	Trail = {
		LifeScale = 1.6, -- the stroke lingers this much longer than the combat client's trail
		KeepTint = 0, -- share of the combat client's colour mixed into the rim: none, a plain strike is white (the heavy's warning is its wind-up glint)
		LightEmission = 0, -- two-value ink: no glow
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.65, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		}),
		WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.45) }),
	},

	-- The slash ribbon (Dec 17, user: the crescent "doesnt follow the swords motion"): a band of Beams laid on the
	-- exact path the blade swept, from the blade's root to just past its tip, smoothed between frames (Catmull-Rom
	-- tangents as Bezier curves). Drawn live while the blade moves (the weapon's own trail is hidden then), then it
	-- stays where it was cut and dissolves tail first. Thrusts still use the thrust mesh below.
	-- Which part of the blade's way is the cut (StrikeFX.cutOf); measured on the real moves of 22 weapons (tools: strikeschools/test/moves).
	Cut = {
		Speed = 18, -- studs per second the tip must reach (the slowest real thrust, a dagger's air stab, peaks at 25, a heavy at 540)
		Known = 8, -- the same where the animation is known: then it is a blow for sure, only a slow one (a dagger pushed in from close by)
		More = 0.3, -- and, where the animation is known, a further round this share of the move's fastest frame
		Faster = 1.25, -- what comes before the blow and is this much faster than it is the wind-up
		Slow = 0.25, -- share of its fastest speed under which the cut is over
		Turn = -0.2, -- it is also over once the tip travels this much against its fastest moment (cosine: -0.2 = 102 degrees)
		Behind = 190, -- its beginning may turn so many degrees when it goes round the same way: a heavy starts behind the shoulder
		Short = 2.5, -- studs; of a shorter one (a jab) all that is fast is drawn, whichever way it wavers
		Whirl = 0.9, Round = 150, -- except in a whirl, where the blade keeps circling level (cosine of its turning axis to straight up): so many degrees to each side of that moment
		Again = 0.3, -- a whirl that goes on at this share of its fastest speed draws its next round as a cut of its own
		Still = 0.02, Wait = 0.1, -- less than so many studs is a frame without movement, which counts as a stop only after so many seconds
		Freeze = 0.25, -- where the animation is known, it may stand still this long in the middle of a cut (the longest hit freeze is 0.1)
		Fine = 6, FineMost = 12, -- a fast blade jumps 90 degrees and more in one frame: its way in between is read from the animation (SwingWay) in so many steps per animation frame, at most so many per frame on screen
		Step = 25, Way = 2.5, Pivot = 0.9, -- where the animation is not known: an arc round the shoulder (so far over the root) in steps of at most so many degrees and studs
		Most = 240, -- points kept of one swing
	},

	Ribbon = {
		Enabled = true, -- false = the fitted crescent mesh and the weapon's own trail, as before
		Keys = 8, -- points along the swept path (Keys - 1 beams per layer)
		Segments = 6, -- Beam.Segments per beam (curve smoothness)
		Inner = 0, -- where the band starts along the blade (0 = trail base, 1 = tip): the whole blade cuts (critic Dec 17)
		Tilt = 0.32, -- how far the inner side of a level round is lifted, for each stud of blade (18 degrees), so that it has width from the side
		Outer = 1.04, -- where it ends: just past the tip, under half a stud (critic Dec 24)
		Taper = { 0.02, 0.75 }, -- band width share at the tail and at the head (the head is where the blade is); 0.75 keeps the opponent readable through a heavy (critic)
		TaperCurve = 0.7,
		Slim = 0.25, -- the band is never wider than this share of the length drawn so far
		Rim = 0.16, -- share of the band drawn as the rim along its outer edge
		RimZ = 0.05, -- studs the rim is drawn toward the camera over the body
		Alpha = { 0.1, 0 }, -- starting transparency, light to heavy
		FlatAlpha = 0.6, -- the same for the body while its texture (StrikeCut) is missing: a flat band must stay thin
		LightEmission = 0.6, -- 1 = pure light (lost on bright ground), 0 = paint
		Linger = { 0.15, 0.2 }, Close = 0.25, Head = 0.6, -- the head is the band from this share of its length on; Close = share of it in which the head closes to a point; seconds it stays after the blade stops, light to heavy
		Grow = { 1, 1.03 }, -- outward spread from the blade's turning point while it dissolves
		Drift = { 0, 0.2 }, -- studs it drifts along the swing's facing while it dissolves
		WidthAxis = "Y", -- the attachment axis a Beam's width runs along (FaceCamera off): Y, seen in Studio Dec 17 (Z left the rim floating beside the band)
		Textures = { Body = "StrikeCut" }, -- Assets key; the image fades from the edge to the root across the band
		Mirror = true, -- the engine lays the right side of a beam's image toward the attachment's -Y: turned, or the band is bright at its root and empty at its edge (seen in Studio Dec 22)
		Pool = 8, -- ribbons kept ready
	},

	-- A thrust's gust: a narrow cone of air along the shaft, drawn while the point drives forward and for Seconds after
	-- (critic Dec 22: by day the old strands could hardly be seen).
	Gust = {
		Length = { 6, 7 }, Width = { 1.2, 1.6 }, -- studs, light to heavy; long enough to show in front of a body the point went through
		Shoulder = 0.5, -- share of the length behind its point where it is widest
		Chest = 0.8, Least = 1.5, -- studs before the middle of the one who thrusts where it begins; the shortest it can be
		Ahead = 0.4, Travel = 0.6, -- studs its point runs ahead of the blade, and pushes on after the thrust
		Seconds = 0.12, Alpha = 0.05, Core = 0.35, -- Alpha = clearness at the shoulder (the point is solid), Core = bright middle, share of the width
		Texture = "HolyStrikeShaft", -- a band that is soft on both sides
	},

	-- The crescent that flies off the swing: a mesh fitted to the arc the blade really travelled (its tilt, its
	-- radius, its middle), then carried on along the swing's facing. Templates are MeshParts in
	-- ReplicatedStorage[Folder] (imported FBX from the same tool, ink_stroke.png as TextureID, DoubleSided on).
	-- Without them the part-built crescent in Wind is drawn instead.
	Crescent = {
		Folder = "StrikeAssets",
		HeavyFrom = 0.5, -- strength from which the wide 165 degree crescent is used
		MaxRadius = 9, -- studs: a fitted turning point further than this from the tip is ignored
		Out = 1.06, -- radius share: the crescent sits just outside the tip's path (the air pushed, not the blade)
		Scale = { 1, 1.12 }, -- light to heavy
		Alpha = { 0.12, 0 }, -- starting transparency; the texture carries its own two values
		Flip = true, -- mirrors the mesh: the head (thick end) sits where the blade ended (user Dec 17: it showed at the start)
		ThrustWidth = { 2, 3.4 }, -- thrust strands' width scale, light to heavy
		ThrustLength = 1.3, -- thrust gust length as a share of the blade's straight travel
		Pool = 12,
		Material = Enum.Material.SmoothPlastic,
		-- colourable crescents: SurfaceAppearance templates in the same folder (ColorMap = the masks, AlphaMode Transparency),
		-- cloned onto a body copy and a rim copy of the mesh and tinted by Colors; without them the mesh's own TextureID is used
		Looks = { Body = "InkBodyLook", Rim = "InkRimLook", Thrust = "ThrustLook" },
		RimLift = 0.03, -- studs the rim copy sits toward the camera, so it always draws over the body
		-- each mesh at unit radius (unit length for the thrust), in Roblox axes: size and the box centre's
		-- offset from the arc's centre; from out/mesh_bounds.json
		Shapes = {
			SlashLight = { Size = Vector3.new(1.7321, 0.0104, 0.501), Centre = Vector3.new(0, 0.0052, -0.7495) },
			SlashHeavy = { Size = Vector3.new(1.9829, 0.0208, 0.8697), Centre = Vector3.new(0, 0.0104, -0.5651) },
			SlashThrust = { Size = Vector3.new(0.3304, 0.3263, 1), Centre = Vector3.new(-0.012, -0.0092, -0.5) },
		},
	},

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
		Thrust = 0.6, -- a strike whose point travels along the blade for this share of its way or more is a thrust: a straight gust instead
		Grass = { 0.5, 1 }, -- strength of the grass laid flat along the wind's path
		Max = { [0] = 2, 3, 6, 10 }, -- live crescents/ribbons by quality level (level 0 still draws every swing's ribbon: the gameplay read)
		-- level 0 (gameplay-critical hit marker only): one flat card, for heavies and finishers alone
		Level0MinStrength = 0.6,
		-- a thin fog strand along the trailing edge: gone on dark ground, the silhouette on snow, sand and gold
		Rim = { Color = Theme.Color.Fog, Alpha = 0.55, Behind = 0.06, Width = 0.08 },
		Level0Material = Enum.Material.SmoothPlastic,
	},

	-- Where a hit lands: a small stack of short layers (the Archived recipe), at the blade's tip, thrown along
	-- the blade's travel. Layers without an uploaded image are skipped. Flash = a big hard flash: only while the safety gate (Schools.Flash) allows it. Count tables are by quality level.
	-- Star = the mark of a plain or fire hit; kept small and short, it must never hide the face and tells of the one hit. Schools with OwnHit draw none.
	Contact = {
		Kinds = { light = 0.3, sprint = 0.55, air = 0.55, heavy = 0.8, skill = 0.8, finisher = 1 }, -- strength; other kinds draw no contact
		Slots = 6, -- hits drawn at once (round robin)
		Reach = 1.1, -- studs from the hit limb's centre toward the blade tip
		Remember = 0.35, -- seconds a finished swing still counts as the one that landed
		Layers = {
			Starburst = { Asset = "Starburst", Star = true, Flipbook = true, Life = { 0.04, 0.04 }, Speed = { 0, 0 }, Spread = 0, Size = { 1.1, 1.3 }, Heavy = 1.5, Alpha = { 0, 0.2 }, Count = { [0] = 1, 1, 1, 1 }, Tint = "Rim", Color = Theme.Color.Ink, ZOffset = 1.5, Spin = true },
			Core = { Asset = "Core", Star = true, Flash = true, Life = { 0.034, 0.034 }, Speed = { 0, 0 }, Spread = 0, Size = { 1.8, 1.8 }, Heavy = 1.4, Alpha = { 0, 0 }, Count = { [0] = 1, 1, 1, 1 }, Tint = "Rim", Color = Theme.Color.Ink, ZOffset = 2, Spin = true },
			Sparks = { Asset = "Spark", Life = { 0.08, 0.12 }, Speed = { 8, 14 }, Spread = 35, Drag = 8, Acceleration = Vector3.zero, Velocity = true, Size = { 0.15, 0 }, Heavy = 1.2, Alpha = { 0, 0.3 }, Count = { [0] = 2, 3, 6, 8 }, Tint = "Rim", Color = Theme.Color.Ink, ZOffset = 1 }, -- flat short slivers that stay within a body width: a flash, not debris (critic)
			Splatter = { Asset = "Splatter", Flipbook = true, Blood = true, Life = { 0.14, 0.2 }, Speed = { 5, 10 }, Spread = 25, Acceleration = Vector3.new(0, -60, 0), Size = { 0.9, 1.3 }, Heavy = 1.25, Alpha = { 0.1, 0.3 }, Count = { [0] = 0, 1, 1, 1 }, Color = Theme.Color.Blood:Lerp(Theme.Color.Bg, 0.35), ZOffset = 1, Spin = true },
			Dust = { Asset = "Dust", Dust = true, Life = { 0.45, 0.7 }, Speed = { 3, 6 }, Spread = 60, Drag = 4, Size = { 0.8, 2.4 }, Heavy = 1.3, Alpha = { 0.5, 1 }, Count = { [0] = 0, 0, 2, 3 }, Color = Theme.Color.Ink:Lerp(Theme.Color.Fog, 0.6), LightInfluence = 1 },
			-- a finisher's dust column, rising from the ground under the one who fell
			Column = { Asset = "Dust", Dust = true, Ground = true, Finisher = true, Life = { 0.9, 1.4 }, Speed = { 8, 14 }, Spread = 18, Drag = 2.5, Size = { 1.5, 5 }, Heavy = 1, Alpha = { 0.2, 1 }, Count = { [0] = 0, 0, 6, 10 }, Color = Theme.Color.Ink:Lerp(Theme.Color.Fog, 0.45), LightInfluence = 1 },
		},
		-- the body that was hit flashes in the strike's own rim colour (Highlight; the engine allows 31 at once); Reduced = its alpha with the reduced flashing setting
		Flash = { Alpha = 0.68, Reduced = 0.88, In = 0.03, Out = 0.07, Max = { [0] = 2, 4, 6, 8 } },
		-- heavies and finishers: ink speed lines shoot along the ground under the striker
		Lines = { From = 0.75, Count = { [0] = 0, 3, 5, 6 }, Length = { 2, 4 }, Width = { 0.04, 0.08 }, Thick = 0.02, Side = 1.6, Start = { -1, 1 }, Travel = 5, Seconds = 0.25, Lift = 0.03, Down = 7, Tint = "Rim", Color = Theme.Color.Ink },
	},

	-- One row per school of magic (looks approved by the owner Dec 21-22; previews: tools/strikepreview/scene3d).
	-- A character strikes in a school while the server attribute Attribute names it (StrikeSchoolServer); without it the
	-- strike is plain white. Looks only: hit timing, range and damage never depend on a row.
	-- Every { [0] = ... } table is by quality level: level 0 keeps one simple shape per school so it can still be told apart.
	Schools = {
		Attribute = "StrikeSchool",
		-- "combo" = the strikes redesigned as whole combos (owner, Dec 24; rows in StrikeComboData, drawn by StrikeCombos),
		-- "heavy" = StrikeStorm for the storm, the combos for the rest; "combo" = the quieter storm; "classic" = the looks below, one strike at a time. A workspace attribute of the name LookAttribute wins, so the two can be compared in Play.
		Look = "heavy", LookAttribute = "StrikeLook", Combo = ComboRows,
		-- schools whose new look is in the place but still waits for the owner's yes: they show the classic one unless the attribute says "combo"
		Waiting = {} :: { [string]: boolean },
		Order = { "fire", "storm", "sea", "holy", "blood", "nature", "death", "force", "ash", "corruption" },
		Far = 60, -- studs from the camera beyond which only the cut is drawn, in the school's colour
		-- how big a strike is, by the weapon in the hand (its attribute "Weapon"): a dagger never throws a greatsword's wave. A weapon that
		-- is not here has the full size. What it scales in a row is that row's Fits; what a row throws as particles follows by itself.
		WeaponSize = {
			Fists = 0.7, Dagger = 0.7, Karambit = 0.7, Kali = 0.75, TwinBlades = 0.75, Gladius = 0.8,
			Rapier = 0.85, Sabre = 0.87, Katana = 0.87, Sword = 0.87, Mace = 0.87, VikingAxe = 0.87, Bo = 0.9, Longsword = 0.93,
			Doubletide = 0.9, Drakespine = 0.93,
		} :: { [string]: number },
		-- and what shape it has (owner's critic, Jan 1: weight from shape, not only from size): "point" drives one narrow stream straight through,
		-- "thin" is wide, slim and quick, "blunt" is short, broad and low and the ground answers. A row's Forms say by how much its numbers change.
		WeaponForm = {
			Rapier = "point", Spear = "point", Qiang = "point", Hoplite = "point", Sabre = "thin", Karambit = "thin",
			Mace = "blunt", Greataxe = "blunt", Battleaxe = "blunt", VikingAxe = "blunt",
			Gatekey = "point", Bellbreaker = "blunt",
		} :: { [string]: string },
		Remember = 0.35, -- seconds a finished swing still owns the hit that lands late
		Night = { From = 18.5, To = 5.5 }, -- Lighting.ClockTime between which the night values are used
		-- flashing safety, for every strike of every player together on this screen: at most PerSecond big flashes in any
		-- second, one per strike, none at all while the player attribute Attribute is on (menu: Settings, Flashes)
		Flash = { PerSecond = 3, Window = 1.35, Attribute = "ReducedFlashing" }, -- Window: a second plus the time a bolt may wait for its cut to end
		Lights = { [0] = 0, 1, 3, 4 }, -- point lights at once (no shadows)
		Nodes = { [0] = 6, 12, 24, 36 }, -- emitter points, reused round robin
		StandIn = { FireStrikeFlame = "Dust", StrikeGlow = "Spark", SeaStrikeDrop = "Spark" },
		-- Cut: colours of the ribbon, seconds it lingers, share of the plain width, Emission (1 = light, 0 = paint; light colours turn
		-- white on a bright sky). Only the plain strike is white: a school's cut has its colour and lets go at once.  Life: seconds the element lasts.
		-- Cap: elements of this school alive at once (fire: burning swings).
		Rows = {
			fire = {
				Name = "Fire", Element = "Fire",
				Cut = { Body = Theme.Strike.Fire, Rim = Theme.Strike.FireHot, Linger = { 0.05, 0.06 }, Width = 0.7, Emission = 0.5 },
				Light = { Color = Theme.Strike.Fire, Brightness = 2.4, Range = 14, Fade = 0.35 },
				Cap = { [0] = 2, 2, 4, 6 },
				-- flames are born along the blade's path: dark soft bodies first, bright cores over them, a few embers
				Spacing = { [0] = 2.6, 1.8, 1.2, 0.9 }, -- studs of blade path per flame point
				PerFrame = 5, -- flame points one frame may add
				Along = 0.85, -- where on the blade (0 = root, 1 = tip)
				Carry = 0.3, -- push along the cut: studs/s2 per stud/s of the blade
				OnHit = 3, -- a hit burns like this many flame points at once
				Puffs = {
					Body = { Asset = "FireStrikeFlame", Flipbook = 4, Life = { 0.38, 0.5 }, Speed = { 1, 3 }, Spread = 25, Rise = 9, Drag = 3, Size = { 2, 3 }, Alpha = { 0.3, 0.75 }, Emission = 0.15, Colors = { Theme.Strike.Fire, Theme.Strike.FireDeep }, ZOffset = 0, Count = { [0] = 1, 1, 1, 2 } },
					Core = { Asset = "FireStrikeFlame", Flipbook = 4, Life = { 0.26, 0.36 }, Speed = { 1, 3 }, Spread = 20, Rise = 9, Drag = 3, Size = { 1.4, 1.9 }, Alpha = { 0.05, 0.6 }, Emission = 0.9, Colors = { Theme.Strike.FireCore, Theme.Strike.FireHot, Theme.Strike.Fire }, ZOffset = 0.6, Count = { [0] = 1, 1, 1, 1 } },
					Ember = { Asset = "StrikeGlow", Life = { 0.4, 0.8 }, Speed = { 3, 8 }, Spread = 60, Rise = 5, Drag = 2, Size = { 0.12, 0.03 }, Alpha = { 0, 0.5 }, Emission = 1, Colors = { Theme.Strike.FireHot }, ZOffset = 1, Count = { [0] = 0, 0, 1, 1 } },
				},
			},
			storm = {
				Name = "Storm", Element = "Storm", OwnHit = true, NoSparks = true,
				Cut = { Body = Theme.Strike.StormGlow, Rim = Theme.Strike.Storm, Linger = { 0.06, 0.06 }, Width = 0.5, Emission = 0.15, Yields = true }, -- Yields = fades from the moment the bolt falls, so the two never compete
				Light = { Color = Theme.Strike.StormLight, Brightness = 2.4, Range = 11, Fade = 0.2, Hard = 0.034, Rest = 0.55, Flash = true },
				Life = 0.24, Cap = { [0] = 1, 2, 2, 3 },
				-- one bolt out of the sky, down past the far side of the one who is hit and into the ground at their feet; it takes a new shape at each of Shapes, never dark in between, thinning to the end
				Shapes = { 0, 0.067, 0.134, 0.2 }, Follow = 0.015, -- seconds after the hit it strikes
				Along = 0.85,
				Glow = Theme.Strike.StormGlow, GlowDay = 0.15, GlowNight = 0.6, Core = Theme.Strike.StormCore, -- outer band and its light by day and night, thin core
				Sky = 9, Slant = 2.6, Past = 1.1, GroundReach = 12, -- studs above the hit it starts, sideways lean of its top, how far past the body it runs; a strike that hits nobody comes down where the blade ended
				Kinks = { [0] = 5, 8, 9, 10 }, Kink = { 0.15, 0.7 }, Uneven = 0.35, -- pieces from top to bottom, never turning back up; studs each corner stands out, left and right in turn; how unlike their lengths are
				Branches = { [0] = 0, 1, 2, 3 }, BranchShare = { 0.2, 0.32 }, BranchFrom = { 0.2, 0.75 }, BranchSplits = 2, BranchRough = { 0.22, 0.16 }, -- length as a share of the bolt, where on it they leave
				Width = { 1.3, 0.4 }, BranchWidth = { 0.55, 0 }, -- studs at the top and at the end
				CoreShare = 0.3, -- white core, share of the glow's width
				Puffs = {
					Star = { Asset = "Spark", Life = { 0.08, 0.12 }, Speed = { 8, 14 }, Spread = 40, Drag = 6, Size = { 0.08, 0 }, Alpha = { 0, 0.2 }, Emission = 1, Velocity = true, Colors = { Theme.Strike.StormCore }, ZOffset = 1.5, Count = { [0] = 3, 4, 5, 6 } },
					Ground = { Asset = "Spark", Life = { 0.25, 0.35 }, Speed = { 5, 10 }, Spread = 50, Rise = -36, Size = { 0.14, 0.03 }, Alpha = { 0, 0.4 }, Emission = 1, Velocity = true, Colors = { Theme.Strike.Storm }, ZOffset = 0.5, Count = { [0] = 0, 0, 4, 6 } },
				},
			},
			sea = {
				Name = "Sea", Element = "Sea", OwnHit = true,
				Cut = { Body = Theme.Strike.SeaPale, Rim = Theme.Strike.SeaPale:Lerp(Theme.Strike.SeaFoam, 0.4), Linger = { 0.04, 0.05 }, Width = 0.4, Emission = 0.1 },
				Water = Theme.Strike.Sea:Lerp(Theme.Strike.SeaDeep, 0.45), Foam = Theme.Strike.SeaFoam,
				NightBody = 0.6, NightEdge = 0.95, -- brightness at night: water dark, foam edge kept readable; the sea gives no light
				Life = 0.8, Cap = { [0] = 1, 2, 2, 3 },
				-- heavy strips of water on a leash: thrown off the blade, joined by soft springs, they overshoot, fall and pour out
				Strands = { -- Share = width, Delay = seconds behind the blade, Drag, Side = studs off the path, Scroll and From = speed and start of its texture (never two alike)
					{ Share = 1, Delay = 0, Drag = 6, Side = 0, Scroll = 2, From = 0 },
					{ Share = 0.42, Delay = 0.02, Drag = 8, Side = 0.35, Scroll = 2.7, From = 0.37 },
					{ Share = 0.34, Delay = 0.04, Drag = 11, Side = -0.3, Scroll = 1.5, From = 0.71 },
				},
				Count = { [0] = 1, 1, 2, 3 }, -- strands drawn
				Part = 0.75, -- the strips leave the cut as one body of water and have parted at this share of their length
				Streaks = { From = 2, Color = Theme.Strike.SeaPale, Alpha = 0.55, Lines = { { Out = -0.27, Share = 0.1 }, { Out = 0.06, Share = 0.07 } } }, -- light running along the first strip: lowest level; place and width as shares of its width
				Points = { [0] = 5, 6, 8, 9 }, -- points per strand
				Along = 0.92, Gap = 1.2, Carry = 0.4, -- Gap = studs of path between two points; Carry = share of the blade's speed
				MaxSpeed = 34, FallAfter = 0.12, Gravity = 60, Spring = 90, Rest = 0.7,
				Push = 130, PushFor = 0.14, NoReturn = 0.85, Pours = 2, PourFrom = 3.5, Foot = 1.3, -- thrown on past the target: studs/s2, seconds; share of the swing's way back that is dropped; crowns per strand, how far ahead of the fighter they start; studs over which the band dissolves above the ground
				-- where the first strand lands a flat card runs on along the ground: a dark film, a torn foam rim at its front
				Card = { Element = "SeaCard", Cap = { [0] = 0, 1, 2, 3 }, From = 1, Film = Theme.Strike.SeaDeep, FilmAlpha = 0.5, FoamAlpha = 0.35, Length = { 2, 5 }, Slide = 2.2, Seconds = 0.5, Lift = 0.05 }, -- length twice the width
				Width = 2.2, Clear = 0.06, EdgeShare = 0.24, EdgeOut = 0.36, EdgeAlpha = 0.7, FoamFrom = 1, -- the foam lip: share of the width, how far out from the middle, opacity; FoamFrom = lowest level that draws it
				Puffs = {
					Crown = { Asset = "SeaStrikeDrop", Life = { 0.3, 0.42 }, Speed = { 9, 15 }, Spread = 38, Rise = -30, Size = { 0.16, 0.06 }, Alpha = { 0.1, 0.7 }, Emission = 0, Velocity = true, Colors = { Theme.Strike.SeaFoam, Theme.Strike.SeaPale }, ZOffset = 0.3, Count = { [0] = 3, 6, 9, 12 } },
				},
			},
			holy = {
				Name = "Holy", Element = "Holy", OwnHit = true,
				-- the cut hangs dead still, then hands its light over to straight parallel shafts on the one who was hit
				Cut = { Body = Theme.Strike.Holy, Rim = Theme.Strike.HolyCore, Linger = { 0.35, 0.35 }, Still = true, Emission = 0.35, Soft = "HolyStrikeShaft", Core = 0.4 }, -- Soft = one soft band with this image, its hot core down the middle, Core of the width
				Light = { Color = Theme.Strike.HolyLight, Brightness = 1.6, Range = 14, Fade = 0.95, Rise = 0.15 },
				Life = 0.8, Cap = { [0] = 1, 2, 3, 4 },
				Top = 0.35, -- share of its height from which a shaft fades away into the sky
				Shafts = { -- Side = studs across the view from the middle one, Strength = 1 - transparency; the first ones are kept at low levels
					{ Side = 0, Strength = 0.35, Width = 2.2, Height = 11 },
					{ Side = -1.9, Strength = 0.28, Width = 1.2, Height = 9.4 },
					{ Side = 1.8, Strength = 0.28, Width = 0.9, Height = 8.6 },
					{ Side = -3.5, Strength = 0.24, Width = 0.8, Height = 8.2 },
					{ Side = 4, Strength = 0.22, Width = 1.4, Height = 9 },
				},
				Count = { [0] = 1, 3, 5, 5 },
				Shaft = Theme.Strike.Holy:Lerp(Theme.Strike.HolyLight, 0.3), Glow = { Day = 0.5, Night = 1 }, Power = { Day = 3.6, Night = 2 }, -- by day light added to a bright sky burns out to white: there the shafts are partly paint, and stronger
				MoteSide = 1.8, -- the motes rise from the ground this far to each side, never past the face
				Lean = 8, -- degrees, all the same way: parallel is what tells light from fire
				Start = 0.12, Swell = 0.18, Release = 0.35, ReleaseTime = 0.45, Edge = 2.5, -- the dark rises from the ground as one soft edge, Edge studs deep
				Puffs = {
					Mote = { Asset = "StrikeGlow", Life = { 0.5, 0.7 }, Speed = { 2, 5 }, Spread = 70, Drag = 3, Size = { 0.16, 0.05 }, Alpha = { 0.3, 0.8 }, Emission = 1, Colors = { Theme.Strike.Holy }, ZOffset = 0.5, Count = { [0] = 0, 0, 4, 6 } },
				},
			},
			blood = {
				Name = "Blood", Element = "Blood", OwnHit = true, NoDust = true,
				-- a thin plain cut darkened toward wine; then the owner's wish (Dec 22): it splashes out behind the one who was
				-- cut, hangs there fluid in the air, and is drawn back into the blade when the combo ends
				Cut = { Body = Theme.Strike.BloodEdge:Lerp(Theme.Strike.Blood, 0.7), Rim = Theme.Strike.BloodEdge:Lerp(Theme.Strike.Blood, 0.35), Linger = { 0.05, 0.06 }, Width = 0.5, Emission = 0 },
				Shapes = { "BloodStrikeSplashA", "BloodStrikeSplashB" }, -- skinned meshes in ReplicatedStorage.StrikeAssets, each with a "...Glow" shell; without them the plain drops are drawn
				Body = Theme.Strike.Blood:Lerp(Theme.Strike.BloodEdge, 0.35), Material = Enum.Material.SmoothPlastic, Shine = 0.12, -- near-black and wet
				Edge = Theme.Strike.BloodGlow, Glow = { Day = 0.25, Night = 0.1 }, GlowFrom = 1, -- the rim round it: transparency by day and night, lowest level that draws it
				Life = 1.5, -- seconds after the last hit before a broken combo's blood fades
				Fade = 0.35, Longest = 8, -- seconds a splash can hang at most, however long the combo
				Cap = { [0] = 2, 3, 5, 6 }, PerVictim = { [0] = 1, 2, 3, 3 },
				SplitAt = 0.16, -- seconds after the hit its loose drops come off the fingers
				Out = 1.3, Reach = { 0.75, 1 }, Lift = 0.38, Throw = 7.5, Creep = 0.05, -- studs behind the body it starts, size light to heavy, upward lean, how fast it is thrown, share it drifts on per second
				Sway = 0.38, SwayRate = 1.9, Ripple = 0.5, -- studs it flows; a later hit knocks the older liquid this far
				-- a finisher's recovery lasts 0.50 to 0.73 s (Movesets), so the last blood arrives as the fighter settles back into guard;
				-- it follows the blade's tip wherever that is. Not faster: the owner found the first lashback too fast
				Return = {
					After = 0.1, Time = 0.26, Stagger = 0.18, Next = 0.05, -- after a finisher: seconds; seconds per joint, spread along a finger, wait of each older splash
					Over = 4.6, Behind = 0.6, -- where it gathers: studs above the victim's root (2 clear of the head) and behind it
					-- from there a thin stream runs over to the blade: the tip when it is held up, else the hilt, from above; never in front of the victim
					Stream = { Strands = { [0] = 1, 2, 2, 2 }, Points = 8, From = 0.23, Run = 0.18, Tail = 0.46, TailRun = 0.2, Width = { 0.6, 0.2 }, Twist = 0.17, Turns = 1.5, Spin = 7, Scroll = 5, Soft = 0.18, Lift = 0.8, Bow = 2 }, -- seconds after the pull starts; studs at the gathering point and at the blade; Twist = studs the strands stand off the middle; Lift, Bow = studs its bend rises, and stands out to the sword hand so it comes down beside the head
				},
				Own = { Size = 0.6, Alpha = 0.55 }, -- on the victim's own screen it is smaller and see-through: it hangs before their camera
				Puffs = {
					-- gone before the stream is: nothing of it stays behind
					Drop = { Asset = "StrikeGlow", Life = { 0.35, 0.5 }, Speed = { 2, 5 }, Spread = 40, Drag = 5, Size = { 0.24, 0.12 }, Alpha = { 0, 0.3 }, Emission = 0, Colors = { Theme.Strike.Blood }, Count = { [0] = 0, 0, 5, 10 } },
				},
			},
			-- the newer schools have only their heavy look (StrikeComboData): until its pictures are uploaded their strikes are plain white
			nature = { Name = "Nature", New = true },
			death = { Name = "Death", New = true },
			force = { Name = "Force", New = true },
			ash = { Name = "Ash", New = true },
			corruption = { Name = "Corruption", New = true },
		} :: { [string]: any },
	},

	-- Blood from a hit on flesh: drops thrown along the blow that splash where they land and fade.
	Blood = {
		-- toned down Dec 17 (an upload elsewhere got the account flagged for excessive blood): few drops, dark ink-wine, short-lived
		Drops = { light = 2, heavy = 4, skill = 4, finisher = 6, sprint = 3, air = 3, spell = 0, bump = 0 },
		Share = { [0] = 0, 0.4, 0.7, 1 }, -- of those, by quality level
		Speed = { 9, 18 }, -- studs/s along the blow
		Rise = { 3, 9 },
		Spread = 5, -- studs/s sideways scatter
		Gravity = 0.55, -- share of workspace.Gravity (drops are a little floaty, so they read)
		Size = { 0.1, 0.22 },
		Color = Theme.Color.Blood:Lerp(Theme.Color.Bg, 0.35),
		Splat = { Size = { 0.35, 0.8 }, Thick = 0.03, Darken = 0.75, Stay = 6, Fade = 2, Vary = { 0.55, 1.5 }, Long = { 0.5, 1 }, Join = 0.4 }, -- no two alike: size, width for its length, how often a smaller one runs into it
		MaxDrops = 30,
		MaxSplats = { [0] = 3, 6, 10, 14 },
		Level0Splat = true, -- level 0: no drops, one splat under the hit
		DropLife = 1.6, -- a drop that never lands is gone after this
	},

	-- Cracks: a body thrown into a wall or slammed to the floor breaks the surface it hits.
	Crack = {
		Reactions = { knockdown = true, stagger = true }, -- hit reactions that can throw a body hard enough
		Watch = 0.45, -- seconds after the hit a thrown body is followed for a wall
		Reach = 2.4, -- studs ahead of the body's centre a wall must be
		FloorAfter = 0.3, -- a knockdown cracks the floor this long after the hit
		Painted = false, -- true = the uploaded images (Assets.Cracks); their many thin even legs read as a spider (critic, Dec 24)
		Rays = { 3, 5 }, Side = { 0.3, 0.6 }, Bend = 38, -- two halves of one long break, the rest side cracks: their share of its length and width; degrees a piece may turn
		Length = { 1.6, 2.8 }, -- studs per crack ray
		Bends = 3, -- segments per ray
		Width = { 0.18, 0.32 },
		Thick = 0.04,
		Lift = 0.02, -- studs off the surface
		Darken = 0.3, -- crack colour: the surface's own, this bright
		Stay = 14,
		Fade = 3,
		Max = { [0] = 2, 3, 6, 10 }, -- level 0 keeps the crack itself (it marks a knockdown); no chips or dust there
		Fallback = Theme.Color.Fog, -- surface colour when the hit part gives none
		Draw = 0.08, -- seconds the crack takes to run out from the centre (no pop-in)
		NeverTag = "NoCrack",
		DecalSize = { 3.2, 4.6 }, -- studs across, with crack images (Assets.Cracks); else the part-drawn crack above
		DecalFrom = 0.35, -- a decal crack grows from this share of its size over Draw
	},

	-- Chips knocked out of a cracked surface, and a puff of its dust.
	Debris = {
		Count = { [0] = 0, 3, 5, 8 },
		Size = { 0.12, 0.45 }, Flat = { 0.25, 0.5 }, Long = { 0.6, 1.3 }, -- studs; thickness and length for its size
		Speed = { 8, 16 },
		Life = 1.1,
		Dust = { Asset = "Dust", Count = { [0] = 0, 0, 3, 4 }, Life = { 0.5, 0.8 }, Speed = { 2, 5 }, Spread = 60, Drag = 3, Acceleration = Vector3.new(0, 1, 0), Size = { 0.9, 2.4 }, Alpha = { 0.55, 1 }, LightInfluence = 1, Spin = true, Color = Theme.Color.Fog, TowardFog = 0.3 }, -- dust = the surface colour lightened toward fog
	},
}

-- The heavy blood strike is the approved one with a leash: whatever its row does not say, the approved row says.
for key, value in (StrikeData.Schools.Rows :: any).blood do
	if ComboRows.bloodHeavy[key] == nil then ComboRows.bloodHeavy[key] = value end
end

return StrikeData
