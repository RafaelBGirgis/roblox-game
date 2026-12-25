"""Concept picture of the Elderwood: the Rooted One, whom the forest grew through, and the foresters in his shelter.

    lune run tests/preview/world_view.luau /tmp/eld/a.json 1420 1620 760 Elderwood
    /tmp/bv/bin/python art/concept/elderwood.py [out.jpg] [--size 1600x900] [--samples 24] [--world /tmp/eld/a.json]

Models are functions as in art/world/*.py (+Y is their front). Only the heights of the ground are today's; a niche is cut into the
hillside for him and the hill behind his back is raised. Points on the map are (X, Z) of the game.
"""
import json, math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "kit"), os.path.join(HERE, "..", "world")]
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from scipy.ndimage import map_coordinates

import picture as P
from model import *
from model import _noise
from nature import arc, leaf, mix
import rest
from rest import fitted

MOSS, MOSS_TOP, MOSS_LOW = rest.MOSS, rest.MOSS_TOP, rest.MOSS_LOW = "#548a2d", "#86ad42", "#3b6a26"  # the moss of deep woods
TIMBER, TIMBER_TOP, TIMBER_LOW = "#6d5038", "#8a6a4a", "#3d2c20"
SHINGLES = ("#7a6248", "#6c5846", "#87694a", "#5f5142")
CLAY = "#cdb88f"
WOOD, WOOD_TOP, WOOD_LOW, GROOVE = "#735a41", "#94785a", "#4a3a2b", "#33271d"
CUT = "#d8b077"
RUNE = "#7fe6f2"
CANOPY = ("#4d8a35", "#a8c24e", "#1f4a2a")
FERN = ("#4f9238", "#9cc850", "#265a2b")

EYE, LOOK, FOV = (1243, 27, 1655), (1540, 56, 1684), 73
BARE = "--bare" in sys.argv  # only him, in clear air: to look at the sculpture
GIANT, FACING = (1564, 1692), 70  # degrees, 90 is west
TO_SUN = np.array((-0.34, -0.68, 0.65)) / np.linalg.norm((-0.34, -0.68, 0.65))
AIR, HAZE = "#c3cf9a", 1000


# ---- the Rooted One: he sits, 0,0,0 is the ground under his hips, about 145 to the crown of his head


def limb_(a, b, wa, wb, seed, n=3):
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    long = np.linalg.norm(d)
    tilt = (math.degrees(math.acos(d[2] / long)), 0, math.degrees(math.atan2(d[0], -d[1])))
    out = []
    for i in range(n):
        t = (i + 0.5) / n
        w = wa + (wb - wa) * t
        out.append(rock((0, 0, 0), (w, w, long / n * 1.6), seed + i, cuts=14).moved(a + d * t, tilt))
    return out


def body():
    parts = [
        rock((0, 0, 14), (96, 66, 46), 1), rock((0, 0, 40), (86, 60, 52), 2), rock((0, -5, 72), (106, 60, 58), 3, cuts=20),
        rock((0, -4, 98), (56, 44, 24), 4),
    ]
    for s in (-1, 1):
        parts += [rock((s * 56, -5, 84), (46, 48, 44), 6 + s), rock((s * 24, 20, 74), (46, 18, 36), 9 + s)]
    # his right arm lies on the raised knee, the left one on the ground
    parts += limb_((60, -2, 80), (82, 22, 48), 36, 31, 20) + limb_((82, 22, 48), (52, 66, 58), 32, 25, 24) + [rock((82, 22, 47), (33, 34, 32), 28)]
    parts += limb_((-60, -2, 80), (-88, 14, 40), 36, 32, 30) + limb_((-88, 14, 42), (-104, 58, 25), 33, 25, 34) + [rock((-88, 14, 40), (34, 34, 32), 38)]
    parts += limb_((26, 8, 22), (42, 66, 44), 44, 38, 40) + limb_((42, 66, 46), (46, 98, 8), 37, 32, 44) + [rock((42, 67, 45), (39, 38, 34), 48), rock((46, 110, 5), (34, 46, 26), 49)]
    parts += limb_((-28, 8, 20), (-46, 62, 36), 44, 38, 50) + limb_((-46, 62, 36), (-52, 100, 8), 36, 31, 54) + [rock((-46, 63, 35), (39, 39, 33), 58), rock((-53, 110, 5), (34, 44, 24), 59)]
    return parts


def hands():
    parts = [limb_((82, 22, 48), (52, 66, 58), 32, 25, 24)[2]]
    # the right hand over the knee
    parts += [rock((45, 78, 63), (30, 28, 15), 60)] + [rock((34 + 7.4 * i, 94 - abs(i - 1.5) * 1.5, 56), (7.6, 12, 21), 62 + i) for i in range(4)]
    # the open left hand
    parts += [rock((-107, 78, 21), (44, 38, 14), 70), rock((-104, 72, 6), (52, 46, 26), 71)]
    for i, x in enumerate((-15, -5, 5, 15)):
        parts += [rock((-107 + x * 1.08, 101, 22), (10.8, 19, 11), 72 + i), rock((-107 + x * 1.15, 112, 28), (9.8, 11, 17), 80 + i)]
    parts += [rock((-81, 84, 25), (12, 25, 14), 90)]
    parts += [rock((-53, 111, 6), (35, 44, 22), 59)] + [rock((-53 + x, 135 - i * 2, 5), (11.5 - 1.2 * i, 14, 11 - i), 91 + i) for i, x in enumerate((13, 3.5, -5, -12.5))]
    parts += [rock((46, 112, 6), (35, 44, 22), 49)] + [rock((46 + x, 136 - i * 2, 5), (11.5 - 1.2 * i, 14, 11 - i), 95 + i) for i, x in enumerate((-13, -3.5, 5, 12.5))]
    return parts


def RootedHands(m):
    fitted(m, hands(), 1.5, 9.5, each=16, core=260, deep=0.12, gap=0.05, seed=9, mossy=0.72)
    m.tris, m.shaded, m.reach = 3000, 0.5, 16


def carved(m, skin, tree, strokes, at, u, v, size, r):
    """Strokes in a plane at `at` (u to the side, v up), laid on the skin, glowing"""
    u, v = Vector(u).normalized(), Vector(v).normalized()
    n = u.cross(v)
    for stroke in strokes:
        pts = []
        for a, b in zip(stroke, stroke[1:]):
            for t in np.linspace(0, 1, 5)[: 5 if b == stroke[-1] else 4]:
                q = Vector(at) + u * size * (a[0] + (b[0] - a[0]) * t) + v * size * (a[1] + (b[1] - a[1]) * t)
                hits = [h[0] for h in (tree.ray_cast(q + n * 40, -n), tree.ray_cast(q - n * 40, n)) if h[0]]
                pts.append(min(hits, key=lambda h: (h - q).length) + n * r * 0.15 if hits else q)
        m.glow(tube(pts, r, 4), RUNE)


SLEEP = [[(math.cos(a), math.sin(a)) for a in np.linspace(0, math.tau, 13)], [(-0.55, 0.2), (-0.3, -0.08), (0, -0.18), (0.3, -0.08), (0.55, 0.2)], [(0, -0.2), (0, -0.7)]]
GROW = [[(0, -1), (0, 1)], [(0, 0.1), (0.6, 0.75)], [(0, -0.35), (-0.6, 0.3)]]


def RootedBody(m):
    skin = fitted(m, body(), 2.4, 19, each=20, core=500, deep=0.12, gap=0.045, seed=4, mossy=0.5)
    tree = BVHTree.FromPolygons(skin.V.tolist(), skin.T.tolist())
    m.tris, m.shaded, m.reach = 5200, 0.6, 34
    carved(m, skin, tree, SLEEP, (-3, 27, 53), (-1, 0, 0), (0, 0, 1), 7, 0.42)
    carved(m, skin, tree, GROW, (-71, 10, 62), (-1, 0.2, 0), (0, 0, 1), 5, 0.4)
    m.skin = tree


