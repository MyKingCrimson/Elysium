--!strict
-- Purpose: the day plans of townsfolk, animals and wagons: who is where at which hour, and what they do there.
-- Dependencies: none (pure data). Spots and lanes come from LifeMaps, acts from LifeActs, the sums from LifePath.
-- Public API: returns { towns = { [town] = Town }, standing = { [spawn id] = { { hour, act } } }, walk = studs per second }.
--
-- A plan is a list of { hour they set off, spot (or a list to pick one from each day), what they do there, what they carry there? }; "home" means
-- indoors and out of sight. days = { plan, plan } alternates between days (a traveller goes up one day, back the next).
-- Dogs, oxen and wagons use the same rows: with = the one they follow, behind = studs, gait = true walks on legs. Sheep, cows
-- and hens that wander are in LifeMaps (graze). The model
-- they move carries the tag LifeMover and the attribute LifeId.
-- side = studs to the right of the lane's middle, so people who meet pass each other.
-- behind, without with = seconds after the other child in a game of "play".
-- cover = the door they run to when it rains; without one they stay out in it.
-- People who belong to a quest never leave the place the quest names: they only change what they do there.

export type Person = { speed: number?, day: { { any } }?, days: { { { any } } }?, with: string?, behind: number?, side: number?, gait: boolean?, cover: string? }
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
			-- the milk goes to the tavern while it is warm, morning and evening
			hh_villager_1 = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 5.5, "dairy", "milk" }, { 8, "tavern_in", "talk", "pail" }, { 9.2, "stall", "trade" }, { 11, "gather_1", "sit" }, { 12.5, "well", "draw" },
				{ 14, "dairy", "milk" }, { 16.8, "tavern_in", "talk", "pail" }, { 18.3, "fire_3", "warm" }, { 19.5, "gather_2", "sit_talk" }, { 21, "door_1", "home" },
			} },
			hh_villager_2 = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 7, "well", "draw" }, { 9, "bench_2", "sit" }, { 11.5, "gather_3", "sit" }, { 13.5, "stall", "trade" },
				{ 16, "well", "draw" }, { 17.2, "table_1", "drink" }, { 19, "gather_1", "sit_talk" }, { 21.5, "door_2", "home" },
			} },
			-- behind the counter from morning till the lamps are lit
			hh_stall = { speed = WALK, side = 1, cover = "door_3", day = {
				{ 6.8, "stall_keeper", "trade" }, { 12.2, "stall_keeper", "stand" }, { 13.2, "stall_keeper", "trade" },
				{ 18.6, "gather_5", "sit" }, { 21.4, "door_3", "home" },
			} },
			hh_farmhand = { speed = WALK, side = 1, cover = "door_3", day = {
				{ 6, "field_1", "rake" }, { 12, "table_2", "drink" }, { 13.5, { "field_2", "field_1" }, "rake" }, { 17.6, "table_2", "drink" }, { 19.3, "gather_4", "sit" }, { 22, "door_3", "home" },
			} },
			hh_fisher = { speed = WALK, side = 1, cover = "door_4", day = {
				{ 4.5, "nets", "mend" }, { 9.5, "road_in", "trade", "catch" }, { 12, "nets", "mend" }, { 17, "table_3", "drink" },
				{ 19.6, "fire_1", "warm" }, { 20.8, "gather_11", "sit" }, { 23, "door_4", "home" },
			} },
			-- two who always have something to tell each other
			hh_talker_1 = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 8, "chat_1", "talk" }, { 10.5, "chat_3", "stand" }, { 12.7, "chat_3", "talk" }, { 14.7, "bench_1", "sit" }, { 15.8, "chat_1", "talk" },
				{ 17.8, "lawn_bench_1", "sit" }, { 19.1, "gather_9", "sit_talk" }, { 21.8, "door_2", "home" },
			} },
			hh_talker_2 = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 8.2, "chat_2", "talk" }, { 11.2, "stall", "trade" }, { 12.8, "chat_4", "talk" }, { 14.4, "well", "draw" }, { 15.7, "chat_2", "talk" },
				{ 17.9, "bench_1", "sit" }, { 19.2, "gather_10", "sit_talk" }, { 22, "door_1", "home" },
			} },
			hh_oldman = { speed = 3.4, side = 1, cover = "door_5", day = {
				{ 7.5, "lawn_bench_2", "sit" }, { 12, "gather_7", "sit" }, { 14.5, "lawn_bench_2", "sit" }, { 17.7, "gather_7", "sit_talk" }, { 21.6, "door_5", "home" },
			} },
			hh_child_1 = { speed = 7, side = 1, cover = "door_5", day = {
				{ 8.5, "play_1", "play" }, { 12, "door_5", "home" }, { 13, "play_1", "play" }, { 18.2, "gather_8", "sit" }, { 20.2, "door_5", "home" },
			} },
			hh_child_2 = { speed = 7, side = 1, behind = 1.6, cover = "door_4", day = {
				{ 8.6, "play_2", "play" }, { 12.1, "door_4", "home" }, { 13.1, "play_2", "play" }, { 18.3, "gather_6", "sit" }, { 20, "door_4", "home" },
			} },
			-- baskets from the cart to the stall and back, the whole morning and again after noon
			hh_carrier = { speed = WALK, side = 1.5, cover = "door_4", day = {
				{ 7, "load_1", "stand" }, { 7.8, "load_2", "stand", "basket" }, { 8.4, "load_1", "stand" }, { 9, "load_2", "stand", "basket" }, { 9.6, "load_1", "stand" },
				{ 10.2, "load_2", "stand", "basket" }, { 10.8, "load_1", "stand" }, { 11.4, "load_2", "stand", "basket" }, { 12, "bench_1", "sit" }, { 14, "load_1", "stand" },
				{ 14.6, "load_2", "stand", "basket" }, { 15.2, "load_1", "stand" }, { 15.8, "load_2", "stand", "basket" }, { 16.4, "load_1", "stand" }, { 17, "load_2", "stand", "basket" },
				{ 17.8, "fire_2", "warm" }, { 19.4, "gather_12", "sit" }, { 21.4, "door_4", "home" },
			} },
			hh_waller = { speed = WALK, side = 1, cover = "door_5", day = {
				{ 7, "wall_work", "lay" }, { 11.8, "lawn_bench_1", "sit" }, { 13, "wall_work", "lay" }, { 17.8, "bench_2", "sit" }, { 19, "gather_3", "sit" }, { 21.9, "door_5", "home" },
			} },
			hearthholm_dog = { with = "hh_villager_1", behind = 5, side = 2.5, gait = true },
		},
	},
	-- The golden road between the cities. It takes a walker about four hours of the game's day from Astorre to Auramvale.
	-- They come out of one gate in the morning and are gone behind the other by dusk; the next day they walk back.
	gilded_path = {
		needs = "gilded_path.vessina_road",
		people = {
			tr_priest = { speed = WALK, side = 6, days = {
				{ { 6.5, "astorre_1", "press" }, { 8, "astorre_2", "press" }, { 9.5, "astorre_3", "press" }, { 11, "astorre_4", "press" }, { 13, "auramvale_north", "home" } },
				{ { 7, "astorre_4", "press" }, { 9, "astorre_3", "press" }, { 10.5, "astorre_2", "pray" }, { 12, "astorre_1", "press" }, { 13.5, "astorre_gate", "home" } },
			} },
			tr_pilgrim = { speed = 4.6, side = 7, days = {
				{ { 8.5, "astorre_3", "press" }, { 11.5, "auramvale_north", "home" } }, { { 11.5, "astorre_3", "press" }, { 14, "astorre_gate", "home" } },
			} },
			tr_carter = { speed = 7, side = 5, days = {
				{ { 8, "auramvale_north", "home" } }, { { 8.5, "astorre_gate", "home" } },
			} },
			tr_trader = { speed = 5.4, side = 6, days = {
				{ { 11.5, "astorre_gate", "home" } }, { { 11, "astorre_2", "stand" }, { 13.5, "auramvale_north", "home" } },
			} },
			tr_singer = { speed = WALK, side = 7, days = {
				{ { 6.5, "vessina_1", "press" }, { 8.5, "auramvale_south", "home" }, { 15, "vessina_1", "stand" }, { 17.5, "vessina_gate", "home" } },
			} },
			-- to the Wall and home again: eleven days on, twenty-eight off, and nobody hurries
			tr_paladin_out = { speed = 5.6, side = 6, days = {
				{ { 7, "wall_2", "pray" }, { 11, "lumengard_gate", "home" } }, { { 7.5, "auramvale_south", "home" } },
			} },
			tr_paladin_home = { speed = 4, side = 6, days = {
				{ { 6.5, "wall_3", "sit_ground" }, { 9, "wall_1", "sit_ground" }, { 14, "auramvale_south", "home" } }, { { 8, "lumengard_gate", "home" } },
			} },
			tr_cleric = { speed = 5.6, side = 7.5, days = {
				{ { 7, "wall_1", "press" }, { 10, "lumengard_gate", "home" } }, { { 9, "auramvale_south", "home" } },
			} },
			meadow_dog = { with = "tr_pilgrim", behind = 4, side = 4, gait = true },
			-- three ox wagons: the drover walks beside his animals, out after breakfast and home in the afternoon
			wine_drover = { speed = WALK, side = 4.5, day = { { 7, "wine_b", "home" }, { 14, "wine_a", "home" } } },
			wine_oxen = { with = "wine_drover", behind = 1, side = 0, gait = true },
			wine_wagon = { with = "wine_drover", behind = 13.2, side = 0 },
			goods_drover = { speed = WALK, side = 4.5, day = { { 7, "goods_b", "home" }, { 14, "goods_a", "home" } } },
			goods_oxen = { with = "goods_drover", behind = 1, side = 0, gait = true },
			goods_wagon = { with = "goods_drover", behind = 13.2, side = 0 },
			hay_drover = { speed = WALK, side = 4.5, day = { { 8, "hay_b", "home" }, { 14, "hay_a", "home" } } },
			hay_oxen = { with = "hay_drover", behind = 1, side = 0, gait = true },
			hay_wagon = { with = "hay_drover", behind = 13.2, side = 0 },
			tr_elf = { speed = 5.2, side = 6, days = {
				{ { 9, "vessina_gate", "home" } }, { { 8, "vessina_1", "press" }, { 10, "auramvale_south", "home" } },
			} },
		},
	},
}

