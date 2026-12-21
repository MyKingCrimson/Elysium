exec(open(''+__import__('os').path.dirname(__file__)+'/white_d3_sheets.py').read().split("if __name__")[0])
import os, shutil
D='/tmp/varprev/f3'; shutil.rmtree(D,ignore_errors=True); os.makedirs(D); n=[0]
NOTE='real speed, 30 fps; the still sword is painted out and moved with the stroke'
def save(img): img.save(f'{D}/{n[0]:04d}.jpg',quality=90); n[0]+=1
def idle(k,label,A,u=0.0):
    for i in range(k): save(shot(blank(),label,NOTE,A,u))
def run(kind,grow,hold,fade,label,A,**kw):
    idle(5,label,A,0.0)
    for i in range(grow):
        g=(i+1)/grow; save(shot(draw_strike(blank(),kind,g=g,g2=max(0,g-2/grow) if kw.get('skill')=='double' else None,**kw),label,NOTE,A,g))
    for i in range(hold): save(shot(draw_strike(blank(),kind,**kw),label,NOTE,A,1.0))
    for i in range(fade): save(shot(draw_strike(blank(),kind,age=(i+1)/fade*1.15,**kw),label,NOTE,A,1.0))
run('light',4,2,9,'Light',light_arc())
run('heavy',6,3,12,'Heavy',heavy_arc())
A=hit_arc(); idle(5,'Hit on the body',A,0.0)
for g,fr,age in [(0.35,None,0),(0.7,None,0),(1,0,0),(1,0,0),(1,2,0.15),(1,3,0.35),(1,4,0.55),(1,None,0.8),(1,None,1.0),(1,None,1.2)]:
    save(shot(hit_ov(fr,age=age,g=g),'Hit on the body',NOTE,A,g))
run('finisher',9,4,15,'Finisher',fin_arcs()[0])
run('light',4,3,9,'Skill: double cut',light_arc(),skill='double')
idle(5,'Perk: keen edge',light_arc(),0.0)
for i in range(4): save(shot(draw_strike(blank(),'light',g=(i+1)/4,perk='keen',glint_u=0.2),'Perk: keen edge',NOTE,light_arc(),(i+1)/4))
for i in range(12): save(shot(draw_strike(blank(),'light',perk='keen',glint_u=0.4+i*0.05,age=max(0,(i-7)/5*1.1)),'Perk: keen edge',NOTE,light_arc(),1.0))
for m in ['fire','sea','storm','blood','holy']: run('light',4,3,9,'Magic: '+m,light_arc(),magic=m)
idle(8,'',light_arc(),0.0)
print(n[0])
