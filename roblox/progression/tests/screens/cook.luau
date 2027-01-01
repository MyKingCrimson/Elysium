-- the real CookClient on the stand-in client, answered as CookService answers
_G = {}
local function expect(name, ok) if not ok then print("FAIL " .. name) end end
local K = require({ __mod = "CookConfig" })
local pushed = signal() RS.CardRemote = { OnClientEvent = pushed }
Player:SetAttribute("CharacterName", "Kaelen Vey")
local items = {} K.install(items) for id, d in pairs({ RawHare = "Raw Hare", RawGrouse = "Raw Grouse", RawVenison = "Raw Venison", RawBoar = "Raw Boar", RawWolf = "Raw Wolf Meat", RawBear = "Raw Bear Meat", Bone = "Bone", Marigold = "Wayside Marigold" }) do items[id] = { name = d } end
MODS.ItemData = function() return { Items = items } end
Camera.p.WorldToViewportPoint = nil rawset(Camera, "WorldToViewportPoint", function() return Vector3.new(VIEW.X * 0.5, VIEW.Y * 0.505, 10), true end)
local goal = setmetatable({}, { __sub = function(a) return a end }) local kitchen = { Parent = true, GetAttribute = function() return goal end } local kind = typeof typeof = function(x) return x == goal and "Vector3" or kind(x) end
MODS.CookScene = function() return { watch = function() end, stir = function() stirred = (stirred or 0) + 1 end, hiss = function() hissed = (hissed or 0) + 1 end, look = function() end, release = function() released = true end, pull = function() end } end
local state = { level = 31, have = { RawHare = 3, RawVenison = 4, RawBoar = 0, Bone = 2 }, flowers = { stew = "Marigold" }, most = 5, bag = { { id = "Meal_stew_Hare", n = 2 } }, meals = { { id = "Meal_roast_Deer", left = 640 } } }
local asked = {}
RS.SkillRemote = { InvokeServer = function(_, action, a) table.insert(asked, a) state.pot = a.op == "start" and { turns = { 1.7, 2.9, 4.1 }, wide = 1, id = a.id, kitchen = kitchen } or nil return true, nil, state end }
local drawn = require({ __mod = "ElysiumUI" }) -- the pictures of tests/screens/icons.py stand in for the ViewportFrames
drawn.itemIcon = function(def, parent) local c = def.iconColor return drawn.new("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = def.icon and ("%s_%02x%02x%02x"):format(def.icon, math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)) or "", Parent = parent }) end
MODS.CookClient({ Parent = make("Folder"), Name = "CookClient" }) run(0.2)
local function labelled(words) for _, d in ipairs(PlayerGui:GetDescendants()) do if d.ClassName == "TextButton" and d:FindFirstChild("Label") and d:FindFirstChild("Label").Text == words:upper() and d.Parent then return d end end end
local UI = require({ __mod = "ElysiumUI" })
_G.CookUI.open() run(0.6) shot("cook-window")
local function go(t) while t > 1e-6 do run(math.min(0.04, t)) t -= 0.04 end end -- frame by frame
local b = labelled("Cook") expect("a dish to cook", b) b.Activated:Fire() go(0.3) expect("asked", asked[#asked].op == "start") expect("the window makes room", not UI.anyOverlay()) expect("the keys", bound.CookTurn ~= nil)
go(0.9) shot("cook-pot", 0) expect("the ring closes", hissed == nil) go(0.5) expect("the hiss", hissed == 1)
bound.CookTurn.f("CookTurn", Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode.Space }) go(0.05) expect("a turn", asked[#asked].op == "turn" and asked[#asked].i == 1 and stirred == 1) shot("cook-turned", 0)
go(1.06) shot("cook-moment", 0) go(0.1); (function() for _, d in ipairs(PlayerGui:GetDescendants()) do if d.Name == "Anywhere" then return d end end end)().InputBegan:Fire({ UserInputType = Enum.UserInputType.Touch }) go(0.05) expect("a tap anywhere", asked[#asked].i == 2 and stirred == 2)
go(1.5) shot("cook-missed", 0) pushed:Fire("Cooked", { id = "Meal_stew_Deer", how = "fine", n = 3 }) go(0.3) expect("keys back", bound.CookTurn == nil) shot("cook-done", 0) go(5) expect("the camera is given back", released)
