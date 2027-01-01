-- CraftJuice (ModuleScript, ReplicatedStorage.Craft.CraftJuice) [CraftJuice]
-- The shared feel of the gathering and making jobs: one look for mining, smithing and hunting.
-- Client only. It shows things; it never decides a score or a reward (the server sends those).
--
-- It stands on MiningJuice's pieces, so every job uses the same sparks, ring, camera and banner.
-- Colours follow the house rules: verdigris for good work, tide for multipliers, rose (Masterwork)
-- for criticals, alarm only for trouble, never gold (gold is for Mend and holy magic).
-- VFX rules: no Neon, LightEmission at most 0.3, lights range at most 8 with no shadows,
-- particle counts scaled by the player's Quality attribute (0-3), nothing moves with Reduced Motion.
--
-- Public functions
--   CraftJuice.lock(target)             frame the camera over the shoulder onto a Model (PrimaryPart) or a BasePart
--   CraftJuice.unlock()                 hand the camera back
--   CraftJuice.judge(at, word, kind)    a word that pops at a world position; kind = "perfect" | "good" | "crit" | "miss" | "multi"
--   CraftJuice.ring(at, kind, radius)   the closing-ring burst at a world position, coloured by kind
--   CraftJuice.sparks(at, kind, count)  sparks at a world position (count is scaled by Quality)
--   CraftJuice.punch(strength)          camera kick, 0..1 (1 = a critical)
--   CraftJuice.sound(id, speed, volume) a one-shot sound
--   CraftJuice.tally(parent, spec)      the count-up tally; returns the seconds it takes
--        spec = { subtitle?, lines = { {label, value, kind} ... }, total?, totalLabel?, position?, size? }
--        line kind = "add" (ink) | "perfect" (verdigris) | "mult" (tide) | "crit"/"master" (rose) | "luck" (verdigris)
--   CraftJuice.levelUp(skill, level)    the ring and banner for a level gained (true if shown)
--   CraftJuice.juiceSkill(skill)        let a job's level-ups use the ring and banner (e.g. "Hunting")
--   CraftJuice.color(kind)              the Color3 for a kind above
--   CraftJuice.reduced()                true when the player asked for reduced motion
--   CraftJuice.quality()                the particle Quality, 0..3

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Craft = script.Parent
local MJ = require(Craft:WaitForChild("MiningJuice"))
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local fx = MJ.fx

local CJ = {}

local KIND = { add = "Ink", perfect = "Verdigris", good = "InkSoft", mult = "Tide", crit = "Masterwork", master = "Masterwork", luck = "Verdigris", miss = "Alarm", multi = "Tide" }
function CJ.color(kind)
	local token = KIND[kind or "add"] or "Ink"
	return UI.Color[token] or (token == "Masterwork" and Color3.fromHex("#D9837B")) or UI.Color.Ink
end
CJ.reduced = function() return fx.reduced() end
CJ.quality = function() return fx.quality() end

function CJ.lock(target) return MJ.lock(target) end
function CJ.unlock() return MJ.unlock() end

function CJ.judge(at, word, kind)
	local big = kind == "crit" or kind == "master"
	fx.popup(at, word, CJ.color(kind), big and 34 or 24, big and 3 or 2, big and 1.1 or 0.8)
end

function CJ.ring(at, kind, radius)
	fx.ringBurst(at, CJ.color(kind), radius or 2.5, 0.35)
end

function CJ.sparks(at, kind, count)
	local q = fx.quality()
	if q <= 0 then return end
	fx.sparks(at, CJ.color(kind), math.floor((count or 12) * q / 2 + 0.5), kind == "crit" and 22 or 14)
end

function CJ.punch(strength)
	strength = math.clamp(strength or 0.3, 0, 1.2)
	fx.punch(1.6 * strength, 2.5 * strength)
end

function CJ.sound(id, speed, volume)
	fx.sound(id, nil, speed or 1, volume or 0.5)
