"""Trees, bushes, rocks and flowers that every region uses."""
# set: WorldNature
from scipy.spatial import ConvexHull, cKDTree

from model import *

ROUGH = "Rock BigRock Boulder Pebbles".split()  # rough stone in the game (Plaster), the rest is smooth
from model import _noise

DARK = BARK_LOW
SUNNY, DEEP = LEAF_TOP, LEAF_LOW
STONE, PALE, FOOT = ROCK, ROCK_TOP, ROCK_LOW
GREEN = (LEAF, SUNNY, DEEP)
OAK = ("#5b8a35", "#a3bf52", "#2f5a30")  # of the oak woods: older and calmer than the rest


def mix(a, b, t):
    return a + (b - a) * np.clip(t, 0, 1)[:, None]


def puff(at, r, seed=0, colours=GREEN, lumps=9, lump=0.46, tris=None, turn=None, out=0.7):
    """A crown of clear round tufts, each with a sunlit top, a dark belly and shade in the folds between them"""
    rng = np.random.default_rng(seed)
    centres, radii = [(0, 0, 0)], [0.66]
    for i in range(lumps):
        z = 0.9 - 1.6 * (i + 0.5) / lumps
        a, w = i * 2.39996 + rng.uniform(-0.4, 0.4), math.sqrt(1 - z * z)
        centres.append((w * math.cos(a) * out, w * math.sin(a) * out, z * out + 0.05))
        radii.append(lump * rng.uniform(0.82, 1.12))
    centres, radii = np.array(centres), np.array(radii)
    m = fused([ball(c, k, 2) for c, k in zip(centres, radii)], 0.1, 1)
    m.V[:, 2] = np.where(m.V[:, 2] < -0.55, -0.55 + (m.V[:, 2] + 0.55) * 0.45, m.V[:, 2])
    gap = (np.linalg.norm(m.V[:, None] - centres[None], axis=2) - radii[None]) / radii[None]
    order = np.argsort(gap, axis=1)
    first = order[:, 0]
    fold = np.exp(-(np.take_along_axis(gap, order[:, 1:2], 1)[:, 0] - gap[np.arange(len(first)), first]) / 0.22)
    up = (m.V[:, 2] - centres[first, 2]) / radii[first]
    high = np.clip((m.V[:, 2] + 0.6) / 1.6, 0, 1)
    light = 0.55 * m.normals()[:, 2] + 0.45 * np.clip(up, -1, 1)
    leaf, sunny, deep = (linear(c) for c in colours)
    C = np.tile(leaf, (len(m.V), 1))
    C = mix(C, sunny, np.clip(light, 0, 1) ** 0.8 * (0.35 + 0.65 * high) * 1.1)
    C = mix(C, sunny * 1.12, np.clip(light - 0.55, 0, 1) * 2.0 * high)  # the crest of each tuft catches the sun
    C = mix(C, deep, np.clip(-light, 0, 1) * 0.9 + (1 - high) ** 2 * 0.35)
    C = mix(C, deep * 0.62, fold * 0.8 * (1 - 0.4 * np.clip(light, 0, 1)))
    m.C = np.clip(C * (1 + 0.08 * _noise(m.V, 0.5, seed))[:, None], 0, 1)
    m.S = np.full(len(m.V), 80.0)
    m = m.moved(at, (0, 0, seed * 53 if turn is None else turn), r)
    return lighter(m, tris) if tris else m


def leaves(at, r, seed=0, colours=GREEN, count=70, tris=60):
    """A crown that reads as foliage, not as balls: a dark uneven heart, and all over it sprays of leaves that hang
    outwards and down like shingles, sunlit above and deep in the shade below"""
    rng = np.random.default_rng(seed)
    leaf, sunny, deep = (linear(c) for c in colours)
    heart = rough_(ball((0, 0, 0), 0.8, 2), 0.7, 0.12, seed)
    heart.V[:, 2] = np.maximum(heart.V[:, 2], -0.55)
    high = np.clip((heart.V[:, 2] + 0.6) / 1.4, 0, 1)
    heart.C = mix(np.tile(deep * 0.6, (len(heart.V), 1)), leaf, high * 0.7)
    heart.S = np.full(len(heart.V), 80.0)
    V, T, C = [], [], []
    for i in range(count):
        z = 0.97 - 1.62 * (i + 0.5) / count
        a, w = i * 2.39996 + rng.uniform(-0.3, 0.3), math.sqrt(max(0, 1 - z * z))
        out = np.array((w * math.cos(a), w * math.sin(a), z))
        side = np.cross((0, 0, 1), out)
        side = side / (np.linalg.norm(side) + 1e-6) if w > 0.1 else np.array((1.0, 0, 0))
        down = np.cross(out, side)
        down *= -np.sign(down[2]) if abs(down[2]) > 0.05 else 1
        long, wide = rng.uniform(0.4, 0.62), rng.uniform(0.22, 0.34)
        root = out * rng.uniform(0.74, 0.92)
        tip = root + down * long * 0.75 + out * long * 0.55
        k = len(V)
        V += [root - down * 0.12 - side * wide * 0.5, root - down * 0.12 + side * wide * 0.5, root + down * long * 0.35 + side * wide + out * 0.18, tip, root + down * long * 0.35 - side * wide + out * 0.18]
        T += [(k, k + 2, k + 1), (k, k + 3, k + 2), (k, k + 4, k + 3)]
        light = np.clip(0.25 + 0.75 * z + rng.uniform(-0.18, 0.18), 0, 1)
        c = mix(np.array([deep]), leaf, np.array([min(1, light * 1.7)]))[0]
        c = c * (1 - max(0, light - 0.5) * 1.3) + sunny * max(0, light - 0.5) * 1.3
        C += [c * 0.72, c * 0.72, c, c * 1.14, c]
    spray = Mesh(np.array(V), T, np.clip(np.array(C), 0, 1), np.full(len(V), 80.0))
    up = spray.normals()  # every spray looks outwards
    middle = np.array(V)
    flat = np.array(T)
    turned = np.einsum("ij,ij->i", np.cross(middle[flat[:, 1]] - middle[flat[:, 0]], middle[flat[:, 2]] - middle[flat[:, 0]]), middle[flat[:, 0]]) < 0
    flat[turned] = flat[turned][:, ::-1]
    spray.T = flat
    turn = (0, 0, seed * 53)
    return lighter(heart, tris).moved(at, turn, r), spray.moved(at, turn, r)


def foliage(m, tufts, colours=GREEN, seed=0):
    for i, (at, r, count) in enumerate(tufts):
        for part in leaves(at, r, seed + i, colours, count):
            m.add(part)


