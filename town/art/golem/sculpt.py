"""Sculpts the golem's body as one mesh for each moving part, in body units (Y up, he looks along -Z), at his rest pose.

    python3 art/golem/sculpt.py body.json out/ [kind] [parts]        (or: blender -b -P art/golem/sculpt.py -- body.json out/)

body.json comes from tests/preview/body_dump.luau. Smooth shapes are joined to a solid, broken into fitted boulders, carved free
where rooms and towns are, and coloured by vertex. Every opening of a limb has a lid: the same rock, cut out along the opening.
"""
import json, os, sys
import numpy as np
from scipy import ndimage as ND
from scipy.spatial import cKDTree
from skimage import measure

VOX = float(os.environ.get("VOX", "0.022"))


class Style:
    """How a kind of golem is broken into stones, and its colours."""

    def __init__(self, stone, stretch, crack, soft, bulge, tilt, colours, moss=1.2, tops=0.74):
        self.stone = stone  # how wide a stone is
        self.stretch = np.array(stretch)  # above 1 a stone is shorter along that axis, below 1 longer
        self.crack, self.soft = crack, soft  # how deep and how wide the joints are
        self.bulge = bulge  # how much stones stand out or back
        self.tilt = tilt  # how much each one's face leans, which makes it look cut
        self.colours = colours  # rock, lighter rock, joint, what grows in joints, what lies on top, the same lighter
        self.moss = moss  # how much grows in the joints
        self.tops = tops  # how far a face must look up to be covered; above 1: hardly any


KINDS = {
    "Fieldstone": Style(0.40, (1, 1.2, 1), 0.07, 0.035, 0.04, 0, ("#c2bbad", "#e6dfd0", "#6e6350", "#5f9a35", "#74b33f", "#97cf55")),
    # Big soft lumps, pressed together by hand
    "Clay": Style(0.62, (1, 1.1, 1), 0.05, 0.06, 0.05, 0, ("#dc8f60", "#f4b888", "#9c5b3c", "#ecc88c", "#f5d89c", "#fce9bc"), 0.7, 0.86),
    # Broken slabs on top of each other, with snow
    "Slate": Style(0.46, (0.85, 2.4, 0.85), 0.06, 0.022, 0.05, 0.12, ("#7fa2d0", "#b2cdea", "#4d658e", "#c2d8ec", "#f0f7fc", "#ffffff"), 0.5, 0.72),
    # Upright columns of dark rock with embers between them
    "Ember": Style(0.36, (1.25, 0.6, 1.25), 0.075, 0.026, 0.055, 0.1, ("#7d6c6e", "#ab9896", "#ff7a26", "#ff9f42", "#b8a49e", "#d4c4bc"), 0.2, 0.93),
    # Large cut faces
    "Crystal": Style(0.50, (1.1, 0.75, 1.1), 0.045, 0.016, 0.06, 0.3, ("#f2a4c8", "#ffd6e9", "#c272b2", "#d9a2f2", "#ffe6f3", "#fff7fc"), 0.4, 0.9),
}
STYLE = KINDS["Fieldstone"]
GLOW = {"Fieldstone": "#ffc45c", "Clay": "#78e2d6", "Slate": "#84d0ff", "Ember": "#ff7630", "Crystal": "#ff8cd2"}  # GolemConfig
EYES = [np.array([s * 0.36, 1.75, -0.76]) for s in (-1, 1)]  # GolemShape.Sculpted


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def turn(x=0, y=0, z=0):
    x, y, z = np.radians([x, y, z])
    cx, sx, cy, sy, cz, sz = np.cos(x), np.sin(x), np.cos(y), np.sin(y), np.cos(z), np.sin(z)
    return (
        np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
        @ np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
        @ np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    )


