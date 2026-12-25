"""Concept picture of the Red Steps: the Ember, a giant of dark red rock who sat down with a fire still in his chest.

    lune run tests/preview/world_view.luau /tmp/n/RedSteps.json -920 2229 780 RedSteps
    /tmp/bv/bin/python art/concept/redsteps.py /tmp/n/RedSteps.json OUT.jpg [--size 1600x900] [--samples 24]

Every function with a capital letter is a model like those of art/world (Z up, front +Y, foot at 0,0,0).
"""
import json, math, os, sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [HERE + "/kit", HERE + "/world"]
from scipy.ndimage import map_coordinates

import bpy
import numpy as np
from mathutils import Matrix, Vector
from scipy.spatial import cKDTree

import picture as P
from model import *
from model import _noise
from nature import foliage, mix
from rest import fitted

GIANT = dict(colour="#7d3a30", top="#b9654a", low="#4c2022", joint="#43191a")
STRATA = ("#8f3f2c", "#b9563a", "#c8693f", "#a5472f", "#efc895", "#bd5c3b")  # from the foot up
CREAM, CREAM_TOP, CREAM_LOW = "#ecd9b4", "#faecd0", "#c49a70"
SHADOW, WARM, EMBER, RUNE = "#3a2620", "#ffc061", "#ff7a26", "#7fe6f2"
GOAT = ("#e9dcc4", "#6e4a33", "#3b2c27")
OLIVE = ("#7f8b57", "#b9bd83", "#4d5a3c")
THORN = ("#8a8a4a", "#c9b768", "#565a34")


# ---- the sleeper


def lump(m, at, size, seed, tris=50, turn=(0, 0, 0), colour=GIANT["colour"], mossy=2):
    """One boulder of his own"""
    m.add(rock((0, 0, 0), size, seed, cuts=14, detail=3, rough=0.03).moved(at, turn), colour, tris=tris, top=GIANT["top"], low=GIANT["low"], sharp=48, seed=seed)


def stoned(m, parts, voxel, size, heart=None, reach_=1, **how):
    """rest.fitted in the dark red stone. Near `heart` the stones stand apart, and what lies under them glows."""
    at = len(m.parts)
    skin = fitted(m, parts, voxel, size, mossy=2, **{**GIANT, **how})
    core = m.parts[at]
    m.parts[at] = paint(core, GIANT["joint"], sharp=80)
    if heart is not None:
        heart = np.array(heart, float)
        for i in range(at + 1, len(m.parts)):
            s = m.parts[i]
            c = s.V.mean(0)
            s.V = c + (s.V - c) * (1 - 0.085 * np.clip(1.25 - np.linalg.norm(c - heart) / reach_, 0, 1))
        fire = skin.copy()
        fire.V = skin.V - skin.normals() * size * 0.1
        far = np.linalg.norm(fire.V - heart, axis=1) / reach_ + 0.3 * _noise(fire.V, reach_ * 0.4, 3)
        fire.C = mix(mix(np.tile(linear("#ffb43c"), (len(far), 1)), linear("#ff5512"), far * 1.9), linear("#2a0a08"), far * 2.1 - 0.9)
        fire.S = np.full(len(far), 80.0)
        near = (np.linalg.norm(fire.V - heart, axis=1) < reach_ * 1.35)[fire.T].any(1) & (fire.normals()[:, 1][fire.T].mean(1) > 0.05)
        used, back = np.unique(fire.T[near], return_inverse=True)
        m.lights.append(lighter(Mesh(fire.V[used], back.reshape(-1, 3), fire.C[used], fire.S[used]), 700))
    return skin


def carved(m, skin, strokes, at, size, r, axis=1):
    """A rune cut into the skin's front: strokes are lines of points about 1 wide, put at `at` (x, z)"""
    for line in strokes:
        pts = []
        for (a, b), (c, d) in zip(line, line[1:]):
            pts += [(a + (c - a) * t, b + (d - b) * t) for t in np.linspace(0, 1, 5)[: None if (c, d) == line[-1] else -1]]
        P3 = []
        for a, b in pts:
            x, z = at[0] + a * size, at[1] + b * size
            near = np.hypot(skin.V[:, 0] - x, skin.V[:, 2] - z) < r * 5
            P3.append((x, (skin.V[near, 1].max() if near.any() else 0) + r * 0.2, z))
        m.glow(tube(P3, r, 4), RUNE)


def EmberBody(m):
    """Trunk, legs and feet; 0,0,0 lies between the soles, he sits at 34 and is 175 high with his head"""
    trunk = [rock((0, -10, 48), (82, 58, 44), 1, cuts=20), rock((0, -14, 80), (88, 62, 62), 2), rock((0, -10, 108), (112, 66, 56), 3, cuts=22), rock((0, -22, 132), (74, 50, 34), 4)]
    for s in (-1, 1):
        trunk += [rock((s * 58, -10, 120), (56, 56, 50), 5 + s, cuts=18), rock((s * 26, 16, 108), (48, 22, 40), 8 + s)]
    stoned(m, trunk, 2.7, 25, heart=(0, 28, 92), reach_=38, each=26, core=300, seed=5, deep=0.13, gap=0.05)
    for s in (-1, 1):
        thigh = [rock((s * 24, 6, 46), (40, 48, 36), 20 + s), rock((s * 34, 34, 47), (36, 48, 32), 24 + s), rock((s * 41, 57, 45), (36, 34, 36), 28 + s, cuts=20)]
        shin = [rock((s * 42, 60, 26), (31, 31, 42), 32 + s), rock((s * 43, 63, 9), (32, 36, 24), 36 + s)]
        stoned(m, thigh + shin, 2.3, 19, each=22, core=110, seed=11 + s, gap=0.04)
        stoned(m, [rock((s * 44, 78, 5), (36, 48, 20), 40 + s, cuts=20)], 2.0, 16, each=20, core=40, seed=14 + s)
        for i in range(4):
            lump(m, (s * 44 + (i - 1.5) * 8.6, 101 - abs(i - 1.4) * 1.6, 3), (8.4, 15, 12), 50 + i, 30, colour=GIANT["colour"], mossy=2)
    m.tris, m.shaded, m.reach = 3400, 0.5, 40


