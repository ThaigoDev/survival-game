"""Braços em primeira pessoa a partir de 'Fists (2025) | First Person Animations' (1Matzh, CC BY 4.0).
Gera malhas estáticas já posadas (o jogo anima por código):
  fp_arm_idle.glb   — braço direito relaxado, no espaço da câmera (câmera na origem olhando -Z)
  fp_arm_grip.glb   — só o braço direito, mão fechada em volta de um cabo de raio R;
                      espaço da pegada: cabo no eixo Y, centro da pegada na origem
Uso: python build_fp_arms.py <fists.glb> <saida_dir>"""
import sys, os, math
import numpy as np
import bpy
from mathutils import Matrix, Vector

SRC, OUT = sys.argv[1], sys.argv[2]
R = 0.0175          # raio do cabo das ferramentas
IDLE = ("rig|Idle", 10)
CAM = np.array([0.0, -0.02, 1.53])

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC, guess_original_bind_pose=False)
for n in ("Background_Background_0", "Icosphere"):
    if n in bpy.data.objects:
        bpy.data.objects.remove(bpy.data.objects[n])
arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
body = [o for o in bpy.data.objects if o.type == 'MESH' and o.parent == arm][0]
names = [b.name for b in arm.pose.bones]


def bone(prefix):
    return [n for n in names if n.startswith(prefix)][0]


def set_pose(action, frame):
    arm.animation_data.action = bpy.data.actions[action]
    bpy.context.scene.frame_set(frame)
    arm.animation_data.action = None   # congela a pose avaliada
    bpy.context.view_layer.update()


def head(n):
    return np.array(arm.matrix_world @ arm.pose.bones[n].head)


def posed_mesh():
    dg = bpy.context.evaluated_depsgraph_get()
    ev = body.evaluated_get(dg)
    me = bpy.data.meshes.new_from_object(ev, depsgraph=dg)
    me.transform(body.matrix_world)
    return me


def rot_about(p, axis, ang):
    return Matrix.Translation(Vector(p)) @ Matrix.Rotation(ang, 4, Vector(axis)) @ Matrix.Translation(-Vector(p))


def rodrigues(v, axis, ang):
    axis = axis / np.linalg.norm(axis)
    return v * math.cos(ang) + np.cross(axis, v) * math.sin(ang) + axis * np.dot(axis, v) * (1 - math.cos(ang))


def apply_chain(chain, rots):
    """chain: nomes dos ossos (pai->filho); rots: [(ponto, eixo, ângulo)] por junta, cumulativo."""
    M = Matrix.Identity(4)
    for bn, (p, ax, a) in zip(chain, rots):
        pb = arm.pose.bones[bn]
        # junta já movida pelas rotações anteriores
        pm = M @ Vector(p)
        M = rot_about(pm, ax, a) @ M
        cur_world = arm.matrix_world @ pb.matrix
        pb.matrix = arm.matrix_world.inverted() @ (M @ cur_world)
        bpy.context.view_layer.update()
    return M


def keep_side(me, side):
    """Remove os vértices cujo peso maior não é de um osso do lado pedido ('.R' ou '.L')."""
    import bmesh
    groups = {g.index: g.name for g in body.vertex_groups}
    bm = bmesh.new(); bm.from_mesh(me)
    dl = bm.verts.layers.deform.active
    kill = []
    for v in bm.verts:
        w_side = sum(w for gi, w in v[dl].items() if side in groups.get(gi, ""))
        w_tot = sum(w for gi, w in v[dl].items()) or 1.0
        if w_side / w_tot < 0.5:
            kill.append(v)
    bmesh.ops.delete(bm, geom=kill, context='VERTS')
    bm.to_mesh(me); bm.free()


def to_godot_blender(me, origin, X, Y, Z):
    """Leva a malha para um espaço (X,Y,Z) do Godot, escrito em coordenadas Blender (x,-z,y)
    para o exportador glTF (Z-up -> Y-up) produzir exatamente esse espaço."""
    B = np.array([X, Y, Z])            # linhas: eixos de destino
    C = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)
    M3 = C @ B
    M = Matrix(M3.tolist()).to_4x4() @ Matrix.Translation(-Vector(origin))
    me.transform(M)
    if M3.dot(np.ones(3)).size and np.linalg.det(M3) < 0:
        me.flip_normals()


