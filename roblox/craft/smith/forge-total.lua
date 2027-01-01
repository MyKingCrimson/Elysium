-- Temper: the multiplier a run of perfect strikes builds
function D.temperOf(streak)
	local R = C.Smithing.Minigame.Rhythm
	if not R then return 1 end
	if streak < R.TemperFrom then return 1 end
	return math.min(R.TemperMax, 1 + R.TemperStep * (streak - R.TemperFrom + 1))
end

-- total score 0..100 from the recorded inputs
-- Rhythm runs also return parts.tally: the lines that add up to the score, in order
-- { label, value, kind }, kind = "add" | "mult" | "master"
function D.forgeScore(plan, inputs)
	local M = C.Smithing.Minigame
	local presses = inputs.presses or {}
	local h, _, info = D.hammerScore(plan, inputs.hits or {}, presses)
	if not plan.rhythm then
		if plan.jewel then return h * 100, { hammer = h } end
		local heat = D.heatScore(plan, presses)
		local q = D.quenchScore(plan, inputs.release)
		if #plan.beats == 0 then -- smelt run: heat and quench share the weight
			local w = M.Heat.Weight + M.Quench.Weight
			return (heat * M.Heat.Weight + q * M.Quench.Weight) / w * 100, { heat = heat, quench = q }
		end
		local total = heat * M.Heat.Weight + h * M.Hammer.Weight + q * M.Quench.Weight
		return total * 100, { heat = heat, hammer = h, quench = q }
	end
	local R = M.Rhythm
	local heat = plan.heat and D.heatScore(plan, presses) or nil
	local q = plan.quench and D.quenchScore(plan, inputs.release) or nil
	local nb = #plan.beats
	-- the weights of the acts this run has, out of 100
	local wHeat = heat and M.Heat.Weight or 0
	local wHammer = nb > 0 and M.Hammer.Weight or 0
	local wQ = q and M.Quench.Weight or 0
	local wAll = math.max(1e-6, wHeat + wHammer + wQ)
	local lines = {}
	local sum = 0
	local function add(label, v, kind)
		v = math.floor(v + 0.5)
		table.insert(lines, { label, v, kind or "add" })
		sum += v
	end
	if heat then add("Heat held", heat * wHeat / wAll * 100) end
	if nb > 0 then
		local per = wHammer / wAll * 100 / nb
		add(("Strikes  %d"):format(info.lightN), info.light * per)
		if info.heavyN > 0 then add(("Heavy blows  %d"):format(info.heavyN), info.heavy * per) end
	end
	if q then add("Quench", q * wQ / wAll * 100) end
	local base = sum
	local temper = D.temperOf(info.best)
	local score = base
	if temper > 1.0001 and base < 100 then
		score = math.min(100, math.floor(base * temper + 0.5))
		if score > base then table.insert(lines, { ("Temper  x%.2f"):format(temper), score - base, "mult" }) end
	end
	if info.master > 0 then
		local bonus = math.min(R.MasterstrokeMax, info.master * R.MasterstrokeBonus)
		local before = score
		score = math.min(100, score + bonus)
		if score > before then table.insert(lines, { info.master > 1 and ("Masterstroke  x%d"):format(info.master) or "Masterstroke", score - before, "master" }) end
	end
	local parts = { heat = heat, hammer = nb > 0 and h or nil, quench = q, tally = lines, temper = temper, best = info.best, master = info.master, perfects = info.perfects, beats = nb }
	return score, parts
end
