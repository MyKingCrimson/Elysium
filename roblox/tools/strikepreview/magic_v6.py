# Magic strikes v6: energy, not objects: strands, gaps, tapered tails (critic notes Dec 21 23:05 UTC)
exec(open(''+__import__('os').path.dirname(__file__)+'/magic_v5.py').read().rsplit("if __name__",1)[0])
PAL5['holy']=((226,198,138),(246,228,182),(255,250,236))
def layered2(d,B,u0,u1,inner,pal,rnd,hotw=0.18,gaps=4,tear=0.0):
    deep,body,hot=pal
    if u0>=u1-0.03: return
    ramp=lambda u: min(1,max(0,(u-u0)/0.24))**1.3
    inn=lambda u: 1-(1-inner(u))*ramp(u)
    mid=lambda u: 1-(1-inn(u))*0.68
    d.polygon(poly(B,u0,u1,mid,lambda u:1.0,n=140,lag=0.04),fill=body+(255,))
    for k in range(10):  # the deep shade breaks into strands on the inner side
        c=rnd.uniform(0.3,1.0); a=max(u0,rnd.uniform(u0,u0+0.5*(u1-u0))); b=min(0.97,a+rnd.uniform(0.15,0.55))
        if b-a<0.05: continue
        taper_line(d,[B.pt(u,mid(u)-(mid(u)-inn(u))*c) for u in np.linspace(a,b,26)],rnd.choice([1.5,2,3,4,5]),deep,int(rnd.uniform(190,255)))
    d.polygon(poly(B,u0+0.06,u1,lambda u:1-(1-inn(u))*hotw,lambda u:0.993,n=120,lag=0.02),fill=hot+(255,))
    for k in range(gaps):  # long gaps through the body along the sweep
        tt=rnd.uniform(0.25,0.9); a=rnd.uniform(u0+0.05,u0+0.4*(u1-u0)); b=min(0.95,a+rnd.uniform(0.2,0.45))
        if b-a>0.06: taper_line(d,[B.pt(u,1-(1-mid(u))*tt) for u in np.linspace(a,b,30)],rnd.choice([1,1.5,2]),(0,0,0),0)
    for k in range(int(tear*6)):  # body torn open near the tail
        a=rnd.uniform(u0+0.02,u0+0.18); b=a+rnd.uniform(0.05,0.12); tt=rnd.uniform(0.2,0.8)
        taper_line(d,[B.pt(u,1-(1-mid(u))*tt) for u in np.linspace(a,b,14)],rnd.uniform(3,6),(0,0,0),0)
    d.line([B.pt(u,1.0) for u in np.linspace(u0+0.15,0.995,40)],fill=WHITE+(255,),width=S)
def s_fire(ov,B,Wd,cf,g,age,rnd,pal):
    deep,body,hot=pal; cu=0.3+age*0.8; bf=bumpf(cu); inner=lambda u:1-cf*Wd*1.2*bf(u)
    ov=tight_glow(ov,B,(214,90,40),inner,cu+0.08,0.97); d=ImageDraw.Draw(ov)
    strokeD(d,B,col=deep,W=Wd,cf=0.0,age=age,seed=7,torn=1,ecol=deep,tailcol=deep)
    centres=[rnd.uniform(0.36,0.46),rnd.uniform(0.55,0.64),rnd.uniform(0.72,0.8),rnd.uniform(0.88,0.95)]
    for cc in centres:
        for i in range(rnd.randint(3,6)):
            u=cc+rnd.uniform(-0.05,0.05); life=1-age*2.6*(1.25-u)
            if life<=0 or u>g+0.02: continue
            r0=np.array(B.pt(u,0.985)); bk=np.array(B.pt(u-0.08,0.985))-r0; bk/=np.linalg.norm(bk)+1e-6
            Hh=rnd.choice([40,60,80,120,170])*rnd.uniform(0.85,1.15)*S*(0.5+u*0.6)*life; rise=age*40*S; base=rnd.uniform(10,20)*S*(0.6+0.4*life); ph=rnd.uniform(0,6)
            c=[r0+np.array([0,-Hh*s*0.75-rise*s])+bk*Hh*0.8*s**1.3+np.array([math.sin(s*8+ph)*5*S*s,0]) for s in np.linspace(0,1,20)]
            lw=[];rw=[]
            for k in range(len(c)):
                s=k/(len(c)-1); tg=c[min(k+1,len(c)-1)]-c[max(k-1,0)]; tg/=np.linalg.norm(tg)+1e-6; nv=np.array([-tg[1],tg[0]])
                w=base*(1-s)**0.8*(1+0.3*math.sin(s*10+ph)); lw.append(c[k]+nv*w/2); rw.append(c[k]-nv*w/2)
            for col_,f,cut in ((deep,1.0,1.0),(body,0.62,0.85),(hot,0.25,0.5)):
                n_=max(2,int(len(c)*cut)); L_=[tuple(c[k]+(lw[k]-c[k])*f) for k in range(n_)]; R_=[tuple(c[k]+(rw[k]-c[k])*f) for k in range(n_)]
                d.polygon(L_+R_[::-1],fill=col_+(int(240*min(1,life*1.3)),))
    layered2(d,B,cu,1,inner,pal,rnd,gaps=4 if Wd<0.6 else 6,tear=1.0 if Wd<0.6 else 1.5)
    for i in range(14):
        u=rnd.uniform(0.15,0.95)
        if u<cu-0.15: continue
        x,y=B.pt(u-rnd.uniform(0,0.1),rnd.uniform(1.0,1.4)); y-=age*60*S; r=rnd.uniform(1,2.4)*S
        d.ellipse([x-r,y-r,x+r,y+r],fill=rnd.choice([hot,body])+(255,))
    return ov
