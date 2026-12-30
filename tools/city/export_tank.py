"""blender -b --factory-startup --disable-autoexec Endfield_Rig.blend --python-exit-code 1 -P tools/city/export_tank.py -- /path/to/main_tank.glb

Also accepts Scout_Rig.blend with output scout_8x8.glb.
Bake rigid assemblies rather than the control panel, studio and individual drivers.
Blender's -X is the nose. Convert to Godot -Z, preserving both mechanical pivots.
"""
import sys
from pathlib import Path
from math import radians
from collections import defaultdict
import bpy
import bmesh
from mathutils import Vector, Matrix

scene = bpy.context.scene
objects = list(scene.objects)
groups = defaultdict(list)
markers = {}
scout = any(o.name.startswith('02 主炮塔') for o in objects)
if scout:
    # Use the supplied controller pivots, including the two staggered bore heights.
    scale = .32
    controls = {o.name[:2]: o for o in objects if o.type == 'EMPTY' and o.name[:2].isdigit()}
    mounts = {'Hull':'01', 'Turret':'02', 'Cradle':'03', 'Remote':'05', 'Pivot':'06', 'Cannon':'07'}
    hierarchy = [('Hull',None), ('Turret','Hull'), ('Cradle','Turret'), ('GunL','Cradle'),
                 ('GunR','Cradle'), ('Remote','Turret'), ('Pivot','Remote'), ('Cannon','Pivot')]
    owners = {controls[k]: name for name, k in mounts.items()}
    origins = {name: obj.matrix_world.translation.copy() for obj, name in owners.items()}
    for i, gun in enumerate(('GunL','GunR','Cannon')):
        marker = bpy.data.objects[['主炮闪光 1','主炮闪光 2','副炮闪光'][i]]
        markers[gun] = marker.matrix_world.translation.copy()
        if gun != 'Cannon':
            origins[gun] = markers[gun].copy()
            origins[gun].x = controls['04'].matrix_world.translation.x
    for o in objects:
        if o.type == 'EMPTY' and '轮轴' in o.name:
            name = 'Wheel' + o.name[0] + o.name[-2:]
            owners[o] = name
            hierarchy.append((name,'Hull'))
            origins[name] = o.matrix_world.translation.copy()
    for o in objects:
        if o.type != 'MESH' or o.hide_render or any(c.name.startswith(('07','09')) for c in o.users_collection):
            continue
        group = 'Gun' + o.name[0] if o.parent == controls['04'] else owners[o.parent]
        groups[group].append(o)
    assert len(groups) == 16 and all(groups[name] for name, _ in hierarchy)
else:
    hierarchy = [('Hull',None), ('Turret','Hull'), ('Cradle','Turret'), ('GunL','Cradle'), ('GunR','Cradle')]
    yaw = next(o for o in objects if o.name.startswith('炮塔  |'))
    pitch = next(o for o in objects if o.name.startswith('双炮  |'))
    assert pitch.parent == yaw and 'CHASSIS' in yaw.parent.name
    scale = .35
    for obj in objects:
        if obj.type != 'MESH' or obj.hide_render or any('STUDIO' in c.name for c in obj.users_collection):
            continue
        if obj.parent == pitch:
            group = 'GunL' if obj.name.startswith('L') else 'GunR'
        elif obj.parent == yaw:
            group = 'Turret'
        else:
            group = 'Hull'
        groups[group].append(obj)
    assert [len(groups[g]) for g in ['GunL', 'GunR']] == [16,16]
    origins = {'Hull':Vector((0,0,0)), 'Turret':yaw.matrix_world.translation.copy(),
               'Cradle':pitch.matrix_world.translation.copy()}
    for gun in ('GunL','GunR'):
        origins[gun] = origins['Cradle'].copy()
        origins[gun].y = -.73 if gun == 'GunL' else .73

# Blender's glTF exporter applies Y-up once at the end.
axis = Matrix(((0, 1, 0), (-1, 0, 0), (0, 0, 1))) * scale

bpy.ops.object.select_all(action='DESELECT')
paint = bpy.data.materials.new('HullPaint')
paint.use_nodes = True
nodes = paint.node_tree.nodes
col = nodes.new('ShaderNodeVertexColor')
col.layer_name = 'Enamel'
paint.node_tree.links.new(col.outputs['Color'],nodes.get('Principled BSDF').inputs['Base Color'])
parts = {}
for name, parent in hierarchy:
    verts, faces, colors, codes = [], [], [], []
    nose = 0
    for src in groups[name]:
        # Preserve plate cuts and decals but omit studio bevel modifiers at RTS scale.
        bm = bmesh.new()
        if '链板' in src.name:
            # 208 shoes, each with 864 triangles of studio-scale pins and studs.
            # Retain their individual transforms and outer tread at game scale.
            for z, size, material in [(0., (.18,1.,.124),1),(-.06,(.07,1.018,.014),2)]:
                created = bmesh.ops.create_cube(bm,size=1)['verts']
                for v in created:
                    v.co = Vector(tuple(a*b for a,b in zip(v.co,size)))+Vector((0,0,z))
                    for f in v.link_faces:
                        f.material_index = material
        else:
            bm.from_mesh(src.data)
            bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=.00005)
        bm.transform(src.matrix_world)
        if src.matrix_world.to_3x3().determinant() < 0:
            bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
        bm.normal_update()
        if len(bm.faces)>28:
            bmesh.ops.dissolve_limit(bm,angle_limit=radians(12),verts=bm.verts[:],edges=bm.edges[:],delimit={'MATERIAL'})
        bmesh.ops.triangulate(bm,faces=bm.faces[:])
        remap = {}
        for face in bm.faces:
            if face.calc_area()<1e-9: continue
            mat = src.material_slots[face.material_index].material
            code = int(mat.name[:2])
            indices = []
            for v in face.verts:
                key = (v, code)
                if key not in remap:
                    remap[key] = len(verts)
                    point = axis @ (v.co-origins[name])
                    nose = max(nose,point.y)
                    verts.append(point)
                    colors.extend(mat.diffuse_color[:])
                indices.append(remap[key])
            faces.append(indices)
            codes.extend([code/32.,.5]*3)
        bm.free()
    data = None
    if faces:
        data = bpy.data.meshes.new(name)
        data.from_pydata(verts,[],faces)
        data.update()
        data.materials.append(paint)
        attr = data.color_attributes.new(name='Enamel', type='FLOAT_COLOR',domain='POINT')
        attr.data.foreach_set('color',colors)
        data.uv_layers.new(name='Finish').data.foreach_set('uv',codes)
    obj = bpy.data.objects.new(name,data)
    scene.collection.objects.link(obj)
    parts[name] = obj
    if parent:
        obj.parent = parts[parent]
        obj.location = axis @ (origins[name]-origins[parent])
    obj.select_set(True)
    if name.startswith('Gun') or name in markers:
        marker = bpy.data.objects.new('Muzzle'+(name[-1] if name.startswith('Gun') else 'AA'),None)
        scene.collection.objects.link(marker)
        marker.parent = obj
        marker.location = axis @ (markers[name]-origins[name]) if name in markers else Vector((0,nose,0))
        marker.select_set(True)
    print(name, len(groups[name]), len(faces),tuple(obj.location),nose)
path = Path(sys.argv[-1])
assert path.suffix == '.glb'
bpy.context.view_layer.objects.active = parts['Hull']
bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,
                          export_yup=True, export_animations=False,export_cameras=False,export_lights=False)
