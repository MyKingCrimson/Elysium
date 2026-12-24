exec(open(''+__import__('os').path.dirname(__file__)+'/magic_v6.py').read().rsplit("if __name__",1)[0])
out=[]
for kind in ['light','heavy']:
    A=light_arc() if kind=='light' else heavy_arc()
    out.append(shot(draw_strike(blank(),kind),f'Plain ({kind})','no magic: white',A))
    for m in PAL5: out.append(mpanel(kind,m,f'{m.capitalize()} ({kind})',''))
sheet(out,P_OUT+'strike-fullset-v6b.jpg',6); print('ok')
