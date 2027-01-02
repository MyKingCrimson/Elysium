-- game stubs for server modules
local folder = { WaitForChild = function(_, n) return { __mod = n } end, FindFirstChild = function(_, n) return { __mod = n } end }
local conn = { Connect = function() return {} end }
game = { GetService = function(_, n) return ({ Players = { PlayerRemoving = conn, PlayerAdded = conn, GetPlayers = function() return {} end }, ReplicatedStorage = { WaitForChild = function() return folder end } })[n] or {} end }
task = { defer = function(f) f() end, spawn = function(f, ...) f(...) end, delay = function() end, wait = function() end }
warn = print
local Rec = require({__mod="Recipes"})
local RM = require({__mod="RhythmMap"})
local D = require({__mod="CraftData"})
local items = { Bandage={name="Linen Bandage",kind="consumable",rarity="common",stack=10,use={heal=30}}, LinenShirt={name="Linen Undershirt",kind="armor",rarity="common",stack=1},
 LeatherBelt={name="Leather Belt",rarity="common",stack=1}, WayfarerHood={name="Hood",rarity="common",stack=1}, WayfarerGloves={name="g",rarity="common",stack=1}, WayfarerBoots={name="b",rarity="common",stack=1},
 WayfarerTrousers={name="t",rarity="common",stack=1}, WayfarerJerkin={name="j",rarity="common",stack=1}, Satchel={name="Satchel",kind="bag",rarity="uncommon",capacity=15,stack=1}, TravelCloak={name="c",rarity="common",stack=1},
 Gambeson={name="Gam",rarity="uncommon",stack=1}, HuntersCharm={name="Charm",rarity="rare",stack=1} }
D.install(items, nil)
Rec.install(items)
local pass, fail = 0, 0
local function check(name, cond) if cond then pass += 1 else fail += 1 print("FAIL " .. name) end end

-- rhythm anti-cheat and scoring
local p = Rec.rhythmParams(7)
local map = RM.build(4242, p)
local map2 = RM.build(4242, p)
local same = #map.notes == #map2.notes
for i, n in ipairs(map.notes) do if n.t ~= map2.notes[i].t or n.x ~= map2.notes[i].x then same = false end end
check("map deterministic from seed", same)
local function perfectInputs(m, jitter)
  local pr, rl, sm = {}, {}, {}
  for k, n in ipairs(m.notes) do
    local j = jitter and ((k % 2 == 0) and 0.012 or -0.012) or 0
    if n.kind == "spinner" then
      table.insert(pr, { n.t + 0.03, RM.ASPECT/2 + 0.2, 0.5 })
      local t, a = n.t + 0.03, 0
      while t < n.t2 do t += 1/30 a += 2.5*2*math.pi/30 table.insert(sm, { t, RM.ASPECT/2 + math.cos(a)*0.2, 0.5 + math.sin(a)*0.2 }) end
      table.insert(rl, n.t2 + 0.02)
    else
      table.insert(pr, { n.t + j, n.x, n.y })
      if n.kind == "slider" then
        local t = n.t + j
        while t < n.t2 do t += 1/30 local bx, by = RM.ballAt(n, t) table.insert(sm, { t, bx, by }) end
        table.insert(rl, n.t2 + 0.02)
      else table.insert(rl, n.t + j + 0.06) end
    end
  end
  return { presses = pr, releases = rl, samples = sm }
