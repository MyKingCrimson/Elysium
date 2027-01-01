-- [SmithJuice] the metal's temperature through the whole run, 30 steps a second:
-- the heat act as before, then it cools while you hammer unless you pump again
function D.metalTrack(plan, presses)
	local M = C.Smithing.Minigame
	local R = M.Rhythm
	local track, temp, t, dt = {}, M.Heat.Start, 0, 1 / 30
	local stop = plan.length + 0.5
	local n = 0
	while t < stop do
		local held = false
		for _, p in ipairs(presses or {}) do
			if t >= p[1] and t < p[2] then held = true break end
		end
		local fall = (plan.heat and t >= plan.heat.t1 and R) and R.Cool or M.Heat.Fall
		temp = math.clamp(temp + (held and M.Heat.Rise or -fall) * dt, 0, 1)
		n += 1
		track[n] = temp
		t += dt
	end
	return track
end
function D.metalAt(track, t)
	if not track or #track == 0 then return 1 end
	return track[math.clamp(math.floor(t * 30) + 1, 1, #track)]
end

-- hits = { {t, x}, ... } one per beat at most; returns score 0..1, per-beat marks and the detail
-- Rhythm runs: light beats ignore x; on a heavy beat x is how long it was held (1 = HoldFull seconds).
-- A strike while the metal is dull does nothing ("dull").
function D.hammerScore(plan, hits, presses)
	local M = C.Smithing.Minigame.Hammer
	local R = plan.rhythm and C.Smithing.Minigame.Rhythm
	if #plan.beats == 0 then return 0, {}, {} end
	local track = R and plan.heat and D.metalTrack(plan, presses)
	local total, marks = 0, {}
	local used = {}
	local info = { light = 0, heavy = 0, lightN = 0, heavyN = 0, streak = 0, best = 0, master = 0, perfects = 0 }
	for i, b in ipairs(plan.beats) do
		local best, bi
		for j, h in ipairs(hits) do
			if not used[j] then
				local e = math.abs(h[1] - b.t)
				if e <= M.Good and (not best or e < best) then best, bi = e, j end
			end
		end
		local mark = "miss"
		local s = 0
		if bi then
			used[bi] = true
			local timing = best <= M.Perfect and 1 or 0.6
			if R then
				local aim = 1
				if b.heavy and hits[bi][2] * R.HoldFull < R.HeavyHold then aim = R.WeakHeavy end
				s = timing * aim
				if track and D.metalAt(track, b.t) < R.Dull then
					s, mark = 0, "dull"
				else
					mark = (s >= 0.99 and "perfect") or (aim < 1 and "weak") or "good"
				end
			else
				local dx = math.abs(hits[bi][2] - b.x)
				local aim = dx <= M.MarkPerfect and 1 or (dx <= M.MarkGood and 0.6 or 0.15)
				s = timing * aim
				mark = (s >= 0.99 and "perfect") or (s >= 0.35 and "good") or "miss"
			end
		end
		marks[i] = mark
		total += s
		if R then
			if b.heavy then info.heavy += s info.heavyN += 1 else info.light += s info.lightN += 1 end
			if mark == "perfect" then
				info.perfects += 1
				info.streak += 1
				info.best = math.max(info.best, info.streak)
				if b.ms then info.master += 1 end
			else
				info.streak = 0
			end
		end
	end
	return total / #plan.beats, marks, info
end

