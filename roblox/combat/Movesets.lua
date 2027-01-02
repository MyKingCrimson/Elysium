-- Elysium: Ringbearers — movesets (shared)
-- ModuleScript in ReplicatedStorage, named "Movesets". Its children are the
-- moveset data assets, one ModuleScript per weapon family; each returns a
-- moveset or a list of them.
--
-- A weapon has ONE fixed moveset (WeaponData.<weapon>.Moveset). Two weapons of
-- the same class can fight in completely different ways. Bare hands are the
-- exception: they have no item, so their moveset is the fist style the
-- character has learned and picked (see FightingStyles).
--
-- A moveset:
--   id, name, origin (what it is modelled on), desc, iconic (true: shares no clip)
--   Guard, Idle     stance poses (in a fight / relaxed)
--   Block           guard pose held while blocking
--   Parry           { deflect = pose, settle = pose }
--   Light           3 to 5 moves; the last is the flourish finisher
--   Heavy           one move; charge = { max = frames, bonus = share } makes it chargeable
--   Sprint, Air     sprint (and dash) attack, jump / falling attack
--   Skill           optional unique move
-- A move: id, kind, type ("slash" | "thrust" | "blunt" | "strike"), src (what
--   strikes: nil = weapon in the right hand, "L", "Butt", "Shield", "RFoot" ...),
--   f = { startup, active, recovery } in frames at 60 fps, wind / hit / follow
--   poses, pre / post extra keys, lunge / retreat (studs), spin (degrees),
--   zone ("head" | "high" | "mid" | "low"), dmg / poise multipliers,
--   pause = frames the wind-up pose is held before the blow, rest = frames the finished
--   pose stays before the way back to guard (both inside f),
--   knockback = { back, lift }, knockdown, armor (super armour in startup).
-- A blow of a weapon's own style (ReplicatedStorage.WeaponStyles, made from the approved films) has its finished motion with it instead of poses:
--   motion, gap (how near its step ends), fastest (the most it may be sped up, so that the raised blade stays long enough to be seen),
--   windows = { { from, to }, ... } the frames after the startup in which it wounds, when there are several.
--   For the picture of a kick only: plant = { at, ahead } (share of the recovery at which
--   the kicking foot stands again, studs in front of the guard), hop (studs off the ground).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("AnimConfig"))
local Clips = require(ReplicatedStorage:WaitForChild("Clips"))
local Kinematics = require(ReplicatedStorage:WaitForChild("Kinematics"))

local M = {}
M.Sets = {}
M.Order = {}

local SLOTS = { "Heavy", "Sprint", "Air", "Skill" }
local SLOT_KIND = { Heavy = "heavy", Sprint = "sprint", Air = "air", Skill = "skill" }

