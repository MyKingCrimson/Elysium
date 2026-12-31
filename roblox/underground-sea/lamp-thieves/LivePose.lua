--!strict
--!native
-- Purpose: what every animal that moves live shares: frames, springs, slow wander, and the seven numbers a bone that the client lays on the skeleton.
-- Dependencies: none. No instances.
-- Public: smooth, mix, wander, bend, around, carry, at, way, spring, numbers(rig, frames, out). Axes: x ahead, y left, z out of the back; numbers() gives the game's.
local V, dot, cross, norm = vector.create, vector.dot, vector.cross, vector.normalize
local sin, cos, clamp, sqrt = math.sin, math.cos, math.clamp, math.sqrt
export type Frame = { p: vector, x: vector, y: vector, z: vector }

local function smooth(a: number, b: number, t: number): number
	t = clamp((t - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
local function mix(a: any, b: any, k: number): any
	return a * (1 - k) + b * k
end
-- a slow, never repeating wander between about -1 and 1
local function wander(t: number, seed: number): number
	return 0.5 * sin(t * 0.83 + seed * 1.7) + 0.3 * sin(t * 1.93 + seed * 3.1) + 0.2 * sin(t * 3.71 + seed * 0.7)
end
-- turn a frame: side (about its z), then up (about its y)
local function bend(f: Frame, up: number, side: number): (vector, vector, vector)
	local cs, ss, cu, su = cos(side), sin(side), cos(up), sin(up)
	local x, y = f.x * cs + f.y * ss, f.y * cs - f.x * ss
	return x * cu + f.z * su, y, f.z * cu - x * su
end
local function around(v: vector, axis: vector, a: number): vector
	local c = cos(a)
	return v * c + cross(axis, v) * sin(a) + axis * (dot(axis, v) * (1 - c))
end
-- the turn that carries (ax0, ref0) to (ax, ref), written as the images of the three rest axes
local function carry(p: vector, ax0: vector, ref0: vector, ax: vector, ref: vector): Frame
	local z0 = norm(ref0 - ax0 * dot(ref0, ax0))
	local z1 = norm(ref - ax * dot(ref, ax))
	local y0, y1 = cross(z0, ax0), cross(z1, ax)
	local function image(e: vector): vector
		return ax * dot(ax0, e) + y1 * dot(y0, e) + z1 * dot(z0, e)
	end
	return { p = p, x = image(V(1, 0, 0)), y = image(V(0, 1, 0)), z = image(V(0, 0, 1)) }
end
local function at(f: Frame, o: vector): vector
	return f.p + f.x * o.x + f.y * o.y + f.z * o.z
end
local function way(f: Frame, o: vector): vector
	return f.x * o.x + f.y * o.y + f.z * o.z
end

local function spring(x: any, v: any, want: any, w: any, z: any, dt: number): (any, any)
	v += ((want - x) * w * w - 2 * z * w * v) * dt
	return x + v * dt, v
end

-- seven numbers a bone in the order of rig.names, as LeviathanMotion.pose gives them: the turn against rest in its parent (x, y, z, w), then the travel; the game's axes (right, up, back)
local function numbers(rig: any, F: { [string]: Frame }, out: { number })
	for n, name in rig.names do
		local f: Frame = F[name]
		local parent = rig.parent[n]
		local px, py, pz, o
		if parent == 0 then
			px, py, pz, o = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1), f.p - rig.at[name]
		else
			local pf: Frame = F[rig.names[parent]]
			px, py, pz = pf.x, pf.y, pf.z
			local d = f.p - pf.p
			o = V(dot(d, px), dot(d, py), dot(d, pz)) - (rig.at[name] - rig.at[rig.names[parent]])
		end
		-- turn in the parent, columns = images of ahead, left, up; then into right, up, back
		local function e(u: vector, v: vector): number return dot(u, v) end
		local m00, m10, m20 = e(py, f.y), -e(pz, f.y), e(px, f.y)
		local m01, m11, m21 = -e(py, f.z), e(pz, f.z), -e(px, f.z)
		local m02, m12, m22 = e(py, f.x), -e(pz, f.x), e(px, f.x)
		local x, y, z, w
		local tr = m00 + m11 + m22
		if tr > 0 then
			local s = sqrt(tr + 1) * 2
			w, x, y, z = 0.25 * s, (m21 - m12) / s, (m02 - m20) / s, (m10 - m01) / s
		elseif m00 > m11 and m00 > m22 then
			local s = sqrt(1 + m00 - m11 - m22) * 2
			w, x, y, z = (m21 - m12) / s, 0.25 * s, (m01 + m10) / s, (m02 + m20) / s
		elseif m11 > m22 then
			local s = sqrt(1 + m11 - m00 - m22) * 2
			w, x, y, z = (m02 - m20) / s, (m01 + m10) / s, 0.25 * s, (m12 + m21) / s
		else
			local s = sqrt(1 + m22 - m00 - m11) * 2
			w, x, y, z = (m10 - m01) / s, (m02 + m20) / s, (m12 + m21) / s, 0.25 * s
		end
		local q = (n - 1) * 7
		out[q + 1], out[q + 2], out[q + 3], out[q + 4] = x, y, z, w
		out[q + 5], out[q + 6], out[q + 7] = -o.y, o.z, -o.x
	end
end

return { smooth = smooth, mix = mix, wander = wander, bend = bend, around = around, carry = carry, at = at, way = way, spring = spring, numbers = numbers }
