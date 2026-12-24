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
	FetchRange = 200, -- the pictures of the tools somebody works with are fetched from here on (about 1 second)
	FarRange = 420, -- up to here they move in coarse steps, beyond it not at all
	FarSeconds = 0.2,
	ServerRange = 450, -- the server moves a walking rig along only while a player is this close
	GroundSeconds = 0.2, -- how often a near walker looks for the ground under it
	ActFade = 2.2, -- per second: how fast one act turns into the next
	SeatHeight = 1.4, -- studs, for a spot that names no seat of its own
	CalmSeconds = 1.6, -- a smile fades, and comes back, over so long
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
		dust = { Count = { 1, 3, 5, 8 }, Texture = "rbxasset://textures/particles/smoke_main.dds", Color = Color3.fromRGB(240, 216, 164),
			Size = 0.14, SizeEnd = 0.08, Clear = 0.05, Life = { 0.4, 0.7 }, Speed = { 1, 3 }, Spread = 60, Pull = Vector3.new(0, -14, 0), Light = 0 },
		steam = { Count = { 0, 1, 1, 1 }, Texture = "rbxasset://textures/particles/smoke_main.dds", Color = Color3.fromRGB(240, 238, 232),
			Size = 0.5, SizeEnd = 1.5, Clear = 0.6, Life = { 1.4, 2.2 }, Speed = { 1, 1.4 }, Spread = 8, Pull = Vector3.new(0.1, 0, 0.05), Light = 0 },
		soot = { Count = { 1, 2, 3, 5 }, Texture = "rbxasset://textures/particles/smoke_main.dds", Color = Color3.fromRGB(84, 78, 74),
			Size = 0.35, SizeEnd = 0.9, Clear = 0.45, Life = { 0.6, 1.1 }, Speed = { 0.8, 2 }, Spread = 50, Pull = Vector3.new(0, 0.6, 0), Light = 0 },
		suds = { Count = { 1, 3, 5, 8 }, Texture = "rbxasset://textures/particles/smoke_main.dds", Color = Color3.fromRGB(240, 244, 244),
			Size = 0.16, SizeEnd = 0.1, Clear = 0.1, Life = { 0.5, 1 }, Speed = { 0.6, 1.8 }, Spread = 70, Pull = Vector3.new(0, -5, 0), Light = 0 },
		splash = { Count = { 4, 9, 16, 24 }, Texture = "rbxasset://textures/particles/smoke_main.dds", Color = Color3.fromRGB(226, 240, 238),
			Size = 0.9, SizeEnd = 0.4, Clear = 0.25, Life = { 0.5, 1 }, Speed = { 8, 15 }, Spread = 50, Pull = Vector3.new(0, -32, 0), Light = 0 },
	},
	-- What moves because somebody works on it (LifeWork). The numbers of Peel, Trunk.Radius, Mark and Pot are the solver's own (tools/build_life_craft.py): change them there
	Work = {
		Range = 700, -- studs from the camera: the raft is seen from far
		PaleWood = Color3.fromRGB(222, 184, 128),
		Trunk = { Radius = 1.4, Free = 9.9, Pull = 2, Arrives = 5.6, Drifts = 9 }, -- seconds into the round it leaves the pole, studs/s2 down the skids, seconds before the round the next one comes, seconds it is seen in the river
		Peel = { Log = { 0, 1.2, -3.1 }, Radius = 1.3, Edge = -1.9, Reach = 1.1, Step = -1.1, Push = 1.6, Bench = 5.8, Angles = { 22, 41, 60 }, Turn = 120 },
		Raft = { Speed = 1.5, Rest = 9, Walk = 4, Bend = 9, Stand = { 6.9, 2, 11 } }, -- the raftsman's place: studs right of the raft's middle, up, back
		Mark = { Hit = 1.5, At = { -0.25, 3.45, -2.1 } },
		Saw = { Stroke = 0.85, Stops = 8.4, At = { 2.1, 4.25 } }, -- seconds, height of the cut, half the way between the two
		Pot = { 0.55, 1.9, -2.45 }, SteamSeconds = 0.55,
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
	RunOutGap = 240, -- seconds of silence once somebody has said every line they have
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
