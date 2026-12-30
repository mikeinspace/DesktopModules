#!/usr/bin/env python3
"""Draws the web app's ASMR tray twice, before and after stroking, into web/extras/asmr/.

Usage: python3 macOS/TrayPictures.py [scale] [samples]. The usual 3 and 48 take a few minutes.
It needs Blender's Python module, SciPy and Pillow: pip install bpy scipy pillow
The compartments must stay where web/js/cards/asmr.js expects them.
"""
import math
import os
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Vector
from PIL import Image, ImageEnhance
from scipy.spatial import Delaunay

K = float(sys.argv[1]) if len(sys.argv) > 1 else 3
S = int(sys.argv[2]) if len(sys.argv) > 2 else 48
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'web', 'extras', 'asmr')


def reset(w,h,samples=64,alpha=True,look='AgX - Medium High Contrast',view='AgX',exposure=0):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s=bpy.context.scene; s.render.engine='CYCLES'; c=s.cycles; c.device='CPU'; c.samples=samples; c.use_denoising=True
    try: c.denoiser='OPENIMAGEDENOISE'
    except Exception as e: print(e)
    s.render.resolution_x=w; s.render.resolution_y=h; s.render.film_transparent=alpha
    s.view_settings.view_transform=view
    try: s.view_settings.look=look
    except Exception as e: print(e)
    s.view_settings.exposure=exposure
    s.render.image_settings.file_format='PNG'; s.render.image_settings.color_mode='RGBA' if alpha else 'RGB'
    s.render.use_persistent_data=True
    w_=bpy.data.worlds.new('w'); s.world=w_; w_.use_nodes=True; return s


def world(col,st):
    b=[n for n in bpy.context.scene.world.node_tree.nodes if n.type=='BACKGROUND']
    b=b[0] if b else None
    if not b:
        nt=bpy.context.scene.world.node_tree; b=nt.nodes.new('ShaderNodeBackground'); o=nt.nodes.new('ShaderNodeOutputWorld'); nt.links.new(b.outputs[0],o.inputs[0])
    b.inputs[0].default_value=(*col,1); b.inputs[1].default_value=st


