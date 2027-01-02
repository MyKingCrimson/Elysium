"""game_dump.py: runs the game's own BelowRoof in the mock engine until it has settled and hands over every part it drew: where, how large, how bright. scene(x, y, z, t, folder) -> { mist, parts, glints }"""
import subprocess,os,re,pickle,json,hashlib
def scene(x,y,z,t,R,level=3):
    src=open(R+'/tools/mocktest_roof.py').read(); H=R+'/tools/'; ns={'__file__':H+'mocktest_roof.py'}
    a,b=src.index("o+='''\nlocal cam="),src.index("open('/tmp/roof.luau'"); exec(src[:a],ns); o=ns['o']
    o+=f'''
local cam={{ViewportSize={{X=1920,Y=844}},FieldOfView=70}} workspace.CurrentCamera=cam P.LocalPlayer:SetAttribute("Quality",{level})
local clock=0 os=setmetatable({{clock=function() return clock end}},{{__index=os}}) NOW={t}-6 cam.CFrame=CFrame.new({x},{y},{z}) cam.Focus=cam.CFrame
for f=1,360 do clock+=1/60 NOW+=1/60 if f%15==1 then Roof.show(cam.CFrame.Position) end Roof.frame() end
for _,c in workspace.BelowRoof:GetChildren() do if c.ClassName=="MeshPart" then if not c.Color then c.Color={{1,1,1}} end local q=c.CFrame local r=rawget(q,"r") local p=q.Position print("PART",c.Name,c.Size.X,c.Size.Y,c.Size.Z,r[1],r[2],r[3],p.X,r[4],r[5],r[6],p.Y,r[7],r[8],r[9],p.Z,c.Color[1],c.Color[2],c.Color[3]) else
 local e=c:FindFirstChild("Specks") if e then local q=c.CFrame local r=rawget(q,"r") local p=q.Position print("GLINT",c.Size.X,c.Size.Y,c.Size.Z,r[1],r[2],r[3],p.X,r[4],r[5],r[6],p.Y,r[7],r[8],r[9],p.Z,e.Rate*6,e.Size[1][1][2],e.Size[1][1][3]) end end end
for _,d in workspace.BelowRoof:GetDescendants() do if d.Name=="RoofVeil" and d.Enabled then local a,b=d.Attachment0.WorldPosition,d.Attachment1.WorldPosition print("VEIL",(a.X+b.X)/2,(a.Y+b.Y)/2,(a.Z+b.Z)/2,(a-b).Magnitude/2) end if d.Name=="RoofHaze" and d.Enabled then local a,b=d.Attachment0.WorldPosition,d.Attachment1.WorldPosition local c=d.Color[1] local g=(1-d.Transparency[1])*d.Brightness print("HAZE",(a.X+b.X)/2,(a.Y+b.Y)/2,(a.Z+b.Z)/2,(a-b).Magnitude/2,g,c[1],c[2],c[3]) end end
local M=require(RS.Below).Look.Mist print("MIST",M[1]*255,M[2]*255,M[3]*255)
'''
    f='/tmp/q/'+hashlib.md5(o.encode()).hexdigest()[:8]+'.luau'; open(f,'w').write(o); r=subprocess.run(['/tmp/luau/luau','-O2',f],capture_output=True,text=True,timeout=170); assert not r.stderr and 'MIST' in r.stdout,(r.stdout+r.stderr)[-1500:]; os.remove(f)
    parts=[];gl=[];hz=[];ve=[];mist=None; import numpy as np; g=np.random.default_rng(1)
    for l in r.stdout.split('\n'):
        p=l.split()
        if not p: continue
        if p[0]=='MIST': mist=[float(v) for v in p[1:4]]
        elif p[0]=='PART': v=[float(q) for q in p[2:]]; parts.append(dict(n=p[1],s=v[:3],cf=v[3:15],c=v[15:18]))
        elif p[0]=='VEIL': ve.append([float(q) for q in p[1:]])
        elif p[0]=='HAZE': hz.append([float(q) for q in p[1:]])
        elif p[0]=='GLINT':
            v=[float(q) for q in p[1:]]; M=np.array(v[3:15]).reshape(3,4); n=int(v[15])
            for _ in range(n):
                w=M[:,:3]@((g.random(3)-.5)*v[:3])+M[:,3]; z=v[16]+(g.random()*2-1)*v[17]; a=np.sin(np.pi*g.random())*.8; c=[(.55,1,.85),(.5,.8,1),(.8,1,1)][g.integers(3)]; gl.append([*w,z,a,*c,2.])
    return dict(mist=mist,parts=parts,glints=gl,haze=hz,veil=ve)
