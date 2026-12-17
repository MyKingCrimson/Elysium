--!strict
-- Purpose: every number and name for pole swinging, the rope grappling hook and on-screen speed lines.
-- Dependencies: none.
-- Public: the table itself (Net, States, Pole, Grapple, SpeedLines). Read by TraverseService, PoleSwing, Grapple, SpeedLines.

local Data = {}

Data.Net = {
	Folder = "TraverseRemotes", -- State (client to server: name, part?, point?), Refuse (server to that client)
	MaxPerSecond = 10, -- state changes one player may send
	Phases = { idle = true, dash = true }, -- combat phases that allow swinging and reeling
	Attribute = "Traverse", -- on the character: swing, hang, perch, reel or nil. Locomotion poses the body from it
	Point = "TraverseAt", -- on the character: where the hands or the hook hold (Vector3)
	Lean = "TraverseLean", -- on the character: swing angle in radians, feet ahead of the hands is positive. Never sent: each client works it out from the body and the bar
	LeanRange = 120, -- other players' swing angles are worked out within this of the camera
	LeanStep = 0.02, -- and written only when they changed by this much
	Tag = "Traversing", -- CollectionService tag on characters that hold a pole or a rope
}

Data.States = { swing = true, hang = true, perch = true, reel = true }

-- Poles are parts tagged "SwingPole" that lie flat (bars set in walls, beams, branches).
Data.Pole = {
	Tag = "SwingPole",
	MaxTilt = 0.5, -- |axis.Y| above this is a post, not a bar
	Reach = 2.6, -- studs from the hands to the bar that still catch it
	HandsUp = 2.4, -- hands above the body's centre when reaching
	Arm = 3.3, -- bar to the body's centre while hanging
	Search = 14, -- poles looked for within this of the body, a few times a second
	SearchRate = 6,
	SameBarLock = 0.55, -- seconds before the bar you left can be caught again
	Gravity = 0.6, -- share of the world's gravity felt on the bar, so a swing keeps its speed through the arc
	Damp = 0.35, -- swing lost per second without pumping
	Pump = 7.5, -- angular push from holding forward (with the swing) or back (against it), at the bottom of the swing
	PumpFrom = 0.25, -- slower than this, forward pushes the way you face
	MaxSpin = 9, -- radians per second; a full turn over the bar would need about 15
	StartBoost = 1.1, -- share of your incoming speed that becomes swing
	HangSpin = 0.5, -- slower than this near the bottom counts as hanging still
	HangAngle = 0.22,
	ReleaseBoost = 1.45, -- share of the swing speed you leave with
	ReleaseUp = 10, -- extra lift on release
	MaxRelease = 50, -- no release leaves you faster
	PullTime = 0.55, -- seconds to climb onto the bar from a hang
	PullOut = 1.7, -- studs the body bows back from the bar on the way up, to clear it
	StandUp = 3.1, -- the body's centre above the bar when standing on it
	Follow = 55, -- how hard the body is held to the swing (AlignPosition responsiveness)
	Turn = 26, -- how quickly the body turns with the swing (AlignOrientation responsiveness)
	DropKey = Enum.KeyCode.C,
	DropPad = Enum.KeyCode.ButtonB,
	Server = { Slack = 9 }, -- studs the server allows between the body and the bar it claims
}

