-- the lamp at the belt (LampService), behind the real cards, stances and fear and the stand-in fight of abilities.test.luau
local S, B, Perks = require({ __mod = "StanceService" }), require({ __mod = "BodyConfig" }), require({ __mod = "PerkDeck" })
local N = B.Lamp
CARDS.bind(setmetatable({ maxPoise = 100, night = function() return false end, fire = function() return false end, rise = function() return true end, finish = function() end }, { __index = FX }))
CARDS.send = function() end
svc.ClockTime = 12
svc.GetServerTimeNow = nil
FX.of = function(char) for _, f in ipairs(all) do if f.char == char then return f end end return nil end
local attrs
local function fresh(...)
	all, attrs = {}, {} T += 1e4
	local f, cards = man(vec(0, 3, 0), "Sword"), {}
	for _, id in ipairs({ ... }) do cards[id] = true end
	f.player = { Parent = true, Character = f.char, cards = cards, IsA = function() return true end, GetAttribute = function(_, k) return attrs[k] end, SetAttribute = function(_, k, v) attrs[k] = v end }
	f.cards, f.char.FindFirstChildWhichIsA, LAMP = cards, function() return nil end, nil
	H.spawned(f)
	return f
end
local function go(s) for _ = 1, math.ceil(s / 0.04 - 1e-6) do run(0.04) for _, f in ipairs(all) do H.tick(f) end end end
local function ask(f, w) T += 1 return S.request(f.player, { want = w }) end
local function at(f, k) return f.char:GetAttribute(k) end
local f = fresh() ask(f, "lampOn") check("not by day", LAMP == nil and not at(f, "Lamp"))
svc.ClockTime = 22 ask(f, "lampOn") check("at night", LAMP ~= nil and at(f, "Lamp") == true) check("noticed from further", near(at(f, "Notice"), N.notice) and near(at(f, "NoticeWild"), N.notice))
ask(f, "crouch") check("less so while crouched", near(at(f, "Notice"), N.notice * B.Stance.Crouch.notice)) ask(f, "lampOff") check("out", LAMP.gone and not at(f, "Lamp") and near(at(f, "Notice"), B.Stance.Crouch.notice)) ask(f, "stand") check("nothing left", at(f, "Notice") == nil)
ask(f, "lampOn") svc.ClockTime = 12 go(0.1) check("the morning puts it out", LAMP.gone and not at(f, "Lamp"))
svc.ClockTime = 22 ask(f, "lampOn") f.char:SetAttribute("Swim", "top") go(0.1) check("and water", LAMP.gone) LAMP = nil ask(f, "lampOn") check("nor lit in it", LAMP == nil)
svc.ClockTime = 12 f = fresh("LongerLight") attrs.InCave = "Coal" ask(f, "lampOn") go(0.1) check("Longer Light underground", near(LAMP.light.Range, N.range * N.longer)) svc.ClockTime = 22 attrs.InCave = nil go(0.1) check("not under the sky", near(LAMP.light.Range, N.range))
f = fresh() ask(f, "lampOn") B.On.lamp = 0 go(0.1) check("switched off", LAMP.gone) LAMP = nil ask(f, "lampOn") check("and stays out", LAMP == nil) B.On.lamp = 1
check("its text names the number", Perks.ById.LongerLight.effect:find(tostring(math.round((N.longer - 1) * 100)))) check("works", C.Perks.Working.LongerLight)
print(("lamp: %d passed, %d failed"):format(pass, fail)) assert(#warned == 0, warned[1])
if fail > 0 then error("failed") end
