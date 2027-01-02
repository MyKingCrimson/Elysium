exec(open(''+__import__('os').path.dirname(__file__)+'/magic_v5.py').read().rsplit("if __name__",1)[0])
import os, shutil
D='/tmp/varprev/f5'; shutil.rmtree(D,ignore_errors=True); os.makedirs(D); n=[0]
NOTE='real speed, 30 fps; sword moved with the stroke'
def save(img): img.save(f'{D}/{n[0]:04d}.jpg',quality=90); n[0]+=1
for kind in ['light','heavy']:
    A=light_arc() if kind=='light' else heavy_arc(); grow,hold,fade=(4,3,10) if kind=='light' else (6,4,13)
    for m in PAL5:
        lab=f'Magic: {m} ({kind})'
        for i in range(5): save(shot(blank(),lab,NOTE,A,0.0))
        for i in range(grow): save(shot(magic_strike(blank(),kind,m,g=(i+1)/grow,seed=3+i%2),lab,NOTE,A,(i+1)/grow))
        for i in range(hold): save(shot(magic_strike(blank(),kind,m,seed=3+i%2),lab,NOTE,A,1.0))
        for i in range(fade): save(shot(magic_strike(blank(),kind,m,age=(i+1)/fade*1.15,seed=3+i%2),lab,NOTE,A,1.0))
print(n[0])
