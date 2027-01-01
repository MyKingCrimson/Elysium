--!strict
-- SkyDisc: one sky body (a sun, the moon) as two pictures, with the moving clouds cut out of them.
-- Dependencies: none (pure Luau: math, buffer, coroutine). SkySystem turns the buffers into EditableImages.
-- API: new(spec) -> disc; compose(disc, layers); veil(disc, view, clouds); step(disc, deadline) -> a new picture is ready.
--
-- The bodies are drawn on the screen, over the 3D world, so a cloud can't cover them by itself. Instead the
-- body is made see-through where the cloud is: the real cloud shows there, in its own colour and light.
-- All layers of the body are first laid into two pictures, the face (small, sharp) and the aura (wide, soft);
-- a cloud then only changes their alpha. The work is cut into rows, so a frame never pays for all of it.

type Vec = { X: number, Y: number, Z: number }
export type Layer = { pixels: buffer, n: number, size: number, r: number, g: number, b: number, alpha: number, squash: number } -- size in disc widths
export type Shape = { w: number, h: number, map: buffer } -- how solid the cloud is, one byte a point, 0..255
export type Cloud = { at: Vec, right: Vec, up: Vec, away: Vec, width: number, height: number, alpha: number, shape: Shape } -- `at` from the camera; right as the viewer sees it
export type View = { dir: Vec, right: Vec, up: Vec, look: Vec, radius: number, painted: ((x: number, y: number, z: number) -> number)? } -- radius: tangent of the disc's angular radius; painted: how much a cloud of the sky picture covers in a direction (any length), 0..1
export type Spec = { Box: number, Face: number, Aura: number, Grid: number, Dense: number } -- Box in disc widths; the others in pixels
export type Picture = { n: number, span: number, base: buffer, next: buffer, shown: buffer } -- laid without clouds, being laid, and with the clouds cut out
export type Disc = {
	spec: Spec,
	face: Picture,
	aura: Picture,
	grid: { number }, -- how clear the sky is in front, Grid x Grid over the box
	cover: number, -- share of the disc behind clouds, 0..1
	veiled: boolean, -- the pictures shown have a cloud in them
	composed: boolean, -- the pictures have been laid at least once
	busy: boolean, -- following the clouds
	layers: { Layer }?, -- waiting to be laid
	view: View?,
	clouds: { Cloud }?,
	deadline: number,
	thread: thread?, -- cutting the clouds out
	laying: thread?, -- laying the layers anew; the old picture keeps following the clouds meanwhile
}

local SkyDisc = {}

SkyDisc.CFG = {
	FaceSpan = 1.12, -- layers up to this wide (in disc widths) belong to the face
	Clear = 0.004, -- alpha below this is nothing
}
local CFG = SkyDisc.CFG

local function picture(n: number, span: number): Picture
	return { n = n, span = span, base = buffer.create(n * n * 4), next = buffer.create(n * n * 4), shown = buffer.create(n * n * 4) }
end

function SkyDisc.new(spec: Spec): Disc
	return {
		spec = spec,
		face = picture(spec.Face, CFG.FaceSpan),
		aura = picture(spec.Aura, spec.Box),
		grid = table.create(spec.Grid * spec.Grid, 1),
		cover = 0,
		veiled = false,
		composed = false,
		busy = false,
		layers = nil,
		view = nil,
		clouds = nil,
		deadline = 0,
		thread = nil,
		laying = nil,
	}
end

local function rest(disc: Disc)
	if os.clock() > disc.deadline then coroutine.yield() end
end

local function channel(shift: number, c00: number, c10: number, c01: number, c11: number, w00: number, w10: number, w01: number, w11: number): number
	return bit32.extract(c00, shift, 8) * w00 + bit32.extract(c10, shift, 8) * w10
		+ bit32.extract(c01, shift, 8) * w01 + bit32.extract(c11, shift, 8) * w11
end

