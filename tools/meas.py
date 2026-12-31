# meas.py picture [picture...]: colours of the same spots of the standard runway picture (c172 on Home's runway, chase view)
import sys
from PIL import Image
pts={'sky top':(700,60),'sky mid':(600,150),'mount rock':(640,290),'mount green':(250,300),'tarmac near':(800,620),'tarmac far':(590,480),'grass L':(120,420),'grass R':(1000,430),'paint':(440,442),'wing':(600,562),'shadow':(455,610),'hangar':(870,362)}
def avg(im,p):
    x,y=p; px=[im.getpixel((x+i,y+j)) for i in range(-3,4) for j in range(-3,4)]; n=len(px); return '%3d %3d %3d'%tuple(round(sum(c[k] for c in px)/n) for k in range(3))
ims=[(a.split('/')[-1][:-4], Image.open(a).convert('RGB')) for a in sys.argv[1:]]
print('%-12s'%'', '  '.join('%-11s'%n for n,_ in ims))
for k,p in pts.items(): print('%-12s'%k, '  '.join(avg(im,p) for _,im in ims))
