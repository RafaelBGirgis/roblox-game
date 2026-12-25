"""Mossy Halls, level 1 of the Deep: its creatures, its guardian, and what stands and grows in its halls.

    python3 art/deep/mossy.py [folder for pictures] [names...]     (from the town folder; writes src/shared/Meshes/Mossy*.luau)

Creatures are sculpted where they stand in their model (feet on y = 0, looking towards -Z), so every part is placed at
(0, 0, 0) and keeps the pivots of Areas/Mossy. The game multiplies the paint with the colour of the part: a creature is
painted "under" the colour it gets there (see `under`), so that a hit can still flash it white.
"""
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import numpy as np
from sculpt import Sculpt, export, look, mix, rgb, sm, stone, where

os.environ["SCULPT_SOURCE"] = "art/deep/mossy.py"

MOSS, MOSS_PALE, FERN = rgb(70, 122, 56), rgb(104, 152, 74), rgb(120, 190, 84)
STONE, ROOT, TOOTH = rgb(150, 156, 140), rgb(96, 72, 52), rgb(238, 232, 204)
# The colours the game gives the parts (Config/Deep/Mossy and Areas/Mossy)
MOSSBACK, MOSSBACK_FACE, GUARDIAN = rgb(118, 124, 108), rgb(166, 170, 159), rgb(184, 184, 184)


def under(tint, paint):
    """The paint that shows as `paint` once the game has multiplied it with `tint`"""
    return lambda c: np.clip(np.asarray(paint(c), np.float32) / np.asarray(tint, np.float32), 0, 1)


def near(P, a, b, ra, rb=None, soft=0.4):
    """1 within the limb from a to b, fading over `soft` studs outside it"""
    rb = ra if rb is None else rb
    a, b = np.array(a, np.float32), np.array(b, np.float32)
    d = b - a
    t = np.clip(((P - a) @ d) / max(float(d @ d), 1e-9), 0, 1)
    e = np.linalg.norm(P - a - t[:, None] * d, axis=1) - (ra + (rb - ra) * t)
    return 1 - sm(0, soft, e)


def mossy(c, base, moss=MOSS, start=0.3, pale=MOSS_PALE):
    """`base` colours with moss on what looks up, paler where it lies open"""
    green = mix(moss, pale, sm(0.0, 0.6, c.w) * 0.7)
    return mix(base, green, sm(start, start + 0.4, c.up + c.w * 0.25))


# Mossback -----------------------------------------------------------------------------------------------------------


def mossback_body():
    """A shell of fitted boulders under a coat of moss, with a stub of a tail"""
    s = Sculpt((-8.5, 1, -6.5), (8.5, 13, 13.5), vox=0.4, seed=4)
    s.ell((0, 6, 2), (7.2, 4.9, 8.3))
    s.ell((-1.8, 8.4, 4.4), (4.6, 3.3, 5), k=1.5)
    s.ell((2.6, 8, -1.5), (3.4, 2.6, 3.4), k=1.5)
    s.rocks(size=6.5, amp=0.85, joint=0.4)
    # The rim it pulls down to the ground, and the tail
    s.ell((0, 3.6, 2), (7.7, 1.5, 8.8), k=0.8)
    s.path([(0, 4.6, 9), (0.5, 3.6, 11.6), (1.4, 3.4, 13)], [1.7, 1.1, 0.6], k=0.8)
    s.cut_below(2.2)

    def paint(c):
        C = stone(MOSSBACK * 0.9, dark=0.6, vary=0.16)(c)
        C = mossy(c, C, start=0.5)
        return mix(C, MOSSBACK * 0.5, 1 - sm(2.6, 4.6, c.P[:, 1]))

    return s.mesh(tris=450, paint=under(MOSSBACK, paint))


def mossback_face():
    """The stone face it hides behind: an old mask with a heavy brow, a chipped corner and a neck in the dark"""
    s = Sculpt((-6, 1.5, -10.5), (6, 12, -2.5), vox=0.3, seed=7)
    s.ell((0, 6.9, -7.3), (5.1, 4.7, 1.5), rot=(-8, 0, 0))
    s.ell((0, 4, -7.4), (3.6, 2, 1.4), k=1.2)
    s.path([(-4.6, 9.3, -8.4), (0, 9.9, -9), (4.7, 9.5, -8.4)], [1.1, 1.35, 1.1], k=0.6)
    s.cap((0, 9, -9), (0, 5.9, -9.2), 0.75, 1.15, k=0.5)
    for side in (-1, 1):
        s.ell((side * 2.45, 7.5, -8.9), (1.5, 1.05, 1.1), k=0.35, cut=True, rot=(0, 0, side * 12))
        s.ell((side * 3.5, 5, -8.5), (1.3, 1.1, 0.7), k=0.6)
    s.box((0, 4.2, -9), (2.3, 0.28, 0.7), r=0.2, k=0.25, cut=True)
    s.ball((5.4, 10.9, -8), 2.1, k=0.3, cut=True)
    s.path([(-3.6, 11.6, -8.8), (-2.9, 9.6, -9.6), (-3.8, 8.6, -9.7)], 0.3, k=0.2, cut=True)
    s.ell((0, 5.2, -5), (3, 2.6, 2.4), k=0.8)
    s.lumps(0.14, 1.6)

    def paint(c):
        z = c.P[:, 2]
        C = stone(MOSSBACK_FACE * 0.86, vary=0.1)(c) * (0.84 + 0.2 * sm(-0.2, 0.6, -c.N[:, 2]))[:, None]
        C = mossy(c, C, start=0.72)
        C = mix(C, STONE * 0.38, sm(-6.6, -5.6, z))
        hole = np.maximum(where(c, (-3.9, 6.6, -9.3), (-1.1, 8.4, -7), 0.3), where(c, (1.1, 6.6, -9.3), (3.9, 8.4, -7), 0.3))
        return mix(C, STONE * 0.22, hole * sm(-9.25, -8.9, z))

    return s.mesh(tris=420, paint=under(MOSSBACK_FACE, paint), ao=0.6)