def EmberArms(m):
    """His arms: from the shoulders down and forward, the hands laid over the knees"""
    for s in (-1, 1):
        upper = [rock((s * 70, -4, 112), (46, 48, 48), 60 + s, cuts=20), rock((s * 76, 4, 92), (37, 38, 44), 63 + s), rock((s * 77, 14, 74), (36, 38, 30), 66 + s)]
        fore = [rock((s * 74, 26, 71), (35, 38, 31), 70 + s), rock((s * 64, 46, 71), (34, 40, 30), 73 + s), rock((s * 53, 60, 70), (28, 28, 24), 76 + s)]
        skin = stoned(m, upper + fore, 2.4, 19, each=22, core=120, seed=20 + s, gap=0.04)
        hand = stoned(m, [rock((s * 45, 72, 67), (35, 30, 17), 80 + s, cuts=18)], 1.7, 14, each=20, core=40, seed=24 + s)
        for i in range(4):  # each finger one bent stone, hanging over the knee
            x, back = s * 45 + (i - 1.5) * 8.6, abs(i - 1.5) * 1.3
            joints = [rock((x, 85 - back, 66), (9.4, 17, 10.5), 90 + i, cuts=10), rock((x, 93.5 - back, 60), (9.0, 11, 13), 95 + i, cuts=10), rock((x, 95 - back, 53 + back), (8.4, 9, 13), 99 + i, cuts=10)]
            m.add(fused(joints, 0.9, 2), GIANT["colour"], tris=110, top=GIANT["top"], low="#652f29", sharp=44, seed=i)
        lump(m, (s * 25, 76, 62), (9, 20, 10), 110 + s, 30, (-24, 0, s * 24), colour=GIANT["colour"], mossy=2)
        if s < 0:
            carved(m, skin, [[(0, -1.1), (0, 1.1)], [(0, 0.9), (-0.7, 0.3), (0, -0.2)], [(0, -0.2), (0.7, -0.8)]], (-79, 101), 5.5, 0.55)
            carved(m, skin, [[(-0.6, 0.9), (0, 0.2), (0.6, 0.9)], [(0, 0.2), (0, -0.9)]], (-79, 86), 5, 0.5)
    m.tris, m.shaded, m.reach = 2100, 0.45, 30


def EmberHead(m):
    """Asleep, bowed: a long heavy face, brow, closed lids, a level mouth. 0,0,0 is the middle of the skull; 58 high"""
    k = 1.0
    skull = stoned(m, [rock((0, -4, 4), (50, 46, 46), 1, cuts=22), rock((0, -4, 20), (46, 44, 20), 2), rock((0, 7, -19), (42, 38, 28), 6, cuts=22)], 1.8, 16, each=20, core=90, seed=33, gap=0.035)
    face = fused([rock((0, 14, -4), (42, 20, 32), 3), rock((0, 17, -20), (36, 24, 26), 4, cuts=20), rock((-15, 18, -7), (15, 11, 13), 7), rock((15, 18, -7), (15, 11, 13), 8)], 1.2, 2)
    m.add(face, GIANT["colour"], tris=460, top="#a3553f", low=GIANT["low"], sharp=48)
    skin_ = dict(top="#a3553f", low="#5c2923")
    for s in (-1, 1):
        ridge = fused([rock((s * 9, 19.5, 11), (19, 13, 9.5), 9 + s, cuts=18), rock((s * 18, 16, 9.5), (13, 13, 9), 13 + s, cuts=18)], 0.9, 1)
        m.add(ridge, "#83402f", tris=130, sharp=38, **skin_)  # brow
        m.add(ball((s * 11.6, 19.4, 2.2), (7.8, 5.4, 5.0), 3), "#a85c45", tris=110, top="#c47a5c", low="#6c3028", sharp=88, patchy=0.05)  # lid
        a = np.radians(np.linspace(196, 344, 9))
        lash = np.stack([s * 11.6 + 7.8 * np.cos(a), 24.2 - 3.6 * np.cos(a) ** 2, 1.8 + 3.4 * np.sin(a)], -1)
        m.add(tube(lash, [0.4, 0.8, 1.0, 1.1, 1.1, 1.1, 1.0, 0.8, 0.4], 5), "#241010", patchy=0, sharp=88)
        lump(m, (s * 23.5, -2, 0), (8, 17, 20), 11 + s, 40, colour=GIANT["colour"], mossy=2)
    nose = box((0, 0, 0), (1, 1, 1), 0.16)  # a straight ridge, wide at the foot
    t = 0.5 - nose.V[:, 2]
    nose.V = np.stack([nose.V[:, 0] * (6.5 + 6.5 * t**1.6), 20 + (nose.V[:, 1] + 0.5) * (6 + 7.5 * t), 10.5 - 19.5 * t], -1)
    m.add(nose, "#83402f", sharp=30, **skin_)
    m.add(rock((0, 23.5, -31), (24, 12, 10), 14, cuts=18), "#6d322a", tris=70, sharp=40, **skin_)  # chin
    line = []
    for x, z in ((-11, -18.4), (-6, -17.4), (0, -17), (6, -17.4), (11, -18.8)):
        near = np.hypot(face.V[:, 0] - x, face.V[:, 2] - z) < 2.4
        line.append((x, face.V[near, 1].max() - 0.2, z))
    m.add(tube(curve(line, 9), [0.5, 0.9, 1.1, 1.2, 1.2, 1.2, 1.1, 0.9, 0.5], 5), "#2c1212", patchy=0, sharp=88)
    lump(m, (0, 25, -21.6), (18, 10, 6), 14, 50, colour="#8d4334", mossy=2)  # lower lip
    carved(m, merged(skull, face), [[(-0.55, -0.7), (0, 0.8), (0.55, -0.7)], [(0, 0.15), (0, -0.9)]], (0, 22.5), 4, 0.45)
    m.tris, m.shaded, m.reach = 1500, 0.5, 20


# ---- the land


def cliff(m, seed, wide=40, tall=34):
    """One length of a red step: six beds of rock, each broken into blocks, the harder ones standing out. Front +Y"""
    rng = np.random.default_rng(seed)
    z = -7.0
    beds = np.array([1.7, 1.2, 1.35, 1.0, 0.55, 0.9]) * rng.uniform(0.8, 1.2, 6)
    beds *= (tall + 7) / beds.sum()
    for i, high in enumerate(beds):
        front = 9 - 12 * (i / 5) ** 0.8 + (2.4 if i == 4 else rng.uniform(-1.4, 1.4))
        x = -wide / 2 - rng.uniform(0, 5)
        while x < wide / 2:
            w = rng.uniform(8, 17)
            y = front + rng.uniform(-1.8, 1.8) - 2.2 * (abs(x + w / 2) / (wide / 2)) ** 2
            b = box((0, 0, 0), (w * 1.02, 26, high * 1.04), min(1.5, high * 0.3))
            b.V += rng.normal(0, 0.5, b.V.shape) * (1, 1, 0.5)
            shade_ = rng.uniform(0.88, 1.1)
            b = paint(b.moved((x + w / 2, y - 13, z + high / 2), (0, 0, rng.uniform(-7, 7))), STRATA[i], top="#e8a26c" if i == 5 else "#d98a58", sharp=30, patchy=0.1, seed=seed + i)
            b.C = np.clip(b.C * shade_, 0, 1)
            m.add(b)
            x += w
        z += high
    m.tris, m.shaded, m.reach = 900, 0.4, 14


def CliffA(m):
    cliff(m, 1)


def CliffB(m):
    cliff(m, 2)


def CliffC(m):
    cliff(m, 3)


def CliffD(m):
    cliff(m, 4)


def Outcrop(m):
    """A knob of banded rock with a level top 34 up, 24 across, for goats"""
    rng = np.random.default_rng(12)
    z = -8.0
    for i, (high, r) in enumerate(((12, 15), (9, 13.5), (8, 12), (6, 12.6), (3, 11.4), (4, 10.6))):
        for k in range(5):
            a = k * 2 * math.pi / 5 + i * 0.7
            b = box((math.cos(a) * r * 0.5, math.sin(a) * r * 0.5, z + high / 2), (r * 1.05, r * 0.95, high * 1.03), min(1.4, high * 0.3), (0, 0, math.degrees(a) + rng.uniform(-12, 12)))
            b.V += rng.normal(0, 0.3, b.V.shape) * (1, 1, 0.2 if i == 5 else 0.6)
            m.add(b, STRATA[i], top="#dd9762", sharp=30, seed=i * 5 + k)
        z += high
    m.tris = 800


