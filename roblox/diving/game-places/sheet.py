"""python3 sheet.py OUT.jpg LETTERS : the game pieces, four in a row of two"""
import sys; from PIL import Image
q=sys.argv[2]; h=(len(q)+1)//2; S=Image.new('RGB',(1920,600*h)); [S.paste(Image.open(f'/tmp/gp/{l}_game.jpg').resize((960,600)),(960*(i%2),600*(i//2))) for i,l in enumerate(q)]; S.save(sys.argv[1],quality=90)
