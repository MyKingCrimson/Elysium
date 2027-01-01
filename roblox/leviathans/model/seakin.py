"""Sea kin: the anatomy every leviathan inherits from the goddess (after the owner's official drawing of her): swept hooked crest, jointed
mouth legs, whip feelers, thin jointed back limbs, dorsal claws, pale bone seams with rows of plates between them, olive-black hide."""
import sys; sys.path.insert(0,'/tmp/L/src')
from kit import *
HIDE,OLIVE,BONE,ICE,TAN,DARK=[hx(c) for c in ('#171c17','#39422f','#a9a28a','#86a0aa','#7d7053','#0b0e0c')]
class Kin:
    def __init__(s,B,hide=HIDE,olive=OLIVE,seam=ICE,bone=BONE,tan=TAN,seed=0): s.B=B; s.hide,s.olive,s.seam,s.bone,s.tan=hide,olive,seam,bone,tan; s.rng=np.random.default_rng(seed+5); s.seed=seed
    def skin(s,p,sh,v,f=1.):
        """v 0 back .. 1 belly, f = pattern scale (1 for a body about 25 studs thick)"""
        a=noise(p,.06/f,3,s.seed+3); c=lerp(s.hide,s.olive,sm(-.15,.55,a+(v-.35)*.8)[:,None]); sp=noise(p,.55/f,2,s.seed+8); c=c*(1-.45*sm(.15,.5,sp)*sm(-.2,.3,a))[:,None]; c=lerp(c,s.seam*.55,(sm(.35,.75,noise(p,.11/f,2,s.seed+6))*.35)[:,None]); e=cells(p*V(1,1,.6),.16/f); return c*((1-.62*sh)*(.66+.42*sm(.0,.22,e[:,1]-e[:,0])))[:,None]
    def seamc(s,p,v,f=1.):
        """bone seam colour: cold rim, warm ribbed heart"""
        r=np.abs(((p[:,2]/(5.2*f))%1)-.5)*2; c=lerp(s.seam*1.02,s.bone*.92,sm(.3,.7,v)[:,None]); return c*(.62+.38*sm(.10,.45,r))[:,None]*(.85+.25*noise(p,.3/f,2,2))[:,None]
    def limbp(s,f=1.,tip=.0,knots=4):
        def q(u,v,p,n):
            # black skin drawn over long strands, as on the goddess's own limbs; worn pale only where a joint rubs
            k=np.abs(((u*knots)%1)-.5)*2; st=np.sin(v*2*np.pi*6+noise(p,.05/f,2,6)*3+u*4); c=lerp(s.hide*.55,s.olive*.80,(sm(.1,.95,st)*.8*(.55+.45*noise(p,.09/f,2,4)))[:,None]); c=lerp(c,s.seam*.42,(sm(.5,.95,noise(p*V(1,.5,1),.10/f,3,9))*.45)[:,None]); c=lerp(c,s.bone*.42,(sm(.80,.99,k)*sm(-.2,.5,noise(p,.3/f,2,5))*.7)[:,None]); c=c*(1-.45*sm(.60,.78,k)*(1-sm(.84,.95,k)))[:,None]; g=sm(1-tip,1,u) if tip else np.zeros(len(u)); return lerp(c,V(.9,.95,1.),(g*.8)[:,None]),g
        return q
    def limb(s,name,P,R,par,f=1.,tip=0.,spur=True,sides=7,n=None):
        """jointed limb through the points P; knees swell and carry a spur"""
        P=np.asarray(P,float); R=np.asarray(R,float); s.B.chain(name,P,R*.8,par); rows=[]
        for i in range(len(P)):
            r=R[i]; rows.append([*P[i],r*(1.22 if 0<i<len(P)-1 else 1.12)])
            if i<len(P)-1:
                for t,q in ((.14,.92),(.36,1.16),(.80,.70)): rows.append([*lerp(P[i],P[i+1],t),lerp(R[i],R[i+1],t)*q])
        tube(s.B,rows,s.limbp(f,tip,len(P)-1),n=n or (len(rows)-1)*2+1,sides=sides+3,bones=[name],hard=.35,cell=1.3*f,rf=lambda u,v:1+.075*np.cos(v*2*np.pi*3+u*3)+.03*np.cos(v*2*np.pi*5-u*9))
        if spur:
            for i in range(1,len(P)-1):
                a=unit(P[i]-P[i-1]); b=unit(P[i+1]-P[i]); o=unit(a-b+V(0,.01,0)); r=R[i]; tube(s.B,[[*(P[i]+o*r*.4),r*.8],[*(P[i]+o*r*1.9+a*r*.6),r*.45],[*(P[i]+o*r*3.0+a*r*2.2),.05]],lambda u,v,p,n_:(lerp(s.hide*1.2,s.bone*.8,sm(.3,1,u)[:,None]),0.),n=6,sides=5,bones=[name],cell=1.2*f)
    def claw(s,b,d,out,L,r,names,f=1.):
        """dorsal hook, curling back"""
        d=unit(d); out=unit(out); tube(s.B,[[*b,r],[*(b+out*L*.42+d*L*.12),r*.82],[*(b+out*L*.62+d*L*.52),r*.5],[*(b+out*L*.48+d*L*.92),.06]],lambda u,v,p,n:(lerp(s.hide*1.1,s.bone*.85,sm(.35,1,u)[:,None])*(1-.3*sm(.7,1,np.abs(((u*9)%1)-.5)*2))[:,None],0.),n=9,sides=6,bones=names,cell=1.3*f)
    def whip(s,name,P,r,par,f=1.,n=18): P=np.asarray(P,float); s.B.chain(name,P,r,par); tube(s.B,np.c_[P,np.linspace(r,r*.18,len(P))],lambda u,v,p,n_:(lerp(s.hide*1.3,s.bone*.7,u[:,None]),sm(.90,1,u)*.9),n=n*2,sides=4,bones=[name],cell=1.8*f)
    def plates(s,pts,nrm,along,L,W,names,f=1.,glow=.55):
        """oval plates set in a row, each lit faintly along its foot"""
        for i,(p,n,a) in enumerate(zip(pts,nrm,along)):
            k=s.rng.uniform(.82,1.12); n=unit(n); a=unit(a); w=np.cross(n,a); N=7; ph=np.linspace(0,2*np.pi,N*2,endpoint=False); rr=np.array([0,.55,1.,1.0]); h=np.array([1.,.85,.35,-.5])*W*.42; Q=np.stack([p+n*h[j]+(w*np.cos(ph)[:,None]*L*.5+a*np.sin(ph)[:,None]*W*.5)*k*rr[j] for j in range(4)]); UV=np.stack(np.meshgrid(np.arange(4)/3.,ph/(2*np.pi),indexing='ij'),-1)
            def q(P,x,n_): u=x[:,0]; c=lerp(s.bone*.80,s.hide*1.4,sm(.35,1.,u)[:,None])*(.75+.45*noise(P,.35/f,3,3))[:,None]; g=np.exp(-((u-.80)/.12)**2); return lerp(c,V(.7,.9,.95),(g*.4)[:,None]),g*glow
            s.B.grid(Q,UV,q,close=True,flip=True,bones=names,cell=1.6*f,hard=.4)
    # ---- head ----------------------------------------------------------------------------------------------------------------------
    def head(s,o,f,par,faces=5200,legs=5,leglen=1.,crest=1.,brow=True,whips=2,whiplen=230,blind=False,name='',long=1.):
        """o = where the neck meets the skull (points), f = scale; the head looks along +z. Joints: skull, mandible legs, whips."""
        B=s.B; o=V(*o); T=lambda *q:o+V(*q)*f; B.chain(name+'skull',[T(0,0,0),T(0,3,35),T(0,-14,100)],[20*f,18*f,8*f],par); sk=B.chains[name+'skull'][0]
        C=Clay(T(-62,-46,-215),T(62,112,128),1.25*f); c=lambda a,b,ra,rb,k=6,**kw:C.cone(T(*a),T(*b),ra*f,rb*f,k*f,**kw)
        rows=np.array([[0,0,-22,20],[0,4,10,21.5],[0,6,38,20],[0,1,66,16],[0,-10,90,12],[0,-20,106,8.5]],float); rows[:,:3]=rows[:,:3]*f+o; rows[:,3]*=f; C.chain(rows,9*f,n=16,sq=(.92,1.04,1))
        for a in (-1,1):
            c((a*9,14,48),(a*14,12,10),6,8,7); c((a*14,12,10),(a*13,10,-30),8,6,8); c((a*15,-6,20),(a*11,-13,70),8,6.5,7)     # brow ridge, cheek
            C.chain(np.array([[*T(a*13,2,50),2.4*f],[*T(a*12.5,-4,70),2.6*f],[*T(a*9,-13,92),2.2*f],[*T(a*5,-22,106),1.6*f]]),3*f,n=8)
            C.ball(T(a*16.5,3.5,46),V(6.2,5.2,8.5)*f,3*f,cut=True)
            for q in range(4): c((a*25,10-q*2,-8-q*8),(a*19,-13,-4-q*8),1.2,1.,2.2,cut=True,sq=(2.6,1,1))
        for q in range(4): C.ball(T(0,-19,18+q*13),V(9.5-q,6,4.6)*f,3*f)                                                         # throat bands
        C.ball(T(0,-27,99),V(8.5,7.5,10)*f,3*f,cut=True)                                                                        # the mouth, hidden under its legs
        if crest:
            k=crest; fin=lambda R,sq,kk=7:C.chain(np.array([[*T(*r[:3]),r[3]*f] for r in R]),kk*f,n=16,sq=sq)
            fin([[0,16,18,9],[0,34,-14,13],[0,34+28*k,-52,10],[0,34+44*k,-88,5],[0,34+50*k,-122,2.6],[0,34+48*k,-146,1.2]],(.5,1,1)); 
            for a in (-1,1):
                fin([[a*7,14,2,10],[a*13,24,-36,13],[a*20,30,-72,9],[a*26,38,-100,4.6],[a*29,34,-126,2.6],[a*30,26,-140,1.3]],(.5,1,1)); fin([[a*12,2,-4,12],[a*20,-1,-44,12],[a*29,3,-88,8.5],[a*38,10,-128,5.6],[a*45,0,-166,3.6],[a*48,-14,-196,1.6]],(.5,1,1))
        if crest:                                                                                                               # her mother's webbed crest: skin between the spikes, torn at the hem
            k=crest; mid=curve(np.array([[0,30,-6],[0,34+20*k,-40],[0,34+34*k,-70],[0,34+46*k,-104],[0,34+49*k,-132]],float),12)
            for a in (-1,1):
                sd=curve(np.array([[a*9,20,-6],[a*14,26,-40],[a*20,30,-72],[a*26,38,-100],[a*29.5,30,-133]],float),12); lo=curve(np.array([[a*11,6,-6],[a*20,1,-44],[a*29,5,-88],[a*37,12,-124],[a*42,6,-150]],float),12)
                for A_,B_ in ((mid,sd),(sd,lo)):
                    G=np.array([[T(*(lambda t:(lambda i,g:A_[min(i,11)]*(1-v)*(1-g)+A_[min(i+1,11)]*(1-v)*g+B_[min(i,11)]*v*(1-g)+B_[min(i+1,11)]*v*g+V(0,-3*math.sin(math.pi*v)*t,0))(int(t*11),t*11%1))(t*(1-.42*math.sin(math.pi*v)**.8))) for v in np.linspace(0,1,9)] for t in np.linspace(0,1,14)])
                    def web(p,x,n_): ve=np.exp(-((np.abs(((x[:,1]*4+x[:,0]*.4)%1)-.5)*2)/.2)**2); c=lerp(s.hide*.6,s.olive*.55,sm(-.3,.5,noise(p,.07/f,3,9))[:,None]); c=lerp(c,s.bone*.14,(ve*.5+sm(.9,1,x[:,0])*.3)[:,None]); return c,np.where((x[:,0]>.90)&(noise(p,.16/f,2,3)>.12),-1.,0.)
                    B.grid(G,np.stack(np.meshgrid(np.linspace(0,1,14),np.linspace(0,1,9),indexing='ij'),-1),web,both=True,bones=[name+'skull'],hard=.4,cell=1.6*f)
        rs=np.random.default_rng(s.seed+41); SC=[]
        for q in range(9):                                                                                                      # old scars, raked back over snout and cheeks
            a=rs.choice([-1,1]); z=rs.uniform(-6,86); y=rs.uniform(-8,16); L=rs.uniform(14,34); w=np.interp(z,[-10,40,70,100],[21,20,16,10]); c((a*w,y,z),(a*(w+1.5),y+(dy:=rs.uniform(2,9)),z-L),.55,.95,.8,cut=True); SC.append((a,y,z,dy,L))
        def folds(p):
            q=(p-o)/f; e=np.hypot(q[:,1]-3,(q[:,2]-46)*.7); cc=cells(p,.13/f); w=noise(p,.07/f,3,s.seed+12); return f*(.9*noise(p,.12/f,3,s.seed+2)+.7*(cc[:,1]-cc[:,0]-.35)+.5*np.sin(e*1.0+w*11)*sm(9,13,e)*sm(30,15,e)*sm(-.3,.3,noise(p,.09/f,2,s.seed+3))+.8*np.sin(q[:,2]*.62+w*6+np.abs(q[:,1])*.1)*sm(-2,-12,q[:,1]))
        C.bake(); C.push(folds)
        def paint(p,n,sh):
            q=(p-o)/f; v=np.clip(.45-(q[:,1]-2-.0*q[:,2])/46,0,1); c=s.skin(p,sh,v,f*.8); g=np.zeros(len(p)); rid=np.exp(-((np.abs(q[:,0])-11.5)/2.2)**2)*sm(6,13,q[:,1])*sm(60,40,q[:,2])*sm(-42,-10,q[:,2]); c=lerp(c,s.seam*.85,(rid*.34*sm(-.3,.3,noise(p,.1/f,2,s.seed+77)))[:,None]); lip=np.exp(-((q[:,1]+4+np.clip(q[:,2]-70,0,99)*.42)/2.6)**2)*sm(46,58,q[:,2]); c=lerp(c,s.bone*.7,(lip*.32)[:,None])
            for a in range(4): g=np.maximum(g,np.exp(-((q[:,2]+7+a*8+(q[:,1])*.12)/1.6)**2)*sm(-13,-9,q[:,1])*(1-sm(6,10,q[:,1]))*sm(15,18,np.abs(q[:,0]))*sm(.12,.4,sh))
            for a in range(9): d=np.hypot(q[:,2]+34+a*8.5,(q[:,1]-(21+a*1.1+math.sin(a*.6)*2)));  m=np.exp(-(d/(2.3-.13*a))**2)*(q[:,2]<-20); c=lerp(c,V(.7,.85,.85),(m*.7)[:,None]); g=np.maximum(g,m*.75)
            for a,y,z,dy,L in SC: t=np.clip((z-q[:,2])/L,0,1); m=np.exp(-(np.hypot(q[:,1]-y-dy*t+.5*np.sin(t*17),(q[:,2]-z+L*t))/(.75+.5*np.sin(t*np.pi)))**2)*(q[:,0]*a>0); c=lerp(c,s.bone*.95,(m*.38)[:,None])
            thr=sm(.55,.8,np.abs(((q[:,2]+3)/13%1)-.5)*2)*(q[:,1]<-13)*(q[:,2]<70); c=lerp(c,s.tan*.7,((q[:,1]<-13)*(1-thr)*.6)[:,None]); c=lerp(c,DARK*.6,(sm(.5,.85,sh)*.6)[:,None]); return c*(.8+.35*sm(.02,.2,cells(p,.13/f)[:,1]-cells(p,.13/f)[:,0]))[:,None],g
        B.clay(C,faces,paint,bones=[name+'skull'],cell=1.5*f,hard=.6)
        for a in (-1,1):
            if not blind:                                                                                                       # one deep eye, milk glass under a heavy lid
                ey=B.chain(name+('eyeL' if a>0 else 'eyeR'),[T(a*12.5,3.2,46.5)],[4*f],sk+1); e=T(a*15.2,3.2,46.5); th=np.linspace(0,np.pi,8); ph=np.linspace(0,2*np.pi,14,endpoint=False); Tm,Pm=np.meshgrid(th,ph,indexing='ij'); G=e+np.stack([np.cos(Tm)*4.6*a,np.sin(Tm)*np.cos(Pm)*5.6,np.sin(Tm)*np.sin(Pm)*8.6],-1)*f
                def eye(p,x,n_,e=e): d=(p-e)/f; sl=np.exp(-((d[:,2]+d[:,1]*.2)/.95)**2)*(np.abs(d[:,1])<4.0); r=np.hypot(d[:,1]/5.6,d[:,2]/8.6); an=np.arctan2(d[:,1],d[:,2]); ir=.5+.5*np.sin(an*23+noise(p,1.2/f,2,3)*4); c=lerp(hx('#cfe0cf')*(.7+.3*ir)[:,None],hx('#26352e'),sm(.62,1.0,r)[:,None]); hl=np.exp(-(((d[:,1]-2.2)/.7)**2+((d[:,2]-2.0)/.9)**2)); c=lerp(c,V(1,1,1),hl[:,None]); return lerp(c,V(.005,.01,.01),np.clip(sl*1.3,0,1)[:,None]),np.where(sl>.35,0,.30*(1-sm(.45,1,r)))
                B.grid(G,np.stack([Tm,Pm],-1),eye,close=True,flip=a<0,joint=ey,cell=.55*f)
                slab(B,T(a*15.6,9.6,46),V(8,3.2,22)*f,lambda p,x,n_:(s.skin(p,np.zeros(len(p)),np.full(len(p),.2),f),0.),rot((0,0,1),-a*.55)@rot((1,0,0),.20),taper=.55,joint=sk+1)
            if brow: 
                P=[T(a*8,15,42),T(a*11,34,38),T(a*13,47,24),T(a*13.5,47,6),T(a*13,38,-6)]; tube(B,np.c_[P,np.array([5.2,4.0,3.0,1.9,.1])*f],lambda u,v,p,n_:(lerp(s.hide*1.2,s.bone*.85,sm(.35,1,u)[:,None])*(1-.35*sm(.8,1,np.abs(((u*11)%1)-.5)*2))[:,None],0.),n=14,sides=7,joint=sk+1,cell=1.2*f)
            for k in range(legs):                                                                                               # the mouth legs: a hand of jointed fingers
                t=k/max(legs-1,1); L=lerp(74,34,t)*leglen*(1 if k%2==0 else .82); b=T(a*lerp(6.5,11,min(1,t*1.4)),lerp(-9,-27,t),lerp(101,70,t)); ou=unit(V(a*lerp(.55,.9,t),lerp(.42,-.55,t),lerp(1.,.45,t))); fw=unit(V(a*-.12,lerp(-.35,-.62,t),1.)); dn=unit(V(a*-.45,lerp(-.85,-.35,t),.62)); P=[b,b+ou*L*.30*f,b+(ou*.36+fw*.34)*L*f,b+(ou*.32+fw*.42+dn*.48)*L*f]; s.limb(f'{name}mouth{"L" if a>0 else "R"}{k}',P,np.array([3.4,2.7,2.0,.12])*f*lerp(1.05,.8,t),sk+2,f*.6,spur=k<3,sides=6)
            for k in range(whips):
                W=whiplen*f*(1 if k==0 else .72); b=T(a*(7+k*5),-22+k*3,88-k*30); u=np.linspace(0,1,11); P=b+np.stack([a*W*(.10*u+.22*np.sin(u*2.4)),W*(-.34*np.sin(u*3.0)+.10*u),W*(.42*np.sin(u*2.9)*(1-u*.2)-.35*u*u)],-1)*(1 if k==0 else .9); s.whip(f'{name}whip{"L" if a>0 else "R"}{k}',P,1.35*f,sk+2,f)
        v,fc=C.mesh(2600); g=C.grad(v,C.h*1.6); q=(v-o)/f; h=noise(v,.05/f,2,s.seed+31)+.25*sm(10,-4,q[:,2]); ok=np.where((h>.18)&(np.hypot(q[:,1]-3,q[:,2]-46)>12)&(q[:,2]<92)&(q[:,2]>-60))[0]
        for i in rs.choice(ok,min(110,len(ok)),replace=False):
            rr=f*rs.uniform(.7,2.0); d=unit(g[i]+rs.normal(0,.12,3)); tube(B,[[*(v[i]-d*rr*.4),rr],[*(v[i]+d*rr*.75),rr*.62],[*(v[i]+d*rr*.55),rr*.30]],lambda u,w,p,n_:(lerp(s.bone*.75,DARK,sm(.62,.9,u)[:,None])*(.7+.3*np.sin(w*31))[:,None],0.),n=4,sides=6,joint=sk+(1 if q[i,2]>-8 else 0),cell=1.3*f)
        return sk
def bodyring(ang,seams=((1.02,.10,.15),(2.12,.12,.17)),keel=.12):
    """cross-section factor: two raised bone seams with a hollow between them, a keeled back"""
    a=np.abs((ang+np.pi)%(2*np.pi)-np.pi); f=1+keel*np.maximum(np.cos(a),0)**10
    for c,h,w in seams: f=f+h*np.exp(-((a-c)/w)**2)
    return f-.13*np.exp(-((a-(seams[0][0]+seams[1][0])/2)/.36)**2)
