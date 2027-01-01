# the pilot: a real human shape from the CC0 MakeHuman data, dressed, with a simple skeleton
import sys,json,gzip,base64,struct,subprocess,numpy as np; sys.path.insert(0,'/home/claude/models'); import mhp; from PIL import Image; from ac import load as acload
OUT='/tmp/man2/'; TX=mhp.A+'textures/'; NP={'Uint32Array':np.uint32,'Uint16Array':np.uint16,'Uint8Array':np.uint8,'Float32Array':np.float32}
def pack(f): h,b,o=mhp.load(f); return h['meta'],{a['name']:np.frombuffer(b,NP[a['type']],a['length'],o+a['offset']) for a in h['arrays']}
BM,BA=pack('base.pack'); TM,TA=pack('targets.pack'); BASE=BA['positions'].reshape(-1,3).astype(float)
def target(n):
    s,c,k=TM['targets'][n]; q=slice(s,s+c); i=TA['idx'][q].astype(np.uint32).cumsum().astype(np.uint16).astype(int); f=lambda a:((TA[a+'lo'][q].astype(np.int32)|(TA[a+'hi'][q].astype(np.int32)<<8)).cumsum().astype(np.uint16).astype(np.int16)*k); D=np.zeros_like(BASE); D[i]=np.stack([f('x'),f('y'),f('z')],1); return D
V=BASE.copy()
SHAPE=[('macrodetails/universal-male-young-maxmuscle-averageweight',1.0),('macrodetails/caucasian-male-young',.34),('macrodetails/asian-male-young',.33),('macrodetails/african-male-young',.33),
 ('macrodetails/proportions/male-young-maxmuscle-averageweight-idealproportions',.8),('torso/torso-vshape-incr',.30),('torso/torso-muscle-pectoral-incr',.5),('torso/torso-muscle-dorsi-incr',.2),('stomach/stomach-tone-incr',.6),('neck/neck-scale-horiz-incr',.35),('neck/neck-scale-depth-incr',.25),
 ('chin/chin-width-incr',.45),('chin/chin-bones-incr',.4),('chin/chin-prominent-incr',.25),('head/head-square',.25),('head/head-fat-decr',.3)]+[('armslegs/%s-%s'%(s,k),w) for s in 'lr' for k,w in (('upperarm-muscle-incr',.6),('upperarm-shoulder-muscle-incr',.35),('lowerarm-muscle-incr',.6),('upperleg-muscle-incr',.35),('lowerleg-muscle-incr',.35))]
for n,w in(SHAPE):
    if n in TM['targets']: V=V+target(n)*w
    else: print('no',n)
J=lambda n:V[BM['joints'][n]].mean(0)
KEEP=[('hips',None,['root','pelvis.L','pelvis.R','spine05'],'spine05'),('spine','hips',['spine04','spine03'],'spine04'),('chest','spine',['spine02','spine01','breast.L','breast.R'],'spine02'),('neck','chest',['neck01','neck02','neck03'],'neck01'),('head','neck',['head'],'head')]
for s in 'LR': KEEP+=[('clav'+s,'chest',['clavicle.'+s],'clavicle.'+s),('sho'+s,'clav'+s,['shoulder01.'+s],'shoulder01.'+s),('arm'+s,'clav'+s,['upperarm01.'+s,'upperarm02.'+s],'upperarm01.'+s),('fore'+s,'arm'+s,['lowerarm01.'+s],'lowerarm01.'+s),('twi'+s,'fore'+s,['lowerarm02.'+s],'lowerarm02.'+s),('hand'+s,'fore'+s,['wrist.'+s]+['metacarpal%d.%s'%(k,s) for k in(1,2,3,4)],'wrist.'+s),*[('f%d%d%s'%(k,j,s),('hand' if j==1 else 'f%d%d'%(k,j-1))+s,['finger%d-%d.%s'%(k,j,s)],'finger%d-%d.%s'%(k,j,s)) for k in(1,2,3,4,5) for j in(1,2,3)],('leg'+s,'hips',['upperleg01.'+s,'upperleg02.'+s],'upperleg01.'+s),('shin'+s,'leg'+s,['lowerleg01.'+s,'lowerleg02.'+s],'lowerleg01.'+s),('foot'+s,'shin'+s,['foot.'+s],'foot.'+s),('toe'+s,'foot'+s,['toe%d-1.%s'%(k,s) for k in range(1,6)],'toe2-1.'+s)]
ix={}; par={b['name']:b['parent'] for b in BM['bones']}
for i,(n,p,l,h) in enumerate(KEEP):
    for b in l: ix[b]=i
