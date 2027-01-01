"""python3 wet_skin.py OUTDIR KIND.. : the approved skins a step nearer to life: belly paler, back deeper, colours a little quieter, soft mottling and fine scars; writes KIND.png (same layout, so only the picture is new) and KIND_rough.png (where the hide shines wet: back and brow, never the belly)"""
import sys,os,numpy as np; from PIL import Image; from scipy import ndimage
def skin(name,out):
    d=np.load(f'/tmp/ga/{name}.npz'); im=np.asarray(Image.open(f'/tmp/ga/{name}.png').convert('RGB'),float)/255; S=im.shape[0]; P,N,UV,both=d['P'],d['N'],d['UV'],d['both']; nz=np.full((S,S),np.nan); pos=np.zeros((S,S,3)); q=UV*S
    for t in range(len(P)):
        a,b,c=q[t]; lo=np.maximum(np.floor(q[t].min(0)-1),0).astype(int); hi=np.minimum(np.ceil(q[t].max(0)+1),S).astype(int); dd=(b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
        if abs(dd)<1e-9 or (hi<=lo).any(): continue
        gx,gy=np.meshgrid(np.arange(lo[0],hi[0]),np.arange(lo[1],hi[1])); x,y=gx+.5-a[0],gy+.5-a[1]; v=(x*(c[1]-a[1])-y*(c[0]-a[0]))/dd; w=(y*(b[0]-a[0])-x*(b[1]-a[1]))/dd; e=.05+.6/max(1.,abs(dd)**.5); ok=(v>-e)&(w>-e)&(v+w<1+e); v,w=v[ok].clip(0,1),w[ok].clip(0,1); u=(1-v-w)[:,None]
        nz[gy[ok],gx[ok]]=0. if both[t] else (N[t][0,2]*u[:,0]+N[t][1,2]*v+N[t][2,2]*w); pos[gy[ok],gx[ok]]=P[t][0]*u+P[t][1]*v[:,None]+P[t][2]*w[:,None]
    i=ndimage.distance_transform_edt(np.isnan(nz),return_distances=False,return_indices=True); nz=nz[i[0],i[1]]; pos=pos[i[0],i[1]]
    ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); r=np.random.default_rng(4); noise=lambda s,k:sum(np.sin(pos@(r.normal(size=3)*s)+r.uniform(0,6))for _ in range(k))/k**.5
    m=noise(1.1,6)*.5+noise(3.2,6)*.3; belly=ss(.05,-.75,nz+.14*m); back=ss(.25,.95,nz+.10*m); l=im.mean(-1,keepdims=True); c=l+(im-l)*.86; strong=np.clip(1.6-3*l[...,0],.25,1)                          # eyes, teeth and light marks keep their own colour
    c=c*(1-.20*back*strong)[...,None]; pale=np.array([.80,.82,.76]); c=c+(pale*(.55+.45*l)-c)*(.46*belly*strong)[...,None]; c=c*(1+.07*m*strong)[...,None]
    if name=='whale':                                                                          # the tail's root had a hard white ring that read as a loose joint: skin like the rest, a few pale scars left
        x=pos[...,0]+.35*m; ring=ss(-21.4,-20.6,x)*(1-ss(-17.2,-16.2,x))*ss(.5,.62,l[...,0]); dark=np.array([.17,.27,.29])*(1+.10*m[...,None]); scar=(.35*ss(.86,1.05,noise(2.4,7)))[...,None]; c=c+((dark*(1-scar)+pale*scar)-c)*ring[...,None]
    Image.fromarray((np.clip(c,0,1)*255+.5).astype('uint8')).save(f'{out}/{name}.png'); ro=.70-.17*back+.12*belly+.07*noise(4.,8)+.05*noise(11.,8); Image.fromarray((np.clip(ro,.42,.9)*255).astype('uint8')).resize((S//2,S//2),Image.LANCZOS).save(f'{out}/{name}_rough.png'); os.system(f'cp /tmp/ga/{name}_glow.png {out}/'); print(name)
if __name__=='__main__':
    os.makedirs(sys.argv[1],exist_ok=True); [skin(k,sys.argv[1]) for k in sys.argv[2:]]
