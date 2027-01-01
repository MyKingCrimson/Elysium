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
-- work = who moves which thing (LifeWork): by = the person, act = while they do this, model = the LifeId of the map's model.
-- cover = the door they run to when it rains; without one they stay out in it.
-- People who belong to a quest never leave the place the quest names: they only change what they do there.

export type Person = { speed: number?, day: { { any } }?, days: { { { any } } }?, with: string?, behind: number?, side: number?, gait: boolean?, cover: string? }
-- haul = a net on a rope: its people from the net backwards, hours = { they begin, it lies on the beach, it is gone }, the last place of its knot (on
-- the ground), yaw = towards the sea, slope = studs up per stud inland, out = studs it starts further out; along the rope, studs behind the knot:
-- coil = the loose end, post = what it is made fast to; beat = pulls per second (as in LifeActs), knot = its height, leaps = where fish jump.
export type Haul = { people: { string }, hours: { { number } }, x: number, y: number, z: number, yaw: number, slope: number, out: number, coil: number, post: number, beat: number, knot: number, leaps: { { number } } }
export type Town = { needs: string, people: { [string]: Person }, haul: Haul?, work: { [string]: { by: string, act: string, model: string? } }? } -- needs: a place the map must mark before the plan runs

-- A day of the same few stops over and over: { from, to?, every?, stops with their hour counted from the start of the round }.
-- Coming from indoors nobody carries a load for two, so the first way of a run is empty-handed.
local function rounds(...: { [any]: any }): { { any } }
	local day = {}
	for _, run in ipairs({ ... }) do
		for hour = run.from, run.to or run.from, run.every or 1 do
			for i, s in ipairs(run) do
				table.insert(day, { hour + s[1], s[2], s[3], if hour == run.from and i == 1 then nil else s[4] })
			end
		end
	end
	return day
end

-- A seat at the council's table: two sessions, the hours at which they speak, what they do between them, and the evening.
local function council(seat: string, late: number, speaks: { number }, noon: { any }, ...: { any }): Person
	local day = { { 8.7 + late, seat, "sit_council" }, { speaks[1], seat, "sit_talk" }, { speaks[1] + 0.4, seat, "sit_council" }, noon,
		{ 13.7 + late, seat, "sit_council" }, { speaks[2], seat, "sit_talk" }, { speaks[2] + 0.4, seat, "sit_council" }, ... }
	return { speed = 4, side = 1, day = day }
