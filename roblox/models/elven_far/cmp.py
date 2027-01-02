# every shape near / middle / far at the same distance, as large as on a 1080-line screen, then enlarged
import pickle,sys;from pic import *;from PIL import Image
O=pickle.load(open('out.pkl','rb'));names=sys.argv[2].split(',');dist=[float(x) for x in sys.argv[3].split(',')];lv=sys.argv[4].split(',');zoom=int(sys.argv[5]);H=int(sys.argv[6]) if len(sys.argv)>6 else 1
ims=[]
for d,l in zip(dist,lv):
    row=[]
    for L in l.split('/'):
        fv=math.radians(70);px=540/math.tan(fv/2)/d;sp=float(sys.argv[7]) if len(sys.argv)>7 else 4.6;w=sp*len(names);ht=float(sys.argv[8]) if len(sys.argv)>8 else 4;W_,H_=round(w*px),round(ht*px);start(W_,H_,48);hang=any(n.startswith(('Tail','Blossom','Lantern','FlowerVineHang')) for n in names)
        ground();cy=ht/2-.6
        for i,n in enumerate(names):
            q=O[n][L];lo=min(m['V'][:,1].min() for m in O[n]['near'].values());y=(-lo+.4) if hang else 0
            for k,m in q.items():
                if L=='near' and k=='leaves_silver':m=dict(m,F=m['F'][:,[0,2,1]])   # as in the _NearTurned parts
                put(mesh(n,k,m),((i-(len(names)-1)/2)*sp,y,0),1,.6)
        cam((0,cy+d*.12,d*.993),(0,cy,0),2*math.atan(ht/2/d));shot('/tmp/ef/w/_.png');row.append(Image.open('/tmp/ef/w/_.png').convert('RGB').resize((W_*zoom,H_*zoom),Image.NEAREST))
    ims+=row
W=max(i.size[0] for i in ims);ims=[i.resize((W,round(i.size[1]*W/i.size[0])),Image.NEAREST) for i in ims];s=Image.new('RGB',(W,sum(i.size[1]+6 for i in ims)));y=0
for i in ims:s.paste(i,(0,y));y+=i.size[1]+6
s.save(sys.argv[1]);print(s.size)
