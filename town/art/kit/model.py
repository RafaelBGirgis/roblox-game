"""Shapes, paint and light-weight meshes for the game's models. Blender's axes: Z up, a model looks along +Y, 1 unit = 1 stud.

    from model import *
    def Bush(m):                      # one function for each model; its foot is at 0, 0, 0
        m.add(crown((0, 0, 3), (4, 4, 3), seed=1), "#4f8f3c", top="#9cc85a")
        m.glow(ball((0, 0, 7), 0.4), "#ffd98a")   # becomes a Neon part of its own
        m.tris = 300                  # what the finished model may weigh

A shape is a Mesh with V (corners) and T (triangles); every function returns a new one. See art/kit/export.py.
"""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector, noise as bnoise
from mathutils.bvhtree import BVHTree
from scipy.spatial import cKDTree


# One palette for the golem and the land he walks on (agreed with art/golem). Use these before any colour of your own.
ROCK, ROCK_TOP, ROCK_LOW, CRACK = "#8b857d", "#aca69c", "#5d564d", "#40392f"
MOSS, MOSS_TOP, MOSS_LOW = "#446b2c", "#5c8439", "#3f5c2a"
LEAF, LEAF_TOP, LEAF_LOW = "#4d7434", "#84a047", "#2c4a2b"
BARK, BARK_LOW = "#6b4c36", "#41301f"
CALM = 0.84  # of the saturation of any colour that is painted


class Mesh:
    def __init__(self, V, T, C=None, S=None):
        self.V, self.T = np.asarray(V, float).reshape(-1, 3), np.asarray(T, int).reshape(-1, 3)
        self.C = C  # colour of each corner
        self.S = S  # degrees: edges flatter than this look round

    def copy(self):
        return Mesh(self.V.copy(), self.T.copy(), None if self.C is None else self.C.copy(), None if self.S is None else self.S.copy())

    def moved(self, at=(0, 0, 0), turn=(0, 0, 0), size=1):
        """Bigger, then turned (degrees about X, Y, Z), then moved."""
        out = self.copy()
        out.V = out.V * np.asarray(size, float) @ rotation(*turn).T + np.asarray(at, float)
        if np.prod(np.broadcast_to(np.asarray(size, float), 3)) < 0:
            out.T = out.T[:, ::-1]
        return out

    def normals(self):
        a, b, c = (self.V[self.T[:, i]] for i in range(3))
        face = np.cross(b - a, c - a)
        N = np.zeros_like(self.V)
        for i in range(3):
            np.add.at(N, self.T[:, i], face)
        return N / np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]


def rotation(x=0, y=0, z=0):
    return np.array((Matrix.Rotation(math.radians(z), 3, "Z") @ Matrix.Rotation(math.radians(y), 3, "Y") @ Matrix.Rotation(math.radians(x), 3, "X")))


def merged(*meshes):
    V, T, at = [], [], 0
    S = None if any(m.S is None for m in meshes) else np.concatenate([m.S for m in meshes])
    C = [] if all(m.C is not None for m in meshes) else None
    for m in meshes:
        V.append(m.V)
        T.append(m.T + at)
        at += len(m.V)
        if C is not None:
            C.append(m.C)
    return Mesh(np.concatenate(V), np.concatenate(T), None if C is None else np.concatenate(C), S)


def _from(bm):
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.verts.index_update()
    out = Mesh([v.co[:] for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces])
    bm.free()
    return out


def _through(mesh, *modifiers):
    """The mesh after Blender's modifiers: (type, {settings})"""
    me = bpy.data.meshes.new("m")
    me.from_pydata(mesh.V.tolist(), [], mesh.T.tolist())
    o = bpy.data.objects.new("m", me)
    bpy.context.collection.objects.link(o)
    for kind, settings in modifiers:
        mod = o.modifiers.new(kind, kind)
        for key, value in settings.items():
            setattr(mod, key, value)
    bpy.context.view_layer.update()
    ready = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bm = bmesh.new()
    bm.from_mesh(ready)
    bpy.data.objects.remove(o)
    bpy.data.meshes.remove(me)
    bpy.data.meshes.remove(ready)
    return _from(bm)


