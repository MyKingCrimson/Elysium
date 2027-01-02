import os
A,B,X='/tmp/fk16/final/','/tmp/fk15/final/','/tmp/fk15/final/ServerStorage.GrassBeforeLook.'
def fp(b):
    a=0
    for x in b: a=(a*31+x)%1000003
    return a
def rd(f): return open(f,'rb').read().replace(b'\r\n',b'\n').rstrip(b'\n')
rows=[]; many=0
for f in sorted(set(os.listdir('/tmp/fk32/final'))|set(os.listdir(A))|set(os.listdir(B))|set(os.listdir('/tmp/fk18/final'))|set(os.listdir('/tmp/fk20/final'))):
    if f.startswith('ServerStorage.'): continue
    v=[]
    for d,tag in((A+f,'4-46'),(X+f.replace('ReplicatedStorage.',''),'4-41'),(B+f,'4-49'),('/tmp/fk18/final/'+f,'4-51'),('/tmp/fk21/final/'+f,'3-12'),('/tmp/fk23/final/'+f,'4-53 without 4-49'),('/tmp/fk24/final/'+f,'4-53'),('/tmp/fk29/final/'+f,'4-52, 4-55, 3-13'),('/tmp/fk26/final/'+f,'4-54'),('/tmp/fk30/final/'+f,'4-59'),('/tmp/fk31/final/'+f,'4-60, 4-61'),('/tmp/fk32/final/'+f,'4-63')):
        if os.path.exists(d):
            t=rd(d); r='%d:%d'%(len(t),fp(t))
            if r not in v: v.append(r)
    new_=not os.path.exists(A+f); many+=len(v)>1
    rows.append(f[:-4]+'|'+' '.join(v)+('|later' if new_ else '|'))
print(many,'with more than one right text')
t='''-- C-1: are the scripts in this file the ones the offline copy holds? Looks only, changes nothing. Edit mode, Play stopped.
-- Prints only what differs. Send the answer to the smoothness thread: a later package then fits the real file. Made on %s, %d scripts, right from step 4-46 to step 4-52.
local LIST = [[
%s
]]
local function fp(s)
	local a = 0
	local b = buffer.fromstring(s)
	for i = 0, #s - 1 do a = (a * 31 + buffer.readu8(b, i)) %% 1000003 end
	return a
end
local want, seen, out, same = {}, {}, {}, 0
for path, texts, later in string.gmatch(LIST, "([^\\n|]+)|([^\\n|]*)|([^\\n|]*)") do want[path] = { texts = texts, later = later ~= "" } end
for _, home in { "Workspace", "ReplicatedStorage", "ReplicatedFirst", "ServerScriptService", "StarterPlayer", "StarterGui", "StarterPack", "Lighting", "SoundService" } do
	local place = game:GetService(home)
	for _, d in place:GetDescendants() do
		if not d:IsA("LuaSourceContainer") then continue end
		local path = d:GetFullName()
		local s = string.gsub(string.gsub(d.Source, "\\r\\n", "\\n"), "\\n+$", "")
		local w = want[path]
		if seen[path] then continue end
		seen[path] = true
		if not w then table.insert(out, "only here: " .. path .. " " .. #s)
		elseif not string.find(" " .. w.texts .. " ", " " .. #s .. ":" .. fp(s) .. " ", 1, true) then table.insert(out, string.format("other text: %%s here %%d, offline (length:sum) %%s", path, #s, w.texts))
		else same += 1 end
	end
end
for path in want do if not seen[path] and not want[path].later then table.insert(out, "only offline: " .. path) end end
table.sort(out)
return same .. " the same, " .. #out .. " not\\n" .. table.concat(out, "\\n")
'''%('2 Jan 2027',len(rows),'\n'.join(rows))
open('/tmp/fl/real/C-1_same_texts.lua','w').write(t); print(len(rows),len(t))
