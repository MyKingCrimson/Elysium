"""How the sea animals move: numbers only, so the game reads the same table (rig_out.py writes it as Luau).
Turns are degrees per bone about the animal's own axes: yaw + = nose to its left, pitch + = nose down (a tail: up), roll. R parts mirror L parts.
wave = (chains, axis, at the root, at the tip, seconds later per bone, period, phase, steady part)
key  = (chains, axis, share per bone, seconds later per bone, [(second, degrees)..]); act = one warning of about a second, the blow, the way back.
MOVEMENT-RULES: every bend starts at the root and runs to the tip; the beat swells, nearly stops, goes on; nothing repeats soon."""
import numpy as np
from scipy.interpolate import PchipInterpolator as PC
V=lambda *a:np.array(a,float)
W=lambda c,a,r,t,lag,per,ph=0,off=0:(c,a,r,t,lag,per,ph,off)
two=lambda n:[n+'L',n+'R']
ALL={
'seal':dict(speed=9,swim=[W(['back'],'pitch',2,9,.16,2.6),W(['fore'],'pitch',1.5,2.5,.12,2.6,.5),W(['back'],'yaw',1,5,.2,4.1,.2),W(['fore'],'yaw',2,3,.15,6.3),W(two('fin'),'roll',16,14,.16,2.6,.1),W(two('fin'),'yaw',10,4,.16,2.6,.35,10),W(['jaw'],'pitch',1.5,1.5,0,5.2,0,-9)],
  act=[(['fore'],'pitch',[1.1,.9,-.7,-1.],.04,[(0,0),(.75,-20),(1.1,-23),(1.32,7),(1.6,3),(2.6,0)]),(['fore'],'yaw',[.6,1,1,.8],.03,[(1.5,0),(1.68,11),(1.92,-12),(2.16,9),(2.42,-5),(2.9,0)]),(['jaw'],'pitch',[1],0,[(.3,0),(1.0,12),(1.25,34),(1.40,32),(1.50,3),(2.4,3),(2.9,0)]),(['back'],'pitch',[1]*5,.05,[(.2,0),(1.0,7),(1.35,-6),(1.9,2),(2.8,0)]),(two('fin'),'yaw',[1,.6],.05,[(.2,0),(1.0,-24),(1.35,38),(2.1,8),(2.9,0)])],
  body=dict(x=[(0,0),(1.05,-2.2),(1.38,5.5),(2.0,6.2),(3.2,5.0)])),
'thresher':dict(speed=11,swim=[W(['back'],'yaw',1.5,6,.17,2.3),W(['fore'],'yaw',2,1.5,.1,2.3,.55),W(['back'],'pitch',.4,2.0,.22,5.3),W(two('fin'),'roll',4,5,.2,3.7),W(['jaw'],'pitch',1,1,0,4.4)],
  act=[(['back'],'pitch',[.4,.6,.8,1,1,1.05,1.1,1.1,1.05,1],.035,[(0,0),(1.05,-5.5),(1.2,-6),(1.55,13.5),(1.75,14.5),(2.6,2),(3.4,0)]),(['back'],'yaw',[1]*10,.05,[(0,0),(.9,4),(1.3,2),(1.8,-1),(3,0)]),(['fore'],'pitch',[1,1,1],.04,[(.1,0),(1.1,-4),(1.5,8),(2.3,2),(3.2,0)]),(two('fin'),'roll',[1,.7],.05,[(.2,0),(1.1,-16),(1.5,18),(2.4,2),(3.2,0)])],
  body=dict(yaw=[(0,0),(1.0,14),(1.5,2),(3,0)],pitch=[(0,0),(1.05,-7),(1.55,24),(2.1,20),(3.4,0)],x=[(0,0),(1.0,1),(1.5,3),(3.4,3)])),
'cobbleshark':dict(speed=5,swim=[W(['back'],'yaw',2,9,.2,2.9),W(['fore'],'yaw',2.5,2,.12,2.9,.55),W(two('fin'),'roll',7,10,.24,3.4),W(['fore'],'pitch',.7,.9,.2,5.6),W(['jaw'],'pitch',1.2,1.2,0,4.6)],
  act=[(['fore'],'pitch',[.6,1,1.1],.04,[(0,0),(.55,3),(1.05,4),(1.26,-15),(1.5,-13),(2.0,-3),(2.9,0)]),(['jaw'],'pitch',[1],0,[(.9,0),(1.22,42),(1.38,40),(1.48,2),(2.6,0)]),(['back'],'yaw',[1,1,1,-1,-1,-1],.03,[(0,0),(1.05,12),(1.35,-6),(2.0,2),(2.9,0)]),(two('fin'),'roll',[1,.8],.04,[(.2,0),(1.05,10),(1.3,-22),(2.1,-4),(3,0)])],
  body=dict(x=[(0,0),(1.05,-1.2),(1.35,4.5),(1.9,4.9),(3.2,4)],z=[(1.05,0),(1.35,2.6),(1.8,2.2),(3,0)])),
'whale':dict(speed=7,swim=[W(['back'],'pitch',1,7,.34,5.6),W(['fore'],'pitch',.8,1,.2,5.6,.5),W(['back'],'yaw',.6,1.2,.4,11.3),W(two('fin'),'roll',7,9,.4,6.7),W(two('fin'),'yaw',4,3,.3,8.9),W(two('threadA')+two('threadB')+two('threadC')+two('threadD'),'pitch',5,11,.5,4.7),W(two('threadA')+two('threadB')+two('threadC')+two('threadD'),'yaw',5,9,.55,6.1,.3),W(['jaw'],'pitch',.6,.6,0,8.1)],
  act=[(['back'],'pitch',[.7,.9,1,1.1,1.2,1.2,1.2],.10,[(0,0),(1.4,8),(2.1,9),(2.75,-7),(3.4,-3),(5,0)]),(['fore'],'pitch',[1,1,1],.1,[(0,0),(1.6,4),(2.8,-4),(4.6,0)]),(two('fin'),'roll',[1,.8],.12,[(0,0),(1.6,-16),(2.7,14),(4.4,0)])],
  body=dict(pitch=[(0,0),(1.8,15),(2.9,3),(5,0)],roll=[(0,0),(2.0,12),(4.8,0)])),
'ray':dict(speed=8,swim=[W(two('wing'),'roll',9,13,.19,3.5),W(two('wing'),'pitch',2,5,.19,3.5,.25),W(['back'],'pitch',.8,2.5,.2,3.5,.4),W(['back'],'yaw',.8,3.6,.26,5.9),W(['fore'],'pitch',1.6,2.4,.1,3.5,.6)],
  act=[(['back'],'pitch',[.6,1,1,1,1,.9,.7,.5],.03,[(0,0),(.95,17),(1.2,19),(1.42,-5),(1.62,-3),(2.4,1.5),(3.1,0)]),(['back'],'yaw',[1]*8,.035,[(1.3,0),(1.6,5),(1.9,-6),(2.3,3),(3,0)]),(two('wing'),'roll',[1,1,1,1],.05,[(0,0),(1.05,9),(1.42,-10),(2.1,2),(3,0)]),(['fore'],'pitch',[1,1],.03,[(0,0),(1.1,9),(1.5,-5),(2.6,0)])],
  body=dict(pitch=[(0,0),(1.1,10),(1.5,-9),(2.8,0)],x=[(0,0),(1.1,1),(1.5,-1.5),(2.8,2)],z=[(0,0),(1.4,1.2),(3,0)])),
'viper':dict(speed=7,swim=[W(['back'],'yaw',5,12,.24,3.1),W(['fore'],'yaw',3,4,.18,3.1,.45),W(['back'],'pitch',1.2,2.5,.3,5.7),W(['jaw'],'pitch',2,2,0,6.2,0,-9),W(['lure'],'pitch',5,9,.3,3.8),W(['lure'],'yaw',5,9,.3,5.3),W(['rod'],'pitch',3,8,.3,4.3,.4),W(['rod'],'roll',4,8,.3,6.1),W(two('fin'),'roll',14,14,.1,2.7)],
  act=[(['fore'],'yaw',[-1.2,.3,1.1],.03,[(0,0),(.8,20),(1.15,24),(1.38,-4),(1.9,0)]),(['back'],'yaw',[.8,1.1,1,.4,-.6,-1,-.8,-.3,0,0],.02,[(0,0),(.8,15),(1.15,18),(1.42,-3),(2.4,0)]),(['jaw'],'pitch',[1],0,[(.2,0),(1.1,8),(1.34,17),(1.46,-13),(1.9,-11),(2.8,0)]),(['fore'],'pitch',[.4,.8,1],.02,[(.5,0),(1.15,-5),(1.36,-16),(1.5,9),(2.1,4),(2.9,0)]),(['fore'],'yaw',[.6,1,1],.03,[(1.6,0),(1.8,10),(2.05,-10),(2.3,6),(2.8,0)])],
  body=dict(x=[(0,0),(1.12,-2.5),(1.42,9),(2.1,10),(3.2,8)])),
'saltdrake':dict(speed=10,swim=[W(['back'],'yaw',2,10,.19,2.5),W(['fore'],'yaw',2.2,2.4,.12,2.5,.55),W(['back'],'pitch',.4,1.2,.2,6.3),W(['fore'],'pitch',.8,1.2,.2,5.1),W(['armL','legL'],'yaw',4,5,.2,2.5,0,24),W(['armR','legR'],'yaw',4,5,.2,2.5,.5,24),W(['armL','legL','armR','legR'],'roll',3,5,.2,3.9,.2,-5),W(['jaw'],'pitch',1,1,0,4.9,0,-3)],
  act=[(['fore'],'pitch',[1.,.9,-.8,-1.],.05,[(0,0),(.8,-17),(1.12,-20),(1.38,9),(1.7,3),(2.8,0)]),(['fore'],'yaw',[.5,.9,1,1],.03,[(1.55,0),(1.75,12),(2.02,-13),(2.3,10),(2.6,-5),(3.1,0)]),(['jaw'],'pitch',[1],0,[(.2,0),(1.0,14),(1.3,30),(1.44,28),(1.54,0),(3,0)]),(['back'],'yaw',[1]*8,.04,[(0,0),(1.1,7),(1.45,-9),(2.0,3),(3,0)]),(['armL','armR'],'yaw',[1,.4,.4],.04,[(.2,0),(1.1,-26),(1.45,-34),(2.3,-6),(3.1,0)])],
  body=dict(x=[(0,0),(1.1,-2),(1.45,6),(2.2,7),(3.4,6)])),
'caskbreaker':dict(speed=6,swim=[W(['back'],'pitch',1,3,.12,1.9),W(['eyeL'],'yaw',14,14,0,3.1,0),W(['eyeR'],'yaw',14,14,0,4.3,.3),W(['eyeL','eyeR'],'roll',8,8,0,3.7),W(two('horn'),'yaw',5,5,.1,3.3),W(['clubR'],'pitch',2,2,.1,3.6),W(['clubL'],'pitch',2,2,.1,3.1)]+[W(two(f'oar{q}'),'pitch',26,26,0,.95,-.13*q) for q in range(5)]+[W(two(f'leg{q}'),'pitch',7,10,.1,1.7,.33*q) for q in range(3)],
  act=[(['clubR'],'pitch',[1,0,0],0,[(0,0),(.9,3),(1.27,4),(1.36,-5),(1.8,2),(2.5,0)]),(['clubL'],'pitch',[1,-.72,-1.45],0,[(.2,0),(1.0,7),(1.27,9),(1.32,-78),(1.38,-74),(1.8,-50),(2.5,0)]),(['back'],'pitch',[1]*8,.02,[(0,0),(1.05,4.5),(1.2,-3),(1.7,1),(2.5,0)]),(['fore'],'pitch',[1,1],.02,[(0,0),(1.05,-9),(1.2,6),(2.4,0)])],
  body=dict(x=[(0,0),(1.05,-.9),(1.2,1.7),(1.35,2.3),(1.7,.6),(2.6,0)])),
'kraken':dict(speed=-6,swim=[W([f'arm{i}'],'pitch',6,8,.17,3.6,.03*(i%3),-6) for i in range(8)]+[W([f'arm{i}'],'yaw',2,8,.22,5.1+.37*i,.17*i) for i in range(8)]+[W(['back'],'pitch',1,2.5,.2,3.6,.5),W(['back'],'yaw',.8,2,.3,7.1),W(['fore'],'pitch',1,2,.1,5.3),W(['whipL'],'pitch',5,9,.25,4.9,0),W(['whipR'],'pitch',5,9,.25,5.7,.4),W(['whipL','whipR'],'yaw',5,9,.25,6.6)],
  fold=dict(whipL=[14,-34,46,30],whipR=[14,-34,46,30]),
  act=[([f'arm{i}'],'pitch',[1,1,.9,.5,0,-.6],.05,[(0,0),(.9,15),(1.25,17),(1.62,-6),(2.0,-7),(3.4,0)]) for i in range(8)]+[(['whipL'],'pitch',[14/46,-34/46,1,30/46],.02,[(.3,0),(1.15,12),(1.45,-46),(1.7,-44),(3.2,0)]),(['whipR'],'pitch',[14/46,-34/46,1,30/46],.02,[(.4,0),(1.25,12),(1.58,-46),(1.85,-44),(3.3,0)]),(['back'],'pitch',[1]*4,.05,[(0,0),(1.2,4),(1.6,-5),(3,0)])],
  body=dict(x=[(0,0),(1.2,-2),(1.65,4),(2.3,4.5),(3.6,2)])),
}
# The limbs that do not strike, and the trunk, in a blow. Plain times, no memory: the server, who knows only the second of the blow, sees the same body as the player.
def swing(at,mid,end,wide,flat,open_,late=0.): return [(0,0),(at*.45,wide*.55),(at-.12,wide),(mid-.03,flat),(mid+.12,flat*.92),(mid+.42+late,open_),(mid+.8+late,flat*.22),(mid+1.15+late,open_*.3),(end,0)]  # wide as a brake, flat on the body at the quickest moment, open again, settling
def pair(c,ax,sh,lag,at,mid,end,wide,flat,open_): return [([c+'L'],ax,sh,lag,swing(at,mid,end,wide,flat,open_)),([c+'R'],ax,sh,lag,swing(at,mid,end,wide*.92,flat,open_*.6,.07))]  # the two sides never quite the same
def ring(to,a,per,end): return [(to-.02,0),(to+per*.3,a),(to+per*.8,-.6*a),(to+per*1.3,.3*a),(to+per*1.8,-.12*a),(end,0)]                                                                                # lands, goes too far, swings back
def wave(at,a): return [(at-.75,0),(at-.48,a),(at-.2,-.8*a),(at+.06,0)]                                                                                                                                # runs from the tail to the head before the blow (lag below 0)
def joins(name,act,roll=None):
    D=ALL[name]; D['act']=[m for m in D['act'] if not any(c[:3] in ('fin','win','arm') for c in m[0]) or name=='kraken']+act
    if roll: D['body']['roll']=ring(*roll)
