"""clips.json and the skeleton -> DrakeClips.lua (+ DrakeClips1..n: the packed text), DrakeRig.lua, DrakeReach.lua in the repository."""
import json,numpy as np,sys,re,pathlib
import mkreach as X
K=X.K; SRC=str(pathlib.Path(__file__).resolve().parents[2])+'/src/'; SH=SRC+'shared/'; SV=SRC+'server/'
D=json.load(open(K.bake.OUT+'clips.json')); num=lambda x,d=2:(('%.*f'%(d,x)).rstrip('0').rstrip('.') or '0').replace('-0','0') if abs(x)<10**-d/2 else ('%.*f'%(d,x)).rstrip('0').rstrip('.')
B=K.bake.B; C=K.CC; SC=K.SC
MOST=190000; mods=[[]]; size=0; where={}
for m,t in D.items():
    where[m]=[]
    for i in range(0,len(t),60000):
        p=t[i:i+60000]
        if size+len(p)>MOST: mods.append([]); size=0
        mods[-1].append(p); size+=len(p); where[m].append((len(mods),len(mods[-1])))
for i,l in enumerate(mods): open(SH+f'DrakeClips{i+1}.lua','w').write(f'-- The Drake\'s movements, packed (part {i+1} of {len(mods)}). Made by tools/drake/mklua.py; do not edit. DrakeClips reads it.\nreturn {{\n'+''.join(f'\t"{p}",\n' for p in l)+'}\n')
paths={}
for m,c in K.CL.items():
    r=c['root']
    if r is not None and np.abs(r).max()>.3 and m not in('Fire','Cold','Death'):
        k=list(range(0,len(r),3)); k+= [len(r)-1] if k[-1]!=len(r)-1 else []; paths[m]=[r[i] for i in k]
def world(m,f,p): r=K.CL[m]['root'][f]; q=np.asarray(p)@X.C.T; c,s=np.cos(r[2]),np.sin(r[2]); return np.array([q[0]*c+q[2]*s-r[1],q[1],-q[0]*s+q[2]*c-r[0]])
arcs={}
def low(m,f):   # where the tail is low enough to touch somebody: its stretch nearest to him and the one at its tip; between them it arches over people
    p=[np.array(q) for q in X.lines(m,f)[1]]; q=np.concatenate([a+(b-a)*np.linspace(0,1,12)[:,None] for a,b in zip(p,p[1:])]); h=q[:,2]*K.SC; ok=h<max(5.5,h.min()+.4); w=np.flatnonzero(ok)
    cuts=np.flatnonzero(np.diff(w)>1); first=(w[0],w[cuts[0]] if len(cuts) else w[-1]); last=(w[cuts[-1]+1] if len(cuts) else w[0],w[-1]); return [q[i] for i in first+last]
for m in ('Sweep','SweepLeft'):
    st=round(K.W[m][0]*60); a,b=[round(q*60) for q in X.HIT[m]]; arc=[]
    for f in range(a,b+1,4): arc.append([v for p in low(m,f) for v in world(m,f-st,p)[[0,2]]])
    arcs[m]=((a-st)/60,(b-st)/60,arc)
s='''--!strict
-- Purpose: the feral Drake's movements as CreatureClips plays them: how long each is, where it carries him, where his tail passes in the sweep.
-- Dependencies: CreatureClips, DrakeClips1 to %d (the packed text). Made by tools/drake/mklua.py from the film; do not edit.
-- Public: Book, Frames[clip] (60 a second), Paths[clip] (every 3 pictures: studs ahead, studs to the left, radians to the left), Arcs[clip].
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any
local TEXT: { { string } } = {}
for i = 1, %d do TEXT[i] = require(ReplicatedStorage:WaitForChild("DrakeClips" .. i)) :: any end

local NAMES = { %s }

local DrakeClips = {}
DrakeClips.Book = CLIPS.open(NAMES, {
'''%(len(mods),len(mods),', '.join(f'"{q}"' for q in K.NM))
for m,l in where.items(): s+=f'\t{m} = {{ '+', '.join(f'TEXT[{i}][{j}]' for i,j in l)+' },\n'
s+='})\nDrakeClips.Frames = { '+', '.join(f'{m} = {len(c["q"])-1}' for m,c in K.CL.items())+' }\nDrakeClips.Paths = {\n'
for m,r in paths.items(): s+=f'\t{m} = {{ '+', '.join('{ '+', '.join((num(p[0]),num(p[1]),num(p[2],3)))+' }' for p in r)+' },\n'
s+='}\n-- the sweeps: seconds from which to which the tail passes, and there, evenly in time, x and z of the two stretches of it that are low enough to touch somebody (near him: from, to; at its tip: from, to), seen from where he stood\nDrakeClips.Arcs = {\n'
for m,(a,b,arc) in arcs.items(): s+='\t%s = { from = %s, to = %s, points = { %s } },\n'%(m,num(a),num(b),', '.join('{ '+', '.join(num(v,1) for v in p)+' }' for p in arc))
s+='}\n\nreturn DrakeClips\n'; open(SH+'DrakeClips.lua','w').write(s)
rb=lambda v:(C@np.asarray(v,float))*SC
j=B[K.bake.IX['Jaw']]; tip=rb(j['t'])-rb(j['h'])
s='''--!strict
-- Purpose: the feral Drake's skeleton: parent and pivot of every bone, studs from the spot on the ground under him, forward -Z; and a few places on it.
-- Dependencies: none. Made by tools/drake/mklua.py from the model; do not edit.
-- Public: Parts[name] = { parent, pivot }, Breathes[name] = how far it swells (studs), Mouth (seen from the bone Jaw, looking the way the breath goes), Ember.
local V = Vector3.new
local DrakeRig = {}
DrakeRig.Parts = {
'''
for q in B: s+=f'\t{q["n"]} = {{ '+(f'parent = "{q["p"]}", ' if q['p'] else '')+'pivot = V('+', '.join(num(v) for v in rb(q['h']))+') },\n'
s+='''} :: { [string]: { parent: string?, pivot: Vector3 } }
DrakeRig.Breathes = { LungL = V(-0.3, 0.05, 0), LungR = V(0.3, 0.05, 0), Belly = V(0, -0.28, 0), Throat = V(0, -0.12, -0.05) } :: { [string]: Vector3 }
DrakeRig.Mouth = CFrame.lookAt(V(%s), V(%s))
DrakeRig.Ember = Color3.fromRGB(38, 30, 30) -- the cracks in his chest and the eyes on his wings while nobody in him stirs

return DrakeRig
'''%(', '.join(num(v) for v in tip*.8),', '.join(num(v) for v in tip*2)); open(SH+'DrakeRig.lua','w').write(s)
import shutil; shutil.copy(K.bake.OUT+'DrakeReach.lua',SV+'DrakeReach.lua'); print(len(mods),'text modules',[sum(map(len,l)) for l in mods],'paths',list(paths))
