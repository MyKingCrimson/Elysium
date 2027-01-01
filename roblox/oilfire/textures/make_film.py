"""The picture on the film of burning oil: a tile of 512, veins of fire with black water between. Usage: python3 make_film.py"""
import os,numpy as np
from PIL import Image
N=512
def tn(per,seed):
    r=np.random.default_rng(seed); g=r.random((per,per)); y,x=np.mgrid[0:N,0:N]/N*per; i,j=y.astype(int),x.astype(int); f,h=y-i,x-j; f,h=f*f*(3-2*f),h*h*(3-2*h)
    q=lambda a,b:g[a%per,b%per]; return (q(i,j)*(1-f)+q(i+1,j)*f)*(1-h)+(q(i,j+1)*(1-f)+q(i+1,j+1)*f)*h
def fb(p,s,o=5): return sum(tn(p*2**k,s+k)*.5**k for k in range(o))/sum(.5**k for k in range(o))
def warp(a,dx,dy): y,x=np.mgrid[0:N,0:N]; return a[(y+dy*N).astype(int)%N,(x+dx*N).astype(int)%N]
ss=lambda a,b,x:np.clip((x-a)/(b-a),0,1)**2*(3-2*np.clip((x-a)/(b-a),0,1))
wx,wy=(fb(3,1)-.5)*.35,(fb(3,9)-.5)*.35
a=warp(fb(9,20,6),wx,wy); r=np.clip(1-abs(warp(fb(11,40,5),wy,wx)-.5)*6,0,1); r2=np.clip(1-abs(warp(fb(23,60,4),wx,wy)-.5)*5,0,1)
a=(a-a.mean())/a.std(); body=ss(.3,2.1,a)
# thin veins of fire, black oil and water between them; a few broader places where it burns together
f=np.clip(.80*body**1.1+.85*r**3*ss(-.9,.8,a)+.40*r2**4*ss(-.6,.8,a)-.07,0,1)**1.1
c=np.stack([.13+.87*(1-np.exp(-3.4*f**1.25)),.022+.975*f**1.5,.014+.98*f**2.2],-1)
Image.fromarray((c.clip(0,1)*255).astype(np.uint8)).save(os.path.join(os.path.dirname(os.path.abspath(__file__)),'oil_film.png'))
