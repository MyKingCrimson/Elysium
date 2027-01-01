-- the sums of a hunt, and how long level 100 takes
local pass, fail = 0, 0
local function check(name, ok, detail) if ok then pass += 1 else fail += 1 print("FAIL", name, detail) end end
local C, R = require({ __mod = "HuntConfig" }), require({ __mod = "HuntRules" })
local rng = Random.new(7)
local function near(a, b) return math.abs(a - b) < 1e-6 end

check("ring: closes at one period", near(R.ringOff(1, 1), 0) and near(R.ringOff(2.1, 1), 0.1))
check("ring: an early release never counts as a close", R.ringOff(0.1, 1) > 0.8)
local bow = C.Bows.HuntingBow
check("nearer = wider", R.window(15, bow, 1) > R.window(60, bow, 1) and R.window(200, bow, 1) > 0)
check("judge", R.judge(0.01, 0.1, 0.5) == "clean" and R.judge(0.08, 0.1, 0.5) == "hit" and R.judge(0.2, 0.1, 0.5) == "miss")
check("prey falls to a hit", R.damage("hit", false, true, 60, 60, bow) >= 60)
check("a fighter loses a share, never all of it", R.damage("clean", true, false, 140, 140, bow) < 140 and R.damage("clean", false, false, 320, 320, bow) < 30)
check("signs", R.signs(0, nil) == 3 and R.signs(99, nil) == 2 and R.signs(0, 3) == 4)
for _ = 1, 300 do
	local lines, truth = R.lines(rng, 1, 50), 0
	for _, l in ipairs(lines) do if l[3] then truth += 1 end end
	assert(truth == 1 and #lines >= 2 and #lines <= 3)
end
check("alarm: standing still is safe while it listens", R.alarm("listen", 1, 30, 1) == nil)
check("alarm: a slow line costs nothing", R.alarm("listen", 0.2, 30, 16) == nil)
check("alarm: walking while it listens", R.alarm("listen", 0.6, 30, 16) == "gone")
check("alarm: walking while it feeds", R.alarm("feed", 1, 30, 16) == nil and R.alarm("feed", 1, 30, 25) == "rise")
check("alarm: too close", R.alarm("feed", 1, 5, 0) == "gone")
check("alarm: grass hides, brambles tell", R.alarm("listen", 1, 60, 16, 1.9) == nil and R.alarm("listen", 1, 90, 16, 0.5) == "gone")
check("wind", R.downwind(0, 10, 0) and not R.downwind(180, 10, 0))
local function hunt(o) local h = { id = "Deer", size = 0.5, rank = 1, tracked = true, faults = 0, spooked = 0, shot = { word = "clean", dist = 30, unaware = true }, seam = { clean = 3, hit = 2 }, chain = 1 } for k, v in pairs(o or {}) do h[k] = v end return h end
local _, good, g1 = R.count(hunt())
local _, top, g2 = R.count(hunt({ seam = { clean = 5, hit = 0 }, chain = 3, shot = { word = "clean", dist = 14, unaware = true } }))
local lines, low, g3 = R.count({ id = "Hare", size = 0.4, rank = 1, tracked = false, faults = 0, spooked = 0, seam = { clean = 0, hit = 0 }, chain = 0 })
check("count: doing nothing still gives a common hide", g3 == "common" and low < 45 and #lines > 0)
check("count: good work is superior, the best is a masterwork", g1 == "superior" and g2 == "masterwork", good .. " " .. top)
check("chain: one step down, never all", R.chain(3, false) == 2 and R.chain(0, false) == 0 and R.chain(3, true) == 3)
for id, sp in pairs(C.Species) do
	local sum, least = 0, 9
	for _, g in ipairs(sp.seam) do sum += g least = math.min(least, g) end
	check("seam: " .. id .. " is five beats, none too quick", #sp.seam == C.Seam.Points and math.abs(sum - 5) < 1e-6 and least >= 0.7, sum)
end
check("seam: the nearest point is meant", R.nearest(R.points("Deer"), 3.0) == 3 and R.nearest(R.points("Deer"), 99) == 5 and R.nearest(R.points("Deer"), -1) == 1)
check("signs: a deep print costs one more, never more than four", R.signs(99, nil, true) == 3 and R.signs(0, 3, true) == 4)
do -- the tale
	local b, fog, sun = R.book({ kinds = { Deer = { n = 4, best = 100, coats = 0 } } }), { hour = 12, weather = "Fog" }, { hour = 12, weather = "Clear" }
	check("tale: an old save has none", R.taleStage(b.kinds.Deer) == 0 and not R.taleOut(b, "Deer", fog))
	for _ = 1, C.Tale.First do R.tell(b.kinds.Deer, hunt({ spooked = 1 })) end
	check("tale: after enough hunts it has been seen, and walks at its hour only", R.taleStage(b.kinds.Deer) == 3 and R.taleOut(b, "Deer", fog) and not R.taleOut(b, "Deer", sun))
	R.tell(b.kinds.Deer, nil)
	check("tale: lost, it keeps away for a few hunts", R.taleStage(b.kinds.Deer) == 2 and b.kinds.Deer.tale == C.Tale.First - C.Tale.Slip)
	R.tell(b.kinds.Deer, nil)
	check("tale: lost by chance twice costs nothing more", b.kinds.Deer.tale == C.Tale.First - C.Tale.Slip)
	R.tell(b.kinds.Deer, hunt({ coat = 3 }))
	check("tale: found, the next takes longer", b.kinds.Deer.tale == 0 and R.taleNeed(b.kinds.Deer.found) == 2 * C.Tale.First and R.book(b).kinds.Deer.found == 1)
end
check("clean", R.clean(hunt()) and not R.clean(hunt({ spooked = 1 })) and not R.clean(hunt({ faults = 1 })))
local book = R.book({ chain = 99, dry = -4, kinds = { Deer = { n = 3, best = 0 / 0, coats = 44 }, Dragon = { n = 1 } }, ask = { id = "near", species = "Deer" } })
check("book: a broken save is mended", book.chain == 3 and book.dry == 0 and book.kinds.Deer.coats == 7 and book.kinds.Dragon == nil and book.ask == nil and book.kinds.Deer.best == 0)
book = R.book(nil)
local rec, fresh = R.write(book, hunt({ coat = 2 }))
check("book: a first coat is new, a first weight no record", fresh and not rec and R.hasCoat(book.kinds.Deer, 2) and not R.hasCoat(book.kinds.Deer, 1))
rec, fresh = R.write(book, hunt({ coat = 2, size = 0.9 }))
check("book: the second time it is not", not fresh and rec)
check("book: saved and read back the same", R.book(book).kinds.Deer.n == 2)
for _ = 1, 200 do
	local a = R.ask(rng, { "Hare", "Deer" }, nil)
	assert(#R.askWords(a, "Deer") > 5)
end
check("ask", R.meets({ id = "near", species = "Deer", v = 30 }, hunt()) and not R.meets({ id = "near", species = "Deer", v = 22 }, hunt()) and not R.meets({ id = "clean", species = "Hare" }, hunt()))

-- rare coats: how long until the first one
do
	local w, total, tries = { hour = 7, weather = "Clear", fullMoon = false }, 0, 400
	for _ = 1, tries do
		local dry = 0
		while not R.coat(rng, "Deer", w, dry) do dry += 1 end
		total += dry + 1
	end
	print(("first coat of a deer at dawn: after %.0f hunts on average"):format(total / tries))
end

-- level 1 to 100: a practised player, walking and running, with the faults people make
local K = { A = 300, B = 7, D = 4, speed = 1.3 }
local need, pts = { [1] = 0 }, 0
for l = 1, 99 do pts += math.floor(l + K.A * 2 ^ (l / K.B)) need[l + 1] = math.ceil(math.floor(pts / K.D) / K.speed) end
local KILL = { Hare = { 25, 1 }, Grouse = { 20, 1 }, Deer = { 50, 5 }, Boar = { 110, 15 }, Wolf = { 160, 25 }, Bear = { 350, 40 } }
local AROUND = 1.25 -- selling, mending, the way to other grounds
local function play(skill)
	local xp, level, secs, hunts, b, grades, longest, tales = 0, 1, 0, 0, R.book(nil), {}, 0, 0
	local marks = {}
	while level < 100 do
		local open = {}
		for id, k in pairs(KILL) do if k[2] <= level and C.Species[id].teach >= math.min(level, 100) then table.insert(open, id) end end
		local id = open[rng:NextInteger(1, #open)]
		local t = rng:NextNumber(C.Trail.NextWait[1], C.Trail.NextWait[2]) + 31 / 20 -- a trail shows, you walk to it
		local w = { hour = rng:NextNumber(0, 24), weather = "Clear", fullMoon = false }
		if b.ask and rng:NextNumber() < C.Trail.Pair.Want then id = b.ask.species end -- two trails: you take the one you are asked for
		local coat = R.taleOut(b, id, w) and 3 or R.coat(rng, id, w, b.dry)
		local deep = rng:NextNumber() < 0.2
		if coat == 3 then tales += 1 end
		local signs, faults, spooked = R.signs(b.kinds[id] and b.kinds[id].n or 0, coat, deep), 0, 0
		for _ = 1, signs - 1 do
			t += 34 / 18 + 1.5
			if rng:NextNumber() > 0.75 + skill * 0.2 then faults += 1 t += 5 end
		end
		local dist, unaware = 53, true
		local rank = R.rank(level)
		for _ = 1, 2 do -- the stalk: a stretch while it feeds, still while it listens
			local feed = R.feed(rng, rank, false)
			dist = math.max(14, dist - 16 * feed * 0.7)
			t += feed + 0.5 + rng:NextNumber(C.Stalk.Listen[1], C.Stalk.Listen[2])
		end
		if rng:NextNumber() > 0.7 + skill * 0.25 then spooked = 1 t += 13 end
		local off = math.abs(rng:NextNumber(-1, 1)) * (0.16 - 0.1 * skill)
		local word = R.judge(off, R.window(dist, bow, rank), C.Bow.CleanShare)
		t += 1.6
		if word == "miss" then spooked += 1 t += 13 word = "hit" end
		if spooked >= 2 then b.chain = R.chain(b.chain, false) secs += t hunts += 1 continue end
		local fights = id == "Boar" or id == "Wolf" or id == "Bear"
		if fights then t += id == "Bear" and 16 or 9 end
		t += dist / 18 + 6 + 3 -- over to it, the seam, the count
		local seam = { clean = 0, hit = 0 }
		for _ = 1, 5 do local x = rng:NextNumber() if x < 0.25 + skill * 0.5 then seam.clean += 1 elseif x < 0.9 then seam.hit += 1 end end
		local h = { id = id, size = deep and rng:NextNumber(C.Trail.Pair.Deep, 0.85) or R.size(rng), heels = spooked > 0, coat = coat, rank = rank, tracked = true, faults = faults, spooked = spooked, shot = { word = word, dist = dist, unaware = spooked == 0 }, seam = seam, chain = 0 }
		b.chain = R.chain(b.chain, R.clean(h))
		h.chain = b.chain
		local _, _, grade = R.count(h)
		grades[grade] = (grades[grade] or 0) + 1
		b.ask = b.ask or R.ask(rng, open, nil)
		local asked = R.meets(b.ask, h)
		if asked then b.ask = R.ask(rng, open, b.ask) end
		R.write(b, h)
		xp += R.xp(h, level, grade, asked) + KILL[id][1] * 2
		secs += t
		hunts += 1
		longest = math.max(longest, t)
		while level < 100 and xp >= need[level + 1] do level += 1 if level % 20 == 0 or level == 10 then marks[level] = secs * AROUND / 3600 end end
	end
	return secs * AROUND / 3600, hunts, grades, secs / hunts, marks, longest, tales
end
local worst, best = 1e9, 0
for _, skill in ipairs({ 0.2, 0.5, 0.9 }) do
	local hours, hunts, g, mean, marks, longest, tales = play(skill)
	local n = (g.common or 0) + (g.fine or 0) + (g.superior or 0) + (g.masterwork or 0)
	print(("skill %.1f: %.0f h to 100, %d hunts of %.0f s (longest %.0f); level 10 after %.1f h, 20 %.1f, 40 %.1f, 60 %.1f, 80 %.1f; common %d%% fine %d%% superior %d%% masterwork %d%%; rarest coats %d"):format(
		skill, hours, hunts, mean, longest, marks[10], marks[20], marks[40], marks[60], marks[80], (g.common or 0) / n * 100, (g.fine or 0) / n * 100, (g.superior or 0) / n * 100, (g.masterwork or 0) / n * 100, tales))
	if skill == 0.5 then check("about 80 hours to level 100", hours > 70 and hours < 92, hours) end
	check("a hunt is about a minute", mean > 35 and mean < 80, mean)
end
print(("%d passed, %d failed"):format(pass, fail))
if fail > 0 then error("failed") end