def Scree(m):
    """Fallen blocks, 16 across"""
    rng = np.random.default_rng(4)
    for i in range(9):
        a, r, s = i * 2.4, 1.2 * i ** 0.85, rng.uniform(2, 5.4) * (1.3 if i < 3 else 0.8)
        m.add(rock((math.cos(a) * r, math.sin(a) * r, s * 0.25), (s * 1.3, s, s * 0.9), i, cuts=16, detail=2), STRATA[i % 4], top="#d98a58", tris=26, sharp=32)
    m.tris = 240


# ---- the village


def opening(m, at, wide, high, turn=0, lit=False):
    """A door or window with a round top in a wall that looks to +Y before it is turned"""
    pts = [(-wide / 2, 0), (wide / 2, 0), (wide / 2, high * 0.7)] + [(wide / 2 * math.cos(a), high * 0.7 + high * 0.3 * math.sin(a)) for a in np.radians((45, 90, 135))] + [(-wide / 2, high * 0.7)]
    hole = sheet([(x, 0, z) for x, z in pts], [tuple(range(len(pts)))[::-1]], 0.3)
    if lit:
        m.glow(hole.moved(at, (0, 0, turn)), WARM)
    else:
        m.add(hole.moved(at, (0, 0, turn)), SHADOW, patchy=0)


def cube(m, at, size, seed, dome=False, doors=(), windows=(), beams=True):
    """One clay room: `at` the middle of its floor; walls lean in a little, a parapet round the flat roof"""
    (x, y, z), (w, d, h) = at, size
    b = _soft(box((0, 0, h / 2), (w, d, h), 0.55, segments=2), h, seed)
    m.add(b.moved(at), CREAM, top=CREAM_TOP, low=CREAM_LOW, sharp=50, seed=seed, patchy=0.1)
    if dome:
        r = min(w, d) * 0.43
        m.add(lathe([(r, 0), (r * 0.98, r * 0.3), (r * 0.8, r * 0.66), (r * 0.42, r * 0.93), (0, r * 1.02)], (x, y, z + h - 0.1), 14), CREAM, top=CREAM_TOP, low="#d9b98c", sharp=80)
    else:
        m.add(box((x, y, z + h + 0.02), (w * 0.84, d * 0.84, 0.12), 0), "#b98f66", patchy=0.2)
        for s in (-1, 1):
            m.add(box((x, y + s * (d * 0.455), z + h + 0.35), (w * 0.95, 0.7, 1.0), 0.25), CREAM, top=CREAM_TOP)
            m.add(box((x + s * (w * 0.455), y, z + h + 0.35), (0.7, d * 0.95, 1.0), 0.25), CREAM, top=CREAM_TOP)
    if beams:
        for i in range(int(w / 1.9)):
            m.add(drum((x - w / 2 + 1.2 + i * 1.9, y + d * 0.44, z + h - 1.1), 0.2, 1.3, sides=5, turn=(-90, 0, 0)), BARK_LOW, patchy=0)
    for side, off, wide, high in doors:
        p, t = _wall(at, size, side, off, 0)
        opening(m, p, wide, high, t)
    for side, off, up, lit in windows:
        p, t = _wall(at, size, side, off, up)
        opening(m, p, 1.0, 1.5, t, lit)


def _soft(b, h, seed):
    b.V[:, :2] *= (1 - 0.05 * b.V[:, 2] / h)[:, None]
    return b


def _wall(at, size, side, off, up):
    (x, y, z), (w, d, h) = at, size
    lean = 1 - 0.05 * up / h
    return {"f": ((x + off, y + d / 2 * lean, z + up), 0), "r": ((x + w / 2 * lean, y + off, z + up), -90), "l": ((x - w / 2 * lean, y + off, z + up), 90)}[side]


def footing(m, w, d, deep=12, at=(0, 0)):
    """Low walls of red field stone under a house, deep enough for a slope"""
    rng = np.random.default_rng(int(w * 10 + d))
    for row in range(int(deep / 2.4)):
        z = 0.9 - row * 2.4
        for s, long, turn in ((1, w, 0), (-1, w, 180), (1, d, -90), (-1, d, 90)):
            n = max(3, int(long / 3.2))
            for i in range(n):
                q = (i + 0.5 + 0.5 * (row % 2) - 0.25) / n * long - long / 2
                p = np.array((q, (d if turn in (0, 180) else w) / 2 + 0.15, 0)) @ rotation(0, 0, turn).T
                m.add(box((p[0] + at[0], p[1] + at[1], z), (long / n * 0.97, 1.3, 2.25), 0.35, (0, 0, turn + rng.uniform(-3, 3))), STRATA[rng.integers(1, 4)], top="#d98a58", low="#8a4a38", tris=20)
    m.add(box((at[0], at[1], 1.0 - deep / 2), (w - 0.6, d - 0.6, deep), 0), "#5d2d22")


def ladder(m, foot, top, wide=2.0):
    foot, top = np.array(foot, float), np.array(top, float)
    for s in (-1, 1):
        m.add(tube([foot + (s * wide / 2, 0, 0), top + (s * wide / 2 * 0.85, 0, 0)], 0.24, 5), "#7a5233", patchy=0)
    for t in np.linspace(0.08, 0.95, int(np.linalg.norm(top - foot) / 1.1)):
        c = foot + (top - foot) * t
        m.add(tube([c - (wide * 0.55, 0, 0), c + (wide * 0.55, 0, 0)], 0.17, 4), "#8f6740", patchy=0)


def ClayLow(m):
    """One room, 11 x 9 and 8 high, with a ladder to its roof"""
    footing(m, 11.6, 9.6)
    cube(m, (0, 0, 1.6), (11, 9, 7), 1, doors=[("f", -2, 2.0, 3.2)], windows=[("f", 2.6, 3, True), ("r", 0, 3.4, False), ("l", 1, 3.4, True)])
    ladder(m, (4.4, 7.2, 0), (4.4, 4.2, 10.4))
    m.tris = 900


def ClayTwo(m):
    """Two rooms, the upper set back, 13 high"""
    footing(m, 13.6, 11.6)
    cube(m, (0, 0, 1.6), (13, 11, 6.6), 2, doors=[("f", 2.6, 2.0, 3.2)], windows=[("f", -3.4, 3, True), ("r", 1, 3.2, True), ("l", 0, 3.2, False)])
    cube(m, (-2.2, -1.8, 8.2), (8, 7, 5.6), 3, doors=[("f", 1.4, 1.8, 3.0)], windows=[("f", -2, 2.4, True), ("r", 0, 2.6, False)])
    ladder(m, (4.6, 8.4, 0), (4.6, 5.2, 9.8))
    m.tris = 1200


def ClayDome(m):
    """A room under a dome with a low one beside it, 13 high"""
    footing(m, 15, 10.4)
    cube(m, (-2.2, 0, 1.6), (9.8, 9.8, 7), 4, dome=True, beams=False, doors=[("f", 0, 2.0, 3.3)], windows=[("l", 0, 3.6, True), ("f", 3.1, 3.6, True)])
    cube(m, (5, -0.6, 1.6), (5.4, 8, 5), 5, windows=[("f", 0, 2.2, False), ("r", 0, 2.4, True)])
    m.tris = 1000


