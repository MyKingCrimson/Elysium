"""python3 chart.py OUTDIR [LETTERS] : every place from straight above, with its own paint, a grid every 20 studs (drawing space: x right, y away) and its heights, to lay finds by. Reads /tmp/gp (bake_place.py).
heights(letter) -> (ground, top, under), arrays by [y][x] at STEP studs from (X0, Y0): the lowest surface over the floor's own, the highest, and the free room over the ground"""
import sys,json,numpy as np; from PIL import Image,ImageDraw
X0,Y0,X1,Y1,STEP=-120,-47,120,140,.5; W,H=int((X1-X0)/STEP),int((Y1-Y0)/STEP)
def points(l):
    d=np.load(f'/tmp/gp/{l}.npz'); J=json.load(open(f'/tmp/gp/{l}.json')); out=[]
    for p in J['pieces']:
        if p['kind']!='solid': continue
        n=p['name']; P=d[n+'_P'].reshape(-1,3,3).astype(float); U=d[n+'_UV'].reshape(-1,3,2).astype(float); T=np.asarray(Image.open(f'/tmp/gp/{n}.png').convert('RGB'))
        e=np.max([np.linalg.norm((P[:,i]-P[:,j]),axis=1) for i,j in ((0,1),(1,2),(0,2))],0); k=np.clip(np.ceil(e/(STEP*.8)),1,400).astype(int)
        for q in np.unique(k):
            m=k==q; a,b=np.meshgrid(np.arange(q+1)/q,np.arange(q+1)/q); g=a+b<=1.0001; w=np.stack([1-a[g]-b[g],a[g],b[g]],1)
            for c in np.array_split(np.where(m)[0],max(1,int(m.sum()*len(w)/3e6))):
                X=np.einsum('wk,nkc->nwc',w,P[c]).reshape(-1,3); u=np.einsum('wk,nkc->nwc',w,U[c]).reshape(-1,2)
                i=((X[:,0]-X0)/STEP).astype(int); j=((X[:,1]-Y0)/STEP).astype(int); ok=(i>=0)&(i<W)&(j>=0)&(j<H)&(X[:,0]>=X0)&(X[:,1]>=Y0)
                th=T.shape[0]; col=T[np.clip((u[:,1]%1.0001)*th,0,th-1).astype(int),np.clip((u[:,0]%1.0001)*th,0,th-1).astype(int)]
                out.append((j[ok]*W+i[ok],X[ok,2].astype('f4'),col[ok]))
    return [np.concatenate(q) for q in zip(*out)]
def heights(l,full=False):
    c,z,col=points(l); o=np.lexsort((z,c)); c,z,col=c[o],z[o],col[o]; top=np.full(W*H,np.nan); low=top.copy(); room=np.full(W*H,99.); C=np.zeros((W*H,3))
    top[c]=z; C[c]=col; r=c[::-1]; low[r]=z[::-1]                                                                              # last written wins: highest, lowest
    gap=np.diff(z); same=(c[1:]==c[:-1])&(gap>1.2); s=np.where(same)[0]; first={}                                              # the first free room over the ground
    for k in s[::-1]: first[c[k]]=(z[k],gap[k])
    for k,(a,b) in first.items(): low[k]=a; room[k]=b
    f=lambda a:a.reshape(H,W); return (f(low),f(top),f(room))+((C.reshape(H,W,3),) if full else ())
def chart(l,out):
    low,top,room,C=heights(l,True); g=np.nan_to_num(top); gy,gx=np.gradient(g,STEP); s=np.clip(1+.35*(gx-gy)/np.sqrt(1+gx*gx+gy*gy),.55,1.4)[...,None]; C=C/255; C=C/max(np.percentile(C,97),.05)*.8
    im=Image.fromarray((np.clip(C*s,0,1)**.8*255).astype('uint8')[::-1]).resize((W*2,H*2),Image.LANCZOS); D=ImageDraw.Draw(im); k=2/STEP
    for x in range(-100,121,20): D.line([((x-X0)*k,0),((x-X0)*k,H*2)],fill=(255,255,255) if x==0 else (150,150,150)); D.text(((x-X0)*k+2,2),str(x),fill=(255,255,0))
    for y in range(-40,141,20): D.line([(0,(Y1-y)*k),(W*2,(Y1-y)*k)],fill=(255,255,255) if y==0 else (150,150,150)); D.text((2,(Y1-y)*k+2),str(y),fill=(255,255,0))
    for x in range(-110,120,20):
        for y in range(-40,140,20): i,j=int((x-X0)/STEP),int((y-Y0)/STEP); D.text(((x-X0)*k,(Y1-y)*k-10),f'{low[j,i]:.0f}'+(f'/{room[j,i]:.0f}' if room[j,i]<99 else ''),fill=(120,255,255))
    im.save(f'{out}/{l}.png')
if __name__=='__main__':
    for l in (sys.argv[2] if len(sys.argv)>2 else 'ABCDEFGHJKLMNOPQ'): chart(l,sys.argv[1]); print(l,flush=True)
