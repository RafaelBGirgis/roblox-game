"""Concept picture of the Weeping Fen: the Weeping One sits with his head on his arms, and his tears are the fen.

    HAMLETS=0 lune run tests/preview/world_view.luau /tmp/fen/a.json -1150 350 640 Fen
    /tmp/bv/bin/python art/concept/fen.py [out.jpg] [--size 1600x900] [--samples 24] [--only sleeper]

The functions with a capital letter are models as in art/world: foot at 0,0,0, looking along +Y, 1 unit = 1 stud.
"""
import json, math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "kit"), os.path.join(HERE, "..", "world")]
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import model as K
import picture as P
import rest as R
from model import *

DATA = "/tmp/fen/a.json"
WATER = 0.5  # the fen's own water, above the rivers
RUNE = "#7fe6f2"
STONE, STONE_TOP, STONE_LOW = "#b3a58b", "#cfc2a4", "#7f745f"
DAMP, DAMP_TOP, DAMP_LOW = "#66803c", "#8fa04c", "#43592f"  # moss that has had a thousand years of rain
THATCH, THATCH_TOP, THATCH_LOW = "#9c8350", "#bfa66c", "#665334"
TIMBER, TIMBER_LOW, BOARD = "#5f4833", "#3b2d22", "#8b7355"
DAUB, DAUB_LOW = "#cdbd9c", "#94846a"
CLAY, CLAY_LOW = "#a9684a", "#74452f"
GOLD = "#ff9f42"
# rest.py lays out the boulders; here with the moss of the fen
R.MOSS, R.MOSS_TOP, R.MOSS_LOW = DAMP, DAMP_TOP, DAMP_LOW

HEAD_AT, HEAD_TURN, HEAD_SIZE = np.array((3.0, 50.0, 127.0)), (-22, 8, -6), 1.12


# ---- the sleeper


def capsule(points, radii, count=9, sides=14):
    P_ = curve(points, count)
    r = np.interp(np.linspace(0, 1, count), np.linspace(0, 1, len(radii)), radii)
    return merged(tube(P_, r, sides), ball(P_[0], r[0], 2), ball(P_[-1], r[-1], 2))


ARM_R = [(64, -2, 102), (74, 34, 86), (62, 62, 80)], [(62, 62, 80), (20, 80, 85), (-24, 82, 82)]
ARM_L = [(-64, -2, 102), (-74, 32, 84), (-60, 58, 76)], [(-60, 58, 76), (-16, 64, 80), (26, 62, 82)]


def sleeper_body():
    """Torso, arms and legs apart: each is laid out in boulders of its own, so that the limbs stay clear of each other"""
    torso = [
        rock((0, -24, 24), (98, 82, 66), 1, cuts=20),
        rock((0, -32, 60), (100, 76, 70), 2, cuts=20),
        rock((0, -20, 96), (118, 74, 58), 3, cuts=20),
        rock((0, -4, 112), (72, 56, 40), 4),
        rock((0, 14, 108), (46, 44, 38), 5),
    ]
    for s in (-1, 1):
        torso.append(rock((s * 57, -6, 101), (52, 56, 50), 6 + s, cuts=16))
    limbs = []
    for s in (-1, 1):
        limbs.append([capsule([(s * 27, -6, 24), (s * 40, 26, 46), (s * 45, 54, 55)], [24, 21, 19]), rock((s * 45, 62, 54), (42, 42, 38), 9 + s)])
        limbs.append([capsule([(s * 45, 62, 48), (s * 46, 62, 26), (s * 44, 58, 6)], [17, 17.5, 13]), rock((s * 46, 78, 3), (34, 58, 20), 11 + s)])
    for upper, fore in (ARM_R, ARM_L):
        limbs.append([capsule(upper, [21, 17, 15])])
        limbs.append([capsule(fore, [15.5, 14, 10]), rock(fore[2], (27, 22, 19), 15)])
    # four fingers of the upper hand, hanging loose over the other arm
    x, y, z = ARM_R[1][2]
    for k in range(4):
        a, long = (x - 7 + k * 1.2, y + 9 - k * 6.4, z + 3 - k * 0.8), (15, 18, 17, 13)[k]
        limbs[5].append(capsule([a, (a[0] - 9, a[1] + 1.5, a[2] - 1), (a[0] - 14, a[1] + 2, a[2] - long * 0.55), (a[0] - 14.5, a[1] + 1, a[2] - long)], [4.4, 4.2, 3.9, 3.0], 8, 9))
    return torso, limbs


def face_skin():
    """The head round 0,0,0, face to +Y: heavy brow drawn up in the middle, eyes closed, mouth at rest"""
    parts = [rock((0, -4, 8), (60, 56, 48), 1, cuts=18), rock((0, 4, -13), (52, 44, 34), 2, cuts=14), rock((0, 11, -2), (52, 32, 42), 3, cuts=12), rock((0, 19, -28), (26, 17, 14), 8)]
    m = fused(parts, 1.1, 2)
    for s in (-1, 1):  # sockets
        d = (m.V - (s * 13.5, 26, 1.5)) / (11.5, 12, 8.5)
        m.V[:, 1] -= 9.5 * np.exp(-(d**2).sum(1)) * (m.V[:, 1] > 5)
    more = [m, tube(curve([(0, 24, 13), (0, 27.5, 6), (0, 31, -3), (0, 32.5, -8)], 7), np.linspace(3.6, 5.0, 7), 9), ball((0, 30.5, -9.5), (6.2, 5, 4.2), 2)]
    for s in (-1, 1):
        for k, (a, b, c, d, e, g) in enumerate(((7.5, 26.6, 16.5, 13, 9, 7), (19.5, 23.0, 12.0, 15, 10, 7.4))):  # two slabs of brow, falling to the outside
            more.append(rock((0, 0, 0), (d, e, g), 21 + k + s, cuts=12).moved((s * a, b, c), (0, s * (16 + 8 * k), -s * (8 + 18 * k))))
        more.append(ball((s * 13.6, 20.6, 1.6), (9.6, 6.6, 7.2), 3))
        more.append(ball((s * 5, 28.4, -10.4), (3.6, 4, 3), 2))
        more.append(rock((s * 18, 18, -12.5), (20, 18, 17), 31 + s, cuts=12))
        more.append(rock((s * 30, -4, 0), (9, 17, 23), 4 + s))
    more.append(tube(curve([(-11, 22.5, -21.6), (-5, 26.4, -19.0), (0, 27.4, -19.2), (5, 26.4, -19.0), (11, 22.5, -21.6)], 7), [1.2, 2.2, 2.6, 2.4, 2.6, 2.2, 1.2], 7))
    more.append(tube(curve([(-8, 23, -22.8), (-4, 26, -23), (0, 26.6, -23.2), (4, 26, -23), (8, 23, -22.8)], 7), [1.2, 2.2, 2.7, 2.8, 2.7, 2.2, 1.2], 7))
    return rough_(fused(more, 0.75, 1), 7, 0.9, 4)


def onto(tree, x, z, lift=0.0, start=200):
    """Where a line from the front (+Y) meets the skin"""
    hit = tree.ray_cast(Vector((x, start, z)), Vector((0, -1, 0)))
    return None if hit[0] is None else np.array(hit[0]) + np.array(hit[1]) * lift


def tree_of(mesh):
    return BVHTree.FromPolygons(mesh.V.tolist(), mesh.T.tolist())


ROUND = [(0.45 * math.sin(a), 1.1 + 0.45 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 13)]
SIGNS = [  # each a few strokes in a field 1 wide and 1.6 high; signs of rain and sleep, no letters
    [[(-0.5, 1.5), (0, 1.1), (0.5, 1.5)], [(-0.5, 1.0), (0, 0.6), (0.5, 1.0)], [(-0.5, 0.5), (0, 0.1), (0.5, 0.5)]],
    [ROUND[2:12], [(-0.5, 0.35), (-0.17, 0.05), (0.17, 0.35), (0.5, 0.05)]],
    [[(0, 1.6), (0.42, 0.75), (0, 0.35), (-0.42, 0.75), (0, 1.6)], [(-0.5, 0), (0.5, 0)]],
    [ROUND, [(0, 1.18), (0, 1.02)]],
    [[(-0.5, 1.3), (-0.17, 1.6), (0.17, 1.3), (0.5, 1.6)], [(0, 1.15), (0, 0)], [(-0.4, 0.6), (-0.4, 0.1)], [(0.4, 0.6), (0.4, 0.1)]],
    [[(0, 0), (0.45, 0.8), (0, 1.6), (-0.45, 0.8), (0, 0)]],
]


