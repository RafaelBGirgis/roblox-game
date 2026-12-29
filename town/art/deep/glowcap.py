"""Glowcap Hollows, level 3 of the Deep: its creatures, its guardian Mother Morel, and the mushrooms that grow there.

    python3 art/deep/glowcap.py [folder for pictures]     (from the town folder; writes src/shared/Meshes/Glowcap*.luau)

Creatures are sculpted where they stand in their model (feet at y = 0, looking towards -Z), so the game places every part
at (0, 0, 0); arms, roots and tufts are sculpted around their own joint. Most are painted for a tint: the game multiplies
the paint with the colour named beside each (`under`), so that a hit can still flash them white.
"""
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import numpy as np
from sculpt import Sculpt, export, look, merge, mix, rgb, sm

os.environ["SCULPT_SOURCE"] = "art/deep/glowcap.py"

WHITE = rgb(255, 255, 255)
STEM = rgb(142, 164, 204)
DARK = rgb(26, 22, 44)
SPORE, PINK = rgb(170, 255, 190), rgb(255, 170, 230)
# As Config/Deep/Glowcap has them
PUFF = rgb(226, 214, 236)
CAPMOTHER = rgb(92, 70, 150)
HIDE = rgb(150, 120, 96)
PALE = rgb(232, 222, 200)


def lighter(color, by):
    """DeepModels.Shade with a positive amount"""
    return color + (WHITE - color) * by


def under(tint, C):
    """The paint that shows as C when the game multiplies it with `tint`"""
    return np.clip(C / np.maximum(tint, 1e-3), 0, 1)


def near(c, p, r):
    """1 at the point p, 0 from r studs away"""
    return 1 - sm(r * 0.55, r, np.linalg.norm(c.P - np.array(p, np.float32), axis=1))


def grid(s):
    return np.meshgrid(*s.ax, indexing="ij", sparse=True)


# Puffling ---------------------------------------------------------------------------------------------------------
PUFF_PORES = ((-3, 9.6, -1, 1.0), (2.6, 9.9, 1.6, 1.2), (3.6, 6.6, -1.6, 0.85), (-3.4, 5.6, 2.2, 0.9))


def puffling_body():
    """A round puffball with fat cheeks, a pout and a chimney that leans. Tint: the Puffling's colour."""
    s = Sculpt((-5.4, 2.4, -5.4), (5.4, 13.4, 5.4), vox=0.3, seed=3)
    s.ell((0, 7.0, 0), (4.3, 3.9, 4.3))
    s.ell((0, 5.6, 0.2), (4.2, 2.6, 4.2), k=1.6)
    # Cheeks
    s.ball((-2.9, 5.7, -2.7), 1.7, k=1.4)
    s.ball((2.9, 5.7, -2.7), 1.7, k=1.4)
    # The chimney it puffs from, with a fat lip
    s.cap((0.3, 10.0, 0.2), (1.3, 12.2, 0.5), 2.1, 1.7, k=1.3)
    s.ell((1.4, 12.3, 0.5), (2.3, 0.8, 2.3), k=0.5, rot=(0, 0, -22))
    s.cap((0.9, 11.2, 0.4), (1.9, 13.8, 0.7), 1.1, 1.3, k=0.3, cut=True)
    # Eyes, the left one larger, and a small round mouth
    s.ell((-1.9, 7.7, -4.3), (1.5, 1.6, 1.1), k=0.4, cut=True)
    s.ell((1.9, 7.6, -4.3), (1.25, 1.35, 1.1), k=0.4, cut=True)
    s.ell((0, 5.5, -4.7), (1.0, 0.7, 1.0), k=0.4, cut=True)
    # Pores, where its spores glow
    for x, y, z, r in PUFF_PORES:
        out = np.array((x, y - 7, z)) / np.linalg.norm((x, y - 7, z))
        s.ball(np.array((x, y, z)) + out * r * 0.9, r * 1.0, k=0.4, cut=True)

    def paint(c):
        C = np.broadcast_to(PUFF, (len(c.P), 3)) * (0.97 + 0.03 * c.w)[:, None]
        C = mix(C, PUFF * rgb(196, 188, 230), sm(0.1, 0.9, -c.up))
        C = mix(C, rgb(222, 166, 204), np.maximum(near(c, (-3.2, 5.6, -3.9), 2.0), near(c, (3.2, 5.6, -3.9), 2.0)) * 0.85)
        C = mix(C, PUFF * 0.5, sm(10.9, 12.6, c.P[:, 1]))
        C = mix(C, rgb(70, 52, 96), np.maximum(near(c, (-1.9, 7.7, -3.7), 1.5), near(c, (1.9, 7.6, -3.7), 1.3)))
        C = mix(C, rgb(96, 50, 84), near(c, (0, 5.5, -4.2), 0.9))
        for x, y, z, r in PUFF_PORES:
            C = mix(C, PUFF * 0.6, near(c, (x, y, z), r * 1.3))
        return under(PUFF, C)

    return s.mesh(tris=450, paint=paint, ao=0.45)


