--!strict
-- Purpose: the numbers LoreClient needs: dialogue buttons, nameplates, walk-past barks, idles, journal.
-- Dependencies: none. Copied to every player: nothing here (or in this folder) may tell a story secret.
-- Public API: returns the config table. LoreClient reads it; nothing writes it at run time.

local C = {}

C.Talk = {
	ContinueText = "Continue",
	LeaveText = "Leave",
}

C.Npc = {
	NameplateRange = 28, -- studs: name and role shown above the head within this distance
}

-- Walk-past barks (client) ----------------------------------------------------------------------------------------
C.Idle = {
	-- NPC idles reuse the movement layer (ReplicatedStorage.Locomotion: breathing, weight shifts, a wandering look)
	Range = 90, -- studs from the camera: no NPC is posed beyond this
	Max = 16, -- at most this many NPCs posed at once (the nearest)
	RefreshSeconds = 0.5, -- how often the nearest set is picked again (a throttled Heartbeat; no Scheduler exists)
}

-- Daily life of towns (LifeShow on the client, LifeService on the server)
C.Life = {
	Range = 130, -- studs from the camera: people in here move every frame and stand on the real ground
	FarRange = 420, -- up to here they move in coarse steps, beyond it not at all
	FarSeconds = 0.2,
	ServerRange = 450, -- the server moves a walking rig along only while a player is this close
	GroundSeconds = 0.2, -- how often a near walker looks for the ground under it
	ActFade = 2.2, -- per second: how fast one act turns into the next
	SeatHeight = 1.4, -- studs, for a spot that names no seat of its own
	ThighHalf = 0.5,
	LookRange = 12, LookDegrees = 50, -- they look at a player this close, turning the head this far
	HushRange = 18, HushEnd = 26, -- people marked Hush stop talking inside the first, and start again outside the second
	GreetSeconds = 2.4,
	StepAside = 2.6, StepAsideSpeed = 18, StepAsideRange = 26, StepAsideWidth = 5, -- faster than a running player: riders
}

C.Barks = {
	Range = 11, -- studs: the nearest NPC this close to the local player may speak
	CheckHz = 2, -- client check rate (a throttled Heartbeat; no Scheduler exists)
	ShowSeconds = 4.5,
	PerNpcGap = 40, -- seconds before the same NPC speaks to this player again
	GlobalGap = 9, -- seconds between any two barks on this client
	MaxLength = 70,
	DawnHours = { 5, 8 },
	DuskHours = { 18, 21 },
	NightFrom = 21, -- night runs from here past midnight to DawnHours[1]
}

-- Journal (client) ------------------------------------------------------------------------------------------------
C.Journal = {
	Letter = "O", -- by its printed letter (UI.keyIs; the owner types on AZERTY). J, K, L, M, P, B, I are taken
	GamepadKey = nil, -- every pad button is taken (ControlsData): pads open it from the pause menu (Menu, then Journal)
	Width = 560,
	Height = 600,
}

-- Quest gates (client): how a gate of the map swings open for the player who may pass
C.Gate = {
	SwingDegrees = 88,
	SwingSeconds = 1.1,
}

-- Foes that walk in from afar (client): they come out of the haze instead of popping into sight
C.WalkIn = {
	FadeSeconds = 1.8,
}

return C
