-- SmithJuice (ModuleScript, ReplicatedStorage.Craft.SmithJuice) [SmithJuice]
-- How the forging minigame looks and feels on a rhythm plan (C.Smithing.Minigame.Rhythm):
-- the beat track with heavy blows, the cooling metal, Temper, Masterstroke, the tally.
-- Client only: the server re-scores every input (D.forgeScore) and rolls the grade.
--
--   SJ.begin(run, part, field)   build the beat track inside the forge field, frame the anvil
--   SJ.key(run, down, t)         the strike key went down / up (Space, click, A, R2)
--   SJ.step(run, t, dt)          every frame of the hammer act
--   SJ.finish(run)               clean up, hand the camera back
--   SJ.tally(parent, res)        the count-up on the end screen; returns its seconds (0 if none)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Craft = script.Parent
local D = require(Craft:WaitForChild("CraftData"))
local C = D.C
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local CJ = require(Craft:WaitForChild("CraftJuice"))
local ANIM = require(Craft:WaitForChild("CraftAnim"))

local SJ = {}
local GATE = 0.12 -- where on the track the beats land (share of its width)
local AHEAD = 1.6 -- seconds of beats shown before the gate

local function R() return C.Smithing.Minigame.Rhythm end
local function H() return C.Smithing.Minigame.Hammer end
local function snd(id, speed, vol) CJ.sound(id, speed, vol) end

local function anvilTop(run)
	local p = run.piece or run.part
	if not p then return nil end
	return p.Position + Vector3.new(0, 0.4, 0)
end

function SJ.begin(run, part, field)
	local sj = { pips = {}, streak = 0, best = 0, temp = nil, holdBeat = nil, downAt = nil, hits = 0 }
	run.sj = sj
	local track = UI.new("Frame", { Name = "BeatTrack", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, Visible = false, Parent = field })
	sj.track = track
	-- the gate: where each blow lands
	local gate = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(GATE, 0), Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = UI.Color.Ink, BorderSizePixel = 0, Parent = track })
	sj.gate = gate
	-- the metal's heat along the top edge, with the dull zone marked
	local gauge = UI.new("Frame", { Position = UDim2.new(0, 0, 0, -12), Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = UI.Color.Panel2 or UI.Color.Surface, BorderSizePixel = 0, Parent = track.Parent })
	gauge.Name = "MetalHeat"
	gauge.Visible = false
	UI.new("Frame", { Size = UDim2.fromScale(R().Dull, 1), BackgroundColor3 = UI.Color.Alarm, BackgroundTransparency = 0.6, BorderSizePixel = 0, Parent = gauge })
	sj.fill = UI.new("Frame", { Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = UI.Color.Ink, BorderSizePixel = 0, Parent = gauge })
	sj.gauge = gauge
	sj.temper = UI.text("HudLabel", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 4), Size = UDim2.fromOffset(200, 18), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = CJ.color("mult"), ZIndex = 3, Parent = track })
	for i, b in ipairs(run.plan.beats) do
		local size = b.heavy and 30 or 18
		local pip = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(1.2, 0.5), Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = b.heavy and UI.Color.Surface or UI.Color.Ink, BorderSizePixel = 0, Visible = false, Parent = track })
		UI.corner(pip, size / 2)
		if b.heavy then
			UI.stroke(pip, CJ.color("mult"), 3)
			-- the hold fills the heavy pip from the centre
			local fill = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0, 0), BackgroundColor3 = CJ.color("mult"), BorderSizePixel = 0, Parent = pip })
			UI.corner(fill, size / 2)
			sj.pips[i] = { f = pip, fill = fill }
		else
			sj.pips[i] = { f = pip }
		end
	end
	if part then CJ.lock(part) end
end

-- the beat a key press is meant for: the first one not yet played that is still in reach
local function beatFor(run, t)
	for i, b in ipairs(run.plan.beats) do
		if not run.sj.pips[i].done and b.t > t - H().Good then return i, b end
	end
	return nil
end

local function markOf(run, i)
	local presses = table.clone(run.presses)
	if run.holding and run.downAt then table.insert(presses, { run.downAt, os.clock() - run.t0 + 1 }) end
	local _, marks = D.hammerScore(run.plan, run.hits, presses)
	return marks[i]
end

