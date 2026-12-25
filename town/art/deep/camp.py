"""The camp at the top of the Deep (level 0): what stands around the fire, and the little folk who live there.
Everything is hand-made and a little crooked: sagging canvas, worn wood, fitted stones.

    python3 art/deep/camp.py [folder for pictures]      (from the town folder; writes src/shared/Meshes/Camp*.luau)

Everything stands on the ground at y = 0 and looks towards -Z. What the game tints is painted pale: the canvas of a
tent, a sack, the coat, the head and the hats of the folk. The rest has its own colours.
"""
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import fast_simplification
import numpy as np
import sculpt
from sculpt import Mesh, Sculpt, export, look, merge, mix, rgb, sm, stone, where

os.environ["SCULPT_SOURCE"] = "art/deep/camp.py"

WOOD, DARK_WOOD, PALE_WOOD = rgb(150, 104, 64), rgb(92, 66, 48), rgb(214, 176, 124)
IRON, STEEL, SOOT = rgb(84, 86, 96), rgb(128, 136, 154), rgb(38, 30, 28)
GOLD, EMBER, ROPE = rgb(250, 194, 76), rgb(255, 132, 52), rgb(214, 198, 160)
GREY = rgb(150, 140, 130)


class Gentle:
    """The kit's way of making a mesh light is in a hurry, and a thin thing (a handle, a horn) vanishes whole. Here it
    takes a little at a time, the cheapest first, and stops rather than lose an end of the sculpture."""

    @staticmethod
    def simplify(V, T, target_count, agg=7):
        V, T = np.asarray(V, np.float32), np.asarray(T, np.int32)
        lo, hi = V.min(0), V.max(0)
        slack = np.maximum(0.25, (hi - lo) * 0.03)
        for careful in (1, 2, 3, 4, 5, 6, 7, 8):
            while len(T) > target_count:
                V2, T2 = fast_simplification.simplify(V, T, target_count=max(target_count, int(len(T) * 0.85)), agg=careful)
                V2, T2 = np.asarray(V2, np.float32), np.asarray(T2, np.int32)
                used = V2[np.unique(T2)]
                if len(T2) < 4 or np.any(np.abs(used.min(0) - lo) > slack) or np.any(np.abs(used.max(0) - hi) > slack):
                    return V, T
                stalled = len(T2) > len(T) * 0.97
                V, T = V2, T2
                if stalled:
                    break
            if len(T) <= target_count * 1.05:
                break
        return V, T


sculpt.fast_simplification = Gentle


def made(s, tris, paint=None, ao=0.55):
    """s.mesh, but it says so when a part of the sculpture got lost or it came out heavy"""
    m = s.mesh(tris=tris, paint=paint, ao=ao)
    solid = np.argwhere(s.d < 0)
    lo, hi = s.lo + solid.min(0) * s.vox, s.lo + solid.max(0) * s.vox
    gone = max(float(np.abs(m.V.min(0) - lo).max()), float(np.abs(m.V.max(0) - hi).max()))
    if gone > s.vox * 2 + 0.25:
        print(f"  A PART IS LOST: {np.round(m.V.min(0), 1)} {np.round(m.V.max(0), 1)} of {np.round(lo, 1)} {np.round(hi, 1)}")
    if len(m.T) > tris * 1.15:
        print(f"  heavy: {len(m.T)} of {tris}")
    return m


def flat(color):
    color = np.asarray(color, np.float32)
    return lambda c: np.broadcast_to(color, (len(c.P), 3)) * (1 + 0.07 * c.w)[:, None]


def wood(base, grain=0.13, axis=1):
    """Streaks along `axis`, and lighter where it looks up: worn"""
    base = np.asarray(base, np.float32)
    a, b = [i for i in range(3) if i != axis]

    def paint(c):
        g = np.sin(c.P[:, a] * 2.6 + c.P[:, b] * 1.9 + c.w * 5 + c.P[:, axis] * 0.2)
        return np.broadcast_to(base, (len(c.P), 3)) * (1 + grain * g + 0.08 * c.w + 0.1 * np.clip(c.up, 0, 1))[:, None]

    return paint


def metal(base):
    """Brighter where it looks up, where hands and hammers wear it"""
    base = np.asarray(base, np.float32)
    return lambda c: np.broadcast_to(base, (len(c.P), 3)) * (0.82 + 0.34 * sm(0.3, 0.95, c.up) + 0.06 * c.w)[:, None]


def stretched(m, by):
    by = np.array(by, np.float32)
    N = m.N / by
    return Mesh(m.V * by, m.T, N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6), m.C)


def near(P, a, b):
    """How far each place is from the line from a to b"""
    a, b = np.array(a, np.float32), np.array(b, np.float32)
    d = b - a
    t = np.clip((P - a) @ d / max(float(d @ d), 1e-9), 0, 1)
    return np.linalg.norm(P - a - t[:, None] * d, axis=1)


# The forge ----------------------------------------------------------------------------------------------------------


