#!/usr/bin/env python3
"""-> ../install/cave_doors_2.lua.   python3 build_cavedoors2.py"""
import pathlib, subprocess
here = pathlib.Path(__file__).resolve().parent; BEFORE = '825f76f6'  # as cave_doors.lua leaves them
q = lambda s: '[==[\n' + s + ']==]'; P = []
a = subprocess.run(['git', 'show', f'{BEFORE}:./MineConfig.lua'], cwd=here, capture_output=True, text=True, check=True).stdout.splitlines(True); b = (here / 'MineConfig.lua').read_text().splitlines(True)
assert len(a) == len(b)
for x, y in zip(a, b):
    if x != y: P.append(('ReplicatedStorage.Mines.MineConfig', x, y))
P.append(('ServerScriptService.TravelService', '''	char:PivotTo(cf)
	root.AssemblyLinearVelocity = Vector3.zero
	task.wait(CONFIG.hold)
''', '''	char:PivotTo(cf)
	root.AssemblyLinearVelocity = Vector3.zero
	player:SetAttribute("TravelLook", Vector3.new(cf.LookVector.X, os.clock() % 1000, cf.LookVector.Z)) -- TravelLook (client) turns the camera
	task.wait(CONFIG.hold)
'''))
P.append(('ServerScriptService.MiningService', '''	if not (cave and root) then return end
	if not admin and cave.minLevel and S.level(player, "Mining") < cave.minLevel then
''', '''	if not (cave and root) then
		if root then S.notify(player, "The rock is silent: this way is not open yet.") end
		return
	end
	local short = cave.minLevel and S.level(player, "Mining") < cave.minLevel
	if short and not admin and player:GetAttribute("IsAdmin") then -- the owner looks at the place; everybody else needs the level
		S.notify(player, ("You pass as an admin. Others need Mining %d here."):format(cave.minLevel))
	elseif short and not admin then
'''))
P.append(('ServerScriptService.CraftServer', '''				if player:GetAttribute("InCave") or os.clock() - (last[player] or -9) < 4 then return end
''', '''				if os.clock() - (last[player] or -9) < 4 then return end -- these doors stand in the open: an old InCave must not keep one out
'''))
for _, x, y in P: assert y not in x
text = (here / 'cavedoors2-template.lua').read_text().replace('--PATCHES\n', ''.join(f'\t{{ "{p}", {q(x)}, {q(y)} }},\n' for p, x, y in P)).replace('--LOOK\n', (here.parent / 'src/client/TravelLook.client.lua').read_text())
(here.parent / 'install/cave_doors_2.lua').write_text(text); print(len(text), 'characters,', len(P), 'changes')
