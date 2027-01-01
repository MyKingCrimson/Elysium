-- the real CookClient on the stand-in client, answered as CookService answers
_G = {}
local function expect(name, ok) if not ok then print("FAIL " .. name) end end
local K = require({ __mod = "CookConfig" })
local pushed = signal() RS.CardRemote = { OnClientEvent = pushed }
Player:SetAttribute("CharacterName", "Kaelen Vey")
local items = {} K.install(items) for id, d in pairs({ RawHare = "Raw Hare", RawGrouse = "Raw Grouse", RawVenison = "Raw Venison", RawBoar = "Raw Boar", RawWolf = "Raw Wolf Meat", RawBear = "Raw Bear Meat", Bone = "Bone", Marigold = "Wayside Marigold" }) do items[id] = { name = d } end
MODS.ItemData = function() return { Items = items } end
local state = { level = 27, have = { RawHare = 3, RawVenison = 4, RawBoar = 0, Bone = 2 }, flowers = { stew = "Marigold" }, most = 5, bag = { { id = "Meal_stew_Hare", n = 2 } }, meals = { { id = "Meal_roast_Deer", left = 640 } } }
local asked = {}
RS.SkillRemote = { InvokeServer = function(_, action, a) table.insert(asked, a) state.pot = a.op == "start" and { turns = { 1.7, 2.9, 4.1 }, wide = 1, id = a.id } or nil return true, nil, state end }
local drawn = require({ __mod = "ElysiumUI" }) -- the pictures of tests/screens/icons.py stand in for the ViewportFrames
drawn.itemIcon = function(def, parent) local c = def.iconColor return drawn.new("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = def.icon and ("%s_%02x%02x%02x"):format(def.icon, math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)) or "", Parent = parent }) end
MODS.CookClient({ Parent = make("Folder"), Name = "CookClient" }) run(0.2)
local function labelled(words) for _, d in ipairs(PlayerGui:GetDescendants()) do if d.ClassName == "TextButton" and d:FindFirstChild("Label") and d:FindFirstChild("Label").Text == words:upper() and d.Parent then return d end end end
local UI = require({ __mod = "ElysiumUI" })
_G.CookUI.open() run(0.6) shot("cook-window")
local b = labelled("Cook") expect("a dish to cook", b) b.Activated:Fire() run(0.3) expect("asked", asked[#asked].op == "start") expect("the window makes room", not UI.anyOverlay()) expect("the keys", bound.CookTurn ~= nil)
run(1.0) shot("cook-pot") run(0.4) bound.CookTurn.f("CookTurn", Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode.Space }) run(0.05) expect("a turn", asked[#asked].op == "turn" and asked[#asked].i >= 1) shot("cook-turned")
run(4) pushed:Fire("Cooked", { id = asked[#asked - 0].id or "Meal_stew_Deer", how = "fine", n = 3 }) run(0.3) expect("keys back", bound.CookTurn == nil) shot("cook-done")
