"""What SeaAnimalWater (the game's own code) lets loose round a living animal, worked out outside Roblox and painted over a finished still.
run(luau,job,level=3) -> dict(rec=the living record, soup=[particles at the last moment]); paint(image,found,cam,look,lens,tones,near,far,hidden) lays them into the picture"""
import json,os,re,subprocess,tempfile,numpy as np
import living; DIVE=living.DIVE
MAIN=r'''
CF_X = true
local cache, LIB = {}, {}
need_ = function(n) if LIB[n] then return LIB[n] end if cache[n] == nil then cache[n] = MODS[n]({ Parent = { WaitForChild = function(_, k) return k end } }, need_) end return cache[n] end
game = { GetService = function() return { WaitForChild = function(_, k) return k end, FindFirstChild = function() return nil end } end }
local hex = Color3.fromHex
local theme = { Color = {}, Sea = { foam = hex("#E8F0EE") } } THEME(theme, hex)
LIB.ElysiumTheme, LIB.QualityService, LIB.Sea = theme, { GetLevel = function() return J.level end }, { level = function() return J.top end, height = function() return J.top end, region = function() return "orchard" end }
NumberSequenceKeypoint = { new = function(a, b, c) return { a, b, c or 0 } end }
local function at_(a) local c = rawget(a, 'd').WorldCFrame return if c then c.Position else a.WorldPosition end
NumberSequence = { new = function(a, b) if type(a) == "table" then return a end return { { 0, a }, { 1, b or a } } end }
NumberRange = { new = function(a, b) return { a, b or a } end }
ColorSequence = { new = function(c) return c end }
local ids, FRAME = {}, 0
local function num(...) local t = { ... } for i, x in t do t[i] = string.format("%.4f", x) end return table.concat(t, " ") end
getmetatable(make("Folder", "x")).m.Emit = function(e, n) local p = at_(e.Parent) local c = rawget(e.Parent, "d").WorldCFrame local l = c and c.LookVector or Vector3.new(0, 1, 0) print("E", FRAME, ids[e], n, num(p.X, p.Y, p.Z, l.X, l.Y, l.Z)) end
local Living, Animal, Water = need_("SeaAnimalLiving"), need_("SeaAnimal"), need_("SeaAnimalWater")
local p = {} for i = 1, #J.road, 3 do p[#p + 1] = Vector3.new(J.road[i], J.road[i + 1], J.road[i + 2]) end
local road = Living.road(p, true) road.open = J.open road.top = function() return J.top end
local life = Living.new(J.kind, J.seed, J.size)
local parent = make("Folder", "Wet")
local w = Water.new(J.kind, J.size, parent)
local function seq(s) local t = {} for _, k in s do t[#t + 1] = num(k[1], k[2]) end return table.concat(t, " ") end
for name, e in w do if type(e) == "table" and rawget(e, "d") and e.ClassName == "ParticleEmitter" then ids[e] = name
	local d = rawget(e, "d") local a = d.Acceleration or Vector3.zero
	print("K", name, num(e.Color.R, e.Color.G, e.Color.B, e.Lifetime[1], e.Lifetime[2], e.Speed[1], e.Speed[2], e.SpreadAngle.X, d.Drag or 0, a.X, a.Y, a.Z), "|", seq(e.Size), "|", seq(e.Transparency), "|", if rawget(e, "d").Orientation then "flat" else "-", "|", num(if type(e.Size[1]) == "table" and e.Size[1][2] > 0 then e.Size[1][3] / e.Size[1][2] else 0)) end end
local eye = J.eye and Vector3.new(J.eye[1], J.eye[2], J.eye[3]) or nil
for f = 0, J.n - 1 do
	FRAME = f
	local t = J.start + f / 60
	local act = J.act and t - J.act or nil
	if act and (act <= 0 or act >= Animal.seconds(J.kind)) then act = nil end
	life.due = if act then 0 else 99
	life.ground = J.ground
	local c, o = life:step(road, t, 1 / 60, eye, act, Animal)
	if J.fright and f == J.fright then life.fright = t end
	w:step(life, c, o, t, act, J.seed, J.open, J.ground, hex(J.tone), J.lit, if J.cam then Vector3.new(J.cam[1], J.cam[2], J.cam[3]) else c.Position)
	for e, name in ids do local d = rawget(e, "d") if (d.Rate or 0) > 0 then local q = at_(e.Parent) print("R", f, name, d.Rate, num(q.X, q.Y, q.Z)) end end
	if f == J.n - 1 then for i, x in w.eyes do if x.Transparency < 1 then local q = x.CFrame.Position print("S", i, num(x.Transparency, x.Size.X, q.X, q.Y, q.Z)) end end
		local P, a, b, k = c.Position, c.RightVector, c.UpVector, c.back
		print("B", num(P.X, P.Y, P.Z, a.X, a.Y, a.Z, b.X, b.Y, b.Z, k.X, k.Y, k.Z)) local r = {} for _, q in o do for z = 1, 3 do r[#r + 1] = string.format("%.4f", q[z]) end end print("O", table.concat(r, " ")) end
end
'''
L=lambda v:'nil' if v is None else '{%s}'%','.join('%.4f'%x for x in np.ravel(v))
def run(luau,j,level=3):
    f=lambda k,d='nil':str(j[k]).lower() if isinstance(j.get(k),bool) else ('%g'%j[k] if j.get(k) is not None else d)
    J='J = { kind="%s", road=%s, n=%d, start=%s, act=%s, seed=%s, size=%s, eye=%s, cam=%s, top=%s, ground=%s, tone="%s", open=%s, lit=%s, fright=%s, level=%d }\n'%(j['kind'],L(j['road']),j['n'],f('start'),f('act'),f('seed'),f('size'),L(j.get('eye')),L(j.get('cam')),f('top'),f('ground'),j.get('tone','#7C7660'),f('open','false'),f('lit','false'),f('fright'),level)
    J=J.replace('start=%s'%f('start'),'start=%.6f'%j['start']).replace('act=%s'%f('act'),'act=%s'%('nil' if j.get('act') is None else '%.6f'%j['act']))
    th='function THEME(UI, hex)\n%s\nend\n'%open(DIVE+'/theme_dive.lua.txt').read()
    with tempfile.NamedTemporaryFile('w',suffix='.luau',delete=False) as h: h.write('MODS = {}\n'+living.STUB+''.join(living.mod(n) for n in ('SeaAnimalWill','SeaAnimalMoves','SeaAnimalLiving','SeaAnimal','DivePlaces','SeaAnimalBlows','SeaAnimalWater'))+th+J+MAIN)
    r=subprocess.run([luau,h.name],capture_output=True,text=True); os.unlink(h.name)
    if r.returncode: raise SystemExit((r.stdout[-200:]+r.stderr)[-1500:])
    rng=np.random.default_rng(5); K={}; soup=[]; owed={}; was={}; out={}; end=j['n']-1; shine=[]
    def loose(name,f,p,q,n,axis=None):
        k=K[name]
        for i in range(n):
            age=(end-f+rng.random())/60; life=rng.uniform(*k['life'])
            if age>=life: continue
            a=rng.uniform(0,2*np.pi); wide=np.radians(k['wide']); c=rng.uniform(np.cos(wide),1); s=np.sqrt(1-c*c); d=np.array([s*np.cos(a),c,s*np.sin(a)])*rng.uniform(*k['speed']); x=p+(q-p)*rng.random(); g=k['drag']*np.log(2); A=k['acc']
            # drag and pull worked out exactly
            x=x+(d*age+A*age*age/2 if g<1e-6 else A/g*age+(d-A/g)*(1-np.exp(-g*age))/g); u=age/life; soup.append(dict(name=name,at=x,size=np.interp(u,*k['size'])*(1+k['odd']*rng.uniform(-1,1)),clear=np.interp(u,*k['clear']),color=k['color'],flat=k['flat'],axis=axis,age=age,turn=rng.uniform(0,6.28)))
    for line in r.stdout.split('\n'):
        w=line.replace('\t',' ').split()
        if not w: continue
        if w[0]=='K':
            a,b,c,d,odd=line.replace('\t',' ')[2+len(w[1])+1:].split('|'); a=np.array(a.split(),float); two=lambda s:np.array(s.split(),float).reshape(-1,2).T; K[w[1]]=dict(color=a[:3],life=a[3:5],speed=a[5:7],wide=a[7],drag=a[8],acc=a[9:12],size=two(b),clear=two(c),flat='flat' in d,odd=float(odd))
        elif w[0]=='E': p=np.array(w[4:7],float); loose(w[2],int(w[1]),p,p,int(w[3]),np.array(w[7:10],float))
        elif w[0]=='R':
            f=int(w[1]); p=np.array(w[4:7],float); n=w[2]; o=was.get(n); q=o[1] if o and o[0]==f-1 else p; was[n]=(f,p); owed[n]=owed.get(n,0)+float(w[3])/60; m=int(owed[n]); owed[n]-=m; loose(n,f,q,p,m)
        elif w[0]=='S': shine.append((float(w[2]),float(w[3]),np.array(w[4:7],float)))
        elif w[0]=='B': b=np.array(w[1:],float); out['at']=b[:3]; out['rot']=b[3:].reshape(3,3).T
        elif w[0]=='O': out['turns']=np.array(w[1:],float).reshape(-1,3)
    for x in soup: x['dark']=x['name']=='wall2'; x['name']=x['name'].rstrip('0123456789')
    return dict(rec=out,soup=soup,shine=shine)
