--!strict
-- Purpose: every number of crouching, sitting, crawling, fear, blinding, stamina for moving, and falls.
-- Dependencies: none.
-- Public API: Stance, Fear, Blind, Stamina, Fall, fallHurt(studs), drop(height, fastest, gravity); Tune (what F2 may change while the game runs), value(id), Changed(id, fn), tune(id, number?) on the server. To keep a number found in play, write it here.

local B = {}

B.Stance = {
	Key = "C", Pad = "DPadLeft", -- by place on the keyboard; on a pad together with the left trigger
	Hold = 0.3, -- seconds the key is held for sitting
	Every = 0.25, -- seconds between two changes
	Crouch = { speed = 0.5, notice = 0.7, sink = 0.72, camera = 1.1, step = 20, rate = 18 }, -- rate: how fast the drawn crouch follows, 1/s; share of the walk; share of the distance from which creatures notice you; studs the hips and the camera go down; studs at which steps are heard
	Plate = { from = 3, notice = 0.85, step = 45 }, -- so many pieces of plate make a crouched body louder (not with Quiet Plate)
	Lie = { studs = 15, notice = 0.3, sink = 1.5, camera = 2 }, -- Lie Low: studs from which others see you; share for creatures and animals
	Grass = { hue = { 48, 170 }, dull = 0.12, dark = 0.16, reach = 7 }, -- ground that carries grass, by its colour, as GrassSystem reads it
	Sit = { sink = 1.58, camera = 1.9, health = 1, still = 1.5 }, -- health a second outside a fight; studs a second under which somebody counts as still
	Crawl = { speed = 4, sooner = 5 }, -- studs a second; seconds sooner back on your feet
	Warm = { studs = 10, more = 0.25 },
	ShortRest = 2, -- times the health and the stamina
	SameWind = 0.5,
	Braced = { studs = 5.5, speed = 12, toward = 0.6, push = 3, wait = 15, boar = "Boar" }, -- speed: how fast they must come; toward: how straight (dot)
	Ease = 0.18, -- seconds from standing to crouched
}

-- A creature that frightens does it once when it first sees you: a warning, then the fear. A raised guard at that moment keeps it out.
B.Fear = {
	Who = { -- the creature's id: studs from which it frightens, seconds the fear lasts
		Keeper = { studs = 45, time = 1.4 }, Stooper = { studs = 40, time = 1.2 }, ElderMind = { studs = 70, time = 1.8 },
		MoonmarkedWolf = { studs = 50, time = 1.4 },
	} :: { [string]: { studs: number, time: number } },
	Warn = 1, -- seconds between the warning and the fear
	Again = 90, -- seconds before the same creature can frighten the same person
	Look = 0.5, -- seconds between two looks around
	Dark = 1.25, -- times as long in the dark without a light
	Run = 1.12, Slow = 0.2, -- speed while you run from it; slower instead with No Name for It
	Company = { studs = 20, less = 0.25 }, -- Steady Company
	StareBack = { slow = 0.2, time = 3 },
}

-- A fully charged spell of these schools dazzles or darkens the sight of whoever it hits
B.Blind = {
	Bright = { Storm = true, Holy = true } :: { [string]: boolean },
	Dark = { Ash = true, Death = true } :: { [string]: boolean },
	Time = 1, NightEyes = 2, -- seconds; times as long for who sees in the dark
	Cover = 0.72, -- how much of the picture goes at the worst: shapes stay visible
	In = 0.15, -- seconds until then, so nothing flickers
	Eyes = { brightness = 0.1, contrast = -0.08, ease = 1.5 }, -- Night Eyes: what the dark looks like
	Night = { 18.5, 6 },
}

B.Stamina = {
	Run = 2, RunInFight = 4, -- a second
	Spare = 20, Again = 35, -- running never takes the last ones; it starts again from here
	Climb = { climb = 5, wallrun = 5 } :: { [string]: number }, -- once for each
	Scale = 3, ScaleMoves = 1, Hang = 2, -- a second while you move on the wall at so many studs a second; what comes back a second while you hang still
	ArrowHabit = { cost = 5, front = 0.3 }, -- stamina for each; front: how straight it must come (dot)
	LongRoad = 0.5, ClimbersArms = 0.7,
	Runner = { time = 4, wait = 40, away = 0.5 }, -- away: how straight from the fight (dot)
	Road = 20, -- studs
}

B.Fall = {
	Free = 30, Each = 1, -- studs that cost nothing; health for each stud after that
	Roll = 0.5, -- share that is left after rolling
	TuckAndRoll = 60, -- studs without any damage when you roll
	Falling = 20, Landed = 5, -- studs a second downward: faster is falling, slower again is landed
	Wait = 0.15, -- seconds the server waits for the roll
	Trust = 1.15, -- the speed of the landing may not say more than this share of the height
}