def keep(b):
    while b not in ix: b=par[b]
    return ix[b]
BI=np.array([keep(b['name']) for b in BM['bones']]); W=np.zeros((len(V),len(KEEP)))
for i in range(len(V)):
    a,b=BA['wOff'][i],BA['wOff'][i+1]
    for k in range(a,b): W[i,BI[BA['wBone'][k]]]+=BA['wVal'][k]
W/=np.maximum(W.sum(1,keepdims=True),1e-9); W[W.sum(1)<.5,0]=1
low=V[:13380,1].min(); G=lambda v:np.stack([-v[...,0],v[...,1]-low,-v[...,2]],-1)*.1*1.06            # metres, feet on the ground, looking along -z
BONES=[dict(name=n,parent=p,p=[round(float(x),4) for x in G(J(h+'____head'))]) for n,p,l,h in KEEP]; 
OLDB={b['name']:b['p'] for b in json.load(open('/home/claude/fg/people-orig/man-ga.json' if __import__('os').path.exists('/home/claude/fg/people-orig/man-ga.json') else '/home/claude/fg/game/people/man-ga.json'))['bones']}; NEWB={b['name']:b['p'] for b in BONES}
_lm=['footL','shinL','hips','chest','neck','head']; _new=[0]+[NEWB[n][1] for n in _lm]+[NEWB['head'][1]+.2]; _old=[0]+[OLDB[n][1] for n in _lm]+[OLDB['head'][1]+.2]
def oldy(y): return np.interp(y,_new,_old)      # the uniform's belts, pockets and badges were placed on the first body: where that height sits on this one
PALM={}
for s in 'LR':
    w,a,b,t=[G(J(n+'.'+s+'____head')) for n in('wrist','finger2-1','finger5-1','finger1-3')]; n=np.cross((a+b)/2-w,a-b); n/=np.linalg.norm(n); PALM[s]=[round(float(x),4) for x in n*np.sign((t-w)@n)]
ENDS={s:[[round(float(x),4) for x in G(J('finger%d-3.%s____tail'%(k,s)))] for k in(1,2,3,4,5)] for s in 'LR'}; print('palm',PALM); print('height',round(float(G(V[:13380]).max(0)[1]),3),{b['name']:b['p'] for b in BONES if b['name'] in('head','handL','armL','legL','shinL','footL','hips')})
def fit(meta,a):                          # clothes hang on three points of the body each
    r=a['refs'].reshape(-1,3); w=a['weights'].reshape(-1,3); of=a['offsets'].reshape(-1,3); s=np.array([abs(V[i,k]-V[j,k])/d for k,(i,j,d) in enumerate(meta['scale'])]) if meta.get('scale') and meta['scale'][0] else np.ones(3)
    return (V[r]*w[...,None]).sum(1)+of*s,(W[r]*w[...,None]).sum(1)
def tris(sizes,fv,fu):
    I=[];U=[];o=0; sizes=[int(x) for x in sizes]
    for n in sizes:
        q=fv[o:o+n]; t=fu[o:o+n]; o+=n
        for k in range(1,n-1):
            a=(0,k,k+1)
            if len({q[j] for j in a})==3: I.append([q[j] for j in a]); U.append([t[j] for j in a])
    return np.array(I),np.array(U)
