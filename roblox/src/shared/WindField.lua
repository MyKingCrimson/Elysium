-- Elysium: Ringbearers — the wind: one shared field every system reads
-- Put this ModuleScript in ReplicatedStorage, named "WindField".
-- Client only. WeatherFX feeds it once a frame (WindField.update); the grass,
-- trees, rain and workspace.GlobalWind all read the same field, so a gust that
-- bends the grass is the gust that leans the trees and slants the rain.
--
-- How the wind behaves
--   * Prevailing direction: the wind has a home direction (set by the server,
--     W_WindAngle) and only veers from it as the weather changes. The field
--     turns towards a new direction slowly (CFG.TurnSeconds), never snaps.
--   * Rhythm: the strength breathes. Long lulls where the air is nearly still,
--     a breeze that builds, then gusts that arrive in groups and die away.
--     It is made of a slow swell (about a minute), a gust train (about 10 s)
--     and a small flutter, all from smooth noise, so it never loops visibly.
--   * Gust fronts travel: the same signal is read later the further downwind
--     you are, so a gust sweeps across a field as a ragged line moving at
--     CFG.FrontSpeed. You see it coming through the grass before it reaches you.
--   * Time of day: calm at night and at dawn, freshening through the morning,
--     strongest mid-afternoon, easing at dusk (CFG.Diurnal).
--   * Weather sets the average strength and how gusty it is (WeatherData Wind
--     and Gust): fog is still, clear days have long lulls, storms rarely rest.
--   * Everyone sees the same gusts: the clock is the server's.
--
-- API
--   WindField.update(base, gustiness, angleDeg, clock, dt)  (WeatherFX only)
--   WindField.at(x, z) -> speed in studs/s at that spot, now
--   WindField.vector(x, z) -> Vector3 wind at that spot
--   WindField.direction() -> dx, dz (unit, eased)
--   WindField.level() -> 0..1 how gusty this moment is at the camera (for sound)
--   WindField.setLocal(fn(x, z) -> vx, vz, share 0..1) -> a place with a wind of its own (the great whirlpool); nil takes it away
--   WindField.localShare(x, z) -> 0..1 how much of that wind blows here

local WindField = {}

local CFG = {
	TurnSeconds = 45, -- time to swing most of the way to a new direction
	FrontSpeed = 15, -- studs per second gust fronts travel downwind
	FrontRagged = 3.5, -- seconds of unevenness along a front (0 = straight line)
	FrontPatch = 0.012, -- size of that unevenness across the wind (smaller = longer fronts)
	SwellSeconds = 50, -- length of the slow rise and fall (lulls happen in its troughs)
	GustSeconds = 9, -- spacing of gusts inside a windy spell
	LullFloor = 0.18, -- share of the wind left in a lull
	LullShare = 0.3, -- higher = more of the time is lull (gusty weather always has fewer)
	GustPeak = 1.0, -- extra wind at a gust's peak, times the weather's Gust
	Flutter = 0.08, -- small fast unevenness
	Ceiling = 1.8, -- a gust never exceeds this many times the weather's average wind
	-- strength through the day: { game hour, multiplier }
	Diurnal = { { 0, 0.6 }, { 5, 0.45 }, { 8, 0.7 }, { 12, 1.0 }, { 15, 1.15 }, { 18, 0.85 }, { 21, 0.65 }, { 24, 0.6 } },
}
WindField.CFG = CFG

local noise, clamp, floor = math.noise, math.clamp, math.floor

local base, gustiness, dayMul = 7, 0.25, 1
local dirX, dirZ = 1, 0 -- eased direction
-- the direction gust fronts travel along; it changes in steps with a
-- cross-fade, because turning it smoothly would slide the whole pattern
local patX, patZ = 1, 0
local oldX, oldZ, fade = 1, 0, 1
local camX, camZ = 0, 0

local function smooth(e0, e1, x)
	local t = clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function diurnal(h)
	local d = CFG.Diurnal
	for i = 1, #d - 1 do
		if h >= d[i][1] and h <= d[i + 1][1] then
			local t = (h - d[i][1]) / (d[i + 1][1] - d[i][1])
			return d[i][2] + (d[i + 1][2] - d[i][2]) * t
		end
	end
	return 1
end

local function now()
	-- kept small so the noise keeps its precision
	return workspace:GetServerTimeNow() % 86400