class Field:
    """Signed distance on a grid; below zero is rock."""

    def __init__(self, low, high):
        self.low = np.array(low, np.float32)
        self.n = np.ceil((np.array(high) - self.low) / VOX).astype(int) + 1
        axes = [self.low[i] + np.arange(self.n[i], dtype=np.float32) * VOX for i in range(3)]
        self.X, self.Y, self.Z = np.meshgrid(*axes, indexing="ij", sparse=True)
        self.d = np.full(self.n, 9, np.float32)
        self.calm = np.zeros(self.n, np.float32)  # 1 where the rock stays smooth

    def join(self, e, k):
        h = np.maximum(k - np.abs(self.d - e), 0) / k
        self.d = (np.minimum(self.d, e) - h * h * k * 0.25).astype(np.float32)

    def cut(self, e, k=0.03):
        h = np.maximum(k - np.abs(self.d + e), 0) / k
        self.d = (np.maximum(self.d, -e) + h * h * k * 0.25).astype(np.float32)

    def ell(self, at, r):
        x, y, z = self.X - at[0], self.Y - at[1], self.Z - at[2]
        a = np.sqrt((x / r[0]) ** 2 + (y / r[1]) ** 2 + (z / r[2]) ** 2) + 1e-6
        b = np.sqrt((x / r[0] ** 2) ** 2 + (y / r[1] ** 2) ** 2 + (z / r[2] ** 2) ** 2) + 1e-6
        return a * (a - 1) / b

    def box(self, at, size, r=0.1, rot=None):
        p = [self.X - at[0], self.Y - at[1], self.Z - at[2]]
        if rot is not None:
            p = [rot[0, i] * p[0] + rot[1, i] * p[1] + rot[2, i] * p[2] for i in range(3)]
        q = [np.abs(p[i]) - (size[i] / 2 - r) for i in range(3)]
        out = np.sqrt(sum(np.maximum(v, 0) ** 2 for v in q))
        return out + np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]), 0) - r

    def cap(self, a, b, ra, rb):
        a, b = np.array(a, float), np.array(b, float)
        w = b - a
        t = ((self.X - a[0]) * w[0] + (self.Y - a[1]) * w[1] + (self.Z - a[2]) * w[2]) / (w @ w)
        t = np.clip(t, 0, 1)
        return (
            np.sqrt((self.X - a[0] - t * w[0]) ** 2 + (self.Y - a[1] - t * w[1]) ** 2 + (self.Z - a[2] - t * w[2]) ** 2)
            - ra
            - (rb - ra) * t
        )


# Boulders are one pattern through the whole body, so that parts fit together where they meet
SPAN_LOW, SPAN_HIGH = np.array([-3.4, -3.6, -2.4]), np.array([3.4, 3.2, 2.6])
SEEDS, STAND, LEAN, TREE = [None] * 4


def scatter(kind):
    global STYLE, SEEDS, STAND, LEAN, TREE
    STYLE = KINDS[kind]
    rng = np.random.default_rng(11)
    count = int(np.prod(SPAN_HIGH - SPAN_LOW) / STYLE.stone**3 * 1.15 * np.prod(STYLE.stretch) / 1.2)
    SEEDS = SPAN_LOW + rng.random((count, 3)) * (SPAN_HIGH - SPAN_LOW)
    STAND = rng.random(count) * 2 - 1
    LEAN = rng.normal(size=(count, 3))
    LEAN /= np.linalg.norm(LEAN, axis=1)[:, None]
    TREE = cKDTree(SEEDS * STYLE.stretch)


scatter("Fieldstone")
rng = np.random.default_rng(12)
NOISE = ND.gaussian_filter(rng.normal(size=(64, 64, 64)), 1.3, mode="wrap")
NOISE /= NOISE.std()


def noise(P, size):
    return ND.map_coordinates(NOISE, (P / size).T % 64, order=1, mode="grid-wrap")


def boulders(P):
    """For points: distance to the nearest joint, how far their boulder stands out, a slow noise."""
    w = noise(P, 0.11)
    bent = P + 0.02 * np.stack([w, noise(P + 7, 0.11), noise(P + 13, 0.11)], -1)
    near, index = TREE.query(bent * STYLE.stretch, k=2, workers=-1)
    stand = STAND[index[:, 0]]
    if STYLE.tilt:
        stand = stand + STYLE.tilt / STYLE.bulge * ((P - SEEDS[index[:, 0]]) * LEAN[index[:, 0]]).sum(1)
    return near[:, 1] - near[:, 0], stand, noise(P, 0.3)


def rock(f, amount=1.0):
    """Breaks the surface into boulders, except where it is calm."""
    I = np.argwhere(np.abs(f.d) < 0.16)
    P = f.low + I * VOX
    gap, stand, slow = boulders(P)
    rough = (1 - f.calm[tuple(I.T)]) * amount
    dent = STYLE.crack * np.exp(-gap / STYLE.soft) - STYLE.bulge * np.clip(stand, -2, 1.5) - 0.012 * slow
    f.d[tuple(I.T)] += (dent * rough).astype(np.float32)


