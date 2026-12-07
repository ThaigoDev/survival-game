"""Árvores do jogo a partir do 'Various Forest Assets Pack' (dariiiii, Sketchfab, CC BY 4.0).
Para cada árvore escolhida: base do tronco na origem, altura ajustada, superfícies "bark" e
"leaves", cores de vértice para o vento (R) e oclusão da copa (G), normais da folhagem
apontando para fora da copa, e uma versão LOD (casca simplificada). Texturas extraídas
para assets/textures/trees/.
Uso: python build_trees.py <various.glb> <models_out> <textures_out>"""
import sys, os, math
import numpy as np
import bpy, bmesh
from mathutils import Vector, Matrix

SRC, MOUT, TOUT = sys.argv[1], sys.argv[2], sys.argv[3]
os.makedirs(MOUT, exist_ok=True); os.makedirs(TOUT, exist_ok=True)

# nome no jogo -> (nó do pacote, altura desejada em m)
TREES = {
    "oak_0": ("Oak_25", 14.0),
    "oak_1": ("Maple_24", 14.5),
    "beech_0": ("AshTree_1", 13.0),
    "beech_1": ("Maple_24", 12.0),
    "birch_0": ("Birch1_20", 14.0),
    "birch_1": ("Birch2_21", 16.0),
    "spruce_0": ("FirTree_17", 17.0),
    "spruce_1": ("NobleFirTree_18", 9.0),
    "pine_0": ("PineTree_19", 18.0),
    "pine_1": ("PineTree_19", 14.5),
}

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
textures = {}


def save_image(img, name, alpha):
    key = (img.name, alpha)
    if key in textures:
        return textures[key]
    w, h = img.size
    copy = img.copy()
    if max(w, h) > 1024:
        copy.scale(1024, int(1024 * h / w))
    ext = "png" if alpha else "jpg"
    path = os.path.join(TOUT, f"{name}.{ext}")
    copy.filepath_raw = path
    copy.file_format = 'PNG' if alpha else 'JPEG'
    if not alpha:
        bpy.context.scene.render.image_settings.quality = 90
    copy.save()
    textures[key] = os.path.basename(path)
    return textures[key]


def mat_images(mat):
    color = normal = None
    for n in mat.node_tree.nodes:
        if n.type != 'TEX_IMAGE' or n.image is None:
            continue
        targets = []
        stack = [l.to_node for l in n.outputs["Color"].links]
        while stack:
            t = stack.pop()
            targets.append(t.type)
            if t.type not in ('BSDF_PRINCIPLED', 'NORMAL_MAP'):
                for o in t.outputs:
                    stack += [l.to_node for l in o.links]
        if 'NORMAL_MAP' in targets:
            normal = n.image
        elif color is None:
            color = n.image
    return color, normal


def mesh_world(obj):
    me = obj.data.copy()
    me.transform(obj.matrix_world)
    return me


