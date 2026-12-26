"""Giants' Rest: the giants who lay down together, their rune stones, and the yard where people still hew such stones.

The sleeper is one figure in pieces (SleeperBody, SleeperHead, SleeperHands, SleeperRunes): on his back like a figure on a tomb, his crown at x = 0, his feet at
x = 285, 96 wide, his face and his front to +Y. World/Places/RestSleepers puts him down four times.
"""
# set: WorldRest
import math

import numpy as np
from mathutils.bvhtree import BVHTree
from model import *
from model import _noise

from downs import dig, ellipsoid, limb, melt, skin_of, thinned

ROUGH = "SleeperBody SleeperHead SleeperHands Menhir1 Menhir2 Menhir3 RingFloor RuneStone Palm Slab Kerb Basin Block Altar Rune1 Rune2 Rune3 Rune4".split()  # rough stone in the game (Plaster), the rest is smooth

STONE, STONE_TOP, STONE_LOW = "#b3a78f", "#d2c6ac", "#857a66"
CHALK, CHALK_TOP, CHALK_LOW = "#d3c9b2", "#e2dac6", "#b0a58e"
TURF, TURF_TOP, TURF_LOW = "#5c7038", "#728244", "#43572f"
TIMBER, TIMBER_LOW = "#6f5540", "#46352a"
STRAW, STRAW_LOW = "#dcb765", "#a07c3e"
WHITE = "#ffffff"


def borrowed(maker):
    """A piece that only art/world/marks.py uses: it is not a model of this set"""
    maker.__module__ = "marks"
    return maker


def fitted(m, parts, voxel, size, each=22, core=90, deep=0.16, gap=0.05, bulge=0.05, seed=0, mossy=0.62, colour=ROCK, top=ROCK_TOP, low=ROCK_LOW, joint=MOSS_LOW, moss=None, under=None):
    """Shapes grown together and laid out in boulders that fit, like the golem's chest: every stone is a cushion of about `each`
    triangles with its rim sunk in, and moss lies between them. Returns the whole skin."""
    skin = fused(parts, voxel, 2) if len(parts) > 1 else fine(parts[0], voxel)
    a, b, c = (skin.V[skin.T[:, i]] for i in range(3))
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1).sum() / 2
    count = max(5, int(area / (size * size)))
    rng = np.random.default_rng(seed)
    seeds = [skin.V[rng.integers(len(skin.V))]]
    for _ in range(count - 1):  # each far from the others, but not too evenly
        far = cKDTree(np.array(seeds)).query(skin.V)[0] * rng.uniform(0.6, 1, len(skin.V))
        seeds.append(skin.V[far.argmax()])
    seeds = np.array(seeds)
    for _ in range(2):
        index = cKDTree(seeds).query(skin.V)[1]
        seeds = np.array([skin.V[index == i].mean(0) if (index == i).any() else seeds[i] for i in range(count)])
    dist = np.linalg.norm(skin.V[:, None] - seeds[None], axis=2)
    least = dist.min(1)
    patches, sunk = [], []
    for i in range(count):
        near = dist[:, i] - least < 4 * voxel
        faces = skin.T[near[skin.T].any(1)]
        if len(faces) < 4:
            continue
        used, inverse = np.unique(faces, return_inverse=True)
        bm = bmesh.new()
        corners = [bm.verts.new(p) for p in skin.V[used]]
        for f in inverse.reshape(-1, 3):
            bm.faces.new([corners[k] for k in f])
        planes = []
        for j in np.argsort(np.linalg.norm(seeds - seeds[i], axis=1))[1:16]:
            way = seeds[j] - seeds[i]
            long = np.linalg.norm(way)
            if long < 1e-6:
                continue
            way /= long
            at = seeds[i] + way * (long - gap * size) / 2
            planes.append((at, way))
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5, plane_co=at, plane_no=way, clear_outer=True)
        if len(bm.faces) < 3:
            bm.free()
            continue
        patch = _patch(bm)
        inner = np.min([(at - patch.V) @ way for at, way in planes], axis=0) / (0.24 * size)
        rim = (1 - np.clip(inner, 0, 1)) ** 2
        patch.V = patch.V + patch.normals() * (rng.uniform(-1, 1) * bulge * size - deep * size * rim)[:, None]
        patches.append(patch)
        sunk.append(rim)
    below = skin.copy()
    below.V = skin.V - skin.normals() * deep * size * 0.8
    m.add(below, joint, tris=core, top=under or MOSS, sharp=80)
    whole = paint(merged(*patches), colour, top=top, low=low, moss=moss or MOSS_TOP, joint=np.concatenate(sunk) ** 1.5 * 0.55, mossy=mossy, sharp=48, seed=seed)
    mean, at = len(whole.V) / len(patches), 0
    for patch in patches:
        n = len(patch.V)
        patch.C, patch.S = whole.C[at : at + n] * rng.uniform(0.94, 1.06), whole.S[at : at + n]
        at += n
        m.parts.append(lighter(patch, max(8, int(each * (n / mean) ** 0.6))))
    return skin


def _patch(bm):
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.verts.index_update()
    out = Mesh([v.co[:] for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces])
    bm.free()
    return out


