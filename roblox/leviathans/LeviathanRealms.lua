--!strict
-- Purpose: the waters each leviathan holds: where they lie, how they look on the chart, and the sign a sailor sees on crossing the border.
-- Dependencies: none, so the server, the client, the chart and the offline tests read the same places.
-- The sea around StormWall is the Storm Sovereign's. He stands above all five in the sea goddess's love (the owner, Dec 30), so none of them holds, hunts or follows there.
-- Public: Realms.Order, Realms.List[kindId], .inside(kindId, x, z) -> studs inside her border (below 0 = outside), .at(x, z) -> kindId?, studs, .heart(kindId, x, z) -> boolean, .Sovereign, .sovereign(x, z) -> studs inside his water.
--
-- A realm is a few stretches of water { x1, z1, x2, z2, r }: everything within r studs of the line between two places. Lanes of open sea lie between the realms.

export type Realm = { name: string, line: string, sign: string, hearts: { { number } }, waters: { { number } }, hold: { number } }

local Realms = {}
Realms.Order = { "Kishar", "Lotan", "Shaqum", "Nuru", "Labbu" }
Realms.List = {
	Kishar = { -- the smallest, and the closest to land: she walks to and fro before the Orchard
		name = "The Walking Shore", line = "A coast that is on no chart, and never in the same place twice.", sign = "A ring runs over the water. Then another, as slow as footsteps.",
		hearts = { { -17000, 1900 } }, waters = { { -19800, 2100, -17000, 1900, 1400 }, { -17000, 1900, -14300, 900, 1400 } }, hold = { -10800, 1000 },
	},
	Lotan = { -- one long bend round the south-western cape, as she lies in it, well clear of the Sovereign
		name = "The Thunder Road", line = "Thunder runs under the water here. It has a spine.", sign = "Lightning strikes the same place three times.",
		hearts = { { -25000, 10500 } }, waters = { { -23800, 4600, -25000, 8000, 1900 }, { -25000, 8000, -25000, 12600, 1900 }, { -25000, 12600, -23300, 16400, 1900 }, { -23300, 16400, -19800, 18100, 1900 } }, hold = { -20800, 11000 },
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

-- What he does himself, and what he gives, is the owner's to say: here he only makes the leviathans yield.
Realms.Sovereign = {
	name = "The Sovereign's Water", line = "Whatever hunts in the rest of the sea does not hunt here.", sign = "Thunder overhead. Under the keel, nothing dares to follow.",
	waters = { { -17500, -5400, -23600, -4700, 3900 }, { -17800, -7500, -23200, -8200, 3900 } },
}

Realms.Heart = 700 -- this close to a heart of the realm she knows of you at once

local function within(waters: { { number } }, x: number, z: number): number
	local best = -math.huge
	for _, c in waters do
		local ax, az = c[3] - c[1], c[4] - c[2]
		local long = ax * ax + az * az
		local along = long > 0 and math.clamp(((x - c[1]) * ax + (z - c[2]) * az) / long, 0, 1) or 0
		best = math.max(best, c[5] - math.sqrt((x - c[1] - ax * along) ^ 2 + (z - c[2] - az * along) ^ 2))
	end
	return best
end

function Realms.inside(kindId: string, x: number, z: number): number
	local realm = Realms.List[kindId]
	return realm and within(realm.waters, x, z) or -math.huge
end

function Realms.sovereign(x: number, z: number): number
	return within(Realms.Sovereign.waters, x, z)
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