# Dripling -----------------------------------------------------------------------------------------------------------


def water(c, low, high):
    """Pale for the water's colour to tint: dark below, a bright cheek above"""
    y = c.P[:, 1]
    v = 0.6 + 0.3 * sm(low, high, y) + 0.1 * sm(0.3, 0.9, c.up) + 0.03 * c.w
    return np.clip(v, 0, 1)[:, None] * np.ones(3, np.float32)


def drip_body():
    """The heavy half of the drop, with a drip behind. Small, flat and turned it is a foot or an arm too."""
    s = Sculpt((-4.6, -3.4, -4.6), (4.6, 3, 6), vox=0.32, seed=3)
    s.ell((0, -0.4, 0), (4, 2.7, 4))
    s.ell((0, -1.7, 0.3), (4.35, 1.5, 4.45), k=1.2)
    s.path([(0, -0.9, 3), (0.5, -1.7, 4.6), (0.9, -2.6, 5.6)], [1.5, 0.9, 0.45], k=1)
    return s.mesh(tris=260, paint=lambda c: water(c, -3, 2), ao=0.35)


def drip_head():
    """The top of the drop, its tip curling to one side, with two hollows for its eyes"""
    s = Sculpt((-3.8, 3.2, -3.8), (4, 11, 3.8), vox=0.28, seed=5)
    s.ell((0, 6.3, 0), (3.25, 2.9, 3.2))
    s.path([(0, 7.9, 0.2), (0.1, 9.2, 0.5), (0.8, 10.1, 0.4), (2, 10.1, 0.1)], [2.1, 1.25, 0.75, 0.45], k=1.2)
    s.ell((-1.45, 6.9, -3.05), (1.1, 1.1, 0.7), k=0.3, cut=True)
    s.ell((1.45, 6.75, -3.1), (0.9, 0.9, 0.65), k=0.3, cut=True)

    def paint(c):
        C = water(c, 4.5, 9)
        hole = np.maximum(near(c.P, (-1.45, 6.9, -2.9), (-1.45, 6.9, -2.6), 0.85, soft=0.3), near(c.P, (1.45, 6.75, -2.9), (1.45, 6.75, -2.6), 0.68, soft=0.3))
        return mix(C, rgb(40, 70, 74), hole)

    return s.mesh(tris=360, paint=paint, ao=0.4)


# Old Rootjaw --------------------------------------------------------------------------------------------------------


def bark(c, teeth=(), moss=0.55):
    """Old bark: pale ridges, dark furrows, moss on what looks up. `teeth`: limbs (a, b, ra, rb) of pale wood."""
    C = np.broadcast_to(ROOT * 1.05, (len(c.P), 3)) * (1 + 0.2 * c.w)[:, None]
    C = mix(C, rgb(128, 108, 88), sm(0.55, 1.0, c.ao) * 0.6)
    C = mix(C, ROOT * 0.45, 1 - sm(0.1, 0.6, c.ao))
    C = mossy(c, C, start=moss)
    for a, b, ra, rb in teeth:
        C = mix(C, TOOTH, near(c.P, a, b, ra, rb, soft=0.35))
    return C


def ridges(s, count, middle, low, high, r_low, r_high, thick, start=0.3):
    """Buttress roots around a trunk, from the ground up"""
    for index in range(count):
        a = start + index / count * 2 * math.pi + s.rnd.uniform(-0.12, 0.12)
        s.cap(
            (middle[0] + math.cos(a) * r_low, low, middle[1] + math.sin(a) * r_low),
            (middle[0] + math.cos(a + 0.2) * r_high, high, middle[1] + math.sin(a + 0.2) * r_high),
            thick * s.rnd.uniform(0.85, 1.2),
            thick * 0.6,
            k=1.4,
        )


