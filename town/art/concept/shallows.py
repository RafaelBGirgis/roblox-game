"""Concept picture of the Coral Shallows: the Wader, a giant who walked into the sea and stopped, and the fishing village in his lee.

    HAMLETS=0 lune run tests/preview/world_view.luau /tmp/wader.json 1000 2640 640 Shallows
    /tmp/bv/bin/python art/concept/shallows.py /tmp/wader.json out.jpg [--size 1600x900] [--samples 24]

Models are functions as in art/world: foot at 0, 0, 0, looking along +Y. On the map they stand at the game's x, z.
"""
import json, math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "kit"), os.path.join(HERE, "..", "world")]
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import picture as P
from model import *
from model import _noise
from nature import Grass, foliage
from rest import cushion, fitted, lump
from shallows import mix
from shallowsfolk import loft

SEA = -6.0
RUNE = "#7fe6f2"
WOOD, GREY, DARK, PLANK = "#a07f5c", "#b8aa90", "#5e4935", "#b09a78"
REED, REED_TOP, REED_LOW = "#b08e52", "#d3b678", "#79603a"
OLIVE = ("#5f7f3a", "#a5b45a", "#33502f")

# ---- the Wader. 0 is the water line; he looks along +Y, his right hand (+X) lies on the water


def hit(tree, start, way):
    p, n, _, _ = tree.ray_cast(Vector(start), Vector(way))
    return None if p is None else (np.array(p), np.array(n))


def carve(m, tree, strokes, at, way, right, up, size, r):
    """Strokes of a rune (in -1..1) cast along `way` on the skin, glowing"""
    at, way, right, up = (np.array(v, float) for v in (at, way, right, up))
    for line in strokes:
        line = np.array(line, float)
        dense = np.concatenate([np.linspace(a, b, 5)[: 5 if k == len(line) - 2 else 4] for k, (a, b) in enumerate(zip(line, line[1:]))])
        got = [hit(tree, at + right * u * size + up * v * size - way * 60, way) for u, v in dense]
        got = [g[0] + g[1] * r * 0.25 for g in got if g]
        if len(got) > 1:
            m.glow(tube(got, r, 4), RUNE)


RUNES = [
    [[(0, -1), (0, 1)], [(0, 0.9), (0.6, 0.3), (0, -0.2)]],
    [[(-0.5, -1), (-0.5, 1), (0.5, 0.2), (0.5, -1)]],
    [[(0, -1), (0, 1)], [(-0.6, 0.4), (0, 1), (0.6, 0.4)]],
    [[(-0.5, -1), (0.5, 1)], [(-0.5, 1), (0.5, -1)]],
    [[(0, -1), (0, 1)], [(0, 0.8), (0.6, 0.45)], [(0, 0.2), (0.6, -0.15)]],
]


def head():
    """His head, its middle at 0, looking along +Y: asleep on his feet"""
    h = Model("head")
    fitted(h, [rock((0, -4, 4), (37, 36, 42), 1, cuts=20), rock((0, -2, 17), (39, 35, 15), 2), rock((0, 2, -14), (26, 26, 14), 6)], 1.1, 11, each=24, core=200, seed=5, gap=0.03, deep=0.1, joint="#6d7548", mossy=0.72)
    brow = curve([(-16.5, 9, 5), (-11, 15.5, 7.4), (-4.5, 18.6, 8.2), (0, 18.2, 7.4), (4.5, 18.6, 8.2), (11, 15.5, 7.4), (16.5, 9, 5)], 17)
    face = [
        rock((0, 8, -1), (31, 21, 34), 3, rough=0.02), rock((0, 9.5, -14), (23, 17, 13), 4, rough=0.02), ball((0, 14.6, -18), (7.5, 4.2, 4), 2),
        tube(brow, np.interp(np.arange(17), (0, 4, 8, 12, 16), (1.8, 3.1, 2.6, 3.1, 1.8)), 9),
        tube([(0, 16, 8), (0, 19.6, 2), (0, 22.4, -4), (0, 18.5, -6.4)], [2.3, 2.5, 3.1, 2.4], 9),
        ball((-2.9, 19.2, -4.8), (2.2, 2.6, 2.0), 2), ball((2.9, 19.2, -4.8), (2.2, 2.6, 2.0), 2),
        ball((0, 18.2, -10.9), (6.0, 2.4, 1.25), 2), ball((0, 17.9, -13.5), (5.0, 2.4, 1.5), 2),
    ]
    for s in (-1, 1):
        face += [ball((s * 10, 13.6, -4.4), (5.2, 4.6, 4.4), 2)]
    h.add(fused(face, 0.6, 3), ROCK, tris=1100, top=ROCK_TOP, low=ROCK_LOW, sharp=42)
    for s in (-1, 1):
        # the closed eye: a lid under the brow, its lashes one long dark line that sinks in the middle
        middle, r = np.array((s * 7.7, 14.8, 1.6)), np.array((5.0, 4.0, 3.9))
        h.add(ball(middle, r, 3), ROCK, tris=100, top=ROCK_TOP, low=ROCK_LOW, sharp=88, patchy=0.05)
        a = np.radians(np.linspace(-70, 70, 9))
        drop = np.radians(-36 + 14 * (a / a[-1]) ** 2)
        lash = middle + r * np.stack([np.sin(a) * np.cos(drop), np.cos(a) * np.cos(drop), np.sin(drop)], -1) * 1.02
        h.add(tube(lash, [0.2, 0.4, 0.5, 0.55, 0.55, 0.55, 0.5, 0.4, 0.2], 4), CRACK, tris=60, patchy=0, sharp=88)
        lump(h, (s * 19, -2, 0), (5, 10, 13), 11 + s, 60)
        mouth = [(s * 5.6, 18.0, -12.4), (s * 3, 19.8, -12.2), (0, 20.2, -12.2)]
        h.add(tube(curve(mouth, 5), [0.15, 0.35, 0.45, 0.45, 0.45], 4), CRACK, patchy=0, sharp=88)
    lump(h, (0, 11, 14), (28, 13, 13), 40, 110, (-18, 0, 0), mossy=2)
    cushion(h, (-2, -6, 22), (14, 13, 3.6), 4, tris=160)
    return h


