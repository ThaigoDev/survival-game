"""Renderiza a visão em primeira pessoa (mão + item) no Blender para conferir o resultado."""
import bpy, math, sys
from mathutils import Matrix, Vector, Euler
args = sys.argv[sys.argv.index('--') + 1:]
hand_glb, tool_glb, out_png = args[0], args[1], args[2]
pose = [float(v) for v in args[3].split(',')]   # px,py,pz, rx,ry,rz (Godot, graus)
fov = 75.0

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
C = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))       # Godot -> Blender
def godot_to_blender(m3, pos):
    mb = C @ m3 @ C.inverted()
    M = mb.to_4x4(); M.translation = C @ Vector(pos)
    return M
def rot(axis, deg):
    return Matrix.Rotation(math.radians(deg), 3, axis)
R = rot(Vector((0, 1, 0)), pose[4]) @ rot(Vector((1, 0, 0)), pose[3]) @ rot(Vector((0, 0, 1)), pose[5])
M = godot_to_blender(R, pose[:3])

def import_glb(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in before]
tool_rot = [float(v) for v in args[4].split(',')] if len(args) > 4 else [0, 0, 0]
objs = import_glb(hand_glb)
for o in objs:
    if o.parent is None:
        o.matrix_world = M @ o.matrix_world
if tool_glb != 'none':
    tobjs = import_glb(tool_glb)
    Rt = rot(Vector((0, 1, 0)), tool_rot[1]) @ rot(Vector((1, 0, 0)), tool_rot[0]) @ rot(Vector((0, 0, 1)), tool_rot[2])
    Mt = M @ godot_to_blender(Rt, (0, 0, 0))
    for o in tobjs:
        if o.parent is None:
            o.matrix_world = Mt @ o.matrix_world
    objs += tobjs

cam = bpy.data.cameras.new("cam"); cam.lens_unit = 'FOV'; cam.sensor_fit = 'VERTICAL'; cam.angle_y = math.radians(fov)
cam.clip_start = 0.02
co = bpy.data.objects.new("cam", cam); sc.collection.objects.link(co)
co.rotation_euler = Euler((math.radians(90), 0, 0))   # olha para +Y do Blender (= -Z do Godot)
sc.camera = co
sun = bpy.data.lights.new("sun", 'SUN'); sun.energy = 3.0
so = bpy.data.objects.new("sun", sun); sc.collection.objects.link(so); so.rotation_euler = Euler((math.radians(50), math.radians(10), math.radians(30)))
w = bpy.data.worlds.new("w"); w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.45, 0.6, 0.8, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.8
sc.world = w
sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.cycles.device = 'CPU'
sc.render.resolution_x = 640; sc.render.resolution_y = 360
sc.render.filepath = out_png
bpy.ops.render.render(write_still=True)
