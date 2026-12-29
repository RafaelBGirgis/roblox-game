"""The Last Ember, level 5 of the Deep: its creatures (Cinderling, Slaghulk, the guardian Hollowheart) and what stands
in its halls (basalt columns, a furnace, a pit of slag, half a mould, a broken anvil).

    python3 art/deep/ember.py            (from the town folder; writes src/shared/Meshes/Ember*.luau)
    python3 art/deep/ember.py /tmp/ember also draws pictures there, to look at the shapes

The parts of a creature are sculpted where they sit in the creature (pivot at its feet), so the game puts them all at
(0, 0, 0); legs and arms that are used twice have their pivot at their own foot or shoulder. Creatures are painted for
the tint the game gives them (half way from their Color to white, so that they can still flash when hit); the rest is
painted in its real colours and takes white.
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import numpy as np
from sculpt import Sculpt, export, look, merge, mix, rgb, sm

os.environ["SCULPT_SOURCE"] = "art/deep/ember.py"

EMBER, HOT = rgb(255, 96, 50), rgb(255, 150, 60)
SOOT = rgb(30, 25, 29)


def tint_of(color):
    """What Ember.luau gives a creature: shade(Color, 0.5)"""
    return color + (1 - color) * 0.5


CINDER_TINT = tint_of(rgb(64, 44, 44))
HULK_TINT = tint_of(rgb(70, 62, 66))
HEART_TINT = tint_of(rgb(58, 52, 66))


def carved(s, before):
    """For a painter: 0..1, how deep a corner lies in what was cut away since `before` (a copy of s.d)"""
    return lambda c: sm(0.12, 0.7, -s.sample(c.P, before))


def dist(c, at, radii=(1, 1, 1)):
    return np.sqrt((((c.P - np.array(at)) / np.array(radii)) ** 2).sum(1))


def char(c, base, ash, low=0.0, high=10.0):
    """Burnt stone: darker below, ash on what looks up, and a slow change of tone"""
    C = np.broadcast_to(base, (len(c.P), 3)) * (1 + 0.12 * c.w)[:, None]
    C = mix(C, ash, 0.75 * sm(0.15, 0.95, c.up + 0.2 * c.w))
    return C * (0.72 + 0.28 * sm(low, high, c.P[:, 1]))[:, None]


def hexcol(s, x, z, r, y0, y1, rot=0.0, lean=(0, 0), slope=(0, 0), k=0.25):
    """A column of basalt with six sides, `r` from the middle to a side; `slope` tilts its top"""
    q, (X, Y, Z) = s._part((x - r - 4, y0 - 1, z - r - 4), (x + r + 4, y1 + 2, z + r + 4), k + 2 * s.vox)
    t = Y - y0
    px, pz = X - x - lean[0] * t, Z - z - lean[1] * t
    a = np.radians(rot)
    ax, az = np.abs(px * np.cos(a) + pz * np.sin(a)), np.abs(-px * np.sin(a) + pz * np.cos(a))
    side = np.maximum(ax, ax * 0.5 + az * 0.866) - (r - 0.3)
    top = Y - y1 + slope[0] * px + slope[1] * pz + 0.3
    e = np.maximum(np.maximum(side, top), y0 - Y + 0.3) - 0.3
    s._join(q, e.astype(np.float32), k, False)


# Cinderling: a lump of coal on quick legs, 8 high ---------------------------------------------------------------------


def cinder_body():
    s = Sculpt((-4.5, 0.5, -3.5), (4.5, 9, 5.5), vox=0.22, seed=3)
    s.ell((0, 4.5, 1.0), (3.3, 2.9, 3.7), k=0.5)
    s.box((0, 4.2, 0.9), (2.8, 2.3, 3.1), r=1.3, rot=(8, 20, 6), k=0.8)
    s.box((-1.5, 6.3, 1.9), (1.9, 1.3, 1.9), r=0.8, rot=(-12, -24, 14), k=0.7)
    s.box((1.6, 3.2, 3.0), (1.8, 1.5, 1.6), r=0.8, rot=(10, 30, -10), k=0.7)
    # A stub of a tail, bent
    s.path([(0.6, 4.6, 4.2), (1.5, 5.8, 5.0), (1.2, 6.9, 5.1)], [0.9, 0.7, 0.45], k=0.5)
    before = s.d.copy()
    # Cracks down to the fire inside: one over the back, holes in the flanks
    s.path([(-2.2, 7.6, 0.2), (-0.4, 7.4, 1.4), (-1.0, 7.0, 2.6), (0.9, 6.6, 3.6), (0.6, 5.0, 4.6)], 0.55, k=0.3, cut=True)
    s.path([(-0.4, 7.4, 1.4), (1.6, 7.0, 0.9), (2.6, 6.0, 1.6)], 0.5, k=0.3, cut=True)
    s.ell((3.3, 4.3, 0.2), (1.0, 0.8, 0.9), k=0.3, cut=True)
    s.ell((3.2, 3.9, 2.2), (0.9, 0.6, 0.6), k=0.3, cut=True)
    s.ell((-3.4, 4.2, 1.6), (1.0, 0.9, 1.3), k=0.3, cut=True, rot=(0, 0, 20))
    s.lumps(0.12, 1.6)
    deep = carved(s, before)

    def paint(c):
        C = char(c, rgb(52, 40, 42), rgb(126, 110, 108), 1, 7)
        C = mix(C, rgb(150, 150, 150) * EMBER / CINDER_TINT, deep(c))
        return C / CINDER_TINT

    return s.mesh(tris=420, paint=paint, ao=0.4)


def cinder_head():
    s = Sculpt((-4, 2.5, -6.5), (4, 9, 0), vox=0.2, seed=4)
    s.ell((0, 5.5, -3.0), (2.9, 2.3, 2.3), k=0.5)
    s.box((0, 4.9, -3.4), (2.6, 1.5, 1.8), r=1.0, rot=(6, 0, 0), k=0.8)
    # A heavy brow, higher on one side
    s.box((0.1, 6.6, -4.4), (2.8, 0.55, 1.0), r=0.45, rot=(16, 0, -7), k=0.5)
    # One ear whole, the other broken off
    s.cap((-2.0, 6.6, -2.6), (-3.1, 8.3, -2.1), 0.75, 0.4, k=0.5)
    s.cap((2.0, 6.7, -2.6), (2.6, 7.4, -2.3), 0.75, 0.62, k=0.5)
    # A snout
    s.ell((0, 4.9, -5.0), (1.5, 0.9, 1.0), k=0.6)
    before = s.d.copy()
    s.ball((-1.45, 5.65, -5.25), 1.05, k=0.25, cut=True)
    s.ball((1.4, 5.6, -5.3), 0.8, k=0.25, cut=True)
    # The roof of its mouth, and the bowl its flame stands in
    s.ell((0, 3.5, -4.3), (2.1, 0.75, 1.9), k=0.3, cut=True)
    s.ell((0, 7.5, -2.9), (0.95, 0.6, 0.95), k=0.3, cut=True)
    s.lumps(0.08, 1.4)
    deep = carved(s, before)

    def paint(c):
        C = char(c, rgb(60, 46, 47), rgb(136, 118, 114), 3.5, 7)
        C = mix(C, rgb(20, 14, 14), deep(c))
        return C / CINDER_TINT

    return s.mesh(tris=380, paint=paint, ao=0.4)


def cinder_jaw():
    s = Sculpt((-3.5, 2, -6.2), (3.5, 5.2, -1), vox=0.2, seed=5)
    s.box((0, 3.1, -3.7), (2.5, 1.0, 2.0), r=0.9, k=0.4)
    before = s.d.copy()
    s.ell((0, 4.3, -3.5), (1.7, 0.9, 1.4), k=0.3, cut=True)
    # Two blunt teeth of an underbite
    s.cap((-1.7, 3.6, -5.25), (-1.75, 4.7, -5.35), 0.62, 0.42, k=0.3)
    s.cap((1.6, 3.6, -5.25), (1.7, 4.35, -5.35), 0.62, 0.46, k=0.3)
    deep = carved(s, before)

    def paint(c):
        C = char(c, rgb(40, 30, 32), rgb(96, 84, 84), 2.5, 4)
        C = mix(C, rgb(150, 150, 150) * EMBER / CINDER_TINT, deep(c))
        tooth = sm(3.9, 4.3, c.P[:, 1]) * sm(-4.7, -5.0, c.P[:, 2])
        return mix(C, rgb(150, 138, 128), tooth) / CINDER_TINT

    return s.mesh(tris=240, paint=paint, ao=0.35)


def leg():
    """A stump of a leg with a toe, 2.3 high: the Cinderling has four, the Slaghulk two large ones. Painted pale."""
    s = Sculpt((-1.3, 0, -1.8), (1.3, 2.5, 1.2), vox=0.14, seed=6)
    s.cap((0, 1.9, 0.1), (0, 0.8, -0.05), 0.6, 0.85, k=0.3)
    s.ell((0, 0.5, -0.5), (0.95, 0.6, 1.15), k=0.4)
    s.cap((-0.5, 0.2, -1.7), (-0.4, 0.9, -1.1), 0.16, cut=True, k=0.1)
    s.cap((0.45, 0.2, -1.7), (0.35, 0.9, -1.1), 0.16, cut=True, k=0.1)
    s.cut_below(0)

    def paint(c):
        C = char(c, rgb(150, 144, 146), rgb(235, 228, 226), 0, 2)
        return C

    return s.mesh(tris=160, paint=paint, ao=0.4)


# Slaghulk: a walking heap of slag behind half a mould, 22 high ----------------------------------------------------------


def hulk_body():
    s = Sculpt((-10.5, 2.5, -7), (10.5, 25, 12.5), vox=0.45, seed=7)
    # Three pours, one on the other, each run out over the one below; the seams between them still glow
    s.ell((0, 4.9, 2.6), (9.0, 1.9, 8.6), k=0.6)
    s.ell((0, 8.2, 2.6), (8.6, 3.9, 8.2), k=0.7)
    s.ell((-0.7, 12.6, 3.0), (7.5, 3.5, 7.1), k=0.7, rot=(-4, 0, 3))
    s.ell((-1.3, 16.4, 3.5), (5.9, 3.2, 5.6), k=0.7, rot=(-8, 0, 6))
    # A neck that leans forward over the shield, and a hump on one shoulder
    s.ell((0, 18.2, -1.6), (4.0, 3.0, 3.7), k=1.6)
    s.ell((-4.4, 19.0, 5.4), (3.1, 2.8, 3.1), k=1.2)
    # A pipe that was cast into it
    s.cap((4.2, 16.0, 6.0), (6.2, 22.4, 8.0), 2.1, 2.0, k=0.8)
    s.ell((6.3, 22.6, 8.1), (2.9, 0.9, 2.9), k=0.5, rot=(-17, 0, -17))
    before = s.d.copy()
    s.cap((5.9, 21.4, 7.7), (7.1, 25.2, 8.9), 1.45, cut=True, k=0.3)
    # The seam across its back is open: its weak place
    s.path([(-5.4, 10.4, 9.0), (-1.5, 10.9, 10.2), (1.5, 10.7, 10.2), (5.2, 10.9, 8.8)], 1.0, k=0.4, cut=True)
    s.lumps(0.22, 3.2)
    deep = carved(s, before)

    def paint(c):
        y = c.P[:, 1]
        C = char(c, rgb(66, 56, 60), rgb(150, 138, 136), 4, 20)
        # Rust on the lower pours
        C = mix(C, rgb(118, 78, 62), 0.55 * sm(0.0, 0.6, c.w + 0.5 * np.sin(c.P[:, 0] * 0.6 + y)) * sm(15, 9, y))
        hot = rgb(162, 158, 160) * HOT / HULK_TINT
        seam = sm(0.62, 0.3, c.ao) * sm(5.5, 6.5, y) * sm(15.5, 14, y) * sm(-5, -2, c.P[:, 2])
        C = mix(C, hot, np.maximum(seam, deep(c) * sm(20.5, 19.5, y)))
        C = mix(C, SOOT, deep(c) * sm(20.5, 21.5, y))
        return C / HULK_TINT

    return s.mesh(tris=450, paint=paint, ao=0.3)


def hulk_head():
    s = Sculpt((-4.2, 19, -8.5), (4.2, 26.5, 0), vox=0.25, seed=8)
    # A pot upside down, a lid for a brow that sits askew, a heavy lip
    s.ell((0, 22.6, -4.2), (3.1, 2.7, 2.9), k=0.6)
    s.cap((0, 21.0, -3.8), (0, 19.6, -3.0), 2.6, 2.1, k=0.8)
    s.box((0.2, 23.6, -5.4), (3.4, 0.6, 2.2), r=0.55, rot=(12, 0, 7), k=0.4)
    s.box((0, 21.2, -6.0), (2.7, 0.7, 1.2), r=0.6, k=0.5)
    s.ball((-1.6, 24.9, -3.6), 0.8, k=0.5)
    before = s.d.copy()
    s.box((0, 22.45, -7.0), (2.6, 0.7, 1.3), r=0.5, cut=True, k=0.3)
    s.lumps(0.1, 1.8)
    deep = carved(s, before)

    def paint(c):
        C = char(c, rgb(92, 80, 82), rgb(160, 148, 146), 20, 25)
        return mix(C, rgb(16, 12, 14), deep(c)) / HULK_TINT

    return s.mesh(tris=280, paint=paint, ao=0.4)


def hulk_arm():
    """From the shoulder (the pivot) forward to a fist that holds the shield"""
    s = Sculpt((-3.6, -6.5, -13.5), (3.6, 3.6, 3.2), vox=0.3, seed=9)
    s.ball((0, 0, 0), 3.0, k=0.5)
    s.cap((0, -0.4, -1), (0, -2.0, -7.0), 2.5, 2.2, k=1.0)
    s.box((0, -2.6, -10.2), (2.9, 3.1, 2.6), r=1.5, k=0.9)
    for y in (-4.2, -2.7, -1.2):
        s.cap((-3.2, y, -12.6), (3.2, y, -12.6), 0.3, cut=True, k=0.2)
    s.lumps(0.18, 2.2)

    def paint(c):
        C = char(c, rgb(50, 44, 48), rgb(130, 120, 122), -6, 3)
        return mix(C, rgb(104, 94, 96), sm(-7.5, -9, c.P[:, 2]) * 0.8) / HULK_TINT

    return s.mesh(tris=300, paint=paint, ao=0.45)


# Hollowheart: a giant that was never finished, 38 high -----------------------------------------------------------------

HOLE = (0, 23.2, -3.4)


def heart_torso():
    s = Sculpt((-13.5, 10, -9), (12.5, 42, 13.5), vox=0.5, seed=11)
    s.ell((0, 24.2, 0.6), (10.4, 8.4, 6.6), k=1)
    s.box((0, 29.6, 0.2), (10.2, 2.6, 5.0), r=2.2, rot=(-3, 0, 2), k=2.5)
    s.cap((0, 13.4, 0.4), (0, 18.5, 0.5), 4.6, 5.8, k=2)
    s.box((0, 13.8, 0.4), (6.3, 2.6, 4.3), r=1.8, k=1.5)
    # The frame around the hole where the heart should be
    s.ell((0, 23.2, -4.4), (7.6, 8.0, 3.2), k=1.5)
    before = s.d.copy()
    s.ell(HOLE, (5.5, 6.0, 6.6), k=0.8, cut=True)
    # It was cast and never cleaned: the stacks the stone was poured through still stand on its back, one broken off
    s.cap((-4.6, 28.5, 5.0), (-9.4, 39.4, 8.6), 2.1, 1.7, k=1.2)
    s.ell((-9.6, 39.8, 8.75), (2.9, 0.9, 2.9), k=0.6, rot=(-16, 0, 22))
    s.cap((4.8, 28, 5.4), (8.4, 35.0, 8.2), 2.3, 2.0, k=1.2)
    s.cap((7.2, 30.6, 1.5), (7.8, 34.2, 1.8), 1.5, 1.3, k=1.0)
    s.ell((7.85, 34.5, 1.8), (2.1, 0.7, 2.1), k=0.5)
    cuts = s.d.copy()
    s.cap((-9.0, 38.4, 8.3), (-10.4, 41.6, 9.4), 1.15, cut=True, k=0.3)
    s.cap((7.9, 34.0, 7.8), (9.2, 36.6, 8.8), 1.35, cut=True, k=0.3)
    s.cap((7.7, 33.4, 1.8), (8.0, 36, 1.8), 0.8, cut=True, k=0.3)
    # Bars of the cage that held the heart, snapped
    s.cap((-6.6, 28.6, -6.4), (-2.2, 24.6, -6.8), 1.15, 0.8, k=0.6)
    s.cap((6.2, 18.2, -6.2), (2.6, 21.4, -6.8), 1.15, 0.8, k=0.6)
    s.cap((5.6, 28.8, -6.2), (4.2, 27.0, -6.6), 1.1, 0.9, k=0.6)
    # One flank was never filled
    s.ell((10.4, 19.2, -1.5), (3.4, 4.2, 4.4), k=1.2, cut=True)
    # The seam of the mould, and a belt
    s.cap((0, 30.5, -5.6), (0.3, 32.6, -3.5), 0.45, cut=True, k=0.3)
    s.cap((-6.8, 15.6, -4.4), (6.8, 15.2, -4.4), 0.5, cut=True, k=0.3)
    s.lumps(0.22, 3.5)
    hollow, pipes = carved(s, before), carved(s, cuts)

    def paint(c):
        C = char(c, rgb(50, 44, 58), rgb(134, 126, 142), 11, 36)
        # The rim of the hole is worn bright; inside it is black, with a last red on its walls
        far = dist(c, HOLE, (5.5, 6.0, 6.6))
        C = mix(C, rgb(150, 142, 156), 0.7 * sm(1.5, 1.12, far) * sm(-2.5, -5.5, c.P[:, 2]))
        inside = np.clip(hollow(c) * sm(1.3, 1.0, far), 0, 1)
        glow = mix(rgb(22, 10, 16), rgb(104, 26, 38), sm(1.0, 0.2, dist(c, (0, 23, 2.6), (4.2, 4.2, 4.2))))
        C = mix(C, glow, inside)
        C = mix(C, SOOT, pipes(c) * (1 - inside))
        # Raw where nothing was poured
        C = mix(C, rgb(96, 70, 70), sm(1.25, 0.95, dist(c, (10.4, 19.2, -1.5), (3.4, 4.2, 4.4))) * (1 - inside))
        return C / HEART_TINT

    return s.mesh(tris=1150, paint=paint, ao=0.5)


def heart_head():
    s = Sculpt((-8.5, 30, -8.5), (7.5, 46.5, 5.5), vox=0.32, seed=12)
    s.box((0, 35.3, -1.2), (4.8, 3.7, 4.1), r=2.1, rot=(5, 0, -3), k=0.8)
    s.cap((0, 32.4, -0.4), (0, 30.6, 0), 3.0, 2.8, k=1)
    # A brow like a lintel, and a jaw that juts
    s.box((0, 38.2, -2.5), (5.6, 1.35, 4.3), r=1.0, rot=(10, 0, 3), k=0.8)
    s.box((0, 32.5, -3.8), (3.9, 1.4, 2.6), r=1.0, k=0.9)
    s.cap((-2.9, 33.2, -6.0), (-3.1, 35.1, -6.2), 0.75, 0.42, k=0.4)
    s.cap((2.8, 33.2, -6.0), (2.9, 34.3, -6.1), 0.75, 0.55, k=0.4)
    # One horn was finished; the other is the stub it was poured through
    s.path([(-3.8, 39.0, 0.4), (-6.3, 40.9, 1.0), (-6.8, 43.4, 0.6), (-5.8, 45.6, -0.2)], [1.6, 1.3, 0.95, 0.4], k=0.7)
    s.cap((3.6, 38.8, 0.8), (4.3, 41.6, 1.2), 1.6, 1.4, k=0.7)
    s.ell((4.35, 41.9, 1.25), (2.2, 0.7, 2.2), k=0.4, rot=(-8, 0, -12))
    before = s.d.copy()
    s.cap((4.2, 41.0, 1.2), (4.7, 43.7, 1.5), 0.95, cut=True, k=0.25)
    # Two deep sockets under the brow
    s.box((-2.5, 35.6, -5.6), (1.9, 1.05, 1.3), r=0.6, rot=(0, 0, -12), cut=True, k=0.3)
    s.box((2.5, 35.6, -5.6), (1.9, 1.05, 1.3), r=0.6, rot=(0, 0, 12), cut=True, k=0.3)
    s.cap((-2.8, 32.9, -6.5), (2.8, 32.9, -6.5), 0.38, cut=True, k=0.2)
    s.lumps(0.14, 2.4)
    deep = carved(s, before)

    def paint(c):
        C = char(c, rgb(58, 52, 66), rgb(142, 134, 150), 31, 40)
        C = mix(C, rgb(12, 9, 14), deep(c))
        tusk = sm(33.7, 34.2, c.P[:, 1]) * sm(-5.4, -5.8, c.P[:, 2]) * sm(35.5, 35.1, c.P[:, 1])
        return mix(C, rgb(150, 142, 150), tusk) / HEART_TINT

    return s.mesh(tris=460, paint=paint, ao=0.45)


def heart_arm():
    """Hangs from the shoulder (the pivot): a shoulder plate, a thin upper arm, a forearm like a pillar and a fist"""
    s = Sculpt((-5.6, -26.5, -8.5), (5.6, 5.6, 6), vox=0.42, seed=13)
    s.ell((0, 0.6, 0), (4.9, 4.3, 5.1), k=0.6)
    s.box((0, -1.6, 0), (5.0, 0.9, 5.2), r=0.8, k=0.5)
    s.cap((0, -2, 0.2), (0, -9, 0.2), 2.7, 2.4, k=1)
    s.cap((0, -12, -0.8), (0, -18.5, -1.4), 3.5, 4.3, k=1.2)
    s.box((0, -10.9, -0.8), (4.2, 1.0, 4.4), r=0.8, k=0.5)
    s.box((0, -22.2, -2.2), (4.7, 3.1, 4.8), r=1.8, k=1.2)
    before = s.d.copy()
    for x in (-2.4, 0, 2.4):
        s.cap((x, -25.6, -5.9), (x, -21.2, -7.3), 0.4, cut=True, k=0.25)
    # A crack down the forearm where the fire used to show
    s.path([(-1.0, -18.6, -5.6), (0.5, -16.4, -5.4), (-0.3, -14.6, -5.0), (0.9, -12.8, -4.5)], 0.6, cut=True, k=0.3)
    s.lumps(0.2, 3.0)
    deep = carved(s, before)

    def paint(c):
        C = char(c, rgb(52, 46, 60), rgb(138, 130, 146), -26, 4)
        C = mix(C, rgb(92, 84, 100), 0.6 * sm(-2.4, -3.4, c.P[:, 1]) * sm(-9.6, -8.6, c.P[:, 1]))
        knuckle = deep(c) * sm(-20, -21, c.P[:, 1])
        crack = deep(c) * sm(-19.5, -18.5, c.P[:, 1])
        return mix(mix(C, rgb(14, 10, 16), knuckle), rgb(150, 44, 58), crack) / HEART_TINT

    return s.mesh(tris=420, paint=paint, ao=0.5)


def heart_leg():
    """Stands on its foot (the pivot), 13 high"""
    s = Sculpt((-4.6, 0, -8), (4.6, 14, 5), vox=0.4, seed=14)
    s.cap((0, 11.2, 0.4), (0, 6, 0.3), 3.1, 3.4, k=0.8)
    s.box((0, 3.8, -0.2), (3.8, 3.6, 4.2), r=1.9, k=1.0)
    s.ell((0, 7.2, -3.4), (2.7, 2.2, 1.6), k=0.6)
    s.box((0, 1.5, -2.0), (4.2, 1.6, 5.4), r=1.3, k=0.8)
    before = s.d.copy()
    for x in (-1.5, 1.5):
        s.cap((x, 0, -7.6), (x, 2.6, -5.6), 0.38, cut=True, k=0.25)
    s.cut_below(0)
    s.lumps(0.18, 3.0)
    deep = carved(s, before)

    def paint(c):
        C = char(c, rgb(50, 44, 58), rgb(132, 124, 140), 0, 12)
        return mix(C, rgb(14, 10, 16), deep(c)) / HEART_TINT

    return s.mesh(tris=280, paint=paint, ao=0.5)


# What stands in the halls ------------------------------------------------------------------------------------------


def basalt():
    """Columns of basalt, the tallest 34 high, 14 wide, their backs to a wall; the fire of the ground on their feet"""
    s = Sculpt((-8.5, -1, -7.5), (8.5, 35, 5.5), vox=0.4, seed=15)
    for x, z, r, h, rot, slope in (
        (-5.4, 0.2, 2.7, 17, 8, (0.12, 0.1)),
        (-0.6, 1.4, 3.1, 34, 22, (-0.1, 0.16)),
        (4.6, 0.4, 2.8, 25, -6, (0.15, 0.08)),
        (2.0, -3.8, 2.4, 11, 30, (-0.12, 0.14)),
        (-3.4, -3.8, 2.1, 5.5, 2, (0.1, 0.1)),
    ):
        hexcol(s, x, z, r, -1, h, rot, (0.004 * x, 0), slope)
    s.cut_below(0)

    def paint(c):
        y = c.P[:, 1]
        C = np.broadcast_to(rgb(64, 54, 62), (len(c.P), 3)) * (1 + 0.14 * c.w)[:, None]
        C = mix(C, rgb(128, 116, 122), 0.85 * sm(0.5, 0.95, c.up))
        # Rings where a column once broke and was set again
        C = C * (1 - 0.22 * sm(0.75, 1.0, np.sin(y * 0.9 + c.P[:, 0] * 1.3)) * (1 - np.clip(c.up, 0, 1)))[:, None]
        heat = sm(7, 0, y + c.w * 1.5) * (1 - 0.6 * np.clip(c.up, 0, 1))
        return mix(C, mix(rgb(190, 66, 34), rgb(255, 150, 60), sm(2.5, 0, y)), 0.8 * heat)

    return s.mesh(tris=500, paint=paint, ao=0.5)


def forge():
    """A furnace of brick: an arched mouth, a hood and a crooked chimney, 22 wide and 41 high. Its mouth is at z = -5."""
    s = Sculpt((-12, -1, -6.5), (12, 43, 11), vox=0.55, seed=16)
    s.box((0, 5.6, 2.2), (10.6, 6.4, 7.2), r=2.6, k=1)
    s.cap((0, 11, 2.8), (0, 21.5, 3.6), 8.4, 4.4, k=3)
    s.cap((0, 21, 3.8), (0.5, 31, 4.2), 3.9, 3.5, k=1.5)
    s.cap((0.5, 31, 4.2), (1.5, 39.6, 5.0), 3.5, 3.2, k=1)
    s.ell((1.55, 39.8, 5.05), (4.5, 1.4, 4.5), k=0.6, rot=(-5, 0, -6))
    # The arch stands out around the mouth, on a sill
    s.ell((0, 4.4, -4.6), (7.4, 7.2, 2.2), k=1)
    s.box((0, 0.7, -4.8), (8.2, 0.8, 1.6), r=0.6, k=0.6)
    plain = s.d.copy()
    # Bands of iron hold the chimney together
    s.ell((0.1, 23.6, 3.9), (4.7, 0.9, 4.7), k=0.4)
    s.ell((0.9, 32.4, 4.4), (4.2, 0.9, 4.2), k=0.4)
    banded = s.d.copy()
    band = lambda c: sm(0.1, 0.4, s.sample(c.P, plain) - s.sample(c.P, banded))
    before = s.d.copy()
    s.ell((0, 3.6, -5.2), (5.2, 5.4, 5.6), k=0.6, cut=True)
    s.cap((1.5, 38.6, 5.0), (1.9, 43, 5.4), 2.1, cut=True, k=0.4)
    s.cut_below(0)
    s.lumps(0.25, 4)
    deep = carved(s, before)

    def paint(c):
        x, y, z = c.P.T
        C = mix(rgb(112, 62, 54), rgb(150, 90, 68), sm(-0.6, 0.6, c.w))
        C = mix(C, rgb(176, 120, 92), 0.5 * sm(0.3, 0.95, c.up))
        # Soot from the mouth up, and on the chimney
        C = mix(C, rgb(52, 42, 46), 0.8 * sm(17, 36, y + c.w * 4))
        C = mix(C, rgb(46, 36, 40), 0.7 * sm(9, 2, np.hypot(x, y - 9)) * sm(-2, -5, z))
        # The stones of the arch, the sill and the bands of iron are pale
        ring = np.hypot(x / 5.2, (y - 3.6) / 5.4)
        arch = sm(0.98, 1.08, ring) * sm(1.5, 1.4, ring) * sm(-4.6, -5.6, z)
        C = mix(C, rgb(158, 146, 140), np.maximum(arch, sm(1.7, 1.3, y) * sm(-4.2, -5.2, z)))
        C = mix(C, rgb(96, 92, 104), band(c))
        C = mix(C, rgb(22, 16, 18), deep(c))
        return C * (0.8 + 0.2 * sm(0, 10, y))[:, None]

    return s.mesh(tris=500, paint=paint, ao=0.5)


def basin():
    """A pit ringed with lumps of slag, 15 across and 2.6 high, the bowl in it still red: a vent, a pool, a heap"""
    s = Sculpt((-8.2, -0.5, -8.2), (8.2, 3.2, 8.2), vox=0.3, seed=17)
    r = s.rnd
    s.ell((0, 0, 0), (7.4, 1.7, 7.4), k=0.5)
    for index in range(8):
        a = index / 8 * np.pi * 2 + r.uniform(-0.12, 0.12)
        size = r.uniform(1.7, 2.5)
        s.ell((np.cos(a) * 5.6, r.uniform(0.6, 1.1), np.sin(a) * 5.6), (size * 1.25, size * 0.85, size), k=0.5, rot=(r.uniform(-14, 14), -np.degrees(a) + 90, r.uniform(-14, 14)))
    before = s.d.copy()
    s.ell((0, 2.3, 0), (4.5, 2.0, 4.5), k=0.7, cut=True)
    s.cut_below(0)
    s.lumps(0.16, 1.8)
    deep = carved(s, before)

    def paint(c):
        C = np.broadcast_to(rgb(56, 48, 54), (len(c.P), 3)) * (1 + 0.16 * c.w)[:, None]
        C = mix(C, rgb(124, 112, 116), 0.8 * sm(0.3, 0.95, c.up) * sm(0.8, 2.0, c.P[:, 1]))
        far = np.hypot(c.P[:, 0], c.P[:, 2])
        hot = mix(rgb(255, 170, 70), rgb(170, 48, 30), sm(1.0, 4.4, far + c.w))
        return mix(C, hot, np.maximum(deep(c), 0.5 * sm(5.2, 3.6, far) * sm(0.2, 0.9, c.up)))

    return s.mesh(tris=420, paint=paint, ao=0.4)


def mould():
    """Half a mould of iron, 12 wide, 26 high and 4 deep, with the shape of half a golem in its face (-Z). It stands on
    the ground, the pivot under the middle of its back. Painted pale: the game gives the iron its colour."""
    s = Sculpt((-7.5, -0.5, -4.6), (7.5, 28.5, 0.6), vox=0.4, seed=18)
    s.box((0, 13, -2.0), (6.0, 13, 2.0), r=1.3, k=0.5)
    # A rim, lugs for the pins that held the halves together, and the mouth it was filled through
    for x in (-6.1, 6.1):
        for y in (5, 13, 21):
            s.ell((x, y, -2.0), (1.2, 1.9, 1.7), k=0.6)
    s.box((0, 26.4, -2.0), (2.6, 1.6, 2.1), r=0.8, k=0.6)
    before = s.d.copy()
    # The golem in it: a head, shoulders, a body, two legs
    s.ball((0, 21.4, -4.0), 2.3, k=0.3, cut=True)
    s.box((0, 14.0, -4.0), (4.3, 3.4, 2.2), r=1.6, k=0.5, cut=True)
    s.cap((0, 11.5, -4.0), (0, 9.6, -4.0), 2.9, 2.5, k=0.6, cut=True)
    s.cap((-1.9, 8.6, -4.0), (-2.1, 3.4, -4.0), 1.7, 1.9, k=0.5, cut=True)
    s.cap((1.9, 8.6, -4.0), (2.1, 3.4, -4.0), 1.7, 1.9, k=0.5, cut=True)
    s.cap((0, 23, -4.0), (0, 28.5, -3.6), 1.0, 1.3, k=0.4, cut=True)
    for x in (-6.1, 6.1):
        for y in (5, 13, 21):
            s.cap((x, y, -4.6), (x, y, -3.2), 0.55, cut=True, k=0.2)
    s.cut_below(0)
    s.lumps(0.12, 3)
    deep = carved(s, before)

    def paint(c):
        C = np.broadcast_to(rgb(206, 200, 214), (len(c.P), 3)) * (1 + 0.1 * c.w)[:, None]
        C = mix(C, rgb(250, 244, 250), 0.6 * sm(0.3, 0.9, c.up))
        C = mix(C, rgb(255, 250, 255), 0.5 * sm(-3.9, -4.1, c.P[:, 2]))
        # Rust runs down it; the hollow is black with soot
        C = mix(C, rgb(214, 150, 120), 0.45 * sm(0.1, 0.7, c.w + 0.3 * np.sin(c.P[:, 0] * 2.1)) * sm(-2.6, -3.6, c.P[:, 2]))
        C = mix(C, rgb(62, 54, 60), deep(c))
        return C * (0.82 + 0.18 * sm(0, 8, c.P[:, 1]))[:, None]

    return s.mesh(tris=520, paint=paint, ao=0.45)


def anvil():
    """An anvil on its block, broken in two: the heel lies beside it, the hammer at its foot. About 20 wide, 10.5 high"""
    s = Sculpt((-11.5, -0.5, -5.5), (11, 11.5, 7.5), vox=0.34, seed=19)
    s.box((0, 2.0, 0), (4.4, 2.1, 3.8), r=1.1, rot=(0, 6, 0), k=0.5)
    s.box((0, 4.8, 0), (3.8, 0.8, 2.8), r=0.6, k=0.4)
    s.box((0, 6.4, 0), (2.0, 1.4, 2.0), r=0.8, k=1.2)
    # The face with the horn stayed
    s.box((-1.7, 8.9, 0), (3.5, 1.3, 2.7), r=0.5, k=0.8)
    s.cap((-4.8, 8.9, 0), (-10.2, 9.7, 0), 1.35, 0.3, k=0.5)
    before = s.d.copy()
    s.box((2.6, 9.0, 0), (1.0, 2.4, 4), r=0.3, rot=(0, 12, -24), k=0.3, cut=True)
    # The heel fell and leans on the block
    s.box((6.9, 1.9, -0.6), (2.5, 1.3, 2.7), r=0.5, rot=(8, 24, -42), k=0.4)
    # The hammer
    s.cap((-9.2, 0.75, 5.4), (-3.0, 0.6, 3.6), 0.5, k=0.3)
    s.box((-9.4, 1.2, 5.5), (1.3, 1.2, 2.1), r=0.5, rot=(0, 16, 0), k=0.4)
    s.cut_below(0)
    s.lumps(0.08, 2.5)
    deep = carved(s, before)

    def paint(c):
        x, y, z = c.P.T
        C = np.broadcast_to(rgb(88, 90, 108), (len(c.P), 3)) * (1 + 0.1 * c.w)[:, None]
        C = mix(C, rgb(170, 174, 194), 0.85 * sm(0.4, 0.95, c.up))
        # The block is charred wood; so is the handle of the hammer
        block = sm(4.3, 3.9, y) * sm(5.2, 4.6, np.abs(x)) * sm(-0.5, 0.5, 4.6 - np.abs(z))
        handle = sm(-7.6, -7.2, x) * sm(1.5, 1.2, y) * sm(2.4, 2.9, z)
        C = mix(C, rgb(92, 62, 46) * (0.85 + 0.3 * sm(-0.3, 0.3, np.sin(x * 2.2 + z)))[:, None], np.maximum(block, handle))
        return mix(C, mix(rgb(250, 130, 56), rgb(130, 42, 30), sm(-0.4, 0.5, c.w)), deep(c) * sm(6.5, 7.5, y))

    return s.mesh(tris=500, paint=paint, ao=0.45)


# ----------------------------------------------------------------------------------------------------------------------


def glow(at, radii, color):
    """Only for the pictures: what the game adds as a plain Neon piece"""
    r = np.array(radii, float)
    s = Sculpt(np.array(at) - r, np.array(at) + r, vox=float(max(r.min() / 3, 0.12)))
    s.ell(at, radii, k=0.01)
    return s.mesh(tris=120, paint=lambda c: np.broadcast_to(np.asarray(color, np.float32) * 1.6, (len(c.P), 3)), ao=0)


def tinted(mesh, tint):
    return mesh.tinted(lambda V, N, C: C * tint)


MAKERS = {
    "EmberCinderBody": cinder_body,
    "EmberCinderHead": cinder_head,
    "EmberCinderJaw": cinder_jaw,
    "EmberLeg": leg,
    "EmberHulkBody": hulk_body,
    "EmberHulkHead": hulk_head,
    "EmberHulkArm": hulk_arm,
    "EmberHeartTorso": heart_torso,
    "EmberHeartHead": heart_head,
    "EmberHeartArm": heart_arm,
    "EmberHeartLeg": heart_leg,
    "EmberBasalt": basalt,
    "EmberForge": forge,
    "EmberBasin": basin,
    "EmberMould": mould,
    "EmberAnvil": anvil,
}


def pictures(out, made, want):
    YELLOW, RED = rgb(255, 220, 130), rgb(255, 70, 90)
    views = {"front": (0.0, 0.12, -1), "side": (0.75, 0.35, -1), "back": (-0.6, 0.4, 1)}
    if "cinder" in want:
        coal = rgb(150, 144, 146) * rgb(64, 44, 44) * 2.2
        legs = [tinted(made["EmberLeg"], coal / rgb(150, 144, 146)).moved((x, 0, z)) for x in (-2.4, 2.4) for z in (-1, 3)]
        all_ = [tinted(made[n], CINDER_TINT) for n in ("EmberCinderBody", "EmberCinderHead", "EmberCinderJaw")] + legs
        all_ += [glow((-1.45, 5.65, -4.95), (0.85, 0.85, 0.85), YELLOW), glow((1.4, 5.6, -5.0), (0.62, 0.62, 0.62), YELLOW)]
        all_ += [glow((0, 9.0, -2.9), (0.95, 1.9, 0.95), HOT), glow((0, 3.9, -3.6), (1.5, 0.4, 1.1), HOT)]
        all_ += [glow((0.3, 4.6, 0.9), (2.3, 2.0, 2.6), HOT)]
        for name, eye in views.items():
            look(f"{out}/cinder_{name}.png", *all_, eye=eye, size=560)
    if "hulk" in want:
        foot = tinted(made["EmberLeg"], rgb(70, 62, 66) * 1.3)
        legs = [type(foot)(foot.V * np.array([3.4, 2.6, 3.4]) + np.array([x, 0, 1]), foot.T, foot.N, foot.C) for x in (-5.4, 5.4)]
        shield = made["EmberMould"]
        shield = type(shield)(shield.V * np.array([1.4, 0.68, 0.7]), shield.T, shield.N, shield.C * rgb(96, 92, 104))
        all_ = [tinted(made[n], HULK_TINT) for n in ("EmberHulkBody", "EmberHulkHead")] + legs
        all_ += [tinted(made["EmberHulkArm"], HULK_TINT).moved((x, 14, 2)) for x in (-10, 10)]
        all_ += [shield.moved((0, 2.2, -7.4), rot=(-6, 0, 0))]
        all_ += [glow((-1.5, 22.5, -6.4), (0.85, 0.6, 0.5), HOT), glow((1.4, 22.5, -6.4), (0.6, 0.6, 0.5), HOT)]
        all_ += [glow((0, 10.8, 9.5), (4.4, 0.7, 0.8), HOT)]
        for name, eye in views.items():
            look(f"{out}/hulk_{name}.png", *all_, eye=eye, size=640)
    if "heart" in want:
        all_ = [tinted(made[n], HEART_TINT) for n in ("EmberHeartTorso", "EmberHeartHead")]
        all_ += [tinted(made["EmberHeartArm"], HEART_TINT).moved((x, 30, 0), rot=(0, 0, 5 * np.sign(x))) for x in (-13.4, 13.4)]
        all_ += [tinted(made["EmberHeartLeg"], HEART_TINT).moved((x, 0, 0)) for x in (-5.3, 5.3)]
        all_ += [glow((-2.5, 35.5, -5.0), (1.25, 0.6, 0.5), RED), glow((2.5, 35.5, -5.0), (1.25, 0.6, 0.5), RED)]
        all_ += [glow((0, 23, 0.2), (1.7, 2.3, 1.7), RED)]
        for name, eye in views.items():
            look(f"{out}/heart_{name}.png", *all_, eye=eye, size=760)
    if "scene" in want:
        iron = made["EmberMould"].tinted(lambda V, N, C: C * rgb(110, 104, 120))
        for name, mesh in (("basalt", made["EmberBasalt"]), ("forge", made["EmberForge"]), ("basin", made["EmberBasin"]), ("mould", iron), ("anvil", made["EmberAnvil"])):
            look(f"{out}/{name}_front.png", mesh, eye=(0.15, 0.3, -1), size=520)
            look(f"{out}/{name}_side.png", mesh, eye=(0.8, 0.6, -1), size=520)


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else None
    want = sys.argv[2:] or ["cinder", "hulk", "heart", "scene"]
    need = {"cinder": ("Cinder", "Leg"), "hulk": ("Hulk", "Leg", "Mould"), "heart": ("Heart",), "scene": ("Basalt", "Forge", "Basin", "Mould", "Anvil")}
    made, total = {}, 0
    for name, maker in MAKERS.items():
        if any(key in name for group in want for key in need[group]):
            made[name] = maker()
            export(name, made[name])
            total += len(made[name].T)
    print(f"{len(made)} sculptures, {total} triangles")
    if out:
        pictures(out, made, want)
