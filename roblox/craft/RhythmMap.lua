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
-- params = Recipes.rhythmParams(difficulty)
function M.build(seed, params)
	local rng = Random.new(seed)
	local A = M.ASPECT
	local beat = 60 / params.bpm
	local length = params.seconds
	local r = params.radius
	local margin = r + 0.06
	local notes = {}
	local x, y = A / 2, 0.5
	local ang = rng:NextNumber() * math.pi * 2
	local function step()
		ang += (rng:NextNumber() * 2 - 1) * 1.25
		local d = params.spacing * (0.8 + rng:NextNumber() * 0.4)
		for _ = 1, 8 do
			local nx, ny = x + math.cos(ang) * d, y + math.sin(ang) * d
			if nx >= margin and nx <= A - margin and ny >= margin and ny <= 1 - margin then
				x, y = nx, ny
				return
			end
			ang += math.pi * (0.5 + rng:NextNumber() * 0.5) -- turn away from the edge
		end
		x, y = math.clamp(x, margin, A - margin), math.clamp(y, margin, 1 - margin)
	end
	-- where spinners go (in beats from the lead-in), spaced through the run
	local totalBeats = math.floor((length - Rh.LeadIn - 0.6) / beat)
	local spinAt = {}
	for i = 1, params.spinnerCount do
		spinAt[math.floor(totalBeats * i / (params.spinnerCount + 1))] = true
	end
	-- mean step between notes = 1 / density beats, on a half-beat grid
	local meanStep = 1 / params.density
	local lo = math.max(0.5, math.floor(meanStep * 2) / 2)
	local hi = lo + 0.5
	local fracHi = math.clamp((meanStep - lo) / 0.5, 0, 1)
	local b = 0 -- beats since the lead-in
	local combo = 0
	while true do
		local t = Rh.LeadIn + b * beat
		if t > length - 0.6 then break end
		-- a spinner whose slot has come
		local spinNow
		for at in pairs(spinAt) do if b >= at then spinNow = at break end end
		if spinNow then
			spinAt[spinNow] = nil
			local beats = math.floor(params.spinnerBeats + 0.5)
			local t2 = t + beats * beat
			if t2 <= length - 0.4 then
				table.insert(notes, { kind = "spinner", t = t, t2 = t2, x = A / 2, y = 0.5 })
				b += beats + 1
				x, y = A / 2, 0.5
				continue
			end
		end
		combo += 1
		step()
		if params.sliders and rng:NextNumber() < params.sliderShare then
			local beats = math.max(1, math.floor(params.sliderBeats * 2 + 0.5) / 2)
			local t2 = t + beats * beat
			if t2 <= length - 0.4 then
				-- a path of one or two straight runs from the head
				local path = { { x, y } }
				local segs = rng:NextNumber() < 0.5 and 1 or 2
				local px, py = x, y
				local a2 = ang + (rng:NextNumber() * 2 - 1) * 1.0
				for _ = 1, segs do
					local d = params.sliderLength / segs
					local nx, ny = px + math.cos(a2) * d, py + math.sin(a2) * d
					if nx < margin or nx > A - margin then a2 = math.pi - a2 nx = px + math.cos(a2) * d end
					if ny < margin or ny > 1 - margin then a2 = -a2 ny = py + math.sin(a2) * d end
					nx, ny = math.clamp(nx, margin, A - margin), math.clamp(ny, margin, 1 - margin)
					table.insert(path, { nx, ny })
					px, py = nx, ny
					a2 += (rng:NextNumber() * 2 - 1) * 1.4
				end
				table.insert(notes, { kind = "slider", t = t, t2 = t2, x = x, y = y, path = path })
				x, y = px, py
				b += beats + (rng:NextNumber() < fracHi and hi or lo)
				continue
			end
		end
		table.insert(notes, { kind = "circle", t = t, x = x, y = y })
		b += (rng:NextNumber() < fracHi) and hi or lo
	end
	for i, n in ipairs(notes) do n.i = i end
	return {
		seed = seed, params = params, notes = notes, length = length, beat = beat,
		bpm = params.bpm, radius = r,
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
