"""Concept picture of Giants' Rest: the giants who lay down together in one valley, at dawn, and those who keep their runes.

    HAMLETS=0 lune run tests/preview/world_view.luau /tmp/crest/a.json 160 1430 900 Rest
    /tmp/bv/bin/python art/concept/rest.py /tmp/crest/a.json out.jpg [--size 1600x900] [--samples 24]

Models are functions as in art/world/*.py. Blender's axes, 1 unit = 1 stud. Only the ground comes from the game.
"""
# set: ConceptRest
import json, math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
for part in ("kit", "world"):
    sys.path.insert(0, os.path.join(HERE, "..", part))
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from scipy.ndimage import gaussian_filter, map_coordinates

import picture as P
from model import *
from model import _noise
from rest import cushion, fitted, lump
from nature import foliage, trunk, limb

STONE, STONE_TOP, STONE_LOW = "#b3a78f", "#d8ccb2", "#857a66"
HILLMOSS, HILLMOSS_TOP, HILLMOSS_LOW = "#6f9444", "#9dba5c", "#4d6f38"
RUNE = "#7fe6f2"
TIMBER, TIMBER_LOW = "#6f5540", "#46352a"
SLATE, SLATE_TOP, SLATE_LOW = "#6f7782", "#98a0a6", "#4d545f"
YEW = ("#3f6238", "#7d9a4c", "#243f2c")


# ---- the sleeper: he lies on his back like a figure on a tomb, his crown at x = 0, his feet at x = 285, 96 wide


def upright_face():
    """His face before he lies: up is +Z, the face looks to +Y; 62 high"""
    s = [
        ball((0, -3, 9), (22, 23, 23), 3),
        ball((0, 3, -4), (18.5, 18, 21), 3),
        ball((0, 9, -17), (13.5, 11.5, 9.5), 3),  # jaw
        tube([(0, 18.2, 9), (0, 23.6, 1), (0, 27.6, -5.2), (0, 23, -7.4)], [3.0, 3.4, 4.5, 3.2], 8),  # nose
        ball((0, 18.4, -13.2), (7.4, 3.6, 1.9), 2),
        ball((0, 18.0, -16.8), (6.2, 3.8, 2.1), 2),
    ]
    for k in (-1, 1):
        s += [
            tube([(0, 19.6, 10.4), (k * 7, 21.0, 12.0), (k * 14, 16.6, 11.2), (k * 18.6, 8.5, 7.5)], [3.8, 4.4, 4.0, 2.8], 8),  # brow
            ball((k * 12.4, 12.2, -3.6), (6.4, 7.0, 6), 2),  # cheek
            ball((k * 4.2, 22.2, -5.4), (2.9, 3.2, 2.4), 2),
            ball((k * 21.4, -3, 1), (3.0, 5.4, 8), 2),  # ear
        ]
    return s


def Head(m):
    skin = fused(upright_face(), 0.85, 2)
    V = skin.V
    for k in (-1, 1):  # sockets under the brow
        d = np.linalg.norm((V - (k * 8.4, 19.5, 4.4)) / (6.6, 6, 4.6), axis=1)
        V[:, 1] -= 4.4 * np.clip(1 - d, 0, 1) ** 0.7 * (V[:, 1] > 5)
    back = np.clip((9 - V[:, 1]) / 12, 0, 1)  # the skull is laid in stones, the face is one
    laid, joint = stones(skin, 15, 0.1, 0.05, 4)
    skin.V = V + (laid.V - V) * back[:, None]
    dark = joint * back  # shade that the years have left in the hollows of his face
    for at, r, much in (((8.4, 18, 5.2), (8, 9, 5), 0.75), ((-8.4, 18, 5.2), (8, 9, 5), 0.75), ((0, 21, -10), (5.5, 7, 2.6), 0.6), ((0, 19, -15), (9.5, 7, 1.9), 0.8), ((13, 14, -12), (5, 8, 7), 0.35), ((-13, 14, -12), (5, 8, 7), 0.35)):
        dark = np.maximum(dark, much * np.clip(1.5 * (1 - np.linalg.norm((V - at) / r, axis=1)), 0, 1))
    m.add(skin, STONE, top=STONE_TOP, low=STONE, joint=dark, patchy=0.2, sharp=52, seed=3, tris=2100)
    for k in (-1, 1):
        lid = ball((k * 8.4, 14.2, 4.0), (6.2, 4.4, 3.6), 3)
        m.add(lid, STONE_TOP, low=STONE, tris=110, sharp=88, patchy=0.04)
        a = np.radians(np.linspace(196, 344, 9))
        seam = np.stack([k * 8.4 + 6.0 * np.cos(a), 17.9 - 3.4 * np.cos(a) ** 2, 3.4 + 2.0 * np.sin(a)], -1)
        m.add(tube(seam, [0.3, 0.8, 1.0, 1.1, 1.1, 1.1, 1.0, 0.8, 0.3], 4), CRACK, patchy=0, sharp=88)
    m.add(tube([(-7.2, 18.3, -15.4), (-3.4, 21.0, -14.9), (0, 21.6, -15.1), (3.4, 21.0, -14.9), (7.2, 18.3, -15.4)], [0.4, 1.0, 1.1, 1.0, 0.4], 4), CRACK, patchy=0, sharp=88)
    # a beard of long stone locks
    for i, x in enumerate(np.linspace(-14, 14, 9)):
        far = 1 - abs(x) / 17
        drop = 17 + 19 * far + (i % 2) * 3
        y = 9 + 9.5 * far
        m.add(tube(curve([(x, y - 3, -13 - 6 * far), (x * 0.95, y + 2.6, -21 - 4 * far), (x * 0.7, y + 1.5, -21 - drop * 0.55), (x * 0.42 + (-1) ** i, y - 2, -20 - drop)], 6), [2.0, 3.5, 3.7, 3.2, 2.2, 0.5], 6), STONE, top=STONE_TOP, low=STONE_LOW, sharp=60, seed=i, patchy=0.15)
    m.tris = 3200


def lying(mesh, roll=60, at=(33, 0, 41), nod=8):
    """Head from upright to his place on the pillow: crown to -X, face up and a little to the +Y side"""
    R = rotation(-roll, 0, 0) @ rotation(0, nod, 0) @ np.array(((0, 0, -1), (-1, 0, 0), (0, 1, 0)), float)
    out = mesh.copy()
    out.V = mesh.V @ R.T + np.asarray(at, float)
    return out


def body_parts():
    s = [
        rock((92, 0, 28), (74, 84, 68), 1, cuts=22),
        rock((104, 0, 33), (52, 68, 66), 2),
        rock((140, 0, 24), (62, 68, 54), 3),
        rock((172, 0, 22), (48, 74, 54), 4),
        rock((62, 0, 32), (30, 36, 40), 5),
    ]
    for k in (-1, 1):
        s += [
            rock((77, k * 42, 25), (40, 36, 45), 6 + k, cuts=18),  # shoulder
            tube([(80, k * 47, 21), (108, k * 53, 15), (140, k * 52, 12)], [16, 13, 13.5], 10),
            tube([(141, k * 51, 13), (133, k * 39, 38), (121, k * 16, 60)], [13, 11.5, 9.5], 10),
            tube([(176, k * 21, 25), (204, k * 22, 31), (226, k * 21, 34)], [22, 19, 16.5], 10),
            tube([(226, k * 21, 34), (250, k * 20, 24), (272, k * 20, 17)], [16.5, 14.5, 12], 10),
        ]
    return s


