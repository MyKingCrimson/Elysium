-- Elysium: Ringbearers — combat and movement animation config (shared)
-- ModuleScript in ReplicatedStorage, named "AnimConfig".
--
-- Every timing of the animation overhaul lives here or in a moveset file
-- (ReplicatedStorage.Movesets.<Id>). Frames are 60 per second everywhere.
-- Values marked (proposed) are first guesses to tune in playtests; they are
-- listed again in combat/ANIMATION-REPORT.md.

local C = {}

C.FPS = 60

---------------------------------------------------------------------------
-- FRAME DATA: allowed ranges per kind of move. Movesets.validate() checks
-- every move of every weapon against these and CombatTests reports breaks.
---------------------------------------------------------------------------
C.Frames = {
	light = { startup = { 10, 14 }, active = { 3, 6 }, recovery = { 12, 18 } },
	heavy = { startup = { 22, 32 }, active = { 4, 8 }, recovery = { 24, 36 } },
	finisher = { startup = { 14, 20 }, active = { 4, 8 }, recovery = { 30, 45 } }, -- the punish window
	sprint = { startup = { 12, 18 }, active = { 4, 8 }, recovery = { 18, 28 } }, -- (proposed)
	air = { startup = { 10, 16 }, active = { 5, 12 }, recovery = { 16, 26 } }, -- (proposed)
	skill = { startup = { 18, 36 }, active = { 4, 14 }, recovery = { 26, 45 } }, -- (proposed)
}

-- How a move's phases are keyed (shares of the phase, see Clips.bake).
-- Poses from the approved key pose sheets (SheetPoses) replace the wind, hit and
-- follow poses of matching weapon moves. false: the moves as they were keyed before.
C.Sheets = { Enabled = true }

-- Finished motion made offline (combat/clipbank, tools/animlab). false: every move is
-- baked from its key poses when it is first used, as before.
C.Bank = { Enabled = true }

-- Every weapon's own fighting style from the approved films (ReplicatedStorage.WeaponStyles, tools/animlab/styles_bake.py).
-- false: the weapon fights with its old light chain and heavy again. Read when the game starts, on the server and on every client.
C.OwnStyles = { Enabled = true }

-- How a weapon's level changes the look of its attacks (never frames or hits).
-- From: the level at which beginner, adept and master start. Bank: ending of their ClipBank modules.
C.Mastery = { From = { 1, 30, 65 }, Bank = { "", "Adept", "Master" } } -- (proposed)

C.Keying = {
	AimMax = 30, -- degrees the body may turn in behind a blow to bring it onto the centre line (proposed)
	AimMin = 3,
	FloorDepth = 3.0, -- studs from the root down to the ground (R15 at scale 1)
	FloorClear = 0.1, -- the point of a weapon stays this far above it
	FloorStep = 4, FloorSteps = 40, FloorMax = 60, FloorPasses = 14, -- degrees per step, steps, most a joint may be eased (proposed)
	WindAt = 0.55, -- the wind-up pose is reached this far into startup, then held (the telegraph)
	WindDrift = 0.06, -- while held, the coil keeps creeping this far past the pose
	HitAt = 0.55, -- the strike pose is reached this far into the active frames
	FollowFrames = 3, -- overshoot frames after the active window
	SettleAt = 0.45, -- the body starts easing back to guard this far into recovery
	BlendIn = 4, -- crossfade frames from whatever was playing into a new clip
	BlendOut = 8, -- crossfade frames from a finished or cancelled clip back to the stance
	CancelBlend = 7, -- feint, dash-cancel and jump-cancel flow out over this many frames
}

