"""Amber Tunnels, level 2 of the Deep: the Pilferling, the Drillsnout, Foreman Clank, and what stands in the old mine.

    python3 art/deep/amber.py            (from the town folder; writes src/shared/Meshes/Amber*.luau)
    python3 art/deep/amber.py /tmp/amber (also pictures, to see what one is making)

The creatures are sculpted where they stand in the game: feet on y = 0, looking towards -Z, so their parts are placed at
(0, 0, 0). Limbs, tools and things are sculpted around their own pivot. Creatures are painted darker by GREY and the game
gives them the Color GREY, so that they can still flash white when hit. What the game tints is painted pale.
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import numpy as np
from sculpt import Sculpt, export, look, mix, rgb, sm, turn, where

os.environ["SCULPT_SOURCE"] = "art/deep/amber.py"
GREY = 200 / 255
PALE = rgb(236, 232, 224)
WOOD, IRON, BRASS = rgb(150, 104, 62), rgb(104, 110, 124), rgb(222, 170, 78)
AMBER, HONEY, RESIN, SOOT = rgb(255, 176, 64), rgb(255, 214, 120), rgb(206, 112, 30), rgb(44, 36, 34)


def lit(C, c, by=1.0):
    """What looks up is lighter, what looks down darker: the toy look. `by` 1/GREY for creatures."""
    return C * ((0.84 + 0.2 * np.clip(c.up, -1, 1)) * (1 + 0.05 * c.w) * by)[:, None]


def flat(color, n):
    return np.broadcast_to(np.asarray(color, np.float32), (n, 3)).copy()


def inside(c, middle, radii, soft=0.12, rot=None):
    """1 inside an egg, 0 outside"""
    local = c.P - np.array(middle)
    if rot is not None:
        local = local @ turn(rot)
    q = np.sqrt(((local / np.array(radii)) ** 2).sum(1))
    return 1 - sm(1 - soft, 1 + soft, q)


def grain(c, color, along=1, fine=1.3):
    """Wood: streaks along an axis, darker ends"""
    a, b = [i for i in range(3) if i != along]
    streak = np.sin(c.P[:, a] * fine * 2.1 + np.sin(c.P[:, along] * 0.35) * 1.5) * np.sin(c.P[:, b] * fine * 1.7 + 1)
    return flat(color, len(c.P)) * (1 + 0.1 * streak + 0.06 * c.w)[:, None]


# The Pilferling ------------------------------------------------------------------------------------------------------
SKIN, SACK = rgb(96, 120, 92), rgb(196, 156, 100)


def pilfer_body():
    """A small belly, and on its back a sack bigger than itself, lumpy with what it took"""
    s = Sculpt((-4.2, 1, -2.8), (4.4, 10.4, 7), vox=0.26, seed=3)
    s.ell((0, 4.2, 0.3), (2.3, 2.6, 2.2))
    s.ell((0.3, 5.5, 3.5), (3.1, 3.3, 2.7), k=0.5, rot=(0, 0, 8))
    for at, size in (((-1.9, 4.3, 4.7), 1.5), ((2.1, 6.3, 4.5), 1.4), ((0.6, 3.5, 5.0), 1.3), ((-1.2, 7.0, 4.9), 1.2)):
        s.ball(at, size, k=0.9)
    # Tied at the top, the cloth flares out above the rope
    s.cap((0.4, 8.2, 3.6), (0.7, 9.0, 3.5), 1.5, 0.8, k=0.6)
    s.cap((0.7, 9.0, 3.5), (1.0, 9.7, 3.3), 0.8, 1.15, k=0.3)
    s.ell((0.7, 8.95, 3.5), (1.25, 0.34, 1.25), k=0.15)
    # The strap over its belly
    s.box((0, 5.3, 0.5), (2.5, 0.42, 2.45), r=0.4, k=0.15, rot=(0, 0, -6))

    def paint(c):
        n = len(c.P)
        x, y, z = c.P.T
        C = mix(flat(SKIN, n), SKIN * 1.45, sm(0.1, 0.8, -c.N[:, 2]) * sm(5.0, 2.8, y))
        torso = inside(c, (0, 4.2, 0.3), (2.45, 2.75, 2.35))
        cloth = flat(SACK, n) * (1 + 0.1 * np.sin(y * 5 + x * 2) * np.sin(x * 4.4 - z * 3))[:, None]
        # A patch, sewn on crooked
        cloth = mix(cloth, rgb(150, 90, 70), where(c, (-3.4, 4.6, 3.4), (-0.8, 6.6, 7), 0.25))
        cloth = mix(cloth, SACK * 0.62, sm(8.2, 8.7, y) * (1 - sm(9.1, 9.4, y)))
        C = mix(cloth, C, torso)
        strap = sm(0.35, 0.25, np.abs(y - 5.3 + x * 0.105)) * sm(1.4, 1.0, z)
        C = mix(C, SACK * 0.5, strap)
        return lit(C, c, 1 / GREY)

    return s.mesh(tris=430, paint=paint)


def pilfer_head():
    """Too big for it: ears like sails (one bent), a long nose, and a miner's cap that slips over one eye"""
    s = Sculpt((-6, 5, -6.2), (6, 11.4, 2), vox=0.24, seed=4)
    s.ell((0, 7.5, -1.4), (2.5, 2.1, 2.3))
    s.ell((0, 6.8, -3.0), (1.9, 1.0, 1.2), k=0.7)
    s.cap((0, 7.2, -3.4), (0.25, 6.9, -5.0), 0.75, 0.5, k=0.5)
    s.ball((0.3, 6.85, -5.1), 0.72, k=0.3)
    # Ears: the right one stands, the left one hangs and has a bite out of it
    s.ell((3.7, 8.5, -0.7), (2.2, 1.25, 0.5), k=0.5, rot=(0, -18, 28))
    s.ell((-3.6, 7.3, -0.7), (2.2, 1.2, 0.5), k=0.5, rot=(0, 18, 14))
    s.ball((-5.2, 6.3, -0.9), 0.8, cut=True, k=0.2)
    for side in (-1, 1):
        s.ball((side * 1.2, 7.8, -3.5), 0.86, cut=True, k=0.25)
    # The grin
    s.path([(-1.7, 6.75, -3.5), (-0.8, 6.3, -4.05), (0.6, 6.25, -4.1), (1.7, 6.8, -3.5)], 0.3, cut=True, k=0.15)
    # The cap, with a peak and a candle stuck on with wax
    s.ell((0.3, 9.1, -1.0), (2.85, 1.35, 2.65), k=0.25, rot=(-8, 0, -9))
    s.ell((0.5, 8.85, -3.5), (2.3, 0.4, 1.7), k=0.3, rot=(-14, 0, -9))
    s.cap((0.1, 10.0, -2.4), (0.1, 10.8, -2.4), 0.62, 0.5, k=0.5)

    def paint(c):
        n = len(c.P)
        x, y, z = c.P.T
        C = flat(SKIN * 1.12, n)
        C = mix(C, SKIN * 1.5, inside(c, (0.2, 6.9, -4.6), (1.0, 0.9, 1.4), 0.3))
        ear = sm(2.7, 3.3, np.abs(x)) * sm(-0.3, -0.9, c.N[:, 2])
        C = mix(C, rgb(190, 130, 110), ear * 0.8)
        for side in (-1, 1):
            C = mix(C, SOOT, inside(c, (side * 1.2, 7.8, -3.5), (0.95, 0.95, 0.95), 0.2))
        C = mix(C, SOOT, sm(0.42, 0.3, np.abs(y - 6.5 - 0.17 * x * x + 0.02)) * sm(-3.2, -3.5, z) * sm(1.9, 1.6, np.abs(x)))
        cap = np.maximum(inside(c, (0.3, 9.1, -1.0), (3.0, 1.5, 2.8), 0.05, (-8, 0, -9)) * sm(8.35, 8.6, y - 0.15 * x + 0.14 * (z + 1.1)), inside(c, (0.5, 8.85, -3.5), (2.45, 0.62, 1.85), 0.08, (-14, 0, -9)))
        hat = mix(flat(rgb(124, 78, 60), n), rgb(160, 110, 76), sm(-2.6, -3.6, z))
        C = mix(C, hat, cap)
        C = mix(C, rgb(240, 232, 205), sm(0.9, 0.7, np.hypot(x - 0.1, z + 2.4)) * sm(10.0, 10.25, y))
        return lit(C, c, 1 / GREY)

    return s.mesh(tris=470, paint=paint)