def lump(m, at, size, seed, tris=50, turn=(0, 0, 0), colour=ROCK, mossy=0.8, cuts=14):
    """One boulder of its own"""
    stone = rock((0, 0, 0), size, seed, cuts=cuts, detail=3, rough=0.03).moved(at, turn)
    m.add(stone, colour, tris=tris, top=ROCK_TOP, low=ROCK_LOW if colour == ROCK else None, moss=MOSS_TOP, mossy=mossy, sharp=48, seed=seed)
    return stone


def reach(skin, a, b, axis, r):
    """How far along `axis` the skin reaches near the two other coordinates a, b"""
    i, j = [k for k in range(3) if k != axis]
    near = np.hypot(skin.V[:, i] - a, skin.V[:, j] - b) < r
    return skin.V[near, axis].max() if near.any() else 0.0


def cushion(m, at, r, seed=0, tris=60, lumps=0):
    """A low cushion of old moss, its edge torn and thin"""
    dome = ball(r=1, detail=3)
    a = np.arctan2(dome.V[:, 1], dome.V[:, 0])
    torn = 1 + 0.16 * np.sin(3 * a + seed * 1.7) + 0.13 * np.sin(5 * a + seed * 2.9) + 0.09 * np.sin(8 * a + seed)
    dome.V[:, :2] *= (torn * (1 - 0.25 * np.clip(dome.V[:, 2], 0, 1)))[:, None]
    dome = rough_(dome, 0.45, 0.3, seed)
    dome.V[:, 2] = np.maximum(dome.V[:, 2] * 0.85, -0.35)
    m.add(dome.moved(at, size=r), MOSS, tris=tris, top=MOSS_TOP, low=MOSS_LOW, sharp=70, patchy=0.35, seed=seed)


def mossed(m, skin, least=0.62, thick=0.2, tris=40, seed=0, wide=0.3, tear=0.55):
    """Moss that has grown over what looks up: a thin torn piece of the skin itself. wide: how big its patches are, as a share of the skin"""
    span = np.ptp(skin.V, axis=0).max()
    N, n = skin.normals(), _noise(skin.V, span * wide * 0.5, seed) + 0.5 * _noise(skin.V, span * wide * 0.2, seed + 1)
    want = N[:, 2] + tear * n - least
    T = skin.T[(want[skin.T] > 0).all(1)]
    if len(T) < 8:
        return
    used, index = np.unique(T, return_inverse=True)
    lift = (np.clip(want[used] * 5, 0, 1) - 0.25)[:, None] * thick
    m.add(lighter(Mesh(skin.V[used] + N[used] * lift, index.reshape(-1, 3)), tris), MOSS, top=MOSS_TOP, low=MOSS_LOW, patchy=0.4, sharp=75, seed=seed)


def ladder(m, at, tall, lean):
    for x in (-0.55, 0.55):
        m.add(box((x, 0, tall / 2), (0.2, 0.2, tall), 0.04), "#9b7a4d", low="#5f4427", sharp=30)
    for i in range(int(tall / 1.1)):
        m.add(box((0, 0, 0.8 + i * 1.1), (1.1, 0.16, 0.16), 0), "#a88656", sharp=30)
    for part in m.parts[-(2 + int(tall / 1.1)) :]:
        part.V = part.V @ rotation(-lean, 0, 0).T + np.asarray(at, float)


# ---- pieces of the stone hand and the face in the lake (marks.py)


@borrowed
def Head(m):
    """Asleep: heavy brow, closed eyes, a quiet smile. 0,0,0 is the middle of the head, the face looks to the front"""
    fitted(m, [rock((0, -2, 1), (29, 25, 28), 1, cuts=20), rock((0, -1, 10), (31, 28, 11), 2), rock((0, -1, -15), (17, 16, 10), 6)], 1.0, 11, each=20, core=70, seed=3)
    face = fused([rock((0, 9, -2), (26, 13, 18), 3), rock((0, 13.5, -9.6), (19, 10, 9), 4), ball((-9.6, 11.6, -3.4), (4.6, 4, 4), 2), ball((9.6, 11.6, -3.4), (4.6, 4, 4), 2)], 0.7, 3)
    m.add(face, ROCK, tris=230, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, mossy=0.93, sharp=60)
    lump(m, (0, 17.2, 2.8), (6.4, 7.6, 11), 5, 56, (-10, 0, 0), mossy=2)
    m.add(ball((0, 19.4, -1.2), (4.4, 3, 2.8), 2), ROCK, tris=50, top=ROCK_TOP, low=ROCK_LOW, sharp=80)
    for s in (-1, 1):
        lump(m, (s * 8, 13.4, 11.0), (16, 11, 6.6), 7 + s, 54, (4, s * 7, -s * 7))  # brow
        lid = ball((s * 7.6, 13.2, 4.2), (5.2, 4.2, 4.4), 3)
        m.add(lid, ROCK_TOP, tris=64, low=ROCK, sharp=88, patchy=0.05)
        a = np.radians(np.linspace(200, 340, 9))
        lash = np.stack([s * 7.6 + 5.0 * np.cos(a), 13.5 + 3.4 * np.sqrt(np.maximum(1 - (np.cos(a) * 0.9) ** 2 - 0.12, 0)) + 0.5, 4.6 + 3.0 * np.sin(a)], -1)
        m.add(tube(lash, [0.35, 0.6, 0.72, 0.78, 0.8, 0.78, 0.72, 0.6, 0.35], 4), CRACK, tris=48, patchy=0, sharp=88)
        lump(m, (s * 15.4, -1, 0.5), (4.6, 9, 11), 11 + s, 34)  # ear
    P = []
    for x, z in ((-6.6, -6.0), (-4, -7.4), (0, -8.0), (4, -7.4), (6.6, -6.0)):
        P.append((x, reach(face, x, z, 1, 1.6) - 0.15, z))
    m.add(tube(curve(P, 8), [0.35, 0.6, 0.7, 0.75, 0.75, 0.7, 0.6, 0.35], 4), CRACK, patchy=0, sharp=88)
    # moss where hair would be, some of it over one brow
    cushion(m, (-1, -3, 14.2), (13.5, 12.5, 2.6), 4, tris=100)
    cushion(m, (9.5, 8, 13.4), (6, 6.5, 1.9), 6, tris=44)
    m.tris = 1130


