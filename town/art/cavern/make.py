#!/usr/bin/env python3
"""Models the rock of the caverns (CAVERNS.md, "The rock, as modelled") and writes it as the set "Cavern".

    pip install bpy scipy scikit-image
    cd town && python3 art/cavern/make.py [sheet.png]

A shape is a handful of rounded, chiselled blocks melted together (a field of distances), turned into a skin, thinned out in
Blender and painted: darker in the creases, darker on top than on the face, so that rock seen from above stays behind the
floor. All of it is nearly grey, for the game tints it by the kind of rock. Lengths are cells of a cavern. Every mesh fills
exactly the box that its comment in SHAPES names, for CavernStyle.Mesh counts on it; the front looks towards -Z, Y is up.
"""
import math
import os
import sys

import bpy
import numpy as np
from skimage.measure import marching_cubes

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import pack

HERE = os.path.dirname(os.path.abspath(__file__))


# Fields of distances ---------------------------------------------------------------------------------------------------
def turned(yaw=0, pitch=0, roll=0):
    a, b, c = (math.radians(v) for v in (yaw, pitch, roll))
    y = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
    x = np.array([[1, 0, 0], [0, math.cos(b), -math.sin(b)], [0, math.sin(b), math.cos(b)]])
    z = np.array([[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]])
    return y @ x @ z


