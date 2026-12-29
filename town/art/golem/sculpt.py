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

    def __init__(self, stone, stretch, crack, soft, bulge, tilt, colours, moss=1.2, tops=0.74, patches=0.08):
        self.stone = stone  # how wide a stone is
        self.stretch = np.array(stretch)  # above 1 a stone is shorter along that axis, below 1 longer
        self.crack, self.soft = crack, soft  # how deep and how wide the joints are
        self.bulge = bulge  # how much stones stand out or back
        self.tilt = tilt  # how much each one's face leans, which makes it look cut
        self.colours = colours  # rock, lighter rock, joint, what grows in joints, what lies on top, the same lighter
        self.moss = moss  # how much grows in the joints
        self.patches = patches  # how unevenly it lies there
        self.tops = tops  # how far a face must look up to be covered; above 1: hardly any


KINDS = {
    "Fieldstone": Style(0.40, (0.86, 1.5, 0.86), 0.075, 0.024, 0.045, 0.08, ("#d0ae86", "#f2dab6", "#5a3a26", "#5a8f24", "#76b02c", "#9ccc3e"), 0.45, 0.5, 0.26),
    # Big soft lumps, pressed together by hand
    "Clay": Style(0.62, (1, 1.1, 1), 0.05, 0.06, 0.05, 0, ("#d2814f", "#eaa873", "#8c4d30", "#ecc88c", "#f5d89c", "#fce9bc"), 0.7, 0.86),
    # Broken slabs on top of each other, with snow
    "Slate": Style(0.46, (0.85, 2.4, 0.85), 0.06, 0.022, 0.05, 0.12, ("#6d94c8", "#9bbce2", "#40587f", "#c2d8ec", "#f0f7fc", "#ffffff"), 0.5, 0.72),
    # Upright columns of dark rock with embers between them
    "Ember": Style(0.36, (1.25, 0.6, 1.25), 0.075, 0.026, 0.055, 0.1, ("#7d6c6e", "#ab9896", "#ff7a26", "#ff9f42", "#b8a49e", "#d4c4bc"), 0.2, 0.93),
    # Large cut faces
    "Crystal": Style(0.50, (1.1, 0.75, 1.1), 0.045, 0.016, 0.06, 0.3, ("#ea90bc", "#fabcda", "#b2609f", "#d9a2f2", "#ffe6f3", "#fff7fc"), 0.4, 0.9),
}
STYLE = KINDS["Fieldstone"]
GLOW = {"Fieldstone": "#ffc45c", "Clay": "#78e2d6", "Slate": "#ffe27a", "Ember": "#ff7630", "Crystal": "#6ff0ff"}  # GolemConfig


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


# Where joints and decks lie, in body units from where the shapes below were first drawn
HEAD_Y, HEAD_Z = -0.2, -0.5  # the head hangs low and forward between the shoulders
ARM, LEG = 0.28, 0.12  # how much further out
REACH = 0.24  # how much longer the arms are
DECK = 1.28 + 0.35  # the ground of the shoulders
EYES = [np.array([s * 0.32, 1.71 + HEAD_Y, -0.98 + HEAD_Z]) for s in (-1, 1)]  # GolemShape.Sculpted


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
SPAN_LOW, SPAN_HIGH = np.array([-3.4, -3.6, -2.6]), np.array([3.4, 3.2, 2.6])
SEEDS, STAND, LEAN, TREE = [None] * 4


