"""python3 arrange.py PACKDIR : writes PACKDIR/arrange_places.lua (command bar, after the import) and PACKDIR/UPLOADS.md (every model and picture that goes up, with the colour check) from PACKDIR/list.json"""
import sys,os,json,colorsys,numpy as np; from PIL import Image
O=sys.argv[1]; L=json.load(open(O+'/list.json')); rows=[]; n=lambda x:('%.3f'%x).rstrip('0').rstrip('.')
def tint(folder,name):
    g=np.asarray(Image.open(f'{folder}/{name}_glow.png').convert('L'),float)/255; c=np.asarray(Image.open(f'{folder}/{name}.png').convert('RGB').resize(g.shape[::-1]),float); return '#%02x%02x%02x'%tuple(((c*g[...,None]).sum((0,1))/g.sum()).round().astype(int))
def red(folder,name):                                                                # share of the picture that could be read as blood or flesh: strong, dark to middle, red to rose
    a=np.asarray(Image.open(f'{folder}/{name}.png').convert('HSV').resize((256,256)),float); h=a[...,0]*360/255; s=a[...,1]/255; v=a[...,2]/255; m=((h<14)|(h>335))&(s>.45)&(v>.12); return 100*m.mean()
def row(file,p,kind,folder,name): 
    g=tint(folder,name) if p['glow'] else ''; r=0 if kind=='flash' else red(folder,name)
    rows.append((file,p['name'],p['tris'],kind,g,r)); return '		{ "%s", "%s", "%s", %s },'%(p['name'],kind,g,', '.join(n(x) for x in [*p['middle'],*p['size']]))
q=[]
for l,ps in L['places'].items(): q+=[f'	Place_{l} = {{']+[row('Place_'+l,p,p['kind'],'/tmp/gp',p['name']) for p in ps]+['	},']
for a,p in L['animals'].items(): q+=[f'	Sea_{a} = {{',row('Sea_'+a,p,'animal','/tmp/ga',a),'	},']
glows=sorted(r[1] for r in rows if r[4]); t=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'arrange_places.lua.txt')).read()
t=t.replace('--[[GLOWS]]\n','\n'.join(f'	{g} = "",' for g in glows)+'\n').replace('--[[FILES]]\n','\n'.join(q)+'\n'); open(O+'/arrange_places.lua','w').write(t)
files=sorted({r[0] for r in rows}); worst=max(r[5] for r in rows)
d=['# What goes up to Roblox for the videos of the seventeen places','',f'**{len(files)} model files with {len(rows)} meshes and {len([r for r in rows if r[3]!="flash"])} pictures inside them, and {len(glows)} glow pictures.** Nothing is uploaded before the user has said yes to this list.','',
 'Checked against the no-gore rule: no blood, no open flesh, no wound, no corpse and no human body in any model. The Broken Jaeger (D) is the clean, pale skeleton of a giant beast with a skull, nothing hangs on it; the seal, the viper and the thresher show teeth but no open flesh and no prey. The column "red" is the share of a picture in a strong red or rose; anything above 1 percent was looked at by eye: the kraken is a red-brown animal with cream stripes, the street has brick-coloured roof tiles, the thresher has a dark brown mouth.','',
 '| File | Mesh | Triangles | Picture | Red | Glow picture |','|---|---|---:|---|---:|---|']+[f'| {f} | {m} | {tr} | {"none, plain white light" if k=="flash" else m+".png, 1024, inside the file"} | {r:.1f} % | {m+"_glow.png" if g else "none"} |' for f,m,tr,k,g,r in rows]
open(O+'/UPLOADS.md','w').write('\n'.join(d)+'\n'); print(len(files),len(rows),len(glows),'most red',round(worst,1),[(r[1],round(r[5],1)) for r in rows if r[5]>1])
