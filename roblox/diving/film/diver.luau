-- A diver made of tables: DiveMove says how the body moves, SwimPose how it looks, as DiveClient does in the game.
local MOVE, POSE, RULES = require({ __mod = "DiveMove" }), require({ __mod = "SwimPose" }), require({ __mod = "DiveRules" })
local TOJOINT = require({ __mod = "WeaponAnims" }).toJoint
Diver = {}
Diver.__index = Diver
function Diver.new(x, y, z, yaw)
	local d = setmetatable({}, Diver)
	d.body = Body.new(nil)
	d.move, d.pose, d.rules = MOVE.new(), POSE.new(), RULES.new(0)
	d.pose.seed = 3
	d.move.yaw = yaw or 0
	d.pos, d.turn = Vector3.new(x, y, z), 0
	return d
end
function Diver:step(input, env, dt, strain)
	env.y = self.pos.Y
	local yaw = self.move.yaw
	local vx, vy, vz = MOVE.step(self.move, input, env, dt)
	self.pos += Vector3.new(vx, vy, vz) * dt
	local rate = ((self.move.yaw - yaw + math.pi) % (2 * math.pi) - math.pi) / dt
	self.turn += (math.clamp(rate / 2.5, -1, 1) - self.turn) * (1 - math.exp(-5 * dt))
	self:show(dt, math.sqrt(vx * vx + vy * vy + vz * vz), strain or 0, env.stone)
end
function Diver:show(dt, speed, strain, stone, climb)
	local m, b = self.move, self.body
	local p = POSE.update(self.pose, dt, { mode = m.mode, phase = m.phase, speed = speed, turn = self.turn, strain = strain, stone = stone, climb = climb, lift = self.lift })
	b.pos = self.pos
	b.root.CFrame = CFrame.new(self.pos) * CFrame.Angles(0, m.yaw, 0) * CFrame.Angles(-m.pitch, 0, 0) * CFrame.Angles(0, m.roll, 0)
	for _, key in ipairs(b.ORDER) do b.joints[key].Transform = TOJOINT(b.joints[key], p[key]) end
	b:solve()
end
