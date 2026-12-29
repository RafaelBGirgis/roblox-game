"""What every level of the Deep shares: the rock, ore and crystals of the veins, the lift, and the creatures that are at
home on no level: the gnawling, the spitcap and the grumblehide. (The lurkstone is a vein that gets up.)

    python3 art/deep/shared.py [folder for pictures] [names...]     (from the town folder; writes src/shared/Meshes/Deep*.luau)

Creatures are sculpted where they stand in their model (feet on y = 0, looking towards -Z), so every part is placed at
(0, 0, 0) and keeps the pivots of DeepModels. The game multiplies the paint with the colour of the part: a creature is
painted "under" the colour it gets there (see `under`), so that a hit can still flash it white. Rock, ore and crystal
are painted pale: the game tints them with the level's rock and with the colour of what is in the vein.
"""
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import numpy as np
from sculpt import Sculpt, export, look, mix, rgb, sm, stone, where

os.environ["SCULPT_SOURCE"] = "art/deep/shared.py"

PALE = rgb(236, 232, 224)
WOOD, IRON, GREY = rgb(142, 98, 60), rgb(96, 102, 116), rgb(150, 146, 138)
TOOTH, HORN = rgb(255, 244, 214), rgb(232, 220, 196)
# The colours of Config/DeepConfig
FUR, CAP, STEM, HIDE = rgb(122, 84, 72), rgb(206, 92, 116), rgb(240, 222, 196), rgb(88, 98, 116)


def lighter(color, amount):
    """DeepModels.Shade(color, amount) for amount > 0"""
    return color + (1 - color) * amount


# What the game gives the parts: bodies a little lighter than the kind's colour and heads lighter still, so that
# teeth and horns can be pale on them
FUR_BODY, FUR_HEAD = lighter(FUR, 0.25), lighter(FUR, 0.5)
HIDE_BODY, HIDE_HEAD = lighter(HIDE, 0.4), lighter(HIDE, 0.5)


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


def grid(s):
    """Every cell of the clay, for shapes of one's own: s._join(q, distances, k, cut)"""
    q, (X, Y, Z) = s._part(s.lo, s.lo + s.n * s.vox, 0)
    return q, X, Y, Z


# Veins --------------------------------------------------------------------------------------------------------------


def vein_rock():
    """A heap of fitted boulders that leans against the wall behind it: 10 wide and high, its back flat at z = 4.6.
    Flattened it is the rubble that is left; on legs it is a lurkstone."""
    s = Sculpt((-5.6, -0.5, -4.8), (5.6, 10.4, 5), vox=0.3, seed=3)
    s.ell((0, 3.5, 0.8), (4.7, 4.5, 4.5))
    s.ell((2.6, 2.2, -1.2), (2.8, 2.5, 2.8), k=1.2)
    s.ell((-1.0, 6.7, 0.6), (3.1, 3.0, 3.6), k=1.2)
    s.ell((-3.3, 1.6, -0.8), (2.1, 1.9, 2.4), k=1)
    s.rocks(size=4.4, amp=0.8, joint=0.3)
    s.cut_below(0)
    s.cut_behind(4.6)

    def paint(c):
        C = stone(PALE, dark=0.62, vary=0.15)(c)
        C = C * (0.78 + 0.22 * sm(0, 4, c.P[:, 1]))[:, None]
        return C * (0.88 + 0.16 * np.clip(c.up, 0, 1))[:, None]

    return s.mesh(tris=380, paint=paint, ao=0.6)


def ore_lump():
    """Nuggets grown together, 3.6 across and 2.4 high on (0, 0, 0): ore in a rock face, cobbles around a shaft, and,
    tinted dark, the paw of a creature (two toes point to the front)."""
    s = Sculpt((-2.1, -0.3, -2.1), (2.1, 2.9, 2.1), vox=0.15, seed=5)
    s.box((0, 1.0, 0.2), (1.15, 1.15, 1.1), r=0.28, rot=(10, 24, -8))
    s.box((-1.0, 0.6, -0.9), (0.72, 0.78, 0.74), r=0.2, k=0.1, rot=(-12, -22, 16))
    s.box((1.0, 0.5, -0.85), (0.62, 0.66, 0.68), r=0.18, k=0.1, rot=(8, 32, -14))
    s.box((0.95, 0.6, 1.0), (0.66, 0.7, 0.6), r=0.18, k=0.1, rot=(0, -16, 12))
    s.box((-1.05, 0.45, 0.8), (0.58, 0.56, 0.6), r=0.16, k=0.1, rot=(14, 40, 0))
    s.box((0.35, 2.0, -0.15), (0.56, 0.52, 0.56), r=0.16, k=0.1, rot=(24, 12, 28))
    s.cut_below(0)

    def paint(c):
        # Each face its own brightness: it glints
        light = c.N @ np.array([0.4, 0.68, -0.6], np.float32)
        v = 0.66 + 0.26 * np.round(light * 2.5) / 2.5 + 0.1 * sm(0.3, 2.2, c.P[:, 1]) + 0.04 * c.w
        return np.clip(v, 0.3, 1)[:, None] * np.ones(3, np.float32)

    return s.mesh(tris=230, paint=paint, ao=0.6)