def chisel(at, size, seed=0, cuts=11, detail=3):
    """A stone hewn with a few clean strokes: flat faces, crisp edges"""
    rng = np.random.default_rng(seed)
    m = ball(detail=detail)
    for i in range(cuts):
        n = rng.normal(size=3)
        if i < 2:
            n[2] = abs(n[2]) + 1.2
        n /= np.linalg.norm(n)
        m.V -= np.maximum(m.V @ n - rng.uniform(0.5, 0.86), 0)[:, None] * n
    low, high = m.V.min(0), m.V.max(0)
    m.V = (m.V - (low + high) / 2) / (high - low)
    return m.moved(at, (0, 0, seed * 31), size)


def stone(m, mesh, tris, mossy=0.74, colour=STONE):
    m.add(lighter(mesh, tris), colour, top=PALE, low=FOOT, moss=MOSS, mossy=mossy, sharp=24, patchy=0.1)


def leaf(points, widths, fold=0.3, thick=0.05, up=(0, 0, 1)):
    """A folded blade or frond along the points; widths: half its width at each point"""
    P = np.asarray(points, float)
    W = np.broadcast_to(np.asarray(widths, float), len(P))
    way = np.gradient(P, axis=0)
    way /= np.maximum(np.linalg.norm(way, axis=1), 1e-9)[:, None]
    side = np.cross(way, up)
    side /= np.maximum(np.linalg.norm(side, axis=1), 1e-9)[:, None]
    n = np.cross(side, way)
    V, T = [], []
    for i in range(len(P)):
        V += [P[i] - side[i] * W[i], P[i] - n[i] * fold * W[i], P[i] + side[i] * W[i]]
    for i in range(len(P) - 1):
        a, b = i * 3, i * 3 + 3
        T += [(a, a + 1, b + 1), (a, b + 1, b), (a + 1, a + 2, b + 2), (a + 1, b + 2, b + 1)]
    V, T = np.array(V), np.array(T)
    face = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]).sum(0)
    if face @ n.mean(0) < 0:
        T = T[:, ::-1]
    return Mesh(np.r_[V, V - np.repeat(n, 3, 0) * thick], np.r_[T, T[:, ::-1] + len(V)])


def arc(at, angle, reach, rise, droop, count=5, lean=0.0):
    """Points of a frond that leaves `at`, climbs and hangs over"""
    out = np.array((math.cos(angle), math.sin(angle), 0))
    t = np.linspace(0, 1, count)
    return np.asarray(at, float) + out * (reach * t + lean)[:, None] + np.array((0, 0, 1)) * (rise * np.sin(t * math.pi * 0.62) * 1.25 - droop * t**2)[:, None]


def trunk(m, points, r, tris=70, colour=BARK, roots=4, spread=1.0, low=DARK, sides=7, count=6):
    m.add(tube(curve(points, count), np.linspace(r, r * 0.55, count), sides), colour, tris=tris, low=low, top=None)
    for i in range(roots):
        a = i * 2 * math.pi / roots + 0.4
        out = np.array((math.cos(a), math.sin(a), 0))
        m.add(tube([out * r * 0.4 + (0, 0, r * 1.5), out * r * 1.3 + (0, 0, r * 0.5), out * r * 2.2 * spread + (0, 0, -0.1)], [r * 0.55, r * 0.4, r * 0.1], 5), colour, low=low)


def limb(m, points, r0, r1, colour=BARK, sides=5, count=4):
    m.add(tube(curve(points, count), np.linspace(r0, r1, count), sides), colour)


def crowns(m, tufts, colours=GREEN, seed=0):
    for i, (at, r, tris) in enumerate(tufts):
        m.add(puff(at, r, seed + i, colours, tris=tris))


def fruit(m, at, r, colour, low=None):
    m.add(lathe([(0, -r), (r * 0.9, -r * 0.4), (r, r * 0.3), (r * 0.45, r), (0, r * 0.8)], at, 5), colour, low=low, patchy=0)


# ---- trees


def Oak(m):
    """An old oak: a short thick trunk that forks low, and a broad uneven crown with gaps that show the limbs"""
    trunk(m, [(0, 0, -0.5), (0.7, 0.2, 3), (0.1, 0.4, 6.5), (0.6, 0, 11)], 1.7, colour="#75583c")
    limb(m, [(0.3, 0.2, 4.6), (3.4, 0.7, 7.0), (6.6, 1.2, 11)], 0.85, 0.35, "#75583c")
    limb(m, [(0.2, 0.2, 5.6), (-3.0, -0.8, 8), (-6.0, -1.4, 11.6)], 0.8, 0.3, "#75583c")
    limb(m, [(0.2, 0.2, 6.6), (0.6, 3.0, 9), (1.0, 5.4, 11)], 0.55, 0.25, "#75583c")
    foliage(m, [((0.6, -0.4, 16.4), (6.2, 5.6, 4.4), 60), ((7.0, 1.0, 12.4), (4.6, 4.2, 3.3), 38), ((-6.4, -1.4, 13.0), (4.8, 4.4, 3.5), 40), ((1.2, 5.6, 12.4), (4.2, 3.6, 3.0), 32), ((-0.6, -5.6, 11.8), (4.0, 3.5, 2.8), 30)], OAK, 1)
    m.tris = 1080


def Oak2(m):
    """An old spreading oak: a short forked trunk, wide and flat, one side heavier"""
    trunk(m, [(0, 0, -0.5), (-0.5, 0.1, 3), (-0.2, 0, 6)], 1.7, tris=60, count=5)
    limb(m, [(-0.2, 0, 5), (2.6, 0.4, 7.6), (6.0, 0.6, 9.6), (7.6, 0.4, 11.4)], 1.0, 0.35, count=5)
    limb(m, [(-0.3, 0, 5.2), (-3.0, -0.4, 8.4), (-5.2, -0.8, 12.4)], 0.95, 0.35, count=5)
    limb(m, [(-0.2, 0.2, 5.6), (0.2, 2.4, 9), (0.8, 3.6, 12.6)], 0.7, 0.3)
    crowns(m, [((8.2, 0.4, 13.2), (5.4, 5.0, 3.3), 200), ((-5.6, -1.0, 15.4), (5.0, 4.7, 3.8), 200), ((1.2, 3.6, 15.6), (4.4, 4.2, 3.2), 160), ((1.4, -3.6, 12.6), (3.7, 3.4, 2.5), 120), ((-9.2, 1.2, 11.4), (2.9, 2.7, 2.0), 90)], seed=5)
    m.tris = 900


