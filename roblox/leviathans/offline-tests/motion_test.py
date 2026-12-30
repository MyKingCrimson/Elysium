"""The movements as the game reads them: decoder and joints against the numbers baked from Python, and the director through a whole hunt. python3 motion_test.py path/to/luau path/to/checks"""
import json,pathlib,subprocess,sys,tempfile
H=pathlib.Path(__file__).parent.parent; CH=pathlib.Path(sys.argv[2]); strip=lambda s:s.replace('--!strict','').replace('export type','type'); WHO=['Lotan','Kishar','Shaqum','Nuru','Labbu']
lua=lambda v:'{'+','.join(f'["{k}"]={lua(x)}' for k,x in v.items())+'}' if isinstance(v,dict) else '{'+','.join(map(lua,v))+'}' if isinstance(v,list) else str(v)
t='local Motion=(function()\n'+strip((H/'LeviathanMotion.lua').read_text())+'\nend)()\nlocal Books,Check={}, {}\n'
for w in WHO:
    fs=[H/'clips'/f'Clip{w}.lua']+[H/'clips'/f'Clip{w}{i}.lua' for i in range(2,9) if (H/'clips'/f'Clip{w}{i}.lua').exists()]
    t+=f'Books.{w}={{'+','.join('(function()\n'+strip(f.read_text())+'\nend)()' for f in fs)+f'}}\nCheck.{w}='+lua(json.loads((CH/f'{w.lower()}_check.json').read_text()))+'\n'
t+='''
local function mul(a,b) return {a[4]*b[1]+a[1]*b[4]+a[2]*b[3]-a[3]*b[2],a[4]*b[2]-a[1]*b[3]+a[2]*b[4]+a[3]*b[1],a[4]*b[3]+a[1]*b[2]-a[2]*b[1]+a[3]*b[4],a[4]*b[4]-a[1]*b[1]-a[2]*b[2]-a[3]*b[3]} end
local function turn(q,v) local r=mul(mul(q,{v[1],v[2],v[3],0}),{-q[1],-q[2],-q[3],q[4]}); return {r[1],r[2],r[3]} end
local function joints(tr,p) local Q,X={}, {}; for n=1,tr.many do local o=(n-1)*7; local l={p[o+1],p[o+2],p[o+3],p[o+4]}; local r=tr.rest[n]; local k=tr.parent[n]; if k==0 then Q[n]=l; X[n]={r[1]+p[o+5],r[2]+p[o+6],r[3]+p[o+7]} else local h=tr.rest[k]; local d=turn(Q[k],{r[1]-h[1]+p[o+5],r[2]-h[2]+p[o+6],r[3]-h[3]+p[o+7]}); Q[n]=mul(Q[k],l); X[n]={X[k][1]+d[1],X[k][2]+d[2],X[k][3]+d[3]} end end return X end
for _,w in {"Lotan","Kishar","Shaqum","Nuru","Labbu"} do
 local t0=os.clock(); local clip=Motion.read(Books[w]); local ms=(os.clock()-t0)*1000; local worst,n=0,0
 for i,tr in clip.tracks do local at={}; for k,name in tr.names do at[name]=k; assert(tr.parent[k]<k,"parents first") end
  for _,c in Check[w][i] do local p={}; Motion.pose(clip,tr,(c.i+1e-7)/clip.fps,p); assert(#p==tr.many*7); local X=joints(tr,p); for name,v in c.at do local a=X[at[name]]; worst=math.max(worst,math.sqrt((a[1]-v[1])^2+(a[2]-v[2])^2+(a[3]-v[3])^2)); n+=1 end end end
 local p,q={}, {}; t0=os.clock(); for k=1,200 do Motion.pose(clip,clip.tracks[1],k*.03,p) end; local us=(os.clock()-t0)*1e6/200
 print(string.format("ok    %s: %d joints as baked, worst %.2f studs; read in %.0f ms, one pose %.0f us",w,n,worst,ms,us)); assert(worst<3,w)
 -- a hunt: up, stand, a blow of her own that lands where it was told, down
 local d=Motion.new(w,clip); local s=d:step(0,0,0,0,0); assert(s.hidden); d:stage("measure",1); local most,last,lastk,hit=0,nil,1,nil; local id=({Lotan="ram",Kishar="claw",Shaqum="sickles",Nuru="arms",Labbu="stones"})[w]
 local px; local bx,bz=300,-1500; local told,seen
 for f=1,60*60 do local t=1+f/60; if f==60*16 then d:windup(id,w=="Labbu" and 0 or bx,w=="Labbu" and 0 or bz,3.4,t); told=t+3.4 end; if f==60*40 then d:stage("shadow",t) end
  s=d:step(t,100*math.sin(t*.05),-60*t*.1,.2,w=="Kishar" and 60 or 0); assert(s.at==s.at and s.x==s.x and s.k>=0 and s.k<=1)
  if told and not seen and t>=told then seen=true; local sp=clip.spot; local hx,hz=s.x+math.cos(s.yaw)*sp[1]+math.sin(s.yaw)*sp[3],s.z-math.sin(s.yaw)*sp[1]+math.cos(s.yaw)*sp[3]; local off=w=="Labbu" and 0 or math.sqrt((hx-bx)^2+(hz-bz)^2); assert(math.abs(s.at-clip.clips.strike.hit)<.05,"hit moment "..s.at); assert(off<140,"lands off by "..off); hit=off end
  if px and not s.hidden and not(f>60*16 and math.abs(s.x-px)>100) then most=math.max(most,math.abs(s.x-px)) end; px=s.x end
 assert(seen and s.hidden,w); print(string.format("ok    %s: rises, stands, strikes at the told second (%.0f studs off), goes down; her place moves at most %.1f studs a picture",w,hit,most))
end
print("ALL OK")
'''
with tempfile.NamedTemporaryFile('w',suffix='.luau',delete=False) as f: f.write(t)
r=subprocess.run([sys.argv[1],f.name],capture_output=True,text=True); print((r.stdout+r.stderr)[-3500:]); sys.exit(r.returncode)
