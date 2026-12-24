"""The goddess where she lives: her own body wound through the dark in great coils, and the eyes that open between them for a blessing.
Bodies: `deep` (ten coils, straight at rest, laid along paths by the scene) and `seye` (one eye with two lids, placed many times)."""
from kit import *
BLACK=V(.010,.014,.013); GREEN=hx('#22331f'); OLIVE=hx('#59603f'); PALE=hx('#93a9ac'); BONE=hx('#b9b39d'); BLUE=hx('#6f8b93')
L=2000.; NJ=24
def ring(a,c,w): d=np.abs((a-c+np.pi)%(2*np.pi)-np.pi); return np.exp(-(d/w)**2)
def coil(B,i,r,seed):
    N,S=440,72; s=np.linspace(0,L,N); a=np.linspace(0,2*np.pi,S,endpoint=False); X0=i*500.; Sm,Am=np.meshgrid(s,a,indexing='ij'); q=np.stack([np.sin(Am)*r,-np.cos(Am)*r,Sm],-1)
    per=r*.34; wob=noise(q,.9/r,2,seed)
    def relief(q,s_,a_):                                                                                                         # belly ribs, two raised ragged bands, rows of plates, long muscles over the back
        w=noise(q,.9/r,2,seed); belly=ring(a_,0,.72); rib=(((s_/per+w*.5)%1)**1.6)*belly; band=ring(a_,1.12+.10*w,.17)+ring(a_,-1.12-.10*w,.17); rag=np.abs(((s_/(per*.8)+w)%1)-.5)*2
        c=((s_/(per*1.25)+.2*w)%1-.5)*2; pl=np.clip(1-(c/.72)**2,0,1)*np.maximum(ring(a_,1.72,.17),ring(a_,-1.72,.17)); st=np.sin(a_*13+w*5+s_/r*.35)*(1-belly)*ring(a_,np.pi,1.2)
        return rib,band,rag,pl,st,belly
    rib,band,rag,pl,st,belly=relief(q,Sm,Am); d=.060*rib+.075*band*(.6+.4*rag)+.085*np.sqrt(pl)+.022*st+.05*noise(q,2.2/r,3,seed+3); Q=q*V(1,1,0)*(1+d)[...,None]*V(1,.88,1)+q*V(0,0,1)+V(X0,0,0)
    B.chain(f'c{i}',np.c_[np.full(NJ,X0),np.zeros(NJ),np.linspace(0,L,NJ)],r)
    def paint(p,x,n):
        s_,a_=x[:,0],(x[:,1]%1)*2*np.pi; q=np.stack([np.sin(a_)*r,-np.cos(a_)*r,s_],-1); rib,band,rag,pl,st,belly=relief(q,s_,a_); m=noise(q,.02,3,seed+7); f=noise(q,.11,3,seed+9)
        c=lerp(BLACK*1.3,GREEN,(sm(-.2,.8,st+m)*.8)[:,None]); c=lerp(c,OLIVE*.55,(sm(.1,.5,m)*.5*(1-belly))[:,None]); c=lerp(c,lerp(OLIVE,BONE*.75,sm(-.4,.4,m)[:,None])*(.35+.65*sm(0,.35,rib))[:,None],(sm(.25,.75,belly))[:,None])
        c=lerp(c,lerp(BLUE,PALE,sm(-.3,.3,f)[:,None]),(sm(.35,.8,band*(.55+.6*rag)+.2*f)*.9)[:,None]); c=lerp(c,BONE*1.1*(.6+.5*pl)[:,None],(sm(.12,.4,pl))[:,None]); c=c*(1-.6*np.exp(-((pl-.06)/.05)**2))[:,None]
        return c*(.82+.35*f)[:,None],np.where(pl>.35,.55*sm(.35,.9,pl),sm(.75,1.1,band*(.5+.6*rag))*.10)
    B.grid(Q,np.stack([Sm,Am/(2*np.pi)],-1),paint,close=True,flip=True,bones=[f'c{i}'],hard=.3,cell=9.,smooth=True)
