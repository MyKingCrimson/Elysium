--!strict
-- Purpose: loads every lore data module once and indexes it (questlines, stage order, NPCs, world spawns, objects,
--   scenes, foes, rules, factions, feuds, barks) and checks the data for broken references.
-- Dependencies: the data modules beside it in ServerStorage.Lore (Data folder, NpcWorld, NpcOutfits, LoreConfig). Server only.
-- Public API: LoreRegistry.get(items) -> registry (loads on first call; items = the LoreItems table); LoreRegistry.build(data) -> registry (pure, for
--   tests); registry fields below; LoreRegistry.validate(reg, itemExists?) -> { string } problems.

local M = {}

export type Registry = {
	config: any,
	quests: { [string]: any },
	questOrder: { string },
	order: { [string]: { [string]: number } },
	npcs: { [string]: { def: any, quest: string } },
	spawns: { [string]: any },
	spawnOrder: { string },
	extras: { any },
	scenery: { any },
	objects: { [string]: any },
	objectOrder: { string },
	places: { [string]: any },
	outfits: { [string]: { [string]: string } },
	gear: { [string]: { { model: string, part: string, skirt: boolean? } } },
	people: { [string]: any }, -- NpcOutfits.Person
	drawn: { [string]: any }, -- NpcOutfits.Drawn
	plain: any, -- NpcOutfits: plain trousers for ordinary outfits
	spare: any, -- NpcOutfits: shirts that stand in for drawn ones not uploaded yet
	greetings: { [string]: any },
	marked: { [string]: boolean },
	scenes: { any },
	gates: { [string]: any }, -- gate id -> condition
	foes: { [string]: any },
	foeOrder: { string },
	rules: { any },
	factions: { [string]: any },
	factionOrder: { string },
	blocs: { [string]: any },
	blocOrder: { string },
	tiers: { [string]: { string } },
	relations: { any },
	feuds: { [string]: any },
	feudOrder: { string },
	barks: { [string]: { any } },
	items: { [string]: any },
	peoples: { [string]: string },
}

local function copy(t: { number }?): { number }
	return t and { t[1] or 0, t[2] or 0, t[3] or 0 } or { 0, 0, 0 }
end

function M.build(data: any): Registry
	local reg: Registry = {
		config = data.config,
		quests = {}, questOrder = {}, order = {}, npcs = {},
		spawns = {}, spawnOrder = {}, extras = data.world.extras or {}, scenery = data.world.scenery or {},
		objects = {}, objectOrder = {}, places = data.world.places or {},
		outfits = data.outfits.outfits or {}, gear = data.outfits.gear or {}, people = data.outfits.people or {}, drawn = data.outfits.drawn or {}, plain = data.outfits.plain or {}, spare = data.outfits.spare or {},
		greetings = data.flow.greetings or {}, scenes = data.flow.scenes or {}, gates = data.flow.gates or {},
		marked = {}, -- place ids the map marks itself; NpcService fills it
		foes = {}, foeOrder = {}, rules = data.flow.rules or {},
		factions = {}, factionOrder = {}, blocs = {}, blocOrder = {},
		tiers = data.factions.tiers or {}, relations = data.factions.relations or {},
		feuds = {}, feudOrder = {},
		barks = (data.barks and data.barks.places) or {},
		items = data.items or {},
		peoples = data.world.peoples or {},
	}

	for _, q in ipairs(data.quests) do
		reg.quests[q.id] = q
		table.insert(reg.questOrder, q.id)
		local order = {}
		for i, st in ipairs(q.stages) do
			order[st.id] = i
		end
		reg.order[q.id] = order
		for _, n in ipairs(q.npcs) do
			if not reg.npcs[n.id] then
				reg.npcs[n.id] = { def = n, quest = q.id }
			end
		end
	end

	for _, s in ipairs(data.world.spawns) do
		local npcId = s.npc or s.id
		local entry = reg.npcs[npcId]
		local quest = s.quest or (entry and entry.quest)
		local def = entry and entry.def
		if quest and reg.quests[quest] then
			for _, n in ipairs(reg.quests[quest].npcs) do
				if n.id == npcId then
					def = n
				end
			end
		end
		local resolved = {
			id = s.id, npc = npcId, quest = quest, def = def,
			name = def and def.name or s.id, role = def and def.role or "",
			people = def and def.people or "Human",
			race = s.race or reg.peoples[def and def.people or "Human"] or "Human",
			place = s.place or (def and def.place), offset = copy(s.offset),
			outfit = s.outfit, creature = s.creature, creatureGreeting = s.creatureGreeting, look = s.look, barks = s.barks, onlyWhen = s.onlyWhen,
			faction = s.faction, face = s.face, greeting = def and def.greeting, post = s.post,
			talks = true,
		}
		reg.spawns[s.id] = resolved
		table.insert(reg.spawnOrder, s.id)
	end

	for _, o in ipairs(data.world.objects) do
		reg.objects[o.id] = o
		table.insert(reg.objectOrder, o.id)
	end
	for _, f in ipairs(data.flow.foes) do
		reg.foes[f.id] = f
		table.insert(reg.foeOrder, f.id)
	end

	for _, b in ipairs(data.factions.blocs) do
		reg.blocs[b.id] = b
		table.insert(reg.blocOrder, b.id)
	end
	for _, f in ipairs(data.factions.factions) do
		reg.factions[f.id] = f
		table.insert(reg.factionOrder, f.id)
	end
	for _, f in ipairs((data.feuds and data.feuds.feuds) or {}) do
		reg.feuds[f.id] = f
		table.insert(reg.feudOrder, f.id)
	end
	return reg