-- People whose town has no day plan yet (or not in this place): they stay where they stand and change what they do there by
-- the hour. Only acts that need nothing around them: no seat, no anvil, no partner. A day plan above wins as soon as it runs.
local KEEPER = { { 6, "sweep" }, { 8.5, "stand" }, { 13, "read" }, { 15, "stand" }, { 18, "sweep" }, { 19, "stand" } }
local GUARD = { { 0, "stand" }, { 7, "fold" }, { 11, "stand" }, { 14, "fold" }, { 20, "stand" } }
local PRIEST = { { 5.5, "pray" }, { 8, "stand" }, { 12, "pray" }, { 13, "read" }, { 16, "stand" }, { 18, "pray" }, { 20.5, "stand" } }
local TRADER = { { 0, "stand" }, { 7, "trade" }, { 12, "stand" }, { 13.5, "trade" }, { 19, "stand" } }
local SCHOLAR = { { 0, "stand" }, { 8, "read" }, { 12, "stand" }, { 13, "read" }, { 20, "stand" } }
local SWEEPER = { { 0, "stand" }, { 6, "sweep" }, { 9, "stand" }, { 17.5, "sweep" }, { 19, "stand" } }
local ROADHAND = { { 0, "stand" }, { 7, "press" }, { 11.8, "stand" }, { 13, "press" }, { 17.5, "stand" } }
local FOREMAN = { { 0, "stand" }, { 7, "fold" }, { 9.5, "read" }, { 11, "fold" }, { 18, "stand" } }

