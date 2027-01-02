--!strict
-- WorldTouch: one place where effects say what they do to the ground, so grass (and later water or dust) can answer.
-- Put this ModuleScript in ReplicatedStorage, named "WorldTouch". Client only: nothing here goes over the network.
-- Owner: grass thread. Senders: strikes, creatures, magic. Listeners: the grass.
--
-- Public API
--   WorldTouch.send(kind, position, { Size, Strength, Direction, Length, Spread, Seconds, Id }) -> touch or nil
--       kind       "Cut" | "Burn" | "Bolt" | "Water" | "Blast" | "Wind" | "Bless" | "Charge" | "Warn" | "Press" | "Frost" | "Wither"
--                  (Warn: a ground warning is shown here; the grass lies low for Seconds so everyone can read it.
--                  Press: something heavy stands here, a foot or a body; the grass lies flat for Seconds)
--       Size       radius in studs (half the width when Length is given)
--       Strength   0 to 1. The move decides how hard the ground is hit: below WorldTouch.POWER (0.7) grass only
--                  bends, with a few blades nicked or singed; from there up it is cut, scorched or laid flat
--       Direction  where it goes, Length how far: a line instead of a circle (a wave, a gust, a drake's breath)
--       Spread     with Length: half the width at the far end, for a cone (Size is then the half width at the start)
--       Seconds    how long it takes to spread; for Warn and Press, how long it stays
--       Id         the same kind with the Id of a touch that still lives widens or prolongs that one. A Burn grows this
--                  way hit by hit; a Press that must last is sent again every few seconds, so players who arrive see it
--       nil when it is dropped: unknown kind, bad position or too far from the camera to be seen
--   WorldTouch.listen(fn) -> stop    fn(touch, widened) runs at once for every touch that is kept
--   WorldTouch.reach(touch, now)     how far it has spread, in the units of WorldTouch.field
--   WorldTouch.field(touch, x, z)    a spot is touched once reach >= field. A Burn, Frost or Wither has an uneven edge; flames
--                                    placed with the same two functions stand exactly on the scorch line.
--   WorldTouch.live(now)             the touches still remembered, oldest first (read only)
--   WorldTouch.setQuality(name)      "Lowest" | "Low" | "Medium" | "High"
--   WorldTouch.clear()
-- Fire on the ground is for the eye only. Damage belongs to the server.

export type Touch = {
	kind: string,
	position: Vector3,
	size: number,
	strength: number,
	direction: Vector3?, -- flat unit vector, only together with length
	length: number,
	spread: number, -- half width at the far end; equal to size when it is no cone
	seconds: number,
	id: any,
	t0: number,
	untilT: number, -- forgotten after this
	steps: { { from: number, to: number, t0: number, seconds: number } },
}

-- Seconds = default time to spread, Keep = seconds it is remembered after that, Max = largest radius
local KINDS: { [string]: { Seconds: number, Keep: number, Max: number } } = {
	Cut = { Seconds = 0.12, Keep = 0.5, Max = 12 },
	Burn = { Seconds = 0.7, Keep = 3, Max = 16 },
	Bolt = { Seconds = 0.5, Keep = 1, Max = 14 },
	Water = { Seconds = 0.5, Keep = 3, Max = 16 },
	Blast = { Seconds = 0.5, Keep = 1, Max = 40 },
	Wind = { Seconds = 0.4, Keep = 0.5, Max = 16 },
	Bless = { Seconds = 0.8, Keep = 2, Max = 16 },
	Charge = { Seconds = 0.25, Keep = 0.2, Max = 10 },
	Warn = { Seconds = 1, Keep = 0.3, Max = 40 },
	Press = { Seconds = 1.5, Keep = 0.3, Max = 40 },
	Frost = { Seconds = 0.7, Keep = 3, Max = 16 },
	Wither = { Seconds = 0.9, Keep = 3, Max = 16 },
}

-- Range = studs from the camera beyond which a touch is dropped, Live = how many are remembered at once
local QUALITY = {
	Lowest = { Range = 50, Live = 8 },
	Low = { Range = 80, Live = 14 },
	Medium = { Range = 120, Live = 24 },
	High = { Range = 160, Live = 32 },
}
local MAX_LENGTH = 80
local UNEVEN = { Burn = true, Frost = true, Wither = true } -- kinds with a ragged edge
local STAYS = { Warn = true, Press = true } -- kinds whose Seconds is how long they stay

local WorldTouch = { KINDS = KINDS, QUALITY = QUALITY, POWER = 0.7 }

local quality = QUALITY.High
local touches: { Touch } = {}
local listeners: { [number]: (Touch, boolean) -> () } = {}
local nextListener = 0

local function finite(n: any): boolean
	return type(n) == "number" and n == n and math.abs(n) < math.huge
end

local function number(value: any, default: number, low: number, high: number): number
	return math.clamp(if finite(value) then value else default, low, high)
end

local function forget(now: number)
	for i = #touches, 1, -1 do
		if now >= touches[i].untilT then table.remove(touches, i) end
	end
end

local function tell(touch: Touch, widened: boolean)
	for _, fn in listeners do
		-- one listener that fails must not stop the strike that sent the touch
		task.spawn(fn, touch, widened)
	end
end

function WorldTouch.reach(touch: Touch, now: number): number
	local far = 0
	for _, step in touch.steps do
		local left = 1 - math.clamp((now - step.t0) / step.seconds, 0, 1)
		far += (step.to - step.from) * (1 - left * left) -- fast at first, then slower
	end
	return far
end

-- -1.17 to 1.17: the same everywhere in the world, so two fires side by side burn one ragged edge
local function warp(x: number, z: number): number
	return 0.55 * math.sin(x * 1.7 + z * 0.9 + 1.3) + 0.4 * math.sin(z * 2.3 - x * 1.1 + 4) + 0.22 * math.sin(x * 4.1 + z * 3.7)
end

function WorldTouch.field(touch: Touch, x: number, z: number): number
	local dx, dz = x - touch.position.X, z - touch.position.Z
	local along = 0
	local direction = touch.direction
	local d
	if direction then
		along = dx * direction.X + dz * direction.Z
		local side = dz * direction.X - dx * direction.Z
		local past = if along < 0 then along elseif along > touch.length then along - touch.length else 0
		d = math.sqrt(side * side + past * past)
	else
		d = math.sqrt(dx * dx + dz * dz)
	end
	if direction and touch.spread ~= touch.size then
		d *= touch.size / (touch.size + (touch.spread - touch.size) * math.clamp(along / touch.length, 0, 1))
	end
	if UNEVEN[touch.kind] then d *= 1 + 0.17 * warp(x, z) end
	if direction then
		-- a line runs from its start to its end while it widens
		d = math.max(d, touch.size * math.clamp(along / touch.length, 0, 1))
	end
	return d
end

function WorldTouch.send(kind: string, position: Vector3, options: any?): Touch?
	local rules = KINDS[kind]
	if not rules or typeof(position) ~= "Vector3" then return nil end
	if not (finite(position.X) and finite(position.Y) and finite(position.Z)) then return nil end
	local o = if type(options) == "table" then options else {}
	local now = os.clock()
	forget(now)

	local size = number(o.Size, 4, 0.5, rules.Max)
	local strength = number(o.Strength, 1, 0, 1)
	local seconds = number(o.Seconds, rules.Seconds, 0.05, if STAYS[kind] then 60 else 5)

	if o.Id ~= nil then
		for _, touch in touches do
			if touch.kind == kind and touch.id == o.Id and now < touch.untilT then
				touch.strength = math.max(touch.strength, strength)
				touch.untilT = math.max(touch.untilT, now + seconds + rules.Keep)
				if size > touch.size then
					table.insert(touch.steps, { from = touch.size, to = size, t0 = now, seconds = if STAYS[kind] then 0.15 else seconds })
					touch.spread *= size / touch.size
					touch.size = size
				end
				tell(touch, true)
				return touch
			end
		end
	end

	local length = number(o.Length, 0, 0, MAX_LENGTH)
	local direction: Vector3? = nil
	if typeof(o.Direction) == "Vector3" and length > 0 then
		local flat = Vector3.new(o.Direction.X, 0, o.Direction.Z)
		if flat.Magnitude > 1e-3 then direction = flat.Unit end
	end
	if not direction then length = 0 end

	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - position).Magnitude > quality.Range + size + length then return nil end

	local touch: Touch = {
		kind = kind,
		position = position,
		size = size,
		strength = strength,
		direction = direction,
		length = length,
		spread = if direction then number(o.Spread, size, 0.5, 40) else size,
		seconds = seconds,
		id = o.Id,
		t0 = now,
		untilT = now + seconds + rules.Keep,
		steps = { { from = 0, to = size, t0 = now, seconds = if STAYS[kind] then 0.15 else seconds } },
	}
	while #touches >= quality.Live do table.remove(touches, 1) end
	table.insert(touches, touch)
	tell(touch, false)
	return touch
end

function WorldTouch.listen(fn: (Touch, boolean) -> ()): () -> ()
	nextListener += 1
	local mine = nextListener
	listeners[mine] = fn
	return function() listeners[mine] = nil end
end

function WorldTouch.live(now: number?): { Touch }
	forget(now or os.clock())
	return touches
end

function WorldTouch.setQuality(name: string)
	quality = (QUALITY :: any)[name] or quality
	while #touches > quality.Live do table.remove(touches, 1) end
end

function WorldTouch.clear()
	table.clear(touches)
end

return WorldTouch
