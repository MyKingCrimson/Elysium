#!/usr/bin/env python3
"""Builds install_fighting.lua: the Studio command-bar installer for limb
damage, fighting styles, hit reactions, the low-health idle, perception
effects and the extra riding styles.

    python3 roblox/install/build_install_fighting.py               # write the installer
    python3 roblox/install/build_install_fighting.py --apply-repo  # also patch the repo copies

The installer puts the new modules in place and patches four existing scripts
in place (CombatServer, CombatClient, GameServer, EquipmentClient). Each patch
is skipped when its marker is already there, so it is safe to run twice and
keeps edits other threads made to those scripts. Run it after
install_ui.lua and install_equipment.lua (and again if either is re-run).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "src")
OUT = os.path.join(HERE, "install_fighting.lua")

# (studio parent, name, class, repo path)
MODULES = [
    ("ReplicatedStorage", "LimbData", "ModuleScript", "shared/LimbData.lua"),
    ("ReplicatedStorage", "FightingStyles", "ModuleScript", "shared/FightingStyles.lua"),
    ("ReplicatedStorage", "HitReactions", "ModuleScript", "shared/HitReactions.lua"),
    ("ReplicatedStorage", "CharacterLayers", "ModuleScript", "shared/CharacterLayers.lua"),
    ("ReplicatedStorage", "RidingStylesExtra", "ModuleScript", "shared/RidingStylesExtra.lua"),
    ("ServerScriptService", "LimbService", "ModuleScript", "server/LimbService.lua"),
    ("ServerScriptService", "StyleService", "ModuleScript", "server/StyleService.lua"),
    ("StarterPlayerScripts", "ConditionClient", "LocalScript", "client/ConditionClient.client.lua"),
    ("StarterPlayerScripts", "StyleClient", "LocalScript", "client/StyleClient.client.lua"),
]

TAG = "[ElysiumFight]"
P = []


def patch(parent, name, path, label, marker, anchor, replacement, mode="first"):
    P.append((parent, name, path, label, marker, anchor, replacement, mode))


# --- CombatServer ------------------------------------------------------------
CS = ("ServerScriptService", "CombatServer", "server/CombatServer.server.lua")
patch(*CS, "CombatServer: require limbs and styles", TAG + " limb damage",
      'local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))\n',
      'local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))\n'
      '-- ' + TAG + ' limb damage and fighting styles\n'
      'local LIMBS = require(game:GetService("ServerScriptService"):WaitForChild("LimbService"))\n'
      'local STYLES = require(ReplicatedStorage:WaitForChild("FightingStyles"))\n'
      'require(game:GetService("ServerScriptService"):WaitForChild("StyleService"))\n'
      '-- the held weapon as fought in the fighter\'s chosen style (FightStyle attribute)\n'
      'local function styledWeapon(f)\n'
      '\treturn STYLES.resolve(f.weapon, f.char:GetAttribute("FightStyle")) or WEAPONS[f.weapon]\n'
      'end\n')
patch(*CS, "CombatServer: track limbs", "LIMBS.track(char)",
      "\tfighters[char] = f\n",
      "\tfighters[char] = f\n\tLIMBS.track(char) -- " + TAG + "\n")
patch(*CS, "CombatServer: speed follows the legs", 'GetAttributeChangedSignal("MoveMul")',
      '\tchar:GetAttributeChangedSignal("CarrySlow"):Connect(function() updateSpeed(f) end)\n',
      '\tchar:GetAttributeChangedSignal("CarrySlow"):Connect(function() updateSpeed(f) end)\n'
      '\tchar:GetAttributeChangedSignal("MoveMul"):Connect(function() updateSpeed(f) end) -- ' + TAG + '\n'
      '\tchar:GetAttributeChangedSignal("NoSprint"):Connect(function() updateSpeed(f) end)\n')
patch(*CS, "CombatServer: hurt legs slow you", 'GetAttribute("MoveMul") or 1)',
      '\t\tf.hum.WalkSpeed = math.max(4, (w and w.WalkSpeed or CFG.WalkSpeed)\n'
      '\t\t\t+ ((f.sprinting and f.state == "idle") and CFG.SprintBonus or 0)',
      '\t\tf.hum.WalkSpeed = math.max(4, (w and w.WalkSpeed or CFG.WalkSpeed) * (f.char:GetAttribute("MoveMul") or 1) -- ' + TAG + ' hurt legs\n'
      '\t\t\t+ ((f.sprinting and f.state == "idle" and not f.char:GetAttribute("NoSprint")) and CFG.SprintBonus or 0)')
patch(*CS, "CombatServer: a hurt core staggers longer", 'GetAttribute("StunMul")',
      "if not armored then stun(target, CFG.HitStun) end",
      'if not armored then stun(target, CFG.HitStun * (target.char:GetAttribute("StunMul") or 1)) end -- ' + TAG)
patch(*CS, "CombatServer: clean hits hurt a region", "attacker.chain, false)",
      "\t\t\tapplyDamage(target, dmg)\n",
      "\t\t\tapplyDamage(target, dmg)\n"
      "\t\t\tlocal limbRegion = LIMBS.hit(target.char, attacker.char, atk, kind, attacker.chain, false) -- " + TAG + "\n")
patch(*CS, "CombatServer: hit event carries the region", '"Hit", target.char, attacker.char',
      '\t\t\tremote:FireAllClients("Hit", target.char)\n',
      '\t\t\tremote:FireAllClients("Hit", target.char, attacker.char, limbRegion, kind, atk.Finisher == true) -- ' + TAG + '\n')
patch(*CS, "CombatServer: blocked hits jar the arms", "attacker.chain, true)",
      "\t\t\tapplyDamage(target, atk.Damage * CFG.BlockChip)\n",
      "\t\t\tapplyDamage(target, atk.Damage * CFG.BlockChip)\n"
      "\t\t\tLIMBS.hit(target.char, attacker.char, atk, kind, attacker.chain, true) -- " + TAG + "\n"
      '\t\t\tremote:FireAllClients("Blocked", target.char, attacker.char)\n')
patch(*CS, "CombatServer: swing in the chosen style", "local weapon = styledWeapon(f)",
      "function attack(f, kind)\n\tlocal weapon = WEAPONS[f.weapon]\n",
      "function attack(f, kind)\n\tlocal weapon = styledWeapon(f) -- " + TAG + " fighting style\n")
patch(*CS, "CombatServer: hurt arms swing slower", "LIMBS.scaleAttack(f.char",
      "\tlocal atk = getAttack(weapon, kind, finisher)\n",
      "\tlocal atk = LIMBS.scaleAttack(f.char, getAttack(weapon, kind, finisher)) -- " + TAG + " hurt arms\n")
patch(*CS, "CombatServer: combo length from the style", "styledWeapon(f).Chain",
      "WEAPONS[f.weapon].Chain", "styledWeapon(f).Chain", mode="all")
patch(*CS, "CombatServer: feint window from the style", "styledWeapon(f).Light.Windup",
      "WEAPONS[f.weapon].Light.Windup", "styledWeapon(f).Light.Windup")
patch(*CS, "CombatServer: hurt torso breathes slower", '"ResolveRegenMul"',
      "f.resolve = math.min(CFG.MaxResolve, f.resolve + CFG.ResolveRegen * dt)",
      'f.resolve = math.min(CFG.MaxResolve, f.resolve + CFG.ResolveRegen * (char:GetAttribute("ResolveRegenMul") or 1) * dt) -- ' + TAG)
patch(*CS, "CombatServer: hurt core steadies slower", '"PoiseRegenMul"',
      "f.poise = math.min(CFG.MaxPoise, f.poise + CFG.PoiseRegen * dt)",
      'f.poise = math.min(CFG.MaxPoise, f.poise + CFG.PoiseRegen * (char:GetAttribute("PoiseRegenMul") or 1) * dt) -- ' + TAG)

patch(*CS, "CombatServer: no PvP on the Gilded Path", "inNoPvP",
      "local function findTargets(attacker, range, cone)\n",
      "-- " + TAG + " no player-vs-player hits inside parts tagged NoPvP (the Gilded Path);\n"
      "-- dummies and mobs can still be hit there\n"
      'local CollectionService = game:GetService("CollectionService")\n'
      "local function inNoPvP(pos)\n"
      '\tfor _, part in ipairs(CollectionService:GetTagged("NoPvP")) do\n'
      '\t\tif part:IsA("BasePart") then\n'
      "\t\t\tlocal p = part.CFrame:PointToObjectSpace(pos)\n"
      "\t\t\tlocal h = part.Size / 2\n"
      "\t\t\tif math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z then return true end\n"
      "\t\tend\n"
      "\tend\n"
      "\treturn false\n"
      "end\n\n"
      "local function findTargets(attacker, range, cone)\n")
patch(*CS, "CombatServer: skip PvP targets in no-PvP zones", "attacker.player and (inNoPvP",
      'if f ~= attacker and char.Parent and f.state ~= "dead" then',
      'if f ~= attacker and char.Parent and f.state ~= "dead"\n'
      '\t\t\tand not (f.player and attacker.player and (inNoPvP(f.root.Position) or inNoPvP(attacker.root.Position))) then -- ' + TAG)

# --- CombatClient ------------------------------------------------------------
CC = ("StarterPlayerScripts", "CombatClient", "client/CombatClient.client.lua")
patch(*CC, "CombatClient: require layers and styles", "CharacterLayers",
      'local LOCO = require(ReplicatedStorage:WaitForChild("Locomotion"))\n',
      'local LOCO = require(ReplicatedStorage:WaitForChild("Locomotion"))\n'
      '-- ' + TAG + ' hit reactions / hurt poses (ConditionClient) and fighting styles\n'
      'local LAYERS = require(ReplicatedStorage:WaitForChild("CharacterLayers"))\n'
      'local STYLES = require(ReplicatedStorage:WaitForChild("FightingStyles"))\n')
patch(*CC, "CombatClient: apply the extra layers", "LAYERS.apply(char",
      "\t\t\tjs.joint.Transform = move * combat\n",
      "\t\t\tjs.joint.Transform = LAYERS.apply(char, key, js.joint, move * combat) -- " + TAG + "\n")
patch(*CC, "CombatClient: style idle stance", 'STYLES.pose("Idle"',
      "ANIM.Idle[weapon]", 'STYLES.pose("Idle", weapon, char)', mode="all")
patch(*CC, "CombatClient: style guard", 'STYLES.pose("Guard", weapon, char)',
      "ANIM.Guard[weapon]", 'STYLES.pose("Guard", weapon, char)', mode="all")
patch(*CC, "CombatClient: swings start from the style guard", 'STYLES.pose("Guard", weaponName, char)',
      "local guardPose = ANIM.Guard[weaponName] or {}",
      'local guardPose = STYLES.pose("Guard", weaponName, char) or {}')
patch(*CC, "CombatClient: swings in the style", "local styled = STYLES.resolve",
      "\tlocal data = WEAPONS[weaponName] and WEAPONS[weaponName][kind]\n",
      '\tlocal styled = STYLES.resolve(weaponName, char:GetAttribute("FightStyle")) -- ' + TAG + '\n'
      '\tlocal data = styled and styled[kind]\n')
patch(*CC, "CombatClient: new style, new guard", 'r.style ~= model:GetAttribute("FightStyle")',
      "if weapon and r.weapon ~= weapon then guard(model, 0.25) end",
      'if weapon and (r.weapon ~= weapon or r.style ~= model:GetAttribute("FightStyle")) then -- ' + TAG + '\n'
      '\t\t\t\t\tr.style = model:GetAttribute("FightStyle")\n'
      '\t\t\t\t\tguard(model, 0.25)\n'
      '\t\t\t\tend')

# --- GameServer --------------------------------------------------------------
GS = ("ServerScriptService", "GameServer", "server/GameServer.server.lua")
patch(*GS, "GameServer: styles and limb treatment", TAG + " fighting styles",
      "local function container(inv, name)\n",
      "-- " + TAG + " fighting styles saved per character; bandages treat hurt limbs\n"
      'local LIMBS = require(game:GetService("ServerScriptService"):WaitForChild("LimbService"))\n'
      'require(game:GetService("ServerScriptService"):WaitForChild("StyleService")).init({ current = current, notify = notify })\n\n'
      "local function container(inv, name)\n")
patch(*GS, "GameServer: save styles", "styles = c.styles, -- " + TAG,
      "deaths = c.deaths, proficiencies = c.proficiencies, attributes = c.attributes,\n",
      "deaths = c.deaths, proficiencies = c.proficiencies, attributes = c.attributes,\n"
      "\t\t\t\tstyles = c.styles, -- " + TAG + "\n")
patch(*GS, "GameServer: load styles", 'styles = type(c.styles) == "table"',
      "deaths = c.deaths or 0, proficiencies = c.proficiencies or {}, attributes = c.attributes or { Strength = 0, Vigor = 0 },\n",
      "deaths = c.deaths or 0, proficiencies = c.proficiencies or {}, attributes = c.attributes or { Strength = 0, Vigor = 0 },\n"
      '\t\t\t\tstyles = type(c.styles) == "table" and c.styles or {}, -- ' + TAG + "\n")
patch(*GS, "GameServer: bandages work on hurt limbs", "not LIMBS.isHurt(char)",
      '\tif hum.Health >= hum.MaxHealth then\n\t\tnotify(player, "You are not hurt.")',
      '\tif hum.Health >= hum.MaxHealth and not LIMBS.isHurt(char) then -- ' + TAG + ' hurt limbs count\n\t\tnotify(player, "You are not hurt.")')
patch(*GS, "GameServer: instant heals treat limbs", "LIMBS.treat(char, use.heal)",
      "\t\thum.Health = math.min(hum.MaxHealth, hum.Health + use.heal)\n",
      "\t\thum.Health = math.min(hum.MaxHealth, hum.Health + use.heal)\n"
      "\t\tLIMBS.treat(char, use.heal) -- " + TAG + "\n")
patch(*GS, "GameServer: bandaging treats limbs", "LIMBS.treat(char, per)",
      "\t\t\thum.Health = math.min(hum.MaxHealth, hum.Health + per)\n",
      "\t\t\thum.Health = math.min(hum.MaxHealth, hum.Health + per)\n"
      "\t\t\tLIMBS.treat(char, per) -- " + TAG + "\n")

# --- EquipmentClient: limb condition in the Body / X-ray tab ------------------
EC = ("StarterPlayerScripts", "EquipmentClient", "client/EquipmentClient.client.lua")
patch(*EC, "EquipmentClient: require limb data", TAG + " limb condition",
      'local BODY = require(ReplicatedStorage:WaitForChild("BodyData"))\n',
      'local BODY = require(ReplicatedStorage:WaitForChild("BodyData"))\n'
      'local LIMB = require(ReplicatedStorage:WaitForChild("LimbData")) -- ' + TAG + ' limb condition in the Body tab\n'
      'local LIMB_WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))\n')
patch(*EC, "EquipmentClient: Fighting styles button", "Fighting styles",
      'local rbCap = UI.keycap("RB", { LayoutOrder = 9, Visible = false, Parent = tabRow })\n',
      'local rbCap = UI.keycap("RB", { LayoutOrder = 9, Visible = false, Parent = tabRow })\n'
      '-- ' + TAG + ' opens the fighting style picker (StyleClient)\n'
      'tabRow.Size = UDim2.fromOffset(680, 40)\n'
      'UI.button("Fighting styles", function()\n'
      '\tlocal sc = player.PlayerScripts:FindFirstChild("StyleClient")\n'
      '\tlocal hook = sc and sc:FindFirstChild("ToggleStyles")\n'
      '\tif hook then hook:Fire() end\n'
      'end, { LayoutOrder = 10, Size = UDim2.fromOffset(180, 38), Parent = tabRow }, "ghost")\n')
patch(*EC, "EquipmentClient: wider region counts", "fromOffset(150, 18), -- " + TAG,
      "\t\tSize = UDim2.fromOffset(60, 18),\n",
      "\t\tSize = UDim2.fromOffset(150, 18), -- " + TAG + " room for the condition word\n")
patch(*EC, "EquipmentClient: condition beside each region", "limb condition next to the slot count",
      '\t\trb.count.Text = ("%d / %d"):format(used, #r.slots)\n',
      '\t\trb.count.Text = ("%d / %d"):format(used, #r.slots)\n'
      '\t\tdo -- ' + TAG + ' limb condition next to the slot count\n'
      '\t\t\tlocal cond = LIMB.describe(player.Character, id)\n'
      '\t\t\tif cond and cond.cond.id ~= "healthy" then\n'
      '\t\t\t\trb.count.Text = (\'<font color="#%s">%s</font>   %s\'):format(cond.cond.color:ToHex(), string.upper(cond.cond.word), rb.count.Text)\n'
      '\t\t\tend\n'
      '\t\tend\n')
patch(*EC, "EquipmentClient: condition section in the region detail", "condition of this region",
      '\tadd(UI.divider({ Size = UDim2.new(1, 0, 0, 14) }, { align = "left" }))\n'
      '\tadd(UI.text("Label", "Upgrade slots", { Size = UDim2.new(1, 0, 0, 20) }))\n',
      '\tdo -- ' + TAG + ' condition of this region (limb damage)\n'
      '\t\tlocal ch = player.Character\n'
      '\t\tlocal held = ch and LIMB_WEAPONS[ch:GetAttribute("Weapon") or ""]\n'
      '\t\tlocal cond = LIMB.describe(ch, r.id, held and held.TwoHanded == true)\n'
      '\t\tif cond then\n'
      '\t\t\tadd(UI.divider({ Size = UDim2.new(1, 0, 0, 14) }, { align = "left" }))\n'
      '\t\t\tlocal head = add(UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22) }))\n'
      '\t\t\tUI.text("Label", "Condition", { Size = UDim2.new(0.5, 0, 1, 0), Parent = head })\n'
      '\t\t\tUI.text("Label", cond.cond.word .. ("  %d / %d"):format(cond.hp, LIMB.CFG.MaxHP), {\n'
      '\t\t\t\tAnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0.5, 0, 1, 0),\n'
      '\t\t\t\tTextXAlignment = Enum.TextXAlignment.Right, TextColor3 = cond.cond.color, Parent = head,\n'
      '\t\t\t})\n'
      '\t\t\tlocal barBack = add(UI.new("Frame", { Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = C.Black, BorderSizePixel = 0 }))\n'
      '\t\t\tUI.stroke(barBack, C.Line)\n'
      '\t\t\tUI.new("Frame", { Size = UDim2.new(math.clamp(cond.hp / LIMB.CFG.MaxHP, 0, 1), 0, 1, 0), BackgroundColor3 = cond.cond.color, BorderSizePixel = 0, Parent = barBack })\n'
      '\t\t\tif #cond.lines == 0 then\n'
      '\t\t\t\tadd(UI.text("Small", "No lasting harm.", { FontFace = UI.Font.BodyItalic, TextColor3 = C.Muted, Size = UDim2.new(1, 0, 0, 20) }))\n'
      '\t\t\tend\n'
      '\t\t\tfor _, line in ipairs(cond.lines) do\n'
      '\t\t\t\tadd(UI.text("Small", "·  " .. line, { TextSize = 13, Size = UDim2.new(1, 0, 0, 18) }))\n'
      '\t\t\tend\n'
      '\t\tend\n'
      '\tend\n'
      '\tadd(UI.divider({ Size = UDim2.new(1, 0, 0, 14) }, { align = "left" }))\n'
      '\tadd(UI.text("Label", "Upgrade slots", { Size = UDim2.new(1, 0, 0, 20) }))\n')
patch(*EC, "EquipmentClient: hurt regions glow in the X-ray", "hurt regions glow",
      "\t\t\tif u then map[regionId] = u.tint or BODY.CFG.Installed break end\n\t\tend\n\tend\n",
      "\t\t\tif u then map[regionId] = u.tint or BODY.CFG.Installed break end\n\t\tend\n\tend\n"
      "\t-- " + TAG + " hurt regions glow in their condition colour (over upgrades)\n"
      "\tfor _, id in ipairs(LIMB.Regions) do\n"
      "\t\tlocal cond = LIMB.describe(player.Character, id)\n"
      '\t\tif cond and cond.cond.id ~= "healthy" then map[id] = cond.cond.color end\n'
      "\tend\n")
patch(*EC, "EquipmentClient: Body tab follows limb damage live", "follows limb damage live",
      "-- touch: a Gear button beside Bag and Menu (top right)\n",
      "-- " + TAG + " the Body tab follows limb damage live (at most twice a second)\n"
      "do\n"
      "\tlocal pending = false\n"
      "\tlocal function watchLimbs(char)\n"
      "\t\tchar.AttributeChanged:Connect(function(name)\n"
      '\t\t\tif not isOpen or pending then return end\n'
      '\t\t\tif name:sub(1, 5) ~= "Limb_" and name:sub(1, 11) ~= "LimbBroken_" then return end\n'
      "\t\t\tpending = true\n"
      "\t\t\ttask.delay(0.5, function()\n"
      "\t\t\t\tpending = false\n"
      "\t\t\t\tif not isOpen then return end\n"
      '\t\t\t\tif tab == "Body" then renderRegionDetail() else paintRegionButtons() end\n'
      "\t\t\t\tif pv then pv:setRegionTints(regionTints()) end\n"
      "\t\t\tend)\n"
      "\t\tend)\n"
      "\tend\n"
      "\tplayer.CharacterAdded:Connect(watchLimbs)\n"
      "\tif player.Character then watchLimbs(player.Character) end\n"
      "end\n\n"
      "-- touch: a Gear button beside Bag and Menu (top right)\n")


# ---------------------------------------------------------------------------
def long_string(text):
    level = 2
    while ("]" + "=" * level + "]") in text:
        level += 1
    eq = "=" * level
    return "[" + eq + "[" + text + "]" + eq + "]"


def apply_repo():
    for parent, name, path, label, marker, anchor, repl, mode in P:
        fp = os.path.join(SRC, path)
        s = open(fp, encoding="utf-8").read()
        if marker in s:
            print("repo: already there:", label)
            continue
        if s.count(anchor) == 0:
            sys.exit("repo: anchor not found for " + label)
        if mode != "all" and s.count(anchor) > 1:
            sys.exit("repo: anchor not unique for " + label)
        s = s.replace(anchor, repl) if mode == "all" else s.replace(anchor, repl, 1)
        open(fp, "w", encoding="utf-8").write(s)
        print("repo: patched", label)


HEADER = """-- Elysium: Ringbearers — install limb damage, fighting styles, hit reactions,
-- the low-health idle, perception effects and six more riding styles.
-- Generated by roblox/install/build_install_fighting.py; edit the sources under roblox/src, not this file.
-- Paste into Studio's command bar (View > Command Bar) and press Enter.
-- Run install_ui.lua and install_equipment.lua first.
-- Adds: ReplicatedStorage.LimbData, FightingStyles, HitReactions, CharacterLayers, RidingStylesExtra;
--       ServerScriptService.LimbService, StyleService; StarterPlayerScripts.ConditionClient, StyleClient.
-- Patches in place (each patch runs once, and is skipped if already there):
--   CombatServer, CombatClient, GameServer, EquipmentClient.
-- Running it twice is safe. If install_ui.lua or install_equipment.lua is run again later, run this again after them.
local SP = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local parents = { ReplicatedStorage = RS, ServerScriptService = SSS, StarterPlayerScripts = SP }
local function put(parentName, name, class, source)
	local parent = parents[parentName]
	local old = parent:FindFirstChild(name)
	if old then old:Destroy() end
	local s = Instance.new(class)
	s.Name = name
	s.Source = source
	s.Parent = parent
	print(("Elysium Fight: installed %s.%s (%d chars)"):format(parentName, name, #source))
end
local problems = 0
local function patch(parentName, name, label, marker, anchor, replacement, all)
	local obj = parents[parentName]:FindFirstChild(name) or parents[parentName]:FindFirstChild(name, true)
	if not obj then warn("Elysium Fight: " .. parentName .. "." .. name .. " not found (run install_ui.lua / install_equipment.lua first)") problems += 1 return end
	local s = obj.Source
	if s:find(marker, 1, true) then print("Elysium Fight: " .. label .. " already there") return end
	local i, j = s:find(anchor, 1, true)
	if not i then warn("Elysium Fight: could not place " .. label .. " (anchor not found)") problems += 1 return end
	local outText, from = {}, 1
	repeat
		table.insert(outText, s:sub(from, i - 1))
		table.insert(outText, replacement)
		from = j + 1
		if not all then break end
		i, j = s:find(anchor, from, true)
	until not i
	table.insert(outText, s:sub(from))
	obj.Source = table.concat(outText)
	print("Elysium Fight: patched " .. label)
end
"""

FOOTER = """if problems == 0 then
	print("Elysium Fight: done. Press Play. K opens Fighting Styles; open C > Body to see limb condition in the X-ray.")
else
	warn(("Elysium Fight: finished with %d problem(s), see above."):format(problems))
end
"""


def build():
    out = [HEADER]
    for parent, name, cls, path in MODULES:
        src = open(os.path.join(SRC, path), encoding="utf-8").read()
        out.append('put("%s", "%s", "%s", %s)\n' % (parent, name, cls, long_string(src)))
    for parent, name, path, label, marker, anchor, repl, mode in P:
        out.append('patch("%s", "%s", %s, %s, %s, %s, %s)\n' % (
            parent, name, long_string(label), long_string(marker), long_string(anchor), long_string(repl),
            "true" if mode == "all" else "false"))
    out.append(FOOTER)
    open(OUT, "w", encoding="utf-8").write("".join(out))
    print("wrote", OUT)


if __name__ == "__main__":
    if "--apply-repo" in sys.argv:
        apply_repo()
    build()