def anvil():
    """On a stump with roots, the horn to the left (-X). The face is 12.9 high."""
    s = Sculpt((-9.5, 0, -9.5), (9.5, 6.4, 9.5), vox=0.4, seed=11)
    r = s.rnd
    s.cap((0, -10, 0), (0.3, 16, 0), 6.5, 6.0, k=0.5)
    for index in range(6):
        angle = index / 6 * math.tau + r.uniform(-0.3, 0.3)
        x, z = math.cos(angle), math.sin(angle)
        s.cap((x * 5, 3.2, z * 5), (x * 8.4, -0.2, z * 8.4), 1.7, 1.1, k=1.6)
    s.box((0, 10.1, 0), (12, 4, 12), r=0.2, k=0.5, cut=True)
    s.ell((5.6, 6.2, -3.4), (1.6, 1.2, 1.6), k=0.4, cut=True)  # a notch from an axe
    s.cut_below(0)
    s.lumps(0.28, 1.7)

    def bark(c):
        y, far = c.P[:, 1], np.hypot(c.P[:, 0], c.P[:, 2])
        C = wood(DARK_WOOD, 0.2)(c)
        # The cut face, with its rings
        top = sm(0.6, 0.9, c.up) * sm(5.2, 5.8, y)
        C = mix(C, PALE_WOOD * 0.92, top * (0.8 + 0.2 * np.sin(far * 3.2)))
        # An iron hoop keeps it from splitting
        return mix(C, IRON * 0.85, sm(4.2, 4.5, y) * (1 - sm(5.2, 5.5, y)) * (1 - top))

    stump = made(s, tris=340, paint=bark)

    s = Sculpt((-7, 5.6, -4.6), (8, 13.4, 4.6), vox=0.42, seed=12)
    s.box((0, 6.75, 0), (4.7, 0.85, 3.7), r=0.4)
    s.box((0, 8.7, 0), (2.5, 1.7, 2.3), r=0.7, k=1.6)
    s.box((0.6, 11.2, 0), (6.2, 1.7, 3.7), r=0.35, k=1.5)
    s.box((0, 15, 0), (20, 2.1, 10), r=0.05, k=0.12, cut=True)
    s.box((5.2, 12.9, 0), (0.55, 0.7, 0.55), r=0.1, k=0.1, cut=True)

    def steel(c):
        C = metal(STEEL)(c)
        C = C * (0.72 + 0.28 * sm(6, 11, c.P[:, 1]))[:, None]
        # Where the hot iron lies
        hot = np.exp(-(((c.P[:, 0] - 2.6) / 3.4) ** 2 + (c.P[:, 2] / 2.8) ** 2)) * sm(12.3, 12.8, c.P[:, 1])
        return mix(C, rgb(255, 170, 96), hot * 0.5)

    block = made(s, tris=420, paint=steel, ao=0.45)
    s = Sculpt((-14, 9, -2.6), (-3, 13.4, 2.6), vox=0.35, seed=12)
    s.cap((-4, 11.2, 0), (-12.4, 12.1, 0), 2.0, 0.8, k=0.9)
    s.box((0, 15, 0), (20, 2.1, 10), r=0.05, k=0.12, cut=True)
    return merge(stump, block, made(s, tris=110, paint=steel, ao=0.3))


def hammer():
    """Stands on its handle, 15 long; the head is 3.6 x 4.2 x 5.9"""
    s = Sculpt((-1.2, 0, -1.2), (1.2, 13, 1.2), vox=0.3, seed=13)
    s.path([(0, 0.8, 0), (0.18, 7, 0), (0, 12.6, 0)], [0.8, 0.62, 0.72], k=0.5)
    s.ball((0, 0.85, 0), 1.0, k=0.4)

    def grip(c):
        y = c.P[:, 1]
        return mix(wood(WOOD)(c), DARK_WOOD * 0.8, sm(1.8, 2.1, y) * (1 - sm(5.2, 5.5, y)))  # a grip of leather

    handle = made(s, tris=110, paint=grip, ao=0.3)
    s = Sculpt((-2.2, 10.6, -3.2), (2.2, 15.4, 3.2), vox=0.35, seed=13)
    s.box((0, 13, 0), (1.55, 1.85, 2.5), r=0.6, k=0.4)
    for z in (-2.45, 2.45):
        s.box((0, 13, z), (1.8, 2.1, 0.5), r=0.4, k=0.5)
    return merge(handle, made(s, tris=170, paint=metal(IRON * 1.15), ao=0.45))


def hearth():
    """The smith's fire: a round oven of fitted stones, 26 wide, with a crooked chimney. Its mouth is at z = 14.5."""
    s = Sculpt((-15, 0, 12.2), (15, 30, 25), vox=0.5, seed=7)
    s.ell((0, 3, 19.8), (13, 15.5, 5.3))
    s.box((0, 3, 19.8), (12.6, 3.4, 5), r=1.6, k=2)
    s.path([(3.5, 14, 20.4), (4.6, 22, 20.6), (4, 27.6, 20.6)], [5, 3.9, 3.5], k=3)
    s.ell((4, 27.8, 20.6), (4.6, 1.3, 4.1), k=0.8)
    s.box((0, 0.9, 14.4), (9.4, 0.9, 1.7), r=0.5, k=0.6)
    s.rocks(size=5.2, amp=0.5, joint=0.5, flat=(1.4, 1, 1))
    s.ell((0, 1.5, 14.9), (8.8, 12.6, 1.6), k=0.8)  # the arch of the mouth stands out
    s.ell((0, 1.5, 14.6), (6.8, 10.4, 5.4), k=0.5, cut=True)
    s.ell((4, 29.6, 20.6), (2.8, 2, 2.4), k=0.4, cut=True)
    s.cut_below(0)
    s.cut_behind(24.6)

    def paint(c):
        x, y, z = c.P.T
        C = stone(rgb(158, 134, 122), dark=0.5, vary=0.16)(c)
        inside = ((x / 7) ** 2 + ((y - 1.5) / 10.6) ** 2 + ((z - 14.6) / 5.6) ** 2) < 1
        # Soot above the mouth and in the chimney's top, the glow of the fire on the stones around it
        C = C * (1 - 0.4 * np.exp(-((x / 5) ** 2)) * sm(11.5, 13, y) * (1 - sm(16, 22, y)) * sm(0.2, 0.7, -c.N[:, 2]))[:, None]
        C = C * (1 - 0.55 * sm(27.6, 28.6, y) * sm(0.4, 0.8, c.up))[:, None]
        ring = np.hypot(x / 7.9, (y - 1.5) / 11.7)
        C = mix(C, rgb(200, 176, 156), sm(1.14, 1.04, ring) * sm(16.4, 15.6, z) * 0.8)
        C = mix(C, rgb(255, 150, 80), sm(1.2, 0.85, ring) * sm(17.5, 15, z) * 0.45)
        return np.where(inside[:, None], mix(SOOT, rgb(200, 84, 40), sm(7, 0, y) * 0.5), C)

    return made(s, tris=1300, paint=paint)


# Chest, stair, board ----------------------------------------------------------------------------------------------


