--!strict
-- Purpose: the waters each leviathan holds: where they lie, how they look on the chart, and the sign a sailor sees on crossing the border.
-- Dependencies: none, so the server, the client, the chart and the offline tests read the same places.
-- Public: Realms.Order, Realms.List[kindId], .inside(kindId, x, z) -> studs inside her border (below 0 = outside), .at(x, z) -> kindId?, studs, .heart(kindId, x, z) -> boolean.
--
-- A realm is a few stretches of water { x1, z1, x2, z2, r }: everything within r studs of the line between two places. Lanes of open sea lie between the realms.

export type Realm = { name: string, line: string, sign: string, hearts: { { number } }, waters: { { number } }, hold: { number } }

local Realms = {}
Realms.Order = { "Kishar", "Lotan", "Shaqum", "Nuru", "Labbu" }
Realms.List = {
	Kishar = { -- the smallest, and the closest to land: she walks to and fro before the Orchard
		name = "The Walking Shore", line = "A coast that is on no chart, and never in the same place twice.", sign = "A ring runs over the water. Then another, as slow as footsteps.",
		hearts = { { -16200, 900 } }, waters = { { -18600, 300, -16200, 900, 1700 }, { -16200, 900, -14100, 100, 1700 } }, hold = { -15500, -3700 },
	},
	Lotan = { -- one long bend behind StormWall, as she lies in it
		name = "The Thunder Road", line = "The weather comes from here. It has a spine.", sign = "Lightning strikes the same place three times.",
		hearts = { { -24600, -400 } }, waters = { { -21700, -8200, -23600, -5600, 1900 }, { -23600, -5600, -24600, -2200, 1900 }, { -24600, -2200, -24600, 1400, 1900 }, { -24600, 1400, -23500, 4600, 1900 }, { -23500, 4600, -21400, 6900, 1900 } }, hold = { -18893, -4500 },
	},
	Shaqum = { -- a belt along the whole north coast: he is long enough to lie under all of it
		name = "The Shut Ice", line = "He lies under all of it at once.", sign = "The wind drops. There is no sound left but yours.",
		hearts = { { -2500, -19700 }, { 5700, -19550 } },
		waters = { { -11600, -18300, -7500, -19300, 1900 }, { -7500, -19300, -2500, -19700, 1900 }, { -2500, -19700, 3000, -19700, 1900 }, { 3000, -19700, 8500, -19400, 1900 }, { 8500, -19400, 13200, -18300, 1900 } }, hold = { -998, -14825 },
	},
	Nuru = { -- three roads of lights, and no harbour at the end of any
		name = "The False Roads", line = "Three harbours on a coast that has none.", sign = "Harbour lights ahead. The chart shows no harbour.",
		hearts = { { 7300, 18300 } }, waters = { { 1200, 18000, 7300, 18300, 1500 }, { 7300, 18300, 13400, 17800, 1500 }, { 7300, 18300, 7200, 16300, 1500 } }, hold = { 7077, 13775 },
	},
	Labbu = { -- five rings that stand apart; she is under one of them
		name = "The Five Rings", line = "Five rings of stone. Four are stone.", sign = "Standing stones break the water, in a ring too round to be rock.",
		hearts = { { 20500, -12000 }, { 23800, -7600 }, { 25600, -2400 }, { 25400, 3000 }, { 22600, 7600 } },
		waters = { { 20500, -12000, 20500, -12000, 1600 }, { 23800, -7600, 23800, -7600, 1600 }, { 25600, -2400, 25600, -2400, 1600 }, { 25400, 3000, 25400, 3000, 1600 }, { 22600, 7600, 22600, 7600, 1600 } }, hold = { 14420, -7180 },
	},
} :: { [string]: Realm }

Realms.Heart = 700 -- this close to a heart of the realm she knows of you at once

function Realms.inside(kindId: string, x: number, z: number): number
	local best = -math.huge
	local realm = Realms.List[kindId]
	for _, c in realm and realm.waters or {} do
		local ax, az = c[3] - c[1], c[4] - c[2]
		local long = ax * ax + az * az
		local along = long > 0 and math.clamp(((x - c[1]) * ax + (z - c[2]) * az) / long, 0, 1) or 0
		best = math.max(best, c[5] - math.sqrt((x - c[1] - ax * along) ^ 2 + (z - c[2] - az * along) ^ 2))
	end
	return best
end

function Realms.at(x: number, z: number): (string?, number)
	for _, id in Realms.Order do
		local studs = Realms.inside(id, x, z)
		if studs > 0 then
			return id, studs
		end
	end
	return nil, 0
end

function Realms.heart(kindId: string, x: number, z: number): boolean
	local realm = Realms.List[kindId]
	for _, h in realm and realm.hearts or {} do
		if (x - h[1]) ^ 2 + (z - h[2]) ^ 2 < Realms.Heart ^ 2 then
			return true
		end
	end
	return false
end

return Realms
