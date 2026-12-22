--!strict
-- Purpose: the day plans of townsfolk, animals and wagons: who is where at which hour, and what they do there.
-- Dependencies: none (pure data). Spots and lanes come from LifeMaps, acts from LifeActs, the sums from LifePath.
-- Public API: returns { towns = { [town] = Town } }.
--
-- A plan is a list of { hour they set off, spot (or a list to pick one from each day), what they do there }; "home" means
-- indoors and out of sight. days = { plan, plan } alternates between days (a traveller goes up one day, back the next).
-- Animals and wagons use the same rows: with = the one they follow, behind = studs, or a plan of their own. The model
-- they move carries the tag LifeMover and the attribute LifeId.
-- cover = the door they run to when it rains; without one they stay out in it.
-- People who belong to a quest never leave the place the quest names: they only change what they do there.

export type Person = { speed: number?, day: { { any } }?, days: { { { any } } }?, with: string?, behind: number?, cover: string? }
export type Town = { needs: string, people: { [string]: Person } } -- needs: a place the map must mark before the plan runs

local WALK = 5 -- studs per second: a stroll (a player runs at 16)

local towns: { [string]: Town } = {
	hearthholm = {
		needs = "hearthholm.graveyard",
		people = {
			joe = { speed = WALK, day = {
				{ 6, "tavern_door", "sweep" }, { 9, "tavern_door", "stand" }, { 16, "tavern_door", "talk" }, { 22, "tavern_door", "stand" },
			} },
			shrinekeeper = { speed = WALK, day = { { 5.5, "shrine", "pray" }, { 8, "shrine", "stand" }, { 14, "shrine", "talk" }, { 18, "shrine", "pray" } } },
			smith = { speed = WALK, day = { { 7, "forge", "hammer" }, { 12, "forge", "stand" }, { 13.5, "forge", "hammer" }, { 19, "forge", "talk" }, { 22, "forge", "stand" } } },
			hh_villager_1 = { speed = WALK, cover = "door_1", day = {
				{ 5.5, "dairy", "milk" }, { 8.5, "stall", "trade" }, { 11, "hearth_1", "sit" }, { 12.5, "well", "draw" },
				{ 14, "dairy", "milk" }, { 17, { "bench_1", "hearth_2" }, "sit" }, { 19.5, "door_1", "home" },
			} },
			hh_villager_2 = { speed = WALK, cover = "door_2", day = {
				{ 7, "well", "draw" }, { 9, "bench_2", "sit" }, { 11.5, "hearth_3", "sit" }, { 13.5, "stall", "trade" },
				{ 16, "well", "draw" }, { 17.5, { "table_1", "hearth_1" }, "drink" }, { 21.5, "door_2", "home" },
			} },
			hh_farmhand = { speed = WALK, cover = "door_3", day = {
				{ 6, "field_1", "rake" }, { 12, "table_2", "drink" }, { 13.5, { "field_2", "field_1" }, "rake" }, { 18, "table_2", "drink" }, { 22, "door_3", "home" },
			} },
			hh_fisher = { speed = WALK, cover = "door_4", day = {
				{ 4.5, "nets", "mend" }, { 9.5, "road_in", "trade" }, { 12, "nets", "mend" }, { 17, "table_3", "drink" }, { 23, "door_4", "home" },
			} },
		},
	},
}

return { towns = towns, walk = WALK }
