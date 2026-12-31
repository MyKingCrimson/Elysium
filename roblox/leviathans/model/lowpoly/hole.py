"""rays into a mouth: does the skin close it, and does it face the looker? python3 hole.py"""
import bpy,sys; sys.path[:0]=['/tmp/g','/tmp/m']; import json,numpy as np
from mathutils.bvhtree import BVHTree; from mathutils import Vector
def look(who,centre,ax,half,suffix='',back=60,n=33):
    J=json.load(open(f'out/{who}/bones.json')); P=[];F=[];o=0;own=[]
    for p in J['pieces']:
        z=np.load(f'out/{who}/{p}.npz'); P.append(z['P']/30); F.append(z['F']+o); own+=[p]*len(z['F']); o+=len(z['P'])
    if who=='shaqum' and len(sys.argv)>1:
        x,a,b,c=map(float,sys.argv[1:5]); import mathutils; bm=__import__('bmesh').new(); __import__('bmesh').ops.create_icosphere(bm,subdivisions=3,radius=1); m=bpy.data.meshes.new('e'); bm.to_mesh(m); q=np.array([v.co for v in m.vertices])*(a,b,c)+(x,0,0); f=np.array([p.vertices for p in m.polygons]); P.append(q); F.append(f+o); own+=['T']*len(f)
    P=np.concatenate(P);F=np.concatenate(F); T=BVHTree.FromPolygons(P.tolist(),F.tolist()); ax=np.array(ax,float); ax/=np.linalg.norm(ax); u=np.cross(ax,(0,0,1)); u/=np.linalg.norm(u); v=np.cross(u,ax); g=[]
    for j in np.linspace(half,-half,n):
        r=''
        for i in np.linspace(-half,half,n):
            q=Vector(np.array(centre)+u*i+v*j-ax*back); d=Vector(ax); s=' '; left=200; seenback=False
            while left>0:
                h=T.ray_cast(q,d,left)
                if h[0] is None: break
                if h[1].dot(d)<0: s={'Head':'#','T':'T'}.get(own[h[2]],'+'); s=s if not seenback else 'o'; break
                seenback=True; q=h[0]+d*.01; left-=h[3]+.01
            if s==' ' and seenback: s='!'
            r+=s
        g.append(r)
    print(who,'# head  + other piece  o seen through an inside face  ! ONLY inside faces: hole in the game  blank nothing'); print('\n'.join(g))
look('shaqum',(0,0,-1),(-1,0,0),9)
look('shaqum',(4,0,-2),(-1,0,.35),9)
look('shaqum',(2,0,-3),(-1,.4,.1),9)
look('shaqum',(2,0,0),(-1,-.6,.5),9)