---------------------------------------------------------------------------
-- NETWORK
---------------------------------------------------------------------------
C.Net = {
	ReferencePing = 0.150, -- every heavy must stay reactable at this ping (round trip)
	ReactionTime = 0.215, -- (proposed) visual reaction time of a ready player
	MaxRewind = 0.200, -- lag compensation never rewinds a target further than this
	InterpDelay = 0.030, -- (proposed) what clients add on top of ping when drawing others
	BodyDelay = 0.150, -- (measured Dec 24: 0.15 to 0.17) how late a running player's own body arrives on the server, whatever their ping
	LeadMax = 4, -- (proposed) studs an attack out of a run is moved ahead for that at most
	DropMax = 6, -- (proposed) studs an attack out of a jump is moved down for the same delay at most
	LeadSpeed = 4, -- (proposed) studs/s the body must still be coming forward for it
	DefenderGrace = 0.150, -- a block, parry or dash is back-dated by the defender's ping, up to this
	GraceJitter = 0.035, -- (proposed) a hit waits this much longer than the defender's ping for their answer, so an input that arrives a frame or two late still counts
	History = 0.5, -- seconds of positions kept per fighter
	SimPing = 0, -- test switch: seconds of extra round trip added to every player (CombatTests sets it)
}

---------------------------------------------------------------------------
-- INPUT
---------------------------------------------------------------------------
C.Input = {
	BufferFrames = 10, -- an attack pressed this close before you can act is queued
	ChainResetFrames = 42, -- the light chain drops back to hit 1 this long after a recovery ends
	FeintUntil = 0.7, -- a light can be feinted during this share of its startup
	FeintCost = 15,
	DashCancelFrom = 0.5, -- (proposed) dash- and jump-cancel open this far into recovery, never in startup
	DashCancelFromKind = { finisher = 0.85 }, -- (proposed) the flourish stays committed longer: that is its punish window
	CancelCost = 10, -- extra resolve for a cancel, on top of the dash's own cost
	DashAttackFrames = 14, -- (proposed) after a dash ends, a light press inside this many frames is the dash attack
	SprintAttackSpeed = 20, -- flat speed above which a light is the sprint attack
	SkillCooldown = 6, -- (proposed) seconds between uses of a weapon skill
	KeepFrom = 0.5, -- (proposed) a press made after this share of a blow's startup is kept until you are free, however long that takes
	AnswerWithin = 0.25, -- (proposed) seconds on top of the ping after which something your screen showed by itself is taken back when the server never confirmed it
	StrikeFromGuard = true, -- a click with the guard up lowers it and strikes
	Aim = { Rate = 16, Lock = 4, Pull = 30, Reach = 5, Late = 20 }, -- (proposed) a blow and a guard turn the body to where you look: radians a second; frames before the contact in which it stands; degrees and studs past the weapon within which it goes to the opponent instead; a blow sooner than so many frames takes the direction sent with the press
	AttackMove = 0.4, -- (proposed) share of walk speed you keep while an attack plays (full again once it can be cancelled)
}

---------------------------------------------------------------------------
-- STEP. Where the step of an attack (and a push) ends before another body.
---------------------------------------------------------------------------
C.Step = {
	Gap = 3, -- (proposed) studs between the middles of the two: an arm's length
	GapOf = { -- what only wounds closer up: a move's id, or what it strikes with (Movesets `src`)
		Shoulder = 1.8, Body = 1.8, Head = 1.9, LKnee = 1.8, RKnee = 1.8, LElbow = 2.2, RElbow = 2,
		Dagger3 = 2.5, DaggerKick = 2.8, Silat3 = 2.4, SilatKick = 3.2, SilatSprint = 2.7, Kali3 = 2.8, KaliRedonda = 1.9, Spear2 = 1.4, MoonGibbous = 3.4,
		Brawl2 = 2.8, Muay3 = 3.2, Fist1 = 3.2, Fist2 = 2.9, Fist3 = 2.5, FistHeavy = 2.8,
		-- the sole or the knuckles touch the body here, instead of going into it (tools/animlab/reach.luau)
		MuaySprint = 3.4, FistSprint = 3.3, BrawlSprint = 2.4, SwordShove = 3.4, FistShove = 3.5, BrawlOverhand = 3.3, MuayTeep = 2.8,
		FistAir = 3.3, BrawlAir = 3.2, MuayAir = 2.4,
	},
	RunOut = { Speed = 14, Frames = 15 }, -- (proposed) studs/s a running attack still has as the blow ends, and the frames in which it fades
	Beside = 1.5, -- a body whose middle lies further beside the way than this doesn't stop it
	Height = 4, -- nor does one this far above or below
	Chest = 0.85, -- (proposed) the share of a GapOf that is the other's chest and the striker's sole or knuckles; the rest grows and shrinks with the striker
}
-- Where a move's step ends, for a striker of this size (`body` of Kinematics.rigOf, 1 = human): short legs step in closer, or a dwarf's kick would fall short.
function C.stepGap(move, body)
	if move and move.gap then return C.Step.Chest + (move.gap - C.Step.Chest) * (body or 1) end -- a weapon's own style knows its distance
	local gap = move and (C.Step.GapOf[move.id] or C.Step.GapOf[move.src])
	if not gap then return C.Step.Gap end
	return C.Step.Chest + (gap - C.Step.Chest) * (body or 1)
