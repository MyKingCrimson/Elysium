-- Elysium: installer of Combat answers at the press: guard, dodge, feint and critical on your own screen at once, clicks kept, blows turn to where you look
-- Built by roblox/combat/build_weapon_styles.py: do not edit. Runs in Edit mode, uploads nothing, can be run again.
--   MODE "check"    changes nothing: says for every place whether it fits, is already there, or doesn't fit
--   MODE "install"  only if every place fits; keeps a copy of each script first (ServerStorage.WeaponStylesFirstWordBackup)
--   MODE "undo"     takes exactly these changes out again and leaves what others changed since
local MODE = "check"

local PATCHES, NEW, report = {}, {}, {}
table.insert(PATCHES, { path = "ReplicatedStorage.AnimConfig", hunks = {
{ [=[
	SkillCooldown = 6, -- (proposed) seconds between uses of a weapon skill
	AttackMove = 0.4, -- (proposed) share of walk speed you keep while an attack plays (full again once it can be cancelled)
]=], [=[
	SkillCooldown = 6, -- (proposed) seconds between uses of a weapon skill
	KeepFrom = 0.5, -- (proposed) a press made after this share of a blow's startup is kept until you are free, however long that takes
	AnswerWithin = 0.25, -- (proposed) seconds on top of the ping after which something your screen showed by itself is taken back when the server never confirmed it
	StrikeFromGuard = true, -- a click with the guard up lowers it and strikes
	Aim = { Rate = 16, Lock = 4, Pull = 30, Reach = 5, Late = 20 }, -- (proposed) a blow and a guard turn the body to where you look: radians a second; frames before the contact in which it stands; degrees and studs past the weapon within which it goes to the opponent instead; a blow sooner than so many frames takes the direction sent with the press
	AttackMove = 0.4, -- (proposed) share of walk speed you keep while an attack plays (full again once it can be cancelled)
]=] },
{ [=[
	Arc = 0.0, -- a parry covers the front half
}
]=], [=[
	Arc = 0.0, -- a parry covers the front half
	WhiffWalk = 6, -- (proposed) a tapped parry that met nothing: still open to a blow, but the feet are not nailed down
}
]=] }
} })
table.insert(PATCHES, { path = "ServerScriptService.CombatServer", hunks = {
{ [=[
	local s = f.state
	if s == "stunned" or s == "downed" or s == "knockdown" or s == "getup" or s == "dead" or s == "parry" or s == "dash" then
		f.hum.WalkSpeed = s == "downed" and card("crawl", 0, f) or 0 -- [ElysiumBody]
]=], [=[
	local s = f.state
	if s == "parry" then
		f.hum.WalkSpeed = ACFG.Parry.WhiffWalk
	elseif s == "stunned" or s == "downed" or s == "knockdown" or s == "getup" or s == "dead" or s == "dash" then
		f.hum.WalkSpeed = s == "downed" and card("crawl", 0, f) or 0 -- [ElysiumBody]
]=] },
{ [=[
	f.buffered = nil
	if b and now() - b.at <= ACFG.Input.BufferFrames / FPS then
		if b.action == "Block" then
]=], [=[
	f.buffered = nil
	if b and (b.sure or now() - b.at <= ACFG.Input.BufferFrames / FPS) then
		if b.action == "Block" then
]=] },
{ [=[
	local clip, move, look = a.clip, a.move, f.root.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z).Unit
	local path = clip.hit or clip -- a finished clip carries the path that wounds apart from what is shown
]=], [=[
	local clip, move, look = a.clip, a.move, f.root.CFrame.LookVector
	look = a.aim or Vector3.new(look.X, 0, look.Z).Unit
	local path = clip.hit or clip -- a finished clip carries the path that wounds apart from what is shown
]=] },
{ [=[
	local rig = a.rig
	local rootCF = f.root.CFrame
	local reach = (a.wdef.Reach or 3) + 9
]=], [=[
	local rig = a.rig
	local rootCF = if a.aim then CFrame.lookAt(f.root.Position, f.root.Position + look) else f.root.CFrame
	local reach = (a.wdef.Reach or 3) + 9
]=] },
{ [=[
	if kind == "Heavy" and f.blocking and f.state == "idle" and card("stance", false, f) then return false end -- [ElysiumCards]
	if f.state ~= "idle" or f.blocking then
		-- an input made a moment too early is kept and fired when the fighter is free
		if f.player and (attacking(f) or f.state == "dash" or f.state == "parry") then
			f.buffered = { action = kind, at = t }
		end
]=], [=[
	if kind == "Heavy" and f.blocking and f.state == "idle" and card("stance", false, f) then return false end -- [ElysiumCards]
	if f.blocking and f.state == "idle" and f.player and ACFG.Input.StrikeFromGuard
		and not (f.parryPressed and (t - f.parryPressed) * FPS < ACFG.Parry.HoldToBlockFrame) then -- the guard comes down for the blow
		f.blocking, f.parryAt, f.parryPressed = false, nil, nil
		setTell(f, nil)
		send("Guard", f.char, "off")
	end
	if f.state ~= "idle" or f.blocking then
		-- an input made too early is kept and fired when the fighter is free: for a moment, or for as long as it takes once their own blow is well on its way
		if f.player and (f.blocking or attacking(f) or f.state == "dash" or f.state == "parry" or f.state == "stunned") then
			local a = f.atk
			f.buffered = { action = kind, at = t,
				sure = attacking(f) and a ~= nil and not a.simple and (t - a.t0) * FPS * a.rate >= a.clip.marks.HitStart * ACFG.Input.KeepFrom }
		end
]=] },
{ [=[
	}
	f.atk = a
]=], [=[
	}
	if f.saysAim and t - f.saysAimAt < 1.5 and clip.marks.HitStart / rate < ACFG.Input.Aim.Late then a.aim = f.saysAim end -- their turn would get here after the blow
	f.atk = a
]=] },
{ [=[
			updateSpeed(f)
		end
]=], [=[
			updateSpeed(f)
			local b = f.buffered
			if b and b.action == "Dodge" then
				f.buffered = nil
				if not dodge(f, b.fwd, b.side) then f.buffered = b end
			elseif b and b.action == "Block" and f.blockHeld then
				blockStart(f)
			end
			if f.atk ~= a then return end -- out of it
		end
]=] },
{ [=[
	if f.state ~= "idle" then
		if f.player and (attacking(f) or f.state == "dash") then f.buffered = { action = "Block", at = t } end
		return
	end
]=], [=[
	if f.state ~= "idle" then
		-- late in a recovery the guard comes up at once, like a dash; the price is the same
		local b = f.buffered
		local pressed = b and b.action == "Block" and b.at or t
		if f.player and f.state == "recovery" and cancelAttack(f, "guard") then
			noParry = noParry or t - pressed > ACFG.Input.BufferFrames / FPS -- a key held through the blow is no parry
		else
			if f.player and (attacking(f) or f.state == "dash" or f.state == "stunned") then f.buffered = { action = "Block", at = pressed } end
			return
		end
	end
]=] },
{ [=[
	send("Guard", f.char, "off")
	updateSpeed(f)
end

]=], [=[
	send("Guard", f.char, "off")
	updateSpeed(f)
	if f.player and f.buffered and f.state == "idle" then toIdle(f) end -- a click made with the guard still up
end

]=] },
{ [=[
	local cancelling = f.state == "recovery"
	if f.state ~= "idle" and not cancelling then
]=], [=[
	local cancelling = f.state == "recovery"
	if cancelling and f.player and f.atk and not f.atk.simple and attackFrame(f) < f.atk.clip.marks.Cancel then -- kept until the recovery lets go
		f.buffered = { action = "Dodge", at = t, fwd = fwd, side = side, sure = true }
		return false
	end
	if f.state ~= "idle" and not cancelling then
]=] },
{ [=[
local ALOFT = { rig = true, board = true } -- [ElysiumRigging] TraverseService sets these when it has checked them
local function handle(player, action, arg, arg2)
	local f = player.Character and fighters[player.Character]
]=], [=[
local ALOFT = { rig = true, board = true } -- [ElysiumRigging] TraverseService sets these when it has checked them
-- their own screen has shown it already: say that it is not so
local function refuse(player, what) sendTo(player, "Refused", what) end

local function handle(player, action, arg, arg2, aim)
	local f = player.Character and fighters[player.Character]
]=] },
{ [=[
		if type(arg2) == "boolean" then f.saysAir = arg2 end
		attack(f, action)
	elseif action == "HeavyRelease" then
]=], [=[
		if type(arg2) == "boolean" then f.saysAir = arg2 end
		f.saysAim = nil
		if typeof(aim) == "Vector3" and aim.X == aim.X and aim.Z == aim.Z and math.abs(aim.X) < 10 and math.abs(aim.Z) < 10 then
			local flat = Vector3.new(aim.X, 0, aim.Z)
			if flat.Magnitude > 0.1 then f.saysAim, f.saysAimAt = flat.Unit, now() end
		end
		if not attack(f, action) and not f.buffered and not f.lightDue then refuse(player, "Swing") end
	elseif action == "HeavyRelease" then
]=] },
{ [=[
	elseif action == "Feint" then
		if not card("drop", false, f) then feint(f) end -- [ElysiumAbilities]
	elseif action == "JumpCancel" then
]=], [=[
	elseif action == "Feint" then
		if not card("drop", false, f) then -- [ElysiumAbilities]
			local a = f.atk
			feint(f)
			if a and f.atk == a then refuse(player, "Feint") end
		end
	elseif action == "JumpCancel" then
]=] },
{ [=[
		f.blockHeld = true
		card("drop", false, f) -- [ElysiumAbilities]
		if card("guardKey", false, f) then return end -- [ElysiumDeeds] the key struck with the hilt
		blockStart(f)
	elseif action == "BlockEnd" then
]=], [=[
		f.blockHeld = true
		f.lightDue = nil -- the guard instead of the blow that was waiting
		card("drop", false, f) -- [ElysiumAbilities]
		if card("guardKey", false, f) then refuse(player, "Guard") return end -- [ElysiumDeeds] the key struck with the hilt
		blockStart(f)
		if not f.blocking and not f.buffered then refuse(player, "Guard") end
	elseif action == "BlockEnd" then
]=] },
{ [=[
	elseif action == "Dodge" then
		card("drop", false, f) -- [ElysiumAbilities]
		dodge(f, arg, arg2)
	elseif action == "Sprint" then
]=], [=[
	elseif action == "Dodge" then
		f.lightDue = nil
		card("drop", false, f) -- [ElysiumAbilities]
		if not dodge(f, arg, arg2) and not (f.buffered and f.buffered.action == "Dodge") then refuse(player, "Dodge") end
	elseif action == "Sprint" then
]=] },
{ [=[
end
remote.OnServerEvent:Connect(function(player, action, arg, arg2)
	local d = ACFG.Net.SimPing / 2
	if d > 0 then task.delay(d, handle, player, action, arg, arg2) else handle(player, action, arg, arg2) end
end)
]=], [=[
end
remote.OnServerEvent:Connect(function(player, action, arg, arg2, aim)
	local d = ACFG.Net.SimPing / 2
	if d > 0 then task.delay(d, handle, player, action, arg, arg2, aim) else handle(player, action, arg, arg2, aim) end
end)
]=] },
{ [=[
				if f.state == "idle" and not f.blocking then attack(f, "Light") end
			end
			if f.dash then stepDash(f, t, dt) end
]=], [=[
				if f.state == "idle" and not f.blocking then attack(f, "Light") end
			end
			if f.buffered and f.blocking and f.player and f.state == "idle" and not (f.parryPressed and (t - f.parryPressed) * FPS < ACFG.Parry.HoldToBlockFrame) then
				local b = f.buffered -- a click made while the parry was still out
				f.buffered = nil
				if t - b.at <= ACFG.Input.BufferFrames / FPS and b.action ~= "Block" and b.action ~= "Dodge" then attack(f, b.action) end
			end
			if f.dash then stepDash(f, t, dt) end
]=] }
} })
table.insert(PATCHES, { path = "StarterPlayer.StarterPlayerScripts.CombatClient", hunks = {
{ [=[
local GUESS = require(ReplicatedStorage:WaitForChild("TouchGuess"))
local TRAVEL = require(ReplicatedStorage:WaitForChild("TravelCam")) -- the field of view without the wide roaming view on top
]=], [=[
local GUESS = require(ReplicatedStorage:WaitForChild("TouchGuess"))
local FIRST = require(ReplicatedStorage:WaitForChild("FirstWord")) -- what your own screen shows before the server has answered
local OWN: { [string]: any } = { down = false, downAt = 0, refused = false, early = false, parryReady = 0, dodgeReady = 0, skillReady = 0, rung = {} } -- your own keys and clocks
local TRAVEL = require(ReplicatedStorage:WaitForChild("TravelCam")) -- the field of view without the wide roaming view on top
]=] },
{ [=[
		table.insert(p.stops, { who = body.char, frames = frames, at = t })
	end
]=], [=[
		table.insert(p.stops, { who = body.char, frames = frames, at = t })
		OWN.touch(body.char, o, p.move)
	end
]=] },
{ [=[
	local t = clock()
	for char, r in pairs(rigs) do
		local root = char:FindFirstChild("HumanoidRootPart")
]=], [=[
	local t = clock()
	OWN.tick(t)
	for char, r in pairs(rigs) do
		if r.guardMode == "whiff" and not (r.play and r.play.kind == "parry") then r.guardMode = "off" end -- the tapped parry has played out
		local root = char:FindFirstChild("HumanoidRootPart")
]=] },
{ [=[
	local p = r and r.play
	local striking = p and p.kind == "attack" and p.clip.marks and p.clip.marks.HitEnd and frameOf(p, t) < p.clip.marks.HitEnd + RUNOUT.Frames
]=], [=[
	local p = r and r.play
	OWN.aim(char, root, hum, r, p, t, dt)
	local striking = p and p.kind == "attack" and p.clip.marks and p.clip.marks.HitEnd and frameOf(p, t) < p.clip.marks.HitEnd + RUNOUT.Frames
]=] },
{ [=[
	r.set = set
	local p = r.play
]=], [=[
	r.set = set
	if info.slot == "Light" then r.chain = index else r.chain = 0 end
	if char == player.Character then
		if info.slot == "Skill" then OWN.skillReady = clock() + ACFG.Input.SkillCooldown end
		if FIRST.heard("Swing", move.id, clock()) and FIRST.waits("SwingCancel", clock())
			and not (r.play and r.play.predicted and r.play.move == move) then return end -- shown, and already taken back: that word is on its way
	end
	local p = r.play
]=] },
{ [=[
		startAttack(r, move, info.rate, false)
	end
	if info.slot == "Light" then r.chain = index else r.chain = 0 end
end
]=], [=[
		startAttack(r, move, info.rate, false)
		r.play.theirs = true
	end
end
]=] },
{ [=[

handlers.SwingCancel = function(char, why)
	local r = char and rigs[char]
]=], [=[

handlers.SwingCancel = function(char, why, shown)
	if char == player.Character then
		if shown then OWN.left = rigs[char] and rigs[char].play elseif FIRST.heard("SwingCancel", why or "", clock()) then return end
	end
	local r = char and rigs[char]
]=] },
{ [=[

handlers.Guard = function(char, mode)
	if not (char and char.Parent) then return end
	local r = getRig(char)
]=], [=[

handlers.Guard = function(char, mode, shown)
	if not (char and char.Parent) then return end
	local heard = not shown and char == player.Character and FIRST.heard("Guard", mode or "", clock())
	if not shown and char == player.Character then FIRST.forget("SwingCancel") end -- (it would have come before this)
	if not shown and not heard and char == player.Character and mode == "off" then OWN.refused = true end -- a key still down raises nothing until the server does
	if heard then
		local r = rigs[char]
		if FIRST.waits("Guard", clock()) or not r or r.guardMode == mode or (mode == "parry" and r.guardMode == "block") or (mode == "whiff" and r.guardMode == "off") then return end
	end
	local r = getRig(char)
]=] },
{ [=[
	if mode == "parry" then
		r.guardMode = "parry"
		if r.set then play(r, MOVESETS.parryClip(r.set), { kind = "parry", blend = 2 }) end
]=], [=[
	if mode == "parry" then
		r.guardMode, r.parryT0 = "parry", clock()
		if char == player.Character and not shown then -- the server's own: its clocks run from here
			OWN.pressed, OWN.parryReady = r.parryT0, r.parryT0 + (ACFG.Parry.ClipFrames + ACFG.Parry.CooldownFrames) / FPS
		end
		if r.set then play(r, MOVESETS.parryClip(r.set), { kind = "parry", blend = 2 }) end
]=] },
{ [=[
	elseif mode == "whiff" then
		r.guardMode = "whiff" -- the parry clip plays out to its end
		if not r.play then r.guardMode = "off" end
	else
]=], [=[
	elseif mode == "whiff" then
		r.guardMode = "whiff" -- the parry clip plays out to its end, also when it had settled into the block already: nothing can be done until then
		if not r.play and r.set and r.parryT0 then
			play(r, MOVESETS.parryClip(r.set), { kind = "parry", blend = 4, startFrame = (clock() - r.parryT0) * FPS })
		end
	else
]=] },
{ [=[
	local t = clock()
	if ra then
]=], [=[
	local t = clock()
	if a == player.Character then
		FIRST.forget("Guard")
		OWN.parryReady, OWN.pressed, OWN.refused = 0, nil, true -- (the key still held raises no second guard)
	end
	if ra then
]=] },
{ [=[

handlers.Blocked = function(a, b, heavy, stop, touched)
	local pos, dir = midpoint(a, b)
	if pos then
		local off = a:FindFirstChild("OffHandWeapon")
		local wood = off and off:GetAttribute("OffHand") == "shield"
		if not (DEFENCE and DEFENCE.on()) then sparks(pos, dir, wood and ACFG.Sparks.wood or ACFG.Sparks.metal) end
		playSound(wood and ACFG.Sounds.HitWood or ACFG.Sounds.HitMetal, a:FindFirstChild("HumanoidRootPart"), heavy and 0.85 or 1)
	end
]=], [=[

-- your own blow rang at the touch you saw: not a second time at the server's word
function OWN.rang(a, b)
	local at = b == player.Character and OWN.rung[a]
	OWN.rung[a] = nil
	return at and clock() - at < ACFG.Feel.HitStopWait
end

local function ringBlock(a, pos, dir, heavy)
	local off = a:FindFirstChild("OffHandWeapon")
	local wood = off and off:GetAttribute("OffHand") == "shield"
	if not (DEFENCE and DEFENCE.on()) then sparks(pos, dir, wood and ACFG.Sparks.wood or ACFG.Sparks.metal) end
	playSound(wood and ACFG.Sounds.HitWood or ACFG.Sounds.HitMetal, a:FindFirstChild("HumanoidRootPart"), heavy and 0.85 or 1)
end

local function ringHit(a, pos, dir, kind)
	sparks(pos, -dir, ACFG.Sparks.flesh)
	playSound(ACFG.Sounds.HitFlesh, a:FindFirstChild("HumanoidRootPart"), (kind == "light") and 1.15 or 0.9)
end

function OWN.touch(char, o, move)
	local pos, dir = midpoint(char, player.Character)
	if not pos or char:GetAttribute("CombatPhase") == "dash" then return end -- (somebody in a dash is most likely missed)
	OWN.rung[char] = clock()
	if o and o.guardMode ~= "off" then ringBlock(char, pos, dir, move.kind ~= "light") else ringHit(char, pos, dir, move.kind) end
end

handlers.Blocked = function(a, b, heavy, stop, touched)
	local pos, dir = midpoint(a, b)
	if pos and not OWN.rang(a, b) then
		ringBlock(a, pos, dir, heavy)
	end
]=] },
{ [=[
	if pos then
		sparks(pos, -dir, ACFG.Sparks.flesh)
		playSound(ACFG.Sounds.HitFlesh, a:FindFirstChild("HumanoidRootPart"), (info.kind == "light") and 1.15 or 0.9)
		if info.kind == "heavy" or info.kind == "skill" or finisher then
]=], [=[
	if pos then
		if not OWN.rang(a, b) then ringHit(a, pos, dir, info.kind) end
		if info.kind == "heavy" or info.kind == "skill" or finisher then
]=] },
{ [=[
	if not (char and char.Parent) then return end
	local r = getRig(char)
	markCombat(char)
]=], [=[
	if not (char and char.Parent) then return end
	if char == player.Character then FIRST.forget() FIRST.drop() OWN.pressed, OWN.early = nil, false end
	local r = getRig(char)
	markCombat(char)
]=] },
{ [=[

handlers.Dash = function(char, kind, dir, frames, fwd, side)
	if not (char and char.Parent) then return end
	local r = getRig(char)
]=], [=[

handlers.Dash = function(char, kind, dir, frames, fwd, side, shown)
	if not (char and char.Parent) then return end
	if not shown and char == player.Character then
		local heard = FIRST.heard("Dash", kind, clock())
		FIRST.forget("SwingCancel")
		if heard and dashMove then return end
	end
	local r = getRig(char)
]=] },
{ [=[
	if hum then
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end

handlers.Box = function(_, from, to, radius) DEBUG.box(from, to, radius) end
]=], [=[
	if hum then
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end

-- The server says no to what your screen has shown: it blends back, like any other cancel.
handlers.Refused = function(what)
	local char = player.Character
	local r = char and rigs[char]
	if not r then return end
	-- a blow that was left for nothing goes on where it is by now
	local function goOn()
		local p = OWN.left
		OWN.left = nil
		if p and FIRST.waits("SwingCancel", clock()) and not r.play and not dashMove and frameOf(p, clock()) < p.clip.len then
			startFade(r, K.CancelBlend)
			r.play = p
		end
		FIRST.forget("SwingCancel")
	end
	if what == "Guard" then
		OWN.refused = true
		if not FIRST.waits("Guard", clock()) then return end
		FIRST.forget("Guard")
		if r.guardMode ~= "off" then handlers.Guard(char, "off", true) end
		goOn()
	elseif what == "Feint" then
		goOn()
	elseif what == "Dodge" and dashMove and FIRST.waits("Dash", clock()) then
		FIRST.forget("Dash")
		dashMove = nil
		LOCO.dash(r.loco, 1 / FPS, nil, 0, 0)
		goOn()
	elseif what == "Swing" and r.play and r.play.predicted then
		FIRST.forget("Swing")
		stopPlay(r, K.CancelBlend)
	end
end

handlers.Box = function(_, from, to, radius) DEBUG.box(from, to, radius) end
]=] },
{ [=[
---------------------------------------------------------------------------
local function localMove(kind)
]=], [=[
---------------------------------------------------------------------------
-- what the server alone decides; the rest of your own state is known here before its word comes back
local YOURS = { idle = true, windup = true, active = true, recovery = true, parry = true, dash = true }
local function unheld(char) return YOURS[char:GetAttribute("CombatPhase") or "idle"] == true end
-- a late recovery can be left for a guard or a dash
local function leaves(r, char)
	local p = r.play
	if not p or p.letGo then return true end
	return p.kind == "attack" and not p.predicted and p.clip.marks.Cancel ~= nil and frameOf(p, clock()) >= p.clip.marks.Cancel
		and (char:GetAttribute("Resolve") or 100) >= ACFG.Input.CancelCost
end
-- the guard stands as a block: a click may lower it
local function lowers(r)
	return r.guardMode == "block" and ACFG.Input.StrikeFromGuard and not (OWN.pressed and (clock() - OWN.pressed) * FPS < ACFG.Parry.HoldToBlockFrame)
end

local function localMove(kind)
]=] },
{ [=[
	if not (r and r.set and r.wdef and hum and root) then return nil end
	if (char:GetAttribute("CombatPhase") or "idle") ~= "idle" or r.play or r.guardMode ~= "off" then return nil end
	if RIGGING.busy() then return nil end -- [ElysiumRigging] both hands are on the ropes
]=], [=[
	if not (r and r.set and r.wdef and hum and root) then return nil end
	if not unheld(char) or dashMove or (r.play and not r.play.letGo) or (r.guardMode ~= "off" and not lowers(r)) then return nil end
	if RIGGING.busy() then return nil end -- [ElysiumRigging] both hands are on the ropes
]=] },
{ [=[
		if (char:GetAttribute("Resolve") or 100) < (r.wdef.HeavyCost or 15) then return nil end
	else
		return nil -- skills wait for the server (cooldown)
	end
]=], [=[
		if (char:GetAttribute("Resolve") or 100) < (r.wdef.HeavyCost or 15) then return nil end
	elseif not set.Skill or t < OWN.skillReady + 0.1 then
		return nil -- not yet: the server says when
	end
]=] },
{ [=[
	local move = MOVESETS.move(set, slot, index)
	if kind == "Light" and move then -- the server lets the next light blow wait (HitboxData.wait): then it starts when the server says so
]=], [=[
	local move = MOVESETS.move(set, slot, index)
	if kind == "Skill" and move and (char:GetAttribute("Resolve") or 100) < (MOVESETS.attackOf(r.wdef, move).Cost or 0) then return nil end
	if kind == "Light" and move then -- the server lets the next light blow wait (HitboxData.wait): then it starts when the server says so
]=] },
{ [=[

local function act(kind, hold)
	local r, move = localMove(kind)
	if r and move then startAttack(r, move, 1, true) end
	if kind == "Heavy" then heavyDown = hold == true end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	remote:FireServer(kind, hold == true, hum ~= nil and hum.FloorMaterial == Enum.Material.Air)
end
]=], [=[

-- Shows the blow if you are free. The server starts its own from the same press.
local function strike(kind)
	local r, move = localMove(kind)
	if not (r and move) then return false end
	if r.guardMode ~= "off" then
		FIRST.say("Guard", "off", clock())
		OWN.pressed = nil
	end
	FIRST.say("Swing", move.id, clock())
	startAttack(r, move, 1, true)
	return true
end

-- Where you look, flat; the opponent nearest to that line when one is within reach. Nil when something else owns the body.
local function aimOfBody(char, hum, r)
	local cam = workspace.CurrentCamera
	if not (cam and r and r.wdef) or hum.SeatPart or char:GetAttribute("Swim") or char:GetAttribute("Traverse") or char:GetAttribute("Parkour")
		or (PARKOUR and PARKOUR.Local.state) or RIGGING.busy() then return nil end
	local look = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.05 then return nil end
	look = look.Unit
	if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then return look, true end -- shift lock: the body looks there already
	local A, root = ACFG.Input.Aim, char:FindFirstChild("HumanoidRootPart")
	local best, least = look, math.cos(math.rad(A.Pull))
	for other in pairs(rigs) do
		local at = other ~= char and other:FindFirstChild("HumanoidRootPart")
		local to = at and root and (at.Position - root.Position) * Vector3.new(1, 0, 1)
		if to and to.Magnitude > 0.5 and to.Magnitude < (r.wdef.Reach or 3) + A.Reach and to.Unit:Dot(look) > least then
			best, least = to.Unit, to.Unit:Dot(look)
		end
	end
	return best, false
end

-- Each frame, before the body moves: a blow until just before its contact, and a guard as long as it is up, turn the body to where you look.
function OWN.aim(char, root, hum, r, p, t, dt)
	local marks = p and p.kind == "attack" and p.clip.marks
	local frame = marks and frameOf(p, t)
	local held = r ~= nil and not dashMove and (marks and frame < marks.HitEnd or r.guardMode ~= "off" and not marks) and unheld(char)
	local goal, locked
	if held then goal, locked = aimOfBody(char, hum, r) end
	if goal and not locked then
		if hum.AutoRotate then hum.AutoRotate, OWN.turned = false, hum end -- the walk doesn't turn the blow away
		if not marks or frame < marks.HitStart - ACFG.Input.Aim.Lock then
			root.CFrame *= CFrame.Angles(0, FIRST.turn(root.CFrame.LookVector, goal, dt, ACFG.Input.Aim.Rate), 0)
		end
	elseif OWN.turned then
		local free = not (char:GetAttribute("Traverse") or char:GetAttribute("Parkour") or PARKOUR and PARKOUR.Local.state or RIGGING.busy())
		if OWN.turned ~= hum then OWN.turned = nil elseif free then OWN.turned, hum.AutoRotate = nil, true end -- (who holds the body now gives it back first)
	end
end

local function act(kind, hold)
	local char = player.Character
	local r = char and rigs[char]
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if kind == "Heavy" then heavyDown = hold == true end
	FIRST.drop()
	if r and OWN.down and not OWN.refused and r.guardMode == "off" and not (r.play and not r.play.letGo) then OWN.raise(char, r) end -- its turn came first
	OWN.early = false
	if not strike(kind) and r then -- kept, as the server keeps it
		local p = r.play
		local sure = p and p.kind == "attack" and p.clip.marks.HitStart and frameOf(p, clock()) >= p.clip.marks.HitStart * ACFG.Input.KeepFrom
		FIRST.keep({ action = kind, hold = hold, at = clock(), sure = sure == true or not p and r.guardMode == "off" and not dashMove and kind == "Light" and unheld(char) })
	end
	local aim = hum and aimOfBody(char, hum, r)
	remote:FireServer(kind, hold == true, hum ~= nil and hum.FloorMaterial == Enum.Material.Air, aim)
end

-- The guard at the press. Parry or only a block: the same clock as the server's, and the server's word settles it.
function OWN.raise(char, r)
	local t = clock()
	if not r.set or not unheld(char) or dashMove or r.guardMode ~= "off" or not leaves(r, char) or RIGGING.busy() then return end
	if r.play and not r.play.letGo then
		if not OWN.early then return end -- only a press made during this blow leaves it
		FIRST.say("SwingCancel", "guard", t)
		handlers.SwingCancel(char, "guard", true)
	end
	OWN.early = false
	local parry = t - OWN.downAt <= ACFG.Input.BufferFrames / FPS and t >= OWN.parryReady
	OWN.pressed = parry and t or nil
	if parry then OWN.parryReady = t + (ACFG.Parry.ClipFrames + ACFG.Parry.CooldownFrames) / FPS end
	FIRST.say("Guard", parry and "parry" or "block", t)
	handlers.Guard(char, parry and "parry" or "block", true)
end

local function guardDown()
	local char = player.Character
	local r = char and rigs[char]
	OWN.down, OWN.downAt, OWN.refused = true, clock(), false
	FIRST.drop()
	if r then
		markCombat(char)
		OWN.early = r.play ~= nil and r.play.kind == "attack"
		OWN.raise(char, r)
	end
	remote:FireServer("BlockStart")
end

local function guardUp()
	local char = player.Character
	local r = char and rigs[char]
	OWN.down, OWN.early = false, false
	if r and (r.guardMode == "parry" or r.guardMode == "block") then
		local t = clock()
		local mode = OWN.pressed and (t - OWN.pressed) * FPS < ACFG.Parry.HoldToBlockFrame and "whiff" or "off"
		FIRST.say("Guard", mode, t)
		handlers.Guard(char, mode, true)
	end
	OWN.pressed = nil
	remote:FireServer("BlockEnd")
end

-- A feint is a light blow taken back early: gone from your screen at the click.
local function feint()
	local char = player.Character
	local r = char and rigs[char]
	local p = r and r.play
	if p and p.kind == "attack" and p.move.kind == "light" and not p.holdAt and (char:GetAttribute("Resolve") or 100) >= ACFG.Input.FeintCost
		and frameOf(p, clock()) < p.clip.startup * ACFG.Input.FeintUntil - 1 - (p.theirs and (player:GetNetworkPing() + ACFG.Net.SimPing) * FPS or 0) then -- (a blow the server showed first is further along there)
		FIRST.drop()
		FIRST.say("SwingCancel", "feint", clock())
		handlers.SwingCancel(char, "feint", true)
	end
	remote:FireServer("Feint")
end

-- Each frame: what was pressed too early is shown the moment you are free, at the same time as the server does it.
function OWN.tick(t)
	local char = player.Character
	local r = char and rigs[char]
	if not r then return end
	if OWN.char ~= char then OWN.char, OWN.parryReady, OWN.dodgeReady, OWN.skillReady, OWN.rung = char, 0, 0, 0, {} FIRST.forget() FIRST.drop() end
	local allowed = player:GetNetworkPing() + ACFG.Net.SimPing + ACFG.Input.AnswerWithin
	if FIRST.late("Swing", t, allowed) then -- the server never started it
		FIRST.forget("Swing")
		if r.play and r.play.predicted then stopPlay(r, K.CancelBlend) end
	end
	if FIRST.late("Guard", t, allowed) then
		FIRST.forget("Guard")
		if r.guardMode ~= "off" then OWN.refused = true handlers.Guard(char, "off", true) end
	end
	local press = FIRST.press(t) -- the newest press goes first
	if press and strike(press.action) then FIRST.drop() end
	if OWN.down and not OWN.refused and r.guardMode == "off" then OWN.raise(char, r) end
end
]=] },
{ [=[
	remote:FireServer("Dodge", -v.Z, v.X)
end
]=], [=[
	remote:FireServer("Dodge", -v.Z, v.X)
	FIRST.drop()
	-- shown at once, by the server's own rules (CombatServer.dodge); what it refuses it says
	local r, t = rigs[char], clock()
	if not r or t < OWN.dodgeReady or dashMove or not unheld(char) or r.guardMode == "whiff" or not leaves(r, char) or char:GetAttribute("Swim") or RIGGING.busy() then return end
	local fwd, side = -v.Z, v.X
	local mag = math.sqrt(fwd * fwd + side * side)
	if mag < 0.1 then fwd, side = -1, 0 else fwd, side = fwd / mag, side / mag end
	local build = char:GetAttribute("Build")
	local kind = build == "STR" and "charge" or build == "MAG" and "blink" or fwd < -0.5 and "backflip" or sprinting and fwd > 0.5 and "slide" or "roll"
	local def = ACFG.Dash.Kinds[kind]
	local leaving = r.play and not r.play.letGo
	if (char:GetAttribute("Resolve") or 100) < def.cost + (leaving and ACFG.Input.CancelCost or 0) then return end
	if leaving then
		FIRST.say("SwingCancel", "dash", t)
		handlers.SwingCancel(char, "dash", true)
	end
	if r.guardMode ~= "off" then FIRST.say("Guard", "off", t) end
	local look, right = root.CFrame.LookVector, root.CFrame.RightVector
	local dir = Vector3.new(look.X * fwd + right.X * side, 0, look.Z * fwd + right.Z * side)
	OWN.dodgeReady, OWN.pressed = t + ACFG.Dash.Cooldown, nil
	FIRST.say("Dash", kind, t)
	handlers.Dash(char, kind, dir.Magnitude > 0.01 and dir.Unit or -look, def.frames, fwd, side, true)
end
]=] },
{ [=[
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		remote:FireServer("Feint")
	elseif input.KeyCode == Enum.KeyCode.R then
]=], [=[
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		feint()
	elseif input.KeyCode == Enum.KeyCode.R then
]=] },
{ [=[
	elseif input.KeyCode == Enum.KeyCode.F then
		if player.Character then markCombat(player.Character) end
		remote:FireServer("BlockStart")
	elseif input.KeyCode == Enum.KeyCode.Q then
]=], [=[
	elseif input.KeyCode == Enum.KeyCode.F then
		guardDown()
	elseif input.KeyCode == Enum.KeyCode.Q then
]=] },
{ [=[
	if input.KeyCode == Enum.KeyCode.F then
		remote:FireServer("BlockEnd")
	elseif input.KeyCode == Enum.KeyCode.R then
]=], [=[
	if input.KeyCode == Enum.KeyCode.F then
		guardUp()
	elseif input.KeyCode == Enum.KeyCode.R then
]=] },
{ [=[
		act("Heavy", true)
	elseif action == "HeavyRelease" or action == "Feint" then
		if action == "HeavyRelease" then heavyDown = false end
		remote:FireServer(action)
	elseif action == "BlockStart" then
		if player.Character then markCombat(player.Character) end
		remote:FireServer("BlockStart")
	elseif action == "BlockEnd" then
		remote:FireServer("BlockEnd")
	elseif action == "Dodge" then
]=], [=[
		act("Heavy", true)
	elseif action == "HeavyRelease" then
		heavyDown = false
		remote:FireServer(action)
	elseif action == "Feint" then
		feint()
	elseif action == "BlockStart" then
		guardDown()
	elseif action == "BlockEnd" then
		guardUp()
	elseif action == "Dodge" then
]=] }
} })
table.insert(NEW, { path = "ReplicatedStorage.FirstWord", source = [=[
--!strict
-- Purpose: your own screen ahead of the server. Remembers what is already shown, so the server's later word for it is not played twice, and keeps a press made too early.
-- Dependencies: none. It only orders what your client shows: timing, hits and damage stay the server's.
-- Public: say(kind, word, now), heard(kind, word, now) -> boolean, waits(kind, now) -> boolean, late(kind, now, allowed) -> boolean, forget(kind?), keep(press), press(now) -> Press?, drop(), turn(from, to, dt, rate) -> radians

export type Press = { action: string, hold: boolean?, at: number, sure: boolean }
type Said = { word: string, at: number }

local LIFE = 1 -- seconds after which a word that never came is no longer waited for
local FRESH = 10 / 60 -- seconds a press that is not sure counts (AnimConfig.Input.BufferFrames)

local FirstWord = {}
local said: { [string]: { Said } } = {}
local kept: Press? = nil

function FirstWord.say(kind: string, word: string, now: number)
	local list = said[kind] or {}
	said[kind] = list
	table.insert(list, { word = word, at = now })
end

local function fresh(kind: string, now: number): { Said }?
	local list = said[kind]
	while list and list[1] and now - list[1].at > LIFE do table.remove(list, 1) end
	return if list and list[1] then list else nil
end

-- true: this is on screen already. Anything else means the server sees the fight differently: from then on only its words count, until your next press.
function FirstWord.heard(kind: string, word: string, now: number): boolean
	local list = fresh(kind, now)
	if list and list[1].word == word then
		table.remove(list, 1)
		return true
	end
	table.clear(said)
	return false
end

-- something of this kind is on screen that the server has not answered yet
function FirstWord.waits(kind: string, now: number): boolean
	return fresh(kind, now) ~= nil
end

-- a word the server should have answered long ago: it never said it
function FirstWord.late(kind: string, now: number, allowed: number): boolean
	local list = said[kind]
	local first = list and list[1]
	return first ~= nil and now - first.at > allowed
end

function FirstWord.forget(kind: string?)
	if kind then said[kind] = nil else table.clear(said) end
end

-- One press waits at most; a newer one takes its place.
function FirstWord.keep(press: Press) kept = press end
function FirstWord.drop() kept = nil end
function FirstWord.press(now: number): Press?
	if kept and not kept.sure and now - kept.at > FRESH then kept = nil end
	return kept
end

-- How far a body looking along `from` turns this frame to look along `to` (both flat): fast at first, soft at the end.
function FirstWord.turn(from: Vector3, to: Vector3, dt: number, rate: number): number
	local angle = math.atan2(from.Z * to.X - from.X * to.Z, from.X * to.X + from.Z * to.Z)
	return math.clamp(angle * (1 - math.exp(-22 * dt)), -rate * dt, rate * dt)
end

return FirstWord
]=] })
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local BACKUP = "WeaponStylesFirstWordBackup"
local function log(line) table.insert(report, line) print("[WeaponStyles] " .. line) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
-- how often a piece is in a script: 0, 1 or 2 (more than once)
local function times(src, piece)
	local at = string.find(src, piece, 1, true)
	if not at then return 0 end
	return string.find(src, piece, at + 1, true) and 2 or 1, at
