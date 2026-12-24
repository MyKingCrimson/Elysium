# Builds roblox/install/playtest/2b-*.lua (round 1 grass, models by uploaded id). Run in an empty folder.
import os, subprocess
HERE=os.path.dirname(os.path.abspath(__file__))
R=HERE; NAMES=["WorldTouch","GrassMeadowMeshes","GrassMeadow","GrassRings","GrassTouch","GrassSystem","GrassReactions"]
src={n:subprocess.check_output(['git','-C',R,'show',f'c622cf1:roblox/src/shared/{n}.lua'],text=True) for n in NAMES}
def ls(t):
    k=5
    while ']'+'='*k+']' in t: k+=1
    return '['+'='*k+'[\n'+t+']'+'='*k+']'
rows='\n'.join('\t%s = { "%s", Vector3.new(%s, %s, %s) },'%tuple(l.split()) for l in open(HERE+'/uploaded_mesh_ids.txt') if l.strip())
out='''-- Elysium playtest, step 2b: the new grass (round 1, as tested in the look-test copy on Dec 24). Edit mode, no import needed.
-- GENERATED for the playtest file only: it stops in any file without "playtest" in its name. Undo: 2b-undo-grass.lua.
if game:GetService("RunService"):IsRunning() then return "stopped, Play is running" end
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "stopped, this file is not the playtest: " .. game.Name end
local RS, SS, IS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("InsertService")
for _, n in { "GrassSystem", "GrassReactions", "GrassBiomes", "ElysiumTheme" } do
	local m = RS:FindFirstChild(n)
	if not (m and m:IsA("ModuleScript")) then return "stopped, nothing changed: ReplicatedStorage has no ModuleScript " .. n end
end
local MESHES = {
'''+rows+'''
}
-- 1. the models, by the ids that were uploaded for the look-test copy; nothing in the file changes until all are there
local folder, wrong, left = Instance.new("Folder"), {}, 0
folder.Name = "GrassMeadowParts"
for name, m in MESHES do
	left += 1
	task.spawn(function()
		local ok, p
		for _ = 1, 3 do
			ok, p = pcall(IS.CreateMeshPartAsync, IS, "rbxassetid://" .. m[1], Enum.CollisionFidelity.Box, Enum.RenderFidelity.Performance)
			if ok then break end
			task.wait(1)
		end
		if not ok then
			table.insert(wrong, name .. ": " .. tostring(p))
		elseif math.abs(p.MeshSize.X / p.MeshSize.Y - m[2].X / m[2].Y) > 0.03 * m[2].X / m[2].Y then
			table.insert(wrong, name .. ": another shape " .. tostring(p.MeshSize))
		else
			p.Name, p.Size, p.Color, p.Material = name, m[2], Color3.new(1, 1, 1), Enum.Material.Plaster
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Parent = folder
		end
		left -= 1
	end)
end
local t0 = os.clock()
while left > 0 and os.clock() - t0 < 60 do task.wait(0.1) end
if left > 0 or #wrong > 0 then
	folder:Destroy()
	return "stopped, nothing changed: " .. left .. " models did not answer; " .. table.concat(wrong, "; ")
end
-- 2. the backup (kept from the first run)
local NEW = {}
'''+''.join(f'NEW.{n} = {ls(src[n])}\n' for n in NAMES)+'''
local bak = SS:FindFirstChild("GrassBefore2b")
if not bak then
	bak = Instance.new("Folder")
	bak.Name = "GrassBefore2b"
	for n in NEW do
		local m = RS:FindFirstChild(n)
		if m then m:Clone().Parent = bak end
	end
	bak.Parent = SS
end
-- 3. models and scripts
local old = RS:FindFirstChild("GrassMeadowParts")
if old then old:Destroy() end
folder.Parent = RS
local said = {}
for n, text in NEW do
	local m = RS:FindFirstChild(n)
	if not m then
		m = Instance.new("ModuleScript")
		m.Name = n
		m.Parent = RS
	end
	m.Source = text
	table.insert(said, n .. " " .. #m.Source)
end
-- 4. with the mist look in the file: its repaint must leave the blades alone
local look = "no mist look in this file"
for _, d in game:GetService("StarterPlayer"):GetDescendants() do
	if d:IsA("LocalScript") and d.Name == "MistAweExtra" then
		local a, b = string.find(d.Source, 'workspace:FindFirstChild("ClientGrass"), ', 1, true)
		if a then
			local c = d:Clone()
			c.Name, c.Disabled = "MistAweExtra_before", true
			if not bak:FindFirstChild(c.Name) then c.Parent = bak end
			d.Source = string.sub(d.Source, 1, a - 1) .. string.sub(d.Source, b + 1)
			look = "mist look: blades taken out of its repaint"
		else
			look = "mist look: nothing to change"
		end
	end
end
table.sort(said)
return "step 2b in: " .. #folder:GetChildren() .. " models, " .. table.concat(said, ", ") .. "; " .. look
'''
open('2b-install-grass.lua','w').write(out)
open('2b-undo-grass.lua','w').write('''-- Elysium playtest: takes the new grass (step 2b) out again. Edit mode.
if game:GetService("RunService"):IsRunning() then return "stopped, Play is running" end
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "stopped, this file is not the playtest: " .. game.Name end
local RS, bak = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"):FindFirstChild("GrassBefore2b")
if not bak then return "stopped, there is no backup GrassBefore2b" end
local said = {}
for _, n in { "WorldTouch", "GrassMeadowMeshes", "GrassMeadow", "GrassRings", "GrassTouch", "GrassSystem", "GrassReactions" } do
	local m, b = RS:FindFirstChild(n), bak:FindFirstChild(n)
	if b and m then
		m.Source = b.Source
		table.insert(said, n .. " " .. #m.Source)
	elseif m then
		m:Destroy()
		table.insert(said, n .. " removed")
	end
end
local parts = RS:FindFirstChild("GrassMeadowParts")
if parts then parts:Destroy() end
local b = bak:FindFirstChild("MistAweExtra_before")
if b then
	for _, d in game:GetService("StarterPlayer"):GetDescendants() do
		if d:IsA("LocalScript") and d.Name == "MistAweExtra" then d.Source = b.Source end
	end
end
return "step 2b out: " .. table.concat(said, ", ")
''')

# the short one: models and the look's line only, for when the seven scripts are carried over another way
a, b = out.index('-- 2. the backup'), out.index('-- 4. with the mist look')
short = out[:a] + """local bak = SS:FindFirstChild("GrassLookBefore2b")
if not bak then
	bak = Instance.new("Folder")
	bak.Name = "GrassLookBefore2b"
	bak.Parent = SS
end
local old = RS:FindFirstChild("GrassMeadowParts")
if old then old:Destroy() end
folder.Parent = RS
local said = {}
for _, n in { "WorldTouch", "GrassMeadowMeshes", "GrassMeadow", "GrassRings", "GrassTouch", "GrassSystem", "GrassReactions" } do
	local m = RS:FindFirstChild(n)
	table.insert(said, n .. " " .. (m and #m.Source or "MISSING"))
end
""" + out[b:]
short = short.replace("step 2b: the new grass (round 1, as tested in the look-test copy on Dec 24)", "step 2b, short: only the grass models; the seven scripts must be carried over separately").replace("Undo: 2b-undo-grass.lua.", "Has no script backup of its own.")
open('2b-models-only.lua', 'w').write(short)
