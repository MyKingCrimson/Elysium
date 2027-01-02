"""python3 rig_more.py viper|cobbleshark|seal|saltdrake|thresher : more joints for an animal that has its skeleton already: fins that ripple along their rays, gills and a throat that breathe. Same corners, same skin, same joints as before with the new ones behind them, so nothing that is known of the old ones changes.
Reads /tmp/ga/NAME.npz and NAME_rig.npz (kept as NAME_rig.v1.npz), writes NAME_rig.npz."""
import sys,os,shutil,numpy as np; V=lambda *a:np.array(a,float); unit=lambda v:v/np.linalg.norm(v); soft=lambda x:(lambda t:t*t*(3-2*t))(np.clip(x,0,1))
def viper(P,part,add,blend):
    p=P.reshape(-1,3); pc=np.repeat(part,3); main=pc==0; B=p[main]; X=np.linspace(-31,-9,45); top=np.array([B[abs(B[:,0]-x)<.8][:,2].max() for x in X]); low=np.array([B[abs(B[:,0]-x)<.8][:,2].min() for x in X]); mid=np.array([B[abs(B[:,0]-x)<.8][:,1].mean() for x in X])
    at=lambda x,t:V(x,np.interp(x,X,mid),np.interp(x,X,t))
    for name,k,t,xs,s in (('crest',40,top,(-15.2,-18.6,-22,-25.4,-29),1),('keel',41,low,(-12,-16.2,-20.4,-24.6,-29),-1)):        # the long fins: five joints along the root, each carries the rays above it
        ids=[add(name,i,f'back{int(np.clip(round((-x-2.6)/2.9),0,9))}',at(x,t)) for i,x in enumerate(xs)]; m=np.where(pc==k)[0]; q=p[m]; out=soft((s*(q[:,2]-np.interp(q[:,0],X,t))+.1)/1.3); u=np.interp(-q[:,0],[-x for x in xs],range(5)); a=np.clip(np.floor(u).astype(int),0,3); f=soft(u-a)
        blend(m,np.array(ids)[a],out*(1-f)); blend(m,np.array(ids)[a+1],out*f,out*(1-f))
    i=add('sail',0,'fore0',V(.2,-.4,1.6)); m=np.where(pc==39)[0]; blend(m,np.full(len(m),i),soft((p[m][:,2]-1.5)/1.6))
    for side,k,h in (('L',43,44),('R',45,46)):
        s=1 if side=='L' else -1; m=np.where(pc==k)[0]; q=p[m]; o=abs(q[:,1]); out=soft((o-1.5)/1.5); rear=soft((2.4-q[:,0]-.35*(o-1))/1.6); i=add('ray'+side,0,'fin'+side+'0',V(2.1,s*1.9,-.9)); j=add('edge'+side,0,'fin'+side+'0',V(1.6,s*1.3,-.5)); blend(m,np.full(len(m),i),out*(1-rear)); blend(m,np.full(len(m),j),soft((o-1.1)/1.2)*rear,out*(1-rear))
        m=np.where(pc==h)[0]; i=add('hip'+side,0,'back1',V(-4.1,s*.5,-1.6)); blend(m,np.full(len(m),i),soft((-1.5-p[m][:,2])/1.))
        m=np.where(main)[0]; q=p[m]; i=add('gill'+side,0,'fore1',V(4.5,s*.85,.1)); w=soft(1.25-np.sqrt(((q[:,0]-2.7)/1.9)**2+((q[:,1]-s*1.15)/.8)**2+((q[:,2]-.1)/1.15)**2))*(q[:,0]<4.5); blend(m,np.full(len(m),i),.85*w)
    m=np.where(main)[0]; q=p[m]; i=add('throat',0,'fore1',V(5.4,0,-.2)); w=soft(1.3-np.sqrt(((q[:,0]-3.)/2.4)**2+(q[:,1]/.95)**2+((q[:,2]+1.)/.8)**2))*(q[:,0]<5.4); blend(m,np.full(len(m),i),.8*w)
    for n,s in (('fanU',1),('fanD',-1)): m=np.where(pc==42)[0]; i=add(n,0,'back9',V(-30.4,-2.1,.75)); blend(m,np.full(len(m),i),soft((s*(p[m][:,2]-.75)-.1)/1.2)*soft((-30.2-p[m][:,0])/1.6))
