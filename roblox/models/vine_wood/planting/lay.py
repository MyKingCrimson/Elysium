"""Runs the grass thread's own PlantLayer with the Vine Wood's recipe over the whole wood, outside Studio, on the true ground and round the true trees. python3 lay.py recipe.lua out.json"""
import pickle,json,subprocess,sys,pathlib,re,numpy as np
G=pathlib.Path('/tmp/vp/g/roblox');SH=G/'src/shared';import os;W=pickle.load(open(os.environ.get('WOOD','/tmp/vp/wood2.pkl'),'rb'));W['T']=W.get('T2',W['T']);sys.argv+=['']*3
t=(G/'tools/grass/test_plant_layer.py').read_text();MORE=t.split('MORE = r"""',1)[1].split('"""',1)[0];STUBS=(G/'tools/grass/test_meadow.py').read_text().split('STUBS = r"""',1)[1].split('"""',1)[0]
f=lambda v:'{'+','.join('%.3f'%x for x in v)+'}'
H='{'+','.join("'"+','.join('%.2f'%v for v in r)+"'" for r in W['H'])+'}'
EX=json.load(open(sys.argv[3])) if sys.argv[3] else []                       # hosts that are not trees: bushes
TR='{'+',\n'.join('{%s,%s,%s,%.4f,%s,%s}'%(json.dumps(q['n']),f(q['mid']),f(q['size']),q['ry'],f(q['foot']),json.dumps('Vine%s_%s'%('House' if q.get('house') else '',q['n']))+',%.4f'%q['k']) for q in W['T'])+'}'
HS='{'+',\n'.join('{%s,%s,%s,%.4f,%s}'%(json.dumps(q[0]),f(q[1]),f(q[2]),q[3],f(q[4]) if q[4] else 'nil') for q in EX)+'}'
PA='{'+',\n'.join('{%s,%s,%.5f,%.5f}'%(f(p['c']),f(p['s']),p['m'][0][0],p['m'][2][0]) for p in W['PATH'])+'}'
LO='local H,X0,Z0,ST={},%d,%d,%g\nfor i,r in %s do H[i]=string.split(r,",") for j,v in H[i] do H[i][j]=tonumber(v) end end\n'%(W['X0'],W['Z0'],W['ST'],H)+'''
function groundY(x,z) local a,b=math.clamp((x-X0)/ST,0,#H-1.01),math.clamp((z-Z0)/ST,0,#H-1.01) local i,j=a//1,b//1 a-=i b-=j i+=1 j+=1 return (H[i][j]*(1-b)+H[i][j+1]*b)*(1-a)+(H[i+1][j]*(1-b)+H[i+1][j+1]*b)*a end
local TR,PA,HS='''+TR+','+PA+','+HS+'''
local function near(grid,p,r) for i=(p.X-r)//64,(p.X+r)//64 do for j=(p.Z-r)//64,(p.Z+r)//64 do local k=i*4096+j grid[k]=grid[k] or {} table.insert(grid[k],p) end end end
local GR,all={}, {}
for _,q in PA do local p=inst("Part","NoGrass",map) local c,s=q[3],q[4] p._.Size=v3(q[2][1],q[2][2],q[2][3]) p._.CFrame=CFrame.new(q[1][1],q[1][2],q[1][3])*CFrame.Angles(0,math.atan2(-s,c),0) table.insert(all,{p.Position,math.max(q[2][1],q[2][3])/2,p}) end
for _,q in TR do local m=inst("Model",q[1]) m._.many=true local p=inst("Part","Trunk",m) p._.Size=v3(q[3][1],q[3][2],q[3][3]) p._.CFrame=CFrame.new(q[2][1],q[2][2],q[2][3])*CFrame.Angles(0,q[4],0) q.p=p m._.Pivot,m._.Scale=CFrame.new(q[5][1],q[5][2],q[5][3])*CFrame.Angles(0,q[4],0),q[7] table.insert(all,{p.Position,1,p}) end
for _,q in all do near(GR,q[1],q[2]) GR[q[3]]=true end
local grid2={} for _,q in all do for i=(q[1].X-q[2])//64,(q[1].X+q[2])//64 do for j=(q[1].Z-q[2])//64,(q[1].Z+q[2])//64 do local k=i*4096+j grid2[k]=grid2[k] or {} table.insert(grid2[k],q) end end end
function M.GetPartBoundsInBox(_,at,size) local l,s={}, {} for i=(at.X-size.X/2)//64,(at.X+size.X/2)//64 do for j=(at.Z-size.Z/2)//64,(at.Z+size.Z/2)//64 do for _,q in grid2[i*4096+j] or {} do if not s[q] and math.abs(q[1].X-at.X)<=size.X/2+q[2] and math.abs(q[1].Z-at.Z)<=size.Z/2+q[2] then s[q]=true table.insert(l,q[3]) end end end end return l end
'''
LO=LO.replace("for _,q in all do near(GR,q[1],q[2]) GR[q[3]]=true end\n",'').replace("local function near(grid,p,r) for i=(p.X-r)//64,(p.X+r)//64 do for j=(p.Z-r)//64,(p.Z+r)//64 do local k=i*4096+j grid[k]=grid[k] or {} table.insert(grid[k],p) end end end\n",'')
RUN='''
local Floor=require(ReplicatedStorage.GrassWoodFloor) local Layer=require(ReplicatedStorage.PlantLayer) local R=RECIPE
Floor.start(function(x,z) return v3(x,groundY(x,z),z) end,function(n) return n=="NoGrass" end)
inst("Folder","PlantShapes",ReplicatedStorage) local rules=inst("Folder","PlantRecipes",ReplicatedStorage) inst("ModuleScript","Vine",rules) loaders.Vine=function() return R end
Layer.start() local hosts={}
local function add(n,p) local c=p.CFrame.Position local k=(c.X//16)*131072+c.Z//16 hosts[k]=hosts[k] or {} table.insert(hosts[k],{name=n,cf=p.CFrame,size=p.Size}) end
for _,q in TR do local cf=CFrame.new(q[5][1],q[5][2],q[5][3])*CFrame.Angles(0,q[4],0) local k=(q[5][1]//16)*131072+q[5][3]//16 hosts[k]=hosts[k] or {} table.insert(hosts[k],{name=q[6],cf=cf,foot=cf,k=q[7],size=v3(100*q[7],100*q[7],100*q[7])}) end
for _,q in HS do local p=inst("Part","Bush",map) p._.Size=v3(q[3][1],q[3][2],q[3][3]) p._.CFrame=if q[5] then CFrame.fromMatrix(v3(q[2][1],q[2][2],q[2][3]),v3(q[5][1],q[5][2],q[5][3]),v3(q[5][4],q[5][5],q[5][6])) else CFrame.new(q[2][1],q[2][2],q[2][3])*CFrame.Angles(0,q[4],0) add(q[1],p) end
local o={}
for cx=-9120//16,-6200//16 do for cz=2440//16,5160//16 do
 local own=hosts[cx*131072+cz]
 if Layer.depth(R,cx*16+8,cz*16+8)>0 or own then
  local ask=Floor.world(cx,cz,900,function() end)
  if ask then if R.Things then ADD(ask,R,cx,cz) end ask.deep=function(x,z) return Layer.depth(R,x,z) end
   for _,q in Layer.tile(R,cx,cz,ask,own or {}) do local p,r,u=q.cf.Position,q.cf.RightVector,q.cf.UpVector table.insert(o,string.format('["%s",%.2f,%.2f,%.2f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%d,%.3f,%d]',q.shape,p.X,p.Y,p.Z,q.scale,r.X,r.Y,r.Z,u.X,u.Y,u.Z,q.seen or 0,q.rank,q.hook and 1 or 0)) end
  end end end end
print("OUT["..table.concat(o,",").."]")
local d={} for i=0,292 do local r={} for j=0,272 do table.insert(r,string.format("%.3f",Layer.depth(R,-9120+i*10,2440+j*10))) end table.insert(d,"["..table.concat(r,",").."]") end print("DEP["..table.concat(d,",").."]")
'''
RUN=RUN.replace('ADD(ask,R,cx,cz)','Layer.addOwn(ask,R,cx,cz)')
out=['--!optimize 2',STUBS,MORE]
for n in('GrassWoodPlaces','GrassWoodFloor','PlantLayer'):
    c=(SH/f'{n}.lua').read_text().replace('--!native','').replace('--!strict','')
    if n=='PlantLayer':c=c.replace('\nfunction Layer.forget(','\nfunction Layer.addOwn(ask,R,cx,cz) local l=ownThings(R,cx,cz) if l then addThings(ask,l) end end\nfunction Layer.forget(',1)
    out.append(f'inst("ModuleScript","{n}",ReplicatedStorage)\nloaders.{n}=function()\n{c}\nend\n')
out+=['do',LO,'local RECIPE=(function()\n'+open(sys.argv[1]).read()+'\nend)()',RUN,'end']
open('/tmp/vp/run.lua','w').write('\n'.join(out));r=subprocess.run(['/tmp/luau/luau','-O2','--codegen','/tmp/vp/run.lua'],capture_output=True,text=True);t=r.stdout
for l in(t+r.stderr).splitlines():
    if l[:3] not in('OUT','DEP'):print(l[:400])
L=json.loads(next(l for l in t.splitlines() if l[:3]=='OUT')[3:]);D=json.loads(next(l for l in t.splitlines() if l[:3]=='DEP')[3:]);json.dump(dict(plants=L,depth=D),open(sys.argv[2],'w'));import collections;c=collections.Counter(q[0] for q in L);print(len(L),dict(c));D=np.array(D);print('wood deep>0.5: %.1f pieces of 100x100'%((D>.5).sum()/100))
