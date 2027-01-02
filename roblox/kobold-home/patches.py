"""The kobolds' home in the Old Workings of the Coal Cave, plugged into the creature base.
Installer: python3 roblox/loot/build_install.py --set kobold-home. Run it after install_kobolds.lua and after the mines (join_mines.lua included). No uploads."""
NAME = 'KoboldHome'
OUT = 'install_kobold_home.lua'
NEW = [('ServerScriptService.' + n, 'ModuleScript', 'roblox/src/server/%s.lua' % n) for n in ('KoboldSmall', 'KoboldDen', 'KoboldMind', 'KoboldHome')] + \
	[('ReplicatedStorage.' + n, 'ModuleScript', 'roblox/src/shared/%s.lua' % n) for n in ('KoboldData', 'KoboldLiving', 'KoboldTasks', 'KoboldPoses')] # the small ones, and how all of them move
MINDS = [
(r'''
return CreatureMinds
''',
r'''
local startBefore = CreatureMinds.start -- [ElysiumKoboldHome]
function CreatureMinds.start(world: any)
	startBefore(world)
	;(require(script.Parent:WaitForChild("KoboldHome")) :: any).start(world, CreatureMinds.Hunter)
end

return CreatureMinds
'''),
]
STRIKES = [ # what the small ones strike with is as small as they are
(r'''	REACH[kind], THICK[kind] = (require(script.Parent:WaitForChild("KoboldReach")) :: any)[who], 0.4
''',
r'''	REACH[kind], THICK[kind] = (require(script.Parent:WaitForChild("KoboldSmall")) :: any).reach(kind), 0.4 -- [ElysiumKoboldHome]
'''),
]
COMBAT = [ # those of one tribe do not wound each other: they fight side by side, and from both sides
(r'''	return f ~= attacker and f.char.Parent and f.state ~= "dead"
''',
r'''	local tribe = attacker.creature and attacker.char:GetAttribute("Tribe") -- [ElysiumKoboldHome]
	if tribe and f.char:GetAttribute("Tribe") == tribe then return false end
	return f ~= attacker and f.char.Parent and f.state ~= "dead"
'''),
]
SERVICE = [
(r'''	model:SetAttribute("Kind", kind)
''',
r'''	model:SetAttribute("Kind", kind)
	if def.tribe then model:SetAttribute("Tribe", def.tribe) end -- [ElysiumKoboldHome]
'''),
]
ADMIN = [ # F2, Entities: four rows, next to the kobolds themselves
(r'''		table.insert(list, { id = "creature:" .. kind .. ":calm", name = def.name .. " (calm)", desc = "The same, but it hunts nobody." })
	end
''',
r'''		table.insert(list, { id = "creature:" .. kind .. ":calm", name = def.name .. " (calm)", desc = "The same, but it hunts nobody." })
	end
	if ServerStorage:FindFirstChild("KoboldHome") then -- [ElysiumKoboldHome]
		for _, row in ipairs({ { "go", "Kobold home: go there", "Takes you to the Old Workings of the Coal Cave." }, { "learn", "Kobold home: they learn", "They know enough for one more young one." },
			{ "reset", "Kobold home: all eight again", "As on the first day." }, { "empty", "Kobold home: none left", "For trying how the home begins again." } }) do
			table.insert(list, { id = "kobolds:" .. row[1], name = row[2], desc = row[3] })
		end
	end
'''),
(r'''	local kind = opts.kind
	local n = count(opts.count)
''',
r'''	if type(opts.kind) == "string" and string.sub(opts.kind, 1, 8) == "kobolds:" then -- [ElysiumKoboldHome]
		local hook = ServerStorage:FindFirstChild("KoboldHome")
		if not hook then return { ok = false, msg = "The kobolds have no home in this place." } end
		return hook:Invoke(string.sub(opts.kind, 9), player)
	end
	local kind = opts.kind
	local n = count(opts.count)
'''),
]
PATCHES = [('ServerScriptService.CreatureMinds', MINDS), ('ServerScriptService.CreatureStrikes', STRIKES), ('ServerScriptService.CombatServer', COMBAT), ('ServerScriptService.CreatureService', SERVICE), ('ServerScriptService.AdminServer', ADMIN)]
