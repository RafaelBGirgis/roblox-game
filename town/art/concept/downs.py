"""Concept picture of the Windy Downs: the Breathing One lies on his side along the ridge, and the wheat bends to his breath.

    cd town && /tmp/bv/bin/python art/concept/downs.py [out.jpg] [--size 640x360] [--samples 8] [--part 0,0,1,1] [--sheet]

Models look along +Y with their foot at 0, 0, 0, as in art/world; the Sleeper looks to -Y (the south). Needs lune once, for the ground."""
import json, math, os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
TOWN = os.path.dirname(os.path.dirname(HERE))
sys.path[:0] = [f"{TOWN}/art/kit", f"{TOWN}/art/world"]
import bpy
import picture as P
from model import *
from model import _noise
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from nature import leaves, trunk
from rest import fitted
from scipy.ndimage import gaussian_filter, map_coordinates
from skimage.measure import marching_cubes

RUNE = "#7fe6f2"
STONE, STONE_TOP, STONE_LOW = "#c2b294", "#ddcfae", "#94836a"
TURF, TURF_TOP, TURF_LOW = "#9fae4c", "#c9c465", "#7d8f3e"
WHEAT, WHEAT_TOP, WHEAT_LOW = "#d9a441", "#f4d488", "#a07a34"
THATCH, THATCH_TOP, THATCH_LOW = "#c49a55", "#e2c283", "#86683a"
TIMBER, TIMBER_TOP, TIMBER_LOW = "#7d5a3c", "#a67e55", "#4c3524"
LIT = "#ffc46a"
POPLAR = ("#7d9a40", "#c6c45e", "#48662f")


# ---- soft bodies: distances that melt into each other


def ellipsoid(X, at, r):
    q = (X - at) / r
    k = np.linalg.norm(q, axis=-1)
    return k * (k - 1) / np.maximum(np.linalg.norm(q / r, axis=-1), 1e-6)