def scatter(kind):
    global STYLE, SEEDS, STAND, LEAN, TREE
    STYLE = KINDS[kind]
    rng = np.random.default_rng(11)
    count = int(np.prod(SPAN_HIGH - SPAN_LOW) / STYLE.stone**3 * 1.15 * np.prod(STYLE.stretch) / 1.2)
    SEEDS = SPAN_LOW + rng.random((count, 3)) * (SPAN_HIGH - SPAN_LOW)
    if STYLE.patches > 0.1:  # large boulders with nests of small ones between them
        nests = SEEDS[rng.integers(0, count, count // 9)]
        small = nests[rng.integers(0, len(nests), count // 2)] + rng.normal(size=(count // 2, 3)) * 0.14
        SEEDS = np.vstack([SEEDS[: int(count * 0.62)], small])
        count = len(SEEDS)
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


MEADOW = ("#76b02c", "#8ac036")  # the ground of his towns (art/land/mountains.py: FOOT, GREEN)


def colours(V, N, inside=None, calm=None, rim=None):
    r1, r2, joint, moss, g1, g2 = [linear(c) for c in STYLE.colours]
    gap, stand, slow = boulders(V)
    fine = noise(V, 0.035)
    up = N[:, 1]
    C = mix(np.broadcast_to(r1, V.shape), r2, 0.5 + 0.5 * np.clip(stand, -1, 1) + 0.15 * slow)
    seam = np.exp(-gap / 0.03) * (1 if calm is None else 1 - calm)
    C = mix(C, joint, seam * 0.8)
    C = mix(C, moss, seam * STYLE.moss * smooth(0.0, 0.6, up + 0.25 * slow))
    high = 0.2 * smooth(1.3, 1.5, V[:, 1]) * (np.abs(V[:, 0]) > 1) + 0.16 * smooth(2.2, 2.35, V[:, 1])  # greener above
    # Behind the shoulders the green runs out over the rim of the town, and thins out lower down
    high = high + 0.45 * smooth(0.95, 1.3, V[:, 1] + 0.1 * np.sin(5 * V[:, 0] + 1) + 0.12 * slow) * smooth(0.3, 0.5, V[:, 2]) * (V[:, 1] < 1.75)
    green = smooth(STYLE.tops, STYLE.tops + 0.14, high + up + STYLE.patches * slow + 0.03 * fine)
    C = mix(C, mix(np.broadcast_to(g1, V.shape), g2, 0.5 + 0.4 * slow), green)
    if rim is not None:
        # The meadow of a town runs out over his boulders, over some further than over others, whatever stone he is of
        reach = 0.13 + 0.08 * np.clip(stand, -1, 1) + 0.05 * slow
        sod = smooth(reach + 0.07, reach - 0.07, rim) * smooth(-0.1, 0.45, up + 0.15 * slow)
        turf = mix(np.broadcast_to(linear(MEADOW[0]), V.shape), linear(MEADOW[1]), 0.5 + 0.45 * slow)
        C = mix(C, turf * (1 - 0.25 * seam)[:, None], sod)
    C = C * (1 + 0.05 * fine + 0.04 * slow)[:, None]
    C = C * (1 - 0.2 * smooth(0.3, 0.95, -up))[:, None]
    # What he has walked through clings to his feet: green around them. The soles are plain stone, for one looks at them
    # when he sits
    sod = smooth(2.82, 2.92, -V[:, 1] + 0.05 * slow + 0.02 * fine)
    C = mix(C, g1, sod * smooth(-0.35, 0.1, up + 0.2 * slow))
    if inside is not None:
        earth = linear("#6b4a34") * (1 + 0.3 * np.clip(stand, -1, 1) + 0.1 * fine)[:, None] * (1 - 0.45 * np.exp(-gap / 0.03))[:, None]
        C = mix(C, earth, inside)
    return np.clip(C, 0, 1)


def sockets(V, C, glow):
    for eye in EYES:
        P = (V - eye) / (0.27, 0.22, 0.34)
        deep = (1 - smooth(0.75, 1.15, np.linalg.norm(P, axis=1))) * smooth(-1.26, -1.1, V[:, 2] - HEAD_Z)
        near = np.exp(-np.linalg.norm(V - eye, axis=1) / 0.09)
        C = mix(C, linear("#33261c") + glow * 1.6 * near[:, None], deep)
    return C


MOUTH = [(-0.4, 1.3, 0.025), (-0.22, 1.255, 0.05), (0.04, 1.25, 0.062), (0.28, 1.285, 0.052), (0.46, 1.4, 0.025)]  # x, y, half as high


def lipped(V, C):
    """The mouth is dark, with moss on its lower lip."""
    x, y, r = np.array(MOUTH).T
    line, high = np.interp(V[:, 0], x, y), np.interp(V[:, 0], x, r)
    there = (np.abs(V[:, 0] - 0.03) < 0.46) & (V[:, 2] - HEAD_Z < -0.9)
    into = (1 - smooth(0.9, 1.3, np.abs(V[:, 1] - HEAD_Y - line) / high)) * smooth(-1.42, -1.3, V[:, 2] - HEAD_Z) * there
    return mix(C, linear("#2b1d14"), into)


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
    f.join(f.box((0, 0.1, -0.2), (2.14, 2.36, 1.72), 0.34), 0.02)
    f.join(f.ell((0, 0.35, 0.3), (1.12, 1.0, 0.75)), 0.2)
    f.join(f.ell((0, -0.92, -0.35), (1.04, 0.42, 0.95)), 0.2)  # belly
    for s in (-1, 1):
        # High round shoulders, the ground of a town on each, that go over into the arms
        f.join(f.box((s * 1.45, DECK - 0.3, 0), (1.46, 0.7, 1.66), 0.24), 0.16)
        f.join(f.ell((s * 1.85, 0.95, 0.0), (0.82, 0.72, 0.88)), 0.2)
        f.join(f.ell((s * 1.2, 0.85, 0.5), (0.7, 0.7, 0.5)), 0.2)
        f.join(f.ell((s * 1.1, 0.85, -0.72), (0.5, 0.62, 0.42)), 0.2)
        f.join(f.ell((s * 0.98, -0.45, -0.95), (0.18, 0.5, 0.26)), 0.15)
        for at, r in (
            ((2.2, -0.42, 0.34), (0.4, 0.4, 0.46)),
            ((2.2, -0.42, -0.38), (0.4, 0.38, 0.42)),
            ((1.62, -0.42, 0.68), (0.5, 0.38, 0.34)),
            ((1.6, -0.42, -0.7), (0.52, 0.36, 0.34)),
        ):
            f.join(f.ell((s * at[0], DECK + at[1], at[2]), r), 0.2)
    f.join(f.ell((0, 0.62, 0.35), (1.0, 0.44, 0.6)), 0.2)  # a hunched back behind the head
    f.join(f.ell((0, -1.04, -1.1), (1.08, 0.17, 0.6)), 0.12)  # a ledge under the cave
    # A round, hunched back: two uneven humps, and boulders down to the hips
    f.join(f.ell((0, 0.35, 0.5), (1.3, 1.1, 0.95)), 0.25)
    f.join(f.ell((-0.72, 0.62, 0.72), (0.78, 1.02, 0.72)), 0.3)
    f.join(f.ell((0.62, 0.55, 0.8), (0.86, 0.9, 0.74)), 0.3)
    f.join(f.ell((0.05, -0.45, 0.6), (1.12, 0.85, 0.72)), 0.3)
    for id in ("LeftShoulder", "RightShoulder", "Back"):
        foothill(f, d, id)


def foothill(f, d, id, far=0.34, thick=0.45):
    """The rock around a town: as high as its ground at the rim, and from there it rounds down into the body, so that the
    mountain grows out of him. The boulders of rock() stand up out of it and lie sunk in it."""
    top, off = slope(f, d, id)
    out = np.maximum(off, 0)
    ground = top - 0.25 * out - 1.5 * np.minimum(out, 0.35) ** 2 - 1.05 * np.maximum(out - 0.35, 0)
    f.join(np.maximum(np.maximum(f.Y - ground, off - far), top - thick - f.Y), 0.1)
    aside = off - 0.6
    if id == "Back":  # behind the head only
        aside = np.maximum(off - 0.3, 0.8 - f.Z)
    elif id != "Crown":  # on its own side only
        aside = np.maximum(aside, 0.3 - f.X * (-1 if id == "LeftShoulder" else 1))
    f.cut(np.maximum(ground + 0.02 - f.Y, aside), 0.05)


def slope(f, d, id):
    """A town on a mountain: its ground at every X and Z, also beyond it, and how far outside its rim that is"""
    look = lay(d, id)
    top, off = look(f.X[:, 0, 0][:, None], f.Z[0, 0][None])
    return top[:, None, :], off[:, None, :]


def lay(d, id):
    grid = d["Grids"][id]
    low = np.array(grid["Steps"][0]["Low"]) + np.array(d["Poses"]["Rest"][grid["Part"]][:3])
    cell, shape = grid["Cell"], (grid["Rows"], grid["Columns"])
    pad = 12
    rise = np.pad(np.array(grid["Rise"]).reshape(shape), pad, mode="edge")
    land = np.pad(np.array(grid["Land"]).reshape(shape), pad)
    _, near = ND.distance_transform_edt(~land, return_indices=True)
    rise = rise[tuple(near)]  # beyond the rim it is as high as at the nearest place on it
    off = ND.distance_transform_edt(~land) - ND.distance_transform_edt(land)
    off = np.where(off > 0, off - 0.5, off + 0.5) * cell

    def look(x, z):
        at = np.stack(np.broadcast_arrays((z - low[2]) / cell - 0.5 + pad, (x - low[0]) / cell - 0.5 + pad))
        return [ND.map_coordinates(a, at, order=1, mode="nearest").astype(np.float32) + more for a, more in ((rise, np.float32(low[1])), (off, np.float32(0)))]

    return look


def mouth(f, low, high, front, seed, grow=0.07, square=3.2, flare=0.3):
    """The way into a room, below zero inside: no straight edge, a little wider than the room and wider still further out.
    Its corners are round, but reach those of the room, so that every cell stays in sight."""
    ahead = low[2] - f.Z if front else f.Z - high[2]  # how far before the room
    middle, half = (low + high) / 2, (high - low) / 2
    x, y = f.X - middle[0], f.Y - middle[1]
    way = np.arctan2(y, x)
    wave = 1 + 0.05 * np.sin(3 * way + seed) + 0.035 * np.sin(5 * way + 2.3 * seed) + 0.025 * np.sin(8 * way + 4.1 * seed)
    more = grow + flare * np.clip(ahead, 0, 0.5)
    u, v = np.abs(x) / ((half[0] + more) * wave), np.abs(y) / ((half[1] + more) * wave)
    e = ((u**square + v**square) ** (1 / square) - 1) * min(half[0], half[1])
    return np.maximum(e, -0.02 - ahead).astype(np.float32)


def lips(f, low, high, front, seed, count, size):
    """Boulders around a mouth, half in the rock."""
    middle, half = (low + high) / 2, (high - low) / 2 + 0.07
    dice = np.random.default_rng(seed)
    solid = f.d < 0
    for i in range(count):
        a = (i + dice.uniform(-0.25, 0.25)) / count * 2 * np.pi
        c, s = np.cos(a), np.sin(a)
        reach = (abs(c) ** 3 + abs(s) ** 3) ** (-1 / 3)
        r = size * dice.uniform(0.75, 1.3)
        x, y = middle[0] + c * reach * (half[0] + r * 0.9), middle[1] + s * reach * (half[1] + r * 0.9)
        I = [int(round((p - q) / VOX)) for p, q in ((x, f.low[0]), (y, f.low[1]))]
        if not (0 <= I[0] < f.n[0] and 0 <= I[1] < f.n[1]):
            continue
        column = np.flatnonzero(solid[I[0], I[1]])
        if len(column) == 0:
            continue
        z = f.low[2] + column[0 if front else -1] * VOX
        f.join(f.ell((x, y, z + (0.35 if front else -0.35) * r), (r * dice.uniform(1, 1.35), r * dice.uniform(0.8, 1.1), r)), 0.04)


WAVES = {"Chest": 11, "LeftArm": 2, "RightArm": 5, "LeftLeg": 7, "RightLeg": 3, "Skull": 9}


def cave_mouth(f, d):
    """The hole in the chest: wide, with ragged edges."""
    low, high = np.array(d["Grids"]["Chest"]["Low"]) + [0, 0.2, 0], np.array(d["Grids"]["Chest"]["High"]) + [0, 0.2, 0]
    middle, size = (low + high) / 2, high - low
    f.cut(f.box(middle, size + 0.02, 0.02), 0.02)
    f.cut(mouth(f, low, high, True, WAVES["Chest"], 0.02, 4.5, 0.2), 0.05)


def lower_torso(f, d):
    f.join(f.box((0, -1.24, 0.1), (2.0, 0.5, 1.25), 0.22), 0.02)
    for s in (-1, 1):
        f.join(f.ell((s * 0.6, -1.25, 0.1), (0.52, 0.34, 0.6)), 0.15)


def upper_arm(f, d, s):
    # As thick as the shoulder above, and round about the joint, so that it can swing
    f.join(f.ell((s * 1.8, 0.62, -0.02), (0.66, 0.6, 0.82)), 0.02)
    f.join(f.box((s * 1.84, 0.1, 0.0), (1.14, 1.1, 1.14), 0.42), 0.2)


def lower_arm(f, d, s):
    f.join(f.box((s * 1.84, -0.2, -0.05), (1.18, 0.8, 1.16), 0.34), 0.02)
    f.join(f.ell((s * 1.94, -0.58, 0.0), (0.7, 0.64, 0.76)), 0.15)  # a heavy forearm
    f.join(f.box((s * 1.88, -0.9, -0.05), (1.2, 0.5, 1.2), 0.24), 0.15)
    f.join(f.ell((s * 1.98, -0.1, -0.1), (0.76, 0.17, 0.86)), 0.08)  # a ledge at the elbow, for moss


def hand(f, d, s):
    f.join(f.box((s * 1.9, -1.34, -0.05), (1.2, 0.66, 1.16), 0.28), 0.02)
    fingers = np.full(f.n, 9, np.float32)
    for i in range(4):
        x, long = s * (1.51 + i * 0.28), (0.0, 0.07, 0.05, -0.05)[i]
        a = f.cap((x, -1.36, -0.5), (x, -1.64 - long, -0.6), 0.175, 0.165)
        b = f.cap((x, -1.64 - long, -0.6), (x, -1.8 - long, -0.5), 0.165, 0.14)
        fingers = np.minimum(fingers, np.minimum(a, b))
    fingers = np.minimum(fingers, f.cap((s * 1.33, -1.12, -0.35), (s * 1.31, -1.56, -0.58), 0.17, 0.14))
    f.join(fingers, 0.025)
    f.calm = np.maximum(f.calm, 0.45 * (1 - smooth(-0.05, 0.06, fingers)))


def upper_leg(f, d, s):
    f.join(f.cap((s * 0.57, -1.35, 0.28), (s * 0.6, -1.95, 0.3), 0.37, 0.38), 0.02)  # any further forward it would reach into the chest when he sits
    f.join(f.ell((s * 0.62, -1.75, 0.3), (0.46, 0.45, 0.38)), 0.1)


def lower_leg(f, d, s):
    f.join(f.box((s * 0.62, -2.3, -0.03), (1.02, 0.84, 1.12), 0.24), 0.02)
    f.join(f.ell((s * 0.66, -2.66, 0.0), (0.54, 0.28, 0.6)), 0.15)
    f.join(f.ell((s * 0.66, -1.94, -0.3), (0.64, 0.14, 0.56)), 0.08)  # a ledge at the knee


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
    f.Y, f.Z = f.Y - HEAD_Y, f.Z - HEAD_Z
    f.join(f.box((0, y + 0.02, 0.0), (1.48, 1.3, 1.44), 0.34), 0.02)
    f.join(f.box((0, y + 0.45, 0.0), (1.58, 0.46, 1.58), 0.2), 0.1)  # the ground of the crown
    # The face hangs forward, before the shoulders, and is narrower towards the chin
    f.join(f.ell((0, y - 0.04, -0.84), (0.8, 0.6, 0.52)), 0.2)
    f.join(f.box((0, y - 0.36, -0.98), (1.04, 0.5, 0.7), 0.22), 0.15)
    f.join(f.box((0, y - 0.52, -1.12), (0.68, 0.24, 0.46), 0.12), 0.1)
    for s in (-1, 1):
        f.cut(f.ell((s * 0.32, y + 0.11, -1.36), (0.23, 0.16, 0.42)), 0.05)
        f.join(f.box((s * 0.36, y + 0.36, -1.14), (0.84, 0.24, 0.56), 0.11, turn(8, -s * 10, -s * 5)), 0.08)  # brow
        f.join(f.ell((s * 0.5, y - 0.12, -1.16), (0.24, 0.13, 0.2)), 0.1)  # cheek
    f.join(f.box((0, y + 0.1, -1.32), (0.23, 0.5, 0.32), 0.08, turn(-14)), 0.07)  # nose
    f.join(f.ell((0, y - 0.1, -1.45), (0.18, 0.1, 0.14)), 0.05)
    # A crooked mouth, one corner up, thin at both ends
    f.join(f.ell((0.02, y - 0.42, -1.3), (0.44, 0.1, 0.16)), 0.05)  # lower lip
    for (x0, y0, r0), (x1, y1, r1) in zip(MOUTH[:-1], MOUTH[1:]):
        for z in np.arange(-1.62, -1.1, 0.06):
            f.cut(f.cap((x0, y0, z), (x1, y1, z), r0, r1), 0.015)
    f.join(f.box((0, y + 0.56, 0), (1.8, 0.3, 1.8), 0.14), 0.1)  # boulders that the mountain on top stands on
    face = f.box((0, y - 0.06, -1.3), (1.3, 0.8, 0.5), 0.1)
    f.calm = np.maximum(f.calm, 0.75 * (1 - smooth(-0.1, 0.1, face)))
    f.Y, f.Z = f.Y + HEAD_Y, f.Z + HEAD_Z
    foothill(f, d, "Crown", 0.2, 0.25)


PARTS = {
    "UpperTorso": (torso, (-3.05, -1.5, -1.8), (3.05, 2.3, 2.3), 0),
    "LowerTorso": (lower_torso, (-1.4, -1.8, -0.9), (1.4, -0.6, 1.1), 0),
    "Head": (head, (-1.2, 0.5, -2.3), (1.2, 3.0, 1.1), 0),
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
        out = ARM if "Arm" in name or name == "Hand" else LEG
        low = (low[0], low[1] - (REACH if name != "UpperArm" and out == ARM else 0), low[2])
        low, high = (low[0] + out - 0.1, *low[1:]), (high[0] + out + 0.1, *high[1:])
        a, b = (low[0] * sign, high[0] * sign) if sign > 0 else (high[0] * sign, low[0] * sign)
        PARTS[side + name] = (make, (a, *low[1:]), (b, *high[1:]), sign)
OPENS = {"LeftLowerArm": "LeftArm", "RightLowerArm": "RightArm", "LeftLowerLeg": "LeftLeg", "RightLowerLeg": "RightLeg", "Head": "Skull"}


def keep_free(f, name, d, rest):
    """Nothing of him rises above the ground of a town; the land draws its own mountains on it (Grid.Rise)."""
    for id, grid in d["Grids"].items():
        if grid["Kind"] != "Deck" or grid["Part"] != name or grid.get("Pack"):  # shelves lie on rock of their own (shelves.py)
            continue
        top, off = slope(f, d, id)
        f.cut(np.maximum(top - 0.06 - f.Y, off - 0.01), 0.001)  # under the river beds (LandStyle.BaseTop)
        # Outside the rim boulders lean back from it: no wall stands along it
        wave = 0.02 * np.sin(9 * f.X + 1) * np.sin(11 * f.Z + 2)
        f.cut(np.maximum(top - 0.015 + 1.3 * off + wave * smooth(0.02, 0.08, off) - f.Y, off - 0.3), 0.005)
    if name == "UpperTorso":  # room for the head between them
        f.cut(np.maximum(np.maximum(1.02 - f.Y, np.abs(f.X) - 0.72), f.Z - 0.78 - HEAD_Z), 0.02)


def pose(d, name, part):
    m = np.array(d["Poses"][name][part])
    return m[3:].reshape(3, 3), m[:3]


def make_way(f, name, d):
    """No part of him reaches into a town on another part, however he moves, or into a room that one looks into."""
    ra, pa = pose(d, "Rest", name)
    P = [f.X - pa[0], f.Y - pa[1], f.Z - pa[2]]
    for id, grid in d["Grids"].items():
        if grid["Part"] == name or grid.get("Pack"):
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
                    b[2] += 0.7 if grid["Faces"] == "Back" else 0  # and into the head over his back
                q = [r[i, 0] * P[0] + r[i, 1] * P[1] + r[i, 2] * P[2] + p[i] - (a[i] + b[i]) / 2 for i in range(3)]
                e = np.maximum.reduce([np.abs(q[i]) - (b[i] - a[i]) / 2 for i in range(3)])
                if e.min() < 0.02:
                    f.cut(e, 0.02)


def build(name, d):
    make, low, high, sign = PARTS[name]
    f = Field(low, high)
    aside = sign * (ARM if "Arm" in name or "Hand" in name else LEG)
    lower = REACH if "LowerArm" in name or "Hand" in name else 0
    f.X, f.Y = f.X - aside, f.Y + lower
    make(f, d, sign) if sign else make(f, d)
    f.X, f.Y = f.X + aside, f.Y - lower
    rest = np.array(d["Poses"]["Rest"][name][:3])
    if name in OPENS:
        grid = d["Grids"][OPENS[name]]
        room = np.array(grid["Low"]) + rest, np.array(grid["High"]) + rest, grid["Faces"] == "Front", WAVES[OPENS[name]]
        lips(f, *room, *((13, 0.12) if name == "Head" else (11, 0.085)))
    rock(f)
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
        wider = (0.015, 0.1) if name.endswith("Leg") else (0.07, 0.3)  # a leg is hardly wider than its room
        hole = np.minimum(f.box((a + b) / 2, b - a + 0.03, 0.03), mouth(f, *room, grow=wider[0], flare=wider[1]))
        flap = np.minimum(f.box((a + b) / 2, b - a + 0.09, 0.03), mouth(f, *room, grow=wider[0] + 0.07, flare=wider[1]))  # it lies over the rock around the opening, so that no seam shows
        lid = Field(low, high)
        # The lid is a shell: only its outside is ever seen
        lid.d = np.maximum(np.maximum(f.d - 0.01, flap), -(f.d + 0.2))
        out["Lid" + OPENS[name]] = (lid.d, f.low)
        f.cut(hole, 0.001)
    out[name] = (f.d, f.low)
    return out, f


DOORS, RING = 10, 6  # stones on each side of the chest, and how many of them lie along its edge


def doors(d):
    """What closes the chest: boulders that fit together, each a mesh of its own."""
    low, high = np.array(d["Grids"]["Chest"]["Low"]) + [0, 0.2, 0], np.array(d["Grids"]["Chest"]["High"]) + [0, 0.2, 0]
    f = Field((low[0] - 0.3, low[1] - 0.3, -1.6), (high[0] + 0.3, high[1] + 0.3, -0.8))
    middle = (low + high) / 2
    f.join(f.ell((middle[0], middle[1] - 0.1, -0.7), (1.35, 1.5, 0.62)), 0.02)
    f.join(f.box((middle[0], middle[1], -0.9), (2.4, 2.4, 0.5), 0.16), 0.1)
    f.cut(-(mouth(f, low, high, True, WAVES["Chest"], 0.02, 4.5, 0.2) - 0.1), 0.03)  # a little into the rock: no gap along it
    f.cut(-0.98 - f.Z, 0.01)
    rock(f, 0.6)  # the same stones as beside them
    dice = np.random.default_rng(5)
    spots, half = [], (high - low) / 2
    for side in (1, -1):
        for i in range(RING):  # around the edge: these stay while he walks about, and make the rim of the cave
            a = (i + 0.5) / RING * np.pi + dice.uniform(-0.17, 0.17)
            c, s = np.sin(a), np.cos(a)
            reach = 0.93 * (abs(c) ** 3 + abs(s) ** 3) ** (-1 / 3) * dice.uniform(0.8, 1.08)
            spots.append((middle[0] + side * c * reach * half[0], middle[1] + s * reach * half[1]))
        for i in range(DOORS - RING):  # and what fills the middle
            a = (i + 0.5) / (DOORS - RING) * np.pi
            spots.append((middle[0] + side * np.sin(a) * 0.36, middle[1] + np.cos(a) * 0.42 + dice.uniform(-0.05, 0.05)))
    far = [np.sqrt((f.X - x) ** 2 + (f.Y - y) ** 2) + 0.02 * np.sin(f.Z * 9 + i) + 0.05 * np.sin(8 * f.X + 2 * i) * np.sin(7 * f.Y + i) for i, (x, y) in enumerate(spots)]
    far = np.stack([np.broadcast_to(v, f.n) for v in far])
    out = {}
    for i, (x, y) in enumerate(spots):
        others = np.delete(far, i, 0).min(0)
        edge = (far[i] - others) / 2 - (0.02 if i % DOORS < RING else -0.008)  # the rim holds together
        g = Field(f.low, f.low + (f.n - 1) * VOX)
        k = 0.1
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
            rim = None
            for id, grid in d["Grids"].items():
                if grid["Kind"] == "Deck" and grid["Part"] == key and "Rise" in grid:
                    top, off = lay(d, id)(V[:, 0], V[:, 2])
                    off = np.maximum(off, 0) + np.maximum(top - 0.3 - V[:, 1], 0)
                    rim = off if rim is None else np.minimum(rim, off)
            C = colours(V, N, inside, calm, rim)
            if name == "Head":  # dark sockets, and the eyes' glow on them
                C = lipped(V, sockets(V, C, linear(GLOW[kind])))
            shade.add(field, low)
            done.append((key, "UpperTorso" if name == "Doors" else name, V, T, N, C, inside))
            print(key, len(T), V.min(0).round(2), V.max(0).round(2), flush=True)
    shade.ready()
    for key, on, V, T, N, C, inside in done:
        light = shade.light(V, N)
        if on.endswith(("Leg", "Foot")):  # seated, he turns these faces to the viewer, and nothing is close to them then
            light = 1 - (1 - light) * 0.25
        if inside is not None:  # the caves have lamps of their own
            light = light + (1 - light) * inside
        C = C * light[:, None]
        np.savez(f"{folder}/{key}.npz", On=on, V=V.astype(np.float32), T=T.astype(np.int32), C=C.astype(np.float32))


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    main(*args[:3], set(args[3].split(",")) if len(args) > 3 else None)