def limb():
    """A leg or an arm for all three: a ball joint (the pivot), a shank, a cuff and a blunt foot towards the front.
    4 high; painted pale, the game tints it."""
    s = Sculpt((-1.6, -4.2, -2.8), (1.6, 1.1, 1.5), vox=0.2, seed=5)
    s.ball((0, 0, 0), 1.0)
    s.cap((0, -0.4, 0), (0, -2.7, 0.1), 0.72, 0.95, k=0.4)
    s.ell((0, -2.5, 0.1), (1.18, 0.34, 1.18), k=0.12)
    s.ell((0, -3.3, -0.65), (1.2, 0.8, 1.8), k=0.4)
    s.cut_below(-4)

    def paint(c):
        y = c.P[:, 1]
        C = flat(PALE, len(y))
        C = mix(C, PALE * 0.6, sm(0.3, 0.16, np.abs(y + 2.5)))
        C = mix(C, PALE * 0.74, sm(-2.9, -3.1, y))
        C = mix(C, PALE * 0.82, sm(-0.5, 0.2, y) * 0.6)
        return lit(C, c)

    return s.mesh(tris=170, paint=paint)


def glow(at, size, color):
    """A plain glowing ball, for the pictures only: the game puts Neon pieces there"""
    s = Sculpt(np.array(at) - size, np.array(at) + size, vox=size / 5)
    s.ball(at, size / 2)
    return s.mesh(tris=60, paint=lambda c: flat(color, len(c.P)), ao=0)


def tint(mesh, color, by=1.0):
    return mesh.tinted(lambda V, N, C: C * np.asarray(color) * by)


def pilferling(made):
    leg = tint(made["AmberLimb"], SKIN * 0.65)
    arm = tint(made["AmberLimb"], SKIN)
    return [
        tint(made["AmberPilferBody"], (GREY,) * 3),
        tint(made["AmberPilferHead"], (GREY,) * 3),
        leg.moved((-1.4, 2.5, 0.1), scale=0.62),
        leg.moved((1.4, 2.5, 0.1), scale=0.62),
        arm.moved((-2.7, 5.4, -0.4), rot=(42, 0, -12), scale=0.7),
        arm.moved((2.7, 5.4, -0.4), rot=(42, 0, 12), scale=0.7),
        glow((-1.2, 7.8, -3.4), 1.4, HONEY),
        glow((1.2, 7.8, -3.4), 1.4, HONEY),
        glow((0.1, 11.2, -2.4), 1.1, HONEY),
        glow((1.3, 10.0, 3.1), 1.5, AMBER),
    ]


# The Drillsnout ------------------------------------------------------------------------------------------------------
HIDE = rgb(150, 104, 78)
STEEL = rgb(178, 184, 198)


