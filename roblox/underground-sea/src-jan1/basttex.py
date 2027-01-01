"""tinted surfaces for the bastion: in the game these are SurfaceAppearance.Color tints on pictures that are already there"""
from PIL import Image; import numpy as np,shutil
T='/tmp/k/tex/'
for n,(src,sat,mul) in dict(b_stone=('tower',.18,(.36,.39,.42)),b_rib=('basalt_col',.25,(.62,.64,.66)),b_plaster=('sinter',.25,(.44,.47,.48)),b_foot=('oldiron',.55,(.62,.50,.46)),b_green=('bell',.55,(.72,.85,.88)),b_slate=('slate',.25,(.95,1.02,1.10)),b_rock=('crag',.5,(1.25,1.3,1.35)),b_pan2=('wetrock',.10,(1.05,1.12,1.12)),b_pan=('wetrock',.12,(1.55,1.62,1.60)),b_floor=('salt',.35,(.62,.64,.64)),b_statue=('wetfold',.25,(1.6,1.65,1.65)),b_bed=('rock_beds',.5,(.55,.58,.62)),b_old=('hide',.5,(.95,.92,.86)),b_sand=('sand',.3,(.62,.65,.66))).items():
    a=np.asarray(Image.open(T+src+'.png').convert('RGB')).astype(float); g=a.mean(2,keepdims=True); a=(g+(a-g)*sat)*np.array(mul); Image.fromarray(a.clip(0,255).astype('u1')).save(T+n+'.png'); shutil.copy(T+src+'_n.png',T+n+'_n.png')
for n,(src,sat,mul) in dict(b_wet=('rock_beds',.4,(.26,.29,.32)),b_salt=('salt',.2,(.74,.76,.73)),b_old=('hide',.35,(.88,.89,.84))).items():
    a=np.asarray(Image.open(T+src+'.png').convert('RGB')).astype(float); g=a.mean(2,keepdims=True); a=(g+(a-g)*sat)*np.array(mul); Image.fromarray(a.clip(0,255).astype('u1')).save(T+n+'.png'); shutil.copy(T+src+'_n.png',T+n+'_n.png')