def rune(m, tree, at, size, sign, turn=0.0, wide=0.6):
    c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    for stroke in SIGNS[sign % len(SIGNS)]:
        pts = []
        for (a, b), (d, e) in zip(stroke, stroke[1:]):
            for t in np.linspace(0, 1, 5):
                x, z = (a + (d - a) * t) * size, (b + (e - b) * t - 0.8) * size
                p = onto(tree, at[0] + x * c - z * s, at[1] + x * s + z * c, 0.15)
                if p is not None and (not pts or np.linalg.norm(p - pts[-1]) > 0.05):
                    pts.append(p)
        if len(pts) > 1:
            m.glow(tube(pts, wide, 4), RUNE)


def pelt(m, skin, least, thick, tris, seed, keep=None, tear=0.4):
    """Moss and grass that has grown over whatever looks up: a lifted, torn piece of the skin itself"""
    skin = fused([skin], 3.0, 3)
    N = skin.normals()
    n = K._noise(skin.V, 17, seed) + 0.6 * K._noise(skin.V, 6, seed + 1)
    want = N[:, 2] + tear * n - least
    if keep is not None:
        want = np.where(keep(skin.V), want, -1)
    T = skin.T[(want[skin.T] > 0).all(1)]
    used, index = np.unique(T, return_inverse=True)
    lift = np.clip(want[used] * 6, -0.2, 1)[:, None] * thick
    me = Mesh(skin.V[used] + N[used] * (lift - 0.2) - (0, 0, 0.2), index.reshape(-1, 3))
    me = lighter(me, tris)
    me = paint(me, DAMP, top=DAMP_TOP, low=DAMP_LOW, patchy=0.5, seed=seed, sharp=80)
    m.add(me)


def strands(m, skin, middle, seed):
    """Beards of moss that hang from the sides of his head, his elbows and his shoulders"""
    rng, tree = np.random.default_rng(seed), tree_of(skin)
    for s in (-1, 1):
        for k in range(17):
            y = middle[1] - 26 + k * 2.1
            hit = tree.ray_cast(Vector((middle[0] + s * 90, y, middle[2] + 19 - 0.25 * k + rng.uniform(-3, 3))), Vector((-s, 0, 0)))
            if hit[0] is None:
                continue
            p, long = np.array(hit[0]), rng.uniform(12, 30) * (1 - k / 26)
            m.add(tube(curve([p + (-s * 1.2, 0, 3), p + (s * 1.0, 0, 0), p + (s * 1.8, 0.3, -long * 0.5), p + (s * 1.0, 0, -long)], 6), [1.2, 1.9, 1.7, 1.5, 1.0, 0.15], 4), DAMP, top=DAMP_TOP, low=DAMP_LOW, patchy=0.4, seed=k, sharp=80)


def Sleeper(m):
    """The Weeping One, 150 wide and 146 high: about 6,000 triangles"""
    torso, limbs = sleeper_body()
    look = dict(gap=0.02, bulge=0.035, colour=STONE, top=STONE_TOP, low=STONE_LOW, joint="#4b4a35")
    skins = [R.fitted(m, torso, 2.6, 27, each=26, core=260, deep=0.07, seed=3, mossy=0.5, **look)]
    for p in m.parts:  # deep in his lap it is dark and wet
        lap = np.clip((p.V[:, 1] + 22) / 24, 0, 1) * np.clip((96 - p.V[:, 2]) / 26, 0, 1) * np.clip((58 - np.abs(p.V[:, 0])) / 14, 0, 1)
        p.C *= 1 - 0.66 * lap[:, None] * (1, 0.86, 0.9)
    for i, parts in enumerate(limbs):
        skins.append(R.fitted(m, parts, 1.8, 20, each=26, core=90, deep=0.07, seed=20 + i, mossy=0.7, **look))
    face = face_skin().moved(HEAD_AT, HEAD_TURN, HEAD_SIZE)
    m.add(face, STONE, tris=1900, top=STONE_TOP, low="#97896f", moss=DAMP_TOP, mossy=0.86, sharp=38, patchy=0.35, seed=4)
    streak = m.parts[-1]  # the rain has run down his face: long dark stains, and darker under brow and jaw
    q = ((streak.V - HEAD_AT) @ rotation(*HEAD_TURN)) / HEAD_SIZE
    run = np.clip(K._noise(q * (1, 1, 0.12), 4.5, 9) * 2.2, 0, 1) * 0.35
    streak.C *= (1 - run)[:, None]
    for s in (-1, 1):  # wet where the tears go
        wet = np.exp(-(((q[:, 0] - s * 14) / 4.5) ** 2)) * (q[:, 2] < -3) * (q[:, 1] > 5)
        streak.C *= (1 - 0.45 * wet)[:, None]
    for k, (a, b, c) in enumerate((((-29, 8), (-14, 22), (-3, 30)), ((8, 30), (17, 21), (30, 12)), ((-30, -9), (-22, -14), (-14, -28)))):  # old cracks
        ft_ = tree_of(face_skin())
        pts = [onto(ft_, x, z, -0.1) for x, z in curve([(*a, 0), (*b, 0), (*c, 0)], 12)[:, :2] + np.random.default_rng(k).normal(0, 0.7, (12, 2))]
        pts = [p for p in pts if p is not None]
        m.add(tube(pts, np.interp(np.linspace(0, 1, len(pts)), [0, 0.5, 1], [0.7, 0.55, 0.12]), 4).moved(HEAD_AT, HEAD_TURN, HEAD_SIZE), "#4a4030", patchy=0, sharp=88)
    strands(m, face, HEAD_AT, 5)
    top = lambda p: rotation(*HEAD_TURN) @ (np.array(p, float) * HEAD_SIZE) + HEAD_AT
    pelt(m, skins[0], 0.5, 3.2, 900, 7)
    for i in range(5, 9):
        pelt(m, skins[i], 0.72, 1.6, 170, 30 + i)
    back = rotation(*HEAD_TURN)
    pelt(m, face, 0.62, 3.0, 420, 12, keep=lambda V: (((V - HEAD_AT) @ back)[:, 2] > 19 * HEAD_SIZE) | (((V - HEAD_AT) @ back)[:, 1] < -6))
    ft = tree_of(face_skin())
    for s in (-1, 1):  # closed lids: one long dark line, heavier in the middle
        pts = [onto(ft, s * (13.6 + 9.6 * u), 0.8 - 4.2 * (1 - u * u) - 1.4 * u, 0.75) for u in np.linspace(-1, 1, 9)]
        m.add(tube(pts, [0.4, 0.8, 1.15, 1.3, 1.35, 1.3, 1.15, 0.8, 0.4], 5).moved(HEAD_AT, HEAD_TURN, HEAD_SIZE), "#352d24", patchy=0, sharp=88)
    pts = [onto(ft, 10.5 * u, -21.0 - 1.6 * u * u, 0.6) for u in np.linspace(-1, 1, 9)]
    m.add(tube(pts, [0.3, 0.5, 0.65, 0.7, 0.7, 0.7, 0.65, 0.5, 0.3], 5).moved(HEAD_AT, HEAD_TURN, HEAD_SIZE), "#352d24", patchy=0, sharp=88)
    # carved signs: a short row on the upper forearm, one on his brow, three down a shin
    all_ = merged(*[Mesh(s.V, s.T) for s in skins], Mesh(face.V, face.T))
    tree = tree_of(all_)
    for i, x in enumerate((46, 38, 30)):
        p = np.interp(x, (20, 62), (85, 80))
        rune(m, tree, (x, p), 5.0, i, 5, 0.42)
    q = top((0, 28, 23))
    rune(m, tree, (q[0], q[2]), 5.5, 5, 7, 0.42)
    for i, z in enumerate((44, 33, 22)):
        rune(m, tree, (-46, z), 5.0, i + 2, 0, 0.42)
    m.tris = 9000
    m.shaded, m.reach = 0.6, 26
    m.skin = all_
    return all_


def tears(tree):
    """The two falls: over cheek and arm on the stone, then free into the pool. Lists of points in the sleeper's axes"""
    out = []
    for s in (-1, 1):
        a = rotation(*HEAD_TURN) @ np.array((s * 14, 24, -3.5)) * HEAD_SIZE + HEAD_AT
        x0, z0 = a[0], a[2]
        x1 = x0 + s * 3
        pts, front = [], -99
        for z in np.arange(z0, 66, -1.5):
            t = (z0 - z) / max(z0 - 66, 1)
            p = onto(tree, x0 + (x1 - x0) * t, z, 1.0 if z > 106 else 3.2)
            if p is None:
                continue
            front = max(front, p[1])
            pts.append((p[0], front if z < 97 else p[1], z))
        x, y, z = pts[-1]
        while z > 0:
            z -= 4
            pts.append((x, y + 1.2, z))
        out.append(np.array(pts))
    return out


# ---- the village


def beam(m, a, b, r=0.28, colour=TIMBER):
    m.add(tube([a, b], r, 4), colour, low=TIMBER_LOW, sharp=30, patchy=0.1)