@borrowed
def Hand(m):
    """An open right hand, palm up, fingers to the front and a little curled; 0,0,0 is the wrist"""
    fitted(m, [rock((0, 9, 0), (24, 20, 10), 1, cuts=18), rock((0, -3, 0.5), (16, 11, 11), 4), rock((8.5, 6, 2.2), (9, 13, 8), 3)], 0.8, 9.2, each=18, core=40, seed=7, mossy=0.93)
    for i, x in enumerate((-8.7, -2.9, 2.9, 8.6)):
        long = (0.86, 1.05, 1.1, 0.95)[i]
        for k, (y, z, r, tilt) in enumerate(((20.2, 0.4, 3.5, 6), (27.4, 2.8, 3.2, 28), (32.4, 8.2, 2.8, 62))):
            lump(m, (x * (1 + 0.05 * k), 18 + (y - 18) * long, z), (r * 1.95, 11.8 * long, r * 2.0), i * 3 + k, 24, (tilt, 0, 0), mossy=2)
    for k, (at, way) in enumerate((((13.2, 9, 2.6), (12, 0, -42)), ((18, 14.8, 5.4), (32, 0, -22)))):
        lump(m, at, (7 - k, 12.5 - k, 7 - k), 20 + k, 30, way, mossy=2)
    cushion(m, (-4, 5, 4.4), (5, 4.4, 1.5), 3, tris=30)
    m.tris = 390  # two of them have to fit into the set


@borrowed
def Nest(m):
    """A nest of straw, 5 wide, a white bird asleep in it and two eggs beside her"""
    ring = lathe([(0, 0), (2.1, 0), (2.7, 0.9), (2.4, 1.8), (1.7, 1.5), (1.3, 0.9), (0, 0.8)], sides=9)
    m.add(rough_(ring, 0.6, 0.16, 2), STRAW, top="#dcc287", low=STRAW_LOW, sharp=60)
    bird = fused([ball((0, -0.3, 1.9), (1.25, 1.6, 1.1), 2), ball((0, 0.9, 2.7), 0.72, 2), ball((0, -1.7, 2.1), (0.7, 0.9, 0.35), 1)], 0.16, 1)
    m.add(bird, "#f4f1e8", tris=90, top="#ffffff", low="#dcd8cc", sharp=88)
    m.add(drum((0, 1.5, 2.6), 0.2, 0.55, 0, sides=5, turn=(-80, 0, 0)), "#ff9d3c", patchy=0)
    for x in (-1.1, 1.2):
        m.add(ball((x, 0.5, 1.25), (0.42, 0.42, 0.55), 1), "#b3d3e0", patchy=0, sharp=88)
    m.shaded = 0.4
    m.tris = 200


# ---- the sleeper


def hewn(m, at, size, turn=(0, 0, 0), seed=0, tris=26, colour=STONE, top=STONE_TOP, low=STONE_LOW, mossy=2, slim=0.0):
    """A block that somebody cut: flat faces, broken edges, thinner towards +Y by `slim`. `at` is its middle"""
    rng = np.random.default_rng(seed)
    b = fine(box((0, 0, 0), (1, 1, 1), 0.12), 0.09)
    for _ in range(5):
        n = rng.normal(size=3)
        n /= np.linalg.norm(n)
        b.V -= np.maximum(b.V @ n - rng.uniform(0.5, 0.62), 0)[:, None] * n
    b.V[:, (0, 2)] *= (1 - slim * (b.V[:, 1] + 0.5))[:, None]
    b = b.moved(at, turn, 1) if np.isscalar(size) else Mesh(b.V * np.asarray(size, float), b.T).moved(at, turn)
    m.add(b, colour, tris=tris, top=top, low=low, moss=TURF, mossy=mossy, sharp=32, seed=seed, patchy=0.25)
    return b


def finger(m, points, r, seed, sides=5, blunt=0.62, colour=ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP):
    """One worn finger or toe through its joints: thinner at each of them, round at the tip"""
    points = np.array(points, float)
    way, R = [points[0]], [r]
    for a, b in zip(points, points[1:]):
        way += [a * 0.45 + b * 0.55, b]
        R += [r * 1.02, r * 0.9]
        r *= 0.93
    tip = way[-1] - way[-2]
    tip /= np.linalg.norm(tip)
    R[-1] = r * 0.95
    way.append(way[-1] + tip * r * 0.55)
    R.append(r * blunt)
    m.add(tube(way, R, sides), colour, top=top, low=low, moss=moss, mossy=0.8, sharp=48, seed=seed, patchy=0.18)