-- Ten cards about weight, cover and care (FootworkCards; Loyal Horse in MountServer)
B.Footwork = {
	AttackMove = 0.4, -- AnimConfig.Input.AttackMove: what Wind-Up gives back
	Weight = 10, -- stamina
	Dust = { studs = 5, time = 1, wait = 15 },
	Flinch = { studs = 10, more = 0.2 },
	Half = { less = 0.2, poise = 0.25 },
	Gate = 0.4,
	Slip = { studs = 30, after = 0.45, wide = 2, stamina = 10, wait = 4 }, -- seconds after the start of the dodge; how near a fighter must stand to the line of sight
	Gone = { time = 1.5, wait = 30 },
	Needle = { studs = 8, share = 0.5 },
	Horse = { less = 0.25, rest = 0.5 },
}

-- Whole pieces that can be taken out (1: in the game, 0: not). F2, tab Fighter, "Pieces to switch off"
B.On = { fallen = 1, weakness = 1, lamp = 1, cook = 1 }

-- The small lamp everybody carries at the belt: seen by others, and it keeps the dark out of fear
B.Lamp = {
	Key = "L", Pad = "DPadDown", -- on a pad together with the left trigger; in the mines without it (MineConfig)
	Every = 0.4,
	range = 22, power = 0.9, colour = { 255, 190, 120 }, -- as the lamp of the mines
	notice = 1.3, -- creatures and animals notice you from so many times as far
	longer = 1.4, -- Longer Light, underground
	Night = { 18.25, 6.25 }, -- outside these hours the key does nothing in the open
}

-- The fallen of your own group
B.Rescue = {
	Reach = 7, -- studs
	Raise = { time = 4, health = 0.3, trust = 0.85 }, -- seconds the key is held; share of the health they get up with; share of the time the server must have seen
	Carry = { hold = 0.4, speed = 0.55, ahead = 2.5, at = { 0.2, 1.75, 0.25 } }, -- share of the walk; studs: where over the shoulders, face down
	Meadow = { studs = 12, time = 10, faster = 0.5, flowers = 12 }, -- Where They Fell
}

function B.fallHurt(studs: number): number return math.max(0, studs - B.Fall.Free) * B.Fall.Each end
-- the drop that counts: by height, and never more than a fall of that speed can have been (a lift or a rope is no fall)
function B.drop(height: number, fastest: number, gravity: number): number
	return math.max(0, math.min(height, fastest * fastest / (2 * gravity) * B.Fall.Trust))
end

