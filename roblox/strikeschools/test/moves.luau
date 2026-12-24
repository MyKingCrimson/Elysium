-- The real way of every weapon's blade (moves/moves.json): is what gets drawn one clean arc per cut, at any frame rate?
local M, StrikeFX, MOVES = ...
local vec = M.vec
local function at(p, t, c) -- p has 360 samples a second
	local x = math.clamp(t * 360, 0, #p - 1)
	local i = math.min(math.floor(x) + 1, #p - 1)
	local a, b, k = p[i], p[i + 1], x - (i - 1)
	return vec(a[c] + (b[c] - a[c]) * k, a[c + 1] + (b[c + 1] - a[c + 1]) * k, a[c + 2] + (b[c + 2] - a[c + 2]) * k)
end
-- how far the tip turns inside a cut, and how level it circles there
local function turnOf(tips, first, last)
	local turn = 0
	for i = first + 2, last do
		turn += math.deg(math.acos(math.clamp((tips[i] - tips[i - 1]).Unit:Dot((tips[i - 1] - tips[i - 2]).Unit), -1, 1)))
	end
	return turn
end
local bad = {}
for _, fps in { 30, 60, 144 } do
	local widest, widestRound, again, rounds, most = 0, 0, 0, 0, 0
	for _, m in MOVES do
		local peak = 0 -- as SwingWay.peak: the longest half frame, twice
		for i = 4, #m.p, 3 do peak = math.max(peak, (at(m.p, (i - 1) / 360, 4) - at(m.p, (i - 4) / 360, 4)).Magnitude * 2) end
		local path, cut, cuts, fastest, before = StrikeFX.newPath(), nil, {}, 0, nil
		for f = 0, math.floor((#m.p - 1) / 360 * fps) do
			local tip = at(m.p, f / fps, 4)
			local change = StrikeFX.follow(path, vec(0, 3.9, 0), tip, at(m.p, f / fps, 1), 1 / fps, 60 / fps, function(share)
				local t = (f - 1 + share) / fps
				return at(m.p, t, 1), at(m.p, t, 4)
			end, peak)
			if before then fastest = math.max(fastest, (tip - before).Magnitude * fps) end
			before = tip
			if change then
				if change == "new" then
					cut = {}
					table.insert(cuts, cut)
				end
				cut.turn, cut.level, cut.peak = turnOf(path.tips, path.first, path.last), math.abs(path.round), math.max(table.unpack(path.speeds))
				cut.points = path.last - path.first + 1
				cut.way = 0
				cut.gap = (path.tips[path.last] - path.tips[path.first]).Magnitude
				for i = path.first + 1, path.last do cut.way += (path.tips[i] - path.tips[i - 1]).Magnitude end
			end
		end
		again += #cuts - 1
		most = math.max(most, #cuts)
		local drawn, seen = 0, false
		for _, c in cuts do
			drawn = math.max(drawn, c.peak)
			if c.points >= 2 and c.way >= 1.2 then seen = true end -- less leaves no ribbon
			local whirl = c.level >= 0.9
			if whirl then widestRound = math.max(widestRound, c.turn) else widest = math.max(widest, c.turn) end
if c.turn > 360 or not whirl and c.gap < c.way * 0.2 then table.insert(bad, string.format("%s draws a loop at %d: turns %.0f degrees, ends %.1f studs from its start after %.1f", m.name, fps, c.turn, c.gap, c.way)) end
		end
		if drawn < fastest * 0.999 then table.insert(bad, string.format("%s does not draw its fastest moment at %d", m.name, fps)) end
		if not seen then table.insert(bad, string.format("%s leaves no cut to see at %d", m.name, fps)) end
		if #cuts > 1 then print(string.format("  %s at %d: %d cuts", m.name, fps, #cuts)) end
	end
	print(string.format("%d moves at %d fps: widest arc %.0f degrees, widest round of a whirl %.0f, %d second cuts, at most %d in one move", #MOVES, fps, widest, widestRound, again, most))
end
for _, line in bad do print(line) end
assert(#bad == 0, #bad .. " drawn cuts are wrong")
print("MOVES PASSED")