def material():
    m = bpy.data.materials.new("skin")
    m.use_nodes = True
    nt = m.node_tree; bsdf = nt.nodes["Principled BSDF"]
    src = body.data.materials[0]
    imgs = [n.image for n in src.node_tree.nodes if n.type == 'TEX_IMAGE']
    diffuse = normal = None
    for n in src.node_tree.nodes:
        if n.type == 'TEX_IMAGE':
            for l in n.outputs["Color"].links:
                tn = l.to_node
                if tn.type == 'NORMAL_MAP':
                    normal = n.image
            if n.label.lower().startswith("diffuse") or n.image.name.endswith("0") or diffuse is None:
                pass
    # o importador marca a textura de cor como a que liga na Base Color (direto ou via mix)
    for n in src.node_tree.nodes:
        if n.type == 'TEX_IMAGE' and n.image is not normal and n.image.colorspace_settings.name == 'sRGB':
            if diffuse is None or n.image.size[0] >= diffuse.size[0]:
                linked = [l.to_node.type for l in n.outputs["Color"].links]
                if any(t in ('BSDF_PRINCIPLED', 'MIX', 'MIX_RGB', 'SEPARATE_COLOR') for t in linked) and diffuse is None:
                    diffuse = n.image
    tc = nt.nodes.new("ShaderNodeTexImage"); tc.image = diffuse
    nt.links.new(tc.outputs["Color"], bsdf.inputs["Base Color"])
    if normal is not None:
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = normal
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value = 0.6
    print("diffuse", diffuse and diffuse.name, "normal", normal and normal.name, flush=True)
    return m


def export(me, name, mat):
    me.materials.clear(); me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
    bpy.context.view_layer.objects.active = o
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True,
                              export_apply=True, export_materials='EXPORT', export_skins=False,
                              export_animations=False, export_image_format='JPEG', export_image_quality=90)
    print("exported", path, len(me.polygons), flush=True)
    return o


MAT = material()

# ------------------------------------------------------------------ 1) braços relaxados (câmera)
set_pose(*IDLE)
me_idle = posed_mesh()
keep_side(me_idle, ".R")   # só o braço direito: as duas mãos juntas no centro ficavam estranhas
to_godot_blender(me_idle, CAM, np.array([-1.0, 0, 0]), np.array([0, 0, 1.0]), np.array([0, 1.0, 0]))
export(me_idle, "fp_arm_idle", MAT)

# ------------------------------------------------------------------ 2) pegada no cabo (braço direito)
set_pose(*IDLE)
S = ".R_"
W = head(bone("DEF-hand" + S))
fingers = ["f_index", "f_middle", "f_ring", "f_pinky"]
chains = {f: [bone(f"DEF-{f}.0{i}{S}") for i in (1, 2, 3)] + [bone(f"DEF-{f}.03{S[:-1]}_end")] for f in fingers + ["thumb"]}
J = {f: [head(b) for b in ch] for f, ch in chains.items()}
MCP = np.array([J[f][0] for f in fingers])
l = J["f_index"][0] - J["f_pinky"][0]; l /= np.linalg.norm(l)
d = MCP.mean(0) - W; Lpalm = np.linalg.norm(d); d /= Lpalm
d = d - l * np.dot(d, l); d /= np.linalg.norm(d)
n = np.cross(d, l)
if np.dot(n, J["f_middle"][3] - J["f_middle"][0]) < 0:
    n = -n
# espessura da palma: vértices da mão projetados na normal
me_tmp = posed_mesh()
V = np.array([list(v.co) for v in me_tmp.vertices])
gnames = {g.index: g.name for g in body.vertex_groups}
dom = []
for v in body.data.vertices:
    gs = sorted(((g.weight, gnames[g.group]) for g in v.groups), reverse=True)
    dom.append(gs[0][1] if gs else "")
