-- the real AbilityClient and AbilityFX on the stand-in client: keys, slots, every message the server sends, and a sheet of the signs
MODS.ItemData = function() return { Items = {} } end
MODS.QualityService = function() return { GetLevel = function() return LEVEL or 3 end } end
MODS.ObjectPool = function() return POOLSRC end
SERVICES.Lighting, SERVICES.Debris = make("Lighting"), { AddItem = function() end }
local ears = "Camera"
SERVICES.SoundService = { SetListener = function(_, t) ears = t.Name end }
SERVICES.ContextActionService.BindAction = function() end
rawset(UIS, "IsGamepadButtonDown", function() return TRIGGER == true end)
rawset(UIS, "WindowFocusReleased", signal())
rawset(Workspace, "GetServerTimeNow", function() return os.clock() end)
rawset(Workspace, "Gravity", 196)
rawset(Camera, "p", { Name = "Camera", CFrame = CFrame.new(Vector3.new(0, 5, 10)), ViewportSize = VIEW, CameraType = Enum.CameraType.Custom })
for _, m in ipairs({ "SetStateEnabled", "ChangeState" }) do rawset(Hum, m, function(_, _, on) Hum.attr[m] = on end) end
Hum.Sit = false
local head = make("Part", "Head") head.Parent = Char
Root.AssemblyLinearVelocity, Root.LocalTransparencyModifier, head.LocalTransparencyModifier = Vector3.zero, 0, 0
local realNew = Instance.new
Instance.new = function(c) local i = realNew(c)
	if c == "ParticleEmitter" then rawset(i, "Emit", function() end) elseif c == "Trail" then rawset(i, "Clear", function() end) elseif c == "Part" then i.LocalTransparencyModifier = 0 end
	return i end
