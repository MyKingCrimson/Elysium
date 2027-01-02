--!strict
-- Purpose: which sea a ship lies in. Three waters lie one above the other (Sea); a ship is made in one of them and stays there. This gives her that water as a hull feels it, with the real rock of the islands below as its shores.
-- Dependencies: ReplicatedStorage.Sea (HarbourSea in the game), BelowRocks (the rock round every landing), ShipWhirl. Same on the server and on the client.
-- Public: of(y) -> water, upper, lowest() -> a server time of dead low tide. Every water has: id, base, height, level, depth, bed, covers, shore, deepness, region, current, hull (what ShipSim.step takes).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local Rocks = require("./BelowRocks") :: any
local ShipWhirl = require("./ShipWhirl") :: any

local floor, min, max, clamp = math.floor, math.min, math.max, math.clamp

local ShipWaters = {}
export type Water = any

local STEEP = 1.5 -- how fast it gets deep off a rock or a pier, studs down for each stud out: small boats lie close, great ones keep off
local FAR = 1e4
local LOOK = { Every = 90, Times = 1600, x = 20000, z = 0 } -- how dead low tide is looked for, far out where nothing holds the water back

---------------------------------------------------------------------- the rock below

local DIGIT: { [number]: number } = {}
for i = 1, #Rocks.Digits do
	DIGIT[string.byte(Rocks.Digits, i)] = i - 1
end

-- studs to the nearest rock for every cell of an island's square, below 0 in the rock itself; worked out when the first hull comes near
local function spread(isle: any): { number }
	local w, h, D = isle.w, isle.h, 1.4142
	local d = table.create(w * h, FAR)
	for n = 0, w * h - 1 do
		local six = DIGIT[string.byte(isle.rows, n // 6 + 1)]
		if bit32.extract(six, 5 - n % 6) == 1 then
			d[n + 1] = 0
		end
	end
	local function pass(from: number, to: number, step: number, left: number, up: number)
		for j = if step > 0 then 0 else h - 1, if step > 0 then h - 1 else 0, step do
			for i = from, to, step do
				local k = j * w + i + 1
				local v = d[k]
				if v > 0 then
					local side, over = i + left >= 0 and i + left < w, j + up >= 0 and j + up < h
					if side then
						v = min(v, d[k + left] + 1)
					end
					if over then
						v = min(v, d[k + up * w] + 1)
						if side then
							v = min(v, d[k + up * w + left] + D)
						end
						if i - left >= 0 and i - left < w then
							v = min(v, d[k + up * w - left] + D)
						end
					end
					d[k] = v
				end
			end
		end
	end
	pass(0, w - 1, 1, -1, -1)
	pass(w - 1, 0, -1, 1, 1)
	for k = 1, w * h do
		d[k] = (d[k] > 0 and d[k] - 0.5 or -0.5) * isle.cell
	end
	return d
end

-- studs to the rock of one island, as far as it matters for a hull; nil away from it
local function off(isle: any, x: number, z: number): number?
	local u, v = (x - isle.x) / isle.cell - 0.5, (z - isle.z) / isle.cell - 0.5
	if u < -4 or v < -4 or u > isle.w + 3 or v > isle.h + 3 then
		return nil
	end
	local d = isle.field
	if not d then
		d = spread(isle)
		isle.field = d
	end
	local cu, cv = clamp(u, 0, isle.w - 1.001), clamp(v, 0, isle.h - 1.001)
	local i, j = floor(cu), floor(cv)
	local a, b = cu - i, cv - j
	local k = j * isle.w + i + 1
	local r = isle.w
	local near = (d[k] * (1 - a) + d[k + 1] * a) * (1 - b) + (d[k + r] * (1 - a) + d[k + r + 1] * a) * b
	local ox, oz = u - cu, v - cv -- outside the square: as far again as it is to its edge
	return near + math.sqrt(ox * ox + oz * oz) * isle.cell
end

---------------------------------------------------------------------- the waters

local function hullSea(w: any, keep: any, whirl: any): any
	return ShipWhirl.over({ height = w.height, ground = w.bed, current = w.current, keep = keep }, whirl)
end

local upper: any = setmetatable({ id = "upper", base = 0 }, { __index = Sea })
upper.hull = hullSea(Sea, Sea.keep, Sea.whirl)
ShipWaters.upper = upper

local lower: { [string]: any } = {}
local function below(water: any): any
	local isles = Rocks.Waters[water.id] or {}
	local w: any = setmetatable({ id = water.id, base = water.base }, { __index = water })
	function w.bed(x: number, z: number): number
		local bed = water.bed(x, z)
		for _, isle in isles do
			local gap = off(isle, x, z)
			if gap then
				bed = max(bed, water.base - max(gap, -8) * STEEP)
			end
		end
		return bed
	end
	function w.depth(x: number, z: number, _t: number): number
		return water.base - w.bed(x, z)
	end
	function w.covers(x: number, z: number): boolean
		return w.bed(x, z) < water.base
	end
	w.hull = hullSea(w, nil, water.whirlpool and water.whirl or nil)
	return w
end

-- The water somebody at this height has to do with.
function ShipWaters.of(y: number): Water
	local water: any = y < -1000 and Sea.at and Sea.at(y) or nil
	if not water or water.id == "upper" then
		return upper
	end
	local w = lower[water.id]
	if not w then
		w = below(water)
		lower[water.id] = w
	end
	return w
end

local low: number? = nil
function ShipWaters.lowest(): number
	local best: number = low or 0
	if not low then
		local least, now = math.huge, workspace:GetServerTimeNow()
		for i = 0, (Sea.level and LOOK.Times or 0) do
			local t = now + i * LOOK.Every
			local y: number = Sea.level(LOOK.x, LOOK.z, t)
			if y < least then
				least, best = y, t
			end
		end
		low = best
	end
	return best
end

return ShipWaters
