import sys
"""Modelos de primeira pessoa e objetos: braço/mão, ferramentas, fogueira, arbusto de frutas, cogumelos.
Cada superfície tem um nome de material que o jogo troca pelo material certo
(skin, sleeve, wood, stone, rope, berries, cap, stem, leaves, bark, ash)."""
import math, random
import numpy as np
from plants import Part, write_glb, norm, frame, tube, curve, card, crown_normal

OUT = '/home/claude/gen/models/'

def sphere(part, center, radii, segs=10, rings=7, jitter=0.0, rnd=None, basis=None, uv_scale=1.0):
    """Esfera/elipsoide com UV esférico; jitter deforma (pedras). Triângulos anti-horários (glTF)."""
    rnd = rnd or random.Random(0)
    B = np.eye(3) if basis is None else np.asarray(basis)
    noise = {}
    rows = []
    for r in range(rings + 1):
        v = r / rings
        th = math.pi * v
        row = []
        for s in range(segs + 1):
            u = s / segs
            ph = math.tau * u
            d = np.array([math.sin(th) * math.cos(ph), math.cos(th), math.sin(th) * math.sin(ph)])
            key = (r, s % segs) if 0 < r < rings else (r, 0)
            if key not in noise:
                noise[key] = 1.0 + (rnd.uniform(-jitter, jitter) if jitter else 0.0)
            local = d * radii * noise[key]
            pos = center + B @ local
            nrm = norm(B @ (d / np.maximum(radii, 1e-6)))
            row.append(part.add(pos, nrm, (u * uv_scale, v * uv_scale), (0, 1, 0, 1)))
        rows.append(row)
    for r in range(rings):
        for s in range(segs):
            a, b = rows[r][s], rows[r][s + 1]
            c, d = rows[r + 1][s], rows[r + 1][s + 1]
            part.tri(a, b, c); part.tri(b, d, c)

def limb(part, pts, radii, sides=8, cap_end=True):
    """Tubo arredondado (dedos/braço) com tampa esférica na ponta."""
    pts = [np.asarray(p, float) for p in pts]
    tube(part, pts, radii, sides, [0] * len(pts), [1] * len(pts), v_scale=0.2)
    if cap_end:
        sphere(part, pts[-1], np.array([radii[-1]] * 3), segs=sides, rings=4)
    sphere(part, pts[0], np.array([radii[0]] * 3), segs=sides, rings=4)

def rot(axis, ang):
    axis = norm(axis); x, y, z = axis; c, s = math.cos(ang), math.sin(ang); C = 1 - c
    return np.array([[c + x*x*C, x*y*C - z*s, x*z*C + y*s], [y*x*C + z*s, c + y*y*C, y*z*C - x*s], [z*x*C - y*s, z*y*C + x*s, c + z*z*C]])

