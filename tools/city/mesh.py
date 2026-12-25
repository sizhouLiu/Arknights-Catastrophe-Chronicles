"""Small Y-up hard surface mesh builder. One indexed glTF mesh per batch."""
from pathlib import Path
from math import sin,cos,pi,sqrt
import numpy as np
import json,struct,random
from functools import lru_cache

OUT=Path(__file__).resolve().parents[2]/'assets/city'
OUT.mkdir(exist_ok=True,parents=True)
TAU=2*pi
black='141b26'
dark='252e3a'
steel='536071'
rim='929ca8'
white='e5e6e4'
gold='f6ac32'
rust='bf5532'
window='25384d'
cyan='70efff'
lamp='ffc772'
red='be302e'
snow='d4dce6'
con='85868b'

@lru_cache(None)
def tint(c):
    return [(int(c[i:i+2],16)/255)**2.2 for i in (0,2,4)]

def unit(v):
    return v/max(np.linalg.norm(v),1e-8)

class Model:
    def __init__(self,name):
        self.name=name
        self.faces=[]
        self.curved=[]
        self.rand=random.Random(25)

    def face(self,ps,color,tex=0,uv=None,fade=1):
        pts=np.asarray(ps,dtype=float)
        if uv is None:
            d=pts.ptp(axis=0) if hasattr(pts,'ptp') else np.ptp(pts,axis=0)
            i,j=sorted(np.argsort(d)[-2:])
            uv=(pts[:,[i,j]]-pts[:,[i,j]].min(0))/np.maximum(d[[i,j]],0.00001)
            if j==1: uv[:,1]=1-uv[:,1]
            if tex in (0,1,2,3):
                scale=np.minimum(1,d[[i,j]]/(4 if tex==1 else 1.2)+0.19)
                uv=uv*scale+(1-scale)*[self.rand.random(),self.rand.random()]
        uv=(np.asarray(uv)*.964+.018+[tex%4,tex//4])*.25
        self.faces.append((pts,np.asarray(tint(color))*fade,uv))

    def box(self,p,size,c,tex=0,bevel=0,rot=0,top=None):
        w,h,d=np.array(size)*0.5
        b=min(bevel,w*.89,d*.89)
        xz=[(-w,-d),(-w,d),(w,d),(w,-d)] if not b else [
            (-w+b,-d),(-w,-d+b),(-w,d-b),(-w+b,d),(w-b,d),(w,d-b),(w,-d+b),(w-b,-d)]
        self.loft(p,[(-h,1),(h,1)],xz,c,tex,rot,top)

    def loft(self,p,levels,xz,c,tex=0,rot=0,top=None):
        xz=np.array(xz)@np.array([[cos(rot),-sin(rot)],[sin(rot),cos(rot)]])
        rows=[]
        for y,k in levels:
            rows.append(np.array([(x*k,y,z*k) for x,z in xz])+p)
        self.face(rows[0][::-1],c,tex,fade=.58)
        self.face(rows[-1],c,tex if top is None else top)
        for a,b in zip(rows,rows[1:]):
            for i in range(len(xz)):
                self.face([a[i-1],a[i],b[i],b[i-1]],c,tex,fade=.89)

    def rod(self,a,b,r,c,n=10,tex=0,end=None):
        a,b=np.array(a),np.array(b)
        axis=unit(b-a)
        u=unit(np.cross(axis,[0,1,0] if abs(axis[1])<.99 else [0,0,1]))
        v=np.cross(axis,u)
        ring=np.array([u*cos(i*TAU/n)+v*sin(i*TAU/n) for i in range(n)])
        lo,hi=a+r*ring,b+(end if end is not None else r)*ring
        self.face(hi,c,tex)
        self.face(lo[::-1],c,tex,fade=.8)
        for i in range(n):
            self.face([lo[i-1],lo[i],hi[i],hi[i-1]],c,tex)

    def cyl(self,x,y,z,r,h,c,n=12,tex=0,end=None):
        self.rod((x,y-h/2,z),(x,y+h/2,z),r,c,n,tex,end)

    def oval(self,p,r,c,n=10,m=6,tex=3):
        def pos(i,j):
            t=(j/m-.5)*pi
            return p+np.array([cos(t)*cos(i*TAU/n),sin(t),-cos(t)*sin(i*TAU/n)])*r
        start=len(self.faces)
        for j in range(m):
            for i in range(n):
                pts=[pos(i,j),pos(i+1,j),pos(i+1,j+1),pos(i,j+1)]
                if j==0: pts.pop(0)
                if j==m-1: pts.pop()
                self.face(pts,c,tex)

    def sign(self,p,w,h,tex,up=False,rot=0):
        a=np.array([cos(rot),0,-sin(rot)])*w*.5
        b=(np.array([sin(rot),0,cos(rot)]) if up else np.array([0,-1,0]))*h*.5
        self.face([p-a-b,p-a+b,p+a+b,p+a-b],'ffffff',tex,[(0,0),(0,1),(1,1),(1,0)])

    def arrays(self):
        coords=[]; colors=[]; tex=[]; ids=[]
        for pts,col,uv in self.faces:
            start=len(coords)
            coords.extend(pts); colors.extend([col]*len(pts)); tex.extend(uv)
            ids.extend((start,start+i,start+i+1) for i in range(1,len(pts)-1))
        pos=np.array(coords,'<f4')
        idx=np.array(ids,'<u4')
        tri=pos[idx]
        normals=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])
        normals/=np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-12)
        normal=np.zeros_like(pos)
        for i in range(3): normal[idx[:,i]]=normals
        offsets=np.cumsum([0]+[len(f[0]) for f in self.faces])
        for first,end,p,r in self.curved:
            region=slice(offsets[first],offsets[end])
            smooth=(pos[region]-p)/np.square(r)
            normal[region]=smooth/np.linalg.norm(smooth,axis=1,keepdims=True)
        return [pos,normal,np.array(tex,'<f4'),np.array(colors,'<f4'),idx.flatten()]