def linear(text):
    v = np.array([int(text[i : i + 2], 16) for i in (1, 3, 5)]) / 255
    return np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)


def mix(a, b, t):
    return a + (b - a) * np.clip(t, 0, 1)[:, None]


def colours(V, N, inside=None, calm=None):
    r1, r2, joint, moss, g1, g2 = [linear(c) for c in STYLE.colours]
    gap, stand, slow = boulders(V)
    fine = noise(V, 0.035)
    up = N[:, 1]
    C = mix(np.broadcast_to(r1, V.shape), r2, 0.5 + 0.5 * np.clip(stand, -1, 1) + 0.15 * slow)
    seam = np.exp(-gap / 0.03) * (1 if calm is None else 1 - calm)
    C = mix(C, joint, seam * 0.8)
    C = mix(C, moss, seam * STYLE.moss * smooth(0.0, 0.6, up + 0.25 * slow))
    high = 0.2 * smooth(1.3, 1.5, V[:, 1]) * (np.abs(V[:, 0]) > 1) + 0.16 * smooth(2.2, 2.35, V[:, 1])  # greener above
    green = smooth(STYLE.tops, STYLE.tops + 0.14, high + up + 0.08 * slow + 0.03 * fine)
    C = mix(C, mix(np.broadcast_to(g1, V.shape), g2, 0.5 + 0.4 * slow), green)
    C = C * (1 + 0.05 * fine + 0.04 * slow)[:, None]
    C = C * (1 - 0.2 * smooth(0.3, 0.95, -up))[:, None]
    # What he has walked through clings to his feet: earth at the soles, green on top of it
    sod = smooth(2.82, 2.92, -V[:, 1] + 0.05 * slow + 0.02 * fine)
    C = mix(C, mix(np.broadcast_to(linear("#7d5a3a"), V.shape), g1, smooth(-0.35, 0.1, up + 0.2 * slow)), sod)
    if inside is not None:
        earth = linear("#6b4a34") * (1 + 0.3 * np.clip(stand, -1, 1) + 0.1 * fine)[:, None] * (1 - 0.45 * np.exp(-gap / 0.03))[:, None]
        C = mix(C, earth, inside)
    return np.clip(C, 0, 1)


def sockets(V, C, glow):
    for eye in EYES:
        P = (V - eye) / (0.27, 0.22, 0.34)
        deep = (1 - smooth(0.75, 1.15, np.linalg.norm(P, axis=1))) * smooth(-1.06, -0.9, V[:, 2])
        near = np.exp(-np.linalg.norm(V - eye, axis=1) / 0.09)
        C = mix(C, linear("#33261c") + glow * 1.6 * near[:, None], deep)
    return C


def surface(d, low):
    d = np.pad(d, 1, constant_values=1)
    V, T, N, _ = measure.marching_cubes(d, 0, spacing=(VOX,) * 3)
    V = V + low - VOX
    # outwards
    e = d[tuple(np.clip(((V + N * VOX - low + VOX) / VOX).round().astype(int), 0, np.array(d.shape) - 1).T)]
    if np.mean(e > 0) < 0.5:
        N = -N
    a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
    if np.mean(np.einsum("ij,ij->i", np.cross(b - a, c - a), N[T[:, 0]]) > 0) < 0.5:
        T = T[:, ::-1]
    return V, T, N


# The body ----------------------------------------------------------------------------------------------------------------