dom = np.array(dom)
bpy.data.meshes.remove(me_tmp)
is_palm = np.array([("palm" in g or "hand" in g) and ".R" in g for g in dom])
print("vértices da palma", int(is_palm.sum()), flush=True)
rel = V - W
u = rel @ d; s = rel @ l; h = rel @ n
s_mid = float((MCP - W).mean(0) @ l)
palm = is_palm & (u > 0.7 * Lpalm) & (u < 1.0 * Lpalm) & (np.abs(s - s_mid) < 0.02)
h_palm = float(h[palm].max())
h_back = float(h[palm].min())
print("palma: Lpalm", round(Lpalm, 3), "superfície", round(h_palm, 4), "dorso", round(h_back, 4), flush=True)

tilt = math.radians(14)
a = l * math.cos(tilt) + d * math.sin(tilt); a /= np.linalg.norm(a)
s_off = l * s_mid

# sinal da flexão: girar em +l deve levar a ponta para o lado da palma (+n)?
test = rodrigues(J["f_middle"][3] - J["f_middle"][0], l, 0.3)
flex_axis = l if np.dot(test - (J["f_middle"][3] - J["f_middle"][0]), n) > 0 else -l
rf = {"f_index": 0.0095, "f_middle": 0.0098, "f_ring": 0.0092, "f_pinky": 0.0082}
palm_pts = V[is_palm]


def rot_many(v, ax, th):
    """gira o vetor v em volta de ax por cada ângulo de th (array) -> (N,3)"""
    th = th[:, None]
    return v * np.cos(th) + np.cross(ax, v) * np.sin(th) + ax * np.dot(ax, v) * (1 - np.cos(th))


g0 = np.radians(np.arange(-20, 96, 3)); g1 = np.radians(np.arange(-10, 106, 3)); g2 = np.radians(np.arange(-10, 91, 3))
T0, T1, T2 = [x.ravel() for x in np.meshgrid(g0, g1, g2, indexing='ij')]


def solve_finger(f, Cc):
    pts = J[f]
    v = [pts[k + 1] - pts[k] for k in range(3)]
    p1 = pts[0] + rot_many(v[0], flex_axis, T0)
    p2 = p1 + rot_many(v[1], flex_axis, T0 + T1)
    p3 = p2 + rot_many(v[2], flex_axis, T0 + T1 + T2)
    P = [np.broadcast_to(pts[0], p1.shape), p1, p2, p3]
    samp = [P[k] + (P[k + 1] - P[k]) * t for k in range(3) for t in (0.25, 0.5, 0.75, 1.0)]
    S = np.stack(samp, 1)                       # (N,12,3)
    q = S - Cc
    r = np.linalg.norm(q - (q @ a)[..., None] * a, axis=2)
    target = R + rf[f] * 0.85          # dedos apertam o cabo de leve
    pen = np.clip(target - r, 0, None)
    gap = np.clip(r[:, 2:] - target, 0, None)
    cost = (pen ** 2).sum(1) * 4e4 + (gap ** 2).sum(1) * 8000 + (T2 - 0.7 * T1) ** 2 * 0.002 + np.clip(-T1, 0, None) * 0.01
    i = int(np.argmin(cost))
    return float(cost[i]), (T0[i], T1[i], T2[i])


best_c = None
for du in np.linspace(0.75, 1.2, 10):
    for dn in np.linspace(0.3, 1.2, 10):
        Cc = W + d * (du * Lpalm) + n * (h_palm * dn + R) + s_off
        q = palm_pts - Cc
        rp = np.linalg.norm(q - np.outer(q @ a, a), axis=1)
        if rp.min() < R - 0.003:      # o cabo não pode afundar na palma
            continue
        tot = sum(solve_finger(f, Cc)[0] for f in fingers)
        if best_c is None or tot < best_c[0]:
            best_c = (tot, du, dn, Cc)
print("cabo: du", round(best_c[1], 2), "dn", round(best_c[2], 2), "custo", round(best_c[0], 4), flush=True)
C = best_c[3]


def dist_axis(P):
    q = P - C
    return np.linalg.norm(q - np.outer(q @ a, a), axis=1)


def fk(pts, axes, angs):
    pts = [p.copy() for p in pts]
    for j, (ax, t) in enumerate(zip(axes, angs)):
        piv = pts[j]
        for k in range(j + 1, len(pts)):
            pts[k] = piv + rodrigues(pts[k] - piv, ax, t)
    return pts


