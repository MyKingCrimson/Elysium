"""python3 repairs.py RES.json : install/11_library_repairs.lua and 12_after_the_look.lua, and the changed sources in 3_scripts.lua. RES = the table mesh.py wrote"""
import json,sys,os,subprocess
H=os.path.dirname(os.path.abspath(__file__))+'/'; R=H+'../'; rd=lambda f:open(R+f).read(); res=json.load(open(sys.argv[1])); base=rd('tools/base.lua'); g=lambda x:f'{x:g}'
rows=''.join('\t\t{ '+', '.join([f'"{v["piece"]}"',f'"{v["surface"]}"']+[g(x) for x in v['centre']+v['size']]+['0'])+' },\n' for v in res.values())
t=rd('tools/library.lua').replace('--@BASE',base).replace('--@FILES','\tBelow_Repairs1 = {\n'+rows+'\t},').replace('--@SURF','"cliff_big", "hide_big", "tower_big"').replace('--@BOTH',', '.join(f'["{p}"] = true' for p in sorted({v['piece'] for v in res.values()})))
open(R+'install/11_library_repairs.lua','w').write(t)
LAMPS=[(-8431,-2995,2106,0),(-8480,-2914,1722,1.6),(-8461,-2835,1982,3.1),(-8452,-2733.5,1752,1.6),(-8474,-2700,1532,0),(-8508,-2601,1690,3.1),(-8530,-2545,1910,0)]
a=rd('tools/after_look.lua')
for k,v in {'--@BASE':base,'@DATA':rd('Below.lua'),'@AIR':rd('BelowAir.lua'),'@CLIENT':rd('BelowClient.client.lua'),'@HIDE':'176, 182, 186','@SPINELAMPS':', '.join('{ '+', '.join(map(g,l))+' }' for l in LAMPS)}.items(): assert k in a,k; a=a.replace(k,v)
open(R+'install/12_after_the_look.lua','w').write(a)