if __name__=='__main__':
    import sys
    B=Body(cell=9.); 
    for i,r in enumerate(() if 'eye' in sys.argv else (92,78,66,104,58,72,84,50,62,96)): coil(B,i,float(r),i*11+3)
    if 'eye' not in sys.argv: B.save('/tmp/L/out/deep')
    # ---- the eye, radius 30: a dark ball, one pale broken ring, a slit like her mouth. No white, no gold.
    B=Body(cell=2.6); R=30.; B.chain('ball',[[0,0,0]],R); B.chain('up',[[0,0,0]],R); B.chain('lo',[[0,0,0]],R); B.chain('skin',[[0,0,0]],R)
    def ball(Rr,n=60,m=96): t=np.linspace(0,np.pi,n); q=np.linspace(0,2*np.pi,m,endpoint=False); T,P=np.meshgrid(t,q,indexing='ij'); return Rr*np.stack([np.sin(T)*np.cos(P),np.sin(T)*np.sin(P),np.cos(T)],-1),np.stack([T,P/(2*np.pi)],-1)
    def eye(p,x,n):
        r=np.hypot(p[:,0],p[:,1])/R; r=np.where(p[:,2]<0,2,r); an=np.arctan2(p[:,1],p[:,0]); ra=noise(np.c_[np.cos(an),np.sin(an),r*0]*6,1.,3,2); fib=.5+.5*np.sin(an*46+ra*7)
        c=lerp(hx('#5e726f')*.55,hx('#273433'),sm(.55,1.0,r)[:,None]); c=lerp(c,hx('#54231f')*.35,(np.exp(-(noise(p,.13,2,5)/.05)**2)*sm(.5,.9,r)*.6)[:,None])
        iris=sm(.52,.47,r+ra*.035); c=lerp(c,lerp(V(.006,.012,.014),hx('#9fc6c8'),((.18+.82*fib)*(sm(.47,.40,r)*sm(.17,.27,r)))[:,None]),iris[:,None]); c=c*(1-.85*np.exp(-((r-.355)/.018)**2)*iris)[:,None]
        slit=((p[:,0]/R/.052)**2+(p[:,1]/R/.25)**2)<1; c=np.where(slit[:,None],V(.002,.003,.004),c); return c,np.where(slit,0,iris*sm(.45,.38,r)*sm(.18,.28,r)*(.25+.75*fib)*.8)
    G,U=ball(R); B.grid(G,U,eye,close=True,joint=0,hard=.05,smooth=True,flip=True)
    def lidp(p,x,n): f=noise(p,.16,3,4); w=noise(p,.05,2,8); c=lerp(BLACK*1.5,GREEN,(sm(-.2,.5,w+np.sin(p[:,1]*.55+w*6)*.4)*.8)[:,None]); e=sm(4.,.0,np.abs(p[:,1])); return lerp(c,PALE*.62,(e*.75)[:,None])*(.8+.4*f)[:,None],0.
    for sg,j in ((1,1),(-1,2)):                                                                                                   # half shells, creased, with a thick pale rim; closed at rest
        e=np.r_[np.linspace(-.02,.10,6),np.linspace(.16,1.45,30)]; q=np.linspace(-.12*np.pi,1.12*np.pi,70); E,P=np.meshgrid(e,q,indexing='ij'); th=E; rr=R*(1.045+.050*np.exp(-((E-.05)/.07)**2)+.018*np.sin(E*15+np.cos(P)*1.2)*sm(.1,.3,E)); d=np.stack([np.cos(P)*np.cos(th*sm(-.0,1,np.sin(P)*2+.6)),np.sin(th),np.sin(P)*np.cos(th)],-1); G=unit(d)*rr[...,None]*V(1,sg,1)
        B.grid(G,np.stack([E,P],-1),lidp,joint=j,hard=.2,smooth=True,flip=sg<0); B.grid(G*.985,np.stack([E,P],-1),lambda p,x,n:(np.tile(BLACK,(len(p),1)),0.),joint=j,smooth=True,flip=sg>0,cell=3)
    q=np.linspace(0,2*np.pi,90,endpoint=False); rg=np.array([.80,.98,1.09,1.19,1.33,1.50,1.66,1.78]); zz=np.array([-.45,.10,.33,.27,.02,-.42,-1.0,-1.7]); RG,P=np.meshgrid(rg,q,indexing='ij'); Zz=np.repeat(zz[:,None],90,1); G=np.stack([np.cos(P)*RG*1.25,np.sin(P)*RG*.92,Zz],-1)*R; G=G+unit(G*V(1,1,0))*(noise(G,.07,3,5)*R*.16+np.sin(P*17+noise(G,.05,2,3)*4)*R*.03)[...,None]
    B.grid(G,np.stack([RG,P],-1),lambda p,x,n:(lidp(p*V(1,0,1)+V(0,9,0),x,n)[0]*(1-.5*sm(1.5,2.4,x[:,0]))[:,None],0.),close=True,joint=3,smooth=True,hard=.3,flip=True)
    B.save('/tmp/L/out/seye')
