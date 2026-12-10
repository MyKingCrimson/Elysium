-- Elysium: Ringbearers — procedural weapon animations (shared)
-- Put this ModuleScript in ReplicatedStorage, named "WeaponAnims".
--
-- Angles are degrees in the PARENT part's space (torso for arms, lower torso
-- for the waist, root for the hips):
--   x = pitch: arms/legs swing forward (+) or back (-); waist/root lean back (+) or forward (-)
--   y = twist: + turns to the character's left, - to the right
--   z = roll:  + swings a limb toward the character's right side
-- Joints: RS/RE/RW right shoulder/elbow/wrist, LS/LE left shoulder/elbow,
--         W waist, R root (whole body), RH/LH hips, RK/LK knees.
--
-- Each swing has three keyframes:
--   wind   anticipation, reached by the end of the wind-up
--   hit    the strike, snapped into right as the hit lands
--   follow follow-through overshoot just after the hit
-- Lunge = forward studs/s given to the attacker on the hit.

local A = {}

A.Guard = {
	Dagger = { RS = { 25, 0, 10 }, RE = { 70, 0, 0 }, LS = { 20, 0, -10 }, LE = { 50, 0, 0 }, RH = { 10, 0, 0 }, LH = { -10, 0, 0 } },
	Sword = { RS = { 35, 0, 10 }, RE = { 60, 0, 0 }, RW = { -20, 0, 0 }, LS = { 10, 0, -10 }, LE = { 20, 0, 0 } },
	Spear = { RS = { 40, 0, 15 }, RE = { 55, 0, 0 }, LS = { 70, 0, -5 }, LE = { 40, 0, 0 }, W = { 0, -20, 0 }, RH = { -10, 0, 0 }, LH = { 15, 0, 0 } },
	Greataxe = { RS = { 25, 0, 5 }, RE = { 75, 0, 0 }, LS = { 50, 0, -30 }, LE = { 70, 0, 0 }, W = { 0, -10, 0 } },
}

