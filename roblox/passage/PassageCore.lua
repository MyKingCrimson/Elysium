--!strict
-- Purpose: who belongs in which copy of a way that exists twice. Pure sums, no instances, tested outside Studio.
-- Dependencies: none.
-- Public: PassageCore.measure(path), along(path, p), check(shape), plan(members, shape), lead(pings, cfg).
--
-- A bend exists twice, A above and B below. People never notice as long as three things hold:
-- whoever leaves at A's end is in copy A, whoever leaves at B's end is in copy B, and two people who
-- could see each other are in the same copy. plan() works out who has to change for that.

local PassageCore = {}

export type Member = { id: any, side: string, s: number, passive: boolean?, ready: boolean? } -- s: studs along the way
export type Shape = { length: number, core: { number }, link: number, stick: number }
export type Move = { id: any, to: string, ready: boolean }

function PassageCore.measure(path: { Vector3 }): number
	local sum = 0
	for i = 2, #path do
		sum += (path[i] - path[i - 1]).Magnitude
	end
	return sum
end

-- how far along the way a place is, and how far off its middle line
function PassageCore.along(path: { Vector3 }, p: Vector3): (number, number)
	local best, bestS, run = (p - path[1]).Magnitude, 0, 0
	for i = 2, #path do
		local a, ab = path[i - 1], path[i] - path[i - 1]
		local len = ab.Magnitude
		if len > 0 then
			local u = math.clamp((p - a):Dot(ab) / (len * len), 0, 1)
			local off = (p - (a + ab * u)).Magnitude
			if off < best then
				best, bestS = off, run + u * len
			end
		end
		run += len
	end
	return bestS, best
end

-- a bend that is too short cannot keep two people together: say so when the map is loaded, not in a fight
function PassageCore.check(shape: Shape, margin: number): string?
	local c1, c2 = shape.core[1], shape.core[2]
	if c2 - c1 <= shape.link then
		return ("the core is %d studs, it must be longer than the link of %d"):format(c2 - c1, shape.link)
	elseif c1 < margin or shape.length - c2 < margin then
		return ("before and after the core %d studs must exist twice, there are %d and %d"):format(margin, c1, shape.length - c2)
	end
	return nil
end

-- cuts a row of people (sorted by s) at its widest gap until no piece reaches out at both ends.
-- A gap where the copies already differ wins by `stick`, so nobody in the middle is sent to and fro.
local function pieces(row: { Member }, from: number, to: number, shape: Shape, out: { { number } })
	local atA, atB = false, false
	for i = from, to do
		if not row[i].passive then
			atA = atA or row[i].s < shape.core[1]
			atB = atB or row[i].s > shape.core[2]
		end
	end
	if not (atA and atB) then
		table.insert(out, { from, to, if atA then -1 elseif atB then 1 else 0 })
		return
	end
	local cut, widest = from, -1
	for i = from, to - 1 do
		local gap = row[i + 1].s - row[i].s + (if row[i].side ~= row[i + 1].side then shape.stick else 0)
		if gap > widest then
			cut, widest = i, gap
		end
	end
	pieces(row, from, cut, shape, out)
	pieces(row, cut + 1, to, shape, out)
end

function PassageCore.plan(members: { Member }, shape: Shape): { Move }
	local row = table.clone(members)
	table.sort(row, function(a, b) return a.s < b.s end)
	local moves: { Move } = {}
	local first = 1
	for i = 1, #row do
		if i == #row or row[i + 1].s - row[i].s > shape.link then
			local cut: { { number } } = {}
			pieces(row, first, i, shape, cut)
			for _, piece in cut do
				local side: string? = if piece[3] < 0 then "A" elseif piece[3] > 0 then "B" else nil
				if not side then
					-- nobody is on the way out: the fewest have to change, and things alone stay where they are
					local a, b = 0, 0
					for k = piece[1], piece[2] do
						if not row[k].passive then
							if row[k].side == "A" then a += 1 else b += 1 end
						end
					end
					side = if a + b == 0 then nil elseif b > a then "B" else "A"
				end
				for k = piece[1], piece[2] do
					if side and row[k].side ~= side then
						table.insert(moves, { id = row[k].id, to = side, ready = row[k].ready ~= false })
					end
				end
			end
			first = i + 1
		end
	end
	return moves
end

-- seconds between the order to move and the move: long enough to reach the slowest of them first
function PassageCore.lead(pings: { number }, cfg: { Lead: { number }, LeadExtra: number }): number
	local worst = 0
	for _, ping in pings do
		worst = math.max(worst, ping)
	end
	return math.clamp(worst + cfg.LeadExtra, cfg.Lead[1], cfg.Lead[2])
end

return PassageCore