end
local c1, bad1 = RM.clean(map, perfectInputs(map, true))
local r1 = RM.score(map, c1)
check("near-perfect run scores 100 (got " .. r1.score .. ")", r1.score > 99.9 and bad1 == 0)
check("near-perfect run reaches Mythic at the recipe's level", D.gradeFor(r1.score, 30, 30, -1) == "Mythic")
local rob = RM.score(map, (RM.clean(map, perfectInputs(map, false))))
check("machine-perfect input is capped at 85 (got " .. rob.score .. ")", rob.robotic and rob.score <= 85)
local r0 = RM.score(map, (RM.clean(map, {})))
check("no input scores 0 and grades Poor", r0.score == 0 and D.gradeFor(r0.score, 30, 30, 1) == "Poor")
local spam = { presses = {} }
for i = 1, #map.notes * 6 do table.insert(spam.presses, { i * 0.03, 0.5, 0.5 }) end
local cs = RM.clean(map, spam)
check("click spam is rejected", RM.score(map, cs) == nil)
local fast = { presses = { { 2, 0.5, 0.5 }, { 2.005, 0.5, 0.5 }, { 2.01, 0.5, 0.5 } } }
local cf, badf = RM.clean(map, fast)
check("clicks 5 ms apart are dropped as impossible", #cf.presses == 1 and badf == 2)
local junk = { presses = { { 0/0, 1, 1 }, { 1, 99, 1 }, "x", { -5, 0.5, 0.5 } }, samples = { { 1, "a", 2 } } }
local cj, badj = RM.clean(map, junk)
check("NaN / out-of-field / garbage input is dropped", #cj.presses == 0 and badj >= 5)
-- spinner faster than a hand: not counted
local spinMap
for d = 7, 10 do local m = RM.build(77, Rec.rhythmParams(d)) for _, n in ipairs(m.notes) do if n.kind == "spinner" then spinMap = m break end end if spinMap then break end end
if spinMap then
  local inp = { presses = {}, releases = {}, samples = {} }
  for _, n in ipairs(spinMap.notes) do if n.kind == "spinner" then
    table.insert(inp.presses, { n.t, 0.8, 0.5 })
    local t, a = n.t, 0
    while t < n.t2 do t += 1/30 a += math.pi * 0.95 table.insert(inp.samples, { t, RM.ASPECT/2 + math.cos(a)*0.2, 0.5 + math.sin(a)*0.2 }) end
  end end
  local res = RM.score(spinMap, (RM.clean(spinMap, inp)))
  local spinJ
  for i, n in ipairs(spinMap.notes) do if n.kind == "spinner" then spinJ = res.judgements[i] end end
  check("impossible spin speed (15 rot/s) gives no credit (got " .. tostring(spinJ) .. ")", spinJ == "Miss")
end
-- length always within 10-30 s
local okLen = true
for d = 1, 10 do local m = RM.build(d, Rec.rhythmParams(d)) if m.length < 10 or m.length > 30 then okLen = false end for _, n in ipairs(m.notes) do if (n.t2 or n.t) > m.length then okLen = false end end end
check("every run lasts 10-30 s and every note fits", okLen)

-- fairness: notes on screen together never overlap, on 200 maps per difficulty
local worst, jumpBad, offGrid = math.huge, 0, 0
for d = 1, 10 do
  local pp = Rec.rhythmParams(d)
  for sd = 1, 200 do
    local m = RM.build(sd * 13 + d, pp)
    for i, n in ipairs(m.notes) do
      if n.kind ~= "spinner" then
        for j = i - 1, 1, -1 do
          local o = m.notes[j]
          if (o.t2 or o.t) < n.t - pp.approach - 0.15 then break end
          if o.kind ~= "spinner" then
            local dd = math.sqrt((n.x - o.x) ^ 2 + (n.y - o.y) ^ 2) / m.radius
            if dd < worst then worst = dd end
          end
        end
      end
      -- every note on the beat (or the half beat once those unlock)
      local b = (n.t - m.lead) / m.beat
      local step = pp.halfBeats and 0.5 or 1
      if math.abs(b / step - math.floor(b / step + 0.5)) > 1e-6 then offGrid += 1 end
      if i > 1 and n.kind ~= "spinner" and m.notes[i-1].kind ~= "spinner" then
        local o = m.notes[i-1]
        local ox, oy = o.x, o.y
        if o.path then ox, oy = o.path[#o.path][1], o.path[#o.path][2] end
        if math.sqrt((n.x - ox) ^ 2 + (n.y - oy) ^ 2) > 0.46 then jumpBad += 1 end
      end
    end
  end
end
print(("closest notes on screen together: %.2f radii"):format(worst))
check(("notes on screen together never overlap (closest %.2f radii)"):format(worst), worst >= 2.0)
check("every note sits on the beat grid (" .. offGrid .. " off)", offGrid == 0)
check("no jump longer than the max (" .. jumpBad .. ")", jumpBad == 0)
-- the learning curve: difficulty rises with the crafting level
local rc = Rec.get("Crafting:WayfarerHood") or Rec.get("Crafting:Satchel")
local d1, d40, d90 = Rec.difficulty(rc, 1), Rec.difficulty(rc, 40), Rec.difficulty(rc, 90)
check(("difficulty grows with skill (%d, %d, %d at 1/40/90)"):format(d1, d40, d90), d1 <= 2 and d40 > d1 and d90 > d40 and d90 >= 8)

-- grades
check("Mythic needs score >= 92", D.gradeFor(91, 99, 1, 1) ~= "Mythic")
local rec = Rec.get("Smithing:Sword_Steel")
local myth = 0
local rng = Random.new(5)
for i = 1, 20000 do if Rec.rollBulk(rec, 99, rng) == "Mythic" then myth += 1 end end
check("bulk never rolls Mythic (20,000 rolls at level 99)", myth == 0)
local o = Rec.bulkOdds(rec, rec.levelReq)
check("bulk odds at the recipe level match the table", math.abs(o.Poor - 0.10) < 0.002 and math.abs(o.Common - 0.35) < 0.002 and math.abs(o.Fine - 0.35) < 0.002 and math.abs(o.Superior - 0.17) < 0.002 and math.abs(o.Masterwork - 0.03) < 0.002)
local o2 = Rec.bulkOdds(rec, rec.levelReq + 30)
check("bulk odds shift upward with level", o2.Masterwork > o.Masterwork and o2.Poor < o.Poor)

-- RecipeService with a stub CraftService
local RS = require({__mod="RecipeService"})
local fired, notes = {}, {}
local cdata = { inv = { bar = { false, false }, bag = { false, false, false } }, craft = { book = { known = {}, new = {}, seen = {}, flags = {} }, box = {} } }
local S = { D = D, C = D.C }
local hooks = {}
function S.onPlayHook(f) table.insert(hooks, f) end
function S.data(pl) return cdata.craft, cdata end
function S.fire(pl, ...) table.insert(fired, { ... }) end
function S.notify(pl, t) table.insert(notes, t) end
function S.sync() end
function S.publish() end
function S.level() return 50 end
function S.add(pl, id, n)
  local def = items[id] or D.get(id)
  for _, list in ipairs({ cdata.inv.bar, cdata.inv.bag }) do
    for i, s in ipairs(list) do if n == 0 then break end
      if s and s.id == id and s.count < def.stack then local m = math.min(n, def.stack - s.count) s.count += m n -= m end end end
  for i, s in ipairs(cdata.inv.bag) do if n == 0 then break end if not s then local m = math.min(n, def.stack) cdata.inv.bag[i] = { id = id, count = m } n -= m end end
  return n
end
local function count(id) local n = 0 for _, l in ipairs({ cdata.inv.bar, cdata.inv.bag }) do for _, s in ipairs(l) do if s and s.id == id then n += s.count end end end return n end
RS.init(S)
local pl = {}
hooks[1](pl, cdata)
check("starter recipes known after play", RS.knows(pl, "Crafting:Bandage") and RS.knows(pl, "Smithing:Bar_Copper"))
check("hidden recipe not known", not RS.knows(pl, "Crafting:Satchel"))
-- component discovery
cdata.inv.bag[1] = { id = "Comp_LeatherStrap", count = 3 }
RS.onInventory(pl, cdata)
check("first leather strap unlocks its paired recipes", RS.knows(pl, "Crafting:LeatherBelt") and RS.knows(pl, "Crafting:WayfarerBoots") and cdata.craft.book.new["Crafting:LeatherBelt"])
check("a toast was sent", #fired >= 1 and fired[#fired][1] == "RecipesLearned")
-- journal refund exactly once
cdata.craft.reserved = { inputs = { Comp_ClothWrap = 4 }, station = "Workbench" }
RS.refundJournal(pl, cdata, "reserved")
RS.refundJournal(pl, cdata, "reserved")
check("a reservation refunds exactly once", count("Comp_ClothWrap") == 4 and cdata.craft.reserved == nil)
-- load-time refund (crash mid bulk item)
cdata.craft.bulkCur = { inputs = { Comp_ClothWrap = 2 }, station = "Workbench" }
hooks[1](pl, cdata)
check("a bulk item in progress is refunded on the next load", count("Comp_ClothWrap") == 6 and cdata.craft.bulkCur == nil)
-- full pack: collection box
for i = 1, 3 do if not cdata.inv.bag[i] then cdata.inv.bag[i] = { id = "Bandage", count = 10 } end end
cdata.inv.bar = { { id = "Bandage", count = 10 }, { id = "Bandage", count = 10 } }
local boxed = RS.giveOrBox(pl, cdata, "Workbench", "WayfarerHood@Fine", 1)
check("a full pack sends the item to the collection box", boxed == 1 and cdata.craft.box.Workbench["WayfarerHood@Fine"] == 1)
-- scroll
cdata.inv.bag[3] = { id = "Scroll_SatchelPattern", count = 2 }
local list = cdata.inv.bag
RS.useScroll(pl, list, 3)
check("reading a scroll teaches its recipe and uses one up", RS.knows(pl, "Crafting:Satchel") and list[3].count == 1)
check("book state carries personal bests", type(RS.state(pl)) == "table" and type(RS.state(pl).best) == "table")
RS.useScroll(pl, list, 3)
check("a known scroll is not used up", list[3].count == 1)
-- quest and NPC
check("quest grant", RS.grantQuest(pl, "WayfarerKit") and RS.knows(pl, "Crafting:WayfarerJerkin"))
local talk = RS.talk(pl, "HearthholmTailor")
do -- the tailor also teaches the rarer underarmours ([Wardrobe]); count what level 50 allows
  local allowed = 0
  for _, t in ipairs(require({__mod="RecipeConfig"}).Teachers.HearthholmTailor.teaches) do
    if t.level <= 50 and t.recipe ~= "Crafting:TravelCloak" and t.recipe ~= "Crafting:Gambeson" then allowed += 1 end
  end
  check("NPC teaches what the level and flag allow", RS.knows(pl, "Crafting:TravelCloak") and RS.knows(pl, "Crafting:Gambeson") and #talk.taught == 2 + allowed and not RS.knows(pl, "Crafting:PlateHarness"))
end
local crim = RS.talk(pl, "CrimsonForgemaster")
check("Crimson Forgemaster teaches crimson steel at Smithing 50+", RS.knows(pl, "Smithing:Bar_CrimsonSteel"))
-- bulk-only (owner, Dec 13): stackable outputs have no minigame; equipment keeps it
do
  local cats = {}
  local ok = true
  for _, r in ipairs(Rec.all()) do
    local key = r.category .. (r.bulkOnly and " [bulk]" or " [minigame]")
    cats[key] = (cats[key] or 0) + 1
    local def = Rec.itemDef(r.outputItem)
    if (r.outStack or (def and def.stack) or 1) > 1 ~= r.bulkOnly then ok = false end
  end
  check("bulk-only follows stacking", ok)
  check("bars are bulk-only", Rec.get("Smithing:Bar_Copper").bulkOnly == true)
  check("bandage is bulk-only", Rec.get("Crafting:Bandage").bulkOnly == true)
  check("swords keep the minigame", Rec.get("Smithing:Sword_Copper") ~= nil and Rec.get("Smithing:Sword_Copper").bulkOnly == false)
  check("charm keeps the minigame", Rec.get("Crafting:HuntersCharm").bulkOnly == false)
  check("arrowheads are bulk-only", Rec.get("Smithing:Arrowheads_Iron").bulkOnly == true)
  check("bulk-only xp is full", Rec.bulkXPShare(Rec.get("Smithing:Bar_Copper")) == 1)
  local keys = {}
  for k, n in pairs(cats) do table.insert(keys, k .. " " .. n) end
  table.sort(keys)
  print(table.concat(keys, "; "))
end

-- the mining ladder: every ore grows somewhere, and the pickaxe it asks for can be made before it
do
  local C = D.C
  local placed = {}
  for _, e in ipairs(C.Caves.Embedded) do placed[e[1]] = true end
  for _, s in ipairs(C.Sites) do
    if s.weights then for ore in pairs(s.weights) do placed[ore] = true end end
    if s.gem then placed[s.gem] = true end
    local ty = s.cave and C.Caves.Types[s.cave]
    if ty and ty.zones then
      for _, zone in ipairs(ty.zones) do for ore in pairs(zone) do placed[ore] = true end end
    end
  end
  for _, ore in ipairs(C.OreOrder) do check("ore is placed: " .. ore, placed[ore] == true) end
  -- grow what a player can reach: ore -> bars -> pickaxe -> more ore
  local tier, have = 1, {}
  local grew = true
  while grew do
    grew = false
    for ore, o in pairs(C.Ores) do
      if not have["Ore_" .. ore] and placed[ore] and o.pick <= tier then have["Ore_" .. ore] = true grew = true end
    end
    if have.Ore_Iron then have.IronResidue = true end
    for bar, r in pairs(C.Smithing.Smelt) do
      local ok = not r.disabled
      for id in pairs(r.inputs) do ok = ok and have[id] == true end
      if ok and not have["Bar_" .. bar] then have["Bar_" .. bar] = true grew = true end
    end
    for _, p in ipairs(C.Mining.Pickaxes) do
      if p.tier > tier and not p.placeholder and have["Bar_" .. p.metal] then tier = p.tier grew = true end
    end
  end
  for _, p in ipairs(C.Mining.Pickaxes) do
    if not p.placeholder then check("pickaxe can be reached: " .. p.metal, p.tier <= tier) end
  end
  for _, ore in ipairs(C.OreOrder) do
    if not C.Ores[ore].magic then check("ore can be reached: " .. ore, have["Ore_" .. ore] == true) end -- magic: OPEN, no recipe for the runed pickaxe
  end
end

print(("%d passed, %d failed"):format(pass, fail))