def Maple(m):
    c = ("#e07a28", "#ffc64a", "#a03c22")
    trunk(m, [(0, 0, -0.5), (-0.3, 0, 4), (0.3, 0.2, 9), (0, 0, 14)], 1.2)
    limb(m, [(0, 0, 6.5), (2.0, 0.3, 9), (2.8, 0.5, 12)], 0.55, 0.3)
    crowns(m, [((0, 0, 19.5), (4.6, 4.4, 5.2), 220), ((3.4, 0.6, 14.2), (3.6, 3.4, 3.4), 140), ((-3.2, -0.6, 15.2), (3.7, 3.5, 3.6), 140), ((0.2, -3.0, 13.2), (3.0, 2.8, 2.6), 100)], c, 11)
    m.tris = 820


def Blossom(m):
    c = ("#f29ab8", "#ffe1ea", "#b9567f")
    wood = "#5d4038"
    trunk(m, [(0, 0, -0.5), (1.2, 0, 3), (0.6, 0.3, 6.5), (2.2, 0.2, 9.5)], 1.0, colour=wood, low="#3a2726")
    limb(m, [(0.9, 0.2, 5), (-2.2, 0.3, 7.2), (-4.6, 0.2, 9.4)], 0.55, 0.25, wood)
    limb(m, [(1.4, 0.2, 7.5), (4.2, -0.4, 9.2), (6.0, -0.6, 10.4)], 0.45, 0.22, wood)
    crowns(m, [((2.2, 0.2, 12.6), (4.6, 4.2, 3.0), 200), ((-4.9, 0.2, 10.8), (3.6, 3.2, 2.3), 130), ((6.6, -0.6, 11.4), (3.2, 3.0, 2.1), 120), ((0.6, 3.2, 10.6), (2.8, 2.6, 1.9), 90)], c, 21)
    m.tris = 760


def Birch(m):
    c = ("#86b840", "#e0e56a", "#55873a")
    m.add(tube(curve([(0, 0, -0.5), (0.6, 0.2, 5), (0.0, 0, 11), (0.7, 0.1, 17)], 8), np.linspace(0.8, 0.3, 8), 7), "#efe8d8", low="#a5957f", tris=80)
    for i, z in enumerate((2.0, 4.4, 6.9, 9.4, 11.6)):
        m.add(lathe([(0, -0.16), (0.36, 0), (0, 0.16)], (0.5 * math.cos(i * 2) + 0.3, 0.55 * math.sin(i * 2 + 1), z), 4, (90, 0, i * 115)), "#4d4038", patchy=0)
    limb(m, [(0.2, 0, 10), (1.6, 0.6, 12), (2.2, 0.9, 13.6)], 0.3, 0.16, "#e2dac8")
    foliage(m, [((0.7, 0, 19.0), (3.0, 2.9, 4.8), 40), ((2.5, 0.9, 14.2), (2.7, 2.4, 2.7), 24), ((-2.0, -0.8, 13.4), (2.8, 2.5, 2.9), 26)], ("#7fa444", "#c3cf68", "#4c7438"), 31)
    m.tris = 640


def Pine(m):
    trunk(m, [(0, 0, -0.5), (0.15, 0, 5), (0, 0, 12)], 1.0, tris=50, roots=3)
    for i in range(5):
        z, r = 4.2 + i * 3.7, 5.5 - i * 1.0
        skirt = lathe([(0, 0.6), (r * 0.72, -0.15), (r, -1.0), (r * 0.93, -0.4), (r * 0.5, 2.0), (r * 0.16, 4.7), (0, 5.0)], (0.22 * (-1) ** i, 0.12 * i, z), 12)
        a = np.arctan2(skirt.V[:, 1], skirt.V[:, 0])
        out = np.hypot(skirt.V[:, 0], skirt.V[:, 1]) / r
        skirt.V[:, 2] -= 0.7 * np.cos(a * 6 + i) * np.clip(out, 0, 1) ** 2
        m.add(rough_(skirt, 2.0, 0.25, i), "#2f6b45", sharp=60, top="#8fbb5c", low="#1c4536")
    m.tris = 700


def Willow(m):
    c = ("#7fa646", "#d2de6c", "#4a7435")
    trunk(m, [(0, 0, -0.5), (-0.8, 0, 3.5), (0.4, 0.2, 7), (-0.3, 0, 10)], 1.5, spread=1.2)
    limb(m, [(0, 0, 6.5), (3.0, 0.6, 9.5), (5.2, 0.8, 11)], 0.7, 0.3)
    limb(m, [(-0.2, 0, 7), (-3.2, -0.8, 9.8), (-5.4, -1.0, 11)], 0.7, 0.3)
    crowns(m, [((0, 0, 13.6), (7.6, 7.2, 3.6), 260)], c, 41)
    rng = np.random.default_rng(3)
    for i in range(15):
        a = i * 2 * math.pi / 15 + rng.uniform(-0.15, 0.15)
        r, long = rng.uniform(5.6, 7.2), rng.uniform(6.5, 10.5)
        x, y = r * math.cos(a), r * math.sin(a)
        sway = rng.uniform(-0.6, 0.6)
        pts = [(x * 0.86, y * 0.86, 13.4), (x, y, 12.4 - long * 0.3), (x * 1.04 + sway, y * 1.04, 12.4 - long * 0.7), (x * 1.0 + sway * 1.6, y * 1.0, 12.4 - long)]
        m.add(tube(curve(pts, 4), [0.75, 0.62, 0.42, 0.06], 4), c[0], top=c[1], low=c[2], sharp=70)
    m.tris = 900


def Apple(m):
    trunk(m, [(0, 0, -0.5), (0.4, 0.1, 3), (-0.2, 0, 6), (0.2, 0, 8)], 1.25)
    limb(m, [(0.1, 0, 4.5), (2.4, 0.4, 6.4), (3.8, 0.6, 7.8)], 0.55, 0.3)
    limb(m, [(0, 0, 5), (-2.2, -0.4, 6.6), (-3.6, -0.6, 8)], 0.5, 0.28)
    foliage(m, [((0.2, 0, 11.6), (5.4, 5.2, 3.7), 44), ((4.4, 0.6, 9.0), (3.3, 3.1, 2.5), 24), ((-4.2, -0.7, 9.3), (3.4, 3.2, 2.6), 26)], ("#638f3c", "#a9c25a", "#355f33"), 51)
    for i, (x, y, z) in enumerate(((5.6, 2.6, 8.1), (2.2, 5.0, 10.2), (-2.6, 4.9, 10.0), (-6.3, 1.6, 8.6), (-4.4, -3.4, 8.3), (0.6, -5.5, 10.6), (4.6, -2.9, 7.7), (3.4, 3.2, 13.6), (-2.9, -2.8, 14.0), (0.8, 4.2, 8.0))):
        fruit(m, (x, y, z), 0.55, "#c23a2c")
    m.tris = 800


