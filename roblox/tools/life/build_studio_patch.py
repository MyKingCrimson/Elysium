"""Writes a Studio script that changes lore scripts from a commit to the working copy, checked by hash. Usage, from roblox/: build_studio_patch.py <out.lua> <commit in the place, or a folder that rbxl_scripts.py filled from the saved place> Name=path ..."""
import subprocess,difflib,sys,json,os
out=sys.argv[1]; base=sys.argv[2]; F=dict(x.split('=') for x in sys.argv[3:])
def h(s):
    x=7
    for b in s.encode(): x=(x*31+b)%2147483647
    return x
def q(s):
    e='='
    while ']'+e+']' in s: e+='='
    return f'[{e}[\n{s}]{e}]'
o='-- Edit mode. Each script is changed only if it is the expected version, checked before and after.\nlocal RS, SS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("ServerScriptService")\nlocal function hash(s) local h = 7 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 2147483647 end return h end\nlocal P = {\n'
for n,p in F.items():
    if os.path.isdir(base):
        at=[i['file'] for i in json.load(open(base+'/_index.json')) if i['path'].split('.')[-1]==n]
        assert len(at)==1,(n,at)
        a=open(base+'/'+at[0],newline='').read()
    else:
        a=subprocess.run(['git','show',f'{base}:roblox/'+p],capture_output=True,text=True).stdout
    b=open(p).read()
    A,B=a.splitlines(True),b.splitlines(True); R=[]; H=[]
    for tag,i,j,k,l in difflib.SequenceMatcher(None,A,B,False).get_opcodes():
        if tag=='equal': continue
        if H and i-H[-1][1]<12: H[-1][1],H[-1][3]=j,l # close together = one change, or its short pieces are not unique
        else: H.append([i,j,k,l])
    for i,j,k,l in H:
        lo=i
        while ''.join(A[lo:j])=='' or a.count(''.join(A[lo:j]))>1: lo-=1
        R.append((''.join(A[lo:j]),''.join(A[lo:i])+''.join(B[k:l])))
    t=a
    for x,y in R: assert t.count(x)==1,(n,x); t=t.replace(x,y)
    assert t==b; print(n,h(a),h(b),len(R))
    o+=f'{{ "{n}", {h(a)}, {h(b)}, {{\n'+''.join(f'{{ {q(x)}, {q(y)} }},\n' for x,y in R)+'} },\n'
o+='''}
local out = {}
for _, p in P do
	local s
	for _, place in { RS:FindFirstChild("Lore"), SS:FindFirstChild("Lore"), SSS } do
		s = s or place:FindFirstChild(p[1], true)
	end
	local src = s.Source
	if hash(src) == p[3] then table.insert(out, p[1] .. " already new") continue end
	if hash(src) ~= p[2] then table.insert(out, p[1] .. " UNEXPECTED " .. hash(src)) continue end
	for _, r in p[4] do
		local i, j = string.find(src, r[1], 1, true)
		src = string.sub(src, 1, i - 1) .. r[2] .. string.sub(src, j + 1)
	end
	if hash(src) == p[3] then s.Source = src table.insert(out, p[1] .. " written") else table.insert(out, p[1] .. " WRONG RESULT") end
end
return table.concat(out, "\\n")
'''
open(out,'w').write(o); print(len(o))