def smooth(P,I): n=np.cross(P[I[:,1]]-P[I[:,0]],P[I[:,2]]-P[I[:,0]]); N=np.zeros_like(P); [np.add.at(N,I[:,k],n) for k in range(3)]; return N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-12)
def piece(mat,P,w,I,U,uv):
    P=G(P); N=smooth(P,I); key=np.stack([I.reshape(-1),U.reshape(-1)],1); _,i,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); v,u=key[i].T; wt=w[v]; o=np.argsort(-wt,1)[:,:4]; q=np.take_along_axis(wt,o,1); q/=q.sum(1,keepdims=True); q8=np.round(q*255).astype(int); q8[:,0]+=255-q8.sum(1); return dict(mat=mat,bone=wt.argmax(1),P=P[v],N=N[v],UV=uv[u],J=o.astype(np.uint8),W=q8.astype(np.uint8),I=inv.reshape(-1,3))
def simp(m,ratio):                       # fewer triangles where the shape allows it
    if ratio>=1: return m
    import tempfile,os; f='/tmp/simp.bin'; open(f,'wb').write(struct.pack('ii',len(m['P']),m['I'].size)+np.concatenate([m['P'],m['N'],m['UV'],m['W']/255.],1).astype(np.float32).tobytes()+m['I'].astype(np.uint32).tobytes()); subprocess.check_call(['node','/home/claude/models/node/simp.mjs',f,str(ratio)]); I=np.fromfile(f+'.out',np.uint32).reshape(-1,3); u,inv=np.unique(I,return_inverse=True)
    for k in('P','N','UV','J','W','bone'): m[k]=m[k][u]
    m['I']=inv.reshape(-1,3); return m
def slim(P):      # the top of the shoe and sock stays well inside the trouser leg
    g=G(P); out=P.copy()
    for s in 'LR':
        m=np.sign(g[:,0])==np.sign(NEWB['foot'+s][0]); A=np.array(NEWB['foot'+s]); B=np.array(NEWB['shin'+s]); tt=np.clip((g[:,1]-A[1])/(B[1]-A[1]),0,1)[:,None]; ax=A+(B-A)*tt; k=np.clip((g[:,1]-.085)/.04,0,1)[:,None]*.34*m[:,None]; d=(ax-g)*np.array([1,0,1])*k; out+=np.stack([-d[:,0],d[:,1],-d[:,2]],1)/.106
    return out
