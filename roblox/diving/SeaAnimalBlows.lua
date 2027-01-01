--!strict
-- Purpose: when the sea animals of a place strike, with what, and whom it touches: an unseen hitbox along the very limb that is seen, on only while it lands. The same clock for everybody.
-- Dependencies: Sea (the tide), DivePlaces, SeaAnimal, SeaAnimalLiving. No instances; the server asks `touch`, the client `seed` and `act`.
-- Public: Kinds, seed(place, i), act(i, seed, now, kind?) -> seconds into its blow (negative: until the next; none while it comes up to breathe), road(place, i), touch(place, i, from, to, bodies) -> { index of whoever was struck }.

local here = script.Parent :: any
local Sea = require(game:GetService("ReplicatedStorage"):WaitForChild("Sea")) :: any
local Places = require(here:WaitForChild("DivePlaces")) :: any
local SeaAnimal = require(here:WaitForChild("SeaAnimal")) :: any
local Living = require(here:WaitForChild("SeaAnimalLiving")) :: any

local Blows = {}

Blows.Every = { 38, 64 } -- seconds between two blows of one animal
Blows.Body = { Half = 1.7, Wide = 0.75 } -- a swimmer: half the line from hips to head, half their width; a hand's breadth of room for lag
Blows.Looks = 1 / 120 -- seconds between two looks inside one blow: a tail is quick

local v = Vector3.new
-- from, to = the seconds in which it lands; line = the chains that strike and the points past their last joint; wide = half as thick as it looks; harm = share of full health
Blows.Kinds = {
	cobbleshark = { from = 1.08, to = 1.34, line = { fore = { v(2.4, 0, 3.4), v(2.4, 0, -3.4) } }, wide = 1.7, harm = 0.24, wound = "bite" },
	seal = { from = 1.1, to = 1.4, line = { fore = { v(3.4, -0.3, 0) }, jaw = { v(3.3, -0.9, 0) } }, wide = 1.5, harm = 0.12, wound = "bite" },
	ray = { from = 1.24, to = 1.5, line = { back = { v(-5.5, -1, 0.7) } }, wide = 0.7, harm = 0.16, wound = "pierce" },
	thresher = { from = 1.24, to = 1.68, line = { back = { v(-3.5, 1.2, 2) } }, wide = 1, harm = 0.2, wound = "cut" },
	saltdrake = { from = 1.12, to = 1.44, line = { fore = { v(3.2, -0.2, 0) }, jaw = { v(3.2, -0.3, 0) } }, wide = 1.7, harm = 0.2, wound = "bite" },
	viper = { from = 1.16, to = 1.5, line = { fore = { v(5, 0, 0) }, jaw = { v(5.6, -1.5, 0) } }, wide = 1.5, harm = 0.24, wound = "bite" },
	whale = { from = 2.25, to = 2.95, line = { back = { v(-2.5, 0.5, 9.5), v(-2.5, 0.5, -9.5) } }, wide = 1.9, harm = 0.22, wound = "blunt" },
	caskbreaker = { from = 1.1, to = 1.38, line = { clubL = { v(0.1, 1.9, 0.1) }, clubR = { v(5, -1.3, -0.2) } }, wide = 1.3, harm = 0.3, wound = "blunt" },
	kraken = { from = 1.24, to = 1.6, line = { whipL = { v(4.2, -1.6, -0.3) }, whipR = { v(4.2, -1.6, -0.7) }, arm0 = {}, arm1 = {}, arm2 = {}, arm3 = {}, arm4 = {}, arm5 = {}, arm6 = {}, arm7 = {} }, wide = 0.9, harm = 0.18, wound = "blunt" },
} :: { [string]: any }

function Blows.seed(place: any, i: number): number
	return i * 7.3 + place.id:byte() * 1.9
end

function Blows.act(i: number, seed: number, now: number, kind: string?): number
	local v = math.sin(i * 12.9898 + seed * 78.233) * 43758.5453
	local again = Blows.Every[1] + (Blows.Every[2] - Blows.Every[1]) * (v - math.floor(v))
	local t = (now + seed * 11) % again
	t = if t > again / 2 then t - again else t
	if kind and t > 0 and t < 6 and Living.air(kind, seed, now - t) + Living.air(kind, seed, now - t + 5) > 0 then
		return -again / 2
	end
	return t
end

local roads: { [any]: any } = {} -- by the place's own record of the animal: one for each that somebody ever came near
function Blows.road(place: any, i: number): any
	local data = place.animals[i]
	local road = roads[data]
	if not road then
		local points = {}
		for k, p in data.road do
			points[k] = place.cf * p
		end
		road = Living.road(points, true)
		road.open = place.open
		road.top = function(now: number): number
			return Sea.level(place.x, place.z, now)
		end
		roads[data] = road
	end
	return road
end

-- how far two short lines are apart
local function apart(a: Vector3, b: Vector3, c: Vector3, d: Vector3): number
	local u, v, w = b - a, d - c, a - c
	local uu, uv, vv, uw, vw = u:Dot(u), u:Dot(v), v:Dot(v), u:Dot(w), v:Dot(w)
	local den = uu * vv - uv * uv
	local s = if den > 1e-6 then math.clamp((uv * vw - vv * uw) / den, 0, 1) else 0
	local t = if vv > 1e-6 then math.clamp((uv * s + vw) / vv, 0, 1) else 0
	s = if uu > 1e-6 then math.clamp((uv * t - uw) / uu, 0, 1) else 0
	return (w + u * s - v * t).Magnitude
end

-- Who was touched between two moments? bodies = { { at = middle, up = way from hips to head } }. nil while it is not landing.
function Blows.touch(place: any, i: number, from: number, to: number, bodies: { { at: Vector3, up: Vector3 } }): { number }?
	local data = place.animals[i]
	local hit, seed = Blows.Kinds[data.kind], Blows.seed(place, i)
	local last = Blows.act(i, seed, to, data.kind)
	local first = last - (to - from)
	if last < hit.from or first > hit.to then
		return nil
	end
	local road = Blows.road(place, i)
	local life = Living.new(data.kind, seed, data.size)
	local struck: { [number]: boolean } = {}
	local body, out = Blows.Body, {}
	for act = math.max(first, hit.from), math.min(last, hit.to) + 1e-6, Blows.Looks do
		local where, turns = life:step(road, to - (last - act), 0, nil, act, SeaAnimal)
		for _, line in SeaAnimal.points(data.kind, turns, hit.line) do
			for k = math.max(2, #line - 5), #line do -- its striking end, not the trunk it grows from
				local a, b = where * (line[k - 1] * data.size), where * (line[k] * data.size)
				for n, one in bodies do
					if not struck[n] and apart(a, b, one.at - one.up * body.Half, one.at + one.up * body.Half) < hit.wide * data.size + body.Wide then
						struck[n] = true
						table.insert(out, n)
					end
				end
			end
		end
	end
	return out
end

return Blows
