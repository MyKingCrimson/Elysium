import json
from PIL import Image,ImageDraw,ImageFont
from jobs import G,PF,E
f=lambda s:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf',s)
C=dict(Common='#e8dcc4',Fine='#7fb893',Superior='#86a0cc',Masterwork='#cf7a72',Mythic='#d3a548'); BG='#1b1714'; O='full/'
def im(p,t): return Image.open(O+p).convert('RGB').resize((t,t),Image.LANCZOS)
NAME=dict(HighElf='High Elf',WoodElf='Swampborn Elf'); T=330; g=10
# 1 every face
rows=[]
for k,v in G.items(): rows+= [(k if i==0 else None,v[i:i+6]) for i in range(0,len(v),6)]
W=Image.new('RGB',(6*(T+g)+g,96+len(rows)*(T+40)+sum(40 for r in rows if r[0])+10),BG); d=ImageDraw.Draw(W); d.text((14,22),'Every face in the new look',fill='#e8dcc4',font=f(38)); y=92
for k,v in rows:
    if k: d.text((14,y+4),k,fill=C[k],font=f(24)); y+=40
    for i,n in enumerate(v): W.paste(im(f'all_{n}.png',T),(g+i*(T+g),y)); d.text((g+i*(T+g)+4,y+T+5),n,fill='#e8dcc4',font=f(20))
    y+=T+40
W.save('faces-05-all-faces.jpg',quality=90)
# 2 from 20 studs, no names
A=sum(G.values(),[]); T2=300; W=Image.new('RGB',(7*(T2+6)+6,4*(T2+36)+90),BG); d=ImageDraw.Draw(W); d.text((14,20),'All 28 from 20 studs away, enlarged three times',fill='#e8dcc4',font=f(34))
for i,n in enumerate(A): x,y=6+i%7*(T2+6),84+i//7*(T2+36); W.paste(im(f'all_{n}_far.png',T2),(x,y)); d.text((x+4,y+T2+4),str(i+1),fill='#a39680',font=f(20))
W.save('faces-06-from-20-studs.jpg',quality=92)
# 3 peoples and extras
T=360; W=Image.new('RGB',(5*(T+g)+g,96+4*(T+40)+110+2*(300+44)+10),BG); d=ImageDraw.Draw(W); d.text((14,22),'The ten peoples, each on two of its faces',fill='#e8dcc4',font=f(38)); P=list(PF)
for q in range(2):
    for i,p in enumerate(P[q*5:q*5+5]):
        for k in(0,1): x,y=g+i*(T+g),96+(q*2+k)*(T+40); W.paste(im(f'p_{p}_{k+1}.png',T),(x,y)); d.text((x+4,y+T+5),NAME.get(p,p)+' · '+PF[p][k],fill='#e8dcc4',font=f(19))
y=96+4*(T+40)+20; d.text((14,y),'The twelve extras a player can pick',fill='#e8dcc4',font=f(38)); y+=70; L=dict(CheekScar='Cheek scar',LipScar='Lip scar',NoseScar='Nose scar',EyeStripes='Eye stripes',WarPaint='War paint',Tear='Tear tattoo',Runes='Cheek runes',NoseRing='Nose ring',BrowRings='Brow rings',Mole='Beauty mark')
for i,k in enumerate(E): x,yy=g+i%6*(300+8),y+i//6*344; W.paste(im(f'x_{k}.png',300),(x,yy)); d.text((x+4,yy+304),L.get(k,k),fill='#e8dcc4',font=f(19))
W.save('faces-07-peoples-and-extras.jpg',quality=90)
