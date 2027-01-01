-- the real GroupClient against the real GroupService on the stand-in client: the list, an invitation, the window in each state
_G = {}
local plainNew = Instance.new
Instance.new = function(c) local i = plainNew(c) if c == "Sound" then rawset(i, "Play", function() end) end return i end
local function expect(name, ok) if not ok then print("FAIL " .. name) end end
MODS.ReputationService = nil
SSS.FindFirstChild = function() return nil end
local names = { "Mira Ashdown", "Oswin Hale", "Tamsin Roe", "Brannoc Thistlewood", "Ilse Varn", "Corvin Dray", "Petra Lowe", "Hob", "Edda Marsh", "Wystan Cole" }
local everyone = { Player }
rawset(Player, "UserId", 1) rawset(Player, "DisplayName", "Kai")
Player.Parent = Workspace
local function other(i, name, hp, state)
	local p = make("Player", name) rawset(p, "UserId", i + 1) rawset(p, "DisplayName", name) p.Parent = Workspace
	rawset(p, "CharacterAdded", signal()) p:SetAttribute("CharacterName", name)
	local char = make("Model", name) local hum = make("Humanoid") hum.Health, hum.MaxHealth = hp or 100, 100 hum.Parent = char rawset(hum, "HealthChanged", signal())
	local root = make("Part", "HumanoidRootPart") root.Position = Vector3.new(i * 40, 0, 0) root.Parent = char
	rawset(char, "ChildAdded", signal()) char:SetAttribute("CombatState", state or "idle")
	rawset(p, "Character", char)
	if name == "Corvin Dray" then hum.Parent = nil root.Parent = nil end -- too far away: the body has not streamed in
	table.insert(everyone, p)
	return p
end
rawset(Char, "ChildAdded", signal())
local hp = { 82, 55, 0, 100, 31, 100, 90 }
local people = {}
for i, n in ipairs(names) do people[i] = other(i, n, hp[i], i == 3 and "downed" or nil) end
SERVICES.Players.GetPlayers = function() return table.clone(everyone) end
SERVICES.Players.GetPlayerByUserId = function(_, id) for _, p in ipairs(everyone) do if p.UserId == id then return p end end return nil end
rawset(SERVICES.Players, "PlayerAdded", signal())
local pushed = signal()
RS.CardRemote = { OnClientEvent = pushed }
local fights = {}
MODS.CardEffects = function() return { send = function(p, kind, d) if p == Player then pushed:Fire(kind, d) end end, fighting = function(p) return fights[p] == true end } end
local G = require({ __mod = "GroupService" })
RS.SkillRemote = { InvokeServer = function(_, action, a) return G.request(Player, a) end }
Player:SetAttribute("CharacterName", "Kaelen Vey")
MODS.GroupClient({ Parent = make("Folder"), Name = "GroupClient" })
run(0.2)
local function press(b) assert(b, "no such button") b.Activated:Fire() run(0.4) end
local function labelled(words, n) for _, d in ipairs(PlayerGui:GetDescendants()) do if d.ClassName == "TextButton" and d:FindFirstChild("Label") and d:FindFirstChild("Label").Text == words:upper() and d.Parent then n = (n or 1) - 1 if n == 0 then return d end end end end
-- alone
_G.GroupUI.open(true) run(0.6) shot("group-alone")
press(labelled("Ask")) _G.GroupUI.open(false) run(0.6)
-- asked by somebody
run(5) G.request(people[1], { op = "ask", id = 1 }) run(0.2) expect("the card stands", bound.GroupAnswer ~= nil) shot("group-invitation")
bound.GroupAnswer.f("GroupAnswer", Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode.Y }) run(0.3)
expect("joined with a key", G.size(Player) == 2 and bound.GroupAnswer == nil)
_G.GroupUI.open(true) run(0.6) shot("group-of-two") _G.GroupUI.open(false) run(0.5)
G.request(Player, { op = "leave" }) run(0.3)
-- seven friends, one down, one far away; you lead
for i = 1, 7 do run(3) G.request(Player, { op = "ask", id = people[i].UserId }) G.request(people[i], { op = "accept", id = 1 }) end
expect("eight", G.size(Player) == 8) run(5)
pushed:Fire("Behind", { char = people[2].Character }) shot("group-of-eight")
run(4) _G.GroupUI.open(true) run(0.6) shot("group-window-eight")
local b = labelled("Remove", 7) press(b) expect("removed", G.size(Player) == 7) shot("group-window-seven")
fights[Player] = true press(labelled("Leave the group")) expect("waits", G.size(Player) == 7 and labelled("Stay after all") ~= nil)
press(labelled("Stay after all")) expect("stays", labelled("Leave the group") ~= nil)
_G.GroupUI.open(false) run(0.5) expect("closed", not require({ __mod = "ElysiumUI" }).anyOverlay())
