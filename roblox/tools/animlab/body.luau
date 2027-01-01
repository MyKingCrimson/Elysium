-- A stock R15 body made of tables, posed the way CombatClient poses a character
-- (movement * combat, crossfades, carry, left hand on the shaft, weapon roll).
do
	local RSx = function(n) return require({ __mod = n }) end
	local KIN, ANIM, CLIPS, LOCO, MOVESETS, WEAPONS, ACFG, REACT = RSx("Kinematics"), RSx("WeaponAnims"), RSx("Clips"), RSx("Locomotion"), RSx("Movesets"), RSx("WeaponData"), RSx("AnimConfig"), RSx("Reactions")
	local FPS, K = ACFG.FPS, ACFG.Keying
	local ZERO = { 0, 0, 0 }
	local ORDER = { "R", "W", "N", "RS", "RE", "RW", "LS", "LE", "LW", "RH", "RK", "RA", "LH", "LK", "LA" }
	local LEGS = { R = true, RH = true, LH = true, RK = true, LK = true, RA = true, LA = true }
	local UPPER = { W = true, N = true, RS = true, RE = true, RW = true, LS = true, LE = true, LW = true }
	Body = { ORDER = ORDER }
	Body.__index = Body
	local function inst(name)
		local o = { Name = name, kids = {} }
		function o.FindFirstChild(s, n) return s.kids[n] end
		function o.IsA(s, c) return c == s.Class or c == "BasePart" and s.Class == "Part" end
		return o
	end
	function Body.new(weapon, styleId)
		local b = setmetatable({}, Body)
		local rig = KIN.stockRig(1)
		b.char = inst("Char")
		b.root = { CFrame = CFrame.new(0, 3, 0), AssemblyLinearVelocity = Vector3.zero }
		b.joints, b.parts = {}, {}
		for _, key in ipairs(ORDER) do
			local def = KIN.Chain[key]
			local p = inst(def[1]) p.Class = "Part" p.CFrame = CFrame.identity
			b.char.kids[def[1]], b.parts[key] = p, p
			local j = inst(def[2]) j.Class = "Motor6D"
			j.C0, j.C1 = rig.joints[key].p0, rig.joints[key].fix:Inverse()
			j.Part0, j.Part1 = def[3] and b.parts[def[3]] or b.root, p
			j.Transform = CFrame.identity
			p.kids[def[2]], b.joints[key] = j, j
		end
		b.wname, b.wdef = weapon, weapon and WEAPONS[weapon]
		b.set = b.wdef and MOVESETS.forWeapon(b.wdef, styleId)
		if b.wdef and not b.wdef.NoModel then
			local m = inst("EquippedWeapon") m.PrimaryPart = { CFrame = CFrame.identity }
			b.char.kids.EquippedWeapon = m b.grip = m.PrimaryPart
		end
		b.loco, b.t, b.stance = LOCO.new(), 0, "Guard"
		b.shown, b.roll, b.yaw, b.cdrop, b.carryW, b.ikW = {}, 0, 0, 0, 0, 0
		b.rate, b.grounded, b.pos, b.head = 1, true, Vector3.new(0, 3, 0), 0
		b.opts = {}
		return b
	end
	function Body:fade(frames)
		if CLIPS.blendStart then CLIPS.blendStart(self, frames, self.t) return end
		self.snap = {}
		for k, v in pairs(self.shown) do self.snap[k] = { v[1], v[2], v[3] } end
		self.sRoll, self.sYaw, self.sDrop = self.roll, (self.yaw + 180) % 360 - 180, self.cdrop
		self.fT0, self.fDur = self.t, math.max(1, frames) / FPS
	end
	function Body:setStance(s, frames) if s ~= self.stance then self:fade(frames or 10) self.stance = s end end
	function Body:play(clip, move, blend) self:fade(blend or K.BlendIn) self.clip, self.move, self.t0, self.lastMove, self.lastSide = clip, move, self.t, 0, 0 end
	function Body:attack(slot, i)
		local m = MOVESETS.move(self.set, slot, i)
		self:play(MOVESETS.clip(self.wname, self.wdef, self.set, m, self.grade), m)
	end
	function Body:react(name, sec) self:play(REACT.clip(name, sec, (self.set and self.set.Guard) or {}), nil, 4) end
	function Body:stancePose()
		local s = self.set
		if not s then return {} end
		return (self.stance == "Block" and s.Block) or (self.stance == "Idle" and s.Idle) or s.Guard or {}
	end
	-- one frame. vel: flat velocity asked by the player (studs/s)
	function Body:step(dt, vel)
		self.t += dt
		local r, t = self, self.t
		local src, roll, yaw, cdrop, full = self:stancePose(), 0, 0, 0, false
		cdrop = self.set and self.set.Sink and self.set.Sink[self.stance] or 0
		-- crouch (self.low = "free" | "armed" | "guard"): laid over the stance, the hips drop, Locomotion walks the legs
		self.lowSt = self.lowSt or {}
		self.lowW = MODS.LowStances and require({ __mod = "LowStances" }).follow(self.lowSt, self.low and 1 or 0, dt) or 0
		if math.abs(self.lowW) > 0.002 and not self.clip and MODS.LowStances then
			local copy = {}
			for k, v in pairs(src) do copy[k] = { v[1], v[2], v[3] } end
			self.lowHow = self.low or self.lowHow
			cdrop += require({ __mod = "LowStances" }).crouch(copy, self.lowW, self.lowHow, cdrop, self.wdef and (self.wdef.Carry == "shield" and (self.wdef.Reach or 0) > 4 and "shieldspear" or self.wdef.Carry), self.weights and self.weights.move or 0)
			src = copy
		end
		local attacking = false
		if self.clip then
			local f = (t - self.t0) * FPS * self.rate
			if f >= self.clip.len and not self.clip.hold then
				self:fade(self.clip.settle or K.BlendOut) self.clip, self.move = nil, nil
				src = self:stancePose()
			else
				local c = self.clip
				local over = f - c.len
				f = math.min(f, c.len)
				local p, ro, y = CLIPS.sample(c, f, {})
				if over > 0 and CLIPS.breathe then CLIPS.breathe(c, p, over) end
				src, roll, yaw, full = p, ro, y, c.full == true
				cdrop = c.drop and CLIPS.track(c.drop, f) or c.full and 0 or cdrop
				attacking = self.move ~= nil
				if c.move then
					local d = CLIPS.track(c.move, f) - CLIPS.track(c.move, self.lastMove)
					self.lastMove = f
					self.pos += CFrame.Angles(0, self.head, 0).LookVector * d
				end
				if c.side then
					local d = CLIPS.track(c.side, f) - self.lastSide
					self.lastSide += d
					self.pos += CFrame.Angles(0, self.head, 0).RightVector * d
				end
			end
		end
		vel = vel or Vector3.zero
		self.pos += vel * dt
		-- uneven ground: floor(x, z) -> height, normal. The body rides up and down the way a Humanoid does
		if self.floor and self.grounded then
			local h = 3 + self.floor(self.pos.X, self.pos.Z)
			self.pos = Vector3.new(self.pos.X, self.pos.Y + (h - self.pos.Y) * (1 - math.exp(-30 * dt)), self.pos.Z)
		end
		if self.vy then self.pos += Vector3.new(0, self.vy * dt, 0) end
		self.root.CFrame = CFrame.new(self.pos) * CFrame.Angles(0, self.head, 0)
		self.root.AssemblyLinearVelocity = vel + Vector3.new(0, self.vy or 0, 0)
		local w = self.wdef
		local relaxed = self.stance == "Idle"
		local carryClass = w and w.Carry ~= "none" and w.Carry or nil
		local wantCarry = carryClass and not self.clip and (relaxed or self.sprinting) and not self.low
		local o = self.opts
		if self.floor then o.ground = o.ground or function(x, z, y) local h, n = self.floor(x, z) return h + 3 - y, n end end
		o.armed = (not w and "none") or ((not relaxed) and (w.LeftHand or w.OffHand or (self.set and self.set.Guard and self.set.Guard.LS)) and "two") or ((w.Class == "fists") and "none") or "one"
		o.hold = carryClass
		o.long = carryClass == "shield" and (w.Reach or 0) > 4 and "shieldspear" or nil
		o.load, o.low = self.load, self.lowW o.carry, o.build, o.parkour, o.lean = wantCarry and carryClass or nil, self.build, self.parkour, self.lean
		if CLIPS.blendApply then self:compose(dt, src, roll, yaw, cdrop, full, attacking, relaxed, wantCarry, carryClass) else
		local pose, drop, weights = LOCO.update(self.loco, dt, self.frame or self.root, self.grounded, o)
		local shown
		if CLIPS.blendApply then
			shown, roll, yaw, cdrop = CLIPS.blendApply(self, src, roll, yaw, cdrop, t)
		else
			if self.snap then
				local k = (t - self.fT0) / self.fDur
				if k >= 1 then self.snap = nil else
					k = k * k * (3 - 2 * k)
					shown = CLIPS.lerpPose(self.snap, src, k, {})
					roll = self.sRoll + (roll - self.sRoll) * k yaw = self.sYaw + (yaw - self.sYaw) * k cdrop = self.sDrop + (cdrop - self.sDrop) * k
				end
			end
			if not self.snap then shown = {} for k, v in pairs(src) do shown[k] = { v[1], v[2], v[3] } end end
		end
		self.shown, self.roll, self.yaw, self.cdrop = shown, roll, yaw, cdrop
		local ct = wantCarry and (weights.travel or weights.move) or 0
		self.carryW += (ct - self.carryW) * (1 - math.exp(-(not weights.dashing and (weights.full or 0) < 0.05 and ACFG.Loco.CarryRate or 9) * dt))
		local carry = self.carryW > 0.01 and LOCO.carryPose(carryClass, weights.run, {}) or nil
		local combatW, moveW = 1 - (weights.full or 0), full and 0 or 1
		local legFade = full and 1 or (1 - math.max(weights.move, weights.air) * (attacking and 0.55 or 1))
		local upperMove = attacking and 0.35 or 1
		for _, key in ipairs(ORDER) do
			local joint = self.joints[key]
			local c = shown[key] or ZERO
			local cx, cy, cz = c[1], c[2], c[3]
			if carry and LOCO.CarryJoints[key] then
				local cp, cw = carry[key] or ZERO, self.carryW
				cx, cy, cz = cx + (cp[1] - cx) * cw, cy + (cp[2] - cy) * cw, cz + (cp[3] - cz) * cw
			end
			local cw = combatW * (LEGS[key] and legFade or 1)
			local combat = ANIM.toJoint(joint, { cx * cw, cy * cw, cz * cw })
			local mv = CFrame.identity
			local mp = pose[key]
			if mp and moveW > 0 then
				local mw = moveW * ((UPPER[key] or key == "R") and upperMove or 1)
				mv = ANIM.toJoint(joint, { mp[1] * mw, mp[2] * mw, mp[3] * mw })
			end
			if key == "R" then
				if yaw ~= 0 then combat = ANIM.toJoint(joint, { 0, yaw * combatW, 0 }) * combat end
				mv = ANIM.offset(joint, Vector3.new(0, -(drop * moveW + cdrop * (self.set and self.set.Sink and legFade or 1)), 0)) * mv
			end
			joint.Transform = mv * combat
		end
		self.weights = weights
		end
		local weights = self.weights
		local wantIK = w and w.LeftHand and self.carryW < 0.5 and not relaxed and not (self.clip and ((self.move and self.move.lhFree) or self.clip.free or self.clip.full)) and (weights.full or 0) < 0.5
		self.ikW += ((wantIK and 1 or 0) - self.ikW) * (1 - math.exp(-14 * dt))
		self:solve()
		if self.ikW > 0.02 and w and w.LeftHand then
			local a, b = ANIM.leftArmIK(self.char, w.LeftHand)
			if a then
				a, b = ANIM.turnToward(self.ikS, a, dt), ANIM.turnToward(self.ikE, b, dt)
				self.ikS, self.ikE = a, b
				self.joints.LS.Transform = self.joints.LS.Transform:Lerp(a, self.ikW)
				self.joints.LE.Transform = self.joints.LE.Transform:Lerp(b, self.ikW)
			end
			self:solve()
		else
			self.ikS, self.ikE = nil, nil
		end
	end
	-- the same steps as CombatClient's frame
	function Body:compose(dt, src, roll, yaw, cdrop, full, attacking, relaxed, wantCarry, carryClass)
		local t, o, set = self.t, self.opts, self.set
		local shown
		shown, roll, yaw, cdrop = CLIPS.blendApply(self, src, roll, yaw, cdrop, t)
		self.fullW = (self.fullW or 0) + ((full and 1 or 0) - (self.fullW or 0)) * (1 - math.exp(-22 * dt))
		if math.abs((full and 1 or 0) - self.fullW) < 0.01 then self.fullW = full and 1 or 0 end
		local lw = self.legW or 0
		o.baseR, o.baseYaw, o.sink, o.feet = shown.R, yaw, cdrop, set and set.Feet and set.Feet[self.stance]
		self.upperMove = (self.upperMove or 1) + ((attacking and 0.35 or 1) - (self.upperMove or 1)) * (1 - math.exp(-22 * dt)) -- as CombatClient
		o.guard, o.quiet, o.upper = self.stance ~= "Idle" and set ~= nil, math.max(lw, self.fullW), self.upperMove
		local pose, drop, weights = LOCO.update(self.loco, dt, self.frame or self.root, self.grounded, o)
		local want = full and 1 or self.clip and 1 - 0.75 * math.max(weights.move, weights.air * 0.3) or 0
		lw += (want - lw) * (1 - math.exp(-16 * dt))
		if math.abs(want - lw) < 0.01 then lw = want end
		self.legW, self.shown = lw, shown
		local ct = wantCarry and (weights.travel or weights.move) or 0
		self.carryW += (ct - self.carryW) * (1 - math.exp(-(not weights.dashing and (weights.full or 0) < 0.05 and ACFG.Loco.CarryRate or 9) * dt))
		local carry = self.carryW > 0.01 and LOCO.carryPose(carryClass, weights.run, {}) or nil
		-- laid over the movement pose: self.over = "fright" | "carrying"
		if self.over and MODS.LowStances then
			local LOW = require({ __mod = "LowStances" })
			self.overW = (self.overW or 0) + (1 - (self.overW or 0)) * (1 - math.exp(-10 * dt))
			self.overT = (self.overT or 0) + dt
			if self.over == "fright" then cdrop += LOW.fright(pose, self.overW, self.overSide, weights.phase, self.overT) else cdrop += LOW.carrying(pose, self.overW, weights.phase) end
		end
		local combatW, moveW = 1 - (weights.full or 0), 1 - self.fullW
		local upperMove = self.upperMove or 1
		for _, key in ipairs(ORDER) do
			local joint = self.joints[key]
			local c = shown[key] or ZERO
			local cx, cy, cz = c[1], c[2], c[3]
			if carry and LOCO.CarryJoints[key] then
				local cp, cw = carry[key] or ZERO, self.carryW
				cx, cy, cz = cx + (cp[1] - cx) * cw, cy + (cp[2] - cy) * cw, cz + (cp[3] - cz) * cw
			end
			local leg = LEGS[key] and key ~= "R"
			local mp = pose[key] or ZERO
			if leg then
				local a = ANIM.toJoint(joint, mp)
				if lw * combatW > 0.001 then a = a:Lerp(ANIM.toJoint(joint, { cx, cy, cz }), lw * combatW) end
				joint.Transform = a
			else
				local combat = ANIM.toJoint(joint, { cx * combatW, cy * combatW, cz * combatW })
				local twist = KIN.Twist[key] and shown[KIN.Twist[key]]
				if twist then combat *= ANIM.toJoint(joint, { 0, twist[1] * combatW, 0 }) end
				local mw = moveW * upperMove
				local mv = ANIM.toJoint(joint, { mp[1] * mw, mp[2] * mw, mp[3] * mw })
				if key == "R" then
					if yaw ~= 0 then combat = ANIM.toJoint(joint, { 0, yaw * combatW, 0 }) * combat end
					mv = ANIM.offset(joint, Vector3.new(weights.swayX * moveW, -(drop * moveW + cdrop), weights.swayZ * moveW)) * mv
				end
				joint.Transform = mv * combat
			end
		end
		self.roll, self.yaw, self.cdrop, self.weights = roll, yaw, cdrop, weights
		local w = self.wdef
		if KIN.clearArm and self.grip and (not w.LeftHand or w.Carry == "sword") and not NOCLEAR then
			local grip = KIN.shown(w, self.gloveDepth or 1)
			KIN.clearArm(self.joints.RE, self.joints.RW, grip, 1, nil, self, "clearR", dt, self.clip and 0 or (1 - (weights.full or 0)) * (w.LeftHand and self.carryW or 1))
			if w.OffHand and w.OffHand.Kind == "weapon" then KIN.clearArm(self.joints.LE, self.joints.LW, grip, -1, nil, self, "clearL", dt, self.clip and 0 or 1 - (weights.full or 0)) end
		end
		if KIN.clearFloor and self.grip and not NOFLOOR then
			local ground = self.pos.Y - 3
			local back = -CFrame.Angles(0, self.head, 0).LookVector
			local share = self.clip and 0 or KIN.floorShare(w, weights.full or 0, weights.long)
			for _, left in ipairs({ false, true }) do
				if not left or w.OffHand and w.OffHand.Kind == "weapon" then
					KIN.clearFloor(KIN.forearm(self.root, self.joints, left), self.joints[left and "LW" or "RW"], KIN.shown(w, self.gloveDepth or 1), w.Reach, w.Butt or 0.5, ground, back, self, left and "floorL" or "floorR", dt, share, weights.long)
				end
			end
		end
	end
	function Body:solve()
		for _, key in ipairs(ORDER) do
			local j = self.joints[key]
			j.Part1.CFrame = j.Part0.CFrame * j.C0 * j.Transform * j.C1:Inverse()
		end
		local w = self.wdef
		if self.grip then
			local mine = not (self.move and self.move.src == "L")
			self.grip.CFrame = self.parts.RW.CFrame * KIN.shown(w, self.gloveDepth or 1) * CFrame.Angles(0, math.rad((w.GripRoll or 0) + (mine and self.roll or 0)), 0)
			local lw = self.weights
			if lw and (lw.stow or 0) > 0 and lw.stowClass then self.grip.CFrame = LOCO.stowed(lw.stowClass, self.parts.W.CFrame, self.grip.CFrame, lw.stow) end
		end
	end
	-- frame -> flat number list: 15 parts then the weapon (right, left), x y z qw qx qy qz each
	function Body:record()
		local out = {}
		local function put(cf)
			local w, x, y, z = QuatOf(cf)
			for _, n in ipairs({ cf.X, cf.Y, cf.Z, w, x, y, z }) do table.insert(out, string.format("%.4f", n)) end
		end
		for _, key in ipairs(ORDER) do put(self.parts[key].CFrame) end
		put(self.grip and self.grip.CFrame or CFrame.identity)
		local mine = self.move and self.move.src == "L"
		local off = self.wdef and self.wdef.OffHand
		if off and off.Kind == "weapon" then
			put(self.parts.LW.CFrame * KIN.shown(self.wdef, self.gloveDepth or 1) * CFrame.Angles(0, math.rad((self.wdef.GripRoll or 0) + (mine and self.roll or 0)), 0))
		elseif off and off.Kind == "shield" then
			put(self.parts.LE.CFrame * CFrame.new(-0.15, -0.3, 0.3) * CFrame.Angles(math.rad(-134), 0, 0) * CFrame.new(0, 0, -0.5))
		elseif off and off.Kind == "sheath" then put(self.parts.R.CFrame * (self.saya or CFrame.new(-0.8, 0.15, -0.72) * CFrame.Angles(math.rad(121), 0, math.rad(17))))
		else put(CFrame.identity) end
		return "[" .. table.concat(out, ",") .. "]"
	end
end
