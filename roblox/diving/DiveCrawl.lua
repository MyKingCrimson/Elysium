--!strict
-- Purpose: what lives on the open sea's ground: crabs that run sideways, flatfish that start up, shells that close. Looked at only; every client moves its own, shy of its own diver.
-- Dependencies: DiveConfig.Crawl, DiveGround (who lives where), DiveFloor (the height of its facets), DiveStrew (the models and the land), QualityService. Client only.
-- Public: step(dt, now, eye, shown, diver?) each frame, count() -> how many; maths: new(thing) -> Crawler, move(c, dt, now, diver?, floor) -> CFrame, squash.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Ground = require(here:WaitForChild("DiveGround")) :: any
local Floor = require(here:WaitForChild("DiveFloor")) :: any
local Strew = require(here:WaitForChild("DiveStrew")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local CRAWL = Config.Crawl

local Crawl = {}
export type Crawler = { kind: string, x: number, z: number, hx: number, hz: number, y: number, yaw: number, size: number, seed: number, up: Vector3, lift: number, run: number, rest: number, dx: number, dz: number, shut: number, pace: number }

function Crawl.new(t: any): Crawler
	local seed = Ground.hash(t.x, t.z, 9)
	return { kind = t.kind, x = t.x, z = t.z, hx = t.x, hz = t.z, y = t.y, yaw = t.yaw, size = t.size, seed = seed, up = Vector3.new(-t.gx, 1, -t.gz).Unit, lift = 0, run = 0, rest = 1 + 4 * seed, dx = 0, dz = 0, shut = 0, pace = 0 }
end

local function settle(c: Crawler, floor: (number, number) -> number)
	local y = floor(c.x, c.z)
	c.y, c.up = y, Vector3.new(y - floor(c.x + 2, c.z), 2, y - floor(c.x, c.z + 2)).Unit
end

-- It sets off: away from the diver if one is near, otherwise wherever, and never far from home.
local function off(c: Crawler, far: number, pace: number, diver: Vector3?, scared: boolean)
	local ax, az
	if scared and diver then
		ax, az = c.x - diver.X, c.z - diver.Z
	else
		local a = (c.seed * 977 + c.x * 3.1 + c.z * 1.7) % 6.28
		ax, az = math.cos(a) + (c.hx - c.x) / 9, math.sin(a) + (c.hz - c.z) / 9
	end
	local n = math.max(math.sqrt(ax * ax + az * az), 1e-3)
	c.dx, c.dz, c.run, c.pace = ax / n, az / n, far / pace, pace
end

function Crawl.move(c: Crawler, dt: number, now: number, diver: Vector3?, floor: (number, number) -> number): (CFrame, number)
	local near = 1e9
	if diver then
		near = (Vector3.new(c.x, c.y, c.z) - diver).Magnitude
	end
	local k = CRAWL.Kinds[c.kind]
	if c.kind == "clam" then
		c.shut += ((if near < k.shy then 1 else 0) - c.shut) * (1 - math.exp(-dt * (if near < k.shy then k.close else k.open)))
	elseif c.run > 0 then
		local go = math.min(dt, c.run)
		c.run -= go
		local ease = math.min(1, c.run * 3 + 0.25) -- it brakes at the end
		c.x += c.dx * c.pace * ease * go
		c.z += c.dz * c.pace * ease * go
		settle(c, floor)
		if c.run <= 0 then
			c.rest = k.rest[1] + k.rest[2] * ((c.seed * 31 + now) % 1)
		end
	else
		c.rest -= dt
		if near < k.shy then
			off(c, k.flee, k.fast, diver, true)
		elseif c.rest <= 0 and k.slow then
			off(c, k.stroll, k.slow, nil, false)
		end
	end
	local moving = c.run > 0
	local bob = 0
	if c.kind == "flatfish" then -- up off the sand in a cloud's height, and down again into it
		c.lift += ((if moving and c.run > 0.5 then k.high else 0) - c.lift) * (1 - math.exp(-dt * 3.5))
		bob = if moving then math.sin(now * 13 + c.seed * 9) * 0.22 else 0
		if moving then
			c.yaw = math.atan2(-c.dz, c.dx) -- the model looks along +X
		end
	elseif moving then -- a crab runs sideways and quivers as it runs
		local wanted = math.atan2(-c.dz, c.dx) + math.pi / 2
		c.yaw += (math.atan2(math.sin(wanted - c.yaw), math.cos(wanted - c.yaw))) * (1 - math.exp(-dt * 12))
		bob = math.abs(math.sin(now * 21 + c.seed * 9)) * 0.14
	end
	local up = if c.lift > 0.3 then c.up:Lerp(Vector3.yAxis, 0.5).Unit else c.up
	local front = Vector3.new(math.cos(c.yaw), 0, -math.sin(c.yaw))
	local right = (front - up * front:Dot(up)).Unit
	local roll = if c.kind == "flatfish" and moving then CFrame.Angles(0, math.sin(now * 13 + c.seed * 9) * 0.12, math.sin(now * 13 + c.seed * 9 - 1) * 0.1) else CFrame.identity
	return CFrame.fromMatrix(Vector3.new(c.x, c.y + c.lift + bob * c.size, c.z), right, up) * roll, c.shut
end

local living: { [string]: { c: Crawler, piece: any } } = {}
local atX, atZ, frame, shyOf = 1e9, 1e9, 0, 0
local n = 0
local floor = Floor.y

local function plan(eye: Vector3)
	local s, range = Ground.Crawl, CRAWL.Range
	for key, one in living do
		if (one.c.x - eye.X) ^ 2 + (one.c.z - eye.Z) ^ 2 > (range + 25) ^ 2 then
			Strew.lose(one.piece)
			living[key] = nil
			n -= 1
		end
	end
	local ci, cj, r = math.floor(eye.X / s), math.floor(eye.Z / s), math.ceil(range / s)
	for ring = 0, r do
		for i = ci - ring, ci + ring do
			for j = cj - ring, cj + ring do
				local key = i .. "," .. j
				if math.max(math.abs(i - ci), math.abs(j - cj)) == ring and not living[key] and n < CRAWL.Most[Quality.GetLevel()] then
					local t = Ground.crawler(i, j, Strew.land)
					if t and (t.x - eye.X) ^ 2 + (t.z - eye.Z) ^ 2 < range * range then
						local piece = Strew.lend(t)
						if piece then
							living[key] = { c = Crawl.new(t), piece = piece }
							n += 1
						end
					end
				end
			end
		end
	end
end

function Crawl.step(dt: number, now: number, eye: Vector3, shown: boolean, diver: Vector3?)
	if not shown or not Strew.on() then
		if n > 0 then
			for key, one in living do
				Strew.lose(one.piece)
				living[key] = nil
			end
			n, atX = 0, 1e9
		end
		return
	end
	if (eye.X - atX) ^ 2 + (eye.Z - atZ) ^ 2 > CRAWL.Step * CRAWL.Step then
		atX, atZ = eye.X, eye.Z
		plan(eye)
	end
	local t = Strew.asked("crawl")
	if t and CRAWL.Kinds[t.kind] and not living.admin then
		local piece = Strew.lend(t)
		if piece then
			living.admin = { c = Crawl.new(t), piece = piece }
			n += 1
		end
	end
	frame += 1
	shyOf += dt
	if frame % 2 == 0 then -- every other frame is enough for anything this small
		for _, one in living do
			local at, shut = Crawl.move(one.c, shyOf, now, diver, floor)
			Strew.move(one.piece, at, one.c.size, 1 - 0.45 * shut)
		end
		shyOf = 0
	end
end

function Crawl.count(): number
	return n
end

return Crawl