def shard(s, a, b, r, k=0.1, tip=0.3):
    """A six-sided crystal from a to its point at b"""
    q, X, Y, Z = grid(s)
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    long = float(np.linalg.norm(d))
    d /= long
    u = np.cross(d, (0.3, 0, 1))
    u /= np.linalg.norm(u)
    v = np.cross(d, u)
    x, y, z = X - a[0], Y - a[1], Z - a[2]
    t = x * d[0] + y * d[1] + z * d[2]
    pu, pv = np.abs(x * u[0] + y * u[1] + z * u[2]), np.abs(x * v[0] + y * v[1] + z * v[2])
    wide = r * np.clip((long - t) / (tip * long), 0, 1)
    e = np.maximum(np.maximum(pu * 0.866 + pv * 0.5, pv) - wide, np.maximum(t - long, -t - 1))
    s._join(q, (e * 0.75).astype(np.float32), k, False)


SHARDS = [((0, 0, 0), (0.7, 7.6, -0.5), 1.15), ((-0.9, 0, 0.3), (-2.7, 5.4, 0.9), 0.9), ((1, 0, 0.2), (2.9, 4.2, 1.1), 0.8), ((0.2, 0, -0.9), (-0.9, 3.4, -2.5), 0.68), ((0.4, 0, 0.9), (1.2, 2.9, 2.4), 0.6)]


def crystal():
    """Crystals that grow from one root, 7.6 high on (0, 0, 0), their faces cut clean"""
    s = Sculpt((-3.6, -0.3, -3.2), (3.8, 7.9, 3.2), vox=0.16, seed=6)
    for a, b, r in SHARDS:
        shard(s, a, b, r)
    s.ell((0, 0.2, 0), (2.1, 0.8, 1.9), k=0.3)
    s.cut_below(0)

    def paint(c):
        # Each face its own brightness, as cut glass has; brighter towards the points
        light = c.N @ np.array([0.45, 0.6, -0.66], np.float32)
        v = 0.62 + 0.2 * np.round(light * 2.5) / 2.5 + 0.2 * sm(1, 7, c.P[:, 1])
        return np.clip(v, 0.35, 1)[:, None] * np.ones(3, np.float32)

    return s.mesh(tris=300, paint=paint, ao=0.45)


# The lift -----------------------------------------------------------------------------------------------------------


def lift_frame():
    """Two posts on footings of stone, a beam across them with its braces, and the wheel the rope runs over.
    27 between the posts' outer sides, the wheel's axle 40 up; hooks at (11, 31, -3) and (-11, 31, -3) hold the lamps."""
    s = Sculpt((-15.2, -0.5, -4.2), (15.2, 45.5, 3), vox=0.42, seed=8)
    for side in (-1, 1):
        s.box((side * 11, 17, 0), (1.3, 17.4, 1.3), r=0.4, rot=(0, side * 6, side * -1.2))
        s.ell((side * 11, 0.9, 0), (2.9, 1.7, 2.7), k=0.4)
        s.box((side * 11.2, 2.6, 0), (1.9, 0.6, 1.9), r=0.3, k=0.3)
        s.cap((side * 10.6, 24.4, 0), (side * 5, 33.2, 0), 0.95, 0.85, k=0.4)
        # The arm a lamp hangs from
        s.path([(side * 11, 31.2, 0.4), (side * 11, 31.5, -3), (side * 11, 30.7, -3)], [0.6, 0.5, 0.42], k=0.3)
    s.box((0, 34.4, 0), (14.4, 1.5, 1.7), r=0.45, k=0.3, rot=(0, 0, 1.2))
    for side in (-1, 1):
        s.box((side * 13.2, 34.4 + side * 0.28, 0), (0.5, 1.75, 1.95), r=0.3, k=0.2)
    # The wheel, upright across the beam, in its cheeks
    q, X, Y, Z = grid(s)
    ring = np.sqrt((np.sqrt(X * X + (Y - 40) ** 2) - 4.3) ** 2 + (Z * 0.75) ** 2 + 0 * X) - 0.75
    s._join(q, ring.astype(np.float32), 0.3, False)
    for index in range(3):
        a = index / 3 * math.pi + 0.35
        s.cap((math.cos(a) * 4.3, 40 + math.sin(a) * 4.3, 0), (-math.cos(a) * 4.3, 40 - math.sin(a) * 4.3, 0), 0.5, k=0.3)
    s.ell((0, 40, 0), (1.2, 1.2, 1.5), k=0.3)
    for z in (-1.75, 1.75):
        s.cap((-3.2, 35.6, z), (0, 40, z), 0.62, 0.55, k=0.3)
        s.cap((3.2, 35.6, z), (0, 40, z), 0.62, 0.55, k=0.3)
    s.cap((0, 40, -2.2), (0, 40, 2.2), 0.6, k=0.2)
    s.lumps(0.1, 2.4)
    s.cut_below(0)

    def paint(c):
        x, y, z = c.P.T
        C = np.broadcast_to(WOOD, (len(y), 3)) * (0.86 + 0.2 * c.w + 0.1 * np.sin(y * 1.7 + x * 0.6))[:, None]
        post = sm(9, 9.6, np.abs(x)) * (1 - sm(32.2, 33, y))
        C = mix(C, WOOD * 0.8, post)
        C = mix(C, WOOD * 0.5, post * (1 - sm(2.5, 7, y)))
        far = np.sqrt(x * x + (y - 40) ** 2)
        wheel = sm(36.2, 36.8, y) * (1 - sm(5.4, 5.9, far))
        C = mix(C, IRON * (0.85 + 0.3 * sm(3.4, 5, far))[:, None], wheel)
        C = mix(C, IRON * 0.8, sm(12.6, 12.8, np.abs(x)) * (1 - sm(13.75, 13.95, np.abs(x))) * sm(32.4, 32.7, y))
        C = mix(C, IRON * 0.9, sm(1.6, 2.4, -z) * sm(29.5, 30, y) * (1 - sm(32.2, 32.5, y)) * sm(9, 9.5, np.abs(x)))
        C = mix(C, GREY * (0.8 + 0.2 * c.w)[:, None], 1 - sm(2.9, 3.3, y))
        return C

    return s.mesh(tris=700, paint=paint, ao=0.5)