def puff(p,m,blend,i,c,r,top,sel): q=p[m]; w=soft(1.25-np.sqrt((((q-V(*c))/V(*r))**2).sum(1)))*sel(q); blend(m,np.full(len(m),i),top*w)    # a patch of hide that swells: the joint lies before it, so a turn lifts its rear
def edge(p,pc,k,add,blend,side,at,cut,start):                                      # a side fin: its rear half trails on a joint of its own
    s=1 if side=='L' else -1; m=np.where(pc==k)[0]; q=p[m]; o=abs(q[:,1]); i=add('edge'+side,0,'fin'+side+'0',V(at[0],s*at[1],at[2])); blend(m,np.full(len(m),i),.9*soft((cut[0]-q[:,0]-cut[1]*(o-start))/cut[2])*soft((o-start)/1.2))
def cobbleshark(P,part,add,blend):
    p=P.reshape(-1,3); pc=np.repeat(part,3); main=np.where(pc==0)[0]
    m=np.where((pc>=51)&(pc<=140))[0]; q=p[m]; o=np.where(q[:,0]>4.3,np.sqrt(((q[:,0]-4.3)/3.15)**2+(q[:,1]/3.65)**2),abs(q[:,1])/3.65); a=np.arctan2(q[:,1]/3.65,np.maximum(q[:,0]-4.3,-.9)/3.15); K=np.radians([-95,-48,0,48,95])   # the fringe: five joints round the muzzle, each carries the tassels before it
    ids=[add('fringe',i,'fore2' if i in(1,2,3) else 'fore1',V(4.3+3.0*np.cos(k),3.5*np.sin(k),.5)) for i,k in enumerate(K)]; u=np.clip(np.interp(a,K,range(5)),0,4); b=np.clip(np.floor(u).astype(int),0,3); f=soft(u-b); w=soft((o-.98)/.2)
    blend(m,np.array(ids)[b],w*(1-f)); blend(m,np.array(ids)[b+1],w*f,w*(1-f))
    for side,k,h in (('L',141,142),('R',143,144)):
        s=1 if side=='L' else -1; edge(p,pc,k,add,blend,side,(.9,2.9,.5),(.6,.25,1.5),2.3); m=np.where(pc==h)[0]; i=add('hip'+side,0,'back1',V(-4.9,s*1.7-.4,.5)); blend(m,np.full(len(m),i),soft((-4.9-p[m][:,0])/1.1))
        i=add('gill'+side,0,'fore0',V(3.1,s*2.2,1.)); puff(p,main,blend,i,(1.5,s*2.5,1.2),(1.5,.9,.9),.85,lambda q:(q[:,0]<3.1))
    for n,k,par,x,y,z in (('sail',145,'back2',-5.9,-.4,1.7),('sail',146,'back3',-9.6,.2,1.6)): m=np.where(pc==k)[0]; i=add(n,int(k==146),par,V(x,y,z)); blend(m,np.full(len(m),i),soft((p[m][:,2]-z)/1.))
    for n,k,z in (('fanU',147,1.6),('fanD',148,.9)): m=np.where(pc==k)[0]; i=add(n,0,'back5',V(-15.8,2.1,z)); blend(m,np.full(len(m),i),soft((-15.6-p[m][:,0])/2.2)*.95)
