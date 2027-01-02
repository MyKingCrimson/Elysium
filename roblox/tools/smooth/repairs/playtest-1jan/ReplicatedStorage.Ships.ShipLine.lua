--!strict
-- Purpose: the harpoon's line between two ships, or a ship and a beast: it hangs in a bow while slack, comes up with a jerk when it draws taut, and hums.
-- Dependencies: ShipConfig, ElysiumTheme. Client only; ShipLine.hang is pure maths.
-- Public: ShipLine.tie(id, own, far), .drop(id), .frame(now, sea), .hang(state, gap, now, dt) -> sag, side, jerked, .setQuality(level).

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local Theme = require(game:GetService("ReplicatedStorage"):WaitForChild("ElysiumTheme")) :: any
local Combat = ShipConfig.Combat

local CFG = {
	Wide = 0.38, Segments = 26, -- studs, pieces of the bow it hangs in
	Taut = 0.012, -- share of its length a line under strain still hangs
	Up = 9, Down = 2.6, -- how fast the bow comes out of it and goes back in (1/s)
	Hum = 23, Dies = 2.4, Most = 2.4, PerStud = 0.12, -- radians/s of the hum after a jerk, 1/s it dies with, studs at most, studs for each stud/s the bow came up with
	JerkFrom = 7, -- studs/s
	Range = 900, -- studs from the camera
	Drops = { [0] = 0, 6, 12, 20 }, -- water flung off by a jerk, by quality
}

export type State = { sag: number, hum: number, at: number }

local ShipLine = {}
local quality = 2
local lines: { [number]: any } = {}

-- How deep it hangs in the middle, how far it swings aside, and whether it has just come taut. gap: studs between its two ends.
function ShipLine.hang(s: State, gap: number, now: number, dt: number): (number, number, boolean)
	local length = Combat.LineLength
	-- a rope of this length between ends this far apart hangs about so deep
	local rest = gap < length and math.sqrt(0.375 * length * (length - gap)) or 0
	rest = math.max(rest, gap * CFG.Taut)
	local was = s.sag
	s.sag += (rest - s.sag) * (1 - math.exp(-dt * (rest < s.sag and CFG.Up or CFG.Down)))
	local rise = dt > 0 and (was - s.sag) / dt or 0
	local jerked = false
	if gap > length * 0.985 and rise > CFG.JerkFrom and now - s.at > 0.8 then
		s.hum, s.at, jerked = math.min(rise * CFG.PerStud, CFG.Most), now, true
	end
	local since = now - s.at
	return s.sag, s.hum * math.exp(-CFG.Dies * since) * math.sin(CFG.Hum * since), jerked
end

local function ending(): (BasePart, Attachment)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency = "LineEnd", Vector3.new(0.2, 0.2, 0.2), 1
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	local a = Instance.new("Attachment")
	a.Parent = p
	return p, a
end

-- own, far: give the world places of its two ends; far gives nil when there is nothing there to draw to.
function ShipLine.tie(id: number, own: () -> Vector3, far: () -> Vector3?)
	ShipLine.drop(id)
	local folder = Instance.new("Folder")
	folder.Name = "HarpoonLine"
	local p0, a0 = ending()
	local p1, a1 = ending()
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Width0, beam.Width1, beam.Segments, beam.FaceCamera = CFG.Wide, CFG.Wide, CFG.Segments, true
	beam.Color, beam.LightInfluence = ColorSequence.new(Theme.Color.InkFaint), 1
	beam.Transparency = NumberSequence.new(0)
	local drops = Instance.new("ParticleEmitter")
	drops.Enabled, drops.Texture = false, "rbxasset://textures/particles/sparkles_main.dds"
	drops.Color, drops.LightInfluence = ColorSequence.new(Theme.Color.Ink), 1
	drops.Size, drops.Transparency = NumberSequence.new(0.5, 0.15), NumberSequence.new(0.35, 1)
	drops.Lifetime, drops.Speed, drops.SpreadAngle, drops.Acceleration = NumberRange.new(0.5, 1.1), NumberRange.new(3, 12), Vector2.new(180, 180), Vector3.new(0, -40, 0)
	local middle = ending()
	drops.Parent, beam.Parent = middle, p0
	p0.Parent, p1.Parent, middle.Parent = folder, folder, folder
	folder.Parent = workspace
	lines[id] = { folder = folder, p0 = p0, p1 = p1, a0 = a0, a1 = a1, middle = middle, beam = beam, drops = drops, own = own, far = far, state = { sag = 0, hum = 0, at = -10 }, last = nil }
end

function ShipLine.drop(id: number)
	local l = lines[id]
	if l then
		l.folder:Destroy()
		lines[id] = nil
	end
end

function ShipLine.setQuality(level: number)
	quality = math.clamp(level, 0, 3)
end

local function towards(from: Vector3, to: Vector3): CFrame
	-- a Beam leaves its attachment along the attachment's X axis
	return CFrame.lookAt(from, to) * CFrame.Angles(0, math.pi / 2, 0)
end

-- After the ships are drawn. sea(x, z): the height of the water, on which a slack line lies.
function ShipLine.frame(now: number, sea: (number, number) -> number)
	local lens = workspace.CurrentCamera
	local eye = lens and lens.CFrame.Position or Vector3.zero
	for _, l in lines do
		local a, b = l.own(), l.far()
		local shown = b ~= nil and (a - eye).Magnitude < CFG.Range
		l.beam.Enabled = shown
		if not shown or not b then
			l.last = nil
			continue
		end
		local gap = (b - a).Magnitude
		if gap < 1 then
			continue
		end
		local dt = l.last and math.clamp(now - l.last, 0, 0.1) or 0
		if not l.last then
			l.state.sag = math.sqrt(0.375 * Combat.LineLength * math.max(Combat.LineLength - gap, 0))
		end
		l.last = now
		local sag, side, jerked = ShipLine.hang(l.state, gap, now, dt)
		local mid = (a + b) / 2
		sag = math.min(sag, math.max(mid.Y - sea(mid.X, mid.Z) + 0.4, gap * CFG.Taut))
		local across = (b - a):Cross(Vector3.yAxis)
		local off = Vector3.new(0, -sag * 4 / 3, 0) + (across.Magnitude > 0.1 and across.Unit * side or Vector3.zero)
		local c0, c1 = a:Lerp(b, 1 / 3) + off, a:Lerp(b, 2 / 3) + off
		l.p0.CFrame, l.p1.CFrame = towards(a, c0), towards(b, b + (b - c1))
		l.beam.CurveSize0, l.beam.CurveSize1 = (c0 - a).Magnitude, (b - c1).Magnitude
		if jerked and quality > 0 then
			l.middle.Size, l.middle.CFrame = Vector3.new(0.4, 0.4, gap * 0.6), CFrame.lookAt(mid + Vector3.new(0, -sag, 0), b + Vector3.new(0, -sag, 0))
			l.drops:Emit(CFG.Drops[quality])
		end
	end
end

return ShipLine