-- The hook is an item; holding one anywhere in the pack is enough.
-- Hold the key to swing on the line and let go to be thrown on; a quick tap zips straight to the point.
Data.Grapple = {
	Item = "GrapplingHook",
	Key = Enum.KeyCode.Y, -- B opens the inventory in the live place
	Pad = Enum.KeyCode.DPadUp,
	PointTag = "GrapplePoint", -- parts the aim snaps to (rings, hooks, beams the map marks)
	NeverTag = "NoParkour", -- the hook does not bite here (same tag the parkour moves respect)
	Range = 75,
	MinRange = 7,
	AimSnap = 0.12, -- how far off the aim (1 - cosine) a marked point may be and still be taken
	AimAbove = 4, -- a surface you look at is taken when it is at least this far above you; else one is found for you
	Cooldown = 0.4, -- seconds from letting go to the next throw: short, so swings chain
	TapTime = 0.18, -- a press shorter than this is a zip
	RopeFly = 0.12, -- the longest the line is seen flying out; the pull starts at once
	RopeSpeed = 170, -- studs a second the hook flies
	MinLength = 4.5,
	MaxTime = 5, -- seconds on one throw
	MaxSpeed = 52, -- the same cap the parkour moves keep
	Tighten = 8, -- inward speed per stud the rope is stretched past its length
	Steer = 16, -- sideways acceleration from the move keys while on the rope
	-- Trees (models tagged TreeTag, the tag the wind sway uses): their crowns are made for nothing to hit
	-- (CanQuery and CanCollide off), so a ray looking up into a wood found only sky. A tree near the aim
	-- is taken as a hold among its boughs: Height up its bounding box, at most AimCone (1 - cosine) off the
	-- aim, a bigger cone when nothing else is found. Inset: studs the point is pulled into the part so the
	-- server (which sees the tree at rest, not swaying) finds it inside.
	-- Folders: forest folders under workspace.ElysiumMap whose children are trees (models or lone parts) even untagged.
	Trees = { Tag = "WindTree", Folders = { "ForestPilot", "Forest", "Nature" }, Height = 0.72, AimCone = 0.06, WideCone = 0.22, MinHeight = 8, Inset = 0.6, MaxChecked = 400 },
	-- Finding a hold when you are not looking at one: rays ahead and up, the highest hold ahead wins.
	Find = { Range = 60, Pitch = { 60, 45, 30 }, Yaw = { 0, 22, -22 }, HeightWeight = 1, AheadWeight = 0.5 },
	Swing = {
		GroundClear = 3.5, -- the rope is cut short so the bottom of the arc clears the ground by this much
		Shorten = 3, -- studs a second the rope shortens while you hang on it
		Boost = 22, -- acceleration along the swing, so a swing gains speed instead of losing it
		BoostTo = 46, -- no boost above this speed
		ReleaseBoost = 1.08, -- share of the speed you are thrown on with
		ReleaseUp = 14, -- lift when you let go on the way up
		ReleaseKick = 6, -- extra forward speed when you let go
		GroundGrace = 0.3, -- seconds with feet on the ground before a swing lets go
		AutoRelease = 0.2, -- lets go by itself when the rope is this close to level on the way up (sine of its angle)
	},
	Zip = {
		ReelSpeed = 45, -- studs a second the rope shortens
		Pull = 60, -- acceleration towards the hook
		Arrive = 6, -- closer than this to the hook lets go by itself
		ArriveHop = 16, -- lift when it does
		ReleaseBoost = 1.05,
		ReleaseUp = 8,
	},
	Turn = 12, -- how quickly the body turns into the swing (AlignOrientation responsiveness): low is smooth
	Lean = 0, -- how far the body leans along the rope, 0 upright to 1 in line with it. 0 until seen in Studio: a humanoid keeps itself upright and may fight a lean; the pose carries it instead
	Rope = { Width = 0.14, Sag = 3.5, Segments = 10, Range = 160, Max = { 4, 8, 12, 16 } }, -- other players' ropes are drawn within Range, at most Max of them by quality level 0 to 3
	Server = { Slack = 10, SightGap = 3, Lead = 0.2 }, -- extra studs allowed; how near the hook point a sight ray must end; seconds of travel the body may be ahead of what the server sees
}

-- Streaks from the edge of the screen towards the middle while the local player moves fast.
Data.SpeedLines = {
	From = 30, -- flat or total speed where they begin
	Full = 48, -- and where they are strongest
	Count = { 6, 10, 16, 24 }, -- by quality level 0 to 3
	Redraw = 0.05, -- seconds between shuffles (20 a second, not every frame)
	Inner = 0.55, -- where a streak ends, as a share of the way from the middle to the screen edge
	Length = { 0.12, 0.34 }, -- as a share of half the screen's short side, slowest to fastest
	Thick = { 1, 2 }, -- pixels
	Alpha = 0.55, -- strongest opacity
	Fade = 0.18, -- seconds to fade in or out
	DisplayOrder = 3,
}

return Data
