"""Builds roblox/install/install_passage.lua (Edit mode, command bar). Usage: python3 build_install.py"""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
JOBS = [('ReplicatedStorage', 'Passage', 'ModuleScript', n, n + '.lua') for n in ('PassageConfig', 'PassageCore', 'PassageRide', 'PassageStandIn', 'PassageView')] + [
    ('ServerScriptService', '', 'ModuleScript', 'PassageService', 'PassageService.lua'), ('ServerScriptService', '', 'Script', 'PassageServer', 'PassageServer.server.lua'),
    ('StarterPlayerScripts', '', 'LocalScript', 'PassageClient', 'PassageClient.client.lua')]
def quote(s): assert ']===]' not in s; return '[===[\n' + s + ']===]'
rows = '\n'.join('\t{ "%s", "%s", "%s", "%s", %s },' % (*j[:4], quote(open(os.path.join(HERE, j[4])).read())) for j in JOBS)
out = '''-- Passage: lifts, stairs and bends without a loading screen. One undo step. Without ways in Workspace.Passages it does nothing.
local JOBS = {
%s
}
local CH = game:GetService("ChangeHistoryService")
local rec = CH:TryBeginRecording("Install Passage")
for _, job in JOBS do
	local at: Instance = if job[1] == "StarterPlayerScripts" then game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts") else game:GetService(job[1])
	if job[2] ~= "" then
		local folder = at:FindFirstChild(job[2]) or Instance.new("Folder")
		folder.Name, folder.Parent = job[2], at
		at = folder
	end
	local it: any = at:FindFirstChild(job[4])
	if it and it.ClassName ~= job[3] then
		print("PASSAGE left alone, something else has the name", job[4])
	else
		if not it then
			it = Instance.new(job[3])
			it.Name = job[4]
		end
		it.Source, it.Parent = job[5], at
		print("PASSAGE installed", job[4])
	end
end
if not workspace:FindFirstChild("Passages") then
	local ways = Instance.new("Folder")
	ways.Name, ways.Parent = "Passages", workspace
end
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
''' % rows
open(os.path.join(HERE, '..', 'install', 'install_passage.lua'), 'w').write(out); print(len(out), 'bytes')
