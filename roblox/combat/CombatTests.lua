-- Elysium: Ringbearers — combat balance and latency checks (Phase 6)
-- ModuleScript in ServerScriptService, named "CombatTests".
--
--   local T = require(game.ServerScriptService.CombatTests)
--   print(T.analyse().text)     -- frame-data analysis, any time (no playtest needed)
--   print(T.live().text)        -- bot fights; only in a running Studio playtest (server side)
--
-- analyse() works from the frame data alone, for round-trip pings of 0 and
-- 150 ms: is every telegraph reactable, is every finisher punishable by
-- every other moveset, does a parry give a riposte, can any chain of hits
-- loop without a gap (infinite combo / stun-lock).
-- live() spawns two fighters per case (ServerStorage.CombatTest) and lets the
-- real server resolve swings against a waiting, blocking, parrying and
-- dodging defender, with and without simulated defender ping.
-- These are simulations: no two human players were involved.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local CFG = require(ReplicatedStorage:WaitForChild("AnimConfig"))
local Movesets = require(ReplicatedStorage:WaitForChild("Movesets"))
local Clips = require(ReplicatedStorage:WaitForChild("Clips"))
local KIN = require(ReplicatedStorage:WaitForChild("Kinematics"))

local T = {}
T.Pings = { 0, 0.150 }
local FPS = CFG.FPS

local function fr(seconds) return seconds * FPS end

-- frames the victim of a clean hit cannot act
local function stunOf(wdef, move)
	if move.knockdown then return fr(CFG.React.Knockdown.fall + CFG.React.Knockdown.lie + CFG.React.Knockdown.getUp) end
	if move.kind == "finisher" or move.knockback then return fr((wdef and wdef.Stun) or 0.6) end
	if move.kind == "light" then return fr(CFG.React.Flinch) end
	return fr(CFG.React.Stagger)
end

local function weaponsBySet()
	local W = require(ReplicatedStorage:WaitForChild("WeaponData"))
	local out = {}
	for name, def in pairs(W) do
		if type(def) == "table" and def.Moveset and not out[def.Moveset] then out[def.Moveset] = def end
	end
	return out, W
end