# ---- shapes


def ball(at=(0, 0, 0), r=1, detail=2):
    """r: one number or three. detail 1 = 80 triangles, 2 = 320, 3 = 1,280"""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=1)
    return _from(bm).moved(at, size=r)


def box(at, size, bevel=0.1, turn=(0, 0, 0), segments=1):
    """`at` is its middle."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bevel, min(size) * 0.45), segments=segments, affect="EDGES", profile=0.5)
    return _from(bm).moved(at, turn)


def drum(at, r, height, top=None, sides=12, bevel=0.0, turn=(0, 0, 0)):
    """Stands on `at`; `top` is the upper radius (0 for a cone)."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=r, radius2=r if top is None else top, depth=height)
    if bevel:
        rims = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6]
        bmesh.ops.bevel(bm, geom=rims, offset=bevel, segments=1, affect="EDGES", profile=0.5)
    return _from(bm).moved((0, 0, height / 2)).moved(at, turn)


def lathe(profile, at=(0, 0, 0), sides=12, turn=(0, 0, 0)):
    """profile: (radius, height) from the bottom up; begin and end at radius 0 to close it"""
    V, T, rings = [], [], []
    for r, z in profile:
        if r <= 1e-6:
            rings.append([len(V)] * sides)
            V.append((0, 0, z))
        else:
            rings.append(list(range(len(V), len(V) + sides)))
            V += [(r * math.cos(2 * math.pi * i / sides), r * math.sin(2 * math.pi * i / sides), z) for i in range(sides)]
    for low, high in zip(rings, rings[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            for t in ((low[i], low[j], high[j]), (low[i], high[j], high[i])):
                if len(set(t)) == 3:
                    T.append(t)
    return Mesh(V, T).moved(at, turn)


def tube(points, r, sides=7, close=True):
    """A bent trunk, root, rope or beam through `points`; r: one radius or one for each point"""
    P = np.asarray(points, float)
    R = np.broadcast_to(np.asarray(r, float), len(P))
    way = np.gradient(P, axis=0)
    way /= np.maximum(np.linalg.norm(way, axis=1), 1e-9)[:, None]
    side = np.cross(way[0], (0, 0, 1) if abs(way[0][2]) < 0.9 else (1, 0, 0))
    V, T = [], []
    for i in range(len(P)):
        side = side - way[i] * (side @ way[i])
        side /= np.linalg.norm(side)
        other = np.cross(way[i], side)
        V += [P[i] + R[i] * (math.cos(a) * side + math.sin(a) * other) for a in np.arange(sides) * 2 * math.pi / sides]
    for i in range(len(P) - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides
            T += [(a, b, b + sides), (a, b + sides, a + sides)]
    if close:
        V += [P[0], P[-1]]
        last = (len(P) - 1) * sides
        for k in range(sides):
            T += [(len(V) - 2, (k + 1) % sides, k), (len(V) - 1, last + k, last + (k + 1) % sides)]
    return Mesh(V, T)


def curve(points, count=8):
    """Smooth points through the given ones, for tube"""
    P = np.asarray(points, float)
    P = np.r_[[2 * P[0] - P[1]], P, [2 * P[-1] - P[-2]]]
    out = []
    for t in np.linspace(0, len(P) - 3, count):
        i = min(int(t), len(P) - 4)
        u = t - i
        a, b, c, d = P[i : i + 4]
        out.append(0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u**3))
    return np.array(out)


def sheet(points, faces, thick=0.1):
    """A flat thing such as a sail, leaf or petal from corners and faces, made thick"""
    V, T = np.asarray(points, float), []
    for f in faces:
        T += [(f[0], f[i], f[i + 1]) for i in range(1, len(f) - 1)]
    return _through(Mesh(V, T), ("SOLIDIFY", {"thickness": thick, "offset": 0}))


def rock(at, size, seed=0, cuts=16, detail=3, rough=0.05):
    """A boulder with soft flat faces, as on the golem. `at` is its middle, size its whole width, depth and height."""
    rng = np.random.default_rng(seed)
    m = ball(detail=detail)
    for _ in range(cuts):
        n = rng.normal(size=3)
        n /= np.linalg.norm(n)
        over = m.V @ n - rng.uniform(0.66, 0.9)
        m.V -= np.maximum(over, 0)[:, None] * n * 0.93
    m = rough_(m, 0.7, rough, seed)
    low, high = m.V.min(0), m.V.max(0)
    m.V = (m.V - (low + high) / 2) / (high - low)
    return m.moved(at, size=size)


def crown(at, r, seed=0, lumps=14, lump=0.42, voxel=0.09):
    """A leafy crown: many round tufts grown together. at is its middle, r its three radii"""
    rng = np.random.default_rng(seed)
    parts = [ball(r=0.72, detail=3)]
    for i in range(lumps):
        z = 1 - 2 * (i + 0.5) / lumps
        a = i * 2.39996 + rng.uniform(-0.3, 0.3)
        w = math.sqrt(1 - z * z)
        parts.append(ball(np.array((w * math.cos(a), w * math.sin(a), z)) * 0.68, lump * rng.uniform(0.8, 1.15), 2))
    m = fused(parts, voxel)
    return rough_(m, 0.32, 0.035, seed).moved(at, size=r)


# ---- working on shapes


def fused(meshes, voxel, soft=2):
    """Everything grown together into one closed skin; voxel is the size of what survives"""
    mods = [("REMESH", {"mode": "VOXEL", "voxel_size": voxel})]
    if soft:
        mods.append(("SMOOTH", {"factor": 0.5, "iterations": soft}))
    return _through(merged(*[Mesh(m.V, m.T) for m in meshes]), *mods)


def fine(mesh, voxel):
    """The same skin with small even triangles, before stones or rough_"""
    return fused([mesh], voxel, 0)


def _noise(P, size, seed):
    at = Vector((seed * 7.31 + 0.17, seed * 3.7 + 0.37, seed * 1.9 + 0.73))
    return np.array([bnoise.noise(Vector(p) / size + at) for p in P])


def rough_(mesh, size, amount, seed=0):
    """Pushes the skin in and out by a slow noise; size is how wide the bumps are, amount how high"""
    out = mesh.copy()
    out.V = out.V + mesh.normals() * (_noise(mesh.V, size, seed) * amount)[:, None]
    return out


def stones(mesh, size, crack=0.18, bulge=0.1, seed=0):
    """Breaks a fine skin into fitted boulders like the golem's; `size` is a stone's width, crack and bulge are shares of it.
    Returns the mesh and, for each corner, how deep in a joint it lies (0..1): give that to paint(joint=...)"""
    rng = np.random.default_rng(seed)
    low, high = mesh.V.min(0) - size, mesh.V.max(0) + size
    count = max(4, int(np.prod((high - low) / size) * 1.15))
    seeds = low + rng.random((count, 3)) * (high - low)
    bent = mesh.V + 0.06 * size * np.stack([_noise(mesh.V, size * 0.3, seed + k) for k in range(3)], -1)
    near, index = cKDTree(seeds).query(bent, k=2)
    joint = np.exp(-(near[:, 1] - near[:, 0]) / (0.1 * size))
    out = mesh.copy()
    out.V = out.V + mesh.normals() * ((rng.random(count) * 2 - 1)[index[:, 0]] * bulge * size - joint * crack * size)[:, None]
    return out, joint


def bent(mesh, amount, tall):
    """Leans to +X more and more towards the top"""
    out = mesh.copy()
    out.V[:, 0] += amount * (np.clip(mesh.V[:, 2] / tall, 0, None) ** 2)
    return out


def lighter(mesh, tris):
    if len(mesh.T) <= tris:
        return mesh
    out = _through(mesh, ("DECIMATE", {"ratio": tris / len(mesh.T)}))
    if mesh.C is not None:
        near, index = cKDTree(mesh.V).query(out.V, k=min(3, len(mesh.V)))
        near, index = near.reshape(len(out.V), -1), index.reshape(len(out.V), -1)
        w = 1 / (near + 1e-4)
        out.C = (mesh.C[index] * w[..., None]).sum(1) / w.sum(1)[:, None]
        out.S = None if mesh.S is None else mesh.S[index[:, 0]]
    return out


# ---- colour (linear inside, sRGB in hex and in the files)


def linear(text):
    v = np.array([int(text.lstrip("#")[i : i + 2], 16) for i in (0, 2, 4)]) / 255
    return np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)


def srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 0.0031308) ** (1 / 2.4) - 0.055)


