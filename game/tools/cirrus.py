# thin high clouds: one picture that repeats, streaks drawn out by the wind and curled a little (our own sums)
import numpy as np
from PIL import Image
S=1024; rng=np.random.default_rng(5); fy=np.fft.fftfreq(S)[:,None]*S; fx=np.fft.fftfreq(S)[None,:]*S
def field(sx,sy,p,lo=1):   # noise whose grain is longer one way
    r=np.sqrt((fx*sx)**2+(fy*sy)**2); a=np.where(r>lo,r+1e-9,1e9)**(-p); f=np.fft.ifft2(np.fft.fft2(rng.normal(size=(S,S)))*a).real; return (f-f.mean())/f.std()
def warp(a,dx,dy):
    y,x=np.mgrid[0:S,0:S]; X=x+dx; Y=y+dy; x0=np.floor(X).astype(int); y0=np.floor(Y).astype(int); u=X-x0; v=Y-y0; g=lambda i,j:a[j%S,i%S]
    return (g(x0,y0)*(1-u)+g(x0+1,y0)*u)*(1-v)+(g(x0,y0+1)*(1-u)+g(x0+1,y0+1)*u)*v
big=field(1,1,1.9); cx=field(1,1,2.2)*46; cy=field(1,1,2.2)*46
st=warp(field(4.5,1,1.45,3),cx,cy)*0.6+warp(field(9,1,1.2,8),cx*1.2,cy*1.2)*0.4
ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
m=ss(-0.5,1.3,big); d=ss(0.0,2.3,st+m*0.9-0.35)*m
Image.fromarray((np.clip(d,0,1)*255).astype('uint8')).save('/home/claude/fg/game/tex/cirrus.webp',quality=86); print(d.mean())