def rootjaw_body():
    """A stump as wide as a hut, hollow where its light sits"""
    s = Sculpt((-13, 2, -12), (13, 16, 14), vox=0.55, seed=11)
    s.cap((0, 6, 1), (0, 14, 1), 9.5, 8.7)
    s.ell((0, 4.8, 1), (10.9, 3, 10.9), k=2)
    ridges(s, 9, (0, 1), 3.4, 14.6, 10.9, 8.7, 2.1)
    s.ball((8.6, 9.5, 4.5), 2.3, k=1)
    s.ball((8.9, 9.6, 4.6), 1.2, k=0.4, cut=True)
    s.box((0, 20.4, 1), (15, 5, 15), r=0.1, k=0.3, cut=True)
    s.ell((0, 15.6, 1.2), (6.6, 6.2, 6.6), k=0.8, cut=True)
    s.ell((0, 14.2, -7), (6.2, 2.6, 4.5), k=0.8, cut=True)
    s.lumps(0.25, 2.5)
    s.cut_below(2.5)
    inside = lambda c: sm(-6.4, -5.4, -np.hypot(c.P[:, 0], c.P[:, 2] - 1.2)) * sm(10.5, 12, c.P[:, 1])
    return s.mesh(tris=700, paint=under(GUARDIAN, lambda c: mix(bark(c), ROOT * 0.3, inside(c))), ao=0.6)


UPPER_TEETH = [((-5.2, 16.6, -8.2), (-5.4, 13.3, -8.6), 1.15, 0.55), ((0, 16.6, -9.5), (0.3, 12.9, -9.9), 1.25, 0.6), ((5, 16.6, -8.3), (5, 14.6, -8.5), 1.1, 0.9)]


def rootjaw_head():
    """The upper half, which opens like a lid: brow, eye hollows, teeth, a cap of moss and antlers of old branches"""
    s = Sculpt((-13.5, 12.5, -13), (14.5, 38.5, 13.5), vox=0.5, seed=12)
    s.cap((0, 17.5, 1), (0, 22.4, 1), 9.8, 9.3)
    ridges(s, 9, (0, 1), 15.6, 23, 9.2, 8.9, 1.7)
    # Brow and nose
    s.path([(-8.4, 22.8, -6.2), (-3.6, 24.2, -8.5), (1.5, 23.7, -9), (8.3, 23.1, -6.4)], [1.7, 2.1, 1.9, 1.8], k=1)
    s.ball((0.7, 19.2, -9.5), 1.7, k=0.9)
    s.cap((0.7, 19.2, -9.6), (1.5, 18.4, -12), 1.2, 0.8, k=0.5)
    for side in (-1, 1):
        s.ell((side * 4.4, 20, -9.8), (2.8, 2.1, 2.9), k=0.5, cut=True, rot=(0, 0, side * -16))
    # The lip and its teeth
    s.path([(-8, 16.4, -5.6), (-4, 16.5, -8.4), (0, 16.6, -9.3), (4, 16.5, -8.4), (8, 16.4, -5.6)], 1.25, k=0.8)
    for a, b, ra, rb in UPPER_TEETH:
        s.cap(a, b, ra, rb, k=0.35)
    # Moss on top, hanging over one eye; shelves of fungus on the other side
    s.ell((0, 24, 1.4), (10.9, 3.5, 10.9), k=1.2)
    s.ell((-5, 26.4, 4), (4.3, 2.3, 4.3), k=1.4)
    s.ell((7, 23.2, -6.6), (3.4, 2.6, 3.1), k=1.2)
    s.ell((-10, 19.6, 1), (2.7, 0.75, 2.4), k=0.3)
    s.ell((-9.6, 17.6, 3.4), (2.1, 0.65, 1.9), k=0.3)
    # Antlers
    s.path([(-4.5, 25, 2), (-6.8, 30, 2.2), (-8.2, 35.4, 2)], [1.9, 1.4, 0.85], k=0.8)
    s.cap((-6.8, 30, 2.2), (-11.4, 32.6, 0.6), 1.15, 0.7, k=0.6)
    s.path([(4.6, 25, 1), (7.4, 30.6, 1), (9, 36.4, 1.4)], [2.1, 1.5, 0.85], k=0.8)
    s.cap((7.4, 30.6, 1), (12.4, 33.4, 2.6), 1.2, 0.7, k=0.6)
    s.cap((5.8, 27.6, 1), (2.6, 31.6, -0.4), 1.05, 0.65, k=0.6)
    s.lumps(0.2, 2.2)
    s.cut_below(15.4)

    def paint(c):
        y = c.P[:, 1]
        cut = sm(-0.9, -0.6, -c.up) * (1 - sm(15.5, 15.9, y))
        C = bark(c, UPPER_TEETH)
        # Bare wood on the antlers, fungus on the shelves, the dark of the eye hollows and of the cut underneath
        dry = sm(27.5, 29.5, y) * sm(2.2, 3.4, np.hypot(c.P[:, 0] + 5, c.P[:, 2] - 4))
        C = mix(C, ROOT * (0.8 + 0.6 * sm(28, 36, y))[:, None], dry)
        shelf = np.maximum(near(c.P, (-10, 19.6, 1), (-10.6, 19.6, 1), 2.5, soft=0.5), near(c.P, (-9.6, 17.6, 3.4), (-10, 17.6, 3.4), 2, soft=0.5))
        C = mix(C, rgb(214, 170, 110), shelf * sm(7.8, 9.4, np.abs(c.P[:, 0])))
        for side in (-1, 1):
            C = mix(C, ROOT * 0.22, near(c.P, (side * 4.4, 20, -9), (side * 4.4, 20, -7.5), 1.9, soft=0.5))
        C = mix(C, ROOT * 0.25, cut * 0.8)
        return C

    return s.mesh(tris=900, paint=under(GUARDIAN, paint), ao=0.65)


