"""Builds roblox/install/install_smooth_scripts.lua: CityGates (cities leave in pieces) and ForestLOD (no search per clump).
Usage: python3 build_install_smooth.py OLD_CITYGATES OLD_FORESTLOD   (the sources the place holds now)"""
import os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
JOBS = [('ServerScriptService/CityGates', 'map/runtime/CityGates.server.lua'), ('StarterPlayer/StarterPlayerScripts/ForestLOD', 'map/runtime/ForestLOD.client.lua')]
def quote(s): assert ']===]' not in s; return '[===[\n' + s + ']===]'
rows = []
for (where, new), old in zip(JOBS, sys.argv[1:3], strict=True):
    rows.append('\t{ "%s", %s, %s },' % (where, quote(open(old).read()), quote(open(os.path.join(ROOT, new)).read())))
out = '''-- Edit mode, command bar. Replaces two scripts, only where the place still holds the version this was made from.
-- One undo step. The old sources are kept in ServerStorage.SmoothBackup.
local JOBS = {
%s
}
local CH, store = game:GetService("ChangeHistoryService"), game:GetService("ServerStorage")
local rec = CH:TryBeginRecording("Smooth scripts")
local keep = store:FindFirstChild("SmoothBackup") or Instance.new("Folder")
keep.Name = "SmoothBackup"
keep.Parent = store
for _, job in JOBS do
	local at: any = game
	for name in string.gmatch(job[1], "[^/]+") do at = at and at:FindFirstChild(name) end
	local now = at and string.gsub(at.Source, "\\r\\n", "\\n")
	if not at then print("SMOOTH missing", job[1])
	elseif now == job[3] then print("SMOOTH already in", job[1])
	elseif now ~= job[2] then print("SMOOTH left alone, the place holds another version:", job[1])
	else
		local old = Instance.new("StringValue")
		old.Name, old.Value, old.Parent = at.Name, at.Source, keep
		at.Source = job[3]
		print("SMOOTH installed", job[1])
	end
end
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
''' % '\n'.join(rows)
open(os.path.join(ROOT, 'install/install_smooth_scripts.lua'), 'w').write(out); print(len(out), 'bytes')
