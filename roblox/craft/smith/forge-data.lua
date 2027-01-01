-- plan(seed, hits, jewel, crit) -> the run's timeline (seconds from the start)
-- [SmithJuice] with C.Smithing.Minigame.Rhythm the hammer act keeps the anvil's time:
-- even beats that quicken as the piece takes shape (Stride), a heavy blow every third
-- or fourth beat and on the last, and a Masterstroke chance (crit) rolled per beat.
function D.forgePlan(seed, hits, jewel, crit)
	local M = C.Smithing.Minigame
	local R = M.Rhythm
	local rng = Random.new(seed)
	local plan = { seed = seed, jewel = jewel, rhythm = R ~= nil }
	local t = 0
	if not jewel then
		plan.heat = { t0 = 0, t1 = M.Heat.Seconds, phase = rng:NextNumber() * math.pi * 2, speed = M.Heat.BandSpeed * (0.85 + rng:NextNumber() * 0.3) }
		t = M.Heat.Seconds
	end
	plan.beats = {}
	local start = t + M.Hammer.Lead
	if R then
		local every = rng:NextInteger(R.HeavyEvery[1], R.HeavyEvery[2])
		local bt = start
		for i = 1, hits do
			local heavy = hits > 1 and (i == hits or (hits - i) % every == 0)
			plan.beats[i] = { t = bt, x = heavy and 1 or 0.5, heavy = heavy, ms = rng:NextNumber() < math.clamp(crit or 0, 0, 1) }
			local u = hits > 1 and i / (hits - 1) or 0
			bt += M.Hammer.Interval * (1 - R.Stride * math.min(1, u)) * (heavy and R.HeavyGap or 1)
		end
	else
		for i = 1, hits do
			plan.beats[i] = { t = start + (i - 1) * M.Hammer.Interval * (0.9 + rng:NextNumber() * 0.2), x = 0.15 + rng:NextNumber() * 0.7 }
		end
	end
	-- hits = 0: a smelt (furnace) run, heat then quench with no hammer phase
	if hits > 0 then t = plan.beats[hits].t + M.Hammer.Interval end
	if not jewel then
		plan.quench = { t0 = t + 0.5, sweep = M.Quench.SweepSeconds, target = 0.55 + rng:NextNumber() * 0.35 }
		t = plan.quench.t0 + plan.quench.sweep
	end
	plan.length = t
	return plan
end

-- [SmithJuice] the Masterstroke chance: the same curve as a mining critical, by Smithing level
function D.masterstrokeChance(level)
	local R = C.Smithing.Minigame.Rhythm
	if not R then return 0 end
	return D.critChance and D.critChance(level, 0) or R.MasterstrokeChance
end
