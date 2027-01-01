import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter
from PIL import Image
# Draws the smoke, the flame and the glow into the folder it is run in: python3 effects.py
rng=np.random.default_rng(7)
N=96
def noise(n,lo,hi,slope,seed):
    r=np.random.default_rng(seed); w=np.fft.rfftn(r.standard_normal((n,n,n)))
    f=np.fft.fftfreq(n)*n; g=np.fft.rfftfreq(n)*n
    k=np.sqrt(f[:,None,None]**2+f[None,:,None]**2+g[None,None,:]**2)
    amp=np.where((k>=lo)&(k<=hi),1/np.maximum(k,1)**slope,0)
    v=np.fft.irfftn(w*amp,(n,n,n)); return (v/v.std()).astype(np.float32)
V=noise(N,2,40,2.35,1); W=[noise(N,1,6,2.2,s) for s in(2,3,4)]
def at(v,x,y,z): return map_coordinates(v,[(x*N)%N,(y*N)%N,(z*N)%N],order=1,mode='grid-wrap')
S=128; D=72
ax=(np.arange(S)+.5)/S*2-1; az=(np.arange(D)+.5)/D*2-1
Y,X,Z=np.meshgrid(-ax,ax,az,indexing='ij')
def ss(a,b,x):
    t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def sheet(frames,name,cols):
    im=np.zeros((cols*S,cols*S,4),np.uint8)
    for i,f in enumerate(frames): r,c=divmod(i,cols); im[r*S:r*S+S,c*S:c*S+S]=f
    Image.fromarray(im).save(name,optimize=True)
# The same noise in several sizes, folded so that it bulges like a cauliflower. Each size drifts its own way.
OCT=[noise(64,1,4,1.2,20),noise(64,2,7,1.4,21),noise(64,3,12,1.5,22)]
def at6(v,x,y,z): n=64; return map_coordinates(v,[(x*n)%n,(y*n)%n,(z*n)%n],order=1,mode='grid-wrap')
WAY=rng.standard_normal((6,3)); WAY/=np.linalg.norm(WAY,axis=1)[:,None]
def billow(px,py,pz,t,freqs,drift):
    out=0; amp=1; tot=0
    for k,f in enumerate(freqs):
        d=WAY[k]*t*drift*(1+.5*k)
        out=out+amp*(1-np.abs(at6(OCT[k%3],px*f+d[0]+.17*k,py*f+d[1]+.31*k,pz*f+d[2]+.53*k))*1.25); tot+=amp; amp*=.55
    return out/tot
def smoke(t):
    R=.46+.46*(1-(1-t)**2.0)
    px,py,pz=X/R,Y/R,Z/R
    bx=at6(OCT[0],px*.10+.1*t,py*.10,pz*.10); by=at6(OCT[0],px*.10+.4,py*.10+.1*t,pz*.10+.7)
    n=billow(px+.16*bx,py+.16*by,pz,t,(.14,.30,.62),.10)
    dist=np.sqrt(px**2+py**2+pz**2)
    den=ss(0,.22+.5*t,1.0-dist+.62*(n-.45)-.10-.42*t**1.6)
    den*=1-ss(.84,.99,np.sqrt(X**2+Y**2)); den=den*(16*(1-t)**1.3+1.3)
    dz=2/D; dy=2/S
    tau=np.cumsum(den[:,:,::-1],2)[:,:,::-1]*dz
    up=np.cumsum(den,0)*dy; side=np.cumsum(den,1)*dy
    light=.42+.58*np.exp(-(up*.42+side*.16))
    w=np.exp(-(tau-den*dz))*(1-np.exp(-den*dz))
    al=w.sum(2); return al,(w*light).sum(2)/np.maximum(al,1e-4)
fr=[]
for i in range(64):
    al,col=smoke(i/63)
    al*=1-ss(.75,1,i/63)*.9
    g=np.clip(col*255*1.12,0,255); fr.append(np.dstack([g,g,g,np.clip(al,0,1)*255]).astype(np.uint8))
sheet(fr,'smoke.png',8)
# A ball of fire that tears open and burns away. White, to be coloured in the game.
fr=[]
for i in range(64):
    t=i/63; R=.50+.30*t**.7
    px,py,pz=X/R,Y/R,Z/R
    bx=at6(OCT[0],px*.16,py*.13-.35*t,pz*.16); by=at6(OCT[1],px*.12+.4,py*.10-.3*t,pz*.12+.7)
    n=0; amp=1; tot=0
    for k,f in enumerate((.17,.36,.7)):
        n=n+amp*np.abs(at6(OCT[k],px*f+.10*bx+.1*k,py*f*.6+.10*by-(.25+.1*k)*t,pz*f+.3*k)); tot+=amp; amp*=.6
    n/=tot                                                # 0 in the gaps, which open up
    den=ss(0,.45,.95-np.sqrt(px**2+py**2+pz**2)+1.15*(n-.60)-.80*t**1.5)
    den*=1-ss(.84,.99,np.sqrt(X**2+Y**2))
    e=den.sum(2)*2/D
    al=1-np.exp(-(3.4-1.2*t)*e**1.25); hot=1-np.exp(-2.2*e**1.5*(1-.4*t))
    g=np.clip(70+230*hot**1.2,0,255); fr.append(np.dstack([g,g,g,al*255]).astype(np.uint8))
sheet(fr,'flame.png',8)
# A soft glow, without an edge or steps
n=256; x=(np.arange(n)+.5)/n*2-1; r=np.hypot(*np.meshgrid(x,x)); a=np.clip(.55*np.exp(-(r/.16)**2)+.45*np.exp(-(r/.42)**2)*1.0,0,1)*(1-ss(.7,1,r))
a=np.clip(a*255+rng.random((n,n))-.5,0,255); Image.fromarray(np.dstack([np.full((n,n),255)]*3+[a]).astype(np.uint8)).save('glow.png')