def limb(X, a, b, r0, r1):
    a, b = np.array(a, float), np.array(b, float)
    t = np.clip((X - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
    return np.linalg.norm(X - a - t[..., None] * (b - a), axis=-1) - (r0 + (r1 - r0) * t)


def melt(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k / 4


def dig(a, b, k):
    return -melt(-a, b, k)


def skin_of(field, low, high, step):
    axes = [np.arange(l, h + step, step) for l, h in zip(low, high)]
    X = np.stack(np.meshgrid(*axes, indexing="ij"), -1).astype(np.float32)
    V, T, _, _ = marching_cubes(field(X), 0, spacing=(step,) * 3)
    m = Mesh(V + np.array(low), T[:, ::-1])
    a, b, c = (m.V[m.T[:, i]] for i in range(3))
    if np.einsum("ij,ij->", a, np.cross(b, c)) < 0:
        m.T = m.T[:, ::-1]
    return m


# ---- the Breathing One. 0,0,0 is the ridge under his waist, his head to +X, his face to -Y

HEAD = np.array((108.0, -20.0, 50.0))
_c, _y = math.radians(46), math.radians(16)
UP = np.array((math.sin(_c), 0, math.cos(_c)))  # to his crown
OUT = np.array((-math.sin(_y), -math.cos(_y), 0.1))
OUT = OUT - UP * (OUT @ UP)
OUT /= np.linalg.norm(OUT)
SIDE = np.cross(OUT, UP)  # to the viewer's right, more or less
SIDE *= np.sign(SIDE[0])


def face(X):
    q = X - HEAD
    F = np.stack([q @ SIDE, q @ UP, q @ OUT], -1)
    M = F.copy()
    M[..., 0] = np.abs(M[..., 0])
    d = ellipsoid(F, (0, 5, -3), (27, 34, 28))
    d = melt(d, ellipsoid(F, (0, -18, 3), (20, 18, 20)), 10)
    d = melt(d, limb(M, (2, 12.0, 22.5), (20, 10.5, 15.5), 4.6, 3.8), 5)  # brow
    d = dig(d, ellipsoid(M, (11.5, 2.2, 28), (10.5, 6.2, 6.8)), 5)
    d = melt(d, ellipsoid(M, (11.8, 1.6, 17.0), (8.6, 5.6, 7.4)), 1.0)  # lids
    d = melt(d, limb(F, (0, 11, 24.5), (0, -7.0, 31.5), 2.8, 4.1), 3)  # nose
    d = melt(d, ellipsoid(M, (3.9, -7.6, 27.6), (3.0, 2.7, 4.0)), 2)
    d = melt(d, ellipsoid(M, (16, -7.5, 14.5), (8, 5.5, 7)), 10)  # cheekbone
    d = dig(d, ellipsoid(M, (15, -18, 21), (5, 8, 5)), 7)
    lips = np.minimum(limb(M, (0, -15.4, 26.2), (9.5, -17.8, 20.5), 2.5, 1.4), limb(M, (0, -22.6, 25.4), (8.5, -20.4, 20.2), 2.9, 1.5))
    d = melt(d, lips, 3)
    d = dig(d, ellipsoid(F, (0, -19.1, 27), (7.0, 2.0, 12)), 0.8)  # the breath comes out here
    d = melt(d, ellipsoid(F, (0, -31, 19), (9.5, 6.5, 8)), 6)  # chin
    return melt(d, ellipsoid(M, (27.5, 1, -3), (3.6, 9, 6)), 3)


WRIST, PALM = np.array((44.0, -78.0, 0.0)), np.array((60.0, -86.0, -5.0))


def trunk_of(X):
    d = ellipsoid(X, (36, 4, 42), (44, 34, 45))
    d = melt(d, ellipsoid(X, (-12, 2, 26), (50, 31, 37)), 14)
    d = melt(d, ellipsoid(X, (-62, 4, 40), (35, 36, 42)), 16)
    d = melt(d, limb(X, (50, 6, 58), (92, -2, 48), 27, 21), 12)
    d = melt(d, limb(X, (-64, -6, 54), (-122, -50, 34), 30, 20), 10)
    d = melt(d, limb(X, (-122, -50, 34), (-186, -8, 12), 20, 13), 6)
    d = melt(d, limb(X, (-66, 0, 16), (-128, -24, 8), 28, 20), 8)
    d = melt(d, limb(X, (-128, -24, 8), (-196, 14, 2), 19, 14), 8)
    d = melt(d, ellipsoid(X, (-197, -18, 14), (12, 22, 14)), 6)
    d = melt(d, limb(X, (70, -14, 6), (132, -34, 8), 19, 17), 8)  # the arm under his head
    d = melt(d, limb(X, (132, -34, 8), (150, -4, 30), 17, 13), 6)
    d = melt(d, ellipsoid(X, (46, -8, 78), (27, 24, 24)), 8)  # shoulder
    arm = melt(limb(X, (44, -14, 78), (4, -50, 46), 19, 15), limb(X, (4, -50, 44), WRIST, 16, 11), 5)
    d = melt(d, arm, 4)
    return d


def hand_of(X):
    """His upper hand, laid flat on the grass, the fingers a little spread, down the bank towards the village"""
    q = (X - WRIST) @ rotation(0, 0, -52)
    X = q @ rotation(0, 17, 0) + WRIST
    d = limb(X, WRIST - (9, -6, -9), WRIST, 11.5, 10.5)
    d = melt(d, ellipsoid(X, PALM + (0, 0, 1), (16, 15, 8)), 7)
    for i, (long, y, way) in enumerate(((19, -98.5, -0.32), (25, -91, -0.12), (24, -82.5, 0.04), (19, -74.5, 0.18))):
        a = np.array((68.0, y, -1.0))
        b, c = a + (long * 0.5, long * 0.5 * way, 1.0), a + (long, long * way, -5.0)
        d = melt(d, np.minimum(limb(X, a - (9, 0, 0), b, 4.6, 4.3), limb(X, b, c, 4.4, 3.4)), 1.0)
    return melt(d, melt(limb(X, (50, -72, 1), (62, -63, -1), 5.4, 4.6), limb(X, (62, -63, -1), (75, -60, -6), 4.6, 3.5), 1), 1.5)


def hewn(m, mesh, size, seed, grow, tris, crack, keep=None):
    """Broad fitted plates like the golem's, turf lying thick over whatever looks up"""
    skin, joint = stones(mesh, size, crack, crack * (0.12 if keep else 0.55), seed)
    N, low = mesh.normals(), _noise(mesh.V, 26, seed) + 0.5 * _noise(mesh.V, 9, seed + 1)
    turf = np.clip((N[:, 2] + 0.42 * low - grow) * 7, 0, 1)
    if keep is not None:
        turf *= keep(mesh.V)
        joint = joint * 0.7
    skin.V += np.where(turf > 0.5, 1.5, 0)[:, None] * N
    out = paint(skin, STONE, top=STONE_TOP, low=STONE_LOW, joint=joint, patchy=0.14, seed=seed, sharp=70)
    damp = np.clip((_noise(mesh.V, 18, seed + 3) - 0.12) * 4, 0, 1) * np.clip(N[:, 2] + 0.7, 0, 1) * 0.55
    out.C += (linear(MOSS_LOW) * 0.9 - out.C) * damp[:, None] * (0 if keep else 1)
    grass = linear(TURF) + (linear(TURF_TOP) - linear(TURF)) * np.clip(0.5 + low * 1.1, 0, 1)[:, None]
    grass = grass + (linear(TURF_LOW) - grass) * np.clip(1.15 - N[:, 2] * 1.3, 0, 1)[:, None]
    out.C += (grass - out.C) * turf[:, None]
    m.parts.append(lighter(out, tris))
    return out


def turf_on(V, N, grow, seed=4):
    return N[:, 2] + 0.40 * _noise(V, 26, seed) + 0.22 * _noise(V, 9, seed + 1) > grow


def head_of(m):
    head = skin_of(face, HEAD - 46, HEAD + 46, 0.62)
    crown_only = lambda V: np.clip(((V - HEAD) @ UP - 14 - 0.35 * np.maximum((V - HEAD) @ OUT, 0)) / 6, 0, 1)
    whole = hewn(m, head, 26, 9, 0.12, 60000, 0.022, crown_only)
    q = np.stack([(whole.V - HEAD) @ a for a in (SIDE, UP, OUT)], -1)
    inside = (ellipsoid(q, (0, -19.1, 27), (7.3, 2.15, 13)) < 0) & (q[:, 2] > 10)
    whole.C[inside] = linear("#2a2018")
    m.parts[-1] = lighter(whole, 3000)
    tree = BVHTree.FromPolygons(whole.V.tolist(), whole.T.tolist())
    for s in (-1, 1):  # the closed lids meet in one dark line
        line = []
        for t in np.linspace(-1, 1, 9):
            start = HEAD + SIDE * s * (11.8 + 8.0 * t) + UP * (1.2 - 3.6 * math.sqrt(1 - (t * 0.95) ** 2)) + OUT * 60
            line.append(np.array(tree.ray_cast(Vector(start), Vector(-OUT))[0]) - OUT * 0.15)
        m.add(tube(line, [0.2, 0.5, 0.7, 0.8, 0.85, 0.8, 0.7, 0.5, 0.2], 4), "#4a3b29", patchy=0, sharp=80)


def Sleeper(m):
    """350 long, 100 to his shoulder"""
    whole = skin_of(trunk_of, (-214, -112, -26), (172, 46, 108), 1.8)
    fitted(m, [whole], 2.6, 25, each=17, core=260, deep=0.075, gap=0.03, bulge=0.035, seed=4, mossy=2, colour=STONE, top=STONE_TOP, low=STONE_LOW, joint="#6f7a3a")
    # turf has grown over whatever looks up; stones that lie wholly under it are left out
    N = whole.normals()
    on = turf_on(whole.V, N, 0.50)
    tree = cKDTree(whole.V)
    m.parts = m.parts[:1] + [p for p in m.parts[1:] if not on[tree.query(p.V)[1]].all() and p.V[:, 2].max() > -20 and p.V[:, 1].min() < 26]
    T = whole.T[on[whole.T].all(1)]
    used, inverse = np.unique(T, return_inverse=True)
    rim = np.zeros(len(whole.V), bool)
    rim[whole.T[~on[whole.T].all(1)]] = True
    V = whole.V + N * np.where(rim, -1.2, 1.9)[:, None]
    low = _noise(V, 30, 6) + 0.5 * _noise(V, 10, 7)
    C = linear(TURF) + (linear(TURF_TOP) - linear(TURF)) * np.clip(0.5 + low, 0, 1)[:, None]
    C += (linear(TURF_LOW) - C) * np.clip(1.2 - N[:, 2] * 1.35, 0, 1)[:, None]
    m.parts.append(lighter(Mesh(V[used], inverse.reshape(-1, 3), C[used], np.full(len(used), 80.0)), 1500))
    hewn(m, skin_of(hand_of, (14, -140, -40), (104, -46, 30), 0.8), 10, 2, 0.93, 1300, 0.13)
    head_of(m)
    # what is carved into him
    tree = BVHTree.FromPolygons(np.concatenate([p.V for p in m.parts]).tolist(), np.concatenate([p.T + sum(len(o.V) for o in m.parts[:i]) for i, p in enumerate(m.parts)]).tolist())

    def carve(start, way, across, up, strokes, size, r):
        for stroke in strokes:
            points = []
            for a_, b_ in curve(stroke, max(4, 4 * (len(stroke) - 1))):
                hit = tree.ray_cast(Vector(start + across * a_ * size + up * b_ * size), Vector(way))[0]
                if hit:
                    points.append(np.array(hit) - way * r * 0.1)
            if len(points) > 1:
                m.glow(tube(points, r, 5), RUNE)

    # signs of their own, no letters of any people: the curl of a breath, and lines of wind
    curl = [(0.16 * t * math.cos(t), 0.16 * t * math.sin(t)) for t in np.linspace(1.0, 10.2, 15)]
    lines = [[(-1.0, y), (-0.35, y + 0.16), (0.35, y - 0.16), (1.0, y)] for y in (0.55, 0)] + [[(-0.45, -0.55), (0.45, -0.55)]]
    moon = [[(0.8 * math.cos(t), 0.8 * math.sin(t)) for t in np.linspace(0.9, 5.4, 7)]]
    carve(HEAD + OUT * 60 + UP * 18.5 - SIDE * 1, -OUT, SIDE, UP, lines, 3.6, 0.36)
    look, x, z = np.array((0, 1.0, 0)), np.array((1.0, 0, 0)), np.array((0, 0, 1.0))
    carve(np.array((48, -140, 77.0)), look, x, z, [curl], 4.6, 0.6)
    along, over = np.array((0.75, 0, -0.66)), np.array((0.66, 0, 0.75))
    for at, form in (((17, -140, 34.0), moon), ((27, -140, 25), lines[1:])):
        carve(np.array(at), look, along, over, form, 3.6, 0.42)
    m.tris, m.shaded, m.reach = 7600, 0.5, 30


def boulder(m, seed):
    """10 wide, broken off him long ago"""
    m.add(rock((0, 0, 2), (10, 8, 8), seed + 30, cuts=14), STONE, top=STONE_TOP, low=STONE_LOW, moss=TURF, mossy=0.7, sharp=45, tris=110, seed=seed)
    m.tris = 110


# ---- the village


def wall_of(m, mesh, size, tris, seed=0, voxel=None, mossy=0.75):
    skin, joint = stones(fused([mesh], voxel or size * 0.16, 1), size, 0.14, 0.09, seed)
    m.add(skin, "#b7a98f", top="#d6cab0", low="#857860", joint=joint, moss=MOSS_LOW, mossy=mossy, sharp=45, tris=tris, seed=seed)


def wood(m, a, b, r, sides=4):
    m.add(tube([a, b], r, sides), TIMBER, top=TIMBER_TOP, low=TIMBER_LOW, sharp=35)


def hip_roof(long, wide, foot, ridge, inset):
    """A hipped prism: long along X"""
    l, w = long / 2, wide / 2
    V = [(-l, -w, foot), (l, -w, foot), (l, w, foot), (-l, w, foot), (-l + inset, 0, ridge), (l - inset, 0, ridge)]
    return Mesh(V, [(0, 2, 1), (0, 3, 2), (0, 1, 5), (0, 5, 4), (2, 3, 4), (2, 4, 5), (1, 2, 5), (3, 0, 4)])


def thatched(m, long, wide, foot, ridge, inset, seed, tris=420):
    skin = fused([hip_roof(long, wide, foot, ridge, inset), box((0, 0, foot + 0.1), (long - 0.6, wide - 0.6, 1.7), 0.3)], 0.42, 5)
    skin.V[:, 2] -= 0.5 * np.exp(-((skin.V[:, 0] / long * 4) ** 2)) * (skin.V[:, 2] > ridge * 0.6)
    skin = rough_(skin, 2.4, 0.28, seed)
    roof = paint(skin, THATCH, top=THATCH_TOP, low=THATCH_LOW, sharp=75, patchy=0.25, seed=seed)
    streak = np.sin(skin.V[:, 0] * 5.1 + 2 * np.sin(skin.V[:, 2] * 1.3)) * 0.07 + np.sin(skin.V[:, 0] * 1.7 + seed) * 0.06
    roof.C = np.clip(roof.C * (1 + streak)[:, None], 0, 1)
    roof.C[skin.V[:, 2] < foot - 0.2] *= 0.45
    m.parts.append(lighter(roof, tris))
    cap = fused([hip_roof(long - 2 * inset + 3.0, 3.4, ridge - 1.9, ridge + 0.75, 1.2)], 0.3, 2)  # the ridge is laid double
    m.add(rough_(cap, 1.2, 0.16, seed), "#a47c42", top="#c9a263", tris=90, sharp=70)


def longhouse(m, long, seed, extra=False):
    w = 8.6
    wall_of(m, box((0, 0, 1.7), (long, w, 5.4), 0.4), 1.5, 380, seed)
    thatched(m, long + 3.2, w + 3.6, 4.0, 11.6, 4.4, seed)
    y = w / 2
    at = -long * 0.12
    m.add(box((at, y + 0.02, 1.8), (2.1, 0.5, 3.7), 0.08), "#5b3f2a", low="#3a281a")
    for x in (-1.25, 1.25):
        wood(m, (at + x, y + 0.2, -0.3), (at + x, y + 0.2, 4.2), 0.3)
    wood(m, (at - 1.7, y + 0.25, 3.85), (at + 1.7, y + 0.25, 3.85), 0.3)
    for x in (-long * 0.36, long * 0.14, long * 0.36):
        m.add(box((x, y + 0.05, 2.5), (1.9, 0.5, 1.9), 0.05), TIMBER_LOW)
        m.glow(box((x, y + 0.24, 2.5), (1.35, 0.3, 1.35), 0.0), LIT)
        m.add(box((x, y + 0.42, 2.5), (0.16, 0.1, 1.5), 0), TIMBER_LOW)
    for s in (-1, 1):
        m.add(box((s * (long / 2 + 0.04), 0.4, 2.6), (0.4, 1.7, 1.7), 0.05), TIMBER_LOW)
        m.glow(box((s * (long / 2 + 0.16), 0.4, 2.6), (0.3, 1.2, 1.2), 0), LIT)
    wall_of(m, box((long * 0.24, -1.2, 10.4), (2.2, 2.0, 5.6), 0.2), 1.1, 90, seed + 3)
    if extra:  # a wing for the animals
        wall_of(m, box((-long * 0.3, y + 3.6, 1.4), (6.4, 7.6, 4.6), 0.4), 1.5, 160, seed + 5)
        wing = Model("w")
        thatched(wing, 11, 9.4, 3.4, 8.8, 3.4, seed + 7, 240)
        m.parts += [p.moved((-long * 0.3, y + 2.6, 0), (0, 0, 90)) for p in wing.parts]
    m.tris, m.shaded, m.reach = 1250, 0.5, 5


def LongHouse(m):
    """21 long, 12 high, the door to the front"""
    longhouse(m, 20, 1)


def LongHouse2(m):
    """The farm with a byre"""
    longhouse(m, 24, 2, True)


def Cottage(m):
    longhouse(m, 14, 3)


def PostMill(m):
    """A mill that turns on one oak post, 23 to its ridge; the axle ends at (0, 6.2, 17.4)"""
    wall_of(m, merged(*[box((3.6 * a, 3.6 * b, 0.4), (2.4, 2.4, 2.6), 0.3) for a, b in ((1, 1), (-1, 1), (1, -1), (-1, -1))]), 1.3, 120, 1)
    m.add(drum((0, 0, 0), 0.95, 11, 0.8, 8), TIMBER, low=TIMBER_LOW)
    for a, b in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
        wood(m, (3.8 * a, 3.8 * b, 1.6), (0.4 * a, 0.4 * b, 8.2), 0.42)
    for a in (1, -1):
        wood(m, (4.6, 4.6 * a, 1.9), (-4.6, -4.6 * a, 1.9), 0.5)
    body = box((0, 0, 14.6), (7.0, 8.8, 10.4), 0.15)
    m.add(body, "#a58a68", top="#c4a983", low="#7c6248", sharp=20)
    for i in range(7):  # weather boards
        m.add(box((0, 0, 10.2 + i * 1.45), (7.3 - i * 0.02, 9.1, 0.22), 0.05), "#8a6f50", sharp=20)
    roof = Mesh([(-4.3, -5.3, 19.2), (4.3, -5.3, 19.2), (0, -5.3, 23.6), (-4.3, 5.5, 19.2), (4.3, 5.5, 19.2), (0, 5.5, 23.6)], [(0, 1, 2), (3, 5, 4), (0, 2, 5), (0, 5, 3), (1, 4, 5), (1, 5, 2), (0, 3, 4), (0, 4, 1)])
    m.add(rough_(fused([roof], 0.4, 2), 2, 0.15, 3), THATCH, top=THATCH_TOP, low=THATCH_LOW, tris=170, sharp=60)
    m.add(box((3.56, 1.5, 15.4), (0.25, 1.3, 1.6), 0.04), TIMBER_LOW)
    m.add(box((0, -4.5, 13), (2.0, 0.3, 3.8), 0.05), TIMBER_LOW)
    wood(m, (0, -4, 9.6), (0, -15, 1.0), 0.36)  # tail pole
    for x in (-1, 1):
        wood(m, (x * 0.9, -4.6, 10.6), (x * 0.9, -11.5, 0), 0.2)
    for i in range(8):
        t = i / 8
        m.add(box((0, -4.6 - 6.9 * t, 10.6 - 10.6 * t), (1.9, 0.5, 0.16), 0), TIMBER)
    m.add(drum((0, 4, 17.4), 0.45, 2.6, sides=8, turn=(-90, 0, 0)), TIMBER_LOW)
    m.tris, m.shaded = 1000, 0.45


def MillSails(m):
    """Four common sails 12 long round an axle along Y: a lattice, cloth set on it"""
    for k in range(4):
        one = Model("s")
        one.add(box((0, 0, 6), (0.42, 0.42, 12.4), 0), TIMBER, sharp=30)
        for x in (1.0, 2.1):
            one.add(box((x, 0.0, 7.4), (0.14, 0.16, 9.2), 0), TIMBER)
        for z in np.linspace(2.8, 12, 9):
            one.add(box((0.85, 0, z), (2.7, 0.14, 0.16), 0), TIMBER)
        one.add(sheet([(0.15, 0.16, 2.9), (2.1, 0.3, 2.9), (2.1, 0.3, 11.2), (0.15, 0.16, 11.9)], [(0, 1, 2, 3)], 0.06), "#d9cba8", low="#b9a67e", patchy=0.2, seed=k)
        m.parts += [p.moved((0, 0, 0), (0, k * 90 + 22, 0)) for p in one.parts]
    m.tris, m.shaded = 900, 0.1


# ---- what grows and what grazes


def wheat(m, lean, seed):
    """A handful of ripe wheat 3.6 across; lean: how far the wind has it, to +X"""
    rng = np.random.default_rng(seed)
    V, T, C = [], [], []
    low, mid, ear, tip = (linear(c) for c in ("#b08a3c", "#d6a94c", "#ecbd5c", "#ffe9ae"))
    for _ in range(26):
        x, y = rng.uniform(-1.9, 1.9, 2)
        h, l, a = rng.uniform(3.0, 4.0), lean * rng.uniform(0.75, 1.2), rng.uniform(0, math.pi)
        dx, dy = 0.09 * math.cos(a), 0.09 * math.sin(a)
        k, bow = len(V), np.array((x + h * l * 0.42, y, h * (1 - 0.28 * l * l)))
        end = bow + np.array((h * (0.16 + 0.22 * l), 0, h * (0.24 - 0.3 * l)))
        wide = np.array((-0.2 * math.sin(a), 0.22, 0.12))
        V += [(x - dx, y - dy, -0.4), (x + dx, y + dy, -0.4), bow + (dx, dy, 0), bow - (dx, dy, 0), (bow + end) / 2 + wide, end, (bow + end) / 2 - wide]
        T += [(k, k + 1, k + 2), (k, k + 2, k + 3), (k + 3, k + 4, k + 5), (k + 3, k + 5, k + 6)]
        tone = rng.uniform(0.85, 1.12)
        C += [low, low, mid * tone, mid * tone, ear * tone, tip * tone, ear * tone]
    m.parts.append(Mesh(V, T, np.clip(C, 0, 1), np.full(len(V), 80.0)))
    m.tris, m.shaded = 200, 0


def grass(m, seed, tall=2.2):
    rng = np.random.default_rng(seed)
    V, T, C = [], [], []
    low, tip = linear("#7f8f3c"), linear("#d8cf7a")
    for _ in range(16):
        x, y = rng.normal(0, 0.9, 2)
        h, a = tall * rng.uniform(0.6, 1.2), rng.uniform(0, 6.28)
        k = len(V)
        d = np.array((math.cos(a), math.sin(a), 0)) * 0.13
        at, over = np.array((x, y, -0.2)), np.array((h * 0.55, rng.uniform(-0.2, 0.2) * h, h * 0.85))
        V += [at - d, at + d, at + over * (0.45, 0.45, 0.7) + d * 0.8, at + over]
        T += [(k, k + 1, k + 2), (k, k + 2, k + 3)]
        C += [low, low, (low + tip) / 2, tip * rng.uniform(0.85, 1.05)]
    m.parts.append(Mesh(V, T, np.array(C), np.full(len(V), 80.0)))
    m.tris, m.shaded = 200, 0


def Poplar(m):
    """34 tall, slim, its leaves in upright plumes, pushed over by the wind towards +X"""
    trunk(m, [(0, 0, -1), (0.3, 0, 8), (1.4, 0, 19), (3.6, 0, 31)], 0.95, tris=50, roots=3)
    for i, (at, r, count) in enumerate((((0.2, 0, 9), (2.7, 2.6, 5.0), 60), ((0.8, 0.3, 15), (3.0, 2.8, 6.2), 80), ((1.8, -0.2, 21.5), (2.6, 2.5, 6.2), 70), ((3.0, 0, 27.6), (1.9, 1.8, 5.2), 50), ((4.0, 0, 32), (1.1, 1.0, 3.4), 24))):
        for part in leaves(at, r, 40 + i, POPLAR, count, 50):
            m.add(part)
    m.tris, m.shaded = 1150, 0.35


def sheep(m, grazing, seed):
    """4 long, a down sheep: broad fleece, pale dark-nosed face, thin legs"""
    parts = [ball((0, -0.5, 2.25), (0.98, 1.65, 0.98), 3), ball((0, 0.75, 2.35), (0.85, 0.8, 0.9), 2), ball((0, -1.7, 2.3), (0.75, 0.6, 0.8), 2)]
    neck, nose = ((0, 1.75, 1.75), (0, 2.45, 0.75)) if grazing else ((0, 1.7, 3.15), (0, 2.6, 3.1))
    parts.append(limb_mesh((0, 1.0, 2.5), neck, 0.68, 0.45))
    wool = fused(parts, 0.17, 2)
    m.add(rough_(wool, 0.42, 0.13, seed), "#d3c6aa", top="#e8dcc2", low="#8f8168", tris=230, sharp=80, patchy=0.12)
    m.add(limb_mesh(neck, nose, 0.4, 0.25), "#4b4038", tris=50, sharp=80)
    for x in (-1, 1):
        ear = np.array(neck) + (x * 0.4, 0.1, 0.12)
        m.add(tube([ear, ear + (x * 0.55, -0.05, -0.12)], [0.17, 0.04], 4), "#4b4038", sharp=80)
        for y in (-1.55, 0.75):
            m.add(tube([(x * 0.5, y, 1.7), (x * 0.5, y + 0.1, 0.8), (x * 0.5, y, -0.05)], [0.24, 0.13, 0.15], 5), "#4b4038", sharp=80)
    m.tris, m.shaded = 420, 0.4


def limb_mesh(a, b, r0, r1):
    a, b = np.array(a, float), np.array(b, float)
    t = np.linspace(0, 1, 5)[:, None]
    way = (b - a) / np.linalg.norm(b - a)
    P_ = np.r_[[a - way * r0 * 0.7], a + (b - a) * t, [b + way * r1 * 0.7]]
    return tube(P_, [r0 * 0.6, r0, r0 * 0.95, (r0 + r1) / 2, r1, r1, r1 * 0.55], 8)


def person(m, tunic, hood, tool, stride=0.12):
    """2.5 tall: hose, a belted tunic, a hood; tool: crook, scythe or none"""
    for x, s in ((-0.17, stride), (0.17, -stride)):
        m.add(tube([(x, 0, 1.0), (x, s, 0.5), (x, s * 1.6, 0.0)], [0.16, 0.12, 0.12], 6), "#5a4836", sharp=70)
    m.add(lathe([(0, 0.7), (0.42, 0.72), (0.31, 1.25), (0.38, 1.72), (0.2, 1.95), (0, 2.0)], sides=9), tunic, sharp=70, low="#4a3c2c")
    m.add(lathe([(0.33, 1.2), (0.35, 1.26), (0.33, 1.32)], sides=9), "#3e2c1e")
    m.add(ball((0, 0.04, 2.2), (0.21, 0.23, 0.26), 2), "#d8a883", tris=60, sharp=80)
    m.add(ball((0, -0.05, 2.26), (0.27, 0.27, 0.28), 2), hood, tris=60, sharp=80)
    m.add(tube([(0, -0.05, 1.95), (0, -0.1, 1.85)], [0.34, 0.42], 8), hood, sharp=80)
    hands = ((-0.42, 0.42, 1.35), (0.5, 0.35, 1.45))
    for x, h in zip((-0.36, 0.36), hands):
        m.add(tube([(x, 0, 1.78), (x * 1.25, 0.1, 1.45), h], [0.13, 0.11, 0.09], 5), tunic, sharp=70)
    if tool == "crook":
        m.add(tube(curve([(0.55, 0.38, 0), (0.52, 0.38, 2.2), (0.5, 0.42, 2.9), (0.5, 0.75, 3.05), (0.5, 0.85, 2.75)], 9), 0.05, 5), TIMBER)
    if tool == "scythe":
        m.add(tube([(0.55, -0.3, 2.3), (0.3, 1.0, 0.8), (0.25, 1.5, 0.15)], 0.05, 5), TIMBER)
        m.add(tube(curve([(0.25, 1.5, 0.15), (-0.5, 1.75, 0.15), (-1.2, 1.5, 0.15)], 6), [0.09, 0.09, 0.08, 0.07, 0.05, 0.02], 4), "#9aa0a0")
    m.tris, m.shaded = 520, 0.3


def Stook(m):
    """Six sheaves set up to dry, 3.4 tall"""
    rng = np.random.default_rng(5)
    for i in range(6):
        a = i * math.pi / 3
        foot, head = np.array((1.1 * math.cos(a), 1.5 * math.sin(a), 0)), np.array((0.25 * math.cos(a), 0.7 * math.sin(a), 2.5))
        m.add(tube([foot, foot * 0.55 + head * 0.45 + (0, 0, 0.1), head, head + (0.3 * math.cos(a), 0.3 * math.sin(a), 1.0)], [0.62, 0.36, 0.5, 0.12], 7), WHEAT, top=WHEAT_TOP, low=WHEAT_LOW, sharp=50, seed=i)
        for _ in range(5):
            d = rng.normal(0, 0.35, 3)
            m.add(tube([head, head + (d[0] + 0.3 * math.cos(a), d[1] + 0.3 * math.sin(a), 1.1 + d[2] * 0.4)], [0.16, 0.02], 3), WHEAT_TOP)
    m.tris = 420


def drystone(m, seed):
    """12 long along X, 3.4 tall: flat stones laid without mortar, the top course on edge"""
    rng = np.random.default_rng(seed)
    for row in range(3):
        x = -6.3
        while x < 6.2:
            l = rng.uniform(1.3, 2.5)
            m.add(rock((x + l / 2, rng.uniform(-0.12, 0.12), 0.35 + row * 0.92), (l * 1.06, 2.0 - row * 0.25, 1.02), int(rng.integers(999)), cuts=9, detail=1, rough=0.03), "#b4a68c", top="#d5c9ad", low=None, moss=MOSS_LOW, mossy=0.98, sharp=40, patchy=0.25, seed=int(rng.integers(99)))
            x += l
    for i in range(11):
        m.add(rock((-5.9 + i * 1.18, 0, 3.05), (0.95, 1.5, rng.uniform(0.9, 1.4)), i + seed * 20, cuts=8, detail=1), "#bfb197", top="#dcd1b6", sharp=40)
    m.tris, m.shaded, m.reach = 1100, 0.55, 1.6


def Cart(m):
    """A hay cart, 9 long along Y, loaded"""
    for z in (1.6,):
        m.add(box((0, 0, z), (3.0, 7.0, 0.3), 0.05), TIMBER, sharp=30)
    for s in (-1, 1):
        wood(m, (s * 1.0, 3, 1.6), (s * 0.8, 7.2, 0.9), 0.15)
        for y in (-3.2, 0, 3.2):
            wood(m, (s * 1.45, y, 1.6), (s * 1.75, y, 3.3), 0.13)
        wood(m, (s * 1.7, -3.4, 3.1), (s * 1.7, 3.4, 3.1), 0.12)
        rim = [(s * 1.95, 1.35 * math.cos(a), 1.35 + 1.35 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 15)]
        m.add(tube(rim, 0.17, 5), TIMBER_LOW)
        for a in np.arange(4) * math.pi / 4:
            wood(m, (s * 1.95, 1.3 * math.cos(a), 1.35 + 1.3 * math.sin(a)), (s * 1.95, -1.3 * math.cos(a), 1.35 - 1.3 * math.sin(a)), 0.09)
    m.add(rough_(fused([ball((0, -0.2, 3.2), (1.9, 3.6, 1.7), 3)], 0.3), 0.8, 0.3, 3), WHEAT, top=WHEAT_TOP, low=WHEAT_LOW, tris=200, patchy=0.25, sharp=60)
    m.tris = 700


# ---- the picture

EYE, LOOK, FOV = (-1318, 70, 1606), (-1366, 96, 1285), 61
LAND, SCALE = np.array((-1378.0, -1282.0, 74.0)), 0.86  # where the Sleeper lies: x, -z, height
SUNWARD = np.array((-0.74, -0.60, 0.40))
MOUTH = LAND + SCALE * (HEAD - UP * 19 + OUT * 30)
PATH = [(-1300, 1610), (-1318, 1560), (-1346, 1520), (-1340, 1482), (-1332, 1448), (-1362, 1425), (-1380, 1402), (-1362, 1382), (-1335, 1372), (-1310, 1362), (-1296, 1350)]
HOUSES = [("LongHouse2", -1402, 1392, 165), ("LongHouse", -1384, 1370, 190), ("Cottage", -1424, 1404, 140), ("LongHouse", -1344, 1402, 212), ("Cottage", -1410, 1368, 172), ("Cottage", -1352, 1374, 205), ("LongHouse", -1436, 1382, 158)]


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def far_from(P_, line):
    """Distance of points to a line of points"""
    L, best = np.array(line, float), np.full(len(P_), 1e9)
    for a, b in zip(L, L[1:]):
        t = np.clip((P_ - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
        best = np.minimum(best, np.linalg.norm(P_ - a - t[:, None] * (b - a), axis=1))
    return best


def in_field(x, z, d):
    """Where wheat stands: two fields left and right of the path"""
    right = (x > -1330) & (x < -1205) & (z > 1392 + 0.10 * (x + 1318)) & (z < 1488 - 0.10 * (x + 1318))
    left = (x < -1352) & (x > -1500) & (z > 1436 - 0.10 * (x + 1400)) & (z < 1500)
    return (right | left) & (d > 6.5)


class Ground:
    def __init__(self):
        path = "/tmp/downs-ground.json"
        if not os.path.exists(path):
            subprocess.run(["lune", "run", "tests/preview/world_view.luau", path, "-1330", "1400", "620", "Downs"], cwd=TOWN, env={**os.environ, "HAMLETS": "0"}, check=True)
        s = json.load(open(path))
        self.s, self.H = s, gaussian_filter(np.array(s["heights"], float).reshape(s["side"], s["side"]), 1.2)

    def __call__(self, x, z):
        x, z = np.asarray(x, float), np.asarray(z, float)
        s = self.s
        h = map_coordinates(self.H, [(z.ravel() - s["z"]) / s["step"], (x.ravel() - s["x"]) / s["step"]], order=1, mode="nearest").reshape(x.shape)
        X, Y = (x - LAND[0]) / SCALE, (-z - LAND[1]) / SCALE
        # the bank he lies on
        bank = LAND[2] - 0.30 * np.maximum(-Y - 45, 0) - 0.004 * np.maximum(np.abs(X + 25) - 150, 0) ** 1.6
        bank = bank + (4 * np.sin(X * 0.05 + 1) + 3 * np.sin(X * 0.13)) * np.exp(-(((Y + 48) / 22) ** 2))
        near = smooth((190 + Y) / 60) * smooth((290 - np.abs(X + 25)) / 80)
        h = h + (np.maximum(bank, 0) - h) * near * smooth((110 - Y) / 60)
        # a green shelf for the village
        d = np.hypot((x + 1400) / 1.7, z - 1392)
        h = h + (47 + (1392 - z) * 0.16 - h) * smooth((56 - d) / 40)
        # the near ground, level enough for one look over it
        k = smooth((z - 1440) / 60) * smooth((1680 - z) / 60) * smooth((190 - np.abs(x + 1330)) / 80)
        return h + (46 + (z - 1500) * 0.03 - h) * k * 0.8


def made(function, *args):
    m = Model(function.__name__)
    function(m, *args)
    return m.finished()


def sky():
    """A tall evening sky; long clouds torn by the wind, lit from the left"""
    s = bpy.context.scene
    w = bpy.data.worlds.new("sky")
    s.world = w
    w.use_nodes = True
    t, new = w.node_tree, w.node_tree.nodes.new
    link = t.links.new

    def math_(op, a, b=0.0):
        n = new("ShaderNodeMath")
        n.operation = op
        for i, v in enumerate((a, b)):
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                link(v, n.inputs[i])
        return n.outputs[0]

    def ramp(value, stops):
        n = new("ShaderNodeValToRGB")
        e = n.color_ramp.elements
        while len(e) < len(stops):
            e.new(0.5)
        for el, (at, c) in zip(e, stops):
            el.position, el.color = at, (*(linear(c) if isinstance(c, str) else (c,) * 3), 1)
        link(value, n.inputs[0])
        return n.outputs[0]

    at, xyz = new("ShaderNodeTexCoord"), new("ShaderNodeSeparateXYZ")
    link(at.outputs["Generated"], xyz.inputs[0])
    x, y, z = xyz.outputs
    blue = ramp(z, [(0.0, "#fbe6bd"), (0.10, "#eadfc4"), (0.24, "#a9cbe0"), (0.55, "#4f93cf")])
    lift = math_("ADD", math_("MAXIMUM", z, 0.0), 0.10)
    u, v = math_("DIVIDE", x, lift), math_("DIVIDE", y, lift)

    def noise(dx, scale, rough):
        a = math_("ADD", math_("MULTIPLY", math_("ADD", math_("MULTIPLY", u, 0.80), math_("MULTIPLY", v, 0.60)), 0.36), dx)
        b = math_("ADD", math_("MULTIPLY", math_("SUBTRACT", math_("MULTIPLY", v, 0.80), math_("MULTIPLY", u, 0.60)), 1.0), 3.1)
        c = new("ShaderNodeCombineXYZ")
        link(a, c.inputs[0]), link(b, c.inputs[1])
        n = new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value, n.inputs["Detail"].default_value, n.inputs["Roughness"].default_value = scale, 7, rough
        n.inputs["Distortion"].default_value = 0.35
        link(c.outputs[0], n.inputs["Vector"])
        return n.outputs[0]

    body, lit = noise(1.7, 1.15, 0.56), noise(1.82, 1.15, 0.56)
    share = ramp(body, [(0.50, 0.0), (0.66, 1.0)])
    side = ramp(math_("ADD", math_("MULTIPLY", math_("SUBTRACT", body, lit), 3.0), 0.5), [(0.2, "#d3cfd0"), (0.62, "#fff8e8")])
    mix = new("ShaderNodeMixRGB")
    link(math_("MULTIPLY", share, ramp(z, [(0.02, 0.25), (0.16, 1.0)])), mix.inputs[0])
    link(blue, mix.inputs[1]), link(side, mix.inputs[2])
    link(mix.outputs[0], t.nodes["Background"].inputs[0])
    t.nodes["Background"].inputs[1].default_value = 0.95


def main(out, size, samples, part=None):
    rng = np.random.default_rng(1)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    P.HAZE[0] = 1500
    P.SUN.update(air="#ecdfc0", colour=tuple(linear("#ffd290")), power=5.0)
    solid, neon, warm = P.vertex_material("solid"), P.vertex_material("rune", 2.2), P.vertex_material("warm", 1.3)
    plant = P.vertex_material("plant", 0.22)  # light comes through blades and ears
    t = plant.node_tree
    body = t.nodes["Principled BSDF"]
    through, both = t.nodes.new("ShaderNodeBsdfTranslucent"), t.nodes.new("ShaderNodeMixShader")
    onward = body.outputs[0].links[0].to_socket
    t.links.new(body.inputs["Base Color"].links[0].from_socket, through.inputs["Color"])
    both.inputs[0].default_value = 0.45
    t.links.new(body.outputs[0], both.inputs[1])
    t.links.new(through.outputs[0], both.inputs[2])
    t.links.new(both.outputs[0], onward)
    G = Ground()

    def lay(pieces, x, z, turn=0, size=1.0, up=None, tint=(1, 1, 1), tilt=None, glow=warm):
        """A finished model on the ground; pieces are kept so that they are shared"""
        spot = Matrix.Translation((x, -z, float(G(x, z)) if up is None else up)) @ (tilt or Matrix.Identity(4)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Scale(size, 4)
        for me in pieces(glow) if callable(pieces) else pieces:
            P.place(me, spot, tint)

    def ready(function, *args, glow=warm):
        soft = function in (wheat, grass)
        return [P.data(name, *((mesh.V, mesh.T, mesh.C) if soft else P.split(mesh)), glow if shines else plant if soft else solid, None if soft else P.split.N) for name, mesh, shines in made(function, *args)]

    # the ground
    path = curve(PATH, 60)

    def patch(xs, zs, sink=0.0):
        x, z = np.meshgrid(xs, zs)
        h = G(x, z) - sink
        side = len(xs)
        p = np.c_[x.ravel(), z.ravel()]
        d = far_from(p, path)
        Q = np.c_[p[:, 0], -p[:, 1], np.zeros(len(p))]
        n1, n2 = _noise(Q, 60, 3) + 0.4 * _noise(Q, 17, 5), _noise(Q, 6, 4)
        C = linear(TURF) + (linear(TURF_TOP) - linear(TURF)) * smooth(0.5 + n1)[:, None]
        C = C + (linear("#8fa044") - C) * (smooth(-n1 * 1.4) * 0.8)[:, None]
        field = in_field(p[:, 0], p[:, 1], d)
        C[field] = linear("#b58f42")
        # far fields, long strips over the hills
        far = (p[:, 1] < 1230) | (np.abs(p[:, 0] + 1330) > 190)
        strip = np.floor((p[:, 0] * 0.8 + p[:, 1] * 0.6) / 62) * 7 + np.floor((p[:, 1] * 0.8 - p[:, 0] * 0.6) / 90)
        pick = (strip * 0.61803) % 1
        C = np.where((far & (pick < 0.42))[:, None], linear("#cfa950") * (0.85 + pick[:, None] * 0.5), C)
        worn = np.clip((4.6 + 0.9 * n2 - d) / 1.6, 0, 1)
        green = np.hypot((p[:, 0] + 1396) / 1.5, p[:, 1] - 1394)
        worn = np.maximum(worn, 0.75 * smooth((24 + 7 * n2 - green) / 10))
        C = C + (linear("#c9ad7c") * (1 + 0.18 * n2)[:, None] - C) * worn[:, None]
        a = (np.arange(side - 1) + np.arange(len(zs) - 1)[:, None] * side).ravel()
        T = np.r_[np.c_[a, a + side, a + 1], np.c_[a + 1, a + side, a + side + 1]]
        P.place(P.data("ground", np.c_[p[:, 0], -p[:, 1], h.ravel()], T, np.clip(C, 0, 1), solid))

    patch(np.arange(-1560, -1130, 1.5), np.arange(1200, 1590, 1.5))
    s = G.s
    xs, zs = s["x"] + np.arange(s["side"]) * s["step"], s["z"] + np.arange(s["side"]) * s["step"]
    patch(xs, zs, 1.2)

    # the Breathing One
    giant = ready(Sleeper, glow=neon)
    spot = Matrix.Translation(LAND.tolist()) @ Matrix.Scale(SCALE, 4)
    for me in giant:
        P.place(me, spot)
    skin = giant[0]
    V = np.array([v.co[:] for v in skin.vertices]) * SCALE + LAND
    back = BVHTree.FromPolygons(V.tolist(), [tuple(p.vertices) for p in skin.polygons])

    def on_him(x, y):
        """The height of his turf at his own x, y"""
        hit = back.ray_cast(Vector((LAND[0] + x * SCALE, LAND[1] + y * SCALE, 400)), Vector((0, 0, -1)))
        return LAND[0] + x * SCALE, -(LAND[1] + y * SCALE), hit[0][2] if hit[0] else -99.0, 0

    # scree and boulders at his foot
    lumps = [ready(boulder, k) for k in range(4)]
    for i in range(30):
        X = rng.uniform(-205, 150)
        if -40 < X < 96 and i % 3:
            continue
        big = rng.uniform(0.35, 1.0) ** 1.5 * 1.3
        x_, z_ = LAND[0] + X * SCALE, -(LAND[1] + (rng.uniform(-88, -48) - (18 if 40 < X < 96 else 0)) * SCALE)
        lay(lumps[i % 4], x_, z_, rng.uniform(0, 360), big)

    # mills
    mill, sails = ready(PostMill), ready(MillSails)
    for (x, z, h, _), turn, spin in ((on_him(-66, 8), 205, 14), (on_him(-128, -44), 215, 48)):
        lay(mill, x, z, turn, 1.0, h - 0.8)
        at = Matrix.Translation((x, -z, h - 0.8)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Translation((0, 6.4, 17.4)) @ Matrix.Rotation(math.radians(spin), 4, "Y")
        for me in sails:
            P.place(me, at)

    # the village
    kinds = {f.__name__: ready(f) for f in (LongHouse, LongHouse2, Cottage)}
    for name, x, z, turn in HOUSES:
        lay(kinds[name], x, z, turn, 1.0, float(G(x, z)) - 0.2)
    smoke(G, HOUSES[:5:2])
    stook, cart = ready(Stook), ready(Cart)
    for i in range(11):
        lay(stook, -1376 - (i % 6) * 8 + rng.uniform(-1, 1), 1428 + (i // 6) * 7 - (i % 6) * -0.8, rng.uniform(0, 180))
    lay(cart, -1372, 1412, 60)
    folk = [ready(person, *a) for a in (("#a9764a", "#e0cda2", "crook"), ("#5f7286", "#b9a27a", "scythe"), ("#a8683e", "#d9c7a0", None), ("#77804a", "#7a4a34", None))]
    for i, x, z, turn in ((1, -1356, 1434, 100), (1, -1366, 1437, 110), (2, -1374, 1418, 200), (3, -1384, 1397, 160), (2, -1390, 1400, 20), (3, -1330, 1452, 190), (2, -1352, 1385, 130), (2, -1343, 1494, 10), (1, -1339, 1491, 15)):
        lay(folk[i], x, z, turn)

    # walls along the lane and round the fold
    walls = [ready(drystone, k) for k in (1, 2, 3)]

    def wall(points):
        c = np.array(points, float)
        run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]
        for i, t in enumerate(np.arange(5.9, run[-1], 11.8)):
            a, b = ([np.interp(t + o, run, c[:, k]) for k in (0, 1)] for o in (-5.9, 5.9))
            ha, hb = float(G(*a)), float(G(*b))
            way = Vector((b[0] - a[0], -(b[1] - a[1]), hb - ha))
            frame = way.to_track_quat("X", "Z").to_matrix().to_4x4()
            lay(walls[i % 3], (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 0, 1.0, (ha + hb) / 2 - 0.3, tilt=frame)

    side = lambda off, i, j: [p + off * np.array((-w[1], w[0])) / np.linalg.norm(w) for p, w in list(zip(path, np.gradient(path, axis=0)))[i:j]]
    wall(side(-7.5, 17, 34))
    wall(side(7.5, 20, 31))
    wall([(-1318 + 26 * math.cos(a) + 56, 1382 + 15 * math.sin(a)) for a in np.linspace(0.6, 6.0, 14)])

    # sheep and their shepherd
    flock = [ready(sheep, g, k) for k, g in enumerate((True, True, False))]
    for i, (x, z) in enumerate(((-1308, 1504), (-1301, 1500), (-1311, 1497), (-1296, 1507), (-1291, 1499), (-1303, 1493), (-1284, 1495), (-1294, 1491), (-1306, 1511), (-1282, 1503), (-1287, 1509), (-1319, 1494))):
        lay(flock[(0, 1, 2, 0, 1, 0, 2, 1, 0, 1, 0, 2)[i]], x, z, rng.uniform(40, 150), rng.uniform(0.9, 1.08), tint=(1, 1, 1) if i != 6 else (0.5, 0.42, 0.36))
    lay(folk[0], -1319, 1509, -60, 1.1)
    for _ in range(9):
        a, r = rng.uniform(0, 6.28), rng.uniform(1, 9)
        lay(flock[_ % 3], -1262 + 1.6 * r * math.cos(a), 1382 + r * math.sin(a), rng.uniform(0, 360))

    # poplars in a line
    poplar = ready(Poplar)
    for i in range(10):
        lay(poplar, -1470 - 3 * i + rng.uniform(-1, 1), 1440 - 15 * i, 180 + rng.uniform(-20, 20), rng.uniform(0.85, 1.08))
    for x, z in ((-1236, 1372), (-1226, 1384), (-1216, 1397), (-1207, 1411)):
        lay(poplar, x, z, 190 + rng.uniform(-20, 20), rng.uniform(0.8, 1.0))

    # wheat, bent away from his mouth, wave behind wave
    clumps = [ready(wheat, lean, 7 * k + j) for k, lean in enumerate((0.25, 0.6, 1.0)) for j in range(2)]
    x, z = (v.ravel() for v in np.meshgrid(np.arange(-1500, -1204, 2.7), np.arange(1385, 1522, 2.7)))
    x, z = x + rng.uniform(-0.9, 0.9, len(x)), z + rng.uniform(-0.9, 0.9, len(z))
    ok = in_field(x, z, far_from(np.c_[x, z], path)) & ~((x < -1350) & (z < 1446))
    x, z = x[ok], z[ok]
    dx, dy = x - MOUTH[0], -z - MOUTH[1]
    r = np.hypot(dx, dy)
    phase = np.sin(r * 2 * math.pi / 36 + 0.7 * _noise(np.c_[x, z, z * 0], 40, 8) * 3)
    h = G(x, z)
    for i in range(len(x)):
        k = 2 * int(np.clip((phase[i] + 1) * 1.5, 0, 2.99)) + i % 2
        tone = 0.62 + 0.60 * (phase[i] + 1) / 2
        for me in clumps[k]:
            P.place(me, Matrix.Translation((x[i], -z[i], h[i])) @ Matrix.Rotation(math.atan2(dy[i], dx[i]) + rng.uniform(-0.2, 0.2), 4, "Z") @ Matrix.Diagonal((1.1, 1.1, rng.uniform(0.92, 1.08) * (0.82 + 0.16 * (phase[i] + 1)), 1)), (tone, tone * (0.93 + 0.07 * tone), tone * (0.72 + 0.28 * tone)))

    # grass, thick near the eye, thin on the bank and on him
    tufts = [ready(grass, k) for k in range(3)]
    n = 0
    while n < 9000:
        far = 28 + 270 * rng.uniform() ** 1.15
        a = math.radians(rng.uniform(-36, 36)) - math.atan2(LOOK[0] - EYE[0], EYE[2] - LOOK[2]) * -1
        gx, gz = EYE[0] + far * math.sin(a), EYE[2] - far * math.cos(a)
        n += 1
        d = far_from(np.array([[gx, gz]]), path)[0]
        if d < 5 or in_field(gx, gz, d) or math.hypot((gx + 1396) / 1.5, gz - 1394) < 22:
            continue
        tone = rng.uniform(0.85, 1.12)
        lay(tufts[n % 3], gx, gz, math.degrees(math.atan2(-gz - MOUTH[1], gx - MOUTH[0])) + rng.uniform(-25, 25), rng.uniform(0.6, 1.1), tint=(tone, tone, tone * 0.9))

    for k in range(1500):  # and on him, against the sky
        spot = on_him(rng.uniform(-190, 66), rng.uniform(-60, 20))
        if spot[2] - float(G(spot[0], spot[1])) > 25:
            lay(tufts[k % 3], spot[0], spot[1], 180 + rng.uniform(-30, 30), rng.uniform(0.6, 1.2), spot[2])

    P.golem(-1379, float(G(-1379, 1500)) - 0.3, 1500, 4.3, -8, solid, "Idle")

    P.light(size, samples)
    sun = bpy.data.objects["sun"]
    sun.rotation_euler = Vector(SUNWARD).to_track_quat("Z", "Y").to_euler()
    sun.data.angle = math.radians(1.2)
    sky()
    bpy.context.scene.cycles.transparent_max_bounces = 16
    P.camera(P.flip(EYE)[0], P.flip(LOOK)[0], FOV)
    if part:
        r = bpy.context.scene.render
        r.use_border = r.use_crop_to_border = True
        r.border_min_x, r.border_max_x, r.border_min_y, r.border_max_y = part[0], part[2], 1 - part[3], 1 - part[1]
    P.shoot(out)


def smoke(G, houses):
    """Thin smoke from the chimneys, taken by the wind"""
    m = bpy.data.materials.new("smoke")
    m.use_nodes = True
    t = m.node_tree
    new = t.nodes.new
    air, clear, mix, edge = new("ShaderNodeEmission"), new("ShaderNodeBsdfTransparent"), new("ShaderNodeMixShader"), new("ShaderNodeLayerWeight")
    air.inputs["Color"].default_value = (*linear("#f3ead8"), 1)
    ramp = new("ShaderNodeMapRange")
    ramp.inputs["From Min"].default_value, ramp.inputs["From Max"].default_value = 0.0, 0.75
    ramp.inputs["To Min"].default_value, ramp.inputs["To Max"].default_value = 0.17, 0.0
    t.links.new(edge.outputs["Facing"], ramp.inputs[0])
    t.links.new(ramp.outputs[0], mix.inputs[0])
    t.links.new(clear.outputs[0], mix.inputs[1])
    t.links.new(air.outputs[0], mix.inputs[2])
    t.links.new(mix.outputs[0], t.nodes["Material Output"].inputs[0])
    for k, (name, x, z, turn) in enumerate(houses):
        long = {"LongHouse": 20, "LongHouse2": 24, "Cottage": 14}[name]
        a = math.radians(turn)
        p = np.array((x + long * 0.24 * math.cos(a) + 1.2 * math.sin(a), -z + long * 0.24 * math.sin(a) - 1.2 * math.cos(a), float(G(x, z)) + 13.5))
        for i in range(16):
            t_ = i / 15
            at = p + np.array((-26 * t_**1.5, -7 * t_**1.4, 15 * t_**0.8)) + 0.7 * np.array((math.sin(i * 1.3 + k), 0, math.cos(i * 1.1)))
            me = ball(r=1, detail=3)
            r = 0.8 + 2.6 * t_
            o = P.place(P.data("smoke", me.V, me.T, np.ones((len(me.V), 3)), m), Matrix.Translation(at.tolist()) @ Matrix.Diagonal((r * 1.5, r, r, 1)))
            o.visible_shadow = False


if __name__ == "__main__":
    args, size, samples, out = sys.argv[1:], (1600, 900), 24, "/mnt/project-files/overworld/plan/4-windy-downs.jpg"
    part = None
    while args:
        a = args.pop(0)
        if a == "--size":
            size = tuple(int(v) for v in args.pop(0).split("x"))
        elif a == "--samples":
            samples = int(args.pop(0))
        elif a == "--part":  # left,top,right,bottom as shares of the picture
            part = [float(v) for v in args.pop(0).split(",")]
        elif a == "--sheet":
            models = [(f.__name__, made(f), None) for f in (Sleeper, LongHouse, LongHouse2, Cottage, PostMill, MillSails, Poplar, Stook, Cart)]
            models += [(n, made(f, *a_), None) for n, f, a_ in (("Sheep", sheep, (False, 1)), ("SheepGrazing", sheep, (True, 1)), ("Shepherd", person, ("#8b5a3c", "#6e4a34", "crook")), ("Mower", person, ("#5f7286", "#b9a27a", "scythe")), ("DryStone", drystone, (1,)), ("Wheat", wheat, (0.6, 1)))]
            P.sheet(models, out)
            sys.exit()
        else:
            out = a
    main(out, size, samples, part)