PLANKS = 9


def lift_deck():
    """The platform: planks of unequal height in an iron hoop, 13 to its rim and 1.9 high, a brass plate in its middle"""
    s = Sculpt((-13.6, -0.3, -13.6), (13.6, 2.5, 13.6), vox=0.3, seed=9)
    q, X, Y, Z = grid(s)
    far = np.sqrt(X * X + Z * Z) + 0 * Y
    wide = 25.2 / PLANKS
    for index in range(PLANKS):
        x = (index - (PLANKS - 1) / 2) * wide
        top = 1.72 + ((index * 5) % 3 - 1) * 0.13
        e = np.maximum(np.maximum(np.abs(X - x) - (wide / 2 - 0.3), np.abs(Y - top / 2) - top / 2), far - 12.5) - 0.12
        s._join(q, e.astype(np.float32), 0.05, False)
    # What the planks lie on, the hoop around them, the plate
    s._join(q, np.maximum(far - 12.4, np.abs(Y - 0.6) - 0.6).astype(np.float32), 0.1, False)
    s._join(q, (np.sqrt(np.maximum(np.abs(far - 12.75) - 0.25, 0) ** 2 + np.maximum(np.abs(Y - 1) - 0.85, 0) ** 2) - 0.3).astype(np.float32), 0.15, False)
    s._join(q, (np.maximum(far - 3.1, np.abs(Y - 1.8) - 0.32) - 0.08).astype(np.float32), 0.1, False)
    s.ball((10.6, 2.6, -7.4), 1.7, k=0.2, cut=True)
    s.cut_below(0)

    def paint(c):
        x, y, z = c.P.T
        far = np.hypot(x, z)
        index = np.floor(x / wide + PLANKS / 2)
        tone = 0.88 + 0.14 * np.sin(index * 2.4) + 0.08 * c.w
        C = (WOOD * 1.12)[None, :] * tone[:, None]
        edge = np.abs((x / wide + PLANKS / 2) % 1 - 0.5)
        C = mix(C, WOOD * 0.35, sm(0.36, 0.47, edge) * sm(0.5, 1.2, y))
        C = mix(C, IRON * (0.8 + 0.25 * sm(0.2, 0.9, c.up))[:, None], sm(12.25, 12.45, far))
        C = mix(C, rgb(226, 172, 92) * (0.85 + 0.2 * sm(0.3, 0.9, c.up))[:, None], 1 - sm(3.1, 3.4, far))
        return mix(C, rgb(150, 104, 50), (1 - sm(0.25, 0.5, np.abs(far - 2.1))) * sm(0.5, 0.9, c.up))

    return s.mesh(tris=460, paint=paint, ao=0.5)


# Gnawling -----------------------------------------------------------------------------------------------------------