def ClayTower(m):
    """Three rooms on each other, 19 high: the store house"""
    footing(m, 11, 11)
    cube(m, (0, 0, 1.6), (10.4, 10.4, 7), 6, doors=[("f", 0, 2.4, 3.6)], windows=[("r", 0, 3.8, False), ("l", 0, 3.8, False)])
    cube(m, (-0.6, -0.8, 8.6), (8, 8, 5.4), 7, windows=[("f", 1.6, 2.2, True), ("r", 0.6, 2.4, True), ("l", 0, 2.4, True)])
    cube(m, (-1.2, -1.2, 14), (5.4, 5.4, 4.2), 8, dome=True, beams=False, windows=[("f", 0, 1.4, True), ("r", 0, 1.4, False)])
    m.tris = 1100


def Smelter(m):
    """The furnace: a stone stack 20 high with its mouth at the front, a timber lean-to, ore and coal"""
    skin = fused([drum((0, 0, -4), 6.6, 13, 5.4, 12), drum((0, 0, 7), 4.4, 13, 2.9, 12)], 0.5, 1)
    s, joint = stones(fine(skin, 0.42), 2.4, crack=0.12, bulge=0.07, seed=2)
    m.add(s, "#8d5a45", top="#c58c65", low="#5a3429", joint=joint, crack="#3a211c", tris=900, sharp=45)
    m.add(lathe([(0, 19.6), (3.4, 19.4), (3.5, 20.6), (2.2, 20.7), (0, 20)], sides=12), "#4a3430")
    m.glow(sheet([(-1.7, 6.3, 0.4), (1.7, 6.3, 0.4), (1.7, 6.0, 2.8), (0.9, 5.9, 3.9), (-0.9, 5.9, 3.9), (-1.7, 6.0, 2.8)], [(5, 4, 3, 2, 1, 0)], 0.6), EMBER)
    for x in (7.5, 16):
        for y in (4.6, -4):
            m.add(tube([(x, y, -3), (x, y, 7.6 if y > 0 else 9.6)], 0.36, 5), BARK)
    m.add(box((11.4, 0.4, 9.2), (12, 11.6, 0.5), 0.1, (-12.5, 0, 0)), "#7c5636", top="#a67a4e")
    for i in range(9):
        a = i * 2.4
        m.add(rock((11.5 + math.cos(a) * i * 0.32, 0.5 + math.sin(a) * i * 0.32, 1.6 - i * 0.12), (2.2, 2, 1.8), i, detail=2), "#2f2a2c", tris=20)
    m.tris = 1500


def CoalKiln(m):
    """A clay kiln like a beehive, 9 high, wood being burnt to coal; embers show at its foot"""
    m.add(lathe([(0, -3), (5.4, -3), (5.2, 2), (4.3, 5.2), (2.4, 7.7), (1.1, 8.6), (0.9, 8.2), (0, 8)], sides=14), "#a4694b", top="#d09a70", low="#5a372c", sharp=60)
    for i in range(12):
        a = i * math.pi / 6
        m.add(box((math.cos(a) * 5.3, math.sin(a) * 5.3, 0.3), (1.4, 2.6, 1.9), 0.3, (0, 0, math.degrees(a))), "#6e3c2d", top="#a86a4c", tris=20)
    m.glow(sheet([(-1.0, 5.75, 0.3), (1.0, 5.75, 0.3), (0.8, 5.5, 2.3), (-0.8, 5.5, 2.3)], [(3, 2, 1, 0)], 0.8), EMBER)
    m.tris = 420


def Logs(m):
    """Cut wood, stacked, 8 long"""
    for row in range(4):
        for i in range(5 - row):
            m.add(drum((-3.6, (i - (4 - row) / 2) * 1.5, 0.6 + row * 1.25), 0.72, 7.4, sides=6, turn=(0, 90, 0)), "#7b5638", top="#a37a50")
    m.tris = 300


def Bridge(m):
    """One arch of red stone, 58 long along Y, 15 wide, its road at 0 at both ends and 5 up in the middle"""
    n = 13
    for i in range(n):
        t = (i / (n - 1)) * 2 - 1
        up = 5 * (1 - t * t)
        low = -16 if abs(t) > 0.8 else -13 + 13.5 * math.sqrt(1 - (t / 0.82) ** 2) if abs(t) < 0.82 else -16
        low = min(low, up - 3)
        for s in (-1, 0, 1):
            m.add(box((s * 5, t * 27, (up + low) / 2), (5.3, 4.8, up - low), 0.15, (0, 0, (i * 7 + s * 3) % 3 - 1)), STRATA[(i + s) % 3 + 1], top="#dca073")
        for s in (-1, 1):
            m.add(box((s * 7.2, t * 27, up + 1.1), (1.5, 4.4, 2.4), 0.35), STRATA[(i * 2) % 3 + 1], top="#e4b083")
    m.tris = 1100


# ---- plants, people, goats


def Cypress(m):
    """A dark flame, 26 high"""
    m.add(tube([(0, 0, -1), (0, 0, 4)], 0.6, 6), BARK_LOW)
    foliage(m, [((0, 0, 7), (2.7, 2.7, 5), 34), ((0.2, 0.1, 13), (2.5, 2.5, 6), 36), ((0, 0, 19), (1.8, 1.8, 6), 28)], ("#4c6a3c", "#8a9a56", "#28402c"), 3)
    m.tris = 700


def Olive(m):
    """Old and twisted, silver green, 13 high"""
    for pts, r in (([(0, 0, -1), (0.8, 0.2, 2), (-0.3, 0, 4.6), (1.2, 0, 7)], 1.2), ([(-0.1, 0, 4), (-2, 0.4, 6), (-3.4, 0.4, 8)], 0.6), ([(0.4, 0, 5), (2.8, -0.6, 6.6), (4.2, -0.8, 8)], 0.55)):
        m.add(tube(curve(pts, 6), np.linspace(r, r * 0.45, 6), 6), "#86735c", low="#54463a")
    foliage(m, [((0.8, 0, 10), (4.2, 4, 2.9), 44), ((-3.6, 0.5, 9), (3, 2.8, 2.1), 26), ((4.4, -0.8, 8.8), (2.9, 2.7, 2), 26)], OLIVE, 7)
    m.tris = 700


def ThornBush(m):
    """Bare crooked twigs with a haze of small leaves, 5 high"""
    rng = np.random.default_rng(3)
    for i in range(11):
        a, lean = i * 2.4, rng.uniform(1.6, 4)
        tip = np.array((math.cos(a) * lean, math.sin(a) * lean, rng.uniform(2.6, 5)))
        mid = tip * (0.5, 0.5, 0.45) + rng.uniform(-0.5, 0.5, 3)
        m.add(tube(curve([(0, 0, -0.4), mid, tip], 4), [0.2, 0.16, 0.12, 0.03], 4), "#6b4a38", patchy=0)
        for k in range(7):
            c = mid + (tip - mid) * rng.uniform(0.1, 1.1) + rng.uniform(-0.6, 0.6, 3)
            u, v = rng.normal(size=3) * 0.42, rng.normal(size=3) * 0.42
            leaf_ = Mesh([c, c + u, c + u + v, c + v], [(0, 1, 2), (0, 2, 3), (0, 2, 1), (0, 3, 2)])
            m.add(leaf_, THORN[rng.integers(3)], patchy=0)
    m.tris, m.shaded = 700, 0.2


