#!/usr/bin/env python3
"""Runs the skill rule tests (skills/SkillTests.lua, up to the parts that need hunting and spells) and the save
round trip of the weapon levels in the Luau command line:  python3 offline_test.py LUAU"""
import pathlib, subprocess, sys, tempfile
root = pathlib.Path(__file__).resolve().parents[1]
MODS = dict(SkillConfig="skills/SkillConfig.lua", SkillData="skills/SkillData.lua", SkillService="skills/SkillService.lua", SkillTests="skills/SkillTests.lua",
            WeaponData="src/shared/WeaponData.lua", AnimConfig="combat/AnimConfig.lua")
s = r'''
local function any() return setmetatable({}, { __index = function(t, k) return any() end, __call = function() return any() end }) end
local function any_() local t = {} return setmetatable(t, { __index = function() return any_() end, __call = function() return any_() end, __mul = function(a) return a end }) end
any = any_
Color3, Enum, CFrame, UDim2, NumberRange, Vector3 = any(), any(), any(), any(), any(), any()
warn = print
local I = {} -- instances: a name, children, attributes
I.__index = function(o, k) return rawget(I, k) or rawget(o, "kids")[k] end
local function inst(name) return setmetatable({ Name = name, kids = {}, attr = {}, Parent = true }, I) end
function I:FindFirstChild(n) return self.kids[n] end
function I:WaitForChild(n) return self.kids[n] or error("no " .. n) end
function I:GetAttribute(n) return self.attr[n] end
function I:SetAttribute(n, v) self.attr[n] = v end
function I:GetChildren() return {} end
function I:Destroy() end
Instance = { new = function(c) return inst(c) end }
local RS, SSS = inst("RS"), inst("SSS")
local signal = { Connect = function() end }
local players = { PlayerRemoving = signal, GetPlayers = function() return {} end }
workspace = inst("workspace")
game = { GetService = function(_, n) return n == "ReplicatedStorage" and RS or n == "ServerScriptService" and SSS or n == "Players" and players or inst(n) end }
task = { spawn = function() end, delay = function() end, wait = function() end, defer = function() end }
local SRC, LOADED = {}, {}
local function mod(parent, name) local m = inst(name) m.Parent = parent parent.kids[name] = m return m end
function require(m)
	if LOADED[m] == nil then LOADED[m] = SRC[m.Name](m) end
	return LOADED[m]
end
SRC.ItemData = function() return { Items = {} } end
SRC.Movesets = function() return any() end
'''
for n, p in MODS.items(): s += f'\nSRC["{n}"] = function(script)\n{(root / p).read_text(encoding="utf-8-sig")}\nend\n'
s += r'''
local skills = inst("Skills") skills.Parent = RS RS.kids.Skills = skills
mod(skills, "SkillConfig") mod(skills, "SkillData") mod(RS, "WeaponData") mod(RS, "AnimConfig") mod(RS, "ItemData") mod(RS, "Movesets")
local S = require(mod(SSS, "SkillService"))
local player = inst("Tester") player.Character = inst("Char")
local slot, said = {}, {}
S.init({ current = function() return slot end, notify = function(_, t) table.insert(said, t) end })
S.unpackInto(slot, { skills = { xp = { Strength = 500 } } }) -- a save from before weapon levels
S.onPlay(player, slot)
assert(slot.skills.xp.Strength == 500 and slot.skills.xp.Medium == 0 and next(slot.skills.weapons) == nil, "old save")
print(S.D.K.Skills.MaxLevel, (require(mod(SSS, "SkillTests")).run(S, nil, nil, player)))
S.addWeaponXP(player, "Katana", 1000, function() return 1 end)
local pack = S.pack(slot)
pack.weapons.Gone, pack.weapons.Mace = 50, 0 / 0
local again = {}
S.unpackInto(again, { skills = pack })
assert(again.skills.weapons.Katana == 1000 and again.skills.xp.Medium == 1000 and again.skills.weapons.Gone == nil and again.skills.weapons.Mace == nil, "save round trip")
assert(player:GetAttribute("WeaponXP_Katana") == 1000)
said = {}
local hits, adept = 0, nil
while S.weaponLevel(player, "Katana") < 65 do S.addWeaponXP(player, "Katana", 40, function() return 1 end) hits += 1 if not adept and S.weaponLevel(player, "Katana") >= 30 then adept = hits end end
print("40 xp a hit: adept after", adept, "hits, master after", hits, " weapon", S.D.levelForXp("Weapon", slot.skills.weapons.Katana), "class", S.level(player, "Medium"))
for _, t in ipairs(said) do if t:find("fight as") then print(t) end end
'''
with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f: f.write(s)
sys.exit(subprocess.call([sys.argv[1], f.name]))