def seal(P,part,add,blend):
    p=P.reshape(-1,3); pc=np.repeat(part,3); main=np.where(pc==0)[0]
    for side,k,h,w0 in (('L',73,74,33),('R',75,76,67)):
        s=1 if side=='L' else -1; edge(p,pc,k,add,blend,side,(-.3,2.5,-1.7),(-.6,.35,1.4),2.3)
        m=np.where(pc==h)[0]; q=p[m]; c=q.mean(0); z=(q[:,2]-.5)/1.6; t=soft((-14.2-q[:,0])/1.4)                                       # hind flippers: the flipper, and its upper and lower toes
        i=add('hind'+side,0,'back4',V(-14.0,.9+s*.35,.5)); blend(m,np.full(len(m),i),t); w=soft((-15.3-q[:,0])/1.5)
        j=add('webA'+side,0,'hind'+side+'0',V(-15.2,c[1],.9)); g=add('webB'+side,0,'hind'+side+'0',V(-15.2,c[1],.1)); up=soft((z+.15)/.9)*w*t; lo=soft((-z+.15)/.9)*w*t; W=blend.w; W[m,i]-=up+lo; W[m,j]+=up; W[m,g]+=lo
        m=np.where((pc>=w0)&(pc<w0+6))[0]; i=add('whisk'+side,0,'fore3',V(10.7,s*.8,.7)); blend(m,np.full(len(m),i),np.ones(len(m)))
        i=add('flank'+side,0,'fore0',V(1.0,s*1.9,.2)); puff(p,main,blend,i,(-1.6,s*2.1,.1),(2.3,.9,1.5),.8,lambda q:(q[:,0]<1.0)*(abs(q[:,1])<2.7))
        i=add('nose'+side,0,'fore3',V(10.2,s*.35,1.2)); puff(p,main,blend,i,(11.0,s*.45,1.2),(.6,.4,.5),.8,lambda q:q[:,0]>10.2)
    i=add('throat',0,'fore2',V(7.4,0,.1)); puff(p,main,blend,i,(5.3,0,-.3),(1.9,1.1,.7),.8,lambda q:q[:,0]<7.4)
def saltdrake(P,part,add,blend):
    p=P.reshape(-1,3); pc=np.repeat(part,3); main=np.where(pc==0)[0]
    for side,A,L in (('L',132,142),('R',152,162)):
        s=1 if side=='L' else -1
        for limb,k0,wr in (('toe',A,V(0,s*4.6,-2.5)),('claw',L,V(-7.1,s*4.1,-2.1))):                                                # five toes, three joints a foot: the inner two, the middle one, the outer two
            for n,(a,b) in zip('abc',((0,4),(4,6),(6,10))):
                m=np.where((pc>=k0+a)&(pc<k0+b))[0]; q=p[m]; far=np.linalg.norm(q-wr,axis=1); root=q[far<far.min()+.5].mean(0); d=unit(q[far>far.max()-.6].mean(0)-root); i=add(limb+n+side,0,('arm' if limb=='toe' else 'leg')+side+'2',root+d*.45); blend(m,np.full(len(m),i),soft(((q-root)@d-.2)/.9))
        i=add('flank'+side,0,'back0',V(-.3,s*1.5,.1)); puff(p,np.where((pc==0)|((pc>=96)&(pc<=131)))[0],blend,i,(-2.2,s*1.9,.3),(1.7,1.,1.5),.8,lambda q:(q[:,0]<-.3)*(abs(q[:,1])<3.))
    i=add('throat',0,'fore2',V(6.6,0,-.1)); puff(p,main,blend,i,(4.7,0,-.7),(1.7,1.3,.8),.85,lambda q:(q[:,0]<6.6)*(q[:,2]<.4))
