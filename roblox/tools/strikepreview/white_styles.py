# Plain-white strike styles A/B/C over a game frame (offline preview, PIL)
import math, random, glob
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
BGF=glob.glob('/tmp/claude-tool-results/74eba526-a906-581b-91c7-b25762f5ab51/*kqywtu*')[0]
W,H=960,500
WHITE=(250,248,243)
def font(sz,b=False): return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf'%('-Bold' if b else ''),sz)
def hexc(h): h=h.lstrip('#'); return tuple(int(h[i:i+2],16) for i in (0,2,4))

def proj(p):
    cam=np.array([0,6,13.]); f=p-cam
    fwd=np.array([0,4,0])-cam; fwd/=np.linalg.norm(fwd); r=np.cross(fwd,[0,1,0]); r/=np.linalg.norm(r); u=np.cross(r,fwd)
    z=f.dot(fwd); return np.array([470+f.dot(r)/z*780, 250-f.dot(u)/z*780])
def swing(kind, n=40):
    piv=np.array([1.6,3.7,0.]); ax=np.array([0.25,-0.45,1]); deg=(-10,150); r0,r1=1.2,4.2
    if kind=='heavy': ax=np.array([0.55,0.15,1]); deg=(-20,175)
    if kind=='finisher': ax=np.array([0.05,0.1,1.0]); deg=(-60,250); r1=5.0
    ax=ax/np.linalg.norm(ax); start=np.array([0.2,1,0.1]); start-=ax*start.dot(ax); start/=np.linalg.norm(start)
    out=[]
    for i in range(n):
        t=i/(n-1); a=math.radians(deg[0]+(deg[1]-deg[0])*(t*t*(3-2*t)))
        v=start*math.cos(a)+np.cross(ax,start)*math.sin(a)+ax*ax.dot(start)*(1-math.cos(a))
        out.append((proj(piv+v*r0), proj(piv+v*r1)))
    return out
class Band:
    def __init__(s, sw): s.inn=np.array([a for a,b in sw]); s.out=np.array([b for a,b in sw]); s.n=len(sw)
    def pt(s, u, t):  # u 0 tail..1 head, t 0 inner..1 outer (can exceed)
        x=u*(s.n-1); i=min(int(x), s.n-2); f=x-i
        a=s.inn[i]*(1-f)+s.inn[i+1]*f; b=s.out[i]*(1-f)+s.out[i+1]*f
        return tuple(a+(b-a)*t)
def strip(B, u0, u1, lo, hi, steps=60):
    """polygon between t=lo(u) and t=hi(u) for u in [u0,u1]; lo/hi are functions of normalised u"""
    us=np.linspace(u0,u1,steps); top=[B.pt(u,hi((u-u0)/max(1e-6,u1-u0))) for u in us]; bot=[B.pt(u,lo((u-u0)/max(1e-6,u1-u0))) for u in us]
    return top+bot[::-1]
def style_A(d,B,col,head=1.0,age=0.0):
    # clean sharp crescent: razor outer edge, belly toward the head, both ends to a point
    w=lambda v: 0.62*head*math.sin(math.pi*min(1,v*1.15))**0.8*(v**0.6)
    d.polygon(strip(B,0.05+age*0.8,1,lambda v:1.06-w(v),lambda v:1.06+0.02*v),fill=col+(255,))
