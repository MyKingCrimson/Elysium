"""lets the roof's mirror through where the water is: wet.py picture-without-suffix"""
import sys,numpy as np; from PIL import Image,ImageFilter
for n in sys.argv[1:]:
    a=Image.open(n+'.png').convert('RGBA'); W,H=a.size; d=np.load(n+'.npz'); D=d['D']; R=d['R'].astype(float); h,w=D.shape; f=w*float(d['lens'])/36; yy,xx=np.mgrid[:h,:w]; r=np.stack([(xx+.5-w/2)/f,-(yy+.5-h/2)/f,-np.ones((h,w))],-1)@R.T; z=d['pos'][2]+r[...,2]/np.linalg.norm(r,axis=-1)*D
    m=(((abs(z-.02)<.06+.002*D)|((abs(z-9.37)<.012)&('b_' in n)))&(D>0)).astype('u1')*255; m=np.asarray(Image.fromarray(m).resize((W,H),Image.BICUBIC).filter(ImageFilter.GaussianBlur(1.5)),float)/255
    q=np.asarray(a).copy(); q[...,3]=(q[...,3]*(1-(1. if 'above' in n else .6)*m)).astype('u1'); Image.fromarray(q).save(n+'w.png'); print(n,'water',round(m.mean(),3))
