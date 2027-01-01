# feet.py on two sets of scene records side by side; the records come from cmpf.sh-style loops: REC/SCENE-WEAPON.old|new.json
import re,subprocess,glob
R={}
for v in('old','new'):
    for f in sorted(glob.glob('/tmp/w/rec/*.%s.json'%v)):
        l=subprocess.run(['python3','/tmp/w/wtnew/roblox/tools/animlab/feet.py',f],capture_output=True,text=True).stdout
        m=re.match(r'(\S+?)\.\w+\.json.*slides\s+([\d.]+) \(\s*([\d.]+)%\), lowest ([-+\d.]+).*mean gap ([-+\d.]+), weapon point lowest ([-+\d.]+), worst speed jump ([\d.]+) deg \((.*?)\)',l)
        if not m: print('bad',f,l[:80]);continue
        R.setdefault(m[1],{})[v]=[float(x) for x in m.groups()[1:7]]+[m[8]]
for k,d in R.items():
    if len(d)<2: continue
    a,b=d['old'],d['new'];w=' <<<' if b[1]>a[1]+2 or b[2]<a[2]-.05 or b[4]<min(0,a[4])-.1 or b[5]>a[5]+8 else ''
    print('%-22s slide%% %5.1f>%5.1f low %+.2f>%+.2f gap %+.2f>%+.2f tip %+.2f>%+.2f jump %5.1f>%5.1f %s%s'%(k,a[1],b[1],a[2],b[2],a[3],b[3],a[4],b[4],a[5],b[5],b[6],w))
