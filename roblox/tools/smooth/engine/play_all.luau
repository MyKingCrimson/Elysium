-- Plays through the F2 menu: a character, every creature, animal, person, vein, spell, wound, horse and school once. Argument: a pattern of entities to keep to.
local P = require("./player")
local E, w, server = P.E, P.E.world, P.server
local only = ...
local RS, ask = w:GetService("ReplicatedStorage"), P.ask
P.start()
local admin = RS.AdminRemote
local got = ask(admin, "Catalog")
print("catalog", got and got.ok, got and got.msg)
if not (got and got.ok) then E.report() return end
local cat = got.catalog
local function heal() ask(admin, "Heal") end
local function root() local c = E.player.Character return c and c:FindFirstChild("HumanoidRootPart") end
local seen = {}
local function spawnOne(e)
	local r = ask(admin, "SpawnEntity", { kind = e.id, count = 1 })
	seen[e.id] = r and r.ok
	print(("%6.1f %-34s %s"):format(os.clock(), e.id, r and r.msg or "?"))
	if not (r and r.ok) then print("NOT", e.id, r and r.msg) end
	return r and r.ok
end
for _, e in cat.entities do
	if only and not (e.id:match(only) or (only == "misc" and not e.id:match("^%a+:"))) then continue end
	local living = e.id:match("^creature:") or e.id:match("^animal:") or e.id:match("^amaria:") or e.id:match("^kobolds:") or e.id:match("^hunt:")
	if e.id:match("^hunt:") and e.id:match(":%d") then continue end
	E.what = e.id
	local at = root() and root().CFrame
	if spawnOne(e) then
		E.play(if living then 3 else 0.4)
		if living then for _, k in { "MouseButton1", "MouseButton1", "Q", "MouseButton2", "F", "MouseButton1" } do P.tap(k) E.play(0.9) end end
		if living then
			-- then it dies under your hand
			for _, m in w:GetService("CollectionService"):GetTagged("AdminSpawned") do
				local h = m:FindFirstChildOfClass("Humanoid")
				if h and h.Health > 0 then E.run(function() h:TakeDamage(h.MaxHealth * 0.5) end, server) E.play(1) E.run(function() h:TakeDamage(h.MaxHealth * 2) end, server) end
			end
			E.play(3)
			heal()
		end
		ask(admin, "Clear")
		E.play(0.2)
	end
	if at and root() then root().CFrame = at elseif not root() then E.play(8) end
end
if not only or only == "misc" then
	E.what = "strikes, wounds, spells"
	for _, kind in { "Bruise", "Wound", "Break", "Mix" } do print(kind, (ask(admin, "Injure", kind) or {}).msg) E.play(1) end
	heal()
	for _, op in { "burn", "clear" } do print("oil", (ask(admin, "OilFire", op) or {}).msg) E.play(4) end
	for i = 1, 3 do ask(admin, "SpawnHorse", { count = 1 }) end
	E.play(2)
	print("course", (ask(admin, "TraverseCourse") or {}).msg, (ask(admin, "LootBag") or {}).msg)
	E.play(2)
	ask(admin, "Clear")
end
E.report()
for _, n in { "Amaria", "Creature", "Drake", "Kobold", "Boulder", "Hunt", "Oil", "FaceGuard", "FaceBake", "RaceBodies", "Skill", "Combat", "Riding", "HorseGait", "Ship", "Sailor", "Crew", "Strike", "Cloth" } do E.unused(n) end
