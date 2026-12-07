"""Cálculo da pose da mão (espaço Godot: Y para cima, câmera em +Z).
Cabo da ferramenta = eixo Y, raio HANDLE_R. Dorso da mão voltado para +X/+Z.
Dedos flexionam girando em torno de +Y (de -Z para -X), envolvendo o cabo."""
import math
import numpy as np

HANDLE_R = 0.0175

def Ry(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])

# dedos: MCP (nó), comprimentos das falanges, raio, abertura lateral
FINGERS = {
    "index":  {"mcp": (0.031, 0.031, -0.006), "len": (0.041, 0.024, 0.020), "r": 0.0098, "y_drift": 0.004},
    "middle": {"mcp": (0.032, 0.010, -0.009), "len": (0.045, 0.028, 0.022), "r": 0.0102, "y_drift": 0.0},
    "ring":   {"mcp": (0.031, -0.011, -0.007), "len": (0.042, 0.026, 0.021), "r": 0.0096, "y_drift": -0.002},
    "pinky":  {"mcp": (0.028, -0.030, -0.001), "len": (0.033, 0.020, 0.018), "r": 0.0085, "y_drift": -0.005},
}

def fk(mcp, lens, angles, base=np.array([0.0, 0.0, -1.0]), y_drift=0.0):
    pts = [np.array(mcp, float)]
    a = 0.0
    for L, da in zip(lens, angles):
        a += da
        d = Ry(a) @ base
        d = d + np.array([0, y_drift / max(L, 1e-6) * 0.0, 0])
        p = pts[-1] + d * L
        p[1] += y_drift * (L / sum(lens))
        pts.append(p)
    return pts

def seg_samples(pts, n=8):
    out = []
    for a, b in zip(pts[:-1], pts[1:]):
        for t in np.linspace(0, 1, n):
            out.append(a + (b - a) * t)
    return out

def axis_dist(p):
    return math.hypot(p[0], p[2])

def solve_finger(f):
    best = None
    for a1 in range(20, 105, 3):
        for a2 in range(30, 115, 3):
            for a3 in range(10, 80, 4):
                ang = [math.radians(a1), math.radians(a2), math.radians(a3)]
                pts = fk(f["mcp"], f["len"], ang, y_drift=f["y_drift"])
                samples = seg_samples(pts[1:], 6) + seg_samples(pts[:2], 6)[2:]
                min_req = HANDLE_R + f["r"] * 0.92
                pen = sum(max(0.0, min_req - axis_dist(p)) ** 2 for p in samples)
                # quer ficar justo ao cabo (encostado) sem atravessar
                snug = sum((axis_dist(p) - (HANDLE_R + f["r"])) ** 2 for p in seg_samples(pts[1:], 6))
                # a ponta do dedo deve ficar do lado da palma (x>0 é dorso; ponta perto de x~0..+0.01, z>0)
                tip = pts[-1]
                tip_pen = max(0.0, -tip[2]) ** 2 * 0.3
                cost = pen * 1e6 + snug * 400 + tip_pen * 100
                if best is None or cost < best[0]:
                    best = (cost, ang, pts)
    return best

def solve_hand():
    res = {}
    for name, f in FINGERS.items():
        cost, ang, pts = solve_finger(f)
        res[name] = {"pts": pts, "r": f["r"], "angles": [math.degrees(a) for a in ang], "cost": cost}
    return res

def relaxed_hand():
    res = {}
    for name, f in FINGERS.items():
        ang = [math.radians(a) for a in (24, 38, 20)]
        pts = fk(f["mcp"], f["len"], ang, y_drift=f["y_drift"] * 1.1)
        res[name] = {"pts": pts, "r": f["r"]}
    return res

if __name__ == "__main__":
    h = solve_hand()
    for k, v in h.items():
        print(k, [round(a) for a in v["angles"]], "cost", round(v["cost"], 4), "tip", np.round(v["pts"][-1], 3))

THUMB = {"cmc": (0.030, 0.026, 0.040), "len": (0.036, 0.029, 0.025), "r": (0.0135, 0.0115, 0.0105)}

def seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, float(np.dot(p - a, ab) / max(np.dot(ab, ab), 1e-12))))
    return float(np.linalg.norm(p - (a + ab * t)))

def solve_thumb(fingers):
    idx = fingers["index"]["pts"]; mid = fingers["middle"]["pts"]
    best = None
    for rise in (0.1, 0.2, 0.3, 0.4):
        base = np.array([-0.9, rise, 0.15]); base /= np.linalg.norm(base)
        for a1 in range(0, 60, 4):
            for a2 in range(0, 70, 5):
                for a3 in range(0, 60, 5):
                    # o polegar dá a volta pelo outro lado: gira de -X para -Z (ângulo negativo em Y)
                    ang = [-math.radians(a1), -math.radians(a2), -math.radians(a3)]
                    pts = [np.array(THUMB["cmc"], float)]
                    a = 0.0
                    for L, da in zip(THUMB["len"], ang):
                        a += da
                        pts.append(pts[-1] + (Ry(a) @ base) * L)
                    pen = 0.0; snug = 0.0
                    for k in range(1, 3):
                        for t in np.linspace(0, 1, 6):
                            p = pts[k] + (pts[k + 1] - pts[k]) * t
                            r = THUMB["r"][k]
                            need = HANDLE_R + r * 0.95
                            pen += max(0.0, need - axis_dist(p)) ** 2
                            for chain, rf in ((idx, 0.0098), (mid, 0.0102)):
                                dmin = min(seg_dist(p, chain[i], chain[i + 1]) for i in range(len(chain) - 1))
                                pen += max(0.0, r + rf * 0.9 - dmin) ** 2
                            snug += (axis_dist(p) - (HANDLE_R + r + 0.004)) ** 2
                    tip = pts[-1]
                    # ponta do polegar repousa por fora do indicador/médio, à frente-esquerda do cabo
                    goal = np.array([-0.022, 0.05, -0.02])
                    cost = pen * 1e6 + snug * 300 + float(np.sum((tip - goal) ** 2)) * 200
                    if best is None or cost < best[0]:
                        best = (cost, pts, [a1, a2, a3], rise)
    return best

if __name__ == "__main__":
    h = solve_hand()
    c, pts, ang, rise = solve_thumb(h)
    print("thumb", ang, rise, round(c, 4), np.round(pts, 3).tolist())