def drill_body():
    """A fat burrower in bands of hide like an armadillo, with lumps of amber grown along its back and a crooked tail"""
    s = Sculpt((-6, 0.4, -5), (6.4, 11.4, 11.4), vox=0.34, seed=6)
    s.ell((0, 4.6, 2.4), (5, 4, 6.5))
    s.ell((0, 6.0, 2.8), (4.1, 3.3, 5.2), k=1.2)
    for z in (-1.2, 1.5, 4.2, 6.6):
        f = max(0.3, 1 - ((z - 2.6) / 6.6) ** 2) ** 0.5
        s.ell((0, 5.0, z), (5.15 * f, 4.5 * f, 0.55), k=0.5)
    for at, r, rot in (((-0.2, 8.5, 0.3), (2.3, 1.7, 1.5), (30, 0, 6)), ((0.5, 8.9, 3.5), (2.0, 1.8, 1.5), (-4, 0, 14)), ((-0.4, 7.9, 6.5), (1.6, 1.4, 1.3), (-30, 0, -10))):
        s.ell(at, r, k=0.25, rot=rot)
        s.ball((at[0] + r[0] * 0.55, at[1] + 0.3, at[2] + 0.5), r[1] * 0.55, k=0.3)
    s.path([(0, 4.2, 8.4), (1.0, 4.6, 9.9), (2.4, 5.8, 10.4), (2.6, 7.0, 9.8)], [1.3, 1.0, 0.7, 0.45], k=0.5)
    s.cut_below(0.7)

    def paint(c):
        n = len(c.P)
        x, y, z = c.P.T
        C = flat(HIDE, n) * (1 + 0.16 * np.sin((z + 0.15) * 2.33 + 0.5))[:, None]
        C = mix(C, HIDE * 1.4, sm(0.2, 0.75, -c.up) + sm(3.2, 1.6, y) * 0.6)
        plate = sm(7.35, 7.8, y + 0.26 * np.abs(z - 3.4)) * sm(3.2, 2.8, np.abs(x))
        gem = mix(flat(RESIN, n), AMBER * 1.1, sm(-0.3, 0.8, c.up + c.w * 0.4))
        C = mix(C, gem, plate)
        return lit(C, c, 1 / GREY)

    return s.mesh(tris=460, paint=paint)


def drill_head():
    """Heavy brows over small eyes, round ears, and a brass collar that holds the drill"""
    s = Sculpt((-4.8, 0.8, -8), (4.8, 9.2, 0), vox=0.26, seed=7)
    s.ell((0, 4.6, -4.2), (3.8, 3.2, 3.2))
    s.cap((0, 4.4, -5.2), (0, 4.2, -7.0), 3.0, 2.55, k=0.6)
    s.ell((0, 4.2, -7.0), (3.0, 3.0, 0.6), k=0.15)
    for side in (-1, 1):
        s.cap((side * 3.4, 7.0, -5.2), (side * 1.0, 6.3 + (side > 0) * 0.5, -6.5), 0.9, 0.75, k=0.4)
        s.ball((side * 2.6, 6.0, -6.3), 0.8, cut=True, k=0.2)
        s.ell((side * 3.1, 7.6, -2.9), (1.1, 1.1, 0.6), k=0.4, rot=(0, side * -30, 0))
        s.ball((side * 2.9, 3.0, -5.4), 1.15, k=0.6)
    s.cut_below(1.2)

    def paint(c):
        n = len(c.P)
        x, y, z = c.P.T
        C = flat(HIDE * 1.1, n)
        C = mix(C, HIDE * 1.45, sm(4.0, 2.2, y))
        C = mix(C, HIDE * 0.6, sm(6.3, 6.8, y + 0.25 * np.abs(x) * 0) * sm(-4.6, -5.2, z) * sm(0.6, 0.9, np.abs(x)))
        for side in (-1, 1):
            C = mix(C, SOOT, inside(c, (side * 2.6, 6.0, -6.3), (0.9, 0.9, 0.9), 0.25))
            C = mix(C, rgb(214, 150, 130), inside(c, (side * 3.25, 7.6, -3.3), (0.7, 0.7, 0.5), 0.3))
        C = mix(C, BRASS, sm(-6.35, -6.6, z))
        return lit(C, c, 1 / GREY)

    return s.mesh(tris=420, paint=paint)


def drill():
    """The drill: a cone with a thread wound around it. It turns around the line x = 0, y = 4.2"""
    s = Sculpt((-3, 1.2, -14), (3, 7.2, -6.4), vox=0.2, seed=8)
    s.cap((0, 4.2, -7.2), (0, 4.2, -13.3), 2.2, 0.3)
    turns, steps = 2.6, 46
    last = None
    for i in range(steps + 1):
        t = i / steps
        a = t * turns * 2 * np.pi
        r = 2.25 * (1 - t) + 0.25
        here = (np.cos(a) * r, 4.2 + np.sin(a) * r, -7.3 - t * 6.0)
        if last is not None:
            s.cap(last, here, 0.62 * (1 - lt) + 0.2, 0.62 * (1 - t) + 0.2, k=0.3)
        last, lt = here, t
    s.d[:, :, s.ax[2] > -6.9] = 1

    def paint(c):
        x, y, z = c.P.T
        far = np.hypot(x, y - 4.2)
        cone = 2.2 + (z + 7.2) / 6.1 * 1.9
        C = mix(flat(STEEL * 0.55, len(x)), STEEL * 1.15, sm(0.0, 0.45, far - cone))
        C = mix(C, rgb(255, 196, 110), sm(-12.2, -13.4, z) * 0.6)
        return lit(C, c, 1 / GREY)

    return s.mesh(tris=300, paint=paint, ao=0.4)


