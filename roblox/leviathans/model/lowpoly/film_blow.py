"""films one blow of blows.py in its leviathan's own weather: python3 film_blow.py lotan coil pre -1.2,0,.6 | python3 film_blow.py lotan coil K N"""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; WHO,ID=sys.argv[1:3]; import blows,importlib,math,numpy as np
B=blows.BLOWS[WHO][ID]; real=blows.mv(WHO); PAD=.5; V=blows.V
SHIP=dict(coil=(27,-13,150),tail=(26,-13,250),bolt=(27,-13,215),stamp=(3.5,-37,205),tilt=(34,-38,215),breach=(-6,2,215),feelers=(-4,-2,30),drown=(38,-33,200),lure=(38.6,-34,190),drink=None,feeler=(14.5,-16.8,225))[ID]
CAM=dict(coil=((47,-60,9),(20,-6,15),30),tail=((52,-58,8),(26,-8,14),32),bolt=((47,-60,6.6),(15,-3,19),30),stamp=((26,-84,6),(5,-20,17),30),tilt=((45,-84,5.6),(26,-6,17),26),breach=((30,-58,7),(0,0,14),34),feelers=((14,-38,8),(-4,0,3),36),drown=None,lure=None,drink=((6,-37,12),(-.5,0,1.5),24),feeler=((30,-36,8),(6,-7,3),30))[ID]
WET=dict(coil=[(27,-13,-2.4,1.2,9,1800,5.,9.,2.,.05),(27,-13,-.05,.5,6,3000,4.,10.,3.,.06)],tail=[(39,-17,-2.0,1.,2.5,1200,2.,8.,2.,.05),(26,-13,-.03,.35,7,9000,5.,17.,7.,.08)],bolt=[(27,-13,0,.2,1,600,1.,9.,3.,.05)],stamp=[(3.5,-37,-.03,.3,5,11000,4.,20.,8.,.085)],tilt=[(30,-30,-.1,1.3,12,9000,10.,9.,7.,.07)],breach=[(-6.5,4.5,-.25,.5,5,11000,5.,17.,6.,.085),(-6.5,4.5,.2,1.,5,5000,5.,8.,3.,.06)],feelers=[(-5,2,-1.4,.7,11,1500,8.,6.,1.5,.05),(-5,2,-.05,.4,8,2200,6.,7.,2.,.05)],drown=[(36,-26,.02,.9,14,8000,12.,9.,3.,.07)],lure=[(38.6,-33.2,-.03,.3,3,8000,2.2,17.,6.,.08)],drink=[(0,0,-.05,.4,8,3000,8.,7.,1.,.05)],feeler=[(22.7*math.cos(math.radians(a)),22.7*math.sin(math.radians(a)),-.03,.3,1.6,900,1.,8.,2.5,.05) for a in (50,90,135,185,224,272,319,0)])[ID]
class Mod: pass
mod=Mod(); mod.PIECES=getattr(real,'PIECES',None); mod.DUR=B['b']-B['a']+2*PAD; H=PAD-B['a']                                   # second of the film in which it lands
if mod.PIECES is None: del mod.PIECES
E_=lambda t:min(max(t-H,B['a']),B['b'])
mod.at=lambda t:blows.pose_of(WHO,ID,E_(t))
if hasattr(real,'well'): mod.well=lambda t:real.well(10.)
HOLLOW=dict(tilt=-1,drown=-2.6).get(ID,1)
def rings(t):
    o=[]
    for x,y,a,d,r,*_ in WET[-1 if ID!='feeler' else 0:][:8]:
        e=t-H-max(a,0)
        if e>0: o.append((x,y,.6*r+7*e,1.5*min(e*5,1)*math.exp(-e/1.4)))
        if ID=='drown': o.append((x,y,0,-5.*float(blows.ss(-.3,1.,t-H))*math.exp(-max(t-H-1.4,0)/1.)))
    return o
mod.rings=rings
def stage(k):
    if WHO=='labbu':
        a=math.radians(-128); 
        if SHIP: real.boat=lambda t:(SHIP[0],SHIP[1],SHIP[2],0,0,0)
        else: real.boat=lambda t,b0=real.boat:b0(8.6+.45*(t))
    st=real.stage(k)
    import bpy
    if WHO!='labbu':
        hull=bpy.data.objects['hull']; [bpy.data.objects.remove(o) for o in [*hull.children_recursive,hull]]
        from common import ship_on
        def where(t):
            e=t-H; x,y,w=SHIP; k=max(e,0); toss=dict(breach=(9*k*math.exp(-k/1.2),-22*(1-math.exp(-k*2)),.35*min(k*3,1)*math.exp(-k/2)),tail=(-1.6*(1-math.exp(-k*3)),6*math.exp(-k)*min(k*5,1),.3*min(k*4,1)*math.exp(-k)),stamp=(0,0,.35*min(k*4,1)*math.exp(-k)),lure=(-1.2*(1-math.exp(-k*3)),0,.3*min(k*4,1)*math.exp(-k)),coil=(0,0,.22*min(k*3,1))).get(ID,(0,0,0)); return x-.12*e*(e<0),y,w,toss[0],0.,toss[2]
        E=CAM[0] if CAM else st['E']; st['ship']=ship_on(E,st['h'],where,rings,60); st['E']=E
        if CAM: st['T']=CAM[1]
    elif CAM: st['E'],st['T']=CAM[:2]
    st['drops']=[(H+a,d,n,(lambda x,y:lambda t:(x,y))(x,y),R,up,out,sz) for x,y,a,d,r,n,R,up,out,sz in WET]; return st
mod.stage=stage
def weather_at(t,T,c):
    stand=dict(lotan=8.,kishar=8.8,shaqum=7.,nuru=9.4,labbu=10.)[WHO]; e=t-H
    try: c,E,Tg,ln=real.weather_at(stand,T,c)
    except Exception as x: print('own weather',x); E,Tg,ln=(40,-60,7),(15,0,15),28
    if CAM: E,Tg,ln=CAM
    S=list(c.get('surf',[]))[:4] if WHO!='shaqum' else []
    for x,y,a,d,r,n,*_ in WET[:6]:
        if e>a-.05: g=e-a; S.append((x,y,.8*r+1.1*g,.7*r+1.*g,11*math.exp(-g/1.7)))
    c['surf']=S[:7]; sh=.35*math.exp(-e/.45) if e>0 and ID not in('bolt','drink') else 0; Tg=blows.V(*Tg)+V(math.sin(t*61),0,math.cos(t*53))*sh; E=blows.V(*E)+V(0,0,.15*math.sin(.8*t))
    c['exp']=c.get('exp',1.)
    if ID=='bolt' and 0<=e<.5: c['exp']*=1+.9*math.exp(-e/.12); c['bolt']=([(.70,.40,.02,22)],7) if e<.16 else c.get('bolt',([],0))
    if ID=='bolt' and e>=.16: c.pop('bolt',None)
    return c,tuple(E),tuple(Tg),ln
mod.weather_at=weather_at
sys.modules['move_x']=mod; sys.argv=['film.py','x',*sys.argv[3:]]
src=open('/tmp/g/film.py').read().replace("who,mode=sys.argv[1],sys.argv[2]","who,mode=sys.argv[1],sys.argv[2]").replace("Live(who)",f"Live('{WHO}')").replace("f'/tmp/g/f_{who}'",f"'/tmp/g/f_{WHO}_{ID}'").replace("int(float(a)*FPS) for a in sys.argv[3]",f"int((float(a)+{H})*FPS) for a in sys.argv[3]")
exec(compile(src,'film.py','exec'))