MADE = {}


def face_field(X):
    """How far each place is from the skin of his face before he lies: up is +Z, the face looks to +Y; 62 high. The oldest of them: a broad
    brow, deep sockets, the lids closed for good"""
    M = X * (1, 1, 1)
    M[..., 0] = np.abs(M[..., 0])
    d = ellipsoid(X, (0, -4, 9), (22.5, 23, 22.5))
    d = melt(d, ellipsoid(X, (0, 2, -6), (18.5, 18, 21)), 9)
    d = melt(d, ellipsoid(X, (0, 6, 18), (17.5, 14.5, 11)), 6)  # the forehead
    d = melt(d, limb(M, (0, 8, -20), (15, 1, -11), 6, 5.5), 6)  # the jaw
    d = melt(d, limb(M, (0, 20.8, 11.4), (12.5, 20.0, 11.8), 3.8, 4.4), 2.4)  # the brow
    d = melt(d, limb(M, (12.5, 20.0, 11.8), (21, 8.5, 7.0), 4.4, 2.8), 3)
    d = dig(d, ellipsoid(M, (9.2, 21.5, 4.2), (8, 10, 5.6)), 2.4)
    d = melt(d, ellipsoid(M, (9.4, 11.0, 3.0), (7.4, 5.8, 4.7)), 0.6)  # the lids
    d = melt(d, limb(M, (4.6, 16, -3.6), (16.5, 9.5, -3.2), 3.0, 4.2), 4)  # the cheekbone
    d = dig(d, ellipsoid(M, (14.5, 18, -13.5), (5, 8, 7)), 7)
    d = melt(d, limb(X, (0, 20.5, 11), (0, 28.0, -5.4), 2.8, 3.7), 2.2)  # the nose
    d = melt(d, ellipsoid(M, (3.9, 22.6, -6.6), (3, 4.4, 2.5)), 1.5)
    d = melt(d, ellipsoid(X, (0, 12.5, -15), (9.5, 8, 7)), 6)
    d = melt(d, limb(M, (0, 20.2, -13.2), (7.8, 16.6, -15.2), 2.3, 1.1), 1)  # the mouth
    d = melt(d, limb(M, (0, 19.6, -18.2), (6.4, 16.6, -17.4), 2.5, 1.2), 0.9)
    d = melt(d, ellipsoid(M, (23.4, -3, 1), (3.8, 8, 11.5)), 1.5)  # the ear, with its hollow
    return dig(d, ellipsoid(M, (28, -1, 2.5), (3.2, 4.4, 6.6)), 1)


def lying(mesh, roll=58, at=(33, 0, 41), nod=8):
    """The head from upright to his place on the pillow: crown to -X, face up and a little to the +Y side"""
    R = rotation(-roll, 0, 0) @ rotation(0, nod, 0) @ np.array(((0, 0, -1), (-1, 0, 0), (0, 1, 0)), float)
    out = mesh.copy()
    out.V = mesh.V @ R.T + np.asarray(at, float)
    return out


def face_skin():
    if "face" not in MADE:
        skin = skin_of(face_field, (-30, -32, -34), (30, 38, 36), 0.85)
        front = np.clip((skin.V[:, 1] - 9) / 5, 0, 1) * np.clip((17 - np.abs(skin.V[:, 0])) / 4, 0, 1) * np.clip((26 - skin.V[:, 2]) / 3, 0, 1)
        laid, joint = stones(skin, 18, 0.08, 0.02, 4)  # the skull is laid in stones, the face is one
        MADE["face"] = Mesh(skin.V + (laid.V - skin.V) * (1 - front)[:, None], skin.T), joint * (1 - 0.8 * front)
    return MADE["face"]


