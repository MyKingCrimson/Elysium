"""python3 rig_more.py viper : more joints for an animal that has its skeleton already: fins that ripple along their rays, gills and a throat that breathe. Same corners, same skin, same joints as before with the new ones behind them, so nothing that is known of the old ones changes.
Reads /tmp/ga/NAME.npz and NAME_rig.npz (kept as NAME_rig.v1.npz), writes NAME_rig.npz."""
import sys,os,shutil,numpy as np; V=lambda *a:np.array(a,float); soft=lambda x:(lambda t:t*t*(3-2*t))(np.clip(x,0,1))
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
def more(name):
    f=f'/tmp/ga/{name}_rig.npz'; old=f'/tmp/ga/{name}_rig.v1.npz'
    if not os.path.exists(old): shutil.copy(f,old)
    d=np.load(f'/tmp/ga/{name}.npz'); z=dict(np.load(old)); names=[str(n) for n in z['names']]; par=list(z['parent']); J=list(z['joint']); ch,st,ct=[str(c) for c in z['chain']],list(z['start']),list(z['count']); n0=len(z['bone']); W={}                       # corner -> its bones
    w=np.zeros((n0,len(names)+40)); np.add.at(w,(np.repeat(np.arange(n0),4),z['bone'].ravel()),z['weight'].ravel())
    def add(chain,i,parent,joint):
        names.append(f'{chain}{i}'); par.append(names.index(parent)); J.append(joint)
        ch.append(f'{chain}{i}' if chain in('crest','keel') else chain); st.append(len(names)-1); ct.append(1); return len(names)-1
    def blend(m,bone,share,taken=0):                                                  # share of the whole that goes to the new joint; taken = what an earlier call has had
        keep=np.clip((1-taken-share)/np.maximum(1-taken,1e-6),0,1); old_=w[m][:,:len(z['names'])].copy(); w[np.ix_(m,range(len(z['names'])))]=old_*keep[:,None]; np.add.at(w,(m,bone),share)
    globals()[name](d['P'].astype(float),d['part'],add,blend); w=w[:,:len(names)]; top=np.argsort(-w,1)[:,:4]; v=np.take_along_axis(w,top,1); v[v<.02]=0; v/=v.sum(1,keepdims=True)
    np.savez(f,names=np.array(names),parent=np.array(par),joint=np.array(J),bone=top,weight=v,chain=np.array(ch),start=np.array(st),count=np.array(ct)); print(name,'joints',len(z['names']),'->',len(names),'corners on the new ones',int((w[:,len(z['names']):].sum(1)>.05).sum()))
if __name__=='__main__': more(sys.argv[1])
