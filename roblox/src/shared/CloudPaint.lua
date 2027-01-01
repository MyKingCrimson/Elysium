--!strict
-- Purpose: paints what the night does to a cloud card, from the card's own outline: a thin line of moonlight on its edge, and soft shades inside it.
-- Dependencies: none (pure Luau: math, buffer, coroutine). CloudCards turns the buffers into EditableImages.
-- API: CloudPaint.job(shape, seed) -> Job; CloudPaint.step(job, deadline) -> done; then job.rim and job.shade (RGBA8, white, W x H, the picture in alpha); CloudPaint.CFG.

export type Shape = { w: number, h: number, map: buffer } -- how solid the painted cloud is, 0..255 a point
export type Job = { rim: buffer, shade: buffer, run: thread, deadline: number }

local CFG = {
	W = 256,
	H = 128,
	Rim = {
		Blur = 2, -- pixels: how soft the outline is read; the line is about twice as wide
		Fade = { 0.62, 0.95 }, -- how deep into the cloud (0 outside .. 1 inside) the line starts to go, and is gone
		Up = { 0.51, 0.6 }, -- brightness of an upright side, and what facing straight up adds: the moon hangs above the clouds
	},
	Shade = {
		Blur = 6, -- pixels: how far from the outline the shades keep
		Inside = { 0.55, 1 }, -- how deep into the cloud they begin, and are full
		-- two sets of soft billows, wider than high: noise waves across and down the card, from where to where a billow darkens, its share
		Billows = {
			{ Across = 6, Down = 5, From = -0.02, To = 0.26, Share = 0.6 },
			{ Across = 11, Down = 8, From = 0, To = 0.3, Share = 0.4 },
		},
		Octaves = 2,
	},
}

local CloudPaint = { CFG = CFG }

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function fbm(x: number, y: number, seed: number): number
	local total, amp, norm = 0, 1, 0
	for k = 0, CFG.Shade.Octaves - 1 do
		total += math.noise(x + seed * 17.13, y - seed * 9.71, k * 3.3 + 0.37) * amp
		norm += amp
		amp *= 0.5
		x *= 2
		y *= 2
	end
	return total / norm
end

local W, H = CFG.W, CFG.H

-- The small outline map drawn larger, 0..1.
local function enlarge(shape: Shape, breathe: () -> ()): { number }
	local out = table.create(W * H, 0)
	local w, h, map = shape.w, shape.h, shape.map
	for y = 0, H - 1 do
		local v = math.clamp((y + 0.5) / H * h - 0.5, 0, h - 1)
		local y0 = math.floor(v)
		local y1, fy = math.min(y0 + 1, h - 1), v - y0
		for x = 0, W - 1 do
			local u = math.clamp((x + 0.5) / W * w - 0.5, 0, w - 1)
			local x0 = math.floor(u)
			local x1, fx = math.min(x0 + 1, w - 1), u - x0
			local top = buffer.readu8(map, y0 * w + x0) * (1 - fx) + buffer.readu8(map, y0 * w + x1) * fx
			local low = buffer.readu8(map, y1 * w + x0) * (1 - fx) + buffer.readu8(map, y1 * w + x1) * fx
			out[y * W + x + 1] = (top * (1 - fy) + low * fy) / 255
		end
		breathe()
	end
	return out
end

-- One running mean along every line: `lines` of `count` points, `stride` apart. Outside the picture there is no cloud.
local function mean(from: { number }, r: number, lines: number, lineStride: number, count: number, stride: number, breathe: () -> ()): { number }
	local out = table.create(W * H, 0)
	local share = 1 / (2 * r + 1)
	for line = 0, lines - 1 do
		local first = line * lineStride + 1
		local sum = 0
		for i = 0, r - 1 do sum += from[first + i * stride] end
		for i = 0, count - 1 do
			if i + r < count then sum += from[first + (i + r) * stride] end
			out[first + i * stride] = sum * share
			if i - r >= 0 then sum -= from[first + (i - r) * stride] end
		end
		breathe()
	end
	return out
end

local function blur(from: { number }, r: number, breathe: () -> ()): { number }
	for _ = 1, 2 do
		from = mean(from, r, H, W, W, 1, breathe)
		from = mean(from, r, W, 1, H, W, breathe)
	end
	return from
end

local function paint(job: Job, shape: Shape, seed: number)
	local function breathe()
		if os.clock() > job.deadline then coroutine.yield() end
	end
	local R, S = CFG.Rim, CFG.Shade
	local solid = enlarge(shape, breathe)
	local near = blur(solid, R.Blur, breathe)
	local deep = blur(solid, S.Blur, breathe)
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local i = y * W + x + 1
			local a = solid[i]
			local line, dark = 0, 0
			if a > 0.004 then
				local n = near[i]
				if n < R.Fade[2] then
					local gx = (if x < W - 1 then near[i + 1] else 0) - (if x > 0 then near[i - 1] else 0)
					local gy = (if y < H - 1 then near[i + W] else 0) - (if y > 0 then near[i - W] else 0)
					local up = gy / (math.sqrt(gx * gx + gy * gy) + 1e-4) -- 1 where the edge faces straight up
					line = a * (1 - smooth(R.Fade[1], R.Fade[2], n)) * math.clamp(R.Up[1] + R.Up[2] * up, 0, 1)
				end
				local inside = smooth(S.Inside[1], S.Inside[2], deep[i])
				if inside > 0 then
					for _, b in S.Billows do
						dark += b.Share * smooth(b.From, b.To, fbm(x / W * b.Across, y / H * b.Down, seed + b.Across))
					end
					dark *= inside
				end
			end
			local at = (i - 1) * 4
			buffer.writeu32(job.rim, at, 0xFFFFFF + math.floor(line * 255 + 0.5) * 0x1000000)
			buffer.writeu32(job.shade, at, 0xFFFFFF + math.floor(math.min(dark, 1) * 255 + 0.5) * 0x1000000)
		end
		breathe()
	end
end

function CloudPaint.job(shape: Shape, seed: number): Job
	local job: Job = { rim = buffer.create(W * H * 4), shade = buffer.create(W * H * 4), run = coroutine.create(paint), deadline = 0 }
	coroutine.resume(job.run, job, shape, seed) -- the deadline is past: it stops at its first breath
	return job
end

-- Paints until `deadline` (os.clock); true once both pictures are done.
function CloudPaint.step(job: Job, deadline: number): boolean
	job.deadline = deadline
	local ok, err = coroutine.resume(job.run)
	if not ok then error("[Clouds] could not paint a cloud's light: " .. tostring(err)) end
	return coroutine.status(job.run) == "dead"
end

return CloudPaint