def claw():
    """A digging paw: the pivot is the shoulder, three blunt claws point to the front. Real colours."""
    s = Sculpt((-2.6, -2.6, -6.4), (2.6, 1.4, 1.4), vox=0.2, seed=9)
    s.ball((0, 0, 0), 1.25)
    s.cap((0, 0, 0), (0, -0.8, -2.4), 1.15, 1.3, k=0.4)
    s.ell((0, -1.2, -3.3), (2.0, 0.85, 1.7), k=0.5)
    for x in (-1.3, 0, 1.3):
        s.cap((x, -1.2, -4.2), (x * 1.3, -1.75, -6.0 + abs(x) * 0.35), 0.68, 0.3, k=0.25)
    s.cut_below(-2.3)

    def paint(c):
        z = c.P[:, 2]
        C = mix(flat(HIDE * 0.66, len(z)), HIDE * 0.9, sm(-1.5, 0.5, z))
        C = mix(C, rgb(255, 222, 150), sm(-4.3, -4.8, z + 0.12 * np.abs(c.P[:, 0])))
        return lit(C, c, 1 / GREY)

    return s.mesh(tris=210, paint=paint)


def drillsnout(made):
    g = (GREY,) * 3
    leg = tint(made["AmberLimb"], HIDE * 0.65)
    paw = tint(made["AmberClaw"], g)
    return [
        tint(made["AmberDrillBody"], g),
        tint(made["AmberDrillHead"], g),
        tint(made["AmberDrill"], g),
        paw.moved((-5.0, 2.6, -1.2), rot=(0, 24, 0)),
        paw.moved((5.0, 2.6, -1.2), rot=(0, -24, 0)),
        leg.moved((-4.3, 3.0, 6.2), rot=(0, 20, 0), scale=0.75),
        leg.moved((4.3, 3.0, 6.2), rot=(0, -20, 0), scale=0.75),
        glow((-2.6, 6.0, -6.2), 1.3, AMBER),
        glow((2.6, 6.0, -6.2), 1.3, AMBER),
        glow((0, 4.2, -13.5), 0.9, AMBER),
    ]


# Foreman Clank ---------------------------------------------------------------------------------------------------------
PLATE = rgb(122, 108, 100)
DARK = rgb(70, 62, 62)


def torus(s, c, R, r, flat_=1.0, k=0.3, cut=False):
    """A ring lying flat around the Y axis at c; flat_ < 1 squashes it"""
    q, (X, Y, Z) = s._part(np.array(c) - (R + r), np.array(c) + (R + r), k + 2 * s.vox)
    e = np.sqrt((np.sqrt((X - c[0]) ** 2 + (Z - c[2]) ** 2) - R) ** 2 + ((Y - c[1]) / flat_) ** 2) - r
    s._join(q, (e * min(1, flat_)).astype(np.float32), k, cut)


def clank_body():
    """A pot-bellied boiler with a grate that grins, a timber yoke for shoulders, a dented chimney and a gauge"""
    s = Sculpt((-13, 8.2, -10.4), (13, 36.6, 10.6), vox=0.42, seed=10)
    s.cap((0, 14.4, 0.6), (0, 21.2, 0.6), 8.7, 8.0, k=0.5)
    s.ell((0, 10.6, 0.6), (6.6, 2.4, 5.2), k=0.8)
    for y, r in ((22.4, 8.35), (12.2, 8.3)):
        torus(s, (0, y, 0.6), r, 0.75, 0.9, k=0.15)
    # The yoke: a pit prop across its shoulders, and the neck
    s.box((0, 26.0, 1.2), (13.0, 1.8, 2.4), r=0.8, rot=(0, 0, -3), k=0.4)
    s.cap((0, 24.4, -0.8), (0, 26.4, -1.4), 3.9, 3.4, k=0.6)
    # The fire door: a thick frame, the hole, bars for teeth
    s.ell((0, 16.4, -7.5), (5.2, 4.5, 1.7), k=0.4)
    s.ell((0, 16.4, -8.6), (4.1, 3.3, 2.5), cut=True, k=0.3)
    for x in (-2.1, 0, 2.1):
        s.cap((x, 12.9, -8.3), (x * 1.08, 19.9, -8.3), 0.62, 0.62, k=0.2)
    # Chimney with a kink, and a pipe down its right side to the gauge on its chest
    s.path([(5, 23.5, 5), (5.4, 29.2, 5.5), (6.9, 33.6, 5.2)], [2.5, 2.1, 2.3], k=0.6)
    torus(s, (7.15, 34.3, 5.15), 2.3, 0.75, 0.8, k=0.25)
    s.ball((7.3, 35.4, 5.1), 1.9, cut=True, k=0.2)
    s.path([(8.2, 13.4, -2.6), (9.6, 16.5, -1.6), (9.3, 20.4, -1.8), (7.2, 23.0, -3.2), (5.4, 21.6, -6.0)], 0.85, k=0.3)
    s.ell((-4.7, 21.4, -6.5), (2.0, 2.0, 1.0), k=0.3, rot=(-18, 28, 0))
    s.ell((5.2, 21.3, -6.3), (1.2, 1.2, 0.9), k=0.3, rot=(-18, -28, 0))

    def paint(c):
        n = len(c.P)
        x, y, z = c.P.T
        around = np.arctan2(x, -(z - 0.6))
        C = flat(PLATE, n) * (1 + 0.07 * np.sign(np.sin(around * 4 + 0.4)) + 0.05 * c.w)[:, None]
        # Seams and soot
        C = C * (1 - 0.28 * sm(0.12, 0.03, np.abs(np.sin(around * 4 + 0.4))) * sm(8.0, 8.4, np.hypot(x, z - 0.6)))[:, None]
        C = mix(C, PLATE * 0.6, sm(13.5, 10.5, y) * 0.7)
        for band in (22.4, 12.2):
            C = mix(C, BRASS, sm(0.95, 0.7, np.abs(y - band)) * sm(7.9, 8.2, np.hypot(x, z - 0.6)))
        C = mix(C, DARK, sm(10.9, 10.4, y))
        yoke = where(c, (-14, 24.4, -1.3), (14, 28.6, 3.9), 0.15) * sm(24.35, 24.6, y + 0.052 * x) * (1 - inside(c, (0, 25.4, -1.1), (3.7, 2.4, 3.6), 0.08)) * (1 - sm(3.0, 3.6, z) * sm(2.4, 3.0, x) * sm(7.6, 7.0, x))
        C = mix(C, grain(c, WOOD, 0, 1.6), yoke)
        C = mix(C, IRON * 0.8, yoke * sm(10.9, 11.2, np.abs(x)))
        neck = inside(c, (0, 25.6, -1.1), (3.6, 2.2, 3.5), 0.08) * sm(24.3, 24.7, y)
        C = mix(C, BRASS * 0.8, neck)
        frame = inside(c, (0, 16.4, -7.5), (5.5, 4.8, 2.3), 0.06) * sm(-7.2, -7.6, z)
        C = mix(C, DARK * 1.15, frame)
        C = mix(C, SOOT * 0.6, inside(c, (0, 16.4, -8.0), (4.0, 3.2, 1.7), 0.12) * sm(-8.0, -7.7, z))
        C = mix(C, rgb(255, 150, 60), inside(c, (0, 16.4, -8.2), (4.2, 3.4, 1.2), 0.3) * sm(-7.95, -8.15, z) * 0.35)
        chimney = sm(26.0, 26.6, y) * sm(1.6, 2.4, x) * sm(2.4, 3.0, z)
        C = mix(C, DARK, chimney)
        C = mix(C, SOOT, sm(32.6, 34.6, y) * chimney)
        pipe = sm(1.25, 0.95, np.abs(np.hypot(x - 8.6, z + 2.0) - 0.4)) * where(c, (6.6, 12.6, -4.4), (10.6, 23.9, -0.4), 0.2) * sm(8.75, 9.0, np.hypot(x, z - 0.6))
        C = mix(C, BRASS, np.maximum(pipe, where(c, (4.2, 20.0, -8), (8.4, 24.2, -4.4), 0.2) * sm(8.75, 9.0, np.hypot(x, z - 0.6) + 0.35 * (y > 22.9))))
        dial = inside(c, (-4.7, 21.4, -6.5), (2.1, 2.1, 1.3), 0.08, (-18, 28, 0)) * sm(8.5, 8.8, np.hypot(x, z - 0.6))
        C = mix(C, BRASS, dial)
        face = inside(c, (-5.0, 21.6, -7.2), (1.45, 1.45, 1.0), 0.1)
        C = mix(C, rgb(240, 234, 214), face)
        C = mix(C, rgb(200, 50, 40), face * sm(0.3, 0.15, np.abs((y - 21.6) - (x + 5.0) * 0.8)) * sm(-5.2, -4.9, x))
        return lit(C, c, 1 / GREY)

    return s.mesh(tris=1150, paint=paint)