def puffling_tuft():
    """Threads that trail below it, around the knot they hang from: about 3.6 long. Tint: the stems' colour."""
    s = Sculpt((-1.3, -4.0, -0.9), (1.3, 0.5, 1.9), vox=0.14, seed=5)
    s.ball((0, 0, 0), 0.55)
    s.path(((0, 0, 0), (-0.5, -1.4, 0.3), (-0.3, -2.6, 0.9), (-0.6, -3.5, 1.2)), (0.34, 0.26, 0.22, 0.3), k=0.3)
    s.path(((0, 0, 0), (0.5, -1.2, 0.2), (0.7, -2.4, 0.5)), (0.32, 0.24, 0.3), k=0.3)
    s.ball((-0.6, -3.5, 1.2), 0.42, k=0.2)
    s.ball((0.7, -2.5, 0.5), 0.4, k=0.2)
    return s.mesh(tris=130, paint=lambda c: under(STEM, mix(STEM, STEM * 0.6, sm(-0.5, -3.6, c.P[:, 1]))), ao=0.3)


# Capmother --------------------------------------------------------------------------------------------------------
def capmother_body():
    """A stem in a scalloped skirt with a kind, sleepy face, and two little ones at her hem. Tint: the stems' colour."""
    s = Sculpt((-6.6, -0.6, -6.6), (6.6, 13, 6), vox=0.34, seed=4)
    s.ell((0, 2.6, 0), (4.9, 3.6, 4.9))
    for i in range(8):
        a = i / 8 * math.tau + 0.3
        s.ball((math.cos(a) * 4.3, 1.1, math.sin(a) * 4.3), 1.55 + 0.25 * math.sin(i * 2.3), k=1.0)
    s.cap((0, 4, 0), (0, 12.2, 0), 3.0, 2.5, k=2.2)
    # A veil around her middle and a face that stands out
    s.ell((0, 5.9, 0), (4.1, 0.75, 4.1), k=0.9)
    s.ell((0, 9.4, -0.6), (3.1, 2.5, 2.7), k=1.2)
    s.ell((-1.35, 9.9, -3.4), (1.1, 1.2, 0.9), k=0.4, cut=True)
    s.ell((1.35, 9.9, -3.4), (1.1, 1.2, 0.9), k=0.4, cut=True)
    s.ell((0, 8.1, -3.5), (0.8, 0.45, 0.8), k=0.4, cut=True)
    # Her little ones: one with a cap of its own, one that waits for a light
    s.cap((-4.5, 0, -4.0), (-4.8, 3.0, -4.3), 0.75, 0.6, k=0.6)
    s.ell((-4.85, 3.5, -4.35), (1.7, 0.95, 1.7), k=0.4, rot=(0, 0, 12))
    s.cap((4.7, 0, -3.3), (4.9, 2.2, -3.4), 0.65, 0.5, k=0.6)
    s.cut_below(0)
    s.lumps(0.1, 2.5)

    def paint(c):
        y = c.P[:, 1]
        C = np.broadcast_to(STEM, (len(c.P), 3)) * (0.86 + 0.05 * c.w + 0.14 * sm(2, 10, y))[:, None]
        C = mix(C, STEM * 0.7, sm(1.6, 0.2, y) * 0.8)
        C = mix(C, rgb(140, 124, 196), np.maximum(near(c, (-2.3, 8.5, -2.6), 1.3), near(c, (2.3, 8.5, -2.6), 1.3)) * 0.8)
        C = mix(C, rgb(40, 36, 76), np.maximum(near(c, (-1.35, 9.9, -3.0), 1.2), near(c, (1.35, 9.9, -3.0), 1.2)))
        C = mix(C, rgb(84, 50, 96), near(c, (0, 8.1, -3.2), 0.8))
        C = mix(C, CAPMOTHER, near(c, (-4.85, 3.7, -4.35), 2.1) * sm(2.7, 3.1, y))
        return under(STEM, C)

    return s.mesh(tris=460, paint=paint, ao=0.5)


CAPMOTHER_SPOTS = ((-4.6, 16.0, -3.6, 1.3), (4.8, 15.6, 2.6, 1.5), (1.0, 18.4, 0.6, 1.2))


def capmother_cap():
    """A wide hat that droops at the sides and lifts in front like a bonnet. Tint: her colour, 30% lighter."""
    tint = lighter(CAPMOTHER, 0.3)
    s = Sculpt((-9.6, 10, -9.6), (9.6, 19.6, 9.6), vox=0.4, seed=7)
    s.ell((0, 14.2, 0), (8.3, 3.3, 8.3))
    s.ell((0.6, 16.8, 0.4), (4.4, 2.3, 4.4), k=2.0)
    # The rim hangs in lobes, lowest at her left side and behind
    for i in range(10):
        a = i / 10 * math.tau + 0.2
        x, z = math.cos(a) * 7.5, math.sin(a) * 7.5
        low = 12.9 - 1.3 * sm(-0.2, 0.9, z / 7.5) - 0.9 * sm(0.3, 1, -x / 7.5) + 1.0 * sm(0.5, 1, -z / 7.5)
        s.ball((x, low, z), 1.6 + 0.3 * math.sin(i * 1.9), k=1.6)
    s.ell((0, 11.6, 0), (6.6, 2.6, 6.6), k=1.0, cut=True)
    for x, y, z, r in CAPMOTHER_SPOTS:
        s.ell((x, y, z), (r * 1.25, r * 0.8, r * 1.25), k=0.7)
        s.ell((x, y + r * 0.55, z), (r * 0.95, r * 0.6, r * 0.95), k=0.3, cut=True)
    s.lumps(0.14, 3)

    def paint(c):
        C = np.broadcast_to(CAPMOTHER, (len(c.P), 3)) * (0.95 + 0.1 * c.w)[:, None]
        C = mix(C, lighter(CAPMOTHER, 0.26), sm(15.2, 18.2, c.P[:, 1]) * sm(0, 0.6, c.up))
        C = mix(C, lighter(CAPMOTHER, 0.3), sm(0.5, 0.62, c.w) * sm(0.2, 0.7, c.up) * 0.8)
        C = mix(C, CAPMOTHER * 0.5, sm(0.0, 0.8, -c.up))
        return under(tint, C)

    return s.mesh(tris=470, paint=paint, ao=0.5)


