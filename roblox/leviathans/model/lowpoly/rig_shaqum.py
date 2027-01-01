"""python3 rig_shaqum.py   Shaqum's finer skeleton: out/shaqum -> out2/shaqum and LeviathanRigShaqum.lua. Shape and pictures stay as they are, only joints and weights are new.
A joint every ring and a half (was three). The repeated length (Middle) has a chain of its own, M00..M28, hanging on Root: one joint beyond each end, so the skin turns over three joints there too and
two lengths laid end to end meet exactly. Feelers nine joints (was five)."""
import json,numpy as np,shutil,glob; from PIL import Image; from scipy.ndimage import uniform_filter
SC=30.; RG=1.55*SC; ST=1.5*RG; J=json.load(open('/tmp/g/out/shaqum/bones.json')); H={b['n']:np.array(b['h'],float) for b in J['bones']}; PAR={b['n']:b['p'] for b in J['bones']}
NF,NM=20,26; A0=NF*ST; OUT='/tmp/g/out2/shaqum/'
front=[dict(n=f'S{i:02d}',p=f'S{i-1:02d}' if i else 'Root',h=[-i*ST,0.,0.]) for i in range(NF+2)]; mid=[dict(n=f'M{i:02d}',p=f'M{i-1:02d}' if i else 'Root',h=[-(A0+(i-1)*ST),0.,0.]) for i in range(NM+3)]
for n,h in H.items():
    if n.startswith('Foot'):
        k=2*int(n[5:])+1
        if k<NF: front.append(dict(n=n,p=f'S{k:02d}',h=h.tolist()))
        elif k<NF+NM: mid.append(dict(n=n,p=f'M{k-NF+1:02d}',h=h.tolist()))
THROAT=dict(at=-189.,size=(54.,81.,75.))                                  # the gullet ends open: a dark bulb closes it, on the neck, not on the head, or it breaks through when he bends
front.append(dict(n='Head',p='S00',h=[0.,0.,0.])); Z={p:dict(np.load(f'/tmp/g/out/shaqum/{p}.npz')) for p in ('Head','Front','Middle')}; FE={}
for i in range(1,6):                                                       # nine joints on the same line
    q=np.array([H[f'Feel{i}_{a}'] for a in range(1,6)]); z=Z['Head']; nm=list(map(str,z['bones'])); P=z['P'][((z['j']==nm.index(f'Feel{i}_5'))*z['w']).sum(1)>.9]; q=np.r_[q,P[np.linalg.norm(P-q[3],axis=1).argmax()][None]]
    L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]; t=np.linspace(0,1,80); f=[np.interp(t*L[-1],L,q[:,k]) for k in range(3)]; u=np.linspace(0,.92,9)*L[-1]; FE[i]=(q,L,u)
    front+=[dict(n=f'Feel{i}_{a+1}',p=f'Feel{i}_{a}' if a else 'Head',h=[float(np.interp(u[a],L,q[:,k])) for k in range(3)]) for a in range(9)]
front+=[dict(n=n,p=PAR[n],h=h.tolist()) for n,h in H.items() if n[:3] in ('Sic','Lip')]
def chain(s,lo,hi,base,c):
    """s in joints from the head; three joints share the skin"""
    i=int(np.clip(round(s),0,1e9)); g=s-i; d={i:.75-g*g,i-1:(.5-g)**2/2,i+1:(.5+g)**2/2}; o={}
    for k,w in d.items(): k=min(max(k,lo),hi); n=f'{c}{k-base:02d}'; o[n]=o.get(n,0)+w
    return o