def torso(f, d):
    f.join(f.box((0, 0.1, -0.2), (2.28, 2.36, 1.72), 0.34), 0.02)
    f.join(f.ell((0, 0.35, 0.3), (1.2, 1.0, 0.75)), 0.2)
    f.join(f.ell((0, -0.92, -0.35), (1.16, 0.42, 0.95)), 0.2)  # belly
    for s in (-1, 1):
        # The ground of the town on the shoulder, on a round shoulder that goes over into the arm: no wider than the arm
        f.join(f.box((s * 1.45, 1.08, 0), (1.46, 0.46, 1.66), 0.22), 0.16)
        f.join(f.ell((s * 1.72, 0.72, 0.0), (0.7, 0.62, 0.86)), 0.2)
        f.join(f.ell((s * 1.35, 0.8, 0.6), (0.7, 0.5, 0.36)), 0.2)
        f.join(f.ell((s * 1.0, 0.6, -0.9), (0.3, 0.6, 0.3)), 0.15)
        f.join(f.ell((s * 1.02, -0.4, -0.95), (0.26, 0.5, 0.26)), 0.15)
    f.join(f.ell((0, 1.0, -0.9), (1.0, 0.2, 0.26)), 0.15)  # collar
    for s in (-1, 1):  # boulders that the mountains on the shoulders stand on
        for at, r in (
            ((2.06, 0.84, 0.34), (0.36, 0.36, 0.46)),
            ((2.06, 0.84, -0.38), (0.35, 0.34, 0.42)),
            ((1.62, 0.86, 0.68), (0.5, 0.34, 0.3)),
            ((1.55, 0.86, -0.68), (0.5, 0.32, 0.3)),
        ):
            f.join(f.ell((s * at[0], at[1], at[2]), r), 0.2)
        fall(f, (s * 1.44, 0), (0.69, 0.78), 1.28, 1.1)
    f.join(f.ell((0, -0.98, -1.05), (0.95, 0.2, 0.28)), 0.15)
    # The back goes down in three steps
    f.join(f.box((0, 0.1, 0.62), (2.1, 0.94, 0.95), 0.14), 0.12)
    f.join(f.box((0, -0.4, 1.02), (2.08, 0.74, 0.98), 0.14), 0.12)
    f.join(f.box((0, -0.86, 1.4), (2.06, 0.46, 1.1), 0.16), 0.12)
    f.join(f.ell((0, -0.75, 0.75), (0.95, 0.55, 0.85)), 0.2)


def cave_mouth(f, d):
    """The hole in the chest: wide, with ragged edges."""
    low, high = np.array(d["Grids"]["Chest"]["Low"]) + [0, 0.2, 0], np.array(d["Grids"]["Chest"]["High"]) + [0, 0.2, 0]
    middle, size = (low + high) / 2, high - low
    f.cut(f.box(middle, size + 0.02, 0.02), 0.02)
    f.cut(f.box(middle + [0, 0, -0.6], size + [-0.02, -0.02, 0.6], 0.34), 0.05)


def lower_torso(f, d):
    f.join(f.box((0, -1.24, 0.1), (1.9, 0.5, 1.25), 0.22), 0.02)
    for s in (-1, 1):
        f.join(f.ell((s * 0.6, -1.25, 0.1), (0.52, 0.34, 0.6)), 0.15)


def upper_arm(f, d, s):
    # As thick as the shoulder above and the forearm below, and round about the joint, so that it can swing
    f.join(f.ell((s * 1.76, 0.62, -0.02), (0.68, 0.6, 0.84)), 0.02)
    f.join(f.box((s * 1.79, 0.2, 0.0), (1.26, 0.9, 1.24), 0.4), 0.2)


def lower_arm(f, d, s):
    f.join(f.box((s * 1.78, -0.16, -0.05), (1.28, 0.82, 1.24), 0.36), 0.02)
    f.join(f.box((s * 1.8, -0.72, -0.06), (1.3, 0.9, 1.28), 0.36), 0.15)
    f.join(f.ell((s * 1.98, -0.55, 0.05), (0.62, 0.62, 0.7)), 0.15)  # a heavy forearm


def hand(f, d, s):
    f.join(f.box((s * 1.82, -1.36, -0.06), (1.26, 0.7, 1.2), 0.3), 0.02)
    fingers = np.full(f.n, 9, np.float32)
    for i in range(4):
        x, long = s * (1.42 + i * 0.29), (0.0, 0.07, 0.05, -0.05)[i]
        a = f.cap((x, -1.36, -0.5), (x, -1.64 - long, -0.6), 0.175, 0.165)
        b = f.cap((x, -1.64 - long, -0.6), (x, -1.8 - long, -0.5), 0.165, 0.14)
        fingers = np.minimum(fingers, np.minimum(a, b))
    fingers = np.minimum(fingers, f.cap((s * 1.24, -1.12, -0.35), (s * 1.24, -1.56, -0.58), 0.17, 0.14))
    f.join(fingers, 0.025)
    f.calm = np.maximum(f.calm, 0.45 * (1 - smooth(-0.05, 0.06, fingers)))