def Body(m):
    skin = fitted(m, body_parts(), 2.0, 14, each=17, core=420, deep=0.13, gap=0.015, bulge=0.035, seed=5, mossy=0.86, colour=STONE, top=STONE_TOP, low=STONE_LOW, joint="#5b6a3e")
    Body.skin = skin
    # feet, soles down the valley, toes to the sky
    for k in (-1, 1):
        lump(m, (277, k * 21, 24), (22, 23, 46), 20 + k, 90, (0, 8, 0), STONE)
        for i in range(4):
            lump(m, (281 - i * 0.6, k * 21 + (i - 1.5) * 5.8, 47 - abs(i - 1) * 1.6), (11, 5.8, 13), 30 + i, 24, (0, 14, 0), STONE)
    m.tris = 5200


def Hands(m):
    """Folded on his chest, one over the other"""
    for side, z, k in ((1, 62, 0), (-1, 68, 1)):
        lump(m, (115, side * 8, z), (30, 25, 11), 40 + k, 110, (side * 12, 0, 0), STONE_TOP, cuts=18)
        for i, long in enumerate((0.9, 1.05, 1.0, 0.82)):
            x = 104 + i * 7.3
            line = [(x, side * -4, z + 1.6), (x + 0.2, side * -13 * long, z + 1.8), (x + 0.4, side * -21 * long, z - 2.2), (x + 0.2, side * -27 * long, z - 9), (x, side * -29 * long, z - 14)]
            finger = rough_(tube(curve(line, 12), [3.4, 3.7, 3.9, 3.5, 3.4, 3.7, 3.8, 3.3, 3.2, 3.3, 2.9, 1.4], 8), 5, 0.5, i)
            m.add(finger, STONE_TOP, top="#e4dac4", low=STONE_LOW, tris=110, sharp=50, patchy=0.2, seed=i)
        lump(m, (101, side * 1, z + 1), (6.5, 15, 6.5), 90 + k, 34, (side * 8, 0, side * 24), STONE_TOP, mossy=2)
    m.tris = 1200


def Pillow(m):
    m.add(rock((28, 0, 9), (58, 70, 36), 8, cuts=9, rough=0.015), STONE, tris=150, top=STONE_TOP, low=STONE_LOW, moss=HILLMOSS, mossy=0.93, sharp=35)
    m.tris = 150


def Growth(m):
    """What a thousand years have laid on him: turf on chest, belly and shins, sills of grass along his side"""
    hit = BVHTree.FromPolygons(Body.skin.V.tolist(), Body.skin.T.tolist())
    for x, y, rx, ry, thick, seed in ((79, -26, 17, 18, 4, 1), (78, 38, 14, 13, 3.4, 2), (146, 4, 17, 21, 3.6, 3), (170, -14, 15, 15, 3, 4), (206, 22, 13, 9, 3, 5), (228, -19, 14, 11, 3.5, 6), (170, 26, 9, 8, 2.5, 7)):
        pad = rough_(ball(r=1, detail=3), 0.55, 0.28, seed).moved((x, y, 0), size=(rx, ry, 1))
        for i, p in enumerate(pad.V):
            at = hit.ray_cast(Vector((p[0], p[1], 200)), Vector((0, 0, -1)))[0]
            edge = np.clip(1 - np.hypot((p[0] - x) / rx, (p[1] - y) / ry), 0, 1)
            pad.V[i, 2] = (at[2] if at else 0) + (thick * edge**0.6 - 0.8 if p[2] > 0 else -3)
        m.add(pad, HILLMOSS, tris=130, top=HILLMOSS_TOP, low=HILLMOSS_LOW, sharp=88, patchy=0.2)
    m.tris = 900


# ---- runes: strokes on a field of 4 by 6
STROKES = (
    (((0, -3), (0, 3)), ((0, 3), (1.7, 1.4)), ((0, 1), (1.7, -0.6)), ((0, -3), (-1.5, -1.6))),
    (((0, -3), (0, 3)), ((-1.8, 2.6), (0, 0.8)), ((1.8, 2.6), (0, 0.8)), ((-1.3, -1.9), (1.3, -0.7))),
    (((0, -3), (0, 3)), ((-1.8, 1), (0, 3)), ((1.8, 1), (0, 3)), ((-1.8, -1), (0, -3)), ((1.8, -1), (0, -3))),
    (((-1.5, 3), (1.5, 0.6)), ((1.5, 0.6), (-1.5, -0.6)), ((-1.5, -0.6), (1.5, -3))),
    (((0, 3), (1.8, 0.8)), ((1.8, 0.8), (0, -1.2)), ((0, -1.2), (-1.8, 0.8)), ((-1.8, 0.8), (0, 3)), ((0, -1.2), (0, -3))),
    (((-1.7, 3), (1.7, -3)), ((1.7, 3), (-1.7, -3)), ((-1.7, 3), (-1.7, 0.8))),
)


def carve(m, tree, middle, way_in, right, up, size, which, r=0.09):
    """A rune drawn on a skin: every stroke follows it; glows"""
    middle, way_in, right, up = (np.asarray(v, float) for v in (middle, way_in, right, up))
    lines, near = [], 1e9
    for a, b in STROKES[which % len(STROKES)]:
        lines.append(line := [])
        for t in np.linspace(0, 1, 5):
            u, v = (np.array(a) * (1 - t) + np.array(b) * t) * size / 6
            start = middle - way_in * 60 + right * u + up * v
            at = tree.ray_cast(Vector(start), Vector(way_in), 140)[0]
            deep = (np.array(at) - start) @ way_in if at is not None else 1e9
            near = min(near, deep)
            line.append((start, deep))
    for line in lines:  # over a joint it goes straight on
        m.glow(tube([p + way_in * (min(d, near + size * 0.16) - r * size * 0.3) for p, d in line], r * size * 0.42, 5), RUNE)


