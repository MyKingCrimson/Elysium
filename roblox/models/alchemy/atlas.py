"""One 1024 picture for all 22 alchemy plants: a cell per petal, leaf, stem and heart. u = across the petal, v = root (0) to tip (1)."""
import numpy as np,json
from PIL import Image,ImageFilter
H=lambda s:np.array([int(s[i:i+2],16) for i in(0,2,4)],float)
W_,H_=128,192;r=np.random.default_rng(3)
def noise(w,h,fx,fy,seed):
    q=np.random.default_rng(seed).random((fy+1,fx+1));return np.asarray(Image.fromarray((q*255).astype('uint8')).resize((w,h),3),float)/255-.5
def cell(c,vein=.10,nv=7,edge=None,spot=None,rough=.05,rib=None,cut=None,band=None,fuzz=0,wedge=None,seed=0,w=W_,h=H_):
    v,u=np.mgrid[0:h,0:w];v=(v+.5)/h;u=(u+.5)/w*2-1;c=[H(x) for x in c];k=np.linspace(0,1,len(c));A=np.stack([np.interp(v,k,[q[i] for q in c]) for i in range(3)],-1)
    f=1+vein*(np.cos(u*np.pi*nv+.6*np.sin(v*5))**2-.5)*(1-v*.55)*1.6;f*=1+rough*2*(noise(w,h,9,13,seed)+.6*noise(w,h,30,40,seed+1));A=A*f[...,None]
    m=lambda a,col:A*(1-a[...,None])+H(col)*a[...,None]
    if edge:A=m(np.clip((abs(u)-.72)/.28,0,1)**1.3*.75+np.clip((v-.9)/.1,0,1)*.4*(abs(u)<.72),edge)
    if rib:A=m(np.exp(-(u/.07)**2)*.75*(1-.5*v),rib)
    if rib and nv<0:pass
    if band:A=m(np.exp(-(u/(.30*(1-v)+.02))**2)*np.clip((band[1]-v)/.16,0,1)*.9,band[0])
    if spot:
        q=np.random.default_rng(seed+5)
        for _ in range(spot[1]):
            a,b=q.uniform(-.6,.6),q.uniform(.1,spot[2]);A=m((((u-a)*w/2)**2+((v-b)*h)**2<q.uniform(1.6,4.2)**2)*.8,spot[0])
    if fuzz:A+= (np.random.default_rng(seed).random((h,w,1))-.5)*fuzz
    if wedge:                                           # wedge-script: a head and a tail
        q=np.random.default_rng(seed+9)
        for j in range(9):
            for i in(-.3,.12):
                y0,x0=.16+j*.085,i+q.uniform(-.05,.05)
                if abs(x0)>.75*np.sin(np.pi*min(y0+.08,1)):continue
                if q.random()<.6:d,t=(v-y0)/.075,abs(u-x0)/.17
                else:d,t=(u-x0+.2)/.44,abs(v-y0-.02)/.028
                A=m(((d>0)&(d<1)&(t<np.clip(1-d,0,1)**1.5*1.15+.12)*(d<1))*.72,wedge)
    return np.clip(A,0,255).astype('uint8')