joins('cobbleshark',pair('fin','roll',[1,.6],.04,1.08,1.21,3.2,-38,-4,-26)+pair('fin','yaw',[1,.5],.04,1.08,1.21,3.2,-26,58,-14)+[(['back'],'yaw',[.5,.8,1,1,.9,.7],-.045,wave(1.08,9)),(['back'],'yaw',[.3,.6,.8,1,1.1,1.2],.045,ring(1.34,8,.62,3.2)),(['jaw'],'pitch',[1],0,[(.25,0),(.6,13),(.9,0)])],(1.34,13,.66,3.2))
joins('seal',pair('fin','roll',[1,.6],.05,1.1,1.25,3.2,-30,24,-18)+pair('fin','yaw',[1,.6],.05,1.1,1.25,3.2,-44,64,-20)+[(['back'],'pitch',[.4,.7,1,1.1,1.2],-.05,wave(1.1,9)),(['back'],'pitch',[.4,.7,1,1.2,1.4],.05,ring(1.4,-7,.7,3.2)),(['fore'],'yaw',[1,-1.1,-.9,1],.02,[(.15,0),(.65,11),(.96,15),(1.12,0)]),(['fore'],'pitch',[1.1,.9,-.7,-1],.02,[(.2,0),(.7,-7),(.97,-10),(1.12,0)])],(1.4,-16,.7,3.2))
joins('thresher',pair('fin','roll',[1,.7],.05,1.24,1.46,3.4,-34,30,-22)+pair('fin','yaw',[1,.5],.05,1.24,1.46,3.4,-20,46,-12)+[(['fore'],'roll',[.5,.3,.2],-.03,[(.1,0),(.85,40),(1.3,52),(1.7,30),(2.1,-14),(2.55,7),(3,-3),(3.4,0)]),(['fore'],'yaw',[.6,1,1],.05,ring(1.68,9,.7,3.4)),(['back'],'yaw',[.2,.4,.6,.8,1,1,1,1,1,1],.05,ring(1.72,5,.7,3.4))],(1.68,-13,.74,3.4))
joins('viper',pair('fin','roll',[1],0,1.16,1.33,3.2,66,-30,48)+pair('fin','yaw',[1],0,1.16,1.33,3.2,-58,40,-40)+[(['back'],'yaw',[.9,1,.7,.1,-.6,-1,-1,-.5,.3,.9],-.03,wave(1.16,11)),(['back'],'pitch',[.3,.5,.7,.9,1,1,1,1,1,1],.05,ring(1.5,5.5,.66,3.2)),(['lure'],'pitch',[.5,1,1],.11,[(.3,0),(.95,14),(1.4,-32),(1.75,30),(2.15,-20),(2.6,9),(3.2,0)]),(['rod'],'pitch',[1,.9,.8],.10,[(.3,0),(.95,16),(1.38,-44),(1.75,26),(2.15,-16),(2.6,7),(3.2,0)]),(['rod'],'roll',[1,.8,.6],.11,ring(1.5,18,.7,3.2))]+[(two('gill'),'yaw',[1],0,[(.2,0),(.9,-30),(1.12,-32),(1.3,6),(1.7,-16),(2.2,-5),(3.2,0)]),(['throat'],'pitch',[1],0,[(.2,0),(.9,-20),(1.12,-22),(1.3,4),(1.6,-15),(2.1,-4),(3.2,0)]),(two('ray'),'yaw',[1],0,[(.1,0),(.9,-24),(1.08,-26),(1.3,16),(1.72,-20),(2.2,6),(3.2,0)]),(two('edge'),'yaw',[1],0,[(.1,0),(.9,26),(1.08,28),(1.3,4),(1.76,24),(2.3,4),(3.2,0)]),(two('hip'),'roll',[1],0,swing(1.16,1.33,3.2,30,-20,24)),(['sail'],'pitch',[1],0,[(.1,0),(.9,-16),(1.1,-18),(1.32,34),(1.75,-10),(2.2,4),(3.2,0)]),(['fanU'],'pitch',[1],0,[(.1,0),(.95,-22),(1.3,24),(1.75,-14),(3.2,0)]),(['fanD'],'pitch',[1],0,[(.1,0),(.95,22),(1.3,-24),(1.75,14),(3.2,0)])]+[([f'crest{q}'],'roll',[1],0,[(.1,0),(.75+.05*q,26*(-1)**q),(1.14,6),(1.34,0),(1.62+.05*q,-34),(2.0+.05*q,20),(2.5,-6),(3.2,0)]) for q in range(5)]+[([f'keel{q}'],'roll',[1],0,[(.1,0),(.75+.05*q,-26*(-1)**q),(1.14,-6),(1.34,0),(1.66+.05*q,34),(2.05+.05*q,-20),(2.5,6),(3.2,0)]) for q in range(5)],(1.5,18,.66,3.2))
joins('saltdrake',pair('arm','yaw',[1,.4,.4],.04,1.12,1.28,3.4,-50,26,-14)+pair('arm','roll',[1,.5,.4],.04,1.12,1.28,3.4,-4,-8,-6)+pair('leg','yaw',[1,.5,.4],.05,1.12,1.32,3.4,20,42,-8)+pair('leg','roll',[1,.5,.4],.05,1.12,1.32,3.4,-20,10,-10)+[(['back'],'yaw',[.6,.9,1,.7,0,-.6,-1,-1],-.04,wave(1.12,9)),(['back'],'pitch',[.3,.5,.7,.9,1,1.1,1.2,1.2],.05,ring(1.44,5,.7,3.4))],(1.44,12,.72,3.4))
joins('ray',pair('wing','roll',[1,1,1,1],.05,1.24,1.37,3.1,16,-17,7)+[(['fore'],'yaw',[1,1],.05,ring(1.5,7,.7,3.1))],(1.5,11,.7,3.1))
joins('whale',pair('fin','roll',[1,.8],.12,2.25,2.6,5,-28,24,-12)+pair('fin','yaw',[1,.5],.12,2.25,2.6,5,-20,22,-8)+[(['fore'],'yaw',[1,1,1],.1,ring(2.95,3,1.1,5))])
ALL['whale']['body']['roll']=[(0,0),(2.0,12),(2.95,8),(3.5,-7),(4.1,4),(5,0)]
CASK=ALL['caskbreaker']; CASK['act']+=[(two('horn'),'yaw',[1,.7],.03,[(.2,0),(.75,-12),(1.0,66),(1.3,70),(1.6,-10),(1.95,12),(2.6,0)]),(two('horn'),'pitch',[1,.5],.03,[(.2,0),(.75,-14),(1.0,10),(1.3,8),(1.6,-16),(2.0,6),(2.6,0)]),(['back'],'pitch',[0,0,0,.1,.3,.7,1.2,2],.0,[(.2,0),(.9,10),(1.08,12),(1.24,-17),(1.5,8),(1.8,-5),(2.1,2),(2.6,0)]),(['back'],'yaw',[.3,.5,.7,.8,.9,1,1,1],.03,ring(1.38,4,.5,2.6))]
for q in range(5): CASK['act']+=[([f'oar{q}'+s_],'pitch',[1],0,[(.1,0),(.55+.05*(4-q),-38),(1.02,-44),(1.18+.025*(4-q),56),(1.5,-16-3*q*(s_=='L')),(1.9,12),(2.6,0)]) for s_ in 'LR']
for q in range(3): CASK['act']+=[([f'leg{q}'+s_],'pitch',[1,.6],.03,[(.1,0),(.95,-20),(1.25,32),(1.6,-9*(1+.3*(s_=='R'))),(2.6,0)]) for s_ in 'LR']
CASK['body']['roll']=ring(1.38,-12,.5,2.6)
ALL['kraken']['act']+=[(['back'],'pitch',[1]*4,.06,ring(1.6,-4.5,.8,3.6)),(['back'],'yaw',[1]*4,.06,ring(1.6,5,.8,3.6))]; ALL['kraken']['body']['roll']=ring(1.6,15,.8,3.6)
AX={'roll':0,'pitch':1,'yaw':2}
def rot(k,a):                                                                        # turns about any axis, many at once
    a=np.radians(a); K=np.array([[0,-k[2],k[1]],[k[2],0,-k[0]],[-k[1],k[0],0]]); return np.eye(3)+np.sin(a)[...,None,None]*K+(1-np.cos(a))[...,None,None]*(K@K)