A.Swings = {
	-- DAGGER: five quick cuts, the fifth is a push kick
	Dagger1 = { lunge = 6,
		wind = { RS = { 80, 0, 50 }, RE = { 70, 0, 0 }, W = { 0, -25, 0 } },
		hit = { RS = { 70, 0, -40 }, RE = { 20, 0, 0 }, W = { 0, 20, 0 } },
		follow = { RS = { 60, 0, -55 }, RE = { 25, 0, 0 }, W = { 0, 28, 0 } } },
	Dagger2 = { lunge = 6,
		wind = { RS = { 80, 0, -40 }, RE = { 85, 0, 0 }, W = { 0, 25, 0 } },
		hit = { RS = { 80, 0, 55 }, RE = { 15, 0, 0 }, W = { 0, -22, 0 } },
		follow = { RS = { 70, 0, 70 }, RE = { 20, 0, 0 }, W = { 0, -30, 0 } } },
	Dagger3 = { lunge = 10,
		wind = { RS = { 45, 0, 15 }, RE = { 120, 0, 0 }, W = { 0, -30, 0 }, RH = { -15, 0, 0 } },
		hit = { RS = { 90, 0, 0 }, RE = { 0, 0, 0 }, W = { -10, 20, 0 }, RH = { 25, 0, 0 }, RK = { -20, 0, 0 } },
		follow = { RS = { 95, 0, -5 }, RE = { 0, 0, 0 }, W = { -12, 25, 0 }, RH = { 25, 0, 0 }, RK = { -20, 0, 0 } } },
	Dagger4 = { lunge = 6,
		wind = { RS = { 20, 0, 45 }, RE = { 40, 0, 0 }, W = { -10, -20, 0 }, RK = { -25, 0, 0 }, LK = { -25, 0, 0 } },
		hit = { RS = { 75, 0, -50 }, RE = { 10, 0, 0 }, W = { -5, 25, 0 } },
		follow = { RS = { 90, 0, -60 }, RE = { 15, 0, 0 }, W = { 0, 30, 0 } } },
	DaggerKick = { lunge = 4, finisher = true,
		wind = { RH = { 70, 0, 0 }, RK = { -100, 0, 0 }, W = { 15, 0, 0 }, RS = { 30, 0, 30 }, RE = { 70, 0, 0 }, LS = { 30, 0, -30 } },
		hit = { RH = { 85, 0, 0 }, RK = { 0, 0, 0 }, W = { 20, 0, 0 }, R = { 10, 0, 0 }, RS = { 20, 0, 40 }, RE = { 60, 0, 0 }, LS = { 20, 0, -40 } },
		follow = { RH = { 80, 0, 0 }, RK = { -10, 0, 0 }, W = { 18, 0, 0 }, R = { 8, 0, 0 }, RS = { 20, 0, 40 }, LS = { 20, 0, -40 } } },
	DaggerHeavy = { lunge = 18,
		wind = { RS = { 40, 0, 20 }, RE = { 130, 0, 0 }, W = { 5, -40, 0 }, RK = { -30, 0, 0 }, LK = { -30, 0, 0 } },
		hit = { RS = { 95, 0, 0 }, RE = { 0, 0, 0 }, W = { -20, 25, 0 }, R = { -10, 0, 0 }, RH = { 40, 0, 0 }, RK = { -30, 0, 0 }, LH = { -20, 0, 0 } },
		follow = { RS = { 100, 0, -5 }, RE = { 0, 0, 0 }, W = { -22, 30, 0 }, R = { -10, 0, 0 }, RH = { 40, 0, 0 }, RK = { -30, 0, 0 }, LH = { -20, 0, 0 } } },

	-- SWORD: diagonal, backhand, rising cut, then a two-handed shove
	Sword1 = { lunge = 8,
		wind = { RS = { 155, 0, 30 }, RE = { 30, 0, 0 }, W = { 0, -35, 0 }, LS = { 20, 0, -20 } },
		hit = { RS = { 40, 0, -50 }, RE = { 10, 0, 0 }, W = { -10, 30, 0 }, RH = { 20, 0, 0 }, RK = { -15, 0, 0 } },
		follow = { RS = { 20, 0, -70 }, RE = { 15, 0, 0 }, W = { -12, 40, 0 }, RH = { 20, 0, 0 }, RK = { -15, 0, 0 } } },
	Sword2 = { lunge = 8,
		wind = { RS = { 90, 0, -60 }, RE = { 70, 0, 0 }, W = { 0, 40, 0 } },
		hit = { RS = { 90, 0, 65 }, RE = { 5, 0, 0 }, W = { 0, -35, 0 } },
		follow = { RS = { 80, 0, 85 }, RE = { 10, 0, 0 }, W = { 0, -45, 0 } } },
	Sword3 = { lunge = 8,
		wind = { RS = { 10, 0, -40 }, RE = { 20, 0, 0 }, W = { -15, 30, 0 }, RK = { -30, 0, 0 }, LK = { -30, 0, 0 } },
		hit = { RS = { 150, 0, 40 }, RE = { 10, 0, 0 }, W = { 5, -30, 0 } },
		follow = { RS = { 170, 0, 50 }, RE = { 10, 0, 0 }, W = { 15, -35, 0 } } },
	SwordShove = { lunge = 16, finisher = true,
		wind = { RS = { 55, 0, 20 }, RE = { 110, 0, 0 }, LS = { 50, 0, 30 }, LE = { 95, 0, 0 }, W = { 5, -45, 0 }, RK = { -20, 0, 0 }, LK = { -20, 0, 0 } },
		hit = { RS = { 90, 0, 0 }, RE = { 0, 0, 0 }, LS = { 90, 0, 20 }, LE = { 10, 0, 0 }, W = { -20, 15, 0 }, R = { -10, 0, 0 }, RH = { 35, 0, 0 }, RK = { -30, 0, 0 } },
		follow = { RS = { 92, 0, 0 }, RE = { 0, 0, 0 }, LS = { 92, 0, 20 }, LE = { 5, 0, 0 }, W = { -22, 18, 0 }, R = { -10, 0, 0 }, RH = { 35, 0, 0 }, RK = { -30, 0, 0 } } },
	SwordHeavy = { lunge = 10,
		wind = { RS = { 175, 0, 10 }, RE = { 70, 0, 0 }, LS = { 165, 0, -20 }, LE = { 70, 0, 0 }, W = { 15, 0, 0 } },
		hit = { RS = { 40, 0, 0 }, RE = { 0, 0, 0 }, LS = { 40, 0, 20 }, LE = { 0, 0, 0 }, W = { -25, 0, 0 }, RH = { 30, 0, 0 }, RK = { -30, 0, 0 } },
		follow = { RS = { 25, 0, 0 }, RE = { 0, 0, 0 }, LS = { 25, 0, 20 }, LE = { 0, 0, 0 }, W = { -30, 0, 0 }, RH = { 30, 0, 0 }, RK = { -30, 0, 0 } } },

	-- SPEAR: two thrusts, a shaft sweep, then a butt-end shove
	Spear1 = { lunge = 10,
		wind = { RS = { 30, 0, 25 }, RE = { 110, 0, 0 }, LS = { 55, 0, -5 }, LE = { 80, 0, 0 }, W = { 0, -30, 0 } },
		hit = { RS = { 85, 0, 5 }, RE = { 5, 0, 0 }, LS = { 85, 0, -15 }, LE = { 25, 0, 0 }, W = { -5, 20, 0 }, RH = { 25, 0, 0 }, RK = { -20, 0, 0 } },
		follow = { RS = { 88, 0, 5 }, RE = { 0, 0, 0 }, LS = { 88, 0, -15 }, LE = { 20, 0, 0 }, W = { -8, 22, 0 }, RH = { 25, 0, 0 }, RK = { -20, 0, 0 } } },
	Spear2 = { lunge = 10,
		wind = { RS = { 60, 0, 25 }, RE = { 120, 0, 0 }, LS = { 70, 0, -5 }, LE = { 90, 0, 0 }, W = { 5, -35, 0 } },
		hit = { RS = { 105, 0, 0 }, RE = { 0, 0, 0 }, LS = { 100, 0, -15 }, LE = { 20, 0, 0 }, W = { -5, 25, 0 } },
		follow = { RS = { 108, 0, 0 }, RE = { 0, 0, 0 }, LS = { 104, 0, -15 }, LE = { 15, 0, 0 }, W = { -8, 28, 0 } } },
	Spear3 = { lunge = 6,
		wind = { RS = { 80, 0, 70 }, RE = { 30, 0, 0 }, LS = { 80, 0, 40 }, LE = { 40, 0, 0 }, W = { 0, -50, 0 } },
		hit = { RS = { 80, 0, -40 }, RE = { 10, 0, 0 }, LS = { 80, 0, -60 }, LE = { 15, 0, 0 }, W = { 0, 45, 0 } },
		follow = { RS = { 75, 0, -55 }, RE = { 10, 0, 0 }, LS = { 75, 0, -75 }, LE = { 15, 0, 0 }, W = { 0, 55, 0 } } },
	SpearShove = { lunge = 16, finisher = true,
		wind = { RS = { 40, 0, 0 }, RE = { 100, 0, 0 }, LS = { 40, 0, -30 }, LE = { 100, 0, 0 }, W = { 5, 30, 0 }, RK = { -20, 0, 0 }, LK = { -20, 0, 0 } },
		hit = { RS = { 75, 0, 0 }, RE = { 10, 0, 0 }, LS = { 75, 0, -10 }, LE = { 10, 0, 0 }, W = { -15, 0, 0 }, R = { -10, 0, 0 }, RH = { 30, 0, 0 }, RK = { -25, 0, 0 } },
		follow = { RS = { 78, 0, 0 }, RE = { 5, 0, 0 }, LS = { 78, 0, -10 }, LE = { 5, 0, 0 }, W = { -18, 0, 0 }, R = { -10, 0, 0 }, RH = { 30, 0, 0 }, RK = { -25, 0, 0 } } },
	SpearHeavy = { lunge = 24,
		wind = { RS = { 30, 0, 30 }, RE = { 130, 0, 0 }, LS = { 50, 0, -10 }, LE = { 90, 0, 0 }, W = { 5, -45, 0 }, RK = { -35, 0, 0 }, LK = { -35, 0, 0 } },
		hit = { RS = { 95, 0, 0 }, RE = { 0, 0, 0 }, LS = { 95, 0, -20 }, LE = { 10, 0, 0 }, W = { -20, 20, 0 }, R = { -10, 0, 0 }, RH = { 45, 0, 0 }, RK = { -15, 0, 0 }, LH = { -25, 0, 0 } },
		follow = { RS = { 98, 0, 0 }, RE = { 0, 0, 0 }, LS = { 98, 0, -20 }, LE = { 5, 0, 0 }, W = { -22, 22, 0 }, R = { -10, 0, 0 }, RH = { 45, 0, 0 }, RK = { -15, 0, 0 }, LH = { -25, 0, 0 } } },

	-- GREATAXE: two big sweeps, an overhead chop, then a haft shove
	Axe1 = { lunge = 6,
		wind = { RS = { 90, 0, 90 }, RE = { 30, 0, 0 }, LS = { 90, 0, 50 }, LE = { 40, 0, 0 }, W = { 0, -60, 0 }, RK = { -15, 0, 0 }, LK = { -15, 0, 0 } },
		hit = { RS = { 85, 0, -40 }, RE = { 10, 0, 0 }, LS = { 85, 0, -70 }, LE = { 15, 0, 0 }, W = { -5, 50, 0 } },
		follow = { RS = { 80, 0, -55 }, RE = { 10, 0, 0 }, LS = { 80, 0, -85 }, LE = { 15, 0, 0 }, W = { -5, 65, 0 } } },
	Axe2 = { lunge = 6,
		wind = { RS = { 90, 0, -50 }, RE = { 30, 0, 0 }, LS = { 90, 0, -80 }, LE = { 40, 0, 0 }, W = { 0, 55, 0 }, RK = { -15, 0, 0 }, LK = { -15, 0, 0 } },
		hit = { RS = { 85, 0, 80 }, RE = { 10, 0, 0 }, LS = { 85, 0, 40 }, LE = { 15, 0, 0 }, W = { -5, -55, 0 } },
		follow = { RS = { 80, 0, 90 }, RE = { 10, 0, 0 }, LS = { 80, 0, 55 }, LE = { 15, 0, 0 }, W = { -5, -65, 0 } } },
	Axe3 = { lunge = 8,
		wind = { RS = { 175, 0, 5 }, RE = { 70, 0, 0 }, LS = { 170, 0, -5 }, LE = { 70, 0, 0 }, W = { 20, 0, 0 } },
		hit = { RS = { 45, 0, 0 }, RE = { 0, 0, 0 }, LS = { 45, 0, 10 }, LE = { 0, 0, 0 }, W = { -30, 0, 0 }, RH = { 30, 0, 0 }, RK = { -40, 0, 0 }, LK = { -20, 0, 0 } },
		follow = { RS = { 35, 0, 0 }, RE = { 0, 0, 0 }, LS = { 35, 0, 10 }, LE = { 0, 0, 0 }, W = { -35, 0, 0 }, RH = { 30, 0, 0 }, RK = { -40, 0, 0 }, LK = { -20, 0, 0 } } },
	AxeShove = { lunge = 14, finisher = true,
		wind = { RS = { 30, 0, 0 }, RE = { 100, 0, 0 }, LS = { 30, 0, -20 }, LE = { 100, 0, 0 }, W = { 5, 40, 0 }, RK = { -20, 0, 0 }, LK = { -20, 0, 0 } },
		hit = { RS = { 70, 0, 0 }, RE = { 10, 0, 0 }, LS = { 70, 0, -10 }, LE = { 10, 0, 0 }, W = { -20, -10, 0 }, R = { -12, 0, 0 }, RH = { 40, 0, 0 }, RK = { -30, 0, 0 } },
		follow = { RS = { 72, 0, 0 }, RE = { 5, 0, 0 }, LS = { 72, 0, -10 }, LE = { 5, 0, 0 }, W = { -22, -12, 0 }, R = { -12, 0, 0 }, RH = { 40, 0, 0 }, RK = { -30, 0, 0 } } },
	AxeHeavy = { lunge = 10,
		wind = { RS = { 180, 0, 0 }, RE = { 90, 0, 0 }, LS = { 175, 0, 0 }, LE = { 90, 0, 0 }, W = { 30, 0, 0 }, RK = { -30, 0, 0 }, LK = { -30, 0, 0 } },
		hit = { RS = { 30, 0, 0 }, RE = { 0, 0, 0 }, LS = { 30, 0, 10 }, LE = { 0, 0, 0 }, W = { -40, 0, 0 }, R = { -10, 0, 0 }, RH = { 40, 0, 0 }, RK = { -50, 0, 0 }, LK = { -20, 0, 0 } },
		follow = { RS = { 20, 0, 0 }, RE = { 0, 0, 0 }, LS = { 20, 0, 10 }, LE = { 0, 0, 0 }, W = { -42, 0, 0 }, R = { -10, 0, 0 }, RH = { 40, 0, 0 }, RK = { -50, 0, 0 }, LK = { -20, 0, 0 } } },
}

