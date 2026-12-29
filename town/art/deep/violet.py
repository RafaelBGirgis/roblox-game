"""Violet Depths, level 4 of the Deep: cut crystal on rounded rock. Its creatures (Shardling, Prismback, the Unblinking),
what grows at its walls, and its landmarks.

    python3 art/deep/violet.py [folder for pictures]     (from the town folder; writes src/shared/Meshes/Violet*.luau)

Rock is sculpted round, as everywhere. Crystals are not: they are cut (see `cut`), a few flat faces with corners of
their own, so that the edges stay sharp, and painted brighter along the edges than in the middle of a face.
A creature's parts are painted in their true colours and then divided by the tint the game gives them (see TINT and
Areas/Violet): so they look as painted, and still turn white when the creature is hit.
"""
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import numpy as np
from scipy.spatial import ConvexHull
from sculpt import Mesh, Sculpt, export, look, merge, mix, rgb, sm, stone, turn

os.environ["SCULPT_SOURCE"] = "art/deep/violet.py"

DEEP, PINK, CYAN, PALE = rgb(112, 76, 176), rgb(255, 150, 240), rgb(130, 232, 255), rgb(206, 180, 255)
ROCK, NIGHT = rgb(92, 78, 124), rgb(30, 20, 52)
WHITE = np.ones(3, np.float32)
# The colours the game multiplies the creatures' parts with: halfway from their Color in Config/Deep/Violet to white
TINT = {
    "Shard": rgb(203, 184, 234),
    "Prism": rgb(162, 158, 180),
    "Eye": rgb(176, 166, 202),
    "Back": rgb(226, 214, 255),  # the prisms of the Prismback: PALE in Areas/Violet
}
LIGHT = np.array([-0.35, 0.75, -0.55])
LIGHT /= np.linalg.norm(LIGHT)


# Cut stones ---------------------------------------------------------------------------------------------------------
def cut(points, paint, rim=0.5):
    """A cut gem: the hull of `points`. Every flat face has corners of its own and one in its middle, which is darker.
    paint(P, N) gives the colours of a face; `rim`: how much brighter its edges are."""
    P = np.asarray(points, float)
    hull = ConvexHull(P)
    faces = {}
    for simplex, plane in zip(hull.simplices, hull.equations):
        faces.setdefault(tuple(np.round(plane, 2)), set()).update(int(i) for i in simplex)
    V, T, N, E = [], [], [], []
    for plane, corners in faces.items():
        n = np.array(plane[:3])
        n /= np.linalg.norm(n)
        ring = P[sorted(corners)]
        mid = ring.mean(0)
        u = ring[0] - mid
        u -= n * (u @ n)
        u /= np.linalg.norm(u)
        v = np.cross(n, u)
        ring = ring[np.argsort(np.arctan2((ring - mid) @ v, (ring - mid) @ u))]
        at, m = len(V), len(ring)
        V += list(ring)
        E += [1.0] * m
        if m == 3:
            T.append((at, at + 1, at + 2))
        else:
            V.append(mid)
            E.append(0.0)
            T += [(at + i, at + (i + 1) % m, at + m) for i in range(m)]
        N += [n] * (len(V) - at)
    V, N, E = np.array(V, np.float32), np.array(N, np.float32), np.array(E, np.float32)
    C = np.asarray(paint(V, N), np.float32)
    # Each face a little lighter or darker by where it looks, as if lit: cut stone must not look flat in flat light
    C = C * (0.74 + 0.42 * np.clip(N @ LIGHT, -0.4, 1))[:, None]
    # Edges towards the same colour at its brightest: lighter, and no greyer
    bright = C / np.maximum(C.max(1, keepdims=True), 0.05)
    C = C * (1 - rim * 0.3 * (1 - E))[:, None] + (rim * 0.6 * E)[:, None] * (bright - C)
    return Mesh(V, np.array(T), N, np.clip(C, 0, 1))


def crystal(a, b, r, base=DEEP, tip=PALE, sides=6, point=0.3, foot=0.72, flat=0.8, spin=0.0, both=False, rim=0.5):
    """A crystal from a (in the rock) to its point b, `r` thick: `base` below, `tip` above. `both`: pointed below too."""
    a, b = np.array(a, float), np.array(b, float)
    long = np.linalg.norm(b - a)
    w = (b - a) / long
    u = np.cross(w, (0, 0, 1) if abs(w[2]) < 0.9 else (1, 0, 0))
    u /= np.linalg.norm(u)
    v = np.cross(w, u)

    def ring(at, wide):
        out = []
        for k in range(sides):
            angle = spin + (k + 0.5 * (k % 2) * 0.3) / sides * math.pi * 2
            out.append(a + w * at + wide * (math.cos(angle) * u + math.sin(angle) * v * flat))
        return out

    points = ring(long * (0.16 if both else 0), r * foot) + ring(long * (1 - point), r) + [b]
    if both:
        points.append(a)

    def paint(P, N):
        t = ((P - a) @ w) / long
        return mix(base, tip, sm(0.15, 1.0, t)) * (0.62 + 0.38 * sm(0.0, 0.5, t))[:, None]

    return cut(points, paint, rim)


