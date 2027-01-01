// Applies the mining minigame changes ("[MiningJuice]") to the live craft scripts.
// usage: node patch.js <inDir> <outDir>   (inDir holds CraftConfig.lua, CraftData.lua, MiningService.lua, CraftServer.lua, CraftClient.lua)
// Every edit is anchored on text that must occur exactly once; a script already carrying the marker is left alone.
const fs = require('fs'), path = require('path');
const [inDir, outDir] = process.argv.slice(2);
const MARK = '[MiningJuice]';
function once(s, a, file) {
	const i = s.indexOf(a);
	if (i < 0) throw new Error(`${file}: anchor not found: ${JSON.stringify(a.slice(0, 80))}`);
	if (s.indexOf(a, i + 1) >= 0) throw new Error(`${file}: anchor not unique: ${JSON.stringify(a.slice(0, 80))}`);
	return i;
}
const rep = (s, a, b, f) => { once(s, a, f); return s.replace(a, () => b); };
const after = (s, a, b, f) => rep(s, a, a + b, f);
const before = (s, a, b, f) => rep(s, a, b + a, f);
function block(s, start, end, b, f) { // replace from start up to (not including) end
	const i = once(s, start, f), j = s.indexOf(end, i);
	if (j < 0) throw new Error(`${f}: end not found after ${start}`);
	return s.slice(0, i) + b + s.slice(j);
}

const P = {};

P['CraftConfig.lua'] = (s, f) => after(oreXp(s, f), '\t\tIdleReset = 6, -- s without a strike: the minigame ends\n', `		-- [MiningJuice] how the minigame feels and pays (all proposed)
		Juice = {
			RingPeriod = 1.1, -- s: a ring closes on the soft spot this often
			Perfect = 0.12, -- s either side of the close that counts as PERFECT (judged by the server)
			LagJitter = 0.08, -- s: how far a strike's own time may stray from the player's usual delay
			PerfectMult = 1.6, PerfectCombo = 2, -- a perfect hits this much harder and adds this much combo
			CritBase = 0.04, CritPerLevel = 0.0015, CritMax = 0.2, CritMult = 2, CritPerHeat = 0.02, -- crit chance = base + level x per (at most max), + per heat step
			-- heat: from this combo on. ore = extra ore when the vein breaks, xp = mining xp multiplier (kept at 1: the
			-- progression bands, 31 Dec), gem = one sure roll on the cave's gem table. color = an ElysiumTheme token.
			-- Heat also raises the crit chance (CritPerHeat) and carries to your next vein, one step cooler (CarrySeconds).
			Heat = {
				{ combo = 0, name = "Cold", ore = 0, xp = 1, gem = false, color = "Ink" },
				{ combo = 3, name = "Warm", ore = 0, xp = 1, gem = false, color = "Alarm" },
				{ combo = 6, name = "Hot", ore = 1, xp = 1, gem = false, color = "Wine" },
				{ combo = 10, name = "Blazing", ore = 2, xp = 1, gem = true, color = "Tide" },
			},
			CarrySeconds = 12, -- start the next vein within this long of breaking one and its heat carries over, one step cooler
			PerfectsPerOre = 4, -- every this many perfects on one vein: one more ore
			FinishOre = 1, -- the blow that breaks the vein was perfect: one more ore
			-- client only
			-- the camera while you strike: "framed" settles over your shoulder onto the vein (look round it up to Yaw/Pitch degrees,
			-- it drifts back Return seconds after you let go); "free" leaves the usual camera alone
			Camera = { Mode = "framed", Back = 7.5, Up = 3.4, Side = 2.2, LookUp = 0.6, Yaw = 40, Pitch = 18, Return = 1.2, Ease = 0.35 },
			Far = 120, -- studs: no popups, sparks or beams farther from the camera
			RingFrom = 2.6, RingTarget = 1, -- the closing ring's size, as a share of the soft spot's gui
			SpotLight = 7, -- studs (master prompt: at most 8)
			PerfectColor = "Verdigris", CritColor = "Masterwork", LevelColor = "Verdigris", MythicColor = "Ink", -- never gold
			KickHit = 0.4, KickPerfect = 0.9, KickCrit = 1.6, FovPerfect = 1.2, FovCrit = 2.5, KickSettle = 14, -- degrees
			TickSeconds = 0.045, LineSeconds = 0.12, TallyHold = 2.4, TotalForMaxKick = 10,
			BeamSeconds = 6, BeamHeight = { fine = 9, superior = 13, masterwork = 18, mythic = 26 },
			Sounds = { -- stand-ins from Roblox's built-in sounds until real ones are made
				Perfect = "rbxasset://sounds/electronicpingshort.wav",
				Crit = "rbxasset://sounds/impact_explosion_03.mp3",
				Heat = "rbxasset://sounds/swoosh.wav",
				Tick = "rbxasset://sounds/clickfast.wav",
				Total = "rbxasset://sounds/impact_explosion_03.mp3",
				Rare = "rbxasset://sounds/victory.wav",
				Level = "rbxasset://sounds/victory.wav",
			},
		},
`, f);