def Wader(m):
    body = [
        rock((0, -4, 14), (90, 60, 104), 1, cuts=20),
        rock((4, -4, -6), (112, 76, 58), 21, cuts=18),
        rock((0, -7, 50), (100, 50, 46), 2, cuts=18),
        rock((0, 3, 76), (32, 32, 34), 3),  # neck
        rock((51, -3, 54), (44, 46, 42), 4, cuts=18),
        rock((-51, -3, 54), (44, 46, 42), 5, cuts=18),
        # the right arm reaches out and rests on the water
        rock((61, 16, 43), (32, 50, 32), 6, (0) or 16).moved((0, 0, 0)),
        rock((66, 40, 32), (31, 34, 30), 7),
        rock((65, 60, 20), (27, 40, 24), 8).moved((0, 0, 0)),
        rock((62, 78, 9), (24, 26, 18), 9),
        # the left one hangs into the sea
        rock((-62, 6, 28), (32, 38, 50), 10),
        rock((-64, 14, -4), (30, 34, 50), 11),
    ]
    skin = fitted(m, body, 1.7, 13, each=26, core=900, seed=3, gap=0.03, deep=0.1, bulge=0.035, joint="#6d7548", mossy=0.72)
    # the hand: a broad back and four fingers that lie on the water, the thumb apart
    fitted(m, [rock((61, 93, 4), (29, 28, 11), 12)], 1.0, 9, each=20, core=60, seed=4)
    for i, (x, long, turn) in enumerate(((50.5, 21, 7), (57.5, 25, 2), (65, 24, -4), (72, 19, -10))):
        a = math.radians(turn)
        for k, (t, h) in enumerate(((4, 3.6), (4 + long * 0.5, 2.2))):
            lump(m, (x - math.sin(a) * t, 104 + math.cos(a) * t, h), (7.2 - k * 0.8, long * 0.58, 7 - k), 20 + i * 2 + k, 60, (-8 - k * 6, 0, turn), mossy=0.9)
    lump(m, (45, 90, 2.5), (8, 20, 7), 31, 60, (-6, 0, 30), mossy=0.9)
    h = head()  # bowed a little, turned a little to the land
    for part in h.parts:
        m.parts.append(part.moved((2, 12, 92), (-12, 0, -34)))
    for part in m.parts:  # the moss is older and calmer than a golem's
        green = np.clip((part.C[:, 1] - part.C[:, 0] * 1.02) / 0.12, 0, 1)
        part.C = mix(part.C, linear("#93a24a") * (0.75 + 0.5 * np.clip(part.normals()[:, 2:], 0, 1)), green * 0.8)
    # what the tides left: a dark wet foot, weed, then a pale line of barnacles
    for part in m.parts:
        z = part.V[:, 2] + _noise(part.V, 9, 2) * 3.4
        fine_ = _noise(part.V, 2.6, 4)
        part.C = mix(part.C, linear("#cfc6ae"), np.exp(-(((z - 19) / 2.4) ** 2)) * 0.7)
        part.C = mix(part.C, linear("#71775a"), np.clip((16.5 - z) / 3, 0, 1) * 0.75)
        part.C = mix(part.C, linear("#3c4a3a"), np.clip((8 - z) / 4, 0, 1) * 0.72)
        part.C = mix(part.C, linear("#e6dfca"), ((fine_ > 0.22) & (z > 5) & (z < 18)) * 0.75)
    whole = merged(*[Mesh(p.V, p.T) for p in m.parts])
    tree = BVHTree.FromPolygons(whole.V.tolist(), whole.T.tolist())
    # barnacles in clusters on the side of the land
    rng = np.random.default_rng(5)
    for _ in range(46):
        y, z = rng.uniform(-24, 70), abs(rng.normal(9, 4)) + 1
        g = hit(tree, (140, y, z), (-1, -0.0, 0))
        if g:
            m.add(ball(g[0], rng.uniform(0.5, 1.1), 1), "#c2b89f", patchy=0.2, seed=3)
    for i, (y, z) in enumerate(((-8, 60), (-3, 47), (9, 40))):
        carve(m, tree, RUNES[i], (80, y, z), (-1, 0, 0), (0, 1, 0), (0, 0, 1), 4.6, 0.55)
    carve(m, tree, RUNES[4], (0, 40, 97 + 14), (0, -1, 0), (-1, 0, 0), (0, 0, 1), 3.2, 0.5)
    for i, (x, z) in enumerate(((17, 46), (2, 42), (-14, 45))):
        carve(m, tree, RUNES[(i + 1) % 5], (x, 60, z), (0, -1, 0), (-1, 0, 0), (0, 0, 1), 6, 0.62)
    m.tree = tree
    m.reach = 26
    m.tris = 9000


def Flagstone(m):
    """One slab of the giants' old causeway, 17 across, its top at 0"""
    m.add(lighter(rock((0, 0, -2.4), (17, 13, 5), 3, cuts=22, detail=3, rough=0.02), 130), "#a99b80", top="#cfc0a0", low="#5d6450", sharp=40)
    m.tris = 130


def Runestone(m):
    """A standing stone beside the causeway, 13 high"""
    s = rock((0, 0, 5.5), (5, 3.6, 16), 8, cuts=20, rough=0.02)
    m.add(s, ROCK, tris=150, top=ROCK_TOP, low="#5d6450", moss=MOSS, sharp=40)
    tree = BVHTree.FromPolygons(s.V.tolist(), s.T.tolist())
    for i, z in enumerate((9.6, 6.2)):
        carve(m, tree, RUNES[i + 2], (0, 0, z), (0, -1, 0), (-1, 0, 0), (0, 0, 1), 1.2, 0.16)


# ---- the village


def boards(m, a, b, z0, z1, rng, out, colour=GREY, top=None):
    """Upright boards from a to b (x, y), their feet at z0; z1: height, or a function of the way along (0..1)"""
    a, b = np.array(a, float), np.array(b, float)
    long = np.linalg.norm(b - a)
    way, n = (b - a) / long, max(3, int(long / 0.95))
    turn = math.degrees(math.atan2(way[1], way[0]))
    for i in range(n):
        t = (i + 0.5) / n
        high = z1(t) if callable(z1) else z1
        at = a + way * long * t + np.array(out) * rng.uniform(0, 0.12)
        shade_ = rng.uniform(0.8, 1.12)
        k = box((*at, (z0 + high) / 2), (long / n * 0.95, 0.3, high - z0), 0, (0, 0, turn))
        k = paint(k, colour if rng.random() < 0.7 else WOOD, low="#776a55", patchy=0.2, seed=i, sharp=25)
        k.C *= shade_
        m.parts.append(k)


def thatch(long, half, rise, eave, seed, courses=5, along=9):
    """One side of a reed roof: courses that lie over one another with a ragged edge. The ridge at y = 0, z = rise."""
    rng = np.random.default_rng(seed)
    down = np.array((half + eave, -(rise * (half + eave) / half)))
    slope = np.linalg.norm(down)
    way, out = down / slope, np.array((-down[1], down[0])) / slope
    parts = []
    for c in range(courses):
        t0, t1 = c / courses * slope, (c + 1.12) / courses * slope
        x = np.linspace(-long / 2, long / 2, along + 1)
        rag = rng.uniform(-0.28, 0.3, along + 1)
        thick = rng.uniform(0.5, 0.62)
        V, T = [], []
        for i in range(along + 1):
            sag = -0.55 * (1 - (2 * x[i] / long) ** 2)
            for t, h in ((t0, 0.02), (t0, 0.36), (t1 + rag[i], thick + 0.2), (t1 + rag[i] * 0.4, 0.0)):
                p = way * t + out * h
                V.append((x[i], p[0], rise + p[1] + sag))
        for i in range(along):
            for k in range(4):
                a, b = i * 4 + k, i * 4 + (k + 1) % 4
                T += [(a, a + 4, b + 4), (a, b + 4, b)]
        for i, turned in ((0, 0), (along * 4, 1)):
            f = [(i, i + 1, i + 2), (i, i + 2, i + 3)]
            T += [t[::-1] for t in f] if turned else f
        k = paint(Mesh(V, T), REED, top=REED_TOP, low=REED_LOW, patchy=0.3, seed=seed + c, sharp=35)
        k.C *= rng.uniform(0.88, 1.08) * (0.86 + 0.05 * c)
        parts.append(k)
    return merged(*parts)