Q=np.array([[1,0,0],[0,0,-1],[0,1,0]],float)
def bubble(N):
    """one large air bubble (how much of it is seen, 0..1): a silver cap where the light comes from, clear below, a thin lower rim"""
    y,x=np.mgrid[-1:1:N*1j,-1:1:N*1j]; r=np.hypot(x,y); up=np.clip(-y/np.maximum(r,.05),-1,1); edge=np.clip((.93-r)/.1,0,1); cap=np.clip((r-.35)/.5,0,1)**1.5*np.clip(.35+.8*up,0,1); rim=.35*np.exp(-((r-.84)/.07)**2); glint=np.exp(-(((x+.28)/.2)**2+((y+.45)/.11)**2)); return np.clip((.14+cap*.8+rim+glint)*edge,0,1)
def swirl(N,seed=0):
    """water turned over by a tip: two soft arms that curl in, broad, uneven, open to one side"""
    q=np.random.default_rng(seed); y,x=np.mgrid[-1:1:N*1j,-1:1:N*1j]; n=lambda k:sum(np.sin(x*a+y*b+c) for a,b,c in zip(q.uniform(-k,k,7),q.uniform(-k,k,7),q.uniform(0,6,7)))/3.; x1=x+.10*n(4); y1=(y+.10*n(4))*1.15; r=np.hypot(x1,y1); a=np.arctan2(y1,x1); t=a-2.6*np.sqrt(r+.02)*1.7
    wisp=.55*np.clip(np.cos(t),0,1)**3+.35*np.clip(np.cos(t*1+2.3+.5*n(3)),0,1)**6+.22*np.clip(np.cos(3*t+9*r+n(3)),0,1)**2; fade=np.clip(1-np.hypot(x,y),0,1)**.9*np.clip((r-.05)/.4,0,1); return np.clip(2.7*wisp*fade*(.75+.35*n(6))+.12*fade,0,.95)