const OREXP = { Coal: 4, Copper: 5, Iron: 6, Lead: 7, Silver: 10, ColdIron: 15, Gold: 18, Amethyst: 22, Sapphire: 25, Obsidian: 26, Emerald: 35, Ruby: 41, Platinum: 59, Diamond: 78, Mithral: 96, Adamante: 131, GlacialObsidian: 175 };
function oreXp(s, f) { // mining xp per ore, fitted to the progression bands (31 Dec): see juice/XP-RATES.md
	for (const [ore, xp] of Object.entries(OREXP)) {
		const re = new RegExp('(\\t' + ore + ' = \\{ name = "[^"]+", lvl = \\d+, xp = )\\d+');
		const m = s.match(new RegExp(re.source, 'g'));
		if (!m || m.length !== 1) throw new Error(f + ': ore line not found once: ' + ore);
		s = s.replace(re, '$1' + xp);
	}
	// smelting xp per bar, fitted so forging a 5-bar piece meets the same bands (juice/XP-RATES.md); alloys too
	const SMELT = { Copper: 6, Lead: 8, Iron: 9, Silver: 11, Steel: 16, ColdIron: 21, Gold: 26, Electrum: 31, CrimsonSteel: 53, Platinum: 106, Mithral: 143, Adamante: 175, Adamantine: 188, GlacialObsidian: 260 };
	for (const [mat, xp] of Object.entries(SMELT)) {
		const re = new RegExp('(\\t\\t' + mat + ' = \\{ inputs = \\{[^}]*\\}, lvl = \\d+, xp = )\\d+');
		const m = s.match(new RegExp(re.source, 'g'));
		if (!m || m.length !== 1) throw new Error(f + ': smelt line not found once: ' + mat);
		s = s.replace(re, '$1' + xp);
	}
	// AFK veins: about a third of active mining's xp an hour at every level, not half at the top
	s = rep(s, '\t\tSpeedPerPower = 0.07,', '\t\tSpeedPerPower = 0.03,', f);
	s = rep(s, 'BaseChance = 0.32, PerLevel = 0.011,', 'BaseChance = 0.32, PerLevel = 0.008,', f);
	s = rep(s, 'with the slower swing this lands static near 50% of active xp/hour (proposed)', 'with the slower swing this lands static at 30-45% of active xp/hour (31 Dec, juice/XP-RATES.md)', f);
	return s.replace('--   xp         mining xp per ore (proposed)', '--   xp         mining xp per ore, fitted to the progression bands (31 Dec, juice/XP-RATES.md)');
}

P['CraftData.lua'] = (s, f) => before(s, '-- where a drifting spot is at time t', `-- [MiningJuice] which heat (0 = Cold) a combo reaches
function D.heatOf(combo)
	local H = C.Mining.Active.Juice.Heat
	local tier = 0
	for i, h in ipairs(H) do
		if (combo or 0) >= h.combo then tier = i - 1 end
	end
	return tier
end

-- seconds from the nearest moment the spot's ring closes (math.huge before the first close)
function D.ringOff(spot, t)
	local P = C.Mining.Active.Juice.RingPeriod
	local u = (t - spot.t0) / P
	if u < 0.5 then return math.huge end
	return math.abs(u - math.floor(u + 0.5)) * P
end

function D.critChance(level, heat)
	local J = C.Mining.Active.Juice
	return math.min(J.CritMax, J.CritBase + J.CritPerLevel * (level or 1)) + (J.CritPerHeat or 0) * (heat or 0)
end

`, f);

