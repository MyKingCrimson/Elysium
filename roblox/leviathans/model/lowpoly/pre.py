from PIL import Image; import sys
f=[int(float(x)*24) for x in sys.argv[2].split(',')]; im=Image.new('RGB',(1460,280*((len(f)+2)//3)))
for i,a in enumerate(f): im.paste(Image.open(f'/tmp/g/f_{sys.argv[1]}/p{a:04d}.png').convert('RGB'),((i%3)*490,(i//3)*280))
im.save(f'/tmp/g/pre_{sys.argv[1]}.png'); print('ok')
