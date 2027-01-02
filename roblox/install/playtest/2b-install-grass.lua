-- Elysium playtest, step 2b: the new grass (round 1, as tested in the look-test copy on Dec 24). Edit mode, no import needed.
-- GENERATED for the playtest file only: it stops in any file without "playtest" in its name. Undo: 2b-undo-grass.lua.
if game:GetService("RunService"):IsRunning() then return "stopped, Play is running" end
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "stopped, this file is not the playtest: " .. game.Name end
local RS, SS, IS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("InsertService")
for _, n in { "GrassSystem", "GrassReactions", "GrassBiomes", "ElysiumTheme" } do
	local m = RS:FindFirstChild(n)
	if not (m and m:IsA("ModuleScript")) then return "stopped, nothing changed: ReplicatedStorage has no ModuleScript " .. n end
end
local MESHES = {
	Bramble = { "102093396980662", Vector3.new(4.6946, 2.0341, 4.4799) },
	MulleinFar = { "81691681259286", Vector3.new(2.0864, 3.6830, 2.2451) },
	Sward1 = { "129382688780563", Vector3.new(5.8892, 1.2530, 5.8555) },
	Clump3 = { "140005493590387", Vector3.new(2.2286, 1.5650, 2.6784) },
	Lawn1 = { "136727221643133", Vector3.new(5.2518, 0.6530, 5.1775) },
	Dandelion = { "137614282811112", Vector3.new(1.4717, 0.9300, 1.3016) },
	ParsleyFar = { "124997997211183", Vector3.new(2.0400, 3.1120, 1.6015) },
	Tuft2 = { "123456117895444", Vector3.new(2.3215, 1.5110, 2.7372) },
	Mullein = { "90399063474353", Vector3.new(2.0864, 3.6840, 2.2451) },
	BrambleFar = { "120164072951372", Vector3.new(4.7357, 2.0779, 4.4659) },
	DockFar = { "98952926353258", Vector3.new(3.0606, 2.7719, 2.2827) },
	Nettle = { "119883627871107", Vector3.new(2.8121, 2.2860, 2.6390) },
	Tuft1 = { "90884355649994", Vector3.new(2.5760, 1.5320, 3.2478) },
	NettleFar = { "138970280011614", Vector3.new(2.7922, 2.3340, 2.4365) },
	Horizon1 = { "128969709410272", Vector3.new(36.3860, 1.9210, 36.1079) },
	Clump1 = { "78540855065259", Vector3.new(2.5213, 1.4820, 2.6413) },
	Stand1 = { "73485285496799", Vector3.new(4.1044, 2.5460, 4.4074) },
	DandelionFar = { "105644729647610", Vector3.new(1.4717, 0.9300, 1.3016) },
	Broad1 = { "101872676819873", Vector3.new(11.1088, 1.5350, 11.2149) },
	BrackenFar = { "71309377927194", Vector3.new(3.7147, 2.0820, 3.7521) },
	Bracken = { "138349779382505", Vector3.new(3.5323, 2.0450, 3.5151) },
	Broad2 = { "102838039403694", Vector3.new(10.7681, 1.6260, 10.7028) },
	Horizon2 = { "93283047890035", Vector3.new(34.4901, 2.1270, 35.1307) },
	Thistle = { "96992991122825", Vector3.new(2.4277, 2.7800, 2.3371) },
	Sward2 = { "70649432757152", Vector3.new(6.0764, 1.2820, 5.9569) },
	Poppy = { "121966774714851", Vector3.new(1.6364, 1.8440, 1.2825) },
	Stand2 = { "94524717678290", Vector3.new(4.3112, 2.4330, 4.2367) },
	PoppyFar = { "75192906337092", Vector3.new(1.6223, 1.8440, 1.2455) },
	Parsley = { "123407654026457", Vector3.new(2.0400, 3.1120, 1.7124) },
	Clump2 = { "113031323286191", Vector3.new(2.4075, 1.5030, 2.3121) },
	Dock = { "108303158980692", Vector3.new(3.0606, 2.8370, 2.3750) },
	ThistleFar = { "81281256768041", Vector3.new(2.4034, 2.7800, 2.3371) },
	Lawn2 = { "121122224812537", Vector3.new(5.3015, 0.6330, 5.3180) },
}
-- 1. the models, by the ids that were uploaded for the look-test copy; nothing in the file changes until all are there
local folder, wrong, left = Instance.new("Folder"), {}, 0
folder.Name = "GrassMeadowParts"
for name, m in MESHES do
	left += 1
	task.spawn(function()
		local ok, p
		for _ = 1, 3 do
			ok, p = pcall(IS.CreateMeshPartAsync, IS, "rbxassetid://" .. m[1], Enum.CollisionFidelity.Box, Enum.RenderFidelity.Performance)
			if ok then break end
			task.wait(1)
		end
		if not ok then
			table.insert(wrong, name .. ": " .. tostring(p))
		elseif math.abs(p.MeshSize.X / p.MeshSize.Y - m[2].X / m[2].Y) > 0.03 * m[2].X / m[2].Y then
			table.insert(wrong, name .. ": another shape " .. tostring(p.MeshSize))
		else
			p.Name, p.Size, p.Color, p.Material = name, m[2], Color3.new(1, 1, 1), Enum.Material.Plaster
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Parent = folder
		end
		left -= 1
	end)
end
local t0 = os.clock()
while left > 0 and os.clock() - t0 < 60 do task.wait(0.1) end
if left > 0 or #wrong > 0 then
	folder:Destroy()
	return "stopped, nothing changed: " .. left .. " models did not answer; " .. table.concat(wrong, "; ")
end
-- 2. the backup (kept from the first run)
local NEW = {}
NEW.WorldTouch = [=====[
--!strict
-- WorldTouch: one place where effects say what they do to the ground, so grass (and later water or dust) can answer.
-- Put this ModuleScript in ReplicatedStorage, named "WorldTouch". Client only: nothing here goes over the network.
-- Owner: grass thread. Senders: strikes, creatures, magic. Listeners: the grass.
--
-- Public API
--   WorldTouch.send(kind, position, { Size, Strength, Direction, Length, Spread, Seconds, Id }) -> touch or nil
--       kind       "Cut" | "Burn" | "Bolt" | "Water" | "Blast" | "Wind" | "Bless" | "Charge" | "Warn" | "Press" | "Frost" | "Wither"
--                  (Warn: a ground warning is shown here; the grass lies low for Seconds so everyone can read it.
--                  Press: something heavy stands here, a foot or a body; the grass lies flat for Seconds)
--       Size       radius in studs (half the width when Length is given)
--       Strength   0 to 1. The move decides how hard the ground is hit: below WorldTouch.POWER (0.7) grass only
--                  bends, with a few blades nicked or singed; from there up it is cut, scorched or laid flat
--       Direction  where it goes, Length how far: a line instead of a circle (a wave, a gust, a drake's breath)
--       Spread     with Length: half the width at the far end, for a cone (Size is then the half width at the start)
--       Seconds    how long it takes to spread; for Warn and Press, how long it stays
--       Id         the same kind with the Id of a touch that still lives widens or prolongs that one. A Burn grows this
--                  way hit by hit; a Press that must last is sent again every few seconds, so players who arrive see it
--       nil when it is dropped: unknown kind, bad position or too far from the camera to be seen
--   WorldTouch.listen(fn) -> stop    fn(touch, widened) runs at once for every touch that is kept
--   WorldTouch.reach(touch, now)     how far it has spread, in the units of WorldTouch.field
--   WorldTouch.field(touch, x, z)    a spot is touched once reach >= field. A Burn, Frost or Wither has an uneven edge; flames
--                                    placed with the same two functions stand exactly on the scorch line.
--   WorldTouch.live(now)             the touches still remembered, oldest first (read only)
--   WorldTouch.setQuality(name)      "Lowest" | "Low" | "Medium" | "High"
--   WorldTouch.clear()
-- Fire on the ground is for the eye only. Damage belongs to the server.

export type Touch = {
	kind: string,
	position: Vector3,
	size: number,
	strength: number,
	direction: Vector3?, -- flat unit vector, only together with length
	length: number,
	spread: number, -- half width at the far end; equal to size when it is no cone
	seconds: number,
	id: any,
	t0: number,
	untilT: number, -- forgotten after this
	steps: { { from: number, to: number, t0: number, seconds: number } },
}

-- Seconds = default time to spread, Keep = seconds it is remembered after that, Max = largest radius
local KINDS: { [string]: { Seconds: number, Keep: number, Max: number } } = {
	Cut = { Seconds = 0.12, Keep = 0.5, Max = 12 },
	Burn = { Seconds = 0.7, Keep = 3, Max = 16 },
	Bolt = { Seconds = 0.5, Keep = 1, Max = 14 },
	Water = { Seconds = 0.5, Keep = 3, Max = 16 },
	Blast = { Seconds = 0.5, Keep = 1, Max = 40 },
	Wind = { Seconds = 0.4, Keep = 0.5, Max = 16 },
	Bless = { Seconds = 0.8, Keep = 2, Max = 16 },
	Charge = { Seconds = 0.25, Keep = 0.2, Max = 10 },
	Warn = { Seconds = 1, Keep = 0.3, Max = 40 },
	Press = { Seconds = 1.5, Keep = 0.3, Max = 40 },
	Frost = { Seconds = 0.7, Keep = 3, Max = 16 },
	Wither = { Seconds = 0.9, Keep = 3, Max = 16 },
}

-- Range = studs from the camera beyond which a touch is dropped, Live = how many are remembered at once
local QUALITY = {
	Lowest = { Range = 50, Live = 8 },
	Low = { Range = 80, Live = 14 },
	Medium = { Range = 120, Live = 24 },
	High = { Range = 160, Live = 32 },
}
local MAX_LENGTH = 80
local UNEVEN = { Burn = true, Frost = true, Wither = true } -- kinds with a ragged edge
local STAYS = { Warn = true, Press = true } -- kinds whose Seconds is how long they stay

local WorldTouch = { KINDS = KINDS, QUALITY = QUALITY, POWER = 0.7 }

local quality = QUALITY.High
local touches: { Touch } = {}
local listeners: { [number]: (Touch, boolean) -> () } = {}
local nextListener = 0

local function finite(n: any): boolean
	return type(n) == "number" and n == n and math.abs(n) < math.huge
end

local function number(value: any, default: number, low: number, high: number): number
	return math.clamp(if finite(value) then value else default, low, high)
end

local function forget(now: number)
	for i = #touches, 1, -1 do
		if now >= touches[i].untilT then table.remove(touches, i) end
	end
end

local function tell(touch: Touch, widened: boolean)
	for _, fn in listeners do
		-- one listener that fails must not stop the strike that sent the touch
		task.spawn(fn, touch, widened)
	end
end

function WorldTouch.reach(touch: Touch, now: number): number
	local far = 0
	for _, step in touch.steps do
		local left = 1 - math.clamp((now - step.t0) / step.seconds, 0, 1)
		far += (step.to - step.from) * (1 - left * left) -- fast at first, then slower
	end
	return far
end

-- -1.17 to 1.17: the same everywhere in the world, so two fires side by side burn one ragged edge
local function warp(x: number, z: number): number
	return 0.55 * math.sin(x * 1.7 + z * 0.9 + 1.3) + 0.4 * math.sin(z * 2.3 - x * 1.1 + 4) + 0.22 * math.sin(x * 4.1 + z * 3.7)
end

function WorldTouch.field(touch: Touch, x: number, z: number): number
	local dx, dz = x - touch.position.X, z - touch.position.Z
	local along = 0
	local direction = touch.direction
	local d
	if direction then
		along = dx * direction.X + dz * direction.Z
		local side = dz * direction.X - dx * direction.Z
		local past = if along < 0 then along elseif along > touch.length then along - touch.length else 0
		d = math.sqrt(side * side + past * past)
	else
		d = math.sqrt(dx * dx + dz * dz)
	end
	if direction and touch.spread ~= touch.size then
		d *= touch.size / (touch.size + (touch.spread - touch.size) * math.clamp(along / touch.length, 0, 1))
	end
	if UNEVEN[touch.kind] then d *= 1 + 0.17 * warp(x, z) end
	if direction then
		-- a line runs from its start to its end while it widens
		d = math.max(d, touch.size * math.clamp(along / touch.length, 0, 1))
	end
	return d
end

function WorldTouch.send(kind: string, position: Vector3, options: any?): Touch?
	local rules = KINDS[kind]
	if not rules or typeof(position) ~= "Vector3" then return nil end
	if not (finite(position.X) and finite(position.Y) and finite(position.Z)) then return nil end
	local o = if type(options) == "table" then options else {}
	local now = os.clock()
	forget(now)

	local size = number(o.Size, 4, 0.5, rules.Max)
	local strength = number(o.Strength, 1, 0, 1)
	local seconds = number(o.Seconds, rules.Seconds, 0.05, if STAYS[kind] then 60 else 5)

	if o.Id ~= nil then
		for _, touch in touches do
			if touch.kind == kind and touch.id == o.Id and now < touch.untilT then
				touch.strength = math.max(touch.strength, strength)
				touch.untilT = math.max(touch.untilT, now + seconds + rules.Keep)
				if size > touch.size then
					table.insert(touch.steps, { from = touch.size, to = size, t0 = now, seconds = if STAYS[kind] then 0.15 else seconds })
					touch.spread *= size / touch.size
					touch.size = size
				end
				tell(touch, true)
				return touch
			end
		end
	end

	local length = number(o.Length, 0, 0, MAX_LENGTH)
	local direction: Vector3? = nil
	if typeof(o.Direction) == "Vector3" and length > 0 then
		local flat = Vector3.new(o.Direction.X, 0, o.Direction.Z)
		if flat.Magnitude > 1e-3 then direction = flat.Unit end
	end
	if not direction then length = 0 end

	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - position).Magnitude > quality.Range + size + length then return nil end

	local touch: Touch = {
		kind = kind,
		position = position,
		size = size,
		strength = strength,
		direction = direction,
		length = length,
		spread = if direction then number(o.Spread, size, 0.5, 40) else size,
		seconds = seconds,
		id = o.Id,
		t0 = now,
		untilT = now + seconds + rules.Keep,
		steps = { { from = 0, to = size, t0 = now, seconds = if STAYS[kind] then 0.15 else seconds } },
	}
	while #touches >= quality.Live do table.remove(touches, 1) end
	table.insert(touches, touch)
	tell(touch, false)
	return touch
end

function WorldTouch.listen(fn: (Touch, boolean) -> ()): () -> ()
	nextListener += 1
	local mine = nextListener
	listeners[mine] = fn
	return function() listeners[mine] = nil end
end

function WorldTouch.live(now: number?): { Touch }
	forget(now or os.clock())
	return touches
end

function WorldTouch.setQuality(name: string)
	quality = (QUALITY :: any)[name] or quality
	while #touches > quality.Live do table.remove(touches, 1) end
end

function WorldTouch.clear()
	table.clear(touches)
end

return WorldTouch
]=====]
NEW.GrassMeadowMeshes = [=====[
--!strict
-- GENERATED by roblox/tools/grass/export_meadow.py. Do not edit by hand.
-- W, H = the drawn width and height in studs; Size = the mesh's box and Off = its middle seen from the root,
-- both in shares of that width and height.
return {
	Clump1 = { W = 2.899, H = 1.482, Size = Vector3.new(0.8697, 1.0000, 0.9111), Off = Vector3.new(0.0652, 0.5000, -0.0444), Tris = 144 },
	Clump2 = { W = 2.839, H = 1.503, Size = Vector3.new(0.8480, 1.0000, 0.8144), Off = Vector3.new(0.0760, 0.5000, -0.0928), Tris = 144 },
	Clump3 = { W = 2.783, H = 1.565, Size = Vector3.new(0.8008, 1.0000, 0.9624), Off = Vector3.new(0.0996, 0.5000, -0.0188), Tris = 144 },
	Tuft1 = { W = 3.339, H = 1.532, Size = Vector3.new(0.7715, 1.0000, 0.9727), Off = Vector3.new(0.1142, 0.5000, -0.0136), Tris = 48 },
	Sward1 = { W = 5.923, H = 1.253, Size = Vector3.new(0.9943, 1.0000, 0.9886), Off = Vector3.new(0.0028, 0.5000, -0.0057), Tris = 300 },
	Stand1 = { W = 4.591, H = 2.546, Size = Vector3.new(0.8940, 1.0000, 0.9600), Off = Vector3.new(0.0530, 0.5000, -0.0200), Tris = 196 },
	Broad1 = { W = 11.294, H = 1.535, Size = Vector3.new(0.9836, 1.0000, 0.9930), Off = Vector3.new(0.0082, 0.5000, -0.0035), Tris = 240 },
	Horizon1 = { W = 36.602, H = 1.921, Size = Vector3.new(0.9941, 1.0000, 0.9865), Off = Vector3.new(0.0030, 0.5000, 0.0068), Tris = 130 },
	Lawn1 = { W = 5.274, H = 0.653, Size = Vector3.new(0.9958, 1.0000, 0.9817), Off = Vector3.new(0.0021, 0.5000, -0.0091), Tris = 470 },
	Tuft2 = { W = 3.043, H = 1.511, Size = Vector3.new(0.7629, 1.0000, 0.8995), Off = Vector3.new(0.1185, 0.5000, 0.0502), Tris = 48 },
	Sward2 = { W = 6.131, H = 1.282, Size = Vector3.new(0.9911, 1.0000, 0.9716), Off = Vector3.new(0.0045, 0.5000, -0.0142), Tris = 300 },
	Stand2 = { W = 4.803, H = 2.433, Size = Vector3.new(0.8976, 1.0000, 0.8821), Off = Vector3.new(0.0512, 0.5000, -0.0590), Tris = 196 },
	Broad2 = { W = 11.068, H = 1.626, Size = Vector3.new(0.9729, 1.0000, 0.9670), Off = Vector3.new(-0.0136, 0.5000, -0.0165), Tris = 240 },
	Horizon2 = { W = 35.194, H = 2.127, Size = Vector3.new(0.9800, 1.0000, 0.9982), Off = Vector3.new(-0.0100, 0.5000, -0.0009), Tris = 130 },
	Lawn2 = { W = 5.334, H = 0.633, Size = Vector3.new(0.9939, 1.0000, 0.9970), Off = Vector3.new(0.0030, 0.5000, 0.0015), Tris = 470 },
	Dock = { W = 3.142, H = 2.725, Size = Vector3.new(0.9741, 1.0411, 0.7559), Off = Vector3.new(0.0129, 0.4794, -0.0080), Tris = 160 },
	DockFar = { W = 3.142, H = 2.725, Size = Vector3.new(0.9741, 1.0172, 0.7265), Off = Vector3.new(0.0129, 0.4914, 0.0068), Tris = 104 },
	Thistle = { W = 2.705, H = 2.780, Size = Vector3.new(0.8975, 1.0000, 0.8640), Off = Vector3.new(0.0512, 0.5000, 0.0250), Tris = 248 },
	ThistleFar = { W = 2.705, H = 2.780, Size = Vector3.new(0.8885, 1.0000, 0.8640), Off = Vector3.new(0.0557, 0.5000, 0.0250), Tris = 98 },
	Nettle = { W = 3.005, H = 2.286, Size = Vector3.new(0.9358, 1.0000, 0.8782), Off = Vector3.new(0.0321, 0.5000, -0.0121), Tris = 408 },
	NettleFar = { W = 3.005, H = 2.334, Size = Vector3.new(0.9292, 1.0000, 0.8108), Off = Vector3.new(0.0354, 0.5000, -0.0458), Tris = 108 },
	Parsley = { W = 2.381, H = 3.112, Size = Vector3.new(0.8568, 1.0000, 0.7192), Off = Vector3.new(0.0716, 0.5000, -0.0230), Tris = 270 },
	ParsleyFar = { W = 2.381, H = 3.112, Size = Vector3.new(0.8568, 1.0000, 0.6726), Off = Vector3.new(0.0716, 0.5000, -0.0463), Tris = 168 },
	Bracken = { W = 4.014, H = 2.045, Size = Vector3.new(0.8800, 1.0000, 0.8757), Off = Vector3.new(0.0600, 0.5000, -0.0471), Tris = 700 },
	BrackenFar = { W = 4.293, H = 2.082, Size = Vector3.new(0.8653, 1.0000, 0.8740), Off = Vector3.new(0.0673, 0.5000, -0.0467), Tris = 182 },
	Bramble = { W = 5.260, H = 2.114, Size = Vector3.new(0.8925, 0.9622, 0.8517), Off = Vector3.new(0.0537, 0.5189, 0.0696), Tris = 828 },
	BrambleFar = { W = 5.342, H = 2.158, Size = Vector3.new(0.8865, 0.9629, 0.8360), Off = Vector3.new(0.0567, 0.5185, 0.0587), Tris = 290 },
	Dandelion = { W = 1.544, H = 0.930, Size = Vector3.new(0.9532, 1.0000, 0.8430), Off = Vector3.new(-0.0234, 0.5000, 0.0390), Tris = 140 },
	DandelionFar = { W = 1.544, H = 0.930, Size = Vector3.new(0.9532, 1.0000, 0.8430), Off = Vector3.new(-0.0234, 0.5000, 0.0390), Tris = 64 },
	Mullein = { W = 2.444, H = 3.684, Size = Vector3.new(0.8537, 1.0000, 0.9186), Off = Vector3.new(0.0252, 0.5000, -0.0407), Tris = 204 },
	MulleinFar = { W = 2.444, H = 3.683, Size = Vector3.new(0.8537, 1.0000, 0.9186), Off = Vector3.new(0.0252, 0.5000, -0.0407), Tris = 82 },
	Poppy = { W = 1.791, H = 1.844, Size = Vector3.new(0.9137, 1.0000, 0.7161), Off = Vector3.new(0.0431, 0.5000, -0.0415), Tris = 208 },
	PoppyFar = { W = 1.791, H = 1.844, Size = Vector3.new(0.9058, 1.0000, 0.6954), Off = Vector3.new(0.0471, 0.5000, -0.0518), Tris = 142 },
	Clump1Single = { W = 2.899, H = 1.482, Size = Vector3.new(0.8697, 1.0000, 0.9111), Off = Vector3.new(0.0652, 0.5000, -0.0444), Tris = 72 },
	Sward1Single = { W = 5.923, H = 1.253, Size = Vector3.new(0.9943, 1.0000, 0.9886), Off = Vector3.new(0.0028, 0.5000, -0.0057), Tris = 150 },
}
]=====]
NEW.GrassMeadow = [=====[
--!native
--!optimize 2
-- GrassMeadow: how the meadow looks at any spot: colour, height, how wild or kept it is, which weeds grow there.
-- Put this ModuleScript in ReplicatedStorage, named "GrassMeadow". Client only, owner: grass thread.
-- Used by GrassSystem and GrassRings; needs GrassMeadowMeshes (sizes of the meshes) and GrassBiomes (which land is where).
--
-- Public API
--   Meadow.spot(x, y, z, groundKind) -> s    s.color, s.height, s.tall 0..1, s.wild 0..1, s.kept 0..1, s.density, s.shade,
--                                            s.lawn, s.thin. One table, reused: read it before the next call.
--   Meadow.plants(cx, cz) -> list            the weeds and tall stands of a 16-stud tile, before the ground is asked:
--                                            { x, z, kind, size, turn, roll }. The same list every time.
--   Meadow.plantColor(kind, spot, roll), Meadow.lit(color)
--   Meadow.setLook(on) -> changed           the mist look: every colour drawn towards one deep olive green, as that look paints the ground
--   Meadow.mesh[name], Meadow.windYaw()      mesh data; the turn that makes a mesh lean downwind
-- Look offline: roblox/tools/grass/meadow_preview.js (keep the rules in step).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))
local Biomes = require(ReplicatedStorage:WaitForChild("GrassBiomes"))
local MESH = require(ReplicatedStorage:WaitForChild("GrassMeadowMeshes"))

local Meadow = { mesh = MESH }

local rgb = Color3.fromRGB
local noise, clamp, floor = math.noise, math.clamp, math.floor

