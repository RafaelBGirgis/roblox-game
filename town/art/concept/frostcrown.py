"""Concept picture of the Frostcrown: the Snowed-in One, asleep on his folded arm, with a mining village under his hand.

    HAMLETS=2 lune run tests/preview/world_view.luau /tmp/fc_concept.json 1250 150 900 Frostcrown
    /tmp/bv/bin/python art/concept/frostcrown.py OUT.jpg [--size 640x360] [--samples 8] [--sheet]

The ground is today's (heights of world_view.luau) with drifts, crags and a level place for the village laid over it.
Every model is a function as in art/world/*.py: +Y is its front, 1 unit = 1 stud. In the sleeper +X is therefore left in the picture.
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [f"{HERE}/../kit", f"{HERE}/../world"]
import bpy
import numpy as np
from mathutils import Matrix, Vector
from scipy import ndimage

import picture as P
import rest
from model import *
from mathutils import noise as bnoise
from rest import fitted, lump, reach

SNOW, SNOW_LOW = "#f3f7fc", "#cfdeef"
SLATE, SLATE_LOW = "#59636f", "#3d4651"
WALL, WALL_TOP, WALL_LOW = "#a39884", "#beb39c", "#6f6758"
TIMBER, TIMBER_LOW = "#6b4a33", "#432e20"
ICE, ICE_TOP, ICE_LOW = "#5fb2d6", "#d3eef8", "#1f6ea3"
FIR, FIR_TOP, FIR_LOW = "#2f5847", "#4a7558", "#1c3a34"
RUNE, WARM = "#7fe6f2", "#ffbe6a"
GEM, GEM_TOP, GEM_LOW = "#6c5bc0", "#b9a8f0", "#3d3186"
rest.MOSS, rest.MOSS_TOP, rest.MOSS_LOW = SNOW, SNOW, SNOW_LOW  # what the area lays on its sleeper is snow
JOINT = "#6a5f52"


# ---- the sleeper: 0,0,0 is the ground in front of his chest


def snowcap(m, skin, seed=0, thick=5.0, steep=0.55, tris=300, low=None):
    """Snow where the skin looks up: a thick soft layer with a rounded rim that follows the shape under it"""
    N, z = skin.normals(), skin.V[:, 2]
    blotch = np.array([bnoise.noise(Vector(p) / 22 + Vector((seed, 3.1, 0.4))) for p in skin.V])
    lies = np.clip((N[:, 2] - steep + 0.22 * blotch) * 4, 0, 1)
    if low is not None:
        lies *= z > low
    out = skin.copy()
    out.V = skin.V + (N * 0.45 + (0, 0, 0.6)) * (np.sqrt(lies) * thick)[:, None] - N * ((lies <= 0) * 2.0)[:, None]
    keep = lies[out.T].max(1) > 0
    used, back = np.unique(out.T[keep], return_inverse=True)
    m.add(Mesh(out.V[used], back.reshape(-1, 3)), SNOW, tris=tris, low=SNOW_LOW, sharp=88, patchy=0.03)


def carved(m, skin, strokes, r=1.0):
    """A rune cut into the front of the skin: a dark groove with light in its depth. strokes: lines of (x, z)"""
    for line in strokes:
        Q = []
        for (x0, z0), (x1, z1) in zip(line, line[1:]):
            for t in np.linspace(0, 1, 5)[:-1]:
                Q.append((x0 + (x1 - x0) * t, z0 + (z1 - z0) * t))
        Q.append(line[-1])
        on = np.array([(x, reach(skin, x, z, 1, 2.5), z) for x, z in Q])
        m.add(tube(on + (0, 0.6, 0), r * 2.1, 5), JOINT, patchy=0, sharp=80)
        m.glow(tube(on + (0, 1.1 + r, 0), r * 0.85, 4), RUNE)


def icicle(at, r, long, sides=5):
    return lathe([(0, -long), (r * 0.5, -long * 0.5), (r, 0), (0, r * 0.6)], at, sides)


def ice(m, mesh, tris=None, sharp=30):
    m.add(mesh, ICE, top=ICE_TOP, low=ICE_LOW, sharp=sharp, patchy=0.12, tris=tris)


def SleeperHead(m):
    """112 tall, 0,0,0 is its middle: a long old face under one heavy brow, and a beard that froze"""
    skull = [rock((0, -8, 16), (86, 86, 78), 1, cuts=20), rock((0, -4, 40), (78, 74, 30), 2), rock((0, 0, -24), (66, 62, 52), 6, cuts=18)]
    fitted(m, skull, 3.0, 25, each=20, core=120, seed=3, joint=JOINT, mossy=0.7)
    # The face is one piece, hewn in planes: temples, cheeks, a nose that grows out of the brow
    face = [
        rock((0, 24, -4), (68, 34, 60), 3, cuts=18), rock((0, 26, -32), (50, 32, 34), 4),
        box((0, 42, 22), (72, 19, 13), 4, (-10, 0, 0)), box((-20, 43, 25), (36, 19, 12), 4, (-8, 9, 7)), box((20, 43, 25), (36, 19, 12), 4, (-8, -9, -7)),
        box((0, 43, 4), (12, 22, 40), 4, (14, 0, 0)), box((0, 50, -12), (19, 14, 11), 4, (10, 0, 0)),
        box((24, 33, -11), (20, 20, 15), 5, (0, 24, -24)), box((-24, 33, -11), (20, 20, 15), 5, (0, -24, 24)),
        box((0, 38, -27), (35, 14, 7), 3), box((0, 37, -37), (28, 14, 8), 3),
    ]
    face = rough_(fused(face, 1.5, 2), 13, 1.5, 4)
    face, joint = stones(face, 21, 0.05, 0.02, 6)
    m.add(face, ROCK, tris=900, top=ROCK_TOP, low=ROCK_LOW, moss=SNOW, mossy=0.86, joint=joint * 0.8, sharp=44)
    for s in (-1, 1):
        m.add(ball((s * 18, 34.5, 7), (11.5, 7.6, 7.5), 3), ROCK, tris=90, top=ROCK_TOP, low=ROCK_LOW, sharp=88, patchy=0.05)
        a = np.radians(np.linspace(200, 340, 9))  # the closed lid
        lash = np.stack([s * 18 + 12 * np.cos(a), 35.6 + 7.0 * np.sqrt(np.maximum(1 - np.cos(a) ** 2 * 0.9, 0)), 5.5 + 4.5 * np.sin(a)], -1)
        m.add(tube(lash, [0.4, 0.8, 1.1, 1.3, 1.3, 1.3, 1.1, 0.8, 0.4], 5), "#3a3029", tris=80, patchy=0, sharp=88)
        lump(m, (s * 44, -6, 0), (11, 24, 36), 11 + s, 50, mossy=0.8)  # ear
        cap = ball((s * 21, 42, 31.5), (17, 9, 3.6), 3)  # snow on the brow
        m.add(rough_(cap, 9, 1.6, 4 + s), SNOW, tris=70, low=SNOW_LOW, sharp=88, patchy=0.03)
    mouth = [(x, reach(face, x, -32 - abs(x) * 0.12, 1, 1.6) - 0.2, -32 - abs(x) * 0.12) for x in (-16, -9, 0, 9, 16)]
    m.add(tube(curve(mouth, 9), [0.4, 0.8, 1.1, 1.2, 1.2, 1.2, 1.1, 0.8, 0.4], 5), "#3a3029", patchy=0, sharp=88)
    snowcap(m, fused([rock((0, -8, 17), (87, 87, 78), 1, cuts=20), rock((0, -4, 40), (79, 75, 30), 2)], 3.0, 2), 2, 7, 0.5, 260)
    rng = np.random.default_rng(5)
    # the beard: hoarfrost and ice in long locks that lie over his arm
    for i in range(23):
        a = math.radians(-78 + i * 156 / 22)
        x, y = 33 * math.sin(a), 14 + 27 * math.cos(a)
        long = (30 + 22 * math.cos(a) ** 2) * rng.uniform(0.8, 1.1)
        root = -38 + 24 * abs(math.sin(a)) ** 2
        P_ = curve([(x * 0.9, y - 4, root), (x * 1.08, y + 4, root - long * 0.35), (x * 0.92, y + 3, root - long * 0.75), (x * 0.86, y + 1, root - long)], 6)
        m.add(tube(P_, np.array((4.2, 5.4, 5.0, 3.9, 2.2, 0.3)) * rng.uniform(0.85, 1.15), 6), ("#dfeaf4", "#c3dcec", "#eef4fa")[i % 3], low="#8fbfdc", sharp=60, tris=56)
    for x in (-38, -34.5, -31, -27, -23, 23, 26, 30, 34, 37.5, -12, 12.5):
        ice(m, icicle((x + rng.uniform(-1, 1), 48 - abs(x) * 0.1, 18), 1.3, rng.uniform(6, 15) * (0.5 if abs(x) < 20 else 1), 5))
    whole = fused([face, rock((0, -4, 38), (82, 82, 32), 2)], 2.5, 1)
    carved(m, whole, [[(0, 36), (0, 48)], [(-6, 45), (0, 39), (6, 45)]], 0.6)
    m.tris = 3300


def SleeperArm(m):
    """Shoulder, upper arm, elbow and the forearm he sleeps on"""
    shoulder = [rock((104, -78, 88), (92, 84, 84), 1, cuts=20), rock((62, -104, 92), (90, 70, 70), 2)]
    fitted(m, shoulder, 3.6, 30, each=18, core=80, seed=4, joint=JOINT, mossy=0.62)
    snowcap(m, fused(shoulder, 3.6, 2), 6, 9, 0.42, 240)
    upper = [rock((116, -42, 62), (54, 62, 56), 3), rock((118, -10, 38), (50, 54, 50), 4)]
    fitted(m, upper, 3.0, 25, each=17, core=60, seed=6, joint=JOINT, mossy=0.7)
    fore = [rock((108, 20, 23), (58, 50, 50), 5), rock((66, 36, 24), (62, 44, 46), 6), rock((18, 46, 24), (62, 42, 44), 7), rock((-28, 53, 25), (56, 40, 41), 8), rock((-62, 58, 28), (34, 36, 35), 9)]
    fitted(m, fore, 3.0, 23, each=18, core=130, seed=7, joint=JOINT, mossy=0.75)
    skin = fused(fore, 3.0, 2)
    snowcap(m, skin, 9, 6, 0.62, 200)
    for x, sign in ((-12, [[(0, -7), (0, 7)], [(-5, 2), (0, 7), (5, 2)]]), (30, [[(0, -7), (5, 0), (0, 7), (-5, 0), (0, -7)]])):
        carved(m, skin, [[(x + a, 21 + b) for a, b in line] for line in sign], 0.55)
    m.tris = 2300


def SleeperHand(m):
    """His hand stands on its fingertips and roofs a hollow 26 high; the wrist is where the forearm ends"""
    palm = [rock((-104, 64, 41), (66, 62, 25), 1, cuts=20), rock((-80, 60, 34), (34, 38, 31), 2)]
    fitted(m, palm, 2.4, 20, each=18, core=60, seed=8, joint=JOINT, mossy=0.75)
    snowcap(m, fused(palm, 2.4, 2), 3, 5, 0.6, 120)
    for i, (x, y, way, long) in enumerate(((-122, 88, 58, 0.95), (-131, 74, 32, 1.1), (-133, 57, 8, 1.12), (-128, 40, -16, 0.95))):
        c, s = -math.cos(math.radians(way)), math.sin(math.radians(way))
        for k, (out, z, size, tilt) in enumerate(((6, 42, (30, 18, 18), 6), (28, 33, (28, 16.5, 16.5), 42), (43, 13, (31, 15, 15), 74))):
            stone_ = rock((0, 0, 0), size, i * 3 + k + 30, cuts=14, detail=3, rough=0.03).moved(turn=(0, tilt, 0)).moved((x + c * out * long, y + s * out * long, z), (0, 0, 180 - way))
            m.add(stone_, ROCK, tris=52, top=ROCK_TOP, low=ROCK_LOW, moss=SNOW, mossy=0.8, sharp=48, seed=i + k)
        m.add(rough_(ball((x + c * 5, y + s * 5, 50.5), (11, 9, 3.4), 2), 5, 1, i), SNOW, tris=40, low=SNOW_LOW, sharp=88, patchy=0.03)
    for k, (at, size, way) in enumerate((((-82, 88, 30), (21, 32, 20), (-28, 0, 8)), ((-85, 107, 13), (18, 21, 29), (12, 0, 8)))):
        lump(m, at, size, 50 + k, 60, way, mossy=0.85)  # the thumb
    m.tris = 1200


def Glacier(m):
    """Old blue ice that fills the crook of his arm and breaks over it"""
    parts = [rock((74, -40, 44), (62, 60, 74), 1), rock((84, -8, 42), (44, 46, 52), 2), rock((70, 34, 40), (40, 40, 26), 3), rock((68, 58, 26), (36, 20, 46), 4), rock((68, 66, 8), (42, 30, 26), 5)]
    skin, joint = stones(fine(fused(parts, 2.6, 2), 2.0), 15, 0.3, 0.16, 3)
    m.add(skin, ICE, tris=900, top=ICE_TOP, low=ICE_LOW, joint=joint, crack=ICE_LOW, sharp=26, patchy=0.15)
    rng = np.random.default_rng(2)
    for i in range(13):
        x = 50 + i * 3 + rng.uniform(-1, 1)
        ice(m, icicle((x, 66 + 6 * math.sin(i), 44 - 8 * rng.random()), 2.4, rng.uniform(12, 28), 5))
    snowcap(m, fused(parts, 2.6, 2), 4, 3.5, 0.75, 160)
    m.tris = 1300


# ---- the village: stone below, timber above, slate and snow


def slope(half, foot, ridge, long, thick, seed=None, sag=0.0):
    """Both sides of a steep roof as one closed skin along Y; with a seed it is snow: uneven, thicker towards the eaves, hanging over"""
    across, along = 12, 9
    u, v = np.linspace(-1, 1, across + 1), np.linspace(-long / 2, long / 2, along)
    low = np.array([[(a * half, b, ridge - (ridge - foot) * abs(a)) for a in u] for b in v])
    n = np.array([(math.copysign(ridge - foot, a) if abs(a) > 0.01 else 0, 0, half) for a in u])
    n = n / np.linalg.norm(n, axis=1)[:, None]
    t = np.full((along, across + 1), thick, float)
    if seed is not None:
        rng = np.random.default_rng(seed)
        t *= 0.8 + 0.35 * np.abs(u) + rng.uniform(-0.18, 0.18, t.shape)
        t[:, 0] *= 0.75
        t[:, -1] *= 0.75
        low[:, :, 2] -= sag * np.abs(u)[None] ** 6
        low[:, 0, 0] -= rng.uniform(0, 0.5, along)
        low[:, -1, 0] += rng.uniform(0, 0.5, along)
    top = low + n[None] * t[..., None]
    w = across + 1
    V = np.r_[top.reshape(-1, 3), low.reshape(-1, 3)]
    k = along * w
    T = []
    for j in range(along - 1):
        for i in range(across):
            a, b, c, d = j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i
            T += [(a, b, c), (a, c, d), (a + k, c + k, b + k), (a + k, d + k, c + k)]
        for i, flip in ((0, 1), (across, 0)):
            a, d = j * w + i, (j + 1) * w + i
            T += [(a, d, d + k), (a, d + k, a + k)] if flip else [(a, d + k, d), (a, a + k, d + k)]
    for j, flip in ((0, 0), (along - 1, 1)):
        for i in range(across):
            a, b = j * w + i, j * w + i + 1
            T += [(a, a + k, b + k), (a, b + k, b)] if not flip else [(a, b + k, a + k), (a, b, b + k)]
    return Mesh(V, T)


def window(m, at, turn=0, wide=1.3, high=1.5):
    frame = lambda s: s.moved(turn=(0, 0, turn)).moved(at)
    m.add(frame(box((0, 0, 0), (wide + 0.5, 0.35, high + 0.5), 0)), TIMBER_LOW, patchy=0)
    m.glow(frame(box((0, 0.16, 0), (wide, 0.12, high), 0)), WARM)
    m.add(frame(box((0, 0.26, 0), (0.14, 0.1, high), 0)), TIMBER_LOW, patchy=0)
    m.add(frame(box((0, 0.26, 0.1), (wide, 0.1, 0.14), 0)), TIMBER_LOW, patchy=0)


def masonry(m, w, l, h, seed, skip=()):
    """Four walls of field stones laid in courses over a dark core"""
    rng = np.random.default_rng(seed)
    m.add(box((0, 0, h / 2 - 0.6), (w - 0.5, l - 0.5, h + 1.2), 0), WALL_LOW, patchy=0)
    rows = max(2, round(h / 1.25))
    for side in range(4):
        far, long = (l, w) if side % 2 == 0 else (w, l)
        for r in range(rows):
            x = -long / 2
            while x < long / 2 - 0.3:
                wide = min(rng.uniform(1.3, 2.7), long / 2 - x)
                tall = h / rows
                b = box((0, 0, 0), (wide - 0.12, 0.7, tall - 0.12), 0)
                b.V *= 1 + rng.uniform(-0.1, 0.06, b.V.shape)
                b = b.moved((x + wide / 2, far / 2 - 0.15 + rng.uniform(-0.08, 0.12), (r + 0.5) * tall)).moved(turn=(0, 0, side * 90))
                b.T = b.T[~(b.normals()[b.T].mean(1) @ rotation(0, 0, side * 90) @ (0, 1, 0) < -0.4)]
                m.add(b, (WALL, WALL_TOP, "#8f8676", "#a89a80")[int(rng.integers(4))], patchy=0.1, sharp=30, low=None)
                x += wide


def house(m, w, l, wall, ridge, seed, upper=0.0, chimney=1):
    """w wide, l deep, its gable and door to the front; `upper` is a timbered storey over the stones"""
    masonry(m, w, l, wall, seed)
    eave = wall + upper
    if upper:
        m.add(box((0, 0, wall + upper / 2), (w + 0.7, l + 0.7, upper), 0), "#d9cfb9", low="#b5a88e", sharp=30)
    front = Mesh([(-w / 2 - 0.3, y, eave) if i == 0 else (w / 2 + 0.3, y, eave) if i == 1 else (0, y, ridge) for y in (l / 2 + 0.3, -l / 2 - 0.3) for i in range(3)], [(0, 2, 1), (3, 4, 5), (0, 3, 5), (0, 5, 2), (1, 2, 5), (1, 5, 4)])
    m.add(front, "#8a6547" if not upper else "#d9cfb9", low=TIMBER_LOW if not upper else "#b5a88e", sharp=20)
    for s in (-1, 1):  # beams of the gables
        y = s * (l / 2 + 0.42)
        beam = lambda a, b, t=0.5: m.add(tube([a, b], t * 0.62, 4), TIMBER, low=TIMBER_LOW, sharp=30)
        beam((-w / 2 - 0.4, y, eave), (w / 2 + 0.4, y, eave))
        beam((0, y, eave), (0, y, ridge - 0.4))
        k = 0.45
        beam((-w / 2 * (1 - k), y, eave + (ridge - eave) * k), (w / 2 * (1 - k), y, eave + (ridge - eave) * k))
        if upper:
            beam((-w / 2 - 0.4, y, wall), (w / 2 + 0.4, y, wall))
            for x in (-w / 2, -w / 6, w / 6, w / 2):
                beam((x, y, wall), (x, y, eave))
        for x in (-1, 1):  # the barge boards
            beam((x * (w / 2 + 1.5), s * (l / 2 + 1.35), eave - 1.5 * (ridge - eave) / (w / 2)), (0, s * (l / 2 + 1.35), ridge + 0.1), 0.6)
    if upper:
        for s in (-1, 1):
            for y in np.linspace(-l / 2, l / 2, 4):
                m.add(tube([(s * (w / 2 + 0.42), y, wall), (s * (w / 2 + 0.42), y, eave)], 0.3, 4), TIMBER, sharp=30)
    steep = (ridge - eave) / (w / 2)
    half = w / 2 + 1.7
    m.add(slope(half, ridge - steep * half, ridge, l + 3, 0.5), SLATE, low=SLATE_LOW, sharp=25, patchy=0.2)
    snowy = half * 0.93
    m.add(slope(snowy, ridge + 0.45 - steep * snowy, ridge + 0.45, l + 2.7, 1.15, seed, 0.3), SNOW, low=SNOW_LOW, sharp=85, patchy=0.03)
    rng = np.random.default_rng(seed)
    for s in (-1, 1):
        for y in np.linspace(-l / 2, l / 2, 7):
            m.add(icicle((s * (half + 0.1), y + rng.uniform(-0.4, 0.4), ridge - steep * half + 0.1), 0.2, rng.uniform(0.6, 1.9), 4), "#bfe2f0", patchy=0, sharp=80)
    cx, cy = -w * 0.22, -l * 0.2
    for z in np.arange(eave, ridge + 2.6, 1.0):
        m.add(box((cx, cy, z + 0.5), (1.9 + rng.uniform(-0.1, 0.1), 1.9 + rng.uniform(-0.1, 0.1), 0.95), 0, (0, 0, rng.uniform(-4, 4))), WALL if z % 2 < 1 else "#8f8676", sharp=30)
    m.add(ball((cx + 0.7, cy, ridge + 2.9), (0.9, 1.1, 0.4), 1), SNOW, sharp=88)
    x = w * 0.17
    m.add(box((x, l / 2 + 0.25, 1.65), (2.5, 0.5, 3.7), 0), TIMBER_LOW, patchy=0)
    m.add(box((x, l / 2 + 0.45, 1.5), (1.8, 0.4, 3.0), 0), "#80583a", low=TIMBER_LOW, sharp=30)
    m.add(box((x, l / 2 + 0.9, 0.1), (3, 1.6, 0.5), 0.1), WALL_TOP, sharp=30)
    window(m, (-w * 0.25, l / 2 + 0.25, wall * 0.62), 0, 1.4, 1.4)
    window(m, (0, l / 2 + 0.45, eave + (ridge - eave) * 0.25), 0, 1.2, 1.5)
    if upper:
        for x in (-w / 3, w / 3):
            window(m, (x, l / 2 + 0.4, wall + upper * 0.52), 0, 1.4, 1.6)
    for s in (-1, 1):
        for y in (-l * 0.25, l * 0.22):
            window(m, (s * (w / 2 + (0.4 if upper else 0.2)), y, (wall + upper * 0.5) if upper else wall * 0.62), -s * 90, 1.4, 1.4)
    for x, y, r in ((-w / 2, l * 0.1, 2.0), (w / 2, -l * 0.2, 2.2), (0, -l / 2, 2.4)):  # drifts at the walls
        d = ball((x, y, -0.3), (r, l * 0.4 if x else w * 0.5, 1.5), 2)
        m.add(rough_(d, 2, 0.3, seed), SNOW, tris=50, low=SNOW_LOW, sharp=88, patchy=0.03)
    m.shaded = 0.35
    m.tris = 1500


def HouseSmall(m):
    house(m, 8.4, 9.5, 3.6, 10.4, 1)


def HouseLong(m):
    house(m, 9.4, 14, 3.9, 11.6, 2)


def HouseTall(m):
    house(m, 9.0, 10.5, 3.7, 14.0, 3, upper=3.4)


def Adit(m):
    """The mouth of the mine in a knee of the mountain, 9 wide and 10 high; amethysts sit in the rock round it"""
    knee = [rock((-13, -8, 8), (22, 24, 30), 1), rock((13, -9, 9), (22, 24, 32), 2), rock((0, -10, 20), (30, 24, 18), 3)]
    skin = fused(knee, 1.0, 2)
    skin.V[:, 1] = np.where((np.abs(skin.V[:, 0]) < 4.6) & (skin.V[:, 2] < 10.5), np.minimum(skin.V[:, 1], -10), skin.V[:, 1])
    skin, joint = stones(skin, 8, 0.1, 0.12, 3)
    m.add(skin, "#837e7a", tris=640, top="#aaa49c", low="#5c5855", joint=joint, moss=SNOW, mossy=0.55, sharp=26)
    m.add(box((0, -5, 5), (9, 1, 11), 0), "#14110f", patchy=0)
    for x in (-4.4, 4.4):
        m.add(box((x, 4.6, 5), (1.3, 1.5, 11), 0.12, (0, x * 0.6, 0)), TIMBER, low=TIMBER_LOW, sharp=30)
    m.add(box((0, 4.8, 10.6), (12.4, 1.7, 1.5), 0.15), TIMBER, low=TIMBER_LOW, sharp=30)
    m.add(rough_(ball((0, 4.8, 11.5), (6.3, 1.4, 0.9), 2), 2, 0.3, 2), SNOW, tris=60, sharp=88)
    m.add(tube([(3.1, 5.6, 10), (3.1, 5.6, 8.8)], 0.08, 4), TIMBER_LOW, patchy=0)
    m.glow(ball((3.1, 5.6, 8.2), (0.5, 0.5, 0.7), 1), WARM)
    for x in (-1.5, 1.5):  # rails
        m.add(box((x, 13, 0.25), (0.25, 24, 0.3), 0), "#565a60", patchy=0)
    for y in np.arange(2.5, 25, 2.4):
        m.add(box((0, y, 0.05), (4.6, 0.6, 0.3), 0), TIMBER_LOW, patchy=0)
    for i, (x, y, z, t) in enumerate(((-10, 4.5, 2, (-24, -14, 0)), (-14, 3, 11, (-30, -10, 0)), (12, 4, 1.5, (-22, 14, 0)), (13, 2, 13, (-28, 12, 0)))):
        crystals(m, (x, y, z), 3.6, i, t)
    m.tris = 1300


def crystals(m, at, size, seed=0, turn=(0, 0, 0), count=5):
    rng = np.random.default_rng(seed)
    for i in range(count):
        a, lean = i * 2.4, 20 * rng.uniform(0.6, 1.2)
        long = size * (1.7 if i == 0 else rng.uniform(0.7, 1.25))
        r = long * 0.15
        spar = lathe([(0, 0), (r * 0.8, 0), (r, long * 0.72), (0, long)], sides=6, turn=(0, lean if i else 6, 0)).moved(turn=(0, 0, math.degrees(a)))
        m.add(spar.moved((math.cos(a) * r * (i > 0), math.sin(a) * r * (i > 0), 0)).moved(at, turn), GEM, top=GEM_TOP, low=GEM_LOW, patchy=0.1, sharp=15)


def Cart(m):
    """A cart on rails, full of what the mountain gives; 5 long"""
    for s in (-1, 1):
        m.add(box((s * 1.5, 0, 2.2), (0.3, 5, 2.4), 0, (0, s * 10, 0)), "#7b5638", low=TIMBER_LOW, sharp=30)
        m.add(box((0, s * 2.4, 2.2), (3, 0.3, 2.4), 0), "#7b5638", low=TIMBER_LOW, sharp=30)
        for y in (-1.5, 1.5):
            m.add(drum((s * 1.5, y, 0.8), 0.75, 0.3, sides=10, turn=(0, 90, 0)), "#4b4e54", patchy=0)
    m.add(rock((0, 0, 3.1), (3, 4.6, 1.6), 3, cuts=20), "#7d7468", tris=60, sharp=25)
    crystals(m, (0.2, 0.6, 3.4), 1.6, 2)
    crystals(m, (-0.4, -1.2, 3.4), 1.2, 4)
    m.tris = 400


def Spoil(m):
    """A heap of broken rock with crystals in it, 13 wide"""
    rng = np.random.default_rng(4)
    for i in range(16):
        a, d = i * 2.4, 5.6 * math.sqrt(i / 16)
        s = rng.uniform(2.2, 4.0)
        m.add(rock((d * math.cos(a), d * math.sin(a), 2.6 - d * 0.42), (s, s * 0.9, s * 0.8), i, cuts=12, detail=2), "#81786b", tris=26, top=ROCK_TOP, low="#5f574d", moss=SNOW, mossy=0.8, sharp=25)
    crystals(m, (3.6, 3, 1.6), 2.4, 1)
    crystals(m, (-2.4, 4, 1.4), 1.8, 3)
    m.tris = 560


def Woodpile(m):
    for i in range(15):
        r, k = divmod(i, 5)
        m.add(tube([(k * 0.95 - 2 + 0.4 * (r % 2), -1.4, 0.45 + r * 0.8), (k * 0.95 - 2 + 0.4 * (r % 2), 1.4, 0.45 + r * 0.8)], 0.45, 6), "#a07a52", low=TIMBER_LOW, sharp=40)
    m.add(ball((0, 0, 2.6), (2.7, 1.7, 0.6), 2), SNOW, sharp=88)
    m.tris = 360


def Fence(m):
    """6 long along X"""
    for x in (-2.8, 0, 2.8):
        m.add(box((x, 0, 1.1), (0.35, 0.35, 2.8), 0, (3 * x, 0, 4)), TIMBER, low=TIMBER_LOW, sharp=30)
        m.add(ball((x, 0, 2.55), (0.35, 0.35, 0.25), 1), SNOW, sharp=88)
    for z in (0.9, 1.8):
        m.add(box((0, 0.2, z), (6.2, 0.16, 0.3), 0, (0, 1.5, 0)), "#7f5c40", sharp=30)
        m.add(box((0, 0.2, z + 0.22), (6, 0.26, 0.16), 0, (0, 1.5, 0)), SNOW, patchy=0, sharp=30)
    m.tris = 220


def Pole(m):
    """A way mark of the snow country, 8 tall"""
    m.add(tube([(0, 0, -1), (0.1, 0, 4), (0, 0.1, 8)], [0.32, 0.28, 0.24], 6), TIMBER, low=TIMBER_LOW, sharp=60)
    m.add(tube([(0, 0.02, 6.2), (0, 0.08, 7.0)], 0.31, 6), "#a5432f", patchy=0, sharp=60)
    m.add(ball((0, 0.1, 8.1), (0.45, 0.45, 0.35), 1), SNOW, sharp=88)
    m.add(rough_(ball((0, 0, -0.2), (1.4, 1.3, 0.8), 2), 1, 0.2, 1), SNOW, tris=40, sharp=88)
    m.tris = 130


def folk(m, coat, tool=None, load=False):
    """2.5 tall, in a long coat with a hood"""
    for s in (-1, 1):
        m.add(tube([(s * 0.2, 0.02 + 0.16 * s, 0), (s * 0.18, 0, 0.8)], 0.15, 5), TIMBER_LOW, patchy=0)
    m.add(lathe([(0, 0.45), (0.52, 0.45), (0.4, 1.2), (0.3, 1.75), (0, 1.85)], sides=8), coat, sharp=60)
    m.add(ball((0, 0.04, 2.08), (0.31, 0.33, 0.36), 2), coat, tris=60, sharp=88)
    m.add(ball((0, 0.2, 2.06), (0.2, 0.2, 0.24), 1), "#d9a786", patchy=0, sharp=88)
    m.add(tube([(-0.36, 0, 1.6), (-0.52, 0.25, 1.2), (-0.3, 0.55, 1.15)], 0.12, 5), coat)
    m.add(tube([(0.36, 0, 1.6), (0.55, 0.25, 1.25), (0.35, 0.6, 1.4)], 0.12, 5), coat)
    if tool:
        m.add(tube([(0.36, 0.62, 0.7), (0.36, 0.5, 2.5)], 0.05, 4), "#8f6a45", patchy=0)
        m.add(tube(curve([(0.36, -0.1, 2.25), (0.36, 0.5, 2.5), (0.36, 1.1, 2.25)], 5), [0.03, 0.08, 0.1, 0.08, 0.03], 4), "#5b6068", patchy=0)
    if load:
        m.add(lathe([(0, 0.9), (0.35, 0.9), (0.45, 1.9), (0, 1.9)], (0, -0.6, 0), 7), "#a5814f", sharp=40)
    m.tris = 340


def Miner(m):
    folk(m, "#5d6a74", tool=True)


def Porter(m):
    folk(m, "#8c4a37", load=True)


def Woman(m):
    folk(m, "#7a6a4c")


def Fir(m):
    """30 tall: drooping boughs in whorls, each dark below and loaded with snow above"""
    rng = np.random.default_rng(1)
    m.add(tube([(0, 0, -2), (0.2, 0, 8), (0, 0.1, 29)], [1.0, 0.8, 0.12], 6), TIMBER, low=TIMBER_LOW)
    V, T, C = [], [], []
    dark, mid, white, blue = linear(FIR_LOW), linear(FIR), linear(SNOW), linear("#c3d6ea")
    z, ring = 4.2, 0
    while z < 28.6:
        share = 1 - (z - 4.2) / 25.6
        r = 7.6 * share**0.85 + 0.5
        count = 5 + round(5 * share)
        for i in range(count):
            a = (i + 0.5 * (ring % 2) + rng.uniform(-0.2, 0.2)) * math.tau / count
            long, wide, drop = r * rng.uniform(0.82, 1.12), r * rng.uniform(0.24, 0.32) + 0.35, r * rng.uniform(0.34, 0.5)
            o, s, up = np.array((math.cos(a), math.sin(a), 0)), np.array((-math.sin(a), math.cos(a), 0)), np.array((0, 0, 1.0))
            root = np.array((0, 0, z + rng.uniform(-0.3, 0.3)))
            k = len(V)
            mid_ = root + o * long * 0.55 - up * drop * 0.3
            tip = root + o * long - up * drop
            V += [root + up * 0.5, mid_ + up * 0.5, tip, mid_ + s * wide - up * 0.7, mid_ - s * wide - up * 0.7, root - up * 0.9]
            T += [(k, k + 3, k + 1), (k + 1, k + 3, k + 2), (k, k + 1, k + 4), (k + 1, k + 2, k + 4), (k + 5, k + 2, k + 3), (k + 5, k + 4, k + 2), (k, k + 5, k + 3), (k, k + 4, k + 5)]
            load = rng.uniform(0.35, 1)
            C += [dark + (white - dark) * load * 0.55, mid + (white - mid) * load, mid + (blue - mid) * load * 0.45, mid, mid, dark * 0.7]
        z += 1.25 + 1.75 * share
        ring += 1
    T = np.array(T)
    m.add(Mesh(np.array(V), T, np.array(C), np.full(len(V), 35.0)))
    m.add(ball((0, 0, 28.9), (0.5, 0.5, 0.9), 1), SNOW, sharp=88)
    m.shaded = 0.2
    m.tris = 900


# ---- on the ledge


def Ibex(m, down=False):
    """4 to the shoulder with horns bent back; it looks to the front"""
    coat, belly, dark = "#85705a", "#b5a389", "#4a3b2f"
    head = np.array((0, 3.55, 2.9 if down else 5.35))
    body = [ball((0, 0, 3.25), (0.88, 1.95, 1.0), 3), ball((0, 1.25, 3.45), (0.82, 0.95, 1.12), 2), ball((0, -1.35, 3.35), (0.82, 0.95, 1.02), 2)]
    neck = tube([(0, 1.5, 3.8), (0, 2.5, head[2] * 0.5 + 2), head - (0, 0.2, 0.05)], [0.78, 0.55, 0.38], 8)
    skull = [ball(head, (0.36, 0.55, 0.4), 2), ball(head + (0, 0.62, -0.2), (0.24, 0.48, 0.25), 2)]
    m.add(fused(body + [neck] + skull, 0.16, 2), coat, tris=520, low=belly, top="#947d63", sharp=88)
    for s in (-1, 1):
        for y, back in ((1.35, 0.1), (-1.5, -0.3)):
            m.add(tube([(s * 0.45, y, 3.0), (s * 0.5, y + back, 1.6), (s * 0.48, y - back * 0.4, 0.15)], [0.4, 0.2, 0.15], 6), dark, top=coat, sharp=80)
            m.add(drum((s * 0.48, y - back * 0.4 + 0.05, 0), 0.2, 0.25, 0.16, 6), "#241d18", patchy=0)
        a = np.radians(np.linspace(165, 15, 11))
        arch = np.stack([s * (0.2 + 0.32 * np.linspace(0, 1, 11)), head[1] - 1.35 - 1.5 * np.cos(np.pi - a) * -1 * -1, head[2] + 0.15 + 1.9 * np.sin(a) - 0.4], -1)
        arch[:, 1] = head[1] + 0.12 - 2.5 * np.linspace(0, 1, 11) ** 0.9
        arch[:, 2] = head[2] + 0.3 + 1.9 * np.sin(np.linspace(0.05, 2.75, 11))
        m.add(tube(arch, np.linspace(0.27, 0.06, 11) * (1 + 0.16 * (np.arange(11) % 2)), 6), "#6a5a49", patchy=0.05, sharp=25)
        m.add(ball(head + (s * 0.42, -0.25, 0.12), (0.3, 0.12, 0.14), 1), coat, patchy=0)
        m.add(ball(head + (s * 0.31, 0.28, 0.1), 0.07, 1), "#15110e", patchy=0)
    m.add(lathe([(0, -0.9), (0.14, -0.3), (0.2, 0)], head + (0, 0.45, -0.35), 5), dark, patchy=0)
    m.add(ball((0, -2.25, 3.6), (0.2, 0.3, 0.35), 1), dark, patchy=0)
    m.shaded = 0.25
    m.tris = 1000


def IbexGrazing(m):
    Ibex(m, True)


def Ledge(m):
    """A shelf of rock, 40 wide, 30 tall, level on top at 30"""
    parts = [rock((0, 0, 12), (42, 28, 38), 1, cuts=26), rock((-15, 3, 5), (26, 26, 30), 2, cuts=24), rock((17, -4, 7), (24, 26, 34), 3, cuts=24)]
    skin = fused(parts, 1.1, 1)
    skin.V[:, 2] = np.where(skin.V[:, 2] > 27, 27 + (skin.V[:, 2] - 27) * 0.25, skin.V[:, 2])
    whole, joint = stones(skin, 9, 0.12, 0.14, 2)
    m.add(whole, "#93897a", tris=1300, top=ROCK_TOP, low="#645b50", joint=joint, moss=SNOW, mossy=0.86, sharp=28)
    m.tris = 1300


def Boulder(m):
    skin, joint = stones(fine(rock((0, 0, 4), (20, 16, 15), 5, cuts=22), 0.7), 8, 0.1, 0.1, 4)
    m.add(skin, "#93897a", tris=420, top=ROCK_TOP, low="#645b50", joint=joint, moss=SNOW, mossy=0.55, sharp=28)
    m.tris = 420


# ---- the picture

EYE, EYE_UP, LOOK, FOV = (446, 266), 39, (860, 172), 70
BODY = np.array((790.0, 60.0))  # where the sleeper's 0,0,0 lies
YAW = math.radians(16.7)  # his front turns from west towards the village
AWAY, RIGHT = np.array((math.cos(YAW), -math.sin(YAW))), np.array((math.sin(YAW), math.cos(YAW)))
BASE = 9.0
SUNWARD = Vector((-0.50, -0.80, 0.44))  # Blender's axes: from the south-west, low


def his(x, y):
    """The sleeper's x, y in the world's x, z"""
    return BODY - RIGHT * x - AWAY * y


def seen(angle, far):
    """The place `far` studs from the eye, `angle` degrees right of the middle of the picture"""
    a = math.atan2(LOOK[1] - EYE[1], LOOK[0] - EYE[0]) + math.radians(angle)
    return np.array((EYE[0] + far * math.cos(a), EYE[1] + far * math.sin(a)))


def fractal(shape, size, seed, octaves=5, ridged=False):
    rng = np.random.default_rng(seed)
    out, weight = np.zeros(shape), 1.0
    for _ in range(octaves):
        n = ndimage.gaussian_filter(rng.normal(size=shape), size, mode="wrap")
        n /= n.std()
        out += weight * ((1 - np.abs(n)) if ridged else n)
        size, weight = max(size / 2, 0.6), weight * 0.5
    return out / 1.9


def line_distance(X, Z, points):
    best = np.full(X.shape, 1e9)
    for (ax, az), (bx, bz) in zip(points, points[1:]):
        dx, dz = bx - ax, bz - az
        t = np.clip(((X - ax) * dx + (Z - az) * dz) / (dx * dx + dz * dz), 0, 1)
        best = np.minimum(best, np.hypot(X - ax - t * dx, Z - az - t * dz))
    return best


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


VILLAGE = his(-140, 135)
ROAD = [tuple(p[:2]) for p in curve([(*p, 0) for p in (seen(6, 70), seen(-3, 125), seen(-9, 160), seen(-14.2, 195), seen(-15, 232), seen(-13.4, 268), seen(-12.6, 297))], 40)]

LANE = [tuple(p[:2]) for p in curve([(*p, 0) for p in (seen(-15, 232), seen(-10, 262), seen(-4, 284), seen(3, 252), seen(9, 236), seen(14, 246))], 24)]


class Land:
    step = 3.0

    def __init__(self, scene):
        s = json.load(open(scene))
        side, old = s["side"], s["step"]
        H = ndimage.gaussian_filter(np.array(s["heights"], float).reshape(side, side), 0.8)
        self.x, self.z = 380.0, -760.0
        x, z = np.arange(self.x, 1980, self.step), np.arange(self.z, 1000, self.step)
        X, Z = np.meshgrid(x, z)
        H = ndimage.map_coordinates(H, [(Z - s["z"]) / old, (X - s["x"]) / old], order=3, mode="nearest")
        # a snowy plain below; higher up the wind and the frost have cut ribs into the mountain
        H = np.where(H < 12, 12 - (12 - H) * 0.12, H)
        round_, down = np.arctan2(Z - 70, X - 1300), np.hypot(Z - 70, X - 1300)
        flutes = fractal((900, 260), 9, 3, 5, True)  # around the summit, and down from it
        flutes = ndimage.map_coordinates(flutes, [((round_ + math.pi) / math.tau * 900) % 899, np.clip(down / 7 + 6 * np.sin(round_ * 5), 0, 259)], order=1)
        ribs = 0.72 * flutes + 0.4 * fractal(H.shape, 26, 3, 5, True)
        soft = fractal(H.shape, 22, 7, 4)
        high = smooth(70, 260, H)
        H = H + high * (ribs - 0.3) * (26 + 26 * smooth(40, 200, down)) + (1 - high) * soft * 1.6
        r, a = (X - BODY[0]) * RIGHT[0] + (Z - BODY[1]) * RIGHT[1], (X - BODY[0]) * AWAY[0] + (Z - BODY[1]) * AWAY[1]
        # his neck and back: the mountain rises out of the shoulders
        H = H + 62 * np.exp(-(((r - 10) / 95) ** 2) - ((a - 125) / 62) ** 2)
        level = smooth(40, -20, a) * smooth(-230, -160, r) * smooth(-330, -230, a)
        flat = BASE + soft * 0.7
        H = H + (np.minimum(H, flat + 2) - H) * level * (r < 320)
        # drifts against his arm
        arm = line_distance(r, a, [(-150, -8), (-108, -44), (-20, -72), (62, -80)])
        H = H + 13 * np.exp(-((arm / 17) ** 2)) * (0.75 + 0.35 * soft) * smooth(75, 45, r)
        self.road = np.minimum(line_distance(X, Z, ROAD), line_distance(X, Z, LANE) + 1.8)
        track = smooth(8.5, 4.5, self.road)
        H = H + (np.minimum(H, BASE + 1.5) - H) * smooth(26, 8, self.road) - track * 0.7
        self.H, self.X, self.Z, self.ribs, self.soft, self.r, self.a = H, X, Z, ribs, soft, r, a
        gz, gx = np.gradient(H, self.step)
        self.steep = np.hypot(gx, gz)
        grain = fractal(H.shape, 5, 11, 3)
        crest = H - ndimage.gaussian_filter(H, 7)  # snow lies in the gullies, the ribs between them are blown bare
        rocky = smooth(1.07, 1.22, self.steep * 0.62 + 0.10 * grain + np.clip(crest / 14, -0.7, 0.6)) * smooth(95, 170, H + 22 * soft + 14 * grain) * smooth(30, 70, H)
        strata = np.clip(0.5 + 0.35 * grain, 0, 1)
        C = np.tile(linear("#ebf0f7"), (*H.shape, 1)) * (1 + 0.012 * grain)[..., None]
        stone_ = linear("#6f6b68") + (linear("#99918a") - linear("#6f6b68")) * strata[..., None]
        C = C + (stone_ - C) * (rocky * 0.94)[..., None]
        ruts = 0.55 + 0.25 * np.clip(fractal(H.shape, 3, 5, 2), -1, 1)
        C = C + (linear("#7d7062") - C) * (track * (ruts + 0.22))[..., None]
        yard = np.exp(-(np.hypot(X - VILLAGE[0], Z - VILLAGE[1]) / 34) ** 2) * 0.3
        self.H = H + rocky * (fractal(H.shape, 7, 31, 3, True) - 0.3) * 6
        self.C = C + (linear("#a39a8e") - C) * yard[..., None]

    def at(self, x, z, of=None):
        k, i = (z - self.z) / self.step, (x - self.x) / self.step
        return float(ndimage.map_coordinates(self.H if of is None else of, [[k], [i]], order=1, mode="nearest")[0])


def wisp(points, widths, alphas, eye, mat):
    """A soft ribbon that faces the eye: smoke, or snow on the wind"""
    Q = np.asarray(points, float)
    way = np.gradient(Q, axis=0)
    side = np.cross(way, np.asarray(eye) - Q)
    side /= np.linalg.norm(side, axis=1)[:, None]
    over = np.linspace(-1, 1, 9)
    V = (Q[:, None] + side[:, None] * over[None, :, None] * np.asarray(widths)[:, None, None]).reshape(-1, 3)
    share = (np.asarray(alphas)[:, None] * (1 - over**2) ** 1.5).ravel()
    T = [t for j in range(len(Q) - 1) for i in range(8) for t in ((j * 9 + i, j * 9 + i + 1, j * 9 + i + 10), (j * 9 + i, j * 9 + i + 10, j * 9 + i + 9))]
    o = P.place(P.data("wisp", V, T, np.repeat(share[:, None], 3, 1), mat))
    o.visible_shadow = False


def airy(colour, size, strength=1.0):
    m = bpy.data.materials.new("airy")
    m.use_nodes = True
    n, new = m.node_tree, m.node_tree.nodes.new
    share, noise, much, clear, lit, mixed, at = new("ShaderNodeVertexColor"), new("ShaderNodeTexNoise"), new("ShaderNodeMath"), new("ShaderNodeBsdfTransparent"), new("ShaderNodeEmission"), new("ShaderNodeMixShader"), new("ShaderNodeNewGeometry")
    ramp = new("ShaderNodeMapRange")
    share.layer_name = "Col"
    noise.inputs["Scale"].default_value, noise.inputs["Detail"].default_value = 1 / size, 5
    ramp.inputs["From Min"].default_value, ramp.inputs["From Max"].default_value = 0.32, 0.68
    much.operation = "MULTIPLY"
    lit.inputs[0].default_value, lit.inputs[1].default_value = (*linear(colour), 1), strength
    n.links.new(at.outputs["Position"], noise.inputs["Vector"])
    n.links.new(noise.outputs[0], ramp.inputs["Value"])
    n.links.new(share.outputs[0], much.inputs[0])
    n.links.new(ramp.outputs[0], much.inputs[1])
    n.links.new(much.outputs[0], mixed.inputs[0])
    n.links.new(clear.outputs[0], mixed.inputs[1])
    n.links.new(lit.outputs[0], mixed.inputs[2])
    n.links.new(mixed.outputs[0], n.nodes["Material Output"].inputs[0])
    return m


class Stage:
    def __init__(self, land):
        self.land, self.known = land, {}
        self.solid, self.neon = P.vertex_material("solid"), P.vertex_material("neon", 1.6)

    def mesh(self, build):
        if build not in self.known:
            m = Model(build.__name__)
            build(m)
            pieces = m.finished()
            print(build.__name__, sum(len(p[1].T) for p in pieces), flush=True)
            self.known[build] = [P.data(name, *P.split(mesh), self.neon if glows else self.solid, P.split.N) for name, mesh, glows in pieces]
        return self.known[build]

    def put(self, build, at, facing=0.0, scale=1.0, up=0.0, height=None, lean=(0, 0)):
        """facing: a place it looks at, or degrees about the height"""
        x, z = at
        if not np.isscalar(facing):
            facing = math.degrees(math.atan2(-(facing[1] - z), facing[0] - x)) - 90
        y = self.land.at(x, z) + up if height is None else height
        size = scale if np.ndim(scale) else (scale,) * 3
        frame = Matrix.Translation((x, -z, y)) @ Matrix.Rotation(math.radians(facing), 4, "Z") @ Matrix.Rotation(math.radians(lean[0]), 4, "X") @ Matrix.Rotation(math.radians(lean[1]), 4, "Y") @ Matrix.Diagonal((*size, 1))
        for me in self.mesh(build):
            P.place(me, frame)
        return y


def main(out, size, samples):
    P.HAZE[0] = 3000
    bpy.ops.wm.read_factory_settings(use_empty=True)
    P.SUN.update(angle=tuple(math.degrees(v) for v in SUNWARD.to_track_quat("Z", "Y").to_euler()), colour=tuple(linear("#fff0d8")), power=2.85, sky=("#cfe5f5", "#4c98da"), air="#c4dcf0")
    P.light(size, samples)
    bpy.context.scene.world.node_tree.nodes["Background"].inputs[1].default_value = 0.62
    land = Land("/tmp/fc_concept.json")
    s = Stage(land)
    V = P.flip(np.stack([land.X, land.H, land.Z], -1).reshape(-1, 3))
    rows, cols = land.H.shape
    a = (np.arange(cols - 1) + np.arange(rows - 1)[:, None] * cols).ravel()
    T = np.r_[np.c_[a, a + cols, a + 1], np.c_[a + 1, a + cols, a + cols + 1]]
    P.place(P.data("ground", V, T, np.clip(land.C.reshape(-1, 3), 0, 1), s.solid))
    eye = np.array((EYE[0], -EYE[1], land.at(*EYE) + EYE_UP))

    # the sleeper
    front = his(0, 100)
    s.put(SleeperHead, his(6, -2), his(-45, 100), 1.0, height=BASE + 100, lean=(-7, 9))
    for build in (SleeperArm, SleeperHand, Glacier):
        s.put(build, his(0, 0), front, 1.0, height=BASE)

    # the village, round a lane that ends at the mine under his wrist
    lane = his(-128, 150)
    houses = [
        (HouseTall, (-112, 128), 1.0), (HouseLong, (-157, 122), 1.0), (HouseSmall, (-84, 150), 1.0),
        (HouseLong, (-104, 172), 1.0), (HouseTall, (-176, 150), 0.95), (HouseSmall, (-160, 176), 1.0), (HouseSmall, (-196, 118), 1.05),
    ]
    houses = [(b, (x - 14 if i in (1, 4, 5, 6) else x + 6, y), k) for i, (b, (x, y), k) in enumerate(houses)]
    smoke = airy("#b4c1d0", 7, 1.0)
    for i, (build, at, k) in enumerate(houses):
        spot = his(*at)
        look = lane * 0.5 + np.array(EYE) * 0.5
        y = s.put(build, spot, look, k, up=-0.2)
        if i in (0, 1, 3, 5):
            tall = 90 + 14 * (i % 3)
            t = np.linspace(0, 1, 14)
            chimney = np.array((spot[0], -spot[1], y + {HouseTall: 16, HouseLong: 14, HouseSmall: 12.6}[build] * k))
            wisp(chimney + np.stack([3 * t**2 * np.sin(5 * t + i), -5 * t**2, tall * t], -1), 1.1 + 4.6 * t, np.minimum(1, 1.6 * (1 - t) ** 0.9), eye, smoke)
    s.put(Adit, his(-52, 86), his(-90, 170), 1.0, up=-1)
    s.put(Cart, his(-62, 103), his(-90, 170), 1.0, up=0.2)
    s.put(Spoil, his(-34, 104), 30, 1.0, up=-0.6)
    s.put(Woodpile, his(-128, 140), 20)
    s.put(Woodpile, his(-90, 166), 100)
    for i in range(4):
        s.put(Fence, his(-190 + i * 6, 172 + i * 1.5), front + (0, 0), 1)
    for build, at, to in ((Miner, (-66, 108), (-40, 90)), (Miner, (-42, 110), (-34, 104)), (Porter, (-100, 146), (-70, 110)), (Woman, (-120, 146), (-100, 146)), (Porter, (-128, 172), (-128, 140)), (Miner, (-126, 175), (-128, 140)), (Woman, (-150, 160), (-120, 146))):
        s.put(build, his(*at), his(*to), 1.05)

    for build, k, way in ((Porter, 19, 30), (Miner, 20, 30), (Porter, 27, 36), (Woman, 31, 20)):  # on the way to the mine
        at = np.array(ROAD[k]) + (1.5 * (-1) ** k, 0)
        s.put(build, at, ROAD[way], 1.1)

    # the golem looks up at him
    spot = seen(6.4, 163)
    to = his(0, 0) - spot
    P.golem(spot[0], land.at(*spot) - 0.8, spot[1], 5, math.degrees(math.atan2(-to[0], -to[1])), s.solid)

    # ibex on their ledge
    spot = seen(28, 100)
    top = eye[2] - 44
    s.put(Ledge, spot, 200, 1.0, height=top)
    for build, (dx, dz), way in ((Ibex, (-7, -13), seen(-30, 130)), (IbexGrazing, (-6, 3), seen(0, 100)), (Ibex, (3, 13), seen(5, 260))):
        s.put(build, spot + (dx, dz), way, 1.15, height=top + 27.4)

    # firs stand in woods on the lower slopes
    rng = np.random.default_rng(12)
    wood = fractal(land.H.shape, 14, 21, 3)
    placed = 0
    for _ in range(9000):
        x, z = rng.uniform(560, 1250), rng.uniform(-420, 640)
        k, i = int((z - land.z) / land.step), int((x - land.x) / land.step)
        r, a_ = land.r[k, i], land.a[k, i]
        h = land.H[k, i]
        inside = -165 < r < 235 and -235 < a_ < 85
        turned = math.degrees(math.atan2(z - EYE[1], x - EYE[0]) - math.atan2(LOOK[1] - EYE[1], LOOK[0] - EYE[0]))
        if inside or (-22 < turned < 0 and x < 700) or land.road[k, i] < 24 or land.steep[k, i] > 0.85 or h > 215 or wood[k, i] < 0.25 + h / 400:
            continue
        s.put(Fir, (x, z), rng.uniform(0, 360), rng.uniform(0.7, 1.15), up=-0.6)
        placed += 1
        if placed > 420:
            break
    print("firs", placed)
    for angle, far, k in ((-37, 78, 0.95), (-34, 118, 0.8), (-29.5, 134, 0.62), (35, 100, 1.2), (31.5, 122, 1.0), (37, 135, 1.15)):
        s.put(Fir, seen(angle, far), angle * 40, k, up=-0.6)
    for angle, far in ((44, 62), (52, 84), (62, 70), (70, 96), (58, 118), (49, 120), (80, 74), (92, 60), (88, 92)):  # out of sight: their shadows lie over the snow
        s.put(Fir, seen(angle, far), angle * 40, 1.2, up=-0.6)
    for k in range(8, 38, 3):  # poles that show the way under deep snow
        (ax, az), (bx, bz) = ROAD[k], ROAD[k + 1]
        n = np.array((-(bz - az), bx - ax)) / math.hypot(bx - ax, bz - az)
        s.put(Pole, np.array((ax, az)) + n * (7 if k % 2 else -7), k * 50, 1.0, up=-0.5)
    for angle, far, k in ((-24, 100, 0.55), (-19, 170, 0.7), (18, 96, 0.4)):
        s.put(Boulder, seen(angle, far), angle * 30, k, up=-1)

    # snow blows off the ridge: from the skyline as the eye sees it
    drift = airy("#f4f8fd", 34, 1.0)
    for angle in np.arange(-22, 30, 2.6):
        line = np.array([seen(angle, d) for d in np.arange(420, 1150, 6)])
        up = np.array([land.at(*q) for q in line])
        k = int(np.argmax((up - eye[2]) / np.arange(420, 1150, 6)))
        if up[k] < 250:
            continue
        t = np.linspace(0, 1, 12)
        start = np.array((line[k][0], -line[k][1], up[k] - 6))
        long = 90 + 60 * abs(math.sin(angle * 3))
        wisp(start + np.stack([20 * t, long * t, 34 * t**0.7 + 5 * np.sin(4 * t + angle)], -1), 9 + 22 * t, 0.62 * (1 - t) ** 1.2 * np.minimum(1, t * 8 + 0.3), eye, drift)

    P.camera(eye, (LOOK[0], -LOOK[1], eye[2] + LOOK_UP), FOV)
    P.shoot(out)


LOOK_UP = 47

if __name__ == "__main__":
    args = sys.argv[1:]
    out, size, samples = args.pop(0), (1600, 900), 24
    if "--sheet" in args:
        names = args[args.index("--sheet") + 1 :] or "SleeperHead SleeperArm SleeperHand Glacier HouseTall HouseLong Adit Fir Ibex Miner Cart Ledge".split()
        made = []
        bpy.ops.wm.read_factory_settings(use_empty=True)
        for name in names:
            m = Model(name)
            globals()[name](m)
            made.append((name, m.finished(), None))
        P.sheet(made, out)
        sys.exit()
    while args:
        a = args.pop(0)
        if a == "--size":
            size = tuple(int(v) for v in args.pop(0).split("x"))
        elif a == "--samples":
            samples = int(args.pop(0))
    main(out, size, samples)
