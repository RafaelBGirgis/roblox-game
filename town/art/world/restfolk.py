"""Wakestone, the village of the rune keepers in Giants' Rest: low houses of field stone under turf and slate, their hall with
its bell, and the deer and rooks that live round the sleepers."""
# set: WorldRestFolk
import math

import numpy as np
from model import *

ROUGH = "HouseTurf HouseLow HouseSlate KeepersHall".split()  # rough stone in the game (Plaster), the rest is smooth

WALL, WALL_TOP, WALL_LOW = "#a89c86", "#cbbfa6", "#857a68"
TURF, TURF_TOP, TURF_LOW = "#6f9444", "#9dba5c", "#4d6f38"
SLATE, SLATE_TOP, SLATE_LOW = "#6f7782", "#939ba2", "#4d545f"
TIMBER, TIMBER_LOW = "#6f5540", "#46352a"
BOARD, BOARD_LOW = "#c4b595", "#a0926f"
PANE = "#ffb45e"


def rubble(m, at, size, seed, stone=1.7, tris=200):
    skin, joint = stones(fine(box(at, size, 0.25), 0.36), stone, 0.16, 0.09, seed)
    m.add(skin, WALL, joint=joint * 0.8, top=WALL_TOP, low=WALL_LOW, patchy=0.25, sharp=34, seed=seed, tris=tris)


def covered(m, long, wide, eave, ridge, turf, seed, segs=4):
    """A steep roof along X, sagging a little; slate in courses, or one coat of turf with a soft ridge"""
    half, xs = wide / 2 + 1.1, np.linspace(-long / 2 - 0.9, long / 2 + 0.9, segs + 1)
    courses = 1 if turf else 6
    side = []  # from the eave up to the ridge: out, height
    for c in range(courses):
        for t, lift in ((c / courses, 0.5 if turf else 0.55), ((c + 1) / courses, 0.62 if turf else 0.22)):
            side.append((half * (1 - t), eave - 0.9 + (ridge - eave + 0.9) * t + lift))
    if turf:
        side = [side[0], (half * 0.52, (side[0][1] + side[1][1]) / 2 + 0.45), (half * 0.1, side[1][1] + 0.05)]
    under = [(half - 0.15, eave - 1.0)]
    ring = under + side + [(-y, z) for y, z in reversed(side)] + [(-y, z) for y, z in under] + [(0, ridge - 0.5)]
    V, T, n = [], [], len(ring)
    for i, x in enumerate(xs):
        sag = -0.4 * (1 - (2 * x / long) ** 2)
        for k, (y, z) in enumerate(ring):
            t = np.clip((z - eave) / (ridge - eave), 0, 1)
            wave = 0.14 * math.sin(i * 2.1 + k * 1.3 + seed)
            V.append((x + (wave if i in (0, segs) else 0), y + wave * 0.5, z + sag * t + wave * 0.6))
    for i in range(segs):
        for k in range(n):
            a, b = i * n + k, i * n + (k + 1) % n
            T += [(a, a + n, b), (b, a + n, b + n)]
    for i, flip in ((0, 1), (segs, 0)):  # the ends: a band along the edge
        half_n = n // 2
        for k in range(half_n):
            a, b, c, d = i * n + k, i * n + k + 1, i * n + n - 2 - k, i * n + n - 3 - k
            mid = i * n + n - 1
            for t in ((a, b, mid), (d, c, mid)):
                T.append(t if flip else t[::-1])
    hull = Mesh(V, T)
    if hull.normals()[2][2] < 0:
        hull.T = hull.T[:, ::-1]
    look = (TURF, TURF_TOP, TURF_LOW) if turf else (SLATE, SLATE_TOP, SLATE_LOW)
    m.add(hull, look[0], top=look[1], low=look[2], patchy=0.4, sharp=40 if turf else 20, seed=seed)
    if turf:
        rng = np.random.default_rng(seed)
        for i in range(12):
            t = 0.0 if i < 7 else rng.uniform(0.4, 1)
            y, z = (half * (1 - t)) * (-1) ** i, eave - 0.45 + (ridge - eave + 0.7) * t
            m.add(drum((rng.uniform(-long / 2, long / 2), y, z), 0.4, rng.uniform(0.7, 1.1), 0, sides=3, turn=(rng.uniform(-25, 25), rng.uniform(-25, 25), 0)), TURF_TOP, patchy=0)


def window(m, x, y, z, wide=1.5, tall=1.6):
    m.add(box((x, y, z), (wide, 0.4, tall), 0), TIMBER, low=TIMBER_LOW, sharp=25)
    for d in (-1, 1):
        m.glow(box((x + d * wide * 0.22, y + 0.2, z), (wide * 0.32, 0.08, tall * 0.74), 0), PANE)