P['CraftServer.lua'] = (s, f) => {
	s = rep(s, 'craftEvent.OnServerEvent:Connect(function(player, action, a, b)', 'craftEvent.OnServerEvent:Connect(function(player, action, a, b, c)', f);
	s = rep(s, '\telseif cmd == "spots" then\n', `\telseif cmd == "juice" then -- [MiningJuice] strike the nearest active vein on its spot: once as the ring closes, once halfway between
		local p = args[1]
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		local s = MINE._session(p)
		if not (root and s and s.spot) then return "start a session first (spots 1)" end
		local J = C.Mining.Active.Juice
		local out = {}
		for _, want in ipairs({ "close", "half" }) do
			local spot = s.spot
			local P = J.RingPeriod
			local now = workspace:GetServerTimeNow()
			local k = math.max(1, math.ceil((now - spot.t0) / P + 0.6))
			local at = spot.t0 + k * P + (want == "half" and P / 2 or 0)
			task.wait(math.max(0, at - workspace:GetServerTimeNow()) + 0.05)
			s.lastHit = 0
			local before = s.perfects
			local point = s.vein.PrimaryPart.CFrame * D.spotAt(spot, at)
			MINE.hit(p, s.vein, point, at)
			table.insert(out, ("%s: perfect=%s combo=%d"):format(want, tostring(s.perfects > before), s.combo))
			if not MINE._session(p) then table.insert(out, "vein broke") break end
		end
		table.insert(out, ("heatOf 0,3,6,10 = %d %d %d %d; ringOff early = %s"):format(D.heatOf(0), D.heatOf(3), D.heatOf(6), D.heatOf(10), tostring(D.ringOff({ t0 = 0 }, 0.1))))
		return table.concat(out, " | ")
` + '\telseif cmd == "spots" then\n', f);
	return rep(s, '\t\tMINE.hit(player, a, b) -- own rate limit inside\n', '\t\tMINE.hit(player, a, b, c) -- own rate limit inside; c = when the player struck [MiningJuice]\n', f);
};