def clank_head():
    """A mine lantern for a head under a dented tin hat: one eye large with a brass rim, one small"""
    s = Sculpt((-7, 25.4, -9.4), (7, 37.2, 5), vox=0.32, seed=11)
    s.box((0, 29.3, -1.6), (3.6, 3.1, 3.4), r=1.3)
    s.ell((0, 26.5, -1.6), (4.3, 0.7, 4.0), k=0.3)
    # Hat: a dome, a brim that reaches forward, a crest, and the dent of a rock that fell
    s.ell((0.2, 33.1, -1.4), (5.3, 3.0, 5.1), k=0.4, rot=(2, 0, -6))
    s.ell((0.2, 32.3, -1.9), (6.0, 0.6, 6.0), k=0.4, rot=(5, 0, -6))
    s.cap((0.5, 35.6, -4.4), (0.5, 35.7, 1.6), 0.8, 0.8, k=0.6)
    s.ball((4.2, 36.0, -1.0), 2.1, cut=True, k=0.5)
    # Eyes
    s.ell((-1.75, 30.0, -5.0), (1.95, 1.95, 0.8), k=0.25)
    s.ball((-1.75, 30.0, -5.7), 1.35, cut=True, k=0.15)
    s.ell((1.95, 29.8, -5.0), (1.35, 1.35, 0.7), k=0.25)
    s.ball((1.95, 29.8, -5.55), 0.95, cut=True, k=0.15)
    # A walrus moustache of wire wool, one side longer
    s.path([(0, 28.2, -5.3), (-1.9, 27.9, -5.6), (-3.7, 26.6, -5.2), (-4.3, 25.9, -4.9)], [1.0, 0.95, 0.6, 0.35], k=0.4)
    s.path([(0, 28.2, -5.3), (1.9, 27.9, -5.6), (3.5, 27.0, -5.2)], [1.0, 0.95, 0.45], k=0.4)
    # The lamp on the hat
    s.cap((-1.2, 33.9, -5.2), (-1.2, 33.8, -6.6), 1.25, 1.45, k=0.3)
    s.ball((-1.2, 33.75, -7.0), 1.0, cut=True, k=0.15)

    def paint(c):
        n = len(c.P)
        x, y, z = c.P.T
        C = flat(PLATE * 1.05, n)
        C = mix(C, DARK, sm(27.1, 26.9, y))
        slope = y + 0.105 * x + 0.09 * (z + 1.9)
        hat = sm(31.55, 31.8, slope) * (1 - inside(c, (0, 29.3, -1.6), (4.2, 2.2, 4.0), 0.05))
        tin = flat(BRASS, n) * (1 + 0.1 * np.sin(np.arctan2(x - 0.2, z + 1.4) * 6))[:, None]
        tin = mix(tin, BRASS * 0.68, sm(32.6, 32.9, slope) * sm(33.6, 33.3, slope))
        tin = mix(tin, BRASS * 0.62, inside(c, (4.2, 36.0, -1.0), (2.5, 2.5, 2.5), 0.2))
        C = mix(C, tin, hat)
        for at, r in (((-1.75, 30.0, -5.0), 2.1), ((1.95, 29.8, -5.0), 1.5)):
            C = mix(C, BRASS, inside(c, at, (r, r, 1.1), 0.06) * sm(-4.75, -4.95, z))
            C = mix(C, SOOT, inside(c, (at[0], at[1], at[2] - 0.3), (r * 0.66, r * 0.66, 1.4), 0.1))
        C = mix(C, IRON, inside(c, (-1.2, 33.85, -6.1), (1.7, 1.7, 1.3), 0.1) * sm(-5.0, -5.3, z))
        C = mix(C, SOOT, inside(c, (-1.2, 33.75, -6.8), (0.95, 0.95, 0.9), 0.1))
        tash = sm(28.75, 28.5, y - 0.28 * np.abs(x) * 0) * sm(-4.85, -5.1, z + 0.12 * np.abs(x)) * sm(26.9, 27.2, y + 0.5 * np.maximum(np.abs(x) - 2.2, 0))
        tash = np.maximum(tash, sm(-4.3, -4.6, z) * sm(27.4, 27.0, y) * sm(2.4, 2.9, np.abs(x)))
        C = mix(C, rgb(226, 222, 214) * (1 + 0.1 * np.sin(x * 5))[:, None], tash)
        return lit(C, c, 1 / GREY)

    return s.mesh(tris=600, paint=paint)


