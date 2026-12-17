import math, random
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import numpy as np
random.seed(7)
W,H,S = 960,540,2
def font(sz):
    for p in ["/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf","/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"]:
        try: return ImageFont.truetype(p, sz)
        except: pass
    return ImageFont.load_default()
INK=(233,227,217); WINE=(196,96,90); PLATE=(20,17,15); RULE=(47,40,34); FOG=(77,70,63)
def v(x,y,z): return np.array([x,y,z],float)
class Cam:
    def __init__(s,pos,at,fov=50):
        s.p=v(*pos); f=v(*at)-s.p; s.f=f/np.linalg.norm(f)
        r=np.cross(s.f,v(0,1,0)); s.r=r/np.linalg.norm(r); s.u=np.cross(s.r,s.f)
        s.k=(W*S/2)/math.tan(math.radians(fov/2))
    def __call__(s,p):
        d=np.asarray(p)-s.p; z=d@s.f
        return (W*S/2+(d@s.r)/z*s.k, H*S/2-(d@s.u)/z*s.k, z)
def sky(img,top,bot):
    a=np.linspace(0,1,H*S)[:,None]
    arr=(np.array(top)[None,None,:]*(1-a[...,None])+np.array(bot)[None,None,:]*a[...,None])
    arr=np.repeat(arr,W*S,axis=1).astype(np.uint8); img.paste(Image.fromarray(arr))
def ground(d,cam,col,y=0,ext=60):
    f=cam.f.copy(); f[1]=0; f/=np.linalg.norm(f)
    hy=cam(cam.p+f*5000+v(0,-cam.p[1],0))[1]
    d.rectangle([0,hy,W*S,H*S],fill=col)
def shade(c,k): return tuple(max(0,min(255,int(x*k))) for x in c)
def box(d,cam,c,size,col,rot=0.0):
    c=v(*c); hx,hy,hz=[x/2 for x in size]
    ca,sa=math.cos(rot),math.sin(rot)
    def P(x,y,z): return c+v(x*ca+z*sa,y,-x*sa+z*ca)
    faces=[((1,0,0),[(1,-1,-1),(1,1,-1),(1,1,1),(1,-1,1)],0.8),((-1,0,0),[(-1,-1,-1),(-1,-1,1),(-1,1,1),(-1,1,-1)],0.7),
           ((0,1,0),[(-1,1,-1),(-1,1,1),(1,1,1),(1,1,-1)],1.0),((0,0,1),[(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)],0.88),((0,0,-1),[(-1,-1,-1),(-1,1,-1),(1,1,-1),(1,-1,-1)],0.6)]
    out=[]
    for n,q,k in faces:
        nn=v(n[0]*ca+n[2]*sa,n[1],-n[0]*sa+n[2]*ca); ctr=c+nn*np.array([hx,hy,hz]).max()
        if nn@(cam.p-(c+v(nn[0]*hx,nn[1]*hy,nn[2]*hz)))<=0: continue
        pts=[cam(P(a*hx,b*hy,e*hz))[:2] for a,b,e in q]
        out.append((sum(cam(P(a*hx,b*hy,e*hz))[2] for a,b,e in q)/4,pts,shade(col,k)))
    for _,pts,cc in sorted(out,key=lambda t:-t[0]): d.polygon(pts,fill=cc)
def figure(d,cam,x,z,rot=0,col=(92,74,62),skin=(196,160,128),pose=None):
    ca,sa=math.cos(rot),math.sin(rot)
    def at(dx,dy,dz): return (x+dx*ca+dz*sa,dy,z-dx*sa+dz*ca)
    box(d,cam,at(-0.5,1,0),(0.9,2,0.9),shade(col,0.8),rot); box(d,cam,at(0.5,1,0),(0.9,2,0.9),shade(col,0.8),rot)
    box(d,cam,at(0,3,0),(2,2,1),col,rot); box(d,cam,at(-1.5,3,0),(0.9,2,0.9),col,rot); box(d,cam,at(1.5,3,0),(0.9,2,0.9),col,rot)
    box(d,cam,at(0,4.6,0),(1.1,1.2,1.1),skin,rot)