def melt(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def carve(a, b, k):
    return -melt(-a, -b, k)


def block(p, middle, half, round_, turn=None, cuts=()):
    """A rounded box; `cuts` are (normal, how far from the middle) of the planes that chisel it."""
    q = p - np.array(middle, float)
    if turn is not None:
        q = q @ turn
    d = np.abs(q) - (np.array(half, float) - round_)
    d = np.linalg.norm(np.maximum(d, 0), axis=-1) + np.minimum(d.max(-1), 0) - round_
    for normal, off in cuts:
        n = np.array(normal, float)
        d = carve(d, q @ (n / np.linalg.norm(n)) - off, 0.12)
    return d


def ripples(seed, waves, count=9):
    r = np.random.default_rng(seed)
    ways = r.normal(size=(count, 3))
    ways = ways / np.linalg.norm(ways, axis=1)[:, None] * r.uniform(0.6, 1.5, (count, 1)) * waves
    at = r.uniform(0, math.tau, count)
    return lambda p: np.sin(p @ ways.T + at).mean(-1) * math.sqrt(count) * 0.7


def chisel(r, half, count, deep=0.16):
    """Planes that take off corners of a block"""
    cuts = []
    for _ in range(count):
        n = np.array([r.uniform(-1, 1), r.uniform(-0.5, 0.9), r.uniform(-1, 0.35)])
        n = n / np.linalg.norm(n)
        cuts.append((n, float(np.abs(n) @ np.array(half)) * r.uniform(0.62, 0.8)))
    return cuts


# The shapes ------------------------------------------------------------------------------------------------------------
def cliff(seed, columns, lean):
    """Courses of rounded blocks before a solid core: the foot comes forward, the top stands back."""
    r = np.random.default_rng(seed)
    wide, high = 4.4, 4.2
    blocks = []
    levels = [(-0.35, 1.25, -0.42), (1.05, 2.65, -0.12), (2.4, 3.8, 0.28)]
    for course, (low, top, front) in enumerate(levels):
        edges = np.linspace(-wide / 2, wide / 2, columns[course] + 1)
        edges[1:-1] += r.uniform(-0.38, 0.38, len(edges) - 2)
        for a, b in zip(edges[:-1], edges[1:]):
            half = [(b - a) / 2 + 0.12, (top - low) / 2 + r.uniform(-0.05, 0.4), 0.95]
            out = front + r.uniform(-0.16, 0.2) + 0.12 * abs(a + b) / wide
            where = [(a + b) / 2, (low + top) / 2 + r.uniform(-0.28, 0.28), out + half[2]]
            turn = turned(r.uniform(-22, 22), r.uniform(0, lean), r.uniform(-15, 15))
            blocks.append((where, half, r.uniform(0.28, 0.46), turn, chisel(r, half, 6)))
    noise = ripples(seed, 2.1)

    def field(p):
        d = block(p, [0, 1.65, 1.8], [wide / 2 - 0.1, 2.0, 1.15], 0.5)
        for where, half, soft, turn, cuts in blocks:
            d = melt(d, block(p, where, half, soft, turn, cuts), 0.1)
        return d + 0.05 * noise(p)

    return field, ((-2.6, 2.6), (-0.3, 4.4), (-1.1, 2.6))


def nose(seed):
    """A round pier for a corner of rock that comes out into the floor; closed all the way round."""
    r = np.random.default_rng(seed)
    blocks = []
    for low, top, wide, count in [(-0.35, 1.3, 1.12, 5), (1.0, 2.7, 0.92, 4), (2.3, 3.9, 0.72, 3)]:
        begin = r.uniform(0, 360)
        for i in range(count):
            angle = math.radians(begin + (i + r.uniform(-0.2, 0.2)) * 360 / count)
            half = [wide * 0.62, (top - low) / 2 + r.uniform(0, 0.2), wide * 0.55]
            where = [math.cos(angle) * wide * 0.52, (low + top) / 2 + r.uniform(-0.1, 0.1), math.sin(angle) * wide * 0.52]
            turn = turned(-math.degrees(angle) - 90 + r.uniform(-15, 15), r.uniform(0, 10), r.uniform(-8, 8))
            blocks.append((where, half, 0.26, turn, chisel(r, half, 4)))
    noise = ripples(seed, 2.4)

    def field(p):
        d = block(p, [0, 1.6, 0], [0.7, 2.0, 0.7], 0.5)
        for where, half, soft, turn, cuts in blocks:
            d = melt(d, block(p, where, half, soft, turn, cuts), 0.1)
        return d + 0.04 * noise(p)

    return field, ((-1.9, 1.9), (-0.3, 4.4), (-1.9, 1.9))


def nook(seed):
    """Fallen blocks heaped in a corner where two walls meet, high at the back (+Z), low in front."""
    r = np.random.default_rng(seed)
    blocks = []
    for i in range(9):
        back = r.uniform(0, 1)
        x = r.uniform(-1.3, 1.3) * (1.1 - back * 0.45)
        size = 0.42 + back * 0.55 + r.uniform(-0.05, 0.12)
        half = [size * r.uniform(0.85, 1.15), size * r.uniform(0.75, 1.3), size * 0.9]
        where = [x, -0.2 + half[1] * 0.75 + back * 1.35, -0.75 + back * 1.55]
        blocks.append((where, half, size * 0.32, turned(r.uniform(-40, 40), r.uniform(-14, 14), r.uniform(-16, 16)), chisel(r, half, 4)))
    noise = ripples(seed, 2.4)

    def field(p):
        d = block(p, [0, 0.7, 1.0], [1.15, 1.5, 0.7], 0.5, turned(0, 24))
        for where, half, soft, turn, cuts in blocks:
            d = melt(d, block(p, where, half, soft, turn, cuts), 0.08)
        return d + 0.03 * noise(p)

    return field, ((-2.4, 2.4), (-0.25, 3.6), (-1.8, 1.7))


def boulder(seed, half, cuts):
    r = np.random.default_rng(seed)
    planes = chisel(r, half, cuts)
    noise = ripples(seed, 2.5 / max(half))
    return (
        lambda p: block(p, [0, 0, 0], half, min(half) * 0.62, turned(r.integers(0, 90)), planes) + 0.03 * max(half) * noise(p),
        tuple((-1.6 * max(half), 1.6 * max(half)) for _ in range(3)),
    )


def rubble(seed):
    r = np.random.default_rng(seed)
    stones = []
    for i in range(6):
        size = [0.5, 0.4, 0.36, 0.28, 0.24, 0.2][i]
        angle, far = i * 2.4 + r.uniform(-0.3, 0.3), 0.0 if i == 0 else 0.42 + i * 0.09
        half = [size, size * 0.75, size * 0.85]
        stones.append(([math.cos(angle) * far, size * 0.42, math.sin(angle) * far * 0.8], half, size * 0.4, turned(r.uniform(0, 90), r.uniform(-15, 15), r.uniform(-15, 15)), chisel(r, half, 4)))

    def field(p):
        d = None
        for where, half, soft, turn, cuts in stones:
            one = block(p, where, half, soft, turn, cuts)
            d = one if d is None else melt(d, one, 0.03)
        return d

    return field, ((-1.6, 1.6), (0, 1.2), (-1.6, 1.6))


def spire(seed):
    """Three dripstones on one foot, each a stack of rounded collars"""
    r = np.random.default_rng(seed)
    cones = [(0, 0, 0.62, 3.0), (0.62, 0.3, 0.42, 1.75), (-0.5, 0.42, 0.36, 1.2)]
    noise = ripples(seed, 3.2)
    at = r.uniform(0, 6)

    def field(p):
        d = None
        for x, z, wide, high in cones:
            up = np.clip(p[..., 1] / high, -0.3, 1.2)
            radius = wide * np.power(np.clip(1.04 - up, 0, 2), 0.85)
            radius = radius * (1 + 0.1 * np.sin(p[..., 1] * 6.5 + at + x))
            lean = 0.07 * p[..., 1]
            far = np.sqrt((p[..., 0] - x - lean * x) ** 2 + (p[..., 2] - z) ** 2)
            one = np.maximum((far - radius) * 0.85, p[..., 1] - high)
            d = one if d is None else melt(d, one, 0.16)
        d = melt(d, block(p, [0.05, 0, 0.15], [0.95, 0.24, 0.8], 0.22), 0.25)
        return d + 0.03 * noise(p)

    return field, ((-1.6, 1.8), (0, 3.2), (-1.5, 1.6))


def rib(seed):
    """A claw of rock: it stands in front (-Z), bends in and ends over the middle (+Z)"""
    r = np.random.default_rng(seed)
    path = [(0, -0.2, 0.55), (0, 1.5, 0.28), (0, 3.0, 0.75), (0, 4.1, 1.85), (0, 4.55, 3.0)]
    thick = [0.62, 0.5, 0.46, 0.38, 0.2]
    joints = []
    for i in range(len(path) - 1):
        a, b = np.array(path[i], float), np.array(path[i + 1], float)
        way = (b - a) / np.linalg.norm(b - a)
        pitch = math.degrees(math.atan2(way[2], way[1]))
        half = [(thick[i] + thick[i + 1]) / 2, np.linalg.norm(b - a) / 2 + 0.22, (thick[i] + thick[i + 1]) / 2 * 1.1]
        joints.append(((a + b) / 2, half, 0.2, turned(r.uniform(-8, 8), pitch, 0), chisel(r, half, 3)))
    noise = ripples(seed, 2.6)

    def field(p):
        d = block(p, [0, -0.1, 0.55], [0.95, 0.5, 0.9], 0.35)
        for where, half, soft, turn, cuts in joints:
            d = melt(d, block(p, where, half, soft, turn, cuts), 0.09)
        return d + 0.03 * noise(p)

    return field, ((-1.3, 1.3), (-0.1, 5.2), (-0.8, 3.6))


def skin(field, bounds, step):
    """The skin of a field"""
    axes = [np.arange(low - step, high + step * 1.01, step) for low, high in bounds]
    p = np.stack(np.meshgrid(*axes, indexing="ij"), -1)
    values = field(p)
    V, F, _, _ = marching_cubes(values, 0, spacing=(step,) * 3)
    V = V + [axis[0] for axis in axes]
    a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    assert (np.cross(b - a, c - a) * (a - V.mean(0))).sum() > 0, "inside out"
    return V, F


def shade(field):
    """Creases dark, the face light, the top dark"""

    def paint(V, N):
        deep = np.clip(field(V + N * 0.3) / 0.3, 0, 1) * 0.6 + np.clip(field(V + N * 0.9) / 0.9, 0, 1) * 0.4
        up = np.clip((N[:, 1] - 0.45) / 0.45, 0, 1)
        return deep, up

    return paint


# Blender ---------------------------------------------------------------------------------------------------------------
def thing(name, V, F, most, angle=30):
    """Corners and faces in the game's axes, as an object in Blender's, thinned to `most` triangles; sharp edges stay sharp."""
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(np.stack([V[:, 0], -V[:, 2], V[:, 1]], -1).tolist(), [], F.tolist())
    mesh.validate()
    one = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(one)
    if len(F) > most:
        modifier = one.modifiers.new("light", "DECIMATE")
        modifier.ratio = most / len(F)
        bpy.context.view_layer.update()
        thin = bpy.data.meshes.new_from_object(one.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        one.modifiers.clear()
        one.data = thin
    one.data.polygons.foreach_set("use_smooth", np.ones(len(one.data.polygons), bool))
    one.data.set_sharp_from_angle(angle=math.radians(angle))
    return one


def corners(one):
    P = np.empty(len(one.data.vertices) * 3, np.float32)
    one.data.vertices.foreach_get("co", P)
    P = P.reshape(-1, 3).astype(float)
    N = np.empty(len(one.data.vertices) * 3, np.float32)
    one.data.vertices.foreach_get("normal", N)
    N = N.reshape(-1, 3).astype(float)
    return np.stack([P[:, 0], P[:, 2], -P[:, 1]], -1), np.stack([N[:, 0], N[:, 2], -N[:, 1]], -1)


def fit(one, box):
    """Stretches it a little so that it fills its box exactly"""
    V, _ = corners(one)
    low, high = V.min(0), V.max(0)
    want = np.array(box, float).T
    V = (V - low) / (high - low) * (want[1] - want[0]) + want[0]
    one.data.vertices.foreach_set("co", np.stack([V[:, 0], -V[:, 2], V[:, 1]], -1).astype(np.float32).ravel())
    one.data.update()


def paint(one, colour):
    layer = one.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    layer.data.foreach_set("color", np.c_[np.clip(colour, 0, 1), np.ones(len(colour))].astype(np.float32).ravel())


def tone(light, V, seed):
    """Grey of that lightness (as the eye sees it), a little warmer here and cooler there"""
    warm = ripples(seed + 50, 0.9, 5)(V)[:, None] * np.array([0.022, 0.0, -0.026])
    grey = np.clip(light[:, None] * (1 + warm), 0, 1)
    return np.where(grey <= 0.04045, grey / 12.92, ((grey + 0.055) / 1.055) ** 2.4)


def stone(name, made, seed, box, most, step=0.13, drop=None, top=0.66, face=0.98):
    """`drop`: takes the faces away that nobody ever sees, by their middle and normal"""
    field, bounds = made
    V, F = skin(field, bounds, step)
    if drop:
        a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
        n = np.cross(b - a, c - a)
        n = n / np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
        F = F[~drop((a + b + c) / 3, n)]
    one = thing(name, V, F, most)
    V, N = corners(one)
    deep, up = shade(field)(V, N)
    speck = ripples(seed + 9, 3.0)(V) * 0.035
    light = (0.3 + 0.7 * deep) * (face + (top - face) * up) + speck
    paint(one, tone(light, V, seed))
    fit(one, box)
    return one


def top(name, seed, most, across=10.0):
    """A broad slab of worn bedrock: plates that lie a little askew, the rim turned down so that the next one covers it"""
    r = np.random.default_rng(seed)
    n = 41
    line = np.linspace(-1, 1, n)
    x, z = np.meshgrid(line, line, indexing="ij")
    seeds = r.uniform(-1, 1, (13, 2))
    tilt, lift = r.normal(0, 0.028, (13, 2)), r.uniform(-0.09, 0.09, 13)
    p = np.stack([x, z], -1).reshape(-1, 1, 2)
    wave = ripples(seed, 3.0)(np.stack([x, x * 0, z], -1)).reshape(-1)
    p = p + 0.05 * wave[:, None, None]
    far = np.linalg.norm(p - seeds[None], axis=-1)
    order = np.sort(far, axis=1)
    each = lift + ((p - seeds[None]) * tilt * across / 2).sum(-1)
    weight = np.exp(-(far - order[:, :1]) * 15)
    h = (each * weight).sum(1) / weight.sum(1)
    seam = np.clip((order[:, 1] - order[:, 0]) / 0.075, 0, 1)
    h = h - 0.05 * (1 - seam) + 0.1 * wave
    angle = np.arctan2(z, x).reshape(-1)
    waves = [r.uniform(0, math.tau) for _ in range(4)]
    edge = 0.93 + 0.05 * np.sin(angle * 3 + waves[0]) + 0.035 * np.sin(angle * 5 + waves[1]) + 0.025 * np.sin(angle * 8 + waves[2])
    square = (np.abs(x) ** 3 + np.abs(z) ** 3).reshape(-1) ** (1 / 3)
    rim = np.clip((edge - square) / 0.3, 0, 1)
    h = h * rim - (1 - rim) ** 2.2 * 1.0
    V = np.stack([x.reshape(-1) * across / 2, h, z.reshape(-1) * across / 2], -1)
    # The grid's corners outside the outline are drawn in to it
    pull = np.minimum(1, edge * 1.02 / np.maximum(square, 1e-6))
    V[:, 0] *= pull
    V[:, 2] *= pull
    i, j = np.meshgrid(np.arange(n - 1), np.arange(n - 1), indexing="ij")
    a, b, c, d = (i * n + j).ravel(), ((i + 1) * n + j).ravel(), ((i + 1) * n + j + 1).ravel(), (i * n + j + 1).ravel()
    F = np.concatenate([np.stack([a, d, c], -1), np.stack([a, c, b], -1)])
    light = 0.8 + 0.08 * seam + 0.07 * wave
    which = far.argmin(1)
    light = light + r.uniform(-0.02, 0.02, 13)[which]
    one = thing(name, V, F, most, 60)
    from scipy.spatial import cKDTree

    now, _ = corners(one)
    near = cKDTree(V).query(now)[1]
    paint(one, tone(light[near], now, seed))
    fit(one, ((-across / 2, across / 2), (-1.0, 0.3), (-across / 2, across / 2)))
    return one


def sheet(name, seed, most, columns, rows, place, angle=30):
    """A bent sheet; `place(u, v)` gives corners and lightness, u to the right and v away, its upper side outside"""
    u, v = np.meshgrid(np.linspace(-1, 1, columns), np.linspace(-1, 1, rows), indexing="ij")
    V, light = place(u.reshape(-1), v.reshape(-1))
    i, j = np.meshgrid(np.arange(columns - 1), np.arange(rows - 1), indexing="ij")
    a, b, c, d = (i * rows + j).ravel(), ((i + 1) * rows + j).ravel(), ((i + 1) * rows + j + 1).ravel(), (i * rows + j + 1).ravel()
    F = np.concatenate([np.stack([a, d, c], -1), np.stack([a, c, b], -1)])
    return V, F, light


def slope(name, seed, most):
    """Where the drawn rock ends it falls away into the dark, towards -Z"""
    noise, fine = ripples(seed, 0.55), ripples(seed + 1, 1.4)

    def place(u, v):
        t = (1 - v) / 2  # 0 at the rock, 1 far out
        x = u * 7
        steps = np.round(t * 4 + 0.25 * np.sin(x * 0.9 + 1)) / 4
        fall = 0.55 * t + 0.45 * steps
        rough = noise(np.stack([x, t * 9, t * 0], -1))
        side = np.clip((np.abs(u) - 0.72) / 0.28, 0, 1)  # the ends go under the next one
        y = -9 * fall ** 1.35 + 0.35 * rough * np.sin(t * math.pi) + 0.15 * fine(np.stack([x, t * 9, t * 0], -1)) - 0.5 * side
        z = -10 * t ** 0.85 + 0.5 * rough * t
        light = (0.82 + 0.1 * rough) * np.clip(1 - t * 1.05, 0, 1) ** 0.8 + 0.02
        return np.stack([x, y, z], -1), light

    V, F, light = sheet(name, seed, most, 31, 31, place)
    return worn(name, V, F, light, most, seed, ((-7, 7), (-9, 0), (-10, 0)))


def worn(name, V, F, light, most, seed, box, angle=32):
    from scipy.spatial import cKDTree

    one = thing(name, V, F, most, angle)
    now, _ = corners(one)
    paint(one, tone(light[cKDTree(V).query(now)[1]], now, seed))
    fit(one, box)
    return one


def roof(name, seed, most, across=10.0):
    """A plate of the ceiling, seen from below only: a cluster of worn, rounded stones that bulge down, the rim turned up so that
    the next one covers it. Its faces look down, so whoever is above it looks through. Height 0 is the ceiling's own."""
    r = np.random.default_rng(seed)
    n = 45
    line = np.linspace(-1, 1, n)
    x, z = np.meshgrid(line, line, indexing="ij")
    seeds = []
    while len(seeds) < 15:
        one = r.uniform(-1, 1, 2)
        if all(np.linalg.norm(one - other) > 0.36 for other in seeds):
            seeds.append(one)
    seeds = np.array(seeds)
    count = len(seeds)
    drop, tilt = r.uniform(0.0, 0.42, count), r.normal(0, 0.07, (count, 2))
    p = np.stack([x, z], -1).reshape(-1, 1, 2)
    wave = ripples(seed, 2.6)(np.stack([x, x * 0, z], -1)).reshape(-1)
    p = p + 0.06 * wave[:, None, None]
    far = np.linalg.norm(p - seeds[None], axis=-1)
    order = np.sort(far, axis=1)
    each = drop + ((p - seeds[None]) * tilt * across / 2).sum(-1)
    weight = np.exp(-(far - order[:, :1]) * 22)
    h = (each * weight).sum(1) / weight.sum(1)
    seam = np.clip((order[:, 1] - order[:, 0]) / 0.26, 0, 1)
    bulge = np.sqrt(1 - (1 - seam) ** 2)
    h = 0.42 * bulge + h - 0.36 + 0.06 * wave
    angle = np.arctan2(z, x).reshape(-1)
    waves = [r.uniform(0, math.tau) for _ in range(3)]
    edge = 0.95 + 0.03 * np.sin(angle * 3 + waves[0]) + 0.02 * np.sin(angle * 5 + waves[1])
    square = (np.abs(x) ** 3 + np.abs(z) ** 3).reshape(-1) ** (1 / 3)
    rim = np.clip((edge - square) / 0.24, 0, 1)
    h = h * rim - (1 - rim) ** 2 * 1.5
    V = np.stack([x.reshape(-1) * across / 2, -h, z.reshape(-1) * across / 2], -1)
    pull = np.minimum(1, edge * 1.02 / np.maximum(square, 1e-6))
    V[:, 0] *= pull
    V[:, 2] *= pull
    i, j = np.meshgrid(np.arange(n - 1), np.arange(n - 1), indexing="ij")
    a, b, c, d = (i * n + j).ravel(), ((i + 1) * n + j).ravel(), ((i + 1) * n + j + 1).ravel(), (i * n + j + 1).ravel()
    F = np.concatenate([np.stack([a, c, d], -1), np.stack([a, b, c], -1)])
    light = 0.44 + 0.46 * bulge + 0.05 * wave + r.uniform(-0.05, 0.05, count)[far.argmin(1)]
    light = light * (0.7 + 0.3 * rim)
    return worn(name, V, F, light, most, seed, ((-across / 2, across / 2), (-0.5, 1.5), (-across / 2, across / 2)), 34)


def crag(seed, columns):
    """The wall over a cliff, and the shoulder where the roof steps up: rounded blocks that come forward the higher they
    are, until the roof goes on from them; closed below, where it hangs over a lower roof. Behind it is broader than in
    front, so that no wedge opens where the wall bends away."""
    r = np.random.default_rng(seed)
    wide = 4.4
    blocks = []
    levels = [(0.05, 1.55, -0.2), (1.25, 2.85, -0.3), (2.5, 4.0, -0.72)]
    for course, (low, top, front) in enumerate(levels):
        edges = np.linspace(-wide / 2, wide / 2, columns[course] + 1)
        edges[1:-1] += r.uniform(-0.4, 0.4, len(edges) - 2)
        for a, b in zip(edges[:-1], edges[1:]):
            half = [(b - a) / 2 + 0.14, (top - low) / 2 + r.uniform(0.0, 0.3), 1.0]
            out = front + r.uniform(-0.16, 0.18) + 0.12 * abs(a + b) / wide
            where = [(a + b) / 2, (low + top) / 2 + r.uniform(-0.2, 0.2), out + half[2]]
            turn = turned(r.uniform(-18, 18), r.uniform(-14, 2), r.uniform(-12, 12))
            blocks.append((where, half, r.uniform(0.34, 0.52), turn, chisel(r, half, 5)))
    noise = ripples(seed, 2.0)

    def field(p):
        d = block(p, [0, 2.1, 1.7], [wide / 2 - 0.1, 1.85, 1.5], 0.5)
        d = melt(d, block(p, [0, 1.95, 2.2], [3.15, 1.8, 1.05], 0.3), 0.3)
        for where, half, soft, turn, cuts in blocks:
            d = melt(d, block(p, where, half, soft, turn, cuts), 0.12)
        return d + 0.05 * noise(p)

    return field, ((-3.5, 3.5), (-0.6, 4.7), (-1.4, 3.6))


def unseen(at, normal):
    """The back and the top of a crag"""
    return ((at[:, 2] > 2.9) & (normal[:, 2] > 0.6)) | ((at[:, 1] > 3.7) & (normal[:, 1] > 0.7))


def heart(name, seed):
    """The heart stone: a grown crystal of rounded facets"""
    r = np.random.default_rng(seed)
    cuts = []
    for ring, tilt in [(6, 0.0), (6, 0.62), (6, -0.62)]:
        for i in range(ring):
            angle = (i + (0.5 if tilt else 0) + r.uniform(-0.1, 0.1)) / ring * math.tau
            cuts.append(([math.cos(angle), tilt * r.uniform(0.85, 1.1), math.sin(angle)], r.uniform(0.8, 0.88)))
    field = lambda p: block(p, [0, 0, 0], [1, 1.45, 1], 0.55, None, cuts)
    V, F = skin(field, ((-1.3, 1.3), (-1.8, 1.8), (-1.3, 1.3)), 0.11)
    one = thing(name, V, F, 180, 16)
    V, N = corners(one)
    light = 0.86 + 0.14 * np.sin(N[:, 0] * 3 + 1) * np.cos(N[:, 2] * 4) + 0.06 * N[:, 1]
    paint(one, np.clip(light, 0.55, 1)[:, None] * np.ones(3))
    fit(one, ((-1, 1), (-1.5, 1.5), (-1, 1)))
    return one


def hidden(back=None):
    """Faces on the ground's side, and at the back of a wall"""

    def drop(at, normal):
        gone = (at[:, 1] < 0.02) & (normal[:, 1] < -0.7)
        if back is not None:
            gone |= (at[:, 2] > back) & (normal[:, 2] > 0.6)
        return gone

    return drop


# Name: how it is made. The box is what CavernStyle.Mesh reads: x, y and z from the line where rock and floor meet.
WALL = ((-2.2, 2.2), (-0.25, 4.0), (-0.55, 2.75))
CRAG = ((-3.2, 3.2), (0, 4.0), (-0.9, 3.2))
SHAPES = {
    "Cliff1": lambda n: stone(n, cliff(3, (4, 3, 3), 9), 3, WALL, 580, drop=hidden(2.45)),
    "Cliff2": lambda n: stone(n, cliff(12, (3, 3, 2), 12), 12, WALL, 580, drop=hidden(2.45)),
    "Cliff3": lambda n: stone(n, cliff(27, (3, 4, 3), 6), 27, WALL, 580, drop=hidden(2.45)),
    "Nose": lambda n: stone(n, nose(5), 5, ((-1.4, 1.4), (-0.25, 4.0), (-1.4, 1.4)), 380, drop=hidden()),
    "Nook": lambda n: stone(n, nook(8), 8, ((-1.9, 1.9), (-0.2, 3.3), (-1.4, 1.6)), 420, drop=hidden(1.45)),
    "Top1": lambda n: top(n, 4, 420),
    "Top2": lambda n: top(n, 15, 420),
    "Slope": lambda n: slope(n, 6, 260),
    "Roof1": lambda n: roof(n, 11, 460),
    "Roof2": lambda n: roof(n, 23, 460),
    "Crag1": lambda n: stone(n, crag(4, (3, 3, 2)), 4, CRAG, 420, drop=unseen, top=0.85),
    "Crag2": lambda n: stone(n, crag(19, (2, 3, 3)), 19, CRAG, 420, drop=unseen, top=0.85),
    "Boulder1": lambda n: stone(n, boulder(2, [1, 0.72, 0.85], 7), 2, ((-0.5, 0.5),) * 3, 160, step=0.11, top=0.8),
    "Boulder2": lambda n: stone(n, boulder(9, [1, 0.85, 0.7], 8), 9, ((-0.5, 0.5),) * 3, 160, step=0.11, top=0.8),
    "Rubble": lambda n: stone(n, rubble(4), 4, ((-0.5, 0.5), (0, 0.5), (-0.5, 0.5)), 260, step=0.055, drop=hidden(), top=0.85),
    "Spire": lambda n: stone(n, spire(3), 3, ((-0.5, 0.5), (0, 1.4), (-0.5, 0.5)), 300, step=0.09, drop=hidden(), top=0.85),
    "Rib": lambda n: stone(n, rib(7), 7, ((-0.95, 0.95), (0, 5), (-0.4, 3.2)), 340, step=0.12, drop=hidden(), top=0.8),
    "Heart": lambda n: heart(n, 5),
}


def picture(path, things):
    """All of them side by side, for a look"""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples, scene.cycles.device = 24, "CPU"
    scene.render.resolution_x, scene.render.resolution_y = 1920, 1200
    material = bpy.data.materials.new("Rock")
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    colour = nodes.new("ShaderNodeVertexColor")
    colour.layer_name = "Col"
    links.new(colour.outputs[0], nodes["Principled BSDF"].inputs["Base Color"])
    nodes["Principled BSDF"].inputs["Roughness"].default_value = 1
    for i, one in enumerate(things):
        big = max(one.dimensions)
        one.scale = (4.2 / big,) * 3
        one.rotation_euler = (0, 0, math.radians(25))
        if one.name.startswith("Roof"):
            one.rotation_euler = (math.radians(180), 0, 0)
        one.location = ((i % 5 - 2) * 5, -(i // 5) * 5.5, 0)
        one.data.materials.clear()
        one.data.materials.append(material)
    for energy, turn in ((3, (0.7, 0.3, 0.4)), (1, (0.9, -0.6, 2.5))):
        light = bpy.data.lights.new("Sun", "SUN")
        light.energy = energy
        lamp = bpy.data.objects.new("Sun", light)
        lamp.rotation_euler = turn
        scene.collection.objects.link(lamp)
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.data.lens = 50
    # The front is Blender's +Y
    camera.location = (0, 24, 26)
    camera.rotation_euler = (math.radians(49), 0, math.radians(180))
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.world = bpy.data.worlds.new("World")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main(path=None):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    out = pack.start("Cavern")
    things, total = [], 0
    for name, model in SHAPES.items():
        one = model(name)
        pack.write_object(out, name, one)
        one.data.calc_loop_triangles()
        count = len(one.data.loop_triangles)
        total += count
        print(f"{name}: {count} triangles")
        things.append(one)
    print(f"{len(things)} shapes, {total} triangles")
    if path:
        picture(path, things)


if __name__ == "__main__":
    main(*sys.argv[1:])