def cottage(m, long, deep, wall, rise, seed, lean=False):
    """Stone feet, driftwood boards, a steep reed roof. The door looks to +Y"""
    rng = np.random.default_rng(seed)
    x, y, foot = long / 2, deep / 2, 1.9
    # stones laid along the foot
    for a, b in (((-x, y), (x, y)), ((x, y), (x, -y)), ((x, -y), (-x, -y)), ((-x, -y), (-x, y))):
        a, b = np.array(a), np.array(b)
        n = int(np.linalg.norm(b - a) / 1.7)
        turn = math.degrees(math.atan2(*(b - a)[::-1]))
        for row in range(2):
            for i in range(n + row):
                p = a + (b - a) * (i + 0.5 - row * 0.5) / n
                k = paint(box((*p, row * 1.0 + 0.3), (1.75, 1.0, 1.1), 0.16, (0, rng.uniform(-3, 3), turn + rng.uniform(-5, 5))), "#a99c84", top="#c8bb9d", low="#7c725c", patchy=0.2, sharp=30)
                k.C *= rng.uniform(0.82, 1.1)
                m.parts.append(k)
    m.add(box((0, 0, (foot + wall) / 2), (long - 0.5, deep - 0.5, wall - foot), 0), DARK, patchy=0)
    boards(m, (-x, y), (x, y), foot, wall, rng, (0, 1))
    boards(m, (-x, -y), (x, -y), foot, wall, rng, (0, -1))
    for s in (-1, 1):
        boards(m, (s * x, -y), (s * x, y), foot, lambda t: wall + rise * (1 - abs(2 * t - 1)) * 0.96, rng, (s, 0))
        for t in (-1, 1):
            m.add(box((s * x, t * y, (wall + foot) / 2), (0.7, 0.7, wall - foot + 0.4), 0), DARK, patchy=0.2)
        m.add(tube([(s * (x + 0.25), -y - 0.7, wall - 0.7), (s * (x + 0.25), 0, wall + rise - 0.1)], 0.3, 4), WOOD)
        m.add(tube([(s * (x + 0.25), y + 0.7, wall - 0.7), (s * (x + 0.25), 0, wall + rise - 0.1)], 0.3, 4), WOOD)
        m.add(box((s * (x + 0.2), 0, wall), (0.4, deep + 0.4, 0.5), 0), WOOD)
        window(m, (s * (x + 0.28), rng.uniform(-0.8, 0.8), wall - 2.0), 90)
        window(m, (s * (x + 0.28), 0, wall + rise * 0.36), 90, 0.75)
    roof = thatch(long + 2.4, y, rise, 1.5, seed)
    for s in (0, 180):
        m.parts.append(roof.moved((0, 0, wall + 0.1), (0, 0, s)))
    ridge = [(u * (x + 1.35), 0, wall + rise + 0.45 - 0.55 * (1 - u * u)) for u in np.linspace(-1, 1, 7)]
    m.add(tube(ridge, 0.6, 6), REED_LOW, top=REED, patchy=0.3)
    # door, 3 high, with a stone step
    dx = rng.choice((-0.22, 0.2)) * long
    m.add(box((dx, y + 0.3, 1.9), (1.9, 0.3, 3.1), 0), "#5f4a34", patchy=0.2)
    for s in (-1, 1):
        m.add(box((dx + s * 1.1, y + 0.36, 1.95), (0.32, 0.4, 3.4), 0), DARK)
    m.add(box((dx, y + 0.38, 3.65), (2.8, 0.45, 0.4), 0), DARK)
    m.add(box((dx, y + 1.2, 0.1), (2.8, 1.6, 0.5), 0.12), "#b5a88c")
    for u in ((dx + 0.42 * long), (dx - 0.42 * long)):
        if abs(u) < x - 1:
            window(m, (u, y + 0.3, wall - 1.9), 0)
    # chimney of beach stones
    cx = -np.sign(dx) * long * 0.26
    for i in range(6):
        m.add(box((cx, -0.4, wall + rise * 0.55 + i * 0.95), (1.9 - 0.04 * i, 1.9 - 0.04 * i, 0.9), 0.14, (0, 0, rng.uniform(-6, 6))), "#a99c84" if i % 2 else "#93876f", top="#c8bb9d", patchy=0.2)
    m.chimney = (cx, -0.4, wall + rise * 0.55 + 5.6)
    m.tris = 9999
    m.shaded = 0.5


def window(m, at, turn, size=1.0):
    r = rotation(0, 0, turn)
    put = lambda p: np.array(at) + r @ np.array(p, float) * (1 if turn == 0 else 1)
    m.glow(box(at, (1.25 * size, 0.12, 1.35 * size), 0, (0, 0, turn)), "#ffc46a")
    for p, s in (((0, 0, 0.75 * size), (1.8 * size, 0.34, 0.26)), ((0, 0, -0.75 * size), (1.8 * size, 0.44, 0.26)), ((0.72 * size, 0, 0), (0.26, 0.34, 1.5 * size)), ((-0.72 * size, 0, 0), (0.26, 0.34, 1.5 * size)), ((0, 0, 0), (0.14, 0.26, 1.4 * size))):
        m.add(box(put(p), s, 0, (0, 0, turn)), DARK, patchy=0.1)


def House(m):
    cottage(m, 13, 9, 5.2, 6.6, 1)


def House2(m):
    cottage(m, 11, 8.4, 5.6, 6.2, 2)


def House3(m):
    cottage(m, 16, 9.6, 5.4, 7.2, 3)


def Beacon(m):
    """The fire tower at the end of the mole: 30 high, round, of sea stones, an iron basket under open sky"""
    fitted(m, [lathe([(0, -3), (6.6, -3), (5.7, 4), (4.7, 14), (4.2, 21), (0, 21)], sides=20)], 0.55, 2.7, each=14, core=200, seed=2, gap=0.05, deep=0.12, mossy=0.9, joint="#7d735c")
    m.add(drum((0, 0, 20.6), 5.5, 0.9, 5.7, sides=12), "#8b7d64", top="#c8bb9d")
    for i in range(12):
        a = i * math.pi / 6
        m.add(box((5.1 * math.cos(a), 5.1 * math.sin(a), 22.2), (1.4, 1.0, 1.6), 0.15, (0, 0, math.degrees(a) + 90)), ROCK, top=ROCK_TOP, patchy=0.2, seed=i)
    for i in range(8):
        a = i * math.pi / 4
        m.add(tube([(0.9 * math.cos(a), 0.9 * math.sin(a), 23), (2.2 * math.cos(a), 2.2 * math.sin(a), 26)], 0.14, 4), "#3a332c")
    m.add(drum((0, 0, 21.4), 0.8, 2, 0.9, sides=6), "#3a332c")
    for i in range(5):
        a = i * 1.26
        m.add(tube([(-1.5 * math.cos(a), -1.5 * math.sin(a), 24), (1.4 * math.cos(a + 0.5), 1.4 * math.sin(a + 0.5), 25.6)], 0.32, 5), "#5a3d28")
    for i, (r, h, c) in enumerate(((1.7, 5.0, "#ff8a2c"), (1.15, 4.1, "#ffbe4a"), (1.1, 3.4, "#ff8a2c"), (0.9, 3.2, "#ffd878"))):
        a = i * 2.1
        m.glow(lathe([(0, 0), (r, h * 0.22), (r * 0.62, h * 0.55), (0, h)], (0.6 * math.cos(a) * (i > 0), 0.6 * math.sin(a) * (i > 0), 24.4), 7, (8 * math.sin(a), 8 * math.cos(a), 0)), c)
    m.add(box((0, 5.9, 1.5), (2.2, 1.2, 3.4), 0.1), DARK)
    m.tris = 9999


def Quay(m):
    """24 of harbour wall along X, the water at +Y; its top at 0, 13 deep"""
    fitted(m, [box((0, 0, -6.5), (25, 5, 13), 0.6)], 0.6, 3.4, each=14, core=60, seed=7, gap=0.05, deep=0.12, mossy=2, joint="#6d6650")
    for part in m.parts:
        part.C = mix(part.C, linear("#4d5a45"), np.clip((-5.5 - part.V[:, 2] + _noise(part.V, 2, 3)) / 2, 0, 1) * 0.7)
    m.tris = 1600


