-- Offline playthrough of The sealed keep through LoreCore, the way the server drives it.
local LoreRegistry = require(ROOT:WaitForChild("LoreRegistry"))
local Core = require(ROOT:WaitForChild("LoreCore"))
local reg = LoreRegistry.get(require(ROOT:WaitForChild("LoreItems")))
local RACE = "Dwarf"
local st = Core.newState()
local fails = 0
local function check(ok, what)
	if not ok then fails += 1; print("FAIL", what) end
end
local played, docs, gifts = {}, {}, {}
local function drain(out)
	for _, o in ipairs(out) do
		if o.kind == "doc" then table.insert(docs, o.doc)
		elseif o.kind == "give" then table.insert(gifts, o.item)
		elseif o.kind == "play" then table.insert(played, o) end
	end
end
-- runs a talk from (quest, node), picking replies whose text contains the next pick
local function run(quest, node, picks)
	local i = 1
	while node do
		local out = {}
		local view = Core.enter(reg, st, RACE, quest, node, out)
		check(view ~= nil, "node " .. tostring(node))
		if not view then return end
		local pick = 0
		if #view.replies > 0 then
			local want = picks[i]; i += 1
			for k, r in ipairs(view.replies) do
				if want and string.find(r.text, want, 1, true) then pick = k end
			end
			check(pick > 0, ("no reply %q at %s"):format(tostring(want), node))
			if pick == 0 then return end
		end
		node = Core.choose(reg, st, RACE, quest, node, view, pick, out)
		Core.runRules(reg, st, RACE, out)
		drain(out)
	end
end
local function talk(spawnId, picks)
	local q, n = Core.greetingFor(reg, st, RACE, spawnId)
	check(n ~= nil, "greeting for " .. spawnId)
	if n then run(q, n, picks or {}) end
end
local function playQueued()
	while #played > 0 do
		local p = table.remove(played, 1)
		run(p.quest, p.node, {})
	end
end
local function stage(q) return st.q[q] and st.q[q].s end
local function event(effects, quest)
	local out = {}
	Core.applyEffects(reg, st, effects, quest, RACE, out)
	Core.runRules(reg, st, RACE, out)
	drain(out)
end
local function object(id, picks)
	local o = reg.objects[id]
	if o.node then run(o.quest, o.node, picks or {}) end
	if o.effects then event(o.effects, o.quest) end
	if o.once then st.f["used_" .. id] = true end
end
local function scene(id)
	for _, s in ipairs(reg.scenes) do
		if s.id == id then
			st.f["scene_" .. id] = true
			run(s.quest, s.node, {})
		end
	end
end
local function foe(id)
	local f = reg.foes[id]
	local ctx = Core.context(reg, st, RACE)
	check(require(ROOT:WaitForChild("LoreConditions")).eval(f.when, ctx), "foe " .. id .. " eligible")
	event(f.onDefeat, f.quest)
	if f.play then run(f.quest, f.play, {}) end
end

reg.marked["hearthholm.crypt_door"] = true -- the new village stands; the old one is tested at the end
local out = {}
Core.begin(reg, st, out); drain(out); played = {}
run("sealed_keep", "carriage_wake", { "Take the ring" })
check(stage("sealed_keep") == "notice", "after the Carriage: notice, got " .. tostring(stage("sealed_keep")))
object("joes_notice")
check(stage("sealed_keep") == "first_cup", "notice read")
check(docs[1] == "joes_notice", "notice document opened")
talk("joe", { "I read your notice", "I'll go in with you" })
check(stage("sealed_keep") == "prepare", "prepare, got " .. tostring(stage("sealed_keep")))
talk("smith", { "Can the keep doors be opened?" })
talk("shrinekeeper", { "I'm ready" })
print("after smith+shrine:", stage("sealed_keep"), st.f.saw_smith, st.f.saw_shrinekeeper)
check(stage("sealed_keep") == "hold_green", "hold the green")
foe("green_fallen")
scene("mansion_enter")
check(stage("sealed_keep") == "mansion", "mansion")
check(not st.f.found_crypt_key and table.find(gifts, "CryptGrateKey") == nil, "the smith gives no key")
object("crypt_door", { "Leave it for now" })
check(stage("sealed_keep") == "mansion", "the grate stays shut without the key")
object("lords_desk", { "Take the key" })
object("lords_desk", { "Read the papers" })
object("crypt_door", { "Unlock the grate" })
print("grave house:", stage("sealed_keep"))
check(stage("sealed_keep") == "crypt", "crypt, got " .. tostring(stage("sealed_keep")))
do
	local keys = 0
	for _, id in ipairs(gifts) do keys += id == "CryptGrateKey" and 1 or 0 end
	check(keys == 1, "one grate key, from the lord's desk")
