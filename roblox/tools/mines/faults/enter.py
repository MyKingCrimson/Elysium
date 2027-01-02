# can somebody of full width walk from the travel spot into the mine?  enter.py bin mine...
import sys,os,pickle,re,shutil,struct,numpy as np; sys.path[:0]=['/tmp/w/stuck','/tmp/sc']; import add,mine,fixes,spots
T=np.dtype([('x','i4'),('z','i4'),('y','f4'),('c','f4'),('id','i4'),('f','i4')]); S=dict((m[0],[float(v) for v in m[1].split(',')]) for m in re.findall(r'\t(\w+) = \{ ([-\d., ]+) \}',open('/home/user/Elysium/roblox/mines/MineConfig.lua').read().split('G.Stands = {')[1].split('\n}')[0]))
shutil.copy('/tmp/sc/'+sys.argv[1],'/tmp/sc/mwalk'); os.environ['PULL']=os.environ.get('PULL','1.3'); d=pickle.load(open('/tmp/sc/mines.pkl','rb')); mine.true_shapes(d); fixes.put(d)
for n in sys.argv[2:]:
    O=d['extra']['origins'][n]; p=np.linalg.inv(O)@np.array([*S[n][:3],1]); out=mine.run(d,n,'enter',start=p[:3]); a=np.fromfile(out+'.res',T); x0,z0,nx,nz=struct.unpack('<ffii',open(out,'rb').read(16)); X=np.c_[x0+a['x']*.5,a['y'],z0+a['z']*.5]; r=[]
    for q in add.D[n]['way']:
        w=O[:3,:3]@np.array(q)+O[:3,3]; e=np.abs(X-w); r.append('x' if ((e[:,0]<3)&(e[:,2]<3)&(e[:,1]<4)).any() else '.')
    print('##',n,'way points reached',''.join(r))
shutil.copy('/tmp/sc/mwalk5','/tmp/sc/mwalk')
