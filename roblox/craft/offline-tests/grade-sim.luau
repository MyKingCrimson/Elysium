local Rec = require({__mod="Recipes"})
local RM = require({__mod="RhythmMap"})
local D = require({__mod="CraftData"})
local C = D.C
local G = C.Smithing.Grades
local items = { Bandage={name="Linen Bandage",kind="consumable",rarity="common",use={heal=30}}, LinenShirt={name="Linen Undershirt",kind="armor",rarity="common",stats={Armor=1}},
 LeatherBelt={name="Leather Belt",rarity="common",stats={}}, WayfarerHood={name="Hood",rarity="common",stats={Armor=2}}, WayfarerGloves={name="g",rarity="common"}, WayfarerBoots={name="b",rarity="common"},
 WayfarerTrousers={name="t",rarity="common"}, WayfarerJerkin={name="j",rarity="common"}, Satchel={name="Satchel",kind="bag",rarity="uncommon",capacity=15}, TravelCloak={name="c",rarity="common"},
 Gambeson={name="Gam",rarity="uncommon"}, HuntersCharm={name="Charm",rarity="rare"} }
D.install(items, nil)
Rec.install(items)
local rng = Random.new(99)
local function gauss() local u1 = math.max(1e-9, rng:NextNumber()) local u2 = rng:NextNumber() return math.sqrt(-2*math.log(u1))*math.cos(2*math.pi*u2) end

-- player profiles (proposed models): timing sd (s), chance to whiff a note, slider follow, spin rate share
local PROFILES = {
  { name = "Beginner", sd = 0.085, whiff = 0.12, follow = 0.75, spin = 0.8, aim = 0.035, heatErr = 0.12, quench = 0.09 },
  { name = "Average",  sd = 0.050, whiff = 0.05, follow = 0.9,  spin = 1.0, aim = 0.025, heatErr = 0.07, quench = 0.05 },
  { name = "Skilled",  sd = 0.030, whiff = 0.02, follow = 0.97, spin = 1.25, aim = 0.015, heatErr = 0.04, quench = 0.03 },
  { name = "Expert",   sd = 0.017, whiff = 0.005,follow = 1.0,  spin = 1.5, aim = 0.008, heatErr = 0.025, quench = 0.015 },
}

local function rhythmInputs(map, pf)
  local presses, releases, samples = {}, {}, {}
  for _, n in ipairs(map.notes) do
    if n.kind == "spinner" then
      local t = n.t + 0.05
      table.insert(presses, { t, RM.ASPECT/2 + 0.2, 0.5 })
      local a = 0
      local rate = map.params.spinRate * pf.spin * 2 * math.pi
      while t < n.t2 do
        t += 1/30; a += rate/30
        table.insert(samples, { t, RM.ASPECT/2 + math.cos(a)*0.2, 0.5 + math.sin(a)*0.2 })
      end
      table.insert(releases, n.t2 + 0.02)
    else
      if rng:NextNumber() >= pf.whiff then
        local t = n.t + gauss() * pf.sd
        local ex, ey = gauss()*pf.aim, gauss()*pf.aim
        table.insert(presses, { t, n.x + ex, n.y + ey })
        if n.kind == "slider" then
          local tt = t
          while tt < n.t2 do
            tt += 1/30
            local bx, by = RM.ballAt(n, tt)
            local off = (rng:NextNumber() < pf.follow) and 0.02 or 0.3
            table.insert(samples, { tt, bx + off, by })
          end
          table.insert(releases, n.t2 + 0.02)
        else
          table.insert(releases, t + 0.08)
        end
      end
    end
  end
  table.sort(presses, function(a,b) return a[1]<b[1] end)
  return RM.clean(map, { presses = presses, releases = releases, samples = samples })
end

local function forgeInputs(plan, pf)
  local M = C.Smithing.Minigame
  local presses, hits, release = {}, {}, nil
  if plan.heat then
    -- a controller that pumps when the glow is below the band centre, with reaction noise
    local temp, held, t, dt, down = M.Heat.Start, false, 0, 1/30, 0
    local bias = gauss() * pf.heatErr
    while t < plan.heat.t1 do
      local target = D.heatBand(plan, t + 0.15) + bias + gauss()*pf.heatErr*0.5
      local want = temp < target
      if want and not held then held = true down = t elseif not want and held then held = false table.insert(presses, { down, t }) end
      temp = math.clamp(temp + (held and M.Heat.Rise or -M.Heat.Fall) * dt, 0, 1)
      t += dt
    end
    if held then table.insert(presses, { down, plan.heat.t1 }) end
  end
  for _, b in ipairs(plan.beats) do
    if rng:NextNumber() >= pf.whiff then table.insert(hits, { b.t + gauss()*pf.sd, math.clamp(b.x + gauss()*pf.aim*2, 0, 1) }) end
  end
  if plan.quench then release = plan.quench.t0 + (plan.quench.target + gauss()*pf.quench) * plan.quench.sweep end
  return { presses = presses, hits = hits, release = release }
end

local function dist(list)
  local n = #list; local cnt = {}
  for _, g in ipairs(list) do cnt[g] = (cnt[g] or 0) + 1 end
  local out = {}
  for _, g in ipairs(G.Order) do table.insert(out, string.format("%5.1f", (cnt[g] or 0) / n * 100)) end
  return table.concat(out, " | ")
end

local N = tonumber(SIMN) or 300
local function singleDist(rec, pf, offset)
  local res = {}
  local scores = 0
  local lvl = math.min(99, rec.levelReq + offset)
  for i = 1, N do
    local score
    if rec.minigame == "rhythm" then
      local map = RM.build(1000 + i, Rec.rhythmParams(Rec.difficulty(rec, lvl)))
      local clean = rhythmInputs(map, pf)
      score = RM.score(map, clean).score
    else
      local plan = D.forgePlan(1000 + i, rec.minigame == "smelt" and 0 or rec.hits, rec.minigame == "jewel")
      score = D.forgeScore(plan, forgeInputs(plan, pf))
    end
    scores += score
    table.insert(res, (D.gradeFor(score, lvl, rec.levelReq, rng:NextNumber()*2-1)))
  end
  return res, scores / N
end
local function bulkDist(rec, offset)
  local res = {}
  local lvl = math.min(99, rec.levelReq + offset)
  for i = 1, 4000 do table.insert(res, Rec.rollBulk(rec, lvl, rng)) end
  return res
end

print("| Recipe | Player | Level over req | Avg score | Poor | Common | Fine | Superior | Masterwork | Mythic |")
print("|---|---|---|---|---|---|---|---|---|---|")
for _, rid in ipairs({ "Crafting:WayfarerHood", "Crafting:Gambeson", "Smithing:Sword_Steel", "Smithing:Cuirass_Mithral" }) do
  local rec = Rec.get(rid)
  for _, pf in ipairs(PROFILES) do
    for _, off in ipairs({ 0, 10, 30 }) do
      local list, avg = singleDist(rec, pf, off)
      print(string.format("| %s | %s | +%d | %.0f | %s |", rid, pf.name, off, avg, dist(list)))
    end
  end
  for _, off in ipairs({ 0, 10, 30 }) do
    print(string.format("| %s | **Bulk** | +%d | – | %s |", rid, off, dist(bulkDist(rec, off))))
  end
end