class Animal:
    def __init__(s,name):
        r=np.load(f'/tmp/ga/{name}_rig.npz'); d=np.load(f'/tmp/ga/{name}.npz'); s.name=name; s.names=[str(n) for n in r['names']]; s.par=r['parent']; s.J=r['joint']; s.b=r['bone']; s.w=r['weight']; s.P=d['P'].reshape(-1,3).astype(float); s.N=d['N'].reshape(-1,3).astype(float); s.both=d['both']; s.at={str(k):(int(a),int(n)) for k,a,n in zip(r['chain'],r['start'],r['count'])}; s.def_=ALL[name]; n=len(s.names); s.ax=np.tile(np.eye(3),(n,1,1))
        for k,(a,c) in s.at.items():
            if k[-1]=='R': s.ax[a:a+c]=[V(-1,0,0),V(0,1,0),V(0,0,-1)]
        if name=='kraken':
            import sys,os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../sea-animals')); import kraken as m
            for k,(a,c) in s.at.items():
                if k[:3]=='arm': g=2*np.pi*(int(k[3:])+.5)/8; r_=m.U*np.cos(g)+m.S*np.sin(g)
                elif k[:4]=='whip': r_=m.S*(1 if k[-1]=='L' else -1)
                else: continue
                s.ax[a:a+c]=[m.F,np.cross(m.F,r_),r_]
    def angles(s,t,act=None,swim=1.):
        """degrees (bones, 3) at second t; act = seconds into the blow"""
        A=np.zeros((len(s.names),3)); D=s.def_; q=1 if act is None else 1-.7*float(np.interp(act,[0,.6,2.6,3.2],[0,1,1,0]))
        for ch,ax,a,b,lag,per,ph,off in D['swim']:
            for c in ch:
                i,n=s.at[c]; k=np.arange(n); u=k/max(1,n-1); tt=t-lag*k; f=tt/per+ph+.10*np.sin(2*np.pi*tt/(per*3.7)); g=.78+.22*np.sin(2*np.pi*tt/(per*4.3)+1); A[i:i+n,AX[ax]]+=off+swim*q*(a+(b-a)*u)*g*np.sin(2*np.pi*f)
        for c,f in D.get('fold',{}).items(): i,n=s.at[c]; A[i:i+n,1]+=f
        if act is not None:
            for ch,ax,sh,lag,keys in D['act']:
                T,Y=zip(*keys); f=PC(T,Y)
                for c in ch: i,n=s.at[c]; k=np.arange(n); A[i:i+n,AX[ax]]+=(np.array(sh) if len(sh)==n else np.interp(np.linspace(0,1,n),np.linspace(0,1,len(sh)),sh))*f(np.clip(act-lag*k,T[0],T[-1]))
        return A
    def pose(s,A,act=None):
        n=len(A); R=np.zeros((n,3,3)); O=np.zeros((n,3)); B=dict(x=0.,y=0.,z=0.,yaw=0.,pitch=0.,roll=0.)
        if act is not None:
            for k,q in s.def_.get('body',{}).items(): T,Y=zip(*q); B[k]=float(PC(T,Y)(np.clip(act,T[0],T[-1])))
        E=np.eye(3); one=lambda k,a:rot(k,np.array(a)); R[0]=one(E[2],B['yaw'])@one(E[1],B['pitch'])@one(E[0],B['roll']); O[0]=[B['x'],B['y'],B['z']]
        for i in range(1,n): p=s.par[i]; a=s.ax[i]; R[i]=R[p]@one(a[2],A[i,2])@one(a[1],A[i,1])@one(a[0],A[i,0]); O[i]=O[p]+R[p]@(s.J[i]-s.J[p])
        q=np.einsum('nbij,nbj->nbi',R[s.b],s.P[:,None]-s.J[s.b])+O[s.b]; P=(q*s.w[...,None]).sum(1); N=(np.einsum('nbij,nj->nbi',R[s.b],s.N)*s.w[...,None]).sum(1); return P,N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9),R,O
if __name__=='__main__':                                                             # python3 motion.py : how far the hide is stretched at worst, and how fast the tips go
    import sys
    for n in sys.argv[1:] or ALL:
        a=Animal(n); e=lambda P:np.linalg.norm(P.reshape(-1,3,3)-np.roll(P.reshape(-1,3,3),1,1),axis=2); e0=e(a.P); big=e0>.35; w=[0,0,0]; share=0; prev=None
        for f in range(0,96):
            t=f/15; act=t if f<51 else None; P,N,R,O=a.pose(a.angles(t,act),act); q=e(P)/np.maximum(e0,.05); m=float((q*big).max())
            if m>w[0]: w=[m,t,int(np.argmax((q*big).max(1)))]
            share=max(share,float(((q>1.8)&big).mean()))
        print(f'{n:12s} longest stretch {w[0]:.1f} at {w[1]:.2f}s triangle {w[2]} bones {[a.names[i] for i in a.b[w[2]*3]]}, share over 1.8: {share*100:.2f}%')
