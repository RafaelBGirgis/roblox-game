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
    wood = "#75583c"
    trunk(m, [(0, 0, -0.5), (-0.5, 0.1, 3), (-0.2, 0, 6)], 1.7, tris=60, count=5, colour=wood)
    limb(m, [(-0.2, 0, 5), (2.6, 0.4, 7.6), (6.0, 0.6, 9.6), (7.6, 0.4, 11.4)], 1.0, 0.35, wood, count=5)
    limb(m, [(-0.3, 0, 5.2), (-3.0, -0.4, 8.4), (-5.2, -0.8, 12.4)], 0.95, 0.35, wood, count=5)
    limb(m, [(-0.2, 0.2, 5.6), (0.2, 2.4, 9), (0.8, 3.6, 12.6)], 0.7, 0.3, wood)
    foliage(m, [((8.0, 0.4, 13.0), (5.6, 5.0, 3.2), 46), ((-5.4, -1.0, 15.2), (5.2, 4.8, 3.7), 48), ((1.2, 3.8, 15.4), (4.8, 4.4, 3.2), 36), ((1.4, -3.8, 12.8), (4.4, 3.8, 2.7), 30)], OAK, 5)
    m.tris = 860


def Birch(m):
    c = ("#86b840", "#e0e56a", "#55873a")
    m.add(tube(curve([(0, 0, -0.5), (0.6, 0.2, 5), (0.0, 0, 11), (0.7, 0.1, 17)], 8), np.linspace(0.8, 0.3, 8), 7), "#efe8d8", low="#a5957f", tris=80)
    for i, z in enumerate((2.0, 4.4, 6.9, 9.4, 11.6)):
        m.add(lathe([(0, -0.16), (0.36, 0), (0, 0.16)], (0.5 * math.cos(i * 2) + 0.3, 0.55 * math.sin(i * 2 + 1), z), 4, (90, 0, i * 115)), "#4d4038", patchy=0)
    limb(m, [(0.2, 0, 10), (1.6, 0.6, 12), (2.2, 0.9, 13.6)], 0.3, 0.16, "#e2dac8")
    foliage(m, [((0.7, 0, 19.0), (3.0, 2.9, 4.8), 40), ((2.5, 0.9, 14.2), (2.7, 2.4, 2.7), 24), ((-2.0, -0.8, 13.4), (2.8, 2.5, 2.9), 26)], ("#7fa444", "#c3cf68", "#4c7438"), 31)
    m.tris = 640


def Pine(m):
    """A fir: five tiers of boughs that hang, each a ring of drooping sprays with the dark stem behind them"""
    rng = np.random.default_rng(17)
    dark, green, light = linear("#1f3a30"), linear("#365c42"), linear("#6f8f5c")
    trunk(m, [(0, 0, -0.5), (0.15, 0, 5), (0, 0, 12)], 1.0, tris=50, roots=3, colour="#6b4f3a")
    V, T, C = [], [], []
    tiers = 7
    for i in range(tiers):
        share = i / (tiers - 1)
        z, r = 5.2 + 16.6 * share, 5.6 * (1 - share) ** 0.85 + 0.8
        core = lathe([(0, 0.2), (r * 0.62, -0.5), (r * 0.3, 1.6), (0, 3.6)], (0, 0, z), 7, (0, 0, i * 25))
        m.add(core, "#22402f", low="#182e26", top="#2f5240", sharp=70)
        count = max(5, int(12 - 7 * share))
        for k in range(count):
            a = (k + 0.5 * (i % 2)) * 2 * math.pi / count + rng.uniform(-0.12, 0.12)
            out = np.array((math.cos(a), math.sin(a), 0))
            side = np.array((-out[1], out[0], 0))
            long, wide = r * rng.uniform(0.9, 1.1), r * 0.36 * (12 / count) ** 0.4
            root = np.array((0, 0, z + r * 0.42 + 0.5))
            tip = out * long + (0, 0, z - r * 0.26 - rng.uniform(0, 0.4))
            mid = out * long * 0.55 + (0, 0, z + r * 0.16)
            n = len(V)
            V += [root, mid + side * wide - (0, 0, r * 0.12), tip, mid - side * wide - (0, 0, r * 0.12), mid + (0, 0, r * 0.1)]
            T += [(n, n + 4, n + 1), (n + 1, n + 4, n + 2), (n + 2, n + 4, n + 3), (n + 3, n + 4, n)]
            C += [dark, green, light, green, green * 1.1]
    V, T = np.array(V), np.array(T)
    face = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    T[face[:, 2] < 0] = T[face[:, 2] < 0][:, ::-1]
    m.add(Mesh(V, T, np.clip(np.array(C), 0, 1), np.full(len(V), 60.0)))
    m.add(lathe([(0, 0), (0.45, 0), (0, 2.6)], (0, 0, 23.2), 5), "#365c42", top="#6f8f5c")
    m.tris = 520