def RootedHead(m):
    """0,0,0 is the middle of his head, 50 wide; asleep, his brow heavy, his beard moss"""
    parts = [rock((0, -4, 7), (47, 44, 42), 1, cuts=20), rock((0, 3, -12), (39, 34, 32), 2, cuts=18), rock((0, 14, -23), (22, 15, 13), 3)]
    parts += [ball((0, 18.6, -14.2), (8.6, 3.2, 2.2), 3), ball((0, 18.2, -18.4), (7.2, 3.2, 2.2), 3)]
    parts += [rock((0, 23, -3.5), (10.5, 13, 9), 4), rock((0, 20, 5), (7, 9, 20), 5).moved()]
    for s in (-1, 1):
        parts += [rock((0, 0, 0), (22, 12, 6.4), 6 + s).moved((s * 11.2, 18, 13.6), (0, s * 9, -s * 12)), ball((s * 10.4, 17.6, 4.0), (6.8, 4.8, 4.8), 3)]
        parts += [rock((s * 14, 14, -5), (14, 13, 10), 9 + s), rock((s * 23.5, -3, 1), (7, 13, 17), 12 + s)]
    skin = fused(parts, 0.75, 2)
    tree = BVHTree.FromPolygons(skin.V.tolist(), skin.T.tolist())
    hewn, joint = stones(skin, 15, crack=0.05, bulge=0.025, seed=6)
    front = np.clip((skin.V[:, 1] - 14) / 5, 0, 1) * np.clip((13 - np.abs(skin.V[:, 0])) / 4, 0, 1)
    hewn.V = skin.V + (hewn.V - skin.V) * (1 - front)[:, None]
    face = paint(hewn, ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS, joint=joint * (1 - front) * 0.8, mossy=0.62, sharp=60, patchy=0.16)
    # moss has come over his left brow, that cheek and his jaw
    grown = _noise(skin.V, 9, 3) * 0.9 + np.clip((-skin.V[:, 0] - 6) / 14, -0.8, 0.55) + np.clip((-15 - skin.V[:, 2]) / 9, -0.5, 0.9)
    face.C = mix(face.C, linear(MOSS_LOW) * 1.1, np.clip((grown + 0.12) * 2.2, 0, 0.92) * (1 - 0.45 * front))
    m.add(lighter(face, 2000))
    for s in (-1, 1):  # the line where the lids meet
        pts = [tree.ray_cast(Vector((s * 10.4 + x, 40, 2.6 - 1.7 * (1 - (x / 6.4) ** 2))), Vector((0, -1, 0)))[0] for x in np.linspace(-6.2, 6.2, 9)]
        m.add(tube(pts, [0.4, 0.8, 1.0, 1.05, 1.05, 1.05, 1.0, 0.8, 0.4], 4), CRACK, patchy=0, sharp=88)
    pts = [tree.ray_cast(Vector((x, 40, -16.5 - 0.012 * x * x)), Vector((0, -1, 0)))[0] for x in np.linspace(-9, 9, 9)]
    m.add(tube(pts, [0.3, 0.6, 0.8, 0.85, 0.85, 0.85, 0.8, 0.6, 0.3], 4), CRACK, patchy=0, sharp=88)
    rng = np.random.default_rng(5)
    m.add(rough_(ball((0, 11, -29), (17, 9, 13), 3), 4, 1.6, 2), MOSS_LOW, top=MOSS, low="#33601f", tris=200, sharp=88)
    for i in range(80):  # moss hangs from his jaw
        x = rng.uniform(-20, 20)
        y = 20 - 0.03 * x * x + rng.uniform(-6, 1.5)
        long = rng.uniform(17, 30) * (1 - abs(x) / 34)
        z = -22.5 + abs(x) * 0.5
        m.add(tube(curve([(x, y, z), (x * 0.97, y + 1.3, z - long * 0.5), (x * 0.9, y - 1, z - long)], 4), [1.5, 1.8, 1.1, 0.1], 4), MOSS_LOW if i % 3 else MOSS, top=MOSS, low="#33601f", sharp=88)
    m.tris, m.shaded, m.reach = 3400, 0.7, 14
    m.skin = tree


def RootedRoots(m, skin, runs):
    """Roots that hold on to him: each run is (points, thick, thin), pressed onto his skin"""
    for k, (points, r0, r1) in enumerate(runs):
        way = curve(points, 5 * len(points))
        way = way + np.stack([_noise(way, 13, k * 3 + j) for j in range(3)], -1) * 5
        R = np.linspace(r0, r1, len(way))
        laid = []
        for q, r in zip(way, R):
            at, n, _, _ = skin.find_nearest(Vector(q))
            laid.append(np.array(at + n * r * 0.45))
        laid = np.array(laid)
        laid[1:-1] = (laid[:-2] + 2 * laid[1:-1] + laid[2:]) / 4
        m.add(tube(laid, R, 6), WOOD, top=WOOD_TOP, low=WOOD_LOW, sharp=70, seed=k)
    m.tris, m.shaded = 2200, 0.35


# ---- the forest


