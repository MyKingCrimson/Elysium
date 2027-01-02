-- Elysium: takes the Hunt set out again. Built by roblox/loot/build_install.py.
-- Run in Edit mode from the command bar. Safe to run twice. Imported models stay where they are.
local FORCE = false -- true: scripts whose lines were changed since go back to their backup whole (loses what others added after the install)
local NEW, PATCHES = {}, {}
table.insert(NEW, 'ReplicatedStorage.Hunting.HuntConfig')
table.insert(NEW, 'ReplicatedStorage.Hunting.HuntRules')
table.insert(NEW, 'ReplicatedStorage.Hunting.BeastMotion')
table.insert(NEW, 'ReplicatedStorage.Hunting.BirdMotion')
table.insert(NEW, 'ReplicatedStorage.Hunting.DeerRig')
table.insert(NEW, 'ReplicatedStorage.Hunting.BoarRig')
table.insert(NEW, 'ReplicatedStorage.Hunting.WolfRig')
table.insert(NEW, 'ReplicatedStorage.Hunting.HareRig')
table.insert(NEW, 'ReplicatedStorage.Hunting.GrouseRig')
table.insert(NEW, 'ReplicatedStorage.Hunting.BearRig')
table.insert(NEW, 'ReplicatedStorage.Hunting.HuntJuice')
table.insert(NEW, 'ReplicatedStorage.Hunting.HuntView')
table.insert(NEW, 'ReplicatedStorage.Hunting.HuntHud')
table.insert(NEW, 'ReplicatedStorage.Hunting.BeastView')
table.insert(NEW, 'ServerScriptService.HuntService')
table.insert(NEW, 'StarterPlayer.StarterPlayerScripts.HuntClient')
table.insert(PATCHES, { path = 'ServerScriptService.HuntingService', hunks = { { [=[
local H = {}
local S -- SkillService
]=], [=[
local HUNT = require(script.Parent:WaitForChild("HuntService")) -- [ElysiumHunt]
local H = {}
local S -- SkillService
]=] }, { [=[
function H.spawn(id, position, zone)
]=], [=[
function H.spawn(id, position, zone, quarry) -- [ElysiumHunt]
	quarry = HUNT.quarry(quarry)
]=] }, { [=[
	local model = MODELS.build(id, def)
]=], [=[
	local model = MODELS.build(id, HUNT.dress(id, def, quarry)) -- [ElysiumHunt] its own size, coat and age
]=] }, { [=[
	creatures[model] = st
]=], [=[
	creatures[model] = st
	HUNT.born(st, quarry) -- [ElysiumHunt]
]=] }, { [=[
	local pos = root.Position
	local fromHome =]=], [=[
	if HUNT.minds(st) then return end -- [ElysiumHunt] stalked: it feeds and listens
	local pos = root.Position
	local fromHome =]=] }, { [=[
			local reach = math.max(3, (def.attack and def.attack.Range or 4) - 1)
]=], [=[
			local reach = math.max(3, (def.attack and def.attack.Range or 4) - 1)
			if HUNT.temper(st, target, dist, reach, t) then return end -- [ElysiumHunt] the boar warns, the wolf circles
]=] }, { [=[
	if not st then return end
	local r = attacker.char]=], [=[
	if not st then return end
	HUNT.hurt(st) -- [ElysiumHunt]
	local r = attacker.char]=] }, { [=[
	corpses[model] = c
]=], [=[
	corpses[model] = c
	HUNT.fell(st, c) -- [ElysiumHunt]
]=] }, { [=[
	if not fits(player, loot) then
]=], [=[
	if not fits(player, HUNT.most(c, loot)) then -- [ElysiumHunt] with what good work may add
]=] }, { [=[
	sessions[player] = s
	char:SetAttribute]=], [=[
	sessions[player] = s
	dur = HUNT.seam(player, s, c) -- [ElysiumHunt]
	char:SetAttribute]=] }, { [=[
	S.fire(player, "SkinStart", dur, c.def.name)
]=], [=[
	S.fire(player, "SkinStart", dur, c.def.name, HUNT.seamView(s)) -- [ElysiumHunt]
]=] }, { [=[
				local got = {}
]=], [=[
				HUNT.finish(player, cc, s) -- [ElysiumHunt] the count, before the loot is handed over
				local got = {}
]=] }, { [=[
function H.zones() return zones end
]=], [=[
function H.zones() return zones end
H.dropTo, H.pick, H.combat, H.playerRoots, H.despawn, H.step = dropTo, pickCreature, combat, playerRoots, despawn, stepCreature -- [ElysiumHunt]
function H.session(player) return sessions[player] end -- [ElysiumHunt]
]=] }, { [=[
	S.onCreatureDamaged(]=], [=[
	HUNT.init(H, S) -- [ElysiumHunt]
	S.onCreatureDamaged(]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.SkillServer', hunks = { { [=[
	elseif action == "cast" then
]=], [=[
	elseif action == "hunt" then -- [ElysiumHunt] draw, loose, cut, journal
		return require(SSS:WaitForChild("HuntService")).request(player, a, b)
	elseif action == "cast" then
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.SkillService', hunks = { { [=[
function S.unpackInto(slot, raw)
]=], [=[
do -- [ElysiumHunt] the journal is saved with the skills
	local pack = S.pack
	function S.pack(c)
		local out = pack(c)
		out.hunt = c.skills and c.skills.hunt
		return out
	end
end
function S.unpackInto(slot, raw)
]=] }, { [=[
	slot.skills = defaults(raw and raw.skills)
]=], [=[
	slot.skills = defaults(raw and raw.skills)
	slot.skills.hunt = require(game:GetService("ReplicatedStorage"):WaitForChild("Hunting"):WaitForChild("HuntRules")).book(raw and raw.skills and raw.skills.hunt) -- [ElysiumHunt]
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.GameServer', hunks = { { [=[
	local use = def.use
	if not use then
		if s.id == "PathCoin" then
]=], [=[
	if def.bow then require(script.Parent:WaitForChild("HuntService")).raise(player, def) return end -- [ElysiumHunt]
	if def.huntBook then require(script.Parent:WaitForChild("HuntService")).openBook(player) return end -- [ElysiumHunt]
	local use = def.use
	if not use then
		if s.id == "PathCoin" then
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[
	return list
end
-- [ElysiumLore] end
]=], [=[
	local hunt = require(game:GetService("ReplicatedStorage"):WaitForChild("Hunting"):WaitForChild("HuntConfig")) -- [ElysiumHunt] a trail before your feet, with any coat
	local animals = require(game:GetService("ReplicatedStorage"):WaitForChild("Skills"):WaitForChild("SkillData")).K
	for _, id in ipairs(animals.CreatureOrder) do
		local sp = hunt.Species[id]
		if sp then
			local name = animals.Creatures[id].name
			table.insert(list, { id = "animal:" .. id, name = name, desc = "A wild animal, standing here." })
			table.insert(list, { id = "hunt:" .. id, name = "Trail: " .. name, desc = "Fresh prints ahead of you, whatever the hour and your level." })
			for i, c in ipairs(sp.coats) do table.insert(list, { id = ("hunt:%s:%d"):format(id, i), name = ("Trail: %s %s"):format(c[2], name), desc = "The same, with this coat at its end." }) end
		end
	end
	return list
end
-- [ElysiumLore] end
]=] }, { [=[
	local kind = opts.kind
	local n = count(opts.count)
]=], [=[
	local kind = opts.kind
	local n = count(opts.count)
	local hunted = type(kind) == "string" and string.split(kind, ":") or {} -- [ElysiumHunt]
	if hunted[1] == "hunt" then
		local ok = require(script.Parent:WaitForChild("HuntService")).admin(player, hunted[2], tonumber(hunted[3]))
		return { ok = ok, msg = ok and "Prints lie ahead of you." or "No room for a trail here." }
	elseif hunted[1] == "animal" then
		local made, hook = 0, ServerStorage:FindFirstChild("SkillDebug")
		for i = 1, n do
			local pos = spotFor(player, i, n, 12)
			if pos and hook and hook:Invoke("spawn", hunted[2], pos) then made += 1 end
		end
		return { ok = made > 0, msg = ("Spawned %d."):format(made) }
	end
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Skills.SkillData', hunks = { { [=[
local D = { K = K }
]=], [=[
local HUNT = require(game:GetService("ReplicatedStorage"):WaitForChild("Hunting"):WaitForChild("HuntConfig")) -- [ElysiumHunt]
HUNT.extend(K)
local D = { K = K }
]=] }, { [=[
local installed = false
function D.install(itemTable)
]=], [=[
for id, def in pairs(HUNT.items(hex)) do Items[id] = def end -- [ElysiumHunt] bows and the journal

local installed = false
function D.install(itemTable)
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Skills.CreatureModels', hunks = { { [=[
function M.animate(model, state, dt)
]=], [=[
function M.animate(model, state, dt)
	if require(game:GetService("ReplicatedStorage"):WaitForChild("Hunting"):WaitForChild("BeastView")).animate(model, state, dt) then return end -- [ElysiumHunt] its sculpted body, where one is filed
]=] }, { [=[
				m.Transform = CFrame.Angles(dead and 0.6 or math.sin(state.phase * 2) * 0.06 * (0.3 + amp), 0, 0)
]=], [=[
				local mood, view = model:GetAttribute("Mood"), require(game:GetService("ReplicatedStorage"):WaitForChild("Hunting"):WaitForChild("HuntConfig")).View -- [ElysiumHunt] head down to feed, up to listen
				local to = mood == "feed" and view.NeckFeed or mood and view.NeckListen or 0
				state.neck = (state.neck or 0) + (to - (state.neck or 0)) * (1 - math.exp(-view.NeckRate * dt))
				m.Transform = CFrame.Angles(dead and 0.6 or state.neck + math.sin(state.phase * 2) * 0.06 * (0.3 + amp), 0, 0)
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Craft.RecipeConfig', hunks = { { [=[
R.SmithingCategoryOrder = {]=], [=[
for _, row in ipairs(require(game:GetService("ReplicatedStorage"):WaitForChild("Hunting"):WaitForChild("HuntConfig")).Recipes) do table.insert(R.Crafting, row) end -- [ElysiumHunt]
table.insert(R.CraftingCategoryOrder, "Hunting")
R.SmithingCategoryOrder = {]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ControlsData', hunks = { { [=[
	{
		name = "Riding",
]=], [=[
	{
		name = "Hunting", -- [ElysiumHunt]
		{ text = "Raise or lower the bow: its hotbar key", kb = { "1–9" }, pad = { "Use in the inventory" } },
		{ text = "Draw: hold; let go as the ring closes", kb = { "LMB" }, pad = { K.ButtonR2 } },
		{ text = "Ease the string without a shot", kb = { "RMB" }, pad = { K.ButtonL2 } },
		{ text = "Follow the seam while skinning: press on each point", kb = { "LMB", K.E }, pad = { K.ButtonR2, K.ButtonX } },
	},
	{
		name = "Riding",
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.CombatClient', hunks = { { [=[
		if p and p.clip.free then wantIK = false end -- the technique gives this hand its own job
]=], [=[
		if p and p.clip.free then wantIK = false end -- the technique gives this hand its own job
		if char:GetAttribute("HuntBow") then wantIK = false end -- [ElysiumHunt] the left hand holds the bow
]=] } } })
local MARK = "[ElysiumHunt]"
local ServerStorage = game:GetService("ServerStorage")
local report = {}
local function log(s) table.insert(report, s) print("[HuntUndo] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local backup = ServerStorage:FindFirstChild("HuntInstallBackup")
assert(backup, "no HuntInstallBackup: this set is not installed here")
-- What a hunk adds beside its anchor. Other threads write between the two, so a piece is known by itself and not by its neighbour.
local function own(a, r)
	local piece = r
	if #r > #a and r:sub(1, #a) == a then piece = r:sub(#a + 1) elseif #r > #a and r:sub(-#a) == a then piece = r:sub(1, #r - #a) end
	return string.find(piece, MARK, 1, true) and piece or r
end
-- 1. work out every source first
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	if s then
		local src = s.Source:gsub("\r\n", "\n")
		for i = #p.hunks, 1, -1 do
			local a, r = p.hunks[i][1], p.hunks[i][2]
			local at = string.find(src, r, 1, true)
			if at then
				src = src:sub(1, at - 1) .. a .. src:sub(at + #r)
			else -- another thread's lines stand between the anchor and the piece
				local piece = own(a, r)
				at = piece ~= r and string.find(src, piece, 1, true)
				if at then src = src:sub(1, at - 1) .. src:sub(at + #piece) end
			end
		end
		if string.find(src, MARK, 1, true) then
			local was = backup:FindFirstChild(p.path)
			assert(FORCE and was, "changed since the install, nothing touched: " .. p.path .. " (set FORCE to put its backup back)")
			src = was.Source
			log("backup put back whole: " .. p.path)
		end
		table.insert(planned, { script = s, source = src, path = p.path })
	end
end
-- 2. patched scripts back
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log("cleaned " .. p.path)
end
-- 3. new scripts away, or back to what stood there. Children first, so a parent takes nothing along
for i = #NEW, 1, -1 do
	local path = NEW[i]
	local s, was = find(path), backup:FindFirstChild(path)
	if s and was and was.ClassName == s.ClassName then
		s.Source = was.Source
		log("put back " .. path)
	elseif s then
		s:Destroy()
		log("removed " .. path)
	end
end
local f = game:GetService("ReplicatedStorage"):FindFirstChild("Hunting")
if f and #f:GetChildren() == 0 then f:Destroy() end
backup:Destroy()
local rv = ServerStorage:FindFirstChild("HuntInstallReport") or Instance.new("StringValue")
rv.Name = "HuntInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. " undone\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[HuntUndo] done")

