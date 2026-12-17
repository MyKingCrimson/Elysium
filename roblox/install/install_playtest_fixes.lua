-- Elysium: PlaytestFix installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[PlaytestFixInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(PATCHES, { path = 'ReplicatedStorage.Locomotion', hunks = { { [=[
local TAU = math.pi * 2

]=], [=[
local TAU = math.pi * 2
local function wrapDeg(a) return (a + 180) % 360 - 180 end

]=] }, { [=[
end
-- DEX: roll. A full turn over the shoulder in the direction of travel, tucked tight.
DASH.roll = function(pose, t, f, s, w)
	local turn = smooth((t - 0.06) / 0.78) * 360
	local tuck = envelope(t, 0.18, 0.25)
	if math.abs(s) > math.abs(f) then
		add(pose, "R", 0, 0, (s > 0 and 1 or -1) * turn, 1)
	else
		add(pose, "R", (f >= 0 and -1 or 1) * turn, 0, 0, 1)
	end
	add(pose, "W", -38, 0, 0, tuck)
]=], [=[
end
-- DEX sideways: a low side-hop. The far leg drives, the near leg reaches out and
-- takes the landing, the hips lead and the chest stays square to the target, so
-- the head (stabilised below) keeps its aim. The upper body stays with the combat layer.
local function sidestep(pose, t, s, rArm, lArm)
	local sg = s > 0 and 1 or -1
	local lead, trail = s > 0 and "R" or "L", s > 0 and "L" or "R"
	local e = envelope(t, 0.12, 0.35)
	local push = envelope(t / 0.45, 0.35, 0.55)
	local reach = math.sin(math.clamp((t - 0.08) / 0.6, 0, 1) * math.pi)
	local settle = envelope((t - 0.5) / 0.5, 0.3, 0.6)
	add(pose, "R", -10, 0, 12 * sg, e)
	add(pose, "W", -6, 0, -7 * sg, e)
	add(pose, trail .. "H", 24, 0, 8 * sg, push)
	add(pose, trail .. "K", -48, 0, 0, push)
	add(pose, lead .. "H", 16, 0, 24 * sg, reach)
	add(pose, lead .. "K", -26, 0, 0, reach)
	add(pose, "RH", 22, 0, 0, settle)
	add(pose, "LH", 22, 0, 0, settle)
	add(pose, "RK", -40, 0, 0, settle)
	add(pose, "LK", -40, 0, 0, settle)
	-- the trailing arm swings out for balance (only as far as the weapon lets it)
	add(pose, trail .. "S", 12, 0, -24 * sg, e * (s > 0 and lArm or rArm))
	return 0.32 * e + 0.22 * settle
end

-- DEX: roll. A full turn over the shoulder in the direction of travel, tucked tight.
-- Mostly sideways input gives the side-hop instead: a barrel roll reads wrong and spins the head.
DASH.roll = function(pose, t, f, s, w, rArm, lArm)
	if math.abs(s) > math.abs(f) then
		return sidestep(pose, t, s, rArm or 1, lArm or 1), false
	end
	local turn = smooth((t - 0.06) / 0.78) * 360
	local tuck = envelope(t, 0.18, 0.25)
	add(pose, "R", (f >= 0 and -1 or 1) * turn, 0, 0, 1)
	add(pose, "W", -38, 0, 0, tuck)
]=] }, { [=[
	local near, far = side > 0 and "R" or "L", side > 0 and "L" or "R"
	add(pose, "R", -10, 0, -20 * side, w)
	add(pose, "W", -6, 10 * side, 6 * side, w)
	add(pose, "N", 8, -8 * side, 14 * side, w)
	add(pose, near .. "S", 24, 0, 62 * side, w)
]=], [=[
	local near, far = side > 0 and "R" or "L", side > 0 and "L" or "R"
	-- (+z on the root tips the head to the left: the lean away from a wall on the right is +z)
	add(pose, "R", -10, 0, 18 * side, w)
	add(pose, "W", -6, 10 * side, -6 * side, w)
	add(pose, "N", 8, -8 * side, -4 * side, w)
	add(pose, near .. "S", 24, 0, 62 * side, w)
]=] }, { [=[
	local r, wst = pose.R or { 0, 0, 0 }, pose.W or { 0, 0, 0 }
	local hs = LC.HeadStable * (1 - full)
	local rx = full > 0 and 0 or r[1]
	add(pose, "N", -(rx + wst[1]) * hs, -(r[2] + wst[2]) * (hs + 0.1) + headLook, -(r[3] + wst[3]) * hs * 0.85, 1)

]=], [=[
	local r, wst = pose.R or { 0, 0, 0 }, pose.W or { 0, 0, 0 }
	-- angles are wrapped first: a whole turn (roll, flip) ends at 360, which is no lean at all,
	-- and the share fades with `full` instead of switching, so the head never snaps as a move ends
	local hs = LC.HeadStable * (1 - full)
	local rx, ry, rz = wrapDeg(r[1]) * (1 - full), wrapDeg(r[2]), wrapDeg(r[3])
	add(pose, "N", -(rx + wst[1]) * hs, -(ry + wst[2]) * (hs + 0.1) + headLook, -(rz + wst[3]) * hs * 0.85, 1)

]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.ParkourClient', hunks = { { [=[
				if tangent:Dot(dir) >= CFG.WallRun.Along and tangent:Dot(move) > 0.2 then
					leave(false)
					state, t0 = "wallrun", clock()
					wall = { normal = n, tangent = tangent, side = side, part = hit.Instance, speed = math.clamp(speed, CFG.WallRun.Speed, CFG.MaxSpeed) }
					vy = math.max(CFG.WallRun.Lift, math.min(vel.Y, CFG.WallRun.Lift * 2))
					holdRotation(true)
					show(side > 0 and "wallrunR" or "wallrunL")
					return true
]=], [=[
				if tangent:Dot(dir) >= CFG.WallRun.Along and tangent:Dot(move) > 0.2 then
					-- the body turns to run along the wall, so the side is taken from the run's
					-- direction, not from where the body faced when the wall was found
					-- (locked on or backing past a wall, the body's right can be the wall's left)
					local wallSide = if (-n):Dot(tangent:Cross(UP)) > 0 then 1 else -1
					leave(false)
					state, t0 = "wallrun", clock()
					wall = { normal = n, tangent = tangent, side = wallSide, part = hit.Instance, speed = math.clamp(speed, CFG.WallRun.Speed, CFG.MaxSpeed) }
					vy = math.max(CFG.WallRun.Lift, math.min(vel.Y, CFG.WallRun.Lift * 2))
					holdRotation(true)
					show(wallSide > 0 and "wallrunR" or "wallrunL")
					return true
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.SpellData', hunks = { { [=[
	-- each drawing sits (sheet, column, row from the top left). While Sheets[1] is 0 the block marks stand in.
	-- Lift = studs a card floats off the surface, per layer. FlipU / FlipV turn the cell walk round if a face
	-- shows the sheet mirrored.
	Drawn = { Lift = 0.012, Thick = 0.02, Fade = 0.08, Grid = 4, FlipU = false, FlipV = false },
	Sheets = { 84925186001127, 140609032482441, 86056099052716 }, -- InjurySheet1..3, uploaded Dec 15 2026
]=], [=[
	-- each drawing sits (sheet, column, row from the top left). While Sheets[1] is 0 the block marks stand in.
	-- Lift = studs a card floats off the surface, per layer (0.012 z-fought with the skin a few studs away). FlipU / FlipV turn the cell walk round if a face
	-- shows the sheet mirrored.
	Drawn = { Lift = 0.022, Thick = 0.02, Fade = 0.08, Grid = 4, FlipU = false, FlipV = false },
	Sheets = { 84925186001127, 140609032482441, 86056099052716 }, -- InjurySheet1..3, uploaded Dec 15 2026
]=] }, { [=[
		Default = "plate",
		Gap = 0.01, -- studs a mark sits off a piece
		BurrLighten = 0.55, -- a rent's burr is the piece's own colour, this much lighter
]=], [=[
		Default = "plate",
		Gap = 0.025, -- studs a mark sits off a piece (0.01 z-fought with the piece at a distance: the flicker)
		BurrLighten = 0.55, -- a rent's burr is the piece's own colour, this much lighter
]=] }, { [=[
	Input = {
		Mend = { Key = Enum.KeyCode.G, Pad = Enum.KeyCode.ButtonR3 },
	},
]=], [=[
	Input = {
		Mend = { Key = Enum.KeyCode.X, Pad = Enum.KeyCode.ButtonR3 }, -- one Mend (the skills HUD shows it as X too)
	},
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.SpellFX', hunks = { { [=[

type LiveMark = { part: Part, host: BasePart, axes: { Vector3 }, def: any, alpha: number, shade: Color3, shadeTo: Color3?, cover: number?, dx: number, dy: number, dturn: number, cardW: number?, measure: BasePart? }

]=], [=[

type LiveMark = { part: Part, host: BasePart, axes: { Vector3 }, def: any, alpha: number, shade: Color3, shadeTo: Color3?, cover: number?, dx: number, dy: number, dturn: number, cardW: number?, measure: BasePart?, weld: Weld? }

-- Puts a mark at `rel` in its host's space. A welded mark moves with the body inside the engine's own step;
-- setting a world CFrame from a script lands a frame behind a moving limb, so the mark slid and shimmered.
local function place(live: LiveMark, rel: CFrame)
	local weld = live.weld
	if weld then
		weld.C0 = rel
	else
		live.part.CFrame = live.host.CFrame * rel
	end
end

local function attach(live: LiveMark)
	local weld = Instance.new("Weld")
	weld.Name = "Hold"
	weld.Part0 = live.host
	weld.Part1 = live.part
	weld.C0 = live.host.CFrame:ToObjectSpace(live.part.CFrame)
	weld.Parent = live.part
	live.part.Anchored = false
	live.weld = weld
end

local function detach(part: Part)
	part.Anchored = true
	local weld = part:FindFirstChild("Hold")
	if weld then weld:Destroy() end
end

]=] }, { [=[
	end
	part.CFrame = host.CFrame * CFrame.fromMatrix(spot, across, up, out) * CFrame.Angles(0, 0, math.rad((def.turn or 0) + live.dturn))
end
]=], [=[
	end
	place(live, CFrame.fromMatrix(spot, across, up, out) * CFrame.Angles(0, 0, math.rad((def.turn or 0) + live.dturn)))
end
]=] }, { [=[
		part.Size = Vector3.new(thick, d, d)
		part.CFrame = host.CFrame * CFrame.fromMatrix(spot, out, up)
		return
]=], [=[
		part.Size = Vector3.new(thick, d, d)
		place(live, CFrame.fromMatrix(spot, out, up))
		return
]=] }, { [=[
	end
	part.CFrame = host.CFrame * CFrame.fromMatrix(spot, across, up, out) * CFrame.Angles(0, 0, lean)
end
]=], [=[
	end
	place(live, CFrame.fromMatrix(spot, across, up, out) * CFrame.Angles(0, 0, lean))
end
]=] }, { [=[
-- What lies over a spot of a body part's face: the distance from the part's centre out to the top of the
-- armour there (nil when bare) and the piece itself. Pieces are judged by their boxes unless they carry InjuryLift.
local function coverAt(host: BasePart, axes: { Vector3 }, def: any, pieces: { BasePart }?): (number?, BasePart?)
	if not pieces then return nil, nil end
]=], [=[
-- What lies over a spot of a body part's face: the distance from the part's centre out to the top of the
-- armour there (nil when bare) and the piece itself. Pieces carrying InjuryLift say it themselves. A plain part
-- is its box. A mesh is curved: its box's top is only reached in the middle, so taking it everywhere stood marks
-- off the stone near a piece's edges. A mesh is taken as round about the limb's length (a sleeve, a cuirass, a
-- greave), its surface falling off across the face like a circle.
local function coverAt(host: BasePart, axes: { Vector3 }, def: any, pieces: { BasePart }?, vary: Vector3): (number?, BasePart?)
	if not pieces then return nil, nil end
]=] }, { [=[
	local surface = math.abs(out:Dot(size)) / 2
	local spot = across * (def.at[1] * math.abs(across:Dot(size))) + up * (def.at[2] * math.abs(up:Dot(size)))
	local best: number? = nil
]=], [=[
	local surface = math.abs(out:Dot(size)) / 2
	local spot = across * ((def.at[1] + vary.X) * math.abs(across:Dot(size))) + up * ((def.at[2] + vary.Y) * math.abs(up:Dot(size)))
	local best: number? = nil
]=] }, { [=[
				local lift = piece:GetAttribute("InjuryLift")
				local top = if type(lift) == "number" then surface + lift else rel.Position:Dot(out) + reach(rel, piece.Size, out)
				if top > surface and (not best or top > best) then
]=], [=[
				local lift = piece:GetAttribute("InjuryLift")
				local top
				if type(lift) == "number" then
					top = surface + lift
				elseif piece:IsA("MeshPart") then
					local side = offset:Dot(across) / math.max(reach(rel, piece.Size, across), 1e-3)
					top = rel.Position:Dot(out) + reach(rel, piece.Size, out) * math.sqrt(math.max(0, 1 - side * side))
				else
					top = rel.Position:Dot(out) + reach(rel, piece.Size, out)
				end
				if top > surface and (not best or top > best) then
]=] }, { [=[
	if not host or not host:IsA("BasePart") or not axes then return nil end
	local cover, piece = coverAt(host, axes, def, armour[hostName])
	local hard = piece ~= nil and pieceLook(piece) == "plate"
]=], [=[
	if not host or not host:IsA("BasePart") or not axes then return nil end
	local cover, piece = coverAt(host, axes, def, armour[hostName], vary)
	local hard = piece ~= nil and pieceLook(piece) == "plate"
]=] }, { [=[
					marksAlive += 1
					table.insert(live, mark)
]=], [=[
					marksAlive += 1
					attach(mark)
					table.insert(live, mark)
]=] }, { [=[
			for _, mark in live do
				giveMark(mark.part)
]=], [=[
			for _, mark in live do
				detach(mark.part)
				giveMark(mark.part)
]=] }, { [=[
				drawMark(mark, at)
				local weld = Instance.new("Weld")
				weld.Name = "Hold"
				weld.Part0 = mark.host
				weld.Part1 = mark.part
				weld.C0 = mark.host.CFrame:ToObjectSpace(mark.part.CFrame)
				weld.Parent = mark.part
				mark.part.Anchored = false
				heldAlive += 1
]=], [=[
				drawMark(mark, at)
				attach(mark)
				heldAlive += 1
]=] }, { [=[
		for _, part in parts do
			part.Anchored = true
			local weld = part:FindFirstChild("Hold")
			if weld then weld:Destroy() end
			giveMark(part)
]=], [=[
		for _, part in parts do
			detach(part)
			giveMark(part)
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.MagicService', hunks = { { [=[
-- Purpose: server authority for spells: validates cast requests, runs cast time, cooldown and interruption, applies the result.
-- Dependencies: ReplicatedStorage.SpellData; ServerScriptService.LimbService (optional, for limb healing).
-- Public: start(), cast(character, spellId, target?) -> (ok, reason), cancel(character), isCasting(character).
]=], [=[
-- Purpose: server authority for spells: validates cast requests, runs cast time, cooldown and interruption, applies the result.
-- Dependencies: ReplicatedStorage.SpellData; ServerScriptService.LimbService (optional, for limb healing);
--   ServerScriptService.SpellService (optional, the skills system: mana cost, heal x SkillSpellEffect, Magic XP,
--   the ally you face as target). Mend is this one spell whichever key or system starts it.
-- Public: start(), cast(character, spellId, target?) -> (ok, reason), cancel(character), isCasting(character).
]=] }, { [=[
	return limbService
end
]=], [=[
	return limbService
end

local skillSpells: any = nil
-- The skills system's side of a spell (mana, Magic XP), or false where it is not installed.
local function skills(): any
	if skillSpells == nil then
		local module = ServerScriptService:FindFirstChild("SpellService")
		local ok, result = pcall(function()
			return module and (require :: any)(module)
		end)
		skillSpells = ok and type(result) == "table" and result.magicCheck and result or false
	end
	return skillSpells
end
]=] }, { [=[
	end
	humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + spell.Heal)
	local mask = healLimbs(target, spell.LimbHeal)
]=], [=[
	end
	local player = Players:GetPlayerFromCharacter(character)
	local skill = skills()
	if player and skill then
		-- mana is paid as the spell lands, and the heal goes through the skills system for its XP and bonus
		skill.magicLanded(player, spell.id, target, spell.Heal)
	else
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + spell.Heal)
	end
	local mask = healLimbs(target, spell.LimbHeal)
]=] }, { [=[
	if list and (list[spellId] or 0) > os.clock() then return false, "Not ready." end

]=], [=[
	if list and (list[spellId] or 0) > os.clock() then return false, "Not ready." end
	local player = Players:GetPlayerFromCharacter(character)
	local skill = skills()
	if player and skill then
		local ok, why = skill.magicCheck(player, spellId)
		if not ok then return false, why end
	end

]=] }, { [=[
	end
	Magic.cast(character, spellId, aim)
]=], [=[
	end
	local skill = skills()
	if not aim and skill then aim = skill.allyAhead(player, spellId) end
	Magic.cast(character, spellId, aim)
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.MagicClient', hunks = { { [=[
local SpellFX = require(ReplicatedStorage:WaitForChild("SpellFX"))

]=], [=[
local SpellFX = require(ReplicatedStorage:WaitForChild("SpellFX"))
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))

]=] }, { [=[
	if character:GetAttribute("Casting") ~= nil then return false end
	local readyAt = player:GetAttribute("CD_" .. spellId)
]=], [=[
	if character:GetAttribute("Casting") ~= nil then return false end
	-- a menu or a minigame has the keys (the rhythm game plays on Z / X)
	if UI.anyOverlay() or player:GetAttribute("CharacterName") == nil then return false end
	local readyAt = player:GetAttribute("CD_" .. spellId)
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Skills.SkillConfig', hunks = { { [=[
	},
	Mend = {
		name = "Mend", key = "X", kind = "heal", tag = { MAG = 100 },
		cost = 25, cooldown = 4, heal = 25, range = 30, -- heals the caster, or the ally you face within range (proposed)
		desc = "Closes cuts and knits bruises. Heals you, or the ally in front of you.",
	},
]=], [=[
	},
	-- Mend is ONE spell: ReplicatedStorage.SpellData.Spells.Mend, run by MagicService (cast time, the pulse,
	-- closing wounds and setting broken limbs). Its key is SpellData.Input.Mend. Here: only its mana cost and
	-- the Magic skill's share (heal x SkillSpellEffect, XP for healing hostile wounds, flat cast XP).
	Mend = {
		name = "Mend", key = "X", kind = "heal", via = "Magic", tag = { MAG = 100 },
		cost = 25, range = 28, -- range: the ally you face within it is mended, else yourself (proposed)
		desc = "Closes wounds and sets broken limbs, with a pulse of light. Mends you, or the ally in front of you.",
	},
]=] }, { [=[
}
K.SpellXP = {
]=], [=[
}
-- spells run by MagicService take their cooldown (shown on the HUD and in the Skills window) from its data
for id, sp in pairs(K.Spells) do
	if type(sp) == "table" and sp.via == "Magic" then
		local ok, data = pcall(function()
			return require(game:GetService("ReplicatedStorage"):WaitForChild("SpellData", 5))
		end)
		local magic = ok and data and data.Spells and data.Spells[id]
		sp.cooldown = magic and magic.Cooldown or 12
	end
end
K.SpellXP = {
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.SpellService', hunks = { { [=[
-- The client sends only "cast <spellId> <aim direction>"; the server picks the target.

]=], [=[
-- The client sends only "cast <spellId> <aim direction>"; the server picks the target.
-- Spells with via = "Magic" (Mend) are not run here: MagicService runs them (cast time, effect, limbs)
-- and asks this module for the mana and the XP (magicCheck, magicLanded, allyAhead).

]=] }, { [=[

-- returns ok, reason
]=], [=[

local function magicService()
	local module = game:GetService("ServerScriptService"):FindFirstChild("MagicService")
	local ok, result = pcall(function() return module and require(module) end)
	return ok and result or nil
end

-- MagicService: may this player start the spell? (mana; its own cooldown and rules are MagicService's)
function SP.magicCheck(player, spellId)
	local spell = K.Spells[spellId]
	if not (spell and spell.via == "Magic") then return true end
	local char = player.Character
	if not char then return false end
	local cost = spell.cost * (char:GetAttribute("SkillSpellCost") or 1)
	if (char:GetAttribute("Mana") or 0) < cost then return false, "Not enough mana." end
	return true
end

-- MagicService: the spell landed. Pays the mana, heals through the skill (bonus and XP), gives the cast XP.
function SP.magicLanded(player, spellId, target, heal)
	local spell = K.Spells[spellId]
	local char = player.Character
	if not (spell and char) then return 0 end
	local cost = spell.cost * (char:GetAttribute("SkillSpellCost") or 1)
	char:SetAttribute("Mana", math.max(0, (char:GetAttribute("Mana") or 0) - cost))
	local healed = 0
	if heal and heal > 0 and target then
		healed = S.heal(player, target, heal * (char:GetAttribute("SkillSpellEffect") or 1))
	end
	local st = stOf(player)
	local t = now()
	st.lastCast = t
	if t - (st.xpAt[spellId] or -math.huge) >= K.SpellXP.CastCooldown then
		st.xpAt[spellId] = t
		S.addXP(player, "Magic", spell.cost * K.SpellXP.CastShare, "cast")
	end
	return healed
end

-- MagicService: the ally player in front of the caster within the spell's range, or nil (the caster then).
function SP.allyAhead(player, spellId, dir)
	local spell = K.Spells[spellId]
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (spell and root) then return nil end
	return pickTarget(char, dir or root.CFrame.LookVector, spell.range or 28, 0.8, true)
end

-- returns ok, reason
]=] }, { [=[
	if not spell then return false, "No such spell." end
	local char = player.Character
]=], [=[
	if not spell then return false, "No such spell." end
	if spell.via == "Magic" then
		local magic = magicService()
		local char = player.Character
		if not (magic and char) then return false, "Not ready." end
		local dir = typeof(aim) == "Vector3" and aim.Magnitude > 0.5 and aim.Magnitude < 2 and aim == aim and aim.Unit or nil
		return magic.cast(char, spellId, SP.allyAhead(player, spellId, dir))
	end
	local char = player.Character
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.SkillsClient', hunks = { { [=[
	local cd = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Col.Black, BackgroundTransparency = 0.45, BorderSizePixel = 0, Parent = tile })
	spellTiles[id] = { tile = tile, cd = cd, readyAt = 0, dur = sp.cooldown }
end
]=], [=[
	local cd = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Col.Black, BackgroundTransparency = 0.45, BorderSizePixel = 0, Parent = tile })
	spellTiles[id] = { tile = tile, cd = cd, readyAt = 0, dur = sp.cooldown or 1 }
	if sp.via == "Magic" then
		-- run by MagicService (its key is bound by MagicClient): the tile follows the cooldown it publishes
		local name = "CD_" .. id
		local function follow()
			local at = player:GetAttribute(name)
			if typeof(at) ~= "number" then return end
			local left = at - workspace:GetServerTimeNow()
			spellTiles[id].readyAt = os.clock() + left
			spellTiles[id].dur = math.max(left, 0.1)
		end
		player:GetAttributeChangedSignal(name):Connect(follow)
		follow()
	end