def grass(d,cam,rng,area,col1,col2,lay=None,n=2600):
    x0,x1,z0,z1=area; bl=[]
    for _ in range(n):
        x=rng.uniform(x0,x1); z=rng.uniform(z0,z1); h=rng.uniform(0.5,1.1)
        tilt=v(rng.uniform(-.15,.15),1,rng.uniform(-.15,.15))
        if lay:
            k=lay(x,z)
            if k>0: tilt=tilt*(1-k)+lay.dir*k*1.6; tilt[1]=max(tilt[1],0.15)
        tilt=tilt/np.linalg.norm(tilt)
        b=v(x,0,z); t=b+tilt*h
        pb=cam(b); pt=cam(t)
        if pb[2]<=0.5: continue
        c=tuple(int(a+(bb-a)*rng.random()) for a,bb in zip(col1,col2))
        bl.append((pb[2],pb,pt,c))
    for z,pb,pt,c in sorted(bl,key=lambda t:-t[0]):
        w=max(1,int(9*S/z)); d.line([pb[:2],pt[:2]],fill=c,width=w)
def label(img,title,sub):
    d=ImageDraw.Draw(img); f=font(30*S); f2=font(18*S)
    d.rectangle([0,0,W*S,62*S],fill=(20,17,15)); d.text((22*S,6*S),title,font=f,fill=INK); d.text((24*S,40*S),sub,font=f2,fill=(180,172,160))
def finish(img): return img.resize((W,H),Image.LANCZOS)
def overlay_poly(img,pts,col,alpha):
    lay=Image.new("RGBA",img.size,(0,0,0,0)); ImageDraw.Draw(lay).polygon(pts,fill=col+(int(255*alpha),)); img.alpha_composite(lay)
def resample(path,n):
    L=[0]
    for i in range(1,len(path)): L.append(L[-1]+np.linalg.norm(path[i]-path[i-1]))
    out=[];j=0
    for k in range(n):
        want=L[-1]*k/(n-1)
        while j<len(path)-2 and L[j+1]<want: j+=1
        sp=L[j+1]-L[j]; t=(want-L[j])/sp if sp>1e-6 else 0
        out.append(path[j]+(path[j+1]-path[j])*min(1,max(0,t)))
    return out,L[-1]

# ---------- panel 1: sword wind
def wind_panel(strength, title, sub, thrust=False):
    img=Image.new("RGBA",(W*S,H*S)); sky(img,(150,170,182),(214,206,186)); d=ImageDraw.Draw(img)
    cam=Cam((-9,7,-9),(1,3,6),55)
    ground(d,cam,(96,112,58))
    rng=random.Random(3)
    # blade path: tip and base sampled around the right shoulder, sweeping right->left in front
    sh=v(1.5,4.0,0.4); tips=[];bases=[]
    for i in range(14):
        a=math.radians(-70+150*i/13)
        if thrust:
            p=v(1.2,3.6,0.8+5.2*i/13); tips.append(p); bases.append(p-v(0,0,3.4)); continue
        dirv=v(math.cos(a),-0.45*math.sin(a)+0.15,0.9)*1.0; dirv/=np.linalg.norm(dirv)
        tips.append(sh+dirv*4.6); bases.append(sh+dirv*1.4)
    pts,arc=resample(tips,9); roots,_=resample(bases,9)
    lerp=lambda a,b:a+(b-a)*strength
    heading=v(0,0,1) if not thrust else (pts[-1]-pts[0])/np.linalg.norm(pts[-1]-pts[0])
    centre=sum(roots)/len(roots)
    width=lerp(.35,.95); travel=lerp(3,9); grow=lerp(1.15,1.6); alpha=lerp(.55,.3)
    edge=[p+(p-r)/np.linalg.norm(p-r)*width*0.6 for p,r in zip(pts,roots)]
    class Lay:
        dir=heading
        def __call__(s,x,z):
            # inside the swept band
            dz=z-centre[2]; dx=abs(x-centre[0])
            return 0.9 if -1<dz<travel+3 and dx<width*4+1.5 else 0
    grass(d,cam,rng,(-14,14,-2,30),(70,98,40),(128,150,70),Lay())
    figure(d,cam,0,0,0)
    # sword in end pose
    tp,bp=cam(tips[-1]),cam(bases[-1]); d.line([bp[:2],tp[:2]],fill=(200,200,205),width=int(5*S)); 
    hp=cam(bases[-1]-(tips[-1]-bases[-1])*0.25); d.line([hp[:2],bp[:2]],fill=(70,50,40),width=int(7*S))
    for u in ([0.12,0.45,0.8] if not thrust else [0.15,0.55,0.9]):
        spread=1+(grow-1)*u; shift=heading*travel*(1-(1-u)**2)
        fade=alpha+(1-alpha)*u**1.2
        n=len(edge)-1
        for i in range(n):
            a=centre+(edge[i]-centre)*spread+shift; b=centre+(edge[i+1]-centre)*spread+shift
            along=b-a; mid=(a+b)/2; rad=mid-(centre+shift); rad-=along/np.linalg.norm(along)*(rad@(along/np.linalg.norm(along)))
            rad = rad/np.linalg.norm(rad) if np.linalg.norm(rad)>1e-3 else np.cross(along,v(0,1,0))/np.linalg.norm(np.cross(along,v(0,1,0)))
            taper=math.sin(math.pi*(i+0.5)/n); w=max(.02,width*taper*spread)
            q=[a-rad*w/2,b-rad*w/2,b+rad*w/2,a+rad*w/2]
            pp=[cam(x)[:2] for x in q]
            overlay_poly(img,pp,INK,(1-fade)*0.75)
            # forcefield rim: brighter edge line
            lay=Image.new("RGBA",img.size,(0,0,0,0)); ImageDraw.Draw(lay).line([pp[2],pp[3]],fill=(255,255,255,int(255*(1-fade))),width=int(2*S)); img.alpha_composite(lay)
    label(img,title,sub); return finish(img)