def build(game, node, height):
    root = bpy.data.objects[node]
    meshes = [c for c in root.children_recursive if c.type == 'MESH']
    bark_o = [m for m in meshes if 'Branch' not in m.data.materials[0].name] or meshes[:1]
    leaf_o = [m for m in meshes if 'Branch' in m.data.materials[0].name]
    parts = []
    for kind, objs in (("bark", bark_o), ("leaves", leaf_o)):
        for o in objs:
            parts.append((kind, mesh_world(o), o.data.materials[0]))
    # base do tronco na origem, altura ajustada
    allv = np.array([list(v.co) for _, me, _ in parts for v in me.vertices])
    bark_v = np.array([list(v.co) for k, me, _ in parts if k == "bark" for v in me.vertices])
    zmin = allv[:, 2].min(); zmax = allv[:, 2].max()
    low = bark_v[bark_v[:, 2] < zmin + 0.6]
    cx, cy = low[:, 0].mean(), low[:, 1].mean()
    s = height / (zmax - zmin)
    M = Matrix.Scale(s, 4) @ Matrix.Translation(Vector((-cx, -cy, -zmin)))
    for _, me, _ in parts:
        me.transform(M)
    H = height
    leaf_v = np.array([list(v.co) for k, me, _ in parts if k == "leaves" for v in me.vertices]) if leaf_o else allv
    crown_c = (leaf_v.min(0) + leaf_v.max(0)) / 2 if len(leaf_v) else np.array([0, 0, H * 0.6])
    crown_r = np.maximum((leaf_v.max(0) - leaf_v.min(0)) / 2, 0.5) if len(leaf_v) else np.array([3, 3, 3])
    trunk_r = None
    out_objs = []
    for kind in ("bark", "leaves"):
        mes = [me for k, me, _ in parts if k == kind]
        if not mes:
            continue
        mats = [m for k, _, m in parts if k == kind]
        bm = bmesh.new()
        for me in mes:
            bm.from_mesh(me)
        me = bpy.data.meshes.new(f"{game}_{kind}")
        bm.to_mesh(me); bm.free()
        V = np.array([list(v.co) for v in me.vertices])
        if kind == "bark":
            base = V[V[:, 2] < 0.5]
            trunk_r = float(np.percentile(np.hypot(base[:, 0], base[:, 1]), 80)) if len(base) else 0.3
        # cores: R = vento (0 no pé, cresce com a altura e com a distância do tronco), G = oclusão
        hgt = np.clip(V[:, 2] / H, 0, 1)
        rad = np.hypot(V[:, 0], V[:, 1]) / max(crown_r[0], crown_r[1])
        wind = np.clip(hgt ** 1.5 * 0.7 + rad * 0.4, 0, 1) if kind == "leaves" else np.clip(hgt ** 2 * 0.6, 0, 1)
        q = (V - crown_c) / crown_r
        dist = np.linalg.norm(q, axis=1)
        ao = np.clip(0.35 + 0.75 * dist, 0.35, 1.0) if kind == "leaves" else np.clip(0.55 + 0.5 * hgt, 0.5, 1.0)
        col = me.color_attributes.new("Col", 'BYTE_COLOR', 'POINT')
        rgba = np.c_[wind, ao, np.zeros_like(ao), np.ones_like(ao)].astype(np.float32)
        col.data.foreach_set("color", rgba.ravel())
        me.color_attributes.active_color = col
        if kind == "leaves":
            # normais para fora da copa (luz suave e volume)
            nrm = q / np.maximum(dist, 1e-4)[:, None] / crown_r
            nrm /= np.linalg.norm(nrm, axis=1)[:, None]
            # converte para normais por canto
            loop_n = [Vector(nrm[l.vertex_index].tolist()) for l in me.loops]
            me.normals_split_custom_set(loop_n)
        m = bpy.data.materials.new(kind)
        me.materials.append(m)
        img_c, img_n = mat_images(mats[0])
        tex_name = mats[0].name.replace(".", "_")
        info = {}
        if img_c:
            info["color"] = save_image(img_c, tex_name + ("_albedo" if kind == "bark" else "_leaves"), kind == "leaves")
        if img_n:
            info["normal"] = save_image(img_n, tex_name + "_normal", False)
        o = bpy.data.objects.new(f"{game}_{kind}", me)
        bpy.context.scene.collection.objects.link(o)
        out_objs.append((kind, o, info))
    return out_objs, trunk_r


def export(objs, path):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True,
                              export_apply=True, export_materials='EXPORT', export_vertex_color='ACTIVE',
                              export_all_vertex_colors=False, export_normals=True)


def join_kinds(objs, name):
    """junta as superfícies num objeto com 2 materiais (bark, leaves)"""
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    j = bpy.context.active_object
    j.name = name
    return j


report = {}
for game, (node, height) in TREES.items():
    objs, trunk_r = build(game, node, height)
    kinds = [o for _, o, _ in objs]
    j = join_kinds(kinds, game)
    export([j], os.path.join(MOUT, game + ".glb"))
    tris = sum(len(p.vertices) - 2 for p in j.data.polygons)
    # LOD: casca bem simplificada, folhagem igual (já são poucos cartões)
    lod = j.copy(); lod.data = j.data.copy(); lod.name = game + "_lod"
    bpy.context.scene.collection.objects.link(lod)
    bm = bmesh.new(); bm.from_mesh(lod.data)
    bark_faces = [f for f in bm.faces if f.material_index == 0]
    bm.free()
    dec = lod.modifiers.new("dec", 'DECIMATE')
    dec.ratio = 0.18
    dec.use_collapse_triangulate = True
    # só a casca: grupo de vértices
    vg = lod.vertex_groups.new(name="bark")
    idx = sorted({v for p in lod.data.polygons if p.material_index == 0 for v in p.vertices})
    vg.add(idx, 1.0, 'REPLACE')
    dec.vertex_group = "bark"
    dec.vertex_group_factor = 1.0
    bpy.ops.object.select_all(action='DESELECT'); lod.select_set(True); bpy.context.view_layer.objects.active = lod
    bpy.ops.object.modifier_apply(modifier="dec")
    export([lod], os.path.join(MOUT, game + "_lod.glb"))
    ltris = sum(len(p.vertices) - 2 for p in lod.data.polygons)
    mats = [m.name for m in j.data.materials]
    report[game] = (node, tris, ltris, round(trunk_r, 2), {k: i for k, _, i in objs}, mats)
    print(game, report[game], flush=True)
    bpy.data.objects.remove(lod)
    bpy.data.objects.remove(j)

import json
json.dump({k: {"node": v[0], "tris": v[1], "lod_tris": v[2], "trunk_r": v[3], "tex": v[4]} for k, v in report.items()},
          open(os.path.join(MOUT, "trees_report.json"), "w"), indent=1)