end
scene("crypt_enter")
foe("lord_guardian")
check(stage("sealed_keep") == "household", "household, got " .. tostring(stage("sealed_keep")))
object("survivor_1"); object("survivor_2"); object("survivor_3")
check(stage("sealed_keep") == "throne_room", "throne room, got " .. tostring(stage("sealed_keep")))
local hidden = Core.hidden(reg, st, RACE)
check(table.find(hidden, "lady") == nil, "lady visible in the throne room")
check(table.find(hidden, "survivor_1") ~= nil, "survivor gone after leading out")
talk("lady", { "Draw your blade" })
foe("lady_isolde")
check(table.find(Core.hidden(reg, st, RACE), "lady") ~= nil, "lady hidden after the fight")
local before = Core.points(reg, st, "hearthholm", RACE)
talk("joe", { "carry word" })
check(stage("sealed_keep") == "aftermath", "aftermath")
check(st.q.sealed_keep.d == true, "sealed keep done")
check(stage("road_remembers") == "offering", "long road south starts arc 2, got " .. tostring(stage("road_remembers")))
print("hearthholm standing", before, "->", Core.points(reg, st, "hearthholm", RACE), "tier", Core.tier(reg, st, "hearthholm", RACE))
check(Core.tier(reg, st, "hearthholm", RACE) >= 4, "hearthholm tier rises")
-- swearing
local ok, msg = Core.swear(reg, st, "hearthholm", RACE, 1000, {})
print("swear:", ok, msg)
check(ok, "swear to hearthholm")
local ok2 = Core.swear(reg, st, "brewham", RACE, 2000, {})
check(not ok2, "second oath in a bloc refused (tier or cooldown)")
-- save round trip
local packed = Core.pack(st)
local st2 = Core.normalize(reg, packed)
check(st2.q.sealed_keep.s == "aftermath" and st2.f.lady_defeated and st2.sw.orchard.f == "hearthholm", "save round trip")
local j = Core.journal(reg, st, RACE)
print("journal quests", #j.quests, "standing rows", #j.standing)
-- Tiefling gets the Inquisition at a lower start
print("inquisition start tier, tiefling:", Core.tier(reg, Core.newState(), "inquisition", "Tiefling"), "human:", Core.tier(reg, Core.newState(), "inquisition", "Human"))
-- The seam not mined (Astorre): both endings
for _, ending in ipairs({ "Leave it", "Dig" }) do
	st = Core.newState()
	talk("tolliver", { "look at it" })
	check(stage("seam_not_mined") == "survey", "seam quest started")
	object("astorre_seam")
	check(stage("seam_not_mined") == "smith", "seam surveyed")
	scene("astorre_deep_song")
	talk("gunnhild", { "seam past", "doors" })
	check(st.f.asked_about_doors and stage("seam_not_mined") == "library", "silence at the doors")
	talk("orrin", { "agreement give" })
	check(stage("seam_not_mined") == "choice", "terms heard")
	talk("tolliver", { ending })
	check(st.q.seam_not_mined.d and stage("seam_not_mined") == "after", "seam quest done (" .. ending .. ")")
end
-- The fog parts (Kairos): both branches of the courier choice reach the court and complete
for _, branch in ipairs({ "Nothing", "Your face" }) do
	st = Core.newState()
	st.q.eleventh_day = { s = "after", d = true }
	local ctx = Core.context(reg, st, RACE)
	check(require(ROOT:WaitForChild("LoreConditions")).eval(reg.objects.kairos_berth.when, ctx), "berth shown after the long road")
	object("kairos_berth", { "obol" })
	check(stage("fog_parts") == "fog", "paid the ferryman")
	scene("kairos_fog")
	talk("hesper", { "Tell me", "keep them" })
	check(stage("fog_parts") == "nightfall", "manners heard")
	talk("corvin", { "Not tonight" })
	check(st.f.second_life_postponed and stage("fog_parts") == "outsider", "contract postponed")
	talk("ysolde", { "carry it" })
	talk("nim", { branch })
	check(stage("fog_parts") == "dead_file", "courier choice " .. branch)
	if branch == "Nothing" then
		talk("soulful", { "How do" })
		talk("sorter", { "pages that go quiet" })
	else
		talk("sorter", { "Houndmaster's report" })
	end
	check(st.f.knows_dead_file and stage("fog_parts") == "court", "dead file found")
	talk("luprecal", { "dead files" })
	check(stage("fog_parts") == "after" and st.q.fog_parts.d, "fog parts complete (" .. branch .. ")")
end
-- feuds: faction PvP missions between sworn rivals
local Feuds = require(ROOT:WaitForChild("LoreFeuds"))
local a, b = Core.newState(), Core.newState()
check(#Feuds.offered(reg, a) == 0, "no feuds offered unsworn")
check(not Feuds.take(reg, a, "feud_broken_contracts", 100), "unsworn cannot take a feud")
Core.addRep(reg, a, "guild", 5000, "Human", {})
Core.addRep(reg, b, "mafia", 5000, "Human", {})
check(Core.swear(reg, a, "guild", "Human", 100, {}), "a swears to the Guild")
check(Feuds.take(reg, a, "feud_broken_contracts", 100), "a takes the Guild feud")
check(not Feuds.counts(reg, a, {}), "an unsworn victim never counts")
check(not Feuds.counts(reg, a, { guild = true }), "a fellow Guild sworn does not count")
check(Feuds.counts(reg, a, { mafia = true }), "a Mafia sworn counts")
local fo = {}
local goldBefore = 0
for i = 1, 3 do
	local done = Feuds.mark(reg, a, 200 + i, "Human", fo)
	check(done == (i == 3), "mark " .. i .. " done=" .. tostring(i == 3))
end
for _, o in ipairs(fo) do if o.kind == "gold" then goldBefore += o.amount end end
check(goldBefore == reg.config.Feud.Rewards.feud_auramvale.gold, "feud reward gold")
check(a.pm.id == nil and a.pm.c > 203, "cooldown after the feud")
check(not Feuds.take(reg, a, "feud_broken_contracts", 210), "cooldown refuses a new feud")
check(Feuds.take(reg, a, "feud_broken_contracts", 210 + reg.config.Feud.CooldownMinutes * 60), "feud again after cooldown")
Feuds.mark(reg, a, 9999, "Human", {})
local a2 = Core.normalize(reg, Core.pack(a))
check(a2.pm.id == "feud_broken_contracts" and a2.pm.n == 1, "feud survives the save round trip")
check(#Feuds.journal(reg, a2, 10000) >= 1, "journal lists the feud")
check(Feuds.drop(reg, a2, 10000), "drop a feud")
-- Barks: the server only hands out lines whose story conditions hold
do
	local function has(places, place, text)
		for _, b in ipairs(places[place]) do if string.find(b.text, text, 1, true) then return true end end
		return false
	end
	local fresh = Core.normalize(reg, nil)
	local before, key1 = Core.barks(reg, fresh, "Human")
	check(has(before, "hearthholm", "Warm your hands"), "plain bark sent")
	check(has(before, "hearthholm", "in the keep"), "bark before a stage sent")
	check(not has(before, "hearthholm", "You brought my boy out"), "later bark held back")
	check(not has(before, "sedgecombe", "She cried"), "quest-end bark held back")
	Core.setFlag(reg, fresh, "brewham_friend")
	local after, key2 = Core.barks(reg, fresh, "Human")
	check(key1 ~= key2 and has(after, "brewham", "Evening, neighbour"), "flag adds a bark and changes the key")
	for _, list in pairs(after) do for _, b in ipairs(list) do for k in pairs(b) do
		check(k == "text" or k == "time" or k == "weather" or k == "by" or k == "never", "bark payload carries only text, time, weather, who: " .. k)
	end end end
end
-- His true name goes unsaid inside Sangrata: no text a player reads there may use it
do
	local q = reg.quests.host_drinks_last
	local seen = {}
	for _, n in ipairs(q.npcs) do table.insert(seen, n.name) table.insert(seen, n.role) end
	for _, s in ipairs(q.stages) do table.insert(seen, s.title) table.insert(seen, s.objective) end
	for _, n in pairs(q.dialogue) do
		table.insert(seen, n.text)
		for _, v in ipairs(n.variants or {}) do table.insert(seen, v.text) end
		for _, r in ipairs(n.replies or {}) do table.insert(seen, r.text) end
	end
	for _, d in pairs(q.documents) do table.insert(seen, d.head) for _, b in ipairs(d.body) do table.insert(seen, b) end table.insert(seen, d.foot or "") end
	for _, b in ipairs(reg.barks.vessina) do table.insert(seen, b.text) end
	for _, t in ipairs(seen) do check(not string.find(t, "Sanguinius", 1, true), "true name shown in Vessina: " .. t) end
	check(reg.spawns.sanguinius.name == "The Patriarch of House Sangiovessa" and reg.spawns.champion.name == "Brannagh the Wall"
		and reg.spawns.cassio.name == "Cassio of Aglionero", "name tags")
end
-- The mindflayer hints at its lost host and never names her
do
	local q = reg.quests.quiet_village
	check(q.dialogue.flayer_long.replies[1].go == "flayer_before", "the hint can be asked for")
	for id, n in pairs(q.dialogue) do
		check(not string.find(n.text, "Amaria", 1, true) and not string.find(string.lower(n.text), "void", 1, true), "secret named in " .. id)
	end
end
-- While the map has no rooms the first quest is played outside, from the green to Joe, and sends nobody indoors
do
	local ROOMS = "hearthholm.crypt_door"
	reg.marked[ROOMS] = nil
	local Conditions = require(ROOT:WaitForChild("LoreConditions"))
	local indoors = { lords_desk = true, crypt_door = true, survivor_1 = true, survivor_2 = true, survivor_3 = true, lady = true }
	local s3 = Core.normalize(reg, nil)
	local function ctx() return Core.context(reg, s3, "Human") end
	local function at(want) check(s3.q.sealed_keep.s == want, "outside: " .. want .. ", got " .. tostring(s3.q.sealed_keep.s)) end
	local function apply(effects)
		local o = {}
		Core.applyEffects(reg, s3, effects or {}, "sealed_keep", "Human", o)
		Core.runRules(reg, s3, "Human", o)
	end
	local function look()
		local h = {}
		for _, id in ipairs(Core.hidden(reg, s3, "Human")) do h[id] = true end
		for id in pairs(indoors) do check(h[id], "outside: " .. id .. " must stay hidden at " .. s3.q.sealed_keep.s) end
		return h
	end
	local function useObject(id, pick)
		check(not look()[id], "outside: " .. id .. " can be used at " .. s3.q.sealed_keep.s)
		local o = reg.objects[id]
		if o.node then
			local node = reg.quests.sealed_keep.dialogue[o.node]
			apply(node.effects)
			if pick then apply(node.replies[pick].effects) end
		end
		apply(o.effects)
		if o.once then s3.f["used_" .. id] = true end
	end
	local function win(id, twin)
		check(Conditions.eval(reg.foes[id].when, ctx()), "outside: foe " .. id .. " comes")
		check(not twin or not Conditions.eval(reg.foes[twin].when, ctx()), "outside: foe " .. tostring(twin) .. " stays away")
		apply(reg.foes[id].onDefeat)
		if reg.foes[id].play then apply(reg.quests.sealed_keep.dialogue[reg.foes[id].play].effects) end
	end
	Core.setStage(reg, s3, "sealed_keep", "hold_green", true, {})
	win("green_fallen")
	apply(reg.quests.sealed_keep.dialogue.mansion_enter.effects); at("mansion")
	check(string.find(Core.view(reg, s3, "Human", "sealed_keep", "smith_crypt").text, "pyre", 1, true) ~= nil, "outside: the smith names the pyre")
	useObject("lord_bier", 1); at("crypt")
	win("lord_pyre", "lord_guardian"); at("household")
	check(look().survivor_1_out, "outside: nobody waits before the side door is open")
	useObject("side_door")
	for i = 1, 3 do useObject("survivor_" .. i .. "_out") end
	at("throne_room")
	check(look().lady_gate, "outside: Isolde comes only once the gate has opened")
	s3.f.scene_lady_comes_out = true
	check(not look().lady_gate, "outside: Isolde stands before the gate")
	apply({ { setFlag = "lady_fight" } })
	win("lady_isolde_gate", "lady_isolde")
	check(look().lady_gate, "outside: Isolde is gone after the fight")
	for _, stage in ipairs(reg.quests.sealed_keep.stages) do
		local title, objective = Core.stageText(reg, s3, "Human", stage)
		local said = string.lower(title .. " " .. objective)
		check(not string.find(said, "crypt", 1, true) and not string.find(said, "throne", 1, true), "outside: " .. stage.id .. " sends nobody indoors")
	end
	check(#Core.gates(reg, s3, "Human") <= 1, "outside: no other gate opens")
	reg.marked[ROOMS] = true
end
-- The crypt grate opens with the key and stays open for the later quest
do
	local st = Core.normalize(reg, nil)
	check(#Core.gates(reg, st, "Human") == 0, "grate shut for a new character")
	local away = Core.hidden(reg, st, "Human") -- the book: they are shut in the keep
	check(table.find(away, "hh_child_1") ~= nil and table.find(away, "hh_oldman") ~= nil, "children and elders not on the green yet")
	check(table.find(away, "HearthholmBedroll") == nil, "bedrolls lie on the green until the keep is open")
	check(table.find(away, "hh_farmhand") == nil, "the farmhand is there from the start")
	Core.setStage(reg, st, "sealed_keep", "mansion", true, {})
	check(#Core.gates(reg, st, "Human") == 0, "grate shut before it is unlocked")
	Core.setStage(reg, st, "sealed_keep", "crypt", true, {})
	check(Core.gates(reg, st, "Human")[1] == "hearthholm.crypt", "grate open once unlocked")
	Core.setStage(reg, st, "sealed_keep", "aftermath", true, {})
	check(Core.gates(reg, st, "Human")[1] == "hearthholm.crypt", "grate still open afterwards")
	check(table.find(Core.hidden(reg, st, "Human"), "hh_child_1") == nil, "children back on the green")
	check(table.find(Core.hidden(reg, st, "Human"), "HearthholmBedroll") ~= nil, "bedrolls gone once they are home")
end
print(fails == 0 and "CORE OK" or ("CORE FAILS: " .. fails))