def reedroof(long, wide, high, over=1.7, sag=0.35, seed=0):
    """A hipped roof of reed, thick at the eaves, ridge along X"""
    V, T = [], []
    n, k = 9, 6
    for lay, thick in ((0, 0.0), (1, -0.95)):
        for side in (-1, 1):
            for j in range(k):
                v = j / (k - 1)
                for i in range(n):
                    u = i / (n - 1) * 2 - 1
                    reach = (long / 2 + over) * (0.62 + 0.38 * v)
                    x = u * reach
                    y = side * v * (wide / 2 + over)
                    z = high * (1 - v) ** 0.92 - sag * math.sin(math.pi * v) - 0.25 * (1 - u * u) * (1 - v)
                    V.append((x, y, z + thick))
    def at(lay, side, j, i):
        return lay * 2 * n * k + side * n * k + j * n + i
    for lay in (0, 1):
        for side in (0, 1):
            for j in range(k - 1):
                for i in range(n - 1):
                    q = [at(lay, side, j, i), at(lay, side, j, i + 1), at(lay, side, j + 1, i + 1), at(lay, side, j + 1, i)]
                    if (side == 1) ^ (lay == 1):
                        q = q[::-1]
                    T += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
    for side in (0, 1):  # the thick rim at the eaves
        for i in range(n - 1):
            q = [at(0, side, k - 1, i), at(0, side, k - 1, i + 1), at(1, side, k - 1, i + 1), at(1, side, k - 1, i)]
            q = q if side == 0 else q[::-1]
            T += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
    for i in (0, n - 1):  # the hips
        for lay in (0,):
            for j in range(k - 1):
                q = [at(0, 0, j, i), at(0, 1, j, i), at(0, 1, j + 1, i), at(0, 0, j + 1, i)]
                q = q if i == 0 else q[::-1]
                T += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
    return rough_(Mesh(V, T), 1.6, 0.22, seed)


def Hut(m, long=11, wide=8, wall=5.0, high=6.2, stilt=5, seed=0, chimney=True):
    """A house on stilts: deck at 0, its door and eaves to +Y; daub between dark timbers under a deep roof of reed"""
    rng = np.random.default_rng(seed)
    L, W = long / 2, wide / 2
    for x in np.linspace(-L - 0.6, L + 0.6, 4):
        for y in (-W - 0.2, W + 2.6):
            beam(m, (x + rng.uniform(-0.3, 0.3), y, -stilt - 3), (x, y, 0), 0.42)
    beam(m, (-L, W + 2.5, -stilt), (-L * 0.4, W + 2.5, -0.4), 0.2)
    beam(m, (L, W + 2.5, -stilt), (L * 0.4, W + 2.5, -0.4), 0.2)
    for i, y in enumerate(np.linspace(-W - 0.3, W + 2.9, 9)):
        m.add(box((rng.uniform(-0.25, 0.25), y, -0.2), (long + 2.4, (wide + 3.2) / 9 * 0.92, 0.35), 0), BOARD, low=TIMBER, patchy=0.25, seed=i, sharp=20)
    # a foot of field stones, then daub
    m.add(rough_(fine(box((0, 0, 0.6), (long, wide, 1.3), 0.2), 0.5), 1.0, 0.28, seed), "#8e8a78", tris=150, low="#5f5d50", patchy=0.4, sharp=25)
    m.add(box((0, 0, wall / 2 + 0.6), (long - 0.5, wide - 0.5, wall - 0.6), 0), DAUB, low=DAUB_LOW, patchy=0.2, seed=seed)
    for x in (-L + 0.15, -L * 0.33, L * 0.33, L - 0.15):
        for y in (-W + 0.15, W - 0.15):
            beam(m, (x, y, 0.8), (x, y, wall + 0.3), 0.27)
    for y in (-W + 0.12, W - 0.12):
        beam(m, (-L, y, wall), (L, y, wall), 0.28)
        beam(m, (-L + 0.2, y, 1.3), (-L * 0.38, y, wall), 0.2)
        beam(m, (L - 0.2, y, 1.3), (L * 0.38, y, wall), 0.2)
    for x in (-L + 0.12, L - 0.12):
        beam(m, (x, 0, 0.9), (x, 0, wall + 1.5), 0.25)
        beam(m, (x, -W, 2.6), (x, W, 2.6), 0.22)
    m.add(box((0, W - 0.18, 2.0), (1.9, 0.3, 3.1), 0), "#4c3a2a", low=TIMBER_LOW, sharp=20)
    for s in (-1, 1):
        m.glow(box((s * L * 0.66, W - 0.12, 2.75), (1.35, 0.3, 1.3), 0), GOLD)
        for a, b in (((-0.75, 0), (0.75, 0)), ((0, -0.75), (0, 0.75))):
            c = np.array((s * L * 0.66, W + 0.1, 2.75))
            beam(m, c + (a[0], 0, a[1]), c + (b[0], 0, b[1]), 0.1)
    for s in (-1, 1):
        m.glow(box((s * (L - 0.2), -W * 0.45, 3.0), (0.3, 1.2, 1.1), 0), GOLD)
    roof = reedroof(long, wide, high, seed=seed).moved((0, 0, wall + 0.05))
    m.add(roof, THATCH, top=THATCH_TOP, low=THATCH_LOW, moss=DAMP_TOP, mossy=0.93, patchy=0.35, seed=seed, sharp=50)
    ridge = tube([(x, 0, wall + high + 0.1 - 0.25 * (1 - (x / L) ** 2)) for x in np.linspace(-L * 0.78, L * 0.78, 5)], 0.6, 6)
    m.add(ridge, THATCH_LOW, top=THATCH, patchy=0.3, sharp=60)
    if chimney:
        m.add(rough_(fine(box((L * 0.5, -W * 0.35, wall + high * 0.8), (1.7, 1.7, high * 0.9), 0.1), 0.5), 0.9, 0.2, seed + 3), "#7d7868", tris=90, low="#5b574c", patchy=0.3, sharp=25)
    # bundles of herbs under the eaves
    for i in range(7):
        x = -L + 0.7 + i * (long - 1.4) / 6
        if abs(x) < 1.2:
            continue
        c = ("#73854a", "#8c7f9c", "#a08a4a")[i % 3]
        m.add(lathe([(0, 0), (0.34, 0.25), (0.22, 0.95), (0.05, 1.3)], (x, W + 1.05, wall - 1.75), 5), c, low="#4b5a35", patchy=0.2)
    m.shaded = 0.5
    m.tris = 1100


def HutSmall(m):
    Hut(m, 8, 7, 4.0, 5.6, seed=5)


def HutLong(m):
    Hut(m, 15, 8.5, 4.6, 6.8, seed=9)


def Walk(m, long=12):
    """Planks on posts, `long` studs along Y, their top at 0"""
    rng = np.random.default_rng(int(long * 10))
    n = int(long / 0.85)
    for i in range(n):
        y = (i + 0.5) * long / n
        m.add(box((rng.uniform(-0.16, 0.16), y, -0.15 + rng.uniform(-0.05, 0.05)), (3.7, long / n * 0.86, 0.26), 0, (0, 0, rng.uniform(-3, 3))), BOARD, low=TIMBER, patchy=0.3, seed=i, sharp=20)
    for s in (-1, 1):
        beam(m, (s * 1.3, 0, -0.5), (s * 1.3, long, -0.5), 0.2)
        for y in (0.4, long / 2):
            beam(m, (s * 1.75, y, -8), (s * 1.75, y, 1.5 if y > 1 else 2.2), 0.24)
    m.shaded = 0.3
    m.tris = 700


def LampPost(m):
    beam(m, (0, 0, -6), (0.15, 0, 6.2), 0.22)
    beam(m, (0.1, 0, 5.9), (1.5, 0, 6.3), 0.15)
    m.add(box((1.4, 0, 5.75), (0.6, 0.6, 0.12), 0), TIMBER)
    m.add(drum((1.4, 0, 5.75), 0.5, 0.4, 0, 4), TIMBER)
    m.glow(box((1.4, 0, 5.25), (0.5, 0.5, 0.75), 0), GOLD)
    m.tris = 120


def BrickRack(m):
    """Bricks drying in rows under a reed lean-to; 12 long along X"""
    for x in (-6, -2, 2, 6):
        beam(m, (x, -1.8, 0), (x, -1.8, 3.6), 0.2)
        beam(m, (x, 1.8, 0), (x, 1.8, 4.8), 0.2)
    slope = box((0, 0, 4.6), (14, 5.6, 0.7), 0.15, (16, 0, 0))
    m.add(rough_(fine(slope, 0.7), 1.5, 0.2, 2), THATCH, top=THATCH_TOP, low=THATCH_LOW, tris=160, patchy=0.3, sharp=50)
    rng = np.random.default_rng(2)
    for lay in range(4):
        for i in range(13):
            m.add(box((-5.4 + i * 0.9, rng.uniform(-0.1, 0.1), 0.35 + lay * 0.66), (0.66, 2.0, 0.55), 0, (0, 0, rng.uniform(-5, 5))), CLAY if (i + lay) % 3 else "#bb7f5e", low=CLAY_LOW, patchy=0.15, seed=i)
    m.tris = 900


