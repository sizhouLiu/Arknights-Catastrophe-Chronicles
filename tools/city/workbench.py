"""Blender 5.x headless utility. Import the shared kits for DCC editing."""
import bpy
from pathlib import Path
import sys
from math import pi
from mathutils import Vector

folder = Path(__file__).resolve().parents[2] / 'assets/city'
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
for name,offset in [('landship',0),('crew',12),('industrial',26),('ruins',57)]:
    before=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(folder/(name+'.glb')),import_pack_images=True)
    collection=bpy.data.collections.new(name.title())
    scene.collection.children.link(collection)
    items=sorted(set(bpy.data.objects)-before,key=lambda m:m.name)
    for obj in items:
        for parent in list(obj.users_collection): parent.objects.unlink(obj)
        collection.objects.link(obj)
    if name=='landship':
        deck=bpy.data.objects['Outrigger']
        opposite=deck.copy()
        collection.objects.link(opposite)
        opposite.rotation_euler.z=pi
    elif name=='crew':
        leg=bpy.data.objects['Boot']
        for i,obj in enumerate(o for o in items if o!=leg):
            obj.location=(i*1.8-6,offset,0)
            for s in [-1,1]:
                boot=leg.copy()
                collection.objects.link(boot)
                boot.parent=obj
                boot.location=(s*.121,s*.04,.82)
        leg.hide_viewport=leg.hide_render=True
    else:
        for i,obj in enumerate(items):
            obj.location=((i%4-1.5)*11,offset+9*(i//4),0)
for img in bpy.data.images:
    if img.source=='FILE' and not img.packed_file:
        img.pack()
bpy.ops.object.select_all(action='DESELECT')
hull=bpy.data.objects['Landship']
hull.select_set(True)
bpy.context.view_layer.objects.active=hull
bpy.ops.object.camera_add(location=(-8,-13,10))
camera=bpy.context.object
camera.rotation_euler=(Vector((0,0,1.25))-camera.location).to_track_quat('-Z','Y').to_euler()
camera.data.lens=57
scene.camera=camera
for loc,power in [((-5,-7,9),1350),((3,3,7),940)]:
    bpy.ops.object.light_add(type='AREA',location=loc)
    light=bpy.context.object
    light.data.energy=power
    light.data.shape='DISK'
    light.data.size=7
    light.rotation_euler=(Vector((0,0,1))-light.location).to_track_quat('-Z','Y').to_euler()
scene.world=bpy.data.worlds.new("Studio")
scene.world.color=(.15,.16,.19)
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            view=area.spaces.active
            view.overlay.show_extras=False
            view.overlay.show_floor=False
            view.shading.color_type='VERTEX'
            view.region_3d.view_rotation=camera.rotation_euler.to_quaternion()
            view.region_3d.view_location=Vector((0,0,1.15))
            view.region_3d.view_distance=13
bpy.ops.object.select_all(action='DESELECT')
hull.select_set(True)
bpy.context.view_layer.objects.active=hull
bpy.ops.wm.save_as_mainfile(filepath=str(Path(sys.argv[-1]).resolve()),compress=True)