def s_sea(ov,B,Wd,cf,g,age,rnd,pal):
    """4-6 water ribbons that run together at the head and separate behind; one crest at the tail; torn foam"""
    deep,body,hot=pal; cu=0.15+age*0.8
    ov=tight_glow(ov,B,body,lambda u:1-Wd*0.35,max(cu+0.1,0.35),0.95,op=70); d=ImageDraw.Draw(ov)
    n=rnd.choice([5,6]); big=1.3 if Wd>0.6 else 1.0
    for i in range(n):
        sep=(i+0.5)/n*Wd*0.62; th=rnd.uniform(0.025,0.06)*big; a=cu+rnd.uniform(0,0.12); ph=rnd.uniform(0,6)
        if a>0.95: continue
        cen=lambda u,sep=sep,ph=ph: 1-0.02-sep*((1-u)/(1-cu+1e-3))**1.1+0.012*math.sin(u*16+ph)
        wid=lambda u,th=th,a=a: th*min(1,(u-a)/0.2)*(0.4+0.6*(1-u)**0.3)
        col=[hot,body,body,deep,deep,deep][min(5,i)]
        d.polygon(poly(B,a,1,lambda u,cen=cen,wid=wid:cen(u)-wid(u)/2,lambda u,cen=cen,wid=wid:cen(u)+wid(u)/2,n=100),fill=col+(int(rnd.uniform(215,255)),))
    d.line([B.pt(u,0.995) for u in np.linspace(min(0.9,cu+0.2),0.995,30)],fill=WHITE+(255,),width=S)
    if cu<0.6:  # the crest grows out of the top ribbon at full width and curls over towards the tail
        us_=cu+0.22; hgt=0.15*big*(1-age*0.7)
        lip=[B.pt(us_-0.2*s,0.975+hgt*math.sin(math.pi*min(1,s*1.15))**0.8-0.1*s**3) for s in np.linspace(0,1,34)]
        for k in range(len(lip)-1):
            s=k/(len(lip)-1); w=max(1,int(S*(30*big*(1-s)**0.6+1)))
            d.line([lip[k],lip[k+1]],fill=body+(255,),width=w)
            d.line([lip[k],lip[k+1]],fill=hot+(255,),width=max(1,int(w*0.35)))
        x,y=lip[-1]
        for k in range(16):  # foam on the lip
            r=rnd.uniform(1.5,4)*S; xx=x+rnd.uniform(-18,8)*S; yy=y+rnd.uniform(-10,14)*S; d.ellipse([xx-r,yy-r,xx+r,yy+r],fill=rnd.choice([WHITE,hot])+(int(rnd.uniform(170,255)),))
    return ov