def gnaw_body():
    """A ball of fur with a hunched back, three tufts along it, and a tail that curls to one side"""
    s = Sculpt((-4.4, 0.6, -3.6), (4.6, 8.8, 8), vox=0.3, seed=11)
    s.ell((0, 3.9, 1.2), (3.5, 2.8, 4.2))
    s.ell((0, 5.2, 2.4), (2.5, 2.1, 3.1), k=1)
    for side in (-1, 1):
        s.ell((side * 2.6, 2.7, 3.3), (1.5, 1.8, 2), k=0.7)
        s.ell((side * 2.5, 2.8, -0.7), (1.3, 1.6, 1.5), k=0.7)
    s.cap((0, 6.3, 0.4), (0.3, 8.0, 1.5), 0.85, 0.3, k=0.5)
    s.cap((0, 6.9, 2.5), (-0.3, 8.4, 3.9), 0.9, 0.3, k=0.5)
    s.cap((0, 6.3, 4.4), (0.3, 7.3, 5.8), 0.8, 0.3, k=0.5)
    s.path([(0, 3.6, 5), (0.9, 3.1, 6.5), (2.1, 3.6, 7.3), (2.7, 4.8, 7), (2.2, 5.6, 6.3)], [0.85, 0.65, 0.5, 0.4, 0.3], k=0.5)

    def paint(c):
        x, y, z = c.P.T
        C = np.broadcast_to(FUR, (len(y), 3)) * (1 + 0.1 * c.w)[:, None]
        C = mix(C, lighter(FUR, 0.28), sm(0.1, 0.7, -c.up) * (1 - sm(3, 4.4, y)))
        C = mix(C, FUR * 0.55, sm(1.9, 0.6, np.abs(x)) * sm(0.2, 0.7, c.up) * sm(5, 6.2, y))
        C = mix(C, FUR * 0.5, sm(6.9, 7.6, y))
        tail = sm(5.6, 6.4, z) * (1 - sm(5.2, 5.8, y))
        return mix(C, rgb(196, 150, 140), tail * 0.8)

    return s.mesh(tris=380, paint=under(FUR_BODY, paint), ao=0.5)


GNAW_TEETH = [((-0.8, 3.9, -5.6), (-0.9, 2.3, -5.9), 0.6, 0.42), ((0.8, 3.9, -5.6), (0.85, 2.8, -5.85), 0.6, 0.5)]


def gnaw_head():
    """A flat skull with an angry brow, two great ears (one bent and bitten), and buck teeth: one is chipped"""
    s = Sculpt((-4.8, 1.6, -7), (5, 10, 0), vox=0.22, seed=12)
    s.ell((0, 5.0, -3.0), (2.9, 1.9, 2.6))
    s.box((0, 4.4, -4.6), (2.5, 0.95, 1.3), r=0.75, k=0.6)
    for side in (-1, 1):
        s.ball((side * 2.5, 4.4, -3.7), 1.15, k=0.6)
        s.ell((side * 1.6, 5.6, -5.15), (0.98, 0.9, 0.7), k=0.25, cut=True)
    s.path([(-2.9, 6.5, -4.3), (0, 5.9, -5.1), (2.9, 6.5, -4.3)], [0.6, 0.7, 0.6], k=0.4)
    s.ball((0, 5.0, -6.0), 0.6, k=0.3)
    # Ears: the left one stands, the right one hangs
    s.ell((-2.8, 7.7, -2.2), (1.25, 2.1, 0.55), k=0.5, rot=(14, -18, 26))
    s.ell((-2.9, 7.8, -2.55), (0.8, 1.5, 0.4), k=0.2, cut=True, rot=(14, -18, 26))
    s.ell((3.3, 6.9, -2.2), (1.25, 1.9, 0.55), k=0.5, rot=(14, 18, -58))
    s.ell((3.5, 6.95, -2.55), (0.8, 1.3, 0.4), k=0.2, cut=True, rot=(14, 18, -58))
    s.ball((4.9, 8, -2.2), 0.85, k=0.15, cut=True)
    for a, b, ra, rb in GNAW_TEETH:
        s.cap(a, b, ra, rb, k=0.25)

    def paint(c):
        x, y, z = c.P.T
        C = np.broadcast_to(lighter(FUR, 0.08), (len(y), 3)) * (1 + 0.1 * c.w)[:, None]
        C = mix(C, lighter(FUR, 0.16), sm(-4.2, -5.2, z) * (1 - sm(4.9, 5.5, y)))
        C = mix(C, FUR * 0.6, sm(5.9, 6.5, y) * (1 - sm(6.9, 7.2, y)) * sm(-3.6, -4.2, z))
        ear = sm(6.6, 7.2, y) * sm(2, 2.5, np.abs(x)) + sm(3.6, 4, x)
        C = mix(C, FUR * 0.62, np.clip(ear, 0, 1))
        C = mix(C, rgb(206, 130, 124), np.clip(ear, 0, 1) * sm(0.3, 0.7, -c.N[:, 2]) * (1 - sm(0.45, 0.8, c.ao)))
        for side in (-1, 1):
            C = mix(C, rgb(30, 18, 16), near(c.P, (side * 1.6, 5.6, -5.0), (side * 1.6, 5.6, -4.4), 0.75, soft=0.25))
        C = mix(C, rgb(48, 28, 28), near(c.P, (0, 5.0, -6.1), (0, 5.0, -6.3), 0.5, soft=0.2))
        for a, b, ra, rb in GNAW_TEETH:
            C = mix(C, TOOTH, near(c.P, a, b, ra, rb, soft=0.12) * (1 - sm(3.3, 3.6, y)))
        return C

    return s.mesh(tris=420, paint=under(FUR_HEAD, paint), ao=0.55)