def style_B(d,B,col,head=1.0,age=0.0,rnd=None):
    rnd=rnd or random.Random(4)
    # brush stroke: a main body + 5 strands of different length/opacity, tail erodes in bites
    for k in range(6):
        lo=0.35+k*0.12; hi=lo+0.09+0.05*rnd.random(); start=0.02+rnd.uniform(0,0.35)+age*(0.6+0.3*rnd.random())
        op=int(255*(0.55+0.45*rnd.random()))
        if start<0.98:
            d.polygon(strip(B,start,1,lambda v,lo=lo:1.0+(lo-1.0)*head*v**0.5,lambda v,hi=hi:1.0+(hi-1.0)*head*v**0.5 if False else 1.0+(hi-1.0)*head*v**0.5),fill=col+(op,))
    # razor leading edge
    d.polygon(strip(B,0.1+age,1,lambda v:1.04-0.05*head*v,lambda v:1.06+0.01*v),fill=col+(255,))
    # eroded tail bites
    for i in range(7):
        u=0.1+age+rnd.uniform(0,0.35)
        if u<0.95:
            x,y=B.pt(u,rnd.uniform(0.7,1.0)); r=rnd.uniform(2,5); d.ellipse([x-r,y-r,x+r,y+r],fill=col+(int(255*rnd.uniform(.4,.9)),))
def style_C(d,B,col,head=1.0,age=0.0):
    # layered wind: 4 thin overlapping arcs at different radii and lengths
    for k,(t,len_,op) in enumerate([(1.08,0.85,255),(0.95,0.65,190),(0.84,0.5,140),(1.18,0.4,110)]):
        u0=1-len_+age*0.8
        if u0<0.98:
            th=0.035*head*(1.6 if k==0 else 1)
            d.polygon(strip(B,u0,1,lambda v,t=t,th=th:t-th*v,lambda v,t=t,th=th:t+th*v),fill=col+(op,))
def smear(d,B,col):
    # one-frame smear at the fastest point (middle of the swing)
    d.polygon(strip(B,0.45,0.62,lambda v:0.2,lambda v:1.0),fill=col+(30,))
def burst(d,c,col,r=34,rnd=None):
    rnd=rnd or random.Random(2); x,y=c
    for i in range(8):
        a=i*math.pi/4+rnd.uniform(-.12,.12); L=r*(1 if i%2 else .6)
        d.polygon([(x+math.cos(a)*L,y+math.sin(a)*L),(x+math.cos(a+.13)*r*.16,y+math.sin(a+.13)*r*.16),(x+math.cos(a-.13)*r*.16,y+math.sin(a-.13)*r*.16)],fill=col+(255,))
    d.ellipse([x-r*.22,y-r*.22,x+r*.22,y+r*.22],fill=col+(255,))
def bg(kind='grass'):
    im=Image.open(BGF).convert('RGB'); im=im.crop((0,40,im.width,im.height)).resize((W,H))
    a=np.asarray(im).astype(np.float32)
    if kind=='snow': g=a.mean(2,keepdims=True).repeat(3,2); a=g*0.35+235*0.65
    if kind=='bright': a=a*0.6+np.array([238,232,222])*0.45
    if kind=='night': a=a*np.array([0.22,0.22,0.32])
    return Image.fromarray(np.clip(a,0,255).astype(np.uint8))
def frame(style, kind='light', ground='grass', col=WHITE, label='', note='', age=0.0, extra=None, hit=True, sm=True):
    im=bg(ground).convert('RGBA'); ov=Image.new('RGBA',im.size,(0,0,0,0)); d=ImageDraw.Draw(ov)
    B=Band(swing('heavy' if kind in('heavy',) else 'finisher' if kind=='finisher' else 'light'))
    head=1.35 if kind in ('heavy','finisher') else 0.8
    if kind=='thrust':
        c=np.array([300,270]); e=np.array([720,230]); dv=(e-c)/np.linalg.norm(e-c); nv=np.array([-dv[1],dv[0]])
        for k,(off,ln,op) in enumerate([(0,1,255),(14,.7,160),(-14,.6,140)]):
            p0=c+(e-c)*(1-ln)+nv*off; d.polygon([tuple(p0),tuple(e+nv*off+nv*5),tuple(e+dv*30+nv*off),tuple(e+nv*off-nv*5)],fill=col+(op,))
        if hit: burst(d,tuple(e+dv*30),col,30)
    else:
        if sm and age==0: smear(d,B,col)
        if ground in ('snow','bright'):
            Bs=Band([(a+np.array([3,4]),b+np.array([3,4])) for a,b in zip(B.inn,B.out)]); style_B(d,Bs,(77,70,63),head,age)
        if style=='A': style_A(d,B,col,head,age)
        if style=='B': style_B(d,B,col,head,age)
        if style=='C': style_C(d,B,col,head,age)
        # faint second stroke behind
        B2=Band([(a+np.array([10,14]),b+np.array([10,14])) for a,b in zip(B.inn,B.out)])
        style_C(d,B2,col,0.6,min(1,age+0.3)) if style!='C' else None
        if hit: burst(d,B.pt(0.98,1.0),col,40 if head>1 else 30)
        if kind=='finisher':
            for i in range(5):
                x=380+i*34; d.polygon([(x,420),(x+3,300-i*9),(x+6,420)],fill=col+(80,))
    if extra: extra(d,B)
    out=Image.alpha_composite(im,ov).convert('RGB'); dd=ImageDraw.Draw(out)
    dd.rectangle([0,H-62,W,H],fill=(20,17,15)); dd.text((14,H-58),label,fill=(233,227,217),font=font(24,True)); dd.text((14,H-28),note,fill=(167,159,148),font=font(18))
    return out
