import pickle,numpy as np,sys
rows=pickle.load(open('/tmp/q/rows.pkl','rb'))
P=dict(Vessina=(-6214,1631,789,628),Auramvale=(-3919,-1299,600,788),Astorre=(-5230,-6915,631,660),Lumengard=(-2634,4925,926,926),Siren=(4028,-3477,529,609),Arrendell=(1557,6439,613,617),Storm=(-17223,-4866,564,564),Kairos=(11954,8022,664,664),Hearthholm=(-6831,4786,330,330),Brewham=(-6566,-3067,300,300),Riverside=(-433,-324,160,160),Orchard=(1534,-2742,160,160),Watchfort=(-2233,1164,150,150))
NAME=dict(Siren="Siren's End",Storm="StormWall",Riverside="Riverside Hamlet",Orchard="East Orchard Hamlet",Watchfort="Orchard Watchfort")
C=16; NEAR=18; out=[]
SKIP=('Ground','Vineyards','VineWood','OldWarWood','ElvenWood','WineSurface','BoulderPits','RoadFields','Roads','WindingWays','Locations','StuckMends')
for n,(x,z,hx,hz) in P.items():
    nx,nz=(int(np.ceil((2*(h+48))/C)) for h in(hx,hz)); x0,z0=x-nx*C//2,z-nz*C//2
    F=4; g=np.zeros((nx*C//F,nz*C//F),bool)
    for r in rows:
        if r[0]!=n: continue
        seg=r[2].split('.')
        if seg[2] in SKIP or 'Tree' in r[2] or 'Plants' in r[2] or 'Harbour' in seg[2] and seg[3] in('WaterBacking',): continue
        X,Y,Z,ex,ey,ez=r[3:]
        if ey<4 or seg[3:4]==['Ground'] or seg[2]=='NoGrassPlates' or ex*ez<12 or ex*ez>2500 or 'Barrier' in r[2] or 'Glacis' in r[2]: continue
        a,b,c,d=(int((X-ex/2-x0)//F),int((X+ex/2-x0)//F),int((Z-ez/2-z0)//F),int((Z+ez/2-z0)//F))
        g[max(a,0):max(b+1,0),max(c,0):max(d+1,0)]=True
    from scipy.ndimage import distance_transform_edt as edt
    D=edt(~g)*F
    k=D[C//F//2::C//F,C//F//2::C//F]<NEAR
    bits=''.join('1' if v else '0' for v in k.ravel())
    # run lengths in letters: pairs of numbers base 64
    runs=[];last='0';m=0
    for b in bits:
        if b==last: m+=1
        else: runs.append(m); last=b; m=1
    runs.append(m); s=','.join(map(str,runs))
    print(n,nx,nz,'kept %.0f%%'%(k.mean()*100),len(s)); out.append((NAME.get(n,n),x0,z0,nx,nz,s))
    if n in('Vessina','Lumengard','Hearthholm'):
        for j in range(0,nz,3): print(''.join('#' if k[i,j] else '.' for i in range(0,nx,2)))
pickle.dump(out,open('/tmp/q/kept.pkl','wb'))
