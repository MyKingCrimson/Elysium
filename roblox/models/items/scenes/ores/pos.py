import sys; sys.argv=['st.py']; sys.path.insert(0,'/tmp/ck2'); from st import *; import json
R=[['Coal','Copper','Iron','Lead'],['Silver','ColdIron','Gold','Amethyst'],['Sapphire','Obsidian','Emerald','Ruby'],['Platinum','Diamond','Mithral','Adamante','GlacialObsidian']]
for i,r in enumerate(R):
    x=0; J={}
    for n in r:
        lo,hi=box(vein(n,3)); J[n]=x+(hi[0]-lo[0])/2; x+=hi[0]-lo[0]+1.2
    w=x-.6; W_=w+1.2; json.dump({n:[(m-w/2)/W_+.5] for n,m in J.items()},open(f'/tmp/ck2/s{i+1}.png.json','w'))