def under(mesh, tint):
    """So that it looks as painted when the game multiplies it with `tint`"""
    return mesh.tinted(lambda V, N, C: C / np.asarray(tint, np.float32))


def rocky(base=ROCK, low=0.0, high=8.0):
    """Rounded violet stone: darker at its foot, a little lighter on what looks up"""
    def paint(c):
        C = stone(base, dark=0.5, vary=0.14)(c)
        C = C * (0.72 + 0.28 * sm(low, high, c.P[:, 1]))[:, None]
        return C * (0.88 + 0.2 * np.clip(c.up, 0, 1))[:, None]

    return paint


def glow_near(C, P, at, near, far, color, much=0.7):
    """Light of something that glows at `at` on what is close to it"""
    d = np.linalg.norm(P - np.array(at), axis=1)
    return mix(C, color, much * (1 - sm(near, far, d)))


# Shardling ----------------------------------------------------------------------------------------------------------
def shard_body():
    """A round stone belly with a window to the light in it, and splinters on its back"""
    s = Sculpt((-4, 1.5, -4), (4, 8.5, 4.5), vox=0.3, seed=3)
    s.ell((0, 4.7, 0.3), (2.9, 2.7, 2.6))
    s.ell((0, 2.9, 0.3), (2.1, 1.2, 1.9), k=0.8)
    s.ell((-2.3, 6.0, 0.3), (1.2, 1.0, 1.2), k=0.7)
    s.ell((2.3, 5.8, 0.3), (1.3, 1.1, 1.3), k=0.7)
    s.ball((0, 5.6, 0), 1.95, k=0.2, cut=True)
    s.ball((0, 5.5, -2.3), 1.75, k=0.4, cut=True)
    s.lumps(0.1, 2)

    def paint(c):
        C = rocky(rgb(84, 66, 128), 2, 7)(c)
        return glow_near(C, c.P, (0, 5.6, -0.6), 2.0, 3.4, PINK * 0.9, 0.75)

    body = s.mesh(tris=300, paint=paint, ao=0.5)
    back = [
        crystal((-1.0, 5.6, 1.4), (-2.7, 10.2, 4.3), 0.85, DEEP, PALE, spin=0.4),
        crystal((1.3, 5.2, 1.8), (2.9, 8.4, 4.6), 0.7, rgb(150, 112, 214), PINK, spin=1.0),
        crystal((0.2, 3.9, 2.0), (0.5, 3.3, 5.3), 0.62, DEEP, PALE, spin=0.2),
    ]
    return under(merge(body, *back), TINT["Shard"])


def shard_head():
    """A gem with one flat dark face to look out of, and two horns that do not match"""
    def z(y):
        return -3.7 + 0.1 * (y - 8.4)

    face = [(-2.0, 10.0), (2.0, 10.0), (2.6, 8.5), (1.0, 6.9), (-1.0, 6.9), (-2.6, 8.5)]
    points = [(x, y, z(y)) for x, y in face]
    points += [(-3.3, 9.0, -1.5), (3.3, 9.0, -1.5), (-2.5, 10.9, -1.3), (2.5, 10.9, -1.3), (0, 11.4, -1.0)]
    points += [(-1.5, 6.4, -1.2), (1.5, 6.4, -1.2), (-2.1, 9.3, 1.3), (2.1, 9.3, 1.3), (0, 7.2, 1.5), (0, 10.5, 1.4)]
    body, pale = rgb(150, 112, 214), rgb(214, 190, 250)

    def paint(P, N):
        C = mix(body, pale, sm(7, 11, P[:, 1]))
        return mix(C, NIGHT, (N[:, 2] < -0.95).astype(np.float32))

    head = cut(points, paint, rim=0.55)
    horns = [
        crystal((-1.4, 10.2, -0.7), (-2.9, 13.8, 1.3), 0.8, body, PALE, spin=0.3),
        crystal((1.7, 10.3, -0.5), (2.7, 12.2, 0.6), 0.52, body, PINK, spin=0.9),
    ]
    return under(merge(head, *horns), TINT["Shard"])