def Boat(m, mast=True, seed=0):
    """A clinker-built boat, 15 from stem to stern: strakes that lie over one another. The water at 0.9."""
    n, rows = 9, 5
    ys = np.linspace(-1, 1, n)

    def at(u, t):  # along the boat, up the side
        wide = 2.5 * (1 - abs(u) ** 2.4) ** 0.8
        up = 2.3 + 1.5 * abs(u) ** 2.6
        s = math.sin(t * math.pi / 2) ** 0.7
        return np.array((wide * s, u * (6.6 + 0.9 * t), 0.1 + up * t**1.5 + 0.7 * abs(u) ** 4 * (1 - t)))

    for side in (-1, 1):
        for k in range(rows):
            V, T = [], []
            for u in ys:
                a, b = at(u, k / rows), at(u, (k + 1.12) / rows)
                a, b = a + (0.17, 0, -0.02), b + (0.0, 0, 0)
                if abs(u) == 1:
                    a[0] = b[0] = 0
                V += [a, b, b - (0.18, 0, 0), a - (0.2, 0, 0)]
            for i in range(n - 1):
                for c in range(4):
                    p, q = i * 4 + c, i * 4 + (c + 1) % 4
                    T += [(p, p + 4, q + 4), (p, q + 4, q)] if side < 0 else [(p, q + 4, p + 4), (p, q, q + 4)]
            V = np.array(V)
            V[:, 0] *= side
            board = paint(Mesh(V, T), "#a07850" if k < rows - 1 else "#54808a", low="#5b4330", patchy=0.2, seed=k, sharp=30)
            board.C *= 0.86 + 0.07 * (k % 3)
            m.parts.append(board)
    for s in (-1, 1):
        m.add(tube([(0, s * 5.8, 0.2), (0, s * 7.2, 1.8), (0, s * 7.7, 4.0), (0, s * 7.75, 5.0)], [0.25, 0.3, 0.27, 0.22], 5), DARK)
    for y in (-3.4, 0, 3.2):
        m.add(box((0, y, 1.75), (4.2, 0.9, 0.18), 0), PLANK, patchy=0.2)
    m.add(box((0, 0, 0.8), (2.8, 9, 0.15), 0), "#5b4330")
    if mast:
        m.add(tube([(0, 0.6, 0.6), (0, 0.4, 13)], [0.26, 0.15], 6), WOOD)
        yard = [(-4.4, 0.75, 9.6), (4.2, 0.75, 11.4)]
        m.add(tube(yard, 0.15, 5), WOOD)
        a, b = map(np.array, yard)
        roll = curve([a + (0, 0, -0.35), (a + b) / 2 + (0, 0.2, -0.75), b + (0, 0, -0.35)], 9)
        m.add(tube(roll, [0.2, 0.55, 0.42, 0.62, 0.45, 0.6, 0.42, 0.5, 0.2], 6), "#d9c7a0", low="#a88f68", patchy=0.2)
        for y in (7.4, -7.4):
            m.add(tube([(0, 0.4, 12.6), (0, y, 4.4)], 0.05, 3), DARK, patchy=0)
    m.tris = 9999


def Rowboat(m):
    Boat(m, False)


def Nets(m):
    """Nets hung up to dry on poles: 18 long along X, 6 high"""
    rng = np.random.default_rng(4)
    xs = (-9, -3, 3, 9)
    for x in xs:
        m.add(tube([(x, 0, -0.5), (x + rng.uniform(-0.3, 0.3), 0, 6.4)], [0.26, 0.18], 5), GREY, low=DARK)
    m.add(tube([(-9.6, 0, 6.1), (0, 0, 5.9), (9.6, 0, 6.1)], 0.15, 4), GREY)
    for i in range(3):
        a, b = xs[i] + 0.25, xs[i + 1] - 0.25
        low = lambda u: 1.4 + 0.9 * math.sin(u * 5 + i * 2)
        top = lambda u: 6.0 - 0.9 * math.sin(u * math.pi)
        spot = lambda u, v: (a + (b - a) * u, 0.5 * math.sin(v * 2.4) + 0.2, top(u) + (low(u) - top(u)) * v)
        colour = ("#7a5a3c", "#5f7468", "#7a5a3c")[i]
        for k in range(-6, 9):
            for s in (1, -1):
                pts = [(u, v) for v in np.linspace(0, 1, 7) for u in [k / 8 + v * 0.75 if s > 0 else 1 - k / 8 - v * 0.75] if 0 <= u <= 1]
                if len(pts) > 1:
                    m.add(tube([spot(*p) for p in pts], 0.055, 3, False), colour, patchy=0)
        for u in np.linspace(0.05, 0.95, 6):
            m.add(ball(spot(u, 1), 0.24, 1), "#c49a62", patchy=0)
    m.tris = 9999


def FishRack(m):
    """Split fish drying in the wind, 9 long"""
    for x in (-4, 4):
        for s in (-1, 1):
            m.add(tube([(x, s * 1.6, -0.3), (x, -s * 0.2, 4.6)], 0.17, 4), GREY)
    for z, y in ((4.2, 0), (2.7, 0.6), (2.7, -0.6)):
        m.add(tube([(-4.8, y, z), (4.8, y, z)], 0.12, 4), GREY)
        for i in range(10):
            fish = lathe([(0, 0), (0.12, 0.1), (0.3, 0.5), (0.26, 1.0), (0, 1.35)], sides=5)
            fish.V[:, 1] *= 0.4
            m.add(fish.moved((-4.1 + i * 0.9, y, z - 1.4), (0, 0, 10 * (i % 3))), "#c9c3b2", low="#8b8c86", patchy=0.2, seed=i)
    m.tris = 2400


def Creels(m):
    """Baskets and a coil of rope on the quay"""
    for x, y, r, h in ((0, 0, 0.9, 1.3), (1.9, 0.5, 0.75, 1.1), (0.7, 1.7, 0.8, 1.2)):
        m.add(lathe([(0, 0), (r * 0.8, 0), (r, h * 0.6), (r * 0.95, h), (r * 0.75, h * 0.8), (0, h * 0.75)], (x, y, 0), 9), "#a67f4c", top="#d0ab70", low="#6d5130", patchy=0.3)
    for i in range(3):
        a = np.linspace(0, 2 * math.pi, 11)
        m.add(tube(np.stack([-2 + (0.9 - i * 0.1) * np.cos(a), 0.6 + (0.9 - i * 0.1) * np.sin(a), 0 * a + 0.15 + i * 0.25], -1), 0.15, 4), "#c6ad7c")


def folk(m, cloth, hood, seed=0, load=None):
    """A villager, 2.5 high, in a long tunic and hood"""
    m.add(lathe([(0, 0.25), (0.52, 0.25), (0.42, 0.9), (0.4, 1.4), (0.2, 1.75), (0, 1.8)], sides=8), cloth, low=DARK, patchy=0.15, sharp=70)
    m.add(ball((0, 0.05, 2.06), (0.27, 0.27, 0.32), 1), "#d9a782", patchy=0)
    m.add(lathe([(0.42, 1.55), (0.36, 1.95), (0.33, 2.2), (0.18, 2.44), (0, 2.5)], (0, -0.1, 0), 7), hood, patchy=0.1, sharp=70)
    for s in (-1, 1):
        m.add(box((s * 0.17, 0, 0.18), (0.2, 0.36, 0.4), 0), DARK)
        m.add(tube([(s * 0.36, 0, 1.55), (s * 0.55, 0.12, 1.15), (s * 0.35, 0.5, 1.0)], 0.12, 5), cloth)
    if load:
        m.add(lathe([(0, 0), (0.36, 0), (0.48, 0.6), (0, 0.5)], (0, 0.62, 0.85), 8), "#a67f4c", top="#d0ab70")


def Fisher(m):
    folk(m, "#6f8ea0", "#a86a4c", load=True)


def Wife(m):
    folk(m, "#b87048", "#e6d8b6")


def Elder(m):
    folk(m, "#8c8a5e", "#8a6846", load=True)


# ---- what lives and grows there


