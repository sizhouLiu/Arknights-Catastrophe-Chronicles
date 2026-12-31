"""blender -b --factory-startup --disable-autoexec Bastion.blend --python-exit-code 1 -P tools/city/export_bastion.py -- assets/city/bastion.glb

Bake the supplied rig in neutral, with one mesh per moving assembly. Never save the scene.
"""
import sys
from pathlib import Path
import bpy
from mathutils import Matrix, Vector

out = Path(sys.argv[-1]).resolve()
assert out.suffix == '.glb'
scene = bpy.context.scene
controls = {o.name[:2]: o for o in scene.objects if o.type == 'EMPTY' and o.name[:2].isdigit()}
root = controls['00']
for key in ('01 水平回转 °', '02 炮管仰角 °', '03 后坐进度'):
    assert key in root
    root[key] = 0.
root.update_tag()
for obj in scene.objects:
    for mod in obj.modifiers:
        if mod.type == 'BEVEL':
            mod.segments = 1
bpy.context.view_layer.update()
deps = bpy.context.evaluated_depsgraph_get()
assert abs(controls['02'].matrix_world.to_euler().y) < .0001
# -X along the bore becomes Godot -Z after glTF's Y-up conversion.
axis = Matrix(((0, 1, 0), (-1, 0, 0), (0, 0, 1))) * .68
rig = [('Base', None, root), ('Yaw', 'Base', controls['01']), ('Pitch', 'Yaw', controls['02']),
       ('Slide', 'Pitch', controls['03']), ('Rod', 'Pitch', scene.objects['撑杆 • 上端']),
       ('Cylinder', 'Yaw', scene.objects['撑杆 • 下端'])]
origins = {name: control.matrix_world.translation.copy() for name, _, control in rig}
bpy.ops.object.select_all(action='DESELECT')
parts = {}
for name, parent, control in rig:
    verts, faces, colors, normals, finishes = [], [], [], [], []
    for src in control.children:
        if src.type not in {'MESH', 'FONT'} or src.hide_render:
            continue
        evaluated = src.evaluated_get(deps)
        mesh = evaluated.to_mesh()
        world = evaluated.matrix_world
        basis = axis @ world.to_3x3()
        normal = basis.inverted().transposed()
        start = len(verts)
        verts.extend(axis @ (world @ v.co - origins[name]) for v in mesh.vertices)
        for tri in mesh.loop_triangles:
            if tri.area < 1e-10:
                continue
            material = mesh.materials[tri.material_index]
            code = int(material.name[:2])
            corners = tri.loops if basis.determinant() > 0 else tri.loops[::-1]
            faces.append(tuple(start + mesh.loops[i].vertex_index for i in corners))
            for i in corners:
                normals.append((normal @ mesh.corner_normals[i].vector).normalized())
                colors.extend(material.diffuse_color[:])
                finishes.extend((code / 32., .5))
        evaluated.to_mesh_clear()
    assert faces, name
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    for p in data.polygons:
        p.use_smooth = True
    data.normals_split_custom_set(normals)
    attr = data.color_attributes.new(name='Enamel', type='FLOAT_COLOR', domain='CORNER')
    attr.data.foreach_set('color', colors)
    data.uv_layers.new(name='Finish').data.foreach_set('uv', finishes)
    part = bpy.data.objects.new(name, data)
    scene.collection.objects.link(part)
    parts[name] = part
    if parent:
        part.parent = parts[parent]
        part.location = axis @ (origins[name] - origins[parent])
    part.select_set(True)
    if name == 'Slide':
        tip = bpy.data.objects.new('Muzzle', None)
        scene.collection.objects.link(tip)
        tip.parent = part
        tip.location = Vector((0, max(v.y for v in verts), 0))
        tip.select_set(True)
    print(name, len(faces), tuple(part.location))
bpy.context.view_layer.objects.active = parts['Base']
bpy.ops.export_scene.gltf(filepath=str(out), export_format='GLB', use_selection=True,
                          export_yup=True, export_animations=False, export_materials='NONE',
                          export_vertex_color='ACTIVE', export_cameras=False, export_lights=False)
