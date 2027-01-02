"""python3 winch.py : install/14, 15 and 16 from src-jan1/res.json (written by src-jan1/pack5.py) and the scripts in winch/"""
import json,os
H=os.path.dirname(os.path.abspath(__file__))+'/'; R=H+'../'; rd=lambda f:open(R+f).read(); J=json.load(open(R+'src-jan1/res.json')); res=J['res']; base=rd('tools/base.lua'); g=lambda x:f'{x:g}' if abs(x)<1e5 else str(x)
rows=''.join('\t\t{ '+', '.join([f'"{v["piece"]}"',f'"{v["surface"]}"']+[f'{x:.3f}'.rstrip('0').rstrip('.') for x in v['centre']+v['size']]+['0'])+' },\n' for v in res.values())
t=rd('tools/library.lua').replace('--@BASE',base).replace('--@FILES','\tBelow_Winch1 = {\n'+rows+'\t},').replace('--@SURF','"basalt_col", "rock_beds"').replace('--@BOTH','["NewBasaltBack"] = true, ["WinchHall"] = true'); open(R+'install/14_library_winch.lua','w').write(t)
open(R+'install/15_cliff_and_ground.lua','w').write(rd('tools/cliff.lua').replace('--@BASE',base).replace('@WALL',', '.join('{ '+', '.join(g(x) for x in b)+' }' for b in json.load(open(R+'src-jan1/cliffwall.json')))))
n=lambda x:f'{x:.4f}'.rstrip('0').rstrip('.'); h=rd('tools/hall.lua')
for k,v in {'--@BASE':base,'@LEVER':', '.join(map(n,J['lever'])),'@MODULE':rd('winch/BelowWinch.lua'),'@SERVER':rd('winch/BelowWinchServer.server.lua'),'@CLIENT':rd('winch/BelowWinchClient.client.lua'),
 '@BOXES':', '.join('{ '+', '.join([n(x) for x in list(c)+list(s)+[y]]+['1' if k=='floor' else '0'])+' }' for c,s,y,k in J['box']),'@HEADX':n(J['head'][0]),'@HEADZ':n(-J['head'][1]),
 '@STARTS':', '.join('{ '+', '.join(map(n,p))+' }' for p in J['start']),'@CAX':n(J['ca'][0]),'@CAY':n(J['ca'][1]),'@CBX':n(J['cb'][0]),'@CBY':n(J['cb'][1]),'@CA':n(J['ca'][0])+', '+n(J['ca'][1]),'@CB':n(J['cb'][0])+', '+n(J['cb'][1])}.items(): h=h.replace(k,v)
assert '@' not in h.split('local SOURCES')[1].split(']==],\n}')[1],'placeholder left'; open(R+'install/16_winch_hall.lua','w').write(h)

w=rd('tools/check_winch.lua'); head=J['head']; C=lambda c:f"{n(c[0])}, {n(c[1])}"
pts=[[p[0]+head[0]*.5,p[1]+head[1]*.5] for p in J['start']]
w=w.replace('@WAY',''.join(f', at({C(p)}, 360)' for p in pts)).replace('@CAX',n(J['ca'][0])).replace('@CAY',n(J['ca'][1])).replace('@CBX',n(J['cb'][0])).replace('@CBY',n(J['cb'][1])); open(R+'install/17_check_winch.lua','w').write(w)