# Prismback ----------------------------------------------------------------------------------------------------------
def prism_body():
    s = Sculpt((-8, 0.5, -7.5), (8, 10.5, 12.5), vox=0.4, seed=5)
    s.ell((0, 5.2, 1.6), (6.3, 3.6, 8.2))
    s.ell((0, 4.4, -3.6), (5.7, 3.1, 3.8), k=1.5)
    s.ell((0.3, 7.0, 3.0), (4.4, 2.6, 5.6), k=1.5)
    for z in (-3.4, 1.6, 6.6):
        for side in (-1, 1):
            s.ball((side * 5.4, 3.5, z), 1.5, k=1.0)
    # Bands of armour
    for z in (-1.0, 3.6, 7.6):
        s.ell((0, 5.6, z), (7.4, 5.2, 0.34), k=0.5, cut=True)
    s.ball((0, 4.6, 9.6), 2.2, k=0.2, cut=True)
    s.ell((0, 4.6, 11.4), (2.5, 2.0, 2.2), k=0.5, cut=True)
    s.lumps(0.16, 3)
    shell, belly = rgb(70, 60, 104), rgb(40, 34, 62)

    def paint(c):
        C = np.broadcast_to(shell, (len(c.P), 3)) * (1 + 0.1 * c.w)[:, None]
        C = mix(C, rgb(104, 90, 150), sm(0.3, 0.9, c.up))
        C = mix(C, belly, sm(0.1, 0.7, -c.up))
        return glow_near(C, c.P, (0, 4.6, 9.8), 2.2, 4.4, PINK * 0.85, 0.7)

    return under(s.mesh(tris=450, paint=paint, ao=0.6), TINT["Prism"])


def prism_back():
    """The prisms: a fan that leans back, the tallest to one side"""
    plate, cold = rgb(150, 134, 206), rgb(120, 232, 255)
    return under(merge(
        crystal((0, 6.4, -3.0), (-0.4, 13.2, -0.4), 2.4, DEEP, plate, spin=0.2, point=0.36),
        crystal((-2.8, 6.4, 0.8), (-5.6, 12.4, 3.0), 2.0, plate, PALE, spin=0.7, point=0.36),
        crystal((2.6, 6.6, 1.4), (5.0, 14.6, 4.8), 2.3, DEEP, PALE, spin=0.1, point=0.34),
        crystal((0, 6.8, 3.4), (0.3, 15.6, 7.8), 1.8, rgb(90, 150, 210), cold, spin=0.5, point=0.4),
        crystal((-1.9, 6.2, 6.2), (-3.2, 11.0, 10.6), 1.6, DEEP, plate, spin=0.9),
        crystal((2.1, 5.8, 7.0), (3.6, 9.4, 11.0), 1.35, plate, PINK, spin=0.3),
        crystal((-4.2, 5.4, -2.2), (-6.9, 9.0, -2.8), 1.1, DEEP, PALE, spin=0.6),
    ), TINT["Back"])


def prism_head():
    """A head like a plough: a wide lip low in front, a keel up the middle, a heavy brow, one eye half shut"""
    s = Sculpt((-7, 0.5, -12.8), (7, 10, -3), vox=0.35, seed=2)
    s.ell((0, 5.6, -6.4), (4.9, 3.4, 3.2))
    s.box((0, 3.0, -9.0), (5.6, 1.25, 2.5), r=1.1, rot=(-14, 0, 0), k=1.2)
    s.cap((0, 3.0, -11.6), (0, 7.4, -8.8), 0.9, 1.1, k=0.9)
    s.cap((-5.0, 7.9, -7.8), (-0.9, 6.6, -9.3), 1.15, 1.0, k=0.7)
    s.cap((5.0, 8.5, -7.8), (0.9, 7.0, -9.3), 1.4, 1.1, k=0.7)
    s.ball((-2.8, 5.3, -9.6), 1.25, k=0.3, cut=True)
    s.ball((2.9, 5.6, -9.7), 1.6, k=0.3, cut=True)
    s.lumps(0.12, 2.5)
    shell = rgb(92, 80, 134)

    def paint(c):
        C = np.broadcast_to(shell, (len(c.P), 3)) * (1 + 0.1 * c.w)[:, None]
        C = mix(C, rgb(138, 124, 190), sm(0.2, 0.9, c.up))
        C = mix(C, rgb(52, 44, 80), sm(0.2, 0.8, -c.up))
        for x, y, r in ((-2.8, 5.3, 1.6), (2.9, 5.6, 2.0)):
            d = np.linalg.norm(c.P - np.array((x, y, -9.2)), axis=1)
            C = mix(C, NIGHT, 1 - sm(r * 0.75, r, d))
        return C

    head = s.mesh(tris=380, paint=paint, ao=0.6)
    plate = rgb(150, 134, 206)
    crest = [
        crystal((0.5, 7.2, -7.2), (1.0, 11.6, -3.2), 1.7, DEEP, plate, spin=0.4, point=0.36),
        crystal((-3.6, 7.6, -6.8), (-6.0, 10.2, -5.2), 0.95, plate, PALE, spin=0.8),
    ]
    return under(merge(head, *crest), TINT["Prism"])