def SleeperHead(m):
    skin, joint = face_skin()
    V = skin.V
    tree = BVHTree.FromPolygons(V.tolist(), skin.T.tolist())
    face = paint(skin, STONE, top=STONE_TOP, low=STONE, joint=joint, patchy=0.2, sharp=38, seed=3)
    X = np.abs(V) * (1, 0, 0) + V * (0, 1, 1)
    dark = np.zeros(len(V))
    for at, r, much in (((9.4, 16, 6.6), (9.6, 8, 4.6), 0.62), ((3.2, 23, -9.4), (3.4, 5, 2), 0.5), ((14, 14, -13), (4.5, 7, 7), 0.3), ((26, -1, 2.5), (3, 4.6, 7), 0.5)):
        dark = np.maximum(dark, much * np.clip(1.5 - 1.5 * np.linalg.norm((X - at) / r, axis=1), 0, 1))
    face.C *= (1 - dark)[:, None]
    m.parts.append(thinned(face, 720, 0.05 + 0.95 * np.clip((9 - V[:, 1]) / 7, 0, 1)))
    # moss where his hair was: it begins above the brow, comes down before the ears, and is torn at its edge
    N = skin.normals()
    hair = V[:, 2] - 20 - 0.42 * np.maximum(V[:, 1], 0) + 0.7 * np.maximum(-V[:, 1], 0) + 11 * _noise(V, 9, 2) + 5 * _noise(V, 4, 5)
    grown = hair > 0
    T = skin.T[grown[skin.T].all(1)]
    rim = np.zeros(len(V), bool)
    rim[skin.T[~grown[skin.T].all(1)]] = True
    used, index = np.unique(T, return_inverse=True)
    pelt = lighter(Mesh((V + N * np.where(rim, -0.6, 1.0)[:, None])[used], index.reshape(-1, 3)), 200)
    m.add(pelt, TURF, top=TURF, low=TURF_LOW, patchy=0.6, sharp=50, seed=2)
    ahead = Vector((0, -1, 0))
    onto = lambda x, z: np.array(tree.ray_cast(Vector((x, 60, z)), ahead)[0])
    lines = [[onto(k * 9.4 + x, 0.5 - 1.5 * (1 - (x / 6.6) ** 2)) for x in np.linspace(-6.6, 6.6, 6)] for k in (-1, 1)]
    lines += [[onto(x, -15.6 - 0.006 * x * x) + (0, 0.3, 0) for x in np.linspace(-7.4, 7.4, 6)]]
    for line in lines:
        m.add(tube(line, [0.2, 0.7, 0.85, 0.85, 0.7, 0.2], 3, False), CRACK, patchy=0, sharp=88)
    for i, x in enumerate(np.linspace(-13.5, 13.5, 7)):  # a beard of long stone locks
        far = 1 - abs(x) / 17
        drop, y = 17 + 19 * far + (i % 2) * 3, 9 + 9.5 * far
        lock = tube(curve([(x, y - 3, -13 - 6 * far), (x * 0.95, y + 2.6, -21 - 4 * far), (x * 0.7, y + 1.5, -21 - drop * 0.55), (x * 0.42 + (-1) ** i, y - 2, -20 - drop)], 5), [2.4, 4.4, 4.5, 3.4, 0.6], 5)
        m.add(lock, STONE, top=STONE_TOP, low=STONE_LOW, sharp=40, seed=i, patchy=0.15)
    m.parts = [lying(p) for p in m.parts]
    m.tris, m.shaded, m.reach = 1480, 0.5, 20


# strokes on a field of 4 by 6
STROKES = (
    (((0, -3), (0, 3)), ((0, 3), (1.7, 1.4)), ((0, 1), (1.7, -0.6)), ((0, -3), (-1.5, -1.6))),
    (((0, -3), (0, 3)), ((-1.8, 2.6), (0, 0.8)), ((1.8, 2.6), (0, 0.8)), ((-1.3, -1.9), (1.3, -0.7))),
    (((0, -3), (0, 3)), ((-1.8, 1), (0, 3)), ((1.8, 1), (0, 3)), ((-1.8, -1), (0, -3)), ((1.8, -1), (0, -3))),
    (((-1.5, 3), (1.5, 0.6)), ((1.5, 0.6), (-1.5, -0.6)), ((-1.5, -0.6), (1.5, -3))),
    (((0, 3), (1.8, 0.8)), ((1.8, 0.8), (0, -1.2)), ((0, -1.2), (-1.8, 0.8)), ((-1.8, 0.8), (0, 3)), ((0, -1.2), (0, -3))),
    (((-1.7, 3), (1.7, -3)), ((1.7, 3), (-1.7, -3)), ((-1.7, 3), (-1.7, 0.8))),
)


def carve(m, skin, middle, way_in, right, up, size, which, r=0.09):
    """A rune cut flat into the finished skin. White: the game gives it its colour, a dark groove or a light"""
    m.glow(engraved(skin, STROKES[which % len(STROKES)], middle, way_in, right, up, r * size * 1.15, 0.012 * size, size=size / 6), WHITE)


def body_parts():
    s = [
        rock((92, 0, 28), (74, 84, 68), 1, cuts=22),
        rock((104, 0, 33), (52, 68, 66), 2),
        rock((140, 0, 24), (62, 68, 54), 3),
        rock((172, 0, 22), (48, 74, 54), 4),
        rock((62, 0, 32), (30, 36, 40), 5),
    ]
    for k in (-1, 1):
        s += [
            rock((77, k * 42, 25), (40, 36, 45), 6 + k, cuts=18),  # shoulder
            tube([(80, k * 47, 21), (108, k * 53, 15), (140, k * 52, 12)], [16, 13, 13.5], 10),
            tube([(141, k * 51, 13), (133, k * 39, 38), (121, k * 14, 60)], [13, 11.5, 9.5], 10),
            tube([(176, k * 21, 25), (204, k * 22, 31), (226, k * 21, 34)], [22, 19, 16.5], 10),
            tube([(226, k * 21, 34), (250, k * 20, 24), (272, k * 20, 17)], [16.5, 14.5, 12], 10),
        ]
    return s