def wing(m, s, up, colour="#aeb8bd"):
    """One long narrow wing with a dark tip; `up`: how high the wrist and the tip are held"""
    line = [(0.0, 0.25, 0.0, 1.0), (1.5, 0.55, up[0], 0.9), (3.1, 0.1, up[1], 0.62), (4.4, -0.75, up[1] * 0.9, 0.08)]
    V = [(s * (x + 0.25), y + (0.5 * w if k else -0.5 * w), z + 0.12) for x, y, z, w in line for k in (1, 0)]
    F = [(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) for i in range(3)]
    k = paint(sheet(V, F, 0.09), colour, top="#c6cfd2", low="#f3f1ea", patchy=0, sharp=60)
    k.C = mix(k.C, linear("#2f3236"), (np.abs(k.V[:, 0]) - 3.3) / 0.5)
    m.parts.append(k)


def gull(m):
    body = lathe([(0, -1.75), (0.28, -1.2), (0.46, -0.3), (0.45, 0.4), (0.3, 1.0), (0.33, 1.3), (0.24, 1.6), (0, 1.75)], sides=8, turn=(-90, 0, 0))
    m.add(body, "#f4f2ec", low="#cfd3d2", patchy=0, sharp=85)
    m.add(sheet([(-0.15, -1.3, 0), (0.15, -1.3, 0), (0.5, -2.3, 0), (-0.5, -2.3, 0)], [(0, 3, 2, 1)], 0.08), "#f4f2ec", patchy=0)
    m.add(drum((0, 1.65, -0.04), 0.1, 0.55, 0.02, 5, turn=(-100, 0, 0)), "#e0a33a", patchy=0)
    for s in (-1, 1):
        m.add(ball((s * 0.25, 1.42, 0.09), 0.055, 1), "#26282b", patchy=0)


def Gull(m):
    """Gliding, 9 across its wings"""
    gull(m)
    for s in (-1, 1):
        wing(m, s, (0.75, 0.55))


def Gull2(m):
    gull(m)
    for s in (-1, 1):
        wing(m, s, (0.95, 1.9))


def GullSits(m):
    """1.9 high, on a post or a stone"""
    m.add(lathe([(0, -1.5), (0.26, -1.0), (0.52, -0.2), (0.5, 0.35), (0, 0.85)], (0, 0, 1.0), 8, (-68, 0, 0)), "#f4f2ec", low="#d9dad6", patchy=0, sharp=85)
    m.add(tube([(0, 0.45, 1.2), (0, 0.72, 1.6), (0, 0.8, 1.85)], [0.36, 0.25, 0.25], 7), "#f4f2ec", patchy=0, sharp=85)
    for s in (-1, 1):
        m.add(ball((s * 0.36, -0.35, 1.08), (0.17, 1.05, 0.36), 1), "#aeb8bd", patchy=0)
        m.add(box((s * 0.17, 0.05, 0.25), (0.07, 0.07, 0.6), 0), "#e0a33a", patchy=0)
        m.add(ball((s * 0.2, 0.92, 1.93), 0.05, 1), "#26282b", patchy=0)
    m.add(ball((0, -1.5, 0.68), (0.12, 0.45, 0.1), 1), "#2f3236", patchy=0)
    m.add(drum((0, 0.98, 1.85), 0.08, 0.42, 0.02, 5, turn=(-100, 0, 0)), "#e0a33a", patchy=0)


def SeaPine(m):
    """The pine of these shores: the wind has laid its crown flat. 26 high"""
    m.add(tube(curve([(0, 0, -1), (0.6, 0.3, 6), (3.2, 0, 13), (4.4, 0, 20)], 8), np.linspace(1.15, 0.6, 8), 7), "#8a6a52", low="#5a4334", patchy=0.25)
    for tip, r in (((8.4, 1.5, 21), 0.42), ((-1.5, -1, 20.5), 0.42), ((5, 4, 21.5), 0.36), ((4.8, -4, 21), 0.36)):
        m.add(tube(curve([(3.2, 0, 13.4), (np.array(tip) + (4, 0, 14)) / 2, tip], 4), [r, r * 0.8, r * 0.6, r * 0.4], 5), "#8a6a52", low="#5a4334")
    foliage(m, [((4.4, 0, 22.4), (7, 6, 2.9), 90), ((9.4, 1.4, 21.4), (5, 4.4, 2.1), 56), ((-1.6, -1, 21.2), (5, 4.4, 2.1), 56), ((5, 5, 21.6), (4.4, 3.8, 1.9), 44), ((5, -5, 21.4), (4.6, 4, 2), 44)], OLIVE, 5)
    m.tris = 1500


def Reef(m):
    """A natural reef as it grows under the surface: 16 across, 3 high; brown stone, dull rose and ochre"""
    rng = np.random.default_rng(3)
    m.add(lighter(rough_(fused([rock((0, 0, -0.4), (15, 11, 3), 1), rock((5, 3, 0), (7, 6, 4), 2)], 0.5), 2, 0.4, 1), 200), "#7d6f5c", top="#a08a6c", low="#4d4a42", sharp=60)
    for i in range(18):
        a, r = i * 2.4, 6.2 * math.sqrt((i + 0.4) / 18)
        at, c = (r * math.cos(a) * 1.1, r * math.sin(a) * 0.8, 1.0), ("#c8645c", "#cc9248", "#a4566e", "#cf8f78")[i % 4]
        if i % 3:
            m.add(rough_(ball(at, (rng.uniform(1, 1.9), rng.uniform(1, 1.8), rng.uniform(0.8, 1.3)), 2), 0.6, 0.22, i), c, tris=90, low="#5b4640", patchy=0.3, seed=i)
        else:
            for k in range(6):
                w = np.array((rng.normal() * 0.7, rng.normal() * 0.7, 1.5))
                m.add(tube([at, np.array(at) + w * 0.6, np.array(at) + w * 1.3], [0.35, 0.28, 0.16], 5), c, top="#d9a88e", low="#5b4640")
    m.tris = 1800


# ---- the picture

MODELS, NORTH = {}, None


def put(maker, x, y, z, bearing=0, size=1.0, tint=(1, 1, 1)):
    """At the game's x, z and height y, looking to `bearing` (0 = north, 90 = east)"""
    if maker not in MODELS:
        m = Model(maker.__name__)
        maker(m)
        MODELS[maker] = [(P.data(n, *P.split(k), NEON if glows else SOLID, P.split.N)) for n, k, glows in m.finished()]
        MODELS[maker, "tree"] = getattr(m, "tree", None)
        MODELS[maker, "chimney"] = getattr(m, "chimney", None)
        print(maker.__name__, sum(len(k.polygons) for k in MODELS[maker]), flush=True)
    f = Matrix.Translation((x, -z, y)) @ Matrix.Rotation(math.radians(-bearing), 4, "Z") @ Matrix.Diagonal((*np.broadcast_to(size, 3), 1))
    for me in MODELS[maker]:
        P.place(me, f, tint)
    return f


def hazed(m, share_most=0.9, start=0.1):
    """The air between the eye and the thing, as picture.vertex_material does it, over any material"""
    n, new = m.node_tree, m.node_tree.nodes.new
    eye, share, air, mixed = new("ShaderNodeCameraData"), new("ShaderNodeMapRange"), new("ShaderNodeEmission"), new("ShaderNodeMixShader")
    share.inputs["From Min"].default_value, share.inputs["From Max"].default_value = P.HAZE[0] * start, P.HAZE[0]
    share.inputs["To Max"].default_value = share_most
    air.inputs["Color"].default_value = (*linear(P.SUN["air"]), 1)
    n.links.new(eye.outputs["View Distance"], share.inputs["Value"])
    n.links.new(share.outputs[0], mixed.inputs[0])
    n.links.new(n.nodes["Principled BSDF"].outputs[0], mixed.inputs[1])
    n.links.new(air.outputs[0], mixed.inputs[2])
    n.links.new(mixed.outputs[0], n.nodes["Material Output"].inputs[0])