end

assert(MODE == "check" or MODE == "install" or MODE == "undo", "MODE is check, install or undo")
assert(not RunService:IsRunning(), "Stop the play test first: this changes the place itself")
local back = MODE == "undo"
local planned, wrong, there, todo = {}, 0, 0, 0
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	if not (s and s:IsA("LuaSourceContainer")) then
		wrong += 1
		log("MISSING script " .. p.path)
		continue
	end
	local src, done = string.gsub(s.Source, "\r\n", "\n"), 0
	for i = 1, #p.hunks do
		local h = p.hunks[back and #p.hunks + 1 - i or i]
		local o = 0 -- a place with two forms (the climbing installer writes the second): the one that stands here counts
		if h[3] and times(src, h[1]) == 0 and times(src, h[2]) == 0 then o = 2 end
		local from, to = h[o + (back and 2 or 1)], h[o + (back and 1 or 2)]
		local n, at = times(src, from)
		if from == to and n == 1 then
			there += 1
		elseif n == 1 then
			src = string.sub(src, 1, at - 1) .. to .. string.sub(src, at + #from)
			done += 1
		elseif n == 0 and times(src, to) == 1 then
			there += 1
		else
			wrong += 1
			log(("DOES NOT FIT: %s, place %d (found %d times): %s"):format(p.path, i, n, string.sub(from, 1, 160)))
		end
	end
	todo += done
	if done > 0 then table.insert(planned, { script = s, source = src, path = p.path, places = done }) end
end
for _, n in ipairs(NEW) do
	if not find(string.match(n.path, "^(.*)%.[^%.]+$")) and not string.find(n.path, "^ReplicatedStorage%.WeaponStyles%.") then
		wrong += 1
		log("MISSING place for " .. n.path)
	end
end
log(("%s: %d places to change in %d scripts, %d already done, %d don't fit, %d modules of its own"):format(MODE, todo, #planned, there, wrong, #NEW))
if MODE == "check" or wrong > 0 then
	log(wrong > 0 and "STOPPED, nothing was changed" or "everything fits, nothing was changed")
	return table.concat(report, "\n")
end

local backup = ServerStorage:FindFirstChild(BACKUP)
if not back then
	if not backup then
		backup = Instance.new("Folder")
		backup.Name = BACKUP
		backup.Parent = ServerStorage
	end
	for _, p in ipairs(planned) do
		if not backup:FindFirstChild(p.path) then
			local copy = p.script:Clone()
			copy.Name = p.path
			if copy:IsA("BaseScript") then copy.Disabled = true end
			copy.Parent = backup
		end
	end
	for _, n in ipairs(NEW) do
		local parentPath, name = string.match(n.path, "^(.*)%.([^%.]+)$")
		local parent = find(parentPath)
		local s = parent:FindFirstChild(name)
		if not s then
			s = Instance.new("ModuleScript")
			s.Name = name
			s.Parent = parent
		end
		s.Source = n.source
	end
end
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("%s: %d places (%d characters)"):format(p.path, p.places, #p.source))
end
if back then -- its own modules last: nobody asks for them any more
	for i = #NEW, 1, -1 do
		local s = find(NEW[i].path)
		if s then s:Destroy() end
	end
end
-- read again what was written
for _, p in ipairs(planned) do assert(p.script.Source == p.source, "not written whole: " .. p.path) end
for _, n in ipairs(NEW) do
	local s = find(n.path)
	assert(back and not s or not back and s and s.Source == n.source, "not written whole: " .. n.path)
end
log(back and "taken out again" or "installed and read back; play it before you save")
return table.concat(report, "\n")
