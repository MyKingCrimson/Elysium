import json
G=dict(Common='Steady Keen Hooded Bright Stern Sly Weary Proud Wary Grim Gentle'.split(),Fine='Glare Sleepless Mismatched Scarred Squint Teary'.split(),Superior='Starstruck Pinpoint Spiral Hollow Cross Ghost'.split(),Masterwork='Fierce Eclipse Lotus'.split(),Mythic='Crowned Voidstar'.split())
# people: skin, eyes, brow, marks
P=dict(Human=('#c79a6e','#7a6a3a','#3a2618',None),Dwarf=('#c58f6c','#4a5054','#7a3518','=brow'),Vampire=('#efe6dc','#b3221e','#1f1a1c',None),Werewolf=('#b07a52','#d8a028','#6b5a48','=brow'),HighElf=('#eadfd6','#8a6bb8','#948457',None),
 WoodElf=('#4b3c3a','#cfe3d6','#d8d6cf',None),Tiefling=('#a8514c','#f2c85c','#2a1c1c',None),Orc=('#7f8c62','#a8701e','#2a2a1c','#843228'),Aesir=('#cdb9a6','#5a7aa0','#8a8478',None),Vanir=('#a8b49a','#b7c25a','#4a5a3a',None))
def lum(h):
    f=lambda v:(v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4); a=[f(int(h[i:i+2],16)/255) for i in(1,3,5)]; return .2126*a[0]+.7152*a[1]+.0722*a[2]
def brow(b,skin):
    k=1
    while 1:
        c='#'+''.join('%02x'%round(int(b[i:i+2],16)*k) for i in(1,3,5)); x,y=sorted((lum(c),lum(skin)))
        if (y+.05)/(x+.05)>=1.45 or k<.3: return c
        k-=.05
tone=lambda skin:'deep' if lum(skin)<.115 else 'fair'
J=[];M={}
BRIGHT={'Fierce','Hollow','Eclipse','Voidstar','Lotus','Spiral','Starstruck','Cross'}
def bright(h): # the rarer eyes glow: the eye colour lifted to full strength
    v=[int(h[i:i+2],16) for i in(1,3,5)]; k=235/max(v); return '#'+''.join('%02x'%round(min(255,x*max(k,1))) for x in v)
def add(id,face,people,skin=None,extras=[],eyes=None):
    s,e,b,m=P[people]; s=skin or s; d={'Iris':bright(eyes or e) if face in BRIGHT else (eyes or e),'Brows':brow(b,s)}
    if m: d['Marks']=d['Brows'] if m=='=brow' else m
    J.append([id,face,people,d,tone(s),extras]); M[id]=dict(people=people,skin=s,face=face)
for f in sum(G.values(),[]): add('all_'+f,f,'Human')
PF=dict(Human=('Steady','Bright'),Dwarf=('Steady','Bright'),Vampire=('Sly','Proud'),Werewolf=('Keen','Gentle'),HighElf=('Hooded','Lotus'),WoodElf=('Gentle','Keen'),Tiefling=('Keen','Weary'),Orc=('Stern','Bright'),Aesir=('Weary','Wary'),Vanir=('Bright','Hooded'))
for p,(a,b) in PF.items(): add(f'p_{p}_1',a,p); add(f'p_{p}_2',b,p,skin='#7c5233' if p=='Human' else None)
E={'Freckles':('Human','Gentle','#e2b48f','#ffffff'),'CheekScar':('Orc','Stern',None,'#ffffff'),'LipScar':('Human','Grim','#a87650','#ffffff'),'NoseScar':('Human','Fierce','#7c5233','#ffffff'),'Bandage':('Human','Bright','#7c5233','#ffffff'),'EyeStripes':('Human','Proud','#a87650','#d8d4cc'),'WarPaint':('Orc','Fierce','#93a072','#ece2cc'),'Tear':('Aesir','Wary',None,'#3a3438'),'Runes':('HighElf','Proud',None,'#3a3438'),'NoseRing':('Vanir','Sly',None,'#d0a850'),'BrowRings':('Human','Keen','#f1d3b8','#d0a850'),'Mole':('Human','Hooded','#a87650','#ffffff')}
for x,(p,f,s,c) in E.items(): add('x_'+x,f,p,s,[[x,c]])
json.dump(J,open('jobs_full.json','w')); json.dump(M,open('meta.json','w'))

import re
lua=open('/tmp/hairwt/roblox/src/shared/RaceLookData.lua').read(); FIX=dict(gold='#c9a85c',iron='#5a5e62',gem='#8a6bb8',bead='#e8e2d0',inner='#c98a7a')
body=lua[lua.index('Races = {'):]; parts={}
for p in P:
    m=re.search(r'\n\t\t%s = \{'%p,body); seg=body[m.end():]; seg=seg[:seg.index('\n\t\t},')]
    dye=re.search(r'partDyes = \{\s*\{ name = "[^"]*", color = Color3.fromHex\("(#\w+)"\)',seg); L=[]
    for sl in re.split(r'slot = ',seg)[1:]:
        if 'anchor = "Waist"' in sl: continue
        first=re.split(r'shape = ',sl)[1]
        for n,ch,sz,of in re.findall(r'name = "(\w+)", channel = "(\w+)", size = \{([^}]*)\}, offset = \{([^}]*)\}',first): L.append([n,ch,eval('['+sz+']'),eval('['+of+']')])
    parts[p]=dict(dye=dye[1] if dye else '#888888',meshes=L)
json.dump(dict(parts=parts,fixed=FIX,brows={p:v[2] for p,v in P.items()}),open('parts.json','w'))
print({p:[m[0] for m in v['meshes']] for p,v in parts.items()})
