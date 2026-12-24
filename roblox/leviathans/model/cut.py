import subprocess,os,glob
from PIL import Image,ImageDraw,ImageFont
O=[('goddess','The Hush','Far out, the wind dies. She has seen you.'),('mark','The Mark','Her seal opens under your hull.'),('shadow','The Shadow','Longer than your ship, and under it.'),('measure','The Measuring','She looks. Each of them asks one question.'),('lotan','Lotan','The Thunder’s Coil, western waters'),('hunt','The Hunt','One strike. The place is told before it lands.'),('board','On her back','The heart is only reached on foot.'),('rite','The Rite','Say the words before the first cut.'),('kishar','Kishar','The Drowned Shore, the Orchard’s Sea'),('shaqum','Shaqum','The White Silence, the northern ice'),('nuru','Nuru','The Drowning Lantern, the southern deep'),('stones','Low tide','An old stone circle on the eastern reefs.'),('labbu','Labbu','The Ring of Stones, when the water is back')]
f1=ImageFont.truetype('/tmp/L/sheets/fonts/'+[x for x in os.listdir('sheets/fonts') if 'inzel' in x and x.endswith(('ttf','otf','woff2'))][0],34); f2=ImageFont.truetype('/tmp/L/sheets/fonts/'+[x for x in os.listdir('sheets/fonts') if 'Gelasio-Reg' in x][0],19)
inp=[];fc=[];X=.45;off=0;prev=None
for i,(n,a,b) in enumerate(O):
    im=Image.new('RGBA',(1280,720),(0,0,0,0)); d=ImageDraw.Draw(im)
    g=Image.new('L',(1,720)); [g.putpixel((0,y),int(max(0,(y-560)/160)**1.4*120)) for y in range(720)]; im.putalpha(g.resize((1280,720))); d=ImageDraw.Draw(im)
    d.text((56,606),a,font=f1,fill=(238,233,223,255)); d.text((58,654),b,font=f2,fill=(208,202,192,255)); im.save(f'cap{i}.png')
    L=len(glob.glob(f'film/{n}_*.jpg'))/24; inp+=['-framerate','24','-i',f'film/{n}_%05d.jpg','-loop','1','-framerate','24','-t',str(L),'-i',f'cap{i}.png']
    fc.append(f'[{2*i+1}]format=rgba,fade=in:st=0.5:d=0.5:alpha=1,fade=out:st={L-.9}:d=0.4:alpha=1[c{i}];[{2*i}]format=rgba[b{i}];[b{i}][c{i}]overlay=shortest=1,format=yuv420p,fps=24,settb=1/24[v{i}]')
    if prev is None: prev='v0'; off=L-X
    else: fc.append(f'[{prev}][v{i}]xfade=fade:duration={X}:offset={off:.4f}[x{i}]'); prev=f'x{i}'; off+=L-X
T=off+X; fc.append(f'[{prev}]fade=in:st=0:d=0.8,fade=out:st={T-1:.3f}:d=1[o]')
r=subprocess.run(['ffmpeg','-y','-loglevel','error',*inp,'-filter_complex',';'.join(fc),'-map','[o]','-c:v','libx264','-crf','19','-preset','medium','-pix_fmt','yuv420p','-movflags','+faststart','film.mp4'],capture_output=True,text=True); print(r.stderr[:600],T)