LOWER_TEETH = [((-3.4, 12.6, -10), (-3.9, 16.6, -10.6), 1.25, 0.5), ((3.2, 12.6, -10), (3.4, 15.2, -10.4), 1.0, 0.5), ((-6.6, 12.6, -7.4), (-6.8, 14.3, -7.6), 0.9, 0.55), ((6.5, 12.6, -7.4), (6.7, 14.1, -7.6), 0.85, 0.55)]


def rootjaw_jaw():
    """The lower jaw, pushed forward, with tusks and a beard of roots"""
    s = Sculpt((-9.5, 5, -13), (9.5, 17.5, -0.5), vox=0.45, seed=13)
    s.ell((0, 10.9, -6.2), (8.1, 2.5, 5.6))
    s.path([(-7, 12.3, -5.4), (-4, 12.5, -9.6), (0, 12.6, -10.9), (4, 12.5, -9.6), (7, 12.3, -5.4)], 1.2, k=0.8)
    s.ell((0, 13.2, -5), (5.6, 2, 4), k=0.6, cut=True)
    for a, b, ra, rb in LOWER_TEETH:
        s.cap(a, b, ra, rb, k=0.35)
    for x, long, lean in ((-3.6, 3.6, -0.6), (-0.6, 5, 0.3), (2.6, 3.2, 0.7), (5, 2.2, 0.4)):
        s.cap((x, 9.4, -9.6 + abs(x) * 0.35), (x + lean, 9 - long, -10 + abs(x) * 0.35), 0.95, 0.42, k=0.7)
    s.lumps(0.16, 2)

    def paint(c):
        C = bark(c, LOWER_TEETH)
        inside = near(c.P, (-3, 13, -5.4), (3, 13, -5.4), 2.6, soft=1.2) * sm(0.2, 0.7, c.up)
        return mix(C, ROOT * 0.3, inside * (1 - np.max([near(c.P, a, b, ra, rb) for a, b, ra, rb in LOWER_TEETH], 0)))

    return s.mesh(tris=320, paint=under(GUARDIAN, paint), ao=0.6)


def rootjaw_arm():
    """An arm of twisted root from the shoulder (0, 0, 0) down to a fist of knots; the game leans it outwards"""
    s = Sculpt((-4.5, -20, -8.5), (4.5, 3.5, 4), vox=0.45, seed=14)
    s.ball((0, 0, 0), 3.1)
    s.cap((0, -0.5, 0), (0.5, -8.6, 0.8), 2.5, 1.9)
    s.ball((0.5, -9, 0.9), 2.5, k=0.8)
    s.cap((0.5, -9, 0.9), (-0.5, -14.6, -2.2), 1.9, 2.3, k=0.8)
    s.ell((-0.6, -16.3, -3.4), (3.3, 2.6, 3.7), k=1)
    for x, z, long in ((-2.4, -5.4, 2.4), (-0.2, -6.4, 2.8), (2, -5.6, 2.2)):
        s.cap((x, -16.6, z), (x * 1.15, -18.3, z - long), 1.25, 0.8, k=0.5)
    # A root that winds around it, and a broken twig on the shoulder
    wind = [(math.cos(t * 1.9) * (2.5 - t * 0.08), -t * 1.35 - 0.6, math.sin(t * 1.9) * (2.5 - t * 0.08) + 0.4) for t in np.arange(0, 7.6, 0.6)]
    s.path(wind, 0.75, k=0.4)
    s.cap((-1.4, 1.8, 0.4), (-3.4, 3.2, 1), 0.9, 0.6, k=0.5)
    s.lumps(0.18, 2)
    s.cut_below(-19.4)
    return s.mesh(tris=380, paint=under(GUARDIAN, lambda c: bark(c, moss=0.8)), ao=0.6)