def chest():
    """Open and full: 20 wide, 12 deep, the body 9.6 high, the lid thrown back"""
    s = Sculpt((-10.6, 0, -6.6), (10.6, 10, 6.6), vox=0.35, seed=3)
    s.box((0, 4.8, 0), (10, 4.8, 6), r=1.0)
    s.box((0, 9.4, 0), (8.9, 2.6, 5), r=0.6, k=0.3, cut=True)
    s.lumps(0.16, 2.4)
    s.cut_below(0)

    def planks(c):
        C = wood(WOOD, 0.16, axis=0)(c)
        board = 0.5 + 0.5 * np.sin(c.P[:, 1] * 2.1 + 0.6)
        C = C * (0.86 + 0.14 * sm(0.05, 0.4, board))[:, None]
        return mix(C, DARK_WOOD * 0.6, sm(7.2, 7.8, c.P[:, 1]) * (np.abs(c.P[:, 0]) < 8.9) * (np.abs(c.P[:, 2]) < 5))

    body = made(s, tris=320, paint=planks)

    s = Sculpt((-10.8, 0, -7.2), (10.8, 10.2, 6.8), vox=0.5, seed=3)
    for x in (-7, 7):
        s.box((x, 4.9, 0), (1.4, 5.15, 6.5), r=0.45)
        s.box((x, 9.6, 0), (3, 2.8, 5.2), r=0.3, k=0.2, cut=True)
        for z in (-6.3, 6.3):
            s.ball((x, 8.6, z), 0.62, k=0.25)
            s.ball((x, 1.4, z), 0.62, k=0.25)
    s.box((0, 7.3, -6.15), (2, 2.2, 0.6), r=0.6)
    s.ell((0, 6.9, -6.7), (0.7, 1, 0.5), k=0.2, cut=True)
    s.cut_below(0)
    fittings = made(s, tris=280, paint=metal(GOLD), ao=0.4)

    s = Sculpt((-9.4, 6.4, -5.4), (9.4, 13, 5.4), vox=0.3, seed=4)
    r = s.rnd
    s.ell((0, 8.4, 0), (8.6, 2.6, 4.7))
    s.ell((-3, 9.4, 0.6), (3.4, 2.2, 2.8), k=1.4)
    s.ell((3.6, 9.2, -0.4), (3, 1.9, 2.6), k=1.4)
    for _ in range(26):
        x, z = r.uniform(-7.6, 7.6), r.uniform(-3.8, 3.8)
        y = 8.4 + 2.5 * math.sqrt(max(0.0, 1 - (x / 8.6) ** 2 - (z / 4.7) ** 2)) + r.uniform(0, 0.7)
        s.ell((x, y, z), (0.95, 0.26, 0.95), k=0.12, rot=(r.uniform(-35, 35), 0, r.uniform(-35, 35)))
    # A cup that sticks out of it
    s.cap((-5.2, 10, 1.4), (-5.8, 12, 1.8), 0.9, 1.25, k=0.3)
    s.ball((-5.95, 12.5, 1.9), 0.95, k=0.2, cut=True)
    s.box((0, 5, 0), (12, 1.9, 8), r=0.1, k=0.1, cut=True)

    def coins(c):
        C = np.broadcast_to(GOLD, (len(c.P), 3)) * (0.74 + 0.4 * sm(0.2, 0.95, c.up) + 0.1 * c.w)[:, None]
        return mix(C, rgb(196, 112, 36), (1 - sm(0.3, 0.8, c.ao)) * 0.7)

    heap = made(s, tris=420, paint=coins, ao=0.35)

    def half(radius, hollow, tris, paint, slabs):
        s = Sculpt((-10.8, 0, -6.8), (10.8, 7, 6.8), vox=0.35, seed=5)
        s.cap((-24, 0, 0), (24, 0, 0), radius, k=0.2)
        for side in (-1, 1):
            s.box((side * (10.25 + 6), 0, 0), (6, 10, 10), r=0.1, k=0.5, cut=True)
        if slabs:
            s.box((0, 0, 0), (5.6, 10, 10), r=0.1, k=0.3, cut=True)
            for side in (-1, 1):
                s.box((side * (8.4 + 3), 0, 0), (3, 10, 10), r=0.1, k=0.3, cut=True)
        s.cap((-4.6, -0.3, 0), (4.6, -0.3, 0), hollow, k=0.3, cut=True)
        s.cut_below(0)
        return stretched(made(s, tris=tris, paint=paint, ao=0.4), (1, 0.7, 1))

    def lining(c):
        inner = sm(0.1, 0.5, -(c.N[:, 1] * c.P[:, 1] + c.N[:, 2] * c.P[:, 2]) / np.maximum(np.hypot(c.P[:, 1], c.P[:, 2]), 0.1))
        return mix(wood(WOOD * 1.1, 0.16, axis=0)(c), rgb(150, 56, 50), inner)

    lid = merge(half(6.0, 5.2, 300, lining, False), half(6.5, 5.0, 200, metal(GOLD), True))
    lid = lid.moved((0, 0, -6)).moved(rot=(100, 0, 0)).moved((0, 9.7, 6.4))
    return merge(body, fittings, heap, lid)


def stair():
    """The way home: an arch of big stones, worn steps, and daylight on them. The opening is 27 wide and 40 high."""
    s = Sculpt((-23.5, 0, -9), (23.5, 47.5, 28), vox=0.7, seed=5)
    for side in (-1, 1):
        s.box((side * 17.8, 21, 10), (4.6, 23, 16), r=2.5)
        s.ell((side * 18.5, 3, -5), (5.6, 6, 4.4), k=2.5)
    s.box((0, 39.2, 10), (21.5, 7, 15.4), r=2.5, k=2)
    s.box((0, 13, 10), (13.5, 14, 40), r=0.5, k=0.5, cut=True)
    s.cap((0, 27, -30), (0, 27, 50), 13.5, k=0.5, cut=True)
    s.rocks(size=8.5, amp=0.7, joint=0.75, flat=(1.25, 1, 1))
    # The stone in the middle of the arch, and a shelf under each lamp
    s.box((0, 43, -6), (2.8, 4, 2.2), r=0.8, k=0.6, rot=(0, 0, 0))
    for side in (-1, 1):
        s.ell((side * 15, 21.2, -6.4), (2.5, 1, 2.2), k=0.6)
    for index in range(1, 7):
        s.box((0, index * 1.2, index * 4 - 2), (14.2, index * 1.2, 2.5), r=0.4, k=0.3)
    s.lumps(0.22, 3.5)
    s.cut_below(0)
    s.cut_behind(27)

    def paint(c):
        x, y, z = c.P.T
        C = stone(rgb(180, 160, 134), dark=0.5, vary=0.15)(c)
        inner = (np.abs(x) < 14.3) & (y < 41)
        step = inner & (y < 15.2) & (c.up > 0.5)
        # Grass creeps down the steps from the meadow, and the day lies on everything inside
        C = mix(C, rgb(122, 164, 84), step * sm(6, 24, z) * sm(-0.2, 0.5, c.w) * 0.7)
        C = mix(C, rgb(236, 246, 255), inner * sm(-4, 26, z) * 0.42)
        return C * (0.78 + 0.22 * sm(0, 12, y) + 0.06 * inner)[:, None]

    return made(s, tris=2000, paint=paint)


