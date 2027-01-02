"""Adds two patches of painted grapes to the style thread's atlas (empty part), for the bunches seen from afar."""
import numpy as np;from PIL import Image;from rd import load
A=np.asarray(Image.open('vine-atlas-v1.png').convert('RGB'),float).copy();G=load('vine-shapes-v1.glb');r=np.random.default_rng(4)
def patch(x0,y0,n,w=192,h=256):
    u=G[n]['U'];c=A[(u[:,1]*1024).astype(int).clip(0,1023),(u[:,0]*1024).astype(int).clip(0,1023)];c=c.mean(0);ss=3;W,H=w*ss,h*ss;yy,xx=np.mgrid[0:H,0:W];im=np.ones((H,W,3))*c*.34;zb=np.full((H,W),-1e9);R=23*ss;P=[]
    for j in range(-1,10):
        for i in range(-1,7):P.append(((i+.5*(j%2))*37*ss+r.normal()*2*ss,j*31*ss+r.normal()*2*ss,r.uniform(.9,1.08),r.uniform(0,9)))
    for px,py,g,z in P:
        d=((xx-px)**2+(yy-py)**2)/(R*g)**2;m=d<1;h_=np.sqrt(np.clip(1-d,0,1));zz=h_*R+z*ss;k=m&(zz>zb);zb[k]=zz[k];lx,ly=(xx-px)/(R*g),(yy-py)/(R*g);s=np.clip(.52+.42*h_-.20*ly-.06*lx,.3,1.15);im[k]=(c*r.uniform(.92,1.1)*s[...,None]+np.clip(1-((lx+.3)**2+(ly+.38)**2)*18,0,1)[...,None]*38)[k]
    im=im.reshape(h,ss,w,ss,3).mean((1,3));A[y0:y0+h,x0:x0+w]=im.clip(0,255)
patch(600,256,'Grapes1_Paint');patch(600,544,'GrapesGreen_Paint');Image.fromarray(A.astype('uint8')).save('vine-atlas.png')