function T.analyse()
	local res = { rows = {}, issues = {}, notes = {} }
	local lines = {}
	local function issue(s) table.insert(res.issues, s) end
	local bySet, W = weaponsBySet()
	local N = CFG.Net

	for _, p in ipairs(Movesets.validate()) do issue("frame data: " .. p) end

	-- fastest light of every set (what it punishes with)
	local fastest = {}
	for _, id in ipairs(Movesets.Order) do
		local best = 1e9
		for _, m in ipairs(Movesets.Sets[id].Light) do
			if m.kind == "light" then best = math.min(best, m.f[1]) end
		end
		fastest[id] = best
	end
	local slowestPunish = 0
	for _, v in pairs(fastest) do slowestPunish = math.max(slowestPunish, v) end

	for _, ping in ipairs(T.Pings) do
		-- what a defender needs: to see the wind-up (drawn interp late), react, and
		-- have the input count. The server back-dates a defence by the defender's
		-- ping up to DefenderGrace, so only ping beyond the grace costs frames.
		local needComp = fr(N.ReactionTime + N.InterpDelay + math.max(0, ping - N.DefenderGrace))
		local needRaw = fr(N.ReactionTime + ping) -- with no compensation at all
		local unreactable, tight, total, approach = {}, {}, 0, 0
		local punishFail, riposteFail = {}, {}
		for _, id in ipairs(Movesets.Order) do
			local set = Movesets.Sets[id]
			local wdef = bySet[id] or W.Fists
			for _, move in ipairs(Movesets.moves(set)) do
				total += 1
				local su = move.f[1]
				-- lights are answered by holding block or by reading the chain; sprint and
				-- falling attacks are announced by the run-up or the jump before their startup
				local must = move.kind == "heavy" or move.kind == "finisher" or move.kind == "skill"
				if su < needComp then
					if must then table.insert(unreactable, ("%s/%s (%df, needs %.0ff)"):format(id, move.id, su, needComp)) end
					if move.kind == "sprint" or move.kind == "air" then approach += 1 end
				elseif su < needRaw and must then
					table.insert(tight, ("%s/%s"):format(id, move.id))
				end
				-- finisher (and every move's) punish window after a block or a whiff:
				-- from the end of the active frames to the first frame a dash-cancel
				-- gives i-frames. The punisher's swing is seen instantly by its owner;
				-- only the punisher's view of the recovery is late by ping + interp.
				if move.kind == "finisher" then
					local clip = Movesets.clip("test:" .. id, wdef, set, move)
					local window = clip.marks.Cancel - clip.marks.HitEnd + 2 -- +2: dash i-frames start on frame 2
					local late = fr(ping + N.InterpDelay)
					for _, other in ipairs(Movesets.Order) do
						if other ~= id and fastest[other] + late > window then
							table.insert(punishFail, ("%s/%s vs %s (window %.0ff, needs %.0ff)"):format(id, move.id, other, window, fastest[other] + late))
						end
					end
				end
			end
			-- parry: the riposte must land inside the stagger
			local riposte = fastest[id] + fr(ping) -- the parrier learns of the parry one trip late, the swing travels back
			local held = math.max(fr(CFG.Parry.Stagger), fastest[id] + CFG.Parry.RiposteSpare)
			if riposte > held then
				table.insert(riposteFail, ("%s (%.0ff > %.0ff)"):format(id, riposte, held))
			end
		end
		-- a whiffed parry is punishable by every set
		local whiffWindow = CFG.Parry.ClipFrames - CFG.Parry.Window
		local whiffOk = slowestPunish + fr(ping + N.InterpDelay) <= whiffWindow
		table.insert(res.rows, { ping = ping, moves = total, approach = approach, unreactable = unreactable, tight = tight, punishFail = punishFail, riposteFail = riposteFail, whiffOk = whiffOk })
		table.insert(lines, ("PING %3d ms: %d moves. Heavies, finishers and skills not reactable on the wind-up: %d (sprint and falling attacks faster than a reaction, read from the approach instead: " .. approach .. "). Reactable only thanks to back-dating: %d. Finisher match-ups not punishable: %d. Sets without a parry riposte: %d. Whiffed parry punishable by all: %s")
			:format(ping * 1000, total, #unreactable, #tight, #punishFail, #riposteFail, tostring(whiffOk)))
		for _, s in ipairs(unreactable) do issue(("%d ms: not reactable: %s"):format(ping * 1000, s)) end
		for _, s in ipairs(punishFail) do issue(("%d ms: finisher not punishable: %s"):format(ping * 1000, s)) end
		for _, s in ipairs(riposteFail) do issue(("%d ms: no riposte after a parry: %s"):format(ping * 1000, s)) end
		if not whiffOk then issue(("%d ms: a whiffed parry cannot be punished by the slowest light"):format(ping * 1000)) end
	end

	-- stun-locks: a "true link" is a follow-up that lands before the victim
	-- can raise a guard. A loop of true links would be an infinite.
	local links, loops = 0, 0
	local raise = CFG.Block.RaiseFrames
	for _, id in ipairs(Movesets.Order) do
		local set = Movesets.Sets[id]
		local wdef = bySet[id] or W.Fists
		local moves = Movesets.moves(set)
		local link = {}
		local function follow(a, b)
			-- what may legally follow a: the next light of the chain, or any other slot
			if b.slot == "Light" then return (a.slot == "Light" and b.index == a.index % #set.Light + 1) or (a.slot ~= "Light" and b.index == 1) end
			return b.slot ~= "Skill" or a.slot ~= "Skill" -- a skill has a cooldown
		end
		for _, a in ipairs(moves) do
			link[a] = {}
			for _, b in ipairs(moves) do
				if follow(a, b) and b.slot ~= "Air" and b.slot ~= "Sprint" then
					-- best case for the attacker: a lands on its first active frame... worst
					-- for the victim is a landing on its last; b lands on its first.
					local gap = a.f[3] + b.f[1] + (CFG.Feel.HitStop[a.kind] or 0) - stunOf(wdef, a)
					if gap < raise and not a.knockdown then
						table.insert(link[a], b)
						links += 1
						table.insert(res.notes, ("true link %s: %s -> %s (victim free for %.0ff, guard needs %df)"):format(id, a.id, b.id, gap, raise))
					end
				end
			end
		end
		local seen = {}
		local function walk(m, depth, start)
			if depth > #moves then return false end
			for _, nxt in ipairs(link[m]) do
				if nxt == start then return true end
				if not seen[nxt] then
					seen[nxt] = true
					if walk(nxt, depth + 1, start) then return true end
				end
			end
			return false
		end
		for _, m in ipairs(moves) do
			seen = {}
			if walk(m, 1, m) then
				loops += 1
				issue(("stun-lock: %s can loop true links through %s"):format(id, m.id))
				break
			end
		end
	end
	table.insert(lines, ("STUN-LOCK: %d true links (a follow-up the victim cannot guard), %d loops of them. Safety nets: combo guard after %d stuns in %.0f s, %.1f s stagger immunity after a get-up, no reactions while knocked down.")
		:format(links, loops, CFG.React.ComboGuard.hits, CFG.React.ComboGuard.window, CFG.React.StaggerImmunity))
	table.insert(lines, ("ISSUES: %d"):format(#res.issues))
	for _, s in ipairs(res.issues) do table.insert(lines, "  " .. s) end
	for _, s in ipairs(res.notes) do table.insert(lines, "  note: " .. s) end
	res.text = table.concat(lines, "\n")
	return res
end

---------------------------------------------------------------------------
-- Bot fights (running playtest, server side)
---------------------------------------------------------------------------
function T.live(opts)
	opts = opts or {}
	local hook = ServerStorage:FindFirstChild("CombatTest")
	assert(hook, "CombatTests.live needs a running Studio playtest (ServerStorage.CombatTest)")
	local W = require(ReplicatedStorage:WaitForChild("WeaponData"))
	local names = opts.weapons
	if not names then
		names = {}
		for name, def in pairs(W) do
			if type(def) == "table" and def.Moveset then table.insert(names, name) end
		end
		table.sort(names)
	end
	local origin = opts.origin or Vector3.new(0, 60, 0)
	local res = { cases = {}, failed = {} }
	local slot = 0

	local floor = Instance.new("Part")
	floor.Name = "CombatTestFloor"
	floor.Anchored = true
	floor.Size = Vector3.new(420, 2, 620)
	floor.CFrame = CFrame.new(origin + Vector3.new(165, -1, 280))
	floor.Parent = workspace

	local function pair(weapon, defPing, slotName)
		-- every pair gets its own 30-stud cell, so no dash or long weapon reaches a neighbour
		local at = origin + Vector3.new((slot % 12) * 30, 3.2, math.floor(slot / 12) * 30)
		slot += 1
		local def = W[weapon]
		local set = Movesets.forWeapon(def)
		-- stand where the first light reaches comfortably
		local mv = slotName and set[slotName] or set.Light[1]
		local clip = Movesets.clip(weapon, def, set, mv)
		-- the furthest the defender can stand, straight ahead, and still be struck
		local reach, contact = 1.6, clip.marks.HitStart
		do
			local rig, scratch = KIN.stockRig(1), {}
			local function firstHit(d)
				for f = clip.marks.HitStart, clip.marks.HitEnd, 0.125 do
					local pose, roll, yaw, lunge = Clips.sample(clip, f, scratch)
					pose.yaw = yaw
					local base, tip = KIN.striker(rig, pose, def, mv.src, roll)
					pose.yaw = nil
					local z = -d + lunge -- the lunge closes the gap
					if base and KIN.segDist(base, tip, Vector3.new(0, -2.7, z), Vector3.new(0, 2.2, z)) <= 1.0 then return f end
				end
				return nil
			end
			for d = 9, 1.6, -0.2 do
				if firstHit(d) then reach = math.max(1.6, d - 0.6) break end
			end
			contact = firstHit(reach) or contact -- the frame the blow lands at that distance
		end
		local a = hook:Invoke("spawn", at, { weapon = weapon })
		local b = hook:Invoke("spawn", at + Vector3.new(0, 0, -reach), { weapon = "Sword", ping = defPing })
		if not (a and b) then return nil end
		a:PivotTo(CFrame.lookAt(at, at + Vector3.new(0, 0, -1)))
		b:PivotTo(CFrame.lookAt(at + Vector3.new(0, 0, -reach), at))
		return a, b, set, clip, contact
	end
	-- wait until the attacker's clip reaches a frame (plus a delay in seconds)
	local function untilFrame(a, frame, extra)
		for _ = 1, 240 do
			local info = hook:Invoke("info", a)
			if not info or not info.move or info.frame >= frame then break end
			task.wait()
		end
		if extra and extra > 0 then task.wait(extra) end
	end
	local function hp(m) return m:FindFirstChildOfClass("Humanoid").Health end
	local function check(name, ok, detail)
		table.insert(res.cases, { name = name, ok = ok, detail = detail })
		if not ok then table.insert(res.failed, name .. (detail and (": " .. detail) or "")) end
	end

	local threads, done = 0, 0
	local function case(fn)
		threads += 1
		task.spawn(function()
			local ok, err = pcall(fn)
			if not ok then table.insert(res.failed, "error: " .. tostring(err)) end
			done += 1
		end)
	end

	for _, weapon in ipairs(names) do
		for _, ping in ipairs(T.Pings) do
			local tag = ("%s @%dms"):format(weapon, ping * 1000)
			-- 1. a light against a waiting defender connects, inside its active frames
			case(function()
				local a, b, _, clip = pair(weapon, ping)
				if not a then return end
				task.wait(0.6)
				local before = hp(b)
				hook:Invoke("attack", a, "Light")
				local hitFrame
				for _ = 1, 90 do
					task.wait()
					if hp(b) < before then hitFrame = hook:Invoke("info", a).frame break end
				end
				check(tag .. " light hits", hitFrame ~= nil, hitFrame and ("frame %.1f (active %d-%d)"):format(hitFrame, clip.marks.HitStart, clip.marks.HitEnd) or "no hit")
				task.wait(0.4)
				a:Destroy() b:Destroy()
			end)
			-- 2. a held block stops the heavy: chip only, no stun
			case(function()
				local a, b = pair(weapon, ping, "Heavy")
				if not a then return end
				task.wait(0.6)
				hook:Invoke("block", b, true, true)
				task.wait(0.3)
				local before = hp(b)
				hook:Invoke("attack", a, "Heavy")
				task.wait(1.4)
				local info = hook:Invoke("info", b)
				local lost = before - hp(b)
				check(tag .. " heavy blocked", lost < 12 and info.poise < 100, ("lost %.1f hp, poise %.0f"):format(lost, info.poise))
				a:Destroy() b:Destroy()
			end)
			-- 3. a parry pressed as the blow lands (the defender's press reaches the
			--    server one ping late; back-dating must still count it)
			case(function()
				local a, b, _, _, contact = pair(weapon, ping)
				if not a then return end
				task.wait(0.6)
				local before = hp(b)
				hook:Invoke("attack", a, "Light")
				-- the defender presses 4 frames before contact on their own screen
				untilFrame(a, contact - 4, ping)
				hook:Invoke("block", b, true)
				task.wait(0.25)
				local ia = hook:Invoke("info", a)
				check(tag .. " parry", hp(b) >= before - 0.01 and ia.state == "stunned", ("attacker %s, defender lost %.1f"):format(ia.state, before - hp(b)))
				hook:Invoke("block", b, false)
				a:Destroy() b:Destroy()
			end)
			-- 4. a dash through the active frames takes no damage
			case(function()
				local a, b, _, _, contact = pair(weapon, ping)
				if not a then return end
				task.wait(0.6)
				local before = hp(b)
				hook:Invoke("attack", a, "Light")
				untilFrame(a, contact - 8, ping) -- eight frames early: the roll is invulnerable from its 2nd to its 15th frame
				hook:Invoke("dodge", b, 0, 1)
				task.wait(0.6)
				check(tag .. " dodge", hp(b) >= before - 0.01, ("lost %.1f"):format(before - hp(b)))
				a:Destroy() b:Destroy()
			end)
		end
		-- one weapon at a time, so the server keeps its frame rate and timings stay honest
		local t0 = os.clock()
		while done < threads and os.clock() - t0 < 20 do task.wait(0.1) end
	end
	floor:Destroy()
	local pass = 0
	for _, c in ipairs(res.cases) do if c.ok then pass += 1 end end
	local lines = { ("LIVE BOT CHECKS: %d of %d passed"):format(pass, #res.cases) }
	for _, f in ipairs(res.failed) do table.insert(lines, "  FAIL " .. f) end
	res.text = table.concat(lines, "\n")
	return res
end

return T