def board():
    """A hide stretched in a crooked frame, 29 wide and 29 high; the levels are drawn on it by the game"""
    s = Sculpt((-17, 0, -3), (17, 31, 2.4), vox=0.35, seed=9)
    s.path([(-13.6, 0, 0), (-13.9, 14, 0.1), (-13.3, 29.6, 0)], [1.5, 1.25, 1.1], k=0.5)
    s.path([(13.6, 0, 0), (13.2, 15, 0), (13.9, 28.8, 0)], [1.45, 1.2, 1.1], k=0.5)
    s.path([(-15.8, 28, 0), (0, 27.3, 0), (15.6, 28.2, 0)], [1.0, 1.2, 1.05], k=0.5)
    s.path([(-14.6, 2.9, 0), (0, 2.5, 0), (14.8, 3.1, 0)], 1.0, k=0.5)
    for x, y in ((-13.4, 28), (13.8, 28.1), (-13.7, 2.9), (13.5, 3)):
        s.ball((x, y, 0), 1.75, k=0.5)
    for x in (-13.6, 13.6):
        s.ell((x - 0.6, 0.5, -0.7), (2.4, 1.6, 2.1), k=0.3)
        s.ell((x + 1.5, 0.3, 0.6), (1.7, 1.2, 1.6), k=0.3)
    s.cut_below(0)
    s.lumps(0.16, 2)

    def frame(c):
        x, y = c.P[:, 0], c.P[:, 1]
        C = wood(WOOD * 0.95, 0.16)(c)
        knot = np.minimum.reduce([np.hypot(x - a, y - b) for a, b in ((-13.4, 28), (13.8, 28.1), (-13.7, 2.9), (13.5, 3))])
        C = mix(C, ROPE * (0.82 + 0.18 * np.sin((x + y) * 5))[:, None], sm(1.95, 1.6, knot))
        return mix(C, GREY, sm(1.7, 1.3, y) * sm(0.9, 1.3, np.hypot(np.abs(x) - 13.6, c.P[:, 2])))

    s2 = Sculpt((-14.2, 2, -1.4), (14.2, 28.4, 1.6), vox=0.3, seed=10)
    s2.box((0, 15.2, 0.2), (12.5, 11.7, 0.55), r=0.3)
    for y in (2.3, 28.1):
        s2.ell((0, y, 0.2), (9.6, 2.3, 3), k=0.3, cut=True)
    for x in (-13.6, 13.6):
        s2.ell((x, 15.2, 0.2), (2.3, 8.6, 3), k=0.3, cut=True)
    for x in (-1, 1):
        for y in (-1, 1):
            s2.cap((x * 11.9, 15.2 + y * 11.1, 0.2), (x * 13.3, 15.2 + y * 12.5, 0.1), 0.42, 0.36, k=0.3)
    s2.lumps(0.1, 4)

    def hide(c):
        x, y = c.P[:, 0], c.P[:, 1] - 15.2
        edge = np.maximum(sm(8.5, 12.5, np.abs(x)), sm(8, 11.7, np.abs(y)))
        C = np.broadcast_to(rgb(228, 206, 164), (len(c.P), 3)) * (1 + 0.07 * c.w - 0.22 * edge)[:, None]
        return mix(C, ROPE * 0.8, sm(11.6, 12, np.abs(x)) * sm(10.8, 11.2, np.abs(y)))

    return merge(made(s, tris=430, paint=frame), made(s2, tris=170, paint=hide, ao=0.3))


# Fire, tent, lantern, sack ----------------------------------------------------------------------------------------