def leg():
    """A stout stone leg that stands out to +X: hip, knee, foot. The same from front and back, so that a half turn
    makes the leg of the other side."""
    s = Sculpt((-3.5, -3, -1.6), (3.6, 3.6, 1.6), vox=0.3, seed=7)
    s.path([(-2.6, 1.2, 0), (0.3, 2.2, 0), (2.2, -1.4, 0)], [1.0, 1.15, 0.8], k=0.5)
    s.ell((2.3, -1.8, 0), (1.15, 0.75, 1.2), k=0.5)
    s.cut_below(-2.2)

    def paint(c):
        C = np.broadcast_to(rgb(226, 222, 236), (len(c.P), 3)) * (1 + 0.08 * c.w)[:, None]
        return C * (0.62 + 0.38 * sm(-2.2, 1.5, c.P[:, 1]))[:, None]

    return s.mesh(tris=150, paint=paint, ao=0.5)


# The Unblinking ------------------------------------------------------------------------------------------------------
def eye_body():
    """A serpent of stone: two coils, a tail that pokes out in front, and a neck that rears with a light in its chest"""
    s = Sculpt((-15, 0, -14), (15, 26, 17), vox=0.55, seed=11)
    points, radii = [(11.6, 3.4, -10.8), (10.2, 1.9, -8.6)], [0.6, 1.2]
    n = 36
    for i in range(n):
        t = i / (n - 1)
        turns = t * 858 / 360
        angle = math.radians(-48 + t * 858)
        far = 10.3 - 3.7 * sm(0.85, 1.35, turns) - 2.2 * sm(1.9, 2.38, turns)
        y = 3.3 + 5.3 * sm(0.8, 1.4, turns) + 3.9 * sm(1.8, 2.38, turns)
        points.append((math.cos(angle) * far, y, math.sin(angle) * far + 2))
        radii.append(1.6 + 1.45 * sm(0, 0.1, t))
    points += [(0, 15.5, 6.3), (0, 19, 4.2), (0, 22.4, 2.6), (0, 25, 1.6)]
    radii += [3.5, 3.8, 3.8, 3.5]
    s.path(points, radii, k=0.22)
    s.ell((0, 18.4, 2.9), (5.7, 4.6, 3.7), k=1.5)
    s.ell((0, 2.2, 2), (6.0, 2.2, 6.0), k=0.3)
    s.ell((0, 7.2, 2), (3.4, 2.6, 3.4), k=0.3)
    s.cut_below(0)
    s.ball((0, 18, 1.4), 2.45, k=0.2, cut=True)
    s.ell((0, 18, -1.8), (2.2, 2.6, 2.4), k=0.4, cut=True)
    s.lumps(0.08, 4)
    body, back, belly = rgb(96, 78, 150), rgb(58, 46, 96), rgb(172, 154, 218)

    def paint(c):
        C = np.broadcast_to(body, (len(c.P), 3)) * (1 + 0.1 * c.w)[:, None]
        y = c.P[:, 1]
        neck = sm(12.5, 14.5, y)
        # The coils: dark on top, pale below, so that each one shows. The neck: dark behind, ribs in front.
        C = mix(C, back, sm(0.2, 0.8, c.up) * (1 - neck) * 0.8)
        C = mix(C, belly * 0.85, sm(-0.1, 0.6, -c.up) * (1 - neck))
        C = mix(C, back, sm(0.1, 0.8, c.N[:, 2]) * neck)
        C = mix(C, belly * (0.82 + 0.18 * np.sign(np.sin(y * 2.6)))[:, None], sm(0.25, 0.7, -c.N[:, 2]) * neck)
        return glow_near(C, c.P, (0, 18, 0.4), 2.4, 5.0, PINK * 0.9, 0.75)

    mesh = s.mesh(tris=1150, paint=paint, ao=0.75)
    spines = [
        crystal((0, 22.4, 4.8), (0.4, 27.6, 10.8), 1.7, DEEP, PALE, spin=0.3),
        crystal((0, 17.6, 6.6), (-0.5, 21.2, 13.0), 1.5, body, PALE, spin=0.8),
        crystal((0.3, 12.6, 8.6), (0.8, 14.6, 15.0), 1.4, DEEP, CYAN, spin=0.1),
        crystal((-7.0, 7.6, 6.0), (-12.8, 12.6, 9.6), 1.4, DEEP, PALE, spin=0.5),
        crystal((8.4, 3.6, 5.6), (13.6, 8.4, 8.6), 1.3, body, PINK, spin=0.2),
        crystal((11.2, 3.0, -10.2), (13.2, 6.6, -13.4), 1.0, DEEP, CYAN, spin=0.6),
    ]
    return under(merge(mesh, *spines), TINT["Eye"])


