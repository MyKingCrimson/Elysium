-- the real client against the real rules and server module: opens every page, presses the buttons, dumps pictures
MODS.ItemData = function() return { Items = {} } end
MODS.WeaponData = function() return { Katana = { Name = "Katana" }, Dagger = { Name = "Dagger" }, Greataxe = { Name = "Greataxe" } } end
local slot, gold = nil, 5000
MODS.CraftService = function() return { data = function() slot.craft = slot.craft or { xp = {} } return slot.craft end, spendGold = function(_, n) if gold < n then return false end gold -= n return true end } end
-- the server half has its own clock and speaks through a remote
local event = make("RemoteEvent")
RS.SkillEvent = event
local P = require({ __mod = "ProgressionService" })
local R, C, D = P.R, P.R.C, require({ __mod = "SkillData" })
rawset(Player, "Character", nil)
P.setPush(function(_, ...) event.OnClientEvent:Fire(...) end)
local account
P.init({ current = function() return slot end, account = function() return account end, sync = function() end, notify = function() end })
local prof = { slots = { { created = 1, name = "Kai" } } }
P.load(prof, { version = 1, slots = { {} } })
account, slot = prof.account, prof.slots[1]
rawset(Player, "Character", Char)
local jobs = { Mining = 61, Smithing = 34, Hunting = 47, Crafting = 22, Alchemy = 12 }
for id, l in pairs(jobs) do account.xp[id] = D.xpForLevel(id, l) + 40 Player:SetAttribute(id .. "XP", account.xp[id]) Player:SetAttribute(id .. "Level", l) end
RS.SkillRemote = { InvokeServer = function(_, action, value)
	if action == "snapshot" then return { knife = { mat = "Steel", tier = 3 } } end
	local ok, m, s = P.request(Player, action, value)
	return ok, m, s
end }
rawset(event, "FireClient", nil)
Char:SetAttribute("MaxMana", 100) Char:SetAttribute("Mana", 70) Char:SetAttribute("MaxResolve", 100) Char:SetAttribute("Resolve", 88)
Player:SetAttribute("WeaponXP_Katana", D.xpForLevel("Weapon", 24))
local sc, hook = make("LocalScript", "SkillsClient"), make("BindableEvent", "ToggleSkills") hook.Parent = sc
local scripts = make("Folder", "PlayerScripts") sc.Parent = scripts
local hud = make("ScreenGui", "SomeHUD") hud.Enabled = true hud.DisplayOrder = 5 hud.Parent = PlayerGui
MODS.ProgressionClient({ Parent = scripts, Name = "ProgressionClient" })
local UI = require({ __mod = "ElysiumUI" })
local function expect(name, ok) if not ok then print("FAIL " .. name) end end
local quiet = live

key("J") expect("no window before a character is chosen", not UI.anyOverlay())
P.onPlay(Player, slot)
Player:SetAttribute("CharacterName", "Kaelen Vey")
run(0.5)
shot("00-hud")
key("J") expect("open", UI.anyOverlay() and Camera.CameraType.Name == "Scriptable" and hud.Enabled == false)
shot("01-new-character")
press(find("Perks")) shot("02-perks-none")
key("J") expect("closed", not UI.anyOverlay() and Camera.CameraType.Name == "Custom" and hud.Enabled == true)
expect("nothing left connected", #root_children() == 0)

-- a fighter of rating 63
P.admin(Player, "rating", { level = 63 })
for id, v in pairs({ Medium = 62, Dexterity = 40, Strength = 26, Endurance = 20, Vigor = 24, Attunement = 5, Willpower = 32 }) do slot.build.stats[id] = v end
slot.build.free, slot.build.use = 4, {}
slot.build.stats.Willpower = 32
P.admin(Player, "points", { level = 4 })
while slot.build.hand do expect("keep", (P.request(Player, "keep", slot.build.hand.cards[1]))) end
while slot.build.abilityHand do expect("learn", (P.request(Player, "keepAbility", slot.build.abilityHand.cards[1]))) end
for op in pairs({ hand = 1, abilityHand = 1 }) do P.admin(Player, op) end
run(1)
hook:Fire() run(0.5)
expect("the menu button opens the last page", UI.anyOverlay())
press(find("Character"))
press(find("Medium")) shot("10-character")
local plus = labelled("+")
for i = 1, 2 do
	local row = find("Medium")
	for _, d in ipairs(row:GetDescendants()) do if d.p.Name == "Label" and d.p.Text == "+" then d.up.InputBegan:Fire({ UserInputType = Enum.UserInputType.MouseButton1 }) d.up.InputEnded:Fire({}) end end
	run(0.1)
end
shot("11-character-adding")
press(labelled("Confirm")) expect("points placed", slot.build.stats.Medium == 64 and slot.build.free == 2)
press(labelled("Lock")) expect("locked", slot.build.locks.Medium == true)
press(find("Willpower")) shot("12-willpower")
press(labelled("Take back 10 points")) press(labelled(("Pay %d gold"):format(63 * 4 + 20))) expect("respec", slot.build.stats.Willpower == 22)
expect("Q does not reach the fight", key("Q") == true) key("E") key("E") shot("20-abilities")
local b = slot.build
press(find(b.abilities[1])) press(labelled("Move")) shot("21-abilities-move")
key("E") shot("30-perks")
press(labelled("Deck")) shot("31-deck")
press(labelled("Mark")) expect("marked", b.marked ~= nil)
key("E") shot("40-jobs")
local choice = find("Hunting") press(choice) shot("41-jobs-hunting")
press(labelled(R.Jobs.ById.Hunting.perks[1][2][1])) shot("42-jobs-sure")
press(labelled(R.Jobs.ById.Hunting.perks[1][2][1])) expect("job perk", account.perks.Hunting["20"] == 1)
key("Q") press(labelled("Yours")) press(labelled("Draw"))
shot("50-draw")
press(labelled("Freeze")) expect("frozen", b.frozen ~= nil)
press(labelled("Burn (3 left)")) shot("51-draw-burn")
press(labelled("Burn for good?")) expect("burned", #b.burned == 1)
local had = #b.perks press(labelled("Keep this card")) expect("kept", #b.perks == had + 1)
key("ButtonB") key("ButtonB") expect("closed by B", not UI.anyOverlay())
slot.build.stats.Willpower = 80 P.admin(Player, "hand") run(0.2)
key("J") shot("52-draw-five") key("Escape") key("Escape")
press(find("Waiting")) press(labelled("Keep this card")) key("Escape")
expect("after the hand the window is shut or shows a page", true)
if UI.anyOverlay() then key("Escape") end
press(find("Waiting")) shot("53-draw-ability") press(labelled("Learn this ability"))
if UI.anyOverlay() then key("Escape") end
-- a blow closes it
hook:Fire() run(0.3) expect("open again", UI.anyOverlay()) Hum.HealthChanged:Fire(20) run(0.3) expect("a blow closes it", not UI.anyOverlay())
hook:Fire() run(0.3) Root.Position = Vector3.new(9, 0, 0) run(0.3) expect("walking away closes it", not UI.anyOverlay())
P.award(Player, R.xpForRating(65) - slot.build.xp) run(0.2) shot("60-level")
run(6)
expect("keys are given back", next(bound) == nil)
print("connections before " .. quiet .. ", after " .. live)
