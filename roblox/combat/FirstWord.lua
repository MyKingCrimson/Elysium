--!strict
-- Purpose: your own screen ahead of the server. Remembers what is already shown, so the server's later word for it is not played twice, and keeps a press made too early.
-- Dependencies: none. It only orders what your client shows: timing, hits and damage stay the server's.
-- Public: say(kind, word, now), heard(kind, word, now) -> boolean, waits(kind, now) -> boolean, late(kind, now, allowed) -> boolean, forget(kind?), keep(press), press(now) -> Press?, drop(), turn(from, to, dt, rate) -> radians

export type Press = { action: string, hold: boolean?, at: number, sure: boolean }
type Said = { word: string, at: number }

local LIFE = 1 -- seconds after which a word that never came is no longer waited for
local FRESH = 10 / 60 -- seconds a press that is not sure counts (AnimConfig.Input.BufferFrames)

local FirstWord = {}
local said: { [string]: { Said } } = {}
local kept: Press? = nil

function FirstWord.say(kind: string, word: string, now: number)
	local list = said[kind] or {}
	said[kind] = list
	table.insert(list, { word = word, at = now })
end

local function fresh(kind: string, now: number): { Said }?
	local list = said[kind]
	while list and list[1] and now - list[1].at > LIFE do table.remove(list, 1) end
	return if list and list[1] then list else nil
end

-- true: this is on screen already. Anything else means the server sees the fight differently: from then on only its words count, until your next press.
function FirstWord.heard(kind: string, word: string, now: number): boolean
	local list = fresh(kind, now)
	if list and list[1].word == word then
		table.remove(list, 1)
		return true
	end
	table.clear(said)
	return false
end

-- something of this kind is on screen that the server has not answered yet
function FirstWord.waits(kind: string, now: number): boolean
	return fresh(kind, now) ~= nil
end

-- a word the server should have answered long ago: it never said it
function FirstWord.late(kind: string, now: number, allowed: number): boolean
	local list = said[kind]
	local first = list and list[1]
	return first ~= nil and now - first.at > allowed
end

function FirstWord.forget(kind: string?)
	if kind then said[kind] = nil else table.clear(said) end
end

-- One press waits at most; a newer one takes its place.
function FirstWord.keep(press: Press) kept = press end
function FirstWord.drop() kept = nil end
function FirstWord.press(now: number): Press?
	if kept and not kept.sure and now - kept.at > FRESH then kept = nil end
	return kept
end

-- How far a body looking along `from` turns this frame to look along `to` (both flat): fast at first, soft at the end.
function FirstWord.turn(from: Vector3, to: Vector3, dt: number, rate: number): number
	local angle = math.atan2(from.Z * to.X - from.X * to.Z, from.X * to.X + from.Z * to.Z)
	return math.clamp(angle * (1 - math.exp(-22 * dt)), -rate * dt, rate * dt)
end

return FirstWord