def capmother_arm():
    """A soft arm around its shoulder, reaching forward and down to cradle a light, with a mitten of a hand. Tint: the
    stems' colour."""
    s = Sculpt((-1.8, -3.6, -6.4), (1.8, 1.4, 1.4), vox=0.2, seed=2)
    s.path(((0, 0, 0), (0, -0.2, -2.2), (0, -1.3, -4.2)), (1.3, 1.15, 1.05), k=0.8)
    s.ell((0, -1.7, -4.9), (1.35, 1.0, 1.4), k=0.6)
    return s.mesh(tris=150, paint=lambda c: under(STEM, STEM * (0.8 + 0.18 * sm(-5.5, 0, c.P[:, 2]))[:, None] * WHITE), ao=0.3)


# Mother Morel -----------------------------------------------------------------------------------------------------
def surface(s, y, angle, lean=0.0, start=15.0):
    """Where a ray towards the axis at height y first meets the clay, and its direction outwards"""
    out = np.array((math.sin(angle), 0, -math.cos(angle)))
    r = start
    while r > 0 and s.sample([np.array((0, y, lean)) + out * r])[0] > 0:
        r -= 0.15
    return np.array((0, y, lean)) + out * r, out


def pit(s, at, out, wide, tall, deep):
    yaw = math.degrees(math.atan2(out[0], out[2]))
    s.ell(at + out * deep * 0.1, (wide, tall, deep), k=0.25, cut=True, rot=(0, yaw, 0))


def morel_cap():
    """The honeycomb cap in three storeys, bent back at the tip, with brows over the eyes. Tint: her colour, 30% lighter.
    Returns the mesh and where her six glowing pits are."""
    tint = lighter(HIDE, 0.3)
    s = Sculpt((-13, 15.5, -13), (13, 45, 14), vox=0.55, seed=11)
    s.ell((0, 24, 0), (11, 6.6, 11))
    s.ell((0, 31, 0.6), (8.6, 6.2, 8.6), k=3)
    s.ell((0, 37.2, 1.4), (5.5, 5.2, 5.5), k=3, rot=(8, 0, 0))
    s.path(((0, 38, 1.4), (0.9, 41.4, 2.6), (2.4, 43.0, 3.8)), (3.6, 2.6, 1.7), k=2)
    # A rim that hangs over the stem, and the hollow under it
    for i in range(11):
        a = i / 11 * math.tau
        front = sm(0.3, 0.9, -math.sin(a))
        s.ball((math.cos(a) * 9.6, 19.4 + 0.5 * math.sin(i * 2.1) + 1.6 * front, math.sin(a) * 9.6), 2.1 - 0.6 * front, k=2)
    s.ell((0, 17.2, 0), (9.0, 2.6, 9.0), k=1, cut=True)
    # Brows that slant down to the middle, over deep sockets
    for side in (-1, 1):
        s.ell((side * 4.5, 23.6, -9.4), (3.1, 1.1, 1.8), k=1.2, rot=(0, 0, side * 16))
        s.ell((side * 4.2, 21.3, -9.6), (2.7, 2.0, 1.9), k=0.5, cut=True, rot=(0, 0, side * 14))
    whole = s.d.copy()
    glows = []
    for index in range(2, 8):
        angle, y, r = index * 2.4, 23 + index * 2, 10.6 - index * 0.95
        x, z = math.sin(angle) * r, -abs(math.cos(angle)) * r
        lean = 1.5 * sm(26, 40, y)
        s2 = Sculpt.__new__(Sculpt)
        s2.__dict__.update(s.__dict__)
        s2.d = whole
        at, out = surface(s2, y, math.atan2(x, -(z - lean)), lean)
        glows.append(at - out * 1.1)
        pit(s, at, out, 2.3, 2.9, 2.4)
    pits = list(glows)
    for row, y in enumerate((23.4, 27.2, 31.0, 34.8, 38.4)):
        lean = 1.5 * sm(26, 40, y)
        s2.d = whole
        radius = np.linalg.norm(surface(s2, y, 1.0, lean)[0] - (0, y, lean))
        count = max(4, round(math.tau * radius / 5.0))
        for i in range(count):
            angle = (i + 0.5 * (row % 2)) / count * math.tau + 0.2 * row
            at, out = surface(s2, y, angle, lean)
            if min(np.linalg.norm(at - g) for g in glows) < 4.6:
                continue
            if y < 25 and out[2] < -0.45:
                continue  # her brow
            pit(s, at, out, 2.0 * s.rnd.uniform(0.85, 1.1), 2.9 * s.rnd.uniform(0.85, 1.1), 2.0)
            pits.append(at - out * 0.8)
    pits = np.array(pits, np.float32)

    def paint(c):
        y = c.P[:, 1]
        C = np.broadcast_to(HIDE, (len(c.P), 3)) * (1 + 0.08 * c.w)[:, None]
        C = mix(C, lighter(HIDE, 0.28), sm(0.75, 1.0, c.ao) * sm(-0.2, 0.6, c.up) * 0.8)
        deep = np.min(np.linalg.norm(c.P[:, None, :] - pits[None], axis=2), axis=1)
        C = mix(C, HIDE * rgb(96, 70, 84), sm(2.1, 1.0, deep))
        C = mix(C, HIDE * 0.5, sm(19.5, 17.5, y) * sm(0.2, 0.9, -c.up))
        C = C * (0.86 + 0.14 * sm(18, 42, y))[:, None]
        return under(tint, C)

    return s.mesh(tris=1500, paint=paint, ao=0.6), glows


