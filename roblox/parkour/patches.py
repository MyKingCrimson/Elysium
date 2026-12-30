"""The baked dashes and parkour moves: MoveBank, the Locomotion that plays them, the weapon class handed to it,
and a fixed distance between the body and a wall it runs on (the feet are solved for it).
Installer: python3 roblox/loot/build_install.py --set parkour"""
NAME = 'Moves'
OUT = 'install_moves.lua'
NEW = [
    ('ReplicatedStorage.MoveBank', 'ModuleScript', 'roblox/src/shared/MoveBank.lua'),
    ('ReplicatedStorage.Locomotion', 'ModuleScript', 'roblox/src/shared/Locomotion.lua'),
]
CONFIG = [
('''		Stick = 3, -- push into the wall so corners do not shake you off
''',
'''		Stick = 6, -- fastest pull toward the wall (or off it) to stay StandOff away
		StandOff = 1.45, -- from the body's centre to the wall: MoveBank's feet are placed for it
'''),
('''		Reach = 2.4,
''',
'''		Reach = 2.4,
		StandOff = 1.35, -- as in WallRun
'''),
]
CLIENT = [
('''-- per-frame simulation -------------------------------------------------------------
''',
'''-- per-frame simulation -------------------------------------------------------------
-- how fast to close in on a wall (below 0: back off) so the body keeps its distance
local function pull(hit, standOff)
	local stick = CFG.WallRun.Stick
	return math.clamp(((root.Position - hit.Position):Dot(hit.Normal) - standOff) * 12, -stick, stick)
end
'''),
('''UP * vy - n * W.Stick)''', '''UP * vy - n * pull(hit, W.StandOff))'''),
('''(1 - u * u)) - wall.normal * CFG.WallRun.Stick)''', '''(1 - u * u)) - wall.normal * pull(hit, C.StandOff))'''),
]
COMBAT = [
('''			opts.carry = wantCarry and carryClass or nil
''',
'''			opts.carry = wantCarry and carryClass or nil
			opts.hold = carryClass
'''),
]
PATCHES = [
    ('ReplicatedStorage.Parkour', CONFIG),
    ('StarterPlayer.StarterPlayerScripts.ParkourClient', CLIENT),
    ('StarterPlayer.StarterPlayerScripts.CombatClient', COMBAT),
]
if __name__ == "__main__":  # the repo's own copies
    import pathlib
    here = pathlib.Path(__file__).resolve().parent
    for f, hunks in ((here / "Parkour.lua", CONFIG), (here / "ParkourClient.client.lua", CLIENT)):
        s = f.read_text(encoding="utf-8")
        for a, r in hunks:
            if r not in s:
                assert s.count(a) == 1, a
                s = s.replace(a, r)
        f.write_text(s, encoding="utf-8")