P['MiningService.lua'] = (s, f) => {
	// sessions remember perfects, crits, the best combo and the player's usual delay
	s = rep(s, 'v = v, rng = Random.new(), ores = 0 }', 'v = v, rng = Random.new(), ores = 0, perfects = 0, crits = 0, best = 0, lastPerfect = false, lag = nil } -- [MiningJuice]', f);
	// heat carries to the next vein
	s = before(s, 'local function startActive(', `-- [MiningJuice] the heat of the last vein you broke, for the next one
local carry = {} -- [player] = { tier, at }
local function carried(player)
	local c = carry[player]
	carry[player] = nil
	local J = C.Mining.Active.Juice
	if not c or os.clock() - c.at > J.CarrySeconds then return 0 end
	return J.Heat[math.max(1, c.tier)].combo -- one step cooler (Heat is 1-based, tiers 0-based)
end
game:GetService("Players").PlayerRemoving:Connect(function(p) carry[p] = nil end)

`, f);
	s = rep(s, 'mode = "active", alive = true, combo = 0,', 'mode = "active", alive = true, combo = carried(player),', f);
	// the strike
	s = block(s, 'function M.hit(player, vein, point', '---------------------------------------------------------------------------\n-- Entry points', `function M.hit(player, vein, point, ct) -- [MiningJuice] ct = when the player struck, by the server clock as they saw it
	local s = sessions[player]
	local A = C.Mining.Active
	local J = A.Juice
	if not (s and s.mode == "active" and s.vein == vein) then return end
	if typeof(point) ~= "Vector3" then return end
	local t = os.clock()
	if t - s.lastHit < A.ClickInterval then return end -- rate limit
	local root = rootOf(player)
	if not root or distToVein(root, vein) > C.Mining.Range + 1.5 then stop(player, "Too far from the vein.") return end
	local rock = vein.PrimaryPart
	local lp = rock.CFrame:PointToObjectSpace(point)
	local h = rock.Size / 2 + Vector3.new(2.5, 2.5, 2.5) -- strikes aimed along the click ray land just off the surface
	if math.abs(lp.X) > h.X or math.abs(lp.Y) > h.Y or math.abs(lp.Z) > h.Z then return end -- not on this rock
	local oreId = vein:GetAttribute("Ore")
	local best = S.findPickaxe(player, oreId)
	if not best then stop(player, "Your pickaxe needs repair.") return end
	s.lastHit, s.lastAct = t, t
	-- when the strike happened: the player's own time, trusted only near their usual delay and inside the lag window
	local st = now()
	local times
	if type(ct) == "number" and ct == ct then
		local delay = st - ct
		if delay >= -0.05 and delay <= A.LagWindow then
			if not s.lag then s.lag = math.max(0, delay) end
			if math.abs(delay - s.lag) > J.LagJitter then delay = s.lag + math.clamp(delay - s.lag, -J.LagJitter, J.LagJitter) end
			s.lag = s.lag * 0.8 + math.max(0, delay) * 0.2
			times = { st - delay }
		end
	end
	if not times then -- an older client: the spot test over the whole lag window, never a perfect
		times = {}
		for k = 0, 7 do table.insert(times, st - A.LagWindow * k / 7) end
	end
	local onSpot, spotHit, at = false, nil, st
	for _, spot in ipairs({ s.spot, s.prevSpot }) do
		if spot and not onSpot then
			for _, tt in ipairs(times) do
				if tt >= spot.t0 - 0.05 and (not spot.until_ or tt <= spot.until_) then
					local sp = D.spotAt(spot, tt)
					if (lp - sp).Magnitude <= spot.r + A.Tolerance then onSpot, spotHit, at = true, spot, tt break end
				end
			end
		end
	end
	local power = best.pick.power
	local dmg
	local perfect, crit = false, false
	if onSpot then
		perfect = #times == 1 and D.ringOff(spotHit, at) <= J.Perfect
		crit = s.rng:NextNumber() < D.critChance(S.level(player, "Mining"), D.heatOf(s.combo))
		dmg = power * A.SpotDamage * D.comboMult(s.combo)
		if perfect then dmg *= J.PerfectMult s.perfects += 1 end
		if crit then dmg *= J.CritMult s.crits += 1 end
		s.combo += perfect and J.PerfectCombo or 1
		s.best = math.max(s.best, s.combo)
	else
		dmg = power * A.WeakDamage
		s.combo = 0
	end
	s.lastPerfect = perfect
	s.v.hp = math.max(0, s.v.hp - dmg)
	local dur = S.wear(best.slot, best.def, A.DurPerClick)
	local char = player.Character
	swing(char, point)
	S.fire(player, "SpotHit", vein, onSpot, s.combo, dmg, s.v.hp, s.v.maxHp, dur, stageOf(1 - s.v.hp / s.v.maxHp),
		{ perfect = perfect, crit = crit, heat = D.heatOf(s.combo), at = point })
	if s.v.hp <= 0 then
		breakActive(player, s)
		return
	end
	if onSpot then
		-- the old spot stays valid for the lag window so a late strike still counts
		local old = s.spot
		old.until_ = st + 0.05
		newSpot(s)
		s.prevSpot = old
	end
	if dur <= 0 then stop(player, "Your pickaxe needs repair.") end
end

`, f);
	// the break: yield, every bonus as its own line of the tally
	s = block(s, 'local function breakActive(player, s)', 'function M.hit(', `local function breakActive(player, s) -- [MiningJuice] every bonus is a line of the tally the player watches count up
	local A = C.Mining.Active
	local J = A.Juice
	local vein = s.vein
	local oreId = vein:GetAttribute("Ore")
	local zone = vein:GetAttribute("Zone") or 1
	local level = S.level(player, "Mining")
	local tier = D.heatOf(s.best)
	local H = J.Heat[tier + 1]
	local lines = {}
	local base = s.rng:NextInteger(A.Yield[1], A.Yield[2])
	table.insert(lines, { "Ore", base, "ore" })
	local luck = 0
	local gems = {}
	local tbl = C.Mining.VeinYieldGemTable[zone]
	local function gemRoll()
		if not (tbl and #tbl > 0) then return end
		local w = {}
		for _, e in ipairs(tbl) do
			if level >= C.Ores[e[1]].lvl then w[e[1]] = e[2] end
		end
		if next(w) then
			local g = W.weightedPick(w, s.rng)
			gems[g] = (gems[g] or 0) + 1
		end
	end
	for _ = 1, A.BonusRolls do
		if s.rng:NextNumber() < A.BonusChance then luck += 1 end
		if s.rng:NextNumber() < A.GemChance then gemRoll() end
	end
	if luck > 0 then table.insert(lines, { "Lucky strikes", luck, "luck" }) end
	if H.ore > 0 then table.insert(lines, { H.name .. " heat", H.ore, "heat" }) end
	local fromPerfects = math.floor(s.perfects / J.PerfectsPerOre)
	if fromPerfects > 0 then table.insert(lines, { ("%d perfect strikes"):format(s.perfects), fromPerfects, "perfect" }) end
	if s.lastPerfect and J.FinishOre > 0 then table.insert(lines, { "Perfect finish", J.FinishOre, "perfect" }) end
	if H.gem then gemRoll() end
	local n = 0
	for _, l in ipairs(lines) do n += l[2] end
	local room = S.space(player, "Ore_" .. oreId)
	local got = math.min(n, room)
	if got > 0 then S.add(player, "Ore_" .. oreId, got) end
	local xp = C.Ores[oreId].xp * got * H.xp
	S.addXP(player, "Mining", xp)
	local loot = { { "Ore_" .. oreId, got } }
	for g, k in pairs(gems) do
		local left = S.add(player, "Ore_" .. g, k)
		if k - left > 0 then
			S.addXP(player, "Mining", C.Ores[g].xp * 0.5 * (k - left))
			xp += C.Ores[g].xp * 0.5 * (k - left)
			table.insert(loot, { "Ore_" .. g, k - left })
		end
	end
	if got < n then S.notify(player, "Your pack is full: some ore was left behind.") end
	s.ores += got
	deplete(player, vein, s.v)
	carry[player] = { tier = tier, at = os.clock() }
	S.fire(player, "ActiveBreak", vein, loot, { lines = lines, total = got, xp = xp, heat = tier, best = s.best, perfects = s.perfects, crits = s.crits })
	stop(player, "")
end

`, f);
	// job perks (PR 81): the breakActive above replaces theirs, so their tally lines (Double Strike, First Light) join ours
	if (s.includes('JobPerkService')) {
		s = before(s, '\tlocal n = 0\n\tfor _, l in ipairs(lines) do n += l[2] end\n', '\tdo -- [ElysiumJobPerks] perks add their own lines to the tally\n\t\tlocal sofar = 0\n\t\tfor _, l in ipairs(lines) do sofar += l[2] end\n\t\tfor _, l in ipairs(JOBS.vein(player, sofar, A, s.crits)) do table.insert(lines, l) end\n\tend\n', f);
	}
	return s;
};