local failed, passed = 0, 0
local function expect(name, ok) if ok then passed += 1 else failed += 1 print("FAIL " .. name) end end
local sent = {}
local remote, combat = make("RemoteEvent"), make("RemoteEvent")
rawset(remote, "FireServer", function(_, ...) table.insert(sent, { ... }) end)
RS.AbilityRemote, RS.CombatRemote = remote, combat
local other = make("Model", "Foe") local oroot = make("Part", "HumanoidRootPart") oroot.CFrame, oroot.Position = CFrame.new(Vector3.new(0, 0, -20)), Vector3.new(0, 0, -20) oroot.LocalTransparencyModifier = 0 oroot.Parent = other make("Part", "Head").Parent = other
other.Parent, Char.Parent = Workspace, Workspace
local foe = make("Player", "Foe") rawset(foe, "Character", other)
SERVICES.Players.GetPlayers = function() return { Player, foe } end
local UI = require({ __mod = "ElysiumUI" })
local Deck, C, FX = require({ __mod = "AbilityDeck" }), require({ __mod = "ProgressionConfig" }), require({ __mod = "AbilityFX" })
Char:SetAttribute("MaxMana", 100) Char:SetAttribute("Mana", 60) Char:SetAttribute("Resolve", 90)
Player:SetAttribute("CharacterName", "Kaelen Vey")
for i, id in ipairs({ "EmberBolt", "TongueOfFire", "Clap", "StaticStep" }) do Player:SetAttribute("Slot" .. i, id) end
MODS.AbilityClient({ Parent = make("Folder"), Name = "AbilityClient" })
local listOn = true
SERVICES.StarterGui = { GetCoreGuiEnabled = function() return listOn end, SetCoreGuiEnabled = function(_, _, on) listOn = on end }
MODS.CardKeyClient({ Parent = make("Folder"), Name = "CardKeyClient" })
run(0.3)
local function hand(name, state, slot) return bound[name .. slot].f(name .. slot, Enum.UserInputState[state]) end
-- keys
expect("a key is taken", hand("Ability", "Begin", 1).Name == "Sink")
expect("hold is sent", #sent == 1 and sent[1][1] == "hold" and sent[1][2] == 1)
run(0.4) hand("Ability", "End", 1)
expect("release is sent", #sent == 2 and sent[2][1] == "release")
expect("an empty slot lets the key pass", hand("Ability", "Begin", 5).Name == "Pass" and #sent == 2)
expect("Mend keeps its key", Player:GetAttribute("SupportSlot") == nil)
Player:SetAttribute("Slot5", "HotEdge") run(0.1)
expect("a support ability takes the key", Player:GetAttribute("SupportSlot") == "HotEdge" and hand("Ability", "Begin", 5).Name == "Sink") hand("Ability", "End", 5)
expect("a pad button alone passes", hand("AbilityPad", "Begin", 1).Name == "Pass")
TRIGGER = true expect("with the trigger it casts", hand("AbilityPad", "Begin", 1).Name == "Sink" and hand("AbilityPad", "End", 1).Name == "Sink") TRIGGER = false
expect("the release of an unused pad button passes", hand("AbilityPad", "End", 2).Name == "Pass")
UI.setOverlay("Test", true) expect("a window has the keys", hand("Ability", "Begin", 2).Name == "Pass") UI.setOverlay("Test", false)
Hum.Sit = true expect("not in the saddle", hand("Ability", "Begin", 2).Name == "Pass") Hum.Sit = false
Player:SetAttribute("CD_TongueOfFire", os.clock() + 7.4)
-- the cards you use yourself: nothing without one, then a row, a tap uses, holding steps on
local function cardKey(state) return bound.CardKey.f("CardKey", Enum.UserInputState[state]) end
expect("without such a card the key passes, the player list stays", cardKey("Begin").Name == "Pass" and listOn)
for _, id in ipairs({ "TheCloakStays", "PocketFullOfKnives", "CleanSlate" }) do Player:SetAttribute("Card" .. id, true) end
Player:SetAttribute("Left_PocketFullOfKnives", 2) Player:SetAttribute("CD_CleanSlate", os.clock() + 12) run(0.2)
expect("with one the key is the card's", not listOn)
local before = #sent cardKey("Begin") run(0.1) cardKey("End") expect("a tap uses the chosen card", #sent == before + 1 and sent[#sent][1] == "card")
local first = sent[#sent][2] cardKey("Begin") run(0.4) cardKey("End") expect("holding uses nothing", #sent == before + 1)
run(0.1) cardKey("Begin") run(0.1) cardKey("End") expect("but steps to the next one", sent[#sent][2] ~= first or sent[#sent][1] ~= "card" or #sent == before + 1)
-- False Seal: another spell key halfway changes the spell, without letting go of the first
Player:SetAttribute("CD_TongueOfFire", nil) Player:SetAttribute("CardFalseSeal", true) hand("Ability", "Begin", 1) run(0.45) before = #sent hand("Ability", "Begin", 2)
expect("False Seal sends only the new spell", #sent == before + 1 and sent[#sent][1] == "hold" and sent[#sent][2] == 2) hand("Ability", "End", 2) Player:SetAttribute("CardFalseSeal", nil)
Player:SetAttribute("CD_TongueOfFire", os.clock() + 7.4)
hand("Ability", "Begin", 1) run(0.5)
shot("ability-hud")
hand("Ability", "End", 1)
-- every message, for every ability, at every level: nothing may fail and nothing may stay
for level = 0, 3 do
	LEVEL = level
	for _, def in ipairs(Deck.List) do
		local id = def.id
		for _, shape in ipairs({ "bolt", "around", "cone", "line", "spot" }) do
			remote.OnClientEvent:Fire("Charge", { char = other, id = id, held = 0 })
			run(0.1)
			local d = { char = other, id = id, answer = def.answer, time = 0.4, shape = shape, r = 4, long = 10, arc = 0.6, dir = Vector3.new(0, 0, -1), n = 2, gap = 0.2 }
			if shape == "bolt" then d.target = Char elseif shape == "spot" then d.at = Vector3.new(2, 0, 2) end
			remote.OnClientEvent:Fire("Sign", d) run(0.2)
			remote.OnClientEvent:Fire("Land", d)
			if level == 1 and shape == "cone" then remote.OnClientEvent:Fire("Drop", d) end
		end
	end
	-- cards that act like an ability have no entry in the deck of abilities
	for _, id in ipairs({ "Counterweight", "FireWater", "ComeBackHere", "TheCalm" }) do
		for _, s in ipairs({ { shape = "around", r = 9 }, { shape = "spot", at = Vector3.new(2, 0, 2), r = 3 }, { shape = "bolt", target = Char, fly = true }, { shape = "bolt", at = Vector3.new(2, 0, 2), r = 1.5, fly = true } }) do
			s.char, s.id, s.answer, s.time = other, id, "R", 0.3
			remote.OnClientEvent:Fire("Sign", s) run(0.1) remote.OnClientEvent:Fire("Land", s)
		end
		remote.OnClientEvent:Fire("Zone", { id = id, at = Vector3.zero, radius = 4, time = 1 }) remote.OnClientEvent:Fire("Unzone", { id = id, at = Vector3.zero })
	end
	remote.OnClientEvent:Fire("Tether", { char = other, target = Char, time = 0.5 }) remote.OnClientEvent:Fire("Smoke", { char = other, at = Vector3.zero, radius = 5, time = 0.5 })
	remote.OnClientEvent:Fire("Zone", { id = "SeaWall", at = Vector3.zero, radius = 2, time = 1, width = 12, dir = Vector3.new(1, 0, 0) })
	remote.OnClientEvent:Fire("Zone", { id = "Kiln", on = other, radius = 6, time = 1 })
	remote.OnClientEvent:Fire("Crawl", { id = "SeaWall", at = Vector3.new(1, 0, 0) })
	remote.OnClientEvent:Fire("Spark", { id = "Fork", target = other, n = 3 })
	remote.OnClientEvent:Fire("Blink", { char = other, from = Vector3.zero, to = Vector3.new(4, 0, 0) })
	remote.OnClientEvent:Fire("Parried", { char = other, by = Char, id = "EmberBolt" })
	remote.OnClientEvent:Fire("Mended", { char = other, target = Char })
	run(0.3)
	expect("never more than the cap", FX.stats().active <= 40)
	for _ = 1, 40 do run(0.1) end
	expect("nothing stays, level " .. level .. ": " .. FX.stats().active, FX.stats().active == 0)
end
-- being moved
remote.OnClientEvent:Fire("Move", { dir = Vector3.new(1, 0, 0), dist = 12, time = 0.4, up = 24 })
expect("up", Root.AssemblyLinearVelocity.Y == 24)
for _ = 1, 8 do run(0.1) end
expect("12 studs along: " .. Root.CFrame.Position.X, math.abs(Root.CFrame.Position.X - 12) < 0.01)
-- what lies on you
Char:SetAttribute("Deaf", true) expect("deaf", ears == "CFrame") Char:SetAttribute("Deaf", nil) expect("hears again", ears == "Camera")
Char:SetAttribute("NoJump", true) expect("no jump", Hum.attr.SetStateEnabled == false) Char:SetAttribute("NoJump", nil) expect("jumps again", Hum.attr.SetStateEnabled == true)
Char:SetAttribute("Colourless", 1) expect("grey", SERVICES.Lighting:FindFirstChild("AbilityColourless") ~= nil) Char:SetAttribute("Colourless", nil) run(1) expect("colours again", SERVICES.Lighting:FindFirstChild("AbilityColourless") == nil)
other:SetAttribute("Veil", 15) for _ = 1, 4 do run(0.1) end expect("veiled from afar", oroot.LocalTransparencyModifier == 1)
other:SetAttribute("Veil", 40) for _ = 1, 4 do run(0.1) end expect("seen from near", oroot.LocalTransparencyModifier == 0) other:SetAttribute("Veil", nil)
for _, m in ipairs({ "Named", "BloodMark", "Bud", "Stubborn", "Mirror", "Borrowed" }) do other:SetAttribute(m, true) end run(0.3)
for _, m in ipairs({ "Named", "BloodMark", "Bud", "Stubborn", "Mirror", "Borrowed" }) do other:SetAttribute(m, nil) end
Char:SetAttribute("Foresight", true) oroot.CFrame, oroot.Position = CFrame.new(Vector3.new(12, 0, -6)), Vector3.new(12, 0, -6)
combat.OnClientEvent:Fire("Swing", other, "Katana", "Light", 1, 0.4) expect("a line under a swing", FX.stats().active == 1) run(0.5) run(0.1)
expect("gone after it", FX.stats().active == 0)
-- what perk cards show (CardClient)
MODS.Parkour = function() return { Local = { busy = false } } end
local cardRemote = make("RemoteEvent") RS.CardRemote = cardRemote
local beats = {} SERVICES.RunService.Heartbeat = { Connect = function(_, fn) local c = {} c.Disconnect = function() beats[c] = nil end beats[c] = fn return c end }
rawset(other, "AncestryChanged", signal()) rawset(Hum, "StateChanged", signal()) rawset(Hum, "FloorMaterial", Enum.Material.Air) rawset(Hum, "Jump", true) rawset(UIS, "IsKeyDown", function() return false end)
Root.CFrame = setmetatable({ LookVector = Vector3.new(0, 0, -1), RightVector = Vector3.new(1, 0, 0) }, { __index = Root.CFrame }) oroot.CFrame = Root.CFrame
MODS.CardClient({ Parent = make("Folder"), Name = "CardClient" })
run(0.1)
local sight for _, k in ipairs(Workspace:GetChildren()) do if k.p.Name == "CardSight" then sight = k end end
local function count(class) local n = 0 for _, k in ipairs(sight:GetChildren()) do if k.ClassName == class and (class ~= "Highlight" or k.Enabled) then n += 1 end end return n end
local function card(kind, d) cardRemote.OnClientEvent:Fire(kind, d) run(0.1) end
card("See", { what = "LoudHeart", list = { other } }) card("See", { what = "WarmShapes", list = { other } }) expect("one outline for two cards", count("Highlight") == 1)
card("See", { what = "LoudHeart", list = {} }) expect("it stays for the other", count("Highlight") == 1) card("See", { what = "WarmShapes", list = {} }) expect("and goes", count("Highlight") == 0)
local many = {} for i = 1, 20 do many[i] = make("Model", "M") many[i].Parent = Workspace end card("See", { what = "WarmShapes", list = many }) expect("twelve at most", count("Highlight") == 12) card("See", { what = "WarmShapes", list = {} }) expect("put away", count("Highlight") == 0)
local made = 0 local was = Instance.new Instance.new = function(c) local i = was(c) if c == "Sound" then made += 1 i.Ended = signal() rawset(i, "Play", function() end) i.Ended.Once = function() end end return i end
card("See", { what = "Canary", list = { other } }) card("See", { what = "Canary", list = { other, many[1] } }) expect("one tone, not one for each step", made == 1) card("See", { what = "Canary", list = {} }) card("See", { what = "Canary", list = { other } }) expect("a new one when it comes again", made == 2)
foe:SetAttribute("Slot1", "EmberBolt") foe:SetAttribute("Slot2", "Clap") foe:SetAttribute("CD_Clap", os.clock() + 100)
other:SetAttribute("Resolve", 40) other:SetAttribute("MaxResolve", 80) other:SetAttribute("Poise", 100) other:SetAttribute("MaxPoise", 100)
card("Bars", { char = other, on = true }) card("Skills", { char = other, player = foe, on = true }) other:SetAttribute("Ability", "TongueOfFire") card("Named", { char = other, id = "TongueOfFire" })
expect("one board for all three", count("BillboardGui") == 1)
local words = {} for _, k in ipairs(sight:GetChildren()) do if k.ClassName == "BillboardGui" then for _, l in ipairs(k:GetChildren()) do if l.ClassName == "TextLabel" and l.Visible then table.insert(words, l.Text) end end end end
expect("the name and what is ready: " .. table.concat(words, " / "), words[1] == Deck.ById.TongueOfFire.name and words[2] == "Ready: " .. Deck.ById.EmberBolt.name)
other:SetAttribute("Ability", nil) card("Bars", { on = false }) card("Skills", { on = false }) for _ = 1, 10 do run(0.1) end expect("all gone after the fight", count("BillboardGui") == 0)
card("Beast", { char = other, name = "Wolf", weak = { "Light", "Fire" }, resists = { "Sea" }, time = 1 })
words = {} for _, k in ipairs(sight:GetChildren()) do if k.ClassName == "BillboardGui" then for _, l in ipairs(k:GetChildren()) do if l.ClassName == "TextLabel" and l.Visible then table.insert(words, l.Text) end end end end
expect("a creature read: " .. table.concat(words, " / "), #words == 3 and words[2] == "Weak to: light weapons, fire" and words[3] == "Resists: sea and ice")
for _ = 1, 15 do run(0.1) end expect("and it goes after its time", count("BillboardGui") == 0)
rawset(Workspace, "Raycast", function(_, from) return { Position = from, Normal = Vector3.new(0, 1, 0) } end)
card("Thread", { char = other, time = 3 }) for i = 1, 10 do oroot.Position = Vector3.new(i * 3, 0, -6) run(0.2) end expect("footprints: " .. count("Part"), count("Part") >= 8) for _ = 1, 40 do run(0.1) end expect("they fade", count("Part") == 0)
rawset(Workspace, "Raycast", function() return nil end)
local function beat(dt) for _, fn in pairs(table.clone(beats)) do fn(dt) end end
Root.AssemblyLinearVelocity = Vector3.new(5, -60, 0) Hum.StateChanged:Fire(nil, Enum.HumanoidStateType.Freefall) beat(0.1) expect("no cloak, no wind", Root.AssemblyLinearVelocity.Y == -60)
Player:SetAttribute("CardCloakOnTheWind", true) Char:SetAttribute("WornCloak", true) Hum.StateChanged:Fire(nil, Enum.HumanoidStateType.Freefall) beat(0.1) expect("a third of the speed: " .. Root.AssemblyLinearVelocity.Y, math.abs(Root.AssemblyLinearVelocity.Y + 20 + 196 * 0.1 / 9) < 0.01 and Root.AssemblyLinearVelocity.X == 5)
for _ = 1, 29 do beat(0.1) end local slow = Root.AssemblyLinearVelocity.Y expect("three seconds: " .. slow, slow > -90) Root.AssemblyLinearVelocity = Vector3.new(0, -100, 0) beat(0.1) expect("then you fall", Root.AssemblyLinearVelocity.Y == -100)
rawset(Hum, "FloorMaterial", "Grass") beat(0.1) expect("nothing runs on the ground", next(beats) == nil)
Instance.new = was
-- the sheet of signs, as flat pictures
LEVEL = 3
local sheet = make("ScreenGui", "Sheet") sheet.Enabled, sheet.DisplayOrder = true, 90
local ground = make("Frame", "Ground") ground.Size, ground.BackgroundColor3 = UDim2.fromScale(1, 1), UI.Color.Bg ground.Parent = sheet
sheet.Parent = PlayerGui
local n = 0
local function copy(gui, x, y, w, h, words)
	local f = make("Frame", "Copy") f.Position, f.Size, f.BackgroundTransparency = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), 1 f.Parent = ground
	local function clone(k, up) local c = make(k.ClassName, k.p.Name) for a, v in pairs(k.p) do c.p[a] = v end c.Parent = up for _, x in ipairs(k:GetChildren()) do clone(x, c) end end
	for _, k in ipairs(gui:GetChildren()) do clone(k, f) end
	local t = make("TextLabel", "Words") t.Text, t.Position, t.Size, t.TextColor3, t.BackgroundTransparency, t.TextSize = words, UDim2.fromOffset(x - 70, y + h + 46), UDim2.fromOffset(w + 140, 24), UI.Color.Ink, 1, 16 t.Parent = ground
end
local folderOf = function() for _, k in ipairs(Workspace:GetChildren()) do if k.p.Name == "AbilityFX" then return k end end end
local WORDS = { P = "parry", R = "parry sends it back", G = "breaks a guard", D = "only a dodge" }
local show = { { "TongueOfFire", "P" }, { "EmberBolt", "R" }, { "Clap", "G" }, { "TheSeaStandsUp", "D" }, { "Smite", "P" }, { "RedLash", "P" }, { "PetalCut", "P" }, { "Rust", "R" }, { "Shove", "P" }, { "WhyGoOn", "R" } }
for i, s in ipairs(show) do
	local x, y = 90 + ((i - 1) % 5) * 300, 50 + ((i - 1) // 5) * 240
	for k, level in ipairs({ 3, 0 }) do -- large on the highest level; small beside it as seen from afar on the lowest
		LEVEL = level
		FX.stop()
		FX.sign({ char = other, id = s[1], answer = s[2], time = 1, shape = "bolt" }) run(0.72)
		for _, part in ipairs(folderOf():GetChildren()) do
			local gui = part:FindFirstChildOfClass("BillboardGui")
			if gui then
				if k == 1 then copy(gui, x, y, 130, 130, Deck.ById[s[1]].name .. ": " .. WORDS[s[2]]) else copy(gui, x + 172, y + 90, 34, 34, "") end
			end
		end
	end
end
LEVEL = 3
for i, s in ipairs({ { "cone", "TongueOfFire", "P" }, { "around", "Clap", "G" }, { "around", "PulledApart", "D" }, { "line", "NothingLeftToBurn", "D" }, { "spot", "Kiln", "P" }, { "spot", "TheWholeMeadow", "D" } }) do
	FX.stop()
	FX.sign({ char = other, id = s[2], answer = s[3], time = 1, shape = s[1], r = s[1] == "line" and 4 or 5, long = 12, arc = 0.8, dir = Vector3.new(0, 0, -1), at = s[1] == "spot" and Vector3.zero or nil }) run(0.6)
	for _, part in ipairs(folderOf():GetChildren()) do
		local gui = part:FindFirstChildOfClass("SurfaceGui")
		if gui then copy(gui, 60 + (i - 1) * 255, 570, s[1] == "line" and 70 or 200, 200, s[1] .. ": " .. WORDS[s[3]]) end
	end
end
FX.stop()
shot("ability-signs")
print(passed .. " passed, " .. failed .. " failed")
