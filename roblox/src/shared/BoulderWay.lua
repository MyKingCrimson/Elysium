--!strict
-- Purpose: where a boulder crab is on its way to the sea, from the seconds since it set out. Server and clients ask the same question and get the same answer, so its way is never sent.
-- Dependencies: BoulderSites, BoulderClips.Info (speed). Maths only.
-- Public: of(site) -> Way; ahead(kind, from) -> Way (straight on, for one that has no place of its own); way:gone(seconds) -> studs; way:foot(info, leg, turn) -> where that foot stands in that turn of its legs; way:at(studs) -> CFrame (the spot on the ground under it, tipped as the
--   ground is; it looks the way it goes, or for the sidelong one across it); way:lies() -> CFrame, upright, where it sleeps; way:seconds() -> how long all of it takes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SITES = require(ReplicatedStorage:WaitForChild("BoulderSites")) :: any
local INFO = (require(ReplicatedStorage:WaitForChild("BoulderClips")) :: any).Info

local CFG = {
	Ramp = 3, -- seconds until it goes at its full pace
	Straight = 260, -- studs one without a place of its own goes
}

type Row = { number } -- x, y, z of a point on the ground, and how far the ground falls to the right there (studs a stud)
export type Way = {
	points: { Vector3 }, falls: { number }, from: { number }, length: number, sea: number, speed: number, turn: CFrame,
	gone: (self: Way, seconds: number) -> number,
	at: (self: Way, studs: number) -> CFrame,
	seconds: (self: Way) -> number,
}

local Way = {}
Way.__index = Way

local function build(rows: { Row }, crab: string, sea: number?): Way
	local info = INFO[crab]
	local points, falls, from, length = {}, {}, {}, 0
	for i, row in rows do
		points[i], falls[i] = Vector3.new(row[1], row[2], row[3]), row[4] or 0
		if i > 1 then length += ((points[i] - points[i - 1]) * Vector3.new(1, 0, 1)).Magnitude end
		from[i] = length
	end
	-- the clip goes along `way`; the crab is turned so that this lies along the road
	local turn = CFrame.Angles(0, -math.atan2(-info.way.X, -info.way.Z), 0)
	return setmetatable({ points = points, falls = falls, from = from, length = length, sea = sea or math.huge, speed = info.speed, turn = turn }, Way) :: any
end

local known: { [string]: Way } = {}

local WayOf = {}

function WayOf.of(site: string): Way?
	local place = SITES.Places[site]
	if not place then return nil end
	if not known[site] then known[site] = build(place.way, SITES.Who[place.kind], place.sea) end
	return known[site]
end

function WayOf.ahead(crab: string, from: CFrame): Way
	local info = INFO[crab]
	local go = from:VectorToWorldSpace(info.way) * CFG.Straight
	local at = from.Position
	return build({ { at.X, at.Y, at.Z }, { at.X + go.X / 2, at.Y, at.Z + go.Z / 2 }, { at.X + go.X, at.Y, at.Z + go.Z } }, crab)
end

function Way.lies(self: any): CFrame
	local first = self:at(0)
	local look = first.LookVector * Vector3.new(1, 0, 1)
	return CFrame.lookAt(first.Position, first.Position + look)
end

function Way.gone(self: any, seconds: number): number
	local t = math.max(seconds, 0)
	local ramp = CFG.Ramp
	local studs = if t < ramp then self.speed * t * t / (2 * ramp) else self.speed * (t - ramp / 2)
	return math.min(studs, self.length)
end

function Way.seconds(self: any): number
	return self.length / self.speed + CFG.Ramp / 2
end

-- A foot stands where it would be if the crab stood still halfway through that step: a bend is shared out evenly over the step. Its height is the road's, not yet the ground's.
function Way.foot(self: any, info: any, leg: string, turn: number): Vector3
	local mid = info.mid[leg]
	return self:at((turn + (1 + info.swing) / 2 - info.feet[leg]) * info.stride) * Vector3.new(mid.X, 0, mid.Z)
end

-- Through the points without a corner: each pair is joined by a curve that leaves and arrives in the direction of its neighbours.
function Way.at(self: any, studs: number): CFrame
	local points, from = self.points, self.from
	local n = #points
	local s = math.clamp(studs, 0, self.length)
	local over = studs - s -- before its first spot and past its last it goes straight on
	local lo, hi = 1, n - 1
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if from[mid] <= s then lo = mid else hi = mid - 1 end
	end
	local a, b = points[lo], points[lo + 1]
	local span = from[lo + 1] - from[lo]
	local u = (s - from[lo]) / span
	local ta = if lo > 1 then (b - points[lo - 1]) / (from[lo + 1] - from[lo - 1]) * span else b - a
	local tb = if lo + 2 <= n then (points[lo + 2] - a) / (from[lo + 2] - from[lo]) * span else b - a
	local u2, u3 = u * u, u * u * u
	local at = a * (2 * u3 - 3 * u2 + 1) + ta * (u3 - 2 * u2 + u) + b * (3 * u2 - 2 * u3) + tb * (u3 - u2)
	local go = (a * (6 * u2 - 6 * u) + ta * (3 * u2 - 4 * u + 1) + b * (6 * u - 6 * u2) + tb * (3 * u2 - 2 * u)).Unit
	local fall = self.falls[lo] + (self.falls[lo + 1] - self.falls[lo]) * u
	return CFrame.lookAt(at, at + go) * CFrame.new(0, 0, -over) * CFrame.Angles(0, 0, -math.atan(fall)) * self.turn
end

return WayOf