def cloth(f,mat,ratio=1):
    meta,a=pack(f); P,w=fit(meta,a); P=slim(P) if mat=='shoe' else P
    sizes=a['faceSizes'] if 'faceSizes' in a else [4]*(len(a['faceVerts'])//4); I,U=tris(sizes,a['faceVerts'],a['faceUVs']); return simp(piece(mat,P,w,I,U,a['uvs'].reshape(-1,2)),ratio),set(a['deleteVerts'].tolist()) if 'deleteVerts' in a else set()
def body(gone,ratio=.6,glove=False):      # the skin in two pieces: the head can be hidden when you look out of it
    global V; V0=V; yy=oldy(G(V)[:,1]); q4=BA['faceVerts'].reshape(-1,4); q4=q4[q4.max(1)<13380]; nn=np.zeros_like(V); fn=np.cross(V[q4[:,2]]-V[q4[:,0]],V[q4[:,3]]-V[q4[:,1]]); [np.add.at(nn,q4[:,c],fn) for c in range(4)]; nn/=np.maximum(np.linalg.norm(nn,axis=1,keepdims=True),1e-9)
    xx=np.abs(G(V)[:,0]); gap=np.clip((1.50-yy)*.55,0,1); hide=np.clip((xx-gap*.0-np.clip((yy-1.375)*.42,0,.06))/.02,0,1)*np.clip((1.49-yy)/.03,0,1)*(xx<.30); gg=G(V)
    for s in 'LR':
        a0,b0=np.array(NEWB['fore'+s]),np.array(NEWB['hand'+s]); dd=(b0-a0)/np.linalg.norm(b0-a0); up=-(gg-b0)@dd; hide=np.maximum(hide,np.clip((up-.028)/.02,0,1)*(np.sign(gg[:,0])==np.sign(b0[0]))*(xx>.28)*.75)
    V=V-nn*hide[:,None]*.17
    fv=BA['faceVerts'].reshape(-1,4); fu=BA['faceUVs'].reshape(-1,4); k=(fv.max(1)<13380)&~np.array([all(x in gone for x in q) for q in fv]); top=oldy(G(V)[fv].mean(1)[:,1])>1.36; arm=np.abs(G(V)[fv].mean(1)[:,0])>.30; out=[]
    for nm,sel in(('head',top&~arm),('hand',arm)): 
        q=k&sel; I,U=tris([4]*int(q.sum()),fv[q].reshape(-1),fu[q].reshape(-1)); m=simp(piece('skin' if nm=='head' or not glove else 'glove',V,W,I,U,BA['uvs'].reshape(-1,2)),ratio if nm=='head' else 1); m['tag']=nm; out.append(m)
    V=V0; return out
def where(m,size):                        # for every dot of a picture: which spot of the clothes it colours
    pos=np.zeros((size,size,3),np.float32); nor=np.zeros_like(pos); bn=np.full((size,size),-1); uv=m['UV']*[size,-size]+[0,size]-.5
    for t in m['I']:
        a,b,c=uv[t]; x0,y0=np.floor(np.minimum(np.minimum(a,b),c)-1).astype(int); x1,y1=np.ceil(np.maximum(np.maximum(a,b),c)+1).astype(int); x0=max(x0,0);y0=max(y0,0);x1=min(x1,size-1);y1=min(y1,size-1); d=(b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
        if abs(d)<1e-9 or x1<x0 or y1<y0: continue
        X,Y=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1)); v=((X-a[0])*(c[1]-a[1])-(c[0]-a[0])*(Y-a[1]))/d; w=((b[0]-a[0])*(Y-a[1])-(X-a[0])*(b[1]-a[1]))/d; u=1-v-w; e=.8/np.sqrt(abs(d)); k=(u>-e)&(v>-e)&(w>-e); ins=(u>=0)&(v>=0)&(w>=0); q=k&(ins|(bn[Y,X]<0)); f=np.stack([u,v,w],-1)[q]; pos[Y[q],X[q]]=f@m['P'][t]; nor[Y[q],X[q]]=f@m['N'][t]; bn[Y[q],X[q]]=m['bone'][t[0]]
    return pos,nor,bn
BN={b['name']:i for i,b in enumerate(BONES)}
def isb(bn,*names): return np.isin(bn,[BN[n+s] if n+s in BN else BN.get(n,-9) for n in names for s in('L','R')])
def box(v,a,b,e=.0015): return np.clip((v-a)/e+.5,0,1)*np.clip((b-v)/e+.5,0,1)          # soft-edged band
def mix(I,m,c): m=m[...,None]; I[...]=I*(1-m)+np.array(c,float)*m
def along(pos,a,b): A,B=np.array(BONES[BN[a]]['p']),np.array(BONES[BN[b]]['p']); d=(B-A)/np.linalg.norm(B-A); return (pos-B)@d,np.linalg.norm((pos-B)-((pos-B)@d)[...,None]*d,axis=-1)
def cloth_light(src,size):                # only the folds of the cloth, without its colour
    import cv2; g=np.asarray(Image.open(TX+src).convert('L').resize((size,size),Image.LANCZOS)).astype(np.float32); return np.clip(g/np.maximum(cv2.GaussianBlur(g,(0,0),size/28),8),.35,1.7)