def house(m, long, wide, wall, ridge, seed, turf, lit, tris):
    """The door in its long side looks to +Y"""
    rubble(m, (0, 0, wall / 2 - 0.6), (long, wide, wall + 1.2), seed, tris=250)
    for k in (-1, 1):  # gables: boards between timbers
        x = k * (long / 2 - 0.25)
        tri = Mesh([(x, -wide / 2, wall - 0.2), (x, wide / 2, wall - 0.2), (x, 0, ridge - 0.3)], [(0, 1, 2) if k > 0 else (2, 1, 0)])
        m.add(tri, BOARD, low=BOARD_LOW, sharp=20)
        out = x + k * 0.12
        for a, b in (((-wide / 2, wall), (wide / 2, wall)), ((0, wall), (0, ridge - 0.4)), ((-wide / 4, (wall + ridge) / 2), (wide / 4, (wall + ridge) / 2))):
            m.add(tube([(out, *a), (out, *b)], 0.27, 4, False), TIMBER, low=TIMBER_LOW, sharp=30)
    covered(m, long, wide, wall, ridge, turf, seed)
    y = wide / 2
    m.add(box((0, y + 0.1, 1.5), (1.8, 0.3, 3.0), 0), TIMBER, low=TIMBER_LOW, sharp=25)
    for x in (-1.15, 1.15):
        m.add(box((x, y + 0.15, 1.65), (0.46, 0.55, 3.5), 0), WALL_TOP, low=WALL_LOW, sharp=25)
    m.add(box((0, y + 0.2, 3.45), (3.2, 0.7, 0.55), 0), WALL_TOP, sharp=25)
    m.add(box((0, y + 0.9, 0.0), (2.6, 1.4, 0.35), 0), WALL_TOP, sharp=25)
    for x in lit:
        window(m, x, y + 0.05, 2.5)
    rubble(m, (long / 2 - 1.8, -1.4, ridge - 0.9), (1.8, 1.8, 5.2), seed + 1, 1.0, 44)  # chimney
    m.tris = tris


def HouseTurf(m):
    """A keeper's house, 12 long, 11 to the ridge, turf on its roof; the door looks to the front"""
    house(m, 12, 9, 4.4, 11, 1, True, (-3.6, 3.6), 600)


def HouseSlate(m):
    """The larger one, under slate: 14 long, 12.6 high"""
    house(m, 14, 9.6, 4.9, 12.6, 2, False, (-4.2, 4.2), 700)


def KeepersHall(m):
    """The keepers' hall, 22 long under slate; at its end (+X) a slender gable of stone with the bell, 27 high, and the door in it"""
    long, wide, wall, ridge = 21, 11, 6.4, 15.4
    rubble(m, (0, 0, wall / 2 - 0.6), (long, wide, wall + 1.2), 7, 2.0, 250)
    covered(m, long - 1, wide, wall, ridge, False, 7)
    x = -(long / 2 - 0.25)
    m.add(Mesh([(x, -wide / 2, wall - 0.2), (x, wide / 2, wall - 0.2), (x, 0, ridge - 0.3)], [(1, 0, 2)]), BOARD, low=BOARD_LOW, sharp=20)
    m.add(tube([(x - 0.12, 0, wall), (x - 0.12, 0, ridge - 0.4)], 0.3, 4, False), TIMBER, low=TIMBER_LOW)
    for lx in (-6.5, -1.5, 3.5):
        for s in (-1, 1):
            m.add(box((lx, s * (wide / 2 + 0.05), 3.6), (1.5, 0.4, 2.9), 0), WALL_TOP, low=WALL_LOW, sharp=25)
            m.glow(box((lx, s * (wide / 2 + 0.27), 3.6), (0.8, 0.08, 2.2), 0), PANE)
    x = 10.9
    skin = fine(box((x, 0, 8.4), (1.9, 11.8, 19.6), 0.2), 0.45)
    skin.V[:, 1] *= 1 - 0.68 * np.clip((skin.V[:, 2] - 7) / 11, 0, 1)  # shoulders run in to the bell
    skin, joint = stones(skin, 2.0, 0.12, 0.07, 9)
    m.add(skin, "#b3a78f", joint=joint * 0.7, top="#d2c6ac", low="#8f8470", sharp=34, tris=230)
    for y in (-1.45, 1.45):
        m.add(box((x, y, 20.4), (1.5, 0.95, 5.4), 0), "#c0b49b", top="#d8ccb2", sharp=30)
    cap = Mesh([(x - 1.1, -2.7, 23), (x + 1.1, -2.7, 23), (x + 1.1, 2.7, 23), (x - 1.1, 2.7, 23), (x - 1.1, 0, 26.6), (x + 1.1, 0, 26.6)], [(0, 1, 5), (0, 5, 4), (2, 3, 4), (2, 4, 5), (1, 2, 5), (3, 0, 4), (0, 3, 2), (0, 2, 1)])
    m.add(cap, SLATE, top=SLATE_TOP, sharp=20)
    m.add(lathe([(0, 2.1), (0.4, 2.0), (0.6, 1.1), (1.0, 0.1), (0, 0)], (x, 0, 19.7), 7), "#a8824a", top="#d9b777", low="#6f5330", sharp=60)
    m.add(box((x + 0.95, 0, 2.1), (0.3, 2.9, 4.6), 0), TIMBER, low=TIMBER_LOW, sharp=25)
    a = np.linspace(0, math.pi, 5)
    m.add(tube([(x + 1.0, 1.9, -0.2)] + [(x + 1.0, 1.9 * math.cos(t), 4.0 + 1.6 * math.sin(t)) for t in a] + [(x + 1.0, -1.9, -0.2)], 0.42, 4), "#d2c6ac", sharp=40)
    m.glow(box((x + 1.0, 0, 9.8), (0.14, 0.7, 2.8), 0), PANE)
    m.tris = 1000


