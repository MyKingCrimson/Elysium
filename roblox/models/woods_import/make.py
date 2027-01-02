import json
W='/mnt/project-files/world-surfaces/woods-v2/';D='/mnt/project-files/world-surfaces/woods-v2/import/';import os;os.makedirs(D,exist_ok=True)
R=[];add=lambda *a:R.append(','.join(str(x) for x in a))
n=json.load(open(W+'elven-shapes/list.json'));f=json.load(open(W+'elven-shapes/far/list.json'));nm=f['near_middle'];mid={p['name']:p['middle'] for p in f['parts']}
pic=lambda s:{'Glow':'elven_atlas','Paint':'elven_atlas'}.get(s,s)
for p in n:add('elven-shapes-v1',p['name'],p['shape'],'near',pic(p['surface']),int(p['surface'] in('Glow','Paint','leaves_silver')),int(p['surface']=='Glow'),*p['size'],*nm[p['name']])
for p in f['parts']:s=p['surface'];add('elven-shapes-far-v1',p['name'],p['shape'],p['level'].lower(),pic(s),int(s in('Glow','Paint','leaves_silver')),int(s=='Glow'),*p['size'],*p['middle'])
d=json.load(open(W+'old-war-shapes/game/list.json'))['shapes']
for k,s in d.items():
    for p in s['parts']:q={'Paint':'war_atlas','Cloth':'war_cloth'}.get(p['surface'],p['surface']);add(s['file'],p['name'],k,p['level'],q,int(p['surface']!='Paint'),0,*p['size'],*p['middle'])
d=json.load(open(W+'vine-shapes/game/list.json'))['shapes']
for k,s in d.items():
    for p in s['parts']:add(s['file'],p['name'],k,p['level'],p['picture'].replace('-','_'),int(p['both_sides']),int(p['surface']=='Glow'),*p['size'],*p['middle'])
T=open('body.lua').read().replace('@@ROWS@@','\n'.join(R));open(D+'1-shelve-pieces.lua','w').write(T);print(len(R),len(T))
