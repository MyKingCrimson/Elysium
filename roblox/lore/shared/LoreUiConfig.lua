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
	LowRange = 180, -- but one that sits or kneels keeps its pose this far, or it would stand in its bench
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
	NodSeconds = 0.9, NodDegrees = 15, -- a nod in passing: the head dips once
	NodRange = 9, NodAgain = 25, -- studs between two who pass, and seconds before the same one nods again
	NodTurn = 1.7, -- seconds the head stays turned to the one they nodded at
	LookUpSeconds = 3.2, LookUpAgain = 14, -- bent over their work they look up when a player comes near, then carry on
	StoryTags = { "HearthholmBedroll", "HearthholmPyreFire" }, -- things of the map that go when this player's story says so (NpcWorld scenery)
	FreedTag = "HearthholmBedroll", -- once this one is gone, the people of the keep are home and their chimneys smoke
	BurstRange = 70, -- studs from the camera for sparks and straw
	HaulRange = 230, -- studs from the camera for a net on its rope (LifeData haul); inside Range it moves every frame
	HaulStroke = 0.28, HaulTrack = 5, HaulFish = { 0, 2, 3, 4 }, -- studs the net gives and comes with every pull; pieces of wet track; fish that leap, by quality level
	ShopHours = { 6, 19.5 }, KeeperHours = { 6.3, 19.8 }, ShutterSeconds = 5, -- shutters of a street (LifeFx.shutters): the sun opens them all
	Bursts = { -- Count and Rate go by quality level 0 to 3
		sparks = { Count = { 2, 5, 9, 14 }, Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = Color3.fromRGB(255, 226, 150), ColorEnd = Color3.fromRGB(255, 120, 40),
			Size = 0.16, SizeEnd = 0.02, Clear = 0, Life = { 0.25, 0.6 }, Speed = { 7, 14 }, Spread = 65, Pull = Vector3.new(0, -38, 0), Light = 1 },
		straw = { Count = { 1, 2, 4, 6 }, Texture = "rbxasset://textures/particles/smoke_main.dds", Color = Color3.fromRGB(214, 190, 116),
			Size = 0.22, SizeEnd = 0.12, Clear = 0.1, Life = { 0.4, 0.8 }, Speed = { 3, 6 }, Spread = 45, Pull = Vector3.new(0, -16, 0), Light = 0 },
	},
	SmokeRange = 380, SmokeSeconds = 1.5, SmokeMax = { 3, 5, 8, 10 },
	Smoke = { Rate = { 1, 1.5, 2.2, 3 }, Texture = "rbxasset://textures/particles/smoke_main.dds", Color = Color3.fromRGB(226, 224, 220),
		Size = 1.2, SizeEnd = 5.5, Clear = 0.62, Life = { 5, 8 }, Speed = { 2.4, 3.6 }, Spread = 7, Pull = Vector3.new(0.35, 0.1, 0.2), Light = 0 },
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