end

-- True when two plain faction ids stand as rivals or enemies in the relations (either order, blocs expanded).
function M.hostilePair(reg: Registry, a: string, b: string): boolean
	for _, rel in ipairs(reg.relations) do
		if rel.kind == "rival" or rel.kind == "enemy" then
			local xs, ys = M.factionsOf(reg, rel.a), M.factionsOf(reg, rel.b)
			if (table.find(xs, a) and table.find(ys, b)) or (table.find(xs, b) and table.find(ys, a)) then
				return true
			end
		end
	end
	return false
end

-- The node a dialogue id names in a quest, or nil.
function M.node(reg: Registry, quest: string, nodeId: string): any
	local q = reg.quests[quest]
	return q and q.dialogue[nodeId]
end

function M.document(reg: Registry, quest: string, docId: string): any
	local q = reg.quests[quest]
	return q and q.documents and q.documents[docId]
end

-- Factions a "bloc:<id>" or plain id names.
function M.factionsOf(reg: Registry, key: string): { string }
	local bloc = string.match(key, "^bloc:(.+)$")
	if not bloc then
		return reg.factions[key] and { key } or {}
	end
	local out = {}
	for _, id in ipairs(reg.factionOrder) do
		if reg.factions[id].bloc == bloc then
			table.insert(out, id)
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Validation: every reference must resolve. Returns a list of problems (empty = clean).
---------------------------------------------------------------------------------------------------------------------
function M.validate(reg: Registry, itemExists: ((string) -> boolean)?): { string }
	local problems: { string } = {}
	local function bad(fmt: string, ...: any)
		table.insert(problems, string.format(fmt, ...))
	end
	local cfg = reg.config

	local function checkCond(where: string, cond: any)
		if type(cond) ~= "table" then
			return
		end
		for _, key in ipairs({ "stageIs", "stageAtLeast", "stageBefore" }) do
			local s = cond[key]
			if s and not (reg.order[s.quest] and reg.order[s.quest][s.stage]) then
				bad("%s: %s names unknown stage %s/%s", where, key, tostring(s.quest), tostring(s.stage))
			end
		end
		for _, key in ipairs({ "marked", "notMarked" }) do
			if cond[key] and not reg.places[cond[key]] then
				bad("%s: %s names unknown place %s", where, key, tostring(cond[key]))
			end
		end
		if cond.questDone and not reg.quests[cond.questDone] then
			bad("%s: questDone names unknown quest %s", where, cond.questDone)
		end
		if cond.repAtLeast and not reg.factions[cond.repAtLeast.faction] then
			bad("%s: repAtLeast names unknown faction %s", where, tostring(cond.repAtLeast.faction))
		end
		if cond.any then
			for i, sub in ipairs(cond.any) do
				checkCond(where .. ".any[" .. i .. "]", sub)
			end
		end
	end

	local function checkEffects(where: string, quest: string, effects: any)
		if type(effects) ~= "table" then
			return
		end
		for _, e in ipairs(effects) do
			checkCond(where .. " effect", { marked = e.marked, notMarked = e.notMarked })
			if e.setStage and not (reg.order[e.setStage.quest] and reg.order[e.setStage.quest][e.setStage.stage]) then
				bad("%s: setStage to unknown %s/%s", where, tostring(e.setStage.quest), tostring(e.setStage.stage))
			end
			if e.startQuest and not reg.quests[e.startQuest] and not cfg.Quest.Aliases[e.startQuest] then
				bad("%s: startQuest names unknown quest %s", where, e.startQuest)
			end
			if e.openDocument and not M.document(reg, quest, e.openDocument) then
				bad("%s: openDocument %s is not in %s", where, e.openDocument, quest)
			end
			if e.reward and not cfg.Rewards[e.reward] then
				bad("%s: reward key %s has no entry in LoreConfig.Rewards", where, e.reward)
			end
			if e.giveItem then
				local alias = cfg.Quest.ItemAliases[e.giveItem]
				local id = alias == nil and e.giveItem or alias
				if id ~= false and not (reg.items[id] or (itemExists and itemExists(id))) then
					bad("%s: giveItem %s is not an item", where, tostring(e.giveItem))
				end
			end
			if e.play then
				local pq = type(e.play) == "table" and e.play.quest or quest
				local pn = type(e.play) == "table" and e.play.node or e.play
				if not M.node(reg, pq, pn) then
					bad("%s: play names unknown node %s/%s", where, tostring(pq), tostring(pn))
				end
			end
			if e.swear and not reg.factions[e.swear] then
				bad("%s: swear names unknown faction %s", where, tostring(e.swear))
			end
		end
	end

	-- questlines
	for _, qid in ipairs(reg.questOrder) do
		local q = reg.quests[qid]
		for _, stage in ipairs(q.stages) do
			for _, v in ipairs(stage.variants or {}) do
				checkCond(qid .. "." .. stage.id .. ".variant", v.when)
			end
		end
		for nodeId, node in pairs(q.dialogue) do
			local where = qid .. "." .. nodeId
			if node.speaker ~= "self" and not reg.npcs[node.speaker] then
				bad("%s: speaker %s is no NPC", where, tostring(node.speaker))
			end
			if node.next and not q.dialogue[node.next] then
				bad("%s: next %s missing", where, node.next)
			end
			if node.replies and #node.replies > cfg.Talk.MaxReplies then
				bad("%s: %d replies (max %d)", where, #node.replies, cfg.Talk.MaxReplies)
			end
			for _, v in ipairs(node.variants or {}) do
				checkCond(where .. ".variant", v.when)
			end
			checkEffects(where, qid, node.effects)
			for i, r in ipairs(node.replies or {}) do
				if r.go and not q.dialogue[r.go] then
					bad("%s.reply[%d]: go %s missing", where, i, r.go)
				end
				checkCond(where .. ".reply[" .. i .. "]", r.when)
				checkEffects(where .. ".reply[" .. i .. "]", qid, r.effects)
			end
		end
		for _, n in ipairs(q.npcs) do
			if n.greeting and not q.dialogue[n.greeting] then
				bad("%s: NPC %s greeting %s missing", qid, n.id, n.greeting)
			end
		end
	end

	local function checkPlace(where: string, place: string?)
		if not place or not reg.places[place] then
			bad("%s: place %s is not in NpcWorld.places", where, tostring(place))
		end
	end
	local function checkOutfit(where: string, outfit: string?)
		if not outfit or not reg.outfits[outfit] then
			bad("%s: outfit %s is not in NpcOutfits", where, tostring(outfit))
		end
	end

	for _, id in ipairs(reg.spawnOrder) do
		local s = reg.spawns[id]
		local where = "spawn " .. id
		if not s.def then
			bad("%s: no lore NPC %s", where, s.npc)
		end
		checkPlace(where, s.place)
		checkOutfit(where, s.outfit)
		checkCond(where .. ".onlyWhen", s.onlyWhen)
		if s.barks and not reg.barks[s.barks] then
			bad("%s: barks %s is not a Barks place", where, s.barks)
		end
		if s.faction and not reg.factions[s.faction] then
			bad("%s: faction %s unknown", where, s.faction)
		end
	end
	for _, e in ipairs(reg.extras) do
		checkPlace("extra " .. e.id, e.place)
		checkOutfit("extra " .. e.id, e.outfit)
		checkCond("extra " .. e.id .. ".onlyWhen", e.onlyWhen)
		if e.barks and not reg.barks[e.barks] then
			bad("extra %s: barks %s unknown", e.id, e.barks)
		end
	end
	for _, e in ipairs(reg.scenery) do
		checkCond("scenery " .. e.id .. ".goneWhen", e.goneWhen)
	end
	for _, id in ipairs(reg.objectOrder) do
		local o = reg.objects[id]
		local where = "object " .. id
		checkPlace(where, o.place)
		if not reg.quests[o.quest] then
			bad("%s: quest %s unknown", where, tostring(o.quest))
		else
			if o.node and not M.node(reg, o.quest, o.node) then
				bad("%s: node %s missing", where, o.node)
			end
			if o.doc and not M.document(reg, o.quest, o.doc) then
				bad("%s: document %s missing", where, o.doc)
			end
			checkEffects(where, o.quest, o.effects)
		end
		if o.rig then
			checkOutfit(where, o.rig.outfit)
		end
		checkCond(where .. ".when", o.when)
	end
	for spawnId, list in pairs(reg.greetings) do
		if not reg.spawns[spawnId] then
			bad("greetings: %s is not a world spawn", spawnId)
		end
		for i, g in ipairs(list) do
			if not M.node(reg, g.quest, g.node) then
				bad("greetings.%s[%d]: node %s/%s missing", spawnId, i, tostring(g.quest), tostring(g.node))
			end
			checkCond("greetings." .. spawnId, g.when)
		end
	end
	for _, id in ipairs(reg.spawnOrder) do
		local s = reg.spawns[id]
		if s.creatureGreeting and not M.node(reg, s.quest, s.creatureGreeting) then
			bad("spawn %s: creatureGreeting %s missing", id, s.creatureGreeting)
		end
	end
	for _, sc in ipairs(reg.scenes) do
		checkPlace("scene " .. sc.id, sc.place)
		if not M.node(reg, sc.quest, sc.node) then
			bad("scene %s: node %s missing", sc.id, sc.node)
		end
		checkCond("scene " .. sc.id, sc.when)
	end
	for id, when in pairs(reg.gates) do
		checkCond("gate " .. id, when)
	end
	for _, id in ipairs(reg.foeOrder) do
		local f = reg.foes[id]
		checkPlace("foe " .. id, f.place)
		if f.from then
			checkPlace("foe " .. id .. ".from", f.from)
		end
		checkOutfit("foe " .. id, f.outfit)
		checkCond("foe " .. id, f.when)
		checkEffects("foe " .. id, f.quest, f.onDefeat)
		if f.play and not M.node(reg, f.quest, f.play) then
			bad("foe %s: play node %s missing", id, f.play)
		end
		if f.hides and not reg.spawns[f.hides] then
			bad("foe %s: hides %s is not a spawn", id, f.hides)
		end
	end
	local ruleIds: { [string]: boolean } = {}
	for _, r in ipairs(reg.rules) do
		if ruleIds[r.id] then
			bad("rule %s: duplicate id", r.id)
		end
		ruleIds[r.id] = true
		checkCond("rule " .. r.id, r.when)
		checkEffects("rule " .. r.id, "", r.effects)
	end

	-- factions and rewards
	for _, id in ipairs(reg.factionOrder) do
		local f = reg.factions[id]
		if not reg.blocs[f.bloc] then
			bad("faction %s: bloc %s unknown", id, tostring(f.bloc))
		end
		if not reg.tiers[f.tiers] then
			bad("faction %s: tier ladder %s unknown", id, tostring(f.tiers))
		end
	end
	for _, rel in ipairs(reg.relations) do
		for _, side in ipairs({ rel.a, rel.b }) do
			if #M.factionsOf(reg, side) == 0 then
				bad("relation %s-%s: %s names no faction", rel.a, rel.b, side)
			end
		end
		if not cfg.Rep.Ripple[rel.kind] then
			bad("relation %s-%s: kind %s has no ripple", rel.a, rel.b, rel.kind)
		end
	end
	for key, r in pairs(cfg.Rewards) do
		for _, e in ipairs(r.rep or {}) do
			if #M.factionsOf(reg, e[1]) == 0 then
				bad("reward %s: faction %s unknown", key, e[1])
			end
		end
		for _, e in ipairs(r.repIf or {}) do
			if not reg.factions[e.faction] then
				bad("reward %s: repIf faction %s unknown", key, tostring(e.faction))
			end
		end
		if r.completes and not reg.quests[r.completes] then
			bad("reward %s: completes unknown quest %s", key, r.completes)
		end
		for _, list in ipairs({ r.items or {}, r.take or {} }) do
			for _, e in ipairs(list) do
				if not (reg.items[e[1]] or (itemExists and itemExists(e[1]))) then
					bad("reward %s: item %s unknown", key, tostring(e[1]))
				end
			end
		end
	end
	for _, id in ipairs(reg.feudOrder) do
		local f = reg.feuds[id]
		if not reg.factions[f.faction] then
			bad("feud %s: faction %s unknown", id, tostring(f.faction))
		end
		if type(f.against) ~= "table" or #f.against == 0 then
			bad("feud %s: no against list", id)
		end
		for _, a in ipairs(f.against or {}) do
			if not reg.factions[a] then
				bad("feud %s: against faction %s unknown", id, tostring(a))
			elseif reg.factions[f.faction] and not M.hostilePair(reg, f.faction, a) then
				bad("feud %s: %s and %s are not rivals or enemies", id, f.faction, a)
			end
		end
		if not (cfg.Feud and cfg.Feud.Rewards[f.reward]) then
			bad("feud %s: reward %s not in LoreConfig.Feud.Rewards", id, tostring(f.reward))
		end
		if type(f.marks) ~= "number" or f.marks < 1 then
			bad("feud %s: marks must be a whole number of at least 1", id)
		end
		if #f.brief > cfg.Feud.BriefMax then
			bad("feud %s: brief is %d characters (Dialogue panel: at most %d)", id, #f.brief, cfg.Feud.BriefMax)
		end
	end
	for _, s in ipairs(cfg.Quest.Start) do
		if not (reg.order[s.quest] and reg.order[s.quest][s.stage]) then
			bad("Quest.Start: %s/%s unknown", s.quest, s.stage)
		end
		if s.play and not M.node(reg, s.quest, s.play) then
			bad("Quest.Start: play %s missing", s.play)
		end
	end
	table.sort(problems)
	return problems
end

---------------------------------------------------------------------------------------------------------------------
-- Loading from the place (ServerStorage.Lore)
---------------------------------------------------------------------------------------------------------------------
local cached: Registry? = nil

local function requireAll(folder: Instance, out: { any })
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("ModuleScript") and string.sub(child.Name, 1, 2) == "Q_" then
			table.insert(out, (require :: any)(child))
		elseif child:IsA("Folder") then
			requireAll(child, out)
		end
	end
end

function M.get(items: { [string]: any }): Registry
	if cached then
		return cached
	end
	local root = script.Parent
	local dataFolder = root:WaitForChild("Data")
	local quests = {}
	requireAll(dataFolder, quests)
	table.sort(quests, function(a, b)
		return (a.levels[1] or 0) < (b.levels[1] or 0)
	end)
	local req = require :: any
	local reg = M.build({
		config = req(root:WaitForChild("LoreConfig")),
		quests = quests,
		world = req(root:WaitForChild("NpcWorld")),
		outfits = req(root:WaitForChild("NpcOutfits")),
		items = items,
		flow = req(dataFolder:WaitForChild("flow"):WaitForChild("QuestFlow")),
		factions = req(dataFolder:WaitForChild("factions"):WaitForChild("Factions")),
		feuds = req(dataFolder:WaitForChild("factions"):WaitForChild("Feuds")),
		barks = req(dataFolder:WaitForChild("ambient"):WaitForChild("Barks")),
	})
	cached = reg
	return reg
end

return M