GNAW_TUSKS = [((-2.1, 2.9, -5.0), (-2.4, 4.7, -5.5), 0.55, 0.22), ((2.0, 2.9, -5.0), (2.2, 4.0, -5.3), 0.5, 0.25)]


def gnaw_jaw():
    """A scoop of a jaw, pushed forward, with a tusk at each corner"""
    s = Sculpt((-3.4, 1.2, -6.6), (3.4, 5, -0.8), vox=0.2, seed=13)
    s.ell((0, 2.5, -3.5), (2.75, 1.0, 2.5))
    s.ball((0, 2.2, -5.5), 0.95, k=0.6)
    s.ell((0, 3.5, -3.6), (2.1, 0.95, 1.9), k=0.3, cut=True)
    for a, b, ra, rb in GNAW_TUSKS:
        s.cap(a, b, ra, rb, k=0.25)
    for x in (-0.9, 0, 0.9):
        s.ball((x, 3.0, -5.55 + abs(x) * 0.2), 0.38, k=0.12)

    def paint(c):
        x, y, z = c.P.T
        C = np.broadcast_to(FUR * 0.66, (len(y), 3)) * (1 + 0.1 * c.w)[:, None]
        C = mix(C, rgb(120, 44, 48), sm(0.3, 0.8, c.up) * (1 - sm(1.6, 2.2, np.hypot(x, z + 3.6))))
        for a, b, ra, rb in GNAW_TUSKS:
            C = mix(C, TOOTH, near(c.P, a, b, ra, rb, soft=0.2) * sm(2.8, 3.2, y))
        return mix(C, TOOTH, sm(2.95, 3.15, y) * sm(-5.1, -5.4, z) * (1 - sm(1.2, 1.4, np.abs(x))))

    return s.mesh(tris=170, paint=under(FUR_HEAD, paint), ao=0.5)


# Spitcap ------------------------------------------------------------------------------------------------------------


def spit_stem():
    """A stalk like a pear on a foot of roots, with puffed cheeks and a pursed mouth: it is about to spit"""
    s = Sculpt((-5.2, -0.3, -5.2), (5.2, 7.9, 5.2), vox=0.26, seed=15)
    s.ell((0, 1.1, 0), (3.6, 1.5, 3.6))
    for index, long in enumerate((4.7, 3.9, 4.9, 4.1, 4.5)):
        a = index / 5 * 2 * math.pi + 0.5
        s.path([(math.cos(a) * 2, 1.1, math.sin(a) * 2), (math.cos(a) * long * 0.8, 0.8, math.sin(a) * long * 0.8), (math.cos(a + 0.25) * long, 0.25, math.sin(a + 0.25) * long)], [1.0, 0.75, 0.42], k=0.6)
    s.path([(0, 1.5, 0), (0.15, 4, -0.1), (0, 7.4, 0)], [2.95, 2.55, 2.7], k=1)
    for side in (-1, 1):
        s.ball((side * 1.75, 3.9, -1.75), 1.2, k=0.7)
    s.ell((0, 3.35, -2.75), (0.95, 0.85, 0.7), k=0.3)
    s.ball((0, 3.35, -3.5), 0.5, k=0.15, cut=True)
    s.ell((-1.3, 5.25, -2.5), (0.85, 0.9, 0.6), k=0.25, cut=True)
    s.ell((1.2, 5.15, -2.55), (0.68, 0.72, 0.55), k=0.25, cut=True)
    s.cap((-2.1, 6.45, -2.1), (-0.55, 6.0, -2.75), 0.4, k=0.25)
    s.cap((2.0, 6.2, -2.1), (0.6, 5.85, -2.75), 0.36, k=0.25)
    s.cut_below(0)

    def paint(c):
        x, y, z = c.P.T
        C = np.broadcast_to(STEM, (len(y), 3)) * (0.94 + 0.08 * c.w)[:, None]
        C = mix(C, STEM * 0.72, 1 - sm(1.2, 3, y))
        C = mix(C, rgb(132, 104, 80), (1 - sm(0.5, 1.4, y)) * sm(3, 4.4, np.hypot(x, z)))
        for side in (-1, 1):
            C = mix(C, rgb(240, 160, 150), near(c.P, (side * 1.9, 3.9, -2.2), (side * 2, 3.9, -2.4), 0.7, soft=0.6) * 0.75)
        C = mix(C, rgb(110, 44, 60), near(c.P, (0, 3.35, -3.3), (0, 3.35, -3.6), 0.42, soft=0.2))
        C = mix(C, rgb(70, 50, 56), near(c.P, (-1.3, 5.25, -2.4), (-1.3, 5.25, -2), 0.7, soft=0.2))
        C = mix(C, rgb(70, 50, 56), near(c.P, (1.2, 5.15, -2.45), (1.2, 5.15, -2), 0.55, soft=0.2))
        brow = np.maximum(near(c.P, (-2.1, 6.45, -2.1), (-0.55, 6.0, -2.75), 0.36, soft=0.15), near(c.P, (2.0, 6.2, -2.1), (0.6, 5.85, -2.75), 0.32, soft=0.15))
        return mix(C, CAP * 0.7, brow)

    return s.mesh(tris=340, paint=under(STEM, paint), ao=0.5)