def s_storm(ov,B,Wd,cf,g,age,rnd,pal):
    deep,body,hot=pal; cu=0.12+age*0.85
    if cu>=0.97: return ov
    n_=int(7+12*(1-cu)); us=np.sort(np.concatenate([[cu,0.995],[rnd.uniform(cu,0.99) for _ in range(n_)]])); pts=[]
    for i,u in enumerate(us):
        t=0.86+(1 if i%2 else -1)*rnd.uniform(0.01,0.13); pts.append(B.pt(u,t if u<0.99 else 1.0))
    L=Image.new('RGBA',(ov.width//4,ov.height//4),(0,0,0,0)); dl=ImageDraw.Draw(L); dl.line([(x/4,y/4) for x,y in pts],fill=body+(150,),width=6); L=L.filter(ImageFilter.GaussianBlur(3)).resize(ov.size,Image.BILINEAR); ov=Image.alpha_composite(ov,L); d=ImageDraw.Draw(ov)
    big=1.2 if Wd>0.6 else 1
    for k in range(len(pts)-1):  # thick at the head, hairline at the tail
        f=(us[k]-cu)/(1-cu); w=(0.5+3.5*f**1.2)*big
        d.line([pts[k],pts[k+1]],fill=deep+(255,),width=max(1,int(w*2.6*S))); d.line([pts[k],pts[k+1]],fill=body+(255,),width=max(1,int(w*1.6*S))); d.line([pts[k],pts[k+1]],fill=WHITE+(255,),width=max(1,int(w*0.6*S)))
    for b in range(3):
        k=rnd.randint(2,len(pts)-3); u=us[k]; sg=rnd.choice([1,-1]); br=[pts[k]]
        for j,s in enumerate(np.linspace(0.3,1,4)): br.append(B.pt(u-0.1*s,0.86+sg*0.22*s+(0.04 if j%2 else -0.04)))
        d.line(br,fill=body+(255,),width=int(2.5*S)); d.line(br,fill=WHITE+(255,),width=S)
    return ov
def s_blood(ov,B,Wd,cf,g,age,rnd,pal):
    """one continuous whip line that bends back on itself at the tail, a thin strand twisting round it"""
    deep,body,hot=pal; cu=0.25+age*0.8
    if cu>=0.96: return ov
    d=ImageDraw.Draw(ov); big=1.3 if Wd>0.6 else 1.0
    main=[(u,0.96) for u in np.linspace(0.995,cu,60)]
    hook=[(cu-0.07*math.sin(a),0.96-0.16*big*(1-math.cos(a))) for a in np.linspace(0,math.pi*0.95,30)]
    path=[B.pt(u,t) for u,t in main+hook][::-1]
    taper_line(d,path,12*big,deep,255); taper_line(d,path,5*big,body,255)
    tw=[(u,t+0.05*math.sin((u-cu)*14.7)) for u,t in main]
    taper_line(d,[B.pt(u,t) for u,t in tw][::-1],2.2,hot,235)
    for i in range(5):
        u=rnd.uniform(max(cu,0.25),0.55); x,y=B.pt(u,rnd.uniform(0.85,0.97)); y+=rnd.uniform(8,30)*S+age*40*S; r=rnd.uniform(2,3)*S
        d.ellipse([x-r,y-r,x+r,y+r*1.15],fill=deep+(240,))
    return ov
def s_holy(ov,B,Wd,cf,g,age,rnd,pal):
    """clean narrow blade of light; the inner side fades out; 3-5 short rays only in the first frames"""
    deep,body,hot=pal; cu=0.3+age*0.8; bf=bumpf(cu,pk=0.8,end=0.25)
    ov=tight_glow(ov,B,(255,226,160),lambda u:1-Wd*0.26*bf(u),cu+0.05,0.98,op=100,blur=2); d=ImageDraw.Draw(ov)
    for f,col,op in [(1.0,deep,70),(0.8,deep,120),(0.6,body,190),(0.4,body,255),(0.18,hot,255)]:
        d.polygon(poly(B,cu,1,lambda u,f=f:1-Wd*0.26*bf(u)*f,lambda u:1.0,n=120,lag=0.04),fill=col+(op,))
    d.line([B.pt(u,1.0) for u in np.linspace(cu+0.1,0.995,40)],fill=WHITE+(255,),width=S)
    if age==0 and g>=0.5:
        hx,hy=B.pt(1.0,1.0); bx,by=B.pt(0.97,1.0); a=math.atan2(hy-by,hx-bx)
        for i in range(rnd.randint(3,6)):
            aa=a+rnd.uniform(-0.5,0.5); L=rnd.uniform(18,48)*S
            taper_line(d,[(hx+math.cos(aa)*L*s,hy+math.sin(aa)*L*s) for s in np.linspace(0,1,10)],2.5,hot,235)
        glint(d,B.pt(0.7,1.0),14*S,220)
    return ov
SCHOOL={'fire':s_fire,'sea':s_sea,'storm':s_storm,'blood':s_blood,'holy':s_holy}
NOTES={'fire':'tongues in 2-3 clumps, 1:3 heights, body tears near the tail','sea':'5-6 water ribbons meeting at the head, one crest at the tail','storm':'thick at the head, hairline at the tail',
 'blood':'one whip line bending back on itself, a strand twisting round','holy':'pale gold to white, inner side fades, 3-5 short rays'}
if __name__=='__main__':
    out=[mpanel('light',m,'Magic: '+m+' (light)',NOTES[m]) for m in PAL5]+[mpanel('heavy',m,'Magic: '+m+' (heavy)','') for m in PAL5]
    sheet(out,P_OUT+'strike-magic-v6.jpg',5); print('ok')
