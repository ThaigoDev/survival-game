"""Prévia da visão em primeira pessoa (rasterização simples com pintor + Lambert)."""
import sys, math, numpy as np, matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.collections import PolyCollection
sys.path.insert(0, '/home/claude/gen')
import props

def rotm(axis, ang):
    return props.rot(axis, ang)

def render(parts, fname, fov=75, W=640, H=360):
    """parts: lista de (Part, cor rgb, matriz 4x4 local->câmera)."""
    tris, cols, depth = [], [], []
    light = props.norm(np.array([0.4, 0.8, 0.45]))
    f = 1 / math.tan(math.radians(fov) / 2)
    aspect = W / H
    for part, col, M in parts:
        P = np.array(part.p); I = np.array(part.i).reshape(-1, 3)
        Ph = np.c_[P, np.ones(len(P))] @ M.T
        P = Ph[:, :3]
        for t in I:
            a, b, c = P[t]
            n = np.cross(b - a, c - a); ln = np.linalg.norm(n)
            if ln < 1e-12: continue
            n /= ln
            ctr = (a + b + c) / 3
            if np.dot(n, ctr) > 0:  # face de costas (câmera na origem olhando -Z)
                continue
            if max(a[2], b[2], c[2]) > -0.02: continue
            pts = [((v[0] / -v[2]) * f / aspect, (v[1] / -v[2]) * f) for v in (a, b, c)]
            sh = 0.35 + 0.65 * max(0.0, np.dot(n, light))
            tris.append(pts); cols.append(tuple(min(1, x * sh) for x in col)); depth.append(ctr[2])
    order = np.argsort(depth)
    fig = plt.figure(figsize=(W / 100, H / 100), dpi=100)
    ax = fig.add_axes([0, 0, 1, 1]); ax.set_xlim(-1, 1); ax.set_ylim(-1, 1); ax.axis('off')
    ax.add_patch(plt.Rectangle((-1, -1), 2, 2, color=(0.45, 0.62, 0.35)))
    ax.add_patch(plt.Rectangle((-1, 0), 2, 1, color=(0.6, 0.75, 0.92)))
    ax.add_collection(PolyCollection([tris[i] for i in order], facecolors=[cols[i] for i in order], edgecolors='none'))
    fig.savefig(fname); plt.close(fig)

def T(pos, R=np.eye(3), s=1.0):
    M = np.eye(4); M[:3, :3] = R * s; M[:3, 3] = pos; return M
