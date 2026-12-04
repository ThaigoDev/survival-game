"""Gerador procedural de árvores, arbustos, samambaias e grama para o Lost Island.
Exporta .glb (2 primitivas: 0 = casca, 1 = folhagem) e uma versão LOD distante.
Cor de vértice: r = peso do vento (0 no chão, 1 nas pontas), g = oclusão (0 escuro .. 1 claro)."""
import json, math, random, struct
import numpy as np

OUT = '/home/claude/gen/models/'

class Part:
    def __init__(self):
        self.p, self.n, self.uv, self.c, self.i = [], [], [], [], []
    def add(self, p, n, uv, c):
        self.p.append(p); self.n.append(n); self.uv.append(uv); self.c.append(c)
        return len(self.p) - 1
    def tri(self, a, b, c):
        self.i += [a, b, c]

def norm(v):
    v = np.asarray(v, float); l = np.linalg.norm(v)
    return v / l if l > 1e-9 else v

def frame(d):
    d = norm(d)
    up = np.array([0, 1, 0]) if abs(d[1]) < 0.95 else np.array([1, 0, 0])
    x = norm(np.cross(up, d)); y = np.cross(d, x)
    return x, y

# ---------------------------------------------------------------- casca (tubos)
def tube(part, pts, radii, sides, sway, ao, v_scale=1.6, uv_u=1.0):
    """pts: lista de pontos (N,3) ao longo do galho; radii: raio em cada ponto; sway/ao por ponto."""
    rings = []
    vacc = 0.0
    for k, p in enumerate(pts):
        d = pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]
        x, y = frame(d)
        if k > 0:
            vacc += np.linalg.norm(pts[k] - pts[k - 1]) / v_scale
        ring = []
        for s in range(sides + 1):
            a = s / sides * math.tau
            nrm = math.cos(a) * x + math.sin(a) * y
            pos = p + nrm * radii[k]
            ring.append(part.add(pos, nrm, (s / sides * uv_u, vacc), (sway[k], ao[k], 0, 1)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        for s in range(sides):
            a, b = rings[k][s], rings[k][s + 1]
            c, d = rings[k + 1][s], rings[k + 1][s + 1]
            # glTF: anti-horário visto de fora = frente (a Godot converte na importação)
            part.tri(a, b, c); part.tri(b, d, c)

def curve(start, direction, length, segs, rnd, gravity=0.0, wobble=0.08):
    pts = [np.array(start, float)]
    d = norm(direction)
    step = length / segs
    for k in range(segs):
        d = norm(d + np.array([rnd.uniform(-wobble, wobble), -gravity, rnd.uniform(-wobble, wobble)]))
        pts.append(pts[-1] + d * step)
    return pts

# ---------------------------------------------------------------- folhagem (cartões)
def card(part, center, size, normal_dir, rnd, sway, ao, tilt_up=0.3, aspect=1.0):
    """Quad com textura de cacho de folhas. A normal aponta para fora da copa (luz suave e volumosa)."""
    n = norm(normal_dir)
    # orientação aleatória do cartão, puxada para "de pé" com um pouco de inclinação
    face = norm(n + np.array([rnd.uniform(-1, 1), rnd.uniform(-0.3, 0.3) + tilt_up, rnd.uniform(-1, 1)]) * 0.9)
    x, y = frame(face)
    rot = rnd.uniform(0, math.tau)
    rx = math.cos(rot) * x + math.sin(rot) * y
    ry = -math.sin(rot) * x + math.cos(rot) * y
    hw, hh = size * 0.5 * aspect, size * 0.5
    corners = [(-1, -1, 0, 1), (1, -1, 1, 1), (1, 1, 1, 0), (-1, 1, 0, 0)]
    ids = []
    for (sx, sy, u, v) in corners:
        pos = center + rx * sx * hw + ry * sy * hh
        ids.append(part.add(pos, n, (u, v), (sway, ao, 1, 1)))
    a, b, c, d = ids
    part.tri(a, b, c); part.tri(a, c, d)

def crown_normal(p, crown_center, flatten=1.0):
    v = (p - crown_center) * np.array([1, flatten, 1])
    return norm(v + np.array([0, 0.35, 0]))

# ---------------------------------------------------------------- espécies
def broadleaf(seed, height, trunk_r, crown_w, crown_h, crown_base, n_branches, leaf_size, n_cards,
              droop=0.0, spread=(0.6, 1.1), lod=False):
    rnd = random.Random(seed)
    bark, leaves = Part(), Part()
    sides = 5 if lod else 8
    # tronco levemente torto
    segs = 7 if lod else 12
    tpts = curve((0, -0.3, 0), (rnd.uniform(-0.05, 0.05), 1, rnd.uniform(-0.05, 0.05)), height * 0.82, segs, rnd, wobble=0.04)
    radii = [trunk_r * (1.35 if k == 0 else 1.0) * (1 - 0.75 * k / segs) for k in range(len(tpts))]
    sway = [0.04 * (k / segs) ** 2 for k in range(len(tpts))]
    ao = [0.55 + 0.35 * k / segs for k in range(len(tpts))]
    tube(bark, tpts, radii, sides, sway, ao, uv_u=2.0)
    crown_center = np.array([0, crown_base + crown_h * 0.5, 0])
    tips = []
    for b in range(n_branches):
        t = rnd.uniform(crown_base / height, 0.8)
        k = int(t * segs)
        start = tpts[k]
        ang = b / n_branches * math.tau + rnd.uniform(-0.4, 0.4)
        out = np.array([math.cos(ang), rnd.uniform(*spread), math.sin(ang)])
        L = crown_w * 0.5 * rnd.uniform(0.6, 1.0) * (1.15 - 0.5 * (t - crown_base / height))
        bsegs = 3 if lod else 5
        bpts = curve(start, out, L, bsegs, rnd, gravity=droop * 0.15, wobble=0.18)
        r0 = radii[k] * 0.45
        tube(bark, bpts, [r0 * (1 - 0.8 * j / bsegs) for j in range(len(bpts))], 4 if lod else 5,
             [0.15 + 0.5 * j / bsegs for j in range(len(bpts))], [0.6] * len(bpts))
        tips.append((bpts, 0.6))
        # sub-galhos
        if not lod:
            for sb in range(2):
                j = rnd.randint(1, bsegs - 1)
                sd = norm(bpts[j + 1] - bpts[j]) + np.array([rnd.uniform(-0.8, 0.8), rnd.uniform(-0.1, 0.5), rnd.uniform(-0.8, 0.8)])
                spts = curve(bpts[j], sd, L * 0.45, 3, rnd, gravity=droop * 0.2, wobble=0.2)
                tube(bark, spts, [r0 * 0.4 * (1 - 0.8 * q / 3) for q in range(4)], 4, [0.5 + 0.15 * q for q in range(4)], [0.65] * 4)
                tips.append((spts, 0.8))
    # cartões de folhas: distribuídos ao redor das pontas e preenchendo o volume da copa
    count = n_cards if not lod else max(14, n_cards // 7)
    size = leaf_size if not lod else leaf_size * 2.4
    for q in range(count):
        if q % 3 != 0 and tips:
            bp, w = tips[rnd.randrange(len(tips))]
            base = bp[rnd.randint(len(bp) // 2, len(bp) - 1)]
            p = base + np.array([rnd.gauss(0, 0.6), rnd.gauss(0, 0.45), rnd.gauss(0, 0.6)]) * size * 0.6
        else:
            # ponto aleatório dentro do elipsóide da copa (preenche vazios)
            while True:
                v = np.array([rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1)])
                if np.dot(v, v) <= 1:
                    break
            p = crown_center + v * np.array([crown_w * 0.42, crown_h * 0.42, crown_w * 0.42])
        p[1] -= droop * 0.4 * max(0.0, np.linalg.norm((p - crown_center)[[0, 2]]))
        rel = (p - crown_center) / np.array([crown_w * 0.5, crown_h * 0.5, crown_w * 0.5])
        outer = min(1.0, np.linalg.norm(rel))
        ao = 0.45 + 0.55 * max(0.0, min(1.0, 0.5 * outer + 0.5 * (rel[1] * 0.5 + 0.5)))
        sway = 0.7 + 0.3 * outer
        card(leaves, p, size * rnd.uniform(0.8, 1.2), crown_normal(p, crown_center), rnd, sway, ao)
    return bark, leaves

def conifer(seed, height, trunk_r, crown_base, crown_w, whorls, needle_size, lod=False, pine=False):
    rnd = random.Random(seed)
    bark, leaves = Part(), Part()
    segs = 6 if lod else 12
    tpts = curve((0, -0.3, 0), (0, 1, 0), height, segs, rnd, wobble=0.015)
    radii = [trunk_r * (1.3 if k == 0 else 1.0) * (1 - 0.9 * k / segs) for k in range(len(tpts))]
    tube(bark, tpts, radii, 5 if lod else 8, [0.05 * (k / segs) ** 2 for k in range(len(tpts))],
         [0.5 + 0.4 * k / segs for k in range(len(tpts))], uv_u=2.0)
    crown_center = np.array([0, crown_base + (height - crown_base) * 0.45, 0])
    for w in range(whorls):
        t = w / max(whorls - 1, 1)
        y = crown_base + (height - crown_base) * t
        reach = crown_w * 0.5 * (1 - t) ** (0.6 if pine else 0.95) + 0.4
        n = rnd.randint(4, 6)
        for b in range(n):
            ang = b / n * math.tau + rnd.uniform(-0.3, 0.3) + w * 0.7
            d = np.array([math.cos(ang), -0.15 if not pine else 0.15, math.sin(ang)])
            bpts = curve((0, y, 0), d, reach, 2 if lod else 4, rnd, gravity=0.05, wobble=0.08)
            if not lod:
                tube(bark, bpts, [trunk_r * 0.25 * (1 - t * 0.6) * (1 - 0.8 * j / 4) for j in range(len(bpts))], 4,
                     [0.2 + 0.2 * j for j in range(len(bpts))], [0.55] * len(bpts))
            # cartões de agulhas ao longo do galho, deitados (como ramos de abeto)
            cards_per = 3 if lod else 5
            for c in range(cards_per):
                j = (c + 0.5) / cards_per
                p = bpts[0] + (bpts[-1] - bpts[0]) * j + np.array([rnd.gauss(0, 0.15), rnd.gauss(0, 0.12), rnd.gauss(0, 0.15)])
                outv = norm(np.array([d[0], 0.6, d[2]]))
                sz = needle_size * (1.0 - 0.35 * t) * rnd.uniform(0.85, 1.15) * (1.8 if lod else 1.0)
                ao = 0.4 + 0.5 * t + 0.1 * j
                card(leaves, p, sz, outv, rnd, 0.6 + 0.4 * j, min(1.0, ao), tilt_up=1.4)
    # topo
    for c in range(2 if lod else 4):
        p = np.array([0, height - 0.3 - c * 0.4, 0])
        card(leaves, p, needle_size * 0.7, np.array([0, 1, 0]), rnd, 0.9, 1.0, tilt_up=0.2)
    return bark, leaves

def bush(seed, radius, height, n_cards, leaf_size):
    rnd = random.Random(seed)
    bark, leaves = Part(), Part()
    center = np.array([0, height * 0.45, 0])
    for b in range(5):
        ang = rnd.uniform(0, math.tau)
        pts = curve((0, -0.05, 0), (math.cos(ang) * 0.6, 1, math.sin(ang) * 0.6), height * 0.8, 3, rnd, wobble=0.2)
        tube(bark, pts, [0.035 * (1 - 0.7 * j / 3) for j in range(4)], 4, [0.1 + 0.25 * j for j in range(4)], [0.5] * 4)
    for q in range(n_cards):
        while True:
            v = np.array([rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1)])
            if np.dot(v, v) <= 1:
                break
        p = center + v * np.array([radius, height * 0.5, radius])
        p[1] = max(p[1], 0.15)
        outer = min(1.0, np.linalg.norm(v))
        card(leaves, p, leaf_size * rnd.uniform(0.8, 1.2), crown_normal(p, center), rnd, 0.3 + 0.5 * outer,
             0.45 + 0.5 * max(0, v[1] * 0.5 + 0.5 * outer), tilt_up=0.5)
    return bark, leaves

def fern(seed, fronds, length):
    rnd = random.Random(seed)
    bark, leaves = Part(), Part()
    for f in range(fronds):
        ang = f / fronds * math.tau + rnd.uniform(-0.25, 0.25)
        L = length * rnd.uniform(0.75, 1.1)
        rise = rnd.uniform(0.7, 1.1)
        dirv = np.array([math.cos(ang), 0, math.sin(ang)])
        side = np.array([-dirv[2], 0, dirv[0]])
        segs = 6
        ids = []
        for s in range(segs + 1):
            t = s / segs
            # arco: sobe e depois cai
            pos = dirv * L * t + np.array([0, (math.sin(t * math.pi * 0.85) * 0.55 * rise) * L * 0.6, 0])
            width = L * 0.26 * math.sin(math.pi * min(1, t * 1.1 + 0.04)) ** 0.6 + 0.01
            up = norm(np.array([0, 1, 0]) - dirv * 0.4 * (t - 0.5))
            # a textura da samambaia tem a fronde na horizontal: u ao longo, v na largura
            a = leaves.add(pos - side * width, up, (t, 1.0), (0.3 + 0.7 * t, 0.55 + 0.45 * t, 1, 1))
            b = leaves.add(pos + side * width, up, (t, 0.0), (0.3 + 0.7 * t, 0.55 + 0.45 * t, 1, 1))
            ids.append((a, b))
        for s in range(segs):
            a0, b0 = ids[s]; a1, b1 = ids[s + 1]
            leaves.tri(a0, a1, b0); leaves.tri(b0, a1, b1)
    return bark, leaves

def grass_cross(seed, width, height, planes=3):
    rnd = random.Random(seed)
    bark, leaves = Part(), Part()
    for k in range(planes):
        ang = k / planes * math.pi + rnd.uniform(-0.2, 0.2)
        dx = np.array([math.cos(ang), 0, math.sin(ang)]) * width * 0.5
        lean = np.array([rnd.uniform(-0.08, 0.08), 0, rnd.uniform(-0.08, 0.08)]) * height
        # 2 segmentos na vertical para o vento curvar a grama
        rows = []
        for s in range(3):
            t = s / 2
            base = lean * t * t + np.array([0, height * t, 0])
            col = (t, 0.35 + 0.65 * t, 1, 1)
            a = leaves.add(base - dx, (0, 1, 0), (0, 1 - t), col)
            b = leaves.add(base + dx, (0, 1, 0), (1, 1 - t), col)
            rows.append((a, b))
        for s in range(2):
            a0, b0 = rows[s]; a1, b1 = rows[s + 1]
            leaves.tri(a0, a1, b0); leaves.tri(b0, a1, b1)
    return bark, leaves

# ---------------------------------------------------------------- exportação GLB
def write_glb(path, parts):
    """parts: lista de (Part, nome_material). Partes vazias viram primitivas mínimas inexistentes (puladas)."""
    bin_data = bytearray(); views = []; accessors = []; prims = []; mats = []
    def push(arr, target, comp, typ, minmax=False):
        nonlocal bin_data
        while len(bin_data) % 4:
            bin_data.append(0)
        off = len(bin_data); raw = arr.tobytes(); bin_data += raw
        views.append({"buffer": 0, "byteOffset": off, "byteLength": len(raw), "target": target})
        acc = {"bufferView": len(views) - 1, "componentType": comp, "count": int(arr.shape[0]), "type": typ}
        if minmax:
            acc["min"] = arr.min(axis=0).tolist(); acc["max"] = arr.max(axis=0).tolist()
        accessors.append(acc)
        return len(accessors) - 1
    for part, mname in parts:
        if not part.i:
            continue
        P = np.array(part.p, np.float32); N = np.array([norm(n) for n in part.n], np.float32)
        UV = np.array(part.uv, np.float32); C = np.array(part.c, np.float32); I = np.array(part.i, np.uint32)
        attrs = {"POSITION": push(P, 34962, 5126, "VEC3", True), "NORMAL": push(N, 34962, 5126, "VEC3"),
                 "TEXCOORD_0": push(UV, 34962, 5126, "VEC2"), "COLOR_0": push(C, 34962, 5126, "VEC4")}
        idx = push(I, 34963, 5125, "SCALAR")
        mats.append({"name": mname, "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 1}, "doubleSided": True})
        prims.append({"attributes": attrs, "indices": idx, "material": len(mats) - 1})
    gl = {"asset": {"version": "2.0", "generator": "lost-island plants.py"}, "scene": 0, "scenes": [{"nodes": [0]}],
          "nodes": [{"mesh": 0, "name": "plant"}], "meshes": [{"primitives": prims, "name": "plant"}],
          "materials": mats, "buffers": [{"byteLength": len(bin_data)}], "bufferViews": views, "accessors": accessors}
    js = json.dumps(gl).encode()
    while len(js) % 4:
        js += b' '
    while len(bin_data) % 4:
        bin_data.append(0)
    total = 12 + 8 + len(js) + 8 + len(bin_data)
    with open(path, 'wb') as f:
        f.write(struct.pack('<III', 0x46546C67, 2, total))
        f.write(struct.pack('<II', len(js), 0x4E4F534A)); f.write(js)
        f.write(struct.pack('<II', len(bin_data), 0x004E4942)); f.write(bin_data)

SPECIES = {
    "oak":    lambda s, lod: broadleaf(s, 12.0, 0.42, 10.0, 7.0, 4.2, 9, 2.0, 230, droop=0.25, spread=(0.15, 0.6), lod=lod),
    "beech":  lambda s, lod: broadleaf(s, 16.0, 0.36, 8.0, 9.0, 6.0, 9, 1.9, 240, droop=0.1, spread=(0.4, 1.0), lod=lod),
    "birch":  lambda s, lod: broadleaf(s, 14.0, 0.2, 5.0, 8.0, 5.5, 8, 1.4, 200, droop=0.45, spread=(0.6, 1.4), lod=lod),
    "spruce": lambda s, lod: conifer(s, 17.0, 0.32, 1.8, 6.4, 13, 2.0, lod=lod),
    "pine":   lambda s, lod: conifer(s, 19.0, 0.3, 11.0, 6.0, 6, 2.2, lod=lod, pine=True),
}

if __name__ == '__main__':
    import os, sys
    os.makedirs(OUT, exist_ok=True)
    stats = {}
    for name, fn in SPECIES.items():
        for v in range(2):
            for lod in (False, True):
                bark, leaves = fn(1000 + v * 77 + sum(map(ord, name)), lod)
                fname = f"{name}_{v}{'_lod' if lod else ''}.glb"
                write_glb(OUT + fname, [(bark, "bark"), (leaves, "leaves")])
                stats[fname] = (len(bark.i) // 3, len(leaves.i) // 3)
    for v in range(2):
        b, l = bush(500 + v, 1.1 + v * 0.3, 1.3 + v * 0.3, 34, 1.0); write_glb(OUT + f"bush_{v}.glb", [(b, "bark"), (l, "leaves")]); stats[f"bush_{v}"] = (len(b.i)//3, len(l.i)//3)
        b, l = fern(600 + v, 9 + v * 2, 1.1 + v * 0.3); write_glb(OUT + f"fern_{v}.glb", [(l, "leaves")]); stats[f"fern_{v}"] = (0, len(l.i)//3)
    b, l = grass_cross(700, 1.1, 0.55); write_glb(OUT + "grass_cross.glb", [(l, "leaves")]); stats["grass"] = (0, len(l.i)//3)
    for k, v in stats.items():
        print(k, "bark tris", v[0], "leaf tris", v[1])

def branch_piece(seed):
    rnd = random.Random(seed)
    bark = Part()
    pts = curve((-0.65, 0.06, 0), (1, 0.02, 0), 1.3, 4, rnd, wobble=0.1)
    tube(bark, pts, [0.045 * (1 - 0.5 * j / 4) for j in range(5)], 5, [0] * 5, [0.8] * 5, v_scale=0.6)
    sp = curve(pts[2], (0.6, 0.2, 0.7), 0.5, 2, rnd, wobble=0.1)
    tube(bark, sp, [0.025, 0.018, 0.01], 4, [0] * 3, [0.8] * 3, v_scale=0.6)
    return bark

def fallen_log(seed, length=4.2, radius=0.32):
    rnd = random.Random(seed)
    bark = Part()
    pts = curve((-length / 2, radius * 0.75, 0), (1, 0, 0), length, 6, rnd, wobble=0.03)
    for p in pts:
        p[1] = radius * 0.75
    tube(bark, pts, [radius * (1 - 0.15 * j / 6) for j in range(7)], 9, [0] * 7, [0.7] * 7, v_scale=1.2)
    # galho quebrado saindo do tronco
    sp = curve(pts[4], (0.3, 0.8, 0.5), 0.9, 2, rnd, wobble=0.05)
    tube(bark, sp, [0.09, 0.06, 0.03], 5, [0] * 3, [0.7] * 3, v_scale=1.0)
    return bark

if __name__ == '__main__':
    write_glb(OUT + "branch.glb", [(branch_piece(901), "bark")])
    write_glb(OUT + "log_fallen.glb", [(fallen_log(902), "bark")])
    print("branch/log ok")