local CFG = {
	Tile = 16, -- studs per side of a tile of plants (the same as GrassSystem's chunks)
	Lit = 1.35, -- parts are set this much brighter: the meshes darken their own roots (measured in Studio, Dec 24)
	Grey = -0.35, -- and this far away from grey: Roblox's soft light washes pale blades out
	Lawn = 1.8, -- the same for a mown lawn, over the ground's colour
	Night = 0.5, -- by night every blade is this share brighter
	WeedTries = 36, StandTries = 16, -- candidates per tile
	Wind = Vector3.new(1, 0, 0.35), -- the prevailing wind, until WindField says otherwise
	WeedScale = 1.12, -- weeds in wild places are this much larger
}
Meadow.CFG = CFG

-- Colours per grass set of GrassBiomes: deep, fresh, dry, seed heads, shade. tall = height factor, stands = how many
-- patches of tall seed grass, weeds = how many weeds.
local LANDS = {
	Meadow = { rgb(62, 88, 48), rgb(98, 122, 62), rgb(130, 126, 74), rgb(166, 150, 104), rgb(50, 82, 62), tall = 1, stands = 1, weeds = 1 },
	Lush = { rgb(60, 92, 50), rgb(98, 126, 66), rgb(118, 130, 74), rgb(172, 164, 104), rgb(48, 86, 58), tall = 1.15, stands = 0.7, weeds = 1 },
	Causse = { rgb(102, 102, 64), rgb(134, 124, 82), rgb(154, 134, 92), rgb(176, 154, 112), rgb(88, 94, 64), tall = 0.85, stands = 1.8, weeds = 0.7 },
	Coast = { rgb(58, 88, 68), rgb(86, 116, 82), rgb(112, 124, 90), rgb(150, 150, 112), rgb(50, 80, 66), tall = 0.62, stands = 0.15, weeds = 0.5 },
	Heath = { rgb(84, 88, 58), rgb(112, 104, 72), rgb(130, 92, 116), rgb(150, 108, 138), rgb(70, 80, 62), tall = 0.7, stands = 0.5, weeds = 0.6 },
	Marsh = { rgb(44, 74, 56), rgb(74, 100, 66), rgb(94, 108, 66), rgb(134, 122, 82), rgb(40, 68, 58), tall = 1.35, stands = 1.3, weeds = 0.7 },
	Ash = { rgb(112, 108, 94), rgb(132, 126, 108), rgb(146, 138, 120), rgb(164, 154, 134), rgb(100, 98, 88), tall = 0.7, stands = 0.3, weeds = 0.1 },
	Upland = { rgb(84, 98, 56), rgb(116, 122, 70), rgb(142, 132, 82), rgb(168, 152, 106), rgb(72, 92, 62), tall = 0.82, stands = 1.1, weeds = 0.6 },
	Alpine = { rgb(70, 92, 58), rgb(98, 116, 72), rgb(122, 124, 80), rgb(154, 146, 106), rgb(60, 86, 62), tall = 0.5, stands = 0.1, weeds = 0.3 },
	Forest = { rgb(48, 78, 46), rgb(74, 104, 56), rgb(100, 106, 62), rgb(136, 124, 84), rgb(42, 72, 52), tall = 0.72, stands = 0.1, weeds = 1.2 },
	Bank = { rgb(54, 86, 50), rgb(88, 118, 62), rgb(112, 122, 70), rgb(156, 146, 98), rgb(46, 80, 58), tall = 1.2, stands = 1.2, weeds = 0.8 },
	Dune = { rgb(128, 124, 88), rgb(150, 144, 104), rgb(168, 158, 118), rgb(182, 170, 132), rgb(118, 116, 88), tall = 0.9, stands = 0, weeds = 0 },
}
Meadow.LANDS = LANDS

-- Places with their own care (studs: middle and radius, the last third of it fading out, or half sizes hx, hz of a walled place). wild 0 = mown lawn,
-- 0.5 = ordinary meadow, 1 = nobody has cut it for years. tall = height factor; dry, fresh = towards those colours;
-- thin = share of the grass that is missing (trampled ground).
local PLACES = {
	-- where people live: short inside and in a band round the walls (hx, hz = half the size of the place in studs;
	-- middles and sizes measured by the map thread, Dec 24)
	{ x = -6214, z = 1631, hx = 789, hz = 628, wild = 0.12, name = "Vessina" },
	{ x = -3919, z = -1299, hx = 600, hz = 788, wild = 0.12, name = "Auramvale" },
	{ x = -5230, z = -6915, hx = 631, hz = 660, wild = 0.14, name = "Astorre" },
	{ x = -2634, z = 4925, hx = 926, hz = 926, wild = 0.12, name = "Lumengard" },
	{ x = 4028, z = -3477, hx = 529, hz = 609, wild = 0.14, name = "Siren's End" },
	{ x = 1557, z = 6439, hx = 613, hz = 617, wild = 0.14, name = "Arrendell" },
	{ x = -17223, z = -4866, hx = 564, hz = 564, wild = 0.16, name = "StormWall" },
	{ x = 11954, z = 8022, hx = 664, hz = 664, wild = 0.16, name = "Kairos" },
	{ x = -6831, z = 4786, r = 330, wild = 0.2, name = "Hearthholm" },
	{ x = -6566, z = -3067, r = 300, wild = 0.22, name = "Brewham" },
	{ x = -433, z = -324, r = 160, wild = 0.25, name = "Riverside Hamlet" },
	{ x = 1534, z = -2742, r = 160, wild = 0.25, name = "East Orchard Hamlet" },
	{ x = -2233, z = 1164, r = 150, wild = 0.2, name = "Orchard Watchfort" },
	-- trodden ground
	{ x = -4252, z = -3896, r = 60, wild = 0.2, tall = 0.8, thin = 0.2, name = "waystation" },
	{ x = -3910, z = 281, r = 60, wild = 0.2, tall = 0.8, thin = 0.2, name = "waystation" },
	{ x = -3140, z = 2584, r = 60, wild = 0.2, tall = 0.8, thin = 0.2, name = "waystation" },
	{ x = -7762, z = -4339, r = 165, wild = 0.22, tall = 0.8, thin = 0.3, name = "timber camp" },
	-- ruins the land has taken back
	{ x = -6899, z = -999, r = 90, wild = 1, tall = 1.2, name = "round ruin west of Emerald Cave" },
	{ x = -7172, z = -1174, r = 130, wild = 1, tall = 1.2, name = "the ruin beside it" },
	{ x = 2424, z = 2105, r = 70, wild = 0.95, tall = 1.15, name = "broken end of the elven way" },
	{ x = -6158, z = -2760, r = 40, wild = 0.95, tall = 1.1, name = "leaning stones with old weapons" },
	-- the six woods and the harvest field (map thread, woods-ground-for-grass-v1.md)
	{ x = -2989, z = 3002, r = 200, wild = 0.45, tall = 0.62, name = "golden road under the oaks" },
	{ x = -3478, z = 1575, r = 150, wild = 0.9, tall = 1.2, dry = 0.8, name = "harvest field" },
	{ x = -2600, z = -1560, r = 110, wild = 0.45, tall = 0.55, thin = 0.4, name = "charcoal burners" },
	{ x = -7745, z = -1420, r = 130, wild = 0.45, tall = 0.72, fresh = 0.4, name = "the old war" },
	{ x = -575, z = 3780, r = 230, wild = 0.4, tall = 0.6, fresh = 0.75, name = "the elves" },
	{ x = -950, z = -5550, r = 210, wild = 0.6, tall = 0.7, dry = 0.7, thin = 0.3, name = "round the hollow" },
	{ x = -950, z = -5550, r = 90, wild = 0.6, tall = 0.95, fresh = 0.8, name = "the hollow" },
	{ x = -8176, z = 3700, r = 190, wild = 0.95, tall = 1.25, dry = 0.75, name = "the wild vines" },
	{ x = -8131, z = 3608, r = 45, wild = 1, tall = 1.3, dry = 0.5, name = "summer house in the vines" },
}
Meadow.PLACES = PLACES

local function ss(a, b, v)
	local q = clamp((v - a) / (b - a), 0, 1)
	return q * q * (3 - 2 * q)
end
local function fbm(x, z, s)
	return noise(x, z, s) + 0.5 * noise(x * 2.1, z * 2.1, s + 3.3) + 0.25 * noise(x * 4.3, z * 4.3, s + 7.7)
end
Meadow.fbm = fbm

-- Palettes after the world tone, as plain numbers: palette[set index] = { r, g, b of the five colours, one after another }
local palette, landOf = nil, nil
local function prepare()
	palette, landOf = {}, {}
	for i, name in Biomes.ORDER do
		local land = LANDS[name] or LANDS.Meadow
		local flat = {}
		for k = 1, 5 do
			local c = Theme.worldTone(land[k])
			flat[k * 3 - 2], flat[k * 3 - 1], flat[k * 3] = c.R, c.G, c.B
		end
		palette[i], landOf[i] = flat, land
	end
end

-- The care of a spot: wild, height factor, dry, fresh, thin.
local cache = { x = nil, z = nil, wild = 0.5, tall = 1, dry = 0, fresh = 0, thin = 0 }
local function care(x, z)
	if cache.x == x and cache.z == z then return cache end
	local wild = clamp(0.5 + 0.55 * fbm(x / 95, z / 95, 61.3), 0.25, 0.85)
	-- a few stretches of country that nobody has touched
	wild += (0.97 - wild) * ss(0.3, 0.5, fbm(x / 420, z / 420, 17.9))
	local tall, dry, fresh, thin = 1, 0, 0, 0
	for _, p in PLACES do
		local dx, dz = math.abs(x - p.x), math.abs(z - p.z)
		local k = 0
		if p.hx then
			-- a walled place: short to 40 studs outside it, wild from about 90
			dx, dz = math.max(dx - p.hx, 0), math.max(dz - p.hz, 0)
			if dx < 110 and dz < 110 then k = 1 - ss(40, 90, math.sqrt(dx * dx + dz * dz) + 18 * noise(x / 34, z / 34, 5.5)) end
		else
			local d2 = dx * dx + dz * dz
			if d2 < p.r * p.r * 1.4 then k = 1 - ss(0.66, 1, math.sqrt(d2) / p.r + 0.22 * noise(x / 34, z / 34, 5.5)) end
		end
		if k > 0 then
			wild += (p.wild - wild) * k
			tall += ((p.tall or 1) - tall) * k
			dry += ((p.dry or 0) - dry) * k
			fresh += ((p.fresh or 0) - fresh) * k
			thin += ((p.thin or 0) - thin) * k
		end
	end
	cache.x, cache.z, cache.wild, cache.tall, cache.dry, cache.fresh, cache.thin = x, z, wild, tall, dry, fresh, thin
	return cache
end
Meadow.care = care

function Meadow.wildness(x, z)
	return care(x, z).wild
end

-- 0 short, 1 a tall stand
local function tallness(x, z)
	return clamp(0.5 + 1.15 * fbm(x / 62, z / 62, 21.7) + 0.35 * noise(x / 14, z / 14, 23.4), 0, 1)
end
Meadow.tallness = tallness

-- The mist look (Dec 24, settled by the owner): the same rule its ground repaint uses, so blades and ground stay one.
local LOOK = { Hue = 0.222, Saturation = 0.27, Most = 0.78, Value = 0.7, Mix = 0.88, Weeds = 0.82 }
local look = false
function Meadow.setLook(on)
	on = on == true
	if on == look then return false end
	look = on
	return true
end
local function toned(c)
	if not look then return c end
	local h, s, v = c:ToHSV()
	-- grey ash and purple heath keep their own colour, bare tan land most of it
	local mix = LOOK.Mix * ss(0.05, 0.13, h) * (1 - ss(0.4, 0.46, h)) * ss(0.08, 0.16, s)
	if mix <= 0 then return c end
	return c:Lerp(Color3.fromHSV(LOOK.Hue, math.min(s + LOOK.Saturation, LOOK.Most), v * LOOK.Value), mix)
end

function Meadow.lit(c)
	local g = c.R * 0.3 + c.G * 0.6 + c.B * 0.1
	local a, k = CFG.Grey, CFG.Lit
	return Color3.new(math.min(1, (c.R + (g - c.R) * a) * k), math.min(1, (c.G + (g - c.G) * a) * k), math.min(1, (c.B + (g - c.B) * a) * k))
end

-- By night the dark roots would swallow the whole meadow, so every part is painted a little brighter then. The
-- change goes in five steps through dusk and dawn; after each one the parts are painted again, a few a frame.
local painted = setmetatable({}, { __mode = "k" }) -- part -> its colour by day
local gain, queue, queueAt = 1, nil, 1
function Meadow.bright(c)
	if gain == 1 then return c end
	return Color3.new(math.min(1, c.R * gain), math.min(1, c.G * gain), math.min(1, c.B * gain))
end
function Meadow.paint(part, c)
	painted[part] = c
	part.Color = Meadow.bright(c)
end
function Meadow.setNight(share) -- 0 by day, 1 at night
	local g = 1 + math.round(share * 5) / 5 * CFG.Night
	if g == gain then return end
	gain, queue, queueAt = g, {}, 1
	for part in painted do table.insert(queue, part) end
end
function Meadow.repaint(most) -- every frame
	if not queue then return end
	for _ = 1, most do
		local part = queue[queueAt]
		if not part then queue = nil return end
		queueAt += 1
		if painted[part] then part.Color = Meadow.bright(painted[part]) end
	end
end

-- A lawn is short and thin, so its ground shows: the blades take the ground's own colour, a good deal brighter
-- because their dark roots are most of what you see (otherwise they turn black in shade and at night).
function Meadow.lawnColor(c, ground)
	local g, k = if ground then c:Lerp(ground, 0.8) else c, CFG.Lawn
	return Color3.new(math.min(1, g.R * k), math.min(1, g.G * k), math.min(1, g.B * k))
end

local spot = { color = Color3.new(), height = 1, tall = 0, wild = 0.5, kept = 0, density = 1, shade = 0, lawn = false, stands = 1, weeds = 1 }
local five = table.create(15, 0)
function Meadow.spot(x, y, z, groundKind)
	if not palette then prepare() end
	local m = Biomes.sample(x, y, z, groundKind)
	local w = m.w
	for k = 1, 15 do five[k] = 0 end
	local landTall, stands, weeds, shade = 0, 0, 0, 0
	for i, name in Biomes.ORDER do
		local wi = w[i]
		if wi > 0 then
			local p, land = palette[i], landOf[i]
			for k = 1, 15 do five[k] += wi * p[k] end
			landTall += wi * land.tall
			stands += wi * land.stands
			weeds += wi * land.weeds
			if name == "Forest" then shade = wi end
		end
	end
	local c = care(x, z)
	local wild = c.wild
	local t = tallness(x, z)
	local kept = 1 - ss(0.12, 0.3, wild)
	-- one smooth field of colour, the same for near blades and far patches
	local toFresh = clamp(0.5 + fbm(x / 130, z / 130, 41.1) + 0.7 * noise(x / 23, z / 23, 47.2), 0, 1)
	toFresh += (1 - toFresh) * c.fresh
	local toDry = math.max(0.85 * ss(0, 0.45, fbm(x / 150, z / 150, 43.9) + 0.3 * noise(x / 30, z / 30, 48.6)) * (1 - c.fresh), c.dry)
	local toGold = 0.42 * ss(0.66, 0.95, t)
	local mown = kept * 0.85
	local stripe = 0.35 + (if math.sin((x * 0.8 + z * 0.25) * 0.55) > 0 then 0.2 else 0)
	local old = 0.3 * ss(0.65, 1, wild)
	local dark = 0.65 * shade
	local out1, out2, out3 = 0, 0, 0
	for k = 1, 3 do
		local deep, fresh, dry, gold, cool = five[k], five[k + 3], five[k + 6], five[k + 9], five[k + 12]
		local v = deep + (fresh - deep) * toFresh
		v += (dry - v) * toDry
		v += (gold - v) * toGold
		v += (fresh + (deep - fresh) * stripe - v) * mown
		v += (dry - v) * old
		v += (cool - v) * dark
		if k == 1 then out1 = v elseif k == 2 then out2 = v else out3 = v end
	end
	spot.color = toned(Color3.new(out1, out2, out3))
	spot.tall, spot.wild, spot.kept, spot.shade, spot.lawn = t, wild, kept, shade, kept > 0.5
	local h = 0.72 + t
	h += (0.56 - h) * kept
	spot.height = h * (1 + 0.3 * ss(0.6, 1, wild)) * (1 - 0.3 * shade) * landTall * c.tall
	spot.density = m.density * (1 - c.thin)
	spot.stands, spot.weeds = stands, weeds
	return spot
end

-- Whether grass stands at a spot of thin ground. By noise, so near blades and far patches leave out the same drifts.
function Meadow.grows(x, z, density)
	if density >= 0.8 then return true end
	return clamp(noise(x / 11, z / 11, 77.4) * 0.8 + noise(x / 3.1, z / 3.1, 78.8) * 0.5 + 0.5, 0, 1) < density
end

---------------------------------------------------------------------------
-- Weeds and tall stands
---------------------------------------------------------------------------
local WILD = { "Bramble", "Thistle", "Nettle", "Bracken", "Parsley", "Thistle", "Mullein", "Bracken", "Dock", "Parsley", "Poppy" }
local OPEN = { "Dock", "Parsley", "Thistle", "Dandelion", "Poppy", "Mullein" }
local SHADE = { "Bracken", "Nettle", "Bramble", "Bracken" }
local function hash(i, j, s)
	return math.sin(i * 127.1 + j * 311.7 + s * 74.7) * 43758.5453 % 1
end

function Meadow.plants(cx, cz)
	local size = CFG.Tile
	local rng = Random.new(cx * 49979687 + cz * 67867967 + 6)
	local list = {}
	for _ = 1, CFG.WeedTries do
		local x, z = (cx + rng:NextNumber()) * size, (cz + rng:NextNumber()) * size
		local q, pick, a, b = rng:NextNumber(), rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
		local wild = care(x, z).wild
		if wild < 0.21 then
			if q < 0.09 then table.insert(list, { x = x, z = z, kind = "Dandelion", size = 0.75 + 0.2 * a, turn = b * 6.283, roll = a }) end
			continue
		end
		-- groups of one or two kinds with quiet grass between them
		local quiet = ss(-0.12, 0.2, fbm(x / 48, z / 48, 81.6))
		if quiet <= 0 then continue end
		local drift = ss(0, 0.35, fbm(x / 17, z / 17, 66.2))
		local far = ss(0.75, 0.95, wild)
		local tame, rough = 0.02 + 0.5 * drift, 0.05 + 0.75 * drift * drift
		if q > quiet * (tame + (rough - tame) * far) * (0.14 + 0.86 * ss(0.45, 0.9, wild)) then continue end
		local shade = Biomes.forestAt(x, z)
		local sort = floor(hash(floor(x / 12 + noise(x / 9, z / 9, 5.1)), floor(z / 12 + noise(x / 13, z / 13, 6.2)), if pick < 0.3 then 72 else 71) * 100)
		local kinds = if shade > 0.4 then SHADE elseif wild > 0.75 then WILD else OPEN
		table.insert(list, {
			x = x, z = z, kind = kinds[1 + sort % #kinds], turn = b * 6.283, roll = a,
			size = (0.78 + 0.5 * a) * (if wild > 0.75 then CFG.WeedScale else 1),
		})
	end
	for _ = 1, CFG.StandTries do -- tall patches with seed heads
		local x, z = (cx + rng:NextNumber()) * size, (cz + rng:NextNumber()) * size
		local q, a, b = rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
		if q > 1.8 * ss(0.54, 0.85, tallness(x, z)) or care(x, z).wild < 0.28 then continue end
		table.insert(list, { x = x, z = z, kind = if b > 0.5 then "Stand1" else "Stand2", size = 0.92 + 0.22 * a, turn = nil, roll = a, stand = q })
	end
	return list
end

-- Whether a plant of the list stands on this ground (asked once the ground is known).
function Meadow.plantGrows(p, s)
	if p.stand then return p.stand <= s.stands * ss(0.54, 0.85, s.tall) and s.shade < 0.4 end
	return p.roll * 7.31 % 1 < s.weeds
end

function Meadow.plantColor(p, s)
	if p.stand then
		if not palette then prepare() end
		return Meadow.lit(s.color:Lerp(toned(Color3.new(five[10], five[11], five[12])), if look then 0.6 else 0.35))
	end
	local v = (0.9 + 0.1 * p.roll) * (if look then LOOK.Weeds else 1)
	return Color3.new(v, v, v)
end

---------------------------------------------------------------------------
-- The turn that makes a mesh lean downwind (the meshes lean to their +X)
---------------------------------------------------------------------------
local yaw = nil
function Meadow.windYaw()
	if yaw then return yaw end
	local dx, dz = CFG.Wind.X, CFG.Wind.Z
	local m = ReplicatedStorage:FindFirstChild("WindField")
	local ok, x, z = pcall(function()
		return require(m).direction()
	end)
	if ok and type(x) == "number" and type(z) == "number" and x * x + z * z > 1e-4 then dx, dz = x, z end
	yaw = math.atan2(-dz, dx)
	return yaw
end
function Meadow.readWind() yaw = nil end

-- True when every mesh is there. Clump1Single and Sward1Single are only a test.
function Meadow.complete(folder)
	if not folder then return false end
	for name in MESH do
		local part = folder:FindFirstChild(name)
		if not (part and part:IsA("MeshPart")) and string.sub(name, -6) ~= "Single" then return false end
	end
	return true
end

return Meadow
]=====]
NEW.GrassRings = [=====[
--!native
--!optimize 2
-- GrassRings: the still part of the meadow, in rings round the player: thick cover near by, broad patches in the middle
-- distance, ragged ones to the horizon, and the weeds and tall stands beyond the moving blades.
-- Put this ModuleScript in ReplicatedStorage, named "GrassRings". Client only, owner: grass thread.
-- Used only by GrassSystem, in GrassCarpet's place once the meadow meshes are in the game (the same calls).
--
-- How it works
--   * Each ring has its own grid of square tiles and its own meshes; a patch is one part that never moves.
--   * A patch lies on the plane of its ground (a ray in the middle, four near the corners). Where one finds a road,
--     a wall or water, or the ground is too uneven, it is split into four smaller ones, the smallest are left out.
--   * Work is spread over frames inside a budget, nearest to where you are heading first.
--   * GrassTouch asks for the patches round an effect (Rings.near): those are split once more, so a burn has a
--     finer edge, and joined again when the grass has recovered.
--   * Spare parts are parked below the map and destroyed when they have not been needed for a while.

local Meadow = require(game:GetService("ReplicatedStorage"):WaitForChild("GrassMeadow"))
local MESH = Meadow.mesh

local Rings = {}

local CFG = {
	Corner = 0.42, -- where the four outer rays land (share of the patch's width from its middle)
	Root = 0.08, -- studs the roots stand in the ground
	Slack = 5, -- studs a tile must move past a ring's edge before it changes
	PlanInterval = 0.5, -- seconds between checks of which tiles should exist (each ring multiplies it by its Slow)
	Retry = 3, Retries = 6, -- ground that had not streamed in is asked for again
	Forget = 1.6, -- tiles further out than this many times the ring's reach are forgotten
	ClearShow = 0.3, -- height left inside a clearing (share)
	SpareKeep = 20, -- spare parts of one mesh that are always kept
	SpareAfter = 20, -- seconds after which spares above that go, a few a frame
}
-- Tile = studs a side, N x N patches in it, Meshes = the mesh names, Height = studs at height factor 1, Wide = patch
-- width over its cell, Splits = how often it may be cut in four, Uneven = studs its middle may stand off the corners
local RINGS = {
	{ Name = "Sward", Tile = 16, N = 3, Meshes = { "Sward1", "Sward2" }, Lawn = { "Lawn1", "Lawn2" }, Height = 1.5, Wide = 1.2, Splits = 1, Uneven = 0.6, Slow = 1, Low = 0.84 },
	{ Name = "Plants", Tile = 16, N = 0, Slow = 1 },
	{ Name = "Broad", Tile = 20, N = 2, Meshes = { "Broad1", "Broad2" }, Height = 1.75, Wide = 1.22, Splits = 2, Uneven = 0.9, Slow = 2 },
	{ Name = "Horizon", Tile = 32, N = 1, Meshes = { "Horizon1", "Horizon2" }, Height = 1.9, Wide = 1.16, Splits = 1, Uneven = 2.4, Slow = 5, Far = true },
}
local PARK_DEPTH = -20000

local groundAt, edgeDistance, folder
local templates, pools, spareSince = {}, {}, {} -- by mesh name
local clearings = {}
local parts, planNext = 0, 0
local windYaw = 0
for i, ring in RINGS do
	ring.i, ring.from, ring.to, ring.tiles, ring.work, ring.workAt, ring.planAt = i, 0, 0, {}, {}, 1, 0
end

local function key(cx, cz)
	return cx * 131072 + cz
end

---------------------------------------------------------------------------
-- Parts
---------------------------------------------------------------------------
local parkParts, parkCFrames = {}, {}
local function flushPark()
	if #parkParts == 0 then return end
	workspace:BulkMoveTo(parkParts, parkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(parkParts)
	table.clear(parkCFrames)
end
local moveParts, moveCFrames = {}, {}
local function flushMoves()
	if #moveParts == 0 then return end
	workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(moveParts)
	table.clear(moveCFrames)
end

local function take(name)
	flushPark() -- a spare still waiting to be parked would be parked again after it was placed
	parts += 1
	local entry = table.remove(pools[name])
	if entry then return entry end
	return { part = templates[name]:Clone(), name = name, w = 0, h = 0, color = nil }
end

local function give(entry)
	parts -= 1
	local at = entry.part.Position
	table.insert(parkParts, entry.part)
	table.insert(parkCFrames, CFrame.new(at.X, PARK_DEPTH, at.Z))
	table.insert(pools[entry.name], entry)
end

-- Spares nobody has needed for a while are destroyed, a few a frame.
local function trim(now)
	local left = 6
	for name, pool in pools do
		if #pool <= CFG.SpareKeep then
			spareSince[name] = now
		elseif now - (spareSince[name] or now) > CFG.SpareAfter then
			while left > 0 and #pool > CFG.SpareKeep do
				table.remove(pool).part:Destroy()
				left -= 1
			end
		elseif not spareSince[name] then
			spareSince[name] = now
		end
		if left <= 0 then return end
	end
end

---------------------------------------------------------------------------
-- Placing: which patches a tile holds (worked out once, then remembered)
---------------------------------------------------------------------------
local OFFSETS = { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } }

local function placePatch(ring, set, x, z, size, splits, topY)
	local depth = ring.Far and 1200 or nil
	local pos, solid, ground, kind = groundAt(x, z, topY, depth)
	set.solid = set.solid or solid
	if not pos and not solid then
		set.missing = true
		return
	end
	local o = size * CFG.Corner
	local heights = {}
	local grows, any = pos ~= nil, pos ~= nil
	for i, at in OFFSETS do
		local p, s = groundAt(x + at[1] * o, z + at[2] * o, topY, depth)
		if p then
			heights[i] = p.Y
			any = true
		else
			grows = false
			if not s then set.missing = true end
		end
	end
	if not any then return end
	local mean = 0
	if grows then
		mean = (heights[1] + heights[2] + heights[3] + heights[4]) / 4
		if math.abs(pos.Y - mean) > ring.Uneven then grows = false end
	end
	if not grows then
		if splits > 0 then
			local q = size / 4
			for _, at in OFFSETS do
				placePatch(ring, set, x + at[1] * q, z + at[2] * q, size / 2, splits - 1, topY)
			end
		end
		return
	end
	local r1, r2, r3, pick = set.rng:NextNumber(), set.rng:NextNumber(), set.rng:NextNumber(), set.rng:NextNumber()
	local s = Meadow.spot(x, pos.Y, z, kind)
	if not Meadow.grows(x, z, s.density) then return end
	local gx = (heights[3] + heights[4] - heights[1] - heights[2]) / (4 * o)
	local gz = (heights[2] + heights[4] - heights[1] - heights[3]) / (4 * o)
	local up = Vector3.new(-gx, 1, -gz).Unit
	local names = if s.lawn and ring.Lawn then ring.Lawn else ring.Meshes
	local shade = 0.95 + 0.1 * r1
	local c = if s.lawn then Meadow.lawnColor(s.color, ground) else Meadow.lit(s.color)
	table.insert(set.patches, {
		-- the lower of the two heights: a patch may stand a little deep, it never floats
		plane = CFrame.fromMatrix(Vector3.new(x, math.min(pos.Y, mean), z), up:Cross(Vector3.zAxis).Unit, up),
		turn = windYaw + (r2 - 0.5) * 1.1,
		x = x, y = pos.Y, z = z, size = size,
		w = size * ring.Wide,
		h = ring.Height * s.height * (0.9 + 0.2 * r3),
		color = Color3.new(math.min(1, c.R * shade), math.min(1, c.G * shade), math.min(1, c.B * shade)),
		ground = ground,
		name = names[1 + math.floor(pick * #names * 0.9999)],
	})
end

local function placePlant(set, plant, topY)
	local pos, solid, ground, kind = groundAt(plant.x, plant.z, topY)
	set.solid = set.solid or solid
	if not pos then
		if not solid then set.missing = true end
		return
	end
	local s = Meadow.spot(plant.x, pos.Y, plant.z, kind)
	if not Meadow.plantGrows(plant, s) then return end
	local name = if plant.stand then plant.kind else plant.kind .. "Far"
	local mesh = MESH[name]
	table.insert(set.patches, {
		plane = CFrame.new(plant.x, pos.Y, plant.z),
		turn = plant.turn or (windYaw + (plant.roll - 0.5) * 1.1),
		x = plant.x, y = pos.Y, z = plant.z, size = 2, plant = true,
		w = mesh.W * plant.size, h = mesh.H * plant.size * math.clamp(s.height, 0.7, 1.15),
		color = Meadow.plantColor(plant, s), ground = ground, name = name,
	})
end

local function newSet(ring, tile)
	return {
		patches = {}, cell = 0, solid = false, missing = false, done = false, tries = 0, plants = nil,
		rng = Random.new(tile.cx * 15485863 + tile.cz * 32452843 + ring.i),
	}
end

-- Places cells until the set is whole (true) or the time is up (false).
local function growSet(ring, tile, set, topY, stopAt)
	if ring.N == 0 then
		if not set.plants then set.plants = Meadow.plants(tile.cx, tile.cz) end
		while set.cell < #set.plants do
			if os.clock() >= stopAt then return false end
			set.cell += 1
			placePlant(set, set.plants[set.cell], topY)
		end
		set.plants = nil
		set.done = true
		return true
	end
	local n = ring.N
	local size = ring.Tile / n
	local x0, z0 = tile.cx * ring.Tile, tile.cz * ring.Tile
	while set.cell < n * n do
		if os.clock() >= stopAt then return false end
		local i, j = set.cell // n, set.cell % n
		set.cell += 1
		local jx, jz = (set.rng:NextNumber() - 0.5) * 0.2, (set.rng:NextNumber() - 0.5) * 0.2
		placePatch(ring, set, x0 + (i + 0.5 + jx) * size, z0 + (j + 0.5 + jz) * size, size, ring.Splits, topY)
	end
	set.done = true
	return true
end

---------------------------------------------------------------------------
-- Showing
---------------------------------------------------------------------------
local function clearShare(p)
	for _, c in clearings do
		local dx, dz = p.x - c.x, p.z - c.z
		local reach = c.r + p.size * 0.5
		if dx * dx + dz * dz < reach * reach then return CFG.ClearShow end
	end
	return 1
end

local function dressOne(p, show, tint)
	local entry = p.entry
	if not entry then
		entry = take(p.name)
		p.entry = entry
	end
	p.show, p.tint = show, tint
	local mesh, part = MESH[p.name], entry.part
	local w, h = p.w, p.h * show * math.min(p.tH or 1, p.tW or 1) * clearShare(p)
	if entry.w ~= w or entry.h ~= h then
		entry.w, entry.h = w, h
		part.Size = Vector3.new(w * mesh.Size.X, h * mesh.Size.Y, w * mesh.Size.Z)
	end
	local color = p.tC
	if not color then
		color = p.color
		if tint > 0 and p.ground then
			-- a little brighter than the ground itself, because the meshes darken their own roots
			local g, k = p.ground, Meadow.CFG.Lit
			color = color:Lerp(Color3.new(math.min(1, g.R * k), math.min(1, g.G * k), math.min(1, g.B * k)), tint)
		end
	end
	if entry.color ~= color then
		entry.color = color
		Meadow.paint(part, color)
	end
	local off = mesh.Off
	local cf = p.plane
	if p.lx then -- pressed over: hinged at the root
		cf *= CFrame.fromAxisAngle(Vector3.new(p.lz, 0, -p.lx), p.lean)
	end
	cf = cf * CFrame.Angles(0, p.turn, 0) * CFrame.new(w * off.X, h * off.Y - CFG.Root, w * off.Z)
	if part.Parent ~= folder then
		part.CFrame = cf
		part.Parent = folder
	else
		table.insert(moveParts, part)
		table.insert(moveCFrames, cf)
	end
end

local function dropOne(p)
	if p.entry then
		give(p.entry)
		p.entry = nil
	end
end

-- a patch split for an effect: its four quarters stand in its place
local function split(p)
	if p.kids then return p.kids end
	local kids = {}
	local q = p.size / 4
	for _, at in OFFSETS do
		local plane = p.plane * CFrame.new(at[1] * q, 0, at[2] * q)
		table.insert(kids, {
			plane = plane, turn = p.turn + (at[1] + at[2] * 2) * 0.13, x = plane.X, y = plane.Y, z = plane.Z,
			size = p.size / 2, w = p.w / 2, h = p.h, color = p.color, ground = p.ground, name = p.name,
		})
	end
	p.kids = kids
	dropOne(p)
	return kids
end

local function dress(ring, set, band)
	local show, tint = band.show, band.tint
	for _, p in set.patches do
		if p.kids then
			local busy = false
			for _, kid in p.kids do busy = busy or kid.busy end
			if busy then
				for _, kid in p.kids do dressOne(kid, show, tint) end
				continue
			end
			for _, kid in p.kids do dropOne(kid) end
			p.kids = nil
		end
		dressOne(p, show, tint)
	end
end

local function undress(set)
	for _, p in set.patches do
		dropOne(p)
		if p.kids then
			for _, kid in p.kids do dropOne(kid) end
		end
	end
end

-- Brings a tile to its wanted band. Returns false when the time ran out first.
local function workTile(ring, tile, topY, now, stopAt)
	local want = tile.want
	if not want then return true end
	local set = tile.set
	if set and tile.shown ~= want then set.tries, tile.retryAt = 0, 0 end
	if set and set.done and set.missing and now >= tile.retryAt and set.tries < CFG.Retries then
		-- part of its ground was not there last time: place it again (the old patches stay up meanwhile)
		local fresh = tile.fresh
		if not fresh then
			fresh = newSet(ring, tile)
			fresh.tries = set.tries + 1
			tile.fresh = fresh
		end
		if not growSet(ring, tile, fresh, topY, stopAt) then return false end
		tile.fresh = nil
		tile.retryAt = now + CFG.Retry * (fresh.tries + 1)
		set = fresh
	elseif not set then
		set = newSet(ring, tile)
		tile.set = set
	end
	if not set.done then
		if not growSet(ring, tile, set, topY, stopAt) then return false end
		tile.retryAt = now + CFG.Retry
	end
	if tile.shownSet and tile.shownSet ~= set then
		undress(tile.shownSet)
		flushPark()
	end
	tile.set = set
	dress(ring, set, ring.bands[want])
	tile.shownSet, tile.shown, tile.dirty = set, want, false
	return true
end

local function hideTile(tile)
	if tile.shownSet then undress(tile.shownSet) end
	tile.shownSet, tile.shown, tile.want = nil, nil, nil
end

---------------------------------------------------------------------------
-- Which tiles should exist
---------------------------------------------------------------------------
local function rawBand(ring, d)
	if d < ring.from or d > ring.to then return nil end
	for i, band in ring.bands do
		if d <= band.upTo then return i end
	end
	return nil
end
local function bandFor(ring, d, now)
	local b = rawBand(ring, d)
	-- a tile that is shown holds on a little; a new one appears at once, so no gap opens between two rings
	if now and b ~= now and (rawBand(ring, d - CFG.Slack) == now or rawBand(ring, d + CFG.Slack) == now) then return now end
	return b
end

local function needsWork(tile, now)
	if tile.shown ~= tile.want or tile.dirty then return true end
	local set = tile.shownSet
	return set ~= nil and set.missing and set.tries < CFG.Retries and now >= tile.retryAt
end
local byLead = function(a, b) return a.s < b.s end

local function planRing(ring, here, lead, now)
	local size = ring.Tile
	local ccx, ccz = math.floor(here.X / size), math.floor(here.Z / size)
	local reach = if ring.to > 0 then math.ceil(ring.to * 1.25 / size) else -1
	table.clear(ring.work)
	ring.workAt = 1
	local forget = (ring.to * CFG.Forget) ^ 2
	for k, tile in ring.tiles do
		if math.abs(tile.cx - ccx) > reach or math.abs(tile.cz - ccz) > reach then
			if tile.want then hideTile(tile) end
			local dx, dz = tile.x - here.X, tile.z - here.Z
			if dx * dx + dz * dz > forget then ring.tiles[k] = nil end
		end
	end
	local scale = size / 16 -- the ragged edge is drawn in tiles of 16 studs, the same for every ring
	local far2 = (ring.to * 1.25) ^ 2
	for cx = ccx - reach, ccx + reach do
		for cz = ccz - reach, ccz + reach do
			local x, z = (cx + 0.5) * size, (cz + 0.5) * size
			local dx, dz = x - here.X, z - here.Z
			local d2 = dx * dx + dz * dz
			local k = key(cx, cz)
			local tile = ring.tiles[k]
			local want = nil
			if d2 < far2 then want = bandFor(ring, edgeDistance(math.sqrt(d2), cx * scale, cz * scale), tile and tile.want) end
			if not want then
				if tile and tile.want then hideTile(tile) end
			else
				if not tile then
					tile = { cx = cx, cz = cz, x = x, z = z, s = 0, retryAt = 0 }
					ring.tiles[k] = tile
				end
				tile.want = want
				if needsWork(tile, now) then
					local lx, lz = x - lead.X, z - lead.Z
					tile.s = lx * lx + lz * lz
					table.insert(ring.work, tile)
				end
			end
		end
	end
	flushPark()
	table.sort(ring.work, byLead)
end

---------------------------------------------------------------------------
-- For GrassSystem: the same calls as GrassCarpet
---------------------------------------------------------------------------
-- deps: groundAt(x, z, topY, depth), edgeDistance(d, cx, cz), folder
function Rings.setup(deps)
	groundAt, edgeDistance, folder = deps.groundAt, deps.edgeDistance, deps.folder
end

-- source = the folder with the meadow meshes. Returns true when all of them are there.
function Rings.load(source)
	Rings.clearAll()
	for _, pool in pools do
		for _, entry in pool do entry.part:Destroy() end
	end
	table.clear(pools)
	table.clear(templates)
	if not Meadow.complete(source) then return false end
	for name in MESH do
		local mesh = source:FindFirstChild(name)
		if mesh then
			local t = mesh:Clone()
			t.Name = "Meadow"
			t.Anchored, t.Massless, t.Locked = true, true, true
			t.CanCollide, t.CanQuery, t.CanTouch, t.CastShadow = false, false, false, false
			t.Material = Enum.Material.Plaster -- matt: SmoothPlastic mirrors the low sun
			templates[name], pools[name] = t, {}
		end
	end
	windYaw = Meadow.windYaw()
	return true
end

-- near = how far the moving blades reach; r = { Sward, Plants, Broad, Horizon } in studs (0 = that ring is off).
function Rings.setRange(near, r)
	local last = nil
	local from = 0
	for i, ring in RINGS do
		local to = r[ring.Name] or 0
		if ring.Name == "Plants" then
			ring.from, ring.to = near, to
			ring.bands = { { upTo = to, show = 1, tint = 0 } }
		else
			ring.from, ring.to = math.max(0, from), to
			ring.bands = { { upTo = to, show = 1, tint = 0 } }
			if ring.Low then table.insert(ring.bands, 1, { upTo = near * 0.85, show = ring.Low, tint = 0 }) end
			if to > 0 then
				-- the next ring starts early enough that no gap can open between two grids of tiles
				local after = RINGS[i + 1]
				if after and after.Name == "Plants" then after = RINGS[i + 2] end
				from = if after then to - (ring.Tile + after.Tile) * 0.6 else to
				last = ring
			end
		end
		ring.planAt = 0
	end
	-- the very edge sinks and takes the ground's colour, so the field has no visible end
	if last then
		local b = last.bands[#last.bands]
		b.upTo = last.to * 0.7
		table.insert(last.bands, { upTo = last.to * 0.82, show = 0.8, tint = 0.35 })
		table.insert(last.bands, { upTo = last.to * 0.92, show = 0.55, tint = 0.65 })
		table.insert(last.bands, { upTo = last.to, show = 0.3, tint = 0.9 })
	end
end

function Rings.step(here, lead, now, budgetMs)
	local stopAt = os.clock() + budgetMs / 1000
	-- at most one ring is planned in a frame
	for k = 1, #RINGS do
		planNext = planNext % #RINGS + 1
		local ring = RINGS[planNext]
		local cx, cz = math.floor(here.X / ring.Tile), math.floor(here.Z / ring.Tile)
		if now >= ring.planAt or ((cx ~= ring.cx or cz ~= ring.cz) and now >= (ring.soonest or 0)) then
			ring.planAt, ring.cx, ring.cz = now + CFG.PlanInterval * ring.Slow, cx, cz
			ring.soonest = now + 0.1 * ring.Slow
			planRing(ring, here, lead, now)
			stopAt = math.max(stopAt, os.clock() + budgetMs / 3000) -- always get at least a little placed
			break
		end
	end
	for _, ring in RINGS do
		local topY = here.Y + (if ring.Far then 600 else 200)
		while ring.workAt <= #ring.work and os.clock() < stopAt do
			if not workTile(ring, ring.work[ring.workAt], topY, now, stopAt) then break end
			ring.workAt += 1
		end
	end
	trim(now)
	flushPark()
	flushMoves()
end

local function eachTile(ring, x0, z0, x1, z1, fn)
	for cx = math.floor(x0 / ring.Tile), math.floor(x1 / ring.Tile) do
		for cz = math.floor(z0 / ring.Tile), math.floor(z1 / ring.Tile) do
			local tile = ring.tiles[key(cx, cz)]
			if tile then fn(tile) end
		end
	end
end

local function touch(c)
	local reach = c.r + 8
	for _, ring in RINGS do
		if ring.Far then continue end
		eachTile(ring, c.x - reach, c.z - reach, c.x + reach, c.z + reach, function(tile) tile.dirty = true end)
		ring.planAt = 0
	end
end

-- Map parts arrived over this box after its tiles were placed: place them again (the old patches stay up meanwhile).
function Rings.late(x0, z0, x1, z1)
	local at = os.clock() + CFG.Retry
	for _, ring in RINGS do
		if ring.to <= 0 then continue end
		eachTile(ring, x0, z0, x1, z1, function(tile)
			for _, slot in { "set", "fresh" } do
				local set = tile[slot]
				if set then set.missing, set.tries = true, 0 end
			end
			tile.retryAt = at
		end)
	end
end

function Rings.clear(id, x, z, r)
	local c = { x = x, z = z, r = r }
	clearings[id] = c
	touch(c)
end
function Rings.unclear(id)
	local c = clearings[id]
	if not c then return end
	clearings[id] = nil
	touch(c)
end
function Rings.dip() end -- cuts are GrassTouch's work here

function Rings.clearAll()
	for _, ring in RINGS do
		for _, tile in ring.tiles do hideTile(tile) end
		table.clear(ring.tiles)
		table.clear(ring.work)
		ring.workAt, ring.planAt = 1, 0
	end
	flushPark()
end

-- parts shown, tiles still waiting
function Rings.stats()
	local waiting = 0
	for _, ring in RINGS do waiting += math.max(0, #ring.work - ring.workAt + 1) end
	return parts, waiting
end

---------------------------------------------------------------------------
-- For GrassTouch
---------------------------------------------------------------------------
-- The shown patches and plants within r of a spot. fine: patches are split in four first.
function Rings.near(x, z, r, fine)
	local list = {}
	for _, ring in RINGS do
		if ring.Name ~= "Sward" and ring.Name ~= "Plants" then continue end
		eachTile(ring, x - r - 8, z - r - 8, x + r + 8, z + r + 8, function(tile)
			local set = tile.shownSet
			if not set then return end
			for _, p in set.patches do
				local dx, dz = p.x - x, p.z - z
				local reach = r + p.size * 0.6
				if dx * dx + dz * dz > reach * reach then continue end
				if p.plant or not (fine or p.kids) then
					table.insert(list, p)
				else
					local whole = p.kids == nil
					local show, tint = p.show or 1, p.tint or 0
					for _, kid in split(p) do
						if whole then dressOne(kid, show, tint) end
						table.insert(list, kid)
						kid.tile = tile
					end
				end
				p.tile = tile
			end
		end)
	end
	return list
end

-- Shows a patch as its touch says now (tH height, tC colour, lean): only when it is on screen.
function Rings.apply(p)
	if p.entry then dressOne(p, p.show or 1, p.tint or 0) end
end

-- Its grass has recovered: quarters are joined again when their tile is next dressed.
function Rings.settle(p)
	p.busy = nil
	if p.tile then p.tile.dirty = true end
end

function Rings.flush()
	flushPark()
	flushMoves()
end

Rings.CFG = CFG
Rings.RINGS = RINGS

return Rings
]=====]
NEW.GrassTouch = [=====[
--!native
--!optimize 2
-- GrassTouch: what the grass does when a move touches it. Listens to WorldTouch.
-- Put this ModuleScript in ReplicatedStorage, named "GrassTouch". Client only, owner: grass thread. Used by GrassSystem.
--
-- The owner's rule (Dec 24): subtle, unless a power move is unleashed. The move says so itself: below WorldTouch.POWER
-- grass bends and a few blades are nicked or singed, from there up it is cut, scorched or laid flat.
--
-- How it works
--   * A touch gathers the blades (GrassSystem) and still patches (GrassRings) it can reach, each with the moment it is
--     reached (WorldTouch.field against WorldTouch.reach).
--   * When its moment comes a blade starts a script: a few steps of height and colour, then it recovers. Between
--     steps nothing is written, so burnt grass costs nothing while it waits to grow back.
--   * tH (height share), tC (colour) and tW (lowered under a warning) live on the blade or patch itself. GrassSystem
--     and GrassRings read them whenever they dress it, so a burn is still there when you walk away and come back.
-- API: Touch.start(deps), Touch.stop(), Touch.reset(), Touch.step(now), Touch.mow(position, radius), Touch.tread(root, x, y, z),
-- Touch.setLevel(0..3), Touch.stats()

local WorldTouch = require(game:GetService("ReplicatedStorage"):WaitForChild("WorldTouch"))

local Touch = {}

local CHAR, EMBER, BROWN = Color3.fromRGB(30, 26, 23), Color3.fromRGB(255, 122, 36), Color3.fromRGB(128, 88, 48)
local FROST, WITHER = Color3.fromRGB(214, 228, 236), Color3.fromRGB(146, 120, 78)

-- A script is a list of steps { seconds after it starts, height share, colour, how far to that colour }; Back = seconds
-- it then takes to recover, in Steps steps. Rank: a stronger script replaces a weaker one, never the other way round.
local SCRIPTS = {
	Nick = { Rank = 1, { 0, 0.66 }, Hold = 18, Back = 8, Steps = 3 },
	Stand = { Rank = 1, { 0, 1.12 }, Hold = 0.3, Back = 0.1, Steps = 1 },
	Singe = { Rank = 2, { 0, 0.94, EMBER, 0.5 }, { 0.18, 0.86, BROWN, 0.6 }, Hold = 12, Back = 6, Steps = 3 },
	Damp = { Rank = 2, { 0, 1, Color3.new(), 0.14 }, Hold = 2, Back = 1.5, Steps = 2 },
	Chill = { Rank = 2, { 0, 1, FROST, 0.35 }, Hold = 3, Back = 2, Steps = 2 },
	Spot = { Rank = 3, { 0, 0.8, EMBER, 0.7 }, { 0.12, 0.62, CHAR, 0.9 }, Hold = 1.4, Back = 0.8, Steps = 4 },
	Trod = { Rank = 1, { 0, 0.42 }, Hold = 9, Back = 4, Steps = 3 },
	Flat = { Rank = 3, { 0, 0.5 }, Hold = 3, Back = 2.5, Steps = 4 },
	Wet = { Rank = 4, { 0, 0.55, Color3.new(), 0.34 }, Hold = 4, Back = 4, Steps = 5 },
	Frozen = { Rank = 4, { 0, 1, FROST, 0.4 }, { 0.25, 0.96, FROST, 0.78 }, Hold = 7, Back = 4, Steps = 5 },
	Withered = { Rank = 5, { 0, 0.92, WITHER, 0.45 }, { 0.5, 0.7, WITHER, 0.85 }, Hold = 40, Back = 16, Steps = 6 },
	Mown = { Rank = 5, { 0, 0.3 }, Hold = 20, Back = 25, Steps = 6 },
	Star = { Rank = 5, { 0, 0.8, EMBER, 0.85 }, { 0.15, 0.3, CHAR, 1 }, Hold = 6, Back = 3, Steps = 5 },
	Glow = { Rank = 2, { 0, 0.98, EMBER, 0.9 }, { 0.8, 0.96, EMBER, 0.6 }, { 1.8, 0.95, EMBER, 0.35 }, { 3, 0.95, BROWN, 0.35 }, Hold = 3, Back = 2, Steps = 3 },
	Burnt = { Rank = 6, { 0, 0.85, EMBER, 0.85 }, { 0.3, 0.5, EMBER, 0.4 }, { 0.55, 0.32, CHAR, 0.85 }, { 1.1, 0.24, CHAR, 1 }, Hold = 45, Back = 22, Steps = 7 },
}
Touch.SCRIPTS = SCRIPTS

local LEVELS = { -- Most = blades and patches under a script at once, Writes = steps written per frame, Fine = patches split, Bits = share of clippings
	[0] = { Most = 90, Writes = 16, Fine = false, Bits = 0 },
	{ Most = 180, Writes = 24, Fine = false, Bits = 0.5 },
	{ Most = 360, Writes = 36, Fine = true, Bits = 1 },
	{ Most = 640, Writes = 48, Fine = true, Bits = 1 },
}

local D -- what GrassSystem lends: see Touch.start
local level = LEVELS[2]
local jobs = {} -- touches still spreading: { touch, list, at }
local running, cursor = {}, 0 -- things under a script
local lows = {} -- warnings: { touch, list }
local holds = {} -- presses that last: { touch, list, nextAt }
local stopListening = nil

local function show(o)
	if o.pos then D.blade(o) else D.rings.apply(o) end
end

local function begin(o, name, now)
	local script = SCRIPTS[name]
	local old = o.script
	if old and SCRIPTS[old].Rank > script.Rank then return end
	if old == name and now - o.sAt < 1.5 then return end -- a fire that widens does not light the same blade twice
	if not old then
		if #running >= level.Most then
			-- a nick is not worth ending something for, and what only just began is left alone
			if script.Rank <= 2 or now - running[1].sAt < 2 then return end
			local first = table.remove(running, 1)
			first.script, first.tH, first.tC, first.busy = nil, nil, nil, first.tW and true or nil
			show(first)
			if not first.pos and not first.tW then D.rings.settle(first) end
		end
		table.insert(running, o)
	end
	o.script, o.busy, o.sAt, o.sStep = name, true, now, 1
	if script.Rank >= 5 and o.pos then D.dropFlower(o) end
end

-- Does the step that is due. Returns "wrote" when it did, "done" when the thing has recovered.
local function advance(o, now)
	local s = SCRIPTS[o.script]
	local t = now - o.sAt
	local i = o.sStep
	local step = s[i]
	if step then
		if t < step[1] then return nil end
		o.tH = if step[2] ~= 1 then step[2] else nil
		o.tC = if step[3] then o.color:Lerp(step[3], step[4]) else nil
		o.sStep = i + 1
		show(o)
		return "wrote"
	end
	local last = s[#s]
	local k = i - #s -- 1 .. Steps
	-- neighbours do not all recover in the same frame
	local late = ((o.phase or o.turn or 0) * 7.919 % 1) * math.min(4, s.Back * 0.4)
	if t < last[1] + s.Hold + late + s.Back * (k - 1) / s.Steps then return nil end
	if k >= s.Steps then
		o.script, o.tH, o.tC, o.busy = nil, nil, nil, o.tW and true or nil
		show(o)
		if not o.pos and not o.tW then D.rings.settle(o) end
		return "done"
	end
	local u = k / s.Steps
	o.tH = last[2] + (1 - last[2]) * u
	-- young grass comes up green long before it is tall
	o.tC = if last[3] then o.color:Lerp(last[3], last[4] * (1 - u) ^ 2) else nil
	o.sStep = i + 1
	show(o)
	return "wrote"
end

---------------------------------------------------------------------------
-- What a touch does
---------------------------------------------------------------------------
local function gather(touch, size, fine)
	local list = {}
	local x, z, r = touch.position.X, touch.position.Z, size + 1
	if touch.direction then
		x += touch.direction.X * touch.length / 2
		z += touch.direction.Z * touch.length / 2
		r = touch.length / 2 + math.max(size, touch.spread) + 1
	end
	local function add(o, ox, oz)
		local f = WorldTouch.field(touch, ox, oz)
		if f <= size then table.insert(list, { o = o, f = f }) end
	end
	D.each(Vector3.new(x, touch.position.Y, z), r, function(b) add(b, b.pos.X, b.pos.Z) end)
	for _, p in D.rings.near(x, z, r, fine and level.Fine) do
		if math.abs(p.y - touch.position.Y) < 8 then add(p, p.x, p.z) end
	end
	return list
end
local byField = function(a, b) return a.f < b.f end

-- Runs script `name` through everything within the touch as it spreads. share = how many of them (1 = all).
local function spread(touch, name, size, share, fine)
	local list = gather(touch, size, fine)
	if share < 1 then
		for i = #list, 1, -1 do
			local o = list[i].o
			-- light touches leave the still patches alone: a whole patch is no "few blades"
			if not o.pos or (o.phase * 31.7) % 1 > share then
				list[i] = list[#list]
				list[#list] = nil
			end
		end
	end
	table.sort(list, byField)
	table.insert(jobs, { touch = touch, name = name, list = list, at = 1 })
	return list
end

local function lay(touch, o, amount)
	-- presses a blade over: away from the middle, or along the line
	if not o.pos then return end
	local dx, dz
	if touch.direction then
		dx, dz = touch.direction.X, touch.direction.Z
	else
		dx, dz = o.pos.X - touch.position.X, o.pos.Z - touch.position.Z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < 0.05 then dx, dz = 1, 0 else dx, dz = dx / d, dz / d end
	end
	o.pushX, o.pushZ = dx, dz
	if o.flat < amount then o.flat = amount end
end

-- Bends the grass along a line, or in a ring when the touch has no line.
local function sweepOr(touch, strength, seconds)
	if touch.direction then
		D.sweep(touch.position, touch.direction, touch.length, math.max(touch.size, touch.spread) * 2, strength, seconds)
	else
		D.impulse(touch.position, touch.size + 1, strength, seconds)
	end
end

local function clippings(list, count)
	count = math.floor(count * level.Bits + 0.5)
	for _, e in list do
		if count <= 0 then return end
		if e.o.pos and D.clip(e.o) then count -= 1 end
	end
end

local ON = {}

function ON.Cut(t, power, widened)
	if power then
		sweepOr(t, 0.9, 0.6)
		clippings(spread(t, "Mown", t.size, 1, true), 14)
	else
		sweepOr(t, 0.3 + 0.35 * t.strength, 0.5)
		local list = spread(t, "Nick", t.size, 0.2, false)
		while #list > 4 do table.remove(list) end
		clippings(list, 4)
	end
end

function ON.Burn(t, power, widened)
	if power then
		spread(t, "Burnt", t.size, 1, true)
	else
		spread(t, "Singe", t.size, 0.35, false)
		if not widened then D.impulse(t.position, t.size + 1.5, 0.22, 0.4) end
	end
end

-- The mark of a strong bolt: a black star with uneven rays, a few blades still glowing at its rim.
-- Its rays reach a little less than twice the bolt's size.
local function star(t)
	local reach = math.max(t.size * 2, 4)
	local wide = table.clone(t)
	wide.size, wide.steps = reach, { { from = 0, to = reach, t0 = t.t0, seconds = 0.1 } }
	local turn = (t.position.X * 0.37 + t.position.Z * 0.61) % math.pi -- no two stars lie the same way
	local black, rim = {}, {}
	for _, e in gather(wide, reach, true) do
		local o = e.o
		local dx, dz = (o.pos and o.pos.X or o.x) - t.position.X, (o.pos and o.pos.Z or o.z) - t.position.Z
		local a = math.atan2(dz, dx) + turn
		local ray = math.abs(math.cos(a * 3.5 + 0.35 * math.sin(a * 2))) ^ 5 * (0.8 + 0.2 * math.sin(a * 2 + turn * 5))
		local out = math.sqrt(dx * dx + dz * dz) - reach * (0.27 + 0.6 * ray)
		if out < 0 then
			table.insert(black, e)
		elseif out < 1.3 and o.pos and #rim < 6 and (o.phase * 31.7) % 1 < 0.25 then
			table.insert(rim, e)
		end
	end
	table.sort(black, byField)
	table.insert(jobs, { touch = wide, name = "Star", list = black, at = 1 })
	table.insert(jobs, { touch = wide, name = "Glow", list = rim, at = 1 })
end

function ON.Bolt(t, power)
	if power then
		D.impulse(t.position, t.size * 2, 0.95, 0.55)
		star(t)
	else
		D.impulse(t.position, 4, 0.4, 0.4)
		local spot = table.clone(t)
		spot.size, spot.steps = 1.15, { { from = 0, to = 1.15, t0 = t.t0, seconds = 0.05 } }
		spread(spot, "Spot", 1.15, 1, true)
	end
end

local function pressAll(t, size, name, amount)
	for _, e in spread(t, name, size, 1, false) do e.lay = amount end
end

function ON.Water(t, power)
	sweepOr(t, if power then 1 else 0.3 + 0.3 * t.strength, t.seconds + 0.4)
	if power then
		-- soaked and laid flat in the middle, only here and there at the rim, so the edge fades out unevenly
		local rim = {}
		local list = gather(t, t.size, false)
		for i = #list, 1, -1 do
			local e = list[i]
			local o = e.o
			local dry = math.clamp((e.f / t.size - 0.45) / 0.55, 0, 1)
			if ((o.phase or o.turn or 0) * 31.7) % 1 < dry then
				table.insert(rim, e)
				list[i] = list[#list]
				list[#list] = nil
			else
				e.lay = 0.9 - 0.5 * dry
			end
		end
		table.sort(list, byField)
		table.sort(rim, byField)
		table.insert(jobs, { touch = t, name = "Wet", list = list, at = 1 })
		table.insert(jobs, { touch = t, name = "Damp", list = rim, at = 1 })
	else
		spread(t, "Damp", t.size, 0.4, false)
	end
end

function ON.Blast(t, power)
	D.impulse(t.position, t.size, if power then 1 else 0.25 + 0.35 * t.strength, t.seconds)
	if power then
		local core = table.clone(t)
		core.size = t.size * 0.4
		core.steps = { { from = 0, to = core.size, t0 = t.t0, seconds = t.seconds * 0.4 } }
		pressAll(core, core.size, "Flat", 1)
	end
end

function ON.Wind(t, power)
	sweepOr(t, if power then 1 else 0.25 + 0.4 * t.strength, t.seconds + 0.2)
	if power then
		for _, e in gather(t, t.size, false) do lay(t, e.o, 0.55) end
	end
end

function ON.Press(t, power, widened)
	if not power then
		if not widened then D.impulse(t.position, t.size + 1, 0.4, 0.5) end
		return
	end
	if widened then return end -- it is already held; its time was prolonged
	local list = gather(t, t.size, false)
	for _, e in list do
		local o = e.o
		o.hold = (o.hold or 0) + 1
		lay(t, o, 1)
		if not o.pos then
			o.tW, o.busy = 0.5, true
			show(o)
		end
	end
	table.insert(holds, { touch = t, list = list, nextAt = 0 })
end

function ON.Frost(t, power) spread(t, if power then "Frozen" else "Chill", t.size, if power then 1 else 0.4, power) end
function ON.Wither(t, power) spread(t, if power then "Withered" else "Singe", t.size, if power then 1 else 0.25, power) end
function ON.Charge(t) spread(t, "Stand", t.size, 1, false) end

function ON.Bless(t)
	D.bloom(t.position, t.size, 8)
	-- what was burnt, cut or withered here grows back at once
	local now = os.clock()
	for _, e in gather(t, t.size, false) do
		local o = e.o
		local s = o.script and SCRIPTS[o.script]
		if s and o.sStep > #s then o.sAt = math.min(o.sAt, now - s[#s][1] - s.Hold - s.Back * 0.7) end
	end
end

function ON.Warn(t, _, widened)
	if widened then return end
	local list = gather(t, t.size, false)
	for _, e in list do
		local o = e.o
		o.tW, o.busy = 0.28, true
		show(o)
	end
	table.insert(lows, { touch = t, list = list })
end

local function onTouch(t, widened)
	if not D then return end
	local fn = ON[t.kind]
	if fn then fn(t, t.strength >= WorldTouch.POWER, widened) end
end

---------------------------------------------------------------------------
-- Each frame
---------------------------------------------------------------------------
local function release(o)
	o.tW = nil
	if not o.script then o.busy = nil end
	show(o)
	if not o.pos and not o.script then D.rings.settle(o) end
end

function Touch.step(now)
	if not D then return end
	local busy = #jobs + #running + #lows + #holds > 0
	for i = #jobs, 1, -1 do
		local job = jobs[i]
		local far = WorldTouch.reach(job.touch, now)
		local list = job.list
		while job.at <= #list and list[job.at].f <= far + 1e-3 do
			local e = list[job.at]
			begin(e.o, job.name, now)
			if e.lay then lay(job.touch, e.o, e.lay) end
			job.at += 1
		end
		if job.at > #list or now > job.touch.untilT + 1 then table.remove(jobs, i) end
	end
	local writes = level.Writes
	for _ = 1, #running do
		if writes <= 0 then break end
		cursor = cursor % #running + 1
		local o = running[cursor]
		local did = advance(o, now)
		if did then writes -= 1 end
		if did == "done" then
			table.remove(running, cursor)
			cursor -= 1
			if #running == 0 then break end
		end
	end
	for i = #lows, 1, -1 do
		local low = lows[i]
		if now >= low.touch.untilT then
			for _, e in low.list do release(e.o) end
			table.remove(lows, i)
		end
	end
	for i = #holds, 1, -1 do
		local h = holds[i]
		if now >= h.touch.untilT then
			for _, e in h.list do
				local o = e.o
				o.hold = o.hold - 1
				if o.hold <= 0 then
					o.hold = nil
					if not o.pos then release(o) end
				end
			end
			table.remove(holds, i)
		elseif now >= h.nextAt then
			h.nextAt = now + 0.5
			for _, e in h.list do lay(h.touch, e.o, 1) end
		end
	end
	if busy then D.flush() end
end

-- A cut asked for through Grass.cut.
function Touch.mow(position, radius)
	WorldTouch.send("Cut", position, { Size = radius, Strength = 1 })
end

-- A horse passes: the low cover under it goes down for a while, a step every few studs.
local trod = setmetatable({}, { __mode = "k" }) -- [root] = where it last did
function Touch.tread(root, x, y, z)
	if not D then return end
	local last = trod[root]
	if last and (x - last.X) ^ 2 + (z - last.Z) ^ 2 < 6 then return end
	trod[root] = Vector3.new(x, y, z)
	local now = os.clock()
	for _, p in D.rings.near(x, z, 1.4, level.Fine) do
		if not p.plant then begin(p, "Trod", now) end
	end
end

-- deps: each(position, radius, fn(blade)), blade(b) shows a blade as its touch says, dropFlower(b), clip(b) -> bool,
-- impulse, bloom, sweep (GrassSystem's own), rings (GrassRings), flush() moves what was shown
function Touch.start(deps)
	D = deps
	if not stopListening then stopListening = WorldTouch.listen(onTouch) end
end

function Touch.setLevel(n)
	level = LEVELS[n] or LEVELS[2]
	WorldTouch.setQuality(({ [0] = "Lowest", "Low", "Medium", "High" })[n] or "Medium")
end

-- Everything is forgotten (the grass was regrown: other blades stand there now).
function Touch.reset()
	table.clear(jobs)
	table.clear(running)
	table.clear(lows)
	table.clear(holds)
	cursor = 0
end

function Touch.stop()
	if stopListening then stopListening() end
	stopListening, D = nil, nil
	Touch.reset()
end

function Touch.stats()
	return { spreading = #jobs, scripts = #running, warnings = #lows, holds = #holds }
end

return Touch
]=====]
NEW.GrassSystem = [=====[
--!native
--!optimize 2
-- Elysium: Ringbearers — grass that sways in the wind and parts when walked through
-- Put this ModuleScript in ReplicatedStorage, named "GrassSystem".
-- Started by StarterPlayerScripts.GrassClient. Client only: every player
-- grows their own grass, so it costs the server and the network nothing.
--
-- How it works
--   * The world around the camera is split into square chunks (CFG.ChunkSize).
--     Chunks within CFG.Radius get grass; chunks that fall out of range give
--     their blades back to a pool, so the part count stays flat while you travel.
--   * A chunk's blades are placed once by raycasting down onto the ground and
--     remembered, so walking back is free. Grass grows on Grass / LeafyGrass
--     terrain and on ground parts painted any grassy tone, fresh green to dry
--     olive (CFG.Ground: by hue, so dirt, sand, rock and roads stay bare).
--     Where the map has ground folders (ElysiumMap.Ground / .Terrain) only
--     parts inside them grow grass, so roofs, walls and floors never do; a part
--     elsewhere can opt in with the tag or attribute GrassGround. Steep slopes,
--     building materials and anything tagged or attributed NoGrass are
--     skipped. Blades take the colour of the ground they stand on, shifted
--     towards a few grass tones in wide patches (CFG.Tones).
--   * Each blade is one thin WedgePart (a triangle seen from the side). Blades
--     are anchored, have no collision, no queries, no touch and no shadow, and
--     all of them are moved with one workspace:BulkMoveTo call per frame.
--   * Wind: workspace.GlobalWind if it is set, otherwise CFG.Wind. A travelling
--     sine wave plus slow noise gusts that roll across the field.
--   * Walking: every character (players, NPCs, horses: any model with a
--     Humanoid) pushes blades within CFG.PushRadius away from it. Blades fold
--     fast and spring back slowly, so a trail stays behind you for a moment.
--   * Cost control: chunks near you animate every frame, mid-range chunks every
--     other frame, far chunks hold still at their rest lean. Chunks behind
--     the camera animate at a quarter rate. Which chunks should exist is worked
--     out a few times a second, not every frame. Blade count, range
--     and animation range follow Roblox's graphics quality (Low/Medium/High),
--     or GrassSystem.setQuality(name). The player's "Quality" attribute
--     (0..3, written by QualityService and the Graphics setting) wins when set.
--   * Wake: a moving character pushes blades ahead of and beside it further
--     than a standing one, and released blades spring back with a small
--     overshoot instead of easing straight up.
--   * Sprigs (the main look once ReplicatedStorage.GrassSprigs holds the
--     sprig meshes): each part is a small 3D mesh of nine short curved blades
--     standing in a clump, coloured like the ground it stands on. One part
--     then draws nine real blades, so the meadow is far denser for the same
--     number of moving parts. A sprig hinges at the root like a single blade.
--     Without the meshes the grass falls back to single blades.
--   * Curved blades (single-blade fallback only): at Medium and High the nearest band of grass is built
--     from two parts per blade (a stem and a tip). The tip bends further
--     than the stem and trails it a little, so blades curve instead of
--     tilting like boards.
--   * Variety: sprig meshes come in kinds, told apart by the mesh's name.
--     Grass* is the common clump, Tall* is seed stalks that stand in the lush
--     patches, Clover* is low leaf that fills the thin patches.
--   * Carpet (GrassCarpet, once its meshes are in GrassSprigs): patches of thick low grass that never
--     move cover the ground under the sprigs and carry the field on far past them, so the moving sprigs
--     only reach QUALITY's Carpet.Near and the grass still looks fuller and goes further.
--   * Meadow (GrassMeadow, GrassRings, GrassTouch, once all their meshes are in ReplicatedStorage.GrassMeadowParts):
--     the new look. It takes the place of the sprig meshes and the carpet: moving clumps near you, still rings to the
--     horizon, weeds, wild and kept places, and grass that answers WorldTouch (fire, cuts, bolts, water, footsteps).
--     Without the meshes everything above stays as it was.
--   * Trample: heavy or fast movers leave the grass lying for a while
--     (CFG.Trample), so a horse or a sprint leaves a trail that slowly stands up.
--   * Landings: anything that bends grass and lands hard sends out a ring.
--   * Sweeps: GrassSystem.sweep(origin, direction, length, width, strength,
--     seconds) lays the grass along a line (a sword's wind, a dash).
--   * Cutting: GrassSystem.cut(position, radius) crops the blades there to
--     stubble, throws a few clippings and lets them grow back (CFG.Cut).
--   * Bloom: GrassSystem.bloom(position, radius, seconds) opens extra flowers
--     for a while (healing magic).
--   * Clearings: GrassSystem.clear(position, radius) -> id keeps the grass short and sparse
--     around a spot until GrassSystem.unclear(id) (Alchemy flowers stay findable).
--   * Impulses: GrassSystem.impulse(position, radius, strength, seconds) sends
--     one ring of bent grass outward (spell bursts, landings, heavy hits).
--   * Motes: a single capped emitter of drifting glow motes follows the player
--     over grass, more of them at dusk and night. Off at the lowest quality.
--
-- Tuning lives in CFG and QUALITY below. GrassSystem.stats() returns the
-- live blade count and the average milliseconds per frame.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))
-- biome grass sets (which grass grows where); optional: without it every spot is the original meadow
local Biomes = nil
do
	local m = script.Parent:FindFirstChild("GrassBiomes") or ReplicatedStorage:FindFirstChild("GrassBiomes")
	if m then
		local ok, mod = pcall(require, m)
		if ok then Biomes = mod else warn("[GrassSystem] GrassBiomes failed to load:", mod) end
	end
end

-- the carpet of low, thick grass (optional: without it, or without its meshes, the sprigs do everything)
local Carpet = nil
do
	local m = script.Parent:FindFirstChild("GrassCarpet") or ReplicatedStorage:FindFirstChild("GrassCarpet")
	if m then
		local ok, mod = pcall(require, m)
		if ok then Carpet = mod else warn("[GrassSystem] GrassCarpet failed to load:", mod) end
	end
end
-- one table, because this file is close to Luau's limit of 200 local variables:
--   on = its meshes are installed; ms = time spent since the last stats; look, LOD, radius(), refresh() below
local Cover = { on = false, ms = 0 }
-- the meadow: Cover.meadow = its meshes are installed and it is the grass now. Cover.carpet = the carpet it replaces.
Cover.meadow, Cover.carpet = false, Carpet
do
	local names = { "GrassMeadow", "GrassRings", "GrassTouch" }
	local mods = {}
	for _, name in names do
		local m = ReplicatedStorage:FindFirstChild(name)
		if not m then break end
		local ok, mod = pcall(require, m)
		if not ok then
			warn("[GrassSystem]", name, "failed to load:", mod)
			break
		end
		table.insert(mods, mod)
	end
	if Biomes and #mods == #names then Cover.Look, Cover.Rings, Cover.Touch = mods[1], mods[2], mods[3] end
end

local Grass = {}

local CFG = {
	ChunkSize = 16, -- studs per chunk side
	ChunksPerFrame = 2, -- most chunks grown per frame (spreads raycasts out)
	PlanBudgetMs = 0.6, -- (was 1.2; Dec 15, with nearest-first ranking from the lead point: riding on High 52-55 -> 56-58.5 fps, grass stays full around the rider, the outer ring fills in a little later) most milliseconds a frame spends growing, showing and re-detailing chunks; the rest waits for the next frame
	CarpetBudgetMs = 0.3, -- most milliseconds a frame spends placing the carpet (times Fast.CarpetMul at a gallop)
	RingsBudgetMs = 0.5, -- the same for the meadow's rings; twice as much while more than RingsBusy tiles still wait (after a jump)
	RingsBusy = 200,
	SpareKeep = 30, SpareAfter = 20, -- spare parts of one meadow mesh that are kept, and for how many seconds the rest is
	LateReach = 400, -- studs around you in which a map part that streams in late re-places the grass under it
	CacheChunks = 900, -- most chunks whose placed blades are remembered; past this the furthest are forgotten (regrown if you come back)
	Height = { 0.7, 1.6 }, -- blade height range (wedge fallback)
	Width = { 0.24, 0.45 }, -- blade width range (wedge fallback)
	Thickness = 0.06,
	MaxSlope = 0.72, -- surface normal Y below this: too steep for grass
	Wind = Vector3.new(1, 0, 0.35), -- used when workspace.GlobalWind is zero
	WindSway = 8, -- degrees of steady lean and sway (kept small: grass should stir, not thrash)
	WindSpeed = 1.7, -- sway speed
	WindWave = 0.12, -- how tightly the sway wave travels across the field
	GustStrength = 9, -- extra degrees in a gust
	GustScale = 0.018, -- gust patch size (smaller = bigger patches)
	GustSpeed = 6, -- studs per second the gust pattern drifts downwind
	PushRadius = 3.6, -- studs around a character's feet that part the grass
	PushAngle = 58, -- degrees a blade folds right under a foot
	PushIn = 20, -- fold speed (higher = snappier)
	SpringHz = 0.75, -- spring-back: swings per second of a released blade
	SpringDamping = 0.62, -- 1 = no overshoot, lower = more wobble after release
	SpringOvershoot = 0.22, -- furthest a blade may swing past upright (share of PushAngle)
	PushSpeedFull = 26, -- studs/s at which a mover pushes its widest wake
	PushSpeedGrow = 0.45, -- wake radius gained at that speed (share of PushRadius)
	WakeBias = 0.55, -- at that speed, how much blades fold along the travel direction instead of straight away
	CurveLow = 0.55, -- curved blades: share of the lean the stem takes
	CurveHigh = 1.45, -- and the tip (more than 1: the tip bends past the stem)
	CurveWhip = 0.05, -- how far the tip trails behind when a blade swings back (radians per unit of swing speed)
	CrossWave = 0.3, -- share of the sway that comes from a second, faster ripple running at an angle
	PlanInterval = 0.25, -- seconds between checks of which chunks should exist (sooner when you cross a chunk edge)
	PlanLead = 0.35, -- seconds ahead along your travel that chunks are ranked from, so grass ahead of a rider is drawn first
	PlanLeadMax = 120, -- studs/s above which movement counts as a teleport (no lead)
	-- Fast travel (a galloping horse): grass ahead must be grown sooner than at a walk. From From studs/s to
	-- Full studs/s the lead grows to LeadMul x PlanLead and the growing budget to BudgetMs; the wind sway of
	-- the mid and far bands slows by AnimSlow there to pay for it (a blur at that speed anyway).
	Fast = { From = 22, Full = 55, LeadMul = 2.2, BudgetMs = 1.1, AnimSlow = 2, CarpetMul = 1.5 },
	-- Where grass grows on parts. Hue in degrees (0 red, 60 yellow, 120 green): olive and dry meadow
	-- (~55-65) grow grass, dirt and sand (~20-45) do not. Folders: ground folders under workspace.ElysiumMap;
	-- when any exists, only parts inside them (or tagged / attributed GrassGround) grow grass.
	Ground = {
		Hue = { 48, 170 }, MinSaturation = 0.1, MinValue = 0.16,
		Folders = { "Ground", "Terrain" }, Tag = "GrassGround",
		-- The remade map marks each ground facet with a Ground attribute. Facets that carry one grow
		-- grass by kind instead of by hue (so bare-earth and forest floors grow too, in their biome's
		-- colours); kinds not listed stay bare (Rock, Snow, Bed = river and sea beds).
		Kinds = { Grass = true, Earth = true, Ash = true, Sand = true },
		BareMaterials = { "Brick", "Cobblestone", "Concrete", "WoodPlanks", "Wood", "Slate", "Marble", "Granite",
			"Pebble", "Metal", "CorrodedMetal", "DiamondPlate", "Glass", "Fabric", "Pavement", "Asphalt", "Basalt",
			"Limestone", "Sandstone", "Sand", "Rock", "Salt", "Ice", "Glacier", "Snow", "ClayRoofTiles",
			"RoofShingles", "CeramicTiles", "Plaster", "Carpet", "Leather", "Cardboard", "Rubber", "Foil", "Neon" },
	},
	-- Grass tones laid over the ground's colour in wide patches (noise, so they keep their place):
	-- Scale = patch size (smaller = bigger), Strength = how far a blade moves towards the tone.
	Tones = {
		Scale = 0.0065, Strength = 0.34,
		Fresh = Color3.fromRGB(104, 156, 66), Dry = Color3.fromRGB(182, 166, 96), Cool = Color3.fromRGB(72, 128, 98),
		DryTall = 0.35, -- extra share of seed stalks in dry patches
	},
	BehindRate = 12, -- chunks outside the view animate every this many frames (was 4, then 8; Dec 15 perf pass: unseen, so only the springs need to keep going)
	ViewMargin = 12, -- degrees added to the camera's half angle before a chunk counts as out of view
	NearShare = 0.4, -- (was 0.5, Dec 15 perf) share of the full-rate range (Anim) that really moves every frame; the rest of it every 2nd
	MidRate = 4, -- chunks between NearShare of Anim and Anim move every this many frames (was 2, then 3)
	FarRate = 10, -- chunks between Anim and Anim2 move every this many frames (was 4, then 6; Dec 15 clean test with MidRate 4, BehindRate 12, StillAngle 0.01: riding 52 -> 54.5 fps; Dec 15: a full meadow on High moved ~1,200 parts a frame, 2.9 ms of BulkMoveTo)
	StillAngle = 0.01, -- (was 0.003, then 0.005, Dec 15 perf) radians: a blade whose lean changed less than this since it was last posed is not moved
	RescanInterval = 5, -- seconds between safety re-scans for things that bend grass (events catch the rest)
	MaxImpulses = 8, -- live impulse rings (the oldest is dropped)
	ImpulseBand = 0.35, -- width of an impulse ring's bent band (share of its radius, at least 2 studs)
	LushScale = 0.03, -- size of the tall-grass patches (smaller = bigger patches)
	LushHeight = 0.3, -- extra blade height in the middle of a lush patch (share)
	LushWidth = 0.25, -- extra blade width there (share)
	Flutter = 0.03, -- radians of small fast wobble across the wind
	Trample = {
		Hold = 0.75, -- how flat trampled grass stays (share of a full fold)
		Fade = 14, -- seconds for fully trampled grass to stand up again
		Heavy = 1.3, -- root size factor (see PushRadius) from which a mover tramples at full weight (horses)
		RunWeight = 0.6, -- weight of a light mover at PushSpeedFull; standing still tramples nothing
	},
	Land = {
		Speed = 26, -- studs/s of fall at which a landing sends out a ring
		Radius = { 5, 11 }, -- ring radius at that speed and at three times it
		Strength = 0.85,
		Time = 0.55,
	},
	MaxSweeps = 8, -- live sweeps (the oldest is dropped)
	Cut = {
		To = 0.3, -- height left after a cut (share)
		Delay = 20, -- seconds before cut grass starts to grow back
		Regrow = 25, -- seconds it then takes
		PerFrame = 24, -- cut blades re-sized per frame while they grow (spreads the work)
		Clippings = { [0] = 0, 4, 8, 14 }, -- flying bits per cut, by quality level
		ClipTime = 0.8,
		MaxClippings = 40,
	},
	Bloom = {
		Max = { [0] = 0, 12, 24, 36 }, -- extra flower heads per bloom, by quality level
	},
	Sprigs = {
		Tall = { Share = 0.4, Above = 0.7, Height = { 1.5, 2.3 }, Width = { 0.7, 1.1 }, Straw = 0.3 }, -- seed stalks where lushness is above this
		Clover = { Share = 0.45, Below = 0.32, Height = { 0.3, 0.5 }, Width = { 1.2, 1.9 }, Deepen = 0.12 }, -- low leaf where it is below this
		-- biome kinds (GrassBiomes sets ask for them; meshes Reed*, Tuft*, Fern*, Cushion*)
		Reed = { Height = { 1.7, 2.6 }, Width = { 0.9, 1.3 } }, -- riverbanks and marsh
		Tuft = { Height = { 0.7, 1.2 }, Width = { 1.2, 1.8 }, Straw = 0.35 }, -- dry curled clump: causse, heath, upland, ash, dunes
		Fern = { Height = { 1.1, 1.7 }, Width = { 1.6, 2.4 }, Deepen = 0.08 }, -- forest floor
		Cushion = { Height = { 0.5, 0.8 }, Width = { 1.4, 2.0 } }, -- low dense mound: heath and alpine
		Folder = "GrassSprigs", -- in ReplicatedStorage: one MeshPart per sprig shape (roblox/assets/grass/sprig*.obj)
		Height = { 0.9, 1.6 }, -- sprig height: grass reaches the shin to the knee of a 5.5 stud character
		Width = { 1.4, 2.2 }, -- sprig footprint; neighbours overlap, so the ground is covered
	},
	Motes = {
		Texture = "", -- own glow-dot image once uploaded; empty = Roblox's built-in sparkle
		Box = Vector3.new(56, 2.4, 56), -- volume around the player the motes appear in: low over the blades, never up at the roofs
		Rate = { [0] = 0, 2, 4, 7 }, -- motes per second by quality level, at night over full grass
		DayShare = 0.3, -- share of that rate in daylight (pollen instead of fireflies)
		MinBlades = 300, -- fewer live blades than this: not a meadow, no motes
		Lifetime = NumberRange.new(4, 7),
		Size = 0.16,
		Rise = 0, -- studs/s2 upwards: they stay down in the meadow
		Search = 16, -- studs around the player in which grass must stand; the motes hang over that grass
		Follow = 6, -- studs the player moves before the emitter is re-centred
	},
	FarPushRange = 6, -- vertical studs between feet and ground that still count
	WindFull = 16, -- workspace.GlobalWind speed (studs/s) that counts as a full wind
	WindMax = 2.0, -- strongest wind multiplier (storms bend the grass far over)
	WindMin = 0.06, -- weakest (a lull: the grass stands almost still)
	FarFrames = 8, -- far chunks follow the wind once every this many frames
	FlowerChance = 0.045, -- share of blades that carry a flower head
	FlowerSize = 0.3, -- of the plain cubes, used only without the flower meshes
	FlowerTilt = 24, -- degrees a drawn head nods off the vertical, so it shows its face
	FlowerRise = 0.1, -- studs a drawn head stands above its blade's tip
	FlowerScales = { 0.68, 0.78, 0.87, 0.95 }, -- sizes the drawn heads come in, as shares of the mesh
	-- wild flowers stand in loose patches of one or two kinds, with plain grass between
	FlowerPatch = { Size = 13, From = 0.13, To = 0.26, Gain = 5, Most = 0.5, KindSize = 28, Second = 0.28 },
	FlowerQuiet = 4, -- studs beyond a clearing (an Alchemy flower) that stay free of them
	FlowerColors = {
		Color3.fromRGB(246, 232, 120), -- buttercup
		Color3.fromRGB(250, 250, 244), -- daisy
		Color3.fromRGB(196, 140, 230), -- violet
		Color3.fromRGB(236, 120, 150), -- campion
		Color3.fromRGB(130, 170, 240), -- cornflower
	},
}

-- Grass quality presets. Radius = how far grass grows; Blades = per chunk on
-- full grass ground; Anim = full-rate animation range; Anim2 = half-rate range.
-- Sprigs = sprig meshes per chunk when the meshes are installed (nine blades each).
-- Measured in Studio Dec 15 (town, desktop, warm session, Studio in focus, 60 fps cap): these counts hold
-- 60 fps at every level with a 0.2 / 0.4 / 0.9 / 1.3 ms step (High: about 11,000 sprigs). Before the step was
-- made cheaper the same counts ran at 59 / 48 / 34 fps at Low / Medium / High. Measure again after any change here.
-- Carpet = with the carpet meshes installed: sprigs reach Near instead of Radius, the carpet reaches Far
-- (High, open meadow, Studio Dec 22: 6,068 sprigs + 2,585 patches instead of 14,369 sprigs; 60 fps standing, 59 to 60 at 70 studs/s
-- in the runs where the PC was quiet; Lowest dipped in the same runs High did).
local QUALITY = {
	Lowest = { Radius = 56, Blades = 45, Sprigs = 45, Anim = 14, Anim2 = 22, Curve = false, Carpet = { Near = 40, Far = 88 } },
	Low = { Radius = 80, Blades = 75, Sprigs = 80, Anim = 18, Anim2 = 30, Curve = false, Carpet = { Near = 54, Far = 120 } },
	Medium = { Radius = 112, Blades = 115, Sprigs = 120, Anim = 24, Anim2 = 42, Curve = true, Carpet = { Near = 70, Far = 160 } },
	High = { Radius = 144, Blades = 160, Sprigs = 160, Anim = 30, Anim2 = 54, Curve = true, Carpet = { Near = 88, Far = 200 } },
}

-- The meadow's ranges in studs: moving clumps to Near (Tries = attempts per chunk), then the still rings of GrassRings.
Cover.MEADOW = {
	Lowest = { Near = 22, Tries = 60, Sward = 44, Plants = 60, Broad = 96, Horizon = 0 },
	Low = { Near = 30, Tries = 90, Sward = 60, Plants = 80, Broad = 130, Horizon = 300 },
	Medium = { Near = 40, Tries = 120, Sward = 84, Plants = 110, Broad = 190, Horizon = 520 },
	High = { Near = 48, Tries = 148, Sward = 104, Plants = 130, Broad = 250, Horizon = 760 },
}
-- A thinner High to compare with in Studio (Grass.lean): the far grass goes first, everything that reacts stays.
Cover.LEAN = { Near = 48, Tries = 148, Sward = 82, Plants = 100, Broad = 170, Horizon = 640 }

for name, q in QUALITY do q.Meadow = Cover.MEADOW[name] end

local GREEN_MATERIALS = {
	[Enum.Material.Grass] = true,
	[Enum.Material.LeafyGrass] = true,
}
local BARE_MATERIALS = {}
for _, name in CFG.Ground.BareMaterials do
	local ok, material = pcall(function() return (Enum.Material :: any)[name] end)
	if ok and material then BARE_MATERIALS[material] = true end
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local Q = QUALITY.Medium
local folder -- workspace.ClientGrass
local pool = {} -- spare blade parts
local flowerPool = {} -- spare flower heads
local chunks = {} -- [key] = chunk (live)
local cache = {} -- [key] = blade data (placed once, kept up to CFG.CacheChunks)
local cacheCount = 0
local growJob = nil -- { k, co, need }: the nearest chunk whose blades are being placed over several frames
local pushers = {} -- HumanoidRootParts that bend grass
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
-- leaves, crowns and other walk-through decoration do not hide the ground under them (map parts became
-- queryable on Dec 17 so the sun can be hidden by them); roofs and floors still do
rayParams.RespectCanCollide = true
local started = false
local frame = 0
local stepTimes, stepCount = 0, 0
local planTimes, moveTimes, movedCount = 0, 0, 0 -- split of stepTimes, for GrassSystem.stats and the folder's attributes
local showTimes, showCount, hideTimes, growTimes = 0, 0, 0, 0
local lastStats = { blades = 0, chunks = 0, ms = 0 }
local impulses = {} -- live impulse rings: { x, y, z, r, t0, dur, f }
local level = 2 -- quality level 0..3 (motes read it)
local LEVEL_NAMES = { [0] = "Lowest", "Low", "Medium", "High" }
local LEVEL_OF = { Lowest = 0, Low = 1, Medium = 2, High = 3 }
local moteAnchor, moteEmitter
local moteAt = Vector3.zero

local function key(cx, cz)
	-- a number, not a string: the plan builds hundreds of these a frame
	return cx * 131072 + cz
end

---------------------------------------------------------------------------
-- Blade parts
---------------------------------------------------------------------------
local template = Instance.new("WedgePart")
template.Name = "Blade"
template.Anchored = true
template.CanCollide = false
template.CanQuery = false
template.CanTouch = false
template.CastShadow = false
template.Massless = true
template.Material = Enum.Material.SmoothPlastic
template.TopSurface = Enum.SurfaceType.Smooth
template.BottomSurface = Enum.SurfaceType.Smooth
template.Locked = true

-- Spare parts stay in the folder and are parked out of sight in one BulkMoveTo.
-- Taking thousands of parts out of the world and back in (Parent changes) as you
-- moved cost up to 40 ms a frame while riding; moving them costs a fraction.
-- Each part is parked straight below where it stood, so the parked parts stay
-- spread out (thousands stacked on one spot made every move in or out slow).
-- Every function that parks parts flushes before it returns.
local PARK_DEPTH = -20000
local parkParts, parkCFrames = {}, {}
local function park(p)
	local n = #parkParts + 1
	local at = p.Position
	parkParts[n] = p
	parkCFrames[n] = CFrame.new(at.X, PARK_DEPTH, at.Z)
end
local function flushPark()
	if #parkParts == 0 then return end
	workspace:BulkMoveTo(parkParts, parkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(parkParts)
	table.clear(parkCFrames)
end

-- a part handed out must not still wait in the park list (it would be parked
-- again after it was placed): every take flushes first
local function takePart()
	if #parkParts > 0 then flushPark() end
	local p = table.remove(pool)
	if not p then
		p = template:Clone()
	end
	return p
end

local function givePart(p)
	park(p)
	table.insert(pool, p)
end

-- sprig meshes: templates come from ReplicatedStorage.GrassSprigs (MeshIds
-- cannot be set by script, so the meshes are imported once in Studio)
local sprigTemplates = {}
local sprigPools = {}
local sprigKinds = { Grass = {}, Tall = {}, Clover = {}, Reed = {}, Tuft = {}, Fern = {}, Cushion = {} } -- kind -> template indices
local KIND_PREFIXES = { "Tall", "Clover", "Reed", "Tuft", "Fern", "Cushion" }

-- The meadow's meshes. True when all of them are there: then they are the grass.
function Cover.loadMeadow()
	local source = ReplicatedStorage:FindFirstChild("GrassMeadowParts")
	if not (Cover.Look and source and Cover.Rings.load(source)) then return false end
	Cover.meshOf, Cover.variantOf = {}, {}
	for name, mesh in Cover.Look.mesh do
		local part = source:FindFirstChild(name)
		if not part then continue end
		local t = part:Clone()
		t.Name = "Sprig"
		t.Anchored, t.Massless, t.Locked = true, true, true
		t.CanCollide, t.CanQuery, t.CanTouch, t.CastShadow = false, false, false, false
		t.Material = Enum.Material.Plaster -- matt: SmoothPlastic mirrors the low sun
		table.insert(sprigTemplates, t)
		sprigPools[#sprigTemplates] = {}
		Cover.meshOf[#sprigTemplates], Cover.variantOf[name] = mesh, #sprigTemplates
	end
	local heads = ReplicatedStorage:FindFirstChild(CFG.Sprigs.Folder)
	if heads then Cover.loadHeads(heads) end
	Carpet = Cover.Rings
	Cover.on, Cover.meadow = true, true
	Cover.keepClearings()
	return true
end

local function loadSprigs()
	for _, list in pairs(sprigPools) do
		for _, p in ipairs(list) do p:Destroy() end
	end
	table.clear(sprigPools)
	table.clear(sprigTemplates)
	for _, list in pairs(sprigKinds) do table.clear(list) end
	Cover.on, Cover.meadow = false, false
	Carpet = Cover.carpet
	if Cover.loadMeadow() then return end
	local source = ReplicatedStorage:FindFirstChild(CFG.Sprigs.Folder)
	if not source then return end
	for _, child in ipairs(source:GetChildren()) do
		if child:IsA("MeshPart") and string.sub(child.Name, 1, 6) ~= "Carpet" and string.sub(child.Name, 1, 6) ~= "Flower" then
			local t = child:Clone()
			t.Name = "Sprig"
			t.Anchored = true
			t.CanCollide = false
			t.CanQuery = false
			t.CanTouch = false
			t.CastShadow = false
			t.Massless = true
			t.Material = Enum.Material.SmoothPlastic
			t.Locked = true
			table.insert(sprigTemplates, t)
			sprigPools[#sprigTemplates] = {}
			-- the kind is the start of the mesh's name; anything else counts as common grass
			local kind = "Grass"
			for _, prefix in KIND_PREFIXES do
				if string.sub(child.Name, 1, #prefix) == prefix then
					kind = prefix
					break
				end
			end
			table.insert(sprigKinds[kind], #sprigTemplates)
		end
	end
	if #sprigKinds.Grass == 0 then
		-- without a common clump there is nothing to cover the ground with
		table.clear(sprigTemplates)
	end
	Cover.loadHeads(source)
	Cover.on = Carpet ~= nil and #sprigTemplates > 0 and Carpet.load(source)
end

local function usingSprigs()
	return #sprigTemplates > 0
end

local function takeSprig(variant)
	if #parkParts > 0 then flushPark() end
	return table.remove(sprigPools[variant]) or sprigTemplates[variant]:Clone()
end

local function giveSprig(p, variant)
	park(p)
	table.insert(sprigPools[variant], p)
end

-- Spare meadow parts nobody has needed for a while are destroyed, a few a frame (GrassRings does the same with its own).
Cover.spareSince = {}
function Cover.trimSpares(now)
	local left = 4
	for variant, spares in sprigPools do
		if #spares <= CFG.SpareKeep then
			Cover.spareSince[variant] = now
			continue
		end
		local since = Cover.spareSince[variant]
		if not since then
			Cover.spareSince[variant] = now
		elseif now - since > CFG.SpareAfter then
			while left > 0 and #spares > CFG.SpareKeep do
				table.remove(spares):Destroy()
				left -= 1
			end
		end
		if left <= 0 then return end
	end
end

-- the lower half of a curved blade: a flat strip (the wedge above it is the tip)
local stemPool = {}
local stemTemplate = Instance.new("Part")
stemTemplate.Name = "Stem"
stemTemplate.Anchored = true
stemTemplate.CanCollide = false
stemTemplate.CanQuery = false
stemTemplate.CanTouch = false
stemTemplate.CastShadow = false
stemTemplate.Massless = true
stemTemplate.Material = Enum.Material.SmoothPlastic
stemTemplate.TopSurface = Enum.SurfaceType.Smooth
stemTemplate.BottomSurface = Enum.SurfaceType.Smooth
stemTemplate.Locked = true

local function takeStem()
	if #parkParts > 0 then flushPark() end
	return table.remove(stemPool) or stemTemplate:Clone()
end

local function giveStem(p)
	park(p)
	table.insert(stemPool, p)
end

local flowerTemplate = Instance.new("Part")
flowerTemplate.Name = "Flower"
flowerTemplate.Anchored = true
flowerTemplate.CanCollide = false
flowerTemplate.CanQuery = false
flowerTemplate.CanTouch = false
flowerTemplate.CastShadow = false
flowerTemplate.Massless = true
flowerTemplate.Material = Enum.Material.SmoothPlastic
flowerTemplate.Locked = true
-- without the flower meshes a head is a cube on the blade tip, turned onto a corner
local FLOWER_TIP = CFrame.Angles(math.rad(45), 0, math.rad(45))

-- Drawn heads (meshes Flower<Kind> in GrassSprigs, made by roblox/tools/grass/make_flower_heads.py): their colours
-- are in the mesh, so Part.Color only shifts the shade towards the biome's flower colour. Size, Head (the head's
-- centre above the middle of the part) and Petal come from that tool.
Cover.HEADS = {
	Daisy = { Size = Vector3.new(0.842, 1.071, 0.855), Head = 0.444, Petal = Color3.new(0.95, 0.94, 0.89) },
	Cup = { Size = Vector3.new(0.710, 1.235, 0.746), Head = 0.433, Petal = Color3.new(0.91, 0.79, 0.42) },
	Pink = { Size = Vector3.new(0.791, 1.232, 0.831), Head = 0.476, Petal = Color3.new(0.87, 0.65, 0.7) },
	Corn = { Size = Vector3.new(0.747, 1.330, 0.766), Head = 0.455, Petal = Color3.new(0.6, 0.68, 0.85) },
	Spike = { Size = Vector3.new(0.433, 1.148, 0.427), Head = 0.434, Petal = Color3.new(0.79, 0.66, 0.86) },
}
Cover.heads = {} -- [kind] = { template, pool, petal, sizes, seats }
Cover.headOf = setmetatable({}, { __mode = "k" }) -- [part] = its entry in Cover.heads
function Cover.loadHeads(source)
	for _, head in Cover.heads do
		for _, p in head.pool do p:Destroy() end
	end
	table.clear(Cover.heads)
	for kind, look in Cover.HEADS do
		local mesh = source:FindFirstChild("Flower" .. kind)
		if not (mesh and mesh:IsA("MeshPart")) then
			table.clear(Cover.heads) -- all of them or none
			return
		end
		local t = mesh:Clone()
		t.Name = "Flower"
		t.Anchored, t.Massless, t.Locked = true, true, true
		t.CanCollide, t.CanQuery, t.CanTouch, t.CastShadow = false, false, false, false
		t.Material = Enum.Material.SmoothPlastic
		Cover.heads[kind] = {
			template = t, pool = {}, petal = look.Petal,
			seats = {}, sizes = {},
		}
		for i, k in CFG.FlowerScales do
			Cover.heads[kind].sizes[i] = look.Size * k
			Cover.heads[kind].seats[i] = CFrame.new(0, CFG.FlowerRise, 0) * CFrame.Angles(math.rad(CFG.FlowerTilt), 0, 0) * CFrame.new(0, -look.Head * k, 0)
		end
	end
end
-- One colour is always the same flower.
function Cover.headFor(c)
	local h, s = c:ToHSV()
	h *= 360
	return s < 0.07 and "Daisy" or h < 75 and "Cup" or h < 250 and "Corn" or h < 320 and "Spike" or "Pink"
end

-- How many wild flowers a spot carries (a factor on its biome's share): many inside a patch, none between.
function Cover.patch(x, z)
	local P = CFG.FlowerPatch
	local t = math.clamp((math.noise(x / P.Size, z / P.Size, 31.7) - P.From) / (P.To - P.From), 0, 1)
	return P.Gain * t * t * (3 - 2 * t)
end
-- Which of n flowers grows at a spot: every field of KindSize studs has a main kind and a second one, and
-- roll (0 to 1) picks between them. The fields' edges wander, so no straight line shows.
function Cover.flowerKind(x, z, n, roll)
	local P = CFG.FlowerPatch
	local i = math.floor(x / P.KindSize + math.noise(x / 19, z / 19, 12.3))
	local j = math.floor(z / P.KindSize + math.noise(x / 19, z / 19, 45.6))
	local h = math.sin(i * 127.1 + j * 311.7) * 43758.5453 % 1
	if roll < P.Second then h = h * 97 % 1 end
	return 1 + math.floor(h * n) % n
end

-- A flower head in colour c; phase picks its size. Returns the part, its size and how it sits on the blade's tip.
local function takeFlower(c, phase)
	if #parkParts > 0 then flushPark() end
	local head = Cover.heads[Cover.headFor(c)]
	if not head then
		local p = table.remove(flowerPool) or flowerTemplate:Clone()
		return p, Vector3.one * CFG.FlowerSize, FLOWER_TIP, c
	end
	local p = table.remove(head.pool)
	if not p then
		p = head.template:Clone()
		Cover.headOf[p] = head
	end
	local function shift(a, b) return 1 + (math.clamp(a / b, 0.7, 1) - 1) * 0.6 end
	local step = 1 + math.floor(phase * 613) % #head.sizes
	return p, head.sizes[step], head.seats[step], Color3.new(shift(c.R, head.petal.R), shift(c.G, head.petal.G), shift(c.B, head.petal.B))
end

local function giveFlower(p)
	park(p)
	local head = Cover.headOf[p]
	table.insert(head and head.pool or flowerPool, p)
end

---------------------------------------------------------------------------
-- Where grass grows
---------------------------------------------------------------------------
local function isGreen(c)
	-- a grassy tone: fresh green through dry olive; dirt, sand, rock and wood are not
	local h, s, v = c:ToHSV()
	local G = CFG.Ground
	h *= 360
	return h >= G.Hue[1] and h <= G.Hue[2] and s >= G.MinSaturation and v >= G.MinValue
end

-- The map's ground folders (streamed in late, so looked for again now and then).
local groundFolders = {}
local groundLookAt = 0
local function mapGround()
	local now = os.clock()
	if now >= groundLookAt then
		groundLookAt = now + 5
		table.clear(groundFolders)
		local map = workspace:FindFirstChild("ElysiumMap")
		if map then
			for _, name in CFG.Ground.Folders do
				local f = map:FindFirstChild(name)
				if f then table.insert(groundFolders, f) end
			end
		end
	end
	return groundFolders
end

-- True when a part counts as ground: inside a ground folder, or opted in. Read once per part.
local isGroundOf = setmetatable({}, { __mode = "k" })
local function isGround(inst)
	local v = isGroundOf[inst]
	if v ~= nil then return v end
	local folders = mapGround()
	if #folders == 0 then
		v = true -- a place without the map's folders: colour and material decide alone
	else
		v = false
		for _, f in folders do
			if inst:IsDescendantOf(f) then
				v = true
				break
			end
		end
		local node = inst
		while not v and node and node ~= workspace do
			if node:GetAttribute(CFG.Ground.Tag) or CollectionService:HasTag(node, CFG.Ground.Tag) then v = true end
			node = node.Parent
		end
	end
	isGroundOf[inst] = v
	return v
end

local noGrassOf = setmetatable({}, { __mode = "k" }) -- [part] = bool, read once: every blade of a chunk asked again
local function noGrassWalk(inst)
	local node = inst
	while node and node ~= workspace do
		if node:GetAttribute("NoGrass") or CollectionService:HasTag(node, "NoGrass") then return true end
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then return true end
		node = node.Parent
	end
	return false
end
local function noGrass(inst)
	local v = noGrassOf[inst]
	if v == nil then
		v = noGrassWalk(inst)
		noGrassOf[inst] = v
	end
	return v
end

local terrainGrass = {} -- [material] = colour, read once
local groundKindOf = setmetatable({}, { __mode = "k" }) -- [part] = Ground attribute or false, read once
local function groundKind(inst)
	local v = groundKindOf[inst]
	if v == nil then
		local a = inst:GetAttribute("Ground")
		v = if typeof(a) == "string" then a else false
		groundKindOf[inst] = v
	end
	return v or nil
end
-- Cover: ground under a roof that you can walk through (CanCollide off, so the ground ray passes it,
-- e.g. the overhead structure at Arrendell) grows no grass. One upward ray per 8-stud cell, cached.
-- Trees (WindTree, the map's tree folders) are not cover: forest floors grow grass.
local coverParams = RaycastParams.new()
coverParams.FilterType = Enum.RaycastFilterType.Exclude
coverParams.IgnoreWater = true
coverParams.RespectCanCollide = false
local coverCache, coverCount = {}, 0
local TREE_FOLDERS = { "ForestPilot", "Forest", "Nature", "Trees", "Woods" }
local treeOf = setmetatable({}, { __mode = "k" })
local function isTree(inst)
	local v = treeOf[inst]
	if v ~= nil then return v end
	v = false
	local node = inst
	for _ = 1, 6 do
		if not node or node == workspace then break end
		if CollectionService:HasTag(node, "WindTree") then v = true break end
		node = node.Parent
	end
	if not v then
		local map = workspace:FindFirstChild("ElysiumMap")
		if map then
			for _, n in TREE_FOLDERS do
				local f = map:FindFirstChild(n)
				if f and inst:IsDescendantOf(f) then v = true break end
			end
		end
	end
	treeOf[inst] = v
	return v
end
local function covered(pos)
	local cx, cz = pos.X // 8, pos.Z // 8
	local key = cx * 100003 + cz
	local v = coverCache[key]
	if v ~= nil then return v end
	coverParams.FilterDescendantsInstances = rayParams.FilterDescendantsInstances
	v = false
	local from = pos + Vector3.new(0, 0.5, 0)
	for _ = 1, 3 do
		local hit = workspace:Raycast(from, Vector3.new(0, 80, 0), coverParams)
		if not hit then break end
		local inst = hit.Instance
		if inst:IsA("BasePart") and inst.Transparency < 0.5 and not isTree(inst)
			and inst.Size.X >= 6 and inst.Size.Z >= 6 then
			v = true
			break
		end
		from = hit.Position + Vector3.new(0, 0.05, 0)
	end
	coverCount += 1
	if coverCount > 20000 then coverCache, coverCount = {}, 0 end
	coverCache[key] = v
	return v
end

-- Returns position, solid, colour, and the facet's Ground kind (nil when it has none). A bare spot
-- also returns, fifth, why it is bare and the part hit (read by Grass.probe; growing ignores them).
-- depth: how far down to look (600). Given for far ground only, where roofs are not looked for.
local function groundAt(x, z, topY, depth)
	local hit = workspace:Raycast(Vector3.new(x, topY, z), Vector3.new(0, -(depth or 600), 0), rayParams)
	if not hit then return nil, false, nil, nil, "nohit" end
	local inst = hit.Instance
	if hit.Normal.Y < CFG.MaxSlope then return nil, true, nil, nil, "steep", inst end
	local color
	if inst:IsA("Terrain") then
		if not GREEN_MATERIALS[hit.Material] then return nil, true, nil, nil, "terrainmat", inst end
		-- each green terrain material has its own colour (meadow Grass, dry upland LeafyGrass)
		color = terrainGrass[hit.Material]
		if not color then
			color = workspace.Terrain:GetMaterialColor(hit.Material)
			terrainGrass[hit.Material] = color
		end
	elseif inst:IsA("BasePart") then
		if inst.Transparency > 0.5 then return nil, true, nil, nil, "clear", inst end
		local kind = Biomes and groundKind(inst)
		-- the mist look paints the meadow's own facets with matt Plaster (SmoothPlastic mirrors the low sun):
		-- a facet the map calls Grass or Earth stays ground, or nothing would grow back after a quality switch
		if BARE_MATERIALS[hit.Material] and not (kind and hit.Material == Enum.Material.Plaster) then
			return nil, true, nil, nil, "material", inst
		end
		if kind then
			if not CFG.Ground.Kinds[kind] then return nil, true, nil, nil, "kind", inst end
		elseif not (GREEN_MATERIALS[hit.Material] or isGreen(inst.Color)) then
			return nil, true, nil, nil, "colour", inst
		end
		if noGrass(inst) then return nil, true, nil, nil, "nograss", inst end
		if not isGround(inst) then return nil, true, nil, nil, "notground", inst end
		if not depth and covered(hit.Position) then return nil, true, nil, nil, "covered", inst end
		return hit.Position, true, inst.Color, kind
	else
		return nil, true, nil, nil, "other", inst
	end
	return hit.Position, true, color
end

-- Places a chunk's blades once. Returns nil to try again later when nothing
-- under it has loaded yet (streaming).
-- Colours that pass through the world tone, worked out once (not per blade).
local TONED_FLOWERS, TONED_STRAW = {}, nil
local TONE_FRESH, TONE_DRY, TONE_COOL
local function tonedColours()
	if TONED_STRAW then return end
	for i, c in ipairs(CFG.FlowerColors) do TONED_FLOWERS[i] = Theme.worldTone(c) end
	TONED_STRAW = Theme.worldTone(Color3.fromRGB(196, 182, 112))
	TONE_FRESH, TONE_DRY, TONE_COOL = Theme.worldTone(CFG.Tones.Fresh), Theme.worldTone(CFG.Tones.Dry), Theme.worldTone(CFG.Tones.Cool)
end

-- The grass tone of a spot: weights of the dry, fresh and cool patches there (each 0..1).
local function toneAt(x, z)
	local s = CFG.Tones.Scale
	local a = math.noise(x * s, z * s, 3.7) * 1.6
	local b = math.noise(x * s * 1.7, z * s * 1.7, 11.3) * 1.6
	return math.clamp(a, 0, 1), math.clamp(-a, 0, 1), math.clamp(b - 0.2, 0, 1)
end

-- A chunk is grown only as far as its detail band needs: a chunk at the
-- edge of the range shows a tenth of its blades, so only that tenth is
-- raycast; the rest is placed when it comes closer. Blades are drawn from the
-- chunk's own random sequence in a fixed order, so a chunk always grows the
-- same blades. Growth runs in a coroutine that yields once the frame's plan
-- budget (growStopAt) is spent, so the raycasts spread over frames.
local growStopAt = math.huge
local GROW_CHECK = 6 -- attempts between budget checks

local function newChunkData(cx, cz)
	local size = CFG.ChunkSize
	local sprigs = usingSprigs()
	return {
		n = 0, x = cx * size + size / 2, z = cz * size + size / 2, sprigs = sprigs,
		cx = cx, cz = cz,
		rng = Random.new(cx * 73856093 + cz * 19349663),
		tried = 0, -- attempts made so far
		full = Cover.meadow and Q.Meadow.Tries or sprigs and Q.Sprigs or Q.Blades, -- attempts in a fully grown chunk
		cum = {}, -- [attempt] = blades placed up to and including it
		anyGround = false,
	}
end

-- Biome kinds drawn while their own meshes are not installed yet.
local BIOME_FALLBACK = Biomes and Biomes.CFG.Fallback or {}
-- Biome colours passed through the world tone once each (blend results are rounded so the cache stays small).
local tintCache = {}
local function tonedTint(c)
	local k = math.floor(c.R * 63 + 0.5) * 4096 + math.floor(c.G * 63 + 0.5) * 64 + math.floor(c.B * 63 + 0.5)
	local v = tintCache[k]
	if not v then
		v = Theme.worldTone(c)
		tintCache[k] = v
	end
	return v
end

-- Places the blades of attempts data.tried + 1 .. upTo.
local function growMore(data, upTo, topY)
	tonedColours()
	local size = CFG.ChunkSize
	local rng = data.rng
	local x0, z0 = data.cx * size, data.cz * size
	local sprigs = data.sprigs
	local heights, widths = sprigs and CFG.Sprigs.Height or CFG.Height, sprigs and CFG.Sprigs.Width or CFG.Width
	for i = data.tried + 1, upTo do
		if i % GROW_CHECK == 0 and os.clock() > growStopAt and coroutine.isyieldable() then
			coroutine.yield()
		end
		local x = x0 + rng:NextNumber() * size
		local z = z0 + rng:NextNumber() * size
		-- random numbers are drawn whether or not the blade lands, so a chunk
		-- grows the same blades every time
		local h = heights[1] + (heights[2] - heights[1]) * rng:NextNumber() ^ 1.4
		local w = widths[1] + (widths[2] - widths[1]) * rng:NextNumber()
		local yaw = rng:NextNumber() * math.pi * 2
		local phase = rng:NextNumber() * math.pi * 2
		local shade = 0.86 + rng:NextNumber() * 0.26
		local warm = rng:NextNumber()
		local flowerRoll = rng:NextNumber()
		-- tall-grass patches: smooth noise over the world, so they keep their place
		local lush = math.clamp(math.noise(x * CFG.LushScale, z * CFG.LushScale, 9.1) * 1.4 + 0.5, 0, 1)
		h *= 1 + CFG.LushHeight * lush
		w *= 1 + CFG.LushWidth * lush
		local kindRoll, sizeRoll, widthRoll = rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
		local dry, fresh, cool = toneAt(x, z)
		local pos, solid, ground, gkind = groundAt(x, z, topY)
		data.anyGround = data.anyGround or solid
		-- the biome mix here (nil = original meadow everywhere). Extra rolls are taken from the blade's own
		-- numbers, so the meadow keeps exactly the blades it always had.
		local mixed, set = nil, nil
		if pos and Biomes then
			mixed = Biomes.sample(x, pos.Y, z, gkind)
			if (yaw * 7.3891) % 1 >= mixed.density then
				pos = nil -- this biome grows thinner here
			else
				set = Biomes.pick(mixed, (phase * 5.1371) % 1)
			end
		end
		local kind = "Grass"
		if pos and sprigs then
			local S = CFG.Sprigs
			local other = nil
			-- clumps: the patch noise shifts the roll, so neighbours tend to draw the same kind
			local asked = set and Biomes.kindOf(set, math.clamp(kindRoll + mixed.clump, 0, 0.999))
			if asked then
				if asked ~= "Grass" then
					if #sprigKinds[asked] == 0 then asked = BIOME_FALLBACK[asked] or "Grass" end
					if asked ~= "Grass" and #sprigKinds[asked] > 0 then
						kind, other = asked, S[asked]
					end
				end
			else
				local T, C = S.Tall, S.Clover
				if (lush > T.Above and kindRoll < T.Share or kindRoll < dry * CFG.Tones.DryTall) and #sprigKinds.Tall > 0 then
					kind, other = "Tall", T
				elseif lush < C.Below and kindRoll < C.Share and #sprigKinds.Clover > 0 then
					kind, other = "Clover", C
				end
			end
			if other then
				h = other.Height[1] + (other.Height[2] - other.Height[1]) * sizeRoll
				w = other.Width[1] + (other.Width[2] - other.Width[1]) * widthRoll
			end
		end
		if mixed then
			h *= mixed.height
			w *= 0.85 + 0.15 * mixed.height
		end
		if pos then
			local n = data.n + 1
			data.n = n
			-- ground that is not grassy itself (bare earth, ash, sand) takes the biome's grass colour
			-- and every facet is pulled towards the smooth biome colour field, so facet edges and biome
			-- borders do not show as patches
			local base = ground
			if mixed and (gkind or mixed.basePull > 0) then
				base = ground:Lerp(tonedTint(mixed.base), mixed.basePull)
			end
			-- blades a little lighter and yellower than the ground, varied
			local c = base:Lerp(Color3.fromRGB(190, 200, 110), 0.04 + warm * 0.14)
			local toneK = CFG.Tones.Strength
			if dry > 0 then c = c:Lerp(TONE_DRY, dry * toneK) end
			if fresh > 0 then c = c:Lerp(TONE_FRESH, fresh * toneK) end
			if cool > 0 then c = c:Lerp(TONE_COOL, cool * toneK * 0.8) end
			if mixed and mixed.tint then
				c = c:Lerp(tonedTint(mixed.tint), math.min(0.85, mixed.tintK))
			end
			c = Color3.new(math.min(1, c.R * shade), math.min(1, c.G * shade), math.min(1, c.B * shade))
			local straw = set and set.Straw
			if kind == "Tall" then
				c = c:Lerp(TONED_STRAW, straw or CFG.Sprigs.Tall.Straw) -- ripening seed heads
			elseif kind == "Clover" or kind == "Fern" then
				c = c:Lerp(Color3.new(c.R * 0.6, c.G * 0.85, c.B * 0.6), CFG.Sprigs[kind].Deepen * 4)
			elseif kind == "Tuft" then
				c = c:Lerp(TONED_STRAW, straw or CFG.Sprigs.Tuft.Straw)
			elseif kind == "Reed" then
				c = c:Lerp(Color3.new(c.R * 0.8, c.G * 0.95, c.B * 0.75), 0.4)
			end
			-- flowers: the blade's set decides how many and which
			local flower = nil
			if set and set.Flowers ~= nil then
				local f = set.Flowers
				if flowerRoll < math.min(CFG.FlowerPatch.Most, f[1] * mixed.drift * Cover.patch(pos.X, pos.Z)) then
					local list = f[2]
					flower = tonedTint(list[Cover.flowerKind(pos.X, pos.Z, #list, warm)])
				end
			elseif set == nil or set.Name == "Meadow" then
				if flowerRoll < CFG.FlowerChance * Cover.patch(pos.X, pos.Z) then
					flower = TONED_FLOWERS[Cover.flowerKind(pos.X, pos.Z, #TONED_FLOWERS, warm)]
				end
			end
			local list = sprigs and sprigKinds[kind]
			data[n] = {
				pos = pos - Vector3.new(0, 0.15, 0), -- root slightly into the ground
				yaw = CFrame.Angles(0, yaw, 0),
				h = h,
				w = w,
				lift = CFrame.new(0, h / 2, 0),
				color = c,
				ground = ground, -- far blades fade into this so the edge melts away
				phase = phase,
				flower = flower,
				variant = list and list[1 + math.floor(phase * 997) % #list] or nil,
				flat = 0,
				push = 0,
				pushV = 0,
				pushX = 0,
				pushZ = 0,
			}
		end
		data.tried = i
		data.cum[i] = data.n
	end
end

-- The same for the meadow: clumps from GrassMeadow's look, and with attempt 1 the chunk's weeds and tall stands
-- (every detail band shows those; past the clumps GrassRings carries them on, from the same list).
function Cover.growMeadow(data, upTo, topY)
	local Look = Cover.Look
	local MESH = Look.mesh
	local size, rng = CFG.ChunkSize, data.rng
	local x0, z0 = data.cx * size, data.cz * size
	local windYaw = Look.windYaw()
	local function add(pos, turn, w, h, color, near, far, phase, flower)
		local n = data.n + 1
		data.n = n
		data[n] = {
			pos = pos - Vector3.new(0, 0.1, 0), yaw = CFrame.Angles(0, turn, 0), w = w, h = h,
			lift = CFrame.new(0, h / 2, 0), color = color, phase = phase, flower = flower,
			variant = Cover.variantOf[near], near = Cover.variantOf[near], far = Cover.variantOf[far],
			flat = 0, push = 0, pushV = 0, pushX = 0, pushZ = 0,
		}
	end
	for i = data.tried + 1, upTo do
		if i % GROW_CHECK == 0 and os.clock() > growStopAt and coroutine.isyieldable() then
			coroutine.yield()
		end
		if i == 1 then
			if not data.plants then data.plants, data.plantAt = Look.plants(data.cx, data.cz), 0 end
			while data.plantAt < #data.plants do
				data.plantAt += 1
				local p = data.plants[data.plantAt]
				local pos, solid, _, gkind = groundAt(p.x, p.z, topY)
				data.anyGround = data.anyGround or solid
				if pos then
					local s = Look.spot(p.x, pos.Y, p.z, gkind)
					if Look.plantGrows(p, s) then
						local mesh = MESH[p.kind]
						add(pos, p.turn or (windYaw + (p.roll - 0.5) * 1.1), mesh.W * p.size, mesh.H * p.size * math.clamp(s.height, 0.7, 1.15),
							Look.plantColor(p, s), p.kind, if p.stand then p.kind else p.kind .. "Far", p.roll * math.pi * 2, nil)
					end
				end
				if data.plantAt % GROW_CHECK == 0 and os.clock() > growStopAt and coroutine.isyieldable() then
					coroutine.yield()
				end
			end
			data.plants = nil
		end
		local x, z = x0 + rng:NextNumber() * size, z0 + rng:NextNumber() * size
		local pick, turn, tall, wide = rng:NextNumber(), rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
		local shade, flowerRoll, warm = rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
		local pos, solid, _, gkind = groundAt(x, z, topY)
		data.anyGround = data.anyGround or solid
		if pos then
			local s = Look.spot(x, pos.Y, z, gkind)
			-- a mown lawn is only its low, even cover
			if Look.grows(x, z, s.density) and not s.lawn then
				local c = Look.lit(s.color)
				local k = 0.9 + 0.2 * shade
				c = Color3.new(math.min(1, c.R * k), math.min(1, c.G * k), math.min(1, c.B * k))
				local h = 1.75 * s.height * (0.8 + 0.4 * tall)
				local flower = nil
				if flowerRoll < CFG.FlowerPatch.Most then
					local mixed = Biomes.sample(x, pos.Y, z, gkind)
					local f = Biomes.pick(mixed, warm).Flowers
					if f and flowerRoll < f[1] * mixed.drift * Cover.patch(x, z) then
						flower = tonedTint(f[2][Cover.flowerKind(x, z, #f[2], warm)])
					end
				end
				add(pos, windYaw + (turn - 0.5) * 1.1, 2.3 + 0.7 * wide, h, c,
					"Clump" .. 1 + math.floor(pick * 2.999), if pick > 0.5 then "Tuft1" else "Tuft2", turn * math.pi * 2, flower)
			end
		end
		data.tried = i
		data.cum[i] = data.n
	end
end

-- How a carpet patch looks at a spot: whether one stands there, its height factor and its colour. The same
-- steps as an average blade in growMore, without the blade-to-blade variation, so sprigs and carpet match.
function Cover.look(x, y, z, ground, gkind, roll, density)
	tonedColours()
	local lush = math.clamp(math.noise(x * CFG.LushScale, z * CFG.LushScale, 9.1) * 1.4 + 0.5, 0, 1)
	local tall = 1 + CFG.LushHeight * lush
	local mixed = Biomes and Biomes.sample(x, y, z, gkind)
	local c = ground
	if mixed then
		-- thin biomes: whole drifts are left out, by noise, so the small and the large patches agree
		if mixed.density * density < 1 and math.clamp(math.noise(x * 0.09, z * 0.09, 57.3) * 1.1 + 0.5, 0, 1) >= mixed.density * density then
			return false
		end
		tall *= mixed.height
		if gkind or mixed.basePull > 0 then c = c:Lerp(tonedTint(mixed.base), mixed.basePull) end
	end
	c = c:Lerp(Color3.fromRGB(190, 200, 110), 0.11)
	local dry, fresh, cool = toneAt(x, z)
	local toneK = CFG.Tones.Strength
	if dry > 0 then c = c:Lerp(TONE_DRY, dry * toneK) end
	if fresh > 0 then c = c:Lerp(TONE_FRESH, fresh * toneK) end
	if cool > 0 then c = c:Lerp(TONE_COOL, cool * toneK * 0.8) end
	if mixed and mixed.tint then c = c:Lerp(tonedTint(mixed.tint), math.min(0.85, mixed.tintK)) end
	local shade = 0.95 + 0.06 * roll
	return true, tall, Color3.new(math.min(1, c.R * shade), math.min(1, c.G * shade), math.min(1, c.B * shade))
end

---------------------------------------------------------------------------
-- Motion
---------------------------------------------------------------------------
local RAD = math.pi / 180
local sin, max, exp, sqrt, noise = math.sin, math.max, math.exp, math.sqrt, math.noise
local fromAxisAngle = CFrame.fromAxisAngle
local UP = Vector3.yAxis

-- The shared wind field (ReplicatedStorage.WindField), when the weather system
-- is installed: it gives every spot its own wind, so gusts cross the grass as
-- moving fronts. Without it the grass falls back to workspace.GlobalWind.
local WindField
local function windField()
	if WindField == nil then
		local m = ReplicatedStorage:FindFirstChild("WindField")
		local ok, mod = pcall(function() return m and require(m) end)
		WindField = ok and mod or false
	end
	return WindField
end

local function strengthOf(speed)
	return math.clamp(speed / CFG.WindFull, CFG.WindMin, CFG.WindMax)
end

-- Wind strength at a chunk: at its upwind and downwind edges, so blades in
-- between can be blended and a front moves smoothly through the chunk.
local function chunkWind(data, ws, wx, wz)
	local F = windField()
	if not F then return ws, ws end
	local h = CFG.ChunkSize / 2
	return strengthOf(F.at(data.x - wx * h, data.z - wz * h)), strengthOf(F.at(data.x + wx * h, data.z + wz * h))
end

local function windVector()
	local F = windField()
	if F then
		local here = workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position or Vector3.zero
		local dx, dz = F.direction()
		return strengthOf(F.at(here.X, here.Z)), dx, dz
	end
	local w = workspace.GlobalWind
	if w.Magnitude < 0.05 then w = CFG.Wind end
	local flat = Vector3.new(w.X, 0, w.Z)
	local speed = flat.Magnitude
	if speed < 1e-3 then return 1, 0, 0 end
	-- strength: 1 at CFG.WindFull studs/s (WeatherFX sets GlobalWind from the weather)
	local strength = strengthOf(speed)
	return strength, flat.X / speed, flat.Z / speed
end

-- Bend one blade: lean angles along X and Z combined into a single tilt about
-- the horizontal axis at right angles to the lean.
local function bladeCFrame(b, ax, az)
	local mag = sqrt(ax * ax + az * az)
	local base = CFrame.new(b.pos)
	if mag < 1e-4 then
		return base * b.yaw * b.lift
	end
	local axis = Vector3.new(az / mag, 0, -ax / mag) -- UP x lean direction
	return base * fromAxisAngle(axis, mag) * b.yaw * b.lift
end

-- Writes one blade's parts and CFrames into the lists from index n, and
-- returns the new n. A curved blade is a stem leaning part of the way and a
-- tip hinged on the stem's top leaning further; whip is extra tip lean.
local sinf, cosf = math.sin, math.cos
local function pose(b, ax, az, whip, parts, cfs, n)
	local top = b.top
	local cf
	if not top then
		cf = bladeCFrame(b, ax, az)
		n += 1
		parts[n] = b.part
		cfs[n] = cf
	else
		local mag = sqrt(ax * ax + az * az)
		local bp = b.pos
		if mag < 1e-4 then
			local low = CFrame.new(bp) * b.yaw * b.lift
			cf = low * b.lift * b.lift
			parts[n + 1], cfs[n + 1] = b.part, low
		else
			local dx, dz = ax / mag, az / mag
			local axis = Vector3.new(dz, 0, -dx)
			local a1 = mag * CFG.CurveLow
			local half = b.half
			local s1 = sinf(a1) * half
			parts[n + 1], cfs[n + 1] = b.part, CFrame.new(bp) * fromAxisAngle(axis, a1) * b.yaw * b.lift
			cf = CFrame.new(bp.X + dx * s1, bp.Y + cosf(a1) * half, bp.Z + dz * s1)
				* fromAxisAngle(axis, mag * CFG.CurveHigh + whip) * b.yaw * b.lift
		end
		parts[n + 2], cfs[n + 2] = top, cf
		n += 2
	end
	if b.fpart then
		n += 1
		parts[n] = b.fpart
		cfs[n] = cf * b.tip * b.seat
	end
	return n
end

local function restLean(ws)
	return CFG.WindSway * 0.55 * ws * RAD
end

---------------------------------------------------------------------------
-- Chunks
---------------------------------------------------------------------------
-- Level of detail by distance, so the grass thins and shortens towards the
-- edge of its range instead of stopping at a hard circle.
-- Each band keeps fewer, shorter blades and tints them towards the ground
-- colour, and the outermost bands drop flowers, so the field feathers out.
local LOD = {
	{ upTo = 0.34, keep = 1, height = 1, tint = 0 },
	{ upTo = 0.5, keep = 0.7, height = 0.92, tint = 0.12 },
	{ upTo = 0.66, keep = 0.42, height = 0.8, tint = 0.3 },
	{ upTo = 0.82, keep = 0.22, height = 0.66, tint = 0.5, noFlowers = true },
	{ upTo = 9, keep = 0.1, height = 0.52, tint = 0.72, noFlowers = true },
}
-- With the carpet the sprigs only have to feather out into it: it hides the ground, so they can thin
-- sooner, and they keep more of their height and colour because it carries on in both.
Cover.LOD = {
	{ upTo = 0.42, keep = 1, height = 1, tint = 0 },
	{ upTo = 0.62, keep = 0.55, height = 0.94, tint = 0.08 },
	{ upTo = 0.8, keep = 0.28, height = 0.86, tint = 0.18 },
	{ upTo = 9, keep = 0.1, height = 0.76, tint = 0.3, noFlowers = true },
}
Cover.ALONE = LOD
-- In the meadow the rings stand at the same height and colour, so clumps only thin out and change to their far mesh.
Cover.MEADOW_LOD = {
	{ upTo = 0.54, keep = 1, height = 1, tint = 0, near = true },
	{ upTo = 0.8, keep = 0.7, height = 1, tint = 0 },
	{ upTo = 9, keep = 0.45, height = 1, tint = 0, noFlowers = true },
}
-- How far the sprigs reach now.
function Cover.radius()
	return Cover.meadow and Q.Meadow.Near or Cover.on and Q.Carpet.Near or Q.Radius
end
-- After the meshes or the quality changed: the bands and ranges that go with them (call clearAll first).
-- The mist look's switch (attribute MistAwe on Lighting, 0..1) changes the meadow's colours with it.
function Cover.readLook()
	if not Cover.Look then return end
	local on = (tonumber(Lighting:GetAttribute("MistAwe")) or 0) > 0.5
	if Cover.Look.setLook(on) and started and Cover.meadow then
		Cover.clearAll()
		Cover.refresh()
	end
end

function Cover.refresh()
	if Cover.Touch then Cover.Touch.reset() end
	if Cover.meadow then
		LOD = Cover.MEADOW_LOD
		Carpet.setRange(Q.Meadow.Near, Q.Meadow)
		Cover.Touch.setLevel(level)
		return
	end
	LOD = Cover.on and Cover.LOD or Cover.ALONE
	if Cover.on then Carpet.setRange(Q.Carpet.Near, Q.Carpet.Far) end
end
-- The edge is not a perfect circle: each chunk's distance is stretched or
-- shrunk a little by smooth noise, so the outline wanders like a real meadow.
local EDGE_WOBBLE = 0.22
local function edgeDistance(d, cx, cz)
	return d * (1 - EDGE_WOBBLE * math.clamp(math.noise(cx * 0.21, cz * 0.21, 3.7) * 1.6, -1, 1))
end
local function lodFor(d)
	local f = d / Cover.radius()
	for i, l in ipairs(LOD) do
		if f <= l.upTo then return i end
	end
	return #LOD
end
-- Attempts a detail band needs, and how many blades they placed.
local function needFor(data, lod)
	return math.min(data.full, math.ceil(data.full * LOD[lod].keep))
end
local function shownCount(data, lod)
	local need = needFor(data, lod)
	return need > 0 and (data.cum[need] or data.n) or 0
end


local sweeps = {} -- sweeps: { x, z, dx, dz, len, half, t0, dur, f, y }
local cutList = {} -- blades growing back: { b = blade, ch = chunk }
local bloomList = {} -- extra flower heads: { b = blade, untilT = number }
local clippings = {} -- flying bits: { part, x, y, z, vx, vy, vz, t0, spin }
local clipPool = {}

-- How much of its height a blade has right now (1 unless it was cut).
local function cutFactor(b, now)
	local at = b.cutAt
	if not at then return 1 end
	local C = CFG.Cut
	local grown = (now - at - C.Delay) / C.Regrow
	if grown >= 1 then
		b.cutAt = nil
		return 1
	end
	return C.To + (1 - C.To) * math.max(0, grown)
end

-- Clearings (Grass.clear): short, sparse grass around a spot, such as an Alchemy flower, so a
-- small find is not drowned by tall blades. Kept in a 16-stud grid; each blade caches its factor
-- until the clearings change (clearVersion).
local CLEAR_CELL = 16
local clearGrid = {} -- [cellKey] = { clearing, ... }
local clearById = {}
local clearVersion, clearNext = 0, 0
local function clearCellKey(cx, cz) return cx * 65536 + cz end
local function clearFactor(b)
	if b.cv == clearVersion then return b.cf end
	local f = 1
	local x, z = b.pos.X, b.pos.Z
	local list = clearGrid[clearCellKey(math.floor(x / CLEAR_CELL), math.floor(z / CLEAR_CELL))]
	if list then
		for _, c in ipairs(list) do
			local dx, dz = x - c.x, z - c.z
			local d2 = dx * dx + dz * dz
			if d2 < c.r * c.r then
				local t = math.sqrt(d2) / c.r -- 0 at the centre, 1 at the rim
				local keep = 0.3 + 0.7 * t -- sparser towards the centre
				local g
				if (b.phase * 7.919) % 1 > keep then
					g = 0.04 -- this blade sinks out of sight
				else
					g = 0.3 + 0.7 * t ^ 1.3 -- and shorter: a soft falloff, not a mown circle
				end
				if g < f then f = g end
			end
		end
	end
	b.cv, b.cf = clearVersion, f
	return f
end

-- The clearings that were asked for before the meadow's rings took over.
function Cover.keepClearings()
	for id, c in clearById do Carpet.clear(id, c.x, c.z, c.r) end
end

-- How high a shown blade stands now: its own height, less what was cut, cleared, burnt or lowered (GrassTouch).
function Cover.heightNow(b, now)
	return b.hShown * cutFactor(b, now) * clearFactor(b) * math.min(b.tH or 1, b.tW or 1)
end

-- Beside a clearing no wild flower stands, so the flower you can pick is the only one there.
function Cover.quiet(b)
	for _, c in clearById do
		local dx, dz, r = b.pos.X - c.x, b.pos.Z - c.z, c.r + CFG.FlowerQuiet
		if dx * dx + dz * dz < r * r then return true end
	end
	return false
end

-- Size and Color are only written when they change: resizing a MeshPart is
-- far dearer than moving it, and pooled parts often come back already right.
local sizedAs = setmetatable({}, { __mode = "k" })
local colouredAs = setmetatable({}, { __mode = "k" })
local function setSize(p, v)
	if sizedAs[p] ~= v then
		p.Size = v
		sizedAs[p] = v
	end
end
local function setColor(p, c, flower)
	if colouredAs[p] ~= c then
		if Cover.meadow and not flower then Cover.Look.paint(p, c) else p.Color = c end
		colouredAs[p] = c
	end
end

-- Sets a shown blade's height (parts, hinge offsets, flower seat).
-- A detail band shortens a blade (b.lodH) by sinking it into the ground, not
-- by resizing it, so moving between bands never resizes a part.
local function applyHeight(b, h)
	if b.top then
		local size = Vector3.new(CFG.Thickness, h / 2, b.w)
		setSize(b.part, size)
		setSize(b.top, size)
		b.half = h / 2
		b.lift = CFrame.new(0, h / 4, 0)
		b.tip = b.lift
	else
		local full = h / (b.lodH or 1)
		local mesh = Cover.meadow and Cover.meshOf[b.variant]
		if mesh then
			-- these meshes lean, so their box does not stand centred on the root
			local w, size, off = b.w, mesh.Size, mesh.Off
			setSize(b.part, Vector3.new(w * size.X, full * size.Y, w * size.Z))
			b.lift = CFrame.new(w * off.X, h - full + full * off.Y, w * off.Z)
			b.tip = CFrame.new(0, full * size.Y / 2, 0)
			b.ax = nil
			return
		elseif b.sprig then
			setSize(b.part, Vector3.new(b.w, full, b.w))
		else
			setSize(b.part, Vector3.new(CFG.Thickness, full, b.w))
		end
		-- top at h, the rest of the part below the ground
		b.lift = CFrame.new(0, h - full / 2, 0)
		b.tip = CFrame.new(0, full / 2, 0)
	end
	b.ax = nil -- its hinge moved: pose it again even if the lean is the same
end

local function bandColor(b, l)
	return b.tC or (l.tint > 0 and b.ground) and b.color:Lerp(b.ground, l.tint) or b.color
end

-- Gives a blade its parts for a detail band (from the pools).
local function dressBlade(b, color, curved)
	if curved then
		local stem, top = takeStem(), takePart()
		setColor(stem, color)
		setColor(top, color)
		b.part, b.top = stem, top
	elseif b.variant then
		local p = takeSprig(b.variant)
		setColor(p, color)
		b.part, b.top, b.sprig = p, nil, true
	else
		local p = takePart()
		setColor(p, color)
		b.part, b.top = p, nil
	end
end

local function dressFlower(b)
	if Cover.quiet(b) or (b.tH and b.tH < 0.6) then return end
	local f, size, seat, color = takeFlower(b.flower, b.phase)
	setSize(f, size)
	setColor(f, color, true)
	b.fpart, b.seat, b.fsize = f, seat, size
end

-- Returns a blade's parts to the pools (parked: call flushPark after).
local function releaseBlade(b)
	if b.top then
		giveStem(b.part)
		givePart(b.top)
		b.part, b.top = nil, nil
	elseif b.sprig then
		giveSprig(b.part, b.variant)
		b.part, b.sprig = nil, nil
	elseif b.part then
		givePart(b.part)
		b.part = nil
	end
	if b.fpart then
		giveFlower(b.fpart)
		b.fpart = nil
		b.bloom = nil
	end
	b.ch = nil
end

-- Showing a chunk, or moving it to another detail band, is spread over
-- frames: each chunk keeps a cursor, and workChunk dresses or re-details
-- blades until the frame's plan budget is spent. A chunk part-way through is
-- shown as far as it got.
--   ch.n      blades that have parts (animated)
--   ch.target blades its band shows
--   ch.fix    blades 1..fix still carry the previous band's colour and sinking
--   ch.fixAt  next blade to re-detail
local busy = {} -- keys of chunks with work left, nearest to the lead point first
local leadX, leadZ = 0, 0 -- the point chunks are ranked from (where you will be in PlanLead seconds)
local fastShare = 0 -- 0 at a walk, 1 at CFG.Fast.Full studs/s and over
local workParts, workCFrames = {}, {}
Cover.swapped = {} -- parts whose blade took its other mesh, and their variants

local function workChunk(k, ch, stopAt)
	local data, l = ch.data, LOD[ch.lod]
	local curved = Q.Curve and ch.lod == 1 and not data.sprigs
	local lx, lz = ch.leanX, ch.leanZ
	local now = os.clock()
	local nb = 0
	local steps = 0
	while ch.fixAt <= ch.fix do
		local b = data[ch.fixAt]
		local color = bandColor(b, l)
		if b.near then
			local variant = l.near and b.near or b.far
			if variant ~= b.variant then
				table.insert(Cover.swapped, b.part)
				table.insert(Cover.swapped, b.variant)
				b.part, b.variant = takeSprig(variant), variant
			end
		end
		setColor(b.part, color)
		if b.top then setColor(b.top, color) end
		b.lodH = curved and 1 or l.height
		b.hShown = b.h * l.height
		applyHeight(b, Cover.heightNow(b, now))
		if l.noFlowers then
			if b.fpart then
				giveFlower(b.fpart)
				b.fpart, b.bloom = nil, nil
			end
		elseif b.flower and not b.fpart then
			dressFlower(b)
		end
		nb = pose(b, lx, lz, 0, workParts, workCFrames, nb)
		b.ax, b.az = lx, lz
		ch.fixAt += 1
		steps += 1
		if steps % 8 == 0 and os.clock() >= stopAt then break end
	end
	while ch.fixAt > ch.fix and ch.n < ch.target and (steps % 8 ~= 0 or steps == 0 or os.clock() < stopAt) do
		local i = ch.n + 1
		local b = data[i]
		if b.near then b.variant = l.near and b.near or b.far end
		b.ch = ch
		dressBlade(b, bandColor(b, l), curved)
		b.lodH = curved and 1 or l.height
		b.hShown = b.h * l.height
		applyHeight(b, Cover.heightNow(b, now))
		b.push, b.pushV, b.pushX, b.pushZ, b.flat = 0, 0, 0, 0, 0
		if b.flower and not l.noFlowers then dressFlower(b) end
		nb = pose(b, lx, lz, 0, workParts, workCFrames, nb)
		b.ax, b.az = lx, lz
		ch.n = i
		steps += 1
	end
	if nb > 0 then
		for i = nb + 1, #workParts do
			workParts[i] = nil
			workCFrames[i] = nil
		end
		workspace:BulkMoveTo(workParts, workCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		for i = 1, nb do
			local p = workParts[i]
			if p.Parent ~= folder then p.Parent = folder end
		end
	end
	for i = 1, #Cover.swapped, 2 do giveSprig(Cover.swapped[i], Cover.swapped[i + 1]) end
	table.clear(Cover.swapped)
	flushPark() -- flowers given back in a band without flowers
	return ch.fixAt > ch.fix and ch.n >= ch.target
end

local function showChunk(k, data, ws, wx, wz, lod)
	-- posed at the same lean the far-chunk pass would give it, and remembered,
	-- so the next frame does not move every new blade a second time
	local wa, wb = chunkWind(data, ws, wx, wz)
	local lean = restLean((wa + wb) / 2)
	local count = shownCount(data, lod)
	chunks[k] = {
		data = data, n = 0, target = count, fix = 0, fixAt = 1, lod = lod,
		settled = true, skip = count % 8, leanX = wx * lean, leanZ = wz * lean, queued = true,
	}
	table.insert(busy, k)
end

local function hideChunk(k)
	local ch = chunks[k]
	if not ch then return end
	local tHide = os.clock()
	for i = 1, ch.n do
		releaseBlade(ch.data[i])
	end
	ch.gone = true -- cut and bloom lists still holding this chunk skip it
	chunks[k] = nil
	flushPark()
	hideTimes += os.clock() - tHide
end

-- A shown chunk that crossed into another detail band keeps the parts of the
-- blades it still shows: only their colour and sinking change (over frames),
-- blades it no longer shows go back to the pools and new ones are dressed.
local function redetailChunk(k, ws, wx, wz, lod)
	local ch = chunks[k]
	local data = ch.data
	local curvedOld = Q.Curve and ch.lod == 1 and not data.sprigs
	local curved = Q.Curve and lod == 1 and not data.sprigs
	if curvedOld ~= curved then
		hideChunk(k)
		showChunk(k, data, ws, wx, wz, lod)
		return
	end
	local count = shownCount(data, lod)
	for i = count + 1, ch.n do
		releaseBlade(data[i])
	end
	flushPark()
	ch.n = math.min(ch.n, count)
	ch.fix, ch.fixAt = ch.n, 1
	ch.target, ch.lod = count, lod
	if not ch.queued then
		table.insert(busy, k)
	end
	ch.queued = true
end

local function leadDistance(k)
	local ch = chunks[k]
	if not ch then return -1 end -- gone: dropped first
	local dx, dz = ch.data.x - leadX, ch.data.z - leadZ
	return dx * dx + dz * dz
end
local byLead = function(a, b) return leadDistance(a) < leadDistance(b) end

-- Carries on the chunks with work left, nearest to the lead point first,
-- until stopAt. Returns true while any is left.
local function workBusy(stopAt)
	if #busy > 1 then table.sort(busy, byLead) end
	local i = 1
	while i <= #busy do
		if os.clock() >= stopAt then return true end
		local k = busy[i]
		local ch = chunks[k]
		if not ch then
			table.remove(busy, i)
		else
			local t0 = os.clock()
			local done = workChunk(k, ch, stopAt)
			showTimes += os.clock() - t0
			showCount += 1
			if done then
				ch.queued = nil
				table.remove(busy, i)
			else
				return true
			end
		end
	end
	return false
end

local function clearAll()
	if Cover.Touch then Cover.Touch.reset() end
	for k in pairs(chunks) do hideChunk(k) end
	table.clear(cache)
	table.clear(busy)
	cacheCount = 0
	growJob = nil
	if Carpet then Carpet.clearAll() end
end
Cover.clearAll = clearAll

---------------------------------------------------------------------------
-- Who bends grass
---------------------------------------------------------------------------
local extraRoots = {}
local rescanAt = nil -- os.clock() of the next scan for grass pushers; nil while stopped
local connections = {} -- everything Grass.start connects, for Grass.stop
local function scanCharacters()
	table.clear(extraRoots)
	for _, m in ipairs(workspace:GetChildren()) do
		if m:IsA("Model") and not Players:GetPlayerFromCharacter(m) then
			local hum = m:FindFirstChildOfClass("Humanoid")
			local root = hum and (m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart)
			if root then table.insert(extraRoots, root) end
		end
	end
	-- anything else can join with the GrassPusher tag (a cart, a boulder)
	for _, p in ipairs(CollectionService:GetTagged("GrassPusher")) do
		if p:IsA("BasePart") then table.insert(extraRoots, p) end
	end
end

local lastFall = setmetatable({}, { __mode = "k" }) -- [root] = vertical speed last frame

local function gatherPushers(center, range)
	table.clear(pushers)
	local function add(root)
		if root and root.Parent then
			local p = root.Position
			if (Vector3.new(p.X - center.X, 0, p.Z - center.Z)).Magnitude < range then
				-- feet, not hips: a character's root sits ~3 studs up
				local size = root.Size
				local v = root.AssemblyLinearVelocity
				local speed = sqrt(v.X * v.X + v.Z * v.Z)
				local sp = math.min(speed / CFG.PushSpeedFull, 1)
				local r = CFG.PushRadius * math.clamp(max(size.X, size.Z) / 2, 1, 3) * (1 + CFG.PushSpeedGrow * sp)
				local big = math.clamp(max(size.X, size.Z) / 2, 1, 3)
				local tramp = big >= CFG.Trample.Heavy and (speed > 1 and 1 or 0) or CFG.Trample.RunWeight * sp
				local ps = { x = p.X, y = p.Y - size.Y / 2 - 2, z = p.Z, r = r, bias = 0, vx = 0, vz = 0, tramp = tramp }
				-- a hard landing: it was falling fast last frame and is not any more
				local fell = lastFall[root]
				lastFall[root] = v.Y
				if fell and fell < -CFG.Land.Speed and v.Y > -2 then
					local L = CFG.Land
					local hard = math.clamp((-fell - L.Speed) / (L.Speed * 2), 0, 1)
					Grass.impulse(Vector3.new(ps.x, ps.y, ps.z), L.Radius[1] + (L.Radius[2] - L.Radius[1]) * hard, Cover.meadow and 0.5 + 0.35 * hard or L.Strength, L.Time)
				end
				if speed > 1 then
					ps.bias, ps.vx, ps.vz = CFG.WakeBias * sp, v.X / speed, v.Z / speed
				end
				table.insert(pushers, ps)
				-- a horse presses the low cover too, so its hoofprints can be seen
				if Cover.meadow and tramp == 1 then Cover.Touch.tread(root, ps.x, ps.y, ps.z) end
			end
		end
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local c = plr.Character
		add(c and c:FindFirstChild("HumanoidRootPart"))
	end
	for _, r in ipairs(extraRoots) do add(r) end
	-- impulse rings: a band of bent grass that travels outward and fades
	local now = os.clock()
	for i = #impulses, 1, -1 do
		local im = impulses[i]
		local u = (now - im.t0) / im.dur
		if u >= 1 then
			table.remove(impulses, i)
		else
			local front = im.r * (1 - (1 - u) * (1 - u)) -- fast at first, slowing
			local band = max(2, im.r * CFG.ImpulseBand)
			table.insert(pushers, { x = im.x, y = im.y, z = im.z, r = front + band, ring = front, band = band, f = im.f * (1 - u) })
		end
	end
	-- sweeps: a strip of grass laid along a line, running out from its origin and fading
	for i = #sweeps, 1, -1 do
		local sw = sweeps[i]
		local u = (now - sw.t0) / sw.dur
		if u >= 1 then
			table.remove(sweeps, i)
		else
			local reach = sw.len * math.min(1, u * 3) -- the front runs out in the first third
			table.insert(pushers, {
				x = sw.x + sw.dx * sw.len / 2, y = sw.y, z = sw.z + sw.dz * sw.len / 2, r = sw.len / 2 + sw.half,
				sweep = sw, reach = reach, f = sw.f * (1 - u * u),
			})
		end
	end
end

---------------------------------------------------------------------------
-- Centre of the grass: your character, else the title-menu focus, else the camera
---------------------------------------------------------------------------
local function centre()
	local plr = Players.LocalPlayer
	local c = plr and plr.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if root then return root.Position end
	local focus = ReplicatedStorage:GetAttribute("MenuFocus")
	if typeof(focus) == "Vector3" then return focus end
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.Position or Vector3.zero
end

---------------------------------------------------------------------------
-- Motes: one emitter that follows the player over grass
---------------------------------------------------------------------------
local WorldTime
local function nightShare()
	if WorldTime == nil then
		local m = ReplicatedStorage:FindFirstChild("WorldTime")
		local ok, mod = pcall(function() return m and require(m) end)
		WorldTime = ok and mod or false
	end
	if not WorldTime then return 0 end
	local ok, clock = pcall(WorldTime.clock)
	if not ok or type(clock) ~= "number" then return 0 end
	-- 0 by day, 1 at night, easing through the hour around 06:00 and 18:00
	local toDusk = math.min(math.abs(clock - 6), math.abs(clock - 18))
	local dark = (clock < 6 or clock > 18) and 1 or 0
	return toDusk >= 0.5 and dark or (0.5 + (dark - 0.5) * toDusk * 2)
end

local function ensureMotes()
	if moteEmitter then return end
	local M = CFG.Motes
	moteAnchor = Instance.new("Part")
	moteAnchor.Name = "GrassMotes"
	moteAnchor.Anchored = true
	moteAnchor.CanCollide = false
	moteAnchor.CanQuery = false
	moteAnchor.CanTouch = false
	moteAnchor.CastShadow = false
	moteAnchor.Transparency = 1
	moteAnchor.Size = M.Box
	moteEmitter = Instance.new("ParticleEmitter")
	moteEmitter.Name = "Motes"
	if M.Texture ~= "" then moteEmitter.Texture = M.Texture end
	moteEmitter.Color = ColorSequence.new(Theme.Color.Gold)
	moteEmitter.LightEmission = 1
	moteEmitter.LightInfluence = 0
	moteEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, M.Size),
		NumberSequenceKeypoint.new(0.8, M.Size),
		NumberSequenceKeypoint.new(1, 0),
	})
	moteEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.15),
		NumberSequenceKeypoint.new(0.75, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	moteEmitter.Lifetime = M.Lifetime
	moteEmitter.Speed = NumberRange.new(0.2, 0.9)
	moteEmitter.SpreadAngle = Vector2.new(180, 180)
	moteEmitter.Drag = 0.6
	moteEmitter.Rate = 0
	moteEmitter.Parent = moteAnchor
	moteAnchor.Parent = folder
end

-- Called with the stats, twice a second or so: rate follows quality, time of
-- day and how much grass is actually around; motes drift with the wind.
local function tuneMotes(blades, ws, wx, wz)
	local M = CFG.Motes
	local rate = 0
	if blades >= M.MinBlades then
		rate = (M.Rate[level] or 0) * (M.DayShare + (1 - M.DayShare) * nightShare())
	end
	if rate <= 0 and not moteEmitter then return end
	ensureMotes()
	moteEmitter.Rate = rate
	moteEmitter.Acceleration = Vector3.new(wx * ws * 1.5, M.Rise, wz * ws * 1.5)
	if not moteEmitter.Enabled then moteAt = Vector3.zero end -- look again: the grass here may only just have grown
end

local function followMotes(here)
	if not moteAnchor or moteEmitter.Rate <= 0 then return end
	if (here - moteAt).Magnitude < CFG.Motes.Follow then return end
	moteAt = here
	-- over the grass itself, not at the player's height (a horse, a slope); with no grass at your feet, as on a roof
	-- or in a street, there are none
	local n, y, h = 0, 0, 0
	Cover.eachBlade(here, CFG.Motes.Search, function(b)
		n += 1
		y += b.pos.Y
		h += b.hShown or 0
	end)
	moteEmitter.Enabled = n > 0
	if n == 0 then return end
	moteAnchor.CFrame = CFrame.new(here.X, y / n + math.max(1, h / n * 0.6) + CFG.Motes.Box.Y / 2, here.Z)
end

---------------------------------------------------------------------------
-- Per frame
---------------------------------------------------------------------------
local movedParts, movedCFrames = {}, {}
local nearBuf = {}
local want, wantList = {}, {}
local planAt, planCx, planCz, planPending = 0, nil, nil, false
local byDistance = function(a, b) return a.s < b.s end -- ranked from the lead point
local forgetList = {}
local byFar = function(a, b) return a.d > b.d end

-- Forgets the placed blades of the furthest chunks that are not shown, so the
-- remembered field does not grow without end as you travel.
-- Map parts stream in after the grass around them now and then (a jump across the map, a slow connection):
-- a road then lies over grass that already grew, or grass is missing on ground that came late. Every wide
-- part that arrives marks the grown chunks under it, and the next plan places those again.
Cover.stale = {}
function Cover.arrived(p)
	if not p:IsA("BasePart") then return end
	local sz = p.Size
	if sz.X * sz.Z < 12 and sz.X * sz.Y < 12 and sz.Y * sz.Z < 12 then return end
	if not started or not p.CanQuery or not p.CanCollide or p.Transparency > 0.5 then return end
	local cf = p.CFrame
	local r, u, b = cf.RightVector, cf.UpVector, cf.LookVector
	local hx = (math.abs(r.X) * sz.X + math.abs(u.X) * sz.Y + math.abs(b.X) * sz.Z) / 2
	local hz = (math.abs(r.Z) * sz.X + math.abs(u.Z) * sz.Y + math.abs(b.Z) * sz.Z) / 2
	if hx * hz < 2 then return end
	local here = Cover.here or cf.Position
	local reach = CFG.LateReach
	local x0, x1 = math.max(cf.X - hx, here.X - reach), math.min(cf.X + hx, here.X + reach)
	local z0, z1 = math.max(cf.Z - hz, here.Z - reach), math.min(cf.Z + hz, here.Z + reach)
	if (x0 > x1 or z0 > z1) and not Cover.meadow then return end
	local size = CFG.ChunkSize
	for cx = math.floor(x0 / size), math.floor(x1 / size) do
		for cz = math.floor(z0 / size), math.floor(z1 / size) do
			local k = key(cx, cz)
			local data = cache[k]
			if data then Cover.stale[k] = true end
		end
	end
	if Cover.meadow then
		-- the rings reach further than the sprigs
		local far = math.max(Q.Meadow.Horizon, Q.Meadow.Broad) * 1.25
		x0, x1 = math.max(cf.X - hx, here.X - far), math.min(cf.X + hx, here.X + far)
		z0, z1 = math.max(cf.Z - hz, here.Z - far), math.min(cf.Z + hz, here.Z + far)
		Carpet.late(x0, z0, x1, z1)
	elseif Cover.on then
		Carpet.late(x0, z0, x1, z1)
	end
end
function Cover.dropStale()
	coverCache, coverCount = {}, 0 -- roofs and bridges may have arrived too
	for k in Cover.stale do
		if cache[k] then
			hideChunk(k)
			cache[k] = nil
			cacheCount -= 1
			if growJob and growJob.k == k then growJob = nil end
		end
	end
	table.clear(Cover.stale)
end

local function trimCache(here)
	if cacheCount <= CFG.CacheChunks then return end
	table.clear(forgetList)
	for k, data in pairs(cache) do
		if not chunks[k] and not (growJob and growJob.k == k) then
			local x, z = data.x or 0, data.z or 0
			if data.empty then
				-- empty markers carry no position: forget them first
				table.insert(forgetList, { k = k, d = math.huge })
			else
				local dx, dz = x - here.X, z - here.Z
				table.insert(forgetList, { k = k, d = dx * dx + dz * dz })
			end
		end
	end
	table.sort(forgetList, byFar)
	local drop = cacheCount - math.floor(CFG.CacheChunks * 0.75)
	for i = 1, math.min(drop, #forgetList) do
		cache[forgetList[i].k] = nil
		cacheCount -= 1
	end
	table.clear(forgetList)
end

-- Which chunks should exist: grows missing ones nearest first (a few per
-- call), rebuilds ones that crossed into another detail band, drops ones out
-- of range. Returns true while chunks are still waiting to be grown.
local function plan(here, now, ws, wx, wz, full, lead)
	local size = CFG.ChunkSize
	local ccx, ccz = math.floor(here.X / size), math.floor(here.Z / size)
	local radius = Cover.radius()
	local reach = math.ceil(radius * (1 + EDGE_WOBBLE) / size)
	-- growing, showing and re-detailing chunks stops at the frame's budget;
	-- what is left waits for the next frame (the plan stays pending)
	local budget = CFG.PlanBudgetMs + (CFG.Fast.BudgetMs - CFG.PlanBudgetMs) * fastShare
	local stopAt = os.clock() + budget / 1000
	local pending = false
	-- the wanted set is worked out when you cross a chunk edge or the interval
	-- is up; frames in between only carry on down the same list
	leadX, leadZ = lead.X, lead.Z
	if full then
		if next(Cover.stale) then Cover.dropStale() end
		table.clear(want)
		table.clear(wantList)
		for dx = -reach, reach do
			for dz = -reach, reach do
				local cx, cz = ccx + dx, ccz + dz
				local mx, mz = (cx + 0.5) * size - here.X, (cz + 0.5) * size - here.Z
				local d = edgeDistance(sqrt(mx * mx + mz * mz), cx, cz)
				if d <= radius then
					local k = key(cx, cz)
					want[k] = true
					local ch = chunks[k]
					local lod = lodFor(d)
					if not ch or ch.lod ~= lod then
						-- missing, or crossed into another detail band
						local sx, sz = (cx + 0.5) * size - lead.X, (cz + 0.5) * size - lead.Z
						table.insert(wantList, { k = k, cx = cx, cz = cz, d = d, s = sx * sx + sz * sz, lod = lod })
					end
				end
			end
		end
		table.sort(wantList, byDistance)
	end
	-- chunks part-way through being shown come first (they are on screen)
	if workBusy(stopAt) then pending = true end
	-- growth goes to the nearest chunk that needs it: a far chunk part-way
	-- through growing is left (what it placed so far is kept, and a later job
	-- carries on from there) when a nearer one comes up
	growStopAt = stopAt
	if growJob and not want[growJob.k] then growJob = nil end
	if #wantList > 0 then
		for _, w in ipairs(wantList) do
			local k = w.k
			local done = chunks[k]
			if done and done.lod == w.lod then continue end
			if not want[k] then continue end
			if os.clock() >= stopAt then
				pending = true
				break
			end
			local data = cache[k]
			if data == nil or (data.empty and now >= data.retryAt) then
				if data == nil then cacheCount += 1 end
				data = newChunkData(w.cx, w.cz)
				cache[k] = data
			end
			if not data.empty then
				local need = needFor(data, w.lod)
				if data.tried < need then
					-- needs more blades placed first: one chunk grows at a time
					local tGrow = os.clock()
					local co, ok
					if growJob and growJob.k == k and growJob.need == need then
						co = growJob.co
						ok = coroutine.resume(co)
					else
						co = coroutine.create(Cover.meadow and Cover.growMeadow or growMore)
						ok = coroutine.resume(co, data, need, here.Y + 120)
					end
					growTimes += os.clock() - tGrow
					if ok and coroutine.status(co) ~= "dead" then
						growJob = { k = k, co = co, need = need }
						pending = true
						break
					end
					growJob = nil
				end
				if data.tried >= need then
					if data.tried > 0 and not data.anyGround then
						-- nothing under it has streamed in yet: try again later
						cache[k] = { n = 0, retryAt = now + 2, empty = true }
						if chunks[k] then hideChunk(k) end
					else
						if chunks[k] then
							redetailChunk(k, ws, wx, wz, w.lod)
						else
							showChunk(k, data, ws, wx, wz, w.lod)
						end
					end
				end
			end
		end
	end
	growStopAt = math.huge
	-- chunks queued this frame start with what is left of the budget
	if os.clock() < stopAt then
		if workBusy(stopAt) then pending = true end
	elseif #busy > 0 then
		pending = true
	end
	if full then
		for k in pairs(chunks) do
			if not want[k] then hideChunk(k) end
		end
		trimCache(here)
	end
	return pending
end

-- Slow work spread over frames: cut grass growing back, bloom flowers closing,
-- clippings in flight. Returns the new count of parts to move this frame.
local cutCursor = 0
local function housekeeping(now, n)
	local C = CFG.Cut
	local count = #cutList
	for _ = 1, math.min(C.PerFrame, count) do
		cutCursor = cutCursor % #cutList + 1
		local entry = cutList[cutCursor]
		local b, ch = entry.b, entry.ch
		if ch.gone or not b.part then
			-- its chunk went out of range: showChunk applies the cut when it comes back
			table.remove(cutList, cutCursor)
		else
			local factor = cutFactor(b, now)
			applyHeight(b, b.hShown * factor * clearFactor(b))
			ch.settled = false
			if factor >= 1 then table.remove(cutList, cutCursor) end
		end
		if #cutList == 0 then break end
	end
	for i = #bloomList, 1, -1 do
		local entry = bloomList[i]
		local b = entry.b
		if not b.bloom then
			table.remove(bloomList, i)
		elseif now >= entry.untilT then
			if b.fpart then giveFlower(b.fpart) end
			b.fpart, b.bloom = nil, nil
			table.remove(bloomList, i)
		elseif b.fpart then
			-- opens in the first half second, closes in the last
			local open = math.min(1, (now - entry.t0) / 0.5, (entry.untilT - now) / 0.5)
			setSize(b.fpart, b.fsize * math.max(0.05, open))
		end
	end
	for i = #clippings, 1, -1 do
		local c = clippings[i]
		local t = now - c.t0
		if t >= C.ClipTime then
			c.part.Parent = nil
			table.insert(clipPool, c.part)
			table.remove(clippings, i)
		else
			n += 1
			movedParts[n] = c.part
			movedCFrames[n] = CFrame.new(c.x + c.vx * t, c.y + c.vy * t - 20 * t * t, c.z + c.vz * t) * CFrame.Angles(c.spin * t, c.spin * 0.7 * t, 0)
		end
	end
	flushPark()
	return n
end

local lastCentre, leadVel = nil, Vector3.zero
local function step(dt)
	local t0 = os.clock()
	frame += 1
	local now = t0
	local here = centre()
	-- where you will be shortly: chunks are ranked from there, so a rider's
	-- grass ahead is drawn before the grass at their sides
	if lastCentre and dt > 0 then
		local v = (here - lastCentre) / dt
		local flat = Vector3.new(v.X, 0, v.Z)
		if flat.Magnitude <= CFG.PlanLeadMax then
			leadVel = leadVel:Lerp(flat, math.min(1, dt * 8))
		else
			leadVel = Vector3.zero -- a teleport or respawn
		end
	end
	lastCentre, Cover.here = here, here
	local F = CFG.Fast
	fastShare = math.clamp((leadVel.Magnitude - F.From) / (F.Full - F.From), 0, 1)
	local lead = here + leadVel * CFG.PlanLead * (1 + (F.LeadMul - 1) * fastShare)
	local size = CFG.ChunkSize
	local ws, wx, wz = windVector()

	-- 1. chunks: while some are still growing every frame, otherwise only when
	-- you cross a chunk edge or the interval is up
	local ccx, ccz = math.floor(here.X / size), math.floor(here.Z / size)
	local crossed = ccx ~= planCx or ccz ~= planCz or now >= planAt
	if planPending or crossed then
		if crossed then planCx, planCz, planAt = ccx, ccz, now + CFG.PlanInterval end
		planPending = plan(here, now, ws, wx, wz, crossed, lead)
		planTimes += os.clock() - t0
	end
	if Cover.on then
		local tCarpet = os.clock()
		local ms = CFG.CarpetBudgetMs
		if Cover.meadow then
			local _, waiting = Carpet.stats()
			ms = CFG.RingsBudgetMs * (waiting > CFG.RingsBusy and 2 or 1)
		end
		Carpet.step(here, lead, now, ms * (1 + (F.CarpetMul - 1) * fastShare))
		Cover.ms += os.clock() - tCarpet
	end
	if Cover.meadow then
		Cover.Touch.step(now)
		Cover.trimSpares(now)
	end
	if rescanAt and now >= rescanAt then
		rescanAt = now + CFG.RescanInterval
		scanCharacters()
	end

	-- 2. animate
	gatherPushers(here, Q.Anim2 + 8)
	local overshoot = -CFG.SpringOvershoot
	local springW = CFG.SpringHz * 2 * math.pi
	local springK, springC = springW * springW, 2 * CFG.SpringDamping * springW
	local whipK = CFG.CurveWhip
	local flatFade, flatHold = 1 / CFG.Trample.Fade, CFG.Trample.Hold
	local t = now
	-- per unit of wind strength; each chunk scales these by its own wind
	local sway = CFG.WindSway * RAD
	local gustA = CFG.GustStrength * RAD
	-- a fixed ripple speed: scaling it by the wind made every blade's phase jump
	-- whenever the wind changed, which read as random twitching
	local speed = CFG.WindSpeed
	local size16 = 1 / CFG.ChunkSize
	local drift = t * CFG.GustSpeed
	local gs = CFG.GustScale
	local wave = CFG.WindWave
	local cross = CFG.CrossWave
	local main = 0.45 * (1 - cross)
	local crossA = 0.45 * cross
	local pushMax = CFG.PushAngle * RAD
	local inK = 1 - exp(-CFG.PushIn * dt)
	local behindRate = CFG.BehindRate
	local cam = workspace.CurrentCamera
	local look = cam and cam.CFrame.LookVector or Vector3.zAxis
	local camPos = cam and cam.CFrame.Position or here
	-- the view as a wedge on the ground: chunks outside it are not seen, so they
	-- only tick over. Looking steeply up or down the wedge means little, so
	-- everything counts as seen then.
	local lookLen = sqrt(look.X * look.X + look.Z * look.Z)
	local lookX, lookZ = 0, 0
	local viewCos = -2
	if cam and lookLen > 0.5 then
		lookX, lookZ = look.X / lookLen, look.Z / lookLen
		local vp = cam.ViewportSize
		local halfH = math.atan(math.tan(math.rad(cam.FieldOfView) / 2) * (vp.X / math.max(vp.Y, 1)))
		viewCos = math.cos(math.min(halfH + CFG.ViewMargin * RAD, math.pi))
	end
	local nearRange = Q.Anim * CFG.NearShare
	-- at a gallop the mid and far sway slows down: that time goes to growing the grass ahead
	local slow = 1 + (CFG.Fast.AnimSlow - 1) * fastShare
	local farRate = math.floor(CFG.FarRate * slow + 0.5)
	local midRate = math.floor(CFG.MidRate * slow + 0.5)
	local still = CFG.StillAngle
	local n = 0
	local blades = 0
	for _, ch in pairs(chunks) do
		local data = ch.data
		local count = ch.n
		blades += count
		if count > 0 then
			local dx, dz = data.x - here.X, data.z - here.Z
			local d = sqrt(dx * dx + dz * dz)
			-- how often this chunk moves: every frame around you, less often further out
			local rate = d < nearRange and 1 or (d < Q.Anim and midRate or (d < Q.Anim2 and farRate or 0))
			if rate ~= 0 and rate < behindRate then
				-- a chunk outside the view is not seen: keep its springs and wind
				-- moving, but only now and then. Chunks right at the camera always count as seen.
				local vx, vz = data.x - camPos.X, data.z - camPos.Z
				local vd = sqrt(vx * vx + vz * vz)
				if vd > size * 1.5 and vx * lookX + vz * lookZ < viewCos * vd then rate = behindRate end
			end
			if rate == 0 then
				-- far chunks: no ripple, but they still lean with the wind that is
				-- over them, a few chunks per frame, so you see a gust coming
				ch.skip += 1
				if not ch.settled or ch.skip >= CFG.FarFrames then
					ch.skip = 0
					local wa, wb = chunkWind(data, ws, wx, wz)
					local lean = restLean((wa + wb) / 2)
					local lx, lz = wx * lean, wz * lean
					-- steady wind: the chunk already stands like this, nothing to move
					local ox, oz = ch.leanX, ch.leanZ
					if not ch.settled or not ox or math.abs(lx - ox) + math.abs(lz - oz) > still then
						ch.leanX, ch.leanZ = lx, lz
						for i = 1, count do
							local b = data[i]
							b.push, b.pushV, b.flat = 0, 0, 0
							b.ax = nil
							n = pose(b, lx, lz, 0, movedParts, movedCFrames, n)
						end
					end
					ch.settled = true
				end
			else
				ch.skip += 1
				if ch.skip >= rate then
					ch.skip = 0
					ch.settled = false
					local cdt = math.min(dt * rate, 0.1) -- a hitch must not kick the springs
					local inC = rate == 1 and inK or (1 - exp(-CFG.PushIn * cdt))
					local wa, wb = chunkWind(data, ws, wx, wz)
					local alongMid = data.x * wx + data.z * wz
					-- pushers near this chunk only
					local nearN = 0
					local half = size * 0.75
					local cxm, czm = data.x, data.z
					for _, ps in ipairs(pushers) do
						if math.abs(ps.x - cxm) < half + ps.r and math.abs(ps.z - czm) < half + ps.r then
							nearN += 1
							nearBuf[nearN] = ps
						end
					end
					for i = 1, count do
						local b = data[i]
						local bp = b.pos
						-- wind: steady lean + travelling sway + a faster cross ripple + rolling gusts
						local along = bp.X * wx + bp.Z * wz
						local across = bp.Z * wx - bp.X * wz
						-- minus: the ripple runs downwind (it used to run into the wind)
						local s = 0.55 + main * sin(t * speed + b.phase * 0.35 - along * wave)
							+ crossA * sin(t * speed * 1.73 + b.phase - (along * 0.6 + across) * wave * 1.9)
						local g = noise(bp.X * gs - drift * wx * gs, bp.Z * gs - drift * wz * gs, 0.5)
						-- this blade's wind: between the chunk's upwind and downwind edges
						local fr = (along - alongMid) * size16 + 0.5
						local wl = wa + (wb - wa) * (fr < 0 and 0 or (fr > 1 and 1 or fr))
						local lean = (sway * s + gustA * max(0, g * 1.6)) * wl
						-- flutter: a small fast wobble across the wind
						local flutter = sin(t * 6.3 + b.phase) * CFG.Flutter * wl
						local ax = wx * lean - wz * flutter
						local az = wz * lean + wx * flutter
						-- feet and impulse rings
						local target, tx, tz = 0, 0, 0
						for j = 1, nearN do
							local ps = nearBuf[j]
							local ox, oz = bp.X - ps.x, bp.Z - ps.z
							local dd = ox * ox + oz * oz
							if dd < ps.r * ps.r and math.abs(bp.Y - ps.y) < CFG.FarPushRange then
								local dist = sqrt(dd)
								local f
								local sw = ps.sweep
								if sw then
									-- along and across the sweep line, from its origin
									local rx, rz = bp.X - sw.x, bp.Z - sw.z
									local al = rx * sw.dx + rz * sw.dz
									local ac = (rz * sw.dx - rx * sw.dz) / sw.half
									f = (al >= 0 and al <= ps.reach and ac > -1 and ac < 1) and ps.f * (1 - ac * ac) or 0
									if f > target then
										target, tx, tz = f, sw.dx, sw.dz
									end
									f = 0
								elseif ps.ring then
									local off = math.abs(dist - ps.ring) / ps.band
									f = off < 1 and ps.f * (1 - off * off) or 0
								else
									local q = dist / ps.r
									f = 1 - q * q -- soft falloff: the outer ring still leans
								end
								if f > target then
									target = f
									if dist > 1e-3 then
										tx, tz = ox / dist, oz / dist
									else
										tx, tz = wx, wz
									end
									if not ps.ring and ps.bias > 0 then
										-- a mover lays the grass along its path, not only aside
										local bx, bz = tx + (ps.vx - tx) * ps.bias, tz + (ps.vz - tz) * ps.bias
										local bl = sqrt(bx * bx + bz * bz)
										if bl > 1e-3 then tx, tz = bx / bl, bz / bl end
									end
									local tr = ps.tramp
									if tr and tr > 0 and f * tr > b.flat then b.flat = f * tr end
								end
							end
						end
						-- trampled grass stays down for a while, lying the way it was pushed
						local flat = b.flat
						local lying = false
						if flat > 0 then
							flat -= cdt * flatFade
							b.flat = flat > 0 and flat or 0
							if flat * flatHold > target then
								target, lying = flat * flatHold, true
							end
						end
						local push = b.push
						local whip = 0
						if target > push then
							push += (target - push) * inC
							b.pushV = 0
							if not lying then
								-- turn towards the new direction instead of snapping to it
								b.pushX += (tx - b.pushX) * inC
								b.pushZ += (tz - b.pushZ) * inC
							end
						elseif push ~= 0 or b.pushV ~= 0 then
							-- released: a damped spring, so the blade swings past upright and settles
							local pv = b.pushV + (-springK * (push - target) - springC * b.pushV) * cdt
							push += pv * cdt
							if push < overshoot then push, pv = overshoot, 0 end
							if target == 0 and push > -0.004 and push < 0.004 and pv > -0.02 and pv < 0.02 then
								push, pv = 0, 0
							end
							b.pushV = pv
							whip = -pv * whipK -- the tip trails the stem on the way back
						end
						b.push = push
						if push ~= 0 then
							local pa = push * pushMax
							-- a folded blade barely feels the wind
							local keep = 1 - math.min(math.abs(push), 1) * 0.85
							ax = ax * keep + b.pushX * pa
							az = az * keep + b.pushZ * pa
						end
						-- a blade that would land where it already stands is left alone
						local pax = b.ax
						if whip ~= 0 or not pax or math.abs(ax - pax) + math.abs(az - b.az) > still then
							b.ax, b.az = ax, az
							n = pose(b, ax, az, whip, movedParts, movedCFrames, n)
						end
					end
				end
			end
		end
	end
	n = housekeeping(now, n)
	local tMove = os.clock()
	movedCount += n
	if n > 0 then
		-- trim leftovers from a bigger frame
		for i = n + 1, #movedParts do
			movedParts[i] = nil
			movedCFrames[i] = nil
		end
		workspace:BulkMoveTo(movedParts, movedCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	moveTimes += os.clock() - tMove
	followMotes(here)
	if Cover.meadow then Cover.Look.repaint(120) end
	stepTimes += os.clock() - t0
	stepCount += 1
	if stepCount >= 120 then
		local count = 0
		for _ in pairs(chunks) do count += 1 end
		lastStats = { blades = blades, chunks = count, ms = stepTimes / stepCount * 1000, parts = n }
		folder:SetAttribute("Blades", blades)
		folder:SetAttribute("StepMs", math.floor(lastStats.ms * 100) / 100)
		folder:SetAttribute("PlanMs", math.floor(planTimes / stepCount * 1e5) / 100)
		folder:SetAttribute("MoveMs", math.floor(moveTimes / stepCount * 1e5) / 100)
		folder:SetAttribute("MovedPerFrame", math.floor(movedCount / stepCount))
		folder:SetAttribute("ShowMs", math.floor(showTimes / stepCount * 1e5) / 100)
		folder:SetAttribute("HideMs", math.floor(hideTimes / stepCount * 1e5) / 100)
		folder:SetAttribute("GrowMs", math.floor(growTimes / stepCount * 1e5) / 100)
		folder:SetAttribute("ShowsPerFrame", math.floor(showCount / stepCount * 100) / 100)
		if Cover.on then
			local patches, waiting = Carpet.stats()
			lastStats.patches = patches
			folder:SetAttribute("CarpetMs", math.floor(Cover.ms / stepCount * 1e5) / 100)
			folder:SetAttribute("CarpetPatches", patches)
			folder:SetAttribute("CarpetWaiting", waiting)
		end
		Cover.ms = 0
		planTimes, moveTimes, movedCount = 0, 0, 0
		showTimes, showCount, hideTimes, growTimes = 0, 0, 0, 0
		-- live tuning while measuring: a number attribute TuneX on the folder sets
		-- CFG.X, TuneQ_X sets the current quality's X (Studio only)
		if RunService:IsStudio() then
			local lean = folder:GetAttribute("Lean")
			if lean ~= nil then Grass.lean(lean) end
			for name, value in pairs(folder:GetAttributes()) do
				if type(value) == "number" then
					local q = string.match(name, "^TuneQ_(.+)$")
					local c = not q and string.match(name, "^Tune(.+)$")
					if q and type(Q[q]) == "number" then
						Q[q] = value
					elseif c and type(CFG[c]) == "number" then
						CFG[c] = value
					end
				end
			end
		end
		tuneMotes(blades, ws, wx, wz)
		if Cover.meadow then Cover.Look.setNight(nightShare()) end
		stepTimes, stepCount = 0, 0
	end
end

---------------------------------------------------------------------------
-- Public
---------------------------------------------------------------------------
local function autoQuality()
	-- the game's own Graphics setting (QualityService mirrors it here) comes first
	local plr = Players.LocalPlayer
	local own = plr and plr:GetAttribute("Quality")
	if typeof(own) == "number" and LEVEL_NAMES[own] then return LEVEL_NAMES[own] end
	local ok, saved = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	if not ok or saved == 0 then return "Medium" end -- 0 = Automatic
	if saved <= 3 then return "Low" end
	if saved <= 7 then return "Medium" end
	return "High"
end

function Grass.setQuality(name)
	local q = QUALITY[name]
	if not q or q == Q then return end
	Q = q
	level = LEVEL_OF[name] or level
	if started then clearAll() end
	Cover.refresh()
	planAt = 0
	if folder then folder:SetAttribute("Quality", name) end
end

-- One ring of bent grass travelling outward from `position` to `radius` studs
-- over `seconds`. strength 0..1 is how far the blades fold at the start.
-- Client only and purely cosmetic: call it from effect code on each client.
function Grass.impulse(position, radius, strength, seconds)
	if not started or typeof(position) ~= "Vector3" then return end
	radius = math.clamp(tonumber(radius) or 8, 1, 40)
	if #impulses >= CFG.MaxImpulses then table.remove(impulses, 1) end
	table.insert(impulses, {
		x = position.X, y = position.Y, z = position.Z, r = radius,
		t0 = os.clock(), dur = math.clamp(tonumber(seconds) or 0.6, 0.1, 3),
		f = math.clamp(tonumber(strength) or 1, 0, 1),
	})
end

-- Re-reads ReplicatedStorage.GrassSprigs and regrows the grass (after the
-- sprig meshes are installed or changed while the game runs).
function Grass.reloadSprigs()
	if started then clearAll() end
	loadSprigs()
	Cover.refresh()
	planAt = 0
end

-- Lays the grass along a line: from `origin`, `length` studs along
-- `direction`, `width` studs wide. For the wind of a swing or a dash.
function Grass.sweep(origin, direction, length, width, strength, seconds)
	if not started or typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then return end
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 1e-3 then return end
	flat = flat.Unit
	if #sweeps >= CFG.MaxSweeps then table.remove(sweeps, 1) end
	table.insert(sweeps, {
		x = origin.X, y = origin.Y, z = origin.Z, dx = flat.X, dz = flat.Z,
		len = math.clamp(tonumber(length) or 6, 1, 30), half = math.clamp(tonumber(width) or 3, 0.5, 12) / 2,
		t0 = os.clock(), dur = math.clamp(tonumber(seconds) or 0.5, 0.1, 3), f = math.clamp(tonumber(strength) or 1, 0, 1),
	})
end

-- Calls fn(blade, chunk) for every shown blade within `radius` of `position`.
local function eachBladeNear(position, radius, fn)
	local reach = radius + CFG.ChunkSize * 0.75
	for _, ch in pairs(chunks) do
		local data = ch.data
		if math.abs(data.x - position.X) < reach and math.abs(data.z - position.Z) < reach then
			for i = 1, ch.n do
				local b = data[i]
				local ox, oz = b.pos.X - position.X, b.pos.Z - position.Z
				if ox * ox + oz * oz < radius * radius and math.abs(b.pos.Y - position.Y) < CFG.FarPushRange then
					fn(b, ch)
				end
			end
		end
	end
end
Cover.eachBlade = eachBladeNear

-- One clipping flies off a blade. False when enough are in the air.
function Cover.clip(b)
	if #clippings >= CFG.Cut.MaxClippings then return false end
	local part = table.remove(clipPool) or template:Clone()
	part.Size = Vector3.new(CFG.Thickness, 0.35, 0.16)
	part.Color = if Cover.meadow then Cover.Look.bright(b.color) else b.color
	part.Parent = folder
	local a = b.phase
	table.insert(clippings, {
		part = part, x = b.pos.X, y = b.pos.Y + b.hShown * CFG.Cut.To, z = b.pos.Z,
		vx = math.cos(a) * 4, vy = 9 + 5 * math.abs(math.sin(a * 3)), vz = math.sin(a) * 4,
		t0 = os.clock(), spin = 9 + 6 * math.sin(a * 5),
	})
	return true
end

-- What GrassTouch needs from here. A blade shows its touch at once, whatever its chunk's turn to move is.
Cover.shownParts, Cover.shownCFrames = {}, {}
function Cover.startTouch()
	Cover.Touch.start({
		each = eachBladeNear, rings = Cover.Rings, clip = Cover.clip,
		impulse = Grass.impulse, bloom = Grass.bloom, sweep = Grass.sweep,
		blade = function(b)
			local ch = b.ch
			if not ch or not b.part then return end
			local l = LOD[ch.lod]
			setColor(b.part, bandColor(b, l))
			local ax, az = b.ax or ch.leanX or 0, b.az or ch.leanZ or 0
			applyHeight(b, Cover.heightNow(b, os.clock()))
			if b.flower and not b.fpart and not b.tH and not l.noFlowers then
				dressFlower(b)
				if b.fpart then b.fpart.Parent = folder end
			end
			pose(b, ax, az, 0, Cover.shownParts, Cover.shownCFrames, #Cover.shownParts)
			b.ax, b.az = ax, az
		end,
		dropFlower = function(b)
			if not b.fpart then return end
			giveFlower(b.fpart)
			b.fpart, b.bloom = nil, nil
		end,
		flush = function()
			flushPark()
			if #Cover.shownParts > 0 then
				workspace:BulkMoveTo(Cover.shownParts, Cover.shownCFrames, Enum.BulkMoveMode.FireCFrameChanged)
				table.clear(Cover.shownParts)
				table.clear(Cover.shownCFrames)
			end
			Cover.Rings.flush()
		end,
	})
end

-- Studio only, for measuring: High with the thinner far grass, or back. Also the attribute Lean on workspace.ClientGrass.
function Grass.lean(on)
	local ranges = if on then Cover.LEAN else Cover.MEADOW.High
	if QUALITY.High.Meadow == ranges then return end
	QUALITY.High.Meadow = ranges
	if started then clearAll() end
	Cover.refresh()
	planAt = 0
end

-- True while the meadow is the grass (GrassReactions swings more softly then).
function Grass.meadow()
	return Cover.meadow
end

-- Crops the grass within `radius` of `position` to stubble. It grows back by
-- itself (CFG.Cut). A few clippings fly, by quality level.
function Grass.cut(position, radius)
	if not started or typeof(position) ~= "Vector3" then return end
	radius = math.clamp(tonumber(radius) or 3, 0.5, 12)
	local now = os.clock()
	local C = CFG.Cut
	local bits = C.Clippings[level] or 0
	if Cover.meadow then
		Cover.Touch.mow(position, radius)
		return
	end
	if Cover.on then Carpet.dip(position.X, position.Z, radius, C.Delay + C.Regrow * 0.4) end
	eachBladeNear(position, radius, function(b, ch)
		if b.cutAt and now - b.cutAt < C.Delay then return end -- already stubble
		local fresh = b.cutAt == nil
		b.cutAt = now
		applyHeight(b, b.hShown * C.To * clearFactor(b))
		ch.settled = false
		if fresh then table.insert(cutList, { b = b, ch = ch }) end
		if bits > 0 and Cover.clip(b) then bits -= 1 end
	end)
end

-- Opens extra flower heads on the grass within `radius` for `seconds`.
function Grass.bloom(position, radius, seconds)
	if not started or typeof(position) ~= "Vector3" then return end
	radius = math.clamp(tonumber(radius) or 6, 1, 20)
	local left = CFG.Bloom.Max[level] or 0
	if left <= 0 then return end
	local now = os.clock()
	local untilT = now + math.clamp(tonumber(seconds) or 8, 1, 60)
	local colors = CFG.FlowerColors
	eachBladeNear(position, radius, function(b)
		-- every third blade, so the flowers spread over the ring instead of filling one side
		if left <= 0 or b.fpart or not b.part or (b.phase * 977) % 3 > 1 then return end
		left -= 1
		local f, size, seat, color = takeFlower(Theme.worldTone(colors[1 + math.floor(b.phase * 131) % #colors]), b.phase)
		setSize(f, size * 0.05)
		setColor(f, color, true)
		f.CFrame = CFrame.new(b.pos + Vector3.new(0, b.hShown, 0))
		f.Parent = folder
		b.fpart, b.bloom, b.seat, b.fsize = f, true, seat, size
		b.ax = nil -- pose the new flower head on the next step
		table.insert(bloomList, { b = b, t0 = now, untilT = untilT })
	end)
end

-- Keeps the grass short and sparse within `radius` (1..6 studs) of `position` until Grass.unclear(id):
-- shorter and thinner towards the centre with a soft rim. Returns an id. Used by AlchemyClient so a
-- flower is not hidden in tall grass. Works before Grass.start too (blades grown later read it).
function Grass.clear(position, radius)
	if typeof(position) ~= "Vector3" then return nil end
	radius = math.clamp(tonumber(radius) or 3, 1, 6)
	clearNext += 1
	local c = { id = clearNext, x = position.X, y = position.Y, z = position.Z, r = radius, cells = {} }
	for cx = math.floor((c.x - radius) / CLEAR_CELL), math.floor((c.x + radius) / CLEAR_CELL) do
		for cz = math.floor((c.z - radius) / CLEAR_CELL), math.floor((c.z + radius) / CLEAR_CELL) do
			local k = clearCellKey(cx, cz)
			local list = clearGrid[k]
			if not list then
				list = {}
				clearGrid[k] = list
			end
			table.insert(list, c)
			table.insert(c.cells, k)
		end
	end
	clearById[c.id] = c
	clearVersion += 1
	if Carpet then Carpet.clear(c.id, c.x, c.z, radius) end
	if started then
		local now = os.clock()
		-- wild flowers taken away here come back when their chunk is next dressed
		eachBladeNear(position, radius + CFG.FlowerQuiet, function(b, ch)
			if b.fpart and not b.bloom then
				giveFlower(b.fpart)
				b.fpart = nil
			end
			applyHeight(b, Cover.heightNow(b, now))
			ch.settled = false
		end)
	end
	return c.id
end

function Grass.unclear(id)
	local c = id and clearById[id]
	if not c then return end
	clearById[id] = nil
	for _, k in ipairs(c.cells) do
		local list = clearGrid[k]
		if list then
			local i = table.find(list, c)
			if i then table.remove(list, i) end
			if #list == 0 then clearGrid[k] = nil end
		end
	end
	clearVersion += 1
	if Carpet then Carpet.unclear(id) end
	if started then
		local now = os.clock()
		eachBladeNear(Vector3.new(c.x, c.y, c.z), c.r + 0.5, function(b, ch)
			applyHeight(b, Cover.heightNow(b, now))
			ch.settled = false
		end)
	end
end

-- Debug: would grass grow at (x, z)? topY is where the downward ray starts (in play: the player's
-- height + 120); by default just above the highest solid surface there, so a roof is judged as a
-- roof. Returns grows, reason ("grow" or why it is bare), the part hit and the ground position.
-- Works in Edit mode too (nothing streams out there), for whole-map audits.
function Grass.probe(x, z, topY)
	if not topY then
		local top = workspace:Raycast(Vector3.new(x, 3000, z), Vector3.new(0, -6000, 0), rayParams)
		if not top then return false, "nohit", nil, nil end
		topY = top.Position.Y + 5
	end
	local pos, _, _, _, why, inst = groundAt(x, z, topY)
	if pos then
		local hit = workspace:Raycast(Vector3.new(x, topY, z), Vector3.new(0, -600, 0), rayParams)
		return true, "grow", hit and hit.Instance, pos
	end
	return false, why, inst, nil
end

function Grass.stats()
	return lastStats
end

function Grass.config()
	return CFG, QUALITY
end

-- Bedrolls lie on the grass but rays pass through them, so the grass would grow through the blanket.
Cover.bedrolls = {}
function Cover.bedroll(d)
	if not (string.find(d.Name, "Bedroll", 1, true) and d:IsA("BasePart")) then return end
	local at = d.Position
	local k = math.round(at.X) .. " " .. math.round(at.Z) -- streaming brings the same one in again
	if Cover.bedrolls[k] then return end
	Cover.bedrolls[k] = true
	Grass.clear(at, d.Size.X * 0.3)
end

function Grass.start()
	if started then return end
	started = true
	folder = workspace:FindFirstChild("ClientGrass") or Instance.new("Folder")
	folder.Name = "ClientGrass"
	folder.Parent = workspace
	rayParams.FilterDescendantsInstances = { folder }
	local deps = { groundAt = groundAt, lookAt = Cover.look, edgeDistance = edgeDistance, folder = folder }
	if Cover.carpet then Cover.carpet.setup(deps) end
	if Cover.Rings then Cover.Rings.setup(deps) end
	loadSprigs()
	if Cover.Touch then Cover.startTouch() end -- it finds nothing to do while the meadow is not the grass
	Cover.readLook()
	table.insert(connections, Lighting:GetAttributeChangedSignal("MistAwe"):Connect(Cover.readLook))
	Grass.setQuality(autoQuality())
	Cover.refresh() -- setQuality does nothing when the level is already right
	folder:SetAttribute("Quality", autoQuality())
	if Biomes then Biomes.start() end

	-- characters never count as ground
	local function refreshFilter()
		local list = { folder }
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr.Character then table.insert(list, plr.Character) end
		end
		rayParams.FilterDescendantsInstances = list
	end
	refreshFilter()
	-- characters and other pushers are tracked by events; step() re-scans
	-- shortly after anything changes and on a slow safety interval
	local function soon()
		rescanAt = math.min(rescanAt or math.huge, os.clock() + 0.5)
	end
	local function watch(plr)
		table.insert(connections, plr.CharacterAdded:Connect(function()
			refreshFilter()
			soon()
		end))
		table.insert(connections, plr.CharacterRemoving:Connect(function()
			task.defer(refreshFilter)
			soon()
		end))
	end
	for _, plr in ipairs(Players:GetPlayers()) do watch(plr) end
	table.insert(connections, Players.PlayerAdded:Connect(watch))
	table.insert(connections, workspace.ChildAdded:Connect(soon))
	table.insert(connections, workspace.ChildRemoved:Connect(soon))
	table.insert(connections, CollectionService:GetInstanceAddedSignal("GrassPusher"):Connect(soon))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal("GrassPusher"):Connect(soon))
	rescanAt = os.clock()
	task.spawn(function()
		local map = workspace:WaitForChild("ElysiumMap", 30)
		if map and started then
			table.insert(connections, map.DescendantAdded:Connect(Cover.arrived))
			table.insert(connections, map.DescendantAdded:Connect(Cover.bedroll))
			for _, d in map:GetDescendants() do Cover.bedroll(d) end
		end
	end)

	pcall(function()
		local settingsObj = UserSettings():GetService("UserGameSettings")
		table.insert(connections, settingsObj:GetPropertyChangedSignal("SavedQualityLevel"):Connect(function()
			Grass.setQuality(autoQuality())
		end))
	end)
	local plr = Players.LocalPlayer
	if plr then
		table.insert(connections, plr:GetAttributeChangedSignal("Quality"):Connect(function()
			Grass.setQuality(autoQuality())
		end))
	end

	RunService:BindToRenderStep("ElysiumGrass", Enum.RenderPriority.Camera.Value + 1, step)
end

function Grass.stop()
	if not started then return end
	started = false
	RunService:UnbindFromRenderStep("ElysiumGrass")
	for _, c in ipairs(connections) do c:Disconnect() end
	table.clear(connections)
	rescanAt = nil
	table.clear(impulses)
	table.clear(sweeps)
	table.clear(cutList)
	table.clear(bloomList)
	for _, c in ipairs(clippings) do c.part:Destroy() end
	table.clear(clippings)
	if moteEmitter then moteEmitter.Rate = 0 end
	if Cover.Touch then Cover.Touch.stop() end
	clearAll()
	if Biomes then Biomes.stop() end
end

return Grass
]=====]
NEW.GrassReactions = [=====[
--!strict
-- GrassReactions: makes the grass answer to fights (client). Swings sweep it, heavy bladed swings crop it, dashes part it.
-- Dependencies: GrassSystem (sweep, cut), WeaponData (weapon class), ReplicatedStorage.CombatRemote (the server's Swing and Dash events).
-- Public API: GrassReactions.start(), GrassReactions.stop(), GrassReactions.config

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Grass = require(ReplicatedStorage:WaitForChild("GrassSystem")) :: any
local WeaponData = require(ReplicatedStorage:WaitForChild("WeaponData")) :: any

local touchModule = ReplicatedStorage:FindFirstChild("WorldTouch")
local WorldTouch = (touchModule and require(touchModule :: any)) :: any -- there whenever the meadow is

local CFG = {
	Remote = "CombatRemote",
	Range = 110, -- studs from the camera beyond which fights do not touch the grass
	FeetBelow = 3, -- studs from the root part down to the ground
	Swing = {
		Light = { Length = 7, Width = 6, Strength = 0.6, Time = 0.45 },
		Heavy = { Length = 10, Width = 8, Strength = 0.95, Time = 0.7 },
	},
	-- reach of the sweep by weapon class (1 where a class is not listed)
	Reach = { dagger = 0.7, fists = 0.6, greatsword = 1.3, greataxe = 1.3, spear = 1.4, staff = 1.3 },
	-- classes whose heavy swing crops the grass
	Cuts = { sword = true, greatsword = true, axe = true, greataxe = true, dual = true },
	Cut = { Ahead = 4.5, Radius = 3.2 },
	-- in the meadow (Grass.meadow()) an ordinary swing only bends the grass and nicks a few blades: the owner wants it
	-- subtle. Power moves send their own WorldTouch.
	Meadow = {
		Light = { Length = 7, Width = 6, Strength = 0.35 },
		Heavy = { Length = 10, Width = 8, Strength = 0.6 },
		Blunt = 0.35, -- bend only, for weapons without an edge
		Dash = 0.55,
	},
	Dash = { Length = 12, Width = 4, Strength = 0.8, Time = 0.5 },
	MaxPending = 16, -- swings waiting for their wind-up at one time
}

local Reactions = { config = CFG }

local connection: RBXScriptConnection? = nil
local pending = 0
local generation = 0

local function rootOf(character: any): BasePart?
	if typeof(character) ~= "Instance" then return nil end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return nil end
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - root.Position).Magnitude > CFG.Range then return nil end
	return root
end

local function weaponClass(weaponId: any): string
	local weapon = type(weaponId) == "string" and (WeaponData[weaponId] or (WeaponData.Weapons and WeaponData.Weapons[weaponId])) or nil
	return type(weapon) == "table" and type(weapon.Class) == "string" and weapon.Class or ""
end

local function swing(character: any, weaponId: any, kind: any)
	local root = rootOf(character)
	if not root then return end
	local heavy = kind == "Heavy"
	local look = heavy and CFG.Swing.Heavy or CFG.Swing.Light
	local class = weaponClass(weaponId)
	local reach = CFG.Reach[class] or 1
	local feet = root.Position - Vector3.new(0, CFG.FeetBelow, 0)
	local forward = root.CFrame.LookVector
	if Grass.meadow and Grass.meadow() then
		local soft = heavy and CFG.Meadow.Heavy or CFG.Meadow.Light
		if CFG.Cuts[class] or class == "dagger" then
			WorldTouch.send("Cut", feet, { Size = soft.Width / 2, Strength = soft.Strength, Direction = forward, Length = soft.Length * reach })
		else
			Grass.sweep(feet, forward, soft.Length * reach, soft.Width, if heavy then soft.Strength else CFG.Meadow.Blunt, 0.5)
		end
		return
	end
	Grass.sweep(feet, forward, look.Length * reach, look.Width, look.Strength, look.Time)
	if heavy and CFG.Cuts[class] then
		Grass.cut(feet + Vector3.new(forward.X, 0, forward.Z) * CFG.Cut.Ahead * reach, CFG.Cut.Radius * reach)
	end
end

local function onCombat(what: any, character: any, a: any, b: any, _c: any, d: any)
	if what == "Swing" then
		-- a = weapon id, b = "Light" | "Heavy", d = wind-up in seconds: the grass moves when the blade does
		if pending >= CFG.MaxPending then return end
		pending += 1
		local mine = generation
		task.delay(math.clamp(tonumber(d) or 0, 0, 2), function()
			pending -= 1
			if mine == generation then swing(character, a, b) end
		end)
	elseif what == "Dash" then
		-- b = direction of the dash
		local root = rootOf(character)
		if not root or typeof(b) ~= "Vector3" then return end
		local look = CFG.Dash
		Grass.sweep(root.Position - Vector3.new(0, CFG.FeetBelow, 0), b, look.Length, look.Width, if Grass.meadow and Grass.meadow() then CFG.Meadow.Dash else look.Strength, look.Time)
	end
end

function Reactions.start()
	if connection then return end
	generation += 1
	local mine = generation
	task.spawn(function()
		local remote = ReplicatedStorage:WaitForChild(CFG.Remote, 30)
		if mine ~= generation or connection or not remote or not remote:IsA("RemoteEvent") then return end
		connection = remote.OnClientEvent:Connect(onCombat)
	end)
end

function Reactions.stop()
	generation += 1 -- swings still waiting for their wind-up are dropped
	if connection then
		connection:Disconnect()
		connection = nil
	end
end

return Reactions
]=====]

local bak = SS:FindFirstChild("GrassBefore2b")
if not bak then
	bak = Instance.new("Folder")
	bak.Name = "GrassBefore2b"
	for n in NEW do
		local m = RS:FindFirstChild(n)
		if m then m:Clone().Parent = bak end
	end
	bak.Parent = SS
end
-- 3. models and scripts
local old = RS:FindFirstChild("GrassMeadowParts")
if old then old:Destroy() end
folder.Parent = RS
local said = {}
for n, text in NEW do
	local m = RS:FindFirstChild(n)
	if not m then
		m = Instance.new("ModuleScript")
		m.Name = n
		m.Parent = RS
	end
	m.Source = text
	table.insert(said, n .. " " .. #m.Source)
end
-- 4. with the mist look in the file: its repaint must leave the blades alone
local look = "no mist look in this file"
for _, d in game:GetService("StarterPlayer"):GetDescendants() do
	if d:IsA("LocalScript") and d.Name == "MistAweExtra" then
		local a, b = string.find(d.Source, 'workspace:FindFirstChild("ClientGrass"), ', 1, true)
		if a then
			local c = d:Clone()
			c.Name, c.Disabled = "MistAweExtra_before", true
			if not bak:FindFirstChild(c.Name) then c.Parent = bak end
			d.Source = string.sub(d.Source, 1, a - 1) .. string.sub(d.Source, b + 1)
			look = "mist look: blades taken out of its repaint"
		else
			look = "mist look: nothing to change"
		end
	end
end
table.sort(said)
return "step 2b in: " .. #folder:GetChildren() .. " models, " .. table.concat(said, ", ") .. "; " .. look