EYE, EYE_R = np.array((0, 30, -1.4)), 8.0


def lid(s, above, at, lean):
    """The part of a shell around the eye that is above (or below) a leaning plane"""
    q, (X, Y, Z) = s._part(s.lo, s.lo + s.n * s.vox, 0)
    far = np.sqrt((X - EYE[0]) ** 2 + (Y - EYE[1]) ** 2 + (Z - EYE[2]) ** 2)
    n = np.array(lean, float)
    n /= np.linalg.norm(n)
    side = (X - EYE[0]) * n[0] + (Y - EYE[1] - at) * n[1] + (Z - EYE[2]) * n[2]
    shell = np.maximum(np.maximum(far - (EYE_R + 2.1), (side if not above else -side) - 0.6) + 0.6, Z - 2.0)
    return shell.astype(np.float32)


def eye_head():
    """A socket of stone, one heavy lid that hangs a little askew, and behind the eye a sun of crystals"""
    s = Sculpt((-13, 18.5, -11.5), (13, 42, 8), vox=0.5, seed=4)
    q, (X, Y, Z) = s._part(s.lo, s.lo + s.n * s.vox, 0)
    around = np.sqrt((X - EYE[0]) ** 2 + (Y - EYE[1]) ** 2)
    s.d = (np.sqrt((around - 9.2) ** 2 + (Z + 0.2) ** 2) - 2.5 + 0 * X).astype(np.float32)
    s.ell((0, 30.6, 3.0), (10.6, 10.4, 3.4), k=1.5)
    s.ell((0, 23.5, 2.2), (4.6, 4.2, 3.6), k=2)
    upper = lid(s, True, 4.4, (0.1, 1, 0.3))
    h = np.maximum(1.0 - np.abs(s.d - upper), 0)
    s.d = np.minimum(s.d, upper) - h * h * 0.25
    s.ball(tuple(EYE), EYE_R + 0.3, k=0.4, cut=True)
    s.lumps(0.14, 4)
    body, back, pale = rgb(96, 78, 150), rgb(58, 46, 96), rgb(172, 154, 218)

    def paint(c):
        C = np.broadcast_to(body, (len(c.P), 3)) * (1 + 0.1 * c.w)[:, None]
        C = mix(C, back, sm(0.2, 0.8, c.N[:, 2]))
        C = mix(C, pale, sm(0.3, 0.9, c.up) * 0.6)
        d = np.linalg.norm(c.P - EYE, axis=1)
        return mix(C, NIGHT, (1 - sm(EYE_R + 0.2, EYE_R + 1.0, d)) * 0.85)

    mesh = s.mesh(tris=700, paint=paint, ao=0.6)
    cold = rgb(140, 236, 255)
    sun = []
    for index, (angle, long, wide, base, tip) in enumerate(
        (
            (20, 6.5, 1.5, body, PINK),
            (40, 10.5, 2.1, DEEP, PALE),
            (62, 8.0, 1.7, body, PALE),
            (84, 13.5, 2.7, rgb(90, 150, 210), cold),
            (105, 8.5, 1.8, DEEP, PALE),
            (126, 11.5, 2.3, DEEP, PALE),
            (148, 7.5, 1.6, body, PINK),
            (165, 6.0, 1.4, DEEP, PALE),
        )
    ):
        x, y = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        sun.append(crystal((x * 7.5, 30 + y * 7.5, 2.6), (x * (9.5 + long), 30 + y * (9.5 + long), 4.4), wide, base, tip, spin=index * 0.4, point=0.34))
    return under(merge(mesh, *sun), TINT["Eye"])


