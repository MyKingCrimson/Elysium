from PIL import Image, ImageDraw, ImageFont, ImageChops, ImageStat
import os,shutil,subprocess
f=ImageFont.truetype('/tmp/g.ttf',34); shutil.rmtree('j_F',ignore_errors=True); os.mkdir('j_F'); k=0; D=[];last=None
for n,N,CAP in (('R0',348,[(30,84,'Round the last rope, up hand over hand'),(146,214,'At the masthead: lookout'),(232,286,'Let go, slide down')]),('R1',96,[(4,60,'Lashed close: from rail to deck in one stride')]),('R2',132,[(4,64,'Further off: the hands catch her rail'),])):
    for i in range(N):
        im=Image.open(f'j_{n}/{i:04d}.jpg').convert('RGBA')
        s=im.convert('L').resize((320,180)); D.append((n,i,ImageStat.Stat(ImageChops.difference(s,last)).mean[0] if last and i else None)); last=s
        for a,b,t in CAP:
            o=min(1,(i-a+1)/6,(b-i+1)/6)
            if o>0:
                l=Image.new('RGBA',im.size,(0,0,0,0)); d=ImageDraw.Draw(l); w=d.textlength(t,font=f); x=(1280-w)/2
                d.rectangle((x-22,628,x+w+22,682),fill=(16,15,18,int(175*o))); d.text((x,634),t,font=f,fill=(240,232,214,int(255*o))); im=Image.alpha_composite(im,l)
        im.convert('RGB').save(f'j_F/{k:04d}.jpg',quality=95); k+=1
subprocess.run('ffmpeg -v error -y -framerate 24 -i j_F/%04d.jpg -c:v libx264 -preset slow -crf 22 -pix_fmt yuv420p -movflags +faststart /tmp/film.mp4',shell=True,check=True); print(k,os.path.getsize('/tmp/film.mp4'))
for j in range(2,len(D)-2):
    v=[D[q][2] for q in (j-2,j-1,j,j+1,j+2)]
    if None in v: continue
    m=(v[0]+v[1]+v[3]+v[4])/4
    if abs(v[2]-m)>.3*m+.6: print(D[j][0],D[j][1],[round(x,1) for x in v])
