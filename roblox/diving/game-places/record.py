"""Runs a place's drawing script without drawing: every painted face, animal, lamp, colour of the water and the camera is written down instead. record(LETTER) -> Scene"""
import sys,os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../sea-animals')); _a=sys.argv; sys.argv=['r','1']
import importlib,numpy as np,types
import drake_kit as K, sea as S, places as PL
sys.argv=_a
FILE=dict(zip('ABCDEFGHIJKLMNOPQ',['places_a']*4+['places_b']*5+['places_c']*8))
class Rec:
    __slots__=('T','X','N','paint','both','k','kind')
def record(L):
    out=types.SimpleNamespace(letter=L,rec=[],beasts=[],swim=[],water=None,camera=None,lamps=PL.LAMPS,streams=PL.STREAMS,lights=[],shoals=[])
    def add(s,T,paint,X=None,soft=None,cell=.13,both=False):
        T=np.asarray(T,float)
        if len(T)==0: return
        r=Rec(); fn=K.unit(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])); r.T=T; r.X=np.zeros((len(T),3,1)) if X is None else np.asarray(X,float); r.N=np.repeat(fn[:,None],3,1) if soft is None else K.unit(np.repeat(fn[:,None],3,1)*K.HARD+soft*(1-K.HARD)); r.paint=paint; r.both=both; r.k=1.; r.kind='solid'; s.tris+=len(T); s.C.append(len(out.rec)); s.G.append(0); s.P.append(np.zeros((1,3,3))); s.N.append(np.zeros((1,3,3))); out.rec.append(r)
    def build(s,name):
        s.P,s.N,s.C,s.G=[],[],[],[]; import bpy
        if name not in bpy.data.objects: bpy.context.collection.objects.link(bpy.data.objects.new(name,None))
        return 0
    def calm(M,k,frm=0):
        for i in range(frm,len(M.C)): out.rec[M.C[i]].k*=k
    def roofed(M):
        for i in M.C:                                                                 # only the lid itself: water's surface or ice, not what hangs below it
            r=out.rec[i]; a=np.linalg.norm(np.cross(r.T[:,1]-r.T[:,0],r.T[:,2]-r.T[:,0]),axis=1).sum()/2
            if a>9000 and r.T[...,2].min()>30: r.kind='roof'
        M.P,M.N,M.C,M.G=[],[],[],[]
    def beast(name,at,yaw=0,pitch=0,roll=0,s=1.): out.beasts.append((name,tuple(at),yaw,pitch,roll,s)); R=S.turn(yaw,pitch,roll)*s; return lambda p:R@K.V(*p)+K.V(*at)
    def swim(at,yaw=0,pitch=0,lampcol='#ffb35a'): out.swim.append((tuple(at),yaw,pitch,lampcol)); PL.LAMPS.append((K.V(*at)+S.turn(yaw,pitch)@K.V(2.9,1.95,-.3),K.hx(lampcol),5.5,.8))
    def waterize(cols,dist,near=0,mist=None,cap=.97): out.water=(cols,dist,near,mist,cap)
    def picture(key,cols,cam,look,lens,shafts=None,motes=None,vig=('#000000',.45),amb=.9,sun=3.,suncol='#fff3d8',rot=(38,0,24),top=None): out.camera=dict(cols=cols,cam=cam,look=look,lens=lens,shafts=shafts,motes=motes,amb=amb,sun=sun,suncol=suncol,rot=rot)
    K.Mesh.add=add; K.Mesh.build=build; mod=importlib.import_module(FILE[L])
    for m in (PL,mod):
        for n,f in dict(calm=calm,roofed=roofed,beast=beast,swim=swim,waterize=waterize,picture=picture).items(): setattr(m,n,f)
    _sh=PL.__dict__.setdefault('_shoal0',PL.shoal)
    def shoal(M,c,n,sp,a,b,s=1.1,yaw=0.):                                             # fish swim in the game: only where, how many and their colours
        k=len(out.rec); m=len(M.C); _sh(M,c,n,sp,a,b,s,yaw); del out.rec[k:],M.C[m:],M.P[m:],M.N[m:],M.G[m:]; out.shoals.append((tuple(map(float,c)),n,tuple(sp),a,b,s,yaw))
    PL.shoal=mod.shoal=shoal
    _li=PL.__dict__.setdefault('_light0',PL.light)
    def light(p,col,r,s=1.,e=0):                                                       # a real light of the drawing is written down: bake_place paints what it throws on the stone
        _li(p,col,r,s)
        if e>600: out.lights.append((K.V(*p),K.hx(col),e))
    PL.light=mod.light=light
    _tu=PL.__dict__.setdefault('_tube0',PL.tube)
    def rock(M,c,r,P,cell=.6):                                                         # pebbles and coral tips with a third of the faces, from the same dice
        th=np.linspace(0,np.pi,6); ph=np.linspace(0,2*np.pi,8,endpoint=False); Q=np.stack([np.sin(th)[:,None]*np.cos(ph),np.sin(th)[:,None]*np.sin(ph),np.cos(th)[:,None]*np.ones(8)],-1)*(1+PL.U_(-.2,.2,(6,8,1))); Q[0]=Q[0].mean(0); Q[-1]=Q[-1].mean(0)
        if L in 'MC' and max(r)<1.3: Q=Q[[0,2,3,5]][:,[0,2,3,5,6]]
        M.grid(K.V(*c)+Q*np.array(r),np.zeros((*Q.shape[:2],2)),P,close=True,cell=cell)
    PA=importlib.import_module('places_a'); PL.rock=mod.rock=PA.rock=rock                                    # the reef towers borrow the corals of place C
    def tube(M,ctl,paint,n=10,sides=8,*a,**k): return _tu(M,ctl,paint,n,min(sides,5) if L in 'MC' and n<6 else sides,*a,**k)
    PL.tube=mod.tube=PA.tube=tube
    PL.R_=np.random.default_rng(11); M=PL.new(); getattr(mod,'Mm' if L=='M' else L)(M); return out
if __name__=='__main__':
    for L in sys.argv[1:]:
        s=record(L); T=np.concatenate([r.T for r in s.rec]); ar=np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1).sum()/2; print(L,'triangles',len(T),'pieces',len(s.rec),'area',int(ar),'box',T.reshape(-1,3).min(0).round(),T.reshape(-1,3).max(0).round(),'beasts',[b[0] for b in s.beasts],'swim',s.swim[:1],'cam',s.camera['cam'],s.camera['look'],'lamps',len(s.lamps),'streams',len(s.streams),flush=True)