def rootjaw_foot():
    """A foot of roots that grip the ground; (0, 0, 0) is the ground under it"""
    s = Sculpt((-5, -0.5, -9.5), (5, 6, 5.5), vox=0.45, seed=15)
    s.ell((0, 2.4, 0), (3.2, 2.8, 4.6))
    for x, out, long in ((-2, -1.6, 4.6), (0.3, 0.2, 5.6), (2.3, 1.7, 4)):
        s.path([(x, 2.2, -2.6), (x + out * 0.5, 1.6, -3.4 - long * 0.5), (x + out, 0.5, -3.4 - long)], [1.6, 1.2, 0.75], k=0.8)
    s.cap((0.5, 1.6, 3), (1.4, 0.4, 5), 1.4, 0.7, k=0.8)
    s.lumps(0.18, 2)
    s.cut_below(0)
    return s.mesh(tris=180, paint=under(GUARDIAN, lambda c: bark(c, moss=0.75) * (0.6 + 0.4 * sm(0, 3, c.P[:, 1]))[:, None]), ao=0.55)


# What stands and grows there ----------------------------------------------------------------------------------------


def standing_stone():
    """A standing stone, 7 wide and 12 high, struck flat on its faces, with a ring cut into it and moss on its head.
    Flattened it is a boulder, stretched a menhir."""
    s = Sculpt((-4.2, -1, -3.6), (4.2, 12.8, 3.6), vox=0.36, seed=21)
    s.box((0, 5.6, 0), (3.1, 6.4, 2.3), r=1.5, rot=(0, 0, -4))
    s.ell((-0.2, 2, 0.1), (3.6, 2.6, 2.8), k=1.4)
    s.box((2.6, 13.4, 0), (4, 2.4, 4), r=0.2, k=0.4, cut=True, rot=(0, 0, 28))
    s.box((-5.6, 9.6, 0), (2.4, 5, 5), r=0.2, k=0.4, cut=True, rot=(0, 16, -9))
    s.box((5.3, 6.4, -1), (2.2, 6, 5), r=0.2, k=0.4, cut=True, rot=(0, 24, 5))
    s.box((0, 7.6, -4.2), (5, 6, 1.9), r=0.2, k=0.4, cut=True, rot=(4, -7, 0))
    s.ball((-3.1, 5.2, -2.2), 1.5, k=0.3, cut=True)
    # The ring of the old people
    for index in range(12):
        a, b = index / 12 * 2 * math.pi, (index + 1) / 12 * 2 * math.pi
        s.cap((math.cos(a) * 1.25, 7.9 + math.sin(a) * 1.25, -2.3), (math.cos(b) * 1.25, 7.9 + math.sin(b) * 1.25, -2.3), 0.36, k=0.15, cut=True)
    s.lumps(0.12, 2.4)
    s.cut_below(0)

    def paint(c):
        C = stone(STONE, vary=0.1)(c) * (0.72 + 0.28 * sm(0, 5, c.P[:, 1]))[:, None] * (0.9 + 0.18 * sm(-0.3, 0.5, -c.N[:, 2]))[:, None]
        ring = np.abs(np.hypot(c.P[:, 0], c.P[:, 1] - 7.9) - 1.25)
        C = mix(C, STONE * 0.35, (1 - sm(0.2, 0.5, ring)) * sm(-1.6, -2, c.P[:, 2]))
        return mossy(c, C, start=0.45)

    return s.mesh(tris=320, paint=paint, ao=0.6)


def pillar():
    """What held the roof once: fluted drums of stone out of line, broken off at 30, a root climbing it"""
    s = Sculpt((-6.4, -1, -6.4), (6.4, 33, 6.4), vox=0.45, seed=22)
    r = s.rnd
    s.box((0, 1.2, 0), (5.8, 1.2, 5.8), r=0.5)
    s.ell((0, 2.9, 0), (5.2, 0.9, 5.2), k=0.3)
    y, turned = 3.2, 0.0
    for high in (7, 6.4, 7.2, 7.4):
        dx, dz = r.uniform(-0.55, 0.55), r.uniform(-0.55, 0.55)
        s.cap((dx, y + 0.9, dz), (dx, y + high - 0.9, dz), 4.3, 4.25, k=0.15)
        for index in range(8):
            a = turned + index / 8 * 2 * math.pi
            s.cap((dx + math.cos(a) * 4.75, y + 1.4, dz + math.sin(a) * 4.75), (dx + math.cos(a) * 4.7, y + high - 1.4, dz + math.sin(a) * 4.7), 1.0, k=0.3, cut=True)
        y += high
        turned += r.uniform(0.1, 0.4)
    # Broken off aslant, bites out of its side
    s.box((0, 33.6, 0), (9, 4, 9), r=0.2, k=0.3, cut=True, rot=(16, 0, -20))
    s.ball((4.9, 17, -3.4), 2.8, k=0.3, cut=True)
    s.ball((-5, 8.6, 2.6), 2, k=0.3, cut=True)
    s.ball((-2.4, 29.4, -4.4), 2.4, k=0.3, cut=True)
    climb = [(math.cos(t * 0.5 + 2) * 4.6, t * 2.9, math.sin(t * 0.5 + 2) * 4.6) for t in np.arange(0, 8.6, 0.5)]
    s.path(climb, [1.15 - 0.04 * i for i in range(len(climb))], k=0.4)
    s.ell((1.4, 26.6, 1.6), (3.4, 1.6, 3.2), k=0.9)
    s.ell((-3.6, 24.4, 2.9), (1.9, 2.4, 1.8), k=0.9)
    s.lumps(0.12, 2.6)
    s.cut_below(0)

    def paint(c):
        y, far = c.P[:, 1], np.hypot(c.P[:, 0], c.P[:, 2])
        C = stone(STONE * 1.06, vary=0.08)(c) * (0.7 + 0.3 * sm(0, 9, y))[:, None]
        on = np.max([near(c.P, climb[i], climb[i + 1], 1.0, soft=0.5) for i in range(len(climb) - 1)], 0)
        C = mix(C, ROOT * 1.2, on * sm(4.4, 4.9, far) * sm(3.4, 4, y))
        C = mossy(c, C, start=0.5)
        cap = np.maximum(near(c.P, (1.4, 26.6, 1.6), (1.4, 26.8, 1.6), 3.1, soft=1), near(c.P, (-3.6, 24.4, 2.9), (-3.6, 25, 2.9), 1.8, soft=0.8))
        return mix(C, mix(MOSS, MOSS_PALE, sm(-0.3, 0.6, c.w)), cap * sm(-0.7, 0, c.up))

    return s.mesh(tris=560, paint=paint, ao=0.6)