def ground(s):
    """The land's heights at any x, z, with the harbour dug and the quay's street filled up"""
    side, step = s["side"], s["step"]
    H = np.array(s["heights"], float).reshape(side, side)
    C = np.array(s["colors"], float).reshape(side, side, 3) / 255

    def look(A, x, z):
        i, k = np.clip((np.asarray(x) - s["x"]) / step, 0, side - 1.001), np.clip((np.asarray(z) - s["z"]) / step, 0, side - 1.001)
        a, b = i.astype(int), k.astype(int)
        u, v = i - a, k - b
        if A.ndim == 3:
            u, v = u[..., None], v[..., None]
        return (A[b, a] * (1 - u) + A[b, a + 1] * u) * (1 - v) + (A[b + 1, a] * (1 - u) + A[b + 1, a + 1] * u) * v

    def height(x, z):
        x, z = np.asarray(x, float), np.asarray(z, float)
        h = look(H, x, z)
        q = QUAY[0] + (z - QUAY[1]) * 0
        inside = np.clip((z - QUAY[1]) / 10, 0, 1) * np.clip((QUAY[2] - z) / 10, 0, 1)
        street = np.clip((q - 2 - x) / 3, 0, 1) * np.clip((x - (q - 34)) / 14, 0, 1) * inside
        h = h + (3.0 - h) * street
        dug = np.clip((x - q + 1) / 3, 0, 1) * np.clip((q + 60 - x) / 26, 0, 1) * inside
        # the clear shelf: here the bed stays high a little longer before it falls to the deep
        shelf = np.clip((1052 - x) / 30, 0, 1) * np.clip((x - 925) / 12, 0, 1) * np.clip((z - 2835) / 25, 0, 1)
        bed = -10.5 - 3.5 * np.clip((x - 950) / 90, 0, 1) + 1.6 * np.sin(x / 17 + np.sin(z / 23) * 1.4) * np.cos(z / 19)
        h = np.where(shelf > 0, np.maximum(h, h + (bed - h) * shelf), h)
        return np.where(dug > 0, np.minimum(h, h + (-11 - h) * dug), h)

    return height, lambda x, z: look(C, x, z)


QUAY = (928.0, 2796.0, 2890.0)  # x of the wall, from z to z


def near(px, pz, line):
    """How far points lie from a line through (x, z)"""
    best = np.full(np.shape(px), 1e9)
    for (ax, az), (bx, bz) in zip(line, line[1:]):
        dx, dz = bx - ax, bz - az
        t = np.clip(((px - ax) * dx + (pz - az) * dz) / (dx * dx + dz * dz), 0, 1)
        best = np.minimum(best, np.hypot(px - ax - t * dx, pz - az - t * dz))
    return best


def grid(xs, zs):
    x, z = np.meshgrid(xs, zs)
    n = len(xs)
    a = (np.arange(n - 1) + np.arange(len(zs) - 1)[:, None] * n).ravel()
    return x.ravel(), z.ravel(), np.r_[np.c_[a, a + n, a + 1], np.c_[a + 1, a + n, a + n + 1]]


def sky(sun, glow):
    """Soft high clouds over the ramp of picture.light, and the glow around the low sun"""
    n = bpy.context.scene.world.node_tree
    new, link = n.nodes.new, n.links.new
    back = n.nodes["Background"]
    base = back.inputs[0].links[0].from_socket
    at = new("ShaderNodeTexCoord").outputs["Generated"]
    cut = new("ShaderNodeSeparateXYZ")
    link(at, cut.inputs[0])
    up = new("ShaderNodeMath")
    up.operation, up.inputs[1].default_value = "ADD", 0.16
    link(cut.outputs[2], up.inputs[0])
    flat = new("ShaderNodeCombineXYZ")
    for i in range(2):  # the dome's points laid on a flat ceiling, so that clouds shrink to the horizon
        d = new("ShaderNodeMath")
        d.operation = "DIVIDE"
        link(cut.outputs[i], d.inputs[0])
        link(up.outputs[0], d.inputs[1])
        link(d.outputs[0], flat.inputs[i])
    warp = new("ShaderNodeMapping")
    warp.inputs["Rotation"].default_value = (0, 0, math.radians(-28))
    warp.inputs["Scale"].default_value = (0.42, 1.25, 1)
    warp.inputs["Location"].default_value = CLOUDS
    link(flat.outputs[0], warp.inputs[0])
    noise = new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value, noise.inputs["Detail"].default_value = 1.15, 7
    noise.inputs["Roughness"].default_value, noise.inputs["Distortion"].default_value = 0.56, 0.5
    link(warp.outputs[0], noise.inputs["Vector"])
    soft = new("ShaderNodeMapRange")
    soft.interpolation_type = "SMOOTHSTEP"
    for k, v in (("From Min", 0.47), ("From Max", 0.76), ("To Max", 0.78)):
        soft.inputs[k].default_value = v
    link(noise.outputs[0], soft.inputs["Value"])
    clouded = new("ShaderNodeMixRGB")
    clouded.inputs[2].default_value = (*linear("#fff1dc"), 1)
    link(soft.outputs[0], clouded.inputs[0])
    link(base, clouded.inputs[1])
    dot = new("ShaderNodeVectorMath")
    dot.operation, dot.inputs[1].default_value = "DOT_PRODUCT", sun
    link(at, dot.inputs[0])
    last = clouded.outputs[0]
    for power, colour, share in glow:
        p = new("ShaderNodeMath")
        p.operation, p.use_clamp, p.inputs[1].default_value = "POWER", True, power
        link(dot.outputs["Value"], p.inputs[0])
        q = new("ShaderNodeMath")
        q.operation, q.inputs[1].default_value = "MULTIPLY", share
        link(p.outputs[0], q.inputs[0])
        lit = new("ShaderNodeMixRGB")
        lit.inputs[2].default_value = (*linear(colour), 1)
        link(q.outputs[0], lit.inputs[0])
        link(last, lit.inputs[1])
        last = lit.outputs[0]
    link(last, back.inputs[0])


CLOUDS = (0.7, 0.35, 0)


def lamp(bearing, high, power, colour, soft, plain=True, shine=False):
    """A sun that stands at `bearing`, `high` degrees up; plain: lights, shine: mirrors itself in the water"""
    d = bpy.data.lights.new("lamp", "SUN")
    d.energy, d.angle, d.color = power, math.radians(soft), linear(colour)
    o = bpy.data.objects.new("lamp", d)
    b, h = math.radians(bearing), math.radians(high)
    way = Vector((math.sin(b) * math.cos(h), math.cos(b) * math.cos(h), math.sin(h)))
    o.rotation_euler = way.to_track_quat("Z", "Y").to_euler()
    o.visible_diffuse, o.visible_glossy = plain, shine
    bpy.context.collection.objects.link(o)
    return tuple(way)


