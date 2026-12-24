-- Elysium: VideoFX installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[VideoFXInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.StrikeData', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every number and colour of the strike effects (sword wind, blood, cracks in walls and floors), read by StrikeFX.
-- Dependencies: ElysiumTheme (colours, through the world tone).
-- Public: the config table: Range, Assets, Colors, Trail, Ribbon, Crescent, Wind, Contact, Schools, Blood, Crack, Debris.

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
		Alpha = { 0.1, 0 }, -- starting transparency, light to heavy
		FlatAlpha = 0.6, -- the same for the body while its texture (StrikeCut) is missing: a flat band must stay thin
		LightEmission = 0.6, -- 1 = pure light (lost on bright ground), 0 = paint
		Linger = { 0.15, 0.2 }, Close = 0.25, -- Close = share of it in which the head closes to a point; seconds it stays after the blade stops, light to heavy
		Grow = { 1.04, 1.12 }, -- outward spread from the blade's turning point while it dissolves
		Drift = { 0.3, 1.2 }, -- studs it drifts along the swing's facing while it dissolves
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
			Splatter = { Asset = "Splatter", Flipbook = true, Blood = true, Life = { 0.18, 0.22 }, Speed = { 2, 4 }, Spread = 25, Size = { 0.9, 1.3 }, Heavy = 1.25, Alpha = { 0.1, 0.3 }, Count = { [0] = 0, 1, 1, 1 }, Color = Theme.Color.Blood:Lerp(Theme.Color.Bg, 0.35), ZOffset = 1, Spin = true },
			Dust = { Asset = "Dust", Dust = true, Life = { 0.45, 0.7 }, Speed = { 3, 6 }, Spread = 60, Drag = 4, Size = { 0.8, 2.4 }, Heavy = 1.3, Alpha = { 0.5, 1 }, Count = { [0] = 0, 0, 2, 3 }, Color = Theme.Color.Ink:Lerp(Theme.Color.Fog, 0.6), LightInfluence = 1 },
			Ring = { Asset = "Ring", Star = true, Thrust = true, Facing = true, Life = { 0.1, 0.1 }, Speed = { 1, 1 }, Spread = 0, Size = { 0.4, 1.5 }, Heavy = 1, Alpha = { 0, 1 }, Count = { [0] = 0, 1, 1, 1 }, Tint = "Rim", Color = Theme.Color.Ink, ZOffset = 1 }, -- thrusts only; never wider than 1.5 studs or it reads as a target marker (critic Dec 22)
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
		Order = { "fire", "storm", "sea", "holy", "blood" },
		Far = 60, -- studs from the camera beyond which only the cut is drawn, in the school's colour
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
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeSchools', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what a school of magic adds to a sword strike (client): fire, storm, sea, holy light or blood on top of the white cut that StrikeFX draws.
-- Dependencies: StrikeData (Schools: every number and colour), ObjectPool; StrikeFX calls it and lends it its loop, folder and rays.
-- Public: init(host), rowOf(body), begin(body, strength, tip), feed(swing, tip, base), finish(swing), hit(attacker, target, position, blow, strength, finisher, bright),
--   allowFlash(body?), reduced(), stats(), stop().

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CFG = require(ReplicatedStorage:WaitForChild("StrikeData"))
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local DATA = CFG.Schools
local ASSETS, STAND_IN = CFG.Assets :: { [string]: any }, CFG.Schools.StandIn :: { [string]: string }
local ROWS = DATA.Rows :: { [string]: any }
local UP = Vector3.yAxis
local MAX_DT = 1 / 30 -- longest step the water is simulated with

local StrikeSchools = {}

export type Host = {
	run: (effect: { step: (now: number, dt: number) -> boolean, done: () -> () }) -> (),
	folder: () -> Instance,
	ray: (origin: Vector3, direction: Vector3, ignore: { Instance }) -> RaycastResult?,
	level: () -> number,
}
export type Swing = {
	row: any,
	body: Model,
	strength: number,
	points: { Vector3 }, -- the blade's path, at row.Along
	last: Vector3?,
	velocity: Vector3,
	travelled: number,
	near: boolean, -- close enough for more than the cut
	done: boolean,
	ended: number,
	spent: boolean, -- the element that plays once per strike has played
	claimed: boolean, -- holds one of the row's Cap places until the swing ends
	water: any,
	struckAt: number,
	spentAt: number?, -- storm: when the bolt fell; the cut fades from then on
	struck: any, -- storm: the hit that arrived before the cut was finished
}
type Link = { a0: Attachment, a1: Attachment, beam: Beam }
type Node = { at: Attachment, emitters: { [string]: ParticleEmitter } }

local player = Players.LocalPlayer
local host: Host
local holder: Part? = nil
local nodes: { Node } = {}
local nextNode = 0
local lightsAlive = 0
local alive: { [string]: number } = {}
local swings: { [Model]: Swing } = setmetatable({}, { __mode = "k" }) :: any
local flashTimes: { number } = {}
local flashedAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local splashes: { any } = {}
local WARM = { "StrikeCut", "FireStrikeFlame", "StrikeGlow", "StormStrikeBolt", "SeaStrikeWater", "SeaStrikeFoam", "SeaStrikeDrop", "HolyStrikeShaft", "BloodStrikeSplash", "Starburst", "Core", "Spark" }
local WARM_AFTER, WARM_AGAIN = 2, 300 -- seconds after a spawn, and at least this long between two warm-ups
local WARM_SECONDS, WARM_SIZE, WARM_COLUMNS, WARM_CLEAR = 12, 3, 4, 0.98 -- how long, studs per image, images side by side, how clear

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function image(name: string): string?
	local id = ASSETS[name]
	if not id or id == 0 then
		local other = STAND_IN[name]
		id = other and ASSETS[other]
	end
	return if type(id) == "number" and id > 0 then "rbxassetid://" .. tostring(id) else nil
end

local function isNight(): boolean
	local hour = Lighting.ClockTime
	return hour >= DATA.Night.From or hour < DATA.Night.To
end

local function dim(colour: Color3, by: number): Color3
	return Color3.new(math.min(1, colour.R * by), math.min(1, colour.G * by), math.min(1, colour.B * by))
end

local function rootOf(body: Model?): BasePart?
	local root = body and body:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function near(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude <= DATA.Far
end

-- counts one more live element of a row; false when its cap for this quality level is reached
local function claim(row: any): boolean
	local n = alive[row.Element] or 0
	if n >= (row.Cap[host.level()] or 0) then return false end
	alive[row.Element] = n + 1
	return true
end

local function release(row: any)
	alive[row.Element] = math.max(0, (alive[row.Element] or 0) - 1)
end

local function holderPart(): Part
	local current = holder
	if current and current.Parent then return current end
	local part = Instance.new("Part")
	part.Name = "StrikeSchools"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(0.1, 0.1, 0.1)
	part.CFrame = CFrame.identity
	part.Parent = host.folder()
	holder = part
	table.clear(nodes)
	return part
end

---------------------------------------------------------------------------
-- Flashing safety: one shared gate for every strike on this screen
---------------------------------------------------------------------------
function StrikeSchools.reduced(): boolean
	return player ~= nil and player:GetAttribute(DATA.Flash.Attribute) == true
end

-- True when one more big flash may be shown now (and counts it). A strike (one body's swing) gets one.
function StrikeSchools.allowFlash(body: Model?): boolean
	if StrikeSchools.reduced() then return false end
	local now = os.clock()
	while flashTimes[1] and now - flashTimes[1] >= DATA.Flash.Window do table.remove(flashTimes, 1) end
	if #flashTimes >= DATA.Flash.PerSecond then return false end
	if body then
		local swing = swings[body]
		if flashedAt[body] and swing and not (swing.done and now - swing.ended > DATA.Remember) then return false end
		flashedAt[body] = now
	end
	table.insert(flashTimes, now)
	return true
end

---------------------------------------------------------------------------
-- Shared pieces: beams laid along points, emitter points, lights
---------------------------------------------------------------------------
-- A pooled beam keeps its two attachments as children; in use they stand on the holder part.
local beamPool = ObjectPool.new(function(): Instance
	local beam = Instance.new("Beam")
	beam.LightInfluence = 0
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	local a0 = Instance.new("Attachment")
	local a1 = Instance.new("Attachment")
	a0.Parent = beam
	a1.Parent = beam
	beam.Attachment0, beam.Attachment1 = a0, a1
	return beam
end, 160)

local function takeLink(texture: string?, colour: Color3, emission: number, z: number, segments: number): Link
	local beam = beamPool:take() :: Beam
	local link: Link = { a0 = beam.Attachment0 :: Attachment, a1 = beam.Attachment1 :: Attachment, beam = beam }
	local parent = holderPart()
	beam.Texture = texture or ""
	beam.Color = ColorSequence.new(colour)
	beam.LightEmission = emission
	beam.ZOffset = z
	beam.FaceCamera = true
	beam.Segments = segments
	beam.CurveSize0, beam.CurveSize1 = 0, 0
	beam.TextureSpeed = 0
	beam.TextureLength = 1
	beam:SetTextureOffset(0)
	beam.Enabled = false
	link.a0.Parent = parent
	link.a1.Parent = parent
	beam.Parent = parent
	return link
end

local function giveLink(link: Link)
	link.beam.Enabled = false
	for _, at in { link.a0, link.a1 } do at.Parent = link.beam end
	beamPool:give(link.beam)
end

local function giveAll(links: { Link })
	for _, link in links do giveLink(link) end
	table.clear(links)
end

-- Lays links end to end through points, as one band that faces the camera. width(s) and alpha(s): s runs 0..1 from the
-- first point to the last. Two links share one side line at the point where they meet: beams that face the camera by
-- themselves (FaceCamera) each pick their own, and show a hard cut at every joint (seen in Studio, Dec 22).
local function lay(links: { Link }, points: { Vector3 }, curved: boolean, width: (s: number) -> number, alpha: (s: number) -> number)
	local n = #points
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else UP * 1000
	local frames: { CFrame }, wide: { number } = {}, {}
	local before: Vector3? = nil
	for k = 1, n do
		local p = points[k]
		local a, b = points[k - 1] or p, points[k + 1] or p
		local run = b - a
		if not curved and k > 1 and k < n then
			-- a sharp corner is mitred: its side line halves the angle, and the band keeps its width round it
			local into, out = p - a, b - p
			if into.Magnitude > 1e-3 and out.Magnitude > 1e-3 then run = into.Unit + out.Unit end
		end
		local x = if run.Magnitude > 1e-3 then run.Unit else Vector3.xAxis
		local side = x:Cross(eye - p)
		if side.Magnitude < 1e-3 then side = if math.abs(x.Y) < 0.95 then x:Cross(UP) else x:Cross(Vector3.xAxis) end
		side = side.Unit
		if before and side:Dot(before) < 0 then side = -side end
		before = side
		frames[k] = CFrame.fromMatrix(p, x, side)
		local w = width((k - 1) / (n - 1))
		if not curved and k < n and (b - p).Magnitude > 1e-3 then w /= math.max(0.65, x:Dot((b - p).Unit)) end
		wide[k] = w
	end
	for k, link in links do
		if k >= n then
			link.beam.Enabled = false
			continue
		end
		local curve = if curved then (points[k + 1] - points[k]).Magnitude / 3 else 0
		link.a0.WorldCFrame, link.a1.WorldCFrame = frames[k], frames[k + 1]
		link.beam.FaceCamera = false
		link.beam.CurveSize0, link.beam.CurveSize1 = curve, curve
		link.beam.Width0, link.beam.Width1 = wide[k], wide[k + 1]
		link.beam.Transparency = NumberSequence.new(math.clamp(alpha((k - 1) / (n - 1)), 0, 1), math.clamp(alpha(k / (n - 1)), 0, 1))
		link.beam.Enabled = true
	end
end

local FLIPBOOK = { [2] = Enum.ParticleFlipbookLayout.Grid2x2, [4] = Enum.ParticleFlipbookLayout.Grid4x4 }

local function emitterOf(node: Node, key: string, spec: any): ParticleEmitter?
	local made = node.emitters[key]
	if made then return made end
	local texture = image(spec.Asset)
	if not texture then return nil end
	local e = Instance.new("ParticleEmitter")
	e.Name = key
	e.Enabled = false
	e.Rate = 0
	e.Texture = texture
	e.LightEmission = spec.Emission
	e.LightInfluence = 0
	e.Lifetime = NumberRange.new(spec.Life[1], spec.Life[2])
	e.Speed = NumberRange.new(spec.Speed[1], spec.Speed[2])
	e.SpreadAngle = Vector2.new(spec.Spread, spec.Spread)
	e.Drag = spec.Drag or 0
	e.ZOffset = spec.ZOffset or 0
	e.EmissionDirection = Enum.NormalId.Top
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, spec.Alpha[1]),
		NumberSequenceKeypoint.new(0.6, lerp(spec.Alpha[1], spec.Alpha[2], 0.5)),
		NumberSequenceKeypoint.new(1, 1),
	})
	local keys: { ColorSequenceKeypoint } = {}
	local colours: { Color3 } = spec.Colors
	for i, colour in colours do table.insert(keys, ColorSequenceKeypoint.new((i - 1) / math.max(1, #colours - 1), colour)) end
	if #keys == 1 then table.insert(keys, ColorSequenceKeypoint.new(1, colours[1])) end
	e.Color = ColorSequence.new(keys)
	if spec.Velocity then e.Orientation = Enum.ParticleOrientation.VelocityParallel end
	-- the flipbook only applies to the real sheet, not to a stand-in image
	if spec.Flipbook and (ASSETS[spec.Asset] or 0) > 0 then
		e.FlipbookLayout = FLIPBOOK[spec.Flipbook]
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	e.Parent = node.at
	node.emitters[key] = e
	return e
end

-- Throws the puffs of a row named in `names` from one point. Each call uses its own point, because particles take
-- the place their attachment has when the frame is drawn, not when Emit was called.
local function burst(row: any, names: { string }, position: Vector3, direction: Vector3, carry: Vector3, times: number, size: number)
	local parent = holderPart()
	local cap = DATA.Nodes[host.level()] or 1
	nextNode = nextNode % cap + 1
	local node = nodes[nextNode]
	if not node then
		local at = Instance.new("Attachment")
		at.Parent = parent
		node = { at = at, emitters = {} }
		nodes[nextNode] = node
	end
	node.at.WorldCFrame = CFrame.fromMatrix(position, if math.abs(direction.Y) < 0.95 then direction:Cross(UP).Unit else direction:Cross(Vector3.xAxis).Unit, direction)
	for _, name in names do
		local spec = row.Puffs[name]
		local count = math.floor((spec.Count[host.level()] or 0) * times + 0.5)
		local e = if count > 0 then emitterOf(node, row.Element .. name, spec) else nil
		if e then
			e.Size = NumberSequence.new(spec.Size[1] * size, spec.Size[2] * size)
			e.Acceleration = UP * (spec.Rise or 0) + carry
			e:Emit(count)
		end
	end
end

-- A light that follows `at` until it returns nil, then fades. Hard = one full-strength flash of that length first.
local function shine(row: any, at: () -> Vector3?, bright: boolean)
	local L = row.Light
	if not L or lightsAlive >= (DATA.Lights[host.level()] or 0) then return end
	if L.Flash and not bright then return end
	local where = at()
	if not where then return end
	lightsAlive += 1
	local point = Instance.new("Attachment")
	point.WorldPosition = where
	point.Parent = holderPart()
	local light = Instance.new("PointLight")
	light.Color = L.Color
	light.Range = L.Range
	light.Shadows = false
	light.Brightness = 0
	light.Parent = point
	local t0 = os.clock()
	local letGo: number? = nil
	host.run({
		step = function(now: number): boolean
			local spot = at()
			if spot then point.WorldPosition = spot elseif not letGo then letGo = now end
			local t = now - (if L.Hard or L.Rise then t0 else (letGo or now))
			local k: number
			if L.Hard then
				k = if t < L.Hard then 1 else (1 - (t - L.Hard) / L.Fade) * L.Rest
			elseif L.Rise then
				k = if t < L.Rise then lerp(0.3, 1, t / L.Rise) else 1 - smooth(L.Rise, L.Fade, t)
			else
				k = math.min(1, (now - t0) / 0.06) * (1 - t / L.Fade)
			end
			light.Brightness = L.Brightness * math.max(0, k)
			return k > 0
		end,
		done = function()
			point:Destroy()
			lightsAlive -= 1
		end,
	})
end

---------------------------------------------------------------------------
-- Elements: each may have start(swing), feed(swing, at, from), stop(swing), hit(swing?, row, info)
---------------------------------------------------------------------------
type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Element = {
	start: ((s: Swing) -> ())?,
	feed: ((s: Swing, at: Vector3) -> ())?,
	stop: ((s: Swing) -> ())?,
	hit: ((s: Swing?, row: any, info: HitInfo) -> ())?,
}
local elements: { [string]: Element } = {}

-- Fire: flames born along the cut that rise and burn out together.
local FIRE_PUFFS = { "Body", "Core", "Ember" }
elements.Fire = {
	start = function(s: Swing)
		s.claimed = claim(s.row)
		if not s.claimed then return end
		shine(s.row, function(): Vector3? return if s.done then nil else s.last or s.points[1] end, true)
	end,
	feed = function(s: Swing, at: Vector3)
		local step = s.row.Spacing[host.level()]
		if not s.claimed or s.travelled < step then return end
		-- a fast blade passes several steps in one frame: each gets its flame, or the cut burns in patches
		local count = math.min(math.floor(s.travelled / step), s.row.PerFrame)
		s.travelled %= step
		local before = s.points[#s.points - 1] or at
		for k = 1, count do
			burst(s.row, FIRE_PUFFS, before:Lerp(at, k / count), UP, s.velocity * s.row.Carry, 1, lerp(0.85, 1.2, s.strength))
		end
	end,
	stop = function(s: Swing)
		if s.claimed then release(s.row) end
		s.claimed = false
	end,
	hit = function(_: Swing?, row: any, info: HitInfo)
		burst(row, FIRE_PUFFS, info.position, UP, info.blow * 6, row.OnHit, lerp(1, 1.4, info.strength))
	end,
}

-- Storm: one bolt out of the sky onto the one who is hit, that jumps to a new shape a few times while it thins out.
local function broken(points: { Vector3 }, rough: { number }, splits: number): { Vector3 }
	local out = points
	for r = 1, splits do
		local finer = { out[1] }
		for i = 1, #out - 1 do
			local a, b = out[i], out[i + 1]
			local length = (b - a).Magnitude
			local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * (length * (rough[r] or rough[#rough]) * 2)
			table.insert(finer, a:Lerp(b, 0.35 + math.random() * 0.3) + jitter)
			table.insert(finer, b)
		end
		out = finer
	end
	return out
end

local function pieces(row: any, count: number): ({ Link }, { Link })
	local texture = image("StormStrikeBolt")
	local glow: { Link }, core: { Link } = {}, {}
	for _ = 1, count do
		table.insert(core, takeLink(texture, row.Core, 1, 0.3, 1))
		-- violet drawn as light turns white on a bright sky: the outer band is nearly paint
		table.insert(glow, takeLink(texture, row.Glow, if isNight() then row.GlowNight else row.GlowDay, 0.2, 1))
	end
	return glow, core
end

-- Where a bolt starts in the sky and goes to ground: past the far side of the one who was hit, or at the end of a cut that hit nobody.
-- The third value is where it passes the blow.
local function boltEnds(s: Swing, info: any): (Vector3, Vector3, Vector3)
	local row = s.row
	local own = s.body:GetPivot().Position
	local root = info and rootOf(info.target)
	local at = if info then info.position else s.points[#s.points]
	local middle = if root then root.Position else at
	local away = (middle - own) * Vector3.new(1, 0, 1)
	away = if away.Magnitude > 1e-3 then away.Unit else Vector3.xAxis
	-- its top leans to the side the blade came from
	local side = away:Cross(UP)
	if side:Dot(s.points[1] - middle) < 0 then side = -side end
	local past = Vector3.new(middle.X, at.Y, middle.Z) + away * (if root then row.Past else 0)
	local ignore: { Instance } = { s.body, host.folder() }
	if info then table.insert(ignore, info.target) end
	local ground = host.ray(past, -UP * row.GroundReach, ignore)
	return past + UP * row.Sky + side * row.Slant, if ground then ground.Position else past - UP * 3, past
end

-- One line from top to bottom through uneven kinks, left and right in turn, that never turns back up.
local function boltLine(row: any, top: Vector3, foot: Vector3, count: number): { Vector3 }
	local camera = workspace.CurrentCamera
	local run = foot - top
	local across = run:Cross(if camera then camera.CFrame.Position - top else Vector3.zAxis)
	across = if across.Magnitude > 1e-3 then across.Unit else Vector3.xAxis
	across = Vector3.new(across.X, 0, across.Z)
	local out = { top }
	local way = if math.random() < 0.5 then 1 else -1
	for k = 1, count - 1 do
		local u = (k + (math.random() - 0.5) * 2 * row.Uneven) / count
		out[k + 1] = top + run * u + across * (way * lerp(row.Kink[1], row.Kink[2], math.random()))
		way = -way
	end
	out[count + 1] = foot
	return out
end

local function bolt(s: Swing, info: any, bright: boolean)
	local row = s.row
	if s.spent or not s.near or #s.points < 3 or not claim(row) then return end
	s.spent, s.spentAt = true, os.clock()
	local q = host.level()
	local top, foot, blow = boltEnds(s, info)
	local count = row.Kinks[q]
	local glow, core = pieces(row, count)
	local branches: { { glow: { Link }, core: { Link } } } = {}
	for _ = 1, row.Branches[q] do
		local g, c = pieces(row, 2 ^ row.BranchSplits)
		table.insert(branches, { glow = g, core = c })
	end
	shine(row, function(): Vector3? return blow end, bright)
	local t0 = os.clock()
	local shape = 0
	local main: { Vector3 } = {}
	local forks: { { Vector3 } } = {}
	host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= row.Life then return false end
			local want = shape
			for i, at in row.Shapes do if t >= at then want = math.max(want, i) end end
			if want ~= shape then
				shape = want
				main = boltLine(row, top, foot, count)
				for i in branches do
					-- each leaves the bolt at a corner of its own and goes on outward and down
					local k = math.clamp(math.floor(count * lerp(row.BranchFrom[1], row.BranchFrom[2], (i - math.random() * 0.6) / #branches) + 0.5) + 1, 2, count)
					if k % 2 ~= i % 2 then k += if k < count then 1 else -1 end -- the corners go left and right in turn, so the branches do too
					local start = main[k]
					local out = (start - (main[k - 1] + main[k + 1]) / 2) * Vector3.new(1, 0, 1)
					out = if out.Magnitude > 1e-3 then out.Unit else Vector3.xAxis
					local length = (foot - top).Magnitude * lerp(row.BranchShare[1], row.BranchShare[2], math.random())
					local goal = start + (out * 0.8 - UP).Unit * length
					if goal.Y < foot.Y then goal = Vector3.new(goal.X, foot.Y, goal.Z) end
					forks[i] = broken({ start, goal }, row.BranchRough, row.BranchSplits)
				end
			end
			local left = 1 - t / row.Life
			local function wide(share: number): (number) -> number
				return function(p: number): number return lerp(row.Width[1], row.Width[2], p) * share end
			end
			local function thin(share: number): (number) -> number
				return function(p: number): number return lerp(row.BranchWidth[1], row.BranchWidth[2], p) * share end
			end
			lay(glow, main, false, wide(1), function(): number return 1 - left ^ 0.5 end)
			lay(core, main, false, wide(row.CoreShare), function(): number return 1 - left ^ 0.8 end)
			for i, fork in branches do
				if forks[i] then
					lay(fork.glow, forks[i], false, thin(1), function(): number return 1 - left ^ 0.6 end)
					lay(fork.core, forks[i], false, thin(row.CoreShare), function(): number return 1 - left end)
				end
			end
			return true
		end,
		done = function()
			giveAll(glow)
			giveAll(core)
			for _, fork in branches do
				giveAll(fork.glow)
				giveAll(fork.core)
			end
			release(row)
		end,
	})
end

elements.Storm = {
	feed = function(s: Swing, _: Vector3)
		if s.struck and not s.spent and os.clock() - s.struckAt >= s.row.Follow then bolt(s, s.struck, s.struck.bright) end
	end,
	stop = function(s: Swing)
		if s.spent then return end
		local struck = s.struck
		bolt(s, struck, if struck then struck.bright else StrikeSchools.allowFlash(s.body))
	end,
	hit = function(s: Swing?, row: any, info: HitInfo)
		-- the server's hit comes while the blade is still on its way on this screen: the bolt waits a moment for it
		if s and s.done then bolt(s, info, info.bright) elseif s then s.struck, s.struckAt = info, os.clock() end
		burst(row, { "Star" }, info.position, info.blow, Vector3.zero, 1, lerp(1, 1.4, info.strength))
		local ground = host.ray(info.position, -UP * 7, { info.target, host.folder() })
		if ground then burst(row, { "Ground" }, ground.Position + UP * 0.1, UP, Vector3.zero, 1, 1) end
	end,
}

-- Sea: strips of water thrown off the blade, on springs, that overshoot, fall and pour out on the ground.
type Drop = { p: Vector3, v: Vector3, born: number, landed: boolean }

-- The water that runs on along the ground: a flat card, twice as long as wide, foam only at its front.
local function groundCard(row: any, at: Vector3, heading: Vector3, foam: Color3)
	local card = row.Card
	local flat = heading * Vector3.new(1, 0, 1)
	if host.level() < card.From or flat.Magnitude < 1e-3 or not claim(card) then return end
	flat = flat.Unit
	local film = takeLink(image("StrikeGlow"), card.Film, 0, 0, 1)
	local lace = takeLink(image("SeaStrikeFoam"), foam, 0, 0.05, 1)
	local side = flat:Cross(UP)
	local t0 = os.clock()
	host.run({
		step = function(now: number): boolean
			local u = (now - t0) / card.Seconds
			if u >= 1 then return false end
			local eased = 1 - (1 - u) * (1 - u)
			local length = lerp(card.Length[1], card.Length[2], eased)
			local back = at + flat * (card.Slide * eased) + UP * card.Lift
			for _, link in { film, lace } do
				-- not facing the camera, a beam is as wide as its attachments' Y axis is long: across the ground
				link.a0.WorldCFrame = CFrame.fromMatrix(back, flat, side)
				link.a1.WorldCFrame = CFrame.fromMatrix(back + flat * length, flat, side)
				link.beam.FaceCamera = false
				link.beam.Width0, link.beam.Width1 = length / 2, length / 2
				link.beam.Transparency = NumberSequence.new(lerp(if link == film then card.FilmAlpha else card.FoamAlpha, 1, u * u))
				link.beam.Enabled = true
			end
			return true
		end,
		done = function()
			giveLink(film)
			giveLink(lace)
			release(card)
		end,
	})
end

elements.Sea = {
	start = function(s: Swing)
		local row = s.row
		if not claim(row) then return end
		local q = host.level()
		local night = isNight()
		local body = if night then dim(row.Water, row.NightBody) else row.Water
		local foam = if night then dim(row.Foam, row.NightEdge) else row.Foam
		local texture = image("SeaStrikeWater")
		local floor = host.ray(s.points[1] or s.body:GetPivot().Position, -UP * 14, { s.body, host.folder() })
		local floorY = if floor then floor.Position.Y + 0.08 else -math.huge
		local heading = s.body:GetPivot().LookVector * Vector3.new(1, 0, 1)
		heading = if heading.Magnitude > 1e-3 then heading.Unit else Vector3.zero
		local strands: { any } = {}
		for i = 1, row.Count[q] do
			local spec = row.Strands[i]
			local strand = { spec = spec, drops = {} :: { Drop }, water = {} :: { Link }, foam = {} :: { Link }, streaks = {} :: { { Link } }, poured = 0 }
			for _ = 1, row.Points[q] - 1 do
				local link = takeLink(texture, body, 0, 0.1, 6)
				link.beam.TextureSpeed = spec.Scroll
				link.beam:SetTextureOffset(spec.From)
				table.insert(strand.water, link)
				if q >= row.FoamFrom and i == 1 then -- one white lip for the whole body of water: a line round each strip reads as claws
					local lip = takeLink(texture, foam, 0.2, 0.25, 6)
					lip.beam.TextureSpeed = spec.Scroll * 1.4
					lip.beam:SetTextureOffset((spec.From + 0.5) % 1)
					table.insert(strand.foam, lip)
				end
			end
			if i == 1 and q >= row.Streaks.From then
				for k in row.Streaks.Lines do
					local links: { Link } = {}
					for _ = 1, row.Points[q] - 1 do
						local link = takeLink(image("StrikeGlow"), if night then dim(row.Streaks.Color, row.NightBody) else row.Streaks.Color, 0.1, 0.2, 6)
						table.insert(links, link)
					end
					strand.streaks[k] = links
				end
			end
			table.insert(strands, strand)
		end
		s.water = strands
		local t0 = os.clock()
		host.run({
			step = function(now: number, dt: number): boolean
				local t = now - t0
				if s.done and now - s.ended >= row.Life then return false end
				if not s.done and t > 2 then return false end -- a swing whose end never came
				local h = math.min(dt, MAX_DT)
				local fade = if s.done then smooth(row.Life * 0.55, row.Life, now - s.ended) else 0
				local lead: { Vector3 }? = nil
				for _, strand in strands do
					local drops: { Drop } = strand.drops
					local positions: { Vector3 } = {}
					for i, d in drops do
						if not d.landed then
							local a, b = drops[i - 1], drops[i + 1]
							local pull = Vector3.zero
							for _, other in { a, b } do
								if other then
									local gap = other.p - d.p
									if gap.Magnitude > row.Rest then pull += gap.Unit * (gap.Magnitude - row.Rest) * row.Spring end
								end
							end
							if now - d.born > row.FallAfter then pull -= UP * row.Gravity end
							-- the water leaves the cut: it is thrown on the way the fighter faces, past the one who is hit
							if now - d.born < row.PushFor then pull += heading * row.Push end
							d.v = (d.v + pull * h) * math.exp(-strand.spec.Drag * h * 0.5)
							d.p += d.v * h
							if d.p.Y <= floorY then
								d.p = Vector3.new(d.p.X, floorY, d.p.Z)
								d.landed = true
								-- only where the water is seen pouring in: a crown at the fighter's own feet belongs to nothing
								if strand.poured < row.Pours and (d.p - s.body:GetPivot().Position):Dot(heading) > row.PourFrom then
									strand.poured += 1
									burst(row, { "Crown" }, d.p + UP * 0.05, (UP + heading * 0.7).Unit, Vector3.zero, strand.spec.Share, 1)
									if strand == strands[1] then groundCard(row, d.p, heading, foam) end
								end
							end
						end
						positions[i] = d.p + UP * strand.spec.Side
					end
					if not lead then
						lead = positions
					elseif #lead >= 2 and #positions >= 2 then
						for i, p in positions do
							local share = (i - 1) / (#positions - 1)
							local on = share * (#lead - 1) + 1
							local k = math.min(math.floor(on), #lead - 1)
							positions[i] = lead[k]:Lerp(lead[k + 1], on - k):Lerp(p, smooth(0, row.Part, share))
						end
					end
					if #positions >= 2 then
						local width = row.Width * strand.spec.Share * lerp(0.8, 1.25, s.strength)
						-- thin at the tail, full in the middle, and the tail lets go first
						local function shape(p: number): number return width * (0.05 + 0.95 * math.sin(math.pi * math.clamp(p * 0.98 + 0.01, 0, 1))) end
						-- and water lying on the ground is drawn by the card and the crown, not by the band: a band there reads as a slab
						local function gone(p: number): number
							local at = positions[math.floor(p * (#positions - 1) + 1.5)]
							local air = smooth(floorY + 0.1, floorY + row.Foot, at.Y - UP.Y * strand.spec.Side)
							return 1 - (1 - row.Clear) * air * (1 - math.clamp(fade * 1.7 - p * 0.7, 0, 1))
						end
						lay(strand.water, positions, true, shape, gone)
						-- the foam runs along the water's outer edge, away from the one who struck: down the middle it reads as a painted line
						local camera = workspace.CurrentCamera
						local middle = s.body:GetPivot().Position
						local function beside(out: number): { Vector3 }
							local line: { Vector3 } = {}
							for i, p in positions do
								local run = (positions[i + 1] or p) - (positions[i - 1] or p)
								local across = if camera then run:Cross(camera.CFrame.Position - p) else Vector3.zero
								if across.Magnitude > 1e-3 then
									across = across.Unit
									if across:Dot(p - middle) < 0 then across = -across end
									p += across * (shape((i - 1) / (#positions - 1)) * out)
								end
								line[i] = p
							end
							return line
						end
						for k, links in strand.streaks do
							local line = row.Streaks.Lines[k]
							lay(links, beside(line.Out), true, function(p: number): number return shape(p) * line.Share end, function(p: number): number return 1 - (1 - gone(p)) * (1 - row.Streaks.Alpha) end)
						end
						if #strand.foam > 0 then lay(strand.foam, beside(row.EdgeOut), true, function(p: number): number return shape(p) * row.EdgeShare end, function(p: number): number return 1 - (1 - gone(p)) * row.EdgeAlpha end) end
					end
				end
				return true
			end,
			done = function()
				for _, strand in strands do
					giveAll(strand.water)
					giveAll(strand.foam)
					for _, links in strand.streaks do giveAll(links) end
				end
				s.water = nil
				release(row)
			end,
		})
	end,
	feed = function(s: Swing, _: Vector3)
		if not s.water then return end
		local row = s.row
		local n = row.Points[host.level()]
		local now = os.clock()
		for _, strand in s.water do
			local drops: { Drop } = strand.drops
			local last = drops[#drops]
			local from = s.points[math.max(1, #s.points - math.floor(strand.spec.Delay * 60 + 0.5))] -- a late strand trails the blade
			-- spread the points over the whole cut
			if #drops < n and (not last or (from - last.p).Magnitude > row.Gap) then
				local v = s.velocity * row.Carry
				if v.Magnitude > row.MaxSpeed then v = v.Unit * row.MaxSpeed end
				-- the end of a swing comes back toward the fighter: the water does not
				local facing = s.body:GetPivot().LookVector
				local back = v:Dot(facing)
				if back < 0 then v -= facing * (back * row.NoReturn) end
				table.insert(drops, { p = from, v = v, born = now, landed = false })
			end
		end
	end,
}

-- Holy: the cut hangs still (StrikeFX, row.Cut.Still) and gives its light over to parallel shafts on the one hit.
elements.Holy = {
	hit = function(_: Swing?, row: any, info: HitInfo)
		local root = rootOf(info.target)
		local camera = workspace.CurrentCamera
		if not root or not camera or not claim(row) then return end
		local ground = host.ray(root.Position, -UP * 10, { info.target, host.folder() })
		local foot = if ground then ground.Position else root.Position - UP * 3
		local look = (foot - camera.CFrame.Position) * Vector3.new(1, 0, 1)
		look = if look.Magnitude > 1e-3 then look.Unit else Vector3.zAxis
		local side = look:Cross(UP)
		local lean, power = math.rad(row.Lean), if isNight() then row.Power.Night else row.Power.Day
		local axis = UP * math.cos(lean) + side * math.sin(lean)
		local texture = image("HolyStrikeShaft")
		local shafts: { any } = {}
		for i = 1, row.Count[host.level()] do
			local spec = row.Shafts[i]
			local link = takeLink(texture, if isNight() then row.Cut.Body else row.Shaft, if isNight() then row.Glow.Night else row.Glow.Day, 0, 12)
			local base = foot + side * spec.Side + look * 0.5
			link.a0.WorldPosition, link.a1.WorldPosition = base, base + axis * spec.Height
			link.beam.Width0, link.beam.Width1 = spec.Width, spec.Width
			table.insert(shafts, { link = link, spec = spec })
		end
		shine(row, function(): Vector3? return info.position end, true)
		local t0 = os.clock()
		local moted = false
		host.run({
			step = function(now: number): boolean
				local t = now - t0
				if t >= row.Release + row.ReleaseTime then return false end
				if t < row.Start then return true end
				if not moted then
					moted = true
					for _, way in { -1, 1 } do burst(row, { "Mote" }, foot + side * (way * row.MoteSide), UP, Vector3.zero, 0.5, 1) end
				end
				local swell = smooth(row.Start, row.Start + row.Swell, t)
				for _, shaft in shafts do
					local H = shaft.spec.Height
					local edge = lerp(-row.Edge, H + 0.01, smooth(row.Release, row.Release + row.ReleaseTime, t))
					local keys: { NumberSequenceKeypoint } = {}
					for k = 0, 8 do
						local y = H * k / 8
						local light = smooth(0, 1.5, y + 0.4) * (1 - smooth(H * row.Top, H, y)) * smooth(edge, edge + row.Edge, y)
						keys[k + 1] = NumberSequenceKeypoint.new(k / 8, 1 - math.min(light * swell * shaft.spec.Strength * power, 1))
					end
					shaft.link.beam.Transparency = NumberSequence.new(keys)
					shaft.link.beam.Enabled = true
				end
				return true
			end,
			done = function()
				for _, shaft in shafts do giveLink(shaft.link) end
				release(row)
			end,
		})
	end,
}

-- Blood: each hit throws a splash of liquid out behind the victim; it hangs and flows, then is gathered above the victim's head
-- and runs into the blade once the combo ends (a finisher), or fades when it is broken off. The splash is a skinned mesh (made by
-- models/strikefx/blood_splash.py) with a thin glowing shell round it; its joints are placed one by one.
type Skin = { part: MeshPart, bones: { Bone }, turn: { CFrame } } -- turn = each bone's own rotation in the mesh as imported
type Joint = { finger: number, at: number, rest: Vector3, frame: CFrame, seed: number } -- at = 0 at the root, 1 at a finger's head
type Shape = { joints: { Joint }, body: MeshPart, glow: MeshPart? }
local shapes: { [string]: Shape } = {}
local skinPools: { [MeshPart]: any } = {}

-- A frame whose X runs along `run`, its Y as near `up` as it can be.
local function facing(at: Vector3, run: Vector3, up: Vector3): CFrame
	local x = if run.Magnitude > 1e-3 then run.Unit else Vector3.xAxis
	local y = up - x * up:Dot(x)
	if y.Magnitude < 0.05 then y = if math.abs(x.X) < 0.9 then Vector3.xAxis - x * x.X else Vector3.zAxis - x * x.Z end
	return CFrame.fromMatrix(at, x, y.Unit)
end

-- The joints before and after a joint on its finger (Root is joint 1, then three for each finger).
local function neighbours(k: number): (number, number)
	if k == 1 then return 1, 1 end
	local first = (k - 2) % 3 == 0
	return if first then 1 else k - 1, if (k - 2) % 3 == 2 then k else k + 1
end

local function bonesOf(part: Instance): { Bone }
	local found: { Bone } = {}
	for _, child in part:GetDescendants() do
		if child:IsA("Bone") then
			local finger, step = string.match(child.Name, "^F(%d+)_(%d+)$")
			if child.Name == "Root" then found[1] = child elseif finger and step then found[2 + (tonumber(finger) :: number - 1) * 3 + (tonumber(step) :: number - 1)] = child end
		end
	end
	return found
end

-- What a splash looks like at rest, read once from its imported mesh; nil while the mesh is not in the place.
local function shapeOf(name: string): Shape?
	if shapes[name] then return shapes[name] end
	local folder = ReplicatedStorage:FindFirstChild(CFG.Crescent.Folder)
	local body, glow = folder and folder:FindFirstChild(name), folder and folder:FindFirstChild(name .. "Glow")
	if not (body and body:IsA("MeshPart")) then return nil end
	local bones = bonesOf(body)
	if #bones < 4 or (#bones - 1) % 3 ~= 0 then return nil end
	local at: { Vector3 } = {}
	for k, bone in bones do at[k] = body.CFrame:ToObjectSpace(bone.WorldCFrame).Position end
	local joints: { Joint } = {}
	for k in bones do
		local a, b = neighbours(k)
		joints[k] = {
			finger = if k == 1 then 0 else (k - 2) // 3 + 1, at = if k == 1 then 0 else ((k - 2) % 3 + 1) / 3, rest = at[k] - at[1],
			frame = facing(Vector3.zero, if k == 1 then Vector3.xAxis else at[b] - at[a], UP), seed = (k * 7.31) % 40,
		}
	end
	local shape: Shape = { joints = joints, body = body, glow = if glow and glow:IsA("MeshPart") then glow else nil }
	shapes[name] = shape
	return shape
end

local function takeSkin(template: MeshPart, colour: Color3, material: Enum.Material, shine: number): Skin
	local pool = skinPools[template]
	if not pool then
		pool = ObjectPool.new(function(): Instance
			local part = template:Clone()
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			return part
		end, 6)
		skinPools[template] = pool
	end
	local part = pool:take() :: MeshPart
	part.Color = colour
	part.Material = material
	part.Reflectance = shine
	part.Parent = holderPart()
	local bones, turn = bonesOf(part), {}
	for k, bone in bonesOf(template) do turn[k] = template.CFrame:ToObjectSpace(bone.WorldCFrame).Rotation end
	return { part = part, bones = bones, turn = turn }
end

local function giveSkin(template: MeshPart, skin: Skin)
	local pool = skinPools[template]
	if pool then pool:give(skin.part) else skin.part:Destroy() end
end

-- Where a blood strike's liquid goes home to: the blade's tip while it is held up, else the hilt (marks the combat client keeps on
-- the blade), else the attacker. Nil once the attacker is gone.
local function homeOf(attacker: Model?): Vector3?
	if not attacker or not attacker:IsDescendantOf(workspace) then return nil end
	local tip, hilt = attacker:FindFirstChild("TrailTip", true), attacker:FindFirstChild("TrailBase", true)
	if tip and hilt and tip:IsA("Attachment") and hilt:IsA("Attachment") then
		local a, b = tip.WorldPosition, hilt.WorldPosition
		return if a.Y > b.Y + 1 then a else b
	end
	local root = rootOf(attacker)
	return if root then root.Position + UP * 1.5 else nil
end

-- The point above and behind the victim's head where the liquid gathers before it goes home.
local function gatherAt(row: any, target: Model, attacker: Model?, fallback: Vector3): Vector3
	local root, from = rootOf(target), rootOf(attacker)
	local at = if root then root.Position else fallback
	local away = if from then (at - from.Position) * Vector3.new(1, 0, 1) else Vector3.zero
	return at + UP * row.Return.Over + (if away.Magnitude > 1e-3 then away.Unit else Vector3.zero) * row.Return.Behind
end

-- The thin stream from the point above the victim's head to the blade: strands wound round each other.
-- It follows the victim: a finisher knocks them back while their liquid gathers.
local function stream(row: any, target: Model, attacker: Model?, hitAt: Vector3, startsAt: number, waves: number)
	local cfg = row.Return.Stream
	local strands: { { Link } } = {}
	for k = 1, cfg.Strands[host.level()] do
		strands[k] = {}
		for i = 1, cfg.Points - 1 do
			local link = takeLink(image("BloodStrikeSplash"), if k == 1 then row.Body else row.Body:Lerp(row.Edge, 0.3), 0, 0.1 * k, 4)
			link.beam.TextureSpeed = cfg.Scroll
			link.beam.TextureLength = 0.5 -- one strand of the image runs over two links
			link.beam:SetTextureOffset(((i + k) % 2) * 0.5)
			strands[k][i] = link
		end
	end
	local tailAt = cfg.Tail + row.Return.Next * waves
	local from = gatherAt(row, target, attacker, hitAt)
	host.run({
		step = function(now: number): boolean
			local t = now - startsAt
			if t < cfg.From then return true end
			local home = homeOf(attacker)
			if t >= tailAt + cfg.TailRun or not home then return false end
			local front = (t - cfg.From) / cfg.Run * (1 + cfg.Soft)
			local tail = (t - tailAt) / cfg.TailRun * (1 + cfg.Soft)
			-- level with the gathering point until it is above the blade, then down to it
			if rootOf(target) then from = gatherAt(row, target, attacker, hitAt) end
			local hand = rootOf(attacker)
			local bend = Vector3.new(home.X, math.max(from.Y, home.Y) + cfg.Lift, home.Z) + (if hand then hand.CFrame.LookVector:Cross(UP) * cfg.Bow else Vector3.zero)
			local run = home - from
			local side = run:Cross(UP)
			side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
			for k, links in strands do
				local points: { Vector3 } = {}
				for i = 1, cfg.Points do
					local u = (i - 1) / (cfg.Points - 1)
					local p = from:Lerp(bend, u):Lerp(bend:Lerp(home, u), u)
					local turn = u * cfg.Turns * 2 * math.pi - now * cfg.Spin + k * math.pi
					local along = (bend - from):Lerp(home - bend, u)
					local up = side:Cross(along)
					up = if up.Magnitude > 1e-3 then up.Unit else UP
					points[i] = p + (side * math.cos(turn) + up * math.sin(turn)) * (cfg.Twist * (1 - 0.8 * u))
				end
				lay(links, points, true, function(u: number): number return lerp(cfg.Width[1], cfg.Width[2], u) end, function(u: number): number
					return 1 - math.clamp((front - u) / cfg.Soft, 0, 1) * (1 - math.clamp((tail - u) / cfg.Soft, 0, 1))
				end)
			end
			return true
		end,
		done = function()
			for _, links in strands do giveAll(links) end
		end,
	})
end

local function combo(target: Model, attacker: Model?): { any }
	local list = {}
	for _, sp in splashes do
		if sp.target == target and sp.attacker == attacker and not sp.backAt then table.insert(list, sp) end
	end
	return list
end

local turnOf = 0 -- the splash shapes take turns, and each second one is mirrored, so no two in a row are alike
elements.Blood = {
	hit = function(_: Swing?, row: any, info: HitInfo)
		local now = os.clock()
		local q = host.level()
		local root = rootOf(info.target)
		if not root then return end
		-- a new hit keeps the older liquid in the air a while longer, and knocks it
		local older = combo(info.target, info.attacker)
		for _, sp in older do
			sp.last = now
			sp.knock = now
		end
		if info.finisher then
			for i, sp in older do sp.backAt = now + row.Return.After + row.Return.Next * i end
			stream(row, info.target, info.attacker, info.position, now + row.Return.After, #older)
		end
		turnOf += 1
		local shape = shapeOf(row.Shapes[turnOf % #row.Shapes + 1])
		if not shape then return end
		local mine = 0
		for _, sp in splashes do if sp.target == info.target then mine += 1 end end
		if mine >= row.PerVictim[q] or not claim(row) then return end

		local own = player ~= nil and info.target == player.Character
		local size = (if own then row.Own.Size else 1) * lerp(row.Reach[1], row.Reach[2], info.strength)
		local clear = if own then row.Own.Alpha else 0
		local from = rootOf(info.attacker)
		local away = (if from then root.Position - from.Position else root.CFrame.LookVector) * Vector3.new(1, 0, 1)
		away = if away.Magnitude > 1e-3 then away.Unit else Vector3.zAxis
		-- the cut's own line: how the blade crossed the body
		local cut = info.blow - away * info.blow:Dot(away)
		cut = if cut.Magnitude > 0.2 then cut.Unit else away:Cross(UP)
		local up = cut:Cross(away)
		if up.Y < -0.2 then cut, up = -cut, -up end -- its liquid lifts, whichever way the blade went
		local start = info.position + away * row.Out
		local night = isNight()
		local body = takeSkin(shape.body, row.Body, row.Material, row.Shine)
		local glow = if q >= row.GlowFrom and shape.glow then takeSkin(shape.glow, row.Edge, Enum.Material.Neon, 0) else nil
		local glowAlpha = if night then row.Glow.Night else row.Glow.Day
		local skins = if glow then { body, glow } else { body }
		local joints = shape.joints
		local centre = start + away * (2.5 * size) + UP * size
		for _, skin in skins do skin.part.CFrame = CFrame.new(centre) end -- the engine culls a mesh by its part's box
		local loose = own -- drops come off once, not on the victim's own screen

		local splash = { target = info.target, attacker = info.attacker, last = now, knock = -math.huge, backAt = if info.finisher then now + row.Return.After else nil :: number? }
		table.insert(splashes, splash)
		local over: Vector3? = nil
		local fingers = (#joints - 1) / 3
		host.run({
			step = function(t: number): boolean
				local age = t - now
				local back = if splash.backAt then t - splash.backAt else -1
				local fade = 0
				if not splash.backAt then
					fade = math.max(smooth(row.Life, row.Life + row.Fade, t - splash.last), smooth(row.Longest, row.Longest + row.Fade, age))
				end
				if back > 0 and (not over or rootOf(splash.target)) then over = gatherAt(row, splash.target, splash.attacker, info.position) end
				if back > 0 and not homeOf(splash.attacker) then fade = smooth(0, row.Fade, back) end
				if fade >= 1 then return false end
				local thrown = 1 - math.exp(-row.Throw * age)
				local flow = smooth(0.05, 0.5, age) * row.Sway
				local knocked = t - splash.knock
				local ripple = if knocked < 1.2 then math.exp(-4.5 * knocked) * math.sin(knocked * 13) * row.Ripple else 0
				local creep = 1 + row.Creep * math.min(age, 2) -- it never quite stops
				local at: { Vector3 } = {}
				local drawn = 1
				for k, joint in joints do
					local w, rest = joint.at, joint.rest
					local p = start + (away * rest.X + up * rest.Y + cut * rest.Z) * (size * thrown * creep) + UP * ((row.Lift * rest.X + 0.5 * w * w) * size * thrown)
					local r = t * row.SwayRate + joint.finger * 2.4
					p += Vector3.new(math.sin(r - w * 2.2), 1.2 * math.sin(r * 0.85 - w * 3 + 1), math.sin(r * 1.1 - w * 2 + 4)) * (flow * (0.2 + 0.8 * w))
					local out = p - centre
					if out.Magnitude > 1e-3 then p += out.Unit * ripple end
					if over then
						-- what is nearest the way over goes first and pulls the fingers after it, one a little later than the next
						local wait = row.Return.Stagger * (0.92 * w + (if joint.finger > 0 then 0.08 * (joint.finger - 1) / math.max(1, fingers - 1) else 0))
						local u = math.clamp((back - wait) / row.Return.Time, 0, 1)
						drawn = math.min(drawn, u)
						u = u ^ 1.7
						p = p:Lerp(over + away * 1.2, u):Lerp((over + away * 1.2):Lerp(over, u), u)
					else
						drawn = 0
					end
					at[k] = p
				end
				if not loose and age >= row.SplitAt then
					loose = true
					for k, joint in joints do
						if joint.at == 1 then burst(row, { "Drop" }, at[k], (at[k] - start).Unit, Vector3.zero, 1 / fingers, 1) end
					end
				end
				local alpha = 1 - smooth(0, 0.04, age) * (1 - fade) * (1 - clear) * (1 - smooth(0.25, 0.75, drawn))
				for k, joint in joints do
					local a, b = neighbours(k)
					local frame = facing(at[k], if k == 1 then at[2 + 3 * (fingers // 2)] - at[1] else at[b] - at[a], up)
					local turned = frame * joint.frame:Inverse()
					for _, skin in skins do skin.bones[k].WorldCFrame = turned * skin.turn[k] end
				end
				body.part.Transparency = alpha
				if glow then glow.part.Transparency = 1 - (1 - alpha) * (1 - glowAlpha) * (1 - smooth(row.Return.Time * 0.7, row.Return.Time * 1.4, back)) end
				return drawn < 1
			end,
			done = function()
				giveSkin(shape.body, body)
				if glow then giveSkin(shape.glow :: MeshPart, glow) end
				local index = table.find(splashes, splash)
				if index then table.remove(splashes, index) end
				release(row)
			end,
		})
	end,
}

---------------------------------------------------------------------------
-- What StrikeFX calls
---------------------------------------------------------------------------
-- Draws every image and blood mesh once, so that the first strike with a school already looks right.
local function warmUp()
	-- An image is only fetched when something first draws it, in a sharpness that fits its size on the screen; until then a beam
	-- is a flat slab and a flame does not show at all (seen in Studio Dec 22; PreloadAsync alone, or drawing them hair-thin, did
	-- not help, nor did one second per image). So all images hang side by side ahead of the camera, large and all but clear. This
	-- waits for a character in the world: behind the title menu the world itself is still loading.
	local camera = workspace.CurrentCamera
	local warm: { Link } = {}
	for _, name in WARM do
		local texture = image(name)
		if texture then table.insert(warm, takeLink(texture, Color3.new(1, 1, 1), 0, 0, 1)) end
	end
	-- the same for the blood splash: its first one showed the thin shell without the liquid
	local skins: { { template: MeshPart, skin: Skin } } = {}
	for _, name in ROWS.blood.Shapes do
		local shape = shapeOf(name)
		if shape then
			for _, template in { shape.body, shape.glow } do
				table.insert(skins, { template = template, skin = takeSkin(template, Color3.new(), Enum.Material.SmoothPlastic, 0) })
			end
		end
	end
	local t0 = os.clock()
	host.run({
		step = function(now: number): boolean
			camera = workspace.CurrentCamera
			if camera then
				local rows = math.ceil(#warm / WARM_COLUMNS)
				for i, link in warm do
					local x = ((i - 1) % WARM_COLUMNS - (WARM_COLUMNS - 1) / 2) * WARM_SIZE
					local y = (math.floor((i - 1) / WARM_COLUMNS) - (rows - 1) / 2) * WARM_SIZE
					link.a0.WorldPosition = camera.CFrame * Vector3.new(x, y - WARM_SIZE / 2, -7)
					link.a1.WorldPosition = camera.CFrame * Vector3.new(x, y + WARM_SIZE / 2, -7)
					link.beam.Width0, link.beam.Width1 = WARM_SIZE, WARM_SIZE
					link.beam.Transparency = NumberSequence.new(WARM_CLEAR)
					link.beam.Enabled = true
				end
				for _, entry in skins do
					entry.skin.part.CFrame = camera.CFrame * CFrame.new(0, 0, -40)
					entry.skin.part.Transparency = 0.98
				end
			end
			return now - t0 < WARM_SECONDS
		end,
		done = function()
			giveAll(warm)
			for _, entry in skins do giveSkin(entry.template, entry.skin) end
		end,
	})
end

function StrikeSchools.init(lent: Host)
	host = lent
	local last = -math.huge
	player.CharacterAdded:Connect(function(body)
		if os.clock() - last < WARM_AGAIN then return end
		last = os.clock()
		task.delay(WARM_AFTER, function()
			if body.Parent then warmUp() end
		end)
	end)
end

-- The school row a body strikes with, or nil for a plain strike.
function StrikeSchools.rowOf(body: Model?): any
	local id = body and body:GetAttribute(DATA.Attribute)
	return if type(id) == "string" then ROWS[id] else nil
end

-- A swing starts. Plain strikes get a record too: the flash gate counts one flash per swing.
function StrikeSchools.begin(body: Model?, strength: number, tip: Vector3): Swing?
	if not body then return nil end
	local row = StrikeSchools.rowOf(body)
	local swing: Swing = {
		row = row, body = body, strength = strength, points = {}, last = nil, velocity = Vector3.zero, travelled = 0,
		near = row ~= nil and near(tip), done = false, ended = os.clock(), spent = false, claimed = false, water = nil, struck = nil, struckAt = 0,
	}
	flashedAt[body] = nil
	swings[body] = swing
	if swing.near then
		table.insert(swing.points, tip)
		local element = elements[row.Element]
		if element.start then element.start(swing) end
	end
	return swing
end

-- The blade moved: called once a frame while it cuts.
function StrikeSchools.feed(s: Swing, tip: Vector3, base: Vector3, dt: number)
	if not s.near then return end
	local at = base:Lerp(tip, s.row.Along or 1)
	local last = s.last
	if last then
		s.velocity = (at - last) / math.max(dt, 1e-3)
		s.travelled += (at - last).Magnitude
	end
	s.last = at
	table.insert(s.points, at)
	local element = elements[s.row.Element]
	if element.feed then element.feed(s, at) end
end

function StrikeSchools.finish(s: Swing)
	if s.done then return end
	s.done = true
	s.ended = os.clock()
	if not s.near then return end
	local element = elements[s.row.Element]
	if element.stop then element.stop(s) end
end

-- A strike landed. First: true when StrikeFX must leave the plain blood drops out (magic never draws them; blood does only while
-- its meshes are missing). Second: true when the school has its own mark for the hit, so no star is drawn.
function StrikeSchools.hit(attacker: Model?, target: Model, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean): (boolean, boolean)
	local row = StrikeSchools.rowOf(attacker)
	if not row or not near(position) then return false, false end
	local s = attacker and swings[attacker]
	if s and (s.row ~= row or (s.done and os.clock() - s.ended > DATA.Remember)) then s = nil end
	local element = elements[row.Element]
	if element.hit then
		element.hit(s, row, { target = target, attacker = attacker, position = position, blow = blow, strength = strength, finisher = finisher, bright = bright })
	end
	return row.Element ~= "Blood" or shapeOf(row.Shapes[1]) ~= nil, row.OwnHit == true
end

function StrikeSchools.stats(): { elements: { [string]: number }, lights: number, splashes: number }
	return { elements = table.clone(alive), lights = lightsAlive, splashes = #splashes }
end

-- After StrikeFX has ended every running effect (their done() gives everything back).
function StrikeSchools.stop()
	beamPool:destroy()
	for _, pool in skinPools do pool:destroy() end
	table.clear(skinPools)
	table.clear(shapes)
	if holder then holder:Destroy() end
	holder = nil
	table.clear(nodes)
	table.clear(swings)
	table.clear(flashTimes)
	table.clear(alive)
	lightsAlive = 0
	nextNode = 0
end

return StrikeSchools
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.StrikeFX', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the look of strikes (client): the ink stroke each blade draws (its own swing trail, restyled), the crescent that flies off
-- the real arc, the contact stack where a hit lands, blood thrown by a hit, cracks where a body is driven into a wall or the floor.
-- Dependencies: StrikeData, StrikeSchools (fire, storm, sea, holy, blood on top of the white strike), ObjectPool, LimbData, GrassSystem (optional, wind lays the grass); the combat client's swing trails (SwingTrail) and CombatRemote "Hit".
-- Public: StrikeFX.start(), .stop(), .stats(), .crack(position, normal, colour?, material?), .blood(target, attacker, region?, kind). Asset ids and numbers: StrikeData.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CFG = require(ReplicatedStorage:WaitForChild("StrikeData"))
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local Schools = require(ReplicatedStorage:WaitForChild("StrikeSchools"))
local LimbData = require(ReplicatedStorage:WaitForChild("LimbData")) :: any

local WIND, BLOOD, CRACK, DEBRIS = CFG.Wind, CFG.Blood, CFG.Crack, CFG.Debris
local ASSETS, TRAIL, CRES, CONTACT, COLORS, RIB = CFG.Assets, CFG.Trail, CFG.Crescent, CFG.Contact, CFG.Colors, CFG.Ribbon
local UP = Vector3.yAxis
local TAU = math.pi * 2

local StrikeFX = {}

type Effect = { step: (now: number, dt: number) -> boolean, done: () -> () }
type Sampling = { trail: Trail, a0: Attachment, a1: Attachment, tips: { Vector3 }, bases: { Vector3 }, body: Model?, life: number, colours: Colours, ribbon: Ribbon?, school: Schools.Swing? }
type Ribbon = { body: { Beam }, rim: { Beam }, inner: { Attachment }, outer: { Attachment }, edge: { Attachment } }
type Swing = { tip: Vector3, base: Vector3, dir: Vector3?, thrust: boolean, at: number }
type Colours = { body: Color3, rim: Color3, cut: any } -- cut = the school's Cut table, nil for a plain strike
type Slot = { hit: Attachment, ground: Attachment, emitters: { [string]: ParticleEmitter } }

local player = Players.LocalPlayer
local effects: { Effect } = {}
local sampling: { [Trail]: Sampling } = {}
local hooked: { [Trail]: RBXScriptConnection } = {}
local connections: { RBXScriptConnection } = {}
local stepConnection: RBXScriptConnection? = nil
local started = false
local folder: Folder? = nil
local windAlive, dropsAlive = 0, 0
local splats: { { part: Part, born: number } } = {}
local cracks: { { parts: { Part }, born: number, retire: boolean } } = {}
local grass: any = nil
local lastSwing: { [Model]: Swing } = setmetatable({}, { __mode = "k" }) :: any
local meshPools: { [string]: any } = {}
local slots: { Slot } = {}
local nextSlot = 0
local holder: Part? = nil
local ribbonHolder: Part? = nil
local freeRibbons: { Ribbon } = {}
local ribbonsAlive = 0
local hideTrail: (trail: Trail) -> ()
local flashes: { Highlight } = {}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function level(): number
	local value = player and player:GetAttribute("Quality")
	if typeof(value) == "number" then return math.clamp(math.floor(value), 0, 3) end
	return 3
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function pick(range: { number }, rng: Random?): number
	local u = if rng then rng:NextNumber() else math.random()
	return range[1] + (range[2] - range[1]) * u
end

local function fxFolder(): Folder
	if folder and folder.Parent then return folder end
	local f = Instance.new("Folder")
	f.Name = "StrikeFX"
	f.Parent = workspace
	folder = f
	return f
end

local function tooFar(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	return not camera or (camera.CFrame.Position - position).Magnitude > CFG.Range
end

local function plain(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.Locked = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

local blockPool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeBlock"
	plain(part)
	return part
end, 160)

local ballPool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeDrop"
	part.Shape = Enum.PartType.Ball
	plain(part)
	return part
end, 80)

local discPool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeDisc"
	part.Shape = Enum.PartType.Cylinder
	plain(part)
	return part
end, 60)

local crackPool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeCrack"
	plain(part)
	part.Transparency = 1
	local decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Top
	decal.Parent = part
	return part
end, 12)

-- "rbxassetid://..." for an uploaded image, nil while its id is still 0
local function assetId(id: any): string?
	if type(id) == "number" and id > 0 then return "rbxassetid://" .. tostring(id) end
	return nil
end

local function colourAttr(body: Model?, name: string): Color3?
	local value = body and body:GetAttribute(name)
	return if typeof(value) == "Color3" then value else nil
end

-- The strike colours of a body: its own attributes, then the school it strikes in, then FxColor (rim), then its weapon's entry, then the defaults.
-- combatTint is the combat client's swing colour (a heavy's alarm), mixed into a default rim only.
local function coloursOf(body: Model?, combatTint: Color3?): Colours
	local weapon = body and body:GetAttribute("Weapon")
	local own = if type(weapon) == "string" then COLORS.Weapons[weapon] else nil
	local row = Schools.rowOf(body)
	local cut = row and row.Cut
	local rim = colourAttr(body, COLORS.Attributes.Rim) or (cut and cut.Rim) or colourAttr(body, "FxColor") or (own and own.Rim)
	if not rim then
		rim = if combatTint then COLORS.Rim:Lerp(combatTint, TRAIL.KeepTint) else COLORS.Rim
	end
	return {
		body = colourAttr(body, COLORS.Attributes.Body) or (cut and cut.Body) or (own and own.Body) or COLORS.Body,
		rim = rim :: Color3,
		cut = cut,
	}
end

local function take(pool: any, colour: Color3, material: Enum.Material, transparency: number): Part
	local part = pool:take() :: Part
	part.Color = colour
	part.Material = material
	part.Transparency = transparency
	part.Parent = fxFolder()
	return part
end

local function give(part: Part)
	if part.Name == "StrikeDrop" then
		ballPool:give(part)
	elseif part.Name == "StrikeDisc" then
		discPool:give(part)
	elseif part.Name == "StrikeCrack" then
		crackPool:give(part)
	else
		blockPool:give(part)
	end
end

local function run(effect: Effect)
	table.insert(effects, effect)
end

local function grassSystem(): any
	if grass == nil then
		local module = ReplicatedStorage:FindFirstChild("GrassSystem")
		local ok, result = pcall(function() return module and (require :: any)(module) end)
		grass = ok and result or false
	end
	return grass
end

-- the character a part belongs to (a model with a Humanoid), or nil
local function bodyOf(inst: Instance): Model?
	local node: Instance? = inst
	while node and node ~= workspace do
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then return node end
		node = node.Parent
	end
	return nil
end

local worldParams = RaycastParams.new()
worldParams.FilterType = Enum.RaycastFilterType.Exclude
worldParams.RespectCanCollide = true
worldParams.IgnoreWater = true

-- a ray that only stops on the fixed world: bodies and anything loose are passed through
local function worldRay(origin: Vector3, direction: Vector3, ignore: { Instance }): RaycastResult?
	worldParams.FilterDescendantsInstances = ignore
	for _ = 1, 3 do
		local hit = workspace:Raycast(origin, direction, worldParams)
		if not hit then return nil end
		local inst = hit.Instance
		if inst:IsA("Terrain") or (inst.Anchored and not bodyOf(inst)) then return hit end
		table.insert(ignore, bodyOf(inst) or inst)
		worldParams.FilterDescendantsInstances = ignore
	end
	return nil
end

local function surfaceColour(hit: RaycastResult): Color3
	if hit.Instance:IsA("Terrain") then return workspace.Terrain:GetMaterialColor(hit.Material) end
	return (hit.Instance :: BasePart).Color
end

local function across(normal: Vector3): (Vector3, Vector3)
	local u = if math.abs(normal.Y) < 0.9 then normal:Cross(UP).Unit else normal:Cross(Vector3.xAxis).Unit
	return u, normal:Cross(u).Unit
end

---------------------------------------------------------------------------
-- Sword wind
---------------------------------------------------------------------------
-- Even points along a sampled path, by distance travelled.
local function resample(path: { Vector3 }, count: number): ({ Vector3 }, number)
	local lengths = { 0 }
	for i = 2, #path do
		lengths[i] = lengths[i - 1] + (path[i] - path[i - 1]).Magnitude
	end
	local total = lengths[#path]
	local out: { Vector3 } = {}
	local j = 1
	for k = 1, count do
		local want = total * (k - 1) / (count - 1)
		while j < #path - 1 and lengths[j + 1] < want do j += 1 end
		local span = lengths[j + 1] - lengths[j]
		local t = if span > 1e-6 then (want - lengths[j]) / span else 0
		out[k] = path[j]:Lerp(path[j + 1], math.clamp(t, 0, 1))
	end
	return out, total
end

-- A thrust drives the point along the blade; a cut sweeps it sideways, however short or straight its path is.
local function isThrust(tips: { Vector3 }, bases: { Vector3 }): boolean
	local along, total = 0, 0
	for i = 2, #tips do
		local step, blade = tips[i] - tips[i - 1], tips[i] - bases[i]
		total += step.Magnitude
		if blade.Magnitude > 1e-3 then along += math.abs(step:Dot(blade.Unit)) end
	end
	return total > 1e-3 and along / total >= WIND.Thrust
end

-- The swing the blade is making (or just made): where its tip is, which way it travels, and whether it is a thrust.
local function swingOf(body: Model?): Swing?
	if not body then return nil end
	for _, s in sampling do
		local tips = s.tips
		if s.body == body and #tips >= 2 then
			local travel = tips[#tips] - tips[#tips - 1]
			return {
				tip = tips[#tips],
				base = s.bases[#tips],
				dir = if travel.Magnitude > 1e-3 then travel.Unit else nil,
				thrust = isThrust(tips, s.bases),
				at = os.clock(),
			}
		end
	end
	local last = lastSwing[body]
	if last and os.clock() - last.at <= CONTACT.Remember then return last end
	return nil
end

-- The weapon's own trail becomes the ink stroke: it is drawn wherever the blade goes, on every weapon and move.
-- Called after the combat client has set the swing's colour, lifetime and transparency.
-- The rim layer of a split stroke: a second trail on the same attachments, made once per weapon part.
local function rimTrailOf(trail: Trail): Trail
	local parent = trail.Parent :: Instance
	local rim = parent:FindFirstChild("SwingTrailRim")
	if rim and rim:IsA("Trail") then return rim end
	local made = Instance.new("Trail")
	made.Name = "SwingTrailRim"
	made.Attachment0, made.Attachment1 = trail.Attachment0, trail.Attachment1
	made.MinLength = 0
	made.LightInfluence = 0
	made.FaceCamera = false
	made.Enabled = false
	made.Parent = parent
	return made
end

local function inkLayer(trail: Trail, texture: string, colour: Color3, life: number)
	trail.Texture = texture
	trail.TextureMode = Enum.TextureMode.Stretch
	trail.TextureLength = 1
	trail.LightEmission = TRAIL.LightEmission
	trail.Color = ColorSequence.new(colour)
	trail.Lifetime = life
	trail.Transparency = TRAIL.Transparency
	trail.WidthScale = TRAIL.WidthScale
end

-- The weapon's own trail becomes the ink stroke. Split masks: the trail draws the body and a twin draws the rim,
-- each in its own colour; else the baked two-value stroke, tinted by the rim colour.
local function restyle(trail: Trail, colours: Colours)
	local life = trail.Lifetime * TRAIL.LifeScale
	local body, rim = assetId(ASSETS.InkBody), assetId(ASSETS.InkRim)
	if body and rim then
		inkLayer(trail, body, colours.body, life)
		local twin = rimTrailOf(trail)
		inkLayer(twin, rim, colours.rim, life)
		twin.Enabled = true
		return
	end
	local baked = assetId(ASSETS.InkTrail)
	if baked then inkLayer(trail, baked, Color3.new(1, 1, 1):Lerp(colours.rim, TRAIL.KeepTint), life) end
end

-- A SurfaceAppearance template that can be tinted (its Color property), or nil.
local tintable: boolean? = nil
local function lookOf(name: string?): SurfaceAppearance?
	local templates = ReplicatedStorage:FindFirstChild(CRES.Folder)
	local look = name and templates and templates:FindFirstChild(name)
	if not (look and look:IsA("SurfaceAppearance")) then return nil end
	if tintable == nil then
		tintable = pcall(function() return (look :: any).Color end)
	end
	return if tintable then look else nil
end

-- A pooled copy of a crescent mesh, wearing the named look (or its own TextureID without one).
local function takeMesh(name: string, lookName: string?): MeshPart?
	local templates = ReplicatedStorage:FindFirstChild(CRES.Folder)
	local template = templates and templates:FindFirstChild(name)
	if not (template and template:IsA("MeshPart")) then return nil end
	local look = lookOf(lookName)
	local key = name .. ":" .. (if look then look.Name else "")
	local pool = meshPools[key]
	if not pool then
		pool = ObjectPool.new(function(): Instance
			local part = (template :: MeshPart):Clone()
			plain(part)
			part.Material = CRES.Material
			if look then
				part.TextureID = ""
				look:Clone().Parent = part
			end
			return part
		end, CRES.Pool)
		meshPools[key] = pool
	end
	local part = pool:take() :: MeshPart
	part:SetAttribute("StrikePool", key)
	part.Parent = fxFolder()
	return part
end

local function tint(part: MeshPart, colour: Color3)
	local look = part:FindFirstChildOfClass("SurfaceAppearance")
	if look then (look :: any).Color = colour end
end

local function giveMesh(part: MeshPart)
	local pool = meshPools[part:GetAttribute("StrikePool") :: string]
	if pool then pool:give(part) else part:Destroy() end
end

-- The point the blade turned about: closest to every sampled blade line (base -> tip), by least squares.
-- The trail's base sits partway up the blade, so the bases alone would put the centre far too close to the tips.
local function pivotOf(points: { Vector3 }, roots: { Vector3 }): Vector3?
	local m11, m12, m13, m22, m23, m33 = 0, 0, 0, 0, 0, 0
	local b = Vector3.zero
	for i, a in roots do
		local d = points[i] - a
		if d.Magnitude > 1e-3 then
			d = d.Unit
			m11 += 1 - d.X * d.X
			m12 -= d.X * d.Y
			m13 -= d.X * d.Z
			m22 += 1 - d.Y * d.Y
			m23 -= d.Y * d.Z
			m33 += 1 - d.Z * d.Z
			b += a - d * d:Dot(a)
		end
	end
	local det = m11 * (m22 * m33 - m23 * m23) - m12 * (m12 * m33 - m23 * m13) + m13 * (m12 * m23 - m22 * m13)
	if math.abs(det) < 1e-4 then return nil end
	local x = (b.X * (m22 * m33 - m23 * m23) - m12 * (b.Y * m33 - m23 * b.Z) + m13 * (b.Y * m23 - m22 * b.Z)) / det
	local y = (m11 * (b.Y * m33 - m23 * b.Z) - b.X * (m12 * m33 - m23 * m13) + m13 * (m12 * b.Z - b.Y * m13)) / det
	local z = (m11 * (m22 * b.Z - b.Y * m23) - m12 * (m12 * b.Z - b.Y * m13) + b.X * (m12 * m23 - m22 * m13)) / det
	return Vector3.new(x, y, z)
end

-- The plane, centre, middle and radius of the arc the tip travelled (nil for a path with no turn in it).
local function fitArc(points: { Vector3 }, roots: { Vector3 }): (Vector3?, Vector3, Vector3, number)
	local centre = Vector3.zero
	for _, p in roots do centre += p end
	centre /= #roots
	local pivot = pivotOf(points, roots)
	-- trust the pivot only when it lies behind the bases, within a long blade's reach of the tips
	if pivot and (points[1] - pivot).Magnitude <= CRES.MaxRadius and (pivot - centre):Dot(points[math.ceil(#points / 2)] - centre) < 0 then
		centre = pivot
	end
	local normal = Vector3.zero
	for i = 1, #points - 1 do normal += (points[i] - centre):Cross(points[i + 1] - centre) end
	if normal.Magnitude < 1e-4 then return nil, UP, UP, 0 end
	normal = normal.Unit
	local radius = 0
	for _, p in points do
		local d = p - centre
		radius += (d - normal * d:Dot(normal)).Magnitude
	end
	radius /= #points
	local middle = points[math.ceil(#points / 2)] - centre
	middle -= normal * middle:Dot(normal)
	if middle.Magnitude < 1e-3 or radius < 1e-2 then return nil, UP, UP, 0 end
	return centre, normal, middle.Unit, radius
end

-- The crescent mesh laid on the real arc (head where the blade ended), then flown on. False when no template.
local function emitCrescent(points: { Vector3 }, roots: { Vector3 }, strength: number, thrust: boolean, heading: Vector3, colours: Colours): boolean
	local name = if thrust then "SlashThrust" elseif strength >= CRES.HeavyFrom then "SlashHeavy" else "SlashLight"
	local shape = CRES.Shapes[name]
	local frameAt: (spread: number, shift: Vector3) -> (CFrame, Vector3)
	if thrust then
		local start = points[1]
		local dir = (points[#points] - points[1]).Unit
		local width = lerp(CRES.ThrustWidth[1], CRES.ThrustWidth[2], strength)
		local length = (points[#points] - points[1]).Magnitude * CRES.ThrustLength
		frameAt = function(spread: number, shift: Vector3): (CFrame, Vector3)
			local scale = Vector3.new(width, width, length * spread)
			return CFrame.lookAt(start + shift, start + shift + dir) * CFrame.new(shape.Centre * scale), shape.Size * scale
		end
	else
		local centre, normal, middle, radius = fitArc(points, roots)
		if not centre then return false end
		-- the mesh runs tail (+X) to head (-X) turning about +Y, the way a swing turns about its own normal
		local turn = CFrame.lookAt(Vector3.zero, middle, if CRES.Flip then -normal else normal)
		local r = radius * CRES.Out * lerp(CRES.Scale[1], CRES.Scale[2], strength)
		frameAt = function(spread: number, shift: Vector3): (CFrame, Vector3)
			local R = r * spread
			return CFrame.new(centre + shift) * turn * CFrame.new(shape.Centre * R), shape.Size * R
		end
	end
	-- split looks: a body copy and a rim copy drawn over it, each in its own colour; else one baked copy
	local parts: { MeshPart } = {}
	local first = takeMesh(name, if thrust then CRES.Looks.Thrust else CRES.Looks.Body)
	if not first then return false end
	table.insert(parts, first)
	if first:FindFirstChildOfClass("SurfaceAppearance") then
		tint(first, if thrust then colours.rim else colours.body)
		if not thrust then
			local rim = takeMesh(name, CRES.Looks.Rim)
			if rim and rim:FindFirstChildOfClass("SurfaceAppearance") then
				tint(rim, colours.rim)
				table.insert(parts, rim)
			elseif rim then
				giveMesh(rim)
			end
		end
	end
	local travel = lerp(WIND.Travel[1], WIND.Travel[2], strength)
	local grow = lerp(WIND.Grow[1], WIND.Grow[2], strength)
	local seconds = lerp(WIND.Seconds[1], WIND.Seconds[2], strength)
	local alpha = lerp(CRES.Alpha[1], CRES.Alpha[2], strength)
	local function place(u: number)
		local frame, size = frameAt(1 + (grow - 1) * u, heading * travel * (1 - (1 - u) * (1 - u)))
		local camera = workspace.CurrentCamera
		local toward = if camera then (camera.CFrame.Position - frame.Position).Unit * CRES.RimLift else Vector3.zero
		for i, part in parts do
			part.Size = size
			part.CFrame = if i == 1 then frame else frame + toward
			part.Transparency = alpha + (1 - alpha) * u ^ 1.2
		end
	end
	place(0)
	windAlive += 1
	local t0 = os.clock()
	run({
		step = function(now: number): boolean
			local u = (now - t0) / seconds
			if u >= 1 then return false end
			place(u)
			return true
		end,
		done = function()
			for _, part in parts do giveMesh(part) end
			windAlive -= 1
		end,
	})
	return true
end

local function emitShape(s: Sampling)
	local tips, bases = s.tips, s.bases
	if #tips < 3 or windAlive >= (WIND.Max[level()] or 0) then return end
	local points, arc = resample(tips, WIND.Points)
	if arc < WIND.MinArc then return end
	local roots = resample(bases, WIND.Points)
	local strength = math.clamp((s.life - WIND.Life[1]) / (WIND.Life[2] - WIND.Life[1]), 0, 1)
	local low = level() == 0
	if low and strength < WIND.Level0MinStrength then return end
	local chord = (points[#points] - points[1]).Magnitude
	local thrust = isThrust(tips, bases)
	-- the way it flies: where the body faces, else along the cut
	local root = s.body and s.body:FindFirstChild("HumanoidRootPart") :: BasePart?
	local heading = if root then root.CFrame.LookVector else (points[#points] - points[1]).Unit
	if thrust then heading = (points[#points] - points[1]).Unit end
	local field = grassSystem()
	if emitCrescent(points, roots, strength, thrust, heading, s.colours) then
		if field and field.sweep then
			local width = lerp(WIND.Width[1], WIND.Width[2], strength)
			local seconds = lerp(WIND.Seconds[1], WIND.Seconds[2], strength)
			field.sweep(points[1], heading, lerp(WIND.Travel[1], WIND.Travel[2], strength) + chord, width * 4, lerp(WIND.Grass[1], WIND.Grass[2], strength), seconds * 2)
		end
		return
	end
	local centre = Vector3.zero
	for _, p in roots do centre += p end
	centre /= #roots
	local width = lerp(WIND.Width[1], WIND.Width[2], strength)
	local travel = lerp(WIND.Travel[1], WIND.Travel[2], strength)
	local grow = lerp(WIND.Grow[1], WIND.Grow[2], strength)
	local seconds = lerp(WIND.Seconds[1], WIND.Seconds[2], strength)
	local alpha = lerp(WIND.Alpha[1], WIND.Alpha[2], strength)
	-- the crescent sits just off the edge: the air the blade pushed, not the blade
	local edge: { Vector3 } = {}
	for i, p in points do
		local out = p - roots[i]
		edge[i] = p + (if out.Magnitude > 1e-3 then out.Unit * width * 0.6 else Vector3.zero)
	end
	local parts: { Part } = {}
	local rims: { Part } = {}
	for _ = 1, #edge - 1 do
		table.insert(parts, take(blockPool, WIND.Color, if low then WIND.Level0Material else WIND.Material, alpha))
		if not low then table.insert(rims, take(blockPool, WIND.Rim.Color, Enum.Material.SmoothPlastic, 1 - (1 - WIND.Rim.Alpha) * (1 - alpha))) end
	end
	windAlive += 1
	local t0 = os.clock()
	local moved: { BasePart } = {}
	local frames: { CFrame } = {}
	local function place(u: number)
		local spread = 1 + (grow - 1) * u
		local shift = heading * travel * (1 - (1 - u) * (1 - u))
		table.clear(moved)
		table.clear(frames)
		for i, part in parts do
			local a = centre + (edge[i] - centre) * spread + shift
			local b = centre + (edge[i + 1] - centre) * spread + shift
			local along = b - a
			local length = along.Magnitude
			if length > 1e-3 then
				local mid = (a + b) / 2
				local radial = (mid - (centre + shift))
				radial -= along.Unit * radial:Dot(along.Unit)
				if radial.Magnitude < 1e-3 then radial = along:Cross(UP) end
				local taper = math.sin(math.pi * (i - 0.5) / #parts)
				local w = math.max(0.02, width * taper * spread)
				part.Size = Vector3.new(w, WIND.Thick, length + 0.05)
				local frame = CFrame.lookAt(mid, b, radial.Unit:Cross(along.Unit))
				table.insert(moved, part)
				table.insert(frames, frame)
				local rim = rims[i]
				if rim then
					-- on the inner (trailing) edge, a little behind the core
					rim.Size = Vector3.new(WIND.Rim.Width, WIND.Thick, length + 0.05)
					table.insert(moved, rim)
					table.insert(frames, frame * CFrame.new(-(w / 2), 0, 0) - heading * WIND.Rim.Behind)
				end
			end
		end
		workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	place(0)
	if field and field.sweep then
		field.sweep(centre, heading, travel + chord, width * 4, lerp(WIND.Grass[1], WIND.Grass[2], strength), seconds * 2)
	end
	run({
		step = function(now: number): boolean
			local u = (now - t0) / seconds
			if u >= 1 then return false end
			place(u)
			local fade = alpha + (1 - alpha) * u ^ 1.2
			for _, part in parts do part.Transparency = fade end
			for _, rim in rims do rim.Transparency = 1 - (1 - WIND.Rim.Alpha) * (1 - fade) end
			return true
		end,
		done = function()
			for _, part in parts do give(part) end
			for _, rim in rims do give(rim) end
			windAlive -= 1
		end,
	})
end

---------------------------------------------------------------------------
-- Slash ribbon: a band of Beams on the exact path the blade swept
---------------------------------------------------------------------------
local function ribbonParent(): Part
	if ribbonHolder and ribbonHolder.Parent then return ribbonHolder end
	local part = Instance.new("Part")
	part.Name = "StrikeRibbons"
	plain(part)
	part.Transparency = 1
	part.Size = Vector3.new(0.1, 0.1, 0.1)
	part.CFrame = CFrame.identity
	part.Parent = fxFolder()
	ribbonHolder = part
	table.clear(freeRibbons) -- their attachments went with the old holder
	return part
end

local function newBeam(a0: Attachment, a1: Attachment, texture: string?, parent: Instance): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.FaceCamera = false
	beam.LightInfluence = 0
	beam.LightEmission = RIB.LightEmission
	beam.Segments = RIB.Segments
	local id = if texture then assetId((ASSETS :: any)[texture]) else nil
	if id then
		beam.Texture = id
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
	end
	beam.Enabled = false
	beam.Parent = parent
	return beam
end

local function takeRibbon(): Ribbon?
	if ribbonsAlive >= (WIND.Max[level()] or 0) then return nil end
	local parent = ribbonParent()
	local ribbon = table.remove(freeRibbons)
	if not ribbon then
		local made: Ribbon = { body = {}, rim = {}, inner = {}, outer = {}, edge = {} }
		for k = 1, RIB.Keys do
			for _, list in { made.inner, made.outer, made.edge } do
				local a = Instance.new("Attachment")
				a.Parent = parent
				list[k] = a
			end
		end
		for k = 1, RIB.Keys - 1 do
			made.body[k] = newBeam(made.inner[k], made.inner[k + 1], RIB.Textures.Body, parent)
			made.rim[k] = newBeam(made.edge[k], made.edge[k + 1], nil, parent)
			made.rim[k].ZOffset = RIB.RimZ
		end
		ribbon = made
	end
	ribbonsAlive += 1
	return ribbon
end

local function giveRibbon(ribbon: Ribbon)
	for _, beam in ribbon.body do beam.Enabled = false end
	for _, beam in ribbon.rim do beam.Enabled = false end
	ribbonsAlive -= 1
	if #freeRibbons < RIB.Pool and ribbon.inner[1].Parent == ribbonHolder then
		table.insert(freeRibbons, ribbon)
	else
		for _, list in { ribbon.body, ribbon.rim, ribbon.inner, ribbon.outer, ribbon.edge } do
			for _, inst in list :: { Instance } do inst:Destroy() end
		end
	end
end

-- Base and tip pairs evenly spaced along the tip's path (by distance), so both stay matched.
local function resamplePairs(tips: { Vector3 }, bases: { Vector3 }, count: number): ({ Vector3 }, { Vector3 })
	local lengths = { 0 }
	for i = 2, #tips do lengths[i] = lengths[i - 1] + (tips[i] - tips[i - 1]).Magnitude end
	local total = lengths[#tips]
	local outTips: { Vector3 }, outBases: { Vector3 } = {}, {}
	local j = 1
	for k = 1, count do
		local want = total * (k - 1) / (count - 1)
		while j < #tips - 1 and lengths[j + 1] < want do j += 1 end
		local span = lengths[j + 1] - lengths[j]
		local t = math.clamp(if span > 1e-6 then (want - lengths[j]) / span else 0, 0, 1)
		outTips[k] = tips[j]:Lerp(tips[j + 1], t)
		outBases[k] = bases[j]:Lerp(bases[j + 1], t)
	end
	return outTips, outBases
end

-- A frame whose X runs along the path (Beam curves bend along X) and whose width axis runs along the blade.
local function keyFrame(at: Vector3, along: Vector3, blade: Vector3): CFrame?
	if along.Magnitude < 1e-4 then return nil end
	local x = along.Unit
	local w = blade - x * blade:Dot(x)
	if w.Magnitude < 1e-4 then return nil end
	w = if RIB.Mirror then -w.Unit else w.Unit
	if RIB.WidthAxis == "Y" then return CFrame.fromMatrix(at, x, w, x:Cross(w)) end
	return CFrame.fromMatrix(at, x, w:Cross(x), w)
end

-- Lays the ribbon on the swept path. u: 0 while live, then 0..1 while it dissolves; centre/shift spread and drift it.
local function layRibbon(ribbon: Ribbon, tips: { Vector3 }, bases: { Vector3 }, strength: number, colours: Colours, u: number, centre: Vector3?, shift: Vector3)
	if #tips < 2 then return end
	-- few samples (a fast swing, a slow frame rate): use them as they are, so the curves bend through the blade's
	-- real positions instead of along straight chords between them
	local keys = math.min(#tips, RIB.Keys)
	local tipsK, basesK = tips, bases
	if #tips > RIB.Keys then tipsK, basesK = resamplePairs(tips, bases, keys) end
	local cut = colours.cut
	local still = cut ~= nil and cut.Still == true
	local grow = if still then 1 else 1 + (lerp(RIB.Grow[1], RIB.Grow[2], strength) - 1) * u
	local thin = if cut then cut.Width or 1 else 1
	local mids: { Vector3 }, blades: { Vector3 }, widths: { number } = {}, {}, {}
	for k = 1, keys do
		local base, tip = basesK[k], tipsK[k]
		if centre then
			base = centre + (base - centre) * grow
			tip = centre + (tip - centre) * grow
		end
		local blade = tip - base
		local a = base + blade * RIB.Inner + shift
		local b = base + blade * RIB.Outer + shift
		local s = (k - 1) / (keys - 1)
		local taper = lerp(RIB.Taper[1], RIB.Taper[2], s ^ RIB.TaperCurve) * thin
		if k == keys then taper *= 1 - math.min(u / RIB.Close, 1) end -- the blade has gone: the head closes to a point
		mids[k] = b + (a - b) * (taper / 2) -- the band hugs the outer edge; the tail is thin there
		blades[k] = blade
		widths[k] = (b - a).Magnitude * taper
	end
	local alpha = lerp(RIB.Alpha[1], RIB.Alpha[2], strength)
	local bodyAlpha = if assetId((ASSETS :: any)[RIB.Textures.Body]) then alpha else math.max(alpha, RIB.FlatAlpha)
	-- a soft cut (holy) is one band with a hot core down its middle; the others carry a rim on their outer edge
	local soft = if cut and cut.Soft then assetId((ASSETS :: any)[cut.Soft]) else nil
	local rimShare = if soft then cut.Core else RIB.Rim
	local bodyImage = soft or assetId((ASSETS :: any)[RIB.Textures.Body]) or ""
	local frames: { CFrame? } = {}
	local tangents: { Vector3 } = {}
	for k = 1, keys do
		local prev, nxt = mids[math.max(1, k - 1)], mids[math.min(keys, k + 1)]
		tangents[k] = (nxt - prev) / (if k == 1 or k == keys then 1 else 2)
		frames[k] = keyFrame(mids[k], tangents[k], blades[k])
	end
	for k = 1, keys do
		local frame = frames[k] or frames[k - 1] or frames[k + 1]
		if frame then
			local w = widths[k]
			local out = if RIB.WidthAxis == "Y" then frame.UpVector else frame.LookVector
			-- the band's outer edge points along the blade; flip so it does
			local sign = if out:Dot(blades[k]) >= 0 then 1 else -1
			ribbon.inner[k].WorldCFrame = frame
			ribbon.edge[k].WorldCFrame = frame + (if soft then Vector3.zero else out * sign * (w / 2 - w * rimShare / 2))
		end
	end
	for k = keys, RIB.Keys - 1 do
		ribbon.body[k].Enabled = false
		ribbon.rim[k].Enabled = false
	end
	for k = 1, keys - 1 do
		local body, rim = ribbon.body[k], ribbon.rim[k]
		local s0, s1 = (k - 1) / (keys - 1), k / (keys - 1)
		local curve = (mids[k + 1] - mids[k]).Magnitude / 3
		local c0 = (tangents[k].Magnitude > 0 and curve) or 0
		local c1 = (tangents[k + 1].Magnitude > 0 and curve) or 0
		-- dissolve: the tail goes first; a still cut hangs, then dims as one line
		local f0 = math.clamp(u * 1.6 - s0 * 0.6, 0, 1) ^ 1.2
		local f1 = math.clamp(u * 1.6 - s1 * 0.6, 0, 1) ^ 1.2
		if still then
			f0 = math.clamp((u - 0.4) / 0.6, 0, 1)
			f1 = f0
		end
		for _, beam in { body, rim } do
			beam.CurveSize0, beam.CurveSize1 = c0, c1
			local a = if beam == body then bodyAlpha else alpha
			beam.Transparency = NumberSequence.new(a + (1 - a) * f0, a + (1 - a) * f1)
		end
		body.FaceCamera, rim.FaceCamera = false, false -- a gust may have used them before
		if body.Texture ~= bodyImage then body.Texture = bodyImage end
		if rim.Texture ~= (soft or "") then
			rim.Texture = soft or ""
			rim.TextureMode = Enum.TextureMode.Stretch
			rim.TextureLength = 1
		end
		body.Width0, body.Width1 = widths[k], widths[k + 1]
		rim.Width0, rim.Width1 = widths[k] * rimShare, widths[k + 1] * rimShare
		body.LightEmission = if cut then cut.Emission or RIB.LightEmission else RIB.LightEmission
		rim.LightEmission = body.LightEmission
		body.Color = ColorSequence.new(colours.body)
		rim.Color = ColorSequence.new(colours.rim)
		body.Enabled = true
		rim.Enabled = level() > 0
	end
end

-- A thrust: one narrow gust of air along the shaft, closing to a bright point at the tip. It uses two beams of the
-- ribbon the swing already holds, turned to the camera. u: 0 while live, then 0..1 while it dissolves.
local function layGust(ribbon: Ribbon, tip: Vector3, along: Vector3, strength: number, colours: Colours, u: number)
	local G = CFG.Gust
	local length = lerp(G.Length[1], G.Length[2], strength)
	local width = lerp(G.Width[1], G.Width[2], strength) * (1 - 0.5 * u)
	local front = tip + along * G.Ahead
	local points = { front - along * length, front - along * (length * G.Shoulder), front }
	local widths = { 0, width, 0 }
	local clear = { 1, lerp(G.Alpha, 1, u), u }
	local soft = assetId((ASSETS :: any)[G.Texture]) or ""
	for k, at in points do
		local frame = CFrame.new(at)
		ribbon.inner[k].WorldCFrame = frame
		ribbon.edge[k].WorldCFrame = frame
	end
	for k = 1, RIB.Keys - 1 do
		local shown = k <= 2
		local body, rim = ribbon.body[k], ribbon.rim[k]
		body.Enabled = shown
		rim.Enabled = shown and level() > 0
		if shown then
			for _, beam in { body, rim } do
				local share = if beam == body then 1 else G.Core
				beam.FaceCamera = true
				beam.CurveSize0, beam.CurveSize1 = 0, 0
				beam.Width0, beam.Width1 = widths[k] * share, widths[k + 1] * share
				beam.Transparency = NumberSequence.new(clear[k], clear[k + 1])
				beam.LightEmission = RIB.LightEmission
				if beam.Texture ~= soft then
					beam.Texture = soft
					beam.TextureMode = Enum.TextureMode.Stretch
					beam.TextureLength = 1
				end
			end
			body.Color = ColorSequence.new(colours.body)
			rim.Color = ColorSequence.new(colours.rim)
		end
	end
end

-- The way a thrust points: along the shaft, or nil when its point is pulled back.
local function thrustWay(tips: { Vector3 }, bases: { Vector3 }): Vector3?
	local shaft = tips[#tips] - bases[#bases]
	return if shaft.Magnitude > 1e-3 and shaft:Dot(tips[#tips] - tips[1]) > 0 then shaft.Unit else nil
end

-- When a school's own strike took over from the cut (storm: the bolt fell), or nil: from then on the cut fades.
local function letGoOf(s: Sampling): number?
	local cut, school = s.colours.cut, s.school
	return if cut and cut.Yields and school then school.spentAt else nil
end

-- The blade has stopped: the ribbon stays where it was cut, spreads a little and dissolves tail first.
local function lingerRibbon(s: Sampling, ribbon: Ribbon, strength: number, heading: Vector3)
	local tips, bases = table.clone(s.tips), table.clone(s.bases)
	local centre = nil
	if #tips >= 3 then
		local p, r = resample(tips, WIND.Points), resample(bases, WIND.Points)
		centre = pivotOf(p, r)
		if centre and (tips[#tips] - centre).Magnitude > CRES.MaxRadius then centre = nil end
	end
	local cut = s.colours.cut
	local linger = if cut then cut.Linger else RIB.Linger
	local seconds = lerp(linger[1], linger[2], strength)
	local drift = if cut and cut.Still then 0 else lerp(RIB.Drift[1], RIB.Drift[2], strength)
	local t0 = letGoOf(s) or os.clock()
	windAlive += 1
	run({
		step = function(now: number): boolean
			local u = (now - t0) / seconds
			if u >= 1 then return false end
			layRibbon(ribbon, tips, bases, strength, s.colours, u, centre, heading * drift * (1 - (1 - u) * (1 - u)))
			return true
		end,
		done = function()
			giveRibbon(ribbon)
			windAlive -= 1
		end,
	})
end

local function strengthOf(life: number): number
	return math.clamp((life - WIND.Life[1]) / (WIND.Life[2] - WIND.Life[1]), 0, 1)
end

-- The thrust has landed: its gust pushes on a little and is gone.
local function lingerGust(s: Sampling, ribbon: Ribbon, way: Vector3)
	local tip, strength = s.tips[#s.tips], strengthOf(s.life)
	local t0 = os.clock()
	windAlive += 1
	run({
		step = function(now: number): boolean
			local u = (now - t0) / CFG.Gust.Seconds
			if u >= 1 then return false end
			layGust(ribbon, tip + way * (CFG.Gust.Travel * u), way, strength, s.colours, u)
			return true
		end,
		done = function()
			giveRibbon(ribbon)
			windAlive -= 1
		end,
	})
	local field = grassSystem()
	if field and field.sweep then
		field.sweep(tip - way * CFG.Gust.Length[1], way, CFG.Gust.Length[1] + CFG.Gust.Travel, lerp(CFG.Gust.Width[1], CFG.Gust.Width[2], strength) * 2, lerp(WIND.Grass[1], WIND.Grass[2], strength), CFG.Gust.Seconds * 2)
	end
end

-- The blade stopped: a swing keeps its ribbon where it was cut; a thrust (or a ribbon-less swing) gets the shaped crescent.
local function emitWind(s: Sampling)
	local ribbon = s.ribbon
	s.ribbon = nil
	if not ribbon then
		emitShape(s)
		return
	end
	local tips = s.tips
	local arc = 0
	for i = 2, #tips do arc += (tips[i] - tips[i - 1]).Magnitude end
	local thrust = isThrust(tips, s.bases)
	if #tips < 3 or arc < WIND.MinArc or thrust then
		local way = if thrust and #tips >= 3 and arc >= WIND.MinArc then thrustWay(tips, s.bases) else nil
		if way then lingerGust(s, ribbon, way) else giveRibbon(ribbon) end
		return
	end
	local strength = strengthOf(s.life)
	local root = s.body and s.body:FindFirstChild("HumanoidRootPart") :: BasePart?
	local heading = if root then root.CFrame.LookVector else (tips[#tips] - tips[1]).Unit
	lingerRibbon(s, ribbon, strength, heading)
	local field = grassSystem()
	if field and field.sweep then
		local width = lerp(WIND.Width[1], WIND.Width[2], strength)
		local seconds = lerp(RIB.Linger[1], RIB.Linger[2], strength)
		field.sweep(tips[1], heading, (tips[#tips] - tips[1]).Magnitude + lerp(RIB.Drift[1], RIB.Drift[2], strength), width * 4, lerp(WIND.Grass[1], WIND.Grass[2], strength), seconds * 2)
	end
end

local function dropSampling(trail: Trail)
	local s = sampling[trail]
	if s and s.ribbon then giveRibbon(s.ribbon) end
	if s and s.school then Schools.finish(s.school) end
	sampling[trail] = nil
end

-- The ribbon draws the stroke: the weapon's own trail (straight segments between frames) and its rim twin stay hidden.
local HIDDEN = NumberSequence.new(1)
hideTrail = function(trail: Trail)
	if trail.Transparency ~= HIDDEN then trail.Transparency = HIDDEN end
	local twin = trail.Parent and trail.Parent:FindFirstChild("SwingTrailRim")
	if twin and twin:IsA("Trail") and twin.Enabled then twin.Enabled = false end
end

local function beginSwing(trail: Trail)
	if not trail.Enabled or sampling[trail] or not trail.Parent then return end
	local life = trail.Lifetime -- the combat client's, before restyle lengthens it: it says how strong the move is
	local body = bodyOf(trail)
	local colours = coloursOf(body, trail.Color.Keypoints[1].Value)
	restyle(trail, colours)
	local a0, a1 = trail.Attachment0, trail.Attachment1
	if not (a0 and a1) or tooFar(a1.WorldPosition) then return end
	local ribbon = if RIB.Enabled then takeRibbon() else nil
	if ribbon then hideTrail(trail) end
	sampling[trail] = { trail = trail, a0 = a0, a1 = a1, tips = {}, bases = {}, body = body, life = life, colours = colours, ribbon = ribbon, school = Schools.begin(body, strengthOf(life), a1.WorldPosition) }
end

local function onTrailEnabled(trail: Trail)
	if trail.Enabled then
		-- deferred: a new trail is born enabled, and its colour and lifetime are set just after
		task.defer(beginSwing, trail)
	else
		local twin = trail.Parent and trail.Parent:FindFirstChild("SwingTrailRim")
		if twin and twin:IsA("Trail") then twin.Enabled = false end
		local s = sampling[trail]
		if not s then return end
		if s.body then
			local swing = swingOf(s.body) -- while it is still sampled: a hit can arrive just after the trail stops
			if swing then lastSwing[s.body] = swing end
		end
		sampling[trail] = nil
		emitWind(s)
		if s.school then Schools.finish(s.school) end
	end
end

local function hookTrail(inst: Instance)
	if not inst:IsA("Trail") or inst.Name ~= "SwingTrail" or hooked[inst] then return end
	local trail = inst :: Trail
	hooked[trail] = trail:GetPropertyChangedSignal("Enabled"):Connect(function()
		onTrailEnabled(trail)
	end)
	trail.Destroying:Connect(function()
		local c = hooked[trail]
		if c then c:Disconnect() end
		hooked[trail] = nil
		dropSampling(trail)
	end)
	if trail.Enabled then onTrailEnabled(trail) end
end

---------------------------------------------------------------------------
-- Blood
---------------------------------------------------------------------------
local function splat(hit: RaycastResult, size: number)
	local cap = BLOOD.MaxSplats[level()] or 0
	if cap <= 0 then return end
	while #splats >= cap do
		local old = table.remove(splats, 1)
		if old then give(old.part) end
	end
	local S = BLOOD.Splat
	local part = take(discPool, BLOOD.Color:Lerp(Color3.new(0, 0, 0), 1 - S.Darken), Enum.Material.SmoothPlastic, 0.05)
	local d = lerp(S.Size[1], S.Size[2], math.clamp(size / BLOOD.Size[2], 0, 1))
	local u = across(hit.Normal)
	part.Size = Vector3.new(S.Thick, d, d * (0.7 + math.random() * 0.5))
	part.CFrame = CFrame.fromMatrix(hit.Position + hit.Normal * (S.Thick / 2 + 0.005), hit.Normal, u)
	table.insert(splats, { part = part, born = os.clock() })
end

-- The body part a hit landed on: the region's first limb part, else the torso.
local function hostOf(target: Model, region: string?): BasePart?
	local names = region and LimbData.Parts and LimbData.Parts[region]
	local host = (names and target:FindFirstChild(names[1])) or target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")
	if host and host:IsA("BasePart") and not tooFar(host.Position) then return host end
	return nil
end

function StrikeFX.blood(target: Model, attacker: Model?, region: string?, kind: string)
	local drops = BLOOD.Drops[kind] or BLOOD.Drops.light
	local count = math.floor(drops * (BLOOD.Share[level()] or 0) + 0.5)
	local underOnly = count <= 0 and drops > 0 and level() == 0 and BLOOD.Level0Splat
	if count <= 0 and not underOnly then return end
	local host = hostOf(target, region)
	if not host then return end
	local from = attacker and attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	local dir = if from then (host.Position - from.Position) * Vector3.new(1, 0, 1) else host.CFrame.LookVector
	dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.xAxis
	local gravity = workspace.Gravity * BLOOD.Gravity
	local ignore: { Instance } = { target, fxFolder() }
	if attacker then table.insert(ignore, attacker) end
	if underOnly then
		local below = worldRay(host.Position + dir, -UP * 8, table.clone(ignore))
		if below then splat(below, BLOOD.Size[2]) end
		return
	end
	for _ = 1, count do
		if dropsAlive >= BLOOD.MaxDrops then break end
		local size = pick(BLOOD.Size)
		local drop = take(ballPool, BLOOD.Color, Enum.Material.SmoothPlastic, 0)
		drop.Size = Vector3.new(size, size, size)
		local side = dir:Cross(UP)
		local v = dir * pick(BLOOD.Speed) + UP * pick(BLOOD.Rise) + side * ((math.random() * 2 - 1) * BLOOD.Spread)
		local pos = host.Position + dir * (host.Size.Z / 2)
		drop.CFrame = CFrame.new(pos)
		dropsAlive += 1
		local t0 = os.clock()
		run({
			step = function(now: number, dt: number): boolean
				if now - t0 > BLOOD.DropLife then return false end
				local nextPos = pos + v * dt
				v -= UP * gravity * dt
				local hit = worldRay(pos, nextPos - pos, table.clone(ignore))
				if hit then
					splat(hit, size)
					return false
				end
				pos = nextPos
				drop.CFrame = CFrame.new(pos)
				return true
			end,
			done = function()
				give(drop)
				dropsAlive -= 1
			end,
		})
	end
end

---------------------------------------------------------------------------
-- Cracks, chips and dust
---------------------------------------------------------------------------
local function chips(position: Vector3, normal: Vector3, colour: Color3, material: Enum.Material)
	local q = level()
	local count = DEBRIS.Count[q] or 0
	local gravity = workspace.Gravity * 0.8
	for _ = 1, count do
		local size = pick(DEBRIS.Size)
		local chip = take(blockPool, colour, material, 0)
		chip.Size = Vector3.new(size, size * 0.7, size * 0.9)
		local spread = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.2
		local v = (normal + spread).Unit * pick(DEBRIS.Speed)
		local spin = Vector3.new(math.random(), math.random(), math.random()) * 12
		local pos, t0 = position + normal * 0.2, os.clock()
		run({
			step = function(now: number, dt: number): boolean
				local t = now - t0
				if t >= DEBRIS.Life then return false end
				v -= UP * gravity * dt
				pos += v * dt
				chip.CFrame = CFrame.new(pos) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
				chip.Transparency = math.max(0, (t / DEBRIS.Life - 0.6) / 0.4)
				return true
			end,
			done = function() give(chip) end,
		})
	end
	local D = DEBRIS.Dust
	if q < 2 then return end
	for _ = 1, D.Count do
		-- toward fog, but never darker than the surface (a dark halo reads as soot)
		local toward = colour:Lerp(D.Color, D.TowardFog)
		local tint = Color3.new(math.max(colour.R, toward.R), math.max(colour.G, toward.G), math.max(colour.B, toward.B))
		local puff = take(ballPool, tint, Enum.Material.SmoothPlastic, D.Alpha)
		local size = pick(D.Size)
		local drift = (normal + Vector3.new(math.random() - 0.5, math.random() * 0.4, math.random() - 0.5)).Unit * 2.2
		local t0 = os.clock()
		run({
			step = function(now: number): boolean
				local u = (now - t0) / D.Life
				if u >= 1 then return false end
				local d = size * (0.5 + u)
				puff.Size = Vector3.new(d, d, d)
				puff.CFrame = CFrame.new(position + normal * 0.4 + drift * u)
				puff.Transparency = D.Alpha + (1 - D.Alpha) * u
				return true
			end,
			done = function() give(puff) end,
		})
	end
end

-- A painted crack: one decal that grows out from the centre over Draw, stays, then fades.
local function decalCrack(image: string, position: Vector3, normal: Vector3, u: Vector3, v: Vector3, tint: Color3)
	local part = crackPool:take() :: Part
	local decal = part:FindFirstChildOfClass("Decal") :: Decal
	decal.Texture = image
	decal.Color3 = tint
	decal.Transparency = 0
	local angle = math.random() * TAU
	local frame = CFrame.fromMatrix(position + normal * CRACK.Lift, u * math.cos(angle) + v * math.sin(angle), normal)
	local size = pick(CRACK.DecalSize)
	local function grow(g: number)
		part.Size = Vector3.new(size * g, CRACK.Thick, size * g)
		part.CFrame = frame
	end
	grow(CRACK.DecalFrom)
	part.Parent = fxFolder()
	local entry = { parts = { part }, born = os.clock(), retire = false }
	table.insert(cracks, entry)
	run({
		step = function(now: number): boolean
			local age = now - entry.born
			if entry.retire and age < CRACK.Stay then entry.born = now - CRACK.Stay end
			if age <= CRACK.Draw + 0.05 then
				local t = math.clamp(age / CRACK.Draw, 0, 1)
				grow(CRACK.DecalFrom + (1 - CRACK.DecalFrom) * (1 - (1 - t) * (1 - t)))
			end
			if age < CRACK.Stay then return true end
			local fade = (age - CRACK.Stay) / CRACK.Fade
			if fade >= 1 then return false end
			decal.Transparency = fade
			return true
		end,
		done = function()
			give(part)
			local i = table.find(cracks, entry)
			if i then table.remove(cracks, i) end
		end,
	})
end

-- Breaks a surface at a point: jagged dark lines running out from a dark dent, with chips and dust.
function StrikeFX.crack(position: Vector3, normal: Vector3, colour: Color3?, material: Enum.Material?)
	local cap = CRACK.Max[level()] or 0
	if cap <= 0 or tooFar(position) then return end
	for i = 1, #cracks - cap + 1 do
		local old = cracks[i]
		if old then old.retire = true end
	end
	local base = colour or CRACK.Fallback
	local dark = base:Lerp(Color3.new(0, 0, 0), 1 - CRACK.Darken)
	local u, v = across(normal)
	local images: { string } = {}
	for _, id in ASSETS.Cracks do
		local image = assetId(id)
		if image then table.insert(images, image) end
	end
	if #images > 0 then
		decalCrack(images[math.random(#images)], position, normal, u, v, base) -- the image carries its own dark; tinted by the surface
		if level() > 0 then chips(position, normal, base, material or Enum.Material.Slate) end
		return
	end
	local parts: { Part } = {}
	local reach: { number } = {} -- each piece's share of the way out, for drawing the crack outward
	local dent = take(discPool, dark, Enum.Material.SmoothPlastic, 0)
	dent.Size = Vector3.new(CRACK.Thick, CRACK.Dent, CRACK.Dent)
	dent.CFrame = CFrame.fromMatrix(position + normal * CRACK.Lift, normal, u)
	table.insert(parts, dent)
	table.insert(reach, 0)
	local rays = math.random(CRACK.Rays[1], CRACK.Rays[2])
	for r = 1, rays do
		local angle = (r - 1 + math.random() * 0.6) / rays * TAU
		local dir = u * math.cos(angle) + v * math.sin(angle)
		local length = pick(CRACK.Length)
		local at = position
		local width = pick(CRACK.Width)
		for b = 1, CRACK.Bends do
			local bend = math.rad((math.random() * 2 - 1) * 28)
			dir = (dir * math.cos(bend) + normal:Cross(dir) * math.sin(bend)).Unit
			local seg = length / CRACK.Bends
			local nextAt = at + dir * seg
			local w = width * (1 - (b - 1) / CRACK.Bends * 0.7)
			local part = take(blockPool, dark, Enum.Material.SmoothPlastic, 0)
			part.Size = Vector3.new(w, CRACK.Thick, seg + w * 0.5)
			part.CFrame = CFrame.lookAt((at + nextAt) / 2 + normal * CRACK.Lift, nextAt + normal * CRACK.Lift, normal)
			table.insert(parts, part)
			table.insert(reach, b / CRACK.Bends)
			part.Transparency = 1
			at = nextAt
		end
	end
	local entry = { parts = parts, born = os.clock(), retire = false }
	table.insert(cracks, entry)
	if level() > 0 then chips(position, normal, base, material or Enum.Material.Slate) end
	run({
		step = function(now: number): boolean
			local age = now - entry.born
			if entry.retire and age < CRACK.Stay then entry.born = now - CRACK.Stay end
			if age <= CRACK.Draw + 0.05 then
				local out = age / CRACK.Draw
				for i, part in parts do part.Transparency = if reach[i] <= out then 0 else 1 end
			end
			if age < CRACK.Stay then return true end
			local u2 = (age - CRACK.Stay) / CRACK.Fade
			if u2 >= 1 then return false end
			for _, part in parts do part.Transparency = u2 end
			return true
		end,
		done = function()
			for _, part in parts do give(part) end
			local i = table.find(cracks, entry)
			if i then table.remove(cracks, i) end
		end,
	})
end

---------------------------------------------------------------------------
-- Contact: the short stack of layers where a hit lands
---------------------------------------------------------------------------
local function slotAt(index: number): Slot
	local slot = slots[index]
	if slot and slot.hit.Parent and slot.ground.Parent then return slot end
	if not (holder and holder.Parent) then
		local part = Instance.new("Part")
		part.Name = "StrikeEmitters"
		plain(part)
		part.Transparency = 1
		part.Size = Vector3.new(0.1, 0.1, 0.1)
		part.CFrame = CFrame.identity
		part.Parent = fxFolder()
		holder = part
		table.clear(slots)
	end
	local hit = Instance.new("Attachment")
	hit.Name = "Hit" .. index
	hit.Parent = holder
	local ground = Instance.new("Attachment")
	ground.Name = "Ground" .. index
	ground.Parent = holder
	slot = { hit = hit, ground = ground, emitters = {} }
	slots[index] = slot
	return slot
end

local function emitterFor(slot: Slot, layer: string, spec: any): ParticleEmitter?
	local made = slot.emitters[layer]
	if made then return made end
	local texture = assetId(ASSETS[spec.Asset])
	if not texture then return nil end
	local e = Instance.new("ParticleEmitter")
	e.Name = layer
	e.Enabled = false
	e.Rate = 0
	e.Texture = texture
	e.Color = ColorSequence.new(spec.Color)
	e.LightEmission = 0
	e.LightInfluence = spec.LightInfluence or 0
	e.Lifetime = NumberRange.new(spec.Life[1], spec.Life[2])
	e.Speed = NumberRange.new(spec.Speed[1], spec.Speed[2])
	e.SpreadAngle = Vector2.new(spec.Spread, spec.Spread)
	e.Drag = spec.Drag or 0
	e.Acceleration = spec.Acceleration or Vector3.zero
	e.Transparency = NumberSequence.new(spec.Alpha[1], spec.Alpha[2])
	e.ZOffset = spec.ZOffset or 0
	e.EmissionDirection = Enum.NormalId.Top
	if spec.Spin then e.Rotation = NumberRange.new(0, 360) end
	if spec.Velocity then e.Orientation = Enum.ParticleOrientation.VelocityParallel end
	if spec.Facing then e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular end
	if spec.Flipbook then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	e.Parent = if spec.Ground then slot.ground else slot.hit
	slot.emitters[layer] = e
	return e
end

-- The body that was hit flashes in the strike's colour for an instant (a smooth swell, not a hard flash).
local function flash(target: Model, colour: Color3)
	local F = CONTACT.Flash
	local cap = F.Max[level()] or 0
	local h: Highlight? = nil
	for _, free in flashes do
		if free.Adornee == nil then
			h = free
			break
		end
	end
	if not h then
		if #flashes >= cap then return end
		local made = Instance.new("Highlight")
		made.Name = "StrikeFlash"
		made.OutlineTransparency = 1
		made.DepthMode = Enum.HighlightDepthMode.Occluded
		table.insert(flashes, made)
		h = made
	end
	local light = h :: Highlight
	light.FillColor = colour
	local peak = 1 - (if Schools.reduced() then F.Reduced else F.Alpha)
	light.FillTransparency = 1
	light.Adornee = target
	light.Parent = fxFolder()
	local t0 = os.clock()
	run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= F.In + F.Out or not target.Parent then return false end
			local a = if t < F.In then t / F.In else 1 - (t - F.In) / F.Out
			light.FillTransparency = 1 - peak * a
			return true
		end,
		done = function()
			light.Adornee = nil
			light.FillTransparency = 1
		end,
	})
end

-- Heavies: ink speed lines shoot along the ground under the striker.
local function speedLines(attacker: Model, strength: number, colour: Color3)
	local L = CONTACT.Lines
	local count = L.Count[level()] or 0
	local root = attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	if count <= 0 or strength < L.From or not root then return end
	local ground = worldRay(root.Position, -UP * L.Down, { attacker, fxFolder() })
	local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if not ground or flat.Magnitude < 1e-3 then return end
	flat = flat.Unit
	local side = flat:Cross(UP)
	for _ = 1, count do
		local part = take(blockPool, if L.Tint == "Rim" then colour else L.Color, Enum.Material.SmoothPlastic, 0)
		part.Size = Vector3.new(pick(L.Width), L.Thick, pick(L.Length))
		local base = ground.Position + UP * L.Lift + side * ((math.random() * 2 - 1) * L.Side) + flat * pick(L.Start)
		local t0 = os.clock()
		run({
			step = function(now: number): boolean
				local u = (now - t0) / L.Seconds
				if u >= 1 then return false end
				local at = base + flat * L.Travel * (1 - (1 - u) * (1 - u))
				part.CFrame = CFrame.lookAt(at, at + flat)
				part.Transparency = u ^ 0.7
				return true
			end,
			done = function() give(part) end,
		})
	end
end

-- Where a hit lands: where the blade touches, thrown along the blade's travel (else along the line between the two bodies).
-- True when the strike's school draws its own blood.
local function contact(target: Model, attacker: Model?, region: string?, kind: string): boolean
	local strength = CONTACT.Kinds[kind]
	if not strength then return false end
	local host = hostOf(target, region)
	if not host then return false end
	local q = level()
	local swing = swingOf(attacker)
	local colours = coloursOf(attacker)
	local from = attacker and attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	local line = if from then (host.Position - from.Position) else host.CFrame.LookVector
	local blow = if swing and swing.dir then swing.dir elseif line.Magnitude > 1e-3 then line.Unit else UP
	local position = host.Position - blow * 0.6
	if swing then
		-- the point of the blade nearest to the limb: that is where it touches
		local blade = swing.tip - swing.base
		local along = if blade.Magnitude > 1e-3 then math.clamp((host.Position - swing.base):Dot(blade) / blade:Dot(blade), 0, 1) else 1
		local reach = swing.base + blade * along - host.Position
		position = host.Position + (if reach.Magnitude > CONTACT.Reach then reach.Unit * CONTACT.Reach else reach)
	end
	nextSlot = nextSlot % CONTACT.Slots + 1
	local slot = slotAt(nextSlot)
	slot.hit.WorldCFrame = CFrame.fromMatrix(position, (across(blow)), blow)
	local finisher = kind == "finisher"
	if finisher then
		local below = worldRay(host.Position, -UP * 8, { target, fxFolder() })
		if below then
			slot.ground.WorldCFrame = CFrame.new(below.Position)
			if q > 0 then chips(below.Position, below.Normal, surfaceColour(below), below.Material) end
		end
	end
	local bright = Schools.allowFlash(attacker) -- one big flash per strike, few per second on the whole screen
	local ownBlood, ownHit = Schools.hit(attacker, target, position, blow, strength, finisher, bright)
	local school = Schools.rowOf(attacker)
	local bleeds = not ownBlood and (BLOOD.Drops[kind] or 0) > 0
	local thrust = swing ~= nil and swing.thrust
	for layer, spec in CONTACT.Layers do
		local count = spec.Count[q] or 0
		local wanted = count > 0
			and (not spec.Blood or bleeds)
			and (not spec.Thrust or thrust)
			and (not spec.Finisher or finisher)
			and (not spec.Flash or bright)
			and not (spec.Star and ownHit)
			and not (spec.Dust and school and school.NoDust)
			and not (layer == "Sparks" and school and school.NoSparks)
		local e = if wanted then emitterFor(slot, layer, spec) else nil
		if e and spec.Tint == "Rim" then e.Color = ColorSequence.new(colours.rim) end
		if e then
			local k = lerp(1, spec.Heavy, strength)
			e.Size = NumberSequence.new(spec.Size[1] * k, spec.Size[2] * k)
			e:Emit(math.max(1, math.floor(count * (0.5 + 0.5 * strength) + 0.5)))
		end
	end
	flash(target, colours.rim)
	if attacker then speedLines(attacker, strength, colours.rim) end
	return ownBlood
end

-- A body thrown by a hit: the first wall it meets cracks; a knockdown also cracks the floor it lands on.
local function watchThrow(target: Model, attacker: Model?, reaction: string?)
	local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or tooFar(root.Position) or (CRACK.Max[level()] or 0) <= 0 then return end
	local from = attacker and attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	local dir = if from then (root.Position - from.Position) * Vector3.new(1, 0, 1) else Vector3.zero
	if dir.Magnitude < 1e-3 then return end
	dir = dir.Unit
	local t0 = os.clock()
	local walled, floored = false, reaction ~= "knockdown"
	local function hitsWorld(hit: RaycastResult?): boolean
		return hit ~= nil and not CollectionService:HasTag(hit.Instance, CRACK.NeverTag)
	end
	run({
		step = function(now: number): boolean
			local t = now - t0
			if not root.Parent then return false end
			if not walled and t <= CRACK.Watch then
				local ignore: { Instance } = { target, fxFolder() }
				if attacker then table.insert(ignore, attacker) end
				local hit = worldRay(root.Position, dir * CRACK.Reach, ignore)
				if hit and hitsWorld(hit) and math.abs(hit.Normal.Y) < 0.55 then
					walled = true
					StrikeFX.crack(hit.Position, hit.Normal, surfaceColour(hit), hit.Material)
				end
			end
			if not floored and t >= CRACK.FloorAfter then
				floored = true
				local hit = worldRay(root.Position, -UP * 6, { target, fxFolder() })
				if hit and hitsWorld(hit) and hit.Normal.Y >= 0.55 then
					StrikeFX.crack(hit.Position, hit.Normal, surfaceColour(hit), hit.Material)
				end
			end
			return (not walled and t <= CRACK.Watch) or not floored
		end,
		done = function() end,
	})
end

local function onHit(target: any, attacker: any, region: any, _: any, finisher: any, info: any)
	if typeof(target) ~= "Instance" or not target:IsA("Model") then return end
	local kind = if type(info) == "table" and type(info.kind) == "string" then info.kind else "light"
	local reaction = if type(info) == "table" and type(info.reaction) == "string" then info.reaction else nil
	local by = if typeof(attacker) == "Instance" and attacker:IsA("Model") and attacker ~= target then attacker else nil
	if finisher == true then kind = "finisher" end
	local where = if type(region) == "string" then region else nil
	if not contact(target, by, where, kind) then StrikeFX.blood(target, by, where, kind) end
	if finisher == true or (reaction and CRACK.Reactions[reaction]) then
		watchThrow(target, by, if finisher == true then "knockdown" else reaction)
	end
end

---------------------------------------------------------------------------
-- The one loop: runs only while something is alive
---------------------------------------------------------------------------
local function step(dt: number)
	local now = os.clock()
	for trail, s in sampling do
		-- a fighter removed mid-swing takes the trail along inside its model: the trail still has a parent then
		if not trail:IsDescendantOf(workspace) then
			dropSampling(trail)
		elseif #s.tips < 60 then
			table.insert(s.tips, s.a1.WorldPosition)
			table.insert(s.bases, s.a0.WorldPosition)
			if s.school then Schools.feed(s.school, s.a1.WorldPosition, s.a0.WorldPosition, dt) end
			local ribbon = s.ribbon
			if ribbon then hideTrail(trail) end
			if ribbon and #s.tips >= 2 then
				local gone = letGoOf(s)
				local u = if gone then math.min((now - gone) / s.colours.cut.Linger[1], 1) else 0
				local way = if isThrust(s.tips, s.bases) then thrustWay(s.tips, s.bases) else nil
				if way then
					layGust(ribbon, s.tips[#s.tips], way, strengthOf(s.life), s.colours, u)
				else
					layRibbon(ribbon, s.tips, s.bases, strengthOf(s.life), s.colours, u, nil, Vector3.zero)
				end
			end
		end
	end
	local i = 1
	while i <= #effects do
		local effect = effects[i]
		local ok, alive = pcall(effect.step, now, dt)
		if ok and alive then
			i += 1
		else
			effect.done()
			effects[i] = effects[#effects]
			effects[#effects] = nil
		end
	end
	-- splats fade out on their own clock (they are not effects: nothing moves)
	local S = BLOOD.Splat
	local j = 1
	while j <= #splats do
		local entry = splats[j]
		local age = now - entry.born
		if age >= S.Stay + S.Fade then
			give(entry.part)
			table.remove(splats, j)
		else
			if age > S.Stay then entry.part.Transparency = 0.05 + 0.95 * (age - S.Stay) / S.Fade end
			j += 1
		end
	end
end

function StrikeFX.start()
	if started then return end
	started = true
	Schools.init({ run = run, folder = fxFolder, ray = worldRay, level = level })
	stepConnection = RunService.Heartbeat:Connect(step)
	table.insert(connections, workspace.DescendantAdded:Connect(hookTrail))
	for _, other in Players:GetPlayers() do
		if other.Character then
			for _, inst in other.Character:GetDescendants() do hookTrail(inst) end
		end
	end
	local remote = ReplicatedStorage:WaitForChild("CombatRemote", 30)
	if remote and remote:IsA("RemoteEvent") then
		table.insert(connections, remote.OnClientEvent:Connect(function(event: any, ...: any)
			if event == "Hit" then onHit(...) end
		end))
	end
end

function StrikeFX.stop()
	started = false
	for _, c in connections do c:Disconnect() end
	table.clear(connections)
	for trail, c in hooked do
		c:Disconnect()
		hooked[trail] = nil
	end
	for trail in sampling do dropSampling(trail) end
	if stepConnection then stepConnection:Disconnect() end
	stepConnection = nil
	for _, effect in effects do effect.done() end
	table.clear(effects)
	Schools.stop()
	for _, entry in splats do give(entry.part) end
	table.clear(splats)
	for _, light in flashes do light:Destroy() end
	table.clear(flashes)
	if holder then holder:Destroy() end
	holder = nil
	if ribbonHolder then ribbonHolder:Destroy() end
	ribbonHolder = nil
	table.clear(freeRibbons)
	ribbonsAlive = 0
	table.clear(slots)
	table.clear(lastSwing)
end

function StrikeFX.stats(): { effects: number, wind: number, drops: number, splats: number, cracks: number }
	return { effects = #effects, wind = windAlive, drops = dropsAlive, splats = #splats, cracks = #cracks }
end

return StrikeFX
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.StrikeClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: starts the strike effects on this client: sword wind off swings, blood from hits, cracks where bodies are driven into walls and floors.
-- Dependencies: ReplicatedStorage.StrikeFX (reads the Quality attribute itself, so no setting hook is needed here).
-- Public: none. Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "StrikeClient".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StrikeFX = require(ReplicatedStorage:WaitForChild("StrikeFX"))

StrikeFX.start()
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.LootMarks', class = 'LocalScript', source = [=[
--!strict
-- Purpose: marks loot sacks near you: an outline on the nearest one in reach and, over the nearest few, how many items each holds.
-- Dependencies: LootConfig (Marks, Tag), ElysiumUI (design system); sacks carry the attributes Items and Death (LootService).
-- Public: none. Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "LootMarks".

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CFG = require(ReplicatedStorage:WaitForChild("LootConfig"))
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))

local MARKS = CFG.Marks
local player = Players.LocalPlayer

-- one Highlight for the whole game (Roblox draws few at once), moved to the sack that matters
local outline = Instance.new("Highlight")
outline.Name = "LootOutline"
outline.DepthMode = Enum.HighlightDepthMode.Occluded
outline.FillTransparency = MARKS.OutlineFill
outline.OutlineTransparency = 0
outline.Enabled = false
outline.Parent = player:WaitForChild("PlayerGui")

-- count badges: a fixed few, reused
type Badge = { gui: BillboardGui, label: TextLabel }
local badges: { Badge } = {}
for i = 1, MARKS.MaxCounts do
	local gui = Instance.new("BillboardGui")
	gui.Name = "LootCount" .. i
	gui.Size = UDim2.fromOffset(44, 22)
	gui.StudsOffsetWorldSpace = Vector3.new(0, MARKS.BadgeHeight, 0)
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = MARKS.CountRange
	gui.Enabled = false
	local label = UI.text("Caption", "", {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = UI.Color.Ink,
		BackgroundColor3 = UI.Color.HudPlate,
		BackgroundTransparency = UI.Alpha.HudPlate,
		Parent = gui,
	}) :: TextLabel
	UI.stroke(label, UI.Color.Rule)
	gui.Parent = player:WaitForChild("PlayerGui")
	badges[i] = { gui = gui, label = label }
end

type Near = { model: Model, d: number }
local near: { Near } = {}
local byDistance = function(a: Near, b: Near): boolean return a.d < b.d end

local function refresh()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	table.clear(near)
	if root then
		local here = root.Position
		for _, bag in CollectionService:GetTagged(CFG.Tag) do
			local sack = bag:IsA("Model") and bag.PrimaryPart
			if sack and bag:IsDescendantOf(workspace) then
				local d = (sack.Position - here).Magnitude
				if d <= MARKS.CountRange then table.insert(near, { model = bag :: Model, d = d }) end
			end
		end
		table.sort(near, byDistance)
	end
	local first = near[1]
	if first and first.d <= MARKS.OutlineRange then
		local death = first.model:GetAttribute("Death") == true
		outline.OutlineColor = if death then MARKS.DeathOutline else MARKS.Outline
		outline.FillColor = outline.OutlineColor
		outline.Adornee = first.model
		outline.Enabled = true
	else
		outline.Enabled = false
		outline.Adornee = nil :: any
	end
	for i, badge in badges do
		local entry = near[i]
		local count = entry and entry.model:GetAttribute("Items")
		if entry and typeof(count) == "number" and count > 0 then
			badge.gui.Adornee = entry.model.PrimaryPart :: any
			badge.label.Text = "×" .. tostring(count)
			badge.gui.Enabled = true
		else
			badge.gui.Enabled = false
			badge.gui.Adornee = nil :: any
		end
	end
end

-- a few times a second is enough to follow a walk; nothing runs per frame
local since = 0
RunService.Heartbeat:Connect(function(dt: number)
	since += dt
	if since < MARKS.Seconds then return end
	since = 0
	refresh()
end)
]=] })
table.insert(PATCHES, { path = 'ReplicatedStorage.ElysiumTheme', hunks = { { [=[
	Gold = hex("#C2A059"), -- hope. Rule 3: gold is earned
	OnWine = hex("#14110F"), -- text on a wine fill
]=], [=[
	Gold = hex("#C2A059"), -- hope. Rule 3: gold is earned
	CastGold = hex("#FFD275"), -- magic being cast (owner, Dec 21: "ethereal gold"): Gold's hue lit from inside; effects only, not UI
	OnWine = hex("#14110F"), -- text on a wine fill
]=] }, { [=[
	Tide = hex("#8FB0D6"),
	Health = hex("#C4605A"), -- wine
]=], [=[
	Tide = hex("#8FB0D6"),
	-- Kairos (owner, Dec 17): the whole city in a greyed green between verdigris and tide
	KairosGreen = hex("#8EA99E"),
	Health = hex("#C4605A"), -- wine
]=] }, { [=[
	Wax = hex("#8F3C3C"),
}
]=], [=[
	Wax = hex("#8F3C3C"),
}
-- Sword strikes (owner, Dec 21-22: plain white, with a look per school of magic). Effects only, never UI.
UI.Strike = {
	Cut = hex("#FFFFFF"), -- the plain strike
	FireDeep = hex("#801405"), Fire = hex("#F25210"), FireHot = hex("#FFAE40"), FireCore = hex("#FFEBBF"),
	Storm = hex("#B8B4E8"), StormGlow = hex("#9985FF"), StormCore = hex("#F7F5FF"), StormLight = hex("#7A55FF"),
	SeaDeep = hex("#1A476B"), Sea = hex("#3D8AAD"), SeaPale = hex("#9ED6E6"), SeaFoam = hex("#F0F7F5"),
	Holy = UI.Color.CastGold, HolyLight = hex("#FFA63D"), HolyCore = hex("#FFF0CC"), -- the light it throws (orange, or grass turns olive), the hot middle
	Blood = hex("#1A0710"), BloodEdge = hex("#7C1F5E"), BloodGlow = hex("#4A1A66"), -- near-black with a faint glow (owner's pick, Dec 22); never red
}
]=] }, { [=[
UI.Color.Poise = UI.Color.Stamina
UI.Color.Resolve = UI.Color.Mana
]=], [=[
UI.Color.Poise = UI.Color.Stamina
-- Blood (effects): wine-soft darkened halfway toward bg. In Elysium blood is the colour of Vessina's
-- wine, dark and close, never bright red (VFX master prompt, Blood family).
UI.Color.Blood = UI.Color.WineSoft:Lerp(UI.Color.Bg, 0.45)
UI.Color.Resolve = UI.Color.Mana
]=] }, { [=[
		HorizonGlow = rgb(214, 120, 110),
	},
	BlueDwarf = { Core = rgb(236, 246, 255), Glow = UI.Color.Tide },
	BlueHour = { Tint = UI.Color.Tide, Strength = 0.45 },
	Moon = { Tint = UI.Color.Ink, Halo = UI.Color.Ink, GiltRim = UI.Color.Gold },
	Lightning = { Ambient = UI.Color.Ink, Outdoor = UI.Vellum.Surface, Bolt = UI.Vellum.Surface, Light = UI.Color.Ink },
]=], [=[
		HorizonGlow = rgb(214, 120, 110),
		-- the painted living star (sky-bodies v5, approved Dec 17): Day high in the sky, Dusk low
		Painted = {
			DayCentre = hex("#FCE8C4"), DayEdge = hex("#EFA46C"), DayGlow = hex("#F6D2A8"), DayHot = hex("#FFF4E2"), DayFlare = hex("#FFC08C"),
			DuskCentre = hex("#FFB48E"), DuskEdge = UI.Color.Wine, DuskGlow = hex("#F88A68"), DuskHot = hex("#FFD8BE"), DuskFlare = hex("#FF9670"),
			Haze = hex("#D8544E"), -- the wide flat band along the horizon at the wine hour
			Wine = hex("#C4483C"), -- the lower limb below about 8 degrees
		},
	},
	BlueDwarf = {
		Core = rgb(236, 246, 255),
		Glow = UI.Color.Tide,
		-- a small sun of its own, not a star: white-blue swirling face, soft short shafts
		Painted = { Centre = hex("#D6E8FF"), Edge = hex("#5F8CCB"), Glow = UI.Color.Tide, Rays = hex("#DCEAFA"), Ring = UI.Color.Tide, Hot = hex("#EEF6FF") },
	},
	BlueHour = { Tint = UI.Color.Tide, Strength = 0.45 },
	Moon = { Tint = UI.Color.Ink, Halo = UI.Color.Ink, GiltRim = UI.Color.Gold, Earthshine = UI.Color.Tide },
	Lightning = { Ambient = UI.Color.Ink, Outdoor = UI.Vellum.Surface, Bolt = UI.Vellum.Surface, Light = UI.Color.Ink },
]=] }, { [=[
	-- stylised forest reference clip): verdigris softened towards the day fog.
	Fog = { Dawn = hex("#A39B90"), Day = rgb(196, 190, 180), Night = UI.Color.Fog, Forest = UI.Color.Verdigris:Lerp(rgb(196, 190, 180), 0.3), Ash = UI.Color.Fog },
	Rain = { Drop = rgb(196, 193, 187), Puddle = rgb(52, 47, 43) },
]=], [=[
	-- stylised forest reference clip): verdigris softened towards the day fog.
	Fog = { Dawn = hex("#A39B90"), Day = rgb(196, 190, 180), Night = UI.Color.Fog, Forest = UI.Color.Verdigris:Lerp(rgb(196, 190, 180), 0.3), Ash = UI.Color.Fog, Kairos = UI.Color.KairosGreen },
	-- the far land painted on the horizon ring (HorizonRing.lua), before light and haze tint it
	Horizon = {
		Grass = hex("#74805A"), Forest = hex("#4E5E44"), Rock = hex("#8E877C"),
		Basalt = hex("#46403E"), -- the Colum's eastern volcanoes
		Snow = UI.Color.Ink, Sea = hex("#3E5A78"),
	},
	-- Kairos: permanent green twilight; its fog ring is lit from inside by cold green fell-fire.
	Kairos = {
		Ambient = UI.Color.KairosGreen:Lerp(rgb(0, 0, 0), 0.6),
		OutdoorAmbient = UI.Color.KairosGreen:Lerp(rgb(0, 0, 0), 0.5),
		Atmosphere = UI.Color.KairosGreen:Lerp(rgb(0, 0, 0), 0.12),
		Decay = UI.Color.Verdigris:Lerp(rgb(0, 0, 0), 0.55),
		Tint = UI.Color.KairosGreen:Lerp(rgb(255, 255, 255), 0.72),
	},
	Rain = { Drop = rgb(196, 193, 187), Puddle = rgb(52, 47, 43) },
]=] }, { [=[
		halo.Parent = label
	end
]=], [=[
		halo.Parent = label
		-- [ElysiumBugfix] a stroke does not fade with its text: without this the outline of a
		-- faded label stays on screen (the city titles that never went away)
		halo.Transparency = label.TextTransparency
		label:GetPropertyChangedSignal("TextTransparency"):Connect(function()
			halo.Transparency = label.TextTransparency
		end)
	end
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.LootConfig', hunks = { { [=[
-- Dependencies: ElysiumTheme (colours, through the world tone).
-- Public: the config table: Reach, Seconds, MaxEntries, MaxBags, MergeRadius, RateLimit, Look, Prompt, Remote, Folder, Tag.

]=], [=[
-- Dependencies: ElysiumTheme (colours, through the world tone).
-- Public: the config table: Reach, Seconds, MaxEntries, MaxBags, MergeRadius, RateLimit, Look, Prompt, Marks, Remote, Folder, Tag.

]=] }, { [=[

	-- the bag model: a tied sack in four anchored parts, no collision, no shadow.
]=], [=[

	-- what marks a sack for players near it (LootMarks, client): an outline on the nearest one in reach,
	-- and how many items it holds over each of the nearest few. Seconds = how often the nearest are found.
	Marks = {
		OutlineRange = 24, CountRange = 40, MaxCounts = 6, Seconds = 0.2,
		Outline = Theme.Color.Ink, DeathOutline = Theme.Color.Wine, OutlineFill = 0.88,
		BadgeHeight = 2.6, -- studs over the sack's top
	},

	-- the bag model: a tied sack in four anchored parts, no collision, no shadow.
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.LootService', hunks = { { [=[
	local prompt = bag.model.PrimaryPart and bag.model.PrimaryPart:FindFirstChild("LootPrompt")
	if prompt and prompt:IsA("ProximityPrompt") then
		local n = 0
		for _, s in ipairs(bag.items) do n += s.count end
		prompt.ObjectText = ("%s's %s (%d)"):format(bag.ownerName, bag.kind == "Death" and "pouch" or "bag", n)
]=], [=[
	local prompt = bag.model.PrimaryPart and bag.model.PrimaryPart:FindFirstChild("LootPrompt")
	local n = 0
	for _, s in ipairs(bag.items) do n += s.count end
	-- the count clients show over the sack from further away than the prompt (LootMarks)
	bag.model:SetAttribute("Items", n)
	bag.model:SetAttribute("Death", bag.kind == "Death")
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.ObjectText = ("%s's %s (%d)"):format(bag.ownerName, bag.kind == "Death" and "pouch" or "bag", n)
]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("VideoFXInstallBackup") or Instance.new("Folder")
backup.Name = "VideoFXInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("VideoFXInstallReport") or Instance.new("StringValue")
rv.Name = "VideoFXInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[VideoFXInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

