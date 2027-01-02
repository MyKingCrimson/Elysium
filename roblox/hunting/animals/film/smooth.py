"""python3 smooth.py LUAU BASE [Kind ...] : is a movement smooth? The measures of roblox/tools/animlab/smooth_check.luau (PR 85), for the animals to hunt.
build: frames from 10% to 80% of the top speed (under 4 it jumps); jolt: largest change in one frame as a share of the top speed (over .45 it jolts);
spread: frames between the first and the last part to set off (under 3 all at once); settle: frames between the first and the last part at rest (under 4 it stops dead);
frozen: the longest run of frames in which nothing moves (over 12 a statue); slip: how far a standing foot slides, in % of its step (under 5)."""
import sys,json,subprocess,tempfile,pathlib,numpy as np
H=pathlib.Path(__file__).resolve().parents[2];A=H/'animals';luau,C=sys.argv[1],pathlib.Path(sys.argv[2]);kinds=sys.argv[3:] or ['Deer','Boar','Wolf']
RUN=dict(Deer=24,Boar=17,Wolf=20,Hare=24,Grouse=26,Bear=20);WALK=dict(Deer=5,Boar=4,Wolf=5,Hare=5,Grouse=3,Bear=4.5);HIT=dict(Boar=(.55,1.15),Wolf=(.45,.95),Bear=(.8,1.6))
def run(k,scene,seed=3,world=False):
    s=(C/'tools/animlab/shim.luau').read_text()
    for n,p in {'MotionMath':C/'src/shared/MotionMath.lua','BoneRig':C/'src/shared/BoneRig.lua','BeastMotion':H/'shared/BeastMotion.lua','BirdMotion':H/'shared/BirdMotion.lua',k+'Rig':A/f'{k}Rig.lua'}.items(): s+=f'\nMODS["{n}"]=function(script)\n{p.read_text()}\nend\n'
    s+='\nif not game then game={GetService=function() return {WaitForChild=function(_,n) return {__mod=n} end} end} end\n'+f'KIND="{k}" SEED={seed}\nfunction SCENE(t) {scene} end\n'+(A/'film/drive.luau').read_text()
    with tempfile.NamedTemporaryFile('w',suffix='.luau') as f:
        f.write(s);f.flush();o=subprocess.run([luau,f.name],capture_output=True,text=True)
    if o.returncode: sys.exit((o.stderr or o.stdout)[:1500])
    L=o.stdout.splitlines();d=json.loads(L[-1]);fr=np.array(d['frames']);R=fr[:,:3];M=fr[:,3:].reshape(len(fr),-1,3,4);c,n=np.cos(R[:,2]*(not world)),np.sin(R[:,2]*(not world))
    if world=='ground': R=R*0; c,n=np.cos(R[:,2]),np.sin(R[:,2])
    P=M[...,3].copy();P[...,0]-=R[:,None,0];P[...,2]-=R[:,None,1];x,z=P[...,0].copy(),P[...,2].copy();P[...,0]=c[:,None]*x-n[:,None]*z;P[...,2]=n[:,None]*x+c[:,None]*z
    Y=np.zeros((len(fr),3,3));Y[:,0,0]=c;Y[:,2,2]=c;Y[:,0,2]=-n;Y[:,2,0]=n;Y[:,1,1]=1
    slip=next(l for l in L if l.startswith('# slip')).split(':',1)[1].split();slip=max([float(q.split('@')[0]) for q in slip if '@' in q] or [0])
    return d['names'],P,np.einsum('fij,fbjk->fbik',Y,M[...,:3]),slip
bad=0;import os;SHOW=os.environ.get('SHOW')
def row(k,name,text,fails):
    global bad;bad+=len(fails);print(f'{k:5} {name:26} {text}  '+('FAILS: '+', '.join(fails) if fails else 'ok'))
