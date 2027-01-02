"""python3 mocktest_import.py OUTDIR : the import check in the mock: one shape wrong, then right and laid away, fetched back, then script 14 on it"""
import os,re,subprocess,sys
H=os.path.dirname(os.path.abspath(__file__))+'/'; src=open(H+'mocktest_winch.py').read(); g={'__file__':H+'mocktest_winch.py'}; exec(src[:src.index("for v,f in (('A'")],g); o,rd,wrap=g['o'],g['rd'],g['wrap']
o.append('do local F="Below_Vault1" imp("MarkO__"..F,0,0,0,2,2,2) imp("MarkX__"..F,40,0,0,2,2,2) imp("MarkY__"..F,0,0,-40,2,2,2) end')
b=rd('install/18_living_roof.lua'); t=b[b.index('local SHAPES'):]; t=t[:t.index('\n}\n')+3]
o.append('do '+t+' for _,m in SHAPES do local k=m[2] imp(m[1],m[3]*k,m[4]*k,m[5]*k,m[6]*k,m[7]*k,m[8]*k) end end')
c=wrap(rd('install/0_import_check.lua')); o.append(f'''local C={c} local bad=workspace:FindFirstChild("VaultA_P02") local z=bad.Size bad.Size=z*1.2 run("one wrong",C) bad.Size=z run("right",C)
local n=0 for _,d in workspace:GetDescendants() do if d.Name:find("Vault") or d.Name:find("Winch1") then n+=1 end end print("left in workspace",n) GX.BelowFetch=true run("fetch",C) run("14",{wrap(rd('install/14_library_winch.lua'))})''')
f=sys.argv[1]+'/imp.luau'; open(f,'w').write('\n'.join(o)); r=subprocess.run(['/tmp/luau/luau',f],capture_output=True,text=True); print('\n'.join(l for l in r.stdout.split('\n') if 1)[-2600:],r.stderr[-800:])