def Apple(m):
    trunk(m, [(0, 0, -0.5), (0.4, 0.1, 3), (-0.2, 0, 6), (0.2, 0, 8)], 1.25)
    limb(m, [(0.1, 0, 4.5), (2.4, 0.4, 6.4), (3.8, 0.6, 7.8)], 0.55, 0.3)
    limb(m, [(0, 0, 5), (-2.2, -0.4, 6.6), (-3.6, -0.6, 8)], 0.5, 0.28)
    foliage(m, [((0.2, 0, 11.6), (5.4, 5.2, 3.7), 44), ((4.4, 0.6, 9.0), (3.3, 3.1, 2.5), 24), ((-4.2, -0.7, 9.3), (3.4, 3.2, 2.6), 26)], ("#638f3c", "#a9c25a", "#355f33"), 51)
    for i, (x, y, z) in enumerate(((5.6, 2.6, 8.1), (2.2, 5.0, 10.2), (-2.6, 4.9, 10.0), (-6.3, 1.6, 8.6), (-4.4, -3.4, 8.3), (0.6, -5.5, 10.6), (4.6, -2.9, 7.7), (3.4, 3.2, 13.6), (-2.9, -2.8, 14.0), (0.8, 4.2, 8.0))):
        fruit(m, (x, y, z), 0.55, "#c23a2c")
    m.tris = 800


def Giant(m):
    """A great tree of the Elderwood, 110 tall: a bare trunk like a pillar, its crown in flat layers high up"""
    bark, dusk = "#6d4a36", "#3f2a22"
    green = ("#4c7138", "#93a552", "#2b4a30")
    trunk(m, [(0, 0, -2), (3, 1, 18), (-2, 0, 38), (1, -1, 58), (0, 0, 80), (1, 0, 98)], 8.5, tris=170, colour=bark, roots=6, spread=1.25, low=dusk, sides=9, count=8)
    for pts, r in (([(0, 0, 44), (16, 3, 54), (27, 5, 62)], 3.0), ([(-1, 0, 52), (-17, -4, 60), (-26, -6, 70)], 2.8), ([(0, 0, 60), (3, 15, 68), (5, 22, 76)], 2.3), ([(0, 0, 56), (-2, -15, 64), (-3, -22, 72)], 2.3)):
        m.add(tube(curve(pts, 4), np.linspace(r, r * 0.4, 4), 6), bark, low=dusk)
    foliage(m, [((1, 0, 100), (22, 20, 9), 40), ((-6, 5, 88), (25, 22, 7), 34), ((27, 5, 66), (18, 16, 6), 26), ((-27, -6, 73), (19, 17, 6.5), 28), ((6, 23, 79), (17, 15, 6), 22), ((-3, -23, 75), (18, 15, 6), 22)], green, 61)
    m.tris = 1100


# ---- green


def Bush(m):
    foliage(m, [((0, 0, 1.5), (2.5, 2.2, 1.9), 26), ((1.9, 0.7, 1.0), (1.6, 1.4, 1.25), 14)], OAK, 71)
    m.tris = 230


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
    m.tris = 270


def Poppy(m):
    for x, y, h, lx, ly in bed(m, 6, 1.4, (1.1, 2.0), 8):
        at = stalk(m, x, y, h, (lx, ly))
        m.add(lathe([(0, h - 0.05), (0.34, h), (0.56, h + 0.34), (0.3, h + 0.2), (0, h + 0.14)], at, 6, (lx * 70, ly * 70, 0)), "#c9472f", low="#97301f", patchy=0)
        m.add(lathe([(0, h + 0.12), (0.14, h + 0.2), (0, h + 0.3)], at, 4), "#2b2222", patchy=0)
    m.tris = 270


def Lavender(m):
    for x, y, h, lx, ly in bed(m, 7, 1.3, (1.6, 2.6), 10):
        at = stalk(m, x, y, h * 0.6, (lx * 0.6, ly * 0.6), "#7d9a62")
        m.add(lathe([(0, h * 0.5), (0.2, h * 0.6), (0.26, h * 0.78), (0.1, h * 0.95), (0, h)], (x + lx * 0.6, y + ly * 0.6, 0), 5, (-ly * 25, lx * 25, 0)), "#8578b0", top="#b0a4d2", low="#5a5083", patchy=0)
    m.tris = 250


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
    m.tris = 240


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
    crag(m, parts, 7.5, 0.36, 11, 770)
    m.add(puff((6.8, 1.4, 8.4), (2.6, 2.3, 1.0), 91, tris=60))
    m.tris = 960
    m.reach = 4


def Pebbles(m):
    for i, (x, y, s) in enumerate(((0, 0, 1.5), (1.6, 0.6, 1.0), (-1.2, 1.3, 0.8), (0.5, -1.5, 0.9), (-1.7, -0.6, 0.6), (2.3, -0.9, 0.5))):
        stone(m, chisel((x, y, s * 0.26), (s, s * 0.82, s * 0.62), 20 + i, 7, 1), 26, 0.9)
    m.shaded = 0.4
    m.tris = 160