def paint(mesh, colour, top=None, low=None, moss=None, joint=None, crack=CRACK, patchy=0.12, seed=0, mossy=0.55, sharp=42):
    """colour everywhere; `top` where the skin looks up and high, `low` towards the foot, `moss` on what lies flat, `crack` in joints.
    sharp: edges flatter than so many degrees look round; 85 for leaves, snow and bodies, 25 for cut stone and boards"""
    N, z = mesh.normals(), mesh.V[:, 2]
    high = (z - z.min()) / max(np.ptp(z), 1e-6)
    span = max(np.ptp(mesh.V, axis=0).max(), 1e-6)
    calm = lambda text: (lambda c: c.mean() + (c - c.mean()) * CALM)(linear(text))
    C = np.tile(calm(colour), (len(z), 1))

    def over(text, share):
        nonlocal C
        C = C + (calm(text) - C) * np.clip(share, 0, 1)[:, None]

    if low:
        over(low, (1 - high) ** 1.6)
    if top:
        over(top, np.clip(N[:, 2] * 0.6 + 0.4, 0, 1) * (0.25 + 0.75 * high))
    blotch = _noise(mesh.V, span * 0.22, seed + 5)
    C = C * (1 + patchy * blotch)[:, None]
    if joint is not None:
        over(crack, joint * 0.85)
    if moss:
        over(moss, np.clip((N[:, 2] - mossy + 0.25 * blotch) * 5, 0, 1))
    out = mesh.copy()
    out.C = np.clip(C, 0, 1)
    out.S = np.full(len(z), float(sharp))
    return out


