"""Renderiza a mão (e o cabo) de vários ângulos: python inspect.py hand.glb out.png [tool.glb]"""
import bpy, math, sys
from mathutils import Vector, Euler
hand, out = sys.argv[1], sys.argv[2]
tool = sys.argv[3] if len(sys.argv) > 3 else None
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=hand)
if tool:
    bpy.ops.import_scene.gltf(filepath=tool)
else:
    bpy.ops.mesh.primitive_cylinder_add(radius=0.0175, depth=0.3, location=(0, 0, 0))
    m = bpy.data.materials.new("h"); m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.25, 0.17, 0.1, 1)
    bpy.context.active_object.data.materials.append(m)
cam = bpy.data.cameras.new("c"); cam.lens = 50
co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
target = Vector(tuple(float(v) for v in (sys.argv[4].split(",") if len(sys.argv) > 4 else "0.02,-0.02,0.0".split(","))))
sun = bpy.data.lights.new("s", 'SUN'); sun.energy = 3
so = bpy.data.objects.new("s", sun); sc.collection.objects.link(so); so.rotation_euler = Euler((0.8, 0.2, 0.6))
w = bpy.data.worlds.new("w"); w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.55, 0.6, 1)
sc.world = w
sc.render.engine = 'CYCLES'; sc.cycles.samples = 16; sc.cycles.device = 'CPU'
sc.render.resolution_x = 480; sc.render.resolution_y = 480
dist = float(sys.argv[5]) if len(sys.argv) > 5 else 0.35
imgs = []
import os
for i, (az, el) in enumerate(((0, 15), (90, 15), (180, 15), (270, 30))):
    a = math.radians(az); e = math.radians(el)
    co.location = target + Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))) * dist
    d = target - co.location
    co.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    so.rotation_euler = co.rotation_euler
    so.rotation_euler.x -= 0.4
    p = f"/tmp/insp_{i}.png"; sc.render.filepath = p
    bpy.ops.render.render(write_still=True); imgs.append(p)
import numpy as np
arrs = []
for p in imgs:
    im = bpy.data.images.load(p); a = np.array(im.pixels[:]).reshape(480, 480, 4)[::-1]; arrs.append(a)
top = np.concatenate(arrs[:2], 1); bot = np.concatenate(arrs[2:], 1)
full = np.concatenate([top, bot], 0)[::-1]
img = bpy.data.images.new("sheet", 960, 960); img.pixels = full.ravel().tolist()
img.filepath_raw = out; img.file_format = 'PNG'; img.save()
