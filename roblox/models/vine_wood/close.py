import sys;sys.argv=['look.py','x','near','1','1','x'];exec(open('look.py').read().split("if __name__=='__main__'")[0])
start(1600,1000,40);ground()
for i,(x,l) in enumerate(((-15,'near'),(15,'near'))):
    h=i+1
    for n in(f'TreeHouse{h}',f'TreeHouse{h}Vines',f'Ladder{h}'):
        for k,m in O[n][l].items():put(mesh(n,k,m),(x,(23.4,28.4)[i],0))
    me=bpy.data.meshes.new('t');V=[(x+2.1*math.cos(a),-2.1*math.sin(a),y) for y in(-1,62) for a in np.arange(14)/14*6.2832];me.from_pydata(V,[],[(j,(j+1)%14,14+(j+1)%14,14+j) for j in range(14)]);b=bpy.data.materials.new('t');b.use_nodes=True;b.node_tree.nodes['Principled BSDF'].inputs[0].default_value=(.08,.06,.045,1);me.materials.append(b);bpy.context.scene.collection.objects.link(bpy.data.objects.new('t',me))
cam((0,44,66),(0,28,0),math.radians(44));shot('3-tree-houses-and-ladders.jpg')
