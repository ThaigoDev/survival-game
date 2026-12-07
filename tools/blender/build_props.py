"""Ferramentas (machado, picareta, lança) e fogueira realistas, geradas no Blender.
Peças de alta resolução com materiais procedurais -> malha leve com cor e normal assadas.
Eixos (Blender, Z para cima): o cabo segue +Z, y=0 do Godot = z=0 aqui (ponto da pegada);
a frente da ferramenta (-Z no Godot) é +Y no Blender.
Uso: python build_props.py <saida_dir> [axe|pickaxe|spear|campfire ...]"""
import sys, os, math, random
import numpy as np
import bpy, bmesh
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bakeutil as bu

OUT = sys.argv[1]
WHICH = sys.argv[2:] or ["axe", "pickaxe", "spear", "campfire"]


# ------------------------------------------------------------------ geometria base
def frame(t, up=(0, 0, 1)):
    t = np.array(t, float); t /= np.linalg.norm(t)
    u = np.array(up, float)
    if abs(np.dot(u, t)) > 0.95:
        u = np.array([1.0, 0, 0])
    x = np.cross(u, t); x /= np.linalg.norm(x)
    y = np.cross(t, x)
    return x, y


def tube(name, pts, radii, sides=16, cap=(True, True), mat=None, twist_frames=None):
    """Tubo por uma polilinha com transporte paralelo de quadro (sem torções)."""
    pts = [np.array(p, float) for p in pts]
    bm = bmesh.new()
    rings = []
    tang0 = pts[1] - pts[0]
    x, y = frame(tang0)
    for i, p in enumerate(pts):
        if i == 0:
            t = pts[1] - pts[0]
        elif i == len(pts) - 1:
            t = pts[-1] - pts[-2]
        else:
            t = pts[i + 1] - pts[i - 1]
        t /= np.linalg.norm(t)
        # transporte paralelo
        x = x - t * np.dot(x, t); x /= np.linalg.norm(x)
        y = np.cross(t, x)
        r = radii[i] if hasattr(radii, "__len__") else radii
        ring = []
        for k in range(sides):
            a = k / sides * math.tau
            v = p + (math.cos(a) * x + math.sin(a) * y) * r
            ring.append(bm.verts.new(v.tolist()))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(sides):
            a, b = rings[i][k], rings[i][(k + 1) % sides]
            c, d = rings[i + 1][(k + 1) % sides], rings[i + 1][k]
            bm.faces.new((a, b, c, d))
    if cap[0]:
        bm.faces.new(list(reversed(rings[0])))
    if cap[1]:
        bm.faces.new(rings[-1])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    if mat:
        me.materials.append(mat)
    return o


