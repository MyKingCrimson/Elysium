"""Where what wounds is, picture by picture, from the clips: studs from the spot on the ground under him, forward -Z. Writes DrakeReach.lua"""
import numpy as np,json,re,sys
import mkclips as K
n=K.n; IX={m:i for i,m in enumerate(K.NM)}; HD=K.bake.HD; TL=np.array([b['t'] for b in K.bake.B],float); C=K.CC*K.SC
FR=K.FR
def pt(f,b,tail=False): p=(TL if tail else HD)[IX[b]]; m=FR[f,IX[b]]; return p@m[:3,:3]+m[3,:3]
def mouth(f):
    m=FR[f,IX['Head']]; a=pt(f,'Jaw'); tip=pt(f,'Jaw',True); return a+(tip-a)*.8,(tip-a)/np.linalg.norm(tip-a)
def breath(f,far=34.):
    """from the mouth down to the snow and on over it"""
    p,u=mouth(f); u=u.copy(); 
    if u[2]<-.02:
        s=min((p[2]-1.)/-u[2],far); a=p+u*s; g=np.array([u[0],u[1],0.]); g/=np.linalg.norm(g); rest=max(far-s,4.); return [p,a,a+g*rest*.5,a+g*rest]
    return [p,p+u*far*.5,p+u*far]
def lines(m,f):
    if m=='Charge':       # his head and jaws; and whoever is under his chest is trampled, whatever his paws do at that moment
        x=pt(f,'Chest')[0]; return [[pt(f,'Neck5'),pt(f,'Head'),mouth(f)[0],pt(f,'Jaw',True)],[np.array([x+3,8.,2.2]),np.array([x+3,-8.,2.2])],[np.array([x-6,7.,2.2]),np.array([x-6,-7.,2.2])]]
    if m=='Bite':         # his jaws on the way down, as wide as they are, and his neck behind them
        a,u=mouth(f); g=np.array([-u[1],u[0],0.]); g/=max(np.linalg.norm(g),1e-6); t=pt(f,'Jaw',True); h=pt(f,'Jaw'); under=lambda p,k:np.array([p[0],p[1],max(p[2]-k,1.2)]); return [[under(pt(f,'Neck6'),2.),under(h,1.),t]]+[[under(h,1.)+g*k,t+g*k*.6] for k in (2.2,-2.2)]
    if m=='SweepLeft':    # the red tail on the ochre trunk, along its underside too, and the thief that rides on it
        l=[pt(f,b) for b in ('O2','O4','O6','R1','R3','R5','R7','R9')]+[pt(f,'R9',True)]; return [l,[p-np.array([0,0,min(1.9,max(p[2]-1.,0))]) for p in l],[pt(f,b) for b in ('P1','P3','P5')]+[pt(f,'P6',True)]]
    if m=='Sweep':        # the tail is some three studs thick: a line along its underside too
        l=[pt(f,'T%d'%k) for k in (4,6,8,10,12,14,16)]+[pt(f,'T16',True)]; return [l,[p-np.array([0,0,min(1.9,max(p[2]-1.,0))]) for p in l]]
    l=breath(f); w=(4.6,) if m=='Fire' else (3.4,6.8); g=l[-1]-l[0]; g=np.array([-g[1],g[0],0.]); g/=np.linalg.norm(g); far=[np.linalg.norm((p-l[0])[:2]) for p in l]; sh=lambda k:[p+g*k*min(1.,d/max(far[1],8.))*.717 for p,d in zip(l,far)]
    gone=(f/60-K.W[m][0]-FROM[m])*SPEED[m]*.717          # its front needs time to get there: BreathData's speed
    def cut(q):
        out=[q[0]]; left=max(gone,.5)
        for a,b in zip(q,q[1:]):
            e=np.linalg.norm(b-a); out.append(a+(b-a)*min(1.,left/max(e,1e-6))); left-=e
            if left<=0: break
        return out
    return [cut(q) for q in [l]+[sh(s*k) for k in w for s in (1,-1)]]
FROM=dict(Fire=1.52,Cold=.8); SPEED=dict(Fire=62.,Cold=46.)   # seconds into the clip, as DrakeData.Breaths; studs a second, as BreathData.Rows
HIT=dict(Charge=(11.15,12.85),Sweep=(15.02,15.75),Fire=(21.2,23.3),Cold=(26.45,28.3),Bite=(K.L+2.88,K.L+3.16),SweepLeft=(K.L+7.27,K.L+8.05)); FREE=dict(Charge=13.3,Sweep=16.6,Fire=23.9,Cold=29.0,Bite=K.L+3.9,SweepLeft=K.L+8.85)
if __name__=='__main__':
    out={}
    for m,(a,b) in HIT.items():
        st=round(K.W[m][0]*60); f0,f1=round(a*60),round(b*60); rows=[[ (np.array(l)@C.T) for l in lines(m,f)] for f in range(f0,f1+1)]
        out[m]=dict(hit=(f0-st,f1-st),free=round(FREE[m]*60)-st,frames=round(K.W[m][1]*60)-st,rows=rows)
        for q in (0,len(rows)//4,len(rows)//2,3*len(rows)//4,len(rows)-1):
            l=rows[q][0]; e=l[-1]; print(m,q,'start',l[0].round(1),'end',e.round(1),'dist',round(float(np.hypot(e[0],e[2])),1),'angle left',round(float(np.degrees(np.arctan2(-e[0],-e[2])))))
    num=lambda x:('%.1f'%x).rstrip('0').rstrip('.').replace('-0','0') if abs(x)<.05 else ('%.1f'%x).rstrip('0').rstrip('.')
    s='''--!strict
-- Purpose: where what the Drake strikes with is, frame by frame, as CreatureReach has it for the others.
-- Dependencies: none. Made by tools/drake/mkreach.py from his clips; do not edit.
-- Public: { [attack] = { hit = { from, to }, free, frames, near = { [0] = { [frame - hit[1] + 1] = lines } } } }; a line is a row of x, y, z: studs from the spot on the ground under him, forward -Z.
local DrakeReach: { [string]: { hit: { number }, free: number, frames: number, near: { [number]: { { { number } } } } } } = {
'''
    for m,o in out.items():
        s+='\t%s = { hit = { %d, %d }, free = %d, frames = %d, near = { [0] = {\n'%(m,*o['hit'],o['free'],o['frames'])
        for r in o['rows']: s+='\t\t{ '+', '.join('{ '+', '.join(num(v) for p in l for v in p)+' }' for l in r)+' },\n'
        s+='\t} } },\n'
    open(K.bake.OUT+'DrakeReach.lua','w').write(s+'}\n\nreturn DrakeReach\n'); print(len(s))
