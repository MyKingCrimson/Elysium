"""python3 view_water.py LUAU SCALE PLACE KIND OUT.jpg WHAT [side] [lens] [aim] : view_alive with the water's answer (SeaAnimalWater) and the wet skins of /tmp/ga2. WHAT = swim | strike | fright, with plain (without the water, before and after) or low (lowest quality) behind it; aim = share of the way the camera moves towards the animal"""
import sys,os,json,re; A_=sys.argv[:]; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,os.path.join(H,'../game-animals')); WHAT=A_.pop(6) if len(A_)>6 else 'swim'; PLAIN=WHAT.endswith('plain'); LOW=WHAT.endswith('low'); sys.argv=['strobe']
import strobe as ST,living; from scipy.spatial import cKDTree
src=open(H+'/view_place.py').read().split('for l in A[2:]:')[0]; sys.argv=['v',A_[2]]; exec(compile(src.replace('__file__',repr(H+'/view_place.py')),'view_place','exec'))
luau,l,kind,out=A_[1],A_[3],A_[4],A_[5]; L=living.LONG[kind]; Q=ST.Q; back=kind=='kraken'
S=open(H+'/../DivePlaces.lua').read(); a_=re.search(r'id = "%s",.*?\n\t\tanimals = \{(.*?)\n\t\tfilm'%l,S,re.S)[1]; kinds=re.findall(r'kind = "(\w+)"',a_); sizes=[float(x) for x in re.findall(r'size = ([\d.]+)',a_)]; roads=json.load(open(H+'/roads.json'))[l]; n=kinds.index(kind); size=sizes[n]; L*=size
W=open(H+'/../SeaAnimalWill.lua').read(); shy=float(re.search(r'\t%s = \{.*?shy = (\d+)'%kind,W,re.S)[1]); off=max(float(A_[6]) if len(A_)>6 else .7,(shy+living.LONG[kind]*.35+3)/L if shy else 0)*L
J=json.load(open(f'/tmp/gp/{l}.json')); d=np.load(f'/tmp/gp/{l}.npz'); T=np.concatenate([d[p['name']+'_P'] for p in J['pieces'] if p['kind']!='roof']).reshape(-1,3,3).astype(float); r=np.random.default_rng(1); ar=np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1)/2; k=np.repeat(np.arange(len(T)),np.minimum(300,np.ceil(ar*2)).astype(int)); K_=cKDTree(np.einsum('ij,ijk->ik',r.dirichlet((1,1,1),len(k)),T[k]))
rec=living.record(luau,[dict(kind=kind,road=roads[n],seconds=70,fps=10,seed=3,size=size)])[0]; C0=J['camera']; v0=unit(V(*C0['look'])-V(*C0['cam'])); best=None; floor_=T.reshape(-1,3)
def ground_shown(cam,m,zf):
    # the picture's lower edge must fall on ground, never past the end of the place
    vw=unit(m-cam); rt=unit(np.cross(vw,V(0,0,1))); up=np.cross(rt,vw)
    for a in (-.5,0,.5):
        d=unit(vw+rt*a-up*.34)
        if d[2]>-.05: continue
        g=cam+d*((zf-cam[2])/d[2])
        if free(g)>7: return False
    return True
free=lambda p:K_.query(p)[0]; clear=lambda a,b:min(free(a+(b-a)*t) for t in np.linspace(0,1,14))
for f in range(60,690,8):
    p=Q@rec['at'][f]; h=Q@rec['rot'][f]@V(-1. if 0 else 1,0,0)
    k=np.hypot(floor_[:,0]-p[0],floor_[:,1]-p[1])<22; zf=float(np.percentile(floor_[k][:,2],15)) if k.any() else 0.
    for side in (1,-1):
        s=unit(V(-h[1],h[0],0))*side
        for ahead in (.35,.7):
            div=p+unit(h*ahead+s+V(0,0,.15))*off
            if free(div)<4: continue
            for el in (-.05,.15,.4):
                for sw in (-.7,-.2,.3,.8):
                    ends=np.array([p-h*L*.5*(1 if not back else 1),p+h*L*.5,div]); m=(ends.min(0)+ends.max(0))/2; dr=unit(s*.75*(-1 if sw<0 else 1)+h*abs(sw)*1.+V(0,0,el)); cam=m+dr*(max(np.linalg.norm(np.cross(ends-m,dr),axis=1))*1.18/.5+5)
                    if free(cam)<4 or cam[2]<2: continue
                    vis=min(clear(cam,p),clear(cam,div),clear(cam,p+h*L*.4),clear(cam,p-h*L*.4))
                    if vis<2: continue
                    if kind!='whale' and not ground_shown(cam,m,zf): continue
                    vw=unit(m-cam); ap=abs(np.dot(unit(div-p),vw)); sc=np.dot(vw,v0)*1.6+min(vis,6)*.1-ap*1.5-abs(np.dot(h,vw))*1.+min(free(m),14)*-.03-(max(0,p[2]-zf-3)*(.45 if kind=='saltdrake' else 0) if kind=='saltdrake' else max(0,p[2]-5)*.15 if kind in ('cobbleshark','caskbreaker','ray') else 0)
                    if best is None or sc>best[0]: best=(sc,f,div,cam,m)
