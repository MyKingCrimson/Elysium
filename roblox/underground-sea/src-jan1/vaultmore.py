"""python3 vaultmore.py (after vault.py): what the game must know to keep colonies whole, read off the finished shapes (/tmp/f/vault.pkl) and written into BelowVaultData.lua: relief (how deep the rock hangs, a letter a cell), marks (eight lit places a colony), boxes (the middle and the size of each quarter)"""
import pickle,re,os,numpy as np
H=os.path.dirname(os.path.abspath(__file__))+'/../'; A=pickle.load(open('/tmp/f/vault.pkl','rb')); s=open(H+'BelowVaultData.lua').read(); s=re.sub(r'\n\t\t(relief|marks|boxes) = .*','',s); CELL,WIDE,DEEP=84,62,44
for n in 'ABC':
    P=[A[k] for k in sorted(A) if k.startswith(f'Vault{n}_P')]; hang=np.zeros((DEEP,WIDE)); cnt=np.zeros((DEEP,WIDE)); marks=[]
    for V,F,C in P:
        V=np.asarray(V); C=np.asarray(C); i=np.floor(V[:,0]/CELL+WIDE/2).astype(int).clip(0,WIDE-1); j=np.floor(-V[:,1]/CELL+DEEP/2).astype(int).clip(0,DEEP-1); np.add.at(hang,(j,i),-V[:,2]); np.add.at(cnt,(j,i),1)
        l=C.max(1); q=V[l>np.quantile(l,.6)]; w=[q[np.argmax(l[l>np.quantile(l,.6)])]]
        while len(w)<8: d=np.min([np.linalg.norm(q-a,axis=1) for a in w],0); w.append(q[d.argmax()])
        marks.append('{ '+', '.join(f'{round(a[0])}, {round(a[2])-12}, {round(-a[1])}' for a in w)+' }')
    d=np.where(cnt>0,(hang/np.maximum(cnt,1)/25).round().clip(1,40),0).astype(int); rows=''.join(chr(48+v) for v in d.ravel()); assert '\\' not in rows and '"' not in rows
    box=[]
    for k in range(4): V=np.asarray(A[f'Vault{n}_F{k+1:02d}'][0]); a,b=V.min(0),V.max(0); c=(a+b)/2; z=b-a; box.append('{ '+', '.join(str(round(x)) for x in(c[0],c[2],-c[1],z[0],z[2],z[1]))+' }')
    a=s.index(f'name = "{n}",')+len(f'name = "{n}",'); s=s[:a]+f'\n\t\trelief = {{ cell = {CELL}, wide = {WIDE}, deep = {DEEP}, rows = "{rows}" }},\n\t\tmarks = {{ {", ".join(marks)} }},\n\t\tboxes = {{ {", ".join(box)} }},'+s[a:]
s=s.replace('from the field\'s middle on the roof.\nreturn','from the field\'s middle on the roof.\n-- relief, marks, boxes: src-jan1/vaultmore.py.\nreturn') if 'vaultmore' not in s else s; open(H+'BelowVaultData.lua','w').write(s); print(len(s))