-- Lays the layers that belong to this picture over each other, bottom to top.
local function lay(disc: Disc, pic: Picture, layers: { Layer }, isFace: boolean)
	local n, base = pic.n, pic.next
	for j = 0, n - 1 do
		local y = ((j + 0.5) / n * 2 - 1) * pic.span
		local at = j * n * 4
		buffer.fill(base, at, 0, n * 4)
		for i = 0, n - 1 do
			local x = ((i + 0.5) / n * 2 - 1) * pic.span
			local r, g, b, a = 0, 0, 0, 0
			for _, l in layers do
				if (l.size <= CFG.FaceSpan) ~= isFace or l.alpha <= CFG.Clear then continue end
				local size = l.n
				local u = (x / l.size + 1) / 2 * size - 0.5
				local v = (y / (l.size * l.squash) + 1) / 2 * size - 0.5
				if u < 0 or v < 0 or u >= size - 1 or v >= size - 1 then continue end
				local iu, iv = u // 1, v // 1
				local fu, fv = u - iu, v - iv
				local p = (iv * size + iu) * 4
				local px = l.pixels
				local c00, c10 = buffer.readu32(px, p), buffer.readu32(px, p + 4)
				local c01, c11 = buffer.readu32(px, p + size * 4), buffer.readu32(px, p + size * 4 + 4)
				local w00, w10, w01, w11 = (1 - fu) * (1 - fv), fu * (1 - fv), (1 - fu) * fv, fu * fv
				local s = ((c00 // 16777216) * w00 + (c10 // 16777216) * w10 + (c01 // 16777216) * w01 + (c11 // 16777216) * w11) / 255 * l.alpha
				if s <= CFG.Clear then continue end
				local under = a * (1 - s)
				local sum = s + under
				r = (channel(0, c00, c10, c01, c11, w00, w10, w01, w11) * l.r * s + r * under) / sum
				g = (channel(8, c00, c10, c01, c11, w00, w10, w01, w11) * l.g * s + g * under) / sum
				b = (channel(16, c00, c10, c01, c11, w00, w10, w01, w11) * l.b * s + b * under) / sum
				a = sum
			end
			if a > 0 then
				buffer.writeu32(base, at + i * 4, math.min(255, (r + 0.5) // 1) + math.min(255, (g + 0.5) // 1) * 256
					+ math.min(255, (b + 0.5) // 1) * 65536 + math.min(255, (a * 255 + 0.5) // 1) * 16777216)
			end
		end
		rest(disc)
	end
end

local function dot(a: Vec, b: Vec): number
	return a.X * b.X + a.Y * b.Y + a.Z * b.Z
end

-- Fills the grid with how much of each cloud stands in front of every point of the box.
local function look(disc: Disc, view: View, clouds: { Cloud })
	local n, grid = disc.spec.Grid, disc.grid
	local depth = dot(view.dir, view.look)
	local k = view.radius * disc.spec.Box * 2 / n -- from one point to the next, at depth 1
	local painted = view.painted
	if painted then
		local d, r, u = view.dir, view.right, view.up
		for j = 0, n - 1 do
			local y = (j + 0.5 - n / 2) * k
			for i = 0, n - 1 do
				local x = (i + 0.5 - n / 2) * k
				grid[j * n + i + 1] = 1 - painted(d.X / depth + r.X * x - u.X * y, d.Y / depth + r.Y * x - u.Y * y, d.Z / depth + r.Z * x - u.Z * y)
			end
			rest(disc)
		end
	else
		for g = 1, n * n do grid[g] = 1 end
	end
	for _, c in clouds do
		-- along a row the ray changes evenly, so its products with the card's directions do too
		local function along(v: Vec): (number, number, number)
			return dot(view.dir, v) / depth, dot(view.right, v) * k, dot(view.up, v) * k
		end
		local a0, ax, ay = along(c.away)
		local r0, rx, ry = along(c.right)
		local u0, ux, uy = along(c.up)
		local far, side, high = dot(c.at, c.away), dot(c.at, c.right), dot(c.at, c.up)
		local w, h, map = c.shape.w, c.shape.h, c.shape.map
		for j = 0, n - 1 do
			local y = j + 0.5 - n / 2
			for i = 0, n - 1 do
				local x = i + 0.5 - n / 2
				local toward = a0 + ax * x - ay * y
				if toward <= 1e-4 then continue end
				local t = far / toward
				local u = ((t * (r0 + rx * x - ry * y) - side) / c.width + 0.5) * w - 0.5
				local v = (0.5 - (t * (u0 + ux * x - uy * y) - high) / c.height) * h - 0.5
				if u < 0 or v < 0 or u >= w - 1 or v >= h - 1 then continue end
				local iu, iv = u // 1, v // 1
				local fu, fv = u - iu, v - iv
				local p = iv * w + iu
				local solid = (buffer.readu8(map, p) * (1 - fu) + buffer.readu8(map, p + 1) * fu) * (1 - fv)
					+ (buffer.readu8(map, p + w) * (1 - fu) + buffer.readu8(map, p + w + 1) * fu) * fv
				if solid > 0 then
					local g = j * n + i + 1
					grid[g] *= 1 - solid / 255 * c.alpha
				end
			end
			rest(disc)
		end
	end
	local open, points = 0, 0
	for j = 0, n - 1 do
		local y = ((j + 0.5) / n * 2 - 1) * disc.spec.Box
		for i = 0, n - 1 do
			local g = j * n + i + 1
			-- a sun is far brighter than the sky, so a cloud has to hide more of it to look as solid as it is
			local clear = grid[g] ^ disc.spec.Dense
			grid[g] = clear
			local x = ((i + 0.5) / n * 2 - 1) * disc.spec.Box
			if x * x + y * y <= 1 then
				open += clear
				points += 1
			end
		end
	end
	disc.cover = if points > 0 then 1 - open / points else 0
end

local function cutOut(disc: Disc, pic: Picture)
	local n, m, grid = pic.n, disc.spec.Grid, disc.grid
	local base, shown = pic.base, pic.shown
	-- where each row and column falls in the grid
	local scale = pic.span / disc.spec.Box
	local cell, part = table.create(n), table.create(n)
	for i = 1, n do
		local g = math.clamp((((i - 0.5) / n * 2 - 1) * scale + 1) / 2 * m - 0.5, 0, m - 1.001)
		cell[i], part[i] = g // 1, g % 1
	end
	buffer.copy(shown, 0, base)
	for j = 1, n do
		local row, fj = cell[j] * m + 1, part[j]
		local at = (j - 1) * n * 4 - 1
		for i = 1, n do
			local g, fi = row + cell[i], part[i]
			local a, b, c, d = grid[g], grid[g + 1], grid[g + m], grid[g + m + 1]
			if a + b + c + d < 4 then
				local clear = (a + (b - a) * fi) * (1 - fj) + (c + (d - c) * fi) * fj
				buffer.writeu8(shown, at + i * 4, (buffer.readu8(base, at + i * 4) * clear + 0.5) // 1)
			end
		end
		rest(disc)
	end
end

local function follow(disc: Disc)
	local view, clouds = disc.view, disc.clouds
	if view and clouds and (#clouds > 0 or view.painted) then
		look(disc, view, clouds)
		cutOut(disc, disc.aura)
		cutOut(disc, disc.face)
		disc.veiled = true
	else
		buffer.copy(disc.aura.shown, 0, disc.aura.base)
		buffer.copy(disc.face.shown, 0, disc.face.base)
		disc.cover, disc.veiled = 0, false
	end
end

local function layAll(disc: Disc)
	local layers = disc.layers :: { Layer }
	disc.layers = nil
	lay(disc, disc.aura, layers, false)
	lay(disc, disc.face, layers, true)
	for _, pic in { disc.aura, disc.face } do pic.base, pic.next = pic.next, pic.base end
	disc.composed = true
	disc.busy = true -- show it, with the clouds as they were last
end

-- New colours or pictures: everything is laid again, after any laying in hand.
function SkyDisc.compose(disc: Disc, layers: { Layer })
	disc.layers = layers
end

-- The clouds as they stand now; call it only when the disc is not busy. None at all takes the last cloud away.
function SkyDisc.veil(disc: Disc, view: View, clouds: { Cloud })
	disc.view, disc.clouds = view, clouds
	if disc.composed and (disc.veiled or #clouds > 0 or view.painted) then disc.busy = true end
end

-- One turn of a piece of work; nil when it is finished.
local function turn(disc: Disc, thread: thread): thread?
	local ok, problem = coroutine.resume(thread, disc)
	if not ok then error(problem) end
	return if coroutine.status(thread) == "dead" then nil else thread
end

function SkyDisc.step(disc: Disc, deadline: number): boolean
	disc.deadline = deadline
	if not disc.busy and (disc.laying or disc.layers) then
		disc.laying = turn(disc, disc.laying or coroutine.create(layAll))
	end
	if not disc.busy or os.clock() > deadline then return false end
	disc.thread = turn(disc, disc.thread or coroutine.create(follow))
	disc.busy = disc.thread ~= nil
	return not disc.busy
end

return SkyDisc
