--!strict
-- Purpose: finds what a body can hold on to, where its edge is, and a free place for a body that is wedged.
--   One rule for the whole world: every solid face steeper than a walk is climbed, unless it is tagged NoParkour.
-- Dependencies: Parkour (Config.Scale). The caller gives the ray, so the player's own body and creatures are left out.
-- Public: hold(ray, pos, into) -> Hold?, step(...) -> velocity, over(...) -> Over?, around(...) -> {Vector3}?,
--   free(fits, ray, pos, good) -> Vector3?

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local PARKOUR = require(ReplicatedStorage:WaitForChild("Parkour")) :: any
local CFG = PARKOUR.Config.Scale
local NEVER = PARKOUR.Config.Tags.Never
local UP = Vector3.yAxis

export type Ray = (from: Vector3, dir: Vector3) -> any
export type Hold = { normal: Vector3, point: Vector3, part: any, flat: Vector3, gap: number }
export type Over = { to: Vector3, edge: Vector3 }

local M = {}

local function flatUnit(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	local m = f.Magnitude
	return if m > 1e-3 then f / m else nil
end
local function never(hit: any): boolean
	return hit.Instance:IsA("TrussPart") or CollectionService:HasTag(hit.Instance, NEVER) -- a ladder is climbed by Roblox itself
end
M.never = never

-- A hand does not need a flat wall under the middle of the chest: seven feelers, each with its own weight.
local FEEL = { { 0, 0, 3 }, { 0, 1.5, 2 }, { 0, -1.5, 2 }, { 0.7, 0.5, 1 }, { -0.7, 0.5, 1 }, { 0, 2.3, 1 }, { 0, -2.4, 1 } }

-- What lies in front of the body: the mean face, and the nearest point of it. nil: nothing to hold on to
function M.hold(ray: Ray, pos: Vector3, into: Vector3, reach: number?): Hold?
	local look = flatUnit(into)
	if not look then return nil end
	local right = look:Cross(UP)
	local sum, weight, near, part, point = Vector3.zero, 0, math.huge, nil :: any, nil :: any
	for _, f in ipairs(FEEL) do
		local from = pos + right * f[1] + UP * f[2]
		local hit = ray(from, look * (reach or CFG.Reach))
		if hit and math.abs(hit.Normal.Y) <= CFG.Steepest and not never(hit) and hit.Normal:Dot(look) < -0.2 then
			sum += hit.Normal * f[3]
			weight += f[3]
			local gap = (hit.Position - from):Dot(look)
			if gap < near then near, part, point = gap, hit.Instance, hit.Position end
		end
	end
	if weight < CFG.Least or sum.Magnitude < 1e-3 then return nil end
	local normal = sum.Unit
	local flat = flatUnit(normal)
	if not flat then return nil end
	return { normal = normal, point = point, part = part, flat = flat, gap = near }
end

-- The velocity of a body on a wall. up, side: -1 .. 1, side along normal x up
function M.step(h: Hold, up: number, side: number, standOff: number): Vector3
	local rise = UP - h.normal * h.normal.Y
	rise = if rise.Magnitude > 1e-3 then rise.Unit else UP
	local along = h.flat:Cross(UP)
	local speed = if up > 0 then CFG.Up else CFG.Down
	return rise * (up * speed) + along * (side * CFG.Side) - h.flat * math.clamp((h.gap - standOff) * 10, -CFG.Close, CFG.Close)
end

local function room(ray: Ray, floor: Vector3, half: number): boolean
	local low = floor + UP * 0.25
	if ray(low, UP * (half * 2 + 0.2)) then return false end
	-- and it is no slit: shoulders need their place too
	local mid = floor + UP * (half + 0.6)
	return not (ray(mid, Vector3.xAxis * 0.9) and ray(mid, -Vector3.xAxis * 0.9)) and not (ray(mid, Vector3.zAxis * 0.9) and ray(mid, -Vector3.zAxis * 0.9))
end

-- A place to stand on top, felt for at several depths behind the edge, so a round or rough top is found too.
-- half: from the body's centre to its feet; most: how high the top may lie over the centre
function M.over(ray: Ray, pos: Vector3, into: Vector3, half: number, most: number): Over?
	local look = flatUnit(into)
	if not look then return nil end
	local from = pos
	if ray(pos, UP * (most + 0.5)) then
		-- something hangs over the head: reach round it from a little further out
		if ray(pos, look * -CFG.Lean) then return nil end
		from = pos - look * CFG.Lean
		if ray(from, UP * (most + 0.5)) then return nil end
	end
	local high = from + UP * (most + 0.5)
	local past = (pos - from):Dot(look)
	for _, d in ipairs(CFG.Depths) do
		local way = look * (d + past)
		if ray(high, way) then return nil end -- the wall goes on
		local top = ray(high + way, UP * -(most + 0.5 + half * 0.5))
		if top and top.Normal.Y >= CFG.Stand and not never(top) and room(ray, top.Position, half) then
			return { to = top.Position + UP * (half + 0.15), edge = Vector3.new(pos.X, top.Position.Y, pos.Z) + look * 0.8 }
		end
	end
	return nil
end

-- Round a lip that hangs out over the body: the corners of the way, or nil when it is too deep
function M.around(ray: Ray, pos: Vector3, h: Hold, half: number): { Vector3 }?
	local lid = ray(pos, UP * (half + 1))
	if not lid or never(lid) then return nil end
	for _, out in ipairs(CFG.Lips) do
		local way = h.flat * out
		if ray(pos, way) then return nil end
		local a = pos + way
		if not ray(a, UP * (half + 1.5)) then
			local b = a + UP * (half + 1.5)
			local o = M.over(ray, b - UP * 0.5, -h.flat, half, 2.5)
			if o then return { a, Vector3.new(a.X, math.max(o.to.Y, a.Y), a.Z), o.to } end
			if M.hold(ray, b, -h.flat, out + CFG.Reach) then return { a, b } end
			return nil
		end
	end
	return nil
end

local RING = table.create(8) :: { Vector3 }
for i = 1, 8 do RING[i] = Vector3.new(math.cos(i * math.pi / 4), 0, math.sin(i * math.pi / 4)) end

-- Is the body held from every side?
function M.shut(ray: Ray, pos: Vector3): boolean
	for _, d in ipairs(RING) do
		if not ray(pos - UP * 1, d * CFG.Shut) and not ray(pos + UP * 1, d * CFG.Shut) then return false end
	end
	return true
end

-- The nearest place a body fits, in sight of the last place it stood freely or of the body itself: never through a wall.
function M.free(fits: (Vector3) -> boolean, ray: Ray, pos: Vector3, good: Vector3?): Vector3?
	for _, far in ipairs(CFG.Ease.Far) do
		for _, up in ipairs(CFG.Ease.Up) do
			for _, d in ipairs(RING) do
				local p = pos + d * far + UP * up
				if ray(p, UP * -CFG.Ease.Floor) and (not ray(pos, p - pos) or not ray(pos, UP * up) and not ray(pos + UP * up, d * far) or good ~= nil and not ray(good, p - good)) and fits(p) then return p end
				if far == 0 then break end
			end
		end
	end
	return if good and fits(good) and (good - pos).Magnitude <= CFG.Ease.Most then good else nil
end

return M