def thresher(P,part,add,blend):
    p=P.reshape(-1,3); pc=np.repeat(part,3); main=np.where(pc==0)[0]
    for side,k,h in (('L',38,39),('R',40,41)):
        s=1 if side=='L' else -1; edge(p,pc,k,add,blend,side,(.9,2.7,-1.6),(1.0,.45,1.6),2.0); m=np.where(pc==h)[0]; i=add('hip'+side,0,'back1',V(-4.4,s*.9,-.9)); blend(m,np.full(len(m),i),soft((abs(p[m][:,1])-.9)/.9))
        i=add('gill'+side,0,'fore1',V(4.9,s*1.5,.1)); puff(p,main,blend,i,(3.3,s*2.,.1),(1.5,.9,1.3),.85,lambda q:q[:,0]<4.9)
    for n,k,par,x,y,z in (('sail',36,'back0',.9,0,2.3),('sail',37,'back2',-6.4,.3,1.4)): m=np.where(pc==k)[0]; i=add(n,int(k==37),par,V(x,y,z)); blend(m,np.full(len(m),i),soft((p[m][:,2]-z-.1)/(2.6 if k==36 else .6)))
    m=np.where(pc==35)[0]; i=add('fanD',0,'back3',V(-10.9,1.1,.1)); blend(m,np.full(len(m),i),soft((.1-p[m][:,2])/1.3))
    m=np.where((pc==33)|(pc==34))[0]; J=blend.J; B=[blend.names.index(f'back{i}') for i in range(3,10)]; C=np.array([J[i] for i in B]); q=p[m]; u=np.interp(-q[:,0],-C[:,0],range(7)); c=np.array([np.interp(u,range(7),C[:,i]) for i in range(3)]).T; d=q-c; o=np.linalg.norm(d,axis=1); print('scythe: off its bones',o.max().round(2)); w=soft((o-.25)/.7); below=d[:,2]<0                        # the scythe of the tail: its edge trails on four joints
    ids=[add('trail',i,f'back{k}',J[blend.names.index(f'back{k}')]+V(0,0,-.2)) for i,k in enumerate((4,5,7,8))]; v=np.interp(-q[:,0],[-J[i][0] for i in ids],range(4)); a=np.clip(np.floor(v).astype(int),0,2); f=soft(v-a); w=w*below; blend(m,np.array(ids)[a],w*(1-f)); blend(m,np.array(ids)[a+1],w*f,w*(1-f))
def more(name):
    f=f'/tmp/ga/{name}_rig.npz'; old=f'/tmp/ga/{name}_rig.v1.npz'
    if not os.path.exists(old): shutil.copy(f,old)
    d=np.load(f'/tmp/ga/{name}.npz'); z=dict(np.load(old)); names=[str(n) for n in z['names']]; par=list(z['parent']); J=list(z['joint']); ch,st,ct=[str(c) for c in z['chain']],list(z['start']),list(z['count']); n0=len(z['bone']); W={}                       # corner -> its bones
    w=np.zeros((n0,len(names)+40)); np.add.at(w,(np.repeat(np.arange(n0),4),z['bone'].ravel()),z['weight'].ravel())
    def add(chain,i,parent,joint):
        names.append(f'{chain}{i}'); par.append(names.index(parent)); J.append(joint)
        ch.append(f'{chain}{i}' if chain in('crest','keel','fringe','sail','trail') and name!='viper' or chain in('crest','keel') else chain); st.append(len(names)-1); ct.append(1); return len(names)-1
    def blend(m,bone,share,taken=0):                                                  # share of the whole that goes to the new joint; taken = what an earlier call has had
        keep=np.clip((1-taken-share)/np.maximum(1-taken,1e-6),0,1); old_=w[m][:,:len(z['names'])].copy(); w[np.ix_(m,range(len(z['names'])))]=old_*keep[:,None]; np.add.at(w,(m,bone),share)
    blend.w=w; blend.J=J; blend.names=names
    globals()[name](d['P'].astype(float),d['part'],add,blend); w=w[:,:len(names)]; top=np.argsort(-w,1)[:,:4]; v=np.take_along_axis(w,top,1); v[v<.02]=0; v/=v.sum(1,keepdims=True)
    np.savez(f,names=np.array(names),parent=np.array(par),joint=np.array(J),bone=top,weight=v,chain=np.array(ch),start=np.array(st),count=np.array(ct)); print(name,'joints',len(z['names']),'->',len(names),'corners on the new ones',int((w[:,len(z['names']):].sum(1)>.05).sum()))
if __name__=='__main__': more(sys.argv[1])