def Trunk(m, seed=0, tall=190, r=8.0, feet=7):
    """A trunk as thick as a tower, furrowed, its foot spread into walls of root. The leaves are Tufts of their own"""
    sides, rings = 30, 22
    rng = np.random.default_rng(seed)
    t = np.linspace(0, 1, rings) ** 1.7
    turn = rng.uniform(0, 6)
    V, D = [], []
    for z in t * tall - 4:
        h = max(z, 0) / tall
        for a in np.arange(sides) * math.tau / sides:
            foot = math.exp(-max(z, 0) / (r * 1.5))
            wall = max(0, math.cos((a + turn) * feet + 0.8 * math.sin(a * 2 + seed))) ** 1.6
            groove = 0.5 + 0.5 * math.cos(a * 10 + 1.1 * math.sin(z * 0.045 + seed) + 2.0 * math.sin(a * 3))
            R = r * (1 - 0.5 * h) * (1 + foot * (0.25 + 1.25 * wall)) * (0.93 + 0.1 * groove)
            V.append((R * math.cos(a) + 5 * math.sin(h * 3 + seed) * h, R * math.sin(a) + 5 * math.cos(h * 2.4 + seed) * h, z))
            D.append(max(1 - groove, foot * (1 - wall) * 0.8))
    T = []
    for i in range(rings - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides
            T += [(a, b, b + sides), (a, b + sides, a + sides)]
    mesh = paint(rough_(Mesh(V, T), 9, 0.9, seed), WOOD, top=WOOD_TOP, sharp=60, patchy=0.25, seed=seed)
    z = np.array(V)[:, 2]
    mesh.C = mix(mesh.C, linear(GROOVE), np.array(D) ** 1.3 * 0.85)
    green = np.clip(1 - z / 34, 0, 1) * 0.9 + _noise(np.array(V), 8, seed) * 0.8 - 0.25
    mesh.C = mix(mesh.C, linear(MOSS_LOW), np.clip(green * 1.6, 0, 0.9))
    m.add(mesh)
    for i in range(9):
        a, z = rng.uniform(0, 6.28), tall * rng.uniform(0.5, 0.95)
        out = np.array((math.cos(a), math.sin(a), 0))
        reach_ = rng.uniform(22, 38)
        lean = np.array((5 * math.sin(z / tall * 3 + seed), 5 * math.cos(z / tall * 2.4 + seed), 0)) * z / tall
        m.add(tube(curve([lean + (0, 0, z - 6), lean + out * reach_ * 0.5 + (0, 0, z + 3), lean + out * reach_ + (0, 0, z + 13)], 5), np.linspace(r * 0.3, 0.7, 5), 5), WOOD, low=WOOD_LOW)
    m.tris, m.shaded = 1500, 0


def Shelves(m, seed=0):
    """Shelf mushrooms up one side of a trunk (+Y), each two or three across"""
    rng = np.random.default_rng(seed)
    for i in range(6):
        w = rng.uniform(1.0, 1.9)
        cap = lathe([(0, -0.1), (w * 0.8, 0.0), (w, 0.22), (w * 0.6, 0.5), (0, 0.62)], sides=10)
        m.add(cap.moved((rng.uniform(-1.6, 1.6), 0.3, i * 1.5 + rng.uniform(-0.3, 0.3))), "#c98a4c", top="#dba765", low="#f0dcb4", sharp=60)
    m.tris = 400


def Tuft(m, seed=0, count=430):
    """A bough's leaves, 2 across: small leaves in a flat cloud, light above and deep green below"""
    rng = np.random.default_rng(seed)
    base, sunny, deep = (linear(c) for c in CANOPY)
    lobes = np.c_[rng.uniform(-0.55, 0.55, 9), rng.uniform(-0.55, 0.55, 9), rng.uniform(-0.2, 0.3, 9)]
    size = rng.uniform(0.3, 0.5, 9)
    V, T, C = [], [], []
    for i in range(count):
        k = rng.integers(9)
        n = rng.normal(size=3)
        n[2] = n[2] * 0.8 + 0.25
        n /= np.linalg.norm(n)
        at = lobes[k] + n * size[k] * (1, 1, 0.62) * rng.uniform(0.8, 1.05)
        side = np.cross(n, rng.normal(size=3))
        side /= np.linalg.norm(side)
        ahead = np.cross(side, n) + n * rng.uniform(-0.2, 0.6)
        long, wide = rng.uniform(0.1, 0.17), rng.uniform(0.045, 0.075)
        j = len(V)
        V += [at - ahead * long, at + side * wide, at + ahead * long, at - side * wide]
        T += [(j, j + 1, j + 2), (j, j + 2, j + 3)]
        light = np.clip(0.42 + 0.5 * n[2] + 0.55 * at[2] + rng.uniform(-0.15, 0.15), 0, 1)
        c = deep + (base - deep) * min(1, light * 1.9) if light < 0.53 else base + (sunny - base) * (light - 0.53) * 2.0
        C += [c * 0.85, c, c * 1.12, c]
    m.add(Mesh(V, T, np.clip(C, 0, 1), np.full(len(V), 80.0)))
    for at, r in zip(lobes, size):
        heart = ball(at, (r * 0.84, r * 0.84, r * 0.5), 1)
        m.add(heart, "#1d4527", top="#3a6e30", sharp=88)
    m.tris, m.shaded = 1600, 0


def Fern(m, seed=0, fronds=9):
    """3 high, 7 across, with leaflets on every frond"""
    rng = np.random.default_rng(seed)
    for i in range(fronds):
        a = i * math.tau / fronds + rng.uniform(-0.25, 0.25)
        P_ = arc((0, 0, 0.1), a, rng.uniform(2.6, 3.7), rng.uniform(2.0, 3.0), rng.uniform(0.6, 1.5), 9)
        side = np.array((-math.sin(a), math.cos(a), 0))
        V, T = [], []
        for k in range(1, 9):
            w = 0.95 * math.sin(math.pi * (k / 9) ** 0.75) + 0.08
            way = P_[k] - P_[k - 1]
            for s in (-1, 1):
                j = len(V)
                V += [P_[k - 1], P_[k - 1] + way * 0.85, P_[k] + side * s * w + way * 0.5 - (0, 0, w * 0.25)]
                T += [(j, j + 1, j + 2)]
        c = paint(Mesh(V, T), FERN[0], low=FERN[2], top=FERN[1], sharp=80)
        m.add(c)
    m.tris, m.shaded = 400, 0


# ---- the foresters


def House(m, w=8, d=11, wall=4.2, rise=6.2, seed=0, porch=False):
    """Timber on a low wall of field stones, a steep roof of wooden shingles; the gable with the door looks to +Y"""
    rng = np.random.default_rng(seed)
    m.add(box((0, 0, 0.5), (w + 0.5, d + 0.5, 2.4), 0.15), "#8f8068", low=ROCK_LOW)
    for i in range(34):
        a = i / 34 * 2 * (w + d)
        x, y = (a - w / 2, d / 2) if a < w else (w / 2, d / 2 - (a - w)) if a < w + d else (w / 2 - (a - w - d), -d / 2) if a < 2 * w + d else (-w / 2, -d / 2 + (a - 2 * w - d))
        if abs(x) < 1.3 and y > 0 and i % 34 < 12:
            continue
        m.add(rock((x * 1.03, y * 1.03, rng.uniform(0.3, 1.2)), (rng.uniform(1.3, 1.9), rng.uniform(1.3, 1.9), rng.uniform(0.9, 1.3)), i, cuts=8, detail=1), ROCK, low=ROCK_LOW, top=ROCK_TOP, sharp=40)
    z0 = 1.7
    m.add(box((0, 0, z0 + wall / 2), (w - 0.3, d - 0.3, wall), 0), CLAY, low="#9b8762")
    top = z0 + wall
    for s in (-1, 1):  # gables of upright boards
        n = int(w / 0.9)
        for i in range(n):
            x = (i + 0.5) / n * w - w / 2
            high = rise * (1 - abs(x) / (w / 2)) - 0.1
            if high > 0.3:
                m.add(box((x, s * (d / 2 - 0.02), top + high / 2 - 0.1), (w / n * 0.93, 0.24, high), 0), (TIMBER, TIMBER_TOP, "#5f4631")[rng.integers(3)], patchy=0)
        for x in (-w / 2 + 0.2, -w * 0.2, w * 0.2, w / 2 - 0.2):
            m.add(box((x, s * d / 2, z0 + wall / 2), (0.55, 0.5, wall), 0), TIMBER_LOW, patchy=0)
        m.add(box((0, s * (d / 2 + 0.1), top), (w + 0.7, 0.6, 0.6), 0), TIMBER_LOW, patchy=0)
        for k in range(4):
            y = (k / 3 - 0.5) * (d - 0.5)
            m.add(box((s * w / 2, y, z0 + wall / 2), (0.45, 0.55, wall), 0), TIMBER_LOW, patchy=0)
        m.add(box((s * w / 2, 0, z0 + 0.2), (0.5, d, 0.45), 0), TIMBER_LOW, patchy=0)
        for y in (-0.22, 0.22):
            m.glow(box((s * (w / 2 - 0.06), y * d * 0.72, z0 + wall * 0.58), (0.3, 1.1, 1.4), 0), "#ffc66b")
            m.add(box((s * (w / 2 + 0.06), y * d * 0.72, z0 + wall * 0.58), (0.3, 0.14, 1.4), 0), TIMBER_LOW, patchy=0)
    # roof: rows of shingles, no two quite alike
    over, eave = 1.1, 1.25
    slope = math.hypot(w / 2, rise)
    down = np.array((w / 2, -rise)) / slope
    rows, along = 8, max(7, int((d + 2 * over) / 1.35))
    for s in (-1, 1):
        for i in range(rows):
            for k in range(along):
                y0 = (k / along - 0.5) * (d + 2 * over)
                y1 = ((k + 1) / along - 0.5) * (d + 2 * over)
                u0, u1 = i * (slope + eave) / rows - 0.25, (i + 1) * (slope + eave) / rows + rng.uniform(0.0, 0.35)
                sagged = lambda y: -0.35 * math.cos(y / (d + 2) * math.pi)
                flare = lambda u: 0.35 * max(0, u - slope * 0.75)
                up = 0.12 + rng.uniform(0, 0.1)
                pt = lambda u, y, lift: (s * (down[0] * u + rise / slope * lift), y, top + rise + 0.3 + down[1] * u + w / 2 / slope * lift + sagged(y) + flare(u))
                V = [pt(u0, y0, 0.05), pt(u0, y1, 0.05), pt(u1, y1 - 0.06, up + 0.28), pt(u1, y0 + 0.06, up + 0.28), pt(u1, y1 - 0.06, -0.1), pt(u1, y0 + 0.06, -0.1)]
                T = np.array([(0, 3, 2), (0, 2, 1), (3, 5, 4), (3, 4, 2)])
                c = SHINGLES[rng.integers(4)] if rng.random() > 0.13 + 0.12 * (s > 0) else MOSS_LOW
                m.add(Mesh(V, T if s < 0 else T[:, ::-1]), c, patchy=0, sharp=20)
    m.add(tube([(0, -d / 2 - over, top + rise + 0.45), (0, 0, top + rise + 0.05), (0, d / 2 + over, top + rise + 0.45)], 0.34, 5), TIMBER_LOW)
    for s in (-1, 1):
        for e in (-1, 1):  # barge boards that cross at the ridge
            a, b = np.array((-s * 0.7, e * (d / 2 + over), top + rise + 1.2)), np.array((s * (w / 2 + 0.9), e * (d / 2 + over), top - 0.9))
            m.add(tube([a, b], 0.25, 4), TIMBER_LOW, patchy=0)
    m.add(box((0, d / 2 + 0.12, z0 + 1.35), (1.8, 0.3, 3.1), 0), "#4b3423", patchy=0)
    m.add(box((0, d / 2 + 0.7, z0 - 0.6), (2.6, 1.6, 0.9), 0.1), ROCK, top=ROCK_TOP)
    m.glow(box((0, d / 2 + 0.16, top + rise * 0.36), (1.1, 0.24, 1.2), 0), "#ffc66b")
    m.glow(box((w * 0.32, d / 2 + 0.1, z0 + wall * 0.55), (1.0, 0.24, 1.2), 0), "#ffc66b")
    for i in range(6):  # chimney
        m.add(rock((-w * 0.24, -d * 0.22, top + rise * 0.35 + i * 1.05), (2.1 - 0.06 * i, 2.1 - 0.06 * i, 1.4), i + 60, cuts=8, detail=1), ROCK, top=ROCK_TOP, low=ROCK_LOW, sharp=35)
    m.chimney = (-w * 0.24, -d * 0.22, top + rise * 0.35 + 6)
    m.tris, m.shaded = 3000, 0.35


def log(m, at, r, long, turn=(0, 0, 0), seed=0):
    m.add(drum((0, 0, -long / 2), r, long, r * 0.94, sides=10, turn=(0, 0, 0)).moved(turn=(90, 0, 0)).moved(at, turn), WOOD, low=WOOD_LOW, top=WOOD_TOP, sharp=50, seed=seed)
    for s in (-1, 1):
        m.add(drum((0, 0, 0), r * 0.86, 0.1, sides=10).moved(turn=(90, 0, 0)).moved((0, s * long / 2 + (0.1 if s > 0 else 0), 0)).moved(at, turn), CUT, patchy=0.1)


def LogPile(m):
    """Six trunks 17 long along Y"""
    k = 0
    for row, n in enumerate((4, 3, 2)):
        for i in range(n):
            log(m, ((i - (n - 1) / 2) * 3.2, (k * 37 % 5 - 2) * 0.35, 1.5 + row * 2.75), 1.55 - 0.08 * (k % 3), 17, seed=k)
            k += 1
    for s in (-1, 1):
        for y in (-5, 5):
            m.add(tube([(s * 7, y, -0.5), (s * 6.8, y, 4)], 0.3, 5), TIMBER)
    m.tris, m.shaded = 900, 0.4


def SawPit(m):
    """The trunk lies on trestles over the pit, along Y; one man saws from above, one below"""
    m.add(box((0, 0, 0.12), (6, 15, 0.3), 0.1), "#2c2119")
    for s in (-1, 1):
        m.add(box((s * 3.1, 0, 0.35), (0.7, 16, 0.8), 0.1), TIMBER, top=TIMBER_TOP)
        for x in (-1, 1):
            m.add(tube([(x * 3.2, s * 6, 0), (x * 1.0, s * 6, 4.6)], 0.38, 5), TIMBER)
        m.add(box((0, s * 6, 4.2), (5, 0.7, 0.7), 0.1), TIMBER_LOW)
    log(m, (0, 0, 5.8), 1.4, 18)
    m.add(box((0, 1.5, 5.6), (0.12, 0.9, 6.5), 0), "#a9b0b0", patchy=0)
    for z in (2.4, 8.9):
        m.add(box((0, 1.5, z), (1.8, 0.3, 0.3), 0), TIMBER_TOP)
    for i in range(5):
        m.add(box((5.6, 0, 0.4 + i * 0.5), (2.6 - 0.2 * (i % 2), 13, 0.32), 0, (0, 0, i % 3 - 1)), CUT, top="#e8c78f")
    m.tris, m.shaded = 700, 0.4


def Kiln(m):
    """A charcoal burner's mound of turf, 13 wide"""
    dome = rough_(ball(r=(6.5, 6.5, 6), detail=3), 1.6, 0.5, 3)
    dome.V[:, 2] = np.maximum(dome.V[:, 2], -0.6)
    m.add(dome, "#4a3d30", top="#5c4e3a", low="#2c241d", moss=MOSS_LOW, mossy=0.8, tris=300)
    for i in range(9):
        a = i * math.tau / 9
        m.add(tube([(6.9 * math.cos(a), 6.9 * math.sin(a), 0), (4.6 * math.cos(a), 4.6 * math.sin(a), 4.4)], 0.25, 4), TIMBER)
    m.glow(ball((0, 6.1, 1.0), (0.8, 0.5, 0.6), 1), "#ff8a3c")
    m.tris = 420


def Villager(m, coat="#7d4a34", hood="#54634a", seed=0):
    """2.5 high, coat, belt and hood"""
    m.add(lathe([(0, 0.35), (0.48, 0.35), (0.42, 0.9), (0.36, 1.25), (0.42, 1.62), (0.2, 1.85), (0, 1.9)], sides=9), coat, patchy=0.05, sharp=60)
    m.add(ball((0, 0.02, 2.13), (0.27, 0.27, 0.31), 1), "#d9a883", sharp=80)
    m.add(lathe([(0, 1.7), (0.42, 1.72), (0.34, 2.1), (0.26, 2.42), (0, 2.55)], (0, -0.09, 0), 8), hood, sharp=70)
    for s in (-1, 1):
        m.add(tube([(s * 0.4, 0, 1.62), (s * 0.55, 0.2, 1.2), (s * 0.4, 0.55, 1.05)], [0.15, 0.14, 0.11], 5), coat)
        m.add(tube([(s * 0.2, 0, 0.5), (s * 0.2, 0.05, 0)], [0.16, 0.15], 5), "#3b2d22")
    m.tris = 260


def Bridge(m, long=62, wide=9):
    """Heavy timber on piers of stone, along Y from 0"""
    rng = np.random.default_rng(2)
    rise = lambda y: 1.2 + 3.2 * math.sin(math.pi * y / long)
    n = 46
    for i in range(n):
        y = (i + 0.5) / n * long
        m.add(box((rng.uniform(-0.2, 0.2), y, rise(y)), (wide, long / n * 0.92, 0.5), 0), (TIMBER_TOP, "#7d6247", "#957450")[rng.integers(3)], patchy=0)
    for s in (-1, 1):
        ys = np.linspace(0, long, 9)
        m.add(tube([(s * (wide / 2 - 0.7), y, rise(y) - 0.9) for y in ys], 0.75, 5), TIMBER_LOW)
        m.add(tube([(s * wide / 2, y, rise(y) + 3.2) for y in ys], 0.3, 5), TIMBER, top=TIMBER_TOP)
        for y in ys:
            m.add(box((s * wide / 2, y, rise(y) + 1.6), (0.5, 0.5, 3.8), 0.06), TIMBER, top=TIMBER_TOP)
        for y in (0, long):
            m.add(rock((s * (wide / 2 + 0.9), y, 1.6), (2.8, 2.8, 6.4), int(y) + 3 + s, cuts=14), ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS, mossy=0.7, tris=90, sharp=40)
    for y in (long * 0.33, long * 0.67):
        for k in range(5):
            m.add(rock((0, y, rise(y) - 2.6 - k * 3.2), (wide + 1 + k * 0.5, 5.6 + k * 0.4, 4.2), int(y) + k, cuts=14), ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_LOW, mossy=0.8, tris=90, sharp=40)
    m.tris, m.shaded = 2600, 0.35


def RedDeer(m, stag=True, graze=False):
    """A red deer, 1.9 at the shoulder"""
    fur, back, pale = "#8f5231", "#a8683f", "#d8b48c"
    head = (0, 2.35, 0.75) if graze else (0, 1.95, 2.95)
    neck = [(0, 0.95, 1.75), (0, 1.6, 1.45), (0, 2.1, 0.95)] if graze else [(0, 0.9, 1.8), (0, 1.4, 2.25), (0, 1.75, 2.85)]
    k = 1.25 if stag else 1
    skin = fused([ball((0, 0.55, 1.62), (0.4, 0.62, 0.5)), ball((0, -0.2, 1.6), (0.37, 0.85, 0.42)), ball((0, -0.85, 1.66), (0.38, 0.52, 0.47)), tube(curve(neck, 6), np.linspace(0.36 * k, 0.21 * k, 6), 8), ball(head, (0.19, 0.3, 0.21)), ball(np.array(head) + ((0, 0.26, -0.26) if graze else (0, 0.38, -0.1)), (0.11, 0.26, 0.12))], 0.07)
    body_ = paint(skin, fur, top=back, low="#8a4524", sharp=85, patchy=0.08)
    rump = np.clip((-skin.V[:, 1] - 1.08) * 6, 0, 1)
    body_.C = mix(body_.C, linear(pale), rump + np.clip(-skin.normals()[:, 2] - 0.55, 0, 1))
    m.add(body_, tris=360)
    for s in (-1, 1):
        for y, bend in ((0.72, 0.06), (-0.98, -0.2)):
            m.add(tube([(s * 0.22, y, 1.5), (s * 0.23, y + bend * 0.4, 1.0), (s * 0.22, y + bend, 0.72), (s * 0.22, y, 0)], [0.2, 0.12, 0.08, 0.075], 6), fur, low="#3a261b", sharp=80)
        h = np.array(head)
        m.add(leaf([h + (s * 0.12, -0.12, 0.14), h + (s * 0.34, -0.2, 0.25), h + (s * 0.5, -0.24, 0.27)], [0.04, 0.12, 0.01], 0.3, 0.03), fur)
        if stag:
            beam = curve([h + (s * 0.1, -0.1, 0.16), h + (s * 0.42, -0.42, 0.7), h + (s * 0.72, -0.35, 1.2), h + (s * 0.6, 0.0, 1.72)], 8)
            m.add(tube(beam, np.linspace(0.07, 0.03, 8), 5), "#c9ad84", low="#7b6146")
            for i, tip in ((1, (0.05, 0.42, 0.2)), (3, (0.12, 0.42, 0.2)), (5, (0.25, 0.22, 0.28)), (6, (0.3, -0.05, 0.25))):
                m.add(tube([beam[i], beam[i] + np.array(tip) * (s, 1, 1)], [0.045, 0.015], 4), "#d8c09a")
    m.tris, m.shaded = 900, 0.3


def Stone(m, seed=3):
    """A standing stone 9 high with one sign"""
    skin = rock((0, 0, 3.4), (4.6, 2.6, 12), seed, cuts=16)
    m.add(skin, ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS, mossy=0.6, tris=240, sharp=40)
    tree = BVHTree.FromPolygons(skin.V.tolist(), skin.T.tolist())
    carved(m, skin, tree, GROW, (0, 1.3, 5.2), (-1, 0, 0), (0, 0, 1), 1.6, 0.16)
    m.tris = 240


# ---- the picture


def material(name, glow=0.0, colour=None, alpha=1.0, rough=0.92):
    """As picture.vertex_material, with air that is warmer high up, where the sun comes in"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t, new = m.node_tree, m.node_tree.nodes.new
    s = t.nodes["Principled BSDF"]
    s.inputs["Roughness"].default_value, s.inputs["Specular IOR Level"].default_value = rough, 0.15 if rough > 0.5 else 0.5
    s.inputs["Alpha"].default_value = alpha
    if colour is None:
        a, o, x = new("ShaderNodeVertexColor"), new("ShaderNodeObjectInfo"), new("ShaderNodeMixRGB")
        a.layer_name, x.blend_type, x.inputs[0].default_value = "Col", "MULTIPLY", 1
        t.links.new(a.outputs[0], x.inputs[1])
        t.links.new(o.outputs["Color"], x.inputs[2])
        t.links.new(x.outputs[0], s.inputs["Base Color"])
        t.links.new(x.outputs[0], s.inputs["Emission Color"])
    else:
        s.inputs["Base Color"].default_value = s.inputs["Emission Color"].default_value = (*colour, 1)
    s.inputs["Emission Strength"].default_value = glow
    eye, share, air, mixed = new("ShaderNodeCameraData"), new("ShaderNodeMapRange"), new("ShaderNodeEmission"), new("ShaderNodeMixShader")
    share.inputs["From Min"].default_value, share.inputs["From Max"].default_value, share.inputs["To Max"].default_value = 190, HAZE, 0.05 if BARE else 0.93
    share.interpolation_type = "LINEAR"
    curve_ = new("ShaderNodeMath")
    curve_.operation, curve_.inputs[1].default_value = "POWER", 0.8
    geo, xyz, ramp = new("ShaderNodeNewGeometry"), new("ShaderNodeSeparateXYZ"), new("ShaderNodeMapRange")
    ramp.inputs["From Min"].default_value, ramp.inputs["From Max"].default_value = 0, 190
    tone = new("ShaderNodeMixRGB")
    tone.inputs[1].default_value, tone.inputs[2].default_value = (*linear("#8fb07a"), 1), (*linear("#efe6a4"), 1)
    for a, b in ((eye.outputs["View Distance"], share.inputs["Value"]), (share.outputs[0], curve_.inputs[0]), (curve_.outputs[0], mixed.inputs[0]), (geo.outputs["Position"], xyz.inputs[0]),
                 (xyz.outputs[2], ramp.inputs["Value"]), (ramp.outputs[0], tone.inputs[0]), (tone.outputs[0], air.inputs[0]), (s.outputs[0], mixed.inputs[1]), (air.outputs[0], mixed.inputs[2]),
                 (mixed.outputs[0], t.nodes["Material Output"].inputs[0])):
        t.links.new(a, b)
    return m


def veil(name, colour, strength, soft, additive=True):
    """Light or smoke in the air: thickest in the middle of its shape, faded by the shape's own colour (r)"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t, new = m.node_tree, m.node_tree.nodes.new
    t.nodes.remove(t.nodes["Principled BSDF"])
    side, power, a, times = new("ShaderNodeLayerWeight"), new("ShaderNodeMath"), new("ShaderNodeVertexColor"), new("ShaderNodeMath")
    inverse = new("ShaderNodeMath")
    inverse.operation, inverse.inputs[0].default_value = "SUBTRACT", 1
    side.inputs[0].default_value = 0.5
    power.operation, power.inputs[1].default_value, times.operation, a.layer_name = "POWER", soft, "MULTIPLY", "Col"
    front = new("ShaderNodeNewGeometry")
    show, once = new("ShaderNodeMath"), new("ShaderNodeMath")
    show.operation, show.inputs[0].default_value, once.operation = "SUBTRACT", 1, "MULTIPLY"
    L = t.links.new
    L(side.outputs["Facing"], inverse.inputs[1]); L(inverse.outputs[0], power.inputs[0]); L(power.outputs[0], times.inputs[0]); L(a.outputs[0], times.inputs[1])
    L(front.outputs["Backfacing"], show.inputs[1]); L(times.outputs[0], once.inputs[0]); L(show.outputs[0], once.inputs[1])
    clear, shine = new("ShaderNodeBsdfTransparent"), new("ShaderNodeEmission")
    shine.inputs[0].default_value = (*linear(colour), 1)
    if additive:
        gain, add = new("ShaderNodeMath"), new("ShaderNodeAddShader")
        gain.operation, gain.inputs[1].default_value = "MULTIPLY", strength
        L(once.outputs[0], gain.inputs[0]); L(gain.outputs[0], shine.inputs[1]); L(clear.outputs[0], add.inputs[0]); L(shine.outputs[0], add.inputs[1])
        L(add.outputs[0], t.nodes["Material Output"].inputs[0])
    else:
        gain, blend = new("ShaderNodeMath"), new("ShaderNodeMixShader")
        gain.operation, gain.inputs[1].default_value = "MULTIPLY", strength
        L(once.outputs[0], gain.inputs[0]); L(gain.outputs[0], blend.inputs[0]); L(clear.outputs[0], blend.inputs[1]); L(shine.outputs[0], blend.inputs[2])
        L(blend.outputs[0], t.nodes["Material Output"].inputs[0])
    return m


def smooth_(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def off(points, X, Y):
    """How far from a line of points"""
    best = np.full(np.shape(X), 1e9)
    for (ax, ay), (bx, by) in zip(points, points[1:]):
        t = np.clip(((X - ax) * (bx - ax) + (Y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2), 0, 1)
        best = np.minimum(best, np.hypot(X - ax - t * (bx - ax), Y - ay - t * (by - ay)))
    return best


ROAD = [[(1236, 1690), (1262, 1682), (1290, 1668), (1318, 1660), (1338, 1661)], [(1400, 1677), (1424, 1677), (1446, 1668), (1470, 1662), (1500, 1668), (1522, 1676)], [(1418, 1678), (1408, 1700), (1410, 1726), (1424, 1746), (1446, 1764)]]
HOUSES = [  # x, z, turn (degrees; 90 looks west), model
    (1425, 1650, 60, 0), (1446, 1640, 100, 1), (1408, 1652, 130, 2), (1429, 1726, 110, 2), (1398, 1722, 40, 0), (1404, 1744, 100, 1), (1448, 1726, 80, 0),
]


def main(out, size, samples, path):
    s = json.load(open(path))
    side, step = s["side"], s["step"]
    H = np.array(s["heights"], float).reshape(side, side)
    c, si = math.cos(math.radians(FACING)), math.sin(math.radians(FACING))

    def local(X, Z):  # the map in the giant's own axes
        dx, dy = X - GIANT[0], -(Z - GIANT[1])
        return c * dx + si * dy, -si * dx + c * dy

    def height(X, Z):
        X, Z = np.asarray(X, float), np.asarray(Z, float)
        h = map_coordinates(H, [np.ravel((Z - s["z"]) / step), np.ravel((X - s["x"]) / step)], order=1, mode="nearest").reshape(X.shape)
        lx, ly = local(X, Z)
        inside = smooth_((112 - np.abs(lx)) / 22) * smooth_((ly + 40) / 22) * smooth_((165 - ly) / 30)
        h = h * (1 - inside) + np.minimum(h, 1.5) * inside
        h = h + 58 * np.exp(-((lx / 120) ** 2) - ((ly + 125) / 62) ** 2) * smooth_((-22 - ly) / 30)
        h = h + 12.5 * np.exp(-(((X - 1294) / 15) ** 2) - ((Z - 1682) / 12) ** 2)  # a knoll for the deer
        near = smooth_((40 - np.hypot(X - EYE[0], Z - EYE[2])) / 25)  # the eye stands on a low bank
        return h * (1 - near) + np.minimum(h, EYE[1] - 9) * near

    P.vertex_material = material
    bpy.ops.wm.read_factory_settings(use_empty=True)
    solid, neon, lit = material("solid"), material("rune", 2.6), material("window", 1.6)
    known = {}

    def make(name, build, *args, **kw):
        if name not in known:
            m = Model(name)
            build(m, *args, **kw)
            pieces = m.finished()
            known[name] = [(P.data(n, *P.split(mesh), (neon if build in (RootedBody, Stone) else lit) if glows else solid, P.split.N), len(mesh.T)) for n, mesh, glows in pieces], m
            print(name, sum(k[1] for k in known[name][0]), flush=True)
        return known[name]

    def put(name, at, turn=0, size=1, tint=(1, 1, 1), shadow=True, tilt=0):
        for me, _ in known[name][0]:
            frame = Matrix.Translation(at) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(tilt), 4, "X") @ Matrix.Diagonal((*np.broadcast_to(size, 3), 1))
            o = P.place(me, frame, tint)
            o.visible_shadow = shadow

    def on(x, z, up=0.0):
        return Vector((x, -z, float(height(x, z)) + up))

    # the ground
    def ground(x0, x1, z0, z1, cell, sink=0.0):
        xs, zs = np.arange(x0, x1 + 0.1, cell), np.arange(z0, z1 + 0.1, cell)
        X, Z = np.meshgrid(xs, zs)
        h = height(X, Z)
        flat = np.c_[X.ravel(), Z.ravel(), np.zeros(X.size)]
        slow, quick = (_noise(flat, w, w).reshape(X.shape) for w in (37, 9))
        road = np.min([off(r, X, Z) for r in ROAD], axis=0) + quick * 2.2
        way = smooth_((6.2 - road) / 2.6)
        h = h + (quick * 1.3 + slow * 1.6) * (1 - way) * (h > -4) - way * 0.3 - sink
        slope = np.hypot(*np.gradient(h, cell))
        C = np.tile(linear("#4f8a34"), (X.size, 1)).reshape(*X.shape, 3)

        def over(text, share):
            nonlocal C
            C = C + (linear(text) - C) * np.clip(share, 0, 1)[..., None]

        over("#7aa83f", slow * 1.6 + 0.1)
        over("#2f6a30", quick * 1.3)
        over("#94703a", (-slow - 0.12) * 2.6 + quick * 0.5)  # last year's leaves
        over("#7d6b50", (slope - 0.95) * 2.2)
        over("#8c7a58", smooth_((-1.0 - h) / 3))
        over("#a5855a", way * (0.9 + 0.25 * quick))
        n, k = X.shape[1], X.shape[0]
        a = (np.arange(n - 1) + np.arange(k - 1)[:, None] * n).ravel()
        T = np.r_[np.c_[a, a + n, a + 1], np.c_[a + 1, a + n, a + n + 1]]
        P.place(P.data("ground", np.stack([X, -Z, h], -1).reshape(-1, 3), T, C.reshape(-1, 3), solid))

    ground(1200, 1640, 1500, 1880, 2.5)
    ground(700, 2100, 1000, 2300, 10, 2.2)
    bpy.ops.mesh.primitive_plane_add(size=1400, location=(1420, -1620, -4.5))
    bpy.context.object.data.materials.append(material("water", colour=linear("#2f6f62"), rough=0.12))

    # him
    _, body_ = make("RootedBody", RootedBody)
    _, head_ = make("RootedHead", RootedHead)
    foot = Vector((GIANT[0], -GIANT[1], 0))
    put("RootedBody", foot, FACING)
    make("RootedHands", RootedHands)
    put("RootedHands", foot, FACING)
    turned = Matrix.Translation(foot) @ Matrix.Rotation(math.radians(FACING), 4, "Z")
    neck = Matrix.Translation((0, 15, 118)) @ Matrix.Rotation(math.radians(8), 4, "Z") @ Matrix.Rotation(math.radians(5), 4, "Y") @ Matrix.Rotation(math.radians(-13), 4, "X") @ Matrix.Scale(1.2, 4)
    for me, _ in known["RootedHead"][0]:
        P.place(me, turned @ neck)
    make("RootsBody", RootedRoots, body_.skin, [
        ([(-52, 4, 108), (-62, 20, 92), (-74, 26, 66), (-92, 34, 44), (-100, 50, 26)], 4.6, 0.8), ([(-50, 8, 106), (-44, 26, 88), (-34, 32, 66), (-30, 34, 44)], 4.0, 0.6),
        ([(-60, 0, 106), (-82, 6, 84), (-98, 6, 56), (-104, 20, 36)], 4.0, 0.7), ([(-46, 6, 106), (-26, 24, 90), (-16, 32, 78), (-19, 34, 58)], 2.8, 0.5),
        ([(56, 4, 108), (70, 18, 90), (84, 30, 64), (78, 48, 58), (60, 72, 64)], 4.6, 0.8), ([(50, 8, 106), (42, 28, 84), (40, 34, 62), (30, 34, 40)], 4.0, 0.6),
        ([(60, 0, 106), (82, 4, 84), (96, 16, 58), (98, 26, 36)], 3.6, 0.7), ([(43, 38, 50), (44, 58, 64), (52, 84, 46), (52, 104, 22)], 3.4, 0.7), ([(36, 36, 48), (12, 42, 30), (-6, 40, 8)], 3.2, 0.8), ([(34, 34, 48), (0, 34, 42), (-38, 52, 42), (-52, 90, 32)], 3.2, 0.6)])
    put("RootsBody", foot, FACING)
    make("RootsHead", RootedRoots, head_.skin, [([(16, -8, 30), (21, 10, 22), (24, 14, 8), (21, 17, -8), (17, 14, -26)], 1.9, 0.4), ([(12, -6, 32), (7, 14, 27), (2, 24, 18)], 1.6, 0.4), ([(-12, -8, 30), (-20, 10, 20), (-26, 6, 2), (-22, 6, -18)], 1.8, 0.4)])
    for me, _ in known["RootsHead"][0]:
        P.place(me, turned @ neck)

    # the trees
    rng = np.random.default_rng(11)
    for i in range(3):
        make(f"Trunk{i}", Trunk, i + 1, feet=(7, 6, 8)[i])
        make(f"Tuft{i}", Tuft, i + 1)
    for i in range(3):
        make(f"Fern{i}", Fern, i, (9, 11, 8)[i])
    make("Shelves", Shelves)

    eye = np.array((EYE[0], EYE[2]), float)
    ahead = math.atan2(LOOK[2] - EYE[2], LOOK[0] - EYE[0])

    def tree(x, z, size, seed, base=None, tufts=11, low=0.42, tone=1.0, stout=1.0, spread=30, dark=True):
        at = on(x, z, -1) if base is None else Vector(base)
        put(f"Trunk{seed % 3}", at, seed * 77, (size * stout, size * stout, size), (tone,) * 3, shadow=dark)
        r = np.random.default_rng(seed)
        for i in range(tufts):
            t = low + (1.02 - low) * (i + 0.5) / tufts
            a = i * 2.4 + seed
            out_ = spread * size * (1.15 - 0.75 * max(0, t - 0.6) / 0.42) * r.uniform(0.6, 1.1)
            k = r.uniform(17, 26) * size
            put(f"Tuft{(i + seed) % 3}", at + Vector((math.cos(a) * out_, math.sin(a) * out_, 190 * size * t + 8 * size)), r.uniform(0, 360), (k, k, k * 0.8), (tone * r.uniform(0.85, 1.12),) * 3, shadow=False)

    # those that grow on him
    for (x, y, z), big, seed, low, stout in (((-56, -6, 100), 0.86, 4, 0.5, 1.0), ((57, -8, 100), 0.92, 6, 0.46, 1.05), ((43, 30, 50), 0.5, 5, 0.62, 1.1), ((-14, -44, 88), 0.95, 8, 0.44, 1.1), ((-88, 8, 52), 0.36, 9, 0.5, 1.1)):
        tree(0, 0, big, seed, turned @ Vector((x, y, z)), low=low, stout=stout, spread=26, tufts=10, dark=False)
    placed = [(1299, 1617), (1314, 1719)]
    tree(1299, 1617, 1.0, 21, tone=0.62, low=0.6)
    tree(1314, 1719, 0.95, 24, tone=0.62, low=0.6)
    for i in range(9000):
        x, z = rng.uniform(1230, 2000), rng.uniform(1230, 2150)
        d = math.hypot(x - eye[0], z - eye[1])
        a = math.degrees(math.atan2(z - eye[1], x - eye[0]) - ahead)
        lx, ly = local(x, z)
        h = float(height(x, z))
        if h < 0.5 or d < 60 or abs(a) > 42 or x > 1900:
            continue
        if (d < 335 and -24 < a < 25) or (abs(lx) < 128 and -34 < ly < 140) or min(off(r, x, z) for r in ROAD) < 16:
            continue
        gap = 30 if d < 420 else 42
        if any(math.hypot(x - q[0], z - q[1]) < gap for q in placed):
            continue
        placed.append((x, z))
        tree(x, z, rng.uniform(0.8, 1.12), 30 + len(placed), tufts=9 if d < 500 else 6, tone=rng.uniform(0.8, 1.0))
    print("trees", len(placed))
    # boughs that close the roof above the eye
    for i in range(60):
        left = i % 2
        x, y, z = 1306 + rng.uniform(-10, 14), rng.uniform(63, 82), rng.uniform(1596, 1630) if left else rng.uniform(1692, 1724)
        k = rng.uniform(6, 9)
        put(f"Tuft{i % 3}", (x, -z, y), i * 70, (k, k, k * 0.6), (0.5, 0.58, 0.5), shadow=False)

    # ferns, thick at the foot of trees and in front
    for i in range(1500):
        if i < 430:
            d, a = rng.uniform(30, 80), ahead + math.radians(rng.uniform(-40, 42))
            x, z = eye[0] + d * math.cos(a), eye[1] + d * math.sin(a)
        elif i < 1000:
            q = placed[rng.integers(min(len(placed), 26))]
            a, d = rng.uniform(0, 6.3), rng.uniform(9, 22)
            x, z = q[0] + d * math.cos(a), q[1] + d * math.sin(a)
        else:
            x, z = rng.uniform(1300, 1540), rng.uniform(1560, 1830)
        if float(height(x, z)) < 0 or min(off(r, x, z) for r in ROAD) < 8.5 or any(math.hypot(x - q[0], z - q[1]) < 9 for q in HOUSES):
            continue
        if math.hypot(x - 1291, z - 1682) < 15 or _noise([(x, z, 0)], 14, 3)[0] < -0.06:
            continue
        put(f"Fern{i % 3}", on(x, z, -0.2), rng.uniform(0, 360), rng.uniform(0.7, 1.35), (rng.uniform(0.75, 1.1),) * 3)
    put("Shelves", on(1299, 1617, 13) + Vector((-6.5, -5.6, 0)), 130, 1.0)
    put("Shelves", on(1314, 1719, 9) + Vector((-7.2, 4.6, 0)), 60, 1.0)

    # the village
    for i, how in enumerate(((8, 11, 4.0, 6.0), (9, 13, 4.4, 6.8), (7.4, 9.5, 3.8, 5.6))):
        make(f"House{i}", House, *how, seed=i)
    smoke = veil("smoke", "#dfe2d2", 0.2, 1.3, additive=False)

    def plume(at, tall=34, wide=1.0, sway=9):
        t = np.linspace(0, 1, 16)
        path_ = np.stack([-sway * t**1.4 + 1.5 * np.sin(t * 7), 5 * t + 1.2 * np.cos(t * 6), tall * t], -1) + np.array(at)
        mesh = tube(path_, wide * (0.8 + 5.5 * t), 14, close=False)
        fade = np.repeat(np.clip(t * 9, 0.3, 1) * (1 - t) ** 1.1, 14)
        o = P.place(P.data("smoke", mesh.V, mesh.T, np.repeat(fade[:, None], 3, 1), smoke, mesh.normals()))
        o.visible_shadow = False

    for i, (x, z, turn, kind) in enumerate(HOUSES):
        put(f"House{kind}", on(x, z, -0.3), turn, 1, (rng.uniform(0.92, 1.08),) * 3)
        if i in (0, 1, 3, 5):
            r = Matrix.Rotation(math.radians(turn), 3, "Z")
            plume(on(x, z, -0.3) + r @ Vector(known[f"House{kind}"][1].chimney), 30 + 5 * i, 0.8)
    for name, build in (("LogPile", LogPile), ("SawPit", SawPit), ("Kiln", Kiln), ("Stone", Stone), ("Stag", RedDeer)):
        make(name, build)
    make("Hind", RedDeer, False)
    make("Grazing", RedDeer, False, True)
    make("Bridge", Bridge)
    put("LogPile", on(1406, 1698), 62)
    put("LogPile", on(1392, 1704), 75, 0.9)
    put("SawPit", on(1408, 1664 - 26), 60)
    put("Kiln", on(1398, 1772), 90)
    plume(on(1398, 1772, 5), 60, 1.8, 16)
    a, b = on(1338, 1661), on(1400, 1677)
    put("Bridge", (a.x, a.y, 0.6), math.degrees(math.atan2(b.y - a.y, b.x - a.x)) - 90, (1, (b - a).length / 62, 1))
    put("Stone", on(1333, 1674), 100, 0.95)
    put("Stone", on(1468, 1676), 80, 1.3)
    for i, (coat, hood) in enumerate((("#8a4a33", "#4f5f45"), ("#4f6275", "#7a5a3c"), ("#8a6f3f", "#6a3d30"))):
        make(f"Villager{i}", Villager, coat, hood)
    for i, (x, z, up, turn) in enumerate(((1366, 1668, 4.4, -80), (1371, 1671, 4.4, 95), (1408, 1684, 0, 60), (1411, 1686, 0, 200), (1427, 1670, 0, -90), (1413, 1636, 6.9, 100), (1401, 1712, 0, 150), (1420, 1737, 0, 40), (1448, 1666, 0, -100), (1400, 1762, 0, 180))):
        put(f"Villager{i % 3}", on(x, z, up) if up != 4.4 else Vector((x, -z, 0.6 + 4.6)), turn, 1.1)

    # the clearing in his hand: grass, a birch-thin tree, two hinds
    palm = turned @ Vector((-107, 79, 27))
    dome = rough_(ball(r=1, detail=3), 0.5, 0.12, 2)
    dome.V[:, 2] = np.maximum(dome.V[:, 2], -0.2)
    mm = Model("Clearing")
    mm.add(dome.moved(size=(17, 14, 3)), "#6fae3a", top="#a5cf52", low=MOSS_LOW, tris=300, sharp=88)
    P.place(P.data("clearing", *P.split(mm.finished()[0][1]), solid, P.split.N), Matrix.Translation(palm) @ Matrix.Rotation(math.radians(FACING), 4, "Z"))
    put("Stone", palm + Vector((4, 5, 2)), 90, 0.9)
    tree(0, 0, 0.16, 14, palm + Vector((5, -6, 1.5)), low=0.5, stout=0.8, spread=34)
    put("Hind", palm + Vector((-6, -4, 2.2)), 30, 1.15)
    put("Grazing", palm + Vector((-6, 5, 2.2)), 150, 1.15)
    for k in range(16):
        aa = k * 2.4
        put(f"Fern{k % 3}", palm + Vector((math.cos(aa) * 12, math.sin(aa) * 13, 0.8)), k * 50, 0.8)

    # the deer in front, the golem
    for name, x, z, turn, k in (("Stag", 1294, 1679, 14, 1.35), ("Hind", 1291, 1685, 24, 1.25), ("Grazing", 1296, 1689, 5, 1.25)):
        put(name, on(x, z), turn, k)
    gx, gz = 1343, 1629
    P.golem(gx, float(height(gx, gz)) - 0.3, gz, 3.9, -78, solid)

    # light: the sun comes through holes in a roof that the eye doesn't see, and stands in the air as shafts
    sun = Vector(TO_SUN)
    P.SUN.update(colour=tuple(linear("#ffe3a6")), power=6.2, sky=("#eef0c8", "#b9d9cf"), air=AIR)
    P.light(size, samples)
    scene = bpy.context.scene
    scene.cycles.transparent_max_bounces = 40
    scene.world.node_tree.nodes["Background"].inputs[1].default_value = 1.05
    lamp = bpy.data.objects["sun"]
    lamp.rotation_euler = sun.to_track_quat("Z", "Y").to_euler()
    lamp.data.angle = math.radians(1.6)
    face, chest, hand = turned @ Vector((0, 24, 118)), turned @ Vector((-10, 28, 72)), palm
    pools = [(face, 36), (chest, 38), (on(1333, 1674, 5), 9), (hand, 21), (turned @ Vector((-60, 10, 92)), 20), (on(1420, 1672), 26), (on(1425, 1738), 20), (on(gx, gz, 14), 17), (on(1293, 1682, 2), 17), (on(1370, 1668), 13), (turned @ Vector((44, 70, 56)), 17), (on(1262, 1668), 8)]
    # one more beam, for his face alone
    spot = bpy.data.objects.new("spot", bpy.data.lights.new("spot", "SPOT"))
    spot.data.energy, spot.data.color, spot.data.spot_size, spot.data.spot_blend, spot.data.shadow_soft_size = 2.3e6, linear("#ffdf9c"), math.radians(26), 0.9, 4
    way = Vector((-0.62, -0.62, 0.42)).normalized()
    spot.location = face + way * 150
    spot.rotation_euler = way.to_track_quat("Z", "Y").to_euler()
    bpy.context.collection.objects.link(spot)
    top = 330.0
    holes = [((p + sun * ((top - p.z) / sun.z)), r) for p, r in pools]
    V, T = [], []
    for i in range(5200):
        x, y, r = rng.uniform(1000, 2000), rng.uniform(-2350, -1250), rng.uniform(9, 19)
        if any(math.hypot(x - q.x, (y - q.y)) < k + r * 0.6 for q, k in holes):
            continue
        k = len(V)
        V += [(x + r * math.cos(b), y + r * math.sin(b), top + i * 0.003) for b in np.arange(7) * math.tau / 7]
        T += [(k, k + j, k + j + 1) for j in range(1, 6)]
    roof = P.place(P.data("roof", V, T, np.zeros((len(V), 3)), solid))
    roof.visible_camera = roof.visible_diffuse = roof.visible_glossy = False
    ray = veil("ray", "#ffe6a2", 0.13, 1.7)

    beams = []

    def shaft(at, r, share, long=230):
        beams.append((Vector(at), r))
        t = np.linspace(-0.06, 1, 12)
        pts = [np.array(at) + TO_SUN * long * k for k in t]
        mesh = tube(pts, r * (1.12 - 0.35 * t), 18, close=False)
        fade = np.repeat(np.clip((t + 0.06) * 2.6, 0, 1) * np.clip((1 - t) * 3, 0, 1), 18) * share
        o = P.place(P.data("ray", mesh.V, mesh.T, np.repeat(fade[:, None], 3, 1), ray, mesh.normals()))
        o.visible_shadow = o.visible_diffuse = o.visible_glossy = False

    for at, r, share, *long in ((hand, 12, 1.2), (hand + Vector((-6, 20, 0)), 5, 1.0), (on(1424, 1676), 9, 1.0), (on(1436, 1650), 4, 1.0), (on(gx, gz), 7, 0.9), (on(1294, 1681), 5, 1.0), (on(1384, 1612), 6, 1.0, 95)):
        shaft(at, r, share, *long)
    mote = bpy.data.meshes.new("mote")
    b = ball(r=1, detail=1)
    mote.from_pydata(b.V.tolist(), [], b.T.tolist())
    mote.materials.append(P.vertex_material("mote", 2.4, tuple(linear("#fff0b8"))))
    for i in range(1500):
        d = rng.uniform(22, 190)
        a = ahead + math.radians(rng.uniform(-30, 31))
        x, z = eye[0] + d * math.cos(a), eye[1] + d * math.sin(a)
        at = Vector((x, -z, max(float(height(x, z)), 0) + rng.uniform(2, 14 + d * 0.3)))
        if all((at - q - sun * (at - q).dot(sun)).length > 0.8 * k for q, k in beams):
            continue
        o = P.place(mote, Matrix.Translation(at) @ Matrix.Scale((0.0009 * d + 0.02) * rng.uniform(0.5, 1.3), 4))
        o.visible_shadow = False

    P.camera((EYE[0], -EYE[2], EYE[1]), (LOOK[0], -LOOK[2], LOOK[1]), FOV)
    print("ground under the eye", float(height(EYE[0], EYE[2])))
    if BARE:
        look = turned @ Vector((-8, 10, 78))
        for o in list(bpy.data.objects):
            if o.type == "MESH" and any(w in o.data.name for w in ("roof", "ray", "Tuft", "Trunk", "smoke")):
                bpy.data.objects.remove(o)
        P.camera(look + (turned.to_3x3() @ Vector((-30, 250, 10))), look, 48)
    if "CROP" in os.environ:  # part of the picture: left, right, bottom, top from 0 to 1
        q = scene.render
        q.use_border = q.use_crop_to_border = True
        q.border_min_x, q.border_max_x, q.border_min_y, q.border_max_y = (float(v) for v in os.environ["CROP"].split(","))
    P.shoot(out)


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if a != "--bare"]
    opt = {"--size": "1600x900", "--samples": "24", "--world": "/tmp/eld/a.json"}
    out = "/mnt/project-files/overworld/plan/6-elderwood.jpg"
    while args:
        a = args.pop(0)
        if a in opt:
            opt[a] = args.pop(0)
        else:
            out = a
    main(out, tuple(int(v) for v in opt["--size"].split("x")), int(opt["--samples"]), opt["--world"])