def fall(f, middle, half, top, steep=0.5):
    """Outside a deck the rock goes on falling, so that the mountain has no rim."""
    qx = np.maximum(np.abs(f.X - middle[0]) - half[0] + 0.2, 0)
    qz = np.maximum(np.abs(f.Z - middle[1]) - half[1] + 0.2, 0)
    out = np.sqrt(qx**2 + qz**2) - 0.2
    over = (top + 0.05 - steep * np.maximum(out - 0.06, 0) - f.Y) / 1.1
    if middle[0]:  # only on this side
        over = np.maximum(over, 0.3 - f.X * np.sign(middle[0]))
    f.cut(over, 0.05)


def upper_leg(f, d, s):
    f.join(f.cap((s * 0.55, -1.35, 0.2), (s * 0.58, -1.95, 0.22), 0.42, 0.44), 0.02)
    f.join(f.ell((s * 0.58, -1.75, 0.2), (0.5, 0.45, 0.42)), 0.1)


def lower_leg(f, d, s):
    f.join(f.box((s * 0.58, -2.3, -0.03), (1.08, 0.84, 1.12), 0.3), 0.02)
    f.join(f.ell((s * 0.6, -2.62, 0.0), (0.56, 0.32, 0.6)), 0.15)


def foot(f, d, s):
    f.join(f.box((s * 0.6, -2.82, -0.12), (1.14, 0.42, 1.34), 0.17), 0.02)
    for i in range(3):
        x = s * (0.26 + i * 0.35)
        f.join(f.ell((x, -2.85, -0.86), (0.18, 0.18, 0.26)), 0.03)
    # Clods of turf around the sole, so that he stands in the meadow and not on it
    for i in range(18):
        a = i / 18 * 2 * np.pi
        x = s * (0.6 + 0.6 * np.sign(np.cos(a)) * abs(np.cos(a)) ** 0.6)
        z = -0.2 + 0.86 * np.sign(np.sin(a)) * abs(np.sin(a)) ** 0.6
        f.join(f.ell((x, -3.02, z), (0.15 + 0.03 * (i % 3), 0.11 + 0.03 * (i * 7 % 4), 0.15)), 0.05)
    f.cut(f.X * s - 0.015, 0.02)  # not into the other foot


def head(f, d):
    y = 1.6  # the middle of the head
    f.join(f.box((0, y + 0.02, 0.0), (1.48, 1.3, 1.44), 0.34), 0.02)
    f.join(f.box((0, y + 0.45, 0.0), (1.58, 0.46, 1.58), 0.2), 0.1)  # the ground of the crown
    f.join(f.box((0, y - 0.18, -0.78), (1.36, 0.84, 0.6), 0.26), 0.18)  # muzzle
    f.join(f.box((0, y - 0.5, -0.98), (0.92, 0.32, 0.5), 0.15), 0.12)  # chin, over the collar
    for s in (-1, 1):
        f.cut(f.ell((s * 0.36, y + 0.15, -1.04), (0.25, 0.19, 0.36)), 0.06)
        f.join(f.box((s * 0.36, y + 0.44, -0.95), (0.8, 0.3, 0.5), 0.14, turn(6, -s * 8, -s * 2)), 0.1)  # brow
        f.join(f.ell((s * 0.6, y - 0.08, -0.94), (0.24, 0.16, 0.2)), 0.12)  # cheek
        f.join(f.box((s * 0.72, y - 0.05, -0.2), (0.14, 0.6, 0.6), 0.06), 0.1)
    f.join(f.box((0, y + 0.16, -1.1), (0.28, 0.5, 0.34), 0.1, turn(-12)), 0.09)  # nose
    f.join(f.ell((0, y - 0.01, -1.22), (0.22, 0.12, 0.15)), 0.06)
    # A crooked mouth, one corner up
    line = [(-0.44, -0.17), (-0.32, -0.235), (0.0, -0.25), (0.3, -0.22), (0.5, -0.08)]
    for (x0, y0), (x1, y1) in zip(line[:-1], line[1:]):
        for z in (-1.24, -1.14, -1.04, -0.96):
            f.cut(f.cap((x0, y + y0, z), (x1, y + y1, z), 0.042, 0.042), 0.02)
    f.join(f.box((0, y + 0.56, 0), (1.86, 0.3, 1.84), 0.14), 0.1)  # boulders that the mountain on top stands on
    fall(f, (0, 0), (0.782, 0.782), 2.26)
    face = f.box((0, y - 0.02, -1.1), (1.7, 0.86, 0.6), 0.1)
    f.calm = np.maximum(f.calm, 0.8 * (1 - smooth(-0.1, 0.08, face)))