def morel_body():
    """A stem as thick as a tower in a skirt of roots, with a wide mouth and a hollow for the light in her belly.
    Tint: pale, rgb(232, 222, 200)."""
    s = Sculpt((-13.5, -0.6, -13.5), (13.5, 22, 13.5), vox=0.6, seed=6)
    s.cap((0, 3, 0), (0, 20, 0), 6.2, 5.4)
    s.ell((0, 14.6, 0), (8.6, 5.3, 8.2), k=3)
    s.ell((0, 3.4, 0), (9.2, 4.2, 9.2), k=3)
    for i, a in enumerate((0.25, 1.2, 1.95, 2.9, 4.1, 4.75, 5.55)):
        far = 11.6 + 0.8 * math.sin(i * 1.7)
        ca, sa = math.cos(a), math.sin(a)
        s.path(((ca * 5.5, 6, sa * 5.5), (ca * 9.4, 2.4, sa * 9.4), (ca * far, 0.7, sa * far)), (2.9, 2.3, 1.5), k=2.4)
    # The mouth, a little lopsided, with a fat upper lip; and the hollow under it
    s.ell((0, 18.3, -7.3), (5.4, 0.9, 1.6), k=1.2, rot=(0, 0, 3))
    s.ell((0, 16.8, -8.6), (4.6, 1.4, 2.4), k=0.6, cut=True, rot=(0, 0, 3))
    s.ball((0, 13, -6.6), 3.5, k=1.5)
    s.ball((0, 13, -8.4), 2.75, k=0.5, cut=True)
    s.cut_below(0)
    # Folds down the stem
    X, Y, Z = grid(s)
    fold = np.cos(np.arctan2(Z, X) * 9 + Y * 0.12) * sm(9.5, 6, np.abs(Y - 9) + 0 * X) * sm(-4, -7, Z + 0 * X + 12 * (np.abs(Y - 13) < 0))
    s.d += (0.35 * fold * sm(2, 6, Y + 0 * X) * sm(13, 9, Y + 0 * X)).astype(np.float32)
    s.lumps(0.2, 4)

    def paint(c):
        y = c.P[:, 1]
        C = np.broadcast_to(PALE, (len(c.P), 3)) * (0.9 + 0.06 * c.w + 0.1 * sm(4, 16, y))[:, None]
        C = mix(C, PALE * rgb(150, 132, 120), sm(5, 0.5, y) * 0.9)
        C = mix(C, PALE * rgb(196, 176, 170), 1 - sm(0.3, 0.75, c.ao))
        C = mix(C, rgb(70, 40, 52), near(c, (0, 16.8, -7.2), 3.8) * sm(0.2, -0.3, c.N[:, 2] * 0 + (c.ao - 0.6)))
        C = mix(C, rgb(60, 110, 96), near(c, (0, 13, -7.4), 3.0) * 0.8)
        return under(PALE, C)

    return s.mesh(tris=800, paint=paint, ao=0.55)


def morel_arm():
    """An arm around its shoulder that hangs down 14, with a small morel for a fist. Tint: pale, as her body."""
    s = Sculpt((-4.4, -15, -6), (4.4, 3.2, 3.2), vox=0.42, seed=9)
    s.ball((0, 0, 0), 2.9)
    s.path(((0, 0, 0), (0, -5.5, -0.7), (0, -10, -1.5)), (2.5, 1.9, 2.0), k=1.2)
    s.ell((0, -11.4, -1.6), (3.7, 2.7, 3.7), k=0.8)
    s.ell((0, -14.6, -1.6), (3.1, 1.9, 3.1), k=0.6, cut=True)
    for i in range(6):
        a = i / 6 * math.tau + 0.5
        out = np.array((math.cos(a), 0.25, math.sin(a)))
        out /= np.linalg.norm(out)
        pit(s, np.array((0, -11.0, -1.6)) + out * 3.5, out, 1.0, 1.2, 0.9)

    def paint(c):
        y = c.P[:, 1]
        C = mix(PALE * (0.9 + 0.06 * c.w)[:, None], HIDE, sm(-8.6, -9.4, y))
        C = mix(C, HIDE * 0.55, sm(-9.4, -10, y) * (1 - sm(0.35, 0.8, c.ao)))
        return under(PALE, C)

    return s.mesh(tris=300, paint=paint, ao=0.5)