# ---------- panel 2: blood
def blood_panel():
    img=Image.new("RGBA",(W*S,H*S)); sky(img,(150,170,182),(214,206,186)); d=ImageDraw.Draw(img)
    cam=Cam((13,6,-6),(0,2.6,3),46); ground(d,cam,(118,108,84))
    rng=random.Random(5)
    # packed earth path; a few tufts
    grass(d,cam,rng,(-12,12,8,30),(80,100,50),(120,140,70),None,900)
    figure(d,cam,0,-1.5,0,col=(70,72,90)); figure(d,cam,0,2.2,math.pi,col=(110,80,60))
    host=v(0,3.2,1.7); dirv=v(0,0,1); g=196*0.55
    BC=(122,18,24); dark=tuple(int(c*0.75) for c in BC)
    splats=[]; streaks=[]
    for k in range(12):
        vel=dirv*rng.uniform(9,18)+v(0,1,0)*rng.uniform(3,9)+v(1,0,0)*rng.uniform(-5,5)
        pos=host.copy(); path=[pos.copy()]; size=rng.uniform(.1,.22); t=0
        while pos[1]>0 and t<1.6:
            vel=vel-v(0,g,0)*(1/60); pos=pos+vel/60; path.append(pos.copy()); t+=1/60
        stop=rng.uniform(0.25,1.0)
        if k<8: splats.append((v(pos[0],0.01,pos[2]),size))
        else: streaks.append((path[:int(len(path)*stop)],size))
    for c,size in splats:
        r=0.45+(1.2-0.45)*min(1,size/0.22); r2=r*rng.uniform(.7,1.2)
        pts=[cam(c+v(math.cos(a)*r/2,0,math.sin(a)*r2/2))[:2] for a in np.linspace(0,2*math.pi,24)]
        d.polygon(pts,fill=dark)
    for path,size in streaks:
        for j in range(max(0,len(path)-6),len(path)-1):
            a,b=cam(path[j]),cam(path[j+1]); d.line([a[:2],b[:2]],fill=BC,width=max(2,int(size*S*90/a[2])))
        e=cam(path[-1]); rr=size*S*260/e[2]; d.ellipse([e[0]-rr,e[1]-rr,e[0]+rr,e[1]+rr],fill=BC)
    label(img,"Blood from a hit","8 drops on a heavy (12 on a finisher) thrown along the blow; splats stay 16 s, then fade")
    return finish(img)

