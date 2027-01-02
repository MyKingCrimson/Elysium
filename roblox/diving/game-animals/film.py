"""python3 film.py NAME sheet|film SCALE [from to] : stills of swimming and the blow (sheet), or every picture at 24 a second -> /tmp/ga/film/NAME_####.png"""
import sys,os; A=sys.argv[:]
import view; from view import *; from motion import Animal
from PIL import ImageDraw
def double(d,P,N): b=np.repeat(d['both'],3); r=lambda Q:Q[b].reshape(-1,3,3)[:,::-1].reshape(-1,3); return np.r_[P,r(P)-.012*r(N)],np.r_[N,-r(N)]
if __name__=='__main__':
    name,mode,sc=A[1],A[2],float(A[3]); a=Animal(name); d=np.load(f'/tmp/ga/{name}.npz'); studio(); bpy.context.scene.render.film_transparent=False; bpy.context.scene.render.use_persistent_data=True; load(name); o=bpy.data.objects[name]; os.makedirs('/tmp/ga/film',exist_ok=True)
    LEN=5.2 if name=='whale' else 3.6; SW=4.0                                          # seconds of swimming, then the blow, then on
    B=a.P; c=(B.min(0)+B.max(0))/2; r=np.ptp(B,axis=0); D=max(r[0],1.3*r[1],2*r[2])*2.9; ds=[unit(V(.45,-1,.32)),unit(V(1,-.55,.12))]
    def put(t):
        act=t-SW if t>=SW and t<SW+LEN else None; P,N,_,_=a.pose(a.angles(t,act),act); P,N=double(d,P,N); o.data.vertices.foreach_set('co',P.astype('f').ravel()); o.data.normals_split_custom_set_from_vertices(N.astype('f')); o.data.update()
    if mode=='sheet':
        W,H=int(800*sc),int(450*sc); ts=[0,.6,1.2,1.8]+[SW+x*(1.4 if name=='whale' else 1) for x in (.6,1.05,1.2,1.35,1.5,1.7,2.1,2.6)]; S=Image.new('RGB',(W*4,H*3*(2 if len(A)>4 else 1)))
        for v in range(2 if len(A)>4 else 1):
            for i,t in enumerate(ts): put(t); f=f'/tmp/ga/film/_{name}.png'; shoot(f,tuple(c+ds[v]*D),tuple(c),58,(W,H),5); im=Image.open(f).convert('RGB'); ImageDraw.Draw(im).text((8,6),f'{t:.2f}'+(f' blow {t-SW:.2f}' if t>=SW else ''),fill=(20,30,40)); S.paste(im,(W*(i%4),H*(i//4+3*v)))
        S.save(f'/tmp/ga/{name}_sheet.jpg',quality=90)
    else:
        n=int((SW+LEN+.4)*24); lo,hi=(int(A[4]),int(A[5])) if len(A)>5 else (0,n)
        for f in range(lo,min(hi,n)): put(f/24); shoot(f'/tmp/ga/film/{name}_{f:04d}.png',tuple(c+ds[0]*D),tuple(c),58,(int(1280*sc),int(720*sc)),8)