def morel_root():
    """A root she walks on: it lies on the ground, 10 long, with its toes towards -Z. Tint: her colour."""
    s = Sculpt((-3, -0.5, -5.6), (3, 4.4, 5.4), vox=0.3, seed=8)
    s.path(((0, 2.2, 4.2), (0.2, 1.8, 0), (-0.2, 1.1, -4.0)), (1.8, 2.1, 1.3), k=1)
    s.path(((0, 1.6, -0.6), (-1.7, 0.9, -3.6)), (1.4, 0.9), k=0.8)
    s.path(((0, 1.6, 0), (1.7, 0.8, -2.6)), (1.4, 0.95), k=0.8)
    s.cut_below(0)
    s.lumps(0.12, 2)
    return s.mesh(tris=150, paint=lambda c: under(HIDE, HIDE * (0.52 + 0.2 * np.clip(c.up, 0, 1) + 0.05 * c.w)[:, None] * WHITE), ao=0.4)


def morel_jaw():
    """Her lower lip with two blunt teeth, where it sits in her face. As painted."""
    s = Sculpt((-5.4, 14.4, -10.6), (5.4, 18.4, -5.6), vox=0.22, seed=1)
    s.ell((0, 15.7, -8.1), (4.9, 1.05, 2.0), rot=(0, 0, 3))
    s.cap((-2.2, 16.2, -9.0), (-2.3, 17.4, -9.1), 0.85, 0.65, k=0.3)
    s.cap((1.9, 16.3, -9.0), (2.0, 17.2, -9.1), 0.8, 0.6, k=0.3)

    def paint(c):
        return mix(HIDE * 0.6, rgb(255, 244, 214), sm(16.6, 16.85, c.P[:, 1]) * sm(-8.5, -8.8, c.P[:, 2]))

    return s.mesh(tris=150, paint=paint, ao=0.3)


def guardian():
    cap, glows = morel_cap()
    print("Mother Morel's glowing pits:", ", ".join(f"Vector3.new({x:.1f}, {y:.1f}, {z:.1f})" for x, y, z in glows))
    return {
        "GlowcapMorelBody": morel_body(),
        "GlowcapMorelCap": cap,
        "GlowcapMorelArm": morel_arm(),
        "GlowcapMorelRoot": morel_root(),
        "GlowcapMorelJaw": morel_jaw(),
    }, glows


def creatures():
    return {
        "GlowcapPufflingBody": puffling_body(),
        "GlowcapPufflingTuft": puffling_tuft(),
        "GlowcapCapmotherBody": capmother_body(),
        "GlowcapCapmotherCap": capmother_cap(),
        "GlowcapCapmotherArm": capmother_arm(),
    }


# What grows there ---------------------------------------------------------------------------------------------------
# Caps, shelves, the ring and the bells are painted in greys: the game gives each its colour, 35% lighter (see Glowcap.luau).
def cap_paint(c, rim_from, radius):
    far = np.sqrt(c.P[:, 0] ** 2 + c.P[:, 2] ** 2) / radius
    C = np.broadcast_to(rgb(170, 178, 196), (len(c.P), 3)) * (1 + 0.07 * c.w)[:, None]
    C = mix(C, rgb(214, 220, 232), sm(0.5, 1.0, c.up) * 0.6)
    C = mix(C, rgb(236, 240, 250), sm(rim_from, 1.0, far) * sm(-0.5, 0.2, c.up) * 0.7)
    return mix(C, rgb(96, 104, 132), sm(0.1, 0.7, -c.up))


