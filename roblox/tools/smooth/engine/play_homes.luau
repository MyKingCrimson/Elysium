-- Who lives somewhere: the kobolds in their mine, Amaria's corrupted in their places, the drake's fight, a hunt's trail. Argument: kobolds, amaria, drake, hunt (every trail), bow (a whole hunt) or cloak.
local what = ...
local E0 = require("./engine")
if what == "kobolds" then E0.before = function() E0.run(function() -- the mine itself is left out: only where it stands
	local m = E0.require(E0.world:GetService("ServerScriptService").MinePlace)
	m.records.CoalCave = { site = "CoalCave", origin = E0.lib.CFrame.new(0, 0, 0), pieces = {}, level = 0, under = true }
end, { side = "server", name = "play" }) end end
local P = require("./player")
local E, w, ask, server = P.E, P.E.world, P.ask, P.server
local RS, CS, V = w:GetService("ReplicatedStorage"), w:GetService("CollectionService"), E.lib.Vector3
P.start()
local admin = RS.AdminRemote
local function f2(kind) local r = ask(admin, "SpawnEntity", { kind = kind, count = 1 }) print(("%6.1f %-24s %s"):format(os.clock(), kind, r and r.msg or "?")) return r and r.ok end
local function heal() ask(admin, "Heal") end
local function set(name, v) E.run(function() E.player:SetAttribute(name, v) end, server) end
local function near(far) -- creatures round the player
	local out = {}
	for _, h in w:GetService("Workspace"):GetDescendants() do
		if h._.class == "Humanoid" and h.Parent ~= E.player.Character and h.Health > 0 and h.Parent:FindFirstChild("HumanoidRootPart") and P.root() and (h.Parent.HumanoidRootPart.Position - P.root().Position).Magnitude < far then table.insert(out, h) end
	end
	return out
end
local function beside(h, far) local r = h.Parent:FindFirstChild("HumanoidRootPart") if r and P.root() then local at = r.Position P.root().CFrame = E.lib.CFrame.lookAt(at + V.new(far, 0, 0), at) end end
local function brawl(seconds, far)
	local t = E.now
	while E.now - t < seconds do
		local foe = near(far)[1]
		if foe then beside(foe, 4 + math.random() * 8) end
		for _, k in { "MouseButton1", "MouseButton1", "F", "Q" } do P.tap(k) E.play(0.5) end
		heal()
	end
end
local function hurt(h, part, by) E.run(function()
	local tag = w:GetService("ServerStorage"):FindFirstChild("HurtFrom")
	h.Parent:SetAttribute("LastHitBy", by and E.player.Name or nil)
	h:TakeDamage(h.MaxHealth * part) end, server) end
