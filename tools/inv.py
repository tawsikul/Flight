# inv.py browser.png godot.png [godot exposure] [godot saturation]
# Turns the colours of the same spots back into the light the scene sent to the film (before the film curve), for the browser game's
# picture and for the Godot game's, and prints how far apart they are. Both use the same ACES curve (Hill's fit): the browser as
# curve(c*1.55) followed by a little more colour, a cool/warm split and a soft S; Godot as aces(c*exposure*1.8)/aces(white*1.8).
import sys, numpy as np
from PIL import Image
from scipy.optimize import least_squares
M1=np.array([[.59719,.35458,.04823],[.076,.90834,.01566],[.0284,.13383,.83777]]); M2=np.array([[1.60475,-.53108,-.07367],[-.10208,1.10813,-.00605],[-.00327,-.07276,1.07602]])
def hill(v): v=M1@v; a=v*(v+.0245786)-.000090537; b=v*(.983729*v+.432951)+.238081; return M2@(a/b)
def srgb(c): c=np.clip(c,0,1); return np.where(c<.0031308,12.92*c,1.055*np.maximum(c,.0031308)**(1/2.4)-.055)
def browser(c,vig):
    c=np.clip(hill(c*vig*1.55),0,1); l=c@np.array([.2126,.7152,.0722]); c=l+(c-l)*1.12; t=np.clip((l-.15)/.6,0,1); t=t*t*(3-2*t); c=c*np.array([.975,.995,1.035])*(1-t)+c*np.array([1.03,1.004,.965])*t; c=np.clip(c,0,1); c=c+(c*c*(3-2*c)-c)*.12; return srgb(c)
def grade(c):
    l=c@np.array([.2126,.7152,.0722]); c=l+(c-l)*1.12; t=np.clip((l-.15)/.6,0,1); t=t*t*(3-2*t); c=c*np.array([.975,.995,1.035])*(1-t)+c*np.array([1.03,1.004,.965])*t; c=np.clip(c,0,1); return c+(c*c*(3-2*c)-c)*.12
def godot_film(c,e,vig,white=7.0):
    w=white*1.8; wt=(w*(w+.0245786)-.000090537)/(w*(.983729*w+.432951)+.238081); return srgb(grade(np.clip(hill(c*e*1.8)/wt,0,1)*vig))
def godot(c,e,sat,white=7.0):
    w=white*1.8; wt=(w*(w+.0245786)-.000090537)/(w*(.983729*w+.432951)+.238081); c=np.clip(hill(c*e*1.8)/wt,0,1); s=srgb(c); l=s@np.array([.299,.587,.114]) if sat!=1 else 0; return np.clip(l+(s-l)*sat,0,1) if sat!=1 else s
def back(f,rgb): r=least_squares(lambda x: f(np.abs(x))-rgb, np.maximum(rgb**2.2,1e-3)*0.6, xtol=1e-10); return np.abs(r.x)
pts={'sky top':(700,60),'sky mid':(600,150),'mount rock':(640,290),'mount green':(250,300),'tarmac near':(800,620),'tarmac far':(590,480),'grass L':(120,420),'grass R':(1000,430),'paint':(440,442),'wing':(600,562),'shadow':(455,610),'hangar':(870,362)}
def avg(im,p): x,y=p; return np.array([im.getpixel((x+i,y+j)) for i in range(-3,4) for j in range(-3,4)]).mean(0)/255
A=Image.open(sys.argv[1]).convert('RGB'); B=Image.open(sys.argv[2]).convert('RGB'); e=float(sys.argv[3]) if len(sys.argv)>3 else 0.861; sat=float(sys.argv[4]) if len(sys.argv)>4 else 1.0
print('%-12s %-20s %-20s %s'%('', 'browser scene light', 'godot scene light', 'browser / godot'))
for k,p in pts.items():
    vig=1-(((p[0]/1180-.5)**2+(p[1]/820-.5)**2))*.34; a=back(lambda c: browser(c,vig), avg(A,p)); b=back((lambda c: godot_film(c,e,vig)) if sat<0 else (lambda c: godot(c,e,sat)), avg(B,p))
    print('%-12s %-20s %-20s %s'%(k, ' '.join('%.3f'%v for v in a), ' '.join('%.3f'%v for v in b), ' '.join('%.2f'%v for v in a/np.maximum(b,1e-4))))