sc,f,div,cam,m=best; print(l,kind,'score',round(sc,2),'at',f/10,'diver',np.round(div,1),'off',round(off,1),flush=True)
import water; AIM=float(A_[8]) if len(A_)>8 else 0.; B_=re.search(r'\t%s = \{ from = ([\d.]+), to = ([\d.]+)'%kind,open(H+'/../SeaAnimalBlows.lua').read()); hit=(float(B_[1])+float(B_[2]))/2+(float(B_[2])-float(B_[1]))*.3+(.13 if kind=='caskbreaker' else 0)
p=Q@rec['at'][f]; h=Q@rec['rot'][f]@V(1,0,0); m=m+(p-m)*AIM; cam=m+(cam-m)*(1-.35*AIM)
P0=None
near_=T.reshape(-1,3); k=(np.hypot(near_[:,0]-p[0],near_[:,1]-p[1])<14)&(near_[:,2]<p[2]-1); ground=float(np.percentile(near_[k][:,2],80)) if k.any() else 0.
TH=dict(re.findall(r'(\w+) = hex\("(#\w+)"\)',re.search(r'\n\tFloor = \{(.*?)\}',open(H+'/../theme_dive.lua.txt').read())[1])); FLOOR={k:TH[v] for k,v in dict(A='orchard',B='orchard',C='reefs',D='cradle',E='orchard',F='storm',G='north',H='south',I='storm',J='orchard',K='storm',L='north',M='reefs',N='south',O='cradle',P='bay',Q='north').items()} # the ground's own colour there, as in the game
n_=f*6+1; start=0.; G=water.run(luau,dict(kind=kind,road=roads[n],n=n_,start=0.,seed=3,size=size,eye=list(Q.T@div),cam=list(Q.T@cam),top=500.,ground=ground,tone='#%02x%02x%02x'%tuple(int(255*q) for q in np.clip(PL.srgb(hx(FLOOR[l]))*.6+PL.srgb(hx(J['water']['cols'][0]))*.4,0,1)),lit=True,act=(f/10-hit) if WHAT.startswith('strike') else None,fright=n_-48 if WHAT.startswith('fright') else None),level=0 if LOW else 3); r_=G['rec']
# the camera stands so that the whole animal is in the picture as it is at this moment, the water round it and, if it is near, the diver
a=Animal(kind); q=np.load(f'/tmp/ga/{kind}.npz'); P,N=ST.place(a,r_['turns'],V(0,0,0),r_['rot']); P=P*size+Q@r_['at']; B=[P[::40]]+([np.array([Q@x['at'] for x in G['soup'] if x['name'] in ('ink','silt','swirl')])] if any(x['name'] in ('ink','silt','swirl') for x in G['soup']) else [])+[div[None]]; B=np.concatenate(B); mid=(P.min(0)+P.max(0))/2; B=B[np.linalg.norm(B-mid,axis=1)<L*.95]; lens=float(A_[7]) if len(A_)>7 else 35; vw=unit(cam-m); rt=unit(np.cross(-vw,V(0,0,1))); up_=np.cross(rt,-vw); x_=(B-mid)@rt; y_=(B-mid)@up_; m=mid+rt*(x_.min()+x_.max())/2+up_*(y_.min()+y_.max())/2; far_=max((x_.max()-x_.min())/2/(18/lens),(y_.max()-y_.min())/2/(11.25/lens))*1.12+L*.1
for _ in range(14):
    cam=m+vw*far_
    if free(cam)>2.5 and cam[2]>1.5 and clear(cam,mid)>1: break
    far_*=.93
# the opening that holds them all from there
f_=unit(m-cam); r__=unit(np.cross(f_,V(0,0,1))); u__=np.cross(r__,f_); z_=np.maximum((B-cam)@f_,2.); ask=max(np.abs((B-cam)@r__/z_).max()/18,np.abs((B-cam)@u__/z_).max()/11.25); lens=float(np.clip(.9/ask,16,45)); print('lens',round(lens,1))
new(); mats=[]; LAMPS[:]=[]; STREAMS[:]=[([V(*p) for p in q[0]],*q[1:]) for q in J['streams']]
for p in J['pieces']: q=p['name']; o=tex(q,'/tmp/gp',d[q+'_P'].reshape(-1,3),d[q+'_N'].reshape(-1,3),d[q+'_UV'].reshape(-1,2),mats); o.visible_shadow=p['kind']!='roof'
a=Animal(kind); q=np.load(f'/tmp/ga/{kind}.npz'); P,N=ST.place(a,r_['turns'],V(0,0,0),r_['rot']); P=P*size+Q@r_['at']; P2,N2=ST.double(q['both'],P,N); uv=q['UV'].reshape(-1,2); b=np.repeat(q['both'],3); SK='/tmp/ga' if PLAIN else '/tmp/ga2'; tex(kind,SK,P2,N2,np.r_[uv,uv[b].reshape(-1,3,2)[:,::-1].reshape(-1,2)],mats)
if not PLAIN:
    nt=mats[-1].node_tree; bs=[x for x in nt.nodes if x.type=='BSDF_PRINCIPLED'][0]; rr=nt.nodes.new('ShaderNodeTexImage'); rr.image=bpy.data.images.load(f'/tmp/ga2/{kind}_rough.png'); rr.image.colorspace_settings.name='Non-Color'; nt.links.new(rr.outputs[0],bs.inputs['Roughness']); bs.inputs['Specular IOR Level'].default_value=.5