local WORD = { perfect = "PERFECT", good = "GOOD", weak = "WEAK BLOW", dull = "DULL", miss = "MISS" }
local function feedback(run, i, b)
	local sj = run.sj
	local mark = markOf(run, i) or "miss"
	local pip = sj.pips[i]
	pip.done, pip.mark = true, mark
	local at = anvilTop(run)
	local master = mark == "perfect" and b.ms
	if mark == "perfect" then
		sj.streak += 1
		sj.best = math.max(sj.best, sj.streak)
	else
		sj.streak = 0
	end
	local kind = master and "master" or (mark == "perfect" and "perfect") or (mark == "good" and "good") or "miss"
	pip.f.BackgroundColor3 = CJ.color(kind)
	CJ.sound(C.Sounds.Hammer, (b.heavy and 1.05 or 1.55) + math.random() * 0.15, b.heavy and 0.6 or 0.45)
	if at then
		if master then
			CJ.judge(at, "MASTERSTROKE", "master")
			CJ.sparks(at, "crit", 30)
			CJ.ring(at, "crit", 4)
			CJ.punch(1)
			snd(CJ.Sounds.Slam, 1.2, 0.5)
		elseif mark == "perfect" then
			CJ.judge(at, b.heavy and "HEAVY" or "PERFECT", "perfect")
			CJ.sparks(at, "perfect", b.heavy and 22 or 14)
			if b.heavy then CJ.ring(at, "perfect", 3) end
			CJ.punch(b.heavy and 0.6 or 0.3)
			snd(CJ.Sounds.Ring, 1 + math.min(sj.streak, 10) * 0.04, 0.3)
		elseif mark == "dull" then
			CJ.judge(at, "DULL", "miss")
			CJ.sparks(at, "good", 3)
		else
			CJ.judge(at, WORD[mark] or "MISS", mark == "good" and "good" or "miss")
			CJ.sparks(at, "good", mark == "good" and 8 or 3)
			CJ.punch(0.15)
		end
	end
	ANIM.tap()
end

function SJ.key(run, down, t)
	local sj = run.sj
	if not sj then return end
	if down then
		local i, b = beatFor(run, t)
		if not i then return end
		if b.heavy and b.t - t <= R().HoldFull + H().Good then
			sj.holdBeat, sj.downAt = i, t -- a heavy blow: it lands on release
			return
		end
		table.insert(run.hits, { t, 0.5 })
		feedback(run, i, b)
	elseif sj.holdBeat then
		local i = sj.holdBeat
		local b = run.plan.beats[i]
		sj.holdBeat = nil
		local held = math.clamp((t - sj.downAt) / R().HoldFull, 0, 1)
		table.insert(run.hits, { t, held })
		feedback(run, i, b)
	end
end

function SJ.step(run, t, dt, holding)
	local sj = run.sj
	if not sj then return end
	sj.track.Visible = true
	local p = run.plan
	-- pips slide in from the right to the gate
	for i, b in ipairs(p.beats) do
		local pip = sj.pips[i]
		local d = b.t - t
		if not pip.done and d < -H().Good then -- went past unplayed
			pip.done, pip.mark = true, "miss"
			pip.f.BackgroundColor3 = CJ.color("miss")
			sj.streak = 0
		end
		pip.f.Visible = d < AHEAD and d > -0.4
		if pip.f.Visible then
			pip.f.Position = UDim2.fromScale(GATE + (1 - GATE) * d / AHEAD, 0.5)
			pip.f.BackgroundTransparency = pip.done and math.clamp(-d / 0.4, 0, 1) or 0
			if pip.fill then
				local h = (sj.holdBeat == i and sj.downAt) and math.clamp((t - sj.downAt) / R().HoldFull, 0, 1) or (pip.done and 1 or 0)
				pip.fill.Size = UDim2.fromScale(h, h)
			end
		end
	end
	-- the metal cools while you work; the bellows (F) bring it back
	if p.heat then
		if not sj.temp then sj.temp = D.heatTemp(p, run.presses, t) end
		sj.temp = math.clamp(sj.temp + (holding and C.Smithing.Minigame.Heat.Rise or -R().Cool) * dt, 0, 1)
		sj.gauge.Visible = true
		sj.fill.Size = UDim2.fromScale(sj.temp, 1)
		local dull = sj.temp < R().Dull
		sj.fill.BackgroundColor3 = dull and UI.Color.Alarm or UI.Color.Ink
		if run.piece then run.piece.Color = Color3.fromHex("#3a2a22"):Lerp(Color3.fromHex("#E9A46A"), sj.temp) end
		run.dullHint = dull
	end
	local temper = D.temperOf(sj.streak)
	sj.temper.Text = temper > 1.0001 and ("Temper x%.2f"):format(temper) or (sj.streak > 0 and ("Streak %d"):format(sj.streak) or "")
end

function SJ.finish(run)
	local sj = run and run.sj
	if not sj then return end
	if sj.track then sj.track:Destroy() end
	if sj.gauge then sj.gauge:Destroy() end
	if sj.temper then sj.temper:Destroy() end
	run.sj = nil
	CJ.unlock()
end

-- the end screen: count the tally the server sent, the total last
function SJ.tally(parent, res)
	local parts = res and res.parts
	if type(parts) ~= "table" or type(parts.tally) ~= "table" or #parts.tally == 0 then return 0 end
	local sub = ("%d perfect  ·  best run %d"):format(parts.perfects or 0, parts.best or 0)
	local seconds = CJ.tally(parent, { subtitle = sub, lines = parts.tally, total = res.score, position = UDim2.fromOffset(24, 64), size = UDim2.new(1, -48, 0, 170) })
	return seconds
end

return SJ