def DryGrass(m):
    """A tussock, 3 high"""
    rng = np.random.default_rng(8)
    for i in range(26):
        a, out, h = rng.uniform(0, 6.3), rng.uniform(0.8, 2.6), rng.uniform(1.4, 3.2)
        b, w = np.array((math.cos(a), math.sin(a), 0)), np.array((-math.sin(a), math.cos(a), 0)) * 0.16
        p, q, t = b * 0.3, b * out * 0.5 + (0, 0, h * 0.75), b * out + (0, 0, h)
        m.add(Mesh([p - w, p + w, q + w, q - w, t], [(0, 1, 2), (0, 2, 3), (3, 2, 4), (0, 2, 1), (0, 3, 2), (3, 4, 2)]), "#c9a55c", top="#e6cc86", low="#94703f", patchy=0)
    m.shaded = 0.2


def Reeds(m):
    """Green blades at the water, 5 high"""
    DryGrass(m)
    m.parts = [paint(p.moved(size=(1, 1, 1.7)), "#6d8a3f", top="#a5b65a", low="#445f30", patchy=0) for p in m.parts]


def goat(m, coat, dark, head_down=False):
    """3.2 at the shoulder, looks to +Y: beard, swept horns, short tail"""
    body = [ball((0, -1.0, 2.75), (0.82, 1.25, 0.88), 3), ball((0, 0.55, 2.85), (0.78, 1.1, 0.92), 3), ball((0, 1.2, 3.1), (0.55, 0.7, 0.75), 2)]
    nose = np.array((0, 3.1, 1.5) if head_down else (0, 2.75, 4.35))
    back = np.array((0, 2.3, 2.3) if head_down else (0, 2.0, 4.75))
    body += [tube(curve([(0, 1.1, 3.1), (0, 1.8, 2.9) if head_down else (0, 1.6, 3.9), back], 5), [0.55, 0.46, 0.4, 0.36, 0.34], 8), ball(back, (0.4, 0.5, 0.42), 2), tube([back, nose], [0.4, 0.24], 8), ball(nose, 0.25, 1)]
    skin = fused(body, 0.13, 2)
    p = paint(skin, coat, top=coat, low=dark, sharp=80, patchy=0.1)
    patch = np.clip(_noise(p.V, 1.2, 4) * 6 + 0.2, 0, 1)
    p.C = mix(p.C, linear(dark), patch * 0.8)
    m.add(p, tris=520)
    for x in (-0.45, 0.45):
        for y, bend in ((-1.6, -0.25), (1.0, 0.12)):
            m.add(tube([(x, y, 2.6), (x * 1.05, y + bend, 1.35), (x, y - 0.05, 0.22)], [0.36, 0.2, 0.15], 6), coat, low=dark)
            m.add(drum((x, y, -0.05), 0.2, 0.32, 0.16, 6), "#2b211e", patchy=0)
    way = (nose - back) / np.linalg.norm(nose - back)
    up = np.array((0, -way[2], way[1]))
    up = up if up[2] > 0 else -up
    for s in (-1, 1):
        r0 = back + up * 0.3 + (s * 0.17, 0, 0)
        m.add(tube(curve([r0, r0 + up * 0.75 - way * 0.25 + (s * 0.12, 0, 0), r0 + up * 0.95 - way * 1.0 + (s * 0.35, 0, 0), r0 + up * 0.6 - way * 1.6 + (s * 0.55, 0, 0)], 7), np.linspace(0.17, 0.04, 7), 6), "#8b7a62", low="#5d4e40")
        m.add(ball(back + (s * 0.55, 0, 0.08), (0.36, 0.14, 0.13), 1), dark, patchy=0)
        m.add(ball(back + way * 0.35 + up * 0.16 + (s * 0.27, 0, 0), 0.075, 1), "#17100e", patchy=0)
    m.add(tube([nose - up * 0.15 - way * 0.15, nose - up * 0.95 - way * 0.2], [0.17, 0.02], 5), coat)
    m.add(tube([(0, -2.1, 3.2), (0, -2.55, 3.65)], [0.2, 0.05], 5), dark)
    m.tris, m.shaded = 1000, 0.35


def GoatPale(m):
    goat(m, *GOAT[:2])


def GoatBrown(m):
    goat(m, "#8b5c3d", GOAT[2])


def GoatGrazing(m):
    goat(m, "#cdb698", GOAT[1], True)


def folk(m, robe, cloth, load=False):
    """2.5 high, a robe, a head cloth; load: a basket on the back"""
    m.add(lathe([(0, 0), (0.56, 0), (0.48, 0.7), (0.36, 1.3), (0.42, 1.65), (0.16, 1.85), (0, 1.86)], sides=9), robe, low="#5a4234", sharp=70)
    m.add(ball((0, 0.04, 2.13), (0.27, 0.27, 0.31), 2), "#b67c56", patchy=0)
    m.add(ball((0, -0.05, 2.24), (0.33, 0.33, 0.29), 2), cloth, patchy=0)
    for s in (-1, 1):
        m.add(tube([(s * 0.38, 0, 1.6), (s * 0.55, 0.2, 1.15), (s * 0.4, 0.5, 0.95)], 0.12, 5), robe, patchy=0)
    if load:
        m.add(lathe([(0, 0.9), (0.36, 0.9), (0.52, 1.75), (0, 1.75)], (0, -0.6, 0), 8), "#8a6239")
        m.add(ball((0, -0.6, 1.78), (0.45, 0.45, 0.2), 1), "#2f2a2c", patchy=0)
    m.tris = 420


def FolkRust(m):
    folk(m, "#a04a34", "#ecd9b4", True)


def FolkBlue(m):
    folk(m, "#4f6b7c", "#e8dcc4")


def FolkOchre(m):
    folk(m, "#c69a52", "#7c3f33")


# ---- the picture

ROAD = [(-752, 2700, 41), (-790, 2652, 41), (-822, 2628, 33), (-850, 2606, 17), (-868, 2589, 7), (-899, 2545, 7), (-930, 2547, 8), (-962, 2538, 12), (-984, 2520, 25), (-976, 2497, 38), (-956, 2470, 42), (-950, 2435, 42)]
SITS, SITS_Y, BIG = (-956, 2352), 42, 0.84
TURN = 200.0
EYE, LOOK, FOV = (-765, 85, 2705), (-928, 64, 2454), 70
SUN_AT = (-0.76, -0.56, 0.36)  # west, south, up
AIR = "#ecc7a2"


def blend(name, V, T, C, mat):
    return P.place(P.data(name, P.flip(V), T, C, mat))