SPOTS = [(-4.3, 10.3, -3.1, 1.5), (4.5, 9.5, -2.3, 1.25), (1.7, 11.0, 4.0, 1.6), (-3.2, 10.5, 3.6, 1.0)]
SPOUT = ((0, 10.6, -2.0), (0, 13.3, -3.2))


def spit_cap():
    """A lopsided cap with a brim that waves and hangs on one side, craters that glow, and the spout it aims with"""
    s = Sculpt((-8, 5.6, -8), (8, 14.6, 8), vox=0.3, seed=16)
    s.ell((0, 9.1, 0), (6.4, 3.5, 6.4), rot=(0, 0, -6))
    s.ell((0.4, 10.9, 0.9), (3.9, 2.3, 3.9), k=1.6)
    for index in range(8):
        a = index / 8 * 2 * math.pi + 0.2
        drop = 0.9 * max(0.0, math.cos(a)) + 0.35 * math.sin(a * 3)
        s.ell((math.cos(a) * 5.6, 8.1 - drop, math.sin(a) * 5.6), (2.0, 1.05, 2.0), k=0.9)
    # Hollow underneath, where the gills are
    s.box((0, 3.6, 0), (9, 3.2, 9), r=0.3, k=0.4, cut=True, rot=(0, 0, -6))
    s.ell((0, 6.9, 0), (5.2, 1.5, 5.2), k=0.6, cut=True, rot=(0, 0, -6))
    s.ball((-6.9, 8.2, 2.4), 1.7, k=0.3, cut=True)
    # The spout and its lip
    s.cap(SPOUT[0], SPOUT[1], 2.0, 1.55, k=0.7)
    s.ell(SPOUT[1], (2.0, 0.6, 2.0), k=0.3, rot=(-24, 0, 0))
    s.ball((0, 13.9, -3.5), 1.25, k=0.25, cut=True)
    for x, y, z, r in SPOTS:
        n = np.array([x, (y - 8) * 2.2, z])
        n /= np.linalg.norm(n)
        s.ball((x, y, z), r, k=0.4)
        s.ball(tuple(np.array([x, y, z]) + n * r * 0.75), r * 0.8, k=0.2, cut=True)
    s.lumps(0.1, 2)

    def paint(c):
        x, y, z = c.P.T
        far = np.hypot(x, z)
        C = np.broadcast_to(CAP, (len(y), 3)) * (0.92 + 0.1 * c.w)[:, None]
        C = mix(C, lighter(CAP, 0.3), sm(10.4, 12.4, y) * sm(0.2, 0.8, c.up) * 0.8)
        C = mix(C, CAP * 0.72, sm(5.6, 7, far) * (1 - sm(8.4, 9.4, y)))
        gills = sm(0.25, 0.7, -c.up) * (1 - sm(5.4, 6.3, far))
        C = mix(C, CAP * (0.5 + 0.16 * np.sin(np.arctan2(z, x) * 22))[:, None], gills)
        C = mix(C, CAP * 0.7, near(c.P, (0, 11.6, -2.5), SPOUT[1], 2.0, 1.9, soft=0.4) * sm(-1.2, -2, z))
        C = mix(C, CAP * 0.3, near(c.P, (0, 13.4, -3.3), (0, 14, -3.6), 1.0, soft=0.2))
        for x0, y0, z0, r in SPOTS:
            C = mix(C, CAP * 0.45, near(c.P, (x0, y0, z0), (x0 * 1.1, y0 + 0.3, z0 * 1.1), r * 0.62, soft=0.25))
        return C

    return s.mesh(tris=460, paint=under(CAP, paint), ao=0.5)


# Grumblehide --------------------------------------------------------------------------------------------------------

PLATES = [((0, 13.6, -4.6), (8.4, 7.2, 2.1)), ((0, 12.4, 0), (9.8, 8.4, 2.1)), ((0, 11.2, 4.6), (10, 8.6, 2.1)), ((0, 10.6, 9), (8.2, 7.2, 2))]
PLATE_TILT = 24


def in_plate(P, middle, radii):
    """How far out P is in a plate's egg: 1 on its surface"""
    c, s_ = math.cos(math.radians(PLATE_TILT)), math.sin(math.radians(PLATE_TILT))
    x, y, z = (P - np.array(middle, np.float32)).T
    return np.sqrt((x / radii[0]) ** 2 + ((c * y + s_ * z) / radii[1]) ** 2 + ((-s_ * y + c * z) / radii[2]) ** 2)