def Dead(m):
    grey, ash = "#8d8274", "#4e463f"
    trunk(m, [(0, 0, -0.5), (0.6, 0, 4), (-0.3, 0.2, 8), (0.8, 0, 12.5)], 1.15, colour=grey, low=ash, tris=80)
    for pts, r in (([(0.3, 0, 5.5), (3.2, 0.4, 7.6), (4.4, 0.8, 11.2), (6.6, 0.6, 12.6)], 0.5), ([(-0.1, 0.1, 7.5), (-2.8, -0.4, 9.4), (-3.6, -0.6, 13), (-5.8, -0.2, 14.4)], 0.46), ([(0.6, 0, 11.5), (0.2, 1.6, 14), (1.2, 2.4, 16.8)], 0.36), ([(0.7, 0, 12), (1.8, -1.2, 14.6), (1.4, -1.8, 17.6)], 0.34), ([(3.9, 0.6, 9.6), (4.0, 2.4, 11), (3.4, 3.4, 13)], 0.22), ([(-3.4, -0.5, 11.6), (-3.2, -2.2, 13), (-4.2, -2.8, 15)], 0.2)):
        m.add(tube(curve(pts, 5), np.linspace(r, 0.05, 5), 5), grey, low=ash)
    m.add(lathe([(0, 0), (0.5, 0.1), (0.42, 0.5), (0, 0.4)], (0.72, -0.2, 6.2), 5, (80, 0, 0)), "#2c2522", patchy=0)
    m.tris = 420


def Palm(m):
    pts = curve([(0, 0, -0.5), (1.2, 0, 5), (3.4, 0, 10.5), (4.4, 0, 15.5)], 8)
    stem = tube(pts, np.array([1.25, 0.9, 0.95, 0.8, 0.84, 0.7, 0.72, 0.6]), 6)
    m.add(stem, "#a98458", low="#6d4f39", top="#c9a877", sharp=50)
    top = np.array((4.4, 0, 15.4))
    for i in range(8):
        a = i * math.pi / 4 + 0.2
        long = 7.5 if i % 2 else 6.4
        P = arc(top, a, long, 2.2 if i % 2 else 3.4, 6.0 if i % 2 else 3.6, 5)
        m.add(leaf(P, [0.5, 1.35, 1.25, 0.8, 0.06], 0.55, 0.08), "#4f9a45", top="#b5d95e", low="#2c6a3c", sharp=40)
    for i in range(3):
        fruit(m, top + (0.7 * math.cos(i * 2.1), 0.7 * math.sin(i * 2.1), -0.75), 0.55, "#6a4a2e")
    m.shaded = 0.4
    m.tris = 520


def Giant(m):
    """The Elderwood tree, 110 tall"""
    bark, dusk = "#6d4a36", "#3f2a22"
    trunk(m, [(0, 0, -2), (3, 1, 18), (-2, 0, 38), (1, -1, 58)], 9, tris=220, colour=bark, roots=7, spread=1.25, low=dusk, sides=10, count=8)
    for pts, r in (([(0, 0, 36), (16, 3, 48), (28, 5, 62)], 4.2), ([(-1, 0, 40), (-17, -4, 52), (-27, -6, 66)], 4.0), ([(0, 0, 44), (3, 16, 56), (5, 24, 68)], 3.4), ([(0, 0, 42), (-2, -15, 54), (-3, -24, 64)], 3.4), ([(1, -1, 56), (4, 2, 70), (2, 1, 82)], 4.6)):
        m.add(tube(curve(pts, 5), np.linspace(r, r * 0.45, 5), 7), bark, low=dusk)
    c = ("#549a42", "#bcdc62", "#2f7040")
    crowns(m, [((2, 0, 92), (30, 28, 18), 330), ((31, 6, 72), (20, 19, 13), 230), ((-30, -7, 76), (21, 19, 14), 230), ((5, 27, 76), (18, 17, 12), 200), ((-3, -27, 72), (19, 17, 12), 200), ((18, -17, 84), (15, 14, 10), 160), ((-16, 17, 88), (15, 14, 10), 160)], c, 61)
    m.add(lathe([(0, 0), (3.6, 0.6), (3.0, 4.2), (0, 3.4)], (8.2, -2.5, 20), 7, (75, 0, -20)), "#2a1c18", patchy=0)
    m.add(puff((-9.5, 2, 30), (5, 3.4, 3), 70, ("#6f9a3e", "#b7d45c", "#3f6a33"), tris=90))
    m.add(puff((9, 4, 12), (4.4, 3.2, 2.6), 71, ("#6f9a3e", "#b7d45c", "#3f6a33"), tris=80))
    m.tris = 2450


# ---- green


def Bush(m):
    foliage(m, [((0, 0, 1.5), (2.5, 2.2, 1.9), 26), ((1.9, 0.7, 1.0), (1.6, 1.4, 1.25), 14)], OAK, 71)
    m.tris = 230


def Hedge(m):
    """6 long, along X: clipped, with flat ends so that a row grows together"""
    rng = np.random.default_rng(4)
    parts = [box((0, 0, 1.3), (6.0, 1.7, 2.7), 0.5, segments=2)]
    for i in range(34):
        x, side = rng.uniform(-2.7, 2.7), rng.choice((-1, 1))
        if rng.random() < 0.4:
            parts.append(ball((x, rng.uniform(-0.6, 0.6), 2.62), rng.uniform(0.36, 0.56), 1))
        else:
            parts.append(ball((x, side * 0.84, rng.uniform(0.5, 2.3)), rng.uniform(0.34, 0.54), 1))
    skin = rough_(fused(parts, 0.13, 1), 0.9, 0.09, 3)
    skin.V[:, 0] = np.clip(skin.V[:, 0], -3.0, 3.0)
    skin.V[:, 1] *= 1 + 0.16 * (1 - skin.V[:, 2] / 2.9)  # wider at the foot
    lumps = _noise(skin.V, 0.42, 8)
    mesh = paint(skin, LEAF, top=LEAF_TOP, low=LEAF_LOW, sharp=75, patchy=0.1)
    mesh.C = mix(mesh.C, linear(LEAF_LOW) * 0.7, np.clip(-lumps * 1.6, 0, 0.6))
    mesh.C = mix(mesh.C, linear(LEAF_TOP), np.clip(lumps * 1.2, 0, 0.4) * (skin.V[:, 2] > 1.2))
    m.add(mesh)
    for i, x in enumerate((-2.1, 0.2, 2.3)):
        m.add(tube([(x, 0, -0.2), (x + 0.1, 0.05, 0.7)], 0.2, 4, False), BARK, low=DARK)
    m.tris = 330


