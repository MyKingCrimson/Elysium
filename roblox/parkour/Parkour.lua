-- Elysium: Ringbearers — parkour movement (shared config and state)
-- ModuleScript in ReplicatedStorage, named "Parkour".
--
-- Momentum movement laid over sprinting: wall run, wall climb and kick-off, air
-- dash, slide and ledge vault. The moves are simulated on the player's own client
-- (ParkourClient); ParkourServer checks each state change and publishes it as the
-- character attribute "Parkour" so everyone else sees the right pose (Locomotion).
--
-- Every number is here. Speeds in studs per second, times in seconds.

local P = {}

P.Config = {
	-- shared gates
	MinSpeed = 20, -- flat speed needed to start a wall run or a slide (a sprint, not a walk)
	MaxSpeed = 52, -- no move may leave you faster than this
	WallCheck = 2.7, -- how close a wall must be, from the body's centre
	WallMaxTilt = 0.35, -- |normal.Y| above this is a slope, not a wall
	SameWallLock = 0.45, -- cannot re-grab the wall you just left for this long

	-- momentum: speed above your walking speed that a move left you with is kept
	-- on the ground while you keep running, and bleeds away
	Carry = { Max = 14, Decay = 5, StopBelow = 0.2 },

	WallRun = {
		Speed = 30, -- at least this fast along the wall
		Lift = 5, -- upward speed on grabbing the wall
		Gravity = 13, -- how fast that turns into a fall
		MaxTime = 1.5,
		MaxFall = -15, -- dropping faster than this lets go
		Along = 0.35, -- how much of your motion must be along the wall (dot)
		Stick = 6, -- fastest pull toward the wall (or off it) to stay StandOff away
		StandOff = 1.45, -- from the body's centre to the wall: MoveBank's feet are placed for it
		KickOut = 22, KickUp = 30, KickKeep = 0.9, -- jump off: away, up, share of speed kept
	},
	Climb = {
		Speed = 24, -- upward speed at the start of a run up the wall
		Time = 0.7, -- it fades to nothing over this long
		Facing = 0.72, -- how squarely you must face the wall (dot)
		KickOut = 30, KickUp = 34, -- jump off backwards
		Reach = 2.4,
		StandOff = 1.35, -- as in WallRun
	},
	-- [WallScale] after the run up a wall the hands stay on it: a climb that lasts, on every face too steep to walk
	Scale = {
		Up = 7, Down = 8, Side = 5.5, Close = 8, -- studs per second: up, down, along the wall, in to it or off it
		StandOff = 1.55, Reach = 2.6, -- from the body's centre to the wall; how far the hands feel for it
		Steepest = 0.64, -- |normal.Y| of a face that is climbed: from 50 degrees up to one that leans 40 degrees over you
		Facing = 0.5, Least = 3, -- how squarely you face it (dot); how much of the chest must find something to hold
		Edge = 3.4, Stand = 0.5, -- a top this far over the body's centre is pulled over, and it may slope this much (normal.Y)
		Depths = { 0.9, 1.5, 2.2, 3 }, Lean = 1.1, LeanMost = 1.9, Lips = { 1.2, 2, 3, 4 }, -- studs behind the edge where a foothold is felt for; out from under a lip
		Catch = 90, -- studs/s lost per second when the hands catch a fall
		Time = 0.34, Lunge = 0.4, -- seconds of the pull over the top; of a jump upward on the wall
		Winded = 6, -- studs/s down the wall when the breath is gone
		Mantle = { After = 0.12, Slow = 7 }, -- walking into a low edge for this long steps or climbs onto it, slower than this
		-- a body that is wedged: after this long, this little moved, it is eased to the nearest place it fits
		Shut = 1.35, Ease = { After = 0.6, Push = 1.2, Still = 0.3, Time = 0.22, Far = { 0, 1.5, 3, 4.5, 6 }, Up = { 0.5, 2, 4, 6.5, 9 }, Floor = 30, Most = 16 },
	},
	AirDash = {
		Charges = 1, -- per time in the air; a wall kick gives it back
		Speed = 38, Up = 16, PoseTime = 0.35,
		-- the dash never cuts a rise short: it keeps whichever is higher, your upward speed or Up,
		-- then holds you level (no falling) for Hold seconds, so it adds air time instead of ending it
		Hold = 0.3,
	},
	Slide = {
		Key = Enum.KeyCode.C, Pad = Enum.KeyCode.ButtonB,
		Boost = 5, Friction = 11, Slope = 55, -- speed gained on entry, lost per second, gained per second downhill
		MinTime = 0.35, MaxTime = 1.6, EndSpeed = 9,
		SlowSprint = 14, -- a sprint this fast still slides, when it is all the armour or the load allows
		Steer = 1.6, -- radians per second you can bend the slide
		JumpBoost = 4, -- a jump out of a slide keeps the speed and adds this
	},
	Vault = {
		Reach = 2.6, -- how far ahead an edge can be
		MinHeight = 1.4, GroundMax = 4.8, AirMax = 3.4, -- edge height above the feet (ground) or above the body's centre (air)
		Time = 0.26, Forward = 1.8, MinSpeed = 10, ExitKeep = 0.9, -- a mantle from the air: time, how far onto the top, share of speed kept
		-- from a sprint the edge height picks the vault: a step-over, a one-hand speed
		-- vault (needs SideSpeed), or a two-hand kong
		StepMin = 1.2, StepMax = 2.1, SideMax = 3.6, SideSpeed = 20,
		MaxDepth = 4, -- an obstacle no deeper than this is cleared; a deeper one is landed on
		Past = 1.3, -- how far beyond the far edge the body is let go
		Clear = { vaultstep = 2.2, vaultside = 2.0, vault = 1.9 }, -- the body's centre above the edge at the top of the arc (the legs tuck)
		MinTime = { vaultstep = 0.14, vaultside = 0.22, vault = 0.28 }, MaxTime = 0.5, -- the vault takes as long as the run across it would
		GroundKeep = 1, -- share of speed kept by a vault from a sprint
	},
	Roll = { Fall = 55, Time = 0.45, Keep = 0.85 }, -- landing this hard at speed rolls and keeps this share of the speed
	Camera = {
		Fov = 12, FovFrom = 22, FovTo = 48, -- extra field of view between these speeds
		Roll = 8, SlideRoll = 0, -- degrees of tilt on a wall
		Smooth = 9,
		-- the eye gives a little with the knees when you land: studs per stud/s of the fall, and at most
		Dip = 0.006, DipMost = 0.55, DipFrom = 30, DipRate = 13, DipDamp = 0.7,
	},
	Fx = { TrailFrom = 30, TrailTime = 0.16, Ring = true, RingSize = 9, RingTime = 0.28 },
	SlideBuffer = 0.25, -- a slide asked for in the air starts if you land within this long
	-- a jump pressed this long after running off an edge still counts, and one pressed this long before landing waits for it
	EdgeGrace = 0.12, JumpBuffer = 0.13,
	JumpGap = 0.12, -- two jump requests closer than this are one held press

	-- CollectionService tags the map can put on parts:
	--   NoParkour  never run, climb or vault on this part
	--   Climbable  a wall climb on this part does not run out (ladders, vines, rough rock)
	Tags = { Never = "NoParkour", Climbable = "Climbable" },

	-- server-side sanity: how often a state may change, and which combat phases allow it
	Server = { MaxPerSecond = 14, Phases = { idle = true, dash = true } },
}