def polytope(name, support_pts, n_planes, inset, rnd, mat=None, extra_planes=()):
    """Pedra lascada: interseção de semiespaços tangentes a uma forma -> facetas planas (lascas)."""
    sp = np.array(support_pts, float)
    lo, hi = sp.min(0) - 0.05, sp.max(0) + 0.05
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector([(lo[i] + hi[i]) / 2 + v.co[i] * (hi[i] - lo[i]) for i in range(3)])
    planes = list(extra_planes)
    for _ in range(n_planes):
        n = np.array([rnd.gauss(0, 1) for _ in range(3)]); n /= np.linalg.norm(n)
        d = float((sp @ n).max()) - rnd.uniform(0, inset)
        planes.append((n, d))
    for n, d in planes:
        co = Vector((n * d).tolist())
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        res = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=Vector(n.tolist()), clear_outer=True)
        edges = [e for e in res["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        if edges:
            bmesh.ops.holes_fill(bm, edges=edges, sides=0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    if mat:
        me.materials.append(mat)
    return o


def refine(o, voxel, smooth_iter=2, disp=None, subsurf=0):
    if subsurf:
        m = o.modifiers.new("ss", 'SUBSURF'); m.levels = subsurf; bu.apply_mod(o, m)
    if voxel:
        m = o.modifiers.new("rm", 'REMESH'); m.mode = 'VOXEL'; m.voxel_size = voxel; bu.apply_mod(o, m)
    if smooth_iter:
        m = o.modifiers.new("sm", 'SMOOTH'); m.factor = 0.5; m.iterations = smooth_iter; bu.apply_mod(o, m)
    if disp:
        tex_kind, scale, strength = disp
        tex = bpy.data.textures.new(o.name + "_t", tex_kind)
        if tex_kind == 'VORONOI':
            tex.noise_scale = scale
            tex.distance_metric = 'DISTANCE'
        else:
            tex.noise_scale = scale; tex.noise_depth = 3
        m = o.modifiers.new("dp", 'DISPLACE'); m.texture = tex; m.strength = strength; m.mid_level = 0.5
        m.texture_coords = 'OBJECT' if False else 'LOCAL'
        bu.apply_mod(o, m)
    bu.activate(o)
    bpy.ops.object.shade_smooth()
    return o


def rope_path_strands(name, path, rope_r, mat, twist_per_m=55.0, strands=3, sides=6):
    """Corda de fibras torcidas seguindo um caminho: `strands` fios em hélice um em volta do outro."""
    path = [np.array(p, float) for p in path]
    # reamostra o caminho a cada ~1.2 mm
    dense = [path[0]]
    for a, b in zip(path[:-1], path[1:]):
        L = np.linalg.norm(b - a); n = max(1, int(L / 0.0012))
        for k in range(1, n + 1):
            dense.append(a + (b - a) * k / n)
    s_acc = np.concatenate([[0], np.cumsum([np.linalg.norm(b - a) for a, b in zip(dense[:-1], dense[1:])])])
    objs = []
    t0 = dense[1] - dense[0]
    x0, _ = frame(t0)
    frames = []
    x = x0
    for i, p in enumerate(dense):
        t = (dense[min(i + 1, len(dense) - 1)] - dense[max(i - 1, 0)]); t /= np.linalg.norm(t)
        x = x - t * np.dot(x, t); x /= np.linalg.norm(x)
        frames.append((t, x, np.cross(t, x)))
    sr = rope_r * 0.55
    off = rope_r - sr
    for s in range(strands):
        pts = []
        for i, p in enumerate(dense):
            t, x, y = frames[i]
            a = s / strands * math.tau + s_acc[i] * twist_per_m * math.tau
            pts.append(p + (math.cos(a) * x + math.sin(a) * y) * off)
        objs.append(tube(f"{name}_{s}", pts, sr, sides=sides, mat=mat))
    return objs


def helix(center_z0, center_z1, radius_fn, turns, phase=0.0, steps_per_turn=40):
    pts = []
    n = int(turns * steps_per_turn)
    for k in range(n + 1):
        u = k / n
        a = phase + u * turns * math.tau
        z = center_z0 + (center_z1 - center_z0) * u
        rx, ry = radius_fn(a, z)
        pts.append((math.cos(a) * rx, math.sin(a) * ry, z))
    return pts


def handle_obj(name, z0, z1, r0, r1, rnd, mat, bend=0.012, sides=18):
    n = 40
    pts, radii = [], []
    ph = rnd.uniform(0, math.tau)
    for k in range(n + 1):
        u = k / n
        z = z0 + (z1 - z0) * u
        # galho levemente torto, com nós (engrossamentos) espaçados
        x = bend * math.sin(u * math.pi * 1.2 + ph) + 0.002 * math.sin(u * 23 + ph)
        y = bend * 0.6 * math.sin(u * math.pi * 0.9 + ph * 0.7)
        knot = 0.0015 * math.exp(-((u - 0.37) / 0.03) ** 2) + 0.001 * math.exp(-((u - 0.71) / 0.025) ** 2)
        pts.append((x, y, z)); radii.append(r0 + (r1 - r0) * u + knot)
    o = tube(name, pts, radii, sides=sides, mat=mat)
    # bordas das pontas arredondadas + entalhes de faca (facetas suaves)
    m = o.modifiers.new("ss", 'SUBSURF'); m.levels = 2; bu.apply_mod(o, m)
    tex = bpy.data.textures.new(name + "_cuts", 'VORONOI'); tex.noise_scale = 0.03
    m = o.modifiers.new("dp", 'DISPLACE'); m.texture = tex; m.strength = 0.0018; m.mid_level = 0.6
    bu.apply_mod(o, m)
    tex2 = bpy.data.textures.new(name + "_grain", 'CLOUDS'); tex2.noise_scale = 0.004
    m = o.modifiers.new("dp2", 'DISPLACE'); m.texture = tex2; m.strength = 0.0005
    bu.apply_mod(o, m)
    bu.activate(o); bpy.ops.object.shade_smooth()
    return o, np.array(pts[-1])


def blade_shape(length, height, thick_back, sharp=0.0015, back=-0.02):
    """Pontos de suporte de uma lâmina em cunha: grossa atrás (perto do cabo), fio fino na frente (+Y)."""
    pts = []
    for i in range(25):
        u = i / 24
        y = back + (length - back) * u
        h = height * (0.42 + 0.58 * u ** 0.7) * (1.0 - 0.55 * max(0.0, u - 0.82) / 0.18)  # fio em leque, ponta arredondada
        t = thick_back * (1 - u) ** 1.3 + sharp
        for zz in (-h / 2, h / 2, -h / 4, h / 4, 0):
            for xx in (-t, t):
                pts.append((xx, y, zz))
    return pts


def build_axe():
    rnd = random.Random(7)
    wood, flint, rope = bu.mat_wood_carved("wood_hi"), bu.mat_stone("flint_hi", flint=True), bu.mat_rope()
    h, top = handle_obj("handle", -0.12, 0.42, 0.0175, 0.0155, rnd, wood)
    hz = 0.345
    # contorno lateral em gota: talão arredondado atrás, fio largo e convexo na frente (+Y)
    outline = []
    for k in range(48):
        a = k / 48 * math.tau
        outline.append((0.035 + 0.06 * math.cos(a), 0.026 * math.sin(a)))
        outline.append((0.085 + 0.034 * math.cos(a), 0.04 * math.sin(a)))
    pts = []
    for y, z in outline:
        u = min(1.0, max(0.0, (y + 0.025) / 0.145))
        t = 0.0165 * (1.0 - u) ** 1.2 + 0.0012
        pts.append((0.0, y, z + hz))
        pts.append((t, y * 0.97 + 0.001, z * 0.6 + hz)); pts.append((-t, y * 0.97 + 0.001, z * 0.6 + hz))
    head = polytope("head", pts, 64, 0.007, rnd, flint)
    refine(head, 0.0010, 1, ('VORONOI', 0.010, 0.0007))
    # amarração: voltas abaixo e acima da cabeça + "X" pelas laterais da pedra
    rr = 0.0032
    R = 0.0175 + rr
    def around(a, z):
        return (R, R)
    path = helix(hz - 0.065, hz - 0.045, around, 3.0, phase=0.2)
    # cruza pela lateral +X subindo até acima da cabeça
    side = 0.019 + rr
    path += [(side, 0.01, hz - 0.02), (side, 0.0, hz + 0.02), (R * 0.7, -R * 0.7, hz + 0.05)]
    path += helix(hz + 0.05, hz + 0.07, around, 2.5, phase=-math.pi / 4)[1:]
    a_end = -math.pi / 4 + 2.5 * math.tau
    path += [(-side, 0.0, hz + 0.02), (-side, 0.01, hz - 0.02), (-R * 0.7, -R * 0.7, hz - 0.042)]
    ropes = rope_path_strands("rope", path, rr, rope)
    return [h, head] + ropes


def build_pickaxe():
    rnd = random.Random(11)
    wood, stone, rope = bu.mat_wood_carved("wood_hi", tone=(0.46, 0.33, 0.21)), bu.mat_stone("stone_hi", tint=(0.34, 0.33, 0.31)), bu.mat_rope()
    h, top = handle_obj("handle", -0.12, 0.45, 0.018, 0.016, rnd, wood)
    hz = 0.38
    pts = []
    for i in range(31):
        u = i / 30
        y = -0.13 + 0.26 * u
        w = 0.024 * math.sin(u * math.pi) ** 0.7 + 0.002
        drop = -0.035 * (2 * u - 1) ** 2   # curva em arco para baixo nas pontas
        for xx in (-w, w):
            for zz in (-w * 1.1, w * 1.1, 0):
                pts.append((xx, y, hz + drop + zz))
    head = polytope("head", pts, 46, 0.003, rnd, stone)
    refine(head, 0.0012, 2, ('VORONOI', 0.015, 0.001))
    rr = 0.0034
    R = 0.018 + rr
    path = helix(hz - 0.065, hz - 0.04, lambda a, z: (R, R), 3.0)
    side = 0.027 + rr
    path += [(side, 0.0, hz - 0.03), (side, 0.0, hz + 0.03), (R * 0.7, R * 0.7, hz + 0.045)]
    path += helix(hz + 0.045, hz + 0.065, lambda a, z: (R, R), 2.5, phase=math.pi / 4)[1:]
    path += [(-side, 0.0, hz + 0.03), (-side, 0.0, hz - 0.03), (-R * 0.7, R * 0.7, hz - 0.04)]
    ropes = rope_path_strands("rope", path, rr, rope)
    return [h, head] + ropes


def build_spear():
    rnd = random.Random(13)
    wood, flint, rope = bu.mat_wood_carved("wood_hi", tone=(0.55, 0.41, 0.26)), bu.mat_stone("flint_hi", flint=True), bu.mat_rope()
    h, top = handle_obj("shaft", -0.45, 0.80, 0.0145, 0.0125, rnd, wood, bend=0.006)
    tz = 0.775
    pts = []
    for i in range(31):
        u = i / 30
        z = tz + 0.16 * u
        w = 0.022 * math.sin(min(1.0, u * 1.6) * math.pi * 0.62) * (1 - u) ** 0.6 + 0.001
        t = 0.0065 * (1 - u) + 0.0012
        for xx in (-t, t):
            for yy in (-w, w, 0):
                pts.append((xx, yy, z))
    tip = polytope("tip", pts, 40, 0.0025, rnd, flint)
    refine(tip, 0.0008, 1, ('VORONOI', 0.008, 0.0005))
    rr = 0.0026
    R = 0.0128 + rr
    path = helix(tz - 0.042, tz + 0.014, lambda a, z: (R, R), 10.0, steps_per_turn=36)
    ropes = rope_path_strands("rope", path, rr, rope, twist_per_m=70.0)
    return [h, tip] + ropes


def rock(name, center, radii, rnd, mat, rot_z=0.0):
    """Pedra de rio/campo: poliedro de faces quebradas, arredondado pela erosão."""
    pts = []
    for k in range(200):
        v = np.array([rnd.gauss(0, 1) for _ in range(3)]); v /= np.linalg.norm(v)
        pts.append(v * np.array(radii))
    o = polytope(name, pts, 26, max(radii) * 0.18, rnd, mat)
    refine(o, max(radii) * 0.03, 3, ('CLOUDS', 0.03, 0.008))
    for v in o.data.vertices:
        if v.co.z < -radii[2] * 0.5:
            v.co.z = -radii[2] * 0.5 + (v.co.z + radii[2] * 0.5) * 0.15
    o.matrix_world = Matrix.Translation(center) @ Matrix.Rotation(rot_z, 4, 'Z') @ Matrix.Rotation(rnd.uniform(-0.2, 0.2), 4, 'X')
    bu.apply_transform(o)
    return o


def build_campfire():
    rnd = random.Random(21)
    stone = bu.mat_stone("stone_hi", tint=(0.24, 0.235, 0.22))
    bark, cut, char, ash = bu.mat_bark(), bu.mat_cut_end(), bu.mat_charcoal(), bu.mat_ash()
    parts = []
    # anel de pedras (centro Godot y=0 -> z=0)
    for k in range(9):
        a = k / 9 * math.tau + rnd.uniform(-0.12, 0.12)
        s = rnd.uniform(0.85, 1.15)
        radii = (0.12 * s, 0.10 * s, 0.085 * s)
        c = Vector((math.cos(a) * 0.5, math.sin(a) * 0.5, 0.035 * s))
        parts.append(rock(f"st{k}", c, radii, rnd, stone, rot_z=a + math.pi / 2))
    # lenha em tenda: casca, ponta carbonizada perto do fogo, topo cortado na base
    for k in range(5):
        a = k / 5 * math.tau + 0.3 + rnd.uniform(-0.1, 0.1)
        base = np.array([math.cos(a) * 0.33, math.sin(a) * 0.33, 0.03])
        topp = np.array([math.cos(a + 0.25) * 0.035, math.sin(a + 0.25) * 0.035, 0.40 + rnd.uniform(-0.03, 0.03)])
        n = 24
        axis = topp - base; L = float(np.linalg.norm(axis))
        # construído ao longo de Z local (a casca segue o eixo do tronco) e depois posicionado
        pts = [np.array([0.0, 0.012 * math.sin(i / n * math.pi), L * i / n]) for i in range(n + 1)]
        r0 = rnd.uniform(0.04, 0.05)
        radii = [r0 * (1.0 - 0.3 * i / n) for i in range(n + 1)]
        o = tube(f"log{k}", pts, radii, sides=14)
        o.data.materials.append(bark); o.data.materials.append(char); o.data.materials.append(cut)
        q = Vector((0, 0, 1)).rotation_difference(Vector(axis.tolist()))
        Mw = Matrix.Translation(Vector(base.tolist())) @ q.to_matrix().to_4x4() @ Matrix.Rotation(rnd.uniform(0, 6.28), 4, 'Z')
        o.matrix_world = Mw
        # material por face: tampa de baixo = corte, parte de cima (perto do fogo) = carvão
        for p in o.data.polygons:
            cz = (Mw @ p.center).z
            if len(p.vertices) > 4:
                p.material_index = 2 if cz < 0.2 else 1
            elif cz > 0.25 + 0.03 * math.sin(p.center.x * 300):
                p.material_index = 1
        m = o.modifiers.new("ss", 'SUBSURF'); m.levels = 2; bu.apply_mod(o, m)
        tex = bpy.data.textures.new(f"log{k}_b", 'CLOUDS'); tex.noise_scale = 0.015
        m = o.modifiers.new("dp", 'DISPLACE'); m.texture = tex; m.strength = 0.004
        bu.apply_mod(o, m)
        bu.activate(o); bpy.ops.object.shade_smooth()
        parts.append(o)
    # galhos menores/gravetos no meio
    for k in range(6):
        a = rnd.uniform(0, math.tau)
        p0 = np.array([math.cos(a) * 0.22, math.sin(a) * 0.22, 0.015])
        p1 = np.array([math.cos(a + 2.4) * 0.18, math.sin(a + 2.4) * 0.18, 0.05])
        o = tube(f"twig{k}", [p0, (p0 + p1) / 2 + np.array([0, 0, 0.02]), p1], [0.012, 0.011, 0.009], sides=8, mat=char)
        parts.append(o)
    # cinzas: disco baixo e irregular
    bm = bmesh.new()
    bmesh.ops.create_circle(bm, cap_ends=True, segments=48, radius=0.36)
    me = bpy.data.meshes.new("ash"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("ash", me); bpy.context.scene.collection.objects.link(o); me.materials.append(ash)
    m = o.modifiers.new("ss", 'SUBSURF'); m.levels = 4; m.subdivision_type = 'SIMPLE'; bu.apply_mod(o, m)
    for v in o.data.vertices:
        r = math.hypot(v.co.x, v.co.y) / 0.36
        v.co.z = 0.035 * max(0.0, 1 - r * r) - 0.005
    tex = bpy.data.textures.new("ash_n", 'CLOUDS'); tex.noise_scale = 0.03
    m = o.modifiers.new("dp", 'DISPLACE'); m.texture = tex; m.strength = 0.012; m.direction = 'Z'
    bu.apply_mod(o, m)
    bu.activate(o); bpy.ops.object.shade_smooth()
    parts.append(o)
    # brasas (superfície separada com material emissivo do jogo: "ash")
    embers = []
    for k in range(14):
        a = rnd.uniform(0, math.tau); r = rnd.uniform(0, 0.2)
        c = Vector((math.cos(a) * r, math.sin(a) * r, 0.03 * (1 - (r / 0.36) ** 2) + 0.005))
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
        s = rnd.uniform(0.018, 0.032)
        for v in bm.verts:
            v.co = Vector((v.co.x * s * rnd.uniform(0.8, 1.4), v.co.y * s, v.co.z * s * 0.6)) + c
        me = bpy.data.meshes.new(f"emb{k}"); bm.to_mesh(me); bm.free()
        e = bpy.data.objects.new(f"emb{k}", me); bpy.context.scene.collection.objects.link(e)
        embers.append(e)
    return parts, embers


def build_stick():
    """Galho reto (item 'galho' na mão): casca, nós e um toco de ramo lateral."""
    rnd = random.Random(5)
    bark = bu.mat_bark()
    h, top = handle_obj("stick", -0.30, 0.42, 0.0185, 0.012, rnd, bark, bend=0.02, sides=14)
    side_base = np.array([0.006, 0.0, 0.17]); side_dir = np.array([0.55, 0.15, 0.82]); side_dir /= np.linalg.norm(side_dir)
    twig = tube("twig", [side_base, side_base + side_dir * 0.05, side_base + side_dir * 0.09], [0.008, 0.007, 0.0055], sides=10, mat=bark)
    m = twig.modifiers.new("ss", 'SUBSURF'); m.levels = 1; bu.apply_mod(twig, m)
    bu.activate(twig); bpy.ops.object.shade_smooth()
    return [h, twig]


def finish(name, highs, target, size, extra=None, ray=0.02):
    low = bu.bake_low(highs, target, size, name, OUT, name, ray=ray)
    objs = [low]
    if extra:
        for e in extra:
            e.data.materials.clear()
        em = bu.join(extra, name + "_embers")
        mat = bpy.data.materials.new("ash")
        em.data.materials.append(mat)
        bu.activate(em); bpy.ops.object.shade_flat()
        objs.append(em)
    for h in highs:
        bpy.data.objects.remove(h)
    bu.export_glb(objs, os.path.join(OUT, name + ".glb"))
    print(name, "tris", sum(bu.tris(o) for o in objs), flush=True)


for w in WHICH:
    bu.reset()
    if w == "axe":
        finish("tool_axe", build_axe(), 3600, 1024)
    elif w == "pickaxe":
        finish("tool_pickaxe", build_pickaxe(), 3600, 1024)
    elif w == "spear":
        finish("tool_spear", build_spear(), 3400, 1024)
    elif w == "stick":
        finish("stick", build_stick(), 1800, 512)
    elif w == "campfire":
        parts, embers = build_campfire()
        finish("campfire", parts, 9000, 2048, embers)