def wheel():
    """A cart wheel lying flat (its axle is Y), 11 across: a rim with a flange, a hub and five spokes, one of them snapped"""
    s = Sculpt((-6, -1.5, -6), (6, 1.5, 6), vox=0.22, seed=12)
    torus(s, (0, 0, 0), 4.5, 1.0, 0.85)
    torus(s, (0, -0.55, 0), 5.05, 0.5, 0.9, k=0.3)
    s.ell((0, 0, 0), (1.7, 1.25, 1.7), k=0.3)
    for i in range(5):
        a = i / 5 * 2 * np.pi + 0.3
        far = 4.4 if i != 3 else 2.5
        s.cap((0, 0, 0), (np.cos(a) * far, 0, np.sin(a) * far), 0.66, 0.55, k=0.35)

    def paint(c):
        x, y, z = c.P.T
        far = np.hypot(x, z)
        C = flat(PALE * 0.82, len(x))
        C = mix(C, PALE, sm(4.9, 5.4, far) + sm(1.7, 1.3, far))
        C = mix(C, PALE * 0.6, sm(1.9, 2.2, far) * sm(3.6, 3.3, far) * 0.6)
        return lit(C, c)

    return s.mesh(tris=230, paint=paint)


def pick():
    """A pickaxe standing on the end of its handle (the pivot), 13 high, its head 12 across X. Real colours."""
    s = Sculpt((-6.6, -0.4, -1.4), (6.6, 14.4, 1.4), vox=0.2, seed=13)
    s.cap((0, 0.3, 0), (0, 12.4, 0), 0.62, 0.5)
    s.ball((0, 0.4, 0), 0.8, k=0.3)
    s.path([(-6.1, 10.3, 0), (-3.5, 12.2, 0), (0, 12.9, 0), (3.5, 12.2, 0), (6.1, 10.3, 0)], [0.36, 0.8, 1.1, 0.8, 0.36], k=0.3)
    s.ell((0, 12.8, 0), (1.3, 1.25, 1.05), k=0.3)

    def paint(c):
        y = c.P[:, 1]
        C = mix(grain(c, WOOD * 1.1, 1, 3), IRON * 1.1, sm(11.2, 11.5, y + 0.3 * np.abs(c.P[:, 0])))
        C = mix(C, rgb(200, 206, 220), sm(4.6, 6.0, np.abs(c.P[:, 0])))
        return lit(C, c, 1 / GREY)

    return s.mesh(tris=300, paint=paint)


def foreman(made):
    g = (GREY,) * 3
    iron = rgb(64, 58, 60)
    out = [tint(made["AmberClankBody"], g), tint(made["AmberClankHead"], g)]
    for side in (-1, 1):
        out.append(tint(made["AmberLimb"], iron).moved((side * 4.7, 10.5, 0.6), rot=(0, side * -8, 0), scale=2.6))
        out.append(tint(made["AmberLimb"], PLATE * 0.85).moved((side * 11.8, 23.4, 0), rot=(0, side * -6, side * 5), scale=2.8))
    out.append(tint(made["AmberPick"], g).moved((-13.2, 5.0, -3.4), rot=(-12, 0, 5), scale=1.5))
    out.append(tint(made["AmberWheel"], IRON).moved((13.4, 10.6, -4.4), rot=(84, 0, 0), scale=1.05))
    out += [glow((-1.75, 30.0, -5.2), 2.3, HONEY), glow((1.95, 29.8, -5.2), 1.6, HONEY), glow((-1.2, 33.75, -6.8), 1.5, HONEY)]
    out.append(glow((13.4, 10.6, -5.2), 2.6, AMBER))
    s = Sculpt((-5, 12, -9), (5, 21, -5), vox=0.3)
    s.ell((0, 16.4, -7.0), (3.8, 3.0, 1.3))
    out.append(s.mesh(tris=100, paint=lambda c: flat(rgb(255, 150, 60), len(c.P)), ao=0))
    return out


# What stands in the mine ---------------------------------------------------------------------------------------------
ROCK = rgb(150, 112, 78)


def cut_above(s, y):
    j = int(np.searchsorted(s.ax[1], y))
    s.d[:, j:, :] = np.maximum(s.d[:, j:, :], (s.ax[1][j:] - y)[None, :, None])


