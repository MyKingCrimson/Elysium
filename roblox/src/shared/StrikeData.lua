--!strict
-- Purpose: every number and colour of the strike effects (sword wind, blood, cracks in walls and floors), read by StrikeFX.
-- Dependencies: ElysiumTheme (colours, through the world tone).
-- Public: the config table: Range, Assets, Trail, Crescent, Wind, Contact, Blood, Crack, Debris.

local Theme = require((script.Parent :: Instance):WaitForChild("ElysiumTheme")) :: any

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
		Ring = 94117677791162, -- [fx_ring.png] the ring a thrust punches through the air
		Cracks = { 87050333700622, 85847696455494, 95200348093274 }, -- [crack_1.png, crack_2.png, crack_3.png]
		-- colourable stroke: white masks of the ink stroke's dark body and light rim, each tinted by Colors (0 = the baked two-value stroke above)
		InkBody = 108771891169122, -- [ink_body.png]
		InkRim = 137577353729268, -- [ink_rim.png]
	},

	-- Colours of the strike look. Change them here for everyone, per weapon in Weapons, or per character with the
	-- attributes named in Attributes (a Color3 on the character model: a skill, a curse, a faction can set them).
	-- Order: character attribute, then FxColor (rim only), then the weapon's entry, then the defaults.
	Colors = {
		Body = Theme.Color.Bg, -- the dark body of the stroke and crescent
		Rim = Theme.Color.Ink, -- the light edge, and the starburst, core frame, sparks, thrust ring and speed lines
		Weapons = {
			-- example: Katana = { Body = Theme.Color.Bg, Rim = Theme.Color.Gold },
		},
		Attributes = { Body = "StrikeBody", Rim = "StrikeRim" },
	},

	-- The weapon's own swing trail (made by the combat client on every swing) is restyled into the ink stroke,
	-- so the stroke is drawn exactly where each blade travels. Only when Assets.InkTrail is set.
	Trail = {
		LifeScale = 1.6, -- the stroke lingers this much longer than the combat client's trail
		KeepTint = 0.35, -- share of the combat client's colour mixed into the rim (a heavy's alarm tint stays readable), unless a colour is set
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
	Ribbon = {
		Enabled = true, -- false = the fitted crescent mesh and the weapon's own trail, as before
		Keys = 8, -- points along the swept path (Keys - 1 beams per layer)
		Segments = 6, -- Beam.Segments per beam (curve smoothness)
		Inner = 0, -- where the band starts along the blade (0 = trail base, 1 = tip): the whole blade cuts (critic Dec 17)
		Outer = 1.12, -- where it ends: just past the tip (the air pushed)
		Taper = { 0.02, 0.75 }, -- band width share at the tail and at the head (the head is where the blade is); 0.75 keeps the opponent readable through a heavy (critic)
		TaperCurve = 0.7,
		Rim = 0.16, -- share of the band drawn as the rim along its outer edge
		RimZ = 0.05, -- studs the rim is drawn toward the camera over the body
		Alpha = { 0.15, 0 }, -- starting transparency, light to heavy
		Linger = { 0.18, 0.3 }, -- seconds it stays after the blade stops, light to heavy
		Grow = { 1.04, 1.12 }, -- outward spread from the blade's turning point while it dissolves
		Drift = { 0.3, 1.2 }, -- studs it drifts along the swing's facing while it dissolves
		WidthAxis = "Y", -- the attachment axis a Beam's width runs along (FaceCamera off): Y, seen in Studio Dec 17 (Z left the rim floating beside the band)
		Textures = { Body = 0, Rim = 0 }, -- optional ink grain across the band (0 = flat colour)
		Pool = 8, -- ribbons kept ready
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
		Thrust = 0.55, -- a path whose chord is this share of its length or more is a thrust: a straight gust instead
		Grass = { 0.5, 1 }, -- strength of the grass laid flat along the wind's path
		Max = { [0] = 2, 3, 6, 10 }, -- live crescents/ribbons by quality level (level 0 still draws every swing's ribbon: the gameplay read)
		-- level 0 (gameplay-critical hit marker only): one flat card, for heavies and finishers alone
		Level0MinStrength = 0.6,
		-- a thin fog strand along the trailing edge: gone on dark ground, the silhouette on snow, sand and gold
		Rim = { Color = Theme.Color.Fog, Alpha = 0.55, Behind = 0.06, Width = 0.08 },
		Level0Material = Enum.Material.SmoothPlastic,
	},

	-- Where a hit lands: a small stack of short layers (the Archived recipe), at the blade's tip, thrown along
	-- the blade's travel. Layers without an uploaded image are skipped. Count tables are by quality level.
	Contact = {
		Kinds = { light = 0.3, sprint = 0.55, air = 0.55, heavy = 0.8, skill = 0.8, finisher = 1 }, -- strength; other kinds draw no contact
		Slots = 6, -- hits drawn at once (round robin)
		Reach = 1.1, -- studs from the hit limb's centre toward the blade tip
		Remember = 0.35, -- seconds a finished swing still counts as the one that landed
		Layers = {
			Starburst = { Asset = "Starburst", Flipbook = true, Life = { 0.12, 0.12 }, Speed = { 0, 0 }, Spread = 0, Size = { 2.2, 2.6 }, Heavy = 1.5, Alpha = { 0, 0.2 }, Count = { [0] = 1, 1, 1, 1 }, Tint = "Rim", Color = Theme.Color.Ink, ZOffset = 1.5, Spin = true },
			Core = { Asset = "Core", Life = { 0.034, 0.034 }, Speed = { 0, 0 }, Spread = 0, Size = { 3.6, 3.6 }, Heavy = 1.4, Alpha = { 0, 0 }, Count = { [0] = 1, 1, 1, 1 }, Tint = "Rim", Color = Theme.Color.Ink, ZOffset = 2, Spin = true },
			Sparks = { Asset = "Spark", Life = { 0.08, 0.12 }, Speed = { 8, 14 }, Spread = 35, Drag = 8, Acceleration = Vector3.zero, Velocity = true, Size = { 0.15, 0 }, Heavy = 1.2, Alpha = { 0, 0.3 }, Count = { [0] = 2, 3, 6, 8 }, Tint = "Rim", Color = Theme.Color.Ink, ZOffset = 1 }, -- flat short slivers that stay within a body width: a flash, not debris (critic)
			Splatter = { Asset = "Splatter", Flipbook = true, Blood = true, Life = { 0.18, 0.22 }, Speed = { 2, 4 }, Spread = 25, Size = { 0.9, 1.3 }, Heavy = 1.25, Alpha = { 0.1, 0.3 }, Count = { [0] = 0, 1, 1, 1 }, Color = Theme.Color.Blood:Lerp(Theme.Color.Bg, 0.35), ZOffset = 1, Spin = true },
			Dust = { Asset = "Dust", Life = { 0.45, 0.7 }, Speed = { 3, 6 }, Spread = 60, Drag = 4, Size = { 0.8, 2.4 }, Heavy = 1.3, Alpha = { 0.5, 1 }, Count = { [0] = 0, 0, 2, 3 }, Color = Theme.Color.Ink:Lerp(Theme.Color.Fog, 0.6), LightInfluence = 1 },
			Ring = { Asset = "Ring", Thrust = true, Facing = true, Life = { 0.18, 0.18 }, Speed = { 1, 1 }, Spread = 0, Size = { 0.4, 3 }, Heavy = 1.3, Alpha = { 0, 1 }, Count = { [0] = 0, 1, 1, 1 }, Tint = "Rim", Color = Theme.Color.Ink, ZOffset = 1 },
			-- a finisher's dust column, rising from the ground under the one who fell
			Column = { Asset = "Dust", Ground = true, Finisher = true, Life = { 0.9, 1.4 }, Speed = { 8, 14 }, Spread = 18, Drag = 2.5, Size = { 1.5, 5 }, Heavy = 1, Alpha = { 0.2, 1 }, Count = { [0] = 0, 0, 6, 10 }, Color = Theme.Color.Ink:Lerp(Theme.Color.Fog, 0.45), LightInfluence = 1 },
		},
		-- the body that was hit flashes wine for an instant (Highlight; the engine allows 31 at once)
		Flash = { Color = Theme.Color.WineSoft, Alpha = 0.6, In = 0.08, Out = 0.12, Max = { [0] = 2, 4, 6, 8 } },
		-- heavies and finishers: ink speed lines shoot along the ground under the striker
		Lines = { From = 0.75, Count = { [0] = 0, 3, 5, 6 }, Length = { 2, 4 }, Width = { 0.04, 0.08 }, Thick = 0.02, Side = 1.6, Start = { -1, 1 }, Travel = 5, Seconds = 0.25, Lift = 0.03, Down = 7, Tint = "Rim", Color = Theme.Color.Ink },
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
		Splat = { Size = { 0.35, 0.8 }, Thick = 0.03, Darken = 0.75, Stay = 6, Fade = 2 },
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
		DecalSize = { 3.2, 4.6 }, -- studs across, with crack images (Assets.Cracks); else the part-drawn crack above
		DecalFrom = 0.35, -- a decal crack grows from this share of its size over Draw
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
