"""Gera a mão em primeira pessoa no Blender (bpy): anatomia por primitivas unidas por
remesh de voxels, suavização, relevo de pele, unhas; assa cor e normal map numa malha leve.
Uso: python build_hand.py <saida_dir> <grip|relaxed>"""
import sys, math, os
import numpy as np
import bpy, bmesh
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import handpose as hp

OUT = sys.argv[1]
POSE = sys.argv[2]

def G(p):
    """Godot (x,y,z) -> Blender (x,-z,y)"""
    return Vector((p[0], -p[2], p[1]))

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
parts = []

def ellipsoid(center, radii, basis=None, segs=24, rings=14):
    """center/radii no espaço Godot; basis: 3 vetores-coluna (Godot) para orientar."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0)
    o = bpy.context.active_object
    B = np.eye(3) if basis is None else np.array(basis, float)
    Mg = B @ np.diag(radii)
    C = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)
    Mb = C @ Mg
    M = Matrix(Mb.tolist()).to_4x4()
    M.translation = G(center)
    o.matrix_world = M
    parts.append(o)
    return o

def capsule(a, b, r0, r1, segs=20, waist=0.0):
    a = np.array(a, float); b = np.array(b, float)
    d = b - a; L = float(np.linalg.norm(d)); d /= L
    up = np.array([0, 1, 0]) if abs(d[1]) < 0.9 else np.array([1, 0, 0])
    x = np.cross(up, d); x /= np.linalg.norm(x); y = np.cross(d, x)
    n = max(3, int(L / 0.004))
    for k in range(n + 1):
        t = k / n
        r = (r0 + (r1 - r0) * t) * (1.0 - waist * math.sin(math.pi * t))
        ellipsoid(a + d * L * t, (r, r, r), segs=segs, rings=10)

def frame_from(direction, side_hint):
    d = np.array(direction, float); d /= np.linalg.norm(d)
    s = np.array(side_hint, float); s -= d * np.dot(s, d); s /= np.linalg.norm(s)
    u = np.cross(d, s)
    return np.column_stack([s, u, d])  # x=lado, y=normal, z=comprimento

if POSE == "grip":
    fingers = hp.solve_hand()
    c, tpts, _, _ = hp.solve_thumb(fingers)
else:
    fingers = hp.relaxed_hand()
    base = np.array([-0.42, 0.32, -0.85]); base /= np.linalg.norm(base)
    tpts = [np.array(hp.THUMB["cmc"], float)]
    a = 0.0
    for L, da in zip(hp.THUMB["len"], (-0.05, -0.22, -0.18)):
        a += da
        tpts.append(tpts[-1] + (hp.Ry(a) @ base) * L)

nails = []
for name, f in fingers.items():
    pts = f["pts"]; r = f["r"]
    radii = [r * 1.04, r * 0.96, r * 0.88, r * 0.78]
    for k in range(3):
        capsule(pts[k], pts[k + 1], radii[k], radii[k + 1], waist=0.07)
    # nó do dedo (MCP) discreto no dorso
    ellipsoid(np.array(pts[0]) + np.array([0.003, 0, 0.001]), (r * 0.9, r * 0.85, r * 0.9))
    # polpa da ponta
    tip_dir = np.array(pts[3]) - np.array(pts[2]); tip_dir /= np.linalg.norm(tip_dir)
    # unha no dorso da falange distal (lado oposto ao cabo)
    mid = np.array(pts[2]) + (np.array(pts[3]) - np.array(pts[2])) * 0.62
    radial = np.array([mid[0], 0.0, mid[2]]); radial /= max(np.linalg.norm(radial), 1e-6)
    if POSE != "grip":
        radial = np.array([1.0, 0.15, 0.0]); radial /= np.linalg.norm(radial)
    B = frame_from(tip_dir, np.array([0, 1, 0]))
    nails.append((mid + radial * r * 0.8, radial, tip_dir))
    nb = np.column_stack([np.cross(radial, tip_dir) / max(np.linalg.norm(np.cross(radial, tip_dir)), 1e-6), radial, tip_dir])
    ellipsoid(mid + radial * r * 0.55, (r * 0.6, r * 0.33, r * 0.9), basis=nb)

# polegar
tr = hp.THUMB["r"]
for k in range(3):
    capsule(tpts[k], tpts[k + 1], tr[k], tr[min(k + 1, 2)] * (0.9 if k == 2 else 1.0))
tdir = tpts[3] - tpts[2]; tdir /= np.linalg.norm(tdir)
tmid = tpts[2] + (tpts[3] - tpts[2]) * 0.62
trad = np.array([tmid[0], 0.0, tmid[2]]); trad /= max(np.linalg.norm(trad), 1e-6)
trad = trad * 0.6 + np.array([0, 0.8, 0]); trad /= np.linalg.norm(trad)
nails.append((tmid + trad * tr[2] * 0.8, trad, tdir))
tb = np.column_stack([np.cross(trad, tdir) / np.linalg.norm(np.cross(trad, tdir)), trad, tdir])
ellipsoid(tmid + trad * tr[2] * 0.6, (tr[2] * 0.62, tr[2] * 0.42, tr[2] * 0.9), basis=tb)

# metacarpos (do punho até os nós), corpo da palma, eminências tenar/hipotenar
bases = {"index": (0.034, 0.020, 0.052), "middle": (0.036, 0.007, 0.054), "ring": (0.035, -0.006, 0.052), "pinky": (0.032, -0.017, 0.047)}
for name, f in fingers.items():
    capsule(bases[name], f["pts"][0], 0.0105, f["r"] * 1.0)
ellipsoid((0.034, 0.002, 0.024), (0.0155, 0.041, 0.034))
ellipsoid((0.024, 0.023, 0.037), (0.014, 0.015, 0.021))   # tenar
ellipsoid((0.026, -0.024, 0.032), (0.011, 0.011, 0.02))  # hipotenar
# tendões extensores no dorso da mão (do punho até cada nó)
for name, f in fingers.items():
    b = np.array(bases[name]) + np.array([0.0105, 0.0, 0.004])
    e = np.array(f["pts"][0]) + np.array([0.0075, 0.0, 0.0])
    capsule(b, e, 0.0028, 0.0032, segs=12)
# punho e antebraço (seção oval: mais largo que grosso)
wrist = np.array([0.036, -0.003, 0.064]); elbow = np.array([0.075, -0.09, 0.24])
d = elbow - wrist; L = float(np.linalg.norm(d)); dn = d / L
side = np.array([0, 1, 0]) - dn * dn[1]; side /= np.linalg.norm(side)
B = np.column_stack([np.cross(side, dn), side, dn])
for k in range(int(L / 0.004) + 1):
    t = k * 0.004 / L
    rx = 0.0185 + 0.012 * t; ry = 0.026 + 0.01 * t
    ellipsoid(wrist + d * t, (rx, ry, 0.02), basis=B, segs=28, rings=10)

# ---------------------------------------------------------------- une tudo
bpy.ops.object.select_all(action='DESELECT')
for o in parts:
    o.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
print("parts", len(parts), flush=True)
bpy.ops.object.join()
hand = bpy.context.active_object
hand.name = "hand_high"
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
hand.data.transform(hand.matrix_world); hand.matrix_world = Matrix.Identity(4)
import mathutils
bb = [hand.matrix_world @ Vector(c) for c in hand.bound_box]
print("bbox", min(v.x for v in bb), max(v.x for v in bb), min(v.y for v in bb), max(v.y for v in bb), min(v.z for v in bb), max(v.z for v in bb), len(hand.data.vertices), flush=True)
rm = hand.modifiers.new("remesh", 'REMESH'); rm.mode = 'VOXEL'; rm.voxel_size = 0.0013
bpy.ops.object.modifier_apply(modifier="remesh")
sm = hand.modifiers.new("smooth", 'LAPLACIANSMOOTH'); sm.lambda_factor = 1.0; sm.iterations = 10
bpy.ops.object.modifier_apply(modifier="smooth")
cs = hand.modifiers.new("cs", 'CORRECTIVE_SMOOTH'); cs.factor = 0.6; cs.iterations = 6; cs.use_only_smooth = True
bpy.ops.object.modifier_apply(modifier="cs")
# relevo fino de pele (poros/rugas suaves)
tex = bpy.data.textures.new("pores", 'CLOUDS'); tex.noise_scale = 0.0016; tex.noise_depth = 2
disp = hand.modifiers.new("disp", 'DISPLACE'); disp.texture = tex; disp.strength = 0.00025; disp.mid_level = 0.5
bpy.ops.object.modifier_apply(modifier="disp")
bpy.ops.object.shade_smooth()
print("high tris", len(hand.data.polygons), flush=True)

# ---------------------------------------------------------------- cor por vértice (mapa de pele)
mesh = hand.data
col = mesh.color_attributes.new("skin", 'FLOAT_COLOR', 'POINT')
knuckles = [G(f["pts"][k]) for f in fingers.values() for k in (0, 1, 2)]
nail_c = [(G(n[0]), Vector(G(n[1])).normalized()) for n in nails]
handle_axis_y = True
lin = lambda c: np.power(np.array(c, float), 2.2)
base = lin([0.76, 0.55, 0.44])
red = lin([0.74, 0.45, 0.38])
pad = lin([0.82, 0.60, 0.50])
nail = lin([0.84, 0.63, 0.57])
tan = lin([0.66, 0.46, 0.35])
rng = np.random.default_rng(3)
nv = len(mesh.vertices)
P = np.empty(nv * 3); mesh.vertices.foreach_get("co", P); P = P.reshape(-1, 3)
N = np.empty(nv * 3); mesh.vertices.foreach_get("normal", N); N = N.reshape(-1, 3)
GP = np.c_[P[:, 0], P[:, 2], -P[:, 1]]; GN = np.c_[N[:, 0], N[:, 2], -N[:, 1]]
C = np.tile(base, (nv, 1))
K = np.array([list(k) for k in knuckles])
dk = np.min(np.linalg.norm(P[:, None, :] - K[None, :, :], axis=2), axis=1)
C += (red - base)[None] * (np.clip(1.0 - dk / 0.012, 0, 1) * 0.55)[:, None]
if POSE == "grip":
    ta = np.c_[-GP[:, 0], np.zeros(nv), -GP[:, 2]]
    ta /= np.maximum(np.linalg.norm(ta, axis=1), 1e-8)[:, None]
    w = np.clip(np.sum(GN * ta, axis=1), 0, 1) * 0.45
    C += (pad[None] - C) * w[:, None]
for nc, nd in nail_c:
    nc = np.array(list(nc)); nd = np.array(list(nd))
    dist = np.linalg.norm(P - nc[None], axis=1)
    m = (dist < 0.009) & (N @ nd > 0.55)
    k = np.clip((1.0 - dist / 0.0085) * 3.0, 0, 1) * m * 0.85
    C += (nail[None] - C) * k[:, None]
fa = np.array([0.039, -0.087, 0.176]); fa /= np.linalg.norm(fa)
along = (GP - np.array([0.036, -0.003, 0.064])) @ fa
C += (tan[None] - C) * (np.clip(along / 0.06, 0, 1) * 0.6)[:, None]
C *= (0.93 + 0.1 * rng.random(nv))[:, None]
col.data.foreach_set("color", np.c_[C, np.ones(nv)].ravel().astype(np.float32))
print("colors ok", flush=True)

# ---------------------------------------------------------------- malha leve + UV
low = hand.copy(); low.data = hand.data.copy(); low.name = "hand"
scene.collection.objects.link(low)
dec = low.modifiers.new("dec", 'DECIMATE'); dec.ratio = 11000 / (2 * len(hand.data.polygons))
bpy.context.view_layer.objects.active = low
bpy.ops.object.select_all(action='DESELECT'); low.select_set(True)
bpy.ops.object.modifier_apply(modifier="dec")
print("low tris", sum(len(p.vertices) - 2 for p in low.data.polygons), flush=True)
bpy.ops.object.mode_set(mode='EDIT')
bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.006)
bpy.ops.object.mode_set(mode='OBJECT')

# material de origem (alto) usa a cor por vértice; o baixo recebe as texturas assadas
src = bpy.data.materials.new("src"); src.use_nodes = True
attr = src.node_tree.nodes.new("ShaderNodeVertexColor"); attr.layer_name = "skin"
src.node_tree.links.new(attr.outputs["Color"], src.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
hand.data.materials.clear(); hand.data.materials.append(src)

skin = bpy.data.materials.new("skin"); skin.use_nodes = True
nt = skin.node_tree; bsdf = nt.nodes["Principled BSDF"]
img_c = bpy.data.images.new("hand_albedo", 1024, 1024)
img_n = bpy.data.images.new("hand_normal", 1024, 1024, float_buffer=False); img_n.colorspace_settings.name = 'Non-Color'
tc = nt.nodes.new("ShaderNodeTexImage"); tc.image = img_c
tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = img_n
nm = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(tc.outputs["Color"], bsdf.inputs["Base Color"])
nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
bsdf.inputs["Roughness"].default_value = 0.55
low.data.materials.clear(); low.data.materials.append(skin)

scene.render.engine = 'CYCLES'; scene.cycles.device = 'CPU'; scene.cycles.samples = 8
bpy.ops.object.select_all(action='DESELECT')
hand.select_set(True); low.select_set(True); bpy.context.view_layer.objects.active = low
for img, kind in ((img_c, 'DIFFUSE'), (img_n, 'NORMAL')):
    nt.nodes.active = tc if img is img_c else tn
    kw = dict(type=kind, use_selected_to_active=True, cage_extrusion=0.002, max_ray_distance=0.006, margin=8)
    if kind == 'DIFFUSE':
        kw["pass_filter"] = {'COLOR'}
    bpy.ops.object.bake(**kw)
    img.filepath_raw = os.path.join(OUT, f"{img.name}_{POSE}.png"); img.file_format = 'PNG'; img.save()

bpy.data.objects.remove(hand)
bpy.ops.object.select_all(action='DESELECT'); low.select_set(True)
glb = os.path.join(OUT, "fp_hand.glb" if POSE == "grip" else "fp_hand_relaxed.glb")
bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True, export_yup=True,
                          export_apply=True, export_materials='EXPORT', export_image_format='JPEG', export_image_quality=92)
print("exported", glb, flush=True)
