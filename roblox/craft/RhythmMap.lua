-- Elysium: Ringbearers — crafting rhythm minigame: map generation and scoring (shared)
-- Put this ModuleScript in ReplicatedStorage.Craft, named "RhythmMap".
--
-- Mechanics are inspired by rhythm-circle games (hit circles with closing
-- approach rings, sliders, spinners); no assets or names are borrowed.
--
-- The server picks a seed; both sides build the same map from it
-- (RhythmMap.build(seed, params)). The client plays it and returns only raw
-- input: press times and positions, release times, and cursor samples while a
-- slider or spinner is live. The server re-scores those with RhythmMap.score,
-- drops impossible input and rejects spam.
--
-- Field coordinates: x in [0, ASPECT], y in [0, 1] (units of the field's height).

local Craft = script.Parent
local R = require(Craft:WaitForChild("RecipeConfig"))
local Rh = R.Rhythm

local M = { ASPECT = 4 / 3, SAMPLE_RATE = 30, EXPECT_RATE = 18 }

local function dist(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

---------------------------------------------------------------------------
-- Map
---------------------------------------------------------------------------
-- Rhythm: notes sit on a steady beat in 4-beat bars, picked from patterns
-- (on the beat only until HalfBeatsFrom; two bars often repeat, like a
-- phrase). Space: the jump to the next note grows with the time to it, the
-- path flows (gentle turns, bounces off the edges) and a note never lands on
-- or near another one that is on screen at the same time.

-- bar patterns: a number is a circle at that beat; { at, len } is a slider
local ON_BEAT = {
	[1] = { { 0 } },
	[2] = { { 0, 2 }, { 0, 3 }, { 0, 1 } },
	[3] = { { 0, 1, 2 }, { 0, 2, 3 }, { 0, 1, 3 } },
	[4] = { { 0, 1, 2, 3 } },
}
local HALF = {
	[5] = { { 0, 1, 1.5, 2, 3 }, { 0, 0.5, 1, 2, 3 }, { 0, 1, 2, 2.5, 3 } },
	[6] = { { 0, 0.5, 1, 2, 2.5, 3 }, { 0, 1, 1.5, 2, 2.5, 3 }, { 0, 0.5, 1, 1.5, 2, 3 } },
}
local SLIDER_BARS = {
	{ { 0, 1 }, 2, 3 }, { 0, { 1, 1 }, 3 }, { { 0, 1 }, { 2, 1 } }, -- one-beat slides
	{ { 0, 2 }, 3 }, { 0, { 1, 2 } }, -- two-beat slides
}
M.Patterns = { onBeat = ON_BEAT, half = HALF, sliders = SLIDER_BARS }

-- params = Recipes.rhythmParams(difficulty)
function M.build(seed, params)
	local rng = Random.new(seed)
	local A = M.ASPECT
	local beat = 60 / params.bpm
	local length = params.seconds
	local r = params.radius
	local margin = r + 0.05
	local minSep = r * (Rh.MinSeparation or 2.4)
	local maxJump = math.max(minSep, Rh.MaxJump or 0.45)
	local lead = Rh.LeadIn + (params.countIn or 0) * beat -- the first note's time
	local endT = length - 0.6
	local notes = {}
	local x, y = A / 2, 0.5
	local ang = rng:NextNumber() * math.pi * 2

	-- the closest any note still on screen at time t comes to (px, py)
	local function crowd(px, py, t)
		local best = math.huge
		for i = #notes, 1, -1 do
			local n = notes[i]
			if (n.t2 or n.t) < t - params.approach - 0.15 then break end
			if n.kind ~= "spinner" then
				best = math.min(best, dist(px, py, n.x, n.y))
				if n.path then
					for k = 2, #n.path do
						local a, b = n.path[k - 1], n.path[k]
						for f = 0.25, 1, 0.25 do
							best = math.min(best, dist(px, py, a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f))
						end
					end
				end
			end
		end
		return best
	end
	local function inside(px, py)
		return px >= margin and px <= A - margin and py >= margin and py <= 1 - margin
	end
	local TRIES = { 0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6, 2.0, -2.0, 2.4, -2.4, 2.8, -2.8, math.pi }
	-- the next note, gapBeats after the last one: returns x, y
	local function place(t, gapBeats)
		if #notes == 0 then return x, y end
		local want = math.clamp(params.spacing * gapBeats, minSep, maxJump)
		ang += (rng:NextNumber() * 2 - 1) * 0.9
		local bestX, bestY, bestScore, bestA
		for _, da in ipairs(TRIES) do
			for _, k in ipairs({ 1, 0.8, 1.25, 1.6 }) do
				local a = ang + da
				local d = math.clamp(want * k, minSep, maxJump)
				local nx, ny = x + math.cos(a) * d, y + math.sin(a) * d
				if inside(nx, ny) then
					local c = crowd(nx, ny, t)
					if c >= minSep then return nx, ny, a end
					if not bestScore or c > bestScore then bestX, bestY, bestScore, bestA = nx, ny, c, a end
				end
			end
		end
		-- crowded: search the whole reachable area for the clearest spot
		for gx = margin, A - margin, 0.04 do
			for gy = margin, 1 - margin, 0.04 do
				local d = dist(x, y, gx, gy)
				if d >= minSep and d <= maxJump then
					local c = crowd(gx, gy, t)
					if not bestScore or c > bestScore then
						bestX, bestY, bestScore, bestA = gx, gy, c, math.atan2(gy - y, gx - x)
					end
					if c >= minSep then return gx, gy, bestA end
				end
			end
		end
		if bestX then return bestX, bestY, bestA end
		return math.clamp(x, margin, A - margin), math.clamp(y, margin, 1 - margin), ang
	end
	-- a slider path from (hx, hy): one or two straight runs
	local function path(hx, hy, t, beats)
		local segs = (beats >= 2 and rng:NextNumber() < 0.6) and 2 or 1
		local len = params.sliderLength * (beats >= 2 and 1 or 0.7)
		local best, bestScore
		for _, da in ipairs(TRIES) do
			local a2 = ang + da
			local pts = { { hx, hy } }
			local px, py = hx, hy
			local ok = true
			local turn = (rng:NextNumber() < 0.5 and -1 or 1) * (0.6 + rng:NextNumber() * 0.5)
			for _ = 1, segs do
				local nx, ny = px + math.cos(a2) * len / segs, py + math.sin(a2) * len / segs
				if not inside(nx, ny) then ok = false break end
				table.insert(pts, { nx, ny })
				px, py = nx, ny
				a2 += turn
			end
			if ok then
				local c = math.huge
				for k = 2, #pts do c = math.min(c, crowd(pts[k][1], pts[k][2], t)) end
				if c >= minSep then return pts, a2 end
				if not bestScore or c > bestScore then best, bestScore = { pts, a2 }, c end
			end
		end
		if best then return best[1], best[2] end
		return { { hx, hy }, { math.clamp(hx + len, margin, A - margin), hy } }, ang
	end

	-- spinners go at the start of bars spread through the run
	local barLen = 4 * beat
	local totalBars = math.max(1, math.floor((endT - lead) / barLen))
	local spinBar = {}
	for i = 1, params.spinnerCount or 0 do
		local b = math.max(2, math.floor(totalBars * i / (params.spinnerCount + 1)))
		spinBar[b] = true
	end
	local target = params.density * 4
	local maxCount = params.halfBeats and 6 or 4
	local lastPattern
	local bar = 0
	local lastEnd = nil
	while true do
		local t0 = lead + bar * barLen
		if t0 > endT then break end
		if spinBar[bar] then
			local beats = math.max(3, math.floor(params.spinnerBeats + 0.5))
			local t2 = t0 + beats * beat
			if t2 <= length - 0.4 then
				table.insert(notes, { kind = "spinner", t = t0, t2 = t2, x = A / 2, y = 0.5 })
				x, y = A / 2, 0.5
				lastEnd = t2
				bar += math.ceil((beats + 1) / 4)
				continue
			end
		end
		-- the bar's pattern: sometimes a slide, often the last bar again (a phrase)
		local pattern
		if params.sliders and rng:NextNumber() < params.sliderShare * 1.8 then
			local pool = {}
			for _, pat in ipairs(SLIDER_BARS) do
				local longest = 0
				for _, e in ipairs(pat) do if type(e) == "table" then longest = math.max(longest, e[2]) end end
				if longest <= math.floor(params.sliderBeats + 0.5) then table.insert(pool, pat) end
			end
			pattern = pool[rng:NextInteger(1, #pool)]
		elseif lastPattern and bar % 2 == 1 and rng:NextNumber() < 0.6 then
			pattern = lastPattern
		else
			local n = math.floor(target) + (rng:NextNumber() < target - math.floor(target) and 1 or 0)
			n = math.clamp(n, 1, maxCount)
			local pool = ON_BEAT[n] or HALF[n]
			pattern = pool[rng:NextInteger(1, #pool)]
			lastPattern = pattern
		end
		for _, e in ipairs(pattern) do
			local at, len = e, nil
			if type(e) == "table" then at, len = e[1], e[2] end
			local t = t0 + at * beat
			if t > endT then break end
			local t2 = len and (t + len * beat)
			if t2 and t2 > length - 0.4 then t2, len = nil, nil end
			local gap = lastEnd and (t - lastEnd) / beat or 1
			local nx, ny, na = place(t, math.max(0.5, gap))
			x, y = nx, ny
			if na then ang = na end
			if len then
				local pts, a2 = path(x, y, t, len)
				table.insert(notes, { kind = "slider", t = t, t2 = t2, x = x, y = y, path = pts })
				x, y = pts[#pts][1], pts[#pts][2]
				ang = a2
				lastEnd = t2
			else
				table.insert(notes, { kind = "circle", t = t, x = x, y = y })
				lastEnd = t
			end
		end
		bar += 1
	end
	for i, n in ipairs(notes) do n.i = i end
	return {
		seed = seed, params = params, notes = notes, length = length, beat = beat,
		bpm = params.bpm, radius = r, lead = lead, countIn = params.countIn or 0,
	}
end

-- position of a slider's ball at time t (linear along the path's length)
function M.ballAt(note, t)
	local path = note.path
	local u = math.clamp((t - note.t) / (note.t2 - note.t), 0, 1)
	local total, lens = 0, {}
	for i = 2, #path do
		lens[i] = dist(path[i - 1][1], path[i - 1][2], path[i][1], path[i][2])
		total += lens[i]
	end
	local want = u * total
	for i = 2, #path do
		if want <= lens[i] or i == #path then
			local f = lens[i] > 0 and math.clamp(want / lens[i], 0, 1) or 1
			return path[i - 1][1] + (path[i][1] - path[i - 1][1]) * f, path[i - 1][2] + (path[i][2] - path[i - 1][2]) * f
		end
		want -= lens[i]
	end
	return path[#path][1], path[#path][2]
end

-- judgement for a timing error (seconds)
function M.judge(params, err)
	err = math.abs(err)
	if err <= params.perfect then return "Perfect" end
	if err <= params.great then return "Great" end
	if err <= params.good then return "Good" end
	return "Miss"
end

local DOWN = { Perfect = "Great", Great = "Good", Good = "Miss", Miss = "Miss" }
M.Down = DOWN

---------------------------------------------------------------------------
-- Input cleaning (server)
---------------------------------------------------------------------------
local function num(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end

-- returns clean input and a count of impossible entries dropped
function M.clean(map, raw)
	raw = type(raw) == "table" and raw or {}
	local A = M.ASPECT
	local L = map.length + 1
	local bad = 0
	local presses, releases, samples = {}, {}, {}
	if type(raw.presses) == "table" then
		for i = 1, math.min(#raw.presses, #map.notes * Rh.MaxClicksPerNote + 40) do
			local p = raw.presses[i]
			if type(p) == "table" and num(p[1]) and num(p[2]) and num(p[3]) and p[1] >= 0 and p[1] <= L
				and p[2] >= -0.05 and p[2] <= A + 0.05 and p[3] >= -0.05 and p[3] <= 1.05 then
				table.insert(presses, { p[1], p[2], p[3] })
			else
				bad += 1
			end
		end
	end
	table.sort(presses, function(a, b) return a[1] < b[1] end)
	-- clicks closer together than a finger can manage are impossible
	local kept, last = {}, -1
	for _, p in ipairs(presses) do
		if p[1] - last >= Rh.MinClickGap then
			table.insert(kept, p)
			last = p[1]
		else
			bad += 1
		end
	end
	presses = kept
	if type(raw.releases) == "table" then
		for i = 1, math.min(#raw.releases, #presses + 4) do
			local t = raw.releases[i]
			if num(t) and t >= 0 and t <= L then table.insert(releases, t) else bad += 1 end
		end
	end
	table.sort(releases)
	if type(raw.samples) == "table" then
		for i = 1, math.min(#raw.samples, Rh.MaxSamples) do
			local s = raw.samples[i]
			if type(s) == "table" and num(s[1]) and num(s[2]) and num(s[3]) and s[1] >= 0 and s[1] <= L then
				table.insert(samples, { s[1], math.clamp(s[2], 0, A), math.clamp(s[3], 0, 1) })
			else
				bad += 1
			end
		end
	end
	table.sort(samples, function(a, b) return a[1] < b[1] end)
	return { presses = presses, releases = releases, samples = samples, spam = type(raw.presses) == "table" and #raw.presses > #map.notes * Rh.MaxClicksPerNote + 40 }, bad
end

-- was the button held at time t (a press before t with no release in between)
local function heldAt(input, t)
	local lastPress
	for _, p in ipairs(input.presses) do
		if p[1] <= t then lastPress = p[1] else break end
	end
	if not lastPress then return false end
	for _, r in ipairs(input.releases) do
		if r > lastPress and r <= t then return false end
	end
	return true
end
M.heldAt = heldAt

---------------------------------------------------------------------------
-- Scoring (server authoritative; the client runs it for the end screen too)
-- returns result { score 0-100, accuracy 0-1, maxCombo, counts, judgements } or nil, reason
---------------------------------------------------------------------------
function M.score(map, input)
	local p = map.params
	local hitR = map.radius * Rh.HitSlack
	if input.spam then return nil, "spam" end
	if #input.presses > #map.notes * Rh.MaxClicksPerNote + 20 then return nil, "spam" end
	local used = {}
	local judgements, errs = {}, {}
	local counts = { Perfect = 0, Great = 0, Good = 0, Miss = 0 }
	local points, combo, maxCombo = 0, 0, 0
	local function award(j)
		judgements[#judgements + 1] = j
		counts[j] += 1
		points += Rh.Points[j]
		if j == "Miss" then combo = 0 else combo += 1 maxCombo = math.max(maxCombo, combo) end
	end
	local function headHit(n)
		local best, bi
		for i, c in ipairs(input.presses) do
			if not used[i] then
				local e = c[1] - n.t
				if e > p.good then break end
				if e >= -p.good and dist(c[2], c[3], n.x, n.y) <= hitR then
					if not best or math.abs(e) < math.abs(best) then best, bi = e, i end
				end
			end
		end
		if bi then used[bi] = true return best end
		return nil
	end
	for _, n in ipairs(map.notes) do
		if n.kind == "circle" then
			local e = headHit(n)
			if e then
				errs[#errs + 1] = e
				award(M.judge(p, e))
			else
				award("Miss")
			end
		elseif n.kind == "slider" then
			local e = headHit(n)
			local head = e and M.judge(p, e) or "Miss"
			if e then errs[#errs + 1] = e end
			-- follow: samples while held, within the follow radius of the ball
			local dur = n.t2 - n.t
			local expect = math.max(1, math.floor(dur * M.EXPECT_RATE))
			local inside = 0
			for _, s in ipairs(input.samples) do
				if s[1] >= n.t and s[1] <= n.t2 and heldAt(input, s[1]) then
					local bx, by = M.ballAt(n, s[1])
					if dist(s[2], s[3], bx, by) <= map.radius * Rh.FollowRadius then inside += 1 end
				end
			end
			local follow = math.min(1, inside / expect)
			local j
			if head == "Miss" then
				j = follow >= Rh.FollowGreat and "Good" or "Miss" -- caught late but followed: a Good
			elseif follow >= Rh.FollowGreat then
				j = head
			elseif follow >= Rh.FollowGood then
				j = DOWN[head]
			else
				j = "Miss"
			end
			award(j)
		elseif n.kind == "spinner" then
			local cx, cy = M.ASPECT / 2, 0.5
			local total, lastA, lastT = 0, nil, nil
			for _, s in ipairs(input.samples) do
				if s[1] >= n.t and s[1] <= n.t2 and heldAt(input, s[1]) then
					local a = math.atan2(s[3] - cy, s[2] - cx)
					if lastA then
						local d = a - lastA
						if d > math.pi then d -= 2 * math.pi elseif d < -math.pi then d += 2 * math.pi end
						local dt = math.max(1e-3, s[1] - lastT)
						-- faster than a hand can spin: impossible, not counted
						if math.abs(d) / dt <= Rh.MaxSpinRate * 2 * math.pi then total += math.abs(d) end
					end
					lastA, lastT = a, s[1]
				else
					lastA = nil
				end
			end
			local need = p.spinRate * (n.t2 - n.t)
			local ratio = (total / (2 * math.pi)) / math.max(0.5, need)
			award(ratio >= 1 and "Perfect" or (ratio >= 0.75 and "Great" or (ratio >= 0.5 and "Good" or "Miss")))
		end
	end
	local N = math.max(1, #map.notes)
	local accuracy = points / (Rh.Points.Perfect * N)
	local score = (accuracy ^ (Rh.AccuracyCurve or 1)) * Rh.AccuracyWeight + (maxCombo / N) * Rh.ComboWeight
	-- machine-perfect input: every judged press within a few ms of its note
	local robotic = #errs >= 8
	for _, e in ipairs(errs) do
		if math.abs(e) > Rh.RoboticWindow then robotic = false break end
	end
	if robotic then score = math.min(score, Rh.RoboticCap) end
	return {
		score = math.clamp(score, 0, 100), accuracy = accuracy, maxCombo = maxCombo, notes = N,
		counts = counts, judgements = judgements, robotic = robotic,
	}
end

return M