# ---------- panel 3: wall crack
def crack_panel():
    img=Image.new("RGBA",(W*S,H*S)); sky(img,(150,170,182),(214,206,186)); d=ImageDraw.Draw(img)
    cam=Cam((9,5.5,-9),(0,3.5,4),50); ground(d,cam,(110,104,88))
    wallc=(150,138,120)
    box(d,cam,(0,5,6.5),(22,10,1.4),wallc)
    # stone courses
    for y in np.arange(1,10,1.2):
        a,b=cam(v(-11,y,5.79)),cam(v(11,y,5.79)); d.line([a[:2],b[:2]],fill=shade(wallc,0.85),width=S)
    rng=random.Random(11); P=v(0.3,4.0,5.78); n=v(0,0,-1); u=v(1,0,0); vv=v(0,1,0)
    dark=shade(wallc,0.3)
    dent=[cam(P+u*math.cos(a)*0.45+vv*math.sin(a)*0.45)[:2] for a in np.linspace(0,2*math.pi,20)]
    d.polygon(dent,fill=dark)
    rays=rng.randint(6,9)
    for r in range(rays):
        ang=(r+rng.random()*.6)/rays*2*math.pi; dirv=u*math.cos(ang)+vv*math.sin(ang)
        L=rng.uniform(1.4,3.2); at=P.copy(); wd=rng.uniform(.07,.15)
        for b in range(3):
            bend=math.radians(rng.uniform(-28,28)); dirv=dirv*math.cos(bend)+np.cross(n,dirv)*math.sin(bend); dirv/=np.linalg.norm(dirv)
            nx=at+dirv*L/3; w=wd*(1-b/3*0.7)
            a_,b_=cam(at),cam(nx); d.line([a_[:2],b_[:2]],fill=dark,width=max(2,int(w*S*700/a_[2])))
            at=nx
    # knocked body slumping against it
    figure(d,cam,-3.6,4.4,math.pi*0.85,col=(110,80,60))
    # chips + dust
    for i in range(8):
        p=P+v(rng.uniform(-1.2,1.2),rng.uniform(-1.5,0.8),-rng.uniform(.4,2.2)); c=cam(p); s=rng.uniform(.15,.4)*S*300/c[2]
        d.polygon([(c[0]-s,c[1]),(c[0],c[1]-s*.7),(c[0]+s*.8,c[1]+s*.2),(c[0]-s*.2,c[1]+s*.6)],fill=shade(wallc,0.9))
    lay=Image.new("RGBA",img.size,(0,0,0,0)); dl=ImageDraw.Draw(lay)
    for i in range(3):
        p=P+v(rng.uniform(-1,1),rng.uniform(-1,.5),-rng.uniform(.6,1.4)); c=cam(p); s=rng.uniform(1.2,2.6)*S*260/c[2]
        dl.ellipse([c[0]-s,c[1]-s,c[0]+s,c[1]+s],fill=FOG+(int(255*0.4),))
    img.alpha_composite(lay.filter(ImageFilter.GaussianBlur(8*S)))
    label(img,"Wall crack (stagger, knockdown or finisher)","Dark jagged rays in the wall's own colour, chips and dust; stays 14 s, then fades")
    return finish(img)

# ---------- panel 4: sacks
def sack(d,cam,p,col,mask=None):
    c=cam(p+v(0,0.68,0)); r=1.7/2*S*620/c[2]
    shapes=[("e",[c[0]-r,c[1]-r*0.85,c[0]+r,c[1]+r*0.85]),("p",[(c[0]-r*.35,c[1]-r*.7),(c[0]+r*.35,c[1]-r*.7),(c[0]+r*.2,c[1]-r*1.25),(c[0]-r*.2,c[1]-r*1.25)]),
            ("e",[c[0]-r*.3,c[1]-r*1.45,c[0]+r*.3,c[1]-r*1.1])]
    for t,s in shapes:
        for dd,cc in ((d,col),)+(((mask,255),) if mask else ()):
            (dd.ellipse if t=="e" else dd.polygon)(s,fill=cc)
    d.line([(c[0]-r*.3,c[1]-r*.85),(c[0]+r*.3,c[1]-r*.85)],fill=(214,190,140),width=int(4*S))
    return c,r
