"""the game's own BelowVault, asked from outside: dump(ex, ez, [times]) -> fields, pockets, groups, curtains, body, with how bright each is"""
import subprocess,json,re,os
R=os.path.dirname(os.path.abspath(__file__))+'/../'
def dump(ex,ez,ts,most=12):
    b=open(R+'Below.lua').read(); a=b.index('	Roof = {'); cfg=re.sub(r'Color3.fromRGB\(([^)]*)\)',r'{\1}',b[a:b.index('\n\t},',a)+3].replace('Roof = ','',1))
    cl=lambda f:open(R+f).read().replace('--!strict','').replace('--!native','').replace('export type','type')
    code='local function mod()\n'+cl('BelowVault.lua')+'\nend\nlocal function dat()\n'+cl('BelowVaultData.lua')+'\nend\nlocal C='+cfg+'\nlocal D=dat() local V=mod().new(C,D)\nlocal F=V:fields(%f,%f)\n'%(ex,ez)
    code+="""for n,f in F do if n>%d then break end print("F",f.id,f.kind,f.x,f.z,f.yaw,f.d) end
for _,T in {%s} do print("T",T) for n,f in F do if n>%d then break end local d=D[f.kind]
 for i,p in d.pockets do local x,y,z=V:spot(f,p) print("P",n,i,V:breath(x,z,f.id+i*17,T)*V:dim(x,z,T),x,y,z,p[4]) end
 for g=1,8 do local x,y,z=V:spot(f,d.groups[(g-1)//2+1]) print("G",n,g,(V:breath(x,z,f.id+g*31,T)*.8+.35*V:flare(f.id+g*53,T))*V:dim(x,z,T)) end
 for g=1,4 do local x,y,z=V:spot(f,d.groups[g]) print("Q",n,g,V:breath(x,z,f.id+g*17,T)*V:dim(x,z,T)) end
 for i,p in d.curtains do local x,y,z=V:spot(f,p) print("C",n,i,V:breath(x,z,f.id+i*17,T)*V:dim(x,z,T),C.Sway*math.sin(T%%86400*.5+i*1.9+f.id),C.Sway*.8*math.sin(T%%86400*.37+i*2.7)) end
 for i,p in d.bright do local x,y,z=V:spot(f,p) print("B",n,p[5],x,y,z,p[4]) end end
 for _,q in V:body(%f,%f,T) or {} do print("S",q.name,q.x,q.y,q.z,q.yaw,q.roll,q.long,q.wide,q.tall) end end"""%(most,','.join(map(str,ts)),most,ex,ez)
    open('/tmp/f/d.luau','w').write(code); o=subprocess.run(['/tmp/luau/luau','/tmp/f/d.luau'],capture_output=True,text=True); assert not o.stderr,o.stderr[:900]
    fields=[];T=[]
    for l in o.stdout.split('\n'):
        p=l.split()
        if not p: continue
        if p[0]=='F': fields.append([float(x) for x in p[1:]])
        elif p[0]=='T': T.append(dict(P={},G={},C={},Q={},B=[],S=[]))
        elif p[0]=='S': T[-1]['S'].append([p[1]]+[float(x) for x in p[2:]])
        elif p[0]=='B': T[-1]['B'].append([float(x) for x in p[1:]])
        else: T[-1][p[0]][(int(p[1]),int(p[2]))]=[float(x) for x in p[3:]]
    return fields,T
