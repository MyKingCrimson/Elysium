"""Lotan's outline from straight above for the sea's painter: 12 pictures of one swimming bend (white shape on nothing) and the places of the lights along the flank."""
import json,glob,sys,re,numpy as np
from PIL import Image,ImageFilter
j=json.load(open('/tmp/L/out/lotan.json'));n=j['n'];b=open('/tmp/L/out/lotan.bin','rb').read();o=0
def get(t,s):
    global o;a=np.frombuffer(b,t,n*s,o).reshape(n,s);o+=a.nbytes;return a
P=get('<f4',3).astype(np.float32);get('i1',4);get('u1',4);J=get('u1',4);W=get('u1',4)/np.float32(255);ch=j['chains'];B=np.array(j['bones']);out=sys.argv[1]
fs=sorted(glob.glob('/tmp/L/t1/sw/swim_*.json'),key=lambda f:float(f[:-5].split('_')[-1]));data=[];S=.8;w,h=1240,400
for f in fs:
    t=float(f[:-5].split('_')[-1]);D=np.array(next(x for x in json.load(open(f)) if x['name']=='lotan')['D'],np.float32).reshape(-1,4,4)
    Q=np.zeros((n,3),np.float32);H=np.c_[P,np.ones(n,np.float32)]
    for c in range(4): Q+=W[:,c:c+1]*np.einsum('ni,nij->nj',H,D[J[:,c]])[:,:3]
    im=np.zeros((h*2,w*2),np.uint8)
    T=Q[:n//3*3].reshape(-1,3,3)
    for u,v in ((1/3,1/3),(1,0),(0,1),(0,0),(.5,.5),(.5,0),(0,.5)):
        R=T[:,0]*(1-u-v)+T[:,1]*u+T[:,2]*v;x=((R[:,0]*S+w/2)*2).astype(int);y=((R[:,2]*S+h/2)*2).astype(int);k=(x>=0)&(x<w*2)&(y>=0)&(y<h*2);im[y[k],x[k]]=255
    m=Image.fromarray(im).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3)).resize((w,h),Image.LANCZOS)
    rgba=Image.new('RGBA',(w,h),(255,255,255,0));rgba.putalpha(m);name=f'lotan-above-{len(data):02d}.png';rgba.save(f'{out}/{name}')
    pt=lambda i,off=(0,0,0):(np.r_[B[i]+off,1]@D[i])[:3]
    i0,c=ch['spine'];lights=[]
    for k in range(14):
        i=i0+c-5-int(k*3.6);z=B[i][2];r=13+16*np.clip((z+440)/640,0,1);p=pt(i,(r*.8,r*.45,0));lights.append([round(float(v),1) for v in p]+[round(6.5-3.4*k/13,1)])
    eye=[round(float(v),1) for v in pt(ch['eyeL'][0])]
    data.append(dict(file=name,time=round(t,2),spine=[[round(float(v),1) for v in pt(i0+i)] for i in range(c-1,-1,-4)],lights=lights,eye=eye))
json.dump(dict(studsPerPixel=1/S,size=[w,h],middle='picture middle = x 0, z 0; +x right, +z down; head on the left',loopSeconds=8,lights='x, y, z, radius; head to tail; light them in this order, the eye last',frames=data),open(f'{out}/lotan-above.json','w'),indent=0)
