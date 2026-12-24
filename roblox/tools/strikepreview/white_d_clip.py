exec(open(''+__import__('os').path.dirname(__file__)+'/white_d_sheets.py').read().split("if __name__")[0])
import os, shutil
D='/tmp/varprev/f2'; shutil.rmtree(D,ignore_errors=True); os.makedirs(D); n=[0]
base,_,_=canvas()
def save(ov,label):
    finish(base,ov,label,'real speed, 30 fps (the sword in the frame does not move)').save(f'{D}/{n[0]:04d}.jpg',quality=90); n[0]+=1
def blank(k,label):
    for i in range(k): save(Image.new('RGBA',(W*S,H*S),(0,0,0,0)),label)
def run(kind,grow,hold,fade,label,**kw):
    for i in range(grow): save(draw_strike(Image.new('RGBA',(W*S,H*S),(0,0,0,0)),kind,g=(i+1)/grow,**kw),label)
    for i in range(hold): save(draw_strike(Image.new('RGBA',(W*S,H*S),(0,0,0,0)),kind,**kw),label)
    for i in range(fade): save(draw_strike(Image.new('RGBA',(W*S,H*S),(0,0,0,0)),kind,age=(i+1)/fade*1.15,**kw),label)
def hit(label):
    B=hit_arc()
    for i,(g,fr,age) in enumerate([(0.35,None,0),(0.7,None,0),(1,0,0),(1,0,0),(1,2,0.15),(1,3,0.35),(1,4,0.55),(1,None,0.8),(1,None,1.0),(1,None,1.2)]):
        ov=Image.new('RGBA',(W*S,H*S),(0,0,0,0)); d=ImageDraw.Draw(ov); strokeD(d,Part(B,g),W=0.6,age=age,seed=4)
        if fr is not None: burstD(d,TORSO,60,frame=fr)
        save(ov,label)
blank(6,'Light'); run('light',4,2,9,'Light')
blank(6,'Heavy'); run('heavy',6,3,12,'Heavy')
blank(6,'Hit'); hit('Hit on the body')
blank(6,'Finisher'); run('finisher',9,4,15,'Finisher')
blank(6,'Perk: keen edge')
for i in range(14):
    ov=draw_strike(Image.new('RGBA',(W*S,H*S),(0,0,0,0)),'light',perk='keen',glint_u=0.35+i*0.05,age=max(0,(i-8)/6*1.1)); save(ov,'Perk: keen edge')
for m in ['fire','sea','storm','blood','holy']:
    blank(4,'Magic: '+m); run('light',4,3,9,'Magic: '+m,magic=m)
blank(8,'')
print(n[0])