def golem_head():
    """The head of a golem of long ago, 20 wide, upright on (0, 0, 0): the game lays it on its cheek"""
    s = Sculpt((-13, -1, -12), (13, 20.5, 10.5), vox=0.55, seed=23)
    # A domed skull over a heavy jaw that juts
    s.ell((0, 10.4, 0.6), (9.2, 8.4, 8.6))
    s.box((0, 4.4, -0.4), (8.6, 4.4, 8.2), r=2.6, k=2.2)
    s.box((0, 2.9, -6.6), (6.9, 2.9, 3.2), r=1.4, k=1.2)
    # Brow, nose, cheeks
    s.path([(-8.4, 11.9, -6.2), (-3, 12.6, -9), (3, 12.6, -9), (8.4, 11.9, -6.2)], [1.6, 2.0, 2.0, 1.6], k=0.9)
    s.box((0, 8.6, -9.4), (1.5, 2.7, 1.5), r=0.7, k=0.8, rot=(-8, 0, 0))
    for side in (-1, 1):
        s.ell((side * 4.5, 9.6, -8.9), (2.6, 1.7, 2.3), k=0.4, cut=True, rot=(0, 0, side * -8))
        s.ell((side * 5.6, 6.6, -7.6), (2.4, 1.5, 1.6), k=1)
        s.cap((side * 8.9, 8.6, 1), (side * 11.2, 8.6, 1), 3, 2.6, k=0.4)
        s.ball((side * 11.9, 8.6, 1), 1.3, k=0.3, cut=True)
    s.box((0, 4.3, -10), (5.4, 0.45, 1.4), r=0.2, k=0.25, cut=True)
    for x in (-3.2, -1.1, 1.1, 3.2):
        s.box((x, 3.3, -10.2), (0.25, 1.2, 1), r=0.1, k=0.2, cut=True)
    s.box((0, 18.6, 1), (1.6, 1.4, 6.4), r=0.9, k=1)
    # Broken: a piece of the skull gone, a crack down to the eye
    s.ball((9.6, 17.6, -6.6), 4.6, k=0.4, cut=True)
    s.path([(-2.2, 19.6, -6.4), (-3.8, 16, -8.6), (-2.8, 13.9, -10.6), (-4.2, 11, -9.8)], 0.45, k=0.3, cut=True)
    s.lumps(0.22, 3)
    s.cut_below(0)

    def paint(c):
        z = c.P[:, 2]
        C = stone(STONE, vary=0.08)(c) * (0.86 + 0.16 * c.w)[:, None] * (0.9 + 0.16 * sm(-0.3, 0.5, -c.N[:, 2]))[:, None]
        # It lies on its left cheek (the game turns it 24 degrees): moss on what looks up then
        lying = c.N[:, 1] * 0.91 + c.N[:, 0] * 0.41
        C = mix(C, mix(MOSS, MOSS_PALE, sm(-0.2, 0.6, c.w)), sm(0.5, 0.9, lying + c.w * 0.25))
        for side in (-1, 1):
            C = mix(C, STONE * 0.2, near(c.P, (side * 4.5, 9.6, -8.4), (side * 4.5, 9.6, -7), 1.5, soft=0.5))
        return C

    return s.mesh(tris=640, paint=paint, ao=0.6)


