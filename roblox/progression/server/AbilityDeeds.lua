--!nocheck
-- Purpose: what every ability does, one line of data or a short function each. Its damage, poise, cost, cooldown, wind-up and answer stay in AbilityDeck.
-- Dependencies: AbilityService hands itself over as A. An ability missing here can be learned, but not used yet (tests keep ProgressionConfig.Castable the same as this list).
-- Public API: returns function(A) -> { ById = { [id] = deed } }. Deed: s (shape: bolt cone around line spot), r (reach), w (radius or width), dot (half angle as a dot),
--   n + gap (blows of one ability), all (each is parried by itself), damage (instead of the deck's), react (none flinch stagger down), push, hold (seconds), lunge, leap, grab, low (a jump avoids it),
--   one (only the nearest), hit(c, g, i), act(c), each(c, i), full (what a full charge changes), needs (nothing is spent without a target), now (no sign of the caster's own), after(c), pick, stay, body (which swing the body shows).

return function(A)
	local D = {}
	local UP = Vector3.new(0, 1, 0)
	local flat = A.flat
	local function away(c, g) local d = flat(g.root.Position - c.f.root.Position) return d.Magnitude > 0.1 and d.Unit or c.dir end
	local function hurt(c, g, n) A.FX.hurt(g, n * c.power, c.f, { Tag = c.def.magic and { MAG = 100 } or nil, Ability = c.id }) end
	-- a second blow of its own with its own sign, after `wait`
	local function second(c, g, wait, o)
		A.show(g.root.Position, "Sign", { char = c.f.char, target = g.char, id = c.id, answer = o.answer or c.def.answer, time = wait, shape = "bolt" })
		A.later(wait, function() if A.alive(g) and A.alive(c.f) then A.blow(c, g, o) end end)
	end
	-- a strike at a place, after `wait`. o: damage, poise, answer, react, on
	local function strikeAt(c, at, radius, wait, o)
		A.show(at, "Sign", { char = c.f.char, id = c.id, answer = o.answer or c.def.answer, time = wait, shape = "spot", at = at, r = radius })
		A.later(wait, function()
			A.show(at, "Land", { char = c.f.char, id = c.id, shape = "spot", at = at, r = radius })
			for _, g in ipairs(A.near(c.f, at, radius)) do A.blow(c, g, o) end
		end)
	end
	local LIGHT_BLOWS = { light = true, sprint = true, spell = true }

	----------------------------------------------------------------- FIRE
	D.EmberBolt = { s = "bolt", r = 60, thrown = true, hit = function(c, g) if c.full then A.burn(c, g, 6, 3) end end }
	D.TongueOfFire = { s = "cone", r = 12, dot = 0.8, n = 3, gap = 0.18, full = { r = 20 } }
	D.BurntPath = { act = function(c)
		local at, dir = c.f.root.Position, c.dir
		A.dash(c.f, dir, 14)
		for i = 0, 3 do
			A.zone(c, { at = at + dir * (i * 4 + 1), radius = 2.5, time = c.full and 4 or 2, every = 1, wait = 0.25, each = function(g)
				if (g.pathBurn or 0) <= A.now() then
					g.pathBurn = A.now() + 0.95
					hurt(c, g, 3)
				end
			end })
		end
	end }
	D.HotEdge = { act = function(c) A.next(c, 12, { count = c.full and 5 or 3, fn = function(_, g) A.burn(c, g, 3, 3) end }) end }
	D.ItFollowsYou = { now = true, pick = true, r = 40, dot = -1, act = function(c)
		for i = 1, c.full and 2 or 1 do
			local z
			z = A.zone(c, { at = c.f.root.Position + c.dir * 3 + (i == 2 and Vector3.new(c.dir.Z, 0, -c.dir.X) * 4 or Vector3.zero), radius = 1.5, time = 5, every = 0.1, each = function(g)
				z.gone = true
				strikeAt(c, g.root.Position, 3, 0.4, { damage = c.full and 10 or c.def.damage, poise = c.def.poise, on = function(x) A.burn(c, x, 2, 2) end })
			end })
			A.mod(c.f, "Crawl" .. i, 5, { every = 0.1, stays = true, fn = function() -- it crawls 11 studs a second
				if z.gone then return end
				local g = A.aimed(c.f, c.dir, 40, -1)
				local off = g and flat(g.root.Position - z.at)
				if off and off.Magnitude > 0.5 then
					z.at += off.Unit * math.min(off.Magnitude, 1.1)
					A.show(z.at, "Crawl", { id = c.id, at = z.at, n = i, char = c.f.char })
				end
			end })
		end
	end }
	D.Backdraft = { s = "around", r = 10, start = function(c) for _, g in ipairs(A.near(c.f, c.f.root.Position, 10)) do A.pull(c, g, c.full and 9 or 5) end end }
	D.SwallowFire = { act = function(c)
		local n = 0
		A.FX.each(function(g)
			if (g.root.Position - c.f.root.Position).Magnitude <= 12 and g.char:GetAttribute("Burning") then
				n += 1
				A.douse(g)
			end
		end)
		n = math.min(5, n + A.eatZones(c.f.root.Position, 12, "Fire"))
		A.gain(c.f, "mana", n * 5)
		if c.full then A.heal(c, c.f, n * 2) end
	end }
	D.Kiln = { s = "spot", r = 40, w = 8, act = function(c)
		local at = c.at
		A.zone(c, { at = at, radius = 9.5, time = 4, every = 0.1, answer = "N", each = function(g, z)
			local edge = z.edge or 8
			if c.full then
				edge = math.max(4, 8 - (A.now() - z.born))
				z.edge = edge
			end
			local d = flat(g.root.Position - at).Magnitude
			local inside = d < edge
			z.was = z.was or {}
			if z.was[g] ~= nil and z.was[g] ~= inside and (g.kilnAt or 0) <= A.now() then
				g.kilnAt = A.now() + 0.8
				hurt(c, g, 8)
				A.burn(c, g, 2, 2)
			end
			z.was[g] = inside
		end })
	end }
	D.NothingLeftToBurn = { s = "line", r = 30, w = 6, full = { w = 12 }, react = "stagger", hit = function(c, g)
		if g.char:GetAttribute("Burning") then hurt(c, g, 6) end
		A.burn(c, g, 4, 4)
	end }

	----------------------------------------------------------------- STORM
	D.HangingBolt = { now = true, pick = true, r = 45, act = function(c)
		local at = c.target and c.target.root.Position or A.ground(c.f, c.dir, 45)
		local function fall(where)
			strikeAt(c, where, 3.5, 0.6, { damage = c.def.damage, poise = c.def.poise })
			if not A.card(c.f, "StruckTwice") then return end
			local best, far = nil, 10
			for _, g in ipairs(A.near(c.f, where, 10)) do
				local off = (g.root.Position - where).Magnitude
				if off > 5 and off <= far then best, far = g, off end
			end
			if best then strikeAt(c, best.root.Position, 2, 0.6, { damage = c.def.damage / 2, poise = c.def.poise / 2 }) end
		end
		if not c.full then return A.later(0.4, function() fall(at) end) end
		local z
		z = A.zone(c, { at = at, radius = 3, time = 6, wait = 0.4, every = 0.1, each = function()
			z.gone = true
			fall(at)
		end })
	end }
	D.StaticStep = { now = true, act = function(c)
		local dir = c.full and c.aim.Magnitude > 0.5 and c.aim.Unit or c.dir
		local from = A.blink(c.f, dir, 12)
		strikeAt(c, from, 5, 0.6, { damage = c.def.damage, poise = c.def.poise })
	end }
	D.ThirdStrike = { s = "bolt", r = 40, thrown = true, react = "none", hit = function(c, g)
		local sparks = c.full and 2 or 1
		A.next(c, 6, { count = 3 - sparks, fn = function(_, x)
			if x ~= g then return end
			sparks += 1
			A.show(g.root.Position, "Spark", { target = g.char, n = sparks, id = c.id })
			if sparks >= 3 then second(c, g, 0.35, { damage = 10, poise = 6, answer = "P" }) end
		end })
	end }
	D.GroundingPin = { act = function(c)
		local at = A.ground(c.f, c.dir, 6)
		A.zone(c, { at = at, radius = 15, time = 8, pin = true, ends = function(z)
			if c.full and z.stored then
				local g = A.aimed(c.f, c.dir, 30, -1)
				if g then second(c, g, 0.4, { damage = 10, poise = 8, answer = "P" }) end
			end
		end })
	end }
	D.Fork = { s = "bolt", r = 35, thrown = true, act = function(c)
		local met, from = {}, c.target
		local function jump(i, at, left)
			if left <= 0 then return end
			local best, d = nil, 18
			for _, g in ipairs(A.near(c.f, at.root.Position, 18)) do
				local off = (g.root.Position - at.root.Position).Magnitude
				if g ~= at and (met[g] or 0) < (c.full and 2 or 1) and off < d then best, d = g, off end
			end
			if not best then return end
			met[best] = (met[best] or 0) + 1
			second(c, best, 0.4, { damage = c.def.damage, poise = c.def.poise, answer = "P", done = function() jump(i + 1, best, left - 1) end })
		end
		if from then
			met[from] = 1
			jump(1, from, 2)
		end
	end }
	D.Clap = { s = "around", r = 8, full = { r = 12 }, hit = function(c, g) A.mod(g, "Deaf", 3, { bad = true, by = c.f, attr = "Deaf" }) end }
	D.EyeOfTheStorm = { act = function(c)
		A.mod(c.f, c.id, c.full and 8 or 5, { good = true, onParry = function(_, by) second(c, by, 0.35, { damage = 8, poise = 5, answer = "R" }) end })
	end }
	D.LateVerdict = { s = "bolt", r = 40, react = "none", damage = 0.1, hit = function(c, g)
		local sum, time = 0, c.full and 4 or 3
		A.mod(c.f, "Verdict", time, { onDeal = function(_, x, n) if x == g then sum += n end end })
		A.mod(g, "Verdict mark", time - 0.8, { bad = true, by = c.f, ends = function()
			if not A.alive(g) then return end
			strikeAt(c, g.root.Position, 4, 0.8, { damage = 0.1, poise = 20, react = "stagger", on = function(x) if x == g then A.FX.hurt(g, math.min(26, sum / 2), c.f, { Ill = "Verdict" }) end end })
		end })
	end }

	----------------------------------------------------------------- SEA
	D.BurstMain = { s = "line", r = 25, w = 2.5, push = 6, full = { push = 12 }, one = true, hit = function(c, g)
		if c.full and A.wall(g.root.Position, g.root.Position + away(c, g) * 13) then A.later(0.25, function() if A.alive(g) then hurt(c, g, 5) end end) end
	end }
	D.Breaker = { s = "line", r = 18, w = 6, full = { w = 12 }, react = "stagger" }
	D.RideTheSwell = { act = function(c)
		A.dash(c.f, c.dir, 14, { up = 34, time = 0.7 })
		if c.full then A.next(c, 1.6, { count = 1, fn = function(_, g) A.FX.damagePoise(g, 20) end }) end
	end }
	D.SaltInTheWound = { act = function(c)
		A.next(c, 12, { count = 1, damage = function(_, g) return (g.char:GetAttribute("Bleeding") or A.wounded(g)) and (c.full and 10 or 6) or 0 end })
	end }
	D.DeepWater = { s = "bolt", r = 40, thrown = true, hit = function(c, g) A.mod(g, "Deep", c.full and 5 or 3, { bad = true, by = c.f, noJump = true, attr = "NoJump", dodgeCost = 2, speed = 0.9 }) end }
	D.SeaWall = { act = function(c)
		local dir = c.dir
		local z = A.zone(c, { at = c.f.root.Position + dir * 5, radius = 5, time = 3, stops = true, width = 10, dir = dir })
		if c.full then A.mod(c.f, c.id, 3, { every = 0.1, fn = function(f) z.at = f.root.Position + f.root.CFrame.LookVector * 5 A.show(z.at, "Crawl", { id = c.id, at = z.at, n = 1, char = f.char }) end }) end
	end }
	D.Squeeze = { s = "bolt", r = 30, hit = function(c, g) if c.full then A.slow(c, g, 0.2, 2) end end }
	D.ThreeFathoms = { s = "bolt", r = 35, n = 3, gap = 0.7, all = true, free = true, stay = -1, hit = function(c, g, i) if c.full and i == 2 then A.mod(g, "Fathom", 0.7, { bad = true, by = c.f, noDodge = true }) end end }
	D.TheSeaStandsUp = { s = "line", r = 40, w = 24, react = "down", push = 6 }

	----------------------------------------------------------------- HOLY
	D.Mend = { act = function(c)
		local g = A.aimed(c.f, c.dir, 28, 0.8, "friend") or c.f
		A.heal(c, g, c.full and 22 or 14)
		A.mendLimbs(c.f, g, c.full and 60 or 35)
		local healed = { g }
		if A.card(c.f, "SteadyLight") then
			for _, x in ipairs(A.friends(c.f, 40)) do
				if x ~= g and x ~= c.f and (x.root.Position - g.root.Position).Magnitude <= 10 then
					A.heal(c, x, (c.full and 22 or 14) * 0.4)
					A.mendLimbs(c.f, x, (c.full and 60 or 35) * 0.4)
					table.insert(healed, x)
					break
				end
			end
		end
		if A.card(c.f, "CleanLight") then for _, x in ipairs(healed) do A.stanch(x) A.douse(x) end end
	end }
	D.FirstLink = { s = "bolt", r = 35, thrown = true, hit = function(c, g) A.mod(g, "Chained", 2, { bad = true, by = c.f, chained = true }) A.slow(c, g, c.full and 0.35 or 0.2, 2) end }
	D.StandHere = { act = function(c)
		A.zone(c, { at = c.f.root.Position, radius = 5, time = 6, every = 1, friends = function(g)
			A.heal(c, g, 2)
			if c.full then A.mod(g, "Stands", 1.1, { good = true, anchor = true }) end
		end })
	end }
	D.Hoist = { act = function(c)
		local to = A.aimed(c.f, c.dir, 40, 0.8, "friend")
		local from = c.f.root.Position
		local hit = A.wall(from, from + c.aim * 40)
		local goal = to and to.root.Position or hit and hit.Position or from + c.aim * 40
		local off = goal - from
		A.dash(c.f, off.Unit, math.max(0, off.Magnitude - 3), { up = math.clamp(off.Y * 1.4, 6, 50), time = 0.6 })
		if c.full then
			for _, g in ipairs(A.friends(c.f, 6)) do
				if g ~= c.f then
					A.toss(g, off.Unit, math.max(0, off.Magnitude - 4), 14)
					break
				end
			end
		end
	end }
	D.BoundTogether = { act = function(c)
		local g = A.aimed(c.f, c.dir, 25, 0.5, "friend")
		if not g then return A.refund(c, "No friend there.") end
		A.mod(c.f, c.id, 8, { good = true, halve = g })
		A.mod(g, c.id, 8, { good = true, halve = c.f })
	end }
	D.Smite = { s = "spot", r = 35, w = 4, react = "stagger", hit = function(c, g) if A.any(g, "chained") then hurt(c, g, 5) end end, act = function(c)
		if c.full then
			local g = c.target
			A.later(0.3, function() if g and A.alive(g) then strikeAt(c, g.root.Position, 4, 0.6, { damage = c.def.damage * 0.5, poise = c.def.poise, answer = "P" }) end end)
		end
	end }
	D.VowOfPeace = { act = function(c)
		A.mod(c.f, c.id, 5, { good = true, take = 0.6, onSwing = function(f)
			A.unmod(f, c.id, true)
			A.gain(f, "mana", -30)
		end })
		if c.full then for _, g in ipairs(A.friends(c.f, 8)) do if g ~= c.f then A.mod(g, c.id, 5, { good = true, take = 0.8 }) end end end
	end }
	D.FourChains = { s = "bolt", r = 25, grab = true, hold = 1.2, hit = function(c, g)
		A.mod(g, "Chained", 1.2, { bad = true, by = c.f, chained = true, attr = "NoJump" })
	end }
	D.PulledApart = { s = "around", r = 14, full = { r = 18 }, start = function(c) A.later(0.7, function() for _, g in ipairs(A.near(c.f, c.f.root.Position, c.deed.r)) do A.pull(c, g, 6) end end) end, react = "stagger" }

	----------------------------------------------------------------- BLOOD
	local function mark(c, g) A.mod(g, "Blood", 10, { bad = true, by = c.f, attr = "BloodMark" }) end
	local function blooded(c, r)
		local out = {}
		for _, g in ipairs(A.near(c.f, c.f.root.Position, r, 20)) do
			local m = A.has(g, "Blood")
			if m and m.by == c.f then table.insert(out, g) end
		end
		return out
	end
	D.RedLash = { s = "cone", r = 14, dot = 0.75, one = true, full = { one = false }, hit = mark }
	D.CallItBack = { s = "around", r = 25, damage = function(c) return c.full and 15 or 10 end, act = function(c)
		c.bloody = {}
		for _, g in ipairs(blooded(c, 25)) do c.bloody[g] = true end
	end, only = function(c, g) return c.bloody[g] end, hit = function(c, g)
		A.unmod(g, "Blood", true)
		c.back = (c.back or 0) + 4
		if c.back <= 12 then A.heal(c, c.f, 4) end
	end }
	D.OpenVein = { act = function(c)
		local pay = c.full and 15 or 10
		if c.f.hum.Health <= pay + 1 then return A.refund(c, "You have no blood to spare.") end
		c.f.hum.Health -= pay
		A.gain(c.f, "mana", c.full and 40 or 25)
	end }
	D.Scab = { act = function(c)
		A.shield(c, c.f, 12, 6)
		A.stanch(c.f)
		if c.full then
			local left = true
			A.mod(c.f, c.id, 6, { good = true, every = 0.1, onHurt = function(_, by) if by then c.last = by end end, fn = function(f)
				if left and not f.char:GetAttribute("Shield") then
					left = false
					local g = c.last or A.aimed(f, f.root.CFrame.LookVector, 10, 0)
					if g and A.alive(g) then hurt(c, g, 6) end
				end
			end })
		end
	end }
	D.Leash = { s = "bolt", r = 25, thrown = true, hit = function(c, g)
		A.mod(g, "Leashed", 5, { bad = true, by = c.f, every = 0.2, fn = function()
			local off = (g.root.Position - c.f.root.Position).Magnitude
			if off > 18 then A.pull(c, g, math.min(6, off - 16)) end
		end })
		A.mod(c.f, c.id, 5, { again = function()
			A.unmod(c.f, c.id, true)
			A.unmod(g, "Leashed", true)
			if A.alive(g) then
				A.pull(c, g, 10)
				if c.full then A.stop(g, 0.55) end
			end
		end })
	end }
	D.RedMist = { act = function(c)
		local from, to = A.blink(c.f, c.dir, 12)
		if c.full then
			for _, g in ipairs(A.near(c.f, (from + to) / 2, (to - from).Magnitude / 2)) do
				local off = flat(g.root.Position - from)
				if (off - c.dir * off:Dot(c.dir)).Magnitude <= 3 then mark(c, g) end
			end
		end
	end }
	D.SharedWound = { s = "bolt", r = 20, thrown = true, react = "none", damage = 0.1, hit = function(c, g)
		local share = c.full and 0.45 or 0.3
		A.mod(c.f, c.id, 5, { good = true, onHurt = function(_, _, n) if A.alive(g) then A.later(0, function() A.FX.hurt(g, n * share, c.f, { Ill = "Shared" }) end) end end })
	end }
	D.RedRain = { s = "spot", r = 35, w = 5, full = { n = 2, gap = 0.6, all = true, damage = 30 }, hit = mark }
	D.EveryDrop = { s = "bolt", r = 30, react = "stagger", hit = function(c, g)
		A.heal(c, c.f, c.def.damage / 2)
		if c.full and not c.two then
			c.two = true
			for _, x in ipairs(blooded(c, 30)) do
				if x ~= g then
					second(c, x, 0.8, { damage = c.def.damage, poise = c.def.poise, on = function() A.heal(c, c.f, c.def.damage / 2) end })
					break
				end
			end
		end
	end }

	----------------------------------------------------------------- NATURE
	D.PetalCut = { s = "bolt", r = 35, thrown = true, hit = function(c, g, i)
		if c.full and not c.turned then
			c.turned = true
			second(c, g, 0.6, { damage = 5, poise = 3, answer = "P" })
		end
	end }
	D.Briar = { s = "bolt", r = 30, hold = 0.8, full = { s = "line", r = 16, w = 4 } }
	D.OnTheWind = { act = function(c) A.dash(c.f, c.dir, 12, { up = c.full and 46 or 24, time = 0.4 }) A.mod(c.f, c.id, 3, { attr = "Glide" }) end }
	D.Pollen = { act = function(c)
		A.zone(c, { at = not c.full and c.f.root.Position or nil, on = c.full and c.f or nil, radius = 4, time = 3, every = 0.2, wait = 0.05, friends = function(g) A.mod(g, "Pollen", 0.4, { veil = 4 }) end })
	end }
	D.WaitingBud = { act = function(c)
		local g = A.aimed(c.f, c.dir, 25, 0.6, "friend") or c.f
		A.mod(g, c.id, 20, { good = true, attr = "Bud", every = 0.2, fn = function(x)
			if x.hum.Health < x.hum.MaxHealth / 2 then
				A.unmod(x, c.id, true)
				A.heal(c, x, c.full and 18 or 12)
			end
		end })
	end }
	D.TurnOfTheSeason = { act = function(c)
		-- a full charge lets you choose: standing still spring, walking forward summer, back autumn, sideways winter
		local v = flat(c.f.root.AssemblyLinearVelocity)
		local season = math.random(4)
		if c.full then
			local ahead = v.Magnitude > 2 and v.Unit:Dot(c.f.root.CFrame.LookVector)
			season = not ahead and 1 or ahead > 0.6 and 2 or ahead < -0.6 and 3 or 4
		end
		local m = ({
			{ every = 1, fn = function(f) A.heal(c, f, 1) end },
			{ deal = 1.05 },
			{ freeDodge = true },
			{ onHurt = function(_, by) if by then A.slow(c, by, 0.2, 2) end end },
		})[season]
		m.good = true
		A.mod(c.f, c.id, 8, m)
		A.FX.say(c.f, ({ "Spring: you heal.", "Summer: you hit harder.", "Autumn: one dodge is free.", "Winter: whoever hits you slows down." })[season])
	end }
	D.RingOfPetals = { now = true, act = function(c)
		local z
		z = A.zone(c, { on = c.f, radius = 6, time = 5, every = 0.1, answer = "P", each = function(g)
			z.cut = z.cut or {}
			if z.cut[g] then return end
			z.cut[g] = true
			A.blow(c, g, { damage = c.def.damage, poise = c.def.poise, react = "none", parried = function() z.gone = true end })
		end })
		if c.full then
			A.mod(c.f, c.id, 5, { again = function(aim)
				A.unmod(c.f, c.id, true)
				if z.gone then return end
				z.gone = true
				local g = A.aimed(c.f, flat(aim).Unit, 30)
				if g then second(c, g, 0.4, { damage = 10, poise = 4 }) end
			end })
		end
	end }
	D.ThousandSmallCuts = { s = "bolt", r = 35, n = 3, gap = 0.6, all = true, free = true, stay = -0.95 }
	D.TheWholeMeadow = { s = "spot", r = 40, w = 8, react = "stagger", each = function(c)
		if c.full then
			local g = A.aimed(c.f, c.f.root.CFrame.LookVector, 40)
			if g and flat(g.root.Position - c.at).Magnitude < 12 then c.at = g.root.Position end
		end
	end }

	----------------------------------------------------------------- DEATH
	local function splinter(c, g, n)
		local m = A.has(g, "Splinters")
		A.mod(g, "Splinters", 8, { bad = true, by = c.f, count = math.min(3, (m and m.by == c.f and m.count or 0) + n) })
	end
	D.BlackSplinter = { s = "bolt", r = 40, thrown = true, hit = function(c, g) splinter(c, g, c.full and 2 or 1) end }
	D.ComeApart = { s = "bolt", r = 40, needs = true, damage = function(c)
		local m = c.target and A.has(c.target, "Splinters")
		c.n = m and m.by == c.f and m.count or 0
		return math.max(0.1, 8 * c.n)
	end, hit = function(c, g)
		A.unmod(g, "Splinters", true)
		if c.full then A.FX.damagePoise(g, 8 * c.n) end
	end }
	local function noHealing(c, g, seconds, cap) A.mod(g, "Unhealing", seconds, { bad = true, by = c.f, cap = cap or g.hum.Health, every = 0.05, fn = function(x)
		local m = A.has(x, "Unhealing")
		if not m then return end
		m.cap = math.min(m.cap, x.hum.Health)
		if x.hum.Health > m.cap then x.hum.Health = m.cap end
	end, attr = "NoHeal" }) end
	D.DeadGround = { act = function(c)
		local at = A.ground(c.f, c.dir, 25)
		local function lies(g)
			local m = A.has(g, "Unhealing")
			if m then m.till = math.max(m.till, A.now() + 0.4) else noHealing(c, g, 0.4) end
		end
		A.zone(c, { at = at, radius = 10, time = c.full and 8 or 5, every = 0.1, each = lies, friends = lies })
	end }
	D.NotQuiteHere = { act = function(c)
		if not c.full then
			A.blink(c.f, c.dir, 12)
			c.f.iStart, c.f.iEnd = A.now(), A.now() + 0.3
			return
		end
		c.f.iStart, c.f.iEnd = A.now(), A.now() + 0.3
		local done = false
		local function stand(aim)
			if done or not A.alive(c.f) then return end
			done = true
			A.unmod(c.f, c.id, true)
			local d = aim and flat(aim).Magnitude > 0.1 and flat(aim).Unit or c.f.root.CFrame.LookVector
			A.blink(c.f, d, 12)
		end
		A.mod(c.f, c.id, 1, { again = stand, attr = "Apart" })
		A.later(1, function() stand(nil) end)
	end }
	D.Rust = { s = "bolt", r = 35, thrown = true, hit = function(c, g)
		A.mod(g, "Rust", 6, { bad = true, by = c.f, take = c.full and 1.05 or nil, onBlock = function(f) f.resolve = math.max(0, f.resolve - 1.5) end })
	end }
	D.BorrowedTime = { act = function(c)
		A.mod(c.f, c.id, 3, { good = true, store = true, attr = "Borrowed", ends = function()
			local m = c.m
			if m.sum and A.alive(c.f) then A.FX.hurt(c.f, m.sum * (c.full and 0.7 or 0.8), m.who, { Ill = "Borrowed" }) end
		end })
		c.m = A.modsOf(c.f)[c.id]
	end }
	D.Unravel = { s = "bolt", r = 35, hit = function(c, g)
		local shield = g.char:GetAttribute("Shield")
		A.unshield(g)
		local got
		for name, m in pairs(A.modsOf(g)) do
			if m.good then
				A.unmod(g, name, true)
				if c.full and not got and not m.again and not m.halve then
					got = true
					A.mod(c.f, name, math.max(1, m.till - A.now()), m)
				end
			end
		end
		if c.full and shield and not got then A.shield(c, c.f, shield, 5) end
	end }
	D.OldWound = { s = "bolt", r = 40, thrown = true, hit = function(c, g) noHealing(c, g, c.full and 12 or 8) end }
	D.TheLastBound = { s = "bolt", r = 30, react = "stagger", hit = function(c, g)
		if g.hum.Health < g.hum.MaxHealth * (c.full and 0.45 or 0.35) then hurt(c, g, 12) end
	end }

	----------------------------------------------------------------- FORCE
	D.Shove = { s = "cone", r = 10, dot = 0.5, push = 10, act = function(c)
		-- fully charged it throws you off a wall or the ground instead, when that is what you look at
		if not c.full then return end
		local hit = A.wall(c.f.root.Position, c.f.root.Position + c.aim * 8)
		if hit and not A.aimed(c.f, c.dir, 10) then A.dash(c.f, -c.dir, 14, { up = 38, time = 0.5 }) end
	end }
	D.Aegis = { act = function(c) A.shield(c, c.f, c.full and 30 or 18, 8) end }
	D.GatherStones = { act = function(c) A.next(c, 8, { count = c.full and 2 or 1, only = "heavy", damage = 5, fn = function(_, g, a) A.FX.damagePoise(g, (a.atk.Poise or 0) * 0.3) end }) end }
	D.LongStep = { act = function(c) A.dash(c.f, c.dir, c.full and 35 or 20, { up = c.full and 34 or 24, time = c.full and 0.8 or 0.55 }) end }
	D.Heavier = { s = "bolt", r = 40, thrown = true, react = "flinch", hit = function(c, g)
		A.mod(g, "Heavier", 5, { bad = true, by = c.f, attr = "Heavier", value = c.full and 2 or 1 }) -- the dodge in CombatServer and the climbing on the client read it
	end }
	D.Lift = { s = "bolt", r = 30, grab = true, hold = 0.9, hit = function(c, g)
		A.toss(g, c.full and c.dir or UP, c.full and 15 or 0, 26)
	end }
	D.StonesThrow = { s = "bolt", r = 50, thrown = true, react = "stagger" }
	D.ReturnToSender = { act = function(c)
		for _, g in ipairs(c.full and A.friends(c.f, 6) or { c.f }) do A.mod(g, c.id, 0.5, { good = true, sender = c, attr = "Mirror" }) end
	end }
	D.Down = { s = "around", r = 12, react = "down", push = 0, act = function(c)
		if c.full then
			for _, g in ipairs(A.near(c.f, c.f.root.Position, 30, 40)) do
				if A.FX.airborne(g) and A.gap(c.f, g) > 12 then A.blow(c, g, { damage = c.def.damage / 2, poise = c.def.poise, react = "down" }) end
			end
		end
	end }
	D.MountainOnYourBack = { s = "bolt", r = 35, react = "none", full = { s = "spot", r = 35, w = 6 }, hit = function(c, g)
		A.mod(g, "Mountain", 2, { bad = true, by = c.f, speed = 0.5, noDodge = true, noSprint = true, attr = "NoJump" })
	end }

	----------------------------------------------------------------- ASH
	D.GreyTouch = { s = "bolt", r = 30, thrown = true, hit = function(c, g)
		local m, s = -A.gain(g, "mana", -12), -A.gain(g, "stamina", -8)
		if c.full then
			A.gain(c.f, "mana", m)
			A.gain(c.f, "stamina", s)
		end
	end }
	D.CloakOfAsh = { act = function(c) A.mod(c.f, c.id, c.full and 7 or 4, { good = true, veil = 15, attr = "Veil", value = 15 }) end }
	D.WhyGoOn = { s = "bolt", r = 40, thrown = true, hit = function(c, g) A.mod(g, "WhyGoOn", 6, { bad = true, by = c.f, regen = 0.6, attr = c.full and "ManaSlow" or nil, value = 0.6 }) end }
	D.Dull = { s = "bolt", r = 35, thrown = true, hit = function(c, g)
		local left = c.full and 5 or 3
		A.mod(g, "Dull", 20, { bad = true, by = c.f, deal = 0.8, onDeal = function(x)
			left -= 1
			if left <= 0 then A.unmod(x, "Dull", true) end
		end })
	end }
	D.WeightOfYears = { s = "bolt", r = 30, hold = 0.6, full = { s = "spot", r = 30, w = 5 } }
	D.LongSorrow = { s = "spot", r = 30, w = 6, full = { w = 9 }, react = "none", act = function(c)
		c.free = {}
		A.later(0.05, function()
			A.zone(c, { at = c.at, radius = c.deed.w, time = 6, every = 0.1, each = function(g)
				if not c.free[g] then A.mod(g, "Sorrow", 0.3, { bad = true, by = c.f, regen = 0, attr = "ManaSlow", value = 0 }) end
			end })
		end)
	end, onParried = function(c, g) c.free[g] = true end }
	D.Colourless = { s = "bolt", r = 40, react = "stagger", hit = function(c, g) A.mod(g, "Colourless", c.full and 11 or 8, { bad = true, by = c.f, deal = 0.85, attr = "Colourless" }) end }

	----------------------------------------------------------------- LIGHT WEAPONS
	D.Viper = { s = "cone", r = 6, dot = 0.6, n = 3, gap = 0.22, lunge = 5 }
	D.HeelCut = { s = "cone", r = 6, dot = 0.5, low = true, lunge = 5, hit = function(c, g) A.slow(c, g, 0.25, 3) end }
	D.CutTheBreath = { s = "cone", r = 5, dot = 0.6, one = true, lunge = 5, start = function(c)
		c.was = c.target and A.casting(c.target)
	end, hit = function(c, g) A.drop(g, "hit") A.mod(g, "Breath", 0.6, { bad = true, by = c.f, silent = true }) end }
	D.ReverseGrip = { act = function(c) A.mod(c.f, c.id, 6, { good = true, nextBlow = true, count = math.huge, fn = function(_, g, a) if a.kind == "light" then A.FX.damagePoise(g, 5) end end }) end }
	D.RoundTheSide = { needs = true, pick = true, r = 8, act = function(c)
		local g = c.target
		local off = flat(c.f.root.Position - g.root.Position)
		local side = off.Magnitude > 0.1 and Vector3.new(-off.Z, 0, off.X).Unit or g.root.CFrame.RightVector
		A.place(c.f, g.root.Position + side * 4, g.root.Position)
	end }
	D.EmptySleeve = { now = true, stay = 0.6, act = function(c) A.wait(c, 0.6, function(by)
		A.place(c.f, by.root.Position - by.root.CFrame.LookVector * 4, by.root.Position)
		second(c, by, 0.3, { damage = c.def.damage, poise = c.def.poise, react = "stagger" })
	end) end }
	D.ThroughAndOut = { s = "line", r = 14, w = 4, after = function(c) A.dash(c.f, c.f.root.CFrame.LookVector, 15, { time = 0.25 }) end }
	D.RainOfPoints = { s = "cone", r = 7, dot = 0.6, n = 8, gap = 0.12, lunge = 4 }
	D.OneThinLine = { s = "line", r = 20, w = 4, react = "stagger" }

	----------------------------------------------------------------- MEDIUM WEAPONS
	D.LongThrust = { s = "line", r = 8, w = 3, lunge = 10, one = true }
	D.WheelCut = { s = "around", r = 8, push = 5, react = "stagger", body = "Heavy" }
	D.BeatAside = { s = "cone", r = 7, dot = 0.6, one = true, lunge = 4, hit = function(c, g) A.mod(g, "BeatAside", 0.6, { bad = true, by = c.f, noGuard = true }) end }
	D.PassingStep = { needs = true, pick = true, r = 10, act = function(c)
		local g = c.target
		A.place(c.f, g.root.Position + away(c, g) * 4, g.root.Position)
	end }
	D.HighGuard = { act = function(c)
		local n = 0
		A.mod(c.f, c.id, 5, { good = true, wideGuard = true, nextBlow = true, count = 1, onBlock = function() n = math.min(5, n + 1) end, damage = function() return n end })
	end }
	D.Moulinet = { s = "cone", r = 8, dot = 0.4, n = 2, gap = 0.4, all = true, lunge = 4, react = "stagger" }
	D.HiltAndEdge = { s = "cone", r = 6, dot = 0.6, one = true, lunge = 4, react = "stagger", body = "Heavy" }
	D.ChooseYourEnding = { s = "cone", r = 8, dot = 0.5, n = 3, gap = 0.4, all = true, lunge = 5, react = "stagger", each = function(c, i)
		if i == 3 then
			-- how you move picks the ending: forward a thrust, standing an overhead blow, back a leap away
			local v = flat(c.f.root.AssemblyLinearVelocity)
			local ahead = v.Magnitude > 2 and v.Unit:Dot(c.f.root.CFrame.LookVector) or 0
			if ahead > 0.3 then A.dash(c.f, c.f.root.CFrame.LookVector, 5, { time = 0.15 }) elseif ahead < -0.3 then A.dash(c.f, -c.f.root.CFrame.LookVector, 10, { up = 16, time = 0.35 }) end
		end
	end }
	D.EveningCut = { s = "cone", r = 14, dot = 0.2, react = "stagger", body = "Heavy" }

	----------------------------------------------------------------- HEAVY WEAPONS
	D.FellingBlow = { s = "line", r = 8, w = 4, react = "stagger", lunge = 4 }
	D.LowSweep = { s = "around", r = 7, low = true, react = "down", push = 1 }
	D.NotMoving = { act = function(c) A.mod(c.f, c.id, 1.5, { good = true, steady = true, kinds = LIGHT_BLOWS }) end }
	D.DragAndRun = { act = function(c)
		A.dash(c.f, c.dir, 20, { time = 0.7 })
		A.next(c, 2.7, { count = 1, only = "heavy", damage = 5 })
	end }
	D.SplitTheGround = { s = "line", r = 20, w = 4, react = "stagger" }
	D.GraveDigger = { s = "cone", r = 8, dot = 0.5, one = true, lunge = 4, hold = 0.7, hit = function(c, g) A.toss(g, UP, 0, 34) end }
	D.GuardCrusher = { s = "line", r = 8, w = 4, react = "stagger", lunge = 4 }
	D.HammerFall = { s = "around", r = 8, lunge = 16, leap = 34, react = "stagger", push = 4 }
	D.WorldSplitter = { s = "line", r = 30, w = 6, react = "down", act = function(c)
		A.zone(c, { at = c.f.root.Position + c.f.root.CFrame.LookVector * 15, radius = 15, width = 6, dir = c.f.root.CFrame.LookVector, time = 5, every = 0.2, each = function(g) A.slow(c, g, 0.3, 0.4) end })
	end }

	----------------------------------------------------------------- BRAWLER
	D.BodyBlow = { s = "cone", r = 5, dot = 0.6, one = true, lunge = 4, hit = function(c, g) A.gain(g, "stamina", -8) end }
	D.BullRush = { act = function(c)
		A.mod(c.f, c.id, 0.6, { good = true, steady = true, once = true })
		A.dash(c.f, c.dir, 12, { time = 0.35 })
	end }
	D.OneTwoBreak = { s = "cone", r = 5.5, dot = 0.5, n = 3, gap = 0.25, lunge = 4, react = "stagger" }
	D.RollWithIt = { act = function(c) A.mod(c.f, c.id, 1, { good = true, takeBlow = 0.6, onHurt = function(f) A.gain(f, "stamina", 10) end }) end }
	D.Headbutt = { s = "cone", r = 4.5, dot = 0.6, one = true, react = "stagger", lunge = 3, hit = function(c, g) c.f.hum.Health = math.max(1, c.f.hum.Health - 3) A.FX.hurt(g, 3, c.f, { Ill = "Headbutt" }) end }
	D.Haymaker = { s = "cone", r = 6, dot = 0.4, react = "stagger", push = 4, lunge = 5, body = "Heavy" }
	D.LiverShot = { s = "cone", r = 5, dot = 0.6, one = true, lunge = 4, hit = function(c, g) A.later(0.5, function() if A.alive(g) then A.mod(g, "Liver", 0.7, { bad = true, by = c.f, noDodge = true, noSprint = true }) end end) end }
	D.ClinchAndKnee = { s = "cone", r = 5, dot = 0.6, one = true, grab = true, lunge = 3, damage = 4.4, hold = 1.1, stay = 1, hit = function(c, g)
		-- the first knee can be answered: parried, the target is free
		for i = 1, 2 do
			A.later(0.4 * i, function()
				if c.freed or not A.alive(g) or not A.alive(c.f) then return end
				A.blow(c, g, { damage = c.def.damage * 0.33, poise = 6, answer = "G", react = "none", parried = function(x)
					c.freed = true
					A.free(x)
				end })
			end)
		end
	end }
	D.IronJaw = { act = function(c) A.mod(c.f, c.id, 5, { good = true, steady = true, once = true, kinds = { heavy = true, skill = true, air = true, finisher = true } }) end }
	D.FlyingKnee = { s = "cone", r = 6, dot = 0.4, one = true, lunge = 14, leap = 18, react = "stagger" }
	D.HundredFists = { s = "cone", r = 5.5, dot = 0.5, n = 12, gap = 0.12, lunge = 4, each = function(c, i)
		if i == 12 and (c.landed or 0) >= 11 then c.deed = table.clone(c.deed) c.deed.push = 15 c.deed.react = "stagger" end
	end }
	D.LightsOut = { s = "cone", r = 6, dot = 0.5, one = true, react = "down", push = 8, lunge = 6, body = "Heavy" }

	----------------------------------------------------------------- WRESTLER
	D.HipThrow = { s = "cone", r = 4.5, dot = 0.5, one = true, grab = true, react = "down", push = 8 }
	D.AnklePick = { s = "cone", r = 6, dot = 0.5, one = true, grab = true, lunge = 5, react = "down", push = 0 }
	D.CatchTheWrist = { stay = 0.5, act = function(c) A.wait(c, 0.5, function(by)
		if A.has(by, "Thrown") then return end
		A.mod(by, "Thrown", 8)
		A.FX.hurt(by, 12 * c.power, c.f, { Ability = c.id })
		A.knock(by, -away(c, by), 6)
	end, function(by) return by.weapon == "Fists" or A.classOf(by) == "Light" or by.weapon == "Sword" end) end }
	D.Suplex = { s = "cone", r = 4.5, dot = 0.4, one = true, grab = true, react = "down", push = 0, lunge = 3 }
	D.ChokeHold = { s = "cone", r = 4.5, dot = 0.4, one = true, grab = true, lunge = 3, hold = 2, stay = 2, hit = function(c, g)
		A.mod(g, "Choke", 2, { bad = true, by = c.f, every = 0.25, fn = function(x) if A.casting(c.f) == c then A.gain(x, "stamina", -3.75) else A.free(x) A.unmod(x, "Choke", true) end end })
	end }
	D.WallMeetsFace = { s = "cone", r = 5, dot = 0.5, one = true, grab = true, react = "stagger", push = 15, lunge = 3, hit = function(c, g)
		if A.wall(g.root.Position, g.root.Position + away(c, g) * 16) then
			A.later(0.3, function() if A.alive(g) then hurt(c, g, 8) A.stop(g, 0.55) end end)
		end
	end }
	D.SwingRound = { s = "cone", r = 5, dot = 0.4, one = true, grab = true, react = "down", push = 14, lunge = 3, hit = function(c, g)
		for _, x in ipairs(A.near(c.f, g.root.Position + away(c, g) * 7, 6)) do if x ~= g then A.blow(c, x, { damage = 10, poise = 15, react = "down" }) end end
	end }
	D.FromTheTop = { s = "around", r = 5, react = "down", lunge = 14, leap = 6, only = function(c) return c.high end, start = function(c)
		c.high = A.height(c.f) >= 5
		if not c.high then A.FX.say(c.f, "You need to jump from somewhere high.") end
	end }
	D.Piledriver = { s = "cone", r = 4.5, dot = 0.5, one = true, grab = true, react = "down", push = 0, lunge = 3, body = "Heavy" }
	D.ThrowTheWorld = { s = "line", r = 40, w = 6, react = "down", push = 6, body = "Heavy" }

	----------------------------------------------------------------- GODLESS
	D.LongChain = { s = "around", r = 16, push = 3, body = "Heavy" }
	D.ZeroDistance = { act = function(c) A.dash(c.f, c.dir, 30, { time = 0.5 }) end }
	D.CutTheSpell = { s = "cone", r = 8, dot = 0.3, one = true, start = function(c)
		A.mod(c.f, c.id, c.def.windup + 0.15, { sender = c, breaks = true })
	end, hit = function(c, g) A.drop(g, "hit") A.mod(g, "Breath", 1.5, { bad = true, by = c.f, silent = true }) end }
	D.LeaveItIn = { s = "cone", r = 6, dot = 0.6, one = true, lunge = 4, hit = function(c, g)
		A.mod(c.f, c.id, 8, { again = function()
			if not A.alive(g) or A.gap(c.f, g) > 6 then return end
			A.unmod(c.f, c.id, true)
			A.FX.hurt(g, 10 * c.power, c.f, { Ability = c.id })
			A.bleed(c, g, 3, 3)
		end })
	end }
	D.KickOffTheAir = { act = function(c)
		A.dash(c.f, c.dir, 10, { up = 34, time = 0.3 })
		A.mod(c.f, c.id, 3, { again = function(aim)
			A.unmod(c.f, c.id, true)
			A.dash(c.f, flat(aim).Unit, 10, { up = 34, time = 0.3 })
		end })
	end }
	D.WhereItWillBe = { act = function(c) A.mod(c.f, c.id, 5, { good = true, attr = "Foresight" }) end }
	D.ReelIn = { s = "bolt", r = 25, grab = true, react = "stagger", hit = function(c, g)
		if (g.scale or 1) > 1.5 then A.dash(c.f, away(c, g), A.gap(c.f, g) - 2, { time = 0.35 }) else A.pull(c, g, 22) end
	end }
	D.JustStrength = { s = "cone", r = 7, dot = 0.5, one = true, lunge = 4, react = "down", push = 25, body = "Heavy" }
	D.EveryStepCounts = { act = function(c)
		local n = 0
		A.mod(c.f, c.id, 6, { good = true, nextBlow = true, count = 1, onDodge = function(_, _, into) if into <= 0.12 then n += 5 end end, damage = function() return n end })
	end }
	D.EverythingIHave = { s = "cone", r = 8, dot = 0.4, n = 4, gap = 0.25, all = true, free = false, lunge = 6, react = "stagger", body = "Heavy" }

	----------------------------------------------------------------- STRENGTH, DEXTERITY, ENDURANCE
	D.Stomp = { s = "around", r = 7, low = true, react = "stagger", body = "Heavy" }
	D.NearestThing = { s = "bolt", r = 35, thrown = true, react = "stagger" }
	D.WarShout = { act = function(c) for _, g in ipairs(A.near(c.f, c.f.root.Position, 15)) do A.mod(g, "WarShout", 6, { bad = true, by = c.f, shaken = 1.1 }) end end }
	D.BreakLoose = { evenHeld = true, act = function(c)
		A.cleanse(c.f)
		for _, g in ipairs(A.near(c.f, c.f.root.Position, 6)) do A.push(g, away(c, g), 6) end
	end }
	D.Overpower = { s = "cone", r = 6, dot = 0.5, one = true, lunge = 3, hold = 0.9, body = "Heavy" }
	D.ShakeTheEarth = { s = "around", r = 5, n = 3, gap = 0.45, all = true, low = true, react = "stagger", body = "Heavy", each = function(c, i) c.deed = table.clone(c.deed) c.deed.r = i * 5 end }
	D.SideStep = { whileSwinging = true, act = function(c)
		local v, right = flat(c.f.root.AssemblyLinearVelocity), c.f.root.CFrame.RightVector
		A.dash(c.f, v:Dot(right) < 0 and -right or right, 5, { time = 0.12 })
	end }
	D.CartwheelKick = { s = "cone", r = 6, dot = 0.4, lunge = 5, start = function(c) A.mod(c.f, c.id, 0.5, { good = true, overLow = true }) end }
	D.WallSpring = { s = "cone", r = 6, dot = 0.3, one = true, lunge = 12, leap = 20, react = "stagger", only = function(c) return c.sprung end, start = function(c)
		for _, d in ipairs({ -c.dir, Vector3.new(c.dir.Z, 0, -c.dir.X), Vector3.new(-c.dir.Z, 0, c.dir.X) }) do
			if A.wall(c.f.root.Position, c.f.root.Position + d * 5) then c.sprung = true end
		end
		if not c.sprung then A.FX.say(c.f, "You need a wall or a tree behind you.") end
	end }
	D.SpinningHeel = { s = "cone", r = 6, dot = 0.4, one = true, lunge = 4, react = "stagger", overGuard = true }
	D.Flicker = { act = function(c)
		A.dash(c.f, c.dir, 6, { time = 0.12, slip = 0.1 })
		local left = 2
		A.mod(c.f, c.id, 1.5, { again = function(aim)
			left -= 1
			A.dash(c.f, flat(aim).Unit, 6, { time = 0.12, slip = 0.1 })
			if left <= 0 then A.unmod(c.f, c.id, true) end
		end })
	end }
	D.PlantYourFeet = { act = function(c) A.mod(c.f, c.id, 3, { good = true, anchor = true }) end }
	D.ShoulderCheck = { s = "cone", r = 4.5, dot = 0.5, one = true, lunge = 5, push = 4, react = "stagger", start = function(c) A.mod(c.f, c.id, 0.5, { good = true, take = 0.4 }) end }
	D.Outlast = { act = function(c)
		A.mod(c.f, c.id, 5, { good = true, every = 0.5, fn = function(f) A.gain(f, "stamina", 3.5) end, onSwing = function(f) A.unmod(f, c.id, true) end })
	end }
	D.RollingStone = { s = "around", r = 4, react = "down", lunge = 18, n = 1 }
	D.Shell = { act = function(c) A.mod(c.f, c.id, 2, { good = true, take = 0.2, speed = 0, steady = true, attr = "NoJump" }) end }
	D.Unstoppable = { act = function(c)
		A.mod(c.f, c.id, 4, { good = true, steady = true, sturdy = true, speed = 1.45, every = 0.2, fn = function(f)
			for _, g in ipairs(A.near(f, f.root.Position + f.root.CFrame.LookVector * 2, 3)) do A.push(g, away(c, g), 5) end
		end, onSwing = function(f) A.unmod(f, c.id, true) end })
	end }

	----------------------------------------------------------------- VIGOR, INTELLIGENCE, WILLPOWER
	D.Grit = { act = function(c) A.mod(c.f, c.id, 4, { good = true, take = 0.85 }) end }
	D.ReturnTheFavour = { s = "cone", r = 7, dot = 0.5, one = true, lunge = 5, react = "stagger", damage = function(c) return c.def.damage + math.min(10, math.floor(A.recent(c.f, 5) / 5)) end }
	D.WalkThroughIt = { act = function(c)
		A.mod(c.f, c.id, 0.9, { good = true, steady = true, sturdy = true })
		A.dash(c.f, c.dir, 12, { time = 0.8 })
	end }
	D.SecondHeart = { act = function(c) A.mod(c.f, c.id, 6, { good = true, every = 1, fn = function(f) A.heal(c, f, 2.5) end, onHurt = function(f) A.unmod(f, c.id, true) end }) end }
	D.TooStubborn = { act = function(c) A.mod(c.f, c.id, 3, { good = true, stubborn = true, attr = "Stubborn" }) end }
	D.NameTheWeakness = { s = "bolt", r = 30, react = "none", damage = 0.1, hit = function(c, g)
		A.next(c, 12, { count = 1, damage = function(_, x) return x == g and 6 or 0 end })
		A.mod(g, "Named", 12, { bad = true, by = c.f, attr = "Named", woundMore = 0.1 })
	end }
	D.SnareSeal = { now = true, act = function(c)
		local z
		z = A.zone(c, { at = A.ground(c.f, c.dir, 8), radius = 3, time = 30, wait = 1, every = 0.1, hidden = true, each = function(g)
			z.gone = true
			strikeAt(c, z.at, 3.5, 0.5, { damage = c.def.damage, poise = c.def.poise, on = function(x) A.stop(x, 0.8) end })
		end })
	end }
	D.CalledShot = { act = function(c)
		-- press again to change the guess: light, heavy, spell
		local names, n = { "light", "heavy", "spell" }, 1
		A.FX.say(c.f, "You name a light attack.")
		A.mod(c.f, c.id, 3, { good = true, again = function()
			n = n % 3 + 1
			A.FX.say(c.f, "You name a " .. names[n] .. (n == 3 and "." or " attack."))
		end, onParry = function(f, by, a)
			local kind = a.kind == "spell" and 3 or (a.kind == "light" or a.kind == "sprint") and 1 or 2
			A.unmod(f, c.id, true)
			if kind == n then A.later(0, function() A.FX.hurt(by, 10 * c.power, f, { Ability = c.id }) end) else A.gain(f, "stamina", -10) end
		end })
	end }
	D.MirrorLesson = { act = function(c)
		local best, at
		A.FX.each(function(g)
			if g ~= c.f and g.last and g.last ~= "MirrorLesson" and (g.root.Position - c.f.root.Position).Magnitude <= 30 and A.now() - g.lastAt < 15 and g.lastAt > (at or 0) then best, at = g.last, g.lastAt end
		end)
		if not best then return A.refund(c, "Nobody here has used one.") end
		A.mod(c.f, c.id, 15, { good = true, again = function(aim)
			A.unmod(c.f, c.id, true)
			local deed = D[best]
			A.show(c.f.root.Position, "Sign", { char = c.f.char, id = best, answer = A.answerOf(best), time = math.max(0.3, A.windupOf(best)), shape = deed.s or "around", r = deed.w or deed.r or 4, dir = aim })
			A.later(math.max(0.3, A.windupOf(best)), function() if A.alive(c.f) then A.use(c.f, best, aim, false, 0.8) end end)
		end })
	end }
	D.StartOver = { act = function(c)
		local pick, most = nil, A.now()
		for id, at in pairs(A.readyAt(c.f)) do
			if id ~= c.id and at > most and A.kindOf(id) ~= "U" then pick, most = id, at end
		end
		if not pick then return A.refund(c, "Everything is ready.") end
		A.setReady(c.f, pick, A.now())
	end }
	D.SteelGaze = { s = "bolt", r = 25, react = "none", damage = 0.1, hit = function(c, g) A.mod(g, "Gaze", 3, { bad = true, by = c.f, noSprint = true, attr = "GazeOf", value = c.f.char.Name }) end }
	D.SteadyBreath = { act = function(c) A.cleanse(c.f) end }
	D.Refuse = { act = function(c) A.cleanse(c.f) A.mod(c.f, c.id, 1, { good = true, sturdy = true, steady = true }) end }
	D.GetUp = { act = function(c)
		local g = A.aimed(c.f, c.dir, 20, 0.3, "fallen")
		if not g then return A.refund(c, "No fallen friend there.") end
		A.FX.raise(g, 15)
	end }
	D.HeavyPresence = { s = "around", r = 12, hold = 0.5 }
	D.NotYours = { act = function(c)
		for _, m in ipairs(A.cleanse(c.f)) do
			if m.by and A.alive(m.by) and not m.ends then
				local left = m.till - A.now()
				local copy = table.clone(m)
				copy.by = c.f
				if left > 0 then A.mod(m.by, m.name, left, copy) end
			end
		end
	end }

	----------------------------------------------------------------- TWO PATHS
	D.BladeAndWord = { s = "cone", r = 7, dot = 0.5, one = true, lunge = 4, act = function(c)
		local id = A.slotOf(c.f, 2)
		if id and id ~= c.id and A.isSpell(id) and D[id] and A.kindOf(id) == "C" then
			local cost = A.costOf(id) / 2
			if not c.f.player or (c.f.char:GetAttribute("Mana") or 0) >= cost then
				A.gain(c.f, "mana", -cost)
				A.later(0.35, function() if A.alive(c.f) then A.use(c.f, id, c.f.root.CFrame.LookVector, false, 0.5) end end)
			end
		end
	end }
	D.ThrownSign = { s = "bolt", r = 30, act = function(c)
		local at = c.target and c.target.root.Position - away(c, c.target) * 3.5 or A.ground(c.f, c.dir, 25) + UP * 3
		A.place(c.f, at, at + c.dir)
	end }
	D.FallingMountain = { s = "line", r = 9, w = 5, lunge = 5, react = "stagger", body = "Heavy" }
	D.Duel = { needs = true, pick = true, r = 30, act = function(c)
		local g = c.target
		A.mod(c.f, c.id, 10, { good = true, deal = 0.75, only = g, duel = g, takeOther = 0.75 })
		A.mod(g, c.id, 10, { deal = 0.75, only = c.f, duel = c.f, takeOther = 0.75 })
	end }
	D.BattleMedic = { act = function(c)
		local g = A.aimed(c.f, c.dir, 25, 0.3, "fallen")
		if not g then return A.refund(c, "No fallen friend there.") end
		local back = -away(c, g)
		A.dash(c.f, away(c, g), A.gap(c.f, g), { time = 0.35 })
		A.later(0.45, function()
			A.dash(c.f, back, 15, { time = 0.5 })
			A.toss(g, back, 15, 4)
		end)
	end }
	D.CounterTackle = { now = true, stay = 1, act = function(c) A.wait(c, 1, function(by)
		A.dash(c.f, away(c, by), A.gap(c.f, by), { time = 0.2 })
		second(c, by, 0.3, { damage = c.def.damage, poise = c.def.poise, react = "down" })
	end) end }
	D.FeatherAndStone = { s = "line", r = 9, w = 5, lunge = 10, leap = 26, react = "stagger", body = "Heavy" }
	D.SmokeAndTeeth = { act = function(c)
		A.mod(c.f, c.id, 1.5, { good = true, veil = 0, attr = "Veil", value = 0, nextBlow = true, count = 1, damage = 6 })
	end }

	return { ById = D }
end