class Land:
    """The area's real ground, finer, with the road cut into it"""

    def __init__(self, s, finer=3):
        side, step = s["side"], s["step"]
        n = (side - 1) * finer + 1
        at = np.arange(n) / finer
        k, i = np.meshgrid(at, at, indexing="ij")
        self.x0, self.z0, self.step, self.n = s["x"], s["z"], step / finer, n
        H = map_coordinates(np.array(s["heights"]).reshape(side, side), [k, i], order=3, mode="nearest")
        c = np.array(s["colors"]).reshape(side, side, 3) / 255
        self.C = np.stack([map_coordinates(c[..., j], [k, i], order=1) for j in range(3)], -1)
        self.X, self.Z = s["x"] + i * step, s["z"] + k * step
        # the road
        P3 = curve(ROAD, 160)
        P3 = P3[(P3[:, 1] > 2587) | (P3[:, 1] < 2547)]
        near, j = cKDTree(P3[:, :2]).query(np.stack([self.X.ravel(), self.Z.ravel()], -1))
        self.road = near.reshape(n, n)
        want = P3[j, 2].reshape(n, n)
        w = 1 - np.clip((self.road - 7) / 13, 0, 1)
        self.H = H + (want - H) * w * w * (3 - 2 * w)

    def h(self, x, z):
        return map_coordinates(self.H, [[(z - self.z0) / self.step], [(x - self.x0) / self.step]], order=1, mode="nearest")[0]

    def draw(self, mat):
        n, H = self.n, self.H
        gz, gx = np.gradient(H, self.step)
        slope = np.hypot(gx, gz)
        flat = np.stack([self.X.ravel(), self.Z.ravel(), np.zeros(n * n)], -1)
        blot = (_noise(flat, 60, 1) + 0.6 * _noise(flat, 19, 2) + 0.35 * _noise(flat, 7, 3)).reshape(n, n)
        red = np.clip((self.C[..., 0] / np.maximum(self.C[..., 1], 0.01) - 1.25) * 6, 0, 1)
        old = np.where(self.C <= 0.04045, self.C / 12.92, ((self.C + 0.055) / 1.055) ** 2.4)
        lay = lambda A, b, t: A + (linear(b) - A) * np.clip(t, 0, 1)[..., None]
        G = np.tile(linear("#c87a4e"), (n, n, 1))
        G = lay(G, "#dfa56f", blot * 0.9 + 0.15)
        G = lay(G, "#a99a58", (blot - 0.42) * 2.2)  # dry grass
        band = (H + 1.6 * blot) % 11
        S = np.tile(linear("#a84f35"), (n, n, 1))
        S = lay(S, "#dda06c", (band > 8.6) * 1.0)
        S = lay(S, "#843826", (band < 3) * 0.9)
        G = G + (S - G) * np.clip((slope - 0.5) * 2.4, 0, 1)[..., None]
        wet = np.clip((13 - H + 7 * blot) / 6, 0, 1) * np.clip((H + 6) * 2, 0, 1) * np.clip((self.X + 1010) / 60, 0, 1) * np.clip((2650 - self.Z) / 40, 0, 1)
        G = lay(G, "#6f8c45", wet)
        G = lay(G, "#93a653", wet * np.clip(blot * 1.5, 0, 1))
        G = lay(G, "#3f6b62", np.clip(-(H + 6.5) / 5, 0, 1) * 0.8)
        G = lay(G, "#e8c592", (1 - np.clip((self.road + 2.4 * blot - 5.2) / 2.4, 0, 1)) * 0.95)
        G = old * 0.92 * (1 - red[..., None]) + G * red[..., None]
        a = (np.arange(n - 1) + np.arange(n - 1)[:, None] * n).ravel()
        blend("ground", np.stack([self.X, H, self.Z], -1).reshape(-1, 3), np.r_[np.c_[a, a + n, a + 1], np.c_[a + 1, a + n, a + n + 1]], np.clip(G.reshape(-1, 3), 0, 1), mat)


def facing(dx, dz):
    """Degrees about Z for a model whose front shall look to dx, dz on the map"""
    return math.degrees(math.atan2(-dx, -dz))


KNOWN = {}


def put(make, x, y, z, turn=0, size=1, tilt=(0, 0)):
    if make not in KNOWN:
        m = Model(make.__name__)
        make(m)
        KNOWN[make] = [P.data(name, *P.split(mesh), NEON if glows else SOLID, P.split.N) for name, mesh, glows in m.finished()]
        print(make.__name__, [len(me.polygons) for me in KNOWN[make]], flush=True)
    size = size if hasattr(size, "__len__") else (size,) * 3
    f = Matrix.Translation((x, -z, y)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(tilt[0]), 4, "X") @ Matrix.Rotation(math.radians(tilt[1]), 4, "Y") @ Matrix.Diagonal((*size, 1))
    for me in KNOWN[make]:
        P.place(me, f)


def ember_material():
    """Neon whose own colour shows: bright where the vertex colour is"""
    m = P.vertex_material("ember", 1.0)
    s = m.node_tree.nodes["Principled BSDF"]
    s.inputs["Emission Strength"].default_value = 1.7
    return m


def smoke(points, radii, colour, thick, seed=0):
    """A soft column: see-through at its rim. In the game a ParticleEmitter"""
    path = curve(points, 60)
    r = np.interp(np.linspace(0, 1, 60), np.linspace(0, 1, len(radii)), radii)
    t = tube(path, r, 28, close=False)
    size = float(np.mean(radii))
    t = rough_(rough_(t, size * 1.5, size * 0.5, seed), size * 0.6, size * 0.2, seed + 1)
    m = bpy.data.materials.new("smoke")
    m.use_nodes = True
    n = m.node_tree
    new = n.nodes.new
    n.nodes.remove(n.nodes["Principled BSDF"])
    look, clear, body, mixed, power, mul, at = new("ShaderNodeLayerWeight"), new("ShaderNodeBsdfTransparent"), new("ShaderNodeEmission"), new("ShaderNodeMixShader"), new("ShaderNodeMath"), new("ShaderNodeMath"), new("ShaderNodeVertexColor")
    at.layer_name = "Col"
    look.inputs[0].default_value = 0.5
    body.inputs[0].default_value = (*linear(colour), 1)
    power.operation, power.inputs[1].default_value = "POWER", 1.7
    inv = new("ShaderNodeMath")
    inv.operation, inv.inputs[0].default_value = "SUBTRACT", 1
    mul.operation = "MULTIPLY"
    n.links.new(look.outputs["Facing"], inv.inputs[1])
    n.links.new(inv.outputs[0], power.inputs[0])
    n.links.new(power.outputs[0], mul.inputs[0])
    n.links.new(at.outputs[0], mul.inputs[1])
    n.links.new(mul.outputs[0], mixed.inputs[0])
    n.links.new(clear.outputs[0], mixed.inputs[1])
    n.links.new(body.outputs[0], mixed.inputs[2])
    n.links.new(mixed.outputs[0], n.nodes["Material Output"].inputs[0])
    s = np.repeat(np.linspace(0, 1, 60), 28)
    fade = thick * np.clip(s * 14, 0, 1) * (1 - s) ** 1.1
    o = P.place(P.data("smoke", np.stack([t.V[:, 0], -t.V[:, 2], t.V[:, 1]], -1), t.T, np.repeat(fade[:, None], 3, 1), m))
    o.visible_shadow = False