A.Joints = {
	RS = { "RightUpperArm", "RightShoulder" }, RE = { "RightLowerArm", "RightElbow" },
	RW = { "RightHand", "RightWrist" }, LS = { "LeftUpperArm", "LeftShoulder" },
	LE = { "LeftLowerArm", "LeftElbow" }, W = { "UpperTorso", "Waist" },
	R = { "LowerTorso", "Root" }, RH = { "RightUpperLeg", "RightHip" },
	LH = { "LeftUpperLeg", "LeftHip" }, RK = { "RightLowerLeg", "RightKnee" },
	LK = { "LeftLowerLeg", "LeftKnee" },
}

-- Builds the rotation for one joint from {x, y, z} degrees in parent space.
-- Shoulders: z sweeps the arm sideways. When the arm is raised forward the
-- sweep turns into a horizontal swing (yaw), when it hangs down it raises the
-- arm out to the side (roll), and in between it blends.
function A.rotation(jointName, angles)
	local x, y, z = math.rad(angles[1]), math.rad(angles[2]), math.rad(angles[3])
	if jointName == "RightShoulder" or jointName == "LeftShoulder" then
		local s = math.clamp(math.sin(x), 0, 1)
		return CFrame.Angles(0, y - z * s, 0) * CFrame.Angles(x, 0, 0) * CFrame.Angles(0, 0, z * (1 - s))
	end
	return CFrame.Angles(x, y, z)
end

-- Turns a parent-space rotation into the joint's own Transform space.
function A.toJoint(joint, angles)
	local r = A.rotation(joint.Name, angles)
	local frame
	if joint:IsA("Motor6D") then
		frame = joint.C0
	elseif joint.Attachment0 then
		frame = joint.Attachment0.CFrame
	else
		return r
	end
	frame = frame.Rotation
	return frame:Inverse() * r * frame
end

return A