end

local TICK = "rbxasset://sounds/clickfast.wav"
local RING = "rbxasset://sounds/electronicpingshort.wav"
local SLAM = "rbxasset://sounds/impact_explosion_03.mp3"
CJ.Sounds = { Tick = TICK, Ring = RING, Slam = SLAM }

-- the Balatro-style count: each line fades in, its number counts up with a tick, the line rings,
-- and the total slams down last. Returns how long it takes, so the caller can flip the grade after.
function CJ.tally(parent, spec)
	local red = fx.reduced()
	local TICKS, LINE = red and 0 or 0.045, red and 0 or 0.14
	local panel = UI.new("Frame", {
		Name = "CraftTally", BackgroundTransparency = 1,
		Position = spec.position or UDim2.fromOffset(0, 0), Size = spec.size or UDim2.new(1, 0, 0, 160), Parent = parent,
	})
	UI.list(panel, 0)
	if spec.subtitle then
		UI.text("HudLabel", spec.subtitle, { LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 18), TextColor3 = UI.Color.InkSoft, Parent = panel })
	end
	local rows = {}
	for i, ln in ipairs(spec.lines or {}) do
		local row = UI.new("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Parent = panel })
		local l = UI.text("HudValue", ln[1], { Size = UDim2.new(0.72, 0, 1, 0), TextColor3 = UI.Color.InkSoft, TextTransparency = 1, Parent = row })
		local v = UI.text("HudValue", "", {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.28, 0, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = CJ.color(ln[3]), Parent = row,
		})
		rows[i] = { l = l, v = v }
	end
	local per = 0
	for _, ln in ipairs(spec.lines or {}) do per += math.clamp(math.abs(ln[2]), 1, 8) * TICKS + LINE end
	if spec.total then per += red and 0 or 0.35 end
	local duration = per + (red and 0 or 0.5)
	task.spawn(function()
		local running = 0
		for i, ln in ipairs(spec.lines or {}) do
			if not panel.Parent then return end
			local r = rows[i]
			fx.tween(r.l, 0.12, { TextTransparency = 0 })
			local n = ln[2]
			local steps = math.clamp(math.abs(n), 1, 8)
			local prefix = (i == 1 or ln[3] == "mult") and "" or "+"
			for k = 1, steps do
				local shown = math.floor(n * k / steps + 0.5)
				r.v.Text = (ln[3] == "mult" and "+" or prefix) .. shown
				fx.tick(running + shown, i)
				task.wait(TICKS)
			end
			running += n
			fx.sound(ln[3] == "master" and SLAM or RING, nil, 0.9 + i * 0.07, ln[3] == "master" and 0.45 or 0.3)
			local s = Instance.new("UIScale")
			s.Scale = red and 1 or 1.3
			s.Parent = r.v
			fx.tween(s, 0.15, { Scale = 1 }, Enum.EasingStyle.Back)
			task.wait(LINE)
		end
		-- the total slams down
		if spec.total and panel.Parent then
			UI.divider({ LayoutOrder = 90, Parent = panel })
			local row = UI.new("Frame", { LayoutOrder = 91, Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Parent = panel })
			UI.text("Judgement", spec.totalLabel or "Score", { Size = UDim2.new(0.5, 0, 1, 0), TextSize = 20, Parent = row })
			local tv = UI.text("Judgement", tostring(spec.total), {
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.5, 0, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Right, Parent = row,
			})
			local s = Instance.new("UIScale")
			s.Scale = red and 1 or 2.2
			s.Parent = tv
			fx.tween(s, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
			fx.sound(SLAM, nil, 0.9 + math.clamp((spec.total or 0) / 100, 0, 1) * 0.3, 0.5)
		end
	end)
	return duration, panel
end

function CJ.juiceSkill(skill) MJ.JuicedSkills[skill] = true end
function CJ.levelUp(skill, level) return MJ.levelUp(skill, level) end

return CJ
