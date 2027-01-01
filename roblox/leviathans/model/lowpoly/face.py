"""python3 face.py [WHO ...]   gives the finished models the joints their feelings need, out of out0/ (as WHO_g.py left them) into out/.
A joint takes the skin near it with a soft edge; four bones a point stay the limit. Lotan: brows, snout, throat, gills, a hand on each big arm. Kishar: the ends of her eye stalks. Nuru: lids, hood. Labbu: a throat of eight folds. Shaqum: lips."""
import sys,json,math,numpy as np; ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((np.asarray(x,float)-a)/(b-a),0,1))
def ball(c,r): c,r=np.array(c,float),np.array(r,float); return lambda P:ss(1.,.35,np.linalg.norm((P-c)/r,axis=1))
def plan(who,H,Z):
    o=[]; add=lambda n,p,h,pieces,f,of=None:o.append((n,p,np.array(h,float),pieces,f,of))                      # name, parent, joint, pieces, share of a point, only skin that hung on these
    if who=='lotan':
        h=H['Head']; X=lambda x,y,z:h+52.5*np.array([x+2.4,y,z]); J=H['Jaw']; a=math.radians(30); D=lambda x,y,z:J+52.5*np.array([x*math.cos(a)+z*math.sin(a),y,-x*math.sin(a)+z*math.cos(a)])
        for s,n in ((1,'L'),(-1,'R')): add('Brow'+n,'Head',X(1.4,s*.9,1.1),['Head'],ball(X(2.7,s*.95,1.35),(105,48,42)),{'Head'}); add('Gill'+n,'Head',X(-3.0,s*1.9,-.4),['Head'],ball(X(-4.1,s*2.5,-.45),(95,48,75)))
        add('Snout','Head',X(3.4,0,.3),['Head'],lambda P:ss(X(3.3,0,0)[0],X(4.8,0,0)[0],P[:,0]),{'Head'}); add('Throat','Jaw',D(-.6,0,-.9),['Jaw'],lambda P:ball(D(1.3,0,-1.5),(165,95,75))(P),{'Jaw'})
        for i in range(8):
            for q in 'RL':
                n=f'A{i:02d}{q}'; e=H[n+'2']; L=np.linalg.norm(e-H[n+'1'])/.412; pts=[]
                for z in Z.values():
                    if n+'2' in z['bones']: k=list(z['bones']).index(n+'2'); m=((z['j']==k)*z['w']).sum(1)>.95; pts.append(z['P'][m])
                pts=np.concatenate(pts); d=np.linalg.norm(pts-e,axis=1); far=pts[(d>.33*L)&(d<.42*L)]; w=far.mean(0) if len(far) else pts[d.argmax()]
                add(n+'3',n+'2',w,None,lambda P,e=e,L=L:ss(.33*L,.40*L,np.linalg.norm(P-e,axis=1)),{n+'2'})
    if who=='kishar':
        for n in 'LR': h=H['Stalk'+n]; add('Stalk'+n+'2','Stalk'+n,h+np.array([95,45 if n=='L' else -45,25]),['Head'],lambda P,h=h:ss(h[0]+65,h[0]+115,P[:,0]),{'Stalk'+n})
    if who=='nuru':
        for n in 'LR':
            e=H['Eye'+n]+dict(L=(27.3,10.2,-3.9),R=(7.8,-27.7,-3.9))[n]; v=(e-H['Head'])*(1,1,0); v/=np.linalg.norm(v)       # the eyeball's middle and the way it looks; the lid = skin round it, above its middle
            add('Lid'+n,'Head',e,['Head'],lambda P,e=e,v=v:ss(92,64,np.linalg.norm(P-e,axis=1))*ss(-4,8,P[:,2]-e[2])*ss(-15,15,(P-e)@v)*ss(74,38,np.abs((P-e)@np.cross((0,0,1),v))),{'Head'})
        add('Hood','Head',H['Head']+(60,-40,110),['Head'],lambda P:ss(290,390,P[:,2]),{'Head'})
    if who=='labbu':
        for i in range(8):
            a=2*math.pi*i/8; add(f'Fold{i+1}','Mouth',(372*math.cos(a),372*math.sin(a),70),['Gullet'],lambda P,a=a:np.clip(1-np.abs((np.arctan2(P[:,1],P[:,0])-a+math.pi)%(2*math.pi)-math.pi)/(math.pi/4),0,1)*ss(60,-110,P[:,2])*.97,{'Mouth'})
    if who=='shaqum': add('LipU','Head',(70,0,60),['Head'],lambda P:ss(70,150,P[:,0])*ss(-5,25,P[:,2]),{'Head'}); add('LipD','Head',(70,0,-60),['Head'],lambda P:ss(70,150,P[:,0])*ss(5,-25,P[:,2]),{'Head'})
    return o