P['CraftClient.lua'] = (s, f) => {
	s = after(s, 'local ANIM = require(Craft:WaitForChild("CraftAnim"))\n', 'local JUICE = require(Craft:WaitForChild("MiningJuice")) -- [MiningJuice] how the minigame looks and pays out\n', f);
	// the soft spot: theme colours and a closing ring
	s = block(s, 'local function makeMarker(r)', 'local mg = UI.panel(', 'local function makeMarker(r)\n\treturn JUICE.marker(r) -- [MiningJuice]\nend\n\n-- minigame HUD: hp bar and combo\n', f);
	s = after(s, '\t\t\tactive.marker.CFrame = CFrame.new(wpos)\n', '\t\t\tJUICE.frame(active.marker, active.spot, serverNow(), active.combo) -- [MiningJuice]\n', f);
	if (s.includes('RunService:BindToRenderStep("ElysiumMiningShake",')) {
		// newer client: the shake has its own render steps; the minigame camera runs between Roblox's camera and the shake
		s = before(s, 'RunService:BindToRenderStep("ElysiumMiningShake",', '-- [MiningJuice] the framed camera and its kicks: after Roblox\'s camera, before the shake\nRunService:BindToRenderStep("ElysiumMiningJuiceCamera", Enum.RenderPriority.Camera.Value + 3, function(dt) JUICE.camera(dt) end)\n\n', f);
	} else {
		s = before(s, '\tif camShake > 0 then\n\t\tlocal cam = workspace.CurrentCamera', '\tJUICE.camera(dt) -- [MiningJuice]\n', f);
	}
	s = rep(s, 'hl.FillColor = Color3.fromHex("#ffe3a0")', 'hl.FillColor = UI.Color.Ink -- [MiningJuice] no gold', f);
	// the strike carries its own time (the server checks it)
	s = rep(s, 'craftEvent:FireServer("MineHit", vein, point)', 'craftEvent:FireServer("MineHit", vein, point, serverNow()) -- [MiningJuice]', f);
	// heat meter next to the vein's bar
	s = rep(s, 'local function setActiveHUD()\n\tif not active then\n', 'local function setActiveHUD()\n\tJUICE.hud(active) -- [MiningJuice]\n\tif not active then\n', f);
	// the event handler takes one more argument
	s = rep(s, 'craftEvent.OnClientEvent:Connect(function(kind, a, b, c, d, e, f, g, h)', 'craftEvent.OnClientEvent:Connect(function(kind, a, b, c, d, e, f, g, h, i)', f);
	s = rep(s, '\t\tlocal vein, onSpot, combo, dmg, hp, maxHp, dur, stage = a, b, c, d, e, f, g, h\n',
		'\t\tlocal vein, onSpot, combo, dmg, hp, maxHp, dur, stage = a, b, c, d, e, f, g, h\n\t\tif typeof(vein) == "Instance" then JUICE.hit(vein, (type(i) == "table" and i.at) or (active and active.marker and active.marker.Position) or (vein.PrimaryPart and vein.PrimaryPart.Position), onSpot, combo, dmg, i) end -- [MiningJuice]\n', f);
	// the break: the tally replaces the plain "+n ore" lines
	s = rep(s, '\telseif kind == "ActiveBreak" then\n\t\tlocal loot = b\n\t\tfor _, l in ipairs(loot or {}) do\n',
		'\telseif kind == "ActiveBreak" then\n\t\tlocal loot = b\n\t\tlocal shown = JUICE.tally(a, loot, c) -- [MiningJuice]\n\t\tfor _, l in ipairs(not shown and loot or {}) do\n', f);
	// a level gained: Mining and Smithing get the ring and the banner
	s = rep(s, '\t\tUI.toast("Level gained", ("%s %d"):format(a, b), nil, "hope")\n',
		'\t\tif not JUICE.levelUp(a, b) then UI.toast("Level gained", ("%s %d"):format(a, b), nil, "hope") end -- [MiningJuice]\n', f);
	return s;
};

fs.mkdirSync(outDir, { recursive: true });
let failed = 0;
for (const [file, fn] of Object.entries(P)) {
	const src = path.join(inDir, file);
	if (!fs.existsSync(src)) { console.log(`skip ${file} (missing)`); continue; }
	let s = fs.readFileSync(src, 'utf8').replace(/\r\n/g, '\n');
	if (s.includes(MARK)) { console.log(`${file}: already patched`); fs.writeFileSync(path.join(outDir, file), s); continue; }
	try { s = fn(s, file); fs.writeFileSync(path.join(outDir, file), s); console.log(`${file}: patched`); }
	catch (e) { failed++; console.log(`${file}: FAILED ${e.message}`); }
}
process.exit(failed ? 1 : 0);