def change(k,name,scene,a,b,settle=False,base=None,world=False):
    N,P,Q,_=run(k,scene,world=world);at=lambda t:int(round(t*60))
    parts=[N.index(q) for q in N if q in('Head','Neck2','Chest','Spine','Hips')];v=np.linalg.norm(np.diff(P[:,parts],axis=0),axis=2)*60
    w=v[at(a):at(b)]
    if base is not None: w=np.abs(w-v[at(base[0]):at(base[1])].mean(0))
    before=v[at(a)-1] if base is None else np.abs(v[at(a)-1]-v[at(base[0]):at(base[1])].mean(0))
    i=w.max(0).argmax();s=w[:,i];top=s.max();f10=(s>.1*top).argmax();f80=(s>.8*top).argmax();jolt=max(np.abs(np.diff(s)).max(),abs(s[0]-before[i]))/top
    turn=[N.index(q) for q in N if q in('Head','Neck2','Nape','Neck','Chest','Spine','Loin','Hips','Tail','ThighL','ThighR','ArmL','ArmR')]
    d=np.einsum('fbji,fbjk->fbik',Q[at(a)-1:at(b)-1,turn],Q[at(a):at(b),turn]);g=np.degrees(np.arccos(np.clip((np.trace(d,axis1=2,axis2=3)-1)/2,-1,1)))*60
    pk=g.max(0);on=[j for j in range(len(turn)) if pk[j]>.25*pk.max() and pk[j]>20];first=[(g[:,j]>.3*pk[j]).argmax() for j in on] or [0];rest=[np.nonzero(g[:,j]>max(.08*pk[j],6))[0][-1] for j in on] or [0]
    build,spread,sett=f80-f10+1,max(first)-min(first),max(rest)-min(rest);F=[]
    if build<4:F.append('jumps')
    if jolt>.45:F.append('jolt')
    if spread<3 and base is None: F.append('all at once') # one that already moves has no first part
    if settle and sett<4 and max(rest)<len(g)-8: # small life goes on to the end of the window: then it did not stop dead
        F.append('stops dead')
    if SHOW: print('   ',parts and N[parts[i]],s.round(1).tolist())
    row(k,name,f'build {build:3} jolt {jolt:.2f} spread {spread:3} settle {sett:3} top {N[parts[i]]} {top:.1f}',F)
def hold(k,name,scene,a,b):
    N,P,_,_=run(k,scene);m=np.linalg.norm(np.diff(P[int(a*60):int(b*60)],axis=0),axis=2).max(1)*60;w=r=0
    for q in m: r=r+1 if q<.02 else 0;w=max(w,r)
    row(k,name,f'frozen {w} of {len(m)} frames, liveliest {m.max():.2f}',['a statue'] if w>12 else [])
def slide(k,name,scene):
    s=run(k,scene)[3];row(k,name,f'slip {s:.1f}%',['slides'] if s>5 else [])
def travel(k,name,scene,a,b): # can it be seen: how far hips, chest and head move against each other, in studs, and how far the back turns in itself
    N,P,Q,_=run(k,scene);f=slice(int(a*60),int(b*60));h,c,d=(P[f,N.index(n)] for n in('Hips','Chest','Head'));go=lambda x:float(np.linalg.norm(np.ptp(x,axis=0)))
    g=np.einsum('fji,fjk->fik',Q[f,N.index('Hips')],Q[f,N.index('Chest')]);e=np.degrees([np.ptp(np.arctan2(g[:,2,1],g[:,2,2])),np.ptp(np.arctan2(g[:,0,2],g[:,2,2])),np.ptp(np.arctan2(g[:,1,0],g[:,1,1]))]);row(k,name,f'chest against hips {go(c-h):.2f} studs, head against chest {go(d-c):.2f}, back turns {max(e):.0f} degrees',['too small to see'] if max(go(c-h),go(d-c))<.12 else [])