def save(filename,parts):
    buf=bytearray()
    doc=dict(asset={'version':'2.0','generator':'ACC / Sector 07'},scene=0,scenes=[dict(nodes=list(range(len(parts))))],
             nodes=[],meshes=[],accessors=[],bufferViews=[],materials=[dict(name='Weathered',pbrMetallicRoughness=dict(
                 baseColorTexture=dict(index=0),metallicRoughnessTexture=dict(index=1)),normalTexture=dict(index=2),occlusionTexture=dict(index=1))],
             images=[dict(uri=f'{s}.png') for s in ('paint','orm','normal')],textures=[dict(source=i) for i in range(3)])
    for i,part in enumerate(parts):
        start=len(doc['accessors'])
        doc['nodes'].append(dict(mesh=i,name=part.name))
        attrs=dict(POSITION=start,NORMAL=start+1,TEXCOORD_0=start+2,COLOR_0=start+3)
        doc['meshes'].append(dict(name=part.name,primitives=[dict(attributes=attrs,indices=start+4,material=0)]))
        for j,arr in enumerate(part.arrays()):
            doc['accessors'].append(dict(bufferView=start+j,componentType=5125 if j==4 else 5126,count=len(arr),
                type=['VEC3','VEC3','VEC2','VEC3','SCALAR'][j]))
            if j==0: doc['accessors'][-1].update(min=arr.min(0).tolist(),max=arr.max(0).tolist())
            doc['bufferViews'].append(dict(buffer=0,byteOffset=len(buf),byteLength=arr.nbytes))
            buf.extend(arr.tobytes())
    doc['buffers']=[dict(byteLength=len(buf))]
    head=json.dumps(doc,separators=(',',':')).encode()
    head+=b' '*(-len(head)%4)
    out=struct.pack('<4sIIII',b'glTF',2,len(buf)+len(head)+28,len(head),0x4E4F534A)+head+struct.pack('<II',len(buf),0x004E4942)+buf
    (OUT/filename).write_bytes(out)
    print(filename,len(out),len(parts))
