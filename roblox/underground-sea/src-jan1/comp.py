"""comp.py VIEW OX OZ T1,T2 [W]: the roof as the game draws it, over the finished picture of a place, hidden by its true depth; the sea thread's mirror in the water"""
import sys,subprocess,re; sys.path.insert(0,'/tmp/r2'); from sky import *
v,ox,oz,ts=sys.argv[1],float(sys.argv[2]),float(sys.argv[3]),sys.argv[4]; d=np.load(f'/tmp/m/_raw_u_{v}.npz'); im=Image.open(f'/tmp/m/u_{v}.png').convert('RGB'); W=int(sys.argv[5]) if len(sys.argv)>5 else im.size[0]; H=round(W*im.size[1]/im.size[0]); im=im.resize((W,H),Image.LANCZOS)
p=d['pos']; R=d['R'].astype(float); lens=float(d['lens']); f=W*lens/36; eye=np.array([ox+p[0]*10,-3000+p[2]*10,oz-p[1]*10])
fw=-R[:,2]; yaw=math.atan2(fw[0],fw[1]); pitch=math.asin(fw[2]); print('yaw',round(math.degrees(yaw),1),'pitch',round(math.degrees(pitch),1),'eye',eye.round())
subprocess.run(['python3','/tmp/stars_dump.py',str(eye[0]),str(eye[2]),ts,'11000'],capture_output=True); L=json.load(open('/tmp/r2/stars.json'))
D=np.asarray(Image.fromarray(d['D'].astype('f')).resize((W,H),0)); yy,xx=np.mgrid[:H,:W]; hz=H/2+f*math.tan(pitch)   # level camera roll
sky=(D<=1e-3)|(D>300); m=sky&(yy<hz-1); M=np.asarray(Image.fromarray((m*255).astype('uint8')).filter(ImageFilter.GaussianBlur(.7))).astype(float)/255; RY=np.stack([(xx-W/2)/f,-(yy-H/2)/f,-np.ones_like(xx,float)],-1)@R.T; hgt=p[2]+RY[...,2]/np.linalg.norm(RY,axis=-1)*D; water=(yy>=hz)&((D<=1e-3)|(abs(hgt)<.10+.006*D)); print('water',water.mean())
B=np.asarray(im).astype(float)/255; med=np.asarray(im.resize((W//3,H//3)).filter(ImageFilter.MedianFilter(9)).filter(ImageFilter.GaussianBlur(2)).resize((W,H),Image.BICUBIC)).astype(float)/255
B=np.where(m[...,None],med*(.62+.38*np.clip(1-(hz-yy)/(H*.14),0,1)**2)[...,None],B); hzc=haze(W,H,eye,yaw,pitch,f)*M[...,None]
import os
open('/tmp/r2/mi/m.luau','w').write('') 
src=open('/tmp/sea/SeaMirror.lua').read(); cfg=open('/tmp/r2/mi/cfg.txt').read()
def mirror(k,T):
    """their own module: where each light stands in the water"""
    Lx=[l for l in L][:4000]; s='local function mod()\n'+src.replace('--!strict','').replace('--!native','').replace('export type','type').replace('local here = script.Parent :: any','').replace('local Config = require(here:WaitForChild("SeaConfig"))','local Config={Mirror='+cfg+'}')+'\nend\nlocal M=mod()\nlocal L={}\n'
    s+=''.join('L[#L+1]={x=%.2f,y=%.2f,z=%.2f,size=%.2f,g=%.3f,c=%d}\n'%(*l['p'],l['s'],l['g'][k],i) for i,l in enumerate(Lx))
    s+='for _,i in M.choose(L,%f,%f,%f,%f,%f,-3000,150) do for k=1,4 do local x,z,lo,wi,tx,tz,sh=M.stroke(L[i],%f,%f,%f,-3000,i,k,%f) print(L[i].c,x,z,lo,wi,tx,tz,sh*L[i].g) end end'%(*eye,math.sin(yaw),-math.cos(yaw),*eye,T)
    open('/tmp/r2/mi/m.luau','w').write(s); o=subprocess.run(['/tmp/luau/luau','/tmp/r2/mi/m.luau'],capture_output=True,text=True); print(o.stderr[:300]); q=2; I=Image.new('RGB',(W*q,H*q)); Dr=ImageDraw.Draw(I)
    cy,sy=math.cos(yaw),math.sin(yaw); F=np.array([sy*math.cos(pitch),math.sin(pitch),-cy*math.cos(pitch)]); rt=np.array([cy,0,sy]); up=np.cross(rt,F); n=0
    def P(x,z):
        u=np.array([x,-3000,z])-eye; zz=u@F; return None if zz<1 else ((W/2+f*(u@rt)/zz)*q,(H/2-f*(u@up)/zz)*q)
    for l in o.stdout.split('\n'):
        a=l.split()
        if len(a)<8: continue
        c=int(a[0]); x,z,lo,wi,tx,tz,sh=map(float,a[1:]); sq=math.sqrt(max(sh,0)); lo*=sq; wi*=sq; pts=[P(x+tx*lo,z+tz*lo),P(x-tz*wi,z+tx*wi),P(x-tx*lo,z-tz*lo),P(x+tz*wi,z-tx*wi)]
        if any(t is None for t in pts) or sh<=.01: continue
        Dr.polygon(pts,fill=tuple(int(v*min(1,sh*1.3)) for v in Lx[c]['c'])); n+=1
    I=I.resize((W,H),Image.BOX); a=np.asarray(I).astype(float)/255; b=np.asarray(I.filter(ImageFilter.GaussianBlur(W/400))).astype(float)/255; return (a+b*.8)*water[...,None]
for k,T in enumerate(ts.split(',')):
    for l in L:
        if l['b']: l['p']=l['b'][k]
    o=paint(B,L,k,eye,yaw,pitch,f,M,cap=1800,clouds=hzc,dep=D)+mirror(k,float(T)); Image.fromarray((np.clip(o,0,1)*255).astype('uint8')).save(f'/tmp/r2/c_{v}_{k}.png')