def badge(img,c,r,text):
    d=ImageDraw.Draw(img); f=font(22*S); tw=d.textlength(text,font=f)
    x0,y0=c[0]-tw/2-10*S,c[1]-r*1.45-46*S
    d.rounded_rectangle([x0,y0,x0+tw+20*S,y0+34*S],radius=4*S,fill=PLATE+(230,),outline=RULE,width=S); d.text((x0+10*S,y0+3*S),text,font=f,fill=INK)
def sack_panel():
    img=Image.new("RGBA",(W*S,H*S)); sky(img,(120,132,150),(196,182,160)); d=ImageDraw.Draw(img)
    cam=Cam((0,6,-12),(0,1.5,8),50); ground(d,cam,(98,110,62))
    rng=random.Random(2); grass(d,cam,rng,(-14,14,-3,30),(70,98,40),(118,140,66),None,1800)
    mask=Image.new("L",img.size,0); dm=ImageDraw.Draw(mask)
    far=[(v(-5,0,14),(184,146,98),"×2"),(v(6,0,18),(128,88,70),"×7")]
    for p,col,t in far:
        c,r=sack(d,cam,p,col); badge(img,c,r,t)
    p0=v(1.2,0,4); c,r=sack(d,cam,p0,(184,146,98),dm)
    # highlight: fill 0.88 transparent + outline
    m=np.array(mask); big=np.array(mask.filter(ImageFilter.MaxFilter(9)))
    lay=np.zeros((H*S,W*S,4),np.uint8); lay[big>0]=INK+(255,); lay[m>0]=INK+(int(255*.12),)
    img.alpha_composite(Image.fromarray(lay)); badge(img,c,r,"×5")
    figure(d,cam,-4.5,1.5,0.5,col=(70,72,90))
    label(img,"Sacks: outline on the nearest, counts nearby","Outline within 24 studs (wine red on a death pouch), counts within 40 studs, up to 6 sacks")
    return finish(img)

def death_panel():
    img=Image.new("RGBA",(W*S,H*S)); sky(img,(120,132,150),(196,182,160)); d=ImageDraw.Draw(img)
    cam=Cam((0,5,-11),(0,1.5,6),50); ground(d,cam,(98,110,62))
    rng=random.Random(4); grass(d,cam,rng,(-14,14,-3,30),(70,98,40),(118,140,66),None,1800)
    mask=Image.new("L",img.size,0); dm=ImageDraw.Draw(mask)
    c,r=sack(d,cam,v(0.5,0,4),(128,88,70),dm)
    m=np.array(mask); big=np.array(mask.filter(ImageFilter.MaxFilter(9)))
    lay=np.zeros((H*S,W*S,4),np.uint8); lay[big>0]=WINE+(255,); lay[m>0]=WINE+(int(255*.12),)
    img.alpha_composite(Image.fromarray(lay)); badge(img,c,r,"×11")
    label(img,"Death pouch","Same outline in wine red, so a fallen player's pouch reads apart from a dropped sack")
    return finish(img)

out="/tmp/strikeprev/"
wind_panel(0.0,"Sword wind: light swing","Thin pale crescent off the blade's arc, flies 3 studs, gone in 0.28 s; grass laid flat under it").convert("RGB").save(out+"wind-light.jpg",quality=90)
wind_panel(1.0,"Sword wind: heavy, skill or finisher","Wider crescent, flies 9 studs and spreads 1.6x over 0.5 s (three moments shown)").convert("RGB").save(out+"wind-heavy.jpg",quality=90)
wind_panel(0.6,"Sword wind: thrust","A straight gust along the stab instead of a crescent",thrust=True).convert("RGB").save(out+"wind-thrust.jpg",quality=90)
blood_panel().convert("RGB").save(out+"blood.jpg",quality=90)
crack_panel().convert("RGB").save(out+"wall-crack.jpg",quality=90)
sack_panel().convert("RGB").save(out+"sacks.jpg",quality=90)
death_panel().convert("RGB").save(out+"death-pouch.jpg",quality=90)
print("ok")