def SleeperBody(m):
    look = dict(colour=STONE, top=STONE_TOP, low=STONE_LOW)
    fitted(m, body_parts(), 2.0, 22.5, each=16, core=170, deep=0.11, gap=0.015, bulge=0.035, seed=5, mossy=0.8, joint="#5f6a45", moss=TURF, under=TURF, **look)
    m.add(rock((28, 0, 9), (58, 70, 36), 8, cuts=9, rough=0.015), STONE_LOW, tris=70, top=STONE, low=STONE_LOW, moss=TURF, mossy=0.95, sharp=35)  # pillow
    for k in (-1, 1):  # feet: soles down the valley, toes to the sky
        hewn(m, (277, k * 21, 23), (21, 23, 46), (0, 8, 0), 20 + k, 40)
        for i in range(4):
            hewn(m, (281 - i * 0.6, k * 21 + (i - 1.5) * 5.9, 47 - abs(i - 1) * 1.6), (11, 5.7, 13), (0, 14, 0), 30 + i, 18)
    m.tris = 2460


def SleeperHands(m):
    """Folded on his chest, one over the other: hewn, every finger of three blocks"""
    for side, z, k in ((1, 60, 0), (-1, 68.5, 1)):
        hewn(m, (115, side * 9, z), (31, 24, 10), (side * 10, 0, 0), 40 + k, 40, STONE_TOP, top="#ddd2ba", low=STONE)
        look = dict(colour=STONE_TOP, top="#ddd2ba", low=STONE_LOW, moss=TURF)
        s = -side  # the way the fingers go
        for i, long in enumerate((0.88, 1.04, 1.0, 0.8)):
            x = 103.4 + i * 7.8
            way = [(x, s * 1, z + 1.6), (x, s * (12 + 3 * long), z + 1.0), (x, s * (15.5 + 9 * long), z - 6.0 * long), (x, s * (16 + 9.5 * long), z - 14.5 * long)]
            finger(m, way[: 3 if k == 0 else 4], 4.2, 50 + i + k * 17, **look)
        finger(m, [(101, side * 12, z), (97.5, side * 3, z + 1), (97, -side * 6, z)], 4.2, 90 + k, **look)
    m.tris = 760


def SleeperRunes(m):
    """What wakes on him: one rune on his brow, and a band of them down his arm"""
    top = np.array(lying(Mesh([(0, 0, 0), (0, 1, 0), (1, 0, 0), (0, 0, 1), (0, 0, 21.4)], [(0, 1, 2)])).V)
    carve(m, built(SleeperHead), top[4], top[0] - top[1], top[2] - top[0], top[3] - top[0], 8.5, 4, 0.1)
    slope = np.array((0, -0.94, -0.34))
    for i, (x, z) in enumerate(((84, 24), (104, 18), (123, 15))):
        carve(m, built(SleeperBody), (x, 60, z), slope, (-1, 0, 0), (0, -0.34, 0.94), 13, (0, 3, 1)[i], 0.085)
    m.tris = 400


# ---- stones that people hewed


def menhir(m, tall, seed, runes, wide, lean):
    """A standing stone, hewn by hand, thinner to the top, 1 of it in the ground; the runes look to +Y"""
    rng = np.random.default_rng(seed)
    body = fine(box((0, 0, 0), (1, 1, 1), 0.08), 0.045)
    for i in range(17):  # long strokes down its sides, a slanting one or two over its head
        a = rng.uniform(0, math.tau)
        n = np.array((math.cos(a), math.sin(a), rng.uniform(-0.12, 0.3))) if i > 2 else np.array((rng.uniform(-0.7, 0.7), rng.uniform(-0.3, 0.5), 1.0))
        n /= np.linalg.norm(n)
        body.V -= np.maximum(body.V @ n - rng.uniform(0.4, 0.52), 0)[:, None] * n
    body = rough_(body, 0.22, 0.03, seed).moved((0, 0, tall * 0.44), size=(wide * 1.08, wide * 0.68, tall * 1.12))
    t = np.clip(body.V[:, 2] / tall, 0, 1)
    body.V[:, :2] *= (1.1 - 0.4 * t**1.3)[:, None]
    body = bent(body, lean, tall)
    stone = lighter(paint(body, STONE, top=STONE_TOP, low=STONE_LOW, moss=TURF, mossy=0.7, sharp=22, seed=seed, patchy=0.35), 170)
    m.add(stone)
    for i, k in enumerate(runes):
        carve(m, stone, (lean * (0.72 - i * 0.17) ** 2, 0, tall * (0.72 - i * 0.17)), (0, -1, 0), (-1, 0, 0), (0, 0, 1), tall * 0.13, k, 0.1)


def Menhir1(m):
    menhir(m, 25, 80, (3, 0), 8.4, -1.2)


def Menhir2(m):
    menhir(m, 28, 82, (2, 4), 8.6, 1.4)


def Menhir3(m):
    menhir(m, 22, 83, (5, 1), 7.6, 0.6)