def joints(k): # every elbow bends back and every knee ahead, as the skin was made: standing, feeding, in each gait, turning, and in its blow
    r,w=RUN[k],WALK[k];scenes={'standing':'speed=0','feeding':'speed=0,mood="feed"',**{f'at {v:.0f}':f'speed={v:.1f}' for v in(w,r*.45,r*.7,r)},'turning':f'speed={r*.6:.1f},turn=1.6'}
    if k in HIT: scenes['striking']=f'speed=0,angry=true,blow=t>1.5 and t-1.5<{HIT[k][1]}+.3 and t-1.5 or nil,hit={HIT[k][0]},over={HIT[k][1]},look=Vector3.new(0,3,-8)'
    for name,scene in scenes.items():
        N,P,Q,_=run(k,f'if t>4 then return nil end return {{{scene}}}');least=9
        for top,held in(('ArmL','Chest'),('ArmR','Chest'),('ThighL','Hips'),('ThighR','Hips')): 
            x=np.einsum('fj,fj->f',Q[30:,N.index(held),:,0],Q[30:,N.index(top),:,0]);hand=('Cannon' if held=='Chest' else 'Hock')+top[-1]
            least=min(least,x[P[30:,N.index(hand),1]<P[30:,N.index(top),1]-.2].min()) # a paw lifted over its shoulder may turn as it likes
        row(k,f'knees, elbows {name}',f'{least:.2f} in line with the body (1 as made, under 0 the wrong way)',['bends the wrong way'] if least<.3 else [])
for k in kinds:
    if k!='Grouse': joints(k)
    r,w=RUN[k],WALK[k]
    change(k,'sets off walking',f'if t>3 then return nil end return {{speed=if t<1 then 0 else {w}}}',1,2.2,world='ground')
    change(k,'sets off running',f'if t>3 then return nil end return {{speed=if t<1 then 0 else {r}}}',1,1.6,world='ground')
    change(k,'stops from a walk',f'if t>5 then return nil end return {{speed=if t<2.5 then {w} else 0}}',2.5,4,True,(1.5,2.5))
    change(k,'stops from a run',f'if t>5 then return nil end return {{speed=if t<2.5 then {r} else 0}}',2.5,4,True,(1.5,2.5))
    change(k,'turns about',f'if t>4 then return nil end return {{speed=0,turn=if t>1 and t<1.8 then 3.5 else 0}}',1,3.4,True,world=True)
    change(k,'head up, alarmed','if t>6 then return nil end return {speed=0,mood=if t<3 then "feed" elseif t<3.6 then "rise" else "listen",look=Vector3.new(8,4,-14)}',3,4.5,True)
    change(k,'is hit','if t>3 then return nil end return {speed=0,hurt=t>1 and t-1 or nil}',1,2)
    change(k,'falls, standing','if t>5 then return nil end return {speed=0,dead=t>1 and t-1 or nil}',1,3.5,True)
    change(k,'falls, running',f'if t>5 then return nil end return {{speed=if t<2 then {r} else 0,dead=t>2 and t-2 or nil}}',2,4.5,True,(1,2))
    if k in HIT:
        h,o=HIT[k]
        change(k,'strikes',f'if t>4 then return nil end return {{speed=0,angry=true,blow=t>1.5 and t-1.5<{o}+.3 and t-1.5 or nil,hit={h},over={o},look=Vector3.new(0,3,-8)}}',1.5,3.4,True)
        change(k,'warns','if t>3 then return nil end return {speed=0,graze=false,angry=t>1,warn=t>1,look=Vector3.new(0,3,-8)}',1,2) # graze=false: it stands, and is not in the middle of shaking itself
        hold(k,'angry, standing','if t>6 then return nil end return {speed=0,angry=true,look=Vector3.new(0,3,-8)}',2,6)
    hold(k,'listening','if t>7 then return nil end return {speed=0,mood="listen",look=Vector3.new(8,4,-14)}',1.5,7)
    hold(k,'standing','if t>12 then return nil end return {speed=0,graze=false}',1,12)
    hold(k,'grazing','if t>10 then return nil end return {speed=0,mood="feed"}',2,10)
    for name,scene,a,b in [q for q in (('walking',f'return {{speed={w}}}',1.5,4),('running',f'return {{speed={r}}}',1.5,4),('shaking itself','return {speed=0,graze=false,act=t>1 and "shake" or nil,long=1.4}',1.1,2.3)) if k!='Grouse' or q[0]=='walking']: travel(k,name,'if t>4 then return nil end '+scene,a,b)
    for v in ((w,RUN[k]*.45,r) if k!='Grouse' else ()): slide(k,f'at {v:.0f} studs a second',f'if t>4 then return nil end return {{speed={v}}}')
print('FAILS:',bad);sys.exit(bad>0)