def write(name,L,mats):
    chunks=[];off=0;M=[]
    def put(a):
        nonlocal off; b=a.tobytes(); at=off; chunks.append(b); off+=len(b); pad=(4-off%4)%4; chunks.append(b'\0'*pad); off+=pad; return at
    for m in L:
        mn=m['P'].min(0); s=float((m['P'].max(0)-mn).max()); p=np.concatenate([np.round((m['P']-mn)/s*65535),np.zeros((len(m['P']),1))],1).astype(np.uint16); nn=np.concatenate([np.round(m['N']*127),np.zeros((len(m['P']),1))],1).astype(np.int8); u0,v0=m['UV'].min(0); du,dv=np.maximum(np.ptp(m['UV'],axis=0),1e-5); uv=np.round((m['UV']-[u0,v0])/[du,dv]*65535).astype(np.uint16)
        M.append(dict(mat=m['mat'],tag=m.get('tag',m['mat']),n=len(m['P']),i=int(m['I'].size),p=put(p),nn=put(nn),uv=put(uv),j=put(m['J']),w=put(m['W']),ix=put(m['I'].astype(np.uint16).reshape(-1)),mn=[round(float(x),5) for x in mn],s=s,u=[float(u0),float(du),float(v0),float(dv)]))
    j=dict(head=dict(size=off,bones=BONES,palm=PALM,ends=ENDS,mats=mats,meshes=M),gz=base64.b64encode(gzip.compress(b''.join(chunks),9)).decode()); open(OUT+name+'.json','w').write(json.dumps(j,separators=(',',':'))); print(name,sum(len(m['I']) for m in L),'tris',round(len(json.dumps(j))/1e6,2),'MB',[(m['mat'],len(m['I'])) for m in L])
def img(src,dst,size,mul=None,q=84,rgba=False): 
    im=Image.open(TX+src).convert('RGBA' if rgba else 'RGB'); im=im.resize((size,size),Image.LANCZOS); a=np.asarray(im).astype(float)
    if mul is not None: a[...,:3]*=np.array(mul)
    Image.fromarray(np.clip(a,0,255).astype(np.uint8)).save(OUT+dst,quality=q,method=6)
