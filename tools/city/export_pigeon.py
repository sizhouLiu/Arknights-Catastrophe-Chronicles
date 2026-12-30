"""Run Blender with --disable-autoexec Pigeon_Rig.blend -P tools/city/export_pigeon.py -- /path/to/pigeon_01.glb.

Merge rigid parts at their supplied pivots. Sample the three control actions into
standard glTF transform tracks; the game supplies targeting and terrain height.
"""
from pathlib import Path
import json
import struct
import sys
from math import radians

import bpy
from mathutils import Euler, Matrix
import numpy as np

SCALE = .39
# Blender X (aft), Y (right), Z (up) -> Godot Z, X, Y.
AXIS = Matrix(((0,1,0),(0,0,1),(1,0,0)))
NAMES = ['Root','Airframe','Yaw','Pitch','Breech','Barrel','Muzzle','Optics',
         'Fault','Impact','FrontL','FrontR','RearL','RearR']
ROTORS = {'左前':10,'右前':11,'左后':12,'右后':13}
scene = bpy.context.scene
rig = {}
for obj in scene.objects:
    if obj.type == 'EMPTY':
        key = ROTORS[obj.name[:2]] if 'ROTOR' in obj.name else int(obj.name[:2])
        rig[key] = obj
assert len(rig) == len(NAMES)

buf = bytearray()
doc = dict(asset={'version':'2.0','generator':'Pigeon / rigid assemblies'},scene=0,
           scenes=[{'nodes':[0]}],nodes=[],meshes=[],animations=[],accessors=[],bufferViews=[])


def accessor(values, bounds=False):
    while len(buf)%4:
        buf.append(0)
    arr = np.asarray(values,dtype='<f4')
    info = dict(bufferView=len(doc['bufferViews']),componentType=5126,count=len(arr),
                type='SCALAR' if arr.ndim==1 else 'VEC%d'%arr.shape[1])
    if bounds:
        info.update(min=np.atleast_1d(arr.min(0)).tolist(),max=np.atleast_1d(arr.max(0)).tolist())
    doc['bufferViews'].append(dict(buffer=0,byteOffset=len(buf),byteLength=arr.nbytes))
    doc['accessors'].append(info)
    buf.extend(arr.tobytes())
    return len(doc['accessors'])-1


def geometry(parent, name):
    positions, normals, colors, codes = [], [], [], []
    for obj in parent.children:
        if obj.type not in ('MESH','FONT') or obj.hide_render:
            continue
        mesh = obj.to_mesh()
        # Parent can have zero scale in the idle frame (sparks/flash).
        transform = AXIS.to_4x4() @ obj.matrix_parent_inverse @ obj.matrix_basis
        transform = Matrix.Scale(SCALE,4) @ transform
        mesh.transform(transform)
        for tri in mesh.loop_triangles:
            if tri.area < 1e-11:
                continue
            mat = obj.material_slots[tri.material_index].material
            code = int(mat.name[:2])
            for i in tri.vertices:
                positions.append(tuple(mesh.vertices[i].co))
                normals.append(tuple(mesh.vertices[i].normal if tri.use_smooth else tri.normal))
                colors.append(tuple(min(1.,v) for v in mat.diffuse_color[:3]))
                codes.append((code/32.,.5))
        obj.to_mesh_clear()
    if not positions:
        return None
    attrs = dict(POSITION=accessor(positions,True),NORMAL=accessor(normals),
                 COLOR_0=accessor(colors),TEXCOORD_0=accessor(codes))
    doc['meshes'].append(dict(name=name,primitives=[dict(attributes=attrs)]))
    print(name,len(positions)//3,'triangles')
    return len(doc['meshes'])-1


def point(v):
    return [v[1]*SCALE,v[2]*SCALE,v[0]*SCALE]


def rotation(x=0,y=0,z=0):
    r = Euler(tuple(map(radians,(x,y,z))),'XYZ').to_matrix()
    q = (AXIS @ r @ AXIS.transposed()).to_quaternion()
    return [q.x,q.y,q.z,q.w]


for i,name in enumerate(NAMES):
    obj=rig[i]
    node=dict(name=name,translation=point(obj.location) if i!=1 else [0,0,0])
    children=[j for j in rig if rig[j].parent==obj]
    if children:
        node['children']=sorted(children)
    mesh=geometry(obj,name)
    if mesh is not None:
        node['mesh']=mesh
    if i in (6,8,9):
        node['scale']=[.001]*3
    if i==3:
        node['rotation']=rotation(y=-7)
    doc['nodes'].append(node)


def bake(index,name,frames):
    action=next(a for a in bpy.data.actions if a.name.startswith('%02d_'%index))
    curves=action.layers[0].strips[0].channelbags[0].fcurves
    samples={int(f.data_path[2:4]):[f.evaluate(i) for i in frames] for f in curves}
    clip=dict(name=name,samplers=[],channels=[])
    times=accessor([(i-frames[0])/scene.render.fps for i in frames],True)
    def track(part,path,values):
        if path=='rotation':
            for t in range(1,len(values)):
                if np.dot(values[t],values[t-1])<0:
                    values[t]=[-x for x in values[t]]
        clip['channels'].append(dict(sampler=len(clip['samplers']),target=dict(node=part,path=path)))
        clip['samplers'].append(dict(input=times,output=accessor(values),interpolation='LINEAR'))
    if name=='Attack':
        # One three-flash burst from the supplied clip, shorter than the 0.55 s cooldown.
        track(4,'translation',[point((-.152+.082*v,0,-.077)) for v in samples[11]])
        track(5,'rotation',[rotation(x=v) for v in samples[10]])
        track(6,'scale',[[max(.001,v)]*3 for v in samples[12]])
    else:
        track(1,'translation',[point((x,y,z-2.67)) for x,y,z in zip(samples[2],samples[3],samples[1])])
        track(1,'rotation',[rotation(x,y,z) for x,y,z in zip(samples[4],samples[5],samples[6])])
        track(7,'rotation',[rotation(z=v) for v in samples[14]])
        for j in range(10,14):
            track(j,'rotation',[rotation(z=angle*(1 if j in (10,13) else -1)+(shift if j==10 else 0))
                                for angle,shift in zip(samples[9],samples[15])])
        if name=='Death':
            track(2,'rotation',[rotation(z=v) for v in samples[7]])
            track(3,'rotation',[rotation(y=v) for v in samples[8]])
            for node,channel in [(8,16),(9,17)]:
                track(node,'scale',[[max(.001,v)]*3 for v in samples[channel]])
            track(9,'translation',[point((x,y,.027-2.67)) for x,y in zip(samples[18],samples[19])])
    doc['animations'].append(clip)


bake(1,'Idle',range(1,74))
bake(2,'Attack',range(17,26))
bake(3,'Death',range(1,74))
doc['buffers']=[{'byteLength':len(buf)}]
head=json.dumps(doc,separators=(',',':')).encode()
head+=b' '*(-len(head)%4)
result=struct.pack('<4sIIII',b'glTF',2,28+len(head)+len(buf),len(head),0x4E4F534A)+head
result+=struct.pack('<II',len(buf),0x004E4942)+buf
out=Path(sys.argv[-1]);assert out.suffix=='.glb'
out.write_bytes(result)