def eye_lid():
    """The lower lid: it never reaches the upper one"""
    s = Sculpt((-11, 18, -11.5), (11, 28, 3), vox=0.45, seed=6)
    s.d = lid(s, False, -4.2, (0, 1, -0.25))
    s.ball(tuple(EYE), EYE_R + 0.3, k=0.4, cut=True)
    s.lumps(0.12, 3)
    body = rgb(96, 78, 150)

    def paint(c):
        C = np.broadcast_to(body, (len(c.P), 3)) * (1 + 0.1 * c.w)[:, None]
        C = mix(C, rgb(172, 154, 218), sm(0.3, 0.9, c.up))
        d = np.linalg.norm(c.P - EYE, axis=1)
        return mix(C, NIGHT, (1 - sm(EYE_R + 0.2, EYE_R + 1.0, d)) * 0.8)

    lashes = [
        crystal((-4.4, 22.8, -7.2), (-6.0, 19.6, -10.2), 0.8, DEEP, PALE, spin=0.2),
        crystal((0.4, 21.8, -8.0), (0.6, 18.2, -11.2), 0.95, DEEP, CYAN, spin=0.6),
        crystal((4.6, 22.8, -7.2), (6.4, 20.2, -9.8), 0.7, DEEP, PALE, spin=0.9),
    ]
    return under(merge(s.mesh(tris=200, paint=paint, ao=0.55), *lashes), TINT["Eye"])


# The place ------------------------------------------------------------------------------------------------------------
def gem():
    """One clean crystal, pointed at both ends, 10 long and 3.2 thick around its middle: painted pale, so that the game
    gives it any colour"""
    return crystal((0, -5, 0), (0, 5, 0), 1.6, rgb(150, 150, 164), rgb(255, 255, 255), both=True, point=0.32, flat=0.86, rim=0.6)


def boulders(s, spots):
    for x, y, z, size in spots:
        r = s.rnd
        s.ell((x, y, z), (size * r.uniform(1, 1.3), size * 0.7, size), k=0.5, rot=(r.uniform(-14, 14), r.uniform(0, 90), r.uniform(-14, 14)))


def cluster():
    """Crystals that grow from boulders at the foot of a wall; the tallest is 24 high"""
    s = Sculpt((-10, -1, -7.5), (10, 5.5, 4.5), vox=0.45, seed=8)
    boulders(s, [(-5.2, 0.8, 0.6, 3.6), (0.6, 1.0, 0.8, 4.6), (5.8, 0.6, 0.2, 3.4), (1.6, 0.4, -3.6, 2.8), (-2.8, 0.3, -3.2, 2.2)])
    s.cut_below(0)
    s.lumps(0.3, 2.5)
    rock = s.mesh(tris=220, paint=rocky(ROCK, 0, 4), ao=0.55)
    return merge(
        rock,
        crystal((0.6, 0.5, 0.8), (-0.8, 24, 1.6), 2.9, DEEP, PALE, spin=0.3, point=0.22),
        crystal((-3.4, 0.5, -0.4), (-8.8, 15.5, -2.0), 2.1, rgb(150, 90, 200), PINK, spin=0.8),
        crystal((3.8, 0.5, -0.6), (8.6, 13.5, -2.4), 2.0, DEEP, PALE, spin=0.1),
        crystal((1.0, 0.5, -3.0), (2.0, 8.5, -6.8), 1.5, rgb(100, 120, 200), CYAN, spin=0.6),
        crystal((-5.8, 0.3, 1.2), (-9.6, 6.4, 2.4), 1.2, DEEP, PALE, spin=0.5),
        crystal((5.6, 0.3, 1.6), (7.2, 8.6, 3.2), 1.3, DEEP, PALE, spin=0.9),
    )


def spire():
    """A great crystal 60 high with lesser ones at its foot, for the ribs of a hall and the choir of the arena"""
    s = Sculpt((-8, -3, -8), (8, 5, 8), vox=0.5, seed=12)
    boulders(s, [(-3.6, 0, 2.6, 4.0), (3.8, 0.2, 2.0, 4.4), (0.4, 0, -4.0, 3.8), (-4.4, -0.4, -2.6, 3.0), (4.2, -0.4, -3.0, 2.8)])
    s.lumps(0.3, 2.5)
    rock = s.mesh(tris=200, paint=rocky(ROCK, -2, 4), ao=0.55)
    return merge(
        rock,
        crystal((0, -2, 0), (0, 60, 0), 3.9, DEEP, PALE, spin=0.2, point=0.15, foot=0.8),
        crystal((2.6, -2, 1.6), (6.4, 31, 3.4), 2.5, rgb(90, 60, 150), PALE, spin=0.7, point=0.2),
        crystal((-2.8, -2, -1.2), (-7.0, 21, -3.0), 2.1, DEEP, PINK, spin=0.4, point=0.25),
        crystal((0.8, -2, -2.8), (1.8, 13, -6.6), 1.7, rgb(100, 120, 200), CYAN, spin=0.9),
    )