C=dict(
 mar=cell(['9a3f14','d9802a','f0a83a','ffd468'],.16,8,edge='ffdf8a',seed=1),
 rain=cell(['34509e','5f82d2','86a8ec','c6dafc'],.16,5,rib='dfeaff',seed=2),
 thr=cell(['b8527a','e08aa6','f3adc2','ffd6de'],.12,5,seed=3),
 fall=cell(['f2dca0','7a2f5e','6a2450','8c4474'],.34,9,edge='b06a98',band=('f0c04a',.42),seed=4),
 std=cell(['5c1f48','8a3a6e','a65a8c','c487ae'],.22,8,edge='d3a0c4',seed=5),
 brush=cell(['5a2c8c','8a4cb6','b47cdc','ecc8fa'],.1,4,seed=6),
 lan=cell(['f6cf7c','f3e4b6','efe6c8','fbf6e2'],.08,6,rib='d8b878',edge='fffbe8',seed=7),
 bone=cell(['cfc4ae','ece5d4','f7f2e8','d8c6bc'],.10,6,seed=8),
 salt=cell(['d9c070','eceedd','faf8ee','ffffff'],.10,5,rib='c3d3bd',seed=9),
 frost=cell(['d8d8b8','efeee4','faf9f5','ffffff'],.05,4,fuzz=26,seed=10),
 dusk=cell(['2c0613','5c0f26','7b1630','a63d54'],.14,7,edge='b9566b',seed=11),
 ash=cell(['e8702a','a89488','c2bcb3','dedad2'],.22,7,rib='8e877e',edge='f3f0ea',seed=12),
 serp=cell(['6a1f16','b5641f','dfa63a','f9d883'],.30,7,edge='ffe7a4',seed=13),
 fell=cell(['6fa27c','a8b49a','c6d2ba','e3ecd8'],.20,6,rib='7fcf9a',seed=14),
 dust=cell(['f6f0c0','f0a9d0','f4cae2','fff0f8'],.14,7,rib='d2609e',edge='fff8fc',spot=('c24a8c',26,.55),seed=15),
 led=cell(['2a2521','bdb3a4','dcd5c9','efe9df'],.16,7,rib='b9afa0',seed=16),
 uns=cell(['a59d98','cfc8c2','ece6e0','ffffff'],.16,7,edge='ffffff',seed=17),
 tent=cell(['54748a','86a5c0','b4cce2','eef8ff'],.10,3,seed=18),
 moon=cell(['8296a6','b2c1d0','ccd7e3','e6eef6'],.08,5,edge='eef4fa',wedge='41597c',seed=19),
 wick=cell(['2a1408','5a2e10','7d4515','b8803c'],.16,6,edge='d09a50',rib='3a1c0a',seed=20),
 pact=cell(['f6f2e4','9accd8','559cbe','3a7ca6'],.20,7,edge='8cc8dc',seed=21),
 step=cell(['8a3a58','dcb4b0','eedcd2','fff8f2'],.14,6,seed=22),
 L_green=cell(['33491f','4f6e30','68893e','8fae58'],.10,6,rib='a8bf74',seed=31),
 L_dark=cell(['1f3a22','2f5632','41703f','66945a'],.12,7,rib='7fa870',seed=32),
 L_blue=cell(['3a5444','56745a','73907a','9db59a'],.10,5,rib='b4c8ae',seed=33),
 L_silver=cell(['6d7c6c','8a9a86','a9b7a4','d3dccb'],.06,4,rib='c5d0bd',fuzz=12,seed=34),
 L_thorn=cell(['4f6038','72834e','93a268','d9dca4'],.14,6,rib='d4dba8',seed=35),
 L_ink=cell(['100e0d','1f1c1a','2f2b29','514b47'],.16,5,rib='5d5550',seed=36),
 L_ash=cell(['403d3a','6a6660','85807a','aaa59e'],.16,6,rib='b5b0a8',seed=37),
 L_swamp=cell(['1c3122','31503a','47684c','6f8c62'],.14,7,rib='87a777',seed=38),
 L_fresh=cell(['3f8a34','64b04a','86cc62','bdeb92'],.12,6,rib='c8f0a0',seed=39),
 L_dead=cell(['3c3026','5f4f40','7c6a57','a08c74'],.20,6,rib='4a3c30',seed=40),
 moss=cell(['4c7832','547f36','5a8839'],.0,3,rough=.30,fuzz=40,seed=41),
 L_moon=cell(['3c4f4c','5d6f66','7f948c','b6c8c4'],.10,5,rib='c8dad6',seed=42),
 body=cell(['263c48','3b5560','4f7080','7fa2ae'],.16,9,spot=('a9cad4',30,.9),seed=43),
)
F_={k:cell([a,b,c],.0,2,rough=.18,w=64,h=64,seed=50+i,spot=s) for i,(k,a,b,c,s) in enumerate([('seed','4a220c','7a3f16','b06a24',('e8a23a',14,.95)),('gold','b8862a','e0b23e','f7dc78',None),('ink','0a0807','14110f','3a332f',None),('pearl','d9d4c4','f2efe6','ffffff',None),('bud','5a7036','7f9650','a8ba70',None),('straw','8a7a3e','cbb45a','f0e290',None),('dew','8fb4e8','cfe2fa','ffffff',None),('scale','3c5a2c','6f8a4a','a9b870',None),('sap','7a2a1a','b85a24','f0b050',None),('white','ffffff','ffffff','ffffff',None)])}
if __name__=='__main__':
    A=np.zeros((1024,1024,3),'uint8');R={}
    for i,(k,c) in enumerate(C.items()):x,y=i%8*128,i//8*192;A[y:y+192,x:x+128]=c;R[k]=(x,y,128,192)
    for i,(k,c) in enumerate(F_.items()):x,y=i*64,960;A[y:y+64,x:x+64]=c;R[k]=(x,y,64,64)
    Image.fromarray(A).save('alchemy-atlas.png');json.dump(R,open('rects.json','w'));print(len(C))
