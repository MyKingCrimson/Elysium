"""Draws the item pictures of the dishes (the shapes patches_cook adds to ElysiumUI) as Roblox would light them: icons.py <out folder>. Flat shading, no shadows."""
import importlib.util, json, pathlib, subprocess, sys, tempfile, numpy as np
from PIL import Image
root = pathlib.Path(__file__).resolve().parents[2]; out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
s = importlib.util.spec_from_file_location('p', root / 'patches_cook.py'); P = importlib.util.module_from_spec(s); s.loader.exec_module(P)
lua = r'''
local function mat(x,y,z,r) return setmetatable({x=x,y=y,z=z,r=r},{__mul=function(a,b) local R={} for i=0,2 do for j=0,2 do R[i*3+j+1]=a.r[i*3+1]*b.r[j+1]+a.r[i*3+2]*b.r[3+j+1]+a.r[i*3+3]*b.r[6+j+1] end end
 return getmetatable(a).new(a.x+a.r[1]*b.x+a.r[2]*b.y+a.r[3]*b.z,a.y+a.r[4]*b.x+a.r[5]*b.y+a.r[6]*b.z,a.z+a.r[7]*b.x+a.r[8]*b.y+a.r[9]*b.z,R) end}) end
local function new(x,y,z,r) local m=mat(x,y,z,r) getmetatable(m).new=new0 return m end
local function make(x,y,z,r) local m m=mat(x,y,z,r) getmetatable(m).new=function(...) return MAKE(...) end return m end
MAKE=make
local function CF(x,y,z) return make(x,y,z,{1,0,0,0,1,0,0,0,1}) end
local function ANG(a,b,c) local ca,sa,cb,sb,cc,sc=math.cos(a),math.sin(a),math.cos(b),math.sin(b),math.cos(c),math.sin(c)
 return make(0,0,0,{1,0,0,0,ca,-sa,0,sa,ca})*make(0,0,0,{cb,0,sb,0,1,0,-sb,0,cb})*make(0,0,0,{cc,-sc,0,sc,cc,0,0,0,1}) end
local V3=function(x,y,z) return {x,y,z} end local rad=math.rad
local CM={} CM.__index=CM function CM:Lerp(o,t) return setmetatable({self[1]+(o[1]-self[1])*t,self[2]+(o[2]-self[2])*t,self[3]+(o[3]-self[3])*t},CM) end
local Color3={new=function(r,g,b) return setmetatable({r,g,b},CM) end}
local function hex(h) h=h:gsub("#","") return Color3.new(tonumber(h:sub(1,2),16)/255,tonumber(h:sub(3,4),16)/255,tonumber(h:sub(5,6),16)/255) end
local Enum={Material=setmetatable({},{__index=function(_,k) return k end})}
local METAL,CLOTH,WOODM,STONE,GLASS="Metal","Fabric","Wood","Slate","Glass" local TIMBER,IRON=hex("#6E6257"),hex("#6B6762") local UI={Rarity={rare=hex("#7fa3c7")}} local SHAPE={}
local function mk(m,size,cf,color,_,shape) table.insert(m,("[%f,%f,%f,%f,%f,%f,%s,%f,%f,%f,%d]"):format(size[1],size[2],size[3],cf.x,cf.y,cf.z,table.concat(cf.r,","),color[1],color[2],color[3],shape=="Ball" and 1 or shape=="Cylinder" and 2 or 0)) end
local function band(m,radius,thick,cf,color,material,n) n=n or 12 for i=1,n do local a=(i/n)*math.pi*2 mk(m,V3(thick,thick,radius*2*math.sin(math.pi/n)+0.03),cf*ANG(0,a,0)*CF(radius,0,0),color,material) end end
''' + P.SHAPES + r'''
for _,k in ipairs({"roast","bowl","pot","blooms","feast"}) do for name,c in pairs({b98a52="#b98a52",c9a06a="#c9a06a",["8f5636"]="#8f5636",a2643c="#a2643c",["74462f"]="#74462f",["5f3a29"]="#5f3a29",c9b07a="#c9b07a"}) do local m={} SHAPE[k](m,hex(c)) print(k.."_"..name.."\t["..table.concat(m,",").."]") end end
'''
f = pathlib.Path(tempfile.mkdtemp()) / 'i.luau'; f.write_text(lua.replace('local function new(x,y,z,r) local m=mat(x,y,z,r) getmetatable(m).new=new0 return m end\n', ''))
r = subprocess.run(['/opt/luau/luau', str(f)], capture_output=True, text=True); assert r.returncode == 0, r.stderr
ANGLES = dict(roast=(24, 28), bowl=(32, 20), pot=(28, 25), blooms=(34, 20), feast=(26, 24)); N = 240
def rot(ax, ay):
    a, b = np.radians(ax), np.radians(ay); return np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]]) @ np.array([[np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]])