def evening(size, samples):
    P.SUN.update(colour=tuple(linear("#ffcf96")), power=4.9, sky=("#f6dcb4", "#7f9dbb"))
    P.light(size, samples)
    way = Vector(SUN_AT).normalized()
    bpy.data.objects["sun"].rotation_euler = way.to_track_quat("Z", "Y").to_euler()
    bpy.context.scene.cycles.transparent_max_bounces = 16
    n = bpy.context.scene.world.node_tree
    ramp = next(k for k in n.nodes if k.type == "VALTORGB").color_ramp
    ramp.elements[0].color, ramp.elements[0].position = (*linear("#f7dfba"), 1), 0.0
    ramp.elements[1].color, ramp.elements[1].position = (*linear("#6a94c0"), 1), 0.36
    for at, c in ((0.055, "#f5c892"), (0.13, "#e8bb98"), (0.21, "#b3b6bf")):
        ramp.elements.new(at).color = (*linear(c), 1)
    n.nodes["Background"].inputs[1].default_value = 1.05
    # long thin clouds, lit from below
    new, back = n.nodes.new, n.nodes["Background"]
    at, stretch, clouds, cut, over = new("ShaderNodeTexCoord"), new("ShaderNodeMapping"), new("ShaderNodeTexNoise"), new("ShaderNodeMapRange"), new("ShaderNodeMixRGB")
    stretch.inputs["Scale"].default_value = (2.2, 2.2, 17)
    stretch.inputs["Rotation"].default_value = (0.05, 0.03, 0)
    clouds.inputs["Scale"].default_value, clouds.inputs["Detail"].default_value = 1.5, 5
    cut.inputs["From Min"].default_value, cut.inputs["From Max"].default_value, cut.inputs["To Max"].default_value = 0.52, 0.78, 0.6
    over.inputs[2].default_value = (*linear("#fbe3c4"), 1)
    old = back.inputs[0].links[0].from_socket
    n.links.new(at.outputs["Generated"], stretch.inputs[0])
    n.links.new(stretch.outputs[0], clouds.inputs["Vector"])
    n.links.new(clouds.outputs[0], cut.inputs["Value"])
    n.links.new(cut.outputs[0], over.inputs[0])
    n.links.new(old, over.inputs[1])
    n.links.new(over.outputs[0], back.inputs[0])


def seen(x, z, margin=6):
    a = math.atan2(x - EYE[0], -(z - EYE[2])) - math.atan2(LOOK[0] - EYE[0], -(LOOK[2] - EYE[2]))
    a = math.degrees((a + math.pi) % (2 * math.pi) - math.pi)
    return abs(a) < FOV / 2 + margin or math.hypot(x - EYE[0], z - EYE[2]) < 40


def steps(land):
    """Lays the cliff models along the steep edges of the real ground"""
    n, H = land.n, land.H
    gz, gx = np.gradient(H, land.step)
    slope = np.hypot(gx, gz)
    taken = []
    rng = np.random.default_rng(1)
    kinds = (CliffA, CliffB, CliffC, CliffD)
    for k, i in np.argwhere(slope > 0.95)[rng.permutation(int((slope > 0.95).sum()))]:
        x, z, h = land.X[k, i], land.Z[k, i], H[k, i]
        if land.C[k, i, 0] < land.C[k, i, 1] * 1.3 or land.road[k, i] < 22 or not seen(x, z) or math.hypot(x - EYE[0], z - EYE[2]) > 900:
            continue
        if math.hypot(x - EYE[0], z - EYE[2]) < 118 or (x > -770 and z > 2500) or (-1030 < x < -872 and 2480 < z < 2560):
            continue
        d = np.array((gx[k, i], gz[k, i])) / slope[k, i]
        up, down = [np.array([land.h(x + s * d[0] * r, z + s * d[1] * r) for r in (6, 12, 18, 24)]) for s in (1, -1)]
        top, foot = up.max(), down.min()
        if abs(h - (top + foot) / 2) > 5 or top - foot < 16 or (taken and min(math.hypot(x - a, z - b) for a, b in taken) < 25):
            continue
        taken.append((x, z))
        tall = (top - max(foot, -9)) / 34
        put(kinds[rng.integers(4)], x, max(foot, -9) - 0.5, z, facing(-d[0], -d[1]) + rng.uniform(-6, 6), (rng.uniform(0.85, 1.1), 0.9, tall * rng.uniform(1.0, 1.08)))
    print("cliffs", len(taken))
    return taken