def RingFloor(m):
    """The floor of the circle: a wheel of chalk slabs sunk in the turf, 27 to the rim; between them one ring that glows"""
    rng = np.random.default_rng(2)
    for r0, r1, n in ((2.5, 9.5, 5), (10.3, 17, 9), (19, 26.5, 13)):
        for i in range(n):
            a = np.linspace((i + 0.05) * math.tau / n, (i + 0.95) * math.tau / n, 3)
            j, z = rng.uniform(-0.4, 0.4), rng.uniform(0.25, 0.55)
            top = np.r_[np.c_[(r1 + j) * np.cos(a), (r1 + j) * np.sin(a)], np.c_[(r0 + j) * np.cos(a[::-1]), (r0 + j) * np.sin(a[::-1])]]
            V = np.r_[np.c_[top, np.full(6, z)], np.c_[top, np.full(6, -1)]]
            T = [(0, 1, 5), (1, 4, 5), (1, 2, 4), (2, 3, 4)] + [t for e in range(6) for t in ((e, e + 6, (e + 1) % 6), ((e + 1) % 6, e + 6, (e + 1) % 6 + 6))]
            slab = Mesh(V, T)
            if slab.normals()[1][2] < 0:
                slab.T = slab.T[:, ::-1]
            m.add(slab, (CHALK, "#c6bca4", CHALK_LOW)[rng.integers(3)], patchy=0.25, sharp=25, seed=i)
    a = np.linspace(0, math.tau, 33)
    m.glow(tube(np.stack([18 * np.cos(a), 18 * np.sin(a), np.full(33, 0.4)], -1), 0.36, 3, False), WHITE)
    for i in range(6):
        c, s = math.cos(i * math.tau / 6 + 0.35), math.sin(i * math.tau / 6 + 0.35)
        for p, q in STROKES[i % 6]:
            line = [((13.7 + v[1] * 0.8) * c - v[0] * 0.8 * s, (13.7 + v[1] * 0.8) * s + v[0] * 0.8 * c, 0.62) for v in (p, q)]
            m.glow(tube(line, 0.24, 3, False), WHITE)
    m.shaded = 0.2
    m.tris = 900


def RuneStone(m):
    """The stone a giant was given when he lay down: broad, 20 tall and 12 wide, a sunk field for his rune, which is Rune1 to Rune4"""
    body = fine(rock((0, 0, 8.6), (13.4, 6.4, 24), 4, cuts=20), 0.5)
    front = 2.55
    d = np.maximum(np.abs(body.V[:, 0]) / 4.3, np.abs(body.V[:, 2] - 10.6) / 5.4)
    field = np.clip((1.12 - d) / 0.12, 0, 1) * (body.V[:, 1] > 0)
    body.V[:, 1] += (front - body.V[:, 1]) * field
    m.add(body, STONE, tris=290, top=STONE_TOP, low=STONE_LOW, moss=TURF, mossy=0.7, sharp=28, seed=4, patchy=0.3, joint=0.35 * field)
    for i in range(6):
        a = i * math.tau / 6 + 0.2
        hewn(m, (7.4 * math.cos(a), 5.8 * math.sin(a), -0.3), (6.6, 5.4, 2.0), (0, 0, math.degrees(a) + 90), i + 40, 12, CHALK, CHALK_TOP, CHALK_LOW)
    m.tris = 370


def sign(m, which):
    lines = [[(-a * 1.45, b * 1.45) for a, b in line] for line in STROKES[which]]
    cutting = engraved(built(RuneStone), lines, (0, 0, 10.6), (0, -1, 0), (1, 0, 0), (0, 0, 1), 0.85, 0.05)
    m.add(cutting.moved((0, -2.65, -10.6)), WHITE, patchy=0, sharp=40)  # where Deeds/Rest puts it on the stone
    m.shaded = 0
    m.tris = 999


def Rune1(m):
    """The four runes of the sleepers, 9 high, cut into the field of RuneStone, white; 0,0,0 is the middle"""
    sign(m, 5)


def Rune2(m):
    sign(m, 2)


def Rune3(m):
    sign(m, 0)


def Rune4(m):
    sign(m, 1)


def Slab(m):
    """A flat hewn stone 10 wide, 10 long and 2 thick; 0,0,0 is its middle"""
    hewn(m, (0, 0, 0), (10, 10, 2.2), seed=15, tris=48)


def Kerb(m):
    """A ring of ten hewn stones, 27 wide inside"""
    for i in range(10):
        a = i * math.tau / 10 + 0.06 * math.sin(i * 2.3)
        hewn(m, (15.6 * math.cos(a), 15.6 * math.sin(a), 0.9 + 0.3 * math.sin(i * 1.7)), (4.2, 9.4, 4.2 + 0.8 * math.sin(i * 2.9)), (0, 4 * math.sin(i), math.degrees(a)), i + 60, 20, mossy=0.93)
    m.tris = 200


def Basin(m):
    """The Rain Caller's bowl: hewn out of one stone, 26 wide, 5 high; the water belongs at 3.6"""
    bowl = lathe([(0, -1), (10.4, -1), (12.6, 1.4), (13.2, 4.6), (12.2, 5.2), (11.0, 4.6), (9.6, 2.2), (0, 1.6)], sides=14)
    m.add(rough_(bowl, 4, 0.4, 2), STONE, top=STONE_TOP, low=STONE_LOW, moss=TURF, mossy=0.93, sharp=35, patchy=0.3)
    m.tris = 220


def Block(m):
    """A new rune stone, lying: 14 long to the front, 5 wide, 4 thick; 0,0,0 is its middle"""
    hewn(m, (0, 0, 0), (5.2, 14, 3.8), seed=14, tris=80, colour=STONE_TOP, top="#dfd5bf", low=STONE, slim=0.28)