# ------------------------------------------------------------------ braço e mão
# Espaço local do braço: origem no centro do punho fechado, cabo da ferramenta passa
# pelo punho ao longo de +Y. Antebraço sai para +Z (em direção à câmera) e um pouco para baixo.
def arm():
    """Mão direita fechada em volta de um cabo vertical (eixo Y, raio ~1,7 cm).
    Dorso da mão voltado para +X/+Z (para a câmera), dedos dando a volta pela frente (-Z)."""
    skin, sleeve = Part(), Part()
    # palma/dorso
    sphere(skin, np.array([0.036, -0.004, 0.014]), np.array([0.021, 0.047, 0.032]), segs=12, rings=8)
    # 4 dedos: arco em volta do cabo (theta 0 = lado +X, 90° = frente -Z, 180° = lado -X)
    def circ(theta_deg, R, y):
        t = math.radians(theta_deg)
        return np.array([R * math.cos(t), y, -R * math.sin(t)])
    for f in range(4):
        y = 0.032 - f * 0.0215
        r = 0.0102 if f in (1, 2) else 0.0092
        R = 0.017 + r * 0.95
        knuckle = np.array([0.046, y, -0.004])
        wrap = 175 if f in (1, 2) else 160
        pts = [knuckle, circ(28, R + 0.004, y), circ(95, R, y), circ(wrap, R, y)]
        limb(skin, pts, [r * 1.1, r * 1.02, r * 0.97, r * 0.9], sides=8)
    # polegar: base no lado da câmera, cruza por fora dos dedos indicador/médio
    t0 = np.array([0.03, 0.022, 0.034])
    t1 = np.array([0.006, 0.038, 0.03])
    t2 = np.array([-0.022, 0.04, 0.012])
    t3 = np.array([-0.03, 0.034, -0.012])
    limb(skin, [t0, t1, t2, t3], [0.0145, 0.0125, 0.011, 0.0098], sides=8)
    # punho e antebraço (vai para trás/baixo/direita, saindo da tela)
    wrist = np.array([0.045, -0.04, 0.045])
    elbow = np.array([0.13, -0.24, 0.33])
    fpts = [wrist + (elbow - wrist) * t for t in np.linspace(0, 1, 6)]
    tube(skin, fpts, [0.025 + 0.013 * t for t in np.linspace(0, 1, 6)], 12, [0] * 6, [1] * 6, v_scale=0.3)
    sphere(skin, wrist + np.array([-0.004, 0.012, -0.012]), np.array([0.03, 0.03, 0.026]), segs=10, rings=6)
    # manga da camisa
    s0 = wrist + (elbow - wrist) * 0.45
    end = elbow + (elbow - wrist) * 0.4
    spts = [s0 + (end - s0) * t for t in np.linspace(0, 1, 5)]
    tube(sleeve, spts, [0.045, 0.049, 0.052, 0.054, 0.055], 12, [0] * 5, [1] * 5, v_scale=0.2)
    d = norm(elbow - wrist)
    x, y = frame(d)
    sphere(sleeve, s0, np.array([0.045, 0.045, 0.012]), segs=12, rings=4, basis=np.c_[x, y, d])
    return skin, sleeve

# ------------------------------------------------------------------ ferramentas
# Espaço da ferramenta: o cabo é o eixo Y; y=0 é onde a mão segura.
def handle(part, length, below, rnd, r=0.017):
    pts = curve((0, -below, 0), (0, 1, 0), length, 6, rnd, wobble=0.015)
    tube(part, pts, [r * (1.08 - 0.12 * k / 6) for k in range(7)], 8, [0] * 7, [1] * 7, v_scale=0.35)
    return pts[-1]

def lashing(part, center, axis, radius, turns=3, rnd=None):
    for t in range(turns):
        c = center + norm(axis) * (t - (turns - 1) / 2) * 0.012
        x, y = frame(axis)
        pts = [c + (math.cos(a) * x + math.sin(a) * y) * radius for a in np.linspace(0, math.tau, 13)]
        tube(part, pts, [0.004] * len(pts), 5, [0] * len(pts), [1] * len(pts), v_scale=0.05)

def axe():
    rnd = random.Random(7)
    wood, stone, rope = Part(), Part(), Part()
    top = handle(wood, 0.52, 0.12, rnd)
    head_c = top + np.array([0.0, -0.06, 0.0])
    # lâmina de pedra: elipsoide alongado para frente (-Z) e afinado na espessura
    sphere(stone, head_c + np.array([0, 0, -0.05]), np.array([0.022, 0.05, 0.075]), segs=10, rings=7, jitter=0.12, rnd=rnd)
    lashing(rope, head_c, np.array([0, 1, 0]), 0.028, 3)
    return wood, stone, rope

def pickaxe():
    rnd = random.Random(11)
    wood, stone, rope = Part(), Part(), Part()
    top = handle(wood, 0.55, 0.12, rnd)
    head_c = top + np.array([0.0, -0.05, 0.0])
    B = rot((1, 0, 0), math.radians(90))
    sphere(stone, head_c, np.array([0.022, 0.13, 0.026]), segs=10, rings=8, jitter=0.1, rnd=rnd, basis=B)
    lashing(rope, head_c, np.array([0, 1, 0]), 0.03, 3)
    return wood, stone, rope

def spear():
    rnd = random.Random(13)
    wood, stone, rope = Part(), Part(), Part()
    top = handle(wood, 1.25, 0.45, rnd, r=0.014)
    sphere(stone, top + np.array([0, 0.06, 0]), np.array([0.018, 0.075, 0.01]), segs=8, rings=6, jitter=0.08, rnd=rnd)
    lashing(rope, top, np.array([0, 1, 0]), 0.018, 3)
    return wood, stone, rope