def cam(loc,to,ortho=None,lens=50):
    c=bpy.data.cameras.new('c'); o=bpy.data.objects.new('c',c); bpy.context.collection.objects.link(o); o.location=loc
    o.rotation_euler=(Vector(to)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
    if ortho: c.type='ORTHO'; c.ortho_scale=ortho
    else: c.lens=lens
    bpy.context.scene.camera=o; return o


def area(loc,to,size,power,col=(1,1,1)):
    l=bpy.data.lights.new('l','AREA'); l.energy=power; l.size=size; l.color=col; o=bpy.data.objects.new('l',l); bpy.context.collection.objects.link(o); o.location=loc
    o.rotation_euler=(Vector(to)-Vector(loc)).to_track_quat('-Z','Y').to_euler(); return o


def mesh(name,v,f,uv=None,cols=None,mat=None,smooth=True):
    m=bpy.data.meshes.new(name); m.from_pydata([tuple(map(float,x)) for x in v],[],[tuple(map(int,x)) for x in f]); m.update()
    if cols is not None:
        a=m.color_attributes.new('Col','FLOAT_COLOR','POINT'); c=np.c_[np.asarray(cols,float),np.ones(len(cols))] if np.asarray(cols).shape[1]==3 else np.asarray(cols,float); a.data.foreach_set('color',c.ravel().astype('f'))
    if uv is not None:
        u=m.uv_layers.new(name='UV'); li=np.empty(len(m.loops),'i'); m.loops.foreach_get('vertex_index',li); u.data.foreach_set('uv',np.asarray(uv)[li].ravel().astype('f'))
    if smooth: m.polygons.foreach_set('use_smooth',np.ones(len(m.polygons),bool))
    o=bpy.data.objects.new(name,m); bpy.context.collection.objects.link(o)
    if mat: m.materials.append(mat)
    return o


def grid(nu,nv,flip=False):
    i=np.arange(nu-1)[:,None]*nv+np.arange(nv-1)[None]; i=i.ravel(); f=np.c_[i,i+1,i+nv+1,i+nv]; return f[:,::-1] if flip else f


class M:
    'tiny node helper'
    def __init__(s,name):
        s.m=bpy.data.materials.new(name); s.m.use_nodes=True; s.t=s.m.node_tree; s.t.nodes.clear(); s.o=s.t.nodes.new('ShaderNodeOutputMaterial')
    def n(s,kind,**kw):
        x=s.t.nodes.new('ShaderNode'+kind)
        for k,v in kw.items():
            if k.startswith('_'): s.set(x,k[1:].replace('_',' '),v)
            else: setattr(x,k,v)
        return x
    def set(s,x,k,v):
        i=x.inputs[int(k) if k.isdigit() else k]
        if isinstance(v,bpy.types.NodeSocket): s.t.links.new(v,i)
        else:
            if isinstance(v,tuple) and len(v)==3 and i.type=='RGBA': v=(*v,1)
            i.default_value=v
    def ramp(s,fac,stops):
        r=s.n('ValToRGB'); s.set(r,'0',fac); e=r.color_ramp.elements
        while len(e)<len(stops): e.new(.5)
        for q,(p,c) in zip(e,stops): q.position=p; q.color=(*c,1) if len(c)==3 else c
        return r.outputs[0]
    def mix(s,f,a,b,blend='MIX'):
        x=s.n('MixRGB',blend_type=blend); s.set(x,'0',f); s.set(x,'1',a); s.set(x,'2',b); return x.outputs[0]
    def noise(s,scale,detail=6,rough=.55,vec=None,dist=0):
        x=s.n('TexNoise'); x.inputs['Scale'].default_value=scale; x.inputs['Detail'].default_value=detail; x.inputs['Roughness'].default_value=rough; x.inputs['Distortion'].default_value=dist
        s.set(x,'Vector',vec if vec else s.obj()); return x.outputs[0]
    def obj(s): return s.n('TexCoord').outputs['Object']
    def bump(s,h,st=.3,d=.02,nrm=None):
        b=s.n('Bump'); b.inputs['Strength'].default_value=st; b.inputs['Distance'].default_value=d; s.set(b,'Height',h)
        if nrm: s.set(b,'Normal',nrm)
        return b.outputs[0]
    def out(s,x,disp=None): s.t.links.new(x.outputs[0],s.o.inputs[0]); return s.m


def srgb(h):
    c=[int(h[i:i+2],16)/255 for i in(0,2,4)]; return tuple(x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in c)


def pbr(name,col,ro,me=0,**kw):
    m=M(name); p=m.n('BsdfPrincipled'); m.set(p,'Base Color',srgb(col) if isinstance(col,str) else col); m.set(p,'Roughness',ro); m.set(p,'Metallic',float(me))
    for k,v in kw.items(): m.set(p,k.replace('_',' '),v)
    return m.out(p)


def wood(name,a,b,c,axis=0,sc=1.,ro=.42,coat=.25):
    m=M(name); mp=m.n('Mapping'); m.set(mp,'0',m.obj()); q=[7*sc]*3; q[axis]=.5*sc; mp.inputs['Scale'].default_value=q
    n=m.noise(1.5,9,.6,mp.outputs[0],1.); f=m.noise(8,5,.7,mp.outputs[0]); col=m.mix(.35,m.ramp(n,[(.3,srgb(c)),(.48,srgb(b)),(.68,srgb(a))]),m.ramp(f,[(.3,srgb(c)),(.7,srgb(a))]))
    p=m.n('BsdfPrincipled'); m.set(p,'Base Color',col); m.set(p,'Roughness',ro); m.set(p,'Coat Weight',coat); m.set(p,'Coat Roughness',.25); m.set(p,'Normal',m.bump(f,.25,.004)); return m.out(p)


def rbox(x0,y0,x1,y1,z0,z1,r,mat,bev=.02):
    n=10; pts=[]
    for cx,cy,a0 in((x1-r,y1-r,0),(x0+r,y1-r,90),(x0+r,y0+r,180),(x1-r,y0+r,270)):
        for i in range(n+1): a=math.radians(a0+90*i/n); pts.append((cx+r*math.cos(a),cy+r*math.sin(a)))
    k=len(pts); v=[(*p,z0) for p in pts]+[(*p,z1) for p in pts]; f=[tuple(range(k,2*k)),tuple(range(k-1,-1,-1))]+[(i,(i+1)%k,k+(i+1)%k,k+i) for i in range(k)]
    m=bpy.data.meshes.new('rb'); m.from_pydata(v,[],f); o=bpy.data.objects.new('rb',m); bpy.context.collection.objects.link(o)
    if mat: m.materials.append(mat)
    if bev: q=o.modifiers.new('b','BEVEL'); q.width=bev; q.segments=4; q.limit_method='ANGLE'
    return o


def ball(r,loc,mat,sc=(1,1,1),seg=48):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r,location=loc,segments=seg,ring_count=seg//2); o=bpy.context.object; o.scale=sc; o.data.materials.append(mat); bpy.ops.object.shade_smooth(); return o


def hairs(base,tip,r,mat,cols=None):
    'thin three-sided cones from base to tip, as one mesh'
    base,tip=np.asarray(base,float),np.asarray(tip,float); n=len(base); a=np.array([0,2.09,4.19]); ring=np.c_[np.cos(a),np.sin(a),0*a]*r
    v=np.concatenate([(base[:,None]+ring[None]),(tip[:,None]+ring[None]*.55)],1).reshape(-1,3); i=np.arange(n)[:,None]*6
    f=np.concatenate([np.c_[i,i+1,i+4,i+3],np.c_[i+1,i+2,i+5,i+4],np.c_[i+2,i,i+3,i+5]]); 
    return mesh('h',v,f,cols=None if cols is None else np.repeat(cols,6,0),mat=mat)


def vcol(name,ro,me=0,**kw):
    m=M(name); p=m.n('BsdfPrincipled'); a=m.n('Attribute',attribute_name='Col'); m.set(p,'Base Color',a.outputs[0]); m.set(p,'Roughness',ro); m.set(p,'Metallic',float(me))
    for k,v in kw.items(): m.set(p,k.replace('_',' '),v)
    return m.out(p)


def tray(B):
    'One picture. B is the tray after stroking.'
    reset(int(448*K),int(280*K),S,False); world((.9,.93,1),.35); cam((2.24,1.4,9),(2.24,1.4,0),ortho=4.48)
    area((-.6,4.2,4),(2.2,1.3,0),1.6,150,(1,.93,.82)); area((5.6,3.2,3.4),(2.4,1.2,0),1.2,45,(.8,.9,1)); area((2.2,6.2,5),(2.2,1.2,0),3,70)
    W=wood('w','8a5a34','5f3a20','36200f')
    CX=[(.12+1.44*i,1.48+1.44*i) for i in range(3)]; CY=[(1.2,2.2),(.12,1.12)]
    slab=rbox(-.2,-.2,4.68,3.0,-.1,.42,.1,W,.0)
    for a,b in CX:
        for c,d in CY:
            h=rbox(a,c,b,d,.02,1,.14,None,0); q=slab.modifiers.new('x','BOOLEAN'); q.operation='DIFFERENCE'; q.object=h; h.hide_render=True
    q=slab.modifiers.new('b','BEVEL'); q.width=.018; q.segments=4; q.limit_method='ANGLE'
    def cell(i,j): return CX[i][0]-.02,CY[j][0]-.02,1.40,1.04
    # velvet
    x,y,w,h=cell(0,0); n=(160,120); u,v=np.meshgrid(np.linspace(0,w,n[0]),np.linspace(0,h,n[1]),indexing='ij'); z=.2+.035*np.sin(3.1*u+2.2*v+.5)+.025*np.sin(5.3*v-2*u)
    m=M('vel'); p=m.n('BsdfPrincipled'); nz=m.noise(90,3,.6); m.set(p,'Base Color',m.mix(.5,srgb('d1286c' if B else '7a0f3c'),m.ramp(nz,[(.35,srgb('a11a52' if B else '4c0725')),(.65,srgb('ee5c93' if B else '961a50'))]))); m.set(p,'Roughness',.85); m.set(p,'Sheen Weight',1.); m.set(p,'Sheen Roughness',.35); m.set(p,'Sheen Tint',(1,.6,.78)); m.set(p,'Normal',m.bump(nz,.5,.01))
    mesh('v',np.c_[(x+u).ravel(),(y+v).ravel(),z.ravel()],grid(n[0],n[1],True),mat=m.out(p))
    # gold foil, as creased triangles
    x,y,w,h=cell(1,0); G=np.random.default_rng(9 if B else 8); P=np.r_[G.random((330,2))*(w,h),[(0,0),(w,0),(0,h),(w,h)],np.c_[np.linspace(.1,w-.1,9),0*np.ones(9)],np.c_[np.linspace(.1,w-.1,9),h*np.ones(9)]]; D=Delaunay(P); z=.2+G.random(len(P))*.13
    o=mesh('f',np.c_[P+(x,y),z],D.simplices,mat=pbr('gold','f0bf5a',.24,1),smooth=False); q=o.modifiers.new('b','BEVEL'); q.width=.008; q.segments=2
    # sequins: overlapping discs
    x,y,w,h=cell(2,0); V=[];F=[];C=[]; a=np.linspace(0,2*np.pi,25)[:-1]; st=.1; k=0
    ca,cb=np.array(srgb('ff7a3c')),np.array(srgb('19d3c8'))
    for r in range(13):
        for c in range(17):
            px=x-.05+c*st+(r%2)*st/2; py=y-.05+r*st*.86; t=.33+G.normal()*.05; s=G.normal()*.05; X=np.cos(a)*.066;Y=np.sin(a)*.066
            V+=[(px+q,py+g*math.cos(t),.2+g*math.sin(t)*(1)+q*s) for q,g in zip(X,Y)]; F.append(tuple(range(k,k+24))); k+=24; C+=[(ca if B else cb)*(1+G.normal()*.08)]*24
    me=bpy.data.meshes.new('sq'); me.from_pydata(V,[],F); at=me.color_attributes.new('Col','FLOAT_COLOR','POINT'); at.data.foreach_set('color',np.c_[np.clip(C,0,1),np.ones(len(C))].ravel().astype('f')); me.materials.append(vcol('sq',.32,.85,Emission_Strength=0.)); o=bpy.data.objects.new('sq',me); bpy.context.collection.objects.link(o)
    # ridged maple
    x,y,w,h=cell(0,1); Mw=wood('mp','f0cf9c','dcae72','b98247',1,1.4,.38)
    for i in range(17): 
        bpy.ops.mesh.primitive_cylinder_add(radius=.041,depth=h,location=(x+.03+i*.0835,y+h/2,.24),rotation=(math.pi/2,0,0),vertices=40); o=bpy.context.object; bpy.ops.object.transform_apply(rotation=True); o.data.materials.append(Mw); bpy.ops.object.shade_smooth()
    rbox(x,y,x+w,y+h,.05,.215,.1,Mw,0)
    # glass beads
    x,y,w,h=cell(1,1); g=[pbr('g%d'%i,c,.03,0,Transmission_Weight=.75,IOR=1.45,Coat_Weight=1.) for i,c in enumerate(('2f7de0','7fc4f5','e8f3ff','1b4fb0','63e0d0'))]
    G=np.random.default_rng(3); pts=[]
    for lay in range(2):
        for r in range(9):
            for c in range(12): 
                px,py=x+.03+c*.122+(r%2)*.061+lay*.06+G.normal()*.012,y+.04+r*.112+lay*.05+G.normal()*.012
                if x<px<x+w and y<py<y+h: ball(.058+G.random()*.006,(px,py,.12+lay*.09+G.random()*.02),g[int(G.random()*5)],seg=28)
    # bristles, in tufts that lean one way or the other
    x,y,w,h=cell(2,1); b=[];t=[];c=[]; ln=.17*(1 if B else -1)
    for r in range(13):
        for q in range(24):
            px,py=x-.13+q*.0715,y+.03+r*.081
            for _ in range(26):
                a,d=G.random()*6.283,math.sqrt(G.random())*.034; e=(math.cos(a)*d,math.sin(a)*d); b.append((px+e[0],py+e[1],.03)); s=2.0; t.append((px+e[0]*s+ln+G.normal()*.012,py+e[1]*s+G.normal()*.012,.34+G.random()*.05)); c.append(np.array(srgb('ffe2ae'))*(.85+.3*G.random()))
    b,t,c=map(np.array,(b,t,c)); ok=(t[:,0]>x-.02)&(t[:,0]<x+w+.02)&(b[:,0]>x-.05)&(b[:,0]<x+w+.05); b,t,c=b[ok],t[ok],c[ok]
    hairs(b,t,.0085,vcol('br',.5,0,Subsurface_Weight=.2),np.array(c)); rbox(x,y,x+w,y+h,.0,.04,.1,pbr('bb','6b4a2c',.6),0)


os.makedirs(OUT, exist_ok=True)
for name, stroked in (('Smooth', False), ('Stroked', True)):
    tray(stroked)
    with tempfile.TemporaryDirectory() as folder:
        path = os.path.join(folder, 'tray.png')
        bpy.context.scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        picture = Image.open(path).convert('RGB')
    picture = ImageEnhance.Brightness(ImageEnhance.Color(picture).enhance(1.08)).enhance(1.14)
    picture.save(os.path.join(OUT, name + '.webp'), quality=88, method=5)