def fire_pit():
    """A ring of stones 6 from the middle, logs leaning together over the ashes. The game puts the flames in it."""
    s = Sculpt((-8.6, 0, -8.6), (8.6, 3.4, 8.6), vox=0.3, seed=4)
    r = s.rnd
    for index in range(9):
        angle = index / 9 * math.tau + r.uniform(-0.12, 0.12)
        far = 6 + r.uniform(-0.35, 0.35)
        size = (r.uniform(1.75, 2.3), r.uniform(1.15, 1.7), r.uniform(1.4, 1.8))
        rot = (r.uniform(-12, 12), 90 - math.degrees(angle), r.uniform(-12, 12))
        s.ell((math.cos(angle) * far, size[1] * 0.62, math.sin(angle) * far), size, k=0.25, rot=rot)
    s.cut_below(0)
    s.lumps(0.14, 1.6)

    def stones(c):
        far = np.maximum(np.hypot(c.P[:, 0], c.P[:, 2]), 0.1)
        inward = -(c.N[:, 0] * c.P[:, 0] + c.N[:, 2] * c.P[:, 2]) / far
        C = np.broadcast_to(GREY, (len(c.P), 3)) * (1 + 0.16 * np.sin(np.arctan2(c.P[:, 2], c.P[:, 0]) * 9 * 0.71 + 1) + 0.08 * c.w)[:, None]
        C = mix(C, SOOT, sm(0.1, 0.7, inward) * 0.55)
        return mix(C, rgb(255, 150, 80), sm(0.3, 0.9, inward) * sm(0.2, 1.4, c.P[:, 1]) * 0.3)

    ring = made(s, tris=460, paint=stones, ao=0.5)

    s = Sculpt((-5.4, 0, -5.4), (5.4, 4.6, 5.4), vox=0.28, seed=5)
    s.ell((0, 0.15, 0), (4.7, 0.75, 4.7))
    ends = []
    for index in range(4):
        angle = index / 4 * math.tau + 0.5 + s.rnd.uniform(-0.25, 0.25)
        x, z = math.cos(angle), math.sin(angle)
        a, b = (x * 4.3, 0.75, z * 4.3), (-x * 0.9, 3.7, -z * 0.9)
        s.cap(a, b, 0.92, 0.72, k=0.2)
        ends.append((a, b))
    s.cut_below(0)
    s.lumps(0.12, 1.2)

    def logs(c):
        far = np.hypot(c.P[:, 0], c.P[:, 2])
        log = np.minimum.reduce([near(c.P, a, b) for a, b in ends]) < 1.15
        C = mix(wood(DARK_WOOD, 0.2)(c), SOOT * 0.7, sm(3.4, 1.2, far) * 0.9)
        # The sawn ends outside, and embers where they meet the ashes
        C = mix(C, PALE_WOOD * 0.85, sm(3.9, 4.5, far) * sm(0.2, 0.7, (c.N[:, 0] * c.P[:, 0] + c.N[:, 2] * c.P[:, 2]) / np.maximum(far, 0.1)))
        ash = mix(rgb(70, 62, 58), EMBER, sm(3.2, 0.6, far) * (0.55 + 0.45 * c.w))
        C = np.where(log[:, None], C, ash)
        return mix(C, EMBER, log * sm(1.7, 0.5, c.P[:, 1]) * sm(3.6, 2, far) * 0.6)

    return merge(ring, made(s, tris=340, paint=logs, ao=0.4))


TENT_POLES = [((side * 5.5, 0, z), (-side * 1.05, 7.5, z)) for z in (-4.75, 4.75) for side in (-1, 1)]


def tent():
    """For somebody small: sagging canvas over crossed poles, 10.6 wide, 9.4 deep, the ridge about 6 high. Pale."""
    s = Sculpt((-6.2, 0, -5.5), (6.2, 8, 5.5), vox=0.3, seed=6)
    _, (X, Y, Z) = s._part(s.lo, s.lo + s.n * s.vox, 0)
    ridge = 5.45 + 0.75 * (Z / 4.6) ** 2
    t = Y / ridge
    # The cloth hangs in between the ridge and the pegs, and bulges between the seams
    half = 5.3 * np.clip(1 - t, 0, 2) ** 1.28 - 5.3 * np.clip(t - 1, 0, 2) + 0.16 * np.sin(Z * 1.9 + 0.6) * np.clip(t * (1 - t) * 4, 0, 1)
    s.d = np.maximum(np.maximum((np.abs(X) - half) * 0.66, np.abs(Z) - 4.5 + 0 * X), -Y - 2 + 0 * X).astype(np.float32)
    s.ell((0, 0.4, -4.7), (1.9, 4.5, 3.4), k=0.3, cut=True)
    for side in (-1, 1):
        s.cap((side * 2.0, 0.4, -4.7), (side * 0.55, 4.5, -4.75), 0.62, 0.4, k=0.4)  # the door, rolled aside
    for a, b in TENT_POLES:
        s.cap(a, b, 0.46, 0.4, k=0.15)
    s.path([(0, 6.25, -5.3), (0, 5.55, 0), (0, 6.25, 5.3)], 0.42, k=0.4)
    s.cut_below(0)
    s.lumps(0.08, 2.5)

    def paint(c):
        x, y, z = c.P.T
        C = np.broadcast_to(rgb(244, 236, 218), (len(c.P), 3)) * (1 + 0.05 * c.w)[:, None]
        # Widths of cloth sewn together, a darker hem, a patch
        C = C * (1 - 0.13 * sm(0.55, 0.9, np.sin(z * 1.9 + 0.6 + math.pi / 2) * 0.5 + 0.5))[:, None]
        C = C * (1 - 0.22 * sm(1.3, 0.7, y))[:, None]
        C = C * (1 - 0.24 * where(c, (1.2, 1.9, -2.4), (5, 3.6, -0.4), 0.2) * (x > 0))[:, None]
        pole = np.minimum.reduce([near(c.P, a, b) for a, b in TENT_POLES]) < 0.62
        pole |= (np.abs(z) > 4.62) & (np.abs(x) < 0.5) & (y > 5.7)
        C = np.where(pole[:, None], rgb(104, 84, 70), C)
        inside = (((x / 1.95) ** 2 + ((y - 0.4) / 4.6) ** 2 + ((z + 4.7) / 3.5) ** 2) < 1) & (z > -4.35)
        return np.where(inside[:, None], mix(rgb(120, 92, 70), rgb(255, 226, 160), sm(4, 0.5, y) * 0.8), C)

    return made(s, tris=680, paint=paint, ao=0.45)


def lantern():
    """A crooked post 16.6 high among stones; a hood and a dish hang from its arm at x = 4 for the game's light"""
    s = Sculpt((-3, 0, -3), (6.2, 17.6, 3), vox=0.25, seed=2)
    s.path([(0, 0, 0), (0.4, 6, 0.1), (-0.15, 11, -0.1), (0.2, 16.6, 0)], [1.05, 0.85, 0.75, 0.72], k=0.5)
    s.path([(0.1, 14.5, 0), (2.2, 16.1, 0), (4, 15.8, 0)], [0.6, 0.52, 0.45], k=0.5)
    s.cap((0.1, 12.2, 0), (2, 15.6, 0), 0.4, k=0.4)
    s.cap((4, 15.9, 0), (4, 14.9, 0), 0.5, k=0.3)
    s.ell((4, 14.75, 0), (1.95, 0.6, 1.95), k=0.3)
    s.ball((4, 15.25, 0), 0.6, k=0.4)
    s.ell((4, 10.95, 0), (1.4, 0.45, 1.4), k=0.3)
    for angle, size in ((0.4, 1.7), (2.6, 1.4), (4.4, 1.55)):
        s.ell((math.cos(angle) * 1.5, size * 0.45, math.sin(angle) * 1.5), (size, size * 0.72, size * 0.9), k=0.25, rot=(0, math.degrees(angle), 0))
    s.cut_below(0)
    s.lumps(0.1, 1.5)

    def paint(c):
        x, y, z = c.P.T
        C = wood(WOOD * 0.92, 0.16)(c)
        lamp = (np.hypot(x - 4, z) < 2.2) & (((y > 14.1) & (y < 16)) | (y < 11.7)) & (x > 1.9)
        C = np.where(lamp[:, None], metal(IRON)(c), C)
        C = mix(C, rgb(255, 214, 140), lamp * sm(0.2, 0.7, np.where(y > 13, -c.up, c.up)) * 0.6)  # lit by its own light
        return mix(C, GREY * (1 + 0.1 * c.w)[:, None], sm(1.5, 1.2, y) * sm(0.95, 1.2, np.hypot(x - 0.1, z)))

    return made(s, tris=400, paint=paint, ao=0.45)