def Kiln(m):
    """A clay kiln, 8 tall, its mouth to +Y"""
    m.add(rough_(lathe([(0, 0), (4.4, 0), (4.6, 1.5), (3.9, 4.4), (2.0, 6.8), (1.1, 7.4), (1.1, 8.4), (0.7, 8.4), (0.6, 7.2), (0, 7.2)], sides=14), 2, 0.25, 1), "#9a7458", top="#b3906f", low="#5f4636", patchy=0.3, sharp=50)
    m.add(box((0, 4.2, 1.4), (2.4, 1.2, 2.8), 0.3), "#6d5241", sharp=30)
    m.glow(box((0, 4.75, 1.2), (1.4, 0.3, 1.7), 0.2), "#ff8a3c")
    m.tris = 260


def Punt(m):
    """A flat boat, 11 long along Y"""
    V, T = [], []
    ys = np.linspace(-5.5, 5.5, 7)
    for y in ys:
        t = abs(y) / 5.5
        w, z = 1.5 * (1 - 0.45 * t**2), 0.9 * t**3
        V += [(-w, y, z + 1.1), (-w * 0.8, y, z - 0.2), (w * 0.8, y, z - 0.2), (w, y, z + 1.1)]
    for i in range(6):
        for k in range(3):
            a = i * 4 + k
            T.append((a, a + 1, a + 5, a + 4))
    m.add(sheet(V, T, 0.2), "#6b5138", low=TIMBER_LOW, top="#8a6d4d", sharp=30, patchy=0.2)
    m.add(box((0, -2.5, 0.8), (2.4, 0.7, 0.15), 0), BOARD)
    m.tris = 160


def Villager(m, coat="#7a4f38", work=False):
    """2.5 tall, hooded against the damp"""
    m.add(lathe([(0, 0), (0.55, 0), (0.5, 0.8), (0.36, 1.5), (0.3, 1.8), (0, 1.9)], sides=8), coat, low="#3f2c22", patchy=0.1, sharp=70)
    m.add(ball((0, 0.05, 2.1), (0.3, 0.32, 0.34), 2), "#d3a27c", patchy=0)
    m.add(ball((0, -0.08, 2.18), (0.36, 0.36, 0.36), 2), coat, patchy=0)
    for s in (-1, 1):
        m.add(tube([(s * 0.34, 0, 1.6), (s * 0.5, 0.25, 1.15), (s * 0.3, 0.65, 1.1)], 0.13, 5), coat, patchy=0)
    if work:
        m.add(drum((0, 0.8, 0.75), 0.5, 0.5, 0.6, 8), "#a88654", low="#6d5232")
    m.tris = 200


def VillagerGreen(m):
    Villager(m, "#5d6b48", True)


def VillagerBlue(m):
    Villager(m, "#56687a", True)


# ---- what lives and grows


def HeronStanding(m, down=False):
    """A grey heron, 5.6 tall, looking to +Y; `down`: bent to fish"""
    grey, slate, white = "#77868f", "#3c4852", "#b9bfbd"
    body = tube(curve([(0, -1.7, 2.35), (0, -0.7, 2.75), (0, 0.3, 3.05), (0, 0.9, 3.4)], 7), [0.1, 0.42, 0.62, 0.68, 0.6, 0.42, 0.24], 8)
    m.add(body, grey, low=slate, top="#8c9aa2", sharp=80, patchy=0.1)
    for s in (-1, 1):
        w = ball((s * 0.42, -0.5, 2.9), (0.22, 1.25, 0.5), 2).moved()
        m.add(w, "#7d8b96", low=slate, sharp=80)
        m.add(tube([(s * 0.25, -0.1, 2.6), (s * 0.27, -0.25, 1.35), (s * 0.27, 0.0, -0.8)], 0.075, 4), "#8a7a52", patchy=0)
    if down:
        neck, tip = [(0, 0.8, 3.35), (0, 1.6, 3.6), (0, 2.2, 3.1), (0, 2.5, 2.3)], (0, 2.65, 2.05)
        way = np.array((0, 0.5, -0.87))
    else:
        neck, tip = [(0, 0.8, 3.3), (0, 1.35, 3.8), (0, 0.85, 4.5), (0, 1.0, 5.2)], (0, 1.2, 5.35)
        way = np.array((0, 0.99, -0.1))
    m.add(tube(curve(neck, 8), np.linspace(0.3, 0.15, 8), 6), white, low="#a9afb0", sharp=80, patchy=0)
    tip = np.array(tip)
    m.add(ball(tip, (0.21, 0.36, 0.22), 2), white, patchy=0)
    m.add(tube([tip + way * 0.2, tip + way * 1.55], [0.12, 0.015], 5), "#c79a45", patchy=0)
    back = -way * 1.0 + (0, 0, 0.12)
    m.add(tube([tip + (0, 0, 0.17) + way * 0.1, tip + back * 0.5 + (0, 0, 0.16), tip + back * 1.1], [0.13, 0.11, 0.02], 4), "#2e353c", patchy=0)
    m.tris = 420


def HeronFishing(m):
    HeronStanding(m, True)


def HeronFlying(m):
    """Wings out, 9 across"""
    m.add(tube(curve([(0, -2.2, 0), (0, -0.5, 0.05), (0, 0.9, 0.1), (0, 1.5, 0.3), (0, 1.3, 0.5)], 7), [0.08, 0.4, 0.5, 0.45, 0.3, 0.25, 0.2], 7), "#9aa6ae", low="#5a6670", sharp=80)
    m.add(tube([(0, 1.4, 0.45), (0, 1.9, 0.45), (0, 3.2, 0.3)], [0.2, 0.17, 0.02], 5), "#d8d2bc")
    m.add(tube([(0, -1.6, 0), (0, -4.2, -0.15)], 0.08, 4), "#6a6048")
    for s in (-1, 1):
        w = [(s * 0.3, 0.8, 0.2), (s * 0.3, -0.9, 0.1), (s * 2.2, 1.2, 1.1), (s * 2.3, -1.0, 0.9), (s * 4.6, 0.3, 0.8), (s * 4.2, -1.3, 0.5)]
        me = paint(sheet(w, [(0, 2, 3, 1), (2, 4, 5, 3)], 0.12), "#8b98a3", patchy=0.05)
        me.C[np.abs(me.V[:, 0]) > 3.4] = linear("#3f4a55")
        m.add(me)
    m.tris = 260