for p,z in Z.items():
    nm=list(map(str,z['bones'])); out=[]
    for P,j,w in zip(z['P'],z['j'],z['w']):
        d={}; sp=0.; s=0.; fe={}
        for a,b in zip(j,w):
            if b<=0: continue
            n=nm[a]
            if n[0]=='S' and n[1].isdigit(): sp+=b; s+=b*int(n[1:])*2
            elif n.startswith('Feel'): fe[int(n[4])]=fe.get(int(n[4]),0)+b
            else: d[n]=d.get(n,0)+b
        for i,f in fe.items():
            q,L,u=FE[i]; best=(1e9,0)
            for k in range(len(q)-1): e=q[k+1]-q[k]; t=np.clip((P-q[k])@e/(e@e),0,1); g=np.linalg.norm(P-q[k]-e*t); best=min(best,(g,L[k]+t*(L[k+1]-L[k])))
            a=np.interp(best[1],u,range(9)); k=int(a); g=float(a-k); d[f'Feel{i}_{k+1}']=f*(1-g)
            if g>0: d[f'Feel{i}_{k+2}']=f*g
        if sp:
            for n,v in (chain(s/sp,NF-1,NF+NM+1,NF-1,'M') if p=='Middle' else chain(s/sp,0,NF+1,0,'S')).items(): d[n]=d.get(n,0)+v*sp
        if p=='Head' and P[0]<0 and np.hypot(P[1],P[2])<118 and d.get('Head',0)>.5:  # the inner wall of the lip goes down the neck: it bends with the neck
            q=float(np.clip(-P[0]/95,0,1)); q=q*q*(3-2*q)
            for n,v in chain(max(-P[0],0)/ST,0,NF+1,0,'S').items(): d[n]=d.get(n,0)+v*q*d['Head']
            d['Head']*=1-q
        out.append(d)
    if p=='Head':
        im=np.asarray(Image.open('/tmp/g/out/shaqum/Head.png').convert('L')).astype(float); im=uniform_filter(im,9); y,x=np.unravel_index(im[8:-8,8:-8].argmin(),im[8:-8,8:-8].shape); uv=((x+8.5)/im.shape[1],(y+8.5)/im.shape[0]); g=np.array([[np.cos(a)*np.cos(b),np.cos(a)*np.sin(b),np.sin(a)] for a in np.linspace(-np.pi/2,np.pi/2,8) for b in np.linspace(0,2*np.pi,15)]); P=g*THROAT['size']+[THROAT['at'],0,0]; k=np.arange(8*15).reshape(8,15); F=np.concatenate([np.stack([k[:-1,:-1],k[:-1,1:],k[1:,1:]],-1).reshape(-1,3),np.stack([k[:-1,:-1],k[1:,1:],k[1:,:-1]],-1).reshape(-1,3)]); n0=len(z['P'])
        z['P']=np.r_[z['P'],P]; z['N']=np.r_[z['N'],g]; z['UV']=np.r_[z['UV'],np.tile(uv,(len(P),1))]; z['F']=np.r_[z['F'],F+n0]; out+=[{'S02':1.} for _ in P]
    names=[b['n'] for b in (mid if p=='Middle' else front)]; use=sorted({n for d in out for n in sorted(d,key=d.get)[-4:]},key=names.index); ix={n:i for i,n in enumerate(use)}; j=np.zeros((len(out),4),int); w=np.zeros((len(out),4))
    for i,d in enumerate(out):
        for k,n in enumerate(sorted(d,key=d.get)[-4:][::-1]): j[i,k]=ix[n]; w[i,k]=d[n]
    if p=='Head':                                                              # two feelers ended blunt, as if cut off: their last two joints run out into a point
        z=dict(z); P=z['P']=z['P'].copy(); HH={b['n']:np.array(b['h']) for b in front}
        for i in (3,5):
            a,e=HH[f'Feel{i}_7'],HH[f'Feel{i}_9']; L_=np.linalg.norm(e-a); t_=(e-a)/L_; on=sum(((j==k)*w).sum(1) for k,n in enumerate(use) if n in (f'Feel{i}_7',f'Feel{i}_8',f'Feel{i}_9'))>.5; r_=(P[on]-a)@t_; c=a+r_[:,None]*t_; thin=np.interp(r_/L_,[0,.5,.95],[1,.7,.22])[:,None]; P[on]=c+(P[on]-c)*thin+t_*(np.clip(r_/L_-.8,0,.3)*40)[:,None]
    w/=w.sum(1,keepdims=True); np.savez(OUT+p+'.npz',P=z['P'],N=z['N'],UV=z['UV'],F=z['F'],j=j,w=w,bones=np.array(use)); print(p,len(use),'bones')
    for f in glob.glob(f'/tmp/g/out/shaqum/{p}*.png')+glob.glob(f'/tmp/g/out/shaqum/{p}_lin.npy'): shutil.copy(f,OUT)
def order(B):
    B={b['n']:b for b in B}; o=[n for n in B if n[1:].isdigit()]
    while len(o)<len(B): o+=[n for n in B if n not in o and B[n]['p'] in o]
    return [B[n] for n in o]
front,mid=order(front),order(mid); json.dump(dict(bones=front+mid,spine=[i*ST for i in range(NF+2)],pieces={p:J['pieces'][p] for p in Z},tracks=[[b['n'] for b in front],[b['n'] for b in mid]],step=ST,front=NF,middle=NM),open(OUT+'bones.json','w'))
r=lambda h:'{ %g, %g, %g }'%(round(-h[1],2)+0.,round(h[2],2)+0.,round(-h[0],2)+0.)
def lua(B): ix={b['n']:i+1 for i,b in enumerate(B)}; assert all(ix.get(b['p'],0)<ix[b['n']] for b in B); return '{\n\tnames = { '+', '.join(f'"{b["n"]}"' for b in B)+' },\n\tparent = { '+', '.join(str(ix.get(b['p'],0)) for b in B)+' },\n\trest = { '+', '.join(r(b['h']) for b in B)+' },\n}'
open('/home/user/Elysium/roblox/leviathans/LeviathanRigShaqum.lua','w').write('--!strict\n-- Purpose: Shaqum\'s joints at rest, written by model/lowpoly/rig_shaqum.py (do not edit). Read by LeviathanLivingShaqum.\n-- rest: right, up, back in studs. front: head and first length, S joints first. middle: the length laid down again and again, M joints first, one joint beyond each end.\nlocal front = '+lua(front)+'\nlocal middle = '+lua(mid)+f'\nreturn {{\n\ttracks = {{ front, middle, middle, middle, middle }},\n\tstep = {ST:g}, -- studs between two joints\n\tfront = {NF}, middle = {NM}, -- joints to the end of each\n}}\n')
print(len(front),len(mid))
