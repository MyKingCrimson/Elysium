"""stars_dump.py EX EZ T1,T2.. -> /tmp/r2/stars.json : the game's own module, asked from outside"""
import subprocess,sys,json,re
R='/home/user/Elysium/roblox/underground-sea/'; ex,ez,ts=sys.argv[1],sys.argv[2],sys.argv[3]
b=open(R+'Below.lua').read(); st=b[b.index('		Stars = {'):]; d=0
for i,c in enumerate(st):
    d+=c=='{'; d-=c=='}'
    if c=='}' and d==0: break
wl=open(R+'BelowWalls.lua').read().replace('--!strict','')
cfg=re.sub(r'Color3.fromRGB\(([^)]*)\)',r'{\1}',st[:i+1].replace('Stars = ','',1))
m=open(R+'BelowStars.lua').read().replace('--!strict','').replace('--!native','').replace('export type','type')
code='local function mod()\n'+m+'\nend\nlocal C='+cfg+' C.Walls=(function() '+wl+' end)() local F=mod().new(C)\nlocal c=os.clock() local L=F:around(%s,%s,%s) local t1=os.clock()-c\n'%(ex,ez,sys.argv[4] if len(sys.argv)>4 else 1500)
code+="""c=os.clock() for _=1,20 do for _,l in L do F:glow(l,1000) end end print("N",#L,t1*1000,(os.clock()-c)/20/#L*1e6) for _,T in {%s} do local x,z=F:shape(%s,%s,T) print("S",T,x,z) end for _,q in F:patches(%s,%s) do print("H",q.x,q.z,q.wide,q.thick) end for _,l in L do local g={} local B='-' for _,T in {%s} do if l.kind=='body' then F:place(l,T) B=B..string.format('%%.1f,%%.1f,%%.1f;',l.x,l.y,l.z) end table.insert(g,string.format("%%.3f",F:glow(l,T))) end print("L",l.x,l.y,l.z,l.full or l.size,l.colour[1],l.colour[2],l.colour[3],l.far,l.kind,l.p,l.hang,B,table.concat(g," ")) end"""%(ts,ex,ez,ex,ez,ts)
open('/tmp/sd.luau','w').write(code); o=subprocess.run(['/tmp/luau/luau','-O2','--codegen','/tmp/sd.luau'],capture_output=True,text=True); print(o.stderr[:600]); L=[]; HZ=[]
for l in o.stdout.split('\n'):
    p=l.split()
    if p and p[0]=='L': L.append(dict(p=list(map(float,p[1:4])),s=float(p[4]),c=list(map(float,p[5:8])),far=float(p[8]),k=p[9],ph=float(p[10]),hang=float(p[11]),b=[list(map(float,q.split(','))) for q in p[12][1:].split(';') if q],g=list(map(float,p[13:]))))
    elif p and p[0]=='H': HZ.append(list(map(float,p[1:])))
    elif p: print(l)
json.dump(HZ,open('/tmp/r2/patches.json','w')); json.dump(L,open('/tmp/r2/stars.json','w')); from collections import Counter; print(Counter((l['k'],l['far']) for l in L))