def basin():
    """A ring of boulders around a shallow dish, 10 in radius, with a few splinters on its rim"""
    s = Sculpt((-11, -1, -11), (11, 3, 11), vox=0.4, seed=14)
    q, (X, Y, Z) = s._part(s.lo, s.lo + s.n * s.vox, 0)
    far = np.sqrt(X * X + Z * Z)
    ring = np.sqrt((far - 8.2) ** 2 + (Y - 0.3) ** 2) - 1.9
    dish = np.maximum(Y - 0.5, far - 8.2)
    s.d = (np.minimum(ring, dish) + 0 * X).astype(np.float32)
    s.rocks(size=4.6, amp=0.7, joint=0.4, keep=lambda P: 1 - sm(5.6, 6.6, np.hypot(P[:, 0], P[:, 2])))
    s.cut_below(0)

    def paint(c):
        C = rocky(ROCK, 0, 2.5)(c)
        return C * (0.6 + 0.4 * sm(5.4, 6.8, np.hypot(c.P[:, 0], c.P[:, 2])))[:, None]

    rock = s.mesh(tris=420, paint=paint, ao=0.5)
    splinters = []
    for angle, long, wide, tip in ((0.5, 4.6, 0.8, PALE), (1.9, 3.0, 0.6, PINK), (3.4, 5.4, 0.9, CYAN), (4.4, 2.6, 0.55, PALE), (5.6, 3.6, 0.7, PINK)):
        x, z = math.cos(angle) * 8.6, math.sin(angle) * 8.6
        splinters.append(crystal((x, 0.8, z), (x * 1.16, 1 + long, z * 1.16), wide, DEEP, tip, spin=angle))
    return merge(rock, *splinters)


def mirror():
    """The frame of the tall mirror, 30 high: stone grown round a sheet of glass, crystals at its feet and one on top.
    The glass is a plain piece 12 wide, in front of the dark back."""
    s = Sculpt((-9, -1, -2), (9, 32, 2.6), vox=0.4, seed=16)
    for side in (-1, 1):
        s.path([(side * 6.9, 0, 0), (side * 7.1, 12, 0), (side * 6.8, 22, 0), (side * 5.0, 27.8, 0), (0, 30.2, 0)], [1.7, 1.35, 1.35, 1.35, 1.35], k=0.6)
        s.ell((side * 6.6, 0.8, -0.2), (2.6, 1.6, 2.0), k=0.8)
    s.cap((-6.5, 0.9, 0), (6.5, 0.9, 0), 1.4, k=0.8)
    s.box((0, 15, 1.3), (6.8, 14.6, 0.5), r=0.4, k=0.4)
    s.cut_below(0)
    s.lumps(0.22, 3)

    def paint(c):
        C = rocky(rgb(72, 58, 104), 0, 30)(c)
        back = sm(0.6, 0.9, c.P[:, 2]) * sm(0.5, 0.9, -c.N[:, 2])
        return mix(C, NIGHT, back)

    frame = s.mesh(tris=420, paint=paint, ao=0.55)
    return merge(
        frame,
        crystal((0, 29.6, 0.2), (0.3, 36, 0.4), 1.5, rgb(170, 90, 200), PINK, spin=0.2, point=0.4),
        crystal((-7.6, 0, 0), (-10.4, 14, 0.2), 1.8, DEEP, PALE, spin=0.5),
        crystal((7.8, 0, 0.2), (10.0, 18.5, 0.4), 1.9, rgb(90, 60, 150), PALE, spin=0.8),
        crystal((8.2, 0, -1.4), (11.4, 7, -3.0), 1.1, rgb(100, 120, 200), CYAN, spin=0.3),
        crystal((-7.0, 0, -1.4), (-8.4, 5.4, -3.4), 1.0, DEEP, PINK, spin=0.1),
    )