end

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
	-- The next three wait for their map file (spots and lanes) and the marker named in `needs`. Which spots: tools/life/spots-next-towns.md.
	-- Today's street and market. The names of the spots are those of the redrawn town (life-maps/later), so the people move over with it.
	brewham = {
		needs = "brewham.market",
		people = {
			-- the hop garden: pick until the basket is full, carry it to the drying kiln, back to the rows
			br_hopper_1 = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 6.5, "hop_1", "pick" }, { 8.8, "kiln_door", "stand", "basket" }, { 9.4, "hop_2", "pick" }, { 11.6, "kiln_door", "stand", "basket" }, { 12.2, "bench_1", "sit" },
				{ 13.3, "hop_1", "pick" }, { 16, "kiln_door", "stand", "basket" }, { 17.4, "table_1", "drink" }, { 20.6, "door_1", "home" },
			} },
			br_hopper_2 = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 6.8, "hop_3", "pick" }, { 10.2, "kiln_door", "stand", "basket" }, { 10.8, "hop_3", "pick" }, { 12.3, "bench_2", "sit" }, { 13.4, "hop_3", "pick" },
				{ 17.2, "kiln_door", "stand", "basket" }, { 17.9, "table_2", "drink" }, { 21, "door_2", "home" },
			} },
			-- the maltster turns the malt in front of the middle kettle, the brewer has the open vats of the other two
			br_maltster = { speed = WALK, side = 1, cover = "malt_door", day = {
				{ 5.5, "malt_floor", "shovel_malt" }, { 9, "malt_door", "fold" }, { 10.5, "malt_floor", "shovel_malt" }, { 12.4, "table_3", "drink" }, { 13.8, "malt_floor", "shovel_malt" },
				{ 18, "table_3", "drink" }, { 22, "malt_door", "home" },
			} },
			br_brewer = { speed = WALK, side = 1, cover = "door_4", day = {
				{ 5.2, "kettle_1", "stir_vat" }, { 8.3, "kettle_3", "stir_vat" }, { 11.9, "yard", "fold" }, { 13.1, "kettle_1", "stir_vat" }, { 15.8, "kettle_3", "stir_vat" }, { 18.4, "door_4", "home" },
			} },
			br_cooper = { speed = WALK, side = 1, cover = "door_3", day = {
				{ 7, "cooperage", "knock" }, { 11.8, "bench_3", "sit" }, { 13, "cooperage", "knock" }, { 17.2, "yard", "talk" }, { 18.6, "table_4", "drink" }, { 21.6, "door_3", "home" },
			} },
			-- full casks from the stack: one after the other to the wagon for Astorre and the Wall, and by the pole to the Barley Mow; the empty one comes back
			br_roller = { speed = 3, side = 1, cover = "door_7", day = rounds(
				{ from = 6.6, to = 10.2, every = 1.8, { 0, "barrels", "stand" }, { 0.9, "dray", "stand", "barrel" } },
				{ from = 12, { 0, "door_7", "home" } },
				{ from = 13.2, to = 15, every = 1.8, { 0, "barrels", "stand" }, { 0.9, "dray", "stand", "barrel" } },
				{ from = 17.4, { 0, "table_5", "drink" }, { 3.4, "door_7", "home" } }) },
			br_cask_1 = { speed = 3, side = 0, pair = 6.1, day = rounds(
				{ from = 6.3, to = 11, every = 1.3, { 0, "cask_from", "stand", "cask" }, { 0.65, "cask_to", "stand", "cask" } },
				{ from = 12.2, { 0, "door_12", "home" } },
				{ from = 13.4, to = 16.1, every = 1.3, { 0, "cask_from", "stand", "cask" }, { 0.65, "cask_to", "stand", "cask" } },
				{ from = 17.4, { 0, "door_12", "home" } }) },
			br_cask_2 = { with = "br_cask_1", pair = 6.1 },
			-- it is their wagon: with the oxen in the morning, then everything has to be counted
			br_carter = { speed = 4.4, side = 1, cover = "door_8", day = {
				{ 6, "oxen", "talk" }, { 8.6, "stall_3_front", "trade" }, { 9.6, "oxen", "fold" }, { 12.6, "door_8", "home" }, { 13.8, "oxen", "talk" }, { 16.6, "door_8", "home" }, { 22.4, "table_3", "drink" }, { 26.8, "door_8", "home" },
			} },
			br_market = { speed = WALK, side = 1, cover = "door_4", day = {
				{ 6.5, "stall_keeper", "trade" }, { 12, "stall_keeper", "stand" }, { 13, "stall_keeper", "trade" }, { 18.4, "talk_3", "talk" }, { 19.8, "door_4", "home" },
			} },
			br_seller_1 = { speed = WALK, side = 1, cover = "door_9", day = {
				{ 6.2, "stall_2", "offer", "tray" }, { 8, "stall_2", "trade" }, { 9.4, "stall_2", "offer" }, { 11.4, "stall_2", "fold" }, { 12.4, "stall_2", "offer" }, { 15.5, "stall_2", "trade" }, { 18.5, "talk_4", "talk" }, { 19.9, "door_9", "home" },
			} },
			br_seller_2 = { speed = WALK, side = 1, cover = "door_10", day = {
				{ 6.8, "stall_3", "offer_basket", "basket" }, { 8.6, "stall_3", "trade" }, { 10, "stall_3", "offer_basket" }, { 12.2, "stall_3", "stand" }, { 13.4, "stall_3", "offer_basket" }, { 15.4, "stall_3", "trade" }, { 17.6, "door_10", "home" },
			} },
			br_buyer = { speed = WALK, side = 1, cover = "door_6", day = {
				{ 8, "stall_front", "trade" }, { 9.6, "door_6", "home", "basket" }, { 12.4, "stall_2_front", "trade" }, { 13.2, "door_6", "home", "basket" }, { 14.2, "gate_talk_1", "talk" },
				{ 16.2, "stall_front", "trade" }, { 17.5, "door_6", "home", "basket" },
			} },
			br_shopper = { speed = 4.6, side = 1, cover = "door_11", day = {
				{ 7.4, "stall_2_front", "trade" }, { 9, "stall_4_front", "trade" }, { 10, "door_11", "home", "basket" }, { 14.6, "stall_2_front", "trade" }, { 15.6, "stall_3_front", "trade" },
				{ 16.8, "door_11", "home", "basket" },
			} },
			-- when the street sleeps: the drinker, the carter and a neighbour by the lantern of the Barley Mow, till the last cup
			br_drinker = { speed = 4.2, side = 1, cover = "tavern_in", day = {
				{ 9.5, "gate_talk_2", "fold" }, { 11.3, "table_4", "drink" }, { 14.1, "gate_talk_2", "talk" }, { 16.4, "table_4", "drink" }, { 18.4, "tavern_in", "home" }, { 21.3, "table_2", "drink" }, { 26.6, "tavern_in", "home" },
			} },
			-- the street in front of the houses, before and after the market
			br_sweeper = { speed = 4, side = 1, cover = "door_12", day = {
				{ 6.1, "sweep", "sweep_street" }, { 9.2, "bench_3", "sit" }, { 10.2, "sweep", "sweep_street" }, { 12, "door_12", "home" }, { 16.8, "sweep", "sweep_street" }, { 19, "door_12", "home" },
			} },
			-- two on their bench with a view of the oxen
			br_elder_1 = { speed = 3, side = 1, cover = "door_8", day = {
				{ 7.6, "bench_4", "sit_talk" }, { 12.1, "door_8", "home" }, { 14, "bench_4", "sit" }, { 15, "bench_4", "sit_talk" }, { 19.4, "door_8", "home" },
			} },
			br_elder_2 = { speed = 3, side = 1, cover = "door_6", day = {
				{ 8.2, "bench_5", "sit" }, { 9, "bench_5", "sit_talk" }, { 11.8, "door_6", "home" }, { 14.4, "bench_5", "sit_talk" }, { 18.6, "door_6", "home" },
			} },
			br_talker_1 = { speed = WALK, side = 1, cover = "door_11", day = {
				{ 7.2, "talk_1", "talk" }, { 10.4, "stall_front", "trade" }, { 11.6, "talk_1", "talk" }, { 13, "door_11", "home" }, { 15.2, "talk_1", "talk" }, { 18, "door_11", "home" },
			} },
			br_talker_2 = { speed = WALK, side = 1, cover = "door_9", day = {
				{ 7, "talk_2", "talk" }, { 10.2, "talk_2", "fold" }, { 11.4, "talk_2", "talk" }, { 12.8, "door_9", "home" }, { 15, "talk_2", "talk" }, { 18.2, "door_9", "home" }, { 21, "night_1", "talk" }, { 25, "door_9", "home" },
			} },
			br_child_1 = { speed = 7, side = 1, cover = "door_4", day = { { 8.5, "play_1", "play" }, { 12, "door_4", "home" }, { 13.2, "play_1", "play" }, { 18.2, "door_4", "home" } } },
			br_child_2 = { speed = 7, side = 1, behind = 1.6, cover = "door_6", day = { { 8.6, "play_2", "play" }, { 12.1, "door_6", "home" }, { 13.3, "play_2", "play" }, { 18, "door_6", "home" } } },
			brewham_dog = { with = "br_buyer", behind = 5, side = 2.5, gait = true },
		},
	},
	-- The foresters' town: the yard south of the hall, the fire behind it, one gate. Who works the timber eats at the fire at noon.
	-- Lumengard, the war camp that supplies the Wall: the masons' yard, the carts, the clergy camp and the court where the names are cut (muster square and War Road).
	lumengard = {
		needs = "lumengard.square",
		work = { stay = { by = "lu_wheel", act = "true_wheel", at = "wheel" } },
		people = {
			ma_master = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 7, "plan", "hold_plan", "plan" }, { 9.5, "plan", "talk" }, { 10.5, "plan", "hold_plan" }, { 13.1, "door_1", "home" }, { 14, "plan", "hold_plan", "plan" }, { 16, "plan", "fold" }, { 18, "door_1", "home" },
			} },
			ma_cut = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 7, "block", "cut_block" }, { 12, "pot_front", "fold" }, { 13, "block", "cut_block" }, { 17.6, "chat_1", "talk" }, { 20, "door_2", "home" },
			} },
			ma_lime = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 6.8, "lime", "mix_lime" }, { 10, "lime", "fold" }, { 10.4, "lime", "mix_lime" }, { 12.9, "door_2", "home" }, { 13.9, "lime", "mix_lime" }, { 17.4, "door_2", "home" },
			} },
			-- two hands of bricks to wherever the wall is being mended, until the light goes
			ma_hod = { speed = 4.4, side = 1, cover = "door_1", day = rounds(
				{ from = 7, to = 11.8, every = 1.2, { 0, "bricks", "stand" }, { 0.5, "wall_work", "stand", "bricks" } },
				{ from = 13.1, { 0, "stool_1", "sit_talk" } },
				{ from = 14, to = 16.4, every = 1.2, { 0, "bricks", "stand" }, { 0.5, "wall_work", "stand", "bricks" } },
				{ from = 17.6, { 0, "door_1", "home" } }) },
			ca_load = { speed = 4.4, side = 1, cover = "door_1", day = rounds(
				{ from = 6.5, to = 12.5, every = 1, { 0, "cart_1", "stand" }, { 0.5, "stack", "stand", "sack" } },
				{ from = 14.2, { 0, "stool_1", "drink" } },
				{ from = 15, to = 17, every = 1, { 0, "cart_1", "stand" }, { 0.5, "stack", "stand", "sack" } },
				{ from = 18, { 0, "door_1", "home" } }) },
			ca_driver = { speed = WALK, side = 1, cover = "door_3", day = {
				{ 6.5, "cart_2", "fold" }, { 9, "cart_2", "talk" }, { 11.5, "cart_2", "fold" }, { 15, "cart_2", "talk" }, { 18.2, "stool_1", "drink" }, { 21, "door_3", "home" },
			} },
			-- seven camps to run between, and all of them know the slate
			ca_run = { speed = 7, side = -1, cover = "door_3", day = rounds(
				{ from = 8, to = 9.5, every = 1.5, { 0, "chat_1", "odds" }, { 0.5, "pot_front", "odds" }, { 1, "chat_2", "odds" } },
				{ from = 11, { 0, "chat_1", "odds" }, { 1, "chat_2", "odds" } },
				{ from = 13.5, to = 15, every = 1.5, { 0, "chat_1", "odds" }, { 0.5, "pot_front", "odds" }, { 1, "chat_2", "odds" } },
				{ from = 17, { 0, "door_3", "home" } }) },
			lu_wheel = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 7, "wheel", "true_wheel" }, { 10.6, "wheel", "talk" }, { 11.2, "wheel", "true_wheel" }, { 14, "stool_2", "drink" }, { 15, "wheel", "true_wheel" }, { 18, "door_1", "home" },
			} },
			lu_nail = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 6.5, "anvil", "hammer" }, { 12, "anvil", "talk" }, { 12.9, "anvil", "hammer" }, { 16, "anvil", "fold" }, { 16.4, "anvil", "hammer" }, { 18.5, "door_2", "home" },
			} },
			lu_coal = { speed = 4.2, side = 1, cover = "door_3", day = rounds(
				{ from = 6, to = 9, every = 1.5, { 0, "coal", "stand" }, { 0.7, "coal_fire", "stand", "straps" } },
				{ from = 10.5, { 0, "coal", "fold" }, { 1.5, "stool_3", "drink" }, { 2.5, "door_3", "home" } },
				{ from = 16.6, to = 18.1, every = 1.5, { 0, "coal", "stand" }, { 0.7, "coal_fire", "stand", "straps" } },
				{ from = 19.4, { 0, "door_3", "home" } }) },
			lu_kitchen = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 5.5, "pot", "stir_pot" }, { 9, "pot", "fold" }, { 10, "pot", "stir_pot" }, { 15, "door_2", "home" }, { 16.4, "pot", "stir_pot" }, { 21, "door_2", "home" },
			} },
			lu_groom = { speed = WALK, side = 1, cover = "door_1", day = rounds(
				{ from = 6.4, to = 9.4, every = 1, { 0, "hay", "stand" }, { 0.5, "pen", "hold_hay", "hay" } },
				{ from = 10.4, { 0, "pen", "fold" }, { 3.7, "stool_3", "drink" }, { 4.6, "pen", "talk" } },
				{ from = 16, to = 18, every = 1, { 0, "hay", "stand" }, { 0.5, "pen", "hold_hay", "hay" } },
				{ from = 19, { 0, "door_1", "home" } }) },
			lu_net = { speed = 3.4, side = 1, cover = "door_5", day = {
				{ 7.5, "nets", "mend_stool" }, { 12.2, "nets", "sit_talk_stool" }, { 13, "nets", "mend_stool" }, { 17.5, "stool_2", "sit_talk" }, { 20.5, "door_5", "home" },
			} },
			lu_salt = { speed = WALK, side = 1, cover = "door_4", day = rounds(
				{ from = 7, to = 11, every = 2, { 0, "fish", "pick_low" }, { 1.2, "fish_rack", "hold_fish", "fish" } },
				{ from = 13, to = 17, every = 2, { 0, "fish", "pick_low" }, { 1.2, "fish_rack", "hold_fish", "fish" } },
				{ from = 19, { 0, "door_4", "home" } }) },
			-- four hours at one vessel, and the teacher's sand beside it; the bed is still warm from the last shift
			lu_noon = { speed = 3.8, side = 1, day = {
				{ 11.1, "shrine", "pray" }, { 11.8, "vessel", "fill_vessel" }, { 16.1, "tent_beds", "home" },
			} },
			in_train = { speed = WALK, side = 1, day = {
				{ 8.6, "glass", "talk" }, { 11.8, "glass", "time_prayer" }, { 16.2, "glass", "fold" }, { 17.4, "door_8", "home" },
			} },
			lu_beds = { speed = WALK, side = 1, cover = "beds_door", day = rounds(
				{ from = 7.2, to = 19.2, every = 4, { 0, "beds_door", "stand" }, { 0.8, "tent_beds", "hold_blankets", "blankets" }, { 1.8, "tent_beds", "fold" } },
				{ from = 23.2, { 0, "beds_door", "home" } }) },
			-- a coal from the First Flame to whoever needs a fire
			lu_flame = { speed = 4, side = 1, cover = "door_7", day = {
				{ 6, "shrine", "pray" }, { 10.9, "coal_fire", "hold_ember", "ember" }, { 12.4, "shrine", "stand" }, { 14.4, "coal_fire", "hold_ember", "ember" }, { 15.8, "shrine", "pray" }, { 18.8, "pot_front", "hold_ember", "ember" }, { 20.4, "door_7", "home" },
			} },
			lu_heal = { speed = WALK, side = 1, cover = "door_8", day = {
				{ 7, "tent_heal", "grind" }, { 10.4, "tent_heal", "talk" }, { 11.2, "tent_heal", "grind" }, { 13, "tent_heal", "fold" }, { 13.8, "tent_heal", "grind" }, { 18.4, "door_8", "home" },
			} },
			-- a name for everybody who does not come back: cut, painted, read aloud
			lu_cut = { speed = WALK, side = 1, cover = "door_6", day = {
				{ 7, "name_1", "cut_name" }, { 12.2, "name_1", "fold" }, { 13, "name_1", "cut_name" }, { 17.2, "door_6", "home" },
			} },
			lu_widow = { speed = 4.2, side = 1, cover = "door_6", day = {
				{ 8.5, "name_2", "paint_name" }, { 12.4, "name_2", "mourn" }, { 13.2, "name_2", "paint_name" }, { 17, "chat_2", "talk" }, { 18.6, "door_6", "home" },
			} },
			lu_line = { speed = 4, side = 1, day = {
				{ 6.5, "line", "read" }, { 9, "door_7", "home" }, { 17.4, "line", "read" }, { 22.5, "door_7", "home" },
			} },
		},
	},
	-- The Court of Petition and the council room behind it: two sessions a day, the seven take turns to speak.
	lumengard_hall = {
		needs = "lumengard.council_door",
		people = {
			co_noon = council("seat_noon", 0, { 11.1, 15.6 }, { 12.1, "court_1", "talk" }, { 17.3, "hall_door_1", "home" }),
			co_flame = council("seat_flame", 0.06, { 9.7, 14.6 }, { 12.2, "hall_door_1", "home" }, { 17.1, "court_1", "talk" }, { 18.6, "hall_door_1", "home" }),
			co_way = council("seat_way", 0.12, { 10.7, 16.1 }, { 12.1, "court_2", "talk" }, { 17.3, "hall_door_2", "home" }),
			co_root = council("seat_root", 0.18, { 11.5, 15.1 }, { 12.5, "court_3", "fold" }, { 17.3, "hall_door_3", "home" }),
			-- no vote before the names of the dead; whoever still has names to read does not go out at noon
			co_door = { speed = 4, side = 1, day = {
				{ 8.5, "seat_door", "sit_names", "reports" }, { 9.6, "seat_door", "sit_council" }, { 12.2, "seat_door", "sit_names" }, { 14.3, "seat_door", "sit_council" }, { 17.2, "hall_door_1", "home" },
			} },
			co_tide = council("seat_tide", 0.24, { 10.2, 16.5 }, { 12.1, "petition_2", "talk" }, { 17.3, "hall_door_1", "home" }),
			co_grey = council("seat_grey", 0.3, { 9.95, 14.85 }, { 12.4, "sun", "fold" }, { 17.1, "court_2", "talk" }, { 18.6, "keep_in", "home" }),
			in_init = { speed = 5.5, side = 1, cover = "keep_in", day = rounds(
				{ from = 6.5, to = 15.5, every = 3, { 0, "keep_in", "home" }, { 1.5, "passage", "hold_reports", "reports" } },
				{ from = 18.8, { 0, "keep_in", "home" } }) },
			in_agent = { speed = WALK, side = 1, day = { { 6, "watch", "keep_register" }, { 22, "watch_in", "home" } } },
			in_coat = { speed = WALK, side = 1, cover = "keep_in", day = {
				{ 9, "court_3", "wait_shut" }, { 12.3, "keep_in", "home" }, { 13.7, "court_3", "wait_shut" }, { 17.4, "keep_in", "home" },
			} },
			in_burn = { speed = 4.4, side = 1, day = {
				{ 5.5, "ash", "rake_ash", "hook" }, { 9, "keep_in", "hold_hook", "hook" }, { 11, "ash", "rake_ash", "hook" }, { 13, "keep_in", "home" }, { 16, "ash", "rake_ash", "hook" }, { 19, "keep_in", "home", "hook" },
			} },
			-- six shifts a day, and the bell wakes every one of them
			lu_bell = { speed = WALK, side = 1, day = {
				{ 3.8, "rope", "ring_shift" }, { 4.4, "hall_door_6", "home" }, { 7.8, "rope", "ring_shift" }, { 8.4, "cloister_sit", "fold" }, { 11.8, "rope", "ring_shift" }, { 12.4, "cloister_sit", "talk" }, { 13.4, "cloister_sit", "fold" },
				{ 15.8, "rope", "ring_shift" }, { 16.4, "cloister_sit", "fold" }, { 19.8, "rope", "ring_shift" }, { 20.4, "hall_door_6", "home" }, { 23.8, "rope", "ring_shift" }, { 24.4, "hall_door_6", "home" },
			} },
			lu_root = { speed = 3.4, side = 1, cover = "hall_door_3", day = {
				{ 6.5, "garden_1", "pick_low" }, { 9, "garden_2", "pick_low" }, { 11, "garden_1", "pray" }, { 12.1, "garden_1", "fold" }, { 13.6, "garden_1", "pick_low" }, { 17, "hall_door_3", "home" },
			} },
			lu_tally = { speed = 4, side = 1, cover = "hall_door_2", day = {
				{ 8, "desk", "odds" }, { 9.8, "sun", "odds" }, { 11.5, "desk", "talk" }, { 14.2, "sun", "odds" }, { 15, "desk", "odds" }, { 17.6, "hall_door_2", "home" },
			} },
			-- this coin and this fish and this name: waiting for the door to open
			lu_cradle = { speed = WALK, side = 1, cover = "hall_door_1", day = {
				{ 8, "petition_1", "hold_petition", "petition" }, { 12.2, "petition_1", "talk" }, { 13.6, "petition_1", "hold_petition" }, { 17.2, "hall_door_1", "home", "petition" },
			} },
		},
	},
	axholm = {
		needs = "axholm.yard",
		people = {
			ax_splitter = { speed = WALK, side = 1, cover = "hall_in", day = {
				{ 6.5, "split", "knock" }, { 9.8, "chips", "fold" }, { 10.3, "split", "knock" }, { 12, "fire_1", "warm" }, { 13, "split", "knock" }, { 16, "chips", "talk" }, { 16.5, "split", "knock" }, { 18, "hall_in", "home" }, { 22, "door_5", "home" },
			} },
			ax_oarmaker = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 7, "oars", "shave_oar" }, { 12.2, "oars", "talk" }, { 13, "oars", "shave_oar" }, { 17.5, "door_1", "home" },
			} },
			-- upwind of the kettle, all day; the paddle stays with it
			ax_tar = { speed = 4.2, side = 1, day = {
				{ 6.2, "tar", "stir_tar" }, { 12.6, "tar", "fold" }, { 13.2, "tar", "stir_tar" }, { 18.4, "tar_water", "fold" }, { 19, "door_7", "home" },
			} },
			ax_buyer = { speed = WALK, side = 1, cover = "hall_in", day = {
				{ 8, "masts_1", "sound_log" }, { 10.2, "masts_2", "sound_log" }, { 12.2, "oars_talk", "talk" }, { 13, "fire_2", "warm" }, { 14, "masts_2", "sound_log" }, { 15.6, "masts_1", "sound_log" }, { 17, "hall_in", "home" },
			} },
			-- planks from the yard to the wagons outside the gate, four times
			ax_hauler = { speed = 4.4, side = 1, cover = "door_3", day = rounds(
				{ from = 6.6, to = 10.8, every = 1.4, { 0, "load_yard", "stand" }, { 0.5, "load_gate", "stand", "plank" } },
				{ from = 12.2, { 0, "fire_3", "warm" } },
				{ from = 13.4, to = 14.8, every = 1.4, { 0, "load_yard", "stand" }, { 0.5, "load_gate", "stand", "plank" } },
				{ from = 16.6, { 0, "load_gate", "fold" }, { 1.6, "door_3", "home" } }) },
			ax_cook = { speed = WALK, side = 1, cover = "hall_in", day = {
				{ 6, "pot", "stir_pot" }, { 8.6, "hall_in", "home" }, { 11, "pot", "stir_pot" }, { 13.4, "hall_in", "home" }, { 17, "pot", "stir_pot" }, { 20.5, "door_6", "home" },
			} },
			-- a round along the inside of the houses at one, and once more before midnight
			ax_guard = { speed = 4, side = 1, day = {
				{ 6.5, "gate_1", "guard_gate", "ash_staff" }, { 13, "row_1", "guard_gate", "ash_staff" }, { 14.4, "gate_1", "guard_gate", "ash_staff" }, { 20, "fire_4", "guard_gate", "ash_staff" }, { 23, "gate_1", "guard_gate", "ash_staff" }, { 25.5, "door_14", "home" },
			} },
			ax_clerk = { speed = WALK, side = 1, cover = "door_4", day = {
				{ 8, "gate_2", "read" }, { 10.4, "gate_2", "stand" }, { 11, "gate_2", "read" }, { 12.5, "hall_in", "home" }, { 13.5, "gate_2", "read" }, { 17.5, "hall_in", "home" }, { 20.4, "door_4", "home" },
			} },
			ax_furs = { speed = WALK, side = 1, cover = "door_8", day = {
				{ 8, "furs", "show_pelt", "pelt" }, { 9.6, "furs", "trade" }, { 10.8, "furs", "show_pelt" }, { 12, "fire_5", "warm" }, { 13, "furs", "show_pelt" }, { 15, "furs", "trade" }, { 16.4, "furs", "show_pelt" }, { 18, "door_8", "home", "pelt" },
			} },
			ax_sail = { speed = WALK, side = 1, cover = "door_10", day = {
				{ 7.5, "sail", "sew_sail" }, { 12.1, "sail", "sit" }, { 13, "sail", "sew_sail" }, { 17.4, "door_10", "home" },
			} },
			-- the bench at the fire: her needles, his little boats
			ax_knitter = { speed = 3.4, side = 1, cover = "door_9", day = {
				{ 9, "bench_1a", "knit" }, { 12, "bench_1a", "drink" }, { 13, "bench_1a", "sit_talk" }, { 14, "bench_1a", "knit" }, { 19, "door_9", "home" },
			} },
			ax_raftsman = { speed = 3, side = 1, cover = "hall_in", day = {
				{ 8.5, "bench_1b", "carve" }, { 12, "bench_1b", "drink" }, { 13.3, "bench_1b", "sit_talk" }, { 15, "bench_1b", "carve" }, { 18.5, "bench_1b", "sit_talk" }, { 21, "hall_in", "home" },
			} },
			-- a young pine out of the bed, into the row, all day long
			ax_planter = { speed = WALK, side = 1, cover = "door_13", day = rounds(
				{ from = 6.4, to = 14.4, every = 2, { 0, "nursery_1", "crab" }, { 0.4, "row_1", "plant_pine", "seedling" }, { 1, "nursery_1", "crab" }, { 1.4, "row_2", "plant_pine", "seedling" } },
				{ from = 16.6, { 0, "nursery_1", "fold" }, { 1.4, "door_13", "home" } }) },
			ax_gardener_1 = { speed = WALK, side = 1, cover = "door_12", day = {
				{ 7, "bed_1", "pick_low" }, { 10, "hall_in", "talk", "basket" }, { 10.7, "bed_1", "pick_low" }, { 12.2, "door_12", "home" }, { 13, "bed_1", "pick_low" }, { 17, "door_12", "home", "basket" },
			} },
			ax_gardener_2 = { speed = 4.2, side = 1, cover = "door_11", day = {
				{ 6.5, "bed_2", "rake_low" }, { 12, "door_11", "home" }, { 13, "bed_2", "rake_low" }, { 17.6, "bed_2", "fold" }, { 18.5, "hall_in", "home" }, { 21.5, "door_11", "home" },
			} },
			-- two pails at a time: the cook's, the tar boiler's, the hall's; the way to the hall leads past the sill
			ax_water = { speed = 4.4, side = 1, cover = "door_1", day = rounds(
				{ from = 6.1, to = 10.1, every = 2, { 0, "well", "draw" }, { 0.5, "pot_water", "stand", "pails" }, { 0.8, "well", "draw" }, { 1.3, "tar_water", "stand", "pails" } },
				{ from = 12.1, { 0, "well", "draw" }, { 0.4, "hall_in", "home", "pails" } },
				{ from = 14, { 0, "well", "draw" }, { 0.4, "pot_water", "stand", "pails" }, { 0.8, "well", "draw" }, { 1.2, "step_front", "stand", "pails" }, { 3.6, "door_1", "home" } }) },
			ax_stacker = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 7, "wood_3", "stack_wood_tall" }, { 8.7, "wood_4", "stack_wood_tall" }, { 10.4, "wood_5", "stack_wood_tall" }, { 12, "hall_in", "home" }, { 13, "wood_1", "stack_wood_tall" }, { 14.6, "wood_2", "stack_wood_tall" }, { 16.1, "wood_6", "stack_wood_tall" }, { 17.6, "hall_in", "home" }, { 21, "door_2", "home" },
			} },
			ax_tinker = { speed = 4.4, side = 1, day = {
				{ 8, "wagon", "mend_pot" }, { 11.8, "wagon", "sit_stool" }, { 12.8, "wagon", "mend_pot" }, { 18.6, "wagon", "sit_stool" }, { 21.5, "wagon_step", "home" },
			} },
			ax_chalk = { speed = 6.4, side = 1, behind = 3, day = {
				{ 8.5, "board", "draw_board" }, { 11, "play_1", "play" }, { 13.4, "board", "stand" }, { 15, "board", "draw_board" }, { 19.5, "wagon_step", "home" },
			} },
			ax_child_1 = { speed = 7, side = 1, cover = "door_5", day = {
				{ 8.5, "play_1", "play" }, { 12, "door_5", "home" }, { 13, "boat", "stand" }, { 13.6, "play_2", "sail_boat", "boat" }, { 15, "play_1", "play" }, { 18, "door_5", "home" },
			} },
			ax_child_2 = { speed = 7, side = 1, behind = 1.6, cover = "door_9", day = {
				{ 8.7, "play_1", "play" }, { 12, "door_9", "home" }, { 13.5, "wool", "stand" }, { 15.1, "play_1", "play" }, { 18.1, "door_9", "home" },
			} },
			ax_priest = { speed = 4.4, side = 1, day = { { 10, "gate_talk", "talk" }, { 11, "bench_2a", "sit_talk" }, { 12, "bench_2a", "drink" }, { 14, "gate_in", "home" } } },
			-- comes out, sits on the hall's sill, looks at whoever passes. Who passes nods, and that is all (LifeShow)
			ax_stranger = { speed = 4, side = 1, day = { { 6.5, "hall_step", "sit_watch" }, { 21, "hall_in", "home" } } },
		},
	},
	-- By day the humans work the vines and the press in front of the wine gate.
	vessina = {
		needs = "vessina.vineyard",
		people = {
			ve_picker_1 = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 6, "vine_1", "pick" }, { 8.6, "press_in", "stand", "grapes" }, { 9.1, "vine_2", "pick" }, { 11.7, "press_in", "stand", "grapes" }, { 12.2, "bench_1", "sit" },
				{ 13.4, "vine_1", "pick" }, { 16.2, "press_in", "stand", "grapes" }, { 17, "bench_1", "sit_talk" }, { 19.4, "door_1", "home" },
			} },
			ve_picker_2 = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 6.4, "vine_3", "pick" }, { 9.6, "press_in", "stand", "grapes" }, { 10.2, "vat", "tread" }, { 12.3, "bench_2", "sit" }, { 13.6, "vat", "tread" },
				{ 16.8, "bench_2", "sit_talk" }, { 19.7, "door_2", "home" },
			} },
			ve_cooper = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 7, "casks", "knock" }, { 12.1, "yard", "talk" }, { 13.5, "casks", "knock" }, { 17.6, "yard", "fold" }, { 19, "door_1", "home" },
			} },
			ve_yard_guard = { speed = 4.4, side = 1, day = {
				{ 5.5, "house_mark", "fold" }, { 10, "yard_gate", "stand" }, { 13, "house_mark", "fold" }, { 15, "gate_steps", "stand" }, { 17, "yard_gate", "fold" }, { 21, "house_mark", "stand" },
			} },
		},
	},
	-- The street behind the gate is a place of its own: players are moved there, so nobody can walk from the yard into it.
	-- The vampires come out for the dusk, as the travellers do, and stay late.
	vessina_city = {
		needs = "vessina.street",
		people = {
			ve_servant = { speed = WALK, side = 1, cover = "gate_door", day = {
				{ 6.2, "palace_door", "sweep" }, { 8.4, "street_stall", "trade" }, { 9.8, "gate_door", "home", "basket" }, { 12, "fountain_draw", "draw" }, { 13, "gate_door", "home", "pail" },
				{ 15.2, "palace_door", "sweep" }, { 17.4, "street_stall", "trade" }, { 18.6, "gate_door", "home", "basket" },
			} },
			ve_seller = { speed = WALK, side = 1, cover = "door_3", day = {
				{ 7.5, "street_keeper", "trade" }, { 12, "street_keeper", "stand" }, { 14.5, "street_keeper", "trade" }, { 21, "door_3", "home" },
			} },
			ve_dusk_1 = { speed = 4.2, side = 1, cover = "palace_door", day = {
				{ 17, "river_rail_1", "stand" }, { 19.6, "fountain_1", "sit_talk" }, { 22.5, "river_rail_1", "talk" }, { 2, "palace_door", "home" },
			} },
			ve_dusk_2 = { speed = 4.2, side = 2, cover = "palace_door", day = {
				{ 17.2, "river_rail_2", "stand" }, { 19.7, "fountain_2", "sit_talk" }, { 22.6, "river_rail_2", "stand" }, { 2.2, "palace_door", "home" },
			} },
		},
	},
	-- The city that survives by being heard: somebody is always at the end of the pier, shouting to the dead.
	sirens_end = {
		needs = "sirens_end.quay",
		people = {
			se_hauler = { speed = WALK, side = 1, cover = "store_door", day = {
				{ 6, "mooring", "haul" }, { 8.6, "crane", "haul" }, { 11.9, "bollard_1", "sit" }, { 13, "mooring", "haul" }, { 15.4, "crane", "haul" },
				{ 18, "table_1", "drink" }, { 22.4, "store_door", "home" },
			} },
			se_fishwife = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 5, "pier_boat", "stand" }, { 6.2, "fish_keeper", "trade", "catch" }, { 9.4, "pier_boat", "stand" }, { 10.2, "fish_keeper", "trade", "catch" },
				{ 13, "fish_keeper", "trade" }, { 17, "nets_2", "mend" }, { 19.8, "door_1", "home" },
			} },
			se_mender = { speed = 4, side = 1, cover = "door_2", day = {
				{ 6.5, "nets_1", "mend" }, { 12, "bollard_2", "sit" }, { 13.2, "nets_1", "mend" }, { 18.2, "table_2", "drink" }, { 21.8, "door_2", "home" },
			} },
			se_shipwright = { speed = WALK, side = 1, cover = "slip_door", day = {
				{ 6.6, "slip_1", "knock" }, { 9.5, "slip_2", "knock" }, { 12.1, "slip_door", "fold" }, { 13.1, "slip_1", "knock" }, { 15.8, "slip_2", "knock" },
				{ 18.4, "table_3", "drink" }, { 22, "slip_door", "home" },
			} },
			-- calls down to somebody on the seabed, morning and evening, and goes home hoarse
			se_caller = { speed = 3.6, side = 1, cover = "door_3", day = {
				{ 7.2, "pier_end", "shout" }, { 9, "pier_seat", "sit" }, { 11, "fish_front", "trade" }, { 12.4, "door_3", "home", "catch" },
				{ 17.4, "pier_end", "shout" }, { 19.2, "pier_seat", "sit" }, { 20.4, "door_3", "home" },
			} },
			se_child_1 = { speed = 7, side = 1, cover = "door_1", day = { { 8.4, "play_1", "play" }, { 12, "door_1", "home" }, { 13.4, "play_1", "play" }, { 18.2, "door_1", "home" } } },
			se_child_2 = { speed = 7, side = 1, behind = 1.6, cover = "door_2", day = { { 8.5, "play_2", "play" }, { 12.1, "door_2", "home" }, { 13.5, "play_2", "play" }, { 18, "door_2", "home" } } },
			-- the catch goes from the boat to the stall on a pole between two, all day, with a rest at noon
			se_bearer_1 = { speed = 3.6, side = 1.4, pair = 6.4, day = rounds(
				{ from = 6.2, to = 11.6, every = 1.1, { 0, "fish_load", "stand", "pole_bare" }, { 0.5, "fish_unload", "stand", "pole" } },
				{ from = 12.2, { 0, "door_1", "home" } },
				{ from = 13.2, to = 17, every = 1.1, { 0, "fish_load", "stand", "pole_bare" }, { 0.5, "fish_unload", "stand", "pole" } },
				{ from = 17.8, { 0, "door_1", "home" } }) },
			se_bearer_2 = { with = "se_bearer_1", pair = 6.4 },
			-- barrels into the cellar. The second stack lies behind the first: the second docker passes only while the first is below.
			se_docker_1 = { speed = 3, side = 1, day = rounds({ from = 7, to = 16.6, every = 1.2, { 0, "barrel_stack_1", "stand" }, { 0.3, "stair_door", "home", "barrel" } }) },
			se_docker_2 = { speed = 3, side = 1, day = rounds({ from = 6.7, to = 16.3, every = 1.2, { 0, "barrel_stack_2", "stand" }, { 0.9, "stair_door", "home", "barrel" } }) },
			sirens_end_dog = { with = "se_hauler", behind = 5, side = 2.5, gait = true },
		},
	},
	-- One poor family in a bay below the golden road: the tide decides when they pull, and then everybody pulls.
	fishing_bay = {
		needs = "fishing_bay.beach",
		haul = { people = { "bay_woman", "bay_fisher", "bay_youth", "bay_orc" }, hours = { { 7.4, 8.8, 13.5 }, { 15.9, 17.2, 20.5 } },
			x = 380.2, y = 1.3, z = -2619.3, yaw = 41.5, slope = 0.085, out = 26, coil = 18.1, post = 20.6, beat = 0.3, knot = 1.9,
			leaps = { { 0.5, 0.95, -3.3 }, { -0.7, 0.8, -4.3 }, { 0.2, 1.05, -3.9 }, { 1, 0.6, -4.4 } } },
		people = {
			bay_woman = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 5.6, "boat_1_bow", "stand" }, { 7, "haul_1", "haul_net" }, { 9, "rack_1", "pick", "catch" }, { 12, "door_1", "home" }, { 13.4, "rack_2", "pick" },
				{ 15.5, "haul_1", "haul_net" }, { 17.4, "rack_1", "pick", "catch" }, { 19, "fire_2", "sit_talk" }, { 21.6, "door_1", "home" },
			} },
			bay_fisher = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 5.4, "jetty_end", "stand" }, { 7, "haul_2", "haul_net_left" }, { 9.1, "boat_2_side", "knock" }, { 12.1, "door_2", "home" }, { 13.2, "nets_ribs", "pick" },
				{ 15.4, "haul_2", "haul_net_left" }, { 17.5, "jetty_middle", "stand" }, { 19.1, "fire_3", "sit_stool" }, { 22, "door_2", "home" },
			} },
			bay_youth = { speed = 5.4, side = 1, cover = "door_1", day = {
				{ 6.4, "shore_look", "stand" }, { 7, "haul_3", "haul_net" }, { 9.2, "rack_3", "pick" }, { 11.8, "door_1", "home" }, { 13, "shore_look", "stand" },
				{ 15.5, "haul_3", "haul_net" }, { 17.4, "path_view", "sit_ground" }, { 20.6, "door_1", "home" },
			} },
			bay_orc = { speed = WALK, side = 1, cover = "door_3", day = {
				{ 6, "boat_tarring", "knock" }, { 7, "haul_4", "haul_net_left" }, { 9.1, "boat_tarring", "knock" }, { 12.2, "door_3", "home" }, { 13.4, "boat_2_side", "knock" },
				{ 15.4, "haul_4", "haul_net_left" }, { 17.6, "boat_1_bow", "fold" }, { 20, "door_3", "home" },
			} },
			bay_mender = { speed = 4, side = 1, cover = "door_2", day = {
				{ 7.2, "net_mender", "mend_stool" }, { 12, "door_2", "home" }, { 13.4, "net_mender", "mend_stool" }, { 18, "nets_ribs", "pick" }, { 19.4, "door_2", "home" },
			} },
			-- worked the boats once: down to the water in the morning, by the fire until the last of them is in
			bay_elder = { speed = 3, side = 1, cover = "door_3", day = {
				{ 8.4, "fire_1", "sit_stool" }, { 11.6, "door_3", "home" }, { 16.4, "fire_1", "sit_talk_stool" }, { 21.8, "door_3", "home" },
			} },
			bay_child_1 = { speed = 6, side = 1, cover = "door_1", day = { { 8.6, "crab_1", "crab" }, { 11.7, "door_1", "home" }, { 13.6, "crab_1", "crab" }, { 18.4, "door_1", "home" } } },
			bay_child_2 = { speed = 6, side = 1, cover = "door_3", day = { { 8.7, "crab_2", "crab" }, { 11.9, "door_3", "home" }, { 13.7, "crab_2", "crab" }, { 18.2, "door_3", "home" } } },
		},
	},
	-- The coin road from Auramvale's western gate to the Arena. At sunrise every shutter in the street goes up at once (LifeFx.shutters); whoever
	-- trades here works for the Guild and wears its band.
	auramvale = {
		needs = "auramvale.coin_road",
		people = {
			-- the first batch goes round while it is warm: to the board, where they have stood since before it was light, then to the bazaar
			au_baker = { speed = 3.6, side = 1.4, cover = "door_baker", day = {
				{ 6.2, "board_3", "offer", "tray" }, { 8.4, "door_baker", "home", "tray" }, { 9.6, "bazaar_in", "offer", "tray" }, { 12, "door_baker", "home", "tray" },
				{ 14, "fountain", "offer", "tray" }, { 17, "door_baker", "home", "tray" },
			} },
			-- her shutter is the one that sticks: she pushes it up herself, and down again at night (LoreUiConfig.Life.KeeperHours follows these hours)
			au_mapmaker = { speed = WALK, side = 1, cover = "door_mapmaker", day = {
				{ 6, "shutter", "shutter_up" }, { 6.5, "door_mapmaker", "read" }, { 11.6, "shop_bookseller", "trade" }, { 13, "door_mapmaker", "read" },
				{ 16.4, "road_mid", "stand" }, { 17.4, "door_mapmaker", "fold" }, { 19.4, "shutter_evening", "shutter_down" }, { 20.1, "door_mapmaker", "home" },
			} },
			au_sweeper = { speed = 4, side = 1.4, cover = "door_cloth_south", day = {
				{ 5.4, "sweep", "sweep_street" }, { 9, "bench_1", "sit" }, { 10, "sweep", "sweep_street" }, { 12.2, "door_cloth_south", "home" },
				{ 15.5, "bench_2", "sit" }, { 17.3, "sweep", "sweep_street" }, { 20, "door_cloth_south", "home" },
			} },
			-- casks from the cart to the house across the road, until the cart is empty
			au_cask_1 = { speed = 3, side = 0, pair = 6.1, day = rounds(
				{ from = 6.3, to = 11.3, every = 1, { 0, "cask_from", "stand", "cask_bare" }, { 0.5, "cask_to", "stand", "cask" } },
				{ from = 12.2, { 0, "door_jars_south", "home" } },
				{ from = 13.4, to = 16.4, every = 1, { 0, "cask_from", "stand", "cask_bare" }, { 0.5, "cask_to", "stand", "cask" } },
				{ from = 17.4, { 0, "door_jars_south", "home" } }) },
			au_cask_2 = { with = "au_cask_1", pair = 6.1 },
			-- in front of the painted board: the bouts are at noon and after dark
			au_bookmaker = { speed = 3.8, side = 1, cover = "door_bets", day = {
				{ 5.6, "board_2", "odds" }, { 12.3, "door_bets", "home" }, { 13.6, "board_2", "odds" }, { 21.5, "door_bets", "home" },
			} },
			-- gone before the first shutter moves
			au_trader = { speed = 3.8, side = 1, cover = "bazaar_back", day = {
				{ 21.8, "alley", "trade", "roll" }, { 5.2, "bazaar_back", "home", "roll" },
			} },
			au_watch_1 = { speed = 4.2, side = 1.4, day = {
				{ 5, "road_west", "guard", "staff" }, { 8, "road_mid", "guard", "staff" }, { 10.5, "fountain", "guard", "staff" }, { 13.5, "road_west", "guard", "staff" },
				{ 17.8, "road_mid", "guard", "staff" }, { 23, "bazaar_in", "guard", "staff" },
			} },
			au_watch_2 = { speed = 4.2, side = 1.4, day = {
				{ 5.6, "board_1", "guard", "staff" }, { 9.5, "road_arena", "guard", "staff" }, { 12.6, "board_1", "guard", "staff" }, { 16, "bazaar_in", "guard", "staff" },
				{ 19, "road_arena", "guard", "staff" },
			} },
		},
	},
	-- The logging camp on the river west of Astorre: the trunks go down the river to Auramvale. They work in any weather.
	timber_river = {
		needs = "timber_river.camp",
		work = { trunk = { by = "ti_roller", act = "roll_log", model = "timber.log" }, peel = { by = "ti_barker", act = "peel_bark", model = "timber.peel_log" },
			raft = { by = "ti_raftsman", act = "pole_raft", model = "timber.raft" }, mark = { by = "ti_forewoman", act = "stamp_log" },
			saw = { by = "ti_sawyer_1", act = "saw_near" }, steam = { by = "ti_cook", act = "stir_pot", at = "cook_fire" } },
		people = {
			-- the second one is there first: nobody pulls a two-handed saw alone
			ti_sawyer_1 = { speed = WALK, side = 1, day = {
				{ 6.6, "saw_1", "saw_near" }, { 11.6, "bench_1", "drink" }, { 13.2, "saw_1", "saw_near" }, { 17.6, "bench_1", "sit_talk" }, { 21, "door_1", "home" },
			} },
			ti_sawyer_2 = { speed = WALK, side = 1, day = {
				{ 6.2, "saw_2", "saw_far" }, { 11.7, "bench_2", "drink" }, { 12.9, "saw_2", "saw_far" }, { 17.7, "bench_2", "drink" }, { 21.2, "door_1", "home" },
			} },
			ti_barker = { speed = 4.2, side = 1, day = {
				{ 6.4, "peel", "peel_bark" }, { 11.8, "bench_3", "drink" }, { 12.8, "peel", "peel_bark" }, { 18, "door_2", "home" },
			} },
			ti_roller = { speed = WALK, side = 1, day = {
				{ 6.7, "roll_from", "roll_log" }, { 13.5, "bench_1", "drink" }, { 14.4, "roll_from", "roll_log" }, { 18, "bench_3", "drink" }, { 21.4, "door_2", "home" },
			} },
			-- twice down the river and back, and twice again after noon
			ti_raftsman = { speed = WALK, side = 1, day = {
				{ 6.5, "landing_plank", "pole_raft" }, { 11.5, "look", "fold" }, { 13.1, "bench_2", "drink" }, { 14, "landing_plank", "pole_raft" }, { 19, "look", "sit_ground" }, { 21, "door_2", "home" },
			} },
			-- the first one up, and the pot is on again before the others are hungry
			ti_cook = { speed = 4, side = 1, day = {
				{ 5.4, "cook_fire", "stir_pot" }, { 14.9, "bench_1", "sit" }, { 15.8, "cook_fire", "stir_pot" }, { 20.4, "door_1", "home" },
			} },
			-- from one row of ends to the next with the hammer, and a look at everybody in between
			ti_forewoman = { speed = WALK, side = 1, day = {
				{ 6.8, "mark", "stamp_log" }, { 7.4, "mark_4", "stamp_log" }, { 8.2, "mark_2", "stamp_log" }, { 9.1, "camp_way", "fold" }, { 10.1, "mark_4", "stamp_log" },
				{ 10.9, "landing", "fold" }, { 12.6, "mark_3", "stamp_log" }, { 13.2, "bench_3", "drink" }, { 14, "mark_3", "stamp_log" }, { 15.4, "look", "fold" },
				{ 16.6, "mark", "stamp_log" }, { 17.6, "landing", "fold" }, { 19.4, "door_1", "home" },
			} },
		},
	},
	-- The wood where the old war ended. Every morning one woman walks over from Brewham with flowers for the statue, as her grandmother did: a new
	-- ribbon for the spear at the road's end, then half an hour's way under the trees, and home to her own door before the shadows are long.
	war_wood = {
		needs = "brewham.war_wood",
		people = {
			ow_flowers = { speed = WALK, side = 0.8, day = {
				{ 6.3, "spear", "tie_ribbon", "flowers" }, { 7.1, "statue", "lay_flowers", "flowers" }, { 12.2, "door_5", "home", "flowers_bare" },
			} },
		},
	},
	-- The south square of Astorre, in the walkable city: who serves somebody is there before them and stays longer, or the other way round where
	-- the work needs the customer (nobody fits armour to the air).
	astorre = {
		needs = "astorre.square",
		work = { stay = { by = "as_warden", act = "turn_glass", at = "warden_post" } },
		people = {
			as_weigher = { speed = 4.2, side = 1, cover = "door_2", day = {
				{ 7.2, "scales_weigher", "weigh_iron" }, { 11.8, "table_1", "drink" }, { 13, "scales_weigher", "weigh_iron" }, { 17.4, "table_2", "sit_talk" }, { 20.8, "door_2", "home" },
			} },
			as_aesir = { speed = WALK, side = 1, cover = "door_4", day = {
				{ 7.8, "aesir_fit", "be_fitted" }, { 11.6, "trophies", "fold" }, { 13, "aesir_fit", "be_fitted" }, { 16.4, "table_5", "drink" }, { 21, "door_4", "home" },
			} },
			as_fitter = { speed = 4, side = 1, cover = "door_5", day = {
				{ 6.6, "anvil", "hammer" }, { 8.6, "fitter", "fit_shoulder" }, { 11, "table_3", "drink" }, { 13.8, "fitter", "fit_shoulder" }, { 15.8, "anvil", "hammer" },
				{ 17.8, "table_3", "sit_talk" }, { 21.2, "door_5", "home" },
			} },
			as_clothseller = { speed = WALK, side = 1, cover = "door_10", day = {
				{ 7, "keeper_cloth", "trade" }, { 9, "cloth_show", "show_cloth" }, { 11.9, "keeper_cloth", "stand" }, { 13, "cloth_show", "show_cloth" }, { 16.6, "keeper_cloth", "trade" },
				{ 19, "table_6", "sit_talk" }, { 21.4, "door_10", "home" },
			} },
			as_buyer = { speed = WALK, side = 1, cover = "door_7", day = {
				{ 8.2, "stall_bread", "trade" }, { 9.8, "cloth_buyer", "feel_cloth" }, { 11.3, "stall_fruit", "trade" }, { 12.3, "table_7", "drink" }, { 13.8, "cloth_buyer", "feel_cloth" },
				{ 15.8, "stall_cheese", "trade" }, { 17, "door_7", "home" },
			} },
			as_liftman = { speed = 4.2, side = 1, cover = "door_4", day = {
				{ 5.3, "lift_desk", "sell_lift" }, { 12, "table_4", "sit" }, { 13.2, "lift_desk", "sell_lift" }, { 19.2, "table_4", "drink" }, { 22, "door_4", "home" },
			} },
			-- up the golden street with brush and pail while it is quiet; the coins stay where they are
			as_washer = { speed = 4, side = 1, cover = "door_9", day = {
				{ 5.2, "wash_1", "wash_gold", "pail" }, { 7.6, "wash_2", "wash_gold", "pail" }, { 9.6, "wash_3", "wash_gold", "pail" }, { 11.6, "door_9", "home", "pail" },
				{ 14.4, "wash_2", "wash_gold", "pail" }, { 16.4, "wash_1", "wash_gold", "pail" }, { 18, "table_8", "drink", "pail" }, { 20.6, "door_9", "home", "pail" },
			} },
			-- the hours for the whole square, and a look at the road in between
			as_bellringer = { speed = 3.8, side = 1, day = {
				{ 5.3, "bell_porch", "ring_bell" }, { 9, "bell_porch", "ring_bell" }, { 12, "bell_porch", "ring_bell" }, { 13, "lane_street", "stand" }, { 14.8, "bell_porch", "ring_bell" },
				{ 18, "bell_porch", "ring_bell" }, { 21, "bell_porch", "ring_bell" }, { 21.8, "door_4", "home" },
			} },
			as_warden = { speed = 3.8, side = 1, day = {
				{ 6.4, "warden_post", "turn_glass", "ward_staff" }, { 8, "trophies", "guard_square", "ward_staff" }, { 9.4, "warden_post", "turn_glass", "ward_staff" },
				{ 11, "fire", "guard_square", "ward_staff" }, { 12.4, "warden_post", "turn_glass", "ward_staff" }, { 14, "lane_square", "guard_square", "ward_staff" },
				{ 15.4, "warden_post", "turn_glass", "ward_staff" }, { 17, "fire", "guard_square", "ward_staff" }, { 18.4, "warden_post", "turn_glass", "ward_staff" }, { 21.4, "door_8", "home", "ward_staff" },
			} },
			-- who passes through: stalls with somebody behind them, and errands that cross the square instead of ending at its edge
			as_baker = { speed = 4.2, side = 1, cover = "door_10", day = { -- the round loaf the buyer comes for at eight
				{ 5.2, "keeper_bread", "trade", "tray" }, { 10.6, "trophies", "offer", "tray" }, { 11.2, "keeper_bread", "trade", "tray" }, { 16.2, "door_10", "home", "tray" },
			} },
			as_market = { speed = 4.2, side = 1, cover = "door_7", day = {
				{ 6.2, "keeper_fruit", "trade", "basket" }, { 12, "tree_seat_1", "stand" }, { 13, "keeper_fruit", "trade" }, { 17.8, "door_7", "home", "basket" },
			} },
			as_porter = { speed = 4.4, side = 1, cover = "door_4", day = { -- barrels from the wagon to the inn's tables, back with empty hands
				{ 6.6, "carry_from", "fold" }, { 7.8, "fire", "fold", "barrel" }, { 8.8, "carry_from", "fold" }, { 10, "carry_to", "fold", "barrel" }, { 11.6, "table_8", "drink" },
				{ 13.2, "carry_from", "fold" }, { 14.4, "fire", "fold", "barrel" }, { 15.4, "carry_from", "fold" }, { 16.4, "carry_to", "fold", "barrel" }, { 18.6, "table_7", "sit_talk" },
				{ 21.6, "door_4", "home" },
			} },
			as_apprentice = { speed = 4.6, side = 1, cover = "door_5", day = { -- the fitter's: water for the forge, a word at the tool stall, lunch across from her
				{ 6.9, "trough", "stand", "pail" }, { 7.6, "aesir", "fold", "pail" }, { 9, "stall_tools", "trade" }, { 10.2, "iron", "fold" }, { 11.4, "table_1", "sit" },
				{ 11.75, "trough", "stand", "pail" }, { 12.6, "aesir", "fold", "pail" }, { 14.8, "stall_lamps", "trade" }, { 16.8, "stall_bread", "trade" }, { 18, "table_4", "sit_talk" }, { 19, "door_5", "home" },
			} },
			as_terrace = { speed = 4, side = 1, cover = "door_1", day = { -- down from the terraces with the basket
				{ 8.6, "stall_fruit", "trade", "basket" }, { 9.8, "stall_cheese", "trade", "basket" }, { 11, "scales_owner", "fold", "basket" }, { 12.4, "door_1", "home", "basket" },
				{ 15, "stall_tools", "trade" }, { 16.2, "table_2", "drink" }, { 17.3, "door_1", "home" },
			} },
			as_neighbour = { speed = 3.8, side = 1, cover = "door_3", day = {
				{ 7.4, "stall_cheese", "trade", "basket" }, { 8.6, "tree_seat_1", "stand", "basket" }, { 10.2, "stall_bread", "trade", "basket" }, { 11.4, "door_3", "home", "basket" },
				{ 14.2, "stall_fruit", "trade", "basket" }, { 15.4, "lane_street", "stand", "basket" }, { 17, "door_3", "home", "basket" },
			} },
			as_student = { speed = 4.6, side = 1, cover = "door_6", day = {
				{ 7.8, "stall_lamps", "read" }, { 10.6, "tree_seat_1", "read" }, { 11.7, "stall_cheese", "trade" }, { 12.6, "table_6", "sit" }, { 14.2, "tree_seat_1", "read" }, { 16.6, "trophies", "read" },
				{ 18.4, "stall_lamps", "read" }, { 20.4, "door_6", "home" },
			} },
		},
	},
	-- The golden road between the cities. It takes a walker about four hours of the game's day from Astorre to Auramvale.
	-- They come out of one gate in the morning and are gone behind the other by dusk; the next day they walk back.
	-- Harvesters and shepherd live at Orchard Watchfort, five minutes along the hedges.
	fields = {
		needs = "golden_road.fields",
		people = {
			fi_shepherd = { speed = WALK, side = 1, day = { { 6.05, "shepherd", "lean_crook" }, { 18.6, "door", "home" } } },
			fi_binder = { speed = WALK, side = 1, day = { { 6.2, "harvest_binder", "bind_sheaf" }, { 12, "harvest_binder", "fold" }, { 13, "harvest_binder", "bind_sheaf" }, { 17.6, "door", "home" } } },
			fi_loader = { speed = WALK, side = 1, day = { { 6.3, "harvest_loader", "load_sheaf" }, { 12, "harvest_loader", "fold" }, { 13.2, "harvest_loader", "load_sheaf" }, { 17.7, "door", "home" } } },
		},
	},
	-- A burning mound is never alone: the watcher has the night, the raker the middle of the day while the watcher sleeps in the tent.
	working_wood = {
		needs = "golden_road.working_wood",
		people = {
			ww_watcher = { speed = WALK, side = 1, day = {
				{ 8, "burner_watch", "lay_turf" }, { 9.5, "tent", "home" }, { 14.5, "burner_watch", "lay_turf" }, { 17, "burner_watch", "fold" },
				{ 22, "burner_watch", "lay_turf" }, { 23, "burner_watch", "fold" }, { 27, "burner_watch", "lay_turf" }, { 28, "burner_watch", "fold" },
			} },
			ww_raker = { speed = WALK, side = 1, day = { { 7, "burner_rake", "rake_coal" }, { 12, "burner_rake", "fold" }, { 13.3, "burner_rake", "rake_coal" }, { 17.5, "tent", "home" } } },
			ww_stacker = { speed = WALK, side = 1, day = { { 6.1, "burner_stack", "stack_wood" }, { 11.5, "burner_stack", "fold" }, { 13, "burner_stack", "stack_wood" }, { 18, "tent", "home" } } },
			ww_beekeeper = { speed = WALK, side = 1, day = {
				{ 7.5, "beekeeper", "tend_hives" }, { 11.5, "hive_house", "home" }, { 14, "beekeeper", "tend_hives" }, { 17.5, "hive_house", "home" },
			} },
		},
	},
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
	orrin = SCHOLAR,
	ve_guard = GUARD, ve_servant = SWEEPER,
	lu_guard = GUARD, lu_guard_2 = { { 0, "fold" }, { 6, "stand" }, { 10, "fold" }, { 13, "stand" }, { 18, "fold" } }, lu_cleric = PRIEST, pell = PRIEST,
	hesper = SCHOLAR,
	-- Woods and fields: the old woman has no lane, the others have a day plan above and do this only until it runs. She is there at every hour, and a burning mound is watched day and night.
	wo_warner = { { 0, "warn_off" } },
	fi_shepherd = { { 0, "stand" }, { 5.5, "lean_crook" }, { 20.5, "stand" } },
	fi_binder = { { 0, "stand" }, { 6, "bind_sheaf" }, { 12, "fold" }, { 13, "bind_sheaf" }, { 18.5, "stand" } },
	fi_loader = { { 0, "stand" }, { 6.4, "load_sheaf" }, { 12, "fold" }, { 13.2, "load_sheaf" }, { 19, "stand" } },
	ww_stacker = { { 0, "stand" }, { 6, "stack_wood" }, { 11.5, "fold" }, { 13, "stack_wood" }, { 18, "stand" } },
	ww_watcher = { { 0, "fold" }, { 3, "lay_turf" }, { 4, "fold" }, { 8, "lay_turf" }, { 12, "fold" }, { 14, "lay_turf" }, { 17, "fold" }, { 22, "lay_turf" }, { 23, "fold" } },
	ww_raker = { { 0, "stand" }, { 7, "rake_coal" }, { 12, "fold" }, { 13.3, "rake_coal" }, { 17.5, "stand" } },
	ww_beekeeper = { { 0, "stand" }, { 7.5, "tend_hives" }, { 11.5, "stand" }, { 14, "tend_hives" }, { 17.5, "stand" } },
}

return { towns = towns, standing = standing, walk = WALK }
