exec(open(''+__import__('os').path.dirname(__file__)+'/white_d3_core.py').read())
TORSO=(318,262)
def hit_arc(): return Arc((560,290),TORSO,-1.7,phi=-0.1,k=0.6,hilt=(520,330),r0f=0.15,over=1.25)
def hit_dir():
    B=hit_arc(); a=np.array(B.pt(1,1)); b=np.array(B.pt(0.94,1)); return tuple(a-b)
def hit_ov(frame,age=0.0,g=1.0):
    ov=blank(); d=ImageDraw.Draw(ov); strokeD(d,Part(hit_arc(),g),W=0.6,cf=0.3,age=age,seed=4)
    if frame is not None: burstD(d,TORSO,60,frame=frame,dirv=hit_dir())
    return ov
def moves():
    out=[]
    for k,lab,note in [('light','Light','slim core, thickest behind the head, long gaps'),('heavy','Heavy','wider core, bent, torn tail'),('finisher','Finisher','two slim strokes, the second steeper, gap at the crossing')]:
        A=light_arc() if k=='light' else heavy_arc() if k=='heavy' else fin_arcs()[0]
        out.append(shot(draw_strike(blank(),k),lab,note,A))
    for f,lab,note in [(0,'Hit, frame 1','thin star along the cut + needles thrown through'),(2,'Hit, frame 2','broken open arc, needles fly on'),(3,'Hit, frame 3',''),(4,'Hit, frame 4','')]:
        out.append(shot(hit_ov(f,age=0 if f==0 else 0.12*f),lab,note,hit_arc()))
    sheet(out,P_OUT+'strike-white-v3-1-moves.jpg',4)
def magic():
    out=[shot(draw_strike(blank(),'light',magic=m),lab,note,light_arc()) for m,lab,note in [
        ('fire','Magic: fire','licks rooted in the edge, curling back'),('sea','Magic: sea','curls grow out of the edge, spray'),('storm','Magic: storm','forks twice as thick'),
        ('blood','Magic: blood','small dark beads, no runs'),('holy','Magic: holy (earned only)','thin gold rays')]]
    out.append(shot(draw_strike(blank(),'light',skill='double',g2=0.86),'Skill: double cut','second stroke one core width inside, 2 frames late',light_arc()))
    out.append(shot(draw_strike(blank(),'light',skill='cross'),'Skill: cross cut','',light_arc()))
    out.append(shot(draw_strike(blank(),'light',perk='keen'),'Perk: keen edge','glint runs along the edge',light_arc()))
    sheet(out,P_OUT+'strike-white-v3-2-variants.jpg',4)
if __name__=='__main__':
    w=sys.argv[1:] or ['m','v']
    if 'm' in w: moves()
    if 'v' in w: magic()
    print('ok')
