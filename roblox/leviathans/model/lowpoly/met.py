"""the game model met in the concept's own weather: python3 met.py lotan hero|face SCALE -> g_lotan_hero.png"""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; import dread; from pose import *
who,view_,k=sys.argv[1],sys.argv[2],float(sys.argv[3]); J=json.load(open(f'out/{who}/bones.json'))
if who=='lotan':
    def build(M,ctl,gaze,head_dir=None,gape=26,**q):
        f=unit(V(*head_dir)); up=unit(V(0,0,1)-f*f[2]); fr,_=frames(ctl,[0.]); N=fr[0][:3,2]; up=unit(N-f*(N@f)); H=np.stack([f,np.cross(up,f),up],1); D,W=solve(J,ctl,{'Jaw':((0,1,0),gape-30)},H); show('lotan',D,1/SC); return None,None
    lotan.build=build; o=dread.Dark.build; dread.Dark.build=lambda s,n:0 if n=='lotan' else o(s,n)
else:
    mod=__import__(who)
    def build(M,*a,**k): show(who,None,1/SC)
    if who!='shaqum': mod.build=build
    else:
        def build(M,ctl,look_,see=None,s1=None,step=1,back=None):
            L=mod.spine(ctl,50)[1][-1]; T=mod.Trunk(ctl,int(L/mod.RING*5)+1,26,mod.Rof(L),mod.sec,up=V(-1,0,0) if abs(unit(V(*ctl[1])-V(*ctl[0]))[2])>.75 else V(0,0,1)); P,t,N,S,r=T.at(0); f=unit(V(*look_)); u=unit(N-f*(N@f)); u=u if back is None else unit(V(*back)-f*(V(*back)@f)); T.X=Xf(P+f*.25,np.stack([f,np.cross(u,f),u],1),mod.R0*1.03)
            R=rest(J['bones']); par={b['n']:b['p'] for b in J['bones']}; cut={n:(a/SC,b/SC) for n,a,b in J['cut']}; pose=json.load(open('shaqum_pose.json')) if 0 else {}
            def lay(piece,shift):
                D={}
                for b in J['bones']:
                    n=b['n']; k=n if n[0]=='S' and n[1].isdigit() else None
                    if k:
                        s=int(n[1:])*J['spine'][1]/SC+shift; p,t,N,S,_=T.at(min(max(s,0),T.L-.5)); W=np.eye(4); W[:3,:3]=np.stack([-t,-S,N],1); W[:3,3]=(p+t*max(0,s-T.L+.5))*SC; D[n]=W@np.linalg.inv(R[n])
                    elif n=='Head': W=np.eye(4); W[:3,:3]=T.X.R; W[:3,3]=T.at(0)[0]*SC; D[n]=W@np.linalg.inv(R[n])
                    else: D[n]=D[par[n]]
                show(who,D,1/SC,only=[piece])
            lay('Head',0); lay('Front',0); a,b=cut['Middle']; s=a; n=0
            while s<min(s1 or T.L,T.L)-(0): lay('Middle',s-a); s+=b-a; n+=1
            print('lengths laid',n); return T
        mod.build=build
    if who=='nuru':
        def build(M,at,yaw,pitch,arms,lamps,gaze):
            sh=np.eye(4); sh[:3,3]=(V(*at)-V(-3,2,17))*SC; D={b['n']:sh.copy() for b in J['bones']}; X=Xf(at,rot(yaw,pitch),1.); hd=Xf(X((9.5,0,-10.2)),X.R@rot(0,8),2.2); names=[b['n'] for b in J['bones']]
            for i,(a,r) in enumerate(arms): chain(J,[n for n in names if n.startswith(f'Arm{i+1}_')],[tuple(hd((-.4,(1 if i%2 else -1)*(1.0+.5*(i//2)),-1.6-.5*(i//3))))]+list(a),D)
            for i,(a,r) in enumerate(lamps): chain(J,[n for n in names if n.startswith('Lamp'+'RL'[i])],[tuple(hd((-1.5,(-1 if i==0 else 1)*1.6,2.4)))]+list(a),D)
            show(who,D,1/SC)
        mod.build=build
    def named(s,n):
        if n!=who: return o(s,n)
        e=bpy.data.objects.new(who,None); bpy.context.collection.objects.link(e)
        for p in [q for q in bpy.data.objects if q.name.split('.')[0] in J['pieces']]: p.parent=e
        return 0
    o=dread.Dark.build; dread.Dark.build=named
c=dread.cine; dread.cine=lambda p,*a: c(p.replace('/tmp/m/d_','/tmp/g/g_'),*a); dread.scene(who,view_,k)