def Crystal(m):
    """Ore as it breaks out of the ground: dark rock, and in it blunt pieces of dull bronze and rust. 6 long, 3 high"""
    m.add(lighter(chisel((0, 0, 0.6), (5.4, 4.4, 2.6), 31, 8, 2), 70), "#5b554c", top="#7a7265", low="#3f3a34", sharp=24, patchy=0.15)
    look = (("#8a5a3a", "#b98a58", "#4f3022"), ("#6f5a3c", "#a48a56", "#3d3020"))
    for i, (x, y, h, r, tx, ty) in enumerate(((0.1, 0.3, 2.9, 0.75, 8, -10), (1.4, 0.7, 2.2, 0.6, -12, 26), (-1.3, 0.5, 2.1, 0.6, 10, -28), (0.4, -1.1, 1.9, 0.5, 30, 6), (-0.7, 1.3, 1.6, 0.45, -30, -10))):
        colour, top, low = look[i % 2]
        shard = lathe([(0, 0), (r, 0.1), (r * 0.9, h * 0.78), (0, h)], sides=5).moved((x, y, 0.8), (tx, ty, i * 25))
        m.add(shard, colour, top=top, low=low, sharp=20, patchy=0.15)
    m.shaded = 0.4
    m.tris = 150


# ---- the gathering places


def ClayBank(m):
    """A bank of wet clay cut with the spade in three steps; 15 long along X, 8 high, its cut face to the front"""
    rng = np.random.default_rng(12)
    wet, dry = ("#6b4b34", "#83603f", "#4a3325"), ("#8f6c46", "#a98458", "#664a33")
    for step, (y, deep, tall) in enumerate(((2.6, 4.6, 2.4), (0, 4.4, 5.0), (-2.8, 4.6, 7.4))):
        x = -7.5
        while x < 7.4:
            wide = min(rng.uniform(2.8, 4.6), 7.5 - x)
            wide = 7.5 - x if 7.5 - x - wide < 1.6 else wide
            up = tall * (1 - 0.018 * (x + wide / 2) ** 2 / 2) + rng.uniform(-0.3, 0.3)
            colour, top, low = wet if step == 0 or rng.random() < 0.4 else dry
            cut = box((x + wide / 2, y + rng.uniform(-0.35, 0.35), up / 2 - 0.6), (wide + 0.5, deep, up + 1.2), 0, (rng.uniform(6, 11), 0, rng.uniform(-3, 3)))
            cut.V += rng.uniform(-0.38, 0.38, cut.V.shape)
            m.add(cut, colour, top=top, low=low, patchy=0.3, seed=step * 9 + int(x + 8), sharp=30)
            x += wide
    m.shaded = 0.45
    m.tris = 200


def HandCart(m):
    """A two-wheeled hand cart, its shafts to the front, resting on them; 9 long"""
    wood, pale, low = "#76593d", "#957553", "#4d3a29"
    bed = [box((0, -0.8, 1.9), (3.0, 4.6, 0.25), 0)]
    bed += [box((s * 1.5, -0.8, 2.6), (0.22, 4.6, 1.2), 0, (0, s * 9, 0)) for s in (-1, 1)] + [box((0, -3.0, 2.6), (3.0, 0.22, 1.2), 0)]
    for i, part in enumerate(bed):
        m.add(part.moved((0, 0, 0), (-9, 0, 0)), wood, top=pale, low=low, patchy=0.25, seed=i, sharp=30)
    for s in (-1, 1):
        m.add(tube([(s * 1.3, 0.8, 1.75), (s * 1.1, 5.6, 0.2)], 0.16, 4, False), pale, low=low)
        m.add(drum((s * 1.95, -1.0, 1.55), 1.55, 0.26, sides=9, turn=(0, 90, 0)), low, top=wood, patchy=0.1, sharp=30)
        m.add(drum((s * 2.1, -1.0, 1.55), 0.42, 0.4, sides=5, turn=(0, 90, 0)), pale, patchy=0, sharp=30)
    m.shaded = 0.4
    m.tris = 170


def Weir(m):
    """A panel of a fish weir: rods woven round stakes. 12 long along X, 3 over the water line at 0, 2 below it, the stakes 9"""
    rng = np.random.default_rng(5)
    stakes = np.linspace(-6, 6, 5)
    for i, x in enumerate(stakes):
        m.add(tube([(x, 0, -9), (x + rng.uniform(-0.25, 0.25), 0, rng.uniform(3.2, 4.4))], [0.3, 0.2], 4), "#6d5c47", top="#93836a", low="#454534")
    for k in range(6):
        z = -1.9 + k * 0.88
        side = 1 if k % 2 else -1
        pts = [(x, side * (-1) ** i * 0.24, z + rng.uniform(-0.08, 0.08)) for i, x in enumerate(stakes)]
        m.add(tube(pts, 0.52, 3, False), ("#8b7452", "#77644a", "#99845f")[k % 3], low="#50503a", patchy=0.15)
    m.shaded = 0.35
    m.tris = 220


# ---- water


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
