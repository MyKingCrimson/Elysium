--!strict
-- Purpose: the six kobolds' rows for CreatureData.Kinds, full grown and small, and the numbers of how they look.
-- Dependencies: none.
-- Public: Kinds[kind], Order, Who[kind] = the kobold's name in KoboldRig, KoboldClips and KoboldReach, Glow; Small, and a row <kind>Small for each: the same one, smaller (size).
--
-- Every attack is one clip: about a second of warning, one stroke, then a weakness of its own (the claw sticks in the ground, the hammer is too heavy to
-- lift at once ...). A kobold may do nothing else until that is over: KoboldReach, free.
local KoboldData = {}

local function body(radius: number, above: number): { radius: number, below: number, above: number, back: number }
	return { radius = radius, below = 1.4, above = above, back = 0 }
end

local ROOT, FLOAT = Vector3.new(2, 1.8, 2.6), 0.7

KoboldData.Kinds = {
	KoboldClaw = {
		name = "Clawdragger", desc = "A kobold with one claw far too big for it. When it hooks down, the point sticks in the ground: that is your moment.",
		mind = "Hunter", body = "KoboldClaw",
		health = 110, speed = 10.5, stroll = 2.8, notice = 34, giveUp = 80,
		root = ROOT, float = FLOAT, turn = 5, wide = 6, remains = 4, hit = body(1.5, 2.4),
		attacks = { Strike = { kind = "heavy", wound = "claw", damage = 16, poise = 32, knockback = 10, reach = { 0, 4.8 }, rest = { 1, 2 } } },
		own = { Alert = 0.9, Engage = 8, Rouse = 0.5, Dash = { 4, 12 }, Pause = { 2, 7 }, Roam = 26 },
	},
	KoboldHorn = {
		name = "Hornbearer", desc = "It holds up its own horn with one hand. It rams, and the weight then swings it round with its back to you.",
		mind = "Hunter", body = "KoboldHorn",
		health = 130, speed = 9.5, stroll = 2.56, notice = 32, giveUp = 80,
		root = ROOT, float = FLOAT, turn = 4, wide = 6, remains = 4, hit = body(1.6, 2.2),
		attacks = { Strike = { kind = "heavy", wound = "pierce", damage = 14, poise = 40, knockback = 22, reach = { 0, 4.9 }, rest = { 1.2, 2.4 } } },
		own = { Alert = 1.1, Engage = 8, Rouse = 0.6, Dash = { 4, 10 }, Pause = { 3, 8 }, Roam = 24 },
	},
	KoboldScale = {
		name = "Shieldhider", desc = "It peeps over a shield as big as itself. The hammer comes over the rim, and is too heavy to lift again at once.",
		mind = "Hunter", body = "KoboldScale",
		health = 170, speed = 8.5, stroll = 2.4, notice = 30, giveUp = 70,
		root = ROOT, float = FLOAT, turn = 4, wide = 6, remains = 4, hit = body(1.6, 2.2),
		attacks = { Strike = { kind = "heavy", damage = 15, poise = 38, knockback = 8, reach = { 0, 3.9 }, rest = { 1.4, 2.6 } } },
		own = { Alert = 1.2, Engage = 7, Rouse = 0.7, Dash = { 3, 9 }, Pause = { 3, 8 }, Roam = 20 },
	},
	KoboldTail = {
		name = "Lampbearer", desc = "It carries a lamp on the end of its tail and is very proud of it. One long stab, and then it totters.",
		mind = "Hunter", body = "KoboldTail",
		health = 85, speed = 12, stroll = 3.2, notice = 40, giveUp = 95,
		root = ROOT, float = FLOAT, turn = 6, wide = 6, remains = 4, hit = body(1.5, 2),
		attacks = { Strike = { kind = "light", wound = "pierce", damage = 11, poise = 18, reach = { 0, 4.7 }, rest = { 0.7, 1.6 } } },
		own = { Alert = 0.8, Engage = 8, Rouse = 0.4, Dash = { 5, 14 }, Pause = { 1.5, 6 }, Roam = 32 },
	},
	KoboldElder = {
		name = "Kobold Elder", desc = "The one who knows enough. It leans on its staff and nods off; the hook of the staff is wide awake.",
		mind = "Hunter", body = "KoboldElder",
		health = 120, speed = 8.2, stroll = 2, notice = 26, giveUp = 60,
		root = ROOT, float = FLOAT, turn = 4, wide = 6, remains = 4, hit = body(1.5, 2),
		attacks = { Strike = { kind = "light", damage = 13, poise = 26, reach = { 0, 4.6 }, rest = { 1, 2.2 } } },
		own = { Alert = 1.4, Engage = 7, Rouse = 0.8, Dash = { 3, 8 }, Pause = { 5, 12 }, Roam = 16 },
	},
	KoboldYoung = {
		name = "Young Kobold", desc = "New to all of it: its hands, its tail, you. It leaps with its mouth open and lands on its nose.",
		mind = "Hunter", body = "KoboldYoung",
		health = 40, speed = 8, stroll = 2.24, notice = 24, giveUp = 50,
		root = Vector3.new(1.5, 1.4, 1.8), float = 0.4, turn = 7, wide = 4, remains = 4, hit = { radius = 1.2, below = 1, above = 2.2, back = 0 },
		attacks = { Strike = { kind = "light", wound = "bite", damage = 6, poise = 10, reach = { 0, 4 }, rest = { 1, 2.4 } } },
		own = { Alert = 0.7, Engage = 6.5, Rouse = 0.3, Dash = { 3, 10 }, Pause = { 1, 5 }, Roam = 20 },
	},
} :: { [string]: any }

