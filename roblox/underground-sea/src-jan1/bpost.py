import numpy as np,sys; from PIL import Image,ImageDraw,ImageFont
def lift(n,g,out,fog=None):
    a=np.asarray(Image.open(n).convert('RGBA')).astype(float)/255
    a[...,:3]=1-(1-a[...,:3])**g
    if fog:
        D=np.load(fog[0])['D']*10; D=np.where(D<=0,1e4,D); H,W=a.shape[:2]; D=np.asarray(Image.fromarray(D.astype('f')).resize((W,H),Image.BILINEAR)); f=np.clip((D-fog[1])/fog[2],0,1)[...,None]; a[...,:3]=a[...,:3]*(1-f)+np.array([9,15,19])/255*f
    Image.fromarray((a*255).clip(0,255).astype('u1')).save(out)
lift('b_turnw.png',2.0,'b_turnf.png'); lift('b_crownw.png',2.1,'b_crownf.png',('b_crown.npz',800,1500))