def sack():
    """A full sack, slumped and tied with a rope, 8 wide and 8 high. Pale; upside down it is the cook's hat."""
    s = Sculpt((-4.9, 0, -4.6), (4.9, 9, 4.6), vox=0.3, seed=6)
    s.ell((0, 2.7, 0), (3.7, 3.1, 3.4))
    s.ell((1.6, 1.7, -1.1), (3, 2.0, 2.8), k=1.2)
    s.ell((-1.9, 1.9, 1.0), (2.6, 2.1, 2.5), k=1.2)
    s.ell((-0.6, 1.5, -2.0), (2.2, 1.7, 1.9), k=1.0)
    s.cap((0.2, 4.8, 0), (0.7, 6.6, 0.1), 1.7, 1.0, k=1.6)
    # Folds run down from where it is tied
    for index in range(7):
        angle = index / 7 * math.tau + 0.3
        x, z = math.cos(angle), math.sin(angle)
        s.cap((0.6 + x * 1.3, 6.3, 0.1 + z * 1.3), (0.3 + x * 3.4, 3.6, z * 3.2), 0.3, 0.5, k=0.5, cut=True)
    s.ell((0.75, 6.75, 0.1), (1.4, 0.36, 1.4), k=0.15)
    # The ears of the cloth above the rope
    s.ell((0.2, 7.9, 0.4), (1.5, 0.9, 0.7), k=0.5, rot=(0, 20, 25))
    s.ell((1.5, 7.8, -0.3), (1.4, 0.85, 0.65), k=0.5, rot=(0, -30, -30))
    s.cut_below(0)
    s.lumps(0.22, 2)

    def paint(c):
        x, y, z = c.P.T
        C = np.broadcast_to(rgb(244, 234, 212), (len(c.P), 3)) * (1 + 0.08 * c.w)[:, None]
        C = C * (1 - 0.25 * sm(1.2, 0.2, y))[:, None]
        C = C * (1 - 0.2 * where(c, (-3.6, 1.4, -5), (-0.8, 3.6, 0), 0.2))[:, None]
        rope = sm(6.3, 6.45, y) * (1 - sm(7.0, 7.15, y)) * sm(1.0, 1.2, np.hypot(x - 0.75, z - 0.1))
        return mix(C, rgb(168, 132, 96), rope)

    return made(s, tris=360, paint=paint, ao=0.7)


# Folk ---------------------------------------------------------------------------------------------------------------


def folk_body():
    """A round coat on two boots, 4.3 wide and 4.5 high. Pale: the game gives the coat its colour."""
    s = Sculpt((-2.6, 0, -2.4), (2.6, 4.8, 2.2), vox=0.14, seed=8)
    s.ell((0, 2.4, 0), (1.95, 1.95, 1.72))
    s.ell((0, 1.2, 0), (2.15, 0.62, 1.9), k=0.9)
    s.ell((0, 4.0, 0), (1.3, 0.5, 1.2), k=0.45)
    s.ell((0, 2.05, 0), (2.1, 0.27, 1.84), k=0.12)
    s.box((0, 2.05, -1.86), (0.34, 0.36, 0.2), r=0.12, k=0.1)
    for x in (-0.92, 0.92):
        s.ell((x, 0.42, -0.5), (0.74, 0.5, 1.12), k=0.15)
    for y in (2.9, 3.5):
        s.ball((0, y, -1.72 + (y - 2.9) * 0.35), 0.19, k=0.1)
    s.cut_below(0)

    def paint(c):
        x, y, z = c.P.T
        C = np.broadcast_to(rgb(246, 244, 238), (len(c.P), 3)) * (1 + 0.05 * c.w)[:, None]
        C = C * (1 - 0.2 * sm(1.3, 0.8, y))[:, None]
        C = mix(C, rgb(250, 250, 250) * 1.0, sm(3.7, 3.95, y) * 0.5)
        belt = sm(1.74, 1.84, y) * (1 - sm(2.26, 2.36, y)) * sm(1.55, 1.75, np.hypot(x / 2.1, z / 1.84) * 1.8)
        C = mix(C, rgb(112, 92, 80), belt)
        C = mix(C, rgb(250, 220, 130), belt * (np.abs(x) < 0.4) * (z < -1.7))
        return mix(C, rgb(84, 66, 56), sm(0.95, 0.8, y) * (np.hypot(x, z + 0.2) < 2.0) * sm(0.62, 0.5, y - 0.35 * (z > -0.6)))

    return made(s, tris=400, paint=paint, ao=0.5)


