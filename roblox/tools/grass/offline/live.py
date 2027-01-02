import re,subprocess
G='/mnt/project-files/world-surfaces/group-5/'
a=open(G+'5-12_ground_in_use.lua').read(); b=open(G+'5-15_wood_floor.lua').read()
def block(t,head,tail): i=t.index('\nlocal '+head+' = ')+1; return t[i:t.index(tail,i)]
sa=a[a.index('\nlocal SWAPS = {')+1:]; sa=sa[:sa.index('\n}\n')+3]
woods=re.search(r'\nlocal (WOODS\w*) = \{.*?\n\}\n',a,re.S)
L=lambda t:'[========[\n'+t+']========]'
O=lambda n:open('/tmp/q/old/'+n+'.lua').read().replace('\r\n','\n')
s='local function sw(s,list,name) if string.sub(s,-1)~="\\n" then s..="\\n" end for i,w in list do local p,q=string.find(s,w[1],1,true) assert(p and not string.find(s,w[1],q+1,true),name.." "..i) s=string.sub(s,1,p-1)..w[2]..string.sub(s,q+1) end return s end\n'
s+='local T={}\n'
for n in('GrassSystem','GrassRings','GrassMeadow','GrassTouch'): s+=f'T.{n}={L(O(n))}\n'
s+='do '+sa+' T.GrassSystem=sw(T.GrassSystem,SWAPS,"5-12") end\n'
m=a[a.index('\nlocal MESHES = '):]; m=m[:m.index('\nlocal GROUND = ')]; g=a[a.index('\nlocal GROUND = '):]; g=g[:g.index(']===]')+5]
s+='do '+m+' T.GrassMeadowMeshes=MESHES end do '+g+' T.GrassGround=GROUND end\n'
i=b.index('\nlocal SWAPS = {'); j=b.index('\nlocal WANT = ')
s+='do '+b[i:j]+' for n,l in SWAPS do assert(T[n],n) T[n]=sw(T[n],l,n) end for n,t in NEW do T[n]=t end end\n'
s+='for n,t in T do print("@@@@"..n) print(t.."@@@END") end'
open('/tmp/q/live.lua','w').write(s)
r=subprocess.run(['/tmp/lt/luau','/tmp/q/live.lua'],capture_output=True,text=True); print(r.stderr[-800:])
for n,t in re.findall(r'@@@@(\w+)\n(.*?)@@@END',r.stdout,re.S): open(f'/tmp/q/live/{n}.lua','w').write(t); print(n,len(t))