-- Each weapon's own way to fight replaces the light chain, the heavy and the critical its moveset came with. What a blow does (knockback,
-- charge, armour, cost) is taken over from the one in its place; when and how it moves comes from the film.
local KEPT = { "poise", "dmg", "knockback", "knockdown", "armor", "charge", "cost" }
-- The first light blow of a chain builds up faster than its film. Everything else (contact frames, sound, hit path, the server's clock) is read from `f`, so it moves along.
local function quicken(move)
	local O = CFG.Input.Opener
	local su = move.f[1]
	local new = math.floor(su * O.Share + 0.5)
	local less = su - new
	local from = su - O.Swing -- up to here the build-up is pressed together
	if less <= 0 or from - less < 4 or not move.motion then return move end
	local function at(f) return if f >= from then f - less else f * (from - less) / from end
	local quick, motion = table.clone(move), table.clone(move.motion)
	quick.f, quick.motion = { new, move.f[2], move.f[3] }, motion
	quick.pause = math.max(1, (move.pause or 0) - less)
	motion.knots = table.create(#move.motion.knots)
	for i, f in ipairs(move.motion.knots) do motion.knots[i] = at(f) end
	if motion.cut then motion.cut = at(motion.cut) end
	return quick
end

local function ownStyle(set)
	local folder = ReplicatedStorage:FindFirstChild("WeaponStyles")
	local module = CFG.OwnStyles.Enabled and folder and folder:FindFirstChild(set.id)
	if not module then return end
	local ok, style = pcall(require, module)
	if not ok then warn("[Movesets] WeaponStyles." .. set.id .. ": " .. tostring(style)) return end
	local function heir(move, old)
		for _, key in ipairs(KEPT) do
			if old and move[key] == nil then move[key] = old[key] end
		end
		if move.windows then move.dmg, move.poise = (move.dmg or 1) / #move.windows, (move.poise or 1) / #move.windows end -- several strikes share what one did
		return move
	end
	if style.light then -- (without it only the blows out of a run and out of a jump are its own)
		local was = set.Light
		set.Light, set.ownGuard = {}, style.guard
		for i, move in ipairs(style.light) do
			set.Light[i] = heir(i == 1 and quicken(move) or move, i == #style.light and was[#was] or was[math.min(i, #was - 1)])
		end
		set.Heavy, set.Skill = heir(style.heavy, set.Heavy), heir(style.skill, set.Skill)
	end
	if style.sprint then set.Sprint = heir(style.sprint, set.Sprint) end
	if style.air then set.Air = heir(style.air, set.Air) end
end

local function register(set)
	if type(set) ~= "table" or not set.id then return end
	ownStyle(set)
	if M.Sets[set.id] then warn("[Movesets] duplicate moveset id " .. set.id) end
	for i, move in ipairs(set.Light or {}) do
		move.kind = (i == #set.Light) and "finisher" or "light"
		move.slot, move.index, move.set = "Light", i, set.id
	end
	for _, slot in ipairs(SLOTS) do
		local move = set[slot]
		if move then
			move.kind = SLOT_KIND[slot]
			move.slot, move.index, move.set = slot, 1, set.id
		end
	end
	set.Chain = #(set.Light or {})
	M.Sets[set.id] = set
	table.insert(M.Order, set.id)
end

for _, child in ipairs(script:GetChildren()) do
	if child:IsA("ModuleScript") then
		local ok, res = pcall(require, child)
		if not ok then
			warn("[Movesets] " .. child.Name .. ": " .. tostring(res))
		elseif type(res) == "table" then
			if res.id then register(res) else
				for _, set in ipairs(res) do register(set) end
			end
		end
	end
end
table.sort(M.Order)

-- Poses from the approved key pose sheets ----------------------------------------
-- Each weapon move (right or left hand; body strikes, shield bumps and butt
-- strikes are left alone) takes the first unused sheet row of its kind: a thrust
-- for a thrust, a cut for a cut, the heavy row for the heavy. Frame data, reach,
-- zones and lunges stay the game's; only wind, hit and follow change. Moves with
-- their own extra keys (pre, post, spin) keep their old poses. M.SheetReport
-- lists what was matched.
M.SheetReport = {}
local function copyPose(p)
	local o = {}
	for k, v in pairs(p) do o[k] = { v[1], v[2], v[3] } end
	return o
end
local function applySheets(SHEETS)
	for _, id in ipairs(M.Order) do
		local set = M.Sets[id]
		local rows = SHEETS.Sheets[SHEETS.Sets[id] or ""]
		if rows then
			local used = {}
			local function take(move, heavy)
				local line = id .. "." .. tostring(move.id) .. ": "
				if move.motion or move.pre or move.post or move.spin or (move.src ~= nil and move.src ~= "L") or move.type == "strike" then
					table.insert(M.SheetReport, line .. "kept (own keys or a body strike)")
					return
				end
				local hand = move.src == "L" and "L" or "R"
				for i, row in ipairs(rows) do
					if not used[i] and row.heavy == heavy and row.hand == hand and row.thrust == (move.type == "thrust") then
						used[i] = true
						move.wind, move.hit, move.follow = copyPose(row.wind), copyPose(row.hit), copyPose(row.follow)
						move.exag, move.legacy, move.sheet = { 1, 1 }, nil, row.title
						table.insert(M.SheetReport, line .. row.title)
						return
					end
				end
				table.insert(M.SheetReport, line .. "kept (no matching row)")
			end
			for _, move in ipairs(set.Light or {}) do take(move, false) end
			if set.Heavy then take(set.Heavy, true) end
		end
	end
end
if CFG.Sheets and CFG.Sheets.Enabled then
	local module = ReplicatedStorage:FindFirstChild("SheetPoses")
	local ok, res = pcall(function() return module and require(module) end)
	if ok and type(res) == "table" then
		applySheets(res)
	elseif not ok then
		warn("[Movesets] SheetPoses: " .. tostring(res))
	end
end

-- The arms of the stances, moved clear of the body and with both hands on a two-handed
-- weapon (StancePoses, made by tools/animlab/stances.py from the poses above).
-- set.Authored keeps the old arms of the guard: the server's hit paths are baked from it.
do
	local module = ReplicatedStorage:FindFirstChild("StancePoses")
	local ok, res = pcall(function() return module and require(module) end)
	if not ok then warn("[Movesets] StancePoses: " .. tostring(res)) end
	for id, poses in pairs(ok and res or {}) do
		local set = M.Sets[id]
		if set then
			set.Authored = set.Guard
			local function over(pose, arms)
				if not (pose and arms) then return pose end
				pose = copyPose(pose)
				for key, v in pairs(arms) do pose[key] = v end
				return pose
			end
			for _, name in ipairs({ "Guard", "Idle", "Block" }) do set[name] = over(set[name], poses[name]) end
			if set.Parry then
				set.Parry = { deflect = over(set.Parry.deflect, poses.Deflect), settle = over(set.Parry.settle, poses.Settle) }
			end
		end
	end
end

function M.get(id)
	return M.Sets[id]
end

-- Stances stand on the ground: the hips sink as far as the bent knees ask and both
-- feet rest flat where the pose put them. set.Sink.<Stance> is that depth in studs,
-- set.Feet.<Stance> where the ankles stand (x, z in root space).
do
	local rig = Kinematics.stockRig(1)
	local floorY = -CFG.Keying.FloorDepth + Kinematics.Leg.Ankle
	local top = Vector3.new(0, 0.1, 0)
	local function ground(pose)
		local low = math.huge
		local spots = {}
		for _, s in ipairs({ "R", "L" }) do
			local p = Kinematics.part(rig, pose, s .. "A") * top
			spots[s] = p
			low = math.min(low, p.Y)
		end
		local sink = math.max(0, low - floorY)
		local out = copyPose(pose)
		local pelvis = Kinematics.part(rig, { R = pose.R, drop = sink }, "R")
		for s, p in pairs(spots) do
			local l = pelvis:PointToObjectSpace(Vector3.new(p.X, floorY, p.Z))
			local hx, hz, k, ax, az = Kinematics.legIK(s == "R" and 1 or -1, l.X, l.Y, l.Z, pelvis)
			out[s .. "H"], out[s .. "K"], out[s .. "A"] = { hx, 0, hz }, { k, 0, 0 }, { ax, 0, az }
		end
		return out, sink, { R = { spots.R.X, spots.R.Z }, L = { spots.L.X, spots.L.Z } }
	end
	for _, id in ipairs(M.Order) do
		local set = M.Sets[id]
		set.Sink, set.Feet = {}, {}
		for _, name in ipairs({ "Guard", "Idle", "Block" }) do
			if set[name] then set[name], set.Sink[name], set.Feet[name] = ground(set[name]) end
		end
		if set.ownGuard then -- the blows out of a run and a jump were made from the old guard: they keep it for their signature
			set.BankGuard = set.Guard
			set.Guard, set.Sink.Guard, set.Feet.Guard = ground(set.ownGuard)
		end
	end
end

-- Every move of a set, in order: lights, heavy, sprint, air, skill.
function M.moves(set)
	local out = {}
	for _, move in ipairs(set.Light or {}) do table.insert(out, move) end
	for _, slot in ipairs(SLOTS) do
		if set[slot] then table.insert(out, set[slot]) end
	end
	return out
end

-- The move for an input. slot: "Light" (index = chain step) | "Heavy" | "Sprint" | "Air" | "Skill".
function M.move(set, slot, index)
	if slot == "Light" then
		local list = set.Light
		return list[math.clamp(index or 1, 1, #list)]
	end
	return set[slot] or (slot == "Sprint" and set.Light[1]) or (slot == "Air" and set.Heavy) or nil
end

-- The finished motion of a move (ReplicatedStorage.ClipBank.<Moveset>), or nil when
-- there is none or the move has changed since it was made (M.Stale lists those).
M.Stale = {}
local banks = {}
function M.banked(wdef, set, move, suffix)
	if move.motion then return not suffix and Clips.fromBank(move.motion, move) or nil end
	local name = set.id .. (suffix or "")
	local bank = banks[name]
	if bank == nil then
		local folder = ReplicatedStorage:FindFirstChild("ClipBank")
		local module = CFG.Bank.Enabled and folder and folder:FindFirstChild(name)
		local ok, res = pcall(function() return module and require(module) end)
		bank = ok and res or false
		banks[name] = bank
	end
	local entry = bank and bank[move.id]
	if not entry then return nil end
	if entry.sig ~= Clips.signature(move, set.BankGuard or set.Guard, wdef) then
		M.Stale[name .. "." .. move.id] = true
		return nil
	end
	return Clips.fromBank(entry, move)
end

local clipCache = {}
-- How a fighter of this weapon level moves: 1 beginner, 2 adept, 3 master.
function M.grade(level)
	local g = 1
	for i, from in ipairs(CFG.Mastery.From) do if (level or 1) >= from then g = i end end
	return g
end

-- The baked clip of a move for a weapon (cached). wdef: WeaponData entry. grade (1 to 3)
-- changes only what is seen: frames, lunge and the server's hit path are the same for all.
function M.clip(weaponName, wdef, set, move, grade)
	local key = weaponName .. "/" .. move.id .. ((grade or 1) > 1 and "/" .. grade or "")
	local clip = clipCache[key]
	if not clip and (grade or 1) > 1 then
		local plain = M.clip(weaponName, wdef, set, move)
		-- an adept's bank holds only the moves that differ from a beginner's
		clip = plain.tracks and M.banked(wdef, set, move, CFG.Mastery.Bank[grade]) or plain
		clip.zone, clip.hit = move.zone, plain.hit
		clipCache[key] = clip
	end
	if not clip then
		clip = M.banked(wdef, set, move) or Clips.bake(move, set.BankGuard or set.Guard, wdef)
		clip.zone = move.zone
		clipCache[key] = clip
	end
	return clip
end

local parryCache = {}
-- The parry clip of a set: a sharp deflection in the first frames, then a
-- slow recovery (the punishable whiff).
function M.parryClip(set)
	local clip = parryCache[set.id]
	if clip then return clip end
	local P = CFG.Parry
	local p = set.Parry or {}
	local guard = set.Block or set.Guard or {}
	local deflect = p.deflect or guard
	local settle = p.settle or Clips.lerpPose(deflect, set.Guard or {}, 0.5)
	clip = Clips.make("Parry:" .. set.id, {
		{ f = 0, pose = set.Guard or {} },
		{ f = 3, pose = deflect, ease = "in" },
		{ f = P.Window + 1, pose = deflect, ease = "lin" },
		{ f = math.floor(P.ClipFrames * 0.6), pose = settle, ease = "out" },
		{ f = P.ClipFrames, pose = set.Guard or {}, ease = "inout" },
	}, { marks = { ParryStart = 1, ParryEnd = P.Window }, kind = "parry" })
	parryCache[set.id] = clip
	return clip
end

-- The moveset a weapon is fought with. Bare hands use the fist style the
-- character picked (styleId: its FightStyle attribute); every other weapon
-- has one fixed moveset.
function M.forWeapon(wdef, styleId)
	if not wdef then return nil end
	if wdef.Class == "fists" and styleId and M.Sets[styleId] and M.Sets[styleId].fists then
		return M.Sets[styleId]
	end
	return M.Sets[wdef.Moveset]
end

-- The numbers of one move on one weapon: damage, poise damage, resolve cost,
-- knockback. Animation timing comes from the move; these come from the weapon.
function M.attackOf(wdef, move)
	local heavy = move.kind == "heavy" or move.kind == "skill"
	local km = (wdef.KindMul or M.KindMul)[move.kind]
	local dmg = heavy and wdef.HeavyDamage or wdef.Damage
	local poise = heavy and wdef.HeavyPoise or wdef.Poise
	if move.kind == "finisher" then poise = wdef.FinisherPoise or poise * 1.6 end
	if km and move.kind ~= "finisher" then dmg, poise = dmg * km.dmg, poise * km.poise end
	if km and move.kind == "finisher" then dmg = dmg * km.dmg end
	local kb = move.knockback or (move.kind == "finisher" and { 40, 16 }) or nil
	return {
		Damage = dmg * (move.dmg or 1), Poise = poise * (move.poise or 1),
		Cost = move.cost or (move.kind == "skill" and 25) or (move.kind == "heavy" and (wdef.HeavyCost or 15)) or 0,
		Windup = move.f[1] / CFG.FPS, Recovery = move.f[3] / CFG.FPS, Active = move.f[2] / CFG.FPS,
		Knockback = kb and kb[1] or nil, Lift = kb and kb[2] or nil,
		Finisher = move.kind == "finisher" or nil, Stun = wdef.Stun or 0.6,
		HyperArmor = move.armor == true, Zone = move.zone, Kind = move.kind, Move = move.id,
		Anim = { move.id }, Range = (wdef.Reach or 3) + (move.lunge or 0) + 2.5, Cone = 0.35,
	}
end
M.KindMul = {
	finisher = { dmg = 1.5, poise = 1 }, sprint = { dmg = 1.3, poise = 1.3 }, air = { dmg = 1.4, poise = 1.4 }, skill = { dmg = 1.3, poise = 1.2 },
}

-- Adds the old WeaponData fields (Light / Heavy / Finisher tables in seconds,
-- Chain, ParryWindow) to a weapon entry, from its moveset. Older scripts
-- (inventory tooltips, limbs, skills, admin) read these.
function M.fill(def)
	local set = M.Sets[def.Moveset]
	if not set then
		warn("[Movesets] weapon " .. tostring(def.Id) .. " has no moveset " .. tostring(def.Moveset))
		return def
	end
	def.Chain = #set.Light
	def.ParryWindow = (CFG.Parry.Window + (def.ParryBonus or set.ParryBonus or 0)) / CFG.FPS
	local light = M.attackOf(def, set.Light[1])
	light.Anim = {}
	for _, move in ipairs(set.Light) do table.insert(light.Anim, move.id) end
	light.Finisher = nil
	def.Light = light
	local fin = M.attackOf(def, set.Light[#set.Light])
	def.Finisher = { Windup = fin.Windup, Recovery = fin.Recovery, Range = fin.Range, Poise = fin.Poise,
		Knockback = fin.Knockback or 40, Lift = fin.Lift or 16, Stun = fin.Stun }
	def.Heavy = M.attackOf(def, set.Heavy)
	return def
end

-- A move of a set by its id.
function M.moveById(set, id)
	for _, move in ipairs(set.Light) do
		if move.id == id then return move end
	end
	for _, slot in ipairs(SLOTS) do
		if set[slot] and set[slot].id == id then return set[slot] end
	end
	return nil
end

-- Height zone of a move id (LimbService uses it to pick the region hit).
local zoneIndex
function M.zoneOf(moveId)
	if not zoneIndex then
		zoneIndex = {}
		for _, set in pairs(M.Sets) do
			for _, move in ipairs(M.moves(set)) do zoneIndex[move.id] = move.zone end
		end
	end
	return zoneIndex[moveId]
end

-- Checks every move against the frame-data ranges of AnimConfig and the
-- rules of the brief. Returns a list of problems (empty = all good).
function M.validate()
	local problems = {}
	local seenMove, seenPose = {}, {}
	for _, id in ipairs(M.Order) do
		local set = M.Sets[id]
		local n = #(set.Light or {})
		if n < 3 or n > 5 then table.insert(problems, ("%s: light chain has %d hits (3 to 5)"):format(id, n)) end
		for _, need in ipairs({ "Guard", "Block", "Parry", "Heavy", "Sprint", "Air" }) do
			if not set[need] then table.insert(problems, ("%s: no %s"):format(id, need)) end
		end
		for _, move in ipairs(M.moves(set)) do
			local range = CFG.Frames[move.kind]
			local f = move.f
			if not (f and f[1] and f[2] and f[3]) then
				table.insert(problems, ("%s/%s: no frame data"):format(id, move.id))
			elseif move.motion then -- timed by HitboxData: what counts is that the raised blade is seen and that it begins to wound where the film says
				if Clips.windAt(move) + 4 > f[1] then table.insert(problems, ("%s/%s: no pause before the blow"):format(id, move.id)) end
			elseif range then
				local names = { "startup", "active", "recovery" }
				for i, nm in ipairs(names) do
					if f[i] < range[nm][1] or f[i] > range[nm][2] then
						table.insert(problems, ("%s/%s: %s %d outside %d-%d"):format(id, move.id, nm, f[i], range[nm][1], range[nm][2]))
					end
				end
			end
			if not (move.motion or move.wind and move.hit) then table.insert(problems, ("%s/%s: no wind-up or strike pose"):format(id, move.id)) end
			-- clips are per moveset; an iconic weapon may share nothing at all
			local other = seenMove[move.id]
			if other and other ~= id then
				table.insert(problems, ("%s/%s: move id also used by %s"):format(id, move.id, other))
			end
			seenMove[move.id] = id
			for _, pose in ipairs(move.motion and {} or { move.wind, move.hit }) do
				local o = seenPose[pose]
				if o and o.set ~= id and (set.iconic or o.iconic) then
					table.insert(problems, ("%s/%s: shares a pose with %s (iconic movesets must be unique)"):format(id, move.id, o.set))
				end
				seenPose[pose] = { set = id, iconic = set.iconic }
			end
		end
	end
	return problems
end

-- Frame data of every move, as rows: { set, name, slot, move, startup, active, recovery, total, lunge, type }.
function M.frameRows()
	local rows = {}
	for _, id in ipairs(M.Order) do
		local set = M.Sets[id]
		for _, move in ipairs(M.moves(set)) do
			local label = move.slot == "Light" and ((move.kind == "finisher" and "Finisher " or "Light ") .. move.index) or move.slot
			table.insert(rows, {
				set = id, name = set.name, slot = label, move = move.id, startup = move.f[1], active = move.f[2], recovery = move.f[3],
				total = move.f[1] + move.f[2] + move.f[3], lunge = move.lunge or 0, type = move.type or "slash",
				charge = move.charge and move.charge.max or nil,
			})
		end
	end
	return rows
end

return M