def frame():
    """A pit prop: two hewn posts, a cap beam that hangs over, a brace, stones wedged at its feet. 26 wide, 36 high."""
    s = Sculpt((-14, 0, -3.4), (14, 37.4, 3.4), vox=0.42, seed=14)
    s.box((-8, 16.5, 0), (1.75, 17.5, 1.75), r=0.7, rot=(0, 8, -3), k=0.3)
    s.box((8.2, 16.5, 0.2), (1.6, 17.5, 1.7), r=0.7, rot=(0, -12, 3.5), k=0.3)
    s.box((0.4, 34.6, 0), (12.6, 1.9, 2.3), r=0.8, rot=(0, 0, 2), k=0.3)
    s.box((-4.9, 29.3, 0.2), (1.05, 5.4, 1.05), r=0.45, rot=(0, 0, -45), k=0.4)
    # Iron straps where they meet, wedges under the beam
    s.box((-8.9, 32.0, 0), (2.05, 0.6, 2.05), r=0.3, k=0.15)
    s.box((9.3, 32.0, 0.2), (1.95, 0.6, 2.0), r=0.3, k=0.15)
    s.ell((-9.6, 0.9, -0.4), (3.0, 1.6, 2.6), k=0.5, rot=(0, 20, 8))
    s.ell((10.2, 0.7, 0.6), (2.6, 1.3, 2.4), k=0.5, rot=(0, -30, -6))
    s.ell((6.4, 0.5, -1.2), (1.6, 0.9, 1.5), k=0.4)
    s.lumps(0.22, 2.4)
    s.cut_below(0)

    def paint(c):
        x, y, z = c.P.T
        beam = sm(32.75, 33.0, y - 0.035 * x)
        C = mix(grain(c, WOOD, 1, 1.2), grain(c, WOOD * 1.12, 0, 1.2), beam)
        C = mix(C, WOOD * 0.72, sm(22.5, 23.5, y) * (1 - beam) * sm(6.0, 5.6, np.abs(x)))
        C = mix(C, IRON * 0.85, sm(0.85, 0.65, np.abs(y - 32.0)) * sm(6.2, 6.6, np.abs(x)))
        C = mix(C, ROCK * (1 + 0.12 * c.w)[:, None], sm(2.4, 1.9, y + 0.5 * (np.abs(np.abs(x) - 8) < 1.9) * sm(1.2, 2.2, y)) * (1 - sm(1.5, 1.9, y) * (np.abs(np.abs(x) - 8.1) < 1.8)))
        C = C * (0.72 + 0.28 * sm(0, 7, y))[:, None]
        return lit(C, c)

    return s.mesh(tris=400, paint=paint)


def drop():
    """Amber that ran down and set: a fat drop 20 high with smaller ones at its foot, in a puddle. Pale: the game tints it."""
    s = Sculpt((-9, 0, -7.4), (9, 20.6, 7.4), vox=0.4, seed=15)
    s.ell((0, 6.6, 0), (5.6, 6.8, 4.7))
    s.path([(0, 9, 0), (0.5, 14.5, 0.2), (1.2, 19.2, 0.3)], [4.2, 2.3, 0.7], k=2.2)
    s.ell((4.3, 3.4, -1.3), (2.7, 3.6, 2.5), k=1.2)
    s.ell((-3.9, 2.5, 1.0), (2.5, 2.7, 2.3), k=1.2)
    s.ell((-1.8, 1.6, -3.6), (1.7, 1.8, 1.6), k=0.8)
    s.ell((0, 0.3, 0), (8.4, 1.2, 6.6), k=1.6)
    # Runs down its face
    s.path([(-1.6, 15, -2.2), (-2.2, 10, -4.0), (-1.9, 6.5, -4.6)], [0.8, 1.0, 1.3], k=0.8)
    s.path([(2.2, 12.5, -2.6), (2.9, 9, -3.7)], [0.7, 1.1], k=0.8)
    s.cut_below(0)

    def paint(c):
        y = c.P[:, 1]
        deep, bright = rgb(196, 150, 110), rgb(255, 250, 232)
        C = mix(flat(deep, len(y)), bright, sm(-0.35, 0.75, c.up + 0.5 * c.w) * 0.75 + 0.25 * sm(2, 17, y))
        C = mix(C, deep * 0.72, sm(1.6, 0.3, y) * 0.7)
        return C * (1 + 0.05 * c.w)[:, None]

    return s.mesh(tris=330, paint=paint, ao=0.4)


def lantern():
    """A mine lantern hanging from its knob (the pivot), 7.6 high: a roof, four bars and a foot. The light is put inside."""
    s = Sculpt((-3.2, -7.8, -3.2), (3.2, 0.4, 3.2), vox=0.2, seed=16)
    s.ell((0, -6.9, 0), (2.9, 0.75, 2.9))
    s.ell((0, -2.0, 0), (3.0, 0.7, 3.0))
    s.cap((0, -1.9, 0), (0, -0.9, 0), 2.0, 0.8, k=0.4)
    s.ball((0, -0.5, 0), 0.62, k=0.2)
    for x in (-1, 1):
        for z in (-1, 1):
            s.cap((x * 1.95, -6.8, z * 1.95), (x * 1.95, -2.1, z * 1.95), 0.45, 0.45, k=0.25)
    s.cut_below(-7.5)

    def paint(c):
        y = c.P[:, 1]
        C = mix(flat(IRON * 0.8, len(y)), BRASS, sm(-1.5, -1.2, y))
        C = mix(C, BRASS * 0.8, sm(-6.5, -6.8, y) * 0.6)
        return lit(C, c)

    return s.mesh(tris=320, paint=paint, ao=0.4)