def menhir(m, tall, seed, runes=(), wide=None, lean=0.0):
    """A standing stone, hewn by hand, thinner to the top; the runes look to +Y"""
    wide = wide or tall * 0.3
    rng = np.random.default_rng(seed)
    body = fine(box((0, 0, 0), (1, 1, 1), 0.08), 0.045)
    for i in range(17):  # hewn: long strokes down its sides, a slanting one or two over its head
        a = rng.uniform(0, math.tau)
        n = np.array((math.cos(a), math.sin(a), rng.uniform(-0.12, 0.3))) if i > 2 else np.array((rng.uniform(-0.7, 0.7), rng.uniform(-0.3, 0.5), 1.0))
        n /= np.linalg.norm(n)
        far = rng.uniform(0.4, 0.52) if i > 2 else rng.uniform(0.4, 0.5)
        body.V -= np.maximum(body.V @ n - far, 0)[:, None] * n
    body = rough_(body, 0.22, 0.03, seed).moved((0, 0, tall * 0.44), size=(wide * 1.08, wide * 0.68, tall * 1.12))
    t = np.clip(body.V[:, 2] / tall, 0, 1)
    body.V[:, :2] *= (1.1 - 0.4 * t**1.3)[:, None]
    body = bent(body, lean, tall)
    m.add(body, STONE, tris=250, top=STONE_TOP, low=STONE_LOW, moss=HILLMOSS, mossy=0.6, sharp=22, seed=seed, patchy=0.35)
    tree = BVHTree.FromPolygons(body.V.tolist(), body.T.tolist())
    for i, k in enumerate(runes):
        carve(m, tree, (lean * (0.72 - i * 0.17) ** 2, 0, tall * (0.72 - i * 0.17)), (0, -1, 0), (-1, 0, 0), (0, 0, 1), tall * 0.13, k)
    cushion(m, (wide * 0.25, wide * 0.2, 0), (wide * 0.7, wide * 0.55, 0.9), seed, 40)
    m.tris = 320


def RingFloor(m):
    """The floor of the circle: a wheel of chalk slabs sunk in the turf, 27 to the rim, one ring of light between them"""
    rng = np.random.default_rng(2)
    for r0, r1, n in ((3, 9.5, 6), (10.3, 17, 11), (19, 26.5, 17)):
        for i in range(n):
            a0, a1 = (i + 0.04) * math.tau / n, (i + 0.96) * math.tau / n
            a = np.linspace(a0, a1, 4)
            j = rng.uniform(-0.35, 0.35)
            top = np.r_[np.c_[(r1 + j) * np.cos(a), (r1 + j) * np.sin(a)], np.c_[(r0 + j) * np.cos(a[::-1]), (r0 + j) * np.sin(a[::-1])]]
            z = rng.uniform(0.25, 0.6)
            V = np.r_[np.c_[top, np.full(8, z)], np.c_[top * 1.0, np.full(8, -1)]]
            T = [(b, b + 1, 6 - b) for b in range(3)] + [(b, 6 - b, 7 - b) for b in range(3)] + [t for e in range(8) for t in ((e, e + 8, (e + 1) % 8), ((e + 1) % 8, e + 8, (e + 1) % 8 + 8))]
            slab = Mesh(V, T)
            if slab.normals()[1][2] < 0:
                slab.T = slab.T[:, ::-1]
            m.add(slab, ("#c9bea6", "#d6ccb6", "#b9ae97")[rng.integers(3)], patchy=0.12, sharp=25, seed=i)
    a = np.linspace(0, math.tau, 49)
    m.glow(tube(np.stack([18 * np.cos(a), 18 * np.sin(a), np.full(49, 0.35)], -1), 0.34, 4, False), RUNE)
    for i in range(8):
        c, s = math.cos(i * math.tau / 8), math.sin(i * math.tau / 8)
        for p, q in STROKES[i % 6]:
            line = [((14 + v[1] * 0.75) * c - v[0] * 0.75 * s, (14 + v[1] * 0.75) * s + v[0] * 0.75 * c, 0.7) for v in (p, q)]
            m.glow(tube(line, 0.2, 4), RUNE)
    m.tris = 1200


# ---- the keepers' houses: rubble walls, timber gables, turf or slate


def rubble(at, size, seed, stone=1.7):
    return stones(fine(box(at, size, 0.25), 0.36), stone, 0.16, 0.09, seed)


