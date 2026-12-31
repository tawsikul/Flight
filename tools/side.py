# side.py out.jpg a.png b.png [c.png d.png ...] : pictures side by side in pairs, to look at
import sys
from PIL import Image
n=sys.argv[2:]; rows=(len(n)+1)//2; im=Image.new('RGB',(1180*2,820*rows))
for i,f in enumerate(n): im.paste(Image.open(f).convert('RGB').resize((1180,820)),((i%2)*1180,(i//2)*820))
k=1770/2360; im.resize((1770,int(820*rows*k))).save(sys.argv[1],quality=86)
