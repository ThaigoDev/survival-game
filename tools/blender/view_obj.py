import bpy, math, sys
from mathutils import Vector, Euler
glb, out = sys.argv[1], sys.argv[2]
target = Vector(tuple(float(v) for v in sys.argv[3].split(","))); dist = float(sys.argv[4])
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=glb)
bpy.ops.mesh.primitive_plane_add(size=4)
m = bpy.data.materials.new("g"); m.use_nodes = True
m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.12, 0.1, 0.06, 1)
bpy.context.active_object.data.materials.append(m)
for mat in bpy.data.materials:
    if mat.name == "ash":
        mat.use_nodes = True; b = mat.node_tree.nodes["Principled BSDF"]
        b.inputs["Emission Color"].default_value = (1, 0.35, 0.08, 1); b.inputs["Emission Strength"].default_value = 3
cam = bpy.data.cameras.new("c"); cam.lens = 35
co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
sun = bpy.data.lights.new("s", 'SUN'); sun.energy = 3
so = bpy.data.objects.new("s", sun); sc.collection.objects.link(so); so.rotation_euler = Euler((0.7, 0.3, 0.8))
w = bpy.data.worlds.new("w"); w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.55, 0.6, 1)
sc.world = w
sc.render.engine = 'CYCLES'; sc.cycles.samples = 24
sc.render.resolution_x = 900; sc.render.resolution_y = 600
a = math.radians(35); e = math.radians(32)
co.location = target + Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))) * dist
co.rotation_euler = (target - co.location).to_track_quat('-Z', 'Y').to_euler()
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