def sheet(panels, path, cols=3):
    rows=(len(panels)+cols-1)//cols; S=Image.new('RGB',(cols*(W+10)+10,rows*(H+10)+10),(20,17,15))
    for i,p in enumerate(panels): S.paste(p,(10+(i%cols)*(W+10),10+(i//cols)*(H+10)))
    S=S.resize((S.width*3//5,S.height*3//5),Image.LANCZOS); S.save(path,quality=88)

def halo(style, school, edge):
    def ex(d,B):
        pass
    return ex
def variant(style, kind, school_hex, edge, motif, label, note, skill=None, perk=None, ground='grass'):
    col=hexc(school_hex) if school_hex else None
    im=bg(ground).convert('RGBA'); ov=Image.new('RGBA',im.size,(0,0,0,0)); d=ImageDraw.Draw(ov)
    B=Band(swing(kind)); head=1.35 if kind=='heavy' else 0.8; rnd=random.Random(7)
    if col:
        # school colour round the white core, with its own edge shape
        us=np.linspace(0.08,1,70); outer=[]; 
        for u in us:
            j=0
            if edge=='flame': j=0.10*max(0,math.sin(u*40))**3*u
            if edge=='wave': j=0.05*math.sin(u*26)*u
            if edge=='jag': j=0.09*(1 if int(u*30)%2 else -0.3)*u
            if edge=='drip': j=0
            outer.append(B.pt(u,1.12+j))
        inner=[B.pt(u,1.0-0.75*head*u**0.6) for u in us]
        d.polygon(outer+inner[::-1],fill=col+(235,))
    if skill=='double':
        B2=Band([(a+np.array([-8,22]),b+np.array([-8,22])) for a,b in zip(B.inn,B.out)]); style_B(d,B2,WHITE,head*0.6)
    if skill=='cross':
        B2=Band([(np.array([940-a[0],a[1]]),np.array([940-b[0],b[1]])) for a,b in zip(B.inn,B.out)]); style_B(d,B2,WHITE,head*0.7)
    style_B(d,B,WHITE,head)
    hx,hy=B.pt(0.98,1.0)
    burst(d,(hx,hy),WHITE,34)
    if col and motif:
        for i in range(12):
            u=rnd.uniform(0.3,1); x,y=B.pt(u,rnd.uniform(0.9,1.25))
            if motif=='embers': r=rnd.uniform(2,4); d.ellipse([x-r,y-r-rnd.uniform(0,20),x+r,y+r-rnd.uniform(0,20)+2*r],fill=col+(240,))
            if motif=='spray' and i<9: d.line([(x,y),(x+rnd.uniform(-18,18),y-rnd.uniform(8,20))],fill=col+(230,),width=2)
            if motif=='forks' and i<3:
                px,py=x,y
                for k in range(5): nx,ny=px+rnd.uniform(-14,14),py+rnd.uniform(-14,4); d.line([(px,py),(nx,ny)],fill=WHITE+(255,),width=2); d.line([(px,py),(nx,ny)],fill=col+(200,),width=5) if k==0 else None; px,py=nx,ny
            if motif=='drops' and i<6: r=rnd.uniform(2.5,4.5); yy=y+rnd.uniform(6,26); d.ellipse([x-r,yy-r,x+r,yy+r*1.6],fill=col+(240,))
            if motif=='glints' and i<2:
                cx,cy=x,y; s_=11; d.polygon([(cx,cy-s_),(cx+2,cy-2),(cx+s_,cy),(cx+2,cy+2),(cx,cy+s_),(cx-2,cy+2),(cx-s_,cy),(cx-2,cy-2)],fill=col+(255,))
    if perk=='edge':
        x,y=B.pt(1.0,1.06); d.polygon([(x,y-14),(x+3,y),(x,y+14),(x-3,y)],fill=hexc('#E9E3D9')+(255,)); d.ellipse([x-5,y-5,x+5,y+5],outline=WHITE+(255,),width=2)
    out=Image.alpha_composite(im,ov).convert('RGB'); dd=ImageDraw.Draw(out)
    dd.rectangle([0,H-62,W,H],fill=(20,17,15)); dd.text((14,H-58),label,fill=(233,227,217),font=font(24,True)); dd.text((14,H-28),note,fill=(167,159,148),font=font(18))
    return out
P='/mnt/project-files/effects-preview/'
sheet([frame('A',label='A  Clean crescent',note='one sharp white crescent, razor outer edge, point at both ends'),
       frame('B',label='B  Brush stroke',note='razor edge + 5 strands of different length, tail eats away'),
       frame('C',label='C  Layered wind',note='3-4 thin overlapping arcs at different radii')], P+'strike-white-1-styles.jpg')
sheet([frame('B','light',label='Light',note='brush style B, smear at the fastest point, faint second stroke'),
       frame('B','heavy',label='Heavy',note='wider head, longer stay'),
       frame('B','thrust',label='Thrust',note='three straight white strands to a point'),
       frame('B','finisher',label='Finisher',note='full turn + dust column'),
       frame('B','heavy',label='Hit burst (contact frame)',note='flat 8-spike star + core, white, no cones',sm=False),
       frame('B','light',label='Dissolving',note='tail eats away first',age=0.45,hit=False,sm=False)], P+'strike-white-2-moves.jpg')
sheet([variant('B','light','#D9934A','flame','embers','Magic: fire','alarm-orange round the white, flame-tongue edge, embers'),
       variant('B','light','#8FB0D6','wave','spray','Magic: sea','tide blue round the white, wave edge, spray'),
       variant('B','light','#B8B4E8','jag','forks','Magic: storm','pale storm violet, jagged edge, white forks'),
       variant('B','light','#A8514C','drip','drops','Magic: blood','wine round the white, a few dark drops'),
       variant('B','light','#C2A059',None,'glints','Magic: holy (earned only)','gold round the white, two glints'),
       variant('B','light',None,None,None,'Skill: double cut','stays white: a second stroke just behind',skill='double'),
       variant('B','light',None,None,None,'Skill: cross cut','stays white: two strokes crossing',skill='cross'),
       variant('B','light',None,None,None,'Perk: keen edge','one small accent: a glint on the head',perk='edge')], P+'strike-white-3-variants.jpg', cols=4)
sheet([frame('B','heavy','snow',label='On snow',note='white on white: a thin fog-grey shadow keeps the shape'),
       frame('B','heavy','bright',label='Bright sky',note='same fog-grey shadow'),
       frame('B','heavy','grass',label='Grass',note=''),
       frame('B','heavy','night',label='Night',note='')], P+'strike-white-4-grounds.jpg', cols=4)