def ring(N):
    """a ring that runs out through water: broken, thicker on one side, soft inwards"""
    y,x=np.mgrid[-1:1:N*1j,-1:1:N*1j]; r=np.hypot(x,y); a=np.arctan2(y,x); R_=.8+.03*np.sin(3*a+1)+.02*np.sin(7*a); d=r-R_; k=np.where(d>0,np.exp(-(d/.05)**2),np.exp(-(d/.16)**2)*.8); return np.clip(k*(.6+.25*np.sin(2*a+.5)+.18*np.sin(5*a+2)),0,1)*np.clip((.98-r)/.05,0,1)
SOFT_=('silt','wall','ink','blow','shock','froth','sideFroth','trough','tread'); BEADS=('burst','air','sideAir','froths','drops','wake','lit')
def paint(im,w,cam,look,lens,tones,near,far,hidden,light=1.):
    """im 0..1; tones = the water's four colours (0..1); hidden(point in the drawing's space) -> is something before it"""
    from PIL import Image
    H,W=im.shape[:2]; P=np.array(cam,float); F=np.array(look,float)-P; F/=np.linalg.norm(F); R=np.cross(F,[0,0,1]); R/=np.linalg.norm(R); U=np.cross(R,F); f=lens/36*W; rng=np.random.default_rng(2); im0=im.copy(); tones=np.asarray(tones)
    def spot(p): q=p-P; z=q@F; return W/2+(q@R)/z*f,H/2-(q@U)/z*f,z
    def fog(z,y): a=np.clip((z-near)/far,0,1)*.97; t=np.clip(y/H,0,1)*3; i=min(2,int(t)); return a,tones[i]*(1-(t-i))+tones[i+1]*(t-i)
    N=128; y,x=np.mgrid[-1:1:N*1j,-1:1:N*1j]; r=np.hypot(x,y); from_=lambda k:sum(np.sin(x*a+y*b+c)*d for a,b,c,d in [(rng.uniform(-k,k),rng.uniform(-k,k),rng.uniform(0,6),1/8) for _ in range(8)]); PUFF=[np.clip(1-r*(1.02+.35*from_(6)),0,1)**1.25*(.8+.5*np.clip(from_(13),-.6,1)) for _ in range(6)]
    SP=dict(bead=np.clip(1.25*(1-r),0,1)**.6,big=bubble(N),ring=ring(N)); CURL=[swirl(N,0)]; CHIP=[((np.abs(x*c+y*s)<.85)&(np.abs(y*c-x*s)<h)).astype(float) for c,s,h in [(np.cos(t),np.sin(t),rng.uniform(.16,.5)) for t in rng.uniform(0,6,8)]]
    for s in sorted(w['soup'],key=lambda s:-np.linalg.norm(Q@s['at']-P)):
        n=s['name']; p=Q@s['at']; X,Y,z=spot(p)
        if z<1.5: continue
        h=s['size']/2/z*f; soft=n in SOFT_; flat=s['flat']
        if X+h<0 or Y+h<0 or X-h>W or Y-h>H or s['clear']>=.99 or n!='rings' and hidden(p,s['size']*.4 if soft or n=='swirl' else 1. if flat else .3): continue
        pic=SP['ring'] if n in('ringOut','rings') else CURL[0] if n=='swirl' else PUFF[int(s['turn']*9)%6] if soft else SP['big'] if n in('airBig','burstBig') else CHIP[int(s['turn']*9)%8] if n in('grit','chips') else SP['bead']; seen=1.
        if flat:                                                                              # lies across its own way: the circle as the eye sees it
            a=np.array([0,0,1.]) if n in('rings','trough') else Q@s['axis']; e1=np.cross(a,[0.3,.9,.2]); e1/=np.linalg.norm(e1); e2=np.cross(a,e1); rad=s['size']/2; B=[]
            for e in (e1,e2): x1,y1,_=spot(p+e*rad); B.append((x1-X,y1-Y))
            M=np.array(B).T; g_w=int(min(W*1.5,2*np.abs(M).sum(1)[0]+2)); g_h=int(min(H*1.5,2*np.abs(M).sum(1)[1]+2))
            if abs(np.linalg.det(M))<1: continue
            I=np.linalg.inv(M)*N/2; A=(I[0,0],I[0,1],N/2-I[0,0]*g_w/2-I[0,1]*g_h/2,I[1,0],I[1,1],N/2-I[1,0]*g_w/2-I[1,1]*g_h/2); g=Image.fromarray((np.clip(pic,0,1)*255).astype('uint8')).transform((g_w,g_h),Image.AFFINE,A,Image.BILINEAR)
        else:
            hh=max(h,.75); seen=min(1,h/.75)**2; wide=tall=1.
            if n in('airBig','burstBig'): q=.45+.25*np.sin(s['age']*9+s['turn']); wide,tall=1+q*.35,1-q*.45
            g=Image.fromarray((np.clip(pic,0,1)*255).astype('uint8')); g=g.rotate(np.degrees(s['turn'])) if soft or n=='swirl' else g; g=g.resize((max(2,int(2*hh*wide)),max(2,int(2*hh*tall))),Image.BILINEAR if h>2 else Image.BOX)
        g=np.asarray(g,float)/255*seen; x0,y0=int(X-g.shape[1]/2),int(Y-g.shape[0]/2); a0,b0=max(0,-x0),max(0,-y0); a1,b1=min(g.shape[1],W-x0),min(g.shape[0],H-y0)
        if a1<=a0 or b1<=b0: continue
        g=g[b0:b1,a0:a1]; fo,fc=fog(z,Y); c=s['color']*(.35+.75*light) if soft or n in('swirl','ringOut') else s['color']
        if n in('silt','wall','tread','trough','grit','chips'):                                           # stirred ground stands in the same light as the ground beside it: the game's own light does this by itself
            yy=int(np.clip(Y,0,H-1)); xx=int(np.clip(X,0,W-1)); box=im0[max(0,yy-40):yy+40,max(0,xx-60):xx+60].reshape(-1,3).mean(0); c=box*.5 if n=='trough' else c*box.mean()*1.1 if n in('grit','chips') else c/c.mean()*.12*box.mean()+box*.88*(1.02 if s['dark'] else 1.4)+.02
        elif n=='lit': c=np.array([1.,.86,.6])
        elif n not in SOFT_ and n!='wake': c=c*(.55+.45*light)
        if n in('froth','sideFroth','swirl','ringOut','shock','burst','air','sideAir','froths'): yy=int(np.clip(Y,0,H-1)); xx=int(np.clip(X,0,W-1)); box=im0[max(0,yy-40):yy+40,max(0,xx-60):xx+60].reshape(-1,3).mean(0); c=c*(.62+.38*box/box.max())
        c=c*(1-fo)+fc*fo; v=im[y0+b0:y0+b1,x0+a0:x0+a1]; v+=(c-v)*(g*(1-s['clear'])*(1-fo*.5))[...,None]
    for clear,size,p in w['shine']:
        X,Y,z=spot(Q@p)
        if hidden(Q@p): continue
        h=max(size/2/z*f,1.1); yy,xx=np.mgrid[0:H,0:W]; d=np.hypot(xx-X,yy-Y); im=im+(np.array([.78,.93,1.])-im)*((1-clear)*(np.clip(1.4-d/h,0,1)+.28*np.clip(1-d/(h*4),0,1)**2).clip(0,1))[...,None]
    return np.clip(im,0,1)
if __name__=='__main__':                                                                       # python3 water.py FOLDER : the three pictures for Water.Bubble, Water.Swirl, Water.Ring
    import sys; from PIL import Image
    for n,a in (('bubble',bubble(128)),('swirl',swirl(256)),('ring',ring(256))): a=(a*255).astype('uint8'); Image.fromarray(np.dstack([np.full_like(a,255)]*3+[a])).save(f'{sys.argv[1]}/{n}.png')