end

---------------------------------------------------------------------------
-- HUES. The Elysium Game design system's Sunless palette: an effect's hue says
-- what it is (ink = physical force, alarm = danger, wine = blood, tide = the
-- arcane, gold = the divine only). These are copies of the design tokens; when
-- the shared Theme module exists they should be read from it instead.
---------------------------------------------------------------------------
-- The shared theme (ReplicatedStorage.ElysiumTheme) is the source when it is
-- installed; the hex values are the same tokens, used when it is not.
local theme
do
	local module = script.Parent and script.Parent:FindFirstChild("ElysiumTheme")
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then theme = result end
	end
end
local function hue(name, hex)
	if theme then
		for _, source in ipairs({ theme, theme.Colors, theme.Color, theme.Sunless, theme.Palette }) do
			local value = type(source) == "table" and source[name] or nil
			if typeof(value) == "Color3" then return value end
		end
	end
	return Color3.fromHex(hex)
end
C.Hue = {
	ink = hue("Ink", "#E9E3D9"),
	inkSoft = hue("InkSoft", "#A79F94"),
	inkFaint = hue("InkFaint", "#8F877D"),
	alarm = hue("Alarm", "#D9934A"),
	wine = hue("Wine", "#C4605A"),
	wineSoft = hue("WineSoft", "#A8514C"),
	tide = hue("Tide", "#8FB0D6"),
	fog = hue("Fog", "#4D463F"),
	bg = hue("Bg", "#14110F"),
	health = hue("Health", "#C4605A"),
	stamina = hue("Stamina", "#7FB09A"),
	mana = hue("Mana", "#8FB0D6"),
}

---------------------------------------------------------------------------
-- HIT FEEL
---------------------------------------------------------------------------
C.Feel = {
	FxRange = 150, -- studs from the camera beyond which no combat effect is spawned (proposed)
	AnimRange = 260, -- studs beyond which other characters are not posed at all (proposed)
	HitStop = { light = 3, heavy = 6, finisher = 6, sprint = 4, air = 5, skill = 6, block = 2, parry = 8 }, -- frames (proposed)
	HitStopIn = 0.3, HitStopAhead = 1.5, -- frames past the touch in which a hit-stop shows the weapon; the most a clip skips ahead for that
	HitStopWait = 0.45, HitStopRepay = 0.2, -- your own blow stops by itself: seconds the server may take to confirm it; the share of a clip's speed by which a stop too long or too short is made up for (proposed)
	CameraKick = { light = 0, heavy = 0.45, finisher = 0.4, sprint = 0, air = 0.35, skill = 0.5 }, -- studs; one small kick on a heavy hit, nothing else moves the camera
	CameraKickTime = 0.16,
	ParrySlow = { scale = 0.35, time = 0.22 }, -- the parried attacker plays at this speed for this long (proposed)
}

-- Trails. Base weapons leave greyish white; a weapon's TrailColor or a
-- character's FxColor (element, enchantment) replaces the base colour.
C.Trail = {
	Base = C.Hue.ink, -- physical force is pale
	light = { width = 0.55, life = 0.11, alpha = 0.45 }, -- share of the blade, seconds, start transparency
	heavy = { width = 1.0, life = 0.22, alpha = 0.05, tint = C.Hue.alarm }, -- a heavy is a warning: alarm, until a weapon sets its own colour
	finisher = { width = 0.85, life = 0.2, alpha = 0.1 },
	sprint = { width = 0.7, life = 0.16, alpha = 0.25 },
	air = { width = 0.85, life = 0.2, alpha = 0.15 },
	skill = { width = 1.0, life = 0.26, alpha = 0.0 },
}

