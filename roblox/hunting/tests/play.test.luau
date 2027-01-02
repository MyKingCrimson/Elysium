-- whole hunts played in numbers: where the seconds go, and how many of them ask nothing of the player. Run: tests/run.py play
-- "asks" = a second in which the player has something to decide or to time; walking along is none
local C, R = require({ __mod = "HuntConfig" }), require({ __mod = "HuntRules" })
local rng = Random.new(11)
local WALK, RUN = 16, 20 -- studs/s
local ORDER = { "wait", "first sign", "trail", "stalk", "shot", "second chance", "fight", "walk to it", "seam" }
local ASKS = { stalk = true, shot = true, fight = true, seam = true }
local FIGHT = { Boar = 9, Wolf = 9, Bear = 16 }
local function between(r) return rng:NextNumber(r[1], r[2]) end

local function one(id, level, known, skill)
	local T, S = C.Trail, C.Stalk
	local p, asks = {}, 0
	local function add(k, s, asked) p[k] = (p[k] or 0) + s if asked == nil and ASKS[k] then asks += s elseif asked then asks += asked end end
	local two = T.Pair ~= nil
	add("wait", between(T.NextWait))
	add("first sign", between(T.First) / RUN, two and between(T.First) / RUN or 0) -- two trails: which one?
	local rank = R.rank(level)
	for _ = 1, R.signs(known, nil) - 1 do
		add("trail", between(T.Leg) / RUN + 1, 1)
		if rng:NextNumber() > 0.75 + skill * 0.2 then add("trail", 5) end
	end
	local dist = between(T.Quarry)
	local function stalk(k, tired) -- you walk while it feeds and stand while it listens
		repeat
			local feed = R.feed(rng, rank, false) * tired
			dist -= WALK * feed * 0.7
			add(k, feed + S.Ranks[rank].tell + between(S.Listen), 0)
			asks += k == "stalk" and feed + 2 or feed
		until dist <= 26
	end
	stalk("stalk", 1)
	add("shot", 1.6)
	if rng:NextNumber() > 0.6 + skill * 0.3 then
		local leg = between(T.FreshLeg) / RUN
		add("second chance", S.Bolt + leg, T.Heels and leg or 0)
		local ran = T.Heels ~= nil and rng:NextNumber() < 0.8
		dist = between(ran and T.WindedQuarry or T.Quarry)
		stalk("second chance", ran and T.WindedFeed or 1)
		add("second chance", 1.6, 1.6)
	end
	if FIGHT[id] then add("fight", FIGHT[id]) end
	add("walk to it", math.max(dist, 14) / RUN + 0.5)
	local beat = C.Seam.Beat[1] + C.Seam.Beat[2] * 1.5
	add("seam", C.Seam.Lead + beat * C.Seam.Points + 0.35)
	return p, asks
end
for _, w in { { "new, hare", "Hare", 3, 2, 0.3 }, { "middle, deer", "Deer", 30, 30, 0.5 }, { "skilled, bear", "Bear", 90, 60, 0.9 } } do
	local sum, total, asked = {}, 0, 0
	for _ = 1, 3000 do
		local p, a = one(w[2], w[3], w[4], w[5])
		for k, v in p do sum[k] = (sum[k] or 0) + v / 3000 total += v / 3000 end
		asked += a / 3000
	end
	local out = {}
	for _, k in ORDER do if sum[k] then table.insert(out, ("%s %.1f"):format(k, sum[k])) end end
	print(("%s: %.0f s, nothing to do for %.0f s (%d%%): %s"):format(w[1], total, total - asked, (total - asked) / total * 100, table.concat(out, ", ")))
end
-- the rarest coat: hunts of a deer until the first and the third, at hours as they come
local weather = { "Clear", "Clear", "Clear", "Clear", "Rain", "Fog" }
local wait, n = {}, 60
for _ = 1, n do
	local b, hunts, found = R.book(nil), 0, 0
	while found < 3 and hunts < 20000 do
		hunts += 1
		local w = { hour = rng:NextNumber(0, 24), weather = weather[rng:NextInteger(1, 6)], fullMoon = rng:NextNumber() < 0.06 }
		local coat = R.taleOut and R.taleOut(b, "Deer", w) and 3 or R.coat(rng, "Deer", w, b.dry)
		local h = { id = "Deer", size = 0.5, rank = 1, tracked = true, faults = 0, spooked = rng:NextNumber() < 0.3 and 1 or 0, coat = coat, shot = { word = "clean", dist = 30, unaware = true }, seam = { clean = 3, hit = 2 }, chain = 1 }
		R.write(b, h)
		if coat == 3 then found += 1 wait[found] = (wait[found] or 0) + hunts / n end
	end
end
print(("the white stag: the first after %.0f hunts of deer, the third after %.0f"):format(wait[1] or -1, wait[3] or -1))