PARTS = {
    "UpperTorso": (torso, (-3.05, -1.5, -1.6), (3.05, 2.1, 2.3), 0),
    "LowerTorso": (lower_torso, (-1.4, -1.8, -0.9), (1.4, -0.6, 1.1), 0),
    "Head": (head, (-1.2, 0.7, -1.5), (1.2, 3.0, 1.3), 0),
}
for side, sign in (("Left", -1), ("Right", 1)):
    for name, make, low, high in (
        ("UpperArm", upper_arm, (0.8, -0.6, -1.0), (2.8, 1.4, 1.0)),
        ("LowerArm", lower_arm, (0.95, -1.5, -1.0), (2.8, 0.5, 1.0)),
        ("Hand", hand, (0.9, -2.1, -1.1), (2.8, -0.8, 0.8)),
        ("UpperLeg", upper_leg, (-0.2, -2.6, -0.6), (1.4, -0.7, 0.9)),
        ("LowerLeg", lower_leg, (-0.2, -3.2, -0.9), (1.4, -1.6, 0.9)),
        ("Foot", foot, (-0.2, -3.2, -1.4), (1.4, -2.4, 0.8)),
    ):
        a, b = (low[0] * sign, high[0] * sign) if sign > 0 else (high[0] * sign, low[0] * sign)
        PARTS[side + name] = (make, (a, *low[1:]), (b, *high[1:]), sign)
OPENS = {"LeftLowerArm": "LeftArm", "RightLowerArm": "RightArm", "LeftLowerLeg": "LeftLeg", "RightLowerLeg": "RightLeg", "Head": "Skull"}


def keep_free(f, name, d, rest):
    """Nothing of him rises above the ground of a town; the land draws its own mountains on it (Grid.Rise)."""
    for id, grid in d["Grids"].items():
        if grid["Kind"] != "Deck" or grid["Part"] != name:
            continue
        for step in grid["Steps"]:
            low, high = np.array(step["Low"]) + rest, np.array(step["High"]) + rest
            ground = low[1] - 0.06  # under the river beds (LandStyle.BaseTop)
            grow = 0.0 if id == "Back" else 0.02
            r = 0.2 if grid["Round"] else 0.001
            qx = np.abs(f.X - (low[0] + high[0]) / 2) - (high[0] - low[0]) / 2 - grow + r
            qz = np.abs(f.Z - (low[2] + high[2]) / 2) - (high[2] - low[2]) / 2 - grow + r
            flat = np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qz, 0) ** 2) + np.minimum(np.maximum(qx, qz), 0) - r
            if id == "Back":  # the walls behind the shelves are fitted stones too, set back where they are uneven
                flat = np.array(np.broadcast_to(flat, f.n))
                I = np.argwhere(np.abs(flat) < 0.14)
                gap, stand, _ = boulders(f.low + I * VOX)
                deep = STYLE.crack * np.exp(-gap / STYLE.soft) + STYLE.bulge * (1 - np.clip(stand, -1, 1)) * 0.8
                flat[tuple(I.T)] -= deep
            over = np.maximum(flat, ground - f.Y)
            f.cut(over, 0.001)
    if name == "UpperTorso":  # room for the head between them
        f.cut(np.maximum(np.maximum(1.12 - f.Y, np.abs(f.X) - 0.72), np.abs(f.Z) - 0.78), 0.02)


def pose(d, name, part):
    m = np.array(d["Poses"][name][part])
    return m[3:].reshape(3, 3), m[:3]


