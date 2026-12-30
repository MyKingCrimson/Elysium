import sys; from back import lay; from PIL import Image
W={'thresher':['#a7a3c4','#6f6d92','#3a3860'],'cobbleshark':['#f3e9a6','#bfc06a','#7e8f45'],'kraken':['#e7c4a0','#9c7490','#4c3059'],'ray':['#d9fbe6','#79d4c6','#2f9598'],'saltdrake':['#d3bd94','#94795a','#4d3a2c'],'whale':['#cfe0c0','#8db09a','#3f6a66'],'caskbreaker':['#9cc06c','#3c8452','#12503a'],'seal':['#ffffff','#cfe6e0','#8dbab8'],'viper':['#23504a','#12302e','#081616']}
n=sys.argv[1:]; c=Image.new('RGB',(1300,500*len(n)))
for i,m in enumerate(n):
    for k,x in ((0,0),(1,800)): c.paste(lay(f'/tmp/sa/{m}_{k}.png',W[m],i+2),(x,500*i))
c.save('/tmp/sa/v.jpg',quality=90)