def Altar(m):
    """A flat stone on two others, 9 wide: bread, a jug and green twigs for the sleeper"""
    for s in (-1, 1):
        hewn(m, (s * 2.6, 0, 1.0), (2.2, 3.4, 3.4), seed=s + 3, tris=20)
    hewn(m, (0, 0, 3.1), (9, 4.6, 1.2), seed=5, tris=40, mossy=0.95)
    m.add(ball((-1.7, 0.3, 3.95), (0.95, 0.6, 0.42), 1), "#b98549", low="#8a5d33", sharp=80)
    m.add(lathe([(0, 0), (0.5, 0), (0.72, 0.6), (0.34, 1.2), (0.42, 1.5), (0, 1.4)], (1.6, 0.2, 3.65), 7), "#9a5f45", low="#6d402e", sharp=60)
    for i in range(3):
        m.add(tube([(0.2, -0.9 + i * 0.3, 3.8), (-0.8 + i * 0.5, 0.9 + i * 0.2, 4.0)], [0.12, 0.03], 3), TURF_LOW)
    m.tris = 170


def Palm(m):
    """A giant's right hand lying open beside the road, palm up, 21 wide, hewn; the fingers to the front, 0,0,0 on the ground under it"""
    hewn(m, (0, 0, 1.0), (22, 21, 7), seed=5, tris=60)
    hewn(m, (0, -15, 0.2), (15, 16, 8), seed=6, tris=40, mossy=0.8)
    for x, y, s in ((-7, 0, 1), (7.4, -3, 2)):  # the balls of the hand
        hewn(m, (x, y, 4.2), (7, 14, 3.4), (0, 0, 8 * s), 7 + s, 30)
    for i in range(4):
        long = (8.4, 10.4, 10.8, 9)[i]
        x = (i - 1.5) * 5.5
        for j, (y, z, tilt) in enumerate(((14.4, 1.8, 5), (13.6 + long, 3.6, 18), (12.6 + long * 1.9, 7.6, 38))):
            hewn(m, (x * (1 + 0.04 * j), y, z), (5.1 - j * 0.35, long + 0.4 - j * 0.8, 5.0 - j * 0.6), (tilt, 0, (1.5 - i) * 3), i * 3 + j + 30, 22, mossy=0.97, slim=0.12)
    hewn(m, (13.4, 1.5, 3.2), (5.8, 13, 6), (12, 0, -34), 50, 26)
    hewn(m, (18.2, 10, 6.4), (5.2, 9.5, 5.4), (28, 0, -16), 51, 24)
    m.tris = 440


def Sledge(m):
    """The keepers' sledge on its rollers, 17 along X, and the timber frame over it that lifts a stone; its hook hangs at 0, 0, 6"""
    for i in range(4):
        m.add(drum((-6 + i * 4, -3, 0.55), 0.5, 6, sides=6, turn=(-90, 0, 0)), TIMBER, low=TIMBER_LOW, sharp=50)
    for y in (-1.6, 1.6):
        m.add(box((0, y, 1.4), (17, 0.7, 0.7), 0), TIMBER, low=TIMBER_LOW, sharp=25)
    for x in (-5, 5):
        for y in (-1, 1):
            m.add(tube([(x, y * 4.4, -0.3), (x, y * 0.2, 11)], 0.36, 5), TIMBER, low=TIMBER_LOW, sharp=50)
        m.add(tube([(x, -2.4, 5.4), (x, 2.4, 5.4)], 0.24, 4), TIMBER, low=TIMBER_LOW)
    m.add(tube([(-6.5, 0, 10.8), (6.5, 0, 10.8)], 0.4, 6), TIMBER, low=TIMBER_LOW, sharp=50)
    for x in (-3.5, 3.5):
        m.add(tube([(x, 0, 10.8), (x, 0, 3.6)], 0.13, 3), "#c9b27f")
    m.tris = 290


def Bowl(m):
    """A bowl of stone for a golem's hand, 1.5 wide; 0,0,0 is its middle"""
    m.add(lathe([(0, -0.3), (0.4, -0.3), (0.72, 0.1), (0.78, 0.55), (0.66, 0.55), (0.6, 0.2), (0, 0.1)], sides=9), STONE, top=STONE_TOP, low=STONE_LOW, sharp=60)
    m.tris = 90


# ---- what grows here


def Yew(m):
    """A yew as old as the graves: a fluted stem as thick as a hut, a low dark spreading crown; 23 tall"""
    from nature import foliage

    for i in range(5):
        a = i * math.tau / 5
        c, s = math.cos(a), math.sin(a)
        m.add(tube(curve([(2.5 * c, 2.5 * s, -0.6), (1.5 * c, 1.5 * s, 3), (1.2 * math.cos(a + 0.6), 1.2 * math.sin(a + 0.6), 6.5), (4.6 * math.cos(a + 0.9), 4.6 * math.sin(a + 0.9), 11)], 5), [1.5, 1.3, 1.1, 0.8, 0.4], 5), "#7a5340", low="#4a3128", sharp=50)
    foliage(m, [((0, 0, 17.2), (6.4, 6, 5.4), 60), ((7, 1.5, 12.4), (5.6, 5, 3.8), 44), ((-6.6, 2, 12.8), (5.6, 5, 4), 44), ((1.5, 7, 12), (5, 4.8, 3.6), 40), ((-1, -6.8, 12.6), (5.2, 4.8, 3.8), 40)], ("#3f6238", "#7d9a4c", "#243f2c"), 11)
    m.tris = 900