def main(path, out, size, samples):
    global SOLID, NEON
    s = json.load(open(path))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    P.HAZE[0] = 2300
    P.SUN["air"] = AIR
    SOLID, NEON = P.vertex_material("solid"), ember_material()
    land = Land(s)
    land.draw(SOLID)
    bpy.ops.mesh.primitive_plane_add(size=9000, location=(-900, -2300, -6))
    bpy.context.object.data.materials.append(P.vertex_material("sea", colour=linear("#5aa39c"), alpha=0.8, rough=0.16))
    steps(land)

    # the Ember, and the steps that closed round him
    gx, gz = SITS
    a = math.radians(TURN)

    def there(x, y):  # his own ground, in studs of the map
        x, y = x * BIG, y * BIG
        return gx + x * math.cos(a) - y * math.sin(a), gz - (x * math.sin(a) + y * math.cos(a))

    put(EmberBody, gx, SITS_Y, gz, TURN, BIG)
    put(EmberArms, gx, SITS_Y, gz, TURN, BIG)
    hx, hz = there(0, 14)
    put(EmberHead, hx, SITS_Y + 146 * BIG, hz, TURN, BIG * 1.16, tilt=(-13, 3))
    for i, (x, y, foot, w, t, off) in enumerate(((-98, -6, 32, 1.35, 1.5, 24), (98, -10, 32, 1.35, 1.35, -26), (-128, -40, 32, 1.6, 2.3, 14), (126, -42, 32, 1.6, 2.1, -14), (-78, -52, 74, 1.7, 2.2, 8), (80, -54, 74, 1.7, 1.9, -8), (0, -62, 74, 1.9, 2.0, 0), (-176, -44, 32, 1.5, 1.6, 22), (172, -40, 32, 1.4, 1.5, -10))):
        px, pz = there(x, y)
        put((CliffA, CliffB, CliffC, CliffD)[i % 4], px, foot, pz, TURN + off, (w, 1.6, t))
    for x, y, h, k in ((-70, 74, 42, 1.6), (72, 70, 42, 1.4), (2, 66, 42, 1.3), (-22, 100, 42, 0.8), (84, 100, 42, 0.8)):
        px, pz = there(x, y)
        put(Scree, px, land.h(px, pz), pz, x * 7, k)
    for x, y, z, k in ((-56, -6, 143, 1.5), (-68, 4, 139, 1.1), (60, -14, 143, 1.4), (22, -26, 149, 1.6), (12, 8, 177, 1.1)):
        px, pz = there(x, y)
        put(ThornBush, px, SITS_Y + z * BIG, pz, x * 5, k)
    fx, fz = there(0, 54)
    fire = bpy.data.objects.new("fire", bpy.data.lights.new("fire", "POINT"))
    fire.data.energy, fire.data.color, fire.data.shadow_soft_size = 7.5e4, linear("#ff7a2c"), 9
    fire.location = (fx, -fz, SITS_Y + 78 * BIG)
    bpy.context.collection.objects.link(fire)

    # the village, stacked up the step under his right hand
    for make, x, z, y, t in (
        (ClayTwo, -906, 2529, 5.5, 0), (ClayDome, -927, 2530, 8, 8), (ClayLow, -888, 2534, 3, -8),
        (ClayTower, -892, 2514, 20, 4), (ClayTwo, -912, 2511, 24, -4), (ClayLow, -935, 2513, 27, 6),
        (ClayTwo, -901, 2493, 35, 6), (ClayDome, -924, 2494, 38, -6), (ClayLow, -948, 2497, 40, 4), (ClayTwo, -935, 2474, 42, 0),
    ):
        put(make, x, y, z, facing(0.62, 0.78) + t, 1.14)
    for x, z, foot, w, t, k in ((-886, 2523, 3, 0.62, 0.5, 0), (-910, 2521, 5, 0.7, 0.55, 1), (-934, 2521, 8, 0.6, 0.55, 2), (-893, 2503, 20, 0.62, 0.45, 3), (-914, 2502, 24, 0.7, 0.4, 0), (-938, 2504, 26, 0.65, 0.42, 1), (-872, 2512, 4, 0.7, 0.8, 2), (-866, 2494, 8, 0.8, 0.95, 3)):
        put((CliffA, CliffB, CliffC, CliffD)[k], x, foot, z, facing(0.4 if x < -880 else 0.9, 0.9 if x < -880 else 0.3), (w, 0.5, t))
    put(Smelter, -1002, 7.5, 2536, facing(0.8, 0.6))
    put(CoalKiln, -972, 7, 2556, facing(0.9, 0.4), 1.15)
    put(CoalKiln, -992, 7, 2560, facing(0.8, 0.6))
    put(Logs, -955, 6, 2561, 30)
    put(Bridge, -883.5, 6.5, 2567, facing(-31, -44))
    for make, x, z, t in ((FolkRust, -912, 2545, 60), (FolkBlue, -936, 2546, 200), (FolkOchre, -964, 2546, 120), (FolkRust, -950, 2541, 80), (FolkOchre, -985, 2543, 70), (FolkBlue, -846, 2609, 120), (FolkRust, -851, 2604, 130), (FolkOchre, -956, 2474, 100)):
        put(make, x, land.h(x, z), z, t, 1.1)
    for make, x, z, k in (
        (Cypress, -880, 2519, 1), (Cypress, -875, 2526, 0.75), (Cypress, -912, 2482, 1.1), (Cypress, -958, 2508, 0.95), (Cypress, -964, 2514, 0.7), (Cypress, -918, 2522, 0.6),
        (Olive, -1016, 2520, 1), (Olive, -1026, 2546, 0.9), (Olive, -944, 2556, 0.8), (Olive, -1010, 2480, 1.2), (Olive, -1040, 2470, 1), (Olive, -844, 2572, 0.8), (Olive, -838, 2500, 1), (Olive, -846, 2470, 1.1), (Olive, -826, 2440, 0.9),
        (Olive, -840, 2400, 1), (Cypress, -834, 2525, 0.8), (Cypress, -826, 2380, 1), (Cypress, -772, 2470, 0.9), (Olive, -770, 2430, 1), (Olive, -776, 2550, 1), (Olive, -766, 2510, 0.9), (Olive, -820, 2350, 1),
    ):
        put(make, x, land.h(x, z) - 0.3, z, x * 3, k)
    rng = np.random.default_rng(6)
    for i in range(420):  # thorns and dry grass where it is flat, thick near the eye
        x, z = (rng.uniform(-1120, -640), rng.uniform(2300, 2660)) if i < 260 else (EYE[0] + rng.uniform(-60, 40), EYE[2] - rng.uniform(4, 60))
        y = land.h(x, z)
        if y < 0 or abs(land.h(x + 3, z) - y) + abs(land.h(x, z + 3) - y) > 2.2 or math.hypot(x - EYE[0], z - EYE[2]) < 13:
            continue
        if land.road[int((z - land.z0) / land.step), int((x - land.x0) / land.step)] < 9 or (-1030 < x < -872 and 2465 < z < 2560):
            continue
        put(ThornBush if rng.random() < 0.3 else DryGrass, x, y, z, rng.uniform(0, 360), rng.uniform(0.6, 1.1))
    put(Outcrop, -815, 28, 2671, 40)
    for i in range(900):
        x, z = rng.uniform(-900, -740), rng.uniform(2300, 2600)
        y = land.h(x, z)
        if -6.5 < y < 11 and land.road[int((z - land.z0) / land.step), int((x - land.x0) / land.step)] > 10:
            put(Reeds, x, y - 0.2, z, i * 50, rng.uniform(0.7, 1.5) * (1.2 if y < 0 else 0.8))
    for make, x, z, k in ((Scree, -742, 2622, 0.8), (ThornBush, -764, 2619, 1.7), (ThornBush, -757, 2611, 1.4), (DryGrass, -768, 2624, 1.2), (DryGrass, -759, 2621, 1.2), (DryGrass, -763, 2604, 1.1), (DryGrass, -770, 2612, 0.9), (Scree, -858, 2618, 0.6), (ThornBush, -826, 2660, 1)):
        put(make, x, land.h(x, z) - 0.2, z, x * 9, k)
    for make, x, z, y, t, k in GOATS:
        put(make, x, y, z, t, k)

    x, z, k, t = GOLEM
    put(Outcrop, x, 50.6 - 34, z, 15, (1.45, 1.4, 1))
    for dx, dz, big in ((11, 6, 1.0), (-12, 7, 0.9), (12, -5, 0.8), (-14, -3, 1.0), (4, 13, 0.8), (-6, 14, 0.7)):
        put(DryGrass, x + dx, 50.3, z + dz, dx * 20, big)
    P.golem(x, 50.4, z, k, t, P.vertex_material("golem"), "Rest")

    top = (*there(0, 34), SITS_Y + 120 * BIG)
    q = np.array((top[0], top[2], top[1]))
    left = np.array(there(-60, 30))
    for j, (sx, h) in enumerate(((-44, 128), (34, 134))):
        bx, bz = there(sx, 22)
        smoke([(bx, SITS_Y + (h - 14) * BIG, bz), (bx + 6, SITS_Y + (h + 22) * BIG, bz - 4), (bx + 30, SITS_Y + (h + 60) * BIG, bz - 20), (bx + 78, SITS_Y + (h + 92) * BIG, bz - 50), (bx + 170, SITS_Y + (h + 118) * BIG, bz - 90)], (3, 7, 12, 19, 30), "#f1d9c4", 0.42 if j else 0.55, j)
    for x, y, z, r in ((-1002, 27, 2536, 1.8), (-972, 16, 2556, 1.1), (-992, 15, 2560, 0.9)):
        smoke([(x, y, z), (x + 2, y + 14, z - 1), (x + 9, y + 32, z - 4), (x + 24, y + 48, z - 9)], (r, r * 1.8, r * 3, r * 5), "#cdb8ac", 0.6, int(-x))

    evening(size, samples)
    P.camera(P.flip(EYE)[0], P.flip(LOOK)[0], FOV)
    P.shoot(out)


GOATS = [(GoatPale, -811, 2676, 62.6, 330, 1.1), (GoatGrazing, -818, 2673, 62.4, 100, 1.1), (GoatBrown, -806, 2669, 62.4, 20, 1.1), (GoatPale, -822, 2667, 62.4, 280, 0.7)]
GOLEM = (-791, 2612, 4.0, 30)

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
