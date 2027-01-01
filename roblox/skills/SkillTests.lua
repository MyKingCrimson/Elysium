-- Elysium: Ringbearers — skill rule and exploit tests, XP/hour model (server)
-- Put this ModuleScript in ServerScriptService, named "SkillTests".
-- Run in Play with a character slot playing:
--   ServerStorage.SkillDebug:Invoke("selftest")  -> report text (XP is restored afterwards)
--   ServerStorage.SkillDebug:Invoke("rates")     -> XP/hour table

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local T = {}

local function fakeModel(name, hp, attrs)
	local m = Instance.new("Model")
	m.Name = name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Anchored = true
	root.CanCollide = false
	root.Transparency = 1
	root.Position = Vector3.new(0, -400, 0)
	root.Parent = m
	m.PrimaryPart = root
	local hum = Instance.new("Humanoid")
	hum.MaxHealth = hp
	hum.Health = hp
	hum.Parent = m
	for k, v in pairs(attrs or {}) do m:SetAttribute(k, v) end
	m.Parent = workspace
	return m, hum
end

local function near(a, b, eps) return math.abs(a - b) <= (eps or 0.01) end

function T.run(S, HUNT, SPELL, player)
	local D, K = S.D, S.K
	local out, pass, fail = {}, 0, 0
	local function check(name, ok, detail)
		if ok then pass += 1 else fail += 1 end
		table.insert(out, (ok and "PASS " or "FAIL ") .. name .. (detail and ("  (" .. detail .. ")") or ""))
	end
	if not player then return "no player" end
	local k, c = S.data(player)
	if not k then return "no character slot playing: press Play on a slot first" end
	local saved, savedWeapons = table.clone(k.xp), table.clone(k.weapons or {}) -- [ElysiumMastery]
	-- [ElysiumProgression] a fresh fighter for the tests; the real one is put back at the end
	local PROG = S.PROG
	local savedBuild, account = c.build, select(2, PROG.data(player))
	local savedEchoes = account.echoes
	account.echoes = 0
	c.build = PROG.B.new()
	local made = {}
	local function combat() return c.build.xp end
	local function rating(cr) c.build = PROG.B.new() c.build.xp = PROG.R.xpForRating(cr) end
	local function setLevel(skill, l) k.xp[skill] = D.xpForLevel(skill, l) end
	local function hit(target, weapon, before, after, requested, atk)
		S.damaged(target, { player = player, weapon = weapon, char = player.Character }, before, after, requested or (before - after), atk)
	end
	local rate = K.CombatXP.XPPerDamage

	local ok, err = pcall(function()
		for _, s in ipairs(K.Skills.Order) do setLevel(s, 1) end

		-- 1. dummy farming
		local dm, dh = fakeModel("Training Dummy", 100, { NpcMode = "training" })
		table.insert(made, dm)
		local dummy = { char = dm, hum = dh, provoked = {} }
		local x0 = combat()
		hit(dummy, "Greataxe", 100, 60)
		local got = combat() - x0
		check("a dummy gives a new fighter reduced XP", near(got, 40 * rate * K.CombatXP.Dummy.Mult), ("%.2f xp"):format(got))
		rating(20)
		x0 = combat()
		hit(dummy, "Greataxe", 60, 20)
		check("a dummy gives nothing from rating 15 on", combat() == x0)
		rating(1)

		-- [ElysiumMastery] weapon levels
		k.weapons = {}
		local wm, wh = fakeModel("Deer", 100, {})
		table.insert(made, wm)
		local prey = { char = wm, hum = wh, creature = "Deer" }
		hit(prey, "Katana", 100, 60)
		check("a katana hit trains the katana, and points lean to Medium and Dexterity", near(k.weapons.Katana or 0, 40 * rate)
			and next(k.weapons, "Katana") == nil and (c.build.use.Medium or 0) > (c.build.use.Dexterity or 0) and (c.build.use.Dexterity or 0) > 0 and c.build.use.Light == nil)
		hit(prey, "Katana", 60, 40, 20, { Tag = { MAG = 100 } })
		check("a spell trains no weapon, its points lean to Attunement", near(k.weapons.Katana, 40 * rate) and (c.build.use.Attunement or 0) > 0)
		c.build.stats.Medium = 40
		k.weapons.Katana = D.xpForLevel("Weapon", 20)
		check("weapon 20 and class 40 make mastery 30", S.weaponLevel(player, "Katana") == 30, tostring(S.weaponLevel(player, "Katana")))
		check("another medium weapon starts from the class", S.weaponLevel(player, "Sabre") == 20 and S.weaponLevel(player, "Dagger") == 1)
		local covered = true
		for id, def in pairs(require(game:GetService("ReplicatedStorage").WeaponData)) do
			if type(def) == "table" and def.Moveset and not K.Mastery.Class[id] then covered = false end
		end
		check("every weapon has a class", covered)
		rating(1)

		-- 2. healing loop: a creature healed back to full gives nothing more
		local cm, ch = fakeModel("Deer", 100, {})
		table.insert(made, cm)
		local deer = { char = cm, hum = ch, creature = "Deer" }
		x0 = combat()
		hit(deer, "Greataxe", 100, 1)
		local first = combat() - x0
		ch.Health = 100 -- healed
		x0 = combat()
		hit(deer, "Greataxe", 100, 1)
		hit(deer, "Greataxe", 100, 1)
		local second = combat() - x0
		check("damage XP capped at max HP per creature (heal loop)", near(first, 99 * rate) and second <= 1 * rate + 0.01,
			("first %.1f, after heals %.2f"):format(first, second))

		-- 3. PvP boosting
		local pm, ph = fakeModel("OtherPlayer", 100, {})
		table.insert(made, pm)
		x0 = combat()
		hit({ char = pm, hum = ph, player = { Name = "Other", Parent = Players } }, "Greataxe", 100, 0)
		check("PvP damage gives 0 XP", combat() == x0)

		-- 4. overkill and dead targets
		local om, oh = fakeModel("Boar", 140, {})
		table.insert(made, om)
		local boar = { char = om, hum = oh, creature = "Boar" }
		x0 = combat()
		hit(boar, "Greataxe", 10, 0, 50)
		got = combat() - x0
		check("overkill: only HP actually removed counts", near(got, 10 * rate * K.Creatures.Boar.xpMult), ("%.2f xp from a 50 hit on 10 HP"):format(got))
		x0 = combat()
		hit(boar, "Greataxe", 0, 0, 30)
		check("damage to a dead target gives 0 XP", combat() == x0)

		-- 5. levelling: points follow the fighting, locks hold, armour is open to all
		rating(1)
		c.build.locks.Dexterity = true
		c.build.use = { Medium = 3, Dexterity = 1 }
		PROG.award(player, PROG.R.xpForRating(2) + 1)
		check("a rating gives 2 points by use and 1 to place", c.build.stats.Medium == 2 and c.build.stats.Dexterity == 0 and c.build.free == PROG.R.C.Rating.StartPoints + 1)
		check("ability hand waits at rating 2", c.build.abilityHand ~= nil and #c.build.abilityHand.cards == 3)
		check("armour is locked by nothing", S.canWear(player, "Cuirass_Adamantine@Common") == true)

		-- 6. level penalty (creature levels run to 100, ratings to 150)
		rating(60)
		local lm, lh = fakeModel("Deer", 100, {})
		table.insert(made, lm)
		x0 = combat()
		hit({ char = lm, hum = lh, creature = "Deer" }, "Greataxe", 100, 60)
		got = combat() - x0
		check("a creature 35 levels below gives half", near(got, 40 * rate * 0.5), ("%.2f xp"):format(got))
		rating(1)

		-- 7. shields: PvP absorption gives no XP, hostile absorption does
		local char = player.Character
		if char then
			S.setShield(char, 30, 5, player)
			x0 = combat()
			S.absorb({ char = char }, 20, { player = { Name = "Other" }, char = pm })
			check("shield absorbing PvP damage gives 0 XP", combat() == x0)
			local wm, wh = fakeModel("Wolf", 120, {})
			table.insert(made, wm)
			x0 = combat()
			local left = S.absorb({ char = char }, 20, { creature = "Wolf", char = wm, hum = wh })
			got = combat() - x0
			check("shield absorbing creature damage gives XP for points absorbed", near(got, 10 * K.SpellXP.ShieldXPPerPoint) and near(left, 10),
				("%.2f xp, %.0f passed through"):format(got, left))
		end

		-- 8. healing loops: only hostile wounds count
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			local pmPlayer = { player = { Name = "Other" }, char = pm }
			hum.Health = hum.MaxHealth
			S.damaged({ char = char, hum = hum, player = player }, pmPlayer, hum.MaxHealth, hum.MaxHealth - 40, 40)
			hum.Health = hum.MaxHealth - 40
			x0 = combat()
			local healed = S.heal(player, char, 40)
			check("healing PvP wounds gives 0 XP", combat() == x0 and healed > 0, ("healed %.0f"):format(healed))
			local wm2, wh2 = fakeModel("Wolf", 120, {})
			table.insert(made, wm2)
			S.damaged({ char = char, hum = hum, player = player }, { creature = "Wolf", char = wm2, hum = wh2 }, hum.MaxHealth, hum.MaxHealth - 30, 30)
			hum.Health = hum.MaxHealth - 30
			x0 = combat()
			S.heal(player, char, 25)
			S.heal(player, char, 25) -- second heal: only 5 wound points left
			got = combat() - x0
			check("healing hostile wounds: XP for wound points only", near(got, 30 * K.SpellXP.HealXPPerPoint), ("%.2f xp for 30 wound points"):format(got))
			hum.Health = hum.MaxHealth
		end

		-- 9. cast spam: flat cast XP once per cooldown per spell
		if char and SPELL then
			SPELL.reset(player)
			x0 = combat()
			local casts = 0
			for _ = 1, 5 do
				SPELL.state(player).cd.EmberBolt = 0
				char:SetAttribute("Mana", 100)
				if SPELL.cast(player, "EmberBolt", Vector3.new(0, 1, 0)) then casts += 1 end
			end
			got = combat() - x0
			check("casting at nothing gives no combat XP", casts == 5 and got == 0,
				("%d casts, %.2f xp"):format(casts, got))
			SPELL.reset(player)
		end

		-- 10. kill credit: 15 % threshold
		local km, kh = fakeModel("Wolf", 100, {})
		table.insert(made, km)
		local wolf = { char = km, hum = kh, creature = "Wolf" }
		local a = { player = { Name = "A", Parent = Players }, weapon = "Dagger" }
		local b = { player = { Name = "B", Parent = Players }, weapon = "Dagger" }
		S.damaged(wolf, a, 100, 90, 10) -- 10 %
		S.damaged(wolf, b, 90, 0, 90) -- 90 %
		local owners = HUNT.ownersOf(km)
		check("kill credit needs >= 15 % of max HP", owners[b.player] == true and owners[a.player] == nil)

		-- 11. skinning yield, knife tiers, rare parts, scorch
		local r = Random.new(7)
		local function avg(level, knife, n)
			local parts, rares = 0, 0
			for _ = 1, n do
				for id, cnt in pairs(HUNT.roll("Wolf", level, knife, false, r)) do
					parts += cnt
					if id == "AlphaWolfPelt" then rares += cnt end
				end
			end
			return parts / n, rares / n
		end
		local p1, r1 = avg(25, { tier = 1, yield = 0, rare = 1 }, 3000)
		local p2, r2 = avg(100, { tier = 7, yield = 2, rare = 2 }, 3000)
		check("hunting level + knife tier raise parts and rare chance", p2 > p1 + 1.5 and r2 > r1 * 2.5,
			("L25 copper %.2f parts %.3f rare; L100 adamantine %.2f parts %.3f rare"):format(p1, r1, p2, r2))
		local sc = HUNT.roll("Wolf", 50, { tier = 3, yield = 1, rare = 1.2 }, true, r)
		check("fire overkill scorches the hide", sc.WolfPelt == nil and (sc.ScorchedHide or 0) >= 1)

		-- 12. gates and carry
		c.build.stats.Strength = 100
		PROG.publish(player)
		check("Strength 100: carry limit x1.25", near(S.carryMul(c), 1.25))
		rating(1)
		check("Hunting levels faster (curve x1.3)", D.levelForXp("Hunting", D.XPTable[30] / 1.3 + 1) == 30 and D.levelForXp("Strength", D.XPTable[30] / 1.3 + 1) < 30)

		-- 13. end to end: a hare killed through CombatServer, kill XP, corpse, knife check
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and ServerStorage:FindFirstChild("CombatNPC") then
			local hare = HUNT.spawn("Hare", root.Position + root.CFrame.LookVector * 6)
			if hare then
				table.insert(made, hare)
				task.wait(0.3)
				local h0 = k.xp.Hunting
				ServerStorage.CombatNPC:Invoke("damage", char, hare, 50, { Tag = { STR = 100 } })
				task.wait(0.3)
				check("killing a hare through combat gives kill XP", near(k.xp.Hunting - h0, K.Creatures.Hare.xp),
					("%.1f hunting xp"):format(k.xp.Hunting - h0))
				check("the hare leaves a corpse with a skin prompt", hare:GetAttribute("Corpse") == true and hare:FindFirstChild("SkinPrompt", true) ~= nil)
				local hasKnife = HUNT.bestKnife(player) ~= nil
				local can, why = HUNT.canSkin(player, hare)
				check("skinning checks the knife", can == hasKnife, why)
			else
				check("spawn a hare", false)
			end
		end
	end)
	if not ok then check("tests ran without error", false, tostring(err)) end

	-- restore
	for skill, v in pairs(saved) do k.xp[skill] = v end
	k.weapons = savedWeapons
	c.build, account.echoes = savedBuild, savedEchoes
	S.publish(player)
	for _, m in ipairs(made) do if m.Parent then m:Destroy() end end
	table.insert(out, 1, ("%d passed, %d failed"):format(pass, fail))
	return table.concat(out, "\n")
end

---------------------------------------------------------------------------
-- XP/hour model (assumptions in SKILLS-REPORT.md)
---------------------------------------------------------------------------
T.Model = {
	MeleeDPS = 12, -- raw damage per second while swinging (starter weapons average)
	MeleeUptime = 0.4, -- share of the hour spent landing hits (finding, chasing, dodging, skinning)
	FightAbove = 5, -- a player fights creatures up to this many levels above their own
	Cycle = { Hare = 20, Grouse = 20, Deer = 35, Boar = 50, Wolf = 55, Bear = 90, MoonmarkedWolf = 150 }, -- s per find-kill-skin
}

function T.rates(S)
	local D, K = S.D, S.K
	local M = T.Model
	local lines = { "| Skill | Level | Target | XP/hour |", "|---|---|---|---|" }
	local function bestTarget(level, allowMoon)
		local best, bv
		for _, id in ipairs(K.CreatureOrder) do
			local c = K.Creatures[id]
			if (allowMoon or c.active ~= "fullmoon") and c.level <= level + M.FightAbove then
				local v = c.xpMult * D.levelPenalty(level, c.level)
				if not bv or v > bv then best, bv = id, v end
			end
		end
		return best, bv
	end
	for _, lvl in ipairs({ 1, 30, 60, 90 }) do
		for _, moon in ipairs({ false, true }) do
			local id, mult = bestTarget(lvl, moon)
			if not id or (moon and K.Creatures[id].active ~= "fullmoon") then break end
			local tag = moon and " (full moon)" or ""
			-- [ElysiumProgression] one combat XP for every way of fighting; what it is worth in time is in ProgressionConfig.Rating
			table.insert(lines, ("| Combat | %d | %s%s | %s |"):format(lvl, id, tag, math.floor(M.MeleeDPS * M.MeleeUptime * 3600 * K.CombatXP.XPPerDamage * mult)))
		end
		-- Hunting: best creature the level can skin
		local best, bxp
		for _, id in ipairs(K.CreatureOrder) do
			local c = K.Creatures[id]
			if c.active ~= "fullmoon" and c.level <= lvl + M.FightAbove then
				local skin = lvl >= c.huntLvl and K.Hunting.SkinXPShare or 0
				local v = 3600 / M.Cycle[id] * c.xp * (1 + skin)
				if not bxp or v > bxp then best, bxp = id, v end
			end
		end
		table.insert(lines, ("| Hunting | %d | %s | %s |"):format(lvl, best, math.floor(bxp)))
	end
	return table.concat(lines, "\n")
end

return T
