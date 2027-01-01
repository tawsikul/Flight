# A small seamless picture of billows for the smoke shader: two different ones in red and green (python3 tools/puff_noise.py)
import numpy as np
from PIL import Image
N=256; r=np.random.default_rng(7)
def layer(f):      # smooth seamless noise with f bumps across, fifth-order blend
    g=r.random((f,f)); x=np.arange(N)/N*f; i=x.astype(int); t=x-i; t=t*t*t*(t*(t*6-15)+10); a=g[i%f][:,i%f]; b=g[i%f][:,(i+1)%f]; c=g[(i+1)%f][:,i%f]; d=g[(i+1)%f][:,(i+1)%f]; u=t[None,:]; v=t[:,None]
    return (a*(1-u)+b*u)*(1-v)+(c*(1-u)+d*u)*v
def billow(): 
    s=sum((1-np.abs(layer(f)*2-1))*w if k else layer(f)*w*1.3 for k,(f,w) in enumerate([(4,1),(8,.62),(16,.36),(32,.18)])); s=(s-s.mean())/s.std(); return np.clip(.5+s*.19,0,1)
im=np.stack([billow(),billow(),np.zeros((N,N))],-1); Image.fromarray((im*255).astype(np.uint8)).save('tex/puffn.png')