L = -np.array([0.55, -0.7, -1.2]); L /= np.linalg.norm(L)
for line in r.stdout.splitlines():
    name, data = line.split('\t'); parts = np.array(json.loads(data)); R0 = rot(*ANGLES[name.split('_')[0]])
    W = dict(roast=1.35, bowl=1.25, pot=1.5, blooms=1.3, feast=1.6)[name.split('_')[0]]; w = np.linspace(-W, W, N); X, Y = np.meshgrid(w, -w); best = np.full((N, N), -1e9); img = np.ones((N, N, 3)) * np.array([0x1c, 0x19, 0x17]) / 255
    for p in parts:
        h = p[:3] / 2; c = R0 @ p[3:6]; R = R0 @ p[6:15].reshape(3, 3); O = np.stack([X - c[0], Y - c[1], np.full_like(X, 10 - c[2])], -1) @ R; D = np.array([0, 0, -1.]) @ R
        if p[18] == 1:
            r_ = h.min(); b = O @ D; q = b * b - ((O ** 2).sum(-1) - r_ * r_); hit = q > 0; t = -b - np.sqrt(np.maximum(q, 0)); nrm = (O + t[..., None] * D) / r_
        elif p[18] == 2:
            r_ = min(h[1], h[2]); a = D[1] ** 2 + D[2] ** 2 + 1e-12; b = O[..., 1] * D[1] + O[..., 2] * D[2]; q = b * b - a * (O[..., 1] ** 2 + O[..., 2] ** 2 - r_ * r_); t1 = (-b - np.sqrt(np.maximum(q, 0))) / a; x = O[..., 0] + t1 * D[0]
            s1 = (q > 0) & (abs(x) <= h[0]); sg = -np.sign(D[0]) or 1; t2 = (sg * h[0] - O[..., 0]) / (D[0] if abs(D[0]) > 1e-9 else 1e-9); P2 = O + t2[..., None] * D; s2 = P2[..., 1] ** 2 + P2[..., 2] ** 2 <= r_ * r_
            hit = s1 | s2; t = np.where(s1, t1, t2); pt = O + t[..., None] * D; side = np.stack([0 * x, pt[..., 1] / r_, pt[..., 2] / r_], -1); nrm = np.where(s1[..., None], side, np.array([sg, 0, 0.]))
        else:
            d = np.where(abs(D) < 1e-9, 1e-9, D); ta, tb = (-h - O) / d, (h - O) / d; lo, hi = np.minimum(ta, tb), np.maximum(ta, tb); t = lo.max(-1); hit = t < hi.min(-1); k = lo.argmax(-1); nrm = np.zeros(O.shape); np.put_along_axis(nrm, k[..., None], 1, -1); nrm = nrm * -np.sign(d)
        depth = 10 - t; on = hit & (depth > best); n = nrm @ R.T; lit = np.clip(n @ L, 0, 1)[..., None]; col = np.clip(p[15:18] * (np.array([178, 170, 158]) / 255 * .75 + lit * .55), 0, 1)
        best = np.where(on, depth, best); img = np.where(on[..., None], col, img)
    Image.fromarray((np.dstack([img, best > -1e8]) * 255).astype('uint8'), 'RGBA').resize((120, 120), Image.LANCZOS).save(out / (name + '.jpg'), 'PNG')
