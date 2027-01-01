-- the real GearClient on the stand-in client, answered as GearService answers
_G = {}
local function expect(name, ok) if not ok then print("FAIL " .. name) end end
rawset(Player, "UserId", 1) rawset(Player, "DisplayName", "Kai")
SERVICES.ProximityPromptService = { PromptShown = signal(), PromptHidden = signal() }
SERVICES.Players.GetPlayers = function() return { Player } end
local pushed = signal()
RS.CardRemote = { OnClientEvent = pushed }
Player:SetAttribute("CharacterName", "Kaelen Vey")
local G = require({ __mod = "GearConfig" })
local worn = { { i = "Chest", name = "Steel Cuirass", wear = 62 }, { i = "Helmet", name = "Steel Helm", wear = 12 }, { i = "Legs", name = "Steel Greaves", wear = 0 } }
local sword = { where = "bag", i = 1, id = "x", title = "Steel Longsword", wear = 74, rows = { { "Edge", "+4% damage" }, { "Worn", "74%, 7% weaker" }, { "Made by", "Kaelen Vey" } }, price = 10, pay = 6, job = "Smithing", level = 40, able = true, bar = "Steel Bar", bars = 2, smiths = { { id = 2, name = "Brannoc Thistlewood" } }, sign = true, sharpen = true, melt = { n = 4, name = "Steel Bar" } }
local coat = { where = "bag", i = 2, id = "y", title = "Winter Mercy", rows = { { "Is a", "Waxed Travelling Coat" }, { "Made by", "Kaelen Vey" } }, fit = { { id = 1, name = "Kaelen Vey" }, { id = 3, name = "Oswin Hale" } } }
local asked, answer, show = {}, nil, sword
RS.SkillRemote = { InvokeServer = function(_, action, a) table.insert(asked, a) if answer then return table.unpack(answer) end return true, nil, { piece = show, worn = worn } end }
MODS.GearClient({ Parent = make("Folder"), Name = "GearClient" })
run(0.2)
local function press(b) assert(b, "no such button") b.Activated:Fire() run(0.4) end
local function labelled(words) for _, d in ipairs(PlayerGui:GetDescendants()) do if d.ClassName == "TextButton" and d:FindFirstChild("Label") and d:FindFirstChild("Label").Text == words:upper() and d.Parent then return d end end end
local UI = require({ __mod = "ElysiumUI" })
_G.GearUI.open("bag", 1) run(0.6) shot("gear-sword")
press(labelled("Ask")) expect("asks the smith", asked[#asked].op == "askMend" and asked[#asked].id == 2)
sword.title, sword.sign, sword.price = "Dawnbringer", nil, nil table.insert(sword.rows, 1, { "Is a", "Steel Longsword" }) table.remove(sword.rows, 3) press(labelled("Look")) answer = { true, "It is called Dawnbringer from now on.", { piece = sword, worn = worn } }
press(labelled("Melt")) expect("not at the first press", asked[#asked].op ~= "melt") press(labelled("Yes, melt")) expect("melt asked", asked[#asked].op == "melt") shot("gear-named") answer = nil
press(labelled("Close")) run(0.5) expect("closed", not UI.anyOverlay())
show = coat _G.GearUI.open("bag", 2) run(0.6) shot("gear-coat") press(labelled("Close")) run(0.5)
pushed:Fire("GearAsk", { id = 2, name = "Brannoc", item = "Dawnbringer", pay = 6, n = 2, bar = "Steel Bar", time = 30, job = "Smithing" }) run(0.2) expect("the card stands", bound.GearAnswer ~= nil) shot("gear-asked")
answer = { false, "Stand at an anvil, then say yes." } bound.GearAnswer.f("GearAnswer", Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode.Y }) run(0.3) expect("it stands until you are there", bound.GearAnswer ~= nil)
answer = { true, "6 gold." } bound.GearAnswer.f("GearAnswer", Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode.Y }) run(0.3) expect("mended, gone", bound.GearAnswer == nil)