def grumble_body():
    """A back like a boulder under four bands of armour that overlap like tiles, heavy shoulders and a club of a tail"""
    s = Sculpt((-10.8, 3, -8.4), (10.8, 22.4, 17.4), vox=0.5, seed=18)
    for middle, radii in PLATES:
        s.ell(middle, radii, k=0.08, rot=(PLATE_TILT, 0, 0))
    s.box((0, 4.6, 3), (13, 6.6, 15), r=0.4, k=0.5, cut=True, rot=(0, 0, 3))
    s.ball((6.4, 18.6, -5.6), 2.4, k=0.3, cut=True)
    s.ell((0, 11.2, 3), (8.8, 7.2, 9.8), k=0.35)
    s.ell((0, 14.4, -2.2), (7.6, 5.4, 5.6), k=0.35)
    for side in (-1, 1):
        s.ell((side * 5.8, 8.6, 8.6), (3.8, 4.8, 4.6), k=1.2)
        s.ell((side * 6.2, 9, -2.8), (3.5, 4.8, 4.2), k=1.2)
    s.path([(0, 10, 12), (1.2, 8.8, 14.4), (2.6, 8.9, 15.7)], [2.3, 1.5, 1.2], k=1)
    s.ball((2.9, 8.9, 15.9), 1.9, k=0.6)
    s.lumps(0.16, 3)

    def paint(c):
        x, y, z = c.P.T
        C = np.broadcast_to(HIDE * 0.85, (len(y), 3)) * (1 + 0.1 * c.w)[:, None]
        C = mix(C, lighter(HIDE, 0.08), sm(0.2, 0.75, -c.up) * (1 - sm(8, 11, y)))
        out = np.min([in_plate(c.P, middle, radii) for middle, radii in PLATES], 0)
        plate = sm(0.95, 0.975, out) * (1 - sm(1.08, 1.14, out)) * sm(10.6, 11.2, y)
        C = mix(C, lighter(HIDE, 0.4) * (0.84 + 0.12 * c.w + 0.14 * sm(0.3, 0.9, c.up))[:, None], plate)
        C = mix(C, HIDE * 0.36, (1 - plate) * sm(11.5, 12.5, y) * sm(0.2, 0.6, c.up))
        return mix(C, HIDE * 0.62, sm(13.6, 14.6, z) * (1 - sm(11, 12, y)))

    return s.mesh(tris=600, paint=under(HIDE_BODY, paint), ao=0.6)


GRUMBLE_HORNS = [
    ([(-4.6, 12, -8.4), (-7.8, 13, -9.8), (-9, 15.2, -11.8), (-8.2, 17.6, -14)], [1.6, 1.4, 1.0, 0.4]),
    ([(4.6, 12, -8.4), (7.7, 13, -9.8), (8.7, 14.6, -11.2)], [1.6, 1.4, 1.2]),
]
GRUMBLE_TUSKS = [((-3.7, 6.4, -13.2), (-4.2, 10.2, -14.5), 1.1, 0.4), ((3.6, 6.4, -13.2), (3.9, 8.6, -14), 1.05, 0.6)]


def grumble_head():
    """A head like a shovel: one brow across both eyes, a jaw pushed forward with tusks, and horns that reach ahead.
    The right horn broke off long ago."""
    s = Sculpt((-10.6, 3, -17), (10.4, 18.6, -2.4), vox=0.4, seed=19)
    s.box((0, 9.8, -8.2), (5.2, 4.0, 3.8), r=2.4, rot=(8, 0, 0))
    s.ell((0, 10, -5.2), (4.7, 4.5, 3), k=1)
    s.box((0, 7.9, -11.5), (4.5, 2.0, 2.6), r=1.5, k=1)
    s.path([(-5.2, 12.5, -10.8), (0, 11.6, -12.3), (5.2, 12.5, -10.8)], [1.35, 1.5, 1.35], k=0.7)
    for side in (-1, 1):
        s.ell((side * 2.9, 10.3, -12.5), (1.6, 1.25, 1.0), k=0.3, cut=True, rot=(0, 0, side * 10))
        s.ball((side * 1.5, 8.7, -14.1), 0.55, k=0.2, cut=True)
        s.ell((side * 5.5, 8.2, -7.2), (0.9, 2.1, 2.1), k=0.5)
    # The jaw and the line of the mouth
    s.box((0, 5.5, -11.2), (4.9, 1.5, 3.0), r=1.2, k=0.5)
    s.box((0, 6.95, -13.4), (4.3, 0.28, 1.7), r=0.15, k=0.25, cut=True)
    for a, b, ra, rb in GRUMBLE_TUSKS:
        s.cap(a, b, ra, rb, k=0.3)
    for points, radii in GRUMBLE_HORNS:
        s.path(points, radii, k=0.6)
    s.box((9.3, 15.6, -12.2), (2.4, 1.1, 2.4), r=0.1, k=0.15, cut=True, rot=(-30, 0, 28))
    s.lumps(0.14, 2.4)

    def paint(c):
        x, y, z = c.P.T
        C = np.broadcast_to(lighter(HIDE, 0.1), (len(y), 3)) * (1 + 0.1 * c.w)[:, None]
        C = mix(C, HIDE * 0.62, 1 - sm(6.6, 7.6, y))
        C = mix(C, HIDE * 0.75, sm(-12.6, -13.6, z) * sm(7.2, 7.6, y) * (1 - sm(9.2, 10, y)))
        C = mix(C, HIDE * 0.7, sm(11.2, 12, y) * sm(-9.6, -10.6, z) * (1 - sm(4.6, 5.4, np.abs(x))))
        C = mix(C, HIDE * 0.25, where(c, (-4.4, 6.7, -15.4), (4.4, 7.2, -11.6), 0.15))
        for side in (-1, 1):
            C = mix(C, rgb(16, 20, 28), near(c.P, (side * 2.9, 10.3, -12.4), (side * 2.9, 10.3, -11.4), 1.2, soft=0.3))
            C = mix(C, rgb(30, 34, 44), near(c.P, (side * 1.5, 8.7, -13.9), (side * 1.5, 8.7, -13.4), 0.45, soft=0.2))
        for points, radii in GRUMBLE_HORNS:
            on = np.max([near(c.P, points[i], points[i + 1], radii[i], radii[i + 1], soft=0.3) for i in range(len(points) - 1)], 0)
            ring = 0.88 + 0.12 * np.sin(y * 3.2 - z * 2)
            C = mix(C, HORN * ring[:, None] * (0.7 + 0.3 * sm(12.6, 15, y))[:, None], on * sm(5.6, 6.4, np.abs(x)))
        C = mix(C, rgb(128, 110, 96), sm(8.2, 8.6, x) * sm(14.2, 14.6, y) * sm(0.2, 0.6, c.up))
        for a, b, ra, rb in GRUMBLE_TUSKS:
            C = mix(C, TOOTH, near(c.P, a, b, ra, rb, soft=0.25) * sm(6.9, 7.4, y))
        return C

    return s.mesh(tris=540, paint=under(HIDE_HEAD, paint), ao=0.55)