-- Heavy startup: a glint on the weapon and an audio cue.
C.Glint = { Frames = 9, Size = 2.4, Color = C.Hue.alarm } -- the wind-up cue is a warning

-- Sounds. The rbxasset files ship with every Roblox client; they stand in
-- until real sound design exists (see OPEN QUESTIONS in the report).
C.Sounds = {
	SwingLight = { id = "rbxasset://sounds/swordslash.wav", volume = 0.35, speed = 1.25 },
	SwingHeavy = { id = "rbxasset://sounds/swordlunge.wav", volume = 0.5, speed = 0.8 },
	HeavyCue = { id = "rbxasset://sounds/unsheath.wav", volume = 0.6, speed = 1.35 },
	HitFlesh = { id = "rbxasset://sounds/hit.wav", volume = 0.6, speed = 1.0 },
	HitMetal = { id = "rbxasset://sounds/metal.ogg", volume = 0.6, speed = 1.1 },
	HitWood = { id = "rbxasset://sounds/snap.mp3", volume = 0.5, speed = 0.9 },
	Parry = { id = "rbxasset://sounds/metal.ogg", volume = 0.9, speed = 1.7 },
	GuardBreak = { id = "rbxasset://sounds/collide.wav", volume = 0.7, speed = 0.8 },
	Blink = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.4, speed = 1.5 },
}

-- Sparks by what was hit.
C.Sparks = {
	flesh = { color = C.Hue.wine, count = 5, speed = 14 },
	metal = { color = C.Hue.ink:Lerp(C.Hue.alarm, 0.5), count = 9, speed = 26 },
	wood = { color = C.Hue.inkSoft, count = 6, speed = 16 },
	parry = { color = C.Hue.ink, count = 14, speed = 34 },
}


---------------------------------------------------------------------------
-- BLOCK AND PARRY (Phase 4)
---------------------------------------------------------------------------
C.Block = {
	RaiseFrames = 6, -- (proposed) the guard is up this long after the block starts
	WalkSpeed = 8,
	Chip = 0.2, -- share of damage that gets through a block
	Arc = 0.2, -- a block covers attackers whose direction has at least this dot with your facing (~156 degrees)
	PushLight = { dist = 1.6, frames = 10 }, -- studs the blocker slides back (proposed)
	PushHeavy = { dist = 4.5, frames = 16 },
	StaminaPerPoise = 0.25, -- (proposed) resolve a blocked hit costs, per point of poise damage
	GuardBreakStun = 1.2,
	GuardBreakBonus = 1.5, -- damage multiplier on a guard-broken fighter
}

C.Parry = {
	ClipFrames = 36, -- (proposed; 30 in the brief) long enough that the slowest light still punishes a whiff at 150 ms
	Window = 10, -- (proposed Dec 31, was 8) active frames, from the first; weapons add ParryBonus (-2..+2). 0.17 s: Sekiro gives 0.20, and takes it back from who hammers the key, as the cooldown below does
	StringWindow = 8, StringFrames = 12, -- (proposed Dec 31) the window of a press within so many frames after a hit has let go: a parry between two quick blows is on the beat, not a key held down
	HeavyWindowMul = 0.7, -- (proposed) heavies, finishers and skills are parried in a tighter window
	HoldToBlockFrame = 18, -- (proposed) letting go of the key before this frame is a tapped parry: no guard, the full clip plays out (punishable). Held past the window, the guard stays up as a block
	CooldownFrames = 30, -- (proposed) 0.5 s after the clip before the next parry; a press in between only blocks
	Stagger = 0.6, -- seconds the parried attacker cannot act, at least: the riposte window
	RiposteSpare = 10, -- (proposed Dec 31) frames left over after the parrier's own first light blow: with every weapon one parry earns one sure blow
	PoiseDamage = 40, PoiseRefund = 20,
	Arc = 0.0, -- a parry covers the front half
	WhiffWalk = 6, -- (proposed) a tapped parry that met nothing: still open to a blow, but the feet are not nailed down
}