def cap():
    """A domed cap 20 across with a rolled rim and gills, around the middle of its dome (the top is 4.6 above)."""
    s = Sculpt((-11, -4, -11), (11, 5.2, 11), vox=0.42, seed=12)
    s.ell((0, -0.9, 0), (9.8, 5.4, 9.8))
    s.ell((1.3, 1.4, 0.9), (5.6, 3.2, 5.6), k=3)
    for i in range(12):
        a = i / 12 * math.tau
        s.ball((math.cos(a) * 9.0, -2.3 + 0.5 * math.sin(i * 2.6), math.sin(a) * 9.0), 1.5 + 0.25 * math.sin(i * 1.7), k=1.5)
    s.ell((0, -4.0, 0), (8.5, 3.6, 8.5), k=0.8, cut=True)
    # A bite out of the rim
    s.ball((-8.6, -2.6, -6.0), 2.4, k=1.2, cut=True)
    X, Y, Z = grid(s)
    far = np.sqrt(X * X + Z * Z) + 0 * Y
    gills = np.cos(np.arctan2(Z, X) * 11 + 0 * Y) * sm(0.6, -0.4, Y + 0 * X) * sm(8.6, 7.4, far) * sm(1.5, 3, far)
    s.d += (0.45 * gills).astype(np.float32)
    s.lumps(0.2, 4)
    # Pale warts on top, large and small
    warts = []
    for a, far, size in ((0.4, 3.0, 1.7), (1.9, 6.4, 1.3), (2.8, 2.6, 1.0), (3.7, 6.8, 1.6), (4.6, 4.2, 1.2), (5.5, 7.0, 1.1), (0.9, 7.4, 1.0), (5.9, 1.2, 0.8)):
        x, z = math.cos(a) * far, math.sin(a) * far
        y = 6.0
        while y > -3 and s.sample([(x, y, z)])[0] > 0:
            y -= 0.1
        s.ell((x, y, z), (size, size * 0.5, size), k=0.5)
        warts.append((x, y + size * 0.3, z, size))

    def paint(c):
        C = cap_paint(c, 0.86, 10)
        for x, y, z, size in warts:
            C = mix(C, WHITE, near(c, (x, y, z), size * 1.5))
        return C

    return s.mesh(tris=600, paint=paint, ao=0.55)


def stem():
    """A fat stem 10 high on a bulb of a foot, with a ring where the cap once sat. As painted; the game stretches it."""
    s = Sculpt((-3.2, -0.5, -3.2), (3.2, 10.6, 3.2), vox=0.26, seed=13)
    s.path(((0, 0.6, 0), (0.35, 5, 0.2), (0, 10.2, 0)), (2.0, 1.45, 1.2), k=1)
    s.ell((0, 1.0, 0), (2.8, 1.6, 2.8), k=1.4)
    s.ell((0.2, 7.3, 0.1), (2.05, 0.4, 2.05), k=0.7, rot=(6, 0, -5))
    s.cut_below(0)
    s.lumps(0.12, 2)

    def paint(c):
        y = c.P[:, 1]
        C = np.broadcast_to(STEM, (len(c.P), 3)) * (0.78 + 0.06 * c.w + 0.24 * sm(0, 10, y))[:, None]
        C = mix(C, STEM * rgb(150, 150, 190), sm(2.4, 0.2, y) * 0.8)
        return mix(C, lighter(STEM, 0.35), near(c, (0, 7.3, 0), 2.6) * sm(0.2, 0.8, c.up))

    return s.mesh(tris=240, paint=paint, ao=0.45)


def shelf():
    """A bracket that grows out of a wall, 14 wide: its back half is in the wall (+Z), and a small one grows under it."""
    s = Sculpt((-7.6, -3.4, -6.4), (7.6, 2.4, 6), vox=0.3, seed=14)
    s.ell((0, 0, 0), (7, 1.3, 5.6))
    s.ell((0.6, 0.6, 2.2), (4.8, 1.5, 3.4), k=1.2)
    for i in range(8):
        a = math.pi + (i + 0.5) / 8 * math.pi
        s.ball((math.cos(a) * 6.3, -0.2 + 0.25 * math.sin(i * 2.2), math.sin(a) * 5.0), 1.05 + 0.2 * math.sin(i * 1.3), k=1.0)
    s.ell((0, -1.9, -0.6), (6.0, 1.3, 4.8), k=0.5, cut=True)
    s.ell((-3.4, -2.0, 0.6), (3.4, 0.8, 3.6), k=0.4)
    s.ell((-3.4, -3.0, 0.2), (2.8, 0.7, 3.0), k=0.4, cut=True)
    s.lumps(0.12, 2.5)

    def paint(c):
        far = np.sqrt((c.P[:, 0] / 7.3) ** 2 + (np.minimum(c.P[:, 2], 0) / 6.0) ** 2)
        C = cap_paint(c, 2, 1)
        # A pale edge and darker rings of growth
        C = C * (0.9 + 0.1 * np.cos(far * 16))[:, None]
        return mix(C, rgb(240, 244, 250), sm(0.8, 0.95, far) * sm(-0.6, 0.1, c.up) * 0.85)

    return s.mesh(tris=320, paint=paint, ao=0.5)


def basin():
    """A ring of worn stones around a hollow, 24 across; the middle 13 are open for water or a light. Pale, for a tint."""
    s = Sculpt((-13, -0.5, -13), (13, 3.4, 13), vox=0.36, seed=15)
    r = s.rnd
    X, Y, Z = grid(s)
    far = np.sqrt(X * X + Z * Z)
    s.d = (np.sqrt((far - 9.2) ** 2 + (Y * 2.4) ** 2) - 2.3).astype(np.float32)
    for i in range(12):
        a = i / 12 * math.tau + r.uniform(-0.12, 0.12)
        size = r.uniform(1.7, 2.9)
        s.ell((math.cos(a) * r.uniform(8.6, 9.8), size * 0.4, math.sin(a) * r.uniform(8.6, 9.8)), (size * 1.25, size * 0.8, size), k=0.7, rot=(r.uniform(-12, 12), -math.degrees(a) + 90, r.uniform(-12, 12)))
    s.cut_below(0)
    s.lumps(0.15, 2.5)

    def paint(c):
        far = np.sqrt(c.P[:, 0] ** 2 + c.P[:, 2] ** 2)
        C = np.broadcast_to(rgb(232, 230, 226), (len(c.P), 3)) * (0.82 + 0.12 * c.w + 0.14 * np.clip(c.up, 0, 1))[:, None]
        C = mix(C, rgb(150, 150, 150), sm(1.0, 0.2, c.P[:, 1]) * 0.7)
        # Damp towards the water
        return mix(C, rgb(120, 126, 132), sm(8.4, 6.8, far) * 0.6)

    return s.mesh(tris=440, paint=paint, ao=0.55)


