--!strict
-- SkyOutline: finds the outline of the world in front of a sky disc and lays thin strips along it.
-- Pure logic, no Roblox instances; used by SkySystem (tested by roblox/tools/skylab/outline_test.py).
-- API: measure(open, size, q) -> columns, rays asked; strips(columns, size, count) -> open runs, open share
--
-- The disc sits in a square box, `size` pixels wide. A column is one x with the stretch of sky open there
-- (top..bottom, pixels from the box's top). A few columns are measured first, closer together near the
-- disc; the rest of the rays go where neighbours disagree, so the side of a tower is found to the pixel
-- instead of falling somewhere between two columns.

export type Quality = {
	Columns: number, -- columns measured first
	Rows: number, -- rays down each of them, before its edges are narrowed down
	Fine: number, -- pixels: an edge is known well enough at this size
	Rays: number, -- about the most rays one measurement may ask
}
export type Column = { x: number, top: number, bottom: number, smooth: boolean } -- smooth: a straight line leads to the next column
export type Run = { from: number, to: number, top: number, bottom: number }

local Outline = {}

Outline.CFG = {
	Crowd = 1.5, -- how much columns and rows crowd towards the disc in the middle (1 = evenly)
	Core = 0.36, -- share of the box, across the middle, where the bright disc and its crown are
	Outer = 0.3, -- how much an error counts outside it, where only the faint corona is
	OuterFine = 6, -- times Fine: how well an edge has to be known out there
	Line = 1.5, -- times Fine: a middle column this close to the line between its neighbours means a straight slope
	Jump = 0.12, -- share of the box: a larger step that was not looked into stays a step, never a made-up slope
	Across = 2, -- pixels the outline is read at, from left to right
	Area = 1.5, -- square pixels a strip may be wrong by, before strips run out
	Loosen = 1.3, -- the allowed error grows by this until the outline fits the strips there are
}
local CFG = Outline.CFG

-- i of n, spread over 0..1 and crowded towards the middle; `rim` keeps the ends on the box's edge.
local function crowd(i: number, n: number, rim: boolean): number
	local u = if rim then 2 * (i - 1) / (n - 1) - 1 else 2 * (i - 0.5) / n - 1
	return 0.5 + 0.5 * math.sign(u) * math.abs(u) ^ CFG.Crowd
end

local function inCore(x: number, size: number): boolean
	return math.abs(x / size - 0.5) <= CFG.Core / 2
end

-- A covered column has no edges of its own: it takes the place where its neighbour's sky closes.
local function edgesBeside(c: Column, other: Column): (number, number)
	if c.bottom > c.top or other.bottom <= other.top then return c.top, c.bottom end
	if other.top <= 0 then return 0, 0 end
	if other.bottom >= c.bottom and c.bottom > 0 then return c.bottom, c.bottom end
	local middle = (other.top + other.bottom) / 2
	return middle, middle
end

function Outline.measure(open: (number, number) -> boolean, size: number, q: Quality): ({ Column }, number)
	local rays = 0
	local function ask(x: number, y: number): boolean
		rays += 1
		return open(x, y)
	end
	local function fineAt(x: number): number
		return if inCore(x, size) then q.Fine else q.Fine * CFG.OuterFine
	end
	-- the edge between an open and a covered height
	local function narrow(x: number, sky: number, wall: number): number
		local fine = fineAt(x)
		while math.abs(sky - wall) > fine and rays < q.Rays do
			local y = (sky + wall) / 2
			if ask(x, y) then sky = y else wall = y end
		end
		return (sky + wall) / 2
	end

	local function firstLook(x: number): Column
		local from, to, runFrom = 0, 0, 0 -- the longest open stretch, in rows
		for k = 1, q.Rows do
			if ask(x, crowd(k, q.Rows, true) * size) then
				if runFrom == 0 then runFrom = k end
				if from == 0 or k - runFrom > to - from then from, to = runFrom, k end
			else
				runFrom = 0
			end
		end
		if from == 0 then return { x = x, top = 0, bottom = 0, smooth = false } end
		local top, bottom = 0, size
		if from > 1 then top = narrow(x, crowd(from, q.Rows, true) * size, crowd(from - 1, q.Rows, true) * size) end
		if to < q.Rows then bottom = narrow(x, crowd(to, q.Rows, true) * size, crowd(to + 1, q.Rows, true) * size) end
		return { x = x, top = top, bottom = bottom, smooth = false }
	end

	-- an edge that lies between its neighbours' edges; `deep` is the one with more sky
	local function between(x: number, shallow: number, deep: number): number
		if math.abs(shallow - deep) <= fineAt(x) then return (shallow + deep) / 2 end
		local inward = if deep > shallow then -q.Fine / 2 else q.Fine / 2
		-- just past the nearer edge first: sky at the far one may be the other side of a tree's crown
		if not ask(x, shallow - inward) then return shallow end
		if ask(x, deep + inward) then
			for third = 1, 2 do
				local y = shallow + (deep - shallow) * third / 3
				if not ask(x, y) then return narrow(x, shallow, y) end
			end
			return deep
		end
		return narrow(x, shallow, deep)
	end

	local cols: { Column } = table.create(q.Columns * 2)
	for i = 1, q.Columns do
		cols[i] = firstLook(crowd(i, q.Columns, false) * size)
	end

	while rays < q.Rays do
		-- the widest disagreement, counted most where the bright disc is
		local pick, worst = 0, 0
		for i = 1, #cols - 1 do
			local a, c = cols[i], cols[i + 1]
			local width = c.x - a.x
			local middle = (a.x + c.x) / 2
			local fine = fineAt(middle)
			if not a.smooth and width > fine then
				local at, ab = edgesBeside(a, c)
				local ct, cb = edgesBeside(c, a)
				local step = math.max(math.abs(at - ct), math.abs(ab - cb))
				local err = step * width * (if inCore(middle, size) then 1 else CFG.Outer)
				if step > fine and err > worst then pick, worst = i, err end
			end
		end
		if pick == 0 then break end
		local a, c = cols[pick], cols[pick + 1]
		local x = (a.x + c.x) / 2
		if a.bottom > a.top and c.bottom > c.top and (a.bottom <= c.top or c.bottom <= a.top) then
			-- one sees sky above something, the other below it: nothing to go by in between
			table.insert(cols, pick + 1, firstLook(x))
			continue
		end
		local at, ab = edgesBeside(a, c)
		local ct, cb = edgesBeside(c, a)
		local top = between(x, math.max(at, ct), math.min(at, ct))
		local bottom = between(x, math.min(ab, cb), math.max(ab, cb))
		local near = CFG.Line * fineAt(x)
		local straight = math.abs(top - (at + ct) / 2) <= near and math.abs(bottom - (ab + cb) / 2) <= near
		a.smooth = straight
		table.insert(cols, pick + 1, { x = x, top = top, bottom = math.max(top, bottom), smooth = straight })
	end
	return cols, rays
end

local tops: { number }, bottoms: { number } = {}, {}

function Outline.strips(cols: { Column }, size: number, count: number): ({ Run }, number)
	-- the outline from left to right
	local across = CFG.Across
	local n = math.ceil(size / across)
	local jump = CFG.Jump * size
	local i, last = 1, #cols
	local openSum, discSum = 0, 0
	for px = 1, n do
		local x = (px - 0.5) * across
		while i < last and cols[i + 1].x <= x do i += 1 end
		local a = cols[i]
		local c = cols[i + 1]
		local top, bottom = a.top, a.bottom
		if c and x > a.x then
			local f = (x - a.x) / (c.x - a.x)
			local at, ab = edgesBeside(a, c)
			local ct, cb = edgesBeside(c, a)
			local step = math.max(math.abs(at - ct), math.abs(ab - cb))
			if a.smooth or step <= jump then
				top, bottom = at + (ct - at) * f, ab + (cb - ab) * f
			elseif f >= 0.5 then
				top, bottom = c.top, c.bottom
			end
		end
		tops[px], bottoms[px] = top, bottom
		local u = 2 * x / size - 1
		local chord = math.sqrt(math.max(0, 1 - u * u)) * size
		discSum += chord
		openSum += math.max(0, math.min(bottom, (size + chord) / 2) - math.max(top, (size - chord) / 2))
	end

	-- as few strips as the outline needs: one for a straight side, thin ones along a slope
	local allowed = CFG.Area
	local coreFrom, coreTo = n * (0.5 - CFG.Core / 2), n * (0.5 + CFG.Core / 2)
	while true do
		local runs: { Run } = {}
		local px = 1
		while px <= n and #runs <= count do
			local from = px
			local isOpen = bottoms[px] - tops[px] >= 0.5
			local t0, t1, b0, b1 = tops[px], tops[px], bottoms[px], bottoms[px]
			px += 1
			while px <= n and (bottoms[px] - tops[px] >= 0.5) == isOpen do
				if isOpen then
					local nt0, nt1 = math.min(t0, tops[px]), math.max(t1, tops[px])
					local nb0, nb1 = math.min(b0, bottoms[px]), math.max(b1, bottoms[px])
					local err = math.max(nt1 - nt0, nb1 - nb0) * (px - from + 1) * across
					if err > (if px >= coreFrom and px <= coreTo then allowed else allowed / CFG.Outer) then break end
					t0, t1, b0, b1 = nt0, nt1, nb0, nb1
				end
				px += 1
			end
			if isOpen then
				table.insert(runs, { from = (from - 1) * across, to = math.min(size, (px - 1) * across), top = (t0 + t1) / 2, bottom = (b0 + b1) / 2 })
			end
		end
		if #runs <= count then return runs, openSum / discSum end
		if allowed > size * size then -- more separate gaps than strips (a row of trunks): keep the first ones
			while #runs > count do table.remove(runs) end
			return runs, openSum / discSum
		end
		allowed *= CFG.Loosen
	end
end

return Outline