def folk_head():
    """A big head around its middle: a round nose, cheeks, ears that stick out. Pale: the game gives the skin."""
    s = Sculpt((-2.4, -1.7, -2.3), (2.4, 1.7, 1.8), vox=0.13, seed=8)
    s.ell((0, 0, 0), (1.72, 1.45, 1.55))
    for side in (-1, 1):
        s.ell((side * 0.9, -0.5, -0.72), (0.78, 0.62, 0.7), k=0.6)
        s.ell((side * 1.78, 0.05, 0.1), (0.34, 0.52, 0.42), k=0.18)
        s.ball((side * 0.7, 0.2, -1.5), 0.36, k=0.25, cut=True)
    s.ell((0, -0.38, -1.62), (0.52, 0.45, 0.52), k=0.22)
    s.ell((0.06, -0.92, -1.3), (0.62, 0.2, 0.45), k=0.12, cut=True)
    s.ell((0.06, -0.72, -1.3), (0.8, 0.2, 0.6), k=0.1)  # the upper lip, so that it smiles

    def paint(c):
        x, y, z = c.P.T
        C = np.broadcast_to(rgb(252, 248, 240), (len(c.P), 3)) * (1 + 0.04 * c.w)[:, None]
        rosy = np.exp(-(((np.abs(x) - 0.95) / 0.5) ** 2 + ((y + 0.5) / 0.42) ** 2)) * (z < -0.4)
        rosy = np.maximum(rosy, sm(0.6, 0.35, np.sqrt(x**2 + (y + 0.38) ** 2 + (z + 1.7) ** 2)))
        rosy = np.maximum(rosy, sm(1.7, 1.95, np.abs(x)) * 0.8)
        C = mix(C, rgb(255, 196, 176), rosy * 0.9)
        socket = np.minimum(np.hypot(x - 0.7, y - 0.2), np.hypot(x + 0.7, y - 0.2))
        C = mix(C, rgb(170, 150, 140), sm(0.42, 0.25, socket) * (z < -1))
        return mix(C, rgb(120, 70, 66), sm(0.2, 0.08, np.abs(y + 1.0)) * (np.abs(x - 0.06) < 0.6) * (z < -1.05))

    return made(s, tris=420, paint=paint, ao=0.4)


def cap():
    """The smith's flat cap, around the middle of the head it sits on. Pale."""
    s = Sculpt((-2.3, 0.4, -3), (2.3, 2.3, 2.2), vox=0.13, seed=3)
    s.ell((0, 1.22, 0.15), (1.95, 0.66, 1.85), rot=(-8, 0, 0))
    s.ell((0, 1.05, -1.0), (1.6, 0.46, 1.2), k=0.5)
    s.ell((0, 0.86, -2.0), (1.3, 0.24, 0.85), k=0.2, rot=(8, 0, 0))
    s.ball((0, 1.92, 0.15), 0.27, k=0.15)
    s.ell((0, 0, 0), (1.7, 1.42, 1.52), k=0.1, cut=True)

    def paint(c):
        C = np.broadcast_to(rgb(244, 244, 248), (len(c.P), 3)) * (1 + 0.06 * c.w)[:, None]
        C = C * (1 - 0.3 * sm(-1.45, -1.75, c.P[:, 2]) * sm(1.05, 0.9, c.P[:, 1]))[:, None]
        return C * (0.8 + 0.2 * sm(0.9, 1.5, c.P[:, 1]))[:, None]

    return made(s, tris=220, paint=paint, ao=0.45)


def helmet():
    """The keeper's helmet, around the middle of the head: a dome with a brim, a ridge, and a socket for the lamp. Pale."""
    s = Sculpt((-2.5, 0.3, -2.5), (2.5, 2.9, 2.4), vox=0.13, seed=3)
    s.ell((0, 0.75, 0), (1.92, 1.75, 1.8))
    s.ell((0, 0.72, 0), (2.36, 0.25, 2.28), k=0.25)
    s.ell((0, 0.95, 0), (0.3, 1.7, 1.85), k=0.25)
    s.ell((0, 1.6, -1.62), (0.62, 0.62, 0.42), k=0.2)
    s.box((0, -1.5, 0), (4, 2.0, 4), r=0.05, k=0.08, cut=True)
    s.ell((0, 0, 0), (1.7, 1.42, 1.52), k=0.1, cut=True)

    def paint(c):
        C = np.broadcast_to(rgb(246, 242, 232), (len(c.P), 3)) * (0.86 + 0.2 * sm(0.2, 0.95, c.up) + 0.05 * c.w)[:, None]
        C = C * (1 - 0.32 * sm(0.86, 0.94, c.P[:, 1]) * sm(1.2, 1.1, c.P[:, 1]) * (np.abs(c.P[:, 0]) > 0.4))[:, None]
        lamp = np.sqrt(c.P[:, 0] ** 2 + (c.P[:, 1] - 1.6) ** 2) < 0.64
        return mix(C, rgb(120, 116, 112), lamp * (c.P[:, 2] < -1.45))

    return made(s, tris=240, paint=paint, ao=0.45)


# Things around ----------------------------------------------------------------------------------------------------

POT_POLES = [((-2.9, 0, -1.3), (0.5, 9.2, 0.55)), ((2.9, 0, -1.3), (-0.5, 9.3, 0.5)), ((0.1, 0, 3.3), (0, 9.1, -0.3))]