end
]=] }, { [=[
	if not tile or os.clock() < tile.readyAt then return end
	local look = (workspace.CurrentCamera or camera).CFrame.LookVector
]=], [=[
	if not tile or os.clock() < tile.readyAt then return end
	-- a spell run by MagicService (Mend): MagicClient has its key, pad button and touch button
	if K.Spells[id].via then return end
	local look = (workspace.CurrentCamera or camera).CFrame.LookVector
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ControlsData', hunks = { { [=[
local DROP = cfg(function() return TRAVERSE.Pole.DropKey end, K.C)
local REGROW = cfg(function() return SPELLS.Input.Mend.Key end, K.G)
local REGROW_PAD = cfg(function() return SPELLS.Input.Mend.Pad end, K.ButtonR3)
]=], [=[
local DROP = cfg(function() return TRAVERSE.Pole.DropKey end, K.C)
local REGROW = cfg(function() return SPELLS.Input.Mend.Key end, K.X)
local REGROW_PAD = cfg(function() return SPELLS.Input.Mend.Pad end, K.ButtonR3)
]=] }, { [=[
		{ text = "Ember Bolt", kb = { spellKey("EmberBolt") or K.Z } },
		{ text = "Mend (heal you or the ally you face)", kb = { spellKey("Mend") or "=X" } },
		{ text = "Aegis (shield)", kb = { spellKey("Aegis") or "=V" } },
		{ text = "Mend, regrow hurt limbs", kb = { REGROW }, pad = { REGROW_PAD } },
	},
]=], [=[
		{ text = "Ember Bolt", kb = { spellKey("EmberBolt") or K.Z } },
		{ text = "Mend: close wounds and set broken limbs (you or the ally you face)", kb = { REGROW }, pad = { REGROW_PAD } },
		{ text = "Aegis (shield)", kb = { spellKey("Aegis") or "=V" } },
	},
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.TraverseData', hunks = { { [=[
	Steer = 16, -- sideways acceleration from the move keys while on the rope
	-- Finding a hold when you are not looking at one: rays ahead and up, the highest hold ahead wins.
]=], [=[
	Steer = 16, -- sideways acceleration from the move keys while on the rope
	-- Trees (models tagged TreeTag, the tag the wind sway uses): their crowns are made for nothing to hit
	-- (CanQuery and CanCollide off), so a ray looking up into a wood found only sky. A tree near the aim
	-- is taken as a hold among its boughs: Height up its bounding box, at most AimCone (1 - cosine) off the
	-- aim, a bigger cone when nothing else is found. Inset: studs the point is pulled into the part so the
	-- server (which sees the tree at rest, not swaying) finds it inside.
	-- Folders: forest folders under workspace.ElysiumMap whose children are trees (models or lone parts) even untagged.
	Trees = { Tag = "WindTree", Folders = { "ForestPilot", "Forest", "Nature" }, Height = 0.72, AimCone = 0.06, WideCone = 0.22, MinHeight = 8, Inset = 0.6, MaxChecked = 400 },
	-- Finding a hold when you are not looking at one: rays ahead and up, the highest hold ahead wins.
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Grapple', hunks = { { [=[
local GRAPPLE, NET = Data.Grapple, Data.Net
local ROPE, SWING, ZIP, FIND = GRAPPLE.Rope, GRAPPLE.Swing, GRAPPLE.Zip, GRAPPLE.Find
local UP = Vector3.yAxis
]=], [=[
local GRAPPLE, NET = Data.Grapple, Data.Net
local ROPE, SWING, ZIP, FIND, TREES = GRAPPLE.Rope, GRAPPLE.Swing, GRAPPLE.Zip, GRAPPLE.Find, GRAPPLE.Trees
local UP = Vector3.yAxis
]=] }, { [=[

-- Where the hook bites: a marked point near the aim, else the surface you look up at, else a hold found ahead and above.
local function aim(character: Model, root: BasePart): (BasePart?, Vector3?)
]=], [=[

-- The point of a box nearest to a world point, pulled `inset` studs back towards the box's middle.
local function intoBox(part: BasePart, point: Vector3, inset: number): Vector3
	local half = part.Size / 2
	local p = part.CFrame:Inverse() * point
	local function clampAxis(v: number, h: number): number
		local room = math.max(0, h - inset)
		return math.clamp(v, -room, room)
	end
	return part.CFrame * Vector3.new(clampAxis(p.X, half.X), clampAxis(p.Y, half.Y), clampAxis(p.Z, half.Z))
end

-- A tree near the aim: the part of it nearest to a spot up among its boughs, and that spot.
-- Runs on a press, never per frame; only trees streamed in near you are looked at.
local function treeHold(root: BasePart, origin: Vector3, look: Vector3, cone: number): (BasePart?, Vector3?)
	local best: BasePart? = nil
	local bestPoint: Vector3? = nil
	local bestOff = cone
	local checked = 0
	-- one tree: a Model (its anchored part nearest the spot holds) or a lone part (it holds itself)
	local function consider(tree: Instance)
		local isModel = tree:IsA("Model")
		if not (isModel or tree:IsA("BasePart")) or not tree:IsDescendantOf(workspace) then return end
		local base = if isModel then (tree :: Model):GetPivot().Position else (tree :: BasePart).Position
		local flatGap = (base - root.Position) * Vector3.new(1, 0, 1)
		if flatGap.Magnitude > GRAPPLE.Range then return end
		checked += 1
		local box: CFrame, size: Vector3
		if isModel then
			box, size = (tree :: Model):GetBoundingBox()
		else
			box, size = (tree :: BasePart).CFrame, (tree :: BasePart).Size
		end
		local spot = box.Position + UP * (size.Y * (TREES.Height - 0.5))
		local off = 1 - (spot - origin).Unit:Dot(look)
		if off >= bestOff or spot.Y - root.Position.Y < TREES.MinHeight then return end
		local holder: BasePart? = nil
		if isModel then
			local holderGap = math.huge
			for _, part in tree:GetDescendants() do
				if part:IsA("BasePart") and part.Anchored and not CollectionService:HasTag(part, GRAPPLE.NeverTag) then
					local gap = (intoBox(part, spot, 0) - spot).Magnitude
					if gap < holderGap then holder, holderGap = part, gap end
				end
			end
		elseif (tree :: BasePart).Anchored and not CollectionService:HasTag(tree, GRAPPLE.NeverTag) then
			holder = tree :: BasePart
		end
		if holder then
			local point = intoBox(holder, spot, TREES.Inset)
			local distance = (point - root.Position).Magnitude
			if distance <= GRAPPLE.Range and distance >= GRAPPLE.MinRange then
				best, bestPoint, bestOff = holder, point, off
			end
		end
	end
	for _, tree in CollectionService:GetTagged(TREES.Tag) do
		if checked >= TREES.MaxChecked then break end
		consider(tree)
	end
	-- forests whose trees carry no tag: the children of the map's forest folders
	local map = workspace:FindFirstChild("ElysiumMap")
	for _, name in TREES.Folders do
		local forest = map and map:FindFirstChild(name)
		if forest then
			for _, tree in forest:GetChildren() do
				if checked >= TREES.MaxChecked then break end
				consider(tree)
			end
		end
	end
	return best, bestPoint
end

-- Where the hook bites: a marked point near the aim, else the surface you look up at, else a tree near the aim,
-- else a hold found ahead and above.
local function aim(character: Model, root: BasePart): (BasePart?, Vector3?)
]=] }, { [=[
	if looked and lookedOk and looked.Position.Y - root.Position.Y >= GRAPPLE.AimAbove then return looked.Instance :: BasePart, looked.Position end
	local part, point = findHold(root, look)
	if part then return part, point end
	if looked and lookedOk then return looked.Instance :: BasePart, looked.Position end
]=], [=[
	if looked and lookedOk and looked.Position.Y - root.Position.Y >= GRAPPLE.AimAbove then return looked.Instance :: BasePart, looked.Position end
	local treePart, treePoint = treeHold(root, origin, look, TREES.AimCone)
	if treePart then return treePart, treePoint end
	local part, point = findHold(root, look)
	if part then return part, point end
	treePart, treePoint = treeHold(root, origin, look, TREES.WideCone)
	if treePart then return treePart, treePoint end
	if looked and lookedOk then return looked.Instance :: BasePart, looked.Position end
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.GrassSystem', hunks = { { [=[
--     remembered, so walking back is free. Grass grows on Grass / LeafyGrass
--     material and on green ground parts (the low-poly map paints grass green).
--     Steep slopes, roads, floors and anything tagged or attributed NoGrass are
--     skipped. Blades take the colour of the ground they stand on.
--   * Each blade is one thin WedgePart (a triangle seen from the side). Blades
]=], [=[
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
]=] }, { [=[
	PlanLeadMax = 120, -- studs/s above which movement counts as a teleport (no lead)
	BehindRate = 12, -- chunks outside the view animate every this many frames (was 4, then 8; Dec 15 perf pass: unseen, so only the springs need to keep going)
]=], [=[
	PlanLeadMax = 120, -- studs/s above which movement counts as a teleport (no lead)
	-- Fast travel (a galloping horse): grass ahead must be grown sooner than at a walk. From From studs/s to
	-- Full studs/s the lead grows to LeadMul x PlanLead and the growing budget to BudgetMs; the wind sway of
	-- the mid and far bands slows by AnimSlow there to pay for it (a blur at that speed anyway).
	Fast = { From = 22, Full = 55, LeadMul = 2.2, BudgetMs = 1.1, AnimSlow = 2 },
	-- Where grass grows on parts. Hue in degrees (0 red, 60 yellow, 120 green): olive and dry meadow
	-- (~55-65) grow grass, dirt and sand (~20-45) do not. Folders: ground folders under workspace.ElysiumMap;
	-- when any exists, only parts inside them (or tagged / attributed GrassGround) grow grass.
	Ground = {
		Hue = { 48, 170 }, MinSaturation = 0.1, MinValue = 0.16,
		Folders = { "Ground", "Terrain" }, Tag = "GrassGround",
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
]=] }, { [=[
	[Enum.Material.LeafyGrass] = true,
}

---------------------------------------------------------------------------
]=], [=[
	[Enum.Material.LeafyGrass] = true,
}
local BARE_MATERIALS = {}
for _, name in CFG.Ground.BareMaterials do
	local ok, material = pcall(function() return (Enum.Material :: any)[name] end)
	if ok and material then BARE_MATERIALS[material] = true end
end

---------------------------------------------------------------------------
]=] }, { [=[
rayParams.IgnoreWater = true
local started = false
]=], [=[
rayParams.IgnoreWater = true
-- leaves, crowns and other walk-through decoration do not hide the ground under them (map parts became
-- queryable on Dec 17 so the sun can be hidden by them); roofs and floors still do
rayParams.RespectCanCollide = true
local started = false
]=] }, { [=[
local function isGreen(c)
	-- the low-poly map paints grass in greens; roads, rock and wood are not
	return c.G > c.R * 1.08 and c.G > c.B * 1.15 and c.G > 0.25
end
]=], [=[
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
]=] }, { [=[
		if inst.Transparency > 0.5 then return nil, true end
		if not (GREEN_MATERIALS[hit.Material] or isGreen(inst.Color)) then return nil, true end
		if noGrass(inst) then return nil, true end
		color = inst.Color
]=], [=[
		if inst.Transparency > 0.5 then return nil, true end
		if BARE_MATERIALS[hit.Material] then return nil, true end
		if not (GREEN_MATERIALS[hit.Material] or isGreen(inst.Color)) then return nil, true end
		if noGrass(inst) or not isGround(inst) then return nil, true end
		color = inst.Color
]=] }, { [=[
local TONED_FLOWERS, TONED_STRAW = {}, nil
local function tonedColours()
]=], [=[
local TONED_FLOWERS, TONED_STRAW = {}, nil
local TONE_FRESH, TONE_DRY, TONE_COOL
local function tonedColours()
]=] }, { [=[
	TONED_STRAW = Theme.worldTone(Color3.fromRGB(196, 182, 112))
end
]=], [=[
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
]=] }, { [=[
		local kindRoll, sizeRoll, widthRoll = rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
		local kind = "Grass"
]=], [=[
		local kindRoll, sizeRoll, widthRoll = rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
		local dry, fresh, cool = toneAt(x, z)
		local kind = "Grass"
]=] }, { [=[
			local other = nil
			if lush > T.Above and kindRoll < T.Share and #sprigKinds.Tall > 0 then
				kind, other = "Tall", T
]=], [=[
			local other = nil
			if (lush > T.Above and kindRoll < T.Share or kindRoll < dry * CFG.Tones.DryTall) and #sprigKinds.Tall > 0 then
				kind, other = "Tall", T
]=] }, { [=[
			local c = ground:Lerp(Color3.fromRGB(190, 200, 110), 0.04 + warm * 0.14)
			c = Color3.new(math.min(1, c.R * shade), math.min(1, c.G * shade), math.min(1, c.B * shade))
]=], [=[
			local c = ground:Lerp(Color3.fromRGB(190, 200, 110), 0.04 + warm * 0.14)
			local toneK = CFG.Tones.Strength
			if dry > 0 then c = c:Lerp(TONE_DRY, dry * toneK) end
			if fresh > 0 then c = c:Lerp(TONE_FRESH, fresh * toneK) end
			if cool > 0 then c = c:Lerp(TONE_COOL, cool * toneK * 0.8) end
			c = Color3.new(math.min(1, c.R * shade), math.min(1, c.G * shade), math.min(1, c.B * shade))
]=] }, { [=[
local leadX, leadZ = 0, 0 -- the point chunks are ranked from (where you will be in PlanLead seconds)
local workParts, workCFrames = {}, {}
]=], [=[
local leadX, leadZ = 0, 0 -- the point chunks are ranked from (where you will be in PlanLead seconds)
local fastShare = 0 -- 0 at a walk, 1 at CFG.Fast.Full studs/s and over
local workParts, workCFrames = {}, {}
]=] }, { [=[
	-- what is left waits for the next frame (the plan stays pending)
	local stopAt = os.clock() + CFG.PlanBudgetMs / 1000
	local pending = false
]=], [=[
	-- what is left waits for the next frame (the plan stays pending)
	local budget = CFG.PlanBudgetMs + (CFG.Fast.BudgetMs - CFG.PlanBudgetMs) * fastShare
	local stopAt = os.clock() + budget / 1000
	local pending = false
]=] }, { [=[
	lastCentre = here
	local lead = here + leadVel * CFG.PlanLead
	local size = CFG.ChunkSize
]=], [=[
	lastCentre = here
	local F = CFG.Fast
	fastShare = math.clamp((leadVel.Magnitude - F.From) / (F.Full - F.From), 0, 1)
	local lead = here + leadVel * CFG.PlanLead * (1 + (F.LeadMul - 1) * fastShare)
	local size = CFG.ChunkSize
]=] }, { [=[
	local nearRange = Q.Anim * CFG.NearShare
	local farRate = CFG.FarRate
	local midRate = CFG.MidRate
	local still = CFG.StillAngle
]=], [=[
	local nearRange = Q.Anim * CFG.NearShare
	-- at a gallop the mid and far sway slows down: that time goes to growing the grass ahead
	local slow = 1 + (CFG.Fast.AnimSlow - 1) * fastShare
	local farRate = math.floor(CFG.FarRate * slow + 0.5)
	local midRate = math.floor(CFG.MidRate * slow + 0.5)
	local still = CFG.StillAngle
]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("PlaytestFixInstallBackup") or Instance.new("Folder")
backup.Name = "PlaytestFixInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("PlaytestFixInstallReport") or Instance.new("StringValue")
rv.Name = "PlaytestFixInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[PlaytestFixInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