def make_way(f, name, d):
    """No part of him reaches into a town on another part, however he moves, or into a room that one looks into."""
    ra, pa = pose(d, "Rest", name)
    P = [f.X - pa[0], f.Y - pa[1], f.Z - pa[2]]
    for id, grid in d["Grids"].items():
        if grid["Part"] == name:
            continue
        boxes = [(np.array(grid["Low"]), np.array(grid["High"]))] if grid["Kind"] == "Cave" else [
            (np.array(step["Low"]), np.array(step["High"]) + [0, 0.14, 0]) for step in grid["Steps"]
        ]
        for stand in d["Poses"]:
            if id.endswith(("Arm", "Leg")) and stand not in ("Rest", "Idle", "Sit"):
                continue  # one looks into a limb while he stands or sits; bent for a stride, stones may overlap it
            r1, p1 = pose(d, stand, name)
            r2, p2 = pose(d, stand, grid["Part"])
            r, p = r2.T @ r1, r2.T @ (p1 - p2)  # from this part to the one with the room
            for low, high in boxes:
                a, b = low.copy(), high.copy()
                if grid["Kind"] == "Cave" and stand in ("Rest", "Idle", "Sit") and id != "Chest":
                    a[2] -= 0.35 if grid["Faces"] == "Front" else 0  # one looks in from the front
                q = [r[i, 0] * P[0] + r[i, 1] * P[1] + r[i, 2] * P[2] + p[i] - (a[i] + b[i]) / 2 for i in range(3)]
                e = np.maximum.reduce([np.abs(q[i]) - (b[i] - a[i]) / 2 for i in range(3)])
                if e.min() < 0.02:
                    f.cut(e, 0.02)


def build(name, d):
    make, low, high, sign = PARTS[name]
    f = Field(low, high)
    make(f, d, sign) if sign else make(f, d)
    rock(f)
    rest = np.array(d["Poses"]["Rest"][name][:3])
    keep_free(f, name, d, rest)
    if name in ("UpperTorso", "LowerTorso"):
        cave_mouth(f, d)
    make_way(f, name, d)
    if name.endswith("Foot"):
        f.cut(f.Y + 3.06, 0.01)  # a little way into the ground
    out = {}
    if name in OPENS:
        grid = d["Grids"][OPENS[name]]
        a, b = np.array(grid["Low"]) + rest, np.array(grid["High"]) + rest
        front = grid["Faces"] == "Front"
        a[2 if front else 0] += -0.6 if front else 0
        b[2] += 0 if front else 0.6
        hole = f.box((a + b) / 2, b - a + 0.03, 0.03)
        flap = f.box((a + b) / 2, b - a + 0.14, 0.12)  # it lies over the rock around the opening, so that no seam shows
        lid = Field(low, high)
        # The lid is a shell: only its outside is ever seen
        lid.d = np.maximum(np.maximum(f.d - 0.01, flap), -(f.d + 0.2))
        out["Lid" + OPENS[name]] = (lid.d, f.low)
        f.cut(hole, 0.001)
    out[name] = (f.d, f.low)
    return out, f


DOORS = 7  # stones on each side of the chest


def doors(d):
    """What closes the chest: boulders that fit together, each a mesh of its own."""
    low, high = np.array(d["Grids"]["Chest"]["Low"]) + [0, 0.2, 0], np.array(d["Grids"]["Chest"]["High"]) + [0, 0.2, 0]
    f = Field((low[0] - 0.2, low[1] - 0.2, -1.6), (high[0] + 0.2, high[1] + 0.2, -0.8))
    middle = (low + high) / 2
    f.join(f.ell((middle[0], middle[1] - 0.1, -0.7), (1.35, 1.5, 0.62)), 0.02)
    f.cut(-(f.box((middle[0], middle[1], -1.2), (high[0] - low[0], high[1] - low[1], 0.9), 0.3) - 0.03), 0.03)
    f.cut(-0.98 - f.Z, 0.01)
    dice = np.random.default_rng(5)
    best, spots = -1, None
    for _ in range(400):  # well apart
        half = np.c_[dice.uniform(0.12, 0.85, DOORS), dice.uniform(low[1] + 0.1, high[1] - 0.1, DOORS)]
        both = np.vstack([half, half * [-1, 1] + dice.normal(size=half.shape) * 0.05])
        gap = min(np.linalg.norm(both[i] - both[j]) for i in range(len(both)) for j in range(i))
        if gap > best:
            best, spots = gap, both
    far = [np.sqrt((f.X - x) ** 2 + (f.Y - y) ** 2) + 0.02 * np.sin(f.Z * 9 + i) for i, (x, y) in enumerate(spots)]
    far = np.stack([np.broadcast_to(v, f.n) for v in far])
    out = {}
    for i, (x, y) in enumerate(spots):
        others = np.delete(far, i, 0).min(0)
        edge = (far[i] - others) / 2 + 0.008
        g = Field(f.low, f.low + (f.n - 1) * VOX)
        k = 0.12
        h = np.maximum(k - np.abs(f.d - edge), 0) / k
        g.d = (np.maximum(f.d, edge) + h * h * k * 0.25 + 0.012 * (i % 3 - 1)).astype(np.float32)
        out[f"Door{'Right' if x > 0 else 'Left'}{i % DOORS + 1}"] = (g.d, f.low)
    return out, f


