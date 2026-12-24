"""Draws three original premium materials at the app's texture size (2172x724, 2 px per pt).
Usage: python3 PremiumMaterials.py Resources"""
import sys, numpy as np
from PIL import Image
W,H=2172,724; out=sys.argv[1]
Y,X=np.mgrid[0:H,0:W].astype(np.float32)
fy=np.fft.fftfreq(H*2)[:,None]; fx=np.fft.rfftfreq(W+276)[None,:]
def noise(seed,lo,hi,slope=1.0,sx=1.0,sy=1.0):
    """Band-limited noise: features between lo and hi px, stretched by sx, sy. Roughly unit variance."""
    r=np.random.default_rng(seed); f=np.hypot(fx*sx,fy*sy)+1e-9
    a=np.where((f>1/hi)&(f<1/lo),f**-slope,0)
    n=np.fft.irfft2(np.fft.rfft2(r.standard_normal((H*2,W+276)))*a,s=(H*2,W+276))[:H,:W]
    return ((n-n.mean())/n.std()).astype(np.float32)
def light(h,s,ang=-2.2):
    gy,gx=np.gradient(h); return (np.cos(ang)*gx+np.sin(ang)*gy)*s
def ramp(t,stops):
    xs=[s[0] for s in stops]; t=np.clip(t,0,1)
    return np.stack([np.interp(t,xs,[(s[1]>>k)&255 for s in stops]) for k in(16,8,0)],-1)
def save(n,a): Image.fromarray(np.clip(a,0,255).astype(np.uint8)).save(f'{out}/{n}.png')
smooth=lambda a,b,v:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))

# Gold leaf: overlapping hand-laid squares, wrinkles, and worn spots showing red clay.
r=np.random.default_rng(11); tone=np.zeros((H,W),np.float32); seam=np.zeros_like(tone); worn=np.zeros_like(tone)
edge=noise(1,5,60,1.2)*1.3; speck=noise(2,3,40,1.0)
S=232
for j in range(-1,5):
    for i in range(-1,11):
        cx=i*S+S/2+r.uniform(-9,9)+(j%2)*S*.42; cy=j*S*.86+S/2-60+r.uniform(-9,9); a=r.uniform(-.035,.035)
        u=(X-cx)*np.cos(a)+(Y-cy)*np.sin(a); v=-(X-cx)*np.sin(a)+(Y-cy)*np.cos(a)
        d=S/2+11-np.maximum(abs(u),abs(v))+edge          # distance inside the leaf
        m=d>0; g=r.uniform(-.07,.07)+u/S*r.uniform(-.10,.10)+v/S*r.uniform(-.10,.10)
        tone[m]=g[m]; seam[m]=np.exp(-d[m]/1.6)
        lap=np.exp(-((d-20)/2.2)**2); worn[m]=(lap*(speck>1.25))[m]
wr=1-np.abs(noise(3,60,700,1.2,1,.45)+noise(8,8,40)*.05); wr=np.clip(wr,0,1)**22*np.clip(noise(4,40,300)*.6-.1,0,1)
h=noise(5,8,160,1.7)*2.4+wr*2.2
t=.56+tone+light(h,.17)+seam*.16+noise(6,300,1400)*.055+noise(7,2,5,0)*.016
g=ramp(t,[(0,0x5e3a0c),(.25,0x9a6a1c),(.48,0xc99a37),(.66,0xe3bd5d),(.84,0xf6dd93),(1,0xfff6d2)])
k=(np.clip(worn+smooth(2.5,3.1,speck),0,1)*.7)[...,None]
save('GoldLeaf',g*(1-k)+np.array([142,58,34])*k)

# Crushed velvet: the pile leans different ways, so patches flip between deep shadow and sheen.
wx,wy=noise(21,70,420,1.4)*20,noise(22,70,420,1.4)*20
def warp(n):
    y=np.clip(Y+wy,0,H-1.01); x=np.clip(X+wx,0,W-1.01); i=y.astype(int); j=x.astype(int); v=y-i; u=x-j
    return (n[i,j]*(1-u)+n[i,j+1]*u)*(1-v)+(n[i+1,j]*(1-u)+n[i+1,j+1]*u)*v
nap=warp(noise(23,16,210,1.35,1.25,.8)); crease=warp(noise(24,22,190,1.5,1.1,.75))
lean=light(crease*14,.55,-1.2)                             # each crumple is lit on one side only
sheen=np.clip(smooth(-.6,2.6,nap)*.55+np.clip(lean,-.3,1.1)*.40+noise(25,300,1300)*.05,0,1)
pile=noise(26,2,7,0,1.0,.38)
t=.15+sheen*.72+pile*(.022+.05*sheen)+noise(27,8,30,.6)*.018
save('CrushedVelvet',ramp(t,[(0,0x1c0206),(.2,0x44070f),(.45,0x7c0f1d),(.7,0xad2032),(.88,0xc8414d),(1,0xdc6a6c)]))

# Damascus steel: folded layers bent around each other, etched to dark and bright bands.
f=Y*.55+X*.10+noise(31,150,760,1.8)*58+noise(32,40,170,1.6)*7
for a in range(26):                                         # hammered eyes, as in raindrop patterns
    q=np.random.default_rng(100+a); cx,cy,s=q.uniform(0,W),q.uniform(0,H),q.uniform(34,72)
    f+=q.choice([-1,1])*s*.95*np.exp(-(((X-cx)/1.5)**2+(Y-cy)**2)/(2*s*s))
p=f/14; b=np.sin(2*np.pi*p); layer=np.sin(np.floor(p)*12.9898)*43758.5; layer-=np.floor(layer)
edge=smooth(-.55+layer*.5,.15+layer*.5,b)
t=.19+edge*(.17+.15*layer)+light(edge,.16)+noise(33,2,60,.5,.12,1)*.022+noise(34,300,1300)*.05
save('DamascusSteel',ramp(t,[(0,0x0e1013),(.2,0x23272c),(.45,0x4a5158),(.65,0x737c85),(.85,0xa9b2ba),(1,0xe6ecf1)]))
