exec(open(''+__import__('os').path.dirname(__file__)+'/magic_v6.py').read().rsplit("if __name__",1)[0])
import os, shutil
D='/tmp/varprev/f7'; shutil.rmtree(D,ignore_errors=True); os.makedirs(D); n=[0]
NOTE='real speed, 30 fps; sword moved with the stroke'
def save(img): img.save(f'{D}/{n[0]:04d}.jpg',quality=90); n[0]+=1
for kind in ['light','heavy']:
    A=light_arc() if kind=='light' else heavy_arc(); grow,hold,fade=(4,3,10) if kind=='light' else (6,4,13)
    for m in ['plain']+list(PAL5):
        lab=f'{m.capitalize()} ({kind})'
        f=(lambda **k: draw_strike(blank(),kind,g=k.get('g',1),age=k.get('age',0))) if m=='plain' else (lambda m=m,**k: magic_strike(blank(),kind,m,**k))
        for i in range(5): save(shot(blank(),lab,NOTE,A,0.0))
        for i in range(grow): save(shot(f(g=(i+1)/grow,seed=3+i%2) if m!='plain' else f(g=(i+1)/grow),lab,NOTE,A,(i+1)/grow))
        for i in range(hold): save(shot(f(seed=3+i%2) if m!='plain' else f(),lab,NOTE,A,1.0))
        for i in range(fade): save(shot(f(age=(i+1)/fade*1.15,seed=3+i%2) if m!='plain' else f(age=(i+1)/fade*1.15),lab,NOTE,A,1.0))
print(n[0])