RING = 9


def ring():
    """A fairy ring: seven toadstools of all sizes in a circle 18 across, each leaning its own way."""
    s = Sculpt((-12.4, -0.5, -12.4), (12.4, 8.6, 12.4), vox=0.3, seed=16)
    r = s.rnd
    caps = []
    for i in range(7):
        a = i / 7 * math.tau
        x, z = math.cos(a) * RING, math.sin(a) * RING
        tall, wide = (5.6, 3.2, 7.0, 2.6, 4.6, 6.2, 3.6)[i], (2.5, 1.9, 2.9, 1.7, 2.3, 2.6, 2.0)[i]
        lean = np.array((math.cos(a) + r.uniform(-0.5, 0.5), 0, math.sin(a) + r.uniform(-0.5, 0.5))) * tall * 0.16
        top = np.array((x, tall, z)) + lean
        s.path(((x, 0.4, z), (x + lean[0] * 0.3, tall * 0.5, z + lean[2] * 0.3), top), (0.95, 0.7, 0.65), k=0.6)
        s.ball((x, 0.5, z), 1.15, k=0.7)
        s.ell(top + (0, wide * 0.1, 0), (wide, wide * 0.62, wide), k=0.4)
        s.ell(top - (0, wide * 0.6, 0), (wide * 0.85, wide * 0.5, wide * 0.85), k=0.3, cut=True)
        s.cap(top - (0, wide * 0.9, 0), top, 0.65, 0.65, k=0.3)
        caps.append((top, wide))
    s.cut_below(0)

    def paint(c):
        C = np.broadcast_to(rgb(176, 200, 240), (len(c.P), 3)) * (0.8 + 0.2 * sm(0, 5, c.P[:, 1]))[:, None]
        for top, wide in caps:
            d = np.linalg.norm((c.P - top) / (wide * 1.15, wide * 0.85, wide * 1.15), axis=1)
            on = sm(1.0, 0.9, d) * sm(-wide * 0.42, -wide * 0.3, c.P[:, 1] - top[1])
            C = mix(C, cap_paint(c, 2, 1) * rgb(255, 236, 250), on)
        return C

    return s.mesh(tris=560, paint=paint, ao=0.5)


def bell():
    """A bell of a cap that hangs open downwards, 6 across and 7 high, around its middle; its knob is on top."""
    s = Sculpt((-3.6, -3.6, -3.6), (3.6, 4.2, 3.6), vox=0.2, seed=17)
    s.cap((0, 1.9, 0), (0, -1.4, 0), 1.5, 2.35)
    s.ell((0, -2.3, 0), (3.0, 0.8, 3.0), k=1.0)
    s.cap((0, 1.2, 0), (0, -4.2, 0), 0.9, 2.5, k=0.3, cut=True)
    s.ball((0, 3.5, 0), 0.7, k=0.6)
    # Its lip waves
    X, Y, Z = grid(s)
    s.d += (0.22 * np.cos(np.arctan2(Z, X) * 5 + 0 * Y) * sm(-1.2, -2.6, Y + 0 * X)).astype(np.float32)

    def paint(c):
        C = np.broadcast_to(rgb(214, 208, 196), (len(c.P), 3)) * (0.84 + 0.16 * sm(-3, 3, c.P[:, 1]))[:, None]
        C = mix(C, WHITE, sm(-1.9, -2.7, c.P[:, 1]) * 0.8)
        flat = c.P[:, (0, 2)] / np.maximum(np.linalg.norm(c.P[:, (0, 2)], axis=1, keepdims=True), 1e-3)
        return mix(C, rgb(120, 104, 90), sm(0.0, 0.5, -np.einsum("ij,ij->i", c.N[:, (0, 2)], flat)))

    return s.mesh(tris=260, paint=paint, ao=0.45)


def plants():
    return {
        "GlowcapCap": cap(),
        "GlowcapStem": stem(),
        "GlowcapShelf": shelf(),
        "GlowcapBasin": basin(),
        "GlowcapRing": ring(),
        "GlowcapBell": bell(),
    }


def bead(at, r, color):
    """A plain ball, for the glowing bits in the pictures"""
    s = Sculpt(np.array(at) - r, np.array(at) + r, vox=r / 4)
    s.ball(at, r)
    return s.mesh(tris=80, paint=lambda c: np.broadcast_to(np.asarray(color, np.float32), (len(c.P), 3)), ao=0)


def Mesh_scaled(mesh, by):
    """Stretched along the axes, as the game does with Scale"""
    made = mesh.moved()
    made.V = mesh.V * np.array(by, np.float32)
    return made