def shade(mesh, amount=0.55, reach=None, floor=True, rays=40):
    """Darkens what lies in corners, because Roblox does not. Things on the ground get darker at the foot."""
    tree = BVHTree.FromPolygons(mesh.V.tolist(), mesh.T.tolist())
    N, span = mesh.normals(), np.ptp(mesh.V, axis=0).max()
    reach = reach or span * 0.35
    i = np.arange(rays) + 0.5
    z, a = 1 - 2 * i / rays, i * 2.39996
    D = np.stack([np.sqrt(1 - z * z) * np.cos(a), np.sqrt(1 - z * z) * np.sin(a), z], -1)
    out = mesh.copy()
    for k, (p, n) in enumerate(zip(mesh.V, N)):
        up = D[D @ n > 0.12]
        start, hit = Vector(p + n * span * 0.004), 0.0
        for d in up:
            far = tree.ray_cast(start, Vector(d), reach)[3]
            if floor and d[2] < 0 and p[2] > -0.01:
                ground = -p[2] / d[2]
                far = ground if far is None else min(far, ground)
            if far is not None and far < reach:
                hit += (1 - far / reach) ** 0.7
        out.C[k] = mesh.C[k] * (1 - amount * hit / max(len(up), 1))
    return out


class Model:
    def __init__(self, name):
        self.name, self.parts, self.lights = name, [], []
        self.tris = 600
        self.shaded = 0.55
        self.reach = None

    def add(self, mesh, colour=None, tris=None, **how):
        """Puts a shape in; with a colour it is painted first (see paint). tris: thin out this piece alone"""
        if colour is not None:
            mesh = paint(mesh, colour, **how)
        assert mesh.C is not None, "give it a colour"
        self.parts.append(lighter(mesh, tris) if tris else mesh)
        return mesh

    def glow(self, mesh, colour):
        self.lights.append(paint(mesh, colour, patchy=0))

    def finished(self):
        """[(name, mesh, neon)]"""
        out = []
        if self.parts:
            out.append((self.name, shade(lighter(merged(*self.parts), self.tris), self.shaded, self.reach), False))
        if self.lights:
            out.append((self.name + "_glow", merged(*self.lights), True))
        return out
