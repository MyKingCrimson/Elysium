-- Offline playthrough of The sealed keep through LoreCore, the way the server drives it.
local LoreRegistry = require(ROOT:WaitForChild("LoreRegistry"))
local Core = require(ROOT:WaitForChild("LoreCore"))
local reg = LoreRegistry.get()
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
local function object(id)
	local o = reg.objects[id]
	if o.node then run(o.quest, o.node, {}) end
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

local out = {}
Core.begin(reg, st, out); drain(out); playQueued()
run("sealed_keep", "carriage_wake", { "Take the ring" })
check(stage("sealed_keep") == "notice", "after the Carriage: notice, got " .. tostring(stage("sealed_keep")))
object("joes_notice")
check(stage("sealed_keep") == "first_cup", "notice read")
check(docs[1] == "joes_notice", "notice document opened")
talk("joe", { "I read your notice", "I'll go in with you" })
check(stage("sealed_keep") == "prepare", "prepare, got " .. tostring(stage("sealed_keep")))
talk("smith", { "Can the keep doors be opened?" })
talk("shrinekeeper", { "Then I'll go" })
print("after smith+shrine:", stage("sealed_keep"), st.f.saw_smith, st.f.saw_shrinekeeper)
check(stage("sealed_keep") == "hold_green", "hold the green")
foe("green_fallen")
scene("mansion_enter")
check(stage("sealed_keep") == "mansion", "mansion")
object("lords_desk")
object("cellar_stair")
print("cellar:", stage("sealed_keep"))