def Willow(m, tall=30, seed=0, strands=46, spread=13, fine_=0.55):
    """A weeping willow: a leaning, furrowed trunk, arching limbs, and curtains of narrow leaves"""
    rng = np.random.default_rng(seed)
    lean = rng.uniform(-3, 3)
    stem = tube(curve([(0, 0, -2), (lean * 0.3, 0.6, tall * 0.2), (lean, 0, tall * 0.42), (lean * 1.2, -0.4, tall * 0.6)], 8), np.linspace(tall * 0.068, tall * 0.04, 8), 9)
    m.add(rough_(stem, 1.6, 0.5, seed), "#6a5a45", low="#42382b", moss=DAMP, mossy=0.5, tris=200, sharp=50, patchy=0.3)
    for i in range(6):
        a = i * 1.05 + rng.uniform(-0.3, 0.3)
        o = np.array((math.cos(a), math.sin(a), 0))
        m.add(tube([o * tall * 0.04 + (0, 0, 2.2), o * tall * 0.085 + (0, 0, 0.7), o * tall * 0.15 + (0, 0, -1)], [1.1, 0.75, 0.2], 5), "#5b4d3b", low="#3a3227")
    top = np.array((lean * 1.2, -0.4, tall * 0.56))
    leaf, sunny, deep = (linear(c) for c in ("#78874a", "#b5b765", "#3f5434"))
    V, T, C = [], [], []
    limbs = []
    for i in range(8):
        a = i * 2 * math.pi / 8 + rng.uniform(-0.3, 0.3)
        o = np.array((math.cos(a), math.sin(a), 0))
        reach_, up = spread * rng.uniform(0.7, 1.05), tall * rng.uniform(0.3, 0.42)
        pts = curve([top, top + o * reach_ * 0.35 + (0, 0, up * 0.75), top + o * reach_ * 0.75 + (0, 0, up), top + o * reach_ * 1.1 + (0, 0, up * 0.72)], 9)
        m.add(tube(pts[:7], np.linspace(tall * 0.024, 0.2, 7), 5), "#5f503d", low="#42382b")
        limbs.append(pts)
    for i in range(strands):
        pts = limbs[i % 8]
        t = rng.uniform(2.2, 8)
        at = pts[int(t)] + (pts[min(int(t) + 1, 8)] - pts[int(t)]) * (t % 1) + rng.normal(0, tall * 0.045, 3) * (1, 1, 0.4)
        o = at - top
        o[2] = 0
        o = o / max(np.linalg.norm(o), 1e-3)
        side = np.array((-o[1], o[0], 0))
        side = side * math.cos(0.6) + o * math.sin(rng.uniform(-0.8, 0.8))
        long = min(at[2] - rng.uniform(1.2, tall * 0.28), tall * rng.uniform(0.45, 0.85))
        n = max(5, int(long / (2.9 * fine_ + 0.5)))
        light = np.clip(0.45 + 0.4 * o[1] * -1 + rng.uniform(-0.25, 0.25), 0, 1)
        sway = rng.uniform(-0.8, 0.8)
        wide0 = rng.uniform(0.8, 1.35) * tall / 30 * fine_
        for j in range(n):  # narrow leaves one below the other, each a folded kite
            u = j / n
            c0 = at + o * (0.12 * long * math.sin(u * 2.2)) + side * sway * u * u * 1.5 - (0, 0, long * u)
            c1 = at + o * (0.12 * long * math.sin((u + 1.7 / n) * 2.2)) + side * sway * u * u * 1.5 - (0, 0, long * (u + 1.75 / n))
            w = wide0 * (1 - 0.72 * u) * rng.uniform(0.8, 1.2)
            mid = c0 * 0.6 + c1 * 0.4
            k = len(V)
            V += [c0, mid + side * w + o * 0.05, c1 + side * rng.uniform(-0.4, 0.4), mid - side * w + o * 0.05, mid + o * 0.4]
            T += [(k, k + 4, k + 1), (k + 1, k + 4, k + 2), (k + 2, k + 4, k + 3), (k + 3, k + 4, k)]
            g = np.clip(light + 0.3 * (1 - u) - 0.2, 0, 1)
            c = deep * (1 - g) + leaf * g + (sunny - leaf) * max(0, g - 0.45) * 1.3
            C += [c * 0.8, c, c * 1.12, c, c * 1.05]
    m.add(Mesh(np.array(V), T, np.clip(np.array(C), 0, 1), np.full(len(V), 80.0)))
    m.shaded = 0.0
    m.tris = 99999


def WillowOld(m):
    Willow(m, 40, 3, 250, 19)


def WillowYoung(m):
    Willow(m, 25, 7, 130, 10)


def WillowNear(m):
    Willow(m, 44, 12, 620, 22, 0.3)


def Reeds(m, seed=0, n=26, spread=2.6, tall=(3.4, 6.4)):
    rng = np.random.default_rng(seed)
    for i in range(n):
        a, r = i * 2.4, spread * math.sqrt((i + 0.4) / n)
        x, y, h = r * math.cos(a), r * math.sin(a), rng.uniform(*tall)
        way = rng.uniform(0, 6.28)
        d = np.array((math.cos(way), math.sin(way), 0)) * h * rng.uniform(0.05, 0.3)
        f = np.array((x, y, -1.2))
        dry = rng.random() < 0.35
        m.add(tube([f, f + d * 0.35 + (0, 0, h * 0.65), f + d + (0, 0, h + 1.2)], [0.1, 0.1, 0.01], 3, False), "#a19558" if dry else "#73834a", top="#c0b26c" if dry else "#a3aa5c", low="#4a5534", sharp=30)
        if i % 5 == 0:
            p = f + d * 0.8 + (0, 0, h * 1.0)
            m.add(tube([p, p + (0, 0, 1.0)], 0.15, 5), "#5f412c", patchy=0)
    m.shaded = 0
    m.tris = 99999


def ReedsB(m):
    Reeds(m, 5, 20, 3.4, (2.2, 4.6))


def Pads(m):
    rng = np.random.default_rng(1)
    for i in range(9):
        a, r = i * 2.4, 3.4 * math.sqrt((i + 0.3) / 9)
        w = rng.uniform(0.6, 1.15)
        m.add(lathe([(0, 0.05), (w, 0.05), (w * 0.95, 0.1), (0, 0.08)], (r * math.cos(a), r * math.sin(a), 0), 9), "#5d7a48", top="#7f9656", patchy=0.2)
    m.shaded = 0
    m.tris = 400


def Boulder(m):
    s = rock((0, 0, 1), (9, 7, 6.5), 4, cuts=18)
    m.add(s, STONE, top=STONE_TOP, low=STONE_LOW, moss=DAMP_TOP, mossy=0.6, tris=170, sharp=40, patchy=0.2)
    m.tris = 170


# ---- sky, air and light


BREAK = (-21.0, 14.5)  # where the light comes through: degrees right of north and above the horizon


def noise2(h, w, seed, cells):
    rng = np.random.default_rng(seed)
    out, total = np.zeros((h, w)), 0
    for o in range(6):
        ny, nx = cells[0] * 2**o, cells[1] * 2**o
        g = rng.random((ny + 2, nx))
        y, x = np.linspace(0, ny, h, endpoint=False), np.linspace(0, nx, w, endpoint=False)
        iy, ix = y.astype(int), x.astype(int)
        fy, fx = (y - iy)[:, None], (x - ix)[None]
        fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
        a = g[iy][:, ix] * (1 - fx) + g[iy][:, (ix + 1) % nx] * fx
        b = g[iy + 1][:, ix] * (1 - fx) + g[iy + 1][:, (ix + 1) % nx] * fx
        out += (a * (1 - fy) + b * fy) * 0.55**o
        total += 0.55**o
    return out / total


def sky_picture():
    """The whole sky as an image: pearl grey cloud, green-gold low down, one break. Also a plain one for the haze."""
    h, w = 1024, 2048
    up = (np.arange(h) + 0.5) / h * 180 - 90
    # Blender's equirectangular: u = 0.5 looks along +Y?  see `toward`
    az = (np.arange(w) + 0.5) / w * 360 - 180
    A, U = np.meshgrid(az, up)
    A = A - BREAK[0]
    A = (A + 180) % 360 - 180
    lin = lambda t: K.linear(t)
    e = np.clip(U / 60, 0, 1)[..., None]
    base = lin("#dfe3d2") * (1 - e) ** 3 + lin("#8fa5ab") * (1 - (1 - e) ** 3)
    n1, n2 = noise2(h, w, 3, (14, 14)), noise2(h, w, 8, (34, 22))
    # clouds in long flat banks
    cloud = np.clip((n2 * 0.6 + n1 * 0.4 - 0.40) * 4.2, 0, 1)[..., None]
    dark, pale = lin("#8c9ea3"), lin("#eceee6")
    show = np.clip(U / 9, 0, 1)[..., None]
    s = base * (1 - 0.62 * show) + (dark * (1 - cloud) + pale * cloud) * 0.62 * show
    far = np.sqrt((A / 1.7) ** 2 + (U - BREAK[1]) ** 2)
    torn = far + (n2 - 0.5) * 30
    glow = np.exp(-((far / 20) ** 1.4))[..., None]
    s = s * (1 - 0.5 * glow) + lin("#f3dc9c") * 0.62 * glow
    gap = np.clip((10 - torn) / 9, 0, 1)[..., None]
    s = s * (1 - gap) + lin("#fff0c4") * 1.35 * gap
    air = lin("#bccdc9") * 0.95 + (lin("#f0deA6") - lin("#bccdc9")) * np.exp(-((np.abs(A) / 26) ** 1.6))[..., None] * 0.6
    out = []
    for name, c in (("sky", s), ("air", air)):
        c = np.broadcast_to(c, (h, w, 3))
        im = bpy.data.images.new(name, w, h, float_buffer=True)
        im.colorspace_settings.name = "Non-Color"
        im.pixels.foreach_set(np.dstack([c, np.ones((h, w))]).astype(np.float32).ravel())
        im.pack()
        out.append(im)
    return out


def env(n, image, vector):
    t = n.nodes.new("ShaderNodeTexEnvironment")
    t.image = image
    turn_ = n.nodes.new("ShaderNodeVectorRotate")  # so that the middle of the image is north (+Y)
    turn_.rotation_type = "Z_AXIS"
    turn_.inputs["Angle"].default_value = math.radians(-90)
    n.links.new(vector, turn_.inputs["Vector"])
    n.links.new(turn_.outputs[0], t.inputs[0])
    return t.outputs[0]


AIR = {"near": 150.0, "far": 1900.0, "most": 0.94, "mist": 0.42}


