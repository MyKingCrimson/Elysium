--!strict
-- Purpose: the feel of a hunt (words, sparks, sounds, the count) through the jobs' shared CraftJuice, or a plain stand-in until that is installed.
-- Dependencies: ElysiumUI; ReplicatedStorage.Craft.CraftJuice when it is there. Client only, shows things, decides nothing.
-- Public: word(at, text, kind), sparks(at, kind, n), punch(n), sound(name, speed?, volume?), tally(parent, lines, props) -> seconds, color(kind).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local J = {}
local craft = ReplicatedStorage:FindFirstChild("Craft")
local module = craft and craft:FindFirstChild("CraftJuice")
local CJ: any = nil
if module then
	local ok, res = pcall(require, module)
	if ok then
		CJ = res
		CJ.juiceSkill("Hunting") -- level gains wear the jobs' ring and banner
	end
end

-- the design system keeps green and blue for bars: whatever can be read is ink, a masterwork rose, trouble amber
local KIND = { crit = "Masterwork", miss = "Alarm", soft = "InkSoft" }
local SHARED = { crit = "crit", miss = "miss", soft = "good" } -- the same in CraftJuice's words
function J.color(kind: string?): Color3
	return UI.Color[KIND[kind or ""] or "Ink"] or Color3.fromHex("#D9837B") -- the rose of a masterwork
end
local function still(): boolean return UI.Settings.ReducedMotion == true end

local SOUNDS = {
	tick = "rbxasset://sounds/clickfast.wav", ring = "rbxasset://sounds/electronicpingshort.wav", slam = "rbxasset://sounds/impact_explosion_03.mp3",
	draw = "rbxasset://sounds/unsheath.wav", loose = "rbxasset://sounds/swordslash.wav", step = "rbxasset://sounds/action_footsteps_plastic.mp3",
}
function J.sound(name: string, speed: number?, volume: number?)
	local s = Instance.new("Sound")
	s.SoundId, s.PlaybackSpeed, s.Volume = SOUNDS[name] or "", speed or 1, volume or 0.4
	s.Parent = workspace.CurrentCamera
	s:Play()
	Debris:AddItem(s, 3)
end

function J.word(at: Vector3, text: string, kind: string)
	if CJ then return CJ.judge(at, text, SHARED[kind] or "add") end
	local a = Instance.new("Attachment")
	a.WorldPosition = at
	a.Parent = workspace.Terrain
	local b = UI.new("BillboardGui", { Size = UDim2.fromOffset(240, 44), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 140, Adornee = a, Parent = a })
	local t = UI.text("Damage", text, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = J.color(kind), Parent = b })
	UI.halo(t)
	if not still() then UI.tween(b, 0.8, { StudsOffsetWorldSpace = Vector3.new(0, 2, 0) }) end
	task.delay(0.55, function() UI.tween(t, 0.35, { TextTransparency = 1 }) end)
	Debris:AddItem(a, 1)
end
function J.sparks(at: Vector3, kind: string, n: number) if CJ then CJ.sparks(at, kind, n) end end
function J.punch(n: number) if CJ and not still() then CJ.punch(n) end end

-- the count: one line after the other; returns how long that takes
function J.tally(parent: Instance, lines: { { any } }, props: any): number
	if CJ then
		lines = table.clone(lines)
		for i, l in lines do lines[i] = { l[1], l[2], SHARED[l[3]] or "add" } end
		return (CJ.tally(parent, { lines = lines, position = props.Position, size = props.Size }))
	end
	local panel = UI.new("Frame", { Name = "CraftTally", BackgroundTransparency = 1, Position = props.Position, Size = props.Size, Parent = parent })
	UI.list(panel, 0)
	local gap = still() and 0 or 0.17
	for i, l in lines do
		local row = UI.new("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Visible = false, Parent = panel })
		UI.text("HudValue", l[1], { Size = UDim2.new(0.75, 0, 1, 0), TextColor3 = UI.Color.InkSoft, Parent = row })
		UI.text("HudValue", "+" .. tostring(l[2]), { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.25, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = J.color(l[3]), Parent = row })
		task.delay(gap * i, function()
			if not row.Parent then return end
			row.Visible = true
			J.sound("tick", 0.9 + i * 0.07, 0.3)
		end)
	end
	return gap * #lines + 0.2
end

return J