def main(path, out, size, samples):
    global SOLID, NEON
    s = json.load(open(path))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    P.HAZE[0] = 2600
    P.SUN.update(angle=(0, 0, 0), power=0, sky=("#f7e6c8", "#459bdb"), air="#eadfca")
    SOLID, NEON = P.vertex_material("solid"), P.vertex_material("neon", 2.2)
    height, cover = ground(s)
    H = lambda x, z: float(height(x, z))

    EYE, LOOK, FOV = (812, 38, 3004), (993, 35, 2841), 60
    WADER, FACES, TALL = (1122, 2802), 152, 1.2
    MOLE = [(928, 2872), (944, 2866), (960, 2857), (973, 2846)]
    CAUSEWAY = [(988, 2844), (1007, 2838), (1027, 2834), (1048, 2829), (1070, 2825), (1092, 2824)]
    PATH = [(840, 3020), (868, 2965), (890, 2926), (906, 2904), (918, 2882), (920, 2860), (918, 2830), (905, 2800), (880, 2775), (840, 2750)]

    # the land, with its lane
    x, z, T = grid(np.arange(s["x"], s["x"] + 1279, 3.0), np.arange(s["z"], s["z"] + 1279, 3.0))
    h = height(x, z)
    V = np.stack([x, -z, h + 0.35 * _noise(np.stack([x, z, x * 0], -1), 14, 3) * (h > SEA + 1)], -1)
    C = linear("#f3e2bb") + 0 * V
    C = mix(C, linear("#c9ad7c"), np.clip((SEA + 1.6 - h) / 1.6, 0, 1) * (h > SEA - 0.6) * 0.55)  # wet sand at the edge
    grain = _noise(np.stack([x, z, x * 0], -1), 36, 1) + 0.5 * _noise(np.stack([x, z, x * 0], -1), 11, 2)
    green = np.clip((h - 2.2) / 1.6 + grain * 1.6, 0, 1) * (1 - np.clip((z - 2905) / 40 + grain, 0, 1) * 0.35)
    C = mix(C, linear("#8ea152"), green * 0.9)
    C = mix(C, linear("#6f8f43"), np.clip((h - 6) / 8 + grain, 0, 1) * 0.8 * green)
    lane = near(x, z, PATH) + grain * 2
    C = mix(C, linear("#b8945f"), 0.85 * np.clip((7.5 - lane) / 3, 0, 1) * (h > SEA))
    C = mix(C, linear("#cdbb98"), ((x > QUAY[0] - 16) & (x < QUAY[0]) & (z > QUAY[1]) & (z < QUAY[2])) * 0.85)
    C = C * (1 + 0.07 * grain)[:, None]
    P.place(P.data("land", V, T, np.clip(C, 0, 1), SOLID))

    # the sea: clear over the sand, blue where it is deep, foam where it touches
    lines = lambda a, b, lo, hi: np.r_[np.geomspace(5000, 14, 26) * -1 + a, np.arange(a, b, 2.5), np.geomspace(14, 5000, 26) + b]
    x, z, T = grid(lines(850, 1190, 0, 0), lines(2720, 3080, 0, 0))
    inside = (x > s["x"]) & (x < s["x"] + 1276) & (z > s["z"]) & (z < s["z"] + 1276)
    deep = SEA - np.where(inside, height(x, z), -44)
    C, D = np.zeros((len(x), 3)), np.clip(deep, 0, 50)
    stops, hues = np.array((0, 2.5, 7, 15, 28, 44)), np.array([linear(c) for c in ("#c9f0e2", "#86e6d8", "#35cfca", "#17a5bd", "#17709e", "#165a8a")])
    for i in range(3):
        C[:, i] = np.interp(D, stops, hues[:, i])
    A = np.interp(D, (0, 1.2, 5, 14, 26), (0.1, 0.22, 0.42, 0.8, 1))
    ripple = _noise(np.stack([x, z, x * 0], -1), 5, 8) * (np.abs(x - 1000) < 260)
    foam = np.exp(-(((deep - 0.35 + ripple * 0.5) / 0.32) ** 2)) * 0.75 * (np.abs(x - 1000) < 260)
    b = math.radians(FACES)
    ahead, right = np.array((math.sin(b), -math.cos(b))), np.array((math.cos(b), math.sin(b)))
    u = ((x - WADER[0]) * ahead[0] + (z - WADER[1]) * ahead[1]) / TALL
    v = ((x - WADER[0]) * right[0] + (z - WADER[1]) * right[1]) / TALL
    for cu, cv, ru, rv in ((-4, 0, 30, 44), (98, 61, 25, 18), (14, -64, 20, 18)):
        d = np.hypot((u - cu) / ru, (v - cv) / rv) + ripple * 0.09
        foam = np.maximum(foam, np.exp(-(((d - 1.02) / 0.05) ** 2)) * 0.75 + np.exp(-(((d - 1.3) / 0.04) ** 2)) * 0.22 + np.exp(-(((d - 1.62) / 0.04) ** 2)) * 0.12)
    foam = np.maximum(foam, np.exp(-(((x - QUAY[0] - 3.2 + ripple) / 0.9) ** 2)) * (z > QUAY[1]) * (z < QUAY[2]) * 0.4)
    C, A = mix(C, linear("#f4fbf6"), foam), A + (0.95 - A) * np.clip(foam, 0, 1)
    water = P.vertex_material("water", colour=(1, 1, 1), rough=0.13)
    n = water.node_tree
    n.nodes.clear()
    b_, o_ = n.nodes.new("ShaderNodeBsdfPrincipled"), n.nodes.new("ShaderNodeOutputMaterial")
    b_.name, o_.name = "Principled BSDF", "Material Output"
    a = n.nodes.new("ShaderNodeVertexColor")
    a.layer_name = "Col"
    n.links.new(a.outputs[0], b_.inputs["Base Color"])
    n.links.new(a.outputs[1], b_.inputs["Alpha"])
    b_.inputs["Roughness"].default_value, b_.inputs["Specular IOR Level"].default_value = 0.12, 0.3
    geo, waves, bump = n.nodes.new("ShaderNodeNewGeometry"), n.nodes.new("ShaderNodeTexNoise"), n.nodes.new("ShaderNodeBump")
    waves.inputs["Scale"].default_value, waves.inputs["Detail"].default_value = 0.11, 4
    bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = 0.55, 1.6
    n.links.new(geo.outputs["Position"], waves.inputs["Vector"])
    n.links.new(waves.outputs[0], bump.inputs["Height"])
    n.links.new(bump.outputs[0], b_.inputs["Normal"])
    hazed(water, 0.72, 0.2)
    me = P.data("sea", np.stack([x, -z, 0 * x + SEA], -1), T, C, water)
    me.color_attributes["Col"].data.foreach_set("color", np.c_[C, A].astype(np.float32).ravel())
    P.place(me).visible_shadow = False

    # the giant and the old stones that lead to him
    f = put(Wader, WADER[0], SEA, WADER[1], FACES, TALL)
    rng = np.random.default_rng(8)
    for i, (cx, cz) in enumerate(CAUSEWAY):
        put(Flagstone, cx, SEA + 2.0 - 0.2 * i, cz, 60 + rng.uniform(-14, 14), rng.uniform(1.0, 1.25))
    put(Runestone, 1019, SEA + 0.2, 2851, 225, 1.2)
    top = lambda x, y: f @ Vector(hit(MODELS[Wader, "tree"], (x, y, 200), (0, 0, -1))[0])
    for x, y in ((44, -8), (-46, -6)):  # wind-bent pines on his shoulders, for his size
        at = top(x, y)
        put(SeaPine, at[0], at[2] - 1, -at[1], 40, 0.5)
    rng = np.random.default_rng(5)
    for k in range(34):
        x, y, g = ((rng.uniform(34, 66), rng.uniform(-18, 16), 1), (rng.uniform(-9, 9), rng.uniform(-4, 16), 0.8), (rng.uniform(-62, -36), rng.uniform(-16, 8), 1))[k % 3]
        at = top(x, y)
        put(Grass, at[0], at[2] - 0.5, -at[1], k * 50, g * rng.uniform(0.7, 1.4), (1, 0.96, 0.8))

    # harbour: the wall, the mole and its fire
    for i in range(4):
        put(Quay, QUAY[0], 3.3, QUAY[1] + 12 + i * 24, 90 + 180 * 0, 1)
    for (ax, az), (bx, bz) in zip(MOLE, MOLE[1:]):
        long, b = math.hypot(bx - ax, bz - az), math.degrees(math.atan2(bx - ax, -(bz - az)))
        put(Quay, (ax + bx) / 2, 2.4, (az + bz) / 2, b - 90, ((long + 3) / 25, 1.7, 1))
    put(Beacon, 978, 1.6, 2842, 270, 1.0)

    # houses along the street, their fronts to the water, and a lane between them up the hill
    homes = [(House3, 905, 2872, 98), (House, 908, 2846, 86), (House2, 903, 2824, 95), (House3, 912, 2799, 120), (House2, 880, 2858, 150), (House, 876, 2828, 100), (House2, 884, 2800, 140), (House, 928, 2776, 165)]
    smoke = P.vertex_material("smoke", colour=linear("#f3e9da"))
    n = smoke.node_tree  # thin at its rim
    rim, thin = n.nodes.new("ShaderNodeLayerWeight"), n.nodes.new("ShaderNodeMapRange")
    rim.inputs[0].default_value = 0.5
    thin.interpolation_type = "SMOOTHSTEP"
    for k, v in (("From Min", 0.05), ("From Max", 0.8), ("To Min", 0.2), ("To Max", 0.0)):
        thin.inputs[k].default_value = v
    n.links.new(rim.outputs["Facing"], thin.inputs["Value"])
    n.links.new(thin.outputs[0], n.nodes["Principled BSDF"].inputs["Alpha"])
    for i, (kind, hx, hz, b) in enumerate(homes):
        f = put(kind, hx, max(H(hx, hz), 2.6), hz, b)
        if i in (0, 2, 4, 6):
            at = f @ Vector(MODELS[kind, "chimney"])
            pts = [at + Vector((-t * t * 9 - t * 2, t * t * 3, t * 20)) for t in np.linspace(0, 1, 10)]
            for g in (1, 0.6):
                k = rough_(tube(pts, np.linspace(0.5, 3.0, 10) * g, 9), 2.4, 0.9, i)
                P.place(P.data("smoke", k.V, k.T, 0 * k.V + 1, smoke)).visible_shadow = False
    for nx, nz, b in ((880, 2904, 22),):
        put(Nets, nx, H(nx, nz), nz, b, 1.05)
    put(FishRack, 884, H(884, 2894), 2894, 40, 1.1)
    for cx, cz, b in ((922, 2862, 0), (921, 2836, 90), (922, 2880, 200), (908, 2898, 60)):
        put(Creels, cx, max(H(cx, cz), 3.0) + 0.2, cz, b)
    for px, pz, b, kind in ((920, 2870, 90, Fisher), (922, 2850, 200, Wife), (911, 2903, 20, Elder), (890, 2918, 60, Wife), (900, 2905, 190, Fisher), (952, 2862, 80, Fisher), (890, 2888, 120, Elder), (872, 2936, 40, Elder), (912, 2894, 30, Wife), (916, 2899, 200, Fisher), (904, 2913, 60, Fisher), (893, 2925, 45, Elder), (924, 2902, 90, Wife), (921, 2905, 80, Fisher), (962, 2855, 70, Wife)):
        put(kind, px, 2.6 if px > 940 else max(H(px, pz), 3.1 if px > 915 and pz < 2890 else -9) + 0.05, pz, b)

    # boats in the harbour, one drawn up, one far out beyond the giant's arm
    for bx, bz, b, kind in ((938, 2836, 175, Boat), (942, 2880, 62, Boat), (962, 2873, 50, Rowboat), (958, 2900, 75, Boat), (1075, 2915, 60, Boat)):
        put(kind, bx, SEA - 0.8, bz, b, 1.1)
    put(Rowboat, 930, H(930, 2908) - 0.2, 2908, 40, 1.05)

    # pines on the hill, grass on the dunes, reefs in the clear water
    rng = np.random.default_rng(21)
    for tx, tz, g in ((940, 2752, 1.1), (962, 2745, 1.0), (925, 2738, 1.15), (985, 2752, 0.85), (902, 2762, 0.95), (858, 2806, 1.05), (846, 2836, 0.95), (850, 2790, 1.1), (972, 2722, 1.2), (944, 2716, 1.1), (1002, 2730, 0.9)):
        put(SeaPine, tx, H(tx, tz) - 0.3, tz, rng.uniform(-30, 30) + 60, g)
    for _ in range(1000):
        gx, gz = rng.uniform(815, 1000), rng.uniform(2730, 2985)
        gh = H(gx, gz)
        if gh > 0.6 and near(np.array([gx]), np.array([gz]), PATH)[0] > 11 and not (gx > 910 and QUAY[1] < gz < QUAY[2]) and all(math.hypot(gx - q[1], gz - q[2]) > 11 for q in homes):
            put(Grass, gx, gh - 0.1, gz, rng.uniform(0, 360), rng.uniform(0.4, 0.8), (1.06, 0.98, 0.78))
    for rx, rz, g in ((946, 2914, 0.8), (957, 2908, 0.9), (952, 2922, 0.9), (968, 2914, 1.0), (948, 2948, 0.8), (962, 2966, 1.0), (944, 2976, 0.7), (980, 2944, 1.2), (966, 2925, 0.9), (935, 2990, 0.6), (958, 2992, 0.8), (990, 2920, 1.1), (985, 2975, 1.1), (916, 2972, 0.5), (975, 2905, 1.0), (1005, 2935, 1.2), (1012, 2900, 1.1), (962, 2948, 0.9), (925, 2958, 0.5)):
        put(Reef, rx, min(H(rx, rz) + 0.4, SEA - 3.4 * g), rz, rng.uniform(0, 360), g)
    for lx, lz, g in ((925, 2928, 0.9), (930, 2932, 0.6)):
        put(Flagstone, lx, SEA + 2.2 * g, lz, 70 * g, g * 0.6)

    # gulls: around his head, over the harbour, some at rest
    for gx, gy, gz, b, k, g in ((1046, 78, 2822, 230, Gull, 1.2), (1060, 94, 2838, 130, Gull2, 1.2), (1036, 104, 2800, 60, Gull, 1.2), (1085, 62, 2870, 200, Gull2, 1.2), (1010, 66, 2850, 100, Gull, 1.1), (1120, 128, 2805, 240, Gull, 1.3), (1058, 118, 2790, 300, Gull2, 1.2), (958, 38, 2900, 60, Gull, 1.0), (944, 30, 2925, 330, Gull2, 1.0), (905, 47, 2925, 75, Gull, 0.9)):
        put(k, gx, gy, gz, b, g)
    for gx, gy, gz, b in ((926, SEA + 2.2, 2928, 40), (923, SEA + 2.1, 2929, 110), (928, 3.4, 2889, 120), (965, 2.6, 2853, 150)):
        put(GullSits, gx, gy, gz, b, 1.1)

    P.golem(938, max(H(938, 2946), SEA - 2.2), 2946, 5, -58, SOLID)

    P.light(size, samples)
    bpy.context.scene.world.node_tree.nodes["Background"].inputs[1].default_value = 0.85
    lamp(116, 25, 4.0, "#ffd9a2", 2)
    lamp(250, 40, 1.15, "#ffe9d2", 60)  # the bright beach behind us
    shine = lamp(73, 13, 2.6, "#ffd9a0", 3, False, True)
    sky(shine, ((14, "#ffe2ae", 0.55), (90, "#ffeec8", 0.7), (1500, "#fffbea", 0.95)))
    P.camera(P.flip(EYE)[0], P.flip(LOOK)[0], FOV)
    P.shoot(out)


if __name__ == "__main__":
    args, size, samples = sys.argv[1:], (1600, 900), 24
    if "--size" in args:
        i = args.index("--size")
        size = tuple(int(v) for v in args[i + 1].split("x"))
        del args[i : i + 2]
    if "--samples" in args:
        i = args.index("--samples")
        samples = int(args[i + 1])
        del args[i : i + 2]
    main(args[0], args[1], size, samples)
