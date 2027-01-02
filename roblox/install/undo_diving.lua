-- Elysium: takes the Diving set out again. Built by roblox/loot/build_install.py.
-- Run in Edit mode from the command bar. Safe to run twice. Imported models stay where they are.
local FORCE = false -- true: scripts whose lines were changed since go back to their backup whole (loses what others added after the install)
local NEW, PATCHES = {}, {}
table.insert(NEW, 'ReplicatedStorage.Diving')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveConfig')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveGround')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveRules')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveMove')
table.insert(NEW, 'ReplicatedStorage.Diving.SwimPose')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveSack')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveEdge')
table.insert(NEW, 'ReplicatedStorage.Diving.DivePlaces')
table.insert(NEW, 'ReplicatedStorage.Diving.DivePlaceFinds')
table.insert(NEW, 'ReplicatedStorage.Diving.SeaAnimalMoves')
table.insert(NEW, 'ReplicatedStorage.Diving.SeaAnimal')
table.insert(NEW, 'ReplicatedStorage.Diving.SeaAnimalWill')
table.insert(NEW, 'ReplicatedStorage.Diving.SeaAnimalLiving')
table.insert(NEW, 'ReplicatedStorage.Diving.SeaAnimalBlows')
table.insert(NEW, 'ReplicatedStorage.Diving.SeaAnimalWater')
table.insert(NEW, 'ReplicatedStorage.Diving.DivePlace')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveFilm')
table.insert(NEW, 'ReplicatedStorage.Diving.InnerWater')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveSites')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveItems')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveLook')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveLife')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveBeasts')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveEel')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveFloor')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveStrew')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveCrawl')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveScene')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveHud')
table.insert(NEW, 'ReplicatedStorage.Diving.DiveClient')
table.insert(NEW, 'ReplicatedStorage.MorayMotion')
table.insert(NEW, 'ReplicatedStorage.MorayRig')
table.insert(NEW, 'ReplicatedStorage.WaterEdge')
table.insert(NEW, 'ServerScriptService.DiveService')
table.insert(NEW, 'ServerScriptService.DiveServer')
table.insert(NEW, 'StarterPlayer.StarterPlayerScripts.SeaSwim')
table.insert(PATCHES, { path = 'ReplicatedStorage.ElysiumTheme', hunks = { { [=[
-- The world tone as a function:]=], [=[
-- [ElysiumDiving] the four waters: fog = what the eye loses itself in, tint = what the water does to colour, shaft = light from above
UI.Dive = {
	Bands = {
		{ fog = hex("#3F9A97"), tint = hex("#C6E4DC"), shaft = hex("#CFEDE4") },
		{ fog = hex("#1F6C84"), tint = hex("#9CC6CE"), shaft = hex("#A6D0D8") },
		{ fog = hex("#1F5676"), tint = hex("#7F9FB0"), shaft = hex("#7FA6B8") },
		{ fog = hex("#20425C"), tint = hex("#7E97A8"), shaft = hex("#4F6E84") },
	},
	Water = { -- the open sea, by region: four tones from the light above to the dark below, its shafts of light, what drifts in it, rays = how strongly those shafts show; deep = where the day ends, in every sea
		orchard = { tones = { hex("#dfe0b4"), hex("#a6bf98"), hex("#648f7a"), hex("#3a6358") }, shaft = hex("#fff6c4"), mote = hex("#fff7cf"), rays = 0.7 },
		reefs = { tones = { hex("#c6e6da"), hex("#78b7b2"), hex("#3c7f89"), hex("#1a4858") }, shaft = hex("#ffffff"), mote = hex("#ffffff"), rays = 1 },
		storm = { tones = { hex("#8a91ac"), hex("#585f80"), hex("#323852"), hex("#181d33") }, shaft = hex("#c8c6ec"), mote = hex("#e8e6d0"), rays = 0.45 },
		north = { tones = { hex("#d9e6e4"), hex("#9db8bd"), hex("#5b808a"), hex("#2d4f5b") }, shaft = hex("#ffffff"), mote = hex("#ffffff"), rays = 0.3 },
		south = { tones = { hex("#5f9c8f"), hex("#2f6660"), hex("#173f3e"), hex("#0a2222") }, shaft = hex("#a8d8c0"), mote = hex("#e6ffb0"), rays = 0.6 },
		cradle = { tones = { hex("#cfc09a"), hex("#968a68"), hex("#585a48"), hex("#2c352f") }, shaft = hex("#fff0c8"), mote = hex("#e8d9bb"), rays = 0.6 },
		sunless = { tones = { hex("#39505a"), hex("#22363f"), hex("#12222a"), hex("#080f14") }, shaft = hex("#9fb4bc"), mote = hex("#f7f3c0"), rays = 0.3 },
		bay = { tones = { hex("#d8e2c2"), hex("#a5bf9f"), hex("#6b8f7b"), hex("#456a5d") }, shaft = hex("#fffbd8"), mote = hex("#fff7cf"), rays = 0.7 },
		deep = { tones = { hex("#1c3346"), hex("#102132"), hex("#081320"), hex("#030810") }, shaft = hex("#4F6E84"), mote = hex("#ffe7a0"), rays = 0.3 },
	},
	Glint = { tubes_amber = hex("#FFC27A"), tubes_sea = hex("#9CF5E2"), lilies = hex("#F4E3B4") }, -- small lights on what grows in the dark
	Growth = { -- corals and sea fans, by region: soft, as if seen through milk
		orchard = { hex("#D3BC8E"), hex("#ABB996"), hex("#DFD6C1"), hex("#C39780"), hex("#A499B2") },
		reefs = { hex("#D5A8A7"), hex("#E1B89E"), hex("#B0A2C3"), hex("#A1C4B8"), hex("#E1D6C1"), hex("#8FA8C1"), hex("#C88A97") },
		storm = { hex("#9997B2"), hex("#B9B1C4"), hex("#8EA2AD"), hex("#C4BAB0") },
		north = { hex("#D5DCD9"), hex("#B3C6CB"), hex("#C8B7C0"), hex("#DDD3BB") },
		south = { hex("#8FB29F"), hex("#BBBB89"), hex("#7D999C"), hex("#C8A889") },
		cradle = { hex("#CDB896"), hex("#AFA18C"), hex("#BB9688"), hex("#DAD1BB") },
		bay = { hex("#D3C29F"), hex("#ADBE9F"), hex("#DFD8C4"), hex("#C1A496") },
		sunless = { hex("#9BA7A8"), hex("#A59BAA"), hex("#B7B2A5") },
	},
	Breath = hex("#BFE9F0"), Low = hex("#C98F86"), Cold = hex("#8FB4C6"),
	Lamp = hex("#FFB45E"), Iron = hex("#2C2926"), LampCast = hex("#FF8F45"), Eyes = hex("#9CC6D8"), Glass = hex("#5A1512"), Bladder = hex("#A38B6A"), Bubble = hex("#D8F0F0"), Mote = hex("#A9C6BB"), Ink = hex("#10141B"),
	Life = { Glow = { hex("#63F0DD"), hex("#A98CFF"), hex("#FF86A8") }, Fish = hex("#B9CDCA"), Shoals = { straw = hex("#D9C98C"), olive = hex("#8D9568"), steel = hex("#AEB6CC"), slate = hex("#6A7090"), ice = hex("#E3EBE6"), stone = hex("#8FA09C"), amber = hex("#EDB26A"), coral = hex("#D9805A"), gold = hex("#DDB65E"), umber = hex("#8F7A4A"), sand = hex("#DCC796"), silver = hex("#D6DED2") }, Deep = hex("#12303F") }, -- cold or the reef's own colours, never gold
	Weed = { hex("#4A5638"), hex("#5B5A34"), hex("#3B4A3C") },
	Floor = { orchard = hex("#7C7660"), storm = hex("#4D5558"), north = hex("#7E8C8C"), reefs = hex("#B0A98E"), south = hex("#54566A"), cradle = hex("#75766A"), bay = hex("#77786A") },
	Land = { -- the open sea's ground, from shadow to light; night = where no daylight comes
		orchard = { hex("#6F6C4C"), hex("#918D65"), hex("#B4AE86"), hex("#D6CDA6") }, storm = { hex("#2C2F42"), hex("#484D64"), hex("#6B7088"), hex("#9A9FB2") }, sunless = { hex("#2B3236"), hex("#454D50"), hex("#666D6C"), hex("#8E9289") },
		north = { hex("#5A6B70"), hex("#82979A"), hex("#ABBCB8"), hex("#DBE4DC") }, reefs = { hex("#83795E"), hex("#ACA07E"), hex("#CFC4A0"), hex("#EBE2C0") }, south = { hex("#4A4A34"), hex("#77704A"), hex("#A89A66"), hex("#D6C68E") },
		cradle = { hex("#5C5244"), hex("#837459"), hex("#AA9A79"), hex("#CFC1A1") }, bay = { hex("#55583A"), hex("#7F8258"), hex("#A9A87E"), hex("#CFCAA4") }, night = { hex("#22303A"), hex("#364650"), hex("#566870"), hex("#7F9294") },
	},
	Finds = {
		Clay = hex("#A2745A"), Rust = hex("#6B5A4E"), Oak = hex("#3A3029"), Copper = hex("#6F9A86"), Bronze = hex("#8A7A52"), Silver = hex("#A9ABA6"),
		Red = hex("#8E3B3A"), Shell = hex("#B8AE9C"), DarkShell = hex("#3C4148"), Glass = hex("#8FB4C6"), Lapis = hex("#2F4F86"), Bone = hex("#C9BFA6"),
	},
}

-- The world tone as a function:]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ItemData', hunks = { { [=[

-- What a new Ringbearer starts with.]=], [=[

-- [ElysiumDiving] what the seabed gives and what a diver wears (ReplicatedStorage.Diving.DiveItems)
do
	local set = script.Parent:WaitForChild("Diving", 5)
	local m = set and set:FindFirstChild("DiveItems")
	if m then
		local ok, D = pcall(require, m)
		if ok and type(D) == "table" then
			for id, def in pairs(D.Items) do Items[id] = def end
		end
	end
end -- [ElysiumDiving] end

-- What a new Ringbearer starts with.]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ControlsData', hunks = { { [=[
	{
		name = "World",
]=], [=[
	{ -- [ElysiumDiving]
		name = "Swimming and diving",
		{ text = "Swim where you look", kb = { K.W, K.A, K.S, K.D }, pad = { "Left stick" } },
		{ text = "Up; out of the water at a ledge or a ship's side", kb = { K.Space }, pad = { K.ButtonA } },
		{ text = "Down: a duck dive from the surface", kb = { K.C }, pad = { K.ButtonB } },
		{ text = "Strong strokes, which use breath", kb = { K.LeftControl }, pad = { K.ButtonL3 } },
		{ text = "Kick: one burst of speed", kb = { K.Q }, pad = { K.ButtonX } },
	}, -- [ElysiumDiving] end
	{
		name = "World",
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Locomotion', hunks = { { [=[
	-- parkour: the pose of the move takes the whole body, eased in and out ----------
]=], [=[
	-- [ElysiumDiving] in the water the whole body swims; the root itself is tilted by DiveClient
	local sw = type(opts) == "table" and opts.swim or nil
	st.swW = math.clamp((st.swW or 0) + (sw and dt / 0.22 or -dt / 0.3), 0, 1)
	if sw then st.swPose = sw end
	if st.swW > 0 and st.swPose then
		local w = smooth(st.swW)
		toward(pose, st.swPose, w)
		dashDrop *= 1 - w
		full = math.max(full, w)
	end -- [ElysiumDiving] end

	-- parkour: the pose of the move takes the whole body, eased in and out ----------
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Craft.RecipeConfig', hunks = { { [=[
R.SmithingCategoryOrder = {]=], [=[
-- [ElysiumDiving] diver's kit (ReplicatedStorage.Diving.DiveItems)
do
	local set = game:GetService("ReplicatedStorage"):WaitForChild("Diving", 5)
	if set then
		for _, row in ipairs(require(set:WaitForChild("DiveItems")).Recipes) do table.insert(R.Crafting, row) end
		table.insert(R.CraftingCategoryOrder, "Diving")
	end
end -- [ElysiumDiving] end
R.SmithingCategoryOrder = {]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Craft.CraftData', hunks = { { [=[
function D.extend(ext) table.insert(D.extensions, ext) end
]=], [=[
function D.extend(ext) table.insert(D.extensions, ext) end
-- [ElysiumDiving] what divers bring up is sold on the market
do
	local set = game:GetService("ReplicatedStorage"):WaitForChild("Diving", 5)
	if set then
		local dive = require(set:WaitForChild("DiveItems"))
		D.extend({ guide = function(id) return dive.Value[id] end, category = function(id) return dive.Value[id] and "material" or nil end })
	end
end -- [ElysiumDiving] end
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Craft.Recipes', hunks = { { [=[
for _, e in ipairs(R.Crafting) do gradedBase[e.output] = true end]=], [=[
for _, e in ipairs(R.Crafting) do if e.graded ~= false then gradedBase[e.output] = true end end -- [ElysiumDiving] a row may say it is not graded]=] }, { [=[
outputQty = e.qty or 1, graded = true,]=], [=[
outputQty = e.qty or 1, graded = e.graded ~= false, -- [ElysiumDiving]]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.GameServer', hunks = { { [=[
WaitForChild("StyleService")).init({ current = current, notify = notify })
]=], [=[
WaitForChild("StyleService")).init({ current = current, notify = notify })
-- [ElysiumDiving] swimming and diving: breath, cold, finds, diver's kit
local DIVE = require(game:GetService("ServerScriptService"):WaitForChild("DiveService"))
DIVE.init({ current = current, notify = notify, carry = carry }) -- [ElysiumDiving] end
]=] }, { [=[
	if EQUIP.handles(def) then EQUIP.use(player, list, i) return end -- [ElysiumEquip]
]=], [=[
	if EQUIP.handles(def) then EQUIP.use(player, list, i) return end -- [ElysiumEquip]
	if DIVE.handles(def) then DIVE.use(player, list, i) return end -- [ElysiumDiving]
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.LootService', hunks = { { [=[
	local spot = hit and hit.Position or position
]=], [=[
	local spot = hit and hit.Position or position
	if not hit then -- [ElysiumDiving] open water has no floor to hit: a drowned pack sinks to the sea bed, or as far as it goes
		local dive = game:GetService("ServerScriptService"):FindFirstChild("DiveService")
		if dive then spot = (require(dive) :: any).sink(position) end
	end -- [ElysiumDiving] end
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.CombatServer', hunks = { { [=[
	local top = 2.2
]=], [=[
	local top = 2.2
	if target.char:GetAttribute("Swim") then -- [ElysiumDiving] a swimmer is met where the body lies
		local up = target.root.CFrame.UpVector
		return pos - up * 2.7 * s, pos + up * top * s, 1.0 * s + 0.35
	end -- [ElysiumDiving] end
]=] }, { [=[
	if not f.player then return 0 end
	local late = ]=], [=[
	if not f.player or f.char:GetAttribute("Swim") then return 0 end -- [ElysiumDiving] nobody falls in the water
	local late = ]=] }, { [=[
function attack(f, kind)
]=], [=[
function attack(f, kind)
	local swim = f.char:GetAttribute("Swim") -- [ElysiumDiving] "top": both arms keep the head up; "under": light blows only, slower
	if swim and (swim == "top" or kind ~= "Light") then return false end -- [ElysiumDiving] end
]=] }, { [=[
		if inAir and set.Air then
]=], [=[
		if not swim and inAir and set.Air then -- [ElysiumDiving]
]=] }, { [=[
		elseif t <= (f.dashAttackUntil or 0) or (f.sprinting and flatSpeed(f) >= ACFG.Input.SprintAttackSpeed) then
]=], [=[
		elseif not swim and (t <= (f.dashAttackUntil or 0) or (f.sprinting and flatSpeed(f) >= ACFG.Input.SprintAttackSpeed)) then -- [ElysiumDiving]
]=] }, { [=[
	rate = math.clamp(rate, 0.6, range and move.f[1] / range.startup[1] or 1.25)
]=], [=[
	rate = math.clamp(rate, 0.6, range and move.f[1] / range.startup[1] or 1.25)
	if swim then rate *= 0.72 end -- [ElysiumDiving] DiveConfig.Fight.Rate
]=] }, { [=[
function dodge(f, fwd, side)
]=], [=[
function dodge(f, fwd, side)
	if f.char:GetAttribute("Swim") then return false end -- [ElysiumDiving] the water has its own burst
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[
-- Test hook: ServerStorage.AdminDebug]=], [=[
-- [ElysiumDiving] dive sites, finds, breath and the leviathans' hold on their places
handlers.Dive = function(player, op, args)
	local hook = ServerStorage:FindFirstChild("DiveAdmin")
	if not hook then return { ok = false, msg = "Diving is not installed." } end
	if type(op) ~= "string" then return { ok = false, msg = "Unknown diving tool." } end
	return hook:Invoke(op, player, args)
end -- [ElysiumDiving] end

-- Test hook: ServerStorage.AdminDebug]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.AdminClient', hunks = { { [=[
	end -- [ElysiumLore] end
]=], [=[
	end -- [ElysiumLore] end
	-- [ElysiumDiving] every site of DiveSites and every kind of find is listed here by itself
	local okDive, dives = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("Diving")) end)
	if okDive and dives then
		local dt = addTab("Diving", 11)
		local dl = scroller(dt, { Size = UDim2.fromScale(1, 1) })
		row(dl, "Diver's kit", nil, "LAMP, OIL, HOOK, SKINS, STONES, BLADDERS, GREASE, LUNGWORT", { { text = "Give", variant = "primary", onClick = function() call("Dive", "kit") end } }, 1)
		row(dl, "Breath", nil, "SET YOUR BREATH", { { text = "Full", width = 70, onClick = function() call("Dive", "breath", 1) end }, { text = "Low", width = 70, onClick = function() call("Dive", "breath", 0.2) end } }, 2)
		row(dl, "Cold", nil, "SET HOW COLD YOU ARE", { { text = "Warm", width = 70, onClick = function() call("Dive", "cold", 0) end }, { text = "Numb", width = 70, onClick = function() call("Dive", "cold", 0.8) end } }, 3)
		row(dl, "Finds", nil, "EVERY FIND BACK IN ITS PLACE", { { text = "Renew", onClick = function() call("Dive", "finds") end } }, 4)
		row(dl, "Moray", nil, "A BURROW AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "eel") end } }, 5)
		row(dl, "Glowing fish and jellyfish", nil, "A SCHOOL AND THREE JELLYFISH AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "life") end } }, 6)
		local beasts = {}
		for kind in pairs(dives.Config.Beasts.Kinds) do table.insert(beasts, { text = kind:sub(1, 1):upper() .. kind:sub(2), width = 70, onClick = function() call("Dive", "beast", kind) end }) end
		table.sort(beasts, function(a, b) return a.text < b.text end)
		row(dl, "Large sea animals", nil, "ONE GOES ROUND AHEAD OF YOU", beasts, 7)
		row(dl, "The leviathan of a held place", nil, "SHE HEARS YOU · GO TO A PLACE THAT IS HELD FIRST", { { text = "Listens", width = 80, onClick = function() call("Dive", "heed", 0.5) end }, { text = "Comes", width = 70, onClick = function() call("Dive", "heed", 1) end } }, 9)
		local films = { { text = "All, 5 min", width = 90, onClick = function() call("Dive", "film", "all") end } }
		row(dl, "Film the places under the sea", nil, "13 SECONDS EACH · FRAME RATES IN THE OUTPUT · BACKSPACE STOPS", films, 8)
		for i, place in ipairs(dives.Places.List) do
			row(dl, place.name, nil, ("PLACE %s · %d STUDS DOWN"):format(place.id, -place.y), {
				{ text = "Go", width = 56, onClick = function() call("Dive", "place", place.id) end },
				{ text = "Film", width = 64, onClick = function() call("Dive", "film", place.id) end },
			}, 100 + i)
		end
		local swimmers = {}
		for kind, moves in pairs(dives.Animals) do table.insert(swimmers, { kind, moves.called }) end
		table.sort(swimmers, function(a, b) return a[2] < b[2] end)
		for i, s in ipairs(swimmers) do
			row(dl, s[2], nil, "SEA ANIMAL · SWIMS AND STRIKES AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "animal", s[1]) end } }, 130 + i)
		end
		for i, site in ipairs(dives.Sites.Sites) do
			local buttons = {
				{ text = "Above", width = 70, onClick = function() call("Dive", "site", site.id) end },
				{ text = "Floor", width = 70, onClick = function() call("Dive", "floor", site.id) end },
			}
			if site.guard then
				table.insert(buttons, { text = "Slain", width = 64, onClick = function() call("Dive", "guard", { kind = site.guard, how = "slain" }) end })
				table.insert(buttons, { text = "Let go", width = 70, onClick = function() call("Dive", "guard", { kind = site.guard, how = "letgo" }) end })
				table.insert(buttons, { text = "Hold", width = 64, onClick = function() call("Dive", "guard", { kind = site.guard, how = "hold" }) end })
			end
			row(dl, site.name, nil, ("%d STUDS DOWN%s"):format(-site.floor, site.guard and (" · HELD BY " .. string.upper(site.guard)) or ""), buttons, 10 + i)
		end
		local kinds = {}
		for id in pairs(dives.Sites.Kinds) do table.insert(kinds, id) end
		table.sort(kinds)
		for i, id in ipairs(kinds) do
			row(dl, "Dive find: " .. dives.Sites.Kinds[id].name, nil, "LIES AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "find", id) end } }, 40 + i)
		end
		for i, id in ipairs({ "orchard", "storm", "north", "reefs", "south", "cradle", "bay", "sunless" }) do
			row(dl, "Open sea: " .. id, nil, "ANY SPOT OF THAT SEA, BY LOT", { { text = "Go", width = 56, onClick = function() call("Dive", "sea", id) end } }, 160 + i)
		end
		local pieces = {}
		for id in pairs(dives.Ground and dives.Ground.Wide or {}) do table.insert(pieces, id) end
		table.sort(pieces)
		for i, id in ipairs(pieces) do
			row(dl, "Sea floor: " .. id:gsub("_", " "), nil, "STANDS OR LIVES ON THE GROUND AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "piece", id) end } }, 170 + i)
		end
	end -- [ElysiumDiving] end
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.CombatClient', hunks = { { [=[
local PARKOUR = ReplicatedStorage:FindFirstChild("Parkour") and require(ReplicatedStorage.Parkour) -- optional: momentum moves
]=], [=[
local PARKOUR = ReplicatedStorage:FindFirstChild("Parkour") and require(ReplicatedStorage.Parkour) -- optional: momentum moves
local DIVE = ReplicatedStorage:FindFirstChild("Diving") and require(ReplicatedStorage.Diving:WaitForChild("DiveClient")) -- [ElysiumDiving] how swimmers look
]=] }, { [=[
		local moveW = 1 - r.fullW
]=], [=[
		local moveW = 1 - r.fullW
		-- [ElysiumDiving] a blow under water: the swimming body gives arms and chest back to the weapon, the legs only for a kick
		r.waterW = math.clamp((r.waterW or 0) + (r.locoOpts.swim and r.play and not riding and dt / 0.12 or -dt / 0.2), 0, 1)
		local dryW = r.waterW * r.waterW * (3 - 2 * r.waterW) -- [ElysiumDiving] end
]=] }, { [=[
				local cw = mp and r.legW * combatW or 1
]=], [=[
				local cw = mp and r.legW * (src and LEG_BLOWS[src] and math.max(combatW, dryW) or combatW) or 1 -- [ElysiumDiving]
]=] }, { [=[
				local cw = combatW
]=], [=[
				local cw = math.max(combatW, dryW) -- [ElysiumDiving]
]=] }, { [=[
((riding and key == "R") and 1 or upperMove)
]=], [=[
((riding and key == "R") and 1 or upperMove) * (1 - dryW) -- [ElysiumDiving]
]=] }, { [=[
 and (weights.full or 0) < 0.5
]=], [=[
 and ((weights.full or 0) < 0.5 or dryW > 0.5) -- [ElysiumDiving]
]=] }, { [=[
		if LOCO.skirt then LOCO.skirt(char, r.joints, dt) end]=], [=[
		if DIVE and DIVE.plant and root then DIVE.plant(char, root, r.joints, r.loco, dt) end -- [ElysiumDiving]
		if LOCO.skirt then LOCO.skirt(char, r.joints, dt) end]=] }, { [=[
char:GetAttribute("Parkour") opts.lean = char:GetAttribute("TraverseLean")
]=], [=[
char:GetAttribute("Parkour") opts.lean = char:GetAttribute("TraverseLean")
			opts.swim = DIVE and DIVE.pose(char, root, dt) or nil -- [ElysiumDiving]
]=] } } })
local MARK = "[ElysiumDiving]"
local ServerStorage = game:GetService("ServerStorage")
local report = {}
local function log(s) table.insert(report, s) print("[DivingUndo] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local backup = ServerStorage:FindFirstChild("DivingInstallBackup")
assert(backup, "no DivingInstallBackup: this set is not installed here")
-- What a hunk adds beside its anchor. Other threads write between the two, so a piece is known by itself and not by its neighbour.
local function own(a, r)
	local piece = r
	if #r > #a and r:sub(1, #a) == a then piece = r:sub(#a + 1) elseif #r > #a and r:sub(-#a) == a then piece = r:sub(1, #r - #a) end
	return string.find(piece, MARK, 1, true) and piece or r
end
-- a piece that another thread has rewritten since: from its first line to its end mark
local function rewritten(src, piece)
	for _, first in ipairs({ [=[
	if target.char:GetAttribute("Swim") then -- [ElysiumDiving] a swimmer is met where the body lies
]=] }) do
		local at = piece:sub(1, #first) == first and string.find(src, first, 1, true)
		local _, last = string.find(src, MARK .. " end\n", at or 1, true)
		if at and last then return at, last end
	end
	return nil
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
				if at then
					src = src:sub(1, at - 1) .. src:sub(at + #piece)
				else
					local from, last = rewritten(src, own(a, r))
					if from then src = src:sub(1, from - 1) .. src:sub(last + 1) end
				end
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
backup:Destroy()
local rv = ServerStorage:FindFirstChild("DivingInstallReport") or Instance.new("StringValue")
rv.Name = "DivingInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. " undone\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[DivingUndo] done")

