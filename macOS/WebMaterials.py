"""Draws the web app's three materials, seamless on every edge, and their swatches.
They are 2880 px square at 3 px per pt, so one covers any iPhone at the screen's own pixels.
Usage: python3 macOS/WebMaterials.py web [gold velvet damascus]"""
import sys, numpy as np
from PIL import Image
N=2880; K=1.5; out=sys.argv[1]; which=sys.argv[2:]
Y,X=np.mgrid[0:N,0:N].astype(np.float32)
fy=np.fft.fftfreq(N)[:,None].astype(np.float32); fx=np.fft.rfftfreq(N)[None,:].astype(np.float32)
def noise(seed,lo,hi,slope=1.0,sx=1.0,sy=1.0):
    r=np.random.default_rng(seed); f=np.hypot(fx*sx,fy*sy)+1e-9
    a=np.where((f>1/hi)&(f<1/lo),f**-slope,0)
    n=np.fft.irfft2(np.fft.rfft2(r.standard_normal((N,N)))*a,s=(N,N))
    return ((n-n.mean())/n.std()).astype(np.float32)
def grad(h): return (np.roll(h,-1,0)-np.roll(h,1,0))/2,(np.roll(h,-1,1)-np.roll(h,1,1))/2
def light(h,s,ang=-2.2):
    gy,gx=grad(h); return (np.cos(ang)*gx+np.sin(ang)*gy)*s*K
def ramp(t,stops):
    xs=[s[0] for s in stops]; t=np.clip(t,0,1)
    return np.stack([np.interp(t,xs,[(s[1]>>k)&255 for s in stops]) for k in(16,8,0)],-1).astype(np.float32)
def save(n,a):
    im=Image.fromarray(np.clip(a+.5,0,255).astype(np.uint8)); im.save(f'{out}/materials/{n}.webp',quality=85,method=6)
    im.crop((0,0,720,480)).resize((360,240),3).save(f'{out}/img/{n}.webp',quality=80,method=6)
smooth=lambda a,b,v:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))
def gold():
    r=np.random.default_rng(11); tone=np.zeros((N,N),np.float32); seam=np.zeros_like(tone); worn=np.zeros_like(tone)
    edge=noise(1,4,60*K,1.2)*1.3*K; speck=noise(2,3,40*K,1.0)
    S=320; R=288
    for j in range(10):
        for i in range(9):
            cx=i*S+S/2+r.uniform(-13,13)+(j%2)*S*.42; cy=j*R+R/2+r.uniform(-10,10); a=r.uniform(-.035,.035)
            dx=(X-cx+N/2)%N-N/2; dy=(Y-cy+N/2)%N-N/2
            near=np.nonzero((abs(dx)<260)&(abs(dy)<260)); dx=dx[near]; dy=dy[near]
            u=dx*np.cos(a)+dy*np.sin(a); v=-dx*np.sin(a)+dy*np.cos(a)
            d=S/2+16-np.maximum(abs(u),abs(v))+edge[near]
            m=d>0; g=r.uniform(-.07,.07)+u/S*r.uniform(-.10,.10)+v/S*r.uniform(-.10,.10)
            at=(near[0][m],near[1][m]); d=d[m]
            tone[at]=g[m]; seam[at]=np.exp(-d/2.2)
            worn[at]=np.exp(-((d-30)/3.3)**2)*(speck[at]>1.25)
    wr=1-np.abs(noise(3,60*K,700*K,1.2,1,.45)+noise(8,8,40*K)*.05); wr=np.clip(wr,0,1)**22*np.clip(noise(4,40*K,300*K)*.6-.1,0,1)
    h=noise(5,8,160*K,1.7)*2.4+wr*2.2
    t=.56+tone+light(h,.17)+seam*.16+noise(6,300*K,1400*K)*.055+noise(7,2,6,0)*.018
    g=ramp(t,[(0,0x5e3a0c),(.25,0x9a6a1c),(.48,0xc99a37),(.66,0xe3bd5d),(.84,0xf6dd93),(1,0xfff6d2)])
    k=(np.clip(worn+smooth(2.5,3.1,speck),0,1)*.7)[...,None]
    save('gold-leaf',g*(1-k)+np.array([142,58,34],np.float32)*k)
def velvet():
    wx,wy=noise(21,70*K,420*K,1.4)*20*K,noise(22,70*K,420*K,1.4)*20*K
    y=(Y+wy)%N; x=(X+wx)%N; i=y.astype(int)%N; j=x.astype(int)%N; v=y-np.floor(y); u=x-np.floor(x); i1=(i+1)%N; j1=(j+1)%N
    warp=lambda n:(n[i,j]*(1-u)+n[i,j1]*u)*(1-v)+(n[i1,j]*(1-u)+n[i1,j1]*u)*v
    nap=warp(noise(23,16*K,210*K,1.35,1.25,.8)); crease=warp(noise(24,22*K,190*K,1.5,1.1,.75))
    lean=light(crease*14,.55,-1.2)
    sheen=np.clip(smooth(-.6,2.6,nap)*.55+np.clip(lean,-.3,1.1)*.40+noise(25,300*K,1300*K)*.05,0,1)
    pile=noise(26,2,8,0,1.0,.38)
    t=.15+sheen*.72+pile*(.022+.05*sheen)+noise(27,8,30*K,.6)*.018
    save('crushed-velvet',ramp(t,[(0,0x1c0206),(.2,0x44070f),(.45,0x7c0f1d),(.7,0xad2032),(.88,0xc8414d),(1,0xdc6a6c)]))
def damascus():
    p=Y*75/N+X*15/N+(noise(31,150*K,760*K,1.8)*58+noise(32,40*K,170*K,1.6)*7)/14
    for a in range(46):
        q=np.random.default_rng(100+a); cx,cy,s=q.uniform(0,N),q.uniform(0,N),q.uniform(34,72)*K
        dx=(X-cx+N/2)%N-N/2; dy=(Y-cy+N/2)%N-N/2
        p+=q.choice([-1,1])*s/K*.95/14*np.exp(-((dx/1.5)**2+dy**2)/(2*s*s))
    b=np.sin(2*np.pi*p); layer=np.sin((np.floor(p)%15)*12.9898)*43758.5; layer-=np.floor(layer)
    edge=smooth(-.55+layer*.5,.15+layer*.5,b)
    t=.19+edge*(.17+.15*layer)+light(edge,.16)+noise(33,2,60*K,.5,.12,1)*.022+noise(34,300*K,1300*K)*.05
    save('damascus-steel',ramp(t,[(0,0x0e1013),(.2,0x23272c),(.45,0x4a5158),(.65,0x737c85),(.85,0xa9b2ba),(1,0xe6ecf1)]))
for n,f in dict(gold=gold,velvet=velvet,damascus=damascus).items():
    if not which or n in which: f()
