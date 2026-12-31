src=open('/tmp/mg/sheet.py').read().split("stack([head('Every ore")[0]
exec(src)
def row(files):
    w=W//4; s=Image.new('RGB',(W,int(w*440/555)),BG)
    for k,f in enumerate(files): s.paste(Image.open(f'/tmp/ck2/f/{f}.png').convert('RGB').resize((w-4,int((w-4)*440/555)),Image.LANCZOS),(k*w+2,0))
    return s
N=['Coal','Copper','Silver','Lead']; M=['Emerald','Mithral','Gold','Amethyst']
P=[head('From play distance, by lamplight','25 studs away in a dark mine; whole pieces come loose, so the plain ores show their damage too'),names([((k+.5)/4,n) for k,n in enumerate(N)])]
for s,t in ((0,'untouched'),(2,'half mined'),(3,'three quarters')): P+=[row([f'mine{s}_{n}' for n in N]),names([(.5,t)])]
P+=[row([f'mine3_{n}' for n in M]),names([((k+.5)/4,n+', three quarters') for k,n in enumerate(M)])]
stack(P,'12-from-play-distance.jpg')