MAKERS = {
    "DeepVeinRock": vein_rock,
    "DeepOreLump": ore_lump,
    "DeepCrystal": crystal,
    "DeepLiftFrame": lift_frame,
    "DeepLiftDeck": lift_deck,
    "DeepGnawBody": gnaw_body,
    "DeepGnawHead": gnaw_head,
    "DeepGnawJaw": gnaw_jaw,
    "DeepSpitStem": spit_stem,
    "DeepSpitCap": spit_cap,
    "DeepGrumbleBody": grumble_body,
    "DeepGrumbleHead": grumble_head,
}


def tinted(mesh, tint):
    """As the game shows it"""
    return mesh.tinted(lambda V, N, C: C * np.asarray(tint, np.float32))


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else None
    names = sys.argv[2:] or list(MAKERS)
    made, total = {}, 0
    for name in names:
        made[name] = MAKERS[name]()
        export(name, made[name])
        total += len(made[name].T)
    print(f"{len(made)} sculptures, {total} triangles")
    if out:
        views = {"front": (0.15, 0.25, -1), "side": (0.8, 0.4, -1)}
        rock = rgb(120, 132, 110)
        groups = {
            "gnawling": [("DeepGnawBody", FUR_BODY), ("DeepGnawHead", FUR_HEAD), ("DeepGnawJaw", FUR_HEAD)],
            "spitcap": [("DeepSpitStem", STEM), ("DeepSpitCap", CAP)],
            "grumblehide": [("DeepGrumbleBody", HIDE_BODY), ("DeepGrumbleHead", HIDE_HEAD)],
            "lift": [("DeepLiftFrame", (1, 1, 1)), ("DeepLiftDeck", (1, 1, 1))],
        }
        for group, parts in groups.items():
            if all(name in made for name, _ in parts):
                meshes = [tinted(made[name], tint) for name, tint in parts]
                for view, eye in views.items():
                    look(f"{out}/{group}_{view}.png", *meshes, eye=eye, size=800)
        if all(name in made for name in ("DeepVeinRock", "DeepOreLump", "DeepCrystal")):
            heap = tinted(made["DeepVeinRock"], lighter(rock, 0.2))
            ore = tinted(made["DeepOreLump"], rgb(226, 128, 74))
            gem = tinted(made["DeepCrystal"], rgb(178, 120, 255))
            row = [heap.moved((-13, 0, 0)), ore.moved((-14, 6, -3.4), rot=(-70, 0, 20)), ore.moved((-11, 3.6, -3.9), rot=(-80, 40, 0), scale=0.9)]
            row += [heap, gem.moved((0, 6.6, -2), rot=(-35, 20, 0), scale=0.9), gem.moved((2.6, 3.4, -3.4), rot=(-60, -50, 0), scale=0.6)]
            row += [ore.moved((10, 0, 0), scale=2), gem.moved((20, 0, 0))]
            for view, eye in views.items():
                look(f"{out}/veins_{view}.png", *row, eye=eye, size=900)