KoboldData.Order = { "KoboldClaw", "KoboldHorn", "KoboldScale", "KoboldTail", "KoboldElder", "KoboldYoung" }
KoboldData.Who = { KoboldClaw = "Claw", KoboldHorn = "Horn", KoboldScale = "Scale", KoboldTail = "Tail", KoboldElder = "Elder", KoboldYoung = "Young" }

-- what shines: where the piece it was broke off, and the lamp
KoboldData.Coal = Color3.fromRGB(34, 32, 34) -- what it strikes off the rock at home
KoboldData.Heavy = { Claw = { side = "R", tip = Vector3.new(1.09, 0.67, -3) } } -- the arm that outweighs the other, and the end of its claw
KoboldData.Glow = { Crack = Color3.fromRGB(236, 142, 60), Lamp = Color3.fromRGB(255, 178, 84) }

-- The small ones, for narrow places where people work: two thirds as large, quicker on their feet, weaker alone. They come in pairs and groups. PROPOSED numbers.
local SMALL = {
	Size = 0.65, Young = 0.72, Tiny = 0.58, -- times as large; Tiny: the youngest, a young one that only just fell off
	TinyTint = Color3.fromRGB(190, 214, 188), -- and paler, greener
	Health = 0.55, Damage = 0.6, Poise = 0.6, Knockback = 0.5, Speed = 0.9,
	Top = 3.1, -- a blade swung over the ground at hip height still finds them: studs from the ground to where a blow can meet them
	MidFrom = 22, FarFrom = 52, -- studs from which on they wear the lighter meshes
}
KoboldData.Small = SMALL

local function smaller(kind: string, k: number, called: string): any
	local row = table.clone(KoboldData.Kinds[kind])
	local function rounded(n: number): number return math.floor(n + 0.5) end
	row.size, row.template, row.body, row.name = k, row.body, row.body .. "Small", called
	row.health = rounded(row.health * SMALL.Health)
	row.speed, row.stroll = row.speed * SMALL.Speed, row.stroll * SMALL.Speed
	row.root, row.float, row.wide = row.root * k, row.float * k, row.wide * k
	local middle = row.float + row.root.Y / 2
	row.hit = { radius = row.hit.radius * k, below = middle - 0.1, above = math.max(row.hit.above * k, SMALL.Top - middle), back = 0 }
	local strike = table.clone(row.attacks.Strike)
	strike.damage, strike.poise = rounded(strike.damage * SMALL.Damage), rounded(strike.poise * SMALL.Poise)
	strike.knockback = strike.knockback and rounded(strike.knockback * SMALL.Knockback)
	strike.reach = { 0, strike.reach[2] * k }
	row.attacks = { Strike = strike }
	row.own = table.clone(row.own)
	row.own.Engage *= k
	return row
end

for _, kind in table.clone(KoboldData.Order) do
	KoboldData.Kinds[kind].tribe = "Kobold" -- they do not wound one another
	local small = kind .. "Small"
	KoboldData.Kinds[small] = if kind == "KoboldYoung" then smaller(kind, SMALL.Young, "Tiny Kobold") else smaller(kind, SMALL.Size, "Little " .. KoboldData.Kinds[kind].name)
	KoboldData.Who[small] = KoboldData.Who[kind]
	table.insert(KoboldData.Order, small)
end
local tiny = smaller("KoboldYoung", SMALL.Tiny, "Kobold Hatchling")
tiny.body, tiny.tint = "KoboldYoungTiny", SMALL.TinyTint
KoboldData.Kinds.KoboldYoungTiny, KoboldData.Who.KoboldYoungTiny = tiny, KoboldData.Who.KoboldYoung
table.insert(KoboldData.Order, "KoboldYoungTiny")

return KoboldData