def Fern(m):
    for i in range(8):
        a = i * math.pi / 4 + 0.3 * (i % 2)
        P = arc((0, 0, 0.1), a, 2.6 if i % 2 else 1.9, 1.5 if i % 2 else 2.3, 1.5 if i % 2 else 0.6, 4)
        m.add(leaf(P, [0.12, 0.6, 0.5, 0.04], 0.5, 0.05), "#4c8f3e", top="#a8d05a", low="#2a5f35", sharp=40)
    m.shaded = 0.3
    m.tris = 200


def blades(m, count, spread, tall, seed, colours=("#6fa33c", "#c1d95c", "#44752f")):
    rng = np.random.default_rng(seed)
    for i in range(count):
        a, r = i * 2.39996, spread * math.sqrt((i + 0.3) / count)
        h, lean = rng.uniform(*tall), rng.uniform(0.3, 1.0)
        way = a + rng.uniform(-1, 1)
        P = arc((r * math.cos(a), r * math.sin(a), -0.05), way, lean * h * 0.5, h * 0.8, -h * 0.2, 3)
        m.add(leaf(P, [0.24, 0.2, 0.02], 0.4, 0.03), colours[0], top=colours[1], low=colours[2], sharp=40)
    m.shaded = 0.2


def Tuft(m):
    blades(m, 5, 0.4, (1.5, 2.8), 9)
    m.tris = 90


def Grass(m):
    """A wide low patch: tussocks of blades, the outer ones lying over"""
    rng = np.random.default_rng(12)
    for i in range(23):
        tussock, k = i // 4, i % 4
        a, r = tussock * 2.39996, 2.7 * math.sqrt((tussock + 0.2) / 6)
        a, r = a + 0.25 * k, r + 0.3 * math.sin(k * 2.2)
        h = rng.uniform(1.2, 2.3) * (1.15 - 0.3 * r / 3.2)
        way = tussock * 2.39996 + (k - 1.5) * 1.5 + rng.uniform(-0.3, 0.3)
        reach = h * rng.uniform(0.25, 0.6)
        foot = np.array((r * math.cos(a), r * math.sin(a), -0.1))
        tip = foot + (math.cos(way) * reach, math.sin(way) * reach, h)
        mid = (foot + tip) / 2 + (math.cos(way) * reach * 0.25, math.sin(way) * reach * 0.25, h * 0.12)
        blade = tube([foot, mid, tip], [0.3, 0.22, 0.015], 3, False)
        m.add(blade, "#5f9438" if i % 3 else "#6fa33c", top="#bfd65a", low="#3f6e2e", sharp=30)
    m.shaded = 0.25
    m.tris = 280


def stalk(m, x, y, h, lean=(0.1, 0), colour="#5c9440"):
    m.add(tube([(x, y, -0.1), (x + lean[0], y + lean[1], h)], 0.07, 3, False), colour, low="#3e6e33")
    return (x + lean[0], y + lean[1], 0)


def bed(m, count, spread, tall, seed):
    """Where the flowers of a clump stand, with a few leaves at their feet"""
    rng = np.random.default_rng(seed)
    out = []
    for i in range(count):
        a, r = i * 2.39996, spread * math.sqrt((i + 0.4) / count)
        out.append((r * math.cos(a), r * math.sin(a), rng.uniform(*tall), rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2)))
    for i in range(4):
        a = i * 1.7 + seed
        m.add(leaf(arc((0.3 * math.cos(a), 0.3 * math.sin(a), 0), a, spread * 0.9, 0.7, 0.2, 3), [0.1, 0.3, 0.03], 0.4, 0.03), "#5c9a40", top="#a9cf58", low="#3a6b31", sharp=40)
    m.shaded = 0.25
    return out


