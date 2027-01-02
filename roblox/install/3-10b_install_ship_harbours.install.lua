-- Elysium: a ship at every harbour and landing, above and below, for the PLAYTEST file. Edit mode, command bar. No uploads, no models, can be run again.
-- After 3-09. The undo of 3-09 needs this one's undo first.
--   MODE "check"    changes nothing, says what fits
--   MODE "install"  only if everything fits
--   MODE "undo"     puts every line back and takes the new modules out
-- Built by roblox/ships/rework/build_harbours.py: do not edit.
local MODE = "install"
assert(MODE == "check" or MODE == "install" or MODE == "undo", "MODE is check, install or undo")
local KEEP = "ShipHarboursBackup" -- in ServerStorage: the old text of what is written whole

-- { name in ReplicatedStorage.Ships, length and sum of the text it replaces (0 = a new module), new text }
local WHOLE: { { any } } = {
	{ "BelowRocks", 0, 0, [=[
--!strict
-- Purpose: where rock, wreck and pier stand in the seas under the continent, as a hull meets them (from 12 studs under the water to 8 over it). Static data.
-- Dependencies: none. Made by roblox/ships/harbours/below.py from the solid shapes of the saved place: do not edit by hand, make it again when an island below moves.
-- Public: Digits, Waters[water] = { { name, x, z (corner), w, h (cells), cell (studs), rows (one bit a cell, six to a letter) } }.
return {
	Digits = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/",
	Waters = {
		under = {
			{ name = "RopeHarbour", x = -12896, z = -2640, w = 62, h = 33, cell = 16, rows = "AAAAAAAAAAAAAf/////AAAAAAAAAAQAAAAAAAAAEAAAAAAAAABAAAAAAAAAwQAAAAAAAAMEAAAAAAAADBAAAAAAAAAwQAAAAAAAAMEAAAAAAAAD/AAAAAAAAA8wAAAAA//wPMAAAAH///7zAAAAP////8wAAAP/////IAAAP/////yAAAP/7ct/8gAAD+wwIGfIAAA8cMCBg7AAAdsDAgYC4AAefAwIGAPgAPAAMCBgA8APgAAAgYANgHgAAAAAAAOD4AAAAAAABxwAAAAAAAAGAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA" },
			{ name = "HalfwayRock", x = 816, z = -2720, w = 35, h = 23, cell = 16, rows = "AAAAAAAAA7AAAB//4AAf//4AB///4AH//74AP4D/4A/AD7wD+AD3gH+AH/AP8Hf/Afge/8B/A8H4D8A4PwHYh5/AP/z3+Af///4B////gP////A8///+BgB//gAAA/wAAAAAAAA" },
			{ name = "HearthSpur", x = -6416, z = 3696, w = 54, h = 41, cell = 16, rows = "AAAAAAAAAAAAAAAAAAAIAAAAAQAAIAAAAAQAAIAAAAAQAAIAAAAAQAAIAAAAAQAAIAAAAAwAAIAAAAA0AAIAAAAAcAAIAAAAAcAAIA//4AcAAIAI+QAcAAIAT/YAcAAIAf/4AfAAIAWD8AfgAIAWB8AfgAIAWA8AfgAIAQB+AfgAIAwA+AfgAIAQB+AfgAIAQf2AfgAIAT/+AcAAIAX/+AQAAIAf/+AwAAIAf/+AwMAIAf/+AgOAIAf/0AnOAIAf/0Bv+AIAf/0Bv4HsB//3B/4P+B//3B/wP////3//AP3////+eAB3/5gsYAAA9/BgAAAAAB+BgAAAAAAABgAAAAAAABgAAAAAAABgAAAAAAAAAAAAA" },
			{ name = "Spine", x = -8880, z = 368, w = 32, h = 185, cell = 16, rows = "AAAAAAAAAEAAABBAAAAwwAAAMMAAADiAAABwwAAAcMAAAEDAAADA4AABwHAAA8A4AAPAGAADgBgAAYAYAADAGAAAwBAAAMAwAADAOAAA8DwAAHAYAABwHAAAEBwAABAcAAAQHAAAGBwAABA8AAAQPAAAcHgAB/DwAAfgwAAH4IAAB+CAAAfAgAAHwOAAB8BwAAfAMAAHwDgAA8A8AAHAPAAAgDgAAMB4AADA8AAA4cAAAOHAAADxgAAAMcAAABuAAAATAAAAEQAAABDAAAAwYAAAMCAAADAgAAAwIAAAMCAAADAgAAAwIAAAMCAAABBgAAAQwAAAEMAAADDAAAAwwAAAYMAAAeHAAAPDAAADgQAAAYHgAAEA4AABAGAAAwBgAAMAwAADAcAAAwGAAAMBAAAHAwAABwEAAAcBAAAHAQAABgHAAAIBgAADAYAAA4OAAAPD+AAA4/gAAPPgAAAx4AAAceQAAHGAAABxAAAAQQAAAEGAAABAgAAAQIAAAGCAAAAggAAAMfAAADD4AAA4eAAAGHwAAAx8AAAMfAAAHHwAABz8AAA8/AAAIPwAAGD8AABA/AAAQPwAAMBAAACAgAAAgOAAAMBgAADAQAAA4GAAAHDgAAAw4AAAMMAAADmAAAA5AAAAGQAAABiAAAAYgAAAOIAAADCAAAAggAAAIIAAAGCAAABwwAAAMMAAADjAAAAQwAAACMAAAAjAAAAIwAAAOGAAADhgAADgcAAD4DAAB+AwAAfg8AAH8HAAB/B4AAPweAAD8HAAA/gwAAP4OAAD+BgAABgYAAA4GAAAMBAAADAQAAAgEAAAIBAAAGAQAAAgEAAA4DAAAOAwAADgYAAAgGAAAYDAAACAwAAAgIAAAICAAABBAAAAQQAAAEEAAABBAAAAQQAAAMGAAADBwAAAweAAAGBwAABgOAAAIBwAAGAMAABgBAAAIAQAACAEAAAgBAAAIAQAACAIAAAgCAAAAAA" },
			{ name = "QuietIsle", x = -7712, z = -5312, w = 46, h = 24, cell = 16, rows = "AAAAAAAAAAAAAAAAAB//wAAAB///+AAA/////AAP/////AD/////+Af/gD//8D/+AH//4P/4AP//x//gA///D/+AAP/8P/4AA//w//gAD/+D/+AP//4H/6f///AP/////4Af/////AAf////wAAP///8AAAH//8AAAAG/4AAAAAAAAAAAAAAAAAA" },
			{ name = "FallsIsle", x = 5536, z = -1312, w = 48, h = 42, cell = 16, rows = "AAAAAAAAAAAHAAAAAAA//YAAAAH3/4AAAA/wA/AAAB5wAHgAADpwAB4AAH5wAAcAAH4wAAGAAD4gAAHAAB+AAADgACfmAABwAGH/+AA8AGb8DAA8AAAwBAA8AEAAAgAYAfAAAwAYP/+AAwAYD//AAwAcD/vgAwAIf+BgDwAMf8AwHgAcPwA4/gAcH4AM+AAYH8AH8AAYH/AAAAAYH/gAAAAwH/wAAABwG/4AAADgA/+AAAPgA//AAAfgAP/gAA/gAH/wAB8AAD/4AH4AAB/+A/4AAA//P+QAAAP//6AAAAAf/wAAAAAf4AAAAAAOQAAAAAAAAAAAAAAAAAAA" },
			{ name = "Tether", x = 7616, z = -3104, w = 24, h = 24, cell = 16, rows = "AAAAAAYAAAYAAE4AAG4ADv7gD//gB//AD+/gfc98P4f4H4PwGYMwP2/4PY/+D9/gD83gH8/gH//gGf8AAb8AAQMAAAEAAAAA" },
			{ name = "Coil", x = 12432, z = -960, w = 58, h = 45, cell = 16, rows = "AAAAAAAAAAAAAAAAAAAAAAAAH4AAAAAAAD/AAAAAAAAf4AAAAAcAAYAAAAAPwACgAAAAA+Af//AAAAHwP///gOAAcB/w//A8AAD/8A//jwAAP8AB//ngAA+AAB/+AAAHwAAB/+AAA+AAAD/8AEHwAAAH/wAY+AAAAH/gBjwAA4AP+AOeAAP4AP8A94AB/wAfwB3AAP/AB/AHcAA4cAA8AdwADvwAJ4A3gAP/AA34AeAA/8AHdgB4AB/wAd+ADwAD/AD/4APAAD8AP/gA/gAB4H/8AB+AADg//wAD8AAPH/yAAHwAA8f/AAAP4AB7/4AAcf+AHv/AADwf/AP/wAAOAf////AAA4AP//5sAAAAAD//s4AAAAAAAfxgAAAAYAA/DAAAAB4ADwAAAAAPgAPAAAAAAeAAMAAAAAAAAAAAAAAAAAAAAAA" },
			{ name = "BurningShore", x = 9712, z = -6144, w = 98, h = 51, cell = 16, rows = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQAAAAAAAAAAAAAAf///gAAf/////gB///////////////+f///////////////gAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHIAAAAAAAAAAPwAA/39AAAAAAAAAD/g/f///wAAAAAAAA///////8AAAAAAAAP///////AAAAAAAAD///////wAAAAAAAA///////8AAAAAAAAP///////AAAAAAAAD///////wAAAAAAAA///////8AAAAAAAAP///////AAAAAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAA" },
			{ name = "LongWall", x = 8768, z = 3280, w = 126, h = 61, cell = 16, rows = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAIAAAAAAAAAAAAAAAAAAD8PAAAAAAAAAAAAAABgABz+fgAAAAAAAPAAAAADgAD/+fwAAH8GAD/AAAAAD+b//+94AA/+H4P/AAAAA7+///9u8AB//n8//AAAAD/8/5//mcGd7+f8/+GAAB/+f////////h+P+/+PwADwAP////////g+Afx//4AfAAP////////gAAf/h4fgcAAP////////gAAAAAAH+AAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP////////gAAAAAAAAAAAP//////4AAAAAAAAAAAAAP//////4AAAAAAAAAAAAAP//////4AAAAAAAAAAAAAP//////4AAAAAAAAAAAAAP//////4AAAAAAAAAAAAAP//////4AAAAAAAAAAAAAP//////4AAAAAAAAAAAAAP//////4AAAAAAAAAAAAAP//////4AAAAAAAAAAAAAP//////4AAAAAAAAAAAAAP//////4AAAAAAAAAAAAAP//////4AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA" },
			{ name = "BellColumn", x = -1856, z = -6304, w = 18, h = 20, cell = 16, rows = "AAAAAAADgH/4H/4H/4H/8P/8P/8P/8H8+H8+H94H/8H/YH/AH4AAYAAYAAAA" },
			{ name = "BreathingWater", x = -14656, z = 3200, w = 57, h = 65, cell = 16, rows = "AAAAAAAAAAAAAAAAAAAAAAeAAAAAAAAf+AAAAAAAH38AAAAAAB8fwAAAAAAfB/AAAAAAHwD8AAAAAB8APwAAAAAPAA/AAAAADwAD4AAAAA8AAHgAAAAHAAAcAAAABwAABwAAAAMAAAOAAAADgAAB4AAAAYAAAPAAAADAAAA4AAAA4AAAHgAAAGAAAA8AAABwAAAHgAAAOAAAAcAAADwAAADgAAAcAAAAcAAADgAAADgAAA8AAAAOAAAHAAAABwAAA4AAAAOAAAHAAAABwAABwAAAAOB/4OAAAAAwe/hwAAAAGDh8MAAAAAwQDxgAAAAGCAOMAAAAAwQAxwAAAAGCAGOAAAAAwQAxwAAAAHDAGOAAAAA+QBxwAAAAH+AOPAAAABz4Dh4AAAAOHj4PAAAABgf+A4AAAAMAEAHgAAABgAAA8AAAAMAAAHgAAABAAAAcAAAAYAAADgAAADAAAAeAAAA4AAABwAAAGAAAAOAAAAwAAAAwAAAOAAAAGAAABgAAAAcAAAYAAAAD8AAPAAAAAP4ADwAAAAA/wD8AAAAAD/g/AAAAAAP+fgAAAAAA//4AAAAAAD/8AAAAAAAD8AAAAAAAAAAAAAAAAAAAAAAAAA" },
			{ name = "LowRoof", x = -9888, z = -5040, w = 9, h = 5, cell = 16, rows = "AB4fx+AA" },
			{ name = "LampField", x = 3440, z = -3104, w = 21, h = 13, cell = 16, rows = "AAAAAAAAB+AAf8B//g//+P3/w2/+AH/gAf8AD+AAQAAAAA" },
			{ name = "Upright", x = -2240, z = -992, w = 13, h = 11, cell = 16, rows = "AAAAABgFwfwf4P8AeADgAQAA" },
			{ name = "GiantsTools", x = -4112, z = 1120, w = 24, h = 12, cell = 16, rows = "AAAAAAAABgAABw+AHx+APh8APh44HgB4EAB4AAA4AAAAAAAA" },
			{ name = "PaleBanks", x = -5984, z = -2704, w = 42, h = 19, cell = 16, rows = "AAAAAAAAAAACAAAAAH/4AAAfv//AA/////AD/////AH/////AP////wAf////+Af/////wf/////+A/////+D/////+D/////+D/////8D//AP/wA//AD4AAHeAB4AAAAAAAA" },
			{ name = "DriftLine", x = 4224, z = 2368, w = 76, h = 24, cell = 16, rows = "AAAAAAAAAAAAAAMAAAAAAAAAAAAwAAAAAAAAAABDAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAANgBgAAAAAAAAA+AAAAAAAAAAADgAAAAAAAAAAAeAgAAAAAADgABwPCA4AAAAPwAAC+ADgAAC7/AAAD8AuAcH//+AADhiBAD5///4AAOAAOQfn///oAAAMA/hw////AwAA4B8OP///4DgABAAHA+f//2AAAAAAeDwx8PwAAAAAAQAAAABAAAAAAAAAAABwAAAAAAAAAAADAAAAAAAAAAAAAQAAAAAAAAAAAAA" },
		},
		core = {
			{ name = "CoreHall", x = 5056, z = -2112, w = 138, h = 134, cell = 64, rows = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAA4AAAAAAAAAAAAAAAAAAAAAB8AAAAAAAAAAAAAAAAAAAAAB8AAAAAAAAAAAAAAAAAAAAAAwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABwGAAAAAAAAAAAAAAAAAAAAD+PAAAAAAAAAAAAAAAAAAAAD+PgAAAAAAAAAAAAAAAAAAAD+PgAAAAAAAAAAAAAAAAAAAH+GAAAAAAAAAAAAAAAAAAAAD+AAAAAAAAAAAAAAAAAAAAAB/AAAAAAAAAAAAAAAAAAAAAA/AAAAAAAAAAAAAAAAAAAAAAeAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQAAAAAAAAAAAAAAGAAAAAAA4AAAAAAAAAAAAAAPAAAAAAB8AAAAAAAAAAAAAAfgAAAAAB8AAAAAAAAAAAAAAfgAAAAAA8AAAAAAAAAAAAAAPAAAAAAAIAAAAAAAAAAAAAAGAAAADAAAAAAAAAAAAAAAAAAAAAADgAAAAAAAAAAAAAAAAAAAAADAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMAAAAAAAAYAAAAAAAAAAAAAfgAAAAAAA8AAAAAAAAAAAAAfwAAAAAAAcAAAAAAAAAAAAAfwAAAAAAAYAAAAAAAAAAAOAfwAAAAAAAAAAAAAAAAAAAfAfwAAAAB8AAAAAAAAAAAAA/gfgAAAAD+AADgAAAAAAAAB/gfgAAAAB+AADgB8AAAAAAB/gGAAAAAB/AABAD8AAAAAAB/wAAAAAAB/AAAAD8AAAAAAB/gAAAAAAB/AAAAH4AAAAAAA+AOAAAAAA/AAAAHwAAAAAAYcAPAAAAAAeAAAAAAf/wAAAcAAPgAAADgGAAAAAD//4AAAIAAHgAAAH4AAAAAAHhc4AAAAAAHwAAAH4AAAAAAHAAYwAAAAADwAAAH4AAAAAADAAB4AAAAAAB8AAP4AAAABhgAAA8AAAAAAB8AAH4AAAAPwgAAAOAAAAAAB8AAAAAAAAfgAAAAAAAAAAAA4AAAAAAAAfAAAAAADwAAAAAAAAAAAAAA/AAAAAATwAAAAAAAAAAAAAB+gAAAAA74AAAAAAAAAAAAAD+wAAAAAb+AAAAAAAAAAAAAD9wAAAAAR8AAAAAAAAAAAAAD8AAAAAAB+AAAAAAAAAAAAAD4AAAAAAH+AAAAAAAAAAAAADwAAAAAAH+AAAAAAAAAAAAADgAAAAAAD8AAAAAAAAAAAAABAAAAAAADMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOAAAAAAAAAAAAAAAAAAAAAAOAAAAAAAgAAAAAAAAAAAAAAAAAAAAABwAAAAAAAAAAAAAAMAAAAAABwAAAAAAAAAAAAAAcAAAAAABwAAAAAAAAAAAAAAcAAAAAABwAAAAAAAMAAYAAAcAAAAAAAAAAAAAAA+AH8AAAcAAAAAAAAAAA8AAD+AP4AAAcAAAAAAAAAAA8AAD+Af4AAAMAAAAAAAAAAB/AAD+Af4AAAOAAAAAAAAAGB/gAD+A/4AAAAAAAAAAAAAHB/4AB8A/4AAHAAAAAAAAAAGA/8AD+B/wAAHAAAAAAABAAAA/8AD+D/wAAHAAAAAAABAAAA/8YB+D/gAAHAAAAAAADAAAAf+8B+B/8AAHgAAAAAAGAAAAf+8A+D/+AADgQAAAAAGAAAB/+4AIB/+AAAA4AAAAAEAAAH//YAAA3+AAAAwAAAAB8AAAH//AAAAH+AAAAYAAAAA4AAAH//AAAAH+AAAAMAAAABTAAAD//AAAAB8AAAAHAAAABHAAAD9/AAAAB4AWAAHgAAAfHAAADw/AAAAAAAeAAD4AAB8HAAAAAIAAAAAAAGAAA4AAP4AAAAAAAAAAAAAAAAAAfgAfwAAAAAAAAAAAAAAAAAAHkgfAAAAAAAAAAAAAAAAAAAAHgAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHAAAAAAAHgAAAAAAAAAAAAAfgAAAAAAHgAAAAAAAAAAAAAPAAAAAAAPwAAAAAAAAAAAAAOAAAAAAAf4AAAAAAAAAAAAAAAAAAAAAf4AAAAEAAAAAAAAAAAAAAAAfwAAAA+AAAAAAAAAAABAAAAPgAAAD+AAAAAAAAAAADgAAACAAAAD+AAAAAAAAAAABgAAAAAAAAD+AAAAAAAAAAAAAAAAAAAAAD+AAAAAAAAAAAAAAAAAAAAAB+AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4AAAAAAAAAAAAAAAAAAAAAA4AAAAAAAAAAAAAAAAAAAAAA4AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA/AAAAAAAAAAAAAAAAAAAAAY/AAAAAAAAAAAAAAAAAAAAA+/AAAAAAAAAAAAAAAAAAAAA+/AAAAAAAAAAAAAAAAAAAAA+/AAAAAAAAAAAAAAAAAAAAA+eAAAAAAAAAAAAAAAAAAAAAcAAAAAAAAAAAAAAAAAAAAAeAAAAAAAAAAAAAAAAAAAAAA/gAAAAAAAAAAAAAAAAAAAAA/wAAAAAAAAAAAAAAAAAAAAA/wAAAAAAAAAAAAAAAAAAAAA/wAAAAAAAAAAAAAAAAAAAAA/gAAAAAAAAAAAAAAAAAAAAAfAAAAAAAAAAAAAAAAAAAAAAGAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA" },
		},
	} :: { [string]: { any } },
}
]=] },
	{ "ShipWaters", 0, 0, [=[
--!strict
-- Purpose: which sea a ship lies in. Three waters lie one above the other (Sea); a ship is made in one of them and stays there. This gives her that water as a hull feels it, with the real rock of the islands below as its shores.
-- Dependencies: ReplicatedStorage.Sea (HarbourSea in the game), BelowRocks (the rock round every landing), ShipWhirl. Same on the server and on the client.
-- Public: of(y) -> water, upper, lowest() -> a server time of dead low tide. Every water has: id, base, height, level, depth, bed, covers, shore, deepness, region, current, hull (what ShipSim.step takes).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any
local Rocks = require(script.Parent:WaitForChild("BelowRocks")) :: any
local ShipWhirl = require(script.Parent:WaitForChild("ShipWhirl")) :: any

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
]=] },
	{ "HarbourBerths", 0, 0, [=[
--!strict
-- Purpose: where a ship lies at every harbour, pier and landing, above and below: fixed places that hold her at the lowest tide, clear of rock and piers, with an open way out to sea.
-- Dependencies: ShipConfig (sizes). The places were made by roblox/ships/harbours (plan.py, below.py) from the sea bed and the solid shapes of the saved place; play_harbours.luau tries every one.
-- Public: Places, class(hullId) -> "S" | "M" | "G", at(x, y, z) -> the harbour somebody stands or lies at, berths(place, hullId) -> places for her, nearest first; whence(x, z, toX, toZ) -> "north-west".

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any

-- S: up to 105 studs long and 5 deep. M: up to 156 and 11.2. G: the great ones. Each place: x, z, yaw; the first lies nearest to the desk.
local SIZES = { { id = "S", long = 105, draft = 5 }, { id = "M", long = 160, draft = 11.5 }, { id = "G", long = math.huge, draft = math.huge } }
local REACH = 650 -- studs round the desk that count as "at the pier"
local BEYOND = 200 -- and round the farthest place

export type Berth = { number }
-- desk: where the ship's book opens (x, y, z). at: its marker in ElysiumMap.Locations, when it has one. town: the place above it that has no water of its own: the book opens there too.
-- post: the map has nothing there yet, so a mooring post with a lamp stands at the desk. least: the desk lies on a height, and only somebody above this is there. most: no longer ship fits.
export type Place = { id: string, name: string, desk: { number }, at: string?, town: { any }?, post: boolean?, least: number?, most: number?, S: { Berth }, M: { Berth }, G: { Berth }, reach: number? }

local HarbourBerths = {}

HarbourBerths.Places = {
	{ id = "hearthholm", name = "Hearthholm wharf", desk = { -6657, 4, 5244 }, at = "hearthholm.wharf",
		S = { { -6555, 5365, 2.75 }, { -6665, 5435, 2.75 }, { -6465, 5355, -3.14 }, { -6565, 5475, -1.96 }, { -6395, 5335, -3.14 } },
		M = { { -6645, 5545, -1.57 }, { -6405, 5455, -1.57 }, { -6325, 5335, -3.14 }, { -6495, 5575, -0.79 } },
		G = { { -6415, 5635, -0.79 }, { -6215, 5405, 2.75 } } },
	{ id = "sirens_end", name = "Siren's End", desk = { 4672, 9, -3457 }, at = "sirens_end.quay",
		S = { { 4765, -3505, -1.57 }, { 4735, -3365, -3.14 }, { 4805, -3365, -3.14 }, { 4815, -3575, -1.57 }, { 4875, -3365, -3.14 } },
		M = { { 4915, -3505, -1.57 }, { 4785, -3725, -1.57 }, { 4785, -3175, -1.57 }, { 4965, -3575, -1.57 } },
		G = { { 4995, -3285, -3.14 }, { 4845, -3085, -1.57 } } },
	{ id = "dalbry", name = "Dalbry landing", desk = { -13515, 7, -5945 }, town = { "Dalbry", -13173, -6282 }, post = true,
		S = { { -13735, -5725, 0.79 }, { -13825, -5815, 0.79 }, { -13695, -5625, 1.57 }, { -13905, -5945, -3.14 }, { -13815, -5695, 0.79 } },
		M = { { -13925, -5805, 0.79 }, { -13745, -5555, 1.57 }, { -13985, -5975, -3.14 }, { -13895, -5665, 0.79 } },
		G = { { -14075, -5875, -3.14 }, { -14045, -5615, 1.18 } } },
	{ id = "stormwall", name = "StormWall landing", desk = { -18175, 2, -4955 }, town = { "StormWall", -17223, -4866 }, post = true,
		S = { { -18425, -5085, -0.39 }, { -18485, -4965, -0.39 }, { -18365, -5205, -0.39 }, { -18495, -5115, -0.39 }, { -18515, -4835, -3.14 } },
		M = { { -18565, -4965, -0.39 }, { -18435, -5255, -0.39 }, { -18565, -5155, -0.39 }, { -18585, -4785, -3.14 } },
		G = { { -18685, -4955, -3.14 }, { -18485, -5385, -0.39 } } },
	{ id = "ashenfell", name = "AshenFell landing", desk = { 3085, 8, -13425 }, town = { "AshenFell", 2870, -10263 }, post = true,
		S = { { 3145, -13695, 0.39 }, { 3215, -13725, 0.39 }, { 3135, -13805, -1.18 }, { 3315, -13745, 1.96 }, { 3255, -13835, 0.39 } },
		M = { { 3095, -13915, -1.96 }, { 3325, -13885, 0.39 }, { 3145, -13975, 1.18 }, { 2935, -13995, -1.96 } },
		G = { { 3155, -14075, 1.18 }, { 3345, -14105, 0.79 } } },
	{ id = "vessina", name = "Vessina's harbour", desk = { -5951, 101, 2239 }, at = "vessina.harbour", least = 60, most = 260, closed = true,
		S = { { -5913, 2091, -1.5708 }, { -6133, 2151, 0 }, { -5673, 2111, 1.5708 }, { -6133, 2291, 0 } },
		M = { { -5963, 2121, 1.83 }, { -6133, 2151, 0 }, { -5673, 2111, 1.5708 }, { -6133, 2291, 0 } },
		G = { { -5975, 2093, 1.7 } } },
	{ id = "fishing_bay", name = "The fishing bay", desk = { 346, 3, -2552 }, at = "fishing_bay.beach",
		S = { { 295, -2675, 0.79 }, { 325, -2765, 1.18 }, { 175, -2735, -0.39 }, { 395, -2845, 0.79 }, { 245, -2845, -0.39 } },
		M = { { 185, -2905, -0.39 }, { 345, -2945, 1.57 }, { 345, -3015, 1.57 }, { 165, -3035, -1.57 } },
		G = { { 445, -3155, -1.18 }, { 275, -3215, -0.79 } } },
	{ id = "ferry_isle", name = "Ferry Isle landing", desk = { 15645, 3, -4265 }, town = { "Ferry Isle", 15218, -4070 }, post = true,
		S = { { 15755, -4385, 0.39 }, { 15845, -4285, -2.36 }, { 15825, -4425, -2.75 }, { 15735, -4505, -1.18 }, { 15915, -4205, -0.79 } },
		M = { { 15915, -4385, 0 }, { 15835, -4555, -2.36 }, { 15985, -4345, -3.14 }, { 15965, -4095, -3.14 } },
		G = { { 16075, -4265, -3.14 }, { 15975, -4565, -2.36 } } },
	{ id = "below_RopeHarbour", name = "Rope Harbour", desk = { -12590, -2992, -2369.4 },
		S = { { -12585, -2265, 2.36 }, { -12645, -2465, -0.79 }, { -12445, -2285, -3.14 }, { -12745, -2445, 0 }, { -12685, -2225, -2.75 } },
		M = { { -12585, -2565, 1.57 }, { -12565, -2175, 2.36 }, { -12815, -2395, 0 }, { -12765, -2545, 1.57 } },
		G = { { -12395, -2145, 1.96 }, { -12705, -2075, -2.36 } } },
	{ id = "below_HalfwayRock", name = "Halfway Rock", desk = { 948, -2995.6, -2463 },
		S = { { 855, -2515, 0 }, { 945, -2355, -1.96 }, { 785, -2465, -3.14 }, { 835, -2325, -2.36 }, { 1035, -2305, 2.75 } },
		M = { { 845, -2625, 1.96 }, { 715, -2465, -3.14 }, { 895, -2235, 2.36 }, { 1105, -2265, 2.75 } },
		G = { { 835, -2725, -1.18 }, { 685, -2285, -2.36 } } },
	{ id = "below_HearthSpur", name = "Hearth Spur", desk = { -6030, -2995.8, 4190 },
		S = { { -5975, 4305, -3.14 }, { -6085, 4325, -3.14 }, { -6165, 4105, 0 }, { -5905, 4325, -3.14 }, { -6185, 4325, 1.57 } },
		M = { { -6035, 4425, -1.57 }, { -5835, 4355, -3.14 }, { -6215, 4395, -1.57 }, { -6175, 3955, 0 } },
		G = { { -6035, 4515, -1.57 }, { -5745, 4415, -3.14 } } },
	{ id = "below_Spine", name = "The Spine", desk = { -8427.7, -2995, 2116.6 },
		S = { { -8375, 2145, -0.79 }, { -8335, 2045, -1.96 }, { -8335, 2215, -0.79 }, { -8405, 2295, -2.36 }, { -8345, 1955, -1.96 } },
		M = { { -8235, 2125, -3.14 }, { -8645, 2065, 2.75 }, { -8285, 2305, -0.39 }, { -8345, 1875, -1.96 } },
		G = { { -8145, 2115, -3.14 }, { -8725, 2005, 2.75 } } },
	{ id = "below_QuietIsle", name = "Quiet Isle", desk = { -7456, -2997.4, -4980 },
		S = { { -7455, -4925, -1.57 }, { -7555, -4925, -3.14 }, { -7455, -4855, -1.57 }, { -7355, -4895, -3.14 }, { -7625, -4935, -3.14 } },
		M = { { -7455, -4785, -1.57 }, { -7285, -4865, -3.14 }, { -7635, -4825, -1.57 }, { -7695, -4965, -3.14 } },
		G = { { -7455, -4695, -1.57 }, { -7195, -4815, -3.14 } } },
	{ id = "below_FallsIsle", name = "Falls' Isle", desk = { 5578, -2995.6, -982 },
		S = { { 5515, -985, -3.14 }, { 5575, -1085, 1.57 }, { 5515, -885, 1.57 }, { 5445, -985, -3.14 }, { 5445, -1085, 1.57 } },
		M = { { 5535, -1155, 1.57 }, { 5535, -805, 1.57 }, { 5375, -965, -3.14 }, { 5575, -1225, 1.57 } },
		G = { { 5505, -715, 1.57 }, { 5285, -985, -3.14 } } },
	{ id = "below_Tether", name = "The Tether", desk = { 7746.8, -2995.1, -2797.8 },
		S = { { 7715, -2725, -1.96 }, { 7815, -2685, 2.75 }, { 7615, -2795, -3.14 }, { 7685, -2655, -1.96 }, { 7915, -2735, -3.14 } },
		M = { { 7545, -2795, -3.14 }, { 7685, -2575, -1.96 }, { 7595, -2975, -0.39 }, { 7855, -2585, -0.79 } },
		G = { { 8005, -2705, -3.14 }, { 7455, -2795, -3.14 } } },
	{ id = "below_Coil", name = "The Coil", desk = { 13128, -2995, -410 },
		S = { { 13225, -355, -2.75 }, { 13155, -285, -2.36 }, { 13295, -405, -2.75 }, { 13075, -225, -1.57 }, { 12955, -285, -3.14 } },
		M = { { 13275, -255, -0.79 }, { 13375, -415, -2.75 }, { 13125, -155, -1.57 }, { 12885, -255, -3.14 } },
		G = { { 13365, -195, -0.79 }, { 13415, -565, -2.75 } } },
	{ id = "below_BurningShore", name = "Burning Shore", desk = { 10534, -2995.6, -5360 },
		S = { { 10535, -5305, -1.96 }, { 10425, -5295, -3.14 }, { 10645, -5295, -3.14 }, { 10525, -5225, -1.96 }, { 10355, -5295, -3.14 } },
		M = { { 10715, -5265, -3.14 }, { 10465, -5165, -1.96 }, { 10625, -5145, -3.14 }, { 10285, -5265, -3.14 } },
		G = { { 10435, -5065, -1.96 }, { 10805, -5195, -3.14 } } },
	{ id = "below_LongWall", name = "Long Wall's gap", desk = { 10077.4, -2995, 3372.6 },
		S = { { 10095, 3315, 1.18 }, { 10075, 3475, -1.57 }, { 9995, 3275, -0.39 }, { 10125, 3245, 1.18 }, { 10175, 3495, -3.14 } },
		M = { { 10055, 3545, -1.57 }, { 10235, 3265, 0 }, { 9915, 3265, -0.39 }, { 10075, 3155, -1.57 } },
		G = { { 10095, 3635, -1.57 }, { 9825, 3225, -0.39 } } },
	{ id = "below_BellColumn", name = "The Bell Column", desk = { -1730, -2995, -6056 },
		S = { { -1675, -5995, 2.36 }, { -1805, -5995, -1.96 }, { -1875, -6075, 1.96 }, { -1775, -5905, -1.57 }, { -1615, -5945, -0.79 } },
		M = { { -1545, -6085, -0.39 }, { -1875, -6205, -3.14 }, { -1925, -5975, -2.36 }, { -1735, -5835, -1.57 } },
		G = { { -1485, -5965, -0.39 }, { -1695, -6345, -1.57 } } },
	{ id = "below_BreathingWater", name = "The Breathing Water", desk = { -13808, -2970.8, 3780 },
		S = { { -13725, 3785, -3.14 }, { -13785, 3905, -0.79 }, { -13765, 3645, -2.36 }, { -13655, 3775, -3.14 }, { -13895, 3625, -1.57 } },
		M = { { -13695, 3925, -0.79 }, { -13675, 3625, -2.36 }, { -13945, 3935, -1.96 }, { -13585, 3785, -3.14 } },
		G = { { -13905, 3525, -1.57 }, { -13805, 4065, -1.57 } } },
	{ id = "below_LowRoof", name = "The Low Roof", desk = { -9796, -2955.7, -4998.5 },
		S = { { -9795, -4935, -1.57 }, { -9795, -5065, 1.57 }, { -9905, -4995, -3.14 }, { -9685, -4995, -3.14 }, { -9795, -4865, -1.57 } },
		M = { { -9755, -4685, -1.57 }, { -9645, -5305, -1.96 }, { -9825, -5345, -1.57 }, { -9935, -4675, -1.57 } },
		G = { { -9515, -4735, 2.36 }, { -10065, -5295, -1.18 } } },
	{ id = "below_LampField", name = "The Lamp Field", desk = { 3620, -2998, -2942 },
		S = { { 3575, -2895, -2.75 }, { 3695, -2885, -1.57 }, { 3495, -2885, -2.75 }, { 3685, -2815, -1.57 }, { 3585, -3095, -1.18 } },
		M = { { 3795, -2895, -3.14 }, { 3535, -2775, -1.57 }, { 3445, -3025, -0.39 }, { 3765, -3085, -2.36 } },
		G = { { 3625, -2685, -1.57 }, { 3565, -3205, -1.57 } } },
	{ id = "below_Upright", name = "The Upright", desk = { -2102, -2994, -880 },
		S = { { -2125, -815, -1.96 }, { -2025, -895, -3.14 }, { -2125, -985, -1.18 }, { -2035, -755, -0.79 }, { -2245, -875, -3.14 } },
		M = { { -1955, -885, -3.14 }, { -2195, -745, -1.96 }, { -2155, -1055, -1.18 }, { -1975, -1015, -1.57 } },
		G = { { -2335, -905, -3.14 }, { -1865, -835, -3.14 } } },
	{ id = "below_GiantsTools", name = "The Giant's Tools", desk = { -4046, -2997.5, 1222 },
		S = { { -4105, 1255, -2.75 }, { -3985, 1275, 1.96 }, { -4085, 1135, -1.18 }, { -3985, 1105, 0.39 }, { -4045, 1365, -1.57 } },
		M = { { -4185, 1255, -2.75 }, { -4145, 1075, -1.18 }, { -3895, 1345, -1.57 }, { -3915, 1055, 0.39 } },
		G = { { -4045, 1455, -1.57 }, { -4285, 1265, -2.75 } } },
	{ id = "below_PaleBanks", name = "The Pale Banks", desk = { -5740, -2998.6, -2434 },
		S = { { -5735, -2375, -1.57 }, { -5635, -2395, -3.14 }, { -5745, -2305, -1.57 }, { -5845, -2345, -3.14 }, { -5615, -2295, -1.57 } },
		M = { { -5915, -2345, -3.14 }, { -5765, -2235, -1.57 }, { -5515, -2375, -1.57 }, { -5985, -2435, -3.14 } },
		G = { { -5735, -2145, -1.57 }, { -5805, -2725, 1.57 } } },
	{ id = "below_DriftLine", name = "The Drift Line", desk = { 4885, -2998.9, 2645 },
		S = { { 4845, 2695, -2.36 }, { 4955, 2725, 2.75 }, { 4885, 2525, 1.57 }, { 4795, 2755, -2.36 }, { 4765, 2545, -0.39 } },
		M = { { 5025, 2765, 2.75 }, { 4885, 2455, -1.57 }, { 4865, 2845, 1.96 }, { 4695, 2755, -2.75 } },
		G = { { 4885, 2365, -1.57 }, { 5095, 2845, 2.75 } } },
} :: { Place }

for _, p in HarbourBerths.Places do
	local far = REACH
	for _, size in SIZES do
		for _, b in (p :: any)[size.id] do
			far = math.max(far, math.sqrt((b[1] - p.desk[1]) ^ 2 + (b[2] - p.desk[3]) ^ 2) + BEYOND)
		end
	end
	p.reach = far
end

function HarbourBerths.class(hullId: string): string
	local hull = ShipConfig.hull(hullId)
	for _, size in SIZES do
		if hull.length <= size.long and hull.draft <= size.draft then
			return size.id
		end
	end
	return "G"
end

-- The nearest harbour within reach, in the same water. In the town above a landing one is at that landing.
function HarbourBerths.at(x: number, y: number, z: number): Place?
	local best, near = nil :: Place?, math.huge
	for _, p in HarbourBerths.Places do
		if math.abs(p.desk[2] - y) < 1400 and (not p.least or y > p.least) then
			local d = math.sqrt((x - p.desk[1]) ^ 2 + (z - p.desk[3]) ^ 2)
			local t = p.town
			if t then
				d = math.min(d, math.sqrt((x - t[2]) ^ 2 + (z - t[3]) ^ 2))
			end
			if d < (p.reach :: number) and d < near then
				best, near = p, d
			end
		end
	end
	return best
end

-- Every place there that carries her: her own size first, then the larger ones.
function HarbourBerths.berths(place: Place, hullId: string): { Berth }
	local list, own, found = {}, HarbourBerths.class(hullId), false
	if place.most and ShipConfig.hull(hullId).length > place.most then
		return list
	end
	for _, size in SIZES do
		found = found or size.id == own
		if found then
			for _, b in (place :: any)[size.id] do
				table.insert(list, b)
			end
		end
	end
	return list
end

local WINDS = { "east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east" }
function HarbourBerths.whence(x: number, z: number, toX: number, toZ: number): string
	return WINDS[math.round(math.atan2(toZ - z, toX - x) / (math.pi / 4)) % 8 + 1]
end

return HarbourBerths
]=] },
}
-- { script, { { old, new } ... } }: here others have lines of their own, they stay
local PATCHES: { { any } } = {
	{ "ReplicatedStorage.Ships.CompanyData", {
		{ [=[
	Desk = 14, -- studs from the harbour master's post within which the book opens
]=], [=[
	Desk = 14, -- studs from the harbour master's post within which the book opens
	RowFrom = 170, -- studs: a ship that lies further out than this is reached by her own boat, out and home
]=] },
		{ [=[

Data.HarbourOrder = { "hearthholm", "dalbry", "ashenfell", "stormwall", "sirens_end" }
]=], [=[

Data.Post = { Wood = Color3.fromRGB(74, 62, 50), Rope = Color3.fromRGB(128, 112, 84), Light = Color3.fromRGB(255, 196, 120) }
Data.HarbourOrder = { "hearthholm", "dalbry", "ashenfell", "stormwall", "sirens_end" }
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipConfig", {
		{ [=[
	SlopePull = 1.05, -- how hard a wave face drags the ship down it: labouring up a great wave, surfing down its back
]=], [=[
	SlopePull = 1.05, -- how hard a wave face drags the ship down it: labouring up a great wave, surfing down its back
	AnchorGrip = 1.2, -- how fast an anchored ship loses her way (share a second)
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipSim", {
		{ [=[
export type Input = { sail: number, rudder: number, brace: boolean }
export type Mods = { speed: number?, turn: number?, sails: number?, drag: number?, flood: number?, list: number?, accel: number?, slope: number?, load: number? }
]=], [=[
export type Input = { sail: number, rudder: number, brace: boolean }
export type Mods = { speed: number?, turn: number?, sails: number?, drag: number?, flood: number?, list: number?, accel: number?, slope: number?, load: number?, held: boolean? }
]=] },
		{ [=[
	local cx, cz = 0, 0
	if sea.current then
]=], [=[
	local cx, cz = 0, 0
	if mods.held then -- at anchor: the sea lifts and rocks her, but carries her nowhere
		local keep = exp(-C.AnchorGrip * dt)
		s.u *= keep
		s.w *= keep
		s.r *= keep
	elseif sea.current then
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipWorld", {
		{ [=[
	hands: { [string]: number }, -- what the state of the crew does just now (Company.crew)
]=], [=[
	hands: { [string]: number }, -- what the state of the crew does just now (Company.crew)
	held: boolean?, -- at anchor where she was put, until the first sail is set
	sea: any?, water: string?, -- the sea she lies in when it is not the world's own, and its name: ships in two waters, one above the other, never meet
]=] },
		{ [=[
	local state = ShipSim.new(hullId, x, z, yaw, self.t or t)
	state.y = self.sea.height(x, z, state.t)
	local ship: Ship = {
		id = self.nextId, hull = hullId, state = state, damage = ShipDamage.new(hullId, o.stats),
		owner = o.owner, helm = nil, crew = {}, captain = o.captain,
		input = { sail = 0, rudder = 0, brace = false }, ready = {}, holds = {},
		base = table.clone(o.stats or {}), still = false, lashed = nil, line = nil, firedAt = -1000, ramAt = -10, waveAt = -10, left = nil, stats = o.stats or {}, boons = nil, hands = {}, fit = o.fit or {}, spend = o.spend,
]=], [=[
	local state = ShipSim.new(hullId, x, z, yaw, self.t or t)
	local sea = o.sea or self.sea
	state.y = sea.height(x, z, state.t)
	local ship: Ship = {
		id = self.nextId, hull = hullId, state = state, damage = ShipDamage.new(hullId, o.stats),
		owner = o.owner, helm = nil, crew = {}, captain = o.captain,
		input = { sail = 0, rudder = 0, brace = false }, ready = {}, holds = {},
		base = table.clone(o.stats or {}), still = false, lashed = nil, line = nil, firedAt = -1000, ramAt = -10, waveAt = -10, left = nil, stats = o.stats or {}, boons = nil, hands = {}, fit = o.fit or {}, spend = o.spend, sea = sea, water = o.water, held = o.held == true,
]=] },
		{ [=[
	if key == "gust" then
		ship.input.sail, ship.state.sail = 3, 3
]=], [=[
	if key == "gust" then
		ship.input.sail, ship.state.sail, ship.held = 3, 3, false
]=] },
		{ [=[
	ship.input.sail = set
]=], [=[
	ship.input.sail = set
	if set > 0 then
		ship.held = false -- the first sail weighs the anchor
	end
]=] },
		{ [=[
		(shot :: any).by = who
		table.insert(self.shots, { shot = shot, from = ship.id })
]=], [=[
		(shot :: any).by = who
		table.insert(self.shots, { shot = shot, from = ship.id, sea = ship.sea, water = ship.water })
]=] },
		{ [=[
				local reach = ShipConfig.hull(ship.hull).length * 0.5 + 14
				if id ~= f.from and abs(ship.state.x - x) < reach and abs(ship.state.z - z) < reach then
]=], [=[
				local reach = ShipConfig.hull(ship.hull).length * 0.5 + 14
				if id ~= f.from and ship.water == f.water and abs(ship.state.x - x) < reach and abs(ship.state.z - z) < reach then
]=] },
		{ [=[
			end
			if not over and y < self.sea.height(x, z, t1) then
				local lasts = ShipConfig.weapon(p.weapon).lasts
				if lasts then
					if #self.casks >= Combat.Oil.Keeps then
						table.remove(self.casks, 1)
					end
					table.insert(self.casks, { x = x, z = z, from = f.from, till = t1 + lasts })
				end
				self.emit("splash", x, z, p, t1, f.from)
]=], [=[
			end
			if not over and y < (f.sea or self.sea).height(x, z, t1) then
				local lasts = ShipConfig.weapon(p.weapon).lasts
				if lasts and not f.water then
					if #self.casks >= Combat.Oil.Keeps then
						table.remove(self.casks, 1)
					end
					table.insert(self.casks, { x = x, z = z, from = f.from, till = t1 + lasts })
				end
				self.emit("splash", x, z, p, t1, f.from, f.water)
]=] },
		{ [=[
	local s = ship.state
	local r, foam, sx, sz = self.sea.whirl(s.x, s.z, s.t)
]=], [=[
	local s = ship.state
	local r, foam, sx, sz = ship.sea.whirl(s.x, s.z, s.t)
]=] },
		{ [=[
	if ring == #Maelstrom.Rings then
		ship.gone, ship.plunge = s.t, ShipWhirl.plunge(self.sea, s)
]=], [=[
	if ring == #Maelstrom.Rings then
		ship.gone, ship.plunge = s.t, ShipWhirl.plunge(ship.sea, s)
]=] },
		{ [=[
local function stepShip(self: World, ship: Ship, wind: ShipSim.Wind, dt: number)
	local s, d = ship.state, ship.damage
]=], [=[
local function stepShip(self: World, ship: Ship, wind: ShipSim.Wind, dt: number)
	local s, d, sea = ship.state, ship.damage, ship.sea
]=] },
		{ [=[
	m.accel, m.slope, m.load = (ship.stats.accel or 1) * (hands.accel or 1), ship.stats.slopePull or 1, hands.load or 0
]=], [=[
	m.accel, m.slope, m.load = (ship.stats.accel or 1) * (hands.accel or 1), ship.stats.slopePull or 1, hands.load or 0
	m.held = ship.held and not ship.line and not ship.lashed and not ship.damage.sinkingAt
]=] },
		{ [=[
		ship.input.sail, ship.input.rudder, ship.input.brace = 0, 0, false
		ShipSim.step(s, ship.input, self.sea, wind, dt)
		local down = ShipWorld.sunk(ship.hull, k)
		s.y = self.sea.height(s.x, s.z, s.t) - down
]=], [=[
		ship.input.sail, ship.input.rudder, ship.input.brace = 0, 0, false
		ShipSim.step(s, ship.input, sea, wind, dt)
		local down = ShipWorld.sunk(ship.hull, k)
		s.y = sea.height(s.x, s.z, s.t) - down
]=] },
		{ [=[
	end
	ShipSim.step(s, ship.input, self.sea, wind, dt)
	local wasMast, wasCrippled, wasSinking = d.mast, d.crippled, d.sinkingAt
	ShipDamage.tick(d, dt, s.t)
	if s.dig > Combat.Oil.Soaks then
		ship.soakedAt = s.t
	end
	if self.sea.whirl then
]=], [=[
	end
	ShipSim.step(s, ship.input, sea, wind, dt)
	local wasMast, wasCrippled, wasSinking = d.mast, d.crippled, d.sinkingAt
	ShipDamage.tick(d, dt, s.t)
	if s.dig > Combat.Oil.Soaks then
		ship.soakedAt = s.t
	end
	if sea.whirl then
]=] },
		{ [=[
		local r = hull.beam
		local gx = (self.sea.height(s.x + r, s.z, s.t) - self.sea.height(s.x - r, s.z, s.t)) / (2 * r)
		local gz = (self.sea.height(s.x, s.z + r, s.t) - self.sea.height(s.x, s.z - r, s.t)) / (2 * r)
]=], [=[
		local r = hull.beam
		local gx = (sea.height(s.x + r, s.z, s.t) - sea.height(s.x - r, s.z, s.t)) / (2 * r)
		local gz = (sea.height(s.x, s.z + r, s.t) - sea.height(s.x, s.z - r, s.t)) / (2 * r)
]=] },
		{ [=[
			for id2, b in self.ships do
				if id2 > id and not a.damage.sinkingAt and not b.damage.sinkingAt and not a.gone and not b.gone then
]=], [=[
			for id2, b in self.ships do
				if id2 > id and a.water == b.water and not a.damage.sinkingAt and not b.damage.sinkingAt and not a.gone and not b.gone then
]=] },
		{ [=[

function ShipWorld.near(self: World, x: number, z: number, radius: number): { any }
	local list = {}
	for id, ship in self.ships do
		local s = ship.state
		local dx, dz = s.x - x, s.z - z
		if dx * dx + dz * dz <= radius * radius then
]=], [=[

-- water: the name of a sea below; nil: the sea under the sky
function ShipWorld.near(self: World, x: number, z: number, radius: number, water: string?): { any }
	local list = {}
	for id, ship in self.ships do
		local s = ship.state
		local dx, dz = s.x - x, s.z - z
		if ship.water == water and dx * dx + dz * dz <= radius * radius then
]=] },
		{ [=[
	local a, b = self.ships[id], self.ships[targetId]
	if not a or not b or a == b then
]=], [=[
	local a, b = self.ships[id], self.ships[targetId]
	if not a or not b or a == b or a.water ~= b.water then
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipCaptain", {
		{ [=[
		local s = ship.state
		if world.heat then
]=], [=[
		local s = ship.state
		if world.heat and not ship.water then -- nothing burns on the seas below
]=] },
		{ [=[
		for id, other in world.ships do
			if id ~= ship.id and not other.captain and not other.damage.sinkingAt and not other.lashed and hostile(other) then
]=], [=[
		for id, other in world.ships do
			if id ~= ship.id and other.water == ship.water and not other.captain and not other.damage.sinkingAt and not other.lashed and hostile(other) then
]=] },
		{ [=[
		local s = ship.state
		if world.sea.whirl then
			local r, foam, sx, sz = world.sea.whirl(s.x, s.z, s.t)
]=], [=[
		local s = ship.state
		if ship.sea.whirl then
			local r, foam, sx, sz = ship.sea.whirl(s.x, s.z, s.t)
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipFleet", {
		{ [=[
local ShipLoad = require(Ships:WaitForChild("ShipLoad")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any
]=], [=[
local ShipLoad = require(Ships:WaitForChild("ShipLoad")) :: any
local ShipWaters = require(Ships:WaitForChild("ShipWaters")) :: any
]=] },
		{ [=[

local sea = ShipWhirl.over({ height = Sea.height, ground = Sea.bed, current = Sea.current, keep = Sea.keep }, Sea.whirl)
ShipFleet.sea = sea
]=], [=[

ShipFleet.sea = ShipWaters.upper.hull
]=] },
		{ [=[
	local fit = d.fit or {}
	local ship = {
		id = d.id, hull = d.hull, owner = d.owner, helm = d.helm, npc = d.npc, health = d.health, maxHealth = d.maxHealth, flags = 0, fit = fit, holds = {},
		sinkingAt = d.sinkingAt, predict = ShipPredict.new(s, sea, wind), long = math.sqrt(hull.length ^ 2 + (hull.mast.top or hull.length) ^ 2) / 2, modelAt = 0,
]=], [=[
	local fit = d.fit or {}
	local water = ShipWaters.of(s.y) -- the sea she was put into; she stays in it
	local ship = {
		water = water,
		id = d.id, hull = d.hull, owner = d.owner, helm = d.helm, npc = d.npc, health = d.health, maxHealth = d.maxHealth, flags = 0, fit = fit, holds = {},
		sinkingAt = d.sinkingAt, predict = ShipPredict.new(s, water.hull, wind), long = math.sqrt(hull.length ^ 2 + (hull.mast.top or hull.length) ^ 2) / 2, modelAt = 0,
]=] },
		{ [=[
	end
	p:server(packed, { sails = mSails, speed = mSpeed, turn = mTurn, drag = mDrag, list = mList, accel = mAccel, slope = mSlope, load = mLoad }, steering and lag or 0)
]=], [=[
	end
	p:server(packed, { sails = mSails, speed = mSpeed, turn = mTurn, drag = mDrag, list = mList, accel = mAccel, slope = mSlope, load = mLoad, held = bit32.btest(flags, 2048) }, steering and lag or 0)
]=] },
		{ [=[
	if ship.sinkingAt then
		pose.y = Sea.height(pose.x, pose.z, now) - sinkOffset(ship, now)
]=], [=[
	if ship.sinkingAt then
		pose.y = ship.water.height(pose.x, pose.z, now) - sinkOffset(ship, now)
]=] },
		{ [=[
	local c, pose, s = ship.crew, ship.pose, ship.predict.sim
	local brace = ship.predict.input.brace
]=], [=[
	local c, pose, s = ship.crew, ship.pose, ship.predict.sim
	local brace, sea = ship.predict.input.brace, ship.water.hull
]=] },
		{ [=[
	frameNo += 1
]=], [=[
	frameNo += 1
	local here = ShipWaters.of(eye.Y)
]=] },
		{ [=[
		local far = math.sqrt((s.x - eye.X) ^ 2 + (s.z - eye.Z) ^ 2)
		if far >= Net.Interest then
]=], [=[
		local far = math.sqrt((s.x - eye.X) ^ 2 + (s.z - eye.Z) ^ 2)
		if far >= Net.Interest or ship.water ~= here then -- (or she sails in another sea, over or under this one)
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipHud", {
		{ [=[
local ShipHud = {}
local sea, wind = ShipFleet.sea, ShipFleet.wind
]=], [=[
local ShipHud = {}
local wind = ShipFleet.wind
]=] },
		{ [=[
	local r, foam, sx, sz = nil, 0, 0, 0
]=], [=[
	local r, foam, sx, sz = nil, 0, 0, 0
	local sea = ship.water.hull
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipView", {
		{ [=[
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any
]=], [=[
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local ShipWaters = require(script.Parent:WaitForChild("ShipWaters")) :: any
]=] },
		{ [=[
			local at = Vector3.new(x, y, z)
			if y < Sea.height(x, z, now) or now - s.born > CFG.BoltLife then
]=], [=[
			local at = Vector3.new(x, y, z)
			if y < ShipWaters.of(s.y).height(x, z, now) or now - s.born > CFG.BoltLife then
]=] },
		{ [=[
			local sink = 20 * (math.clamp(1 - k * 30, 0, 1) + math.clamp(k * 30 - 29, 0, 1)) -- comes up out of the race, goes down at the brim
			local y = Sea.height(x, z, now)
			local gx, gz = Sea.height(x + 9, z, now) - y, Sea.height(x, z + 9, now) - y
]=], [=[
			local sink = 20 * (math.clamp(1 - k * 30, 0, 1) + math.clamp(k * 30 - 29, 0, 1)) -- comes up out of the race, goes down at the brim
			local sea = ShipWaters.upper -- the only sea with a great whirlpool
			local y = sea.height(x, z, now)
			local gx, gz = sea.height(x + 9, z, now) - y, sea.height(x, z + 9, now) - y
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipClient", {
		{ [=[
local ShipEvents = require(Ships:WaitForChild("ShipEvents")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any
]=], [=[
local ShipEvents = require(Ships:WaitForChild("ShipEvents")) :: any
local ShipWaters = require(Ships:WaitForChild("ShipWaters")) :: any
]=] },
		{ [=[
	local pose = ship.predict.pose
	return { hull = ship.hull, pose = pose, brace = ship.predict.input.brace, wet = pose.wet or 1, slope = ShipDeck.felt(ship.hull, pose, ShipFleet.sea) }
]=], [=[
	local pose = ship.predict.pose
	return { hull = ship.hull, pose = pose, brace = ship.predict.input.brace, wet = pose.wet or 1, slope = ShipDeck.felt(ship.hull, pose, ship.water.hull) }
]=] },
		{ [=[
local waterAt = 0
local function water(x: number, z: number): number
	return Sea.height(x, z, waterAt)
]=], [=[
local waterAt = 0
local seaHere: any = ShipWaters.upper -- the sea the eye is in, or over
local function water(x: number, z: number): number
	return seaHere.height(x, z, waterAt)
]=] },
		{ [=[
	local eye = lens and lens.CFrame.Position or Vector3.zero
	waterAt = now
]=], [=[
	local eye = lens and lens.CFrame.Position or Vector3.zero
	waterAt, seaHere = now, ShipWaters.of(eye.Y)
]=] },
		{ [=[
	guard:run("bolts", ShipView.frame, now)
	guard:run("wrecks", ShipView.wrecks, ShipWhirl.at(SeaConfig, eye.X, eye.Z), now)
]=], [=[
	guard:run("bolts", ShipView.frame, now)
	guard:run("wrecks", ShipView.wrecks, seaHere == ShipWaters.upper and ShipWhirl.at(SeaConfig, eye.X, eye.Z) or nil, now)
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipHelm", {
		{ [=[
local ShipFooting = require(Ships:WaitForChild("ShipFooting")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any
]=], [=[
local ShipFooting = require(Ships:WaitForChild("ShipFooting")) :: any
local ShipWaters = require(Ships:WaitForChild("ShipWaters")) :: any
]=] },
		{ [=[
local awaited: { id: number, till: number }? = nil
local seen: any = {
	look = look,
	sea = function(x: number, z: number): number
		return Sea.height(x, z, workspace:GetServerTimeNow())
]=], [=[
local awaited: { id: number, till: number }? = nil
local seen: any
seen = {
	look = look, water = ShipWaters.upper,
	sea = function(x: number, z: number): number
		return seen.water.height(x, z, workspace:GetServerTimeNow())
]=] },
		{ [=[
	if b and not want.brace then
		local n = ShipGunnery.preview(ship.predict.sim, b, look.yaw, look.pitch + CFG.Level, Sea.height, points, Vector3.new)
]=], [=[
	if b and not want.brace then
		local n = ShipGunnery.preview(ship.predict.sim, b, look.yaw, look.pitch + CFG.Level, ship.water.height, points, Vector3.new)
]=] },
		{ [=[
	seen.aspect = lens.ViewportSize.X / math.max(lens.ViewportSize.Y, 1)
	seen.whirl = Sea.whirl and Sea.whirl(seen.pose.x, seen.pose.z, now) or nil
]=], [=[
	seen.aspect = lens.ViewportSize.X / math.max(lens.ViewportSize.Y, 1)
	seen.water = ship.water
	local whirl = ship.water.hull.whirl
	seen.whirl = whirl and whirl(seen.pose.x, seen.pose.z, now) or nil
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipStation", {
		{ [=[
local ShipFleet = require(Ships:WaitForChild("ShipFleet")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any
]=], [=[
local ShipFleet = require(Ships:WaitForChild("ShipFleet")) :: any
local ShipWaters = require(Ships:WaitForChild("ShipWaters")) :: any
]=] },
		{ [=[
	Marks = 8,
]=], [=[
	Marks = 8,
	MineHigh = 46, MineLives = 900, -- the mark over my own ship, from where she was put until I am aboard: studs over the water, seconds at most
]=] },
		{ [=[
local points = table.create(64, Vector3.zero)
]=], [=[
local points = table.create(64, Vector3.zero)
local MINE = "yours" -- the key of the mark over my own ship
]=] },
		{ [=[
		local root = other and other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if now > m.till or m.userId and not root then
]=], [=[
		local root = other and other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if now > m.till or m.userId and not root or m.key == MINE and (not ship or client.ship() == ship) then
]=] },
		{ [=[
			-- over somebody in the water it follows the body, also when they dive
			local at = root and root.Position + Vector3.new(0, 5, 0) or Vector3.new(m.x, Sea.height(m.x, m.z, now) + 34, m.z)
]=], [=[
			-- over somebody in the water it follows the body, also when they dive
			local at = root and root.Position + Vector3.new(0, 5, 0) or Vector3.new(m.x, (if ship then ship.water else ShipWaters.of(lens and lens.CFrame.Position.Y or 0)).height(m.x, m.z, now) + (ship and ship.keys and m.key == MINE and CFG.MineHigh or 34), m.z)
]=] },
		{ [=[

-- dive: they went on purpose (the attribute SeaDive of the diving code)
]=], [=[

-- My ship lies here: until I am aboard.
function on.yours(shipId: number, name: string)
	local ship = client.byId(shipId)
	if ship then
		mark(MINE, name, ship.predict.pose.x, ship.predict.pose.z, CFG.MineLives, shipId, nil)
	end
end

-- dive: they went on purpose (the attribute SeaDive of the diving code)
]=] },
		{ [=[
	ShipControls.show(CFrame.new(x, y, z) * CFrame.Angles(0, pose.yaw + look.yaw, 0) * CFrame.Angles(look.pitch, 0, pose.roll * 0.15))
	local n = ShipGunnery.preview(ship.predict.sim, b, look.yaw, look.pitch + CFG.Level, Sea.height, points, Vector3.new)
]=], [=[
	ShipControls.show(CFrame.new(x, y, z) * CFrame.Angles(0, pose.yaw + look.yaw, 0) * CFrame.Angles(look.pitch, 0, pose.roll * 0.15))
	local n = ShipGunnery.preview(ship.predict.sim, b, look.yaw, look.pitch + CFG.Level, ship.water.height, points, Vector3.new)
]=] },
	} },
	{ "ReplicatedStorage.Ships.CompanyClient", {
		{ [=[
		end, { Size = off(150, 40), Parent = foot }, "primary")
		yours.Active = view.place.harbour ~= nil
]=], [=[
		end, { Size = off(150, 40), Parent = foot }, "primary")
		yours.Active = view.place.pier ~= nil
]=] },
		{ [=[
		end, { Size = off(180, 40), Parent = foot }, "primary")
		b.Active = view.place.harbour ~= nil
]=], [=[
		end, { Size = off(180, 40), Parent = foot }, "primary")
		b.Active = view.place.pier ~= nil
]=] },
		{ [=[
	UI.padding(page, 22, 26)
	UI.text("Eyebrow", view.crew and "Captain " .. view.crew or harbour and harbour.name or view.out and "At sea" or "Ashore", { Size = U(1, -260, 0, 16), Parent = page })
]=], [=[
	UI.padding(page, 22, 26)
	UI.text("Eyebrow", view.crew and "Captain " .. view.crew or (harbour and harbour.name or view.place.pierName) or view.out and "At sea" or "Ashore", { Size = U(1, -260, 0, 16), Parent = page })
]=] },
		{ [=[

local function onTick(dread: number, rate: number, why: string, hands: number, stores: number, oil: number, timber: number, canvas: number, lamp: boolean, mending: boolean, harbour: string?, most: number?)
	if view then
		local c = view.c
		c.dread, c.hands, c.lamp = dread, hands, lamp
		c.hold.stores, c.hold.oil, c.hold.timber, c.hold.canvas = stores, oil, timber, canvas
		view.mending, view.rate, view.why, view.place.harbour = mending, rate, why, harbour
]=], [=[

local function onTick(dread: number, rate: number, why: string, hands: number, stores: number, oil: number, timber: number, canvas: number, lamp: boolean, mending: boolean, harbour: string?, most: number?, pier: string?, pierName: string?)
	if view then
		local c = view.c
		c.dread, c.hands, c.lamp = dread, hands, lamp
		c.hold.stores, c.hold.oil, c.hold.timber, c.hold.canvas = stores, oil, timber, canvas
		view.mending, view.rate, view.why, view.place.harbour = mending, rate, why, harbour
		view.place.pier, view.place.pierName = pier, pierName
]=] },
	} },
	{ "ServerScriptService.ShipService", {
		{ [=[
-- Purpose: owns every ship on the server: runs ShipWorld on the clock, checks what clients ask, tells those in range.
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, ShipSim, ShipWorld, ShipCaptain, ShipDeck), ReplicatedStorage.Sea; hooks GiveItem; optional LeviathanService, SeaFavourService.
-- Public: ShipService.start(), .spawn(hullId, position, yaw, opts), .near, .pose, .toShip, .toWorld, .damage, .push, .hold, .release, .untether, .takeHelm, .board(player, shipId, side) -> ok, why, .handsOn(id), .sails(player, ship) (theirs from now on, the one before goes home), .peopled(id) (anybody aboard?), .riderAt(player), .place(player, id, x, y, z) (F2), .get(id), .remove(id, why), .world(), .company (hooks of CompanyService), .muster (hooks of MusterService), .whirl (hook of the sea below: taken(ship, players, whole, keeps) -> true when it receives them), .ask (what clients may ask), .send(player, event, ...), .tell(ship, event, ...), .freeHelm(ship), signals .OilDropped, .Sunk.
]=], [=[
-- Purpose: owns every ship on the server: runs ShipWorld on the clock, checks what clients ask, tells those in range.
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, ShipSim, ShipWorld, ShipCaptain, ShipDeck, ShipWaters, HarbourBerths), ReplicatedStorage.Sea; hooks GiveItem; optional LeviathanService, SeaFavourService.
-- Public: ShipService.start(), .spawn(hullId, position, yaw, opts) (the height says which sea), .near(x, z, r, y?) (y: in the sea of that height), .berth(hullId, place, from) -> where she can lie there, .lies(player, ship) -> in words, .rowOut(player, ship), .pose, .toShip, .toWorld, .damage, .push, .hold, .release, .untether, .takeHelm, .board(player, shipId, side) -> ok, why, .handsOn(id), .sails(player, ship) (theirs from now on, the one before goes home), .peopled(id) (anybody aboard?), .riderAt(player), .place(player, id, x, y, z) (F2), .get(id), .remove(id, why), .world(), .company (hooks of CompanyService), .muster (hooks of MusterService), .whirl (hook of the sea below: taken(ship, players, whole, keeps) -> true when it receives them), .ask (what clients may ask), .send(player, event, ...), .tell(ship, event, ...), .freeHelm(ship), signals .OilDropped, .Sunk.
]=] },
		{ [=[
local ShipGuard = require(Ships:WaitForChild("ShipGuard")) :: any
]=], [=[
local ShipGuard = require(Ships:WaitForChild("ShipGuard")) :: any
local ShipWaters = require(Ships:WaitForChild("ShipWaters")) :: any
local HarbourBerths = require(Ships:WaitForChild("HarbourBerths")) :: any
]=] },
		{ [=[

local sea = ShipWhirl.over({ height = Sea.height, ground = Sea.bed, current = Sea.current, keep = Sea.keep }, Sea.whirl)
]=], [=[

local upper = ShipWaters.upper
]=] },
		{ [=[

local function eachNear(ship: any, fn: (Player) -> ())
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root then
			local dx, dz = root.Position.X - ship.state.x, root.Position.Z - ship.state.z
			if dx * dx + dz * dz < Net.Interest * Net.Interest then
]=], [=[

-- the name ShipWorld knows a sea by: nil for the one under the sky
local function nameOf(water: any): string?
	return if water == upper then nil else water.id
end

local function eachNear(ship: any, fn: (Player) -> ())
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root then
			local dx, dz = root.Position.X - ship.state.x, root.Position.Z - ship.state.z
			if dx * dx + dz * dz < Net.Interest * Net.Interest and nameOf(ShipWaters.of(root.Position.Y)) == ship.water then
]=] },
		{ [=[

-- all that can be seen of her, in one number: the damage, 64 lantern lit, 128 hands at repairs, from 256 on the new planks (0..7)
local function seen(ship: any): number
	return ShipDamage.flags(ship.damage) + ((ship.lit or ship.captain) and 64 or 0) + (ship.mending and 128 or 0) + 256 * (ship.planks or 0)
]=], [=[

-- all that can be seen of her, in one number: the damage, 64 lantern lit, 128 hands at repairs, from 256 on the new planks (0..7), 2048 at anchor
local function seen(ship: any): number
	return ShipDamage.flags(ship.damage) + ((ship.lit or ship.captain) and 64 or 0) + (ship.mending and 128 or 0) + 256 * (ship.planks or 0) + (ship.held and 2048 or 0)
]=] },
		{ [=[
-- each client sees its own splash; a cask bursts here, on the water, and its oil starts to burn
function on.splash(x, z, shot, t, from)
	local lasts = ShipConfig.weapon(shot.weapon).lasts
	if lasts then
]=], [=[
-- each client sees its own splash; a cask bursts here, on the water, and its oil starts to burn
function on.splash(x, z, shot, t, from, water)
	local lasts = ShipConfig.weapon(shot.weapon).lasts
	if lasts and not water then -- the seas below are black and still: the oil sinks away in them
]=] },
		{ [=[
		local px, _, pz = ShipSim.toWorld(ship.state, x, y, z)
		if not root or (Vector3.new(px, 0, pz) - root.Position * Vector3.new(1, 0, 1)).Magnitude > 40 then
]=], [=[
		local px, _, pz = ShipSim.toWorld(ship.state, x, y, z)
		if not root or nameOf(ShipWaters.of(root.Position.Y)) ~= ship.water or (Vector3.new(px, 0, pz) - root.Position * Vector3.new(1, 0, 1)).Magnitude > 40 then
]=] },
		{ [=[
	local captain = o.npc and ShipCaptain.new(world, { home = o.home }) or nil
	return world:spawn(hullId, position.X, position.Z, yaw, workspace:GetServerTimeNow(), { owner = o.owner, captain = captain, stats = o.stats, hp = o.hp, sl = o.sl, spend = o.spend, fit = o.fit })
end

function ShipService.near(x: number, z: number, radius: number): { any }
	return world:near(x, z, radius)
]=], [=[
	local captain = o.npc and ShipCaptain.new(world, { home = o.home }) or nil
	local water = ShipWaters.of(position.Y)
	return world:spawn(hullId, position.X, position.Z, yaw, workspace:GetServerTimeNow(), { sea = water.hull, water = nameOf(water), owner = o.owner, captain = captain, stats = o.stats, hp = o.hp, sl = o.sl, spend = o.spend, fit = o.fit, held = o.owner ~= nil and not o.npc })
end

-- y: any height in the sea that is meant; without it the one under the sky
function ShipService.near(x: number, z: number, radius: number, y: number?): { any }
	return world:near(x, z, radius, y and nameOf(ShipWaters.of(y)) or nil)
end

-- Where a ship can lie at a harbour: the nearest of its places that carries her and is free, and if every one is taken, free water near it. Never nil as long as the harbour has water for her at all.
local openWater: (number, number, number, any) -> (number?, number, number, number)
function ShipService.berth(hullId: string, place: any, from: Vector3?): (Vector3?, number)
	local hull, y = ShipConfig.hull(hullId), place.desk[2]
	local own = nameOf(ShipWaters.of(y))
	local list = HarbourBerths.berths(place, hullId)
	local best, near = nil :: any, math.huge
	for n, b in list do
		if #world:near(b[1], b[2], hull.length * 0.6 + 8, own) == 0 then
			local class = HarbourBerths.class(hullId)
			local wide = table.find(place[class], b) == nil and 1e4 or 0 -- a place for a larger ship only when her own are taken
			local d = wide + (from and math.sqrt((b[1] - from.X) ^ 2 + (b[2] - from.Z) ^ 2) or n)
			if d < near then
				best, near = b, d
			end
		end
	end
	if best then
		return Vector3.new(best[1], y, best[2]), best[3]
	elseif #list == 0 then
		return nil, 0
	end
	local last = list[#list]
	local run, x, z, yaw = openWater(last[1], y, last[2], hull)
	return run and Vector3.new(x, y, z) or Vector3.new(last[1], y, last[2]), run and yaw or last[3]
end

-- "She lies 340 studs to the south": where a ship is, seen from a player.
function ShipService.lies(player: Player, ship: any): (string, number)
	local root = rootOf(player)
	if not root then
		return "She lies off the pier", 0
	end
	local p, s = root.Position, ship.state
	local far = math.max(10, math.round(math.sqrt((s.x - p.X) ^ 2 + (s.z - p.Z) ^ 2) / 10) * 10)
	return ("She lies %d studs to the %s"):format(far, HarbourBerths.whence(p.X, p.Z, s.x, s.z)), far
end

-- The mark over her, for her captain only, until they are aboard.
function ShipService.show(player: Player, ship: any)
	remotes.Event:FireClient(player, "yours", ship.id, ShipConfig.hull(ship.hull).name)
]=] },
		{ [=[
}
local function openWater(cx: number, cz: number, hull: any, t: number): (number?, number, number, number)
	local w = wind()
	local bestRun, bestX, bestZ, bestYaw = nil :: number?, 0, 0, 0
	local function deep(x: number, z: number): boolean
		return z < NORTH_EDGE and Sea.covers(x, z) and Sea.depth(x, z, t) > hull.draft + SAIL.Clear
	end
	for _, r in SAIL.Rings do
		for i = 0, r == 0 and 0 or 11 do
			local x, z = cx + r * math.cos(i * math.pi / 6), cz + r * math.sin(i * math.pi / 6)
			-- she must float over her whole length and lie clear of other ships
			if deep(x, z) and #world:near(x, z, hull.length * 1.5) == 0 then
]=], [=[
}
-- In the sea of the height cy, and deep enough at dead low tide too, so that she does not sit down where she was put.
function openWater(cx: number, cy: number, cz: number, hull: any): (number?, number, number, number)
	local sea, t = ShipWaters.of(cy), ShipWaters.lowest()
	local own = nameOf(sea)
	local w = wind()
	local bestRun, bestX, bestZ, bestYaw = nil :: number?, 0, 0, 0
	local function deep(x: number, z: number): boolean
		return z < NORTH_EDGE and sea.covers(x, z) and sea.depth(x, z, t) > hull.draft + SAIL.Clear
	end
	for _, r in SAIL.Rings do
		for i = 0, r == 0 and 0 or 11 do
			local x, z = cx + r * math.cos(i * math.pi / 6), cz + r * math.sin(i * math.pi / 6)
			-- she must float over her whole length and lie clear of other ships
			if deep(x, z) and #world:near(x, z, hull.length * 1.5, own) == 0 then
]=] },
		{ [=[

local function setSail(player: Player, root: BasePart, id: string): any
	local hull, t = ShipConfig.hull(id), workspace:GetServerTimeNow()
	local run, x, z, yaw = nil :: number?, 0, 0, 0
	if Sea.inside(root.Position.X, root.Position.Z) and root.Position.Y > 60 then
		-- in Vessina's harbour: the first free berth there
		for _, b in Sea.berths do
			local bx, bz = Sea.Data.ox + b[1], Sea.Data.oz + b[2]
			if #world:near(bx, bz, hull.length * 0.75) == 0 then
				run, x, z, yaw = 1, bx, bz, b[3]
				break
			end
		end
	end
	if not run then
		run, x, z, yaw = openWater(root.Position.X, root.Position.Z, hull, t)
	end
	if not run then
		run, x, z, yaw = openWater(SAIL.Home.x, SAIL.Home.z, hull, t)
	end
	if not run then
		return { ok = false, msg = "No open water found, not even off Wine Sands." }
	end
	local ship = ShipService.spawn(id, Vector3.new(x, 0, z), yaw, { owner = player })
	ShipService.sails(player, ship)
	local w = ShipDeck.wheel(id)
]=], [=[

-- Rowed out: a player is set down behind her wheel. Tried a few times, because her deck may still be on its way to their screen.
function ShipService.rowOut(player: Player, ship: any)
	local w = ShipDeck.wheel(ship.hull)
]=] },
		{ [=[
			local wx, wy, wz = ShipSim.toWorld(ship.state, px, py + 4, pz)
			char:PivotTo(CFrame.new(wx, wy, wz) * CFrame.Angles(0, yaw, 0))
			remotes.Event:FireClient(player, "board", ship.id, px, py, pz)
			task.wait(SAIL.Every)
		end
	end)
]=], [=[
			local wx, wy, wz = ShipSim.toWorld(ship.state, px, py + 4, pz)
			char:PivotTo(CFrame.new(wx, wy, wz) * CFrame.Angles(0, ship.state.yaw, 0))
			remotes.Event:FireClient(player, "board", ship.id, px, py, pz)
			task.wait(SAIL.Every)
		end
	end)
end

local function setSail(player: Player, root: BasePart, id: string): any
	local hull, p = ShipConfig.hull(id), root.Position
	local run, x, z, yaw = nil :: number?, 0, 0, 0
	local y = p.Y
	-- at a harbour or a landing: one of its own places
	local place = HarbourBerths.at(p.X, p.Y, p.Z)
	local at, turn = nil :: Vector3?, 0
	if place then
		at, turn = ShipService.berth(id, place, p)
	end
	if at then
		run, x, z, yaw = 1, at.X, at.Z, turn
	else
		run, x, z, yaw = openWater(p.X, p.Y, p.Z, hull)
	end
	if not run then
		y = 0
		run, x, z, yaw = openWater(SAIL.Home.x, 0, SAIL.Home.z, hull)
	end
	if not run then
		return { ok = false, msg = "No open water found, not even off Wine Sands." }
	end
	local ship = ShipService.spawn(id, Vector3.new(x, y, z), yaw, { owner = player })
	ShipService.sails(player, ship)
	ShipService.rowOut(player, ship)
]=] },
		{ [=[
		local hull = ShipConfig.hull(id)
		local t = workspace:GetServerTimeNow()
		local function lay(x: number, z: number, turn: number)
			ShipService.spawn(id, Vector3.new(x, p.Y, z), turn, { owner = not args.foe and player or nil, npc = args.foe, home = args.foe and { x = x, z = z, radius = 400 } or nil })
		end
		local name, least = hull.name .. (args.foe and " (foe)" or ""), hull.draft + SAIL.Clear
		-- the first place ahead with water under the keel and no other ship on it
		local way = Vector3.new(look.X, 0, look.Z).Unit
		for gap = hull.length * 0.7 + (args.foe and 200 or 0), 900, 20 do
			local at = p + way * gap
			if Sea.depth(at.X, at.Z, t) > least and #world:near(at.X, at.Z, hull.length * 0.75) == 0 then
				lay(at.X, at.Z, yaw + math.pi / 2)
				return { ok = true, msg = name .. " lies ahead of you." }
			end
		end
		-- none there, or the tide is out (it falls 24 studs): the nearest water that carries her, whichever way
		local run, x, z, turn = openWater(p.X, p.Z, hull, t)
		if run then
			lay(x, z, turn)
			return { ok = true, msg = ("No water deep enough ahead. %s lies %d studs away, %s."):format(name, math.floor(math.sqrt((x - p.X) ^ 2 + (z - p.Z) ^ 2) / 10 + 0.5) * 10, math.abs(x - p.X) > math.abs(z - p.Z) and (x > p.X and "to the east" or "to the west") or (z > p.Z and "to the south" or "to the north")) }
		end
		return { ok = false, msg = ("No water near here carries her: she needs %d studs under her. Try at high tide or farther out."):format(math.ceil(least)) }
]=], [=[
		local hull = ShipConfig.hull(id)
		local water, t = ShipWaters.of(p.Y), ShipWaters.lowest()
		local function lay(x: number, z: number, turn: number): any
			return ShipService.spawn(id, Vector3.new(x, p.Y, z), turn, { owner = not args.foe and player or nil, npc = args.foe, home = args.foe and { x = x, z = z, radius = 400 } or nil })
		end
		local name, least = hull.name .. (args.foe and " (foe)" or ""), hull.draft + SAIL.Clear
		local function told(ship: any, before: string): any
			local where = ShipService.lies(player, ship)
			ShipService.show(player, ship)
			return { ok = true, msg = ("%s%s. %s."):format(before, name, where) }
		end
		-- at a harbour or a landing: one of its own places
		local place = not args.foe and HarbourBerths.at(p.X, p.Y, p.Z)
		local berth, turned = nil :: Vector3?, 0
		if place then
			berth, turned = ShipService.berth(id, place, p)
		end
		if berth then
			return told(lay(berth.X, berth.Z, turned), "")
		end
		-- the first place ahead with water under the keel and no other ship on it
		local way = Vector3.new(look.X, 0, look.Z).Unit
		for gap = hull.length * 0.7 + (args.foe and 200 or 0), 900, 20 do
			local at = p + way * gap
			if water.depth(at.X, at.Z, t) > least and #world:near(at.X, at.Z, hull.length * 0.75, nameOf(water)) == 0 then
				return told(lay(at.X, at.Z, yaw + math.pi / 2), "")
			end
		end
		-- none there: the nearest water that carries her at any tide, whichever way
		local run, x, z, turn = openWater(p.X, p.Y, p.Z, hull)
		if run then
			return told(lay(x, z, turn), "No water deep enough ahead. ")
		end
		-- none at all: the harbour that lies nearest
		local nearest, far = nil :: any, math.huge
		for _, h in HarbourBerths.Places do
			local d = (h.desk[1] - p.X) ^ 2 + (h.desk[3] - p.Z) ^ 2
			if d < far and ShipWaters.of(h.desk[2]) == water and #HarbourBerths.berths(h, id) > 0 then
				nearest, far = h, d
			end
		end
		if nearest and not args.foe then
			local there, way = ShipService.berth(id, nearest, nil)
			if there then
				return told(lay(there.X, there.Z, way), ("No sea near here. At %s: "):format(nearest.name))
			end
		end
		return { ok = false, msg = ("No sea near here carries her: she needs %d studs under her."):format(math.ceil(least)) }
]=] },
		{ [=[
		return { ok = true, msg = d.crippled and "She is already dead in the water." or "Her main mast comes down." }
]=], [=[
		return { ok = true, msg = d.crippled and "She is already dead in the water." or "Her main mast comes down." }
	elseif op == "whirl" and ship.water then
		return { ok = false, msg = "The great whirlpool turns in the sea above, not in this one." }
]=] },
		{ [=[
		local x, _, z = ShipSim.toWorld(ship.state, (ShipConfig.hull(ship.hull).beam + ShipConfig.hull(id).beam) / 2 + 9, 0, 0)
		local other = ShipService.spawn(id, Vector3.new(x, 0, z), ship.state.yaw)
]=], [=[
		local x, _, z = ShipSim.toWorld(ship.state, (ShipConfig.hull(ship.hull).beam + ShipConfig.hull(id).beam) / 2 + 9, 0, 0)
		local other = ShipService.spawn(id, Vector3.new(x, ship.state.y, z), ship.state.yaw)
]=] },
		{ [=[
	remote("UnreliableRemoteEvent", "Rider", folder)
	world = ShipWorld.new(sea, wind, function(name, ...)
]=], [=[
	remote("UnreliableRemoteEvent", "Rider", folder)
	world = ShipWorld.new(upper.hull, wind, function(name, ...)
]=] },
	} },
	{ "ServerScriptService.MusterService", {
		{ [=[
-- Purpose: several people on one ship: signing on, posts, the captain's orders, the lookout, the wind on the sails, somebody overboard, a captain who loses the connection, shares.
-- Dependencies: ShipService (its tables .ask, .muster, .company), ReplicatedStorage.Ships (Muster, ShipConfig, CompanyData), Sea; optional LeviathanService; hooks GiveItem, SpawnLootBag.
]=], [=[
-- Purpose: several people on one ship: signing on, posts, the captain's orders, the lookout, the wind on the sails, somebody overboard, a captain who loses the connection, shares.
-- Dependencies: ShipService (its tables .ask, .muster, .company), ReplicatedStorage.Ships (Muster, ShipConfig, CompanyData, ShipWaters, HarbourBerths); optional LeviathanService; hooks GiveItem, SpawnLootBag.
]=] },
		{ [=[
local Data = require(Ships:WaitForChild("CompanyData")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any
]=], [=[
local Data = require(Ships:WaitForChild("CompanyData")) :: any
local ShipWaters = require(Ships:WaitForChild("ShipWaters")) :: any
local HarbourBerths = require(Ships:WaitForChild("HarbourBerths")) :: any
]=] },
		{ [=[
		local pier = ShipService.company.pier
		local at: Vector3? = pier and pier(ship.state.x, ship.state.z) or nil
]=], [=[
		local pier = ShipService.company.pier
		local at: Vector3? = pier and pier(ship.state.x, ship.state.z, ship.state.y) or nil
]=] },
		{ [=[
	local x, z, list = ship.state.x, ship.state.z, {}
	for _, s in ShipService.near(x, z, far) do
		if s.id ~= ship.id then
			table.insert(list, { key = "s" .. s.id, name = ShipConfig.hull(s.hull).name, x = s.x, z = s.z, ship = s.id })
		end
	end
	local beasts = optional("LeviathanService")
	for _, b in beasts and beasts.near and beasts.near(x, z, far) or {} do
		if b.x and b.z then
			table.insert(list, { key = "b" .. tostring(b.id), name = b.up and "Something great above the water" or "A shadow under the water", x = b.x, z = b.z, warn = true })
		end
	end
	for id, p in Data.Harbours do
		if (p.x - x) ^ 2 + (p.z - z) ^ 2 < far * far then
			table.insert(list, { key = "h" .. id, name = p.name, x = p.x, z = p.z })
]=], [=[
	local x, z, list = ship.state.x, ship.state.z, {}
	for _, s in ShipService.near(x, z, far, ship.state.y) do
		if s.id ~= ship.id then
			table.insert(list, { key = "s" .. s.id, name = ShipConfig.hull(s.hull).name, x = s.x, z = s.z, ship = s.id })
		end
	end
	local water = ShipWaters.of(ship.state.y)
	local beasts = water == ShipWaters.upper and optional("LeviathanService")
	for _, b in beasts and beasts.near and beasts.near(x, z, far) or {} do
		if b.x and b.z then
			table.insert(list, { key = "b" .. tostring(b.id), name = b.up and "Something great above the water" or "A shadow under the water", x = b.x, z = b.z, warn = true })
		end
	end
	for _, p in HarbourBerths.Places do
		if (p.desk[1] - x) ^ 2 + (p.desk[3] - z) ^ 2 < far * far and ShipWaters.of(p.desk[2]) == water then
			table.insert(list, { key = "h" .. p.id, name = p.name, x = p.desk[1], z = p.desk[3] })
]=] },
		{ [=[
		elseif since ~= -1 and ship.state.t - since > 1 then
			if Sea.depth(at.X, at.Z, ship.state.t) > 5 and at.Y < Sea.height(at.X, at.Z, ship.state.t) + 3 then
]=], [=[
		elseif since ~= -1 and ship.state.t - since > 1 then
			local sea = ShipWaters.of(at.Y)
			if sea.depth(at.X, at.Z, ship.state.t) > 5 and at.Y < sea.height(at.X, at.Z, ship.state.t) + 3 then
]=] },
	} },
	{ "ServerScriptService.CompanyService", {
		{ [=[
-- Purpose: owns each character's ship's company on the server: saving (field `ship` of the character), harbours, putting to sea, mooring, the clock at sea, paying.
-- Dependencies: ReplicatedStorage.Ships (Company, CompanyData, ShipConfig, ShipSim), ShipService, CraftService (gold), hooks GiveItem / TakeItem / CountItem, ReplicatedStorage.Sea; optional LeviathanService, Leviathans.LeviathanItems, SeaFavourService.
]=], [=[
-- Purpose: owns each character's ship's company on the server: saving (field `ship` of the character), harbours, putting to sea, mooring, the clock at sea, paying.
-- Dependencies: ReplicatedStorage.Ships (Company, CompanyData, ShipConfig, ShipSim, ShipWaters, HarbourBerths), ShipService, CraftService (gold), hooks GiveItem / TakeItem / CountItem, ShipWaters; optional LeviathanService, Leviathans.LeviathanItems, SeaFavourService.
]=] },
		{ [=[
local Data = require(Ships:WaitForChild("CompanyData")) :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipService = require(ServerScriptService:WaitForChild("ShipService")) :: any
local MusterService = require(ServerScriptService:WaitForChild("MusterService")) :: any
local SAILING = require(ServerScriptService:WaitForChild("SailingJob")) :: any -- [ElysiumJobPerks]
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any

local R = Data.Rules
]=], [=[
local Data = require(Ships:WaitForChild("CompanyData")) :: any
local ShipWaters = require(Ships:WaitForChild("ShipWaters")) :: any
local HarbourBerths = require(Ships:WaitForChild("HarbourBerths")) :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipService = require(ServerScriptService:WaitForChild("ShipService")) :: any
local MusterService = require(ServerScriptService:WaitForChild("MusterService")) :: any
local SAILING = require(ServerScriptService:WaitForChild("SailingJob")) :: any -- [ElysiumJobPerks]

local R = Data.Rules
local POST = Data.Post -- the mooring post at a landing nobody has built up yet
]=] },
		{ [=[

local function harbourAt(x: number, z: number): string?
	for id, h in Data.Harbours do
		local at = marker(h.at)
		local hx, hz = at and at.X or h.x, at and at.Z or h.z
		if (x - hx) ^ 2 + (z - hz) ^ 2 < R.Reach * R.Reach then
			return id
		end
	end
	return nil
]=], [=[

-- The harbour or landing somebody stands or lies at (HarbourBerths.Places), or nil.
local function pierAt(x: number, y: number, z: number): any
	return HarbourBerths.at(x, y, z)
end

-- Where a harbour's book lies: at its marker on the map, else on the ground at the spot the data names.
local function deskOf(p: any): Vector3
	local at = p.at and marker(p.at)
	if at then
		return at
	end
	local x, y, z = p.desk[1], p.desk[2], p.desk[3]
	local hit = p.post and workspace:Raycast(Vector3.new(x, y + 40, z), Vector3.new(0, -80, 0))
	return hit and hit.Position or Vector3.new(x, y, z)
]=] },
		{ [=[

local function placeAt(x: number, z: number): any
	local beasts = optional("LeviathanService")
	local near: { any } = beasts and beasts.near and beasts.near(x, z, R.BeastRange) or {}
	return {
		deep = Sea.deepness(x, z), shore = (Sea.shore(x, z)), night = isNight(), harbour = harbourAt(x, z), beast = #near > 0,
]=], [=[

-- harbour: one with a yard (CompanyData.Harbours). pier: any place where a ship can be had and tied up, above or below; pierName: what it is called.
local function placeAt(x: number, y: number, z: number): any
	local sea, pier = ShipWaters.of(y), pierAt(x, y, z)
	local beasts = sea == ShipWaters.upper and optional("LeviathanService")
	local near: { any } = beasts and beasts.near and beasts.near(x, z, R.BeastRange) or {}
	return {
		deep = sea.deepness(x, z), shore = (sea.shore(x, z)), night = isNight(), beast = #near > 0,
		harbour = pier and Data.Harbours[pier.id] and pier.id or nil, pier = pier and pier.id or nil, pierName = pier and pier.name or nil,
]=] },
		{ [=[
	if ship and ShipService.riderAt(player) == ship.id then
		return placeAt(ship.state.x, ship.state.z)
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and placeAt(root.Position.X, root.Position.Z) or { deep = 0, shore = 0, night = false, harbour = nil, beast = false }
]=], [=[
	if ship and ShipService.riderAt(player) == ship.id then
		return placeAt(ship.state.x, ship.state.y, ship.state.z)
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and placeAt(root.Position.X, root.Position.Y, root.Position.Z) or { deep = 0, shore = 0, night = false, harbour = nil, beast = false }
]=] },
		{ [=[

-- The nearest water deep enough for her, straight out from where the captain stands.
local function berth(player: Player, hullId: string): (Vector3?, number)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil, 0
	end
	local hull, p, t = ShipConfig.hull(hullId), root.Position, workspace:GetServerTimeNow()
	local _, ox, oz = Sea.shore(p.X, p.Z)
	for gap = hull.length * 0.55, R.Reach, 14 do
		local x, z = p.X + ox * gap, p.Z + oz * gap
		if Sea.depth(x, z, t) > hull.draft + 4 and #ShipService.near(x, z, hull.length) == 0 then
			return Vector3.new(x, 0, z), math.atan2(-ox, -oz)
		end
	end
	return nil, 0
]=], [=[

-- The harbour nearest to a place, in the same sea, that has room for her; hullId nil: the nearest at all.
local function nearestPier(x: number, y: number, z: number, hullId: string?): (any, number)
	local best, far, water = nil :: any, math.huge, ShipWaters.of(y)
	for _, p in HarbourBerths.Places do
		local d = (p.desk[1] - x) ^ 2 + (p.desk[3] - z) ^ 2
		if d < far and ShipWaters.of(p.desk[2]) == water and (not hullId or #HarbourBerths.berths(p, hullId) > 0) then
			best, far = p, d
		end
	end
	return best, math.sqrt(far)
end

-- "Hearthholm wharf lies 800 studs to the north."
local function wayTo(p: any, x: number, z: number): string
	local d = math.sqrt((p.desk[1] - x) ^ 2 + (p.desk[3] - z) ^ 2)
	return ("%s lies %d studs to the %s."):format(p.name, math.round(d / 10) * 10, HarbourBerths.whence(x, z, p.desk[1], p.desk[3]))
]=] },
		{ [=[
	adopt(player, c)
	if not place.harbour or not h then
		return false, "You have no ship here."
]=], [=[
	adopt(player, c)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local pier = root and pierAt(root.Position.X, root.Position.Y, root.Position.Z)
	if not h then
		return false, "You have no ship yet. A yard will sell you one."
	elseif not root then
		return false, "Not now."
	elseif not pier then
		local near = nearestPier(root.Position.X, root.Position.Y, root.Position.Z)
		return false, near and wayTo(near, root.Position.X, root.Position.Z) or "No harbour near here."
]=] },
		{ [=[
	end
	local at, yaw = berth(player, c.ship)
	if not at then
		return false, "There is no free water deep enough for her here."
]=], [=[
	end
	local at, yaw = ShipService.berth(c.ship, pier, root.Position)
	local before = ""
	if not at then
		-- she does not fit in here at all (the great ones in Vessina's walled basin): the next harbour takes her
		local other = nearestPier(root.Position.X, root.Position.Y, root.Position.Z, c.ship)
		if other then
			before = ("She is too long for %s and waits at %s. "):format(pier.name, other.name)
			at, yaw = ShipService.berth(c.ship, other, nil)
		end
	end
	if not at then
		return false, ("%s has no water that carries her."):format(pier.name)
]=] },
		{ [=[
	afloat[player], captains[ship.id], ship.book = ship.id, player, c
	SAILING.launched(ship, place.harbour) -- [ElysiumJobPerks]
	c.away = 0
	ShipService.boons(ship.id)
	trim(player, c)
	return true, "She lies off the pier. Go aboard."
]=], [=[
	afloat[player], captains[ship.id], ship.book = ship.id, player, c
	SAILING.launched(ship, pier.id) -- [ElysiumJobPerks]
	c.away = 0
	ShipService.boons(ship.id)
	trim(player, c)
	ShipService.show(player, ship)
	local where, far = ShipService.lies(player, ship)
	local rowed = before == "" and far > R.RowFrom
	if rowed then
		ShipService.rowOut(player, ship)
	end
	return true, before .. where .. (if rowed then ", in the deep water. Your hands row you out to her." else ". Climb her side.") .. (if pier.closed and before == "" then " These walls have no way out to the sea: for a voyage, launch at another harbour." else "")
]=] },
		{ [=[
		return false, "She is not at sea."
	elseif place.harbour and not ShipService.peopled(ship.id) then
]=], [=[
		return false, "She is not at sea."
	elseif place.pier and not ShipService.peopled(ship.id) then
]=] },
		{ [=[
		return true, "Your hands have brought her in."
	elseif not place.harbour or harbourAt(ship.state.x, ship.state.z) ~= place.harbour then
		return false, "Bring her to the pier first."
	elseif math.abs(ship.state.u) > R.MoorSpeed then
		return false, "Take the way off her first."
	elseif ship.state.t - ship.damage.lastHit < ShipConfig.Combat.CombatHold then
		return false, "Not in the middle of a fight."
	end
	SAILING.moored(ship, place.harbour) -- [ElysiumJobPerks]
	settle(player, c, ship)
	ShipService.remove(ship.id, "moored")
	return true, "She is tied up."
]=], [=[
		return true, "Your hands have brought her in."
	elseif not place.pier or (pierAt(ship.state.x, ship.state.y, ship.state.z) or {}).id ~= place.pier then
		local near = nearestPier(ship.state.x, ship.state.y, ship.state.z)
		return false, "Bring her to a pier first. " .. (near and wayTo(near, ship.state.x, ship.state.z) or "")
	elseif math.abs(ship.state.u) > R.MoorSpeed then
		return false, "Take the way off her first."
	elseif ship.state.t - ship.damage.lastHit < ShipConfig.Combat.CombatHold then
		return false, "Not in the middle of a fight."
	end
	SAILING.moored(ship, place.pier) -- [ElysiumJobPerks]
	settle(player, c, ship)
	local home = pierAt(ship.state.x, ship.state.y, ship.state.z)
	local out = (ship.state.x - home.desk[1]) ^ 2 + (ship.state.z - home.desk[3]) ^ 2 > R.RowFrom ^ 2
	ShipService.remove(ship.id, "moored")
	return true, out and "She is tied up. Her boat has set you ashore." or "She is tied up."
]=] },
		{ [=[
		if c and ship and not ship.damage.sinkingAt then
			local place, stats = placeAt(ship.state.x, ship.state.z), statsOf(player, c)
]=], [=[
		if c and ship and not ship.damage.sinkingAt then
			local place, stats = placeAt(ship.state.x, ship.state.y, ship.state.z), statsOf(player, c)
]=] },
		{ [=[
			ship.mending = mending[player] ~= nil
			local region = (Sea.region(ship.state.x, ship.state.z))
]=], [=[
			ship.mending = mending[player] ~= nil
			local region = (ShipWaters.of(ship.state.y).region(ship.state.x, ship.state.z))
]=] },
		{ [=[
			local function tick(to: Player)
				tell:FireClient(to, "Tick", c.dread, rate, why, c.hands, c.hold.stores, c.hold.oil, c.hold.timber, c.hold.canvas, c.lamp, mending[player] ~= nil, place.harbour, Company.quarters(c))
]=], [=[
			local function tick(to: Player)
				tell:FireClient(to, "Tick", c.dread, rate, why, c.hands, c.hold.stores, c.hold.oil, c.hold.timber, c.hold.canvas, c.lamp, mending[player] ~= nil, place.harbour, Company.quarters(c), place.pier, place.pierName)
]=] },
		{ [=[
	end
	-- the nearest pier that stands on the map
	function h.pier(x: number, z: number): Vector3?
		local best, far = nil :: Vector3?, math.huge
		for _, p in Data.Harbours do
			local at = marker(p.at)
			local d = at and (at.X - x) ^ 2 + (at.Z - z) ^ 2
			if d and d < far then
				best, far = at, d
			end
		end
		return best
]=], [=[
	end
	-- where somebody stands dry at the nearest harbour of her sea
	function h.pier(x: number, z: number, y: number?): Vector3?
		local p = nearestPier(x, y or 0, z)
		return p and deskOf(p) or nil
]=] },
		{ [=[

local function posts()
	local folder = Instance.new("Folder")
	folder.Name = "ShipHarbours"
	for id, h in Data.Harbours do
		local at = marker(h.at)
		if at then
			local p = Instance.new("Part")
			p.Name = id
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Transparency = true, false, false, false, 1
			p.Size, p.Position = Vector3.new(2, 4, 2), at + Vector3.new(0, 2, 0)
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name, prompt.ActionText, prompt.ObjectText = "HarbourPrompt", "Your ship", h.name
			prompt.MaxActivationDistance, prompt.RequiresLineOfSight = R.Desk, false
			prompt.KeyboardKeyCode, prompt.GamepadKeyCode = Enum.KeyCode.E, Enum.KeyCode.ButtonX
			prompt.Triggered:Connect(function(player)
				tell:FireClient(player, "Open")
			end)
			prompt.Parent = p
			p.Parent = folder
]=], [=[

-- A place the map has built nothing at yet: a mooring post with a lamp, so that one sees from the slope where the boats come in.
local function mooringPost(at: Vector3, parent: Instance)
	local function piece(name: string, size: Vector3, cf: CFrame, colour: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, CFrame.new(at) * cf, colour, material
		p.Anchored, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false
		p.Parent = parent
		return p
	end
	piece("Post", Vector3.new(1.1, 13, 1.1), CFrame.new(0, 2.5, 0) * CFrame.Angles(0, 0.3, 0.03), POST.Wood, Enum.Material.Wood)
	piece("Arm", Vector3.new(3.4, 0.45, 0.5), CFrame.new(1.2, 7.9, 0), POST.Wood, Enum.Material.Wood)
	piece("Rope", Vector3.new(1.6, 1.1, 1.6), CFrame.new(0, 2.2, 0), POST.Rope, Enum.Material.Fabric)
	local lamp = piece("Lamp", Vector3.new(0.8, 1.1, 0.8), CFrame.new(2.5, 6.9, 0), POST.Light, Enum.Material.Neon)
	lamp.CanCollide = false
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = POST.Light, 26, 1.1, false
	light.Parent = lamp
end

-- The ship's book opens at every harbour, pier and landing; where the harbour lies under a town, in the town too.
local function posts()
	local folder = Instance.new("Folder")
	folder.Name = "ShipHarbours"
	local function desk(id: string, name: string, at: Vector3)
		local p = Instance.new("Part")
		p.Name = id
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Transparency = true, false, false, false, 1
		p.Size, p.Position = Vector3.new(2, 4, 2), at + Vector3.new(0, 2, 0)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name, prompt.ActionText, prompt.ObjectText = "HarbourPrompt", "Your ship", name
		prompt.MaxActivationDistance, prompt.RequiresLineOfSight = R.Desk, false
		prompt.KeyboardKeyCode, prompt.GamepadKeyCode = Enum.KeyCode.E, Enum.KeyCode.ButtonX
		prompt.Triggered:Connect(function(player)
			tell:FireClient(player, "Open")
		end)
		prompt.Parent = p
		p.Parent = folder
	end
	for _, place in HarbourBerths.Places do
		local at = deskOf(place)
		if place.post then
			mooringPost(at, folder)
		end
		desk(place.id, place.name, at)
		local town = place.town and marker(place.town[1])
		if town then
			desk(place.id, place.name, town)
]=] },
		{ [=[
	local ok, why = do_.launch(player, c, {}, { harbour = "sirens_end" })
	return ok and "She lies ahead." or why or "Not possible."
]=], [=[
	local ok, why = do_.launch(player, c, {}, { harbour = "sirens_end" })
	return why or ok and "She lies ahead." or "Not possible."
]=] },
	} },
	{ "ReplicatedStorage.HarbourSea", {
		{ [=[
local floor, abs, sqrt, min, max, sin, cos, clamp = math.floor, math.abs, math.sqrt, math.min, math.max, math.sin, math.cos, math.clamp
local OX, OZ, LEVEL, BED = Data.ox, Data.oz, Data.level, Data.bed
]=], [=[
local floor, abs, sqrt, min, max, sin, cos, clamp = math.floor, math.abs, math.sqrt, math.min, math.max, math.sin, math.cos, math.clamp
local OX, OZ, LEVEL, BED = Data.ox, Data.oz, Data.level, 68 -- Data.bed, the floor as it is drawn (82), lies unseen under dark water; a great hull draws 17
-- Siren's End: the sea's map has its basin as land (one bed height in 100 studs); the ground there really lies 30 studs deep.
local QUAY = { x0 = 4684, x1 = 5300, z0 = -3940, z1 = -2900, bed = -30 }
]=] },
		{ [=[
local inside = H2.inside
]=], [=[
local inside = H2.inside
local function dredged(x: number, z: number): boolean
	return x > QUAY.x0 and x < QUAY.x1 and z > QUAY.z0 and z < QUAY.z1
end
]=] },
		{ [=[
	end
	return Sea.depth(x, z, t)
end
function H2.bed(x: number, z: number): number
	-- the walls hold the hull (keep); the ground must not lift her onto the quay
	return if inside(x, z) then BED else Sea.bed(x, z)
end
function H2.covers(x: number, z: number): boolean
	return if inside(x, z) then wall(x, z) > 0 else Sea.covers(x, z)
]=], [=[
	end
	return if dredged(x, z) then Sea.level(x, z, t) - min(Sea.bed(x, z), QUAY.bed) else Sea.depth(x, z, t)
end
function H2.bed(x: number, z: number): number
	-- the walls hold the hull (keep); the ground must not lift her onto the quay
	return if inside(x, z) then BED elseif dredged(x, z) then min(Sea.bed(x, z), QUAY.bed) else Sea.bed(x, z)
end
function H2.covers(x: number, z: number): boolean
	return if inside(x, z) then wall(x, z) > 0 else dredged(x, z) or Sea.covers(x, z)
]=] },
	} },
	{ "ServerScriptService.SeaFocus", {
		{ [=[

type Ship = { x: number, z: number, dx: number, dz: number, speed: number }
]=], [=[

type Ship = { x: number, y: number, z: number, dx: number, dz: number, speed: number }
]=] },
		{ [=[
	local x, z, old = ship.state.x, ship.state.z, ships[id]
	local now: Ship = { x = x, z = z, dx = 0, dz = 0, speed = 0 }
]=], [=[
	local x, z, old = ship.state.x, ship.state.z, ships[id]
	local now: Ship = { x = x, y = ship.state.y < -1000 and ship.state.y or 0, z = z, dx = 0, dz = 0, speed = 0 }
]=] },
		{ [=[
		end
		focus = make(player, Vector3.new(ship.x, 0, ship.z))
]=], [=[
		end
		focus = make(player, Vector3.new(ship.x, ship.y, ship.z))
]=] },
		{ [=[
	end
	focus.part.Position = Vector3.new(ship.x + focus.x, 0, ship.z + focus.z)
]=], [=[
	end
	focus.part.Position = Vector3.new(ship.x + focus.x, ship.y, ship.z + focus.z)
]=] },
	} },
	{ "ServerScriptService.DiveService", {
		{ [=[
	env.night, env.extra = isNight() and not below, extra(d)
	env.byShip = not d.under and ships ~= nil and #ships.near(p.X, p.Z, NET.NearShip) > 0
]=], [=[
	env.night, env.extra = isNight() and not below, extra(d)
	env.byShip = not d.under and ships ~= nil and #ships.near(p.X, p.Z, NET.NearShip, p.Y) > 0
]=] },
		{ [=[
	local best, near = nil, 90
	for _, s in ships.near(p.X, p.Z, 160) do
]=], [=[
	local best, near = nil, 90
	for _, s in ships.near(p.X, p.Z, 160, p.Y) do
]=] },
	} },
}

local function find(path: string): any
	local at: any = game
	for n, part in string.split(path, ".") do
		at = n == 1 and game:GetService(part) or at and at:FindFirstChild(part)
	end
	return at
end
local function count(s: string, what: string): number
	local n, from = 0, 1
	while true do
		local a, b = string.find(s, what, from, true)
		if not a then
			return n
		end
		n, from = n + 1, b + 1
	end
end
local function sum(s: string): number
	local h = 7
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local wrong, todo, there, steps = {}, 0, 0, {}
local ships, store = find("ReplicatedStorage.Ships"), game:GetService("ServerStorage")
local keep = store:FindFirstChild(KEEP)
if not ships then
	error("[ShipHarbours] no ReplicatedStorage.Ships: the ships are not in this file", 0)
end
for _, w in WHOLE do
	local name, long, check, text = w[1], w[2], w[3], w[4]
	local m = ships:FindFirstChild(name)
	local old = keep and keep:FindFirstChild(name)
	if MODE == "undo" then
		if long == 0 then
			if m then
				todo += 1
				table.insert(steps, function()
					m:Destroy()
				end)
			end
		elseif m and old then
			todo += 1
			table.insert(steps, function()
				m.Source = old.Source
			end)
		else
			table.insert(wrong, name .. ": no kept text to go back to")
		end
	elseif m and m.Source == text then
		there += 1
	elseif long == 0 then
		if m then
			table.insert(wrong, name .. ": a module of that name is there already, with another text")
		else
			todo += 1
			table.insert(steps, function()
				local new = Instance.new("ModuleScript")
				new.Name, new.Source, new.Parent = name, text, ships
			end)
		end
	elseif not m then
		table.insert(wrong, name .. ": not there")
	elseif #m.Source ~= long or sum(m.Source) ~= check then
		table.insert(wrong, ("%s: has changed since this was made (%d characters, expected %d)"):format(name, #m.Source, long))
	else
		todo += 1
		table.insert(steps, function()
			local box = store:FindFirstChild(KEEP) or Instance.new("Folder")
			box.Name, box.Parent = KEEP, store
			local copy = box:FindFirstChild(name) or Instance.new("ModuleScript")
			copy.Name, copy.Source, copy.Parent = name, m.Source, box
			m.Source = text
		end)
	end
end
local from, to = 1, 2
if MODE == "undo" then
	from, to = 2, 1
end
for _, entry in PATCHES do
	local m = find(entry[1])
	if not m then
		table.insert(wrong, entry[1] .. ": not there")
		continue
	end
	local src, list = m.Source, entry[2]
	for n = 1, #list do
		local p = list[MODE == "undo" and #list + 1 - n or n]
		local old, new = p[from], p[to]
		if #new >= #old and count(src, new) == 1 or #new < #old and count(src, old) == 0 and count(src, new) >= 1 then
			there += 1
		elseif count(src, old) == 1 then
			local a, b = string.find(src, old, 1, true)
			src = string.sub(src, 1, (a :: number) - 1) .. new .. string.sub(src, (b :: number) + 1)
			todo += 1
		else
			table.insert(wrong, ("%s, piece %d: stands there %d times: %s"):format(entry[1], n, count(src, old), string.sub(old, 1, 90)))
		end
	end
	if src ~= m.Source then
		table.insert(steps, function()
			m.Source = src
		end)
	end
end
for _, w in wrong do
	warn("[ShipHarbours] " .. w)
end
print(("[ShipHarbours] %s: %d to do, %d already done, %d don't fit"):format(MODE, todo, there, #wrong))
if MODE ~= "check" then
	if #wrong > 0 then
		error("[ShipHarbours] nothing was changed", 0)
	end
	for _, step in steps do
		step()
	end
	if MODE == "undo" and keep then
		keep:Destroy()
	end
	print("[ShipHarbours] done: " .. MODE)
end