if __name__=='__main__':
    for n,src,t in(('a','skin_young_asian_male_bare.jpg',(.80,.72,.66)),('b','skin_young_caucasian_male_bare.jpg',(1,.97,.95)),('c','skin_young_african_male_bare.jpg',(1,1,1))): img(src,'man-skin-%s.webp'%n,2048,t,q=78)
    img('eyes_darkbrown.png','man-eye.webp',256); img('eyebrows_eyebrow001.png','man-brow.webp',256,(.4,.35,.33),rgba=True); img('eyelashes_eyelashes01.png','man-lash.webp',256,(.25,.22,.2),rgba=True)
    img('hair_short01.png','man-hair1.webp',512,(.5,.45,.42),rgba=True); img('hair_short02.png','man-hair2.webp',512,(.5,.45,.42),rgba=True); img('outfit_male_casualsuit01.jpg','man-ga.webp',1024); img('outfit_male_casualsuit01_normal.jpg','man-ga-n.webp',1024,q=88); img('outfit_shoes01.jpg','man-shoe1.webp',512); img('outfit_shoes04.jpg','man-shoe4.webp',512)
    brow,_=cloth('proxies/eyebrows_eyebrow001.pack','brow'); lash,_=cloth('proxies/eyelashes_eyelashes01.pack','lash'); eye,_=cloth('proxies/eyes_low-poly.pack','eye'); face=dict(skin=dict(map='man-skin-a.webp',rough=.56),eye=dict(map='man-eye.webp',rough=.10),brow=dict(map='man-brow.webp',rough=.8,cut=1),lash=dict(map='man-lash.webp',rough=.8,cut=1)); H=[eye,brow,lash]
    hair1,_=cloth('proxies/hair_short01.pack','hair',.6); hair2,_=cloth('proxies/hair_short02.pack','hair',.6); s1,g1=cloth('proxies/outfit_male_casualsuit01.pack','suit',.62); sh1,k1=cloth('proxies/shoes_shoes01.pack','shoe',.6); sh4,k4=cloth('proxies/shoes_shoes04.pack','shoe',.6); s7,g7=cloth('proxies/outfit_male_elegantsuit01.pack','suit',.62)
    write('man-ga',body(g1|k1)+H+[hair1,s1,sh1],dict(face,hair=dict(map='man-hair1.webp',rough=.6,cut=1),suit=dict(map='man-ga.webp',nrm='man-ga-n.webp',rough=.88),shoe=dict(map='man-shoe1.webp',rough=.5)))
    # flight suit: the same cut in sage green, with zip, harness, vest, leg pockets, name tag and patches worked out from where they sit on the body
    N=2048; pos,nor,bn=where(s1,N); on=bn>=0; L=cloth_light('outfit_male_casualsuit01.jpg',N); I=np.ones((N,N,3))*np.array([80,86,64.])*(L**.42)[...,None]; x,y,z=pos[...,0]/1.13,oldy(pos[...,1]),pos[...,2]; tor=isb(bn,'hips','spine','chest','neck','clav','sho')&on; leg=isb(bn,'leg','shin')&on; front=nor[...,2]<.1; ax=np.abs(x)
    weave=1+.05*np.sin(x*2600)*np.sin(y*2600); vest=tor*box(y,1.07,1.395)*box(ax,.018,.178,.003)*(nor[...,1]<.75); mix(I,vest*.92,(58,62,45)); I*=np.where(vest>.5,.93+.12*(np.sin(y*330)>0),1)[...,None]
    for (px,py,w,h) in((-.115,1.17,.060,.085),(.115,1.17,.060,.085),(-.112,1.30,.056,.070),(.112,1.30,.056,.070)): r=np.maximum(np.abs(x-px)/w*2,np.abs(y-py)/h*2); q=tor*front; mix(I,q*np.clip((1-r)*60+.5,0,1),(74,79,58)); mix(I,q*np.clip(1-np.abs(r-1)*26,0,1)*.8,(30,32,24)); mix(I,q*box(y,py+h*.22,py+h*.25)*(np.abs(x-px)<w/2)*.7,(30,32,24))
    strap=tor*box(ax,.052+.03*(y-1.1),.096+.03*(y-1.1),.002)*(y>.98); mix(I,strap,(38,40,31)); I*=np.where(strap>.5,.9+.2*(np.sin(y*2100+x*900)>0),1)[...,None]; mix(I,tor*box(y,1.225,1.262)*(ax<.10)*front,(38,40,31)); buckle=tor*front*box(y,1.219,1.268)*box(ax,.0,.026); mix(I,buckle,(128,130,128))
    zipp=tor*front*(y<1.42)*box(ax,-.01,.0045); mix(I,zipp*(buckle<.5),(88,84,70)); I*=np.where((zipp>.5)&(np.sin(y*1700)>0),.6,1)[...,None]; mix(I,tor*box(y,.985,1.03),(40,42,33))
    for sd in 'LR':
        t,r=along(pos,'leg'+sd,'shin'+sd); q=(bn==BN['leg'+sd])|(bn==BN['shin'+sd]); d=x-np.array(BONES[BN['leg'+sd]]['p'])[0]; out=nor[...,0]*(-1 if sd=='L' else 1)
        for a,b,side in((-.24,-.08,1),(.10,.25,1),(-.20,-.09,0)): f=q&on&((out>.25) if side else (nor[...,2]<-.72)); e=np.minimum(t-a,b-t); mix(I,f*np.clip(e/.002,0,1),(82,88,65)); mix(I,f*np.clip(1-np.abs(e)/.004,0,1)*.8,(34,37,27)); mix(I,f*box(t,a+.022,a+.026)*.7,(34,37,27)); I[f&(np.abs(t-(a+.012))<.0035)&(np.sin(d*900)>0)]*=.55
        mix(I,(q&on)*box(t,-.045,-.018)*.0,(0,0,0)); ta,ra=along(pos,'arm'+sd,'fore'+sd); q=(bn==BN['arm'+sd])&on; c=np.array(BONES[BN['arm'+sd]]['p'])*.55+np.array(BONES[BN['fore'+sd]]['p'])*.45; R=np.linalg.norm(pos-c-np.array([(-1 if sd=='L' else 1)*.045,.035,0]),axis=-1); mix(I,q*np.clip((.040-R)/.001+.5,0,1),(24,34,66) if sd=='L' else (120,26,30)); mix(I,q*np.clip(1-np.abs(R-.037)/.002,0,1),(196,172,92)); mix(I,q*np.clip((.017-R)/.001+.5,0,1),(196,172,92) if sd=='L' else (225,222,210))
        tw,_=along(pos,'fore'+sd,'hand'+sd); mix(I,(isb(bn,'fore','twi','hand')&on&(x*(-1 if sd=='L' else 1)>0))*box(tw,-.075,-.045)*.8,(60,65,48))
    mix(I,tor*front*box(x,-.150,-.076)*box(y,1.340,1.366),(18,18,17)); g=tor*front*box(y,1.350,1.357)*box(x,-.140,-.086); mix(I,g*(np.abs(np.sin((x+.113)*420))>.25),(190,186,170)); I*=weave[...,None]; I[~on]=(70,76,57); Image.fromarray(np.clip(I,0,255).astype(np.uint8)).save(OUT+'man-jet.webp',quality=82,method=6)
    write('man-jet',body(g1|k4,glove=True)+H+[hair1,s1,sh4],dict(face,hair=dict(map='man-hair1.webp',rough=.6,cut=1),glove=dict(col=[.085,.095,.062],rough=.9),suit=dict(map='man-jet.webp',nrm='man-ga-n.webp',rough=.92),shoe=dict(map='man-shoe4.webp',rough=.55,col=[.28,.26,.25])))
    # airline captain: dark blue suit with four gold rings on each sleeve and wings on the chest
    pos,nor,bn=where(s7,N); on=bn>=0; I=np.asarray(Image.open(TX+'outfit_male_elegantsuit01.jpg').convert('RGB').resize((N,N),Image.LANCZOS)).astype(float); lum=I.mean(-1); dark=np.clip((95-lum)/40,0,1); I=I*(1-dark[...,None])+(np.array([15,19,34.])+lum[...,None]*np.array([.42,.46,.62]))*dark[...,None]; x,y,z=pos[...,0]/1.13,oldy(pos[...,1]),pos[...,2]
    for sd in 'LR':
        t,_=along(pos,'fore'+sd,'hand'+sd); q=isb(bn,'fore','twi','hand')&on&(x*(-1 if sd=='L' else 1)>0)&(dark>.4)
        for k in range(4): m=q*box(t,-.052-k*.0165-.0095,-.052-k*.0165,.0008); mix(I,m,(198,160,72)); I*=np.where((m>.5)&(np.sin(t*5200)>0),.86,1)[...,None]
    wx,wy=x+.115,y-1.315; m=(nor[...,2]<-.2)*on*isb(bn,'chest','clav','sho','spine')*np.clip((1-np.hypot(wx/.034,(wy-.10*np.abs(wx))/.0052))*6,0,1); mix(I,m,(205,170,84)); m=(nor[...,2]<-.2)*on*np.clip((.0085-np.hypot(wx,wy))/.001,0,1); mix(I,m,(215,182,96)); Image.fromarray(np.clip(I,0,255).astype(np.uint8)).save(OUT+'man-cap.webp',quality=82,method=6)
    write('man-cap',body(g7|k1)+H+[hair2,s7,sh1],dict(face,hair=dict(map='man-hair2.webp',rough=.6,cut=1),suit=dict(map='man-cap.webp',rough=.84),shoe=dict(map='man-shoe1.webp',rough=.35,col=[.10,.09,.09])))