def FieldWall(m):
    """A dry stone wall, 10 long, 2 high, turf on its top"""
    skin, joint = stones(fine(box((0, 0, 0.8), (10.4, 1.4, 2.7), 0.25), 0.4), 1.7, 0.16, 0.1, 3)
    m.add(skin, WALL, joint=joint * 0.8, top=WALL_TOP, low=WALL_LOW, moss=TURF, mossy=0.8, sharp=34, tris=130)
    m.tris = 130


def Hood(m):
    """The hood of a keeper, for the head of a villager whose middle is at 0; white, to be tinted"""
    m.add(lathe([(0.46, -0.36), (0.42, 0.05), (0.27, 0.36), (0, 0.5)], (0, -0.07, 0), 7), "#ffffff", low="#d8d2ca", sharp=70)
    m.shaded = 0.2
    m.tris = 40


# ---- deer and rooks


def deer(m, stag, grazing):
    coat, belly, dark = "#96633f", "#c39c74", "#5b3d2a"
    s = [ball((0, 0.95, 2.75), (0.52, 0.8, 0.68), 2), ball((0, -0.1, 2.72), (0.48, 0.95, 0.56), 2), ball((0, -1.1, 2.85), (0.5, 0.72, 0.62), 2)]
    if grazing:
        neck, head = [(0, 1.4, 2.8), (0, 2.1, 2.1), (0, 2.5, 1.1)], ((0, 2.72, 0.75), (0.24, 0.3, 0.52))
    else:
        neck, head = [(0, 1.35, 2.95), (0, 1.8, 3.7), (0, 2.0, 4.5)], ((0, 2.35, 4.62), (0.24, 0.56, 0.28))
    s += [tube(neck, [0.46, 0.33, 0.23], 8), ball(*head, 2)]
    for k in (-1, 1):
        s += [ball((k * 0.28, -1.25, 2.4), (0.26, 0.42, 0.7), 2), ball((k * 0.26, 0.95, 2.35), (0.22, 0.32, 0.6), 2)]
    m.add(fused(s, 0.13, 1), coat, top="#b17c50", low=belly, sharp=88, tris=130)
    for k in (-1, 1):
        for y, knee in ((1.05 + 0.12 * k, 0.1), (-1.4 - 0.15 * k, -0.22)):
            m.add(tube([(k * 0.27, y, 2.1), (k * 0.27, y + knee, 1.15), (k * 0.27, y + knee * 0.3, 0)], [0.18, 0.11, 0.1], 3), coat, low=dark, sharp=80)
        hy, hz = head[0][1] - 0.3, head[0][2] + (0.25 if not grazing else 0.45)
        m.add(tube([(k * 0.16, hy, hz), (k * 0.5, hy - 0.12, hz + 0.24)], [0.14, 0.03], 3), coat, sharp=80)
        if stag:
            m.add(tube([(k * 0.12, hy, hz), (k * 0.6, hy - 0.45, hz + 0.75), (k * 0.85, hy - 0.2, hz + 1.5), (k * 0.6, hy + 0.15, hz + 2.1)], [0.1, 0.09, 0.07, 0.03], 3), "#c9b694", sharp=60)
            for t, u in (((0.35, -0.2, 0.4), (0.4, 0.45, 0.7)), ((0.75, -0.38, 1.1), (0.8, 0.3, 1.45))):
                m.add(tube([(k * t[0], hy + t[1], hz + t[2]), (k * u[0], hy + u[1], hz + u[2])], [0.08, 0.03], 3), "#c9b694")
    m.add(ball((0, -1.82, 2.95), (0.24, 0.12, 0.34), 1), "#eadfc8", patchy=0, sharp=88, tris=12)
    m.tris = 270 if stag else 210


def Stag(m):
    """A red deer, 3.4 at the shoulder, its antlers at 7; it looks to the front"""
    deer(m, True, False)


def Hind(m):
    """A hind that grazes"""
    deer(m, False, True)


def Rook(m):
    """A rook in the air, 3.4 across its wings; its middle at 0"""
    m.add(tube([(0, -1.3, 0.05), (0, -0.5, 0), (0, 0.3, 0.02), (0, 0.75, 0.12), (0, 1.15, 0.05)], [0.24, 0.26, 0.3, 0.2, 0.03], 5), "#33343c", top="#4c4e5a", sharp=80)
    for k in (-1, 1):
        m.add(sheet([(0, 0.4, 0.1), (0, -0.4, 0.1), (k * 0.95, 0.55, 0.34), (k * 0.95, -0.4, 0.3), (k * 1.75, 0.1, 0.2), (k * 1.6, -0.5, 0.18)], [(0, 1, 3, 2), (2, 3, 5, 4)], 0.06), "#33343c", top="#4c4e5a", sharp=60)
    m.tris = 80