---------------------------------------------------------------------------
-- HIT REACTIONS (receiver)
---------------------------------------------------------------------------
C.React = {
	Flinch = 0.30, -- seconds a light hit stops you acting (hit-stun)
	Stagger = 0.55, -- a heavy hit: longer, with a stumble back
	StaggerPush = { dist = 2.4, frames = 14 },
	Knockdown = { fall = 0.45, lie = 0.55, getUp = 0.6 }, -- seconds (proposed)
	GetUpIFrames = 12, -- frames of invulnerability at the start of the get-up (proposed)
	StaggerImmunity = 1.0, -- (proposed) seconds after a get-up in which hits cannot flinch, stagger or knock you down
	ComboGuard = { hits = 6, window = 3.0, immunity = 0.8 }, -- (proposed) after this many stuns inside the window you get super armour
	Death = 1.3, -- seconds of the death clip before the body is left lying
	GroundedDamage = 0.5, -- (proposed) share of damage taken while knocked down; hits there cause no new reaction
	ArmorPoise = 1.0, -- share of a hit's poise damage that super armour soaks into the poise bar; at 0 poise the armour breaks
}

---------------------------------------------------------------------------
-- DASH (Phase 5). Build = the highest of Strength / Dexterity / Magic.
---------------------------------------------------------------------------
C.Dash = {
	WeaponTagOverridesBuild = false, -- (proposed) true: the held weapon's main scaling tag picks the dash instead
	DefaultBuild = "DEX",
	Cooldown = 1.5,
	Kinds = {
		-- STR shoulder charge: short and heavy. Few i-frames, super armour throughout, bumps small enemies.
		charge = { build = "STR", frames = 20, dist = 11, iframes = { 1, 4 }, armor = { 1, 20 }, cost = 20, recover = 8,
			bump = { radius = 4.5, push = 26, poise = 20, maxScale = 0.85 } },
		-- DEX roll (default), slide (from a sprint), backflip (backward input)
		roll = { build = "DEX", frames = 26, dist = 16, iframes = { 2, 15 }, cost = 20, recover = 6 },
		slide = { build = "DEX", frames = 30, dist = 19, iframes = { 2, 11 }, cost = 20, recover = 8, low = true },
		backflip = { build = "DEX", frames = 28, dist = 13, iframes = { 2, 17 }, cost = 20, recover = 6 },
		-- MAG blink-step: wind 5 frames with a trail at the start point, appear 9 studs on, settle.
		blink = { build = "MAG", frames = 18, dist = 9, iframes = { 4, 11 }, cost = 22, recover = 7, teleportAt = 6 },
	},
	-- distance travelled over the dash, as shares of time -> shares of distance (eased burst)
	Curve = { { 0, 0 }, { 0.12, 0.08 }, { 0.5, 0.72 }, { 0.8, 0.95 }, { 1, 1 } },
}

