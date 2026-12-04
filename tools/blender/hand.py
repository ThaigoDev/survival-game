"""Mão direita em primeira pessoa, modelada no Blender (Skin + Subdivision), segurando um
cabo vertical (eixo Y do Godot = Z do Blender). Exporta GLB com textura de pele assada."""
import bpy, bmesh, math, sys
from mathutils import Vector, Matrix
OUT = sys.argv[sys.argv.index('--') + 1] if '--' in sys.argv else '/home/claude/blend/'

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# ---------------------------------------------------------------- esqueleto da mão
# Coordenadas Blender (Z para cima). O cabo passa pela origem ao longo de Z, raio 1,7 cm.
# Dorso da mão voltado para +X/-Y(câmera fica em -Y no Blender = +Z no Godot? ver export)
# Usamos: Godot X = Blender X, Godot Y = Blender Z, Godot Z = -Blender Y.
# Em Godot o dorso fica para +X/+Z (câmera); em Blender isso é +X/-Y.
def G(x, y, z):
    """converte coordenada pensada no espaço Godot para Blender"""
    return Vector((x, -z, y))

verts, edges, radii = [], [], []
def add(p, r, parent=None):
    verts.append(p); radii.append(r)
    i = len(verts) - 1
    if parent is not None:
        edges.append((parent, i))
    return i

def circ(theta_deg, R, y):
    t = math.radians(theta_deg)
    return G(R * math.cos(t), y, -R * math.sin(t))

# antebraço -> punho -> centro da palma
elbow = add(G(0.15, -0.26, 0.36), 0.040)
fore = add(G(0.10, -0.15, 0.22), 0.034, elbow)
wrist = add(G(0.055, -0.055, 0.07), 0.026, fore)
palm_low = add(G(0.042, -0.025, 0.03), 0.024, wrist)
palm_mid = add(G(0.040, 0.004, 0.016), 0.022, palm_low)
# dedos: base (nó) e 3 falanges curvadas ao redor do cabo
finger_y = [0.034, 0.012, -0.010, -0.030]
finger_r = [0.0106, 0.0112, 0.0106, 0.0094]
finger_wrap = [165, 175, 172, 160]
for f in range(4):
    y = finger_y[f]; r = finger_r[f]
    R = 0.017 + r * 0.95
    base_parent = palm_mid if f < 2 else palm_low
    mc = add(G(0.040, y * 0.85, 0.010), r * 1.25, base_parent)        # metacarpo (dentro da palma)
    knuckle = add(G(0.047, y, -0.004), r * 1.12, mc)
    p1 = add(circ(30, R + 0.003, y), r * 1.02, knuckle)
    p2 = add(circ(100, R, y), r * 0.95, p1)
    tip = add(circ(finger_wrap[f], R - 0.001, y), r * 0.86, p2)
# polegar: da base da palma (lado da câmera) cruzando por fora dos dedos
t0 = add(G(0.028, 0.0, 0.040), 0.016, palm_low)
t1 = add(G(0.008, 0.030, 0.036), 0.0135, t0)
t2 = add(G(-0.018, 0.040, 0.016), 0.0115, t1)
t3 = add(G(-0.028, 0.036, -0.010), 0.0098, t2)

mesh = bpy.data.meshes.new("hand")
mesh.from_pydata([tuple(v) for v in verts], edges, [])
obj = bpy.data.objects.new("hand", mesh)
scene.collection.objects.link(obj)
bpy.context.view_layer.objects.active = obj
obj.select_set(True)

skin = obj.modifiers.new("skin", 'SKIN')
skin.use_smooth_shade = True
skin.branch_smoothing = 0.6
for i, sv in enumerate(mesh.skin_vertices[0].data):
    sv.radius = (radii[i], radii[i] * (0.8 if i in (palm_low, palm_mid) else 1.0))
mesh.skin_vertices[0].data[elbow].use_root = True
# a palma é larga e achatada: aumenta o raio no sentido dos dedos
for i in (palm_low, palm_mid):
    mesh.skin_vertices[0].data[i].radius = (0.028, 0.030)
sub = obj.modifiers.new("sub", 'SUBSURF')
sub.levels = 2
sub.render_levels = 2
bpy.ops.object.modifier_apply(modifier="skin")
bpy.ops.object.modifier_apply(modifier="sub")
bpy.ops.object.shade_smooth()
print("tris", sum(len(p.vertices) - 2 for p in obj.data.polygons))

# ---------------------------------------------------------------- UV + material de pele
bpy.ops.object.mode_set(mode='EDIT')
bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
bpy.ops.object.mode_set(mode='OBJECT')

mat = bpy.data.materials.new("skin")
mat.use_nodes = True
nt = mat.node_tree
bsdf = nt.nodes["Principled BSDF"]
noise = nt.nodes.new("ShaderNodeTexNoise"); noise.inputs["Scale"].default_value = 180.0; noise.inputs["Detail"].default_value = 6.0
noise2 = nt.nodes.new("ShaderNodeTexNoise"); noise2.inputs["Scale"].default_value = 25.0
ramp = nt.nodes.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].color = (0.50, 0.30, 0.22, 1)
ramp.color_ramp.elements[1].color = (0.74, 0.50, 0.38, 1)
mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'; mix.inputs[0].default_value = 0.35
ao = nt.nodes.new("ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = 0.02
mix_ao = nt.nodes.new("ShaderNodeMix"); mix_ao.data_type = 'RGBA'; mix_ao.blend_type = 'MULTIPLY'; mix_ao.inputs[0].default_value = 0.7
nt.links.new(noise2.outputs["Fac"], ramp.inputs["Fac"])
nt.links.new(ramp.outputs["Color"], mix.inputs[6])
nt.links.new(noise.outputs["Color"], mix.inputs[7])
nt.links.new(mix.outputs[2], mix_ao.inputs[6])
nt.links.new(ao.outputs["AO"], mix_ao.inputs[7])
nt.links.new(mix_ao.outputs[2], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.55
obj.data.materials.append(mat)

# assar a cor (com oclusão) numa textura para o Godot
img = bpy.data.images.new("hand_skin", 1024, 1024)
tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img
nt.nodes.active = tex
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 16
bpy.ops.object.bake(type='DIFFUSE', pass_filter={'COLOR'}, margin=8)
# com oclusão: assa "COMBINED"? usamos AO no próprio nó de cor (DIFFUSE COLOR já inclui o mix)
img.filepath_raw = OUT + "hand_skin.png"; img.file_format = 'PNG'; img.save()

# material final simples (textura assada) para o export
final = bpy.data.materials.new("skin")
final.use_nodes = True
fb = final.node_tree.nodes["Principled BSDF"]
ft = final.node_tree.nodes.new("ShaderNodeTexImage"); ft.image = img
final.node_tree.links.new(ft.outputs["Color"], fb.inputs["Base Color"])
fb.inputs["Roughness"].default_value = 0.55
obj.data.materials.clear(); obj.data.materials.append(final)
mat.name = "skin_bake_src"; final.name = "skin"

bpy.ops.wm.save_as_mainfile(filepath=OUT + "hand.blend")
bpy.ops.export_scene.gltf(filepath=OUT + "fp_hand.glb", export_format='GLB', use_selection=True,
                          export_yup=True, export_apply=True, export_materials='EXPORT', export_image_format='AUTO')
print("ok")