def hanging_root():
    """A root from the roof, 30 long, hanging from (0, 0, 0)"""
    s = Sculpt((-3.4, -30.5, -2.6), (3.4, 1.6, 2.6), vox=0.3, seed=24)
    main = [(0, 1, 0), (0.7, -6, 0.4), (-0.6, -13, -0.4), (0.6, -20, 0.5), (-0.1, -26, 0), (-0.5, -30, 0.2)]
    s.path(main, [1.45, 1.2, 1.05, 0.85, 0.6, 0.36], k=0.8)
    s.ell((0, 0.6, 0), (2.3, 1.1, 2.1), k=1)
    s.path([(0.7, -6, 0.4), (2.2, -9, 1), (2.7, -12.6, 1.2)], [0.7, 0.5, 0.32], k=0.5)
    s.path([(-0.6, -13, -0.4), (-2.2, -16, -1), (-2.6, -19.6, -1.2)], [0.65, 0.48, 0.32], k=0.5)
    s.cap((0.6, -20, 0.5), (1.9, -24.4, 1.2), 0.5, 0.3, k=0.5)
    s.ball((-0.5, -9.6, -0.1), 1.25, k=0.7)

    def paint(c):
        y = c.P[:, 1]
        C = np.broadcast_to(ROOT * 1.25, (len(y), 3)) * (0.8 + 0.2 * c.w)[:, None]
        C = mix(C, rgb(170, 140, 100), sm(-18, -30, y) * 0.6)
        return mix(C, MOSS, sm(-2.5, 0.5, y) * 0.7)

    return s.mesh(tris=230, paint=paint, ao=0.4)


def fern():
    """A clump of fern, 10 high: broad fronds that rise and droop, notched along their edges"""
    s = Sculpt((-8, -0.5, -8), (8, 10.5, 8), vox=0.22, seed=25)
    r = s.rnd
    q, (X, Y, Z) = s._part(s.lo, s.lo + s.n * s.vox, 0)
    for index in range(9):
        a = index / 9 * 2 * math.pi + r.uniform(-0.15, 0.15)
        long, high = r.uniform(6.6, 7.8), r.uniform(7.4, 9.8)
        if index % 2:
            long, high = long * 0.8, high * 0.5
        u = X * math.cos(a) + Z * math.sin(a)
        v = -X * math.sin(a) + Z * math.cos(a)
        t = np.clip(u / long, 0, 1)
        arc = high * 4 * (t / 1.45) * (1 - t / 1.45)
        wide = 1.25 * np.maximum(np.sin(np.clip(t * 0.9 + 0.1, 0, 1) * math.pi), 0) ** 0.6 * (1 + 0.28 * np.sin(u * 5.2)) + 0.15
        thick = 0.5 - 0.15 * t
        fold = np.abs(v) * 0.3  # a frond is a shallow V along its rib
        e = (np.sqrt(((Y - arc - fold) / thick) ** 2 + (v / wide) ** 2) - 1) * thick
        e = np.maximum(e, np.maximum(-u, u - long) * 0.8)
        s._join(q, (e * 0.8).astype(np.float32), 0.2, False)
    s.ell((0, 0.5, 0), (1.9, 1, 1.9), k=0.6)
    s.cut_below(0)

    def paint(c):
        far = np.hypot(c.P[:, 0], c.P[:, 2])
        C = mix(FERN * 0.55, FERN, sm(1, 5.5, far))
        C = mix(C, rgb(176, 222, 110), sm(5.5, 8, far) * 0.6)
        return C * (0.85 + 0.2 * sm(-0.2, 0.7, c.up))[:, None] * (1 + 0.1 * c.w)[:, None]

    return s.mesh(tris=500, paint=paint, ao=0.45)


def basin():
    """A ring of fitted stones around a shallow hollow, 16 across: a pond, with a thin sheet of water laid in it"""
    s = Sculpt((-9.5, -0.5, -9.5), (9.5, 4, 9.5), vox=0.38, seed=26)
    r = s.rnd
    s.ell((0, 0, 0), (7.4, 0.9, 7.4))
    s.ell((0, 1.5, 0), (5.6, 1.5, 5.6), k=0.5, cut=True)
    at, index = 0.0, 0
    while at < 2 * math.pi - 0.3:
        size = r.uniform(2.1, 3.1)
        s.ell((math.cos(at) * 6.9, size * 0.42, math.sin(at) * 6.9), (size * 1.05, size * r.uniform(0.6, 0.85), size * 0.95), k=0.3, rot=(r.uniform(-12, 12), -math.degrees(at) + 90, r.uniform(-12, 12)))
        at += size * 0.26
        index += 1
    s.lumps(0.14, 1.8)
    s.cut_below(0)

    def paint(c):
        far = np.hypot(c.P[:, 0], c.P[:, 2])
        C = stone(STONE, vary=0.1)(c) * (0.9 + 0.2 * c.w)[:, None]
        C = mossy(c, C, start=0.55)
        return mix(C, rgb(44, 78, 70), 1 - sm(4.6, 5.9, far))

    return s.mesh(tris=460, paint=paint, ao=0.6)