---------------------------------------------------------------------------
-- LOCOMOTION (Phase 1)
---------------------------------------------------------------------------
C.Loco = {
	-- gait bands by flat speed (studs/s): each is a full set of stride numbers,
	-- blended by speed. cadence = full cycles (right + left step) per second.
	-- The feet: duty = share of the cycle a foot stands, lift = height of the ankle in
	-- the swing, toe = heel raised at push-off, strike = toes raised at landing (degrees).
	-- The hips: sink and bob in studs (bob > 0 rises over the standing leg, < 0 drops
	-- into it), sway in studs over the standing foot, roll and twist in degrees.
	Gaits = {
		walk = { speed = 8, cadence = 1.95, duty = 0.56, lift = 0.24, toe = 36, strike = 16, sink = 0.13, bob = 0.06, sway = 0.12, roll = 4, twist = 8, lean = 3, arm = 26, elbow = 16 },
		jog = { speed = 14, cadence = 2.3, duty = 0.37, lift = 0.62, toe = 48, strike = 5, sink = 0.14, bob = -0.1, sway = 0.07, roll = 4, twist = 10, lean = 7, arm = 36, elbow = 60 },
		run = { speed = 19, cadence = 2.4, duty = 0.29, lift = 0.92, toe = 56, strike = 2, sink = 0.15, bob = -0.15, sway = 0.045, roll = 4, twist = 12, lean = 12, arm = 46, elbow = 70 },
		sprint = { speed = 26, cadence = 2.6, duty = 0.24, lift = 1.2, toe = 62, strike = -4, sink = 0.17, bob = -0.17, sway = 0.03, roll = 3.5, twist = 15, lean = 23, arm = 56, elbow = 76 },
	},
	MaxContact = 2.35, -- studs a planted foot may pass under the body: the legs reach no further
	FootFront = 0.45, -- share of that in front of the hips at landing
	Backpedal = { stride = 0.8, lean = -4, arm = 0.45 }, -- multipliers on the gait when moving backwards
	Strafe = { stride = 0.72, open = 38 }, -- sideways steps: shorter, with the hips opened this far toward the way you go
	Crouch = { stride = 0.9, side = 0.85, lift = 0.16, toe = 0.6, bob = 0.3, roll = 0.3, sway = 0.5, open = 72, wide = 0.12, round = 0.3, TurnRate = 14, Knee = 0.5, Ankle = 45 }, -- walking with the hips at knee height: multipliers on the gait; lift, wide (feet apart) and round (how far a foot swings out past the knee) in studs, open in degrees
	-- follow-through (Locomotion, carryOn): { the most speed a joint may gain in a second (degrees/s per s), its spring's rate, seconds it waits after a change }; Push: studs/s2 that count as one; Lively: how much more at a full run
	Follow = { Damp = 0.62, Most = 90, Lively = 2, Push = 90,
		R = { 7000, 26 }, W = { 3500, 20, 0.008 }, N = { 2500, 14, 0.042 }, RS = { 4000, 17, 0.025 }, LS = { 4000, 17, 0.025 }, RE = { 2600, 14, 0.042 }, LE = { 2600, 14, 0.042 }, RW = { 2600, 12, 0.05 }, LW = { 2600, 12, 0.05 } },
	-- momentum after a start, stop, turn or landing: spring rates of chest, arms, head; degrees of each per degree of lean it runs behind; Land: lean a landing counts as
	Late = { Rate = { 18, 17, 15 }, Damp = 0.5, Chest = 0.35, Arm = 1, Fore = 1.2, Head = 0.4, Armed = 0.55, Land = 14 },
	ArmBack = 22, -- degrees a run holds the elbows behind the ribs: the hands stay under the chest
	ArmLag = 0.4, -- radians the arms trail the legs, the forearms twice that
	Idle = { feet = { R = { 0.52, 0.08 }, L = { -0.5, -0.14 } }, sink = 0.05, sway = 0.15, every = { 7, 13 }, ring = { chest = 1.1, head = 0.9, arm = 1.6 } }, -- every = seconds between small idle gestures
	Ready = { bounce = 0.05, rate = 1.05 }, -- in guard: a light bounce on the knees
	Jump = { speed = 50, run = 9 }, -- studs/s a plain jump leaves and lands with; from this pace it is a leap off one leg
	LandHard = 64, LandWorst = 105, LandHardFrames = 26, -- fall speeds (studs/s) where a landing starts to hurt and hurts most: a plain jump (50) only bends the knees
	FeetRange = 70, -- studs from the camera within which feet look for slopes and steps and raise dust
	-- Feet that keep their spot in the world (Footwork)
	Feet = {
		GoSpeed = 1.2, StopSpeed = 4.5, Least = 7, -- studs/s: from here a stride begins; slowing below this the feet close to a stand; the slowest pace of the steps
		Settle = 5, -- how surely a foot is back on the stride's path when its swing ends
		Slack = 0.85, -- studs a standing foot may fall behind the stride before it slips along
		StepTime = 0.2, StepLift = 0.1, StepLiftFar = 0.16, -- a step on the spot: seconds, height, extra height of a wide one
		Off = 0.42, OffTurn = 0.7, OffBoth = 1.15, -- studs or radians off its place that make a foot step; from OffBoth on it does not wait for the other
		Apart = 0.26, -- studs each foot keeps to its own side while the body turns on the spot
		StepTurn = 3.6, -- radians one step on the spot turns at most: a half turn is one step of each foot
		Tidy = 0.12, TidyTurn = 0.2, TidyAfter = 0.22, -- smaller gaps are closed after this many seconds
		GroundUp = 1.05, GroundDown = 0.6, PitchMost = 32, -- how far feet follow steps (body studs) and slopes (degrees)
		Turn = 30, -- degrees a planted foot may point away from the hips
	},
	-- Where the weight goes. Springs: rate (radians/s), damp (1 = no overshoot), kick per stud/s of change
	Weight = {
		LeanRate = 13, LeanDamp = 0.55, LeanKick = 17, LeanMost = 21, LeanSide = 19, -- degrees toward the push
		Brace = 0.36, -- studs the hips drop into a hard push: a sharp turn, a stop, a start
		ShiftRate = 12, ShiftDamp = 0.55, ShiftKick = 0.24, ShiftMost = 0.32, -- studs the hips trail
		DipSoft = 45, DipRate = 16, DipDamp = 0.65, DipKick = 0.4, DipMoving = 0.2, DipMost = 100, DipDeep = 1.15, -- knees under a landing
		HipRate = 17, ChestRate = 25, AimRate = 45, TurnDamp = 0.8, HipMost = 1.75, TwistMost = 0.8, -- turning: head, chest, then hips
		JoltMost = 14, AirGrip = 0.12, -- a bigger change of speed in one frame is no push of the legs
		StairRate = 12, StairMost = 0.9,
	},
	Skid = { speed = 17, brake = 90 }, -- slowing this hard from this pace scrapes the ground
	Breath = { after = 3, calm = 7 }, -- seconds of sprinting until it is heard in the chest, seconds to calm down
	CarryRate = 22, -- how quickly a weapon goes to its carry and comes back to the guard (per second): as fast as the legs change
	TurnRate = 20, -- how quickly the stride swings round to a new direction (per second)
	MoveArms = 42, -- how closely the arms follow a finished dash or parkour move (per second)
	HeadStable = 0.6, -- share of the body's lean and twist the neck takes back out
	-- heavy armour: multipliers at full load; From, Full = the worn Armour (attribute GearArmor) where it begins to tell and tells most
	Load = { From = 20, Full = 40, cadence = 0.96, bob = 1.55, lean = 0.68, arm = 0.8, sway = 1.7, land = 1.45 },
	-- build flavour: subtle multipliers by the character's Build attribute
	Flavour = {
		STR = { cadence = 0.93, bob = 1.3, lean = 1.15, arm = 0.85, stance = 4, chest = -2 },
		DEX = { cadence = 1.07, bob = 0.8, lean = 1.0, arm = 1.1, stance = -1, chest = 0 },
		MAG = { cadence = 1.0, bob = 0.9, lean = 0.55, arm = 0.7, stance = 0, chest = 4 },
	},
}

---------------------------------------------------------------------------
-- ORIENTATION AUDIT (Phase 0)
---------------------------------------------------------------------------
C.Audit = {
	EdgeTolerance = 15, -- degrees the cutting edge may trail off the direction of travel
	FloorTolerance = 0.25, -- studs the point of a weapon may dip below the ground
	ThrustTolerance = 18, -- degrees the point may stray from the thrust path
	Scale = { -- weapon length as a share of character height (5.2 studs), per class
		dagger = { 0.2, 0.45 }, sword = { 0.5, 0.95 }, greatsword = { 0.95, 1.35 }, spear = { 1.2, 1.9 },
		axe = { 0.45, 0.9 }, greataxe = { 0.9, 1.4 }, staff = { 1.0, 1.6 }, mace = { 0.45, 0.85 }, dual = { 0.4, 0.8 },
	},
}

function C.sec(frames) return frames / C.FPS end
function C.frames(seconds) return math.floor(seconds * C.FPS + 0.5) end

return C
