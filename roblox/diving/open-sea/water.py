"""The game's own water over a scene without any (raw.py): the sums of DiveLook, before and now. python3 water.py RAW.npz OUT.jpg [old|new] [hour]
Roblox: lit picture -> linear fog -> colour correction (tint, contrast) -> the veil (a screen sheet) ; shafts are strips of light in the world. Approximate: the engine's own light differs."""
import sys,math,re,os
import numpy as np
from PIL import Image
HERE=os.path.dirname(os.path.abspath(__file__)); hx=lambda s:np.array([int(s[i:i+2],16) for i in (1,3,5)])/255.
V3=np.array([.95,1.,1.]); D=np.load(sys.argv[1],allow_pickle=True); out=sys.argv[2]; new=(sys.argv[3] if len(sys.argv)>3 else 'new')=='new'; im=D['im']; al=im[...,3:]; c=im[...,:3]; z=D['z'][...,None]; H,W=al.shape[:2]; depth=float(D['depth']); reg=str(D['region']); cam,look=D['cam'],D['look']; f=float(D['f'])*W
th=open(HERE+'/../theme_dive.lua.txt').read(); B=[(0,180,.07,1.),(30,135,.07,.62),(90,105,.1,.26),(160,85,.16,.05)]
bands=[[hx(q) for q in re.findall(r'hex\("(#\w+)"\)',l)] for l in re.search(r'Bands = \{(.*?)\n\t\}',th,re.S)[1].strip().split('\n')]
i=max(k for k in range(4) if depth>=B[k][0]); j=min(i+1,3); sh=0. if i==3 else (depth-B[i][0])/(B[j][0]-B[i][0]); m=lambda a,b:a+(b-a)*sh
src=open(HERE+'/../DiveLook.lua').read(); k_=re.search(r'function Rules.band.*?\nend',open(HERE+'/../DiveRules.lua').read(),re.S)[0]
sight,clear,light=m(B[i][1],B[j][1]),m(B[i][2],B[j][2]),m(B[i][3],B[j][3]); sun=1.
F=look-cam; F/=np.linalg.norm(F); R=np.cross(F,[0,0,1]); R/=np.linalg.norm(R); U=np.cross(R,F); pitch=math.asin(F[2])
rgn={k:([hx(q) for q in re.findall(r'hex\("(#\w+)"\)',v)],hx(s)) for k,v,s in re.findall(r'(\w+) = \{ tones = \{(.*?)\}, shaft = hex\("(#\w+)"\)',th)}
if new:
    k=np.clip((depth-50)/90,0,1); T=[a*(1-k)+b*k for a,b in zip(rgn[reg][0],rgn['deep'][0])]; at=np.clip(2.2-pitch/.5,1,4)-1; q=min(2,int(at)); fog=T[q]*(1-(at-q))+T[q+1]*(at-q); rays=float(re.search(r'\t%s = \{ tones.*?rays = ([\d.]+)'%reg,th)[1]); c=c*(1+(1.3*k*.55*V3+0)*np.clip(1-z/60,0,1)**1.5); beam=rgn[reg][1]*(1-k)+rgn['deep'][1]*k; day=max(light,.5)*rays*1.5*np.clip((165-depth)/55,0,1); tk=.45
else:
    own={'reefs':'#5FB0AE','storm':'#51707A','north':'#5C8F8E','south':'#46598A','cradle':'#6F9196'}.get(reg); fog=m(bands[i][0],bands[j][0]); fog=fog+(hx(own)-fog)*.3*light if own else fog; beam=m(bands[i][2],bands[j][2]); day=light; tk=1.
g=np.clip((z-sight*clear)/(sight-sight*clear),0,1); a=c*(1-g)+fog*g; a=a*al+fog*(1-al); zz=np.where(al>.5,z,1e4)[...,0]
# shafts: every strip a sheet that turns to the eye
r=np.random.default_rng(11); y,x=np.mgrid[0:H,0:W]; eye=np.array(cam); long=np.clip(depth+40,90,170) if new else 90
for n in range(4 if new else 6):
    an,rr=r.uniform(-.9,.9)+math.atan2(F[1],F[0]),(14+r.uniform()*60)*(2.1 if new and n%2 else 1); top=np.array([eye[0]+math.cos(an)*rr,eye[1]+math.sin(an)*rr,0.]); bot=top+np.array([16,-9,-90.])*long/90; life=.7+.3*math.sin(n*2) if new else .6+.4*math.sin(n*2); s=.2/(6 if new else 4)*life*day; wd=.7+(n+1)%3*.35 if new else 1+n%3*.5
    ts=np.linspace(0,1,60); P=top+(bot-top)*ts[:,None]-eye; zc=P@F; ok=zc>2; 
    if ok.sum()<4: continue
    X=W/2+(P@R)/np.maximum(zc,2)*f; Y=H/2-(P@U)/np.maximum(zc,2)*f; o=np.argsort(Y[ok]); Yk,Xk,Zk,Tk=(v[ok][o] for v in (Y,X,zc,ts)); yy=y[:,0]; ins=(yy>=Yk[0])&(yy<=Yk[-1]); xc=np.interp(yy,Yk,Xk)[:,None]; zk=np.interp(yy,Yk,Zk)[:,None]; t_=np.interp(yy,Yk,Tk)[:,None]; d=np.linalg.norm(top[:2]-eye[:2]); gf=np.clip((d-sight*clear)/(sight*(1-clear)),0,1)
    for q in ([((i_-.5)/6)**.8 for i_ in range(1,7)] if new else (.25,.5,.75,1.)): w=(15*wd*(1-.65*t_) if new else 8+(20*wd-8)*t_)*q*f/np.maximum(zk,2)/2; A=(np.abs(x-xc)<w)*ins[:,None]*s*(np.interp(t_,[0,.4,1],[1,.55,0]) if new else 1-t_)*(zk<zz); A=A[...,None]; tone=beam*(1-gf*.5)+fog*gf*.5; a=a*(1-A*.4)+tone*A
tint=m(bands[i][1],bands[j][1]); tint=1+(tint-1)*tk; lum=a.mean(-1,keepdims=True); a=lum+(a-lum)*1.04; ct=.08*min(1,light*2)*(1); a=(a*tint-.2*(1-light)*light*(1)-.5)*(1+ct)+.5; a=np.clip(a,0,1)
if new:
    sl=np.clip(math.tan(pitch)/(2*math.tan(math.radians(35))),-.65,.65); v=(y[:,0]+.5)/H-sl; O=np.interp(v,[-.7,0,.47,.6,1,1.7],[.52,.26,0,0,.34*.6,.34*.6])[:,None,None]; col=np.where((v<.53)[:,None,None],T[0],T[3]); a=a*(1-O)+col*O
Image.fromarray((np.clip(a,0,1)*255).astype('uint8')).save(out,quality=93); print(out,reg,'depth %.0f'%depth,'fog',(fog*255).astype(int))