P.States = { wallrunL = true, wallrunR = true, climb = true, scale = true, slide = true, vault = true, vaultstep = true, vaultside = true, airdash = true, kick = true, roll = true }

-- how long the one-shot poses last (the others last as long as the move)
P.PoseTime = { vault = P.Config.Vault.Time, airdash = P.Config.AirDash.PoseTime, kick = 0.43, roll = P.Config.Roll.Time }

-- The local player's own state, written by ParkourClient and read by CombatClient
-- so their own body never waits for the server (same module instance on a client).
-- Other client systems (pole swing, grapple, speed lines) work through this table:
--   Local.state, Local.since   the move showing now, and when it began
--   Local.speed                flat speed in studs per second, every frame
--   Local.busy                 true while a move owns the body's velocity
--   Local.launch(velocity, pose, seconds)   throw the body: ends any move, keeps the
--       momentum, refills the air dash; pose is a P.States name or nil
--   Local.hold(on, owner)      true: parkour starts no move (while another system
--       swings, reels or swims the body); false gives it back. Each owner lets go of
--       its own hold only
--   Local.dip(fall)            the camera gives a little, as after a fall at this speed
P.Local = { state = nil, since = 0, speed = 0, busy = false, launch = nil, hold = nil, dip = nil }

-- On a gamepad the slide button is also the dodge (B): it slides when you run on the ground
-- and dodges otherwise. ParkourClient and ControlsClient both ask this, so exactly one happens.
function P.padSlides(root, humanoid)
	if not (root and humanoid) or humanoid.FloorMaterial == Enum.Material.Air then return false end
	return P.fastEnough(root, humanoid)
end

-- Fast enough to slide: a run at MinSpeed, or the full sprint of somebody whom armour, a load
-- or short legs keep slower than that
function P.fastEnough(root, humanoid)
	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	if speed >= P.Config.MinSpeed then return true end
	local char = humanoid.Parent
	return char ~= nil and char:GetAttribute("Sprinting") == true and speed >= math.max(P.Config.Slide.SlowSprint, humanoid.WalkSpeed * 0.85)
end

return P