end

-- The rhythm at signal time tt: 0 = dead calm .. 1 = the weather's average
-- wind .. above 1 in a gust.
local function rhythm(tt)
	local swell = noise(tt / CFG.SwellSeconds, 3.7, 0.2) * 2 -- about -1..1
	-- gusty weather has shorter, rarer lulls
	local edge = CFG.LullShare * (1 - gustiness) - 0.6 * gustiness - 0.2
	local windy = smooth(edge - 0.5, edge + 0.45, swell)
	local train = noise(tt / CFG.GustSeconds, 11.3, 5.1) * 2
	local gust = math.max(0, train) ^ 1.5 * CFG.GustPeak * (0.3 + 0.7 * gustiness)
	local flutter = noise(tt / 1.7, 2.2, 8.8) * CFG.Flutter
	local r = CFG.LullFloor + (1 - CFG.LullFloor) * windy * (1 + gust) + flutter * windy
	-- soft ceiling: the strongest gusts flatten off instead of spiking
	local c = CFG.Ceiling
	return r < 1 and r or 1 + (c - 1) * (1 - math.exp(-(r - 1) / (c - 1)))
end

local function sample(x, z, px, pz, t)
	local along = x * px + z * pz
	local across = x * -pz + z * px
	local ragged = noise(across * CFG.FrontPatch, along * CFG.FrontPatch * 0.3, 4.4) * 2 * CFG.FrontRagged
	return rhythm(t - along / CFG.FrontSpeed + ragged)
end

local ownWind -- a place's own wind, see setLocal
function WindField.setLocal(fn)
	ownWind = fn
end

function WindField.localShare(x, z)
	if not ownWind then return 0 end
	local _, _, share = ownWind(x, z)
	return share
end

local function worldAt(x, z, t)
	t = t or now()
	local r = sample(x, z, patX, patZ, t)
	if fade < 1 then
		r = sample(x, z, oldX, oldZ, t) * (1 - fade) + r * fade
	end
	return math.max(0, base * dayMul * r)
end

local function blended(x, z, t)
	local s = worldAt(x, z, t)
	local wx, wz = dirX * s, dirZ * s
	if ownWind then
		local vx, vz, share = ownWind(x, z)
		wx, wz = wx + (vx - wx) * share, wz + (vz - wz) * share
	end
	return wx, wz
end

-- Wind speed (studs/s) at a spot.
function WindField.at(x, z, t)
	if not ownWind then return worldAt(x, z, t) end
	local wx, wz = blended(x, z, t)
	return math.sqrt(wx * wx + wz * wz)
end

function WindField.vector(x, z)
	local wx, wz = blended(x, z)
	return Vector3.new(wx, 0, wz)
end

function WindField.direction()
	return dirX, dirZ
end

-- 0..1: how hard it is blowing at the camera compared with a strong wind.
function WindField.level()
	return clamp(WindField.at(camX, camZ) / 30, 0, 1)
end

-- The average the rhythm moves around (for anything that wants the mean).
function WindField.mean()
	return base * dayMul
end

function WindField.update(newBase, newGust, angleDeg, clock, dt, cx, cz)
	base, gustiness = newBase, clamp(newGust, 0, 1)
	dayMul = diurnal(clock % 24)
	camX, camZ = cx or camX, cz or camZ
	local a = math.rad(angleDeg)
	local tx, tz = math.cos(a), math.sin(a)
	-- ease the direction (shortest way round)
	local k = 1 - math.exp(-dt * 3 / CFG.TurnSeconds)
	local nx, nz = dirX + (tx - dirX) * k, dirZ + (tz - dirZ) * k
	local m = math.sqrt(nx * nx + nz * nz)
	if m < 1e-3 then
		nx, nz, m = -dirZ, dirX, 1 -- exactly opposite: start turning
	end
	dirX, dirZ = nx / m, nz / m
	-- fronts follow the eased direction in 15-degree steps, cross-faded
	if fade < 1 then
		fade = math.min(1, fade + dt / 12)
	elseif dirX * patX + dirZ * patZ < math.cos(math.rad(15)) then
		oldX, oldZ, fade = patX, patZ, 0
		local q = math.rad(floor(math.deg(math.atan2(dirZ, dirX)) / 15 + 0.5) * 15)
		patX, patZ = math.cos(q), math.sin(q)
	end
end

return WindField
