"""The sailing thread's Jaeger (ships/model/jaeger.glb) brought into the viewer: textures baked to fine painted triangles, crew added."""
from kit import *
import struct,io
from PIL import Image
d=open('/mnt/project-files/ships/model/jaeger.glb','rb').read(); n=struct.unpack('<I',d[12:16])[0]; j=json.loads(d[20:20+n]); bn=d[28+n:]
def acc(i):
    a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; t={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']]; m={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
    x=np.frombuffer(bn,t,a['count']*m,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,m); return x/{'u1':255.,'<u2':65535.}[t] if a.get('normalized') else x
IM=[]
for im in j['images']: v=j['bufferViews'][im['bufferView']]; o=v.get('byteOffset',0); IM.append((np.asarray(Image.open(io.BytesIO(bn[o:o+v['byteLength']])).convert('RGB').resize((256,256),Image.BOX))/255.)**2.2)
B=Body(cell=1.); B.chain('hull',[[0,2,0]],[20]); S=V(-1,1,-1); deck=None; CELL=dict(Rope=6,Iron=4,Bolt=4,Deck=.8,Hull=.9)
for nd in j['nodes']:
    nm=nd['name']; 
    if nm.startswith('Furled') or nm=='Bolt': continue
    t=np.array(nd.get('translation') or [0,0,0]); 
    for p in j['meshes'][nd['mesh']]['primitives']:
        A=p['attributes']; f=acc(p['indices']).ravel().astype(int).reshape(-1,3); P=(acc(A['POSITION'])+t)*S; N=acc(A['NORMAL'])*S; UV=acc(A['TEXCOORD_0']); C=acc(A['COLOR_0'])[:,:3]; tx=IM[j['textures'][j['materials'][p['material']]['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]; lit=nm in('Glow','Lamp')
        if nm=='Deck': deck=P
        def paint(q,x,n_,tx=tx,lit=lit): u=np.floor((x[:,:2]%1)*256).astype(int)%256; c=tx[u[:,1],u[:,0]]*x[:,2:5]; return c,(np.ones(len(q)) if lit else np.zeros(len(q)))
        B.add(P[f],paint,np.concatenate([UV,C],1)[f],N[f],hard=.25,joint=0,cell=CELL.get(nm,1.4),both=nm not in('Hull','Bone','Rope','Iron'))
print('deck',deck.min(0),deck.max(0))
def dy(x,z): k=np.argsort((deck[:,0]-x)**2+(deck[:,2]-z)**2)[:4]; return deck[k,1].max()
for i in range(9):
    z=[-37,-26,-14,-9,0,8,14,28,-3][i]; x=[0,5,-6,7,-7,6,-4,3,1][i]; y=dy(x,z); c=[hx('#5d1a22'),hx('#3a4148'),hx('#4d4030')][i%3]
    for (sx,sy,sz),(ox,oy) in (((2,2,1),(0,3)),((1.2,1.2,1.2),(0,4.65)),((.95,2,1),(-.52,1)),((.95,2,1),(.52,1)),((.9,2,1),(-1.5,3)),((.9,2,1),(1.5,3))): slab(B,V(x+ox,y+oy,z),(sx,sy,sz),lambda p,x_,n,c=c,h=oy>4:(np.tile(hx('#a98a70') if h else c,(len(p),1)),0.),joint=0)
B.save('/tmp/L/out/ship')
