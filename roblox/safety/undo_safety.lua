-- Takes install_safety.lua out again. Edit mode.
if game:GetService("RunService"):IsRunning() then return "stopped, end Play first" end
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "stopped, not the playtest file: " .. game.Name end
local SSS, SS, CHS, CS = game:GetService("ServerScriptService"), game:GetService("ServerStorage"), game:GetService("ChangeHistoryService"), game:GetService("CollectionService")
local keep = SS:FindFirstChild("SafetyInstallBackup")
local now, before = SSS:FindFirstChild("FallRescue"), keep and keep:FindFirstChild("FallRescue")
if now and before then now.Source = before.Source end
local data, map = SSS:FindFirstChild("StuckPlaces"), workspace:FindFirstChild("ElysiumMap")
if data then data:Destroy() end
local folder = map and map:FindFirstChild("StuckMends")
if folder then folder:Destroy() end
if keep then keep:Destroy() end
return "out again"
