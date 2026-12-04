"""Gera texturas de folhagem (PNG com alfa) para o Lost Island. Tudo procedural, sem assets externos."""
import math, random
from PIL import Image, ImageDraw, ImageFilter
OUT = '/home/claude/gen/out/'
SS = 4  # supersampling

def jitter(c, rnd, amt):
    return tuple(max(0, min(255, int(v + rnd.uniform(-amt, amt)))) for v in c)

def leaf_poly(cx, cy, length, width, angle, pointy=0.35, n=14):
    pts = []
    for i in range(n + 1):
        t = i / n
        # contorno de folha: largura máxima perto de 40% do comprimento
        w = width * math.sin(math.pi * t) ** (0.8) * (1 - pointy * t ** 3)
        pts.append((t * length, w))
    pts = pts + [(x, -y) for (x, y) in reversed(pts)]
    ca, sa = math.cos(angle), math.sin(angle)
    return [(cx + x * ca - y * sa, cy + x * sa + y * ca) for (x, y) in pts]

def draw_leaf(d, cx, cy, length, width, angle, col, rnd):
    d.polygon(leaf_poly(cx, cy, length, width, angle), fill=col + (255,))
    # nervura central mais escura
    vein = tuple(int(v * 0.72) for v in col)
    ex, ey = cx + math.cos(angle) * length * 0.92, cy + math.sin(angle) * length * 0.92
    d.line([(cx, cy), (ex, ey)], fill=vein + (255,), width=max(1, int(width * 0.12)))
    # meia-folha iluminada (dá volume)
    light = tuple(min(255, int(v * 1.18)) for v in col)
    pts = leaf_poly(cx, cy, length * 0.95, width * 0.85, angle)
    half = pts[: len(pts) // 2 + 1]
    if len(half) > 2:
        d.polygon(half, fill=light + (255,))
        d.line([(cx, cy), (ex, ey)], fill=vein + (255,), width=max(1, int(width * 0.12)))

def leaf_cluster(name, size, base_cols, leaf_len, count, seed, twig_col=(88, 64, 40)):
    rnd = random.Random(seed)
    S = size * SS
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # galhinhos finos ramificando do centro inferior
    twigs = []
    for k in range(7):
        a = -math.pi / 2 + rnd.uniform(-1.1, 1.1)
        L = S * rnd.uniform(0.3, 0.55)
        x0, y0 = S * 0.5 + rnd.uniform(-0.05, 0.05) * S, S * 0.75
        x1, y1 = x0 + math.cos(a) * L, y0 + math.sin(a) * L
        d.line([(x0, y0), (x1, y1)], fill=twig_col + (255,), width=int(S * 0.008))
        twigs.append((x0, y0, x1, y1))
    # folhas: mais densas no meio, com profundidade (fundo escuro, frente clara)
    for i in range(count):
        depth = i / count
        tx0, ty0, tx1, ty1 = twigs[rnd.randrange(len(twigs))]
        t = rnd.uniform(0.2, 1.0)
        cx = tx0 + (tx1 - tx0) * t + rnd.gauss(0, S * 0.12)
        cy = ty0 + (ty1 - ty0) * t + rnd.gauss(0, S * 0.12)
        r = math.hypot(cx - S / 2, cy - S / 2)
        if r > S * 0.47:
            continue
        L = leaf_len * S * rnd.uniform(0.75, 1.2)
        W = L * rnd.uniform(0.3, 0.42)
        ang = math.atan2(cy - S * 0.8, cx - S / 2) + rnd.uniform(-0.9, 0.9)
        base = base_cols[rnd.randrange(len(base_cols))]
        shade = 0.62 + 0.45 * depth
        col = jitter(tuple(int(v * shade) for v in base), rnd, 10)
        draw_leaf(d, cx - math.cos(ang) * L * 0.5, cy - math.sin(ang) * L * 0.5, L, W, ang, col, rnd)
    img = img.resize((size, size), Image.LANCZOS)
    img.save(OUT + name)
    return img

def needles(name, size, seed):
    rnd = random.Random(seed)
    S = size * SS
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    greens = [(38, 70, 34), (46, 82, 40), (30, 58, 30), (56, 92, 46)]
    # ramo principal vertical com ramos laterais
    def branch(x0, y0, ang, L, depth):
        x1, y1 = x0 + math.cos(ang) * L, y0 + math.sin(ang) * L
        d.line([(x0, y0), (x1, y1)], fill=(80, 58, 38, 255), width=max(2, int(S * 0.008 / (depth + 1))))
        steps = int(L / (S * 0.008))
        for s in range(steps):
            t = s / max(steps, 1)
            px, py = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            nl = S * 0.06 * (1.0 - 0.6 * t) * rnd.uniform(0.7, 1.1)
            for side in (-1, 1):
                a = ang + side * rnd.uniform(0.5, 0.95)
                col = jitter(greens[rnd.randrange(4)], rnd, 8) + (255,)
                d.line([(px, py), (px + math.cos(a) * nl, py + math.sin(a) * nl)], fill=col, width=max(2, int(S * 0.006)))
        if depth < 1:
            for s in range(1, 6):
                t = s / 6
                px, py = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
                for side in (-1, 1):
                    branch(px, py, ang + side * rnd.uniform(0.6, 0.9), L * 0.45 * (1 - t * 0.5), depth + 1)
    branch(S * 0.5, S * 0.97, -math.pi / 2, S * 0.9, 0)
    img = img.resize((size, size), Image.LANCZOS)
    img.save(OUT + name)

def grass(name, w, h, seed, blades, height_range, flowers=None, dry=0.0):
    rnd = random.Random(seed)
    W, H = w * SS, h * SS
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    tips = []
    order = sorted(range(blades), key=lambda i: rnd.random())
    for i in order:
        x0 = W * rnd.uniform(0.08, 0.92)
        hh = H * rnd.uniform(*height_range)
        bw = W * rnd.uniform(0.006, 0.013)
        bend = rnd.uniform(-0.35, 0.35) * hh
        segs = 10
        base_col = (38, 66, 18)
        tip_col = (128, 168, 52) if rnd.random() > dry else (178, 164, 84)
        tip_col = jitter(tip_col, rnd, 14)
        for s in range(segs):
            t0, t1 = s / segs, (s + 1) / segs
            def pos(t):
                return (x0 + bend * t * t, H - hh * t)
            (ax, ay), (bx, by) = pos(t0), pos(t1)
            w0, w1 = bw * (1 - t0 * 0.9), bw * (1 - t1 * 0.9)
            c = tuple(int(base_col[k] + (tip_col[k] - base_col[k]) * (t0 ** 0.7)) for k in range(3))
            d.polygon([(ax - w0, ay), (ax + w0, ay), (bx + w1, by), (bx - w1, by)], fill=c + (255,))
        tips.append(pos(1.0))
    if flowers:
        for _ in range(flowers['count']):
            x = W * rnd.uniform(0.1, 0.9)
            y = H * (1 - rnd.uniform(*flowers['height']))
            stem_col = (60, 96, 30, 255)
            d.line([(x, H), (x + rnd.uniform(-0.03, 0.03) * W, y)], fill=stem_col, width=int(W * 0.006))
            col = flowers['colors'][rnd.randrange(len(flowers['colors']))]
            r = W * flowers['size'] * rnd.uniform(0.8, 1.2)
            petals = flowers.get('petals', 5)
            for p in range(petals):
                a = p / petals * math.tau + rnd.uniform(-0.2, 0.2)
                px, py = x + math.cos(a) * r * 0.9, y + math.sin(a) * r * 0.6
                d.ellipse([px - r * 0.7, py - r * 0.5, px + r * 0.7, py + r * 0.5], fill=jitter(col, rnd, 12) + (255,))
            d.ellipse([x - r * 0.35, y - r * 0.3, x + r * 0.35, y + r * 0.3], fill=flowers.get('center', (230, 180, 40)) + (255,))
    img = img.resize((w, h), Image.LANCZOS)
    img.save(OUT + name)

def fern(name, w, h, seed):
    rnd = random.Random(seed)
    W, H = w * SS, h * SS
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # fronde horizontal: raque da esquerda para a direita, pinas dos dois lados
    y0 = H * 0.5
    n = 26
    for i in range(n):
        t = i / n
        x = W * (0.03 + 0.94 * t)
        y = y0 + math.sin(t * math.pi) * H * 0.04
        L = H * 0.46 * math.sin(math.pi * min(1.0, t * 1.15 + 0.05)) ** 0.7
        for side in (-1, 1):
            a = side * (math.pi / 2 - 0.55 - t * 0.3)
            col = jitter((62, 112, 38) if side < 0 else (74, 126, 44), rnd, 10)
            draw_leaf(d, x, y, L, L * 0.18, a, col, rnd)
    d.line([(W * 0.0, y0), (W * 0.99, y0)], fill=(70, 92, 34, 255), width=int(H * 0.025))
    img = img.resize((w, h), Image.LANCZOS)
    img.save(OUT + name)

if __name__ == '__main__':
    leaf_cluster('leaves_oak.png', 512, [(62, 104, 38), (74, 116, 42), (54, 92, 32), (86, 126, 46)], 0.085, 420, 11)
    leaf_cluster('leaves_beech.png', 512, [(84, 128, 44), (98, 142, 52), (72, 116, 40)], 0.075, 460, 23)
    leaf_cluster('leaves_birch.png', 512, [(116, 150, 56), (132, 164, 62), (100, 138, 50)], 0.058, 520, 37)
    leaf_cluster('leaves_bush.png', 512, [(58, 98, 36), (70, 112, 40), (50, 86, 32)], 0.07, 460, 41)
    needles('needles.png', 512, 53)
    grass('grass_short.png', 512, 256, 61, 140, (0.3, 0.7))
    grass('grass_tall.png', 512, 256, 67, 110, (0.55, 0.98), dry=0.15)
    grass('grass_yellow.png', 512, 256, 71, 110, (0.3, 0.75), flowers={'count': 9, 'height': (0.55, 0.9), 'size': 0.03, 'colors': [(250, 214, 40), (244, 196, 28)], 'center': (200, 120, 20)})
    grass('grass_white.png', 512, 256, 73, 110, (0.3, 0.75), flowers={'count': 8, 'height': (0.5, 0.88), 'size': 0.032, 'colors': [(246, 246, 238)], 'center': (240, 200, 50), 'petals': 8})
    grass('grass_wild.png', 512, 256, 79, 100, (0.35, 0.8), flowers={'count': 10, 'height': (0.5, 0.9), 'size': 0.026, 'colors': [(150, 96, 200), (90, 120, 220), (220, 70, 70), (240, 140, 180)], 'center': (240, 220, 120)})
    fern('fern.png', 512, 256, 83)
    print('ok')
