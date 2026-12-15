--!strict
-- Purpose: every number and name for pole swinging, the rope grappling hook and on-screen speed lines.
-- Dependencies: none.
-- Public: the table itself (Net, States, Pole, Grapple, SpeedLines). Read by TraverseService, PoleSwing, Grapple, SpeedLines.

local Data = {}

Data.Net = {
	Folder = "TraverseRemotes", -- State (client to server: name, part?, point?), Refuse (server to that client)
	MaxPerSecond = 10, -- state changes one player may send
	Phases = { idle = true, dash = true }, -- combat phases that allow swinging and reeling
	Attribute = "Traverse", -- on the character: swing, hang, pullup, reel or nil
	Point = "TraverseAt", -- on the character: where the hands or the hook hold (Vector3)
	Lean = "TraverseLean", -- on the character: swing angle in radians, a few times a second, for the pose
	LeanRate = 8, -- times a second the swing angle is sent
	Tag = "Traversing", -- CollectionService tag on characters that hold a pole or a rope
}

Data.States = { swing = true, hang = true, pullup = true, reel = true }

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
	StandUp = 3.1, -- the body's centre above the bar when standing on it
	Follow = 55, -- how hard the body is held to the swing (AlignPosition responsiveness)
	DropKey = Enum.KeyCode.C,
	DropPad = Enum.KeyCode.ButtonB,
	Server = { Slack = 9 }, -- studs the server allows between the body and the bar it claims
}

-- The hook is an item; holding one anywhere in the pack is enough.
Data.Grapple = {
	Item = "GrapplingHook",
	Key = Enum.KeyCode.B,
	Pad = Enum.KeyCode.DPadUp,
	PointTag = "GrapplePoint", -- parts the aim snaps to (rings, hooks, beams the map marks)
	NeverTag = "NoParkour", -- the hook does not bite here (same tag the parkour moves respect)
	Range = 75,
	MinRange = 7,
	AimSnap = 0.12, -- how far off the aim (1 - cosine) a marked point may be and still be taken
	Cooldown = 2.2, -- seconds from letting go to the next throw
	RopeSpeed = 170, -- studs a second the hook flies
	ReelSpeed = 30, -- studs a second the rope shortens
	ReelPull = 40, -- acceleration towards the hook while the rope is taut
	Tighten = 8, -- inward speed per stud the rope is stretched past its length
	MinLength = 4.5,
	Arrive = 6, -- closer than this to the hook lets go by itself
	ArriveHop = 16, -- lift when it does
	MaxTime = 5, -- seconds on one throw
	MaxSpeed = 50,
	ReleaseBoost = 1.05,
	ReleaseUp = 8,
	Steer = 16, -- sideways acceleration from the move keys while on the rope
	Rope = { Width = 0.14, Sag = 3.5, Segments = 10, Range = 160 }, -- other players' ropes are drawn within Range
	Server = { Slack = 10, SightGap = 3 }, -- extra studs allowed; how near the hook point a sight ray must end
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