def airy(mat, mist=1.0):
    """Puts the air between the eye and the thing: thicker with distance, thickest low over the water"""
    n = mat.node_tree
    new, link = n.nodes.new, n.links.new
    out = n.nodes["Material Output"]
    was = out.inputs[0].links[0].from_socket
    eye, geo = new("ShaderNodeCameraData"), new("ShaderNodeNewGeometry")

    def ramp(value, a, b, c, d, kind="SMOOTHSTEP"):
        r = new("ShaderNodeMapRange")
        r.interpolation_type = kind
        for k, v in zip(("From Min", "From Max", "To Min", "To Max"), (a, b, c, d)):
            r.inputs[k].default_value = v
        link(value, r.inputs["Value"])
        return r.outputs[0]

    def math_(op, a, b):
        q = new("ShaderNodeMath")
        q.operation = op
        q.use_clamp = True
        for k, v in enumerate((a, b)):
            if isinstance(v, (int, float)):
                q.inputs[k].default_value = v
            else:
                link(v, q.inputs[k])
        return q.outputs[0]

    far = ramp(eye.outputs["View Distance"], AIR["near"], AIR["far"], 0, AIR["most"], "LINEAR")
    far = math_("POWER", far, 0.72)
    sep = new("ShaderNodeSeparateXYZ")
    link(geo.outputs["Position"], sep.inputs[0])
    low = ramp(sep.outputs[2], 0, 26, 1, 0)
    wisps = new("ShaderNodeTexNoise")
    wisps.inputs["Scale"].default_value = 0.017
    wisps.inputs["Detail"].default_value = 3
    link(geo.outputs["Position"], wisps.inputs["Vector"])
    low = math_("MULTIPLY", low, ramp(wisps.outputs[0], 0.3, 0.7, 0.35, 1.0))
    low = math_("MULTIPLY", low, ramp(eye.outputs["View Distance"], 110, 420, 0, AIR["mist"] * mist))
    clear = math_("MULTIPLY", math_("SUBTRACT", 1.0, far), math_("SUBTRACT", 1.0, low))
    fac = math_("SUBTRACT", 1.0, clear)
    neg = new("ShaderNodeVectorMath")
    neg.operation = "SCALE"
    neg.inputs["Scale"].default_value = -1
    link(geo.outputs["Incoming"], neg.inputs[0])
    air, mix_ = new("ShaderNodeEmission"), new("ShaderNodeMixShader")
    link(env(n, bpy.data.images["air"], neg.outputs[0]), air.inputs["Color"])
    # only the eye sees the air; it gives no light
    path = new("ShaderNodeLightPath")
    fac = math_("MULTIPLY", fac, math_("MAXIMUM", path.outputs["Is Camera Ray"], path.outputs["Is Glossy Ray"]))
    link(fac, mix_.inputs[0])
    link(was, mix_.inputs[1])
    link(air.outputs[0], mix_.inputs[2])
    link(mix_.outputs[0], out.inputs[0])
    return mat


def water():
    m = bpy.data.materials.new("water")
    m.use_nodes = True
    n = m.node_tree
    new, link = n.nodes.new, n.links.new
    n.nodes.remove(n.nodes["Principled BSDF"])
    t, b, g = new("ShaderNodeTexNoise"), new("ShaderNodeBump"), new("ShaderNodeNewGeometry")
    t.inputs["Scale"].default_value, t.inputs["Detail"].default_value = 0.3, 3
    b.inputs["Strength"].default_value, b.inputs["Distance"].default_value = 0.12, 0.5
    link(g.outputs["Position"], t.inputs["Vector"])
    link(t.outputs[0], b.inputs["Height"])
    deep, shine, both, edge = new("ShaderNodeEmission"), new("ShaderNodeBsdfGlossy"), new("ShaderNodeMixShader"), new("ShaderNodeLayerWeight")
    deep.inputs[0].default_value = (*K.linear("#1f6a68"), 1)
    deep.inputs[1].default_value = 0.75
    shine.inputs["Color"].default_value = (*K.linear("#a9dcd6"), 1)
    shine.inputs["Roughness"].default_value = 0.05
    edge.inputs["Blend"].default_value = 0.25
    share = new("ShaderNodeMapRange")
    share.inputs["To Min"].default_value, share.inputs["To Max"].default_value = 0.2, 0.68
    link(edge.outputs["Facing"], share.inputs["Value"])
    link(b.outputs[0], shine.inputs["Normal"])
    link(share.outputs[0], both.inputs[0])
    link(deep.outputs[0], both.inputs[1])
    link(shine.outputs[0], both.inputs[2])
    link(both.outputs[0], n.nodes["Material Output"].inputs[0])
    return airy(m, 0.45)


