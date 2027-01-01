-- Run from roblox/ships: luau --codegen model/wave_shapes.lua > WaveShapes.lua. Records how BowWave's water flies, once, so that the game only has to look it up (HullWater).
local Bow = require("../BowWave")
local PUSH, HELD, FREE, ACROSS = { 2, 5, 9, 15, 23, 33, 46, 60 }, 7, 18, 11
local A = "#$%&()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[]^_`abcdefghijklmnopqrstuvwxyz{|}~"
local BASE = #A
local function one(v) local i = math.clamp(math.floor(v * (BASE - 1) + 0.5), 0, BASE - 1) return A:sub(i + 1, i + 1) end
local function two(v) local i = math.clamp(math.floor(v * (BASE * BASE - 1) + 0.5), 0, BASE * BASE - 1) return A:sub(i // BASE + 1, i // BASE + 1) .. A:sub(i % BASE + 1, i % BASE + 1) end
local lines, seen = {}, {}
for set, heavy in { 0, 0.65 } do
	for _, push in PUSH do
		local HOLD = math.min(0.2 + push * 0.018, 1)
		local total = HOLD + 0.25 + push * 0.042 * (heavy > 0 and 0.9 or 1)
		local w = Bow.new(14, 24, 0.0008, 1)
		w.heavy, w.seed = heavy, 0
		for s = 1, 14 do w:birth(0, 0, 1, 0) end
		local t, dt, frame, out, far, tall = 0, 1 / 240, 1, {}, 0, 0
		local wild = 1 + 0.26 * (1 / (1 + 1.6 * math.min(math.max(push - 18, 0) / 12 * heavy, 1.5))) * (math.noise(0, 3.7, 0) * 2 + math.noise(0, 9.1, 0))
		while frame <= HELD + FREE do
			local want = frame <= HELD and HOLD * (frame - 1) / (HELD - 1) or HOLD + (total - HOLD) * (frame - HELD) / FREE
			while t < want - 1e-6 do
				t += dt
				w:step(dt, function() return 0 end, function() if t <= HOLD then return 0, push / wild, 0 end return nil, 0, 1 end)
			end
			w:lay()
			local many, r = 31, 8
			local last = 3 -- the outermost corner that stands clear of the sea: all eleven are dealt out up to there
			for i = 1, many - 1 do
				if w.y[r * many + i + 1] > 0 then
					last = i + 1
				end
			end
			for k = 0, ACROSS - 1 do
				local p = k / (ACROSS - 1) * math.min(last, many - 1)
				local i = math.min(math.floor(p), many - 2)
				local f, c = p - i, r * many + i + 1
				local function of(L) return L[c] + (L[c + 1] - L[c]) * f end
				local rim, age, white = math.min(of(w.rim), 9), of(w.age), math.clamp(of(w.white), 0, 1)
				local left = (rim - age * (1 + 1.5 * (0.4 + 0.6 * age))) / 3.5 + 1 - age * 0.9
				local whole = math.clamp(left, 0, 1)
				local state = whole * (0.4 + 0.6 * (1 - white))
				local m = math.clamp(of(w.much) * 4, 0, 1) m = m * m * (3 - 2 * m)
				local e, h = of(w.x), of(w.y)
				far, tall = math.max(far, e), math.max(tall, h)
				table.insert(out, two((e + 1) / 128) .. two((h + 1) / 64) .. one(state) .. one(m))
			end
			frame += 1
		end
		table.insert(lines, '\t"' .. table.concat(out) .. '",')
		table.insert(seen, ("%.0f/%.0f"):format(far, tall))
	end
end
print(([[
--!strict
-- Purpose: how a wave thrown aside by a hull flies and falls, recorded from BowWave by model/wave_shapes.lua (made, not written: run that again after a change there).
-- Dependencies: none.
-- Public: Push = throws recorded (studs/s, for 100 studs of hull), Held and Free = pictures while she pushes and after, Hold(push) = seconds the first take, Lasts(push, great) = seconds of the rest, Across = corners from the plank outwards, .out .high .state .much [set] = flat lists, set 1 a light hull, 2 a great one.
local WaveShapes = { Push = { %s }, Held = %d, Free = %d, Across = %d, out = {}, high = {}, state = {}, much = {} } :: any

function WaveShapes.Hold(push: number): number
	return math.min(0.2 + push * 0.018, 1)
end

function WaveShapes.Lasts(push: number, great: boolean): number
	return 0.25 + push * 0.042 * (great and 0.9 or 1)
end

local LETTERS = "%s"
local ROWS = {
%s
}

local worth, base = {}, #LETTERS
for i = 1, base do
	worth[string.byte(LETTERS, i)] = i - 1
end
for set = 1, 2 do
	local out, high, state, much = {}, {}, {}, {}
	for p = 1, #WaveShapes.Push do
		local row = ROWS[(set - 1) * #WaveShapes.Push + p]
		for i = 1, #row, 6 do
			local a, b, c, d, e, f = string.byte(row, i, i + 5)
			table.insert(out, (worth[a] * base + worth[b]) / (base * base - 1) * 128 - 1)
			table.insert(high, (worth[c] * base + worth[d]) / (base * base - 1) * 64 - 1)
			table.insert(state, worth[e] / (base - 1))
			table.insert(much, worth[f] / (base - 1))
		end
	end
	WaveShapes.out[set], WaveShapes.high[set], WaveShapes.state[set], WaveShapes.much[set] = out, high, state, much
end

return WaveShapes]]):format(table.concat(PUSH, ", "), HELD, FREE, ACROSS, A, table.concat(lines, "\n")))