def shown(mesh, tint):
    """As the game shows it under its tint: for the pictures"""
    return mesh.tinted(lambda V, N, C: C * tint)


if __name__ == "__main__":
    made = {}
    made.update(creatures())
    more, glows = guardian()
    made.update(more)
    made.update(plants())
    for name, mesh in made.items():
        export(name, mesh)
    print("all:", sum(len(m.T) for m in made.values()), "triangles in", len(made), "meshes")
    if len(sys.argv) > 1:
        out = sys.argv[1]
        tuft = shown(made["GlowcapPufflingTuft"], STEM)
        puff = merge(shown(made["GlowcapPufflingBody"], PUFF), tuft.moved((-1.5, 3.6, 0.6)), tuft.moved((1.5, 3.6, 0.6), rot=(0, 150, 0)), tuft.moved((0, 3.4, 2), rot=(0, 40, 0)))
        puff = merge(puff, bead((-1.9, 7.7, -3.7), 1.0, DARK), bead((1.9, 7.6, -3.7), 0.85, DARK), bead((-1.6, 8.1, -4.5), 0.3, SPORE), bead((2.1, 8.0, -4.4), 0.3, SPORE), *[bead(q[:3], q[3] * 0.8, SPORE) for q in PUFF_PORES], bead((1.2, 11.7, 0.5), 0.9, SPORE))
        arm = shown(made["GlowcapCapmotherArm"], STEM)
        mother = merge(shown(made["GlowcapCapmotherBody"], STEM), shown(made["GlowcapCapmotherCap"], lighter(CAPMOTHER, 0.3)), arm.moved((-3.6, 8.6, 0), rot=(0, -24, 0)), arm.moved((3.6, 8.6, 0), rot=(0, 24, 0)))
        mother = merge(mother, bead((0, 6.8, -5.4), 1.4, PINK), bead((-1.35, 9.9, -2.9), 0.75, DARK), bead((1.35, 9.9, -2.9), 0.75, DARK), *[bead(q[:3], q[3] * 0.8, PINK) for q in CAPMOTHER_SPOTS], bead((4.9, 2.7, -3.4), 1.1, PINK))
        BLUE, PURPLE, GOLD = rgb(52, 96, 190), rgb(120, 78, 190), rgb(255, 214, 120)
        blue, purple, pink = (lighter(v, 0.35) for v in (BLUE, PURPLE, rgb(255, 150, 226)))
        C, S = made["GlowcapCap"], made["GlowcapStem"]
        row = [
            S.moved(scale=1).tinted(lambda V, N, C: C).moved((0, 0, 0)),
            Mesh_scaled(S, (2.0, 3.0, 2.0)), shown(C, blue).moved((0, 30, 0), scale=1.3),
            Mesh_scaled(S, (0.9, 0.8, 0.9)).moved((14, 0, -3)), shown(C, pink).moved((14, 8, -3), scale=0.45),
            shown(made["GlowcapShelf"], purple).moved((34, 12, 0)), shown(made["GlowcapShelf"], blue).moved((30, 24, 0), rot=(0, 12, 0), scale=1.2),
            shown(made["GlowcapBasin"], rgb(120, 130, 170)).moved((62, 0, 0)),
            shown(made["GlowcapRing"], pink).moved((92, 0, 0)),
            Mesh_scaled(S, (0.45, 1.2, 0.45)).moved((112, 0, 0)), shown(made["GlowcapBell"], GOLD).moved((112, 12, -0.6)),
        ]
        look(f"{out}/s_plants.png", *row[1:], eye=(0.25, 0.35, -1), size=1400)
        look(f"{out}/s_plants_low.png", *row[1:], eye=(0.2, -0.25, -1), size=1400)
        GLOW = rgb(120, 255, 200)
        arm, root = shown(made["GlowcapMorelArm"], PALE), shown(made["GlowcapMorelRoot"], HIDE)
        morel = [shown(made["GlowcapMorelBody"], PALE), shown(made["GlowcapMorelCap"], lighter(HIDE, 0.3)), made["GlowcapMorelJaw"]]
        for side in (-1, 1):
            morel += [arm.moved((side * 9.6, 20, 0), rot=(0, 0, side * 16)), root.moved((side * 6, 0, -7), rot=(0, side * -24, 0)), root.moved((side * 8.6, 0, 6), rot=(0, side * -150, 0))]
            morel.append(bead((side * 4.2, 21.3, -8.9), 1.6, GLOW))
        morel += [bead(g, 1.6, GLOW) for g in glows] + [bead((0, 13, -7.4), 2.5, GLOW)]
        for name, eye in (("front", (0.1, 0.15, -1)), ("side", (0.8, 0.3, -1)), ("back", (-0.6, 0.4, 1))):
            look(f"{out}/s_morel_{name}.png", *morel, eye=eye, size=900)
        for name, eye in (("front", (0.15, 0.2, -1)), ("side", (0.8, 0.35, -1))):
            look(f"{out}/s_small_{name}.png", puff.moved((-9, 0, 0)), mother.moved((6, 0, 0)), eye=eye, size=900)