if kind=='whale' and not PLAIN:                                                             # the small fish that keep to her (DivePlace.fishAt, `with`)
    hs=lambda a,b:(lambda v:v-math.floor(v))(math.sin(a*127.1+b*311.7)*43758.5453); tt=f/10.; M=Mesh(); go=Q@r_['rot']@V(1,0,0)
    def fish(k,t): a,b,c_=hs(k,1)-.5,hs(k,2)-.5,hs(k,3)-.5; tu=a*12.6+t*(.32+.16*b)+math.sin(t*.43+k)*.5; ou=7.5+7*(c_+.5)+math.sin(t*.9+k*2)*.8; al=(b*2+.25*math.sin(t*.37+k))*15; return Q@(r_['rot']@V(al,math.sin(tu)*ou,math.cos(tu)*ou)+r_['at'])+go*6*(t-tt)
    for k in range(201,249): p0,p1=fish(k,tt),fish(k,tt+.3); leaf(M,p0,unit(p1-p0),V(0,0,1),1.3*(.8+.5*hs(k-200,2)),.65,lambda u,v,p:(np.where((v>0)[:,None],hx('#e8dca0'),hx('#8aa08a')),np.zeros(len(u))),shape=(.1,.9,1,.4,.15,.7),cell=.3)
    M.build('fish')
to=(Q@r_['at'])-div; swim(tuple(div),float(np.degrees(np.arctan2(to[1],to[0])))+35*(1 if np.dot(np.cross(to,cam-div),V(0,0,1))>0 else -1),float(np.degrees(np.arcsin(unit(to)[2])))*.5,J['swim'][0][3] if J['swim'] else None)
LAMPS[:]=[(V(*p),V(*c),rr,qq) for p,c,rr,qq in J['lamps'] if all(np.linalg.norm(V(*p)-V(*s_[0]))>7 for s_ in J['swim'])]; w=J['water']; mats.append(material())
for mm in mats: PL.material=lambda mm=mm:mm; waterize(w['cols'],w['dist'],w['near'],w['mist'])
c=C0
if not PLAIN and c['shafts']:                                                        # the patches of sun where shafts come down (DiveLook.PATCH)
    R3=np.random.default_rng(9); lean=unit(V(16,-9,-90)); deep=float(re.search(r'id = "%s".*?y = (-[\d.]+)'%l,S)[1])
    for i in range(9 if kind=='whale' else 5):
        at=m+V(R3.uniform(-1,1)*L*.75,R3.uniform(-1,1)*L*.75,0) if i else (Q@r_['at']); t=cam[2]+30; at=at-lean*((t-at[2])/90*90.9); s_=bpy.data.lights.new('patch','SPOT'); s_.energy=42000*(11 if kind=='whale' else 1)*max(0,1-(-deep-cam[2])/110)*(.6+.4*R3.random()); s_.spot_size=math.radians(13 if kind=='whale' else 26); s_.spot_blend=.9; s_.color=tuple(hx(c['shafts'][0])); s_.shadow_soft_size=1.5; o=bpy.data.objects.new('patch',s_); o.location=tuple(at); from mathutils import Vector as VV; o.rotation_euler=VV(lean).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(o)
KEY=chr(945+sorted(living.LONG).index(kind)+(20 if PLAIN else 40 if LOW else 0)); picture(KEY,c['cols'],tuple(cam),tuple(m),lens,c['shafts'],c['motes'],('#000000',.4),c['amb'],c['sun'],c['suncol'],tuple(c['rot'])); im=Image.open(f'/tmp/sa/place_{KEY}.jpg')
if not PLAIN:
    from mathutils import Vector as VV; dg=bpy.context.evaluated_depsgraph_get(); sc_=bpy.context.scene
    def hidden(q,r=.9): k=q-cam; z=float(np.linalg.norm(k)); return sc_.ray_cast(dg,VV(cam),VV(k/z),distance=max(.1,z-r))[0]
    cols=np.array([PL.srgb(hx(q)) for q in w['cols']]); cols=cols[np.linspace(0,len(cols)-1,4).round().astype(int)]; a_=water.paint(np.asarray(im.convert('RGB'),float)/255,G,cam,m,lens,cols,w['near'],w['dist'],hidden,light=float(np.clip(cols[1].mean()*1.5,.35,1))); im=Image.fromarray((a_*255).astype('uint8'))
im.save(out,quality=93)