def pot():
    """The cook's pot: it hangs from three poles tied together over a little fire. 6.6 wide, 9.3 high."""
    s = Sculpt((-3.6, 0, -3.4), (3.6, 9.6, 3.8), vox=0.25, seed=14)
    for a, b in POT_POLES:
        s.cap(a, b, 0.45, 0.34, k=0.2)
    s.ell((0, 8.15, 0.3), (0.8, 0.6, 0.8), k=0.3)
    s.cap((0, 8, 0.3), (0, 5.6, 0), 0.3, k=0.2)
    s.cut_below(0)
    s.lumps(0.07, 1.3)

    def poles(c):
        y = c.P[:, 1]
        knot = sm(1.05, 0.85, np.linalg.norm(c.P - np.array([0, 8.15, 0.3]), axis=1))
        chain = (np.hypot(c.P[:, 0], c.P[:, 2] - 0.15) < 0.5) * (y < 7.5)
        return mix(mix(wood(WOOD * 0.9, 0.18)(c), ROPE, knot), IRON * 0.8, chain)

    tripod = made(s, tris=300, paint=poles, ao=0.35)

    s = Sculpt((-3.3, 0.8, -3.3), (3.3, 6, 3.3), vox=0.2, seed=15)
    s.ell((0, 3, 0), (2.6, 2.0, 2.6))
    s.ell((0, 4.25, 0), (2.5, 0.42, 2.5), k=0.3)
    s.ell((0, 4.75, 0), (2.02, 1.35, 2.02), k=0.2, cut=True)
    s.path([(-2.35, 4.3, 0), (-1.5, 5.3, 0), (0, 5.65, 0), (1.5, 5.3, 0), (2.35, 4.3, 0)], 0.27, k=0.2)

    def iron(c):
        C = np.broadcast_to(rgb(66, 62, 68), (len(c.P), 3)) * (0.85 + 0.4 * sm(0.3, 0.95, c.up) + 0.08 * c.w)[:, None]
        C = mix(C, rgb(255, 140, 60), sm(0.1, 0.8, -c.up) * sm(3.4, 1.4, c.P[:, 1]) * 0.55)
        return mix(C, rgb(150, 104, 58), (np.hypot(c.P[:, 0], c.P[:, 2]) < 2.0) * sm(0.3, 0.7, c.up) * (c.P[:, 1] < 4.4))

    kettle = made(s, tris=300, paint=iron, ao=0.4)

    s = Sculpt((-2.6, 0, -2.6), (2.6, 1.4, 2.6), vox=0.25, seed=16)
    s.ell((0, 0.1, 0), (2.2, 0.5, 2.2))
    for angle in (0.3, 2.3, 4.5):
        x, z = math.cos(angle), math.sin(angle)
        s.cap((x * 2.1, 0.5, z * 2.1), (-x * 0.5, 0.75, -z * 0.5), 0.5, k=0.15)
    s.cut_below(0)

    def embers(c):
        far = np.hypot(c.P[:, 0], c.P[:, 2])
        return mix(mix(SOOT * 1.6, DARK_WOOD, sm(1, 2.2, far)), EMBER, sm(1.5, 0.3, far) * (0.6 + 0.4 * c.w))

    return merge(tripod, kettle, made(s, tris=110, paint=embers, ao=0.4))


def cart():
    """A tub of ore on four wheels, 7.4 wide and 10 long, along Z; the rails are the game's"""
    s = Sculpt((-4.4, 0.4, -5.4), (4.4, 6.2, 5.4), vox=0.3, seed=12)
    s.box((0, 3.4, 0), (2.7, 1.7, 4.3), r=0.5)
    s.box((0, 5.0, 0), (3.45, 0.8, 4.75), r=0.4, k=1.6)
    s.box((0, 5.55, 0), (3.7, 0.34, 5.0), r=0.25, k=0.12)
    for x in (-3.2, 3.2):
        for z in (-4.5, 4.5):
            s.box((x * 0.92, 3.7, z), (0.5, 2.1, 0.5), r=0.25, k=0.6)
    s.box((0, 1.75, 0), (2.5, 0.4, 4.3), r=0.3, k=0.3)
    for x in (-3.25, 3.25):
        for z in (-2.9, 2.9):
            s.ell((x, 1.95, z), (0.62, 1.45, 1.45), k=0.15)
            s.ball((x * 1.17, 1.95, z), 0.45, k=0.15)
    s.box((0, 6.4, 0), (3, 1.4, 4.3), r=0.4, k=0.3, cut=True)
    s.lumps(0.1, 2)

    def tub(c):
        x, y, z = c.P.T
        C = wood(rgb(132, 92, 64), 0.16, axis=2)(c)
        C = C * (0.86 + 0.14 * sm(0.05, 0.4, 0.5 + 0.5 * np.sin(y * 3.2)))[:, None]
        iron = sm(5.15, 5.3, y) + ((np.abs(x) > 2.5) & (np.abs(z) > 4.0)) + ((y < 3.4) & (np.abs(x) > 2.72)) + (y < 2.2)
        return mix(C, metal(IRON)(c), np.clip(iron, 0, 1))

    s2 = Sculpt((-3.4, 5, -4.6), (3.4, 8.6, 4.6), vox=0.3, seed=13)
    s2.ell((0, 5.9, 0), (2.9, 1.7, 4.1))
    s2.ell((0.6, 6.6, -1.2), (1.9, 1.4, 2), k=0.8)
    s2.ell((-0.7, 6.4, 1.8), (1.7, 1.2, 1.8), k=0.8)
    s2.rocks(size=3, amp=0.8, joint=0.4)
    s2.box((0, 4, 0), (6, 1.3, 6), r=0.05, k=0.1, cut=True)
    ore = made(s2, tris=340, paint=stone(rgb(232, 136, 80), dark=0.5, vary=0.2), ao=0.45)
    return merge(made(s, tris=560, paint=tub, ao=0.5), ore)


MAKERS = {
    "CampAnvil": anvil,
    "CampHammer": hammer,
    "CampHearth": hearth,
    "CampChest": chest,
    "CampStair": stair,
    "CampBoard": board,
    "CampFirePit": fire_pit,
    "CampTent": tent,
    "CampLantern": lantern,
    "CampSack": sack,
    "CampFolkBody": folk_body,
    "CampFolkHead": folk_head,
    "CampCap": cap,
    "CampHelmet": helmet,
    "CampPot": pot,
    "CampCart": cart,
}

if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else None
    only = sys.argv[2:]
    total = 0
    for name, maker in MAKERS.items():
        if only and name not in only:
            continue
        done = maker()
        total += len(done.T)
        export(name, done)
        if out:
            look(f"{out}/{name}.png", done, eye=(0.5, 0.35, -1), size=560)
            look(f"{out}/{name}_b.png", done, eye=(-0.9, 0.5, -0.5), size=560)
    if out and not only:
        # The three folk as the game puts them together, without their arms
        body, head = MAKERS["CampFolkBody"](), MAKERS["CampFolkHead"]().moved((0, 5, -0.1))
        row = []
        for index, hat in enumerate((cap().moved((0, 5, -0.1)), helmet().moved((0, 5, -0.1)), stretched(sack(), (0.42, 0.36, 0.42)).moved(rot=(180, 0, 0)).moved((0, 8.1, -0.1)))):
            row += [m.moved((index * 6 - 6, 0, 0)) for m in (body, head, hat)]
        look(f"{out}/folk.png", *row, eye=(0.35, 0.2, -1), size=900)
    print(f"{total} triangles in all")
    assert len(MAKERS) <= 16 and total <= 14000