solutions = {}
for f in fingers:
    c, angs = solve_finger(f, C)
    solutions[f] = (c, angs)
    print(f, "ângulos", [round(math.degrees(x)) for x in angs], "custo", round(c, 5), flush=True)

for f in fingers:
    angs = solutions[f][1]
    pts = J[f]
    apply_chain(chains[f][:3], [(pts[0], flex_axis, angs[0]), (pts[1], flex_axis, angs[1]), (pts[2], flex_axis, angs[2])])

# polegar: envolve o cabo pelo outro lado e repousa sobre o indicador
idx_now = [head(b) for b in chains["f_index"]]
target_tip = idx_now[1] + (idx_now[2] - idx_now[1]) * 0.5
target_tip = target_tip + (target_tip - C - a * np.dot(target_tip - C, a)) / max(np.linalg.norm(target_tip - C - a * np.dot(target_tip - C, a)), 1e-6) * 0.012
tp = J["thumb"]
thumb_dir = tp[1] - tp[0]; thumb_dir /= np.linalg.norm(thumb_dir)
bend_axis = np.cross(thumb_dir, n); bend_axis /= np.linalg.norm(bend_axis)
if np.dot(rodrigues(tp[3] - tp[1], bend_axis, 0.3) - (tp[3] - tp[1]), n) < 0:
    bend_axis = -bend_axis
fing_pts = np.array([p for f in fingers for p in [head(b) for b in chains[f]]])
best = None
for al in np.radians(np.arange(-50, 51, 6)):          # abdução (em volta de d)
    for be in np.radians(np.arange(-40, 61, 6)):      # oposição (em volta de n)
        q = fk(tp, [d], [al]); q = fk(q, [n], [be])
        for g1 in np.radians(np.arange(-10, 71, 6)):
            for g2 in np.radians(np.arange(-10, 81, 6)):
                qq = fk(q, [bend_axis, bend_axis, bend_axis], [0, g1, g2])
                samp = np.array([qq[k] + (qq[k + 1] - qq[k]) * t for k in range(3) for t in (0.33, 0.66, 1.0)])
                r = dist_axis(samp)
                pen = np.clip(R + 0.0105 - r, 0, None)
                dfing = np.min(np.linalg.norm(samp[:, None, :] - fing_pts[None], axis=2), axis=1)
                pen2 = np.clip(0.016 - dfing, 0, None)
                cost = (pen ** 2).sum() * 4e4 + (pen2 ** 2).sum() * 2e4 + np.sum((qq[3] - target_tip) ** 2) * 400 \
                    + np.sum((qq[2] - (C + a * np.dot(qq[2] - C, a))) ** 2) * 0.0
                if best is None or cost < best[0]:
                    best = (cost, (al, be, g1, g2))
al, be, g1, g2 = best[1]
print("polegar", [round(math.degrees(x)) for x in best[1]], "custo", round(best[0], 5), flush=True)
# aplica: abdução+oposição no metacarpo, flexões nas falanges
pb0 = chains["thumb"][0]
Rm = rot_about(tp[0], n, be) @ rot_about(tp[0], d, al)
pb = arm.pose.bones[pb0]
pb.matrix = arm.matrix_world.inverted() @ (Rm @ (arm.matrix_world @ pb.matrix)); bpy.context.view_layer.update()
q = [head(b) for b in chains["thumb"]]
bend_now = np.array(Rm.to_3x3() @ Vector(bend_axis))
apply_chain(chains["thumb"][1:3], [(q[1], bend_now, g1), (q[2], bend_now, g2)])

me_grip = posed_mesh()
keep_side(me_grip, ".R")
# espaço da pegada: Y = cabo (para o lado do indicador/polegar), X = dorso da mão, Z = X x Y
Yg = a; Xg = -n + a * np.dot(n, a); Xg /= np.linalg.norm(Xg); Zg = np.cross(Xg, Yg)
print("antebraço em Z da pegada:", round(float(np.dot(-d, Zg)), 3), flush=True)
to_godot_blender(me_grip, C, Xg, Yg, Zg)
export(me_grip, "fp_arm_grip", MAT)
np.save(os.path.join(OUT, "grip_frame.npy"), np.array([C, Xg, Yg, Zg]))
