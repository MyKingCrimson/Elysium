import cv2, numpy as np
from PIL import Image, ImageDraw
def sword_parts(bgimg):
    """paint the still sword out of the frame and return (clean background, sword sprite RGBA)"""
    W,H=bgimg.size; m=Image.new('L',(W,H),0); d=ImageDraw.Draw(m)
    d.line([(677,276),(499,101)],fill=255,width=28); d.line([(640,300),(708,236)],fill=255,width=15)
    d.line([(680,270),(737,364)],fill=255,width=22); d.ellipse([722,346,746,370],fill=255)
    a=np.asarray(bgimg.convert('RGB')); mk=np.asarray(m)
    m2=Image.new('L',(W,H),0); d2=ImageDraw.Draw(m2); d2.line([(684,284),(737,364)],fill=255,width=24); d2.ellipse([720,344,748,372],fill=255)
    grip=cv2.dilate(np.asarray(m2),np.ones((7,7),np.uint8))>0; full=cv2.dilate(mk,np.ones((9,9),np.uint8))>0
    nv=np.array([0.70,-0.72]); clean=a.copy(); ys,xs=np.nonzero(full)
    for y,x in zip(ys,xs):
        o=np.array([-34,0]) if grip[y,x] else np.array([46,0])
        sx=int(np.clip(x+o[0],0,W-1)); sy=int(np.clip(y+o[1],0,H-1)); clean[y,x]=a[sy,sx]
    soft=cv2.GaussianBlur(full.astype(np.float32),(0,0),1.5)[...,None]
    clean=(cv2.GaussianBlur(clean,(0,0),0.8)*soft+a*(1-soft)).astype(np.uint8)
    clean=np.where(full[...,None],clean,a)
    m3=Image.new('L',(W,H),0); d3=ImageDraw.Draw(m3); d3.line([(677,276),(499,101)],fill=255,width=15); d3.line([(640,300),(708,236)],fill=255,width=11)
    d3.line([(680,270),(737,364)],fill=255,width=16); d3.ellipse([722,346,746,370],fill=255)
    f=a.astype(int); junk=((f[...,1]>f[...,0]+15)|(f.sum(2)>600)); mk=np.where(junk,0,np.asarray(m3)).astype(np.uint8)
    spr=np.dstack([a,mk]); return Image.fromarray(clean), Image.fromarray(spr,'RGBA')
def place(spr,A,u,size):
    """move the sprite with the stroke: the same affine map the Arc uses for the blade at sweep u"""
    import math
    a=-A.sw*(1-u); R=np.array([[math.cos(a),-math.sin(a)],[math.sin(a),math.cos(a)]])
    F=A.M@R@A.Mi; P=A.P; t=P-F@P   # x' = F x + t ; PIL wants inverse
    Fi=np.linalg.inv(F); ti=-Fi@t
    return spr.transform(size,Image.AFFINE,(Fi[0,0],Fi[0,1],ti[0],Fi[1,0],Fi[1,1],ti[1]),resample=Image.BICUBIC)