if what == "kobolds" then
	set("InCave", "CoalCave") set("NearMine", "CoalCave")
	f2("kobolds:go")
	E.deep = P.root().Position.Y - 4
	print("depth", E.deep)
	E.play(20)
	print("people", #near(90))
	local home = P.need(w:GetService("ServerScriptService").KoboldHome)
	local function state() local s E.run(function() s = home.state() end, server) print("state", s.filled, table.concat(s.people, " "), s.know, s.angry, s.lesson) end
	state()
	for _, h in { near(90)[1], near(90)[3] } do beside(h, 7) E.play(8) beside(h, 2) E.play(6) end
	f2("kobolds:learn") E.play(40) state()
	brawl(25, 90) state()
	for i, h in near(90) do if i % 2 == 0 then hurt(h, 0.5) E.play(2) hurt(h, 3) E.play(1) end end
	state() E.play(15)
	f2("kobolds:reset") E.play(5) state()
	f2("kobolds:empty") E.play(2)
	set("InCave", nil) set("NearMine", nil) E.play(35) state()
	set("InCave", "CoalCave") E.play(5) state()
	for _, n in { "Kobold" } do E.report() E.unused(n) end
elseif what == "amaria" then
	f2("amaria:state")
	for _, id in { "Back", "Held", "Seen", "Known", "Rest" } do
		P.go(V.new(0, 3, 0) + V.new(math.random(-400, 400), 0, math.random(-400, 400)))
		f2("amaria:here:" .. id) E.play(5)
		for night = 1, 9 do f2("amaria:night") E.play(2) local b = near(120)[1] if b and night > 2 then beside(b, 8) E.play(4) end end
		print("near", #near(120))
		brawl(10, 120)
		for _, h in near(120) do hurt(h, 0.6) E.play(3) hurt(h, 3) end
		E.play(6)
		for _, d in w:GetService("Workspace"):GetDescendants() do if d._.class == "ProximityPrompt" and tostring(d.Parent.Name):match("^Amaria") and not d._.dead then E.hear(d, "Triggered", E.player) E.play(1) end end
		f2("amaria:night") E.play(2) f2("amaria:go:" .. id) E.play(1) f2("amaria:state")
	end
	E.report() E.unused("Amaria")
elseif what == "drake" then
	f2("creature:Drake")
	local r = ask(admin, "SpawnCreature", "Drake", true) print(r and r.msg)
	local cs = ask(admin, "CreatureMood", "fight") print(cs and cs.msg)
	E.play(3)
	for _, d in { 8, 16, 30, 50 } do for _ = 1, 3 do local h = near(200)[1] if h then beside(h, d) E.play(6) P.tap("F") P.tap("MouseButton1") heal() end end end
	for _, h in near(200) do hurt(h, 0.5) E.play(8) hurt(h, 0.3) E.play(8) hurt(h, 3) E.play(6) end
	E.report() E.unused("Drake") E.unused("Creature") E.unused("Fear")
elseif what == "cloak" then
	E.run(function() w:GetService("Workspace"):SetAttribute("AmariaCloak", true) end, server) E.play(10)
	set("AmariaWish", "Back") E.play(4) -- on the back of what they wear
	E.run(function() -- then a cloak: a cloth with its net of bones
		local char, cloth = E.player.Character, E.raw("MeshPart", "Cloak")
		cloth.Size, cloth.CFrame = V.new(2, 4, 0.2), P.root().CFrame
		cloth:SetAttribute("ClothKind", "Cape")
		for c = 1, 5 do for r = 1, 6 do local b = E.raw("Bone", ("C%d_%d"):format(c, r)) b.CFrame = E.lib.CFrame.new(c * 0.4 - 1.2, 2 - r * 0.6, 0) b.Parent = cloth end end
		cloth.Parent = char
		CS:AddTag(cloth, "ElysiumCloth")
	end, P.client)
	E.play(6)
	set("AmariaWish", nil) E.play(3)
	E.report() E.unused("AmariaCloak")
elseif what:match("^bow") then -- a whole hunt: signs, bow, arrow, the kill, the seam, the count, the journal
	local SSS = w:GetService("ServerScriptService")
	local HUNT, HS = P.need(SSS.HuntService), P.need(SSS.HuntingService)
	local function on(f) local a E.run(function() a = f() end, server) return a end
	on(function() -- room in the pack
		local bag, held_ = E.require(SSS.SkillService).current(E.player).inv.bag, {}
		for i, x in bag do table.insert(held_, if type(x) == "table" then x.id .. "x" .. tostring(x.count) else tostring(x)) end
		print("pack:", table.concat(held_, " "))
		for i = 9, #bag do bag[i] = false end
	end)
	for _, id in { "SkinningKnife_Steel@Fine", "SkinningKnife_Iron@Common", "SkinningKnife", "HuntingBow" } do print(id, (ask(admin, "GiveItem", id, 1) or {}).msg) end
	local held = function(up) if (E.player.Character:GetAttribute("HuntBow") ~= nil) ~= up then on(function() HUNT.raise(E.player, { bow = "TuskBow" }) end) E.play(0.3) end end
	E.run(function() RS:FindFirstChild("SkillEvent", true).OnClientEvent:Connect(function(k, a, b) if k == "Hunt" or k:match("^Skin") or k:lower():match("notif") or k == "Toast" then print(" told:", k, a, if type(b) == "table" then b.why or b.word or b.total or b.on or "" else b) end end) end, P.client)
	for n, kind in { what:match(":(%a+)") or "Hare" } do
		E.what = kind
		f2("hunt:" .. kind .. ":1")
		local been = {}
		for _ = 1, 24 do -- walk from sign to sign
			if #HS.creatures() > 0 then break end
			local view, me, seen, best, at = w:GetService("Workspace"):FindFirstChild("HuntView"), P.root().Position, 0, 0, nil
			for _, p in view and view:GetChildren() or {} do
				if p.Name ~= "Print" then continue end
				seen += 1
				local d = (p.Position - me).Magnitude
				if d > best and not been[p] then best, at = d, p end
			end
			print("prints", seen, best)
			if at then been[at] = true P.go(V.new(at.Position.X, 3, at.Position.Z)) E.play(0.3) local on_ = (at.Position - me) * V.new(1, 0, 1) P.go(P.root().Position + on_.Unit * 3) end
			E.play(1)
		end
		held(true)
		print("bow up", E.player.Character:GetAttribute("HuntBow"), E.player.Character:GetAttribute("CombatState"), E.player.Character.Humanoid.Sit, E.player.Character:GetAttribute("CraftAction"), "animals", #HS.creatures())
		if #HS.creatures() == 0 then f2("animal:" .. kind) E.play(1) end
		for try = 1, 5 do
			local st for _, c in HS.creatures() do if c.hum.Health > 0 then st = c end end
			if not st then break end
			local a = st.root.Position
			P.root().CFrame = E.lib.CFrame.lookAt(V.new(a.X + 25, 3, a.Z), V.new(a.X, 3, a.Z))
			E.play(0.3)
			held(true)
			local cam = w:GetService("Workspace").CurrentCamera
			cam.CameraType = E.lib.Enum.CameraType.Scriptable
			cam.CFrame = E.lib.CFrame.lookAt(P.root().Position + V.new(6, 2, 0), st.root.Position)
			if st.mood then local t, was = E.now, nil while E.now - t < 8 and not (was ~= "feed" and was ~= nil and st.mood == "feed") do was = st.mood E.play(0.1) end end -- it has just begun to feed
			P.press("MouseButton1") E.play(if try % 4 == 2 then 0.1 else 0.95) P.press("MouseButton1", true) E.play(1.5)
			print("shot", try, (st.root.Position - P.root().Position).Magnitude,  st.hum.Health, st.mood)
		end
		for _, c in HS.creatures() do if c.hum.Health > 0 then on(function() HS.combat("damage", E.player.Character, c.model, 9999, { Tag = { DEX = 100 }, Poise = 0 }) end) end end -- what the arrows left over
		E.play(2)
		held(false)
		local corpse for _, m in w:GetService("Workspace").Creatures:GetChildren() do if m:GetAttribute("Corpse") then corpse = m end end
		print("corpse", corpse and corpse.Name)
		if corpse then
			local S = P.need(SSS.SkillService)
			on(function() S.addXP(E.player, "Hunting", 1e6, "test") end)
			E.play(8) -- the last blow is over
			P.go(corpse.PrimaryPart.Position + V.new(3, 0, 0)) E.play(0.5)
			print("state", E.player.Character:GetAttribute("CombatState"), (corpse.PrimaryPart.Position - P.root().Position).Magnitude)
			print("skin", on(function() return HS.startSkin(E.player, corpse) end), on(function() local _, why = HS.canSkin(E.player, corpse) return why end))
			for _ = 1, 20 do P.tap("E") E.play(0.25) end
			E.play(6)
		end
		heal()
	end
	on(function() HUNT.openBook(E.player) end) E.play(2)
	local hud = P.click("swap") print("swap", hud) E.play(1) P.tap("Escape") E.play(1)
	E.report() E.unused("Hunt")
elseif what == "hunt" then
	local cat = (ask(admin, "Catalog") or {}).catalog
	for _, e in cat.entities do if e.id:match("^hunt:") then f2(e.id) E.play(6)
		for _ = 1, 3 do for _, d in w:GetService("Workspace"):GetDescendants() do if d._.class == "ProximityPrompt" and not d._.dead and d.Enabled and P.root() and d.Parent:IsA("BasePart") and (d.Parent.Position - P.root().Position).Magnitude < 150 then P.root().CFrame = E.lib.CFrame.new(d.Parent.Position + V.new(0, 3, 2)) E.hear(d, "Triggered", E.player) E.play(0.5) end end E.play(3) end
		local b = near(150)[1] if b then beside(b, 6) brawl(6, 150) hurt(b, 3) E.play(4) end heal() end end
	E.report() E.unused("Hunt")
end