def largest(d):
    labels, n = ND.label(d < 0)
    if n > 1:
        sizes = ND.sum(d < 0, labels, range(1, n + 1))
        small = np.isin(labels, [i + 1 for i in range(n) if sizes[i] < sizes.max() * 0.02])
        d = np.where(small, 0.5, d)
    return d


class Shade:
    """How much of the body, and of the ground he stands on, is close around a point: dark under the shoulders and between the
    legs, darkest at the soles. Baked into the colours, because a phone may draw no soft shadows."""

    STEP = 0.066
    LOW, HIGH = np.array([-3.4, -4.4, -2.4]), np.array([3.4, 3.2, 2.8])

    def __init__(self):
        self.full = np.zeros(np.ceil((self.HIGH - self.LOW) / self.STEP).astype(int), np.float32)
        ground = int((-3.0 - self.LOW[1]) / self.STEP)
        self.full[:, :ground] = 1

    def add(self, field, low):
        every = int(round(self.STEP / VOX))
        I = np.argwhere(field[::every, ::every, ::every] < 0)
        J = np.floor((low + I * every * VOX - self.LOW) / self.STEP).astype(int)
        J = J[np.all((J >= 0) & (J < self.full.shape), 1)]
        self.full[tuple(J.T)] = 1

    def ready(self):
        self.near = [ND.gaussian_filter(self.full, reach / self.STEP) for reach in (0.16, 0.42)]

    def light(self, V, N):
        close = 0
        for blurred, reach in zip(self.near, (0.16, 0.42)):
            close = close + ND.map_coordinates(blurred, ((V + N * reach - self.LOW) / self.STEP - 0.5).T, order=1, mode="nearest")
        return 1 - 0.42 * smooth(0.35, 1.15, close)


def main(body, folder, kind="Fieldstone", only=None):
    scatter(kind)
    shade, done = Shade(), []
    d = json.load(open(body))
    os.makedirs(folder, exist_ok=True)
    for name in [*PARTS, "Doors"]:
        if only and name not in only:
            continue
        made, f = doors(d) if name == "Doors" else build(name, d)
        for key, (field, low) in made.items():
            V, T, N = surface(largest(field), low)
            calm = ND.map_coordinates(f.calm, ((V - f.low) / VOX).T, order=1, mode="nearest")
            inside = None
            for grid in d["Grids"].values():
                if grid["Kind"] == "Cave" and grid["Part"] == key:
                    rest = np.array(d["Poses"]["Rest"][key][:3])
                    a, b = np.array(grid["Low"]) + rest, np.array(grid["High"]) + rest
                    off = np.max(np.maximum(a - V, V - b), axis=1)
                    inside = 1 - smooth(0.02, 0.06, off)
            C = colours(V, N, inside, calm)
            if name == "Head":  # dark sockets, and the eyes' glow on them
                C = sockets(V, C, linear(GLOW[kind]))
            shade.add(field, low)
            done.append((key, "UpperTorso" if name == "Doors" else name, V, T, N, C, inside))
            print(key, len(T), V.min(0).round(2), V.max(0).round(2), flush=True)
    shade.ready()
    for key, on, V, T, N, C, inside in done:
        light = shade.light(V, N)
        if inside is not None:  # the caves have lamps of their own
            light = light + (1 - light) * inside
        C = C * light[:, None]
        np.savez(f"{folder}/{key}.npz", On=on, V=V.astype(np.float32), T=T.astype(np.int32), C=C.astype(np.float32))


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    main(*args[:3], set(args[3].split(",")) if len(args) > 3 else None)
