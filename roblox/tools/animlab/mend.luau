-- Prints the body movement of the healing spell: caster (left arm, right is the mirror) and the healed player.
-- The arm is solved so that it stays 27 degrees above level and straight ahead while the body moves under it.
local KIN = require({ __mod = "Kinematics" })
local RIG = KIN.stockRig(1)
local V3 = Vector3.new
local caster = { -- seconds, hips, chest, head, sink, held = how much the arm is the spell's
	{ 0, { 0, 0 }, { 0, 0 }, { 0, 0 }, 0, 0, { 0, 0, 0 }, 0 },
	{ 0.14, { -2, -4 }, { -5, -12 }, { 2, 13 }, 0.14, 1, { -14, 0, 14 }, 14 },
	{ 0.55, { 0, -3 }, { 4, -9 }, { 6, 10 }, 0.03, 1, { -24, 0, 20 }, 26 },
	{ 0.84, { 1, -4 }, { 6, -11 }, { 5, 12 }, 0.0, 1, { -28, 0, 22 }, 30 },
	{ 0.94, { -4, -7 }, { -9, -17 }, { 6, 20 }, 0.2, 1, { -36, 0, 26 }, 18 },
	{ 1.2, { -3, -6 }, { -6, -14 }, { 5, 17 }, 0.16, 1, { -30, 0, 22 }, 20 },
	{ 1.65, { -2, -4 }, { -4, -8 }, { 2, 10 }, 0.12, 1, { -18, 0, 16 }, 16 },
	{ 2.0, { -2, 0 }, { -8, 2 }, { -10, -2 }, 0.1, 0, { -6, 0, 8 }, 8 },
	{ 2.35, { 0, 0 }, { 0, 0 }, { 0, 0 }, 0, 0, { 0, 0, 0 }, 0 },
}
local function dir(p) -- where the straight left arm points
	return KIN.part(RIG, p, "LW").UpVector * -1
end
local e = math.rad(27)
local want = V3(0, math.sin(e), -math.cos(e))
print("return {\n\tCaster = { -- t, joints added to the stance; LS/LE/LW are absolute, weight Hold; Drop in studs")
for _, k in ipairs(caster) do
	local p = { R = { k[2][1], k[2][2], 0 }, W = { k[3][1], k[3][2], 0 }, N = { k[4][1], k[4][2], 0 }, LS = { 117, 0, 0 }, LE = { 0, 0, 0 }, LW = { 0, 0, 0 } }
	for _ = 1, 12 do
		local function err() local d = dir(p) - want return d end
		local d0 = err()
		p.LS[1] += 0.5 local a = (err() - d0) / 0.5 p.LS[1] -= 0.5
		p.LS[3] += 0.5 local b = (err() - d0) / 0.5 p.LS[3] -= 0.5
		local aa, bb, ab, ad, bd = a:Dot(a), b:Dot(b), a:Dot(b), a:Dot(d0), b:Dot(d0)
		local det = aa * bb - ab * ab
		p.LS[1] -= (ad * bb - bd * ab) / det p.LS[3] -= (bd * aa - ad * ab) / det
	end
	print(string.format("\t\t{ t = %.2f, R = { %d, %d, 0 }, W = { %d, %d, 0 }, N = { %d, %d, 0 }, RS = { %d, 0, %d }, RE = { %d, 0, 0 }, LS = { %.1f, 0, %.1f }, Hold = %d, Drop = %.2f }, -- arm %.1f deg up, %.1f aside",
		k[1], k[2][1], k[2][2], k[3][1], k[3][2], k[4][1], k[4][2], k[7][1], k[7][3], k[8], p.LS[1], p.LS[3], k[6], k[5], math.deg(math.asin(dir(p).Y)), math.deg(math.atan2(dir(p).X, -dir(p).Z))))
end
print([[	},
	Healed = { -- t, everything added to the stance; Drop in studs
		{ t = 1.10, W = { 0, 0, 0 }, N = { 0, 0, 0 }, RS = { 0, 0, 0 }, LS = { 0, 0, 0 }, RE = { 0, 0, 0 }, LE = { 0, 0, 0 }, Drop = 0 },
		{ t = 1.20, W = { -5, 0, 0 }, N = { -8, 0, 0 }, RS = { 8, 0, -4 }, LS = { 8, 0, 4 }, RE = { 14, 0, 0 }, LE = { 14, 0, 0 }, Drop = 0.10 }, -- the strands land
		{ t = 1.42, W = { 8, 0, 0 }, N = { 12, 0, 0 }, RS = { -14, 0, 12 }, LS = { -14, 0, -12 }, RE = { 8, 0, 0 }, LE = { 8, 0, 0 }, Drop = 0 }, -- a breath, chest open
		{ t = 1.75, W = { 4, 0, 0 }, N = { 3, 0, 0 }, RS = { -8, 0, 8 }, LS = { -8, 0, -8 }, RE = { 10, 0, 0 }, LE = { 10, 0, 0 }, Drop = 0.05 }, -- held while the stitches run
		{ t = 2.08, W = { -4, 0, 0 }, N = { -5, 0, 0 }, RS = { 2, 0, 3 }, LS = { 2, 0, -3 }, RE = { 8, 0, 0 }, LE = { 8, 0, 0 }, Drop = 0.11 }, -- breath let go
		{ t = 2.32, W = { 5, 0, 0 }, N = { 6, 0, 0 }, RS = { -9, 0, 7 }, LS = { -9, 0, -7 }, RE = { 0, 0, 0 }, LE = { 0, 0, 0 }, Drop = 0 }, -- the last wound shuts: up to full height
		{ t = 2.75, W = { 0, 0, 0 }, N = { 0, 0, 0 }, RS = { 0, 0, 0 }, LS = { 0, 0, 0 }, RE = { 0, 0, 0 }, LE = { 0, 0, 0 }, Drop = 0 },
	},
}]])