# ------------------------------------------------------------------ fogueira
def campfire():
    rnd = random.Random(21)
    stone, wood, ash = Part(), Part(), Part()
    for k in range(9):
        a = k / 9 * math.tau + rnd.uniform(-0.12, 0.12)
        c = np.array([math.cos(a) * 0.5, 0.06, math.sin(a) * 0.5])
        sphere(stone, c, np.array([0.13, 0.09, 0.11]) * rnd.uniform(0.85, 1.15), segs=8, rings=5, jitter=0.15, rnd=rnd,
               basis=rot((0, 1, 0), -a))
    # lenha em forma de tenda
    for k in range(5):
        a = k / 5 * math.tau + 0.3
        base = np.array([math.cos(a) * 0.32, 0.02, math.sin(a) * 0.32])
        topp = np.array([math.cos(a) * 0.04, 0.42, math.sin(a) * 0.04])
        pts = [base + (topp - base) * t for t in np.linspace(0, 1, 4)]
        tube(wood, pts, [0.045, 0.042, 0.038, 0.03], 7, [0] * 4, [1] * 4, v_scale=0.4)
    # cinzas/brasas no centro
    sphere(ash, np.array([0, 0.0, 0]), np.array([0.34, 0.05, 0.34]), segs=12, rings=4, jitter=0.1, rnd=rnd)
    return stone, wood, ash

# ------------------------------------------------------------------ arbusto de frutas e cogumelos
def berry_bush(seed=31):
    from plants import bush
    rnd = random.Random(seed)
    bark, leaves = bush(seed, 0.85, 1.0, 30, 0.85)
    berries = Part()
    center = np.array([0, 0.5, 0])
    for k in range(26):
        while True:
            v = np.array([rnd.uniform(-1, 1), rnd.uniform(-0.6, 1), rnd.uniform(-1, 1)])
            if 0.55 < np.dot(v, v) <= 1:
                break
        p = center + v * np.array([0.8, 0.5, 0.8])
        for j in range(3):
            q = p + np.array([rnd.gauss(0, 0.03), rnd.gauss(0, 0.03), rnd.gauss(0, 0.03)])
            sphere(berries, q, np.array([0.022] * 3), segs=6, rings=4)
    return bark, leaves, berries

def mushroom(seed, n):
    rnd = random.Random(seed)
    cap, stem = Part(), Part()
    for k in range(n):
        off = np.array([rnd.uniform(-0.12, 0.12), 0, rnd.uniform(-0.12, 0.12)]) if k else np.zeros(3)
        h = rnd.uniform(0.07, 0.13); r = rnd.uniform(0.04, 0.07)
        pts = [off + np.array([0, -0.01, 0]), off + np.array([0.004, h * 0.5, 0]), off + np.array([0, h, 0])]
        tube(stem, pts, [0.016, 0.013, 0.012], 7, [0] * 3, [1] * 3, v_scale=0.1)
        sphere(cap, off + np.array([0, h, 0]), np.array([r, r * 0.55, r]), segs=10, rings=5, jitter=0.03, rnd=rnd)
    return cap, stem

if __name__ == '__main__':
    # mão, ferramentas e fogueira agora vêm do Blender (tools/blender/build_hand.py e build_props.py);
    # as versões simples abaixo ficam só como referência/fallback.
    if '--legacy' in sys.argv:
        for name, fn in (('tool_axe', axe), ('tool_pickaxe', pickaxe), ('tool_spear', spear)):
            w, st, r = fn(); write_glb(OUT + name + '.glb', [(w, 'wood'), (st, 'stone'), (r, 'rope')])
        st, w, a = campfire(); write_glb(OUT + 'campfire.glb', [(st, 'stone'), (w, 'wood'), (a, 'ash')])
    b, l, be = berry_bush(); write_glb(OUT + 'berry_bush.glb', [(b, 'bark'), (l, 'leaves'), (be, 'berries')])
    for v in range(2):
        c, st = mushroom(40 + v, 3 + v); write_glb(OUT + f'mushroom_{v}.glb', [(c, 'cap'), (st, 'stem')])
    print('props ok')
