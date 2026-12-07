"""Utilitários Blender: materiais procedurais, assar alto->baixo (cor + normal) e exportar GLB."""
import math, os
import bpy, bmesh
from mathutils import Vector, Matrix


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = 8
    return sc


def activate(obj):
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def apply_mod(obj, mod):
    activate(obj)
    bpy.ops.object.modifier_apply(modifier=mod.name)


def apply_transform(obj):
    activate(obj)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def join(objs, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    apply_transform(o)
    return o


def tris(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


# ------------------------------------------------------------------ materiais procedurais
def _mat(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    return m, nt, nt.nodes["Principled BSDF"]


def _coord(nt, kind="Object"):
    tc = nt.nodes.new("ShaderNodeTexCoord")
    return tc.outputs[kind]


def _ramp(nt, fac, stops):
    r = nt.nodes.new("ShaderNodeValToRGB")
    els = r.color_ramp.elements
    els[0].position, els[0].color = stops[0][0], (*stops[0][1], 1)
    els[1].position, els[1].color = stops[-1][0], (*stops[-1][1], 1)
    for pos, col in stops[1:-1]:
        e = els.new(pos)
        e.color = (*col, 1)
    nt.links.new(fac, r.inputs["Fac"])
    return r.outputs["Color"]


def _noise(nt, vec, scale, detail=6.0, rough=0.6, w=None):
    n = nt.nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = scale
    n.inputs["Detail"].default_value = detail
    n.inputs["Roughness"].default_value = rough
    nt.links.new(vec, n.inputs["Vector"])
    return n.outputs["Fac"]


def _mix(nt, a, b, fac, blend='MIX'):
    m = nt.nodes.new("ShaderNodeMix")
    m.data_type = 'RGBA'
    m.blend_type = blend
    nt.links.new(fac, m.inputs[0]) if not isinstance(fac, float) else None
    if isinstance(fac, float):
        m.inputs[0].default_value = fac
    for sock, val in ((m.inputs[6], a), (m.inputs[7], b)):
        if isinstance(val, tuple):
            sock.default_value = (*val, 1)
        else:
            nt.links.new(val, sock)
    return m.outputs[2]


def _bump(nt, bsdf, height, strength, distance=0.002):
    b = nt.nodes.new("ShaderNodeBump")
    b.inputs["Strength"].default_value = strength
    b.inputs["Distance"].default_value = distance
    nt.links.new(height, b.inputs["Height"])
    nt.links.new(b.outputs["Normal"], bsdf.inputs["Normal"])


def mat_wood_carved(name="wood_hi", tone=(0.50, 0.36, 0.22), scale_along=(1.0, 1.0, 0.05)):
    """Madeira descascada/entalhada: veios longitudinais + manchas de sujeira/uso."""
    m, nt, bsdf = _mat(name)
    vec = _coord(nt)
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = scale_along
    nt.links.new(vec, mp.inputs["Vector"])
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.wave_type = 'RINGS'
    wave.inputs["Scale"].default_value = 60.0
    wave.inputs["Distortion"].default_value = 6.0
    wave.inputs["Detail"].default_value = 4.0
    nt.links.new(mp.outputs["Vector"], wave.inputs["Vector"])
    grain = _ramp(nt, wave.outputs["Fac"], [(0.0, tuple(c * 0.62 for c in tone)), (0.5, tone), (1.0, tuple(min(1, c * 1.25) for c in tone))])
    dirt = _noise(nt, vec, 14.0, 8.0, 0.65)
    dirt_c = _ramp(nt, dirt, [(0.35, (0.0, 0.0, 0.0)), (0.75, (1.0, 1.0, 1.0))])
    col = _mix(nt, grain, tuple(c * 0.45 for c in tone), dirt_c, 'MULTIPLY')
    nt.links.new(col, bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.8
    h = _mix(nt, wave.outputs["Fac"], _noise(nt, vec, 90.0, 4.0, 0.5), 0.35)
    _bump(nt, bsdf, h, 0.35)
    return m


def mat_bark(name="bark_hi"):
    """Casca de tronco: placas escuras com fissuras longitudinais."""
    m, nt, bsdf = _mat(name)
    vec = _coord(nt)
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.0, 1.0, 0.12)
    nt.links.new(vec, mp.inputs["Vector"])
    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.feature = 'DISTANCE_TO_EDGE'
    vor.inputs["Scale"].default_value = 28.0
    nt.links.new(mp.outputs["Vector"], vor.inputs["Vector"])
    crack = _ramp(nt, vor.outputs["Distance"], [(0.0, (1.0, 1.0, 1.0)), (0.08, (0.0, 0.0, 0.0))])
    n = _noise(nt, vec, 25.0, 8.0, 0.6)
    base = _ramp(nt, n, [(0.3, (0.09, 0.065, 0.045)), (0.55, (0.19, 0.14, 0.095)), (0.8, (0.30, 0.25, 0.19))])
    col = _mix(nt, base, (0.2, 0.16, 0.14), crack, 'MULTIPLY')
    nt.links.new(col, bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.95
    _bump(nt, bsdf, vor.outputs["Distance"], 0.8, 0.004)
    return m


def mat_cut_end(name="cut_hi"):
    """Topo serrado/quebrado do tronco: anéis claros com centro mais escuro e borda chamuscada."""
    m, nt, bsdf = _mat(name)
    vec = _coord(nt)
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.wave_type = 'RINGS'
    wave.rings_direction = 'Z'
    wave.inputs["Scale"].default_value = 22.0
    wave.inputs["Distortion"].default_value = 2.5
    nt.links.new(vec, wave.inputs["Vector"])
    col = _ramp(nt, wave.outputs["Fac"], [(0.0, (0.45, 0.31, 0.18)), (0.5, (0.66, 0.50, 0.32)), (1.0, (0.58, 0.42, 0.26))])
    nt.links.new(col, bsdf.inputs["Base Color"])
    _bump(nt, bsdf, wave.outputs["Fac"], 0.25)
    return m


def mat_stone(name="stone_hi", tint=(0.42, 0.41, 0.38), flint=False):
    """Pedra: manchas, líquen/terra nas cavidades; 'flint' = sílex mais escuro e liso."""
    m, nt, bsdf = _mat(name)
    vec = _coord(nt)
    n1 = _noise(nt, vec, 6.0, 10.0, 0.65)
    n2 = _noise(nt, vec, 40.0, 6.0, 0.6)
    if flint:
        base = _ramp(nt, n1, [(0.3, (0.06, 0.065, 0.075)), (0.55, (0.15, 0.15, 0.16)), (0.78, (0.30, 0.28, 0.25))])
        bsdf.inputs["Roughness"].default_value = 0.45
    else:
        base = _ramp(nt, n1, [(0.25, tuple(c * 0.6 for c in tint)), (0.55, tint), (0.8, tuple(min(1, c * 1.35) for c in tint))])
        bsdf.inputs["Roughness"].default_value = 0.9
    speck = _ramp(nt, n2, [(0.45, (0.75, 0.75, 0.75)), (0.6, (1.0, 1.0, 1.0))])
    col = _mix(nt, base, speck, 1.0, 'MULTIPLY')
    nt.links.new(col, bsdf.inputs["Base Color"])
    _bump(nt, bsdf, n2, 0.4, 0.002)
    return m


def mat_rope(name="rope_hi"):
    """Corda de fibra vegetal torcida (a torção vem da geometria dos fios; aqui, fibras soltas)."""
    m, nt, bsdf = _mat(name)
    vec = _coord(nt)
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (300.0, 300.0, 30.0)
    nt.links.new(vec, mp.inputs["Vector"])
    n = nt.nodes.new("ShaderNodeTexNoise")
    n.inputs["Detail"].default_value = 4.0
    nt.links.new(mp.outputs["Vector"], n.inputs["Vector"])
    col = _ramp(nt, n.outputs["Fac"], [(0.3, (0.38, 0.29, 0.16)), (0.55, (0.62, 0.50, 0.30)), (0.8, (0.74, 0.63, 0.42))])
    nt.links.new(col, bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 1.0
    _bump(nt, bsdf, n.outputs["Fac"], 0.5, 0.001)
    return m


def mat_ash(name="ash_hi"):
    m, nt, bsdf = _mat(name)
    vec = _coord(nt)
    n = _noise(nt, vec, 18.0, 8.0, 0.7)
    col = _ramp(nt, n, [(0.3, (0.03, 0.028, 0.025)), (0.55, (0.12, 0.115, 0.11)), (0.78, (0.30, 0.29, 0.28))])
    nt.links.new(col, bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 1.0
    return m


def mat_charcoal(name="char_hi"):
    m, nt, bsdf = _mat(name)
    vec = _coord(nt)
    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.feature = 'DISTANCE_TO_EDGE'
    vor.inputs["Scale"].default_value = 40.0
    nt.links.new(vec, vor.inputs["Vector"])
    crack = _ramp(nt, vor.outputs["Distance"], [(0.0, (0.0, 0.0, 0.0)), (0.1, (1.0, 1.0, 1.0))])
    col = _mix(nt, (0.035, 0.03, 0.028), (0.0, 0.0, 0.0), crack, 'MULTIPLY')
    nt.links.new(col, bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.7
    _bump(nt, bsdf, crack, 1.0, 0.003)
    return m


# ------------------------------------------------------------------ assar
def bake_low(highs, target_tris, size, mat_name, out_dir, file_stem, margin=0.004, low_src=None, ray=0.01):
    """Cria uma cópia leve das peças `highs` (ou de `low_src`), desdobra UV e assa cor + normal."""
    copies = []
    for h in (low_src or highs):
        c = h.copy(); c.data = h.data.copy()
        bpy.context.scene.collection.objects.link(c)
        copies.append(c)
    low = join(copies, file_stem) if len(copies) > 1 else copies[0]
    low.name = file_stem
    cur = tris(low)
    if cur > target_tris:
        dec = low.modifiers.new("dec", 'DECIMATE')
        dec.ratio = target_tris / cur
        apply_mod(low, dec)
    activate(low)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(55), island_margin=margin)
    bpy.ops.object.mode_set(mode='OBJECT')

    mat = bpy.data.materials.new(mat_name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    img_c = bpy.data.images.new(file_stem + "_albedo", size, size)
    img_n = bpy.data.images.new(file_stem + "_normal", size, size)
    img_n.colorspace_settings.name = 'Non-Color'
    tc = nt.nodes.new("ShaderNodeTexImage"); tc.image = img_c
    tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = img_n
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tc.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value = 0.85
    low.data.materials.clear()
    low.data.materials.append(mat)

    bpy.ops.object.select_all(action='DESELECT')
    for h in highs:
        h.select_set(True)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    for img, kind, node in ((img_c, 'DIFFUSE', tc), (img_n, 'NORMAL', tn)):
        nt.nodes.active = node
        kw = dict(type=kind, use_selected_to_active=True, cage_extrusion=ray * 0.4, max_ray_distance=ray, margin=6)
        if kind == 'DIFFUSE':
            kw["pass_filter"] = {'COLOR'}
        bpy.ops.object.bake(**kw)
        img.filepath_raw = os.path.join(out_dir, img.name + ".png")
        img.file_format = 'PNG'
        img.save()
    return low


def export_glb(objs, path):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True,
                              export_apply=True, export_materials='EXPORT', export_image_format='JPEG', export_image_quality=92)