def bell():
    """The bell of the halls, green with age, hanging from (0, 0, 0)"""
    s = Sculpt((-5.8, -11, -5.8), (5.8, 0.4, 5.8), vox=0.3, seed=27)
    s.ell((0, -3.6, 0), (3.3, 2.3, 3.3))
    s.path([(0, -3.6, 0), (0, -6.4, 0), (0, -8.2, 0)], [3.2, 3.6, 4.5], k=0.8)
    s.ell((0, -8.5, 0), (5.2, 0.8, 5.2), k=0.7)
    s.ell((0, -4.6, 0), (3.65, 0.45, 3.65), k=0.25)
    s.ell((0, -6.9, 0), (4.1, 0.45, 4.1), k=0.25)
    s.ell((0, -9.5, 0), (3.9, 3.4, 3.9), k=0.4, cut=True)
    # The crown it hangs by, and the clapper
    s.cap((0, -1.6, 0), (0, -0.4, 0), 1.1, 1.3, k=0.4)
    s.ell((0, -0.5, 0), (1.9, 0.5, 1.9), k=0.3)
    s.cap((0, -4.6, 0), (0, -9.2, 0), 0.5, 0.6, k=0.3)
    s.ball((0, -9.7, 0), 1.25, k=0.4)

    def paint(c):
        y, far = c.P[:, 1], np.hypot(c.P[:, 0], c.P[:, 2])
        C = np.broadcast_to(rgb(168, 150, 96), (len(y), 3)) * (0.9 + 0.12 * c.w)[:, None]
        C = mix(C, rgb(104, 164, 136), sm(-0.3, 0.4, c.w + sm(-9, -2, y) * 0.6) * 0.85)
        C = mix(C, rgb(220, 196, 124), sm(4.6, 5.1, far) * 0.8)
        return mix(C, rgb(52, 60, 48), sm(0.2, 0.6, -c.up) * (1 - sm(3.3, 4, far)) * sm(-5, -6, y))

    return s.mesh(tris=380, paint=paint, ao=0.5)


MAKERS = {
    "MossyMossbackBody": mossback_body,
    "MossyMossbackFace": mossback_face,
    "MossyDripBody": drip_body,
    "MossyDripHead": drip_head,
    "MossyRootjawBody": rootjaw_body,
    "MossyRootjawHead": rootjaw_head,
    "MossyRootjawJaw": rootjaw_jaw,
    "MossyRootjawArm": rootjaw_arm,
    "MossyRootjawFoot": rootjaw_foot,
    "MossyStone": standing_stone,
    "MossyPillar": pillar,
    "MossyHead": golem_head,
    "MossyRoot": hanging_root,
    "MossyFern": fern,
    "MossyBasin": basin,
    "MossyBell": bell,
}
PIVOTS = {"MossyDripBody": (0, 0, 0)}


def tinted(mesh, tint):
    """As the game shows it"""
    return mesh.tinted(lambda V, N, C: C * np.asarray(tint, np.float32))


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else None
    names = sys.argv[2:] or list(MAKERS)
    made, total = {}, 0
    for name in names:
        made[name] = MAKERS[name]()
        export(name, made[name], PIVOTS.get(name, (0, 0, 0)))
        total += len(made[name].T)
    print(f"{len(made)} sculptures, {total} triangles")
    if out:
        views = {"front": (0.15, 0.25, -1), "side": (0.8, 0.4, -1)}
        groups = {
            "mossback": [("MossyMossbackBody", MOSSBACK), ("MossyMossbackFace", MOSSBACK_FACE)],
            "drip": [("MossyDripHead", rgb(88, 190, 176))],
            "rootjaw": [("MossyRootjawBody", GUARDIAN), ("MossyRootjawHead", GUARDIAN), ("MossyRootjawJaw", GUARDIAN)],
        }
        for group, parts in groups.items():
            if all(name in made for name, _ in parts):
                meshes = [tinted(made[name], tint) for name, tint in parts]
                if group == "drip" and "MossyDripBody" in made:
                    meshes.append(tinted(made["MossyDripBody"], rgb(88, 190, 176)).moved((0, 3.6, 0)))
                if group == "rootjaw" and "MossyRootjawArm" in made:
                    arm, foot = tinted(made["MossyRootjawArm"], GUARDIAN), tinted(made["MossyRootjawFoot"], GUARDIAN)
                    for side in (-1, 1):
                        meshes.append(arm.moved((side * 10.4, 19, 0), rot=(0, 0, side * 14)))
                        meshes.append(foot.moved((side * 5.6, 0, -1), rot=(0, side * -14, 0)))
                for view, eye in views.items():
                    look(f"{out}/{group}_{view}.png", *meshes, eye=eye, size=800)
        for name in names:
            if name in ("MossyStone", "MossyPillar", "MossyHead", "MossyRoot", "MossyFern", "MossyBasin", "MossyBell", "MossyRootjawArm", "MossyRootjawFoot", "MossyRootjawJaw"):
                look(f"{out}/{name}.png", made[name], made[name].moved((float(np.ptp(made[name].V[:, 0])) * 1.2, 0, 0), rot=(0, 130, 0)), eye=(0.3, 0.45, -1), size=800)
