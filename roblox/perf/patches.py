"""Performance pass (Dec 15): grass chunk streaming while moving fast.
GrassSystem is replaced whole (same as PR 27's copy plus the perf changes)."""
NAME = 'Perf'
OUT = 'install_perf.lua'
NEW = [
    ('ReplicatedStorage.GrassSystem', 'ModuleScript', 'roblox/src/shared/GrassSystem.lua'),
]
PATCHES = []