-- F2, tab Fighter, "Body numbers": changed there they hold until the server stops. Attributes of this script carry them to the menu
type Number = { switch: boolean?, id: string, name: string, note: string, path: { string }, least: number, most: number, step: number }
B.Tune = {
	{ switch = true, id = "FallenOn", name = "Raising and carrying", note = "YOUR GROUP'S FALLEN", path = { "On", "fallen" }, least = 0, most = 1, step = 1 },
	{ switch = true, id = "WeaknessOn", name = "Creature weaknesses", note = "15% MORE OR LESS DAMAGE", path = { "On", "weakness" }, least = 0, most = 1, step = 1 },
	{ switch = true, id = "LampOn", name = "Lamp at the belt", note = "THE KEY L, AT NIGHT AND IN MINES", path = { "On", "lamp" }, least = 0, most = 1, step = 1 },
	{ switch = true, id = "CookOn", name = "Cooking", note = "THE POT AT THE CAMPFIRE, AND EATING", path = { "On", "cook" }, least = 0, most = 1, step = 1 },
	{ id = "Run", name = "Running", note = "STAMINA A SECOND, OUTSIDE A FIGHT", path = { "Stamina", "Run" }, least = 0, most = 20, step = 0.5 },
	{ id = "RunInFight", name = "Running in a fight", note = "STAMINA A SECOND", path = { "Stamina", "RunInFight" }, least = 0, most = 20, step = 0.5 },
	{ id = "Spare", name = "Kept from running", note = "STAMINA THAT RUNNING NEVER TAKES", path = { "Stamina", "Spare" }, least = 0, most = 60, step = 5 },
	{ id = "Climb", name = "Climbing up a wall", note = "STAMINA, ONCE", path = { "Stamina", "Climb", "climb" }, least = 0, most = 40, step = 1 },
	{ id = "WallRun", name = "Running along a wall", note = "STAMINA, ONCE", path = { "Stamina", "Climb", "wallrun" }, least = 0, most = 40, step = 1 },
	{ id = "Scale", name = "Slow climbing", note = "STAMINA A SECOND WHILE YOU MOVE", path = { "Stamina", "Scale" }, least = 0, most = 20, step = 0.5 },
	{ id = "Hang", name = "Breath while hanging on a wall", note = "STAMINA A SECOND THAT COMES BACK", path = { "Stamina", "Hang" }, least = 0, most = 10, step = 0.5 },
	{ id = "FallFree", name = "Free fall height", note = "STUDS THAT DO NO HARM", path = { "Fall", "Free" }, least = 5, most = 200, step = 5 },
	{ id = "FallEach", name = "Fall damage", note = "HEALTH FOR EACH STUD AFTER THAT", path = { "Fall", "Each" }, least = 0, most = 5, step = 0.1 },
	{ id = "FallRoll", name = "Fall damage after a roll", note = "SHARE THAT IS LEFT, 0 TO 1", path = { "Fall", "Roll" }, least = 0, most = 1, step = 0.1 },
	{ id = "CrouchSpeed", name = "Crouched walk", note = "SHARE OF THE WALK, 0.1 TO 1", path = { "Stance", "Crouch", "speed" }, least = 0.1, most = 1, step = 0.05 },
	{ id = "CrouchNotice", name = "Noticed while crouched", note = "SHARE OF THE DISTANCE, 0.1 TO 1", path = { "Stance", "Crouch", "notice" }, least = 0.1, most = 1, step = 0.05 },
	{ id = "PlateNotice", name = "Crouched in heavy armour", note = "SHARE OF THE DISTANCE, 0.1 TO 1", path = { "Stance", "Plate", "notice" }, least = 0.1, most = 1, step = 0.05 },
	{ id = "LieSeen", name = "Seen while lying low", note = "STUDS", path = { "Stance", "Lie", "studs" }, least = 3, most = 60, step = 1 },
	{ id = "SitHealth", name = "Healing while you sit", note = "HEALTH A SECOND, OUTSIDE A FIGHT", path = { "Stance", "Sit", "health" }, least = 0, most = 20, step = 0.5 },
	{ id = "CrawlSpeed", name = "Crawling", note = "STUDS A SECOND", path = { "Stance", "Crawl", "speed" }, least = 1, most = 12, step = 0.5 },
	{ id = "LampNotice", name = "Noticed with a lit lamp", note = "SHARE OF THE DISTANCE, 1 TO 3", path = { "Lamp", "notice" }, least = 1, most = 3, step = 0.1 },
	{ id = "RaiseTime", name = "Raising the fallen", note = "SECONDS THE KEY IS HELD", path = { "Rescue", "Raise", "time" }, least = 0.5, most = 15, step = 0.5 },
	{ id = "RaiseHealth", name = "Health when raised", note = "SHARE OF THE HEALTH, 0.05 TO 1", path = { "Rescue", "Raise", "health" }, least = 0.05, most = 1, step = 0.05 },
	{ id = "FrightSpeed", name = "Running from a fright", note = "TIMES YOUR USUAL SPEED", path = { "Fear", "Run" }, least = 0.5, most = 1.6, step = 0.02 },
	{ id = "CarrySpeed", name = "Walking with somebody on your back", note = "SHARE OF THE WALK, 0.1 TO 1", path = { "Rescue", "Carry", "speed" }, least = 0.1, most = 1, step = 0.05 },
	{ id = "FearWarn", name = "Warning before fear", note = "SECONDS TO RAISE YOUR GUARD", path = { "Fear", "Warn" }, least = 0.3, most = 4, step = 0.1 },
	{ id = "FearAgain", name = "Time between fears", note = "SECONDS, FOR THE SAME CREATURE", path = { "Fear", "Again" }, least = 5, most = 600, step = 5 },
	{ id = "BlindTime", name = "Dazzled or darkened", note = "SECONDS", path = { "Blind", "Time" }, least = 0, most = 5, step = 0.1 },
} :: { Number }
local byId: { [string]: { row: Number, built: number } } = {}
local function home(row: Number): any
	local at = B :: any
	for i = 1, #row.path - 1 do at = at[row.path[i]] end
	return at
end
for _, row in ipairs(B.Tune) do byId[row.id] = { row = row, built = home(row)[row.path[#row.path]] } end

function B.value(id: string): number
	return script:GetAttribute(id) or byId[id].built
end
function B.Changed(id: string, fn: () -> ()): RBXScriptConnection return script:GetAttributeChangedSignal(id):Connect(fn) end
-- n: the new number, or nil for the one the game was built with
function B.tune(id: any, n: any): (boolean, string)
	local e = byId[id]
	if not e then return false, "No such number." end
	local v = tonumber(n)
	if v and v ~= v then return false, "That is no number." end
	local new = v and math.clamp(v, e.row.least, e.row.most) or e.built
	home(e.row)[e.row.path[#e.row.path]] = new
	script:SetAttribute(id, if new ~= e.built then new else nil)
	return true, ("%s: %g%s"):format(e.row.name, new, new ~= e.built and (", built with %g"):format(e.built) or "")
end

return B