def soft(name, colour, strength=1.0, alpha=0.5, kind="puff", scale=3.0):
    """A cloud on a card (smoke, spray, rain, light): it fades to its edges and is torn by noise"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n = m.node_tree
    new, link = n.nodes.new, n.links.new
    n.nodes.remove(n.nodes["Principled BSDF"])
    uv, sep = new("ShaderNodeTexCoord"), new("ShaderNodeSeparateXYZ")
    link(uv.outputs["UV"], sep.inputs[0])

    def m2(op, a, b=0.0, c=0.0):
        q = new("ShaderNodeMath")
        q.operation = op
        for k, v in enumerate((a, b, c)):
            if isinstance(v, (int, float)):
                q.inputs[k].default_value = v
            else:
                link(v, q.inputs[k])
        return q.outputs[0]

    bell = lambda x, p=1.0: m2("POWER", m2("MAXIMUM", m2("SINE", m2("MULTIPLY", x, math.pi)), 0.0), p)
    noise = new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value, noise.inputs["Detail"].default_value = scale, 4
    mapping, info = new("ShaderNodeMapping"), new("ShaderNodeObjectInfo")
    link(uv.outputs["UV"], mapping.inputs[0])
    if kind == "rain":
        mapping.inputs["Scale"].default_value = (9, 0.5, 1)
    if kind == "mist":
        mapping.inputs["Scale"].default_value = (2.2, 0.8, 1)
    spot = new("ShaderNodeCombineXYZ")
    link(m2("MULTIPLY", info.outputs["Random"], 40.0), spot.inputs[0])
    link(spot.outputs[0], mapping.inputs["Location"])
    link(mapping.outputs[0], noise.inputs["Vector"])
    torn = m2("MULTIPLY_ADD", noise.outputs[0], 2.6, -0.8)
    torn = m2("MINIMUM", m2("MAXIMUM", torn, 0.0), 1.0)
    a = m2("MULTIPLY", bell(sep.outputs[0], 1.5), bell(sep.outputs[1], 1.5 if kind != "rain" else 0.6))
    a = m2("MULTIPLY", m2("MULTIPLY", a, torn), alpha)
    e, t, x = new("ShaderNodeEmission"), new("ShaderNodeBsdfTransparent"), new("ShaderNodeMixShader")
    e.inputs[0].default_value = (*K.linear(colour), 1)
    e.inputs[1].default_value = strength
    link(a, x.inputs[0])
    link(t.outputs[0], x.inputs[1])
    link(e.outputs[0], x.inputs[2])
    link(x.outputs[0], n.nodes["Material Output"].inputs[0])
    return m


def card(at, wide, tall, mat, eye, spin=0.0):
    """Stands upright at `at` (its middle, Blender's axes) and faces the eye"""
    d = Vector(eye) - Vector(at)
    bpy.ops.mesh.primitive_plane_add(size=1)
    o = bpy.context.object
    o.matrix_world = Matrix.Translation(at) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Rotation(math.radians(spin), 4, "Z") @ Matrix.Diagonal((wide, tall, 1, 1))
    o.data.materials.append(mat)
    o.visible_shadow = False
    o.visible_diffuse = False
    return o


# ---- the picture

HOME, TURN, SIZE = (-908.0, 34.0), 176.0, 1.05  # the sleeper: x, z, which way, how big
EYE, LOOK, FOV = (-892.0, 28.0, 500.0), (-905.0, 58.0, 60.0), 58
PATH = [(-886, 476), (-890, 425), (-904, 392), (-922, 362), (-934, 335), (-950, 300), (-957, 262), (-962, 232), (-966, 205), (-955, 172), (-944, 140)]
HUTS = [  # model, x, z, turn (0 looks north, 90 east), deck height
    ("Hut", -942, 350, 125, 5.0), ("HutLong", -964, 314, 120, 5.6), ("HutSmall", -927, 304, 220, 5.0), ("HutLong", -982, 274, 110, 6.0),
    ("Hut", -936, 260, 230, 5.4), ("HutSmall", -984, 238, 115, 6.4), ("Hut", -943, 212, 225, 5.8), ("HutSmall", -990, 204, 120, 7.0),
]


def main():
    global LOOK, FOV
    args = sys.argv[1:]
    out = args.pop(0) if args and not args[0].startswith("--") else "/mnt/project-files/overworld/plan/2-weeping-fen.jpg"
    size, samples, only = (1600, 900), 24, None
    while args:
        a = args.pop(0)
        if a == "--size":
            size = tuple(int(v) for v in args.pop(0).split("x"))
        elif a == "--samples":
            samples = int(args.pop(0))
        elif a == "--zoom":  # x,height,z,angle: look closer at something
            *LOOK, FOV = (float(q) for q in args.pop(0).split(","))
        elif a == "--only":
            only = args.pop(0)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    built = {}

    def model(fn):
        if fn.__name__ not in built:
            m = Model(fn.__name__)
            fn(m)
            done = m.finished()
            print(fn.__name__, sum(len(p[1].T) for p in done), flush=True)
            built[fn.__name__] = (m, done)
        return built[fn.__name__]

    sleeper, _ = model(Sleeper)
    sky, _air = sky_picture()
    P.HAZE[0] = 0
    solid = airy(P.vertex_material("solid"))
    leafy = airy(P.vertex_material("leafy"))
    neon = airy(P.vertex_material("neon", 2.0), 0.3)
    runes = airy(P.vertex_material("runes", 1.7), 0.3)
    meshes = {}

    def put(fn, x, z, turn_=0.0, size_=1.0, y=None, tint=(1, 1, 1), tilt=0.0):
        if fn.__name__ not in meshes:
            glow = runes if fn is Sleeper else neon
            meshes[fn.__name__] = [P.data(n, *P.split(me), glow if g else solid, P.split.N) for n, me, g in model(fn)[1]]
        frame = Matrix.Translation((x, -z, ground(x, z) if y is None else y)) @ Matrix.Rotation(math.radians(-turn_), 4, "Z") @ Matrix.Rotation(math.radians(tilt), 4, "X") @ Matrix.Scale(size_, 4)
        for me in meshes[fn.__name__]:
            P.place(me, frame, tint)
        return frame

    # the ground as it is, in the fen's colours
    s = json.load(open(DATA))
    side, step = s["side"], s["step"]
    H = np.array(s["heights"]).reshape(side, side)
    i, k = np.meshgrid(np.arange(side), np.arange(side))
    X, Z = s["x"] + i * step, s["z"] + k * step
    # he has sunk in: a mound around his seat
    d = np.hypot((X - HOME[0]) / 105, (Z - HOME[1] + 34) / 80)
    H = np.maximum(H, H + (13 - H) * np.clip(1.25 - d, 0, 1) ** 1.2 * (Z < 118))

    H = np.maximum(H, 4.2 - (np.hypot(X + 866, (Z - 270) * 1.25) / 24) ** 4 * 3)  # the bank they dig their clay from

    def ground(x, z):
        u, v = np.clip((x - s["x"]) / step, 0, side - 1.001), np.clip((z - s["z"]) / step, 0, side - 1.001)
        a, b = int(u), int(v)
        u, v = u - a, v - b
        return float((H[b, a] * (1 - u) + H[b, a + 1] * u) * (1 - v) + (H[b + 1, a] * (1 - u) + H[b + 1, a + 1] * u) * v)

    V = np.stack([X, H, Z], -1).reshape(-1, 3)
    n = K._noise(V, 46, 1) * 0.6 + K._noise(V, 13, 2) * 0.5
    grass, dry, mud = K.linear("#6f8246"), K.linear("#a39c5a"), K.linear("#5a5038")
    C = grass + (dry - grass) * np.clip(0.35 + n * 1.3, 0, 1)[:, None]
    C = C + (mud - C) * np.clip(1 - (V[:, 1] - WATER) / 1.5, 0, 1)[:, None]
    pit = np.exp(-(np.hypot(V[:, 0] + 866, (V[:, 2] - 270) * 1.25) / 25) ** 6)[:, None]
    C = C + (K.linear("#a07458") * (1 + 0.5 * n[:, None]) - C) * pit
    lane = np.full(len(V), 1e9)
    for a, b in zip(PATH, PATH[1:]):
        a, b = np.array(a, float), np.array(b, float)
        q = V[:, [0, 2]] - a
        t = np.clip(q @ (b - a) / ((b - a) @ (b - a)), 0, 1)
        lane = np.minimum(lane, np.linalg.norm(q - t[:, None] * (b - a), axis=1))
    a = (np.arange(side - 1) + np.arange(side - 1)[:, None] * side).ravel()
    T = np.r_[np.c_[a, a + side, a + 1], np.c_[a + 1, a + side, a + side + 1]]
    P.place(P.data("ground", P.flip(V), T, np.clip(C, 0, 1), solid))
    bpy.ops.mesh.primitive_plane_add(size=7000, location=(HOME[0], -HOME[1], WATER))
    bpy.context.object.data.materials.append(water())

    eye = tuple(P.flip(EYE)[0])
    frame = put(Sleeper, HOME[0], HOME[1], TURN, SIZE, 0.0)
    Mf = np.array(frame)
    world_ = lambda p: np.asarray(p, float) @ Mf[:3, :3].T + Mf[:3, 3]

    # tears
    fall = bpy.data.materials.new("fall")
    fall.use_nodes = True
    b = fall.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*K.linear("#dcebe6"), 1)
    b.inputs["Emission Color"].default_value = (*K.linear("#cfe6e2"), 1)
    b.inputs["Emission Strength"].default_value = 0.42
    b.inputs["Roughness"].default_value = 0.25
    airy(fall, 0.4)
    spray = soft("spray", "#e6eee6", 0.9, 0.55, scale=2.4)
    for pts in tears(tree_of(sleeper.skin)):
        drop = curve(pts[:: max(1, len(pts) // 26)], 40)
        for _ in range(5):  # water falls in one line, not in steps
            drop[1:-1] = (drop[:-2] + 2 * drop[1:-1] + drop[2:]) / 4
        wide = np.interp(np.linspace(0, 1, 40), [0, 0.25, 0.6, 1], [0.4, 0.8, 1.05, 1.7])
        for o, share in ((0, 1.0), (1.7, 0.4), (-1.6, 0.35)):
            q = drop + np.stack([o + 0.35 * np.sin(np.arange(40) * 0.9 + o), np.zeros(40), np.zeros(40)], -1) * np.linspace(0.25, 1.1, 40)[:, None]
            t = tube(q, wide * share, 7)
            t = paint(t, "#ffffff", patchy=0, sharp=88)
            V_, T_, C_ = P.split(t)
            P.place(P.data("tear", V_, T_, C_, fall, P.split.N), frame)
        foot = world_(drop[-1])
        foot[1] -= 2
        for j, (w, h, dx) in enumerate(((26, 16, 0), (44, 12, 4), (16, 26, -1))):
            card((foot[0] + dx, foot[1] - 1.5 * j, 3.5 + h * 0.18), w, h, spray, eye)
        for j, r in enumerate((4.5, 8.5, 13.5)):
            ring_ = tube([(foot[0] + r * math.cos(a) * 1.1, foot[1] + r * math.sin(a), WATER) for a in np.linspace(0, 2 * math.pi, 25)], 0.22 - 0.05 * j, 4, False)
            V_, T_, C_ = P.split(paint(ring_, "#ffffff", patchy=0))
            P.place(P.data("ring", V_, T_, C_, fall, P.split.N))

    if only != "sleeper":
        rng = np.random.default_rng(11)
        # his growth: small willows and reeds where the soil has gathered on him
        top = [((-60, -10, 129), 0.95), ((66, -16, 128), 0.8), ((-30, -36, 131), 1.0), ((26, -34, 131), 0.85)]
        for (p, z_), j in zip(top, range(9)):
            q = world_(p)
            put(WillowYoung, q[0], -q[1], j * 77, z_, q[2] - 3)
        # scree at his seat
        for j in range(20):
            a = math.radians(rng.uniform(20, 340))
            r = rng.uniform(0.95, 1.2)
            x, z = HOME[0] + 88 * r * math.sin(a), HOME[1] - 20 - 66 * r * math.cos(a) * -1
            if ground(x, z) > WATER - 2:
                put(Boulder, x, z, rng.uniform(0, 360), rng.uniform(0.6, 2.0))
        # the walk
        way = curve([(x, z, 0) for x, z in PATH], 60)
        cut_ = [way[0]]
        for p in way:
            if np.linalg.norm(p - cut_[-1]) >= 12:
                cut_.append(cut_[-1] + (p - cut_[-1]) / np.linalg.norm(p - cut_[-1]) * 12)
        deck = [max(ground(p[0], p[1]) + 0.9, WATER + 3.2) for p in cut_]
        deck = np.convolve(np.r_[deck[0], deck, deck[-1]], (0.25, 0.5, 0.25), "valid")
        for a, b, ya, yb in zip(cut_, cut_[1:], deck, deck[1:]):
            d_ = b - a
            put(Walk, a[0], a[1], math.degrees(math.atan2(d_[0], -d_[1])), 1, ya, tilt=math.degrees(math.asin(np.clip((yb - ya) / 12, -1, 1))))
        for j, p in enumerate(cut_[1:-1:4]):
            k_ = 1 + 4 * j
            d_ = cut_[k_ + 1] - p
            d_ = d_ / np.linalg.norm(d_)
            put(LampPost, p[0] + d_[1] * 2.1, p[1] - d_[0] * 2.1, 100 + j * 20, 1.15, deck[k_])
        smoke = soft("smoke", "#c9cdc4", 0.85, 0.26, scale=2.2)
        for j, (name, x, z, t, y) in enumerate(HUTS):
            y = max(y, ground(x, z) + 2.2)
            f = put(globals()[name], x, z, t, 1.28, y)
            if j % 2 == 0:
                long, wide = {"Hut": (11, 8), "HutSmall": (8, 7), "HutLong": (15, 8.5)}[name]
                q = f @ Vector((long * 0.25, -wide * 0.17, 14))
                for v in range(9):
                    card((q[0] + v * v * 0.35, q[1], q[2] + v * 3.6), 3.5 + v * 1.7, 6 + v * 1.7, smoke, eye, v * 41)
            # a short walk from the lane to the door
            near = min(cut_, key=lambda p: math.hypot(p[0] - x, p[1] - z))
            d_ = np.array((x, z)) - near[:2]
            for w in range(max(0, int((np.linalg.norm(d_) - 6) / 12 + 0.7))):
                e = d_ / np.linalg.norm(d_)
                put(Walk, near[0] + e[0] * 12 * w, near[1] + e[1] * 12 * w, math.degrees(math.atan2(d_[0], -d_[1])), 1, y - 0.3)
        # the clay pit with its kiln, on the right shore
        put(Kiln, -852, 268, 200, 1.25)
        put(BrickRack, -868, 276, 165, 1.15)
        put(BrickRack, -884, 262, 190, 1.1)
        f = put(Boulder, -850, 284, 10, 0.5)
        for v in range(8):
            card((-852 + v * v * 0.4, -268, ground(-852, 268) + 13 + v * 4), 4.5 + v * 2, 7 + v * 2, smoke, eye, v * 53)
        for x, z, fn, t in ((-874, 268, VillagerGreen, 160), (-862, 262, Villager, 60), (-878, 281, VillagerBlue, 200)):
            put(fn, x, z, t, 1.1)
        for j, idx in enumerate((4, 7, 8, 11)):
            if idx < len(cut_):
                put((Villager, VillagerBlue, VillagerGreen)[j % 3], cut_[idx][0] + 0.7, cut_[idx][1], (10, 190, 30, 170)[j], 1.1, deck[idx])
        put(Punt, -912, 258, 60, 1.1, WATER - 0.3)
        put(Punt, -934, 262, 20, 1.0, WATER - 0.3)
        # herons
        for x, z, fn, t, k_ in HERONS:
            put(fn, x, z, t, k_, max(ground(x, z), WATER - 0.6) + 0.5)
        put(HeronFlying, -872, 330, 300, 1.3, 38, tilt=6)
        put(HeronFlying, -858, 300, 292, 1.3, 47, tilt=10)
        # willows: a few groups, open water between
        for x, z, fn, k_ in WILLOWS:
            put(fn, x, z, x * 7 % 360, k_, max(ground(x, z), WATER - 1))
        for j in range(46):  # the far woods, hardly more than shapes in the mist
            a, r = rng.uniform(-0.95, 0.95), rng.uniform(560, 960)
            x, z = EYE[0] + math.sin(a) * r, EYE[2] - math.cos(a) * r
            if abs(a + 0.05) < 0.16 and r < 700:
                continue
            put(WillowOld if j % 3 else WillowYoung, x, z, rng.uniform(0, 360), rng.uniform(0.8, 1.35), max(ground(x, z), 0))
        # reeds along every edge of the water
        placed = 0
        while placed < 330:
            r, a = 55 + 330 * rng.random() ** 1.3, rng.uniform(-0.62, 0.62)
            x, z = EYE[0] + math.sin(a) * r, EYE[2] - math.cos(a) * r
            h = ground(x, z)
            if not -1.4 < h < 1.6 or min(np.hypot(way[:, 0] - x, way[:, 1] - z)) < 4.5:
                continue
            if -0.08 < a < 0.2 and 105 < r < 290 and rng.random() < 0.85:
                continue
            for q in range(3):
                x_, z_ = x + rng.normal(0, 3), z + rng.normal(0, 3)
                put(Reeds if (placed + q) % 2 else ReedsB, x_, z_, rng.uniform(0, 360), rng.uniform(0.7, 1.15), max(ground(x_, z_), WATER - 0.5))
                placed += 1
        for j in range(420):  # rough grass on the near bank
            r, a = 40 + 120 * rng.random(), rng.uniform(-0.6, 0.6)
            x, z = EYE[0] + math.sin(a) * r, EYE[2] - math.cos(a) * r
            if ground(x, z) > WATER + 0.3 and min(np.hypot(way[:, 0] - x, way[:, 1] - z)) > 3.4:
                put(ReedsB, x, z, rng.uniform(0, 360), rng.uniform(0.28, 0.5), None, (0.85, 1.05, 0.8))
        for x, z in PADS:
            put(Pads, x, z, x * 13 % 360, 1.0, WATER)
        # the golem on the bank, looking at him
        x, z, k_, t = GOLEM
        before = set(bpy.data.objects)
        P.golem(x, max(ground(x, z), WATER - 1.5) , z, k_, t, solid)
        for o in set(bpy.data.objects) - before:
            o.color = (0.72, 0.75, 0.78, 1)  # wet stone under a grey sky
        # rain far off, light through the break, mist over the pool
        rain = soft("rain", "#8d9c9a", 0.8, 0.55, "rain", 2.0)
        for x, z, w, h in ((-640, -420, 420, 420), (-420, -300, 300, 420)):
            card((x, -z, h * 0.42), w, h, rain, eye, 7)
        ray = soft("ray", "#ffe9b0", 1.0, 0.16, "rain", 0.8)
        for j, (x, w) in enumerate(((-1105, 60), (-1050, 36), (-1010, 48))):
            card((x, 60, 130), w, 420, ray, eye, -24 - j * 3)
        mist = soft("mist", "#dfe3d2", 0.92, 0.5, "mist", 2.2)
        for x, z, w, h in ((-960, 120, 190, 26), (-850, 100, 170, 24), (-1040, 60, 260, 34), (-760, 40, 260, 34), (-905, 205, 170, 11), (-800, 190, 200, 15), (-1060, 190, 160, 16)):
            card((x, -z, 3 + h * 0.3), w, h, mist, eye)

    P.light(size, samples)
    sc = bpy.context.scene
    sc.cycles.transparent_max_bounces = 40
    w = sc.world.node_tree
    at = w.nodes.new("ShaderNodeTexCoord")
    w.links.new(env(w, sky, at.outputs["Generated"]), w.nodes["Background"].inputs[0])
    w.nodes["Background"].inputs[1].default_value = 0.95
    sun = bpy.data.objects["sun"]
    a, u = math.radians(-72), math.radians(27)  # from the left; a little before him, so that it finds his face
    to = Vector((math.sin(a) * math.cos(u), math.cos(math.radians(108)) * math.cos(u), math.sin(u)))
    sun.rotation_euler = to.to_track_quat("Z", "Y").to_euler()
    sun.data.energy, sun.data.color, sun.data.angle = 5.4, tuple(K.linear("#ffd99a")), math.radians(4)
    P.camera(P.flip(EYE)[0], P.flip(LOOK)[0], FOV)
    P.shoot(out)


HERONS = [(-883, 398, HeronStanding, 300, 1.2), (-876, 391, HeronFishing, 280, 1.2), (-889, 372, HeronStanding, 60, 1.2)]
WILLOWS = [(-964, 408, WillowNear, 1.0), (-1032, 250, WillowOld, 1.1), (-1010, 130, WillowOld, 1.0), (-1050, 170, WillowYoung, 1.2), (-1000, 340, WillowOld, 0.9), (-800, 232, WillowOld, 1.05), (-778, 250, WillowYoung, 1.2), (-815, 90, WillowOld, 1.1), (-770, 120, WillowOld, 1.2), (-1060, 90, WillowOld, 1.2)]
PADS = [(-880, 370), (-900, 352), (-868, 360), (-890, 335), (-862, 340), (-915, 335)]
GOLEM = (-853, 384, 4.6, -8)

if __name__ == "__main__":
    main()