def bloom(r, petals=5, cup=0.3):
    """A flower seen from above: round petals about a middle, both sides"""
    V, T = [(0, 0, 0)], []
    n = petals * 4
    for k in range(n):
        far = (0.3, 0.86, 1.0, 0.86)[k % 4]
        a = (k // 4 + (0.0, 0.2, 0.5, 0.8)[k % 4]) * 2 * math.pi / petals
        V.append((r * far * math.cos(a), r * far * math.sin(a), r * cup * far**2))
    for k in range(n):
        T += [(0, 1 + k, 1 + (k + 1) % n), (0, 1 + (k + 1) % n, 1 + k)]
    return Mesh(V, T)


def Flowers(m):
    """White flowers with five round petals, to be tinted"""
    for i, (x, y, h, lx, ly) in enumerate(bed(m, 6, 1.4, (0.8, 1.7), 4)):
        at = stalk(m, x, y, h, (lx, ly), "#c9d8b8")
        head = (at[0], at[1], h)
        m.add(bloom(0.56 + 0.08 * (i % 3)).moved(head, (lx * 110, ly * 110, i * 50)), "#ffffff", patchy=0, sharp=60)
        m.add(lathe([(0, -0.02), (0.15, 0.05), (0, 0.17)], head, 5, (lx * 110, ly * 110, 0)), "#d9d2b4", patchy=0)
    m.shaded = 0.3
    m.tris = 380


def Daisy(m):
    for x, y, h, lx, ly in bed(m, 6, 1.3, (0.8, 1.5), 6):
        at = stalk(m, x, y, h, (lx, ly))
        m.add(lathe([(0, h), (0.55, h + 0.1), (0.5, h + 0.16), (0, h + 0.1)], at, 8, (lx * 60, ly * 60, 0)), "#fffdf2", patchy=0)
        m.add(lathe([(0, h + 0.08), (0.2, h + 0.12), (0, h + 0.3)], at, 5, (lx * 60, ly * 60, 0)), "#f6c22e", patchy=0)
    m.tris = 330


def Poppy(m):
    for x, y, h, lx, ly in bed(m, 6, 1.4, (1.1, 2.0), 8):
        at = stalk(m, x, y, h, (lx, ly))
        m.add(lathe([(0, h - 0.05), (0.34, h), (0.56, h + 0.34), (0.3, h + 0.2), (0, h + 0.14)], at, 6, (lx * 70, ly * 70, 0)), "#e2382c", low="#b3221f", patchy=0)
        m.add(lathe([(0, h + 0.12), (0.14, h + 0.2), (0, h + 0.3)], at, 4), "#2b2222", patchy=0)
    m.tris = 330


def Lavender(m):
    for x, y, h, lx, ly in bed(m, 9, 1.3, (1.6, 2.6), 10):
        at = stalk(m, x, y, h * 0.6, (lx * 0.6, ly * 0.6), "#7d9a62")
        m.add(lathe([(0, h * 0.5), (0.2, h * 0.6), (0.26, h * 0.78), (0.1, h * 0.95), (0, h)], (x + lx * 0.6, y + ly * 0.6, 0), 5, (-ly * 25, lx * 25, 0)), "#8b6fd0", top="#c3a8f2", low="#5d4a9c", patchy=0)
    m.tris = 330


def Carpet(m):
    """A flat bed of flowers 12 wide, white, to be tinted"""
    rng = np.random.default_rng(5)
    pad = lathe([(0, -0.1), (6.0, -0.1), (5.6, 0.22), (3.4, 0.42), (0, 0.5)], sides=14)
    a = np.arctan2(pad.V[:, 1], pad.V[:, 0])
    wide = 1 + 0.1 * np.sin(a * 3 + 1) + 0.07 * np.sin(a * 5)
    pad.V[:, 0] *= wide
    pad.V[:, 1] *= wide * 0.92
    m.add(pad, "#dcdcdc", top="#f4f4f4", low="#b4b4b4", sharp=60)
    for i in range(22):
        a, r = i * 2.39996, 5.2 * math.sqrt((i + 0.5) / 22)
        s = rng.uniform(0.5, 0.8)
        m.add(lathe([(0, 0.2), (s, 0.38), (s * 0.8, 0.62), (0, 0.72)], (r * math.cos(a), r * math.sin(a) * 0.92, 0.12 - 0.012 * r * r / 5), 5, (0, 0, i * 40)), "#ffffff", low="#d4d4d4", patchy=0)
    m.shaded = 0.4
    m.tris = 340


def Reeds(m):
    rng = np.random.default_rng(2)
    for i in range(6):
        a, r = i * 2.4, 0.3 + 0.28 * i
        x, y, h = r * math.cos(a), r * math.sin(a), rng.uniform(3.6, 6.0)
        lx = rng.uniform(-0.4, 0.4)
        m.add(tube([(x, y, -0.2), (x + lx * 0.5, y, h * 0.6), (x + lx, y, h)], 0.07, 3, False), "#7a9a48", low="#48693a")
        m.add(lathe([(0, h * 0.66), (0.2, h * 0.7), (0.2, h * 0.9), (0, h * 0.94)], (x + lx * 0.8, y, 0), 5), "#6b4329", top="#8a5a36", patchy=0)
    for i in range(5):
        a = i * 1.3 + 0.5
        m.add(leaf(arc((0.5 * math.cos(a), 0.5 * math.sin(a), -0.1), a, 1.6, 3.6, 0.4, 4), [0.2, 0.2, 0.14, 0.02], 0.4, 0.03), "#6c9c44", top="#b4d062", low="#3f6b36", sharp=40)
    m.shaded = 0.25
    m.tris = 260


def Lily(m):
    for i, (x, y, r) in enumerate(((0, 0, 1.7), (2.3, 1.1, 1.15), (-0.9, 2.2, 0.95))):
        pad = lathe([(0, 0.02), (r, 0.02), (r * 1.02, 0.12), (r * 0.6, 0.16), (0, 0.1)], sides=11)
        a = np.arctan2(pad.V[:, 1], pad.V[:, 0])
        notch = np.clip(1 - np.abs(a - 0.6) / 0.42, 0, 1) * (np.hypot(pad.V[:, 0], pad.V[:, 1]) > 0.1)
        pad.V[:, :2] *= (1 - 0.8 * notch)[:, None]
        m.add(pad.moved((x, y, 0), (0, 0, i * 130)), "#4d9448", top="#8cc35a", low="#2c6a40", sharp=50)
    for k in range(2):
        for i in range(6):
            a = i * math.pi / 3 + k * 0.5
            P = arc((0.2, -0.1, 0.16), a, 0.95 - k * 0.4, 0.5 + k * 0.5, 0.1, 3)
            m.add(leaf(P, [0.2, 0.3, 0.02], 0.5, 0.04), "#f7a8c6" if k == 0 else "#fff0f4", low="#e2729c", patchy=0, sharp=40)
    fruit(m, (0.2, -0.1, 0.42), 0.2, "#f6c22e")
    m.shaded = 0.3
    m.tris = 300


def toadstool(m, at, tall, wide, turn=(0, 0, 0), cap="#d8412f", dots=4, sides=9, seed=0):
    stem = lathe([(0, -0.1), (wide * 0.26, -0.1), (wide * 0.2, tall * 0.3), (wide * 0.15, tall * 0.72), (0, tall * 0.74)], sides=6)
    m.add(bent(stem, tall * 0.1, tall).moved(at, turn), "#f1e6cf", low="#bfae8e", sharp=70)
    top = (tall * 0.1 * 0.5, 0, tall * 0.66)
    hat = lathe([(0, 0.1 * tall), (wide * 0.3, 0.02), (wide * 0.5, -0.05 * tall), (wide * 0.52, 0.04 * tall), (wide * 0.4, 0.2 * tall), (wide * 0.2, 0.32 * tall), (0, 0.36 * tall)], top, sides)
    hat = rough_(hat, wide * 0.6, wide * 0.05, seed)
    N = hat.normals()[:, 2]
    hat = paint(hat, cap, top="#f08a4c", low="#8e2424", sharp=70, patchy=0.06)
    hat.C = mix(hat.C, linear("#e9d6b4"), (N < -0.3) * 1.0)
    m.add(hat.moved(at, turn))
    for i in range(dots):
        a, r = i * 2.4 + seed, wide * (0.14 + 0.07 * (i % 3))
        z = tall * (0.66 + 0.355 - 0.32 * (r / (wide * 0.5)) ** 2 * 0.9)
        dot = lathe([(0, -0.02), (wide * 0.075, 0), (0, wide * 0.05)], sides=5).moved((top[0] + r * math.cos(a), r * math.sin(a), z), (-math.sin(a) * 30, math.cos(a) * 30, 0))
        m.add(dot.moved(at, turn), "#fff6e2", patchy=0)


def Mushrooms(m):
    toadstool(m, (0, 0, 0), 2.2, 2.3, (0, 0, 20), dots=4, sides=8, seed=1)
    toadstool(m, (1.5, 0.6, 0), 1.3, 1.5, (0, 8, 130), dots=3, sides=7, seed=2)
    toadstool(m, (-1.0, 1.1, 0), 0.9, 1.1, (6, 0, 250), dots=2, sides=6, seed=3)
    m.tris = 320


def BigMushroom(m):
    toadstool(m, (0, 0, 0), 12, 13, (0, 0, 0), dots=9, sides=14, seed=5)
    toadstool(m, (4.2, 1.4, 0), 3.6, 4.2, (0, 6, 100), dots=3, sides=8, seed=6)
    m.tris = 390


def Log(m):
    """Lies along X, 9 long"""
    body = tube(curve([(-4.5, 0, 1.2), (-1.5, 0.1, 1.25), (1.5, -0.05, 1.15), (4.5, 0.1, 1.25)], 5), [1.3, 1.2, 1.22, 1.15, 1.2], 8, False)
    m.add(rough_(body, 1.2, 0.1, 3), BARK, low=DARK, top="#94694a", moss=MOSS, mossy=0.86, sharp=50)
    for x, turn, r in ((-4.5, -90, 1.3), (4.5, 90, 1.2)):
        end = lathe([(r, 0), (r * 0.92, 0.12), (r * 0.5, 0.16), (0, 0.14)], sides=8)
        cut = paint(end, "#d9b98a", patchy=0.05, sharp=30)
        ring = np.hypot(end.V[:, 0], end.V[:, 1]) / r
        cut.C = mix(cut.C, linear("#a57d55"), (ring > 0.4) * (ring < 0.6) * 0.8 + (ring > 0.97) * 1.0)
        m.add(cut.moved((x, 0.0 if x < 0 else 0.1, 1.2 if x < 0 else 1.25), (0, turn, 0)))
    limb(m, [(1.2, 0.3, 1.9), (1.7, 0.9, 3.0), (1.6, 1.0, 3.6)], 0.4, 0.26, count=3)
    m.add(leaf(arc((-1.6, 0.0, 2.3), 2.0, 1.0, 1.3, 0.3, 3), [0.1, 0.32, 0.03], 0.4, 0.04), "#6fa33c", top="#c1d95c", sharp=40)
    m.tris = 300


def Stump(m):
    body = lathe([(0, -0.3), (2.3, -0.3), (1.75, 0.7), (1.5, 2.2), (1.55, 2.9), (1.4, 3.0)], sides=9)
    m.add(rough_(body, 1.4, 0.14, 2), BARK, low=DARK, moss=MOSS, mossy=0.9, sharp=50)
    top = lathe([(1.42, 2.98), (1.3, 3.08), (0.7, 3.12), (0, 3.06)], sides=9)
    cut = paint(top, "#dcbc8c", patchy=0.05, sharp=30)
    ring = np.hypot(top.V[:, 0], top.V[:, 1]) / 1.4
    cut.C = mix(cut.C, linear("#a57d55"), (ring > 0.4) * (ring < 0.6) * 0.8 + (ring > 0.95) * 1.0)
    m.add(cut)
    for i in range(5):
        a = i * 2 * math.pi / 5 + 0.3
        out = np.array((math.cos(a), math.sin(a), 0))
        m.add(tube([out * 1.2 + (0, 0, 1.4), out * 2.3 + (0, 0, 0.5), out * (3.3 + 0.5 * (i % 2)) + (0, 0, -0.15)], [0.6, 0.45, 0.1], 5), BARK, low=DARK)
    toadstool(m, (1.7, -0.9, 0.9), 0.9, 1.0, (0, 30, -30), "#e0a040", dots=0, sides=6)
    m.tris = 300


def Vine(m):
    """Climbs 10 up a wall that stands behind it (at -Y); turn it over to hang"""
    for k, (x0, sway, tall) in enumerate(((0, 0.9, 10), (0.9, -0.7, 7.2))):
        pts = [(x0 + sway * math.sin(i * 1.3 + k), 0.18 + 0.1 * math.cos(i * 2.1), tall * i / 7 - 0.2) for i in range(8)]
        m.add(tube(pts, np.linspace(0.2, 0.07, 8), 4, False), "#5b6f35", low="#4a4a2c")
        for i in range(1, 8):
            p = np.array(pts[i])
            a = math.pi / 2 + (0.9 if i % 2 else -0.9) + 0.3 * math.sin(i)
            P = arc(p, a, 1.15, 0.2, 0.7, 3)
            m.add(leaf(P, [0.12, 0.5, 0.03], 0.35, 0.04), "#4f8f3c", top="#a9d05a", low="#2c6236", sharp=40)
    m.shaded = 0.3
    m.tris = 330


# ---- stone


def Rock(m):
    stone(m, chisel((0, 0, 0.75), (3.3, 2.7, 2.3), 8, 9, 2), 130, 0.8)
    m.tris = 130


def _hull(P):
    """The convex skin round the points"""
    h = ConvexHull(P)
    used = np.unique(h.simplices)
    at = np.full(len(P), -1)
    at[used] = np.arange(len(used))
    V, T = P[used], at[h.simplices]
    n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    T[(n * h.equations[:, :3]).sum(1) < 0] = T[(n * h.equations[:, :3]).sum(1) < 0][:, ::-1]
    return Mesh(V, T)


def fitted(mesh, size, seed, tris, gap=0.055, bulge=0.07, crack="#857a66", **look):
    """Lays big hewn boulders over a fine skin, close but not touching, so that dark or mossy joints are seen from afar, as on the
    golem. Every boulder is a body of its own with few triangles. Returns the painted mesh and the skin that was given"""
    rng = np.random.default_rng(seed)
    low, high = mesh.V.min(0) - size * 0.5, mesh.V.max(0) + size * 0.5
    seeds = low + rng.random((max(4, int(np.prod((high - low) / size) * 1.3)), 3)) * (high - low)
    for _ in range(2):  # evens out the sizes of the stones
        own = cKDTree(seeds).query(mesh.V)[1]
        seeds = np.array([mesh.V[own == k].mean(0) for k in range(len(seeds)) if (own == k).sum() > 8])
    own = cKDTree(seeds).query(mesh.V + 0.04 * size * np.stack([_noise(mesh.V, size * 0.4, seed + k) for k in range(3)], -1))[1]
    N, stones_, weights = mesh.normals(), [], []
    for k in range(len(seeds)):
        P, n = mesh.V[own == k], N[own == k]
        if len(P) < 12:
            continue
        c, out = P.mean(0), n.mean(0)
        out /= max(np.linalg.norm(out), 1e-6)
        P = c + (P - c) * (1 - gap) + out * size * bulge * rng.uniform(-0.2, 1)
        inner = P[::3] - n[::3] * size * 0.2
        inner = c + (inner - c) * 0.94
        try:
            h = _hull(np.r_[P, inner])
        except Exception:
            continue
        stones_.append((h, out))
        weights.append(math.sqrt(len(P)))
    share = np.array(weights) / sum(weights)
    done = []
    for (h, out), part in zip(stones_, share):
        h = lighter(h, max(16, int(tris * 1.02 * part)))
        a, b, c = (h.V[h.T[:, i]] for i in range(3))
        n = np.cross(b - a, c - a)
        n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
        h.T = h.T[n @ out > -0.45]  # nobody sees its back
        used, back = np.unique(h.T, return_inverse=True)
        done.append(Mesh(h.V[used], back.reshape(-1, 3)))
    how = dict(top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, mossy=0.7, sharp=40, seed=seed)
    how.update(look)
    colour = how.pop("colour", ROCK)
    body = paint(merged(*done), colour, **how)
    core = mesh.copy()
    core.V = core.V - N * size * 0.05
    core = lighter(core, max(60, int(tris * 0.22)))
    core = paint(core, crack, moss=how["moss"], mossy=0.45, sharp=80)
    return merged(body, core), mesh


def crag(m, parts, size, voxel, seed, tris, mossy=0.72):
    """Rocks grown together and broken into fitted boulders, like the golem's"""
    done, _ = fitted(fine(fused(parts, voxel * 1.5, 3), voxel), size, seed, tris, mossy=mossy)
    m.add(done)


def BigRock(m):
    crag(m, [rock((0, 0, 2.7), (9, 7.4, 7.6), 3), rock((4.2, 1.4, 1.2), (5.2, 4.6, 4), 5), rock((-3.6, -1.8, 0.9), (4.4, 4, 3.2), 6)], 4.4, 0.2, 3, 520)
    m.tris = 520
    m.reach = 2.5


def Boulder(m):
    """A crag 22 wide and 16 high"""
    parts = [rock((0, 0, 6.6), (15, 12.5, 18.5), 11, cuts=20), rock((7.2, 1.6, 3.4), (10, 9, 10), 12), rock((-6.6, -2.2, 2.6), (9, 8, 8), 13), rock((1.4, 6.2, 1.4), (6, 5, 4.4), 14), rock((-2.2, -6.6, 1.0), (4.6, 4, 3.2), 15)]
    crag(m, parts, 7.5, 0.36, 11, 900)
    m.add(puff((6.8, 1.4, 8.4), (2.6, 2.3, 1.0), 91, tris=60))
    m.tris = 960
    m.reach = 4


def Pebbles(m):
    for i, (x, y, s) in enumerate(((0, 0, 1.5), (1.6, 0.6, 1.0), (-1.2, 1.3, 0.8), (0.5, -1.5, 0.9), (-1.7, -0.6, 0.6), (2.3, -0.9, 0.5))):
        stone(m, chisel((x, y, s * 0.26), (s, s * 0.82, s * 0.62), 20 + i, 7, 1), 26, 0.9)
    m.shaded = 0.4
    m.tris = 160


def Crystal(m):
    stone(m, chisel((0, 0, 0.5), (5.2, 4.4, 1.9), 31, 8, 2), 70, 0.9, "#8c8078")
    for i, (x, y, h, r, tx, ty) in enumerate(((0, 0, 6.4, 0.95, 4, -5), (1.3, 0.5, 4.2, 0.7, -8, 22), (-1.2, 0.4, 3.6, 0.65, 6, -24), (0.2, -1.1, 3.0, 0.55, 26, 4), (-0.5, 1.2, 2.5, 0.5, -28, -8), (1.9, -0.8, 1.9, 0.4, 20, 34))):
        shard = lathe([(0, 0), (r, 0.1), (r * 0.95, h * 0.72), (0, h)], sides=6).moved((x, y, 0.4), (tx, ty, i * 25))
        if i == 0:
            m.glow(shard, "#9ff2ff")
        else:
            m.add(shard, "#58c8e6", top="#d9fbff", low="#2c6fb0", sharp=20, patchy=0.04)
    m.shaded = 0.3
    m.tris = 260


# ---- water


def Coral(m):
    rng = np.random.default_rng(7)
    stone(m, chisel((0, 0, 0.5), (4.4, 3.8, 1.7), 41, 8, 2), 60, 2.0, "#9a8c86")

    def grow(p, way, long, r, depth):
        tip = p + way * long
        m.add(tube([p, (p + tip) / 2 + rng.normal(size=3) * long * 0.08, tip], [r, r * 0.85, r * (0.95 if depth == 0 else 0.7)], 5, depth == 0), "#f0705a", top="#ffc09a", low="#b8404e", sharp=70)
        if depth == 0:
            m.add(lathe([(r * 0.95, 0), (r * 1.25, r * 0.5), (r * 0.9, r * 1.2), (0, r * 1.3)], tip - (0, 0, r * 0.2), 5), "#ffd2b0", patchy=0)
            return
        for k in range(2):
            turn = rng.normal(size=3) * 0.55
            turn[2] = abs(turn[2]) * 0.4
            w = way + turn * (1 if k else -1)
            grow(tip, w / np.linalg.norm(w), long * 0.74, r * 0.72, depth - 1)

    grow(np.array((0.0, 0, 0.6)), np.array((0.1, 0, 1.0)), 2.6, 0.62, 3)
    grow(np.array((1.2, 0.6, 0.5)), np.array((0.5, 0.3, 0.8)), 1.5, 0.4, 1)
    fan = lathe([(0, 0), (0.9, 0.5), (1.5, 1.6), (1.3, 2.4), (0, 2.0)], sides=8)
    fan.V[:, 1] *= 0.16
    m.add(rough_(fan, 0.6, 0.08, 1).moved((-1.6, -0.6, 0.6), (0, -12, 40)), "#b46bd6", top="#e9b6ff", low="#6a3c9a", sharp=60)
    m.shaded = 0.4
    m.tris = 430


def Seaweed(m):
    rng = np.random.default_rng(3)
    for i in range(6):
        a, r = i * 2.4, 0.2 + 0.22 * i
        h, ph = rng.uniform(4.0, 7.5), rng.uniform(0, 6)
        way = np.array((math.cos(a + 1.5), math.sin(a + 1.5), 0))
        P = [np.array((r * math.cos(a), r * math.sin(a), -0.2)) + (0, 0, h * t) + way * 0.55 * math.sin(ph + t * 5.5) * t**0.5 for t in np.linspace(0, 1, 6)]
        m.add(leaf(P, [0.2, 0.42, 0.46, 0.4, 0.3, 0.03], 0.25, 0.04, up=np.cross(way, (0, 0, 1)) + (0, 0, 0.01)), "#3f8f62", top="#9bd47a", low="#1f5a4c", sharp=40)
    m.shaded = 0.25
    m.tris = 300