def lantern():
    """A lantern of dark iron on a stem, 24 high: four bowed ribs around the room for the light (from 11.6 to 19.4)"""
    s = Sculpt((-5, -1, -5), (5, 24, 5), vox=0.3, seed=18)
    boulders(s, [(-1.4, 0.3, 0.8, 2.2), (1.6, 0.2, 0.4, 2.0), (0.2, 0.2, -1.6, 1.8)])
    s.path([(0, 0, 0), (0.35, 4, 0.1), (-0.25, 8, -0.1), (0, 11, 0)], [1.1, 0.8, 0.75, 0.9], k=0.6)
    s.ell((0, 11.2, 0), (3.9, 0.75, 3.9), k=0.6)
    for angle in (45, 135, 225, 315):
        x, z = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        s.path([(x * 3.3, 11.4, z * 3.3), (x * 4.0, 15.5, z * 4.0), (x * 3.3, 19.6, z * 3.3)], [0.55, 0.5, 0.55], k=0.4)
    s.ell((0, 19.9, 0), (4.0, 0.8, 4.0), k=0.6)
    s.cap((0, 20, 0), (0, 22.6, 0), 2.6, 0.7, k=0.6)
    s.cut_below(0)
    s.lumps(0.1, 2)
    iron = rgb(64, 56, 90)

    def paint(c):
        C = np.broadcast_to(iron, (len(c.P), 3)) * (1 + 0.12 * c.w)[:, None]
        C = mix(C, rgb(112, 100, 150), sm(0.4, 0.95, c.up))
        return mix(C, ROCK * 0.8, 1 - sm(1.6, 2.6, c.P[:, 1]))

    return merge(s.mesh(tris=520, paint=paint, ao=0.5), crystal((0, 22, 0), (0.2, 26.4, 0), 0.9, DEEP, PINK, spin=0.4, point=0.4))


def orb(at, r, color):
    """Only for the pictures: what the game draws as a plain glowing ball"""
    n = 40
    i = np.arange(n) + 0.5
    phi, th = np.arccos(1 - 2 * i / n), math.pi * (1 + 5**0.5) * i
    P = np.stack([np.cos(th) * np.sin(phi), np.cos(phi), np.sin(th) * np.sin(phi)], 1) * r + np.array(at)
    return cut(P, lambda V, N: np.broadcast_to(color, (len(V), 3)), rim=0)


def shown(mesh, tint):
    return mesh.tinted(lambda V, N, C: C * np.asarray(tint, np.float32))


if __name__ == "__main__":
    made = {
        "VioletShardBody": shard_body(),
        "VioletShardHead": shard_head(),
        "VioletPrismBody": prism_body(),
        "VioletPrismBack": prism_back(),
        "VioletPrismHead": prism_head(),
        "VioletLeg": leg(),
        "VioletEyeBody": eye_body(),
        "VioletEyeHead": eye_head(),
        "VioletEyeLid": eye_lid(),
        "VioletCrystal": gem(),
        "VioletCluster": cluster(),
        "VioletSpire": spire(),
        "VioletBasin": basin(),
        "VioletMirror": mirror(),
        "VioletLantern": lantern(),
    }
    total = 0
    for name, mesh in made.items():
        export(name, mesh)
        total += len(mesh.T)
    print(f"{len(made)} meshes, {total} triangles")
    if len(sys.argv) > 1:
        out = sys.argv[1]
        views = (("front", (0.15, 0.2, -1)), ("side", (0.8, 0.4, -0.7)), ("back", (-0.6, 0.4, 1)))
        shard = [shown(made["VioletShardBody"], TINT["Shard"]), shown(made["VioletShardHead"], TINT["Shard"]), orb((0, 5.6, 0), 1.7, PINK)]
        prism = [shown(made["VioletPrismBody"], TINT["Prism"]), shown(made["VioletPrismBack"], TINT["Back"]), shown(made["VioletPrismHead"], TINT["Prism"])]
        for z in (-3.4, 1.6, 6.6):
            prism.append(shown(made["VioletLeg"].moved((7.2, 2.2, z)), rgb(100, 90, 140)))
            prism.append(shown(made["VioletLeg"].moved((-7.2, 2.2, z), rot=(0, 180, 0)), rgb(100, 90, 140)))
        eye = [shown(made[name], TINT["Eye"]) for name in ("VioletEyeBody", "VioletEyeHead", "VioletEyeLid")]
        eye += [orb(tuple(EYE), EYE_R, PALE), orb((0, 30, -6), 4.7, rgb(140, 236, 255)), orb((0, 18, 1.4), 2.2, PINK)]
        for name, eye_ in views:
            look(f"{out}/shard_{name}.png", *shard, eye=eye_, size=500)
            look(f"{out}/prism_{name}.png", *prism, eye=eye_, size=600)
            look(f"{out}/eye_{name}.png", *eye, eye=eye_, size=800)
        place = [made["VioletCluster"].moved((-34, 0, 0)), made["VioletSpire"].moved((-12, 0, 0), scale=0.5), made["VioletBasin"].moved((8, 0, 0))]
        place += [made["VioletMirror"].moved((30, 0, 0)), made["VioletLantern"].moved((48, 0, 0)), shown(made["VioletCrystal"].moved((8, 8, 0)), CYAN)]
        look(f"{out}/place.png", *place, eye=(0.3, 0.35, -1), size=1100)
        look(f"{out}/place_side.png", *place, eye=(-0.7, 0.5, -1), size=1100)