def roof(m, long, wide, eave, ridge, seed, turf):
    """Along X. Steep, a little sagging, thick at the eaves"""
    n = 9
    half = wide / 2 + 1.1
    xs = np.linspace(-long / 2 - 0.9, long / 2 + 0.9, n)
    for k in (-1, 1):
        courses = 1 if turf else 8
        for c in range(courses):
            t0, t1 = c / courses, (c + 1) / courses + (0 if turf else 0.035)
            V, T = [], []
            rows = np.linspace(t0, t1, 6 if turf else 2)
            for r, t in enumerate(rows):
                for x in xs:
                    sag = -0.35 * (1 - (2 * x / long) ** 2)
                    y = half * (1 - t)
                    z = eave - 0.9 + (ridge - eave + 0.9) * t + sag * t
                    V.append((x + (0.12 * math.sin(c * 5 + x * 3) if not turf else 0), k * y, z + (0.0 if turf else (0.28 if r == 0 else 0.0))))
            w = len(xs)
            for r in range(len(rows) - 1):
                for i in range(w - 1):
                    a = r * w + i
                    T += [(a, a + 1, a + w), (a + 1, a + w + 1, a + w)]
            s = Mesh(V, T)
            if s.normals()[w // 2][2] < 0:
                s.T = s.T[:, ::-1]
            up = (0, 0, 0.75 if turf else 0.24)
            hull = Mesh(np.r_[s.V + up, s.V], np.r_[s.T, s.T[:, ::-1] + len(s.V)])
            rim = [i for i in range(w)] + [r * w + w - 1 for r in range(1, len(rows))] + [len(s.V) - 2 - i for i in range(w - 1)] + [r * w for r in range(len(rows) - 2, 0, -1)]
            side = [t for a, b in zip(rim, rim[1:] + rim[:1]) for t in ((a, a + len(s.V), b), (b, a + len(s.V), b + len(s.V)))]
            hull.T = np.r_[hull.T, side, np.array(side)[:, ::-1]]
            if turf:
                hull.V = hull.V + np.c_[np.zeros((len(hull.V), 2)), 0.3 * _noise(hull.V, 1.5, seed)]
                m.add(hull, HILLMOSS, top=HILLMOSS_TOP, low=HILLMOSS_LOW, patchy=0.3, sharp=60, seed=seed + k)
            else:
                m.add(hull, SLATE, top=SLATE_TOP, low=SLATE, patchy=0.3, sharp=25, seed=seed + c + k)
    if turf:  # tufts on eave and ridge
        rng = np.random.default_rng(seed)
        for i in range(26):
            x = rng.uniform(-long / 2, long / 2)
            t = rng.choice((0.0, 1.0, rng.random()))
            y, z = half * (1 - t) * rng.choice((-1, 1)), eave - 0.5 + (ridge - eave + 0.6) * t
            m.add(drum((x, y, z), 0.32, rng.uniform(0.7, 1.2), 0, sides=3, turn=(rng.uniform(-25, 25), rng.uniform(-25, 25), 0)), HILLMOSS_TOP, patchy=0)
    else:
        m.add(tube([(xs[0], 0, ridge + 0.1), (0, 0, ridge - 0.2), (xs[-1], 0, ridge + 0.1)], 0.34, 6), SLATE_LOW, sharp=50)


def House(m, long=12, wide=9, wall=4.4, ridge=11, seed=0, turf=True, lit=(-3.2, 3.2)):
    """The door in its long side looks to +Y"""
    skin, joint = rubble((0, 0, wall / 2 - 0.5), (long, wide, wall + 1), seed)
    m.add(skin, "#a89c86", joint=joint * 0.8, top="#cbbfa6", low="#8a7f6c", patchy=0.18, sharp=40, seed=seed, tris=620)
    for k in (-1, 1):  # gables: boards between timbers
        x = k * (long / 2 - 0.25)
        tri = Mesh([(x, -wide / 2, wall), (x, wide / 2, wall), (x, 0, ridge - 0.4)] + [(x - k * 0.3, -wide / 2, wall), (x - k * 0.3, wide / 2, wall), (x - k * 0.3, 0, ridge - 0.4)], [(0, 1, 2), (2, 1, 0), (3, 4, 5)])
        m.add(tri, "#cdbf9f", low="#a99b7e", sharp=20)
        out = x + k * 0.12
        for a, b in (((-wide / 2, wall), (wide / 2, wall)), ((-wide / 2, wall), (0, ridge - 0.3)), ((wide / 2, wall), (0, ridge - 0.3)), ((0, wall), (0, ridge - 0.4)), ((-wide / 4, (wall + ridge) / 2), (wide / 4, (wall + ridge) / 2))):
            m.add(tube([(out, *a), (out, *b)], 0.27, 4), TIMBER, low=TIMBER_LOW, sharp=30)
    roof(m, long, wide, wall, ridge, seed, turf)
    y = wide / 2
    m.add(box((0, y + 0.12, 1.5), (1.9, 0.3, 3.1), 0.05), TIMBER, low=TIMBER_LOW, sharp=25)
    for x in (-1.15, 1.15):
        m.add(box((x, y + 0.2, 1.65), (0.42, 0.55, 3.5), 0.06), "#cbbfa6", low="#8a7f6c", sharp=25)
    m.add(box((0, y + 0.22, 3.45), (3.1, 0.6, 0.5), 0.08), "#cbbfa6", sharp=25)
    m.add(box((0, y + 0.9, 0.1), (2.6, 1.4, 0.35), 0.08), "#d6ccb6", sharp=25)
    for x in lit:
        m.add(box((x, y + 0.1, 2.5), (1.5, 0.35, 1.7), 0.05), TIMBER, sharp=25)
        for d in (-0.32, 0.32):
            m.glow(box((x + d, y + 0.3, 2.5), (0.5, 0.06, 1.25), 0), "#ffb45e")
    cx = long / 2 - 1.8
    chimney, joint = rubble((cx, -1.2, ridge - 1), (1.7, 1.7, 5.5), seed + 1, 0.9)
    m.add(chimney, "#a89c86", joint=joint * 0.6, top="#cbbfa6", tris=120, sharp=40)
    m.tris = 2100


def Hall(m):
    """The keepers' hall: long and plain, slate, at one end a slender gable with a bell. The door looks to +X"""
    House(m, 21, 11, 6.6, 15.5, 7, False, (-6.5, -2.2, 6.5))
    x = 10.9
    for part, tris in ((box((x, 0, 8.6), (1.7, 11.6, 19.2), 0.2), 420),):
        skin = fine(part, 0.45)
        z = np.clip((skin.V[:, 2] - 7) / 11, 0, 1)
        skin.V[:, 1] *= 1 - 0.68 * z  # shoulders run in to the bell
        skin, joint = stones(skin, 1.9, 0.12, 0.07, 9)
        m.add(skin, "#b3a78f", joint=joint * 0.7, top="#d8ccb2", low="#8f8470", sharp=40, tris=tris)
    for y in (-1.45, 1.45):
        m.add(box((x, y, 20.4), (1.5, 0.95, 5.4), 0.12), "#c0b49b", top="#d8ccb2", sharp=30)
    m.add(Mesh([(x - 1, -2.6, 23), (x + 1, -2.6, 23), (x + 1, 2.6, 23), (x - 1, 2.6, 23), (x - 1, 0, 26.4), (x + 1, 0, 26.4)], [(0, 1, 5), (0, 5, 4), (2, 3, 4), (2, 4, 5), (1, 2, 5), (3, 0, 4), (0, 3, 2), (0, 2, 1)]), SLATE, top=SLATE_TOP, sharp=20)
    m.add(lathe([(0, 2.1), (0.35, 2.0), (0.55, 1.1), (0.95, 0.2), (1.0, 0), (0, 0.1)], (x, 0, 19.7), 10), "#a8824a", top="#d9b777", low="#6f5330", sharp=60)
    m.add(box((x + 0.75, 0, 2.1), (0.4, 2.9, 4.4), 0.1), TIMBER, low=TIMBER_LOW, sharp=25)
    a = np.linspace(0, math.pi, 8)
    m.add(tube([(x + 0.9, 1.8, 0)] + [(x + 0.9, 1.8 * math.cos(t), 3.6 + 1.9 * math.sin(t)) for t in a] + [(x + 0.9, -1.8, 0)], 0.38, 5), "#d8ccb2", sharp=50)
    m.glow(box((x + 0.92, 0, 9.6), (0.1, 0.7, 2.6), 0), "#ffb45e")
    m.tris = 3000


def Wall(m):
    """A dry stone wall, 10 long"""
    skin, joint = rubble((0, 0, 0.9), (10.4, 1.3, 2.5), 3, 1.3)
    m.add(skin, "#a89c86", joint=joint * 0.8, top="#cbbfa6", low="#857a66", moss=HILLMOSS, mossy=0.8, sharp=40, tris=300)
    m.tris = 300


def Work(m):
    """A new stone on its sledge and rollers, on its way out of the keepers' yard; a frame of timber stands over it"""
    for i in range(5):
        m.add(drum((-7 + i * 3.6, -3, 0.55), 0.5, 6, sides=8, turn=(-90, 0, 0)), TIMBER, low=TIMBER_LOW, sharp=50)
    for y in (-1.6, 1.6):
        m.add(box((0, y, 1.4), (17, 0.7, 0.7), 0.1), TIMBER, sharp=25)
    stone = rock((0, 0, 3.3), (16, 4.8, 3.6), 14, cuts=16, rough=0.02)
    m.add(stone, STONE_TOP, tris=200, top="#e6dcc6", low=STONE, sharp=30)
    tree = BVHTree.FromPolygons(stone.V.tolist(), stone.T.tolist())
    for i in range(2):
        carve(m, tree, (-4 + i * 3, 0, 3.3), (0, -1, 0), (0, 0, 1), (1, 0, 0), 2.2, i)
    for x in (-5, 5):
        for y in (-1, 1):
            m.add(tube([(x, y * 4.4, 0), (x, y * 0.2, 11)], 0.34, 5), TIMBER, low=TIMBER_LOW, sharp=50)
    m.add(tube([(-6.5, 0, 10.8), (6.5, 0, 10.8)], 0.36, 6), TIMBER, sharp=50)
    for x in (-3.5, 3.5):
        m.add(tube([(x, 0, 10.8), (x, 0, 4.6)], 0.12, 4), "#c9b27f")
    m.tris = 760


def Keeper(m, cloth="#75695c", reach=0.0):
    """2.5 tall, a hooded cloak"""
    m.add(lathe([(0, 0), (0.62, 0), (0.5, 0.8), (0.4, 1.5), (0.22, 1.85), (0, 1.9)], sides=9), cloth, low="#4c433a", sharp=70)
    m.add(ball((0, 0.03, 2.12), (0.3, 0.32, 0.36), 2), cloth, tris=60, sharp=80)
    m.add(ball((0, 0.2, 2.1), (0.2, 0.2, 0.24), 1), "#d9ad88", patchy=0, sharp=88)
    for k in (-1, 1):
        m.add(tube([(k * 0.36, 0.05, 1.6), (k * 0.45, 0.3 + reach * 0.3, 1.25 + reach * 0.3), (k * 0.25, 0.55 + reach * 0.6, 1.2 + reach * 0.6)], [0.17, 0.16, 0.1], 5), cloth, sharp=70)
    m.tris = 260


# ---- deer and yews


def Deer(m, stag=True, grazing=False):
    """A red deer, 3.4 at the shoulder's hump... it looks to +Y"""
    coat, belly, dark = "#9a6540", "#c9a27a", "#5b3d2a"
    s = [ball((0, 0.95, 2.75), (0.52, 0.8, 0.68), 2), ball((0, -0.1, 2.72), (0.48, 0.95, 0.56), 2), ball((0, -1.1, 2.85), (0.5, 0.72, 0.62), 2)]
    if grazing:
        neck, head = [(0, 1.4, 2.8), (0, 2.1, 2.1), (0, 2.5, 1.1)], ((0, 2.72, 0.75), (0.24, 0.3, 0.52))
    else:
        neck, head = [(0, 1.35, 2.95), (0, 1.8, 3.7), (0, 2.0, 4.5)], ((0, 2.35, 4.62), (0.24, 0.56, 0.28))
    s += [tube(neck, [0.46, 0.33, 0.23], 8), ball(*head, 2)]
    if stag:
        s.append(ball((0, 1.62, 3.2), (0.42, 0.44, 0.72), 2))
    for k in (-1, 1):
        s += [ball((k * 0.28, -1.25, 2.4), (0.26, 0.42, 0.7), 2), ball((k * 0.26, 0.95, 2.35), (0.22, 0.32, 0.6), 2)]
    skin = fused(s, 0.11, 1)
    m.add(skin, coat, top="#b57f52", low=belly, sharp=88, tris=460)
    for k in (-1, 1):
        for y, knee in ((1.05 + 0.12 * k, 0.1), (-1.4 - 0.15 * k, -0.22)):
            m.add(tube([(k * 0.27, y, 2.1), (k * 0.27, y + knee, 1.15), (k * 0.27, y + knee * 0.3, 0)], [0.17, 0.1, 0.09], 5), coat, low=dark, sharp=80)
        hy, hz = head[0][1] - 0.3, head[0][2] + (0.25 if not grazing else 0.45)
        m.add(tube([(k * 0.16, hy, hz), (k * 0.5, hy - 0.12, hz + 0.24)], [0.13, 0.03], 5), coat, sharp=80)
        if stag:
            m.add(tube(curve([(k * 0.12, hy, hz), (k * 0.6, hy - 0.45, hz + 0.75), (k * 0.85, hy - 0.2, hz + 1.5), (k * 0.6, hy + 0.15, hz + 2.1)], 6), [0.1, 0.09, 0.08, 0.07, 0.06, 0.03], 4), "#c9b694", sharp=60)
            for t, u in (((0.35, -0.2, 0.4), (0.4, 0.45, 0.7)), ((0.75, -0.38, 1.1), (0.8, 0.3, 1.45)), ((0.82, -0.1, 1.6), (1.15, -0.3, 2.1))):
                m.add(tube([(k * t[0], hy + t[1], hz + t[2]), (k * u[0], hy + u[1], hz + u[2])], [0.07, 0.03], 4), "#c9b694")
    m.add(ball((0, -1.82, 2.95), (0.24, 0.12, 0.34), 1), "#eadfc8", patchy=0, sharp=88)
    m.tris = 900


def Yew(m):
    """A yew as old as the graves: a fluted stem as thick as a hut, a low dark spreading crown; 24 tall"""
    bark, low = "#7a5340", "#4a3128"
    for i in range(6):
        a = i * math.tau / 6
        c, s = math.cos(a), math.sin(a)
        m.add(tube(curve([(2.4 * c, 2.4 * s, -0.5), (1.5 * c, 1.5 * s, 3), (1.2 * math.cos(a + 0.6), 1.2 * math.sin(a + 0.6), 6.5), (4.6 * math.cos(a + 0.9), 4.6 * math.sin(a + 0.9), 11)], 6), [1.4, 1.2, 1.1, 1.0, 0.7, 0.4], 6), bark, low=low, sharp=50)
    foliage(m, [((0, 0, 17.5), (6.4, 6, 5.6), 70), ((7, 1.5, 12.4), (5.6, 5, 3.8), 50), ((-6.6, 2, 12.8), (5.6, 5, 4), 50), ((1.5, 7, 12), (5, 4.8, 3.6), 44), ((-1, -6.8, 12.6), (5.2, 4.8, 3.8), 44)], YEW, 11)
    m.tris = 1500


# ---- the picture

SUN_AZ, SUN_UP = 86, 17  # degrees left of the way we look, and over the horizon
A = math.radians(SUN_AZ)
TO_SUN = np.array((math.sin(A), -math.cos(A), 0.0))  # we look along -Y, left is +X
GOLD, ROSE, BLUE = "#ffd9a0", "#eec3b4", "#7fa6d2"
FLOOR = 25.0


def math_(n, op, *values):
    x = n.nodes.new("ShaderNodeMath")
    x.operation = op
    for i, v in enumerate(values):
        if hasattr(v, "links"):
            n.links.new(v, x.inputs[i])
        else:
            x.inputs[i].default_value = v
    return x.outputs[0]


def air(n, way):
    """The colour of the far air in a direction: rose, and gold towards the sun"""
    dot = n.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    n.links.new(way, dot.inputs[0])
    dot.inputs[1].default_value = TO_SUN
    share = math_(n, "POWER", math_(n, "MULTIPLY_ADD", dot.outputs["Value"], 0.5, 0.5), 3.0)
    mix = n.nodes.new("ShaderNodeMixRGB")
    n.links.new(share, mix.inputs[0])
    mix.inputs[1].default_value, mix.inputs[2].default_value = (*linear(ROSE), 1), (*linear(GOLD), 1)
    return mix.outputs[0]


def material(name, glow=0.0, colour=None, alpha=1.0, rough=0.9):
    """As in the kit, but the air lies low: a mist on the ground and a thin haze over all"""
    P.HAZE[0] = 0
    m = kit_material(name, glow, colour, alpha, rough)
    n = m.node_tree
    out = n.nodes["Material Output"]
    skin = out.inputs[0].links[0].from_socket
    cam, geo, eye, noise_ = (n.nodes.new("ShaderNode" + k) for k in ("CameraData", "NewGeometry", "LightPath", "TexNoise"))
    split, spread = n.nodes.new("ShaderNodeSeparateXYZ"), n.nodes.new("ShaderNodeMapping")
    n.links.new(geo.outputs["Position"], split.inputs[0])
    n.links.new(geo.outputs["Position"], spread.inputs[0])
    spread.inputs["Scale"].default_value = (0.008, 0.014, 0.02)
    n.links.new(spread.outputs[0], noise_.inputs["Vector"])
    noise_.inputs["Detail"].default_value = 3
    z, d = math_(n, "MAXIMUM", split.outputs[2], FLOOR - 25), cam.outputs["View Distance"]
    tall = 15.0
    here = math.exp(-(EYE[2] - FLOOR) / tall)
    fall = math_(n, "DIVIDE", math_(n, "SUBTRACT", z, EYE[2] + 0.013), tall)
    there = math_(n, "EXPONENT", math_(n, "MULTIPLY", math_(n, "SUBTRACT", z, FLOOR), -1 / tall))
    low = math_(n, "DIVIDE", math_(n, "SUBTRACT", here, there), fall)  # mean thickness between the eye and the thing
    drift = math_(n, "MULTIPLY_ADD", noise_.outputs[0], 2.6, -0.45)
    far = math_(n, "MAXIMUM", math_(n, "SUBTRACT", d, 70), 0)
    thick = math_(n, "ADD", math_(n, "MULTIPLY", math_(n, "MULTIPLY", low, math_(n, "MAXIMUM", drift, 0.15)), MIST), math_(n, "MULTIPLY", far, HAZE / 300))
    share = math_(n, "SUBTRACT", 1, math_(n, "EXPONENT", math_(n, "MULTIPLY", math_(n, "MULTIPLY", far, thick), -1)))
    if glow:
        share = math_(n, "MULTIPLY", share, 0.55)
    share = math_(n, "MULTIPLY", math_(n, "MINIMUM", share, 0.96), eye.outputs["Is Camera Ray"])
    way = n.nodes.new("ShaderNodeVectorMath")
    way.operation = "SCALE"
    way.inputs[3].default_value = -1
    n.links.new(geo.outputs["Incoming"], way.inputs[0])
    veil, mixed = n.nodes.new("ShaderNodeEmission"), n.nodes.new("ShaderNodeMixShader")
    n.links.new(air(n, way.outputs[0]), veil.inputs[0])
    for a, b in ((share, 0), (skin, 1), (veil.outputs[0], 2)):
        n.links.new(a, mixed.inputs[b])
    n.links.new(mixed.outputs[0], out.inputs[0])
    return m


kit_material, P.vertex_material = P.vertex_material, material


def soft(name, colour, strength):
    """Smoke: thin at its rim"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n = m.node_tree
    see, veil, mixed, rim = (n.nodes.new("ShaderNode" + k) for k in ("BsdfTransparent", "Emission", "MixShader", "LayerWeight"))
    rim.inputs[0].default_value = 0.35
    veil.inputs[0].default_value = (*linear(colour), 1)
    n.links.new(math_(n, "MULTIPLY", math_(n, "POWER", math_(n, "SUBTRACT", 1, rim.outputs["Facing"]), 2.5), strength), mixed.inputs[0])
    n.links.new(see.outputs[0], mixed.inputs[1])
    n.links.new(veil.outputs[0], mixed.inputs[2])
    n.links.new(mixed.outputs[0], n.nodes["Material Output"].inputs[0])
    return m


def sky(size, samples):
    P.SUN.update(angle=(90 - SUN_UP, 0, 0), colour=tuple(linear("#ffc98c")), power=5.2)
    P.light(size, samples)
    s = bpy.context.scene
    s.cycles.transparent_max_bounces = 24
    sun = bpy.data.objects["sun"]
    up = math.radians(SUN_UP)
    d = Vector((*(TO_SUN[:2] * math.cos(up)), math.sin(up)))
    sun.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    sun.data.angle = math.radians(1.5)
    n = s.world.node_tree
    back = n.nodes["Background"]
    at = n.nodes.new("ShaderNodeTexCoord").outputs["Generated"]
    split = n.nodes.new("ShaderNodeSeparateXYZ")
    n.links.new(at, split.inputs[0])
    z = math_(n, "MAXIMUM", split.outputs[2], 0)
    high = n.nodes.new("ShaderNodeMixRGB")
    n.links.new(math_(n, "SUBTRACT", 1, math_(n, "EXPONENT", math_(n, "MULTIPLY", z, -3.3))), high.inputs[0])
    n.links.new(air(n, at), high.inputs[1])
    high.inputs[2].default_value = (*linear(BLUE), 1)
    # long thin clouds, lit from below
    flat, streak = n.nodes.new("ShaderNodeMapping"), n.nodes.new("ShaderNodeTexNoise")
    flat.inputs["Scale"].default_value = (2.2, 2.2, 15)
    flat.inputs["Rotation"].default_value = (0, 0.09, 0)
    n.links.new(at, flat.inputs[0])
    n.links.new(flat.outputs[0], streak.inputs["Vector"])
    streak.inputs["Detail"].default_value = 5
    cloud = n.nodes.new("ShaderNodeMapRange")
    cloud.inputs["From Min"].default_value, cloud.inputs["From Max"].default_value, cloud.inputs["To Max"].default_value = 0.5, 0.78, 0.75
    n.links.new(streak.outputs[0], cloud.inputs[0])
    lit = n.nodes.new("ShaderNodeMixRGB")
    n.links.new(math_(n, "MULTIPLY", cloud.outputs[0], math_(n, "MINIMUM", math_(n, "MULTIPLY", z, 7), 1)), lit.inputs[0])
    n.links.new(high.outputs[0], lit.inputs[1])
    lit.inputs[2].default_value = (*linear("#ffdcc4"), 1)
    n.links.new(lit.outputs[0], back.inputs[0])
    back.inputs[1].default_value = 1.0


def along(X, Z, way):
    """Distance from each place to a way of points"""
    best = np.full(X.shape, 1e9)
    W = curve([(x, z, 0) for x, z in way], 40)[:, :2]
    for (ax, az), (bx, bz) in zip(W, W[1:]):
        dx, dz = bx - ax, bz - az
        t = np.clip(((X - ax) * dx + (Z - az) * dz) / (dx * dx + dz * dz + 1e-9), 0, 1)
        best = np.minimum(best, np.hypot(X - ax - t * dx, Z - az - t * dz))
    return best


# Where things are, in the game's x and z. We look south, east and the sunrise are on the left.
CAMERA, LOOK, FOV = (398, 1046), (392, 1300), 64
CROWN, TURN, BIG = (252, 1322), -9, 1.13  # the great sleeper lies from here to the east
CIRCLE, GOLEM = (397, 1194), (430, 1130)
ROAD = [(362, 1020), (380, 1075), (399, 1130), CIRCLE, (396, 1240), (390, 1300)]
LANE = [(397, 1124), (366, 1146), (342, 1172), (326, 1204), (318, 1236)]
RIDGES = [  # crown x, z, scale, turned, foot sunk
    (632, 1505, 1.15, 3, 4), (512, 1730, 2.2, -4, 10), (-90, 1800, 1.9, 5, 12),
]


def land(path):
    s = json.load(open(path))
    side, step = s["side"], s["step"]
    H0 = gaussian_filter(np.array(s["heights"], float).reshape(side, side), 1.0)
    fine_ = 1.7
    x, z = np.arange(20, 820, fine_), np.arange(1030, 1520, fine_)
    x, z = np.r_[np.arange(s["x"], 20, 8), x, np.arange(820, s["x"] + (side - 1) * step, 8)], np.r_[np.arange(s["z"], 1030, 8), z, np.arange(1520, s["z"] + (side - 1) * step, 8)]
    X, Z = np.meshgrid(x, z)
    H = map_coordinates(H0, [(Z - s["z"]) / step, (X - s["x"]) / step], order=3, mode="nearest")
    # the wide valley goes on behind him, rising slowly (today a table of rock lies there)
    behind = np.clip((Z - 1390) / 70, 0, 1) * np.clip((X + 150) / 90, 0, 1)
    H = H + (np.minimum(H, 27 + (Z - 1390) * 0.035) - H) * behind
    # the valley floor is even; turf has crept up his side
    valley = np.exp(-(np.maximum(np.abs(X - 405) - 170, 0) / 60) ** 2 - (np.maximum(np.abs(Z - 1230) - 170, 0) / 45) ** 2)
    H = H + (26 - H) * valley
    c, q = math.cos(math.radians(TURN)), math.sin(math.radians(TURN))
    U, W = (X - CROWN[0]) * c - (Z - CROWN[1]) * q, (X - CROWN[0]) * q + (Z - CROWN[1]) * c
    dx, dz = np.maximum(np.abs(U - 142 * BIG) - 138 * BIG, 0), np.maximum(np.abs(W) - 40 * BIG, 0)
    H = H + 9 * np.exp(-(np.hypot(dx, dz) / 15) ** 2)
    flat = np.c_[X.ravel(), Z.ravel(), np.zeros(X.size)]
    big, small, tiny = (_noise(flat, wide, k).reshape(X.shape) for k, wide in ((1, 55), (2, 11), (3, 3.6)))
    H = H + big * 1.6 * (1 - np.exp(-(np.hypot(X - CIRCLE[0], Z - CIRCLE[1]) / 40) ** 4)) + small * 0.25
    slope = np.hypot(np.gradient(H, axis=1) / np.gradient(X, axis=1), np.gradient(H, axis=0) / np.gradient(Z, axis=0))
    C = np.tile(linear("#86a552"), (*X.shape, 1))

    def over(colour, share):
        nonlocal C
        C = C + (linear(colour) - C) * np.clip(share, 0, 1)[..., None]

    over("#b3b566", big * 1.3 + 0.12)
    over("#648a45", -big * 1.4 + small * 0.4 + tiny * 0.35)
    over("#aea189", (slope - 0.75) * 2.2 + small * 0.5)
    road = np.minimum(along(X, Z, ROAD) / 6.2, along(X, Z, LANE) / 4.0)
    over("#c3b48f", (1.35 - road + small * 0.5 + tiny * 0.5) * 5)
    over("#ddd2ba", (1.05 - road + small * 0.45 + tiny * 0.45) * 7)
    H = H - 0.5 * np.clip(1.2 - road, 0, 1)
    look = lambda px, pz: float(map_coordinates(H, [[np.interp(pz, z, np.arange(len(z)))], [np.interp(px, x, np.arange(len(x)))]], order=1)[0])
    w, h = len(x), len(z)
    a = (np.arange(w - 1) + np.arange(h - 1)[:, None] * w).ravel()
    T = np.r_[np.c_[a, a + w, a + 1], np.c_[a + 1, a + w, a + w + 1]]
    return P.flip(np.stack([X, H, Z], -1).reshape(-1, 3)), T, np.clip(C.reshape(-1, 3), 0, 1), look, road, (X, Z)


EYE, MIST, HAZE = [0, 0, 0], 0.011, 0.00085


def picture(path, out, size, samples):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    V, T, C, ground, road, (X, Z) = land(path)
    EYE[:] = P.flip((CAMERA[0], 26 + 25, CAMERA[1]))[0]
    solid, neon, warm = material("solid"), material("neon", 2.6), material("warm", 1.7)
    P.place(P.data("ground", V, T, C, solid))
    store = {}

    def make(build, key=None, **how):
        key = key or build.__name__
        if key not in store:
            m = Model(key)
            build(m, **how)
            store[key] = [P.data(n, *P.split(mesh), (warm if key.startswith(("House", "Hall")) else neon) if glows else solid, P.split.N) for n, mesh, glows in m.finished()]
            print(key, [len(d.polygons) for d in store[key]])
        return store[key]

    def put(things, x, z, turn=0, scale=1.0, sunk=0.0, y=None):
        frame = Matrix.Translation(P.flip((x, (ground(x, z) if y is None else y) - sunk, z))[0]) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Scale(scale, 4)
        for d in things:
            P.place(d, frame)

    # -- the sleepers
    giant = make(Body) + make(Hands) + make(Pillow) + make(Growth)
    m = Model("Head")
    Head(m)
    m.parts = [lying(p) for p in m.parts]
    face = m.finished()
    giant += [P.data(n, *P.split(mesh), solid, P.split.N) for n, mesh, _ in face]
    print("Head", len(giant[-1].polygons))
    m = Model("Marks")
    brow = face[0][1]
    top = np.array(lying(Mesh([(0, 0, 0), (0, 1, 0), (1, 0, 0), (0, 0, 1), (0, 0, 18)], [(0, 1, 2)])).V)
    carve(m, BVHTree.FromPolygons(brow.V.tolist(), brow.T.tolist()), top[4], top[0] - top[1], top[2] - top[0], top[3] - top[0], 9, 4, 0.07)
    marks = [P.data("marks", *P.split(mesh), neon, P.split.N) for _, mesh, glows in m.finished() if glows]
    put(giant + marks, *CROWN, TURN, BIG, y=23)
    for x, z, scale, turn, sunk in RIDGES:
        put(giant, x, z, turn, scale, sunk, y=ground(x + 140 * scale * math.cos(math.radians(turn)), z))

    # -- the avenue and the circle
    put(make(RingFloor), *CIRCLE)
    for i in range(9):
        a = (i + 0.5) * math.tau / 9
        x, z = CIRCLE[0] + 33 * math.sin(a), CIRCLE[1] - 33 * math.cos(a)
        if along(np.array([x]), np.array([z]), ROAD)[0] < 7:
            continue
        put(make(menhir, f"Ring{i}", tall=(23, 26, 21, 25)[i % 4], seed=70 + i, runes=(i, i + 2), lean=0.6 * math.sin(i * 2)), x, z, 14 * math.sin(i * 2.3))
    way = curve([(x, z, 0) for x, z in ROAD], 200)[:, :2]
    run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(way, axis=0), axis=1))]
    k = 0
    for s in np.arange(112, run[-1] - 6, 22):
        at = np.array([np.interp(s, run, way[:, j]) for j in (0, 1)])
        go = np.array([np.interp(s + 2, run, way[:, j]) for j in (0, 1)]) - at
        go /= np.linalg.norm(go)
        for side in (-1, 1):
            k += 1
            p = at + side * 16.5 * np.array((-go[1], go[0]))
            if np.hypot(*(p - CIRCLE)) < 44 or np.hypot(*(p - GOLEM)) < 27:
                continue
            put(make(menhir, f"Stone{k % 5}", tall=(25, 29, 22, 27, 24)[k % 5], seed=80 + k % 5, runes=((1,), (4,), (3, 0), (2,), (5, 1))[k % 5], lean=(-1.2, 0.8, 1.4, -0.6, 0.3)[k % 5]), *p, 12 * math.sin(k * 2.1), 1 + 0.12 * math.sin(k * 1.3), 1)

    # -- the keepers' hamlet under his shoulder
    houses = [  # x, z, turn (0: the door looks to us), kind
        (335, 1203, 25, 0), (309, 1196, -35, 1), (299, 1218, -12, 2), (324, 1228, 10, 1), (357, 1236, 30, 2), (283, 1236, -20, 0), (300, 1246, 8, 1)]
    kinds = (dict(seed=1), dict(long=13.5, wide=9.5, wall=4.8, ridge=12.2, seed=2, turf=False), dict(long=10, wide=8.4, wall=4.0, ridge=10.2, seed=3, lit=(2.9,)))
    for x, z, turn, kind in houses:
        put(make(House, f"House{kind}", **kinds[kind]), x, z, turn, sunk=0.2)
    put(make(Hall), 342, 1246, 112)
    smoke = soft("smoke", "#f3e2d8", 0.2)
    rng = np.random.default_rng(4)
    for x, z in ((303, 1219), (286, 1237)):
        y = ground(x, z) + 14
        for i in range(9):
            r = 0.9 + i * 0.42
            b = ball(r=1, detail=3)
            b = rough_(b, 0.7, 0.35, i)
            d = P.data("smoke", b.V, b.T, np.ones((len(b.V), 3)), smoke)
            P.place(d, Matrix.Translation(P.flip((x - i * i * 0.13, y + i * 2.5, z))[0]) @ Matrix.Diagonal((r * 1.2, r, r * 1.7, 1)))
    put(make(Work), 336, 1163, 20)
    for i, (x, z, turn) in enumerate(((326, 1158, 100), (342, 1155, 180), (347, 1168, -60), (324, 1185, 30), (321, 1187, 200), (347, 1180, 150), (391, 1186, 90), (404, 1201, 200))):
        put(make(Keeper, f"Keeper{i % 3}", cloth=("#7a6a58", "#8b4f3d", "#5d6a70")[i % 3], reach=(1.0, 0, 0.4)[i % 3]), x, z, turn, 1.0)
    for x, z, turn in ((350, 1194, -35), (357, 1203, -50), (311, 1180, 12), (301, 1183, 18)):
        put(make(Wall), x, z, turn)

    # -- yews, deer, the golem
    for x, z, turn, scale in ((286, 1190, 0, 1.15), (512, 1246, 80, 1.1), (518, 1222, 200, 0.85), (246, 1240, 130, 1.2), (560, 1270, 30, 1.2), (590, 1205, 300, 1.3)):
        put(make(Yew), x, z, turn, scale, 0.4)
    for i, (x, z, turn) in enumerate(((373, 1108, 110), (364, 1114, 50), (369, 1122, 200), (357, 1111, 150))):
        put(make(Deer, f"Deer{(i > 0) + (i % 2)}", stag=i == 0, grazing=i % 2 == 1), x, z, turn, 1.15)
    P.golem(GOLEM[0], ground(*GOLEM) - 0.3, GOLEM[1], 4.3, 157, solid)

    # -- short grass and small white flowers near us
    rng = np.random.default_rng(9)
    blades, flowers = [], []
    for kind in range(3):
        m = Model(f"Tuft{kind}")
        for i in range(9):
            a, r = rng.uniform(0, math.tau), rng.uniform(0, 0.8)
            m.add(drum((r * math.cos(a), r * math.sin(a), -0.1), 0.13, rng.uniform(0.8, 1.9), 0, sides=3, turn=(rng.uniform(-28, 28), rng.uniform(-28, 28), 0)), "#8fae55", top="#c3c970", low="#648a45", patchy=0.2)
        if kind == 2:
            for i in range(4):
                m.add(ball((rng.uniform(-0.9, 0.9), rng.uniform(-0.9, 0.9), rng.uniform(1.0, 1.5)), (0.24, 0.24, 0.15), 1), "#f6f0e2", patchy=0)
        m.shaded = 0.2
        blades.append([P.data(n, *P.split(mesh), solid, P.split.N) for n, mesh, _ in m.finished()])
    count = 0
    while count < 5000:
        d = 22 + 150 * rng.random() ** 1.4
        a = math.radians(rng.uniform(-38, 38))
        x, z = CAMERA[0] + d * math.sin(a), CAMERA[1] + d * math.cos(a)
        clump = _noise([(x, z, 0)], 14, 6)[0]
        if clump < rng.uniform(-0.35, 0.3) or min(along(np.array([x]), np.array([z]), ROAD)[0] / 6.2, along(np.array([x]), np.array([z]), LANE)[0] / 4) < 1.15 or np.hypot(x - CIRCLE[0], z - CIRCLE[1]) < 28:
            count += 0.2
            continue
        put(blades[2 if clump > 0.34 else rng.integers(2)], x, z, rng.uniform(0, 360), rng.uniform(0.42, 0.8))
        count += 1

    sky(size, samples)
    for x, z, y, power, colour, r in ((*CIRCLE, 7, 26000, RUNE, 6), (312, 1186, 6, 3000, "#ffb45e", 2), (333, 1191, 5, 2500, "#ffb45e", 2)):
        lamp = bpy.data.objects.new("lamp", bpy.data.lights.new("lamp", "POINT"))
        lamp.data.energy, lamp.data.color, lamp.data.shadow_soft_size = power, linear(colour), r
        lamp.location = P.flip((x, ground(x, z) + y, z))[0]
        bpy.context.collection.objects.link(lamp)
    P.camera(EYE, P.flip((LOOK[0], EYE[2] + TILT, LOOK[1]))[0], FOV)
    P.shoot(out)


TILT = -14

if __name__ == "__main__":
    args = sys.argv[1:]
    given = lambda name, usual: args[args.index(name) + 1] if name in args else usual
    picture(args[0], args[1], tuple(int(v) for v in given("--size", "1600x900").split("x")), int(given("--samples", 24)))