def cart():
    """A mine cart without its wheels, 14 long (X) and 9 wide: an open tub with a rim, two hoops and buffers.
    The pivot is the middle of the tub, 5 above the rails."""
    s = Sculpt((-8, 1, -5.2), (8, 9.4, 5.2), vox=0.3, seed=17)
    s.box((0, 5.8, 0), (6.4, 3.0, 4.2), r=1.1)
    s.box((0, 3.6, 0), (5.3, 1.5, 3.5), r=0.9, k=1.6)
    s.box((0, 8.5, 0), (6.8, 0.5, 4.6), r=0.45, k=0.3)
    for x in (-3.2, 3.2):
        s.box((x, 5.6, 0), (0.5, 3.2, 4.5), r=0.35, k=0.25)
    s.box((0, 7.6, 0), (5.7, 2.9, 3.5), r=0.9, cut=True, k=0.3)
    s.box((0, 1.9, 0), (5.7, 0.6, 2.9), r=0.4, k=0.3)
    for x in (-3.7, 3.7):
        s.cap((x, 1.7, -4.3), (x, 1.7, 4.3), 0.6, 0.6, k=0.3)
        s.cap((np.sign(x) * 5.6, 2.9, 0), (np.sign(x) * 7.3, 2.9, 0), 0.7, 0.95, k=0.3)

    def paint(c):
        x, y, z = c.P.T
        C = flat(IRON * 0.74, len(x)) * (1 + 0.1 * c.w)[:, None]
        C = mix(C, rgb(140, 78, 44), sm(-0.1, 0.6, c.w + sm(7, 3, y) * 0.9 - 0.3) * 0.75)
        C = mix(C, IRON * 0.5, sm(0.75, 0.55, np.abs(np.abs(x) - 3.2)) * sm(2.6, 3.0, y))
        C = mix(C, IRON * 1.05, sm(7.95, 8.2, y))
        C = mix(C, SOOT, sm(6.0, 5.85, np.abs(x)) * sm(3.85, 3.7, np.abs(z)) * sm(4.4, 4.7, y))
        C = mix(C, SOOT * 1.3, sm(2.6, 2.3, y))
        return lit(C, c)

    return s.mesh(tris=430, paint=paint)


def keg():
    """A powder keg, 10.8 high: staves, two hoops, a lid set in and a bung. The pivot is its middle."""
    s = Sculpt((-5.4, -5.6, -5.6), (5.4, 5.6, 5.4), vox=0.3, seed=18)
    s.ell((0, 0, 0), (4.95, 7.6, 4.95))
    for y in (-3.3, 3.3):
        torus(s, (0, y, 0), 4.5, 0.42, 1.5, k=0.15)
    cut_above(s, 5.4)
    s.cut_below(-5.4)
    s.ell((0, 5.6, 0), (3.5, 0.7, 3.5), cut=True, k=0.3)
    s.ball((0.3, 0.2, -4.95), 0.7, k=0.25)

    def paint(c):
        x, y, z = c.P.T
        around = np.arctan2(x, z)
        C = grain(c, WOOD * 1.08, 1, 1.0) * (1 + 0.09 * np.sign(np.sin(around * 6 + 0.3)))[:, None]
        C = C * (1 - 0.3 * sm(0.16, 0.04, np.abs(np.sin(around * 6 + 0.3))) * sm(3.0, 3.6, np.hypot(x, z)))[:, None]
        C = mix(C, IRON * 0.85, sm(0.75, 0.55, np.abs(np.abs(y) - 3.3)) * sm(3.9, 4.2, np.hypot(x, z)))
        C = mix(C, WOOD * 0.7, sm(3.7, 3.3, np.hypot(x, z)) * sm(4.4, 4.8, y))
        C = mix(C, SOOT * 1.5, inside(c, (0.3, 0.2, -5.1), (0.8, 0.8, 0.8), 0.2))
        return lit(C, c)

    return s.mesh(tris=260, paint=paint)


def things(made):
    w = tint(made["AmberWheel"], IRON * 0.8)
    out = [made["AmberFrame"].moved((-24, 0, 0)), made["AmberLantern"].moved((-21, 26, -1)), glow((-21, 21.6, -1), 3.4, HONEY)]
    out += [tint(made["AmberDrop"], AMBER).moved((0, 0, 0)), tint(made["AmberDrop"], RESIN).moved((9, 0, 3), rot=(0, 140, 0), scale=0.6)]
    out += [made["AmberCart"].moved((22, 0.6, 0))]  # in the game its pivot is 5 higher
    out += [w.moved((22 + x, 2.9, z), rot=(90, 0, 0), scale=0.48) for x in (-3.7, 3.7) for z in (-4.6, 4.6)]
    out += [made["AmberKeg"].moved((36, 5.4, 0)), made["AmberKeg"].moved((45, 4.4, 1), rot=(0, 30, 90), scale=0.85)]
    out += [made["AmberPick"].moved((40, 0, -5), rot=(-14, 0, -20), scale=0.85)]
    return out


MAKERS = {
    "AmberPilferBody": pilfer_body,
    "AmberPilferHead": pilfer_head,
    "AmberLimb": limb,
    "AmberDrillBody": drill_body,
    "AmberDrillHead": drill_head,
    "AmberDrill": drill,
    "AmberClaw": claw,
    "AmberClankBody": clank_body,
    "AmberClankHead": clank_head,
    "AmberWheel": wheel,
    "AmberPick": pick,
    "AmberFrame": frame,
    "AmberDrop": drop,
    "AmberLantern": lantern,
    "AmberCart": cart,
    "AmberKeg": keg,
}
PIVOTS = {"AmberCart": (0, 5, 0)}
GROUPS = {"pilferling": pilferling, "drillsnout": drillsnout, "foreman": foreman, "things": things}

if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else None
    only = sys.argv[2:]
    made = {name: maker() for name, maker in MAKERS.items()}
    total = 0
    for name, mesh in made.items():
        export(name, mesh, PIVOTS.get(name, (0, 0, 0)))
        total += len(mesh.T)
    print(f"{len(made)} meshes, {total} triangles")
    if out:
        for name, group in GROUPS.items():
            if only and name not in only:
                continue
            parts = group(made)
            wide = 1100 if name == "things" else 640
            look(f"{out}/s_{name}_front.png", *parts, eye=(0.12, 0.18, -1), size=wide)
            look(f"{out}/s_{name}_side.png", *parts, eye=(0.75, 0.35, -1), size=wide)