for who in sys.argv[1:] or ['lotan','kishar','nuru','labbu','shaqum']:
    J=json.load(open(f'out0/{who}/bones.json')); Z={}
    for p in J['pieces']: z=np.load(f'out0/{who}/{p}.npz'); Z[p]={k:z[k] for k in z.files}; Z[p]['bones']=[str(b) for b in z['bones']]
    H={b['n']:np.array(b['h'],float) for b in J['bones']}; done=[]
    P0={p:plan(who,H,Z)} if False else plan(who,H,Z); W={p:np.zeros((len(z['P']),len(z['bones'])+len(P0))) for p,z in Z.items()}
    for p,z in Z.items(): np.add.at(W[p],(np.arange(len(z['P']))[:,None],z['j']),z['w'])
    for k,(n,par,h,pieces,f,of) in enumerate(P0):
        got=0
        for p,z in Z.items():
            if pieces and p not in pieces: continue
            nb=len(z['bones']); cols=[i for i,b in enumerate(z['bones']) if of is None or b in of]
            if not cols: continue
            g=f(z['P']); g[g<.03]=0; t=W[p][:,cols]*g[:,None]; W[p][:,cols]-=t; W[p][:,nb+k]+=t.sum(1); got+=int((t.sum(1)>.1).sum())
        J['bones'].append(dict(n=n,p=par,h=np.round(h,2).tolist())); done.append((n,got)); assert got>3,(n,got)
    for p,z in Z.items():
        w=W[p]; w=np.pad(w,((0,0),(0,max(0,4-w.shape[1])))); k=np.argsort(-w,1)[:,:4]; v=np.take_along_axis(w,k,1); v/=v.sum(1,keepdims=True); all_=z['bones']+[a[0] for a in P0]; use=sorted(set(k[v>0])); m={u:i for i,u in enumerate(use)}; z['j']=np.vectorize(lambda q:m.get(q,0))(k); z['w']=np.where(v>0,v,0); z['bones']=np.array([all_[u] for u in use]); np.savez(f'out/{who}/{p}.npz',**z)
    json.dump(J,open(f'out/{who}/bones.json','w')); print(who,len(J['bones']),'bones; new',done,flush=True)
if len(sys.argv)<2 or 'labbu' in sys.argv:                                        # the bottom of Labbu's throat goes into the dark
    from PIL import Image,ImageDraw; z=np.load('out0/labbu/Gullet.npz'); P,F,U=z['P'],z['F'],z['UV']; low=ss(-300,-430,P[F].mean(1)[:,2]); k=Image.new('L',(1024,1024),0); d=ImageDraw.Draw(k)
    for f in np.flatnonzero(low>0): d.polygon([tuple(a) for a in U[F[f]]*1024],fill=int(255*low[f]))
    m=1-.88*np.asarray(k,float)[...,None]/255; L=np.load('out0/labbu/Gullet_lin.npy'); L[...,:3]*=m; np.save('out/labbu/Gullet_lin.npy',L); im=np.asarray(Image.open('out0/labbu/Gullet.png').convert('RGB'),float); Image.fromarray((im*m**.45).astype('u1')).save('out/labbu/Gullet.png')