local standing: { [string]: { { any } } } = {
	joe = SWEEPER, shrinekeeper = PRIEST, hh_villager_2 = SWEEPER,
	aldith = KEEPER, hild = KEEPER, perrin = KEEPER, berit = KEEPER,
	crew_lead = FOREMAN, dorrin = FOREMAN, sefa = FOREMAN, rw_mason = ROADHAND, rw_coinlayer = ROADHAND, rw_novice = SCHOLAR,
	ws_priest = PRIEST, ws_paladin = GUARD, gp_pilgrim = ROADHAND,
	rosamund = SWEEPER, br_maltster = { { 0, "stand" }, { 6, "rake" }, { 11.5, "stand" }, { 13, "rake" }, { 17.5, "stand" } },
	stallkeeper = TRADER, au_clerk = SCHOLAR, au_watch = GUARD,
	as_market = TRADER, as_student = SCHOLAR, as_terrace = SWEEPER, orrin = SCHOLAR,
	ve_guard = GUARD, ve_servant = SWEEPER,
	lu_guard = GUARD, lu_guard_2 = { { 0, "fold" }, { 6, "stand" }, { 10, "fold" }, { 13, "stand" }, { 18, "fold" } }, lu_cleric = PRIEST, pell = PRIEST,
	hesper = SCHOLAR,
}

return { towns = towns, standing = standing, walk = WALK }
